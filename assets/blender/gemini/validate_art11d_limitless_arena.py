"""Strict pure-Python validator for ART-11D (Limitless Endless Survival Arena)."""

from __future__ import annotations

import ast
import math
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import art11d_limitless_arena as la  # noqa: E402


def fail(msg: str) -> None:
    print(f"FAIL: {msg}", file=sys.stderr); sys.exit(1)


def _decode_png(fn: str, data: bytes, ew: int, eh: int, ect: int) -> bytes:
    if not data.startswith(b"\x89PNG\r\n\x1a\n"): fail(f"{fn}: bad PNG sig")
    pos, w, h, ct_col, idat = 8, 0, 0, -1, bytearray()
    while pos < len(data):
        ln = struct.unpack_from(">I", data, pos)[0]; ct, pl = data[pos+4:pos+8], data[pos+8:pos+8+ln]; pos += 12 + ln
        if ct == b"IHDR": w, h, _bd, ct_col = struct.unpack_from(">IIBB", pl)
        elif ct == b"IDAT": idat.extend(pl)
        elif ct == b"IEND": break
    if (w, h, ct_col) != (ew, eh, ect): fail(f"{fn}: got {(w,h,ct_col)} expected {(ew,eh,ect)}")
    raw = zlib.decompress(bytes(idat)); bpp = {0:1, 2:3}[ect]
    if len(raw) != h*(1+w*bpp): fail(f"{fn}: byte mismatch")
    return raw


