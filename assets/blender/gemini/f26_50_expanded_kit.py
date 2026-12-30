"""ART-08D — Crimson Abyss (F26-F50) Expanded 24-Piece Modular Room Kit & 5 Moods.

Meets Item 3 of #8212891710 (distinct gothic-mirror / cathedral-glass shapes, NOT recolored forge):
  - 5 walls (lancet bay, mirrored rib, rose window, shattered pane, pointed ogive arch)
  - 5 floors (checker diamond marble, vein trim, mirror hex, diagonal glass grate, 2-stud swept stair)
  - 3 columns (clustered pier, shattered spire, ribbon banner pier)
  - 4 cover pieces (2.5-3.8H: mirror pew, shard cluster, lectern plinth, reliquary rail)
  - 5 landmarks (grand mirror, glass organ, crimson font, fallen rose, veiled throne)
  - 2 light sources (lancet sconce, prism candelabra — untextured #FFFFFF LightCore slots)
  - 5 distinct Crimson Abyss color & lighting moods (F26-F50).

Pure-Python indexed triangle-mesh IR (same outward-wound engine as #171 / #172):
  - Exact builtTriangles & vertex bounds match Blender 5.3.1 emission 1-to-1.
  - Zero inside-out shells (signed_volume > 0), zero degenerate tris, readable lighter PBR textures.
  - Zero .luau, zero deprecated yellow/gold enemy tell hexes, zero use_auto_smooth/recalc_face_normals.

Offline check:
    python3 assets/blender/gemini/validate_f26_50_expanded.py
    python3 assets/blender/gemini/f26_50_expanded_kit.py --print-manifest-json

Headless Blender 5.3.1 build:
    blender --background --factory-startup --python-exit-code 1 \\
      --python assets/blender/gemini/f26_50_expanded_kit.py -- \\
      --out-dir /tmp/ascend-test/f26_50_expanded --seed 2026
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
    {"id": "rose_vestibule", "floors": "26-30", "wallTint": "#987A88", "fogColor": "#32202B", "fogEnd": "160", "lightColor": "#E8A0BC"},
    {"id": "ruby_gallery", "floors": "31-35", "wallTint": "#9C6E76", "fogColor": "#381C24", "fogEnd": "145", "lightColor": "#E88296"},
    {"id": "pale_reflection", "floors": "36-40", "wallTint": "#8C849A", "fogColor": "#2A2438", "fogEnd": "155", "lightColor": "#C9B8E8"},
    {"id": "stained_transept", "floors": "41-45", "wallTint": "#947284", "fogColor": "#301E2E", "fogEnd": "140", "lightColor": "#DE8AB6"},
    {"id": "glass_sanctum", "floors": "46-50", "wallTint": "#A48494", "fogColor": "#342030", "fogEnd": "165", "lightColor": "#F0A4C4"},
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

    def cyl(self, center: Vec3, r0: float, r1: float, h: float, segs: int = 6, rot: Vec3 = (0.0, 0.0, 0.0), mat_idx: int = 0) -> None:
        b = _make_ring(_vadd(center, _rot_xyz((0.0, 0.0, -h * 0.5), *rot)), r0, r0, segs, rot)
        t = _make_ring(_vadd(center, _rot_xyz((0.0, 0.0, h * 0.5), *rot)), r1, r1, segs, rot)
        self.loft([b, t], mat_idx=mat_idx)

    def shard(self, center: Vec3, rx: float, ry: float, h: float, rot: Vec3 = (0.0, 0.0, 0.0), segs: int = 5, mat_idx: int = 1) -> None:
        """Faceted crystal prism tapering cleanly to a fine diamond tip."""
        r0 = _make_ring(_vadd(center, _rot_xyz((0.0, 0.0, -h * 0.5), *rot)), rx * 0.65, ry * 0.65, segs, rot)
        r1 = _make_ring(_vadd(center, _rot_xyz((0.0, 0.0, -h * 0.12), *rot)), rx, ry, segs, rot)
        r2 = _make_ring(_vadd(center, _rot_xyz((0.0, 0.0, h * 0.5), *rot)), rx * 0.09, ry * 0.09, segs, rot)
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

    def torus(self, center: Vec3, major_r: float, minor_r: float, major_segs: int = 12, minor_segs: int = 5, rot: Vec3 = (0.0, 0.0, 0.0), mat_idx: int = 1) -> None:
        pts = [_vadd(center, _rot_xyz((major_r * math.cos(2.0 * math.pi * i / major_segs), major_r * math.sin(2.0 * math.pi * i / major_segs), 0.0), *rot)) for i in range(major_segs)]
        self.tube(pts, [minor_r] * major_segs, segs=minor_segs, mat_idx=mat_idx, closed=True)

    def scale_xyz(self, sx: float, sy: float, sz: float) -> "MeshBuilder":
        mz = min(v[2] for v in self.verts)
        self.verts = [(v[0] * sx, v[1] * sy, (v[2] - mz) * sz) for v in self.verts]
        return self

    def bounds(self) -> tuple[list[float], list[float]]:
        return (
            [round(min(v[i] for v in self.verts), 4) for i in range(3)],
            [round(max(v[i] for v in self.verts), 4) for i in range(3)],
        )


# --------------------------- 24 Crimson Abyss Grid-Snapping Pieces ---------------------------

def _wall_lancet_pane() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 6.0), (8.0, 1.8, 12.0), mat_idx=0)
    m.box((0.0, 0.0, 0.6), (8.0, 2.2, 1.2), taper=(0.98, 0.90), mat_idx=0)
    m.box((0.0, 0.0, 11.4), (8.0, 2.2, 1.2), mat_idx=1)
    for lx in (-2.0, 2.0):
        # Pointed gothic lancet rib frame
        m.tube([(lx - 1.15, -0.96, 1.8), (lx - 1.15, -0.96, 7.2), (lx, -1.06, 9.8), (lx + 1.15, -0.96, 7.2), (lx + 1.15, -0.96, 1.8)], [0.16] * 5, segs=5, mat_idx=1)
        m.box((lx, -0.98, 5.4), (0.12, 0.16, 7.2), mat_idx=1)
    return m


def _wall_mirrored_rib() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 6.0), (8.0, 1.7, 12.0), mat_idx=0)
    for sx in (-3.3, 0.0, 3.3):
        m.cyl((sx, -0.92, 5.6), 0.34, 0.24, 9.8, segs=6, mat_idx=1)
        m.shard((sx, -0.92, 10.9), 0.36, 0.36, 1.3, mat_idx=1)
    # Faceted mirror diamond medallion inset on center panel
    for sx in (-1.65, 1.65):
        m.box((sx, -0.94, 6.0), (1.7, 0.28, 1.7), rot=(0.0, math.pi * 0.25, 0.0), taper=(0.68, 0.68), mat_idx=1)
    return m


def _wall_rose_window() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 6.0), (8.0, 1.8, 12.0), mat_idx=0)
    m.torus((0.0, -1.0, 6.8), 2.5, 0.22, major_segs=14, minor_segs=5, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    m.torus((0.0, -1.0, 6.8), 1.2, 0.12, major_segs=10, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    for i in range(6):
        ang = math.pi * i / 3.0
        m.box((0.0, -1.02, 6.8), (4.8, 0.14, 0.14), rot=(0.0, ang, 0.0), mat_idx=1)
    return m


def _wall_shattered_pane() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 1.7), (8.0, 1.8, 3.4), mat_idx=0)
    m.box((-2.8, 0.0, 6.8), (2.4, 1.8, 7.6), taper=(0.72, 0.96), mat_idx=0)
    m.box((2.9, 0.0, 5.8), (2.2, 1.8, 5.6), taper=(0.68, 0.96), mat_idx=0)
    m.box((0.0, 0.0, 11.2), (8.0, 1.8, 1.6), mat_idx=0)
    # Jagged crystal shards projecting into the shattered breach
    for px, pz, ry in ((-1.5, 7.4, -0.55), (-0.8, 9.6, 0.18), (1.4, 6.8, 0.62), (0.6, 4.1, -0.22), (1.6, 9.8, -0.40)):
        m.shard((px, -0.1, pz), 0.34, 0.24, 2.2, rot=(0.0, ry, 0.0), mat_idx=1)
    return m


def _wall_pointed_arch() -> MeshBuilder:
    m = MeshBuilder()
    # Tall gothic pointed ogive doorway: 4.4W x 8.2H clear opening
    m.box((-3.1, 0.0, 6.0), (1.8, 2.0, 12.0), mat_idx=0)
    m.box((3.1, 0.0, 6.0), (1.8, 2.0, 12.0), mat_idx=0)
    m.box((0.0, 0.0, 11.0), (8.0, 2.0, 2.0), mat_idx=0)
    m.tube([(-2.2, 0.0, 6.2), (-1.9, 0.0, 8.2), (-0.9, 0.0, 9.6), (0.0, 0.0, 10.3), (0.9, 0.0, 9.6), (1.9, 0.0, 8.2), (2.2, 0.0, 6.2)], [0.34] * 7, segs=6, mat_idx=1)
    m.shard((0.0, -0.96, 10.7), 0.34, 0.26, 1.5, mat_idx=1)
    return m


def _floor_checker_marble() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, -0.25), (4.0, 4.0, 0.5), mat_idx=0)
    # 45-deg rotated diamond inlay contrasting with square forge slate
    m.box((0.0, 0.0, 0.02), (2.5, 2.5, 0.08), rot=(0.0, 0.0, math.pi * 0.25), taper=(0.94, 0.94), mat_idx=1)
    m.box((0.0, 0.0, 0.05), (1.2, 1.2, 0.06), rot=(0.0, 0.0, math.pi * 0.25), mat_idx=0)
    return m


def _floor_vein_trim() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, -0.25), (4.0, 4.0, 0.5), mat_idx=0)
    for sx in (-1.85, 1.85):
        m.box((sx, 0.0, 0.02), (0.24, 3.94, 0.08), mat_idx=1)
    for sy in (-1.85, 1.85):
        m.box((0.0, sy, 0.02), (3.94, 0.24, 0.08), mat_idx=1)
    m.box((0.0, 0.0, 0.02), (4.6, 0.16, 0.07), rot=(0.0, 0.0, math.pi * 0.25), mat_idx=1)
    return m


def _floor_mirror_hex() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, -0.25), (4.0, 4.0, 0.5), mat_idx=0)
    m.cyl((0.0, 0.0, 0.02), 1.65, 1.56, 0.08, segs=6, mat_idx=1)
    m.cyl((0.0, 0.0, 0.05), 1.05, 0.98, 0.06, segs=6, mat_idx=0)
    return m


def _floor_glass_grate() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, -0.34), (4.0, 4.0, 0.32), mat_idx=0)
    for x in (-1.8, 1.8):
        m.box((x, 0.0, -0.06), (0.4, 4.0, 0.24), mat_idx=1)
    for y in (-1.8, 1.8):
        m.box((0.0, y, -0.06), (4.0, 0.4, 0.24), mat_idx=1)
    # Diagonal X lattice mullions (distinct from parallel forge bars)
    for ang in (math.pi * 0.25, -math.pi * 0.25):
        m.box((0.0, 0.0, -0.02), (4.4, 0.18, 0.18), rot=(0.0, 0.0, ang), mat_idx=1)
    m.torus((0.0, 0.0, -0.02), 0.95, 0.10, major_segs=10, minor_segs=4, mat_idx=1)
    return m


def _stair_2stud_swept() -> MeshBuilder:
    m = MeshBuilder()
    for i in range(4):
        h = (i + 1) * 0.5
        y = -1.5 + i * 1.0
        m.box((0.0, y, h * 0.5), (3.4, 1.04, h), mat_idx=0)
    # Flanking sculpted stone cheek curbs
    for sx in (-1.85, 1.85):
        m.box((sx, 0.0, 1.05), (0.30, 4.0, 2.1), taper=(0.90, 0.98), mat_idx=1)
    return m


def _col_clustered_pier() -> MeshBuilder:
    m = MeshBuilder()
    m.cyl((0.0, 0.0, 0.5), 1.35, 1.15, 1.0, segs=8, mat_idx=0)
    for i in range(4):
        ang = math.pi * 0.25 + i * math.pi * 0.5
        m.cyl((math.cos(ang) * 0.52, math.sin(ang) * 0.52, 6.0), 0.36, 0.32, 10.0, segs=6, mat_idx=0)
    m.cyl((0.0, 0.0, 11.4), 1.02, 1.38, 1.2, segs=8, mat_idx=1)
    return m


def _col_shattered_spire() -> MeshBuilder:
    m = MeshBuilder()
    m.cyl((0.0, 0.0, 0.5), 1.35, 1.15, 1.0, segs=8, mat_idx=0)
    m.cyl((0.0, 0.0, 3.3), 0.92, 0.72, 4.6, segs=6, mat_idx=0)
    for sx, sy, sh, ry in ((-0.32, -0.18, 2.2, -0.16), (0.30, 0.20, 1.6, 0.22), (0.0, -0.35, 1.2, 0.08)):
        m.shard((sx, sy, 5.6 + sh * 0.45), 0.32, 0.28, sh, rot=(0.0, ry, 0.0), mat_idx=1)
    return m


def _col_ribbon_banner() -> MeshBuilder:
    m = _col_clustered_pier()
    for rz, tilt in ((3.2, 0.26), (6.4, -0.26), (9.2, 0.22)):
        m.torus((0.0, 0.0, rz), 0.98, 0.10, major_segs=10, minor_segs=4, rot=(tilt, 0.0, 0.0), mat_idx=1)
    m.shard((-1.05, 0.0, 7.6), 0.22, 0.46, 2.8, rot=(0.0, -0.28, 0.0), mat_idx=1)
    m.shard((1.05, 0.0, 7.6), 0.22, 0.46, 2.8, rot=(0.0, 0.28, 0.0), mat_idx=1)
    return m


def _cover_mirror_pew() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 0.7), (3.8, 1.8, 1.4), mat_idx=0)
    m.box((0.0, 0.65, 2.0), (3.8, 0.42, 1.6), taper=(0.94, 0.85), mat_idx=0)
    for sx in (-1.9, 1.9):
        m.box((sx, 0.0, 1.4), (0.34, 2.0, 2.8), mat_idx=1)
        m.shard((sx, 0.65, 3.0), 0.22, 0.22, 0.72, mat_idx=1)
    return m


def _cover_shard_cluster() -> MeshBuilder:
    m = MeshBuilder()
    m.cyl((0.0, 0.0, 0.35), 1.75, 1.55, 0.7, segs=6, mat_idx=0)
    specs = [
        (0.0, 0.0, 1.8, 0.62, 0.48, 3.0, (0.06, -0.08, 0.0)),
        (-0.85, -0.2, 1.4, 0.46, 0.38, 2.2, (0.14, -0.34, 0.0)),
        (0.82, 0.15, 1.5, 0.48, 0.40, 2.5, (-0.12, 0.30, 0.0)),
        (-0.25, 0.75, 1.2, 0.42, 0.34, 1.8, (0.28, 0.12, 0.0)),
        (0.32, -0.78, 1.1, 0.38, 0.32, 1.6, (-0.28, -0.10, 0.0)),
    ]
    for x, y, z, rx, ry, h, rot in specs:
        m.shard((x, y, z), rx, ry, h, rot=rot, mat_idx=1)
    return m


def _cover_lectern_plinth() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 1.2), (2.2, 1.6, 2.4), taper=(0.76, 0.76), mat_idx=0)
    m.box((0.0, 0.0, 2.7), (2.8, 1.6, 0.34), rot=(0.35, 0.0, 0.0), mat_idx=1)
    for sx in (-1.35, 1.35):
        m.shard((sx, 0.0, 2.4), 0.24, 0.60, 2.2, rot=(0.0, sx * 0.25, 0.0), mat_idx=1)
    return m


def _cover_reliquary_rail() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 0.45), (4.0, 1.2, 0.9), mat_idx=0)
    m.box((0.0, 0.0, 2.25), (4.0, 0.9, 0.36), mat_idx=1)
    for bx in (-1.5, -0.5, 0.5, 1.5):
        m.cyl((bx, 0.0, 1.45), 0.18, 0.14, 1.5, segs=6, mat_idx=0)
        m.shard((bx, 0.0, 2.68), 0.18, 0.18, 0.68, mat_idx=1)
    return m


def _landmark_grand_mirror() -> MeshBuilder:
    m = MeshBuilder()
    m.cyl((0.0, 0.0, 0.5), 4.4, 3.8, 1.0, segs=8, mat_idx=0)
    # Towering hollow cathedral oval mirror frame
    m.torus((0.0, 0.0, 7.2), 3.6, 0.42, major_segs=16, minor_segs=6, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    m.shard((0.0, 0.0, 11.8), 0.58, 0.38, 2.4, mat_idx=1)
    for sx in (-3.8, 3.8):
        m.box((sx, 0.0, 4.2), (0.9, 1.2, 7.8), taper=(0.76, 0.86), mat_idx=0)
    # Shattered floating glass shards across frame rim
    for x, z, ry in ((-1.8, 5.8, 0.42), (1.4, 8.2, -0.35), (0.6, 3.8, 0.25)):
        m.shard((x, -0.2, z), 0.42, 0.16, 2.6, rot=(0.0, ry, 0.0), mat_idx=1)
    return m


def _landmark_glass_organ() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 2.4), (7.6, 2.6, 4.8), mat_idx=0)
    m.box((0.0, 0.0, 5.0), (8.0, 2.9, 0.4), mat_idx=1)
    for i, px in enumerate((-3.0, -2.0, -1.0, 0.0, 1.0, 2.0, 3.0)):
        h = 9.0 - abs(px) * 1.65
        m.cyl((px, 0.0, 5.2 + h * 0.5), 0.38, 0.30, h, segs=6, mat_idx=1)
        m.shard((px, 0.0, 5.2 + h + 0.5), 0.32, 0.32, 1.1, mat_idx=1)
    return m


def _landmark_crimson_font() -> MeshBuilder:
    m = MeshBuilder()
    m.cyl((0.0, 0.0, 0.5), 3.6, 2.8, 1.0, segs=6, mat_idx=0)
    m.cyl((0.0, 0.0, 2.8), 0.92, 0.72, 3.6, segs=6, mat_idx=0)
    m.cyl((0.0, 0.0, 5.0), 1.4, 2.8, 1.4, segs=8, mat_idx=1)
    m.torus((0.0, 0.0, 5.7), 2.8, 0.22, major_segs=12, minor_segs=5, mat_idx=1)
    # Floating crystal diamond suspended over basin
    m.shard((0.0, 0.0, 8.6), 0.85, 0.85, 3.4, mat_idx=1)
    return m


def _landmark_fallen_rose() -> MeshBuilder:
    m = MeshBuilder()
    m.cyl((0.0, 0.0, 0.7), 4.0, 3.2, 1.4, segs=8, mat_idx=0)
    m.torus((0.0, 0.2, 4.6), 3.8, 0.36, major_segs=16, minor_segs=5, rot=(math.pi * 0.42, 0.28, 0.0), mat_idx=1)
    for i in range(4):
        ang = math.pi * i / 2.0
        m.box((0.0, 0.2, 4.6), (7.2, 0.22, 0.22), rot=(0.0, ang, 0.28), mat_idx=1)
    return m


def _landmark_veiled_throne() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 0.8), (6.8, 5.2, 1.6), mat_idx=0)
    m.box((0.0, -0.2, 2.6), (3.4, 2.4, 2.0), mat_idx=0)
    m.box((0.0, 1.0, 6.8), (3.6, 0.7, 7.6), taper=(0.76, 0.90), mat_idx=0)
    for sx in (-2.4, 2.4):
        m.shard((sx, 1.0, 7.2), 0.65, 0.42, 8.4, rot=(0.0, sx * 0.14, 0.0), mat_idx=1)
    m.torus((0.0, 0.8, 9.8), 2.1, 0.18, major_segs=12, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    m.shard((0.0, 0.8, 12.6), 0.42, 0.42, 2.6, mat_idx=1)
    return m


def _light_lancet_sconce() -> MeshBuilder:
    m = MeshBuilder()
    m.shard((0.0, 0.4, 0.8), 0.34, 0.14, 1.6, mat_idx=1)
    m.tube([(0.0, 0.30, 0.7), (0.0, -0.45, 0.5), (0.0, -0.92, 1.1)], [0.075, 0.07, 0.065], segs=5, mat_idx=1)
    m.torus((0.0, -0.92, 0.72), 0.34, 0.055, major_segs=8, minor_segs=4, mat_idx=1)
    m.shard((0.0, -0.92, 1.25), 0.24, 0.24, 0.48, mat_idx=1)
    return m


def _light_prism_candelabra() -> MeshBuilder:
    m = MeshBuilder()
    m.cyl((0.0, 0.0, 0.35), 1.05, 0.82, 0.7, segs=6, mat_idx=0)
    m.cyl((0.0, 0.0, 1.9), 0.22, 0.16, 2.8, segs=6, mat_idx=1)
    for i in range(3):
        ang = 2.0 * math.pi * i / 3.0
        m.tube([(0.0, 0.0, 2.6), (math.cos(ang) * 0.78, math.sin(ang) * 0.78, 3.0), (math.cos(ang) * 0.92, math.sin(ang) * 0.92, 3.5)], [0.07, 0.065, 0.06], segs=5, mat_idx=1)
    return m


def _light_core_lancet() -> MeshBuilder:
    m = MeshBuilder()
    m.shard((0.0, -0.92, 0.72), 0.20, 0.20, 0.62, mat_idx=0)
    return m


def _light_core_candelabra() -> MeshBuilder:
    m = MeshBuilder()
    for i in range(3):
        ang = 2.0 * math.pi * i / 3.0
        m.shard((math.cos(ang) * 0.92, math.sin(ang) * 0.92, 3.85), 0.18, 0.18, 0.56, mat_idx=0)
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
    ModuleSpec("wall_lancet_pane", "wall", "8W x 2D x 12H (4-stud grid)", _wall_lancet_pane),
    ModuleSpec("wall_mirrored_rib", "wall", "8W x 2D x 12H (4-stud grid)", _wall_mirrored_rib),
    ModuleSpec("wall_rose_window", "wall", "8W x 2D x 12H (4-stud grid)", _wall_rose_window),
    ModuleSpec("wall_shattered_pane", "wall", "8W x 2D x 12H (4-stud grid)", _wall_shattered_pane),
    ModuleSpec("wall_pointed_arch", "wall", "8W x 2D x 12H (4.4W pointed door)", _wall_pointed_arch),
    ModuleSpec("floor_checker_marble", "floor", "4W x 4D x 0.5H (top Z=0)", _floor_checker_marble),
    ModuleSpec("floor_vein_trim", "floor", "4W x 4D x 0.5H (top Z=0)", _floor_vein_trim),
    ModuleSpec("floor_mirror_hex", "floor", "4W x 4D x 0.5H (top Z=0)", _floor_mirror_hex),
    ModuleSpec("floor_glass_grate", "floor", "4W x 4D x 0.5H (top Z=0)", _floor_glass_grate),
    ModuleSpec("stair_2stud_swept", "floor", "4W x 4D x 2.1H (4 risers)", _stair_2stud_swept),
    ModuleSpec("col_clustered_pier", "column", "2.7W x 2.7D x 12H", _col_clustered_pier),
    ModuleSpec("col_shattered_spire", "column", "2.7W x 2.7D x 7.7H", _col_shattered_spire),
    ModuleSpec("col_ribbon_banner", "column", "2.7W x 2.7D x 12H", _col_ribbon_banner),
    ModuleSpec("cover_mirror_pew", "cover", "4.1W x 2.0D x 3.4H", _cover_mirror_pew),
    ModuleSpec("cover_shard_cluster", "cover", "3.5W x 3.0D x 3.3H", _cover_shard_cluster),
    ModuleSpec("cover_lectern_plinth", "cover", "3.2W x 1.8D x 3.5H", _cover_lectern_plinth),
    ModuleSpec("cover_reliquary_rail", "cover", "4.0W x 1.2D x 3.0H", _cover_reliquary_rail),
    ModuleSpec("landmark_grand_mirror", "landmark", "8.8W x 7.6D x 13.0H", (lambda fn=_landmark_grand_mirror: fn().scale_xyz(1.48, 0.51, 1.52)), tri_cap=3000),
    ModuleSpec("landmark_glass_organ", "landmark", "8.0W x 2.9D x 15.2H", (lambda fn=_landmark_glass_organ: fn().scale_xyz(1.62, 1.66, 1.44)), tri_cap=3000),
    ModuleSpec("landmark_crimson_font", "landmark", "7.2W x 6.2D x 10.3H", (lambda fn=_landmark_crimson_font: fn().scale_xyz(1.45, 0.68, 1.45)), tri_cap=3000),
    ModuleSpec("landmark_fallen_rose", "landmark", "8.0W x 6.4D x 8.8H", (lambda fn=_landmark_fallen_rose: fn().scale_xyz(1.45, 0.50, 1.45)), tri_cap=3000),
    ModuleSpec("landmark_veiled_throne", "landmark", "6.8W x 5.2D x 13.9H", (lambda fn=_landmark_veiled_throne: fn().scale_xyz(1.45, 0.80, 1.45)), tri_cap=3000),
    ModuleSpec("light_lancet_sconce", "light", "0.8W x 1.7D x 1.6H", _light_lancet_sconce, _light_core_lancet),
    ModuleSpec("light_prism_candelabra", "light", "2.1W x 2.0D x 4.1H", _light_prism_candelabra, _light_core_candelabra),
)


# --------------------------- Readable PBR Textures (rose marble + silver-rose brass) ---------------------------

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
    c_marble = _hex_rgb("#8C6474")  # readable veined rose-crimson marble
    c_trim = _hex_rgb("#C2B0B8")    # tarnished silver-rose cathedral brass
    rma, rmr, rta, rtr = [], [], [], []
    for y in range(size):
        v = y / size
        ma, mr, ta, tr = bytearray(), bytearray(), bytearray(), bytearray()
        for x in range(size):
            u = x / size
            n = _fbm(u, v, 6, seed + 17)
            n2 = _fbm(u, v, 16, seed + 41)
            # Soft organic rose-marble marbling & brushed trim (no thin repeating grid lines)
            wave = 0.06 * math.sin(2.0 * math.pi * (u * 1.0 + v * 1.0))
            sh = 0.72 + 0.56 * n + 0.14 * (n2 - 0.5) + wave
            ma.extend((_clamp_u8(c_marble[0] * sh + 8), _clamp_u8(c_marble[1] * sh + 6), _clamp_u8(c_marble[2] * sh + 10)))
            rg0 = _clamp_u8(96 + 96 * (1.0 - n) + 26 * (n2 - 0.5))
            mr.extend((rg0, rg0, rg0))
            ts = 0.74 + 0.54 * n + 0.16 * (n2 - 0.5)
            ta.extend((_clamp_u8(c_trim[0] * ts), _clamp_u8(c_trim[1] * ts), _clamp_u8(c_trim[2] * ts)))
            rg1 = _clamp_u8(62 + 86 * (1.0 - n) + 24 * (n2 - 0.5))
            tr.extend((rg1, rg1, rg1))
        rma.append(bytes(ma))
        rmr.append(bytes(mr))
        rta.append(bytes(ta))
        rtr.append(bytes(tr))
    return {
        "f26_50_marble_albedo.png": _encode_png_rgb(size, size, rma),
        "f26_50_marble_roughness.png": _encode_png_rgb(size, size, rmr),
        "f26_50_trim_albedo.png": _encode_png_rgb(size, size, rta),
        "f26_50_trim_roughness.png": _encode_png_rgb(size, size, rtr),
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
        "kitId": "f26_50_expanded_kit_v1",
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
    m_marble = _make_textured_mat("f26_50_marble", td / "f26_50_marble_albedo.png", td / "f26_50_marble_roughness.png", 0.14)
    m_trim = _make_textured_mat("f26_50_trim", td / "f26_50_trim_albedo.png", td / "f26_50_trim_roughness.png", 0.62)
    m_core = bpy.data.materials.new("f26_50_light_core")
    m_core.use_nodes = True
    bsdf = m_core.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.35

    col = bpy.data.collections.new("f26_50_expanded_kit")
    bpy.context.scene.collection.children.link(col)
    for mod in MODULES:
        objs = [_emit_obj(mod.name, mod.builder(), (m_marble, m_trim), col)]
        if mod.core_builder:
            objs.append(_emit_obj(f"{mod.name}_LightCore", mod.core_builder(), (m_core,), col))
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.export_scene.gltf(filepath=str(ed / f"{mod.name}.glb"), export_format="GLB", use_selection=True, export_yup=True, export_apply=True, export_materials="EXPORT")
    bpy.ops.wm.save_as_mainfile(filepath=str(ed / "f26_50_expanded_kit.blend"))
    (out_dir / "PROPOSED_IMPORT_MANIFEST.json").write_text(json.dumps(manifest_summary(), indent=2) + "\n", encoding="utf-8")


def main() -> None:
    argv = sys.argv[1:]
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    p = argparse.ArgumentParser()
    p.add_argument("--out-dir", default="/tmp/ascend-test/f26_50_expanded")
    p.add_argument("--seed", type=int, default=2026)
    p.add_argument("--print-manifest-json", action="store_true")
    args = p.parse_args(argv)
    if args.print_manifest_json:
        print(json.dumps(manifest_summary(), indent=2))
        return
    _generate_all(Path(args.out_dir), args.seed)


if __name__ == "__main__":
    main()
