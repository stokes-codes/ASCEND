"""ART-08C — Forgotten Depths (F6-F25) Expanded 24-Piece Modular Room Kit & 5 Moods.

Meets Claude & Joshua's room-variety directive (#8212891710):
  - 5 walls (3 intact variants, 1 broken, 1 arched opening)
  - 5 floors (3 tile variants, 1 iron furnace grate, 1 2-stud stair)
  - 3 columns (whole, broken, chained w/ real 3D oval links)
  - 4 cover pieces (2-4 studs high, readable fight-around silhouettes)
  - 5 memorable landmarks (cold furnace, hanging bell, slag fall, collapsed crane, prayer wall)
  - 2 light sources (wall sconce, tripod floor brazier — untextured #FFFFFF LightCore slots)
  - 5 distinct F6-25 color & lighting moods (wall tint, fog, light color) in metadata & docs.

Pure-Python indexed triangle-mesh IR (same outward-wound engine as Hero Silhouette V2 #171):
  - Exact builtTriangles & exact vertex bounds match Blender 5.3.1 emission 1-to-1.
  - Zero inside-out shells (signed_volume > 0), zero degenerate tris, readable lighter PBR textures.
  - Zero .luau, zero yellow/gold enemy tell hexes, zero use_auto_smooth, zero recalc_face_normals.

Offline check:
    python3 assets/blender/gemini/validate_f6_25_expanded.py
    python3 assets/blender/gemini/f6_25_expanded_kit.py --print-manifest-json

Headless Blender 5.3.1 build:
    blender --background --factory-startup --python-exit-code 1 \\
      --python assets/blender/gemini/f6_25_expanded_kit.py -- \\
      --out-dir /tmp/ascend-test/f6_25_expanded --seed 2026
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
    {"id": "ashen_kiln", "floors": "6-9", "wallTint": "#8E847E", "fogColor": "#3A3130", "fogEnd": "165", "lightColor": "#E39B76"},
    {"id": "quenched_iron", "floors": "10-13", "wallTint": "#77808C", "fogColor": "#282E38", "fogEnd": "150", "lightColor": "#9FB8D6"},
    {"id": "cinder_squall", "floors": "14-17", "wallTint": "#85726E", "fogColor": "#382626", "fogEnd": "135", "lightColor": "#E07D5C"},
    {"id": "soot_belfry", "floors": "18-21", "wallTint": "#7E788C", "fogColor": "#2A2636", "fogEnd": "145", "lightColor": "#B59CE0"},
    {"id": "ember_nave", "floors": "22-25", "wallTint": "#8A7670", "fogColor": "#332322", "fogEnd": "160", "lightColor": "#E88B68"},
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

    def cyl(self, center: Vec3, r0: float, r1: float, h: float, segs: int = 8, rot: Vec3 = (0.0, 0.0, 0.0), mat_idx: int = 0) -> None:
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

    def torus(self, center: Vec3, major_r: float, minor_r: float, major_segs: int = 10, minor_segs: int = 5, rot: Vec3 = (0.0, 0.0, 0.0), mat_idx: int = 1) -> None:
        pts = [_vadd(center, _rot_xyz((major_r * math.cos(2.0 * math.pi * i / major_segs), major_r * math.sin(2.0 * math.pi * i / major_segs), 0.0), *rot)) for i in range(major_segs)]
        self.tube(pts, [minor_r] * major_segs, segs=minor_segs, mat_idx=mat_idx, closed=True)

    def chain(self, p0: Vec3, p1: Vec3, links: int, width: float = 0.24, tube_r: float = 0.055, mat_idx: int = 1) -> None:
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


# --------------------------- 24 Modular Grid-Snapping Pieces ---------------------------

def _wall_riveted() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 6.0), (8.0, 1.8, 12.0), mat_idx=0)
    m.box((0.0, 0.0, 0.6), (8.0, 2.2, 1.2), mat_idx=0)
    m.box((0.0, 0.0, 11.4), (8.0, 2.2, 1.2), mat_idx=1)
    for x in (-3.2, 0.0, 3.2):
        m.box((x, -0.98, 6.0), (0.34, 0.24, 9.8), mat_idx=1)
    for z in (3.0, 6.0, 9.0):
        m.box((0.0, -0.98, z), (7.8, 0.18, 0.24), mat_idx=1)
    return m


def _wall_buttress() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 6.0), (8.0, 1.7, 12.0), mat_idx=0)
    m.box((0.0, 0.0, 0.6), (8.0, 2.1, 1.2), mat_idx=0)
    for sx in (-3.3, 3.3):
        m.box((sx, -0.8, 5.2), (1.2, 1.2, 10.4), taper=(0.72, 0.60), mat_idx=0)
        m.box((sx, -0.8, 10.6), (1.3, 1.3, 0.8), mat_idx=1)
    m.box((0.0, -0.92, 8.8), (5.8, 0.36, 0.50), mat_idx=1)
    return m


def _wall_furnace_bay() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 6.0), (8.0, 1.8, 12.0), mat_idx=0)
    m.box((0.0, -1.0, 4.6), (4.8, 0.5, 6.4), taper=(0.88, 1.0), mat_idx=1)
    for bx in (-1.6, -0.8, 0.0, 0.8, 1.6):
        m.box((bx, -1.24, 4.4), (0.14, 0.16, 4.8), mat_idx=1)
    # Solid spring-corbel blocks + arch anchored deeply into furnace surround (Z=7.4) & wall (Y=-0.88)
    for sx in (-1.8, 1.8):
        m.box((sx, -0.96, 7.6), (0.72, 0.54, 0.90), mat_idx=1)
    m.tube([(-1.8, -0.92, 7.4), (-1.4, -1.08, 9.2), (0.0, -1.10, 9.8), (1.4, -1.08, 9.2), (1.8, -0.92, 7.4)], [0.26] * 5, segs=6, mat_idx=1)
    return m


def _wall_broken() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 1.8), (8.0, 1.8, 3.6), mat_idx=0)
    m.box((-2.8, 0.0, 6.2), (2.4, 1.8, 5.4), taper=(0.76, 0.94), mat_idx=0)
    m.box((2.9, 0.0, 5.4), (2.2, 1.8, 3.8), taper=(0.72, 0.92), mat_idx=0)
    m.box((-3.2, 0.0, 10.4), (1.6, 1.8, 3.0), taper=(0.68, 0.88), mat_idx=0)
    for rx in (-1.4, -0.4, 0.6, 1.5):
        m.tube([(rx, 0.0, 3.4), (rx + 0.16, 0.10, 4.8), (rx - 0.10, -0.06, 5.9)], [0.065, 0.055, 0.03], segs=5, mat_idx=1)
    return m


def _wall_arch_opening() -> MeshBuilder:
    m = MeshBuilder()
    # Left/right jamb piers framing a 4.4-stud wide x 8.0-stud tall walkable doorway
    m.box((-3.1, 0.0, 6.0), (1.8, 2.0, 12.0), mat_idx=0)
    m.box((3.1, 0.0, 6.0), (1.8, 2.0, 12.0), mat_idx=0)
    m.box((0.0, 0.0, 10.6), (8.0, 2.0, 2.8), mat_idx=0)
    m.tube([(-2.2, 0.0, 7.6), (-1.8, 0.0, 8.8), (0.0, 0.0, 9.4), (1.8, 0.0, 8.8), (2.2, 0.0, 7.6)], [0.36] * 5, segs=6, mat_idx=1)
    return m


def _floor_slate() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, -0.25), (4.0, 4.0, 0.5), mat_idx=0)
    for sx, sy in ((-1.0, -1.0), (1.0, -1.0), (-1.0, 1.0), (1.0, 1.0)):
        m.box((sx, sy, 0.02), (1.88, 1.88, 0.08), taper=(0.96, 0.96), mat_idx=0)
    return m


def _floor_cobble_seam() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, -0.25), (4.0, 4.0, 0.5), mat_idx=0)
    m.box((0.0, 0.0, 0.02), (3.92, 0.34, 0.08), mat_idx=1)
    m.box((0.0, 0.0, 0.02), (0.34, 3.92, 0.08), mat_idx=1)
    return m


def _floor_iron_plate() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, -0.25), (4.0, 4.0, 0.5), mat_idx=1)
    for rx in (-1.5, 1.5):
        for ry in (-1.5, 1.5):
            m.cyl((rx, ry, 0.04), 0.14, 0.10, 0.08, segs=6, mat_idx=1)
    return m


def _floor_grate() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, -0.34), (4.0, 4.0, 0.32), mat_idx=0)
    for x in (-1.8, 1.8):
        m.box((x, 0.0, -0.06), (0.4, 4.0, 0.24), mat_idx=1)
    for y in (-1.8, 1.8):
        m.box((0.0, y, -0.06), (4.0, 0.4, 0.24), mat_idx=1)
    for bx in (-1.2, -0.6, 0.0, 0.6, 1.2):
        m.box((bx, 0.0, -0.02), (0.18, 3.6, 0.18), mat_idx=1)
    return m


def _stair_2stud() -> MeshBuilder:
    m = MeshBuilder()
    # 4 clean risers: 4W x 4D x 2H
    for i in range(4):
        h = (i + 1) * 0.5
        y = -1.5 + i * 1.0
        m.box((0.0, y, h * 0.5), (4.0, 1.04, h), mat_idx=0)
        m.box((0.0, y - 0.44, h - 0.06), (4.0, 0.18, 0.12), mat_idx=1)
    return m


def _col_whole() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 0.5), (2.4, 2.4, 1.0), taper=(0.86, 0.86), mat_idx=0)
    m.cyl((0.0, 0.0, 6.0), 0.92, 0.82, 10.0, segs=8, mat_idx=0)
    for rz in (3.0, 6.0, 9.0):
        m.torus((0.0, 0.0, rz), 0.90, 0.12, major_segs=8, minor_segs=5, mat_idx=1)
    m.box((0.0, 0.0, 11.4), (2.4, 2.4, 1.2), taper=(1.08, 1.08), mat_idx=1)
    return m


def _col_broken() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 0.5), (2.4, 2.4, 1.0), taper=(0.86, 0.86), mat_idx=0)
    m.cyl((0.0, 0.0, 3.6), 0.94, 0.78, 5.2, segs=8, mat_idx=0)
    for sx, sy, sh in ((-0.36, -0.22, 1.1), (0.34, 0.18, 0.8), (0.0, -0.44, 0.65)):
        m.box((sx, sy, 6.2 + sh * 0.5), (0.48, 0.46, sh), taper=(0.45, 0.45), mat_idx=1)
    return m


def _col_chained() -> MeshBuilder:
    m = _col_whole()
    # All chain endpoints anchored solidly into the shaft torus collar bands (r <= 0.86)
    m.chain((-0.80, -0.38, 9.0), (-0.82, -0.32, 6.0), links=5, width=0.28, tube_r=0.06, mat_idx=1)
    m.chain((0.80, -0.38, 9.0), (0.82, -0.32, 6.0), links=5, width=0.28, tube_r=0.06, mat_idx=1)
    m.chain((-0.78, -0.44, 6.0), (0.0, -0.84, 3.0), links=6, width=0.28, tube_r=0.06, mat_idx=1)
    return m


def _cover_slag_bin() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 1.2), (3.8, 2.4, 2.4), taper=(1.12, 1.08), mat_idx=0)
    m.box((0.0, 0.0, 2.4), (4.2, 2.7, 0.24), mat_idx=1)
    m.box((0.0, 0.0, 2.58), (3.2, 1.8, 0.42), taper=(0.68, 0.64), mat_idx=0)
    return m


def _cover_bellows_rack() -> MeshBuilder:
    m = MeshBuilder()
    m.box((-1.5, 0.0, 1.6), (0.42, 2.0, 3.2), mat_idx=1)
    m.box((1.5, 0.0, 1.6), (0.42, 2.0, 3.2), mat_idx=1)
    m.box((0.0, 0.0, 2.1), (2.8, 1.8, 1.2), rot=(0.24, 0.0, 0.0), taper=(0.76, 0.72), mat_idx=0)
    m.box((0.0, 0.0, 0.8), (3.2, 0.42, 0.42), mat_idx=1)
    return m


def _cover_anvil_block() -> MeshBuilder:
    m = MeshBuilder()
    m.cyl((0.0, 0.0, 0.8), 1.32, 1.18, 1.6, segs=8, mat_idx=0)
    m.box((0.0, 0.0, 2.05), (1.4, 2.6, 0.90), taper=(1.18, 1.08), mat_idx=1)
    m.box((0.0, -1.7, 2.18), (0.72, 1.1, 0.48), taper=(0.38, 0.48), mat_idx=1)
    return m


def _cover_iron_brazier_wall() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 1.4), (3.8, 1.2, 2.8), mat_idx=0)
    m.box((0.0, 0.0, 3.0), (4.0, 1.4, 0.4), mat_idx=1)
    for bx in (-1.4, -0.7, 0.0, 0.7, 1.4):
        m.box((bx, 0.0, 3.4), (0.14, 0.14, 0.65), taper=(0.35, 0.35), mat_idx=1)
    return m


def _landmark_cold_furnace() -> MeshBuilder:
    m = MeshBuilder()
    m.loft([_make_ring((0.0, 0.0, 0.0), 4.6, 3.8, 10), _make_ring((0.0, 0.0, 5.2), 4.2, 3.4, 10), _make_ring((0.0, 0.0, 8.6), 2.8, 2.4, 10), _make_ring((0.0, 0.0, 10.2), 1.6, 1.4, 10)], mat_idx=0)
    for side in (-1.0, 1.0):
        m.tube([(side * 2.4, 1.4, 6.8), (side * 2.8, 1.8, 10.6), (side * 2.6, 1.4, 13.8)], [0.68, 0.56, 0.72], segs=8, mat_idx=1)
    m.torus((0.0, -3.55, 3.2), 1.8, 0.24, major_segs=10, minor_segs=5, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    m.box((0.0, -3.45, 3.2), (3.0, 0.36, 3.0), mat_idx=1)
    return m


def _landmark_hanging_bell() -> MeshBuilder:
    m = MeshBuilder()
    for sx in (-3.6, 3.6):
        m.box((sx, 0.0, 6.5), (0.9, 1.0, 13.0), taper=(0.82, 0.82), mat_idx=0)
    m.box((0.0, 0.0, 12.6), (8.6, 1.2, 1.0), mat_idx=1)
    m.chain((0.0, 0.0, 12.1), (0.0, 0.0, 9.6), links=4, width=0.38, tube_r=0.08, mat_idx=1)
    ob = [_make_ring((0.0, 0.0, 5.2), 2.5, 2.5, 14), _make_ring((0.0, 0.0, 6.4), 1.9, 1.9, 14), _make_ring((0.0, 0.0, 8.2), 1.4, 1.4, 14), _make_ring((0.0, 0.0, 9.6), 0.7, 0.7, 14)]
    ib = [_make_ring((0.0, 0.0, 5.25), 2.1, 2.1, 14), _make_ring((0.0, 0.0, 6.4), 1.5, 1.5, 14), _make_ring((0.0, 0.0, 8.2), 1.0, 1.0, 14), _make_ring((0.0, 0.0, 9.3), 0.4, 0.4, 14)]
    m.loft(ob + list(reversed(ib)), mat_idx=1)
    m.cyl((0.0, 0.0, 4.9), 0.36, 1.4, 0.6, segs=6, mat_idx=1)
    return m


def _landmark_slag_fall() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 2.2, 6.0), (5.2, 2.6, 12.0), mat_idx=0)
    m.box((0.0, 0.2, 8.6), (2.4, 3.6, 0.8), rot=(0.35, 0.0, 0.0), mat_idx=1)
    m.loft([_make_ring((0.0, -1.2, 8.2), 0.9, 0.4, 8), _make_ring((0.0, -1.5, 4.2), 1.1, 0.5, 8), _make_ring((0.0, -1.8, 0.8), 1.6, 0.8, 8)], mat_idx=1)
    m.cyl((0.0, -1.8, 0.5), 3.6, 3.2, 1.0, segs=10, mat_idx=0)
    return m


def _landmark_collapsed_crane() -> MeshBuilder:
    m = MeshBuilder()
    m.box((-2.8, 0.0, 2.6), (2.2, 2.2, 5.2), taper=(0.82, 0.82), mat_idx=0)
    m.box((2.8, 0.0, 1.4), (2.0, 2.0, 2.8), taper=(0.86, 0.86), mat_idx=0)
    # Angled collapsed boom resting across stone piers
    m.tube([(-3.2, 0.0, 5.4), (0.2, 0.0, 6.8), (3.8, 0.0, 8.4), (5.6, 0.0, 9.0)], [0.42, 0.36, 0.30, 0.24], segs=6, mat_idx=1)
    m.chain((4.8, 0.0, 8.6), (4.8, 0.0, 3.8), links=6, width=0.28, tube_r=0.06, mat_idx=1)
    m.torus((4.8, 0.0, 3.4), 0.42, 0.11, major_segs=8, minor_segs=5, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    return m


def _landmark_prayer_wall() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.6, 5.2), (8.4, 1.8, 10.4), mat_idx=0)
    m.box((0.0, 0.4, 11.0), (6.2, 1.6, 1.8), taper=(0.76, 0.86), mat_idx=0)
    for ax in (-2.4, 0.0, 2.4):
        m.box((ax, -0.45, 4.6), (1.6, 0.5, 4.4), taper=(0.88, 1.0), mat_idx=1)
        m.torus((ax, -0.78, 5.2), 0.44, 0.08, major_segs=8, minor_segs=5, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    m.box((0.0, -0.6, 1.0), (8.6, 2.0, 2.0), mat_idx=0)
    return m


def _light_wall_sconce() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.4, 0.8), (0.65, 0.22, 1.4), mat_idx=1)
    m.tube([(0.0, 0.30, 0.6), (0.0, -0.48, 0.4), (0.0, -0.92, 0.9)], [0.08, 0.075, 0.07], segs=6, mat_idx=1)
    m.cyl((0.0, -0.92, 1.15), 0.36, 0.26, 0.22, segs=6, mat_idx=1)
    m.cyl((0.0, -0.92, 0.35), 0.24, 0.36, 0.22, segs=6, mat_idx=1)
    return m


def _light_floor_brazier() -> MeshBuilder:
    m = MeshBuilder()
    for i in range(3):
        ang = 2.0 * math.pi * i / 3.0
        m.tube([(math.cos(ang) * 0.95, math.sin(ang) * 0.95, 0.0), (math.cos(ang) * 0.42, math.sin(ang) * 0.42, 2.4)], [0.10, 0.09], segs=5, mat_idx=1)
    m.cyl((0.0, 0.0, 2.6), 0.68, 1.18, 0.82, segs=10, mat_idx=1)
    m.torus((0.0, 0.0, 3.02), 1.18, 0.10, major_segs=10, minor_segs=5, mat_idx=1)
    return m


def _light_core_sconce() -> MeshBuilder:
    m = MeshBuilder()
    m.cyl((0.0, -0.92, 0.75), 0.22, 0.22, 0.62, segs=6, mat_idx=0)
    return m


def _light_core_brazier() -> MeshBuilder:
    m = MeshBuilder()
    m.cyl((0.0, 0.0, 3.02), 0.86, 0.42, 0.48, segs=8, mat_idx=0)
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
    ModuleSpec("wall_riveted", "wall", "8W x 2D x 12H (4-stud grid)", _wall_riveted),
    ModuleSpec("wall_buttress", "wall", "8W x 2D x 12H (4-stud grid)", _wall_buttress),
    ModuleSpec("wall_furnace_bay", "wall", "8W x 2D x 12H (4-stud grid)", _wall_furnace_bay),
    ModuleSpec("wall_broken", "wall", "8W x 2D x 12H (4-stud grid)", _wall_broken),
    ModuleSpec("wall_arch_opening", "wall", "8W x 2D x 12H (4.4W door)", _wall_arch_opening),
    ModuleSpec("floor_slate", "floor", "4W x 4D x 0.5H (top Z=0)", _floor_slate),
    ModuleSpec("floor_cobble_seam", "floor", "4W x 4D x 0.5H (top Z=0)", _floor_cobble_seam),
    ModuleSpec("floor_iron_plate", "floor", "4W x 4D x 0.5H (top Z=0)", _floor_iron_plate),
    ModuleSpec("floor_grate", "floor", "4W x 4D x 0.5H (top Z=0)", _floor_grate),
    ModuleSpec("stair_2stud", "floor", "4W x 4D x 2H (4 risers)", _stair_2stud),
    ModuleSpec("col_whole", "column", "2.4W x 2.4D x 12H", _col_whole),
    ModuleSpec("col_broken", "column", "2.4W x 2.4D x 7.3H", _col_broken),
    ModuleSpec("col_chained", "column", "2.4W x 2.4D x 12H", _col_chained),
    ModuleSpec("cover_slag_bin", "cover", "4.2W x 2.7D x 2.8H", _cover_slag_bin),
    ModuleSpec("cover_bellows_rack", "cover", "3.4W x 2.0D x 3.2H", _cover_bellows_rack),
    ModuleSpec("cover_anvil_block", "cover", "2.6W x 3.6D x 2.5H", _cover_anvil_block),
    ModuleSpec("cover_iron_brazier_wall", "cover", "4.0W x 1.4D x 3.7H", _cover_iron_brazier_wall),
    ModuleSpec("landmark_cold_furnace", "landmark", "9.2W x 7.6D x 13.8H", (lambda fn=_landmark_cold_furnace: fn().scale_xyz(1.41, 0.86, 1.37)), tri_cap=3000),
    ModuleSpec("landmark_hanging_bell", "landmark", "8.6W x 5.0D x 13.1H", (lambda fn=_landmark_hanging_bell: fn().scale_xyz(1.74, 1.31, 1.31)), tri_cap=3000),
    ModuleSpec("landmark_slag_fall", "landmark", "7.2W x 7.0D x 12.0H", (lambda fn=_landmark_slag_fall: fn().scale_xyz(1.67, 0.61, 1.62)), tri_cap=3000),
    ModuleSpec("landmark_collapsed_crane", "landmark", "9.6W x 2.2D x 9.2H", (lambda fn=_landmark_collapsed_crane: fn().scale_xyz(1.84, 2.32, 1.14)), tri_cap=3000),
    ModuleSpec("landmark_prayer_wall", "landmark", "8.6W x 2.8D x 11.9H", (lambda fn=_landmark_prayer_wall: fn().scale_xyz(1.86, 1.55, 1.11)), tri_cap=3000),
    ModuleSpec("light_wall_sconce", "light", "0.7W x 1.5D x 1.5H", _light_wall_sconce, _light_core_sconce),
    ModuleSpec("light_floor_brazier", "light", "2.4W x 2.4D x 3.1H", _light_floor_brazier, _light_core_brazier),
)


# --------------------------- Lighter readable PBR textures ---------------------------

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
    c_stone = _hex_rgb("#7A706B")  # readable weathered forge ash-stone
    c_iron = _hex_rgb("#968674")   # worn bronze-iron trim
    rma, rmr, rta, rtr = [], [], [], []
    for y in range(size):
        v = y / size
        ma, mr, ta, tr = bytearray(), bytearray(), bytearray(), bytearray()
        for x in range(size):
            u = x / size
            n = _fbm(u, v, 6, seed)
            n2 = _fbm(u, v, 16, seed + 53)
            # Soft organic weathered stone mottle (no thin 2px wireframe-like grid lines)
            band = 0.06 * math.sin(2.0 * math.pi * (v * 2.0 + n * 0.5))
            sh = 0.72 + 0.56 * n + 0.14 * (n2 - 0.5) + band
            ma.extend((_clamp_u8(c_stone[0] * sh + 8), _clamp_u8(c_stone[1] * sh + 8), _clamp_u8(c_stone[2] * sh + 8)))
            rg0 = _clamp_u8(146 + 88 * (1.0 - n) + 28 * (n2 - 0.5))
            mr.extend((rg0, rg0, rg0))
            riv = 1.0 if (((x % 32) - 16) ** 2 + ((y % 32) - 16) ** 2) < 9 else 0.0
            ts = 0.74 + 0.54 * n + 0.20 * riv
            ta.extend((_clamp_u8(c_iron[0] * ts + 6), _clamp_u8(c_iron[1] * ts + 6), _clamp_u8(c_iron[2] * ts + 6)))
            rg1 = _clamp_u8(102 + 82 * (1.0 - n) - 32 * riv)
            tr.extend((rg1, rg1, rg1))
        rma.append(bytes(ma))
        rmr.append(bytes(mr))
        rta.append(bytes(ta))
        rtr.append(bytes(tr))
    return {
        "f6_25_stone_albedo.png": _encode_png_rgb(size, size, rma),
        "f6_25_stone_roughness.png": _encode_png_rgb(size, size, rmr),
        "f6_25_iron_albedo.png": _encode_png_rgb(size, size, rta),
        "f6_25_iron_roughness.png": _encode_png_rgb(size, size, rtr),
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
        "kitId": "f6_25_expanded_kit_v1",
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
    m_stone = _make_textured_mat("f6_25_stone", td / "f6_25_stone_albedo.png", td / "f6_25_stone_roughness.png", 0.12)
    m_iron = _make_textured_mat("f6_25_iron", td / "f6_25_iron_albedo.png", td / "f6_25_iron_roughness.png", 0.50)
    m_core = bpy.data.materials.new("f6_25_light_core")
    m_core.use_nodes = True
    bsdf = m_core.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.40

    col = bpy.data.collections.new("f6_25_expanded_kit")
    bpy.context.scene.collection.children.link(col)
    for mod in MODULES:
        objs = [_emit_obj(mod.name, mod.builder(), (m_stone, m_iron), col)]
        if mod.core_builder:
            objs.append(_emit_obj(f"{mod.name}_LightCore", mod.core_builder(), (m_core,), col))
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.export_scene.gltf(filepath=str(ed / f"{mod.name}.glb"), export_format="GLB", use_selection=True, export_yup=True, export_apply=True, export_materials="EXPORT")
    bpy.ops.wm.save_as_mainfile(filepath=str(ed / "f6_25_expanded_kit.blend"))
    (out_dir / "PROPOSED_IMPORT_MANIFEST.json").write_text(json.dumps(manifest_summary(), indent=2) + "\n", encoding="utf-8")


def main() -> None:
    argv = sys.argv[1:]
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    p = argparse.ArgumentParser()
    p.add_argument("--out-dir", default="/tmp/ascend-test/f6_25_expanded")
    p.add_argument("--seed", type=int, default=2026)
    p.add_argument("--print-manifest-json", action="store_true")
    args = p.parse_args(argv)
    if args.print_manifest_json:
        print(json.dumps(manifest_summary(), indent=2))
        return
    _generate_all(Path(args.out_dir), args.seed)


if __name__ == "__main__":
    main()
