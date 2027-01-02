"""ART-14 — Final Ascend Cutscene Hero Pieces (EndingStage.luau Replacements).

Replaces primitive/stretched objects in src/client/Effects/EndingStage.luau with 6 dedicated
sculpted dark-fantasy hero pieces authored as a dual-mode Blender Python (bpy) script
per Joshua #8275908706:
  1. ascend_fallen_crown       (<=1,400 tris, ~2.2x2.2x1.15) — Sovereign broken gilded-iron crown
  2. ascend_descent_stairwell  (<=2,200 tris, ~16x6x20)      — Gothic stone descent portal + 6 stairs
  3. ascend_light_tread        (<=500 tris,   5.0x1.90x0.38) — Beveled stone step + pure-white inlay
  4. ascend_threshold_arch     (<=2,600 tris, ~14x4.6x20)    — Dawn threshold gothic arch + portal veil
  5. ascend_dawn_tower_exterior(<=3,200 tris, ~28x28x76)     — Uniform-scale tower w/ front lancet channel
  6. ascend_keeper_lantern     (<=750 tris,   ~2.6x2.6x4.4)  — Hex wrought-iron lantern + white crystal core

Material slots (consistent across GLBs):
  0 = AgedGildedMetal (crown) or DawnLimestone (architecture)
  1 = DarkWroughtIron
  2 = PureWhiteGlow (untextured #FFFFFF so EndingStage runtime tint colors multiply cleanly)

Textures (9 seamless 512x512 PBR maps, strict ct=0 grayscale on ALL 3 roughness PNGs):
  - ascend_stone_{albedo,roughness,normal}.png  (roughness ct=0 [192,224])
  - ascend_iron_{albedo,roughness,normal}.png   (roughness ct=0 [128,168])
  - ascend_gilded_{albedo,roughness,normal}.png (roughness ct=0 [96,140])

Offline preview & texture generation:
    python3 assets/blender/gemini/art14_ascend_cutscene_pieces.py --mode preview --out-dir /tmp/ascend-test/art14
Headless Blender 5.3.1 GLB export:
    blender --background --factory-startup --python-exit-code 1 \
      --python assets/blender/gemini/art14_ascend_cutscene_pieces.py -- --mode blender --out-dir /tmp/ascend-test/art14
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
    """Strict outward-winding closed-shell mesh builder (Blender Z-up, front = -Y, back = +Y)."""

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

    def ring_band(self, r_in: float, r_out: float, z0: float, z1: float, segs: int = 16, r_top_scale: float = 1.0, mi: int = 0) -> None:
        """Closed hollow cylindrical band (no flat disc caps)."""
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

    def ground_to_zero(self) -> None:
        mn_z = min(v[2] for v in self.verts)
        if abs(mn_z) > 1e-7:
            self.verts = [(v[0], v[1], v[2] - mn_z) for v in self.verts]

    def bounds(self) -> tuple[Vec3, Vec3]:
        return (
            (min(v[0] for v in self.verts), min(v[1] for v in self.verts), min(v[2] for v in self.verts)),
            (max(v[0] for v in self.verts), max(v[1] for v in self.verts), max(v[2] for v in self.verts)),
        )


# --------------------------- 6 Sculpted Ascend Cutscene Hero Pieces ---------------------------

def build_ascend_fallen_crown() -> MeshBuilder:
    """Close-up Sovereign's broken gilded-iron crown (~2.2W x 2.2D x 1.15H, <=1,400 tris).
    mat 0 = AgedGildedMetal, mat 1 = DarkWroughtIron, mat 2 = PureWhiteGlow (tiny crack seam gleam).
    """
    m = MeshBuilder()
    segs = 20
    # Base molding lip + main tapered circlet + inner dark brow band
    m.ring_band(0.90, 1.10, 0.00, 0.14, segs=segs, r_top_scale=0.98, mi=0)
    m.ring_band(0.90, 1.05, 0.14, 0.50, segs=segs, r_top_scale=1.03, mi=0)
    m.ring_band(0.84, 0.91, 0.10, 0.48, segs=segs, r_top_scale=1.02, mi=1)
    m.ring_band(0.93, 1.11, 0.46, 0.56, segs=segs, r_top_scale=1.00, mi=1)

    # 8 gothic crown spires (indices 2 and 3 snapped/chipped asymmetrically for the fallen sovereign look)
    spire_heights = (0.62, 0.46, 0.19, 0.24, 0.60, 0.48, 0.56, 0.44)
    spire_widths = (0.34, 0.26, 0.30, 0.24, 0.34, 0.26, 0.30, 0.26)
    for i in range(8):
        ang = math.tau * i / 8.0 + math.pi / 8.0
        ca, sa = math.cos(ang), math.sin(ang)
        r = 1.01
        sh = spire_heights[i]
        sw = spire_widths[i]
        rot = (0.0, 0.0, ang + math.pi * 0.5)
        if i in (2, 3):
            # Snapped jagged stump
            m.taper_box((r * ca, r * sa, 0.54 + sh * 0.5), (sw, 0.13, sh), tx=0.72, ty=0.80, rot=(0.12 if i == 2 else -0.10, 0.14, ang + math.pi * 0.5), mi=0)
            m.taper_box((r * ca, r * sa, 0.54 + sh + 0.015), (sw * 0.32, 0.06, 0.04), tx=0.65, ty=0.70, rot=rot, mi=2)
        else:
            # Tall pointed gothic finial with iron spine & tip bead
            m.taper_box((r * ca, r * sa, 0.54 + sh * 0.48), (sw, 0.13, sh * 0.96), tx=0.22, ty=0.65, rot=rot, mi=0)
            m.taper_box(((r + 0.05) * ca, (r + 0.05) * sa, 0.54 + sh * 0.36), (0.07, 0.09, sh * 0.68), tx=0.35, ty=0.65, rot=rot, mi=1)
            m.poly_prism((r * ca, r * sa, 0.54 + sh * 0.90), 0.055, 0.055, 0.09, segs=6, tx=0.55, ty=0.55, mi=0)

        # Recessed dark jewel bezel around circlet
        m.taper_box((1.08 * ca, 1.08 * sa, 0.31), (0.19, 0.08, 0.22), tx=0.82, ty=0.90, rot=rot, mi=1)
        m.poly_prism((1.115 * ca, 1.115 * sa, 0.26), 0.055, 0.035, 0.10, segs=6, tx=0.80, ty=0.80, rot_z=ang, mi=(2 if i == 0 else 1))

    m.ground_to_zero()
    return m


def build_ascend_descent_stairwell() -> MeshBuilder:
    """Monumental gothic stone descent portal + 6 descending steps (~16W x 6D x 20H, <=2,200 tris).
    Replaces flat 16x20x0.4 black rectangle at (0, 9, 55.4). mat 0 = DawnLimestone, mat 1 = DarkWroughtIron.
    """
    m = MeshBuilder()
    # Ground plinth & threshold sill
    m.taper_box((0.0, 0.0, 0.45), (16.4, 6.2, 0.90), tx=0.98, ty=0.98, mi=0)
    # Deep shadowed back tunnel wall & side tunnel walls (opening X in [-4.5..4.5], Y=-2.2..2.8)
    # Use recessed dark backing inside stone surround + flanking inner reveal walls
    m.taper_box((0.0, 2.55, 9.2), (10.8, 0.90, 17.6), mi=1)
    for sgn in (-1.0, 1.0):
        # Inner tunnel cheek walls bridging front frame to back shadow wall
        m.taper_box((sgn * 4.55, 0.35, 9.2), (0.65, 4.6, 17.4), mi=1)
        # Stepped outer gothic piers & pilasters
        m.taper_box((sgn * 6.3, 0.20, 9.4), (3.4, 4.8, 17.2), tx=0.94, ty=0.96, mi=0)
        m.taper_box((sgn * 7.55, -1.65, 8.2), (1.35, 1.90, 14.8), tx=0.88, ty=0.86, mi=0)
        m.taper_box((sgn * 5.05, -1.85, 8.6), (0.95, 1.35, 15.6), tx=0.92, ty=0.90, mi=1)
        # Pier capital + spire pinnacle
        m.taper_box((sgn * 6.3, 0.20, 18.35), (3.9, 5.2, 0.85), tx=1.06, ty=1.04, mi=0)
        m.taper_box((sgn * 6.3, -0.10, 19.35), (2.4, 2.6, 1.45), tx=0.36, ty=0.40, mi=0)
        # Side buttress wing steps
        m.taper_box((sgn * 7.8, 0.40, 2.8), (1.4, 3.6, 4.2), tx=0.72, ty=0.85, mi=0)

        # Wrought-iron balustrade posts & diagonal handrail flanking stairs
        for idx, (py, pz) in enumerate(((-2.15, 1.95), (-0.75, 1.48), (0.65, 1.02))):
            m.taper_box((sgn * 4.10, py, pz), (0.28, 0.28, 2.00), tx=0.85, ty=0.85, mi=1)
            m.poly_prism((sgn * 4.10, py, pz + 1.00), 0.20, 0.20, 0.24, segs=6, tx=0.50, ty=0.50, mi=1)
        m.tube([(sgn * 4.10, -2.35, 2.98), (sgn * 4.10, 0.90, 2.02)], [0.13, 0.13], segs=6, mi=1)

    # Pointed gothic arch voussoirs spanning X=-4.9..4.9, peaking smoothly near Z=18.2
    arch_pts = 11
    for i in range(arch_pts):
        tm = -1.0 + 2.0 * (i + 0.5) / arch_pts
        x = tm * 4.75
        z = 11.4 + 6.8 * (1.0 - abs(tm) ** 1.25)
        slope = -6.8 * 1.25 * (max(0.02, abs(tm)) ** 0.25) * (1.0 if tm >= 0 else -1.0) / 4.75
        ang = math.atan2(slope, 1.0)
        m.taper_box((x, -1.65, z), (1.55, 2.35, 1.55), tx=0.94, ty=0.96, rot=(0.0, -ang, 0.0), mi=(1 if i == arch_pts // 2 else 0))
        m.taper_box((x, -0.35, z + 0.55), (1.50, 2.90, 1.05), tx=0.94, ty=0.96, rot=(0.0, -ang, 0.0), mi=0)

    # Upper recessed gable tympanum closing top behind pointed arch
    m.taper_box((0.0, 1.45, 16.5), (9.4, 2.2, 4.4), tx=0.80, ty=0.95, mi=0)
    # Central iron keystone pendant
    m.taper_box((0.0, -2.42, 17.85), (1.05, 0.85, 2.05), tx=0.60, ty=0.78, mi=1)

    # 6 clearly readable descending stone treads stepping down into shadow (+Y)
    for s in range(6):
        ty = -2.20 + s * 0.78
        top_z = 1.42 - s * 0.20
        m.taper_box((0.0, ty, top_z * 0.5), (8.2, 0.82, max(0.24, top_z)), tx=0.99, ty=0.96, mi=0)
        # Iron tread nosing trim
        m.taper_box((0.0, ty - 0.38, top_z - 0.04), (8.0, 0.12, 0.09), mi=1)

    m.ground_to_zero()
    return m


def build_ascend_light_tread() -> MeshBuilder:
    """Floating radiant ascent step (5.0W x 1.90D x 0.38H, <=500 tris).
    Replaces bare Neon stair planks; mat 2 PureWhiteGlow sits flush in beveled stone cradle.
    """
    m = MeshBuilder()
    # Lower stepped stone corbel lip + main body
    m.taper_box((0.0, 0.0, 0.08), (4.60, 1.62, 0.16), tx=1.08, ty=1.10, mi=0)
    m.taper_box((0.0, 0.0, 0.24), (5.00, 1.88, 0.20), tx=0.98, ty=0.98, mi=0)
    # Beveled stone side cheeks + iron corner brackets
    for sgn in (-1.0, 1.0):
        m.taper_box((sgn * 2.38, 0.0, 0.28), (0.34, 1.90, 0.22), tx=0.84, ty=0.96, mi=0)
        for ysgn in (-1.0, 1.0):
            m.taper_box((sgn * 2.40, ysgn * 0.80, 0.25), (0.38, 0.32, 0.24), tx=0.82, ty=0.82, mi=1)
    # Front/rear wrought-iron lip rails
    for ysgn in (-1.0, 1.0):
        m.taper_box((0.0, ysgn * 0.90, 0.24), (4.62, 0.12, 0.14), mi=1)
    # Flush top untextured pure-white radiant inlay (EndingStage tints to warm dawn step)
    m.taper_box((0.0, 0.0, 0.35), (4.36, 1.56, 0.06), tx=0.99, ty=0.99, mi=2)

    m.ground_to_zero()
    return m


def build_ascend_threshold_arch() -> MeshBuilder:
    """Towering dawn threshold gothic arch (~14W x 4.6D x 20H, <=2,600 tris).
    Replaces bare Neon doorway box & stacked flat discs; mat 2 PureWhiteGlow veil fits 6.4x13 opening.
    """
    m = MeshBuilder()
    # Broad entry plinth steps
    m.taper_box((0.0, 0.0, 0.28), (14.4, 4.8, 0.56), tx=0.96, ty=0.96, mi=0)
    m.taper_box((0.0, 0.0, 0.72), (12.8, 3.9, 0.34), tx=0.98, ty=0.98, mi=0)

    # Twin sculpted gothic piers + outer stepped buttresses + soaring pinnacles
    for sgn in (-1.0, 1.0):
        m.taper_box((sgn * 4.55, 0.0, 7.6), (2.75, 3.4, 13.5), tx=0.92, ty=0.92, mi=0)
        m.taper_box((sgn * 6.05, 0.0, 5.2), (1.45, 2.7, 8.8), tx=0.78, ty=0.84, mi=0)
        m.taper_box((sgn * 6.55, 0.0, 2.8), (1.10, 2.2, 4.2), tx=0.72, ty=0.82, mi=0)
        # Front vertical iron rib + inner reveal molding
        m.taper_box((sgn * 3.35, -1.45, 7.4), (0.48, 0.65, 13.0), tx=0.92, ty=0.90, mi=1)
        m.taper_box((sgn * 3.35, 1.45, 7.4), (0.48, 0.65, 13.0), tx=0.92, ty=0.90, mi=1)
        # Pinnacle crown + spire needle
        m.taper_box((sgn * 4.55, 0.0, 14.75), (3.15, 3.7, 0.75), tx=1.08, ty=1.06, mi=0)
        m.taper_box((sgn * 4.55, 0.0, 17.5), (1.85, 1.85, 4.9), tx=0.14, ty=0.14, mi=0)
        m.taper_box((sgn * 4.55, 0.0, 15.8), (2.10, 0.35, 0.28), mi=1)

    # Pointed outer arch voussoirs (clear opening X=-3.2..3.2, Z=0.9..13.9 -> >= 6.4x13)
    arch_segs = 11
    for i in range(arch_segs):
        tm = -1.0 + 2.0 * (i + 0.5) / arch_segs
        x = tm * 4.25
        z = 11.4 + 6.8 * (1.0 - abs(tm) ** 1.25)
        ang = math.atan2(-6.8 * 1.25 * (abs(tm) ** 0.25) * (1.0 if tm >= 0 else -1.0) / 4.25, 1.0)
        m.taper_box((x, 0.0, z), (1.42, 3.15, 1.50), tx=0.94, ty=0.96, rot=(0.0, -ang, 0.0), mi=0)
        m.taper_box((x, -1.52, z - 0.12), (1.28, 0.42, 0.90), tx=0.92, ty=0.92, rot=(0.0, -ang, 0.0), mi=1)

    # Crown lancet sunburst tracery ring & radial spokes
    ring_c = (0.0, 0.0, 15.35)
    for s in range(7):
        ang = math.pi * 0.10 + (math.pi * 0.80) * s / 6.0
        px = math.cos(ang) * 2.15
        pz = ring_c[2] + math.sin(ang) * 2.15
        m.tube([(0.0, -0.35, ring_c[2] - 0.45), (px, -0.35, pz)], [0.09, 0.05], segs=5, mi=1)
    # Finial crest above crown
    m.taper_box((0.0, 0.0, 19.2), (1.15, 1.15, 2.2), tx=0.14, ty=0.14, mi=1)

    # Recessed untextured pure-white dawn portal veil matching 6.4W x 13.0H opening
    m.taper_box((0.0, 0.15, 7.39), (6.40, 0.24, 13.00), tx=0.99, ty=1.0, mi=2)

    m.ground_to_zero()
    return m


def build_ascend_dawn_tower_exterior() -> MeshBuilder:
    """Dedicated uniform-scale Dawn Tower Exterior (~28W x 28D x 76H, <=3,200 tris).
    Replaces vista_tower stretched 2.8x4.4x2.8; includes vertical front beacon channel (-Y)
    for the Stay ending's descending lantern & jagged open-sky summit matching Floor 100.
    """
    m = MeshBuilder()
    rot = math.pi / 8.0
    # Broad splayed cliffside foundation plinth
    m.poly_prism((0.0, 0.0, 0.0), 14.2, 14.2, 6.5, segs=8, tx=0.84, ty=0.84, rot_z=rot, mi=0)
    m.poly_prism((0.0, 0.0, 6.5), 11.9, 11.9, 2.2, segs=8, tx=0.92, ty=0.92, rot_z=rot, mi=1)

    # 4 receding octagonal stone tiers + carved belt courses
    tiers = (
        (8.7, 10.6, 16.5, 0.90),
        (25.2, 9.2, 16.5, 0.89),
        (41.7, 7.9, 14.5, 0.90),
        (56.2, 6.8, 12.0, 0.94),
    )
    for z0, r, h, t in tiers:
        m.poly_prism((0.0, 0.0, z0), r, r, h, segs=8, tx=t, ty=t, rot_z=rot, mi=0)
        # Belt course collar molding
        m.poly_prism((0.0, 0.0, z0 + h - 1.15), r * t * 1.07, r * t * 1.07, 1.35, segs=8, tx=1.02, ty=1.02, rot_z=rot, mi=1)

    # 8 radial gothic buttresses bracing lower/mid tiers
    for i in range(8):
        ang = math.tau * i / 8.0
        ca, sa = math.cos(ang), math.sin(ang)
        m.taper_box((ca * 10.8, sa * 10.8, 14.5), (2.2, 3.6, 22.0), tx=0.70, ty=0.60, rot=(0.0, 0.0, ang + math.pi * 0.5), mi=0)
        m.taper_box((ca * 9.0, sa * 9.0, 32.5), (1.7, 2.6, 18.0), tx=0.62, ty=0.58, rot=(0.0, 0.0, ang + math.pi * 0.5), mi=0)
        # Upper flying-buttress ribs
        m.tube([(ca * 9.4, sa * 9.4, 39.5), (ca * 7.6, sa * 7.6, 48.0), (ca * 6.5, sa * 6.5, 56.0)], [0.75, 0.55, 0.45], segs=5, mi=1)

    # Front (-Y) vertical recessed lancet beacon channel for the Stay ending descending lantern
    m.taper_box((-1.55, -8.3, 36.5), (0.95, 2.3, 52.0), tx=0.80, ty=0.72, mi=1)
    m.taper_box((1.55, -8.3, 36.5), (0.95, 2.3, 52.0), tx=0.80, ty=0.72, mi=1)
    # Recessed narrow white glowing lancet spine near summit
    m.taper_box((0.0, -7.25, 56.5), (0.95, 0.42, 16.5), tx=0.88, ty=1.0, mi=2)

    # Jagged open-sky broken-crown summit ring (matches Floor 100 ruined crown)
    m.ring_band(4.9, 6.9, 68.0, 70.6, segs=12, r_top_scale=1.03, mi=0)
    crown_h = (5.4, 3.1, 4.8, 1.9, 5.8, 2.4, 4.2, 5.1, 2.6, 4.5, 3.3, 2.1)
    for i, ch in enumerate(crown_h):
        ang = math.tau * i / len(crown_h)
        ca, sa = math.cos(ang), math.sin(ang)
        m.taper_box((ca * 6.0, sa * 6.0, 70.5 + ch * 0.5), (2.0, 1.5, ch), tx=0.35, ty=0.58, rot=(0.0, 0.0, ang + math.pi * 0.5), mi=(1 if i in (0, 4, 7) else 0))

    m.ground_to_zero()
    return m


def build_ascend_keeper_lantern() -> MeshBuilder:
    """Hexagonal wrought-iron gothic lantern cage + faceted white crystal core (~2.6x2.6x4.4, <=750 tris).
    Replaces bare 9x9x9 Neon Ball in the Stay ending. mat 1 = DarkWroughtIron, mat 2 = PureWhiteGlow.
    """
    m = MeshBuilder()
    # Bottom tapered finial drop + hex lower dish
    m.poly_prism((0.0, 0.0, 0.00), 0.16, 0.16, 0.52, segs=6, tx=2.6, ty=2.6, mi=1)
    m.poly_prism((0.0, 0.0, 0.52), 0.62, 0.62, 0.28, segs=6, tx=1.68, ty=1.68, mi=1)
    m.ring_band(0.76, 1.12, 0.80, 0.98, segs=6, r_top_scale=1.02, mi=1)

    # 6 curved gothic corner iron ribs framing open crystal core
    for i in range(6):
        ang = math.tau * i / 6.0
        ca, sa = math.cos(ang), math.sin(ang)
        m.tube(
            [
                (ca * 0.98, sa * 0.98, 0.92),
                (ca * 1.18, sa * 1.18, 1.75),
                (ca * 1.06, sa * 1.06, 2.55),
                (ca * 0.90, sa * 0.90, 2.86),
            ],
            [0.09, 0.085, 0.08, 0.09],
            segs=5,
            mi=1,
        )

    # Interior faceted pure-white crystal core (EndingStage tints to warm lantern glow)
    m.poly_prism((0.0, 0.0, 1.04), 0.42, 0.42, 0.78, segs=6, tx=1.52, ty=1.52, mi=2)
    m.poly_prism((0.0, 0.0, 1.82), 0.64, 0.64, 0.82, segs=6, tx=0.52, ty=0.52, mi=2)

    # Peaked louvered gothic hood + top neck + suspension ring
    m.ring_band(0.74, 1.14, 2.78, 2.96, segs=6, r_top_scale=0.98, mi=1)
    m.poly_prism((0.0, 0.0, 2.94), 1.24, 1.24, 0.56, segs=6, tx=0.52, ty=0.52, mi=1)
    m.poly_prism((0.0, 0.0, 3.50), 0.54, 0.54, 0.34, segs=6, tx=0.45, ty=0.45, mi=1)
    # Suspension ring built from 8-seg closed loop tube
    ring_pts = [(0.26 * math.cos(math.tau * s / 8.0), 0.0, 4.08 + 0.26 * math.sin(math.tau * s / 8.0)) for s in range(9)]
    m.tube(ring_pts[:-1] + [ring_pts[0]], [0.055] * 9, segs=5, mi=1)

    m.ground_to_zero()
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
        + 0.30 * _vnoise(u, v, base_p * 2, seed + 17)
        + 0.15 * _vnoise(u, v, base_p * 4, seed + 39)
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
    """Generate 9 seamless 512x512 PBR PNGs (ALL 3 roughness PNGs strictly ct=0 grayscale)."""
    out: dict[str, bytes] = {}
    inv = 1.0 / float(sz)

    # 1. Dawn Limestone (cool pale slate limestone, mean RGB ~114, 118, 130; roughness ct=0 [192,224])
    st_alb, st_rgh, st_h = [], [], []
    for y in range(sz):
        v = y * inv
        ar, rr = bytearray(sz * 3), bytearray(sz)
        hr = [0.0] * sz
        for x in range(sz):
            u = x * inv
            n = _fbm(u, v, 6, 101)
            # Subtle ashlar block mortar seams (calm contrast, zero harsh grid)
            bv = (v * 4.0) % 1.0
            row_id = int(v * 4.0)
            bu = ((u * 2.0) + (0.5 if row_id % 2 == 1 else 0.0)) % 1.0
            seam = 1.0 if (bv < 0.025 or bv > 0.975 or bu < 0.016 or bu > 0.984) else 0.0
            h = n * 0.85 - seam * 0.35
            hr[x] = h
            tone = 0.88 + 0.24 * n - seam * 0.14
            i = x * 3
            ar[i] = max(0, min(255, int(116 * tone)))
            ar[i + 1] = max(0, min(255, int(120 * tone)))
            ar[i + 2] = max(0, min(255, int(131 * tone)))
            rr[x] = max(192, min(224, int(198 + 20 * (1.0 - n) + seam * 10)))
        st_alb.append(bytes(ar)); st_rgh.append(bytes(rr)); st_h.append(hr)
    out["ascend_stone_albedo.png"] = _encode_png(sz, sz, 2, st_alb)
    out["ascend_stone_roughness.png"] = _encode_png(sz, sz, 0, st_rgh)
    out["ascend_stone_normal.png"] = _normal_from_height(st_h, sz, 3.8)

    # 2. Dark Wrought Iron (mean RGB ~50, 54, 63; roughness ct=0 [128,168])
    ir_alb, ir_rgh, ir_h = [], [], []
    for y in range(sz):
        v = y * inv
        ar, rr = bytearray(sz * 3), bytearray(sz)
        hr = [0.0] * sz
        for x in range(sz):
            u = x * inv
            n = _fbm(u, v, 8, 211)
            brush = _vnoise(u, v * 0.25, 16, 241)
            h = 0.65 * n + 0.35 * brush
            hr[x] = h
            tone = 0.84 + 0.30 * h
            i = x * 3
            ar[i] = max(0, min(255, int(50 * tone)))
            ar[i + 1] = max(0, min(255, int(53 * tone)))
            ar[i + 2] = max(0, min(255, int(62 * tone)))
            rr[x] = max(128, min(168, int(132 + 34 * (1.0 - h))))
        ir_alb.append(bytes(ar)); ir_rgh.append(bytes(rr)); ir_h.append(hr)
    out["ascend_iron_albedo.png"] = _encode_png(sz, sz, 2, ir_alb)
    out["ascend_iron_roughness.png"] = _encode_png(sz, sz, 0, ir_rgh)
    out["ascend_iron_normal.png"] = _normal_from_height(ir_h, sz, 2.8)

    # 3. Aged Gilded Metal (weathered warm bronze/brass ~186, 152, 94; roughness ct=0 [96,140])
    gd_alb, gd_rgh, gd_h = [], [], []
    for y in range(sz):
        v = y * inv
        ar, rr = bytearray(sz * 3), bytearray(sz)
        hr = [0.0] * sz
        for x in range(sz):
            u = x * inv
            n = _fbm(u, v, 6, 307)
            patina = _fbm(u, v, 10, 353)
            h = 0.6 * n + 0.4 * patina
            hr[x] = h
            tone = 0.86 + 0.24 * n - 0.10 * max(0.0, patina - 0.55)
            i = x * 3
            ar[i] = max(0, min(255, int(186 * tone)))
            ar[i + 1] = max(0, min(255, int(152 * tone)))
            ar[i + 2] = max(0, min(255, int(94 * tone)))
            rr[x] = max(96, min(140, int(102 + 34 * patina)))
        gd_alb.append(bytes(ar)); gd_rgh.append(bytes(rr)); gd_h.append(hr)
    out["ascend_gilded_albedo.png"] = _encode_png(sz, sz, 2, gd_alb)
    out["ascend_gilded_roughness.png"] = _encode_png(sz, sz, 0, gd_rgh)
    out["ascend_gilded_normal.png"] = _normal_from_height(gd_h, sz, 2.2)

    return out


# --------------------------- Crisp 5x5 Pixel Font (complete A-Z, 0-9, punctuation) ---------------------------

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


# --------------------------- Software Preview Renderer & 1920x1080 Sheet ---------------------------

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
        persp = cam_d / max(0.5, depth)
        return (cx_p + rx * scale_px * persp, cy_p - rz * scale_px * persp, depth)

    kd = _vnorm((0.55, -0.62, 0.58))
    fd = _vnorm((-0.58, -0.22, 0.44))
    for (a, b, c), mi in zip(tris, mat_ids):
        p0, p1, p2 = verts[a], verts[b], verts[c]
        rgb, met, em = mats[mi]
        n = _vnorm(_vcross(_vsub(p1, p0), _vsub(p2, p0)))
        ndk = max(0.0, abs(_vdot(n, kd)))
        ndf = max(0.0, abs(_vdot(n, fd)))
        ndv = abs(n[0] * (-sy) + n[1] * cy)
        rim = (1.0 - _clamp01(ndv)) ** 2.2 * 0.55
        spec = (ndk ** (9.0 if met > 0.5 else 3.5)) * (0.48 if met > 0.5 else 0.14)
        if em > 0.0:
            ef = 0.72 + 0.28 * ndk
            col = (_clamp01(rgb[0] * ef), _clamp01(rgb[1] * ef), _clamp01(rgb[2] * ef))
        else:
            lit = 0.28 + 0.72 * ndk + 0.28 * ndf
            col = (_clamp01(rgb[0] * lit + spec + rim_col[0] * rim), _clamp01(rgb[1] * lit + spec + rim_col[1] * rim), _clamp01(rgb[2] * lit + spec + rim_col[2] * rim))
        s0, s1, s2 = proj(p0), proj(p1), proj(p2)
        den = (s1[1] - s2[1]) * (s0[0] - s2[0]) + (s2[0] - s1[0]) * (s0[1] - s2[1])
        if abs(den) < 1e-6:
            continue
        inv_d = 1.0 / den
        for y in range(max(0, int(min(s0[1], s1[1], s2[1]))), min(h - 1, int(max(s0[1], s1[1], s2[1]))) + 1):
            py = y + 0.5
            for x in range(max(0, int(min(s0[0], s1[0], s2[0]))), min(w - 1, int(max(s0[0], s1[0], s2[0]))) + 1):
                px = x + 0.5
                aa = ((s1[1] - s2[1]) * (px - s2[0]) + (s2[0] - s1[0]) * (py - s2[1])) * inv_d
                bb = ((s2[1] - s0[1]) * (px - s2[0]) + (s0[0] - s2[0]) * (py - s2[1])) * inv_d
                cc = 1.0 - aa - bb
                if aa >= -1e-4 and bb >= -1e-4 and cc >= -1e-4:
                    z = aa * s0[2] + bb * s1[2] + cc * s2[2]
                    if z < zbuf[y][x]:
                        zbuf[y][x] = z
                        img[y][x] = col

    d_thr = cam_d * 0.028
    od_buf = [[0.0] * w for _ in range(h)]
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            zc = zbuf[y][x]
            if zc > 1e8: continue
            dmax = max(zbuf[y][x - 1] - zc, zbuf[y][x + 1] - zc, zbuf[y - 1][x] - zc, zbuf[y + 1][x] - zc)
            if dmax > d_thr:
                od_buf[y][x] = 0.48 if dmax > 100.0 else 0.22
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
    ("ascend_fallen_crown", "FALLEN CROWN (REPLACES STONE CROWN)", 1400, build_ascend_fallen_crown, -0.45, -0.34, "CROWN_AT"),
    ("ascend_descent_stairwell", "DESCENT STAIRWELL (REPLACES BLACK RECT)", 2200, build_ascend_descent_stairwell, -0.38, -0.22, "stairs (0,9,55.4)"),
    ("ascend_light_tread", "RADIANT LIGHT TREAD (REPLACES NEON PLANK)", 500, build_ascend_light_tread, -0.46, -0.42, "treads[1..TREADS]"),
    ("ascend_threshold_arch", "DAWN THRESHOLD ARCH (REPLACES DOOR/DISCS)", 2600, build_ascend_threshold_arch, -0.36, -0.14, "GATE/door/ring"),
    ("ascend_dawn_tower_exterior", "DAWN TOWER EXTERIOR (UNIFORM SCALE)", 3200, build_ascend_dawn_tower_exterior, -0.42, -0.14, "vista_tower"),
    ("ascend_keeper_lantern", "KEEPER LANTERN (REPLACES NEON BALL)", 750, build_ascend_keeper_lantern, -0.40, -0.16, "lamp (Stay)"),
]


def build_previews(out_dir: Path) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)
    pbr = generate_pbr_maps(512)
    tex_dir = out_dir / "textures"
    tex_dir.mkdir(exist_ok=True)
    for fn, data in pbr.items():
        (tex_dir / fn).write_bytes(data)

    W, H = 1920, 1080
    cv = [bytearray([15, 17, 24] * W) for _ in range(H)]
    _text(cv, W, H, 28, 16, "ART-14: FINAL ASCEND CUTSCENE HERO PIECES (ENDINGSTAGE.LUAU REPLACEMENTS - CT=0 ROUGHNESS)", (228, 232, 244), sc=2)

    mats_stone = [(_hex("#7C8292"), 0.08, 0.0), (_hex("#2A2E39"), 0.72, 0.0), (_hex("#F6F7FA"), 0.0, 1.0)]
    mats_crown = [(_hex("#C29E62"), 0.85, 0.0), (_hex("#3A3F4B"), 0.75, 0.0), (_hex("#F6F7FA"), 0.0, 1.0)]

    tw, th = 608, 336
    manifest_pieces: dict[str, dict] = {}
    for idx, (pid, label, budget, builder, yaw, pitch, replaces) in enumerate(PIECE_SPECS):
        mb = builder()
        mn, mx = mb.bounds()
        ctr = (0.5 * (mn[0] + mx[0]), 0.5 * (mn[1] + mx[1]), 0.5 * (mn[2] + mx[2]))
        dx, dy, dz = mx[0] - mn[0], mx[1] - mn[1], mx[2] - mn[2]
        span = max(dx, dy, dz, 1.0)
        mats = mats_crown if pid == "ascend_fallen_crown" else mats_stone
        # Fit nicely inside 608x336 card leaving subtle margin
        cam_d = max(6.0, span * 2.35)
        scale_px = min(th * 0.76, tw * 0.68) / span
        if pid == "ascend_dawn_tower_exterior":
            scale_px = th * 0.82 / max(dz, 1.0)
        elif pid == "ascend_light_tread":
            scale_px = tw * 0.62 / max(dx, 1.0)
        elif pid == "ascend_fallen_crown":
            scale_px = th * 0.62 / max(dx, dy, 1.0)

        ren = _render_mesh(mb.verts, mb.tris, mb.mat_ids, mats, tw, th, _hex("#232738"), _hex("#0F111A"), yaw=yaw, pitch=pitch, target=ctr, scale_px=scale_px, cam_d=cam_d, rim_col=_hex("#C9B496"))
        col_i, row_i = idx % 3, idx // 3
        px = 28 + col_i * 628
        py = 48 + row_i * 384
        _paste(cv, W, H, ren, px, py)
        _border(cv, W, H, px, py, px + tw, py + th, (74, 82, 102))
        _text(cv, W, H, px + 8, py + 8, label, (234, 238, 246), sc=1)
        _text(cv, W, H, px + 8, py + th + 6, f"{pid}  |  {len(mb.tris)}/{budget} TRIS  |  {dx:.1f}X{dy:.1f}X{dz:.1f} ST", (184, 194, 214), sc=1)
        _text(cv, W, H, px + 8, py + th + 18, f"MINZ={mn[2]:.4f}  |  REPLACES: {replaces}", (142, 156, 184), sc=1)

        manifest_pieces[pid] = {
            "tris": len(mb.tris),
            "budget": budget,
            "bounds": [mn, mx],
            "size": [round(dx, 3), round(dy, 3), round(dz, 3)],
            "replaces": replaces,
        }

    # Bottom PBR texture strip (9 seamless 512x512 textures)
    _text(cv, W, H, 28, 824, "SEAMLESS 512X512 PBR MAPS (ALL 3 ROUGHNESS PNGS STRICT CT=0 GRAYSCALE, PURE-WHITE UNTEXTURED GLOW SLOTS)", (222, 228, 240), sc=2)
    swatch_order = [
        ("ascend_stone_albedo.png", "STONE ALBEDO"),
        ("ascend_stone_roughness.png", "STONE RGH (CT=0)"),
        ("ascend_stone_normal.png", "STONE NORMAL"),
        ("ascend_iron_albedo.png", "IRON ALBEDO"),
        ("ascend_iron_roughness.png", "IRON RGH (CT=0)"),
        ("ascend_iron_normal.png", "IRON NORMAL"),
        ("ascend_gilded_albedo.png", "GILDED ALBEDO"),
        ("ascend_gilded_roughness.png", "GILDED RGH (CT=0)"),
        ("ascend_gilded_normal.png", "GILDED NORMAL"),
    ]
    sw_sz, gap, sx, sy = 186, 20, 28, 854
    for fn, cap in swatch_order:
        _paste_png_swatch(cv, W, H, pbr[fn], sx, sy, sw_sz, sw_sz)
        _border(cv, W, H, sx, sy, sx + sw_sz, sy + sw_sz, (76, 84, 104))
        _text(cv, W, H, sx + 4, sy + sw_sz + 8, cap, (192, 200, 218), sc=1)
        sx += sw_sz + gap

    (out_dir / "art14_ascend_pieces_sheet.png").write_bytes(_encode_png(W, H, 2, [bytes(r) for r in cv]))
    manifest = {
        "pieces": manifest_pieces,
        "textures": {fn: {"bytes": len(d), "roughnessGrayscale": fn.endswith("_roughness.png")} for fn, d in pbr.items()},
        "replacementMap": {pid: {"replaces": rep} for pid, _, _, _, _, _, rep in PIECE_SPECS},
        "containsFalseSummitReveal": False,
    }
    (out_dir / "art14_manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")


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

    mat_stone = make_mat("DawnLimestone", "ascend_stone_albedo.png", "ascend_stone_roughness.png", "ascend_stone_normal.png", 0.06, (0.45, 0.47, 0.51))
    mat_iron = make_mat("DarkWroughtIron", "ascend_iron_albedo.png", "ascend_iron_roughness.png", "ascend_iron_normal.png", 0.78, (0.20, 0.21, 0.25))
    mat_gilded = make_mat("AgedGildedMetal", "ascend_gilded_albedo.png", "ascend_gilded_roughness.png", "ascend_gilded_normal.png", 0.86, (0.73, 0.60, 0.37))
    mat_glow = make_mat("PureWhiteGlow", None, None, None, 0.0, (1.0, 1.0, 1.0), emission=1.0)

    exp_dir = out_dir / "exports"
    exp_dir.mkdir(exist_ok=True)
    for pid, _lbl, _bud, builder, _yw, _pt, _rep in PIECE_SPECS:
        mb = builder()
        mesh = bpy.data.meshes.new(pid)
        mesh.from_pydata(mb.verts, [], mb.tris)
        mesh.materials.append(mat_gilded if pid == "ascend_fallen_crown" else mat_stone)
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
                lp[uv_layer].uv = (co.y * 0.25, co.z * 0.25) if nx >= ny and nx >= nz else ((co.x * 0.25, co.z * 0.25) if ny >= nz else (co.x * 0.25, co.y * 0.25))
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
    ap.add_argument("--out-dir", default="/tmp/ascend-test/art14")
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:]
    a = ap.parse_args(argv)
    if a.mode == "preview":
        build_previews(Path(a.out_dir))
    else:
        export_blender(Path(a.out_dir))
    print(f"ART14_{a.mode.upper()}_DONE: {a.out_dir}")


if __name__ == "__main__":
    main()
