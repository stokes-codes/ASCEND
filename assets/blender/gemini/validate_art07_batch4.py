"""Offline AST, PNG, PART_SHAPES, exposed-tell, clearance, no-gold & budget validator for ART-07 Batch 4."""

from __future__ import annotations

import ast
import math
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import art07_batch4_enemies as batch4  # noqa: E402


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


def _dot(a: tuple[float, float, float], b: tuple[float, float, float]) -> float:
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def _cross(a: tuple[float, float, float], b: tuple[float, float, float]) -> tuple[float, float, float]:
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _norm(v: tuple[float, float, float]) -> tuple[float, float, float] | None:
    m = math.sqrt(_dot(v, v))
    return (v[0] / m, v[1] / m, v[2] / m) if m > 1e-9 else None


def _obb_axes_and_corners(sh: tuple) -> tuple[list[tuple[float, float, float]], list[tuple[float, float, float]]]:
    if sh[0] == "box":
        _, (cx, cy, cz), (sx, sy, sz), (rx, ry, rz), _ = sh
    else:
        _, (cx, cy, cz), radius, depth, _segs, (rx, ry, rz), _ = sh
        sx, sy, sz = radius * 2.0, radius * 2.0, depth
    hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5
    axes = [batch4._rot_xyz((1.0, 0.0, 0.0), rx, ry, rz), batch4._rot_xyz((0.0, 1.0, 0.0), rx, ry, rz), batch4._rot_xyz((0.0, 0.0, 1.0), rx, ry, rz)]
    corners = []
    for dx in (-hx, hx):
        for dy in (-hy, hy):
            for dz in (-hz, hz):
                ox, oy, oz = batch4._rot_xyz((dx, dy, dz), rx, ry, rz)
                corners.append((cx + ox, cy + oy, cz + oz))
    return axes, corners


def _obb_signed_gap(sh_a: tuple, sh_b: tuple) -> float:
    aa, ca = _obb_axes_and_corners(sh_a)
    ab, cb = _obb_axes_and_corners(sh_b)
    test = list(aa) + list(ab)
    for u in aa:
        for v in ab:
            n = _norm(_cross(u, v))
            if n is not None:
                test.append(n)
    max_gap = -1e9
    for ax in test:
        pa = [_dot(c, ax) for c in ca]
        pb = [_dot(c, ax) for c in cb]
        gap = max(min(pa) - max(pb), min(pb) - max(pa))
        if gap > max_gap:
            max_gap = gap
    return max_gap


def main() -> None:
    src = (HERE / "art07_batch4_enemies.py").read_text(encoding="utf-8")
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
    for eid in batch4.DEFAULT_ENEMIES:
        summary = batch4.blockout_summary(eid)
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
            fail(f"{eid}: Chest must protrude forward (-Y) past Torso ({parts['Chest']['bboxMinBlender'][1]} vs {parts['Torso']['bboxMinBlender'][1]})")

        for pname, p in parts.items():
            if p["parentLimb"] not in parts:
                fail(f"{eid}.{pname}: missing parentLimb {p['parentLimb']}")
            if pname not in batch4.PART_SHAPES[eid]:
                fail(f"{eid}.{pname}: missing in PART_SHAPES")
            wp = p["plannedWeldOffsetRoblox"]
            wf = p["plannedWeldOffsetFromParentLimbRoblox"]
            pd = p["accessoryPivotMinusParentPivotRoblox"]
            for idx in range(3):
                if abs(wf[idx] - (wp[idx] + pd[idx])) > 1e-3:
                    fail(f"{eid}.{pname}: weld identity mismatch axis {idx}")
            if p["emissive"] and p["restingColorHex"]:
                dist = math.sqrt(sum((a - b) ** 2 for a, b in zip(batch4.hex_to_rgb(p["restingColorHex"]), banned_ref)))
                if dist < 120.0:
                    fail(f"{eid}.{pname}: emissive {p['restingColorHex']} too close to deprecated yellow/gold")

        if eid == "moth_vesper":
            rear_clear = max(parts["Torso"]["bboxMaxBlender"][1], parts["LeftArm"]["bboxMaxBlender"][1])
            if parts["LeftWing"]["bboxMinBlender"][1] <= rear_clear or parts["RightWing"]["bboxMinBlender"][1] <= rear_clear:
                fail(f"moth_vesper: wings must clear behind Torso/arms in +Y (clear>{rear_clear})")
            if parts["LeftWingGlow"]["parentLimb"] != "LeftWing" or parts["RightWingGlow"]["parentLimb"] != "RightWing":
                fail("moth_vesper: wing glows must follow LeftWing / RightWing")
            if parts["LeftWingGlow"]["bboxMaxBlender"][2] <= parts["LeftWing"]["bboxMaxBlender"][2]:
                fail("moth_vesper: LeftWingGlow must protrude above LeftWing upper spar")
        elif eid == "relic_phalanx":
            if parts["LeftBuckler"]["parentLimb"] != "LeftArm" or parts["RightBuckler"]["parentLimb"] != "RightArm":
                fail("relic_phalanx: bucklers must follow LeftArm / RightArm")
            if parts["Spear"]["parentLimb"] != "LeftArm" or parts["SpearGlow"]["parentLimb"] != "LeftArm":
                fail("relic_phalanx: Spear and SpearGlow must follow LeftArm")
            if parts["SpearGlow"]["bboxMinBlender"][1] >= parts["Spear"]["bboxMinBlender"][1]:
                fail("relic_phalanx: SpearGlow must protrude forward (-Y) past Spear shaft")
            ps = batch4.PART_SHAPES["relic_phalanx"]
            for side_name, arm_name in (("LeftBuckler", "LeftArm"), ("RightBuckler", "RightArm")):
                gap_arm = _obb_signed_gap(ps[side_name][0], ps[arm_name][1])
                if gap_arm >= -0.02:
                    fail(f"relic_phalanx: {side_name} OBB SAT gap vs {arm_name} forearm = {gap_arm:.5f} (must overlap >= 0.02)")
                for idx, tsh in enumerate(ps["Torso"]):
                    gap_t = _obb_signed_gap(ps[side_name][0], tsh)
                    if gap_t <= 0.10:
                        fail(f"relic_phalanx: {side_name} OBB SAT gap vs Torso[{idx}] = {gap_t:.5f} (too close)")
            gap_spear = _obb_signed_gap(ps["LeftBuckler"][0], ps["Spear"][0])
            if gap_spear <= 0.05:
                fail(f"relic_phalanx: LeftBuckler OBB SAT gap vs Spear = {gap_spear:.5f} (too close)")
        elif eid == "choir_mender":
            rear_clear = max(parts["Torso"]["bboxMaxBlender"][1], parts["LeftArm"]["bboxMaxBlender"][1])
            if parts["ShoulderHarp"]["bboxMinBlender"][1] <= rear_clear:
                fail(f"choir_mender: ShoulderHarp must clear behind Torso/arms in +Y (got {parts['ShoulderHarp']['bboxMinBlender'][1]} vs {rear_clear})")
            if parts["HarpGlow"]["bboxMinBlender"][1] >= parts["ShoulderHarp"]["bboxMinBlender"][1]:
                fail("choir_mender: HarpGlow must sit proud in -Y of ShoulderHarp frame")

        pngs = batch4.generate_texture_pngs(eid, size=64, seed=2026)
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

    print("PASS: validate_art07_batch4.py (AST, PART_SHAPES, exposed tells, clearances, no-gold, PNGs, budgets)")


if __name__ == "__main__":
    main()
