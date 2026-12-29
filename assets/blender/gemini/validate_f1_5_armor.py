"""Offline AST, spec, budget, R15/R6 metadata, PNG & no-yellow-tell validator for f1_5_armor_kit.py."""

from __future__ import annotations

import ast
import math
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import f1_5_armor_kit as kit  # noqa: E402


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


def main() -> None:
    src = (HERE / "f1_5_armor_kit.py").read_text(encoding="utf-8")
    tree = ast.parse(src)
    defs = {n.name for n in ast.walk(tree) if isinstance(n, ast.FunctionDef)}
    for node in ast.walk(tree):
        if isinstance(node, ast.Attribute) and node.attr in ("use_auto_smooth", "recalc_face_normals"):
            fail(f"forbidden Blender 5.x attr/call: {node.attr}")
        if isinstance(node, ast.Call) and isinstance(node.func, ast.Name):
            fn = node.func.id
            if fn.startswith("_") and not fn.startswith("__") and fn not in defs:
                fail(f"undefined internal helper called: {fn}")

    # Ensure zero deprecated yellow/gold warning hexes anywhere in source
    for bad in ("#EBC86E", "#F5C542"):
        if bad.lower() in src.lower():
            fail(f"deprecated yellow/gold hex {bad} found in f1_5_armor_kit.py")

    m = kit.build_manifest()
    if len(m["tiers"]) != 3:
        fail(f"expected 3 tiers, got {len(m['tiers'])}")
    if m["totalPieces"] != 11:
        fail(f"expected 11 total pieces, got {m['totalPieces']}")
    if m["textureBudget"] != 4:
        fail(f"expected textureBudget=4, got {m['textureBudget']}")

    total_tris = 0
    seen_slots: set[str] = set()
    for tier_id, tier in m["tiers"].items():
        if tier["plannedTriangles"] > kit.TIER_TRIANGLE_BUDGET:
            fail(f"{tier_id}: plannedTriangles={tier['plannedTriangles']} > {kit.TIER_TRIANGLE_BUDGET}")
        piece_sum = 0
        for p in tier["pieces"]:
            if p["plannedTriangles"] > kit.PIECE_TRIANGLE_BUDGET:
                fail(f"{p['name']}: plannedTriangles={p['plannedTriangles']} > {kit.PIECE_TRIANGLE_BUDGET}")
            expected_tris = p["beveledBoxes"] * kit.BEVEL_BOX_TRIS + p["plainBoxes"] * kit.PLAIN_BOX_TRIS
            if p["plannedTriangles"] != expected_tris:
                fail(f"{p['name']}: plannedTriangles={p['plannedTriangles']} != {expected_tris}")
            if p["canCollide"] or p["canQuery"] or p["canTouch"] or not p["massless"]:
                fail(f"{p['name']}: visual armor must be non-colliding, non-query, non-touch, massless")
            for field in ("slot", "r15Attachment", "r15Part", "r6Part", "pivotRoblox", "weldOffsetRoblox"):
                if not p[field]:
                    fail(f"{p['name']}: missing {field}")
            seen_slots.add(p["slot"])
            piece_sum += p["plannedTriangles"]
        if piece_sum != tier["plannedTriangles"]:
            fail(f"{tier_id}: tier sum {piece_sum} != {tier['plannedTriangles']}")
        total_tris += piece_sum

    if total_tris != m["totalPlannedTriangles"]:
        fail(f"manifest totalPlannedTriangles={m['totalPlannedTriangles']} != {total_tris}")
    if seen_slots != {"Chest", "Shoulders", "Hands", "Back"}:
        fail(f"unexpected slot set: {sorted(seen_slots)}")

    # Verify untextured pure-white accent slots
    accents = m["accentSlots"]
    for name in ("CuirassSigil", "PlateCrest"):
        if name not in accents:
            fail(f"missing accent slot: {name}")
        a = accents[name]
        if a["textured"] or a["emissive"] or a["restingHex"] != "#FFFFFF":
            fail(f"{name}: accent slot must be untextured, non-emissive, pure white #FFFFFF")

    # Decode all 4 deterministic PNGs at 64x64 and verify non-flat luminance variance
    pngs = kit.generate_texture_pngs(size=64, seed=2026)
    expected_pngs = {
        "ashen_guard_albedo.png",
        "sanctuary_iron_albedo.png",
        "sentinel_plate_albedo.png",
        "armor_shared_roughness.png",
    }
    if set(pngs.keys()) != expected_pngs:
        fail(f"unexpected PNG keys: {sorted(pngs.keys())}")
    for fn, data in pngs.items():
        w, h, px = _decode_png_rgb(data)
        if (w, h) != (64, 64):
            fail(f"{fn}: bad dimensions {(w, h)}")
        lumas = [0.2126 * r + 0.7152 * g + 0.0722 * b for r, g, b in px]
        mean = sum(lumas) / len(lumas)
        std = math.sqrt(sum((v - mean) ** 2 for v in lumas) / len(lumas))
        if std < 3.0:
            fail(f"{fn}: luminance std={std:.2f} < 3.0 (too flat)")

    tier_summary = ", ".join(f"{tid}={t['plannedTriangles']}" for tid, t in m["tiers"].items())
    print(
        f"PASS: validate_f1_5_armor.py (tiers=3, pieces={m['totalPieces']}, "
        f"tris=[{tier_summary}], total={total_tris}, textures={len(pngs)}, accents=2)"
    )


if __name__ == "__main__":
    main()
