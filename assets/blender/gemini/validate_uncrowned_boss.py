"""Offline AST, spec, rig handedness, budget, PNG & no-yellow-tell validator for uncrowned_boss.py."""

from __future__ import annotations

import ast
import math
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import uncrowned_boss as ub  # noqa: E402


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
    src = (HERE / "uncrowned_boss.py").read_text(encoding="utf-8")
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

    s = ub.blockout_summary()
    if s["scope"] != "RIG_READY_MODEL_ONLY_NO_LUAU_NO_CLIPS":
        fail(f"unexpected scope: {s['scope']}")
    if s["bossFloor"] != 100:
        fail(f"bossFloor={s['bossFloor']} != 100")
    if s["feetMinZ"] != 0.0:
        fail(f"feetMinZ={s['feetMinZ']} != 0.0")
    if s["plannedTriangles"] > ub.TRIANGLE_BUDGET:
        fail(f"plannedTriangles={s['plannedTriangles']} > {ub.TRIANGLE_BUDGET}")
    if s["heightStuds"] <= 13.20:
        fail("The Uncrowned must read taller than Riftmason (13.20 H)")
    if not s["isPermanentCheckpoint"]:
        fail("Floor 100 The Uncrowned must be marked isPermanentCheckpoint=True")
    if s["containsFalseSummitReveal"] is not True:
        fail("containsFalseSummitReveal must be True strictly on F100 boss metadata")
    if s["palette"]["uncrowned_hue"].upper() != "#B8D4FF":
        fail("The Uncrowned boss hue must match PR #98 (#B8D4FF)")

    parts = s["parts"]
    if s["boundsBasis"] != "EXACT_PRE_BEVEL_ROTATED_BOX_CORNERS":
        fail(f"unexpected boundsBasis: {s['boundsBasis']}")
    total = 0
    for name, p in parts.items():
        expected = p["beveledBoxes"] * ub.BEVEL_BOX_TRIS + p["plainBoxes"] * ub.PLAIN_BOX_TRIS
        if p["plannedTriangles"] != expected:
            fail(f"{name}: plannedTriangles={p['plannedTriangles']} != {expected}")
        if len(ub.PART_BOXES[name]) != p["beveledBoxes"] + p["plainBoxes"]:
            fail(f"{name}: PART_BOXES count mismatch")
        wp = p["plannedWeldOffsetRoblox"]
        wf = p["plannedWeldOffsetFromParentLimbRoblox"]
        pd = p["accessoryPivotMinusParentPivotRoblox"]
        for idx in range(3):
            if abs(wf[idx] - (wp[idx] + pd[idx])) > 1e-3:
                fail(f"{name}: weld identity mismatch on axis {idx}: {wf} != {wp} + {pd}")
        total += p["plannedTriangles"]
    if total != s["plannedTriangles"]:
        fail(f"total tris mismatch: {total} != {s['plannedTriangles']}")
    if parts["ShatteredMantle"]["bboxMinBlender"][1] <= parts["LeftArm"]["bboxMaxBlender"][1]:
        fail("ShatteredMantle must clear behind arms in Blender +Y")

    # Verify verified Blender handedness rule: game RightArm = Blender LeftArm (-X)
    for wname in ("SovereignGreatsword", "WeaponGlow"):
        if parts[wname]["parentLimb"] != "LeftArm" or parts[wname]["bboxMaxBlender"][0] >= 0.0:
            fail(f"{wname} must mount on Blender LeftArm (-X = game RightArm)")
    for aname in ("HeartCore", "VeilCrestGlow", "WeaponGlow"):
        if parts[aname]["textured"] or parts[aname]["emissive"] or parts[aname]["restingHex"] != "#FFFFFF":
            fail(f"{aname} must be untextured, non-emissive, pure white #FFFFFF")

    pngs = ub.generate_texture_pngs(size=64, seed=2026)
    expected_pngs = {
        "uncrowned_marble_albedo.png",
        "uncrowned_silver_albedo.png",
        "uncrowned_roughness.png",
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

    print(
        f"PASS: validate_uncrowned_boss.py "
        f"(parts={len(parts)}, tris={total}/{ub.TRIANGLE_BUDGET}, "
        f"height={s['heightStuds']}, width={s['widthStuds']}, "
        f"feetMinZ={s['feetMinZ']}, textures={len(pngs)})"
    )


if __name__ == "__main__":
    main()
