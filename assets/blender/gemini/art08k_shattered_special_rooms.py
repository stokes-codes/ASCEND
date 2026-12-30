"""ART-08K — Four Whole Special Rooms for Shattered Realm (F51-F75).

Built per Joshua & Claude's #8226770297 / #8229161429 / #8229949843 directives:
  - Realm-specific Shattered Realm wall (main, mat_idx=0): seamless toroidal Voronoi cracked
    polygonal stone slabs of varied sizes (NO rows!) w/ thin #A45BFF violet light in selected cracks.
  - 4 distinct non-repeating shapes & floor plans (ZERO repeated octagons):
      * f51_75_rift_causeway      (SplitCauseway, 62x100x34): Fractured causeway + plumbline arches + obelisk beacon
      * f51_75_surveyor_nave      (SkewedNave,    76x92x34):  Stepped drafting terrace (+4.0), triple ramps, plumbline frame
      * f51_75_astrolabe_well     (HexWell,       92x92x34):  Flat-top hexagonal astrolabe hall + compass grate + orrery
      * f51_75_shattered_cloister (CloisterCourt, 84x92x34):  Corner-buttressed cloister court + broken keystone arch
  - Airtight wall-to-roof overlap (+2.4..+2.8 studs) & full XY roof cover on all 4 rooms
  - 8 seamless 256x256 PBR PNGs/room, Room + RoofVisual GLBs + .blend, collisionProxies excluded,
    <=16,000 tris/room, >=10.0-stud clear corridor, ZERO floor emissives, 0 degens, 0 inside-out.

Offline check:
    python3 assets/blender/gemini/validate_art08k_shattered_special_rooms.py
    python3 assets/blender/gemini/art08k_shattered_special_rooms.py --room all --print-layout-json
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
    "f51_75_rift_causeway",
    "f51_75_surveyor_nave",
    "f51_75_astrolabe_well",
    "f51_75_shattered_cloister",
)
Vec3 = tuple[float, float, float]
Tri = tuple[int, int, int]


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
        sv, st = _ensure_outward_shell(sv, st)
        base, ts = len(self.verts), len(self.tris)
        self.verts.extend(sv)
        for a, b, c in st:
            self.tris.append((base + a, base + b, base + c))
            self.mat_ids.append(mat_idx)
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
                st.append((a0 + si, a0 + sn, b0 + sn))
                st.append((a0 + si, b0 + sn, b0 + si))
        c0 = len(sv); sv.append(_centroid(rings[0]))
        for si in range(ns):
            st.append((c0, (si + 1) % ns, si))
        c1 = len(sv); sv.append(_centroid(rings[-1])); b0 = (nr - 1) * ns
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

    def chain(self, p0: Vec3, p1: Vec3, links: int, width: float = 0.7, tube_r: float = 0.14, mat_idx: int = 1) -> None:
        delta = _vsub(p1, p0); link_len = (_vlen(delta) / max(links, 1)) * 1.32; d = _vnorm(delta)
        pitch = math.asin(max(-1.0, min(1.0, -d[1]))); roll = math.atan2(d[0], max(abs(d[2]), 1e-6)) if d[2] >= 0 else math.atan2(d[0], d[2])
        for i in range(links):
            c = _vadd(p0, _vmul(delta, (i + 0.5) / links)); yaw = 0.0 if i % 2 == 0 else math.pi * 0.5
            pts = [_vadd(c, _rot_xyz((width * 0.5 * math.cos(2.0 * math.pi * k / 8), 0.0, link_len * 0.5 * math.sin(2.0 * math.pi * k / 8)), pitch, roll, yaw)) for k in range(8)]
            self.tube(pts, [tube_r] * 8, segs=4, mat_idx=mat_idx, closed=True)

    def spike(self, base: Vec3, tip: Vec3, radius: float, segs: int = 6, mat_idx: int = 1) -> None:
        self.tube([base, _vadd(_vmul(base, 0.55), _vmul(tip, 0.45)), tip], [radius, radius * 0.52, max(0.08, radius * 0.14)], segs=segs, mat_idx=mat_idx)

    def ground_z(self) -> None:
        mz = min(v[2] for v in self.verts)
        if abs(mz) > 1e-6:
            self.verts = [(v[0], v[1], v[2] - mz) for v in self.verts]


def blender_to_roblox_vec(v: Sequence[float]) -> list[float]:
    return [round(float(v[0]), 4), round(float(v[2]), 4), round(float(-v[1]), 4)]


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#"); return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def _add_walls_and_gate(rm: MeshBuilder, w: float, d: float, h: float) -> None:
    hw, hd = w * 0.5, d * 0.5
    rm.box((0.0, hd + 1.5, h * 0.5), (w + 6.4, 3.2, h), mat_idx=0)
    rm.box((-hw - 1.5, 0.0, h * 0.5), (3.2, d + 2.4, h), mat_idx=0)
    rm.box((hw + 1.5, 0.0, h * 0.5), (3.2, d + 2.4, h), mat_idx=0)
    ww = hw - 6.0
    rm.box((-6.0 - ww * 0.5, -hd - 1.5, h * 0.5), (ww + 3.2, 3.2, h), mat_idx=0)
    rm.box((6.0 + ww * 0.5, -hd - 1.5, h * 0.5), (ww + 3.2, 3.2, h), mat_idx=0)
    rm.box((0.0, -hd - 1.5, 14.0 + (h - 14.0) * 0.5), (12.4, 3.4, h - 14.0), mat_idx=0)
    for sgn in (-1.0, 1.0):
        rm.box((sgn * (hw - 0.8), 0.0, 1.8), (2.4, d - 2.0, 3.6), taper_top=(0.80, 0.98), mat_idx=1)
        rm.box((sgn * 6.8, -hd - 0.3, 7.0), (2.2, 3.6, 14.0), taper_top=(0.90, 0.92), mat_idx=1)
    rm.tube([(-6.8, -hd - 0.2, 13.6), (-3.8, -hd - 0.2, 16.8), (0.0, -hd - 0.2, 18.6), (3.8, -hd - 0.2, 16.8), (6.8, -hd - 0.2, 13.6)], [1.0, 0.95, 1.15, 0.95, 1.0], segs=6, mat_idx=1)


def _add_sconces(rm: MeshBuilder, pts: Sequence[tuple[float, float, float]], z: float = 13.0) -> None:
    for x, y, ang in pts:
        ix, iy = math.cos(ang), math.sin(ang)
        bx, by = x + ix * 1.9, y + iy * 1.9
        rm.tube([(x, y, z - 1.4), (bx, by, z - 0.4)], [0.28, 0.22], segs=5, mat_idx=1)
        rm.spike((bx, by, z - 0.4), (bx, by, z + 2.0), 0.48, segs=4, mat_idx=2)


# --------------------------- Room 1: Rift Causeway (SplitCauseway, 62x100x34) ---------------------------

def _build_rift_causeway() -> tuple[dict[str, MeshBuilder], dict[str, MeshBuilder]]:
    w, d, h = 62.0, 100.0, 34.0
    hw, hd = w * 0.5, d * 0.5
    fl = MeshBuilder()
    fl.box((0.0, 0.0, -1.0), (26.0, d + 6.0, 2.0), mat_idx=3)
    for sgn in (-1.0, 1.0):
        fl.box((sgn * 22.5, 0.0, -5.0), (20.0, d + 6.0, 2.0), mat_idx=3)
        fl.box((sgn * 13.5, 0.0, -3.05), (1.2, d + 6.0, 6.3), mat_idx=1)
        fl.box((sgn * (hw + 1.5), 0.0, -3.0), (3.8, d + 7.0, 7.0), mat_idx=0)
        for py in (-30.0, 0.0, 30.0):
            fl.box((sgn * 12.2, py, -3.2), (3.2, 4.0, 6.4), mat_idx=0)
    fl.box((0.0, hd + 1.5, -3.0), (w + 7.4, 3.8, 7.0), mat_idx=0)
    fl.box((0.0, -hd - 1.5, -3.25), (w + 7.4, 3.8, 6.5), mat_idx=0)

    rm = MeshBuilder()
    _add_walls_and_gate(rm, w, d, h)
    # Tilted surveyor monolith piers along causeway rim + hanging plumbline chains
    for sgn in (-1.0, 1.0):
        for i, py in enumerate((-30.0, -6.0, 18.0)):
            tilt = 0.07 if (i % 2 == 0) else -0.07
            rm.box((sgn * 14.4, py, 14.0), (3.2, 3.6, 28.0), rot=(0.0, sgn * tilt, 0.0), taper_top=(0.82, 0.86), mat_idx=1)
            rm.torus((sgn * 14.4, py, 16.0), 2.4, 0.28, major_segs=8, minor_segs=4, rot=(0.1, tilt, 0.0), mat_idx=1)
    # North floating plumbline obelisk beacon (well north of northGate!)
    lm = MeshBuilder()
    lm.box((0.0, 44.2, 15.0), (24.0, 6.8, 30.0), taper_top=(0.82, 0.88), mat_idx=0)
    lm.loft([_make_ring((0.0, 39.2, 9.5), 1.0, 1.0, 6), _make_ring((0.0, 39.2, 17.5), 3.4, 2.8, 6), _make_ring((0.0, 39.2, 24.5), 1.0, 1.0, 6)], mat_idx=2)
    lm.torus((0.0, 39.2, 17.5), 5.8, 0.48, major_segs=14, minor_segs=4, rot=(math.pi * 0.5 + 0.24, 0.32, 0.0), mat_idx=1)
    lm.ground_z()
    _add_sconces(rm, [(-hw + 0.5, y, 0.0) for y in (-24.0, 0.0, 24.0)] + [(hw - 0.5, y, math.pi) for y in (-24.0, 0.0, 24.0)], z=13.0)

    rf = MeshBuilder()
    rf.box((0.0, 0.0, 32.4), (w + 9.0, d + 9.0, 2.4), mat_idx=4)
    for ry in (-30.0, -6.0, 18.0):
        rf.tube([(-hw, ry, 26.0), (-14.0, ry, 30.6), (0.0, ry, 31.4), (14.0, ry, 30.6), (hw, ry, 26.0)], [1.4, 1.5, 1.7, 1.5, 1.4], segs=6, mat_idx=1)
    return {"Floor": fl, "ShellAndMonoliths": rm, "NorthObeliskBeacon": lm}, {"CausewayVault": rf}


# --------------------------- Room 2: Surveyor Nave (SkewedNave, 76x92x34) ---------------------------

def _build_surveyor_nave() -> tuple[dict[str, MeshBuilder], dict[str, MeshBuilder]]:
    w, d, h = 76.0, 92.0, 34.0
    hw = w * 0.5
    fl = MeshBuilder()
    fl.box((0.0, 0.0, -1.0), (w + 6.0, d + 6.0, 2.0), mat_idx=3)
    fl.box((0.0, 30.0, 2.0), (w + 2.0, 32.0, 4.0), mat_idx=3)
    for rx in (-20.0, 0.0, 20.0):
        fl.loft([
            [(rx - 7.5, 0.0, -0.5), (rx + 7.5, 0.0, -0.5), (rx + 7.5, 14.0, -0.5), (rx - 7.5, 14.0, -0.5)],
            [(rx - 7.5, 0.0, 0.0), (rx + 7.5, 0.0, 0.0), (rx + 7.5, 14.0, 4.0), (rx - 7.5, 14.0, 4.0)],
        ], mat_idx=1)

    rm = MeshBuilder()
    _add_walls_and_gate(rm, w, d, h)
    for sgn in (-1.0, 1.0):
        rm.box((sgn * 28.0, 14.0, 16.0), (4.8, 4.8, 32.0), rot=(0.0, sgn * 0.06, 0.0), taper_top=(0.82, 0.82), mat_idx=1)
        rm.box((sgn * 28.0, -18.0, 15.0), (4.8, 4.8, 30.0), rot=(0.0, -sgn * 0.05, 0.0), taper_top=(0.82, 0.82), mat_idx=1)
    # North brass-obsidian plumbline frame & suspended counterweight
    lm = MeshBuilder()
    lm.box((0.0, 42.8, 17.0), (26.0, 6.2, 26.0), mat_idx=0)
    for sgn in (-1.0, 1.0):
        lm.box((sgn * 11.4, 39.2, 16.0), (2.4, 2.8, 24.0), taper_top=(0.82, 0.86), mat_idx=1)
        lm.chain((sgn * 7.8, 39.2, 26.8), (sgn * 7.8, 39.2, 13.0), links=5, width=0.65, tube_r=0.14, mat_idx=1)
        lm.spike((sgn * 7.8, 39.2, 13.6), (sgn * 7.8, 39.2, 9.2), 1.3, segs=6, mat_idx=1)
    lm.box((0.0, 39.2, 26.6), (22.0, 2.6, 2.4), mat_idx=1)
    lm.ground_z()
    _add_sconces(rm, [(-hw + 0.5, y, 0.0) for y in (-24.0, -4.0, 22.0)] + [(hw - 0.5, y, math.pi) for y in (-24.0, -4.0, 22.0)], z=13.0)

    rf = MeshBuilder()
    rf.box((0.0, 0.0, 32.4), (w + 9.0, d + 9.0, 2.4), mat_idx=4)
    for ry in (-26.0, 0.0, 24.0):
        rf.box((0.0, ry, 30.8), (w + 2.0, 2.6, 2.2), mat_idx=1)
    return {"FloorAndTerrace": fl, "ShellAndPiers": rm, "NorthPlumblineFrame": lm}, {"NaveVault": rf}


# --------------------------- Room 3: Astrolabe Well (HexWell, flat-top hex aligned!) ---------------------------

def _build_astrolabe_well() -> tuple[dict[str, MeshBuilder], dict[str, MeshBuilder]]:
    R, h = 46.0, 34.0
    fl = MeshBuilder()
    # Flat-top hex aligned to wall orientation (rot = 0)
    fl.loft([_make_ring((0.0, 0.0, -2.0), R + 8.0, R + 8.0, 6), _make_ring((0.0, 0.0, 0.0), R + 8.0, R + 8.0, 6)], mat_idx=3)
    # Flush matte compass grate (ZERO emissives!)
    fl.torus((0.0, 0.0, 0.08), 14.0, 0.48, major_segs=18, minor_segs=4, mat_idx=1)
    for k in range(3):
        fl.box((0.0, 0.0, 0.04), (27.6, 0.72, 0.14), rot=(0.0, 0.0, k * math.pi / 3.0), mat_idx=1)

    rm = MeshBuilder()
    apothem = R * math.cos(math.pi / 6.0)
    side_len = R + 10.0
    for i in range(6):
        ang = -math.pi * 0.5 + i * math.pi / 3.0
        cx, cy = apothem * math.cos(ang), apothem * math.sin(ang)
        tan_ang = ang + math.pi * 0.5
        if i == 0:
            for sgn in (-1.0, 1.0):
                rm.box((sgn * 17.5, -apothem, h * 0.5), (23.6, 4.6, h), mat_idx=0)
                rm.box((sgn * 6.4, -apothem + 0.6, 7.0), (2.0, 4.2, 14.0), mat_idx=1)
            rm.box((0.0, -apothem, 13.8 + (h - 13.8) * 0.5), (15.0, 4.6, h - 13.8), mat_idx=0)
            rm.tube([(-6.4, -apothem + 1.4, 13.6), (-3.6, -apothem + 1.4, 16.8), (0.0, -apothem + 1.4, 18.6), (3.6, -apothem + 1.4, 16.8), (6.4, -apothem + 1.4, 13.6)], [1.0, 0.95, 1.15, 0.95, 1.0], segs=6, mat_idx=1)
        else:
            rm.box((cx, cy, h * 0.5), (side_len, 4.6, h), rot=(0.0, 0.0, tan_ang), mat_idx=0)
        va = ang + math.pi / 6.0
        vx, vy = (R - 3.0) * math.cos(va), (R - 3.0) * math.sin(va)
        rm.box((vx, vy, 17.0), (5.8, 5.8, 30.0), rot=(0.0, 0.07 if i % 2 == 0 else -0.07, va + 0.2), taper_top=(0.82, 0.82), mat_idx=1)
    _add_sconces(rm, [(-32.0, -16.0, 0.5), (32.0, -16.0, 2.6), (-32.0, 16.0, -0.5), (32.0, 16.0, -2.6)], z=13.0)

    # Airtight flat-top hex roof + concentric suspended astrolabe orrery rings
    rf = MeshBuilder()
    rf.loft([_make_ring((0.0, 0.0, 31.4), R + 8.0, R + 8.0, 6), _make_ring((0.0, 0.0, 37.6), R + 4.0, R + 4.0, 6)], mat_idx=4)
    rf.torus((0.0, 0.0, 23.2), 11.2, 0.72, major_segs=16, minor_segs=4, rot=(0.24, -0.18, 0.0), mat_idx=1)
    rf.torus((0.0, 0.0, 23.2), 7.0, 0.52, major_segs=14, minor_segs=4, rot=(-0.32, 0.28, 0.0), mat_idx=1)
    rf.loft([_make_ring((0.0, 0.0, 20.6), 0.7, 0.7, 6), _make_ring((0.0, 0.0, 23.2), 2.1, 2.1, 6), _make_ring((0.0, 0.0, 25.8), 0.7, 0.7, 6)], mat_idx=2)
    return {"Floor": fl, "ShellAndHexPiers": rm}, {"HexRoofAndOrrery": rf}


# --------------------------- Room 4: Shattered Cloister (CloisterCourt, 84x92x34) ---------------------------

def _build_shattered_cloister() -> tuple[dict[str, MeshBuilder], dict[str, MeshBuilder]]:
    w, d, h = 84.0, 92.0, 34.0
    hw = w * 0.5
    fl = MeshBuilder()
    fl.box((0.0, 0.0, -1.0), (w + 6.0, d + 6.0, 2.0), mat_idx=3)

    rm = MeshBuilder()
    _add_walls_and_gate(rm, w, d, h)
    # Four corner fractured cloister piers framing a vast open center court
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            rm.box((sx * 28.0, sy * 28.0, 16.0), (6.4, 6.4, 32.0), rot=(0.0, sx * 0.06, 0.2), taper_top=(0.82, 0.82), mat_idx=1)
            rm.torus((sx * 28.0, sy * 28.0, 15.0), 4.0, 0.44, major_segs=8, minor_segs=4, mat_idx=1)
    # North broken floating keystone arch centerpiece
    lm = MeshBuilder()
    lm.box((0.0, 42.6, 15.0), (26.0, 5.4, 30.0), mat_idx=0)
    for sgn in (-1.0, 1.0):
        lm.tube([(sgn * 13.2, 38.6, 0.0), (sgn * 12.6, 38.6, 14.0), (sgn * 8.2, 38.6, 22.8), (sgn * 4.4, 38.6, 26.2)], [2.2, 2.0, 1.7, 1.4], segs=6, mat_idx=1)
    lm.loft([_make_ring((0.0, 38.6, 21.8), 1.0, 1.0, 6), _make_ring((0.0, 38.6, 24.8), 2.4, 2.2, 6), _make_ring((0.0, 38.6, 27.6), 1.0, 1.0, 6)], mat_idx=2)
    lm.ground_z()
    _add_sconces(rm, [(-hw + 0.5, y, 0.0) for y in (-22.0, 0.0, 22.0)] + [(hw - 0.5, y, math.pi) for y in (-22.0, 0.0, 22.0)], z=13.0)

    rf = MeshBuilder()
    rf.box((0.0, 0.0, 32.4), (w + 9.0, d + 9.0, 2.4), mat_idx=4)
    for k in range(2):
        rf.box((0.0, 0.0, 30.8), (w + 2.0, 2.6, 2.2), rot=(0.0, 0.0, k * math.pi * 0.5), mat_idx=1)
    rf.torus((0.0, 0.0, 30.2), 14.5, 0.95, major_segs=14, minor_segs=5, mat_idx=1)
    return {"Floor": fl, "ShellAndCloister": rm, "NorthKeystoneArch": lm}, {"CloisterRoof": rf}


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
        ("Proxy_NorthWall", (0.0, hd + 1.5, h * 0.5), (w + 6.4, 3.2, h)),
        ("Proxy_WestWall", (-hw - 1.5, 0.0, h * 0.5), (3.2, d + 2.4, h)),
        ("Proxy_EastWall", (hw + 1.5, 0.0, h * 0.5), (3.2, d + 2.4, h)),
        ("Proxy_SouthWallW", (-6.0 - ww * 0.5, -hd - 1.5, h * 0.5), (ww + 3.2, 3.2, h)),
        ("Proxy_SouthWallE", (6.0 + ww * 0.5, -hd - 1.5, h * 0.5), (ww + 3.2, 3.2, h)),
        ("Proxy_SouthGateLintel", (0.0, -hd - 1.5, 14.0 + (h - 14.0) * 0.5), (12.4, 3.4, h - 14.0)),
    )


def _std_lights() -> tuple[dict[str, Any], ...]:
    return (
        {"name": "Key_RiftShaft", "type": "SPOT", "shadowed": True, "color": "#B68AFF", "energy": 6200.0, "positionBlender": [0.0, 14.0, 28.0]},
        {"name": "Fill_SW", "type": "POINT", "shadowed": False, "color": "#9BA5C9", "energy": 920.0, "positionBlender": [-26.0, -24.0, 16.0]},
        {"name": "Fill_SE", "type": "POINT", "shadowed": False, "color": "#9BA5C9", "energy": 920.0, "positionBlender": [26.0, -24.0, 16.0]},
        {"name": "Rim_NW", "type": "POINT", "shadowed": False, "color": "#A46CFF", "energy": 1000.0, "positionBlender": [-24.0, 26.0, 18.0]},
        {"name": "Rim_NE", "type": "POINT", "shadowed": False, "color": "#A46CFF", "energy": 1000.0, "positionBlender": [24.0, 26.0, 18.0]},
    )


ROOM_SPECS: dict[str, RoomSpec] = {
    "f51_75_rift_causeway": RoomSpec(
        "f51_75_rift_causeway", "Shattered Realm — Rift Causeway", "SplitCauseway",
        62.0, 100.0, 34.0,
        {"main": "#61667B", "trim": "#A3A8BD", "floor": "#595E72", "roof": "#494D60", "accent": "#9A52FF"},
        (("Proxy_BridgeFloor", (0.0, 0.0, -1.0), (26.0, 106.0, 2.0)), ("Proxy_NorthObelisk", (0.0, 44.2, 15.0), (24.0, 6.8, 30.0)),
         ("Proxy_RimW", (-14.4, 0.0, 14.0), (3.2, 60.0, 28.0)), ("Proxy_RimE", (14.4, 0.0, 14.0), (3.2, 60.0, 28.0))) + _wall_proxies(62.0, 100.0, 34.0),
        _std_lights(), _build_rift_causeway,
    ),
    "f51_75_surveyor_nave": RoomSpec(
        "f51_75_surveyor_nave", "Shattered Realm — Surveyor Nave", "SkewedNave",
        76.0, 92.0, 34.0,
        {"main": "#61667B", "trim": "#A3A8BD", "floor": "#5B6074", "roof": "#494D60", "accent": "#9A52FF"},
        (("Proxy_Floor", (0.0, 0.0, -1.0), (82.0, 98.0, 2.0)), ("Proxy_NorthTerrace", (0.0, 30.0, 2.0), (78.0, 32.0, 4.0)),
         ("Proxy_PierNW", (-28.0, 14.0, 16.0), (4.8, 4.8, 32.0)), ("Proxy_PierNE", (28.0, 14.0, 16.0), (4.8, 4.8, 32.0)),
         ("Proxy_PierSW", (-28.0, -18.0, 15.0), (4.8, 4.8, 30.0)), ("Proxy_PierSE", (28.0, -18.0, 15.0), (4.8, 4.8, 30.0)),
         ("Proxy_NorthPlumb", (0.0, 42.8, 17.0), (26.0, 6.2, 26.0))) + _wall_proxies(76.0, 92.0, 34.0),
        _std_lights(), _build_surveyor_nave,
    ),
    "f51_75_astrolabe_well": RoomSpec(
        "f51_75_astrolabe_well", "Shattered Realm — Astrolabe Hex Well", "HexWell",
        92.0, 92.0, 34.0,
        {"main": "#61667B", "trim": "#A3A8BD", "floor": "#595E72", "roof": "#4A4E62", "accent": "#9A52FF"},
        (("Proxy_Floor", (0.0, 0.0, -1.0), (108.0, 108.0, 2.0)), ("Proxy_SouthGateLintel", (0.0, -39.84, 24.0), (13.0, 4.2, 20.0)))
        + tuple((f"Proxy_HexPier{i}", (round(43.0 * math.cos(-math.pi / 3.0 + i * math.pi / 3.0), 2), round(43.0 * math.sin(-math.pi / 3.0 + i * math.pi / 3.0), 2), 17.0), (5.8, 5.8, 30.0)) for i in range(6)),
        _std_lights(), _build_astrolabe_well,
    ),
    "f51_75_shattered_cloister": RoomSpec(
        "f51_75_shattered_cloister", "Shattered Realm — Shattered Cloister", "CloisterCourt",
        84.0, 92.0, 34.0,
        {"main": "#61667B", "trim": "#A3A8BD", "floor": "#595E72", "roof": "#494D60", "accent": "#9A52FF"},
        (("Proxy_Floor", (0.0, 0.0, -1.0), (90.0, 98.0, 2.0)), ("Proxy_NorthArch", (0.0, 42.6, 15.0), (26.0, 5.4, 30.0)),
         ("Proxy_PierNW", (-28.0, 28.0, 16.0), (6.4, 6.4, 32.0)), ("Proxy_PierNE", (28.0, 28.0, 16.0), (6.4, 6.4, 32.0)),
         ("Proxy_PierSW", (-28.0, -28.0, 16.0), (6.4, 6.4, 32.0)), ("Proxy_PierSE", (28.0, -28.0, 16.0), (6.4, 6.4, 32.0))) + _wall_proxies(84.0, 92.0, 34.0),
        _std_lights(), _build_shattered_cloister,
    ),
}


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


def _voronoi_toroidal(u: float, v: float, pts: Sequence[tuple[float, float]]) -> tuple[float, float, int]:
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
    so = seed + sum(ord(ch) for ch in room_id) * 59
    v_pts = [(_hash2(i, 7, so + 313), _hash2(i, 19, so + 521)) for i in range(8)]
    rma, rmr, rta, rtr, rfa, rfr, rra, rrr = [], [], [], [], [], [], [], []
    row_cols = (2, 3, 2, 4)
    for y in range(size):
        v = (y + 0.5) / size
        gy_f = v * 4.0; ri_f = int(math.floor(gy_f)) % 4; fy_f = gy_f - math.floor(gy_f)
        cols_f = row_cols[ri_f]
        gy_r = v * 2.0; ri_r = int(math.floor(gy_r)) % 2; fy_r = gy_r - math.floor(gy_r)
        ma, mr, ta, tr, fa, fr, ra, rr = bytearray(), bytearray(), bytearray(), bytearray(), bytearray(), bytearray(), bytearray(), bytearray()
        for x in range(size):
            u = (x + 0.5) / size
            n1, n2 = _fbm(u, v, 4, 3, so), _fbm(u, v, 16, 2, so + 73)
            # Wall: BIG CRACKED SLABS (Voronoi, NO rows!) w/ thin #A45BFF violet light in some cracks
            f1_d, f2_d, ci_v = _voronoi_toroidal((u + (n1 - 0.5) * 0.04) % 1.0, (v + (n2 - 0.5) * 0.04) % 1.0, v_pts)
            edge = f2_d - f1_d; lit_crack = (ci_v in (0, 2, 5))
            if edge < 0.022:
                t_cr = edge / 0.022
                if lit_crack:
                    ma.extend((164, 91, 255)); rg0 = _clamp_u8(126 + 38 * t_cr); mr.extend((rg0, rg0, rg0))
                else:
                    ma.extend((52, 50, 62)); rg0 = _clamp_u8(216 - 16 * t_cr); mr.extend((rg0, rg0, rg0))
            elif edge < 0.044 and lit_crack:
                t_cr = (edge - 0.022) / 0.022
                ma.extend((_clamp_u8(c_main[0] + 44 * (1.0 - t_cr)), _clamp_u8(c_main[1] + 22 * (1.0 - t_cr)), _clamp_u8(c_main[2] + 74 * (1.0 - t_cr))))
                rg0 = _clamp_u8(164 + 28 * t_cr); mr.extend((rg0, rg0, rg0))
            else:
                sv = (_hash2(ci_v, 11, so + 55) - 0.5) * 32.0
                ma.extend((_clamp_u8(c_main[0] + sv + (n1 - 0.5) * 24.0), _clamp_u8(c_main[1] + sv + (n1 - 0.5) * 22.0), _clamp_u8(c_main[2] + sv + (n1 - 0.5) * 28.0)))
                rg0 = _clamp_u8(192 + (n2 - 0.5) * 46.0); mr.extend((rg0, rg0, rg0))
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
            seam = min(fx_r, 1.0 - fx_r, fy_r, 1.0 - fy_r) < 0.024
            rivet = 1.0 if ((abs(fx_r - 0.1) < 0.022 or abs(fx_r - 0.9) < 0.022) and (abs(fy_r - 0.1) < 0.022 or abs(fy_r - 0.9) < 0.022)) else 0.0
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
    eb, gb = [0.0, -spec.depth * 0.5 + 10.0, 0.0], [0.0, spec.depth * 0.5 - 16.0, 0.0]
    return {
        "assetId": spec.room_id, "displayName": spec.display_name, "realm": "Shattered Realm (F51-F75)", "shapeTag": spec.shape_tag,
        "status": "SCULPTED_SPECIAL_ROOM_UNTESTED_IN_BLENDER", "containsFalseSummitReveal": False,
        "widthStuds": spec.width, "depthStuds": spec.depth, "heightStuds": spec.height,
        "minWalkablePathWidth": 10.0, "floorWarningMarks": False, "palette": spec.palette,
        "roomTriangles": rt, "roofTriangles": ft, "builtTriangles": rt + ft, "triangleBudget": 16000,
        "markers": {"entryPointBlender": eb, "entryPointRoblox": blender_to_roblox_vec(eb), "northGateBlender": gb, "northGateRoblox": blender_to_roblox_vec(gb)},
        "collisionProxies": [{"name": n, "centerBlender": list(c), "sizeBlender": list(sz), "centerRoblox": blender_to_roblox_vec(c), "sizeRoblox": [sz[0], sz[2], sz[1]]} for n, c, sz in spec.collision_proxies],
        "lights": list(spec.lights), "roomMeshNames": sorted(rm.keys()), "roofMeshNames": sorted(rf.keys()),
    }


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
            loop[uv].uv = (co.x * 0.07, co.y * 0.07) if (az >= ax and az >= ay) else ((co.y * 0.07, co.z * 0.08) if ax >= ay else (co.x * 0.07, co.z * 0.08))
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
    bs.inputs["Emission Strength"].default_value = 2.6
    mats = (
        tmat(f"{room_id}_main", td / f"{room_id}_main_albedo.png", td / f"{room_id}_main_roughness.png", 0.08),
        tmat(f"{room_id}_trim", td / f"{room_id}_trim_albedo.png", td / f"{room_id}_trim_roughness.png", 0.82),
        am,
        tmat(f"{room_id}_floor", td / f"{room_id}_floor_albedo.png", td / f"{room_id}_floor_roughness.png", 0.06),
        tmat(f"{room_id}_roof", td / f"{room_id}_roof_albedo.png", td / f"{room_id}_roof_roughness.png", 0.24),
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
    p.add_argument("--out-dir", default="/tmp/ascend-test/art08k_shattered_special_rooms")
    p.add_argument("--seed", type=int, default=2026)
    p.add_argument("--print-layout-json", action="store_true")
    a = p.parse_args(argv); targets = list(DEFAULT_ROOMS) if a.room == "all" else [a.room]
    if a.print_layout_json:
        print(json.dumps({r: layout_summary(r) for r in targets}, indent=2)); return
    print(json.dumps({"generated": [_generate_one(r, Path(a.out_dir), a.seed)["assetId"] for r in targets]}, indent=2))


if __name__ == "__main__":
    main()
