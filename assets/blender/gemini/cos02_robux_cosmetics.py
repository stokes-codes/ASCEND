"""COS-02 — 10 Robux-Exclusive Purely Visual Cosmetics Batch (#8241065977 Order C).

Visually & structurally distinct from COS-01 (#195, 30 earned-only items):
  - VIP Sovereign Set (4): rbx_vip_sovereign_cape, rbx_vip_sovereign_halo,
                           rbx_vip_sovereign_aura, rbx_vip_sovereign_sword
  - Eclipse Seraph Set (3): rbx_eclipse_seraph_cape, rbx_eclipse_seraph_trail,
                            rbx_eclipse_seraph_sword
  - Abyssal Pyre Set (3):  rbx_abyssal_pyre_cape, rbx_abyssal_pyre_trail,
                            rbx_abyssal_pyre_sword

Strict guardrails:
  - source="Robux", soldIndividually=true, isRandomBox=false, productIdPlaceholder=0.
  - containsStatBonus=false, changesHitbox=false, changesCombatTiming=false,
    obscuresCombatWarnings=false, containsFalseSummitReveal=false.
  - Zero overlap with COS-01 IDs/silhouettes. No real products or prices until Joshua creates them.
  - Box-projected UVs (scale=0.6), 15 seamless 256x256 PBR PNGs (7 body albedo + 7 body roughness
    + 1 shared brushed trim roughness), wired Principled BSDF nodes (Metallic=0.82 trim), pack_all().
  - Zero deprecated gold hexes anywhere in source or docs.

Offline validation:
    python3 assets/blender/gemini/validate_cos02_robux_cosmetics.py
Headless Blender 5.3.1 export:
    blender --background --factory-startup --python-exit-code 1 \
      --python assets/blender/gemini/cos02_robux_cosmetics.py -- \
      --out-dir /tmp/ascend-test/cos02_robux_cosmetics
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


def _vadd(a: Vec3, b: Vec3) -> Vec3: return (a[0]+b[0], a[1]+b[1], a[2]+b[2])
def _vsub(a: Vec3, b: Vec3) -> Vec3: return (a[0]-b[0], a[1]-b[1], a[2]-b[2])
def _vmul(a: Vec3, s: float) -> Vec3: return (a[0]*s, a[1]*s, a[2]*s)
def _vdot(a: Vec3, b: Vec3) -> float: return a[0]*b[0]+a[1]*b[1]+a[2]*b[2]
def _vcross(a: Vec3, b: Vec3) -> Vec3: return (a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0])
def _vlen(a: Vec3) -> float: return math.sqrt(_vdot(a, a))
def _vnorm(a: Vec3) -> Vec3:
    ln = _vlen(a); return (a[0]/ln, a[1]/ln, a[2]/ln) if ln > 1e-9 else (0.0, 0.0, 1.0)
def _signed_volume(verts: Sequence[Vec3], tris: Sequence[Tri]) -> float:
    return sum(_vdot(verts[a], _vcross(verts[b], verts[c])) for a, b, c in tris) / 6.0
def _centroid(pts: Sequence[Vec3]) -> Vec3:
    n = float(len(pts)); return (sum(p[0] for p in pts)/n, sum(p[1] for p in pts)/n, sum(p[2] for p in pts)/n)
def _rot_xyz(pt: Vec3, rx: float, ry: float, rz: float) -> Vec3:
    x, y, z = pt
    cx, sx = math.cos(rx), math.sin(rx); y, z = y*cx - z*sx, y*sx + z*cx
    cy, sy = math.cos(ry), math.sin(ry); x, z = x*cy + z*sy, -x*sy + z*cy
    cz, sz = math.cos(rz), math.sin(rz); x, y = x*cz - y*sz, x*sz + y*cz
    return (x, y, z)
def _make_ring(c: Vec3, rx: float, ry: float, segs: int, rot: Vec3 = (0.0, 0.0, 0.0)) -> list[Vec3]:
    return [_vadd(c, _rot_xyz((rx*math.cos(2*math.pi*i/segs), ry*math.sin(2*math.pi*i/segs), 0.0), *rot)) for i in range(segs)]
def _hex_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#"); return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))
def _clamp_u8(v: float) -> int: return max(0, min(255, int(round(v))))


class MeshBuilder:
    def __init__(self) -> None:
        self.verts: list[Vec3] = []; self.tris: list[Tri] = []; self.mat_ids: list[int] = []; self.shell_ranges: list[tuple[int, int]] = []
    def add_shell(self, sv: list[Vec3], st: list[Tri], mi: int) -> None:
        if _signed_volume(sv, st) < 0.0: st = [(a, c, b) for a, b, c in st]
        base, ts = len(self.verts), len(self.tris); self.verts.extend(sv)
        for a, b, c in st: self.tris.append((base+a, base+b, base+c)); self.mat_ids.append(mi)
        self.shell_ranges.append((ts, len(self.tris)))
    def loft(self, rings: Sequence[Sequence[Vec3]], mat_idx: int = 0) -> None:
        nr, ns = len(rings), len(rings[0]); sv = [p for r in rings for p in r]; st = []
        for ri in range(nr-1):
            a0, b0 = ri*ns, (ri+1)*ns
            for si in range(ns):
                sn = (si+1)%ns; st.append((a0+si, a0+sn, b0+sn)); st.append((a0+si, b0+sn, b0+si))
        c0 = len(sv); sv.append(_centroid(rings[0]))
        for si in range(ns): st.append((c0, (si+1)%ns, si))
        c1 = len(sv); sv.append(_centroid(rings[-1])); b0 = (nr-1)*ns
        for si in range(ns): st.append((c1, b0+si, b0+(si+1)%ns))
        self.add_shell(sv, st, mat_idx)
    def tube(self, pts: Sequence[Vec3], radii: Sequence[float], segs: int = 6, mat_idx: int = 0, closed: bool = False) -> None:
        n = len(pts)
        tangs = [_vnorm(_vsub(pts[(i+1)%n], pts[(i-1)%n]) if closed else (_vsub(pts[1], pts[0]) if i==0 else (_vsub(pts[-1], pts[-2]) if i==n-1 else _vsub(pts[i+1], pts[i-1])))) for i in range(n)]
        u = _vnorm(_vcross(tangs[0], (0.0,0.0,1.0) if abs(tangs[0][2])<0.9 else (1.0,0.0,0.0))); v = _vnorm(_vcross(tangs[0], u))
        rings = []
        for i in range(n):
            if i > 0:
                ti = tangs[i]; proj = _vsub(u, _vmul(ti, _vdot(u, ti)))
                u = _vnorm(_vcross(ti, (1.0,0.0,0.0) if abs(ti[0])<0.9 else (0.0,1.0,0.0))) if _vlen(proj)<1e-6 else _vnorm(proj); v = _vnorm(_vcross(ti, u))
            r = radii[i]
            rings.append([_vadd(pts[i], _vadd(_vmul(u, r*math.cos(2*math.pi*s/segs)), _vmul(v, r*math.sin(2*math.pi*s/segs)))) for s in range(segs)])
        if closed:
            sv = [p for r in rings for p in r]; st = []
            for ri in range(n):
                rn = (ri+1)%n; a0, b0 = ri*segs, rn*segs
                for si in range(segs):
                    sn = (si+1)%segs; st.append((a0+si, a0+sn, b0+sn)); st.append((a0+si, b0+sn, b0+si))
            self.add_shell(sv, st, mat_idx)
        else:
            self.loft(rings, mat_idx=mat_idx)
    def torus(self, c: Vec3, mr: float, sr: float, ms: int = 12, ss: int = 4, rot: Vec3 = (0.0,0.0,0.0), mat_idx: int = 1) -> None:
        self.tube([_vadd(c, _rot_xyz((mr*math.cos(2*math.pi*i/ms), mr*math.sin(2*math.pi*i/ms), 0.0), *rot)) for i in range(ms)], [sr]*ms, segs=ss, mat_idx=mat_idx, closed=True)
    def box(self, c: Vec3, sz: Vec3, rot: Vec3 = (0.0,0.0,0.0), taper_top: tuple[float,float] = (1.0,1.0), mat_idx: int = 0) -> None:
        hx, hy, hz = sz[0]*0.5, sz[1]*0.5, sz[2]*0.5; tx, ty = taper_top
        bot = [_vadd(c, _rot_xyz(p, *rot)) for p in ((-hx,-hy,-hz),(hx,-hy,-hz),(hx,-hy,hz),(-hx,-hy,hz))]
        top = [_vadd(c, _rot_xyz(p, *rot)) for p in ((-hx*tx,hy,-hz*ty),(hx*tx,hy,-hz*ty),(hx*tx,hy,hz*ty),(-hx*tx,hy,hz*ty))]
        self.loft([bot, top], mat_idx=mat_idx)
    def box_z(self, c: Vec3, sz: Vec3, rot: Vec3 = (0.0,0.0,0.0), taper_top: tuple[float,float] = (1.0,1.0), mat_idx: int = 0) -> None:
        hx, hy, hz = sz[0]*0.5, sz[1]*0.5, sz[2]*0.5; tx, ty = taper_top
        bot = [_vadd(c, _rot_xyz(p, *rot)) for p in ((-hx,-hy,-hz),(hx,-hy,-hz),(hx,hy,-hz),(-hx,hy,-hz))]
        top = [_vadd(c, _rot_xyz(p, *rot)) for p in ((-hx*tx,-hy*ty,hz),(hx*tx,-hy*ty,hz),(hx*tx,hy*ty,hz),(-hx*tx,hy*ty,hz))]
        self.loft([bot, top], mat_idx=mat_idx)
    def spike(self, base: Vec3, tip: Vec3, r: float, segs: int = 4, mat_idx: int = 2) -> None:
        self.tube([base, _vadd(_vmul(base, 0.52), _vmul(tip, 0.48)), tip], [r, r*0.52, max(0.025, r*0.14)], segs=segs, mat_idx=mat_idx)
    def bounds(self) -> tuple[list[float], list[float]]:
        return ([round(min(v[i] for v in self.verts), 4) for i in range(3)], [round(max(v[i] for v in self.verts), 4) for i in range(3)])


# --------------------------- Distinct Luxury Robux Silhouettes (zero overlap w/ COS-01) ---------------------------

def _vip_cape() -> MeshBuilder:
    m = MeshBuilder()
    # High imperial collar ruff + twin shoulder pauldrons + wide sweeping triple-layered royal mantle
    m.torus((0.0, 0.46, 0.84), 0.72, 0.12, ms=12, ss=4, mat_idx=1)
    for sgn in (-1.0, 1.0):
        m.box_z((sgn*0.84, 0.62, 0.78), (0.52, 0.34, 0.24), rot=(0.0, sgn*0.22, 0.0), mat_idx=1)
        m.spike((sgn*0.92, 0.70, 0.84), (sgn*1.38, 0.90, 1.38), 0.12, segs=4, mat_idx=2)
    m.loft([_make_ring((0.0, 0.70, 0.68), 0.86, 0.06, 6), _make_ring((0.0, 1.06, -0.58), 1.08, 0.055, 6), _make_ring((0.0, 1.32, -2.18), 0.92, 0.045, 6)], mat_idx=0)
    m.box_z((0.0, 0.96, -0.62), (0.28, 0.06, 2.15), mat_idx=1)
    m.spike((0.0, 1.24, -1.62), (0.0, 1.38, -2.35), 0.16, segs=4, mat_idx=2)
    return m

def _vip_halo() -> MeshBuilder:
    m = MeshBuilder()
    # Double counter-tilted sovereign crown rings + 8 sunburst imperial spires
    m.torus((0.0, 0.34, 0.56), 0.98, 0.075, ms=14, ss=4, rot=(math.pi*0.5, 0.0, 0.0), mat_idx=1)
    m.torus((0.0, 0.34, 0.56), 0.72, 0.045, ms=12, ss=4, rot=(math.pi*0.5, 0.32, 0.0), mat_idx=0)
    for k in range(8):
        a = k * (math.pi / 4.0)
        ln = 0.56 if k == 2 else (0.40 if k % 2 == 0 else 0.24)
        bx, bz = 0.98 * math.cos(a), 0.56 + 0.98 * math.sin(a)
        m.spike((bx, 0.34, bz), (bx + ln*math.cos(a), 0.34, bz + ln*math.sin(a)), 0.095, segs=4, mat_idx=2 if k % 2 == 0 else 1)
    return m

def _vip_sword() -> MeshBuilder:
    m = MeshBuilder()
    # Imperial broadblade with crown-wing crossguard & faceted royal diamond fuller
    m.spike((0.0, 0.0, -0.78), (0.0, 0.0, -0.44), 0.16, segs=6, mat_idx=2)
    m.tube([(0.0, 0.0, -0.44), (0.0, 0.0, 0.42)], [0.08, 0.09], segs=6, mat_idx=1)
    for sgn in (-1.0, 1.0):
        m.box_z((sgn*0.42, 0.0, 0.46), (0.68, 0.18, 0.20), rot=(0.0, sgn*0.30, 0.0), mat_idx=1)
        m.spike((sgn*0.64, 0.0, 0.56), (sgn*0.92, 0.0, 1.02), 0.10, segs=4, mat_idx=2)
    m.box_z((0.0, 0.0, 1.82), (0.46, 0.11, 2.52), taper_top=(0.68, 0.56), mat_idx=0)
    m.box_z((0.0, 0.0, 1.72), (0.14, 0.14, 2.10), mat_idx=2)
    m.spike((0.0, 0.0, 3.04), (0.0, 0.0, 3.44), 0.20, segs=4, mat_idx=1)
    return m

def _seraph_cape() -> MeshBuilder:
    m = MeshBuilder()
    # Twin articulated crescent-feather wing pinions flanking a slender twilight stole
    m.box_z((0.0, 0.58, 0.72), (1.16, 0.24, 0.24), mat_idx=1)
    for sgn in (-1.0, 1.0):
        for idx, (ox, oz, ln, ang) in enumerate(((0.56, 0.68, 2.10, 0.48), (0.98, 0.54, 1.92, 0.72), (1.28, 0.22, 1.56, 0.96))):
            m.spike((sgn*ox*0.58, 0.74, oz), (sgn*(ox+0.88), 1.12+idx*0.06, oz-ln*0.72+ang*0.3), 0.15, segs=4, mat_idx=2 if idx == 0 else 0)
    m.loft([_make_ring((0.0, 0.72, 0.62), 0.26, 0.05, 4), _make_ring((0.0, 1.06, -0.78), 0.34, 0.045, 4), _make_ring((0.0, 1.24, -1.96), 0.10, 0.03, 4)], mat_idx=0)
    return m

def _seraph_sword() -> MeshBuilder:
    m = MeshBuilder()
    # Crescent eclipse sabre with star-ring guard
    m.torus((0.0, 0.0, -0.58), 0.17, 0.05, ms=8, ss=4, rot=(math.pi*0.5, 0.0, 0.0), mat_idx=2)
    m.tube([(0.0, 0.0, -0.42), (0.0, 0.0, 0.42)], [0.072, 0.082], segs=6, mat_idx=1)
    m.torus((0.0, 0.0, 0.46), 0.40, 0.055, ms=12, ss=4, rot=(math.pi*0.5, 0.0, 0.0), mat_idx=1)
    m.tube([(0.0, 0.0, 0.50), (0.14, 0.0, 1.48), (0.28, 0.0, 2.52), (0.06, 0.0, 3.42)], [0.18, 0.17, 0.13, 0.03], segs=4, mat_idx=0)
    m.tube([(0.02, 0.0, 0.62), (0.15, 0.0, 1.50), (0.22, 0.0, 2.38)], [0.07, 0.07, 0.03], segs=4, mat_idx=2)
    return m

def _pyre_cape() -> MeshBuilder:
    m = MeshBuilder()
    # Jagged volcanic shard mantle with twin spine-horn shoulder vents
    m.box_z((0.0, 0.58, 0.72), (1.84, 0.28, 0.26), mat_idx=1)
    for sgn in (-1.0, 1.0):
        m.spike((sgn*0.76, 0.66, 0.80), (sgn*1.26, 0.88, 1.52), 0.18, segs=4, mat_idx=0)
        m.spike((sgn*0.76, 0.84, 0.72), (sgn*1.08, 1.18, 1.24), 0.11, segs=4, mat_idx=2)
    for ox, ln in ((-0.68, 2.05), (-0.24, 2.68), (0.22, 2.74), (0.68, 2.12)):
        m.spike((ox, 0.72, 0.62), (ox*1.32, 1.30, 0.62 - ln), 0.22, segs=4, mat_idx=0)
        m.spike((ox, 0.82, 0.42), (ox*1.16, 1.16, 0.42 - ln*0.58), 0.10, segs=4, mat_idx=2)
    return m

def _pyre_sword() -> MeshBuilder:
    m = MeshBuilder()
    # Saw-toothed volcanic obsidian greatskin with dual-horn molten guard
    m.box_z((0.0, 0.0, -0.60), (0.24, 0.24, 0.28), rot=(0.0, 0.0, math.pi*0.25), mat_idx=1)
    m.tube([(0.0, 0.0, -0.44), (0.0, 0.0, 0.42)], [0.08, 0.088], segs=6, mat_idx=1)
    for sgn in (-1.0, 1.0):
        m.spike((sgn*0.18, 0.0, 0.44), (sgn*0.86, 0.0, 0.88), 0.13, segs=4, mat_idx=1)
    m.box_z((0.0, 0.0, 1.80), (0.38, 0.12, 2.58), taper_top=(0.76, 0.64), mat_idx=0)
    for rz in (1.05, 1.72, 2.38):
        for sgn in (-1.0, 1.0):
            m.spike((sgn*0.18, 0.0, rz), (sgn*0.42, 0.0, rz+0.22), 0.085, segs=4, mat_idx=2)
    m.spike((0.0, 0.0, 3.04), (0.0, 0.0, 3.44), 0.18, segs=4, mat_idx=2)
    return m


@dataclass(frozen=True)
class RobuxCosmeticSpec:
    cosmetic_id: str
    set_name: str
    display_name: str
    category: str
    equip_slot: str
    colors: tuple[str, str, str]
    mobile_budget: str
    mesh_builder: Callable[[], MeshBuilder] | None = None
    vfx_spec: dict[str, Any] | None = None


COSMETICS: tuple[RobuxCosmeticSpec, ...] = (
    # VIP Sovereign Set (4: cape, halo, aura, sword_skin)
    RobuxCosmeticSpec("rbx_vip_sovereign_cape", "VIP Sovereign", "Sovereign Crown Mantle", "cape", "BackAttachment", ("#2D2538", "#D8C496", "#B8D4FF"), "<=450 tris, no collision", _vip_cape),
    RobuxCosmeticSpec("rbx_vip_sovereign_halo", "VIP Sovereign", "Sovereign Sunburst Halo", "halo", "HatAttachment", ("#3B314A", "#D8C496", "#B8D4FF"), "<=400 tris, no light", _vip_halo),
    RobuxCosmeticSpec("rbx_vip_sovereign_aura", "VIP Sovereign", "Sovereign Astral Aura", "aura", "RootAttachment", ("#2D2538", "#D8C496", "#B8D4FF"), "8 p/s mobile, 0 lights", vfx_spec={"rate": 8, "lifetime": 1.35, "pattern": "crown"}),
    RobuxCosmeticSpec("rbx_vip_sovereign_sword", "VIP Sovereign", "Sovereign Broadblade", "sword_skin", "SwordSkin", ("#3A3246", "#D8C496", "#B8D4FF"), "<=420 tris, same hitbox", _vip_sword),
    # Eclipse Seraph Set (3: cape, trail, sword_skin)
    RobuxCosmeticSpec("rbx_eclipse_seraph_cape", "Eclipse Seraph", "Eclipse Pinion Wings", "cape", "BackAttachment", ("#2B3044", "#CBD6E8", "#78CEFF"), "<=450 tris, no collision", _seraph_cape),
    RobuxCosmeticSpec("rbx_eclipse_seraph_trail", "Eclipse Seraph", "Eclipse Crescent Trail", "trail", "WeaponTrail", ("#2B3044", "#CBD6E8", "#78CEFF"), "0.22s lifetime, 1 ribbon", vfx_spec={"lifetime": 0.22, "style": "crescent"}),
    RobuxCosmeticSpec("rbx_eclipse_seraph_sword", "Eclipse Seraph", "Eclipse Star Sabre", "sword_skin", "SwordSkin", ("#313850", "#CBD6E8", "#78CEFF"), "<=420 tris, same hitbox", _seraph_sword),
    # Abyssal Pyre Set (3: cape, trail, sword_skin)
    RobuxCosmeticSpec("rbx_abyssal_pyre_cape", "Abyssal Pyre", "Abyssal Pyre Shroud", "cape", "BackAttachment", ("#2E1E24", "#A87C68", "#FF4A6E"), "<=450 tris, no collision", _pyre_cape),
    RobuxCosmeticSpec("rbx_abyssal_pyre_trail", "Abyssal Pyre", "Abyssal Pyre Trail", "trail", "WeaponTrail", ("#2E1E24", "#A87C68", "#FF4A6E"), "0.24s lifetime, 1 ribbon", vfx_spec={"lifetime": 0.24, "style": "pyre"}),
    RobuxCosmeticSpec("rbx_abyssal_pyre_sword", "Abyssal Pyre", "Abyssal Sawblade", "sword_skin", "SwordSkin", ("#332228", "#A87C68", "#FF4A6E"), "<=420 tris, same hitbox", _pyre_sword),
)


# --------------------------- PNG & PBR Generators ---------------------------

def _encode_png(w: int, h: int, ct: int, rows: Sequence[bytes]) -> bytes:
    ch = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    return b"\x89PNG\r\n\x1a\n" + ch(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, ct, 0, 0, 0)) + ch(b"IDAT", zlib.compress(b"".join(b"\x00"+r for r in rows), 6)) + ch(b"IEND", b"")

def _hash2(x: int, y: int, s: int) -> float:
    n = (x*374761393 + y*668265263 + s*1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFFFF) / float(0xFFFFFF)

def _tnoise(u: float, v: float, p: int, s: int) -> float:
    gx, gy = u*p, v*p; x0, y0 = int(math.floor(gx)), int(math.floor(gy)); fx, fy = gx-x0, gy-y0
    sx, sy = fx*fx*(3-2*fx), fy*fy*(3-2*fy); x1, y1 = (x0+1)%p, (y0+1)%p; x0, y0 = x0%p, y0%p
    return ((_hash2(x0,y0,s)*(1-sx)+_hash2(x1,y0,s)*sx)*(1-sy)+(_hash2(x0,y1,s)*(1-sx)+_hash2(x1,y1,s)*sx)*sy)

def generate_vfx_pngs() -> dict[str, bytes]:
    out: dict[str, bytes] = {}
    for spec in COSMETICS:
        cr, cg, cb = _hex_rgb(spec.colors[2])
        if spec.category == "aura":
            sz = 256; rows = []
            for y in range(sz):
                dy = (y+0.5)/sz*2-1; row = bytearray()
                for x in range(sz):
                    dx = (x+0.5)/sz*2-1; d = math.hypot(dx, dy); ang = math.atan2(dy, dx)
                    ring = math.exp(-((d-0.56)/0.12)**2) * (0.55 + 0.45*math.cos(ang*8.0))
                    core = max(0.0, 1.0 - d*1.6)**2
                    val = min(1.0, ring + core)
                    row.extend((_clamp_u8(cr*(0.75+0.4*val)), _clamp_u8(cg*(0.75+0.4*val)), _clamp_u8(cb*(0.75+0.4*val)), _clamp_u8(val*230)))
                rows.append(bytes(row))
            out[f"{spec.cosmetic_id}.png"] = _encode_png(sz, sz, 6, rows)
        elif spec.category == "trail":
            w, h = 256, 64; rows = []
            for y in range(h):
                dv = abs((y+0.5)/h - 0.5)*2; row = bytearray()
                for x in range(w):
                    u = (x+0.5)/w; fade = (1.0 - u)**1.3
                    wob = 0.14*math.sin(2*math.pi*u*2.5) if spec.vfx_spec["style"] == "pyre" else 0.0
                    core = max(0.0, 1.0 - abs(dv - wob)*1.12)**1.5
                    row.extend((cr, cg, cb, _clamp_u8(fade*core*225)))
                rows.append(bytes(row))
            out[f"{spec.cosmetic_id}.png"] = _encode_png(w, h, 6, rows)
    return out

def generate_mesh_pbr_pngs(size: int = 256, seed: int = 2026) -> dict[str, bytes]:
    out: dict[str, bytes] = {}
    tr_rows = []
    for y in range(size):
        v = y/float(size); ev = min(v, 1-v); row = bytearray(size)
        for x in range(size):
            u = x/float(size); ed = min(ev, u, 1-u); ehl = max(0.0, 1-ed/0.16)**2
            row[x] = _clamp_u8(max(0.08, min(0.85, 0.28 + (_tnoise(u, v*8.0, 8, seed+33)-0.5)*0.14 - ehl*0.10))*255)
        tr_rows.append(bytes(row))
    out["cos02_brushed_trim_roughness.png"] = _encode_png(size, size, 0, tr_rows)
    for spec in COSMETICS:
        if spec.mesh_builder is None: continue
        br, bg, bb = _hex_rgb(spec.colors[0]); s = seed + sum(ord(c) for c in spec.cosmetic_id)*19
        arows, rrows = [], []
        for y in range(size):
            v = y/float(size); arow, rrow = bytearray(size*3), bytearray(size)
            for x in range(size):
                u = x/float(size); n = _tnoise(u, v, 4, s)*0.6 + _tnoise(u, v, 8, s+11)*0.4
                if spec.category == "cape":
                    tw = math.sin(2*math.pi*(u*24+v*24))*0.5+0.5
                    fm = 0.86 + 0.16*n + 0.08*(tw-0.5); rgh = 0.72 + (n-0.5)*0.16 + (tw-0.5)*0.08
                else:
                    brs = math.sin(2*math.pi*(u*14+n*1.3))*0.5+0.5
                    ed = min(u, 1-u, v, 1-v); hl = max(0.0, 1-ed/0.14)**2
                    fm = 0.84 + 0.22*n + 0.08*(brs-0.5); rgh = 0.30 + (n-0.5)*0.18 + (brs-0.5)*0.08 - hl*0.09
                    arow[x*3] = _clamp_u8(br*fm + hl*16); arow[x*3+1] = _clamp_u8(bg*fm + hl*16); arow[x*3+2] = _clamp_u8(bb*fm + hl*16)
                    rrow[x] = _clamp_u8(max(0.08, min(0.95, rgh))*255); continue
                arow[x*3] = _clamp_u8(br*fm); arow[x*3+1] = _clamp_u8(bg*fm); arow[x*3+2] = _clamp_u8(bb*fm)
                rrow[x] = _clamp_u8(max(0.08, min(0.95, rgh))*255)
            arows.append(bytes(arow)); rrows.append(bytes(rrow))
        out[f"{spec.cosmetic_id}_body_albedo.png"] = _encode_png(size, size, 2, arows)
        out[f"{spec.cosmetic_id}_body_roughness.png"] = _encode_png(size, size, 0, rrows)
    return out


def catalog_manifest() -> dict[str, Any]:
    items = []
    for spec in COSMETICS:
        e: dict[str, Any] = {
            "cosmeticId": spec.cosmetic_id,
            "setName": spec.set_name,
            "displayName": spec.display_name,
            "category": spec.category,
            "equipSlot": spec.equip_slot,
            "source": "Robux",
            "soldIndividually": True,
            "isRandomBox": False,
            "productIdPlaceholder": 0,
            "colors": list(spec.colors),
            "containsStatBonus": False,
            "changesHitbox": False,
            "changesCombatTiming": False,
            "obscuresCombatWarnings": False,
            "containsFalseSummitReveal": False,
            "mobileBudget": spec.mobile_budget,
        }
        if spec.mesh_builder is not None:
            mb = spec.mesh_builder(); mn, mx = mb.bounds()
            e["pieceCount"] = 1; e["builtTriangles"] = len(mb.tris); e["bboxMinBlender"] = mn; e["bboxMaxBlender"] = mx
        else:
            e["textureFile"] = f"{spec.cosmetic_id}.png"; e["vfxSpec"] = spec.vfx_spec
        items.append(e)
    return {
        "batch": "COS-02",
        "ownerRequest": "#8241065977",
        "source": "Robux",
        "status": "OFFLINE_PASS_UNTESTED_IN_BLENDER",
        "totalItems": len(items),
        "items": items,
    }


def _hex_rgba(h: str) -> tuple[float, float, float, float]:
    h = h.lstrip("#"); s = [int(h[i:i+2], 16)/255.0 for i in (0,2,4)]
    lin = lambda c: c/12.92 if c<=0.04045 else ((c+0.055)/1.055)**2.4
    return (lin(s[0]), lin(s[1]), lin(s[2]), 1.0)

def _assign_box_uvs(bm: Any, scale: float = 0.6) -> None:
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        nx, ny, nz = abs(face.normal.x), abs(face.normal.y), abs(face.normal.z)
        for loop in face.loops:
            co = loop.vert.co
            u, v = (co.y*scale, co.z*scale) if (nx>=ny and nx>=nz) else ((co.x*scale, co.z*scale) if (ny>=nx and ny>=nz) else (co.x*scale, co.y*scale))
            loop[uv_layer].uv = (u, v)

def _wire_image(nt: Any, p: Path, cs: str) -> Any:
    img = bpy.data.images.load(str(p), check_existing=True); img.colorspace_settings.name = cs
    n = nt.nodes.new("ShaderNodeTexImage"); n.image = img; return n

def _generate_blender(out_dir: Path) -> None:
    if not IN_BLENDER: raise RuntimeError("Blender required")
    tex_dir, exp_dir = out_dir/"textures", out_dir/"exports"
    tex_dir.mkdir(parents=True, exist_ok=True); exp_dir.mkdir(parents=True, exist_ok=True)
    for fn, d in {**generate_vfx_pngs(), **generate_mesh_pbr_pngs(256)}.items(): (tex_dir/fn).write_bytes(d)
    tr_p = tex_dir/"cos02_brushed_trim_roughness.png"
    for spec in COSMETICS:
        if spec.mesh_builder is None: continue
        bpy.ops.wm.read_factory_settings(use_empty=True)
        mats = []
        for idx, (lbl, met, emit) in enumerate((("body", 0.24, 0.0), ("trim", 0.82, 0.0), ("accent", 0.0, 2.2))):
            m = bpy.data.materials.new(f"{spec.cosmetic_id}_{lbl}"); m.use_nodes = True
            nt = m.node_tree; bs = nt.nodes.get("Principled BSDF")
            bs.inputs["Base Color"].default_value = _hex_rgba(spec.colors[idx]); bs.inputs["Metallic"].default_value = met
            if idx == 0:
                nt.links.new(_wire_image(nt, tex_dir/f"{spec.cosmetic_id}_body_albedo.png", "sRGB").outputs["Color"], bs.inputs["Base Color"])
                nt.links.new(_wire_image(nt, tex_dir/f"{spec.cosmetic_id}_body_roughness.png", "Non-Color").outputs["Color"], bs.inputs["Roughness"])
            elif idx == 1:
                nt.links.new(_wire_image(nt, tr_p, "Non-Color").outputs["Color"], bs.inputs["Roughness"])
            if emit > 0:
                bs.inputs["Emission Color"].default_value = _hex_rgba(spec.colors[idx]); bs.inputs["Emission Strength"].default_value = emit
            mats.append(m)
        mb = spec.mesh_builder(); bm = bmesh.new(); bv = [bm.verts.new(v) for v in mb.verts]
        for (a, b, c), mi in zip(mb.tris, mb.mat_ids):
            try: f = bm.faces.new((bv[a], bv[b], bv[c])); f.material_index = mi
            except ValueError: pass
        bm.normal_update(); _assign_box_uvs(bm, scale=0.6)
        mesh = bpy.data.meshes.new(spec.cosmetic_id); bm.to_mesh(mesh); bm.free()
        for m in mats: mesh.materials.append(m)
        o = bpy.data.objects.new(spec.cosmetic_id, mesh); bpy.context.scene.collection.objects.link(o)
        bpy.ops.file.pack_all(); bpy.ops.wm.save_as_mainfile(filepath=str(exp_dir/f"{spec.cosmetic_id}.blend"))
        bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
        bpy.ops.export_scene.gltf(filepath=str(exp_dir/f"{spec.cosmetic_id}.glb"), export_format="GLB", use_selection=True, export_yup=True, export_apply=True)
    (out_dir/"ROBUX_COSMETICS_CATALOG.json").write_text(json.dumps(catalog_manifest(), indent=2)+"\n", encoding="utf-8")

def main() -> None:
    argv = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else sys.argv[1:]
    p = argparse.ArgumentParser(); p.add_argument("--out-dir", default="/tmp/ascend-test/cos02_robux_cosmetics"); p.add_argument("--print-catalog-json", action="store_true")
    a = p.parse_args(argv)
    if a.print_catalog_json: print(json.dumps(catalog_manifest(), indent=2)); return
    _generate_blender(Path(a.out_dir))

if __name__ == "__main__":
    main()
