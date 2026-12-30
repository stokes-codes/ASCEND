"""ART-05E — Crimson Abyss (F26-F50) 4 Sculpted Progression Armor Sets.

Meets Item 4 of #8212891710 (4 distinct gothic-mirror / prism-glass armor sets, building on #137):
  1. prism_acolyte   (F26-30) — Faceted diamond cuirass, shard shoulder caps, lancet halo frame
  2. mirror_duelist  (F31-35) — Swept fencing cuirass, asymmetric mirror-buckler pauldron, glass mantle
  3. choir_cantor    (F36-40) — Rose-stole cuirass, pointed mantle pauldrons, circular rose-window halo
  4. glass_sovereign (F41-50) — Crown-collared prism plate, soaring crystal wings, split shard cape

Conventions preserved from #137 & #176:
  - 4 equip slots per set: Chest, Shoulders (separate Left/Right), Hands (separate Left/Right), Back.
  - Visual overlays only: CanCollide=false, CanQuery=false, CanTouch=false, Massless=true.
  - Mobile LOD hide threshold: 70 studs; untextured #FFFFFF Accent slots (emission=0.0).
  - Pure-Python outward-wound MeshBuilder sculptural IR; zero .luau, zero deprecated yellow/gold hexes.

Offline check:
    python3 assets/blender/gemini/validate_f26_50_armor.py
    python3 assets/blender/gemini/f26_50_armor_kit.py --print-manifest-json
"""

from __future__ import annotations

import argparse
from dataclasses import dataclass
import json
import math
from pathlib import Path
import struct
import sys
from typing import Any, Callable, Sequence
import zlib

try:
    import bmesh  # type: ignore[import-not-found]
    import bpy  # type: ignore[import-not-found]

    IN_BLENDER = True
except ImportError:
    bmesh = None  # type: ignore[assignment]
    bpy = None  # type: ignore[assignment]
    IN_BLENDER = False


Vec3 = tuple[float, float, float]
Tri = tuple[int, int, int]

MOBILE_LOD_HIDE_STUDS = 70
PIECE_TRI_CAP = 900
SET_TRI_CAP = 2600

SLOT_ATTACHMENTS: dict[str, dict[str, str]] = {
    "Cuirass": {"r15": "UpperTorso", "r6": "Torso"},
    "LeftPauldron": {"r15": "LeftUpperArm", "r6": "Left Arm"},
    "RightPauldron": {"r15": "RightUpperArm", "r6": "Right Arm"},
    "LeftGauntlet": {"r15": "LeftHand", "r6": "Left Arm"},
    "RightGauntlet": {"r15": "RightHand", "r6": "Right Arm"},
    "Back": {"r15": "UpperTorso", "r6": "Torso"},
}

SET_PALETTES: dict[str, dict[str, str]] = {
    "prism_acolyte": {"floors": "26-30", "primary": "#885D70", "trim": "#C2B0BC"},
    "mirror_duelist": {"floors": "31-35", "primary": "#7B5368", "trim": "#CEC0CE"},
    "choir_cantor": {"floors": "36-40", "primary": "#846078", "trim": "#CAB8CC"},
    "glass_sovereign": {"floors": "41-50", "primary": "#946478", "trim": "#DEC8D8"},
}


def _vadd(a: Vec3, b: Vec3) -> Vec3:
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def _vsub(a: Vec3, b: Vec3) -> Vec3:
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def _vmul(a: Vec3, s: float) -> Vec3:
    return (a[0] * s, a[1] * s, a[2] * s)


def _vdot(a: Vec3, b: Vec3) -> float:
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def _vcross(a: Vec3, b: Vec3) -> Vec3:
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _vlen(a: Vec3) -> float:
    return math.sqrt(_vdot(a, a))


def _vnorm(a: Vec3) -> Vec3:
    ln = _vlen(a)
    return (a[0] / ln, a[1] / ln, a[2] / ln) if ln > 1e-9 else (0.0, 0.0, 1.0)


def _rot_xyz(pt: Vec3, rx: float, ry: float, rz: float) -> Vec3:
    x, y, z = pt
    cx, sx = math.cos(rx), math.sin(rx)
    y, z = y * cx - z * sx, y * sx + z * cx
    cy, sy = math.cos(ry), math.sin(ry)
    x, z = x * cy + z * sy, -x * sy + z * cy
    cz, sz = math.cos(rz), math.sin(rz)
    x, y = x * cz - y * sz, x * sz + y * cz
    return (x, y, z)


