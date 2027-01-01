"""Strict pure-Python validator for ART-10 (High Graphics Preset Fidelity F1–F100)."""

from __future__ import annotations

import ast
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import art10_high_graphics_details as hg  # noqa: E402


def fail(msg: str) -> None:
    print(f"FAIL: {msg}", file=sys.stderr)
    sys.exit(1)


def _decode_png(fn: str, data: bytes, ew: int, eh: int, ect: int) -> bytes:
    if not data.startswith(b"\x89PNG\r\n\x1a\n"):
        fail(f"{fn}: bad PNG signature")
    pos, w, h, ct_col, idat = 8, 0, 0, -1, bytearray()
    while pos < len(data):
        ln = struct.unpack_from(">I", data, pos)[0]
        ct, pl = data[pos + 4 : pos + 8], data[pos + 8 : pos + 8 + ln]
        pos += 12 + ln
        if ct == b"IHDR":
            w, h, _bd, ct_col = struct.unpack_from(">IIBB", pl)
        elif ct == b"IDAT":
            idat.extend(pl)
        elif ct == b"IEND":
            break
    if (w, h, ct_col) != (ew, eh, ect):
        fail(f"{fn}: got {(w, h, ct_col)} expected {(ew, eh, ect)}")
    bpp = 3 if ect == 2 else 1
    raw = zlib.decompress(bytes(idat))
    if len(raw) != h * (1 + w * bpp):
        fail(f"{fn}: bad decoded byte count {len(raw)}")
    return raw


