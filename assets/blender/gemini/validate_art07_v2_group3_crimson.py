"""Strict pure-Python validator for ART-07 V2 Group 3 (Crimson Abyss F26-F50, 7 enemies)."""

from __future__ import annotations

import ast
import math
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import art07_v2_group3_crimson_enemies as grp  # noqa: E402


EXPECTED = {
    "mirror_duelist": {
        "Torso": ("Torso", [0.0, 0.0, 3.92]), "Head": ("Head", [0.0, -0.04, 5.54]),
        "LeftArm": ("LeftArm", [-1.12, 0.0, 5.12]), "RightArm": ("RightArm", [1.12, 0.0, 5.12]),
        "LeftLeg": ("LeftLeg", [-0.4, 0.0, 2.02]), "RightLeg": ("RightLeg", [0.4, 0.0, 2.02]),
        "MirrorMantle": ("Torso", [-0.18, 0.92, 4.3]), "MirrorBlade": ("LeftArm", [-1.12, 0.0, 5.12]),
        "Chest": ("Torso", [0.0, -0.54, 4.08]), "BladeGlow": ("LeftArm", [-1.12, 0.0, 5.12]),
    },
    "shard_lancer": {
        "Torso": ("Torso", [0.0, 0.0, 3.82]), "Head": ("Head", [0.0, -0.04, 5.37]),
        "LeftArm": ("LeftArm", [-1.06, 0.0, 5.04]), "RightArm": ("RightArm", [1.06, 0.0, 5.04]),
        "LeftLeg": ("LeftLeg", [-0.36, 0.0, 1.72]), "RightLeg": ("RightLeg", [0.36, 0.0, 1.72]),
        "PrismHalo": ("Torso", [0.0, 0.92, 5.44]), "RefractionLance": ("LeftArm", [-1.06, 0.0, 5.04]),
        "Chest": ("Torso", [0.0, -0.5, 3.94]), "LanceGlow": ("LeftArm", [-1.06, 0.0, 5.04]),
        "HaloGlow": ("Torso", [0.0, 0.92, 5.44]),
    },
    "crimson_veil": {
        "Torso": ("Torso", [0.0, 0.0, 3.42]), "Head": ("Head", [0.0, -0.04, 4.83]),
        "LeftArm": ("LeftArm", [-1.0, 0.0, 4.64]), "RightArm": ("RightArm", [1.0, 0.0, 4.64]),
        "LeftLeg": ("LeftLeg", [-0.34, 0.0, 1.76]), "RightLeg": ("RightLeg", [0.34, 0.0, 1.76]),
        "VeilRibbons": ("Torso", [0.0, 0.84, 3.68]),
        "LeftDagger": ("LeftArm", [-1.0, 0.0, 4.64]), "RightDagger": ("RightArm", [1.0, 0.0, 4.64]),
        "Chest": ("Torso", [0.0, -0.48, 3.54]),
        "LeftDaggerGlow": ("LeftArm", [-1.0, 0.0, 4.64]), "RightDaggerGlow": ("RightArm", [1.0, 0.0, 4.64]),
    },
    "prism_aegis": {
        "Torso": ("Torso", [0.0, 0.0, 4.18]), "Head": ("Head", [0.0, -0.06, 5.8]),
        "LeftArm": ("LeftArm", [-1.42, 0.0, 5.52]), "RightArm": ("RightArm", [1.42, 0.0, 5.52]),
        "LeftLeg": ("LeftLeg", [-0.56, 0.0, 2.22]), "RightLeg": ("RightLeg", [0.56, 0.0, 2.22]),
        "AegisShield": ("RightArm", [1.42, 0.0, 5.52]), "FacetBaton": ("LeftArm", [-1.42, 0.0, 5.52]),
        "Chest": ("Torso", [0.0, -0.64, 4.26]),
        "ShieldGlow": ("RightArm", [1.42, 0.0, 5.52]), "BatonGlow": ("LeftArm", [-1.42, 0.0, 5.52]),
    },
    "echo_cantor": {
        "Torso": ("Torso", [0.0, 0.0, 3.58]), "Head": ("Head", [0.0, -0.04, 5.15]),
        "LeftArm": ("LeftArm", [-0.96, 0.0, 4.82]), "RightArm": ("RightArm", [0.96, 0.0, 4.82]),
        "LeftLeg": ("LeftLeg", [-0.32, 0.0, 1.64]), "RightLeg": ("RightLeg", [0.32, 0.0, 1.64]),
        "EchoTines": ("Torso", [0.0, 0.88, 4.88]), "Chest": ("Torso", [0.0, -0.5, 3.66]),
        "LeftTineGlow": ("Torso", [-1.04, 0.88, 5.42]), "RightTineGlow": ("Torso", [1.04, 0.88, 5.42]),
    },
    "pane_shatterer": {
        "Torso": ("Torso", [0.0, 0.0, 3.96]), "Head": ("Head", [0.0, -0.06, 5.53]),
        "LeftArm": ("LeftArm", [-1.4, 0.0, 5.26]), "RightArm": ("RightArm", [1.4, 0.0, 5.26]),
        "LeftLeg": ("LeftLeg", [-0.54, 0.0, 2.06]), "RightLeg": ("RightLeg", [0.54, 0.0, 2.06]),
        "ShardRack": ("Torso", [0.0, 1.0, 4.95]), "GlassMaul": ("LeftArm", [-1.4, 0.0, 5.26]),
        "Chest": ("Torso", [0.0, -0.62, 4.04]), "MaulGlow": ("LeftArm", [-1.4, 0.0, 5.26]),
    },
    "glass_tribune": {
        "Torso": ("Torso", [0.0, 0.0, 4.86]), "Head": ("Head", [0.0, -0.06, 7.0]),
        "LeftArm": ("LeftArm", [-1.7, 0.0, 6.6]), "RightArm": ("RightArm", [1.7, 0.0, 6.6]),
        "LeftLeg": ("LeftLeg", [-0.68, 0.0, 2.6]), "RightLeg": ("RightLeg", [0.68, 0.0, 2.6]),
        "TribuneFins": ("Torso", [0.0, 1.1, 6.1]), "TribuneGlaive": ("LeftArm", [-1.7, 0.0, 6.6]),
        "Chest": ("Torso", [0.0, -0.72, 5.02]),
        "LeftFinGlow": ("Torso", [-1.32, 1.1, 6.5]), "CenterFinGlow": ("Torso", [0.0, 1.1, 6.96]),
        "RightFinGlow": ("Torso", [1.32, 1.1, 6.5]), "GlaiveGlow": ("LeftArm", [-1.7, 0.0, 6.6]),
    },
}


