"""Strict pure-Python validator for ART-07 V2 Group 5 (Fallen Kingdom F76-F100, 7 enemies)."""

from __future__ import annotations

import ast
import math
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import art07_v2_group5_fallen_enemies as grp  # noqa: E402


EXPECTED = {
    "oathbreaker_knight": {
        "Torso": ("Torso", [0.0, 0.0, 4.02]), "Head": ("Head", [0.0, -0.06, 5.64]),
        "LeftArm": ("LeftArm", [-1.32, 0.0, 5.31]), "RightArm": ("RightArm", [1.32, 0.0, 5.31]),
        "LeftLeg": ("LeftLeg", [-0.5, 0.0, 2.12]), "RightLeg": ("RightLeg", [0.5, 0.0, 2.12]),
        "KnightMantle": ("Torso", [0.0, 0.96, 4.5]), "OathBlade": ("LeftArm", [-1.32, 0.0, 5.31]),
        "Chest": ("Torso", [0.0, -0.6, 4.1]), "BladeGlow": ("LeftArm", [-1.32, 0.0, 5.31]),
    },
    "decree_herald": {
        "Torso": ("Torso", [0.0, 0.0, 3.78]), "Head": ("Head", [0.0, -0.04, 5.34]),
        "LeftArm": ("LeftArm", [-1.06, 0.0, 5.03]), "RightArm": ("RightArm", [1.06, 0.0, 5.03]),
        "LeftLeg": ("LeftLeg", [-0.36, 0.0, 1.74]), "RightLeg": ("RightLeg", [0.36, 0.0, 1.74]),
        "HeraldArch": ("Torso", [0.0, 0.92, 5.42]), "BannerStaff": ("LeftArm", [-1.06, 0.0, 5.03]),
        "Chest": ("Torso", [0.0, -0.5, 3.88]), "LeftArchGlow": ("Torso", [-1.12, 0.92, 5.42]),
        "RightArchGlow": ("Torso", [1.12, 0.92, 5.42]), "StaffGlow": ("LeftArm", [-1.06, 0.0, 5.03]),
    },
    "crownless_scout": {
        "Torso": ("Torso", [0.0, 0.0, 3.48]), "Head": ("Head", [0.0, -0.04, 4.9]),
        "LeftArm": ("LeftArm", [-1.0, 0.0, 4.71]), "RightArm": ("RightArm", [1.0, 0.0, 4.71]),
        "LeftLeg": ("LeftLeg", [-0.34, 0.0, 1.78]), "RightLeg": ("RightLeg", [0.34, 0.0, 1.78]),
        "ScoutCloak": ("Torso", [0.0, 0.86, 3.74]),
        "LeftRoyalDagger": ("LeftArm", [-1.0, 0.0, 4.71]), "RightRoyalDagger": ("RightArm", [1.0, 0.0, 4.71]),
        "Chest": ("Torso", [0.0, -0.48, 3.6]),
        "LeftDaggerGlow": ("LeftArm", [-1.0, 0.0, 4.71]), "RightDaggerGlow": ("RightArm", [1.0, 0.0, 4.71]),
    },
    "throne_warden": {
        "Torso": ("Torso", [0.0, 0.0, 4.24]), "Head": ("Head", [0.0, -0.06, 5.9]),
        "LeftArm": ("LeftArm", [-1.46, 0.0, 5.6]), "RightArm": ("RightArm", [1.46, 0.0, 5.6]),
        "LeftLeg": ("LeftLeg", [-0.56, 0.0, 2.26]), "RightLeg": ("RightLeg", [0.56, 0.0, 2.26]),
        "ThroneShield": ("RightArm", [1.46, 0.0, 5.6]), "RoyalHalberd": ("LeftArm", [-1.46, 0.0, 5.6]),
        "Chest": ("Torso", [0.0, -0.66, 4.32]),
        "ShieldGlow": ("RightArm", [1.46, 0.0, 5.6]), "HalberdGlow": ("LeftArm", [-1.46, 0.0, 5.6]),
    },
    "banner_squire": {
        "Torso": ("Torso", [0.0, 0.0, 3.62]), "Head": ("Head", [0.0, -0.04, 5.19]),
        "LeftArm": ("LeftArm", [-0.98, 0.0, 4.86]), "RightArm": ("RightArm", [0.98, 0.0, 4.86]),
        "LeftLeg": ("LeftLeg", [-0.32, 0.0, 1.66]), "RightLeg": ("RightLeg", [0.32, 0.0, 1.66]),
        "SquireBanners": ("Torso", [0.0, 0.9, 4.92]), "Chest": ("Torso", [0.0, -0.51, 3.7]),
        "LeftBannerGlow": ("Torso", [-1.08, 0.9, 5.46]), "RightBannerGlow": ("Torso", [1.08, 0.9, 5.46]),
    },
    "censer_seneschal": {
        "Torso": ("Torso", [0.0, 0.0, 3.9]), "Head": ("Head", [0.0, -0.06, 5.7]),
        "LeftArm": ("LeftArm", [-1.28, 0.0, 5.39]), "RightArm": ("RightArm", [1.28, 0.0, 5.39]),
        "LeftLeg": ("LeftLeg", [-0.46, 0.0, 1.96]), "RightLeg": ("RightLeg", [0.46, 0.0, 1.96]),
        "RoyalCenserChain": ("LeftArm", [-1.28, 0.0, 5.39]), "RoyalCenserHead": ("LeftArm", [-1.34, -0.52, 2.3]),
        "Chest": ("Torso", [0.0, -0.6, 4.0]), "CenserGlow": ("LeftArm", [-1.34, -0.52, 2.3]),
    },
    "regent_hollow": {
        "Torso": ("Torso", [0.0, 0.0, 4.98]), "Head": ("Head", [0.0, -0.06, 7.16]),
        "LeftArm": ("LeftArm", [-1.74, 0.0, 6.73]), "RightArm": ("RightArm", [1.74, 0.0, 6.73]),
        "LeftLeg": ("LeftLeg", [-0.68, 0.0, 2.68]), "RightLeg": ("RightLeg", [0.68, 0.0, 2.68]),
        "RegentFins": ("Torso", [0.0, 1.11, 6.24]), "RegentGreatsword": ("LeftArm", [-1.74, 0.0, 6.73]),
        "Chest": ("Torso", [0.0, -0.74, 5.14]),
        "LeftFinGlow": ("Torso", [-1.36, 1.11, 6.62]), "CenterFinGlow": ("Torso", [0.0, 1.11, 7.1]),
        "RightFinGlow": ("Torso", [1.36, 1.11, 6.62]), "GreatswordGlow": ("LeftArm", [-1.74, 0.0, 6.73]),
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
    src = (HERE / "art07_v2_group5_fallen_enemies.py").read_text(encoding="utf-8")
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
        if s["containsFalseSummitReveal"] is not False:
            fail(f"{eid}: MUST keep containsFalseSummitReveal == False!")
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
            a_mn, a_mx = meshes[arm].bounds()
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
    print("PASS: validate_art07_v2_group5_fallen.py (7/7 Fallen Kingdom, 14/14 socketed arms+hands, NO reveal, <=3500 tris)")


if __name__ == "__main__":
    main()
