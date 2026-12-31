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


def _check_png_rgba(fn: str, data: bytes, ew: int, eh: int) -> None:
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
    if (w, h, ct_col) != (ew, eh, 6):
        fail(f"{fn}: got {(w, h, ct_col)} expected {(ew, eh, 6)}")
    raw = zlib.decompress(bytes(idat))
    if len(raw) != h * (1 + w * 4):
        fail(f"{fn}: bad decoded byte count")


def main() -> None:
    src = (HERE / "cos01_30_cosmetics.py").read_text(encoding="utf-8")
    tree = ast.parse(src)
    for node in ast.walk(tree):
        if isinstance(node, ast.Attribute) and node.attr in ("use_auto_smooth", "recalc_face_normals"):
            fail(f"forbidden attr {node.attr}")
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

    for it in man["items"]:
        if it["containsStatBonus"] or it["changesHitbox"] or it["changesCombatTiming"] or it["containsFalseSummitReveal"] or not it["earnedGameplayOnly"]:
            fail(f"{it['cosmeticId']}: violated pure-cosmetic guardrail")
    print("PASS: validate_cos01_30_cosmetics.py (30/30 distinct cosmetics, 0 stats, 0 hitbox changes, 0 degens, 0 inside-out, 10 RGBA PNGs)")


if __name__ == "__main__":
    main()