def _signed_volume(verts: Sequence[Vec3], tris: Sequence[Tri]) -> float:
    return sum(_vdot(verts[a], _vcross(verts[b], verts[c])) for a, b, c in tris) / 6.0


def _centroid(pts: Sequence[Vec3]) -> Vec3:
    n = float(len(pts))
    return (sum(p[0] for p in pts) / n, sum(p[1] for p in pts) / n, sum(p[2] for p in pts) / n)


def _make_ring(center: Vec3, rx: float, ry: float, segs: int, rot: Vec3 = (0.0, 0.0, 0.0)) -> list[Vec3]:
    return [
        _vadd(center, _rot_xyz((rx * math.cos(2.0 * math.pi * i / segs), ry * math.sin(2.0 * math.pi * i / segs), 0.0), *rot))
        for i in range(segs)
    ]


class MeshBuilder:
    def __init__(self) -> None:
        self.verts: list[Vec3] = []
        self.tris: list[Tri] = []
        self.mat_ids: list[int] = []
        self.shell_ranges: list[tuple[int, int]] = []

    def add_shell(self, sv: list[Vec3], st: list[Tri], mat_idx: int) -> None:
        if _signed_volume(sv, st) < 0.0:
            st = [(a, c, b) for a, b, c in st]
        base = len(self.verts)
        ts = len(self.tris)
        self.verts.extend(sv)
        for a, b, c in st:
            self.tris.append((base + a, base + b, base + c))
            self.mat_ids.append(mat_idx)
        self.shell_ranges.append((ts, len(self.tris)))

    def loft(self, rings: Sequence[Sequence[Vec3]], mat_idx: int = 0) -> None:
        nr, ns = len(rings), len(rings[0])
        sv = [p for r in rings for p in r]
        st: list[Tri] = []
        for ri in range(nr - 1):
            a0, b0 = ri * ns, (ri + 1) * ns
            for si in range(ns):
                sn = (si + 1) % ns
                st.append((a0 + si, a0 + sn, b0 + sn))
                st.append((a0 + si, b0 + sn, b0 + si))
        c0 = len(sv)
        sv.append(_centroid(rings[0]))
        for si in range(ns):
            st.append((c0, (si + 1) % ns, si))
        c1 = len(sv)
        sv.append(_centroid(rings[-1]))
        b0 = (nr - 1) * ns
        for si in range(ns):
            st.append((c1, b0 + si, b0 + (si + 1) % ns))
        self.add_shell(sv, st, mat_idx)

    def box(self, center: Vec3, size: Vec3, rot: Vec3 = (0.0, 0.0, 0.0), taper: tuple[float, float] = (1.0, 1.0), mat_idx: int = 0) -> None:
        hx, hy, hz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
        tx, ty = taper
        bot = [_vadd(center, _rot_xyz(p, *rot)) for p in ((-hx, -hy, -hz), (hx, -hy, -hz), (hx, hy, -hz), (-hx, hy, -hz))]
        top = [_vadd(center, _rot_xyz(p, *rot)) for p in ((-hx * tx, -hy * ty, hz), (hx * tx, -hy * ty, hz), (hx * tx, hy * ty, hz), (-hx * tx, hy * ty, hz))]
        self.loft([bot, top], mat_idx=mat_idx)

    def cyl(self, center: Vec3, r0: float, r1: float, h: float, segs: int = 6, rot: Vec3 = (0.0, 0.0, 0.0), mat_idx: int = 0) -> None:
        b = _make_ring(_vadd(center, _rot_xyz((0.0, 0.0, -h * 0.5), *rot)), r0, r0, segs, rot)
        t = _make_ring(_vadd(center, _rot_xyz((0.0, 0.0, h * 0.5), *rot)), r1, r1, segs, rot)
        self.loft([b, t], mat_idx=mat_idx)

    def shard(self, center: Vec3, rx: float, ry: float, h: float, rot: Vec3 = (0.0, 0.0, 0.0), segs: int = 5, mat_idx: int = 1) -> None:
        r0 = _make_ring(_vadd(center, _rot_xyz((0.0, 0.0, -h * 0.5), *rot)), rx * 0.6, ry * 0.6, segs, rot)
        r1 = _make_ring(_vadd(center, _rot_xyz((0.0, 0.0, -h * 0.1), *rot)), rx, ry, segs, rot)
        r2 = _make_ring(_vadd(center, _rot_xyz((0.0, 0.0, h * 0.5), *rot)), rx * 0.08, ry * 0.08, segs, rot)
        self.loft([r0, r1, r2], mat_idx=mat_idx)

    def tube(self, pts: Sequence[Vec3], radii: Sequence[float], segs: int = 6, mat_idx: int = 0, closed: bool = False) -> None:
        n = len(pts)
        tangents = []
        for i in range(n):
            if closed:
                t = _vsub(pts[(i + 1) % n], pts[(i - 1) % n])
            elif i == 0:
                t = _vsub(pts[1], pts[0])
            elif i == n - 1:
                t = _vsub(pts[-1], pts[-2])
            else:
                t = _vsub(pts[i + 1], pts[i - 1])
            tangents.append(_vnorm(t))
        ref = (0.0, 0.0, 1.0) if abs(tangents[0][2]) < 0.9 else (1.0, 0.0, 0.0)
        u = _vnorm(_vcross(tangents[0], ref))
        rings: list[list[Vec3]] = []
        for i, ti in enumerate(tangents):
            if i > 0:
                proj = _vsub(u, _vmul(ti, _vdot(u, ti)))
                u = _vnorm(proj) if _vlen(proj) > 1e-6 else _vnorm(_vcross(ti, (1.0, 0.0, 0.0) if abs(ti[0]) < 0.9 else (0.0, 1.0, 0.0)))
            v = _vnorm(_vcross(ti, u))
            r = radii[i]
            rings.append([_vadd(pts[i], _vadd(_vmul(u, r * math.cos(2.0 * math.pi * s / segs)), _vmul(v, r * math.sin(2.0 * math.pi * s / segs)))) for s in range(segs)])
        if closed:
            sv = [p for r in rings for p in r]
            st: list[Tri] = []
            for ri in range(n):
                a0, b0 = ri * segs, ((ri + 1) % n) * segs
                for si in range(segs):
                    sn = (si + 1) % segs
                    st.append((a0 + si, a0 + sn, b0 + sn))
                    st.append((a0 + si, b0 + sn, b0 + si))
            self.add_shell(sv, st, mat_idx)
        else:
            self.loft(rings, mat_idx=mat_idx)

    def torus(self, center: Vec3, major_r: float, minor_r: float, major_segs: int = 12, minor_segs: int = 4, rot: Vec3 = (0.0, 0.0, 0.0), mat_idx: int = 1) -> None:
        pts = [_vadd(center, _rot_xyz((major_r * math.cos(2.0 * math.pi * i / major_segs), major_r * math.sin(2.0 * math.pi * i / major_segs), 0.0), *rot)) for i in range(major_segs)]
        self.tube(pts, [minor_r] * major_segs, segs=minor_segs, mat_idx=mat_idx, closed=True)

    def bounds(self) -> tuple[list[float], list[float]]:
        return (
            [round(min(v[i] for v in self.verts), 4) for i in range(3)],
            [round(max(v[i] for v in self.verts), 4) for i in range(3)],
        )


