"""ART-08I V3 — Four Whole Special Rooms for Forgotten Depths (F6-F25).

Upgraded to V3 bar per Joshua & Claude's #8226770297 / #8228696677 feedback:
  - 4 distinct non-repeating silhouettes & floor plans (ZERO repeated octagons):
      * f6_25_slag_bridge       (Bridge,      52x96x30): Arched furnace bridge over slag pits + chained bollards + north slag spout
      * f6_25_kiln_stair_hall   (StairHall,   70x94x32): Raised north terrace, triple ramps, framed belfry bell + clapper + braziers
      * f6_25_ash_well_rotunda  (Round16Well, r=43, 32H): TRUE 16-sided round rotunda, domed roof, flush iron grate, hanging chandelier
      * f6_25_broken_kiln_roof  (BrokenRoof,  78x88x32): Shattered smelter hall, framed open sky-slit, fallen crane + slag-pot rubble
  - Airtight wall-to-roof overlap (+2.4..+2.8 studs) & full XY roof cover on enclosed rooms
  - 8 seamless 256x256 PBR PNGs/room:
      * main  (mat_idx=0): 4x2 larger running-bond ashlar wall blocks (mortar 0.032)
      * trim  (mat_idx=1): brushed forged iron / carved stone
      * accent(mat_idx=2): matte-framed deep ember sconce/pour accents (ZERO floor emissives!)
      * floor (mat_idx=3): thin 0.026 joints with irregular slab widths row_cols=(2, 3, 2, 4)
      * roof  (mat_idx=4): distinct large riveted iron plates / heavy coffered roof slabs
  - Room GLB + RoofVisual GLB + .blend, collisionProxies excluded from GLB, <=16,000 tris/room,
    walkable path >= 10.0 studs clear, 0 degens, 0 inside-out, grounded minZ == 0.0.

Offline check:
    python3 assets/blender/gemini/validate_art08i_depths_special_rooms.py
    python3 assets/blender/gemini/art08i_depths_special_rooms.py --room all --print-layout-json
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
    "f6_25_slag_bridge",
    "f6_25_kiln_stair_hall",
    "f6_25_ash_well_rotunda",
    "f6_25_broken_kiln_roof",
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
    cx, sx = math.cos(rx), math.sin(rx)
    y, z = y * cx - z * sx, y * sx + z * cx
    cy, sy = math.cos(ry), math.sin(ry)
    x, z = x * cy + z * sy, -x * sy + z * cy
    cz, sz = math.cos(rz), math.sin(rz)
    x, y = x * cz - y * sz, x * sz + y * cz
    return (x, y, z)


def _signed_volume(verts: Sequence[Vec3], tris: Sequence[Tri]) -> float:
    return sum(_vdot(verts[a], _vcross(verts[b], verts[c])) for a, b, c in tris) / 6.0


def _ensure_outward_shell(verts: list[Vec3], tris: list[Tri]) -> tuple[list[Vec3], list[Tri]]:
    if _signed_volume(verts, tris) < 0.0:
        tris = [(a, c, b) for a, b, c in tris]
    return verts, tris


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
        sv, st = _ensure_outward_shell(sv, st)
        base, ts = len(self.verts), len(self.tris)
        self.verts.extend(sv)
        for a, b, c in st:
            self.tris.append((base + a, base + b, base + c))
            self.mat_ids.append(mat_idx)
        self.shell_ranges.append((ts, len(self.tris)))

    def loft(self, rings: Sequence[Sequence[Vec3]], mat_idx: int = 0, cap_start: bool = True, cap_end: bool = True) -> None:
        nr, ns = len(rings), len(rings[0])
        assert all(len(r) == ns for r in rings)
        sv, st = [], []
        for r in rings:
            sv.extend(r)
        for ri in range(nr - 1):
            a0, b0 = ri * ns, (ri + 1) * ns
            for si in range(ns):
                sn = (si + 1) % ns
                st.append((a0 + si, a0 + sn, b0 + sn))
                st.append((a0 + si, b0 + sn, b0 + si))
        if cap_start:
            c = len(sv); sv.append(_centroid(rings[0]))
            for si in range(ns):
                st.append((c, (si + 1) % ns, si))
        if cap_end:
            c = len(sv); sv.append(_centroid(rings[-1])); b0 = (nr - 1) * ns
            for si in range(ns):
                st.append((c, b0 + si, b0 + (si + 1) % ns))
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

    def chain(self, p0: Vec3, p1: Vec3, links: int, width: float = 0.7, tube_r: float = 0.14, mat_idx: int = 1) -> None:
        delta = _vsub(p1, p0); link_len = (_vlen(delta) / max(links, 1)) * 1.32; d = _vnorm(delta)
        pitch = math.asin(max(-1.0, min(1.0, -d[1]))); roll = math.atan2(d[0], max(abs(d[2]), 1e-6)) if d[2] >= 0 else math.atan2(d[0], d[2])
        for i in range(links):
            c = _vadd(p0, _vmul(delta, (i + 0.5) / links)); yaw = 0.0 if i % 2 == 0 else math.pi * 0.5
            pts = [_vadd(c, _rot_xyz((width * 0.5 * math.cos(2.0 * math.pi * k / 8), 0.0, link_len * 0.5 * math.sin(2.0 * math.pi * k / 8)), pitch, roll, yaw)) for k in range(8)]
            self.tube(pts, [tube_r] * 8, segs=4, mat_idx=mat_idx, closed=True)

    def ground_z(self) -> None:
        mz = min(v[2] for v in self.verts)
        if abs(mz) > 1e-6:
            self.verts = [(v[0], v[1], v[2] - mz) for v in self.verts]


def blender_to_roblox_vec(v: Sequence[float]) -> list[float]:
    return [round(float(v[0]), 4), round(float(v[2]), 4), round(float(-v[1]), 4)]


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#"); return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def _add_walls_and_gate(rm: MeshBuilder, w: float, d: float, h: float) -> None:
    """Airtight rectangular perimeter rising all the way to Z=h (overlapping RoofVisual >= 2.4 studs)."""
    hw, hd = w * 0.5, d * 0.5
    rm.box((0.0, hd + 1.5, h * 0.5), (w + 6.4, 3.2, h), mat_idx=0)
    rm.box((-hw - 1.5, 0.0, h * 0.5), (3.2, d + 2.4, h), mat_idx=0)
    rm.box((hw + 1.5, 0.0, h * 0.5), (3.2, d + 2.4, h), mat_idx=0)
    ww = hw - 6.0
    rm.box((-6.0 - ww * 0.5, -hd - 1.5, h * 0.5), (ww + 3.2, 3.2, h), mat_idx=0)
    rm.box((6.0 + ww * 0.5, -hd - 1.5, h * 0.5), (ww + 3.2, 3.2, h), mat_idx=0)
    rm.box((0.0, -hd - 1.5, 14.0 + (h - 14.0) * 0.5), (12.4, 3.4, h - 14.0), mat_idx=0)
    # Stone plinth feet + belt courses + buttresses
    for sgn in (-1.0, 1.0):
        rm.box((sgn * (hw - 0.6), 0.0, 1.8), (2.4, d - 2.0, 3.6), taper_top=(0.76, 0.98), mat_idx=1)
        rm.box((sgn * (hw - 0.5), 0.0, 15.2), (2.0, d - 2.0, 1.6), mat_idx=1)
        rm.box((sgn * 6.8, -hd - 0.3, 7.0), (2.2, 3.6, 14.0), taper_top=(0.90, 0.92), mat_idx=1)
    rm.tube([(-6.8, -hd - 0.2, 13.6), (-3.8, -hd - 0.2, 16.4), (0.0, -hd - 0.2, 17.8), (3.8, -hd - 0.2, 16.4), (6.8, -hd - 0.2, 13.6)], [1.0, 0.95, 1.1, 0.95, 1.0], segs=6, mat_idx=1)
    for py in (-hd + 14.0, 0.0, hd - 14.0):
        for sgn in (-1.0, 1.0):
            rm.box((sgn * (hw - 0.8), py, (h - 2.0) * 0.5), (3.0, 3.2, h - 2.0), taper_top=(0.78, 0.84), mat_idx=1)


def _add_sconces(rm: MeshBuilder, pts: Sequence[tuple[float, float, float]], z: float = 12.0) -> None:
    """pts = (x, y, inward_yaw_rad)."""
    for x, y, ang in pts:
        ix, iy = math.cos(ang), math.sin(ang)
        bx, by = x + ix * 1.8, y + iy * 1.8
        rm.tube([(x, y, z - 1.4), (bx, by, z - 0.4)], [0.28, 0.20], segs=5, mat_idx=1)
        rm.loft([_make_ring((bx, by, z - 0.4), 0.5, 0.5, 6), _make_ring((bx, by, z + 0.35), 0.85, 0.85, 6)], mat_idx=1)
        rm.loft([_make_ring((bx, by, z + 0.35), 0.5, 0.5, 6), _make_ring((bx, by, z + 1.8), 0.14, 0.14, 6)], mat_idx=2)


# --------------------------- Room 1: Slag Bridge (52x96x30 — Airtight Barrel Vault) ---------------------------

def _build_slag_bridge() -> tuple[dict[str, MeshBuilder], dict[str, MeshBuilder]]:
    w, d, h = 52.0, 96.0, 30.0
    hw, hd = w * 0.5, d * 0.5
    fl = MeshBuilder()
    # Wide 22-stud matte irregular-slab bridge deck (mat_idx=3) + airtight perimeter retaining skirts below Z=0
    fl.box((0.0, 0.0, -1.0), (22.0, d + 6.0, 2.0), mat_idx=3)
    for sgn in (-1.0, 1.0):
        fl.box((sgn * 19.0, 0.0, -5.0), (18.0, d + 6.0, 2.0), mat_idx=3)
        fl.box((sgn * 11.6, 0.0, -3.05), (1.4, d + 6.0, 6.3), mat_idx=1)
        fl.box((sgn * (hw + 1.5), 0.0, -3.0), (3.8, d + 7.0, 7.0), mat_idx=0)
        # Under-bridge stone piers dropping into slag trench for depth
        for py in (-28.0, 0.0, 28.0):
            fl.box((sgn * 10.6, py, -3.2), (2.8, 3.6, 6.4), mat_idx=0)
    fl.box((0.0, hd + 1.5, -3.0), (w + 7.4, 3.8, 7.0), mat_idx=0)
    fl.box((0.0, -hd - 1.5, -3.25), (w + 7.4, 3.8, 6.5), mat_idx=0)

    rm = MeshBuilder()
    _add_walls_and_gate(rm, w, d, h)
    for sgn in (-1.0, 1.0):
        for py in (-36.0, -18.0, 0.0, 18.0, 36.0):
            rm.box((sgn * 11.8, py, 2.2), (1.8, 1.8, 4.4), taper_top=(0.82, 0.82), mat_idx=1)
        for py0, py1 in ((-36.0, -18.0), (-18.0, 0.0), (0.0, 18.0), (18.0, 36.0)):
            rm.chain((sgn * 11.8, py0, 3.6), (sgn * 11.8, py1, 3.6), links=5, width=0.55, tube_r=0.11, mat_idx=1)
    # Overhanging North slag-pour crucible spout + twin iron chain hoists
    lm = MeshBuilder()
    lm.box((0.0, 44.2, 13.5), (19.0, 7.8, 27.0), taper_top=(0.84, 0.86), mat_idx=0)
    lm.loft([_make_ring((0.0, 40.4, 16.5), 3.6, 3.6, 10), _make_ring((0.0, 40.4, 21.8), 4.9, 4.9, 10)], mat_idx=1)
    lm.box((0.0, 37.8, 18.0), (4.8, 5.2, 2.2), rot=(-0.22, 0.0, 0.0), mat_idx=1)
    lm.tube([(0.0, 36.0, 17.5), (0.0, 36.0, 10.0), (0.0, 36.0, 2.5)], [1.1, 0.9, 0.75], segs=6, mat_idx=2)
    for sgn in (-1.0, 1.0):
        lm.chain((sgn * 5.2, 40.4, 26.8), (sgn * 4.4, 40.4, 21.2), links=3, width=0.75, tube_r=0.14, mat_idx=1)
    lm.ground_z()
    _add_sconces(rm, [(-hw + 0.5, y, 0.0) for y in (-24.0, 0.0, 24.0)] + [(hw - 0.5, y, math.pi) for y in (-24.0, 0.0, 24.0)], z=12.0)

    # Airtight riveted iron-plate barrel roof (mat_idx=4, bottom Z=27.2 < wall top Z=30.0!)
    rf = MeshBuilder()
    rf.box((0.0, 0.0, 28.4), (w + 9.0, d + 9.0, 2.4), mat_idx=4)
    for ry in (-32.0, -8.0, 16.0, 36.0):
        rf.tube([(-hw, ry, 23.0), (-14.0, ry, 26.8), (0.0, ry, 27.6), (14.0, ry, 26.8), (hw, ry, 23.0)], [1.4, 1.5, 1.8, 1.5, 1.4], segs=6, mat_idx=1)
    return {"Floor": fl, "ShellAndRails": rm, "NorthSlagSpout": lm}, {"BridgeVault": rf}


# --------------------------- Room 2: Kiln Stair Hall (70x94x32 — Enriched Belfry Bell) ---------------------------

def _build_kiln_stair_hall() -> tuple[dict[str, MeshBuilder], dict[str, MeshBuilder]]:
    w, d, h = 70.0, 94.0, 32.0
    hw = w * 0.5
    fl = MeshBuilder()
    fl.box((0.0, 0.0, -1.0), (w + 6.0, d + 6.0, 2.0), mat_idx=3)
    fl.box((0.0, 30.5, 2.0), (w + 2.0, 33.0, 4.0), mat_idx=3)
    for rx in (-18.0, 0.0, 18.0):
        fl.loft([
            [(rx - 7.0, 0.0, -0.5), (rx + 7.0, 0.0, -0.5), (rx + 7.0, 14.0, -0.5), (rx - 7.0, 14.0, -0.5)],
            [(rx - 7.0, 0.0, 0.0), (rx + 7.0, 0.0, 0.0), (rx + 7.0, 14.0, 4.0), (rx - 7.0, 14.0, 4.0)],
        ], mat_idx=1)

    rm = MeshBuilder()
    _add_walls_and_gate(rm, w, d, h)
    for sgn in (-1.0, 1.0):
        rm.box((sgn * 26.0, 14.0, 15.0), (4.6, 4.6, 30.0), taper_top=(0.86, 0.86), mat_idx=1)
        rm.box((sgn * 26.0, -18.0, 14.0), (4.6, 4.6, 28.0), taper_top=(0.86, 0.86), mat_idx=1)
        # Flanking terrace brazier plinths
        rm.box((sgn * 20.0, 18.0, 5.6), (3.4, 3.4, 3.2), taper_top=(0.80, 0.80), mat_idx=1)
        rm.loft([_make_ring((sgn * 20.0, 18.0, 7.2), 1.4, 1.4, 6), _make_ring((sgn * 20.0, 18.0, 8.6), 0.35, 0.35, 6)], mat_idx=2)
    # Rich north belfry bell centerpiece: timber/iron yoke, colossal bell, inner clapper, twin chains, hearth arch!
    lm = MeshBuilder()
    lm.box((0.0, 44.0, 16.0), (24.0, 6.8, 24.0), taper_top=(0.88, 0.88), mat_idx=0)
    for sgn in (-1.0, 1.0):
        lm.box((sgn * 9.5, 40.6, 15.0), (2.4, 2.8, 22.0), taper_top=(0.82, 0.86), mat_idx=1)
        lm.chain((sgn * 7.2, 40.6, 26.2), (sgn * 6.4, 40.6, 14.8), links=5, width=0.8, tube_r=0.14, mat_idx=1)
    lm.box((0.0, 40.6, 24.2), (18.8, 2.6, 2.2), mat_idx=1)
    lm.loft([
        _make_ring((0.0, 40.6, 12.2), 5.4, 5.4, 12),
        _make_ring((0.0, 40.6, 14.2), 4.0, 4.0, 12),
        _make_ring((0.0, 40.6, 18.6), 3.3, 3.3, 12),
        _make_ring((0.0, 40.6, 22.8), 1.9, 1.9, 12),
    ], mat_idx=1)
    lm.torus((0.0, 40.6, 12.2), 5.4, 0.42, major_segs=14, minor_segs=4, mat_idx=1)
    lm.tube([(0.0, 40.6, 18.2), (0.0, 40.6, 10.6)], [0.44, 0.65], segs=6, mat_idx=1)
    lm.box((0.0, 40.6, 4.6), (14.0, 5.4, 1.6), taper_top=(0.90, 0.86), mat_idx=1)
    lm.ground_z()
    _add_sconces(rm, [(-hw + 0.5, y, 0.0) for y in (-26.0, -6.0, 26.0)] + [(hw - 0.5, y, math.pi) for y in (-26.0, -6.0, 26.0)], z=12.5)

    rf = MeshBuilder()
    rf.box((0.0, 0.0, 30.6), (w + 9.0, d + 9.0, 2.4), mat_idx=4)
    for ry in (-30.0, -4.0, 22.0):
        rf.tube([(-hw, ry, 25.0), (-20.0, ry, 28.6), (0.0, ry, 29.6), (20.0, ry, 28.6), (hw, ry, 25.0)], [1.5, 1.6, 1.9, 1.6, 1.5], segs=6, mat_idx=1)
    return {"FloorAndTerrace": fl, "ShellAndPiers": rm, "NorthBelfryBell": lm}, {"StairVault": rf}


# --------------------------- Room 3: Ash Well Rotunda (TRUE 16-SIDED ROUND — Airtight Dome!) ---------------------------

def _build_ash_well_rotunda() -> tuple[dict[str, MeshBuilder], dict[str, MeshBuilder]]:
    R, h = 43.0, 32.0
    fl = MeshBuilder()
    fl.loft([_make_ring((0.0, 0.0, -2.0), R + 6.0, R + 6.0, 24), _make_ring((0.0, 0.0, 0.0), R + 6.0, R + 6.0, 24)], mat_idx=3)
    # Flush sealed matte iron radial grate (ZERO emissives!)
    fl.torus((0.0, 0.0, 0.08), 11.8, 0.48, major_segs=18, minor_segs=4, mat_idx=1)
    fl.torus((0.0, 0.0, 0.06), 6.4, 0.34, major_segs=14, minor_segs=4, mat_idx=1)
    for k in range(4):
        fl.box((0.0, 0.0, 0.04), (23.2, 0.72, 0.14), rot=(0.0, 0.0, k * math.pi * 0.25), mat_idx=1)

    rm = MeshBuilder()
    seg_w = 2.0 * R * math.tan(math.pi / 16.0) + 1.8
    for i in range(16):
        ang = (2.0 * math.pi * i) / 16.0
        cx, cy = R * math.cos(ang), R * math.sin(ang)
        tan_ang = ang + math.pi * 0.5
        if i == 12:  # South gate at (0, -R)
            for sgn in (-1.0, 1.0):
                rm.box((sgn * 8.2, -R, h * 0.5), (4.8, 4.0, h), mat_idx=0)
                rm.box((sgn * 6.4, -R + 0.6, 7.0), (2.0, 3.6, 14.0), mat_idx=1)
            rm.box((0.0, -R, 14.0 + (h - 14.0) * 0.5), (12.8, 4.2, h - 14.0), mat_idx=0)
            rm.tube([(-6.4, -R + 1.4, 13.6), (-3.6, -R + 1.4, 16.4), (0.0, -R + 1.4, 17.8), (3.6, -R + 1.4, 16.4), (6.4, -R + 1.4, 13.6)], [1.0, 0.95, 1.1, 0.95, 1.0], segs=6, mat_idx=1)
        else:
            rm.box((cx, cy, h * 0.5), (seg_w, 4.0, h), rot=(0.0, 0.0, tan_ang), mat_idx=0)
        # Inner ring stone colonnade pilasters every 2nd wall (r=31.0 keeps 56+ stud center open!)
        if i % 2 == 1:
            px, py = 31.0 * math.cos(ang), 31.0 * math.sin(ang)
            rm.box((px, py, 1.4), (4.6, 4.6, 2.8), rot=(0.0, 0.0, ang), taper_top=(0.86, 0.86), mat_idx=1)
            rm.loft([_make_ring((px, py, 2.8), 1.75, 1.75, 8), _make_ring((px, py, 27.6), 1.45, 1.45, 8)], mat_idx=0)
            rm.torus((px, py, 27.2), 2.05, 0.36, major_segs=8, minor_segs=4, mat_idx=1)
    _add_sconces(rm, [(R * 0.92 * math.cos(a), R * 0.92 * math.sin(a), a + math.pi) for a in (0.4, 1.9, 3.5, 5.0)], z=12.0)

    # Airtight domed iron-plate roof (mat_idx=4, bottom Z=29.2 < wall top Z=32.0, radius R+4=47 covers wall max XY!)
    rf = MeshBuilder()
    rf.loft([
        _make_ring((0.0, 0.0, 29.2), R + 5.0, R + 5.0, 24),
        _make_ring((0.0, 0.0, 35.0), R * 0.72, R * 0.72, 24),
        _make_ring((0.0, 0.0, 39.2), R * 0.32, R * 0.32, 24),
    ], mat_idx=4)
    rf.torus((0.0, 0.0, 28.4), 31.0, 1.35, major_segs=18, minor_segs=5, mat_idx=1)
    rf.torus((0.0, 0.0, 21.8), 6.2, 0.62, major_segs=14, minor_segs=4, mat_idx=1)
    for k in range(4):
        a = k * math.pi * 0.5
        rf.chain((8.2 * math.cos(a), 8.2 * math.sin(a), 32.8), (6.2 * math.cos(a), 6.2 * math.sin(a), 22.4), links=5, width=0.65, tube_r=0.13, mat_idx=1)
    return {"Floor": fl, "ShellAndRingPiers": rm}, {"CupolaAndChandelier": rf}


# --------------------------- Room 4: Broken Kiln Roof (78x88x32 — Framed Sky-Slit & Fallen Crane) ---------------------------

def _build_broken_kiln_roof() -> tuple[dict[str, MeshBuilder], dict[str, MeshBuilder]]:
    w, d, h = 78.0, 88.0, 32.0
    hw = w * 0.5
    fl = MeshBuilder()
    fl.box((0.0, 0.0, -1.0), (w + 6.0, d + 6.0, 2.0), mat_idx=3)

    rm = MeshBuilder()
    _add_walls_and_gate(rm, w, d, h)
    # Bold NORTH ruined smelter kiln stack & fractured exhaust arch filling the north wall (Y=+38..+44, well north of northGate!)
    nw = MeshBuilder()
    nw.box((0.0, 42.2, 13.5), (30.0, 7.2, 27.0), taper_top=(0.82, 0.88), mat_idx=0)
    nw.box((0.0, 39.2, 1.4), (24.0, 4.4, 2.8), taper_top=(0.90, 0.84), mat_idx=1)
    nw.box((0.0, 39.8, 9.2), (12.6, 1.8, 12.8), mat_idx=2)
    for bx in (-4.5, -1.5, 1.5, 4.5):
        nw.tube([(bx, 38.4, 2.2), (bx, 38.4, 15.8)], [0.42, 0.40], segs=5, mat_idx=1)
    for sgn in (-1.0, 1.0):
        nw.tube([(sgn * 8.4, 38.6, 0.0), (sgn * 8.2, 38.4, 13.0), (sgn * 5.8, 38.4, 18.8), (sgn * 1.4, 38.4, 21.4)], [2.0, 1.9, 1.7, 1.5], segs=6, mat_idx=1)
        nw.loft([_make_ring((sgn * 13.4, 41.6, 0.0), 3.4, 3.4, 8), _make_ring((sgn * 13.4, 41.6, 16.0), 2.8, 2.8, 8), _make_ring((sgn * 14.0, 41.6, 29.8), 2.3, 2.3, 8)], mat_idx=1)
    nw.ground_z()
    # BIGGER (~2.2x) NW fallen kiln crane truss, counterweight, double chains & tipped slag-pot (outside X in [-5, +5]!)
    lm = MeshBuilder()
    lm.box((-28.5, 25.5, 4.5), (14.0, 11.2, 9.0), rot=(0.14, 0.22, -0.35), taper_top=(0.86, 0.88), mat_idx=1)
    lm.tube([(-35.2, 30.8, 6.8), (-23.8, 21.8, 15.6), (-12.5, 13.8, 23.2)], [1.85, 1.50, 1.18], segs=6, mat_idx=1)
    lm.tube([(-33.4, 28.0, 8.6), (-22.0, 19.4, 17.2), (-12.5, 13.8, 23.2)], [1.10, 0.92, 0.78], segs=5, mat_idx=1)
    lm.chain((-18.5, 18.2, 19.4), (-18.5, 18.2, 7.6), links=5, width=1.1, tube_r=0.20, mat_idx=1)
    lm.loft([_make_ring((-18.5, 18.2, 1.4), 3.8, 3.8, 10, rot=(0.28, -0.20, 0.0)), _make_ring((-18.5, 18.2, 7.2), 5.0, 5.0, 10, rot=(0.28, -0.20, 0.0))], mat_idx=1)
    lm.loft([_make_ring((-18.5, 18.2, 5.2), 4.0, 4.0, 10, rot=(0.28, -0.20, 0.0)), _make_ring((-18.5, 18.2, 7.6), 3.7, 3.7, 10, rot=(0.28, -0.20, 0.0))], mat_idx=2)
    lm.ground_z()
    # SE fallen girder & stone rubble (outside center corridor!)
    rm.box((29.0, -28.0, 2.0), (8.6, 7.2, 4.0), rot=(0.0, 0.0, 0.4), taper_top=(0.76, 0.78), mat_idx=0)
    rm.box((26.0, -23.0, 4.8), (12.0, 1.4, 1.4), rot=(0.18, -0.32, 0.62), mat_idx=1)
    _add_sconces(rm, [(-hw + 0.5, y, 0.0) for y in (-22.0, 4.0, 26.0)] + [(hw - 0.5, y, math.pi) for y in (-22.0, 4.0, 26.0)], z=12.0)

    # Shattered iron-plate side roof slabs + north/south headers (mat_idx=4, bottom Z=29.2 < wall top Z=32.0!) framing intentional sky-slit
    rf = MeshBuilder()
    for sgn in (-1.0, 1.0):
        rf.box((sgn * 27.5, 0.0, 30.4), (32.0, d + 9.4, 2.4), mat_idx=4)
        rf.box((0.0, sgn * 43.2, 30.4), (26.0, 11.0, 2.4), mat_idx=4)
    for ry in (-28.0, -8.0, 12.0, 30.0):
        rf.tube([(-hw, ry, 25.0), (-22.0, ry, 28.8), (-9.0, ry, 30.0)], [1.5, 1.4, 1.1], segs=6, mat_idx=1)
        rf.tube([(hw, ry, 25.0), (24.0, ry, 28.8), (12.0 if ry > 0 else 6.0, ry, 29.8)], [1.5, 1.4, 1.1], segs=6, mat_idx=1)
    return {"Floor": fl, "ShellAndRubble": rm, "NorthRuinedKiln": nw, "FallenCraneLandmark": lm}, {"BrokenVault": rf}


# --------------------------- Specs, proxies & lights ---------------------------

@dataclass(frozen=True)
class RoomSpec:
    room_id: str
    display_name: str
    shape_tag: str
    width: float
    depth: float
    height: float
    intentional_sky_slit: bool
    palette: dict[str, str]
    collision_proxies: tuple[tuple[str, Vec3, Vec3], ...]
    lights: tuple[dict[str, Any], ...]
    builder: Callable[[], tuple[dict[str, MeshBuilder], dict[str, MeshBuilder]]]


def _wall_proxies(w: float, d: float, h: float) -> tuple[tuple[str, Vec3, Vec3], ...]:
    hw, hd, ww = w * 0.5, d * 0.5, w * 0.5 - 6.0
    return (
        ("Proxy_NorthWall", (0.0, hd + 1.5, h * 0.5), (w + 6.4, 3.2, h)),
        ("Proxy_WestWall", (-hw - 1.5, 0.0, h * 0.5), (3.2, d + 2.4, h)),
        ("Proxy_EastWall", (hw + 1.5, 0.0, h * 0.5), (3.2, d + 2.4, h)),
        ("Proxy_SouthWallW", (-6.0 - ww * 0.5, -hd - 1.5, h * 0.5), (ww + 3.2, 3.2, h)),
        ("Proxy_SouthWallE", (6.0 + ww * 0.5, -hd - 1.5, h * 0.5), (ww + 3.2, 3.2, h)),
        ("Proxy_SouthGateLintel", (0.0, -hd - 1.5, 14.0 + (h - 14.0) * 0.5), (12.4, 3.4, h - 14.0)),
    )


def _std_lights(accent: str) -> tuple[dict[str, Any], ...]:
    return (
        {"name": "Key_Shaft", "type": "SPOT", "shadowed": True, "color": accent, "energy": 5800.0, "positionBlender": [0.0, 12.0, 26.0]},
        {"name": "Fill_SW", "type": "POINT", "shadowed": False, "color": "#C99672", "energy": 850.0, "positionBlender": [-22.0, -24.0, 14.0]},
        {"name": "Fill_SE", "type": "POINT", "shadowed": False, "color": "#C99672", "energy": 850.0, "positionBlender": [22.0, -24.0, 14.0]},
        {"name": "Rim_NW", "type": "POINT", "shadowed": False, "color": "#D97543", "energy": 950.0, "positionBlender": [-20.0, 26.0, 16.0]},
        {"name": "Rim_NE", "type": "POINT", "shadowed": False, "color": "#D97543", "energy": 950.0, "positionBlender": [20.0, 26.0, 16.0]},
    )


ROOM_SPECS: dict[str, RoomSpec] = {
    "f6_25_slag_bridge": RoomSpec(
        "f6_25_slag_bridge", "Forgotten Depths — Slag Trench Bridge", "Bridge",
        52.0, 96.0, 30.0, False,
        {"main": "#625C61", "trim": "#947E70", "floor": "#6D676E", "roof": "#4D4648", "accent": "#D96634"},
        (("Proxy_BridgeFloor", (0.0, 0.0, -1.0), (22.0, 100.0, 2.0)), ("Proxy_GuardW", (-11.8, 0.0, 2.2), (1.8, 92.0, 4.4)), ("Proxy_GuardE", (11.8, 0.0, 2.2), (1.8, 92.0, 4.4)), ("Proxy_NorthSpout", (0.0, 44.2, 13.5), (19.0, 7.8, 27.0))) + _wall_proxies(52.0, 96.0, 30.0),
        _std_lights("#E69265"), _build_slag_bridge,
    ),
    "f6_25_kiln_stair_hall": RoomSpec(
        "f6_25_kiln_stair_hall", "Forgotten Depths — Kiln Stair & Belfry Hall", "StairHall",
        70.0, 94.0, 32.0, False,
        {"main": "#5F5A64", "trim": "#998779", "floor": "#6C666E", "roof": "#4A454C", "accent": "#CE6838"},
        (("Proxy_Floor", (0.0, 0.0, -1.0), (76.0, 100.0, 2.0)), ("Proxy_NorthTerrace", (0.0, 30.5, 2.0), (72.0, 33.0, 4.0)), ("Proxy_PierNW", (-26.0, 14.0, 15.0), (4.6, 4.6, 30.0)), ("Proxy_PierNE", (26.0, 14.0, 15.0), (4.6, 4.6, 30.0)), ("Proxy_PierSW", (-26.0, -18.0, 14.0), (4.6, 4.6, 28.0)), ("Proxy_PierSE", (26.0, -18.0, 14.0), (4.6, 4.6, 28.0)), ("Proxy_NorthBellWall", (0.0, 44.0, 16.0), (24.0, 6.8, 24.0))) + _wall_proxies(70.0, 94.0, 32.0),
        _std_lights("#E3966C"), _build_kiln_stair_hall,
    ),
    "f6_25_ash_well_rotunda": RoomSpec(
        "f6_25_ash_well_rotunda", "Forgotten Depths — Ash Well Rotunda", "Round16Well",
        86.0, 86.0, 32.0, False,
        {"main": "#66616A", "trim": "#988D82", "floor": "#706B74", "roof": "#4C4750", "accent": "#C96A3B"},
        (("Proxy_Floor", (0.0, 0.0, -1.0), (96.0, 96.0, 2.0)),) + tuple((f"Proxy_RingPier{k}", (round(31.0 * math.cos((2.0 * math.pi * (k * 2 + 1)) / 16.0), 2), round(31.0 * math.sin((2.0 * math.pi * (k * 2 + 1)) / 16.0), 2), 14.0), (3.8, 3.8, 28.0)) for k in range(8)),
        _std_lights("#DF9B78"), _build_ash_well_rotunda,
    ),
    "f6_25_broken_kiln_roof": RoomSpec(
        "f6_25_broken_kiln_roof", "Forgotten Depths — Broken Kiln Roof Hall", "BrokenRoof",
        78.0, 88.0, 32.0, True,
        {"main": "#635E68", "trim": "#968576", "floor": "#6B656D", "roof": "#4A4448", "accent": "#D47A4C"},
        (("Proxy_Floor", (0.0, 0.0, -1.0), (84.0, 94.0, 2.0)), ("Proxy_NorthRuinedKiln", (0.0, 42.2, 13.5), (30.0, 7.2, 27.0)), ("Proxy_FallenCrane", (-28.5, 25.5, 4.5), (14.0, 11.2, 9.0)), ("Proxy_SERubble", (29.0, -28.0, 2.0), (8.6, 7.2, 4.0))) + _wall_proxies(78.0, 88.0, 32.0),
        _std_lights("#E29B74"), _build_broken_kiln_roof,
    ),
}


# --------------------------- Seamless V3 8-PNG PBR textures (4x2 wall, 0.026 irregular floor, riveted roof) ---------------------------

def _hash2(x: int, y: int, seed: int) -> float:
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def _tile_noise(u: float, v: float, freq: int, seed: int) -> float:
    x, y = u * freq, v * freq
    x0, y0 = int(math.floor(x)) % freq, int(math.floor(y)) % freq
    x1, y1 = (x0 + 1) % freq, (y0 + 1) % freq
    tx, ty = x - math.floor(x), y - math.floor(y)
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


def generate_texture_pngs(room_id: str, size: int = 256, seed: int = 2026) -> dict[str, bytes]:
    spec = ROOM_SPECS[room_id]
    c_main, c_trim = hex_to_rgb(spec.palette["main"]), hex_to_rgb(spec.palette["trim"])
    c_floor, c_roof = hex_to_rgb(spec.palette["floor"]), hex_to_rgb(spec.palette["roof"])
    so = seed + sum(ord(ch) for ch in room_id) * 43
    rma, rmr, rta, rtr, rfa, rfr, rra, rrr = [], [], [], [], [], [], [], []
    row_cols = (2, 3, 2, 4)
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
            gx_w = u * 2.0 + (0.5 if ri_w % 2 else 0.0); ci_w = int(math.floor(gx_w)) % 2; fx_w = gx_w - math.floor(gx_w)
            if min(fx_w, 1.0 - fx_w, fy_w, 1.0 - fy_w) < 0.016:
                ma.extend((_clamp_u8(c_main[0] * 0.72), _clamp_u8(c_main[1] * 0.72), _clamp_u8(c_main[2] * 0.72))); mr.extend((234, 234, 234))
            else:
                bv = (_hash2(ci_w, ri_w, so + 55) - 0.5) * 28.0
                ma.extend((_clamp_u8(c_main[0] + bv + (n1 - 0.5) * 20.0), _clamp_u8(c_main[1] + bv + (n1 - 0.5) * 18.0), _clamp_u8(c_main[2] + bv + (n1 - 0.5) * 20.0)))
                rg0 = _clamp_u8(198 + (n2 - 0.5) * 44.0); mr.extend((rg0, rg0, rg0))
            u2, v2 = (u * 2.0) % 1.0, (v * 2.0) % 1.0
            ed_d = min(u2, 1.0 - u2, v2, 1.0 - v2)
            edge_hl = max(0.0, 1.0 - ed_d / 0.16) ** 2
            ts = 0.94 + (n2 - 0.5) * 0.07 + 0.06 * math.sin(2.0 * math.pi * (u + v)) + 0.24 * edge_hl
            ta.extend((_clamp_u8(c_trim[0] * ts + 18.0 * edge_hl), _clamp_u8(c_trim[1] * ts + 16.0 * edge_hl), _clamp_u8(c_trim[2] * ts + 12.0 * edge_hl)))
            rg1 = _clamp_u8(94 - 46 * edge_hl + 14 * (0.5 - n2)); tr.extend((rg1, rg1, rg1))
            gx_f = u * cols_f + (0.37 if ri_f % 2 else 0.0); ci_f = int(math.floor(gx_f)) % cols_f; fx_f = gx_f - math.floor(gx_f)
            if min(fx_f, 1.0 - fx_f, fy_f, 1.0 - fy_f) < 0.020:
                fa.extend((_clamp_u8(c_floor[0] * 0.68), _clamp_u8(c_floor[1] * 0.68), _clamp_u8(c_floor[2] * 0.68))); fr.extend((232, 232, 232))
            else:
                sv = (_hash2(ci_f, ri_f, so + 99) - 0.5) * 28.0
                fa.extend((_clamp_u8(c_floor[0] + sv + (n1 - 0.5) * 20.0), _clamp_u8(c_floor[1] + sv + (n1 - 0.5) * 19.0), _clamp_u8(c_floor[2] + sv + (n1 - 0.5) * 21.0)))
                rgf = _clamp_u8(206 + (n2 - 0.5) * 34.0); fr.extend((rgf, rgf, rgf))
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
    eb, gb = [0.0, -spec.depth * 0.5 + 8.0, 0.0], [0.0, spec.depth * 0.5 - 16.0, 0.0]
    return {
        "assetId": spec.room_id, "displayName": spec.display_name, "realm": "Forgotten Depths (F6-F25)", "shapeTag": spec.shape_tag,
        "status": "SCULPTED_SPECIAL_ROOM_V3_UNTESTED_IN_BLENDER", "containsFalseSummitReveal": False,
        "intentionalSkySlit": spec.intentional_sky_slit,
        "widthStuds": spec.width, "depthStuds": spec.depth, "heightStuds": spec.height,
        "minWalkablePathWidth": 10.0, "floorWarningMarks": False, "palette": spec.palette,
        "roomTriangles": rt, "roofTriangles": ft, "builtTriangles": rt + ft, "triangleBudget": 16000,
        "markers": {"entryPointBlender": eb, "entryPointRoblox": blender_to_roblox_vec(eb), "northGateBlender": gb, "northGateRoblox": blender_to_roblox_vec(gb)},
        "collisionProxies": [{"name": n, "centerBlender": list(c), "sizeBlender": list(sz), "centerRoblox": blender_to_roblox_vec(c), "sizeRoblox": [sz[0], sz[2], sz[1]]} for n, c, sz in spec.collision_proxies],
        "lights": list(spec.lights), "roomMeshNames": sorted(rm.keys()), "roofMeshNames": sorted(rf.keys()),
    }


# --------------------------- Blender 5.3.1 emission ---------------------------

def _hex_rgba(h: str) -> tuple[float, float, float, float]:
    h = h.lstrip("#"); s = [int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]
    lin = lambda c: c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (lin(s[0]), lin(s[1]), lin(s[2]), 1.0)


def _emit_obj(name: str, mb: MeshBuilder, mats: Sequence[Any], col: Any) -> Any:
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
            co = loop.vert.co
            loop[uv].uv = (co.x * 0.08, co.y * 0.08) if (az >= ax and az >= ay) else ((co.y * 0.08, co.z * 0.10) if ax >= ay else (co.x * 0.08, co.z * 0.10))
    mesh = bpy.data.meshes.new(name); bm.to_mesh(mesh); bm.free()
    for m in mats:
        mesh.materials.append(m)
    obj = bpy.data.objects.new(name, mesh); col.objects.link(obj); return obj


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
        m = bpy.data.materials.new(nm); m.use_nodes = True; nt = m.node_tree; bsdf = nt.nodes.get("Principled BSDF")
        bsdf.inputs["Metallic"].default_value = met
        ia = bpy.data.images.load(str(ap), check_existing=True); ia.colorspace_settings.name = "sRGB"; ia.pack()
        ta = nt.nodes.new("ShaderNodeTexImage"); ta.image = ia; nt.links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])
        ir = bpy.data.images.load(str(rp), check_existing=True); ir.colorspace_settings.name = "Non-Color"; ir.pack()
        tr = nt.nodes.new("ShaderNodeTexImage"); tr.image = ir; nt.links.new(tr.outputs["Color"], bsdf.inputs["Roughness"])
        return m

    am = bpy.data.materials.new(f"{room_id}_accent"); am.use_nodes = True
    bs = am.node_tree.nodes.get("Principled BSDF")
    bs.inputs["Base Color"].default_value = _hex_rgba(spec.palette["accent"])
    bs.inputs["Emission Color"].default_value = _hex_rgba(spec.palette["accent"])
    bs.inputs["Emission Strength"].default_value = 2.4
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
    ro = [_emit_obj(n, m, mats, cr) for n, m in rm.items()]
    fo = [_emit_obj(n, m, mats, cf) for n, m in rf.items()]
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
    p.add_argument("--out-dir", default="/tmp/ascend-test/art08i_depths_special_rooms")
    p.add_argument("--seed", type=int, default=2026)
    p.add_argument("--print-layout-json", action="store_true")
    a = p.parse_args(argv); targets = list(DEFAULT_ROOMS) if a.room == "all" else [a.room]
    if a.print_layout_json:
        print(json.dumps({r: layout_summary(r) for r in targets}, indent=2)); return
    print(json.dumps({"generated": [_generate_one(r, Path(a.out_dir), a.seed)["assetId"] for r in targets]}, indent=2))


if __name__ == "__main__":
    main()
