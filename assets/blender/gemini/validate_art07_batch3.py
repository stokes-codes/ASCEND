"""Offline AST, PNG, PART_SHAPES, exposed-tell, clearance, no-gold & budget validator for ART-07 Batch 3."""

from __future__ import annotations

import ast
import math
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import art07_batch3_enemies as batch3  # noqa: E402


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


def _rgb_std(px: list[tuple[int, int, int]]) -> float:
    lumas = [0.2126 * r + 0.7152 * g + 0.0722 * b for r, g, b in px]
    mean = sum(lumas) / len(lumas)
    return math.sqrt(sum((v - mean) ** 2 for v in lumas) / len(lumas))


def main() -> None:
    src = (HERE / "art07_batch3_enemies.py").read_text(encoding="utf-8")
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

    banned_ref = (245, 197, 66)
    for eid in batch3.DEFAULT_ENEMIES:
        summary = batch3.blockout_summary(eid)
        if summary["boundsBasis"] != "EXACT_PRE_BEVEL_ROTATED_SHAPE_BOUNDS":
            fail(f"{eid}: unexpected boundsBasis={summary['boundsBasis']}")
        if summary["feetMinZ"] != 0.0:
            fail(f"{eid}: feetMinZ={summary['feetMinZ']} != 0.0")
        if summary["plannedTriangles"] > 3500:
            fail(f"{eid}: plannedTriangles={summary['plannedTriangles']} > 3500")
        if summary["textureBudget"] > 4:
            fail(f"{eid}: textureBudget={summary['textureBudget']} > 4")
        for pose_name, desc in summary["animationPoses"].items():
            if "gold" in desc.lower():
                fail(f"{eid}.animationPoses.{pose_name}: contains deprecated 'gold' wording")

        parts = summary["parts"]
        if parts["Chest"]["textured"] or parts["Chest"]["parentLimb"] != "Torso":
            fail(f"{eid}: Chest must be untextured and parented to Torso")
        if parts["Chest"]["bboxMinBlender"][1] >= parts["Torso"]["bboxMinBlender"][1]:
            fail(f"{eid}: Chest must protrude forward (-Y) past Torso (got {parts['Chest']['bboxMinBlender'][1]} vs {parts['Torso']['bboxMinBlender'][1]})")

        for pname, p in parts.items():
            if p["parentLimb"] not in parts:
                fail(f"{eid}.{pname}: missing parentLimb {p['parentLimb']}")
            if pname not in batch3.PART_SHAPES[eid]:
                fail(f"{eid}.{pname}: missing in PART_SHAPES")
            wp = p["plannedWeldOffsetRoblox"]
            wf = p["plannedWeldOffsetFromParentLimbRoblox"]
            pd = p["accessoryPivotMinusParentPivotRoblox"]
            for idx in range(3):
                if abs(wf[idx] - (wp[idx] + pd[idx])) > 1e-3:
                    fail(f"{eid}.{pname}: weld identity mismatch axis {idx}")
            if p["emissive"] and p["restingColorHex"]:
                dist = math.sqrt(sum((a - b) ** 2 for a, b in zip(batch3.hex_to_rgb(p["restingColorHex"]), banned_ref)))
                if dist < 120.0:
                    fail(f"{eid}.{pname}: emissive {p['restingColorHex']} too close to deprecated yellow/gold")

        if eid == "kiln_reaver":
            if parts["LeftGauntletGlow"]["parentLimb"] != "LeftArm" or parts["RightGauntletGlow"]["parentLimb"] != "RightArm":
                fail("kiln_reaver: gauntlet glows must follow LeftArm / RightArm")
            if parts["LeftGauntletGlow"]["bboxMinBlender"][1] >= parts["LeftArm"]["bboxMinBlender"][1]:
                fail("kiln_reaver: LeftGauntletGlow must protrude forward past LeftArm")
        elif eid == "cinder_scribe":
            if parts["BackTablet"]["bboxMinBlender"][1] <= max(parts["Torso"]["bboxMaxBlender"][1], parts["LeftArm"]["bboxMaxBlender"][1]):
                fail("cinder_scribe: BackTablet must clear behind Torso and arms in +Y")
            if parts["StylusGlow"]["parentLimb"] != "LeftArm":
                fail("cinder_scribe: StylusGlow must follow LeftArm")
        elif eid == "slag_sower":
            if parts["SlagLadle"]["parentLimb"] != "LeftArm" or parts["LadleGlow"]["parentLimb"] != "LeftArm":
                fail("slag_sower: SlagLadle and LadleGlow must follow LeftArm")
            if parts["LadleGlow"]["bboxMaxBlender"][2] <= parts["SlagLadle"]["bboxMaxBlender"][2]:
                fail("slag_sower: LadleGlow must mound visibly above SlagLadle rim")

        pngs = batch3.generate_texture_pngs(eid, size=64, seed=2026)
        if len(pngs) != 4:
            fail(f"{eid}: expected 4 PNGs, got {len(pngs)}")
        for fn, data in pngs.items():
            w, h, px = _decode_png_rgb(data)
            if (w, h) != (64, 64) or _rgb_std(px) < 3.0:
                fail(f"{fn}: bad PNG size or low variance")

        print(
            f"OK {eid}: parts={len(parts)}, dims={summary['widthStuds']}W x {summary['depthStuds']}D x {summary['heightStuds']}H, "
            f"tris={summary['plannedTriangles']}/3500, feetMinZ={summary['feetMinZ']}, textures={len(pngs)}"
        )

    print("PASS: validate_art07_batch3.py (AST, PART_SHAPES, exposed tells, clearances, no-gold, PNGs, budgets)")


if __name__ == "__main__":
    main()