# --------------------------- 4 Distinct Crimson Abyss Armor Sets ---------------------------

def _acolyte_cuirass() -> MeshBuilder:
    m = MeshBuilder()
    m.loft([_make_ring((0.0, 0.0, -0.95), 0.90, 0.56, 6), _make_ring((0.0, 0.0, 0.15), 1.12, 0.68, 6), _make_ring((0.0, 0.0, 0.95), 1.00, 0.58, 6)], mat_idx=0)
    m.box((0.0, -0.68, 0.18), (0.62, 0.16, 0.62), rot=(0.0, math.pi * 0.25, 0.0), mat_idx=1)
    return m


def _acolyte_pauldron(side: float) -> MeshBuilder:
    m = MeshBuilder()
    m.shard((side * 0.22, 0.0, 0.28), 0.48, 0.54, 0.92, rot=(0.0, side * 0.42, 0.0), mat_idx=0)
    m.shard((side * 0.44, 0.0, 0.48), 0.22, 0.26, 0.68, rot=(0.0, side * 0.62, 0.0), mat_idx=1)
    return m


def _acolyte_gauntlet(side: float) -> MeshBuilder:
    m = MeshBuilder()
    m.cyl((0.0, 0.0, 0.0), 0.54, 0.58, 0.72, segs=6, mat_idx=0)
    m.shard((side * 0.44, -0.18, 0.12), 0.14, 0.22, 0.56, rot=(0.0, side * 0.35, 0.0), mat_idx=1)
    return m


