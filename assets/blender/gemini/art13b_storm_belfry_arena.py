"""ART-13B — Storm-Belfry Summit 3D Limitless Arena (Concept 2).

Builds the approved Concept 2 open-sky Limitless tower-top arena (Joshua pick, ART-13 #226)
as a single dual-mode Blender Python (bpy) script per Joshua #8275908706:
  1. belfry_combat_floor      (<=1,400 tris, flat r=45.8 deck, maxZ=0.0000, 0 obstacles r<42)
  2. belfry_parapet_ring      (<=3,600 tris, closed blind-arched balustrade r_in=44.6..46.2, H=3.50)
  3. belfry_rim_gateway       (<=1,400 tris, instanced 8x @ r=45.5, clear opening >=7.4W x 11.6H)
  4. belfry_north_bell_arch   (<=3,200 tris, monumental north Storm-Belfry arch + hanging bell)
  5. belfry_tower_drum_below  (<=2,200 tris, no-collision sheer drum Z=-36..-1.15)
  6. belfry_far_spires_highonly(<=2,400 tris, no-collision HighOnly spires + clouds r>=72)

Material slots:
  0 = BelfryFloorGranite (floor) / BelfryParapetStone (architecture)
  1 = DarkWroughtIron
  2 = PureWhiteGlow (untextured #FFFFFF so runtime tint colors multiply cleanly)

Textures (9 seamless 512x512 PBR maps, STRICT ct=0 grayscale on ALL 3 roughness PNGs):
  - belfry_floor_{albedo,roughness,normal}.png (cool dark granite, zero yellow/orange, rgh [196,226])
  - belfry_stone_{albedo,roughness,normal}.png (weathered belfry stone, rgh [198,228])
  - belfry_iron_{albedo,roughness,normal}.png  (forged storm iron, rgh [126,168])

Offline preview & texture generation:
    python3 assets/blender/gemini/art13b_storm_belfry_arena.py --mode preview --out-dir /tmp/ascend-test/art13b
Headless Blender 5.3.1 GLB export:
    blender --background --factory-startup --python-exit-code 1 \
      --python assets/blender/gemini/art13b_storm_belfry_arena.py -- --mode blender --out-dir /tmp/ascend-test/art13b
"""

from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
import struct
import sys
from typing import Sequence
import zlib

try:
    import bmesh  # type: ignore[import-not-found]
    import bpy  # type: ignore[import-not-found]
    IN_BLENDER = True
except ImportError:
    bmesh = None
    bpy = None
    IN_BLENDER = False

Vec3 = tuple[float, float, float]
Tri = tuple[int, int, int]
RGB = tuple[float, float, float]


def _vadd(a: Vec3, b: Vec3) -> Vec3: return (a[0] + b[0], a[1] + b[1], a[2] + b[2])
def _vsub(a: Vec3, b: Vec3) -> Vec3: return (a[0] - b[0], a[1] - b[1], a[2] - b[2])
def _vmul(a: Vec3, s: float) -> Vec3: return (a[0] * s, a[1] * s, a[2] * s)
def _vdot(a: Vec3, b: Vec3) -> float: return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
def _vcross(a: Vec3, b: Vec3) -> Vec3: return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])
def _vlen(a: Vec3) -> float: return math.sqrt(_vdot(a, a))
def _vnorm(a: Vec3) -> Vec3:
    ln = _vlen(a)
    return (a[0] / ln, a[1] / ln, a[2] / ln) if ln > 1e-9 else (0.0, 0.0, 1.0)
def _signed_vol(vs: Sequence[Vec3], ts: Sequence[Tri]) -> float:
    return sum(_vdot(vs[a], _vcross(vs[b], vs[c])) for a, b, c in ts) / 6.0
def _cent(pts: Sequence[Vec3]) -> Vec3:
    n = float(len(pts))
    return (sum(p[0] for p in pts) / n, sum(p[1] for p in pts) / n, sum(p[2] for p in pts) / n)
def _clamp01(x: float) -> float: return 0.0 if x <= 0.0 else (1.0 if x >= 1.0 else x)
def _u8(x: float) -> int: return max(0, min(255, int(round(x * 255.0))))
def _hex(h: str) -> RGB:
    h = h.lstrip("#")
    return (int(h[0:2], 16) / 255.0, int(h[2:4], 16) / 255.0, int(h[4:6], 16) / 255.0)
def _rot(pt: Vec3, rx: float, ry: float, rz: float) -> Vec3:
    x, y, z = pt
    cx, sx = math.cos(rx), math.sin(rx); y, z = y * cx - z * sx, y * sx + z * cx
    cy, sy = math.cos(ry), math.sin(ry); x, z = x * cy + z * sy, -x * sy + z * cy
    cz, sz = math.cos(rz), math.sin(rz); x, y = x * cz - y * sz, x * sz + y * cz
    return (x, y, z)


