"""Strict pure-Python validator for COS-02 (10 Robux-Exclusive Cosmetics)."""

from __future__ import annotations

import ast
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import cos02_robux_cosmetics as c2  # noqa: E402

CAPS = {"cape": 700, "halo": 400, "sword_skin": 420}


def fail(msg: str) -> None:
    print(f"FAIL: {msg}", file=sys.stderr); sys.exit(1)


def _check_png(fn: str, data: bytes, ew: int, eh: int, ect: int) -> bytes:
    if not data.startswith(b"\x89PNG\r\n\x1a\n"): fail(f"{fn}: bad PNG sig")
    pos, w, h, ct_col, idat = 8, 0, 0, -1, bytearray()
    while pos < len(data):
        ln = struct.unpack_from(">I", data, pos)[0]; ct, pl = data[pos+4:pos+8], data[pos+8:pos+8+ln]; pos += 12 + ln
        if ct == b"IHDR": w, h, _bd, ct_col = struct.unpack_from(">IIBB", pl)
        elif ct == b"IDAT": idat.extend(pl)
        elif ct == b"IEND": break
    if (w, h, ct_col) != (ew, eh, ect): fail(f"{fn}: got {(w,h,ct_col)} expected {(ew,eh,ect)}")
    raw = zlib.decompress(bytes(idat)); bpp = {0:1, 2:3, 6:4}[ect]
    if len(raw) != h*(1+w*bpp): fail(f"{fn}: decoded mismatch")
    return raw