def _acolyte_back() -> MeshBuilder:
    m = MeshBuilder()
    m.tube([(-0.58, 0.78, -0.35), (-0.64, 0.86, 0.82), (0.0, 0.92, 1.56), (0.64, 0.86, 0.82), (0.58, 0.78, -0.35)], [0.09] * 5, segs=5, mat_idx=1)
    m.shard((0.0, 0.92, 1.05), 0.26, 0.14, 1.25, mat_idx=0)
    return m


def _duelist_cuirass() -> MeshBuilder:
    m = MeshBuilder()
    m.loft([_make_ring((0.0, 0.0, -0.92), 0.82, 0.50, 8), _make_ring((0.0, 0.0, 0.20), 1.08, 0.64, 8), _make_ring((0.0, 0.0, 0.96), 1.02, 0.56, 8)], mat_idx=0)
    m.box((0.0, -0.66, 0.12), (1.38, 0.14, 0.22), rot=(0.0, 0.48, 0.0), mat_idx=1)
    return m


def _duelist_pauldron(side: float) -> MeshBuilder:
    m = MeshBuilder()
    if side < 0:
        # Mirror-buckler swept guard on Blender Left (game Right)
        m.cyl((side * 0.38, 0.0, 0.22), 0.76, 0.72, 0.18, segs=6, rot=(0.0, math.pi * 0.42, 0.0), mat_idx=1)
        m.shard((side * 0.42, 0.0, 0.62), 0.22, 0.38, 0.92, rot=(0.0, -0.32, 0.0), mat_idx=0)
    else:
        m.box((side * 0.18, 0.0, 0.22), (0.72, 0.96, 0.32), rot=(0.0, 0.24, 0.0), taper=(0.72, 0.78), mat_idx=0)
    return m


def _duelist_gauntlet(side: float) -> MeshBuilder:
    m = MeshBuilder()
    m.cyl((0.0, 0.0, 0.0), 0.48, 0.58, 0.82, segs=6, mat_idx=0)
    m.torus((0.0, 0.0, 0.36), 0.56, 0.045, major_segs=6, minor_segs=4, mat_idx=1)
    return m


def _duelist_back() -> MeshBuilder:
    m = MeshBuilder()
    for sx in (-0.38, 0.0, 0.38):
        m.shard((sx * 1.4, 0.82, -0.15 + abs(sx) * 0.4), 0.32, 0.10, 2.0 - abs(sx) * 0.6, rot=(0.12, sx * 0.55, 0.0), mat_idx=0)
    return m


