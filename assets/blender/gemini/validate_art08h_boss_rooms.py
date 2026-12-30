"""Strict pure-Python validator for ART-08H Whole Boss Rooms (F25, F50, F75, F100)."""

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
    print(f"FAIL: {msg}", file=sys.stderr)
    sys.exit(1)


def _decode_png_rgb(data: bytes) -> tuple[int, int, list[tuple[int, int, int]]]:
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        fail("invalid PNG signature")
    pos, w, h, idat = 8, 0, 0, bytearray()
    while pos < len(data):
        ln = struct.unpack_from(">I", data, pos)[0]
        ct = data[pos + 4 : pos + 8]
        pl = data[pos + 8 : pos + 8 + ln]
        pos += 12 + ln
        if ct == b"IHDR":
            w, h, bd, ctype = struct.unpack_from(">IIBB", pl)
            if bd != 8 or ctype != 2:
                fail("expected 8-bit RGB PNG")
        elif ct == b"IDAT":
            idat.extend(pl)
        elif ct == b"IEND":
            break
    raw = zlib.decompress(bytes(idat))
    stride = 1 + w * 3
    px = [
        (raw[y * stride + 1 + x * 3], raw[y * stride + 2 + x * 3], raw[y * stride + 3 + x * 3])
        for y in range(h)
        for x in range(w)
    ]
    return w, h, px


def _luma_stats(px: list[tuple[int, int, int]], w: int, h: int) -> tuple[float, float, float]:
    lumas = [0.2126 * r + 0.7152 * g + 0.0722 * b for r, g, b in px]
    mean = sum(lumas) / len(lumas)
    std = math.sqrt(sum((v - mean) ** 2 for v in lumas) / len(lumas))
    top_bot = sum(abs(lumas[x] - lumas[(h - 1) * w + x]) for x in range(w)) / w
    left_right = sum(abs(lumas[y * w] - lumas[y * w + (w - 1)]) for y in range(h)) / h
    return mean, std, max(top_bot, left_right)


def _min_dist_origin_xy(cx: float, cy: float, sx: float, sy: float) -> float:
    nx = max(0.0, abs(cx) - sx * 0.5)
    ny = max(0.0, abs(cy) - sy * 0.5)
    return math.hypot(nx, ny)


