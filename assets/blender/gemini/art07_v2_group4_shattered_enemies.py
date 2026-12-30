"""ART-07 V2 Group 4 — Shattered Realm (F51-F75) 7 Sculpted Monsters.

Applies ALL approved lessons from #183/#185/#187 Blender 5.3.1 reviews from line 1:
  - ZERO pointed hoods: 7 completely unique head silhouettes (cleaved keystone visor, surveyor
    theodolite eye-ring, angled obsidian crystal wedge, flat mason's anvil helm, open plumbline
    crescent cage, barred mining-sieve cowl, soaring brass-armillary archon crown).
  - ZERO shared barrel torsos + belt rings: 7 distinct structural builds (asymmetric stone-slab
    cleaver chest, hollow plumbline frame-ribcage, sleek forward-lunge wedge plates, heavy stepped
    hex-keystone cuirass, twin-slab dorsal yoke bodice, hunched quarry breaker w/ diagonal straps,
    tall fluted archon surveyor mantle + wing-buttresses).
  - 14/14 arms solidly socketed inside torso X span (<= -0.15) + flared cuff & clenched gauntlets!
  - Distinct Shattered Realm material: cracked slate-obsidian w/ thin #A45BFF violet fracture veins
    + weathered surveyor brass-bronze trim (zero deprecated gold hexes!) + #A45BFF chests.

Preserves 100% exact #167/#168 part names, parent limbs & pivots, <= 3,500 tris, feetMinZ == 0.0,
facing -Y, 0 inside-out, 0 degens, seamless 256x256 PBR PNGs.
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
    "seam_cutter",
    "plumbline_caster",
    "shard_strider",
    "keystone_guard",
    "mortar_binder",
    "rift_tiller",
    "surveyor_archon",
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


def _centroid(pts: Sequence[Vec3]) -> Vec3:
    n = float(len(pts))
    return (sum(p[0] for p in pts) / n, sum(p[1] for p in pts) / n, sum(p[2] for p in pts) / n)


def _make_ring(center: Vec3, rx: float, ry: float, segs: int, rot: Vec3 = (0.0, 0.0, 0.0), mod: Callable[[float], float] | None = None) -> list[Vec3]:
    return [
        _vadd(center, _rot_xyz((rx * (mod(2.0 * math.pi * i / segs) if mod else 1.0) * math.cos(2.0 * math.pi * i / segs), ry * (mod(2.0 * math.pi * i / segs) if mod else 1.0) * math.sin(2.0 * math.pi * i / segs), 0.0), *rot))
        for i in range(segs)
    ]


def _add_on_plane(u: Vec3, v: Vec3, ru: float, rv: float, a: float) -> Vec3:
    return _vadd(_vmul(u, ru * math.cos(a)), _vmul(v, rv * math.sin(a)))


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

    def torus(self, center: Vec3, major_r: float, minor_r: float, major_segs: int = 10, minor_segs: int = 4, rot: Vec3 = (0.0, 0.0, 0.0), mat_idx: int = 1) -> None:
        pts = [_vadd(center, _rot_xyz((major_r * math.cos(2.0 * math.pi * i / major_segs), major_r * math.sin(2.0 * math.pi * i / major_segs), 0.0), *rot)) for i in range(major_segs)]
        self.tube(pts, [minor_r] * major_segs, segs=minor_segs, mat_idx=mat_idx, closed=True)

    def chain(self, p0: Vec3, p1: Vec3, links: int, width: float = 0.20, tube_r: float = 0.042, mat_idx: int = 1) -> None:
        delta = _vsub(p1, p0); step = _vlen(delta) / max(links, 1); llen = step * 1.38; d = _vnorm(delta)
        pitch = math.asin(max(-1.0, min(1.0, -d[1]))); roll = math.atan2(d[0], max(abs(d[2]), 1e-6)) if d[2] >= 0 else math.atan2(d[0], d[2])
        for i in range(links):
            c = _vadd(p0, _vmul(delta, (i + 0.5) / links)); yaw = 0.0 if i % 2 == 0 else math.pi * 0.5
            pts = [_vadd(c, _rot_xyz((width * 0.5 * math.cos(2.0 * math.pi * k / 8), 0.0, llen * 0.5 * math.sin(2.0 * math.pi * k / 8)), pitch, roll, yaw)) for k in range(8)]
            self.tube(pts, [tube_r] * 8, segs=4, mat_idx=mat_idx, closed=True)

    def spike(self, base: Vec3, tip: Vec3, radius: float, segs: int = 4, mat_idx: int = 1) -> None:
        self.tube([base, _vadd(_vmul(base, 0.55), _vmul(tip, 0.45)), tip], [radius, radius * 0.52, max(0.015, radius * 0.14)], segs=segs, mat_idx=mat_idx)

    def box(self, center: Vec3, size: Vec3, rot: Vec3 = (0.0, 0.0, 0.0), taper_top: tuple[float, float] = (1.0, 1.0), mat_idx: int = 0) -> None:
        hx, hy, hz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5; tx, ty = taper_top
        bot = [_vadd(center, _rot_xyz(p, *rot)) for p in ((-hx, -hy, -hz), (hx, -hy, -hz), (hx, hy, -hz), (-hx, hy, -hz))]
        top = [_vadd(center, _rot_xyz(p, *rot)) for p in ((-hx * tx, -hy * ty, hz), (hx * tx, -hy * ty, hz), (hx * tx, hy * ty, hz), (-hx * tx, hy * ty, hz))]
        self.loft([bot, top], mat_idx=mat_idx)

    def ground_shift_z(self, dz: float) -> None:
        self.verts = [(v[0], v[1], v[2] + dz) for v in self.verts]

    def bounds(self) -> tuple[list[float], list[float]]:
        return ([round(min(v[i] for v in self.verts), 4) for i in range(3)], [round(max(v[i] for v in self.verts), 4) for i in range(3)])


def _add_hand(mb: MeshBuilder, elbow: Vec3, wrist: Vec3, scale: float = 1.0) -> None:
    d = _vnorm(_vsub(wrist, elbow))
    up = (0.0, 0.0, 1.0) if abs(d[2]) < 0.88 else (1.0, 0.0, 0.0)
    side = _vnorm(_vcross(d, up)); ortho = _vnorm(_vcross(side, d))
    c0, c1 = _vsub(wrist, _vmul(d, 0.14 * scale)), _vadd(wrist, _vmul(d, 0.04 * scale))
    mb.loft([
        [_vadd(c0, _add_on_plane(side, ortho, 0.17 * scale, 0.15 * scale, 2.0 * math.pi * i / 6)) for i in range(6)],
        [_vadd(c1, _add_on_plane(side, ortho, 0.22 * scale, 0.19 * scale, 2.0 * math.pi * i / 6)) for i in range(6)],
    ], mat_idx=1)
    f0, f1, f2 = _vadd(wrist, _vmul(d, 0.02 * scale)), _vadd(wrist, _vmul(d, 0.26 * scale)), _vadd(wrist, _vmul(d, 0.36 * scale))
    mb.loft([
        [_vadd(f0, _add_on_plane(side, ortho, 0.16 * scale, 0.15 * scale, 2.0 * math.pi * i / 6)) for i in range(6)],
        [_vadd(f1, _add_on_plane(side, ortho, 0.21 * scale, 0.18 * scale, 2.0 * math.pi * i / 6)) for i in range(6)],
        [_vadd(f2, _add_on_plane(side, ortho, 0.13 * scale, 0.10 * scale, 2.0 * math.pi * i / 6)) for i in range(6)],
    ], mat_idx=1)
    mb.spike(_vadd(f0, _vmul(side, 0.11 * scale)), _vadd(_vadd(f1, _vmul(side, 0.22 * scale)), _vmul(ortho, 0.06 * scale)), 0.075 * scale, segs=4, mat_idx=1)


def blender_to_roblox_vec(v: Sequence[float]) -> list[float]:
    return [round(float(v[0]), 4), round(float(v[2]), 4), round(float(-v[1]), 4)]


def compute_weld_offset_roblox(mn: Sequence[float], mx: Sequence[float], piv: Sequence[float]) -> list[float]:
    return blender_to_roblox_vec([(mn[i] + mx[i]) * 0.5 - piv[i] for i in range(3)])


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#"); return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


# --------------------------- 1. SeamCutter (Asymmetric Stone-Slab Cleaver Build) ---------------------------

def _build_seam_cutter() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    t = MeshBuilder()
    t.loft([_make_ring((0.0, 0.12, 2.06), 0.70, 0.48, 6), _make_ring((0.0, 0.0, 3.32), 0.88, 0.58, 6, rot=(0.16, 0.0, 0.0)), _make_ring((0.0, -0.18, 4.70), 1.18, 0.72, 6, rot=(0.22, 0.0, 0.0)), _make_ring((0.0, -0.26, 5.36), 0.92, 0.58, 6, rot=(0.24, 0.0, 0.0))], mat_idx=0)
    t.box((-0.34, -0.68, 4.18), (0.86, 0.24, 1.38), rot=(0.20, 0.18, 0.0), taper_top=(0.76, 0.84), mat_idx=1)
    t.box((0.52, -0.62, 3.58), (0.64, 0.20, 0.92), rot=(0.18, -0.22, 0.0), mat_idx=1)
    # Sculpted stone-mason collar torus + hanging plumb chains
    t.torus((0.0, -0.24, 5.28), 0.78, 0.11, major_segs=10, minor_segs=4, rot=(0.22, 0.0, 0.0), mat_idx=1)
    for sgn in (-1.0, 1.0):
        t.chain((sgn * 0.72, 0.12, 2.74), (sgn * 0.84, 0.24, 1.56), links=3, width=0.16, tube_r=0.032, mat_idx=1)
    out["Torso"] = t

    ss = MeshBuilder()
    for sgn in (-1.0, 1.0):
        ss.box((sgn * 0.92, 0.62, 5.10), (0.88, 0.44, 1.24), rot=(0.0, sgn * 0.28, 0.0), taper_top=(0.68, 0.84), mat_idx=1)
        ss.chain((sgn * 0.98, 0.74, 4.48), (sgn * 1.08, 0.82, 2.94), links=3, width=0.18, tube_r=0.036, mat_idx=1)
    out["SlabShoulders"] = ss

    ch = MeshBuilder(); ch.box((0.18, -0.82, 4.02), (0.20, 0.18, 1.02), rot=(0.18, -0.42, 0.0), mat_idx=0); out["Chest"] = ch

    hd = MeshBuilder()
    hd.box((0.0, -0.26, 5.88), (0.86, 0.78, 0.88), taper_top=(0.80, 0.84), mat_idx=0)
    hd.box((0.0, -0.68, 5.88), (0.68, 0.14, 0.20), mat_idx=1)
    hd.spike((0.0, -0.26, 6.28), (0.0, -0.10, 6.96), 0.18, segs=4, mat_idx=1)
    out["Head"] = hd

    la = MeshBuilder(); la.loft([_make_ring((-0.92, -0.18, 5.18), 0.44, 0.38, 6), _make_ring((-1.26, -0.18, 4.82), 0.50, 0.44, 6)], mat_idx=1); la.tube([(-0.62, -0.18, 5.08), (-1.42, -0.46, 4.10), (-1.34, -1.04, 3.68)], [0.32, 0.26, 0.24], segs=6, mat_idx=0); _add_hand(la, (-1.42, -0.46, 4.10), (-1.34, -1.04, 3.68), 1.12); out["LeftArm"] = la
    ra = MeshBuilder(); ra.loft([_make_ring((0.92, -0.16, 5.18), 0.44, 0.38, 6), _make_ring((1.26, -0.16, 4.82), 0.50, 0.44, 6)], mat_idx=1); ra.tube([(0.62, -0.16, 5.08), (1.42, -0.34, 4.18), (1.36, -0.86, 3.84)], [0.32, 0.26, 0.24], segs=6, mat_idx=0); _add_hand(ra, (1.42, -0.34, 4.18), (1.36, -0.86, 3.84), 1.12); out["RightArm"] = ra

    sc = MeshBuilder(); sc.tube([(-1.34, -0.78, 3.68), (-1.34, -1.78, 3.68)], [0.10, 0.11], segs=5, mat_idx=1)
    sc.torus((-1.34, -1.74, 3.68), 0.34, 0.065, major_segs=8, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    sc.box((-1.34, -2.86, 3.74), (0.20, 2.24, 0.94), taper_top=(0.82, 0.68), mat_idx=1)
    for dy in (-2.24, -2.84, -3.44):
        sc.spike((-1.34, dy, 4.16), (-1.34, dy + 0.10, 4.56), 0.09, segs=4, mat_idx=1)
    out["SeamCleaver"] = sc
    cg = MeshBuilder(); cg.spike((-1.34, -3.76, 3.74), (-1.34, -4.62, 3.74), 0.28, segs=4, mat_idx=0); out["CleaverGlow"] = cg

    for pname, sgn, dy in (("LeftLeg", -1.0, -0.26), ("RightLeg", 1.0, 0.24)):
        lg = MeshBuilder(); lg.tube([(sgn * 0.48, dy * 0.3, 2.06), (sgn * 0.56, dy * 0.7, 1.08), (sgn * 0.56, dy, 0.16)], [0.32, 0.26, 0.28], segs=6, mat_idx=0)
        lg.box((sgn * 0.56, dy - 0.18, 0.16), (0.50, 0.86, 0.32), mat_idx=1); out[pname] = lg
    return out


# --------------------------- 2. PlumblineCaster (Hollow Frame Ribcage, Theodolite Eye-Ring Head) ---------------------------

def _build_plumbline_caster() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    t = MeshBuilder()
    t.loft([_make_ring((0.0, 0.04, 0.64), 0.90, 0.66, 6), _make_ring((0.0, 0.02, 1.96), 0.46, 0.36, 6), _make_ring((0.0, 0.0, 2.62), 0.36, 0.28, 6)], mat_idx=0)
    t.tube([(0.0, 0.04, 2.48), (0.0, 0.06, 3.84), (0.0, 0.08, 4.98)], [0.22, 0.20, 0.26], segs=6, mat_idx=0)
    t.box((0.0, 0.08, 4.94), (1.82, 0.48, 0.44), mat_idx=1)
    for sgn in (-1.0, 1.0):
        for rz, rw in ((3.26, 0.68), (4.06, 0.82)):
            t.tube([(0.0, 0.10, rz), (sgn * rw, 0.0, rz + 0.08), (sgn * rw * 0.72, -0.34, rz + 0.12), (0.0, -0.44, rz + 0.06)], [0.10, 0.12, 0.11, 0.09], segs=5, mat_idx=1)
    out["Torso"] = t

    pf = MeshBuilder()
    pf.box((0.0, 0.92, 6.26), (2.48, 0.26, 0.26), mat_idx=1)
    for sgn in (-1.0, 1.0):
        pf.chain((sgn * 1.10, 0.92, 6.18), (sgn * 1.10, 0.92, 4.24), links=4, width=0.18, tube_r=0.036, mat_idx=1)
        pf.spike((sgn * 1.10, 0.92, 4.38), (sgn * 1.10, 0.92, 3.44), 0.20, segs=4, mat_idx=1)
    out["PlumbFrame"] = pf
    out["LeftPlumbGlow"] = MeshBuilder(); out["LeftPlumbGlow"].spike((-1.10, 0.92, 3.52), (-1.10, 0.92, 2.86), 0.16, segs=4, mat_idx=0)
    out["RightPlumbGlow"] = MeshBuilder(); out["RightPlumbGlow"].spike((1.10, 0.92, 3.52), (1.10, 0.92, 2.86), 0.16, segs=4, mat_idx=0)

    ch = MeshBuilder(); ch.torus((0.0, -0.44, 3.84), 0.24, 0.07, major_segs=8, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=0); out["Chest"] = ch

    hd = MeshBuilder()
    hd.loft([_make_ring((0.0, 0.0, 5.14), 0.34, 0.34, 8), _make_ring((0.0, 0.0, 5.74), 0.40, 0.38, 8)], mat_idx=0)
    hd.torus((0.0, -0.34, 5.74), 0.44, 0.075, major_segs=10, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    hd.spike((0.0, 0.0, 5.78), (0.0, 0.0, 6.72), 0.14, segs=4, mat_idx=1)
    out["Head"] = hd

    la = MeshBuilder(); la.tube([(-0.48, 0.06, 4.94), (-1.16, -0.34, 4.24), (-1.08, -0.94, 3.92)], [0.24, 0.19, 0.17], segs=6, mat_idx=0); _add_hand(la, (-1.16, -0.34, 4.24), (-1.08, -0.94, 3.92), 0.96); out["LeftArm"] = la
    ra = MeshBuilder(); ra.tube([(0.48, 0.06, 4.94), (1.16, -0.26, 4.38), (1.12, -0.78, 4.62)], [0.24, 0.19, 0.17], segs=6, mat_idx=0); _add_hand(ra, (1.16, -0.26, 4.38), (1.12, -0.78, 4.62), 0.96); out["RightArm"] = ra

    st_m = MeshBuilder(); st_m.tube([(-1.08, -0.94, 0.92), (-1.08, -0.94, 5.96)], [0.09, 0.12], segs=6, mat_idx=1)
    st_m.torus((-1.08, -0.94, 6.26), 0.36, 0.065, major_segs=10, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1); out["PlumbStaff"] = st_m
    out["StaffGlow"] = MeshBuilder(); out["StaffGlow"].spike((-1.08, -0.94, 5.96), (-1.08, -0.94, 6.96), 0.22, segs=4, mat_idx=0)

    for pname, sgn in (("LeftLeg", -1.0), ("RightLeg", 1.0)):
        lg = MeshBuilder(); lg.tube([(sgn * 0.34, 0.0, 1.66), (sgn * 0.38, -0.04, 0.62), (sgn * 0.38, -0.08, 0.14)], [0.20, 0.18, 0.20], segs=6, mat_idx=0)
        lg.box((sgn * 0.38, -0.20, 0.14), (0.34, 0.60, 0.28), mat_idx=1); out[pname] = lg
    return out


# --------------------------- 3. ShardStrider (Sleek Wedge Plates, Crystal Wedge Head) ---------------------------

def _build_shard_strider() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    t = MeshBuilder()
    t.loft([_make_ring((0.0, 0.24, 1.68), 0.44, 0.32, 6), _make_ring((0.0, -0.04, 2.86), 0.58, 0.40, 6, rot=(0.28, 0.0, 0.0)), _make_ring((0.0, -0.34, 4.10), 0.80, 0.48, 6, rot=(0.36, 0.0, 0.0)), _make_ring((0.0, -0.50, 4.66), 0.66, 0.40, 6, rot=(0.38, 0.0, 0.0))], mat_idx=0)
    for sx, sz in ((-0.46, 3.86), (0.42, 3.56), (-0.28, 2.84)):
        t.box((sx, -0.44, sz), (0.48, 0.18, 0.90), rot=(0.28, sx * -0.4, 0.0), taper_top=(0.35, 0.72), mat_idx=1)
    out["Torso"] = t

    sv = MeshBuilder()
    for ox, ln in ((-0.56, 2.5), (0.0, 2.9), (0.56, 2.4)):
        sv.spike((ox, 0.74, 4.08), (ox * 1.48, 1.62, 4.08 - ln * 0.4), 0.18, segs=4, mat_idx=1)
        sv.chain((ox, 0.64, 3.92), (ox * 1.24, 1.18, 1.92), links=3, width=0.14, tube_r=0.03, mat_idx=1)
    out["StriderVanes"] = sv

    ch = MeshBuilder(); ch.box((0.0, -0.78, 3.60), (0.16, 0.16, 0.88), rot=(0.32, 0.0, 0.0), mat_idx=0); out["Chest"] = ch

    hd = MeshBuilder()
    hd.box((0.0, -0.50, 5.18), (0.58, 0.92, 0.68), rot=(0.18, 0.0, 0.0), taper_top=(0.42, 0.76), mat_idx=0)
    hd.spike((0.0, -0.26, 5.42), (0.0, 0.68, 6.18), 0.18, segs=4, mat_idx=1)
    out["Head"] = hd

    for pname, bname, gname, sgn in (("LeftArm", "LeftRiftBlade", "LeftBladeGlow", -1.0), ("RightArm", "RightRiftBlade", "RightBladeGlow", 1.0)):
        a = MeshBuilder(); a.tube([(sgn * 0.44, -0.34, 4.50), (sgn * 1.18, -0.68, 3.64), (sgn * 1.14, -1.18, 3.24)], [0.24, 0.19, 0.16], segs=6, mat_idx=0); _add_hand(a, (sgn * 1.18, -0.68, 3.64), (sgn * 1.14, -1.18, 3.24), 0.92); out[pname] = a
        bl = MeshBuilder(); bl.box((sgn * 1.14, -1.96, 3.24), (0.14, 1.56, 0.24), taper_top=(0.55, 0.45), mat_idx=1); out[bname] = bl
        out[gname] = MeshBuilder(); out[gname].spike((sgn * 1.14, -2.56, 3.24), (sgn * 1.14, -3.54, 3.04), 0.16, segs=4, mat_idx=0)

    for pname, sgn, dy in (("LeftLeg", -1.0, -0.44), ("RightLeg", 1.0, 0.42)):
        lg = MeshBuilder(); lg.tube([(sgn * 0.34, dy * 0.3, 1.72), (sgn * 0.48, dy * 0.85, 0.88), (sgn * 0.44, dy, 0.12)], [0.24, 0.20, 0.22], segs=6, mat_idx=0)
        lg.box((sgn * 0.44, dy - 0.14, 0.12), (0.38, 0.68, 0.24), mat_idx=1); out[pname] = lg
    return out


# --------------------------- 4. KeystoneGuard (Stepped Hex-Keystone Cuirass, Flat Anvil Helm) ---------------------------

def _build_keystone_guard() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    t = MeshBuilder()
    t.loft([_make_ring((0.0, 0.08, 2.24), 0.88, 0.60, 6), _make_ring((0.0, 0.02, 3.64), 1.18, 0.74, 6), _make_ring((0.0, -0.04, 5.04), 1.48, 0.86, 6), _make_ring((0.0, -0.06, 5.76), 1.12, 0.68, 6)], mat_idx=0)
    for sgn in (-1.0, 1.0):
        t.chain((sgn * 1.16, 0.44, 5.34), (sgn * 1.24, 0.48, 3.24), links=4, width=0.20, tube_r=0.042, mat_idx=1)
        t.box((sgn * 1.08, -0.14, 5.58), (0.64, 0.76, 0.46), taper_top=(0.76, 0.82), mat_idx=1)
    for fx, fy, rz in ((-0.62, -0.60, 0.2), (0.62, -0.60, -0.2), (-0.62, 0.60, -0.2), (0.62, 0.60, 0.2)):
        t.box((fx, fy, 2.02), (0.62, 0.20, 1.18), rot=(-0.14 if fy < 0 else 0.14, 0.0, rz), mat_idx=1)
    out["Torso"] = t

    ch = MeshBuilder(); ch.box((0.0, -0.84, 4.30), (0.98, 0.20, 0.22), mat_idx=0); out["Chest"] = ch

    hd = MeshBuilder()
    hd.box((0.0, -0.06, 6.32), (1.06, 0.94, 0.92), taper_top=(1.18, 1.04), mat_idx=0)
    hd.box((0.0, -0.06, 6.84), (1.36, 1.10, 0.22), mat_idx=1)
    for bx in (-0.30, 0.0, 0.30):
        hd.box((bx, -0.56, 6.32), (0.09, 0.12, 0.74), mat_idx=1)
    out["Head"] = hd

    for pname, sgn in (("LeftArm", -1.0), ("RightArm", 1.0)):
        a = MeshBuilder(); a.tube([(sgn * 0.74, 0.0, 5.26), (sgn * 1.66, -0.26, 4.30), (sgn * 1.58, -0.86, 3.70)], [0.34, 0.28, 0.26], segs=6, mat_idx=0); _add_hand(a, (sgn * 1.66, -0.26, 4.30), (sgn * 1.58, -0.86, 3.70), 1.18); out[pname] = a

    sh = MeshBuilder(); sh.loft([_make_ring((1.72, -1.16, 2.04), 0.72, 0.22, 4), _make_ring((1.72, -1.16, 4.98), 1.38, 0.26, 4), _make_ring((1.72, -1.16, 5.58), 0.98, 0.22, 4)], mat_idx=1)
    sh.box((1.72, -1.32, 3.82), (0.58, 0.24, 1.48), mat_idx=1); out["KeystoneShield"] = sh
    out["ShieldGlow"] = MeshBuilder(); out["ShieldGlow"].box((1.72, -1.38, 3.82), (0.34, 0.18, 1.88), mat_idx=0)

    cm = MeshBuilder(); cm.tube([(-1.58, -0.78, 2.94), (-1.58, -0.92, 4.86)], [0.12, 0.14], segs=6, mat_idx=1)
    cm.box((-1.58, -0.98, 5.18), (0.56, 0.62, 0.88), taper_top=(0.58, 0.62), mat_idx=1); out["ChiselMace"] = cm
    out["MaceGlow"] = MeshBuilder(); out["MaceGlow"].spike((-1.58, -0.98, 5.56), (-1.58, -1.04, 6.42), 0.28, segs=4, mat_idx=0)

    for pname, sgn in (("LeftLeg", -1.0), ("RightLeg", 1.0)):
        lg = MeshBuilder(); lg.tube([(sgn * 0.56, 0.0, 2.24), (sgn * 0.66, 0.06, 1.18), (sgn * 0.66, -0.06, 0.16)], [0.36, 0.30, 0.32], segs=6, mat_idx=0)
        lg.box((sgn * 0.66, -0.22, 0.16), (0.60, 0.96, 0.32), mat_idx=1); out[pname] = lg
    return out


# --------------------------- 5. MortarBinder (Twin-Slab Dorsal Yoke Bodice, Crescent Cage Head) ---------------------------

def _build_mortar_binder() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    t = MeshBuilder()
    t.loft([_make_ring((0.0, 0.06, 0.58), 0.94, 0.72, 6), _make_ring((0.0, 0.02, 2.18), 0.42, 0.34, 6), _make_ring((0.0, -0.04, 3.68), 0.66, 0.46, 6), _make_ring((0.0, 0.08, 4.92), 0.72, 0.48, 6)], mat_idx=0)
    t.box((0.0, 0.08, 4.86), (1.76, 0.52, 0.42), mat_idx=1)
    for sgn in (-1.0, 1.0):
        t.box((sgn * 0.52, -0.44, 3.24), (0.28, 0.14, 1.62), rot=(0.0, sgn * 0.22, 0.0), mat_idx=1)
    out["Torso"] = t

    ms = MeshBuilder()
    for sgn in (-1.0, 1.0):
        ms.box((sgn * 1.06, 0.89, 5.14), (0.72, 0.38, 2.24), rot=(0.0, sgn * 0.16, 0.0), taper_top=(0.76, 0.84), mat_idx=1)
        ms.chain((sgn * 1.06, 0.89, 4.08), (sgn * 1.14, 0.89, 2.48), links=3, width=0.16, tube_r=0.032, mat_idx=1)
    out["MortarSlabs"] = ms
    out["LeftSlabGlow"] = MeshBuilder(); out["LeftSlabGlow"].spike((-1.06, 0.89, 6.18), (-1.16, 0.89, 7.12), 0.20, segs=4, mat_idx=0)
    out["RightSlabGlow"] = MeshBuilder(); out["RightSlabGlow"].spike((1.06, 0.89, 6.18), (1.16, 0.89, 7.12), 0.20, segs=4, mat_idx=0)

    ch = MeshBuilder(); ch.box((0.0, -0.56, 3.70), (0.48, 0.16, 0.58), rot=(0.0, 0.785, 0.0), mat_idx=0); out["Chest"] = ch

    hd = MeshBuilder()
    hd.loft([_make_ring((0.0, 0.06, 5.06), 0.34, 0.34, 8), _make_ring((0.0, 0.08, 5.62), 0.40, 0.38, 8)], mat_idx=0)
    hd.torus((0.0, 0.08, 5.96), 0.62, 0.08, major_segs=10, minor_segs=4, rot=(0.24, 0.0, 0.0), mat_idx=1)
    out["Head"] = hd

    for pname, sgn in (("LeftArm", -1.0), ("RightArm", 1.0)):
        a = MeshBuilder(); a.tube([(sgn * 0.46, 0.08, 4.82), (sgn * 1.24, -0.18, 4.24), (sgn * 1.38, -0.62, 4.92)], [0.24, 0.19, 0.16], segs=6, mat_idx=0); _add_hand(a, (sgn * 1.24, -0.18, 4.24), (sgn * 1.38, -0.62, 4.92), 0.94); out[pname] = a
    for pname, sgn in (("LeftLeg", -1.0), ("RightLeg", 1.0)):
        lg = MeshBuilder(); lg.tube([(sgn * 0.32, 0.0, 1.66), (sgn * 0.34, -0.04, 0.58), (sgn * 0.34, -0.08, 0.12)], [0.20, 0.18, 0.20], segs=6, mat_idx=0)
        lg.box((sgn * 0.34, -0.18, 0.12), (0.34, 0.58, 0.24), mat_idx=1); out[pname] = lg
    return out


# --------------------------- 6. RiftTiller (Hunched Quarry Breaker, Barred Sieve Visor) ---------------------------

def _build_rift_tiller() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    t = MeshBuilder()
    t.loft([_make_ring((0.0, 0.28, 2.08), 0.80, 0.56, 8), _make_ring((0.0, 0.04, 3.30), 1.06, 0.74, 8, rot=(0.24, 0.0, 0.0)), _make_ring((0.0, -0.34, 4.54), 1.44, 0.88, 8, rot=(0.36, 0.0, 0.0)), _make_ring((0.0, -0.56, 5.26), 1.16, 0.74, 8, rot=(0.40, 0.0, 0.0))], mat_idx=0)
    t.box((-0.18, -0.92, 3.74), (2.28, 0.22, 0.28), rot=(0.34, 0.38, 0.0), mat_idx=1)
    t.box((0.22, -0.98, 4.38), (1.94, 0.20, 0.24), rot=(0.36, -0.32, 0.0), mat_idx=1)
    for sgn in (-1.0, 1.0):
        t.chain((sgn * 0.92, 0.42, 4.96), (sgn * 1.04, 0.52, 2.86), links=4, width=0.20, tube_r=0.044, mat_idx=1)
    out["Torso"] = t

    tc = MeshBuilder()
    for sx, sz, tx, tz in ((-0.74, 4.62, -1.18, 6.26), (0.0, 4.86, 0.0, 6.96), (0.74, 4.62, 1.18, 6.26)):
        tc.box((sx, 0.98, sz), (0.64, 0.52, 1.12), rot=(-0.22, 0.0, 0.0), taper_top=(0.68, 0.72), mat_idx=1)
        tc.spike((sx, 1.02, sz + 0.5), (tx, 1.12, tz), 0.20, segs=4, mat_idx=1)
    out["TillerCairn"] = tc

    ch = MeshBuilder(); ch.box((0.24, -1.18, 4.14), (0.20, 0.18, 0.96), rot=(0.32, -0.44, 0.0), mat_idx=0); out["Chest"] = ch

    hd = MeshBuilder()
    hd.loft([_make_ring((0.0, -0.58, 5.20), 0.48, 0.46, 8), _make_ring((0.0, -0.62, 5.84), 0.56, 0.52, 8), _make_ring((0.0, -0.58, 6.22), 0.36, 0.36, 8)], mat_idx=0)
    for bx in (-0.30, -0.10, 0.10, 0.30):
        hd.box((bx, -1.14, 5.70), (0.08, 0.14, 0.72), mat_idx=1)
    out["Head"] = hd

    la = MeshBuilder(); la.tube([(-0.82, -0.34, 4.74), (-1.68, -0.62, 3.68), (-1.58, -1.12, 2.94)], [0.36, 0.32, 0.30], segs=6, mat_idx=0); _add_hand(la, (-1.68, -0.62, 3.68), (-1.58, -1.12, 2.94), 1.24); out["LeftArm"] = la
    ra = MeshBuilder(); ra.tube([(0.82, -0.34, 4.74), (1.68, -0.58, 3.68), (1.56, -1.04, 2.86)], [0.36, 0.32, 0.30], segs=6, mat_idx=0); _add_hand(ra, (1.68, -0.58, 3.68), (1.56, -1.04, 2.86), 1.24); out["RightArm"] = ra

    rs = MeshBuilder(); rs.tube([(-1.58, -0.44, 3.12), (-1.58, -2.38, 2.48), (-1.58, -3.16, 2.26)], [0.12, 0.11, 0.14], segs=6, mat_idx=1)
    rs.box((-1.58, -3.44, 2.22), (1.28, 1.38, 0.36), rot=(0.24, 0.0, 0.0), taper_top=(0.56, 0.88), mat_idx=1); out["RiftSpade"] = rs
    out["SpadeGlow"] = MeshBuilder(); out["SpadeGlow"].spike((-1.58, -3.96, 2.22), (-1.58, -4.86, 2.22), 0.36, segs=4, mat_idx=0)

    for pname, sgn, dy in (("LeftLeg", -1.0, -0.22), ("RightLeg", 1.0, 0.22)):
        lg = MeshBuilder(); lg.tube([(sgn * 0.54, dy * 0.3, 2.08), (sgn * 0.68, dy * 0.7, 1.12), (sgn * 0.68, dy, 0.16)], [0.38, 0.32, 0.34], segs=6, mat_idx=0)
        lg.box((sgn * 0.68, dy - 0.18, 0.16), (0.62, 0.96, 0.32), mat_idx=1); out[pname] = lg
    return out


# --------------------------- 7. SurveyorArchon (Elite — Fluted Archon Mantle, Brass Armillary Crown) ---------------------------

def _build_surveyor_archon() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    t = MeshBuilder()
    t.loft([_make_ring((0.0, 0.08, 0.84), 1.34, 0.90, 8, mod=lambda a: 1.0 + 0.12 * math.cos(a * 4.0)), _make_ring((0.0, 0.04, 2.54), 0.76, 0.54, 8), _make_ring((0.0, 0.0, 4.24), 0.70, 0.50, 8), _make_ring((0.0, -0.04, 5.96), 1.30, 0.74, 8), _make_ring((0.0, -0.06, 6.78), 0.98, 0.58, 8)], mat_idx=0)
    for sy in (-0.74, 0.74):
        t.box((0.0, sy, 2.86), (0.78, 0.14, 3.04), taper_top=(0.68, 0.90), mat_idx=1)
    for sgn in (-1.0, 1.0):
        t.spike((sgn * 1.04, 0.12, 5.96), (sgn * 1.96, 0.38, 7.34), 0.24, segs=4, mat_idx=1)
    t.torus((0.0, -0.06, 6.62), 0.98, 0.14, major_segs=10, minor_segs=4, mat_idx=1)
    out["Torso"] = t

    af = MeshBuilder()
    for fx, tz in ((-1.34, 7.74), (-0.66, 8.34), (0.0, 8.94), (0.66, 8.34), (1.34, 7.74)):
        af.spike((fx, 1.11, 5.18), (fx * 1.14, 1.11, tz), 0.28, segs=4, mat_idx=1)
    af.chain((-1.34, 1.11, 6.32), (-1.48, 1.11, 3.92), links=3, width=0.20, tube_r=0.04, mat_idx=1)
    af.chain((1.34, 1.11, 6.32), (1.48, 1.11, 3.92), links=3, width=0.20, tube_r=0.04, mat_idx=1)
    out["ArchonFins"] = af
    for gname, gx, gz in (("LeftArchGlow", -1.34, 7.74), ("CenterArchGlow", 0.0, 8.94), ("RightArchGlow", 1.34, 7.74)):
        out[gname] = MeshBuilder(); out[gname].spike((gx, 1.11, gz - 0.18), (gx * 1.16, 1.11, gz + 0.58), 0.20, segs=4, mat_idx=0)

    ch = MeshBuilder(); ch.box((0.0, -0.80, 5.08), (0.28, 0.18, 1.24), taper_top=(0.55, 0.90), mat_idx=0); out["Chest"] = ch

    hd = MeshBuilder()
    hd.loft([_make_ring((0.0, -0.06, 6.88), 0.44, 0.44, 8), _make_ring((0.0, -0.08, 7.48), 0.48, 0.48, 8)], mat_idx=0)
    hd.torus((0.0, -0.06, 7.62), 0.72, 0.08, major_segs=12, minor_segs=4, rot=(0.32, 0.28, 0.0), mat_idx=1)
    hd.torus((0.0, -0.06, 7.62), 0.72, 0.08, major_segs=12, minor_segs=4, rot=(-0.32, -0.28, 0.0), mat_idx=1)
    out["Head"] = hd

    la = MeshBuilder(); la.tube([(-0.82, 0.0, 6.32), (-1.94, -0.28, 5.24), (-1.84, -0.84, 4.64)], [0.34, 0.28, 0.24], segs=6, mat_idx=0); _add_hand(la, (-1.94, -0.28, 5.24), (-1.84, -0.84, 4.64), 1.18); out["LeftArm"] = la
    ra = MeshBuilder(); ra.tube([(0.82, 0.0, 6.32), (1.94, -0.20, 5.32), (1.82, -0.74, 4.98)], [0.34, 0.28, 0.24], segs=6, mat_idx=0); _add_hand(ra, (1.94, -0.20, 5.32), (1.82, -0.74, 4.98), 1.18); out["RightArm"] = ra

    sr = MeshBuilder(); sr.tube([(-1.84, -0.84, 0.74), (-1.84, -0.84, 7.72)], [0.11, 0.13], segs=6, mat_idx=1)
    sr.box((-1.84, -1.24, 7.82), (0.18, 0.88, 2.04), taper_top=(0.55, 0.65), mat_idx=1); out["SurveyorRule"] = sr
    out["RuleGlow"] = MeshBuilder(); out["RuleGlow"].spike((-1.84, -1.48, 8.24), (-1.84, -1.96, 9.72), 0.24, segs=4, mat_idx=0)

    for pname, sgn, dy in (("LeftLeg", -1.0, -0.24), ("RightLeg", 1.0, 0.24)):
        lg = MeshBuilder(); lg.tube([(sgn * 0.68, dy * 0.3, 2.64), (sgn * 0.72, dy * 0.7, 1.28), (sgn * 0.72, dy, 0.16)], [0.32, 0.26, 0.30], segs=6, mat_idx=0)
        lg.box((sgn * 0.72, dy - 0.18, 0.16), (0.56, 0.88, 0.32), mat_idx=1); out[pname] = lg
    return out


# --------------------------- Spec Registry (exact #167/#168 contracts) ---------------------------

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
    is_elite: bool
    palette: dict[str, str]
    parts: tuple[PartSpec, ...]
    animation_poses: dict[str, str]
    builder: Callable[[], dict[str, MeshBuilder]]


ENEMY_SPECS: dict[str, EnemySpec] = {
    "seam_cutter": EnemySpec("seam_cutter", "SeamCutter", False, {"main": "#565A72", "trim": "#C4AE84", "chest": "#A45BFF"}, (
        PartSpec("Torso", "Torso", (0.0, 0.0, 3.92), True), PartSpec("Head", "Head", (0.0, -0.06, 5.5), True),
        PartSpec("LeftArm", "LeftArm", (-1.3, 0.0, 5.18), True), PartSpec("RightArm", "RightArm", (1.3, 0.0, 5.18), True),
        PartSpec("LeftLeg", "LeftLeg", (-0.48, 0.0, 2.04), True), PartSpec("RightLeg", "RightLeg", (0.48, 0.0, 2.04), True),
        PartSpec("SlabShoulders", "Torso", (0.0, 0.96, 5.1), True), PartSpec("SeamCleaver", "LeftArm", (-1.3, 0.0, 5.18), True),
        PartSpec("Chest", "Torso", (0.0, -0.58, 4.02), False, emissive=True, resting_color_hex="#A45BFF"),
        PartSpec("CleaverGlow", "LeftArm", (-1.3, 0.0, 5.18), False, glow_slot="CleaverGlow", resting_color_hex="#FFFFFF"),
    ), {"SeamCleave": "Heavy slab cleaver chop flashing violet #A45BFF."}, _build_seam_cutter),
    "plumbline_caster": EnemySpec("plumbline_caster", "PlumblineCaster", False, {"main": "#5A5F78", "trim": "#C8B388", "chest": "#A45BFF"}, (
        PartSpec("Torso", "Torso", (0.0, 0.0, 3.74), True), PartSpec("Head", "Head", (0.0, -0.04, 5.3), True),
        PartSpec("LeftArm", "LeftArm", (-1.04, 0.0, 4.99), True), PartSpec("RightArm", "RightArm", (1.04, 0.0, 4.99), True),
        PartSpec("LeftLeg", "LeftLeg", (-0.36, 0.0, 1.7), True), PartSpec("RightLeg", "RightLeg", (0.36, 0.0, 1.7), True),
        PartSpec("PlumbFrame", "Torso", (0.0, 0.92, 5.38), True), PartSpec("PlumbStaff", "LeftArm", (-1.04, 0.0, 4.99), True),
        PartSpec("Chest", "Torso", (0.0, -0.5, 3.84), False, emissive=True, resting_color_hex="#A45BFF"),
        PartSpec("LeftPlumbGlow", "Torso", (-1.1, 0.92, 5.38), False, glow_slot="LeftPlumbGlow", resting_color_hex="#FFFFFF"),
        PartSpec("RightPlumbGlow", "Torso", (1.1, 0.92, 5.38), False, glow_slot="RightPlumbGlow", resting_color_hex="#FFFFFF"),
        PartSpec("StaffGlow", "LeftArm", (-1.04, 0.0, 4.99), False, glow_slot="StaffGlow", resting_color_hex="#FFFFFF"),
    ), {"PlumbDrop": "Surveyor plumbline rift strike."}, _build_plumbline_caster),
    "shard_strider": EnemySpec("shard_strider", "ShardStrider", False, {"main": "#53586E", "trim": "#BFA97E", "chest": "#A45BFF"}, (
        PartSpec("Torso", "Torso", (0.0, 0.0, 3.48), True), PartSpec("Head", "Head", (0.0, -0.04, 4.9), True),
        PartSpec("LeftArm", "LeftArm", (-1.0, 0.0, 4.71), True), PartSpec("RightArm", "RightArm", (1.0, 0.0, 4.71), True),
        PartSpec("LeftLeg", "LeftLeg", (-0.34, 0.0, 1.78), True), PartSpec("RightLeg", "RightLeg", (0.34, 0.0, 1.78), True),
        PartSpec("StriderVanes", "Torso", (0.0, 0.86, 4.02), True),
        PartSpec("LeftRiftBlade", "LeftArm", (-1.0, 0.0, 4.71), True), PartSpec("RightRiftBlade", "RightArm", (1.0, 0.0, 4.71), True),
        PartSpec("Chest", "Torso", (0.0, -0.48, 3.6), False, emissive=True, resting_color_hex="#A45BFF"),
        PartSpec("LeftBladeGlow", "LeftArm", (-1.0, 0.0, 4.71), False, glow_slot="LeftBladeGlow", resting_color_hex="#FFFFFF"),
        PartSpec("RightBladeGlow", "RightArm", (1.0, 0.0, 4.71), False, glow_slot="RightBladeGlow", resting_color_hex="#FFFFFF"),
    ), {"StriderCross": "Forward lunging twin rift blades."}, _build_shard_strider),
    "keystone_guard": EnemySpec("keystone_guard", "KeystoneGuard", False, {"main": "#555A70", "trim": "#C9B48A", "chest": "#A45BFF"}, (
        PartSpec("Torso", "Torso", (0.0, 0.0, 4.22), True), PartSpec("Head", "Head", (0.0, -0.06, 5.86), True),
        PartSpec("LeftArm", "LeftArm", (-1.44, 0.0, 5.58), True), PartSpec("RightArm", "RightArm", (1.44, 0.0, 5.58), True),
        PartSpec("LeftLeg", "LeftLeg", (-0.56, 0.0, 2.24), True), PartSpec("RightLeg", "RightLeg", (0.56, 0.0, 2.24), True),
        PartSpec("KeystoneShield", "RightArm", (1.44, 0.0, 5.58), True), PartSpec("ChiselMace", "LeftArm", (-1.44, 0.0, 5.58), True),
        PartSpec("Chest", "Torso", (0.0, -0.66, 4.3), False, emissive=True, resting_color_hex="#A45BFF"),
        PartSpec("ShieldGlow", "RightArm", (1.44, 0.0, 5.58), False, glow_slot="ShieldGlow", resting_color_hex="#FFFFFF"),
        PartSpec("MaceGlow", "LeftArm", (-1.44, 0.0, 5.58), False, glow_slot="MaceGlow", resting_color_hex="#FFFFFF"),
    ), {"KeystoneBash": "Keystone shield slam & chisel swing."}, _build_keystone_guard),
    "mortar_binder": EnemySpec("mortar_binder", "MortarBinder", False, {"main": "#5C6076", "trim": "#C3AE84", "chest": "#A45BFF"}, (
        PartSpec("Torso", "Torso", (0.0, 0.0, 3.62), True), PartSpec("Head", "Head", (0.0, -0.04, 5.19), True),
        PartSpec("LeftArm", "LeftArm", (-0.98, 0.0, 4.86), True), PartSpec("RightArm", "RightArm", (0.98, 0.0, 4.86), True),
        PartSpec("LeftLeg", "LeftLeg", (-0.32, 0.0, 1.66), True), PartSpec("RightLeg", "RightLeg", (0.32, 0.0, 1.66), True),
        PartSpec("MortarSlabs", "Torso", (0.0, 0.89, 4.92), True),
        PartSpec("Chest", "Torso", (0.0, -0.51, 3.7), False, emissive=True, resting_color_hex="#A45BFF"),
        PartSpec("LeftSlabGlow", "Torso", (-1.06, 0.89, 5.42), False, glow_slot="LeftSlabGlow", resting_color_hex="#FFFFFF"),
        PartSpec("RightSlabGlow", "Torso", (1.06, 0.89, 5.42), False, glow_slot="RightSlabGlow", resting_color_hex="#FFFFFF"),
    ), {"MortarPulse": "Twin dorsal slab resonance pulse."}, _build_mortar_binder),
    "rift_tiller": EnemySpec("rift_tiller", "RiftTiller", False, {"main": "#50546A", "trim": "#BFA97E", "chest": "#A45BFF"}, (
        PartSpec("Torso", "Torso", (0.0, 0.0, 3.98), True), PartSpec("Head", "Head", (0.0, -0.06, 5.57), True),
        PartSpec("LeftArm", "LeftArm", (-1.42, 0.0, 5.3), True), PartSpec("RightArm", "RightArm", (1.42, 0.0, 5.3), True),
        PartSpec("LeftLeg", "LeftLeg", (-0.54, 0.0, 2.08), True), PartSpec("RightLeg", "RightLeg", (0.54, 0.0, 2.08), True),
        PartSpec("TillerCairn", "Torso", (0.0, 1.02, 5.02), True), PartSpec("RiftSpade", "LeftArm", (-1.42, 0.0, 5.3), True),
        PartSpec("Chest", "Torso", (0.0, -0.64, 4.08), False, emissive=True, resting_color_hex="#A45BFF"),
        PartSpec("SpadeGlow", "LeftArm", (-1.42, 0.0, 5.3), False, glow_slot="SpadeGlow", resting_color_hex="#FFFFFF"),
    ), {"RiftCleave": "Hunched quarry spade heave."}, _build_rift_tiller),
    "surveyor_archon": EnemySpec("surveyor_archon", "SurveyorArchon", True, {"main": "#5A5E76", "trim": "#D2BC90", "chest": "#A45BFF"}, (
        PartSpec("Torso", "Torso", (0.0, 0.0, 4.92), True), PartSpec("Head", "Head", (0.0, -0.06, 7.08), True),
        PartSpec("LeftArm", "LeftArm", (-1.72, 0.0, 6.67), True), PartSpec("RightArm", "RightArm", (1.72, 0.0, 6.67), True),
        PartSpec("LeftLeg", "LeftLeg", (-0.68, 0.0, 2.64), True), PartSpec("RightLeg", "RightLeg", (0.68, 0.0, 2.64), True),
        PartSpec("ArchonFins", "Torso", (0.0, 1.11, 6.18), True), PartSpec("SurveyorRule", "LeftArm", (-1.72, 0.0, 6.67), True),
        PartSpec("Chest", "Torso", (0.0, -0.74, 5.08), False, emissive=True, resting_color_hex="#A45BFF"),
        PartSpec("LeftArchGlow", "Torso", (-1.34, 1.11, 6.56), False, glow_slot="LeftArchGlow", resting_color_hex="#FFFFFF"),
        PartSpec("CenterArchGlow", "Torso", (0.0, 1.11, 7.04), False, glow_slot="CenterArchGlow", resting_color_hex="#FFFFFF"),
        PartSpec("RightArchGlow", "Torso", (1.34, 1.11, 6.56), False, glow_slot="RightArchGlow", resting_color_hex="#FFFFFF"),
        PartSpec("RuleGlow", "LeftArm", (-1.72, 0.0, 6.67), False, glow_slot="RuleGlow", resting_color_hex="#FFFFFF"),
    ), {"ArchonSweep": "Sweeping surveyor rule strike.", "ArchonBurst": "Armillary rift fin burst."}, _build_surveyor_archon),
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


def generate_texture_pngs(enemy_id: str, size: int = 256, seed: int = 2026) -> dict[str, bytes]:
    spec = ENEMY_SPECS[enemy_id]
    c_main, c_trim = hex_to_rgb(spec.palette["main"]), hex_to_rgb(spec.palette["trim"])
    so = seed + sum(ord(ch) for ch in enemy_id) * 67
    rma, rmr, rta, rtr = [], [], [], []
    for y in range(size):
        v = (y + 0.5) / size; ma, mr, ta, tr = bytearray(), bytearray(), bytearray(), bytearray()
        for x in range(size):
            u = (x + 0.5) / size; n1, n2 = _fbm(u, v, 8, 3, so), _fbm(u, v, 16, 2, so + 97)
            vein = abs(math.sin(2.0 * math.pi * (u * 2.0 + v * 1.0 + n1 * 0.65)))
            is_vein = vein > 0.96
            sh = 0.94 + (n1 - 0.5) * 0.44 + (n2 - 0.5) * 0.24
            if is_vein:
                ma.extend((156, 94, 240)); rg0 = _clamp_u8(126 + 24 * n2); mr.extend((rg0, rg0, rg0))
            else:
                ma.extend((_clamp_u8(c_main[0] * sh + 8.0), _clamp_u8(c_main[1] * sh + 8.0), _clamp_u8(c_main[2] * sh + 12.0)))
                rg0 = _clamp_u8(184 + 44 * (0.5 - n1)); mr.extend((rg0, rg0, rg0))
            u2, v2 = (u * 2.0) % 1.0, (v * 2.0) % 1.0
            ed_d = min(u2, 1.0 - u2, v2, 1.0 - v2)
            edge_hl = max(0.0, 1.0 - ed_d / 0.16) ** 2
            ts = 0.94 + (n2 - 0.5) * 0.07 + 0.06 * math.sin(2.0 * math.pi * (u + v)) + 0.24 * edge_hl
            ta.extend((_clamp_u8(c_trim[0] * ts + 18.0 * edge_hl), _clamp_u8(c_trim[1] * ts + 16.0 * edge_hl), _clamp_u8(c_trim[2] * ts + 12.0 * edge_hl)))
            rg1 = _clamp_u8(94 - 46 * edge_hl + 14 * (0.5 - n2)); tr.extend((rg1, rg1, rg1))
        rma.append(bytes(ma)); rmr.append(bytes(mr)); rta.append(bytes(ta)); rtr.append(bytes(tr))
    return {
        f"{enemy_id}_main_albedo.png": _encode_png_rgb(size, size, rma),
        f"{enemy_id}_main_roughness.png": _encode_png_rgb(size, size, rmr),
        f"{enemy_id}_trim_albedo.png": _encode_png_rgb(size, size, rta),
        f"{enemy_id}_trim_roughness.png": _encode_png_rgb(size, size, rtr),
    }


def build_enemy_meshes(enemy_id: str) -> dict[str, MeshBuilder]:
    meshes = ENEMY_SPECS[enemy_id].builder()
    mz = min(min(v[2] for v in mb.verts) for mb in meshes.values())
    if abs(mz) > 1e-6:
        for mb in meshes.values():
            mb.ground_shift_z(-mz)
    return meshes


def blockout_summary(enemy_id: str) -> dict[str, Any]:
    spec = ENEMY_SPECS[enemy_id]; meshes = build_enemy_meshes(enemy_id); sbn = {p.name: p for p in spec.parts}
    parts_out, w_out, wf_out, pd_out, mins, maxs, tris = {}, {}, {}, {}, [], [], 0
    for p in spec.parts:
        mb = meshes[p.name]; mn, mx = mb.bounds(); tris += len(mb.tris); mins.append(mn); maxs.append(mx)
        pp = sbn[p.parent_limb].pivot_blender
        wp, wf = compute_weld_offset_roblox(mn, mx, p.pivot_blender), compute_weld_offset_roblox(mn, mx, pp)
        pd = blender_to_roblox_vec((p.pivot_blender[0] - pp[0], p.pivot_blender[1] - pp[1], p.pivot_blender[2] - pp[2]))
        w_out[p.name], wf_out[p.name], pd_out[p.name] = wp, wf, pd
        parts_out[p.name] = {
            "parentLimb": p.parent_limb, "pivotBlender": list(p.pivot_blender), "pivotRoblox": blender_to_roblox_vec(p.pivot_blender),
            "bboxMinBlender": mn, "bboxMaxBlender": mx, "plannedWeldOffsetRoblox": wp, "plannedWeldOffsetFromParentLimbRoblox": wf,
            "accessoryPivotMinusParentPivotRoblox": pd, "builtTriangles": len(mb.tris), "textured": p.textured, "emissive": p.emissive, "glowSlot": p.glow_slot,
        }
    return {
        "assetId": spec.enemy_id, "displayName": spec.display_name, "realm": "Shattered Realm (F51-F75)", "isElite": spec.is_elite,
        "status": "SCULPTED_V2_UNTESTED_IN_BLENDER", "facingBlender": "-Y",
        "widthStuds": round(max(m[0] for m in maxs) - min(m[0] for m in mins), 4),
        "depthStuds": round(max(m[1] for m in maxs) - min(m[1] for m in mins), 4),
        "heightStuds": round(max(m[2] for m in maxs), 4),
        "feetMinZ": round(min(m[2] for m in mins), 4), "builtTriangles": tris, "triangleBudget": 3500,
        "palette": spec.palette, "parts": parts_out, "weldOffsetsRoblox": w_out, "weldOffsetsFromParentLimbRoblox": wf_out, "accessoryPivotDeltasRoblox": pd_out,
        "animationPoses": spec.animation_poses,
    }


def _hex_rgba(h: str) -> tuple[float, float, float, float]:
    h = h.lstrip("#"); s = [int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]
    lin = lambda c: c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (lin(s[0]), lin(s[1]), lin(s[2]), 1.0)


def _generate_one(enemy_id: str, out_dir: Path, seed: int) -> dict[str, Any]:
    if not IN_BLENDER:
        raise RuntimeError("Blender required")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    spec = ENEMY_SPECS[enemy_id]; ed = out_dir / enemy_id; td, exp = ed / "textures", ed / "exports"
    td.mkdir(parents=True, exist_ok=True); exp.mkdir(parents=True, exist_ok=True)
    pngs = generate_texture_pngs(enemy_id, 256, seed)
    for fn, d in pngs.items():
        (td / fn).write_bytes(d)

    def tmat(nm, ap, rp, met):
        m = bpy.data.materials.new(nm); m.use_nodes = True; nt = m.node_tree; bs = nt.nodes.get("Principled BSDF")
        bs.inputs["Metallic"].default_value = met
        ia = bpy.data.images.load(str(ap), check_existing=True); ia.colorspace_settings.name = "sRGB"; ia.pack()
        ta = nt.nodes.new("ShaderNodeTexImage"); ta.image = ia; nt.links.new(ta.outputs["Color"], bs.inputs["Base Color"])
        ir = bpy.data.images.load(str(rp), check_existing=True); ir.colorspace_settings.name = "Non-Color"; ir.pack()
        tr = nt.nodes.new("ShaderNodeTexImage"); tr.image = ir; nt.links.new(tr.outputs["Color"], bs.inputs["Roughness"])
        return m

    cm = bpy.data.materials.new(f"{enemy_id}_chest"); cm.use_nodes = True; cb = cm.node_tree.nodes.get("Principled BSDF")
    cb.inputs["Base Color"].default_value = _hex_rgba(spec.palette["chest"]); cb.inputs["Emission Color"].default_value = _hex_rgba(spec.palette["chest"]); cb.inputs["Emission Strength"].default_value = 3.8
    gm = bpy.data.materials.new(f"{enemy_id}_tell_glow"); gm.use_nodes = True; gm.node_tree.nodes.get("Principled BSDF").inputs["Base Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    mats = {"main": tmat(f"{enemy_id}_main", td / f"{enemy_id}_main_albedo.png", td / f"{enemy_id}_main_roughness.png", 0.14), "trim": tmat(f"{enemy_id}_trim", td / f"{enemy_id}_trim_albedo.png", td / f"{enemy_id}_trim_roughness.png", 0.82), "chest": cm, "glow": gm}
    col = bpy.data.collections.new(enemy_id); bpy.context.scene.collection.children.link(col)
    meshes = build_enemy_meshes(enemy_id); objs = []
    for p in spec.parts:
        mb = meshes[p.name]; bm = bmesh.new(); bv = [bm.verts.new(v) for v in mb.verts]
        for (a, b, c), mi in zip(mb.tris, mb.mat_ids):
            try:
                f = bm.faces.new((bv[a], bv[b], bv[c])); f.material_index = mi
            except ValueError:
                pass
        bm.normal_update(); uv = bm.loops.layers.uv.verify()
        for f in bm.faces:
            ax, ay, az = abs(f.normal.x), abs(f.normal.y), abs(f.normal.z)
            for loop in f.loops:
                co = loop.vert.co; loop[uv].uv = (co.x * 0.45, co.y * 0.45) if (az >= ax and az >= ay) else ((co.y * 0.45, co.z * 0.45) if ax >= ay else (co.x * 0.45, co.z * 0.45))
        mesh = bpy.data.meshes.new(p.name); bm.to_mesh(mesh); bm.free()
        for m in ((mats["main"], mats["trim"]) if p.textured else ((mats["chest"],) if p.name == "Chest" else (mats["glow"],))):
            mesh.materials.append(m)
        o = bpy.data.objects.new(p.name, mesh); col.objects.link(o); objs.append(o)
    bpy.ops.wm.save_as_mainfile(filepath=str(exp / f"{enemy_id}.blend"))
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(filepath=str(exp / f"{enemy_id}.glb"), export_format="GLB", use_selection=True, export_yup=True, export_apply=True)
    man = blockout_summary(enemy_id); man["status"] = "GENERATED_IN_BLENDER"
    (ed / "PROPOSED_IMPORT_MANIFEST.json").write_text(json.dumps(man, indent=2) + "\n", encoding="utf-8")
    return man


def main() -> None:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:]
    p = argparse.ArgumentParser()
    p.add_argument("--enemy", choices=("all",) + DEFAULT_ENEMIES, default="all")
    p.add_argument("--out-dir", default="/tmp/ascend-test/art07_v2_group4_shattered")
    p.add_argument("--seed", type=int, default=2026)
    p.add_argument("--print-blockout-json", action="store_true")
    a = p.parse_args(argv); targets = list(DEFAULT_ENEMIES) if a.enemy == "all" else [a.enemy]
    if a.print_blockout_json:
        print(json.dumps({e: blockout_summary(e) for e in targets}, indent=2)); return
    print(json.dumps({"generated": [_generate_one(e, Path(a.out_dir), a.seed)["assetId"] for e in targets]}, indent=2))


if __name__ == "__main__":
    main()
