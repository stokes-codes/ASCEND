"""ART-07 V2 Group 3 — Crimson Abyss (F26-F50) 7 Sculpted Monsters.

Applies ALL 3 lessons from Claude's real Blender 5.3.1 review (#8227523837) from line 1:
  - ZERO pointed hoods: 7 completely distinct head silhouettes (Venetian half-mirror mask + crest,
    split-prism crown, wide circular mourning dish-hat, square stained-glass casket helm,
    bifurcated tuning-fork resonance head, barred glazier's cage-visor, broken-glass sunburst diadem).
  - ZERO repeated square chest gems: diagonal sash, vertical needle, collarbone pendant,
    horizontal mirror bar, crescent throat-chime, jagged crack, gothic lancet.
  - 7 unmistakably different postures/bends built directly into the torso & staggered feet!

Preserves 100% exact #165/#166 part names, parent maps, pivots & weld identities, <= 3,500 exact tris
even for Elite glass_tribune, outward winding (0 inside-out, 0 degens), feetMinZ == 0.0, facing -Y,
untextured #FFFFFF strike glows, and seamless readable 256x256 PBR PNGs (luma >= 65, std >= 8.0, edge_diff <= 10.0).

Offline check:
    python3 assets/blender/gemini/validate_art07_v2_group3_crimson.py
    python3 assets/blender/gemini/art07_v2_group3_crimson_enemies.py --enemy all --print-blockout-json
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
    "mirror_duelist",
    "shard_lancer",
    "crimson_veil",
    "prism_aegis",
    "echo_cantor",
    "pane_shatterer",
    "glass_tribune",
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
                st.append((a0 + si, a0 + sn, b0 + sn))
                st.append((a0 + si, b0 + sn, b0 + si))
        c0 = len(sv); sv.append(_centroid(rings[0]))
        for si in range(ns):
            st.append((c0, (si + 1) % ns, si))
        c1 = len(sv); sv.append(_centroid(rings[-1]))
        b0 = (nr - 1) * ns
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


def blender_to_roblox_vec(v: Sequence[float]) -> list[float]:
    return [round(float(v[0]), 4), round(float(v[2]), 4), round(float(-v[1]), 4)]


def compute_weld_offset_roblox(mn: Sequence[float], mx: Sequence[float], piv: Sequence[float]) -> list[float]:
    return blender_to_roblox_vec([(mn[i] + mx[i]) * 0.5 - piv[i] for i in range(3)])


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def _add_hand(mb: MeshBuilder, elbow: Vec3, wrist: Vec3, scale: float = 1.0) -> None:
    """Flared silvered-mirror cuff + sculpted clenched gauntlet/hand aligned along forearm."""
    d = _vnorm(_vsub(wrist, elbow))
    up = (0.0, 0.0, 1.0) if abs(d[2]) < 0.88 else (1.0, 0.0, 0.0)
    side = _vnorm(_vcross(d, up))
    ortho = _vnorm(_vcross(side, d))
    c0 = _vsub(wrist, _vmul(d, 0.14 * scale))
    c1 = _vadd(wrist, _vmul(d, 0.04 * scale))
    # Flared mirror-trim cuff
    r0 = [_vadd(c0, _add_on_plane(side, ortho, 0.17 * scale, 0.15 * scale, 2.0 * math.pi * i / 6)) for i in range(6)]
    r1 = [_vadd(c1, _add_on_plane(side, ortho, 0.22 * scale, 0.19 * scale, 2.0 * math.pi * i / 6)) for i in range(6)]
    mb.loft([r0, r1], mat_idx=1)
    # Sculpted clenched fist/gauntlet knuckles + thumb spur
    f0 = _vadd(wrist, _vmul(d, 0.02 * scale))
    f1 = _vadd(wrist, _vmul(d, 0.26 * scale))
    f2 = _vadd(wrist, _vmul(d, 0.36 * scale))
    mb.loft([
        [_vadd(f0, _add_on_plane(side, ortho, 0.16 * scale, 0.15 * scale, 2.0 * math.pi * i / 6)) for i in range(6)],
        [_vadd(f1, _add_on_plane(side, ortho, 0.21 * scale, 0.18 * scale, 2.0 * math.pi * i / 6)) for i in range(6)],
        [_vadd(f2, _add_on_plane(side, ortho, 0.13 * scale, 0.10 * scale, 2.0 * math.pi * i / 6)) for i in range(6)],
    ], mat_idx=1)
    mb.spike(_vadd(f0, _vmul(side, 0.11 * scale)), _vadd(_vadd(f1, _vmul(side, 0.22 * scale)), _vmul(ortho, 0.06 * scale)), 0.075 * scale, segs=4, mat_idx=1)


def _add_on_plane(u: Vec3, v: Vec3, ru: float, rv: float, a: float) -> Vec3:
    return _vadd(_vmul(u, ru * math.cos(a)), _vmul(v, rv * math.sin(a)))


# --------------------------- 1. MirrorDuelist (Inverted-V Doublet, Venetian Half-Mirror Mask) ---------------------------

def _build_mirror_duelist() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    t = MeshBuilder()
    # Sharp tapered inverted-V fencer's doublet (NO barrel, NO belt ring!)
    t.loft([
        _make_ring((0.08, 0.10, 2.18), 0.34, 0.28, 6, rot=(0.0, 0.0, -0.20)),
        _make_ring((0.04, 0.0, 3.24), 0.56, 0.38, 6, rot=(0.14, 0.0, -0.18)),
        _make_ring((-0.06, -0.16, 4.46), 0.94, 0.52, 6, rot=(0.20, 0.0, -0.14)),
        _make_ring((-0.10, -0.22, 5.26), 0.80, 0.44, 6, rot=(0.22, 0.0, -0.12)),
    ], mat_idx=0)
    # Asymmetric flared peplum coattails + crisp V-lapel mirror trim
    t.loft([_make_ring((-0.24, 0.22, 2.32), 0.56, 0.20, 6, rot=(0.22, 0.0, -0.28)), _make_ring((-0.44, 0.54, 1.32), 0.72, 0.10, 6, rot=(0.26, 0.0, -0.32))], mat_idx=0)
    t.loft([_make_ring((0.36, 0.26, 2.28), 0.38, 0.16, 5, rot=(0.20, 0.0, 0.24)), _make_ring((0.52, 0.52, 1.48), 0.28, 0.08, 5, rot=(0.24, 0.0, 0.26))], mat_idx=1)
    for sgn in (-1.0, 1.0):
        t.box((sgn * 0.44, -0.58, 4.54), (0.16, 0.14, 1.18), rot=(0.20, sgn * -0.44, 0.0), mat_idx=1)
    t.box((-0.10, -0.22, 5.18), (1.06, 0.62, 0.18), rot=(0.22, 0.0, -0.12), mat_idx=1)
    # Sculpted silvered-mirror shoulder clasp & high fencing collar
    t.torus((-0.10, -0.24, 5.30), 0.46, 0.075, major_segs=8, minor_segs=4, rot=(0.22, 0.0, 0.0), mat_idx=1)
    for sgn in (-1.0, 1.0):
        t.spike((sgn * 0.56, -0.14, 4.92), (sgn * 1.04, -0.10, 5.42), 0.15, segs=4, mat_idx=1)
    out["Torso"] = t

    # Asymmetric billowing half-cape mirror mantle over right shoulder w/ glass brooch clasp + facet ribs
    mm = MeshBuilder()
    for off, ln in ((-0.82, 2.65), (-0.34, 3.05), (0.14, 2.45)):
        mm.loft([
            _make_ring((off, 0.68, 4.92), 0.26, 0.06, 5, rot=(0.0, 0.0, 0.18)),
            _make_ring((off - 0.18, 1.02, 4.92 - ln * 0.55), 0.30, 0.055, 5, rot=(0.0, 0.0, 0.22)),
            _make_ring((off - 0.34, 1.24, 4.92 - ln), 0.14, 0.04, 5, rot=(0.0, 0.0, 0.26)),
        ], mat_idx=1)
        mm.spike((off - 0.26, 1.14, 4.92 - ln * 0.85), (off - 0.42, 1.38, 4.92 - ln - 0.38), 0.09, segs=4, mat_idx=1)
    mm.spike((-0.56, 0.62, 5.12), (-1.18, 0.88, 6.08), 0.18, segs=4, mat_idx=1)
    mm.torus((-0.34, 0.68, 4.96), 0.34, 0.065, major_segs=8, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.18), mat_idx=1)
    out["MirrorMantle"] = mm

    # Chest: diagonal rose-crimson mirror sash strip
    ch = MeshBuilder()
    ch.box((0.0, -0.64, 4.10), (0.18, 0.16, 1.08), rot=(0.18, 0.46, 0.0), mat_idx=0)
    out["Chest"] = ch

    # Head: ASYMMETRIC VENETIAN HALF-MIRROR MASK + tall swept crest plume
    hd = MeshBuilder()
    hd.loft([_make_ring((-0.10, -0.22, 5.34), 0.36, 0.38, 8), _make_ring((-0.10, -0.24, 5.82), 0.44, 0.44, 8), _make_ring((-0.10, -0.20, 6.26), 0.34, 0.36, 8)], mat_idx=0)
    hd.box((-0.26, -0.62, 5.80), (0.40, 0.16, 0.82), rot=(0.0, -0.14, 0.0), taper_top=(0.74, 0.86), mat_idx=1)
    hd.spike((-0.46, -0.62, 6.18), (-0.64, -0.58, 6.72), 0.11, segs=4, mat_idx=1)
    hd.tube([(-0.10, -0.22, 6.22), (-0.12, 0.22, 6.84), (-0.14, 0.94, 6.96), (-0.16, 1.24, 6.46)], [0.16, 0.22, 0.14, 0.05], segs=6, mat_idx=1)
    out["Head"] = hd

    # Solidly socketed LeftArm & RightArm w/ crystal pauldrons + cuffed gauntlets!
    la = MeshBuilder()
    la.loft([_make_ring((-0.78, -0.18, 5.14), 0.44, 0.38, 6), _make_ring((-1.16, -0.18, 4.82), 0.48, 0.42, 6)], mat_idx=1)
    la.spike((-1.18, -0.18, 5.06), (-1.56, -0.12, 5.76), 0.16, segs=4, mat_idx=1)
    la.tube([(-0.56, -0.18, 4.92), (-1.18, -0.62, 4.18), (-1.20, -1.24, 3.88)], [0.26, 0.20, 0.17], segs=6, mat_idx=0)
    _add_hand(la, (-1.18, -0.62, 4.18), (-1.20, -1.24, 3.88), scale=1.0)
    out["LeftArm"] = la

    ra = MeshBuilder()
    ra.loft([_make_ring((0.68, -0.10, 5.10), 0.36, 0.34, 6), _make_ring((1.06, -0.02, 4.86), 0.38, 0.34, 6)], mat_idx=1)
    ra.tube([(0.44, -0.10, 4.94), (1.36, 0.30, 4.38), (1.58, 0.84, 4.82)], [0.26, 0.18, 0.15], segs=6, mat_idx=0)
    _add_hand(ra, (1.36, 0.30, 4.38), (1.58, 0.84, 4.82), scale=0.95)
    out["RightArm"] = ra

    mb = MeshBuilder()
    mb.torus((-1.20, -1.48, 3.88), 0.40, 0.08, major_segs=10, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    # Ornate swept fencing basket quillions + diamond glass fuller ribs
    for sgn in (-1.0, 1.0):
        mb.tube([(-1.20, -1.48, 3.88), (-1.20 + sgn * 0.46, -1.66, 3.88 + sgn * 0.16), (-1.20 + sgn * 0.24, -1.18, 3.88 + sgn * 0.08)], [0.06, 0.055, 0.045], segs=5, mat_idx=1)
    mb.tube([(-1.20, -1.16, 3.88), (-1.20, -1.60, 3.88)], [0.09, 0.10], segs=5, mat_idx=1)
    mb.box((-1.20, -2.98, 3.88), (0.14, 2.86, 0.32), taper_top=(0.65, 0.42), mat_idx=1)
    mb.spike((-1.20, -1.52, 4.18), (-1.20, -1.94, 4.54), 0.09, segs=4, mat_idx=1)
    out["MirrorBlade"] = mb

    bg = MeshBuilder()
    bg.spike((-1.20, -1.62, 3.88), (-1.20, -4.68, 3.88), 0.19, segs=4, mat_idx=0)
    out["BladeGlow"] = bg

    ll = MeshBuilder(); ll.tube([(-0.34, -0.18, 2.14), (-0.54, -0.68, 1.06), (-0.54, -0.94, 0.14)], [0.26, 0.22, 0.24], segs=6, mat_idx=0)
    ll.box((-0.54, -1.12, 0.14), (0.42, 0.78, 0.28), mat_idx=1); out["LeftLeg"] = ll
    rl = MeshBuilder(); rl.tube([(0.34, 0.22, 2.14), (0.58, 0.62, 1.08), (0.60, 0.92, 0.14)], [0.26, 0.22, 0.24], segs=6, mat_idx=0)
    rl.box((0.60, 0.76, 0.14), (0.42, 0.78, 0.28), mat_idx=1); out["RightLeg"] = rl
    return out


# --------------------------- 2. ShardLancer (Overlapping Diamond Shard-Plates, Split-Prism Crown) ---------------------------

def _build_shard_lancer() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    t = MeshBuilder()
    # Sleek tapered inner cuirass (NO smooth barrel, NO belt ring!)
    t.loft([
        _make_ring((0.0, 0.18, 1.72), 0.46, 0.34, 6),
        _make_ring((0.0, 0.0, 3.04), 0.54, 0.38, 6, rot=(0.18, 0.0, 0.0)),
        _make_ring((0.0, -0.24, 4.34), 0.84, 0.52, 6, rot=(0.24, 0.0, 0.0)),
        _make_ring((0.0, -0.34, 5.10), 0.68, 0.44, 6, rot=(0.26, 0.0, 0.0)),
    ], mat_idx=0)
    # Overlapping asymmetric sharp diamond glass shard-plates across torso & collarbone
    for sx, sz, ry, sc in ((-0.52, 4.24, -0.38, 1.0), (0.42, 3.92, 0.44, 0.9), (-0.34, 3.16, -0.28, 0.85), (0.48, 2.86, 0.36, 0.95)):
        t.box((sx, -0.44, sz), (0.64 * sc, 0.22, 1.06 * sc), rot=(0.22, ry, 0.12 * sx), taper_top=(0.35, 0.70), mat_idx=1)
    # Angled crystal collarbone gorget shards
    t.spike((-0.68, -0.28, 4.92), (-1.12, -0.36, 5.66), 0.20, segs=4, mat_idx=1)
    t.spike((0.68, -0.28, 4.92), (1.02, -0.34, 5.44), 0.17, segs=4, mat_idx=1)
    for sx in (-0.54, 0.54):
        t.spike((sx, 0.08, 2.18), (sx * 1.48, 0.34, 1.08), 0.18, segs=4, mat_idx=1)
    out["Torso"] = t

    ph = MeshBuilder()
    ph.torus((0.0, 0.92, 5.44), 1.18, 0.11, major_segs=12, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    for k in range(5):
        a = math.pi * 0.15 + k * math.pi * 0.175
        ph.spike((1.16 * math.cos(a), 0.92, 5.44 + 1.16 * math.sin(a)), (2.06 * math.cos(a), 0.92, 5.44 + 2.06 * math.sin(a)), 0.14, segs=4, mat_idx=1)
    ph.chain((-1.10, 0.92, 5.10), (-1.24, 0.94, 3.24), links=3, width=0.16, tube_r=0.032, mat_idx=1)
    ph.chain((1.10, 0.92, 5.10), (1.24, 0.94, 3.24), links=3, width=0.16, tube_r=0.032, mat_idx=1)
    out["PrismHalo"] = ph

    hg = MeshBuilder()
    for sx, sz in ((-0.88, 5.92), (0.0, 6.72), (0.88, 5.92)):
        hg.spike((sx, 0.92, sz - 0.16), (sx * 1.32, 0.92, sz + 0.58), 0.15, segs=4, mat_idx=0)
    out["HaloGlow"] = hg

    ch = MeshBuilder(); ch.box((0.0, -0.76, 3.96), (0.14, 0.18, 0.94), rot=(0.24, 0.0, 0.0), mat_idx=0); out["Chest"] = ch

    hd = MeshBuilder()
    hd.loft([_make_ring((0.0, -0.34, 5.18), 0.36, 0.38, 6), _make_ring((0.0, -0.36, 5.84), 0.42, 0.44, 6)], mat_idx=0)
    for sgn in (-1.0, 1.0):
        hd.spike((sgn * 0.28, -0.34, 5.84), (sgn * 0.52, -0.30, 7.08), 0.19, segs=4, mat_idx=1)
    hd.box((0.0, -0.78, 5.56), (0.20, 0.18, 0.72), mat_idx=1)
    out["Head"] = hd

    # Solidly socketed arms + cuffed gauntlets!
    la = MeshBuilder()
    la.tube([(-0.46, -0.26, 4.92), (-1.22, -0.56, 4.02), (-1.18, -1.04, 3.52)], [0.27, 0.21, 0.19], segs=6, mat_idx=0)
    la.spike((-0.92, -0.26, 5.04), (-1.42, -0.22, 5.54), 0.18, segs=4, mat_idx=1)
    _add_hand(la, (-1.22, -0.56, 4.02), (-1.18, -1.04, 3.52), scale=1.0)
    out["LeftArm"] = la

    ra = MeshBuilder()
    ra.tube([(0.46, -0.24, 4.92), (1.20, -0.52, 4.08), (1.16, -0.96, 3.66)], [0.27, 0.21, 0.19], segs=6, mat_idx=0)
    ra.spike((0.92, -0.24, 5.04), (1.42, -0.20, 5.54), 0.18, segs=4, mat_idx=1)
    _add_hand(ra, (1.20, -0.52, 4.08), (1.16, -0.96, 3.66), scale=1.0)
    out["RightArm"] = ra

    rl_w = MeshBuilder()
    rl_w.tube([(-1.18, 0.86, 3.52), (-1.18, -1.48, 3.52), (-1.18, -3.56, 3.52)], [0.09, 0.09, 0.11], segs=6, mat_idx=1)
    rl_w.torus((-1.18, -3.22, 3.52), 0.34, 0.06, major_segs=8, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    rl_w.spike((-1.18, -3.18, 3.52), (-1.18, -3.68, 4.18), 0.11, segs=4, mat_idx=1)
    rl_w.spike((-1.18, -3.18, 3.52), (-1.18, -3.68, 2.86), 0.11, segs=4, mat_idx=1)
    out["RefractionLance"] = rl_w

    lg_w = MeshBuilder()
    lg_w.spike((-1.18, -3.44, 3.52), (-1.18, -4.96, 3.52), 0.26, segs=4, mat_idx=0)
    out["LanceGlow"] = lg_w

    for pname, sgn, dy in (("LeftLeg", -1.0, -0.46), ("RightLeg", 1.0, 0.44)):
        lg = MeshBuilder()
        lg.tube([(sgn * 0.36, dy * 0.35, 1.74), (sgn * 0.44, dy * 0.8, 0.94), (sgn * 0.44, dy, 0.14)], [0.26, 0.22, 0.24], segs=6, mat_idx=0)
        lg.box((sgn * 0.44, dy - 0.14, 0.14), (0.40, 0.72, 0.28), mat_idx=1); out[pname] = lg
    return out


# --------------------------- 3. CrimsonVeil (Corseted Hourglass + Sweeping Cape, Dish-Hat) ---------------------------

def _build_crimson_veil() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    t = MeshBuilder()
    # Slender corseted hourglass bodice (pinched waist r=0.32, flared hips & shoulders — NO barrel, NO belt!)
    t.loft([
        _make_ring((0.0, 0.24, 1.66), 0.68, 0.44, 8),
        _make_ring((0.0, 0.08, 2.52), 0.32, 0.28, 8, rot=(0.20, 0.0, 0.0)),
        _make_ring((0.0, -0.26, 3.74), 0.72, 0.44, 8, rot=(0.32, 0.0, 0.0)),
        _make_ring((0.0, -0.48, 4.48), 0.66, 0.40, 8, rot=(0.38, 0.0, 0.0)),
    ], mat_idx=0)
    # Front-split sweeping mirror shoulder cape draping outward
    for sgn in (-1.0, 1.0):
        t.loft([
            _make_ring((sgn * 0.56, -0.26, 4.42), 0.30, 0.14, 5, rot=(0.30, 0.0, sgn * 0.22)),
            _make_ring((sgn * 0.76, 0.26, 3.22), 0.34, 0.10, 5, rot=(0.22, 0.0, sgn * 0.28)),
            _make_ring((sgn * 0.90, 0.74, 1.88), 0.18, 0.06, 5, rot=(0.14, 0.0, sgn * 0.34)),
        ], mat_idx=1)
    # Corset diamond stay lines
    for sgn in (-1.0, 1.0):
        t.spike((sgn * 0.20, -0.24, 2.56), (sgn * 0.46, -0.58, 3.92), 0.08, segs=4, mat_idx=1)
    out["Torso"] = t

    vr = MeshBuilder()
    for ox, ln in ((-0.54, 2.6), (0.0, 3.1), (0.54, 2.5)):
        vr.loft([
            _make_ring((ox, 0.68, 3.82), 0.18, 0.04, 4),
            _make_ring((ox * 1.35, 1.46, 3.82 - ln * 0.5), 0.22, 0.035, 4),
            _make_ring((ox * 1.55, 2.02, 3.82 - ln), 0.09, 0.028, 4),
        ], mat_idx=1)
    vr.chain((-0.44, 0.66, 3.74), (-0.58, 1.12, 1.68), links=4, width=0.16, tube_r=0.032, mat_idx=1)
    vr.chain((0.44, 0.66, 3.74), (0.58, 1.12, 1.68), links=4, width=0.16, tube_r=0.032, mat_idx=1)
    out["VeilRibbons"] = vr

    ch = MeshBuilder(); ch.torus((0.0, -0.74, 4.24), 0.20, 0.065, major_segs=8, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=0); out["Chest"] = ch

    hd = MeshBuilder()
    hd.loft([_make_ring((0.0, -0.52, 4.54), 0.32, 0.32, 8), _make_ring((0.0, -0.54, 4.98), 0.38, 0.38, 8)], mat_idx=0)
    hd.loft([_make_ring((0.0, -0.52, 5.04), 1.36, 1.36, 12, rot=(0.18, 0.0, 0.0)), _make_ring((0.0, -0.52, 5.26), 0.58, 0.58, 12, rot=(0.18, 0.0, 0.0)), _make_ring((0.0, -0.50, 5.48), 0.36, 0.36, 12, rot=(0.18, 0.0, 0.0))], mat_idx=1)
    hd.torus((0.0, -0.52, 5.04), 1.34, 0.055, major_segs=14, minor_segs=4, rot=(0.18, 0.0, 0.0), mat_idx=1)
    for k in range(6):
        a = k * math.pi / 3.0
        hd.spike((1.14 * math.cos(a), -0.52 + 1.14 * math.sin(a), 5.02), (1.18 * math.cos(a), -0.52 + 1.18 * math.sin(a), 4.44), 0.055, segs=4, mat_idx=1)
    out["Head"] = hd

    # Solidly socketed arms embedded deep inside torso shoulders + cuffed gauntlets!
    for pname, dname, gname, sgn in (("LeftArm", "LeftDagger", "LeftDaggerGlow", -1.0), ("RightArm", "RightDagger", "RightDaggerGlow", 1.0)):
        a = MeshBuilder()
        a.tube([(sgn * 0.42, -0.34, 4.30), (sgn * 1.18, -0.68, 3.52), (sgn * 1.18, -1.16, 3.08)], [0.24, 0.18, 0.15], segs=6, mat_idx=0)
        _add_hand(a, (sgn * 1.18, -0.68, 3.52), (sgn * 1.18, -1.16, 3.08), scale=0.92)
        out[pname] = a
        dg = MeshBuilder(); dg.box((sgn * 1.18, -1.20, 3.08), (0.14, 0.44, 0.20), mat_idx=1)
        dg.torus((sgn * 1.18, -1.36, 3.08), 0.18, 0.045, major_segs=8, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1); out[dname] = dg
        dgl = MeshBuilder(); dgl.spike((sgn * 1.18, -1.40, 3.08), (sgn * 1.18, -2.60, 2.74), 0.15, segs=4, mat_idx=0); out[gname] = dgl

    for pname, sgn, dy in (("LeftLeg", -1.0, -0.38), ("RightLeg", 1.0, 0.36)):
        lg = MeshBuilder()
        lg.tube([(sgn * 0.34, dy * 0.3, 1.72), (sgn * 0.50, dy * 0.85, 0.86), (sgn * 0.46, dy, 0.12)], [0.24, 0.20, 0.22], segs=6, mat_idx=0)
        lg.box((sgn * 0.46, dy - 0.14, 0.12), (0.36, 0.66, 0.24), mat_idx=1); out[pname] = lg
    return out


# --------------------------- 4. PrismAegis (Faceted Hex Breastplate + Splayed Lames, Casket Helm) ---------------------------

def _build_prism_aegis() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    t = MeshBuilder()
    # Heavy angular hexagonal faceted breastplate (6-sided, tapered waist, flared lames)
    t.loft([
        _make_ring((0.0, 0.08, 2.22), 0.84, 0.58, 6),
        _make_ring((0.0, 0.02, 3.58), 1.14, 0.72, 6),
        _make_ring((0.0, -0.04, 4.96), 1.44, 0.84, 6),
        _make_ring((0.0, -0.06, 5.72), 1.08, 0.66, 6),
    ], mat_idx=0)
    t.torus((0.0, -0.04, 5.56), 0.96, 0.16, major_segs=10, minor_segs=4, mat_idx=1)
    for sgn in (-1.0, 1.0):
        t.chain((sgn * 1.12, 0.44, 5.26), (sgn * 1.24, 0.48, 3.24), links=4, width=0.20, tube_r=0.04, mat_idx=1)
        t.spike((sgn * 1.06, -0.14, 5.42), (sgn * 1.56, -0.16, 6.22), 0.22, segs=4, mat_idx=1)
    for fx, fy, rz in ((-0.62, -0.60, 0.2), (0.62, -0.60, -0.2), (-0.62, 0.60, -0.2), (0.62, 0.60, 0.2)):
        t.box((fx, fy, 1.98), (0.60, 0.20, 1.16), rot=(-0.14 if fy < 0 else 0.14, 0.0, rz), mat_idx=1)
    out["Torso"] = t

    ch = MeshBuilder(); ch.box((0.0, -0.82, 4.28), (0.98, 0.20, 0.20), mat_idx=0); out["Chest"] = ch

    hd = MeshBuilder()
    hd.box((0.0, -0.06, 6.26), (0.96, 0.92, 1.04), mat_idx=0)
    hd.box((0.0, -0.06, 6.86), (1.12, 1.08, 0.20), mat_idx=1)
    hd.tube([(-0.56, -0.52, 6.86), (0.0, -0.52, 7.46), (0.56, -0.52, 6.86)], [0.12, 0.14, 0.12], segs=4, mat_idx=1)
    for bx in (-0.28, 0.0, 0.28):
        hd.box((bx, -0.54, 6.26), (0.08, 0.12, 0.88), mat_idx=1)
    out["Head"] = hd

    for pname, sgn in (("LeftArm", -1.0), ("RightArm", 1.0)):
        a = MeshBuilder()
        a.loft([_make_ring((sgn * 1.16, 0.0, 5.56), 0.50, 0.44, 6), _make_ring((sgn * 1.56, 0.0, 5.14), 0.58, 0.52, 6)], mat_idx=1)
        a.tube([(sgn * 0.78, 0.0, 5.18), (sgn * 1.66, -0.26, 4.28), (sgn * 1.58, -0.86, 3.68)], [0.34, 0.28, 0.26], segs=6, mat_idx=0)
        _add_hand(a, (sgn * 1.66, -0.26, 4.28), (sgn * 1.58, -0.86, 3.68), scale=1.18)
        out[pname] = a

    sh = MeshBuilder()
    sh.loft([_make_ring((1.72, -1.16, 2.02), 0.52, 0.18, 6), _make_ring((1.72, -1.16, 3.74), 1.38, 0.24, 6), _make_ring((1.72, -1.16, 5.38), 0.88, 0.20, 6)], mat_idx=1)
    sh.torus((1.72, -1.16, 3.74), 1.04, 0.10, major_segs=8, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    for k in range(6):
        a = k * math.pi / 3.0
        sh.spike((1.72 + 1.04 * math.cos(a), -1.16, 3.74 + 1.04 * math.sin(a)), (1.72 + 1.58 * math.cos(a), -1.18, 3.74 + 1.58 * math.sin(a)), 0.11, segs=4, mat_idx=1)
    out["AegisShield"] = sh
    sg = MeshBuilder(); sg.loft([_make_ring((1.72, -1.30, 2.66), 0.54, 0.14, 6), _make_ring((1.72, -1.32, 3.74), 0.92, 0.18, 6), _make_ring((1.72, -1.30, 4.82), 0.54, 0.14, 6)], mat_idx=0); out["ShieldGlow"] = sg

    fb = MeshBuilder(); fb.tube([(-1.58, -0.78, 2.98), (-1.58, -0.92, 4.62)], [0.11, 0.14], segs=6, mat_idx=1); out["FacetBaton"] = fb
    bg = MeshBuilder(); bg.spike((-1.58, -0.92, 4.56), (-1.58, -1.04, 5.66), 0.26, segs=5, mat_idx=0); out["BatonGlow"] = bg

    for pname, sgn in (("LeftLeg", -1.0), ("RightLeg", 1.0)):
        lg = MeshBuilder()
        lg.tube([(sgn * 0.56, 0.0, 2.22), (sgn * 0.66, 0.06, 1.18), (sgn * 0.66, -0.06, 0.16)], [0.36, 0.30, 0.32], segs=6, mat_idx=0)
        lg.box((sgn * 0.66, -0.22, 0.16), (0.60, 0.96, 0.32), mat_idx=1); out[pname] = lg
    return out


# --------------------------- 5. EchoCantor (OPEN-RIBBED GLASS-ORGAN RIBCAGE, Tuning-Fork Head) ---------------------------

def _build_echo_cantor() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    t = MeshBuilder()
    # Narrow flared cathedral skirt + slim central spine (NO solid barrel torso, NO belt ring!)
    t.loft([
        _make_ring((0.0, 0.06, 0.50), 0.92, 0.72, 8, mod=lambda a: 1.0 + 0.14 * math.cos(a * 4.0)),
        _make_ring((0.0, 0.02, 1.88), 0.46, 0.38, 8),
        _make_ring((0.0, 0.0, 2.48), 0.34, 0.30, 8),
    ], mat_idx=0)
    # Central slender glass spine column & upper shoulder yoke
    t.tube([(0.0, 0.04, 2.34), (0.0, 0.06, 3.62), (0.0, 0.14, 4.86)], [0.22, 0.20, 0.26], segs=6, mat_idx=0)
    t.box((0.0, 0.14, 4.78), (1.72, 0.48, 0.42), rot=(-0.18, 0.0, 0.0), taper_top=(0.82, 0.90), mat_idx=1)
    # 4 arched open glass-organ ribs framing hollow ribcage!
    for sgn in (-1.0, 1.0):
        for rz, rw in ((3.16, 0.66), (3.88, 0.80)):
            t.tube([
                (0.0, 0.16, rz),
                (sgn * rw, 0.04, rz + 0.10),
                (sgn * rw * 0.72, -0.34, rz + 0.16),
                (0.0, -0.44, rz + 0.08),
            ], [0.10, 0.12, 0.11, 0.09], segs=5, mat_idx=1)
        # Vertical outer chime pipes on skirt sides
        t.loft([_make_ring((sgn * 0.56, -0.02, 2.38), 0.10, 0.04, 4), _make_ring((sgn * 0.84, 0.04, 1.04), 0.06, 0.03, 4)], mat_idx=1)
    out["Torso"] = t

    et = MeshBuilder()
    et.tube([(-1.04, 0.88, 5.96), (-1.04, 0.88, 4.72), (0.0, 0.88, 4.20), (1.04, 0.88, 4.72), (1.04, 0.88, 5.96)], [0.14, 0.15, 0.18, 0.15, 0.14], segs=6, mat_idx=1)
    et.chain((-1.04, 0.88, 4.72), (-1.16, 0.88, 3.24), links=3, width=0.16, tube_r=0.034, mat_idx=1)
    et.chain((1.04, 0.88, 4.72), (1.16, 0.88, 3.24), links=3, width=0.16, tube_r=0.034, mat_idx=1)
    out["EchoTines"] = et
    out["LeftTineGlow"] = MeshBuilder(); out["LeftTineGlow"].spike((-1.04, 0.88, 5.88), (-1.04, 0.88, 7.12), 0.18, segs=5, mat_idx=0)
    out["RightTineGlow"] = MeshBuilder(); out["RightTineGlow"].spike((1.04, 0.88, 5.88), (1.04, 0.88, 7.12), 0.18, segs=5, mat_idx=0)

    ch = MeshBuilder(); ch.torus((0.0, -0.34, 4.62), 0.24, 0.075, major_segs=8, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=0); out["Chest"] = ch

    hd = MeshBuilder()
    hd.loft([_make_ring((0.0, 0.14, 4.98), 0.32, 0.32, 8), _make_ring((0.0, 0.18, 5.66), 0.42, 0.38, 8)], mat_idx=0)
    for sgn in (-1.0, 1.0):
        hd.tube([(sgn * 0.22, 0.18, 5.64), (sgn * 0.38, 0.18, 6.26), (sgn * 0.36, 0.18, 6.94)], [0.12, 0.11, 0.08], segs=5, mat_idx=1)
    hd.torus((0.0, 0.18, 6.18), 0.22, 0.045, major_segs=8, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
    out["Head"] = hd

    # Solidly socketed arms attached directly inside shoulder yoke + cuffed hands!
    for pname, sgn in (("LeftArm", -1.0), ("RightArm", 1.0)):
        a = MeshBuilder()
        a.tube([(sgn * 0.48, 0.14, 4.78), (sgn * 1.28, -0.18, 4.38), (sgn * 1.44, -0.58, 5.16)], [0.23, 0.18, 0.15], segs=6, mat_idx=0)
        a.spike((sgn * 0.84, 0.14, 4.92), (sgn * 1.18, 0.18, 5.48), 0.13, segs=4, mat_idx=1)
        _add_hand(a, (sgn * 1.28, -0.18, 4.38), (sgn * 1.44, -0.58, 5.16), scale=0.92)
        out[pname] = a
    for pname, sgn in (("LeftLeg", -1.0), ("RightLeg", 1.0)):
        lg = MeshBuilder(); lg.tube([(sgn * 0.32, 0.0, 1.62), (sgn * 0.34, -0.04, 0.58), (sgn * 0.34, -0.08, 0.12)], [0.18, 0.16, 0.18], segs=6, mat_idx=0)
        lg.box((sgn * 0.34, -0.18, 0.12), (0.32, 0.56, 0.24), mat_idx=1); out[pname] = lg
    return out


# --------------------------- 6. PaneShatterer (Hunched Breaker Frame + Broken Harness, Glass Maul) ---------------------------

def _build_pane_shatterer() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    t = MeshBuilder()
    t.loft([
        _make_ring((0.0, 0.30, 2.08), 0.78, 0.56, 8),
        _make_ring((0.0, 0.04, 3.28), 1.04, 0.74, 8, rot=(0.24, 0.0, 0.0)),
        _make_ring((0.0, -0.34, 4.52), 1.42, 0.88, 8, rot=(0.36, 0.0, 0.0)),
        _make_ring((0.0, -0.56, 5.26), 1.14, 0.74, 8, rot=(0.40, 0.0, 0.0)),
    ], mat_idx=0)
    # Asymmetric broken iron harness straps (NO horizontal torus belt!)
    t.box((-0.18, -0.92, 3.74), (2.28, 0.22, 0.28), rot=(0.34, 0.38, 0.0), mat_idx=1)
    t.box((0.22, -0.98, 4.38), (1.94, 0.20, 0.24), rot=(0.36, -0.32, 0.0), mat_idx=1)
    for sgn in (-1.0, 1.0):
        t.chain((sgn * 0.92, 0.42, 4.96), (sgn * 1.04, 0.52, 2.86), links=4, width=0.20, tube_r=0.044, mat_idx=1)
        t.spike((sgn * 0.96, -0.34, 5.10), (sgn * 1.48, -0.44, 5.92), 0.18, segs=4, mat_idx=1)
    out["Torso"] = t

    sr = MeshBuilder()
    for sx, sz, tx, tz in ((-0.74, 4.56, -1.24, 6.26), (0.0, 4.78, 0.0, 6.88), (0.74, 4.56, 1.24, 6.26)):
        sr.spike((sx, 0.74, sz), (tx, 1.12, tz), 0.28, segs=4, mat_idx=1)
    sr.box((0.0, 0.68, 4.66), (1.96, 0.54, 0.74), mat_idx=1)
    out["ShardRack"] = sr

    ch = MeshBuilder(); ch.box((0.28, -1.16, 4.18), (0.20, 0.18, 0.98), rot=(0.32, -0.44, 0.0), mat_idx=0); out["Chest"] = ch

    hd = MeshBuilder()
    hd.loft([_make_ring((0.0, -0.58, 5.18), 0.48, 0.46, 8), _make_ring((0.0, -0.62, 5.78), 0.54, 0.52, 8), _make_ring((0.0, -0.58, 6.18), 0.36, 0.36, 8)], mat_idx=0)
    for bx in (-0.30, -0.10, 0.10, 0.30):
        hd.box((bx, -1.14, 5.66), (0.08, 0.14, 0.74), mat_idx=1)
    hd.torus((0.0, -0.60, 5.42), 0.58, 0.085, major_segs=10, minor_segs=4, mat_idx=1)
    out["Head"] = hd

    la = MeshBuilder(); la.loft([_make_ring((-1.18, -0.34, 5.12), 0.54, 0.48, 6), _make_ring((-1.56, -0.32, 4.68), 0.66, 0.58, 6)], mat_idx=1)
    la.tube([(-0.82, -0.34, 4.72), (-1.68, -0.62, 3.68), (-1.58, -1.12, 2.94)], [0.36, 0.32, 0.30], segs=6, mat_idx=0)
    _add_hand(la, (-1.68, -0.62, 3.68), (-1.58, -1.12, 2.94), scale=1.24)
    out["LeftArm"] = la

    ra = MeshBuilder(); ra.loft([_make_ring((1.18, -0.34, 5.12), 0.54, 0.48, 6), _make_ring((1.56, -0.32, 4.68), 0.66, 0.58, 6)], mat_idx=1)
    ra.tube([(0.82, -0.34, 4.72), (1.68, -0.58, 3.68), (1.56, -1.04, 2.86)], [0.36, 0.32, 0.30], segs=6, mat_idx=0)
    _add_hand(ra, (1.68, -0.58, 3.68), (1.56, -1.04, 2.86), scale=1.24)
    out["RightArm"] = ra

    gm = MeshBuilder()
    gm.tube([(-1.58, -0.44, 3.12), (-1.58, -2.18, 2.52), (-1.58, -3.16, 2.26)], [0.12, 0.11, 0.14], segs=6, mat_idx=1)
    gm.box((-1.58, -3.28, 2.22), (1.16, 1.38, 1.56), rot=(0.24, 0.0, 0.0), taper_top=(0.86, 0.88), mat_idx=1)
    gm.torus((-1.58, -3.28, 2.22), 0.92, 0.09, major_segs=8, minor_segs=4, rot=(0.24, 0.0, 0.0), mat_idx=1)
    gm.chain((-1.58, -2.56, 2.38), (-1.58, -2.72, 1.24), links=3, width=0.18, tube_r=0.036, mat_idx=1)
    out["GlassMaul"] = gm
    mg = MeshBuilder(); mg.spike((-1.58, -3.88, 2.22), (-1.58, -4.68, 2.22), 0.44, segs=5, mat_idx=0)
    mg.spike((-2.16, -3.28, 2.22), (-2.68, -3.28, 2.22), 0.28, segs=4, mat_idx=0); out["MaulGlow"] = mg

    for pname, sgn, dy in (("LeftLeg", -1.0, -0.22), ("RightLeg", 1.0, 0.22)):
        lg = MeshBuilder(); lg.tube([(sgn * 0.54, dy * 0.3, 2.08), (sgn * 0.68, dy * 0.7, 1.12), (sgn * 0.68, dy, 0.16)], [0.38, 0.32, 0.34], segs=6, mat_idx=0)
        lg.box((sgn * 0.68, dy - 0.18, 0.16), (0.62, 0.96, 0.32), mat_idx=1); out[pname] = lg
    return out


# --------------------------- 7. GlassTribune (Elite — Imperial Stole + Wing-Buttresses, Sunburst Diadem) ---------------------------

def _build_glass_tribune() -> dict[str, MeshBuilder]:
    out: dict[str, MeshBuilder] = {}
    t = MeshBuilder()
    # Tall fluted imperial stole + narrow sculpted waist (NO solid barrel, NO belt ring!)
    t.loft([
        _make_ring((0.0, 0.08, 0.82), 1.32, 0.88, 8, mod=lambda a: 1.0 + 0.12 * math.cos(a * 4.0)),
        _make_ring((0.0, 0.04, 2.52), 0.76, 0.54, 8),
        _make_ring((0.0, 0.0, 4.18), 0.68, 0.50, 8),
        _make_ring((0.0, -0.04, 5.88), 1.28, 0.72, 8),
        _make_ring((0.0, -0.06, 6.72), 0.96, 0.56, 8),
    ], mat_idx=0)
    # Layered split imperial tabard plates front & back
    for sy in (-0.74, 0.74):
        t.box((0.0, sy, 2.86), (0.76, 0.14, 3.04), taper_top=(0.68, 0.90), mat_idx=1)
    # Cathedral shoulder wing-buttresses
    for sgn in (-1.0, 1.0):
        t.spike((sgn * 1.02, 0.12, 5.86), (sgn * 1.92, 0.38, 7.22), 0.24, segs=4, mat_idx=1)
        t.box((sgn * 0.96, -0.28, 6.08), (0.34, 0.62, 0.98), rot=(0.0, sgn * 0.28, 0.0), mat_idx=1)
    t.torus((0.0, -0.06, 6.56), 0.98, 0.14, major_segs=10, minor_segs=4, mat_idx=1)
    out["Torso"] = t

    tf = MeshBuilder()
    for fx, tz in ((-1.32, 7.68), (-0.66, 8.28), (0.0, 8.86), (0.66, 8.28), (1.32, 7.68)):
        tf.spike((fx, 1.10, 5.12), (fx * 1.14, 1.10, tz), 0.28, segs=4, mat_idx=1)
    tf.chain((-1.32, 1.10, 6.24), (-1.48, 1.10, 3.84), links=3, width=0.20, tube_r=0.04, mat_idx=1)
    tf.chain((1.32, 1.10, 6.24), (1.48, 1.10, 3.84), links=3, width=0.20, tube_r=0.04, mat_idx=1)
    out["TribuneFins"] = tf

    for gname, gx, gz in (("LeftFinGlow", -1.32, 7.68), ("CenterFinGlow", 0.0, 8.86), ("RightFinGlow", 1.32, 7.68)):
        out[gname] = MeshBuilder(); out[gname].spike((gx, 1.10, gz - 0.18), (gx * 1.16, 1.10, gz + 0.58), 0.20, segs=4, mat_idx=0)

    ch = MeshBuilder(); ch.box((0.0, -0.78, 5.02), (0.28, 0.18, 1.24), taper_top=(0.55, 0.90), mat_idx=0); out["Chest"] = ch

    hd = MeshBuilder()
    hd.loft([_make_ring((0.0, -0.06, 6.82), 0.44, 0.44, 8), _make_ring((0.0, -0.08, 7.42), 0.48, 0.48, 8)], mat_idx=0)
    hd.torus((0.0, -0.06, 7.52), 0.56, 0.08, major_segs=10, minor_segs=4, mat_idx=1)
    for k in range(7):
        a = -math.pi * 0.1 + k * (math.pi * 1.2 / 6.0)
        hd.spike((0.50 * math.cos(a), -0.06, 7.52 + 0.42 * math.sin(a)), (1.18 * math.cos(a), -0.06, 7.52 + 1.22 * math.sin(a)), 0.12, segs=4, mat_idx=1)
    out["Head"] = hd

    # Solidly socketed arms embedded deeply inside torso + cuffed gauntlets!
    la = MeshBuilder(); la.loft([_make_ring((-1.18, 0.0, 6.56), 0.50, 0.44, 6), _make_ring((-1.72, 0.0, 6.18), 0.62, 0.54, 6)], mat_idx=1)
    la.tube([(-0.82, 0.0, 6.24), (-1.94, -0.28, 5.18), (-1.84, -0.84, 4.58)], [0.34, 0.28, 0.24], segs=6, mat_idx=0)
    _add_hand(la, (-1.94, -0.28, 5.18), (-1.84, -0.84, 4.58), scale=1.18)
    out["LeftArm"] = la

    ra = MeshBuilder(); ra.loft([_make_ring((1.18, 0.0, 6.56), 0.50, 0.44, 6), _make_ring((1.72, 0.0, 6.18), 0.62, 0.54, 6)], mat_idx=1)
    ra.tube([(0.82, 0.0, 6.24), (1.94, -0.20, 5.26), (1.82, -0.74, 4.92)], [0.34, 0.28, 0.24], segs=6, mat_idx=0)
    _add_hand(ra, (1.94, -0.20, 5.26), (1.82, -0.74, 4.92), scale=1.18)
    out["RightArm"] = ra

    tg = MeshBuilder()
    tg.tube([(-1.84, -0.84, 0.68), (-1.84, -0.84, 4.58), (-1.84, -0.84, 7.64)], [0.11, 0.11, 0.13], segs=6, mat_idx=1)
    tg.box((-1.84, -1.32, 7.98), (0.16, 1.06, 1.96), rot=(0.24, 0.0, 0.0), taper_top=(0.55, 0.42), mat_idx=1)
    out["TribuneGlaive"] = tg
    gg = MeshBuilder(); gg.spike((-1.84, -1.56, 8.24), (-1.84, -2.02, 9.72), 0.24, segs=4, mat_idx=0); out["GlaiveGlow"] = gg

    for pname, sgn, dy in (("LeftLeg", -1.0, -0.24), ("RightLeg", 1.0, 0.24)):
        lg = MeshBuilder(); lg.tube([(sgn * 0.68, dy * 0.3, 2.58), (sgn * 0.72, dy * 0.7, 1.24), (sgn * 0.72, dy, 0.16)], [0.32, 0.26, 0.30], segs=6, mat_idx=0)
        lg.box((sgn * 0.72, dy - 0.18, 0.16), (0.56, 0.88, 0.32), mat_idx=1); out[pname] = lg
    return out


# --------------------------- Spec Registry (exact #165/#166 contracts) ---------------------------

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
    "mirror_duelist": EnemySpec("mirror_duelist", "MirrorDuelist", False, {"main": "#C21F3E", "trim": "#DDE6F4", "chest": "#E31E4A"}, (
        PartSpec("Torso", "Torso", (0.0, 0.0, 3.92), True), PartSpec("Head", "Head", (0.0, -0.04, 5.54), True),
        PartSpec("LeftArm", "LeftArm", (-1.12, 0.0, 5.12), True), PartSpec("RightArm", "RightArm", (1.12, 0.0, 5.12), True),
        PartSpec("LeftLeg", "LeftLeg", (-0.4, 0.0, 2.02), True), PartSpec("RightLeg", "RightLeg", (0.4, 0.0, 2.02), True),
        PartSpec("MirrorMantle", "Torso", (-0.18, 0.92, 4.3), True), PartSpec("MirrorBlade", "LeftArm", (-1.12, 0.0, 5.12), True),
        PartSpec("Chest", "Torso", (0.0, -0.54, 4.08), False, emissive=True, resting_color_hex="#E31E4A"),
        PartSpec("BladeGlow", "LeftArm", (-1.12, 0.0, 5.12), False, glow_slot="strike", resting_color_hex="#FFFFFF"),
    ), {"MirrorLunge": "Wide fencing thrust flashing crimson #E31E4A blade."}, _build_mirror_duelist),
    "shard_lancer": EnemySpec("shard_lancer", "ShardLancer", False, {"main": "#B81D38", "trim": "#E2EAF6", "chest": "#E31E4A"}, (
        PartSpec("Torso", "Torso", (0.0, 0.0, 3.82), True), PartSpec("Head", "Head", (0.0, -0.04, 5.37), True),
        PartSpec("LeftArm", "LeftArm", (-1.06, 0.0, 5.04), True), PartSpec("RightArm", "RightArm", (1.06, 0.0, 5.04), True),
        PartSpec("LeftLeg", "LeftLeg", (-0.36, 0.0, 1.72), True), PartSpec("RightLeg", "RightLeg", (0.36, 0.0, 1.72), True),
        PartSpec("PrismHalo", "Torso", (0.0, 0.92, 5.44), True), PartSpec("RefractionLance", "LeftArm", (-1.06, 0.0, 5.04), True),
        PartSpec("Chest", "Torso", (0.0, -0.5, 3.94), False, emissive=True, resting_color_hex="#E31E4A"),
        PartSpec("LanceGlow", "LeftArm", (-1.06, 0.0, 5.04), False, glow_slot="strike", resting_color_hex="#FFFFFF"),
        PartSpec("HaloGlow", "Torso", (0.0, 0.92, 5.44), False, glow_slot="strike", resting_color_hex="#FFFFFF"),
    ), {"PrismThrust": "Long refraction lance lunge."}, _build_shard_lancer),
    "crimson_veil": EnemySpec("crimson_veil", "CrimsonVeil", False, {"main": "#CC2141", "trim": "#DAE3F2", "chest": "#E31E4A"}, (
        PartSpec("Torso", "Torso", (0.0, 0.0, 3.42), True), PartSpec("Head", "Head", (0.0, -0.04, 4.83), True),
        PartSpec("LeftArm", "LeftArm", (-1.0, 0.0, 4.64), True), PartSpec("RightArm", "RightArm", (1.0, 0.0, 4.64), True),
        PartSpec("LeftLeg", "LeftLeg", (-0.34, 0.0, 1.76), True), PartSpec("RightLeg", "RightLeg", (0.34, 0.0, 1.76), True),
        PartSpec("VeilRibbons", "Torso", (0.0, 0.84, 3.68), True),
        PartSpec("LeftDagger", "LeftArm", (-1.0, 0.0, 4.64), True), PartSpec("RightDagger", "RightArm", (1.0, 0.0, 4.64), True),
        PartSpec("Chest", "Torso", (0.0, -0.48, 3.54), False, emissive=True, resting_color_hex="#E31E4A"),
        PartSpec("LeftDaggerGlow", "LeftArm", (-1.0, 0.0, 4.64), False, glow_slot="strike", resting_color_hex="#FFFFFF"),
        PartSpec("RightDaggerGlow", "RightArm", (1.0, 0.0, 4.64), False, glow_slot="strike", resting_color_hex="#FFFFFF"),
    ), {"VeilCross": "Twin crouching crimson #E31E4A dagger cross."}, _build_crimson_veil),
    "prism_aegis": EnemySpec("prism_aegis", "PrismAegis", False, {"main": "#B61C3A", "trim": "#DCE6F5", "chest": "#E31E4A"}, (
        PartSpec("Torso", "Torso", (0.0, 0.0, 4.18), True), PartSpec("Head", "Head", (0.0, -0.06, 5.8), True),
        PartSpec("LeftArm", "LeftArm", (-1.42, 0.0, 5.52), True), PartSpec("RightArm", "RightArm", (1.42, 0.0, 5.52), True),
        PartSpec("LeftLeg", "LeftLeg", (-0.56, 0.0, 2.22), True), PartSpec("RightLeg", "RightLeg", (0.56, 0.0, 2.22), True),
        PartSpec("AegisShield", "RightArm", (1.42, 0.0, 5.52), True), PartSpec("FacetBaton", "LeftArm", (-1.42, 0.0, 5.52), True),
        PartSpec("Chest", "Torso", (0.0, -0.64, 4.26), False, emissive=True, resting_color_hex="#E31E4A"),
        PartSpec("ShieldGlow", "RightArm", (1.42, 0.0, 5.52), False, glow_slot="strike", resting_color_hex="#FFFFFF"),
        PartSpec("BatonGlow", "LeftArm", (-1.42, 0.0, 5.52), False, glow_slot="strike", resting_color_hex="#FFFFFF"),
    ), {"AegisBash": "Braced hexagonal shield bash."}, _build_prism_aegis),
    "echo_cantor": EnemySpec("echo_cantor", "EchoCantor", False, {"main": "#BF1E3D", "trim": "#E6EEF8", "chest": "#E31E4A"}, (
        PartSpec("Torso", "Torso", (0.0, 0.0, 3.58), True), PartSpec("Head", "Head", (0.0, -0.04, 5.15), True),
        PartSpec("LeftArm", "LeftArm", (-0.96, 0.0, 4.82), True), PartSpec("RightArm", "RightArm", (0.96, 0.0, 4.82), True),
        PartSpec("LeftLeg", "LeftLeg", (-0.32, 0.0, 1.64), True), PartSpec("RightLeg", "RightLeg", (0.32, 0.0, 1.64), True),
        PartSpec("EchoTines", "Torso", (0.0, 0.88, 4.88), True),
        PartSpec("Chest", "Torso", (0.0, -0.5, 3.66), False, emissive=True, resting_color_hex="#E31E4A"),
        PartSpec("LeftTineGlow", "Torso", (-1.04, 0.88, 5.42), False, glow_slot="strike", resting_color_hex="#FFFFFF"),
        PartSpec("RightTineGlow", "Torso", (1.04, 0.88, 5.42), False, glow_slot="strike", resting_color_hex="#FFFFFF"),
    ), {"EchoRing": "Tuning-fork harmonic crimson #E31E4A ring."}, _build_echo_cantor),
    "pane_shatterer": EnemySpec("pane_shatterer", "PaneShatterer", False, {"main": "#B61D39", "trim": "#D2DCEB", "chest": "#E31E4A"}, (
        PartSpec("Torso", "Torso", (0.0, 0.0, 3.96), True), PartSpec("Head", "Head", (0.0, -0.06, 5.53), True),
        PartSpec("LeftArm", "LeftArm", (-1.4, 0.0, 5.26), True), PartSpec("RightArm", "RightArm", (1.4, 0.0, 5.26), True),
        PartSpec("LeftLeg", "LeftLeg", (-0.54, 0.0, 2.06), True), PartSpec("RightLeg", "RightLeg", (0.54, 0.0, 2.06), True),
        PartSpec("ShardRack", "Torso", (0.0, 1.0, 4.95), True), PartSpec("GlassMaul", "LeftArm", (-1.4, 0.0, 5.26), True),
        PartSpec("Chest", "Torso", (0.0, -0.62, 4.04), False, emissive=True, resting_color_hex="#E31E4A"),
        PartSpec("MaulGlow", "LeftArm", (-1.4, 0.0, 5.26), False, glow_slot="strike", resting_color_hex="#FFFFFF"),
    ), {"PaneCrush": "Hunched colossal glass maul slam."}, _build_pane_shatterer),
    "glass_tribune": EnemySpec("glass_tribune", "GlassTribune", True, {"main": "#C61F3E", "trim": "#E6EEF8", "chest": "#E31E4A"}, (
        PartSpec("Torso", "Torso", (0.0, 0.0, 4.86), True), PartSpec("Head", "Head", (0.0, -0.06, 7.0), True),
        PartSpec("LeftArm", "LeftArm", (-1.7, 0.0, 6.6), True), PartSpec("RightArm", "RightArm", (1.7, 0.0, 6.6), True),
        PartSpec("LeftLeg", "LeftLeg", (-0.68, 0.0, 2.6), True), PartSpec("RightLeg", "RightLeg", (0.68, 0.0, 2.6), True),
        PartSpec("TribuneFins", "Torso", (0.0, 1.1, 6.1), True), PartSpec("TribuneGlaive", "LeftArm", (-1.7, 0.0, 6.6), True),
        PartSpec("Chest", "Torso", (0.0, -0.72, 5.02), False, emissive=True, resting_color_hex="#E31E4A"),
        PartSpec("LeftFinGlow", "Torso", (-1.32, 1.1, 6.5), False, glow_slot="strike", resting_color_hex="#FFFFFF"),
        PartSpec("CenterFinGlow", "Torso", (0.0, 1.1, 6.96), False, glow_slot="strike", resting_color_hex="#FFFFFF"),
        PartSpec("RightFinGlow", "Torso", (1.32, 1.1, 6.5), False, glow_slot="strike", resting_color_hex="#FFFFFF"),
        PartSpec("GlaiveGlow", "LeftArm", (-1.7, 0.0, 6.6), False, glow_slot="strike", resting_color_hex="#FFFFFF"),
    ), {"TribuneSweep": "Commanding glaive sweep.", "TribuneBurst": "Sunburst glass fin burst."}, _build_glass_tribune),
}


# --------------------------- Seamless readable 256x256 PBR PNGs ---------------------------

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
    so = seed + sum(ord(ch) for ch in enemy_id) * 61
    rma, rmr, rta, rtr = [], [], [], []
    for y in range(size):
        v = (y + 0.5) / size; ma, mr, ta, tr = bytearray(), bytearray(), bytearray(), bytearray()
        for x in range(size):
            u = (x + 0.5) / size; n1, n2 = _fbm(u, v, 8, 3, so), _fbm(u, v, 16, 2, so + 97)
            # Crisp diagonal glass-facet specular bands + shard edge seams (tile-seamless integer freq!)
            diag = (u * 2.0 + v * 2.0 + (n1 - 0.5) * 0.16) % 1.0
            facet = 1.0 if diag < 0.18 else (0.45 if diag < 0.24 else 0.0)
            glint = max(0.0, math.sin(2.0 * math.pi * (u * 2.0 - v * 2.0 + n2 * 0.08))) ** 6
            sh = 0.88 + (n1 - 0.5) * 0.36 + facet * 0.24 + glint * 0.18
            ma.extend((
                _clamp_u8(c_main[0] * sh + 34.0 * facet + 22.0 * glint),
                _clamp_u8(c_main[1] * sh + 16.0 * facet + 18.0 * glint),
                _clamp_u8(c_main[2] * sh + 20.0 * facet + 20.0 * glint),
            ))
            # Ruby-lacquer glass roughness: glossy bands vs slightly frosted edges
            rg0 = _clamp_u8(92 + 54 * (1.0 - n1) - 36 * facet)
            mr.extend((rg0, rg0, rg0))
            # Bright pale silvered-mirror trim with sharp specular facet reflections
            ts = 0.90 + 0.20 * (n2 - 0.5) + facet * 0.16 + glint * 0.12
            ta.extend((
                _clamp_u8(c_trim[0] * ts + 14.0 * facet),
                _clamp_u8(c_trim[1] * ts + 16.0 * facet),
                _clamp_u8(c_trim[2] * ts + 20.0 * facet),
            ))
            # Mirror trim roughness: glossy low roughness (32..96) with std >= 8.0
            rg1 = _clamp_u8(78 - 34 * facet + 28 * (1.0 - n2))
            tr.extend((rg1, rg1, rg1))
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
        "assetId": spec.enemy_id, "displayName": spec.display_name, "realm": "Crimson Abyss (F26-F50)", "isElite": spec.is_elite,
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
    mats = {"main": tmat(f"{enemy_id}_main", td / f"{enemy_id}_main_albedo.png", td / f"{enemy_id}_main_roughness.png", 0.22), "trim": tmat(f"{enemy_id}_trim", td / f"{enemy_id}_trim_albedo.png", td / f"{enemy_id}_trim_roughness.png", 0.60), "chest": cm, "glow": gm}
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
    p.add_argument("--out-dir", default="/tmp/ascend-test/art07_v2_group3_crimson")
    p.add_argument("--seed", type=int, default=2026)
    p.add_argument("--print-blockout-json", action="store_true")
    a = p.parse_args(argv); targets = list(DEFAULT_ENEMIES) if a.enemy == "all" else [a.enemy]
    if a.print_blockout_json:
        print(json.dumps({e: blockout_summary(e) for e in targets}, indent=2)); return
    print(json.dumps({"generated": [_generate_one(e, Path(a.out_dir), a.seed)["assetId"] for e in targets]}, indent=2))


if __name__ == "__main__":
    main()