class MeshBuilder:
    """Strict outward-winding closed-shell mesh builder (Blender Z-up, front = -Y, north = +Y)."""

    def __init__(self) -> None:
        self.verts: list[Vec3] = []
        self.tris: list[Tri] = []
        self.mat_ids: list[int] = []
        self.shell_ranges: list[tuple[int, int]] = []

    def add_shell(self, sv: list[Vec3], st: list[Tri], mi: int = 0) -> None:
        if _signed_vol(sv, st) < 0.0:
            st = [(a, c, b) for a, b, c in st]
        base = len(self.verts)
        ts = len(self.tris)
        self.verts.extend(sv)
        for a, b, c in st:
            self.tris.append((base + a, base + b, base + c))
            self.mat_ids.append(mi)
        self.shell_ranges.append((ts, len(self.tris)))

    def loft(self, rings: Sequence[Sequence[Vec3]], mi: int = 0) -> None:
        nr, ns = len(rings), len(rings[0])
        sv = [p for r in rings for p in r]
        st: list[Tri] = []
        for ri in range(nr - 1):
            a0, b0 = ri * ns, (ri + 1) * ns
            for si in range(ns):
                sn = (si + 1) % ns
                st.append((a0 + si, a0 + sn, b0 + sn))
                st.append((a0 + si, b0 + sn, b0 + si))
        c0 = len(sv); sv.append(_cent(rings[0]))
        for si in range(ns): st.append((c0, (si + 1) % ns, si))
        c1 = len(sv); sv.append(_cent(rings[-1])); b0 = (nr - 1) * ns
        for si in range(ns): st.append((c1, b0 + si, b0 + (si + 1) % ns))
        self.add_shell(sv, st, mi)

    def poly_prism(self, c: Vec3, rx: float, ry: float, h: float, segs: int = 8, tx: float = 1.0, ty: float = 1.0, rot_z: float = 0.0, mi: int = 0) -> None:
        bot = [_vadd(c, (rx * math.cos(rot_z + math.tau * i / segs), ry * math.sin(rot_z + math.tau * i / segs), 0.0)) for i in range(segs)]
        top = [_vadd(c, (rx * tx * math.cos(rot_z + math.tau * i / segs), ry * ty * math.sin(rot_z + math.tau * i / segs), h)) for i in range(segs)]
        self.loft([bot, top], mi)

    def taper_box(self, c: Vec3, sz: Vec3, tx: float = 1.0, ty: float = 1.0, rot: Vec3 = (0.0, 0.0, 0.0), mi: int = 0) -> None:
        hx, hy, hz = sz[0] * 0.5, sz[1] * 0.5, sz[2] * 0.5
        bot = [_vadd(c, _rot(p, *rot)) for p in ((-hx, -hy, -hz), (hx, -hy, -hz), (hx, hy, -hz), (-hx, hy, -hz))]
        top = [_vadd(c, _rot(p, *rot)) for p in ((-hx * tx, -hy * ty, hz), (hx * tx, -hy * ty, hz), (hx * tx, hy * ty, hz), (-hx * tx, hy * ty, hz))]
        self.loft([bot, top], mi)

    def tube(self, pts: Sequence[Vec3], radii: Sequence[float], segs: int = 6, mi: int = 0) -> None:
        n = len(pts)
        tangs = [_vnorm(_vsub(pts[1], pts[0]) if i == 0 else (_vsub(pts[-1], pts[-2]) if i == n - 1 else _vsub(pts[i + 1], pts[i - 1]))) for i in range(n)]
        u = _vnorm(_vcross(tangs[0], (0.0, 0.0, 1.0) if abs(tangs[0][2]) < 0.9 else (1.0, 0.0, 0.0)))
        v = _vnorm(_vcross(tangs[0], u))
        rings = []
        for i in range(n):
            if i > 0:
                ti = tangs[i]
                proj = _vsub(u, _vmul(ti, _vdot(u, ti)))
                u = _vnorm(_vcross(ti, (1.0, 0.0, 0.0) if abs(ti[0]) < 0.9 else (0.0, 1.0, 0.0))) if _vlen(proj) < 1e-6 else _vnorm(proj)
                v = _vnorm(_vcross(ti, u))
            r = radii[i]
            rings.append([_vadd(pts[i], _vadd(_vmul(u, r * math.cos(math.tau * s / segs)), _vmul(v, r * math.sin(math.tau * s / segs)))) for s in range(segs)])
        self.loft(rings, mi)

    def ring_band(self, r_in: float, r_out: float, z0: float, z1: float, segs: int = 32, r_top_scale: float = 1.0, mi: int = 0) -> None:
        ri0, ro0, ri1, ro1 = r_in, r_out, r_in * r_top_scale, r_out * r_top_scale
        sv: list[Vec3] = []
        for s in range(segs):
            a = math.tau * s / segs
            ca, sa = math.cos(a), math.sin(a)
            sv.extend([(ri0 * ca, ri0 * sa, z0), (ro0 * ca, ro0 * sa, z0), (ro1 * ca, ro1 * sa, z1), (ri1 * ca, ri1 * sa, z1)])
        st: list[Tri] = []
        for s in range(segs):
            sn = (s + 1) % segs
            b0, b1 = s * 4, sn * 4
            for k in range(4):
                kn = (k + 1) % 4
                st.append((b0 + k, b0 + kn, b1 + kn))
                st.append((b0 + k, b1 + kn, b1 + k))
        self.add_shell(sv, st, mi)

    def append_transformed(self, other: "MeshBuilder", offset: Vec3 = (0.0, 0.0, 0.0), rot_z: float = 0.0) -> None:
        cz, sz = math.cos(rot_z), math.sin(rot_z)
        base = len(self.verts)
        for x, y, z in other.verts:
            self.verts.append((x * cz - y * sz + offset[0], x * sz + y * cz + offset[1], z + offset[2]))
        for (a, b, c), mi in zip(other.tris, other.mat_ids):
            self.tris.append((base + a, base + b, base + c))
            self.mat_ids.append(mi)

    def bounds(self) -> tuple[Vec3, Vec3]:
        return (
            (min(v[0] for v in self.verts), min(v[1] for v in self.verts), min(v[2] for v in self.verts)),
            (max(v[0] for v in self.verts), max(v[1] for v in self.verts), max(v[2] for v in self.verts)),
        )


# --------------------------- 6 Modular Storm-Belfry Summit Pieces ---------------------------

def build_belfry_combat_floor() -> MeshBuilder:
    """Flat circular combat disk (r=45.8, top strictly Z=0.0000, zero obstacles inside r<42)."""
    m = MeshBuilder()
    # Main flat fighting slab (-0.95 .. 0.0000)
    m.poly_prism((0.0, 0.0, -0.95), 45.8, 45.8, 0.95, segs=32, tx=1.0, ty=1.0, mi=0)
    # Lower overhanging rim cornice strictly below Z=-0.20 (outside r=45.5)
    m.ring_band(43.2, 46.6, -1.20, -0.25, segs=32, r_top_scale=0.99, mi=1)
    return m


def build_belfry_parapet_ring() -> MeshBuilder:
    """Closed low blind-arched stone balustrade (r_in=44.6, r_out=46.2, Z=0.0..3.50, 0 fall gaps)."""
    m = MeshBuilder()
    # Continuous closed lower plinth & continuous top coping rail (zero gaps around 360 deg)
    m.ring_band(44.6, 46.2, 0.00, 0.78, segs=32, mi=0)
    m.ring_band(44.7, 46.1, 0.78, 3.05, segs=32, mi=0)
    m.ring_band(44.5, 46.3, 3.05, 3.50, segs=32, mi=0)
    # Inner wrought-iron trim band
    m.ring_band(44.45, 44.68, 2.86, 3.04, segs=32, mi=1)
    # 32 radial stone pilasters + decorative blind-arch finials
    for i in range(32):
        ang = math.tau * i / 32.0
        ca, sa = math.cos(ang), math.sin(ang)
        m.taper_box((ca * 45.4, sa * 45.4, 1.92), (0.86, 1.88, 2.38), tx=0.90, ty=0.96, rot=(0.0, 0.0, ang + math.pi * 0.5), mi=0)
        # Subtle recessed outer iron stud every other bay
        if i % 2 == 0:
            m.taper_box((ca * 46.26, sa * 46.26, 2.05), (0.36, 0.24, 1.15), rot=(0.0, 0.0, ang + math.pi * 0.5), mi=1)
    return m


