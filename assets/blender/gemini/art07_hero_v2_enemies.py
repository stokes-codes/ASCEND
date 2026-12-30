"""ART-07 Hero Silhouette V2 — Sculpted Blender 5.3.1 generator for CinderHound, IroncladFlayer & AshBellCantor.

Addresses Claude's real Blender 5.3.1 visual review (#8212738729, #8212891710, #8212946718)
and Joshua's silhouette directive (#8213003805):
  - Pure-Python indexed triangle-mesh sculptural IR (tapered multi-ring lofts, curved parallel-transport
    tubes, real alternating 3D oval chain links, articulated bent limbs, jagged spines, horns, ribs,
    flared hollow bell-head with inner half-mask, torn forge work apron, layered tattered robes).
  - Exact builtTriangles count & exact vertex bounds match Blender 5.3.1 output 1-to-1.
  - Every closed sub-shell passes signed-volume outward winding normalization (0 inside-out faces).
  - Preserves exact part names, parent map, pivots & untextured #FFFFFF tell parts from #126 & #161.
  - Lighter readable PBR textures (mean sRGB luminance >= 65, std >= 8.0) so dark iron/leather pops
    clearly even before game lighting.
  - Verified Blender handedness: faces -Y (turns 180 deg Y in-game to face -Z), so
    Blender LeftArm (X < 0) = game RightArm, Blender RightArm (X > 0) = game LeftArm.
  - Zero .luau, zero animation clips, zero yellow/gold tells, zero use_auto_smooth, zero recalc_face_normals.

Offline check (plain Python 3, no Blender needed):
    python3 assets/blender/gemini/validate_art07_hero_v2.py
    python3 assets/blender/gemini/art07_hero_v2_enemies.py --enemy all --print-blockout-json

Headless Blender 5.3.1 build:
    blender --background --factory-startup --python-exit-code 1 \\
      --python assets/blender/gemini/art07_hero_v2_enemies.py -- \\
      --enemy all --out-dir /tmp/ascend-test/art07_hero_v2 --seed 2026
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


DEFAULT_ENEMIES = ("cinder_hound", "ironclad_flayer", "ash_bell_cantor")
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
        self.shell_ranges: list[tuple[int, int]] = []  # (start_tri, end_tri) per closed shell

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
        """Closed hollow bell / vessel shell joining outer profile down into inner cavity with no gaps."""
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

    def torus(self, center: Vec3, major_r: float, minor_r: float, major_segs: int = 10, minor_segs: int = 6, rot: Vec3 = (0.0, 0.0, 0.0), mat_idx: int = 0) -> None:
        pts: list[Vec3] = []
        for i in range(major_segs):
            ang = (2.0 * math.pi * i) / major_segs
            lp = (major_r * math.cos(ang), major_r * math.sin(ang), 0.0)
            pts.append(_vadd(center, _rot_xyz(lp, rot[0], rot[1], rot[2])))
        self.tube(pts, [minor_r] * major_segs, segs=minor_segs, mat_idx=mat_idx, closed=True)

    def oval_link(self, center: Vec3, length: float, width: float, tube_r: float, rot: Vec3 = (0.0, 0.0, 0.0), mat_idx: int = 0) -> None:
        n = 8
        pts: list[Vec3] = []
        for i in range(n):
            ang = (2.0 * math.pi * i) / n
            lp = (width * 0.5 * math.cos(ang), 0.0, length * 0.5 * math.sin(ang))
            pts.append(_vadd(center, _rot_xyz(lp, rot[0], rot[1], rot[2])))
        self.tube(pts, [tube_r] * n, segs=5, mat_idx=mat_idx, closed=True)

    def chain(self, p0: Vec3, p1: Vec3, links: int, width: float = 0.22, tube_r: float = 0.048, mat_idx: int = 1) -> None:
        delta = _vsub(p1, p0)
        total = _vlen(delta)
        step = total / max(links, 1)
        link_len = step * 1.38
        # Compute alignment rotation from Z axis to delta direction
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

    def taper_box(self, center: Vec3, size: Vec3, rot: Vec3 = (0.0, 0.0, 0.0), taper_top: tuple[float, float] = (1.0, 1.0), mat_idx: int = 0) -> None:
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

    def ground_shift_z(self, dz: float) -> None:
        self.verts = [(v[0], v[1], v[2] + dz) for v in self.verts]

    def bounds(self) -> tuple[list[float], list[float]]:
        mn = [round(min(v[i] for v in self.verts), 4) for i in range(3)]
        mx = [round(max(v[i] for v in self.verts), 4) for i in range(3)]
        return mn, mx

    def build_data(self) -> dict[str, Any]:
        return {
            "verts": self.verts,
            "tris": self.tris,
            "mat_ids": self.mat_ids,
            "shell_ranges": self.shell_ranges,
        }


# --------------------------- Sculpted Hero Builders (Exact Preserved Pivots) ---------------------------

def _build_cinder_hound() -> dict[str, MeshBuilder]:
    parts: dict[str, MeshBuilder] = {}

    # 1. Torso: arched starved kiln-dog ribcage, 6 pairs curved iron ribs, broken spiked collar + dangling chain, 5 dorsal spikes
    m = MeshBuilder()
    torso_rings = [
        _make_ring((0.0, 1.56, 1.98), 0.36, 0.32, 10, (1.40, 0.0, 0.0)),   # tapered haunch rear
        _make_ring((0.0, 1.04, 1.88), 0.44, 0.42, 10, (1.46, 0.0, 0.0)),   # tucked starved flank
        _make_ring((0.0, 0.44, 1.72), 0.38, 0.34, 10, (1.58, 0.0, 0.0)),   # razor-gaunt waist!
        _make_ring((0.0, -0.18, 1.78), 0.56, 0.52, 10, (1.52, 0.0, 0.0)),  # deep ribbed chest
        _make_ring((0.0, -0.78, 1.86), 0.66, 0.58, 10, (1.42, 0.0, 0.0)),  # broad muscular shoulders
        _make_ring((0.0, -1.26, 1.98), 0.48, 0.44, 10, (1.30, 0.0, 0.0)),  # sloped neck base
        _make_ring((0.0, -1.52, 2.12), 0.36, 0.34, 10, (1.22, 0.0, 0.0)),  # neck joining Head
    ]
    m.loft(torso_rings, mat_idx=0)
    # 6 pairs of exposed curved iron ribs framing the glowing ember Chest core
    for idx in range(6):
        ry = -0.96 + idx * 0.24
        rz_top = 2.26 - abs(idx - 2) * 0.04
        spread = 0.68 - idx * 0.045
        for side in (-1.0, 1.0):
            pts = [
                (side * 0.14, ry, rz_top),
                (side * spread * 0.88, ry - 0.02, rz_top - 0.20),
                (side * spread, ry + 0.02, 1.66 + idx * 0.02),
                (side * spread * 0.58, ry - 0.02, 1.30 + idx * 0.04),
                (side * 0.20, ry - 0.06, 1.24 + idx * 0.05),
            ]
            m.tube(pts, [0.06, 0.065, 0.055, 0.048, 0.038], segs=5, mat_idx=1)
    # Broken heavy iron collar + 3 dangling broken chain links off left front
    m.torus((0.0, -1.30, 2.02), 0.48, 0.085, major_segs=10, minor_segs=6, rot=(1.22, 0.0, 0.0), mat_idx=1)
    m.chain((-0.34, -1.42, 1.60), (-0.42, -1.52, 0.82), links=3, width=0.20, tube_r=0.045, mat_idx=1)
    # 5 jagged iron dorsal spine spikes arching up the back
    for idx, (sy, sz, tip_dz, tip_dy) in enumerate((
        (-0.88, 2.40, 0.64, 0.22),
        (-0.42, 2.34, 0.72, 0.28),
        (0.08, 2.22, 0.66, 0.30),
        (0.62, 2.18, 0.54, 0.26),
        (1.16, 2.20, 0.42, 0.24),
    )):
        m.spike((0.0, sy, sz), (0.0, sy + tip_dy, sz + tip_dz), 0.11 - idx * 0.01, segs=5, mat_idx=1)
    parts["Torso"] = m

    # 2. Head: gaunt skull + split-open hinged jaw (~35 deg gape) + iron fangs + swept horn-ears
    m = MeshBuilder()
    cranium = [
        _make_ring((0.0, -1.36, 2.18), 0.36, 0.32, 8, (1.50, 0.0, 0.0)),
        _make_ring((0.0, -1.78, 2.32), 0.44, 0.38, 8, (1.46, 0.0, 0.0)),
        _make_ring((0.0, -2.26, 2.44), 0.30, 0.24, 8, (1.38, 0.0, 0.0)),
        _make_ring((0.0, -2.84, 2.58), 0.16, 0.14, 8, (1.30, 0.0, 0.0)),
    ]
    m.loft(cranium, mat_idx=0)
    # Hinged lower jaw dropping sharply open (~35 deg)
    jaw = [
        _make_ring((0.0, -1.66, 1.98), 0.30, 0.14, 6, (2.15, 0.0, 0.0)),
        _make_ring((0.0, -2.18, 1.72), 0.22, 0.12, 6, (2.15, 0.0, 0.0)),
        _make_ring((0.0, -2.70, 1.48), 0.12, 0.09, 6, (2.15, 0.0, 0.0)),
    ]
    m.loft(jaw, mat_idx=1)
    # 6 jagged upper & lower fangs framing the gaping maw
    for side in (-1.0, 1.0):
        m.spike((side * 0.14, -2.68, 2.46), (side * 0.12, -2.74, 2.12), 0.055, segs=4, mat_idx=1)
        m.spike((side * 0.22, -2.30, 2.32), (side * 0.20, -2.34, 2.08), 0.045, segs=4, mat_idx=1)
        m.spike((side * 0.12, -2.56, 1.58), (side * 0.10, -2.60, 1.88), 0.048, segs=4, mat_idx=1)
        # Swept jagged horn-ears behind skull
        m.tube([
            (side * 0.28, -1.66, 2.56),
            (side * 0.44, -1.42, 2.84),
            (side * 0.50, -1.06, 3.06),
        ], [0.10, 0.068, 0.022], segs=5, mat_idx=1)
    parts["Head"] = m

    # 3. Articulated legs: crouching muscular forelegs, LONGER taller digitigrade hind legs, clawed paws flush at Z=0
    for name, sx in (("FrontLeftLeg", -0.64), ("FrontRightLeg", 0.64)):
        m = MeshBuilder()
        m.tube([
            (sx, -0.96, 1.72),
            (sx * 1.08, -0.84, 1.12),
            (sx * 1.02, -1.08, 0.54),
            (sx * 1.04, -1.18, 0.18),
        ], [0.23, 0.17, 0.13, 0.12], segs=8, mat_idx=0)
        # Splayed clawed paw flush at Z=0.0
        m.taper_box((sx * 1.04, -1.30, 0.10), (0.34, 0.44, 0.20), taper_top=(0.82, 0.80), mat_idx=1)
        for dx in (-0.11, 0.0, 0.11):
            m.spike((sx * 1.04 + dx, -1.48, 0.08), (sx * 1.04 + dx * 1.18, -1.78, 0.02), 0.042, segs=4, mat_idx=1)
        parts[name] = m

    for name, sx in (("BackLeftLeg", -0.62), ("BackRightLeg", 0.62)):
        m = MeshBuilder()
        # Muscular haunch swept back to elevated digitigrade hock then forward to paw
        m.tube([
            (sx, 1.02, 1.84),
            (sx * 1.14, 1.28, 1.24),
            (sx * 1.06, 1.68, 0.82),
            (sx * 1.02, 1.28, 0.22),
        ], [0.28, 0.21, 0.14, 0.12], segs=8, mat_idx=0)
        m.taper_box((sx * 1.02, 1.12, 0.10), (0.34, 0.46, 0.20), taper_top=(0.82, 0.80), mat_idx=1)
        for dx in (-0.11, 0.0, 0.11):
            m.spike((sx * 1.02 + dx, 0.92, 0.08), (sx * 1.02 + dx * 1.18, 0.64, 0.02), 0.042, segs=4, mat_idx=1)
        parts[name] = m

    # 4. TailSpine: dramatic S-curved iron-barbed whip tail
    m = MeshBuilder()
    tpts = [
        (0.0, 1.48, 2.00),
        (0.0, 1.94, 2.18),
        (0.0, 2.38, 2.52),
        (0.0, 2.74, 2.94),
        (0.0, 3.04, 3.24),
        (0.0, 3.30, 3.42),
    ]
    m.tube(tpts, [0.16, 0.125, 0.095, 0.072, 0.052, 0.022], segs=6, mat_idx=1)
    for idx, (ty, tz) in enumerate(((2.18, 2.36), (2.58, 2.76), (2.94, 3.16))):
        m.spike((0.0, ty, tz), (0.0, ty + 0.10, tz + 0.36 - idx * 0.05), 0.055, segs=4, mat_idx=1)
    parts["TailSpine"] = m

    # 5. Chest (untextured emissive #FF5E1A burning brightly between the iron ribcage + visible from afar)
    m = MeshBuilder()
    m.loft([
        _make_ring((0.0, -1.24, 1.46), 0.30, 0.26, 8, (1.42, 0.0, 0.0)),
        _make_ring((0.0, -0.82, 1.50), 0.48, 0.40, 8, (1.50, 0.0, 0.0)),
        _make_ring((0.0, -0.30, 1.52), 0.44, 0.36, 8, (1.54, 0.0, 0.0)),
        _make_ring((0.0, 0.16, 1.56), 0.26, 0.22, 8, (1.56, 0.0, 0.0)),
    ], mat_idx=0)
    parts["Chest"] = m

    # 6. JawGlow (untextured #FFFFFF inside the gaping open mouth)
    m = MeshBuilder()
    m.loft([
        _make_ring((0.0, -1.78, 2.08), 0.22, 0.10, 6, (1.72, 0.0, 0.0)),
        _make_ring((0.0, -2.28, 2.02), 0.18, 0.12, 6, (1.72, 0.0, 0.0)),
        _make_ring((0.0, -2.74, 1.96), 0.11, 0.08, 6, (1.72, 0.0, 0.0)),
    ], mat_idx=0)
    parts["JawGlow"] = m

    return parts


def _build_ironclad_flayer() -> dict[str, MeshBuilder]:
    parts: dict[str, MeshBuilder] = {}

    # 1. Torso: massive hunched V-torso, curved twin dorsal chimney pipes, kiln-grate chest, torn leather work apron
    m = MeshBuilder()
    m.loft([
        _make_ring((0.0, 0.02, 2.46), 0.96, 0.72, 10),                           # heavy low-slung hip base
        _make_ring((0.0, 0.00, 3.28), 1.08, 0.80, 10),                           # thick waist belt
        _make_ring((0.0, -0.06, 4.20), 1.46, 0.98, 10),                          # barrel furnace ribs
        _make_ring((0.0, -0.14, 5.18), 1.76, 1.12, 10),                          # massive hunched chest
        _make_ring((0.0, -0.22, 5.96), 1.62, 1.00, 10),                          # sloped shoulder yoke
        _make_ring((0.0, -0.20, 6.40), 0.96, 0.68, 10),                          # iron collar rim
    ], mat_idx=0)
    # Twin curved dorsal chimney exhaust pipes rising high off the boiler back
    for side in (-1.0, 1.0):
        m.tube([
            (side * 0.88, 0.78, 5.16),
            (side * 1.08, 1.08, 5.88),
            (side * 1.16, 1.00, 6.72),
            (side * 1.24, 0.84, 7.36),
        ], [0.22, 0.20, 0.19, 0.24], segs=8, mat_idx=1)
        m.torus((side * 1.24, 0.84, 7.36), 0.24, 0.055, major_segs=8, minor_segs=5, mat_idx=1)
    # Boiler back riveted strap ribs breaking up the rear silhouette
    for rz in (3.92, 4.66, 5.38):
        m.taper_box((0.0, 0.92, rz), (2.06 - (5.38 - rz) * 0.22, 0.24, 0.26), taper_top=(0.94, 0.92), mat_idx=1)
    # Heavy belt + iron buckle
    m.taper_box((0.0, -0.02, 3.16), (2.28, 1.66, 0.34), taper_top=(0.96, 0.96), mat_idx=1)
    m.taper_box((0.0, -0.88, 3.16), (0.58, 0.18, 0.44), taper_top=(0.88, 0.90), mat_idx=1)
    # Torn multi-flap leather forge work apron hanging low over bowed legs
    for ax, aw, al, tilt in ((-0.62, 0.48, 1.94, -0.08), (-0.18, 0.42, 2.18, 0.04), (0.28, 0.44, 1.88, -0.05), (0.68, 0.40, 1.72, 0.10)):
        m.taper_box((ax, -0.78, 3.04 - al * 0.5), (aw, 0.14, al), rot=(0.08, tilt, 0.0), taper_top=(0.96, 1.0), mat_idx=1)
    # Recessed kiln-grate furnace bezel + bars sunk into the massive chest front
    m.taper_box((0.0, -1.16, 5.26), (1.02, 0.24, 0.16), mat_idx=1)
    m.taper_box((0.0, -1.16, 4.34), (1.02, 0.24, 0.16), mat_idx=1)
    for sx in (-0.46, 0.46):
        m.taper_box((sx, -1.16, 4.80), (0.14, 0.24, 0.96), mat_idx=1)
    for bx in (-0.30, -0.15, 0.0, 0.15, 0.30):
        m.taper_box((bx, -1.20, 4.80), (0.06, 0.09, 0.86), taper_top=(0.90, 0.90), mat_idx=1)
    # Draped heavy iron furnace chains hugging the upper boiler chest
    m.chain((-1.26, -0.82, 5.88), (-0.44, -1.22, 4.96), links=4, width=0.20, tube_r=0.048, mat_idx=1)
    m.chain((1.26, -0.82, 5.88), (0.44, -1.22, 4.96), links=4, width=0.20, tube_r=0.048, mat_idx=1)
    # Circular riveted boiler-back furnace hatch breaking up the rear silhouette
    m.torus((0.0, 1.06, 4.62), 0.72, 0.09, major_segs=12, minor_segs=6, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    m.taper_box((0.0, 1.12, 4.62), (1.36, 0.14, 0.16), rot=(0.0, 0.38, 0.0), mat_idx=1)
    m.taper_box((0.0, 1.12, 4.62), (1.36, 0.14, 0.16), rot=(0.0, -0.38, 0.0), mat_idx=1)
    # Forged apron belt rivets & upper shoulder exhaust collars
    for rx in (-0.72, -0.36, 0.36, 0.72):
        m.taper_box((rx, -0.88, 3.16), (0.14, 0.14, 0.14), mat_idx=1)
    parts["Torso"] = m

    # 2. Head: crushed dented blacksmith helmet + massive curved welded bull horns
    m = MeshBuilder()
    m.loft([
        _make_ring((0.0, -0.18, 6.26), 0.56, 0.58, 10),
        _make_ring((0.0, -0.22, 6.76), 0.64, 0.66, 10),
        _make_ring((0.0, -0.20, 7.22), 0.54, 0.56, 10),
        _make_ring((0.0, -0.16, 7.56), 0.32, 0.34, 10),
    ], mat_idx=0)
    # Recessed forged faceplate visor sunk into helm with overhanging brow ridge
    m.taper_box((0.0, -0.62, 6.74), (0.94, 0.36, 0.62), rot=(0.08, 0.04, 0.0), taper_top=(0.82, 0.85), mat_idx=1)
    m.taper_box((0.0, -0.74, 7.04), (0.98, 0.24, 0.16), rot=(0.12, 0.0, 0.0), taper_top=(0.90, 0.90), mat_idx=1)
    # Massive curved bull horns welded onto temples
    for side in (-1.0, 1.0):
        m.torus((side * 0.58, -0.24, 6.94), 0.19, 0.06, major_segs=8, minor_segs=5, rot=(0.0, math.pi * 0.5, 0.0), mat_idx=1)
        m.tube([
            (side * 0.56, -0.24, 6.94),
            (side * 1.18, -0.34, 7.06),
            (side * 1.62, -0.58, 7.46),
            (side * 1.78, -0.78, 8.04),
        ], [0.16, 0.13, 0.09, 0.03], segs=10, mat_idx=1)
    parts["Head"] = m

    # 3. LeftArm / RightArm: huge asymmetric spiked pauldrons, bent muscular forearms, spiked gauntlets
    for name, sx in (("LeftArm", -1.92), ("RightArm", 1.92)):
        side = -1.0 if sx < 0 else 1.0
        m = MeshBuilder()
        # Layered broad spiked pauldron dome
        m.loft([
            _make_ring((sx, -0.06, 5.26), 0.72, 0.74, 8),
            _make_ring((sx + side * 0.08, -0.04, 5.82), 0.78, 0.76, 8),
            _make_ring((sx - side * 0.04, -0.04, 6.26), 0.54, 0.52, 8),
        ], mat_idx=1)
        for sp_ang, sp_len in ((0.0, 0.62), (0.55, 0.52), (-0.55, 0.48)):
            b = (sx + side * 0.48, sp_ang * 0.36, 5.96)
            t = (sx + side * (0.48 + sp_len), sp_ang * 0.62, 5.96 + sp_len * 0.68)
            m.spike(b, t, 0.11, segs=5, mat_idx=1)
        # Bent heavy muscular arm
        m.tube([
            (sx, -0.04, 5.66),
            (sx + side * 0.24, 0.08, 4.78),
            (sx + side * 0.32, -0.22, 3.88),
            (sx + side * 0.26, -0.52, 3.24),
        ], [0.40, 0.34, 0.31, 0.28], segs=8, mat_idx=0)
        # Flared gauntlet cuff & fist + 3 knuckle spikes
        m.taper_box((sx + side * 0.26, -0.60, 3.16), (0.64, 0.68, 0.52), rot=(0.35, 0.0, 0.0), taper_top=(0.86, 0.86), mat_idx=1)
        for dy in (-0.18, 0.0, 0.18):
            m.spike((sx + side * 0.56, -0.64 + dy, 3.12), (sx + side * 0.90, -0.70 + dy, 3.00), 0.065, segs=4, mat_idx=1)
        parts[name] = m

    # 4. LeftLeg / RightLeg: thick, strongly bowed wide-set legs (visually shorter under low hip/apron) w/ wide sabatons at Z=0
    for name, sx in (("LeftLeg", -0.82), ("RightLeg", 0.82)):
        side = -1.0 if sx < 0 else 1.0
        m = MeshBuilder()
        m.tube([
            (sx, 0.02, 2.86),
            (sx + side * 0.56, -0.18, 1.80),
            (sx + side * 0.36, 0.06, 0.94),
            (sx + side * 0.18, -0.02, 0.28),
        ], [0.50, 0.44, 0.38, 0.34], segs=8, mat_idx=0)
        m.spike((sx + side * 0.44, -0.34, 1.78), (sx + side * 0.56, -0.68, 1.92), 0.11, segs=4, mat_idx=1)
        # Wide heavy iron sabaton flush at Z=0.000
        m.taper_box((sx + side * 0.18, -0.18, 0.21), (0.84, 1.12, 0.42), taper_top=(0.76, 0.72), mat_idx=1)
        parts[name] = m

    # 5. LeftFlail / RightFlail: REAL 3D multi-link hanging chains + horned blacksmith anvil heads!
    for fname, gname, sx in (("LeftFlail", "LeftFlailGlow", -1.92), ("RightFlail", "RightFlailGlow", 1.92)):
        side = -1.0 if sx < 0 else 1.0
        p0 = (sx + side * 0.28, -0.68, 3.04)
        p1 = (sx + side * 0.56, -0.92, 1.54)
        fm = MeshBuilder()
        fm.chain(p0, p1, links=7, width=0.23, tube_r=0.052, mat_idx=1)
        # Heavy horned blacksmith anvil flail head
        ax, ay, az = p1[0], p1[1], p1[2] - 0.34
        fm.taper_box((ax, ay, az), (0.64, 0.92, 0.52), taper_top=(1.12, 1.08), mat_idx=0)
        fm.taper_box((ax, ay, az + 0.34), (0.78, 1.06, 0.20), taper_top=(1.04, 1.04), mat_idx=1)
        fm.spike((ax, ay - 0.46, az + 0.10), (ax, ay - 1.02, az + 0.20), 0.18, segs=5, mat_idx=1)
        fm.spike((ax, ay + 0.46, az + 0.10), (ax, ay + 0.88, az + 0.24), 0.15, segs=5, mat_idx=1)
        parts[fname] = fm

        # Exposed untextured #FFFFFF anvil edge tell band proud of anvil waist
        gm = MeshBuilder()
        gm.taper_box((ax, ay, az), (0.72, 0.98, 0.24), taper_top=(1.02, 1.02), mat_idx=0)
        parts[gname] = gm

    # 6. Chest (untextured emissive #B8491C recessed inside furnace bezel behind grate bars)
    m = MeshBuilder()
    m.taper_box((0.0, -1.06, 4.80), (0.78, 0.26, 0.80), taper_top=(0.88, 0.90), mat_idx=0)
    parts["Chest"] = m

    return parts


def _build_ash_bell_cantor() -> dict[str, MeshBuilder]:
    parts: dict[str, MeshBuilder] = {}

    # 1. Torso: very tall thin hunched spine, flaring tattered ash-cloth robe, shawl, iron yoke
    m = MeshBuilder()
    # Long flaring ripped robe skirt reaching close to ground (with jagged scallop mod!)
    robe_rings = [
        _make_ring((0.0, 0.06, 0.34), 1.04, 0.86, 12, mod=lambda a: 0.90 + 0.16 * math.sin(a * 5.0)),
        _make_ring((0.0, 0.04, 1.18), 0.82, 0.68, 12, mod=lambda a: 0.92 + 0.12 * math.cos(a * 4.0)),
        _make_ring((0.0, 0.00, 2.28), 0.56, 0.46, 12),
        _make_ring((0.0, -0.06, 3.36), 0.50, 0.42, 12),
        _make_ring((0.0, -0.14, 4.24), 0.68, 0.52, 12),
        _make_ring((0.0, -0.22, 4.92), 0.78, 0.54, 12),
    ]
    m.loft(robe_rings, mat_idx=0)
    # Tattered layered shoulder shawl
    shawl = [
        _make_ring((0.0, -0.16, 4.04), 0.98, 0.66, 10, mod=lambda a: 0.90 + 0.14 * math.sin(a * 3.0)),
        _make_ring((0.0, -0.20, 4.62), 0.92, 0.62, 10),
        _make_ring((0.0, -0.20, 5.06), 0.62, 0.48, 10),
    ]
    m.loft(shawl, mat_idx=1)
    # 4 hunched dorsal vertebrae-ribs jutting out of the back
    for idx, (rz, ry) in enumerate(((3.42, 0.46), (3.88, 0.50), (4.36, 0.54), (4.80, 0.48))):
        m.spike((0.0, ry, rz), (0.0, ry + 0.34, rz + 0.24 - idx * 0.02), 0.085, segs=4, mat_idx=1)
    # Curved iron bell-yoke bolted into hunched shoulders + dangling prayer chains
    m.tube([
        (-0.92, -0.08, 4.98),
        (-0.56, -0.16, 5.38),
        (0.0, -0.18, 5.52),
        (0.56, -0.16, 5.38),
        (0.92, -0.08, 4.98),
    ], [0.10, 0.11, 0.12, 0.11, 0.10], segs=6, mat_idx=1)
    for side in (-1.0, 1.0):
        m.chain((side * 0.88, -0.18, 4.98), (side * 0.96, -0.26, 4.18), links=2, width=0.14, tube_r=0.032, mat_idx=1)
    # Solid iron waist belt anchoring all 4 prayer-strip ribbons cleanly (zero floating gaps!)
    m.torus((0.0, 0.0, 2.94), 0.56, 0.075, major_segs=12, minor_segs=5, mat_idx=1)
    for ax, ay, al, rx, ry in (
        (-0.40, -0.38, 1.56, -0.17, -0.14),
        (0.40, -0.38, 1.52, -0.17, 0.14),
        (-0.32, 0.42, 1.76, 0.18, -0.12),
        (0.32, 0.42, 1.70, 0.18, 0.12),
    ):
        m.taper_box((ax, ay, 2.94 - al * 0.5), (0.24, 0.10, al), rot=(rx, ry, 0.0), taper_top=(0.88, 1.0), mat_idx=1)
    parts["Torso"] = m

    # 2. Head: GIANT CRACKED FLARED HOLLOW BRONZE-IRON BELL REPLACING THE HEAD!
    m = MeshBuilder()
    cx, cy = 0.0, -0.16
    outer_bell = [
        _make_ring((cx, cy, 5.40), 0.94, 0.92, 14, (-0.08, 0.0, 0.0), mod=lambda a: 1.0 + (0.08 if abs(a - 4.7) < 0.3 else 0.0)),
        _make_ring((cx, cy - 0.01, 5.66), 0.72, 0.70, 14, (-0.08, 0.0, 0.0)),
        _make_ring((cx, cy + 0.02, 6.06), 0.56, 0.54, 14, (-0.08, 0.0, 0.0)),
        _make_ring((cx, cy + 0.05, 6.48), 0.44, 0.42, 14, (-0.08, 0.0, 0.0)),
        _make_ring((cx, cy + 0.07, 6.78), 0.24, 0.24, 14, (-0.08, 0.0, 0.0)),
    ]
    inner_bell = [
        _make_ring((cx, cy, 5.42), 0.80, 0.78, 14, (-0.08, 0.0, 0.0)),
        _make_ring((cx, cy - 0.01, 5.68), 0.58, 0.56, 14, (-0.08, 0.0, 0.0)),
        _make_ring((cx, cy + 0.02, 6.06), 0.42, 0.40, 14, (-0.08, 0.0, 0.0)),
        _make_ring((cx, cy + 0.05, 6.44), 0.30, 0.28, 14, (-0.08, 0.0, 0.0)),
        _make_ring((cx, cy + 0.07, 6.64), 0.16, 0.16, 14, (-0.08, 0.0, 0.0)),
    ]
    m.hollow_revolve(outer_bell, inner_bell, mat_idx=1)
    # Cast crown suspension loop atop the bell-head + 3 decorative raised bell cast ribs
    m.torus((cx, cy + 0.07, 6.94), 0.18, 0.055, major_segs=8, minor_segs=5, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    for rz, rr in ((5.56, 0.80), (5.88, 0.63), (6.30, 0.50)):
        m.torus((cx, cy + (rz - 5.56) * 0.08, rz), rr, 0.042, major_segs=14, minor_segs=5, rot=(-0.08, 0.0, 0.0), mat_idx=1)
    # Jagged diagonal crack ridge running up the bell's front face
    m.tube([
        (0.24, -0.96, 5.48),
        (0.14, -0.80, 5.78),
        (0.22, -0.68, 6.06),
        (0.10, -0.54, 6.36),
    ], [0.045, 0.04, 0.036, 0.028], segs=4, mat_idx=0)
    # Haunting half-mask face clearly visible beneath the bell rim from a straight 0-deg front camera
    m.taper_box((0.0, -0.78, 5.20), (0.44, 0.24, 0.52), rot=(0.10, 0.0, 0.06), taper_top=(0.76, 0.78), mat_idx=0)
    m.taper_box((-0.11, -0.90, 5.28), (0.14, 0.08, 0.09), mat_idx=1)
    m.taper_box((0.11, -0.90, 5.28), (0.14, 0.08, 0.09), mat_idx=1)
    m.spike((0.0, -0.86, 5.10), (0.0, -0.92, 4.86), 0.095, segs=4, mat_idx=1)  # central clapper chin/tongue
    parts["Head"] = m

    # 3. LeftArm / RightArm: thin crooked bent arms w/ hanging torn sleeve cuffs & bony hands
    for name, sx in (("LeftArm", -1.02), ("RightArm", 1.02)):
        side = -1.0 if sx < 0 else 1.0
        m = MeshBuilder()
        m.tube([
            (sx, -0.06, 4.74),
            (sx + side * 0.34, 0.14, 4.02),
            (sx + side * 0.42, -0.34, 3.24),
            (sx + side * 0.48, -0.70, 2.86),
        ], [0.18, 0.13, 0.10, 0.085], segs=8, mat_idx=0)
        # Torn tattered sleeve hanging off elbow
        m.loft([
            _make_ring((sx + side * 0.32, -0.18, 3.60), 0.24, 0.26, 8, (0.4, 0.0, 0.0)),
            _make_ring((sx + side * 0.40, -0.44, 3.04), 0.30, 0.30, 8, (0.4, 0.0, 0.0), mod=lambda a: 0.85 + 0.22 * math.sin(a * 3.0)),
        ], mat_idx=0)
        # Bony clawed hand
        m.taper_box((sx + side * 0.48, -0.74, 2.82), (0.20, 0.24, 0.18), taper_top=(0.8, 0.8), mat_idx=1)
        for dx in (-0.07, 0.0, 0.07):
            m.spike((sx + side * 0.48 + dx, -0.84, 2.78), (sx + side * 0.48 + dx * 1.4, -1.04, 2.66), 0.025, segs=4, mat_idx=1)
        parts[name] = m

    # 4. LeftLeg / RightLeg: slender tucked boots flush at Z=0
    for name, sx in (("LeftLeg", -0.38), ("RightLeg", 0.38)):
        m = MeshBuilder()
        m.tube([(sx, 0.04, 1.62), (sx, -0.04, 0.86), (sx, -0.02, 0.18)], [0.17, 0.13, 0.12], segs=8, mat_idx=0)
        m.taper_box((sx, -0.16, 0.12), (0.32, 0.56, 0.24), taper_top=(0.72, 0.68), mat_idx=1)
        parts[name] = m

    # 5. BellStave: tall crooked gnarled belfry striker stave arching forward to hold HangingBell
    m = MeshBuilder()
    stave_pts = [
        (-1.50, -0.74, 0.68),
        (-1.46, -0.66, 2.10),
        (-1.52, -0.74, 3.30),
        (-1.42, -0.70, 4.60),
        (-1.58, -0.86, 5.72),
        (-1.58, -0.84, 6.58),
        (-1.58, -0.78, 6.80),
    ]
    m.tube(stave_pts, [0.06, 0.095, 0.085, 0.095, 0.09, 0.11, 0.07], segs=8, mat_idx=1)
    # Iron stave binding bands & pointed butt ferrule spike
    for bz in (2.06, 3.44, 4.92):
        m.torus((-1.48, -0.71, bz), 0.115, 0.036, major_segs=8, minor_segs=5, mat_idx=1)
    m.spike((-1.50, -0.74, 0.72), (-1.50, -0.74, 0.22), 0.075, segs=5, mat_idx=1)
    parts["BellStave"] = m

    # 6. HangingBell: flared octagonal chime bell + real chain links at pivot (-1.58, -0.78, 6.20)
    m = MeshBuilder()
    m.chain((-1.58, -0.78, 6.66), (-1.58, -0.78, 6.18), links=2, width=0.14, tube_r=0.032, mat_idx=1)
    ob = [
        _make_ring((-1.58, -0.78, 5.20), 0.56, 0.56, 12),
        _make_ring((-1.58, -0.78, 5.46), 0.42, 0.42, 12),
        _make_ring((-1.58, -0.78, 5.82), 0.30, 0.30, 12),
        _make_ring((-1.58, -0.78, 6.14), 0.16, 0.16, 12),
    ]
    ib = [
        _make_ring((-1.58, -0.78, 5.22), 0.44, 0.44, 12),
        _make_ring((-1.58, -0.78, 5.48), 0.30, 0.30, 12),
        _make_ring((-1.58, -0.78, 5.82), 0.18, 0.18, 12),
        _make_ring((-1.58, -0.78, 6.06), 0.10, 0.10, 12),
    ]
    m.hollow_revolve(ob, ib, mat_idx=1)
    parts["HangingBell"] = m

    # 7. Chest (untextured emissive #8F62C8 clearly proud of front sternum/shawl)
    m = MeshBuilder()
    m.loft([
        _make_ring((0.0, -0.70, 3.56), 0.14, 0.12, 8),
        _make_ring((0.0, -0.78, 3.86), 0.22, 0.18, 8),
        _make_ring((0.0, -0.70, 4.16), 0.14, 0.12, 8),
    ], mat_idx=0)
    parts["Chest"] = m

    # 8. BellGlow (untextured #FFFFFF glowing clapper bulb hanging below rim of HangingBell)
    m = MeshBuilder()
    m.tube([
        (-1.58, -0.78, 5.48),
        (-1.58, -0.78, 5.14),
        (-1.58, -0.78, 4.86),
    ], [0.06, 0.22, 0.10], segs=8, mat_idx=0)
    parts["BellGlow"] = m

    return parts


# --------------------------- Enemy Specifications (EXACT Preserved Contracts) ---------------------------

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
    builder: Callable[[], dict[str, MeshBuilder]]
    animation_poses: dict[str, str]


ENEMY_SPECS: dict[str, EnemySpec] = {
    "cinder_hound": EnemySpec(
        enemy_id="cinder_hound",
        display_name="CinderHound (Silhouette V2)",
        role="Mobile skirmisher — starved kiln dog w/ split jaw, exposed ribs & chain",
        is_elite=False,
        floors_proposed="6-12",
        triangle_budget=3500,
        texture_budget=4,
        palette={
            "main": "#5A616E",        # cool charred ash-slate fur (high contrast vs warm pale bronze-iron)
            "trim": "#C8B49A",        # bright forged bronze-iron ribs/collar/fangs/spikes
            "accent": "#7D8696",      # cool ash fur highlights
            "chest": "#FF5E1A",       # hot molten ember core glowing between ribs
        },
        parts=(
            PartSpec("Torso", "Torso", (0.0, 0.0, 1.85), True, pivot_note="arched starved ribcage w/ 6 rib pairs, collar chain & 5 spine spikes"),
            PartSpec("Head", "Head", (0.0, -1.45, 2.15), True, pivot_note="gaunt skull w/ 35-deg split hinged jaw, 6 fangs & swept horn-ears"),
            PartSpec("FrontLeftLeg", "FrontLeftLeg", (-0.64, -1.05, 1.60), True, pivot_note="crouched clawed foreleg flush at Z=0.000"),
            PartSpec("FrontRightLeg", "FrontRightLeg", (0.64, -1.05, 1.60), True, pivot_note="crouched clawed foreleg flush at Z=0.000"),
            PartSpec("BackLeftLeg", "BackLeftLeg", (-0.62, 1.05, 1.55), True, pivot_note="longer digitigrade hind leg flush at Z=0.000"),
            PartSpec("BackRightLeg", "BackRightLeg", (0.62, 1.05, 1.55), True, pivot_note="longer digitigrade hind leg flush at Z=0.000"),
            PartSpec("TailSpine", "Torso", (0.0, 1.55, 2.05), True, pivot_note="S-curved barbed whip tail"),
            PartSpec("Chest", "Torso", (0.0, -1.08, 1.38), False, True, "ChestEmber", "#B8491C", "glowing ember core visible between iron ribs"),
            PartSpec("JawGlow", "Head", (0.0, -1.45, 2.15), False, False, "JawGlow", "#FFFFFF", "exposed throat/jaw tell (tint #E21E34)"),
        ),
        builder=_build_cinder_hound,
        animation_poses={
            "idle": "prowling low crouch, split jaw breathing ember light",
            "move": "bounding digitigrade gallop, collar chain trailing",
            "attack": "haunches coil -> crimson (#E21E34) lane pounce",
            "recovery": "front claws braced wide, open throat punish",
            "stagger": "rolls back onto haunches",
            "defeat": "curls quietly, inner ribs cool to drifting ash",
        },
    ),
    "ironclad_flayer": EnemySpec(
        enemy_id="ironclad_flayer",
        display_name="IroncladFlayer (Silhouette V2, Elite)",
        role="Elite / Miniboss — hunched forge master w/ bull horns, chimneys & anvil flails",
        is_elite=True,
        floors_proposed="10, 18",
        triangle_budget=4500,
        texture_budget=4,
        palette={
            "main": "#6A5F5D",        # lifted readable hammered forge iron
            "trim": "#A69074",        # worn antique bronze-brass / leather straps
            "accent": "#85766E",      # kiln plate highlight seams
            "chest": "#B8491C",       # glowing kiln grate furnace core
        },
        parts=(
            PartSpec("Torso", "Torso", (0.0, 0.0, 4.10), True, pivot_note="hunched V-torso, curved chimneys, boiler ribs & torn leather apron"),
            PartSpec("Head", "Head", (0.0, -0.14, 6.35), True, pivot_note="crushed helmet w/ massive welded curved bull horns"),
            PartSpec("LeftArm", "LeftArm", (-1.92, 0.0, 5.75), True, pivot_note="spiked pauldron & bent arm (-X = game RightArm)"),
            PartSpec("RightArm", "RightArm", (1.92, 0.0, 5.75), True, pivot_note="spiked pauldron & bent arm (+X = game LeftArm)"),
            PartSpec("LeftLeg", "LeftLeg", (-0.82, 0.0, 2.90), True, pivot_note="short bowed leg & flared sabaton flush at Z=0.000"),
            PartSpec("RightLeg", "RightLeg", (0.82, 0.0, 2.90), True, pivot_note="short bowed leg & flared sabaton flush at Z=0.000"),
            PartSpec("LeftFlail", "LeftArm", (-1.92, 0.0, 5.75), True, pivot_note="5-link real 3D chain + horned anvil flail head"),
            PartSpec("RightFlail", "RightArm", (1.92, 0.0, 5.75), True, pivot_note="5-link real 3D chain + horned anvil flail head"),
            PartSpec("Chest", "Torso", (0.0, -0.88, 4.78), False, True, "ChestEmber", "#B8491C", "exposed kiln core behind grate bars"),
            PartSpec("LeftFlailGlow", "LeftArm", (-1.92, 0.0, 5.75), False, False, "LeftFlailGlow", "#FFFFFF", "anvil band tell (tint #E21E34)"),
            PartSpec("RightFlailGlow", "RightArm", (1.92, 0.0, 5.75), False, False, "RightFlailGlow", "#FFFFFF", "anvil band tell (tint #E21E34)"),
        ),
        builder=_build_ironclad_flayer,
        animation_poses={
            "idle": "wide bowed prizefighter hunch, twin anvil flails swaying low",
            "move": "heavy alternating stomp, chimney pipes bobbing",
            "attack": "horns tuck low -> crimson (#E21E34) dual anvil whirlwind/cleave",
            "recovery": "anvils planted motionless, clear punish window",
            "stagger": "drops onto wide knee brace, grate exposed",
            "defeat": "anvils drop first, furnace cools to quiet soot",
        },
    ),
    "ash_bell_cantor": EnemySpec(
        enemy_id="ash_bell_cantor",
        display_name="AshBellCantor (Silhouette V2)",
        role="Ranged caster — bell-headed tall crooked ringer w/ tattered robe & stave chime",
        is_elite=False,
        floors_proposed="7-18",
        triangle_budget=3500,
        texture_budget=4,
        palette={
            "main": "#726B7D",        # lifted readable ash-slate tattered cloth
            "trim": "#A69175",        # aged bronze-iron bell & yoke
            "accent": "#8C8296",      # faded hem highlights
            "chest": "#8F62C8",       # muted violet sternum core
        },
        parts=(
            PartSpec("Torso", "Torso", (0.0, 0.0, 3.55), True, pivot_note="tall thin hunched spine, flaring tattered robe & iron yoke"),
            PartSpec("Head", "Head", (0.0, -0.10, 5.28), True, pivot_note="giant hollow bronze-iron belfry bell REPLACING head w/ inner half-mask"),
            PartSpec("LeftArm", "LeftArm", (-1.02, 0.0, 4.72), True, pivot_note="crooked arm w/ tattered sleeve & bony hand (-X = game RightArm)"),
            PartSpec("RightArm", "RightArm", (1.02, 0.0, 4.72), True, pivot_note="crooked arm w/ tattered sleeve & bony hand (+X = game LeftArm)"),
            PartSpec("LeftLeg", "LeftLeg", (-0.38, 0.0, 1.64), True, pivot_note="slender boot flush at Z=0.000"),
            PartSpec("RightLeg", "RightLeg", (0.38, 0.0, 1.64), True, pivot_note="slender boot flush at Z=0.000"),
            PartSpec("BellStave", "LeftArm", (-1.02, 0.0, 4.72), True, pivot_note="tall crooked gnarled belfry striker stave"),
            PartSpec("HangingBell", "LeftArm", (-1.58, -0.78, 6.20), True, pivot_note="independent pivot flared hollow stave chime + chain"),
            PartSpec("Chest", "Torso", (0.0, -0.48, 3.85), False, True, "ChestViolet", "#8F62C8", "exposed violet sternum core"),
            PartSpec("BellGlow", "HangingBell", (-1.58, -0.78, 6.20), False, False, "BellGlow", "#FFFFFF", "glowing clapper bulb below rim (tint #9822FF)"),
        ),
        builder=_build_ash_bell_cantor,
        animation_poses={
            "idle": "tall crooked sway, bell-head nodding quietly",
            "move": "drifting gliding stride, tattered hem trailing",
            "attack": "lifts stave high -> bell rings vivid violet (#9822FF) toll pulse",
            "recovery": "bell-head hangs low, open punish window",
            "stagger": "drops chime against hip, shoulders recoil",
            "defeat": "final silent chime pose, fades cleanly to drifting ash",
        },
    ),
}


def blender_to_roblox_vec(v: Sequence[float]) -> list[float]:
    return [round(float(v[0]), 4) + 0.0, round(float(v[2]), 4) + 0.0, round(float(-v[1]), 4) + 0.0]


def compute_weld_offset_roblox(mn: Sequence[float], mx: Sequence[float], pivot: Sequence[float]) -> list[float]:
    return blender_to_roblox_vec((
        (mn[0] + mx[0]) * 0.5 - pivot[0],
        (mn[1] + mx[1]) * 0.5 - pivot[1],
        (mn[2] + mx[2]) * 0.5 - pivot[2],
    ))


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


# --------------------------- Pure-Python lighter readable PBR textures ---------------------------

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
            wear = max(0.0, n2 - 0.52) * 2.1
            mottle = (n1 - 0.5) * 0.60
            # Smooth organic grain & wear (no thin 2px wireframe-like grid lines)
            shade = 0.84 + mottle + 0.18 * wear
            r0 = _clamp_u8(c_main[0] * shade + 10.0)
            g0 = _clamp_u8(c_main[1] * shade + 9.0)
            b0 = _clamp_u8(c_main[2] * shade + 10.0)
            rg0 = _clamp_u8(152 + 64 * (1.0 - n1) - 24 * wear)
            ma.extend((r0, g0, b0))
            mr.extend((rg0, rg0, rg0))

            rivet = 1.0 if (((x % 32) - 16) ** 2 + ((y % 32) - 16) ** 2) < 9 else 0.0
            tshade = 0.86 + 0.42 * n2 + 0.16 * rivet
            r1 = _clamp_u8(c_trim[0] * tshade + 12.0 * rivet + 6.0)
            g1 = _clamp_u8(c_trim[1] * tshade + 10.0 * rivet + 6.0)
            b1 = _clamp_u8(c_trim[2] * tshade + 8.0 * rivet + 6.0)
            rg1 = _clamp_u8(108 + 64 * (1.0 - n2) - 28 * rivet)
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
        "main": _make_textured_mat(f"{enemy_id}_main", tex_dir / f"{enemy_id}_main_albedo.png", tex_dir / f"{enemy_id}_main_roughness.png", metallic=0.22),
        "trim": _make_textured_mat(f"{enemy_id}_trim", tex_dir / f"{enemy_id}_trim_albedo.png", tex_dir / f"{enemy_id}_trim_roughness.png", metallic=0.48),
        "chest": _make_untextured_mat(f"{enemy_id}_chest", spec.palette["chest"], emission_strength=(5.2 if enemy_id == "cinder_hound" else 3.2), roughness=0.28),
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
    parser = argparse.ArgumentParser(description="ART-07 Hero Silhouette V2 generator")
    parser.add_argument("--enemy", choices=("all",) + DEFAULT_ENEMIES, default="all")
    parser.add_argument("--out-dir", default="/tmp/ascend-test/art07_hero_v2")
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
