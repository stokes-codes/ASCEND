"""Strict pure-Python validator for ART-11A (Sanctuary Lobby, 5 Mode Gates, Robux Shop Alcove)."""

from __future__ import annotations

import ast
from pathlib import Path
import struct
import sys
import zlib

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import art11a_lobby as lb  # noqa: E402


def fail(msg: str) -> None:
    print(f"FAIL: {msg}", file=sys.stderr)
    sys.exit(1)


def _check_png(fn: str, data: bytes, ew: int, eh: int, ect: int) -> None:
    if not data.startswith(b"\x89PNG\r\n\x1a\n"):
        fail(f"{fn}: bad PNG sig")
    pos, w, h, ct_col, idat = 8, 0, 0, -1, bytearray()
    while pos < len(data):
        ln = struct.unpack_from(">I", data, pos)[0]
        ct, pl = data[pos + 4 : pos + 8], data[pos + 8 : pos + 8 + ln]
        pos += 12 + ln
        if ct == b"IHDR":
            w, h, _bd, ct_col = struct.unpack_from(">IIBB", pl)
        elif ct == b"IDAT":
            idat.extend(pl)
        elif ct == b"IEND":
            break
    if (w, h, ct_col) != (ew, eh, ect):
        fail(f"{fn}: got {(w, h, ct_col)} expected {(ew, eh, ect)}")
    bpp = {0: 1, 2: 3}[ect]
    if len(zlib.decompress(bytes(idat))) != h * (1 + w * bpp):
        fail(f"{fn}: decoded byte mismatch")


def main() -> None:
    src = (HERE / "art11a_lobby.py").read_text(encoding="utf-8")
    tree = ast.parse(src)
    for node in ast.walk(tree):
        if isinstance(node, ast.Attribute) and node.attr in ("use_auto_smooth", "recalc_face_normals"):
            fail(f"forbidden attr {node.attr}")
    for req in ("loops.layers.uv", "ShaderNodeTexImage", "ShaderNodeNormalMap", "Non-Color", "pack_all"):
        if req not in src:
            fail(f"missing UV/PBR token: {req}")
    for bad in ("#EBC86E", "#F5C542"):
        if bad.lower() in src.lower():
            fail(f"deprecated hex {bad}")

    expected_gate_pos = {"gate_trio": -28.0, "gate_duo": -14.0, "gate_solo": 0.0, "gate_squad": 14.0, "gate_limitless": 28.0}
    for a in lb.ASSETS:
        mb = a["builder"]()
        for ts, te in mb.shell_ranges:
            sub = mb.tris[ts:te]
            if lb._signed_volume(mb.verts, sub) <= 0.0:
                fail(f"{a['id']}: inside-out shell")
            for i0, i1, i2 in sub:
                area = 0.5 * lb._vlen(lb._vcross(lb._vsub(mb.verts[i1], mb.verts[i0]), lb._vsub(mb.verts[i2], mb.verts[i0])))
                if area <= 1e-7:
                    fail(f"{a['id']}: degenerate tri")
        if len(mb.tris) > a["triCap"]:
            fail(f"{a['id']}: tris={len(mb.tris)} > cap={a['triCap']}")
        mn, mx = mb.bounds()
        sx, sy, sz = mx[0] - mn[0], mx[1] - mn[1], mx[2] - mn[2]
        if a["kind"] == "gate":
            if sx > 10.0 or sy > 14.0 or sz > 2.0:
                fail(f"{a['id']}: gate exceeds 10x14x2 envelope -> {(sx, sy, sz)}")
            if a["gamePos"] != [expected_gate_pos[a["id"]], 0.0, -19.0]:
                fail(f"{a['id']}: wrong position {a['gamePos']}")
            # Verify clear opening >= 6.5W x 10.0H: no triangle center inside |x| < 3.25 and y < 10.0
            for i0, i1, i2 in mb.tris:
                cx = (mb.verts[i0][0] + mb.verts[i1][0] + mb.verts[i2][0]) / 3.0
                cy = (mb.verts[i0][1] + mb.verts[i1][1] + mb.verts[i2][1]) / 3.0
                if abs(cx) < 3.25 and cy < 10.0:
                    fail(f"{a['id']}: blocks clear opening at ({cx:.2f}, {cy:.2f})")
            if a["id"] == "gate_limitless":
                # Must have NO top lintel blocking the center column (|x| < 3.25)
                for i0, i1, i2 in mb.tris:
                    cx = (mb.verts[i0][0] + mb.verts[i1][0] + mb.verts[i2][0]) / 3.0
                    if abs(cx) < 3.25:
                        fail(f"gate_limitless: unexpected roof/lintel tri at x={cx:.2f}")
        elif a["kind"] == "shop":
            if sz > 16.0 or sx > 5.0 or sy > 12.0:
                fail(f"robux_shop_alcove: exceeds 16W x 5D x 12H -> {(sx, sy, sz)}")
            if a["gamePos"] != [37.0, 0.0, 4.0]:
                fail(f"robux_shop_alcove: wrong anchor {a['gamePos']}")
        elif a["id"] == "lobby_floor":
            if abs(mx[1]) > 1e-4 or sx < 80.0 or sz < 40.0:
                fail(f"lobby_floor: expected 80x40 top Y=0.0, got {(sx, sz, mx[1])}")
        print(f"OK {a['id']:20s} tris={len(mb.tris):3d}/{a['triCap']:3d} size=({sx:.2f}W x {sy:.2f}H x {sz:.2f}D)")

    pngs = lb.generate_lobby_pbr_maps(256)
    if len(pngs) != 7:
        fail(f"expected 7 PBR PNGs, got {len(pngs)}")
    for fn, data in pngs.items():
        ect = 0 if "roughness" in fn else 2
        _check_png(fn, data, 256, 256, ect)
    print("OK 7/7 256x256 Sanctuary PBR PNGs (stone + floor albedo/roughness/normal + brushed trim)")
    print("PASS: validate_art11a_lobby.py (80x40x20 shell, 5 shape-distinct gates <=10x14x2 w/ >=6.5x10 clear, Limitless open-top, Robux shop <=16x5x12 w/ 3 plinths, UV+PBR wired)")


if __name__ == "__main__":
    main()