def build_belfry_rim_gateway() -> MeshBuilder:
    """Slender dark-iron ribbed arched roof-gate portico (instanced 8x @ r=45.5).
    Strictly verified clear opening >= 7.4W x 11.6H: ZERO vertices in |X|<3.65 and 0.05<Z<11.5!
    """
    m = MeshBuilder()
    for sgn in (-1.0, 1.0):
        # Outer stepped stone piers (inner edge X = +-3.90)
        m.taper_box((sgn * 4.65, 0.0, 0.45), (1.50, 2.55, 0.90), tx=0.96, ty=0.96, mi=0)
        m.taper_box((sgn * 4.60, 0.0, 6.20), (1.36, 2.15, 10.60), tx=0.94, ty=0.94, mi=0)
        m.taper_box((sgn * 4.60, 0.0, 11.85), (1.68, 2.45, 0.72), tx=1.06, ty=1.04, mi=0)
        # Slender flanking gothic spire pinnacle
        m.taper_box((sgn * 4.60, 0.0, 13.95), (1.05, 1.05, 3.55), tx=0.16, ty=0.16, mi=1)
        # Folded iron gate grille wing strictly outside |X| >= 3.85 and Z >= 0.0
        m.taper_box((sgn * 4.10, -1.15, 4.45), (0.18, 1.55, 8.60), rot=(0.0, 0.0, sgn * 0.22), mi=1)
        m.taper_box((sgn * 4.12, -1.75, 4.45), (0.24, 0.24, 8.85), mi=1)

    # Pointed dark-iron gothic arch ribs starting strictly ABOVE Z=11.85
    arch_segs = 11
    for i in range(arch_segs):
        tm = -1.0 + 2.0 * (i + 0.5) / arch_segs
        x = tm * 4.55
        z = 11.95 + 4.35 * (1.0 - abs(tm) ** 1.25)
        slope = -4.35 * 1.25 * (max(0.02, abs(tm)) ** 0.25) * (1.0 if tm >= 0 else -1.0) / 4.55
        ang = math.atan2(slope, 1.0)
        m.taper_box((x, 0.0, z), (1.18, 1.42, 0.86), rot=(0.0, -ang, 0.0), mi=1)
        m.taper_box((x, -0.78, z + 0.14), (0.98, 0.32, 0.56), rot=(0.0, -ang, 0.0), mi=0)

    # Crown crest finial + subtle pure-white untextured beacon diamond
    m.taper_box((0.0, 0.0, 16.95), (0.52, 0.52, 1.65), tx=0.18, ty=0.18, mi=1)
    m.poly_prism((0.0, -0.58, 16.05), 0.28, 0.18, 0.56, segs=4, tx=0.72, ty=0.72, mi=2)
    return m


def build_belfry_north_bell_arch() -> MeshBuilder:
    """Monumental open-sky gothic Storm-Belfry Arch & Hanging Cast-Iron Bell (~20W x 7D x 28.5H).
    Placed behind north gate 0 at (0, +49.5, 0) Blender / (0, 0, -49.5) Roblox.
    """
    m = MeshBuilder()
    # Continuous stepped foundation plinth (minZ = 0.0000)
    m.taper_box((-7.8, 0.0, 0.65), (5.8, 6.8, 1.30), tx=0.94, ty=0.94, mi=0)
    m.taper_box((7.8, 0.0, 0.65), (5.8, 6.8, 1.30), tx=0.94, ty=0.94, mi=0)

    for sgn in (-1.0, 1.0):
        # Twin stepped buttressed stone piers
        m.taper_box((sgn * 7.8, 0.0, 10.6), (4.2, 5.2, 18.8), tx=0.90, ty=0.90, mi=0)
        m.taper_box((sgn * 9.85, 0.0, 7.6), (2.0, 3.8, 12.8), tx=0.74, ty=0.80, mi=0)
        m.taper_box((sgn * 10.7, 0.0, 4.0), (1.4, 2.8, 5.6), tx=0.68, ty=0.80, mi=0)
        # Vertical dark-iron corner ribs
        m.taper_box((sgn * 5.75, -2.1, 10.2), (0.62, 0.80, 18.0), mi=1)
        m.taper_box((sgn * 5.75, 2.1, 10.2), (0.62, 0.80, 18.0), mi=1)
        # Pier capitals & soaring pinnacle spires
        m.taper_box((sgn * 7.8, 0.0, 20.4), (4.8, 5.6, 1.05), tx=1.08, ty=1.06, mi=0)
        m.taper_box((sgn * 7.8, 0.0, 24.4), (2.55, 2.55, 7.2), tx=0.14, ty=0.14, mi=0)
        m.taper_box((sgn * 7.8, 0.0, 22.8), (2.95, 0.45, 0.45), mi=1)

    # Soaring pointed gothic belfry arch (peak ~Z=28.4)
    arch_segs = 13
    for i in range(arch_segs):
        tm = -1.0 + 2.0 * (i + 0.5) / arch_segs
        x = tm * 7.75
        z = 19.6 + 8.1 * (1.0 - abs(tm) ** 1.25)
        slope = -8.1 * 1.25 * (max(0.02, abs(tm)) ** 0.25) * (1.0 if tm >= 0 else -1.0) / 7.75
        ang = math.atan2(slope, 1.0)
        m.taper_box((x, 0.0, z), (2.05, 4.15, 2.15), tx=0.94, ty=0.96, rot=(0.0, -ang, 0.0), mi=(1 if i == arch_segs // 2 else 0))
        m.taper_box((x, -2.12, z - 0.15), (1.72, 0.52, 1.25), rot=(0.0, -ang, 0.0), mi=1)

    # Central iron cross-finial crowning the Storm-Belfry arch
    m.taper_box((0.0, 0.0, 29.8), (0.85, 0.85, 3.6), tx=0.22, ty=0.22, mi=1)
    m.taper_box((0.0, 0.0, 30.1), (2.6, 0.48, 0.48), mi=1)

    # Heavy iron-banded yoke beam spanning Z=20.6
    m.taper_box((0.0, 0.0, 20.6), (12.6, 1.45, 1.25), mi=1)
    m.taper_box((0.0, 0.0, 21.3), (3.8, 1.85, 0.72), tx=0.80, ty=0.88, mi=1)

    # Sculpted flared cast-iron Storm Bell suspended cleanly at Z=13.5..20.2
    bell_rings = []
    bell_profile = (
        (13.55, 2.85),
        (14.15, 2.48),
        (15.20, 2.02),
        (16.80, 1.72),
        (18.50, 1.46),
        (19.55, 1.05),
        (20.05, 0.62),
    )
    segs = 14
    for bz, br in bell_profile:
        bell_rings.append([(br * math.cos(math.tau * s / segs), br * math.sin(math.tau * s / segs), bz) for s in range(segs)])
    m.loft(bell_rings, mi=1)
    # Clapper rod & bulb
    m.taper_box((0.0, 0.0, 13.05), (0.38, 0.38, 1.45), mi=1)
    m.poly_prism((0.0, 0.0, 12.15), 0.56, 0.56, 0.68, segs=8, tx=0.72, ty=0.72, mi=1)
    # Subtle pure-white bell-rim accent ring
    m.ring_band(2.86, 2.98, 13.72, 13.98, segs=14, mi=2)
    return m


def build_belfry_tower_drum_below() -> MeshBuilder:
    """Sheer cylindrical/16-sided gothic tower masonry drum (collision=false, maxZ <= -1.0)."""
    m = MeshBuilder()
    # Main tower shaft directly underneath the summit disk (Z=-36.0..-1.18)
    m.poly_prism((0.0, 0.0, -36.0), 43.4, 43.4, 34.82, segs=16, tx=1.03, ty=1.03, mi=0)
    # Stepped upper corbel collar right under the deck
    m.ring_band(42.0, 46.2, -3.6, -1.18, segs=16, r_top_scale=1.02, mi=0)
    m.ring_band(41.8, 45.4, -12.5, -10.8, segs=16, mi=1)
    # 16 vertical stone buttress ribs + corbel brackets
    for i in range(16):
        ang = math.tau * i / 16.0
        ca, sa = math.cos(ang), math.sin(ang)
        m.taper_box((ca * 44.6, sa * 44.6, -19.0), (2.4, 3.2, 33.8), tx=0.88, ty=1.12, rot=(0.0, 0.0, ang + math.pi * 0.5), mi=0)
        m.taper_box((ca * 45.9, sa * 45.9, -2.55), (2.1, 2.6, 2.6), tx=1.22, ty=1.30, rot=(0.0, 0.0, ang + math.pi * 0.5), mi=1)
    return m


def build_belfry_far_spires_highonly() -> MeshBuilder:
    """8 distant dark ruined sister spires + cloud slabs (HighOnly, no collision, ALL verts r>=72)."""
    m = MeshBuilder()
    spire_data = (
        (0.0, 88.0, -38.0, 4.8, 42.0),
        (45.0, 96.0, -40.0, 5.6, 52.0),
        (90.0, 90.0, -36.0, 4.4, 34.0),
        (135.0, 102.0, -42.0, 6.0, 46.0),
        (180.0, 92.0, -38.0, 5.0, 38.0),
        (225.0, 98.0, -40.0, 5.4, 48.0),
        (270.0, 89.0, -36.0, 4.5, 36.0),
        (315.0, 97.0, -39.0, 5.5, 49.0),
    )
    for deg, dist, z0, rad, h in spire_data:
        ang = math.radians(deg + 22.5)
        cx, cy = math.sin(ang) * dist, math.cos(ang) * dist
        # Keep spire radius modest so every vertex strictly satisfies r >= 72
        m.poly_prism((cx, cy, z0), rad, rad, h, segs=6, tx=0.58, ty=0.58, mi=0)
        m.poly_prism((cx, cy, z0 + h), rad * 0.62, rad * 0.62, 11.0, segs=6, tx=0.14, ty=0.14, mi=1)
        # Layered cloud-shelf slab ringing horizon at r >= 82
        cang = math.radians(deg)
        ccx, ccy = math.sin(cang) * 98.0, math.cos(cang) * 98.0
        m.taper_box((ccx, ccy, -18.0 + (int(deg) % 3) * 4.5), (16.0, 9.0, 3.2), tx=0.84, ty=0.82, rot=(0.0, 0.0, -cang), mi=0)
    return m


# --------------------------- Pure-Python Seamless PBR Maps (STRICT ct=0 grayscale roughness!) ---------------------------

def _hash2(ix: int, iy: int, seed: int) -> float:
    n = (ix * 374761393 + iy * 668265263 + seed * 2147483647) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFFFF) / float(0xFFFFFF)


def _vnoise(u: float, v: float, period: int, seed: int) -> float:
    x, y = u * period, v * period
    ix, iy = int(math.floor(x)), int(math.floor(y))
    fx, fy = x - ix, y - iy
    sx, sy = fx * fx * (3.0 - 2.0 * fx), fy * fy * (3.0 - 2.0 * fy)
    a = _hash2(ix % period, iy % period, seed)
    b = _hash2((ix + 1) % period, iy % period, seed)
    c = _hash2(ix % period, (iy + 1) % period, seed)
    d = _hash2((ix + 1) % period, (iy + 1) % period, seed)
    return (a + (b - a) * sx) + ((c + (d - c) * sx) - (a + (b - a) * sx)) * sy


def _fbm(u: float, v: float, base_p: int, seed: int) -> float:
    return (
        0.55 * _vnoise(u, v, base_p, seed)
        + 0.30 * _vnoise(u, v, base_p * 2, seed + 19)
        + 0.15 * _vnoise(u, v, base_p * 4, seed + 41)
    )


def _encode_png(w: int, h: int, color_type: int, rows: list[bytes]) -> bytes:
    ch = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    return (
        b"\x89PNG\r\n\x1a\n"
        + ch(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, color_type, 0, 0, 0))
        + ch(b"IDAT", zlib.compress(b"".join(b"\x00" + r for r in rows), 6))
        + ch(b"IEND", b"")
    )


