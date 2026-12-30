"""Strict pure-Python validator for ART-07 V2 Group 2 (7 remaining F6-F25 monsters)."""

from __future__ import annotations

import ast
import math
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import art07_v2_group2_enemies as grp  # noqa: E402


EXPECTED_CONTRACTS = {
    "kiln_reaver": {
        "Torso": ("Torso", [0.0, 0.0, 3.9]), "Head": ("Head", [0.0, -0.1, 5.56]),
        "LeftArm": ("LeftArm", [-1.66, 0.0, 4.95]), "RightArm": ("RightArm", [1.66, 0.0, 4.95]),
        "LeftLeg": ("LeftLeg", [-0.68, 0.0, 2.04]), "RightLeg": ("RightLeg", [0.68, 0.0, 2.04]),
        "Chest": ("Torso", [0.0, -0.72, 3.95]),
        "LeftGauntletGlow": ("LeftArm", [-1.66, 0.0, 4.95]), "RightGauntletGlow": ("RightArm", [1.66, 0.0, 4.95]),
    },
    "cinder_scribe": {
        "Torso": ("Torso", [0.0, 0.0, 3.55]), "Head": ("Head", [0.0, -0.06, 5.08]),
        "LeftArm": ("LeftArm", [-0.94, 0.0, 4.62]), "RightArm": ("RightArm", [0.94, 0.0, 4.62]),
        "LeftLeg": ("LeftLeg", [-0.34, 0.0, 1.58]), "RightLeg": ("RightLeg", [0.34, 0.0, 1.58]),
        "BackTablet": ("Torso", [0.0, 0.84, 4.15]), "Chest": ("Torso", [0.0, -0.48, 3.65]),
        "StylusGlow": ("LeftArm", [-0.94, 0.0, 4.62]),
    },
    "choir_mender": {
        "Torso": ("Torso", [0.0, 0.0, 3.45]), "Head": ("Head", [0.0, -0.04, 4.97]),
        "LeftArm": ("LeftArm", [-0.92, 0.0, 4.62]), "RightArm": ("RightArm", [0.92, 0.0, 4.62]),
        "LeftLeg": ("LeftLeg", [-0.3, 0.0, 1.52]), "RightLeg": ("RightLeg", [0.3, 0.0, 1.52]),
        "ShoulderHarp": ("Torso", [0.0, 0.8, 4.65]), "Chest": ("Torso", [0.0, -0.48, 3.55]),
        "HarpGlow": ("Torso", [0.0, 0.8, 4.65]),
    },
    "moth_vesper": {
        "Torso": ("Torso", [0.0, 0.0, 3.15]), "Head": ("Head", [0.0, -0.04, 4.36]),
        "LeftArm": ("LeftArm", [-0.82, 0.0, 4.18]), "RightArm": ("RightArm", [0.82, 0.0, 4.18]),
        "LeftLeg": ("LeftLeg", [-0.28, 0.0, 1.68]), "RightLeg": ("RightLeg", [0.28, 0.0, 1.68]),
        "LeftWing": ("Torso", [-0.58, 0.82, 3.85]), "RightWing": ("Torso", [0.58, 0.82, 3.85]),
        "Chest": ("Torso", [0.0, -0.46, 3.3]),
        "LeftWingGlow": ("LeftWing", [-0.58, 0.82, 3.85]), "RightWingGlow": ("RightWing", [0.58, 0.82, 3.85]),
    },
    "relic_phalanx": {
        "Torso": ("Torso", [0.0, 0.0, 4.3]), "Head": ("Head", [0.0, -0.08, 5.97]),
        "LeftArm": ("LeftArm", [-1.48, 0.0, 5.55]), "RightArm": ("RightArm", [1.48, 0.0, 5.55]),
        "LeftLeg": ("LeftLeg", [-0.58, 0.0, 2.3]), "RightLeg": ("RightLeg", [0.58, 0.0, 2.3]),
        "LeftBuckler": ("LeftArm", [-1.48, 0.0, 5.55]), "RightBuckler": ("RightArm", [1.48, 0.0, 5.55]),
        "Spear": ("LeftArm", [-1.48, 0.0, 5.55]), "Chest": ("Torso", [0.0, -0.64, 4.42]),
        "SpearGlow": ("LeftArm", [-1.48, 0.0, 5.55]),
    },
    "censer_warden": {
        "Torso": ("Torso", [0.0, 0.0, 3.85]), "Head": ("Head", [0.0, -0.06, 5.64]),
        "LeftArm": ("LeftArm", [-1.26, 0.0, 5.33]), "RightArm": ("RightArm", [1.26, 0.0, 5.33]),
        "LeftLeg": ("LeftLeg", [-0.46, 0.0, 1.92]), "RightLeg": ("RightLeg", [0.46, 0.0, 1.92]),
        "CenserChain": ("LeftArm", [-1.26, 0.0, 5.33]), "CenserHead": ("LeftArm", [-1.32, -0.52, 2.24]),
        "Chest": ("Torso", [0.0, -0.58, 3.95]), "CenserGlow": ("LeftArm", [-1.32, -0.52, 2.24]),
    },
    "furnace_precentor": {
        "Torso": ("Torso", [0.0, 0.0, 4.78]), "Head": ("Head", [0.0, -0.06, 6.9]),
        "LeftArm": ("LeftArm", [-1.72, 0.0, 6.52]), "RightArm": ("RightArm", [1.72, 0.0, 6.52]),
        "LeftLeg": ("LeftLeg", [-0.68, 0.0, 2.56]), "RightLeg": ("RightLeg", [0.68, 0.0, 2.56]),
        "PipeFins": ("Torso", [0.0, 1.06, 5.1]), "Crozier": ("LeftArm", [-1.72, 0.0, 6.52]),
        "Chest": ("Torso", [0.0, -0.72, 4.92]),
        "LeftPipeGlow": ("Torso", [-1.2, 1.08, 6.32]), "CenterPipeGlow": ("Torso", [0.0, 1.08, 6.76]),
        "RightPipeGlow": ("Torso", [1.2, 1.08, 6.32]), "CrozierGlow": ("LeftArm", [-1.72, 0.0, 6.52]),
    },
}