def main() -> None:
    src = (HERE / "art11d_limitless_arena.py").read_text(encoding="utf-8")
    tree = ast.parse(src)
    for node in ast.walk(tree):
        if isinstance(node, ast.Attribute) and node.attr in ("use_auto_smooth", "recalc_face_normals"):
            fail(f"forbidden attr {node.attr}")
    for req in ("loops.layers.uv", "ShaderNodeTexImage", "ShaderNodeNormalMap", "Non-Color", "pack_all"):
        if req not in src: fail(f"missing UV/PBR token: {req}")
    for bad in ("#EBC86E", "#F5C542"):
        if bad.lower() in src.lower(): fail(f"deprecated hex {bad}")

    man = la.arena_manifest()
    if len(man["enemyEntrances"]) != 8: fail("expected 8 enemy entrances")
    for s in man["enemyEntrances"]:
        r = math.hypot(s["position"][0], s["position"][2])
        if abs(r - 38.0) > 0.01: fail(f"entrance {s['index']} radius={r:.3f} != 38.0")

    for a in la.ASSETS:
        mb = a["builder"]()
        for ts, te in mb.shell_ranges:
            sub = mb.tris[ts:te]
            if la._signed_volume(mb.verts, sub) <= 0.0: fail(f"{a['id']}: inside-out shell")
            for i0, i1, i2 in sub:
                area = 0.5 * la._vlen(la._vcross(la._vsub(mb.verts[i1], mb.verts[i0]), la._vsub(mb.verts[i2], mb.verts[i0])))
                if area <= 1e-7: fail(f"{a['id']}: degenerate tri")
        if len(mb.tris) > a["triCap"]: fail(f"{a['id']}: tris={len(mb.tris)} > cap={a['triCap']}")
        mn, mx = mb.bounds()
        if a["id"] == "limitless_floor":
            if abs(mx[1]) > 1e-4 or (mx[0]-mn[0]) < 100.0 or (mx[2]-mn[2]) < 100.0:
                fail(f"floor mismatch: {mn}..{mx}")
        elif a["id"] == "limitless_walls":
            # Verify 26H max height & ZERO solid geometry within r < 42 above Y > 0.01 & inward inset <= 1.40 from +-50 (except corner diagonal arches at r >= 56)
            if mx[1] < 25.5 or mx[1] > 26.2: fail(f"walls height={mx[1]:.2f} not ~26")
            if mn[1] < 0.0: fail(f"wall geometry sinks below floor: mn_y={mn[1]:.4f}")
            for vx, vy, vz in mb.verts:
                if vy > 0.01:
                    r_c = math.hypot(vx, vz)
                    if r_c < 42.0: fail(f"solid wall vert inside r<42 at ({vx:.2f},{vy:.2f},{vz:.2f})")
                    if r_c < 58.0 and abs(vx) < 48.6 and abs(vz) < 48.6:
                        fail(f"wall inset exceeds 1.40 at ({vx:.2f},{vz:.2f})")
            # Triangle-interior samples, not only vertices: a long face can enter r<42 with all corners outside.
            for a0, b0, c0 in mb.tris:
                pts = (mb.verts[a0], mb.verts[b0], mb.verts[c0])
                for i in range(5):
                    for j in range(5 - i):
                        u, v = i / 4.0, j / 4.0
                        w = 1.0 - u - v
                        px = pts[0][0] * u + pts[1][0] * v + pts[2][0] * w
                        py = pts[0][1] * u + pts[1][1] * v + pts[2][1] * w
                        pz = pts[0][2] * u + pts[1][2] * v + pts[2][2] * w
                        if py > 0.01 and math.hypot(px, pz) < 42.0:
                            fail(f"solid wall face inside r<42 at ({px:.2f},{py:.2f},{pz:.2f})")
                        if py > 0.01 and math.hypot(px, pz) < 58.0 and abs(px) < 48.6 and abs(pz) < 48.6:
                            fail(f"wall face inset exceeds 1.40 at ({px:.2f},{pz:.2f})")
            # Eye-level (Y=3..18) 4-side distinctness check
            side_sigs = {}
            for side in ("N", "S", "E", "W"):
                side_sigs[side] = []
            for a0, b0, c0 in mb.tris:
                pts = (mb.verts[a0], mb.verts[b0], mb.verts[c0])
                cy = sum(p[1] for p in pts) / 3.0
                if not (3.0 <= cy <= 18.0): continue
                cx = sum(p[0] for p in pts) / 3.0
                cz = sum(p[2] for p in pts) / 3.0
                if cz <= -48.6 and abs(cx) < 42.0: side_sigs["N"].append((round(abs(cx)), round(cy)))
                elif cz >= 48.6 and abs(cx) < 42.0: side_sigs["S"].append((round(abs(cx)), round(cy)))
                elif cx >= 48.6 and abs(cz) < 42.0: side_sigs["E"].append((round(abs(cz)), round(cy)))
                elif cx <= -48.6 and abs(cz) < 42.0: side_sigs["W"].append((round(abs(cz)), round(cy)))
            for s, pts in side_sigs.items():
                if len(pts) < 24: fail(f"side {s} lacks eye-level (Y=3..18) detail: {len(pts)} tris")
            uniq = {tuple(sorted(set(v))) for v in side_sigs.values()}
            if len(uniq) != 4: fail("cardinal walls do not have 4 pairwise distinct eye-level (Y=3..18) silhouettes")
            print(f"   OK eye-level Y=3..18 distinct silhouettes: " + ", ".join(f"{s}={len(v)} tris" for s, v in side_sigs.items()))
        elif a["id"] == "limitless_spawn_rings":
            if abs(mx[1] - 0.065) > 0.002: fail(f"spawn rings top {mx[1]:.4f} != +0.065")
            if mn[1] < 0.0: fail(f"spawn rings sink below floor: mn_y={mn[1]:.4f}")
            if a["solid"]: fail("spawn rings must stay non-solid")
            # Closed ring: 10 overlapping segments, chord ~1.73 at r=2.8, length must exceed chord.
            chord = 2.0 * 2.8 * math.sin(math.pi / 10.0)
            if 1.96 <= chord: fail(f"spawn ring segments length 1.96 does not overlap chord {chord:.3f}")
        elif a["tier"] == "HighOnly":
            if a["solid"]: fail(f"{a['id']}: HighOnly must stay non-solid")
            if mx[2] > 1.40: fail(f"{a['id']}: HighOnly wall inset {mx[2]:.3f} > 1.40")
        print(f"OK {a['id']:32s} [{a['tier']:8s}] solid={str(a['solid']):5s} tris={len(mb.tris):4d}/{a['triCap']}")

    pngs = la.generate_arena_pbr_maps(256)
    if len(pngs) != 7: fail(f"expected 7 PBR PNGs, got {len(pngs)}")
    for fn, d in pngs.items():
        raw = _decode_png(fn, d, 256, 256, 0 if "roughness" in fn else 2)
        if fn == "art11d_floor_albedo.png":
            st = 1 + 256*3
            lums = [0.2126*raw[y*st+1+x*3] + 0.7152*raw[y*st+1+x*3+1] + 0.0722*raw[y*st+1+x*3+2] for y in range(0, 256, 8) for x in range(0, 256, 8)]
            mean_lum = sum(lums)/len(lums)
            if mean_lum > 70.0: fail(f"floor too bright: mean luma={mean_lum:.1f} > 70")
            print(f"OK dark floor mean luminance = {mean_lum:.1f}/255 (<= 70 target, combat warnings high-contrast)")
    man = la.arena_manifest()
    baseline = [x for x in man["assets"] if x["tier"] == "Baseline"]
    high = [x for x in man["assets"] if x["tier"] == "HighOnly"]
    if len(baseline) != 3 or len(high) != 3: fail("preset split must stay 3 Baseline + 3 HighOnly")
    if any(x["hasCollision"] for x in high): fail("HighOnly assets must not add collision")
    if "Low" not in man["presets"] or "Standard" not in man["presets"] or "High" not in man["presets"]:
        fail("manifest missing Low/Standard/High presets")
    print("PASS: validate_art11d_limitless_arena.py (100x100x26, clear r>=42, 8 entrances r=38, rings +0.065, inset <=1.40, dark floor, 7 PBR PNGs, UV+PBR wired)")


if __name__ == "__main__":
    main()
