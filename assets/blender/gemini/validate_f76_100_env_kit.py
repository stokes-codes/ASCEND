"""Offline AST, spec, budget, PNG, spoiler-lock & no-yellow-tell validator for f76_100_env_kit.py."""

from __future__ import annotations

import ast
import math
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import f76_100_env_kit as kit  # noqa: E402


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
    src = (HERE / "f76_100_env_kit.py").read_text(encoding="utf-8")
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
    if m["realmBand"] != "F76-F100":
        fail(f"unexpected realmBand: {m['realmBand']}")
    if m["containsFalseSummitReveal"] is not False:
        fail("F76-100 env kit must keep containsFalseSummitReveal=False")
    if m["moduleCount"] != 5:
        fail(f"expected 5 modules, got {m['moduleCount']}")
    if m["textureBudget"] != 4:
        fail(f"expected textureBudget=4, got {m['textureBudget']}")
    if m["palette"]["uncrowned_hue"].upper() != "#B8D4FF":
        fail("The Uncrowned hue must match PR #98 (#B8D4FF)")

    total_tris = 0
    for mid, mod in m["modules"].items():
        expected = mod["beveledBoxes"] * kit.BEVEL_BOX_TRIS + mod["plainBoxes"] * kit.PLAIN_BOX_TRIS
        if mod["plannedTriangles"] != expected:
            fail(f"{mid}: plannedTriangles={mod['plannedTriangles']} != {expected}")
        if mod["plannedTriangles"] > mod["triangleBudget"]:
            fail(f"{mid}: {mod['plannedTriangles']} > budget {mod['triangleBudget']}")
        if not mod["collisionProxies"] or not mod["proxiesExcludedFromGlb"]:
            fail(f"{mid}: must define collision proxies excluded from GLB")
        if mod["accentTextured"] or mod["accentEmissive"] or mod["accentRestingHex"] != "#FFFFFF":
            fail(f"{mid}: accent mesh must be untextured, non-emissive, pure white #FFFFFF")
        total_tris += mod["plannedTriangles"]

    if total_tris != m["totalPlannedTriangles"] or total_tris > kit.TOTAL_TRIANGLE_BUDGET:
        fail(f"total tris mismatch or over budget: {total_tris}")

    pngs = kit.generate_texture_pngs(size=64, seed=2026)
    expected_pngs = {
        "pale_marble_albedo.png",
        "ash_granite_albedo.png",
        "tarnished_silver_albedo.png",
        "f76_100_shared_roughness.png",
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

    summary = ", ".join(f"{k}={v['plannedTriangles']}" for k, v in m["modules"].items())
    print(f"PASS: validate_f76_100_env_kit.py (modules=5, tris=[{summary}], total={total_tris}, textures=4)")


if __name__ == "__main__":
    main()
