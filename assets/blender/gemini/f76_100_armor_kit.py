"""ART-05G — Fallen Kingdom (F76-F100) 4 Bespoke Black-Silhouette Armor Sets (V3).

Direct response to Claude's Blender 5.3.1 character review (#8214682171):
  - KEEPS every blocky-body inner clearance shell that passed fit check (2x1 torso, 1x1 arms/legs, 1x1x1 head).
  - Replaces generic suits w/ 4 unmistakably recognizable BLACK-SILHOUETTE sculpted designs per realm.
  - Material-distinct seamless textures: clean brushed metal plates, matte pleated cloth folds, chipped stone.
  - Visual overlays only: CanCollide=false, CanQuery=false, CanTouch=false, Massless=true; mobileLodHideStuds=70.
  - Pure-Python outward-wound MeshBuilder; zero .luau; zero deprecated yellow/gold enemy tell hexes.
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
PIECE_TRI_CAP = 1200
SET_TRI_CAP = 3800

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

    def hollow_revolve(self, outer: Sequence[Sequence[Vec3]], inner: Sequence[Sequence[Vec3]], mat_idx: int = 1) -> None:
        nr, ns = len(outer), len(outer[0])
        sv = [p for r in outer for p in r] + [p for r in inner for p in r]
        off = nr * ns
        st: list[Tri] = []
        for ri in range(nr - 1):
            a0, b0 = ri * ns, (ri + 1) * ns
            for si in range(ns):
                sn = (si + 1) % ns
                st.append((a0 + si, a0 + sn, b0 + sn))
                st.append((a0 + si, b0 + sn, b0 + si))
                st.append((off + a0 + si, off + b0 + sn, off + a0 + sn))
                st.append((off + a0 + si, off + b0 + si, off + b0 + sn))
        for si in range(ns):
            sn = (si + 1) % ns
            st.append((si, off + si, off + sn))
            st.append((si, off + sn, sn))
            t0 = (nr - 1) * ns
            st.append((t0 + si, t0 + sn, off + t0 + sn))
            st.append((t0 + si, off + t0 + sn, off + t0 + si))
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
        r1 = [_vadd(tip, _vadd(_vmul(u, r * 0.09 * math.cos(2.0 * math.pi * i / segs)), _vmul(v, r * 0.09 * math.sin(2.0 * math.pi * i / segs)))) for i in range(segs)]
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


# mat_idx: 0 = primary hammered metal plate, 1 = trim/stone/iron, 2 = matte cloth folds

def _inner_cuirass(m: MeshBuilder, mat_idx: int = 0) -> None:
    m.box((0.0, 0.0, 0.0), (2.34, 1.32, 2.04), taper=(1.03, 1.02), mat_idx=mat_idx)


def _inner_helmet(m: MeshBuilder, mat_idx: int = 0) -> None:
    m.box((0.0, 0.0, 0.08), (1.32, 1.32, 1.24), taper=(0.94, 0.94), mat_idx=mat_idx)


def _inner_sleeve(m: MeshBuilder, h: float = 0.84, mat_idx: int = 0) -> None:
    m.box((0.0, 0.0, 0.0), (1.26, 1.26, h), mat_idx=mat_idx)


def _inner_greave(m: MeshBuilder, mat_idx: int = 0) -> None:
    m.box((0.0, 0.0, 0.0), (1.26, 1.26, 1.18), mat_idx=mat_idx)


def _make_set(set_id: str) -> "ArmorSetSpec":
    def helmet() -> MeshBuilder:
        m = MeshBuilder()
        if set_id == "belfry_cantor":
            # HERO 1: GIANT HOLLOW FLARED BELFRY BELL IS THE HELMET!
            _inner_helmet(m, mat_idx=2)
            ob = [_make_ring((0.0, 0.0, -0.35), 1.12, 1.12, 14), _make_ring((0.0, 0.0, 0.25), 0.92, 0.92, 14), _make_ring((0.0, 0.0, 0.86), 0.72, 0.72, 14), _make_ring((0.0, 0.0, 1.28), 0.34, 0.34, 14)]
            ib = [_make_ring((0.0, 0.0, -0.32), 0.98, 0.98, 14), _make_ring((0.0, 0.0, 0.25), 0.78, 0.78, 14), _make_ring((0.0, 0.0, 0.84), 0.58, 0.58, 14), _make_ring((0.0, 0.0, 1.16), 0.22, 0.22, 14)]
            m.hollow_revolve(ob, ib, mat_idx=1)
            for rz, rr in ((0.0, 1.00), (0.58, 0.82)):
                m.torus((0.0, 0.0, rz), rr, 0.055, major_segs=14, minor_segs=4, mat_idx=1)
            m.torus((0.0, 0.0, 1.46), 0.22, 0.06, major_segs=8, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
        elif set_id == "kiln_stoker":
            _inner_helmet(m, mat_idx=0)
            m.cyl((0.0, 0.0, 0.76), 0.68, 0.42, 0.46, segs=8, mat_idx=1)
            m.tube([(0.0, -0.68, -0.05), (0.48, -0.78, -0.28), (0.68, -0.45, -0.42)], [0.16, 0.14, 0.12], segs=6, mat_idx=1)
        elif set_id == "slag_warden":
            _inner_helmet(m, mat_idx=0)
            m.box((0.0, -0.66, 0.16), (1.36, 0.34, 0.96), rot=(0.18, 0.0, 0.0), taper=(0.86, 0.82), mat_idx=1)
        elif set_id == "cinder_knight":
            _inner_helmet(m, mat_idx=0)
            # Sharp forward-pointed houndskull beak visor
            m.spike((0.0, -0.58, 0.10), (0.0, -1.62, -0.08), 0.48, segs=4, mat_idx=1)
            m.box((0.0, 0.18, 0.82), (0.22, 1.18, 0.38), taper=(0.55, 0.85), mat_idx=1)
        elif set_id == "prism_acolyte":
            # Deep swept-back pointed cowl hood (NOT a box helm)
            _inner_helmet(m, mat_idx=2)
            m.loft([_make_ring((0.0, 0.04, 0.56), 0.82, 0.94, 8), _make_ring((0.0, 0.52, 1.02), 0.64, 0.76, 8), _make_ring((0.0, 1.38, 1.24), 0.18, 0.22, 8)], mat_idx=2)
        elif set_id == "mirror_duelist":
            _inner_helmet(m, mat_idx=0)
            # Tall standing high-collar gorget sweeping high around jaw & ears
            m.loft([_make_ring((0.0, 0.08, -0.58), 0.96, 0.94, 8), _make_ring((0.0, 0.16, 0.22), 1.08, 1.04, 8)], mat_idx=1)
            m.box((0.0, -0.68, 0.22), (1.06, 0.16, 0.54), rot=(0.0, 0.12, 0.0), mat_idx=1)
        elif set_id == "choir_cantor":
            _inner_helmet(m, mat_idx=2)
            # Hanging pleated face veil draping straight down helmet front
            m.box((0.0, -0.78, -0.18), (1.16, 0.14, 1.36), taper=(1.08, 1.0), mat_idx=2)
            m.box((0.0, -0.76, 0.60), (1.38, 0.26, 0.24), mat_idx=1)
        elif set_id == "glass_sovereign":
            # HERO 2: Radiating jagged crystal shard crown atop sculpted helm
            _inner_helmet(m, mat_idx=0)
            for i in range(7):
                ang = -1.35 + i * 0.45
                sh = 1.65 - abs(i - 3) * 0.28
                m.spike((math.sin(ang) * 0.52, math.cos(ang) * 0.42 - 0.12, 0.62), (math.sin(ang) * 0.96, math.cos(ang) * 0.72 - 0.18, 0.62 + sh), 0.20, segs=4, mat_idx=1)
        elif set_id == "surveyor_mason":
            _inner_helmet(m, mat_idx=0)
            # Wide flat octagonal surveyor hat brim
            m.cyl((0.0, 0.0, 0.64), 1.32, 1.24, 0.18, segs=8, mat_idx=1)
            m.cyl((0.0, 0.0, 0.96), 0.68, 0.56, 0.52, segs=8, mat_idx=2)
        elif set_id == "seam_cutter":
            _inner_helmet(m, mat_idx=0)
            # Split asymmetric two-half fractured mask
            m.box((-0.38, -0.72, 0.16), (0.62, 0.22, 1.18), rot=(0.0, -0.14, 0.0), mat_idx=1)
            m.box((0.42, -0.72, 0.02), (0.62, 0.22, 1.18), rot=(0.0, 0.14, 0.0), mat_idx=1)
        elif set_id == "rift_binder":
            _inner_helmet(m, mat_idx=0)
            m.chain((-0.68, -0.68, 0.18), (0.68, -0.68, -0.04), links=3, width=0.22, tube_r=0.05, mat_idx=1)
        elif set_id == "keystone_archon":
            # HERO 3: Hovering sculpted keystone wedge directly above the bare helm
            _inner_helmet(m, mat_idx=0)
            m.wedge((0.0, 0.0, 1.48), 1.18, 0.56, 0.88, 1.06, mat_idx=1)
        elif set_id == "oath_squire":
            _inner_helmet(m, mat_idx=0)
            # Simple broad open kettle helm brim
            m.cyl((0.0, 0.0, 0.42), 1.02, 0.82, 0.24, segs=8, mat_idx=1)
        elif set_id == "banner_knight":
            _inner_helmet(m, mat_idx=0)
            # Visor faceplate + recessed horizontal eye slit + sweeping feathered crest plume
            m.box((0.0, -0.68, 0.26), (1.22, 0.18, 0.22), mat_idx=1)
            m.box((0.0, -0.69, 0.12), (1.04, 0.14, 0.11), mat_idx=2)
            m.box((0.0, -0.67, -0.22), (1.14, 0.18, 0.44), mat_idx=1)
            m.tube([(0.0, -0.18, 0.72), (0.0, 0.24, 1.42), (0.0, 1.02, 1.62), (0.0, 1.48, 0.88)], [0.22, 0.34, 0.28, 0.08], segs=6, mat_idx=2)
        elif set_id == "throne_seneschal":
            _inner_helmet(m, mat_idx=0)
            # Recessed masked eye slit + towering gothic chair-back high collar behind head
            m.box((0.0, -0.68, 0.32), (1.24, 0.18, 0.20), mat_idx=1)
            m.box((0.0, -0.69, 0.16), (1.02, 0.14, 0.11), mat_idx=2)
            m.box((0.0, 0.74, 0.68), (1.76, 0.28, 2.38), taper=(0.76, 1.0), mat_idx=1)
            m.spike((-0.62, 0.74, 1.86), (-0.68, 0.74, 2.52), 0.16, segs=4, mat_idx=1)
            m.spike((0.62, 0.74, 1.86), (0.68, 0.74, 2.52), 0.16, segs=4, mat_idx=1)
        else:  # uncrowned_champion — HERO 4: BARE SCARRED HELM (NO crown on head!)
            _inner_helmet(m, mat_idx=0)
            m.box((0.0, -0.68, 0.14), (1.18, 0.20, 0.24), rot=(0.0, 0.22, 0.0), mat_idx=1)
            m.box((0.0, 0.14, 0.76), (0.34, 1.12, 0.22), mat_idx=1)
        return m

    def cuirass() -> MeshBuilder:
        m = MeshBuilder()
        _inner_cuirass(m, mat_idx=(2 if set_id in ("belfry_cantor", "prism_acolyte", "choir_cantor") else 0))
        if set_id == "kiln_stoker":
            # Heavy leather apron panels hanging down to knees
            for ax in (-0.64, 0.0, 0.64):
                m.box((ax, -0.74, -1.08), (0.68, 0.16, 1.98), taper=(1.08, 1.0), mat_idx=2)
        elif set_id == "slag_warden":
            m.box((0.0, -0.74, -0.15), (2.18, 0.22, 1.72), rot=(0.08, 0.0, 0.0), taper=(1.08, 1.0), mat_idx=1)
        elif set_id == "belfry_cantor":
            # Rope torus belt + 4 hanging small bells + long split robe panels
            m.torus((0.0, 0.0, -0.76), 1.32, 0.12, major_segs=12, minor_segs=5, mat_idx=2)
            for bx in (-0.82, -0.28, 0.28, 0.82):
                m.cyl((bx, -0.78, -1.06), 0.18, 0.09, 0.34, segs=8, mat_idx=1)
            for sx in (-0.62, 0.62):
                m.box((sx, -0.72, -1.42), (0.78, 0.14, 1.48), mat_idx=2)
        elif set_id == "cinder_knight":
            # Jagged diagonal ember cracks across breastplate
            m.box((0.0, -0.74, 0.10), (1.92, 0.18, 0.28), rot=(0.0, 0.54, 0.0), mat_idx=1)
            m.box((0.18, -0.74, -0.34), (1.28, 0.16, 0.22), rot=(0.0, -0.44, 0.0), mat_idx=1)
        elif set_id == "mirror_duelist":
            # Sleek high collar gorget extension + angled duelist sash
            m.box((0.0, 0.12, 1.18), (1.84, 1.24, 0.54), taper=(1.10, 1.0), mat_idx=1)
            m.box((0.0, -0.72, 0.12), (2.28, 0.14, 0.28), rot=(0.0, 0.58, 0.0), mat_idx=1)
        elif set_id == "choir_cantor":
            m.box((0.0, -0.72, -0.25), (0.74, 0.16, 2.28), mat_idx=2)
            m.torus((0.0, -0.74, 0.24), 0.42, 0.07, major_segs=10, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
        elif set_id == "surveyor_mason":
            # Tool belt + hanging plumb-bob weights
            m.box((0.0, 0.0, -0.78), (2.48, 1.46, 0.28), mat_idx=1)
            for sx in (-0.98, 0.98):
                m.chain((sx, -0.68, -0.82), (sx, -0.68, -1.42), links=2, mat_idx=1)
                m.spike((sx, -0.68, -1.40), (sx, -0.68, -1.78), 0.14, segs=4, mat_idx=1)
        elif set_id == "seam_cutter":
            # Body plates cut sharply along one diagonal framing glowing rift
            m.box((-0.56, -0.74, 0.34), (1.18, 0.20, 1.38), rot=(0.0, -0.46, 0.0), mat_idx=1)
            m.box((0.56, -0.74, -0.34), (1.18, 0.20, 1.38), rot=(0.0, -0.46, 0.0), mat_idx=1)
        elif set_id == "rift_binder":
            # Chains crisscrossed tightly across entire chest
            m.chain((-1.14, -0.74, 0.88), (1.14, -0.74, -0.82), links=5, width=0.22, tube_r=0.05, mat_idx=1)
            m.chain((1.14, -0.74, 0.88), (-1.14, -0.74, -0.82), links=5, width=0.22, tube_r=0.05, mat_idx=1)
        elif set_id == "oath_squire":
            # Long plain cloth tabard front & back
            m.box((0.0, -0.72, -0.82), (1.28, 0.12, 2.52), mat_idx=2)
            m.box((0.0, 0.72, -0.82), (1.28, 0.12, 2.52), mat_idx=2)
        elif set_id == "throne_seneschal":
            # Ring of sculpted royal keys hanging from the belt + coat tails
            m.torus((-0.94, -0.72, -0.76), 0.22, 0.05, major_segs=8, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
            for kx in (-1.08, -0.94, -0.80):
                m.box((kx, -0.76, -1.16), (0.08, 0.08, 0.56), mat_idx=1)
            for sx in (-0.72, 0.72):
                m.box((sx, 0.74, -1.42), (0.98, 0.18, 1.88), mat_idx=2)
        elif set_id == "uncrowned_champion":
            # HERO 4: Prominent BROKEN CROWN RING forged right across the CHEST!
            m.crown_ring((0.0, -0.78, 0.18), 0.74, 0.11, tines=6, tine_h=0.58, broken_idx=2, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
        return m

    def pauldron(side: float) -> MeshBuilder:
        m = MeshBuilder()
        if set_id == "slag_warden":
            if side < 0:
                _inner_sleeve(m, 0.92, 0)
                # Giant melted terraced slag slab dripping down the left arm
                m.box((side * 0.24, 0.0, 0.36), (1.68, 1.56, 0.62), rot=(0.0, -0.22, 0.0), taper=(0.86, 0.90), mat_idx=1)
                for dy, dl in ((-0.46, 1.24), (0.0, 1.62), (0.46, 1.12)):
                    m.box((side * 0.82, dy, -dl * 0.35), (0.34, 0.38, dl), taper=(0.68, 0.80), mat_idx=1)
            else:
                # Right shoulder = bare draped 3D iron chains over slim sleeve
                _inner_sleeve(m, 0.52, 0)
                m.chain((-0.66, -0.66, 0.22), (0.66, -0.66, -0.18), links=3, width=0.22, tube_r=0.05, mat_idx=1)
                m.chain((0.66, -0.66, 0.18), (0.66, 0.66, -0.18), links=3, width=0.22, tube_r=0.05, mat_idx=1)
        elif set_id == "mirror_duelist":
            if side < 0:
                _inner_sleeve(m, 0.90, 0)
                # ONE long swept vertical mirror-blade plate along left arm
                m.box((side * 0.68, 0.0, 0.0), (0.28, 1.48, 2.18), rot=(0.0, -0.12, 0.0), taper=(0.72, 0.82), mat_idx=1)
            else:
                # NO right shoulder pauldron (minimal fitted sleeve clearing 1x1 arm corners)
                _inner_sleeve(m, 0.42, 2)
        elif set_id == "oath_squire":
            if side < 0:
                _inner_sleeve(m, 0.68, 0)
                m.box((side * 0.18, 0.0, 0.26), (1.36, 1.32, 0.46), mat_idx=1)
            else:
                _inner_sleeve(m, 0.38, 2)
        elif set_id == "belfry_cantor":
            _inner_sleeve(m, 0.72, 2)
            # Layered liturgical shawl collar
            m.box((side * 0.24, 0.0, 0.26), (1.56, 1.48, 0.34), rot=(0.0, side * 0.26, 0.0), taper=(0.72, 0.82), mat_idx=2)
        elif set_id == "glass_sovereign":
            _inner_sleeve(m, 0.88, 0)
            m.spike((side * 0.32, 0.0, 0.24), (side * 1.48, -0.12, 1.38), 0.38, segs=4, mat_idx=1)
        elif set_id == "rift_binder":
            _inner_sleeve(m, 0.88, 0)
            m.torus((0.0, 0.0, 0.22), 0.92, 0.11, major_segs=10, minor_segs=4, mat_idx=1)
            m.torus((0.0, 0.0, -0.22), 0.92, 0.11, major_segs=10, minor_segs=4, mat_idx=1)
        elif set_id == "uncrowned_champion":
            _inner_sleeve(m, 0.94, 0)
            if side < 0:
                # Massive layered bastion shoulder
                m.box((side * 0.36, 0.0, 0.46), (1.84, 1.66, 0.76), rot=(0.0, -0.18, 0.0), mat_idx=1)
                m.spike((side * 0.74, 0.0, 0.78), (side * 1.48, 0.0, 1.64), 0.22, segs=4, mat_idx=1)
            else:
                # Swept winged asymmetric right shoulder
                m.box((side * 0.28, 0.0, 0.36), (1.52, 1.44, 0.56), rot=(0.0, 0.28, 0.0), mat_idx=1)
                m.box((side * 0.94, 0.12, 0.72), (0.86, 0.24, 1.18), rot=(0.12, 0.48, 0.0), taper=(0.45, 0.85), mat_idx=1)
        else:
            _inner_sleeve(m, 0.88, 0)
            m.box((side * 0.18, 0.0, 0.36), (1.46, 1.40, 0.54), rot=(0.0, side * 0.16, 0.0), taper=(0.86, 0.90), mat_idx=1)
        return m

    def gauntlet(side: float) -> MeshBuilder:
        m = MeshBuilder()
        if set_id == "kiln_stoker" and side < 0:
            # ONE HUGE oversized furnace oven-mitt glove!
            m.box((-0.10, 0.0, 0.0), (1.68, 1.68, 1.24), taper=(0.94, 0.94), mat_idx=2)
            m.box((-0.10, 0.0, 0.48), (1.76, 1.76, 0.24), mat_idx=1)
        else:
            _inner_sleeve(m, 0.82, 0)
            m.box((0.0, 0.0, 0.30), (1.36, 1.36, 0.22), mat_idx=1)
            if set_id == "rift_binder":
                m.torus((0.0, 0.0, -0.10), 0.92, 0.10, major_segs=8, minor_segs=4, mat_idx=1)
            elif set_id == "mirror_duelist" and side < 0:
                m.box((side * 0.68, 0.0, 0.16), (0.24, 1.34, 1.18), mat_idx=1)
        return m

    def greave(side: float) -> MeshBuilder:
        m = MeshBuilder()
        _inner_greave(m, mat_idx=(2 if set_id in ("belfry_cantor", "oath_squire") else 0))
        if set_id == "cinder_knight":
            m.spike((0.0, -0.68, 0.44), (0.0, -1.16, 0.72), 0.18, segs=4, mat_idx=1)
        elif set_id == "glass_sovereign":
            m.spike((side * 0.66, 0.0, 0.16), (side * 1.18, 0.0, 0.82), 0.18, segs=4, mat_idx=1)
        elif set_id == "belfry_cantor":
            m.box((0.0, -0.66, 0.0), (1.32, 0.14, 1.16), mat_idx=2)
        else:
            m.box((0.0, -0.66, 0.42), (0.94, 0.22, 0.42), mat_idx=1)
        return m

    def back() -> MeshBuilder:
        m = MeshBuilder()
        if set_id == "kiln_stoker":
            # Open furnace box + tall curved chimney pipe!
            m.box((0.0, 0.98, -0.08), (1.76, 0.68, 1.72), mat_idx=0)
            m.box((0.0, 1.30, 0.0), (1.12, 0.18, 1.12), mat_idx=1)
            m.tube([(0.44, 1.08, 0.72), (0.56, 1.32, 1.72), (0.48, 1.18, 2.48)], [0.28, 0.24, 0.34], segs=8, mat_idx=1)
        elif set_id == "cinder_knight":
            # Burnt jagged diagonal half-cape!
            m.box((-0.56, 0.88, -0.68), (1.36, 0.16, 3.04), rot=(0.12, 0.0, 0.18), taper=(0.56, 0.82), mat_idx=2)
        elif set_id == "prism_acolyte":
            # THREE floating crystal prisms hovering behind Back w/ clear air gaps
            for px, pz, h in ((-1.18, 0.64, 1.38), (0.0, 1.24, 1.68), (1.18, 0.64, 1.38)):
                m.box((px, 1.18, pz), (0.58, 0.58, h), rot=(0.12, 0.0, math.pi * 0.25), taper=(0.18, 0.18), mat_idx=1)
        elif set_id == "choir_cantor":
            # 7 ascending cathedral organ pipes on Back!
            for i, px in enumerate((-1.08, -0.72, -0.36, 0.0, 0.36, 0.72, 1.08)):
                h = 3.24 - abs(i - 3) * 0.58
                m.cyl((px, 1.02, 0.18 + h * 0.32), 0.15, 0.14, h, segs=6, mat_idx=1)
        elif set_id == "glass_sovereign":
            # HERO 2: HUGE dramatic 7-shard crystal fan erupting behind shoulders!
            for i in range(7):
                ang = -1.26 + i * 0.42
                ln = 3.18 - abs(i - 3) * 0.36
                m.spike((math.sin(ang) * 0.42, 0.96, 0.28), (math.sin(ang) * ln, 1.18, 0.28 + math.cos(ang) * ln), 0.24, segs=4, mat_idx=1)
        elif set_id == "surveyor_mason":
            # Rectangular carved stone tablet strapped to Back
            m.box((0.0, 0.98, 0.18), (1.84, 0.36, 2.38), mat_idx=1)
            m.box((0.0, 1.16, 0.34), (1.18, 0.10, 1.48), mat_idx=0)
        elif set_id == "rift_binder":
            # Giant broken fractured stone ring hovering behind head
            for ang0, ang1 in ((0.2, 2.6), (3.1, 5.7)):
                pts = [(math.cos(ang0 + (ang1 - ang0) * i / 6.0) * 1.62, 1.16, 0.98 + math.sin(ang0 + (ang1 - ang0) * i / 6.0) * 1.62) for i in range(7)]
                m.tube(pts, [0.18] * 7, segs=5, mat_idx=1)
        elif set_id == "keystone_archon":
            # HERO 3: Monumental 5-block stone masonry arch standing over BOTH shoulders!
            for x, z, ry in ((-1.72, 0.35, 0.0), (-1.42, 1.42, -0.45), (-0.72, 2.08, -0.95), (0.72, 2.08, 0.95), (1.42, 1.42, 0.45), (1.72, 0.35, 0.0)):
                m.box((x, 0.94, z), (0.76, 0.62, 0.88), rot=(0.0, ry, 0.0), mat_idx=1)
            m.wedge((0.0, 0.94, 2.36), 1.08, 0.54, 0.68, 1.08, mat_idx=1)
        elif set_id == "banner_knight":
            # Tall tilted iron pole + crossbar flying a WIDE (~3x) torn jagged royal banner!
            m.cyl((0.76, 1.02, 1.44), 0.09, 0.06, 4.60, segs=6, rot=(0.08, 0.14, 0.0), mat_idx=1)
            m.box((2.10, 1.18, 3.22), (2.96, 0.14, 0.16), rot=(0.08, 0.14, 0.0), mat_idx=1)
            m.box((2.10, 1.20, 2.18), (2.88, 0.10, 2.02), rot=(0.08, 0.14, 0.0), taper=(0.94, 1.0), mat_idx=2)
            for tx, tl in ((1.14, 1.12), (2.06, 1.48), (2.96, 0.96)):
                m.box((tx, 1.22, 1.24 - tl * 0.45), (0.68, 0.10, tl), rot=(0.08, 0.14, 0.0), taper=(0.35, 1.0), mat_idx=2)
        elif set_id == "uncrowned_champion":
            # HERO 4: Long dramatic flowing heroic cape!
            m.loft([_make_ring((0.0, 0.92, 0.92), 1.36, 0.14, 6), _make_ring((0.0, 1.18, -0.58), 1.68, 0.18, 6), _make_ring((0.0, 1.48, -2.42), 2.12, 0.22, 6)], mat_idx=2)
        else:
            m.box((0.0, 0.88, 0.0), (1.42, 0.22, 1.68), taper=(0.76, 0.90), mat_idx=2)
        return m

    def accent() -> MeshBuilder:
        m = MeshBuilder()
        if set_id == "seam_cutter":
            m.box((0.0, -0.82, 0.0), (2.28, 0.10, 0.18), rot=(0.0, -0.46, 0.0), mat_idx=0)
        elif set_id == "cinder_knight":
            m.box((0.0, -0.82, 0.10), (1.72, 0.10, 0.14), rot=(0.0, 0.54, 0.0), mat_idx=0)
        elif set_id == "uncrowned_champion":
            m.torus((0.0, -0.82, 0.18), 0.52, 0.065, major_segs=10, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=0)
        else:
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
    _make_set("oath_squire"),
    _make_set("banner_knight"),
    _make_set("throne_seneschal"),
    _make_set("uncrowned_champion"),
)


# --------------------------- Material-Distinct Seamless Textures ---------------------------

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
    c_metal = _hex_rgb("#9096A4")
    c_trim = _hex_rgb("#C6D2E6")
    c_cloth = _hex_rgb("#788092")
    rm, rt, rc, rr = [], [], [], []
    for y in range(size):
        v = y / size
        ma, ta, ca, rg = bytearray(), bytearray(), bytearray(), bytearray()
        for x in range(size):
            u = x / size
            n = _fbm(u, v, 8, seed + 173)
            # 1) Clean brushed metal plate w/ horizontal directional grain & subtle bright edge sheen (periodic 2*pi)
            brush = _fbm(u, v * 0.25, 16, seed + 173 + 11)
            plate_sheen = 0.88 + 0.14 * math.cos(2.0 * math.pi * v * 2.0) + 0.24 * (brush - 0.5)
            ma.extend((_clamp_u8(c_metal[0] * plate_sheen + 10), _clamp_u8(c_metal[1] * plate_sheen + 10), _clamp_u8(c_metal[2] * plate_sheen + 12)))
            # 2) Trim / chipped stone accent w/ crisp faceted grain
            facet = _fbm(u, v, 12, seed + 173 + 37)
            ts = 0.80 + 0.44 * facet
            ta.extend((_clamp_u8(c_trim[0] * ts + 6), _clamp_u8(c_trim[1] * ts + 6), _clamp_u8(c_trim[2] * ts + 8)))
            # 3) Matte vertical cloth folds (periodic 2*pi pleats)
            pleat = 0.88 + 0.10 * math.sin(2.0 * math.pi * (u * 2.0 + n * 0.35)) + 0.07 * math.sin(2.0 * math.pi * (u * 3.0 - n * 0.25)) + 0.05 * math.cos(2.0 * math.pi * (u * 5.0 + v * 1.0)) + 0.14 * (n - 0.5)
            ca.extend((_clamp_u8(c_cloth[0] * pleat), _clamp_u8(c_cloth[1] * pleat), _clamp_u8(c_cloth[2] * pleat)))
            rv = _clamp_u8(74 + 68 * (1.0 - brush))
            rg.extend((rv, rv, rv))
        rm.append(bytes(ma))
        rt.append(bytes(ta))
        rc.append(bytes(ca))
        rr.append(bytes(rg))
    return {
        "f76_100_armor_metal_albedo.png": _encode_png_rgb(size, size, rm),
        "f76_100_armor_trim_albedo.png": _encode_png_rgb(size, size, rt),
        "f76_100_armor_cloth_albedo.png": _encode_png_rgb(size, size, rc),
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
        "kitId": "f76_100_armor_sets_v3",
        "status": "SCULPTED_V3_CHARACTER_UNTESTED_IN_BLENDER",
        "containsFalseSummitReveal": False,
        "setCount": len(ARMOR_SETS),
        "pieceCount": sum(len(s.pieces) for s in ARMOR_SETS),
        "totalBuiltTriangles": total_tris,
        "mobileLodHideStuds": MOBILE_LOD_HIDE_STUDS,
        "sets": sets_out,
    }


def _make_textured_mat(name: str, ap: Path, rp: Path | None, metallic: float, roughness_const: float = 0.82) -> Any:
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
    if rp is not None:
        ir = bpy.data.images.load(str(rp), check_existing=True)
        ir.colorspace_settings.name = "Non-Color"
        ir.pack()
        tr = nt.nodes.new("ShaderNodeTexImage")
        tr.image = ir
        nt.links.new(tr.outputs["Color"], bsdf.inputs["Roughness"])
    else:
        bsdf.inputs["Roughness"].default_value = roughness_const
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
    m_metal = _make_textured_mat("f76_100_armor_metal", td / "f76_100_armor_metal_albedo.png", td / "f76_100_armor_roughness.png", 0.68)
    m_trim = _make_textured_mat("f76_100_armor_trim", td / "f76_100_armor_trim_albedo.png", td / "f76_100_armor_roughness.png", 0.25)
    m_cloth = _make_textured_mat("f76_100_armor_cloth", td / "f76_100_armor_cloth_albedo.png", None, 0.05, 0.86)
    m_acc = bpy.data.materials.new("f76_100_armor_accent")
    m_acc.use_nodes = True
    bsdf = m_acc.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.35
    col = bpy.data.collections.new("f76_100_armor_sets")
    bpy.context.scene.collection.children.link(col)
    for aset in ARMOR_SETS:
        objs = [_emit_obj(f"{aset.set_id}_{slot}", fn(), (m_metal, m_trim, m_cloth), col) for slot, fn in aset.pieces]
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