def _normal_from_height(hf: list[list[float]], sz: int, strength: float) -> bytes:
    rows: list[bytes] = []
    for y in range(sz):
        row = bytearray(sz * 3)
        ym, yp = (y - 1) % sz, (y + 1) % sz
        for x in range(sz):
            xm, xp = (x - 1) % sz, (x + 1) % sz
            dx = (hf[y][xp] - hf[y][xm]) * strength
            dy = (hf[yp][x] - hf[ym][x]) * strength
            nx, ny, nz = _vnorm((-dx, -dy, 1.0))
            i = x * 3
            row[i], row[i + 1], row[i + 2] = _u8(nx * 0.5 + 0.5), _u8(ny * 0.5 + 0.5), _u8(nz * 0.5 + 0.5)
        rows.append(bytes(row))
    return _encode_png(sz, sz, 2, rows)


def generate_pbr_maps(sz: int = 512) -> dict[str, bytes]:
    """Generate 9 seamless 512x512 PBR PNGs (ALL 3 roughness strictly ct=0 grayscale, cool floor)."""
    out: dict[str, bytes] = {}
    inv = 1.0 / float(sz)

    # 1. Belfry Floor Granite (cool dark slate/obsidian — ZERO yellow/orange: R-B negative!)
    fl_alb, fl_rgh, fl_h = [], [], []
    for y in range(sz):
        v = y * inv
        ar, rr = bytearray(sz * 3), bytearray(sz)
        hr = [0.0] * sz
        for x in range(sz):
            u = x * inv
            n = _fbm(u, v, 6, 401)
            bv, rid = (v * 4.0) % 1.0, int(v * 4.0)
            bu = ((u * 4.0) + (0.5 if rid % 2 == 1 else 0.0)) % 1.0
            seam = 1.0 if (bv < 0.022 or bv > 0.978 or bu < 0.022 or bu > 0.978) else 0.0
            h = n * 0.85 - seam * 0.30
            hr[x] = h
            tone = 0.88 + 0.24 * n - seam * 0.16
            i = x * 3
            ar[i] = max(0, min(255, int(66 * tone)))
            ar[i + 1] = max(0, min(255, int(71 * tone)))
            ar[i + 2] = max(0, min(255, int(84 * tone)))
            rr[x] = max(196, min(226, int(202 + 18 * (1.0 - n) + seam * 8)))
        fl_alb.append(bytes(ar)); fl_rgh.append(bytes(rr)); fl_h.append(hr)
    out["belfry_floor_albedo.png"] = _encode_png(sz, sz, 2, fl_alb)
    out["belfry_floor_roughness.png"] = _encode_png(sz, sz, 0, fl_rgh)
    out["belfry_floor_normal.png"] = _normal_from_height(fl_h, sz, 3.6)

    # 2. Belfry Stone (weathered cool storm ashlar mean RGB ~98, 103, 115; roughness ct=0 [198,228])
    st_alb, st_rgh, st_h = [], [], []
    for y in range(sz):
        v = y * inv
        ar, rr = bytearray(sz * 3), bytearray(sz)
        hr = [0.0] * sz
        for x in range(sz):
            u = x * inv
            n = _fbm(u, v, 6, 509)
            bv, rid = (v * 4.0) % 1.0, int(v * 4.0)
            bu = ((u * 2.0) + (0.5 if rid % 2 == 1 else 0.0)) % 1.0
            seam = 1.0 if (bv < 0.025 or bv > 0.975 or bu < 0.016 or bu > 0.984) else 0.0
            h = n * 0.85 - seam * 0.35
            hr[x] = h
            tone = 0.88 + 0.24 * n - seam * 0.14
            i = x * 3
            ar[i] = max(0, min(255, int(98 * tone)))
            ar[i + 1] = max(0, min(255, int(103 * tone)))
            ar[i + 2] = max(0, min(255, int(116 * tone)))
            rr[x] = max(198, min(228, int(204 + 18 * (1.0 - n) + seam * 8)))
        st_alb.append(bytes(ar)); st_rgh.append(bytes(rr)); st_h.append(hr)
    out["belfry_stone_albedo.png"] = _encode_png(sz, sz, 2, st_alb)
    out["belfry_stone_roughness.png"] = _encode_png(sz, sz, 0, st_rgh)
    out["belfry_stone_normal.png"] = _normal_from_height(st_h, sz, 3.8)

    # 3. Dark Storm-Iron (mean RGB ~48, 52, 62; roughness ct=0 [126,168])
    ir_alb, ir_rgh, ir_h = [], [], []
    for y in range(sz):
        v = y * inv
        ar, rr = bytearray(sz * 3), bytearray(sz)
        hr = [0.0] * sz
        for x in range(sz):
            u = x * inv
            n = _fbm(u, v, 8, 613)
            brush = _vnoise(u, v * 0.25, 16, 631)
            h = 0.65 * n + 0.35 * brush
            hr[x] = h
            tone = 0.84 + 0.30 * h
            i = x * 3
            ar[i] = max(0, min(255, int(48 * tone)))
            ar[i + 1] = max(0, min(255, int(52 * tone)))
            ar[i + 2] = max(0, min(255, int(62 * tone)))
            rr[x] = max(126, min(168, int(130 + 34 * (1.0 - h))))
        ir_alb.append(bytes(ar)); ir_rgh.append(bytes(rr)); ir_h.append(hr)
    out["belfry_iron_albedo.png"] = _encode_png(sz, sz, 2, ir_alb)
    out["belfry_iron_roughness.png"] = _encode_png(sz, sz, 0, ir_rgh)
    out["belfry_iron_normal.png"] = _normal_from_height(ir_h, sz, 2.8)

    return out


