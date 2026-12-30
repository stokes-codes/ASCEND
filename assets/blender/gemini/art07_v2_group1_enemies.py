"""ART-07 V2 Group 1 — Sculpted Blender 5.3.1 generator for SootCleaver, BrazierAcolyte, GrateBulwark & SlagSower.

Rebuilds the first four Forgotten Depths (F6-F25) monsters whose attack rules already exist in DepthsTuning.luau,
matching the approved Hero Silhouette V2 style (PR #171 @ 75d60c8):
  - Pure-Python indexed triangle-mesh sculptural IR (tapered lofts, parallel-transport tubes, hollow vessels,
    alternating 3D oval chain links, carved blades/shields/yokes, tattered cloth flaps, bent articulated limbs).
  - Unmistakable black-outline silhouette, one big visual idea per monster, distinct stance, zero plain boxes.
  - Exact builtTriangles <= 3,500 per monster & exact vertex bounds match Blender 5.3.1 output 1-to-1.
  - Every closed sub-shell passes signed-volume outward winding normalization (0 inside-out faces, 0 degens).
  - Exact preserved part names, parent map, pivots & untextured #FFFFFF glow parts from #126, #161 & #162.
  - Lighter readable seamless organic PBR textures (mean sRGB luma >= 65, std >= 8.0, zero 2px grids).
  - Verified Blender handedness: faces -Y (turns 180 deg Y in-game to face -Z), so
    Blender LeftArm (X < 0) = game RightArm, Blender RightArm (X > 0) = game LeftArm.
  - Zero .luau, zero animation clips, zero yellow/gold tells, zero use_auto_smooth, zero recalc_face_normals.

Offline check (plain Python 3, no Blender needed):
    python3 assets/blender/gemini/validate_art07_v2_group1.py
    python3 assets/blender/gemini/art07_v2_group1_enemies.py --enemy all --print-blockout-json

Headless Blender 5.3.1 build:
    blender --background --factory-startup --python-exit-code 1 \\
      --python assets/blender/gemini/art07_v2_group1_enemies.py -- \\
      --enemy all --out-dir /tmp/ascend-test/art07_v2_group1 --seed 2026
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


DEFAULT_ENEMIES = ("soot_cleaver", "brazier_acolyte", "grate_bulwark", "slag_sower")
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
    """Accumulates guaranteed-outward closed triangle shells (each tagged with mat_idx)."""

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
        assert all(len(r) == ns for r in rings), f"loft ring segment mismatch: {[len(r) for r in rings]}"
        sv: list[Vec3] = []
        st: list[Tri] = []
        for r in rings:
            sv.extend(r)
        for ri in range(nr - 1):
            a0 = ri * ns
            b0 = (ri + 1) * ns
            for si in range(ns):
                sn = (si + 1) % ns
                v00, v01 = a0 + si, a0 + sn
                v10, v11 = b0 + si, b0 + sn
                st.append((v00, v01, v11))
                st.append((v00, v11, v10))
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

    def hollow_revolve(self, outer_rings: Sequence[Sequence[Vec3]], inner_rings: Sequence[Sequence[Vec3]], mat_idx: int = 0) -> None:
        combined: list[Sequence[Vec3]] = list(outer_rings) + list(reversed(inner_rings))
        self.loft(combined, mat_idx=mat_idx, cap_start=True, cap_end=True)

    def tube(
        self,
        pts: Sequence[Vec3],
        radii: Sequence[float],
        segs: int = 8,
        mat_idx: int = 0,
        scale_xy: tuple[float, float] = (1.0, 1.0),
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
                px = r * scale_xy[0] * math.cos(ang)
                py = r * scale_xy[1] * math.sin(ang)
                ring.append(_vadd(pts[i], _vadd(_vmul(u, px), _vmul(v, py))))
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
        major_segs: int = 10,
        minor_segs: int = 5,
        rot: Vec3 = (0.0, 0.0, 0.0),
        mat_idx: int = 0,
    ) -> None:
        pts: list[Vec3] = []
        for i in range(major_segs):
            ang = (2.0 * math.pi * i) / major_segs
            lp = (major_r * math.cos(ang), major_r * math.sin(ang), 0.0)
            pts.append(_vadd(center, _rot_xyz(lp, rot[0], rot[1], rot[2])))
        self.tube(pts, [minor_r] * major_segs, segs=minor_segs, mat_idx=mat_idx, closed=True)

    def oval_link(
        self,
        center: Vec3,
        length: float,
        width: float,
        tube_r: float,
        rot: Vec3 = (0.0, 0.0, 0.0),
        mat_idx: int = 0,
    ) -> None:
        n = 8
        pts: list[Vec3] = []
        for i in range(n):
            ang = (2.0 * math.pi * i) / n
            lp = (width * 0.5 * math.cos(ang), 0.0, length * 0.5 * math.sin(ang))
            pts.append(_vadd(center, _rot_xyz(lp, rot[0], rot[1], rot[2])))
        self.tube(pts, [tube_r] * n, segs=4, mat_idx=mat_idx, closed=True)

    def chain(self, p0: Vec3, p1: Vec3, links: int, width: float = 0.22, tube_r: float = 0.048, mat_idx: int = 1) -> None:
        delta = _vsub(p1, p0)
        total = _vlen(delta)
        step = total / max(links, 1)
        link_len = step * 1.38
        d = _vnorm(delta)
        pitch = math.asin(max(-1.0, min(1.0, -d[1])))
        roll = math.atan2(d[0], max(abs(d[2]), 1e-6)) if d[2] >= 0 else math.atan2(d[0], d[2])
        for i in range(links):
            t = (i + 0.5) / links
            c = _vadd(p0, _vmul(delta, t))
            yaw = 0.0 if (i % 2 == 0) else (math.pi * 0.5)
            self.oval_link(c, link_len, width, tube_r, rot=(pitch, roll, yaw), mat_idx=mat_idx)

    def spike(self, base: Vec3, tip: Vec3, radius: float, segs: int = 5, mat_idx: int = 1) -> None:
        mid = _vadd(_vmul(base, 0.55), _vmul(tip, 0.45))
        self.tube([base, mid, tip], [radius, radius * 0.52, max(0.015, radius * 0.12)], segs=segs, mat_idx=mat_idx)

    def taper_box(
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

    def prism_extrude_x(self, profile_yz: Sequence[tuple[float, float]], x0: float, x1: float, mat_idx: int = 0) -> None:
        """Extrudes a convex/star-shaped 2D (y, z) polygon along X from x0 to x1 (guaranteed outward)."""
        r0 = [(x0, y, z) for y, z in profile_yz]
        r1 = [(x1, y, z) for y, z in profile_yz]
        self.loft([r0, r1], mat_idx=mat_idx, cap_start=True, cap_end=True)

    def ground_shift_z(self, dz: float) -> None:
        self.verts = [(v[0], v[1], v[2] + dz) for v in self.verts]

    def bounds(self) -> tuple[list[float], list[float]]:
        mn = [round(min(v[i] for v in self.verts), 4) for i in range(3)]
        mx = [round(max(v[i] for v in self.verts), 4) for i in range(3)]
        return mn, mx


def blender_to_roblox_vec(v: Sequence[float]) -> list[float]:
    return [round(float(v[0]), 4), round(float(v[2]), 4), round(float(-v[1]), 4)]


def compute_weld_offset_roblox(bbox_min_b: Sequence[float], bbox_max_b: Sequence[float], pivot_b: Sequence[float]) -> list[float]:
    center_b = [(bbox_min_b[i] + bbox_max_b[i]) * 0.5 for i in range(3)]
    delta_b = [center_b[i] - pivot_b[i] for i in range(3)]
    return blender_to_roblox_vec(delta_b)


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


# --------------------------- 1. SootCleaver V2 (Heavy Hunched Butcher) ---------------------------

def _build_soot_cleaver() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}

    # Torso: TRUE FORWARD-HUNCHED butcher bend (hips Y=+0.28 curving hard forward to neck Y=-0.56!)
    t = MeshBuilder()
    t.loft([
        _make_ring((0.0, 0.28, 1.98), 0.78, 0.54, 8),
        _make_ring((0.0, 0.14, 2.55), 0.88, 0.62, 8),
        _make_ring((0.0, -0.08, 3.25), 1.06, 0.74, 8, rot=(0.18, 0.0, 0.0)),
        _make_ring((0.0, -0.32, 3.92), 1.24, 0.84, 8, rot=(0.30, 0.0, 0.0), mod=lambda a: 1.0 + 0.08 * math.sin(a * 2.0)),
        _make_ring((0.0, -0.50, 4.44), 1.08, 0.76, 8, rot=(0.38, 0.0, 0.0)),
        _make_ring((0.0, -0.60, 4.74), 0.62, 0.50, 8, rot=(0.42, 0.0, 0.0)),
    ], mat_idx=0)
    # Prominent hunched scapular hump + tilted iron collar band
    t.loft([
        _make_ring((0.0, 0.34, 3.55), 0.78, 0.36, 7),
        _make_ring((0.0, 0.44, 4.28), 0.88, 0.48, 7),
        _make_ring((0.0, 0.14, 4.86), 0.66, 0.36, 7),
    ], mat_idx=0)
    t.torus((0.0, -0.56, 4.66), 0.64, 0.11, major_segs=10, minor_segs=4, rot=(0.44, 0.0, 0.0), mat_idx=1)
    # Dorsal meat-hook rack studs (curved silhouette ridge down the back)
    for idx, (hx, hz) in enumerate(((-0.34, 4.52), (0.0, 4.68), (0.34, 4.52))):
        t.tube([
            (hx, 0.52, hz - 0.12),
            (hx, 0.86, hz + 0.14),
            (hx, 0.94, hz - 0.18),
            (hx, 0.82, hz - 0.36),
        ], [0.065, 0.055, 0.042, 0.022], segs=5, mat_idx=1)
    # Riveted butcher belt & front buckle + iron hook ring
    t.torus((0.0, 0.04, 2.52), 0.89, 0.12, major_segs=10, minor_segs=4, mat_idx=1)
    t.taper_box((0.0, -0.78, 2.52), (0.46, 0.18, 0.36), mat_idx=1)
    t.torus((0.68, -0.58, 2.30), 0.20, 0.045, major_segs=8, minor_segs=4, rot=(1.35, 0.0, 0.5), mat_idx=1)
    # Crossed chest harness framing glowing hearth core
    for sgn in (-1.0, 1.0):
        t.tube([
            (sgn * 0.62, -0.56, 4.46),
            (sgn * 0.42, -0.76, 3.85),
            (sgn * 0.38, -0.74, 3.05),
            (sgn * 0.48, -0.68, 2.54),
        ], [0.075, 0.07, 0.068, 0.072], segs=5, mat_idx=1)
    # Torn slaughter apron flaps front & back (organic scalloped curve)
    for fx, ang_z, dz in ((-0.46, 0.14, 0.0), (0.0, 0.0, -0.14), (0.46, -0.14, 0.04)):
        t.loft([
            _make_ring((fx, -0.66, 2.48), 0.26, 0.09, 6, rot=(0.0, 0.0, ang_z)),
            _make_ring((fx * 1.08, -0.78, 1.88), 0.28, 0.08, 6, rot=(0.08, 0.0, ang_z)),
            _make_ring((fx * 1.15, -0.84, 1.24 + dz), 0.20, 0.06, 6, rot=(0.12, 0.0, ang_z)),
        ], mat_idx=0)
    for fx in (-0.36, 0.36):
        t.loft([
            _make_ring((fx, 0.62, 2.42), 0.28, 0.08, 6),
            _make_ring((fx * 1.12, 0.78, 1.62), 0.22, 0.06, 6),
        ], mat_idx=0)
    out["Torso"] = t

    # Chest: off-center diagonal furnace scar cleft (replaces centered square gem!)
    ch = MeshBuilder()
    ch.taper_box((-0.24, -0.96, 3.52), (0.18, 0.18, 0.96), rot=(0.24, 0.38, 0.14), mat_idx=0)
    out["Chest"] = ch

    # Head: cinched butcher's SACK MASK (lumpy cloth sack, rope tie collar, gathered top knot — NO pointed hood!)
    hd = MeshBuilder()
    hd.loft([
        _make_ring((0.0, -0.58, 4.62), 0.38, 0.36, 8),
        _make_ring((0.0, -0.62, 5.02), 0.52, 0.48, 8, mod=lambda a: 1.0 + 0.07 * math.sin(a * 3.0)),
        _make_ring((0.0, -0.60, 5.44), 0.48, 0.46, 8, mod=lambda a: 1.0 + 0.05 * math.cos(a * 5.0)),
        _make_ring((0.0, -0.52, 5.66), 0.24, 0.22, 8),
        _make_ring((0.04, -0.44, 5.84), 0.30, 0.26, 8),
    ], mat_idx=0)
    # Thick cinched neck rope & gathered top-knot tie cord
    hd.torus((0.0, -0.58, 4.72), 0.42, 0.085, major_segs=10, minor_segs=4, rot=(0.20, 0.0, 0.0), mat_idx=1)
    hd.torus((0.0, -0.52, 5.66), 0.26, 0.055, major_segs=8, minor_segs=4, mat_idx=1)
    # Stitched asymmetrical iron eye-patch strap & buckle plate
    hd.taper_box((-0.14, -1.04, 5.18), (0.58, 0.16, 0.18), rot=(0.0, 0.16, 0.0), mat_idx=1)
    hd.spike((-0.34, -1.10, 5.18), (-0.52, -1.24, 5.18), 0.055, segs=4, mat_idx=1)
    out["Head"] = hd

    # LeftArm (X < 0, game RightArm — cleaver arm): pitched forward on hunched torso
    la = MeshBuilder()
    la.loft([
        _make_ring((-1.26, -0.34, 4.48), 0.54, 0.46, 8, rot=(0.24, -0.35, 0.0)),
        _make_ring((-1.42, -0.30, 4.16), 0.66, 0.56, 8, rot=(0.24, -0.35, 0.0)),
        _make_ring((-1.32, -0.24, 3.84), 0.48, 0.42, 8),
    ], mat_idx=1)
    la.spike((-1.62, -0.28, 4.38), (-2.04, -0.14, 4.72), 0.10, segs=5, mat_idx=1)
    la.tube([
        (-1.26, -0.34, 4.20),
        (-1.46, -0.44, 3.40),
        (-1.50, -0.78, 2.78),
        (-1.46, -1.06, 2.66),
    ], [0.36, 0.30, 0.28, 0.26], segs=7, mat_idx=0)
    la.torus((-1.48, -0.88, 2.75), 0.30, 0.07, major_segs=8, minor_segs=4, rot=(1.2, 0.0, 0.0), mat_idx=1)
    out["LeftArm"] = la

    # RightArm (X > 0, game LeftArm — off arm): pitched forward on hunched torso + dangling iron meat hook chain
    ra = MeshBuilder()
    ra.loft([
        _make_ring((1.24, -0.34, 4.44), 0.46, 0.40, 8, rot=(0.24, 0.32, 0.0)),
        _make_ring((1.36, -0.28, 4.12), 0.54, 0.48, 8, rot=(0.24, 0.32, 0.0)),
    ], mat_idx=1)
    ra.tube([
        (1.26, -0.36, 4.20),
        (1.42, -0.40, 3.46),
        (1.36, -0.68, 2.86),
        (1.26, -0.96, 2.68),
    ], [0.30, 0.26, 0.24, 0.21], segs=7, mat_idx=0)
    ra.torus((1.30, -0.80, 2.78), 0.26, 0.065, major_segs=8, minor_segs=4, rot=(1.25, 0.0, 0.0), mat_idx=1)
    # Dangling butcher hook off wrist cuff (breaks symmetry!)
    ra.chain((1.34, -0.84, 2.58), (1.38, -0.90, 1.98), links=3, width=0.16, tube_r=0.036, mat_idx=1)
    ra.tube([
        (1.38, -0.90, 1.98),
        (1.46, -1.04, 1.66),
        (1.38, -1.24, 1.56),
        (1.30, -1.28, 1.82),
    ], [0.048, 0.044, 0.036, 0.018], segs=5, mat_idx=1)
    out["RightArm"] = ra

    # Legs: wide-planted bowed asymmetric butcher stance (Left back, Right braced forward)
    ll = MeshBuilder()
    ll.tube([
        (-0.56, 0.08, 2.02),
        (-0.68, 0.20, 1.18),
        (-0.66, 0.28, 0.44),
        (-0.64, 0.16, 0.14),
    ], [0.34, 0.28, 0.26, 0.30], segs=7, mat_idx=0)
    ll.taper_box((-0.64, 0.04, 0.16), (0.58, 0.90, 0.32), taper_top=(0.86, 0.78), mat_idx=1)
    ll.torus((-0.68, 0.20, 1.18), 0.30, 0.06, major_segs=8, minor_segs=4, mat_idx=1)
    out["LeftLeg"] = ll

    rl = MeshBuilder()
    rl.tube([
        (0.56, 0.02, 2.02),
        (0.68, -0.14, 1.18),
        (0.66, -0.18, 0.44),
        (0.64, -0.26, 0.14),
    ], [0.34, 0.28, 0.26, 0.30], segs=7, mat_idx=0)
    rl.taper_box((0.64, -0.36, 0.16), (0.58, 0.90, 0.32), taper_top=(0.86, 0.78), mat_idx=1)
    rl.torus((0.68, -0.14, 1.18), 0.30, 0.06, major_segs=8, minor_segs=4, mat_idx=1)
    out["RightLeg"] = rl

    # Cleaver (parent=LeftArm): colossal serrated slaughter slab blade + pommel ring + punched tip hole
    cl = MeshBuilder()
    # Long wrapped haft extending forward and angled slightly down
    cl.tube([
        (-1.46, -0.78, 2.74),
        (-1.48, -1.24, 2.60),
        (-1.50, -1.78, 2.42),
    ], [0.11, 0.105, 0.13], segs=6, mat_idx=0)
    cl.torus((-1.46, -0.68, 2.78), 0.14, 0.04, major_segs=8, minor_segs=4, rot=(1.3, 0.0, 0.0), mat_idx=1)
    # Massive flared butcher cleaver blade (profile in Y-Z extruded in X)
    blade_prof = [
        (-1.62, 2.34),
        (-1.72, 2.86),
        (-2.22, 3.04),
        (-2.88, 3.16),
        (-3.55, 3.24),
        (-3.86, 3.00),
        (-3.92, 2.15),
        (-3.68, 1.24),
        (-2.96, 1.28),
        (-2.24, 1.62),
        (-1.72, 2.12),
    ]
    cl.prism_extrude_x(blade_prof, -1.58, -1.42, mat_idx=1)
    # Thick iron spine bolster & hanging ring at cleaver tip
    cl.tube([
        (-1.50, -1.70, 2.88),
        (-1.50, -2.55, 3.12),
        (-1.50, -3.55, 3.26),
        (-1.50, -3.86, 3.02),
    ], [0.12, 0.115, 0.11, 0.09], segs=6, mat_idx=0)
    cl.torus((-1.50, -3.52, 2.84), 0.18, 0.042, major_segs=8, minor_segs=4, rot=(0.0, math.pi * 0.5, 0.0), mat_idx=1)
    # Serrated jagged back teeth
    for ty, tz in ((-2.35, 3.08), (-2.80, 3.18), (-3.25, 3.24)):
        cl.spike((-1.50, ty, tz), (-1.50, ty - 0.10, tz + 0.36), 0.075, segs=4, mat_idx=1)
    out["Cleaver"] = cl

    # WeaponGlow (parent=LeftArm, #FFFFFF untextured): curved heated cutting edge protruding past blade!
    wg = MeshBuilder()
    edge_prof = [
        (-1.70, 2.08),
        (-2.22, 1.56),
        (-2.96, 1.18),
        (-3.76, 1.12),
        (-3.98, 1.72),
        (-3.92, 2.16),
        (-3.62, 1.44),
        (-2.94, 1.44),
        (-2.26, 1.74),
    ]
    wg.prism_extrude_x(edge_prof, -1.62, -1.38, mat_idx=0)
    out["WeaponGlow"] = wg

    return out


# --------------------------- 2. BrazierAcolyte V2 (Tall Yoked Twin-Brazier Penitent) ---------------------------

def _build_brazier_acolyte() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}

    # Torso: tall slender hunched robe flaring wide into tattered bell-skirt + prayer cords + violet hearth
    t = MeshBuilder()
    t.loft([
        _make_ring((0.0, 0.06, 0.56), 1.06, 0.86, 8, mod=lambda a: 1.0 + 0.10 * math.cos(a * 5.0)),
        _make_ring((0.0, 0.04, 1.48), 0.78, 0.64, 8, mod=lambda a: 1.0 + 0.08 * math.cos(a * 5.0)),
        _make_ring((0.0, 0.02, 2.48), 0.58, 0.48, 8),
        _make_ring((0.0, 0.0, 3.24), 0.50, 0.42, 8),
        _make_ring((0.0, -0.04, 4.18), 0.68, 0.50, 8),
        _make_ring((0.0, -0.06, 4.92), 0.76, 0.52, 8),
        _make_ring((0.0, -0.10, 5.20), 0.44, 0.36, 8),
    ], mat_idx=0)
    # Coiled rope belt + iron medallion
    t.torus((0.0, 0.02, 2.98), 0.54, 0.085, major_segs=10, minor_segs=4, mat_idx=1)
    t.taper_box((0.0, -0.54, 2.98), (0.28, 0.14, 0.28), mat_idx=1)
    # 4 hanging prayer ribbons anchored directly to the waist belt
    for ang, ln in ((-2.4, 1.65), (-0.75, 1.85), (0.75, 1.78), (2.4, 1.55)):
        bx, by = 0.54 * math.sin(ang), -0.48 * math.cos(ang)
        t.loft([
            _make_ring((bx, by, 2.96), 0.10, 0.035, 4, rot=(0.0, 0.0, ang)),
            _make_ring((bx * 1.24, by * 1.22, 2.96 - ln * 0.55), 0.12, 0.03, 4, rot=(0.0, 0.0, ang)),
            _make_ring((bx * 1.46, by * 1.40, 2.96 - ln), 0.06, 0.025, 4, rot=(0.0, 0.0, ang)),
        ], mat_idx=1)
    # Scapular collar framing chest aperture
    t.torus((0.0, -0.08, 4.98), 0.54, 0.085, major_segs=10, minor_segs=4, rot=(0.22, 0.0, 0.0), mat_idx=1)
    for sgn in (-1.0, 1.0):
        t.tube([
            (sgn * 0.36, -0.44, 4.86),
            (sgn * 0.32, -0.58, 4.10),
            (sgn * 0.26, -0.54, 3.06),
        ], [0.055, 0.05, 0.048], segs=5, mat_idx=1)
    out["Torso"] = t

    # Chest: exposed glowing violet penitent aperture
    ch = MeshBuilder()
    ch.loft([
        _make_ring((0.0, -0.46, 3.74), 0.24, 0.12, 7),
        _make_ring((0.0, -0.56, 4.02), 0.28, 0.16, 7),
        _make_ring((0.0, -0.48, 4.30), 0.22, 0.12, 7),
    ], mat_idx=0)
    out["Chest"] = ch

    # Head: tall crooked pointed penitent mitre hood + carved sunburst halo crest behind face
    hd = MeshBuilder()
    hd.loft([
        _make_ring((0.0, -0.14, 5.14), 0.38, 0.38, 8),
        _make_ring((0.0, -0.20, 5.62), 0.44, 0.42, 8),
        _make_ring((0.0, -0.16, 6.18), 0.34, 0.34, 8),
        _make_ring((0.0, -0.02, 6.66), 0.18, 0.20, 8),
        _make_ring((0.0, 0.22, 6.96), 0.07, 0.08, 8),
    ], mat_idx=0)
    # Recessed vertical-slit iron penitent mask
    hd.loft([
        _make_ring((0.0, -0.52, 5.30), 0.24, 0.12, 7),
        _make_ring((0.0, -0.58, 5.56), 0.26, 0.12, 7),
        _make_ring((0.0, -0.52, 5.82), 0.22, 0.10, 7),
    ], mat_idx=1)
    # Small forward halo rim kept safely in front of YokeFrame (maxY <= 0.35!)
    hd.torus((0.0, 0.18, 5.74), 0.62, 0.048, major_segs=12, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    out["Head"] = hd

    # YokeFrame (parent=Torso, pivot [0, 0.68, 5.26]): strictly behind Head (minY >= 0.50!)
    yk = MeshBuilder()
    # Grand sweeping curved ox-bow beam arching from neck out to X = +-2.24
    yk.tube([
        (-2.26, 0.72, 5.66),
        (-1.90, 0.70, 5.36),
        (-1.12, 0.68, 5.20),
        (0.0, 0.68, 5.18),
        (1.12, 0.68, 5.20),
        (1.90, 0.70, 5.36),
        (2.26, 0.72, 5.66),
    ], [0.10, 0.14, 0.16, 0.18, 0.16, 0.14, 0.10], segs=6, mat_idx=0)
    # Forged scroll horn ends + central dorsal spine post + forward arm brackets holding braziers
    for sgn in (-1.0, 1.0):
        yk.spike((sgn * 2.24, 0.72, 5.66), (sgn * 2.48, 0.72, 6.08), 0.09, segs=5, mat_idx=1)
        # Bracket curving forward from yoke (staying outside head X!) to brazier hang point (X=+-2.02, Y=0.05)
        yk.tube([
            (sgn * 1.98, 0.68, 5.34),
            (sgn * 2.02, 0.42, 5.48),
            (sgn * 2.02, 0.05, 5.46),
        ], [0.095, 0.085, 0.09], segs=5, mat_idx=1)
    # Center saddle brace descending behind shoulder blades into Torso
    yk.tube([
        (0.0, 0.68, 5.18),
        (0.0, 0.66, 4.48),
        (0.0, 0.56, 3.92),
    ], [0.14, 0.12, 0.10], segs=6, mat_idx=1)
    out["YokeFrame"] = yk

    # Twin independent hanging braziers (LeftBrazier / RightBrazier) with real 3D chains & hollow flared cages
    for pname, gname, sgn in (
        ("LeftBrazier", "LeftBrazierGlow", -1.0),
        ("RightBrazier", "RightBrazierGlow", 1.0),
    ):
        cx = sgn * 2.02
        br = MeshBuilder()
        # 3-link hanging chains dropping down from yoke forward bracket to bowl ring
        for dx, dy in ((0.0, -0.36), (-0.32, 0.20), (0.32, 0.20)):
            br.chain((cx + dx * 0.25, 0.05 + dy * 0.25, 5.44), (cx + dx * 1.35, 0.05 + dy * 1.35, 4.24), links=3, width=0.14, tube_r=0.032, mat_idx=1)
        # Flared hollow gothic fire-bowl (outer shell curling into inner cavity)
        outer = [
            _make_ring((cx, 0.05, 3.42), 0.16, 0.16, 8),
            _make_ring((cx, 0.05, 3.62), 0.42, 0.42, 8),
            _make_ring((cx, 0.05, 4.02), 0.60, 0.60, 8),
            _make_ring((cx, 0.05, 4.28), 0.68, 0.68, 8),
        ]
        inner = [
            _make_ring((cx, 0.05, 3.68), 0.26, 0.26, 8),
            _make_ring((cx, 0.05, 3.98), 0.48, 0.48, 8),
            _make_ring((cx, 0.05, 4.24), 0.56, 0.56, 8),
        ]
        br.hollow_revolve(outer, inner, mat_idx=0)
        # Bottom finial spike & 4 iron cage ribs curving up over the glowing bowl
        br.spike((cx, 0.05, 3.44), (cx, 0.05, 2.98), 0.09, segs=5, mat_idx=1)
        for ri in range(4):
            ra = ri * math.pi * 0.5 + 0.35
            rx, ry = math.cos(ra), math.sin(ra)
            br.tube([
                (cx + rx * 0.58, 0.05 + ry * 0.58, 4.06),
                (cx + rx * 0.72, 0.05 + ry * 0.72, 4.38),
                (cx + rx * 0.62, 0.05 + ry * 0.62, 4.72),
            ], [0.05, 0.048, 0.032], segs=4, mat_idx=1)
        br.torus((cx, 0.05, 4.24), 0.67, 0.055, major_segs=10, minor_segs=4, mat_idx=1)
        out[pname] = br

        # Glow core (#FFFFFF, tint #9822FF): proud rising multi-lobed flame protruding above spiked cage rim!
        gl = MeshBuilder()
        gl.loft([
            _make_ring((cx, 0.05, 3.96), 0.40, 0.40, 8),
            _make_ring((cx, 0.05, 4.36), 0.48, 0.48, 8, mod=lambda a: 1.0 + 0.14 * math.sin(a * 3.0)),
            _make_ring((cx, 0.05, 4.74), 0.34, 0.34, 8),
            _make_ring((cx + sgn * 0.06, -0.04, 5.14), 0.10, 0.10, 8),
        ], mat_idx=0)
        out[gname] = gl

    # Arms: narrow flared robed sleeves raised gracefully outward steadying the braziers
    for pname, sgn in (("LeftArm", -1.0), ("RightArm", 1.0)):
        arm = MeshBuilder()
        arm.tube([
            (sgn * 0.78, -0.04, 4.76),
            (sgn * 1.18, -0.22, 4.18),
            (sgn * 1.48, -0.46, 3.74),
            (sgn * 1.66, -0.34, 3.94),
        ], [0.24, 0.22, 0.26, 0.18], segs=7, mat_idx=0)
        arm.torus((sgn * 1.50, -0.44, 3.76), 0.26, 0.055, major_segs=8, minor_segs=4, rot=(0.4, sgn * 0.7, 0.0), mat_idx=1)
        out[pname] = arm

    # Legs: narrow ankles/boots visible beneath wide tattered robe skirt
    for pname, sgn in (("LeftLeg", -1.0), ("RightLeg", 1.0)):
        lg = MeshBuilder()
        lg.tube([
            (sgn * 0.40, 0.0, 1.45),
            (sgn * 0.44, -0.06, 0.62),
            (sgn * 0.44, -0.10, 0.14),
        ], [0.20, 0.18, 0.22], segs=6, mat_idx=0)
        lg.taper_box((sgn * 0.44, -0.22, 0.12), (0.38, 0.68, 0.24), taper_top=(0.82, 0.74), mat_idx=1)
        out[pname] = lg

    return out


# --------------------------- 3. GrateBulwark V2 (Broad Furnace-Gate Fortress) ---------------------------

def _build_grate_bulwark() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}

    # Torso: massive squat furnace carapace, hunched gorget dome, hip tassets & dorsal exhaust louvers
    t = MeshBuilder()
    t.loft([
        _make_ring((0.0, 0.06, 2.08), 1.06, 0.72, 8),
        _make_ring((0.0, 0.02, 2.86), 1.24, 0.84, 8),
        _make_ring((0.0, -0.02, 3.92), 1.48, 0.94, 8, mod=lambda a: 1.0 + 0.07 * math.cos(a * 4.0)),
        _make_ring((0.0, -0.06, 4.98), 1.56, 0.96, 8),
        _make_ring((0.0, -0.08, 5.56), 1.18, 0.78, 8),
    ], mat_idx=0)
    # High fortress gorget collar rim framing sunk helm
    t.torus((0.0, -0.06, 5.54), 1.04, 0.20, major_segs=10, minor_segs=5, rot=(0.14, 0.0, 0.0), mat_idx=1)
    # Riveted heavy boiler belt + 4 overlapping angled armor tassets around hips
    t.torus((0.0, 0.02, 2.52), 1.24, 0.15, major_segs=10, minor_segs=4, mat_idx=1)
    for tx, ty, rz in ((-0.74, -0.58, 0.24), (0.74, -0.58, -0.24), (-0.74, 0.62, -0.22), (0.74, 0.62, 0.22)):
        t.taper_box((tx, ty, 1.94), (0.78, 0.22, 0.96), rot=(0.14 * (-1.0 if ty < 0 else 1.0), 0.0, rz), taper_top=(0.76, 0.92), mat_idx=1)
    # Dorsal furnace ash-vent louver stack (bold back silhouette) + hanging anchor chain
    t.taper_box((0.0, 0.94, 4.25), (1.36, 0.56, 1.94), taper_top=(0.86, 0.78), mat_idx=1)
    for lz in (3.65, 4.10, 4.55, 5.00):
        t.taper_box((0.0, 1.24, lz), (1.16, 0.20, 0.14), rot=(0.45, 0.0, 0.0), mat_idx=0)
    t.chain((-0.56, 1.02, 5.10), (-0.72, 1.12, 3.30), links=4, width=0.22, tube_r=0.048, mat_idx=1)
    t.chain((0.56, 1.02, 5.10), (0.72, 1.12, 3.30), links=4, width=0.22, tube_r=0.048, mat_idx=1)
    # Shoulder bastion crest spikes
    for sgn in (-1.0, 1.0):
        t.spike((sgn * 1.18, -0.06, 5.42), (sgn * 1.56, -0.08, 6.24), 0.14, segs=5, mat_idx=1)
    # Front furnace bezel framing teal chest core
    for sgn in (-1.0, 1.0):
        t.taper_box((sgn * 0.46, -0.94, 3.96), (0.16, 0.22, 1.06), mat_idx=1)
    out["Torso"] = t

    # Chest: recessed glowing slate-blue furnace aperture
    ch = MeshBuilder()
    ch.loft([
        _make_ring((0.0, -0.84, 3.56), 0.36, 0.16, 7),
        _make_ring((0.0, -0.92, 3.95), 0.40, 0.20, 7),
        _make_ring((0.0, -0.84, 4.34), 0.34, 0.16, 7),
    ], mat_idx=0)
    out["Chest"] = ch

    # Head: sunk heavy kettle-helm / bell-casque with barred iron visor & cheek fins
    hd = MeshBuilder()
    hd.loft([
        _make_ring((0.0, -0.10, 5.42), 0.50, 0.48, 8),
        _make_ring((0.0, -0.12, 5.88), 0.58, 0.56, 8),
        _make_ring((0.0, -0.12, 6.26), 0.74, 0.72, 8),
        _make_ring((0.0, -0.10, 6.62), 0.52, 0.50, 8),
        _make_ring((0.0, -0.08, 6.96), 0.22, 0.22, 8),
    ], mat_idx=0)
    # Kettle visor bars & swept iron crown fin
    for bx in (-0.20, 0.0, 0.20):
        hd.taper_box((bx, -0.68, 5.84), (0.08, 0.12, 0.54), mat_idx=1)
    hd.taper_box((0.0, -0.12, 6.96), (0.14, 0.96, 0.44), taper_top=(0.5, 0.6), mat_idx=1)
    out["Head"] = hd

    # LeftArm (X < 0, game RightArm — battering knuckle-ram arm)
    la = MeshBuilder()
    la.loft([
        _make_ring((-1.68, -0.02, 5.38), 0.62, 0.54, 8, rot=(0.0, -0.30, 0.0)),
        _make_ring((-1.88, 0.0, 4.92), 0.76, 0.68, 8, rot=(0.0, -0.30, 0.0)),
        _make_ring((-1.78, 0.0, 4.46), 0.58, 0.52, 8),
    ], mat_idx=1)
    la.tube([
        (-1.68, -0.02, 4.86),
        (-1.92, -0.22, 3.88),
        (-1.88, -0.78, 3.12),
    ], [0.42, 0.36, 0.38], segs=7, mat_idx=0)
    # Studded iron battering gauntlet knuckle block
    la.taper_box((-1.88, -1.04, 3.04), (0.76, 0.68, 0.66), taper_top=(0.88, 0.85), mat_idx=1)
    for sx in (-2.08, -1.68):
        la.spike((sx, -1.36, 3.08), (sx, -1.70, 3.08), 0.08, segs=4, mat_idx=1)
    out["LeftArm"] = la

    # RightArm (X > 0, game LeftArm — braced behind furnace grate shield)
    ra = MeshBuilder()
    ra.loft([
        _make_ring((1.68, -0.02, 5.38), 0.62, 0.54, 8, rot=(0.0, 0.30, 0.0)),
        _make_ring((1.88, 0.0, 4.92), 0.76, 0.68, 8, rot=(0.0, 0.30, 0.0)),
        _make_ring((1.78, 0.0, 4.46), 0.58, 0.52, 8),
    ], mat_idx=1)
    ra.tube([
        (1.68, -0.02, 4.86),
        (1.94, -0.28, 3.92),
        (1.88, -0.94, 3.30),
    ], [0.42, 0.36, 0.34], segs=7, mat_idx=0)
    out["RightArm"] = ra

    # GrateShield (parent=RightArm): towering arched gothic furnace-grate tower shield w/ open vertical bars!
    sh = MeshBuilder()
    cx, cy = 1.98, -1.36
    # Outer arched vertical rails
    for sgn in (-1.0, 1.0):
        sh.tube([
            (cx + sgn * 1.18, cy + 0.16, 0.54),
            (cx + sgn * 1.24, cy + 0.16, 2.75),
            (cx + sgn * 1.22, cy + 0.16, 4.82),
            (cx + sgn * 0.74, cy + 0.10, 5.82),
        ], [0.22, 0.24, 0.22, 0.18], segs=6, mat_idx=1)
    # Arch cap tying the two outer rails
    sh.tube([
        (cx - 0.74, cy + 0.10, 5.82),
        (cx - 0.26, cy + 0.02, 6.18),
        (cx + 0.26, cy + 0.02, 6.18),
        (cx + 0.74, cy + 0.10, 5.82),
    ], [0.18, 0.20, 0.20, 0.18], segs=6, mat_idx=1)
    # 3 crenellated ramming spikes along top arch & bottom skid shoe
    for dx, dz, tip_z in ((-0.74, 5.86, 6.56), (0.0, 6.24, 7.04), (0.74, 5.86, 6.56)):
        sh.spike((cx + dx, cy + 0.04, dz), (cx + dx, cy - 0.06, tip_z), 0.14, segs=5, mat_idx=1)
    sh.taper_box((cx, cy + 0.08, 0.56), (2.76, 0.48, 0.54), taper_top=(0.94, 0.80), mat_idx=0)
    # Horizontal riveted tie-bands across the grate + forged stud rivets
    for bz in (1.72, 3.28, 4.80):
        sh.taper_box((cx, cy + 0.04, bz), (2.56, 0.34, 0.26), mat_idx=1)
        for rx in (-0.98, -0.49, 0.0, 0.49, 0.98):
            sh.spike((cx + rx, cy - 0.14, bz), (cx + rx, cy - 0.32, bz), 0.07, segs=4, mat_idx=1)
    # Heavy anchor rings flanking the shield face
    for sgn in (-1.0, 1.0):
        sh.torus((cx + sgn * 1.24, cy + 0.06, 2.48), 0.24, 0.05, major_segs=8, minor_segs=4, rot=(0.0, math.pi * 0.5, 0.0), mat_idx=1)
    # 5 REAL OPEN vertical furnace-grate bars (clear slits between bars!)
    for bi, bx in enumerate((-0.82, -0.41, 0.0, 0.41, 0.82)):
        top_z = 5.96 - abs(bx) * 0.44
        sh.tube([
            (cx + bx, cy - 0.04 + (0.04 if bi % 2 else 0.0), 0.78),
            (cx + bx, cy - 0.08 + (0.04 if bi % 2 else 0.0), 3.30),
            (cx + bx, cy - 0.02 + (0.04 if bi % 2 else 0.0), top_z),
        ], [0.095, 0.105, 0.09], segs=5, mat_idx=0)
    out["GrateShield"] = sh

    # ShieldGlow (parent=RightArm, #FFFFFF, tint #18D6B0): radiant core right behind open bars + proud ramming rim!
    sg = MeshBuilder()
    sg.taper_box((cx, cy + 0.14, 3.28), (1.98, 0.16, 3.86), mat_idx=0)
    # Proud glowing chevron studs protruding out front of bottom ram & sides for unmistakable attack warning
    for dx in (-1.36, 1.36):
        sg.taper_box((cx + dx, cy + 0.04, 3.28), (0.20, 0.24, 2.24), mat_idx=0)
    sg.taper_box((cx, cy - 0.20, 0.64), (1.92, 0.16, 0.24), mat_idx=0)
    out["ShieldGlow"] = sg

    # Legs: short thick splayed pillar-legs w/ wide heavy iron anchor sabatons
    for pname, sgn in (("LeftLeg", -1.0), ("RightLeg", 1.0)):
        lg = MeshBuilder()
        lg.tube([
            (sgn * 0.74, 0.02, 2.08),
            (sgn * 0.84, 0.06, 1.12),
            (sgn * 0.82, 0.0, 0.42),
            (sgn * 0.82, -0.08, 0.16),
        ], [0.46, 0.40, 0.38, 0.44], segs=7, mat_idx=0)
        lg.taper_box((sgn * 0.82, -0.22, 0.18), (0.78, 1.12, 0.36), taper_top=(0.84, 0.74), mat_idx=1)
        lg.torus((sgn * 0.84, 0.04, 1.12), 0.42, 0.08, major_segs=8, minor_segs=4, mat_idx=1)
        out[pname] = lg

    return out


# --------------------------- 4. SlagSower V2 (Crooked Crucible-Bearer w/ Giant Ladle) ---------------------------

def _build_slag_sower() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}

    # Torso: stooped foundryman carrying HUGE dorsal riveted slag crucible barrel + chimney flue + pipes
    t = MeshBuilder()
    t.loft([
        _make_ring((0.0, 0.06, 1.88), 0.68, 0.50, 8),
        _make_ring((0.0, 0.02, 2.66), 0.72, 0.56, 8),
        _make_ring((0.0, -0.04, 3.56), 0.88, 0.66, 8),
        _make_ring((0.0, -0.10, 4.38), 0.94, 0.68, 8),
        _make_ring((0.0, -0.16, 4.72), 0.56, 0.46, 8),
    ], mat_idx=0)
    # Huge cylindrical slag crucible tank strapped diagonally across back (unmistakable silhouette!)
    t.loft([
        _make_ring((0.08, 0.92, 2.38), 0.62, 0.56, 9, rot=(0.14, 0.18, 0.0)),
        _make_ring((0.0, 0.96, 3.24), 0.84, 0.72, 9, rot=(0.14, 0.18, 0.0)),
        _make_ring((-0.08, 0.98, 4.18), 0.82, 0.70, 9, rot=(0.14, 0.18, 0.0)),
        _make_ring((-0.14, 1.00, 4.66), 0.58, 0.50, 9, rot=(0.14, 0.18, 0.0)),
    ], mat_idx=1)
    # Crucible iron hoops & tall crooked dorsal chimney flue rising above shoulders!
    for hz in (2.82, 3.74, 4.46):
        t.torus((0.04 - (hz - 3.0) * 0.10, 0.96, hz), 0.82, 0.075, major_segs=10, minor_segs=4, rot=(0.14, 0.18, 0.0), mat_idx=0)
    t.tube([
        (-0.14, 1.00, 4.62),
        (-0.18, 1.08, 5.26),
        (-0.28, 1.24, 5.86),
    ], [0.32, 0.24, 0.34], segs=7, mat_idx=0)
    # Twin curved iron pipe conduits arching forward over shoulders
    for sgn in (-1.0, 1.0):
        t.tube([
            (sgn * 0.56, 0.92, 4.30),
            (sgn * 0.72, 0.36, 4.92),
            (sgn * 0.58, -0.34, 4.52),
        ], [0.09, 0.085, 0.08], segs=5, mat_idx=1)
    # Heavy scorched apron flaps, belt flask, hanging slag chain & dorsal boiler valve wheel
    t.torus((0.0, 0.0, 2.48), 0.74, 0.10, major_segs=10, minor_segs=4, mat_idx=1)
    for fx in (-0.34, 0.34):
        t.loft([
            _make_ring((fx, -0.58, 2.44), 0.24, 0.07, 5),
            _make_ring((fx * 1.12, -0.72, 1.46), 0.20, 0.055, 5),
        ], mat_idx=0)
    t.tube([(0.72, -0.30, 2.38), (0.86, -0.36, 1.92)], [0.16, 0.20], segs=6, mat_idx=1)
    t.chain((-0.68, -0.18, 2.44), (-0.82, 0.12, 1.26), links=4, width=0.18, tube_r=0.042, mat_idx=1)
    # Crucible side valve wheels & pressure rings
    for sgn in (-1.0, 1.0):
        t.torus((sgn * 0.88, 0.96, 3.30), 0.30, 0.055, major_segs=9, minor_segs=4, rot=(0.0, math.pi * 0.5, 0.0), mat_idx=0)
        t.spike((sgn * 0.76, 0.96, 3.30), (sgn * 1.06, 0.96, 3.30), 0.07, segs=4, mat_idx=1)
    out["Torso"] = t

    # Chest: glowing molten-ember clasp aperture
    ch = MeshBuilder()
    ch.loft([
        _make_ring((0.0, -0.58, 2.98), 0.28, 0.14, 7),
        _make_ring((0.0, -0.68, 3.25), 0.32, 0.18, 7),
        _make_ring((0.0, -0.58, 3.52), 0.26, 0.13, 7),
    ], mat_idx=0)
    out["Chest"] = ch

    # Head: crooked beaked foundry respirator mask + twin protruding round goggles + sloped hat brim
    hd = MeshBuilder()
    hd.loft([
        _make_ring((0.0, -0.14, 4.62), 0.38, 0.38, 8),
        _make_ring((0.0, -0.18, 5.06), 0.44, 0.44, 8),
        _make_ring((0.0, -0.16, 5.44), 0.38, 0.38, 8),
    ], mat_idx=0)
    # Tilted wide foundry hat brim & crown
    hd.loft([
        _make_ring((0.0, -0.16, 5.38), 0.78, 0.76, 8, rot=(0.14, -0.08, 0.0)),
        _make_ring((0.0, -0.14, 5.56), 0.44, 0.42, 8, rot=(0.14, -0.08, 0.0)),
        _make_ring((0.04, -0.04, 5.96), 0.26, 0.26, 8, rot=(0.14, -0.08, 0.0)),
    ], mat_idx=1)
    # Beaked respirator snout
    hd.tube([
        (0.0, -0.50, 4.94),
        (0.0, -0.84, 4.82),
        (0.0, -1.04, 4.62),
    ], [0.22, 0.16, 0.12], segs=6, mat_idx=1)
    # Twin protruding round riveted ash goggles
    for sgn in (-1.0, 1.0):
        hd.tube([
            (sgn * 0.22, -0.44, 5.14),
            (sgn * 0.25, -0.68, 5.14),
        ], [0.15, 0.17], segs=7, mat_idx=1)
    out["Head"] = hd

    # LeftArm (X < 0, game RightArm — extended ladle arm)
    la = MeshBuilder()
    la.loft([
        _make_ring((-1.16, -0.02, 4.46), 0.42, 0.38, 8, rot=(0.0, -0.30, 0.0)),
        _make_ring((-1.32, 0.0, 4.18), 0.48, 0.42, 8, rot=(0.0, -0.30, 0.0)),
    ], mat_idx=1)
    la.tube([
        (-1.26, -0.04, 4.30),
        (-1.44, -0.34, 3.48),
        (-1.40, -0.98, 2.86),
    ], [0.28, 0.24, 0.25], segs=7, mat_idx=0)
    la.torus((-1.42, -0.82, 2.98), 0.27, 0.06, major_segs=8, minor_segs=4, rot=(1.2, 0.0, 0.0), mat_idx=1)
    out["LeftArm"] = la

    # RightArm (X > 0, game LeftArm — short iron slag-skimmer tongs/rake)
    ra = MeshBuilder()
    ra.loft([
        _make_ring((1.16, -0.02, 4.42), 0.38, 0.34, 8, rot=(0.0, 0.28, 0.0)),
        _make_ring((1.28, 0.0, 4.16), 0.42, 0.38, 8, rot=(0.0, 0.28, 0.0)),
    ], mat_idx=1)
    ra.tube([
        (1.26, -0.02, 4.28),
        (1.42, -0.22, 3.48),
        (1.32, -0.78, 2.98),
    ], [0.26, 0.22, 0.22], segs=7, mat_idx=0)
    # Short iron skimmer rake extending forward
    ra.tube([(1.32, -0.60, 3.04), (1.30, -1.66, 2.52)], [0.065, 0.055], segs=5, mat_idx=1)
    ra.taper_box((1.30, -1.72, 2.48), (0.58, 0.14, 0.22), rot=(0.4, 0.0, 0.0), mat_idx=1)
    for tx in (1.10, 1.30, 1.50):
        ra.spike((tx, -1.74, 2.40), (tx, -1.90, 2.12), 0.045, segs=4, mat_idx=1)
    out["RightArm"] = ra

    # SlagLadle (parent=LeftArm): long curved foundry pole + huge deep hollow pouring ladle bowl w/ V-spout!
    ld = MeshBuilder()
    ld.tube([
        (-1.40, -0.44, 3.16),
        (-1.42, -1.04, 2.86),
        (-1.44, -2.02, 2.46),
        (-1.46, -2.76, 2.28),
    ], [0.095, 0.09, 0.085, 0.12], segs=6, mat_idx=1)
    # Giant hollow crucible ladle bowl at Y = -3.32, Z = 2.02..2.80
    bx, by = -1.46, -3.34
    outer = [
        _make_ring((bx, by, 1.98), 0.28, 0.28, 9),
        _make_ring((bx, by, 2.22), 0.68, 0.68, 9),
        _make_ring((bx, by, 2.66), 0.78, 0.84, 9, mod=lambda a: 1.0 + (0.24 if math.sin(a) < -0.55 else 0.0)),
    ]
    inner = [
        _make_ring((bx, by, 2.18), 0.42, 0.42, 9),
        _make_ring((bx, by, 2.60), 0.64, 0.68, 9),
    ]
    ld.hollow_revolve(outer, inner, mat_idx=0)
    # Forged collar band, twin side helper-grip rings & V-shaped pouring lip spout projecting forward (-Y)
    ld.torus((bx, by, 2.52), 0.78, 0.065, major_segs=10, minor_segs=4, mat_idx=1)
    ld.torus((bx, by, 2.24), 0.64, 0.055, major_segs=9, minor_segs=4, mat_idx=1)
    for sgn in (-1.0, 1.0):
        ld.torus((bx + sgn * 0.80, by, 2.44), 0.18, 0.04, major_segs=8, minor_segs=4, rot=(0.0, math.pi * 0.5, 0.0), mat_idx=1)
    ld.taper_box((bx, by - 0.88, 2.60), (0.44, 0.56, 0.24), rot=(-0.24, 0.0, 0.0), taper_top=(0.56, 0.72), mat_idx=1)
    out["SlagLadle"] = ld

    # LadleGlow (parent=LeftArm, #FFFFFF, tint #FF5C1C): heaping molten slag overflowing V-spout!
    lg = MeshBuilder()
    lg.loft([
        _make_ring((bx, by, 2.38), 0.56, 0.56, 8),
        _make_ring((bx, by - 0.08, 2.74), 0.64, 0.68, 8, mod=lambda a: 1.0 + 0.10 * math.cos(a * 3.0)),
        _make_ring((bx, by - 0.16, 2.94), 0.40, 0.44, 8),
    ], mat_idx=0)
    # Molten stream tongue pouring forward over the V-spout lip
    lg.tube([
        (bx, by - 0.56, 2.72),
        (bx, by - 0.98, 2.66),
        (bx, by - 1.18, 2.34),
    ], [0.20, 0.18, 0.12], segs=6, mat_idx=0)
    out["LadleGlow"] = lg

    # Legs: nimble asymmetric stride (Left forward braced, Right trailing)
    ll = MeshBuilder()
    ll.tube([
        (-0.56, -0.06, 1.94),
        (-0.62, -0.26, 1.08),
        (-0.60, -0.20, 0.42),
        (-0.60, -0.28, 0.14),
    ], [0.30, 0.24, 0.22, 0.26], segs=7, mat_idx=0)
    ll.taper_box((-0.60, -0.40, 0.14), (0.50, 0.86, 0.28), taper_top=(0.82, 0.74), mat_idx=1)
    out["LeftLeg"] = ll

    rl = MeshBuilder()
    rl.tube([
        (0.56, 0.10, 1.94),
        (0.62, 0.24, 1.12),
        (0.62, 0.34, 0.44),
        (0.62, 0.26, 0.14),
    ], [0.30, 0.24, 0.22, 0.26], segs=7, mat_idx=0)
    rl.taper_box((0.62, 0.14, 0.14), (0.50, 0.86, 0.28), taper_top=(0.82, 0.74), mat_idx=1)
    out["RightLeg"] = rl

    return out


# --------------------------- Spec registry (Exact #126 / #161 / #162 contracts) ---------------------------

@dataclass(frozen=True)
class PartSpec:
    name: str
    parent_limb: str
    pivot_blender: Vec3
    textured: bool
    emissive: bool = False
    glow_slot: str | None = None
    resting_color_hex: str | None = None
    pivot_note: str = ""


@dataclass(frozen=True)
class EnemySpec:
    enemy_id: str
    display_name: str
    role: str
    is_elite: bool
    floors_proposed: str
    triangle_budget: int
    texture_budget: int
    palette: dict[str, str]
    parts: tuple[PartSpec, ...]
    animation_poses: dict[str, str]
    builder: Callable[[], dict[str, MeshBuilder]]


ENEMY_SPECS: dict[str, EnemySpec] = {
    "soot_cleaver": EnemySpec(
        enemy_id="soot_cleaver",
        display_name="SootCleaver",
        role="Heavy melee pursuer (colossal butcher cleaver)",
        is_elite=False,
        floors_proposed="F6-F14",
        triangle_budget=3500,
        texture_budget=4,
        palette={"main": "#645E61", "trim": "#9E8D7B", "chest": "#B8491C", "tellTint": "#E21E34"},
        parts=(
            PartSpec("Torso", "Torso", (0.0, 0.0, 3.35), True),
            PartSpec("Head", "Head", (0.0, -0.18, 4.88), True),
            PartSpec("LeftArm", "LeftArm", (-1.26, 0.0, 4.45), True, pivot_note="Blender LeftArm = game RightArm (cleaver)"),
            PartSpec("RightArm", "RightArm", (1.26, 0.0, 4.45), True, pivot_note="Blender RightArm = game LeftArm (hook)"),
            PartSpec("LeftLeg", "LeftLeg", (-0.52, 0.0, 1.94), True),
            PartSpec("RightLeg", "RightLeg", (0.52, 0.0, 1.94), True),
            PartSpec("Cleaver", "LeftArm", (-1.26, 0.0, 4.45), True),
            PartSpec("Chest", "Torso", (0.0, -0.64, 3.45), False, emissive=True, resting_color_hex="#B8491C"),
            PartSpec("WeaponGlow", "LeftArm", (-1.26, 0.0, 4.45), False, glow_slot="strike", resting_color_hex="#FFFFFF"),
        ),
        animation_poses={
            "CleaverChop": "Overhead windup raising serrated slab high before crimson #E21E34 cleave.",
            "CleaverDrag": "Low wide 200-deg trailing arc scraping the stone floor behind it.",
        },
        builder=_build_soot_cleaver,
    ),
    "brazier_acolyte": EnemySpec(
        enemy_id="brazier_acolyte",
        display_name="BrazierAcolyte",
        role="Support caster (shoulder-yoked twin hanging braziers)",
        is_elite=False,
        floors_proposed="F8-F16",
        triangle_budget=3500,
        texture_budget=4,
        palette={"main": "#746A7C", "trim": "#AA9371", "chest": "#8F62C8", "tellTint": "#9822FF"},
        parts=(
            PartSpec("Torso", "Torso", (0.0, 0.0, 3.4), True),
            PartSpec("Head", "Head", (0.0, -0.18, 5.3), True),
            PartSpec("LeftArm", "LeftArm", (-1.05, -0.04, 4.78), True),
            PartSpec("RightArm", "RightArm", (1.05, -0.04, 4.78), True),
            PartSpec("LeftLeg", "LeftLeg", (-0.4, 0.0, 2.15), True),
            PartSpec("RightLeg", "RightLeg", (0.4, 0.0, 2.15), True),
            PartSpec("YokeFrame", "Torso", (0.0, 0.68, 5.26), True, pivot_note="Cleared behind Head (minY >= 0.50)"),
            PartSpec("LeftBrazier", "LeftBrazier", (-2.02, 0.05, 5.25), True, pivot_note="Independent hanging swing pivot"),
            PartSpec("RightBrazier", "RightBrazier", (2.02, 0.05, 5.25), True, pivot_note="Independent hanging swing pivot"),
            PartSpec("Chest", "Torso", (0.0, -0.5, 4.02), False, emissive=True, resting_color_hex="#8F62C8"),
            PartSpec("LeftBrazierGlow", "LeftBrazier", (-2.02, 0.05, 5.25), False, glow_slot="strike", resting_color_hex="#FFFFFF"),
            PartSpec("RightBrazierGlow", "RightBrazier", (2.02, 0.05, 5.25), False, glow_slot="strike", resting_color_hex="#FFFFFF"),
        ),
        animation_poses={
            "AcolyteCoals": "Swings left hanging cage forward launching violet #9822FF burning coals.",
            "AcolyteCoalsAgain": "Follows immediately with right brazier swing.",
            "AcolytePour": "Tips both hanging braziers outward dumping an expanding violet #9822FF ember ring.",
        },
        builder=_build_brazier_acolyte,
    ),
    "grate_bulwark": EnemySpec(
        enemy_id="grate_bulwark",
        display_name="GrateBulwark",
        role="Shield guardian (curved open furnace-grate tower shield)",
        is_elite=False,
        floors_proposed="F8-F17",
        triangle_budget=3500,
        texture_budget=4,
        palette={"main": "#5E6873", "trim": "#8F999E", "chest": "#4B7AA8", "tellTint": "#18D6B0"},
        parts=(
            PartSpec("Torso", "Torso", (0.0, 0.0, 3.85), True),
            PartSpec("Head", "Head", (0.0, -0.1, 5.82), True),
            PartSpec("LeftArm", "LeftArm", (-1.68, 0.0, 5.05), True, pivot_note="Blender LeftArm = game RightArm (ramming fist)"),
            PartSpec("RightArm", "RightArm", (1.68, 0.0, 5.05), True, pivot_note="Blender RightArm = game LeftArm (shield)"),
            PartSpec("LeftLeg", "LeftLeg", (-0.74, 0.0, 2.04), True),
            PartSpec("RightLeg", "RightLeg", (0.74, 0.0, 2.04), True),
            PartSpec("GrateShield", "RightArm", (1.68, 0.0, 5.05), True),
            PartSpec("Chest", "Torso", (0.0, -0.78, 3.95), False, emissive=True, resting_color_hex="#4B7AA8"),
            PartSpec("ShieldGlow", "RightArm", (1.68, 0.0, 5.05), False, glow_slot="strike", resting_color_hex="#FFFFFF"),
        ),
        animation_poses={
            "BulwarkShove": "Braces furnace grate low charging straight forward with teal #18D6B0 glow.",
            "BulwarkSlam": "Heaves tower shield wide then slams rim outward in a 110-deg shockwave.",
        },
        builder=_build_grate_bulwark,
    ),
    "slag_sower": EnemySpec(
        enemy_id="slag_sower",
        display_name="SlagSower",
        role="Area-control foundryman (crucible tank + pouring ladle)",
        is_elite=False,
        floors_proposed="F9-F19",
        triangle_budget=3500,
        texture_budget=4,
        palette={"main": "#756862", "trim": "#A88A6B", "chest": "#B8491C", "tellTint": "#FF5C1C"},
        parts=(
            PartSpec("Torso", "Torso", (0.0, 0.0, 3.18), True),
            PartSpec("Head", "Head", (0.0, -0.1, 4.72), True),
            PartSpec("LeftArm", "LeftArm", (-1.36, 0.0, 4.38), True, pivot_note="Blender LeftArm = game RightArm (ladle)"),
            PartSpec("RightArm", "RightArm", (1.36, 0.0, 4.38), True, pivot_note="Blender RightArm = game LeftArm (skimmer)"),
            PartSpec("LeftLeg", "LeftLeg", (-0.56, 0.0, 1.86), True),
            PartSpec("RightLeg", "RightLeg", (0.56, 0.0, 1.86), True),
            PartSpec("SlagLadle", "LeftArm", (-1.36, 0.0, 4.38), True),
            PartSpec("Chest", "Torso", (0.0, -0.65, 3.25), False, emissive=True, resting_color_hex="#B8491C"),
            PartSpec("LadleGlow", "LeftArm", (-1.36, 0.0, 4.38), False, glow_slot="strike", resting_color_hex="#FFFFFF"),
        ),
        animation_poses={
            "SowerSlag": "Arcs overflowing ladle overhead flinging a bright ember-orange #FF5C1C slag ring.",
            "SowerScoop": "Rakes ladle wide across front 120 deg spilling slag outward.",
        },
        builder=_build_slag_sower,
    ),
}


# --------------------------- Pure-Python lighter seamless PBR textures ---------------------------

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


def generate_texture_pngs(enemy_id: str, size: int = 256, seed: int = 2026) -> dict[str, bytes]:
    spec = ENEMY_SPECS[enemy_id]
    c_main = hex_to_rgb(spec.palette["main"])
    c_trim = hex_to_rgb(spec.palette["trim"])
    seed_off = seed + sum(ord(ch) for ch in enemy_id) * 61

    rows_ma: list[bytes] = []
    rows_mr: list[bytes] = []
    rows_ta: list[bytes] = []
    rows_tr: list[bytes] = []
    for y in range(size):
        v = y / size
        ma = bytearray()
        mr = bytearray()
        ta = bytearray()
        tr = bytearray()
        for x in range(size):
            u = x / size
            n1 = _fbm(u, v, 8, 3, seed_off)
            n2 = _fbm(u, v, 16, 2, seed_off + 97)
            # Strict integer 2*pi periodic weave/hammering — zero seams, zero 2px grids
            wave = 0.08 * math.sin(2.0 * math.pi * (u * 2.0 + n1 * 0.25)) * math.cos(2.0 * math.pi * v * 2.0)
            wear = max(0.0, n2 - 0.50) * 2.0
            shade = 0.88 + (n1 - 0.5) * 0.78 + 0.22 * wear + wave
            r0 = _clamp_u8(c_main[0] * shade + 10.0)
            g0 = _clamp_u8(c_main[1] * shade + 9.0)
            b0 = _clamp_u8(c_main[2] * shade + 10.0)
            rg0 = _clamp_u8(152 + 68 * (1.0 - n1) - 26 * wear)
            ma.extend((r0, g0, b0))
            mr.extend((rg0, rg0, rg0))

            rivet = 1.0 if (((x % 32) - 16) ** 2 + ((y % 32) - 16) ** 2) < 9 else 0.0
            tshade = 0.88 + 0.54 * (n2 - 0.15) + 0.18 * rivet + wave * 0.9
            r1 = _clamp_u8(c_trim[0] * tshade + 10.0 * rivet + 6.0)
            g1 = _clamp_u8(c_trim[1] * tshade + 8.0 * rivet + 6.0)
            b1 = _clamp_u8(c_trim[2] * tshade + 6.0 * rivet + 6.0)
            rg1 = _clamp_u8(110 + 66 * (1.0 - n2) - 28 * rivet)
            ta.extend((r1, g1, b1))
            tr.extend((rg1, rg1, rg1))
        rows_ma.append(bytes(ma))
        rows_mr.append(bytes(mr))
        rows_ta.append(bytes(ta))
        rows_tr.append(bytes(tr))
    return {
        f"{enemy_id}_main_albedo.png": _encode_png_rgb(size, size, rows_ma),
        f"{enemy_id}_main_roughness.png": _encode_png_rgb(size, size, rows_mr),
        f"{enemy_id}_trim_albedo.png": _encode_png_rgb(size, size, rows_ta),
        f"{enemy_id}_trim_roughness.png": _encode_png_rgb(size, size, rows_tr),
    }


def build_enemy_meshes(enemy_id: str) -> dict[str, MeshBuilder]:
    meshes = ENEMY_SPECS[enemy_id].builder()
    min_z = min(min(v[2] for v in mb.verts) for mb in meshes.values())
    if abs(min_z) > 1e-6:
        for mb in meshes.values():
            mb.ground_shift_z(-min_z)
    return meshes


def blockout_summary(enemy_id: str) -> dict[str, Any]:
    spec = ENEMY_SPECS[enemy_id]
    meshes = build_enemy_meshes(enemy_id)
    spec_by_name = {p.name: p for p in spec.parts}
    parts_out: dict[str, Any] = {}
    weld_out: dict[str, list[float]] = {}
    weld_from_parent_out: dict[str, list[float]] = {}
    piv_deltas_out: dict[str, list[float]] = {}
    all_mins: list[list[float]] = []
    all_maxs: list[list[float]] = []
    total_tris = 0

    for p in spec.parts:
        mb = meshes[p.name]
        mn, mx = mb.bounds()
        tris = len(mb.tris)
        total_tris += tris
        all_mins.append(mn)
        all_maxs.append(mx)
        parent_piv = spec_by_name[p.parent_limb].pivot_blender
        w_part = compute_weld_offset_roblox(mn, mx, p.pivot_blender)
        w_parent = compute_weld_offset_roblox(mn, mx, parent_piv)
        p_delta = blender_to_roblox_vec((
            p.pivot_blender[0] - parent_piv[0],
            p.pivot_blender[1] - parent_piv[1],
            p.pivot_blender[2] - parent_piv[2],
        ))
        weld_out[p.name] = w_part
        weld_from_parent_out[p.name] = w_parent
        piv_deltas_out[p.name] = p_delta
        parts_out[p.name] = {
            "parentLimb": p.parent_limb,
            "pivotBlender": list(p.pivot_blender),
            "pivotRoblox": blender_to_roblox_vec(p.pivot_blender),
            "bboxMinBlender": mn,
            "bboxMaxBlender": mx,
            "plannedWeldOffsetRoblox": w_part,
            "plannedWeldOffsetFromParentLimbRoblox": w_parent,
            "accessoryPivotMinusParentPivotRoblox": p_delta,
            "builtTriangles": tris,
            "textured": p.textured,
            "emissive": p.emissive,
            "glowSlot": p.glow_slot,
            "restingColorHex": p.resting_color_hex,
            "pivotNote": p.pivot_note,
        }

    width = round(max(mx[0] for mx in all_maxs) - min(mn[0] for mn in all_mins), 4)
    depth = round(max(mx[1] for mx in all_maxs) - min(mn[1] for mn in all_mins), 4)
    height = round(max(mx[2] for mx in all_maxs), 4)
    feet_min_z = round(min(mn[2] for mn in all_mins), 4)
    return {
        "assetId": spec.enemy_id,
        "displayName": spec.display_name,
        "status": "SCULPTED_V2_UNTESTED_IN_BLENDER",
        "boundsBasis": "EXACT_SCULPTED_VERTEX_BOUNDS",
        "role": spec.role,
        "isElite": spec.is_elite,
        "floorsProposed": spec.floors_proposed,
        "facingBlender": "-Y",
        "units": "1 Blender unit = 1 Roblox stud (Z up)",
        "widthStuds": width,
        "depthStuds": depth,
        "heightStuds": height,
        "footprintStuds": f"{width:.3f}W x {depth:.3f}D",
        "feetMinZ": feet_min_z,
        "builtTriangles": total_tris,
        "triangleBudget": spec.triangle_budget,
        "textureBudget": spec.texture_budget,
        "palette": spec.palette,
        "parts": parts_out,
        "weldOffsetsRoblox": weld_out,
        "weldOffsetsFromParentLimbRoblox": weld_from_parent_out,
        "accessoryPivotDeltasRoblox": piv_deltas_out,
        "animationPoses": spec.animation_poses,
    }


# --------------------------- Blender 5.3.1 emission ---------------------------

def _hex_rgba(h: str) -> tuple[float, float, float, float]:
    h = h.lstrip("#")
    s = [int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]
    lin = lambda c: c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (lin(s[0]), lin(s[1]), lin(s[2]), 1.0)


def _clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _make_textured_mat(name: str, albedo_path: Path, rough_path: Path, metallic: float = 0.28) -> Any:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if not bsdf:
        return mat
    bsdf.inputs["Metallic"].default_value = metallic
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (1.5, 1.5, 1.0)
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


def _make_untextured_mat(name: str, hex_code: str, emission_strength: float = 0.0, roughness: float = 0.45) -> Any:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = _hex_rgba(hex_code)
        bsdf.inputs["Roughness"].default_value = roughness
        if emission_strength > 0.0:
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
                loop[uv].uv = (co.x * 0.45, co.y * 0.45)
            elif ax >= ay:
                loop[uv].uv = (co.y * 0.45, co.z * 0.45)
            else:
                loop[uv].uv = (co.x * 0.45, co.z * 0.45)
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


def _generate_one(enemy_id: str, out_dir: Path, seed: int) -> dict[str, Any]:
    if not IN_BLENDER:
        raise RuntimeError("Blender (bpy) is required for mesh generation; use --print-blockout-json offline.")
    _clear_scene()
    spec = ENEMY_SPECS[enemy_id]
    ed = out_dir / enemy_id
    tex_dir = ed / "textures"
    exp_dir = ed / "exports"
    tex_dir.mkdir(parents=True, exist_ok=True)
    exp_dir.mkdir(parents=True, exist_ok=True)

    pngs = generate_texture_pngs(enemy_id, size=256, seed=seed)
    for fn, data in pngs.items():
        (tex_dir / fn).write_bytes(data)

    mats = {
        "main": _make_textured_mat(f"{enemy_id}_main", tex_dir / f"{enemy_id}_main_albedo.png", tex_dir / f"{enemy_id}_main_roughness.png", metallic=0.24),
        "trim": _make_textured_mat(f"{enemy_id}_trim", tex_dir / f"{enemy_id}_trim_albedo.png", tex_dir / f"{enemy_id}_trim_roughness.png", metallic=0.48),
        "chest": _make_untextured_mat(f"{enemy_id}_chest", spec.palette["chest"], emission_strength=3.8, roughness=0.28),
        "glow": _make_untextured_mat(f"{enemy_id}_tell_glow", "#FFFFFF", emission_strength=0.0, roughness=0.50),
    }

    col = bpy.data.collections.new(enemy_id)
    bpy.context.scene.collection.children.link(col)
    meshes = build_enemy_meshes(enemy_id)
    objs = [
        _emit_blender_obj(
            p.name,
            meshes[p.name],
            (mats["main"], mats["trim"]) if p.textured else ((mats["chest"],) if p.name == "Chest" else (mats["glow"],)),
            col,
        )
        for p in spec.parts
    ]

    tris = sum(len(o.data.polygons) for o in objs)
    min_z = min(min(v.co.z for v in o.data.vertices) for o in objs)
    blend_path = exp_dir / f"{enemy_id}.blend"
    glb_path = exp_dir / f"{enemy_id}.glb"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))
    _safe_gltf(glb_path, objs)

    manifest = blockout_summary(enemy_id)
    manifest["status"] = "GENERATED_IN_BLENDER"
    manifest["measuredTriangles"] = tris
    manifest["measuredFeetMinZ"] = round(float(min_z), 4)
    manifest["files"] = {"blend": str(blend_path), "glb": str(glb_path), "textures": sorted(pngs.keys())}
    (ed / "PROPOSED_IMPORT_MANIFEST.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return manifest


def parse_args(argv: list[str]) -> argparse.Namespace:
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    parser = argparse.ArgumentParser(description="ART-07 V2 Group 1 enemy generator")
    parser.add_argument("--enemy", choices=("all",) + DEFAULT_ENEMIES, default="all")
    parser.add_argument("--out-dir", default="/tmp/ascend-test/art07_v2_group1")
    parser.add_argument("--seed", type=int, default=2026)
    parser.add_argument("--print-blockout-json", action="store_true")
    return parser.parse_args(argv)


def main() -> None:
    args = parse_args(sys.argv[1:])
    targets = list(DEFAULT_ENEMIES) if args.enemy == "all" else [args.enemy]
    if args.print_blockout_json:
        payload = {eid: blockout_summary(eid) for eid in targets}
        print(json.dumps(payload, indent=2))
        return
    out_dir = Path(args.out_dir)
    results = [_generate_one(eid, out_dir, args.seed) for eid in targets]
    print(json.dumps({"generated": [r["assetId"] for r in results], "count": len(results)}, indent=2))


if __name__ == "__main__":
    main()
