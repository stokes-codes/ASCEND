"""COS-01 — 30 Purely Visual Cosmetics Batch for ASCEND (Owner Request #8240055042).

Strictly cosmetic (ZERO stat bonuses, ZERO hitbox/timing changes, ZERO .luau/animation/contract edits,
containsFalseSummitReveal=false on all 30 items, campaign capped at F100 per #8231791205).

Exact 30 items across 6 categories (5 each):
  - Capes (5):                  3D Blender meshes (UpperTorso / Torso BackAttachment, <=450 tris)
  - Halos (5):                  3D Blender meshes (Head / HatAttachment, <=400 tris)
  - Aura Effects (5):           256x256 RGBA sprite PNGs + pure-data VFX specs (mobile particle caps)
  - Weapon Trails (5):          256x64 seamless RGBA ribbon PNGs + pure-data specs
  - Ornamental Armor Skins (5): 3D Blender 9-piece R15/R6 cosmetic sets (<=1,800 tris/set)
  - Sword Skins (5):            3D Blender 1H ceremonial blades (grip at (0,0,0), <=420 tris)

Offline validation:
    python3 assets/blender/gemini/validate_cos01_30_cosmetics.py
Headless Blender 5.3.1 export:
    blender --background --factory-startup --python-exit-code 1 \
      --python assets/blender/gemini/cos01_30_cosmetics.py -- \
      --out-dir /tmp/ascend-test/cos01_30_cosmetics --seed 2026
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


# --------------------------- Pure-Python vector & mesh builder ---------------------------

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

    def spike(self, base: Vec3, tip: Vec3, radius: float, segs: int = 4, mat_idx: int = 1) -> None:
        self.tube([base, _vadd(_vmul(base, 0.55), _vmul(tip, 0.45)), tip], [radius, radius * 0.52, max(0.03, radius * 0.14)], segs=segs, mat_idx=mat_idx)

    def bounds(self) -> tuple[list[float], list[float]]:
        return ([round(min(v[i] for v in self.verts), 4) for i in range(3)], [round(max(v[i] for v in self.verts), 4) for i in range(3)])


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#"); return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


# --------------------------- 1. Five Sculpted Capes (BackAttachment, <=450 tris) ---------------------------

def _cape_cinder_tatter() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.58, 0.72), (1.72, 0.24, 0.24), mat_idx=1)
    for ox, ln in ((-0.62, 2.35), (-0.18, 2.85), (0.24, 2.55), (0.64, 2.15)):
        m.loft([_make_ring((ox, 0.68, 0.66), 0.22, 0.05, 5), _make_ring((ox * 1.12, 1.06, 0.66 - ln * 0.52), 0.26, 0.045, 5), _make_ring((ox * 1.24, 1.28, 0.66 - ln), 0.11, 0.035, 5)], mat_idx=0)
    m.torus((-0.68, 0.64, 0.72), 0.16, 0.04, major_segs=8, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=2)
    m.torus((0.68, 0.64, 0.72), 0.16, 0.04, major_segs=8, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=2)
    return m

def _cape_mirror_shroud() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 0.58, 0.74), (1.92, 0.22, 0.28), taper_top=(0.82, 0.85), mat_idx=1)
    for sgn in (-1.0, 1.0):
        m.spike((sgn * 0.86, 0.64, 0.76), (sgn * 1.32, 0.82, 1.48), 0.16, segs=4, mat_idx=2)
        m.loft([_make_ring((sgn * 0.52, 0.68, 0.66), 0.36, 0.05, 4), _make_ring((sgn * 0.78, 1.04, -0.45), 0.44, 0.045, 4), _make_ring((sgn * 0.96, 1.26, -1.78), 0.14, 0.035, 4)], mat_idx=0)
    m.loft([_make_ring((0.0, 0.72, 0.62), 0.30, 0.05, 4), _make_ring((0.0, 1.12, -0.82), 0.24, 0.04, 4), _make_ring((0.0, 1.28, -2.05), 0.08, 0.03, 4)], mat_idx=1)
    return m

def _cape_rift_surveyor() -> MeshBuilder:
    m = MeshBuilder()
    m.box((-0.12, 0.58, 0.72), (1.80, 0.24, 0.26), rot=(0.0, 0.10, 0.0), mat_idx=1)
    m.loft([_make_ring((-0.34, 0.68, 0.64), 0.48, 0.055, 5), _make_ring((-0.52, 1.06, -0.62), 0.58, 0.05, 5), _make_ring((-0.68, 1.28, -1.96), 0.24, 0.04, 5)], mat_idx=0)
    m.loft([_make_ring((0.52, 0.68, 0.64), 0.26, 0.05, 5), _make_ring((0.68, 0.98, -0.25), 0.32, 0.045, 5), _make_ring((0.76, 1.12, -1.10), 0.14, 0.035, 5)], mat_idx=0)
    m.tube([(0.72, 0.76, 0.60), (0.82, 1.08, -0.85)], [0.04, 0.04], segs=4, mat_idx=1)
    m.spike((0.82, 1.08, -0.82), (0.82, 1.08, -1.42), 0.14, segs=4, mat_idx=2)
    return m

def _cape_oath_pennant() -> MeshBuilder:
    m = MeshBuilder()
    m.torus((0.0, 0.44, 0.80), 0.64, 0.10, major_segs=10, minor_segs=4, mat_idx=1)
    for sgn in (-1.0, 1.0):
        m.loft([_make_ring((sgn * 0.44, 0.68, 0.68), 0.34, 0.05, 5), _make_ring((sgn * 0.64, 1.06, -0.70), 0.42, 0.045, 5), _make_ring((sgn * 0.78, 1.28, -2.18), 0.12, 0.035, 5)], mat_idx=0)
        m.box((sgn * 0.48, 0.84, 0.05), (0.14, 0.08, 1.10), rot=(-0.18, sgn * 0.08, 0.0), mat_idx=2)
    return m

def _cape_lantern_veil() -> MeshBuilder:
    m = MeshBuilder()
    m.loft([_make_ring((0.0, 0.50, 0.84), 0.78, 0.36, 8), _make_ring((0.0, 0.58, 1.24), 0.62, 0.34, 8)], mat_idx=0)
    m.loft([_make_ring((0.0, 0.70, 0.66), 0.76, 0.07, 6), _make_ring((0.0, 1.06, -0.42), 0.94, 0.06, 6), _make_ring((0.0, 1.24, -1.62), 0.68, 0.05, 6)], mat_idx=0)
    m.box((0.0, 0.74, 0.62), (0.34, 0.18, 0.34), mat_idx=1)
    m.box((0.0, 0.84, 0.62), (0.18, 0.12, 0.22), mat_idx=2)
    return m


# --------------------------- 2. Five Sculpted Halos (HatAttachment, <=400 tris) ---------------------------

def _halo_smelter_ring() -> MeshBuilder:
    m = MeshBuilder()
    m.torus((0.0, 0.36, 0.55), 0.96, 0.09, major_segs=14, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=0)
    for k in range(6):
        a = k * math.pi / 3.0
        m.box((0.96 * math.cos(a), 0.36, 0.55 + 0.96 * math.sin(a)), (0.20, 0.14, 0.26), rot=(0.0, -a, 0.0), mat_idx=1)
    m.spike((0.0, 0.36, 1.50), (0.0, 0.36, 1.88), 0.14, segs=4, mat_idx=2)
    return m

def _halo_prism_crown() -> MeshBuilder:
    m = MeshBuilder()
    m.torus((0.0, 0.34, 0.52), 0.92, 0.06, major_segs=12, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    for k in range(7):
        a = -math.pi * 0.15 + k * (math.pi * 1.3 / 6.0)
        ln = 0.54 if k == 3 else (0.40 if k in (2, 4) else 0.28)
        bx, bz = 0.92 * math.cos(a), 0.52 + 0.92 * math.sin(a)
        m.spike((bx, 0.34, bz), (bx + ln * math.cos(a), 0.34, bz + ln * math.sin(a)), 0.11, segs=4, mat_idx=2 if k % 2 == 1 else 0)
    return m

def _halo_plumb_orrery() -> MeshBuilder:
    m = MeshBuilder()
    m.torus((0.0, 0.36, 0.56), 0.98, 0.065, major_segs=14, minor_segs=4, rot=(math.pi * 0.5 + 0.28, 0.22, 0.0), mat_idx=1)
    m.torus((0.0, 0.36, 0.56), 0.68, 0.055, major_segs=12, minor_segs=4, rot=(math.pi * 0.5 - 0.32, -0.34, 0.0), mat_idx=0)
    for sgn in (-1.0, 1.0):
        m.spike((sgn * 0.96, 0.36, 0.56), (sgn * 0.96, 0.36, 0.12), 0.11, segs=4, mat_idx=2)
    return m

def _halo_broken_diadem() -> MeshBuilder:
    m = MeshBuilder()
    for sgn in (-1.0, 1.0):
        m.tube([(sgn * 0.24, 0.36, 1.24), (sgn * 0.78, 0.36, 1.08), (sgn * 1.04, 0.36, 0.58), (sgn * 0.90, 0.36, 0.06)], [0.09, 0.09, 0.08, 0.06], segs=5, mat_idx=0)
        m.spike((sgn * 0.96, 0.36, 0.88), (sgn * 1.34, 0.36, 1.22), 0.10, segs=4, mat_idx=2)
    return m

def _halo_ashen_eclipse() -> MeshBuilder:
    m = MeshBuilder()
    m.torus((0.0, 0.36, 0.58), 1.04, 0.075, major_segs=14, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=0)
    m.torus((0.0, 0.44, 0.58), 0.78, 0.05, major_segs=12, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=2)
    return m


# --------------------------- 3. Five Ornamental Armor Skins (9-piece R15/R6, <=1,800 tris) ---------------------------

def _armor_skin(variant: str) -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    # Helmet
    hd = MeshBuilder()
    if variant == "emberforged":
        hd.loft([_make_ring((0.0, 0.0, -0.35), 0.58, 0.62, 8), _make_ring((0.0, 0.0, 0.45), 0.64, 0.66, 8), _make_ring((0.0, 0.0, 0.76), 0.42, 0.44, 8)], mat_idx=0)
        for bx in (-0.28, 0.0, 0.28):
            hd.box((bx, -0.64, 0.06), (0.09, 0.12, 0.56), mat_idx=1)
        hd.torus((0.0, 0.0, 0.52), 0.62, 0.08, major_segs=10, minor_segs=4, mat_idx=2)
    elif variant == "roseglass":
        hd.loft([_make_ring((0.0, 0.0, -0.34), 0.56, 0.58, 6), _make_ring((0.0, 0.0, 0.44), 0.62, 0.62, 6)], mat_idx=0)
        for sx in (-0.36, 0.0, 0.36):
            hd.spike((sx, -0.22, 0.44), (sx * 1.4, -0.10, 1.08), 0.14, segs=4, mat_idx=2 if sx == 0.0 else 1)
    elif variant == "astrolabe":
        hd.box((0.0, 0.0, 0.08), (1.08, 1.04, 0.92), taper_top=(0.76, 0.80), mat_idx=0)
        hd.box((0.0, 0.0, 0.76), (0.68, 0.68, 0.52), taper_top=(0.35, 0.35), mat_idx=1)
        hd.torus((0.0, -0.52, 0.14), 0.34, 0.06, major_segs=8, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=2)
    elif variant == "regent_marble":
        hd.loft([_make_ring((0.0, 0.0, -0.34), 0.58, 0.60, 10), _make_ring((0.0, 0.0, 0.46), 0.64, 0.66, 10), _make_ring((0.0, 0.0, 0.78), 0.34, 0.36, 10)], mat_idx=0)
        hd.box((0.0, -0.60, 0.12), (0.76, 0.14, 0.16), mat_idx=2)
        hd.tube([(0.0, 0.0, 0.72), (0.0, 0.52, 1.06), (0.0, 0.92, 0.74)], [0.12, 0.16, 0.06], segs=4, mat_idx=1)
    else:  # keeper_ward
        hd.loft([_make_ring((0.0, 0.02, -0.32), 0.62, 0.66, 8), _make_ring((0.0, 0.04, 0.44), 0.68, 0.74, 8), _make_ring((0.0, 0.22, 0.84), 0.38, 0.46, 8)], mat_idx=0)
        hd.box((0.0, -0.60, 0.06), (0.58, 0.14, 0.28), mat_idx=2)
    out["Helmet"] = hd

    # Cuirass
    cu = MeshBuilder()
    mod_fn = (lambda a: 1.0 + 0.06 * math.cos(a * 4.0)) if variant == "regent_marble" else None
    segs = 8 if variant in ("emberforged", "regent_marble", "keeper_ward") else 6
    cu.loft([_make_ring((0.0, 0.0, -0.82), 0.94, 0.56, segs, mod=mod_fn), _make_ring((0.0, 0.0, 0.06), 1.06, 0.62, segs, mod=mod_fn), _make_ring((0.0, 0.0, 0.86), 0.92, 0.56, segs)], mat_idx=0)
    cu.torus((0.0, 0.0, 0.82), 0.68, 0.12, major_segs=10, minor_segs=4, mat_idx=1)
    cu.box((0.0, -0.64, 0.24), (0.34, 0.18, 0.62), mat_idx=2)
    out["Cuirass"] = cu

    # Pauldrons
    for pname, sgn in (("LeftPauldron", -1.0), ("RightPauldron", 1.0)):
        pd = MeshBuilder()
        pd.loft([_make_ring((0.0, 0.0, -0.22), 0.58, 0.60, 6), _make_ring((sgn * 0.12, 0.0, 0.36), 0.48, 0.52, 6)], mat_idx=0)
        if variant in ("roseglass", "emberforged"):
            pd.spike((sgn * 0.22, 0.0, 0.28), (sgn * 0.66, 0.0, 0.82), 0.18, segs=4, mat_idx=1)
        else:
            pd.torus((0.0, 0.0, 0.04), 0.56, 0.09, major_segs=8, minor_segs=4, mat_idx=1)
        out[pname] = pd

    # Gauntlets & Greaves
    for pname, sgn in (("LeftGauntlet", -1.0), ("RightGauntlet", 1.0)):
        g = MeshBuilder()
        g.loft([_make_ring((0.0, 0.0, -0.34), 0.48, 0.50, 6), _make_ring((0.0, 0.0, 0.32), 0.54, 0.56, 6)], mat_idx=0)
        g.torus((0.0, 0.0, 0.28), 0.55, 0.07, major_segs=8, minor_segs=4, mat_idx=1)
        out[pname] = g
    for pname, sgn in (("LeftGreave", -1.0), ("RightGreave", 1.0)):
        gr = MeshBuilder()
        gr.loft([_make_ring((0.0, 0.0, -0.48), 0.50, 0.52, 6), _make_ring((0.0, 0.0, 0.48), 0.56, 0.58, 6)], mat_idx=0)
        gr.box((0.0, -0.52, 0.40), (0.36, 0.18, 0.28), mat_idx=1)
        out[pname] = gr

    # Back ornament
    bk = MeshBuilder()
    if variant == "emberforged":
        for sgn in (-1.0, 1.0):
            bk.tube([(sgn * 0.52, 0.72, -0.10), (sgn * 0.64, 0.88, 1.18)], [0.16, 0.12], segs=6, mat_idx=1)
    elif variant == "roseglass":
        for ox, tz in ((-0.68, 1.38), (0.0, 1.72), (0.68, 1.38)):
            bk.spike((ox, 0.72, 0.22), (ox * 1.25, 1.18, tz), 0.18, segs=4, mat_idx=2 if ox == 0 else 1)
    elif variant == "astrolabe":
        bk.torus((0.0, 0.84, 0.42), 0.84, 0.08, major_segs=12, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
        bk.spike((0.0, 0.84, 0.42), (0.0, 0.84, 1.48), 0.14, segs=4, mat_idx=2)
    else:
        for sgn in (-1.0, 1.0):
            bk.loft([_make_ring((sgn * 0.42, 0.68, 0.64), 0.30, 0.05, 5), _make_ring((sgn * 0.56, 1.02, -0.82), 0.36, 0.045, 5), _make_ring((sgn * 0.66, 1.18, -1.72), 0.12, 0.035, 5)], mat_idx=1)
    out["Back"] = bk
    return out


# --------------------------- 4. Five Ceremonial 1H Sword Skins (grip=(0,0,0), len<=4.2, <=420 tris) ---------------------------

def _sword_skin(variant: str) -> MeshBuilder:
    m = MeshBuilder()
    # Pommel, grip centered at Z=0, crossguard at Z=0.44
    m.torus((0.0, 0.0, -0.58), 0.16, 0.055, major_segs=8, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    m.tube([(0.0, 0.0, -0.44), (0.0, 0.0, 0.40)], [0.075, 0.085], segs=6, mat_idx=1)
    if variant == "bellows_falchion":
        m.box((0.0, 0.0, 0.44), (0.96, 0.22, 0.18), mat_idx=1)
        m.box((0.06, 0.0, 1.72), (0.44, 0.10, 2.38), taper_top=(0.82, 0.72), mat_idx=0)
        for rz in (1.10, 1.75, 2.40):
            m.spike((0.28, 0.0, rz), (0.48, 0.0, rz + 0.18), 0.07, segs=4, mat_idx=1)
        m.spike((0.02, 0.0, 2.86), (-0.08, 0.0, 3.38), 0.18, segs=4, mat_idx=2)
    elif variant == "facet_rapier":
        m.torus((0.0, 0.0, 0.44), 0.34, 0.05, major_segs=10, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
        m.box((0.0, 0.0, 0.44), (1.06, 0.14, 0.12), mat_idx=1)
        m.loft([_make_ring((0.0, 0.0, 0.50), 0.14, 0.06, 4), _make_ring((0.0, 0.0, 2.15), 0.10, 0.05, 4), _make_ring((0.0, 0.0, 3.42), 0.03, 0.02, 4)], mat_idx=0)
        m.spike((0.0, 0.0, 0.54), (0.0, 0.0, 1.98), 0.07, segs=4, mat_idx=2)
    elif variant == "keystone_edge":
        m.box((0.0, 0.0, 0.44), (1.04, 0.22, 0.20), mat_idx=1)
        for sgn in (-1.0, 1.0):
            m.box((sgn * 0.14, 0.0, 1.78), (0.14, 0.10, 2.48), taper_top=(0.68, 0.68), mat_idx=0)
        m.box((0.0, 0.0, 1.88), (0.10, 0.12, 2.08), mat_idx=2)
        m.spike((0.0, 0.0, 2.96), (0.0, 0.0, 3.40), 0.18, segs=4, mat_idx=1)
    elif variant == "oath_claymore":
        m.box((0.0, 0.0, 0.44), (1.22, 0.20, 0.18), mat_idx=1)
        for sgn in (-1.0, 1.0):
            m.spike((sgn * 0.56, 0.0, 0.44), (sgn * 0.78, 0.0, 0.74), 0.08, segs=4, mat_idx=1)
        m.box((0.0, 0.0, 1.84), (0.36, 0.09, 2.62), taper_top=(0.74, 0.52), mat_idx=0)
        m.box((0.0, 0.0, 1.84), (0.10, 0.11, 2.12), mat_idx=2)
        m.spike((0.0, 0.0, 3.08), (0.0, 0.0, 3.44), 0.14, segs=4, mat_idx=0)
    else:  # lantern_sabre
        m.torus((0.0, -0.24, 0.04), 0.28, 0.045, major_segs=10, minor_segs=4, rot=(0.0, math.pi * 0.5, 0.0), mat_idx=1)
        m.box((0.0, 0.0, 0.44), (0.86, 0.20, 0.16), mat_idx=1)
        m.tube([(0.0, 0.0, 0.50), (0.08, 0.0, 1.55), (0.20, 0.0, 2.55), (0.08, 0.0, 3.36)], [0.16, 0.15, 0.12, 0.03], segs=4, mat_idx=0)
        m.box((0.04, 0.0, 1.38), (0.10, 0.12, 1.34), mat_idx=2)
    return m


# --------------------------- Cosmetic Registry (EXACTLY 30 items!) ---------------------------

@dataclass(frozen=True)
class CosmeticSpec:
    cosmetic_id: str
    display_name: str
    category: str          # cape | halo | aura | trail | armor_skin | sword_skin
    equip_slot: str
    earned_tier: str       # Common | Uncommon | Rare | Epic (earned gameplay only!)
    colors: tuple[str, str, str]
    mobile_budget: str
    mesh_builder: Callable[[], Any] | None = None
    vfx_spec: dict[str, Any] | None = None


COSMETICS: tuple[CosmeticSpec, ...] = (
    # 5 Capes
    CosmeticSpec("cape_cinder_tatter", "Cinder Tatter Cape", "cape", "BackAttachment", "Common", ("#5B4B48", "#A8836B", "#E85A3A"), "<=450 tris, no collision", _cape_cinder_tatter),
    CosmeticSpec("cape_mirror_shroud", "Mirror Shroud Mantle", "cape", "BackAttachment", "Uncommon", ("#6E3F54", "#D2DCEB", "#E04A7A"), "<=450 tris, no collision", _cape_mirror_shroud),
    CosmeticSpec("cape_rift_surveyor", "Rift Surveyor Drape", "cape", "BackAttachment", "Rare", ("#4E5368", "#C4AE84", "#A45BFF"), "<=450 tris, no collision", _cape_rift_surveyor),
    CosmeticSpec("cape_oath_pennant", "Oath Pennant Cloak", "cape", "BackAttachment", "Epic", ("#9AA0B0", "#5B6478", "#B8D4FF"), "<=450 tris, no collision", _cape_oath_pennant),
    CosmeticSpec("cape_lantern_veil", "Lantern Veil Shroud", "cape", "BackAttachment", "Rare", ("#474452", "#9A8A72", "#9C78FF"), "<=450 tris, no collision", _cape_lantern_veil),
    # 5 Halos
    CosmeticSpec("halo_smelter_ring", "Smelter Ring Halo", "halo", "HatAttachment", "Common", ("#5E5450", "#A8836B", "#E85A3A"), "<=400 tris, no light", _halo_smelter_ring),
    CosmeticSpec("halo_prism_crown", "Prism Crown Halo", "halo", "HatAttachment", "Rare", ("#BC1E3C", "#DCE6F5", "#E04A7A"), "<=400 tris, no light", _halo_prism_crown),
    CosmeticSpec("halo_plumb_orrery", "Plumb Orrery Halo", "halo", "HatAttachment", "Epic", ("#565B72", "#C8B388", "#A45BFF"), "<=400 tris, no light", _halo_plumb_orrery),
    CosmeticSpec("halo_broken_diadem", "Broken Diadem Halo", "halo", "HatAttachment", "Epic", ("#A8AEBC", "#CEB882", "#B8D4FF"), "<=400 tris, no light", _halo_broken_diadem),
    CosmeticSpec("halo_ashen_eclipse", "Ashen Eclipse Halo", "halo", "HatAttachment", "Uncommon", ("#4E4A56", "#8B94A6", "#78CEFF"), "<=400 tris, no light", _halo_ashen_eclipse),
    # 5 Aura Effects (256x256 RGBA sprite PNG + mobile-safe emitter spec)
    CosmeticSpec("aura_ember_drift", "Ember Drift Aura", "aura", "RootAttachment", "Common", ("#4A3532", "#A86344", "#E85A3A"), "10 p/s mobile, 0 lights", vfx_spec={"rate": 10, "lifetime": 1.1, "pattern": "ember"}),
    CosmeticSpec("aura_crimson_prism", "Crimson Prism Aura", "aura", "RootAttachment", "Uncommon", ("#583244", "#D2DCEB", "#E04A7A"), "8 p/s mobile, 0 lights", vfx_spec={"rate": 8, "lifetime": 1.3, "pattern": "diamond"}),
    CosmeticSpec("aura_rift_motes", "Rift Motes Aura", "aura", "RootAttachment", "Rare", ("#38364A", "#C4AE84", "#A45BFF"), "8 p/s mobile, 0 lights", vfx_spec={"rate": 8, "lifetime": 1.4, "pattern": "rune"}),
    CosmeticSpec("aura_frost_breath", "Frost Breath Aura", "aura", "RootAttachment", "Uncommon", ("#3A4C5E", "#CFE4F8", "#78CEFF"), "10 p/s mobile, 0 lights", vfx_spec={"rate": 10, "lifetime": 1.2, "pattern": "crystal"}),
    CosmeticSpec("aura_storm_static", "Storm Static Aura", "aura", "RootAttachment", "Epic", ("#3C3852", "#B9A8DC", "#9C78FF"), "8 p/s mobile, 0 lights", vfx_spec={"rate": 8, "lifetime": 0.9, "pattern": "spark"}),
    # 5 Weapon Trails (256x64 seamless RGBA ribbon PNG + spec)
    CosmeticSpec("trail_cinder_ribbon", "Cinder Ribbon Trail", "trail", "WeaponTrail", "Common", ("#5B352E", "#C86B44", "#E85A3A"), "0.24s lifetime, 1 ribbon", vfx_spec={"lifetime": 0.24, "style": "ember"}),
    CosmeticSpec("trail_mirror_streak", "Mirror Streak Trail", "trail", "WeaponTrail", "Uncommon", ("#6B4258", "#DCE6F5", "#E04A7A"), "0.22s lifetime, 1 ribbon", vfx_spec={"lifetime": 0.22, "style": "glass"}),
    CosmeticSpec("trail_void_seam", "Void Seam Trail", "trail", "WeaponTrail", "Rare", ("#3B3552", "#9A84C8", "#A45BFF"), "0.26s lifetime, 1 ribbon", vfx_spec={"lifetime": 0.26, "style": "fracture"}),
    CosmeticSpec("trail_glacier_arc", "Glacier Arc Trail", "trail", "WeaponTrail", "Uncommon", ("#3D5A74", "#DCEEFF", "#78CEFF"), "0.24s lifetime, 1 ribbon", vfx_spec={"lifetime": 0.24, "style": "frost"}),
    CosmeticSpec("trail_tempest_line", "Tempest Line Trail", "trail", "WeaponTrail", "Epic", ("#443A68", "#C8B8F2", "#9C78FF"), "0.20s lifetime, 1 ribbon", vfx_spec={"lifetime": 0.20, "style": "bolt"}),
    # 5 Ornamental Armor Skins (9-piece R15/R6 cosmetic-only)
    CosmeticSpec("skin_armor_emberforged", "Emberforged Regalia", "armor_skin", "ArmorSkin", "Rare", ("#625652", "#A8836B", "#E85A3A"), "<=1,800 tris/set, 0 stats", lambda: _armor_skin("emberforged")),
    CosmeticSpec("skin_armor_roseglass", "Roseglass Vestments", "armor_skin", "ArmorSkin", "Rare", ("#885D70", "#DCE6F5", "#E04A7A"), "<=1,800 tris/set, 0 stats", lambda: _armor_skin("roseglass")),
    CosmeticSpec("skin_armor_astrolabe", "Astrolabe Plate", "armor_skin", "ArmorSkin", "Epic", ("#5A5F78", "#C8B388", "#A45BFF"), "<=1,800 tris/set, 0 stats", lambda: _armor_skin("astrolabe")),
    CosmeticSpec("skin_armor_regent_marble", "Regent Marble Plate", "armor_skin", "ArmorSkin", "Epic", ("#A6ACBA", "#CEB882", "#B8D4FF"), "<=1,800 tris/set, 0 stats", lambda: _armor_skin("regent_marble")),
    CosmeticSpec("skin_armor_keeper_ward", "Keeper's Ward", "armor_skin", "ArmorSkin", "Uncommon", ("#4E4A58", "#9B8A72", "#9C78FF"), "<=1,800 tris/set, 0 stats", lambda: _armor_skin("keeper_ward")),
    # 5 Ceremonial 1H Sword Skins (grip=(0,0,0), len<=4.2, <=420 tris)
    CosmeticSpec("skin_sword_bellows_falchion", "Bellows Falchion", "sword_skin", "SwordSkin", "Common", ("#645A56", "#A8836B", "#E85A3A"), "<=420 tris, same hitbox", lambda: _sword_skin("bellows_falchion")),
    CosmeticSpec("skin_sword_facet_rapier", "Facet Rapier", "sword_skin", "SwordSkin", "Uncommon", ("#885D70", "#DCE6F5", "#E04A7A"), "<=420 tris, same hitbox", lambda: _sword_skin("facet_rapier")),
    CosmeticSpec("skin_sword_keystone_edge", "Keystone Edge", "sword_skin", "SwordSkin", "Rare", ("#565B72", "#C8B388", "#A45BFF"), "<=420 tris, same hitbox", lambda: _sword_skin("keystone_edge")),
    CosmeticSpec("skin_sword_oath_claymore", "Oath Ceremonial Blade", "sword_skin", "SwordSkin", "Epic", ("#A6ACBA", "#CEB882", "#B8D4FF"), "<=420 tris, same hitbox", lambda: _sword_skin("oath_claymore")),
    CosmeticSpec("skin_sword_lantern_sabre", "Lantern Sabre", "sword_skin", "SwordSkin", "Rare", ("#4A4656", "#9A8A72", "#9C78FF"), "<=420 tris, same hitbox", lambda: _sword_skin("lantern_sabre")),
)


# --------------------------- Pure-Python RGBA PNG generator ---------------------------

def _clamp_u8(v: float) -> int:
    return max(0, min(255, int(round(v))))


def _encode_png_rgba(w: int, h: int, rows: Sequence[bytes]) -> bytes:
    ch = lambda ct, d: struct.pack(">I", len(d)) + ct + d + struct.pack(">I", zlib.crc32(ct + d) & 0xFFFFFFFF)
    return b"\x89PNG\r\n\x1a\n" + ch(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)) + ch(b"IDAT", zlib.compress(b"".join(b"\x00" + r for r in rows), 6)) + ch(b"IEND", b"")


def generate_vfx_pngs() -> dict[str, bytes]:
    out: dict[str, bytes] = {}
    for spec in COSMETICS:
        cr, cg, cb = hex_to_rgb(spec.colors[2])
        if spec.category == "aura":
            size = 256; rows = []
            pat = (spec.vfx_spec or {}).get("pattern", "ember")
            for y in range(size):
                dy = (y + 0.5) / size * 2.0 - 1.0; row = bytearray()
                for x in range(size):
                    dx = (x + 0.5) / size * 2.0 - 1.0
                    d = math.hypot(dx, dy)
                    if pat == "diamond":
                        val = max(0.0, 1.0 - (abs(dx) + abs(dy)) * 1.15) ** 2
                    elif pat == "crystal":
                        ang = math.atan2(dy, dx); val = max(0.0, 1.0 - d * (1.15 + 0.25 * math.cos(ang * 6.0))) ** 2
                    elif pat == "spark":
                        ang = math.atan2(dy, dx); val = max(0.0, 1.0 - d * (1.1 + 0.38 * abs(math.sin(ang * 4.0)))) ** 2
                    elif pat == "rune":
                        ring = math.exp(-((d - 0.58) / 0.14) ** 2) * 0.7; core = max(0.0, 1.0 - d * 1.8) ** 2; val = min(1.0, ring + core)
                    else:
                        val = max(0.0, 1.0 - d * 1.12) ** 2.4
                    a = _clamp_u8(val * 235.0)
                    row.extend((_clamp_u8(cr * (0.75 + 0.4 * val)), _clamp_u8(cg * (0.75 + 0.4 * val)), _clamp_u8(cb * (0.75 + 0.4 * val)), a))
                rows.append(bytes(row))
            out[f"{spec.cosmetic_id}.png"] = _encode_png_rgba(size, size, rows)
        elif spec.category == "trail":
            w, h = 256, 64; rows = []
            st = (spec.vfx_spec or {}).get("style", "ember")
            for y in range(h):
                v = (y + 0.5) / h; dv = abs(v - 0.5) * 2.0; row = bytearray()
                for x in range(w):
                    u = (x + 0.5) / w
                    fade = (1.0 - u) ** 1.35
                    wob = 0.12 * math.sin(2.0 * math.pi * u * 3.0) if st in ("bolt", "fracture") else 0.0
                    core = max(0.0, 1.0 - abs(dv - wob) * 1.18) ** 1.6
                    a = _clamp_u8(fade * core * 220.0)
                    row.extend((cr, cg, cb, a))
                rows.append(bytes(row))
            out[f"{spec.cosmetic_id}.png"] = _encode_png_rgba(w, h, rows)
    return out


def catalog_manifest() -> dict[str, Any]:
    items = []
    for spec in COSMETICS:
        entry: dict[str, Any] = {
            "cosmeticId": spec.cosmetic_id,
            "displayName": spec.display_name,
            "category": spec.category,
            "equipSlot": spec.equip_slot,
            "earnedTier": spec.earned_tier,
            "colors": list(spec.colors),
            "containsStatBonus": False,
            "changesHitbox": False,
            "changesCombatTiming": False,
            "containsFalseSummitReveal": False,
            "earnedGameplayOnly": True,
            "mobileBudget": spec.mobile_budget,
        }
        if spec.mesh_builder is not None:
            built = spec.mesh_builder()
            if isinstance(built, dict):
                entry["pieceCount"] = len(built)
                entry["builtTriangles"] = sum(len(mb.tris) for mb in built.values())
                entry["pieces"] = sorted(built.keys())
            else:
                mn, mx = built.bounds()
                entry["pieceCount"] = 1
                entry["builtTriangles"] = len(built.tris)
                entry["bboxMinBlender"] = mn
                entry["bboxMaxBlender"] = mx
        else:
            entry["textureFile"] = f"{spec.cosmetic_id}.png"
            entry["vfxSpec"] = spec.vfx_spec
        items.append(entry)
    return {
        "batch": "COS-01",
        "ownerRequest": "#8240055042",
        "status": "OFFLINE_PASS_UNTESTED_IN_BLENDER",
        "campaignFloorCap": 100,
        "totalItems": len(items),
        "items": items,
    }


def _hex_rgba(h: str) -> tuple[float, float, float, float]:
    h = h.lstrip("#"); s = [int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]
    lin = lambda c: c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (lin(s[0]), lin(s[1]), lin(s[2]), 1.0)


def _encode_png_gray(w: int, h: int, rows: Sequence[bytes]) -> bytes:
    ch = lambda ct, d: struct.pack(">I", len(d)) + ct + d + struct.pack(">I", zlib.crc32(ct + d) & 0xFFFFFFFF)
    return b"\x89PNG\r\n\x1a\n" + ch(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 0, 0, 0, 0)) + ch(b"IDAT", zlib.compress(b"".join(b"\x00" + r for r in rows), 6)) + ch(b"IEND", b"")


def _encode_png_rgb(w: int, h: int, rows: Sequence[bytes]) -> bytes:
    ch = lambda ct, d: struct.pack(">I", len(d)) + ct + d + struct.pack(">I", zlib.crc32(ct + d) & 0xFFFFFFFF)
    return b"\x89PNG\r\n\x1a\n" + ch(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + ch(b"IDAT", zlib.compress(b"".join(b"\x00" + r for r in rows), 6)) + ch(b"IEND", b"")


def _pbr_hash2(x: int, y: int, seed: int) -> float:
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFFFF) / float(0xFFFFFF)


def _pbr_tile_noise(u: float, v: float, period: int, seed: int) -> float:
    gx, gy = u * period, v * period
    x0, y0 = int(math.floor(gx)), int(math.floor(gy))
    fx, fy = gx - x0, gy - y0
    sx, sy = fx * fx * (3.0 - 2.0 * fx), fy * fy * (3.0 - 2.0 * fy)
    x1, y1 = (x0 + 1) % period, (y0 + 1) % period
    x0, y0 = x0 % period, y0 % period
    return (
        (_pbr_hash2(x0, y0, seed) * (1.0 - sx) + _pbr_hash2(x1, y0, seed) * sx) * (1.0 - sy)
        + (_pbr_hash2(x0, y1, seed) * (1.0 - sx) + _pbr_hash2(x1, y1, seed) * sx) * sy
    )


def generate_mesh_pbr_pngs(size: int = 256, seed: int = 2026) -> dict[str, bytes]:
    """Generate 41 seamless 256x256 PBR PNGs for the 20 3D cosmetics (20 albedo, 20 roughness, 1 trim roughness)."""
    out: dict[str, bytes] = {}
    # Shared brushed-metal trim roughness (directional streaks + subtle bevel highlight)
    tr_rows: list[bytes] = []
    for y in range(size):
        v = y / float(size)
        ev = min(v, 1.0 - v)
        row = bytearray(size)
        for x in range(size):
            u = x / float(size)
            ed = min(ev, min(u, 1.0 - u))
            edge_hl = max(0.0, 1.0 - ed / 0.16) ** 2
            streak = (_pbr_tile_noise(u, v, 4, seed + 11) * 0.35 + _pbr_tile_noise(u, v * 8.0, 8, seed + 29) * 0.65) - 0.5
            row[x] = _clamp_u8(max(0.08, min(0.85, 0.30 + streak * 0.14 - edge_hl * 0.11)) * 255.0)
        tr_rows.append(bytes(row))
    out["cos01_brushed_trim_roughness.png"] = _encode_png_gray(size, size, tr_rows)

    for spec in COSMETICS:
        if spec.mesh_builder is None:
            continue
        br, bg, bb = hex_to_rgb(spec.colors[0])
        tr, tg, tb = hex_to_rgb(spec.colors[1])
        s_seed = seed + sum(ord(c) for c in spec.cosmetic_id) * 17
        g_n = 32
        macro = [[_pbr_tile_noise(ix / g_n, iy / g_n, 4, s_seed) * 0.62 + _pbr_tile_noise(ix / g_n, iy / g_n, 8, s_seed + 19) * 0.38 for ix in range(g_n)] for iy in range(g_n)]
        alb_rows: list[bytes] = []
        rgh_rows: list[bytes] = []
        is_marble = spec.cosmetic_id == "skin_armor_regent_marble"
        for y in range(size):
            v = y / float(size)
            iy0 = int(v * g_n) % g_n
            iy1 = (iy0 + 1) % g_n
            ty = (v * g_n) - int(v * g_n)
            arow = bytearray(size * 3)
            rrow = bytearray(size)
            for x in range(size):
                u = x / float(size)
                ix0 = int(u * g_n) % g_n
                ix1 = (ix0 + 1) % g_n
                tx = (u * g_n) - int(u * g_n)
                n = (macro[iy0][ix0] * (1.0 - tx) + macro[iy0][ix1] * tx) * (1.0 - ty) + (macro[iy1][ix0] * (1.0 - tx) + macro[iy1][ix1] * tx) * ty
                if spec.category == "cape":
                    # Fine woven dark-fantasy twill fabric
                    twill = math.sin(2.0 * math.pi * (u * 24.0 + v * 24.0)) * 0.5 + 0.5
                    weave = math.sin(2.0 * math.pi * (u * 24.0 - v * 24.0)) * 0.5 + 0.5
                    f_mod = 0.86 + 0.16 * n + 0.08 * (twill * 0.6 + weave * 0.4 - 0.5)
                    r, g, b = br * f_mod, bg * f_mod, bb * f_mod
                    rough = 0.78 + (n - 0.5) * 0.16 + (twill - 0.5) * 0.08
                elif spec.category in ("halo", "sword_skin"):
                    # Hammered / brushed dark metal grain
                    brush = math.sin(2.0 * math.pi * (u * 12.0 + n * 1.4)) * 0.5 + 0.5
                    edge_d = min(u, 1.0 - u, v, 1.0 - v)
                    hl = max(0.0, 1.0 - edge_d / 0.14) ** 2
                    f_mod = 0.84 + 0.22 * n + 0.07 * (brush - 0.5)
                    r, g, b = br * f_mod + hl * 16.0, bg * f_mod + hl * 16.0, bb * f_mod + hl * 16.0
                    rough = 0.34 + (n - 0.5) * 0.18 + (brush - 0.5) * 0.08 - hl * 0.10
                else:
                    # Forged armor plate with crisp seam bevels (+ sparse veins for Regent Marble)
                    bu, bv = (u * 2.0) % 1.0, (v * 2.0) % 1.0
                    edge_d = min(bu, 1.0 - bu, bv, 1.0 - bv)
                    hl = max(0.0, 1.0 - edge_d / 0.14) ** 2
                    seam = 1.0 if edge_d < 0.025 else 0.0
                    f_mod = 0.88 + 0.20 * n - seam * 0.18
                    r, g, b = br * f_mod + hl * 14.0, bg * f_mod + hl * 14.0, bb * f_mod + hl * 14.0
                    rough = 0.44 + (n - 0.5) * 0.18 + seam * 0.20 - hl * 0.10
                    if is_marble and seam == 0.0:
                        warp = math.sin(2.0 * math.pi * (u * 2.0 + v * 1.0 + n * 0.85))
                        if abs(warp) < 0.085:
                            vt = (1.0 - abs(warp) / 0.085) ** 1.5
                            r += (tr - r) * vt * 0.7
                            g += (tg - g) * vt * 0.7
                            b += (tb - b) * vt * 0.7
                            rough -= vt * 0.12
                i3 = x * 3
                arow[i3] = _clamp_u8(r)
                arow[i3 + 1] = _clamp_u8(g)
                arow[i3 + 2] = _clamp_u8(b)
                rrow[x] = _clamp_u8(max(0.08, min(0.95, rough)) * 255.0)
            alb_rows.append(bytes(arow))
            rgh_rows.append(bytes(rrow))
        out[f"{spec.cosmetic_id}_body_albedo.png"] = _encode_png_rgb(size, size, alb_rows)
        out[f"{spec.cosmetic_id}_body_roughness.png"] = _encode_png_gray(size, size, rgh_rows)
    return out


def _assign_box_uvs(bm: Any, scale: float = 0.6) -> None:
    """Deterministic tri-planar box-projected UVs based on dominant face normal axis."""
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        nx, ny, nz = abs(face.normal.x), abs(face.normal.y), abs(face.normal.z)
        for loop in face.loops:
            co = loop.vert.co
            if nx >= ny and nx >= nz:
                u, v = co.y * scale, co.z * scale
            elif ny >= nx and ny >= nz:
                u, v = co.x * scale, co.z * scale
            else:
                u, v = co.x * scale, co.y * scale
            loop[uv_layer].uv = (u, v)


def _wire_image_node(nt: Any, img_path: Path, colorspace: str) -> Any:
    img = bpy.data.images.load(str(img_path), check_existing=True)
    img.colorspace_settings.name = colorspace
    node = nt.nodes.new("ShaderNodeTexImage")
    node.image = img
    return node


def _generate_blender(out_dir: Path) -> None:
    if not IN_BLENDER:
        raise RuntimeError("Blender required for .blend/.glb export")
    tex_dir, exp_dir = out_dir / "textures", out_dir / "exports"
    tex_dir.mkdir(parents=True, exist_ok=True); exp_dir.mkdir(parents=True, exist_ok=True)
    for fn, data in generate_vfx_pngs().items():
        (tex_dir / fn).write_bytes(data)
    for fn, data in generate_mesh_pbr_pngs(256).items():
        (tex_dir / fn).write_bytes(data)
    trim_rgh_path = tex_dir / "cos01_brushed_trim_roughness.png"
    for spec in COSMETICS:
        if spec.mesh_builder is None:
            continue
        bpy.ops.wm.read_factory_settings(use_empty=True)
        mats = []
        body_alb = tex_dir / f"{spec.cosmetic_id}_body_albedo.png"
        body_rgh = tex_dir / f"{spec.cosmetic_id}_body_roughness.png"
        for idx, (lbl, met, emit) in enumerate((("body", 0.22, 0.0), ("trim", 0.82, 0.0), ("accent", 0.0, 2.2))):
            m = bpy.data.materials.new(f"{spec.cosmetic_id}_{lbl}"); m.use_nodes = True
            nt = m.node_tree
            bs = nt.nodes.get("Principled BSDF")
            bs.inputs["Base Color"].default_value = _hex_rgba(spec.colors[idx])
            bs.inputs["Metallic"].default_value = met
            if idx == 0:
                n_alb = _wire_image_node(nt, body_alb, "sRGB")
                nt.links.new(n_alb.outputs["Color"], bs.inputs["Base Color"])
                n_rgh = _wire_image_node(nt, body_rgh, "Non-Color")
                nt.links.new(n_rgh.outputs["Color"], bs.inputs["Roughness"])
            elif idx == 1:
                n_tr = _wire_image_node(nt, trim_rgh_path, "Non-Color")
                nt.links.new(n_tr.outputs["Color"], bs.inputs["Roughness"])
            if emit > 0.0:
                bs.inputs["Emission Color"].default_value = _hex_rgba(spec.colors[idx])
                bs.inputs["Emission Strength"].default_value = emit
            mats.append(m)
        col = bpy.data.collections.new(spec.cosmetic_id); bpy.context.scene.collection.children.link(col)
        built = spec.mesh_builder()
        pmap = built if isinstance(built, dict) else {spec.cosmetic_id: built}
        objs = []
        for nm, mb in pmap.items():
            bm = bmesh.new(); bv = [bm.verts.new(v) for v in mb.verts]
            for (a, b, c), mi in zip(mb.tris, mb.mat_ids):
                try:
                    f = bm.faces.new((bv[a], bv[b], bv[c])); f.material_index = mi
                except ValueError:
                    pass
            bm.normal_update()
            _assign_box_uvs(bm, scale=0.6)
            mesh = bpy.data.meshes.new(nm); bm.to_mesh(mesh); bm.free()
            for m in mats:
                mesh.materials.append(m)
            o = bpy.data.objects.new(nm, mesh); col.objects.link(o); objs.append(o)
        bpy.ops.file.pack_all()
        bpy.ops.wm.save_as_mainfile(filepath=str(exp_dir / f"{spec.cosmetic_id}.blend"))
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.export_scene.gltf(filepath=str(exp_dir / f"{spec.cosmetic_id}.glb"), export_format="GLB", use_selection=True, export_yup=True, export_apply=True)
    (out_dir / "PROPOSED_COSMETICS_CATALOG.json").write_text(json.dumps(catalog_manifest(), indent=2) + "\n", encoding="utf-8")


def main() -> None:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:]
    p = argparse.ArgumentParser()
    p.add_argument("--out-dir", default="/tmp/ascend-test/cos01_30_cosmetics")
    p.add_argument("--print-catalog-json", action="store_true")
    a = p.parse_args(argv)
    if a.print_catalog_json:
        print(json.dumps(catalog_manifest(), indent=2)); return
    _generate_blender(Path(a.out_dir))


if __name__ == "__main__":
    main()