def main() -> None:
    src = (HERE / "art08h_boss_rooms.py").read_text(encoding="utf-8")
    tree = ast.parse(src)
    defs = {n.name for n in ast.walk(tree) if isinstance(n, ast.FunctionDef)}
    for node in ast.walk(tree):
        if isinstance(node, ast.Attribute) and node.attr in ("use_auto_smooth", "recalc_face_normals"):
            fail(f"forbidden Blender 5.x attr/call: {node.attr}")
        if isinstance(node, ast.Call) and isinstance(node.func, ast.Name):
            fn = node.func.id
            if fn.startswith("_") and not fn.startswith("__") and fn not in defs:
                fail(f"undefined internal helper called: {fn}")

    for bad in ("#EBC86E", "#F5C542"):
        if bad.lower() in src.lower():
            fail(f"deprecated yellow/gold hex {bad} found")

    for rid in br.DEFAULT_ROOMS:
        s = br.layout_summary(rid)
        if rid == "f100_uncrowned_colonnade" and s["containsFalseSummitReveal"] is not False:
            fail("F100 room MUST keep containsFalseSummitReveal == False")
        if s["builtTriangles"] > 16000:
            fail(f"{rid}: builtTriangles={s['builtTriangles']} > 16000")
        if not s["roomMeshNames"] or not s["roofMeshNames"]:
            fail(f"{rid}: missing separate Room or RoofVisual meshes")

        # Lights cap check
        shadowed = sum(1 for l in s["lights"] if l["shadowed"])
        unshadowed = sum(1 for l in s["lights"] if not l["shadowed"])
        if shadowed > 1 or unshadowed > 4:
            fail(f"{rid}: lights cap exceeded (shadowed={shadowed}, unshadowed={unshadowed})")

        # Mathematical proof: NO non-floor collisionProxy enters r < 32.0 (64-stud open combat circle)
        min_clear_r = 999.0
        for p in s["collisionProxies"]:
            name = p["name"]
            if name == "Proxy_Floor":
                continue
            cx, cy, cz = p["centerBlender"]
            sx, sy, sz = p["sizeBlender"]
            if name == "Proxy_SouthGateLintel":
                # Overhead lintel clears 14-stud player path beneath
                if cz - sz * 0.5 < 14.0:
                    fail(f"{rid}: south gate lintel bottom < 14.0")
                continue
            d_org = _min_dist_origin_xy(cx, cy, sx, sy)
            min_clear_r = min(min_clear_r, d_org)
            if d_org < 32.0:
                fail(f"{rid}: proxy {name} encroaches combat circle (dist={d_org:.2f} < 32.0)")

        # Mathematical proof: walkable path >= 10.0 studs wide (X in [-5, 5]) from south entry to north gate
        ey = s["markers"]["entryPointBlender"][1]
        gy = s["markers"]["northGateBlender"][1]
        for p in s["collisionProxies"]:
            name = p["name"]
            if name in ("Proxy_Floor", "Proxy_SouthGateLintel"):
                continue
            cx, cy, cz = p["centerBlender"]
            sx, sy, sz = p["sizeBlender"]
            if (cx + sx * 0.5 > -5.0 and cx - sx * 0.5 < 5.0) and (cy + sy * 0.5 > ey and cy - sy * 0.5 < gy):
                fail(f"{rid}: proxy {name} blocks 10-stud south-to-north walkable path")

        # Outward winding, 0 degens, grounding, ZERO emissive floor materials!
        room_meshes, roof_meshes = br.ROOM_SPECS[rid].builder()
        fl = room_meshes["Floor"]
        if any(mi == 2 for mi in fl.mat_ids):
            fail(f"{rid}: Floor MUST NOT use emissive accent mat_idx=2!")
        room_min_z = min(min(v[2] for v in mb.verts) for name, mb in room_meshes.items() if name != "Floor")
        if abs(room_min_z) > 0.05:
            fail(f"{rid}: room geometry not grounded (minZ={room_min_z:.4f})")

        for mb in list(room_meshes.values()) + list(roof_meshes.values()):
            for ts, te in mb.shell_ranges:
                sub = mb.tris[ts:te]
                vol = br._signed_volume(mb.verts, sub)
                if vol <= 0.0:
                    fail(f"{rid}: inside-out/zero-volume shell vol={vol:.6f}")
                for a, b, c in sub:
                    va, vb, vc = mb.verts[a], mb.verts[b], mb.verts[c]
                    cr = br._vcross(br._vsub(vb, va), br._vsub(vc, va))
                    if 0.5 * br._vlen(cr) <= 1e-7:
                        fail(f"{rid}: degenerate triangle detected")

        # Seamless readable PBR PNG check (4 or 6 PNGs when dedicated cut-slab floor map present; test real 256x256 wrap!)
        pngs = br.generate_texture_pngs(rid, size=256, seed=2026)
        if len(pngs) not in (4, 6):
            fail(f"{rid}: expected 4 or 6 PNGs, got {len(pngs)}")
        albedo_lumas = []
        for fn, data in pngs.items():
            w, h, px = _decode_png_rgb(data)
            mean, std, edge_diff = _luma_stats(px, w, h)
            if (w, h) != (256, 256) or std < 8.0:
                fail(f"{fn}: bad PNG or low std={std:.2f}")
            if edge_diff > 10.0:
                fail(f"{fn}: seam jump too large (edge_diff={edge_diff:.2f} > 10.0)")
            if "albedo" in fn:
                if mean < 65.0:
                    fail(f"{fn}: albedo too dark (mean_luma={mean:.1f} < 65.0)")
                albedo_lumas.append(f"{mean:.0f}")

        print(
            f"OK {rid}: dims={int(s['widthStuds'])}x{int(s['depthStuds'])}x{int(s['heightStuds'])}, "
            f"clearDia={min_clear_r * 2.0:.1f} (>64), tris={s['builtTriangles']}/16000 "
            f"(room={s['roomTriangles']}, roof={s['roofTriangles']}), "
            f"proxies={len(s['collisionProxies'])}, lights={shadowed}S+{unshadowed}U, "
            f"albedoLuma={','.join(albedo_lumas)}, degens=0, insideOut=0"
        )

    print("PASS: validate_art08h_boss_rooms.py (AST, clear >=64-stud circle, >=10-stud path, 0 floor tells, seamless PNGs, F100 no-reveal)")


if __name__ == "__main__":
    main()
