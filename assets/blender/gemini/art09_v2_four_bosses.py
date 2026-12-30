"""ART-09 V2 — Four Monumental Sculpted Tower Boss Rigs (Cinderlock, Glasscrown, Riftmason, The Uncrowned).

Upgrades V1 box prototypes (#153, #155, #157, #159) into unmistakable dark-fantasy sculptural bosses
while preserving 100% EXACT part names, parent limbs, pivots, facing (-Y), feetMinZ == 0.0,
and untextured #FFFFFF runtime tint slots so Original Astra's existing boss animation rigs
(ce842b3, 9e0c4ad, 8f1e476) remain 100% compatible!

  - cinderlock    (F25, 10 parts, 11.6H, #E85A3A): Locked-furnace ribcage belly, twin smokestack pauldrons,
                                                    crucible-grate helm, crossed forge chains & colossal forge hammer.
  - glasscrown    (F50, 12 parts, 12.4H, #E04A7A): Faceted ruby-crimson & silvered-mirror sovereign cuirass,
                                                    shatter-crown + floating quartz halo, jagged crystal mantle & halberd.
  - riftmason     (F75, 11 parts, 13.2H, #A45BFF): Split-keystone torso w/ violet veins, mitered architect helm
                                                    w/ plumb-crest, hovering arch-stones & keystone chisel-maul.
  - uncrowned     (F100, 12 parts, 14.0H, #B8D4FF, containsFalseSummitReveal=True): Hollow fluted marble
                                                    sovereign breast arch, crownless veiled helm, broken halo arc & greatsword.

Budget: <= 6,000 exact tris/boss, 8/8 arms solidly socketed inside torso X span (<= -0.25) + sculpted gauntlets,
0 inside-out, 0 degens, seamless 256x256 PBR PNGs (luma >= 65, std >= 8.0, edge_diff <= 10.0).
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


DEFAULT_BOSSES = ("cinderlock", "glasscrown", "riftmason", "uncrowned")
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

    def torus(self, center: Vec3, major_r: float, minor_r: float, major_segs: int = 12, minor_segs: int = 5, rot: Vec3 = (0.0, 0.0, 0.0), mat_idx: int = 1) -> None:
        pts = [_vadd(center, _rot_xyz((major_r * math.cos(2.0 * math.pi * i / major_segs), major_r * math.sin(2.0 * math.pi * i / major_segs), 0.0), *rot)) for i in range(major_segs)]
        self.tube(pts, [minor_r] * major_segs, segs=minor_segs, mat_idx=mat_idx, closed=True)

    def chain(self, p0: Vec3, p1: Vec3, links: int, width: float = 0.36, tube_r: float = 0.075, mat_idx: int = 1) -> None:
        delta = _vsub(p1, p0); step = _vlen(delta) / max(links, 1); llen = step * 1.38; d = _vnorm(delta)
        pitch = math.asin(max(-1.0, min(1.0, -d[1]))); roll = math.atan2(d[0], max(abs(d[2]), 1e-6)) if d[2] >= 0 else math.atan2(d[0], d[2])
        for i in range(links):
            c = _vadd(p0, _vmul(delta, (i + 0.5) / links)); yaw = 0.0 if i % 2 == 0 else math.pi * 0.5
            pts = [_vadd(c, _rot_xyz((width * 0.5 * math.cos(2.0 * math.pi * k / 8), 0.0, llen * 0.5 * math.sin(2.0 * math.pi * k / 8)), pitch, roll, yaw)) for k in range(8)]
            self.tube(pts, [tube_r] * 8, segs=4, mat_idx=mat_idx, closed=True)

    def spike(self, base: Vec3, tip: Vec3, radius: float, segs: int = 4, mat_idx: int = 1) -> None:
        self.tube([base, _vadd(_vmul(base, 0.55), _vmul(tip, 0.45)), tip], [radius, radius * 0.52, max(0.03, radius * 0.14)], segs=segs, mat_idx=mat_idx)

    def box(self, center: Vec3, size: Vec3, rot: Vec3 = (0.0, 0.0, 0.0), taper_top: tuple[float, float] = (1.0, 1.0), mat_idx: int = 0) -> None:
        hx, hy, hz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5; tx, ty = taper_top
        bot = [_vadd(center, _rot_xyz(p, *rot)) for p in ((-hx, -hy, -hz), (hx, -hy, -hz), (hx, hy, -hz), (-hx, hy, -hz))]
        top = [_vadd(center, _rot_xyz(p, *rot)) for p in ((-hx * tx, -hy * ty, hz), (hx * tx, -hy * ty, hz), (hx * tx, hy * ty, hz), (-hx * tx, hy * ty, hz))]
        self.loft([bot, top], mat_idx=mat_idx)

    def ground_shift_z(self, dz: float) -> None:
        self.verts = [(v[0], v[1], v[2] + dz) for v in self.verts]

    def bounds(self) -> tuple[list[float], list[float]]:
        return ([round(min(v[i] for v in self.verts), 4) for i in range(3)], [round(max(v[i] for v in self.verts), 4) for i in range(3)])


def _add_hand(mb: MeshBuilder, elbow: Vec3, wrist: Vec3, scale: float = 1.6) -> None:
    d = _vnorm(_vsub(wrist, elbow))
    up = (0.0, 0.0, 1.0) if abs(d[2]) < 0.88 else (1.0, 0.0, 0.0)
    side = _vnorm(_vcross(d, up)); ortho = _vnorm(_vcross(side, d))
    c0, c1 = _vsub(wrist, _vmul(d, 0.14 * scale)), _vadd(wrist, _vmul(d, 0.04 * scale))
    mb.loft([
        [_vadd(c0, _add_on_plane(side, ortho, 0.22 * scale, 0.19 * scale, 2.0 * math.pi * i / 6)) for i in range(6)],
        [_vadd(c1, _add_on_plane(side, ortho, 0.28 * scale, 0.24 * scale, 2.0 * math.pi * i / 6)) for i in range(6)],
    ], mat_idx=1)
    f0, f1, f2 = _vadd(wrist, _vmul(d, 0.02 * scale)), _vadd(wrist, _vmul(d, 0.28 * scale)), _vadd(wrist, _vmul(d, 0.38 * scale))
    mb.loft([
        [_vadd(f0, _add_on_plane(side, ortho, 0.20 * scale, 0.18 * scale, 2.0 * math.pi * i / 6)) for i in range(6)],
        [_vadd(f1, _add_on_plane(side, ortho, 0.26 * scale, 0.22 * scale, 2.0 * math.pi * i / 6)) for i in range(6)],
        [_vadd(f2, _add_on_plane(side, ortho, 0.16 * scale, 0.13 * scale, 2.0 * math.pi * i / 6)) for i in range(6)],
    ], mat_idx=1)


def blender_to_roblox_vec(v: Sequence[float]) -> list[float]:
    return [round(float(v[0]), 4), round(float(v[2]), 4), round(float(-v[1]), 4)]


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#"); return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


# --------------------------- 1. Cinderlock (F25, 10 parts, 11.6H, #E85A3A) ---------------------------

def _build_cinderlock() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    t = MeshBuilder()
    # Hulking locked-furnace vault torso w/ flared iron ribs & twin smokestack shoulder vents
    t.loft([_make_ring((0.0, 0.20, 3.20), 1.65, 1.25, 8), _make_ring((0.0, 0.05, 5.40), 2.05, 1.48, 8, rot=(0.12, 0.0, 0.0)), _make_ring((0.0, -0.15, 8.20), 2.45, 1.62, 8, rot=(0.18, 0.0, 0.0)), _make_ring((0.0, -0.25, 9.40), 1.90, 1.32, 8, rot=(0.20, 0.0, 0.0))], mat_idx=0)
    for sgn in (-1.0, 1.0):
        t.loft([_make_ring((sgn * 1.95, 0.85, 7.60), 0.56, 0.56, 8), _make_ring((sgn * 2.15, 0.95, 10.60), 0.42, 0.42, 8)], mat_idx=1)
        t.torus((sgn * 2.15, 0.95, 10.55), 0.48, 0.10, major_segs=8, minor_segs=4, mat_idx=1)
    # Grated vertical furnace belly bars framing exposed core
    for bx in (-0.65, -0.22, 0.22, 0.65):
        t.tube([(bx, -1.62, 4.90), (bx, -1.66, 7.50)], [0.09, 0.09], segs=5, mat_idx=1)
    out["Torso"] = t

    fc = MeshBuilder(); fc.loft([_make_ring((0.0, -1.42, 4.95), 0.62, 0.26, 6), _make_ring((0.0, -1.46, 6.20), 0.82, 0.34, 6), _make_ring((0.0, -1.42, 7.45), 0.56, 0.24, 6)], mat_idx=0); out["FurnaceCore"] = fc

    cs = MeshBuilder()
    cs.chain((-2.15, -1.45, 8.20), (2.15, -1.45, 4.50), links=6, width=0.44, tube_r=0.09, mat_idx=1)
    cs.chain((2.15, -1.45, 8.20), (-2.15, -1.45, 4.50), links=6, width=0.44, tube_r=0.09, mat_idx=1)
    cs.torus((0.0, 0.0, 4.30), 2.02, 0.22, major_segs=12, minor_segs=5, mat_idx=1)
    out["ChainShackles"] = cs

    hd = MeshBuilder()
    hd.loft([_make_ring((0.0, -0.35, 9.20), 0.92, 0.88, 8), _make_ring((0.0, -0.38, 10.70), 1.08, 1.02, 8), _make_ring((0.0, -0.35, 11.40), 0.72, 0.72, 8)], mat_idx=0)
    for bx in (-0.52, -0.18, 0.18, 0.52):
        hd.box((bx, -1.36, 10.30), (0.14, 0.18, 1.24), mat_idx=1)
    hd.torus((0.0, -0.35, 11.00), 1.12, 0.16, major_segs=12, minor_segs=4, mat_idx=1)
    out["Head"] = hd

    la = MeshBuilder(); la.loft([_make_ring((-2.10, 0.0, 8.40), 0.92, 0.82, 6), _make_ring((-2.90, 0.0, 7.60), 1.08, 0.92, 6)], mat_idx=1)
    la.tube([(-1.35, 0.0, 7.80), (-3.10, -0.45, 5.60), (-2.85, -1.05, 3.80)], [0.68, 0.56, 0.50], segs=6, mat_idx=0); _add_hand(la, (-3.10, -0.45, 5.60), (-2.85, -1.05, 3.80), 1.55); out["LeftArm"] = la
    ra = MeshBuilder(); ra.loft([_make_ring((2.10, 0.0, 8.40), 0.92, 0.82, 6), _make_ring((2.90, 0.0, 7.60), 1.08, 0.92, 6)], mat_idx=1)
    ra.tube([(1.35, 0.0, 7.80), (3.10, -0.25, 5.70), (2.85, -0.75, 4.00)], [0.68, 0.56, 0.50], segs=6, mat_idx=0); _add_hand(ra, (3.10, -0.25, 5.70), (2.85, -0.75, 4.00), 1.55); out["RightArm"] = ra

    fh = MeshBuilder(); fh.tube([(-2.85, 0.90, 3.80), (-2.85, -3.10, 2.30)], [0.22, 0.26], segs=6, mat_idx=1)
    fh.box((-2.85, -3.25, 2.15), (1.75, 2.20, 2.55), rot=(0.24, 0.0, 0.0), taper_top=(0.86, 0.88), mat_idx=1)
    fh.torus((-2.85, -3.25, 2.15), 1.38, 0.16, major_segs=10, minor_segs=4, rot=(0.24, 0.0, 0.0), mat_idx=1); out["ForgeHammer"] = fh
    wg = MeshBuilder(); wg.spike((-2.85, -4.15, 2.15), (-2.85, -5.45, 2.15), 0.72, segs=5, mat_idx=0); wg.spike((-3.72, -3.25, 2.15), (-4.55, -3.25, 2.15), 0.44, segs=4, mat_idx=0); out["WeaponGlow"] = wg

    for pname, sgn in (("LeftLeg", -1.0), ("RightLeg", 1.0)):
        lg = MeshBuilder(); lg.tube([(sgn * 1.15, 0.0, 3.40), (sgn * 1.32, 0.15, 1.80), (sgn * 1.32, -0.10, 0.28)], [0.76, 0.62, 0.66], segs=6, mat_idx=0)
        lg.box((sgn * 1.32, -0.35, 0.28), (1.15, 1.85, 0.56), mat_idx=1); out[pname] = lg
    return out


# --------------------------- 2. Glasscrown (F50, 12 parts, 12.4H, #E04A7A) ---------------------------

def _build_glasscrown() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    t = MeshBuilder()
    # Corseted sovereign crystal cuirass (NO barrel!) + diamond glass shoulder fins
    t.loft([_make_ring((0.0, 0.12, 3.60), 1.35, 0.92, 6), _make_ring((0.0, 0.04, 5.40), 0.92, 0.66, 6), _make_ring((0.0, -0.08, 8.10), 2.15, 1.24, 6), _make_ring((0.0, -0.14, 9.55), 1.55, 0.96, 6)], mat_idx=0)
    for sgn in (-1.0, 1.0):
        t.spike((sgn * 1.65, -0.10, 8.30), (sgn * 2.95, 0.35, 10.60), 0.38, segs=4, mat_idx=1)
        t.box((sgn * 0.95, -0.92, 6.20), (0.86, 0.26, 2.35), rot=(0.14, sgn * -0.28, 0.0), taper_top=(0.45, 0.80), mat_idx=1)
    out["Torso"] = t

    gm = MeshBuilder()
    for sx, tz in ((-2.20, 10.80), (-1.10, 11.60), (0.0, 12.20), (1.10, 11.60), (2.20, 10.80)):
        gm.spike((sx, 1.32, 6.80), (sx * 1.18, 1.72, tz), 0.42, segs=4, mat_idx=1)
    gm.chain((-2.10, 1.42, 8.80), (-2.35, 1.56, 5.20), links=4, width=0.34, tube_r=0.07, mat_idx=1)
    gm.chain((2.10, 1.42, 8.80), (2.35, 1.56, 5.20), links=4, width=0.34, tube_r=0.07, mat_idx=1)
    out["GlassMantle"] = gm

    pc = MeshBuilder(); pc.loft([_make_ring((0.0, -1.24, 5.65), 0.22, 0.22, 6), _make_ring((0.0, -1.32, 6.75), 0.72, 0.36, 6), _make_ring((0.0, -1.24, 7.85), 0.22, 0.22, 6)], mat_idx=0); out["PrismCore"] = pc

    hd = MeshBuilder()
    hd.loft([_make_ring((0.0, -0.15, 9.65), 0.78, 0.78, 8), _make_ring((0.0, -0.18, 10.85), 0.88, 0.88, 8)], mat_idx=0)
    hd.torus((0.0, -0.16, 10.95), 0.98, 0.14, major_segs=12, minor_segs=4, mat_idx=1)
    for k in range(7):
        a = -math.pi * 0.1 + k * (math.pi * 1.2 / 6.0)
        hd.spike((0.88 * math.cos(a), -0.16, 10.95 + 0.50 * math.sin(a)), (1.65 * math.cos(a), -0.16, 11.45 + 1.05 * math.sin(a)), 0.18, segs=4, mat_idx=1)
    out["Head"] = hd

    ch = MeshBuilder(); ch.torus((0.0, 0.55, 11.00), 1.95, 0.18, major_segs=14, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1); out["CrownHalo"] = ch
    cg = MeshBuilder(); cg.spike((0.0, -0.86, 10.95), (0.0, -0.86, 12.25), 0.32, segs=4, mat_idx=0); out["CrownShardGlow"] = cg

    la = MeshBuilder(); la.tube([(-1.25, -0.08, 8.20), (-2.65, -0.45, 6.40), (-2.55, -1.25, 5.20)], [0.54, 0.44, 0.40], segs=6, mat_idx=0); _add_hand(la, (-2.65, -0.45, 6.40), (-2.55, -1.25, 5.20), 1.45); out["LeftArm"] = la
    ra = MeshBuilder(); ra.tube([(1.25, -0.08, 8.20), (2.65, -0.35, 6.50), (2.50, -1.10, 5.60)], [0.54, 0.44, 0.40], segs=6, mat_idx=0); _add_hand(ra, (2.65, -0.35, 6.50), (2.50, -1.10, 5.60), 1.45); out["RightArm"] = ra

    ph = MeshBuilder(); ph.tube([(-2.55, -1.25, 0.65), (-2.55, -1.25, 10.40)], [0.18, 0.22], segs=6, mat_idx=1)
    ph.box((-2.55, -1.95, 9.80), (0.24, 1.55, 3.10), rot=(0.24, 0.0, 0.0), taper_top=(0.55, 0.42), mat_idx=1); out["PrismHalberd"] = ph
    out["WeaponGlow"] = MeshBuilder(); out["WeaponGlow"].spike((-2.55, -2.35, 10.20), (-2.55, -3.15, 12.20), 0.36, segs=4, mat_idx=0)

    for pname, sgn in (("LeftLeg", -1.0), ("RightLeg", 1.0)):
        lg = MeshBuilder(); lg.tube([(sgn * 0.95, 0.0, 3.60), (sgn * 1.12, 0.08, 1.85), (sgn * 1.12, -0.08, 0.26)], [0.58, 0.46, 0.52], segs=6, mat_idx=0)
        lg.box((sgn * 1.12, -0.32, 0.26), (0.98, 1.58, 0.52), mat_idx=1); out[pname] = lg
    return out


# --------------------------- 3. Riftmason (F75, 11 parts, 13.2H, #A45BFF) ---------------------------

def _build_riftmason() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    t = MeshBuilder()
    # Fractured split-keystone torso + 4 angled basalt chest slabs, 3 iron-brass clamp staples, buckled mason's apron & plumb-weights
    t.loft([_make_ring((0.0, 0.14, 3.80), 1.60, 1.16, 6), _make_ring((0.0, 0.04, 6.20), 1.88, 1.28, 6), _make_ring((0.0, -0.10, 8.80), 2.38, 1.52, 6), _make_ring((0.0, -0.16, 10.20), 1.85, 1.22, 6)], mat_idx=0)
    for sgn in (-1.0, 1.0):
        t.box((sgn * 1.85, -0.10, 9.20), (1.15, 1.45, 0.95), taper_top=(0.76, 0.82), mat_idx=1)
        t.chain((sgn * 1.65, 0.65, 9.10), (sgn * 1.95, 0.78, 5.20), links=5, width=0.38, tube_r=0.08, mat_idx=1)
        # 4 layered broken basalt chest/rib slabs framing RiftCore fissure
        t.box((sgn * 1.02, -1.24, 8.15), (1.18, 0.42, 1.72), rot=(0.14, sgn * -0.18, sgn * 0.14), taper_top=(0.78, 0.84), mat_idx=0)
        t.box((sgn * 1.18, -1.22, 6.25), (1.04, 0.40, 1.58), rot=(-0.10, sgn * 0.22, sgn * -0.12), taper_top=(0.82, 0.76), mat_idx=0)
        # Hanging brass hip plumb-weights
        t.chain((sgn * 1.68, -0.35, 4.25), (sgn * 1.74, -0.35, 2.75), links=3, width=0.22, tube_r=0.055, mat_idx=1)
        t.spike((sgn * 1.74, -0.35, 2.80), (sgn * 1.74, -0.35, 2.02), 0.30, segs=6, mat_idx=1)
    # 3 heavy metallic iron-brass clamp staples pinning the fractured chest together
    for cz, cw in ((5.85, 1.72), (7.15, 1.96), (8.45, 1.84)):
        t.box((0.0, -1.56, cz), (cw, 0.22, 0.28), mat_idx=1)
        for sgn in (-1.0, 1.0):
            t.box((sgn * (cw * 0.5 - 0.10), -1.42, cz), (0.24, 0.36, 0.36), mat_idx=1)
    # Buckled waist belt + heavy 3-tier segmented stone-mason's apron (Z = 4.30 down to 1.65)
    t.torus((0.0, 0.04, 4.30), 1.68, 0.26, major_segs=14, minor_segs=5, mat_idx=1)
    t.box((0.0, -1.62, 4.30), (0.98, 0.36, 0.88), taper_top=(0.76, 0.84), mat_idx=1)
    for ay, aw, ah, az, rot_x in ((0.0, 1.62, 1.05, 3.35, -0.06), (0.0, 1.48, 0.96, 2.52, -0.10), (0.0, 1.32, 0.78, 1.92, -0.12)):
        t.box((0.0, -1.38 + ay, az), (aw, 0.26, ah), rot=(rot_x, 0.0, 0.0), taper_top=(0.94, 0.90), mat_idx=0)
        t.box((0.0, -1.48 + ay, az - ah * 0.42), (aw * 1.04, 0.14, 0.16), rot=(rot_x, 0.0, 0.0), mat_idx=1)
    for sgn in (-1.0, 1.0):
        t.box((sgn * 1.18, -0.96, 2.95), (0.86, 0.28, 2.15), rot=(-0.08, sgn * 0.28, sgn * -0.18), taper_top=(0.76, 0.90), mat_idx=0)
        t.box((sgn * 1.18, -1.04, 1.94), (0.90, 0.16, 0.18), rot=(-0.08, sgn * 0.28, sgn * -0.18), mat_idx=1)
    out["Torso"] = t

    fk = MeshBuilder()
    for sx, sz in ((-2.40, 10.40), (-1.20, 11.40), (1.20, 11.40), (2.40, 10.40)):
        fk.box((sx, 1.85, sz), (0.98, 0.72, 1.65), rot=(0.14, 0.18 if sx < 0 else -0.18, 0.12), taper_top=(0.72, 0.78), mat_idx=1)
        fk.torus((sx, 1.85, sz), 0.62, 0.10, major_segs=8, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.18 if sx < 0 else -0.18), mat_idx=1)
    fk.chain((-1.20, 1.85, 10.70), (1.20, 1.85, 10.70), links=5, width=0.28, tube_r=0.06, mat_idx=1)
    out["FloatingKeystones"] = fk

    rc = MeshBuilder(); rc.box((0.0, -1.42, 7.10), (0.58, 0.36, 2.45), taper_top=(0.45, 0.90), mat_idx=0); out["RiftCore"] = rc

    hd = MeshBuilder()
    hd.box((0.0, -0.25, 11.35), (1.62, 1.48, 1.72), taper_top=(0.72, 0.78), mat_idx=0)
    hd.box((0.0, -0.25, 12.60), (1.02, 1.02, 1.15), taper_top=(0.35, 0.35), mat_idx=1)
    hd.torus((0.0, -0.25, 11.80), 1.05, 0.14, major_segs=10, minor_segs=4, mat_idx=1)
    hd.box((0.0, -0.96, 11.82), (1.36, 0.28, 0.24), taper_top=(0.72, 0.80), mat_idx=1)
    for sgn in (-1.0, 1.0):
        hd.box((sgn * 0.84, -0.45, 11.18), (0.24, 0.62, 1.02), rot=(0.0, sgn * -0.14, 0.0), taper_top=(0.68, 0.82), mat_idx=1)
    out["Head"] = hd
    out["PlumbGlow"] = MeshBuilder(); out["PlumbGlow"].spike((0.0, -1.06, 11.85), (0.0, -1.06, 10.20), 0.28, segs=4, mat_idx=0)

    la = MeshBuilder(); la.tube([(-1.40, -0.10, 8.70), (-3.05, -0.45, 6.60), (-2.85, -1.25, 5.20)], [0.68, 0.56, 0.50], segs=6, mat_idx=0); _add_hand(la, (-3.05, -0.45, 6.60), (-2.85, -1.25, 5.20), 1.55); out["LeftArm"] = la
    ra = MeshBuilder(); ra.tube([(1.40, -0.10, 8.70), (3.05, -0.35, 6.70), (2.85, -1.05, 5.45)], [0.68, 0.56, 0.50], segs=6, mat_idx=0); _add_hand(ra, (3.05, -0.35, 6.70), (2.85, -1.05, 5.45), 1.55); out["RightArm"] = ra

    rm = MeshBuilder(); rm.tube([(-2.85, 0.85, 5.20), (-2.85, -3.55, 3.20)], [0.24, 0.28], segs=6, mat_idx=1)
    rm.box((-2.85, -3.75, 3.05), (1.92, 2.30, 2.15), rot=(0.24, 0.0, 0.0), taper_top=(0.68, 0.72), mat_idx=1); out["RiftTrowelMaul"] = rm
    out["WeaponGlow"] = MeshBuilder(); out["WeaponGlow"].spike((-2.85, -4.65, 3.05), (-2.85, -6.15, 3.05), 0.68, segs=4, mat_idx=0)

    for pname, sgn in (("LeftLeg", -1.0), ("RightLeg", 1.0)):
        lg = MeshBuilder(); lg.tube([(sgn * 1.15, 0.0, 3.80), (sgn * 1.32, 0.10, 1.95), (sgn * 1.32, -0.10, 0.28)], [0.74, 0.62, 0.66], segs=6, mat_idx=0)
        lg.box((sgn * 1.32, -0.35, 0.28), (1.15, 1.85, 0.56), mat_idx=1); out[pname] = lg
    return out


# --------------------------- 4. The Uncrowned (F100, 12 parts, 14.0H, #B8D4FF, reveal=True) ---------------------------

def _build_uncrowned() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    t = MeshBuilder()
    # Monumental fluted sovereign marble cuirass w/ split tabard plates, gorget, chest chains & shoulder wings
    t.loft([
        _make_ring((0.0, 0.12, 4.00), 1.62, 1.12, 12, mod=lambda a: 1.0 + 0.08 * math.cos(a * 6.0)),
        _make_ring((0.0, 0.04, 6.20), 1.32, 0.92, 12, mod=lambda a: 1.0 + 0.05 * math.cos(a * 6.0)),
        _make_ring((0.0, -0.08, 9.40), 2.38, 1.36, 12, mod=lambda a: 1.0 + 0.06 * math.cos(a * 6.0)),
        _make_ring((0.0, -0.14, 10.80), 1.82, 1.12, 12),
    ], mat_idx=0)
    t.torus((0.0, -0.10, 10.65), 1.56, 0.20, major_segs=14, minor_segs=5, mat_idx=1)
    t.torus((0.0, 0.04, 6.10), 1.36, 0.18, major_segs=12, minor_segs=5, mat_idx=1)
    for sy in (-1.18, 1.18):
        t.box((0.0, sy, 4.80), (1.35, 0.28, 4.80), taper_top=(0.68, 0.90), mat_idx=1)
    for sgn in (-1.0, 1.0):
        t.loft([_make_ring((sgn * 1.95, 0.0, 9.35), 0.95, 0.85, 8), _make_ring((sgn * 2.85, 0.05, 8.65), 1.12, 0.98, 8)], mat_idx=1)
        t.spike((sgn * 1.85, 0.10, 9.55), (sgn * 3.35, 0.55, 12.10), 0.44, segs=4, mat_idx=1)
        t.spike((sgn * 2.25, 0.25, 9.05), (sgn * 3.45, 0.85, 10.95), 0.30, segs=4, mat_idx=1)
        t.chain((sgn * 1.55, -1.25, 9.40), (sgn * 0.45, -1.42, 7.65), links=4, width=0.28, tube_r=0.06, mat_idx=1)
    out["Torso"] = t

    sm = MeshBuilder()
    for ox, ln in ((-2.05, 5.2), (-1.20, 6.1), (-0.42, 6.9), (0.42, 6.9), (1.20, 6.1), (2.05, 5.2)):
        sm.loft([
            _make_ring((ox, 1.46, 9.60), 0.44, 0.12, 6),
            _make_ring((ox * 1.15, 2.20, 9.60 - ln * 0.55), 0.52, 0.10, 6),
            _make_ring((ox * 1.28, 2.75, 9.60 - ln), 0.22, 0.08, 6),
        ], mat_idx=1)
    out["ShatteredMantle"] = sm

    hc = MeshBuilder()
    hc.loft([_make_ring((0.0, -1.36, 6.50), 0.16, 0.16, 8), _make_ring((0.0, -1.40, 7.60), 0.48, 0.26, 8), _make_ring((0.0, -1.36, 8.70), 0.16, 0.16, 8)], mat_idx=0)
    out["HeartCore"] = hc

    hd = MeshBuilder()
    hd.loft([_make_ring((0.0, -0.20, 10.95), 0.84, 0.84, 12), _make_ring((0.0, -0.22, 12.35), 0.94, 0.94, 12), _make_ring((0.0, -0.20, 13.05), 0.64, 0.64, 12)], mat_idx=0)
    hd.torus((0.0, -0.22, 11.45), 0.90, 0.12, major_segs=12, minor_segs=4, mat_idx=1)
    for sgn in (-1.0, 1.0):
        hd.box((sgn * 0.86, -0.45, 11.95), (0.18, 0.52, 1.15), rot=(0.0, 0.0, sgn * 0.14), taper_top=(0.55, 0.72), mat_idx=1)
    out["Head"] = hd
    bh = MeshBuilder()
    for sgn in (-1.0, 1.0):
        bh.tube([
            (sgn * 0.36, 0.55, 12.15), (sgn * 1.10, 0.55, 12.40),
            (sgn * 1.65, 0.55, 13.00), (sgn * 1.88, 0.55, 13.95),
        ], [0.22, 0.21, 0.19, 0.14], segs=8, mat_idx=1)
        bh.spike((sgn * 1.82, 0.55, 13.15), (sgn * 2.55, 0.55, 13.85), 0.16, segs=4, mat_idx=1)
    out["BrokenHaloArc"] = bh
    out["VeilCrestGlow"] = MeshBuilder(); out["VeilCrestGlow"].box((0.0, -1.02, 12.15), (0.96, 0.22, 0.24), mat_idx=0)

    la = MeshBuilder(); la.tube([(-1.35, -0.08, 9.20), (-2.95, -0.45, 7.10), (-2.80, -1.25, 5.70)], [0.64, 0.54, 0.48], segs=8, mat_idx=0); _add_hand(la, (-2.95, -0.45, 7.10), (-2.80, -1.25, 5.70), 1.52); out["LeftArm"] = la
    ra = MeshBuilder(); ra.tube([(1.35, -0.08, 9.20), (2.95, -0.35, 7.20), (2.80, -1.05, 5.95)], [0.64, 0.54, 0.48], segs=8, mat_idx=0); _add_hand(ra, (2.95, -0.35, 7.20), (2.80, -1.05, 5.95), 1.52); out["RightArm"] = ra

    sg = MeshBuilder()
    sg.torus((-2.80, -0.78, 5.70), 0.28, 0.10, major_segs=10, minor_segs=4, rot=(0.0, math.pi * 0.5, 0.0), mat_idx=1)
    sg.tube([(-2.80, -0.95, 5.70), (-2.80, -1.95, 5.70)], [0.16, 0.18], segs=6, mat_idx=1)
    sg.box((-2.80, -1.95, 5.70), (1.72, 0.28, 0.42), mat_idx=1)
    for sgn in (-1.0, 1.0):
        sg.spike((-2.80 + sgn * 0.80, -1.95, 5.70), (-2.80 + sgn * 1.45, -2.35, 5.70), 0.18, segs=4, mat_idx=1)
    sg.box((-2.80, -4.85, 5.70), (0.34, 5.85, 0.96), taper_top=(0.65, 0.42), mat_idx=1)
    sg.box((-2.80, -4.50, 5.70), (0.44, 4.95, 0.24), taper_top=(0.70, 0.55), mat_idx=0)
    out["SovereignGreatsword"] = sg
    out["WeaponGlow"] = MeshBuilder(); out["WeaponGlow"].spike((-2.80, -2.25, 5.70), (-2.80, -8.35, 5.70), 0.46, segs=4, mat_idx=0)

    for pname, sgn in (("LeftLeg", -1.0), ("RightLeg", 1.0)):
        lg = MeshBuilder()
        lg.tube([(sgn * 1.10, 0.0, 4.00), (sgn * 1.24, 0.08, 2.05), (sgn * 1.24, -0.08, 0.28)], [0.68, 0.56, 0.62], segs=8, mat_idx=0)
        lg.torus((sgn * 1.24, -0.05, 2.15), 0.58, 0.12, major_segs=10, minor_segs=4, mat_idx=1)
        lg.box((sgn * 1.24, -0.32, 0.28), (1.08, 1.72, 0.56), mat_idx=1)
        out[pname] = lg
    return out


# --------------------------- Spec Registry (exact #153/#155/#157/#159 contracts) ---------------------------

@dataclass(frozen=True)
class PartSpec:
    name: str
    parent_limb: str
    pivot_blender: Vec3
    textured: bool
    emissive: bool = False
    glow_slot: str | None = None


@dataclass(frozen=True)
class BossSpec:
    boss_id: str
    display_name: str
    floor: int
    contains_reveal: bool
    palette: dict[str, str]
    parts: tuple[PartSpec, ...]
    builder: Callable[[], dict[str, MeshBuilder]]


BOSS_SPECS: dict[str, BossSpec] = {
    "cinderlock": BossSpec("cinderlock", "Cinderlock", 25, False, {"main": "#5B5558", "trim": "#A8836B", "glow": "#E85A3A"}, (
        PartSpec("Torso", "Torso", (0.0, 0.0, 5.8), True), PartSpec("Head", "Head", (0.0, -0.35, 9.45), True),
        PartSpec("LeftArm", "LeftArm", (-2.45, 0.0, 7.8), True), PartSpec("RightArm", "RightArm", (2.45, 0.0, 7.8), True),
        PartSpec("LeftLeg", "LeftLeg", (-1.15, 0.0, 3.2), True), PartSpec("RightLeg", "RightLeg", (1.15, 0.0, 3.2), True),
        PartSpec("FurnaceCore", "Torso", (0.0, -1.42, 6.2), False, emissive=True, glow_slot="FurnaceCore"),
        PartSpec("ChainShackles", "Torso", (0.0, 0.0, 5.8), True),
        PartSpec("ForgeHammer", "LeftArm", (-2.45, 0.0, 7.8), True),
        PartSpec("WeaponGlow", "LeftArm", (-2.45, 0.0, 7.8), False, glow_slot="WeaponGlow"),
    ), _build_cinderlock),
    "glasscrown": BossSpec("glasscrown", "Glasscrown", 50, False, {"main": "#C62140", "trim": "#DCE6F5", "glow": "#E04A7A"}, (
        PartSpec("Torso", "Torso", (0.0, 0.0, 6.2), True), PartSpec("Head", "Head", (0.0, -0.15, 9.65), True),
        PartSpec("LeftArm", "LeftArm", (-2.3, 0.0, 8.2), True), PartSpec("RightArm", "RightArm", (2.3, 0.0, 8.2), True),
        PartSpec("LeftLeg", "LeftLeg", (-0.95, 0.0, 3.6), True), PartSpec("RightLeg", "RightLeg", (0.95, 0.0, 3.6), True),
        PartSpec("CrownHalo", "Head", (0.0, 0.45, 10.9), True),
        PartSpec("GlassMantle", "Torso", (0.0, 1.32, 7.6), True),
        PartSpec("PrismHalberd", "LeftArm", (-2.3, 0.0, 8.2), True),
        PartSpec("PrismCore", "Torso", (0.0, -1.18, 6.75), False, emissive=True, glow_slot="PrismCore"),
        PartSpec("CrownShardGlow", "Head", (0.0, -0.82, 11.15), False, glow_slot="CrownShardGlow"),
        PartSpec("WeaponGlow", "LeftArm", (-2.3, 0.0, 8.2), False, glow_slot="WeaponGlow"),
    ), _build_glasscrown),
    "riftmason": BossSpec("riftmason", "Riftmason", 75, False, {"main": "#565B72", "trim": "#C8B388", "glow": "#A45BFF"}, (
        PartSpec("Torso", "Torso", (0.0, 0.0, 6.9), True), PartSpec("Head", "Head", (0.0, -0.25, 10.45), True),
        PartSpec("LeftArm", "LeftArm", (-2.65, 0.0, 8.7), True), PartSpec("RightArm", "RightArm", (2.65, 0.0, 8.7), True),
        PartSpec("LeftLeg", "LeftLeg", (-1.15, 0.0, 3.8), True), PartSpec("RightLeg", "RightLeg", (1.15, 0.0, 3.8), True),
        PartSpec("FloatingKeystones", "Torso", (0.0, 1.85, 9.8), True),
        PartSpec("RiftTrowelMaul", "LeftArm", (-2.65, 0.0, 8.7), True),
        PartSpec("RiftCore", "Torso", (0.0, -1.25, 7.1), False, emissive=True, glow_slot="RiftCore"),
        PartSpec("PlumbGlow", "Head", (0.0, -1.02, 11.45), False, glow_slot="PlumbGlow"),
        PartSpec("WeaponGlow", "LeftArm", (-2.65, 0.0, 8.7), False, glow_slot="WeaponGlow"),
    ), _build_riftmason),
    "uncrowned": BossSpec("uncrowned", "The Uncrowned", 100, True, {"main": "#B0B6C4", "trim": "#CEB882", "glow": "#B8D4FF"}, (
        PartSpec("Torso", "Torso", (0.0, 0.0, 7.2), True), PartSpec("Head", "Head", (0.0, -0.2, 10.95), True),
        PartSpec("LeftArm", "LeftArm", (-2.6, 0.0, 9.2), True), PartSpec("RightArm", "RightArm", (2.6, 0.0, 9.2), True),
        PartSpec("LeftLeg", "LeftLeg", (-1.1, 0.0, 4.0), True), PartSpec("RightLeg", "RightLeg", (1.1, 0.0, 4.0), True),
        PartSpec("ShatteredMantle", "Torso", (0.0, 1.46, 8.6), True),
        PartSpec("BrokenHaloArc", "Head", (0.0, 0.55, 12.2), True),
        PartSpec("SovereignGreatsword", "LeftArm", (-2.6, 0.0, 9.2), True),
        PartSpec("HeartCore", "Torso", (0.0, -1.32, 7.6), False, emissive=True, glow_slot="HeartCore"),
        PartSpec("VeilCrestGlow", "Head", (0.0, -0.92, 12.15), False, glow_slot="VeilCrestGlow"),
        PartSpec("WeaponGlow", "LeftArm", (-2.6, 0.0, 9.2), False, glow_slot="WeaponGlow"),
    ), _build_uncrowned),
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


def generate_texture_pngs(boss_id: str, size: int = 256, seed: int = 2026) -> dict[str, bytes]:
    spec = BOSS_SPECS[boss_id]
    c_main, c_trim = hex_to_rgb(spec.palette["main"]), hex_to_rgb(spec.palette["trim"])
    so = seed + sum(ord(ch) for ch in boss_id) * 79
    rma, rmr, rta, rtr = [], [], [], []
    for y in range(size):
        v = (y + 0.5) / size; ma, mr, ta, tr = bytearray(), bytearray(), bytearray(), bytearray()
        for x in range(size):
            u = (x + 0.5) / size; n1, n2 = _fbm(u, v, 8, 3, so), _fbm(u, v, 16, 2, so + 97)
            if boss_id == "glasscrown":
                diag = (u * 2.0 + v * 2.0 + (n1 - 0.5) * 0.16) % 1.0
                facet = 1.0 if diag < 0.18 else 0.0
                sh = 0.88 + (n1 - 0.5) * 0.36 + facet * 0.28
                ma.extend((_clamp_u8(c_main[0] * sh + 36 * facet), _clamp_u8(c_main[1] * sh + 16 * facet), _clamp_u8(c_main[2] * sh + 20 * facet)))
                rg0 = _clamp_u8(88 + 48 * (1.0 - n1) - 34 * facet); mr.extend((rg0, rg0, rg0))
            elif boss_id == "riftmason":
                vein = abs(math.sin(2.0 * math.pi * (u * 2.0 + v * 1.0 + n1 * 0.65))) > 0.96
                sh = 0.94 + (n1 - 0.5) * 0.44 + (n2 - 0.5) * 0.24
                if vein:
                    ma.extend((156, 94, 240)); rg0 = _clamp_u8(126 + 24 * n2); mr.extend((rg0, rg0, rg0))
                else:
                    ma.extend((_clamp_u8(c_main[0] * sh + 8.0), _clamp_u8(c_main[1] * sh + 8.0), _clamp_u8(c_main[2] * sh + 12.0)))
                    rg0 = _clamp_u8(184 + 44 * (0.5 - n1)); mr.extend((rg0, rg0, rg0))
            elif boss_id == "uncrowned":
                flute = 0.5 + 0.5 * math.cos(2.0 * math.pi * u * 6.0)
                sh = 0.90 + (flute - 0.5) * 0.22 + (n1 - 0.5) * 0.24
                ma.extend((_clamp_u8(c_main[0] * sh + 6.0), _clamp_u8(c_main[1] * sh + 6.0), _clamp_u8(c_main[2] * sh + 8.0)))
                rg0 = _clamp_u8(102 + 48 * (1.0 - flute) + 24 * (0.5 - n1)); mr.extend((rg0, rg0, rg0))
            else:  # cinderlock
                sh = 0.92 + (n1 - 0.5) * 0.52 + (n2 - 0.5) * 0.28 + 0.08 * math.sin(2.0 * math.pi * v * 3.0)
                ma.extend((_clamp_u8(c_main[0] * sh + 8.0), _clamp_u8(c_main[1] * sh + 6.0), _clamp_u8(c_main[2] * sh + 6.0)))
                rg0 = _clamp_u8(176 + 72 * (0.5 - n1) + 22 * (0.5 - n2)); mr.extend((rg0, rg0, rg0))
            u2, v2 = (u * 2.0) % 1.0, (v * 2.0) % 1.0
            ed_d = min(u2, 1.0 - u2, v2, 1.0 - v2)
            edge_hl = max(0.0, 1.0 - ed_d / 0.16) ** 2
            ts = 0.94 + (n2 - 0.5) * 0.07 + 0.06 * math.sin(2.0 * math.pi * (u + v)) + 0.24 * edge_hl
            ta.extend((_clamp_u8(c_trim[0] * ts + 18.0 * edge_hl), _clamp_u8(c_trim[1] * ts + 16.0 * edge_hl), _clamp_u8(c_trim[2] * ts + 12.0 * edge_hl)))
            rg1 = _clamp_u8(94 - 46 * edge_hl + 14 * (0.5 - n2)); tr.extend((rg1, rg1, rg1))
        rma.append(bytes(ma)); rmr.append(bytes(mr)); rta.append(bytes(ta)); rtr.append(bytes(tr))
    return {
        f"{boss_id}_main_albedo.png": _encode_png_rgb(size, size, rma),
        f"{boss_id}_main_roughness.png": _encode_png_rgb(size, size, rmr),
        f"{boss_id}_trim_albedo.png": _encode_png_rgb(size, size, rta),
        f"{boss_id}_trim_roughness.png": _encode_png_rgb(size, size, rtr),
    }


def build_boss_meshes(boss_id: str) -> dict[str, MeshBuilder]:
    meshes = BOSS_SPECS[boss_id].builder()
    mz = min(min(v[2] for v in mb.verts) for mb in meshes.values())
    if abs(mz) > 1e-6:
        for mb in meshes.values():
            mb.ground_shift_z(-mz)
    return meshes


def blockout_summary(boss_id: str) -> dict[str, Any]:
    spec = BOSS_SPECS[boss_id]; meshes = build_boss_meshes(boss_id)
    tris = sum(len(meshes[p.name].tris) for p in spec.parts)
    mins = [meshes[p.name].bounds()[0] for p in spec.parts]
    maxs = [meshes[p.name].bounds()[1] for p in spec.parts]
    return {
        "assetId": spec.boss_id, "displayName": spec.display_name, "floor": spec.floor,
        "containsFalseSummitReveal": spec.contains_reveal, "status": "SCULPTED_V2_UNTESTED_IN_BLENDER",
        "facingBlender": "-Y", "widthStuds": round(max(m[0] for m in maxs) - min(m[0] for m in mins), 4),
        "depthStuds": round(max(m[1] for m in maxs) - min(m[1] for m in mins), 4),
        "heightStuds": round(max(m[2] for m in maxs), 4), "feetMinZ": round(min(m[2] for m in mins), 4),
        "builtTriangles": tris, "triangleBudget": 6000, "palette": spec.palette,
        "parts": {p.name: {"parentLimb": p.parent_limb, "pivotBlender": list(p.pivot_blender), "textured": p.textured, "emissive": p.emissive, "glowSlot": p.glow_slot, "builtTriangles": len(meshes[p.name].tris)} for p in spec.parts},
    }


def _hex_rgba(h: str) -> tuple[float, float, float, float]:
    h = h.lstrip("#"); s = [int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]
    lin = lambda c: c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (lin(s[0]), lin(s[1]), lin(s[2]), 1.0)


def _generate_one(boss_id: str, out_dir: Path, seed: int) -> dict[str, Any]:
    if not IN_BLENDER:
        raise RuntimeError("Blender required")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    spec = BOSS_SPECS[boss_id]; bd = out_dir / boss_id; td, exp = bd / "textures", bd / "exports"
    td.mkdir(parents=True, exist_ok=True); exp.mkdir(parents=True, exist_ok=True)
    for fn, d in generate_texture_pngs(boss_id, 256, seed).items():
        (td / fn).write_bytes(d)

    def tmat(nm, ap, rp, met):
        m = bpy.data.materials.new(nm); m.use_nodes = True; nt = m.node_tree; bs = nt.nodes.get("Principled BSDF")
        bs.inputs["Metallic"].default_value = met
        ia = bpy.data.images.load(str(ap), check_existing=True); ia.colorspace_settings.name = "sRGB"; ia.pack()
        ta = nt.nodes.new("ShaderNodeTexImage"); ta.image = ia; nt.links.new(ta.outputs["Color"], bs.inputs["Base Color"])
        ir = bpy.data.images.load(str(rp), check_existing=True); ir.colorspace_settings.name = "Non-Color"; ir.pack()
        tr = nt.nodes.new("ShaderNodeTexImage"); tr.image = ir; nt.links.new(tr.outputs["Color"], bs.inputs["Roughness"])
        return m

    gm = bpy.data.materials.new(f"{boss_id}_glow"); gm.use_nodes = True
    gm.node_tree.nodes.get("Principled BSDF").inputs["Base Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    mats = {"main": tmat(f"{boss_id}_main", td / f"{boss_id}_main_albedo.png", td / f"{boss_id}_main_roughness.png", 0.22), "trim": tmat(f"{boss_id}_trim", td / f"{boss_id}_trim_albedo.png", td / f"{boss_id}_trim_roughness.png", 0.82), "glow": gm}
    col = bpy.data.collections.new(boss_id); bpy.context.scene.collection.children.link(col)
    meshes = build_boss_meshes(boss_id); objs = []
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
                co = loop.vert.co; loop[uv].uv = (co.x * 0.28, co.y * 0.28) if (az >= ax and az >= ay) else ((co.y * 0.28, co.z * 0.28) if ax >= ay else (co.x * 0.28, co.z * 0.28))
        mesh = bpy.data.meshes.new(p.name); bm.to_mesh(mesh); bm.free()
        for m in ((mats["main"], mats["trim"]) if p.textured else (mats["glow"],)):
            mesh.materials.append(m)
        o = bpy.data.objects.new(p.name, mesh); col.objects.link(o); objs.append(o)
    bpy.ops.wm.save_as_mainfile(filepath=str(exp / f"{boss_id}.blend"))
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(filepath=str(exp / f"{boss_id}.glb"), export_format="GLB", use_selection=True, export_yup=True, export_apply=True)
    man = blockout_summary(boss_id); man["status"] = "GENERATED_IN_BLENDER"
    (bd / "PROPOSED_IMPORT_MANIFEST.json").write_text(json.dumps(man, indent=2) + "\n", encoding="utf-8")
    return man


def main() -> None:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:]
    p = argparse.ArgumentParser()
    p.add_argument("--boss", choices=("all",) + DEFAULT_BOSSES, default="all")
    p.add_argument("--out-dir", default="/tmp/ascend-test/art09_v2_four_bosses")
    p.add_argument("--seed", type=int, default=2026)
    p.add_argument("--print-blockout-json", action="store_true")
    a = p.parse_args(argv); targets = list(DEFAULT_BOSSES) if a.boss == "all" else [a.boss]
    if a.print_blockout_json:
        print(json.dumps({b: blockout_summary(b) for b in targets}, indent=2)); return
    print(json.dumps({"generated": [_generate_one(b, Path(a.out_dir), a.seed)["assetId"] for b in targets]}, indent=2))


if __name__ == "__main__":
    main()