# --------------------------- Crisp 5x5 Pixel Font ---------------------------

FONT_5X5 = {
    "A": ("01110", "10001", "11111", "10001", "10001"),
    "B": ("11110", "10001", "11110", "10001", "11110"),
    "C": ("01111", "10000", "10000", "10000", "01111"),
    "D": ("11110", "10001", "10001", "10001", "11110"),
    "E": ("11111", "10000", "11110", "10000", "11111"),
    "F": ("11111", "10000", "11110", "10000", "10000"),
    "G": ("01111", "10000", "10111", "10001", "01111"),
    "H": ("10001", "10001", "11111", "10001", "10001"),
    "I": ("11111", "00100", "00100", "00100", "11111"),
    "J": ("00111", "00010", "00010", "10010", "01100"),
    "K": ("10001", "10010", "11100", "10010", "10001"),
    "L": ("10000", "10000", "10000", "10000", "11111"),
    "M": ("10001", "11011", "10101", "10001", "10001"),
    "N": ("10001", "11001", "10101", "10011", "10001"),
    "O": ("01110", "10001", "10001", "10001", "01110"),
    "P": ("11110", "10001", "11110", "10000", "10000"),
    "Q": ("01110", "10001", "10101", "10010", "01101"),
    "R": ("11110", "10001", "11110", "10010", "10001"),
    "S": ("01111", "10000", "01110", "00001", "11110"),
    "T": ("11111", "00100", "00100", "00100", "00100"),
    "U": ("10001", "10001", "10001", "10001", "01110"),
    "V": ("10001", "10001", "10001", "01010", "00100"),
    "W": ("10001", "10001", "10101", "11011", "10001"),
    "X": ("10001", "01010", "00100", "01010", "10001"),
    "Y": ("10001", "01010", "00100", "00100", "00100"),
    "Z": ("11111", "00010", "00100", "01000", "11111"),
    "0": ("01110", "10011", "10101", "11001", "01110"),
    "1": ("00100", "01100", "00100", "00100", "01110"),
    "2": ("11110", "00001", "01110", "10000", "11111"),
    "3": ("11110", "00001", "01110", "00001", "11110"),
    "4": ("10001", "10001", "11111", "00001", "00001"),
    "5": ("11111", "10000", "11110", "00001", "11110"),
    "6": ("01110", "10000", "11110", "10001", "01110"),
    "7": ("11111", "00001", "00010", "00100", "00100"),
    "8": ("01110", "10001", "01110", "10001", "01110"),
    "9": ("01110", "10001", "01111", "00001", "01110"),
    ":": ("00000", "00100", "00000", "00100", "00000"),
    "-": ("00000", "00000", "11111", "00000", "00000"),
    "_": ("00000", "00000", "00000", "00000", "11111"),
    "+": ("00000", "00100", "01110", "00100", "00000"),
    "=": ("00000", "11111", "00000", "11111", "00000"),
    ".": ("00000", "00000", "00000", "00000", "00100"),
    ",": ("00000", "00000", "00000", "00100", "01000"),
    "(": ("00010", "00100", "00100", "00100", "00010"),
    ")": ("01000", "00100", "00100", "00100", "01000"),
    ">": ("10000", "01000", "00100", "01000", "10000"),
    "<": ("00001", "00010", "00100", "00010", "00001"),
    "/": ("00001", "00010", "00100", "01000", "10000"),
    "&": ("01100", "10010", "01100", "10010", "01101"),
    "|": ("00100", "00100", "00100", "00100", "00100"),
    " ": ("00000", "00000", "00000", "00000", "00000"),
}


def _rect(cv: list[bytearray], w: int, h: int, x0: int, y0: int, x1: int, y1: int, rgb: tuple[int, int, int]) -> None:
    for y in range(max(0, y0), min(h, y1)):
        row = cv[y]
        for x in range(max(0, x0), min(w, x1)):
            i = x * 3
            row[i], row[i + 1], row[i + 2] = rgb


def _border(cv: list[bytearray], w: int, h: int, x0: int, y0: int, x1: int, y1: int, rgb: tuple[int, int, int]) -> None:
    _rect(cv, w, h, x0, y0, x1, y0 + 1, rgb)
    _rect(cv, w, h, x0, y1 - 1, x1, y1, rgb)
    _rect(cv, w, h, x0, y0, x0 + 1, y1, rgb)
    _rect(cv, w, h, x1 - 1, y0, x1, y1, rgb)


def _text(cv: list[bytearray], w: int, h: int, x: int, y: int, txt: str, rgb: tuple[int, int, int], sc: int = 2) -> None:
    cx = x
    for ch in txt.upper():
        g = FONT_5X5.get(ch, FONT_5X5[" "])
        for ry, row in enumerate(g):
            for rx, bit in enumerate(row):
                if bit == "1":
                    _rect(cv, w, h, cx + rx * sc, y + ry * sc, cx + (rx + 1) * sc, y + (ry + 1) * sc, rgb)
        cx += 6 * sc


# --------------------------- Software Preview Renderer ---------------------------

