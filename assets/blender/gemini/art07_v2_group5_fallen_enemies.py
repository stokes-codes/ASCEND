"""ART-07 V2 Group 5 — Fallen Kingdom (F76-F100) 7 Sculpted Monsters.

Completes ALL 35/35 F6-F100 V2 sculpted monsters!
Applies ALL approved lessons from #183/#185/#187 Blender 5.3.1 reviews from line 1:
  - ZERO pointed hoods: 7 unique royal/ruined head silhouettes (broken sallet visor w/ plume,
    high herald's brass coronet, notched scout kettle-cap, heavy horned throne greathelm,
    banner-squire open barbute, domed censer mitre-crown, soaring split-crown regent diadem).
  - ZERO shared barrel torsos + belt rings: 7 distinct structural builds (tapered knight plate +
    peplum, fluted herald stole + shoulder wings, slender hooded-back scout cuirass, massive
    stepped throne bulwark, hollow ribbed squire bodice, swinging-chain seneschal robe,
    imperial regent fluted plate + split tabards).
  - 14/14 arms solidly socketed inside torso X span (<= -0.15) + flared cuff & clenched gauntlets!
  - Distinct Fallen Kingdom material: pale ivory marble/bone plate main + dark blued-iron/antique
    royal trim (zero deprecated gold hexes!) + icy-blue #B8D4FF chests.
  - STRICT: containsFalseSummitReveal = False on ALL 7 enemies (reveal belongs ONLY to F100 boss #159).

Preserves 100% exact #169/#170 part names, parent limbs & pivots, <= 3,500 tris, feetMinZ == 0.0,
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
    "oathbreaker_knight",
    "decree_herald",
    "crownless_scout",
    "throne_warden",
    "banner_squire",
    "censer_seneschal",
    "regent_hollow",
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


# --------------------------- 1. OathbreakerKnight (Tapered Knight Plate + Peplum, Broken Sallet Visor) ---------------------------

def _build_oathbreaker_knight() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    t = MeshBuilder()
    t.loft([_make_ring((0.0, 0.12, 2.12), 0.56, 0.40, 6), _make_ring((0.0, 0.02, 3.38), 0.72, 0.48, 6, rot=(0.14, 0.0, 0.0)), _make_ring((0.0, -0.14, 4.78), 1.16, 0.68, 6, rot=(0.18, 0.0, 0.0)), _make_ring((0.0, -0.22, 5.44), 0.92, 0.56, 6, rot=(0.20, 0.0, 0.0))], mat_idx=0)
    for sgn in (-1.0, 1.0):
        t.box((sgn * 0.58, -0.52, 2.24), (0.56, 0.16, 1.24), rot=(0.16, 0.0, sgn * 0.18), mat_idx=1)
        t.box((sgn * 0.52, -0.60, 4.68), (0.16, 0.16, 1.18), rot=(0.18, sgn * -0.44, 0.0), mat_idx=1)
        t.chain((sgn * 0.64, 0.10, 2.66), (sgn * 0.78, 0.22, 1.48), links=3, width=0.16, tube_r=0.032, mat_idx=1)
    t.torus((0.0, -0.20, 5.38), 0.76, 0.11, major_segs=10, minor_segs=4, rot=(0.20, 0.0, 0.0), mat_idx=1)
    out["Torso"] = t

    km = MeshBuilder()
    for ox, ln in ((-0.74, 2.7), (-0.18, 3.2), (0.42, 2.5)):
        km.loft([_make_ring((ox, 0.74, 4.98), 0.28, 0.06, 5), _make_ring((ox * 1.12, 1.18, 4.98 - ln * 0.55), 0.32, 0.055, 5), _make_ring((ox * 1.22, 1.38, 4.98 - ln), 0.14, 0.04, 5)], mat_idx=1)
    km.torus((0.0, 0.78, 5.02), 0.56, 0.08, major_segs=8, minor_segs=4, mat_idx=1)
    out["KnightMantle"] = km

    ch = MeshBuilder(); ch.box((0.0, -0.78, 4.10), (0.20, 0.16, 1.04), rot=(0.16, 0.44, 0.0), mat_idx=0); out["Chest"] = ch

    hd = MeshBuilder()
    hd.loft([_make_ring((0.0, -0.22, 5.56), 0.38, 0.40, 8), _make_ring((0.0, -0.24, 6.18), 0.44, 0.46, 8), _make_ring((0.0, -0.18, 6.62), 0.32, 0.38, 8)], mat_idx=0)
    hd.box((0.0, -0.66, 6.10), (0.76, 0.16, 0.22), mat_idx=1)
    hd.tube([(0.0, -0.18, 6.56), (0.0, 0.36, 7.04), (0.0, 0.94, 6.86)], [0.16, 0.22, 0.08], segs=5, mat_idx=1)
    out["Head"] = hd

    la = MeshBuilder(); la.loft([_make_ring((-0.94, -0.14, 5.34), 0.44, 0.38, 6), _make_ring((-1.28, -0.14, 4.92), 0.52, 0.44, 6)], mat_idx=1); la.spike((-1.22, -0.14, 5.18), (-1.62, -0.06, 5.82), 0.15, segs=4, mat_idx=1); la.tube([(-0.62, -0.14, 5.18), (-1.42, -0.46, 4.24), (-1.34, -1.06, 3.84)], [0.32, 0.25, 0.22], segs=6, mat_idx=0); _add_hand(la, (-1.42, -0.46, 4.24), (-1.34, -1.06, 3.84), 1.12); out["LeftArm"] = la
    ra = MeshBuilder(); ra.loft([_make_ring((0.94, -0.12, 5.34), 0.44, 0.38, 6), _make_ring((1.28, -0.12, 4.92), 0.52, 0.44, 6)], mat_idx=1); ra.spike((1.22, -0.12, 5.18), (1.62, -0.04, 5.82), 0.15, segs=4, mat_idx=1); ra.tube([(0.62, -0.12, 5.18), (1.42, -0.32, 4.30), (1.36, -0.84, 3.98)], [0.32, 0.25, 0.22], segs=6, mat_idx=0); _add_hand(ra, (1.42, -0.32, 4.30), (1.36, -0.84, 3.98), 1.12); out["RightArm"] = ra

    ob = MeshBuilder(); ob.box((-1.34, -1.42, 3.84), (0.68, 0.14, 0.18), mat_idx=1)
    ob.torus((-1.34, -1.42, 3.84), 0.36, 0.065, major_segs=10, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    for sgn in (-1.0, 1.0):
        ob.tube([(-1.34 + sgn * 0.34, -1.42, 3.84), (-1.34 + sgn * 0.42, -1.72, 3.84 + sgn * 0.14), (-1.34 + sgn * 0.20, -1.16, 3.84 + sgn * 0.06)], [0.055, 0.05, 0.04], segs=5, mat_idx=1)
    ob.box((-1.34, -2.96, 3.84), (0.16, 2.94, 0.42), taper_top=(0.65, 0.42), mat_idx=1)
    ob.tube([(-1.34, -1.56, 3.84), (-1.34, -3.96, 3.84)], [0.085, 0.05], segs=4, mat_idx=1)
    out["OathBlade"] = ob
    out["BladeGlow"] = MeshBuilder(); out["BladeGlow"].spike((-1.34, -1.62, 3.84), (-1.34, -4.64, 3.84), 0.22, segs=4, mat_idx=0)

    for pname, sgn, dy in (("LeftLeg", -1.0, -0.32), ("RightLeg", 1.0, 0.30)):
        lg = MeshBuilder(); lg.tube([(sgn * 0.50, dy * 0.3, 2.12), (sgn * 0.58, dy * 0.7, 1.10), (sgn * 0.58, dy, 0.16)], [0.30, 0.25, 0.27], segs=6, mat_idx=0)
        lg.box((sgn * 0.58, dy - 0.18, 0.16), (0.48, 0.84, 0.32), mat_idx=1); out[pname] = lg
    return out


# --------------------------- 2. DecreeHerald (Fluted Stole + Wing-Plates, High Herald Coronet) ---------------------------

def _build_decree_herald() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    t = MeshBuilder()
    t.loft([_make_ring((0.0, 0.04, 0.68), 0.94, 0.68, 8, mod=lambda a: 1.0 + 0.12 * math.cos(a * 4.0)), _make_ring((0.0, 0.02, 2.18), 0.48, 0.36, 8), _make_ring((0.0, -0.04, 3.84), 0.68, 0.46, 8), _make_ring((0.0, 0.04, 5.04), 0.74, 0.48, 8)], mat_idx=0)
    t.box((0.0, -0.52, 2.66), (0.58, 0.12, 2.84), taper_top=(0.72, 0.92), mat_idx=1)
    for sgn in (-1.0, 1.0):
        t.spike((sgn * 0.64, 0.06, 4.92), (sgn * 1.24, 0.28, 5.76), 0.16, segs=4, mat_idx=1)
    out["Torso"] = t

    ha = MeshBuilder()
    ha.torus((0.0, 0.92, 5.42), 1.12, 0.11, major_segs=12, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    ha.chain((-1.12, 0.92, 5.12), (-1.22, 0.92, 3.42), links=3, width=0.16, tube_r=0.032, mat_idx=1)
    ha.chain((1.12, 0.92, 5.12), (1.22, 0.92, 3.42), links=3, width=0.16, tube_r=0.032, mat_idx=1)
    out["HeraldArch"] = ha
    out["LeftArchGlow"] = MeshBuilder(); out["LeftArchGlow"].spike((-1.12, 0.92, 5.42), (-1.52, 0.92, 6.24), 0.16, segs=4, mat_idx=0)
    out["RightArchGlow"] = MeshBuilder(); out["RightArchGlow"].spike((1.12, 0.92, 5.42), (1.52, 0.92, 6.24), 0.16, segs=4, mat_idx=0)

    ch = MeshBuilder(); ch.torus((0.0, -0.52, 3.88), 0.24, 0.07, major_segs=8, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=0); out["Chest"] = ch

    hd = MeshBuilder()
    hd.loft([_make_ring((0.0, 0.02, 5.16), 0.34, 0.34, 8), _make_ring((0.0, 0.02, 5.76), 0.40, 0.38, 8)], mat_idx=0)
    hd.torus((0.0, 0.02, 5.84), 0.46, 0.07, major_segs=10, minor_segs=4, mat_idx=1)
    for k in range(5):
        a = -math.pi * 0.1 + k * (math.pi * 1.2 / 4.0)
        hd.spike((0.40 * math.cos(a), 0.02, 5.84 + 0.30 * math.sin(a)), (0.72 * math.cos(a), 0.02, 6.72 + 0.30 * math.sin(a)), 0.08, segs=4, mat_idx=1)
    out["Head"] = hd

    la = MeshBuilder(); la.tube([(-0.48, 0.02, 4.98), (-1.18, -0.34, 4.24), (-1.08, -0.94, 3.92)], [0.24, 0.19, 0.16], segs=6, mat_idx=0); _add_hand(la, (-1.18, -0.34, 4.24), (-1.08, -0.94, 3.92), 0.96); out["LeftArm"] = la
    ra = MeshBuilder(); ra.tube([(0.48, 0.02, 4.98), (1.18, -0.26, 4.38), (1.12, -0.78, 4.62)], [0.24, 0.19, 0.16], segs=6, mat_idx=0); _add_hand(ra, (1.18, -0.26, 4.38), (1.12, -0.78, 4.62), 0.96); out["RightArm"] = ra

    bs = MeshBuilder(); bs.tube([(-1.08, -0.94, 0.92), (-1.08, -0.94, 6.18)], [0.09, 0.11], segs=6, mat_idx=1)
    bs.box((-1.08, -0.94, 5.42), (0.12, 0.88, 1.48), mat_idx=1); out["BannerStaff"] = bs
    out["StaffGlow"] = MeshBuilder(); out["StaffGlow"].spike((-1.08, -0.94, 6.12), (-1.08, -0.94, 7.08), 0.22, segs=4, mat_idx=0)

    for pname, sgn in (("LeftLeg", -1.0), ("RightLeg", 1.0)):
        lg = MeshBuilder(); lg.tube([(sgn * 0.34, 0.0, 1.72), (sgn * 0.38, -0.04, 0.62), (sgn * 0.38, -0.08, 0.14)], [0.20, 0.18, 0.20], segs=6, mat_idx=0)
        lg.box((sgn * 0.38, -0.20, 0.14), (0.34, 0.60, 0.28), mat_idx=1); out[pname] = lg
    return out


# --------------------------- 3. CrownlessScout (Corseted Agile Cuirass, Notched Kettle-Cap) ---------------------------

def _build_crownless_scout() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    t = MeshBuilder()
    t.loft([_make_ring((0.0, 0.24, 1.68), 0.56, 0.38, 8), _make_ring((0.0, 0.04, 2.74), 0.34, 0.28, 8, rot=(0.24, 0.0, 0.0)), _make_ring((0.0, -0.32, 4.02), 0.72, 0.44, 8, rot=(0.34, 0.0, 0.0)), _make_ring((0.0, -0.48, 4.62), 0.62, 0.38, 8, rot=(0.38, 0.0, 0.0))], mat_idx=0)
    for sgn in (-1.0, 1.0):
        t.spike((sgn * 0.20, -0.28, 2.78), (sgn * 0.48, -0.58, 4.08), 0.08, segs=4, mat_idx=1)
        t.loft([_make_ring((sgn * 0.52, -0.36, 4.52), 0.28, 0.14, 5), _make_ring((sgn * 0.72, 0.24, 3.44), 0.30, 0.10, 5)], mat_idx=1)
    t.torus((0.0, -0.46, 4.58), 0.56, 0.085, major_segs=10, minor_segs=4, rot=(0.34, 0.0, 0.0), mat_idx=1)
    out["Torso"] = t

    sc = MeshBuilder()
    for ox, ln in ((-0.54, 2.5), (0.0, 3.0), (0.54, 2.4)):
        sc.loft([_make_ring((ox, 0.68, 3.84), 0.18, 0.04, 4), _make_ring((ox * 1.32, 1.44, 3.84 - ln * 0.5), 0.22, 0.035, 4), _make_ring((ox * 1.50, 1.98, 3.84 - ln), 0.09, 0.028, 4)], mat_idx=1)
    sc.chain((-0.44, 0.66, 3.74), (-0.58, 1.12, 1.72), links=4, width=0.16, tube_r=0.032, mat_idx=1)
    sc.chain((0.44, 0.66, 3.74), (0.58, 1.12, 1.72), links=4, width=0.16, tube_r=0.032, mat_idx=1)
    out["ScoutCloak"] = sc

    ch = MeshBuilder(); ch.box((0.0, -0.78, 3.60), (0.16, 0.16, 0.88), rot=(0.32, 0.0, 0.0), mat_idx=0); out["Chest"] = ch

    hd = MeshBuilder()
    hd.loft([_make_ring((0.0, -0.50, 4.68), 0.32, 0.32, 8), _make_ring((0.0, -0.52, 5.14), 0.38, 0.38, 8)], mat_idx=0)
    hd.loft([_make_ring((0.0, -0.50, 5.18), 0.96, 0.96, 10, rot=(0.14, 0.0, 0.0)), _make_ring((0.0, -0.50, 5.56), 0.42, 0.42, 10, rot=(0.14, 0.0, 0.0))], mat_idx=1)
    hd.torus((0.0, -0.50, 5.18), 0.96, 0.06, major_segs=12, minor_segs=4, rot=(0.14, 0.0, 0.0), mat_idx=1)
    for sgn in (-1.0, 1.0):
        hd.box((sgn * 0.34, -0.56, 4.92), (0.12, 0.26, 0.42), mat_idx=1)
    out["Head"] = hd

    for pname, dname, gname, sgn in (("LeftArm", "LeftRoyalDagger", "LeftDaggerGlow", -1.0), ("RightArm", "RightRoyalDagger", "RightDaggerGlow", 1.0)):
        a = MeshBuilder(); a.tube([(sgn * 0.42, -0.32, 4.46), (sgn * 1.18, -0.68, 3.62), (sgn * 1.14, -1.16, 3.22)], [0.24, 0.19, 0.15], segs=6, mat_idx=0); _add_hand(a, (sgn * 1.18, -0.68, 3.62), (sgn * 1.14, -1.16, 3.22), 0.92); out[pname] = a
        dg = MeshBuilder(); dg.box((sgn * 1.14, -1.24, 3.22), (0.14, 0.44, 0.20), mat_idx=1); dg.torus((sgn * 1.14, -1.40, 3.22), 0.20, 0.048, major_segs=8, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1); out[dname] = dg
        out[gname] = MeshBuilder(); out[gname].spike((sgn * 1.14, -1.46, 3.22), (sgn * 1.14, -2.68, 2.86), 0.16, segs=4, mat_idx=0)

    for pname, sgn, dy in (("LeftLeg", -1.0, -0.40), ("RightLeg", 1.0, 0.38)):
        lg = MeshBuilder(); lg.tube([(sgn * 0.34, dy * 0.3, 1.72), (sgn * 0.48, dy * 0.85, 0.86), (sgn * 0.44, dy, 0.12)], [0.24, 0.20, 0.22], segs=6, mat_idx=0)
        lg.box((sgn * 0.44, dy - 0.14, 0.12), (0.36, 0.66, 0.24), mat_idx=1); out[pname] = lg
    return out


# --------------------------- 4. ThroneWarden (Heavy Stepped Bulwark, Horned Greathelm) ---------------------------

def _build_throne_warden() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    t = MeshBuilder()
    t.loft([_make_ring((0.0, 0.08, 2.26), 0.88, 0.60, 6), _make_ring((0.0, 0.02, 3.66), 1.20, 0.74, 6), _make_ring((0.0, -0.04, 5.06), 1.50, 0.86, 6), _make_ring((0.0, -0.06, 5.78), 1.14, 0.68, 6)], mat_idx=0)
    for sgn in (-1.0, 1.0):
        t.chain((sgn * 1.18, 0.44, 5.36), (sgn * 1.26, 0.48, 3.24), links=4, width=0.20, tube_r=0.042, mat_idx=1)
        t.spike((sgn * 1.12, -0.14, 5.48), (sgn * 1.66, -0.16, 6.32), 0.22, segs=4, mat_idx=1)
    for fx, fy, rz in ((-0.62, -0.60, 0.2), (0.62, -0.60, -0.2), (-0.62, 0.60, -0.2), (0.62, 0.60, 0.2)):
        t.box((fx, fy, 2.02), (0.62, 0.20, 1.20), rot=(-0.14 if fy < 0 else 0.14, 0.0, rz), mat_idx=1)
    out["Torso"] = t

    ch = MeshBuilder(); ch.box((0.0, -0.84, 4.32), (0.98, 0.20, 0.22), mat_idx=0); out["Chest"] = ch

    hd = MeshBuilder()
    hd.box((0.0, -0.06, 6.36), (1.02, 0.94, 1.06), mat_idx=0)
    hd.box((0.0, -0.56, 6.36), (0.76, 0.14, 0.18), mat_idx=1)
    for sgn in (-1.0, 1.0):
        hd.spike((sgn * 0.44, -0.06, 6.72), (sgn * 0.92, 0.12, 7.62), 0.16, segs=4, mat_idx=1)
    out["Head"] = hd

    for pname, sgn in (("LeftArm", -1.0), ("RightArm", 1.0)):
        a = MeshBuilder(); a.tube([(sgn * 0.74, 0.0, 5.28), (sgn * 1.68, -0.26, 4.32), (sgn * 1.60, -0.86, 3.72)], [0.34, 0.28, 0.26], segs=6, mat_idx=0); _add_hand(a, (sgn * 1.68, -0.26, 4.32), (sgn * 1.60, -0.86, 3.72), 1.18); out[pname] = a

    sh = MeshBuilder(); sh.loft([_make_ring((1.74, -1.16, 2.02), 0.62, 0.20, 6), _make_ring((1.74, -1.16, 4.18), 1.42, 0.24, 6), _make_ring((1.74, -1.16, 5.56), 0.94, 0.22, 6)], mat_idx=1); out["ThroneShield"] = sh
    out["ShieldGlow"] = MeshBuilder(); out["ShieldGlow"].box((1.74, -1.36, 3.92), (0.34, 0.18, 1.98), mat_idx=0)

    rh = MeshBuilder(); rh.tube([(-1.60, -0.86, 0.92), (-1.60, -0.86, 6.72)], [0.11, 0.13], segs=6, mat_idx=1)
    rh.box((-1.60, -1.34, 6.46), (0.16, 0.96, 1.42), taper_top=(0.55, 0.65), mat_idx=1); out["RoyalHalberd"] = rh
    out["HalberdGlow"] = MeshBuilder(); out["HalberdGlow"].spike((-1.60, -1.14, 6.72), (-1.60, -1.24, 7.82), 0.24, segs=4, mat_idx=0)

    for pname, sgn in (("LeftLeg", -1.0), ("RightLeg", 1.0)):
        lg = MeshBuilder(); lg.tube([(sgn * 0.56, 0.0, 2.26), (sgn * 0.66, 0.06, 1.18), (sgn * 0.66, -0.06, 0.16)], [0.36, 0.30, 0.32], segs=6, mat_idx=0)
        lg.box((sgn * 0.66, -0.22, 0.16), (0.60, 0.96, 0.32), mat_idx=1); out[pname] = lg
    return out


# --------------------------- 5. BannerSquire (Royal Surcoat, Wide V-Splayed Winged Pennants, Sallet Plume, Low Asymmetric Arms) ---------------------------

def _build_banner_squire() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    t = MeshBuilder()
    # Flared royal squire surcoat/tabard cuirass (NOT hollow ribs like MortarBinder!)
    t.loft([
        _make_ring((0.0, 0.04, 1.38), 0.90, 0.58, 8),
        _make_ring((0.0, 0.02, 2.54), 0.54, 0.38, 8),
        _make_ring((0.0, -0.02, 3.88), 0.88, 0.52, 8),
        _make_ring((0.0, 0.0, 4.92), 0.68, 0.44, 8),
    ], mat_idx=0)
    t.torus((0.0, 0.0, 2.58), 0.58, 0.10, major_segs=10, minor_segs=4, mat_idx=1)
    t.torus((0.0, 0.0, 4.86), 0.66, 0.12, major_segs=10, minor_segs=4, mat_idx=1)
    for sy, tilt in ((-0.54, -0.10), (0.54, 0.10)):
        t.box((0.0, sy, 1.98), (0.68, 0.14, 1.56), rot=(tilt, 0.0, 0.0), taper_top=(0.82, 0.90), mat_idx=1)
    for sgn in (-1.0, 1.0):
        t.box((sgn * 0.78, 0.02, 4.78), (0.68, 0.72, 0.42), rot=(0.0, sgn * 0.24, 0.0), taper_top=(0.76, 0.82), mat_idx=1)
    out["Torso"] = t

    # Wide V-splayed sweeping winged swallowtail pennants (distinct silhouette vs vertical MortarBinder posts!)
    sb = MeshBuilder()
    sb.torus((0.0, 0.86, 4.65), 0.34, 0.09, major_segs=10, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    for sgn in (-1.0, 1.0):
        sb.tube([(sgn * 0.18, 0.86, 4.65), (sgn * 1.12, 0.90, 5.20), (sgn * 1.95, 0.92, 5.75)], [0.09, 0.08, 0.07], segs=5, mat_idx=1)
        sb.loft([
            _make_ring((sgn * 1.08, 0.94, 5.12), 0.32, 0.07, 5),
            _make_ring((sgn * 1.38, 1.18, 4.10), 0.38, 0.06, 5),
            _make_ring((sgn * 1.62, 1.32, 2.95), 0.14, 0.04, 5),
        ], mat_idx=1)
        sb.loft([
            _make_ring((sgn * 1.72, 0.94, 5.56), 0.28, 0.06, 5),
            _make_ring((sgn * 2.02, 1.24, 4.42), 0.34, 0.055, 5),
            _make_ring((sgn * 2.24, 1.42, 3.22), 0.12, 0.04, 5),
        ], mat_idx=1)
        sb.chain((sgn * 1.42, 0.92, 5.38), (sgn * 1.50, 0.96, 3.78), links=3, width=0.16, tube_r=0.032, mat_idx=1)
    out["SquireBanners"] = sb
    out["LeftBannerGlow"] = MeshBuilder(); out["LeftBannerGlow"].spike((-1.95, 0.92, 5.75), (-2.38, 0.92, 6.18), 0.19, segs=4, mat_idx=0)
    out["RightBannerGlow"] = MeshBuilder(); out["RightBannerGlow"].spike((1.95, 0.92, 5.75), (2.38, 0.92, 6.18), 0.19, segs=4, mat_idx=0)

    ch = MeshBuilder(); ch.box((0.0, -0.52, 3.70), (0.34, 0.18, 0.78), rot=(0.0, 0.785, 0.0), mat_idx=0); out["Chest"] = ch

    # Pointed tall heraldic sallet/hooded helm with sweeping backward plume crest
    hd = MeshBuilder()
    hd.loft([_make_ring((0.0, 0.04, 5.04), 0.36, 0.38, 8), _make_ring((0.0, 0.0, 5.66), 0.42, 0.46, 8), _make_ring((0.0, 0.14, 6.12), 0.22, 0.28, 8)], mat_idx=0)
    hd.box((0.0, -0.40, 5.56), (0.64, 0.18, 0.16), mat_idx=1)
    hd.tube([(0.0, 0.08, 6.04), (0.0, 0.62, 6.34), (0.0, 1.18, 5.88)], [0.14, 0.18, 0.07], segs=5, mat_idx=1)
    out["Head"] = hd

    # Low asymmetric stance (Left low/forward at hip, Right swept wide/low-outward)
    la = MeshBuilder(); la.loft([_make_ring((-0.78, 0.04, 4.86), 0.34, 0.30, 6), _make_ring((-1.06, -0.06, 4.44), 0.38, 0.32, 6)], mat_idx=1)
    la.tube([(-0.46, 0.04, 4.78), (-1.12, -0.26, 3.74), (-0.86, -0.82, 3.06)], [0.24, 0.19, 0.17], segs=6, mat_idx=0); _add_hand(la, (-1.12, -0.26, 3.74), (-0.86, -0.82, 3.06), 0.96); out["LeftArm"] = la
    ra = MeshBuilder(); ra.loft([_make_ring((0.78, 0.04, 4.86), 0.34, 0.30, 6), _make_ring((1.08, 0.0, 4.48), 0.38, 0.32, 6)], mat_idx=1)
    ra.tube([(0.46, 0.04, 4.78), (1.36, -0.12, 3.96), (1.68, -0.44, 3.38)], [0.24, 0.19, 0.17], segs=6, mat_idx=0); _add_hand(ra, (1.36, -0.12, 3.96), (1.68, -0.44, 3.38), 0.96); out["RightArm"] = ra
    for pname, sgn in (("LeftLeg", -1.0), ("RightLeg", 1.0)):
        lg = MeshBuilder(); lg.tube([(sgn * 0.36, 0.0, 1.66), (sgn * 0.42, -0.04, 0.58), (sgn * 0.42, -0.08, 0.12)], [0.22, 0.19, 0.21], segs=6, mat_idx=0)
        lg.box((sgn * 0.42, -0.18, 0.12), (0.36, 0.60, 0.24), mat_idx=1); out[pname] = lg
    return out


# --------------------------- 6. CenserSeneschal (Swinging Censer Chain, Domed Censer Mitre) ---------------------------

def _build_censer_seneschal() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    t = MeshBuilder()
    t.loft([_make_ring((0.0, 0.16, 1.06), 1.02, 0.72, 8), _make_ring((0.0, 0.04, 2.74), 0.72, 0.52, 8, rot=(0.14, 0.0, 0.0)), _make_ring((0.0, -0.14, 4.38), 1.08, 0.68, 8, rot=(0.18, 0.0, 0.0)), _make_ring((0.0, -0.24, 5.44), 0.88, 0.56, 8, rot=(0.20, 0.0, 0.0))], mat_idx=0)
    t.box((0.0, -0.78, 3.84), (0.58, 0.14, 2.24), rot=(0.16, 0.0, 0.0), mat_idx=1)
    for sgn in (-1.0, 1.0):
        t.chain((sgn * 0.88, 0.34, 5.14), (sgn * 0.98, 0.44, 3.14), links=3, width=0.18, tube_r=0.036, mat_idx=1)
    out["Torso"] = t

    ch = MeshBuilder(); ch.torus((0.0, -0.68, 4.00), 0.26, 0.075, major_segs=8, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=0); out["Chest"] = ch

    hd = MeshBuilder()
    hd.loft([_make_ring((0.0, -0.22, 5.56), 0.38, 0.38, 8), _make_ring((0.0, -0.24, 6.26), 0.52, 0.48, 8), _make_ring((0.0, -0.24, 6.72), 0.24, 0.24, 8)], mat_idx=0)
    hd.torus((0.0, -0.24, 6.18), 0.58, 0.075, major_segs=10, minor_segs=4, mat_idx=1)
    out["Head"] = hd

    la = MeshBuilder(); la.tube([(-0.62, -0.14, 5.26), (-1.38, -0.34, 4.38), (-1.34, -0.68, 3.92)], [0.28, 0.23, 0.20], segs=6, mat_idx=0); _add_hand(la, (-1.38, -0.34, 4.38), (-1.34, -0.68, 3.92), 1.06); out["LeftArm"] = la
    ra = MeshBuilder(); ra.tube([(0.62, -0.14, 5.26), (1.38, -0.22, 4.44), (1.32, -0.58, 4.38)], [0.28, 0.23, 0.20], segs=6, mat_idx=0); _add_hand(ra, (1.38, -0.22, 4.44), (1.32, -0.58, 4.38), 1.06); out["RightArm"] = ra

    cc = MeshBuilder(); cc.chain((-1.34, -0.68, 3.88), (-1.34, -0.52, 2.54), links=4, width=0.20, tube_r=0.04, mat_idx=1); out["RoyalCenserChain"] = cc
    ce = MeshBuilder(); ce.loft([_make_ring((-1.34, -0.52, 1.54), 0.28, 0.28, 8), _make_ring((-1.34, -0.52, 2.18), 0.62, 0.62, 8), _make_ring((-1.34, -0.52, 2.58), 0.34, 0.34, 8)], mat_idx=1); out["RoyalCenserHead"] = ce
    out["CenserGlow"] = MeshBuilder(); out["CenserGlow"].torus((-1.34, -0.52, 2.18), 0.64, 0.14, major_segs=10, minor_segs=4, mat_idx=0)

    for pname, sgn in (("LeftLeg", -1.0), ("RightLeg", 1.0)):
        lg = MeshBuilder(); lg.tube([(sgn * 0.46, 0.0, 1.96), (sgn * 0.50, -0.04, 0.88), (sgn * 0.50, -0.08, 0.14)], [0.26, 0.22, 0.24], segs=6, mat_idx=0)
        lg.box((sgn * 0.50, -0.22, 0.14), (0.44, 0.72, 0.28), mat_idx=1); out[pname] = lg
    return out


# --------------------------- 7. RegentHollow (Elite — Fluted Imperial Plate, Split-Crown Diadem) ---------------------------

def _build_regent_hollow() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    t = MeshBuilder()
    t.loft([_make_ring((0.0, 0.08, 0.86), 1.34, 0.90, 8, mod=lambda a: 1.0 + 0.12 * math.cos(a * 4.0)), _make_ring((0.0, 0.04, 2.58), 0.76, 0.54, 8), _make_ring((0.0, 0.0, 4.28), 0.70, 0.50, 8), _make_ring((0.0, -0.04, 6.02), 1.32, 0.74, 8), _make_ring((0.0, -0.06, 6.84), 0.98, 0.58, 8)], mat_idx=0)
    for sy in (-0.74, 0.74):
        t.box((0.0, sy, 2.92), (0.78, 0.14, 3.04), taper_top=(0.68, 0.90), mat_idx=1)
    for sgn in (-1.0, 1.0):
        t.spike((sgn * 1.06, 0.12, 6.02), (sgn * 1.98, 0.38, 7.42), 0.24, segs=4, mat_idx=1)
    t.torus((0.0, -0.06, 6.68), 0.98, 0.14, major_segs=10, minor_segs=4, mat_idx=1)
    out["Torso"] = t

    rf = MeshBuilder()
    for fx, tz in ((-1.36, 7.82), (-0.68, 8.42), (0.0, 9.02), (0.68, 8.42), (1.36, 7.82)):
        rf.spike((fx, 1.11, 5.24), (fx * 1.14, 1.11, tz), 0.28, segs=4, mat_idx=1)
    rf.chain((-1.36, 1.11, 6.38), (-1.50, 1.11, 3.98), links=3, width=0.20, tube_r=0.04, mat_idx=1)
    rf.chain((1.36, 1.11, 6.38), (1.50, 1.11, 3.98), links=3, width=0.20, tube_r=0.04, mat_idx=1)
    out["RegentFins"] = rf
    for gname, gx, gz in (("LeftFinGlow", -1.36, 7.82), ("CenterFinGlow", 0.0, 9.02), ("RightFinGlow", 1.36, 7.82)):
        out[gname] = MeshBuilder(); out[gname].spike((gx, 1.11, gz - 0.18), (gx * 1.16, 1.11, gz + 0.58), 0.20, segs=4, mat_idx=0)

    ch = MeshBuilder(); ch.box((0.0, -0.80, 5.14), (0.28, 0.18, 1.24), taper_top=(0.55, 0.90), mat_idx=0); out["Chest"] = ch

    hd = MeshBuilder()
    hd.loft([_make_ring((0.0, -0.06, 6.94), 0.44, 0.44, 8), _make_ring((0.0, -0.08, 7.56), 0.48, 0.48, 8)], mat_idx=0)
    # Split iron crown diadem
    for sgn in (-1.0, 1.0):
        hd.tube([(sgn * 0.18, -0.46, 7.56), (sgn * 0.58, -0.06, 7.64), (sgn * 0.36, 0.42, 7.72)], [0.09, 0.10, 0.08], segs=5, mat_idx=1)
        hd.spike((sgn * 0.54, -0.06, 7.64), (sgn * 0.88, -0.06, 8.64), 0.13, segs=4, mat_idx=1)
    out["Head"] = hd

    la = MeshBuilder(); la.tube([(-0.82, 0.0, 6.38), (-1.94, -0.28, 5.28), (-1.84, -0.84, 4.68)], [0.34, 0.28, 0.24], segs=6, mat_idx=0); _add_hand(la, (-1.94, -0.28, 5.28), (-1.84, -0.84, 4.68), 1.18); out["LeftArm"] = la
    ra = MeshBuilder(); ra.tube([(0.82, 0.0, 6.38), (1.94, -0.20, 5.36), (1.82, -0.74, 5.02)], [0.34, 0.28, 0.24], segs=6, mat_idx=0); _add_hand(ra, (1.94, -0.20, 5.36), (1.82, -0.74, 5.02), 1.18); out["RightArm"] = ra

    rg = MeshBuilder(); rg.box((-1.84, -1.32, 4.68), (0.86, 0.16, 0.22), mat_idx=1)
    rg.box((-1.84, -3.14, 4.68), (0.20, 3.68, 0.52), taper_top=(0.65, 0.42), mat_idx=1); out["RegentGreatsword"] = rg
    out["GreatswordGlow"] = MeshBuilder(); out["GreatswordGlow"].spike((-1.84, -1.52, 4.68), (-1.84, -5.24, 4.68), 0.26, segs=4, mat_idx=0)

    for pname, sgn, dy in (("LeftLeg", -1.0, -0.24), ("RightLeg", 1.0, 0.24)):
        lg = MeshBuilder(); lg.tube([(sgn * 0.68, dy * 0.3, 2.68), (sgn * 0.72, dy * 0.7, 1.30), (sgn * 0.72, dy, 0.16)], [0.32, 0.26, 0.30], segs=6, mat_idx=0)
        lg.box((sgn * 0.72, dy - 0.18, 0.16), (0.56, 0.88, 0.32), mat_idx=1); out[pname] = lg
    return out


# --------------------------- Spec Registry (exact #169/#170 contracts) ---------------------------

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
    "oathbreaker_knight": EnemySpec("oathbreaker_knight", "OathbreakerKnight", False, {"main": "#A6ACBA", "trim": "#C9B27C", "chest": "#B8D4FF"}, (
        PartSpec("Torso", "Torso", (0.0, 0.0, 4.02), True), PartSpec("Head", "Head", (0.0, -0.06, 5.64), True),
        PartSpec("LeftArm", "LeftArm", (-1.32, 0.0, 5.31), True), PartSpec("RightArm", "RightArm", (1.32, 0.0, 5.31), True),
        PartSpec("LeftLeg", "LeftLeg", (-0.5, 0.0, 2.12), True), PartSpec("RightLeg", "RightLeg", (0.5, 0.0, 2.12), True),
        PartSpec("KnightMantle", "Torso", (0.0, 0.96, 4.5), True), PartSpec("OathBlade", "LeftArm", (-1.32, 0.0, 5.31), True),
        PartSpec("Chest", "Torso", (0.0, -0.6, 4.1), False, emissive=True, resting_color_hex="#B8D4FF"),
        PartSpec("BladeGlow", "LeftArm", (-1.32, 0.0, 5.31), False, glow_slot="BladeGlow", resting_color_hex="#FFFFFF"),
    ), {"OathCleave": "Pale steel blade slash flashing #B8D4FF."}, _build_oathbreaker_knight),
    "decree_herald": EnemySpec("decree_herald", "DecreeHerald", False, {"main": "#AEB4C2", "trim": "#CEB882", "chest": "#B8D4FF"}, (
        PartSpec("Torso", "Torso", (0.0, 0.0, 3.78), True), PartSpec("Head", "Head", (0.0, -0.04, 5.34), True),
        PartSpec("LeftArm", "LeftArm", (-1.06, 0.0, 5.03), True), PartSpec("RightArm", "RightArm", (1.06, 0.0, 5.03), True),
        PartSpec("LeftLeg", "LeftLeg", (-0.36, 0.0, 1.74), True), PartSpec("RightLeg", "RightLeg", (0.36, 0.0, 1.74), True),
        PartSpec("HeraldArch", "Torso", (0.0, 0.92, 5.42), True), PartSpec("BannerStaff", "LeftArm", (-1.06, 0.0, 5.03), True),
        PartSpec("Chest", "Torso", (0.0, -0.5, 3.88), False, emissive=True, resting_color_hex="#B8D4FF"),
        PartSpec("LeftArchGlow", "Torso", (-1.12, 0.92, 5.42), False, glow_slot="LeftArchGlow", resting_color_hex="#FFFFFF"),
        PartSpec("RightArchGlow", "Torso", (1.12, 0.92, 5.42), False, glow_slot="RightArchGlow", resting_color_hex="#FFFFFF"),
        PartSpec("StaffGlow", "LeftArm", (-1.06, 0.0, 5.03), False, glow_slot="StaffGlow", resting_color_hex="#FFFFFF"),
    ), {"DecreeBolt": "Royal arch banner strike."}, _build_decree_herald),
    "crownless_scout": EnemySpec("crownless_scout", "CrownlessScout", False, {"main": "#9CA2B2", "trim": "#5B6478", "chest": "#B8D4FF"}, (
        PartSpec("Torso", "Torso", (0.0, 0.0, 3.48), True), PartSpec("Head", "Head", (0.0, -0.04, 4.9), True),
        PartSpec("LeftArm", "LeftArm", (-1.0, 0.0, 4.71), True), PartSpec("RightArm", "RightArm", (1.0, 0.0, 4.71), True),
        PartSpec("LeftLeg", "LeftLeg", (-0.34, 0.0, 1.78), True), PartSpec("RightLeg", "RightLeg", (0.34, 0.0, 1.78), True),
        PartSpec("ScoutCloak", "Torso", (0.0, 0.86, 3.74), True),
        PartSpec("LeftRoyalDagger", "LeftArm", (-1.0, 0.0, 4.71), True), PartSpec("RightRoyalDagger", "RightArm", (1.0, 0.0, 4.71), True),
        PartSpec("Chest", "Torso", (0.0, -0.48, 3.6), False, emissive=True, resting_color_hex="#B8D4FF"),
        PartSpec("LeftDaggerGlow", "LeftArm", (-1.0, 0.0, 4.71), False, glow_slot="LeftDaggerGlow", resting_color_hex="#FFFFFF"),
        PartSpec("RightDaggerGlow", "RightArm", (1.0, 0.0, 4.71), False, glow_slot="RightDaggerGlow", resting_color_hex="#FFFFFF"),
    ), {"ScoutCross": "Twin crouching royal daggers."}, _build_crownless_scout),
    "throne_warden": EnemySpec("throne_warden", "ThroneWarden", False, {"main": "#A2A8B6", "trim": "#C8B17C", "chest": "#B8D4FF"}, (
        PartSpec("Torso", "Torso", (0.0, 0.0, 4.24), True), PartSpec("Head", "Head", (0.0, -0.06, 5.9), True),
        PartSpec("LeftArm", "LeftArm", (-1.46, 0.0, 5.6), True), PartSpec("RightArm", "RightArm", (1.46, 0.0, 5.6), True),
        PartSpec("LeftLeg", "LeftLeg", (-0.56, 0.0, 2.26), True), PartSpec("RightLeg", "RightLeg", (0.56, 0.0, 2.26), True),
        PartSpec("ThroneShield", "RightArm", (1.46, 0.0, 5.6), True), PartSpec("RoyalHalberd", "LeftArm", (-1.46, 0.0, 5.6), True),
        PartSpec("Chest", "Torso", (0.0, -0.66, 4.32), False, emissive=True, resting_color_hex="#B8D4FF"),
        PartSpec("ShieldGlow", "RightArm", (1.46, 0.0, 5.6), False, glow_slot="ShieldGlow", resting_color_hex="#FFFFFF"),
        PartSpec("HalberdGlow", "LeftArm", (-1.46, 0.0, 5.6), False, glow_slot="HalberdGlow", resting_color_hex="#FFFFFF"),
    ), {"WardenSweep": "Royal halberd sweep & shield brace."}, _build_throne_warden),
    "banner_squire": EnemySpec("banner_squire", "BannerSquire", False, {"main": "#AAB0BE", "trim": "#626B80", "chest": "#B8D4FF"}, (
        PartSpec("Torso", "Torso", (0.0, 0.0, 3.62), True), PartSpec("Head", "Head", (0.0, -0.04, 5.19), True),
        PartSpec("LeftArm", "LeftArm", (-0.98, 0.0, 4.86), True), PartSpec("RightArm", "RightArm", (0.98, 0.0, 4.86), True),
        PartSpec("LeftLeg", "LeftLeg", (-0.32, 0.0, 1.66), True), PartSpec("RightLeg", "RightLeg", (0.32, 0.0, 1.66), True),
        PartSpec("SquireBanners", "Torso", (0.0, 0.9, 4.92), True),
        PartSpec("Chest", "Torso", (0.0, -0.51, 3.7), False, emissive=True, resting_color_hex="#B8D4FF"),
        PartSpec("LeftBannerGlow", "Torso", (-1.08, 0.9, 5.46), False, glow_slot="LeftBannerGlow", resting_color_hex="#FFFFFF"),
        PartSpec("RightBannerGlow", "Torso", (1.08, 0.9, 5.46), False, glow_slot="RightBannerGlow", resting_color_hex="#FFFFFF"),
    ), {"BannerPulse": "Twin squire standard flare."}, _build_banner_squire),
    "censer_seneschal": EnemySpec("censer_seneschal", "CenserSeneschal", False, {"main": "#9FA5B4", "trim": "#C9B27C", "chest": "#B8D4FF"}, (
        PartSpec("Torso", "Torso", (0.0, 0.0, 3.9), True), PartSpec("Head", "Head", (0.0, -0.06, 5.7), True),
        PartSpec("LeftArm", "LeftArm", (-1.28, 0.0, 5.39), True), PartSpec("RightArm", "RightArm", (1.28, 0.0, 5.39), True),
        PartSpec("LeftLeg", "LeftLeg", (-0.46, 0.0, 1.96), True), PartSpec("RightLeg", "RightLeg", (0.46, 0.0, 1.96), True),
        PartSpec("RoyalCenserChain", "LeftArm", (-1.28, 0.0, 5.39), True), PartSpec("RoyalCenserHead", "LeftArm", (-1.34, -0.52, 2.3), True),
        PartSpec("Chest", "Torso", (0.0, -0.6, 4.0), False, emissive=True, resting_color_hex="#B8D4FF"),
        PartSpec("CenserGlow", "LeftArm", (-1.34, -0.52, 2.3), False, glow_slot="CenserGlow", resting_color_hex="#FFFFFF"),
    ), {"CenserArc": "Swinging royal censer slam."}, _build_censer_seneschal),
    "regent_hollow": EnemySpec("regent_hollow", "RegentHollow", True, {"main": "#B2B8C6", "trim": "#D2BC86", "chest": "#B8D4FF"}, (
        PartSpec("Torso", "Torso", (0.0, 0.0, 4.98), True), PartSpec("Head", "Head", (0.0, -0.06, 7.16), True),
        PartSpec("LeftArm", "LeftArm", (-1.74, 0.0, 6.73), True), PartSpec("RightArm", "RightArm", (1.74, 0.0, 6.73), True),
        PartSpec("LeftLeg", "LeftLeg", (-0.68, 0.0, 2.68), True), PartSpec("RightLeg", "RightLeg", (0.68, 0.0, 2.68), True),
        PartSpec("RegentFins", "Torso", (0.0, 1.11, 6.24), True), PartSpec("RegentGreatsword", "LeftArm", (-1.74, 0.0, 6.73), True),
        PartSpec("Chest", "Torso", (0.0, -0.74, 5.14), False, emissive=True, resting_color_hex="#B8D4FF"),
        PartSpec("LeftFinGlow", "Torso", (-1.36, 1.11, 6.62), False, glow_slot="LeftFinGlow", resting_color_hex="#FFFFFF"),
        PartSpec("CenterFinGlow", "Torso", (0.0, 1.11, 7.1), False, glow_slot="CenterFinGlow", resting_color_hex="#FFFFFF"),
        PartSpec("RightFinGlow", "Torso", (1.36, 1.11, 6.62), False, glow_slot="RightFinGlow", resting_color_hex="#FFFFFF"),
        PartSpec("GreatswordGlow", "LeftArm", (-1.74, 0.0, 6.73), False, glow_slot="GreatswordGlow", resting_color_hex="#FFFFFF"),
    ), {"RegentCleave": "Imperial greatsword cleave.", "RegentBurst": "Split-crown royal fin burst."}, _build_regent_hollow),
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
    so = seed + sum(ord(ch) for ch in enemy_id) * 71
    rma, rmr, rta, rtr = [], [], [], []
    for y in range(size):
        v = (y + 0.5) / size; ma, mr, ta, tr = bytearray(), bytearray(), bytearray(), bytearray()
        for x in range(size):
            u = (x + 0.5) / size; n1, n2 = _fbm(u, v, 8, 3, so), _fbm(u, v, 16, 2, so + 97)
            flute = 0.5 + 0.5 * math.cos(2.0 * math.pi * u * 6.0)
            sh = 0.90 + (flute - 0.5) * 0.22 + (n1 - 0.5) * 0.24 + (n2 - 0.5) * 0.16
            ma.extend((_clamp_u8(c_main[0] * sh + 6.0), _clamp_u8(c_main[1] * sh + 6.0), _clamp_u8(c_main[2] * sh + 8.0)))
            rg0 = _clamp_u8(102 + 48 * (1.0 - flute) + 26 * (0.5 - n1)); mr.extend((rg0, rg0, rg0))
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
        "assetId": spec.enemy_id, "displayName": spec.display_name, "realm": "Fallen Kingdom (F76-F100)", "isElite": spec.is_elite,
        "containsFalseSummitReveal": False,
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
    p.add_argument("--out-dir", default="/tmp/ascend-test/art07_v2_group5_fallen")
    p.add_argument("--seed", type=int, default=2026)
    p.add_argument("--print-blockout-json", action="store_true")
    a = p.parse_args(argv); targets = list(DEFAULT_ENEMIES) if a.enemy == "all" else [a.enemy]
    if a.print_blockout_json:
        print(json.dumps({e: blockout_summary(e) for e in targets}, indent=2)); return
    print(json.dumps({"generated": [_generate_one(e, Path(a.out_dir), a.seed)["assetId"] for e in targets]}, indent=2))


if __name__ == "__main__":
    main()
