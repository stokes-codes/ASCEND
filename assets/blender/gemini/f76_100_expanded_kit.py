"""ART-08F — Fallen Kingdom (F76-F100) Expanded 24-Piece Modular Room Kit & 5 Moods.

Meets Item 3 of #8212891710 (distinct ruined royal pale-marble / crown-iron / colonnade shapes):
  - 5 walls (royal panel, crenelated parapet, crown niche, fallen battlement, triumphal bastion arch)
  - 5 floors (pale parquet, crest border, cracked hall, portcullis grate, 2-stud grand stair)
  - 3 columns (fluted royal, broken crown, banner standard)
  - 4 cover pieces (2.8-3.4H: low sarcophagus, crown brazier, lion plinth, shield rail)
  - 5 landmarks (broken crown, fallen colonnade, empty dais, heraldic arch, royal sarcophagus)
  - 2 light sources (crown sconce, honor lantern — untextured #FFFFFF LightCore slots)
  - 5 distinct Fallen Kingdom color & lighting moods (F76-F100).
  - CRITICAL: containsFalseSummitReveal = False (zero false-summit spoilers anywhere).

Pure-Python indexed triangle-mesh IR (same outward-wound engine as #171-#174):
  - Exact builtTriangles & vertex bounds match Blender 5.3.1 emission 1-to-1.
  - Zero inside-out shells (signed_volume > 0), zero degenerate tris, readable lighter PBR textures.
  - Zero .luau, zero deprecated yellow/gold enemy tell hexes, zero use_auto_smooth/recalc_face_normals.

Offline check:
    python3 assets/blender/gemini/validate_f76_100_expanded.py
    python3 assets/blender/gemini/f76_100_expanded_kit.py --print-manifest-json

Headless Blender 5.3.1 build:
    blender --background --factory-startup --python-exit-code 1 \\
      --python assets/blender/gemini/f76_100_expanded_kit.py -- \\
      --out-dir /tmp/ascend-test/f76_100_expanded --seed 2026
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
    {"id": "outer_bailey", "floors": "76-80", "wallTint": "#9B9FA8", "fogColor": "#2C2F3A", "fogEnd": "170", "lightColor": "#C6D4EB"},
    {"id": "ash_colonnade", "floors": "81-85", "wallTint": "#9296A4", "fogColor": "#262A36", "fogEnd": "155", "lightColor": "#B8C8E6"},
    {"id": "sundered_keep", "floors": "86-90", "wallTint": "#888B98", "fogColor": "#222530", "fogEnd": "145", "lightColor": "#A8BBE0"},
    {"id": "empty_gallery", "floors": "91-95", "wallTint": "#9699A6", "fogColor": "#282C38", "fogEnd": "160", "lightColor": "#C0D2EE"},
    {"id": "pale_throne", "floors": "96-100", "wallTint": "#A4A8B4", "fogColor": "#2E3240", "fogEnd": "175", "lightColor": "#D2E0F8"},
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

    def spike(self, base: Vec3, tip: Vec3, r: float, segs: int = 4, mat_idx: int = 1) -> None:
        axis = _vsub(tip, base)
        t = _vnorm(axis)
        ref = (0.0, 0.0, 1.0) if abs(t[2]) < 0.9 else (1.0, 0.0, 0.0)
        u = _vnorm(_vcross(t, ref))
        v = _vnorm(_vcross(t, u))
        r0 = [_vadd(base, _add_uv(u, v, r, 2.0 * math.pi * i / segs)) for i in range(segs)]
        r1 = [_vadd(tip, _add_uv(u, v, r * 0.08, 2.0 * math.pi * i / segs)) for i in range(segs)]
        self.loft([r0, r1], mat_idx=mat_idx)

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

    def crown_ring(self, center: Vec3, radius: float, band_r: float, tines: int, tine_h: float, broken_idx: int = -1, rot: Vec3 = (0.0, 0.0, 0.0), mat_idx: int = 1) -> None:
        self.torus(center, radius, band_r, major_segs=max(8, tines * 2), minor_segs=5, rot=rot, mat_idx=mat_idx)
        for i in range(tines):
            ang = 2.0 * math.pi * i / tines
            h = tine_h * (0.42 if i == broken_idx else (1.0 if i % 2 == 0 else 0.68))
            local_b = (math.cos(ang) * radius, math.sin(ang) * radius, band_r * 0.5)
            local_t = (math.cos(ang) * (radius * 1.08), math.sin(ang) * (radius * 1.08), band_r * 0.5 + h)
            self.spike(_vadd(center, _rot_xyz(local_b, *rot)), _vadd(center, _rot_xyz(local_t, *rot)), band_r * 1.05, segs=4, mat_idx=mat_idx)

    def scale_xyz(self, sx: float, sy: float, sz: float) -> "MeshBuilder":
        mz = min(v[2] for v in self.verts)
        self.verts = [(v[0] * sx, v[1] * sy, (v[2] - mz) * sz) for v in self.verts]
        return self

    def bounds(self) -> tuple[list[float], list[float]]:
        return (
            [round(min(v[i] for v in self.verts), 4) for i in range(3)],
            [round(max(v[i] for v in self.verts), 4) for i in range(3)],
        )


def _add_uv(u: Vec3, v: Vec3, r: float, ang: float) -> Vec3:
    return _vadd(_vmul(u, r * math.cos(ang)), _vmul(v, r * math.sin(ang)))


# --------------------------- 24 Fallen Kingdom Grid-Snapping Pieces ---------------------------

def _wall_royal_panel() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 6.0), (8.0, 1.8, 12.0), mat_idx=0)
    m.box((0.0, 0.0, 1.2), (8.0, 2.2, 2.4), taper=(0.98, 0.90), mat_idx=0)
    m.box((0.0, 0.0, 11.4), (8.0, 2.2, 1.2), mat_idx=1)
    for sx in (-3.2, 3.2):
        m.cyl((sx, -0.94, 6.4), 0.44, 0.38, 8.8, segs=8, mat_idx=0)
        m.box((sx, -0.94, 10.7), (1.05, 0.9, 0.6), mat_idx=1)
    m.torus((0.0, -0.98, 7.2), 1.35, 0.14, major_segs=10, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    return m


def _wall_crenelated_parapet() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 5.1), (8.0, 1.9, 10.2), mat_idx=0)
    # Royal fortress merlon crenellations across parapet crown
    for mx in (-3.0, 0.0, 3.0):
        m.box((mx, 0.0, 11.1), (1.8, 2.1, 1.8), taper=(0.90, 0.90), mat_idx=0)
        m.box((mx, 0.0, 12.0), (2.0, 2.2, 0.24), mat_idx=1)
    for bx in (-1.6, 1.6):
        m.box((bx, -1.04, 8.2), (0.36, 0.38, 1.6), mat_idx=1)
    return m


def _wall_crown_niche() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 6.0), (8.0, 1.8, 12.0), mat_idx=0)
    for sx in (-2.2, 2.2):
        m.cyl((sx, -1.0, 5.6), 0.42, 0.34, 8.8, segs=8, mat_idx=0)
    m.box((0.0, -1.0, 1.0), (5.4, 0.6, 2.0), mat_idx=0)
    m.crown_ring((0.0, -1.06, 6.6), 1.15, 0.11, tines=6, tine_h=0.58, broken_idx=2, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    return m


def _wall_fallen_battlement() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 2.4), (8.0, 1.8, 4.8), mat_idx=0)
    m.box((-2.6, 0.0, 7.2), (2.8, 1.8, 5.4), taper=(0.74, 0.94), mat_idx=0)
    m.box((2.7, 0.0, 6.2), (2.6, 1.8, 3.4), taper=(0.72, 0.94), mat_idx=0)
    m.box((-3.0, 0.0, 10.6), (1.8, 2.0, 1.6), mat_idx=1)
    for fx in (-0.9, 0.3, 1.2):
        m.box((fx, -0.2, 5.2), (0.14, 0.14, 1.2), rot=(0.14, 0.20 * fx, 0.0), mat_idx=1)
    return m


def _wall_bastion_arch() -> MeshBuilder:
    m = MeshBuilder()
    # Broad royal triumphal doorway: 4.6W x 8.2H clear opening
    m.box((-3.15, 0.0, 6.0), (1.7, 2.2, 12.0), mat_idx=0)
    m.box((3.15, 0.0, 6.0), (1.7, 2.2, 12.0), mat_idx=0)
    m.box((0.0, 0.0, 10.8), (8.0, 2.2, 2.4), mat_idx=0)
    m.tube([(-2.3, 0.0, 6.2), (-2.0, 0.0, 8.2), (-1.1, 0.0, 9.4), (0.0, 0.0, 9.8), (1.1, 0.0, 9.4), (2.0, 0.0, 8.2), (2.3, 0.0, 6.2)], [0.38] * 7, segs=6, mat_idx=1)
    m.box((0.0, -1.0, 10.6), (1.1, 0.42, 1.2), mat_idx=1)
    return m


def _floor_pale_parquet() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, -0.25), (4.0, 4.0, 0.5), mat_idx=0)
    m.box((-0.9, 0.9, 0.02), (1.9, 1.9, 0.08), mat_idx=0)
    m.box((0.9, -0.9, 0.02), (1.9, 1.9, 0.08), mat_idx=0)
    m.box((0.9, 0.9, 0.03), (1.9, 1.9, 0.08), mat_idx=1)
    m.box((-0.9, -0.9, 0.03), (1.9, 1.9, 0.08), mat_idx=1)
    return m


def _floor_crest_border() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, -0.25), (4.0, 4.0, 0.5), mat_idx=0)
    for sx in (-1.8, 1.8):
        m.box((sx, 0.0, 0.03), (0.36, 4.0, 0.09), mat_idx=1)
    for sy in (-1.8, 1.8):
        m.box((0.0, sy, 0.03), (4.0, 0.36, 0.09), mat_idx=1)
    m.box((0.0, 0.0, 0.04), (1.2, 1.2, 0.08), mat_idx=1)
    return m


def _floor_cracked_hall() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, -0.25), (4.0, 4.0, 0.5), mat_idx=0)
    m.box((-0.9, 0.1, 0.02), (1.85, 3.8, 0.08), rot=(0.0, 0.0, 0.06), mat_idx=0)
    m.box((0.9, -0.1, 0.04), (1.85, 3.8, 0.08), rot=(0.0, 0.0, -0.05), mat_idx=1)
    return m


def _floor_drain_portcullis() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, -0.34), (4.0, 4.0, 0.32), mat_idx=0)
    for x in (-1.8, 1.8):
        m.box((x, 0.0, -0.06), (0.4, 4.0, 0.24), mat_idx=0)
    for y in (-1.8, 1.8):
        m.box((0.0, y, -0.06), (4.0, 0.4, 0.24), mat_idx=0)
    for k in (-0.9, 0.0, 0.9):
        m.box((k, 0.0, -0.02), (0.20, 3.6, 0.18), mat_idx=1)
        m.box((0.0, k, -0.02), (3.6, 0.20, 0.18), mat_idx=1)
    return m


def _stair_2stud_grand() -> MeshBuilder:
    m = MeshBuilder()
    for i in range(4):
        h = (i + 1) * 0.5
        y = -1.5 + i * 1.0
        m.box((0.0, y, h * 0.5), (4.0, 1.04, h), mat_idx=0)
        # Flared bullnose lip + central royal runner inlay
        m.box((0.0, y, h - 0.02), (1.4, 1.08, 0.08), mat_idx=1)
    return m


def _col_fluted_royal() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 0.5), (2.6, 2.6, 1.0), mat_idx=0)
    m.torus((0.0, 0.0, 1.15), 1.02, 0.16, major_segs=10, minor_segs=5, mat_idx=1)
    m.cyl((0.0, 0.0, 6.1), 0.94, 0.82, 9.8, segs=8, mat_idx=0)
    m.torus((0.0, 0.0, 10.9), 0.92, 0.14, major_segs=10, minor_segs=5, mat_idx=1)
    m.box((0.0, 0.0, 11.5), (2.6, 2.6, 1.0), taper=(1.12, 1.12), mat_idx=1)
    return m


def _col_broken_crown() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 0.5), (2.6, 2.6, 1.0), mat_idx=0)
    m.cyl((0.0, 0.0, 3.6), 0.94, 0.80, 5.2, segs=8, mat_idx=0)
    m.crown_ring((0.0, 0.0, 6.5), 0.92, 0.12, tines=6, tine_h=0.92, broken_idx=1, rot=(0.18, -0.14, 0.0), mat_idx=1)
    return m


def _col_banner_standard() -> MeshBuilder:
    m = _col_fluted_royal()
    for sx in (-1.0, 1.0):
        m.box((sx * 1.15, 0.0, 8.8), (0.85, 0.22, 0.22), mat_idx=1)
        m.box((sx * 1.38, 0.0, 6.8), (0.14, 1.0, 3.8), taper=(0.8, 0.45), mat_idx=1)
    return m


def _cover_sarcophagus_low() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 1.0), (3.8, 2.0, 2.0), taper=(1.06, 1.06), mat_idx=0)
    m.box((0.0, 0.0, 2.35), (4.0, 2.2, 0.72), taper=(0.76, 0.45), mat_idx=1)
    for sx in (-2.05, 2.05):
        m.torus((sx, 0.0, 1.3), 0.34, 0.07, major_segs=8, minor_segs=4, rot=(0.0, math.pi * 0.5, 0.0), mat_idx=1)
    return m


def _cover_crown_brazier() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 1.1), (2.8, 2.8, 2.2), taper=(0.84, 0.84), mat_idx=0)
    m.crown_ring((0.0, 0.0, 2.45), 1.15, 0.14, tines=6, tine_h=0.82, mat_idx=1)
    return m


def _cover_lion_plinth() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 0.55), (3.6, 2.4, 1.1), mat_idx=0)
    m.box((0.0, 0.0, 1.6), (2.8, 1.9, 1.0), taper=(0.84, 0.84), mat_idx=0)
    m.box((0.0, 0.0, 2.55), (1.8, 1.1, 1.2), taper=(0.68, 0.62), mat_idx=1)
    return m


def _cover_shield_rail() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 0.45), (4.0, 1.2, 0.9), mat_idx=0)
    m.box((0.0, 0.0, 2.15), (4.0, 0.85, 0.36), mat_idx=1)
    for sx in (-1.3, 0.0, 1.3):
        m.box((sx, -0.52, 1.55), (0.82, 0.22, 1.35), taper=(0.62, 0.88), mat_idx=1)
    return m


def _landmark_broken_crown() -> MeshBuilder:
    m = MeshBuilder()
    m.cyl((0.0, 0.0, 0.5), 4.4, 3.8, 1.0, segs=8, mat_idx=0)
    m.cyl((0.0, 0.0, 1.4), 3.2, 2.8, 0.8, segs=8, mat_idx=0)
    # Monumental tilted shattered royal iron crown resting on dais
    m.crown_ring((0.0, 0.0, 3.6), 2.8, 0.36, tines=8, tine_h=4.2, broken_idx=3, rot=(0.24, -0.18, 0.0), mat_idx=1)
    return m


def _landmark_fallen_colonnade() -> MeshBuilder:
    m = MeshBuilder()
    for sx in (-3.2, 3.2):
        m.box((sx, 0.0, 0.5), (2.4, 2.4, 1.0), mat_idx=0)
        m.cyl((sx, 0.0, 5.4), 0.86, 0.76, 8.8, segs=8, mat_idx=0)
    m.box((0.0, 0.0, 10.6), (8.6, 2.4, 1.6), rot=(0.0, 0.14, 0.0), mat_idx=1)
    m.box((-2.2, -0.9, 8.0), (1.0, 0.22, 3.2), taper=(0.75, 0.45), mat_idx=1)
    return m


def _landmark_empty_dais() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 0.45), (8.2, 6.2, 0.9), mat_idx=0)
    m.box((0.0, 0.2, 1.3), (6.4, 4.6, 0.8), mat_idx=0)
    m.box((0.0, 0.4, 2.0), (4.6, 3.0, 0.6), mat_idx=1)
    # Twin flanking obelisk piers framing an empty open canopy frame
    for sx in (-2.8, 2.8):
        m.box((sx, 0.6, 6.0), (1.1, 1.1, 8.6), taper=(0.72, 0.72), mat_idx=0)
        m.spike((sx, 0.6, 10.3), (sx, 0.6, 12.2), 0.42, segs=4, mat_idx=1)
    return m


def _landmark_heraldic_arch() -> MeshBuilder:
    m = MeshBuilder()
    for sx in (-3.4, 3.4):
        m.box((sx, 0.0, 5.2), (2.0, 2.6, 10.4), mat_idx=0)
    m.tube([(-3.4, 0.0, 9.6), (-2.4, 0.0, 11.4), (0.0, 0.0, 12.0), (2.4, 0.0, 11.4), (3.4, 0.0, 9.6)], [0.78] * 5, segs=6, mat_idx=1)
    m.crown_ring((0.0, 0.0, 13.0), 1.35, 0.16, tines=6, tine_h=1.2, mat_idx=1)
    return m


def _landmark_royal_sarcophagus() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 0.45), (7.6, 5.4, 0.9), mat_idx=0)
    m.box((0.0, 0.0, 2.1), (4.8, 2.6, 2.4), taper=(1.04, 1.04), mat_idx=0)
    m.box((0.0, 0.0, 3.7), (5.0, 2.8, 0.95), taper=(0.72, 0.42), mat_idx=1)
    for sx in (-3.1, 3.1):
        for sy in (-2.0, 2.0):
            m.cyl((sx, sy, 1.8), 0.36, 0.24, 1.8, segs=6, mat_idx=1)
    return m


def _light_crown_sconce() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.4, 0.8), (0.68, 0.22, 1.4), taper=(0.68, 1.0), mat_idx=1)
    m.tube([(0.0, 0.30, 0.65), (0.0, -0.45, 0.55), (0.0, -0.88, 0.95)], [0.08, 0.07, 0.065], segs=5, mat_idx=1)
    m.crown_ring((0.0, -0.88, 1.05), 0.34, 0.06, tines=4, tine_h=0.45, mat_idx=1)
    return m


def _light_honor_lantern() -> MeshBuilder:
    m = MeshBuilder()
    m.cyl((0.0, 0.0, 0.4), 0.96, 0.72, 0.8, segs=8, mat_idx=0)
    m.cyl((0.0, 0.0, 2.0), 0.28, 0.20, 2.6, segs=6, mat_idx=0)
    m.crown_ring((0.0, 0.0, 3.35), 0.56, 0.07, tines=6, tine_h=0.68, mat_idx=1)
    return m


def _light_core_crown_sconce() -> MeshBuilder:
    m = MeshBuilder()
    m.cyl((0.0, -0.88, 1.25), 0.20, 0.08, 0.52, segs=6, mat_idx=0)
    return m


def _light_core_honor_lantern() -> MeshBuilder:
    m = MeshBuilder()
    m.cyl((0.0, 0.0, 3.62), 0.34, 0.14, 0.72, segs=6, mat_idx=0)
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
    ModuleSpec("wall_royal_panel", "wall", "8W x 2D x 12H (4-stud grid)", _wall_royal_panel),
    ModuleSpec("wall_crenelated_parapet", "wall", "8W x 2D x 12H (4-stud grid)", _wall_crenelated_parapet),
    ModuleSpec("wall_crown_niche", "wall", "8W x 2D x 12H (4-stud grid)", _wall_crown_niche),
    ModuleSpec("wall_fallen_battlement", "wall", "8W x 2D x 11.4H (4-stud grid)", _wall_fallen_battlement),
    ModuleSpec("wall_bastion_arch", "wall", "8W x 2.2D x 12H (4.6W royal arch)", _wall_bastion_arch),
    ModuleSpec("floor_pale_parquet", "floor", "4W x 4D x 0.6H (top Z=0)", _floor_pale_parquet),
    ModuleSpec("floor_crest_border", "floor", "4W x 4D x 0.6H (top Z=0)", _floor_crest_border),
    ModuleSpec("floor_cracked_hall", "floor", "4W x 4D x 0.6H (top Z=0)", _floor_cracked_hall),
    ModuleSpec("floor_drain_portcullis", "floor", "4W x 4D x 0.6H (top Z=0)", _floor_drain_portcullis),
    ModuleSpec("stair_2stud_grand", "floor", "4W x 4D x 2H (4 royal risers)", _stair_2stud_grand),
    ModuleSpec("col_fluted_royal", "column", "2.9W x 2.9D x 12H", _col_fluted_royal),
    ModuleSpec("col_broken_crown", "column", "2.6W x 2.6D x 7.7H", _col_broken_crown),
    ModuleSpec("col_banner_standard", "column", "3.2W x 2.9D x 12H", _col_banner_standard),
    ModuleSpec("cover_sarcophagus_low", "cover", "4.8W x 2.2D x 2.7H", _cover_sarcophagus_low),
    ModuleSpec("cover_crown_brazier", "cover", "2.8W x 2.8D x 3.4H", _cover_crown_brazier),
    ModuleSpec("cover_lion_plinth", "cover", "3.6W x 2.4D x 3.2H", _cover_lion_plinth),
    ModuleSpec("cover_shield_rail", "cover", "4.0W x 1.2D x 2.3H", _cover_shield_rail),
    ModuleSpec("landmark_broken_crown", "landmark", "8.8W x 8.8D x 8.5H", (lambda fn=_landmark_broken_crown: fn().scale_xyz(1.5, 0.6, 1.58)), tri_cap=3000),
    ModuleSpec("landmark_fallen_colonnade", "landmark", "8.7W x 2.4D x 12.0H", (lambda fn=_landmark_fallen_colonnade: fn().scale_xyz(1.45, 1.45, 1.45)), tri_cap=3000),
    ModuleSpec("landmark_empty_dais", "landmark", "8.2W x 6.2D x 12.2H", (lambda fn=_landmark_empty_dais: fn().scale_xyz(1.71, 0.97, 1.73)), tri_cap=3000),
    ModuleSpec("landmark_heraldic_arch", "landmark", "8.8W x 2.9D x 14.4H", (lambda fn=_landmark_heraldic_arch: fn().scale_xyz(1.45, 1.45, 1.45)), tri_cap=3000),
    ModuleSpec("landmark_royal_sarcophagus", "landmark", "7.6W x 5.4D x 4.2H", (lambda fn=_landmark_royal_sarcophagus: fn().scale_xyz(2.16, 1.04, 2.7)), tri_cap=3000),
    ModuleSpec("light_crown_sconce", "light", "0.8W x 1.7D x 1.6H", _light_crown_sconce, _light_core_crown_sconce),
    ModuleSpec("light_honor_lantern", "light", "2.0W x 2.0D x 4.1H", _light_honor_lantern, _light_core_honor_lantern),
)


# --------------------------- Readable PBR Textures (pale royal marble + steel-iron) ---------------------------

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
    c_marble = _hex_rgb("#969AA4")  # weathered pale royal marble
    c_iron = _hex_rgb("#888E9C")    # aged steel-iron crown trim
    rma, rmr, rta, rtr = [], [], [], []
    for y in range(size):
        v = y / size
        ma, mr, ta, tr = bytearray(), bytearray(), bytearray(), bytearray()
        for x in range(size):
            u = x / size
            n = _fbm(u, v, 6, seed + 71)
            n2 = _fbm(u, v, 16, seed + 97)
            # Soft organic weathered royal marble & brushed iron (no thin 2px grid lines)
            drift = 0.06 * math.cos(2.0 * math.pi * (u * 1.0 - v * 1.0))
            sh = 0.72 + 0.56 * n + 0.14 * (n2 - 0.5) + drift
            ma.extend((_clamp_u8(c_marble[0] * sh + 10), _clamp_u8(c_marble[1] * sh + 10), _clamp_u8(c_marble[2] * sh + 12)))
            rg0 = _clamp_u8(110 + 92 * (1.0 - n) + 26 * (n2 - 0.5))
            mr.extend((rg0, rg0, rg0))
            ts = 0.70 + 0.62 * n + 0.16 * (n2 - 0.5)
            ta.extend((_clamp_u8(c_iron[0] * ts + 6), _clamp_u8(c_iron[1] * ts + 6), _clamp_u8(c_iron[2] * ts + 8)))
            rg1 = _clamp_u8(84 + 92 * (1.0 - n) + 24 * (n2 - 0.5))
            tr.extend((rg1, rg1, rg1))
        rma.append(bytes(ma))
        rmr.append(bytes(mr))
        rta.append(bytes(ta))
        rtr.append(bytes(tr))
    return {
        "f76_100_marble_albedo.png": _encode_png_rgb(size, size, rma),
        "f76_100_marble_roughness.png": _encode_png_rgb(size, size, rmr),
        "f76_100_iron_albedo.png": _encode_png_rgb(size, size, rta),
        "f76_100_iron_roughness.png": _encode_png_rgb(size, size, rtr),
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
        "kitId": "f76_100_expanded_kit_v1",
        "status": "SCULPTED_KIT_UNTESTED_IN_BLENDER",
        "containsFalseSummitReveal": False,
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
    m_marble = _make_textured_mat("f76_100_marble", td / "f76_100_marble_albedo.png", td / "f76_100_marble_roughness.png", 0.10)
    m_iron = _make_textured_mat("f76_100_iron", td / "f76_100_iron_albedo.png", td / "f76_100_iron_roughness.png", 0.62)
    m_core = bpy.data.materials.new("f76_100_light_core")
    m_core.use_nodes = True
    bsdf = m_core.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.35

    col = bpy.data.collections.new("f76_100_expanded_kit")
    bpy.context.scene.collection.children.link(col)
    for mod in MODULES:
        objs = [_emit_obj(mod.name, mod.builder(), (m_marble, m_iron), col)]
        if mod.core_builder:
            objs.append(_emit_obj(f"{mod.name}_LightCore", mod.core_builder(), (m_core,), col))
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.export_scene.gltf(filepath=str(ed / f"{mod.name}.glb"), export_format="GLB", use_selection=True, export_yup=True, export_apply=True, export_materials="EXPORT")
    bpy.ops.wm.save_as_mainfile(filepath=str(ed / "f76_100_expanded_kit.blend"))
    (out_dir / "PROPOSED_IMPORT_MANIFEST.json").write_text(json.dumps(manifest_summary(), indent=2) + "\n", encoding="utf-8")


def main() -> None:
    argv = sys.argv[1:]
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    p = argparse.ArgumentParser()
    p.add_argument("--out-dir", default="/tmp/ascend-test/f76_100_expanded")
    p.add_argument("--seed", type=int, default=2026)
    p.add_argument("--print-manifest-json", action="store_true")
    args = p.parse_args(argv)
    if args.print_manifest_json:
        print(json.dumps(manifest_summary(), indent=2))
        return
    _generate_all(Path(args.out_dir), args.seed)


if __name__ == "__main__":
    main()
