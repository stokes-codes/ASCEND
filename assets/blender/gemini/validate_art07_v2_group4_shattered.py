"""Strict pure-Python validator for ART-07 V2 Group 4 (Shattered Realm F51-F75, 7 enemies)."""

from __future__ import annotations

import ast
import math
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import art07_v2_group4_shattered_enemies as grp  # noqa: E402


EXPECTED = {
    "seam_cutter": {
        "Torso": ("Torso", [0.0, 0.0, 3.92]), "Head": ("Head", [0.0, -0.06, 5.5]),
        "LeftArm": ("LeftArm", [-1.3, 0.0, 5.18]), "RightArm": ("RightArm", [1.3, 0.0, 5.18]),
        "LeftLeg": ("LeftLeg", [-0.48, 0.0, 2.04]), "RightLeg": ("RightLeg", [0.48, 0.0, 2.04]),
        "SlabShoulders": ("Torso", [0.0, 0.96, 5.1]), "SeamCleaver": ("LeftArm", [-1.3, 0.0, 5.18]),
        "Chest": ("Torso", [0.0, -0.58, 4.02]), "CleaverGlow": ("LeftArm", [-1.3, 0.0, 5.18]),
    },
    "plumbline_caster": {
        "Torso": ("Torso", [0.0, 0.0, 3.74]), "Head": ("Head", [0.0, -0.04, 5.3]),
        "LeftArm": ("LeftArm", [-1.04, 0.0, 4.99]), "RightArm": ("RightArm", [1.04, 0.0, 4.99]),
        "LeftLeg": ("LeftLeg", [-0.36, 0.0, 1.7]), "RightLeg": ("RightLeg", [0.36, 0.0, 1.7]),
        "PlumbFrame": ("Torso", [0.0, 0.92, 5.38]), "PlumbStaff": ("LeftArm", [-1.04, 0.0, 4.99]),
        "Chest": ("Torso", [0.0, -0.5, 3.84]), "LeftPlumbGlow": ("Torso", [-1.1, 0.92, 5.38]),
        "RightPlumbGlow": ("Torso", [1.1, 0.92, 5.38]), "StaffGlow": ("LeftArm", [-1.04, 0.0, 4.99]),
    },
    "shard_strider": {
        "Torso": ("Torso", [0.0, 0.0, 3.48]), "Head": ("Head", [0.0, -0.04, 4.9]),
        "LeftArm": ("LeftArm", [-1.0, 0.0, 4.71]), "RightArm": ("RightArm", [1.0, 0.0, 4.71]),
        "LeftLeg": ("LeftLeg", [-0.34, 0.0, 1.78]), "RightLeg": ("RightLeg", [0.34, 0.0, 1.78]),
        "StriderVanes": ("Torso", [0.0, 0.86, 4.02]),
        "LeftRiftBlade": ("LeftArm", [-1.0, 0.0, 4.71]), "RightRiftBlade": ("RightArm", [1.0, 0.0, 4.71]),
        "Chest": ("Torso", [0.0, -0.48, 3.6]),
        "LeftBladeGlow": ("LeftArm", [-1.0, 0.0, 4.71]), "RightBladeGlow": ("RightArm", [1.0, 0.0, 4.71]),
    },
    "keystone_guard": {
        "Torso": ("Torso", [0.0, 0.0, 4.22]), "Head": ("Head", [0.0, -0.06, 5.86]),
        "LeftArm": ("LeftArm", [-1.44, 0.0, 5.58]), "RightArm": ("RightArm", [1.44, 0.0, 5.58]),
        "LeftLeg": ("LeftLeg", [-0.56, 0.0, 2.24]), "RightLeg": ("RightLeg", [0.56, 0.0, 2.24]),
        "KeystoneShield": ("RightArm", [1.44, 0.0, 5.58]), "ChiselMace": ("LeftArm", [-1.44, 0.0, 5.58]),
        "Chest": ("Torso", [0.0, -0.66, 4.3]),
        "ShieldGlow": ("RightArm", [1.44, 0.0, 5.58]), "MaceGlow": ("LeftArm", [-1.44, 0.0, 5.58]),
    },
    "mortar_binder": {
        "Torso": ("Torso", [0.0, 0.0, 3.62]), "Head": ("Head", [0.0, -0.04, 5.19]),
        "LeftArm": ("LeftArm", [-0.98, 0.0, 4.86]), "RightArm": ("RightArm", [0.98, 0.0, 4.86]),
        "LeftLeg": ("LeftLeg", [-0.32, 0.0, 1.66]), "RightLeg": ("RightLeg", [0.32, 0.0, 1.66]),
        "MortarSlabs": ("Torso", [0.0, 0.89, 4.92]), "Chest": ("Torso", [0.0, -0.51, 3.7]),
        "LeftSlabGlow": ("Torso", [-1.06, 0.89, 5.42]), "RightSlabGlow": ("Torso", [1.06, 0.89, 5.42]),
    },
    "rift_tiller": {
        "Torso": ("Torso", [0.0, 0.0, 3.98]), "Head": ("Head", [0.0, -0.06, 5.57]),
        "LeftArm": ("LeftArm", [-1.42, 0.0, 5.3]), "RightArm": ("RightArm", [1.42, 0.0, 5.3]),
        "LeftLeg": ("LeftLeg", [-0.54, 0.0, 2.08]), "RightLeg": ("RightLeg", [0.54, 0.0, 2.08]),
        "TillerCairn": ("Torso", [0.0, 1.02, 5.02]), "RiftSpade": ("LeftArm", [-1.42, 0.0, 5.3]),
        "Chest": ("Torso", [0.0, -0.64, 4.08]), "SpadeGlow": ("LeftArm", [-1.42, 0.0, 5.3]),
    },
    "surveyor_archon": {
        "Torso": ("Torso", [0.0, 0.0, 4.92]), "Head": ("Head", [0.0, -0.06, 7.08]),
        "LeftArm": ("LeftArm", [-1.72, 0.0, 6.67]), "RightArm": ("RightArm", [1.72, 0.0, 6.67]),
        "LeftLeg": ("LeftLeg", [-0.68, 0.0, 2.64]), "RightLeg": ("RightLeg", [0.68, 0.0, 2.64]),
        "ArchonFins": ("Torso", [0.0, 1.11, 6.18]), "SurveyorRule": ("LeftArm", [-1.72, 0.0, 6.67]),
        "Chest": ("Torso", [0.0, -0.74, 5.08]),
        "LeftArchGlow": ("Torso", [-1.34, 1.11, 6.56]), "CenterArchGlow": ("Torso", [0.0, 1.11, 7.04]),
        "RightArchGlow": ("Torso", [1.34, 1.11, 6.56]), "RuleGlow": ("LeftArm", [-1.72, 0.0, 6.67]),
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
    src = (HERE / "art07_v2_group4_shattered_enemies.py").read_text(encoding="utf-8")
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
    print("PASS: validate_art07_v2_group4_shattered.py (7/7 Shattered Realm, 14/14 socketed arms+hands, <=3500 tris)")


if __name__ == "__main__":
    main()