def fail(msg: str) -> None:
    print(f"FAIL: {msg}", file=sys.stderr)
    sys.exit(1)


def _decode_png_rgb(data: bytes) -> tuple[int, int, list[tuple[int, int, int]]]:
    pos, w, h, idat = 8, 0, 0, bytearray()
    while pos < len(data):
        ln = struct.unpack_from(">I", data, pos)[0]
        ct = data[pos + 4 : pos + 8]
        pl = data[pos + 8 : pos + 8 + ln]
        pos += 12 + ln
        if ct == b"IHDR":
            w, h, _, _ = struct.unpack_from(">IIBB", pl)
        elif ct == b"IDAT":
            idat.extend(pl)
        elif ct == b"IEND":
            break
    raw = zlib.decompress(bytes(idat))
    stride = 1 + w * 3
    return w, h, [(raw[y * stride + 1 + x * 3], raw[y * stride + 2 + x * 3], raw[y * stride + 3 + x * 3]) for y in range(h) for x in range(w)]


def _luma_stats(px: list[tuple[int, int, int]], w: int, h: int) -> tuple[float, float, float]:
    lumas = [0.2126 * r + 0.7152 * g + 0.0722 * b for r, g, b in px]
    mean = sum(lumas) / len(lumas)
    std = math.sqrt(sum((v - mean) ** 2 for v in lumas) / len(lumas))
    tb = sum(abs(lumas[x] - lumas[(h - 1) * w + x]) for x in range(w)) / w
    lr = sum(abs(lumas[y * w] - lumas[y * w + (w - 1)]) for y in range(h)) / h
    return mean, std, max(tb, lr)


