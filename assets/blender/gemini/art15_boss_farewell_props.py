"""ART-15 — Boss Farewell Cutscene Hero Relic Props (FarewellProps.luau Replacements).

Replaces placeholder/primitive parts in src/client/Effects/FarewellProps.luau across F25, F50, F75 & F100
as a single dual-mode Blender Python (bpy) script per Joshua #8275908706:
  1. farewell_cinderlock_shackles    (<=1,100 tris) — Broken forged-iron yoke + floor chain links (F25)
  2. farewell_cinderlock_hammer_rest (<=1,300 tris) — Resting obsidian forge hammer on hearth cradle (F25)
  3. farewell_glasscrown_prism_shards(<=900 tris)   — 3 multi-faceted crystal shard variants + broken arc (F50)
  4. farewell_riftmason_keystone_slab(<=1,000 tris) — Carved interlocking seal slab + plumb relief (F75)
  5. farewell_riftmason_stair_tread  (<=600 tris)   — Beveled rising stair block + iron side clamps (F75)
  6. farewell_uncrowned_daylight_frame(<=1,800 tris)— Twin-pillar 7x15 daylight seam surround + veil (F100)

Textures (9 seamless 512x512 PBR maps, STRICT ct=0 grayscale on ALL 3 roughness PNGs):
  - farewell_obsidian_{albedo,roughness,normal}.png (rgh [196,226])
  - farewell_iron_{albedo,roughness,normal}.png     (rgh [128,168])
  - farewell_prism_{albedo,roughness,normal}.png    (rgh [64,112] glossy crystal)

Offline preview & texture generation:
    python3 assets/blender/gemini/art15_boss_farewell_props.py --mode preview --out-dir /tmp/ascend-test/art15
Headless Blender 5.3.1 GLB export:
    blender --background --factory-startup --python-exit-code 1 \
      --python assets/blender/gemini/art15_boss_farewell_props.py -- --mode blender --out-dir /tmp/ascend-test/art15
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

    def chain_link(self, c: Vec3, rx: float, ry: float, tube_r: float, rot: Vec3 = (0.0, 0.0, 0.0), mi: int = 1) -> None:
        segs = 8
        pts = [_vadd(c, _rot((rx * math.cos(math.tau * i / segs), ry * math.sin(math.tau * i / segs), 0.0), *rot)) for i in range(segs + 1)]
        self.tube(pts, [tube_r] * (segs + 1), segs=5, mi=mi)

    def ground_to_zero(self) -> None:
        mn_z = min(v[2] for v in self.verts)
        if abs(mn_z) > 1e-7:
            self.verts = [(v[0], v[1], v[2] - mn_z) for v in self.verts]

    def bounds(self) -> tuple[Vec3, Vec3]:
        return (
            (min(v[0] for v in self.verts), min(v[1] for v in self.verts), min(v[2] for v in self.verts)),
            (max(v[0] for v in self.verts), max(v[1] for v in self.verts), max(v[2] for v in self.verts)),
        )


# --------------------------- 6 Boss Farewell Hero Relic Props ---------------------------

def build_cinderlock_shackles() -> MeshBuilder:
    """F25 Cinderlock: broken forged-iron shoulder yoke + heavy open chain links (<=1,100 tris)."""
    m = MeshBuilder()
    # Curved broken yoke arc (left & right halves split asymmetrically)
    left_pts = [(-2.35, -0.35, 0.34), (-1.65, 0.18, 0.56), (-0.85, 0.38, 0.62), (-0.28, 0.34, 0.54)]
    right_pts = [(0.34, 0.28, 0.50), (0.98, 0.30, 0.58), (1.78, 0.05, 0.48), (2.42, -0.45, 0.30)]
    m.tube(left_pts, [0.24, 0.28, 0.26, 0.20], segs=6, mi=1)
    m.tube(right_pts, [0.19, 0.27, 0.26, 0.22], segs=6, mi=1)
    # Iron shoulder rivets & cracked seam studs
    for sx in (-1.55, -0.92, 0.96, 1.62):
        m.taper_box((sx, 0.22, 0.72), (0.34, 0.42, 0.18), tx=0.76, ty=0.76, mi=0)
    # Heavy open chain links trailing off both broken ends resting flat on the floor
    links = (
        (-2.55, -0.78, 0.22, (0.25, 0.0, 0.55)),
        (-2.72, -1.36, 0.18, (0.05, 0.32, 1.15)),
        (-2.32, -1.92, 0.16, (0.0, 0.0, 0.35)),
        (2.60, -0.90, 0.20, (0.18, 0.0, -0.48)),
        (2.74, -1.48, 0.16, (0.0, 0.28, -1.05)),
        (2.38, -2.02, 0.15, (0.0, 0.0, -0.25)),
    )
    for lx, ly, lz, lrot in links:
        m.chain_link((lx, ly, lz), 0.34, 0.22, 0.085, rot=lrot, mi=1)
    # Faint ember-white fracture glow pin at snapped yoke center
    m.taper_box((0.02, 0.32, 0.52), (0.16, 0.18, 0.16), tx=0.7, ty=0.7, mi=2)
    m.ground_to_zero()
    return m


def build_cinderlock_hammer_rest() -> MeshBuilder:
    """F25 Cinderlock: monumental resting obsidian forge hammer on hearth cradle (<=1,300 tris)."""
    m = MeshBuilder()
    # Low beveled hearth-stone rest cradle (floor grounded)
    m.taper_box((-1.65, 0.0, 0.34), (2.40, 2.55, 0.68), tx=0.86, ty=0.86, mi=0)
    m.taper_box((1.95, 0.0, 0.22), (1.35, 1.45, 0.44), tx=0.82, ty=0.82, mi=0)
    # Massive forged-iron & obsidian hammer head angled gently onto cradle
    m.taper_box((-1.65, 0.0, 1.38), (1.88, 3.60, 1.62), tx=0.92, ty=0.94, rot=(0.0, 0.06, 0.0), mi=1)
    for sy in (-1.78, 1.78):
        m.taper_box((-1.65, sy, 1.38), (1.58, 0.48, 1.32), tx=0.78, ty=0.82, mi=0)
    # Iron collar bands & pure-white cooling hearth vent slit (runtime tints to ember orange)
    m.taper_box((-1.65, 0.0, 1.38), (1.98, 0.72, 1.72), mi=1)
    m.taper_box((-1.65, -1.05, 1.42), (1.94, 0.18, 0.92), mi=2)
    m.taper_box((-1.65, 1.05, 1.42), (1.94, 0.18, 0.92), mi=2)
    # Long iron-bound haft resting across right stone block
    m.tube([(-0.90, 0.0, 1.28), (1.95, 0.0, 0.68), (3.85, 0.0, 0.46)], [0.26, 0.22, 0.20], segs=6, mi=1)
    m.poly_prism((3.95, 0.0, 0.30), 0.32, 0.32, 0.32, segs=6, tx=0.65, ty=0.65, mi=1)
    m.ground_to_zero()
    return m


def build_glasscrown_prism_shards() -> MeshBuilder:
    """F50 Glasscrown: 3 sculpted multi-faceted prism crystal shards + broken diadem arc (<=900 tris)."""
    m = MeshBuilder()
    # Broken gothic diadem arc lying asymmetrically on floor
    arc_pts = [(-2.15, -0.55, 0.22), (-1.45, 0.42, 0.26), (-0.42, 0.85, 0.30), (0.72, 0.78, 0.24), (1.75, 0.18, 0.22)]
    m.tube(arc_pts, [0.14, 0.18, 0.20, 0.17, 0.12], segs=6, mi=1)
    # 3 distinct multi-faceted prism shard clusters (glossy prism mat 0 + white edge glint mat 2)
    shards = (
        ((-1.25, -0.65, 0.0), 0.48, 0.32, 1.95, (0.34, -0.22, 0.42)),
        ((0.25, -0.82, 0.0), 0.60, 0.38, 2.45, (-0.18, 0.28, -0.35)),
        ((1.55, -0.52, 0.0), 0.42, 0.28, 1.55, (0.42, 0.30, 0.85)),
    )
    for (sx, sy, _sz), rx, ry, h, srot in shards:
        # Grounded crystal base + tall faceted spire tilted organically
        m.taper_box((sx, sy, h * 0.45), (rx * 1.4, ry * 1.4, h), tx=0.14, ty=0.20, rot=srot, mi=0)
        m.taper_box((sx + 0.14, sy + 0.08, h * 0.28), (rx * 0.6, ry * 0.45, h * 0.56), tx=0.18, ty=0.22, rot=srot, mi=2)
    # Low scattered prism splinters
    for px, py, ang in ((-0.55, -1.55, 0.35), (0.85, -1.48, -0.52), (-2.05, -1.22, 1.05)):
        m.poly_prism((px, py, 0.0), 0.24, 0.16, 0.42, segs=5, tx=0.28, ty=0.28, rot_z=ang, mi=0)
    m.ground_to_zero()
    return m


def build_riftmason_keystone_slab() -> MeshBuilder:
    """F75 Riftmason: carved interlocking obsidian seal slab w/ stepped plumb-bob relief (<=1,000 tris)."""
    m = MeshBuilder()
    # Stepped beveled interlocking floor slab
    m.taper_box((0.0, 0.0, 0.30), (5.8, 5.8, 0.60), tx=0.96, ty=0.96, mi=0)
    m.taper_box((0.0, 0.0, 0.72), (4.8, 4.8, 0.28), tx=0.92, ty=0.92, mi=0)
    # Interlocking iron corner dogs / mason cramps
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            m.taper_box((sx * 2.15, sy * 2.15, 0.82), (0.86, 0.86, 0.24), tx=0.84, ty=0.84, mi=1)
    # Carved stepped keystone diamond relief & recessed plumb-bob seam glow
    m.poly_prism((0.0, 0.0, 0.84), 1.48, 1.48, 0.22, segs=4, tx=0.86, ty=0.86, mi=1)
    m.poly_prism((0.0, 0.0, 1.02), 0.76, 0.76, 0.16, segs=4, tx=0.72, ty=0.72, mi=2)
    # Orthogonal hairline masonry channels
    m.taper_box((0.0, 0.0, 0.89), (4.6, 0.16, 0.08), mi=2)
    m.taper_box((0.0, 0.0, 0.89), (0.16, 4.6, 0.08), mi=2)
    m.ground_to_zero()
    return m


def build_riftmason_stair_tread() -> MeshBuilder:
    """F75 Riftmason: sculpted beveled rising ascension stair block + iron side clamps (<=600 tris)."""
    m = MeshBuilder()
    # Solid lower stone corbel + wide beveled main tread
    m.taper_box((0.0, 0.0, 0.28), (5.2, 2.1, 0.56), tx=1.08, ty=1.08, mi=0)
    m.taper_box((0.0, 0.0, 0.72), (6.0, 2.6, 0.36), tx=0.97, ty=0.97, mi=0)
    # Iron side clamp brackets & recessed front nosing bar
    for sgn in (-1.0, 1.0):
        m.taper_box((sgn * 2.95, 0.0, 0.66), (0.38, 2.68, 0.56), tx=0.88, ty=0.94, mi=1)
        m.taper_box((sgn * 2.95, 0.0, 0.94), (0.28, 1.25, 0.12), mi=1)
    m.taper_box((0.0, -1.28, 0.78), (5.6, 0.18, 0.20), mi=1)
    # Subtle pure-white seam inlay along rising tread center
    m.taper_box((0.0, -0.35, 0.91), (4.8, 0.22, 0.06), mi=2)
    m.ground_to_zero()
    return m


def build_uncrowned_daylight_frame() -> MeshBuilder:
    """F100 The Uncrowned: twin-pillar carved stone seam surround framing 7x15 daylight slit (<=1,800 tris)."""
    m = MeshBuilder()
    # Grounded sill threshold
    m.taper_box((0.0, 0.0, 0.45), (12.8, 3.6, 0.90), tx=0.96, ty=0.96, mi=0)
    m.taper_box((0.0, 0.0, 1.15), (11.2, 3.0, 0.52), tx=0.98, ty=0.98, mi=0)
    # Twin monolithic pillars flanking clear 7.0W x 15.0H opening (inner faces X=+-3.5)
    for sgn in (-1.0, 1.0):
        m.taper_box((sgn * 4.85, 0.0, 8.9), (2.7, 2.9, 15.2), tx=0.92, ty=0.92, mi=0)
        m.taper_box((sgn * 6.35, 0.0, 5.4), (1.3, 2.2, 8.4), tx=0.76, ty=0.84, mi=0)
        m.taper_box((sgn * 3.65, -1.15, 8.9), (0.45, 0.65, 15.0), mi=1)
        m.taper_box((sgn * 4.85, 0.0, 16.95), (3.1, 3.2, 0.85), tx=1.08, ty=1.06, mi=0)
        m.taper_box((sgn * 4.85, 0.0, 19.2), (1.8, 1.8, 3.8), tx=0.22, ty=0.22, mi=0)
    # Heavy carved lintel beam & central split-iron keystone seam
    m.taper_box((0.0, 0.0, 17.55), (10.4, 2.8, 1.75), tx=0.96, ty=0.96, mi=0)
    m.taper_box((0.0, -1.25, 17.55), (1.45, 0.85, 2.45), tx=0.68, ty=0.80, mi=1)
    # Recessed untextured pure-white daylight sheet filling exact 7.0W x 15.0H seam
    m.taper_box((0.0, 0.25, 8.90), (7.0, 0.24, 15.00), tx=1.0, ty=1.0, mi=2)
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
    return 0.55 * _vnoise(u, v, base_p, seed) + 0.30 * _vnoise(u, v, base_p * 2, seed + 17) + 0.15 * _vnoise(u, v, base_p * 4, seed + 37)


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
            nx, ny, nz = _vnorm((-(hf[y][xp] - hf[y][xm]) * strength, -(hf[yp][x] - hf[ym][x]) * strength, 1.0))
            i = x * 3
            row[i], row[i + 1], row[i + 2] = _u8(nx * 0.5 + 0.5), _u8(ny * 0.5 + 0.5), _u8(nz * 0.5 + 0.5)
        rows.append(bytes(row))
    return _encode_png(sz, sz, 2, rows)


def generate_pbr_maps(sz: int = 512) -> dict[str, bytes]:
    out: dict[str, bytes] = {}
    inv = 1.0 / float(sz)

    # 1. Obsidian Stone (rgh ct=0 [196,226])
    ob_a, ob_r, ob_h = [], [], []
    for y in range(sz):
        v = y * inv
        ar, rr, hr = bytearray(sz * 3), bytearray(sz), [0.0] * sz
        for x in range(sz):
            u = x * inv
            n = _fbm(u, v, 6, 701)
            hr[x] = n
            t = 0.84 + 0.30 * n
            i = x * 3
            ar[i], ar[i + 1], ar[i + 2] = max(0, min(255, int(68 * t))), max(0, min(255, int(66 * t))), max(0, min(255, int(78 * t)))
            rr[x] = max(196, min(226, int(202 + 20 * (1.0 - n))))
        ob_a.append(bytes(ar)); ob_r.append(bytes(rr)); ob_h.append(hr)
    out["farewell_obsidian_albedo.png"] = _encode_png(sz, sz, 2, ob_a)
    out["farewell_obsidian_roughness.png"] = _encode_png(sz, sz, 0, ob_r)
    out["farewell_obsidian_normal.png"] = _normal_from_height(ob_h, sz, 3.2)

    # 2. Forged Iron (rgh ct=0 [128,168])
    ir_a, ir_r, ir_h = [], [], []
    for y in range(sz):
        v = y * inv
        ar, rr, hr = bytearray(sz * 3), bytearray(sz), [0.0] * sz
        for x in range(sz):
            u = x * inv
            n = _fbm(u, v, 8, 809)
            hr[x] = n
            t = 0.84 + 0.30 * n
            i = x * 3
            ar[i], ar[i + 1], ar[i + 2] = max(0, min(255, int(48 * t))), max(0, min(255, int(51 * t))), max(0, min(255, int(60 * t)))
            rr[x] = max(128, min(168, int(132 + 32 * (1.0 - n))))
        ir_a.append(bytes(ar)); ir_r.append(bytes(rr)); ir_h.append(hr)
    out["farewell_iron_albedo.png"] = _encode_png(sz, sz, 2, ir_a)
    out["farewell_iron_roughness.png"] = _encode_png(sz, sz, 0, ir_r)
    out["farewell_iron_normal.png"] = _normal_from_height(ir_h, sz, 2.8)

    # 3. Glossy Prism Crystal (rose-lavender glass, rgh ct=0 [64,112])
    pr_a, pr_r, pr_h = [], [], []
    for y in range(sz):
        v = y * inv
        ar, rr, hr = bytearray(sz * 3), bytearray(sz), [0.0] * sz
        for x in range(sz):
            u = x * inv
            n = _fbm(u, v, 6, 907)
            facet = abs(math.sin((u * 3.0 + v * 2.0) * math.pi)) * 0.5 + n * 0.5
            hr[x] = facet
            t = 0.85 + 0.25 * facet
            i = x * 3
            ar[i], ar[i + 1], ar[i + 2] = max(0, min(255, int(186 * t))), max(0, min(255, int(172 * t))), max(0, min(255, int(204 * t)))
            rr[x] = max(64, min(112, int(68 + 38 * (1.0 - facet))))
        pr_a.append(bytes(ar)); pr_r.append(bytes(rr)); pr_h.append(hr)
    out["farewell_prism_albedo.png"] = _encode_png(sz, sz, 2, pr_a)
    out["farewell_prism_roughness.png"] = _encode_png(sz, sz, 0, pr_r)
    out["farewell_prism_normal.png"] = _normal_from_height(pr_h, sz, 4.2)

    return out


FONT_5X5 = {
    "A": ("01110", "10001", "11111", "10001", "10001"), "B": ("11110", "10001", "11110", "10001", "11110"),
    "C": ("01111", "10000", "10000", "10000", "01111"), "D": ("11110", "10001", "10001", "10001", "11110"),
    "E": ("11111", "10000", "11110", "10000", "11111"), "F": ("11111", "10000", "11110", "10000", "10000"),
    "G": ("01111", "10000", "10111", "10001", "01111"), "H": ("10001", "10001", "11111", "10001", "10001"),
    "I": ("11111", "00100", "00100", "00100", "11111"), "J": ("00111", "00010", "00010", "10010", "01100"),
    "K": ("10001", "10010", "11100", "10010", "10001"), "L": ("10000", "10000", "10000", "10000", "11111"),
    "M": ("10001", "11011", "10101", "10001", "10001"), "N": ("10001", "11001", "10101", "10011", "10001"),
    "O": ("01110", "10001", "10001", "10001", "01110"), "P": ("11110", "10001", "11110", "10000", "10000"),
    "Q": ("01110", "10001", "10101", "10010", "01101"), "R": ("11110", "10001", "11110", "10010", "10001"),
    "S": ("01111", "10000", "01110", "00001", "11110"), "T": ("11111", "00100", "00100", "00100", "00100"),
    "U": ("10001", "10001", "10001", "10001", "01110"), "V": ("10001", "10001", "10001", "01010", "00100"),
    "W": ("10001", "10001", "10101", "11011", "10001"), "X": ("10001", "01010", "00100", "01010", "10001"),
    "Y": ("10001", "01010", "00100", "00100", "00100"), "Z": ("11111", "00010", "00100", "01000", "11111"),
    "0": ("01110", "10011", "10101", "11001", "01110"), "1": ("00100", "01100", "00100", "00100", "01110"),
    "2": ("11110", "00001", "01110", "10000", "11111"), "3": ("11110", "00001", "01110", "00001", "11110"),
    "4": ("10001", "10001", "11111", "00001", "00001"), "5": ("11111", "10000", "11110", "00001", "11110"),
    "6": ("01110", "10000", "11110", "10001", "01110"), "7": ("11111", "00001", "00010", "00100", "00100"),
    "8": ("01110", "10001", "01110", "10001", "01110"), "9": ("01110", "10001", "01111", "00001", "01110"),
    ":": ("00000", "00100", "00000", "00100", "00000"), "-": ("00000", "00000", "11111", "00000", "00000"),
    "_": ("00000", "00000", "00000", "00000", "11111"), "=": ("00000", "11111", "00000", "11111", "00000"),
    ".": ("00000", "00000", "00000", "00000", "00100"), ",": ("00000", "00000", "00000", "00100", "01000"),
    "(": ("00010", "00100", "00100", "00100", "00010"), ")": ("01000", "00100", "00100", "00100", "01000"),
    "/": ("00001", "00010", "00100", "01000", "10000"), "&": ("01100", "10010", "01100", "10010", "01101"),
    "|": ("00100", "00100", "00100", "00100", "00100"), ">": ("10000", "01000", "00100", "01000", "10000"),
    " ": ("00000", "00000", "00000", "00000", "00000"),
}


def _rect(cv: list[bytearray], w: int, h: int, x0: int, y0: int, x1: int, y1: int, rgb: tuple[int, int, int]) -> None:
    for y in range(max(0, y0), min(h, y1)):
        r = cv[y]
        for x in range(max(0, x0), min(w, x1)):
            i = x * 3; r[i], r[i + 1], r[i + 2] = rgb


def _border(cv: list[bytearray], w: int, h: int, x0: int, y0: int, x1: int, y1: int, rgb: tuple[int, int, int]) -> None:
    _rect(cv, w, h, x0, y0, x1, y0 + 1, rgb); _rect(cv, w, h, x0, y1 - 1, x1, y1, rgb)
    _rect(cv, w, h, x0, y0, x0 + 1, y1, rgb); _rect(cv, w, h, x1 - 1, y0, x1, y1, rgb)


def _text(cv: list[bytearray], w: int, h: int, x: int, y: int, txt: str, rgb: tuple[int, int, int], sc: int = 2) -> None:
    cx = x
    for ch in txt.upper():
        for ry, row in enumerate(FONT_5X5.get(ch, FONT_5X5[" "])):
            for rx, bit in enumerate(row):
                if bit == "1":
                    _rect(cv, w, h, cx + rx * sc, y + ry * sc, cx + (rx + 1) * sc, y + (ry + 1) * sc, rgb)
        cx += 6 * sc


def _render_mesh(verts, tris, mat_ids, mats, w, h, bg_c, bg_e, yaw, pitch, target, scale_px, cam_d, rim_col):
    zbuf = [[1e9] * w for _ in range(h)]
    img = [[bg_e] * w for _ in range(h)]
    cx_p, cy_p, inv_r = w * 0.5, h * 0.5, 2.0 / min(w, h)
    for y in range(h):
        dy = (y - cy_p) * inv_r
        for x in range(w):
            t = _clamp01(math.hypot((x - cx_p) * inv_r, dy) / 1.1) ** 1.35
            img[y][x] = (bg_c[0] + (bg_e[0] - bg_c[0]) * t, bg_c[1] + (bg_e[1] - bg_c[1]) * t, bg_c[2] + (bg_e[2] - bg_c[2]) * t)
    cy, sy, cp, sp = math.cos(yaw), math.sin(yaw), math.cos(pitch), math.sin(pitch)
    def proj(p):
        dx, dy, dz = p[0] - target[0], p[1] - target[1], p[2] - target[2]
        rx, ry = dx * cy - dy * sy, dx * sy + dy * cy
        rz, d = dz * cp - ry * sp, dz * sp + ry * cp + cam_d
        persp = cam_d / max(0.5, d)
        return (cx_p + rx * scale_px * persp, cy_p - rz * scale_px * persp, d)
    kd, fd = _vnorm((0.55, -0.62, 0.58)), _vnorm((-0.58, -0.22, 0.44))
    for (a, b, c), mi in zip(tris, mat_ids):
        p0, p1, p2 = verts[a], verts[b], verts[c]
        rgb, met, em = mats[mi]
        n = _vnorm(_vcross(_vsub(p1, p0), _vsub(p2, p0)))
        ndk, ndf = max(0.0, abs(_vdot(n, kd))), max(0.0, abs(_vdot(n, fd)))
        ndv = abs(n[0] * (-sy) + n[1] * cy)
        rim = (1.0 - _clamp01(ndv)) ** 2.2 * 0.48 * (1.0 - abs(n[2]) * 0.8)
        spec = (ndk ** (9.0 if met > 0.5 else 3.5)) * (0.48 if met > 0.5 else 0.14)
        col = (_clamp01(rgb[0] * (0.72 + 0.28 * ndk)), _clamp01(rgb[1] * (0.72 + 0.28 * ndk)), _clamp01(rgb[2] * (0.72 + 0.28 * ndk))) if em > 0.0 else (
            _clamp01(rgb[0] * (0.28 + 0.72 * ndk + 0.28 * ndf) + spec + rim_col[0] * rim),
            _clamp01(rgb[1] * (0.28 + 0.72 * ndk + 0.28 * ndf) + spec + rim_col[1] * rim),
            _clamp01(rgb[2] * (0.28 + 0.72 * ndk + 0.28 * ndf) + spec + rim_col[2] * rim),
        )
        s0, s1, s2 = proj(p0), proj(p1), proj(p2)
        den = (s1[1] - s2[1]) * (s0[0] - s2[0]) + (s2[0] - s1[0]) * (s0[1] - s2[1])
        if abs(den) < 1e-6: continue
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
                        zbuf[y][x] = z; img[y][x] = col
    return img


def _paste(cv, cw, ch, img, dx, dy):
    for oy, row in enumerate(img):
        y = dy + oy
        if 0 <= y < ch:
            dst = cv[y]
            for ox, (r, g, b) in enumerate(row):
                x = dx + ox
                if 0 <= x < cw:
                    i = x * 3; dst[i], dst[i + 1], dst[i + 2] = _u8(r), _u8(g), _u8(b)


def _paste_png_swatch(cv, cw, ch, data, dx, dy, tw, th):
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
    srows = [raw[y * (1 + w * bpp) + 1 : (y + 1) * (1 + w * bpp)] for y in range(h)]
    for oy in range(th):
        y = dy + oy
        if not (0 <= y < ch): continue
        sr, dr = srows[min(h - 1, int((oy + 0.5) * h / th))], cv[y]
        for ox in range(tw):
            x = dx + ox
            if not (0 <= x < cw): continue
            sx = min(w - 1, int((ox + 0.5) * w / tw))
            di = x * 3
            if bpp == 1:
                g = sr[sx]; dr[di], dr[di + 1], dr[di + 2] = g, g, g
            else:
                si = sx * bpp; dr[di], dr[di + 1], dr[di + 2] = sr[si], sr[si + 1], sr[si + 2]


PIECE_SPECS = [
    ("farewell_cinderlock_shackles", "F25 CINDERLOCK: BROKEN SHACKLES", 1100, build_cinderlock_shackles, -0.36, -0.58, "#E85A3A", "Shackles"),
    ("farewell_cinderlock_hammer_rest", "F25 CINDERLOCK: HEARTH HAMMER REST", 1300, build_cinderlock_hammer_rest, -0.45, -0.34, "#E85A3A", "Weapon"),
    ("farewell_glasscrown_prism_shards", "F50 GLASSCROWN: PRISM SHARDS & ARC", 900, build_glasscrown_prism_shards, -0.42, -0.36, "#E04A7A", "WedgePart Shards"),
    ("farewell_riftmason_keystone_slab", "F75 RIFTMASON: KEYSTONE SEAL SLAB", 1000, build_riftmason_keystone_slab, -0.52, -0.54, "#A45BFF", "Floor Close Slab"),
    ("farewell_riftmason_stair_tread", "F75 RIFTMASON: RISING STAIR TREAD", 600, build_riftmason_stair_tread, -0.48, -0.38, "#A45BFF", "Rising Steps"),
    ("farewell_uncrowned_daylight_frame", "F100 UNCROWNED: DAYLIGHT SEAM FRAME", 1800, build_uncrowned_daylight_frame, -0.34, -0.14, "#B8D4FF", "slit/haze Neon"),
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
    _text(cv, W, H, 28, 16, "ART-15: BOSS FAREWELL HERO RELIC PROPS (F25-F100 FAREWELLPROPS.LUAU REPLACEMENTS)", (228, 232, 244), sc=2)

    tw, th = 608, 336
    manifest_pieces: dict[str, dict] = {}
    for idx, (pid, label, budget, builder, yaw, pitch, accent, replaces) in enumerate(PIECE_SPECS):
        mb = builder()
        mn, mx = mb.bounds()
        ctr = (0.5 * (mn[0] + mx[0]), 0.5 * (mn[1] + mx[1]), 0.5 * (mn[2] + mx[2]))
        dx, dy, dz = mx[0] - mn[0], mx[1] - mn[1], mx[2] - mn[2]
        span = max(dx, dy, dz, 1.0)
        m0 = _hex("#C4B2D8") if pid == "farewell_glasscrown_prism_shards" else _hex("#5C5A6A")
        mats = [(m0, 0.14 if pid != "farewell_glasscrown_prism_shards" else 0.35, 0.0), (_hex("#303440"), 0.78, 0.0), (_hex(accent), 0.0, 1.0)]
        ren = _render_mesh(mb.verts, mb.tris, mb.mat_ids, mats, tw, th, _hex("#24283A"), _hex("#0F111A"), yaw, pitch, ctr, min(th * 0.72, tw * 0.66) / span, max(8.0, span * 2.3), _hex(accent))
        px, py = 28 + (idx % 3) * 628, 48 + (idx // 3) * 384
        _paste(cv, W, H, ren, px, py)
        _border(cv, W, H, px, py, px + tw, py + th, (74, 82, 102))
        _text(cv, W, H, px + 8, py + 8, label, (234, 238, 246), sc=1)
        _text(cv, W, H, px + 8, py + th + 6, f"{pid} | {len(mb.tris)}/{budget} TRIS | {dx:.1f}X{dy:.1f}X{dz:.1f} ST", (184, 194, 214), sc=1)
        _text(cv, W, H, px + 8, py + th + 18, f"MINZ={mn[2]:.4f} | REPLACES: {replaces}", (142, 156, 184), sc=1)
        manifest_pieces[pid] = {"tris": len(mb.tris), "budget": budget, "bounds": [mn, mx], "replaces": replaces, "accentHint": accent}

    _text(cv, W, H, 28, 824, "SEAMLESS 512X512 PBR MAPS (STRICT CT=0 GRAYSCALE ROUGHNESS, PURE-WHITE RUNTIME GLOW SLOTS)", (222, 228, 240), sc=2)
    swatch_order = [
        ("farewell_obsidian_albedo.png", "OBSIDIAN ALBEDO"), ("farewell_obsidian_roughness.png", "OBSIDIAN RGH (CT=0)"), ("farewell_obsidian_normal.png", "OBSIDIAN NORMAL"),
        ("farewell_iron_albedo.png", "IRON ALBEDO"), ("farewell_iron_roughness.png", "IRON RGH (CT=0)"), ("farewell_iron_normal.png", "IRON NORMAL"),
        ("farewell_prism_albedo.png", "PRISM ALBEDO"), ("farewell_prism_roughness.png", "PRISM RGH (CT=0)"), ("farewell_prism_normal.png", "PRISM NORMAL"),
    ]
    sx = 28
    for fn, cap in swatch_order:
        _paste_png_swatch(cv, W, H, pbr[fn], sx, 854, 186, 186)
        _border(cv, W, H, sx, 854, sx + 186, 1040, (76, 84, 104))
        _text(cv, W, H, sx + 4, 1048, cap, (192, 200, 218), sc=1)
        sx += 206

    (out_dir / "art15_boss_farewell_sheet.png").write_bytes(_encode_png(W, H, 2, [bytes(r) for r in cv]))
    manifest = {
        "pieces": manifest_pieces,
        "textures": {fn: {"bytes": len(d), "roughnessGrayscale": fn.endswith("_roughness.png")} for fn, d in pbr.items()},
        "containsFalseSummitReveal": False,
    }
    (out_dir / "art15_manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")


def export_blender(out_dir: Path) -> None:
    if not IN_BLENDER:
        raise RuntimeError("Run --mode blender inside Blender 5.3.1")
    out_dir.mkdir(parents=True, exist_ok=True)
    tex_dir = out_dir / "textures"
    tex_dir.mkdir(exist_ok=True)
    for fn, data in generate_pbr_maps(512).items():
        (tex_dir / fn).write_bytes(data)
    bpy.ops.wm.read_factory_settings(use_empty=True)

    def make_mat(name, alb_fn, rgh_fn, nrm_fn, metallic, base_col, emission=0.0):
        mat = bpy.data.materials.new(name); mat.use_nodes = True; nt = mat.node_tree; bsdf = nt.nodes.get("Principled BSDF")
        bsdf.inputs["Metallic"].default_value = metallic
        if alb_fn:
            img = bpy.data.images.load(str(tex_dir / alb_fn), check_existing=True); img.colorspace_settings.name = "sRGB"
            tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = img; nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        else:
            bsdf.inputs["Base Color"].default_value = (*base_col, 1.0)
        if rgh_fn:
            img = bpy.data.images.load(str(tex_dir / rgh_fn), check_existing=True); img.colorspace_settings.name = "Non-Color"
            tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = img; nt.links.new(tex.outputs["Color"], bsdf.inputs["Roughness"])
        if nrm_fn:
            img = bpy.data.images.load(str(tex_dir / nrm_fn), check_existing=True); img.colorspace_settings.name = "Non-Color"
            tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = img
            nm = nt.nodes.new("ShaderNodeNormalMap"); nm.inputs["Strength"].default_value = 0.85
            nt.links.new(tex.outputs["Color"], nm.inputs["Color"]); nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
        if emission > 0.0 and "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = (1.0, 1.0, 1.0, 1.0); bsdf.inputs["Emission Strength"].default_value = emission
        return mat

    mat_obs = make_mat("FarewellObsidian", "farewell_obsidian_albedo.png", "farewell_obsidian_roughness.png", "farewell_obsidian_normal.png", 0.08, (0.27, 0.26, 0.30))
    mat_iron = make_mat("FarewellIron", "farewell_iron_albedo.png", "farewell_iron_roughness.png", "farewell_iron_normal.png", 0.78, (0.19, 0.20, 0.24))
    mat_prism = make_mat("FarewellPrism", "farewell_prism_albedo.png", "farewell_prism_roughness.png", "farewell_prism_normal.png", 0.25, (0.73, 0.67, 0.80))
    mat_glow = make_mat("PureWhiteGlow", None, None, None, 0.0, (1.0, 1.0, 1.0), emission=1.0)

    exp_dir = out_dir / "exports"; exp_dir.mkdir(exist_ok=True)
    for pid, _lbl, _bud, builder, _yw, _pt, _acc, _rep in PIECE_SPECS:
        mb = builder(); mesh = bpy.data.meshes.new(pid); mesh.from_pydata(mb.verts, [], mb.tris)
        mesh.materials.append(mat_prism if pid == "farewell_glasscrown_prism_shards" else mat_obs)
        mesh.materials.append(mat_iron); mesh.materials.append(mat_glow)
        bm = bmesh.new(); bm.from_mesh(mesh); uv_layer = bm.loops.layers.uv.verify()
        for f, mi in zip(bm.faces, mb.mat_ids):
            f.material_index = mi; nx, ny, nz = abs(f.normal.x), abs(f.normal.y), abs(f.normal.z)
            for lp in f.loops:
                co = lp.vert.co
                lp[uv_layer].uv = (co.y * 0.25, co.z * 0.25) if nx >= ny and nx >= nz else ((co.x * 0.25, co.z * 0.25) if ny >= nz else (co.x * 0.25, co.y * 0.25))
        bm.to_mesh(mesh); bm.free()
        obj = bpy.data.objects.new(pid, mesh); bpy.context.collection.objects.link(obj)
        bpy.ops.file.pack_all(); bpy.ops.export_scene.gltf(filepath=str(exp_dir / f"{pid}.glb"), export_format="GLB", export_yup=True)
        bpy.data.objects.remove(obj, do_unlink=True); bpy.data.meshes.remove(mesh)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--mode", choices=("preview", "blender"), default="preview")
    ap.add_argument("--out-dir", default="/tmp/ascend-test/art15")
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:]
    a = ap.parse_args(argv)
    build_previews(Path(a.out_dir)) if a.mode == "preview" else export_blender(Path(a.out_dir))
    print(f"ART15_{a.mode.upper()}_DONE: {a.out_dir}")


if __name__ == "__main__":
    main()