def _render_mesh(
    verts: Sequence[Vec3],
    tris: Sequence[Tri],
    mat_ids: Sequence[int],
    mats: Sequence[tuple[RGB, float, float]],
    w: int,
    h: int,
    bg_c: RGB,
    bg_e: RGB,
    yaw: float,
    pitch: float,
    target: Vec3,
    scale_px: float,
    cam_d: float,
    rim_col: RGB,
) -> list[list[RGB]]:
    zbuf = [[1e9] * w for _ in range(h)]
    img: list[list[RGB]] = [[bg_e] * w for _ in range(h)]
    cx_p, cy_p = w * 0.5, h * 0.5
    inv_r = 2.0 / min(w, h)
    for y in range(h):
        dy = (y - cy_p) * inv_r
        row = img[y]
        for x in range(w):
            dx = (x - cx_p) * inv_r
            t = _clamp01(math.hypot(dx, dy) / 1.1) ** 1.35
            row[x] = (bg_c[0] + (bg_e[0] - bg_c[0]) * t, bg_c[1] + (bg_e[1] - bg_c[1]) * t, bg_c[2] + (bg_e[2] - bg_c[2]) * t)

    cy, sy = math.cos(yaw), math.sin(yaw)
    cp, sp = math.cos(pitch), math.sin(pitch)

    def proj(p: Vec3) -> tuple[float, float, float]:
        dx, dy, dz = p[0] - target[0], p[1] - target[1], p[2] - target[2]
        rx = dx * cy - dy * sy
        ry = dx * sy + dy * cy
        rz = dz * cp - ry * sp
        depth = dz * sp + ry * cp + cam_d
        if depth < 1.0:
            return (cx_p, cy_p, -1.0)
        persp = cam_d / depth
        return (cx_p + rx * scale_px * persp, cy_p - rz * scale_px * persp, depth)

    kd = _vnorm((0.55, -0.62, 0.58))
    fd = _vnorm((-0.58, -0.22, 0.44))
    for (a, b, c), mi in zip(tris, mat_ids):
        p0, p1, p2 = verts[a], verts[b], verts[c]
        s0, s1, s2 = proj(p0), proj(p1), proj(p2)
        if s0[2] < 0.0 or s1[2] < 0.0 or s2[2] < 0.0:
            continue
        rgb, met, em = mats[mi]
        n = _vnorm(_vcross(_vsub(p1, p0), _vsub(p2, p0)))
        ndk = max(0.0, abs(_vdot(n, kd)))
        ndf = max(0.0, abs(_vdot(n, fd)))
        ndv = abs(n[0] * (-sy) + n[1] * cy)
        rim = (1.0 - _clamp01(ndv)) ** 2.2 * 0.45 * (1.0 - abs(n[2]) * 0.85)
        spec = (ndk ** (9.0 if met > 0.5 else 3.5)) * (0.48 if met > 0.5 else 0.14)
        if em > 0.0:
            ef = 0.72 + 0.28 * ndk
            col = (_clamp01(rgb[0] * ef), _clamp01(rgb[1] * ef), _clamp01(rgb[2] * ef))
        else:
            lit = 0.28 + 0.72 * ndk + 0.28 * ndf
            col = (_clamp01(rgb[0] * lit + spec + rim_col[0] * rim), _clamp01(rgb[1] * lit + spec + rim_col[1] * rim), _clamp01(rgb[2] * lit + spec + rim_col[2] * rim))
        den = (s1[1] - s2[1]) * (s0[0] - s2[0]) + (s2[0] - s1[0]) * (s0[1] - s2[1])
        if abs(den) < 1e-6:
            continue
        inv_d = 1.0 / den
        x0 = max(0, int(min(s0[0], s1[0], s2[0])))
        x1 = min(w - 1, int(max(s0[0], s1[0], s2[0])))
        y0 = max(0, int(min(s0[1], s1[1], s2[1])))
        y1 = min(h - 1, int(max(s0[1], s1[1], s2[1])))
        for y in range(y0, y1 + 1):
            py = y + 0.5
            for x in range(x0, x1 + 1):
                px = x + 0.5
                aa = ((s1[1] - s2[1]) * (px - s2[0]) + (s2[0] - s1[0]) * (py - s2[1])) * inv_d
                bb = ((s2[1] - s0[1]) * (px - s2[0]) + (s0[0] - s2[0]) * (py - s2[1])) * inv_d
                cc = 1.0 - aa - bb
                if aa >= -1e-4 and bb >= -1e-4 and cc >= -1e-4:
                    z = aa * s0[2] + bb * s1[2] + cc * s2[2]
                    if z < zbuf[y][x]:
                        zbuf[y][x] = z
                        img[y][x] = col

    d_thr = cam_d * 0.025
    od_buf = [[0.0] * w for _ in range(h)]
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            zc = zbuf[y][x]
            if zc > 1e8: continue
            dmax = max(zbuf[y][x - 1] - zc, zbuf[y][x + 1] - zc, zbuf[y - 1][x] - zc, zbuf[y + 1][x] - zc)
            if dmax > d_thr:
                od_buf[y][x] = 0.44 if dmax > 100.0 else 0.20
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            od = od_buf[y][x]
            if od > 0.0:
                f = 1.0 - od
                r, g, b = img[y][x]
                img[y][x] = (r * f, g * f, b * f)
    return img


def _paste(cv: list[bytearray], cw: int, ch: int, img: list[list[RGB]], dx: int, dy: int) -> None:
    ih, iw = len(img), len(img[0])
    for oy in range(ih):
        y = dy + oy
        if not (0 <= y < ch): continue
        row = cv[y]
        for ox in range(iw):
            x = dx + ox
            if not (0 <= x < cw): continue
            r, g, b = img[oy][ox]
            i = x * 3
            row[i], row[i + 1], row[i + 2] = _u8(r), _u8(g), _u8(b)


def _decode_png_bytes(data: bytes) -> tuple[int, int, int, list[bytes]]:
    pos, w, h, ct_col, idat = 8, 0, 0, -1, bytearray()
    while pos < len(data):
        ln = struct.unpack_from(">I", data, pos)[0]
        ct, pl = data[pos + 4 : pos + 8], data[pos + 8 : pos + 8 + ln]
        pos += 12 + ln
        if ct == b"IHDR": w, h, _bd, ct_col = struct.unpack_from(">IIBB", pl)
        elif ct == b"IDAT": idat.extend(pl)
        elif ct == b"IEND": break
    bpp = {0: 1, 2: 3, 6: 4}[ct_col]
    raw = zlib.decompress(bytes(idat))
    rows = [raw[y * (1 + w * bpp) + 1 : (y + 1) * (1 + w * bpp)] for y in range(h)]
    return w, h, bpp, rows


def _paste_png_swatch(cv: list[bytearray], cw: int, ch: int, data: bytes, dx: int, dy: int, tw: int, th: int) -> None:
    sw, sh, sbpp, srows = _decode_png_bytes(data)
    for oy in range(th):
        y = dy + oy
        if not (0 <= y < ch): continue
        sy = min(sh - 1, int((oy + 0.5) * sh / th))
        sr, dr = srows[sy], cv[y]
        for ox in range(tw):
            x = dx + ox
            if not (0 <= x < cw): continue
            sx = min(sw - 1, int((ox + 0.5) * sw / tw))
            di = x * 3
            if sbpp == 1:
                g = sr[sx]
                dr[di], dr[di + 1], dr[di + 2] = g, g, g
            else:
                si = sx * sbpp
                dr[di], dr[di + 1], dr[di + 2] = sr[si], sr[si + 1], sr[si + 2]