def main() -> None:
    src = (HERE / "art07_v2_group2_enemies.py").read_text(encoding="utf-8")
    tree = ast.parse(src)
    defs = {n.name for n in ast.walk(tree) if isinstance(n, ast.FunctionDef)}
    for node in ast.walk(tree):
        if isinstance(node, ast.Attribute) and node.attr in ("use_auto_smooth", "recalc_face_normals"):
            fail(f"forbidden Blender 5.x attr: {node.attr}")
        if isinstance(node, ast.Call) and isinstance(node.func, ast.Name) and node.func.id.startswith("_") and not node.func.id.startswith("__") and node.func.id not in defs:
            fail(f"undefined helper: {node.func.id}")
    for bad in ("#EBC86E", "#F5C542"):
        if bad.lower() in src.lower():
            fail(f"deprecated hex {bad}")

    for eid in grp.DEFAULT_ENEMIES:
        s = grp.blockout_summary(eid)
        if s["feetMinZ"] != 0.0 or s["facingBlender"] != "-Y" or not (1600 <= s["builtTriangles"] <= 3500):
            fail(f"{eid}: bad bounds/tris={s['builtTriangles']} feetMinZ={s['feetMinZ']}")
        for pname, desc in s["animationPoses"].items():
            if "gold" in desc.lower():
                fail(f"{eid}.{pname}: gold wording")
        exp = EXPECTED_CONTRACTS[eid]
        if set(s["parts"].keys()) != set(exp.keys()):
            fail(f"{eid}: part mismatch")
        for pname, (ep, epiv) in exp.items():
            p = s["parts"][pname]
            if p["parentLimb"] != ep or any(abs(p["pivotBlender"][i] - epiv[i]) > 1e-4 for i in range(3)):
                fail(f"{eid}.{pname}: contract mismatch")
            for idx in range(3):
                if abs(p["plannedWeldOffsetFromParentLimbRoblox"][idx] - (p["plannedWeldOffsetRoblox"][idx] + p["accessoryPivotMinusParentPivotRoblox"][idx])) > 1e-3:
                    fail(f"{eid}.{pname}: weld mismatch")
        meshes = grp.build_enemy_meshes(eid)
        for pname, mb in meshes.items():
            for ts, te in mb.shell_ranges:
                sub = mb.tris[ts:te]
                if grp._signed_volume(mb.verts, sub) <= 0.0:
                    fail(f"{eid}.{pname}: inside-out shell")
                for a, b, c in sub:
                    if 0.5 * grp._vlen(grp._vcross(grp._vsub(mb.verts[b], mb.verts[a]), grp._vsub(mb.verts[c], mb.verts[a]))) <= 1e-7:
                        fail(f"{eid}.{pname}: degen tri")
        pngs = grp.generate_texture_pngs(eid, size=64, seed=2026)
        lumas = []
        for fn, data in pngs.items():
            w, h, px = _decode_png_rgb(data)
            mean, std, ed = _luma_stats(px, w, h)
            if (w, h) != (64, 64) or std < 8.0 or ed > 10.0:
                fail(f"{fn}: std={std:.2f} edge_diff={ed:.2f}")
            if "albedo" in fn:
                if mean < 65.0:
                    fail(f"{fn}: dark luma={mean:.1f}")
                lumas.append(f"{mean:.0f}")
        print(f"OK {eid}: parts={len(s['parts'])}, {s['widthStuds']}W x {s['depthStuds']}D x {s['heightStuds']}H, TRIS={s['builtTriangles']}/3500, luma={','.join(lumas)}, degens=0, insideOut=0")

    print("PASS: validate_art07_v2_group2.py (7/7 F6-F25 completion, <=3500 tris, exact contracts, seamless PNGs)")


if __name__ == "__main__":
    main()
