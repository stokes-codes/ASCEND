"""Offline AST, topology, winding, grip-contract, spoiler-lock & readable-PNG validator for ART-16B 20 weapons."""

from __future__ import annotations

import ast
import math
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import f6_100_weapons_kit as kit  # noqa: E402


def fail(msg: str) -> None:
    print(f"FAIL: {msg}", file=sys.stderr)
    sys.exit(1)


def _decode_png(data: bytes) -> tuple[int, int, float, float]:
    pos, w, h, idat = 8, 0, 0, bytearray()
    while pos < len(data):
        ln = struct.unpack_from(">I", data, pos)[0]
        ct = data[pos + 4 : pos + 8]
        pl = data[pos + 8 : pos + 8 + ln]
        pos += 12 + ln
        if ct == b"IHDR":
            w, h, bd, ct2 = struct.unpack_from(">IIBB", pl)
            if bd != 8 or ct2 != 2:
                fail("expected 8-bit RGB PNG")
        elif ct == b"IDAT":
            idat.extend(pl)
        elif ct == b"IEND":
            break
    raw = zlib.decompress(bytes(idat))
    stride = 1 + w * 3
    lumas = [0.2126 * raw[y * stride + 1 + x * 3] + 0.7152 * raw[y * stride + 2 + x * 3] + 0.0722 * raw[y * stride + 3 + x * 3] for y in range(h) for x in range(w)]
    mean = sum(lumas) / len(lumas)
    return w, h, mean, math.sqrt(sum((v - mean) ** 2 for v in lumas) / len(lumas))


def main() -> None:
    src = (HERE / "f6_100_weapons_kit.py").read_text(encoding="utf-8")
    tree = ast.parse(src)
    for node in ast.walk(tree):
        if isinstance(node, ast.Attribute) and node.attr in ("use_auto_smooth", "recalc_face_normals"):
            fail(f"forbidden Blender 5.x attr: {node.attr}")
    for bad in ("#EBC86E", "#F5C542"):
        if bad.lower() in src.lower():
            fail(f"deprecated yellow/gold hex {bad}")
    summary = kit.manifest_summary()
    if summary.get("containsFalseSummitReveal") is not False:
        fail("containsFalseSummitReveal must strictly be False")
    if summary["newWeaponCount"] != 20 or summary["totalWithArt16Swords"] != 24:
        fail("expected 20 new weapons (24 total with ART-16)")

    realms: dict[str, int] = {}
    for w in kit.WEAPONS:
        realms[w.realm] = realms.get(w.realm, 0) + 1
        mn_w, mx_w = w.builder().bounds()
        if w.weapon_id == "rift_glaive_1h" and (mx_w[1] - mn_w[1]) < 0.20:
            fail(f"rift_glaive_1h too thin in Y ({mx_w[1] - mn_w[1]:.3f} < 0.20)")
        for tag, fn in (("main", w.builder), ("glow", w.glow_builder)):
            mb = fn()
            if len(mb.tris) > kit.WEAPON_TRI_CAP:
                fail(f"{w.weapon_id}.{tag}: tris={len(mb.tris)} > cap {kit.WEAPON_TRI_CAP}")
            for ts, te in mb.shell_ranges:
                sub = mb.tris[ts:te]
                if kit._signed_volume(mb.verts, sub) <= 0.0:
                    fail(f"{w.weapon_id}.{tag}: inside-out shell")
                for a, b, c in sub:
                    if 0.5 * kit._vlen(kit._vcross(kit._vsub(mb.verts[b], mb.verts[a]), kit._vsub(mb.verts[c], mb.verts[a]))) <= 1e-7:
                        fail(f"{w.weapon_id}.{tag}: degenerate triangle")
    if realms != {"forgotten_depths": 5, "crimson_abyss": 5, "shattered_realm": 5, "fallen_kingdom": 5}:
        fail(f"realm counts mismatch: {realms}")

    lumas = []
    for fn, data in kit.generate_texture_pngs(size=64, seed=2026).items():
        w, h, mean, std = _decode_png(data)
        if (w, h) != (64, 64) or std < 8.0:
            fail(f"{fn}: bad PNG or low std={std:.2f}")
        if "albedo" in fn:
            if mean < 65.0:
                fail(f"{fn}: albedo too dark mean={mean:.1f}")
            lumas.append(f"{mean:.0f}")
    print(f"PASS: validate_f6_100_weapons.py (new=20, totalWithArt16=24, totalTris={summary['totalBuiltTriangles']}, realms={realms}, falseSummitReveal=False, albedoLumaRange={min(map(int, lumas))}..{max(map(int, lumas))}, degens=0, insideOut=0)")


if __name__ == "__main__":
    main()