PIECE_SPECS = [
    ("belfry_combat_floor", 1400, build_belfry_combat_floor, True, False),
    ("belfry_parapet_ring", 3600, build_belfry_parapet_ring, True, False),
    ("belfry_rim_gateway", 1400, build_belfry_rim_gateway, True, False),
    ("belfry_north_bell_arch", 3200, build_belfry_north_bell_arch, True, False),
    ("belfry_tower_drum_below", 2200, build_belfry_tower_drum_below, False, False),
    ("belfry_far_spires_highonly", 2400, build_belfry_far_spires_highonly, False, True),
]


def _assemble_summit(built: dict[str, MeshBuilder]) -> MeshBuilder:
    asm = MeshBuilder()
    asm.append_transformed(built["belfry_combat_floor"])
    asm.append_transformed(built["belfry_parapet_ring"])
    asm.append_transformed(built["belfry_tower_drum_below"])
    gw = built["belfry_rim_gateway"]
    for i in range(8):
        deg = i * 45.0
        ang = math.radians(deg)
        # Roblox (sin*r, 0, -cos*r) == Blender (sin*r, cos*r, 0), facing inward
        gx, gy = 45.5 * math.sin(ang), 45.5 * math.cos(ang)
        asm.append_transformed(gw, offset=(gx, gy, 0.0), rot_z=-ang)
    asm.append_transformed(built["belfry_north_bell_arch"], offset=(0.0, 49.5, 0.0), rot_z=0.0)
    return asm


