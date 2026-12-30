"""Strict pure-Python validator for ART-08I Forgotten Depths (F6-F25) 4 Special Rooms."""

from __future__ import annotations

import ast
import math
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import art08i_depths_special_rooms as sp  # noqa: E402


def fail(msg: str) -> None:
    print(f"FAIL: {msg}", file=sys.stderr)
    sys.exit(1)


def _decode_png(data: bytes) -> tuple[int, int, list[tuple[int, int, int]]]:
    pos, w, h, idat = 8, 0, 0, bytearray()
    while pos < len(data):
        ln = struct.unpack_from(">I", data, pos)[0]
        ct, pl = data[pos + 4 : pos + 8], data[pos + 8 : pos + 8 + ln]
        pos += 12 + ln
        if ct == b"IHDR":
            w, h, _, _ = struct.unpack_from(">IIBB", pl)
        elif ct == b"IDAT":
            idat.extend(pl)
        elif ct == b"IEND":
            break
    raw = zlib.decompress(bytes(idat))
    st = 1 + w * 3
    return w, h, [(raw[y * st + 1 + x * 3], raw[y * st + 2 + x * 3], raw[y * st + 3 + x * 3]) for y in range(h) for x in range(w)]


def main() -> None:
    src = (HERE / "art08i_depths_special_rooms.py").read_text(encoding="utf-8")
    tree = ast.parse(src)
    defs = {n.name for n in ast.walk(tree) if isinstance(n, ast.FunctionDef)}
    for node in ast.walk(tree):
        if isinstance(node, ast.Attribute) and node.attr in ("use_auto_smooth", "recalc_face_normals"):
            fail(f"forbidden Blender 5.x attr: {node.attr}")
        if isinstance(node, ast.Call) and isinstance(node.func, ast.Name) and node.func.id.startswith("_") and not node.func.id.startswith("__") and node.func.id not in defs:
            fail(f"undefined helper: {node.func.id}")
    for bad in ("#EBC86E", "#F5C542"):
        if bad.lower() in src.lower():
            fail(f"deprecated hex {bad}")

    for rid in sp.DEFAULT_ROOMS:
        s = sp.layout_summary(rid)
        if s["builtTriangles"] > 16000 or not s["roomMeshNames"] or not s["roofMeshNames"]:
            fail(f"{rid}: bad tris or missing Room/RoofVisual")
        if sum(1 for l in s["lights"] if l["shadowed"]) > 1 or sum(1 for l in s["lights"] if not l["shadowed"]) > 4:
            fail(f"{rid}: lights cap exceeded")

        # Verify walkable path >= 10.0 studs (X in [-5, +5]) clear of blocking proxies (except floors/terraces/overhead lintel)
        ey, gy = s["markers"]["entryPointBlender"][1], s["markers"]["northGateBlender"][1]
        for p in s["collisionProxies"]:
            nm = p["name"]
            if "Floor" in nm or "Terrace" in nm or nm == "Proxy_SouthGateLintel":
                continue
            cx, cy, _ = p["centerBlender"]
            sx, sy, _ = p["sizeBlender"]
            if (cx + sx * 0.5 > -5.0 and cx - sx * 0.5 < 5.0) and (cy + sy * 0.5 > ey and cy - sy * 0.5 < gy):
                fail(f"{rid}: proxy {nm} blocks 10-stud corridor")

        rm, rf = sp.ROOM_SPECS[rid].builder()
        fl = rm.get("Floor") or rm.get("FloorAndTerrace")
        if fl is None or any(mi == 2 for mi in fl.mat_ids):
            fail(f"{rid}: Floor has emissive mat_idx=2!")
        for mb in list(rm.values()) + list(rf.values()):
            for ts, te in mb.shell_ranges:
                sub = mb.tris[ts:te]
                if sp._signed_volume(mb.verts, sub) <= 0.0:
                    fail(f"{rid}: inside-out shell")
                for a, b, c in sub:
                    if 0.5 * sp._vlen(sp._vcross(sp._vsub(mb.verts[b], mb.verts[a]), sp._vsub(mb.verts[c], mb.verts[a]))) <= 1e-7:
                        fail(f"{rid}: degen tri")
        pngs = sp.generate_texture_pngs(rid, 64, 2026)
        lumas = []
        for fn, data in pngs.items():
            w, h, px = _decode_png(data)
            ls = [0.2126 * r + 0.7152 * g + 0.0722 * b for r, g, b in px]
            mean = sum(ls) / len(ls)
            std = math.sqrt(sum((v - mean) ** 2 for v in ls) / len(ls))
            ed = max(sum(abs(ls[x] - ls[(h - 1) * w + x]) for x in range(w)) / w, sum(abs(ls[y * w] - ls[y * w + (w - 1)]) for y in range(h)) / h)
            if std < 8.0 or ed > 10.0:
                fail(f"{fn}: std={std:.2f} ed={ed:.2f}")
            if "albedo" in fn:
                if mean < 65.0:
                    fail(f"{fn}: dark luma={mean:.1f}")
                lumas.append(f"{mean:.0f}")
        print(f"OK {rid}: {s['shapeTag']}, {int(s['widthStuds'])}x{int(s['depthStuds'])}x{int(s['heightStuds'])}, tris={s['builtTriangles']}/16000 (room={s['roomTriangles']}, roof={s['roofTriangles']}), luma={','.join(lumas)}, degens=0, insideOut=0")

    print("PASS: validate_art08i_depths_special_rooms.py (4/4 Depths special rooms, >=10 path, 0 floor tells, seamless PNGs)")


if __name__ == "__main__":
    main()