def fail(msg: str) -> None:
    print(f"FAIL: {msg}", file=sys.stderr); sys.exit(1)


def _decode_png(data: bytes):
    pos, w, h, idat = 8, 0, 0, bytearray()
    while pos < len(data):
        ln = struct.unpack_from(">I", data, pos)[0]; ct, pl = data[pos + 4 : pos + 8], data[pos + 8 : pos + 8 + ln]; pos += 12 + ln
        if ct == b"IHDR":
            w, h, _, _ = struct.unpack_from(">IIBB", pl)
        elif ct == b"IDAT":
            idat.extend(pl)
        elif ct == b"IEND":
            break
    raw = zlib.decompress(bytes(idat)); st = 1 + w * 3
    return w, h, [(raw[y * st + 1 + x * 3], raw[y * st + 2 + x * 3], raw[y * st + 3 + x * 3]) for y in range(h) for x in range(w)]


def main() -> None:
    src = (HERE / "art07_v2_group3_crimson_enemies.py").read_text(encoding="utf-8")
    tree = ast.parse(src); defs = {n.name for n in ast.walk(tree) if isinstance(n, ast.FunctionDef)}
    for node in ast.walk(tree):
        if isinstance(node, ast.Attribute) and node.attr in ("use_auto_smooth", "recalc_face_normals"):
            fail(f"forbidden attr {node.attr}")
        if isinstance(node, ast.Call) and isinstance(node.func, ast.Name) and node.func.id.startswith("_") and not node.func.id.startswith("__") and node.func.id not in defs:
            fail(f"undefined helper {node.func.id}")
    for bad in ("#EBC86E", "#F5C542"):
        if bad.lower() in src.lower():
            fail(f"deprecated hex {bad}")
    for eid in grp.DEFAULT_ENEMIES:
        s = grp.blockout_summary(eid)
        if s["feetMinZ"] != 0.0 or s["facingBlender"] != "-Y" or not (1000 <= s["builtTriangles"] <= 3500):
            fail(f"{eid}: bad tris={s['builtTriangles']} feetMinZ={s['feetMinZ']}")
        exp = EXPECTED[eid]
        if set(s["parts"].keys()) != set(exp.keys()):
            fail(f"{eid}: part mismatch")
        for pname, (ep, epiv) in exp.items():
            p = s["parts"][pname]
            if p["parentLimb"] != ep or any(abs(p["pivotBlender"][i] - epiv[i]) > 1e-4 for i in range(3)):
                fail(f"{eid}.{pname}: contract mismatch")
        meshes = grp.build_enemy_meshes(eid)
        for arm in ("LeftArm", "RightArm"):
            _, a_mx = meshes[arm].bounds()
            a_mn, _ = meshes[arm].bounds()
            t_near = [v for v in meshes["Torso"].verts if abs(v[2] - (a_mx[2] - 0.35)) < 0.7]
            if not t_near:
                fail(f"{eid}.{arm}: no torso geometry near shoulder height")
            tx_mn = min(v[0] for v in t_near); tx_mx = max(v[0] for v in t_near)
            gap = (tx_mn - a_mx[0]) if arm == "LeftArm" else (a_mn[0] - tx_mx)
            if gap > -0.15:
                fail(f"{eid}.{arm}: shoulder disconnected/shallow (gap={gap:+.2f}, need <= -0.15)")
        for pname, mb in meshes.items():
            for ts, te in mb.shell_ranges:
                sub = mb.tris[ts:te]
                if grp._signed_volume(mb.verts, sub) <= 0.0:
                    fail(f"{eid}.{pname}: inside-out")
                for a, b, c in sub:
                    if 0.5 * grp._vlen(grp._vcross(grp._vsub(mb.verts[b], mb.verts[a]), grp._vsub(mb.verts[c], mb.verts[a]))) <= 1e-7:
                        fail(f"{eid}.{pname}: degen tri")
        pngs = grp.generate_texture_pngs(eid, 256, 2026); lumas = []
        for fn, data in pngs.items():
            w, h, px = _decode_png(data)
            ls = [0.2126 * r + 0.7152 * g + 0.0722 * b for r, g, b in px]
            mean = sum(ls) / len(ls); std = math.sqrt(sum((v - mean) ** 2 for v in ls) / len(ls))
            ed = max(sum(abs(ls[x] - ls[(h - 1) * w + x]) for x in range(w)) / w, sum(abs(ls[y * w] - ls[y * w + (w - 1)]) for y in range(h)) / h)
            if std < 8.0 or ed > 10.0:
                fail(f"{fn}: std={std:.2f} ed={ed:.2f}")
            if "albedo" in fn:
                if mean < 65.0:
                    fail(f"{fn}: dark luma={mean:.1f}")
                lumas.append(f"{mean:.0f}")
        print(f"OK {eid}: parts={len(s['parts'])}, {s['widthStuds']}W x {s['depthStuds']}D x {s['heightStuds']}H, TRIS={s['builtTriangles']}/3500, luma={','.join(lumas)}, degens=0, insideOut=0")
    print("PASS: validate_art07_v2_group3_crimson.py (7/7 Crimson Abyss, 0 hoods, varied chests & stances, <=3500 tris)")


if __name__ == "__main__":
    main()
