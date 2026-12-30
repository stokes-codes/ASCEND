"""Strict pure-Python validator for ART-07 V2 Group 1 (SootCleaver, BrazierAcolyte, GrateBulwark, SlagSower)."""

from __future__ import annotations

import ast
import math
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import art07_v2_group1_enemies as grp  # noqa: E402


EXPECTED_CONTRACTS = {
    "soot_cleaver": {
        "Torso": ("Torso", [0.0, 0.0, 3.35]),
        "Head": ("Head", [0.0, -0.18, 4.88]),
        "LeftArm": ("LeftArm", [-1.26, 0.0, 4.45]),
        "RightArm": ("RightArm", [1.26, 0.0, 4.45]),
        "LeftLeg": ("LeftLeg", [-0.52, 0.0, 1.94]),
        "RightLeg": ("RightLeg", [0.52, 0.0, 1.94]),
        "Cleaver": ("LeftArm", [-1.26, 0.0, 4.45]),
        "Chest": ("Torso", [0.0, -0.64, 3.45]),
        "WeaponGlow": ("LeftArm", [-1.26, 0.0, 4.45]),
    },
    "brazier_acolyte": {
        "Torso": ("Torso", [0.0, 0.0, 3.4]),
        "Head": ("Head", [0.0, -0.18, 5.3]),
        "LeftArm": ("LeftArm", [-1.05, -0.04, 4.78]),
        "RightArm": ("RightArm", [1.05, -0.04, 4.78]),
        "LeftLeg": ("LeftLeg", [-0.4, 0.0, 2.15]),
        "RightLeg": ("RightLeg", [0.4, 0.0, 2.15]),
        "YokeFrame": ("Torso", [0.0, 0.68, 5.26]),
        "LeftBrazier": ("LeftBrazier", [-2.02, 0.05, 5.25]),
        "RightBrazier": ("RightBrazier", [2.02, 0.05, 5.25]),
        "Chest": ("Torso", [0.0, -0.5, 4.02]),
        "LeftBrazierGlow": ("LeftBrazier", [-2.02, 0.05, 5.25]),
        "RightBrazierGlow": ("RightBrazier", [2.02, 0.05, 5.25]),
    },
    "grate_bulwark": {
        "Torso": ("Torso", [0.0, 0.0, 3.85]),
        "Head": ("Head", [0.0, -0.1, 5.82]),
        "LeftArm": ("LeftArm", [-1.68, 0.0, 5.05]),
        "RightArm": ("RightArm", [1.68, 0.0, 5.05]),
        "LeftLeg": ("LeftLeg", [-0.74, 0.0, 2.04]),
        "RightLeg": ("RightLeg", [0.74, 0.0, 2.04]),
        "GrateShield": ("RightArm", [1.68, 0.0, 5.05]),
        "Chest": ("Torso", [0.0, -0.78, 3.95]),
        "ShieldGlow": ("RightArm", [1.68, 0.0, 5.05]),
    },
    "slag_sower": {
        "Torso": ("Torso", [0.0, 0.0, 3.18]),
        "Head": ("Head", [0.0, -0.1, 4.72]),
        "LeftArm": ("LeftArm", [-1.36, 0.0, 4.38]),
        "RightArm": ("RightArm", [1.36, 0.0, 4.38]),
        "LeftLeg": ("LeftLeg", [-0.56, 0.0, 1.86]),
        "RightLeg": ("RightLeg", [0.56, 0.0, 1.86]),
        "SlagLadle": ("LeftArm", [-1.36, 0.0, 4.38]),
        "Chest": ("Torso", [0.0, -0.65, 3.25]),
        "LadleGlow": ("LeftArm", [-1.36, 0.0, 4.38]),
    },
}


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


def _luma_stats(px: list[tuple[int, int, int]], w: int, h: int) -> tuple[float, float, float]:
    lumas = [0.2126 * r + 0.7152 * g + 0.0722 * b for r, g, b in px]
    mean = sum(lumas) / len(lumas)
    std = math.sqrt(sum((v - mean) ** 2 for v in lumas) / len(lumas))
    # Edge seam check (compare opposite borders for seamless wrap)
    top_bot = sum(abs(lumas[x] - lumas[(h - 1) * w + x]) for x in range(w)) / w
    left_right = sum(abs(lumas[y * w] - lumas[y * w + (w - 1)]) for y in range(h)) / h
    return mean, std, max(top_bot, left_right)


