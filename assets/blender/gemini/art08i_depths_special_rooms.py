"""ART-08I — Four Whole Special Rooms for Forgotten Depths (F6-F25).

Built per Joshua & Claude's #8226770297 directive ("four special rooms per realm, each with its own shape"):
  - f6_25_slag_bridge       (52x96x28): Wide 22-stud arched furnace bridge over recessed slag trenches
  - f6_25_kiln_stair_hall   (70x94x30): Split two-level hall w/ dual 14-stud ramps & north belfry bell
  - f6_25_ash_well_rotunda  (84x84x30): Octagonal colonnaded ash-shaft chamber w/ sealed flush grate
  - f6_25_broken_kiln_roof  (78x88x30): Shattered vaulted smelter hall w/ open sky-slit & fallen crane

Floors 2-5 / PR #184 compatible export contract:
  - Room visual meshes in collection "Room" -> exports/{room_id}.glb
  - Roof visual meshes in collection "RoofVisual" -> exports/{room_id}_roof.glb
  - Full scene in exports/{room_id}.blend
  - Simple box collisionProxies stored in PROPOSED_IMPORT_MANIFEST.json (excluded from GLBs)
  - Structured lights data (<= 1 shadowed, <= 4 unshadowed; zero deprecated yellow/gold hexes)
  - Markers: south entryPoint, northGate (walkable path >= 10.0 studs wide throughout)
  - ZERO emissive/colored warning-like floor marks (matte stone/iron flagstones only)
  - Pure-Python MeshBuilder sculpted IR: outward winding, 0 degens, grounded minZ == 0.0, <= 16,000 tris/room
  - Seamless non-pillowing PBR PNGs (integer 2*pi waves + fBm, mean luma >= 65, std >= 8.0, edge_diff <= 10.0)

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
    vol = 0.0
    for a, b, c in tris:
        va, vb, vc = verts[a], verts[b], verts[c]
        vol += _vdot(va, _vcross(vb, vc))
    return vol / 6.0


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
            c = len(sv)
            sv.append(_centroid(rings[0]))
            for si in range(ns):
                st.append((c, (si + 1) % ns, si))
        if cap_end:
            c = len(sv)
            sv.append(_centroid(rings[-1]))
            b0 = (nr - 1) * ns
            for si in range(ns):
                st.append((c, b0 + si, b0 + (si + 1) % ns))
        self.add_shell(sv, st, mat_idx)

    def tube(self, pts: Sequence[Vec3], radii: Sequence[float], segs: int = 6, mat_idx: int = 0, closed: bool = False) -> None:
        n = len(pts)
        tangents = [_vnorm(_vsub(pts[(i + 1) % n], pts[(i - 1) % n]) if closed else (_vsub(pts[1], pts[0]) if i == 0 else (_vsub(pts[-1], pts[-2]) if i == n - 1 else _vsub(pts[i + 1], pts[i - 1])))) for i in range(n)]
        ref = (0.0, 0.0, 1.0) if abs(tangents[0][2]) < 0.9 else (1.0, 0.0, 0.0)
        u = _vnorm(_vcross(tangents[0], ref))
        v = _vnorm(_vcross(tangents[0], u))
        rings = []
        for i in range(n):
            if i > 0:
                ti = tangents[i]
                proj = _vsub(u, _vmul(ti, _vdot(u, ti)))
                u = _vnorm(_vcross(ti, (1.0, 0.0, 0.0) if abs(ti[0]) < 0.9 else (0.0, 1.0, 0.0))) if _vlen(proj) < 1e-6 else _vnorm(proj)
                v = _vnorm(_vcross(ti, u))
            r = radii[i]
            rings.append([_vadd(pts[i], _vadd(_vmul(u, r * math.cos(2.0 * math.pi * s / segs)), _vmul(v, r * math.sin(2.0 * math.pi * s / segs)))) for s in range(segs)])
        if closed:
            sv, st = [], []
            for r in rings:
                sv.extend(r)
            for ri in range(n):
                rn = (ri + 1) % n
                a0, b0 = ri * segs, rn * segs
                for si in range(segs):
                    sn = (si + 1) % segs
                    st.append((a0 + si, a0 + sn, b0 + sn))
                    st.append((a0 + si, b0 + sn, b0 + si))
            self.add_shell(sv, st, mat_idx)
        else:
            self.loft(rings, mat_idx=mat_idx, cap_start=True, cap_end=True)

    def torus(self, center: Vec3, major_r: float, minor_r: float, major_segs: int = 12, minor_segs: int = 5, rot: Vec3 = (0.0, 0.0, 0.0), mat_idx: int = 1) -> None:
        pts = [_vadd(center, _rot_xyz((major_r * math.cos(2.0 * math.pi * i / major_segs), major_r * math.sin(2.0 * math.pi * i / major_segs), 0.0), *rot)) for i in range(major_segs)]
        self.tube(pts, [minor_r] * major_segs, segs=minor_segs, mat_idx=mat_idx, closed=True)

    def box(self, center: Vec3, size: Vec3, rot: Vec3 = (0.0, 0.0, 0.0), taper_top: tuple[float, float] = (1.0, 1.0), mat_idx: int = 0) -> None:
        hx, hy, hz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
        tx, ty = taper_top
        bot = [_vadd(center, _rot_xyz(p, *rot)) for p in ((-hx, -hy, -hz), (hx, -hy, -hz), (hx, hy, -hz), (-hx, hy, -hz))]
        top = [_vadd(center, _rot_xyz(p, *rot)) for p in ((-hx * tx, -hy * ty, hz), (hx * tx, -hy * ty, hz), (hx * tx, hy * ty, hz), (-hx * tx, hy * ty, hz))]
        self.loft([bot, top], mat_idx=mat_idx, cap_start=True, cap_end=True)

    def chain(self, p0: Vec3, p1: Vec3, links: int, width: float = 0.7, tube_r: float = 0.14, mat_idx: int = 1) -> None:
        delta = _vsub(p1, p0)
        link_len = (_vlen(delta) / max(links, 1)) * 1.32
        d = _vnorm(delta)
        pitch = math.asin(max(-1.0, min(1.0, -d[1])))
        roll = math.atan2(d[0], max(abs(d[2]), 1e-6)) if d[2] >= 0 else math.atan2(d[0], d[2])
        for i in range(links):
            c = _vadd(p0, _vmul(delta, (i + 0.5) / links))
            yaw = 0.0 if i % 2 == 0 else math.pi * 0.5
            pts = [_vadd(c, _rot_xyz((width * 0.5 * math.cos(2.0 * math.pi * k / 8), 0.0, link_len * 0.5 * math.sin(2.0 * math.pi * k / 8)), pitch, roll, yaw)) for k in range(8)]
            self.tube(pts, [tube_r] * 8, segs=4, mat_idx=mat_idx, closed=True)

    def spike(self, base: Vec3, tip: Vec3, radius: float, segs: int = 5, mat_idx: int = 1) -> None:
        mid = _vadd(_vmul(base, 0.55), _vmul(tip, 0.45))
        self.tube([base, mid, tip], [radius, radius * 0.52, max(0.05, radius * 0.14)], segs=segs, mat_idx=mat_idx)


def blender_to_roblox_vec(v: Sequence[float]) -> list[float]:
    return [round(float(v[0]), 4), round(float(v[2]), 4), round(float(-v[1]), 4)]


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def _add_walls_and_gate(rm: MeshBuilder, w: float, d: float, h: float) -> None:
    hw, hd = w * 0.5, d * 0.5
    rm.box((0.0, hd + 1.5, h * 0.5), (w + 6.0, 3.0, h), mat_idx=0)
    rm.box((-hw - 1.5, 0.0, h * 0.5), (3.0, d + 2.0, h), mat_idx=0)
    rm.box((hw + 1.5, 0.0, h * 0.5), (3.0, d + 2.0, h), mat_idx=0)
    ww = hw - 6.0
    rm.box((-6.0 - ww * 0.5, -hd - 1.5, h * 0.5), (ww + 3.0, 3.0, h), mat_idx=0)
    rm.box((6.0 + ww * 0.5, -hd - 1.5, h * 0.5), (ww + 3.0, 3.0, h), mat_idx=0)
    rm.box((0.0, -hd - 1.5, 14.0 + (h - 14.0) * 0.5), (12.4, 3.2, h - 14.0), mat_idx=0)
    for sgn in (-1.0, 1.0):
        rm.box((sgn * 6.8, -hd - 0.3, 7.0), (2.2, 3.6, 14.0), taper_top=(0.90, 0.92), mat_idx=1)
    rm.tube([(-6.8, -hd - 0.2, 13.6), (-3.8, -hd - 0.2, 16.4), (0.0, -hd - 0.2, 17.8), (3.8, -hd - 0.2, 16.4), (6.8, -hd - 0.2, 13.6)], [1.0, 0.95, 1.1, 0.95, 1.0], segs=6, mat_idx=1)
    for py in (-hd + 14.0, 0.0, hd - 14.0):
        for sgn in (-1.0, 1.0):
            rm.box((sgn * (hw - 0.5), py, h * 0.48), (2.6, 3.0, h * 0.96), taper_top=(0.78, 0.84), mat_idx=1)


def _add_sconces(rm: MeshBuilder, hw: float, ys: Sequence[float], z: float = 11.5) -> None:
    for py in ys:
        for sgn in (-1.0, 1.0):
            bx = sgn * (hw - 1.8)
            rm.tube([(sgn * (hw + 0.2), py, z - 1.4), (bx, py, z - 0.4)], [0.28, 0.20], segs=5, mat_idx=1)
            rm.loft([_make_ring((bx, py, z - 0.4), 0.5, 0.5, 6), _make_ring((bx, py, z + 0.35), 0.85, 0.85, 6)], mat_idx=1)
            rm.loft([_make_ring((bx, py, z + 0.35), 0.5, 0.5, 6), _make_ring((bx, py, z + 1.8), 0.14, 0.14, 6)], mat_idx=2)


# --------------------------- Room 1: Slag Bridge (52x96x28) ---------------------------

def _build_slag_bridge() -> tuple[dict[str, MeshBuilder], dict[str, MeshBuilder]]:
    w, d, h = 52.0, 96.0, 28.0
    hw, hd = w * 0.5, d * 0.5
    fl = MeshBuilder()
    # Wide 22-stud matte bridge deck (X in [-11, +11], full Y length!)
    fl.box((0.0, 0.0, -1.0), (22.0, d + 4.0, 2.0), mat_idx=0)
    # Recessed lower slag-pit stone shelves outside playable deck (Z=-4.0, decorative depth!)
    for sgn in (-1.0, 1.0):
        fl.box((sgn * 18.5, 0.0, -5.0), (15.0, d + 4.0, 2.0), mat_idx=0)
        fl.box((sgn * 11.6, 0.0, -2.5), (1.4, d + 2.0, 5.0), mat_idx=1)

    rm = MeshBuilder()
    _add_walls_and_gate(rm, w, d, h)
    # Chained iron bridge bollards & guardrails along X = +-11.6 (keeps 22-stud lane open!)
    for sgn in (-1.0, 1.0):
        for py in (-36.0, -18.0, 0.0, 18.0, 36.0):
            rm.box((sgn * 11.8, py, 2.2), (1.8, 1.8, 4.4), taper_top=(0.82, 0.82), mat_idx=1)
        for py0, py1 in ((-36.0, -18.0), (-18.0, 0.0), (0.0, 18.0), (18.0, 36.0)):
            rm.chain((sgn * 11.8, py0, 3.6), (sgn * 11.8, py1, 3.6), links=5, width=0.55, tube_r=0.11, mat_idx=1)
    # Giant overhanging north slag-pour crucible spout landmark (Y=+40..+48, well north of northGate!)
    lm = MeshBuilder()
    lm.box((0.0, 44.2, 13.0), (18.0, 7.6, 26.0), taper_top=(0.84, 0.86), mat_idx=0)
    lm.loft([_make_ring((0.0, 40.4, 16.5), 3.4, 3.4, 8), _make_ring((0.0, 40.4, 21.5), 4.6, 4.6, 8)], mat_idx=1)
    lm.box((0.0, 37.8, 18.0), (4.8, 5.2, 2.2), rot=(-0.22, 0.0, 0.0), mat_idx=1)
    lm.tube([(0.0, 36.0, 17.5), (0.0, 36.0, 10.0), (0.0, 36.0, 2.5)], [1.1, 0.9, 0.75], segs=6, mat_idx=2)
    lm.verts = [(v[0], v[1], max(0.0, v[2])) for v in lm.verts]
    _add_sconces(rm, hw, (-24.0, 0.0, 24.0), z=12.0)

    rf = MeshBuilder()
    for ry in (-32.0, -8.0, 16.0, 36.0):
        rf.tube([(-hw, ry, 23.0), (-14.0, ry, 27.6), (0.0, ry, 29.0), (14.0, ry, 27.6), (hw, ry, 23.0)], [1.4, 1.5, 1.8, 1.5, 1.4], segs=6, mat_idx=1)
    rf.box((0.0, 0.0, 29.6), (w + 6.0, d + 6.0, 2.0), mat_idx=0)
    return {"Floor": fl, "ShellAndRails": rm, "NorthSlagSpout": lm}, {"BridgeVault": rf}


# --------------------------- Room 2: Kiln Stair Hall (70x94x30) ---------------------------

def _build_kiln_stair_hall() -> tuple[dict[str, MeshBuilder], dict[str, MeshBuilder]]:
    w, d, h = 70.0, 94.0, 30.0
    hw, hd = w * 0.5, d * 0.5
    fl = MeshBuilder()
    fl.box((0.0, 0.0, -1.0), (w + 4.0, d + 4.0, 2.0), mat_idx=0)
    # Raised north furnace terrace (Y in [+14, +47], top Z = +4.0)
    fl.box((0.0, 30.5, 2.0), (w + 2.0, 33.0, 4.0), mat_idx=0)
    # Center wide gentle ramp (18W x 14D, Y in [0, +14]) + two flank ramps (14W) — solid base z=-0.5, matte stone only!
    for rx in (-18.0, 0.0, 18.0):
        bot_l = (rx - 7.0, 0.0, 0.0)
        bot_r = (rx + 7.0, 0.0, 0.0)
        top_r = (rx + 7.0, 14.0, 4.0)
        top_l = (rx - 7.0, 14.0, 4.0)
        fl.loft([
            [(rx - 7.0, 0.0, -0.5), (rx + 7.0, 0.0, -0.5), (rx + 7.0, 14.0, -0.5), (rx - 7.0, 14.0, -0.5)],
            [bot_l, bot_r, top_r, top_l],
        ], mat_idx=1)

    rm = MeshBuilder()
    _add_walls_and_gate(rm, w, d, h)
    # Flanking terrace archway piers (strictly outside X in [-11, +11] center corridor!)
    for sgn in (-1.0, 1.0):
        rm.box((sgn * 26.0, 14.0, 15.0), (4.6, 4.6, 30.0), taper_top=(0.86, 0.86), mat_idx=1)
        rm.box((sgn * 26.0, -18.0, 14.0), (4.6, 4.6, 28.0), taper_top=(0.86, 0.86), mat_idx=1)
    # North hanging belfry bell centerpiece above terrace (Y=+42, Z=8..26)
    lm = MeshBuilder()
    lm.box((0.0, 44.0, 15.0), (22.0, 6.4, 22.0), taper_top=(0.88, 0.88), mat_idx=0)
    lm.loft([_make_ring((0.0, 40.6, 13.0), 4.8, 4.8, 10), _make_ring((0.0, 40.6, 17.5), 3.4, 3.4, 10), _make_ring((0.0, 40.6, 21.5), 1.8, 1.8, 10)], mat_idx=1)
    lm.chain((0.0, 40.6, 29.0), (0.0, 40.6, 21.5), links=4, width=0.9, tube_r=0.18, mat_idx=1)
    lm.verts = [(v[0], v[1], max(0.0, v[2])) for v in lm.verts]
    _add_sconces(rm, hw, (-26.0, -6.0, 26.0), z=12.5)

    rf = MeshBuilder()
    for ry in (-30.0, -4.0, 22.0):
        rf.tube([(-hw, ry, 25.0), (-20.0, ry, 29.6), (0.0, ry, 31.2), (20.0, ry, 29.6), (hw, ry, 25.0)], [1.5, 1.6, 1.9, 1.6, 1.5], segs=6, mat_idx=1)
    rf.box((0.0, 0.0, 31.8), (w + 6.0, d + 6.0, 2.0), mat_idx=0)
    return {"FloorAndTerrace": fl, "ShellAndPiers": rm, "NorthBelfryBell": lm}, {"StairVault": rf}


# --------------------------- Room 3: Ash Well Rotunda (84x84x30) ---------------------------

def _build_ash_well_rotunda() -> tuple[dict[str, MeshBuilder], dict[str, MeshBuilder]]:
    w, d, h = 84.0, 84.0, 30.0
    hw = w * 0.5
    fl = MeshBuilder()
    fl.box((0.0, 0.0, -1.0), (w + 4.0, d + 4.0, 2.0), mat_idx=0)
    # Flush sealed matte iron center grating (ZERO emissives, zero glow warning marks!)
    fl.torus((0.0, 0.0, 0.08), 11.5, 0.45, major_segs=16, minor_segs=4, mat_idx=1)
    for k in range(4):
        a = k * math.pi * 0.25
        fl.box((0.0, 0.0, 0.04), (22.4, 0.75, 0.14), rot=(0.0, 0.0, a), mat_idx=1)

    rm = MeshBuilder()
    _add_walls_and_gate(rm, w, d, h)
    # 8 octagonal colonnade piers ringing the well at r = 30.0 (walkable center 54+ studs!)
    for k in range(8):
        a = math.pi * 0.125 + k * math.pi * 0.25
        px, py = 30.0 * math.cos(a), 30.0 * math.sin(a)
        rm.box((px, py, 1.4), (4.6, 4.6, 2.8), taper_top=(0.86, 0.86), mat_idx=1)
        rm.loft([_make_ring((px, py, 2.8), 1.75, 1.75, 8), _make_ring((px, py, 25.0), 1.45, 1.45, 8)], mat_idx=0)
        rm.torus((px, py, 24.8), 2.0, 0.34, major_segs=8, minor_segs=4, mat_idx=1)
    _add_sconces(rm, hw, (-22.0, 0.0, 22.0), z=12.0)

    rf = MeshBuilder()
    rf.torus((0.0, 0.0, 27.6), 30.0, 1.35, major_segs=16, minor_segs=5, mat_idx=1)
    rf.torus((0.0, 0.0, 30.2), 14.0, 1.0, major_segs=14, minor_segs=5, mat_idx=1)
    # Suspended 4-chain ash chandelier high over sealed well
    rf.torus((0.0, 0.0, 21.8), 5.6, 0.58, major_segs=12, minor_segs=4, mat_idx=1)
    for k in range(4):
        a = k * math.pi * 0.5
        rf.chain((8.0 * math.cos(a), 8.0 * math.sin(a), 29.8), (5.6 * math.cos(a), 5.6 * math.sin(a), 22.2), links=4, width=0.6, tube_r=0.12, mat_idx=1)
    for sgn in (-1.0, 1.0):
        rf.box((sgn * 28.0, 0.0, 31.6), (30.0, d + 4.0, 2.0), mat_idx=0)
        rf.box((0.0, sgn * 28.0, 31.6), (30.0, 30.0, 2.0), mat_idx=0)
    return {"Floor": fl, "ShellAndRingPiers": rm}, {"CupolaAndChandelier": rf}


# --------------------------- Room 4: Broken Kiln Roof (78x88x30) ---------------------------

def _build_broken_kiln_roof() -> tuple[dict[str, MeshBuilder], dict[str, MeshBuilder]]:
    w, d, h = 78.0, 88.0, 30.0
    hw = w * 0.5
    fl = MeshBuilder()
    fl.box((0.0, 0.0, -1.0), (w + 4.0, d + 4.0, 2.0), mat_idx=0)

    rm = MeshBuilder()
    _add_walls_and_gate(rm, w, d, h)
    # Fallen tilted crane counterweight landmark tucked cleanly in NW bay (X in [-36, -20], Y in [+18, +34])
    lm = MeshBuilder()
    lm.box((-27.5, 25.0, 3.2), (10.5, 8.2, 6.4), rot=(0.14, 0.22, -0.35), taper_top=(0.86, 0.88), mat_idx=1)
    lm.tube([(-32.0, 28.0, 5.2), (-23.0, 21.0, 11.4), (-16.5, 16.5, 15.2)], [1.1, 0.9, 0.72], segs=6, mat_idx=1)
    lm.chain((-21.0, 19.5, 12.2), (-21.0, 19.5, 4.2), links=4, width=0.65, tube_r=0.13, mat_idx=1)
    lm_min_z = min(v[2] for v in lm.verts)
    if abs(lm_min_z) > 1e-6:
        lm.verts = [(v[0], v[1], v[2] - lm_min_z) for v in lm.verts]
    # Counterweight balance stone rubble on SE corner
    rm.box((29.0, -28.0, 2.0), (8.0, 7.0, 4.0), rot=(0.0, 0.0, 0.4), taper_top=(0.76, 0.78), mat_idx=0)
    _add_sconces(rm, hw, (-22.0, 4.0, 26.0), z=12.0)

    rf = MeshBuilder()
    # Fractured asymmetric roof ribs framing jagged open sky-slit overhead
    for ry in (-28.0, -8.0, 12.0, 30.0):
        rf.tube([(-hw, ry, 25.0), (-22.0, ry, 29.4), (-9.0, ry, 30.6)], [1.5, 1.4, 1.1], segs=6, mat_idx=1)
        rf.tube([(hw, ry, 25.0), (24.0, ry, 29.2), (12.0 if ry > 0 else 6.0, ry, 30.4)], [1.5, 1.4, 1.1], segs=6, mat_idx=1)
    for sgn in (-1.0, 1.0):
        rf.box((sgn * 26.5, 0.0, 31.2), (28.0, d + 4.0, 2.0), mat_idx=0)
    return {"Floor": fl, "ShellAndRubble": rm, "FallenCraneLandmark": lm}, {"BrokenVault": rf}


# --------------------------- Specs, proxies & lights ---------------------------

@dataclass(frozen=True)
class RoomSpec:
    room_id: str
    display_name: str
    shape_tag: str
    width: float
    depth: float
    height: float
    palette: dict[str, str]
    collision_proxies: tuple[tuple[str, Vec3, Vec3], ...]
    lights: tuple[dict[str, Any], ...]
    builder: Callable[[], tuple[dict[str, MeshBuilder], dict[str, MeshBuilder]]]


def _wall_proxies(w: float, d: float, h: float) -> tuple[tuple[str, Vec3, Vec3], ...]:
    hw, hd, ww = w * 0.5, d * 0.5, w * 0.5 - 6.0
    return (
        ("Proxy_NorthWall", (0.0, hd + 1.5, h * 0.5), (w + 6.0, 3.0, h)),
        ("Proxy_WestWall", (-hw - 1.5, 0.0, h * 0.5), (3.0, d + 2.0, h)),
        ("Proxy_EastWall", (hw + 1.5, 0.0, h * 0.5), (3.0, d + 2.0, h)),
        ("Proxy_SouthWallW", (-6.0 - ww * 0.5, -hd - 1.5, h * 0.5), (ww + 3.0, 3.0, h)),
        ("Proxy_SouthWallE", (6.0 + ww * 0.5, -hd - 1.5, h * 0.5), (ww + 3.0, 3.0, h)),
        ("Proxy_SouthGateLintel", (0.0, -hd - 1.5, 14.0 + (h - 14.0) * 0.5), (12.4, 3.2, h - 14.0)),
    )


def _std_lights(accent: str) -> tuple[dict[str, Any], ...]:
    return (
        {"name": "Key_Shaft", "type": "SPOT", "shadowed": True, "color": accent, "energy": 5800.0, "positionBlender": [0.0, 12.0, 25.0]},
        {"name": "Fill_SW", "type": "POINT", "shadowed": False, "color": "#C99672", "energy": 850.0, "positionBlender": [-22.0, -24.0, 14.0]},
        {"name": "Fill_SE", "type": "POINT", "shadowed": False, "color": "#C99672", "energy": 850.0, "positionBlender": [22.0, -24.0, 14.0]},
        {"name": "Rim_NW", "type": "POINT", "shadowed": False, "color": "#D97543", "energy": 950.0, "positionBlender": [-20.0, 26.0, 16.0]},
        {"name": "Rim_NE", "type": "POINT", "shadowed": False, "color": "#D97543", "energy": 950.0, "positionBlender": [20.0, 26.0, 16.0]},
    )


ROOM_SPECS: dict[str, RoomSpec] = {
    "f6_25_slag_bridge": RoomSpec(
        "f6_25_slag_bridge", "Forgotten Depths — Slag Trench Bridge", "Bridge",
        52.0, 96.0, 28.0, {"main": "#625C61", "trim": "#947E70", "accent": "#D96634"},
        (("Proxy_BridgeFloor", (0.0, 0.0, -1.0), (22.0, 100.0, 2.0)), ("Proxy_GuardW", (-11.8, 0.0, 2.2), (1.8, 92.0, 4.4)), ("Proxy_GuardE", (11.8, 0.0, 2.2), (1.8, 92.0, 4.4)), ("Proxy_NorthSpout", (0.0, 44.2, 13.0), (18.0, 7.6, 26.0))) + _wall_proxies(52.0, 96.0, 28.0),
        _std_lights("#E69265"), _build_slag_bridge,
    ),
    "f6_25_kiln_stair_hall": RoomSpec(
        "f6_25_kiln_stair_hall", "Forgotten Depths — Kiln Stair & Belfry Hall", "StairHall",
        70.0, 94.0, 30.0, {"main": "#5F5A64", "trim": "#998779", "accent": "#CE6838"},
        (("Proxy_Floor", (0.0, 0.0, -1.0), (74.0, 98.0, 2.0)), ("Proxy_NorthTerrace", (0.0, 30.5, 2.0), (72.0, 33.0, 4.0)), ("Proxy_PierNW", (-26.0, 14.0, 15.0), (4.6, 4.6, 30.0)), ("Proxy_PierNE", (26.0, 14.0, 15.0), (4.6, 4.6, 30.0)), ("Proxy_PierSW", (-26.0, -18.0, 14.0), (4.6, 4.6, 28.0)), ("Proxy_PierSE", (26.0, -18.0, 14.0), (4.6, 4.6, 28.0)), ("Proxy_NorthBellWall", (0.0, 44.0, 15.0), (22.0, 6.4, 22.0))) + _wall_proxies(70.0, 94.0, 30.0),
        _std_lights("#E3966C"), _build_kiln_stair_hall,
    ),
    "f6_25_ash_well_rotunda": RoomSpec(
        "f6_25_ash_well_rotunda", "Forgotten Depths — Ash Well Rotunda", "RoundWell",
        84.0, 84.0, 30.0, {"main": "#66616A", "trim": "#988D82", "accent": "#C96A3B"},
        (("Proxy_Floor", (0.0, 0.0, -1.0), (88.0, 88.0, 2.0)),) + tuple((f"Proxy_RingPier{k}", (round(30.0 * math.cos(math.pi * 0.125 + k * math.pi * 0.25), 2), round(30.0 * math.sin(math.pi * 0.125 + k * math.pi * 0.25), 2), 14.0), (3.8, 3.8, 28.0)) for k in range(8)) + _wall_proxies(84.0, 84.0, 30.0),
        _std_lights("#DF9B78"), _build_ash_well_rotunda,
    ),
    "f6_25_broken_kiln_roof": RoomSpec(
        "f6_25_broken_kiln_roof", "Forgotten Depths — Broken Kiln Roof Hall", "BrokenRoof",
        78.0, 88.0, 30.0, {"main": "#635E68", "trim": "#968576", "accent": "#D47A4C"},
        (("Proxy_Floor", (0.0, 0.0, -1.0), (82.0, 92.0, 2.0)), ("Proxy_FallenCrane", (-27.5, 25.0, 3.2), (10.5, 8.2, 6.4)), ("Proxy_SERubble", (29.0, -28.0, 2.0), (8.0, 7.0, 4.0))) + _wall_proxies(78.0, 88.0, 30.0),
        _std_lights("#E29B74"), _build_broken_kiln_roof,
    ),
}


# --------------------------- Seamless non-pillowing PBR PNGs ---------------------------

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
    tot = norm = 0.0
    amp, freq = 0.5, base_freq
    for i in range(octaves):
        tot += _tile_noise(u, v, freq, seed + i * 31) * amp
        norm += amp
        amp *= 0.5
        freq *= 2
    return tot / max(norm, 1e-6)


def _clamp_u8(val: float) -> int:
    return max(0, min(255, int(round(val))))


def _encode_png_rgb(w: int, h: int, rows: Sequence[bytes]) -> bytes:
    chunk = lambda ct, d: struct.pack(">I", len(d)) + ct + d + struct.pack(">I", zlib.crc32(ct + d) & 0xFFFFFFFF)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(b"".join(b"\x00" + r for r in rows), 6)) + chunk(b"IEND", b"")


def generate_texture_pngs(room_id: str, size: int = 256, seed: int = 2026) -> dict[str, bytes]:
    spec = ROOM_SPECS[room_id]
    c_main, c_trim = hex_to_rgb(spec.palette["main"]), hex_to_rgb(spec.palette["trim"])
    so = seed + sum(ord(ch) for ch in room_id) * 43
    rma, rmr, rta, rtr = [], [], [], []
    for y in range(size):
        v = y / size
        ma, mr, ta, tr = bytearray(), bytearray(), bytearray(), bytearray()
        for x in range(size):
            u = x / size
            n1, n2 = _fbm(u, v, 6, 3, so), _fbm(u, v, 12, 2, so + 73)
            strata = 0.08 * math.sin(2.0 * math.pi * v * 3.0 + n1 * 1.4) + 0.05 * math.cos(2.0 * math.pi * u * 2.0)
            sh = 0.90 + (n1 - 0.5) * 0.62 + (n2 - 0.5) * 0.24 + strata
            ma.extend((_clamp_u8(c_main[0] * sh + 6.0), _clamp_u8(c_main[1] * sh + 6.0), _clamp_u8(c_main[2] * sh + 6.0)))
            rg0 = _clamp_u8(196 + 88 * (0.5 - n1) + 24 * (0.5 - n2))
            mr.extend((rg0, rg0, rg0))
            ts = 0.90 + (n2 - 0.5) * 0.58 + 0.07 * math.sin(2.0 * math.pi * u * 4.0)
            ta.extend((_clamp_u8(c_trim[0] * ts + 4.0), _clamp_u8(c_trim[1] * ts + 4.0), _clamp_u8(c_trim[2] * ts + 4.0)))
            rg1 = _clamp_u8(116 + 70 * (0.5 - n2))
            tr.extend((rg1, rg1, rg1))
        rma.append(bytes(ma)); rmr.append(bytes(mr)); rta.append(bytes(ta)); rtr.append(bytes(tr))
    return {
        f"{room_id}_main_albedo.png": _encode_png_rgb(size, size, rma),
        f"{room_id}_main_roughness.png": _encode_png_rgb(size, size, rmr),
        f"{room_id}_trim_albedo.png": _encode_png_rgb(size, size, rta),
        f"{room_id}_trim_roughness.png": _encode_png_rgb(size, size, rtr),
    }


def layout_summary(room_id: str) -> dict[str, Any]:
    spec = ROOM_SPECS[room_id]
    rm, rf = spec.builder()
    rt, ft = sum(len(m.tris) for m in rm.values()), sum(len(m.tris) for m in rf.values())
    eb, gb = [0.0, -spec.depth * 0.5 + 8.0, 0.0], [0.0, spec.depth * 0.5 - 16.0, 0.0]
    return {
        "assetId": spec.room_id, "displayName": spec.display_name, "realm": "Forgotten Depths (F6-F25)", "shapeTag": spec.shape_tag,
        "status": "SCULPTED_SPECIAL_ROOM_UNTESTED_IN_BLENDER", "containsFalseSummitReveal": False,
        "widthStuds": spec.width, "depthStuds": spec.depth, "heightStuds": spec.height,
        "minWalkablePathWidth": 10.0, "floorWarningMarks": False, "palette": spec.palette,
        "roomTriangles": rt, "roofTriangles": ft, "builtTriangles": rt + ft, "triangleBudget": 16000,
        "markers": {"entryPointBlender": eb, "entryPointRoblox": blender_to_roblox_vec(eb), "northGateBlender": gb, "northGateRoblox": blender_to_roblox_vec(gb)},
        "collisionProxies": [{"name": n, "centerBlender": list(c), "sizeBlender": list(sz), "centerRoblox": blender_to_roblox_vec(c), "sizeRoblox": [sz[0], sz[2], sz[1]]} for n, c, sz in spec.collision_proxies],
        "lights": list(spec.lights), "roomMeshNames": sorted(rm.keys()), "roofMeshNames": sorted(rf.keys()),
    }


# --------------------------- Blender 5.3.1 emission ---------------------------

def _hex_rgba(h: str) -> tuple[float, float, float, float]:
    h = h.lstrip("#")
    s = [int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]
    lin = lambda c: c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (lin(s[0]), lin(s[1]), lin(s[2]), 1.0)


def _emit_obj(name: str, mb: MeshBuilder, mats: Sequence[Any], col: Any) -> Any:
    bm = bmesh.new()
    bv = [bm.verts.new(v) for v in mb.verts]
    for (a, b, c), mi in zip(mb.tris, mb.mat_ids):
        try:
            f = bm.faces.new((bv[a], bv[b], bv[c]))
            f.material_index = mi
        except ValueError:
            pass
    bm.normal_update()
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        ax, ay, az = abs(f.normal.x), abs(f.normal.y), abs(f.normal.z)
        for loop in f.loops:
            co = loop.vert.co
            loop[uv].uv = (co.x * 0.08, co.y * 0.08) if (az >= ax and az >= ay) else ((co.y * 0.08, co.z * 0.12) if ax >= ay else (co.x * 0.08, co.z * 0.12))
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh); bm.free()
    for m in mats:
        mesh.materials.append(m)
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)
    return obj


def _generate_one(room_id: str, out_dir: Path, seed: int) -> dict[str, Any]:
    if not IN_BLENDER:
        raise RuntimeError("Blender required")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    spec = ROOM_SPECS[room_id]
    rd = out_dir / room_id
    td, ed = rd / "textures", rd / "exports"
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
    mats = (tmat(f"{room_id}_main", td / f"{room_id}_main_albedo.png", td / f"{room_id}_main_roughness.png", 0.06), tmat(f"{room_id}_trim", td / f"{room_id}_trim_albedo.png", td / f"{room_id}_trim_roughness.png", 0.36), am)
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
    a = p.parse_args(argv)
    targets = list(DEFAULT_ROOMS) if a.room == "all" else [a.room]
    if a.print_layout_json:
        print(json.dumps({r: layout_summary(r) for r in targets}, indent=2))
        return
    print(json.dumps({"generated": [_generate_one(r, Path(a.out_dir), a.seed)["assetId"] for r in targets]}, indent=2))


if __name__ == "__main__":
    main()