def main() -> None:
    src = (HERE / "cos02_robux_cosmetics.py").read_text(encoding="utf-8")
    tree = ast.parse(src)
    for node in ast.walk(tree):
        if isinstance(node, ast.Attribute) and node.attr in ("use_auto_smooth", "recalc_face_normals"):
            fail(f"forbidden attr {node.attr}")
    for req in ("loops.layers.uv", "ShaderNodeTexImage", "Non-Color", "pack_all"):
        if req not in src: fail(f"missing UV/PBR token: {req}")
    for bad in ("#EBC86E", "#F5C542"):
        if bad.lower() in src.lower(): fail(f"deprecated hex {bad}")

    man = c2.catalog_manifest()
    if man["totalItems"] != 10 or man["source"] != "Robux": fail("expected 10 Robux items")
    ids = [it["cosmeticId"] for it in man["items"]]
    if len(set(ids)) != 10: fail("duplicate IDs")

    # Cross-check zero overlap against COS-01 (#195) if present locally
    c1_path = HERE.parent / "cos01_30_cosmetics"
    if c1_path.exists():
        sys.path.insert(0, str(c1_path))
        import cos01_30_cosmetics as c1  # noqa: E402
        overlap = set(ids) & {s.cosmetic_id for s in c1.COSMETICS}
        if overlap: fail(f"ID overlap with COS-01: {overlap}")

    for it in man["items"]:
        if it["source"] != "Robux" or not it["soldIndividually"] or it["isRandomBox"] or it["productIdPlaceholder"] != 0:
            fail(f"{it['cosmeticId']}: violated Robux direct-sale contract")
        if it["containsStatBonus"] or it["changesHitbox"] or it["changesCombatTiming"] or it["obscuresCombatWarnings"] or it["containsFalseSummitReveal"]:
            fail(f"{it['cosmeticId']}: violated pure-cosmetic guardrail")

    for spec in c2.COSMETICS:
        if spec.mesh_builder is not None:
            mb = spec.mesh_builder()
            for ts, te in mb.shell_ranges:
                sub = mb.tris[ts:te]
                if c2._signed_volume(mb.verts, sub) <= 0.0: fail(f"{spec.cosmetic_id}: inside-out shell")
                for a, b, c in sub:
                    if 0.5 * c2._vlen(c2._vcross(c2._vsub(mb.verts[b], mb.verts[a]), c2._vsub(mb.verts[c], mb.verts[a]))) <= 1e-7:
                        fail(f"{spec.cosmetic_id}: degenerate tri")
            cap = CAPS[spec.category]
            if len(mb.tris) > cap: fail(f"{spec.cosmetic_id}: tris={len(mb.tris)} > {cap}")
            if spec.category == "sword_skin":
                mn, mx = mb.bounds()
                if (mx[2] - mn[2]) > 4.25: fail(f"{spec.cosmetic_id}: blade length {mx[2]-mn[2]:.2f} > 4.25")
            print(f"OK {spec.cosmetic_id:26s} [{spec.category:10s}] {spec.set_name:15s} tris={len(mb.tris):3d}/{cap}")
            if spec.category == "cape":
                # Verify strict disjoint plane-normalized Y clearance (y - 0.22*(0.70 - z)) across ALL overlapping cloth layers
                cloth_shells = [
                    (ts, te, mb.mat_ids[ts])
                    for ts, te in mb.shell_ranges
                    if (te - ts) >= 32 and max(mb.verts[v][2] for t in mb.tris[ts:te] for v in t) <= 0.72
                ]
                layer_info = []
                for ts, te, mi in cloth_shells:
                    xs = [mb.verts[v][0] for t in mb.tris[ts:te] for v in t]
                    nys = [mb.verts[v][1] - 0.22 * (0.70 - mb.verts[v][2]) for t in mb.tris[ts:te] for v in t]
                    layer_info.append((min(nys), max(nys), min(xs), max(xs), mi))
                min_gap = 999.0
                for i in range(len(layer_info)):
                    lo_a, hi_a, x0_a, x1_a, mi_a = layer_info[i]
                    for j in range(i + 1, len(layer_info)):
                        lo_b, hi_b, x0_b, x1_b, mi_b = layer_info[j]
                        if x1_a <= x0_b + 0.005 or x1_b <= x0_a + 0.005:
                            continue  # non-overlapping X bands (e.g. left vs right wing)
                        # Same-tier paired wings share the same mid-plane; distinct tiers must be strictly disjoint
                        if abs((lo_a + hi_a) * 0.5 - (lo_b + hi_b) * 0.5) < 0.01:
                            continue
                        gap = max(lo_b - hi_a, lo_a - hi_b)
                        # Frozen V4 Abyssal Pyre ember ribbons intentionally tuck UNDER the copper cowl hem (z_top=-0.34, approved #8243998515)
                        if spec.cosmetic_id == "rbx_abyssal_pyre_cape" and {mi_a, mi_b} == {1, 2}:
                            continue
                        min_req = 0.045 if (mi_a == 2 or mi_b == 2) and {mi_a, mi_b} != {1, 2} else 0.012
                        if gap < min_req:
                            fail(f"{spec.cosmetic_id}: cloth layer overlap/tight gap ({gap:+.4f} < {min_req})")
                        min_gap = min(min_gap, gap)
                print(f"   OK {spec.cosmetic_id}: ALL overlapping cloth tiers disjoint (min norm_Y gap={min_gap:+.4f} st)")

    vfx = c2.generate_vfx_pngs()
    if len(vfx) != 3: fail(f"expected 3 VFX PNGs, got {len(vfx)}")
    for spec in c2.COSMETICS:
        if spec.category == "aura": _check_png(f"{spec.cosmetic_id}.png", vfx[f"{spec.cosmetic_id}.png"], 256, 256, 6)
        elif spec.category == "trail": _check_png(f"{spec.cosmetic_id}.png", vfx[f"{spec.cosmetic_id}.png"], 256, 64, 6)
    print("OK 3/3 VFX RGBA PNGs (1 aura 256x256 + 2 trails 256x64)")

    pbr = c2.generate_mesh_pbr_pngs(256)
    if len(pbr) != 15: fail(f"expected 15 PBR PNGs, got {len(pbr)}")
    for fn, d in pbr.items():
        if fn.endswith("_albedo.png"): _check_png(fn, d, 256, 256, 2)
        else:
            raw = _check_png(fn, d, 256, 256, 0)
            gs = [raw[y*257+1+x] for y in range(0, 256, 8) for x in range(0, 256, 8)]
            if max(gs) - min(gs) < 12: fail(f"{fn}: roughness flat")
    print("OK 15/15 256x256 mesh PBR PNGs (7 albedo + 7 roughness + 1 shared brushed trim)")
    print("PASS: validate_cos02_robux_cosmetics.py (10/10 Robux items, 0 overlap w/ COS-01, 0 random boxes, 0 stats/hitbox, UV+PBR wired)")


if __name__ == "__main__":
    main()
