"""ART-12D — Cliffside Bastion Sculpted Knight Statues, Calmer PBR Maps & COS-01 Preview Pack.

Addresses Claude's remaining lobby leftovers (#8276625641 items 2, 3, 5) & Joshua's bpy rule (#8275908706):
  1. 3 sculpted gothic knight statues (ZERO stacked-box look, <=1,800 tris each, floor minY=0.0):
       - knight_statue_a: Sword-Planted Vigilant
       - knight_statue_b: Shield-Bearing Sentinel
       - knight_statue_c: Halberd-and-Lantern Ascendant
  2. Calmer, non-stripy 512x512 albedo textures + TRUE 8-bit grayscale (color_type=0) matte roughness PNGs
     (fixes green-channel-only wet-glass roughness in Roblox):
       - lobby_c_wood_albedo.png (ct=2) + lobby_c_wood_roughness.png (ct=0, 0.72-0.88 matte)
       - lobby_c_cloth_albedo.png (ct=2) + lobby_c_cloth_roughness.png (ct=0, 0.80-0.94 matte)
       - lobby_c_statue_stone_albedo.png (ct=2, mean 80-95) + roughness (ct=0, 0.68-0.86) + normal (ct=2)
  3. Offline visual review sheets (--mode preview):
       - art12d_knights_and_materials_sheet.png (1536x768 RGB: front + 3/4 knights + texture swatches)
       - cos01_halos_swords_sheet.png (1536x640 RGB: exact main COS-01 5 halos + 5 swords hero renders)

Offline preview & texture generation:
    python3 assets/blender/gemini/art12d_bastion_polish.py --mode preview --out-dir /tmp/ascend-test/art12d
Headless Blender 5.3.1 GLB export:
    blender --background --factory-startup --python-exit-code 1 \
      --python assets/blender/gemini/art12d_bastion_polish.py -- --mode blender --out-dir /tmp/ascend-test/art12d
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

    def taper_box(self, c: Vec3, sz: Vec3, tx: float = 1.0, ty: float = 1.0, rot: Vec3 = (0.0, 0.0, 0.0), mi: int = 0) -> None:
        hx, hy, hz = sz[0] * 0.5, sz[1] * 0.5, sz[2] * 0.5
        bot = [_vadd(c, _rot(p, *rot)) for p in ((-hx, -hy, -hz), (hx, -hy, -hz), (hx, hy, -hz), (-hx, hy, -hz))]
        top = [_vadd(c, _rot(p, *rot)) for p in ((-hx * tx, -hy * ty, hz), (hx * tx, -hy * ty, hz), (hx * tx, hy * ty, hz), (-hx * tx, hy * ty, hz))]
        self.loft([bot, top], mi)

    def pleated_cloak(self, z_top: float, z_bot: float, y_top: float, y_sweep: float, w_top: float, w_bot: float, cols: int = 6, rows: int = 4, fold: float = 0.09, th: float = 0.08, mi: int = 0) -> None:
        fr, bk = [], []
        for r in range(rows):
            v = r / float(rows - 1)
            z = z_top + (z_bot - z_top) * v
            w = w_top + (w_bot - w_top) * (v ** 0.85)
            f_row, b_row = [], []
            for c in range(cols):
                un = (c / float(cols - 1)) * 2.0 - 1.0
                x = un * w * 0.5
                y = y_top + y_sweep * (v ** 1.1) + fold * (0.3 + 0.7 * v) * math.sin(math.pi * 2.5 * un)
                f_row.append((x, y - th * 0.5, z))
                b_row.append((x, y + th * 0.5, z))
            fr.append(f_row); bk.append(b_row)
        sv = [p for row in fr for p in row] + [p for row in bk for p in row]
        bo = rows * cols
        fi = lambda r, c: r * cols + c
        bi = lambda r, c: bo + r * cols + c
        st: list[Tri] = []
        for r in range(rows - 1):
            for c in range(cols - 1):
                st += [(fi(r, c), fi(r, c + 1), fi(r + 1, c + 1)), (fi(r, c), fi(r + 1, c + 1), fi(r + 1, c))]
                st += [(bi(r, c), bi(r + 1, c + 1), bi(r, c + 1)), (bi(r, c), bi(r + 1, c), bi(r + 1, c + 1))]
        for r in range(rows - 1):
            st += [(fi(r, 0), fi(r + 1, 0), bi(r + 1, 0)), (fi(r, 0), bi(r + 1, 0), bi(r, 0))]
            st += [(fi(r, cols - 1), bi(r + 1, cols - 1), fi(r + 1, cols - 1)), (fi(r, cols - 1), bi(r, cols - 1), bi(r + 1, cols - 1))]
        for c in range(cols - 1):
            st += [(fi(0, c), bi(0, c + 1), fi(0, c + 1)), (fi(0, c), bi(0, c), bi(0, c + 1))]
            st += [(fi(rows - 1, c), fi(rows - 1, c + 1), bi(rows - 1, c + 1)), (fi(rows - 1, c), bi(rows - 1, c + 1), bi(rows - 1, c))]
        self.add_shell(sv, st, mi)

    def bounds(self) -> tuple[Vec3, Vec3]:
        return (
            (min(v[0] for v in self.verts), min(v[1] for v in self.verts), min(v[2] for v in self.verts)),
            (max(v[0] for v in self.verts), max(v[1] for v in self.verts), max(v[2] for v in self.verts)),
        )


# --------------------------- 3 Sculpted Gothic Knight Statues (mat 0 = carved stone, mat 1 = weathered iron trim) ---------------------------

def _add_oct_pedestal(m: MeshBuilder) -> float:
    """Beveled octagonal stepped stone pedestal sitting strictly at Z=0.0; returns top Z=2.6."""
    rot = math.pi / 8.0
    m.poly_prism((0.0, 0.0, 0.00), 1.95, 1.95, 0.34, segs=8, tx=0.94, ty=0.94, rot_z=rot, mi=0)
    m.poly_prism((0.0, 0.0, 0.34), 1.72, 1.72, 0.28, segs=8, tx=0.86, ty=0.86, rot_z=rot, mi=0)
    m.poly_prism((0.0, 0.0, 0.62), 1.38, 1.38, 1.54, segs=8, tx=0.96, ty=0.96, rot_z=rot, mi=0)
    m.poly_prism((0.0, 0.0, 2.16), 1.56, 1.56, 0.24, segs=8, tx=1.08, ty=1.08, rot_z=rot, mi=0)
    m.poly_prism((0.0, 0.0, 2.40), 1.66, 1.66, 0.20, segs=8, tx=0.96, ty=0.96, rot_z=rot, mi=0)
    # Recessed decorative iron collar trim
    m.poly_prism((0.0, 0.0, 1.96), 1.41, 1.41, 0.14, segs=8, tx=1.00, ty=1.00, rot_z=rot, mi=1)
    return 2.60


def _add_knight_core(m: MeshBuilder, z0: float, helm_style: str = "sallet", cloak_sweep: float = 0.62) -> None:
    """Shared sculpted armored knight anatomy (NO stacked boxes — tapered cuirass, pauldrons, greaves, pleated cloak)."""
    # Armored boots & tapered greaves (wide grounded heroic stance)
    for sgn in (-1.0, 1.0):
        m.taper_box((sgn * 0.44, -0.06, z0 + 0.18), (0.44, 0.72, 0.36), tx=0.82, ty=0.80, rot=(0.0, 0.0, sgn * 0.12), mi=0)
        m.tube([(sgn * 0.44, 0.02, z0 + 0.32), (sgn * 0.46, 0.06, z0 + 1.18), (sgn * 0.36, 0.02, z0 + 2.18)], [0.24, 0.26, 0.31], segs=6, mi=0)
        # Knee poleyn boss
        m.poly_prism((sgn * 0.46, -0.18, z0 + 1.14), 0.21, 0.16, 0.28, segs=6, tx=0.72, ty=0.72, mi=1)

    # Pleated armored waist tassets & sculpted hip skirt
    m.poly_prism((0.0, 0.02, z0 + 2.02), 0.88, 0.60, 0.62, segs=8, tx=0.78, ty=0.78, rot_z=math.pi / 8.0, mi=0)
    m.poly_prism((0.0, 0.02, z0 + 2.58), 0.70, 0.50, 0.24, segs=8, tx=1.06, ty=1.04, rot_z=math.pi / 8.0, mi=1)
    # Tapered front tabard strip
    m.taper_box((0.0, -0.50, z0 + 1.98), (0.44, 0.10, 1.32), tx=1.18, ty=0.85, rot=(0.08, 0.0, 0.0), mi=0)

    # Broad tapered gothic cuirass (chest narrows cleanly to waist, bevel ridge down sternum)
    m.poly_prism((0.0, 0.02, z0 + 2.80), 0.72, 0.52, 1.56, segs=8, tx=1.34, ty=1.18, rot_z=math.pi / 8.0, mi=0)
    m.taper_box((0.0, -0.56, z0 + 3.62), (0.28, 0.22, 1.24), tx=0.60, ty=0.72, rot=(-0.10, 0.0, 0.0), mi=1)
    # Gorget collar
    m.poly_prism((0.0, 0.0, z0 + 4.30), 0.52, 0.44, 0.34, segs=8, tx=0.78, ty=0.78, rot_z=math.pi / 8.0, mi=1)

    # Layered domed shoulder pauldrons
    for sgn in (-1.0, 1.0):
        m.taper_box((sgn * 1.12, 0.02, z0 + 4.18), (0.76, 0.88, 0.56), tx=0.68, ty=0.72, rot=(0.0, -sgn * 0.32, 0.0), mi=0)
        m.taper_box((sgn * 1.18, 0.02, z0 + 3.84), (0.64, 0.74, 0.28), tx=0.86, ty=0.84, rot=(0.0, -sgn * 0.20, 0.0), mi=1)

    # Draped pleated stone cloak behind shoulders down near pedestal top
    m.pleated_cloak(z_top=z0 + 4.24, z_bot=z0 + 0.52, y_top=0.58, y_sweep=cloak_sweep, w_top=1.78, w_bot=2.24, cols=6, rows=4, fold=0.09, th=0.09, mi=0)

    # Sculpted visored gothic helm
    if helm_style == "greathelm":
        m.poly_prism((0.0, 0.0, z0 + 4.58), 0.46, 0.50, 0.88, segs=8, tx=0.88, ty=0.86, rot_z=math.pi / 8.0, mi=0)
        m.poly_prism((0.0, 0.0, z0 + 5.44), 0.42, 0.46, 0.22, segs=8, tx=0.45, ty=0.45, rot_z=math.pi / 8.0, mi=0)
        m.taper_box((0.0, -0.44, z0 + 5.04), (0.62, 0.14, 0.10), tx=0.92, ty=0.8, mi=1)
        m.taper_box((0.0, -0.45, z0 + 4.92), (0.14, 0.14, 0.44), tx=0.72, ty=0.8, mi=1)
    elif helm_style == "winged":
        m.poly_prism((0.0, 0.0, z0 + 4.58), 0.45, 0.52, 0.90, segs=8, tx=0.72, ty=0.78, rot_z=math.pi / 8.0, mi=0)
        m.taper_box((0.0, -0.48, z0 + 4.96), (0.42, 0.24, 0.34), tx=0.55, ty=0.55, rot=(0.24, 0.0, 0.0), mi=1)
        for sgn in (-1.0, 1.0):
            m.taper_box((sgn * 0.54, 0.08, z0 + 5.38), (0.16, 0.46, 0.92), tx=0.45, ty=0.52, rot=(-0.22, -sgn * 0.34, 0.0), mi=1)
    else:  # sallet with dorsal ridge crest
        m.poly_prism((0.0, 0.02, z0 + 4.56), 0.44, 0.52, 0.92, segs=8, tx=0.72, ty=0.76, rot_z=math.pi / 8.0, mi=0)
        m.taper_box((0.0, 0.18, z0 + 4.74), (0.58, 0.54, 0.28), tx=0.82, ty=0.65, rot=(-0.45, 0.0, 0.0), mi=0)
        m.taper_box((0.0, -0.44, z0 + 4.96), (0.48, 0.26, 0.32), tx=0.48, ty=0.50, rot=(0.22, 0.0, 0.0), mi=1)
        m.taper_box((0.0, 0.04, z0 + 5.56), (0.12, 0.62, 0.34), tx=0.45, ty=0.65, mi=1)


def build_knight_statue_a() -> MeshBuilder:
    """Sword-Planted Vigilant: hands folded over pommel of greatsword planted between boots."""
    m = MeshBuilder()
    z0 = _add_oct_pedestal(m)
    _add_knight_core(m, z0, helm_style="sallet", cloak_sweep=0.58)
    # Arms angled inward to rest atop sword pommel centered front
    for sgn in (-1.0, 1.0):
        m.tube([(sgn * 1.12, 0.0, z0 + 3.92), (sgn * 0.98, -0.46, z0 + 3.16), (sgn * 0.20, -0.92, z0 + 2.86)], [0.22, 0.20, 0.16], segs=6, mi=0)
    # Planted stone/iron greatsword from pedestal top (z0) up to pommel (z0+3.28)
    m.taper_box((0.0, -0.92, z0 + 1.16), (0.28, 0.10, 2.32), tx=1.18, ty=1.0, mi=1)
    m.taper_box((0.0, -0.92, z0 + 2.36), (1.08, 0.16, 0.16), tx=0.88, ty=0.85, mi=1)
    m.tube([(0.0, -0.92, z0 + 2.44), (0.0, -0.92, z0 + 3.06)], [0.09, 0.09], segs=6, mi=1)
    m.poly_prism((0.0, -0.92, z0 + 3.04), 0.17, 0.17, 0.24, segs=6, tx=0.72, ty=0.72, mi=1)
    return m


def build_knight_statue_b() -> MeshBuilder:
    """Shield-Bearing Sentinel: tall heater shield braced left, broadsword resting right."""
    m = MeshBuilder()
    z0 = _add_oct_pedestal(m)
    _add_knight_core(m, z0, helm_style="greathelm", cloak_sweep=0.68)
    # Left arm braced behind tall heater shield
    m.tube([(-1.12, 0.0, z0 + 3.92), (-1.22, -0.36, z0 + 3.06), (-0.88, -0.78, z0 + 2.66)], [0.22, 0.20, 0.16], segs=6, mi=0)
    # Sculpted curved-profile heater shield resting on pedestal
    m.taper_box((-0.92, -0.94, z0 + 1.56), (1.18, 0.18, 2.46), tx=1.16, ty=1.0, rot=(0.0, 0.0, 0.26), mi=0)
    m.taper_box((-0.92, -0.98, z0 + 1.56), (0.20, 0.18, 2.28), tx=0.80, ty=0.80, rot=(0.0, 0.0, 0.26), mi=1)
    m.taper_box((-0.92, -0.98, z0 + 1.94), (1.02, 0.18, 0.20), tx=0.90, ty=0.80, rot=(0.0, 0.0, 0.26), mi=1)
    # Right arm holding resting broadsword slightly outward
    m.tube([(1.12, 0.0, z0 + 3.92), (1.28, -0.22, z0 + 2.98), (1.22, -0.58, z0 + 2.38)], [0.22, 0.20, 0.16], segs=6, mi=0)
    m.taper_box((1.22, -0.60, z0 + 1.18), (0.24, 0.10, 2.18), tx=1.10, ty=1.0, mi=1)
    m.taper_box((1.22, -0.60, z0 + 2.28), (0.84, 0.14, 0.14), tx=0.85, ty=0.85, mi=1)
    m.tube([(1.22, -0.60, z0 + 2.35), (1.22, -0.60, z0 + 2.86)], [0.08, 0.08], segs=6, mi=1)
    return m


def build_knight_statue_c() -> MeshBuilder:
    """Halberd-and-Lantern Ascendant: winged helm, planted tall halberd right, stone lantern left."""
    m = MeshBuilder()
    z0 = _add_oct_pedestal(m)
    _add_knight_core(m, z0, helm_style="winged", cloak_sweep=0.72)
    # Right arm raised to grip tall planted halberd shaft
    m.tube([(1.12, 0.0, z0 + 3.92), (1.36, -0.26, z0 + 3.32), (1.32, -0.56, z0 + 3.96)], [0.22, 0.20, 0.16], segs=6, mi=0)
    m.tube([(1.32, -0.56, z0 + 0.02), (1.32, -0.56, z0 + 6.45)], [0.085, 0.075], segs=6, mi=1)
    # Crescent halberd axe head + spear tip
    m.taper_box((1.62, -0.56, z0 + 5.78), (0.58, 0.10, 0.96), tx=1.22, ty=0.75, rot=(0.0, -0.18, 0.0), mi=1)
    m.taper_box((1.32, -0.56, z0 + 6.72), (0.18, 0.10, 0.68), tx=0.22, ty=0.45, mi=1)
    # Left arm holding hanging stone lantern
    m.tube([(-1.12, 0.0, z0 + 3.92), (-1.28, -0.44, z0 + 3.38), (-1.18, -0.84, z0 + 3.74)], [0.22, 0.20, 0.16], segs=6, mi=0)
    m.poly_prism((-1.18, -0.84, z0 + 3.04), 0.24, 0.24, 0.56, segs=6, tx=0.88, ty=0.88, mi=1)
    m.poly_prism((-1.18, -0.84, z0 + 3.60), 0.28, 0.28, 0.20, segs=6, tx=0.35, ty=0.35, mi=1)
    return m


# --------------------------- Calmer 512x512 PBR Maps (ALL roughness strictly grayscale ct=0!) ---------------------------

def _hash2(x: int, y: int, s: int) -> float:
    n = (x * 374761393 + y * 668265263 + s * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFFFF) / float(0xFFFFFF)


def _tnoise(u: float, v: float, p: int, s: int) -> float:
    gx, gy = u * p, v * p
    x0, y0 = int(math.floor(gx)), int(math.floor(gy))
    fx, fy = gx - x0, gy - y0
    sx, sy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    x1, y1 = (x0 + 1) % p, (y0 + 1) % p
    x0, y0 = x0 % p, y0 % p
    return (
        (_hash2(x0, y0, s) * (1 - sx) + _hash2(x1, y0, s) * sx) * (1 - sy)
        + (_hash2(x0, y1, s) * (1 - sx) + _hash2(x1, y1, s) * sx) * sy
    )


def _encode_png(w: int, h: int, ct: int, rows: Sequence[bytes]) -> bytes:
    ch = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    return (
        b"\x89PNG\r\n\x1a\n"
        + ch(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, ct, 0, 0, 0))
        + ch(b"IDAT", zlib.compress(b"".join(b"\x00" + r for r in rows), 6))
        + ch(b"IEND", b"")
    )


def generate_pbr_maps(size: int = 512) -> dict[str, bytes]:
    """Generate calmer wood/cloth/statue-stone albedo + TRUE grayscale (ct=0) matte roughness + normal."""
    out: dict[str, bytes] = {}

    # 1. Calmer weathered dark-oak wood (low stripe variance, matte roughness 0.72-0.88)
    w_alb, w_rgh = [], []
    for y in range(size):
        v = y / float(size)
        ar, rr = bytearray(size * 3), bytearray(size)
        # Soft plank seam every 1/4 height (gentle dark crease, NOT harsh zebra stripes!)
        seam = min(abs((v * 4.0) % 1.0), 1.0 - abs((v * 4.0) % 1.0))
        seam_f = 0.86 if seam < 0.015 else 1.0
        for x in range(size):
            u = x / float(size)
            n = _tnoise(u, v, 4, 11) * 0.55 + _tnoise(u, v, 12, 23) * 0.30 + _tnoise(u, v, 24, 37) * 0.15
            # Very soft stretched grain (never harsh stripes)
            grain = _tnoise(u, v * 4.0, 8, 41) * 0.5 + 0.5
            m = (0.86 + 0.16 * n + 0.06 * (grain - 0.5)) * seam_f
            i3 = x * 3
            ar[i3] = max(0, min(255, int(round(78 * m))))
            ar[i3 + 1] = max(0, min(255, int(round(58 * m))))
            ar[i3 + 2] = max(0, min(255, int(round(46 * m))))
            # Grayscale matte roughness 0.72..0.88 -> 184..224
            rr[x] = max(180, min(230, int(round(186 + 34 * (1.0 - grain * 0.4) * (1.0 - n * 0.3)))))
        w_alb.append(bytes(ar)); w_rgh.append(bytes(rr))
    out["lobby_c_wood_albedo.png"] = _encode_png(size, size, 2, w_alb)
    out["lobby_c_wood_roughness.png"] = _encode_png(size, size, 0, w_rgh)

    # 2. Calmer deep plum-burgundy woven cloth (low variance, matte roughness 0.80-0.94)
    c_alb, c_rgh = [], []
    for y in range(size):
        v = y / float(size)
        ar, rr = bytearray(size * 3), bytearray(size)
        for x in range(size):
            u = x / float(size)
            n = _tnoise(u, v, 4, 53) * 0.55 + _tnoise(u, v, 10, 67) * 0.35 + _tnoise(u, v, 20, 79) * 0.10
            weave = ((math.sin(u * math.tau * 32.0) * math.sin(v * math.tau * 32.0)) * 0.5 + 0.5) * 0.045
            m = 0.88 + 0.18 * n + weave
            i3 = x * 3
            ar[i3] = max(0, min(255, int(round(86 * m))))
            ar[i3 + 1] = max(0, min(255, int(round(48 * m))))
            ar[i3 + 2] = max(0, min(255, int(round(62 * m))))
            # Grayscale matte roughness 0.80..0.94 -> 204..240
            rr[x] = max(200, min(244, int(round(206 + 30 * (0.65 * n + 0.35 * (1.0 - weave * 10.0))))))
        c_alb.append(bytes(ar)); c_rgh.append(bytes(rr))
    out["lobby_c_cloth_albedo.png"] = _encode_png(size, size, 2, c_alb)
    out["lobby_c_cloth_roughness.png"] = _encode_png(size, size, 0, c_rgh)

    # 3. Weathered carved slate-limestone statue stone (mean ~84-90/255 readable under night lamps, grayscale roughness 0.68-0.86, crisp normal)
    hmap = [[0.0] * size for _ in range(size)]
    s_alb, s_rgh = [], []
    for y in range(size):
        v = y / float(size)
        ar, rr = bytearray(size * 3), bytearray(size)
        for x in range(size):
            u = x / float(size)
            n = _tnoise(u, v, 4, 97) * 0.50 + _tnoise(u, v, 8, 113) * 0.28 + _tnoise(u, v, 16, 131) * 0.14 + _tnoise(u, v, 32, 149) * 0.08
            hmap[y][x] = n
            m = 0.82 + 0.36 * n
            i3 = x * 3
            ar[i3] = max(0, min(255, int(round(84 * m))))
            ar[i3 + 1] = max(0, min(255, int(round(86 * m))))
            ar[i3 + 2] = max(0, min(255, int(round(98 * m))))
            # Grayscale matte stone roughness 0.68..0.86 -> 173..219
            rr[x] = max(168, min(224, int(round(176 + 42 * (1.0 - n * 0.65)))))
        s_alb.append(bytes(ar)); s_rgh.append(bytes(rr))

    s_nrm = []
    strength = 10.0
    for y in range(size):
        nr = bytearray(size * 3)
        ym, yp = (y - 1) % size, (y + 1) % size
        for x in range(size):
            xm, xp = (x - 1) % size, (x + 1) % size
            dx = (hmap[y][xp] - hmap[y][xm]) * strength
            dy = (hmap[yp][x] - hmap[ym][x]) * strength
            nx, ny, nz = _vnorm((-dx, -dy, 1.0))
            i3 = x * 3
            nr[i3] = max(0, min(255, int(round((nx * 0.5 + 0.5) * 255.0))))
            nr[i3 + 1] = max(0, min(255, int(round((ny * 0.5 + 0.5) * 255.0))))
            nr[i3 + 2] = max(0, min(255, int(round((nz * 0.5 + 0.5) * 255.0))))
        s_nrm.append(bytes(nr))

    out["lobby_c_statue_stone_albedo.png"] = _encode_png(size, size, 2, s_alb)
    out["lobby_c_statue_stone_roughness.png"] = _encode_png(size, size, 0, s_rgh)
    out["lobby_c_statue_stone_normal.png"] = _encode_png(size, size, 2, s_nrm)
    return out


# --------------------------- Software Z-Buffer Preview Renderer ---------------------------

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
    rim_col: RGB,
) -> list[list[RGB]]:
    img = [[bg_e] * w for _ in range(h)]
    zbuf = [[1e9] * w for _ in range(h)]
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
    cam_d = 18.0

    def proj(p: Vec3) -> tuple[float, float, float]:
        dx, dy, dz = p[0] - target[0], p[1] - target[1], p[2] - target[2]
        rx = dx * cy - dy * sy
        ry = dx * sy + dy * cy
        rz = dz * cp - ry * sp
        depth = dz * sp + ry * cp + cam_d
        persp = cam_d / max(1.5, depth)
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
            ef = 0.65 + 0.35 * ndk
            col = (_clamp01(rgb[0] * ef), _clamp01(rgb[1] * ef), _clamp01(rgb[2] * ef))
        else:
            lit = 0.28 + 0.72 * ndk + 0.26 * ndf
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
    # Crisp dark silhouette ink outline
    od_buf = [[0.0] * w for _ in range(h)]
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            zc = zbuf[y][x]
            if zc > 1e8: continue
            dmax = max(zbuf[y][x - 1] - zc, zbuf[y][x + 1] - zc, zbuf[y - 1][x] - zc, zbuf[y + 1][x] - zc)
            if dmax > 0.45:
                od_buf[y][x] = 0.50 if dmax > 100.0 else 0.24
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


def build_previews(out_dir: Path) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)
    pbr = generate_pbr_maps(512)
    tex_dir = out_dir / "textures"
    tex_dir.mkdir(exist_ok=True)
    for fn, data in pbr.items():
        (tex_dir / fn).write_bytes(data)

    knights = [
        ("knight_statue_a", build_knight_statue_a()),
        ("knight_statue_b", build_knight_statue_b()),
        ("knight_statue_c", build_knight_statue_c()),
    ]
    # 1. Knights + Calmer Materials Sheet (1536x768 RGB)
    W, H = 1536, 768
    cv = [bytearray([18, 20, 28] * W) for _ in range(H)]
    mats_k = [(_hex("#5C6272"), 0.14, 0.0), (_hex("#3A404E"), 0.72, 0.0)]
    for idx, (_nm, mb) in enumerate(knights):
        mn, mx = mb.bounds()
        cz = 0.5 * (mn[2] + mx[2])
        front = _render_mesh(mb.verts, mb.tris, mb.mat_ids, mats_k, 232, 430, _hex("#2A3142"), _hex("#10141E"), yaw=0.0, pitch=0.08, target=(0.0, 0.0, cz), scale_px=42.0, rim_col=_hex("#9CB4D8"))
        q34 = _render_mesh(mb.verts, mb.tris, mb.mat_ids, mats_k, 232, 430, _hex("#2A3142"), _hex("#10141E"), yaw=-0.62, pitch=0.14, target=(0.0, 0.0, cz), scale_px=42.0, rim_col=_hex("#9CB4D8"))
        ox = 28 + idx * 504
        _paste(cv, W, H, front, ox, 24)
        _paste(cv, W, H, q34, ox + 244, 24)

    swatch_order = [
        "lobby_c_wood_albedo.png", "lobby_c_wood_roughness.png",
        "lobby_c_cloth_albedo.png", "lobby_c_cloth_roughness.png",
        "lobby_c_statue_stone_albedo.png", "lobby_c_statue_stone_roughness.png",
        "lobby_c_statue_stone_normal.png",
    ]
    sw_sz, sx = 196, 28
    for fn in swatch_order:
        _paste_png_swatch(cv, W, H, pbr[fn], sx, 496, sw_sz, sw_sz)
        sx += sw_sz + 18

    (out_dir / "art12d_knights_and_materials_sheet.png").write_bytes(_encode_png(W, H, 2, [bytes(r) for r in cv]))

    # 2. COS-01 5 Halos & 5 Swords Review Sheet (1536x640 RGB — rendered straight from main's cos01_30_cosmetics.py!)
    HERE = Path(__file__).resolve().parent
    c1_mod = None
    for cand in (HERE, HERE.parent / "cos01_30_cosmetics"):
        if (cand / "cos01_main.py").exists():
            sys.path.insert(0, str(cand))
            import cos01_main as c1_mod  # type: ignore[import-not-found]
            break
        if (cand / "cos01_30_cosmetics.py").exists():
            sys.path.insert(0, str(cand))
            import cos01_30_cosmetics as c1_mod  # type: ignore[import-not-found]
            break
    if c1_mod is None:
        raise RuntimeError("cos01_main.py / cos01_30_cosmetics.py not found for preview rendering")

    halos = [s for s in c1_mod.COSMETICS if s.category == "halo"]
    swords = [s for s in c1_mod.COSMETICS if s.category == "sword_skin"]
    HW, HH = 1536, 640
    hcv = [bytearray([18, 19, 27] * HW) for _ in range(HH)]
    tw, th = 280, 280
    for idx, s in enumerate(halos[:5]):
        mb = s.mesh_builder()
        mn, mx = mb.bounds()
        ctr = ((mn[0] + mx[0]) * 0.5, (mn[1] + mx[1]) * 0.5, (mn[2] + mx[2]) * 0.5)
        span = max(mx[0] - mn[0], mx[1] - mn[1], mx[2] - mn[2], 1.0)
        mats = [(_hex(s.colors[0]), 0.25, 0.0), (_hex(s.colors[1]), 0.78, 0.0), (_hex(s.colors[2]), 0.0, 1.0)]
        ren = _render_mesh(mb.verts, mb.tris, mb.mat_ids, mats, tw, th, _hex("#2A2E40"), _hex("#11131C"), yaw=-0.38, pitch=0.22, target=ctr, scale_px=185.0 / span, rim_col=_hex(s.colors[2]))
        _paste(hcv, HW, HH, ren, 28 + idx * 300, 24)
    for idx, s in enumerate(swords[:5]):
        mb = s.mesh_builder()
        # Tilt diagonally 45 deg for heroic preview silhouette
        rv = [_rot(v, 0.0, math.pi * 0.24, 0.0) for v in mb.verts]
        xs = [v[0] for v in rv]; ys = [v[1] for v in rv]; zs = [v[2] for v in rv]
        ctr = ((min(xs) + max(xs)) * 0.5, (min(ys) + max(ys)) * 0.5, (min(zs) + max(zs)) * 0.5)
        span = max(max(xs) - min(xs), max(zs) - min(zs), 1.0)
        mats = [(_hex(s.colors[0]), 0.28, 0.0), (_hex(s.colors[1]), 0.80, 0.0), (_hex(s.colors[2]), 0.0, 1.0)]
        ren = _render_mesh(rv, mb.tris, mb.mat_ids, mats, tw, th, _hex("#2D2638"), _hex("#12101A"), yaw=-0.22, pitch=0.10, target=ctr, scale_px=210.0 / span, rim_col=_hex(s.colors[2]))
        _paste(hcv, HW, HH, ren, 28 + idx * 300, 332)

    (out_dir / "cos01_halos_swords_sheet.png").write_bytes(_encode_png(HW, HH, 2, [bytes(r) for r in hcv]))
    manifest = {
        "statues": {nm: {"tris": len(mb.tris), "bounds": mb.bounds()} for nm, mb in knights},
        "textures": {fn: {"bytes": len(d), "roughnessGrayscale": fn.endswith("_roughness.png")} for fn, d in pbr.items()},
        "cos01Halos": [s.cosmetic_id for s in halos],
        "cos01Swords": [s.cosmetic_id for s in swords],
        "containsFalseSummitReveal": False,
    }
    (out_dir / "art12d_manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")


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

    def make_mat(name: str, alb_fn: str | None, rgh_fn: str | None, nrm_fn: str | None, metallic: float, base_col: RGB) -> object:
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
        return mat

    mat_stone = make_mat("StatueStone", "lobby_c_statue_stone_albedo.png", "lobby_c_statue_stone_roughness.png", "lobby_c_statue_stone_normal.png", 0.08, (0.34, 0.35, 0.40))
    mat_iron = make_mat("StatueIron", None, "lobby_c_statue_stone_roughness.png", None, 0.72, (0.23, 0.25, 0.31))

    exp_dir = out_dir / "exports"
    exp_dir.mkdir(exist_ok=True)
    for name, mb in (
        ("knight_statue_a", build_knight_statue_a()),
        ("knight_statue_b", build_knight_statue_b()),
        ("knight_statue_c", build_knight_statue_c()),
    ):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(mb.verts, [], mb.tris)
        mesh.materials.append(mat_stone)
        mesh.materials.append(mat_iron)
        bm = bmesh.new()
        bm.from_mesh(mesh)
        uv_layer = bm.loops.layers.uv.verify()
        for f, mi in zip(bm.faces, mb.mat_ids):
            f.material_index = mi
            nx, ny, nz = abs(f.normal.x), abs(f.normal.y), abs(f.normal.z)
            for lp in f.loops:
                co = lp.vert.co
                lp[uv_layer].uv = (co.y * 0.3, co.z * 0.3) if nx >= ny and nx >= nz else ((co.x * 0.3, co.z * 0.3) if ny >= nz else (co.x * 0.3, co.y * 0.3))
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        bpy.ops.file.pack_all()
        bpy.ops.export_scene.gltf(filepath=str(exp_dir / f"{name}.glb"), export_format="GLB", export_yup=True)
        bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.meshes.remove(mesh)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--mode", choices=("preview", "blender"), default="preview")
    ap.add_argument("--out-dir", default="/tmp/ascend-test/art12d")
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:]
    a = ap.parse_args(argv)
    if a.mode == "preview":
        build_previews(Path(a.out_dir))
    else:
        export_blender(Path(a.out_dir))
    print(f"ART12D_{a.mode.upper()}_DONE: {a.out_dir}")


if __name__ == "__main__":
    main()