def main() -> None:
    src = (HERE / "art07_v2_group1_enemies.py").read_text(encoding="utf-8")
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

    for eid in grp.DEFAULT_ENEMIES:
        summary = grp.blockout_summary(eid)
        if summary["boundsBasis"] != "EXACT_SCULPTED_VERTEX_BOUNDS":
            fail(f"{eid}: unexpected boundsBasis={summary['boundsBasis']}")
        if summary["feetMinZ"] != 0.0:
            fail(f"{eid}: feetMinZ={summary['feetMinZ']} != 0.0")
        if summary["facingBlender"] != "-Y":
            fail(f"{eid}: facingBlender != -Y")
        if not (1800 <= summary["builtTriangles"] <= 3500):
            fail(f"{eid}: builtTriangles={summary['builtTriangles']} outside [1800, 3500]")
        for pose_name, desc in summary["animationPoses"].items():
            if "gold" in desc.lower():
                fail(f"{eid}.animationPoses.{pose_name}: contains deprecated 'gold' wording")

        parts = summary["parts"]
        exp = EXPECTED_CONTRACTS[eid]
        if set(parts.keys()) != set(exp.keys()):
            fail(f"{eid}: part mismatch got={sorted(parts.keys())} expected={sorted(exp.keys())}")
        for pname, (eparent, epiv) in exp.items():
            p = parts[pname]
            if p["parentLimb"] != eparent:
                fail(f"{eid}.{pname}: parentLimb={p['parentLimb']} != {eparent}")
            if any(abs(p["pivotBlender"][i] - epiv[i]) > 1e-4 for i in range(3)):
                fail(f"{eid}.{pname}: pivot={p['pivotBlender']} != {epiv}")
            wp = p["plannedWeldOffsetRoblox"]
            wf = p["plannedWeldOffsetFromParentLimbRoblox"]
            pd = p["accessoryPivotMinusParentPivotRoblox"]
            for idx in range(3):
                if abs(wf[idx] - (wp[idx] + pd[idx])) > 1e-3:
                    fail(f"{eid}.{pname}: weld identity mismatch axis {idx}")

        # Outward winding & non-degenerate triangle check on EVERY closed sub-shell
        meshes = grp.build_enemy_meshes(eid)
        degen = 0
        for pname, mb in meshes.items():
            for ts, te in mb.shell_ranges:
                sub = mb.tris[ts:te]
                vol = grp._signed_volume(mb.verts, sub)
                if vol <= 0.0:
                    fail(f"{eid}.{pname}: inside-out/zero-volume shell vol={vol:.6f}")
                for a, b, c in sub:
                    va, vb, vc = mb.verts[a], mb.verts[b], mb.verts[c]
                    cr = grp._vcross(grp._vsub(vb, va), grp._vsub(vc, va))
                    area = 0.5 * grp._vlen(cr)
                    if area <= 1e-7:
                        degen += 1
        if degen:
            fail(f"{eid}: degen={degen}")

        # Special clearance check: BrazierAcolyte YokeFrame sits behind Head across Head X span
        if eid == "brazier_acolyte":
            hy_max = parts["Head"]["bboxMaxBlender"][1]
            # Check center bar of YokeFrame inside head X range [-0.8, 0.8]
            yoke_center_y = min(v[1] for v in meshes["YokeFrame"].verts if -0.8 <= v[0] <= 0.8)
            if yoke_center_y <= hy_max:
                fail(f"brazier_acolyte: YokeFrame center minY={yoke_center_y:.3f} <= Head maxY={hy_max:.3f}")

        # Readable seamless PBR texture check
        pngs = grp.generate_texture_pngs(eid, size=64, seed=2026)
        if len(pngs) != 4:
            fail(f"{eid}: expected 4 PNGs, got {len(pngs)}")
        albedo_lumas = []
        for fn, data in pngs.items():
            w, h, px = _decode_png_rgb(data)
            mean, std, edge_diff = _luma_stats(px, w, h)
            if (w, h) != (64, 64) or std < 8.0:
                fail(f"{fn}: bad PNG size or low variance (std={std:.2f})")
            if edge_diff > 10.0:
                fail(f"{fn}: seam jump too large (edge_diff={edge_diff:.2f})")
            if "albedo" in fn:
                if mean < 65.0:
                    fail(f"{fn}: albedo too dark (mean_luma={mean:.1f} < 65.0)")
                albedo_lumas.append(f"{mean:.0f}")

        print(
            f"OK {eid}: parts={len(parts)}, dims={summary['widthStuds']}W x {summary['depthStuds']}D x {summary['heightStuds']}H, "
            f"EXACT_TRIS={summary['builtTriangles']}/{summary['triangleBudget']}, feetMinZ={summary['feetMinZ']}, "
            f"albedoLuma={','.join(albedo_lumas)}, degens=0, insideOut=0"
        )

    print("PASS: validate_art07_v2_group1.py (AST, exact contracts, outward winding, 0 degens, readable PNGs, <=3500 tris)")


if __name__ == "__main__":
    main()
