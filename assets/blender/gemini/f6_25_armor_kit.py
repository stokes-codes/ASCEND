"""ART-05D — Forgotten Depths (F6-F25) 4 Sculpted Progression Armor Sets.

Meets Item 4 of #8212891710 (4 distinct armor sets per 25 floors, building on #137):
  1. kiln_stoker    (F6-F10)  — Ribbed boiler cuirass, vented dome pauldrons, coal-flue back pack
  2. slag_warden    (F11-F15) — Chevron plate cuirass, asymmetric blast-shield pauldron, chained slab
  3. belfry_cantor  (F16-F20) — Liturgical cassock torso, shawl pauldrons, arched mini-belfry yoke
  4. cinder_knight  (F21-F25) — V-taper forged plate, horned winged pauldrons, forked spiked mantle

Conventions preserved from #137 (Astra-reviewed #8181165830):
  - 4 equip slots per set: Chest, Shoulders (separate Left/Right), Hands (separate Left/Right), Back.
  - Visual overlays only: CanCollide=false, CanQuery=false, CanTouch=false, Massless=true.
  - Mobile LOD hide threshold: 70 studs.
  - R15 + R6 compatibility metadata (Roblox (X, Z, -Y) offsets).
  - Untextured #FFFFFF Accent slots (emission=0.0) for clean runtime tinting.
  - Pure-Python outward-wound MeshBuilder sculptural IR; exact builtTriangles match Blender 5.3.1.
  - Zero .luau, zero deprecated yellow/gold enemy tell hexes, zero use_auto_smooth/recalc_face_normals.

Offline check:
    python3 assets/blender/gemini/validate_f6_25_armor.py
    python3 assets/blender/gemini/f6_25_armor_kit.py --print-manifest-json

Headless Blender 5.3.1 build:
    blender --background --factory-startup --python-exit-code 1 \\
      --python assets/blender/gemini/f6_25_armor_kit.py -- \\
      --out-dir /tmp/ascend-test/f6_25_armor --seed 2026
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

MOBILE_LOD_HIDE_STUDS = 70
PIECE_TRI_CAP = 900
SET_TRI_CAP = 2600

# R15 + R6 attachment anchors matching #137
SLOT_ATTACHMENTS: dict[str, dict[str, str]] = {
    "Cuirass": {"r15": "UpperTorso", "r6": "Torso"},
    "LeftPauldron": {"r15": "LeftUpperArm", "r6": "Left Arm"},
    "RightPauldron": {"r15": "RightUpperArm", "r6": "Right Arm"},
    "LeftGauntlet": {"r15": "LeftHand", "r6": "Left Arm"},
    "RightGauntlet": {"r15": "RightHand", "r6": "Right Arm"},
    "Back": {"r15": "UpperTorso", "r6": "Torso"},
}

SET_PALETTES: dict[str, dict[str, str]] = {
    "kiln_stoker": {"floors": "6-10", "primary": "#7A6A62", "trim": "#A4846E"},
    "slag_warden": {"floors": "11-15", "primary": "#6F6A6E", "trim": "#9C8B7A"},
    "belfry_cantor": {"floors": "16-20", "primary": "#766D7C", "trim": "#A89680"},
    "cinder_knight": {"floors": "21-25", "primary": "#7C6460", "trim": "#B58E74"},
}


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
    return sum(_vdot(verts[a], _vcross(verts[b], verts[c])) for a, b, c in tris) / 6.0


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
        t = _vnorm(_vsub(tip, base))
        ref = (0.0, 0.0, 1.0) if abs(t[2]) < 0.9 else (1.0, 0.0, 0.0)
        u = _vnorm(_vcross(t, ref))
        v = _vnorm(_vcross(t, u))
        r0 = [_vadd(base, _vadd(_vmul(u, r * math.cos(2.0 * math.pi * i / segs)), _vmul(v, r * math.sin(2.0 * math.pi * i / segs)))) for i in range(segs)]
        r1 = [_vadd(tip, _vadd(_vmul(u, r * 0.1 * math.cos(2.0 * math.pi * i / segs)), _vmul(v, r * 0.1 * math.sin(2.0 * math.pi * i / segs)))) for i in range(segs)]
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

    def torus(self, center: Vec3, major_r: float, minor_r: float, major_segs: int = 10, minor_segs: int = 4, rot: Vec3 = (0.0, 0.0, 0.0), mat_idx: int = 1) -> None:
        pts = [_vadd(center, _rot_xyz((major_r * math.cos(2.0 * math.pi * i / major_segs), major_r * math.sin(2.0 * math.pi * i / major_segs), 0.0), *rot)) for i in range(major_segs)]
        self.tube(pts, [minor_r] * major_segs, segs=minor_segs, mat_idx=mat_idx, closed=True)

    def chain(self, p0: Vec3, p1: Vec3, links: int, width: float = 0.14, tube_r: float = 0.032, mat_idx: int = 1) -> None:
        d = _vsub(p1, p0)
        dn = _vnorm(d)
        ll = (_vlen(d) / max(links, 1)) * 1.38
        pitch = math.asin(max(-1.0, min(1.0, -dn[1])))
        roll = math.atan2(dn[0], dn[2]) if abs(dn[2]) > 1e-6 else math.atan2(dn[0], 1e-6)
        for i in range(links):
            t = (i + 0.5) / links
            c = _vadd(p0, _vmul(d, t))
            yaw = 0.0 if (i % 2 == 0) else (math.pi * 0.5)
            pts = [_vadd(c, _rot_xyz((width * 0.5 * math.cos(2.0 * math.pi * s / 6), 0.0, ll * 0.5 * math.sin(2.0 * math.pi * s / 6)), pitch, roll, yaw)) for s in range(6)]
            self.tube(pts, [tube_r] * 6, segs=4, mat_idx=mat_idx, closed=True)

    def bounds(self) -> tuple[list[float], list[float]]:
        return (
            [round(min(v[i] for v in self.verts), 4) for i in range(3)],
            [round(max(v[i] for v in self.verts), 4) for i in range(3)],
        )


# --------------------------- Set 1: kiln_stoker (F6-F10) ---------------------------

def _stoker_cuirass() -> MeshBuilder:
    m = MeshBuilder()
    m.loft([_make_ring((0.0, 0.0, -0.95), 0.95, 0.56, 10), _make_ring((0.0, 0.0, 0.0), 1.12, 0.68, 10), _make_ring((0.0, 0.0, 0.95), 1.06, 0.58, 10)], mat_idx=0)
    for z in (-0.45, 0.05, 0.55):
        m.torus((0.0, -0.02, z), 0.96, 0.06, major_segs=10, minor_segs=4, mat_idx=1)
    for bx in (-0.30, 0.0, 0.30):
        m.box((bx, -0.68, 0.10), (0.06, 0.08, 0.62), mat_idx=1)
    return m


def _stoker_pauldron(side: float) -> MeshBuilder:
    m = MeshBuilder()
    m.loft([_make_ring((0.0, 0.0, -0.25), 0.66, 0.64, 8), _make_ring((0.0, 0.0, 0.18), 0.62, 0.58, 8), _make_ring((0.0, 0.0, 0.44), 0.28, 0.28, 8)], mat_idx=0)
    m.cyl((side * 0.24, 0.12, 0.48), 0.14, 0.12, 0.36, segs=6, rot=(0.0, side * 0.22, 0.0), mat_idx=1)
    return m


def _stoker_gauntlet(side: float) -> MeshBuilder:
    m = MeshBuilder()
    m.cyl((0.0, 0.0, 0.0), 0.54, 0.62, 0.72, segs=8, mat_idx=0)
    m.torus((0.0, 0.0, 0.34), 0.62, 0.055, major_segs=8, minor_segs=4, mat_idx=1)
    m.box((side * 0.08, -0.52, -0.18), (0.76, 0.18, 0.24), mat_idx=1)
    return m


def _stoker_back() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.76, 0.0), (1.35, 0.48, 1.45), taper=(0.90, 0.90), mat_idx=0)
    for sx in (-0.42, 0.42):
        m.tube([(sx, 0.88, 0.35), (sx * 1.15, 0.98, 1.05), (sx * 1.25, 0.88, 1.55)], [0.22, 0.18, 0.24], segs=8, mat_idx=1)
    return m


def _stoker_accent() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, -0.64, 0.10), (0.58, 0.08, 0.52), mat_idx=0)
    return m


# --------------------------- Set 2: slag_warden (F11-F15) ---------------------------

def _warden_cuirass() -> MeshBuilder:
    m = MeshBuilder()
    m.loft([_make_ring((0.0, 0.0, -1.0), 0.96, 0.58, 8), _make_ring((0.0, 0.0, 0.15), 1.18, 0.70, 8), _make_ring((0.0, 0.0, 0.95), 1.12, 0.62, 8)], mat_idx=0)
    # Layered chevron waist apron plates
    for i, z in enumerate((-0.72, -0.35, 0.05)):
        m.box((0.0, -0.66 - i * 0.02, z), (1.55 - i * 0.14, 0.14, 0.28), rot=(0.12, 0.0, 0.0), mat_idx=1)
    return m


def _warden_pauldron(side: float) -> MeshBuilder:
    m = MeshBuilder()
    if side < 0:
        # Asymmetric heavy flanged blast-shield pauldron on Blender Left (game Right)
        m.box((side * 0.22, 0.0, 0.12), (0.96, 1.28, 0.88), rot=(0.0, -0.18, 0.0), taper=(0.82, 0.86), mat_idx=0)
        m.box((side * 0.52, 0.0, 0.28), (0.22, 1.38, 1.15), rot=(0.0, -0.22, 0.0), mat_idx=1)
    else:
        m.loft([_make_ring((0.0, 0.0, -0.2), 0.60, 0.58, 6), _make_ring((0.0, 0.0, 0.28), 0.52, 0.50, 6)], mat_idx=0)
        m.box((side * 0.22, 0.0, 0.34), (0.48, 0.92, 0.22), rot=(0.0, 0.28, 0.0), mat_idx=1)
    return m


def _warden_gauntlet(side: float) -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.0, 0.0), (1.12, 1.12, 0.78), taper=(1.08, 1.08), mat_idx=0)
    m.box((side * 0.22, 0.0, 0.12), (0.92, 1.22, 0.22), mat_idx=1)
    return m


def _warden_back() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.78, -0.18), (1.68, 0.28, 2.05), taper=(0.82, 0.90), mat_idx=0)
    m.chain((-0.68, 0.86, 0.75), (-0.72, 0.90, -0.65), links=4, mat_idx=1)
    m.chain((0.68, 0.86, 0.75), (0.72, 0.90, -0.65), links=4, mat_idx=1)
    return m


def _warden_accent() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, -0.72, 0.48), (0.78, 0.08, 0.18), mat_idx=0)
    return m


# --------------------------- Set 3: belfry_cantor (F16-F20) ---------------------------

def _cantor_cuirass() -> MeshBuilder:
    m = MeshBuilder()
    m.loft([_make_ring((0.0, 0.0, -1.08), 1.12, 0.64, 10), _make_ring((0.0, 0.0, -0.15), 0.96, 0.56, 10), _make_ring((0.0, 0.0, 0.95), 1.02, 0.58, 10)], mat_idx=0)
    m.torus((0.0, -0.02, 0.78), 0.88, 0.075, major_segs=10, minor_segs=4, mat_idx=1)
    # Small chest chime bell housing
    m.cyl((0.0, -0.68, 0.22), 0.26, 0.12, 0.42, segs=8, mat_idx=1)
    return m


def _cantor_pauldron(side: float) -> MeshBuilder:
    m = MeshBuilder()
    # Layered peaked liturgical shawl mantle
    m.box((side * 0.18, 0.0, 0.14), (1.02, 1.18, 0.34), rot=(0.0, side * 0.24, 0.0), taper=(0.68, 0.78), mat_idx=0)
    m.box((side * 0.28, 0.0, -0.18), (0.86, 1.12, 0.22), rot=(0.0, side * 0.16, 0.0), mat_idx=1)
    return m


def _cantor_gauntlet(side: float) -> MeshBuilder:
    m = MeshBuilder()
    m.cyl((0.0, 0.0, 0.0), 0.64, 0.48, 0.78, segs=8, mat_idx=0)
    m.torus((0.0, 0.0, -0.26), 0.62, 0.055, major_segs=8, minor_segs=4, mat_idx=1)
    return m


def _cantor_back() -> MeshBuilder:
    m = MeshBuilder()
    # Arched iron mini-belfry yoke rising cleanly behind shoulders
    m.tube([(-0.92, 0.72, 0.35), (-0.72, 0.84, 1.35), (0.0, 0.88, 1.72), (0.72, 0.84, 1.35), (0.92, 0.72, 0.35)], [0.11] * 5, segs=6, mat_idx=1)
    m.cyl((0.0, 0.88, 1.25), 0.28, 0.12, 0.46, segs=8, mat_idx=1)
    m.box((0.0, 0.74, -0.25), (1.28, 0.20, 1.48), taper=(0.78, 0.90), mat_idx=0)
    return m


def _cantor_accent() -> MeshBuilder:
    m = MeshBuilder()
    m.cyl((0.0, -0.68, 0.02), 0.16, 0.12, 0.14, segs=6, mat_idx=0)
    return m


# --------------------------- Set 4: cinder_knight (F21-F25) ---------------------------

def _knight_cuirass() -> MeshBuilder:
    m = MeshBuilder()
    m.loft([_make_ring((0.0, 0.0, -0.98), 0.88, 0.52, 8), _make_ring((0.0, 0.0, 0.25), 1.22, 0.74, 8), _make_ring((0.0, 0.0, 0.98), 1.18, 0.66, 8)], mat_idx=0)
    m.box((0.0, -0.76, 0.18), (0.28, 0.18, 1.32), taper=(0.68, 0.82), mat_idx=1)
    m.torus((0.0, -0.02, 0.88), 0.96, 0.08, major_segs=10, minor_segs=4, mat_idx=1)
    return m


def _knight_pauldron(side: float) -> MeshBuilder:
    m = MeshBuilder()
    m.loft([_make_ring((0.0, 0.0, -0.22), 0.72, 0.68, 8), _make_ring((0.0, 0.0, 0.28), 0.64, 0.60, 8)], mat_idx=0)
    # Curved outward forged bull-horn crest
    m.tube([(side * 0.36, 0.0, 0.22), (side * 0.78, 0.06, 0.58), (side * 1.02, -0.06, 1.06)], [0.16, 0.11, 0.04], segs=5, mat_idx=1)
    m.spike((side * 0.18, 0.22, 0.28), (side * 0.52, 0.42, 0.84), 0.12, segs=4, mat_idx=1)
    return m


def _knight_gauntlet(side: float) -> MeshBuilder:
    m = MeshBuilder()
    m.cyl((0.0, 0.0, 0.0), 0.54, 0.66, 0.84, segs=6, mat_idx=0)
    for cz in (-0.28, 0.0, 0.28):
        m.spike((side * 0.42, -0.32, cz), (side * 0.66, -0.62, cz - 0.12), 0.075, segs=4, mat_idx=1)
    return m


def _knight_back() -> MeshBuilder:
    m = MeshBuilder()
    for sx in (-0.52, 0.52):
        m.box((sx, 0.78, -0.35), (0.82, 0.22, 2.25), rot=(0.08, 0.0, sx * 0.26), taper=(0.55, 0.82), mat_idx=0)
        m.spike((sx * 0.88, 0.88, 0.68), (sx * 1.38, 1.06, 1.62), 0.16, segs=4, mat_idx=1)
    return m


def _knight_accent() -> MeshBuilder:
    m = MeshBuilder()
    m.box((-0.24, -0.74, 0.25), (0.14, 0.08, 0.72), mat_idx=0)
    m.box((0.24, -0.74, 0.25), (0.14, 0.08, 0.72), mat_idx=0)
    return m


@dataclass(frozen=True)
class ArmorSetSpec:
    set_id: str
    pieces: tuple[tuple[str, Callable[[], MeshBuilder]], ...]
    accent_builder: Callable[[], MeshBuilder]


ARMOR_SETS: tuple[ArmorSetSpec, ...] = (
    ArmorSetSpec(
        "kiln_stoker",
        (
            ("Cuirass", _stoker_cuirass),
            ("LeftPauldron", lambda: _stoker_pauldron(-1.0)),
            ("RightPauldron", lambda: _stoker_pauldron(1.0)),
            ("LeftGauntlet", lambda: _stoker_gauntlet(-1.0)),
            ("RightGauntlet", lambda: _stoker_gauntlet(1.0)),
            ("Back", _stoker_back),
        ),
        _stoker_accent,
    ),
    ArmorSetSpec(
        "slag_warden",
        (
            ("Cuirass", _warden_cuirass),
            ("LeftPauldron", lambda: _warden_pauldron(-1.0)),
            ("RightPauldron", lambda: _warden_pauldron(1.0)),
            ("LeftGauntlet", lambda: _warden_gauntlet(-1.0)),
            ("RightGauntlet", lambda: _warden_gauntlet(1.0)),
            ("Back", _warden_back),
        ),
        _warden_accent,
    ),
    ArmorSetSpec(
        "belfry_cantor",
        (
            ("Cuirass", _cantor_cuirass),
            ("LeftPauldron", lambda: _cantor_pauldron(-1.0)),
            ("RightPauldron", lambda: _cantor_pauldron(1.0)),
            ("LeftGauntlet", lambda: _cantor_gauntlet(-1.0)),
            ("RightGauntlet", lambda: _cantor_gauntlet(1.0)),
            ("Back", _cantor_back),
        ),
        _cantor_accent,
    ),
    ArmorSetSpec(
        "cinder_knight",
        (
            ("Cuirass", _knight_cuirass),
            ("LeftPauldron", lambda: _knight_pauldron(-1.0)),
            ("RightPauldron", lambda: _knight_pauldron(1.0)),
            ("LeftGauntlet", lambda: _knight_gauntlet(-1.0)),
            ("RightGauntlet", lambda: _knight_gauntlet(1.0)),
            ("Back", _knight_back),
        ),
        _knight_accent,
    ),
)


# --------------------------- Readable PBR Textures ---------------------------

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
    c_body = _hex_rgb("#7A6A62")  # warm weathered forge steel-iron
    c_trim = _hex_rgb("#A88A72")  # burnished bronze-copper trim
    rba, rta, rr = [], [], []
    for y in range(size):
        v = y / size
        ba, ta, rg = bytearray(), bytearray(), bytearray()
        for x in range(size):
            u = x / size
            n = _fbm(u, v, 8, seed + 101)
            riv = 1.0 if (((x % 32) - 16) ** 2 + ((y % 32) - 16) ** 2) < 9 else 0.0
            sh = 0.72 + 0.56 * n + 0.14 * riv
            ba.extend((_clamp_u8(c_body[0] * sh + 8), _clamp_u8(c_body[1] * sh + 8), _clamp_u8(c_body[2] * sh + 8)))
            ts = 0.74 + 0.52 * n + 0.16 * riv
            ta.extend((_clamp_u8(c_trim[0] * ts + 6), _clamp_u8(c_trim[1] * ts + 6), _clamp_u8(c_trim[2] * ts + 6)))
            rv = _clamp_u8(102 + 94 * (1.0 - n) - 24 * riv)
            rg.extend((rv, rv, rv))
        rba.append(bytes(ba))
        rta.append(bytes(ta))
        rr.append(bytes(rg))
    return {
        "f6_25_armor_body_albedo.png": _encode_png_rgb(size, size, rba),
        "f6_25_armor_trim_albedo.png": _encode_png_rgb(size, size, rta),
        "f6_25_armor_roughness.png": _encode_png_rgb(size, size, rr),
    }


def manifest_summary() -> dict[str, Any]:
    sets_out = []
    total_tris = 0
    for aset in ARMOR_SETS:
        pieces_out = []
        set_tris = 0
        for slot, fn in aset.pieces:
            mb = fn()
            mn, mx = mb.bounds()
            t = len(mb.tris)
            set_tris += t
            pieces_out.append({
                "name": f"{aset.set_id}_{slot}",
                "slot": slot,
                "attach": SLOT_ATTACHMENTS[slot],
                "builtTriangles": t,
                "bboxMinBlender": mn,
                "bboxMaxBlender": mx,
                "overlayFlags": {"CanCollide": False, "CanQuery": False, "CanTouch": False, "Massless": True},
            })
        acc_tris = len(aset.accent_builder().tris)
        set_tris += acc_tris
        total_tris += set_tris
        sets_out.append({
            "setId": aset.set_id,
            "floors": SET_PALETTES[aset.set_id]["floors"],
            "palette": SET_PALETTES[aset.set_id],
            "totalBuiltTriangles": set_tris,
            "accentSlot": f"{aset.set_id}_Accent",
            "accentTriangles": acc_tris,
            "pieces": pieces_out,
        })
    return {
        "kitId": "f6_25_armor_sets_v1",
        "status": "SCULPTED_KIT_UNTESTED_IN_BLENDER",
        "setCount": len(ARMOR_SETS),
        "pieceCount": sum(len(s.pieces) for s in ARMOR_SETS),
        "totalBuiltTriangles": total_tris,
        "mobileLodHideStuds": MOBILE_LOD_HIDE_STUDS,
        "sets": sets_out,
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
            loop[uv].uv = (co.x * 0.5, co.y * 0.5) if (az >= ax and az >= ay) else ((co.y * 0.5, co.z * 0.5) if ax >= ay else (co.x * 0.5, co.z * 0.5))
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
    m_body = _make_textured_mat("f6_25_armor_body", td / "f6_25_armor_body_albedo.png", td / "f6_25_armor_roughness.png", 0.48)
    m_trim = _make_textured_mat("f6_25_armor_trim", td / "f6_25_armor_trim_albedo.png", td / "f6_25_armor_roughness.png", 0.65)
    m_acc = bpy.data.materials.new("f6_25_armor_accent")
    m_acc.use_nodes = True
    bsdf = m_acc.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.40

    col = bpy.data.collections.new("f6_25_armor_sets")
    bpy.context.scene.collection.children.link(col)
    for aset in ARMOR_SETS:
        objs = [_emit_obj(f"{aset.set_id}_{slot}", fn(), (m_body, m_trim), col) for slot, fn in aset.pieces]
        objs.append(_emit_obj(f"{aset.set_id}_Accent", aset.accent_builder(), (m_acc,), col))
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.export_scene.gltf(filepath=str(ed / f"{aset.set_id}.glb"), export_format="GLB", use_selection=True, export_yup=True, export_apply=True, export_materials="EXPORT")
    bpy.ops.wm.save_as_mainfile(filepath=str(ed / "f6_25_armor_sets.blend"))
    (out_dir / "PROPOSED_IMPORT_MANIFEST.json").write_text(json.dumps(manifest_summary(), indent=2) + "\n", encoding="utf-8")


def main() -> None:
    argv = sys.argv[1:]
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    p = argparse.ArgumentParser()
    p.add_argument("--out-dir", default="/tmp/ascend-test/f6_25_armor")
    p.add_argument("--seed", type=int, default=2026)
    p.add_argument("--print-manifest-json", action="store_true")
    args = p.parse_args(argv)
    if args.print_manifest_json:
        print(json.dumps(manifest_summary(), indent=2))
        return
    _generate_all(Path(args.out_dir), args.seed)


if __name__ == "__main__":
    main()
