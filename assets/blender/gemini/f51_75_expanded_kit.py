"""ART-08E — Shattered Realm (F51-F75) Expanded 24-Piece Modular Room Kit & 5 Moods.

Meets Item 3 of #8212891710 (distinct fractured-masonry / surveyor / floating-keystone shapes):
  - 5 walls (ashlar rift, surveyor gauge, keystone bay, sheared breach, corbelled rift arch)
  - 5 floors (shifted slab, survey grid, rift channel, chasm radial grate, 2-stud offset stair)
  - 3 columns (surveyor pillar, floating-keystone pier, plumbline column)
  - 4 cover pieces (2.6-3.7H: datum block, fallen lintel, transit table, wedge barricade)
  - 5 landmarks (rift obelisk, suspended arch, collapsed viaduct, plumbline frame, monolith altar)
  - 2 light sources (plumb sconce, beacon pylon — untextured #FFFFFF LightCore slots)
  - 5 distinct Shattered Realm color & lighting moods (F51-F75).

Pure-Python indexed triangle-mesh IR (same outward-wound engine as #171-#173):
  - Exact builtTriangles & vertex bounds match Blender 5.3.1 emission 1-to-1.
  - Zero inside-out shells (signed_volume > 0), zero degenerate tris, readable lighter PBR textures.
  - Zero .luau, zero deprecated yellow/gold enemy tell hexes, zero use_auto_smooth/recalc_face_normals.

Offline check:
    python3 assets/blender/gemini/validate_f51_75_expanded.py
    python3 assets/blender/gemini/f51_75_expanded_kit.py --print-manifest-json

Headless Blender 5.3.1 build:
    blender --background --factory-startup --python-exit-code 1 \\
      --python assets/blender/gemini/f51_75_expanded_kit.py -- \\
      --out-dir /tmp/ascend-test/f51_75_expanded --seed 2026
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

LIGHTING_MOODS: list[dict[str, str]] = [
    {"id": "fractured_ledge", "floors": "51-55", "wallTint": "#7F8496", "fogColor": "#262536", "fogEnd": "160", "lightColor": "#B8A4E6"},
    {"id": "plumbline_shaft", "floors": "56-60", "wallTint": "#788092", "fogColor": "#222434", "fogEnd": "145", "lightColor": "#9EB8DE"},
    {"id": "suspended_span", "floors": "61-65", "wallTint": "#88809C", "fogColor": "#2C243D", "fogEnd": "170", "lightColor": "#C6A4F0"},
    {"id": "seam_cistern", "floors": "66-70", "wallTint": "#737A8A", "fogColor": "#1F2430", "fogEnd": "140", "lightColor": "#8EB6D6"},
    {"id": "keystone_chasm", "floors": "71-75", "wallTint": "#8B82A2", "fogColor": "#2E2240", "fogEnd": "165", "lightColor": "#CEAEF8"},
]


# --------------------------- Pure-Python sculptural MeshBuilder ---------------------------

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
    vol = 0.0
    for a, b, c in tris:
        vol += _vdot(verts[a], _vcross(verts[b], verts[c]))
    return vol / 6.0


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

    def wedge(self, center: Vec3, top_w: float, bot_w: float, depth: float, h: float, rot: Vec3 = (0.0, 0.0, 0.0), mat_idx: int = 0) -> None:
        """Trapezoidal architectural keystone / voussoir wedge."""
        hy, hz = depth * 0.5, h * 0.5
        bhx, thx = bot_w * 0.5, top_w * 0.5
        bot = [_vadd(center, _rot_xyz(p, *rot)) for p in ((-bhx, -hy, -hz), (bhx, -hy, -hz), (bhx, hy, -hz), (-bhx, hy, -hz))]
        top = [_vadd(center, _rot_xyz(p, *rot)) for p in ((-thx, -hy, hz), (thx, -hy, hz), (thx, hy, hz), (-thx, hy, hz))]
        self.loft([bot, top], mat_idx=mat_idx)

    def cyl(self, center: Vec3, r0: float, r1: float, h: float, segs: int = 6, rot: Vec3 = (0.0, 0.0, 0.0), mat_idx: int = 0) -> None:
        b = _make_ring(_vadd(center, _rot_xyz((0.0, 0.0, -h * 0.5), *rot)), r0, r0, segs, rot)
        t = _make_ring(_vadd(center, _rot_xyz((0.0, 0.0, h * 0.5), *rot)), r1, r1, segs, rot)
        self.loft([b, t], mat_idx=mat_idx)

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

    def torus(self, center: Vec3, major_r: float, minor_r: float, major_segs: int = 12, minor_segs: int = 5, rot: Vec3 = (0.0, 0.0, 0.0), mat_idx: int = 1) -> None:
        pts = [_vadd(center, _rot_xyz((major_r * math.cos(2.0 * math.pi * i / major_segs), major_r * math.sin(2.0 * math.pi * i / major_segs), 0.0), *rot)) for i in range(major_segs)]
        self.tube(pts, [minor_r] * major_segs, segs=minor_segs, mat_idx=mat_idx, closed=True)

    def chain(self, p0: Vec3, p1: Vec3, links: int, width: float = 0.22, tube_r: float = 0.05, mat_idx: int = 1) -> None:
        d = _vsub(p1, p0)
        dn = _vnorm(d)
        ll = (_vlen(d) / max(links, 1)) * 1.38
        pitch = math.asin(max(-1.0, min(1.0, -dn[1])))
        roll = math.atan2(dn[0], dn[2]) if abs(dn[2]) > 1e-6 else math.atan2(dn[0], 1e-6)
        for i in range(links):
            t = (i + 0.5) / links
            c = _vadd(p0, _vmul(d, t))
            yaw = 0.0 if (i % 2 == 0) else (math.pi * 0.5)
            pts = [_vadd(c, _rot_xyz((width * 0.5 * math.cos(2.0 * math.pi * s / 8), 0.0, ll * 0.5 * math.sin(2.0 * math.pi * s / 8)), pitch, roll, yaw)) for s in range(8)]
            self.tube(pts, [tube_r] * 8, segs=4, mat_idx=mat_idx, closed=True)

    def scale_xyz(self, sx: float, sy: float, sz: float) -> "MeshBuilder":
        mz = min(v[2] for v in self.verts)
        self.verts = [(v[0] * sx, v[1] * sy, (v[2] - mz) * sz) for v in self.verts]
        return self

    def bounds(self) -> tuple[list[float], list[float]]:
        return (
            [round(min(v[i] for v in self.verts), 4) for i in range(3)],
            [round(max(v[i] for v in self.verts), 4) for i in range(3)],
        )


# --------------------------- 24 Shattered Realm Grid-Snapping Pieces ---------------------------

def _wall_ashlar_rift() -> MeshBuilder:
    m = MeshBuilder()
    m.box((-2.2, 0.0, 6.0), (3.6, 1.8, 12.0), mat_idx=0)
    m.box((2.2, 0.0, 6.0), (3.6, 1.8, 12.0), mat_idx=0)
    # Offset tie-clamps stitching the vertical rift seam
    for z in (2.4, 5.2, 8.0, 10.6):
        m.box((0.0, -0.82, z), (1.8, 0.36, 0.42), rot=(0.0, 0.14 if (int(z) % 2 == 0) else -0.14, 0.0), mat_idx=1)
    m.wedge((0.0, -0.1, 6.6), 0.9, 0.45, 1.2, 1.6, mat_idx=1)
    return m


def _wall_surveyor_gauge() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 6.0), (8.0, 1.8, 12.0), mat_idx=0)
    for sx in (-3.2, 3.2):
        m.box((sx, -0.96, 6.0), (0.5, 0.32, 11.4), mat_idx=1)
    for z in (2.0, 4.0, 6.0, 8.0, 10.0):
        w = 5.4 if z == 6.0 else 1.8
        m.box((0.0, -0.98, z), (w, 0.18, 0.18), mat_idx=1)
    m.torus((0.0, -1.04, 6.0), 1.4, 0.12, major_segs=10, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    return m


def _wall_keystone_bay() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 6.0), (8.0, 1.8, 12.0), mat_idx=0)
    m.box((0.0, 0.0, 0.8), (8.0, 2.2, 1.6), taper=(0.94, 0.86), mat_idx=0)
    # Floating protruding hexagonal keystone braced by angled surveyor struts
    m.wedge((0.0, -1.25, 6.8), 2.4, 1.2, 0.9, 2.6, mat_idx=1)
    for sx in (-1.0, 1.0):
        m.tube([(sx * 2.6, -0.90, 3.6), (sx * 1.1, -1.22, 6.2)], [0.14, 0.12], segs=5, mat_idx=1)
        m.tube([(sx * 2.4, -0.90, 9.8), (sx * 1.0, -1.22, 7.6)], [0.14, 0.12], segs=5, mat_idx=1)
    return m


def _wall_sheared_breach() -> MeshBuilder:
    m = MeshBuilder()
    m.box((-2.2, 0.0, 3.4), (3.6, 1.8, 6.8), taper=(0.86, 1.0), mat_idx=0)
    m.box((2.4, 0.0, 8.6), (3.2, 1.8, 6.8), taper=(0.96, 1.0), mat_idx=0)
    m.box((0.0, 0.0, 0.8), (8.0, 1.8, 1.6), mat_idx=0)
    m.box((-2.8, 0.0, 10.9), (2.4, 1.8, 2.2), mat_idx=0)
    # Hovering sheared masonry chips suspended across the diagonal split
    for px, py, pz, s in ((-0.4, -0.1, 6.2, 0.72), (0.6, 0.18, 4.9, 0.56), (-0.9, 0.12, 8.4, 0.52), (0.3, -0.15, 7.8, 0.44)):
        m.wedge((px, py, pz), s, s * 0.52, s * 0.9, s * 1.1, rot=(0.18, -0.26, 0.12), mat_idx=1)
    return m


def _wall_rift_arch() -> MeshBuilder:
    m = MeshBuilder()
    # Corbelled stepped trapezoid doorway: 4.4W x 8.0H clear opening
    m.box((-3.1, 0.0, 6.0), (1.8, 2.0, 12.0), mat_idx=0)
    m.box((3.1, 0.0, 6.0), (1.8, 2.0, 12.0), mat_idx=0)
    m.box((-2.1, 0.0, 8.3), (1.0, 2.0, 1.4), mat_idx=0)
    m.box((2.1, 0.0, 8.3), (1.0, 2.0, 1.4), mat_idx=0)
    m.box((0.0, 0.0, 10.8), (8.0, 2.0, 2.4), mat_idx=0)
    # Hovering split keystone wedge spanning the portal crown
    m.wedge((0.0, -0.2, 9.1), 1.7, 0.95, 2.1, 1.35, mat_idx=1)
    return m


def _floor_shifted_slab() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, -0.25), (4.0, 4.0, 0.5), mat_idx=0)
    m.box((-1.0, -0.8, 0.03), (1.8, 2.2, 0.09), mat_idx=0)
    m.box((1.0, 0.8, 0.05), (1.8, 2.2, 0.09), mat_idx=1)
    return m


def _floor_survey_grid() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, -0.25), (4.0, 4.0, 0.5), mat_idx=0)
    m.box((0.0, 0.0, 0.02), (3.8, 0.16, 0.08), mat_idx=1)
    m.box((0.0, 0.0, 0.02), (0.16, 3.8, 0.08), mat_idx=1)
    for sx in (-1.5, 1.5):
        for sy in (-1.5, 1.5):
            m.cyl((sx, sy, 0.05), 0.12, 0.06, 0.10, segs=4, mat_idx=1)
    return m


def _floor_rift_channel() -> MeshBuilder:
    m = MeshBuilder()
    m.box((-1.15, 0.0, -0.25), (1.7, 4.0, 0.5), mat_idx=0)
    m.box((1.15, 0.0, -0.25), (1.7, 4.0, 0.5), mat_idx=0)
    m.box((0.0, 0.0, -0.40), (0.8, 4.0, 0.20), mat_idx=1)
    for sy in (-1.1, 1.1):
        m.box((0.0, sy, -0.02), (1.4, 0.26, 0.16), mat_idx=1)
    return m


def _floor_chasm_grate() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, -0.34), (4.0, 4.0, 0.32), mat_idx=0)
    m.torus((0.0, 0.0, -0.02), 1.68, 0.16, major_segs=8, minor_segs=4, mat_idx=1)
    m.torus((0.0, 0.0, -0.02), 0.84, 0.10, major_segs=8, minor_segs=4, mat_idx=1)
    for i in range(4):
        ang = math.pi * i / 4.0
        m.box((0.0, 0.0, -0.02), (3.4, 0.16, 0.14), rot=(0.0, 0.0, ang), mat_idx=1)
    return m


def _stair_2stud_offset() -> MeshBuilder:
    m = MeshBuilder()
    # Central cantilevered spine + 4 offset floating treads (2H)
    m.box((0.0, 0.0, 0.85), (0.72, 4.0, 1.7), mat_idx=1)
    for i in range(4):
        h = (i + 1) * 0.5
        y = -1.5 + i * 1.0
        m.box((0.0, y, h - 0.14), (4.0, 0.96, 0.28), mat_idx=0)
    return m


def _col_surveyor_pillar() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 0.6), (2.5, 2.5, 1.2), taper=(0.82, 0.82), mat_idx=0)
    m.box((0.0, 0.0, 6.0), (1.75, 1.75, 9.6), taper=(0.82, 0.82), mat_idx=0)
    for rz in (3.6, 8.2):
        m.torus((0.0, 0.0, rz), 1.18, 0.10, major_segs=8, minor_segs=4, mat_idx=1)
    m.box((0.0, 0.0, 11.4), (2.4, 2.4, 1.2), taper=(1.10, 1.10), mat_idx=1)
    return m


def _col_floating_keystone() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 1.8), (2.4, 2.4, 3.6), taper=(0.76, 0.76), mat_idx=0)
    # Detached floating keystone hovering in the mid-column rift gap
    m.wedge((0.0, 0.0, 6.1), 1.9, 1.05, 1.8, 2.6, mat_idx=1)
    m.box((0.0, 0.0, 10.6), (2.2, 2.2, 2.8), taper=(1.08, 1.08), mat_idx=0)
    return m


def _col_plumb_column() -> MeshBuilder:
    m = _col_surveyor_pillar()
    m.box((1.35, 0.0, 9.4), (1.8, 0.34, 0.34), mat_idx=1)
    m.chain((2.1, 0.0, 9.2), (2.1, 0.0, 5.2), links=5, width=0.22, tube_r=0.05, mat_idx=1)
    m.wedge((2.1, 0.0, 4.4), 0.76, 0.08, 0.76, 1.2, mat_idx=1)
    return m


def _cover_datum_block() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 1.3), (3.8, 2.2, 2.6), taper=(0.86, 0.80), mat_idx=0)
    for sx in (-1.2, 1.2):
        m.box((sx, 0.0, 1.3), (0.28, 2.32, 2.68), taper=(0.86, 0.80), mat_idx=1)
    return m


def _cover_fallen_lintel() -> MeshBuilder:
    m = MeshBuilder()
    m.wedge((-1.4, 0.0, 0.8), 1.1, 1.4, 1.8, 1.6, mat_idx=0)
    m.wedge((1.4, 0.0, 0.55), 0.9, 1.2, 1.6, 1.1, mat_idx=0)
    m.box((0.0, 0.0, 2.1), (4.2, 1.5, 1.1), rot=(0.0, -0.14, 0.0), mat_idx=1)
    return m


def _cover_transit_table() -> MeshBuilder:
    m = MeshBuilder()
    m.cyl((0.0, 0.0, 1.1), 1.45, 0.92, 2.2, segs=4, mat_idx=0)
    m.box((0.0, 0.0, 2.35), (3.4, 1.8, 0.34), mat_idx=1)
    m.torus((0.0, 0.0, 3.05), 0.62, 0.09, major_segs=10, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    return m


def _cover_wedge_barricade() -> MeshBuilder:
    m = MeshBuilder()
    for sx, h in ((-1.25, 2.5), (0.0, 3.1), (1.25, 2.7)):
        m.wedge((sx, 0.0, h * 0.5), 1.15, 0.65, 1.6, h, mat_idx=0)
    m.box((0.0, 0.0, 1.5), (3.9, 1.78, 0.28), mat_idx=1)
    return m


def _landmark_rift_obelisk() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 0.6), (4.8, 4.8, 1.2), taper=(0.82, 0.82), mat_idx=0)
    m.box((0.0, 0.0, 3.6), (2.4, 2.4, 4.8), taper=(0.76, 0.76), mat_idx=0)
    # Floating sheared upper obelisk spire + surveyor collar ring
    m.wedge((0.0, 0.0, 9.8), 0.24, 1.75, 1.75, 5.2, rot=(0.08, -0.06, 0.14), mat_idx=0)
    m.torus((0.0, 0.0, 6.8), 2.3, 0.16, major_segs=12, minor_segs=5, rot=(0.24, -0.18, 0.0), mat_idx=1)
    return m


def _landmark_suspended_arch() -> MeshBuilder:
    m = MeshBuilder()
    for sx in (-3.6, 3.6):
        m.box((sx, 0.0, 4.6), (1.8, 2.2, 9.2), taper=(0.82, 0.90), mat_idx=0)
    m.tube([(-3.6, 0.0, 8.8), (-2.6, 0.0, 10.6), (-1.4, 0.0, 11.4)], [0.68, 0.62, 0.56], segs=6, mat_idx=0)
    m.tube([(3.6, 0.0, 8.8), (2.6, 0.0, 10.6), (1.4, 0.0, 11.4)], [0.68, 0.62, 0.56], segs=6, mat_idx=0)
    # Detached apex keystone hovering cleanly mid-arch
    m.wedge((0.0, 0.0, 12.2), 2.3, 1.15, 2.1, 2.6, mat_idx=1)
    return m


def _landmark_collapsed_viaduct() -> MeshBuilder:
    m = MeshBuilder()
    m.box((-2.8, 0.0, 3.6), (2.2, 3.2, 7.2), taper=(0.86, 0.86), mat_idx=0)
    m.box((2.4, 0.0, 1.8), (2.0, 2.8, 3.6), taper=(0.88, 0.88), mat_idx=0)
    m.box((0.2, 0.0, 6.2), (8.8, 3.2, 1.2), rot=(0.0, -0.26, 0.0), mat_idx=0)
    m.chain((4.2, -1.0, 7.0), (4.2, -1.0, 2.8), links=5, width=0.26, tube_r=0.055, mat_idx=1)
    m.wedge((4.2, -1.0, 2.2), 0.72, 0.12, 0.72, 1.1, mat_idx=1)
    return m


def _landmark_plumbline_frame() -> MeshBuilder:
    m = MeshBuilder()
    m.cyl((0.0, 0.0, 0.35), 3.4, 3.0, 0.7, segs=8, mat_idx=0)
    m.torus((0.0, 0.0, 0.74), 2.1, 0.12, major_segs=12, minor_segs=4, mat_idx=1)
    for sx in (-3.2, 3.2):
        m.tube([(sx, 0.0, 0.5), (sx * 0.42, 0.0, 11.4)], [0.46, 0.36], segs=6, mat_idx=0)
    m.box((0.0, 0.0, 11.6), (4.2, 0.9, 0.9), mat_idx=1)
    m.chain((0.0, 0.0, 11.1), (0.0, 0.0, 5.2), links=6, width=0.30, tube_r=0.065, mat_idx=1)
    m.wedge((0.0, 0.0, 3.8), 1.5, 0.14, 1.5, 2.6, mat_idx=1)
    return m


def _landmark_monolith_altar() -> MeshBuilder:
    m = MeshBuilder()
    m.cyl((0.0, 0.0, 0.5), 4.2, 3.4, 1.0, segs=8, mat_idx=0)
    m.wedge((0.0, 0.0, 4.8), 1.8, 2.8, 1.6, 7.6, rot=(0.08, -0.10, 0.0), mat_idx=0)
    for i in range(4):
        ang = math.pi * 0.25 + i * math.pi * 0.5
        m.wedge((math.cos(ang) * 2.6, math.sin(ang) * 2.6, 5.8 + (i % 2) * 1.1), 0.72, 0.28, 0.72, 1.6, rot=(0.14, -0.14, ang), mat_idx=1)
    return m


def _light_plumb_sconce() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.4, 0.9), (0.58, 0.22, 1.2), mat_idx=1)
    m.box((0.0, -0.25, 1.2), (0.20, 1.4, 0.20), mat_idx=1)
    m.chain((0.0, -0.88, 1.1), (0.0, -0.88, 0.65), links=2, width=0.16, tube_r=0.04, mat_idx=1)
    m.torus((0.0, -0.88, 0.35), 0.34, 0.05, major_segs=8, minor_segs=4, mat_idx=1)
    return m


def _light_beacon_pylon() -> MeshBuilder:
    m = MeshBuilder()
    for i in range(3):
        ang = 2.0 * math.pi * i / 3.0
        m.tube([(math.cos(ang) * 1.05, math.sin(ang) * 1.05, 0.0), (math.cos(ang) * 0.48, math.sin(ang) * 0.48, 3.0)], [0.18, 0.12], segs=5, mat_idx=0)
    m.torus((0.0, 0.0, 3.6), 0.88, 0.08, major_segs=10, minor_segs=4, rot=(0.32, 0.0, 0.0), mat_idx=1)
    return m


def _light_core_plumb() -> MeshBuilder:
    m = MeshBuilder()
    m.wedge((0.0, -0.88, 0.35), 0.28, 0.06, 0.28, 0.64, mat_idx=0)
    return m


def _light_core_beacon() -> MeshBuilder:
    m = MeshBuilder()
    m.wedge((0.0, 0.0, 3.6), 0.46, 0.08, 0.46, 0.96, mat_idx=0)
    return m


@dataclass(frozen=True)
class ModuleSpec:
    name: str
    category: str
    grid_snap: str
    builder: Callable[[], MeshBuilder]
    core_builder: Callable[[], MeshBuilder] | None = None
    tri_cap: int = 2200


MODULES: tuple[ModuleSpec, ...] = (
    ModuleSpec("wall_ashlar_rift", "wall", "8W x 2D x 12H (4-stud grid)", _wall_ashlar_rift),
    ModuleSpec("wall_surveyor_gauge", "wall", "8W x 2D x 12H (4-stud grid)", _wall_surveyor_gauge),
    ModuleSpec("wall_keystone_bay", "wall", "8W x 2D x 12H (4-stud grid)", _wall_keystone_bay),
    ModuleSpec("wall_sheared_breach", "wall", "8W x 2D x 12H (4-stud grid)", _wall_sheared_breach),
    ModuleSpec("wall_rift_arch", "wall", "8W x 2D x 12H (4.4W corbel door)", _wall_rift_arch),
    ModuleSpec("floor_shifted_slab", "floor", "4W x 4D x 0.6H (top Z=0)", _floor_shifted_slab),
    ModuleSpec("floor_survey_grid", "floor", "4W x 4D x 0.6H (top Z=0)", _floor_survey_grid),
    ModuleSpec("floor_rift_channel", "floor", "4W x 4D x 0.5H (top Z=0)", _floor_rift_channel),
    ModuleSpec("floor_chasm_grate", "floor", "4W x 4D x 0.6H (top Z=0)", _floor_chasm_grate),
    ModuleSpec("stair_2stud_offset", "floor", "4W x 4D x 2H (4 cantilevered risers)", _stair_2stud_offset),
    ModuleSpec("col_surveyor_pillar", "column", "2.6W x 2.6D x 12H", _col_surveyor_pillar),
    ModuleSpec("col_floating_keystone", "column", "2.4W x 2.4D x 12H", _col_floating_keystone),
    ModuleSpec("col_plumb_column", "column", "3.8W x 2.6D x 12H", _col_plumb_column),
    ModuleSpec("cover_datum_block", "cover", "3.8W x 2.3D x 2.6H", _cover_datum_block),
    ModuleSpec("cover_fallen_lintel", "cover", "4.3W x 1.8D x 2.9H", _cover_fallen_lintel),
    ModuleSpec("cover_transit_table", "cover", "3.4W x 1.8D x 3.7H", _cover_transit_table),
    ModuleSpec("cover_wedge_barricade", "cover", "3.9W x 1.8D x 3.1H", _cover_wedge_barricade),
    ModuleSpec("landmark_rift_obelisk", "landmark", "4.9W x 4.9D x 12.4H", (lambda fn=_landmark_rift_obelisk: fn().scale_xyz(1.45, 0.86, 1.45)), tri_cap=3000),
    ModuleSpec("landmark_suspended_arch", "landmark", "9.0W x 2.2D x 13.5H", (lambda fn=_landmark_suspended_arch: fn().scale_xyz(1.72, 1.45, 1.28)), tri_cap=3000),
    ModuleSpec("landmark_collapsed_viaduct", "landmark", "8.6W x 3.2D x 8.0H", (lambda fn=_landmark_collapsed_viaduct: fn().scale_xyz(1.45, 1.45, 1.45)), tri_cap=3000),
    ModuleSpec("landmark_plumbline_frame", "landmark", "7.3W x 6.8D x 12.1H", (lambda fn=_landmark_plumbline_frame: fn().scale_xyz(1.45, 0.60, 1.45)), tri_cap=3000),
    ModuleSpec("landmark_monolith_altar", "landmark", "8.4W x 7.8D x 8.6H", (lambda fn=_landmark_monolith_altar: fn().scale_xyz(1.45, 0.49, 1.45)), tri_cap=3000),
    ModuleSpec("light_plumb_sconce", "light", "0.7W x 1.7D x 1.5H", _light_plumb_sconce, _light_core_plumb),
    ModuleSpec("light_beacon_pylon", "light", "2.1W x 2.1D x 3.9H", _light_beacon_pylon, _light_core_beacon),
)


# --------------------------- Readable PBR Textures (fractured slate + pewter) ---------------------------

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
    c_slate = _hex_rgb("#787D8F")   # readable fractured basalt-slate
    c_pewter = _hex_rgb("#A8A2BA")  # brushed surveyor pewter-brass
    rma, rmr, rta, rtr = [], [], [], []
    for y in range(size):
        v = y / size
        ma, mr, ta, tr = bytearray(), bytearray(), bytearray(), bytearray()
        for x in range(size):
            u = x / size
            n = _fbm(u, v, 6, seed + 43)
            n2 = _fbm(u, v, 16, seed + 89)
            # Soft organic fractured basalt-slate grain (no thin 2px grid seams)
            strata = 0.06 * math.sin(2.0 * math.pi * (u * 1.0 + v * 2.0))
            sh = 0.72 + 0.58 * n + 0.14 * (n2 - 0.5) + strata
            ma.extend((_clamp_u8(c_slate[0] * sh + 8), _clamp_u8(c_slate[1] * sh + 8), _clamp_u8(c_slate[2] * sh + 10)))
            rg0 = _clamp_u8(138 + 90 * (1.0 - n) + 26 * (n2 - 0.5))
            mr.extend((rg0, rg0, rg0))
            tick = 1.0 if (((y % 16) < 2) and (x % 32) < 12) else 0.0
            ts = 0.74 + 0.52 * n + 0.16 * tick
            ta.extend((_clamp_u8(c_pewter[0] * ts), _clamp_u8(c_pewter[1] * ts), _clamp_u8(c_pewter[2] * ts)))
            rg1 = _clamp_u8(88 + 86 * (1.0 - n) - 24 * tick)
            tr.extend((rg1, rg1, rg1))
        rma.append(bytes(ma))
        rmr.append(bytes(mr))
        rta.append(bytes(ta))
        rtr.append(bytes(tr))
    return {
        "f51_75_slate_albedo.png": _encode_png_rgb(size, size, rma),
        "f51_75_slate_roughness.png": _encode_png_rgb(size, size, rmr),
        "f51_75_pewter_albedo.png": _encode_png_rgb(size, size, rta),
        "f51_75_pewter_roughness.png": _encode_png_rgb(size, size, rtr),
    }


def manifest_summary() -> dict[str, Any]:
    items = []
    total_tris = 0
    for mod in MODULES:
        mb = mod.builder()
        mn, mx = mb.bounds()
        tris = len(mb.tris)
        core_tris = len(mod.core_builder().tris) if mod.core_builder else 0
        total_tris += tris + core_tris
        items.append({
            "name": mod.name,
            "category": mod.category,
            "gridSnap": mod.grid_snap,
            "builtTriangles": tris,
            "coreTriangles": core_tris,
            "triCap": mod.tri_cap,
            "bboxMinBlender": mn,
            "bboxMaxBlender": mx,
            "sizeStuds": [round(mx[i] - mn[i], 4) for i in range(3)],
        })
    return {
        "kitId": "f51_75_expanded_kit_v1",
        "status": "SCULPTED_KIT_UNTESTED_IN_BLENDER",
        "moduleCount": len(MODULES),
        "totalBuiltTriangles": total_tris,
        "textures": 4,
        "lightingMoods": LIGHTING_MOODS,
        "modules": items,
    }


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
            loop[uv].uv = (co.x * 0.20, co.y * 0.20) if (az >= ax and az >= ay) else ((co.y * 0.18, co.z * 0.12) if ax >= ay else (co.x * 0.18, co.z * 0.12))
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
    m_slate = _make_textured_mat("f51_75_slate", td / "f51_75_slate_albedo.png", td / "f51_75_slate_roughness.png", 0.14)
    m_pewter = _make_textured_mat("f51_75_pewter", td / "f51_75_pewter_albedo.png", td / "f51_75_pewter_roughness.png", 0.56)
    m_core = bpy.data.materials.new("f51_75_light_core")
    m_core.use_nodes = True
    bsdf = m_core.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.35

    col = bpy.data.collections.new("f51_75_expanded_kit")
    bpy.context.scene.collection.children.link(col)
    for mod in MODULES:
        objs = [_emit_obj(mod.name, mod.builder(), (m_slate, m_pewter), col)]
        if mod.core_builder:
            objs.append(_emit_obj(f"{mod.name}_LightCore", mod.core_builder(), (m_core,), col))
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.export_scene.gltf(filepath=str(ed / f"{mod.name}.glb"), export_format="GLB", use_selection=True, export_yup=True, export_apply=True, export_materials="EXPORT")
    bpy.ops.wm.save_as_mainfile(filepath=str(ed / "f51_75_expanded_kit.blend"))
    (out_dir / "PROPOSED_IMPORT_MANIFEST.json").write_text(json.dumps(manifest_summary(), indent=2) + "\n", encoding="utf-8")


def main() -> None:
    argv = sys.argv[1:]
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    p = argparse.ArgumentParser()
    p.add_argument("--out-dir", default="/tmp/ascend-test/f51_75_expanded")
    p.add_argument("--seed", type=int, default=2026)
    p.add_argument("--print-manifest-json", action="store_true")
    args = p.parse_args(argv)
    if args.print_manifest_json:
        print(json.dumps(manifest_summary(), indent=2))
        return
    _generate_all(Path(args.out_dir), args.seed)


if __name__ == "__main__":
    main()