def build_previews(out_dir: Path) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)
    pbr = generate_pbr_maps(512)
    tex_dir = out_dir / "textures"
    tex_dir.mkdir(exist_ok=True)
    for fn, data in pbr.items():
        (tex_dir / fn).write_bytes(data)

    built: dict[str, MeshBuilder] = {}
    manifest_pieces: dict[str, dict] = {}
    for pid, budget, builder, collision, high_only in PIECE_SPECS:
        mb = builder()
        built[pid] = mb
        mn, mx = mb.bounds()
        manifest_pieces[pid] = {
            "tris": len(mb.tris),
            "budget": budget,
            "bounds": [mn, mx],
            "size": [round(mx[0] - mn[0], 3), round(mx[1] - mn[1], 3), round(mx[2] - mn[2], 3)],
            "collision": collision,
            "highOnly": high_only,
        }

    asm = _assemble_summit(built)
    mats_floor = [(_hex("#404654"), 0.06, 0.0), (_hex("#2F3542"), 0.72, 0.0), (_hex("#F6F8FF"), 0.0, 1.0)]
    mats_arch = [(_hex("#5B6170"), 0.08, 0.0), (_hex("#282C36"), 0.75, 0.0), (_hex("#F6F8FF"), 0.0, 1.0)]

    W, H = 1920, 1080
    cv = [bytearray([15, 17, 24] * W) for _ in range(H)]
    _text(cv, W, H, 28, 16, "ART-13B: STORM-BELFRY SUMMIT (CONCEPT 2) - 3D LIMITLESS ARENA & CT=0 PBR MAPS", (228, 232, 244), sc=2)

    tw, th = 608, 336
    # 1. Assembled Summit Overhead 3/4
    cards = [
        ("1: ASSEMBLED SUMMIT - OVERHEAD 3/4", asm, mats_arch, -0.58, -0.58, (0.0, 0.0, 2.0), 3.35, 155.0, "R=42 CLEAR | 8 GATES | CLOSED PARAPET"),
        ("2: PLAYER PERSPECTIVE (INSIDE DISK, NORTH)", asm, mats_arch, 0.0, -0.04, (0.0, 32.0, 11.5), 11.0, 44.0, "NORTH STORM-BELFRY BELL ARCH ON -Z"),
        ("3: NORTH STORM-BELFRY ARCH & BELL", built["belfry_north_bell_arch"], mats_arch, -0.34, -0.14, (0.0, 0.0, 15.6), 9.2, 72.0, f"{len(built['belfry_north_bell_arch'].tris)}/3200 TRIS | Y=49.5 BEHIND GATE 0"),
        ("4: IRON RIM GATEWAY (7.7W X 11.8H CLEAR)", built["belfry_rim_gateway"], mats_arch, -0.32, -0.12, (0.0, 0.0, 8.8), 14.5, 42.0, f"{len(built['belfry_rim_gateway'].tris)}/1400 TRIS | INSTANCED 8X @ R=45.5"),
        ("5: PARAPET RING & BELOW TOWER DRUM", _assemble_drum_parapet(built), mats_floor, -0.45, -0.42, (0.0, 0.0, -14.0), 2.55, 165.0, f"PARAPET {len(built['belfry_parapet_ring'].tris)} + DRUM {len(built['belfry_tower_drum_below'].tris)} TRIS"),
        ("6: FAR SPIRES & CLOUDS (HIGHONLY, NO COLL)", built["belfry_far_spires_highonly"], mats_arch, -0.42, -0.38, (0.0, 0.0, -10.0), 1.38, 285.0, f"{len(built['belfry_far_spires_highonly'].tris)}/2400 TRIS | ALL VERTS R>=72"),
    ]
    for idx, (title, mb, mats, yaw, pitch, tgt, sc_px, cd, sub) in enumerate(cards):
        ren = _render_mesh(mb.verts, mb.tris, mb.mat_ids, mats, tw, th, _hex("#272C40"), _hex("#0F111A"), yaw=yaw, pitch=pitch, target=tgt, scale_px=sc_px, cam_d=cd, rim_col=_hex("#A8BFE2"))
        px = 28 + (idx % 3) * 628
        py = 48 + (idx // 3) * 384
        _paste(cv, W, H, ren, px, py)
        _border(cv, W, H, px, py, px + tw, py + th, (74, 82, 102))
        _text(cv, W, H, px + 8, py + 8, title, (234, 238, 246), sc=1)
        _text(cv, W, H, px + 8, py + th + 8, sub, (176, 188, 212), sc=1)

    _text(cv, W, H, 28, 824, "SEAMLESS 512X512 PBR MAPS (COOL FLOOR ZERO YELLOW/ORANGE, STRICT CT=0 GRAYSCALE ROUGHNESS)", (222, 228, 240), sc=2)
    swatch_order = [
        ("belfry_floor_albedo.png", "FLOOR ALBEDO"),
        ("belfry_floor_roughness.png", "FLOOR RGH (CT=0)"),
        ("belfry_floor_normal.png", "FLOOR NORMAL"),
        ("belfry_stone_albedo.png", "STONE ALBEDO"),
        ("belfry_stone_roughness.png", "STONE RGH (CT=0)"),
        ("belfry_stone_normal.png", "STONE NORMAL"),
        ("belfry_iron_albedo.png", "IRON ALBEDO"),
        ("belfry_iron_roughness.png", "IRON RGH (CT=0)"),
        ("belfry_iron_normal.png", "IRON NORMAL"),
    ]
    sw_sz, gap, sx, sy = 186, 20, 28, 854
    for fn, cap in swatch_order:
        _paste_png_swatch(cv, W, H, pbr[fn], sx, sy, sw_sz, sw_sz)
        _border(cv, W, H, sx, sy, sx + sw_sz, sy + sw_sz, (76, 84, 104))
        _text(cv, W, H, sx + 4, sy + sw_sz + 8, cap, (192, 200, 218), sc=1)
        sx += sw_sz + gap

    (out_dir / "art13b_storm_belfry_sheet.png").write_bytes(_encode_png(W, H, 2, [bytes(r) for r in cv]))

    layout = {
        "concept": "Concept 2 — Storm-Belfry Summit",
        "arenaSpec": {
            "clearFightRadius": 42.0,
            "spawnRingRadius": 38.0,
            "gatewayRingRadius": 45.5,
            "gatewayMinWidth": 7.4,
            "gatewayMinHeight": 11.6,
            "parapetHeight": 3.5,
            "parapetClosed": True,
            "northLandmarkAnchor": [0.0, 0.0, -49.5],
            "gateways": [
                {
                    "index": i,
                    "angleDeg": i * 45.0,
                    "spawn": [round(38.0 * math.sin(math.radians(i * 45.0)), 3), 0.0, round(-38.0 * math.cos(math.radians(i * 45.0)), 3)],
                    "gate": [round(45.5 * math.sin(math.radians(i * 45.0)), 3), 0.0, round(-45.5 * math.cos(math.radians(i * 45.0)), 3)],
                    "asset": "belfry_rim_gateway",
                }
                for i in range(8)
            ],
            "waveAtmosphereRef": "docs/art/gemini/art13_wave_atmosphere.json",
            "floorYellowOrOrangeWarnings": False,
            "containsFalseSummitReveal": False,
        },
    }
    manifest = {
        "concept": "Concept 2 — Storm-Belfry Summit",
        "pieces": manifest_pieces,
        "textures": {fn: {"bytes": len(d), "roughnessGrayscale": fn.endswith("_roughness.png")} for fn, d in pbr.items()},
        "containsFalseSummitReveal": False,
    }
    (out_dir / "art13b_layout.json").write_text(json.dumps(layout, indent=2) + "\n", encoding="utf-8")
    (out_dir / "art13b_manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")


def _assemble_drum_parapet(built: dict[str, MeshBuilder]) -> MeshBuilder:
    asm = MeshBuilder()
    asm.append_transformed(built["belfry_combat_floor"])
    asm.append_transformed(built["belfry_parapet_ring"])
    asm.append_transformed(built["belfry_tower_drum_below"])
    return asm


# --------------------------- Headless Blender 5.3.1 GLB Exporter (Joshua #8275908706) ---------------------------

def export_blender(out_dir: Path) -> None:
    if not IN_BLENDER:
        raise RuntimeError("Run --mode blender inside Blender 5.3.1")
    out_dir.mkdir(parents=True, exist_ok=True)
    tex_dir = out_dir / "textures"
    tex_dir.mkdir(exist_ok=True)
    for fn, data in generate_pbr_maps(512).items():
        (tex_dir / fn).write_bytes(data)

    bpy.ops.wm.read_factory_settings(use_empty=True)

    def make_mat(name: str, alb_fn: str | None, rgh_fn: str | None, nrm_fn: str | None, metallic: float, base_col: RGB, emission: float = 0.0) -> object:
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        nt = mat.node_tree
        bsdf = nt.nodes.get("Principled BSDF")
        bsdf.inputs["Metallic"].default_value = metallic
        if alb_fn:
            img = bpy.data.images.load(str(tex_dir / alb_fn), check_existing=True)
            img.colorspace_settings.name = "sRGB"
            tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = img
            nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        else:
            bsdf.inputs["Base Color"].default_value = (base_col[0], base_col[1], base_col[2], 1.0)
        if rgh_fn:
            img = bpy.data.images.load(str(tex_dir / rgh_fn), check_existing=True)
            img.colorspace_settings.name = "Non-Color"
            tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = img
            nt.links.new(tex.outputs["Color"], bsdf.inputs["Roughness"])
        if nrm_fn:
            img = bpy.data.images.load(str(tex_dir / nrm_fn), check_existing=True)
            img.colorspace_settings.name = "Non-Color"
            tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = img
            nm = nt.nodes.new("ShaderNodeNormalMap"); nm.inputs["Strength"].default_value = 0.85
            nt.links.new(tex.outputs["Color"], nm.inputs["Color"])
            nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
        if emission > 0.0 and "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (1.0, 1.0, 1.0, 1.0)
            bsdf.inputs["Emission Strength"].default_value = emission
        return mat

    mat_floor = make_mat("BelfryFloorGranite", "belfry_floor_albedo.png", "belfry_floor_roughness.png", "belfry_floor_normal.png", 0.06, (0.26, 0.28, 0.33))
    mat_stone = make_mat("BelfryParapetStone", "belfry_stone_albedo.png", "belfry_stone_roughness.png", "belfry_stone_normal.png", 0.06, (0.38, 0.40, 0.45))
    mat_iron = make_mat("DarkWroughtIron", "belfry_iron_albedo.png", "belfry_iron_roughness.png", "belfry_iron_normal.png", 0.78, (0.19, 0.20, 0.24))
    mat_glow = make_mat("PureWhiteGlow", None, None, None, 0.0, (1.0, 1.0, 1.0), emission=1.0)

    exp_dir = out_dir / "exports"
    exp_dir.mkdir(exist_ok=True)
    for pid, _bud, builder, _col, _ho in PIECE_SPECS:
        mb = builder()
        mesh = bpy.data.meshes.new(pid)
        mesh.from_pydata(mb.verts, [], mb.tris)
        mesh.materials.append(mat_floor if pid == "belfry_combat_floor" else mat_stone)
        mesh.materials.append(mat_iron)
        mesh.materials.append(mat_glow)
        bm = bmesh.new()
        bm.from_mesh(mesh)
        uv_layer = bm.loops.layers.uv.verify()
        for f, mi in zip(bm.faces, mb.mat_ids):
            f.material_index = mi
            nx, ny, nz = abs(f.normal.x), abs(f.normal.y), abs(f.normal.z)
            for lp in f.loops:
                co = lp.vert.co
                uv_s = 0.08 if pid == "belfry_combat_floor" else 0.18
                lp[uv_layer].uv = (co.y * uv_s, co.z * uv_s) if nx >= ny and nx >= nz else ((co.x * uv_s, co.z * uv_s) if ny >= nz else (co.x * uv_s, co.y * uv_s))
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new(pid, mesh)
        bpy.context.collection.objects.link(obj)
        bpy.ops.file.pack_all()
        bpy.ops.export_scene.gltf(filepath=str(exp_dir / f"{pid}.glb"), export_format="GLB", export_yup=True)
        bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.meshes.remove(mesh)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--mode", choices=("preview", "blender"), default="preview")
    ap.add_argument("--out-dir", default="/tmp/ascend-test/art13b")
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:]
    a = ap.parse_args(argv)
    if a.mode == "preview":
        build_previews(Path(a.out_dir))
    else:
        export_blender(Path(a.out_dir))
    print(f"ART13B_{a.mode.upper()}_DONE: {a.out_dir}")


if __name__ == "__main__":
    main()
