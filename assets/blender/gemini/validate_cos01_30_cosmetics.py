"""Strict pure-Python validator for COS-01 (30 Purely Visual Cosmetics)."""

from __future__ import annotations

import ast
from collections import Counter
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import cos01_30_cosmetics as cs  # noqa: E402


CAPS = {"cape": 450, "halo": 400, "armor_skin": 1800, "sword_skin": 420}
EXPECTED_COUNTS = {"cape": 5, "halo": 5, "aura": 5, "trail": 5, "armor_skin": 5, "sword_skin": 5}


def fail(msg: str) -> None:
    print(f"FAIL: {msg}", file=sys.stderr); sys.exit(1)


def _check_png(fn: str, data: bytes, ew: int, eh: int, ect: int) -> bytes:
    if not data.startswith(b"\x89PNG\r\n\x1a\n"):
        fail(f"{fn}: bad PNG signature")
    pos, w, h, ct_col, idat = 8, 0, 0, -1, bytearray()
    while pos < len(data):
        ln = struct.unpack_from(">I", data, pos)[0]
        ct, pl = data[pos + 4 : pos + 8], data[pos + 8 : pos + 8 + ln]
        pos += 12 + ln
        if ct == b"IHDR":
            w, h, bd, ct_col = struct.unpack_from(">IIBB", pl)
        elif ct == b"IDAT":
            idat.extend(pl)
        elif ct == b"IEND":
            break
    if (w, h, ct_col) != (ew, eh, ect):
        fail(f"{fn}: got {(w, h, ct_col)} expected {(ew, eh, ect)}")
    bpp = {0: 1, 2: 3, 6: 4}[ect]
    raw = zlib.decompress(bytes(idat))
    if len(raw) != h * (1 + w * bpp):
        fail(f"{fn}: bad decoded byte count")
    return raw


def _check_png_rgba(fn: str, data: bytes, ew: int, eh: int) -> None:
    _check_png(fn, data, ew, eh, 6)


def _tri_plane(verts, tri):
    a, b, c = (verts[i] for i in tri)
    n = cs._vcross(cs._vsub(b, a), cs._vsub(c, a))
    ln = cs._vlen(n)
    if ln <= 1e-8:
        return None
    n = (n[0] / ln, n[1] / ln, n[2] / ln)
    return n, cs._vdot(n, a)


def _triangles_overlap(ta, tb, normal) -> bool:
    """Project both triangles onto the dominant plane axes and test edge overlap."""
    axis = max(range(3), key=lambda i: abs(normal[i]))
    axes = [i for i in range(3) if i != axis]

    def proj(tri):
        return [(p[axes[0]], p[axes[1]]) for p in tri]

    def edges(poly):
        return list(zip(poly, poly[1:] + poly[:1]))

    def separated(pa, pb) -> bool:
        for poly_a, poly_b in ((pa, pb), (pb, pa)):
            for (x1, y1), (x2, y2) in edges(poly_a):
                nx, ny = y1 - y2, x2 - x1
                a_vals = [nx * x + ny * y for x, y in poly_a]
                b_vals = [nx * x + ny * y for x, y in poly_b]
                if max(a_vals) < min(b_vals) - 1e-5 or max(b_vals) < min(a_vals) - 1e-5:
                    return True
        return False

    return not separated(proj(ta), proj(tb))


def _point_in_tri_xy(px: float, py: float, tri: list) -> bool:
    (ax, ay), (bx, by), (cx, cy) = ((p[0], p[1]) for p in tri)
    v0x, v0y = cx - ax, cy - ay
    v1x, v1y = bx - ax, by - ay
    v2x, v2y = px - ax, py - ay
    dot00 = v0x * v0x + v0y * v0y
    dot01 = v0x * v1x + v0y * v1y
    dot02 = v0x * v2x + v0y * v2y
    dot11 = v1x * v1x + v1y * v1y
    dot12 = v1x * v2x + v1y * v2y
    denom = dot00 * dot11 - dot01 * dot01
    if abs(denom) <= 1e-12:
        return False
    u = (dot11 * dot02 - dot01 * dot12) / denom
    v = (dot00 * dot12 - dot01 * dot02) / denom
    return u >= -1e-5 and v >= -1e-5 and (u + v) <= 1.0 + 1e-5


def _cuirass_covers_xy(mb, px: float, py: float) -> bool:
    for tri in mb.tris:
        pts = [mb.verts[i] for i in tri]
        if _point_in_tri_xy(px, py, pts):
            return True
    return False


