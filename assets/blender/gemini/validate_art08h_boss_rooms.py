"""Strict pure-Python validator for ART-08H V3 Boss Rooms (F25, F50, F75, F100)."""

from __future__ import annotations

import ast
import math
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import art08h_boss_rooms as br  # noqa: E402


def fail(msg: str) -> None:
    print(f"FAIL: {msg}", file=sys.stderr); sys.exit(1)


def _decode_png(data: bytes):
    pos, w, h, idat = 8, 0, 0, bytearray()
    while pos < len(data):
        ln = struct.unpack_from(">I", data, pos)[0]; ct, pl = data[pos + 4 : pos + 8], data[pos + 8 : pos + 8 + ln]; pos += 12 + ln
        if ct == b"IHDR":
            w, h, _, _ = struct.unpack_from(">IIBB", pl)
        elif ct == b"IDAT":
            idat.extend(pl)
        elif ct == b"IEND":
            break
    raw = zlib.decompress(bytes(idat)); st = 1 + w * 3
    return w, h, [(raw[y * st + 1 + x * 3], raw[y * st + 2 + x * 3], raw[y * st + 3 + x * 3]) for y in range(h) for x in range(w)]


def _min_dist_origin_xy(cx: float, cy: float, sx: float, sy: float) -> float:
    return math.hypot(max(0.0, abs(cx) - sx * 0.5), max(0.0, abs(cy) - sy * 0.5))


def main() -> None:
    src = (HERE / "art08h_boss_rooms.py").read_text(encoding="utf-8")
    tree = ast.parse(src); defs = {n.name for n in ast.walk(tree) if isinstance(n, ast.FunctionDef)}
    for node in ast.walk(tree):
        if isinstance(node, ast.Attribute) and node.attr in ("use_auto_smooth", "recalc_face_normals"):
            fail(f"forbidden attr {node.attr}")
        if isinstance(node, ast.Call) and isinstance(node.func, ast.Name) and node.func.id.startswith("_") and not node.func.id.startswith("__") and node.func.id not in defs:
            fail(f"undefined helper {node.func.id}")
    for bad in ("#EBC86E", "#F5C542"):
        if bad.lower() in src.lower():
            fail(f"deprecated hex {bad}")

    shapes_seen = set()
    for rid in br.DEFAULT_ROOMS:
        s = br.layout_summary(rid)
        if s["shapeTag"] in shapes_seen:
            fail(f"duplicate boss room shapeTag {s['shapeTag']}")
        shapes_seen.add(s["shapeTag"])
        if rid == "f100_uncrowned_colonnade" and s["containsFalseSummitReveal"] is not False:
            fail("F100 MUST keep containsFalseSummitReveal == False")
        if s["builtTriangles"] > 16000 or not s["roomMeshNames"] or not s["roofMeshNames"]:
            fail(f"{rid}: bad tris or missing Room/RoofVisual")
        if sum(1 for l in s["lights"] if l["shadowed"]) > 1 or sum(1 for l in s["lights"] if not l["shadowed"]) > 4:
            fail(f"{rid}: lights cap exceeded")

        min_r = 999.0
        for p in s["collisionProxies"]:
            nm = p["name"]
            if nm in ("Proxy_Floor", "Proxy_SouthGateLintel"):
                continue
            d = _min_dist_origin_xy(p["centerBlender"][0], p["centerBlender"][1], p["sizeBlender"][0], p["sizeBlender"][1])
            min_r = min(min_r, d)
            if d < 32.0:
                fail(f"{rid}: {nm} inside r=32 ({d:.2f})")

        ey, gy = s["markers"]["entryPointBlender"][1], s["markers"]["northGateBlender"][1]
        for p in s["collisionProxies"]:
            nm = p["name"]
            if nm in ("Proxy_Floor", "Proxy_SouthGateLintel"):
                continue
            cx, cy, _ = p["centerBlender"]; sx, sy, _ = p["sizeBlender"]
            if (cx + sx * 0.5 > -5.0 and cx - sx * 0.5 < 5.0) and (cy + sy * 0.5 > ey and cy - sy * 0.5 < gy):
                fail(f"{rid}: {nm} blocks 10-stud path")

        rm, rf = br.ROOM_SPECS[rid].builder()
        fl = rm["Floor"]
        if any(mi == 2 for mi in fl.mat_ids):
            fail(f"{rid}: Floor has emissive mat_idx=2!")
        if not any(mi == 4 for mb in rf.values() for mi in mb.mat_ids):
            fail(f"{rid}: RoofVisual MUST use dedicated roof material mat_idx=4!")
        w_pts = [mb.verts[v] for mb in rm.values() for t, mi in zip(mb.tris, mb.mat_ids) if mi == 0 for v in t]
        r_pts = [mb.verts[v] for mb in rf.values() for t, mi in zip(mb.tris, mb.mat_ids) if mi == 4 for v in t]
        wall_max_z = max(p[2] for p in w_pts)
        roof_min_z = min(p[2] for p in r_pts)
        if wall_max_z <= roof_min_z + 1.0:
            fail(f"{rid}: sky gap wall_maxZ={wall_max_z:.2f} roof_minZ={roof_min_z:.2f}")
        if (
            min(p[0] for p in r_pts) > min(p[0] for p in w_pts)
            or max(p[0] for p in r_pts) < max(p[0] for p in w_pts)
            or min(p[1] for p in r_pts) > min(p[1] for p in w_pts)
            or max(p[1] for p in r_pts) < max(p[1] for p in w_pts)
        ):
            fail(f"{rid}: roof XY does not cover perimeter wall XY!")
        for mb in list(rm.values()) + list(rf.values()):
            for ts, te in mb.shell_ranges:
                sub = mb.tris[ts:te]
                if br._signed_volume(mb.verts, sub) <= 0.0:
                    fail(f"{rid}: inside-out shell")
                for a, b, c in sub:
                    if 0.5 * br._vlen(br._vcross(br._vsub(mb.verts[b], mb.verts[a]), br._vsub(mb.verts[c], mb.verts[a]))) <= 1e-7:
                        fail(f"{rid}: degen tri")
        pngs = br.generate_texture_pngs(rid, 256, 2026)
        if len(pngs) != 8:
            fail(f"{rid}: expected 8 PNGs, got {len(pngs)}")
        lumas = []
        for fn, data in pngs.items():
            w, h, px = _decode_png(data)
            ls = [0.2126 * r + 0.7152 * g + 0.0722 * b for r, g, b in px]
            mean = sum(ls) / len(ls); std = math.sqrt(sum((v - mean) ** 2 for v in ls) / len(ls))
            ed = max(sum(abs(ls[x] - ls[(h - 1) * w + x]) for x in range(w)) / w, sum(abs(ls[y * w] - ls[y * w + (w - 1)]) for y in range(h)) / h)
            if std < 8.0 or ed > 10.0:
                fail(f"{fn}: std={std:.2f} ed={ed:.2f}")
            if "albedo" in fn:
                if mean < 60.0:
                    fail(f"{fn}: dark luma={mean:.1f}")
                lumas.append(f"{mean:.0f}")
        print(f"OK {rid}: {s['shapeTag']}, clearDia={min_r*2:.1f}, tris={s['builtTriangles']}/16000 (room={s['roomTriangles']}, roof={s['roofTriangles']}), 8PNGs luma={','.join(lumas)}, degens=0, insideOut=0")
    print("PASS: validate_art08h_boss_rooms.py (4 distinct airtight shapes, separate roof/floor mats, >=64 dia, >=10 path)")


if __name__ == "__main__":
    main()
