"""Offline AST, spec, budget, PNG & no-yellow-tell validator for f1_5_swords_kit.py."""

from __future__ import annotations

import ast
import math
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import f1_5_swords_kit as kit  # noqa: E402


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
    src = (HERE / "f1_5_swords_kit.py").read_text(encoding="utf-8")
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

    m = kit.build_manifest()
    if m["scope"] != "ASSET_ONLY_NO_LUAU_NO_COMBAT_CHANGES":
        fail(f"unexpected scope: {m['scope']}")
    if m["swordCount"] != 3:
        fail(f"expected 3 swords, got {m['swordCount']}")
    if m["textureBudget"] != 4:
        fail(f"expected textureBudget=4, got {m['textureBudget']}")
    if m["runtimePowerTints"]["lightning"] != "#9C78FF":
        fail("Lightning tint must be #9C78FF (violet) per #149 / #8191896921")

    total_tris = 0
    for sid, s in m["swords"].items():
        expected = s["beveledBoxes"] * kit.BEVEL_BOX_TRIS + s["plainBoxes"] * kit.PLAIN_BOX_TRIS
        if s["plannedTriangles"] != expected:
            fail(f"{sid}: plannedTriangles={s['plannedTriangles']} != {expected}")
        if s["plannedTriangles"] > kit.SWORD_TRIANGLE_BUDGET:
            fail(f"{sid}: {s['plannedTriangles']} > budget {kit.SWORD_TRIANGLE_BUDGET}")
        if s["hand"] != "Right" or s["r15Part"] != "RightHand" or s["r6Part"] != "Right Arm":
            fail(f"{sid}: must grip in right hand (R15 RightHand / R6 Right Arm)")
        computed_len = round(s["bboxMaxBlender"][2] - s["bboxMinBlender"][2], 4)
        if abs(computed_len - s["lengthStuds"]) > 1e-4:
            fail(f"{sid}: bbox Z length {computed_len} != lengthStuds {s['lengthStuds']}")
        if s["canCollide"] or s["canQuery"] or s["canTouch"] or not s["massless"]:
            fail(f"{sid}: visual sword must be non-colliding, non-query, non-touch, massless")
        if s["accentMesh"] is not None:
            if s["accentTextured"] or s["accentEmissive"] or s["accentRestingHex"] != "#FFFFFF":
                fail(f"{sid}: accent mesh must be untextured, non-emissive, pure white #FFFFFF")
        total_tris += s["plannedTriangles"]

    if total_tris != m["totalPlannedTriangles"]:
        fail(f"total tris mismatch: {total_tris} != {m['totalPlannedTriangles']}")

    pngs = kit.generate_texture_pngs(size=64, seed=2026)
    expected_pngs = {
        "ashen_sword_albedo.png",
        "sanctuary_sword_albedo.png",
        "sentinel_sword_albedo.png",
        "swords_shared_roughness.png",
    }
    if set(pngs.keys()) != expected_pngs:
        fail(f"unexpected PNG keys: {sorted(pngs.keys())}")
    for fn, data in pngs.items():
        w, h, px = _decode_png_rgb(data)
        if (w, h) != (64, 64):
            fail(f"{fn}: bad size {(w, h)}")
        lumas = [0.2126 * r + 0.7152 * g + 0.0722 * b for r, g, b in px]
        mean = sum(lumas) / len(lumas)
        std = math.sqrt(sum((v - mean) ** 2 for v in lumas) / len(lumas))
        if std < 3.0:
            fail(f"{fn}: low luminance variance std={std:.2f}")

    summary = ", ".join(f"{k}={v['plannedTriangles']}" for k, v in m["swords"].items())
    print(f"PASS: validate_f1_5_swords.py (swords=3, tris=[{summary}], total={total_tris}, textures=4)")


if __name__ == "__main__":
    main()
