"""ART-07 V2 Group 2 — Sculpted Blender 5.3.1 generator completing all 14/14 Forgotten Depths (F6-F25) monsters.

Rebuilds the remaining 7 F6-F25 archetypes in the Joshua-approved Hero Silhouette V2 style (PR #171 @ 75d60c8):
  - kiln_reaver       (bruiser w/ twin dorsal kiln chimneys & oversized piston gauntlets)
  - cinder_scribe     (archivist w/ tombstone dorsal ledger tablet & giant iron stylus)
  - choir_mender      (slender hymn-bearer w/ sweeping winged dorsal shoulder harp)
  - moth_vesper       (nocturne hollow w/ wide tattered iron-ribbed moth wings & antennae)
  - relic_phalanx     (tall tomb-lancer w/ twin curved bucklers & long barbed reliquary spear)
  - censer_warden     (monastic executioner w/ 5-link hanging chain & hollow spiked thurible censer)
  - furnace_precentor (Elite organ-master w/ 5 soaring dorsal organ pipes & grand curled crozier)

All 7 strictly satisfy <= 3,500 exact built triangles, outward winding (0 inside-out, 0 degens), feetMinZ == 0.0,
facing -Y in Blender, exact preserved #162/#163/#164 part names/parents/pivots, untextured #FFFFFF strike glows,
and lighter readable seamless PBR textures (luma >= 65, std >= 8.0, edge_diff <= 10.0). Zero .luau, zero clips.

Offline check (plain Python 3):
    python3 assets/blender/gemini/validate_art07_v2_group2.py
    python3 assets/blender/gemini/art07_v2_group2_enemies.py --enemy all --print-blockout-json

Headless Blender 5.3.1 build:
    blender --background --factory-startup --python-exit-code 1 \\
      --python assets/blender/gemini/art07_v2_group2_enemies.py -- \\
      --enemy all --out-dir /tmp/ascend-test/art07_v2_group2 --seed 2026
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


DEFAULT_ENEMIES = (
    "kiln_reaver",
    "cinder_scribe",
    "choir_mender",
    "moth_vesper",
    "relic_phalanx",
    "censer_warden",
    "furnace_precentor",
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

    def hollow_revolve(self, outer_rings: Sequence[Sequence[Vec3]], inner_rings: Sequence[Sequence[Vec3]], mat_idx: int = 0) -> None:
        self.loft(list(outer_rings) + list(reversed(inner_rings)), mat_idx=mat_idx, cap_start=True, cap_end=True)

    def tube(self, pts: Sequence[Vec3], radii: Sequence[float], segs: int = 6, mat_idx: int = 0, closed: bool = False) -> None:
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
            rings.append([_vadd(pts[i], _vadd(_vmul(u, r * math.cos(2.0 * math.pi * s / segs)), _vmul(v, r * math.sin(2.0 * math.pi * s / segs)))) for s in range(segs)])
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

    def torus(self, center: Vec3, major_r: float, minor_r: float, major_segs: int = 10, minor_segs: int = 4, rot: Vec3 = (0.0, 0.0, 0.0), mat_idx: int = 1) -> None:
        pts = [_vadd(center, _rot_xyz((major_r * math.cos(2.0 * math.pi * i / major_segs), major_r * math.sin(2.0 * math.pi * i / major_segs), 0.0), *rot)) for i in range(major_segs)]
        self.tube(pts, [minor_r] * major_segs, segs=minor_segs, mat_idx=mat_idx, closed=True)

    def oval_link(self, center: Vec3, length: float, width: float, tube_r: float, rot: Vec3 = (0.0, 0.0, 0.0), mat_idx: int = 1) -> None:
        n = 8
        pts = [_vadd(center, _rot_xyz((width * 0.5 * math.cos(2.0 * math.pi * i / n), 0.0, length * 0.5 * math.sin(2.0 * math.pi * i / n)), *rot)) for i in range(n)]
        self.tube(pts, [tube_r] * n, segs=4, mat_idx=mat_idx, closed=True)

    def chain(self, p0: Vec3, p1: Vec3, links: int, width: float = 0.22, tube_r: float = 0.045, mat_idx: int = 1) -> None:
        delta = _vsub(p1, p0)
        step = _vlen(delta) / max(links, 1)
        link_len = step * 1.38
        d = _vnorm(delta)
        pitch = math.asin(max(-1.0, min(1.0, -d[1])))
        roll = math.atan2(d[0], max(abs(d[2]), 1e-6)) if d[2] >= 0 else math.atan2(d[0], d[2])
        for i in range(links):
            t = (i + 0.5) / links
            self.oval_link(_vadd(p0, _vmul(delta, t)), link_len, width, tube_r, rot=(pitch, roll, 0.0 if i % 2 == 0 else math.pi * 0.5), mat_idx=mat_idx)

    def spike(self, base: Vec3, tip: Vec3, radius: float, segs: int = 4, mat_idx: int = 1) -> None:
        mid = _vadd(_vmul(base, 0.55), _vmul(tip, 0.45))
        self.tube([base, mid, tip], [radius, radius * 0.52, max(0.015, radius * 0.14)], segs=segs, mat_idx=mat_idx)

    def box(self, center: Vec3, size: Vec3, rot: Vec3 = (0.0, 0.0, 0.0), taper_top: tuple[float, float] = (1.0, 1.0), mat_idx: int = 0) -> None:
        hx, hy, hz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
        tx, ty = taper_top
        bot = [_vadd(center, _rot_xyz(p, *rot)) for p in ((-hx, -hy, -hz), (hx, -hy, -hz), (hx, hy, -hz), (-hx, hy, -hz))]
        top = [_vadd(center, _rot_xyz(p, *rot)) for p in ((-hx * tx, -hy * ty, hz), (hx * tx, -hy * ty, hz), (hx * tx, hy * ty, hz), (-hx * tx, hy * ty, hz))]
        self.loft([bot, top], mat_idx=mat_idx, cap_start=True, cap_end=True)

    def ground_shift_z(self, dz: float) -> None:
        self.verts = [(v[0], v[1], v[2] + dz) for v in self.verts]

    def bounds(self) -> tuple[list[float], list[float]]:
        return (
            [round(min(v[i] for v in self.verts), 4) for i in range(3)],
            [round(max(v[i] for v in self.verts), 4) for i in range(3)],
        )


def blender_to_roblox_vec(v: Sequence[float]) -> list[float]:
    return [round(float(v[0]), 4), round(float(v[2]), 4), round(float(-v[1]), 4)]


def compute_weld_offset_roblox(mn: Sequence[float], mx: Sequence[float], piv: Sequence[float]) -> list[float]:
    return blender_to_roblox_vec([(mn[i] + mx[i]) * 0.5 - piv[i] for i in range(3)])


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


# --------------------------- 1. KilnReaver (Twin-Chimney Piston Bruiser) ---------------------------

def _build_kiln_reaver() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    t = MeshBuilder()
    t.loft([
        _make_ring((0.0, 0.08, 2.04), 0.92, 0.62, 8),
        _make_ring((0.0, 0.04, 3.05), 1.18, 0.78, 8),
        _make_ring((0.0, -0.04, 4.25), 1.48, 0.94, 8),
        _make_ring((0.0, -0.10, 5.20), 1.32, 0.84, 8),
    ], mat_idx=0)
    # Twin towering flared kiln chimney stacks rising behind shoulders + hanging stoker chains & exhaust collars
    for sgn in (-1.0, 1.0):
        t.tube([(sgn * 0.74, 0.68, 3.90), (sgn * 0.84, 0.82, 5.45), (sgn * 1.04, 0.94, 6.95)], [0.36, 0.30, 0.42], segs=7, mat_idx=1)
        t.torus((sgn * 1.04, 0.94, 6.72), 0.44, 0.075, major_segs=8, minor_segs=4, mat_idx=1)
        t.torus((sgn * 0.84, 0.82, 5.45), 0.34, 0.06, major_segs=8, minor_segs=4, mat_idx=1)
        t.chain((sgn * 0.88, 0.66, 5.18), (sgn * 0.98, 0.24, 2.74), links=4, width=0.20, tube_r=0.044, mat_idx=1)
    # Curved chest furnace bars framing glowing core
    for bx in (-0.34, 0.0, 0.34):
        t.tube([(bx, -0.84, 3.44), (bx, -1.04, 3.95), (bx, -0.84, 4.46)], [0.065, 0.065, 0.065], segs=5, mat_idx=1)
    t.torus((0.0, 0.02, 2.66), 1.06, 0.14, major_segs=10, minor_segs=4, mat_idx=1)
    for fx in (-0.52, 0.0, 0.52):
        t.box((fx, -0.68, 1.94), (0.48, 0.18, 1.04), rot=(-0.18, 0.0, 0.0), taper_top=(0.82, 0.82), mat_idx=1)
    out["Torso"] = t

    # Chest: wide horizontal kiln hearth grate slit (no generic square gem!)
    ch = MeshBuilder()
    ch.box((0.0, -0.92, 3.98), (0.98, 0.22, 0.22), mat_idx=0)
    out["Chest"] = ch

    hd = MeshBuilder()
    hd.loft([_make_ring((0.0, -0.14, 5.18), 0.48, 0.46, 8), _make_ring((0.0, -0.18, 5.68), 0.56, 0.52, 8), _make_ring((0.0, -0.14, 6.18), 0.42, 0.42, 8)], mat_idx=0)
    hd.box((0.0, -0.66, 5.68), (0.86, 0.26, 0.26), mat_idx=1)
    for gx in (-0.24, 0.0, 0.24):
        hd.box((gx, -0.78, 5.68), (0.07, 0.12, 0.44), mat_idx=1)
    for sgn in (-1.0, 1.0):
        hd.spike((sgn * 0.44, -0.22, 5.98), (sgn * 0.88, -0.44, 6.46), 0.12, segs=5, mat_idx=1)
    out["Head"] = hd

    for pname, gname, sgn in (("LeftArm", "LeftGauntletGlow", -1.0), ("RightArm", "RightGauntletGlow", 1.0)):
        a = MeshBuilder()
        a.loft([_make_ring((sgn * 1.66, -0.02, 5.26), 0.56, 0.50, 8), _make_ring((sgn * 1.84, 0.0, 4.78), 0.72, 0.64, 8), _make_ring((sgn * 1.72, 0.0, 4.34), 0.52, 0.48, 8)], mat_idx=1)
        a.tube([(sgn * 1.66, -0.02, 4.72), (sgn * 1.98, -0.24, 3.74), (sgn * 1.92, -0.82, 2.98)], [0.38, 0.34, 0.42], segs=7, mat_idx=0)
        # Piston rods & oversized piston-ram gauntlet head w/ knuckle spikes
        a.tube([(sgn * 1.62, -0.18, 3.88), (sgn * 1.62, -1.06, 3.16)], [0.07, 0.07], segs=5, mat_idx=1)
        a.loft([_make_ring((sgn * 1.92, -0.78, 2.96), 0.52, 0.50, 7, rot=(1.35, 0.0, 0.0)), _make_ring((sgn * 1.92, -1.42, 2.78), 0.66, 0.60, 7, rot=(1.35, 0.0, 0.0))], mat_idx=1)
        a.torus((sgn * 1.92, -1.08, 2.88), 0.62, 0.085, major_segs=8, minor_segs=4, rot=(1.35, 0.0, 0.0), mat_idx=1)
        for kx in (-0.28, 0.0, 0.28):
            a.spike((sgn * 1.92 + kx, -1.46, 2.82), (sgn * 1.92 + kx, -1.82, 2.76), 0.09, segs=4, mat_idx=1)
        out[pname] = a

        gl = MeshBuilder()
        gl.loft([_make_ring((sgn * 1.92, -1.32, 2.80), 0.48, 0.44, 7, rot=(1.35, 0.0, 0.0)), _make_ring((sgn * 1.92, -1.66, 2.70), 0.52, 0.48, 7, rot=(1.35, 0.0, 0.0))], mat_idx=0)
        out[gname] = gl

    for pname, sgn, dy in (("LeftLeg", -1.0, -0.18), ("RightLeg", 1.0, 0.14)):
        lg = MeshBuilder()
        lg.tube([(sgn * 0.68, dy * 0.3, 2.08), (sgn * 0.80, dy * 0.7, 1.12), (sgn * 0.78, dy, 0.16)], [0.40, 0.34, 0.36], segs=7, mat_idx=0)
        lg.torus((sgn * 0.80, dy * 0.7, 1.12), 0.36, 0.075, major_segs=8, minor_segs=4, mat_idx=1)
        lg.box((sgn * 0.78, dy - 0.16, 0.16), (0.68, 1.02, 0.32), taper_top=(0.82, 0.74), mat_idx=1)
        out[pname] = lg
    return out


# --------------------------- 2. CinderScribe (Ledger-Slab Archivist) ---------------------------

def _build_cinder_scribe() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    t = MeshBuilder()
    t.loft([
        _make_ring((0.0, 0.06, 0.52), 0.88, 0.72, 8, mod=lambda a: 1.0 + 0.09 * math.sin(a * 4.0)),
        _make_ring((0.0, 0.04, 1.75), 0.64, 0.54, 8),
        _make_ring((0.0, 0.0, 2.98), 0.48, 0.40, 8),
        _make_ring((0.0, -0.04, 4.18), 0.66, 0.48, 8),
        _make_ring((0.0, -0.08, 4.96), 0.58, 0.44, 8),
    ], mat_idx=0)
    t.torus((0.0, 0.0, 2.86), 0.52, 0.08, major_segs=10, minor_segs=4, mat_idx=1)
    # Shoulder scroll straps + 4 belt-anchored hanging parchment ribbons + ink flasks
    for sgn in (-1.0, 1.0):
        t.tube([(sgn * 0.38, -0.44, 4.78), (sgn * 0.42, 0.24, 4.98), (sgn * 0.44, 0.62, 4.35)], [0.06, 0.055, 0.06], segs=4, mat_idx=1)
        t.tube([(sgn * 0.58, -0.22, 2.80), (sgn * 0.68, -0.28, 2.34)], [0.13, 0.16], segs=6, mat_idx=1)
    for ang, ln in ((-2.2, 1.55), (-0.75, 1.78), (0.75, 1.72), (2.2, 1.50)):
        bx, by = 0.50 * math.sin(ang), -0.46 * math.cos(ang)
        t.loft([
            _make_ring((bx, by, 2.84), 0.10, 0.032, 4, rot=(0.0, 0.0, ang)),
            _make_ring((bx * 1.28, by * 1.22, 2.84 - ln * 0.55), 0.11, 0.028, 4, rot=(0.0, 0.0, ang)),
            _make_ring((bx * 1.48, by * 1.38, 2.84 - ln), 0.055, 0.024, 4, rot=(0.0, 0.0, ang)),
        ], mat_idx=1)
    # Layered tattered scholar mantle collar
    t.torus((0.0, -0.06, 4.84), 0.64, 0.11, major_segs=10, minor_segs=4, mat_idx=1)
    out["Torso"] = t

    bt = MeshBuilder()
    # Towering arched tombstone iron-slate ledger w/ corner clasps & dangling wax-seal chain
    bt.box((0.0, 0.88, 4.15), (2.28, 0.32, 3.20), taper_top=(0.88, 0.90), mat_idx=1)
    bt.tube([(-1.02, 0.88, 5.68), (-0.54, 0.88, 6.26), (0.0, 0.88, 6.46), (0.54, 0.88, 6.26), (1.02, 0.88, 5.68)], [0.18, 0.16, 0.20, 0.16, 0.18], segs=5, mat_idx=1)
    bt.box((0.0, 0.72, 4.15), (1.76, 0.18, 2.52), mat_idx=0)
    for cx, cz in ((-1.04, 2.74), (1.04, 2.74), (-0.98, 5.56), (0.98, 5.56)):
        bt.spike((cx, 0.88, cz), (cx * 1.24, 0.92, cz), 0.12, segs=4, mat_idx=1)
    bt.chain((0.92, 0.88, 2.66), (1.06, 0.88, 1.48), links=3, width=0.18, tube_r=0.036, mat_idx=1)
    bt.spike((0.0, 0.88, 6.46), (0.0, 0.88, 7.12), 0.14, segs=4, mat_idx=1)
    bt.chain((-0.92, 0.88, 2.66), (-1.06, 0.88, 1.56), links=3, width=0.18, tube_r=0.036, mat_idx=1)
    out["BackTablet"] = bt

    # Chest: slim vertical ink-vial slit tucked high under collar
    ch = MeshBuilder()
    ch.box((0.0, -0.56, 4.02), (0.16, 0.16, 0.68), mat_idx=0)
    out["Chest"] = ch

    # Head: wrought-iron LANTERN / BOOK CAGE head (NO pointed hood!)
    hd = MeshBuilder()
    # Flat iron base collar & domed lantern cap
    hd.torus((0.0, -0.14, 5.08), 0.42, 0.07, major_segs=8, minor_segs=4, mat_idx=1)
    hd.loft([_make_ring((0.0, -0.14, 5.84), 0.48, 0.48, 8), _make_ring((0.0, -0.14, 6.14), 0.28, 0.28, 8)], mat_idx=1)
    hd.torus((0.0, -0.14, 6.26), 0.16, 0.045, major_segs=8, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    # 4 arched open wrought-iron cage ribs framing an inner glowing lamp core
    for k in range(4):
        a = k * math.pi * 0.5 + 0.785
        rx, ry = 0.42 * math.cos(a), -0.14 + 0.42 * math.sin(a)
        hd.tube([(rx, ry, 5.08), (rx * 1.12, -0.14 + 0.48 * math.sin(a), 5.48), (rx, ry, 5.86)], [0.055, 0.055, 0.055], segs=4, mat_idx=1)
    hd.loft([_make_ring((0.0, -0.14, 5.24), 0.22, 0.22, 6), _make_ring((0.0, -0.14, 5.56), 0.26, 0.26, 6), _make_ring((0.0, -0.14, 5.76), 0.18, 0.18, 6)], mat_idx=0)
    out["Head"] = hd

    # LeftArm holds giant feathered iron quill-stylus; RightArm holds astrolabe lens ring
    la = MeshBuilder()
    la.tube([(-0.94, 0.0, 4.58), (-1.22, -0.26, 3.74), (-1.16, -0.84, 3.36)], [0.22, 0.20, 0.18], segs=6, mat_idx=0)
    la.torus((-1.16, -0.76, 3.42), 0.24, 0.05, major_segs=8, minor_segs=4, rot=(1.1, 0.0, 0.0), mat_idx=1)
    la.tube([(-1.16, -0.32, 3.12), (-1.18, -1.26, 3.66), (-1.20, -2.18, 4.38)], [0.07, 0.06, 0.08], segs=5, mat_idx=1)
    la.box((-1.20, -1.04, 3.86), (0.10, 0.92, 0.56), rot=(0.64, 0.0, 0.0), taper_top=(0.45, 0.90), mat_idx=1)
    for vy, vz in ((-0.74, 3.64), (-1.02, 3.88), (-1.30, 4.10)):
        la.spike((-1.20, vy, vz), (-1.20, vy + 0.12, vz + 0.44), 0.06, segs=4, mat_idx=1)
    out["LeftArm"] = la

    sg = MeshBuilder()
    sg.spike((-1.20, -2.08, 4.28), (-1.22, -2.78, 4.82), 0.14, segs=5, mat_idx=0)
    out["StylusGlow"] = sg

    ra = MeshBuilder()
    ra.tube([(0.94, 0.0, 4.58), (1.18, -0.22, 3.78), (1.06, -0.78, 3.52)], [0.22, 0.20, 0.18], segs=6, mat_idx=0)
    ra.torus((1.06, -1.04, 3.62), 0.36, 0.055, major_segs=8, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.2), mat_idx=1)
    ra.torus((1.06, -1.04, 3.62), 0.18, 0.038, major_segs=6, minor_segs=4, rot=(0.4, 0.2, 0.0), mat_idx=1)
    out["RightArm"] = ra

    for pname, sgn in (("LeftLeg", -1.0), ("RightLeg", 1.0)):
        lg = MeshBuilder()
        lg.tube([(sgn * 0.34, 0.0, 1.56), (sgn * 0.36, -0.06, 0.58), (sgn * 0.36, -0.10, 0.12)], [0.18, 0.16, 0.20], segs=6, mat_idx=0)
        lg.box((sgn * 0.36, -0.20, 0.12), (0.34, 0.62, 0.24), taper_top=(0.82, 0.72), mat_idx=1)
        out[pname] = lg
    return out


# --------------------------- 3. ChoirMender (Winged Dorsal Shoulder Harp) ---------------------------

def _build_choir_mender() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    t = MeshBuilder()
    t.loft([
        _make_ring((0.0, 0.04, 0.48), 0.92, 0.76, 8, mod=lambda a: 1.0 + 0.11 * math.cos(a * 4.0)),
        _make_ring((0.0, 0.02, 1.66), 0.62, 0.50, 8),
        _make_ring((0.0, 0.0, 2.86), 0.46, 0.38, 8),
        _make_ring((0.0, -0.04, 4.10), 0.64, 0.44, 8),
        _make_ring((0.0, -0.06, 4.86), 0.56, 0.40, 8),
    ], mat_idx=0)
    t.torus((0.0, 0.0, 2.74), 0.50, 0.075, major_segs=10, minor_segs=4, mat_idx=1)
    t.torus((0.0, -0.06, 4.72), 0.62, 0.10, major_segs=10, minor_segs=4, mat_idx=1)
    # 4 curving choir prayer ribbons anchored to waist belt
    for ang, ln in ((-2.35, 1.65), (-0.7, 1.80), (0.7, 1.75), (2.35, 1.60)):
        bx, by = 0.50 * math.sin(ang), -0.44 * math.cos(ang)
        t.loft([
            _make_ring((bx, by, 2.72), 0.10, 0.03, 4, rot=(0.0, 0.0, ang)),
            _make_ring((bx * 1.32, by * 1.24, 2.72 - ln * 0.52), 0.12, 0.028, 4, rot=(0.0, 0.0, ang)),
            _make_ring((bx * 1.54, by * 1.42, 2.72 - ln), 0.055, 0.024, 4, rot=(0.0, 0.0, ang)),
        ], mat_idx=1)
    out["Torso"] = t

    # Wide winged double-ribbed gothic shoulder harp fanning behind neck w/ tassel chains & tuning pegs
    hp = MeshBuilder()
    for sgn in (-1.0, 1.0):
        hp.tube([(0.0, 0.80, 3.60), (sgn * 1.15, 0.84, 4.55), (sgn * 1.78, 0.88, 5.95), (sgn * 1.24, 0.88, 6.72)], [0.14, 0.13, 0.12, 0.10], segs=5, mat_idx=1)
        hp.tube([(0.0, 0.82, 4.02), (sgn * 0.92, 0.85, 4.86), (sgn * 1.36, 0.88, 5.96)], [0.08, 0.075, 0.07], segs=4, mat_idx=1)
        hp.spike((sgn * 1.78, 0.88, 5.95), (sgn * 2.18, 0.90, 6.56), 0.10, segs=4, mat_idx=1)
        hp.chain((sgn * 1.62, 0.88, 5.42), (sgn * 1.72, 0.90, 3.84), links=3, width=0.16, tube_r=0.032, mat_idx=1)
    hp.tube([(-1.24, 0.88, 6.72), (0.0, 0.86, 6.22), (1.24, 0.88, 6.72)], [0.12, 0.14, 0.12], segs=5, mat_idx=1)
    for px in (-0.92, -0.46, 0.0, 0.46, 0.92):
        hp.spike((px, 0.86, 6.38 + abs(px) * 0.18), (px, 0.86, 6.82 + abs(px) * 0.22), 0.06, segs=4, mat_idx=1)
    out["ShoulderHarp"] = hp

    hg = MeshBuilder()
    for sx, top_z in ((-1.05, 6.58), (-0.70, 6.46), (-0.35, 6.36), (0.0, 6.26), (0.35, 6.36), (0.70, 6.46), (1.05, 6.58)):
        hg.tube([(sx, 0.86, 4.18 + abs(sx) * 0.40), (sx, 0.86, top_z)], [0.052, 0.052], segs=4, mat_idx=0)
    out["HarpGlow"] = hg

    ch = MeshBuilder()
    ch.loft([_make_ring((0.0, -0.44, 3.30), 0.22, 0.11, 6), _make_ring((0.0, -0.52, 3.55), 0.25, 0.15, 6), _make_ring((0.0, -0.44, 3.80), 0.20, 0.11, 6)], mat_idx=0)
    out["Chest"] = ch

    hd = MeshBuilder()
    hd.loft([_make_ring((0.0, -0.06, 4.92), 0.36, 0.36, 8), _make_ring((0.0, -0.08, 5.38), 0.40, 0.38, 8), _make_ring((0.0, -0.06, 5.84), 0.32, 0.30, 8)], mat_idx=0)
    hd.box((0.0, -0.44, 5.32), (0.42, 0.14, 0.48), taper_top=(0.82, 0.90), mat_idx=1)
    hd.torus((0.0, 0.10, 5.56), 0.62, 0.055, major_segs=10, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    for k in range(5):
        a = math.pi * 0.18 + k * math.pi * 0.16
        hd.spike((0.62 * math.cos(a), 0.10, 5.56 + 0.62 * math.sin(a)), (0.94 * math.cos(a), 0.10, 5.56 + 0.94 * math.sin(a)), 0.05, segs=4, mat_idx=1)
    out["Head"] = hd

    for pname, sgn in (("LeftArm", -1.0), ("RightArm", 1.0)):
        a = MeshBuilder()
        a.tube([(sgn * 0.92, -0.02, 4.58), (sgn * 1.24, -0.26, 3.92), (sgn * 1.12, -0.78, 4.24)], [0.22, 0.24, 0.16], segs=6, mat_idx=0)
        a.torus((sgn * 1.16, -0.58, 4.08), 0.24, 0.045, major_segs=8, minor_segs=4, rot=(0.5, sgn * 0.6, 0.0), mat_idx=1)
        out[pname] = a

    for pname, sgn in (("LeftLeg", -1.0), ("RightLeg", 1.0)):
        lg = MeshBuilder()
        lg.tube([(sgn * 0.30, 0.0, 1.50), (sgn * 0.32, -0.04, 0.56), (sgn * 0.32, -0.08, 0.12)], [0.17, 0.15, 0.18], segs=6, mat_idx=0)
        lg.box((sgn * 0.32, -0.18, 0.12), (0.32, 0.56, 0.24), mat_idx=1)
        out[pname] = lg
    return out


# --------------------------- 4. MothVesper (Wide Tattered Moth Wings & Antennae) ---------------------------

def _build_moth_vesper() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    t = MeshBuilder()
    t.loft([
        _make_ring((0.0, 0.08, 0.92), 0.72, 0.58, 8, mod=lambda a: 1.0 + 0.16 * math.cos(a * 4.0)),
        _make_ring((0.0, 0.04, 2.02), 0.48, 0.40, 8),
        _make_ring((0.0, 0.0, 3.10), 0.46, 0.38, 8),
        _make_ring((0.0, -0.04, 4.18), 0.62, 0.44, 8),
    ], mat_idx=0)
    t.torus((0.0, -0.02, 4.06), 0.56, 0.09, major_segs=10, minor_segs=4, mat_idx=1)
    # Layered tattered shroud cape flaps
    for ang, ln in ((-2.4, 1.8), (-0.8, 2.0), (0.8, 1.95), (2.4, 1.75)):
        bx, by = 0.52 * math.sin(ang), -0.44 * math.cos(ang)
        t.loft([
            _make_ring((bx, by, 3.92), 0.12, 0.035, 4, rot=(0.0, 0.0, ang)),
            _make_ring((bx * 1.38, by * 1.28, 3.92 - ln * 0.55), 0.16, 0.03, 4, rot=(0.0, 0.0, ang)),
            _make_ring((bx * 1.62, by * 1.48, 3.92 - ln), 0.06, 0.025, 4, rot=(0.0, 0.0, ang)),
        ], mat_idx=1)
    for sgn in (-1.0, 1.0):
        t.chain((sgn * 0.48, -0.20, 3.96), (sgn * 0.56, -0.26, 2.74), links=3, width=0.14, tube_r=0.032, mat_idx=1)
    out["Torso"] = t

    # Chest: thin vertical twilight needle slit (no square gem!)
    ch = MeshBuilder()
    ch.box((0.0, -0.48, 3.42), (0.14, 0.14, 0.62), mat_idx=0)
    out["Chest"] = ch

    hd = MeshBuilder()
    hd.loft([_make_ring((0.0, -0.06, 4.26), 0.34, 0.34, 8), _make_ring((0.0, -0.08, 4.66), 0.38, 0.38, 8), _make_ring((0.0, -0.04, 5.04), 0.28, 0.28, 8)], mat_idx=0)
    # Feathery barbed ash-moth antennae
    for sgn in (-1.0, 1.0):
        hd.tube([(sgn * 0.20, -0.18, 4.96), (sgn * 0.62, -0.34, 5.48), (sgn * 1.08, -0.22, 5.76)], [0.06, 0.045, 0.025], segs=4, mat_idx=1)
        for fi in (1, 2, 3):
            fx = sgn * (0.34 + fi * 0.22)
            fz = 5.14 + fi * 0.19
            hd.spike((fx, -0.28, fz), (fx + sgn * 0.18, -0.36, fz + 0.26), 0.04, segs=4, mat_idx=1)
    out["Head"] = hd

    for pname, gname, sgn in (("LeftWing", "LeftWingGlow", -1.0), ("RightWing", "RightWingGlow", 1.0)):
        w = MeshBuilder()
        # Multi-ribbed sculpted tapered loft moth wings (NO flat boxes!) — 5 fanning bone struts + scalloped tails
        w.tube([(sgn * 0.58, 0.82, 3.85), (sgn * 1.72, 0.96, 4.54), (sgn * 2.88, 1.04, 4.18), (sgn * 2.42, 0.98, 2.72)], [0.14, 0.12, 0.10, 0.07], segs=5, mat_idx=1)
        for rx, rz, tx, tz in (
            (1.18, 4.22, 2.72, 3.55),
            (1.12, 3.92, 2.46, 2.76),
            (1.02, 3.56, 2.04, 2.02),
            (0.92, 3.20, 1.56, 1.48),
            (0.80, 2.86, 1.18, 1.78),
        ):
            w.tube([(sgn * 0.62, 0.84, 3.68), (sgn * rx, 0.92, rz), (sgn * tx, 0.98, tz)], [0.06, 0.055, 0.032], segs=4, mat_idx=1)
        # Tapered sculpted upper forewing & lower hindwing membranes
        w.loft([
            _make_ring((sgn * 0.82, 0.88, 3.82), 0.16, 0.09, 6, rot=(0.0, sgn * -0.18, 0.0)),
            _make_ring((sgn * 1.72, 0.94, 3.98), 0.62, 0.07, 6, rot=(0.0, sgn * -0.18, 0.0)),
            _make_ring((sgn * 2.58, 1.00, 3.54), 0.42, 0.05, 6, rot=(0.0, sgn * -0.18, 0.0)),
        ], mat_idx=0)
        w.loft([
            _make_ring((sgn * 0.78, 0.86, 3.22), 0.14, 0.08, 6, rot=(0.0, sgn * 0.20, 0.0)),
            _make_ring((sgn * 1.38, 0.92, 2.68), 0.46, 0.065, 6, rot=(0.0, sgn * 0.20, 0.0)),
            _make_ring((sgn * 1.56, 0.94, 1.58), 0.18, 0.04, 6, rot=(0.0, sgn * 0.20, 0.0)),
        ], mat_idx=0)
        out[pname] = w

        wg = MeshBuilder()
        wg.torus((sgn * 1.88, 0.82, 3.84), 0.42, 0.075, major_segs=8, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=0)
        wg.torus((sgn * 1.44, 0.80, 2.66), 0.26, 0.06, major_segs=8, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=0)
        out[gname] = wg

    for pname, sgn in (("LeftArm", -1.0), ("RightArm", 1.0)):
        a = MeshBuilder()
        a.tube([(sgn * 0.82, -0.02, 4.14), (sgn * 1.12, -0.28, 3.44), (sgn * 0.96, -0.68, 2.98)], [0.20, 0.18, 0.14], segs=6, mat_idx=0)
        for dx in (-0.08, 0.08):
            a.spike((sgn * 0.96 + dx, -0.68, 2.98), (sgn * 0.98 + dx, -0.84, 2.68), 0.04, segs=4, mat_idx=1)
        out[pname] = a

    for pname, sgn in (("LeftLeg", -1.0), ("RightLeg", 1.0)):
        lg = MeshBuilder()
        lg.tube([(sgn * 0.28, 0.0, 1.66), (sgn * 0.30, -0.06, 0.72), (sgn * 0.30, -0.10, 0.12)], [0.16, 0.13, 0.14], segs=5, mat_idx=0)
        lg.box((sgn * 0.30, -0.14, 0.12), (0.28, 0.46, 0.24), mat_idx=1)
        out[pname] = lg
    return out


# --------------------------- 5. RelicPhalanx (Twin Bucklers & Long Barbed Spear) ---------------------------

def _build_relic_phalanx() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    t = MeshBuilder()
    t.loft([
        _make_ring((0.0, 0.04, 2.26), 0.78, 0.56, 8),
        _make_ring((0.0, 0.02, 3.36), 0.92, 0.66, 8),
        _make_ring((0.0, -0.02, 4.66), 1.14, 0.74, 8),
        _make_ring((0.0, -0.06, 5.76), 1.02, 0.66, 8),
    ], mat_idx=0)
    t.torus((0.0, 0.02, 2.84), 0.84, 0.11, major_segs=10, minor_segs=4, mat_idx=1)
    # 6 overlapping lamellar hip tassets + dorsal spine crest
    for fx, fy, rz in ((-0.52, -0.52, 0.22), (0.0, -0.58, 0.0), (0.52, -0.52, -0.22), (-0.52, 0.54, -0.22), (0.0, 0.60, 0.0), (0.52, 0.54, 0.22)):
        t.box((fx, fy, 2.02), (0.46, 0.18, 1.24), rot=(-0.14 if fy < 0 else 0.14, 0.0, rz), taper_top=(0.82, 0.86), mat_idx=1)
    t.torus((0.0, -0.04, 5.62), 0.82, 0.14, major_segs=10, minor_segs=4, mat_idx=1)
    for sgn in (-1.0, 1.0):
        t.chain((sgn * 0.72, 0.52, 5.42), (sgn * 0.82, 0.56, 3.68), links=4, width=0.18, tube_r=0.038, mat_idx=1)
    out["Torso"] = t

    # Chest: wide horizontal reliquary bar
    ch = MeshBuilder()
    ch.box((0.0, -0.72, 4.46), (0.86, 0.18, 0.20), mat_idx=0)
    out["Chest"] = ch

    # Head: FLAT-TOPPED RELIQUARY GREATHELM / CASKET VISOR (NO pointed hood!)
    hd = MeshBuilder()
    hd.box((0.0, -0.08, 6.26), (0.94, 0.94, 0.96), taper_top=(0.94, 0.94), mat_idx=0)
    # Flat stepped casket crown slab w/ 4 corner reliquary finials
    hd.box((0.0, -0.08, 6.80), (1.06, 1.06, 0.20), mat_idx=1)
    for sx in (-0.42, 0.42):
        for sy in (-0.42, 0.42):
            hd.spike((sx, -0.08 + sy, 6.88), (sx, -0.08 + sy, 7.28), 0.08, segs=4, mat_idx=1)
    # Deep horizontal visor slit band & vertical nasal cross-bar
    hd.box((0.0, -0.56, 6.32), (0.88, 0.14, 0.18), mat_idx=1)
    hd.box((0.0, -0.60, 6.18), (0.14, 0.12, 0.62), mat_idx=1)
    out["Head"] = hd

    for pname, sgn in (("LeftArm", -1.0), ("RightArm", 1.0)):
        a = MeshBuilder()
        a.loft([_make_ring((sgn * 1.48, 0.0, 5.76), 0.48, 0.44, 8), _make_ring((sgn * 1.62, 0.0, 5.34), 0.56, 0.50, 8)], mat_idx=1)
        a.tube([(sgn * 1.48, 0.0, 5.32), (sgn * 1.68, -0.20, 4.38), (sgn * 1.64, -0.78, 3.68)], [0.30, 0.26, 0.26], segs=6, mat_idx=0)
        a.torus((sgn * 1.66, -0.22, 4.38), 0.28, 0.06, major_segs=8, minor_segs=4, mat_idx=1)
        out[pname] = a

    for pname, sgn in (("LeftBuckler", -1.0), ("RightBuckler", 1.0)):
        bk = MeshBuilder()
        # Sculpted curved kite-buckler w/ molded arched iron rim & spiked boss
        bk.loft([
            _make_ring((sgn * 1.98, -0.82, 2.54), 0.14, 0.34, 6),
            _make_ring((sgn * 2.02, -0.82, 3.62), 0.18, 0.78, 6),
            _make_ring((sgn * 1.98, -0.82, 4.78), 0.16, 0.72, 6),
        ], mat_idx=0)
        bk.tube([(sgn * 2.04, -0.82, 2.48), (sgn * 2.08, -1.56, 3.62), (sgn * 2.04, -1.52, 4.82), (sgn * 2.04, -0.12, 4.82), (sgn * 2.08, -0.08, 3.62), (sgn * 2.04, -0.82, 2.48)], [0.10] * 6, segs=4, mat_idx=1)
        bk.spike((sgn * 2.12, -0.82, 3.74), (sgn * 2.54, -0.82, 3.74), 0.22, segs=5, mat_idx=1)
        out[pname] = bk

    sp = MeshBuilder()
    sp.tube([(-1.62, 0.82, 3.68), (-1.62, -1.20, 3.68), (-1.62, -3.28, 3.68)], [0.09, 0.09, 0.11], segs=6, mat_idx=1)
    sp.torus((-1.62, -3.14, 3.68), 0.28, 0.055, major_segs=8, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    sp.box((-1.62, -3.02, 3.68), (0.14, 0.18, 1.12), taper_top=(0.75, 0.75), mat_idx=1)
    sp.spike((-1.62, 0.82, 3.68), (-1.62, 1.24, 3.68), 0.13, segs=4, mat_idx=1)
    out["Spear"] = sp

    sg = MeshBuilder()
    sg.spike((-1.62, -3.22, 3.68), (-1.62, -4.64, 3.68), 0.24, segs=5, mat_idx=0)
    sg.spike((-1.62, -3.40, 3.84), (-1.62, -3.86, 4.22), 0.09, segs=4, mat_idx=0)
    sg.spike((-1.62, -3.40, 3.52), (-1.62, -3.86, 3.14), 0.09, segs=4, mat_idx=0)
    out["SpearGlow"] = sg

    for pname, sgn, dy in (("LeftLeg", -1.0, -0.22), ("RightLeg", 1.0, 0.22)):
        lg = MeshBuilder()
        lg.tube([(sgn * 0.58, dy * 0.3, 2.28), (sgn * 0.62, dy * 0.7, 1.24), (sgn * 0.62, dy, 0.16)], [0.32, 0.26, 0.28], segs=6, mat_idx=0)
        lg.torus((sgn * 0.62, dy * 0.7, 1.24), 0.28, 0.06, major_segs=8, minor_segs=4, mat_idx=1)
        lg.box((sgn * 0.62, dy - 0.18, 0.16), (0.52, 0.90, 0.32), taper_top=(0.82, 0.74), mat_idx=1)
        out[pname] = lg
    return out


# --------------------------- 6. CenserWarden (5-Link Hanging Chain & Spiked Thurible) ---------------------------

def _build_censer_warden() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    t = MeshBuilder()
    t.loft([
        _make_ring((0.0, 0.06, 0.62), 0.98, 0.76, 8, mod=lambda a: 1.0 + 0.09 * math.sin(a * 4.0)),
        _make_ring((0.0, 0.04, 2.02), 0.72, 0.58, 8),
        _make_ring((0.0, 0.0, 3.45), 0.64, 0.50, 8),
        _make_ring((0.0, -0.04, 4.92), 0.88, 0.58, 8),
        _make_ring((0.0, -0.06, 5.54), 0.62, 0.46, 8),
    ], mat_idx=0)
    t.torus((0.0, 0.0, 3.12), 0.66, 0.095, major_segs=10, minor_segs=4, mat_idx=1)
    t.torus((0.0, -0.06, 5.42), 0.84, 0.12, major_segs=10, minor_segs=4, mat_idx=1)
    # 4 chain-weighted monastic stoles hanging from belt
    for ang, ln in ((-2.3, 1.78), (-0.75, 1.98), (0.75, 1.92), (2.3, 1.72)):
        bx, by = 0.64 * math.sin(ang), -0.50 * math.cos(ang)
        t.loft([
            _make_ring((bx, by, 3.08), 0.11, 0.035, 4, rot=(0.0, 0.0, ang)),
            _make_ring((bx * 1.24, by * 1.20, 3.08 - ln), 0.075, 0.028, 4, rot=(0.0, 0.0, ang)),
        ], mat_idx=1)
    out["Torso"] = t

    # Chest: small high crescent throat-clasp (replaces square chest gem!)
    ch = MeshBuilder()
    ch.torus((0.0, -0.58, 4.66), 0.24, 0.075, major_segs=8, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=0)
    out["Chest"] = ch

    # Head: PIERCED DOMED SMOKING-CENSER-LID HELM (NO pointed hood!)
    hd = MeshBuilder()
    hd.loft([_make_ring((0.0, -0.08, 5.56), 0.44, 0.44, 8), _make_ring((0.0, -0.08, 5.96), 0.56, 0.56, 8)], mat_idx=0)
    # Flared bronze censer-lid brim + stepped pierced dome + top smoke chimney ring
    hd.torus((0.0, -0.08, 6.02), 0.72, 0.095, major_segs=10, minor_segs=4, mat_idx=1)
    hd.loft([_make_ring((0.0, -0.08, 6.02), 0.64, 0.64, 8), _make_ring((0.0, -0.08, 6.38), 0.48, 0.48, 8), _make_ring((0.0, -0.08, 6.66), 0.24, 0.24, 8)], mat_idx=1)
    hd.torus((0.0, -0.08, 6.72), 0.18, 0.048, major_segs=8, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    # 6 perimeter vent chimney studs around smoking dome
    for k in range(6):
        a = k * math.pi / 3.0
        hd.spike((0.52 * math.cos(a), -0.08 + 0.52 * math.sin(a), 6.18), (0.64 * math.cos(a), -0.08 + 0.64 * math.sin(a), 6.46), 0.075, segs=4, mat_idx=1)
    hd.box((0.0, -0.56, 5.84), (0.56, 0.14, 0.14), mat_idx=1)
    out["Head"] = hd

    la = MeshBuilder()
    la.tube([(-1.26, -0.02, 5.26), (-1.42, -0.24, 4.38), (-1.34, -0.56, 3.92)], [0.28, 0.26, 0.22], segs=6, mat_idx=0)
    la.torus((-1.36, -0.44, 4.10), 0.26, 0.055, major_segs=8, minor_segs=4, rot=(1.0, 0.0, 0.0), mat_idx=1)
    out["LeftArm"] = la

    ra = MeshBuilder()
    ra.tube([(1.26, -0.02, 5.26), (1.42, -0.20, 4.24), (1.28, -0.54, 3.48)], [0.28, 0.26, 0.22], segs=6, mat_idx=0)
    ra.chain((1.28, -0.56, 3.36), (1.28, -0.58, 2.24), links=3, width=0.18, tube_r=0.036, mat_idx=1)
    ra.torus((1.28, -0.56, 3.36), 0.22, 0.045, major_segs=8, minor_segs=4, mat_idx=1)
    out["RightArm"] = ra

    cc = MeshBuilder()
    cc.chain((-1.32, -0.52, 3.90), (-1.32, -0.52, 2.38), links=5, width=0.20, tube_r=0.042, mat_idx=1)
    out["CenserChain"] = cc

    # Hollow spiked spherical thurible censer head w/ 6 vertical cage ribs & crown rim
    cx, cy, cz = -1.32, -0.52, 1.82
    cn = MeshBuilder()
    outer = [_make_ring((cx, cy, cz - 0.56), 0.20, 0.20, 8), _make_ring((cx, cy, cz - 0.18), 0.66, 0.66, 8), _make_ring((cx, cy, cz + 0.28), 0.62, 0.62, 8), _make_ring((cx, cy, cz + 0.62), 0.26, 0.26, 8)]
    inner = [_make_ring((cx, cy, cz - 0.22), 0.44, 0.44, 8), _make_ring((cx, cy, cz + 0.28), 0.42, 0.42, 8)]
    cn.hollow_revolve(outer, inner, mat_idx=0)
    cn.torus((cx, cy, cz + 0.34), 0.64, 0.055, major_segs=10, minor_segs=4, mat_idx=1)
    for k in range(6):
        ang = k * math.pi / 3.0
        cn.tube([(cx + 0.58 * math.cos(ang), cy + 0.58 * math.sin(ang), cz - 0.28), (cx + 0.72 * math.cos(ang), cy + 0.72 * math.sin(ang), cz + 0.04), (cx + 0.54 * math.cos(ang), cy + 0.54 * math.sin(ang), cz + 0.42)], [0.042, 0.042, 0.036], segs=4, mat_idx=1)
    for k in range(4):
        ang = k * math.pi * 0.5
        cn.spike((cx + 0.62 * math.cos(ang), cy + 0.62 * math.sin(ang), cz), (cx + 1.06 * math.cos(ang), cy + 1.06 * math.sin(ang), cz), 0.11, segs=4, mat_idx=1)
    cn.spike((cx, cy, cz - 0.54), (cx, cy, cz - 1.08), 0.13, segs=4, mat_idx=1)
    out["CenserHead"] = cn

    cg = MeshBuilder()
    cg.loft([_make_ring((cx, cy, cz - 0.28), 0.48, 0.48, 8), _make_ring((cx, cy, cz + 0.05), 0.72, 0.72, 8), _make_ring((cx, cy, cz + 0.36), 0.48, 0.48, 8)], mat_idx=0)
    out["CenserGlow"] = cg

    for pname, sgn in (("LeftLeg", -1.0), ("RightLeg", 1.0)):
        lg = MeshBuilder()
        lg.tube([(sgn * 0.46, 0.0, 1.90), (sgn * 0.50, -0.06, 0.78), (sgn * 0.50, -0.10, 0.14)], [0.24, 0.20, 0.22], segs=6, mat_idx=0)
        lg.box((sgn * 0.50, -0.22, 0.14), (0.44, 0.74, 0.28), mat_idx=1)
        out[pname] = lg
    return out


# --------------------------- 7. FurnacePrecentor (Elite — 5 Organ Pipes & Grand Crozier, <=3,500!) ---------------------------

def _build_furnace_precentor() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    t = MeshBuilder()
    t.loft([
        _make_ring((0.0, 0.08, 0.78), 1.32, 0.96, 8, mod=lambda a: 1.0 + 0.09 * math.cos(a * 4.0)),
        _make_ring((0.0, 0.04, 2.38), 0.94, 0.70, 8),
        _make_ring((0.0, 0.0, 4.10), 0.88, 0.64, 8),
        _make_ring((0.0, -0.04, 5.76), 1.24, 0.76, 8),
        _make_ring((0.0, -0.08, 6.62), 0.88, 0.58, 8),
    ], mat_idx=0)
    t.torus((0.0, 0.0, 3.68), 0.90, 0.13, major_segs=10, minor_segs=4, mat_idx=1)
    t.torus((0.0, -0.06, 6.46), 0.94, 0.14, major_segs=10, minor_segs=4, mat_idx=1)
    # 4 embroidered vertical skirt panels around waist
    for ang in (-2.4, -0.78, 0.78, 2.4):
        bx, by = 0.88 * math.sin(ang), -0.64 * math.cos(ang)
        t.loft([
            _make_ring((bx, by, 3.64), 0.20, 0.045, 4, rot=(0.0, 0.0, ang)),
            _make_ring((bx * 1.38, by * 1.30, 1.36), 0.14, 0.035, 4, rot=(0.0, 0.0, ang)),
        ], mat_idx=1)
    out["Torso"] = t

    ch = MeshBuilder()
    ch.loft([_make_ring((0.0, -0.68, 4.46), 0.36, 0.16, 7), _make_ring((0.0, -0.78, 4.92), 0.42, 0.22, 7), _make_ring((0.0, -0.68, 5.38), 0.34, 0.16, 7)], mat_idx=0)
    out["Chest"] = ch

    # Grand dorsal fan of 5 iron cathedral organ pipes w/ soundboard buttresses & 2 liturgical chains
    pf = MeshBuilder()
    for px, top_z in ((-1.20, 7.62), (-0.60, 8.20), (0.0, 8.78), (0.60, 8.20), (1.20, 7.62)):
        pf.tube([(px, 1.08, 4.48), (px, 1.08, top_z)], [0.22, 0.24], segs=6, mat_idx=1)
        pf.torus((px, 1.08, top_z - 0.12), 0.26, 0.045, major_segs=8, minor_segs=4, mat_idx=1)
        pf.torus((px, 1.08, 5.92), 0.25, 0.04, major_segs=6, minor_segs=4, mat_idx=1)
    for sgn in (-1.0, 1.0):
        pf.tube([(sgn * 1.48, 1.04, 4.86), (sgn * 1.68, 1.04, 6.26), (sgn * 1.28, 1.06, 7.36)], [0.14, 0.12, 0.10], segs=5, mat_idx=1)
        pf.chain((sgn * 1.56, 1.04, 5.92), (sgn * 1.68, 1.06, 3.88), links=4, width=0.18, tube_r=0.038, mat_idx=1)
    pf.box((0.0, 1.04, 4.96), (2.96, 0.48, 0.62), mat_idx=0)
    out["PipeFins"] = pf

    for gname, gx, gz in (("LeftPipeGlow", -1.20, 7.82), ("CenterPipeGlow", 0.0, 8.98), ("RightPipeGlow", 1.20, 7.82)):
        pg = MeshBuilder()
        pg.spike((gx, 1.08, gz - 0.24), (gx, 1.08, gz + 0.56), 0.24, segs=5, mat_idx=0)
        out[gname] = pg

    hd = MeshBuilder()
    hd.loft([_make_ring((0.0, -0.08, 6.72), 0.48, 0.48, 8), _make_ring((0.0, -0.10, 7.36), 0.54, 0.52, 8), _make_ring((0.0, -0.08, 8.08), 0.34, 0.36, 8), _make_ring((0.0, -0.04, 8.62), 0.14, 0.16, 8)], mat_idx=0)
    hd.box((0.0, -0.58, 7.26), (0.62, 0.20, 0.72), mat_idx=1)
    for sgn in (-1.0, 1.0):
        hd.spike((sgn * 0.46, -0.12, 7.42), (sgn * 0.88, -0.18, 8.12), 0.10, segs=4, mat_idx=1)
    out["Head"] = hd

    la = MeshBuilder()
    la.loft([_make_ring((-1.72, 0.0, 6.66), 0.52, 0.46, 8), _make_ring((-1.90, 0.0, 6.18), 0.64, 0.56, 8)], mat_idx=1)
    la.tube([(-1.72, 0.0, 6.20), (-1.94, -0.26, 5.10), (-1.84, -0.82, 4.46)], [0.34, 0.28, 0.26], segs=6, mat_idx=0)
    out["LeftArm"] = la

    ra = MeshBuilder()
    ra.loft([_make_ring((1.72, 0.0, 6.66), 0.52, 0.46, 8), _make_ring((1.90, 0.0, 6.18), 0.64, 0.56, 8)], mat_idx=1)
    ra.tube([(1.72, 0.0, 6.20), (1.94, -0.24, 5.16), (1.82, -0.78, 4.86)], [0.34, 0.28, 0.26], segs=6, mat_idx=0)
    ra.torus((1.84, -0.72, 4.88), 0.28, 0.055, major_segs=8, minor_segs=4, rot=(1.1, 0.0, 0.0), mat_idx=1)
    out["RightArm"] = ra

    # Grand curled shepherd's crozier staff w/ lantern cage finial
    cr = MeshBuilder()
    cr.tube([(-1.84, -0.82, 0.62), (-1.84, -0.82, 4.46), (-1.84, -0.82, 7.12), (-1.84, -1.28, 7.72), (-1.84, -1.86, 7.56), (-1.84, -1.86, 6.96)], [0.11, 0.10, 0.11, 0.11, 0.10, 0.08], segs=6, mat_idx=1)
    cr.torus((-1.84, -1.42, 7.34), 0.36, 0.05, major_segs=8, minor_segs=4, rot=(0.0, math.pi * 0.5, 0.0), mat_idx=1)
    out["Crozier"] = cr

    cg = MeshBuilder()
    cg.loft([_make_ring((-1.84, -1.42, 7.04), 0.24, 0.24, 6), _make_ring((-1.84, -1.42, 7.36), 0.30, 0.30, 6), _make_ring((-1.84, -1.42, 7.62), 0.18, 0.18, 6)], mat_idx=0)
    out["CrozierGlow"] = cg

    for pname, sgn in (("LeftLeg", -1.0), ("RightLeg", 1.0)):
        lg = MeshBuilder()
        lg.tube([(sgn * 0.68, 0.0, 2.52), (sgn * 0.72, -0.06, 1.04), (sgn * 0.72, -0.10, 0.16)], [0.32, 0.26, 0.30], segs=6, mat_idx=0)
        lg.box((sgn * 0.72, -0.22, 0.16), (0.56, 0.88, 0.32), mat_idx=1)
        out[pname] = lg
    return out


# --------------------------- Registry (exact #162 / #163 / #164 contracts) ---------------------------

@dataclass(frozen=True)
class PartSpec:
    name: str
    parent_limb: str
    pivot_blender: Vec3
    textured: bool
    emissive: bool = False
    glow_slot: str | None = None
    resting_color_hex: str | None = None


@dataclass(frozen=True)
class EnemySpec:
    enemy_id: str
    display_name: str
    role: str
    is_elite: bool
    floors_proposed: str
    palette: dict[str, str]
    parts: tuple[PartSpec, ...]
    animation_poses: dict[str, str]
    builder: Callable[[], dict[str, MeshBuilder]]


ENEMY_SPECS: dict[str, EnemySpec] = {
    "kiln_reaver": EnemySpec(
        "kiln_reaver", "KilnReaver", "Twin-chimney piston bruiser", False, "F11-F24",
        {"main": "#695E62", "trim": "#9C8479", "chest": "#B8491C", "tellTint": "#E21E34"},
        (
            PartSpec("Torso", "Torso", (0.0, 0.0, 3.9), True),
            PartSpec("Head", "Head", (0.0, -0.1, 5.56), True),
            PartSpec("LeftArm", "LeftArm", (-1.66, 0.0, 4.95), True),
            PartSpec("RightArm", "RightArm", (1.66, 0.0, 4.95), True),
            PartSpec("LeftLeg", "LeftLeg", (-0.68, 0.0, 2.04), True),
            PartSpec("RightLeg", "RightLeg", (0.68, 0.0, 2.04), True),
            PartSpec("Chest", "Torso", (0.0, -0.72, 3.95), False, emissive=True, resting_color_hex="#B8491C"),
            PartSpec("LeftGauntletGlow", "LeftArm", (-1.66, 0.0, 4.95), False, glow_slot="strike", resting_color_hex="#FFFFFF"),
            PartSpec("RightGauntletGlow", "RightArm", (1.66, 0.0, 4.95), False, glow_slot="strike", resting_color_hex="#FFFFFF"),
        ),
        {"ReaverSlam": "Twin crimson #E21E34 piston-gauntlet ground slam.", "ReaverRush": "Charges forward behind twin chimney heat vents."},
        _build_kiln_reaver,
    ),
    "cinder_scribe": EnemySpec(
        "cinder_scribe", "CinderScribe", "Ledger-slab ranged archivist", False, "F12-F24",
        {"main": "#5C6478", "trim": "#A2AEC4", "chest": "#4B7AA8", "tellTint": "#78CEFF"},
        (
            PartSpec("Torso", "Torso", (0.0, 0.0, 3.55), True),
            PartSpec("Head", "Head", (0.0, -0.06, 5.08), True),
            PartSpec("LeftArm", "LeftArm", (-0.94, 0.0, 4.62), True),
            PartSpec("RightArm", "RightArm", (0.94, 0.0, 4.62), True),
            PartSpec("LeftLeg", "LeftLeg", (-0.34, 0.0, 1.58), True),
            PartSpec("RightLeg", "RightLeg", (0.34, 0.0, 1.58), True),
            PartSpec("BackTablet", "Torso", (0.0, 0.84, 4.15), True),
            PartSpec("Chest", "Torso", (0.0, -0.48, 3.65), False, emissive=True, resting_color_hex="#4B7AA8"),
            PartSpec("StylusGlow", "LeftArm", (-0.94, 0.0, 4.62), False, glow_slot="strike", resting_color_hex="#FFFFFF"),
        ),
        {"ScribeMark": "Inscribes an ice-blue #78CEFF arc bolt with giant quill stylus."},
        _build_cinder_scribe,
    ),
    "choir_mender": EnemySpec(
        "choir_mender", "ChoirMender", "Winged shoulder-harp support", False, "F10-F22",
        {"main": "#5E6A82", "trim": "#A4B2CC", "chest": "#4B7AA8", "tellTint": "#78CEFF"},
        (
            PartSpec("Torso", "Torso", (0.0, 0.0, 3.45), True),
            PartSpec("Head", "Head", (0.0, -0.04, 4.97), True),
            PartSpec("LeftArm", "LeftArm", (-0.92, 0.0, 4.62), True),
            PartSpec("RightArm", "RightArm", (0.92, 0.0, 4.62), True),
            PartSpec("LeftLeg", "LeftLeg", (-0.3, 0.0, 1.52), True),
            PartSpec("RightLeg", "RightLeg", (0.3, 0.0, 1.52), True),
            PartSpec("ShoulderHarp", "Torso", (0.0, 0.8, 4.65), True),
            PartSpec("Chest", "Torso", (0.0, -0.48, 3.55), False, emissive=True, resting_color_hex="#4B7AA8"),
            PartSpec("HarpGlow", "Torso", (0.0, 0.8, 4.65), False, glow_slot="strike", resting_color_hex="#FFFFFF"),
        ),
        {"MenderHymn": "Resonates shoulder harp strings emitting pale-blue #78CEFF pulse."},
        _build_choir_mender,
    ),
    "moth_vesper": EnemySpec(
        "moth_vesper", "MothVesper", "Nocturne ash-moth skirmisher", False, "F11-F23",
        {"main": "#6B627E", "trim": "#ACA2C2", "chest": "#8F62C8", "tellTint": "#9822FF"},
        (
            PartSpec("Torso", "Torso", (0.0, 0.0, 3.15), True),
            PartSpec("Head", "Head", (0.0, -0.04, 4.36), True),
            PartSpec("LeftArm", "LeftArm", (-0.82, 0.0, 4.18), True),
            PartSpec("RightArm", "RightArm", (0.82, 0.0, 4.18), True),
            PartSpec("LeftLeg", "LeftLeg", (-0.28, 0.0, 1.68), True),
            PartSpec("RightLeg", "RightLeg", (0.28, 0.0, 1.68), True),
            PartSpec("LeftWing", "Torso", (-0.58, 0.82, 3.85), True),
            PartSpec("RightWing", "Torso", (0.58, 0.82, 3.85), True),
            PartSpec("Chest", "Torso", (0.0, -0.46, 3.3), False, emissive=True, resting_color_hex="#8F62C8"),
            PartSpec("LeftWingGlow", "LeftWing", (-0.58, 0.82, 3.85), False, glow_slot="strike", resting_color_hex="#FFFFFF"),
            PartSpec("RightWingGlow", "RightWing", (0.58, 0.82, 3.85), False, glow_slot="strike", resting_color_hex="#FFFFFF"),
        ),
        {"VesperFlutter": "Sweeps wide ash wings scattering violet #9822FF dusk dust."},
        _build_moth_vesper,
    ),
    "relic_phalanx": EnemySpec(
        "relic_phalanx", "RelicPhalanx", "Twin-buckler tomb lancer", False, "F12-F24",
        {"main": "#6A657A", "trim": "#A7A1B5", "chest": "#8F62C8", "tellTint": "#9822FF"},
        (
            PartSpec("Torso", "Torso", (0.0, 0.0, 4.3), True),
            PartSpec("Head", "Head", (0.0, -0.08, 5.97), True),
            PartSpec("LeftArm", "LeftArm", (-1.48, 0.0, 5.55), True),
            PartSpec("RightArm", "RightArm", (1.48, 0.0, 5.55), True),
            PartSpec("LeftLeg", "LeftLeg", (-0.58, 0.0, 2.3), True),
            PartSpec("RightLeg", "RightLeg", (0.58, 0.0, 2.3), True),
            PartSpec("LeftBuckler", "LeftArm", (-1.48, 0.0, 5.55), True),
            PartSpec("RightBuckler", "RightArm", (1.48, 0.0, 5.55), True),
            PartSpec("Spear", "LeftArm", (-1.48, 0.0, 5.55), True),
            PartSpec("Chest", "Torso", (0.0, -0.64, 4.42), False, emissive=True, resting_color_hex="#8F62C8"),
            PartSpec("SpearGlow", "LeftArm", (-1.48, 0.0, 5.55), False, glow_slot="strike", resting_color_hex="#FFFFFF"),
        ),
        {"PhalanxThrust": "Long barbed violet #9822FF lunge between braced bucklers."},
        _build_relic_phalanx,
    ),
    "censer_warden": EnemySpec(
        "censer_warden", "CenserWarden", "Chain-thurible executioner", False, "F14-F24",
        {"main": "#685E60", "trim": "#A18C84", "chest": "#B8491C", "tellTint": "#FF5C1C"},
        (
            PartSpec("Torso", "Torso", (0.0, 0.0, 3.85), True),
            PartSpec("Head", "Head", (0.0, -0.06, 5.64), True),
            PartSpec("LeftArm", "LeftArm", (-1.26, 0.0, 5.33), True),
            PartSpec("RightArm", "RightArm", (1.26, 0.0, 5.33), True),
            PartSpec("LeftLeg", "LeftLeg", (-0.46, 0.0, 1.92), True),
            PartSpec("RightLeg", "RightLeg", (0.46, 0.0, 1.92), True),
            PartSpec("CenserChain", "LeftArm", (-1.26, 0.0, 5.33), True),
            PartSpec("CenserHead", "LeftArm", (-1.32, -0.52, 2.24), True),
            PartSpec("Chest", "Torso", (0.0, -0.58, 3.95), False, emissive=True, resting_color_hex="#B8491C"),
            PartSpec("CenserGlow", "LeftArm", (-1.32, -0.52, 2.24), False, glow_slot="strike", resting_color_hex="#FFFFFF"),
        ),
        {"CenserArc": "Wide pendulum swing flashing ember-orange #FF5C1C censer cage."},
        _build_censer_warden,
    ),
    "furnace_precentor": EnemySpec(
        "furnace_precentor", "FurnacePrecentor", "Elite cathedral-organ master", True, "F18-F24",
        {"main": "#605A6E", "trim": "#A39BB8", "chest": "#8F62C8", "tellTint": "#9822FF"},
        (
            PartSpec("Torso", "Torso", (0.0, 0.0, 4.78), True),
            PartSpec("Head", "Head", (0.0, -0.06, 6.9), True),
            PartSpec("LeftArm", "LeftArm", (-1.72, 0.0, 6.52), True),
            PartSpec("RightArm", "RightArm", (1.72, 0.0, 6.52), True),
            PartSpec("LeftLeg", "LeftLeg", (-0.68, 0.0, 2.56), True),
            PartSpec("RightLeg", "RightLeg", (0.68, 0.0, 2.56), True),
            PartSpec("PipeFins", "Torso", (0.0, 1.06, 5.1), True),
            PartSpec("Crozier", "LeftArm", (-1.72, 0.0, 6.52), True),
            PartSpec("Chest", "Torso", (0.0, -0.72, 4.92), False, emissive=True, resting_color_hex="#8F62C8"),
            PartSpec("LeftPipeGlow", "Torso", (-1.2, 1.08, 6.32), False, glow_slot="strike", resting_color_hex="#FFFFFF"),
            PartSpec("CenterPipeGlow", "Torso", (0.0, 1.08, 6.76), False, glow_slot="strike", resting_color_hex="#FFFFFF"),
            PartSpec("RightPipeGlow", "Torso", (1.2, 1.08, 6.32), False, glow_slot="strike", resting_color_hex="#FFFFFF"),
            PartSpec("CrozierGlow", "LeftArm", (-1.72, 0.0, 6.52), False, glow_slot="strike", resting_color_hex="#FFFFFF"),
        ),
        {"PrecentorChord": "Fires dorsal organ-pipe violet #9822FF shockwave.", "PrecentorSweep": "Grand curled crozier strike."},
        _build_furnace_precentor,
    ),
}


# --------------------------- Pure-Python seamless readable PBR textures ---------------------------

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
    rows_ma, rows_mr, rows_ta, rows_tr = [], [], [], []
    for y in range(size):
        v = y / size
        ma, mr, ta, tr = bytearray(), bytearray(), bytearray(), bytearray()
        for x in range(size):
            u = x / size
            n1 = _fbm(u, v, 8, 3, seed_off)
            n2 = _fbm(u, v, 16, 2, seed_off + 97)
            wave = 0.08 * math.sin(2.0 * math.pi * (u * 2.0 + n1 * 0.25)) * math.cos(2.0 * math.pi * v * 2.0)
            wear = max(0.0, n2 - 0.50) * 2.0
            shade = 0.88 + (n1 - 0.5) * 0.78 + 0.22 * wear + wave
            ma.extend((_clamp_u8(c_main[0] * shade + 10.0), _clamp_u8(c_main[1] * shade + 9.0), _clamp_u8(c_main[2] * shade + 10.0)))
            rg0 = _clamp_u8(152 + 68 * (1.0 - n1) - 26 * wear)
            mr.extend((rg0, rg0, rg0))

            rivet = 1.0 if (((x % 32) - 16) ** 2 + ((y % 32) - 16) ** 2) < 9 else 0.0
            tshade = 0.88 + 0.54 * (n2 - 0.15) + 0.18 * rivet + wave * 0.9
            ta.extend((_clamp_u8(c_trim[0] * tshade + 10.0 * rivet + 6.0), _clamp_u8(c_trim[1] * tshade + 8.0 * rivet + 6.0), _clamp_u8(c_trim[2] * tshade + 6.0 * rivet + 6.0)))
            rg1 = _clamp_u8(110 + 66 * (1.0 - n2) - 28 * rivet)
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
    parts_out, weld_out, weld_parent_out, piv_deltas_out = {}, {}, {}, {}
    all_mins, all_maxs, total_tris = [], [], 0
    for p in spec.parts:
        mb = meshes[p.name]
        mn, mx = mb.bounds()
        total_tris += len(mb.tris)
        all_mins.append(mn)
        all_maxs.append(mx)
        pp = spec_by_name[p.parent_limb].pivot_blender
        wp = compute_weld_offset_roblox(mn, mx, p.pivot_blender)
        wf = compute_weld_offset_roblox(mn, mx, pp)
        pd = blender_to_roblox_vec((p.pivot_blender[0] - pp[0], p.pivot_blender[1] - pp[1], p.pivot_blender[2] - pp[2]))
        weld_out[p.name], weld_parent_out[p.name], piv_deltas_out[p.name] = wp, wf, pd
        parts_out[p.name] = {
            "parentLimb": p.parent_limb,
            "pivotBlender": list(p.pivot_blender),
            "pivotRoblox": blender_to_roblox_vec(p.pivot_blender),
            "bboxMinBlender": mn,
            "bboxMaxBlender": mx,
            "plannedWeldOffsetRoblox": wp,
            "plannedWeldOffsetFromParentLimbRoblox": wf,
            "accessoryPivotMinusParentPivotRoblox": pd,
            "builtTriangles": len(mb.tris),
            "textured": p.textured,
            "emissive": p.emissive,
            "glowSlot": p.glow_slot,
            "restingColorHex": p.resting_color_hex,
        }
    return {
        "assetId": spec.enemy_id,
        "displayName": spec.display_name,
        "status": "SCULPTED_V2_UNTESTED_IN_BLENDER",
        "boundsBasis": "EXACT_SCULPTED_VERTEX_BOUNDS",
        "role": spec.role,
        "isElite": spec.is_elite,
        "floorsProposed": spec.floors_proposed,
        "facingBlender": "-Y",
        "widthStuds": round(max(mx[0] for mx in all_maxs) - min(mn[0] for mn in all_mins), 4),
        "depthStuds": round(max(mx[1] for mx in all_maxs) - min(mn[1] for mn in all_mins), 4),
        "heightStuds": round(max(mx[2] for mx in all_maxs), 4),
        "feetMinZ": round(min(mn[2] for mn in all_mins), 4),
        "builtTriangles": total_tris,
        "triangleBudget": 3500,
        "textureBudget": 4,
        "palette": spec.palette,
        "parts": parts_out,
        "weldOffsetsRoblox": weld_out,
        "weldOffsetsFromParentLimbRoblox": weld_parent_out,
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


def _make_textured_mat(name: str, ap: Path, rp: Path, metallic: float = 0.28) -> Any:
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
    ia = bpy.data.images.load(str(ap), check_existing=True)
    ia.colorspace_settings.name = "sRGB"
    ia.pack()
    ta = nt.nodes.new("ShaderNodeTexImage")
    ta.image = ia
    nt.links.new(mp.outputs["Vector"], ta.inputs["Vector"])
    nt.links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])
    ir = bpy.data.images.load(str(rp), check_existing=True)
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
        ax, ay, az = abs(f.normal.x), abs(f.normal.y), abs(f.normal.z)
        for loop in f.loops:
            co = loop.vert.co
            loop[uv].uv = (co.x * 0.45, co.y * 0.45) if (az >= ax and az >= ay) else ((co.y * 0.45, co.z * 0.45) if ax >= ay else (co.x * 0.45, co.z * 0.45))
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
    kw: dict[str, Any] = {"filepath": str(path), "export_format": "GLB", "use_selection": True, "export_yup": True, "export_apply": True}
    if "export_materials" in bpy.ops.export_scene.gltf.get_rna_type().properties:
        kw["export_materials"] = "EXPORT"
    bpy.ops.export_scene.gltf(**kw)


def _generate_one(enemy_id: str, out_dir: Path, seed: int) -> dict[str, Any]:
    if not IN_BLENDER:
        raise RuntimeError("Blender (bpy) required; use --print-blockout-json offline.")
    _clear_scene()
    spec = ENEMY_SPECS[enemy_id]
    ed = out_dir / enemy_id
    tex_dir, exp_dir = ed / "textures", ed / "exports"
    tex_dir.mkdir(parents=True, exist_ok=True)
    exp_dir.mkdir(parents=True, exist_ok=True)
    pngs = generate_texture_pngs(enemy_id, size=256, seed=seed)
    for fn, data in pngs.items():
        (tex_dir / fn).write_bytes(data)
    mats = {
        "main": _make_textured_mat(f"{enemy_id}_main", tex_dir / f"{enemy_id}_main_albedo.png", tex_dir / f"{enemy_id}_main_roughness.png", 0.24),
        "trim": _make_textured_mat(f"{enemy_id}_trim", tex_dir / f"{enemy_id}_trim_albedo.png", tex_dir / f"{enemy_id}_trim_roughness.png", 0.48),
        "chest": _make_untextured_mat(f"{enemy_id}_chest", spec.palette["chest"], 3.8, 0.28),
        "glow": _make_untextured_mat(f"{enemy_id}_tell_glow", "#FFFFFF", 0.0, 0.50),
    }
    col = bpy.data.collections.new(enemy_id)
    bpy.context.scene.collection.children.link(col)
    meshes = build_enemy_meshes(enemy_id)
    objs = [_emit_blender_obj(p.name, meshes[p.name], (mats["main"], mats["trim"]) if p.textured else ((mats["chest"],) if p.name == "Chest" else (mats["glow"],)), col) for p in spec.parts]
    blend_path, glb_path = exp_dir / f"{enemy_id}.blend", exp_dir / f"{enemy_id}.glb"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))
    _safe_gltf(glb_path, objs)
    manifest = blockout_summary(enemy_id)
    manifest["status"] = "GENERATED_IN_BLENDER"
    manifest["files"] = {"blend": str(blend_path), "glb": str(glb_path), "textures": sorted(pngs.keys())}
    (ed / "PROPOSED_IMPORT_MANIFEST.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    return manifest


def parse_args(argv: list[str]) -> argparse.Namespace:
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    p = argparse.ArgumentParser(description="ART-07 V2 Group 2 enemy generator (F6-F25 completion)")
    p.add_argument("--enemy", choices=("all",) + DEFAULT_ENEMIES, default="all")
    p.add_argument("--out-dir", default="/tmp/ascend-test/art07_v2_group2")
    p.add_argument("--seed", type=int, default=2026)
    p.add_argument("--print-blockout-json", action="store_true")
    return p.parse_args(argv)


def main() -> None:
    args = parse_args(sys.argv[1:])
    targets = list(DEFAULT_ENEMIES) if args.enemy == "all" else [args.enemy]
    if args.print_blockout_json:
        print(json.dumps({eid: blockout_summary(eid) for eid in targets}, indent=2))
        return
    results = [_generate_one(eid, Path(args.out_dir), args.seed) for eid in targets]
    print(json.dumps({"generated": [r["assetId"] for r in results], "count": len(results)}, indent=2))


if __name__ == "__main__":
    main()