def _choir_cuirass() -> MeshBuilder:
    m = MeshBuilder()
    m.loft([_make_ring((0.0, 0.0, -1.04), 1.06, 0.62, 10), _make_ring((0.0, 0.0, -0.05), 0.96, 0.56, 10), _make_ring((0.0, 0.0, 0.95), 1.00, 0.58, 10)], mat_idx=0)
    m.torus((0.0, -0.64, 0.26), 0.38, 0.06, major_segs=10, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    return m


def _choir_pauldron(side: float) -> MeshBuilder:
    m = MeshBuilder()
    m.box((side * 0.22, 0.0, 0.18), (0.98, 1.18, 0.28), rot=(0.0, side * 0.32, 0.0), taper=(0.56, 0.72), mat_idx=0)
    m.shard((side * 0.34, 0.0, 0.54), 0.18, 0.28, 0.72, rot=(0.0, side * 0.44, 0.0), mat_idx=1)
    return m


def _choir_gauntlet(side: float) -> MeshBuilder:
    m = MeshBuilder()
    m.cyl((0.0, 0.0, 0.0), 0.60, 0.48, 0.76, segs=8, mat_idx=0)
    m.torus((0.0, 0.0, -0.22), 0.58, 0.05, major_segs=8, minor_segs=4, mat_idx=1)
    return m


def _choir_back() -> MeshBuilder:
    m = MeshBuilder()
    # Sculpted gothic rose-window halo hovering behind upper torso
    m.torus((0.0, 0.92, 0.85), 1.15, 0.09, major_segs=14, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    for i in range(4):
        m.box((0.0, 0.92, 0.85), (2.2, 0.08, 0.08), rot=(0.0, math.pi * i / 4.0, 0.0), mat_idx=1)
    return m


def _sovereign_cuirass() -> MeshBuilder:
    m = MeshBuilder()
    m.loft([_make_ring((0.0, 0.0, -0.96), 0.88, 0.52, 8), _make_ring((0.0, 0.0, 0.24), 1.24, 0.74, 8), _make_ring((0.0, 0.0, 0.98), 1.16, 0.64, 8)], mat_idx=0)
    m.torus((0.0, -0.02, 0.98), 0.98, 0.08, major_segs=10, minor_segs=4, mat_idx=1)
    m.shard((0.0, -0.74, 0.34), 0.28, 0.14, 1.15, mat_idx=1)
    return m


def _sovereign_pauldron(side: float) -> MeshBuilder:
    m = MeshBuilder()
    m.shard((side * 0.34, 0.0, 0.42), 0.52, 0.68, 1.18, rot=(0.0, side * 0.52, 0.0), mat_idx=0)
    m.shard((side * 0.68, 0.14, 0.86), 0.28, 0.18, 1.42, rot=(0.14, side * 0.62, 0.0), mat_idx=1)
    return m


def _sovereign_gauntlet(side: float) -> MeshBuilder:
    m = MeshBuilder()
    m.cyl((0.0, 0.0, 0.0), 0.54, 0.64, 0.82, segs=6, mat_idx=0)
    m.shard((side * 0.48, -0.18, 0.18), 0.14, 0.22, 0.74, rot=(0.0, side * 0.28, 0.0), mat_idx=1)
    return m


def _sovereign_back() -> MeshBuilder:
    m = MeshBuilder()
    for sx in (-1.0, 1.0):
        m.shard((sx * 0.96, 0.92, 0.64), 0.34, 0.14, 2.35, rot=(0.16, sx * 0.48, 0.0), mat_idx=0)
        m.shard((sx * 0.72, 0.88, -0.45), 0.28, 0.12, 1.85, rot=(0.12, sx * 0.82, 0.0), mat_idx=1)
    return m


def _accent_diamond(y: float = -0.70, z: float = 0.24) -> MeshBuilder:
    m = MeshBuilder()
    m.shard((0.0, y, z), 0.18, 0.08, 0.52, mat_idx=0)
    return m


@dataclass(frozen=True)
class ArmorSetSpec:
    set_id: str
    pieces: tuple[tuple[str, Callable[[], MeshBuilder]], ...]
    accent_builder: Callable[[], MeshBuilder]


ARMOR_SETS: tuple[ArmorSetSpec, ...] = (
    ArmorSetSpec("prism_acolyte", (("Cuirass", _acolyte_cuirass), ("LeftPauldron", lambda: _acolyte_pauldron(-1.0)), ("RightPauldron", lambda: _acolyte_pauldron(1.0)), ("LeftGauntlet", lambda: _acolyte_gauntlet(-1.0)), ("RightGauntlet", lambda: _acolyte_gauntlet(1.0)), ("Back", _acolyte_back)), lambda: _accent_diamond(-0.78, 0.18)),
    ArmorSetSpec("mirror_duelist", (("Cuirass", _duelist_cuirass), ("LeftPauldron", lambda: _duelist_pauldron(-1.0)), ("RightPauldron", lambda: _duelist_pauldron(1.0)), ("LeftGauntlet", lambda: _duelist_gauntlet(-1.0)), ("RightGauntlet", lambda: _duelist_gauntlet(1.0)), ("Back", _duelist_back)), lambda: _accent_diamond(-0.70, 0.36)),
    ArmorSetSpec("choir_cantor", (("Cuirass", _choir_cuirass), ("LeftPauldron", lambda: _choir_pauldron(-1.0)), ("RightPauldron", lambda: _choir_pauldron(1.0)), ("LeftGauntlet", lambda: _choir_gauntlet(-1.0)), ("RightGauntlet", lambda: _choir_gauntlet(1.0)), ("Back", _choir_back)), lambda: _accent_diamond(-0.68, 0.26)),
    ArmorSetSpec("glass_sovereign", (("Cuirass", _sovereign_cuirass), ("LeftPauldron", lambda: _sovereign_pauldron(-1.0)), ("RightPauldron", lambda: _sovereign_pauldron(1.0)), ("LeftGauntlet", lambda: _sovereign_gauntlet(-1.0)), ("RightGauntlet", lambda: _sovereign_gauntlet(1.0)), ("Back", _sovereign_back)), lambda: _accent_diamond(-0.82, 0.34)),
)


def _hex_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def _hash2(x: int, y: int, seed: int) -> float:
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def _fbm(u: float, v: float, freq: int, seed: int) -> float:
    total = norm = 0.0
    amp = 0.5
    for i in range(3):
        f = freq * (2 ** i)
        x, y = u * f, v * f
        x0, y0 = int(math.floor(x)) % f, int(math.floor(y)) % f
        x1, y1 = (x0 + 1) % f, (y0 + 1) % f
        tx, ty = x - math.floor(x), y - math.floor(y)
        sx, sy = tx * tx * (3.0 - 2.0 * tx), ty * ty * (3.0 - 2.0 * ty)
        c00, c10 = _hash2(x0, y0, seed + i * 31), _hash2(x1, y0, seed + i * 31)
        c01, c11 = _hash2(x0, y1, seed + i * 31), _hash2(x1, y1, seed + i * 31)
        total += ((c00 * (1.0 - sx) + c10 * sx) * (1.0 - sy) + (c01 * (1.0 - sx) + c11 * sx) * sy) * amp
        norm += amp
        amp *= 0.5
    return total / norm


def _clamp_u8(val: float) -> int:
    return max(0, min(255, int(round(val))))


def _encode_png_rgb(w: int, h: int, rows: Sequence[bytes]) -> bytes:
    def chunk(ct: bytes, d: bytes) -> bytes:
        return struct.pack(">I", len(d)) + ct + d + struct.pack(">I", zlib.crc32(ct + d) & 0xFFFFFFFF)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(b"".join(b"\x00" + r for r in rows), 6)) + chunk(b"IEND", b"")


def generate_texture_pngs(size: int = 256, seed: int = 2026) -> dict[str, bytes]:
    c_body = _hex_rgb("#8C5D72")
    c_trim = _hex_rgb("#CEBCC8")
    rba, rta, rr = [], [], []
    for y in range(size):
        v = y / size
        ba, ta, rg = bytearray(), bytearray(), bytearray()
        for x in range(size):
            u = x / size
            n = _fbm(u, v, 8, seed + 131)
            vein = 1.0 if abs(math.sin((u * 3.0 + v * 2.0 + n * 1.4) * math.pi)) < 0.08 else 0.0
            sh = 0.72 + 0.56 * n + 0.22 * vein
            ba.extend((_clamp_u8(c_body[0] * sh + 8), _clamp_u8(c_body[1] * sh + 6), _clamp_u8(c_body[2] * sh + 10)))
            ts = 0.74 + 0.52 * n - 0.14 * vein
            ta.extend((_clamp_u8(c_trim[0] * ts), _clamp_u8(c_trim[1] * ts), _clamp_u8(c_trim[2] * ts)))
            rv = _clamp_u8(74 + 92 * (1.0 - n) - 22 * vein)
            rg.extend((rv, rv, rv))
        rba.append(bytes(ba))
        rta.append(bytes(ta))
        rr.append(bytes(rg))
    return {
        "f26_50_armor_body_albedo.png": _encode_png_rgb(size, size, rba),
        "f26_50_armor_trim_albedo.png": _encode_png_rgb(size, size, rta),
        "f26_50_armor_roughness.png": _encode_png_rgb(size, size, rr),
    }


def manifest_summary() -> dict[str, Any]:
    sets_out = []
    total_tris = 0
    for aset in ARMOR_SETS:
        pieces_out = []
        set_tris = 0
        for slot, fn in aset.pieces:
            mb = fn()
            mn, mx = mb.bounds()
            t = len(mb.tris)
            set_tris += t
            pieces_out.append({"name": f"{aset.set_id}_{slot}", "slot": slot, "attach": SLOT_ATTACHMENTS[slot], "builtTriangles": t, "bboxMinBlender": mn, "bboxMaxBlender": mx, "overlayFlags": {"CanCollide": False, "CanQuery": False, "CanTouch": False, "Massless": True}})
        acc_tris = len(aset.accent_builder().tris)
        set_tris += acc_tris
        total_tris += set_tris
        sets_out.append({"setId": aset.set_id, "floors": SET_PALETTES[aset.set_id]["floors"], "palette": SET_PALETTES[aset.set_id], "totalBuiltTriangles": set_tris, "accentSlot": f"{aset.set_id}_Accent", "accentTriangles": acc_tris, "pieces": pieces_out})
    return {"kitId": "f26_50_armor_sets_v1", "status": "SCULPTED_KIT_UNTESTED_IN_BLENDER", "setCount": len(ARMOR_SETS), "pieceCount": sum(len(s.pieces) for s in ARMOR_SETS), "totalBuiltTriangles": total_tris, "mobileLodHideStuds": MOBILE_LOD_HIDE_STUDS, "sets": sets_out}


def _make_textured_mat(name: str, ap: Path, rp: Path, metallic: float) -> Any:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = metallic
    ia = bpy.data.images.load(str(ap), check_existing=True)
    ia.colorspace_settings.name = "sRGB"
    ia.pack()
    ta = nt.nodes.new("ShaderNodeTexImage")
    ta.image = ia
    nt.links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])
    ir = bpy.data.images.load(str(rp), check_existing=True)
    ir.colorspace_settings.name = "Non-Color"
    ir.pack()
    tr = nt.nodes.new("ShaderNodeTexImage")
    tr.image = ir
    nt.links.new(tr.outputs["Color"], bsdf.inputs["Roughness"])
    return mat


