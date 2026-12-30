"""ART-16B — 20 Sculpted One-Handed Weapons (F6-F100, 5 New per Realm + #160 = 24 Total).

Meets Item 5 of #8212891710 (6 distinct weapons per 25 floors, counting #160's 4 ART-16 realm swords):
  - Strictly additive; preserves ALL #150 F1-5 swords & #160 F6-100 realm swords untouched.
  - One-handed grip at Blender (0, 0, 0) for R15 RightHand / RightGripAttachment (R6 Right Arm fallback),
    blade/head extending along +Z (~4.4-4.9 studs total length matching SwordShapes.luau reach).
  - Import note (per Original Astra #8193040382): Blender +Z -> Roblox +Y; apply 90 deg turn around blade axis.
  - Separate untextured pure-white #FFFFFF RuneGlow slot per weapon (emission=0.0) for runtime power/realm tinting.
  - Pure-Python outward-wound MeshBuilder sculptural IR; organic PBR textures (no thin 2px wireframe grids).
  - containsFalseSummitReveal = False; zero .luau; zero deprecated yellow/gold enemy tell hexes.

Offline check:
    python3 assets/blender/gemini/validate_f6_100_weapons.py
    python3 assets/blender/gemini/f6_100_weapons_kit.py --print-manifest-json

Headless Blender 5.3.1 build:
    blender --background --factory-startup --python-exit-code 1 \\
      --python assets/blender/gemini/f6_100_weapons_kit.py -- \\
      --out-dir /tmp/ascend-test/f6_100_weapons --seed 2026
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

WEAPON_TRI_CAP = 650

REALM_PALETTES: dict[str, dict[str, str]] = {
    "forgotten_depths": {"floors": "6-25", "body": "#766A66", "trim": "#B0947A"},
    "crimson_abyss": {"floors": "26-50", "body": "#8B5E72", "trim": "#D0BEC8"},
    "shattered_realm": {"floors": "51-75", "body": "#787E92", "trim": "#B6ACC8"},
    "fallen_kingdom": {"floors": "76-100", "body": "#949AA8", "trim": "#CAD6EC"},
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

    def cyl(self, center: Vec3, r0: float, r1: float, h: float, segs: int = 6, rot: Vec3 = (0.0, 0.0, 0.0), mat_idx: int = 0) -> None:
        b = _make_ring(_vadd(center, _rot_xyz((0.0, 0.0, -h * 0.5), *rot)), r0, r0, segs, rot)
        t = _make_ring(_vadd(center, _rot_xyz((0.0, 0.0, h * 0.5), *rot)), r1, r1, segs, rot)
        self.loft([b, t], mat_idx=mat_idx)

    def spike(self, base: Vec3, tip: Vec3, r: float, segs: int = 4, mat_idx: int = 1) -> None:
        t = _vnorm(_vsub(tip, base))
        ref = (0.0, 0.0, 1.0) if abs(t[2]) < 0.9 else (1.0, 0.0, 0.0)
        u = _vnorm(_vcross(t, ref))
        v = _vnorm(_vcross(t, u))
        r0 = [_vadd(base, _vadd(_vmul(u, r * math.cos(2.0 * math.pi * i / segs)), _vmul(v, r * math.sin(2.0 * math.pi * i / segs)))) for i in range(segs)]
        r1 = [_vadd(tip, _add_uv(u, v, r * 0.08, 2.0 * math.pi * i / segs)) for i in range(segs)]
        self.loft([r0, r1], mat_idx=mat_idx)

    def tube(self, pts: Sequence[Vec3], radii: Sequence[float], segs: int = 5, mat_idx: int = 0, closed: bool = False) -> None:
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

    def torus(self, center: Vec3, major_r: float, minor_r: float, major_segs: int = 8, minor_segs: int = 4, rot: Vec3 = (0.0, 0.0, 0.0), mat_idx: int = 1) -> None:
        pts = [_vadd(center, _rot_xyz((major_r * math.cos(2.0 * math.pi * i / major_segs), major_r * math.sin(2.0 * math.pi * i / major_segs), 0.0), *rot)) for i in range(major_segs)]
        self.tube(pts, [minor_r] * major_segs, segs=minor_segs, mat_idx=mat_idx, closed=True)

    def bounds(self) -> tuple[list[float], list[float]]:
        return ([round(min(v[i] for v in self.verts), 4) for i in range(3)], [round(max(v[i] for v in self.verts), 4) for i in range(3)])


def _add_uv(u: Vec3, v: Vec3, r: float, ang: float) -> Vec3:
    return _vadd(_vmul(u, r * math.cos(ang)), _vmul(v, r * math.sin(ang)))


def _hilt(pommel_r: float = 0.16, grip_r: float = 0.08, guard_w: float = 0.92, guard_h: float = 0.18, mat_grip: int = 1, mat_guard: int = 1) -> MeshBuilder:
    m = MeshBuilder()
    m.cyl((0.0, 0.0, -0.05), grip_r, grip_r * 1.05, 1.10, segs=6, mat_idx=mat_grip)
    m.cyl((0.0, 0.0, -0.68), pommel_r, pommel_r * 0.72, 0.24, segs=6, mat_idx=mat_guard)
    m.box((0.0, 0.0, 0.56), (guard_w, 0.24, guard_h), taper=(0.86, 0.86), mat_idx=mat_guard)
    return m


# --------------------------- Forgotten Depths (F6-25) 5 Weapons ---------------------------

def _forge_cleaver() -> MeshBuilder:
    m = _hilt(guard_w=0.68)
    m.box((0.18, 0.0, 2.25), (0.64, 0.12, 3.25), taper=(1.28, 0.88), mat_idx=0)
    m.box((-0.14, 0.0, 2.25), (0.14, 0.16, 3.28), mat_idx=1)
    m.spike((0.28, 0.0, 3.85), (0.58, 0.0, 4.18), 0.10, mat_idx=1)
    return m


def _kiln_mace() -> MeshBuilder:
    m = _hilt(guard_w=0.56, guard_h=0.14)
    m.cyl((0.0, 0.0, 1.85), 0.11, 0.14, 2.4, segs=6, mat_idx=1)
    m.cyl((0.0, 0.0, 3.25), 0.34, 0.34, 0.96, segs=6, mat_idx=0)
    for i in range(6):
        ang = 2.0 * math.pi * i / 6.0
        m.box((math.cos(ang) * 0.38, math.sin(ang) * 0.38, 3.25), (0.12, 0.44, 0.82), rot=(0.0, 0.0, ang + math.pi * 0.5), taper=(0.55, 0.90), mat_idx=1)
    m.spike((0.0, 0.0, 3.74), (0.0, 0.0, 4.16), 0.16, mat_idx=1)
    return m


def _belfry_saber() -> MeshBuilder:
    m = _hilt(guard_w=0.84)
    m.tube([(0.0, 0.0, 0.62), (0.14, 0.0, 1.75), (0.38, 0.0, 2.85), (0.18, 0.0, 3.92)], [0.22, 0.24, 0.20, 0.05], segs=4, mat_idx=0)
    m.torus((-0.34, 0.0, 0.18), 0.32, 0.045, major_segs=8, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    return m


def _slag_waraxe() -> MeshBuilder:
    m = _hilt(guard_w=0.42, guard_h=0.14)
    m.cyl((0.0, 0.0, 2.15), 0.095, 0.12, 3.0, segs=6, mat_idx=1)
    m.box((0.58, 0.0, 3.15), (1.05, 0.14, 1.38), rot=(0.0, 0.12, 0.0), taper=(1.18, 0.64), mat_idx=0)
    m.spike((-0.08, 0.0, 3.28), (-0.72, 0.0, 3.38), 0.14, mat_idx=1)
    return m


def _cinder_pick() -> MeshBuilder:
    m = _hilt(guard_w=0.40, guard_h=0.14)
    m.cyl((0.0, 0.0, 2.15), 0.095, 0.12, 3.0, segs=6, mat_idx=1)
    m.tube([(0.0, 0.0, 3.35), (0.52, 0.0, 3.28), (1.06, 0.0, 2.94)], [0.16, 0.11, 0.03], segs=4, mat_idx=0)
    m.box((-0.36, 0.0, 3.35), (0.56, 0.36, 0.36), mat_idx=1)
    return m


# --------------------------- Crimson Abyss (F26-50) 5 Weapons ---------------------------

def _mirror_rapier() -> MeshBuilder:
    m = _hilt(guard_w=0.82, guard_h=0.12)
    m.torus((0.0, 0.0, 0.68), 0.36, 0.05, major_segs=8, minor_segs=4, rot=(0.0, 0.0, 0.0), mat_idx=1)
    m.box((0.0, 0.0, 2.38), (0.20, 0.10, 3.45), taper=(0.14, 0.35), mat_idx=0)
    return m


def _prism_spear_1h() -> MeshBuilder:
    # Asymmetric jagged triple-prong crystal trident-lance (distinct from royal leaf-halberd)
    m = _hilt(guard_w=0.52, guard_h=0.14)
    m.cyl((0.0, 0.0, 1.85), 0.085, 0.095, 2.4, segs=6, mat_idx=1)
    m.cyl((0.0, 0.0, 2.98), 0.22, 0.26, 0.28, segs=6, mat_idx=1)
    m.spike((0.0, 0.0, 3.06), (0.0, 0.0, 4.38), 0.20, segs=4, mat_idx=0)
    m.spike((-0.26, 0.0, 3.04), (-0.54, 0.0, 4.02), 0.13, segs=4, mat_idx=0)
    m.spike((0.26, 0.0, 3.04), (0.48, 0.0, 3.74), 0.12, segs=4, mat_idx=0)
    return m


def _glass_scimitar() -> MeshBuilder:
    m = _hilt(guard_w=0.88)
    m.tube([(0.0, 0.0, 0.62), (0.22, 0.0, 1.72), (0.48, 0.0, 2.75), (0.14, 0.0, 3.96)], [0.22, 0.26, 0.22, 0.04], segs=4, mat_idx=0)
    for z in (1.5, 2.2, 2.9):
        m.spike((0.06, 0.0, z), (-0.28, 0.0, z - 0.18), 0.08, segs=4, mat_idx=1)
    return m


def _rose_mace() -> MeshBuilder:
    m = _hilt(guard_w=0.52, guard_h=0.12)
    m.cyl((0.0, 0.0, 1.95), 0.085, 0.10, 2.6, segs=6, mat_idx=1)
    m.torus((0.0, 0.0, 3.45), 0.52, 0.09, major_segs=10, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    for i in range(4):
        m.box((0.0, 0.0, 3.45), (0.98, 0.10, 0.10), rot=(0.0, math.pi * i / 4.0, 0.0), mat_idx=0)
    return m


def _crimson_estoc() -> MeshBuilder:
    m = _hilt(guard_w=1.08, guard_h=0.16)
    m.cyl((0.0, 0.0, 2.38), 0.22, 0.03, 3.48, segs=4, mat_idx=0)
    for sx in (-1.0, 1.0):
        m.spike((sx * 0.42, 0.0, 0.56), (sx * 0.78, 0.0, 0.94), 0.09, segs=4, mat_idx=1)
    return m


# --------------------------- Shattered Realm (F51-75) 5 Weapons ---------------------------

def _keystone_blade() -> MeshBuilder:
    m = _hilt(guard_w=0.98)
    m.box((0.0, 0.0, 2.15), (0.48, 0.14, 3.0), taper=(0.76, 0.85), mat_idx=0)
    m.box((0.0, 0.0, 3.78), (0.36, 0.12, 0.36), taper=(0.55, 0.55), mat_idx=1)
    return m


def _surveyor_hammer() -> MeshBuilder:
    m = _hilt(guard_w=0.40, guard_h=0.14)
    m.cyl((0.0, 0.0, 2.10), 0.095, 0.11, 2.9, segs=6, mat_idx=1)
    m.box((0.0, 0.0, 3.35), (1.28, 0.52, 0.56), taper=(0.90, 0.90), mat_idx=0)
    m.spike((-0.64, 0.0, 3.35), (-1.04, 0.0, 3.35), 0.16, mat_idx=1)
    return m


def _seam_shortblade() -> MeshBuilder:
    m = _hilt(guard_w=0.82)
    m.box((0.06, 0.0, 1.65), (0.42, 0.12, 2.0), mat_idx=0)
    m.box((-0.06, 0.0, 3.08), (0.36, 0.12, 1.25), taper=(0.25, 0.65), mat_idx=0)
    return m


def _rift_glaive_1h() -> MeshBuilder:
    # Thick beveled blade + dorsal spine rib so unmistakable from straight 0-deg front view
    m = _hilt(guard_w=0.52, guard_h=0.16)
    m.cyl((0.0, 0.0, 1.72), 0.095, 0.12, 2.15, segs=6, mat_idx=1)
    m.box((0.0, 0.0, 2.62), (0.34, 0.34, 0.28), taper=(0.90, 0.90), mat_idx=1)
    m.box((0.14, 0.0, 3.42), (0.56, 0.24, 1.72), rot=(0.0, 0.14, 0.0), taper=(0.24, 0.78), mat_idx=0)
    m.box((-0.08, 0.0, 3.38), (0.18, 0.30, 1.56), rot=(0.0, 0.14, 0.0), taper=(0.60, 0.85), mat_idx=1)
    return m


def _plumb_flail_1h() -> MeshBuilder:
    m = _hilt(guard_w=0.48, guard_h=0.14)
    m.cyl((0.0, 0.0, 1.85), 0.09, 0.10, 2.4, segs=6, mat_idx=1)
    m.torus((0.0, 0.0, 3.32), 0.36, 0.06, major_segs=8, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    m.spike((0.0, 0.0, 3.02), (0.0, 0.0, 4.02), 0.24, segs=4, mat_idx=0)
    return m


# --------------------------- Fallen Kingdom (F76-100) 5 Weapons ---------------------------

def _royal_broadsword() -> MeshBuilder:
    m = _hilt(pommel_r=0.20, guard_w=1.12, guard_h=0.20)
    m.box((0.0, 0.0, 2.28), (0.42, 0.14, 3.28), taper=(0.22, 0.55), mat_idx=0)
    m.box((0.0, 0.0, 1.65), (0.14, 0.18, 2.0), mat_idx=1)
    return m


def _oath_warhammer() -> MeshBuilder:
    m = _hilt(guard_w=0.42, guard_h=0.14)
    m.cyl((0.0, 0.0, 2.15), 0.095, 0.115, 3.0, segs=6, mat_idx=1)
    m.box((0.0, 0.0, 3.40), (1.18, 0.48, 0.62), taper=(0.86, 0.86), mat_idx=0)
    m.spike((0.0, 0.0, 3.72), (0.0, 0.0, 4.18), 0.16, mat_idx=1)
    return m


def _herald_spear_1h() -> MeshBuilder:
    # Broad sweeping royal leaf-halberd with scrolled drooping lug hooks & crown collar
    m = _hilt(guard_w=0.62, guard_h=0.16)
    m.cyl((0.0, 0.0, 1.80), 0.09, 0.105, 2.30, segs=6, mat_idx=1)
    m.torus((0.0, 0.0, 2.92), 0.26, 0.06, major_segs=8, minor_segs=4, mat_idx=1)
    m.box((0.0, 0.0, 3.55), (0.68, 0.24, 1.24), taper=(0.14, 0.65), mat_idx=0)
    for sx in (-1.0, 1.0):
        m.box((sx * 0.44, 0.0, 2.96), (0.54, 0.20, 0.38), rot=(0.0, sx * -0.45, 0.0), taper=(0.38, 0.78), mat_idx=1)
    return m


def _crown_mace() -> MeshBuilder:
    m = _hilt(guard_w=0.52, guard_h=0.14)
    m.cyl((0.0, 0.0, 1.90), 0.095, 0.12, 2.5, segs=6, mat_idx=1)
    m.torus((0.0, 0.0, 3.30), 0.38, 0.09, major_segs=8, minor_segs=4, mat_idx=0)
    for i in range(6):
        ang = 2.0 * math.pi * i / 6.0
        m.spike((math.cos(ang) * 0.38, math.sin(ang) * 0.38, 3.30), (math.cos(ang) * 0.68, math.sin(ang) * 0.68, 3.78), 0.10, segs=4, mat_idx=1)
    return m


def _bastion_falchion() -> MeshBuilder:
    m = _hilt(guard_w=0.92)
    m.box((0.08, 0.0, 2.22), (0.48, 0.12, 3.15), taper=(1.22, 0.78), mat_idx=0)
    m.box((-0.44, 0.0, 0.08), (0.10, 0.16, 1.10), mat_idx=1)
    return m


def _core_glow(z: float = 2.35, h: float = 0.65, r: float = 0.08) -> MeshBuilder:
    m = MeshBuilder()
    m.cyl((0.0, 0.0, z), r, r * 0.75, h, segs=6, mat_idx=0)
    return m


@dataclass(frozen=True)
class WeaponSpec:
    weapon_id: str
    realm: str
    builder: Callable[[], MeshBuilder]
    glow_builder: Callable[[], MeshBuilder]


WEAPONS: tuple[WeaponSpec, ...] = (
    # Forgotten Depths (F6-25)
    WeaponSpec("forge_cleaver", "forgotten_depths", _forge_cleaver, lambda: _core_glow(2.25, 0.90, 0.09)),
    WeaponSpec("kiln_mace", "forgotten_depths", _kiln_mace, lambda: _core_glow(3.25, 0.56, 0.18)),
    WeaponSpec("belfry_saber", "forgotten_depths", _belfry_saber, lambda: _core_glow(2.15, 0.62, 0.08)),
    WeaponSpec("slag_waraxe", "forgotten_depths", _slag_waraxe, lambda: _core_glow(3.15, 0.58, 0.10)),
    WeaponSpec("cinder_pick", "forgotten_depths", _cinder_pick, lambda: _core_glow(3.32, 0.42, 0.12)),
    # Crimson Abyss (F26-50)
    WeaponSpec("mirror_rapier", "crimson_abyss", _mirror_rapier, lambda: _core_glow(1.55, 0.55, 0.07)),
    WeaponSpec("prism_spear_1h", "crimson_abyss", _prism_spear_1h, lambda: _core_glow(3.32, 0.52, 0.10)),
    WeaponSpec("glass_scimitar", "crimson_abyss", _glass_scimitar, lambda: _core_glow(2.05, 0.58, 0.08)),
    WeaponSpec("rose_mace", "crimson_abyss", _rose_mace, lambda: _core_glow(3.45, 0.36, 0.16)),
    WeaponSpec("crimson_estoc", "crimson_abyss", _crimson_estoc, lambda: _core_glow(1.95, 0.72, 0.08)),
    # Shattered Realm (F51-75)
    WeaponSpec("keystone_blade", "shattered_realm", _keystone_blade, lambda: _core_glow(3.60, 0.40, 0.12)),
    WeaponSpec("surveyor_hammer", "shattered_realm", _surveyor_hammer, lambda: _core_glow(3.35, 0.38, 0.22)),
    WeaponSpec("seam_shortblade", "shattered_realm", _seam_shortblade, lambda: _core_glow(2.42, 0.48, 0.09)),
    WeaponSpec("rift_glaive_1h", "shattered_realm", _rift_glaive_1h, lambda: _core_glow(3.18, 0.62, 0.09)),
    WeaponSpec("plumb_flail_1h", "shattered_realm", _plumb_flail_1h, lambda: _core_glow(3.32, 0.38, 0.12)),
    # Fallen Kingdom (F76-100)
    WeaponSpec("royal_broadsword", "fallen_kingdom", _royal_broadsword, lambda: _core_glow(2.15, 0.90, 0.08)),
    WeaponSpec("oath_warhammer", "fallen_kingdom", _oath_warhammer, lambda: _core_glow(3.40, 0.42, 0.20)),
    WeaponSpec("herald_spear_1h", "fallen_kingdom", _herald_spear_1h, lambda: _core_glow(3.38, 0.48, 0.11)),
    WeaponSpec("crown_mace", "fallen_kingdom", _crown_mace, lambda: _core_glow(3.30, 0.42, 0.16)),
    WeaponSpec("bastion_falchion", "fallen_kingdom", _bastion_falchion, lambda: _core_glow(2.18, 0.72, 0.08)),
)


# --------------------------- Organic Readable PBR Textures (No 2px Grids!) ---------------------------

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
        cb = _hex_rgb(pal["body"])
        ct = _hex_rgb(pal["trim"])
        rb, rt, rr = [], [], []
        for y in range(size):
            v = y / size
            ba, ta, rg = bytearray(), bytearray(), bytearray()
            for x in range(size):
                u = x / size
                n = _fbm(u, v, 6, seed + idx * 47)
                n2 = _fbm(u, v, 16, seed + idx * 71)
                sh = 0.68 + 0.68 * n + 0.18 * (n2 - 0.5)
                ba.extend((_clamp_u8(cb[0] * sh + 8), _clamp_u8(cb[1] * sh + 8), _clamp_u8(cb[2] * sh + 8)))
                ts = 0.70 + 0.62 * n + 0.16 * (n2 - 0.5)
                ta.extend((_clamp_u8(ct[0] * ts + 6), _clamp_u8(ct[1] * ts + 6), _clamp_u8(ct[2] * ts + 6)))
                rv = _clamp_u8(78 + 90 * (1.0 - n) + 22 * (n2 - 0.5))
                rg.extend((rv, rv, rv))
            rb.append(bytes(ba))
            rt.append(bytes(ta))
            rr.append(bytes(rg))
        out[f"{realm}_weapon_body_albedo.png"] = _encode_png_rgb(size, size, rb)
        out[f"{realm}_weapon_trim_albedo.png"] = _encode_png_rgb(size, size, rt)
        out[f"{realm}_weapon_roughness.png"] = _encode_png_rgb(size, size, rr)
    return out


def manifest_summary() -> dict[str, Any]:
    items = []
    total_tris = 0
    for w in WEAPONS:
        mb = w.builder()
        mn, mx = mb.bounds()
        t = len(mb.tris)
        gt = len(w.glow_builder().tris)
        total_tris += t + gt
        items.append({
            "weaponId": w.weapon_id,
            "realm": w.realm,
            "gripOriginBlender": [0.0, 0.0, 0.0],
            "importTurnDegAroundBladeAxis": 90,
            "builtTriangles": t,
            "glowTriangles": gt,
            "lengthStuds": round(mx[2] - mn[2], 3),
            "bboxMinBlender": mn,
            "bboxMaxBlender": mx,
        })
    return {
        "kitId": "f6_100_one_handed_weapons_v1",
        "status": "SCULPTED_KIT_UNTESTED_IN_BLENDER",
        "containsFalseSummitReveal": False,
        "newWeaponCount": len(WEAPONS),
        "totalWithArt16Swords": len(WEAPONS) + 4,
        "totalBuiltTriangles": total_tris,
        "weapons": items,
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
    mats: dict[str, tuple[Any, Any]] = {}
    for realm in REALM_PALETTES:
        mats[realm] = (
            _make_textured_mat(f"{realm}_weapon_body", td / f"{realm}_weapon_body_albedo.png", td / f"{realm}_weapon_roughness.png", 0.55),
            _make_textured_mat(f"{realm}_weapon_trim", td / f"{realm}_weapon_trim_albedo.png", td / f"{realm}_weapon_roughness.png", 0.72),
        )
    m_glow = bpy.data.materials.new("weapon_rune_glow")
    m_glow.use_nodes = True
    bsdf = m_glow.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.35

    col = bpy.data.collections.new("f6_100_one_handed_weapons")
    bpy.context.scene.collection.children.link(col)
    for w in WEAPONS:
        objs = [_emit_obj(w.weapon_id, w.builder(), mats[w.realm], col), _emit_obj(f"{w.weapon_id}_RuneGlow", w.glow_builder(), (m_glow,), col)]
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.export_scene.gltf(filepath=str(ed / f"{w.weapon_id}.glb"), export_format="GLB", use_selection=True, export_yup=True, export_apply=True, export_materials="EXPORT")
    bpy.ops.wm.save_as_mainfile(filepath=str(ed / "f6_100_one_handed_weapons.blend"))
    (out_dir / "PROPOSED_IMPORT_MANIFEST.json").write_text(json.dumps(manifest_summary(), indent=2) + "\n", encoding="utf-8")


def main() -> None:
    argv = sys.argv[1:]
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    p = argparse.ArgumentParser()
    p.add_argument("--out-dir", default="/tmp/ascend-test/f6_100_weapons")
    p.add_argument("--seed", type=int, default=2026)
    p.add_argument("--print-manifest-json", action="store_true")
    args = p.parse_args(argv)
    if args.print_manifest_json:
        print(json.dumps(manifest_summary(), indent=2))
        return
    _generate_all(Path(args.out_dir), args.seed)


if __name__ == "__main__":
    main()
