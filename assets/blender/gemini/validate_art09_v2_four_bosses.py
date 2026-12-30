"""Strict pure-Python validator for ART-09 V2 Four Monumental Boss Rigs."""

from __future__ import annotations

import ast
import math
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import art09_v2_four_bosses as bs  # noqa: E402


EXPECTED = {
    "cinderlock": (False, {
        "Torso": ("Torso", [0.0, 0.0, 5.8]), "Head": ("Head", [0.0, -0.35, 9.45]),
        "LeftArm": ("LeftArm", [-2.45, 0.0, 7.8]), "RightArm": ("RightArm", [2.45, 0.0, 7.8]),
        "LeftLeg": ("LeftLeg", [-1.15, 0.0, 3.2]), "RightLeg": ("RightLeg", [1.15, 0.0, 3.2]),
        "FurnaceCore": ("Torso", [0.0, -1.42, 6.2]), "ChainShackles": ("Torso", [0.0, 0.0, 5.8]),
        "ForgeHammer": ("LeftArm", [-2.45, 0.0, 7.8]), "WeaponGlow": ("LeftArm", [-2.45, 0.0, 7.8]),
    }),
    "glasscrown": (False, {
        "Torso": ("Torso", [0.0, 0.0, 6.2]), "Head": ("Head", [0.0, -0.15, 9.65]),
        "LeftArm": ("LeftArm", [-2.3, 0.0, 8.2]), "RightArm": ("RightArm", [2.3, 0.0, 8.2]),
        "LeftLeg": ("LeftLeg", [-0.95, 0.0, 3.6]), "RightLeg": ("RightLeg", [0.95, 0.0, 3.6]),
        "CrownHalo": ("Head", [0.0, 0.45, 10.9]), "GlassMantle": ("Torso", [0.0, 1.32, 7.6]),
        "PrismHalberd": ("LeftArm", [-2.3, 0.0, 8.2]), "PrismCore": ("Torso", [0.0, -1.18, 6.75]),
        "CrownShardGlow": ("Head", [0.0, -0.82, 11.15]), "WeaponGlow": ("LeftArm", [-2.3, 0.0, 8.2]),
    }),
    "riftmason": (False, {
        "Torso": ("Torso", [0.0, 0.0, 6.9]), "Head": ("Head", [0.0, -0.25, 10.45]),
        "LeftArm": ("LeftArm", [-2.65, 0.0, 8.7]), "RightArm": ("RightArm", [2.65, 0.0, 8.7]),
        "LeftLeg": ("LeftLeg", [-1.15, 0.0, 3.8]), "RightLeg": ("RightLeg", [1.15, 0.0, 3.8]),
        "FloatingKeystones": ("Torso", [0.0, 1.85, 9.8]), "RiftTrowelMaul": ("LeftArm", [-2.65, 0.0, 8.7]),
        "RiftCore": ("Torso", [0.0, -1.25, 7.1]), "PlumbGlow": ("Head", [0.0, -1.02, 11.45]),
        "WeaponGlow": ("LeftArm", [-2.65, 0.0, 8.7]),
    }),
    "uncrowned": (True, {
        "Torso": ("Torso", [0.0, 0.0, 7.2]), "Head": ("Head", [0.0, -0.2, 10.95]),
        "LeftArm": ("LeftArm", [-2.6, 0.0, 9.2]), "RightArm": ("RightArm", [2.6, 0.0, 9.2]),
        "LeftLeg": ("LeftLeg", [-1.1, 0.0, 4.0]), "RightLeg": ("RightLeg", [1.1, 0.0, 4.0]),
        "ShatteredMantle": ("Torso", [0.0, 1.46, 8.6]), "BrokenHaloArc": ("Head", [0.0, 0.55, 12.2]),
        "SovereignGreatsword": ("LeftArm", [-2.6, 0.0, 9.2]), "HeartCore": ("Torso", [0.0, -1.32, 7.6]),
        "VeilCrestGlow": ("Head", [0.0, -0.92, 12.15]), "WeaponGlow": ("LeftArm", [-2.6, 0.0, 9.2]),
    }),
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
    src = (HERE / "art09_v2_four_bosses.py").read_text(encoding="utf-8")
    tree = ast.parse(src); defs = {n.name for n in ast.walk(tree) if isinstance(n, ast.FunctionDef)}
    for node in ast.walk(tree):
        if isinstance(node, ast.Attribute) and node.attr in ("use_auto_smooth", "recalc_face_normals"):
            fail(f"forbidden attr {node.attr}")
        if isinstance(node, ast.Call) and isinstance(node.func, ast.Name) and node.func.id.startswith("_") and not node.func.id.startswith("__") and node.func.id not in defs:
            fail(f"undefined helper {node.func.id}")
    for bad in ("#EBC86E", "#F5C542"):
        if bad.lower() in src.lower():
            fail(f"deprecated hex {bad}")
    for bid in bs.DEFAULT_BOSSES:
        s = bs.blockout_summary(bid)
        exp_rev, exp_parts = EXPECTED[bid]
        if s["containsFalseSummitReveal"] is not exp_rev:
            fail(f"{bid}: reveal mismatch")
        if s["feetMinZ"] != 0.0 or s["facingBlender"] != "-Y" or not (1200 <= s["builtTriangles"] <= 6000):
            fail(f"{bid}: bad tris={s['builtTriangles']} feetMinZ={s['feetMinZ']}")
        if set(s["parts"].keys()) != set(exp_parts.keys()):
            fail(f"{bid}: part mismatch")
        for pname, (ep, epiv) in exp_parts.items():
            p = s["parts"][pname]
            if p["parentLimb"] != ep or any(abs(p["pivotBlender"][i] - epiv[i]) > 1e-4 for i in range(3)):
                fail(f"{bid}.{pname}: contract mismatch")
        meshes = bs.build_boss_meshes(bid)
        for arm in ("LeftArm", "RightArm"):
            amn, amx = meshes[arm].bounds()
            tn = [v for v in meshes["Torso"].verts if abs(v[2] - (amx[2] - 0.6)) < 1.2]
            if not tn:
                fail(f"{bid}.{arm}: no torso near shoulder")
            gap = (min(v[0] for v in tn) - amx[0]) if arm == "LeftArm" else (amn[0] - max(v[0] for v in tn))
            if gap > -0.25:
                fail(f"{bid}.{arm}: shoulder gap={gap:+.2f}")
        for pname, mb in meshes.items():
            for ts, te in mb.shell_ranges:
                sub = mb.tris[ts:te]
                if bs._signed_volume(mb.verts, sub) <= 0.0:
                    fail(f"{bid}.{pname}: inside-out")
                for a, b, c in sub:
                    if 0.5 * bs._vlen(bs._vcross(bs._vsub(mb.verts[b], mb.verts[a]), bs._vsub(mb.verts[c], mb.verts[a]))) <= 1e-7:
                        fail(f"{bid}.{pname}: degen tri")
        pngs = bs.generate_texture_pngs(bid, 256, 2026); lumas = []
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
        print(f"OK {bid}: F{s['floor']}, parts={len(s['parts'])}, {s['widthStuds']}W x {s['depthStuds']}D x {s['heightStuds']}H, TRIS={s['builtTriangles']}/6000, reveal={s['containsFalseSummitReveal']}, luma={','.join(lumas)}, degens=0, insideOut=0")
    print("PASS: validate_art09_v2_four_bosses.py (4/4 monumental V2 boss rigs, exact #153/#155/#157/#159 contracts)")


if __name__ == "__main__":
    main()