def main() -> None:
    src = (HERE / "art10_high_graphics_details.py").read_text(encoding="utf-8")
    tree = ast.parse(src)
    for node in ast.walk(tree):
        if isinstance(node, ast.Attribute) and node.attr in ("use_auto_smooth", "recalc_face_normals"):
            fail(f"forbidden Blender attr {node.attr}")
    for req_token in ("loops.layers.uv", "ShaderNodeTexImage", "ShaderNodeNormalMap", "Non-Color", "pack_all"):
        if req_token not in src:
            fail(f"missing required V1.1 UV/PBR wiring token: {req_token}")
    for bad in ("#EBC86E", "#F5C542"):
        if bad.lower() in src.lower():
            fail(f"deprecated hex {bad}")

    man = hg.high_graphics_manifest()
    if man["campaignFloorCap"] != 100 or len(man["perFloorCoverage"]) != 100:
        fail("campaignFloorCap/perFloorCoverage must cover strictly F1..F100")
    floors = [x["floor"] for x in man["perFloorCoverage"]]
    if floors != list(range(1, 101)):
        fail("perFloorCoverage floor sequence mismatch")
    if man["realmCount"] != 5 or man["assetCount"] != 20 or man["textureCount"] != 15:
        fail(f"unexpected counts realms={man['realmCount']} assets={man['assetCount']} tex={man['textureCount']}")

    # Check every additive 3D asset strictly
    for ri, realm in enumerate(hg.REALMS):
        for role_name, cap, builder, mount_zone in hg.ROLE_SPECS:
            aid = f"high_{realm.realm_id}_{role_name}"
            mb = builder(ri)
            for ts, te in mb.shell_ranges:
                sub = mb.tris[ts:te]
                if hg._signed_volume(mb.verts, sub) <= 0.0:
                    fail(f"{aid}: inside-out shell")
                for a, b, c in sub:
                    area = 0.5 * hg._vlen(hg._vcross(hg._vsub(mb.verts[b], mb.verts[a]), hg._vsub(mb.verts[c], mb.verts[a])))
                    if area <= 1e-7:
                        fail(f"{aid}: degenerate tri")
            if len(mb.tris) > cap:
                fail(f"{aid}: tris={len(mb.tris)} > cap={cap}")
            mn, mx = mb.bounds()
            if mount_zone.startswith("wall"):
                if mx[1] > hg.WALL_INSET_MAX:
                    fail(f"{aid}: wall inset {mx[1]:.4f} > {hg.WALL_INSET_MAX}")
                if mn[1] < -0.05:
                    fail(f"{aid}: protrudes behind wall plane mn_y={mn[1]:.4f}")
            else:
                rad = max(abs(mn[0]), abs(mx[0]), abs(mn[1]), abs(mx[1]))
                if rad > 1.35:
                    fail(f"{aid}: pillar collar radius {rad:.4f} > 1.35")
            print(f"OK {aid:46s} tris={len(mb.tris):3d}/{cap} zone={mount_zone:11s} inset/r={mx[1] if mount_zone.startswith('wall') else max(abs(mn[0]),abs(mx[0]),abs(mn[1]),abs(mx[1])):.3f}")

    # Check guardrail flags & lighting caps
    for a in man["assets"]:
        if a["hasCollision"] or a["changesCollisionGeometry"] or a["isFloorOverlay"] or a["castShadow"] or a["containsFalseSummitReveal"]:
            fail(f"{a['assetId']}: violated additive HighOnly guardrail")
        if a["trimMetallic"] != 0.82:
            fail(f"{a['assetId']}: trimMetallic={a['trimMetallic']} != 0.82")
    for r in man["realms"]:
        la = r["lightingAccent"]
        if la["maxPerRoom"] > 4 or la["shadows"] or la["rangeStuds"] > 14.0 or la["brightness"] > 1.4:
            fail(f"{r['realmId']}: lighting accent exceeds mobile budget")

    # Check marble vein sparsity on Fallen Kingdom (< 12%)
    fk = [r for r in hg.REALMS if r.realm_id == "fallen_kingdom"][0]
    vein_ratio = hg.measure_vein_ratio(fk, size=128)
    if vein_ratio >= 0.12 or vein_ratio <= 0.01:
        fail(f"fallen_kingdom marble vein ratio {vein_ratio:.4f} outside (0.01, 0.12)")
    print(f"OK fallen_kingdom sparse marble vein coverage = {vein_ratio * 100:.2f}% (<12% target)")

    # Validate all 15 512x512 seamless PBR PNGs
    for realm in hg.REALMS:
        maps = hg.generate_realm_pbr_maps(realm, size=hg.TEX_SIZE)
        if len(maps) != 3:
            fail(f"{realm.realm_id}: expected 3 PBR maps, got {len(maps)}")
        alb_raw = _decode_png(f"art10_{realm.realm_id}_albedo.png", maps[f"art10_{realm.realm_id}_albedo.png"], hg.TEX_SIZE, hg.TEX_SIZE, 2)
        rgh_raw = _decode_png(f"art10_{realm.realm_id}_roughness.png", maps[f"art10_{realm.realm_id}_roughness.png"], hg.TEX_SIZE, hg.TEX_SIZE, 0)
        nrm_raw = _decode_png(f"art10_{realm.realm_id}_normal.png", maps[f"art10_{realm.realm_id}_normal.png"], hg.TEX_SIZE, hg.TEX_SIZE, 2)
        # Ensure normal map is Z-up biased (mean blue > 180), has crisp XY relief (span >= 40), and roughness varies
        stride_n = 1 + hg.TEX_SIZE * 3
        r_n = [nrm_raw[y * stride_n + 1 + x * 3] for y in range(0, hg.TEX_SIZE, 8) for x in range(0, hg.TEX_SIZE, 8)]
        g_n = [nrm_raw[y * stride_n + 1 + x * 3 + 1] for y in range(0, hg.TEX_SIZE, 8) for x in range(0, hg.TEX_SIZE, 8)]
        b_samples = [nrm_raw[y * stride_n + 1 + x * 3 + 2] for y in range(0, hg.TEX_SIZE, 8) for x in range(0, hg.TEX_SIZE, 8)]
        if sum(b_samples) / len(b_samples) < 180.0:
            fail(f"{realm.realm_id}: normal map Z bias too low")
        if max(r_n) - min(r_n) < 40 or max(g_n) - min(g_n) < 40:
            fail(f"{realm.realm_id}: normal map XY relief too flat (R={max(r_n)-min(r_n)}, G={max(g_n)-min(g_n)})")
        stride_r = 1 + hg.TEX_SIZE
        r_samples = [rgh_raw[y * stride_r + 1 + x] for y in range(0, hg.TEX_SIZE, 16) for x in range(0, hg.TEX_SIZE, 16)]
        if max(r_samples) - min(r_samples) < 12:
            fail(f"{realm.realm_id}: roughness map too flat")
        print(f"OK pbr_{realm.realm_id:20s} 3x 512x512 PNGs (albedo={len(alb_raw)}B, nrm_rg={max(r_n)-min(r_n)}/{max(g_n)-min(g_n)}, nrm_z={sum(b_samples)/len(b_samples):.1f}, rgh_span={max(r_samples)-min(r_samples)})")

    # Validate shared brushed-metal trim roughness map (256x256 L)
    trim_png = hg._generate_brushed_trim_roughness(256)
    trim_raw = _decode_png("art10_brushed_trim_roughness.png", trim_png, 256, 256, 0)
    t_stride = 1 + 256
    t_samples = [trim_raw[y * t_stride + 1 + x] for y in range(0, 256, 8) for x in range(0, 256, 8)]
    if max(t_samples) - min(t_samples) < 16:
        fail(f"brushed trim roughness span too flat: {max(t_samples) - min(t_samples)}")
    print(f"OK pbr_brushed_trim_roughness 256x256 L (span={max(t_samples)-min(t_samples)})")

    print("PASS: validate_art10_high_graphics_details.py (100/100 floors, 20/20 HighOnly meshes, 15/15 512x512 PBR PNGs + trim map, UV+PBR wired, 0 collisions, wall inset <=1.40, 0 degens, 0 inside-out)")


if __name__ == "__main__":
    main()
