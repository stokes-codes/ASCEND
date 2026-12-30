"""Offline AST, PNG, rig pivot, clearance, no-gold-tell & budget validator for ART-07 Batch 1."""

from __future__ import annotations

import ast
import math
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import art07_batch1_enemies as batch1  # noqa: E402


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
    src = (HERE / "art07_batch1_enemies.py").read_text(encoding="utf-8")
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

    banned_ref = (245, 197, 66)  # Deprecated tell hex RGB without writing literal
    for eid in batch1.DEFAULT_ENEMIES:
        summary = batch1.blockout_summary(eid)
        if summary["boundsBasis"] != "EXACT_PRE_BEVEL_ROTATED_SHAPE_BOUNDS":
            fail(f"{eid}: unexpected boundsBasis={summary['boundsBasis']}")
        if summary["feetMinZ"] != 0.0:
            fail(f"{eid}: feetMinZ={summary['feetMinZ']} != 0.0")
        cap = 4500 if summary["isElite"] else 3500
        if summary["plannedTriangles"] > cap:
            fail(f"{eid}: plannedTriangles={summary['plannedTriangles']} > {cap}")
        if summary["textureBudget"] > 4:
            fail(f"{eid}: textureBudget={summary['textureBudget']} > 4")
        for pose_name, desc in summary["animationPoses"].items():
            if "gold" in desc.lower():
                fail(f"{eid}.animationPoses.{pose_name}: contains deprecated 'gold' wording")

        parts = summary["parts"]
        if "Chest" not in parts:
            fail(f"{eid}: missing Chest emissive slot")
        if parts["Chest"]["textured"]:
            fail(f"{eid}: Chest must stay untextured")
        if parts["Chest"]["parentLimb"] != "Torso":
            fail(f"{eid}: Chest must attach to Torso (no self-parenting), got {parts['Chest']['parentLimb']}")

        has_tell_glow = False
        for pname, p in parts.items():
            if p["parentLimb"] not in parts:
                fail(f"{eid}.{pname}: missing parentLimb {p['parentLimb']} in parts")
            if pname not in batch1.PART_SHAPES[eid]:
                fail(f"{eid}.{pname}: missing in PART_SHAPES")
            wp = p["plannedWeldOffsetRoblox"]
            wf = p["plannedWeldOffsetFromParentLimbRoblox"]
            pd = p["accessoryPivotMinusParentPivotRoblox"]
            for idx in range(3):
                if abs(wf[idx] - (wp[idx] + pd[idx])) > 1e-3:
                    fail(f"{eid}.{pname}: weld identity mismatch on axis {idx}: {wf} != {wp} + {pd}")
            if p["emissive"] and p["restingColorHex"]:
                dist = math.sqrt(sum((a - b) ** 2 for a, b in zip(batch1.hex_to_rgb(p["restingColorHex"]), banned_ref)))
                if dist < 120.0:
                    fail(f"{eid}.{pname}: emissive {p['restingColorHex']} too close to deprecated yellow/gold (dist={dist:.1f})")
            if p["glowSlot"] and not p["textured"] and pname != "Chest":
                has_tell_glow = True
        if not has_tell_glow:
            fail(f"{eid}: missing untextured tell-glow mesh part")

        if eid == "cinder_hound":
            if parts["Chest"]["bboxMinBlender"][2] >= parts["Torso"]["bboxMinBlender"][2]:
                fail("cinder_hound: Chest must protrude below Torso bottom")
            if parts["JawGlow"]["bboxMaxBlender"][0] <= 0.34 or parts["JawGlow"]["bboxMinBlender"][1] >= parts["Head"]["bboxMinBlender"][1]:
                fail("cinder_hound: JawGlow must protrude outside muzzle sides and front")
        elif eid == "brazier_acolyte":
            if parts["LeftBrazierGlow"]["parentLimb"] != "LeftBrazier" or parts["RightBrazierGlow"]["parentLimb"] != "RightBrazier":
                fail("brazier_acolyte: brazier glows must follow LeftBrazier / RightBrazier")
            head_mn = parts["Head"]["bboxMinBlender"]
            head_mx = parts["Head"]["bboxMaxBlender"]
            for sh in batch1.PART_SHAPES["brazier_acolyte"]["YokeFrame"]:
                smn, smx = batch1._reconstruct_shapes_bounds((sh,))
                ox = smx[0] > head_mn[0] and smn[0] < head_mx[0]
                oy = smx[1] > head_mn[1] and smn[1] < head_mx[1]
                oz = smx[2] > head_mn[2] and smn[2] < head_mx[2]
                if ox and oy and oz:
                    fail(f"brazier_acolyte: YokeFrame shape {sh} overlaps Head ({head_mn}..{head_mx})")
                if ox and smn[1] <= head_mx[1]:
                    fail(f"brazier_acolyte: central YokeFrame shape {sh} must clear behind Head in +Y (minY={smn[1]} <= {head_mx[1]})")
            for gn in ("LeftBrazierGlow", "RightBrazierGlow"):
                gw = (parts[gn]["bboxMaxBlender"][0] - parts[gn]["bboxMinBlender"][0]) * 0.5
                if gw <= 0.34:
                    fail(f"brazier_acolyte: {gn} radius {gw:.3f} must exceed cup radius 0.34")
        elif eid == "ironclad_flayer":
            if parts["LeftFlailGlow"]["parentLimb"] != "LeftArm" or parts["RightFlailGlow"]["parentLimb"] != "RightArm":
                fail("ironclad_flayer: flail glows must split onto LeftArm and RightArm")
            if "FlailGlow" in parts:
                fail("ironclad_flayer: legacy single FlailGlow must be removed")

        pngs = batch1.generate_texture_pngs(eid, size=64, seed=2026)
        if len(pngs) != 4:
            fail(f"{eid}: expected 4 PNGs, got {len(pngs)}")
        for fn, data in pngs.items():
            w, h, px = _decode_png_rgb(data)
            if (w, h) != (64, 64):
                fail(f"{fn}: bad dimensions {(w, h)}")
            std = _rgb_std(px)
            if std < 3.0:
                fail(f"{fn}: low texture variance std={std:.2f}")

        print(
            f"OK {eid}: parts={len(parts)}, dims={summary['widthStuds']}W x {summary['depthStuds']}D x {summary['heightStuds']}H, "
            f"tris={summary['plannedTriangles']}/{cap}, feetMinZ={summary['feetMinZ']}, textures={len(pngs)}"
        )

    print("PASS: validate_art07_batch1.py (AST, PART_SHAPES, clearances, split glows, no-gold, PNGs, pivots, budgets)")


if __name__ == "__main__":
    main()