def _emit_obj(name: str, mb: MeshBuilder, mats: Sequence[Any], col: Any) -> Any:
    bm = bmesh.new()
    bv = [bm.verts.new(v) for v in mb.verts]
    bm.verts.ensure_lookup_table()
    for (a, b, c), mi in zip(mb.tris, mb.mat_ids):
        try:
            f = bm.faces.new((bv[a], bv[b], bv[c]))
            f.material_index = mi
        except ValueError:
            pass
    bm.normal_update()
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in f.loops:
            co = loop.vert.co
            loop[uv].uv = (co.x * 0.5, co.y * 0.5) if (az >= ax and az >= ay) else ((co.y * 0.5, co.z * 0.5) if ax >= ay else (co.x * 0.5, co.z * 0.5))
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for m in mats:
        mesh.materials.append(m)
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)
    return obj


def _generate_all(out_dir: Path, seed: int) -> None:
    if not IN_BLENDER:
        raise RuntimeError("Blender (bpy) required; use --print-manifest-json offline.")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    td = out_dir / "textures"
    ed = out_dir / "exports"
    td.mkdir(parents=True, exist_ok=True)
    ed.mkdir(parents=True, exist_ok=True)
    pngs = generate_texture_pngs(256, seed)
    for fn, d in pngs.items():
        (td / fn).write_bytes(d)
    m_body = _make_textured_mat("f26_50_armor_body", td / "f26_50_armor_body_albedo.png", td / "f26_50_armor_roughness.png", 0.36)
    m_trim = _make_textured_mat("f26_50_armor_trim", td / "f26_50_armor_trim_albedo.png", td / "f26_50_armor_roughness.png", 0.68)
    m_acc = bpy.data.materials.new("f26_50_armor_accent")
    m_acc.use_nodes = True
    bsdf = m_acc.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.32
    col = bpy.data.collections.new("f26_50_armor_sets")
    bpy.context.scene.collection.children.link(col)
    for aset in ARMOR_SETS:
        objs = [_emit_obj(f"{aset.set_id}_{slot}", fn(), (m_body, m_trim), col) for slot, fn in aset.pieces]
        objs.append(_emit_obj(f"{aset.set_id}_Accent", aset.accent_builder(), (m_acc,), col))
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.export_scene.gltf(filepath=str(ed / f"{aset.set_id}.glb"), export_format="GLB", use_selection=True, export_yup=True, export_apply=True, export_materials="EXPORT")
    bpy.ops.wm.save_as_mainfile(filepath=str(ed / "f26_50_armor_sets.blend"))
    (out_dir / "PROPOSED_IMPORT_MANIFEST.json").write_text(json.dumps(manifest_summary(), indent=2) + "\n", encoding="utf-8")


def main() -> None:
    argv = sys.argv[1:]
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    p = argparse.ArgumentParser()
    p.add_argument("--out-dir", default="/tmp/ascend-test/f26_50_armor")
    p.add_argument("--seed", type=int, default=2026)
    p.add_argument("--print-manifest-json", action="store_true")
    args = p.parse_args(argv)
    if args.print_manifest_json:
        print(json.dumps(manifest_summary(), indent=2))
        return
    _generate_all(Path(args.out_dir), args.seed)


if __name__ == "__main__":
    main()
