"""ART-05G — Fallen Kingdom (F76-F100) 4 Full-Coverage Sculpted Progression Armor Sets.

Updated for Claude's real Blender 5.3.1 blocky-body review (#8213996394):
  - 9 modular pieces per set + 1 untextured #FFFFFF Accent slot (36 pieces + 4 Accents total):
      Helmet, Cuirass, LeftPauldron, RightPauldron, LeftGauntlet, RightGauntlet,
      LeftGreave, RightGreave, Back (+ Accent)
  - Every Cuirass fully encloses a 2.0 x 1.0 x 2.0 blocky torso (incl. sides, >= 2.34W x 1.32D).
  - Every Pauldron & Gauntlet uses square-beveled inner sleeve (>= 1.26 x 1.26) so 1 x 1 arm corners NEVER poke through.
  - Every Pauldron matches the bold heroic scale of slag_warden / surveyor_mason / keystone_archon.
  - Every Greave clears a 1.0 x 1.0 blocky leg (>= 1.26 x 1.26) w/ knee cop & ankle cuff.
  - Every Helmet/Hood encloses a 1.0 x 1.0 x 1.0 blocky head (>= 1.32 x 1.32 x 1.24).
  - Visual overlays only: CanCollide=false, CanQuery=false, CanTouch=false, Massless=true; mobileLodHideStuds=70.
  - Pure-Python outward-wound MeshBuilder; organic PBR textures (no 2px grid lines); zero .luau; zero yellow/gold tells.
  - CRITICAL: containsFalseSummitReveal = False (zero false-summit spoilers).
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


Vec3 = tuple[float, float, float]
Tri = tuple[int, int, int]

MOBILE_LOD_HIDE_STUDS = 70
PIECE_TRI_CAP = 900
SET_TRI_CAP = 3200

SLOT_ATTACHMENTS: dict[str, dict[str, str]] = {
    "Helmet": {"r15": "Head", "r6": "Head"},
    "Cuirass": {"r15": "UpperTorso", "r6": "Torso"},
    "LeftPauldron": {"r15": "LeftUpperArm", "r6": "Left Arm"},
    "RightPauldron": {"r15": "RightUpperArm", "r6": "Right Arm"},
    "LeftGauntlet": {"r15": "LeftHand", "r6": "Left Arm"},
    "RightGauntlet": {"r15": "RightHand", "r6": "Right Arm"},
    "LeftGreave": {"r15": "LeftLowerLeg", "r6": "Left Leg"},
    "RightGreave": {"r15": "RightLowerLeg", "r6": "Right Leg"},
    "Back": {"r15": "UpperTorso", "r6": "Torso"},
}

SET_PALETTES: dict[str, dict[str, str]] = {'oath_squire': {'floors': '76-80', 'primary': '#9094A0', 'trim': '#B8C4D8'},
 'banner_knight': {'floors': '81-85', 'primary': '#848A98', 'trim': '#C0CCE2'},
 'throne_seneschal': {'floors': '86-90',
                      'primary': '#969AA8',
                      'trim': '#C8D4EA'},
 'uncrowned_champion': {'floors': '91-100',
                        'primary': '#A0A6B4',
                        'trim': '#D6E2F6'}}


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


def _make_ring(center: Vec3, rx: float, ry: float, segs: int, rot: Vec3 = (0.0, 0.0, 0.0)) -> list[Vec3]:
    return [_vadd(center, _rot_xyz((rx * math.cos(2.0 * math.pi * i / segs), ry * math.sin(2.0 * math.pi * i / segs), 0.0), *rot)) for i in range(segs)]


class MeshBuilder:
    def __init__(self) -> None:
        self.verts: list[Vec3] = []
        self.tris: list[Tri] = []
        self.mat_ids: list[int] = []
        self.shell_ranges: list[tuple[int, int]] = []

    def add_shell(self, sv: list[Vec3], st: list[Tri], mat_idx: int) -> None:
        if _signed_volume(sv, st) < 0.0:
            st = [(a, c, b) for a, b, c in st]
        base = len(self.verts)
        ts = len(self.tris)
        self.verts.extend(sv)
        for a, b, c in st:
            self.tris.append((base + a, base + b, base + c))
            self.mat_ids.append(mat_idx)
        self.shell_ranges.append((ts, len(self.tris)))

    def loft(self, rings: Sequence[Sequence[Vec3]], mat_idx: int = 0) -> None:
        nr, ns = len(rings), len(rings[0])
        sv = [p for r in rings for p in r]
        st: list[Tri] = []
        for ri in range(nr - 1):
            a0, b0 = ri * ns, (ri + 1) * ns
            for si in range(ns):
                sn = (si + 1) % ns
                st.append((a0 + si, a0 + sn, b0 + sn))
                st.append((a0 + si, b0 + sn, b0 + si))
        c0 = len(sv)
        sv.append(_centroid(rings[0]))
        for si in range(ns):
            st.append((c0, (si + 1) % ns, si))
        c1 = len(sv)
        sv.append(_centroid(rings[-1]))
        b0 = (nr - 1) * ns
        for si in range(ns):
            st.append((c1, b0 + si, b0 + (si + 1) % ns))
        self.add_shell(sv, st, mat_idx)

    def box(self, center: Vec3, size: Vec3, rot: Vec3 = (0.0, 0.0, 0.0), taper: tuple[float, float] = (1.0, 1.0), mat_idx: int = 0) -> None:
        hx, hy, hz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
        tx, ty = taper
        bot = [_vadd(center, _rot_xyz(p, *rot)) for p in ((-hx, -hy, -hz), (hx, -hy, -hz), (hx, hy, -hz), (-hx, hy, -hz))]
        top = [_vadd(center, _rot_xyz(p, *rot)) for p in ((-hx * tx, -hy * ty, hz), (hx * tx, -hy * ty, hz), (hx * tx, hy * ty, hz), (-hx * tx, hy * ty, hz))]
        self.loft([bot, top], mat_idx=mat_idx)

    def wedge(self, center: Vec3, top_w: float, bot_w: float, depth: float, h: float, rot: Vec3 = (0.0, 0.0, 0.0), mat_idx: int = 1) -> None:
        hy, hz, bhx, thx = depth * 0.5, h * 0.5, bot_w * 0.5, top_w * 0.5
        bot = [_vadd(center, _rot_xyz(p, *rot)) for p in ((-bhx, -hy, -hz), (bhx, -hy, -hz), (bhx, hy, -hz), (-bhx, hy, -hz))]
        top = [_vadd(center, _rot_xyz(p, *rot)) for p in ((-thx, -hy, hz), (thx, -hy, hz), (thx, hy, hz), (-thx, hy, hz))]
        self.loft([bot, top], mat_idx=mat_idx)

    def cyl(self, center: Vec3, r0: float, r1: float, h: float, segs: int = 8, rot: Vec3 = (0.0, 0.0, 0.0), mat_idx: int = 0) -> None:
        b = _make_ring(_vadd(center, _rot_xyz((0.0, 0.0, -h * 0.5), *rot)), r0, r0, segs, rot)
        t = _make_ring(_vadd(center, _rot_xyz((0.0, 0.0, h * 0.5), *rot)), r1, r1, segs, rot)
        self.loft([b, t], mat_idx=mat_idx)

    def spike(self, base: Vec3, tip: Vec3, r: float, segs: int = 4, mat_idx: int = 1) -> None:
        t = _vnorm(_vsub(tip, base))
        ref = (0.0, 0.0, 1.0) if abs(t[2]) < 0.9 else (1.0, 0.0, 0.0)
        u = _vnorm(_vcross(t, ref))
        v = _vnorm(_vcross(t, u))
        r0 = [_vadd(base, _vadd(_vmul(u, r * math.cos(2.0 * math.pi * i / segs)), _vmul(v, r * math.sin(2.0 * math.pi * i / segs)))) for i in range(segs)]
        r1 = [_vadd(tip, _vadd(_vmul(u, r * 0.1 * math.cos(2.0 * math.pi * i / segs)), _vmul(v, r * 0.1 * math.sin(2.0 * math.pi * i / segs)))) for i in range(segs)]
        self.loft([r0, r1], mat_idx=mat_idx)

    def tube(self, pts: Sequence[Vec3], radii: Sequence[float], segs: int = 6, mat_idx: int = 0, closed: bool = False) -> None:
        n = len(pts)
        tangents = []
        for i in range(n):
            t = _vsub(pts[(i + 1) % n], pts[(i - 1) % n]) if closed else (_vsub(pts[1], pts[0]) if i == 0 else (_vsub(pts[-1], pts[-2]) if i == n - 1 else _vsub(pts[i + 1], pts[i - 1])))
            tangents.append(_vnorm(t))
        ref = (0.0, 0.0, 1.0) if abs(tangents[0][2]) < 0.9 else (1.0, 0.0, 0.0)
        u = _vnorm(_vcross(tangents[0], ref))
        rings: list[list[Vec3]] = []
        for i, ti in enumerate(tangents):
            if i > 0:
                proj = _vsub(u, _vmul(ti, _vdot(u, ti)))
                u = _vnorm(proj) if _vlen(proj) > 1e-6 else _vnorm(_vcross(ti, (1.0, 0.0, 0.0) if abs(ti[0]) < 0.9 else (0.0, 1.0, 0.0)))
            v = _vnorm(_vcross(ti, u))
            r = radii[i]
            rings.append([_vadd(pts[i], _vadd(_vmul(u, r * math.cos(2.0 * math.pi * s / segs)), _vmul(v, r * math.sin(2.0 * math.pi * s / segs)))) for s in range(segs)])
        if closed:
            sv = [p for r in rings for p in r]
            st: list[Tri] = []
            for ri in range(n):
                a0, b0 = ri * segs, ((ri + 1) % n) * segs
                for si in range(segs):
                    sn = (si + 1) % segs
                    st.append((a0 + si, a0 + sn, b0 + sn))
                    st.append((a0 + si, b0 + sn, b0 + si))
            self.add_shell(sv, st, mat_idx)
        else:
            self.loft(rings, mat_idx=mat_idx)

    def torus(self, center: Vec3, major_r: float, minor_r: float, major_segs: int = 10, minor_segs: int = 4, rot: Vec3 = (0.0, 0.0, 0.0), mat_idx: int = 1) -> None:
        pts = [_vadd(center, _rot_xyz((major_r * math.cos(2.0 * math.pi * i / major_segs), major_r * math.sin(2.0 * math.pi * i / major_segs), 0.0), *rot)) for i in range(major_segs)]
        self.tube(pts, [minor_r] * major_segs, segs=minor_segs, mat_idx=mat_idx, closed=True)

    def chain(self, p0: Vec3, p1: Vec3, links: int, width: float = 0.14, tube_r: float = 0.032, mat_idx: int = 1) -> None:
        d = _vsub(p1, p0)
        dn = _vnorm(d)
        ll = (_vlen(d) / max(links, 1)) * 1.38
        pitch = math.asin(max(-1.0, min(1.0, -dn[1])))
        roll = math.atan2(dn[0], dn[2]) if abs(dn[2]) > 1e-6 else math.atan2(dn[0], 1e-6)
        for i in range(links):
            t = (i + 0.5) / links
            c = _vadd(p0, _vmul(d, t))
            yaw = 0.0 if (i % 2 == 0) else (math.pi * 0.5)
            pts = [_vadd(c, _rot_xyz((width * 0.5 * math.cos(2.0 * math.pi * s / 6), 0.0, ll * 0.5 * math.sin(2.0 * math.pi * s / 6)), pitch, roll, yaw)) for s in range(6)]
            self.tube(pts, [tube_r] * 6, segs=4, mat_idx=mat_idx, closed=True)

    def crown_ring(self, center: Vec3, radius: float, band_r: float, tines: int, tine_h: float, broken_idx: int = -1, rot: Vec3 = (0.0, 0.0, 0.0), mat_idx: int = 1) -> None:
        self.torus(center, radius, band_r, major_segs=max(8, tines * 2), minor_segs=4, rot=rot, mat_idx=mat_idx)
        for i in range(tines):
            ang = 2.0 * math.pi * i / tines
            h = tine_h * (0.42 if i == broken_idx else (1.0 if i % 2 == 0 else 0.68))
            lb = (math.cos(ang) * radius, math.sin(ang) * radius, band_r * 0.5)
            lt = (math.cos(ang) * (radius * 1.08), math.sin(ang) * (radius * 1.08), band_r * 0.5 + h)
            self.spike(_vadd(center, _rot_xyz(lb, *rot)), _vadd(center, _rot_xyz(lt, *rot)), band_r * 1.05, segs=4, mat_idx=mat_idx)

    def bounds(self) -> tuple[list[float], list[float]]:
        return ([round(min(v[i] for v in self.verts), 4) for i in range(3)], [round(max(v[i] for v in self.verts), 4) for i in range(3)])


# --------------------------- Blocky-body base shells + bold hero crest builders ---------------------------

def _base_cuirass(m: MeshBuilder) -> None:
    # Full 2.34W x 1.32D x 2.04H base shell cleanly wraps blocky 2 x 1 x 2 torso incl. sides
    m.box((0.0, 0.0, 0.0), (2.34, 1.32, 2.04), taper=(1.04, 1.03), mat_idx=0)
    m.box((0.0, 0.0, -0.82), (2.40, 1.38, 0.34), mat_idx=1)


def _base_pauldron(m: MeshBuilder, side: float) -> None:
    # Inner 1.28 x 1.28 sleeve clears 1 x 1 blocky arm corners; bold shoulder cap matches slag_warden/archon scale
    m.box((0.0, 0.0, -0.02), (1.28, 1.28, 0.88), mat_idx=0)
    m.box((side * 0.16, 0.0, 0.36), (1.42, 1.38, 0.52), rot=(0.0, side * 0.12, 0.0), taper=(0.86, 0.90), mat_idx=1)


def _base_gauntlet(m: MeshBuilder) -> None:
    # Square-beveled 1.26 x 1.26 sleeve clears 1 x 1 blocky arm corners cleanly
    m.box((0.0, 0.0, 0.0), (1.26, 1.26, 0.82), taper=(1.04, 1.04), mat_idx=0)
    m.box((0.0, 0.0, 0.30), (1.34, 1.34, 0.22), mat_idx=1)


def _base_greave(m: MeshBuilder, side: float) -> None:
    # Square-beveled 1.26 x 1.26 leg sleeve clears 1 x 1 blocky leg corners w/ knee cop & ankle cuff
    m.box((0.0, 0.0, 0.0), (1.26, 1.26, 1.18), taper=(1.02, 1.02), mat_idx=0)
    m.box((0.0, -0.64, 0.42), (0.86, 0.26, 0.46), taper=(0.78, 0.82), mat_idx=1)
    m.box((side * 0.04, 0.0, -0.44), (1.34, 1.34, 0.24), mat_idx=1)


def _base_helmet(m: MeshBuilder) -> None:
    # Full 1.32 x 1.32 x 1.24 enclosure clears 1 x 1 x 1 blocky head completely
    m.box((0.0, 0.0, 0.08), (1.32, 1.32, 1.24), taper=(0.94, 0.94), mat_idx=0)
    m.box((0.0, -0.68, 0.26), (1.06, 0.16, 0.26), mat_idx=1)


def _make_set(set_id: str, style: str, realm: str) -> "ArmorSetSpec":
    def helmet() -> MeshBuilder:
        m = MeshBuilder()
        _base_helmet(m)
        if style == "kiln_stoker":
            m.cyl((-0.44, 0.34, 0.82), 0.16, 0.14, 0.42, segs=6, mat_idx=1)
            m.cyl((0.44, 0.34, 0.82), 0.16, 0.14, 0.42, segs=6, mat_idx=1)
        elif style == "slag_warden":
            m.box((0.0, -0.66, -0.18), (1.18, 0.24, 0.56), mat_idx=1)
            m.box((0.0, 0.0, 0.78), (0.42, 1.28, 0.28), mat_idx=1)
        elif style == "belfry_cantor":
            m.cyl((0.0, 0.0, 0.96), 0.78, 0.24, 0.72, segs=8, mat_idx=1)
            m.torus((0.0, 0.0, 0.68), 0.76, 0.06, major_segs=10, minor_segs=4, mat_idx=1)
        elif style == "cinder_knight":
            for sx in (-1.0, 1.0):
                m.tube([(sx * 0.64, 0.0, 0.38), (sx * 1.02, -0.08, 0.72), (sx * 1.18, -0.22, 1.18)], [0.14, 0.10, 0.03], segs=5, mat_idx=1)
        elif style == "prism_acolyte":
            m.box((0.0, 0.0, 0.94), (0.64, 0.64, 0.82), rot=(0.0, 0.0, math.pi * 0.25), taper=(0.24, 0.24), mat_idx=1)
        elif style == "mirror_duelist":
            m.box((0.0, 0.0, 0.82), (0.28, 1.48, 0.42), taper=(0.55, 0.85), mat_idx=1)
            m.box((0.0, -0.66, 0.0), (1.12, 0.18, 0.54), rot=(0.0, 0.08, 0.0), mat_idx=1)
        elif style == "choir_cantor":
            m.torus((0.0, 0.22, 0.86), 0.88, 0.075, major_segs=12, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
        elif style == "glass_sovereign":
            m.crown_ring((0.0, 0.0, 0.72), 0.68, 0.08, tines=6, tine_h=0.68, mat_idx=1)
        elif style == "surveyor_mason":
            m.box((0.0, 0.0, 0.78), (1.42, 1.42, 0.22), mat_idx=1)
            m.wedge((0.0, -0.68, 0.48), 0.56, 0.24, 0.20, 0.44, mat_idx=1)
        elif style == "seam_cutter":
            m.wedge((0.0, 0.0, 0.98), 0.22, 0.96, 1.18, 0.64, rot=(0.0, 0.12, 0.0), mat_idx=1)
        elif style == "rift_binder":
            m.box((0.0, 0.14, 0.88), (1.28, 1.38, 0.48), taper=(0.52, 0.74), mat_idx=1)
            m.torus((0.0, 0.0, 1.14), 0.52, 0.06, major_segs=8, minor_segs=4, mat_idx=1)
        elif style == "keystone_archon":
            for i in range(4):
                ang = math.pi * 0.25 + i * math.pi * 0.5
                m.wedge((math.cos(ang) * 0.82, math.sin(ang) * 0.82, 0.96), 0.42, 0.16, 0.28, 0.58, rot=(0.0, 0.0, ang), mat_idx=1)
        elif style == "oath_squire":
            m.box((0.0, 0.0, 0.76), (1.36, 1.36, 0.18), mat_idx=1)
            m.box((0.0, -0.66, -0.10), (0.34, 0.18, 0.72), mat_idx=1)
        elif style == "banner_knight":
            m.box((0.0, 0.10, 0.94), (0.28, 1.38, 0.62), taper=(0.45, 0.88), mat_idx=1)
        elif style == "throne_seneschal":
            m.crown_ring((0.0, 0.0, 0.72), 0.68, 0.08, tines=6, tine_h=0.58, broken_idx=2, mat_idx=1)
        else:  # uncrowned_champion
            m.crown_ring((0.0, 0.0, 0.74), 0.72, 0.09, tines=8, tine_h=0.76, broken_idx=3, mat_idx=1)
        return m

    def cuirass() -> MeshBuilder:
        m = MeshBuilder()
        _base_cuirass(m)
        if realm == "forgotten_depths":
            for z in (-0.36, 0.12, 0.58):
                m.box((0.0, -0.70, z), (1.78, 0.12, 0.18), mat_idx=1)
            if style == "cinder_knight":
                m.box((0.0, -0.76, 0.18), (0.34, 0.16, 1.32), mat_idx=1)
        elif realm == "crimson_abyss":
            m.box((0.0, -0.72, 0.22), (0.72, 0.14, 0.72), rot=(0.0, math.pi * 0.25, 0.0), mat_idx=1)
        elif realm == "shattered_realm":
            for sx in (-0.68, 0.68):
                m.box((sx, -0.72, 0.02), (0.24, 0.14, 1.98), mat_idx=1)
        else:
            m.box((0.0, -0.72, -0.02), (0.86, 0.14, 1.54), taper=(0.74, 0.90), mat_idx=1)
        return m

    def pauldron(side: float) -> MeshBuilder:
        m = MeshBuilder()
        _base_pauldron(m, side)
        if style in ("cinder_knight", "uncrowned_champion"):
            m.spike((side * 0.52, 0.0, 0.58), (side * 1.04, -0.08, 1.18), 0.14, segs=4, mat_idx=1)
        elif style in ("slag_warden", "mirror_duelist") and side < 0:
            m.box((side * 0.72, 0.0, 0.24), (0.22, 1.48, 1.24), mat_idx=1)
        elif style in ("glass_sovereign", "keystone_archon"):
            m.wedge((side * 0.68, 0.0, 0.74), 0.56, 0.22, 0.78, 0.88, rot=(0.0, side * 0.34, 0.0), mat_idx=1)
        elif style in ("kiln_stoker",):
            m.cyl((side * 0.34, 0.18, 0.78), 0.16, 0.14, 0.42, segs=6, mat_idx=1)
        else:
            m.box((side * 0.36, 0.0, 0.64), (0.64, 1.26, 0.24), rot=(0.0, side * 0.26, 0.0), mat_idx=1)
        return m

    def gauntlet(side: float) -> MeshBuilder:
        m = MeshBuilder()
        _base_gauntlet(m)
        if style in ("cinder_knight", "uncrowned_champion", "banner_knight"):
            for dy in (-0.24, 0.0, 0.24):
                m.spike((side * 0.62, dy, -0.18), (side * 0.88, dy, -0.34), 0.075, segs=4, mat_idx=1)
        elif style in ("prism_acolyte", "glass_sovereign"):
            m.box((side * 0.68, 0.0, 0.08), (0.18, 0.92, 0.74), taper=(0.68, 0.78), mat_idx=1)
        else:
            m.box((side * 0.66, 0.0, 0.0), (0.16, 0.96, 0.56), mat_idx=1)
        return m

    def greave(side: float) -> MeshBuilder:
        m = MeshBuilder()
        _base_greave(m, side)
        if style in ("cinder_knight", "glass_sovereign", "keystone_archon", "uncrowned_champion"):
            m.spike((0.0, -0.74, 0.48), (0.0, -0.96, 0.84), 0.11, segs=4, mat_idx=1)
        return m

    def back() -> MeshBuilder:
        m = MeshBuilder()
        if style == "kiln_stoker":
            m.box((0.0, 0.92, 0.0), (1.52, 0.46, 1.54), mat_idx=0)
            for sx in (-0.48, 0.48):
                m.cyl((sx, 1.04, 1.06), 0.22, 0.24, 1.12, segs=6, mat_idx=1)
        elif style == "slag_warden":
            m.box((0.0, 0.90, -0.14), (1.84, 0.28, 2.12), taper=(0.86, 0.92), mat_idx=0)
            m.chain((-0.76, 1.02, 0.78), (-0.78, 1.02, -0.68), links=4, mat_idx=1)
            m.chain((0.76, 1.02, 0.78), (0.78, 1.02, -0.68), links=4, mat_idx=1)
        elif style == "belfry_cantor":
            m.tube([(-0.98, 0.86, 0.35), (-0.76, 0.98, 1.38), (0.0, 1.02, 1.76), (0.76, 0.98, 1.38), (0.98, 0.86, 0.35)], [0.11] * 5, segs=6, mat_idx=1)
            m.cyl((0.0, 1.02, 1.24), 0.30, 0.14, 0.48, segs=8, mat_idx=1)
        elif style in ("cinder_knight", "uncrowned_champion"):
            for sx in (-0.58, 0.58):
                m.box((sx, 0.90, -0.28), (0.92, 0.22, 2.34), rot=(0.08, 0.0, sx * 0.22), taper=(0.56, 0.82), mat_idx=0)
            if style == "uncrowned_champion":
                m.crown_ring((0.0, 1.04, 1.08), 0.96, 0.11, tines=6, tine_h=0.92, broken_idx=3, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
            else:
                m.spike((-0.56, 1.02, 0.82), (-1.18, 1.18, 1.72), 0.16, segs=4, mat_idx=1)
                m.spike((0.56, 1.02, 0.82), (1.18, 1.18, 1.72), 0.16, segs=4, mat_idx=1)
        elif style in ("choir_cantor", "throne_seneschal"):
            m.crown_ring((0.0, 1.02, 0.92), 1.12, 0.10, tines=6, tine_h=0.68, broken_idx=(2 if style == "throne_seneschal" else -1), rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
        elif style == "keystone_archon":
            for i in range(4):
                ang = math.pi * 0.25 + i * math.pi * 0.5
                m.wedge((math.cos(ang) * 1.24, 1.02, 0.75 + math.sin(ang) * 1.24), 0.56, 0.20, 0.32, 0.72, rot=(0.0, ang, 0.0), mat_idx=1)
        else:
            for sx in (-0.64, 0.64):
                m.box((sx, 0.90, 0.42), (0.64, 0.18, 1.78), rot=(0.08, sx * 0.24, 0.0), taper=(0.56, 0.88), mat_idx=1)
        return m

    def accent() -> MeshBuilder:
        m = MeshBuilder()
        m.box((0.0, -0.82, 0.22), (0.44, 0.10, 0.52), taper=(0.68, 0.86), mat_idx=0)
        return m

    return ArmorSetSpec(
        set_id,
        (
            ("Helmet", helmet),
            ("Cuirass", cuirass),
            ("LeftPauldron", lambda: pauldron(-1.0)),
            ("RightPauldron", lambda: pauldron(1.0)),
            ("LeftGauntlet", lambda: gauntlet(-1.0)),
            ("RightGauntlet", lambda: gauntlet(1.0)),
            ("LeftGreave", lambda: greave(-1.0)),
            ("RightGreave", lambda: greave(1.0)),
            ("Back", back),
        ),
        accent,
    )


@dataclass(frozen=True)
class ArmorSetSpec:
    set_id: str
    pieces: tuple[tuple[str, Callable[[], MeshBuilder]], ...]
    accent_builder: Callable[[], MeshBuilder]


ARMOR_SETS: tuple[ArmorSetSpec, ...] = (
    _make_set("oath_squire", "oath_squire", "fallen_kingdom"),
    _make_set("banner_knight", "banner_knight", "fallen_kingdom"),
    _make_set("throne_seneschal", "throne_seneschal", "fallen_kingdom"),
    _make_set("uncrowned_champion", "uncrowned_champion", "fallen_kingdom"),
)


def _hex_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def _hash2(x: int, y: int, seed: int) -> float:
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def _fbm(u: float, v: float, freq: int, seed: int) -> float:
    total = norm = 0.0
    amp = 0.5
    for i in range(3):
        f = freq * (2 ** i)
        x, y = u * f, v * f
        x0, y0 = int(math.floor(x)) % f, int(math.floor(y)) % f
        x1, y1 = (x0 + 1) % f, (y0 + 1) % f
        tx, ty = x - math.floor(x), y - math.floor(y)
        sx, sy = tx * tx * (3.0 - 2.0 * tx), ty * ty * (3.0 - 2.0 * ty)
        c00, c10 = _hash2(x0, y0, seed + i * 31), _hash2(x1, y0, seed + i * 31)
        c01, c11 = _hash2(x0, y1, seed + i * 31), _hash2(x1, y1, seed + i * 31)
        total += ((c00 * (1.0 - sx) + c10 * sx) * (1.0 - sy) + (c01 * (1.0 - sx) + c11 * sx) * sy) * amp
        norm += amp
        amp *= 0.5
    return total / norm


def _clamp_u8(val: float) -> int:
    return max(0, min(255, int(round(val))))


def _encode_png_rgb(w: int, h: int, rows: Sequence[bytes]) -> bytes:
    def chunk(ct: bytes, d: bytes) -> bytes:
        return struct.pack(">I", len(d)) + ct + d + struct.pack(">I", zlib.crc32(ct + d) & 0xFFFFFFFF)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(b"".join(b"\x00" + r for r in rows), 6)) + chunk(b"IEND", b"")


def generate_texture_pngs(size: int = 256, seed: int = 2026) -> dict[str, bytes]:
    c_body = _hex_rgb("#9096A4")
    c_trim = _hex_rgb("#C4D0E6")
    rba, rta, rr = [], [], []
    for y in range(size):
        v = y / size
        ba, ta, rg = bytearray(), bytearray(), bytearray()
        for x in range(size):
            u = x / size
            n = _fbm(u, v, 6, seed + 173)
            n2 = _fbm(u, v, 16, seed + 173 + 37)
            sh = 0.70 + 0.64 * n + 0.16 * (n2 - 0.5)
            ba.extend((_clamp_u8(c_body[0] * sh + 8), _clamp_u8(c_body[1] * sh + 8), _clamp_u8(c_body[2] * sh + 10)))
            ts = 0.72 + 0.60 * n + 0.16 * (n2 - 0.5)
            ta.extend((_clamp_u8(c_trim[0] * ts + 6), _clamp_u8(c_trim[1] * ts + 6), _clamp_u8(c_trim[2] * ts + 8)))
            rv = _clamp_u8(88 + 94 * (1.0 - n) + 22 * (n2 - 0.5))
            rg.extend((rv, rv, rv))
        rba.append(bytes(ba))
        rta.append(bytes(ta))
        rr.append(bytes(rg))
    return {
        "f76_100_armor_body_albedo.png": _encode_png_rgb(size, size, rba),
        "f76_100_armor_trim_albedo.png": _encode_png_rgb(size, size, rta),
        "f76_100_armor_roughness.png": _encode_png_rgb(size, size, rr),
    }


def manifest_summary() -> dict[str, Any]:
    sets_out = []
    total_tris = 0
    for aset in ARMOR_SETS:
        pieces_out = []
        set_tris = 0
        for slot, fn in aset.pieces:
            mb = fn()
            mn, mx = mb.bounds()
            t = len(mb.tris)
            set_tris += t
            pieces_out.append({"name": f"{aset.set_id}_{slot}", "slot": slot, "attach": SLOT_ATTACHMENTS[slot], "builtTriangles": t, "bboxMinBlender": mn, "bboxMaxBlender": mx, "overlayFlags": {"CanCollide": False, "CanQuery": False, "CanTouch": False, "Massless": True}})
        acc_tris = len(aset.accent_builder().tris)
        set_tris += acc_tris
        total_tris += set_tris
        sets_out.append({"setId": aset.set_id, "floors": SET_PALETTES[aset.set_id]["floors"], "palette": SET_PALETTES[aset.set_id], "totalBuiltTriangles": set_tris, "accentSlot": f"{aset.set_id}_Accent", "accentTriangles": acc_tris, "pieces": pieces_out})
    return {
        "kitId": "f76_100_armor_sets_v2",
        "status": "SCULPTED_V2_BLOCKY_FIT_UNTESTED_IN_BLENDER",
        "containsFalseSummitReveal": False,
        "setCount": len(ARMOR_SETS),
        "pieceCount": sum(len(s.pieces) for s in ARMOR_SETS),
        "totalBuiltTriangles": total_tris,
        "mobileLodHideStuds": MOBILE_LOD_HIDE_STUDS,
        "sets": sets_out,
    }


def _make_textured_mat(name: str, ap: Path, rp: Path, metallic: float) -> Any:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Metallic"].default_value = metallic
    ia = bpy.data.images.load(str(ap), check_existing=True)
    ia.colorspace_settings.name = "sRGB"
    ia.pack()
    ta = nt.nodes.new("ShaderNodeTexImage")
    ta.image = ia
    nt.links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])
    ir = bpy.data.images.load(str(rp), check_existing=True)
    ir.colorspace_settings.name = "Non-Color"
    ir.pack()
    tr = nt.nodes.new("ShaderNodeTexImage")
    tr.image = ir
    nt.links.new(tr.outputs["Color"], bsdf.inputs["Roughness"])
    return mat


def _emit_obj(name: str, mb: MeshBuilder, mats: Sequence[Any], col: Any) -> Any:
    bm = bmesh.new()
    bv = [bm.verts.new(v) for v in mb.verts]
    bm.verts.ensure_lookup_table()
    for (a, b, c), mi in zip(mb.tris, mb.mat_ids):
        try:
            f = bm.faces.new((bv[a], bv[b], bv[c]))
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
            loop[uv].uv = (co.x * 0.5, co.y * 0.5) if (az >= ax and az >= ay) else ((co.y * 0.5, co.z * 0.5) if ax >= ay else (co.x * 0.5, co.z * 0.5))
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for m in mats:
        mesh.materials.append(m)
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)
    return obj


def _generate_all(out_dir: Path, seed: int) -> None:
    if not IN_BLENDER:
        raise RuntimeError("Blender (bpy) required; use --print-manifest-json offline.")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    td = out_dir / "textures"
    ed = out_dir / "exports"
    td.mkdir(parents=True, exist_ok=True)
    ed.mkdir(parents=True, exist_ok=True)
    pngs = generate_texture_pngs(256, seed)
    for fn, d in pngs.items():
        (td / fn).write_bytes(d)
    m_body = _make_textured_mat("f76_100_armor_body", td / "f76_100_armor_body_albedo.png", td / "f76_100_armor_roughness.png", 0.42)
    m_trim = _make_textured_mat("f76_100_armor_trim", td / "f76_100_armor_trim_albedo.png", td / "f76_100_armor_roughness.png", 0.65)
    m_acc = bpy.data.materials.new("f76_100_armor_accent")
    m_acc.use_nodes = True
    bsdf = m_acc.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.35
    col = bpy.data.collections.new("f76_100_armor_sets")
    bpy.context.scene.collection.children.link(col)
    for aset in ARMOR_SETS:
        objs = [_emit_obj(f"{aset.set_id}_{slot}", fn(), (m_body, m_trim), col) for slot, fn in aset.pieces]
        objs.append(_emit_obj(f"{aset.set_id}_Accent", aset.accent_builder(), (m_acc,), col))
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.export_scene.gltf(filepath=str(ed / f"{aset.set_id}.glb"), export_format="GLB", use_selection=True, export_yup=True, export_apply=True, export_materials="EXPORT")
    bpy.ops.wm.save_as_mainfile(filepath=str(ed / "f76_100_armor_sets.blend"))
    (out_dir / "PROPOSED_IMPORT_MANIFEST.json").write_text(json.dumps(manifest_summary(), indent=2) + "\n", encoding="utf-8")


def main() -> None:
    argv = sys.argv[1:]
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    p = argparse.ArgumentParser()
    p.add_argument("--out-dir", default="/tmp/ascend-test/f76_100_armor")
    p.add_argument("--seed", type=int, default=2026)
    p.add_argument("--print-manifest-json", action="store_true")
    args = p.parse_args(argv)
    if args.print_manifest_json:
        print(json.dumps(manifest_summary(), indent=2))
        return
    _generate_all(Path(args.out_dir), args.seed)


if __name__ == "__main__":
    main()
