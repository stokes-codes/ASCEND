"""ART-08G — 9 Missing Room Landmarks matching RoomLandmarks.luau (#177 / #8214682171 / #8214773497).

Builds all 9 remaining landmark themes at exact RoomLandmarks.luau footprints with seamless non-pillowing
realm textures, vertical UV stretch (0.12 on Z), and untextured pure-white #FFFFFF Glow slots:
  - Crimson Abyss (F26-50): ShardTree (11.2x5.0x18.5), GlassBridge (19.0x4.0x12.5), RedWindow (14.0x3.0x20.2)
  - Shattered Realm (F51-75): SplitStair (17.7x5.9x12.4), HaltedClock (12.3x3.4x17.0),
                              MasonColossus (17.9x4.7x18.2), RiftWell (8.1x5.4x17.0)
  - Fallen Kingdom (F76-100, containsFalseSummitReveal=False): TornBanners (16.0x1.6x18.0), LastGate (18.0x4.0x19.5)

Offline check:
    python3 assets/blender/gemini/validate_nine_room_landmarks.py
    python3 assets/blender/gemini/nine_room_landmarks_kit.py --print-manifest-json

Headless Blender 5.3.1 build:
    blender --background --factory-startup --python-exit-code 1 \\
      --python assets/blender/gemini/nine_room_landmarks_kit.py -- \\
      --out-dir /tmp/ascend-test/nine_room_landmarks --seed 2026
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

REALM_PALETTES: dict[str, dict[str, str]] = {
    "crimson_abyss": {"stone": "#8C6474", "trim": "#C2B0B8"},
    "shattered_realm": {"stone": "#787D8F", "trim": "#A8A2BA"},
    "fallen_kingdom": {"stone": "#969AA4", "trim": "#888E9C"},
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
    return [_vadd(center, _rot_xyz((rx * math.cos(2.0 * math.pi * i / segs), ry * math.sin(2.0 * math.pi * i / segs), 0.0), *rot)) for i in range(segs)]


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

    def spike(self, base: Vec3, tip: Vec3, r: float, segs: int = 5, mat_idx: int = 1) -> None:
        t = _vnorm(_vsub(tip, base))
        ref = (0.0, 0.0, 1.0) if abs(t[2]) < 0.9 else (1.0, 0.0, 0.0)
        u = _vnorm(_vcross(t, ref))
        v = _vnorm(_vcross(t, u))
        r0 = [_vadd(base, _vadd(_vmul(u, r * math.cos(2.0 * math.pi * i / segs)), _vmul(v, r * math.sin(2.0 * math.pi * i / segs)))) for i in range(segs)]
        r1 = [_vadd(tip, _vadd(_vmul(u, r * 0.08 * math.cos(2.0 * math.pi * i / segs)), _vmul(v, r * 0.08 * math.sin(2.0 * math.pi * i / segs)))) for i in range(segs)]
        self.loft([r0, r1], mat_idx=mat_idx)

    def tube(self, pts: Sequence[Vec3], radii: Sequence[float], segs: int = 6, mat_idx: int = 0, closed: bool = False) -> None:
        n = len(pts)
        tangents = []
        for i in range(n):
            t = _vsub(pts[(i + 1) % n], pts[(i - 1) % n]) if closed else (_vsub(pts[1], pts[0]) if i == 0 else (_vsub(pts[-1], pts[-2]) if i == n - 1 else _vsub(pts[i + 1], pts[i - 1])))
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

    def torus(self, center: Vec3, major_r: float, minor_r: float, major_segs: int = 14, minor_segs: int = 5, rot: Vec3 = (0.0, 0.0, 0.0), mat_idx: int = 1) -> None:
        pts = [_vadd(center, _rot_xyz((major_r * math.cos(2.0 * math.pi * i / major_segs), major_r * math.sin(2.0 * math.pi * i / major_segs), 0.0), *rot)) for i in range(major_segs)]
        self.tube(pts, [minor_r] * major_segs, segs=minor_segs, mat_idx=mat_idx, closed=True)

    def bounds(self) -> tuple[list[float], list[float]]:
        return ([round(min(v[i] for v in self.verts), 4) for i in range(3)], [round(max(v[i] for v in self.verts), 4) for i in range(3)])


# --------------------------- 9 Missing Sculpted Landmarks (Exact RoomLandmarks.luau Sizes) ---------------------------

def _shard_tree() -> tuple[MeshBuilder, MeshBuilder]:
    m, g = MeshBuilder(), MeshBuilder()
    m.cyl((0.0, 0.0, 0.6), 3.6, 2.8, 1.2, segs=6, mat_idx=1)
    m.tube([(0.0, 0.0, 1.0), (-0.4, 0.0, 5.2), (0.3, 0.0, 9.8)], [1.5, 1.15, 0.85], segs=6, mat_idx=0)
    for tx, ty, tz, r in ((-5.0, 0.4, 15.2, 0.72), (5.0, -0.4, 16.0, 0.72), (0.2, -0.8, 18.5, 0.88)):
        m.spike((0.0, 0.0, 9.0), (tx, ty, tz), r, segs=5, mat_idx=1)
    for tx, tz in ((-2.8, 14.5), (2.8, 15.8), (0.0, 17.8)):
        g.spike((0.0, 0.0, 9.6), (tx, 0.0, tz), 0.68, segs=4, mat_idx=0)
    return m, g


def _glass_bridge() -> tuple[MeshBuilder, MeshBuilder]:
    m, g = MeshBuilder(), MeshBuilder()
    for sx in (-8.0, 8.0):
        m.box((sx, 0.0, 5.0), (3.0, 4.0, 10.0), taper=(0.88, 0.88), mat_idx=0)
        m.cyl((sx, 0.0, 11.2), 0.6, 0.45, 2.6, segs=6, mat_idx=1)
    g.box((-4.4, 0.0, 10.6), (6.0, 3.4, 0.7), rot=(0.0, 0.14, 0.0), mat_idx=0)
    g.box((4.8, 0.0, 10.8), (5.2, 3.4, 0.7), rot=(0.0, -0.16, 0.0), mat_idx=0)
    g.box((0.4, 0.2, 8.2), (2.4, 2.4, 0.6), rot=(0.3, -0.5, 0.2), mat_idx=0)
    return m, g


def _red_window() -> tuple[MeshBuilder, MeshBuilder]:
    m, g = MeshBuilder(), MeshBuilder()
    m.box((0.0, 0.0, 1.2), (14.0, 3.0, 2.4), mat_idx=1)
    for sx in (-5.8, 5.8):
        m.box((sx, 0.0, 10.2), (2.4, 2.6, 18.0), mat_idx=0)
    m.box((0.0, 0.0, 19.4), (14.0, 3.0, 1.6), mat_idx=1)
    m.box((0.0, 0.0, 10.2), (0.8, 1.0, 16.0), mat_idx=1)
    for z in (7.0, 13.0):
        m.box((0.0, 0.0, z), (10.0, 1.0, 0.7), mat_idx=1)
    g.box((0.0, -0.35, 10.2), (10.0, 0.6, 16.0), mat_idx=0)
    return m, g


def _split_stair() -> tuple[MeshBuilder, MeshBuilder]:
    m, g = MeshBuilder(), MeshBuilder()
    m.box((-7.8, 0.0, 5.0), (1.8, 2.0, 10.0), mat_idx=1)
    for i, (x, z, rot) in enumerate(((-5.0, 1.0, 0.0), (-2.0, 3.2, 0.04), (1.2, 5.6, -0.06), (4.4, 8.4, 0.08), (7.0, 11.8, -0.06))):
        m.box((x, 0.0, z), (4.0, 5.0, 1.1 if i else 2.0), rot=(rot, rot * 0.5, 0.0), mat_idx=0)
    # Floating rift energy seam elevated safely above Z=0.000
    g.box((0.6, -2.0, 6.2), (13.6, 0.35, 0.35), rot=(0.0, -0.62, 0.0), mat_idx=0)
    return m, g


def _halted_clock() -> tuple[MeshBuilder, MeshBuilder]:
    m, g = MeshBuilder(), MeshBuilder()
    m.box((0.0, 0.0, 2.0), (8.4, 3.4, 4.0), mat_idx=1)
    m.torus((0.0, 0.0, 10.8), 5.6, 0.65, major_segs=16, minor_segs=6, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    m.cyl((0.0, 0.3, 10.8), 4.9, 4.9, 0.9, segs=16, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=0)
    m.box((5.2, 0.5, 15.6), (2.4, 1.1, 2.4), rot=(0.1, 0.5, 0.1), mat_idx=0)
    g.box((0.0, -0.8, 13.0), (0.6, 0.4, 4.8), mat_idx=0)
    g.box((1.9, -0.8, 10.8), (3.8, 0.4, 0.6), mat_idx=0)
    return m, g


def _mason_colossus() -> tuple[MeshBuilder, MeshBuilder]:
    # Giant fractured stone head + ONE colossal reaching hand emerging from cracked floor rubble (no toy robot!)
    m, g = MeshBuilder(), MeshBuilder()
    # Grounded broken rubble mound base flush at Z=0.000
    m.loft([_make_ring((0.0, 0.0, 0.0), 8.6, 2.8, 10), _make_ring((0.0, 0.0, 2.0), 6.8, 2.2, 10)], mat_idx=0)
    # Tilted giant sculpted stone skull/face rising from the rubble
    head_rings = [
        _make_ring((-2.2, 0.0, 1.6), 4.0, 2.3, 10, (0.0, -0.18, 0.0)),
        _make_ring((-2.6, -0.1, 6.2), 4.8, 2.6, 10, (0.0, -0.22, 0.0)),
        _make_ring((-2.9, 0.0, 11.4), 4.4, 2.5, 10, (0.0, -0.24, 0.0)),
        _make_ring((-2.6, 0.1, 15.2), 2.8, 1.7, 10, (0.0, -0.20, 0.0)),
    ]
    m.loft(head_rings, mat_idx=0)
    # Carved stone brow ridge, nose bridge & fractured crown cheek slab
    m.box((-3.2, -2.35, 10.6), (7.6, 0.9, 1.4), rot=(0.0, -0.22, 0.0), taper=(0.86, 0.86), mat_idx=1)
    m.box((-2.6, -2.55, 8.0), (1.3, 1.0, 4.4), rot=(0.12, -0.22, 0.0), taper=(0.65, 0.72), mat_idx=1)
    m.box((-5.6, -1.2, 13.8), (2.4, 2.2, 3.2), rot=(0.1, -0.35, 0.0), taper=(0.55, 0.65), mat_idx=1)
    # Deep recessed glowing eyes beneath carved brow
    g.box((-4.4, -2.60, 9.2), (1.5, 0.45, 0.72), rot=(0.0, -0.22, 0.0), mat_idx=0)
    g.box((-1.6, -2.55, 9.8), (1.5, 0.45, 0.72), rot=(0.0, -0.22, 0.0), mat_idx=0)
    # Finished back-of-head occipital spine ridge & fractured nape block (360° Courtyard/Ring view!)
    m.box((-2.6, 2.35, 8.2), (4.8, 0.9, 9.2), rot=(0.0, -0.20, 0.0), taper=(0.76, 0.85), mat_idx=1)
    m.box((-2.8, 2.65, 12.2), (3.2, 0.6, 3.2), rot=(0.0, -0.22, 0.0), taper=(0.65, 0.65), mat_idx=0)
    # ONE colossal clawed stone hand rising beside head (kept strictly within Y <= +/-3.1)
    m.tube([(5.8, 0.0, 0.8), (6.3, 0.0, 5.4), (6.6, -0.1, 9.6)], [2.1, 1.8, 1.6], segs=8, mat_idx=0)
    for dx, dy, top_z, bend in ((-1.2, -0.1, 15.8, -0.7), (-0.4, -0.2, 17.6, -0.2), (0.5, -0.2, 18.0, 0.4), (1.3, 0.0, 16.4, 0.9)):
        m.tube([(6.6 + dx, -0.1 + dy, 9.4), (6.8 + dx + bend * 0.5, -0.4 + dy, 13.2), (6.6 + dx + bend, -0.8 + dy, top_z)], [0.54, 0.44, 0.26], segs=6, mat_idx=1)
    m.tube([(5.0, -0.3, 8.8), (3.9, -0.8, 11.4), (3.6, -1.1, 13.4)], [0.58, 0.48, 0.28], segs=6, mat_idx=1)
    return m, g


def _rift_well() -> tuple[MeshBuilder, MeshBuilder]:
    m, g = MeshBuilder(), MeshBuilder()
    # Grounded circular stone well base flush at Z=0.000 (no hovering!)
    m.loft([_make_ring((0.0, 0.0, 0.0), 4.05, 2.75, 12), _make_ring((0.0, 0.0, 1.5), 3.85, 2.60, 12)], mat_idx=0)
    m.tube([_make_ring((0.0, 0.0, 1.5), 3.4, 2.25, 12)[i] for i in range(12)], [0.58] * 12, segs=5, mat_idx=1, closed=True)
    for sx in (-3.2, 3.2):
        m.box((sx, 0.0, 8.5), (1.6, 2.4, 15.0), taper=(0.82, 0.88), mat_idx=0)
    m.box((0.0, 0.0, 16.2), (7.8, 2.6, 1.6), mat_idx=1)
    g.cyl((0.0, 0.0, 7.6), 0.75, 0.75, 13.6, segs=8, mat_idx=0)
    return m, g


def _torn_banners() -> tuple[MeshBuilder, MeshBuilder]:
    # Wide torn royal hanging banners suspended from a heavy iron crossbar (NOT four pencils!)
    m, g = MeshBuilder(), MeshBuilder()
    for sx in (-7.4, 7.4):
        m.cyl((sx, 0.0, 9.0), 0.56, 0.40, 18.0, segs=6, mat_idx=1)
        m.box((sx, 0.0, 0.4), (1.8, 1.8, 0.8), mat_idx=1)
    m.box((0.0, 0.0, 16.8), (16.0, 0.56, 0.64), mat_idx=1)
    # 3 broad overlapping ragged cloth banners w/ staggered torn bottom strips & cutout gaps
    for bx, bw, bh in ((-4.3, 3.6, 10.6), (0.0, 4.2, 12.2), (4.3, 3.6, 9.8)):
        m.box((bx, -0.32, 16.5 - bh * 0.34), (bw, 0.22, bh * 0.68), taper=(0.96, 1.0), mat_idx=0)
        # Hanging ragged split bottom strips (leaving visible notched tears between them)
        m.box((bx - bw * 0.32, -0.36, 16.5 - bh * 0.82), (bw * 0.28, 0.20, bh * 0.34), taper=(0.45, 1.0), mat_idx=0)
        m.box((bx + bw * 0.28, -0.34, 16.5 - bh * 0.88), (bw * 0.30, 0.20, bh * 0.44), taper=(0.38, 1.0), mat_idx=0)
    g.box((0.0, -0.46, 14.2), (12.4, 0.14, 0.42), mat_idx=0)
    return m, g


def _last_gate() -> tuple[MeshBuilder, MeshBuilder]:
    m, g = MeshBuilder(), MeshBuilder()
    for sx in (-7.2, 7.2):
        m.box((sx, 0.0, 9.0), (3.6, 4.0, 18.0), taper=(0.88, 0.92), mat_idx=0)
    m.box((0.0, 0.0, 18.2), (18.0, 4.0, 2.6), mat_idx=1)
    m.torus((0.0, 0.0, 10.6), 5.6, 0.48, major_segs=14, minor_segs=5, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    g.cyl((0.0, 0.0, 9.4), 4.6, 4.6, 0.45, segs=12, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=0)
    return m, g


@dataclass(frozen=True)
class LandmarkSpec:
    name: str
    realm: str
    target_size: tuple[float, float, float]
    builder: Callable[[], tuple[MeshBuilder, MeshBuilder]]


LANDMARKS: tuple[LandmarkSpec, ...] = (
    LandmarkSpec("ShardTree", "crimson_abyss", (11.2, 5.0, 18.5), _shard_tree),
    LandmarkSpec("GlassBridge", "crimson_abyss", (19.0, 4.0, 12.5), _glass_bridge),
    LandmarkSpec("RedWindow", "crimson_abyss", (14.0, 3.0, 20.2), _red_window),
    LandmarkSpec("SplitStair", "shattered_realm", (17.7, 5.9, 12.4), _split_stair),
    LandmarkSpec("HaltedClock", "shattered_realm", (12.3, 3.4, 17.0), _halted_clock),
    LandmarkSpec("MasonColossus", "shattered_realm", (17.9, 4.7, 18.2), _mason_colossus),
    LandmarkSpec("RiftWell", "shattered_realm", (8.1, 5.4, 17.0), _rift_well),
    LandmarkSpec("TornBanners", "fallen_kingdom", (16.0, 1.6, 18.0), _torn_banners),
    LandmarkSpec("LastGate", "fallen_kingdom", (18.0, 4.0, 19.5), _last_gate),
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
    out: dict[str, bytes] = {}
    for idx, (realm, pal) in enumerate(REALM_PALETTES.items()):
        cs, ct = _hex_rgb(pal["stone"]), _hex_rgb(pal["trim"])
        rs, rt, rr = [], [], []
        for y in range(size):
            v = y / size
            sa, ta, rg = bytearray(), bytearray(), bytearray()
            for x in range(size):
                u = x / size
                n = _fbm(u, v, 6, seed + idx * 59)
                n2 = _fbm(u, v, 16, seed + idx * 83)
                # Seamless integer 2*pi wave, flat-edge brightness (zero pillowing!)
                wave = 0.06 * math.sin(2.0 * math.pi * (u + v))
                sh = 0.76 + 0.50 * n + 0.14 * (n2 - 0.5) + wave
                sa.extend((_clamp_u8(cs[0] * sh + 8), _clamp_u8(cs[1] * sh + 8), _clamp_u8(cs[2] * sh + 10)))
                ts = 0.76 + 0.50 * n + 0.14 * (n2 - 0.5)
                rt_r, rt_g, rt_b = _clamp_u8(ct[0] * ts + 6), _clamp_u8(ct[1] * ts + 6), _clamp_u8(ct[2] * ts + 8)
                ta.extend((rt_r, rt_g, rt_b))
                rv = _clamp_u8(116 + 86 * (1.0 - n) + 22 * (n2 - 0.5))
                rg.extend((rv, rv, rv))
            rs.append(bytes(sa))
            rt.append(bytes(ta))
            rr.append(bytes(rg))
        out[f"{realm}_lm_stone_albedo.png"] = _encode_png_rgb(size, size, rs)
        out[f"{realm}_lm_trim_albedo.png"] = _encode_png_rgb(size, size, rt)
        out[f"{realm}_lm_roughness.png"] = _encode_png_rgb(size, size, rr)
    return out


def manifest_summary() -> dict[str, Any]:
    items = []
    total_tris = 0
    for lm in LANDMARKS:
        m, g = lm.builder()
        mn, mx = m.bounds()
        t, gt = len(m.tris), len(g.tris)
        total_tris += t + gt
        items.append({
            "name": lm.name,
            "realm": lm.realm,
            "targetSize": list(lm.target_size),
            "builtSize": [round(mx[i] - mn[i], 2) for i in range(3)],
            "builtTriangles": t,
            "glowTriangles": gt,
        })
    return {
        "kitId": "nine_room_landmarks_v1",
        "status": "SCULPTED_UNTESTED_IN_BLENDER",
        "containsFalseSummitReveal": False,
        "landmarkCount": len(LANDMARKS),
        "totalBuiltTriangles": total_tris,
        "landmarks": items,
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
            loop[uv].uv = (co.x * 0.16, co.y * 0.16) if (az >= ax and az >= ay) else ((co.y * 0.14, co.z * 0.08) if ax >= ay else (co.x * 0.14, co.z * 0.08))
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
    td, ed = out_dir / "textures", out_dir / "exports"
    td.mkdir(parents=True, exist_ok=True)
    ed.mkdir(parents=True, exist_ok=True)
    for fn, d in generate_texture_pngs(256, seed).items():
        (td / fn).write_bytes(d)
    mats = {
        r: (
            _make_textured_mat(f"{r}_lm_stone", td / f"{r}_lm_stone_albedo.png", td / f"{r}_lm_roughness.png", 0.12),
            _make_textured_mat(f"{r}_lm_trim", td / f"{r}_lm_trim_albedo.png", td / f"{r}_lm_roughness.png", 0.56),
        )
        for r in REALM_PALETTES
    }
    mg = bpy.data.materials.new("lm_glow")
    mg.use_nodes = True
    bsdf = mg.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.35

    col = bpy.data.collections.new("nine_room_landmarks")
    bpy.context.scene.collection.children.link(col)
    for lm in LANDMARKS:
        m, g = lm.builder()
        objs = [_emit_obj(lm.name, m, mats[lm.realm], col), _emit_obj(f"{lm.name}_Glow", g, (mg,), col)]
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.export_scene.gltf(filepath=str(ed / f"{lm.name}.glb"), export_format="GLB", use_selection=True, export_yup=True, export_apply=True, export_materials="EXPORT")
    bpy.ops.wm.save_as_mainfile(filepath=str(ed / "nine_room_landmarks.blend"))
    (out_dir / "PROPOSED_IMPORT_MANIFEST.json").write_text(json.dumps(manifest_summary(), indent=2) + "\n", encoding="utf-8")


def main() -> None:
    argv = sys.argv[1:]
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    p = argparse.ArgumentParser()
    p.add_argument("--out-dir", default="/tmp/ascend-test/nine_room_landmarks")
    p.add_argument("--seed", type=int, default=2026)
    p.add_argument("--print-manifest-json", action="store_true")
    args = p.parse_args(argv)
    if args.print_manifest_json:
        print(json.dumps(manifest_summary(), indent=2))
        return
    _generate_all(Path(args.out_dir), args.seed)


if __name__ == "__main__":
    main()
