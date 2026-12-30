"""ART-08H V3 — Four Airtight, Distinct Whole Boss Rooms (F25, F50, F75, F100).

Answers every note from Claude's real Blender 5.3.1 review (#8227523837, #8228696677):
  - ZERO sky gap between wall tops & roof on all 4 rooms (walls overlap solidly into roof slab).
  - Bigger monumental wall blocks (4x2 staggered cut ashlar — ~2x larger than F25 V2's 8x4 bricks!).
  - Separate ROOF material (`mat_idx=4`: riveted iron plates / glass-slate panels / stone coffers / marble vault slabs).
  - Thin irregular floor mortar joints (~half width: edge < 0.028, varied slab widths across rows, matte 0.78-0.98, ZERO floor emissives!).
  - Four completely DIFFERENT floor plans & color identities (never repeating the octagon!):
      * f25_cinderlock_foundry   : Chamfered Octagon (warm charred basalt + scorched copper + iron-plate roof + ONE-SIDED hanging crucible ladle behind boss!)
      * f50_glasscrown_rotunda   : TRUE ROUND 16-Sided Glass Rotunda (rose-ash limestone + crimson-silver glass + radial ribbed dome roof)
      * f75_riftmason_orrery     : Fractured Hexagonal Rift Chamber (indigo-slate monoliths + granite + coffered timber/stone beam roof)
      * f100_uncrowned_colonnade : Cruciform Apsed Marble Colonnade (pale bone marble + aged pewter + barrel-vaulted oculus roof, containsFalseSummitReveal=false!)

Offline validation:
    python3 assets/blender/gemini/validate_art08h_boss_rooms.py
Headless Blender 5.3.1 build:
    blender --background --factory-startup --python-exit-code 1 \\
      --python assets/blender/gemini/art08h_boss_rooms.py -- \\
      --room all --out-dir /tmp/ascend-test/art08h_boss_rooms --seed 2026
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


DEFAULT_ROOMS = (
    "f25_cinderlock_foundry",
    "f50_glasscrown_rotunda",
    "f75_riftmason_orrery",
    "f100_uncrowned_colonnade",
)
Vec3 = tuple[float, float, float]
Tri = tuple[int, int, int]


# --------------------------- Pure-Python vector & sculptural mesh IR ---------------------------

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
    cx, sx = math.cos(rx), math.sin(rx); y, z = y * cx - z * sx, y * sx + z * cx
    cy, sy = math.cos(ry), math.sin(ry); x, z = x * cy + z * sy, -x * sy + z * cy
    cz, sz = math.cos(rz), math.sin(rz); x, y = x * cz - y * sz, x * sz + y * cz
    return (x, y, z)


def _signed_volume(verts: Sequence[Vec3], tris: Sequence[Tri]) -> float:
    return sum(_vdot(verts[a], _vcross(verts[b], verts[c])) for a, b, c in tris) / 6.0


def _centroid(pts: Sequence[Vec3]) -> Vec3:
    n = float(len(pts))
    return (sum(p[0] for p in pts) / n, sum(p[1] for p in pts) / n, sum(p[2] for p in pts) / n)


def _make_ring(center: Vec3, rx: float, ry: float, segs: int, rot: Vec3 = (0.0, 0.0, 0.0), mod: Callable[[float], float] | None = None) -> list[Vec3]:
    return [
        _vadd(center, _rot_xyz((rx * (mod(2.0 * math.pi * i / segs) if mod else 1.0) * math.cos(2.0 * math.pi * i / segs), ry * (mod(2.0 * math.pi * i / segs) if mod else 1.0) * math.sin(2.0 * math.pi * i / segs), 0.0), *rot))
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
        base, ts = len(self.verts), len(self.tris)
        self.verts.extend(sv)
        for a, b, c in st:
            self.tris.append((base + a, base + b, base + c)); self.mat_ids.append(mat_idx)
        self.shell_ranges.append((ts, len(self.tris)))

    def loft(self, rings: Sequence[Sequence[Vec3]], mat_idx: int = 0) -> None:
        nr, ns = len(rings), len(rings[0])
        assert all(len(r) == ns for r in rings)
        sv, st = [], []
        for r in rings:
            sv.extend(r)
        for ri in range(nr - 1):
            a0, b0 = ri * ns, (ri + 1) * ns
            for si in range(ns):
                sn = (si + 1) % ns
                st.append((a0 + si, a0 + sn, b0 + sn)); st.append((a0 + si, b0 + sn, b0 + si))
        c0 = len(sv); sv.append(_centroid(rings[0]))
        for si in range(ns):
            st.append((c0, (si + 1) % ns, si))
        c1 = len(sv); sv.append(_centroid(rings[-1]))
        b0 = (nr - 1) * ns
        for si in range(ns):
            st.append((c1, b0 + si, b0 + (si + 1) % ns))
        self.add_shell(sv, st, mat_idx)

    def tube(self, pts: Sequence[Vec3], radii: Sequence[float], segs: int = 6, mat_idx: int = 0, closed: bool = False) -> None:
        n = len(pts)
        tangs = [_vnorm(_vsub(pts[(i + 1) % n], pts[(i - 1) % n]) if closed else (_vsub(pts[1], pts[0]) if i == 0 else (_vsub(pts[-1], pts[-2]) if i == n - 1 else _vsub(pts[i + 1], pts[i - 1])))) for i in range(n)]
        u = _vnorm(_vcross(tangs[0], (0.0, 0.0, 1.0) if abs(tangs[0][2]) < 0.9 else (1.0, 0.0, 0.0)))
        v = _vnorm(_vcross(tangs[0], u))
        rings = []
        for i in range(n):
            if i > 0:
                ti = tangs[i]; proj = _vsub(u, _vmul(ti, _vdot(u, ti)))
                u = _vnorm(_vcross(ti, (1.0, 0.0, 0.0) if abs(ti[0]) < 0.9 else (0.0, 1.0, 0.0))) if _vlen(proj) < 1e-6 else _vnorm(proj)
                v = _vnorm(_vcross(ti, u))
            r = radii[i]
            rings.append([_vadd(pts[i], _vadd(_vmul(u, r * math.cos(2.0 * math.pi * s / segs)), _vmul(v, r * math.sin(2.0 * math.pi * s / segs)))) for s in range(segs)])
        if closed:
            sv, st = [], []
            for r in rings:
                sv.extend(r)
            for ri in range(n):
                rn = (ri + 1) % n; a0, b0 = ri * segs, rn * segs
                for si in range(segs):
                    sn = (si + 1) % segs
                    st.append((a0 + si, a0 + sn, b0 + sn)); st.append((a0 + si, b0 + sn, b0 + si))
            self.add_shell(sv, st, mat_idx)
        else:
            self.loft(rings, mat_idx=mat_idx)

    def torus(self, center: Vec3, major_r: float, minor_r: float, major_segs: int = 12, minor_segs: int = 5, rot: Vec3 = (0.0, 0.0, 0.0), mat_idx: int = 1) -> None:
        pts = [_vadd(center, _rot_xyz((major_r * math.cos(2.0 * math.pi * i / major_segs), major_r * math.sin(2.0 * math.pi * i / major_segs), 0.0), *rot)) for i in range(major_segs)]
        self.tube(pts, [minor_r] * major_segs, segs=minor_segs, mat_idx=mat_idx, closed=True)

    def box(self, center: Vec3, size: Vec3, rot: Vec3 = (0.0, 0.0, 0.0), taper_top: tuple[float, float] = (1.0, 1.0), mat_idx: int = 0) -> None:
        hx, hy, hz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5; tx, ty = taper_top
        bot = [_vadd(center, _rot_xyz(p, *rot)) for p in ((-hx, -hy, -hz), (hx, -hy, -hz), (hx, hy, -hz), (-hx, hy, -hz))]
        top = [_vadd(center, _rot_xyz(p, *rot)) for p in ((-hx * tx, -hy * ty, hz), (hx * tx, -hy * ty, hz), (hx * tx, hy * ty, hz), (-hx * tx, hy * ty, hz))]
        self.loft([bot, top], mat_idx=mat_idx)

    def chain(self, p0: Vec3, p1: Vec3, links: int, width: float = 0.8, tube_r: float = 0.16, mat_idx: int = 1) -> None:
        delta = _vsub(p1, p0); llen = (_vlen(delta) / max(links, 1)) * 1.32; d = _vnorm(delta)
        pitch = math.asin(max(-1.0, min(1.0, -d[1]))); roll = math.atan2(d[0], max(abs(d[2]), 1e-6)) if d[2] >= 0 else math.atan2(d[0], d[2])
        for i in range(links):
            c = _vadd(p0, _vmul(delta, (i + 0.5) / links)); yaw = 0.0 if i % 2 == 0 else math.pi * 0.5
            pts = [_vadd(c, _rot_xyz((width * 0.5 * math.cos(2.0 * math.pi * k / 8), 0.0, llen * 0.5 * math.sin(2.0 * math.pi * k / 8)), pitch, roll, yaw)) for k in range(8)]
            self.tube(pts, [tube_r] * 8, segs=4, mat_idx=mat_idx, closed=True)

    def spike(self, base: Vec3, tip: Vec3, radius: float, segs: int = 5, mat_idx: int = 1) -> None:
        self.tube([base, _vadd(_vmul(base, 0.55), _vmul(tip, 0.45)), tip], [radius, radius * 0.52, max(0.05, radius * 0.14)], segs=segs, mat_idx=mat_idx)

    def ground_z(self) -> None:
        mz = min(v[2] for v in self.verts)
        if abs(mz) > 1e-6:
            self.verts = [(v[0], v[1], v[2] - mz) for v in self.verts]


def blender_to_roblox_vec(v: Sequence[float]) -> list[float]:
    return [round(float(v[0]), 4), round(float(v[2]), 4), round(float(-v[1]), 4)]


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#"); return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def _add_sconces(rm: MeshBuilder, pts: Sequence[tuple[float, float, float]], z: float = 12.5) -> None:
    """pts = (x, y, inward_yaw_rad)."""
    for x, y, ang in pts:
        ix, iy = math.cos(ang), math.sin(ang)
        bx, by = x + ix * 1.8, y + iy * 1.8
        rm.tube([(x, y, z - 1.4), (bx, by, z - 0.3)], [0.30, 0.22], segs=5, mat_idx=1)
        rm.loft([_make_ring((bx, by, z - 0.3), 0.55, 0.55, 6), _make_ring((bx, by, z + 0.45), 0.90, 0.90, 6)], mat_idx=1)
        rm.loft([_make_ring((bx, by, z + 0.4), 0.55, 0.55, 6), _make_ring((bx, by, z + 1.9), 0.14, 0.14, 6)], mat_idx=2)


# --------------------------- Room 1: F25 Cinderlock Foundry (Chamfered Octagon V3 — AIRTIGHT!) ---------------------------

def _build_f25_cinderlock() -> tuple[dict[str, MeshBuilder], dict[str, MeshBuilder]]:
    """Fixes all 4 #8228696677 notes:
    1) Walls overlap solidly up to Z=34.0 into roof slab (bottom Z=31.2 -> ZERO sky gap!).
    2) Big 4x2 ashlar wall blocks + separate riveted iron-plate ROOF (mat_idx=4).
    3) Thin irregular court-slab floor joints (mat_idx=3).
    4) Signature asymmetric Cinderlock icon: ONE-SIDED colossal hanging iron crucible ladle behind boss (East of apse)!"""
    w, d, h = 96.0, 96.0, 34.0
    hw, hd = w * 0.5, d * 0.5
    fl = MeshBuilder()
    fl.box((0.0, 0.0, -1.0), (w + 10.0, d + 10.0, 2.0), mat_idx=3)
    for sgn in (-1.0, 1.0):
        fl.box((sgn * 43.0, 0.0, 0.14), (6.0, 50.0, 0.28), mat_idx=0)
        fl.box((0.0, sgn * 43.0, 0.14), (50.0, 6.0, 0.28), mat_idx=0)

    rm = MeshBuilder()
    # Airtight primary walls rising all the way to Z=34.0 (overlapping roof slab at Z=31.2..33.6!)
    rm.box((0.0, hd + 1.5, h * 0.5), (60.0, 3.4, h), mat_idx=0)
    rm.box((-hw - 1.5, 0.0, h * 0.5), (3.4, 60.0, h), mat_idx=0)
    rm.box((hw + 1.5, 0.0, h * 0.5), (3.4, 60.0, h), mat_idx=0)
    rm.box((-18.0, -hd - 1.5, h * 0.5), (24.0, 3.4, h), mat_idx=0)
    rm.box((18.0, -hd - 1.5, h * 0.5), (24.0, 3.4, h), mat_idx=0)
    rm.box((0.0, -hd - 1.5, 14.0 + (h - 14.0) * 0.5), (12.4, 3.6, h - 14.0), mat_idx=0)

    # 4 airtight 45-deg chamfer corner walls w/ plinth foot, arched grate bays, pipes & battlements
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            ang = sx * sy * -math.pi * 0.25
            cx, cy = sx * 37.6, sy * 37.6
            nx, ny = -sx * 0.7071, -sy * 0.7071
            rm.box((cx, cy, h * 0.5), (38.0, 4.4, h), rot=(0.0, 0.0, ang), mat_idx=0)
            rm.box((cx + nx * 1.8, cy + ny * 1.8, 1.8), (35.0, 2.4, 3.6), rot=(0.0, 0.0, ang), taper_top=(0.98, 0.72), mat_idx=1)
            rm.box((cx + nx * 1.6, cy + ny * 1.6, 15.2), (35.0, 2.0, 1.8), rot=(0.0, 0.0, ang), mat_idx=1)
            for off in (-10.0, 0.0, 10.0):
                rm.box((cx + math.cos(ang) * off + nx * 2.0, cy + math.sin(ang) * off + ny * 2.0, 28.6), (4.6, 2.4, 3.6), rot=(0.0, 0.0, ang), taper_top=(0.82, 0.82), mat_idx=1)
            for off in (-8.5, 8.5):
                rm.box((cx + math.cos(ang) * off + nx * 2.2, cy + math.sin(ang) * off + ny * 2.2, 15.0), (2.4, 2.6, 30.0), rot=(0.0, 0.0, ang), taper_top=(0.82, 0.82), mat_idx=1)
            rm.tube([(cx + math.cos(ang) * -8.5 + nx * 2.3, cy + math.sin(ang) * -8.5 + ny * 2.3, 20.5), (cx + nx * 2.5, cy + ny * 2.5, 25.4), (cx + math.cos(ang) * 8.5 + nx * 2.3, cy + math.sin(ang) * 8.5 + ny * 2.3, 20.5)], [1.2, 1.4, 1.2], segs=5, mat_idx=1)
            for off in (-3.2, 3.2):
                rm.tube([(cx + math.cos(ang) * off + nx * 1.9, cy + math.sin(ang) * off + ny * 1.9, 3.2), (cx + math.cos(ang) * off + nx * 1.9, cy + math.sin(ang) * off + ny * 1.9, 23.0)], [0.68, 0.62], segs=6, mat_idx=1)

    for sgn in (-1.0, 1.0):
        rm.box((sgn * (hw - 0.8), 0.0, 1.8), (2.6, 56.0, 3.6), taper_top=(0.76, 0.98), mat_idx=1)
        rm.box((sgn * (hw - 0.7), 0.0, 15.2), (2.2, 56.0, 1.8), mat_idx=1)
        for py in (-24.0, -8.0, 8.0, 24.0):
            rm.box((sgn * (hw - 1.6), py, 16.0), (3.6, 3.4, 32.0), taper_top=(0.78, 0.86), mat_idx=1)
        for by in (-16.0, 0.0, 16.0):
            rm.tube([(sgn * (hw - 1.6), by - 7.4, 20.5), (sgn * (hw - 1.8), by, 25.4), (sgn * (hw - 1.6), by + 7.4, 20.5)], [1.1, 1.3, 1.1], segs=5, mat_idx=1)
            for gy in (-3.6, -1.2, 1.2, 3.6):
                rm.tube([(sgn * (hw - 1.0), by + gy, 3.4), (sgn * (hw - 1.0), by + gy, 21.8)], [0.34, 0.34], segs=5, mat_idx=1)
        rm.box((sgn * 17.0, -hd + 0.8, 1.8), (22.0, 2.4, 3.6), taper_top=(0.98, 0.76), mat_idx=1)
        rm.box((sgn * 6.8, -hd - 0.3, 7.0), (2.4, 3.8, 14.0), taper_top=(0.88, 0.92), mat_idx=1)
    rm.tube([(-6.8, -hd - 0.2, 13.6), (-4.0, -hd - 0.2, 16.4), (0.0, -hd - 0.2, 18.2), (4.0, -hd - 0.2, 16.4), (6.8, -hd - 0.2, 13.6)], [1.15, 1.05, 1.3, 1.05, 1.15], segs=6, mat_idx=1)
    _add_sconces(rm, [(-hw + 0.5, -16.0, 0.0), (hw - 0.5, -16.0, math.pi), (-hw + 0.5, 16.0, 0.0), (hw - 0.5, 16.0, math.pi)], z=12.5)

    # North Titan Blast Furnace + ONE-SIDED ASYMMETRIC CINDERLOCK SIGNATURE: giant hanging crucible ladle on EAST side only!
    ap = MeshBuilder()
    ap.box((0.0, 44.0, 14.8), (34.0, 8.6, 29.6), taper_top=(0.82, 0.88), mat_idx=0)
    for sgn in (-1.0, 1.0):
        ap.tube([(sgn * 10.6, 39.2, 0.0), (sgn * 10.6, 38.8, 12.0), (sgn * 7.8, 38.6, 19.6), (sgn * 2.8, 38.5, 23.4)], [2.4, 2.3, 2.1, 1.9], segs=6, mat_idx=1)
        ap.loft([_make_ring((sgn * 15.8, 43.2, 0.0), 3.6, 3.6, 8), _make_ring((sgn * 15.8, 43.2, 16.0), 3.0, 3.0, 8), _make_ring((sgn * 16.4, 43.2, 31.8), 2.5, 2.5, 8)], mat_idx=1)
    # Recessed grated furnace maw (matte deep ember behind heavy vertical bars)
    ap.box((0.0, 41.2, 8.8), (15.6, 1.8, 15.2), mat_idx=2)
    for bx in (-6.0, -3.0, 0.0, 3.0, 6.0):
        ap.tube([(bx, 39.4, 0.8), (bx, 39.4, 17.6)], [0.46, 0.44], segs=5, mat_idx=1)
    ap.box((0.0, 38.8, 1.2), (22.0, 4.4, 2.4), taper_top=(0.90, 0.82), mat_idx=1)
    # ONE-SIDED SIGNATURE (East +X ONLY!): COLOSSAL (~3x bigger) molten-iron crucible ladle clearly visible from the south door!
    ap.tube([(26.0, 42.5, 30.2), (19.5, 36.2, 28.6), (13.5, 30.8, 27.6)], [1.65, 1.50, 1.40], segs=6, mat_idx=1)
    ap.chain((11.6, 30.8, 27.4), (11.6, 30.8, 20.6), links=4, width=1.4, tube_r=0.28, mat_idx=1)
    ap.chain((15.4, 30.8, 27.4), (15.4, 30.8, 20.6), links=4, width=1.4, tube_r=0.28, mat_idx=1)
    ap.loft([_make_ring((13.5, 30.8, 11.4), 5.6, 5.6, 12, rot=(0.30, -0.18, 0.0)), _make_ring((13.5, 30.8, 21.0), 8.2, 8.2, 12, rot=(0.30, -0.18, 0.0))], mat_idx=1)
    ap.torus((13.5, 30.8, 16.4), 7.2, 0.65, major_segs=14, minor_segs=5, rot=(0.30, -0.18, 0.0), mat_idx=1)
    ap.loft([_make_ring((13.5, 30.8, 18.6), 6.9, 6.9, 12, rot=(0.30, -0.18, 0.0)), _make_ring((13.5, 30.8, 21.8), 6.4, 6.4, 12, rot=(0.30, -0.18, 0.0))], mat_idx=2)
    # Pour-lip spout facing south door so silhouette reads unmistakably on entry
    ap.box((12.4, 24.4, 19.6), (3.8, 4.6, 1.6), rot=(0.38, -0.18, 0.0), mat_idx=1)
    ap.ground_z()

    # RoofVisual: RIVETED IRON-PLATE ROOF (mat_idx=4 — distinct from walls!) lowered solidly onto walls (Z=31.2..33.6!)
    rf = MeshBuilder()
    rf.box((0.0, 0.0, 32.4), (w + 10.0, d + 10.0, 2.4), mat_idx=4)
    for k in range(8):
        a = k * math.pi * 0.25
        rf.tube([(48.0 * math.cos(a), 48.0 * math.sin(a), 26.8), (26.0 * math.cos(a), 26.0 * math.sin(a), 31.0), (10.5 * math.cos(a), 10.5 * math.sin(a), 31.4)], [1.6, 1.7, 1.5], segs=6, mat_idx=1)
    rf.torus((0.0, 0.0, 31.0), 10.5, 1.1, major_segs=16, minor_segs=5, mat_idx=1)
    rf.torus((0.0, 0.0, 21.8), 8.2, 0.78, major_segs=16, minor_segs=5, mat_idx=1)
    for k in range(4):
        a = k * math.pi * 0.5 + 0.785
        rf.chain((10.0 * math.cos(a), 10.0 * math.sin(a), 31.0), (8.2 * math.cos(a), 8.2 * math.sin(a), 22.4), links=5, width=0.8, tube_r=0.16, mat_idx=1)
    for k in range(8):
        a = k * math.pi * 0.25; fx, fy = 8.2 * math.cos(a), 8.2 * math.sin(a)
        rf.loft([_make_ring((fx, fy, 22.3), 0.75, 0.75, 6), _make_ring((fx, fy, 24.2), 0.30, 0.30, 6)], mat_idx=2)
    return {"Floor": fl, "ShellAndPiers": rm, "NorthFurnaceApse": ap}, {"VaultAndChandeliers": rf}


# --------------------------- Room 2: F50 Glasscrown Rotunda (TRUE 16-SIDED ROUND — AIRTIGHT!) ---------------------------

def _build_f50_glasscrown() -> tuple[dict[str, MeshBuilder], dict[str, MeshBuilder]]:
    """TRUE ROUND 16-sided glass cathedral rotunda (r=47.0), zero rectangular shell,
    rose-ash limestone + crimson-silver glass, spoked rose window & radial dome roof (mat_idx=4)."""
    R, h = 47.0, 34.0
    fl = MeshBuilder()
    # Circular stepped matte cut-slate floor
    fl.loft([_make_ring((0.0, 0.0, -2.0), R + 6.0, R + 6.0, 24), _make_ring((0.0, 0.0, 0.0), R + 6.0, R + 6.0, 24)], mat_idx=3)
    fl.torus((0.0, 0.0, 0.14), R - 3.0, 1.4, major_segs=24, minor_segs=4, mat_idx=0)

    rm = MeshBuilder()
    seg_w = 2.0 * R * math.tan(math.pi / 16.0) + 1.8
    for i in range(16):
        ang = (2.0 * math.pi * i) / 16.0
        cx, cy = R * math.cos(ang), R * math.sin(ang)
        tan_ang = ang + math.pi * 0.5
        # Leave clean south entry gap at angle ~ -pi/2 (i == 12)
        if i == 12:
            for sgn in (-1.0, 1.0):
                rm.box((sgn * 8.6, -R + 0.2, h * 0.5), (5.6, 3.8, h), mat_idx=0)
            rm.box((0.0, -R + 0.2, 14.0 + (h - 14.0) * 0.5), (12.4, 3.8, h - 14.0), mat_idx=0)
            rm.tube([(-6.4, -R + 1.2, 13.6), (-3.8, -R + 1.2, 16.6), (0.0, -R + 1.2, 18.2), (3.8, -R + 1.2, 16.6), (6.4, -R + 1.2, 13.6)], [1.1, 1.0, 1.2, 1.0, 1.1], segs=6, mat_idx=1)
        else:
            rm.box((cx, cy, h * 0.5), (seg_w, 3.8, h), rot=(0.0, 0.0, tan_ang), mat_idx=0)
        # Engaged gothic mirror pier & plinth base at every vertex
        vx, vy = (R - 1.2) * math.cos(ang + math.pi / 16.0), (R - 1.2) * math.sin(ang + math.pi / 16.0)
        rm.box((vx, vy, 1.6), (4.6, 4.6, 3.2), rot=(0.0, 0.0, tan_ang), taper_top=(0.82, 0.82), mat_idx=1)
        rm.loft([_make_ring((vx, vy, 3.2), 1.85, 1.85, 8), _make_ring((vx, vy, 30.8), 1.55, 1.55, 8)], mat_idx=0)
        rm.torus((vx, vy, 15.0), 1.9, 0.32, major_segs=8, minor_segs=4, mat_idx=1)
        # Tall crimson stained-glass lancet slit on alternating walls
        if i % 2 == 1 and i not in (3, 4, 5, 12):
            ix, iy = (R - 2.0) * math.cos(ang), (R - 2.0) * math.sin(ang)
            rm.box((ix, iy, 17.5), (2.8, 0.8, 17.0), rot=(0.0, 0.0, tan_ang), mat_idx=2)
    rm.torus((0.0, 0.0, 1.6), R - 1.4, 1.6, major_segs=24, minor_segs=4, mat_idx=1)
    rm.torus((0.0, 0.0, 31.2), R - 1.2, 1.4, major_segs=24, minor_segs=4, mat_idx=1)
    _add_sconces(rm, [((R - 2.4) * math.cos(a), (R - 2.4) * math.sin(a), a + math.pi) for a in (-2.4, -0.7, 0.4, 2.7)], z=12.5)

    # Centerpiece: Shattered Rose-Window Organ Apse (tucked cleanly inside north arc at Y=+40..+45)
    ap = MeshBuilder()
    rc_y, rc_z = 40.4, 19.6
    ap.torus((0.0, rc_y, rc_z), 10.6, 0.92, major_segs=16, minor_segs=5, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    ap.torus((0.0, rc_y, rc_z), 4.8, 0.58, major_segs=12, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    for k in range(8):
        ang = k * math.pi * 0.25
        ap.tube([(0.0, rc_y, rc_z), (10.4 * math.cos(ang), rc_y, rc_z + 10.4 * math.sin(ang))], [0.34, 0.38], segs=4, mat_idx=1)
    ap.loft([_make_ring((0.0, rc_y + 1.0, rc_z), 9.8, 9.8, 12, rot=(math.pi * 0.5, 0.0, 0.0)), _make_ring((0.0, rc_y + 1.8, rc_z), 9.5, 9.5, 12, rot=(math.pi * 0.5, 0.0, 0.0))], mat_idx=2)
    for oi, ox in enumerate((-10.4, -7.8, -5.2, -2.6, 0.0, 2.6, 5.2, 7.8, 10.4)):
        oh = 10.4 - abs(ox) * 0.35 + (1.8 if oi % 2 == 0 else 0.0)
        ap.loft([_make_ring((ox, 39.6, 1.8), 0.72, 0.72, 6), _make_ring((ox, 39.6, oh), 0.66, 0.66, 6), _make_ring((ox, 39.6, oh + 1.6), 0.14, 0.14, 6)], mat_idx=1)
    ap.box((0.0, 40.2, 1.1), (26.0, 5.2, 2.2), taper_top=(0.94, 0.86), mat_idx=0)
    ap.ground_z()

    # RoofVisual: AIRTIGHT radial ribbed dome roof (mat_idx=4 glass-slate panels seated solidly on walls!)
    rf = MeshBuilder()
    rf.loft([
        _make_ring((0.0, 0.0, 31.2), R + 4.0, R + 4.0, 20),
        _make_ring((0.0, 0.0, 39.0), 28.0, 28.0, 20),
        _make_ring((0.0, 0.0, 42.6), 8.5, 8.5, 20),
    ], mat_idx=4)
    for k in range(8):
        a = k * math.pi * 0.25
        rf.tube([(R * math.cos(a), R * math.sin(a), 30.8), (28.0 * math.cos(a), 28.0 * math.sin(a), 38.4), (8.5 * math.cos(a), 8.5 * math.sin(a), 41.8)], [1.1, 1.1, 0.9], segs=5, mat_idx=1)
    # 3 hanging crystal-crown chandeliers
    for cx, cy, cz in ((0.0, 0.0, 23.8), (-18.0, 14.0, 25.0), (18.0, 14.0, 25.0)):
        rf.chain((cx, cy, 38.0), (cx, cy, cz + 1.4), links=5, width=0.6, tube_r=0.12, mat_idx=1)
        rf.torus((cx, cy, cz), 3.6, 0.42, major_segs=10, minor_segs=4, mat_idx=1)
        for k in range(4):
            a = k * math.pi * 0.5
            rf.spike((cx + 3.6 * math.cos(a), cy + 3.6 * math.sin(a), cz), (cx + 3.6 * math.cos(a), cy + 3.6 * math.sin(a), cz - 2.6), 0.45, segs=4, mat_idx=2)
    return {"Floor": fl, "ShellAndPiers": rm, "NorthMirrorApse": ap}, {"DomeRoofAndChandeliers": rf}


# --------------------------- Room 3: F75 Riftmason Orrery (FRACTURED HEXAGON — AIRTIGHT!) ---------------------------

def _build_f75_riftmason() -> tuple[dict[str, MeshBuilder], dict[str, MeshBuilder]]:
    """6-sided fractured hexagonal monolith chamber (r_apothem=46.0), tilted stepped piers,
    broken plumbline arch & astrolabe orrery, airtight stepped coffered stone-beam roof (mat_idx=4)."""
    R, h = 48.0, 34.0
    fl = MeshBuilder()
    fl.loft([_make_ring((0.0, 0.0, -2.0), R + 8.0, R + 8.0, 6), _make_ring((0.0, 0.0, 0.0), R + 8.0, R + 8.0, 6)], mat_idx=3)

    rm = MeshBuilder()
    apothem = R * math.cos(math.pi / 6.0)  # 41.57
    side_len = R + 10.0
    for i in range(6):
        ang = -math.pi * 0.5 + i * math.pi / 3.0
        cx, cy = apothem * math.cos(ang), apothem * math.sin(ang)
        tan_ang = ang + math.pi * 0.5
        if i == 0:  # South entry side (solid jambs + overlapping lintel, clear opening X in [-5.4, +5.4])
            for sgn in (-1.0, 1.0):
                rm.box((sgn * 17.5, -apothem, h * 0.5), (23.6, 4.6, h), mat_idx=0)
                rm.box((sgn * 6.4, -apothem + 0.6, 7.0), (2.0, 4.2, 14.0), mat_idx=1)
            rm.box((0.0, -apothem, 13.8 + (h - 13.8) * 0.5), (15.0, 4.6, h - 13.8), mat_idx=0)
            rm.tube([(-6.4, -apothem + 1.4, 13.6), (-3.8, -apothem + 1.4, 16.6), (0.0, -apothem + 1.4, 18.2), (3.8, -apothem + 1.4, 16.6), (6.4, -apothem + 1.4, 13.6)], [1.1, 1.0, 1.2, 1.0, 1.1], segs=6, mat_idx=1)
        else:
            rm.box((cx, cy, h * 0.5), (side_len, 4.6, h), rot=(0.0, 0.0, tan_ang), mat_idx=0)
        # Massive tilted monolith pier at every hex corner (r=44.5 -> clearDia > 78!)
        va = ang + math.pi / 6.0
        vx, vy = (R - 3.0) * math.cos(va), (R - 3.0) * math.sin(va)
        tilt = 0.08 if i % 2 == 0 else -0.08
        rm.box((vx, vy, 2.0), (8.4, 8.4, 4.0), rot=(0.0, 0.0, va), taper_top=(0.84, 0.84), mat_idx=1)
        rm.box((vx, vy, 17.0), (6.2, 6.2, 28.0), rot=(0.0, tilt, va + 0.25), taper_top=(0.80, 0.80), mat_idx=0)
        rm.torus((vx, vy, 15.6), 3.8, 0.44, major_segs=8, minor_segs=4, rot=(0.12, -tilt, 0.0), mat_idx=1)
    _add_sconces(rm, [(-34.0, -18.0, 0.5), (34.0, -18.0, 2.6), (-34.0, 18.0, -0.5), (34.0, 18.0, -2.6)], z=13.0)

    # North centerpiece: Broken Plumbline Arch & Floating Keystone Orrery
    ap = MeshBuilder()
    for sgn in (-1.0, 1.0):
        ap.tube([(sgn * 16.5, 36.2, 0.0), (sgn * 16.0, 36.2, 14.0), (sgn * 11.8, 36.2, 23.2), (sgn * 6.0, 36.2, 27.6)], [2.6, 2.3, 2.0, 1.6], segs=6, mat_idx=0)
        ap.chain((sgn * 12.2, 35.4, 22.8), (sgn * 12.2, 35.4, 7.6), links=6, width=0.65, tube_r=0.14, mat_idx=1)
        ap.spike((sgn * 12.2, 35.4, 8.2), (sgn * 12.2, 35.4, 4.0), 1.35, segs=6, mat_idx=1)
    oy, oz = 36.6, 18.6
    ap.torus((0.0, oy, oz), 9.0, 0.76, major_segs=14, minor_segs=5, rot=(math.pi * 0.5 + 0.25, 0.35, 0.0), mat_idx=1)
    ap.torus((0.0, oy, oz), 5.8, 0.56, major_segs=12, minor_segs=4, rot=(math.pi * 0.5 - 0.35, -0.45, 0.25), mat_idx=1)
    ap.loft([_make_ring((0.0, oy, oz - 4.8), 0.7, 0.7, 6), _make_ring((0.0, oy, oz), 2.6, 2.4, 6), _make_ring((0.0, oy, oz + 4.8), 0.7, 0.7, 6)], mat_idx=2)
    ap.box((0.0, 36.4, 1.5), (16.0, 6.2, 3.0), taper_top=(0.86, 0.80), mat_idx=1)
    ap.ground_z()

    # RoofVisual: AIRTIGHT stepped coffered stone-beam hex roof (mat_idx=4)
    rf = MeshBuilder()
    rf.loft([
        _make_ring((0.0, 0.0, 31.4), R + 8.0, R + 8.0, 6),
        _make_ring((0.0, 0.0, 37.8), R + 4.0, R + 4.0, 6),
    ], mat_idx=4)
    for k in range(3):
        a = k * math.pi / 3.0
        rf.box((0.0, 0.0, 30.8), (R * 1.9, 2.8, 2.4), rot=(0.0, 0.0, a), mat_idx=1)
    rf.torus((0.0, 0.0, 29.8), 13.0, 0.90, major_segs=12, minor_segs=5, mat_idx=1)
    return {"Floor": fl, "ShellAndPiers": rm, "NorthPlumblineOrrery": ap}, {"HexVaultAndBeams": rf}


# --------------------------- Room 4: F100 Uncrowned Colonnade (CRUCIFORM — AIRTIGHT, NO REVEAL!) ---------------------------

def _build_f100_uncrowned() -> tuple[dict[str, MeshBuilder], dict[str, MeshBuilder]]:
    """Cruciform apsed pale-marble royal colonnade (containsFalseSummitReveal = false STRICTLY!).
    Stepped cross arms, barrel-vaulted marble roof (mat_idx=4), empty fractured dais & split iron crown."""
    w, d, h = 92.0, 100.0, 36.0
    hw, hd = w * 0.5, d * 0.5
    fl = MeshBuilder()
    fl.box((0.0, 0.0, -1.0), (w + 10.0, d + 10.0, 2.0), mat_idx=3)
    # Recessed cruciform aisle trim (matte bone marble, ZERO glow warning marks!)
    fl.box((0.0, 0.0, 0.12), (20.0, d - 6.0, 0.24), mat_idx=0)
    fl.box((0.0, 0.0, 0.12), (w - 6.0, 20.0, 0.24), mat_idx=0)

    rm = MeshBuilder()
    # Airtight walls extending solidly into roof slab (Z=33.0..36.0!)
    rm.box((0.0, hd + 1.5, h * 0.5), (w + 8.0, 3.6, h), mat_idx=0)
    rm.box((-hw - 1.5, 0.0, h * 0.5), (3.6, d + 6.0, h), mat_idx=0)
    rm.box((hw + 1.5, 0.0, h * 0.5), (3.6, d + 6.0, h), mat_idx=0)
    rm.box((-26.0, -hd - 1.5, h * 0.5), (40.0, 3.6, h), mat_idx=0)
    rm.box((26.0, -hd - 1.5, h * 0.5), (40.0, 3.6, h), mat_idx=0)
    rm.box((0.0, -hd - 1.5, 14.0 + (h - 14.0) * 0.5), (12.4, 3.8, h - 14.0), mat_idx=0)
    # Cruciform protruding deep corner bastions (creates unmistakable cross outline!)
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            rm.box((sx * 41.0, sy * 41.0, h * 0.5), (16.0, 16.0, h), mat_idx=0)
            rm.box((sx * 33.2, sy * 33.2, 2.0), (5.2, 5.2, 4.0), taper_top=(0.86, 0.86), mat_idx=1)
    # 10 fluted pale-marble colonnade columns framing nave (X=+-37)
    for py in (-27.0, -9.0, 9.0, 27.0):
        for sgn in (-1.0, 1.0):
            px = sgn * 37.0
            rm.box((px, py, 1.4), (5.6, 5.6, 2.8), taper_top=(0.86, 0.86), mat_idx=1)
            rm.loft([_make_ring((px, py, 2.8), 2.05, 2.05, 10, mod=lambda a: 1.0 + 0.08 * math.cos(a * 5.0)), _make_ring((px, py, 29.0), 1.75, 1.75, 10, mod=lambda a: 1.0 + 0.08 * math.cos(a * 5.0))], mat_idx=0)
            rm.box((px, py, 30.6), (5.4, 5.4, 2.8), taper_top=(1.08, 1.08), mat_idx=1)
    for sgn in (-1.0, 1.0):
        rm.box((sgn * 37.0, 0.0, 32.8), (4.8, 72.0, 2.6), mat_idx=1)
    _add_sconces(rm, [(-hw + 1.5, -18.0, 0.0), (hw - 1.5, -18.0, math.pi), (-hw + 1.5, 18.0, 0.0), (hw - 1.5, 18.0, math.pi)], z=12.5)

    # Empty fractured marble dais & giant split hollow broken crown (NO reveal text/carvings!)
    ap = MeshBuilder()
    ap.box((0.0, 43.2, 1.0), (26.0, 9.2, 2.0), taper_top=(0.94, 0.90), mat_idx=0)
    ap.box((0.0, 44.2, 2.6), (16.0, 6.4, 1.6), taper_top=(0.92, 0.88), mat_idx=1)
    ap.box((0.0, 46.2, 6.6), (5.4, 2.8, 7.6), taper_top=(0.78, 0.86), mat_idx=1)
    ap.box((0.0, 45.2, 4.2), (6.4, 3.6, 1.6), mat_idx=0)
    for ox in (-13.0, -6.5, 6.5, 13.0):
        ap.loft([_make_ring((ox, 46.4, 1.6), 1.8, 1.8, 8), _make_ring((ox, 46.4, 24.0 if abs(ox) < 10.0 else 19.0), 1.45, 1.45, 8)], mat_idx=0)
    for sgn in (-1.0, 1.0):
        ap.tube([(sgn * 1.4, 45.0, 21.6), (sgn * 5.8, 44.8, 22.4), (sgn * 9.8, 44.4, 24.2)], [1.2, 1.25, 1.15], segs=6, mat_idx=1)
        for sx, sz, tz in ((3.6, 22.0, 28.2), (7.6, 23.2, 30.8)):
            ap.spike((sgn * sx, 44.7, sz), (sgn * (sx + 1.2), 44.4, tz), 0.95, segs=5, mat_idx=1)
    ap.torus((0.0, 46.2, 24.8), 11.4, 0.48, major_segs=14, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=2)
    ap.ground_z()

    # RoofVisual: AIRTIGHT marble barrel-vaulted slab roof (mat_idx=4) + crown halo
    rf = MeshBuilder()
    rf.box((0.0, 0.0, 34.8), (w + 10.0, d + 10.0, 2.4), mat_idx=4)
    for ry in (-32.0, -10.0, 10.0, 32.0):
        rf.tube([(-hw, ry, 31.2), (-24.0, ry, 33.4), (0.0, ry, 34.0), (24.0, ry, 33.4), (hw, ry, 31.2)], [1.4, 1.4, 1.6, 1.4, 1.4], segs=6, mat_idx=1)
    rf.torus((0.0, 0.0, 33.0), 14.0, 0.92, major_segs=16, minor_segs=5, mat_idx=1)
    rf.torus((0.0, 0.0, 27.6), 9.6, 0.48, major_segs=14, minor_segs=4, mat_idx=2)
    for k in range(4):
        a = k * math.pi * 0.5 + 0.785
        rf.chain((11.5 * math.cos(a), 11.5 * math.sin(a), 33.0), (9.6 * math.cos(a), 9.6 * math.sin(a), 28.0), links=3, width=0.6, tube_r=0.12, mat_idx=1)
    return {"Floor": fl, "ShellAndPiers": rm, "NorthCrownApse": ap}, {"VaultAndOculus": rf}


# --------------------------- Room registry, proxies & lights ---------------------------

@dataclass(frozen=True)
class RoomSpec:
    room_id: str
    display_name: str
    floor: int
    boss_name: str
    width: float
    depth: float
    height: float
    shape_tag: str
    contains_false_summit_reveal: bool
    palette: dict[str, str]
    centerpiece_note: str
    collision_proxies: tuple[tuple[str, Vec3, Vec3], ...]
    lights: tuple[dict[str, Any], ...]
    builder: Callable[[], tuple[dict[str, MeshBuilder], dict[str, MeshBuilder]]]


def _rect_walls(w: float, d: float, h: float) -> tuple[tuple[str, Vec3, Vec3], ...]:
    hw, hd, ww = w * 0.5, d * 0.5, w * 0.5 - 6.0
    return (
        ("Proxy_Floor", (0.0, 0.0, -1.0), (w + 10.0, d + 10.0, 2.0)),
        ("Proxy_NorthWall", (0.0, hd + 1.5, h * 0.5), (w + 8.0, 3.6, h)),
        ("Proxy_WestWall", (-hw - 1.5, 0.0, h * 0.5), (3.6, d + 6.0, h)),
        ("Proxy_EastWall", (hw + 1.5, 0.0, h * 0.5), (3.6, d + 6.0, h)),
        ("Proxy_SouthWallW", (-6.0 - ww * 0.5, -hd - 1.5, h * 0.5), (ww + 4.0, 3.6, h)),
        ("Proxy_SouthWallE", (6.0 + ww * 0.5, -hd - 1.5, h * 0.5), (ww + 4.0, 3.6, h)),
        ("Proxy_SouthGateLintel", (0.0, -hd - 1.5, 14.0 + (h - 14.0) * 0.5), (12.4, 3.8, h - 14.0)),
    )


ROOM_SPECS: dict[str, RoomSpec] = {
    "f25_cinderlock_foundry": RoomSpec(
        "f25_cinderlock_foundry", "Floor 25 — Cinderlock Blast Foundry", 25, "Cinderlock",
        96.0, 96.0, 34.0, "ChamferedOctagon", False,
        {"main": "#66554E", "trim": "#9B6F50", "accent": "#E05A24", "floor": "#6A615E", "roof": "#4D4644"},
        "Titan Blast Furnace w/ ONE-SIDED east hanging molten crucible ladle",
        _rect_walls(96.0, 96.0, 34.0) + (
            ("Proxy_NorthApse", (0.0, 42.6, 14.8), (34.0, 10.8, 29.6)),
            ("Proxy_ChamferNW", (-37.6, 37.6, 17.0), (14.0, 14.0, 34.0)),
            ("Proxy_ChamferNE", (37.6, 37.6, 17.0), (14.0, 14.0, 34.0)),
            ("Proxy_ChamferSW", (-37.6, -37.6, 17.0), (14.0, 14.0, 34.0)),
            ("Proxy_ChamferSE", (37.6, -37.6, 17.0), (14.0, 14.0, 34.0)),
        ),
        (
            {"name": "Key_FurnaceHearth", "type": "SPOT", "shadowed": True, "color": "#E88B5A", "energy": 6500.0, "positionBlender": [0.0, 28.0, 26.0]},
            {"name": "Fill_SW", "type": "POINT", "shadowed": False, "color": "#C98D6B", "energy": 900.0, "positionBlender": [-34.0, -24.0, 14.0]},
            {"name": "Fill_SE", "type": "POINT", "shadowed": False, "color": "#C98D6B", "energy": 900.0, "positionBlender": [34.0, -24.0, 14.0]},
            {"name": "Rim_NW", "type": "POINT", "shadowed": False, "color": "#D96A3A", "energy": 1100.0, "positionBlender": [-30.0, 30.0, 16.0]},
            {"name": "Rim_NE", "type": "POINT", "shadowed": False, "color": "#D96A3A", "energy": 1100.0, "positionBlender": [30.0, 30.0, 16.0]},
        ),
        _build_f25_cinderlock,
    ),
    "f50_glasscrown_rotunda": RoomSpec(
        "f50_glasscrown_rotunda", "Floor 50 — Glasscrown Mirror Rotunda", 50, "Glasscrown",
        94.0, 94.0, 34.0, "Round16Rotunda", False,
        {"main": "#7A6975", "trim": "#C8B8CE", "accent": "#D91E43", "floor": "#665E68", "roof": "#493E4A"},
        "True 16-sided glass rotunda, spoked crimson rose window & organ spires",
        (("Proxy_Floor", (0.0, 0.0, -1.0), (104.0, 104.0, 2.0)), ("Proxy_NorthApse", (0.0, 40.4, 15.0), (26.0, 6.2, 30.0)), ("Proxy_SouthGateLintel", (0.0, -47.0, 24.0), (12.4, 3.8, 20.0)))
        + tuple((f"Proxy_Arc{i}", (round(47.0 * math.cos(2.0 * math.pi * i / 16.0), 2), round(47.0 * math.sin(2.0 * math.pi * i / 16.0), 2), 17.0), (6.0, 6.0, 34.0)) for i in range(16) if i != 12),
        (
            {"name": "Key_RoseWindow", "type": "SPOT", "shadowed": True, "color": "#E68AAE", "energy": 6200.0, "positionBlender": [0.0, 24.0, 30.0]},
            {"name": "Fill_SW", "type": "POINT", "shadowed": False, "color": "#C4B5D4", "energy": 950.0, "positionBlender": [-30.0, -24.0, 16.0]},
            {"name": "Fill_SE", "type": "POINT", "shadowed": False, "color": "#C4B5D4", "energy": 950.0, "positionBlender": [30.0, -24.0, 16.0]},
            {"name": "Rim_NW", "type": "POINT", "shadowed": False, "color": "#E04A7A", "energy": 1000.0, "positionBlender": [-26.0, 28.0, 18.0]},
            {"name": "Rim_NE", "type": "POINT", "shadowed": False, "color": "#E04A7A", "energy": 1000.0, "positionBlender": [26.0, 28.0, 18.0]},
        ),
        _build_f50_glasscrown,
    ),
    "f75_riftmason_orrery": RoomSpec(
        "f75_riftmason_orrery", "Floor 75 — Riftmason Plumbline Orrery", 75, "Riftmason",
        96.0, 96.0, 34.0, "FracturedHexagon", False,
        {"main": "#61667B", "trim": "#A3A8BD", "accent": "#9A52FF", "floor": "#595E72", "roof": "#434657"},
        "6-sided fractured monolith hex, broken plumbline arch & astrolabe orrery",
        (("Proxy_Floor", (0.0, 0.0, -1.0), (108.0, 108.0, 2.0)), ("Proxy_NorthApse", (0.0, 36.6, 15.0), (34.0, 6.2, 30.0)), ("Proxy_SouthGateLintel", (0.0, -41.57, 24.0), (13.0, 4.4, 20.0)))
        + tuple((f"Proxy_HexPier{i}", (round(45.0 * math.cos(-math.pi / 3.0 + i * math.pi / 3.0), 2), round(45.0 * math.sin(-math.pi / 3.0 + i * math.pi / 3.0), 2), 17.0), (8.4, 8.4, 34.0)) for i in range(6)),
        (
            {"name": "Key_RiftOculus", "type": "SPOT", "shadowed": True, "color": "#B68AFF", "energy": 6400.0, "positionBlender": [0.0, 20.0, 28.0]},
            {"name": "Fill_SW", "type": "POINT", "shadowed": False, "color": "#9BA5C9", "energy": 950.0, "positionBlender": [-30.0, -24.0, 16.0]},
            {"name": "Fill_SE", "type": "POINT", "shadowed": False, "color": "#9BA5C9", "energy": 950.0, "positionBlender": [30.0, -24.0, 16.0]},
            {"name": "Rim_NW", "type": "POINT", "shadowed": False, "color": "#A46CFF", "energy": 1050.0, "positionBlender": [-26.0, 28.0, 19.0]},
            {"name": "Rim_NE", "type": "POINT", "shadowed": False, "color": "#A46CFF", "energy": 1050.0, "positionBlender": [26.0, 28.0, 19.0]},
        ),
        _build_f75_riftmason,
    ),
    "f100_uncrowned_colonnade": RoomSpec(
        "f100_uncrowned_colonnade", "Floor 100 — The Uncrowned Shattered-Crown Colonnade", 100, "The Uncrowned",
        92.0, 100.0, 36.0, "CruciformColonnade", False,
        {"main": "#8A8F9B", "trim": "#CBB88A", "accent": "#9EC0F0", "floor": "#7E8390", "roof": "#5C616E"},
        "Cruciform pale-marble colonnade, empty fractured dais & split iron crown (NO reveal text)",
        _rect_walls(92.0, 100.0, 36.0) + (
            ("Proxy_NorthDais", (0.0, 43.2, 14.0), (28.0, 9.8, 28.0)),
            ("Proxy_CornerNW", (-41.0, 41.0, 18.0), (16.0, 16.0, 36.0)),
            ("Proxy_CornerNE", (41.0, 41.0, 18.0), (16.0, 16.0, 36.0)),
            ("Proxy_CornerSW", (-41.0, -41.0, 18.0), (16.0, 16.0, 36.0)),
            ("Proxy_CornerSE", (41.0, -41.0, 18.0), (16.0, 16.0, 36.0)),
        ) + tuple((f"Proxy_Col{s}{i}", (s * 37.0, y, 16.0), (4.8, 4.8, 32.0)) for s in (-1, 1) for i, y in enumerate((-27.0, -9.0, 9.0, 27.0))),
        (
            {"name": "Key_SkyOculus", "type": "SPOT", "shadowed": True, "color": "#C2D8F8", "energy": 6800.0, "positionBlender": [0.0, 0.0, 31.0]},
            {"name": "Fill_SW", "type": "POINT", "shadowed": False, "color": "#B5C2D6", "energy": 950.0, "positionBlender": [-28.0, -24.0, 16.0]},
            {"name": "Fill_SE", "type": "POINT", "shadowed": False, "color": "#B5C2D6", "energy": 950.0, "positionBlender": [28.0, -24.0, 16.0]},
            {"name": "Rim_NW", "type": "POINT", "shadowed": False, "color": "#9EC0F0", "energy": 1000.0, "positionBlender": [-24.0, 30.0, 20.0]},
            {"name": "Rim_NE", "type": "POINT", "shadowed": False, "color": "#9EC0F0", "energy": 1000.0, "positionBlender": [24.0, 30.0, 20.0]},
        ),
        _build_f100_uncrowned,
    ),
}


# --------------------------- Pure-Python 8 seamless PBR PNGs (BIG 4x2 walls, THIN irregular floor slabs, DISTINCT roof!) ---------------------------

def _hash2(x: int, y: int, seed: int) -> float:
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def _tile_noise(u: float, v: float, freq: int, seed: int) -> float:
    x, y = u * freq, v * freq; x0, y0 = int(math.floor(x)) % freq, int(math.floor(y)) % freq
    x1, y1 = (x0 + 1) % freq, (y0 + 1) % freq; tx, ty = x - math.floor(x), y - math.floor(y)
    sx, sy = tx * tx * (3.0 - 2.0 * tx), ty * ty * (3.0 - 2.0 * ty)
    return (_hash2(x0, y0, seed) * (1.0 - sx) + _hash2(x1, y0, seed) * sx) * (1.0 - sy) + (_hash2(x0, y1, seed) * (1.0 - sx) + _hash2(x1, y1, seed) * sx) * sy


def _fbm(u: float, v: float, base_freq: int, octaves: int, seed: int) -> float:
    tot = norm = 0.0; amp, freq = 0.5, base_freq
    for i in range(octaves):
        tot += _tile_noise(u, v, freq, seed + i * 31) * amp; norm += amp; amp *= 0.5; freq *= 2
    return tot / max(norm, 1e-6)


def _clamp_u8(val: float) -> int:
    return max(0, min(255, int(round(val))))


def _encode_png_rgb(w: int, h: int, rows: Sequence[bytes]) -> bytes:
    ch = lambda ct, d: struct.pack(">I", len(d)) + ct + d + struct.pack(">I", zlib.crc32(ct + d) & 0xFFFFFFFF)
    return b"\x89PNG\r\n\x1a\n" + ch(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + ch(b"IDAT", zlib.compress(b"".join(b"\x00" + r for r in rows), 6)) + ch(b"IEND", b"")


def _voronoi_toroidal(u: float, v: float, pts: Sequence[tuple[float, float]]) -> tuple[float, float, int]:
    """Tile-seamless toroidal Voronoi (f1, f2, cell_idx) for non-row cracked slabs."""
    f1, f2, ci = 9.0, 9.0, 0
    for idx, (px, py) in enumerate(pts):
        du = abs(u - px); du = min(du, 1.0 - du)
        dv = abs(v - py); dv = min(dv, 1.0 - dv)
        d = math.hypot(du, dv)
        if d < f1:
            f2, f1, ci = f1, d, idx
        elif d < f2:
            f2 = d
    return f1, f2, ci


def generate_texture_pngs(room_id: str, size: int = 256, seed: int = 2026) -> dict[str, bytes]:
    spec = ROOM_SPECS[room_id]
    c_main, c_trim = hex_to_rgb(spec.palette["main"]), hex_to_rgb(spec.palette["trim"])
    c_floor, c_roof = hex_to_rgb(spec.palette["floor"]), hex_to_rgb(spec.palette["roof"])
    so = seed + sum(ord(ch) for ch in room_id) * 47
    rma, rmr, rta, rtr, rfa, rfr, rra, rrr = [], [], [], [], [], [], [], []
    # Irregular slab split positions per floor row (varied stone widths!)
    row_cols = (2, 3, 2, 4)
    # Deterministic varied Voronoi seed cells for F75 cracked monolith wall (NO horizontal rows!)
    v_pts = [(_hash2(i, 7, so + 313), _hash2(i, 19, so + 521)) for i in range(8)]
    for y in range(size):
        v = (y + 0.5) / size
        gy_w = v * 4.0; ri_w = int(math.floor(gy_w)) % 4; fy_w = gy_w - math.floor(gy_w)
        gy_f = v * 4.0; ri_f = int(math.floor(gy_f)) % 4; fy_f = gy_f - math.floor(gy_f)
        cols_f = row_cols[ri_f]
        gy_r = v * 2.0; ri_r = int(math.floor(gy_r)) % 2; fy_r = gy_r - math.floor(gy_r)
        ma, mr, ta, tr, fa, fr, ra, rr = bytearray(), bytearray(), bytearray(), bytearray(), bytearray(), bytearray(), bytearray(), bytearray()
        for x in range(size):
            u = (x + 0.5) / size
            n1, n2 = _fbm(u, v, 4, 3, so), _fbm(u, v, 16, 2, so + 73)
            # --- PER-REALM DISTINCT WALLS (#8229161429) ---
            if room_id == "f25_cinderlock_foundry":
                # F6-F25: keep 4x2 brick, joints HALF as wide (0.016) & closer to stone color!
                gx_w = u * 2.0 + (0.5 if ri_w % 2 else 0.0); ci_w = int(math.floor(gx_w)) % 2; fx_w = gx_w - math.floor(gx_w)
                if min(fx_w, 1.0 - fx_w, fy_w, 1.0 - fy_w) < 0.016:
                    ma.extend((_clamp_u8(c_main[0] * 0.72), _clamp_u8(c_main[1] * 0.72), _clamp_u8(c_main[2] * 0.72)))
                    mr.extend((234, 234, 234))
                else:
                    bv = (_hash2(ci_w, ri_w, so + 55) - 0.5) * 28.0
                    ma.extend((_clamp_u8(c_main[0] + bv + (n1 - 0.5) * 20.0), _clamp_u8(c_main[1] + bv + (n1 - 0.5) * 18.0), _clamp_u8(c_main[2] + bv + (n1 - 0.5) * 20.0)))
                    rg0 = _clamp_u8(198 + (n2 - 0.5) * 44.0); mr.extend((rg0, rg0, rg0))
            elif room_id == "f50_glasscrown_rotunda":
                # F50: TALL MIRROR & DARK GLASS PANELS in crisp SILVER frames (NO brick!)
                gx_p = u * 4.0; ci_p = int(math.floor(gx_p)) % 4; fx_p = gx_p - math.floor(gx_p)
                border = min(fx_p, 1.0 - fx_p) < 0.048 or min(v, 1.0 - v) < 0.022 or abs(v - 0.5) < 0.018
                if border:
                    ma.extend((208, 218, 234)); mr.extend((58, 58, 58))
                else:
                    sheen = max(0.0, math.sin(2.0 * math.pi * (u * 2.0 + v * 1.0 + (n1 - 0.5) * 0.08))) ** 3
                    if ci_p % 2 == 0:
                        # Bright tall silvered mirror panel
                        ma.extend((_clamp_u8(138 + sheen * 54 + (n2 - 0.5) * 14), _clamp_u8(146 + sheen * 56 + (n2 - 0.5) * 14), _clamp_u8(168 + sheen * 58 + (n2 - 0.5) * 16)))
                        rg0 = _clamp_u8(42 + (1.0 - sheen) * 32); mr.extend((rg0, rg0, rg0))
                    else:
                        # Dark smoked crimson-glass panel
                        ma.extend((_clamp_u8(62 + sheen * 48 + (n2 - 0.5) * 12), _clamp_u8(30 + sheen * 22 + (n2 - 0.5) * 10), _clamp_u8(48 + sheen * 32 + (n2 - 0.5) * 12)))
                        rg0 = _clamp_u8(54 + (1.0 - sheen) * 38); mr.extend((rg0, rg0, rg0))
            elif room_id == "f75_riftmason_orrery":
                # F75: BIG CRACKED SLABS of different sizes (Voronoi, NO rows!) w/ thin VIOLET light in some cracks!
                _, f2_d, ci_v = _voronoi_toroidal(u, v, v_pts)
                f1_d, f2_d, ci_v = _voronoi_toroidal(u + (n1 - 0.5) * 0.04, v + (n2 - 0.5) * 0.04, v_pts)
                edge = f2_d - f1_d
                lit_crack = (ci_v in (0, 2, 5))
                if edge < 0.022:
                    if lit_crack:
                        ma.extend((164, 91, 255)); mr.extend((82, 82, 82))
                    else:
                        ma.extend((52, 50, 62)); mr.extend((232, 232, 232))
                elif edge < 0.040 and lit_crack:
                    ma.extend((_clamp_u8(c_main[0] + 44), _clamp_u8(c_main[1] + 22), _clamp_u8(c_main[2] + 74))); mr.extend((162, 162, 162))
                else:
                    sv = (_hash2(ci_v, 11, so + 55) - 0.5) * 32.0
                    ma.extend((_clamp_u8(c_main[0] + sv + (n1 - 0.5) * 24.0), _clamp_u8(c_main[1] + sv + (n1 - 0.5) * 22.0), _clamp_u8(c_main[2] + sv + (n1 - 0.5) * 28.0)))
                    rg0 = _clamp_u8(192 + (n2 - 0.5) * 46.0); mr.extend((rg0, rg0, rg0))
            else:
                # F100: SMOOTH PALE MARBLE, fluted vertical relief, minimal joints, sparse subtle architectural gold veins (~1/3 coverage!)
                flute = 0.5 + 0.5 * math.cos(2.0 * math.pi * u * 8.0)
                vein = math.sin(2.0 * math.pi * (u * 1.0 + v * 1.0 + (n1 - 0.5) * 1.35 + (n2 - 0.5) * 0.35))
                is_gold = (vein > 0.986) or (min(v, 1.0 - v) < 0.006)
                if is_gold:
                    ma.extend((202, 170, 96)); mr.extend((74, 74, 74))
                else:
                    shade = 0.90 + (flute - 0.5) * 0.16 + (n1 - 0.5) * 0.18 + (n2 - 0.5) * 0.08
                    ma.extend((_clamp_u8(178 * shade), _clamp_u8(176 * shade), _clamp_u8(184 * shade)))
                    rg0 = _clamp_u8(94 + (1.0 - flute) * 28 + (n2 - 0.5) * 24); mr.extend((rg0, rg0, rg0))
            # Trim: brushed metal / carved stone
            u2, v2 = (u * 2.0) % 1.0, (v * 2.0) % 1.0
            ed_d = min(u2, 1.0 - u2, v2, 1.0 - v2)
            edge_hl = max(0.0, 1.0 - ed_d / 0.16) ** 2
            ts = 0.94 + (n2 - 0.5) * 0.07 + 0.06 * math.sin(2.0 * math.pi * (u + v)) + 0.24 * edge_hl
            ta.extend((_clamp_u8(c_trim[0] * ts + 18.0 * edge_hl), _clamp_u8(c_trim[1] * ts + 16.0 * edge_hl), _clamp_u8(c_trim[2] * ts + 12.0 * edge_hl)))
            rg1 = _clamp_u8(94 - 46 * edge_hl + 14 * (0.5 - n2)); tr.extend((rg1, rg1, rg1))
            # Floor: THIN softer joints (0.020) closer to stone color & VARIED slab widths per row!
            gx_f = u * cols_f + (0.37 if ri_f % 2 else 0.0); ci_f = int(math.floor(gx_f)) % cols_f; fx_f = gx_f - math.floor(gx_f)
            if min(fx_f, 1.0 - fx_f, fy_f, 1.0 - fy_f) < 0.020:
                fa.extend((_clamp_u8(c_floor[0] * 0.68), _clamp_u8(c_floor[1] * 0.68), _clamp_u8(c_floor[2] * 0.68))); fr.extend((232, 232, 232))
            else:
                sv = (_hash2(ci_f, ri_f, so + 99) - 0.5) * 28.0
                fa.extend((_clamp_u8(c_floor[0] + sv + (n1 - 0.5) * 20.0), _clamp_u8(c_floor[1] + sv + (n1 - 0.5) * 19.0), _clamp_u8(c_floor[2] + sv + (n1 - 0.5) * 21.0)))
                rgf = _clamp_u8(206 + (n2 - 0.5) * 34.0); fr.extend((rgf, rgf, rgf))
            # Roof: DISTINCT large riveted iron plates / heavy planks / vaulted coffer slabs (mat_idx=4!)
            gx_r = u * 2.0; ci_r = int(math.floor(gx_r)) % 2; fx_r = gx_r - math.floor(gx_r)
            seam = min(fx_r, 1.0 - fx_r, fy_r, 1.0 - fy_r) < 0.020
            rivet = 1.0 if ((abs(fx_r - 0.1) < 0.02 or abs(fx_r - 0.9) < 0.02) and (abs(fy_r - 0.1) < 0.02 or abs(fy_r - 0.9) < 0.02)) else 0.0
            if seam:
                ra.extend((_clamp_u8(c_roof[0] * 0.58), _clamp_u8(c_roof[1] * 0.58), _clamp_u8(c_roof[2] * 0.58))); rr.extend((222, 222, 222))
            else:
                rv = (_hash2(ci_r, ri_r, so + 211) - 0.5) * 28.0 + rivet * 24.0
                ra.extend((_clamp_u8(c_roof[0] + rv + (n1 - 0.5) * 26.0), _clamp_u8(c_roof[1] + rv + (n1 - 0.5) * 26.0), _clamp_u8(c_roof[2] + rv + (n1 - 0.5) * 28.0)))
                rgr = _clamp_u8(136 + (n2 - 0.5) * 44.0); rr.extend((rgr, rgr, rgr))
        rma.append(bytes(ma)); rmr.append(bytes(mr)); rta.append(bytes(ta)); rtr.append(bytes(tr))
        rfa.append(bytes(fa)); rfr.append(bytes(fr)); rra.append(bytes(ra)); rrr.append(bytes(rr))
    return {
        f"{room_id}_main_albedo.png": _encode_png_rgb(size, size, rma),
        f"{room_id}_main_roughness.png": _encode_png_rgb(size, size, rmr),
        f"{room_id}_trim_albedo.png": _encode_png_rgb(size, size, rta),
        f"{room_id}_trim_roughness.png": _encode_png_rgb(size, size, rtr),
        f"{room_id}_floor_albedo.png": _encode_png_rgb(size, size, rfa),
        f"{room_id}_floor_roughness.png": _encode_png_rgb(size, size, rfr),
        f"{room_id}_roof_albedo.png": _encode_png_rgb(size, size, rra),
        f"{room_id}_roof_roughness.png": _encode_png_rgb(size, size, rrr),
    }


def layout_summary(room_id: str) -> dict[str, Any]:
    spec = ROOM_SPECS[room_id]; rm, rf = spec.builder()
    rt, ft = sum(len(m.tris) for m in rm.values()), sum(len(m.tris) for m in rf.values())
    eb, gb = [0.0, -spec.depth * 0.5 + 10.0, 0.0], [0.0, spec.depth * 0.5 - 20.0, 0.0]
    return {
        "assetId": spec.room_id, "displayName": spec.display_name, "floor": spec.floor, "bossName": spec.boss_name,
        "shapeTag": spec.shape_tag, "status": "SCULPTED_BOSS_ROOM_V3_UNTESTED_IN_BLENDER",
        "containsFalseSummitReveal": spec.contains_false_summit_reveal,
        "widthStuds": spec.width, "depthStuds": spec.depth, "heightStuds": spec.height,
        "minOpenCombatCircleDiameter": 64.0, "minWalkablePathWidth": 10.0, "floorWarningMarks": False,
        "centerpiece": spec.centerpiece_note, "palette": spec.palette,
        "roomTriangles": rt, "roofTriangles": ft, "builtTriangles": rt + ft, "triangleBudget": 16000,
        "markers": {"entryPointBlender": eb, "entryPointRoblox": blender_to_roblox_vec(eb), "northGateBlender": gb, "northGateRoblox": blender_to_roblox_vec(gb)},
        "collisionProxies": [{"name": n, "centerBlender": list(c), "sizeBlender": list(sz), "centerRoblox": blender_to_roblox_vec(c), "sizeRoblox": [sz[0], sz[2], sz[1]]} for n, c, sz in spec.collision_proxies],
        "lights": list(spec.lights), "roomMeshNames": sorted(rm.keys()), "roofMeshNames": sorted(rf.keys()),
    }


def _hex_rgba(h: str) -> tuple[float, float, float, float]:
    h = h.lstrip("#"); s = [int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]
    lin = lambda c: c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (lin(s[0]), lin(s[1]), lin(s[2]), 1.0)


def _generate_one(room_id: str, out_dir: Path, seed: int) -> dict[str, Any]:
    if not IN_BLENDER:
        raise RuntimeError("Blender required")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    spec = ROOM_SPECS[room_id]; rd = out_dir / room_id; td, ed = rd / "textures", rd / "exports"
    td.mkdir(parents=True, exist_ok=True); ed.mkdir(parents=True, exist_ok=True)
    pngs = generate_texture_pngs(room_id, 256, seed)
    for fn, d in pngs.items():
        (td / fn).write_bytes(d)

    def tmat(nm, ap, rp, met):
        m = bpy.data.materials.new(nm); m.use_nodes = True; nt = m.node_tree; bs = nt.nodes.get("Principled BSDF")
        bs.inputs["Metallic"].default_value = met
        ia = bpy.data.images.load(str(ap), check_existing=True); ia.colorspace_settings.name = "sRGB"; ia.pack()
        ta = nt.nodes.new("ShaderNodeTexImage"); ta.image = ia; nt.links.new(ta.outputs["Color"], bs.inputs["Base Color"])
        ir = bpy.data.images.load(str(rp), check_existing=True); ir.colorspace_settings.name = "Non-Color"; ir.pack()
        tr = nt.nodes.new("ShaderNodeTexImage"); tr.image = ir; nt.links.new(tr.outputs["Color"], bs.inputs["Roughness"])
        return m

    am = bpy.data.materials.new(f"{room_id}_accent"); am.use_nodes = True; ab = am.node_tree.nodes.get("Principled BSDF")
    ab.inputs["Base Color"].default_value = _hex_rgba(spec.palette["accent"]); ab.inputs["Emission Color"].default_value = _hex_rgba(spec.palette["accent"]); ab.inputs["Emission Strength"].default_value = 2.6
    mats = (
        tmat(f"{room_id}_main", td / f"{room_id}_main_albedo.png", td / f"{room_id}_main_roughness.png", 0.06),
        tmat(f"{room_id}_trim", td / f"{room_id}_trim_albedo.png", td / f"{room_id}_trim_roughness.png", 0.82),
        am,
        tmat(f"{room_id}_floor", td / f"{room_id}_floor_albedo.png", td / f"{room_id}_floor_roughness.png", 0.04),
        tmat(f"{room_id}_roof", td / f"{room_id}_roof_albedo.png", td / f"{room_id}_roof_roughness.png", 0.28),
    )
    cr, cf = bpy.data.collections.new("Room"), bpy.data.collections.new("RoofVisual")
    bpy.context.scene.collection.children.link(cr); bpy.context.scene.collection.children.link(cf)
    rm, rf = spec.builder()

    def emit(nm, mb, col):
        bm = bmesh.new(); bv = [bm.verts.new(v) for v in mb.verts]
        for (a, b, c), mi in zip(mb.tris, mb.mat_ids):
            try:
                f = bm.faces.new((bv[a], bv[b], bv[c])); f.material_index = mi
            except ValueError:
                pass
        bm.normal_update(); uv = bm.loops.layers.uv.verify()
        for f in bm.faces:
            ax, ay, az = abs(f.normal.x), abs(f.normal.y), abs(f.normal.z)
            for loop in f.loops:
                co = loop.vert.co; loop[uv].uv = (co.x * 0.06, co.y * 0.06) if (az >= ax and az >= ay) else ((co.y * 0.05, co.z * 0.07) if ax >= ay else (co.x * 0.05, co.z * 0.07))
        mesh = bpy.data.meshes.new(nm); bm.to_mesh(mesh); bm.free()
        for m in mats:
            mesh.materials.append(m)
        o = bpy.data.objects.new(nm, mesh); col.objects.link(o); return o

    ro = [emit(n, m, cr) for n, m in rm.items()]
    fo = [emit(n, m, cf) for n, m in rf.items()]
    for ls in spec.lights:
        ld = bpy.data.lights.new(ls["name"], type=ls["type"]); ld.color = _hex_rgba(ls["color"])[:3]; ld.energy = ls["energy"]; ld.use_shadow = bool(ls["shadowed"])
        lo = bpy.data.objects.new(ls["name"], ld); lo.location = tuple(ls["positionBlender"]); bpy.context.scene.collection.objects.link(lo)
    bpy.ops.wm.save_as_mainfile(filepath=str(ed / f"{room_id}.blend"))
    for pth, objs in ((ed / f"{room_id}.glb", ro), (ed / f"{room_id}_roof.glb", fo)):
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.export_scene.gltf(filepath=str(pth), export_format="GLB", use_selection=True, export_yup=True, export_apply=True)
    man = layout_summary(room_id); man["status"] = "GENERATED_IN_BLENDER"
    (rd / "PROPOSED_IMPORT_MANIFEST.json").write_text(json.dumps(man, indent=2) + "\n", encoding="utf-8")
    return man


def main() -> None:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:]
    p = argparse.ArgumentParser()
    p.add_argument("--room", choices=("all",) + DEFAULT_ROOMS, default="all")
    p.add_argument("--out-dir", default="/tmp/ascend-test/art08h_boss_rooms")
    p.add_argument("--seed", type=int, default=2026)
    p.add_argument("--print-layout-json", action="store_true")
    a = p.parse_args(argv); targets = list(DEFAULT_ROOMS) if a.room == "all" else [a.room]
    if a.print_layout_json:
        print(json.dumps({r: layout_summary(r) for r in targets}, indent=2)); return
    print(json.dumps({"generated": [_generate_one(r, Path(a.out_dir), a.seed)["assetId"] for r in targets]}, indent=2))


if __name__ == "__main__":
    main()
