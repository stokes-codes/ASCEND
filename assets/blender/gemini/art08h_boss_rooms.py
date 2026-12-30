"""ART-08H — Four Complete Standalone Boss Rooms (F25, F50, F75, F100).

Built per Joshua & Claude's #8226770297 directive ("design whole rooms, not only pieces"):
  - f25_cinderlock_foundry   (96x96x30): Titan Blast Furnace & Chained Anvil Apse
  - f50_glasscrown_rotunda   (98x94x32): Shattered Cathedral Mirror Apse & Rose-Window Organ
  - f75_riftmason_orrery     (96x98x34): Broken Plumbline Arch & Floating Keystone Orrery
  - f100_uncrowned_colonnade (92x100x36): Shattered-Crown Colonnade & Empty Fractured Dais-Arch
                                          (containsFalseSummitReveal = false strictly!)

Floors 2-5 compatible export contract:
  - Room visual meshes in collection "Room" -> exports/{room_id}.glb
  - Roof visual meshes in collection "RoofVisual" -> exports/{room_id}_roof.glb
  - Full scene in exports/{room_id}.blend
  - Simple box collisionProxies stored in PROPOSED_IMPORT_MANIFEST.json (excluded from GLBs)
  - Structured lights data (<= 1 shadowed, <= 4 unshadowed; zero deprecated yellow/gold hexes)
  - Markers: south entryPoint, bossFocalCenter, northGate (Blender & Roblox coords)
  - Guaranteed flat open combat circle >= 64 studs diameter (radius >= 32.0 clear of ALL non-floor solids)
  - Walkable path >= 10.0 studs wide from south entry through center to north gate
  - ZERO emissive/colored warning-like floor marks (matte stone/slate/marble flagstones only)
  - Pure-Python MeshBuilder sculpted IR: outward winding, 0 degens, grounded minZ == 0.0, <= 16,000 tris/room
  - Seamless non-pillowing PBR PNGs (integer 2*pi waves + fBm, mean luma >= 65, std >= 8.0, edge_diff <= 10.0)
  - Vertical Z UV stretch (0.12) on tall walls/piers to eliminate stone tiling distortion.

Offline validation (plain Python 3):
    python3 assets/blender/gemini/validate_art08h_boss_rooms.py
    python3 assets/blender/gemini/art08h_boss_rooms.py --room all --print-layout-json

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


def _make_ring(
    center: Vec3,
    rx: float,
    ry: float,
    segs: int,
    rot: Vec3 = (0.0, 0.0, 0.0),
    mod: Callable[[float], float] | None = None,
) -> list[Vec3]:
    ring: list[Vec3] = []
    for i in range(segs):
        ang = (2.0 * math.pi * i) / segs
        sc = mod(ang) if mod is not None else 1.0
        lp = (rx * sc * math.cos(ang), ry * sc * math.sin(ang), 0.0)
        rp = _rot_xyz(lp, rot[0], rot[1], rot[2])
        ring.append(_vadd(center, rp))
    return ring


class MeshBuilder:
    """Accumulates guaranteed-outward closed triangle shells tagged with mat_idx."""

    def __init__(self) -> None:
        self.verts: list[Vec3] = []
        self.tris: list[Tri] = []
        self.mat_ids: list[int] = []
        self.shell_ranges: list[tuple[int, int]] = []

    def add_shell(self, sv: list[Vec3], st: list[Tri], mat_idx: int) -> None:
        sv, st = _ensure_outward_shell(sv, st)
        base = len(self.verts)
        tstart = len(self.tris)
        self.verts.extend(sv)
        for a, b, c in st:
            self.tris.append((base + a, base + b, base + c))
            self.mat_ids.append(mat_idx)
        self.shell_ranges.append((tstart, len(self.tris)))

    def loft(self, rings: Sequence[Sequence[Vec3]], mat_idx: int = 0, cap_start: bool = True, cap_end: bool = True) -> None:
        nr = len(rings)
        ns = len(rings[0])
        assert all(len(r) == ns for r in rings), f"loft ring mismatch: {[len(r) for r in rings]}"
        sv: list[Vec3] = []
        st: list[Tri] = []
        for r in rings:
            sv.extend(r)
        for ri in range(nr - 1):
            a0 = ri * ns
            b0 = (ri + 1) * ns
            for si in range(ns):
                sn = (si + 1) % ns
                st.append((a0 + si, a0 + sn, b0 + sn))
                st.append((a0 + si, b0 + sn, b0 + si))
        if cap_start:
            c_idx = len(sv)
            sv.append(_centroid(rings[0]))
            for si in range(ns):
                sn = (si + 1) % ns
                st.append((c_idx, sn, si))
        if cap_end:
            c_idx = len(sv)
            sv.append(_centroid(rings[-1]))
            b0 = (nr - 1) * ns
            for si in range(ns):
                sn = (si + 1) % ns
                st.append((c_idx, b0 + si, b0 + sn))
        self.add_shell(sv, st, mat_idx)

    def tube(
        self,
        pts: Sequence[Vec3],
        radii: Sequence[float],
        segs: int = 6,
        mat_idx: int = 0,
        closed: bool = False,
    ) -> None:
        n = len(pts)
        tangents: list[Vec3] = []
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
        v = _vnorm(_vcross(tangents[0], u))
        rings: list[list[Vec3]] = []
        for i in range(n):
            if i > 0:
                ti = tangents[i]
                proj = _vsub(u, _vmul(ti, _vdot(u, ti)))
                if _vlen(proj) < 1e-6:
                    ref2 = (1.0, 0.0, 0.0) if abs(ti[0]) < 0.9 else (0.0, 1.0, 0.0)
                    u = _vnorm(_vcross(ti, ref2))
                else:
                    u = _vnorm(proj)
                v = _vnorm(_vcross(ti, u))
            r = radii[i]
            ring: list[Vec3] = []
            for s in range(segs):
                ang = (2.0 * math.pi * s) / segs
                ring.append(_vadd(pts[i], _vadd(_vmul(u, r * math.cos(ang)), _vmul(v, r * math.sin(ang)))))
            rings.append(ring)
        if closed:
            sv: list[Vec3] = []
            st: list[Tri] = []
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

    def torus(
        self,
        center: Vec3,
        major_r: float,
        minor_r: float,
        major_segs: int = 12,
        minor_segs: int = 5,
        rot: Vec3 = (0.0, 0.0, 0.0),
        mat_idx: int = 1,
    ) -> None:
        pts: list[Vec3] = []
        for i in range(major_segs):
            ang = (2.0 * math.pi * i) / major_segs
            lp = (major_r * math.cos(ang), major_r * math.sin(ang), 0.0)
            pts.append(_vadd(center, _rot_xyz(lp, rot[0], rot[1], rot[2])))
        self.tube(pts, [minor_r] * major_segs, segs=minor_segs, mat_idx=mat_idx, closed=True)

    def box(
        self,
        center: Vec3,
        size: Vec3,
        rot: Vec3 = (0.0, 0.0, 0.0),
        taper_top: tuple[float, float] = (1.0, 1.0),
        mat_idx: int = 0,
    ) -> None:
        hx, hy, hz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
        tx, ty = taper_top
        bot = [
            _vadd(center, _rot_xyz((-hx, -hy, -hz), *rot)),
            _vadd(center, _rot_xyz((hx, -hy, -hz), *rot)),
            _vadd(center, _rot_xyz((hx, hy, -hz), *rot)),
            _vadd(center, _rot_xyz((-hx, hy, -hz), *rot)),
        ]
        top = [
            _vadd(center, _rot_xyz((-hx * tx, -hy * ty, hz), *rot)),
            _vadd(center, _rot_xyz((hx * tx, -hy * ty, hz), *rot)),
            _vadd(center, _rot_xyz((hx * tx, hy * ty, hz), *rot)),
            _vadd(center, _rot_xyz((-hx * tx, hy * ty, hz), *rot)),
        ]
        self.loft([bot, top], mat_idx=mat_idx, cap_start=True, cap_end=True)

    def chain(self, p0: Vec3, p1: Vec3, links: int, width: float = 0.8, tube_r: float = 0.16, mat_idx: int = 1) -> None:
        delta = _vsub(p1, p0)
        total = _vlen(delta)
        step = total / max(links, 1)
        link_len = step * 1.32
        d = _vnorm(delta)
        pitch = math.asin(max(-1.0, min(1.0, -d[1])))
        roll = math.atan2(d[0], max(abs(d[2]), 1e-6)) if d[2] >= 0 else math.atan2(d[0], d[2])
        for i in range(links):
            t = (i + 0.5) / links
            c = _vadd(p0, _vmul(delta, t))
            yaw = 0.0 if (i % 2 == 0) else (math.pi * 0.5)
            n = 8
            pts = [
                _vadd(c, _rot_xyz((width * 0.5 * math.cos(2.0 * math.pi * k / n), 0.0, link_len * 0.5 * math.sin(2.0 * math.pi * k / n)), pitch, roll, yaw))
                for k in range(n)
            ]
            self.tube(pts, [tube_r] * n, segs=4, mat_idx=mat_idx, closed=True)

    def spike(self, base: Vec3, tip: Vec3, radius: float, segs: int = 5, mat_idx: int = 1) -> None:
        mid = _vadd(_vmul(base, 0.55), _vmul(tip, 0.45))
        self.tube([base, mid, tip], [radius, radius * 0.55, max(0.05, radius * 0.14)], segs=segs, mat_idx=mat_idx)

    def bounds(self) -> tuple[list[float], list[float]]:
        mn = [round(min(v[i] for v in self.verts), 4) for i in range(3)]
        mx = [round(max(v[i] for v in self.verts), 4) for i in range(3)]
        return mn, mx


def blender_to_roblox_vec(v: Sequence[float]) -> list[float]:
    return [round(float(v[0]), 4), round(float(v[2]), 4), round(float(-v[1]), 4)]


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


# --------------------------- Shared architectural builders ---------------------------

def _add_shell_and_gate(rm: MeshBuilder, width: float, depth: float, height: float) -> MeshBuilder:
    """Builds grounded matte stone floor (ZERO warning marks!), outer walls with pilasters & south entry gate."""
    hw, hd = width * 0.5, depth * 0.5

    # Dedicated floor mesh (strictly mat_idx=0 matte stone, zero emissive, zero warning rings!)
    fl = MeshBuilder()
    fl.box((0.0, 0.0, -1.0), (width + 4.0, depth + 4.0, 2.0), mat_idx=0)
    # Subtle stepped outer border plinth strictly outside combat circle (|x|>38 or |y|>38)
    for sgn in (-1.0, 1.0):
        fl.box((sgn * (hw - 2.0), 0.0, 0.25), (4.0, depth, 0.5), mat_idx=0)
        fl.box((0.0, sgn * (hd - 2.0), 0.25), (width, 4.0, 0.5), mat_idx=0)

    # Outer walls (north, west, east solid; south split cleanly for 12W x 14H gothic entry portal!)
    rm.box((0.0, hd + 1.5, height * 0.5), (width + 6.0, 3.0, height), mat_idx=0)
    rm.box((-hw - 1.5, 0.0, height * 0.5), (3.0, depth + 2.0, height), mat_idx=0)
    rm.box((hw + 1.5, 0.0, height * 0.5), (3.0, depth + 2.0, height), mat_idx=0)
    # South wall left/right wings + lintel above 12W x 14H opening
    wing_w = hw - 6.0
    rm.box((-6.0 - wing_w * 0.5, -hd - 1.5, height * 0.5), (wing_w + 3.0, 3.0, height), mat_idx=0)
    rm.box((6.0 + wing_w * 0.5, -hd - 1.5, height * 0.5), (wing_w + 3.0, 3.0, height), mat_idx=0)
    rm.box((0.0, -hd - 1.5, 14.0 + (height - 14.0) * 0.5), (12.4, 3.2, height - 14.0), mat_idx=0)

    # Sculpted south gothic entry jambs & pointed arch crown
    for sgn in (-1.0, 1.0):
        rm.box((sgn * 6.8, -hd - 0.3, 7.0), (2.2, 3.6, 14.0), taper_top=(0.90, 0.92), mat_idx=1)
        rm.box((sgn * 6.8, -hd - 0.3, 0.8), (3.0, 4.2, 1.6), taper_top=(0.82, 0.84), mat_idx=1)
    rm.tube([
        (-6.8, -hd - 0.2, 13.6),
        (-4.0, -hd - 0.2, 16.4),
        (0.0, -hd - 0.2, 18.0),
        (4.0, -hd - 0.2, 16.4),
        (6.8, -hd - 0.2, 13.6),
    ], [1.1, 1.0, 1.2, 1.0, 1.1], segs=6, mat_idx=1)

    # Wall buttress pilasters & continuous upper cornice molding (all strictly on perimeter!)
    for py in (-hd + 14.0, 0.0, hd - 14.0):
        for sgn in (-1.0, 1.0):
            rm.box((sgn * (hw - 0.6), py, height * 0.48), (2.8, 3.2, height * 0.96), taper_top=(0.76, 0.84), mat_idx=1)
            rm.box((sgn * (hw - 0.6), py, 1.0), (3.8, 4.2, 2.0), taper_top=(0.82, 0.82), mat_idx=0)
    for sgn in (-1.0, 1.0):
        rm.box((sgn * (hw + 0.2), 0.0, height - 1.5), (3.6, depth + 2.0, 2.6), mat_idx=1)
    rm.box((0.0, hd + 0.2, height - 1.5), (width + 4.0, 3.6, 2.6), mat_idx=1)
    rm.box((0.0, -hd - 0.2, height - 1.5), (width + 4.0, 3.6, 2.6), mat_idx=1)
    return fl


def _add_high_sconces(rm: MeshBuilder, hw: float, ys: Sequence[float], z: float = 12.0) -> None:
    """Wall-mounted iron torches with high emissive flames (mat_idx=2, well above floor)."""
    for py in ys:
        for sgn in (-1.0, 1.0):
            bx = sgn * (hw - 1.8)
            rm.tube([(sgn * (hw + 0.2), py, z - 1.6), (bx, py, z - 0.4)], [0.30, 0.22], segs=5, mat_idx=1)
            rm.loft([
                _make_ring((bx, py, z - 0.4), 0.55, 0.55, 6),
                _make_ring((bx, py, z + 0.4), 0.95, 0.95, 6),
            ], mat_idx=1)
            rm.loft([
                _make_ring((bx, py, z + 0.35), 0.58, 0.58, 6),
                _make_ring((bx, py, z + 1.45), 0.35, 0.35, 6),
                _make_ring((bx, py, z + 2.05), 0.12, 0.12, 6),
            ], mat_idx=2)


# --------------------------- Room 1: F25 Cinderlock Foundry (96x96x30 — Chamfered Octagon V2) ---------------------------

def _build_f25_cinderlock() -> tuple[dict[str, MeshBuilder], dict[str, MeshBuilder]]:
    """V2 showpiece answering Claude #8227523837: chamfered octagonal foundry, cut-ashlar walls,
    stepped plinth foot, recessed arched grate bays, mid string-course, crenelated battlement crown,
    4x4 cut flagstone floor (mat_idx=3, zero warning marks), distinct warm soot-basalt + copper palette."""
    w, d, h = 96.0, 96.0, 30.0
    hw, hd = w * 0.5, d * 0.5
    fl = MeshBuilder()
    # Grounded monumental 4x4 cut court-slab floor (mat_idx=3, matte stone, ZERO emissives!)
    fl.box((0.0, 0.0, -1.0), (w + 6.0, d + 6.0, 2.0), mat_idx=3)
    # Subtle matte outer octagonal stone border curb (strictly outside r=38 combat circle!)
    for sgn in (-1.0, 1.0):
        fl.box((sgn * 43.0, 0.0, 0.14), (6.0, 50.0, 0.28), mat_idx=0)
        fl.box((0.0, sgn * 43.0, 0.14), (50.0, 6.0, 0.28), mat_idx=0)
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            fl.box((sx * 36.0, sy * 36.0, 0.14), (24.0, 6.0, 0.28), rot=(0.0, 0.0, sx * sy * -math.pi * 0.25), mat_idx=0)

    rm = MeshBuilder()
    # Primary N/W/E walls + split S wall for 12W x 14H gothic entry portal (shorter straight spans to meet chamfers!)
    rm.box((0.0, hd + 1.5, h * 0.5), (56.0, 3.0, h), mat_idx=0)
    rm.box((-hw - 1.5, 0.0, h * 0.5), (3.0, 56.0, h), mat_idx=0)
    rm.box((hw + 1.5, 0.0, h * 0.5), (3.0, 56.0, h), mat_idx=0)
    rm.box((-17.0, -hd - 1.5, h * 0.5), (22.0, 3.0, h), mat_idx=0)
    rm.box((17.0, -hd - 1.5, h * 0.5), (22.0, 3.0, h), mat_idx=0)
    rm.box((0.0, -hd - 1.5, 14.0 + (h - 14.0) * 0.5), (12.4, 3.2, h - 14.0), mat_idx=0)

    # 4 massive 45-deg chamfered octagonal corner walls (non-rectangle silhouette!)
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            ang = sx * sy * -math.pi * 0.25
            cx, cy = sx * 38.0, sy * 38.0
            rm.box((cx, cy, h * 0.5), (34.0, 4.0, h), rot=(0.0, 0.0, ang), mat_idx=0)
            # Stepped plinth foot (baseboard) + corbeled mid string-course ledge + top cornice
            nx, ny = -sx * 0.7071, -sy * 0.7071
            rm.box((cx + nx * 1.6, cy + ny * 1.6, 1.8), (33.0, 2.4, 3.6), rot=(0.0, 0.0, ang), taper_top=(0.98, 0.72), mat_idx=1)
            rm.box((cx + nx * 1.4, cy + ny * 1.4, 15.2), (33.0, 2.0, 1.8), rot=(0.0, 0.0, ang), mat_idx=1)
            # Stepped crenelated battlements breaking the straight top edge!
            for off in (-10.0, 0.0, 10.0):
                tx = cx + math.cos(ang) * off + nx * 1.2
                ty = cy + math.sin(ang) * off + ny * 1.2
                rm.box((tx, ty, h + 1.8), (5.0, 3.4, 3.6), rot=(0.0, 0.0, ang), taper_top=(0.82, 0.82), mat_idx=1)
            # Recessed arched furnace-bay ribs & hanging smelter chain inside every chamfer alcove!
            for off in (-8.5, 8.5):
                bx = cx + math.cos(ang) * off + nx * 2.1
                by = cy + math.sin(ang) * off + ny * 2.1
                rm.box((bx, by, 14.0), (2.4, 2.6, 28.0), rot=(0.0, 0.0, ang), taper_top=(0.82, 0.82), mat_idx=1)
            rm.tube([
                (cx + math.cos(ang) * -8.5 + nx * 2.2, cy + math.sin(ang) * -8.5 + ny * 2.2, 20.0),
                (cx + nx * 2.4, cy + ny * 2.4, 25.0),
                (cx + math.cos(ang) * 8.5 + nx * 2.2, cy + math.sin(ang) * 8.5 + ny * 2.2, 20.0),
            ], [1.2, 1.4, 1.2], segs=5, mat_idx=1)
            # Twin forged iron blast pipes inside chamfer bay
            for off in (-3.2, 3.2):
                px = cx + math.cos(ang) * off + nx * 1.8
                py = cy + math.sin(ang) * off + ny * 1.8
                rm.tube([(px, py, 3.2), (px, py, 23.0)], [0.68, 0.62], segs=6, mat_idx=1)
            rm.chain((cx + nx * 2.8, cy + ny * 2.8, 23.5), (cx + nx * 3.0, cy + ny * 3.0, 12.0), links=5, width=0.85, tube_r=0.18, mat_idx=1)

    # Stepped plinth foot, mid string-course ledge, recessed arched bays & crenelated top along W/E straight walls!
    for sgn in (-1.0, 1.0):
        rm.box((sgn * (hw - 0.8), 0.0, 1.8), (2.6, 54.0, 3.6), taper_top=(0.76, 0.98), mat_idx=1)
        rm.box((sgn * (hw - 0.7), 0.0, 15.2), (2.2, 54.0, 1.8), mat_idx=1)
        # Crenelated merlons along top edge
        for my in (-22.0, -11.0, 0.0, 11.0, 22.0):
            rm.box((sgn * (hw - 0.6), my, h + 2.0), (3.6, 5.4, 4.0), taper_top=(0.82, 0.84), mat_idx=1)
        # Protruding twin-ribbed furnace buttresses framing 2 deep recessed arched grate bays per side
        for py in (-24.0, -8.0, 8.0, 24.0):
            rm.box((sgn * (hw - 1.6), py, 14.5), (3.6, 3.4, 29.0), taper_top=(0.78, 0.86), mat_idx=1)
            rm.box((sgn * (hw - 1.8), py, 1.8), (4.6, 4.8, 3.6), taper_top=(0.82, 0.84), mat_idx=0)
        for by in (-16.0, 0.0, 16.0):
            rm.tube([(sgn * (hw - 1.6), by - 7.4, 20.5), (sgn * (hw - 1.8), by, 25.4), (sgn * (hw - 1.6), by + 7.4, 20.5)], [1.1, 1.3, 1.1], segs=5, mat_idx=1)
            for gy in (-3.6, -1.2, 1.2, 3.6):
                rm.tube([(sgn * (hw - 1.0), by + gy, 3.4), (sgn * (hw - 1.0), by + gy, 21.8)], [0.34, 0.34], segs=5, mat_idx=1)
        # South wall stepped plinth & merlons flanking entry gate
        rm.box((sgn * 17.0, -hd + 0.8, 1.8), (21.0, 2.4, 3.6), taper_top=(0.98, 0.76), mat_idx=1)
        rm.box((sgn * 17.0, -hd + 0.7, 15.2), (21.0, 2.0, 1.8), mat_idx=1)
        for mx in (11.0, 21.0):
            rm.box((sgn * mx, -hd + 0.6, h + 1.8), (5.0, 3.4, 3.6), taper_top=(0.82, 0.82), mat_idx=1)

    # Sculpted gothic south entry gate jambs & pointed arch crown
    for sgn in (-1.0, 1.0):
        rm.box((sgn * 6.8, -hd - 0.3, 7.0), (2.4, 3.8, 14.0), taper_top=(0.88, 0.92), mat_idx=1)
        rm.box((sgn * 6.8, -hd - 0.3, 0.9), (3.4, 4.4, 1.8), taper_top=(0.82, 0.84), mat_idx=0)
    rm.tube([(-6.8, -hd - 0.2, 13.6), (-4.0, -hd - 0.2, 16.4), (0.0, -hd - 0.2, 18.2), (4.0, -hd - 0.2, 16.4), (6.8, -hd - 0.2, 13.6)], [1.15, 1.05, 1.3, 1.05, 1.15], segs=6, mat_idx=1)
    _add_high_sconces(rm, hw - 1.2, (-16.0, 0.0, 16.0), z=12.5)

    # Monumental North Centerpiece: TITAN BLAST FURNACE & CHAINED ANVIL APSE (Y=+38.5..+48.0)
    ap = MeshBuilder()
    ap.box((0.0, 44.0, 13.8), (34.0, 8.6, 27.6), taper_top=(0.82, 0.88), mat_idx=0)
    for sgn in (-1.0, 1.0):
        ap.tube([(sgn * 10.6, 39.2, 0.0), (sgn * 10.6, 38.8, 12.0), (sgn * 7.8, 38.6, 19.6), (sgn * 2.8, 38.5, 23.4)], [2.4, 2.3, 2.1, 1.9], segs=6, mat_idx=1)
        ap.loft([_make_ring((sgn * 15.8, 43.2, 0.0), 3.6, 3.6, 8), _make_ring((sgn * 15.8, 43.2, 16.0), 3.0, 3.0, 8), _make_ring((sgn * 16.4, 43.2, 29.8), 2.5, 2.5, 8)], mat_idx=1)
        ap.torus((sgn * 16.4, 43.2, 29.0), 3.1, 0.58, major_segs=10, minor_segs=4, mat_idx=1)
        ap.chain((sgn * 11.2, 39.4, 21.4), (sgn * 25.4, 44.2, 29.0), links=6, width=1.4, tube_r=0.28, mat_idx=1)
    ap.box((0.0, 41.2, 8.8), (15.6, 1.8, 15.2), mat_idx=2)
    for bx in (-6.0, -3.0, 0.0, 3.0, 6.0):
        ap.tube([(bx, 39.4, 0.8), (bx, 39.4, 17.6)], [0.46, 0.44], segs=5, mat_idx=1)
    ap.box((0.0, 38.8, 1.2), (22.0, 4.4, 2.4), taper_top=(0.90, 0.82), mat_idx=1)
    ap.torus((0.0, 38.2, 24.4), 3.6, 0.52, major_segs=10, minor_segs=4, mat_idx=1)
    ap.chain((0.0, 38.2, 29.4), (0.0, 38.2, 24.4), links=3, width=0.9, tube_r=0.18, mat_idx=1)

    ap_min_z = min(v[2] for v in ap.verts)
    if abs(ap_min_z) > 1e-6:
        ap.verts = [(v[0], v[1], v[2] - ap_min_z) for v in ap.verts]

    # RoofVisual: 8 radiating soaring octagonal furnace ribs + giant suspended smelter fire-wheel chandelier
    rf = MeshBuilder()
    for k in range(8):
        a = k * math.pi * 0.25
        rf.tube([(46.0 * math.cos(a), 46.0 * math.sin(a), 27.6), (26.0 * math.cos(a), 26.0 * math.sin(a), 32.0), (10.5 * math.cos(a), 10.5 * math.sin(a), 33.4)], [1.6, 1.7, 1.5], segs=6, mat_idx=1)
    rf.box((0.0, 0.0, 34.4), (w + 6.0, d + 6.0, 2.4), mat_idx=0)
    rf.torus((0.0, 0.0, 32.8), 10.5, 1.1, major_segs=16, minor_segs=5, mat_idx=1)
    # Colossal suspended iron fire-wheel chandelier high overhead (Z=21.5..32.6)
    rf.torus((0.0, 0.0, 22.0), 8.2, 0.78, major_segs=16, minor_segs=5, mat_idx=1)
    for k in range(4):
        a = k * math.pi * 0.5 + 0.785
        rf.chain((10.0 * math.cos(a), 10.0 * math.sin(a), 32.6), (8.2 * math.cos(a), 8.2 * math.sin(a), 22.6), links=5, width=0.8, tube_r=0.16, mat_idx=1)
    for k in range(8):
        a = k * math.pi * 0.25
        fx, fy = 8.2 * math.cos(a), 8.2 * math.sin(a)
        rf.loft([_make_ring((fx, fy, 22.5), 0.75, 0.75, 6), _make_ring((fx, fy, 24.4), 0.30, 0.30, 6)], mat_idx=2)
    return {"Floor": fl, "ShellAndPiers": rm, "NorthFurnaceApse": ap}, {"VaultAndChandeliers": rf}


# --------------------------- Room 2: F50 Glasscrown Rotunda (98x94x32) ---------------------------

def _build_f50_glasscrown() -> tuple[dict[str, MeshBuilder], dict[str, MeshBuilder]]:
    w, d, h = 98.0, 94.0, 32.0
    hw, hd = w * 0.5, d * 0.5
    rm = MeshBuilder()
    fl = _add_shell_and_gate(rm, w, d, h)

    # 8 slim octagonal mirror piers (at (+-41,+-16), (+-31,+-33) — min dist 41.0 > 32.0!)
    for px, py in (
        (-41.0, -16.0), (41.0, -16.0), (-41.0, 16.0), (41.0, 16.0),
        (-31.0, -33.0), (31.0, -33.0), (-31.0, 33.0), (31.0, 33.0),
    ):
        rm.loft([
            _make_ring((px, py, 0.0), 2.8, 2.8, 8),
            _make_ring((px, py, 2.2), 2.2, 2.2, 8),
            _make_ring((px, py, 26.5), 1.8, 1.8, 8),
            _make_ring((px, py, 29.0), 2.9, 2.9, 8),
        ], mat_idx=0)
        rm.torus((px, py, 14.0), 2.1, 0.32, major_segs=8, minor_segs=4, mat_idx=1)
        rm.torus((px, py, 28.6), 2.8, 0.36, major_segs=8, minor_segs=4, mat_idx=1)

    # Unforgettable centerpiece: SHATTERED CATHEDRAL MIRROR APSE & ROSE-WINDOW ORGAN (Y=+39..+47)
    ap = MeshBuilder()
    # Tall gothic pointed outer frame
    for sgn in (-1.0, 1.0):
        ap.tube([
            (sgn * 16.0, 41.2, 0.0),
            (sgn * 16.0, 41.2, 16.0),
            (sgn * 11.4, 41.2, 25.4),
            (sgn * 3.2, 41.2, 30.8),
        ], [2.2, 2.0, 1.8, 1.6], segs=6, mat_idx=1)
    # Giant spoked circular rose window (r=9.8 at Z=19.8) w/ 8 mullions & rose crystal core!
    rc_y, rc_z = 41.8, 19.6
    ap.torus((0.0, rc_y, rc_z), 9.6, 0.85, major_segs=16, minor_segs=5, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    ap.torus((0.0, rc_y, rc_z), 4.4, 0.55, major_segs=12, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    for k in range(8):
        ang = k * math.pi * 0.25
        ap.tube([
            (0.0, rc_y, rc_z),
            (9.4 * math.cos(ang), rc_y, rc_z + 9.4 * math.sin(ang)),
        ], [0.32, 0.36], segs=4, mat_idx=1)
    # Rose crystal glow disc deeply nested inside tracery
    ap.loft([
        _make_ring((0.0, rc_y + 0.9, rc_z), 8.8, 8.8, 12, rot=(math.pi * 0.5, 0.0, 0.0)),
        _make_ring((0.0, rc_y + 1.8, rc_z), 8.6, 8.6, 12, rot=(math.pi * 0.5, 0.0, 0.0)),
    ], mat_idx=2)
    # Stepped organ-pipe spires beneath the rose window
    for oi, ox in enumerate((-10.4, -7.8, -5.2, -2.6, 0.0, 2.6, 5.2, 7.8, 10.4)):
        oh = 10.6 - abs(ox) * 0.35 + (1.8 if oi % 2 == 0 else 0.0)
        ap.loft([
            _make_ring((ox, 40.6, 1.8), 0.72, 0.72, 6),
            _make_ring((ox, 40.6, oh), 0.66, 0.66, 6),
            _make_ring((ox, 40.6, oh + 1.6), 0.14, 0.14, 6),
        ], mat_idx=1)
    ap.box((0.0, 41.2, 1.1), (27.0, 5.4, 2.2), taper_top=(0.94, 0.86), mat_idx=0)
    _add_high_sconces(rm, hw, (-24.0, 0.0, 24.0), z=12.5)

    # RoofVisual: soaring cathedral ribs + 3 suspended crystal-crown chandeliers
    rf = MeshBuilder()
    for ry in (-26.0, 0.0, 26.0):
        rf.tube([
            (-hw, ry, 27.0),
            (-24.0, ry, 31.6),
            (0.0, ry, 33.4),
            (24.0, ry, 31.6),
            (hw, ry, 27.0),
        ], [1.4, 1.5, 1.8, 1.5, 1.4], segs=6, mat_idx=1)
    rf.box((0.0, 0.0, 34.0), (w + 6.0, d + 6.0, 2.2), mat_idx=0)
    for cx, cy, cz in ((0.0, 0.0, 23.6), (-18.0, 14.0, 25.0), (18.0, 14.0, 25.0)):
        rf.chain((cx, cy, 33.0), (cx, cy, cz + 1.6), links=4, width=0.6, tube_r=0.12, mat_idx=1)
        rf.torus((cx, cy, cz), 3.6, 0.42, major_segs=10, minor_segs=4, mat_idx=1)
        for k in range(4):
            a = k * math.pi * 0.5
            rf.spike((cx + 3.6 * math.cos(a), cy + 3.6 * math.sin(a), cz), (cx + 3.6 * math.cos(a), cy + 3.6 * math.sin(a), cz - 2.6), 0.45, segs=4, mat_idx=2)

    return {"Floor": fl, "ShellAndPiers": rm, "NorthMirrorApse": ap}, {"VaultAndChandeliers": rf}


# --------------------------- Room 3: F75 Riftmason Orrery (96x98x34) ---------------------------

def _build_f75_riftmason() -> tuple[dict[str, MeshBuilder], dict[str, MeshBuilder]]:
    w, d, h = 96.0, 98.0, 34.0
    hw, hd = w * 0.5, d * 0.5
    rm = MeshBuilder()
    fl = _add_shell_and_gate(rm, w, d, h)

    # 4 massive fractured corner-flanking monolith piers (at (+-36,+-30) — min dist 41.0 > 32.0!)
    for px, py, tilt in ((-36.0, -30.0, 0.08), (36.0, -30.0, -0.08), (-36.0, 30.0, -0.07), (36.0, 30.0, 0.07)):
        rm.box((px, py, 2.0), (8.4, 8.4, 4.0), taper_top=(0.86, 0.86), mat_idx=1)
        rm.box((px, py, 14.2), (6.4, 6.4, 21.0), rot=(0.0, tilt, 0.35), taper_top=(0.78, 0.78), mat_idx=0)
        rm.box((px + tilt * 6.0, py, 27.6), (5.8, 5.8, 5.2), rot=(0.08, -tilt, 0.15), mat_idx=1)
        rm.torus((px, py, 15.0), 3.9, 0.42, major_segs=8, minor_segs=4, rot=(0.12, -tilt, 0.0), mat_idx=1)

    # Unforgettable centerpiece: BROKEN PLUMBLINE ARCH & GIANT FLOATING KEYSTONE ORRERY (Y=+38..+48)
    ap = MeshBuilder()
    for sgn in (-1.0, 1.0):
        # Fractured twin arch limbs stopping short of keystone (deliberate architectural gap!)
        ap.tube([
            (sgn * 17.5, 42.0, 0.0),
            (sgn * 17.0, 42.0, 14.0),
            (sgn * 12.6, 42.0, 23.6),
            (sgn * 6.4, 42.0, 28.4),
        ], [2.8, 2.5, 2.2, 1.8], segs=6, mat_idx=0)
        # Taut iron plumbline chain & heavy faceted bob weight framing the arch opening
        ap.chain((sgn * 12.8, 41.2, 23.0), (sgn * 12.8, 41.2, 7.6), links=6, width=0.65, tube_r=0.14, mat_idx=1)
        ap.spike((sgn * 12.8, 41.2, 8.2), (sgn * 12.8, 41.2, 4.0), 1.35, segs=6, mat_idx=1)
    # Giant tilted concentric astrolabe rings encircling the floating violet keystone monolith
    oy, oz = 42.6, 19.2
    ap.torus((0.0, oy, oz), 9.4, 0.78, major_segs=14, minor_segs=5, rot=(math.pi * 0.5 + 0.25, 0.35, 0.0), mat_idx=1)
    ap.torus((0.0, oy, oz), 6.2, 0.58, major_segs=12, minor_segs=4, rot=(math.pi * 0.5 - 0.35, -0.45, 0.25), mat_idx=1)
    ap.loft([
        _make_ring((0.0, oy, oz - 5.2), 0.7, 0.7, 6),
        _make_ring((0.0, oy, oz), 2.8, 2.4, 6),
        _make_ring((0.0, oy, oz + 5.2), 0.7, 0.7, 6),
    ], mat_idx=2)
    # Grounded plinth block directly beneath (zero combat encroachment: Y >= 39.2)
    ap.box((0.0, 42.4, 1.5), (16.0, 6.2, 3.0), taper_top=(0.86, 0.80), mat_idx=1)
    _add_high_sconces(rm, hw, (-18.0, 12.0), z=13.0)

    # RoofVisual: fractured cantilevered vault ribs + open dark star-rift coffer overhead
    rf = MeshBuilder()
    for ry in (-30.0, 0.0, 30.0):
        for sgn in (-1.0, 1.0):
            rf.tube([
                (sgn * hw, ry, 28.0),
                (sgn * 28.0, ry, 33.4),
                (sgn * 13.0, ry, 35.0),
            ], [1.6, 1.5, 1.2], segs=6, mat_idx=1)
    # Outer roof border framing wide central sky-rift opening
    for sgn in (-1.0, 1.0):
        rf.box((sgn * 34.0, 0.0, 35.6), (32.0, d + 4.0, 2.2), mat_idx=0)
        rf.box((0.0, sgn * 35.0, 35.6), (40.0, 32.0, 2.2), mat_idx=0)
    rf.torus((0.0, 0.0, 34.2), 14.0, 0.82, major_segs=14, minor_segs=5, rot=(0.06, -0.06, 0.0), mat_idx=1)

    # Ground NorthPlumblineOrrery exactly flush to Z=0.0 (zero below-floor tube lip)
    ap_min_z = min(v[2] for v in ap.verts)
    if abs(ap_min_z) > 1e-6:
        ap.verts = [(v[0], v[1], v[2] - ap_min_z) for v in ap.verts]
    return {"Floor": fl, "ShellAndPiers": rm, "NorthPlumblineOrrery": ap}, {"VaultAndOculus": rf}


# --------------------------- Room 4: F100 Uncrowned Colonnade (92x100x36) ---------------------------

def _build_f100_uncrowned() -> tuple[dict[str, MeshBuilder], dict[str, MeshBuilder]]:
    """STRICT RULE: containsFalseSummitReveal = false (NO spoiler text/carvings!)."""
    w, d, h = 92.0, 100.0, 36.0
    hw, hd = w * 0.5, d * 0.5
    rm = MeshBuilder()
    fl = _add_shell_and_gate(rm, w, d, h)

    # 10 pale marble fluted colonnade columns (X=+-37, Y=-36,-18,0,+18,+36 — min dist 37.0 > 32.0!)
    for py in (-36.0, -18.0, 0.0, 18.0, 36.0):
        for sgn in (-1.0, 1.0):
            px = sgn * 37.0
            rm.box((px, py, 1.4), (5.8, 5.8, 2.8), taper_top=(0.86, 0.86), mat_idx=1)
            rm.loft([
                _make_ring((px, py, 2.8), 2.1, 2.1, 10, mod=lambda a: 1.0 + 0.08 * math.cos(a * 5.0)),
                _make_ring((px, py, 27.6), 1.75, 1.75, 10, mod=lambda a: 1.0 + 0.08 * math.cos(a * 5.0)),
            ], mat_idx=0)
            rm.box((px, py, 29.0), (5.6, 5.6, 2.6), taper_top=(1.08, 1.08), mat_idx=1)
    # Continuous pale marble colonnade architraves along east & west rows
    for sgn in (-1.0, 1.0):
        rm.box((sgn * 37.0, 0.0, 31.4), (4.8, 82.0, 2.8), mat_idx=1)

    # Unforgettable centerpiece: SHATTERED-CROWN COLONNADE & EMPTY FRACTURED DAIS-ARCH (Y=+38..+49)
    ap = MeshBuilder()
    # Stepped empty somber marble dais strictly north of Y=+38.0
    ap.box((0.0, 43.2, 1.0), (26.0, 9.2, 2.0), taper_top=(0.94, 0.90), mat_idx=0)
    ap.box((0.0, 44.2, 2.6), (16.0, 6.4, 1.6), taper_top=(0.92, 0.88), mat_idx=1)
    # Empty high-backed stone throne frame (no text, no reveal!)
    ap.box((0.0, 46.2, 6.6), (5.4, 2.8, 7.6), taper_top=(0.78, 0.86), mat_idx=1)
    ap.box((0.0, 45.2, 4.2), (6.4, 3.6, 1.6), mat_idx=0)
    # Tri-arch royal backdrop pillars
    for ox in (-13.0, -6.5, 6.5, 13.0):
        ph = 24.0 if abs(ox) < 10.0 else 19.0
        ap.loft([
            _make_ring((ox, 46.4, 1.6), 1.8, 1.8, 8),
            _make_ring((ox, 46.4, ph), 1.45, 1.45, 8),
        ], mat_idx=0)
    # Giant SPLIT hollow broken royal crown silhouetted above empty dais (memorable icon!)
    for sgn in (-1.0, 1.0):
        pts = [
            (sgn * 1.4, 45.0, 21.6),
            (sgn * 5.8, 44.8, 22.4),
            (sgn * 9.8, 44.4, 24.2),
        ]
        ap.tube(pts, [1.2, 1.25, 1.15], segs=6, mat_idx=1)
        for sx, sz, tz in ((3.6, 22.0, 28.2), (7.6, 23.2, 30.8)):
            ap.spike((sgn * sx, 44.7, sz), (sgn * (sx + 1.2), 44.4, tz), 0.95, segs=5, mat_idx=1)
    # Subtle pale-blue moonlight halo strictly behind upper broken crown (high above floor!)
    ap.torus((0.0, 46.2, 24.8), 11.4, 0.48, major_segs=14, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=2)
    _add_high_sconces(rm, hw, (-27.0, -9.0, 9.0, 27.0), z=12.0)

    # RoofVisual: marble barrel-vault ribs framing a wide circular sky-oculus + minimalist iron crown ring
    rf = MeshBuilder()
    for ry in (-32.0, -10.0, 10.0, 32.0):
        for sgn in (-1.0, 1.0):
            rf.tube([
                (sgn * hw, ry, 31.2),
                (sgn * 26.0, ry, 35.8),
                (sgn * 12.5, ry, 37.2),
            ], [1.4, 1.4, 1.2], segs=6, mat_idx=1)
    for sgn in (-1.0, 1.0):
        rf.box((sgn * 31.0, 0.0, 37.8), (34.0, d + 4.0, 2.2), mat_idx=0)
        rf.box((0.0, sgn * 34.0, 37.8), (36.0, 36.0, 2.2), mat_idx=0)
    rf.torus((0.0, 0.0, 36.6), 14.5, 0.92, major_segs=16, minor_segs=5, mat_idx=1)
    rf.torus((0.0, 0.0, 29.2), 9.6, 0.48, major_segs=14, minor_segs=4, mat_idx=2)
    for k in range(4):
        a = k * math.pi * 0.5 + 0.785
        rf.chain((11.5 * math.cos(a), 11.5 * math.sin(a), 36.6), (9.6 * math.cos(a), 9.6 * math.sin(a), 29.6), links=3, width=0.6, tube_r=0.12, mat_idx=1)

    return {"Floor": fl, "ShellAndPiers": rm, "NorthCrownApse": ap}, {"VaultAndOculus": rf}


# --------------------------- Room registry, collision boxes & lights data ---------------------------

@dataclass(frozen=True)
class RoomSpec:
    room_id: str
    display_name: str
    floor: int
    boss_name: str
    width: float
    depth: float
    height: float
    contains_false_summit_reveal: bool
    palette: dict[str, str]
    centerpiece_note: str
    collision_proxies: tuple[tuple[str, Vec3, Vec3], ...]
    lights: tuple[dict[str, Any], ...]
    builder: Callable[[], tuple[dict[str, MeshBuilder], dict[str, MeshBuilder]]]


def _wall_proxies(w: float, d: float, h: float) -> tuple[tuple[str, Vec3, Vec3], ...]:
    hw, hd = w * 0.5, d * 0.5
    wing_w = hw - 6.0
    return (
        ("Proxy_Floor", (0.0, 0.0, -1.0), (w + 4.0, d + 4.0, 2.0)),
        ("Proxy_NorthWall", (0.0, hd + 1.5, h * 0.5), (w + 6.0, 3.0, h)),
        ("Proxy_WestWall", (-hw - 1.5, 0.0, h * 0.5), (3.0, d + 2.0, h)),
        ("Proxy_EastWall", (hw + 1.5, 0.0, h * 0.5), (3.0, d + 2.0, h)),
        ("Proxy_SouthWallW", (-6.0 - wing_w * 0.5, -hd - 1.5, h * 0.5), (wing_w + 3.0, 3.0, h)),
        ("Proxy_SouthWallE", (6.0 + wing_w * 0.5, -hd - 1.5, h * 0.5), (wing_w + 3.0, 3.0, h)),
        ("Proxy_SouthGateLintel", (0.0, -hd - 1.5, 14.0 + (h - 14.0) * 0.5), (12.4, 3.2, h - 14.0)),
    )


ROOM_SPECS: dict[str, RoomSpec] = {
    "f25_cinderlock_foundry": RoomSpec(
        room_id="f25_cinderlock_foundry",
        display_name="Floor 25 — Cinderlock Blast Foundry",
        floor=25,
        boss_name="Cinderlock",
        width=96.0,
        depth=96.0,
        height=30.0,
        contains_false_summit_reveal=False,
        palette={"main": "#66554E", "trim": "#9B6F50", "accent": "#E05A24", "floor": "#6A615E"},
        centerpiece_note="Chamfered octagonal foundry w/ cut-ashlar walls, recessed grate bays, battlements & Titan Blast Furnace",
        collision_proxies=_wall_proxies(96.0, 96.0, 30.0) + (
            ("Proxy_NorthApse", (0.0, 42.6, 13.8), (34.0, 10.8, 27.6)),
            ("Proxy_ChamferNW", (-38.0, 38.0, 15.0), (14.0, 14.0, 30.0)),
            ("Proxy_ChamferNE", (38.0, 38.0, 15.0), (14.0, 14.0, 30.0)),
            ("Proxy_ChamferSW", (-38.0, -38.0, 15.0), (14.0, 14.0, 30.0)),
            ("Proxy_ChamferSE", (38.0, -38.0, 15.0), (14.0, 14.0, 30.0)),
        ),
        lights=(
            {"name": "Key_FurnaceHearth", "type": "SPOT", "shadowed": True, "color": "#E88B5A", "energy": 6500.0, "positionBlender": [0.0, 28.0, 24.0]},
            {"name": "Fill_SW", "type": "POINT", "shadowed": False, "color": "#C98D6B", "energy": 900.0, "positionBlender": [-36.0, -24.0, 14.0]},
            {"name": "Fill_SE", "type": "POINT", "shadowed": False, "color": "#C98D6B", "energy": 900.0, "positionBlender": [36.0, -24.0, 14.0]},
            {"name": "Rim_NW", "type": "POINT", "shadowed": False, "color": "#D96A3A", "energy": 1100.0, "positionBlender": [-32.0, 32.0, 16.0]},
            {"name": "Rim_NE", "type": "POINT", "shadowed": False, "color": "#D96A3A", "energy": 1100.0, "positionBlender": [32.0, 32.0, 16.0]},
        ),
        builder=_build_f25_cinderlock,
    ),
    "f50_glasscrown_rotunda": RoomSpec(
        room_id="f50_glasscrown_rotunda",
        display_name="Floor 50 — Glasscrown Mirror Rotunda",
        floor=50,
        boss_name="Glasscrown",
        width=98.0,
        depth=94.0,
        height=32.0,
        contains_false_summit_reveal=False,
        palette={"main": "#6E6674", "trim": "#B0A4B8", "accent": "#E04A7A"},
        centerpiece_note="Shattered cathedral mirror apse with spoked rose window & stepped organ spires",
        collision_proxies=_wall_proxies(98.0, 94.0, 32.0) + (
            ("Proxy_NorthApse", (0.0, 42.6, 15.0), (28.0, 8.6, 30.0)),
            ("Proxy_PierW1", (-41.0, -16.0, 14.5), (4.8, 4.8, 29.0)),
            ("Proxy_PierE1", (41.0, -16.0, 14.5), (4.8, 4.8, 29.0)),
            ("Proxy_PierW2", (-41.0, 16.0, 14.5), (4.8, 4.8, 29.0)),
            ("Proxy_PierE2", (41.0, 16.0, 14.5), (4.8, 4.8, 29.0)),
            ("Proxy_PierNW", (-31.0, 33.0, 14.5), (4.8, 4.8, 29.0)),
            ("Proxy_PierNE", (31.0, 33.0, 14.5), (4.8, 4.8, 29.0)),
            ("Proxy_PierSW", (-31.0, -33.0, 14.5), (4.8, 4.8, 29.0)),
            ("Proxy_PierSE", (31.0, -33.0, 14.5), (4.8, 4.8, 29.0)),
        ),
        lights=(
            {"name": "Key_RoseWindow", "type": "SPOT", "shadowed": True, "color": "#E68AAE", "energy": 6200.0, "positionBlender": [0.0, 26.0, 26.0]},
            {"name": "Fill_SW", "type": "POINT", "shadowed": False, "color": "#C4B5D4", "energy": 950.0, "positionBlender": [-34.0, -24.0, 16.0]},
            {"name": "Fill_SE", "type": "POINT", "shadowed": False, "color": "#C4B5D4", "energy": 950.0, "positionBlender": [34.0, -24.0, 16.0]},
            {"name": "Rim_NW", "type": "POINT", "shadowed": False, "color": "#E06694", "energy": 1000.0, "positionBlender": [-28.0, 30.0, 18.0]},
            {"name": "Rim_NE", "type": "POINT", "shadowed": False, "color": "#E06694", "energy": 1000.0, "positionBlender": [28.0, 30.0, 18.0]},
        ),
        builder=_build_f50_glasscrown,
    ),
    "f75_riftmason_orrery": RoomSpec(
        room_id="f75_riftmason_orrery",
        display_name="Floor 75 — Riftmason Plumbline Orrery",
        floor=75,
        boss_name="Riftmason",
        width=96.0,
        depth=98.0,
        height=34.0,
        contains_false_summit_reveal=False,
        palette={"main": "#606578", "trim": "#9FA3B8", "accent": "#A45BFF"},
        centerpiece_note="Broken plumbline arch framing concentric astrolabe rings & floating keystone monolith",
        collision_proxies=_wall_proxies(96.0, 98.0, 34.0) + (
            ("Proxy_NorthApse", (0.0, 42.6, 15.0), (34.0, 6.8, 30.0)),
            ("Proxy_PierSW", (-36.0, -30.0, 15.0), (7.2, 7.2, 30.0)),
            ("Proxy_PierSE", (36.0, -30.0, 15.0), (7.2, 7.2, 30.0)),
            ("Proxy_PierNW", (-36.0, 30.0, 15.0), (7.2, 7.2, 30.0)),
            ("Proxy_PierNE", (36.0, 30.0, 15.0), (7.2, 7.2, 30.0)),
        ),
        lights=(
            {"name": "Key_RiftOculus", "type": "SPOT", "shadowed": True, "color": "#B68AFF", "energy": 6400.0, "positionBlender": [0.0, 20.0, 31.0]},
            {"name": "Fill_SW", "type": "POINT", "shadowed": False, "color": "#9BA5C9", "energy": 950.0, "positionBlender": [-32.0, -24.0, 16.0]},
            {"name": "Fill_SE", "type": "POINT", "shadowed": False, "color": "#9BA5C9", "energy": 950.0, "positionBlender": [32.0, -24.0, 16.0]},
            {"name": "Rim_NW", "type": "POINT", "shadowed": False, "color": "#A46CFF", "energy": 1050.0, "positionBlender": [-28.0, 32.0, 19.0]},
            {"name": "Rim_NE", "type": "POINT", "shadowed": False, "color": "#A46CFF", "energy": 1050.0, "positionBlender": [28.0, 32.0, 19.0]},
        ),
        builder=_build_f75_riftmason,
    ),
    "f100_uncrowned_colonnade": RoomSpec(
        room_id="f100_uncrowned_colonnade",
        display_name="Floor 100 — The Uncrowned Shattered-Crown Colonnade",
        floor=100,
        boss_name="The Uncrowned",
        width=92.0,
        depth=100.0,
        height=36.0,
        contains_false_summit_reveal=False,
        palette={"main": "#828794", "trim": "#BAC0CC", "accent": "#9EC0F0"},
        centerpiece_note="Empty fractured marble dais-arch beneath a giant split broken crown (NO reveal text)",
        collision_proxies=_wall_proxies(92.0, 100.0, 36.0) + (
            ("Proxy_NorthDais", (0.0, 43.2, 14.0), (28.0, 9.8, 28.0)),
            ("Proxy_ColW1", (-37.0, -36.0, 15.0), (4.6, 4.6, 30.0)),
            ("Proxy_ColE1", (37.0, -36.0, 15.0), (4.6, 4.6, 30.0)),
            ("Proxy_ColW2", (-37.0, -18.0, 15.0), (4.6, 4.6, 30.0)),
            ("Proxy_ColE2", (37.0, -18.0, 15.0), (4.6, 4.6, 30.0)),
            ("Proxy_ColW3", (-37.0, 0.0, 15.0), (4.6, 4.6, 30.0)),
            ("Proxy_ColE3", (37.0, 0.0, 15.0), (4.6, 4.6, 30.0)),
            ("Proxy_ColW4", (-37.0, 18.0, 15.0), (4.6, 4.6, 30.0)),
            ("Proxy_ColE4", (37.0, 18.0, 15.0), (4.6, 4.6, 30.0)),
            ("Proxy_ColW5", (-37.0, 36.0, 15.0), (4.6, 4.6, 30.0)),
            ("Proxy_ColE5", (37.0, 36.0, 15.0), (4.6, 4.6, 30.0)),
        ),
        lights=(
            {"name": "Key_SkyOculus", "type": "SPOT", "shadowed": True, "color": "#C2D8F8", "energy": 6800.0, "positionBlender": [0.0, 0.0, 34.0]},
            {"name": "Fill_SW", "type": "POINT", "shadowed": False, "color": "#B5C2D6", "energy": 950.0, "positionBlender": [-30.0, -26.0, 16.0]},
            {"name": "Fill_SE", "type": "POINT", "shadowed": False, "color": "#B5C2D6", "energy": 950.0, "positionBlender": [30.0, -26.0, 16.0]},
            {"name": "Rim_NW", "type": "POINT", "shadowed": False, "color": "#9EC0F0", "energy": 1000.0, "positionBlender": [-26.0, 34.0, 20.0]},
            {"name": "Rim_NE", "type": "POINT", "shadowed": False, "color": "#9EC0F0", "energy": 1000.0, "positionBlender": [26.0, 34.0, 20.0]},
        ),
        builder=_build_f100_uncrowned,
    ),
}


# --------------------------- Pure-Python seamless non-pillowing PBR textures ---------------------------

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
    c00, c10 = _hash2(x0, y0, seed), _hash2(x1, y0, seed)
    c01, c11 = _hash2(x0, y1, seed), _hash2(x1, y1, seed)
    return (c00 * (1.0 - sx) + c10 * sx) * (1.0 - sy) + (c01 * (1.0 - sx) + c11 * sx) * sy


def _fbm(u: float, v: float, base_freq: int, octaves: int, seed: int) -> float:
    total = norm = 0.0
    amp, freq = 0.5, base_freq
    for i in range(octaves):
        total += _tile_noise(u, v, freq, seed + i * 31) * amp
        norm += amp
        amp *= 0.5
        freq *= 2
    return total / max(norm, 1e-6)


def _clamp_u8(val: float) -> int:
    return max(0, min(255, int(round(val))))


def _encode_png_rgb(width: int, height: int, rows: Sequence[bytes]) -> bytes:
    def chunk(ctype: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + ctype + data + struct.pack(">I", zlib.crc32(ctype + data) & 0xFFFFFFFF)

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    idat = zlib.compress(b"".join(b"\x00" + r for r in rows), level=6)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")


def generate_texture_pngs(room_id: str, size: int = 256, seed: int = 2026) -> dict[str, bytes]:
    spec = ROOM_SPECS[room_id]
    c_main = hex_to_rgb(spec.palette["main"])
    c_trim = hex_to_rgb(spec.palette["trim"])
    c_floor = hex_to_rgb(spec.palette.get("floor", spec.palette["main"]))
    seed_off = seed + sum(ord(ch) for ch in room_id) * 47

    rows_ma: list[bytes] = []
    rows_mr: list[bytes] = []
    rows_ta: list[bytes] = []
    rows_tr: list[bytes] = []
    rows_fa: list[bytes] = []
    rows_fr: list[bytes] = []
    for y in range(size):
        v = (y + 0.5) / size
        ma, mr, ta, tr, fa, fr = bytearray(), bytearray(), bytearray(), bytearray(), bytearray(), bytearray()
        # Running-bond 8x4 cut-ashlar wall blocks (Floors 2-5 approved style — ZERO cloudy pillows!)
        gy_w = v * 8.0
        ri_w = int(math.floor(gy_w)) % 8
        fy_w = gy_w - math.floor(gy_w)
        # Monumental 4x4 cut court-slab floor blocks
        gy_f = v * 4.0
        ri_f = int(math.floor(gy_f)) % 4
        fy_f = gy_f - math.floor(gy_f)
        for x in range(size):
            u = (x + 0.5) / size
            n1 = _fbm(u, v, 4, 3, seed_off)
            n2 = _fbm(u, v, 16, 2, seed_off + 73)
            n_st = _fbm(u, v * 0.25, 8, 2, seed_off + 91)

            # Wall: 8x4 running-bond ashlar blocks w/ dark mortar joints, bevels & soot streaks
            gx_w = u * 4.0 + (0.5 if (ri_w % 2 == 1) else 0.0)
            ci_w = int(math.floor(gx_w)) % 4
            fx_w = gx_w - math.floor(gx_w)
            edge_w = min(fx_w, 1.0 - fx_w, fy_w, 1.0 - fy_w)
            if edge_w < 0.064:
                ma.extend((_clamp_u8(20 + n2 * 6), _clamp_u8(18 + n2 * 6), _clamp_u8(22 + n2 * 7)))
                mr.extend((246, 246, 246))
            else:
                bvar = (_hash2(ci_w, ri_w, seed_off + 55) - 0.5) * 26.0
                soot = max(0.0, n_st - 0.48) * 1.2
                bev = 10.0 if (fx_w < 0.12 or fy_w < 0.12) else 0.0
                ma.extend((
                    _clamp_u8(c_main[0] + bvar + bev + (n1 - 0.5) * 18.0 - soot * 18.0),
                    _clamp_u8(c_main[1] + bvar + bev + (n1 - 0.5) * 16.0 - soot * 18.0),
                    _clamp_u8(c_main[2] + bvar + bev + (n1 - 0.5) * 18.0 - soot * 16.0),
                ))
                rg0 = _clamp_u8(206 + soot * 30.0 + (n2 - 0.5) * 20.0)
                mr.extend((rg0, rg0, rg0))

            # Trim: brushed hammered copper-bronze / forged iron
            brush = 0.08 * math.sin(2.0 * math.pi * u * 4.0)
            tshade = 0.90 + (n2 - 0.5) * 0.58 + brush
            ta.extend((_clamp_u8(c_trim[0] * tshade + 4.0), _clamp_u8(c_trim[1] * tshade + 4.0), _clamp_u8(c_trim[2] * tshade + 4.0)))
            rg1 = _clamp_u8(116 + 70 * (0.5 - n2))
            tr.extend((rg1, rg1, rg1))

            # Floor: 4x4 monumental cut court slabs w/ mortar, subtle cracks & matte roughness
            gx_f = u * 4.0 + (0.5 if (ri_f % 2 == 1) else 0.0)
            ci_f = int(math.floor(gx_f)) % 4
            fx_f = gx_f - math.floor(gx_f)
            edge_f = min(fx_f, 1.0 - fx_f, fy_f, 1.0 - fy_f)
            crack = (_hash2(ci_f, ri_f, seed_off + 137) > 0.56) and (abs((fx_f - fy_f) + 0.14 * (n2 - 0.5)) < 0.020)
            if edge_f < 0.060 + 0.014 * (n2 - 0.5) or crack:
                fa.extend((_clamp_u8(22 + n2 * 7), _clamp_u8(20 + n2 * 7), _clamp_u8(24 + n2 * 7)))
                fr.extend((248, 248, 248))
            else:
                svar = (_hash2(ci_f, ri_f, seed_off + 99) - 0.5) * 28.0
                sbev = 12.0 if (fx_f < 0.13 or fy_f < 0.13) else 0.0
                fa.extend((
                    _clamp_u8(c_floor[0] + svar + sbev + (n1 - 0.5) * 20.0),
                    _clamp_u8(c_floor[1] + svar + sbev + (n1 - 0.5) * 19.0),
                    _clamp_u8(c_floor[2] + svar + sbev + (n1 - 0.5) * 21.0),
                ))
                rgf = _clamp_u8(204 + (n2 - 0.5) * 28.0 + (1.0 - edge_f) * 14.0)
                fr.extend((rgf, rgf, rgf))
        rows_ma.append(bytes(ma))
        rows_mr.append(bytes(mr))
        rows_ta.append(bytes(ta))
        rows_tr.append(bytes(tr))
        rows_fa.append(bytes(fa))
        rows_fr.append(bytes(fr))
    out_pngs = {
        f"{room_id}_main_albedo.png": _encode_png_rgb(size, size, rows_ma),
        f"{room_id}_main_roughness.png": _encode_png_rgb(size, size, rows_mr),
        f"{room_id}_trim_albedo.png": _encode_png_rgb(size, size, rows_ta),
        f"{room_id}_trim_roughness.png": _encode_png_rgb(size, size, rows_tr),
    }
    if "floor" in spec.palette:
        out_pngs[f"{room_id}_floor_albedo.png"] = _encode_png_rgb(size, size, rows_fa)
        out_pngs[f"{room_id}_floor_roughness.png"] = _encode_png_rgb(size, size, rows_fr)
    return out_pngs


def layout_summary(room_id: str) -> dict[str, Any]:
    spec = ROOM_SPECS[room_id]
    room_meshes, roof_meshes = spec.builder()
    room_tris = sum(len(mb.tris) for mb in room_meshes.values())
    roof_tris = sum(len(mb.tris) for mb in roof_meshes.values())
    entry_b = [0.0, -spec.depth * 0.5 + 8.0, 0.0]
    gate_b = [0.0, spec.depth * 0.5 - 16.0, 0.0]
    focal_b = [0.0, 8.0, 0.0]
    return {
        "assetId": spec.room_id,
        "displayName": spec.display_name,
        "floor": spec.floor,
        "bossName": spec.boss_name,
        "status": "SCULPTED_BOSS_ROOM_UNTESTED_IN_BLENDER",
        "containsFalseSummitReveal": spec.contains_false_summit_reveal,
        "widthStuds": spec.width,
        "depthStuds": spec.depth,
        "heightStuds": spec.height,
        "minOpenCombatCircleRadius": 32.0,
        "minOpenCombatCircleDiameter": 64.0,
        "minWalkablePathWidth": 10.0,
        "floorWarningMarks": False,
        "centerpiece": spec.centerpiece_note,
        "palette": spec.palette,
        "roomTriangles": room_tris,
        "roofTriangles": roof_tris,
        "builtTriangles": room_tris + roof_tris,
        "triangleBudget": 16000,
        "markers": {
            "entryPointBlender": entry_b,
            "entryPointRoblox": blender_to_roblox_vec(entry_b),
            "bossFocalCenterBlender": focal_b,
            "bossFocalCenterRoblox": blender_to_roblox_vec(focal_b),
            "northGateBlender": gate_b,
            "northGateRoblox": blender_to_roblox_vec(gate_b),
        },
        "collisionProxies": [
            {
                "name": name,
                "centerBlender": list(center),
                "sizeBlender": list(size),
                "centerRoblox": blender_to_roblox_vec(center),
                "sizeRoblox": [round(size[0], 4), round(size[2], 4), round(size[1], 4)],
            }
            for name, center, size in spec.collision_proxies
        ],
        "lights": list(spec.lights),
        "roomMeshNames": sorted(room_meshes.keys()),
        "roofMeshNames": sorted(roof_meshes.keys()),
    }


# --------------------------- Blender 5.3.1 emission ---------------------------

def _hex_rgba(h: str) -> tuple[float, float, float, float]:
    h = h.lstrip("#")
    s = [int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]
    lin = lambda c: c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (lin(s[0]), lin(s[1]), lin(s[2]), 1.0)


def _clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _make_textured_mat(name: str, albedo_path: Path, rough_path: Path, metallic: float = 0.08) -> Any:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if not bsdf:
        return mat
    bsdf.inputs["Metallic"].default_value = metallic
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (1.0, 1.0, 1.0)
    nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])
    ia = bpy.data.images.load(str(albedo_path), check_existing=True)
    ia.colorspace_settings.name = "sRGB"
    ia.pack()
    ta = nt.nodes.new("ShaderNodeTexImage")
    ta.image = ia
    nt.links.new(mp.outputs["Vector"], ta.inputs["Vector"])
    nt.links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])
    ir = bpy.data.images.load(str(rough_path), check_existing=True)
    ir.colorspace_settings.name = "Non-Color"
    ir.pack()
    tr = nt.nodes.new("ShaderNodeTexImage")
    tr.image = ir
    nt.links.new(mp.outputs["Vector"], tr.inputs["Vector"])
    nt.links.new(tr.outputs["Color"], bsdf.inputs["Roughness"])
    return mat


def _make_accent_mat(name: str, hex_code: str, emission_strength: float = 2.6) -> Any:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = _hex_rgba(hex_code)
        bsdf.inputs["Roughness"].default_value = 0.32
        bsdf.inputs["Emission Color"].default_value = _hex_rgba(hex_code)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def _emit_blender_obj(name: str, mb: MeshBuilder, mats: Sequence[Any], col: Any) -> Any:
    bm = bmesh.new()
    bverts = [bm.verts.new(v) for v in mb.verts]
    bm.verts.ensure_lookup_table()
    for (a, b, c), mi in zip(mb.tris, mb.mat_ids):
        try:
            f = bm.faces.new((bverts[a], bverts[b], bverts[c]))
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
            if az >= ax and az >= ay:
                loop[uv].uv = (co.x * 0.08, co.y * 0.08)
            elif ax >= ay:
                loop[uv].uv = (co.y * 0.08, co.z * 0.12)
            else:
                loop[uv].uv = (co.x * 0.08, co.z * 0.12)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for m in mats:
        mesh.materials.append(m)
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)
    return obj


def _safe_gltf(path: Path, objs: Sequence[Any]) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    kw: dict[str, Any] = {
        "filepath": str(path),
        "export_format": "GLB",
        "use_selection": True,
        "export_yup": True,
        "export_apply": True,
    }
    if "export_materials" in bpy.ops.export_scene.gltf.get_rna_type().properties:
        kw["export_materials"] = "EXPORT"
    bpy.ops.export_scene.gltf(**kw)


def _generate_one(room_id: str, out_dir: Path, seed: int) -> dict[str, Any]:
    if not IN_BLENDER:
        raise RuntimeError("Blender (bpy) is required for mesh generation; use --print-layout-json offline.")
    _clear_scene()
    spec = ROOM_SPECS[room_id]
    rd = out_dir / room_id
    tex_dir = rd / "textures"
    exp_dir = rd / "exports"
    tex_dir.mkdir(parents=True, exist_ok=True)
    exp_dir.mkdir(parents=True, exist_ok=True)

    pngs = generate_texture_pngs(room_id, size=256, seed=seed)
    for fn, data in pngs.items():
        (tex_dir / fn).write_bytes(data)

    mats_list = [
        _make_textured_mat(f"{room_id}_main", tex_dir / f"{room_id}_main_albedo.png", tex_dir / f"{room_id}_main_roughness.png", metallic=0.06),
        _make_textured_mat(f"{room_id}_trim", tex_dir / f"{room_id}_trim_albedo.png", tex_dir / f"{room_id}_trim_roughness.png", metallic=0.38),
        _make_accent_mat(f"{room_id}_accent", spec.palette["accent"], emission_strength=2.6),
    ]
    if "floor" in spec.palette:
        mats_list.append(_make_textured_mat(f"{room_id}_floor", tex_dir / f"{room_id}_floor_albedo.png", tex_dir / f"{room_id}_floor_roughness.png", metallic=0.04))
    mats = tuple(mats_list)

    col_room = bpy.data.collections.new("Room")
    col_roof = bpy.data.collections.new("RoofVisual")
    bpy.context.scene.collection.children.link(col_room)
    bpy.context.scene.collection.children.link(col_roof)

    room_meshes, roof_meshes = spec.builder()
    room_objs = [_emit_blender_obj(name, mb, mats, col_room) for name, mb in room_meshes.items()]
    roof_objs = [_emit_blender_obj(name, mb, mats, col_roof) for name, mb in roof_meshes.items()]

    # Save lights data into .blend scene (GLB exports mesh-only)
    for ls in spec.lights:
        ld = bpy.data.lights.new(ls["name"], type=ls["type"])
        ld.color = _hex_rgba(ls["color"])[:3]
        ld.energy = ls["energy"]
        ld.use_shadow = bool(ls["shadowed"])
        lo = bpy.data.objects.new(ls["name"], ld)
        lo.location = tuple(ls["positionBlender"])
        bpy.context.scene.collection.objects.link(lo)

    blend_path = exp_dir / f"{room_id}.blend"
    room_glb = exp_dir / f"{room_id}.glb"
    roof_glb = exp_dir / f"{room_id}_roof.glb"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))
    _safe_gltf(room_glb, room_objs)
    _safe_gltf(roof_glb, roof_objs)

    manifest = layout_summary(room_id)
    manifest["status"] = "GENERATED_IN_BLENDER"
    manifest["files"] = {
        "blend": str(blend_path),
        "roomGlb": str(room_glb),
        "roofGlb": str(roof_glb),
        "textures": sorted(pngs.keys()),
    }
    (rd / "PROPOSED_IMPORT_MANIFEST.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return manifest


def parse_args(argv: list[str]) -> argparse.Namespace:
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    parser = argparse.ArgumentParser(description="ART-08H whole boss rooms generator (F25/50/75/100)")
    parser.add_argument("--room", choices=("all",) + DEFAULT_ROOMS, default="all")
    parser.add_argument("--out-dir", default="/tmp/ascend-test/art08h_boss_rooms")
    parser.add_argument("--seed", type=int, default=2026)
    parser.add_argument("--print-layout-json", action="store_true")
    return parser.parse_args(argv)


def main() -> None:
    args = parse_args(sys.argv[1:])
    targets = list(DEFAULT_ROOMS) if args.room == "all" else [args.room]
    if args.print_layout_json:
        print(json.dumps({rid: layout_summary(rid) for rid in targets}, indent=2))
        return
    out_dir = Path(args.out_dir)
    results = [_generate_one(rid, out_dir, args.seed) for rid in targets]
    print(json.dumps({"generated": [r["assetId"] for r in results], "count": len(results)}, indent=2))


if __name__ == "__main__":
    main()