def _check_mixed_coplanar(cosmetic_id: str, pmap: dict) -> None:
    """Fail when faces of two materials share a plane and overlap in area."""
    for nm, mb in pmap.items():
        planes: list[tuple[int, tuple, float, list]] = []
        for tri, mat in zip(mb.tris, mb.mat_ids):
            plane = _tri_plane(mb.verts, tri)
            if plane is None:
                continue
            n, d = plane
            planes.append((mat, n, d, [mb.verts[i] for i in tri]))
        for i, (mat_a, na, da, ta) in enumerate(planes):
            for mat_b, nb, db, tb in planes[i + 1 :]:
                if mat_a == mat_b:
                    continue
                if abs(cs._vdot(na, nb)) < 0.995:
                    continue
                if abs(da - db) > 0.004 and abs(da + db) > 0.004:
                    continue
                if _triangles_overlap(ta, tb, na):
                    fail(f"{cosmetic_id}.{nm}: coplanar mixed-material faces")


def main() -> None:
    src = (HERE / "cos01_30_cosmetics.py").read_text(encoding="utf-8")
    tree = ast.parse(src)
    for node in ast.walk(tree):
        if isinstance(node, ast.Attribute) and node.attr in ("use_auto_smooth", "recalc_face_normals"):
            fail(f"forbidden attr {node.attr}")
    for req_token in ("loops.layers.uv", "ShaderNodeTexImage", "Non-Color", "pack_all"):
        if req_token not in src:
            fail(f"missing required V1.1 UV/PBR wiring token: {req_token}")
    for bad in ("#EBC86E", "#F5C542"):
        if bad.lower() in src.lower():
            fail(f"deprecated hex {bad}")

    man = cs.catalog_manifest()
    if man["totalItems"] != 30 or man["campaignFloorCap"] != 100:
        fail(f"unexpected totalItems={man['totalItems']}")
    counts = Counter(it["category"] for it in man["items"])
    if dict(counts) != EXPECTED_COUNTS:
        fail(f"category mismatch: {dict(counts)}")
    ids = [it["cosmeticId"] for it in man["items"]]
    if len(set(ids)) != 30:
        fail("duplicate cosmeticId")

    for spec in cs.COSMETICS:
        if spec.mesh_builder is not None:
            built = spec.mesh_builder()
            pmap = built if isinstance(built, dict) else {spec.cosmetic_id: built}
            tot = 0
            for nm, mb in pmap.items():
                tot += len(mb.tris)
                for ts, te in mb.shell_ranges:
                    sub = mb.tris[ts:te]
                    if cs._signed_volume(mb.verts, sub) <= 0.0:
                        fail(f"{spec.cosmetic_id}.{nm}: inside-out shell")
                    for a, b, c in sub:
                        if 0.5 * cs._vlen(cs._vcross(cs._vsub(mb.verts[b], mb.verts[a]), cs._vsub(mb.verts[c], mb.verts[a]))) <= 1e-7:
                            fail(f"{spec.cosmetic_id}.{nm}: degenerate tri")
            cap = CAPS[spec.category]
            if tot > cap:
                fail(f"{spec.cosmetic_id}: tris={tot} > {cap}")
            if spec.category == "sword_skin":
                mn, mx = built.bounds()
                if (mx[2] - mn[2]) > 4.25:
                    fail(f"{spec.cosmetic_id}: blade too long {mx[2] - mn[2]:.2f}")
                if abs(mn[2]) > 1.0 or mn[2] > -0.4:
                    fail(f"{spec.cosmetic_id}: grip is not near z=0 ({mn[2]:.2f})")
            if spec.category == "cape":
                mn, mx = built.bounds()
                if (mx[0] - mn[0]) < 1.55:
                    fail(f"{spec.cosmetic_id}: cape too narrow to cover the back ({mx[0] - mn[0]:.2f})")
                if (mx[2] - mn[2]) < 1.8:
                    fail(f"{spec.cosmetic_id}: cape too short ({mx[2] - mn[2]:.2f})")
            if spec.category == "halo" and spec.cosmetic_id == "halo_plumb_orrery":
                mn, _mx = built.bounds()
                if mn[2] < 0.02:
                    fail(f"{spec.cosmetic_id}: orrery dips into the head (min z {mn[2]:.2f})")
            if spec.category == "armor_skin":
                helmet = pmap["Helmet"]
                hmn, hmx = helmet.bounds()
                # 1.2 head corners sit at radius 0.849. The shell must clear those corners and the chin.
                if hmx[0] < 0.86 or hmx[1] < 0.86 or hmn[0] > -0.86 or hmn[1] > -0.86:
                    fail(f"{spec.cosmetic_id}: helmet does not clear the 1.2 reference head corners")
                if hmn[2] > -0.60:
                    fail(f"{spec.cosmetic_id}: helmet leaves the chin uncovered (min z {hmn[2]:.2f})")
                for piece, mb in pmap.items():
                    if piece.endswith("Gauntlet") or piece.endswith("Greave") or piece.endswith("Pauldron"):
                        pmn, pmx = mb.bounds()
                        # 1.0 limb corners sit at radius 0.707.
                        if pmx[0] < 0.74 or pmx[1] < 0.74 or pmn[0] > -0.74 or pmn[1] > -0.74:
                            fail(f"{spec.cosmetic_id}.{piece}: limb shell does not clear the reference limb corners")
                cuirass = pmap["Cuirass"]
                # UpperTorso is 2.0 x 1.0 in XY. An ellipse of 1.18 x 0.70 is only ~0.37 deep at x=1.0.
                for sx, sy in ((1.0, 1.0), (1.0, -1.0), (-1.0, 1.0), (-1.0, -1.0)):
                    if not _cuirass_covers_xy(cuirass, sx * 1.02, sy * 0.52):
                        fail(f"{spec.cosmetic_id}: cuirass leaves the torso corner bare at ({sx * 1.02:.2f}, {sy * 0.52:.2f})")
                # ArmorSlots seats the cuirass at UpperTorso (0, -0.2, 0). After that
                # shift the 1.6-tall torso spans local z -0.60..1.00, including the top corners.
                corner_verts = [v for v in cuirass.verts if abs(v[0]) >= 1.00 and abs(v[1]) >= 0.48]
                if not corner_verts:
                    fail(f"{spec.cosmetic_id}: cuirass has no verts at the torso corners")
                z_hi = max(v[2] for v in corner_verts)
                z_lo = min(v[2] for v in corner_verts)
                if z_hi < 1.02:
                    fail(f"{spec.cosmetic_id}: cuirass leaves the top torso corners bare after the -0.2 attach (max corner z {z_hi:.2f})")
                if z_lo > -0.60:
                    fail(f"{spec.cosmetic_id}: cuirass leaves the bottom torso corners bare after the -0.2 attach (min corner z {z_lo:.2f})")
            if spec.category == "cape":
                mn, _mx = built.bounds()
                if mn[1] < 0.52:
                    fail(f"{spec.cosmetic_id}: cape enters the torso back (min y {mn[1]:.2f})")
            _check_mixed_coplanar(spec.cosmetic_id, pmap)
            print(f"OK {spec.cosmetic_id:28s} [{spec.category:10s}] {spec.earned_tier:8s} tris={tot:4d}/{cap}")

    pngs = cs.generate_vfx_pngs()
    if len(pngs) != 10:
        fail(f"expected 10 VFX RGBA PNGs, got {len(pngs)}")
    for spec in cs.COSMETICS:
        if spec.category == "aura":
            _check_png_rgba(f"{spec.cosmetic_id}.png", pngs[f"{spec.cosmetic_id}.png"], 256, 256)
            print(f"OK {spec.cosmetic_id:28s} [aura      ] {spec.earned_tier:8s} 256x256 RGBA")
        elif spec.category == "trail":
            _check_png_rgba(f"{spec.cosmetic_id}.png", pngs[f"{spec.cosmetic_id}.png"], 256, 64)
            print(f"OK {spec.cosmetic_id:28s} [trail     ] {spec.earned_tier:8s} 256x64 RGBA")

    pbr_pngs = cs.generate_mesh_pbr_pngs(256)
    if len(pbr_pngs) != 41:
        fail(f"expected 41 mesh PBR PNGs, got {len(pbr_pngs)}")
    stride_g = 1 + 256
    for fn, data in sorted(pbr_pngs.items()):
        if fn.endswith("_albedo.png"):
            _check_png(fn, data, 256, 256, 2)
        else:
            raw_g = _check_png(fn, data, 256, 256, 0)
            gs = [raw_g[y * stride_g + 1 + x] for y in range(0, 256, 8) for x in range(0, 256, 8)]
            if max(gs) - min(gs) < 12:
                fail(f"{fn}: roughness span too flat ({max(gs) - min(gs)})")
    print("OK 41/41 256x256 mesh PBR PNGs (20 body albedo RGB + 20 body roughness L + 1 shared brushed trim roughness L)")

    for it in man["items"]:
        if it["containsStatBonus"] or it["changesHitbox"] or it["changesCombatTiming"] or it["containsFalseSummitReveal"] or not it["earnedGameplayOnly"]:
            fail(f"{it['cosmeticId']}: violated pure-cosmetic guardrail")
    print("PASS: validate_cos01_30_cosmetics.py (30/30 distinct cosmetics, 0 stats, 0 hitbox changes, 0 degens, 0 inside-out, 10 VFX RGBA PNGs, 41 PBR PNGs, UV+PBR wired)")


if __name__ == "__main__":
    main()
