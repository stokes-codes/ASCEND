"""Offline AST, PNG, PART_SHAPES, 3D OBB SAT contact/clearance, exposed-tell, no-gold & budget validator for ART-07 Batch 6."""

from __future__ import annotations

import ast
import math
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import art07_batch6_enemies as batch6  # noqa: E402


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
    axes = [batch6._rot_xyz((1.0, 0.0, 0.0), rx, ry, rz), batch6._rot_xyz((0.0, 1.0, 0.0), rx, ry, rz), batch6._rot_xyz((0.0, 0.0, 1.0), rx, ry, rz)]
    corners = []
    for dx in (-hx, hx):
        for dy in (-hy, hy):
            for dz in (-hz, hz):
                ox, oy, oz = batch6._rot_xyz((dx, dy, dz), rx, ry, rz)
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


def _check_weapon_sat(eid: str, weapon_name: str, arm_name: str, ps: dict) -> None:
    grip = ps[weapon_name][0]
    forearm = ps[arm_name][1]
    gap_arm = _obb_signed_gap(grip, forearm)
    if gap_arm > -0.02:
        fail(f"{eid}: {weapon_name} OBB SAT gap vs {arm_name} forearm = {gap_arm:.5f} (must overlap <= -0.02)")
    for idx, tsh in enumerate(ps["Torso"]):
        gap_t = _obb_signed_gap(grip, tsh)
        if gap_t < 0.10:
            fail(f"{eid}: {weapon_name} OBB SAT gap vs Torso[{idx}] = {gap_t:.5f} (must clear >= 0.10)")


def main() -> None:
    src = (HERE / "art07_batch6_enemies.py").read_text(encoding="utf-8")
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
    for eid in batch6.DEFAULT_ENEMIES:
        summary = batch6.blockout_summary(eid)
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
            fail(f"{eid}: Chest must protrude forward (-Y) past Torso")
        if parts["Head"]["bboxMinBlender"][2] > parts["Torso"]["bboxMaxBlender"][2]:
            fail(f"{eid}: Head floating above Torso collar")

        for pname, p in parts.items():
            if p["parentLimb"] not in parts:
                fail(f"{eid}.{pname}: missing parentLimb {p['parentLimb']}")
            if pname not in batch6.PART_SHAPES[eid]:
                fail(f"{eid}.{pname}: missing in PART_SHAPES")
            wp = p["plannedWeldOffsetRoblox"]
            wf = p["plannedWeldOffsetFromParentLimbRoblox"]
            pd = p["accessoryPivotMinusParentPivotRoblox"]
            for idx in range(3):
                if abs(wf[idx] - (wp[idx] + pd[idx])) > 1e-3:
                    fail(f"{eid}.{pname}: weld identity mismatch axis {idx}")
            if p["emissive"] and p["restingColorHex"]:
                dist = math.sqrt(sum((a - b) ** 2 for a, b in zip(batch6.hex_to_rgb(p["restingColorHex"]), banned_ref)))
                if dist < 120.0:
                    fail(f"{eid}.{pname}: emissive {p['restingColorHex']} too close to deprecated yellow/gold")

        ps = batch6.PART_SHAPES[eid]
        rear_ref = max(parts["Torso"]["bboxMaxBlender"][1], parts["LeftArm"]["bboxMaxBlender"][1])
        if eid == "mirror_duelist":
            if parts["MirrorMantle"]["bboxMinBlender"][1] <= rear_ref + 0.18:
                fail("mirror_duelist: MirrorMantle dorsal clearance < 0.18")
            _check_weapon_sat(eid, "MirrorBlade", "LeftArm", ps)
            if parts["BladeGlow"]["bboxMinBlender"][1] >= parts["MirrorBlade"]["bboxMinBlender"][1]:
                fail("mirror_duelist: BladeGlow must protrude past MirrorBlade tip")
        elif eid == "shard_lancer":
            if parts["PrismHalo"]["bboxMinBlender"][1] <= rear_ref + 0.18:
                fail("shard_lancer: PrismHalo dorsal clearance < 0.18")
            _check_weapon_sat(eid, "RefractionLance", "LeftArm", ps)
            if parts["LanceGlow"]["bboxMinBlender"][1] >= parts["RefractionLance"]["bboxMinBlender"][1]:
                fail("shard_lancer: LanceGlow must protrude past RefractionLance tip")
            if parts["HaloGlow"]["bboxMinBlender"][1] >= parts["PrismHalo"]["bboxMinBlender"][1]:
                fail("shard_lancer: HaloGlow must sit proud in -Y of PrismHalo")
        elif eid == "crimson_veil":
            if parts["VeilRibbons"]["bboxMinBlender"][1] <= rear_ref + 0.18:
                fail("crimson_veil: VeilRibbons dorsal clearance < 0.18")
            _check_weapon_sat(eid, "LeftDagger", "LeftArm", ps)
            _check_weapon_sat(eid, "RightDagger", "RightArm", ps)
            if parts["LeftDaggerGlow"]["bboxMinBlender"][1] >= parts["LeftDagger"]["bboxMinBlender"][1]:
                fail("crimson_veil: LeftDaggerGlow must protrude past LeftDagger tip")
            if parts["RightDaggerGlow"]["bboxMinBlender"][1] >= parts["RightDagger"]["bboxMinBlender"][1]:
                fail("crimson_veil: RightDaggerGlow must protrude past RightDagger tip")

        pngs = batch6.generate_texture_pngs(eid, size=64, seed=2026)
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

    print("PASS: validate_art07_batch6.py (AST, PART_SHAPES, 3D OBB SAT, dorsal clearance, exposed tells, no-gold, PNGs, budgets)")


if __name__ == "__main__":
    main()
