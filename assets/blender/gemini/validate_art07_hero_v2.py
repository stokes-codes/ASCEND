"""Strict pure-Python validator for ART-07 Hero Silhouette V2 (CinderHound, IroncladFlayer, AshBellCantor)."""

from __future__ import annotations

import ast
import math
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import art07_hero_v2_enemies as hero  # noqa: E402


EXPECTED_CONTRACTS = {
    "cinder_hound": {
        "Torso": ("Torso", [0.0, 0.0, 1.85]),
        "Head": ("Head", [0.0, -1.45, 2.15]),
        "FrontLeftLeg": ("FrontLeftLeg", [-0.64, -1.05, 1.6]),
        "FrontRightLeg": ("FrontRightLeg", [0.64, -1.05, 1.6]),
        "BackLeftLeg": ("BackLeftLeg", [-0.62, 1.05, 1.55]),
        "BackRightLeg": ("BackRightLeg", [0.62, 1.05, 1.55]),
        "TailSpine": ("Torso", [0.0, 1.55, 2.05]),
        "Chest": ("Torso", [0.0, -1.08, 1.38]),
        "JawGlow": ("Head", [0.0, -1.45, 2.15]),
    },
    "ironclad_flayer": {
        "Torso": ("Torso", [0.0, 0.0, 4.1]),
        "Head": ("Head", [0.0, -0.14, 6.35]),
        "LeftArm": ("LeftArm", [-1.92, 0.0, 5.75]),
        "RightArm": ("RightArm", [1.92, 0.0, 5.75]),
        "LeftLeg": ("LeftLeg", [-0.82, 0.0, 2.9]),
        "RightLeg": ("RightLeg", [0.82, 0.0, 2.9]),
        "LeftFlail": ("LeftArm", [-1.92, 0.0, 5.75]),
        "RightFlail": ("RightArm", [1.92, 0.0, 5.75]),
        "Chest": ("Torso", [0.0, -0.88, 4.78]),
        "LeftFlailGlow": ("LeftArm", [-1.92, 0.0, 5.75]),
        "RightFlailGlow": ("RightArm", [1.92, 0.0, 5.75]),
    },
    "ash_bell_cantor": {
        "Torso": ("Torso", [0.0, 0.0, 3.55]),
        "Head": ("Head", [0.0, -0.1, 5.28]),
        "LeftArm": ("LeftArm", [-1.02, 0.0, 4.72]),
        "RightArm": ("RightArm", [1.02, 0.0, 4.72]),
        "LeftLeg": ("LeftLeg", [-0.38, 0.0, 1.64]),
        "RightLeg": ("RightLeg", [0.38, 0.0, 1.64]),
        "BellStave": ("LeftArm", [-1.02, 0.0, 4.72]),
        "HangingBell": ("LeftArm", [-1.58, -0.78, 6.2]),
        "Chest": ("Torso", [0.0, -0.48, 3.85]),
        "BellGlow": ("HangingBell", [-1.58, -0.78, 6.2]),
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


def _luma_stats(px: list[tuple[int, int, int]]) -> tuple[float, float]:
    lumas = [0.2126 * r + 0.7152 * g + 0.0722 * b for r, g, b in px]
    mean = sum(lumas) / len(lumas)
    std = math.sqrt(sum((v - mean) ** 2 for v in lumas) / len(lumas))
    return mean, std


def main() -> None:
    src = (HERE / "art07_hero_v2_enemies.py").read_text(encoding="utf-8")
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

    for eid in hero.DEFAULT_ENEMIES:
        summary = hero.blockout_summary(eid)
        if summary["boundsBasis"] != "EXACT_SCULPTED_VERTEX_BOUNDS":
            fail(f"{eid}: unexpected boundsBasis={summary['boundsBasis']}")
        if summary["feetMinZ"] != 0.0:
            fail(f"{eid}: feetMinZ={summary['feetMinZ']} != 0.0")
        lo, hi = (3200, 4500) if summary["isElite"] else (2000, 3500)
        if not (lo <= summary["builtTriangles"] <= hi):
            fail(f"{eid}: builtTriangles={summary['builtTriangles']} outside [{lo}, {hi}]")
        for pose_name, desc in summary["animationPoses"].items():
            if "gold" in desc.lower():
                fail(f"{eid}.animationPoses.{pose_name}: contains deprecated 'gold' wording")

        # Exact preserved part names, parent map & pivots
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
        meshes = hero.build_enemy_meshes(eid)
        neg_shells = 0
        degen = 0
        for pname, mb in meshes.items():
            for ts, te in mb.shell_ranges:
                sub = mb.tris[ts:te]
                vol = hero._signed_volume(mb.verts, sub)
                if vol <= 0.0:
                    neg_shells += 1
                    fail(f"{eid}.{pname}: inside-out/zero-volume shell vol={vol:.6f}")
                for a, b, c in sub:
                    va, vb, vc = mb.verts[a], mb.verts[b], mb.verts[c]
                    cr = hero._vcross(hero._vsub(vb, va), hero._vsub(vc, va))
                    area = 0.5 * hero._vlen(cr)
                    if area <= 1e-7:
                        degen += 1
        if neg_shells or degen:
            fail(f"{eid}: neg_shells={neg_shells}, degen={degen}")

        # Texture readability check (no near-black albedos!)
        pngs = hero.generate_texture_pngs(eid, size=64, seed=2026)
        if len(pngs) != 4:
            fail(f"{eid}: expected 4 PNGs, got {len(pngs)}")
        albedo_lumas = []
        for fn, data in pngs.items():
            w, h, px = _decode_png_rgb(data)
            mean, std = _luma_stats(px)
            if (w, h) != (64, 64) or std < 8.0:
                fail(f"{fn}: bad PNG size or low variance (std={std:.2f})")
            if "albedo" in fn:
                if mean < 65.0:
                    fail(f"{fn}: albedo too dark (mean_luma={mean:.1f} < 65.0)")
                albedo_lumas.append(f"{mean:.0f}")

        print(
            f"OK {eid}: parts={len(parts)}, dims={summary['widthStuds']}W x {summary['depthStuds']}D x {summary['heightStuds']}H, "
            f"EXACT_TRIS={summary['builtTriangles']}/{summary['triangleBudget']}, feetMinZ={summary['feetMinZ']}, "
            f"albedoLuma={','.join(albedo_lumas)}, degens=0, insideOut=0"
        )

    print("PASS: validate_art07_hero_v2.py (AST, exact contracts, outward winding, 0 degens, readable PNGs, budgets)")


if __name__ == "__main__":
    main()
