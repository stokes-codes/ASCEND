"""ART-11D — LIMITLESS Endless Survival Arena (Low/Standard Baseline + Optional HighOnly Layer).

Specs (#8241035982 Owner + #8241065977 Claude Order D):
  - 1 stud = 1 unit, origin (0,0,0) center on floor, +Y up, north -Z (Blender = (X, -Z, Y) so export_yup=True is exact).
  - Interior: 100 wide (X=-50..+50) x 100 deep (Z=-50..+50), ruined monumental walls 26 high (Y=0..26).
  - Flat dark basalt floor at Y = 0.0 (mean luma <= 70/255 — NO bright/white floor!).
  - ZERO solid geometry within 42 studs of center (0,0,0) above Y > 0.01!
  - 8 enemy spawn entrances flush/non-solid (hasCollision=false) on circle radius 38, every 45 deg from north (0,0,-38).
  - Wall decoration sticks out strictly <= 1.40 studs (room_camera.luau 1.60 limit).
  - Optional HighOnly decorative variants (hasCollision=false, castShadow=false, isFloorOverlay=false, <=4 unshadowed lights).
  - Box UVs + 7 seamless procedural PBR PNGs (dark basalt floor + ruined wall albedo/roughness/normal + brushed trim roughness) wired & packed!
  - Zero .luau, zero animation clips, zero contract edits, zero deprecated hexes, reveal=false.

Offline validation:
    python3 assets/blender/gemini/validate_art11d_limitless_arena.py
Headless Blender 5.3.1 export:
    blender --background --factory-startup --python-exit-code 1 \
      --python assets/blender/gemini/art11d_limitless_arena.py -- \
      --out-dir /tmp/ascend-test/art11d_limitless_arena --seed 2026
"""

from __future__ import annotations

import argparse
import json
import math
from pathlib import Path
import struct
import sys
from typing import Any, Sequence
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

PALETTE = {
    "floor": "#2A2730",
    "floor_alt": "#1D1B22",
    "wall": "#3A3442",
    "wall_alt": "#26222C",
    "trim": "#8F7F72",
    "accent": "#E04A7A",
}

CLEAR_RADIUS = 42.0
SPAWN_RADIUS = 38.0
WALL_INSET_MAX = 1.40


def _vadd(a: Vec3, b: Vec3) -> Vec3: return (a[0]+b[0], a[1]+b[1], a[2]+b[2])
def _vsub(a: Vec3, b: Vec3) -> Vec3: return (a[0]-b[0], a[1]-b[1], a[2]-b[2])
def _vdot(a: Vec3, b: Vec3) -> float: return a[0]*b[0]+a[1]*b[1]+a[2]*b[2]
def _vcross(a: Vec3, b: Vec3) -> Vec3: return (a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0])
def _vlen(a: Vec3) -> float: return math.sqrt(_vdot(a, a))
def _vnorm(a: Vec3) -> Vec3:
    ln = _vlen(a); return (a[0]/ln, a[1]/ln, a[2]/ln) if ln > 1e-9 else (0.0, 1.0, 0.0)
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
def game_to_blender(pt: Vec3) -> Vec3: return (pt[0], -pt[2], pt[1])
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
    def box(self, c: Vec3, sz: Vec3, rot: Vec3 = (0.0,0.0,0.0), taper_top: tuple[float,float] = (1.0,1.0), mat_idx: int = 0) -> None:
        hx, hy, hz = sz[0]*0.5, sz[1]*0.5, sz[2]*0.5; tx, tz = taper_top
        bot = [_vadd(c, _rot_xyz(p, *rot)) for p in ((-hx,-hy,-hz),(hx,-hy,-hz),(hx,-hy,hz),(-hx,-hy,hz))]
        top = [_vadd(c, _rot_xyz(p, *rot)) for p in ((-hx*tx,hy,-hz*tz),(hx*tx,hy,-hz*tz),(hx*tx,hy,hz*tz),(-hx*tx,hy,hz*tz))]
        self.loft([bot, top], mat_idx=mat_idx)
    def bounds(self) -> tuple[list[float], list[float]]:
        return ([round(min(v[i] for v in self.verts), 4) for i in range(3)], [round(max(v[i] for v in self.verts), 4) for i in range(3)])


# --------------------------- Baseline Geometry (100x100 inside, 26H walls, Y=0 floor) ---------------------------

def build_limitless_floor() -> MeshBuilder:
    m = MeshBuilder()
    # Flat slab top strictly at Y = 0.0 (100W x 100D inside walls, outer 104x104 under walls)
    m.box((0.0, -0.5, 0.0), (104.0, 1.0, 104.0), mat_idx=0)
    return m


def build_limitless_walls() -> MeshBuilder:
    m = MeshBuilder()
    # Perimeter walls strictly outside |X|,|Z| = 50 (inward ribs protrude <= 1.32 studs -> inner edge >= 48.68!)
    m.box((0.0, 10.0, -51.2), (104.8, 20.0, 2.4), mat_idx=0)
    m.box((0.0, 10.0, 51.2), (104.8, 20.0, 2.4), mat_idx=0)
    m.box((-51.2, 10.0, 0.0), (2.4, 20.0, 100.0), mat_idx=0)
    m.box((51.2, 10.0, 0.0), (2.4, 20.0, 100.0), mat_idx=0)

    # Ruined jagged broken battlements along top Y=20..25.6 (open endless sky!)
    for idx, pos in enumerate((-38.0, -24.0, 24.0, 38.0)):
        h = 5.4 if idx % 2 == 0 else 3.2
        m.box((pos, 20.0 + h * 0.5, -51.2), (7.6, h, 2.3), taper_top=(0.72, 0.85), mat_idx=0)
        m.box((-pos, 20.0 + h * 0.5, 51.2), (7.6, h, 2.3), taper_top=(0.76, 0.85), mat_idx=0)
        m.box((-51.2, 20.0 + h * 0.5, pos), (2.3, h, 7.6), taper_top=(0.85, 0.72), mat_idx=0)
        m.box((51.2, 20.0 + h * 0.5, -pos), (2.3, h, 7.6), taper_top=(0.85, 0.76), mat_idx=0)

    # =========================================================================
    # 4 UNMISTAKABLY DISTINCT EYE-LEVEL (Y=3..18) LANDMARKS & DOOR FRAMES
    # All non-corner protrusions stay strictly <= 1.32 studs inside +-50 (inner >= 48.68 >> 42)
    # =========================================================================

    # 1. NORTH (Z = -50): SHATTERED RIFT GATE (broken open-top splayed jambs, NO flat lintel, zig-zag fault rift)
    for sgn in (-1.0, 1.0):
        # Splayed jagged door jambs curving outward (no connecting top beam!)
        m.box((sgn * 6.2, 6.2, -49.45), (2.0, 12.4, 1.05), rot=(0.0, 0.0, sgn * 0.08), mat_idx=1)
        m.box((sgn * 7.2, 14.2, -49.45), (1.7, 5.4, 1.05), rot=(0.0, 0.0, -sgn * 0.16), taper_top=(0.45, 0.8), mat_idx=0)
        # Flanking diagonal stepped fault scar fissures at eye level (X = +-19, +-31, Y = 4..16)
        m.box((sgn * 18.5, 7.0, -49.55), (1.2, 6.2, 0.85), rot=(0.0, 0.0, sgn * 0.34), mat_idx=1)
        m.box((sgn * 20.2, 13.0, -49.55), (0.9, 5.8, 0.80), rot=(0.0, 0.0, -sgn * 0.28), mat_idx=2)
        m.box((sgn * 30.5, 9.6, -49.55), (2.4, 11.4, 0.88), taper_top=(0.58, 0.9), mat_idx=0)
        m.box((sgn * 30.5, 9.6, -49.18), (0.48, 8.8, 0.28), mat_idx=2)
    # Central 3-segment jagged zig-zag crimson fault rift (Y = 3..17.5, NO plain straight bar!)
    m.box((-0.6, 5.4, -49.55), (0.72, 5.2, 0.72), rot=(0.0, 0.0, -0.22), mat_idx=2)
    m.box((0.5, 10.2, -49.55), (0.72, 5.4, 0.72), rot=(0.0, 0.0, 0.24), mat_idx=2)
    m.box((-0.5, 15.0, -49.55), (0.64, 5.0, 0.72), rot=(0.0, 0.0, -0.18), mat_idx=2)

    # 2. SOUTH (Z = +50): SUNKEN BELL-VAULT GATE (pointed triple-stepped gable arch + twin hanging bell alcoves)
    for sx in (-6.0, 6.0):
        m.box((sx, 5.8, 49.45), (2.2, 11.6, 1.05), mat_idx=1)
    # Pointed triple-stepped gable arch slopes (Y = 11.5..17.8)
    for sgn in (-1.0, 1.0):
        m.box((sgn * 3.8, 13.8, 49.45), (5.8, 1.5, 1.05), rot=(0.0, 0.0, -sgn * 0.56), mat_idx=1)
        m.box((sgn * 1.4, 16.4, 49.45), (3.4, 1.3, 1.05), rot=(0.0, 0.0, -sgn * 0.78), mat_idx=0)
    m.box((0.0, 17.5, 49.35), (1.4, 1.4, 1.05), rot=(0.0, 0.0, math.pi * 0.25), mat_idx=2)
    # Twin eye-level horizontal lantern slits (NOT a vertical bar!)
    m.box((0.0, 5.2, 49.55), (4.6, 0.55, 0.65), mat_idx=2)
    m.box((0.0, 11.8, 49.55), (3.2, 0.55, 0.65), mat_idx=2)
    # Flanking twin arched bell-bay relief alcoves with hanging iron bells (X = +-19, Y = 3.5..16.5)
    for sgn in (-1.0, 1.0):
        bx = sgn * 19.5
        m.box((bx - 3.0, 9.6, 49.48), (1.3, 12.6, 0.98), mat_idx=0)
        m.box((bx + 3.0, 9.6, 49.48), (1.3, 12.6, 0.98), mat_idx=0)
        m.box((bx, 15.8, 49.48), (7.6, 1.2, 0.98), mat_idx=1)
        # Hanging iron bell silhouette at eye level (Y = 7.2..13.2)
        m.box((bx, 13.6, 49.55), (0.45, 3.2, 0.55), mat_idx=1)
        m.box((bx, 9.8, 49.52), (3.4, 4.4, 0.85), taper_top=(0.54, 0.72), mat_idx=1)
        m.box((bx, 7.6, 49.52), (3.9, 0.55, 0.92), mat_idx=2)
    # Upper belfry crown
    m.box((0.0, 22.9, 50.8), (7.2, 5.8, 2.4), taper_top=(0.82, 0.85), mat_idx=0)

    # 3. EAST (X = +50): CHAINED PORTCULLIS GATE (fortress piers + 5 iron teeth + diagonal swept chains)
    for sz in (-6.2, 6.2):
        m.box((49.45, 7.2, sz), (1.05, 14.4, 2.6), taper_top=(0.95, 0.78), mat_idx=1)
    m.box((49.42, 14.8, 0.0), (1.10, 1.8, 15.4), mat_idx=0)
    # 5 heavy hanging portcullis grate teeth (Y = 9.4..14.0)
    for tz in (-3.6, -1.8, 0.0, 1.8, 3.6):
        m.box((49.50, 11.7, tz), (0.78, 4.6, 0.62), taper_top=(1.0, 0.45), mat_idx=1)
    m.box((49.48, 12.6, 0.0), (0.74, 0.55, 10.6), mat_idx=1)
    # Forged glowing chevron emblem above portcullis (Y = 15.6..18.0)
    m.box((49.42, 16.9, -1.4), (0.68, 0.55, 3.2), rot=(0.52, 0.0, 0.0), mat_idx=2)
    m.box((49.42, 16.9, 1.4), (0.68, 0.55, 3.2), rot=(-0.52, 0.0, 0.0), mat_idx=2)
    # Flanking diagonal sculpted iron chains sweeping down across eye level (Z = +-32..+-11, Y = 4.5..17.2)
    for sgn in (-1.0, 1.0):
        for i in range(5):
            t = i / 4.0
            cz = sgn * (31.0 - t * 20.0)
            cy = 16.6 - t * 11.4
            m.box((49.55, cy, cz), (0.68, 1.55, 3.2), rot=(sgn * 0.52, 0.0, 0.0), mat_idx=1 if i % 2 == 0 else 0)
            if i == 2:
                m.box((49.30, cy, cz), (0.38, 0.85, 1.4), rot=(sgn * 0.52, 0.0, 0.0), mat_idx=2)
    m.box((50.8, 23.0, 0.0), (2.4, 6.0, 3.8), taper_top=(0.45, 0.35), mat_idx=1)

    # 4. WEST (X = -50): FRACTURED ORRERY GATE (ringed door arch + giant 12-seg astrolabe ring + diamond plumb-bobs)
    for sz in (-6.0, 6.0):
        m.box((-49.45, 5.6, sz), (1.05, 11.2, 1.9), mat_idx=1)
    # Concentric 12-segment stone/brass astrolabe ring spanning Y = 3..18 centered at (Z=0, Y=10.5)
    ring_r = 7.4
    for i in range(12):
        ang = i * (2.0 * math.pi / 12.0)
        rz = ring_r * math.cos(ang)
        ry = 10.5 + ring_r * math.sin(ang)
        m.box((-49.46, ry, rz), (0.94, 0.92, 4.15), rot=(ang + math.pi * 0.5, 0.0, 0.0), mat_idx=2 if i % 3 == 0 else 1)
    # Broken diagonal meridian bar across ring (clear above door floor at Y=7..16)
    m.box((-49.52, 11.2, 0.0), (0.68, 10.2, 0.72), rot=(0.68, 0.0, 0.0), mat_idx=0)
    # Twin flanking giant diamond plumb-bobs (Z = +-21, Y = 4.5..16.5)
    for sgn in (-1.0, 1.0):
        pz = sgn * 21.5
        m.box((-49.52, 13.8, pz), (0.62, 5.6, 0.62), mat_idx=1)
        m.box((-49.46, 8.2, pz), (0.86, 4.0, 4.0), rot=(math.pi * 0.25, 0.0, 0.0), mat_idx=0)
        m.box((-49.30, 8.2, pz), (0.46, 1.9, 1.9), rot=(math.pi * 0.25, 0.0, 0.0), mat_idx=2)
    for sgn, h in ((-1.0, 5.4), (1.0, 4.4)):
        m.box((-50.8, 20.0 + h * 0.5, sgn * 3.0), (2.3, h, 3.4), rot=(sgn * 0.14, 0.0, 0.0), taper_top=(0.7, 0.55), mat_idx=0)

    # 4 Diagonal Corner Breach Arches (behind NE/SE/SW/NW entrances, r ~ 64 >> 45, zero interior obstruction)
    for sx, sz in ((1.0, -1.0), (1.0, 1.0), (-1.0, 1.0), (-1.0, -1.0)):
        cx, cz = sx * 46.8, sz * 46.8
        yaw = math.atan2(-sx, sz)
        for off in (-4.4, 4.4):
            px = cx + off * math.cos(yaw)
            pz = cz + off * math.sin(yaw)
            m.box((px, 7.2, pz), (1.8, 14.4, 1.8), rot=(0.0, -yaw, 0.0), mat_idx=1)
        m.box((cx, 14.8, cz), (11.0, 1.6, 1.8), rot=(0.0, -yaw, 0.0), mat_idx=0)
        m.box((cx, 16.4, cz), (4.6, 1.6, 1.4), rot=(0.0, -yaw, 0.0), taper_top=(0.62, 0.72), mat_idx=2)
    return m


def build_spawn_rings() -> MeshBuilder:
    """8 non-solid entrance rings raised cleanly above floor (top Y=+0.065) on r=38 every 45 deg from north."""
    m = MeshBuilder()
    for k in range(8):
        ang = k * (math.pi / 4.0)
        cx = SPAWN_RADIUS * math.sin(ang)
        cz = -SPAWN_RADIUS * math.cos(ang)
        segs = 10
        for s in range(segs):
            a0 = s * (2.0 * math.pi / segs)
            px = cx + 2.8 * math.cos(a0)
            pz = cz + 2.8 * math.sin(a0)
            # Raised above floor: Y = +0.005..+0.065 (top +0.065 inside Claude's +0.05..+0.08 spec, zero Z-fighting!)
            m.box((px, 0.035, pz), (1.65, 0.06, 0.34), rot=(0.0, -a0 + math.pi * 0.5, 0.0), mat_idx=2)
    return m


# --------------------------- 3 Optional HighOnly Additive Meshes (wall inset <= 1.36) ---------------------------

def build_high_wall_relief() -> MeshBuilder:
    m = MeshBuilder()
    # Local wall at Z=0, +Z into room (0..1.18 <= 1.40)
    m.box((0.0, 8.0, 0.20), (8.2, 10.0, 0.40), mat_idx=0)
    for sx in (-3.9, 3.9): m.box((sx, 8.0, 0.52), (0.48, 10.4, 0.56), mat_idx=1)
    m.box((0.0, 12.9, 0.58), (8.4, 0.52, 0.64), mat_idx=1)
    m.box((0.0, 8.2, 0.72), (0.56, 6.2, 0.42), mat_idx=2)
    return m

def build_high_sconce_brazier() -> MeshBuilder:
    m = MeshBuilder()
    # Mounted high on wall Z=0 -> +Z <= 1.32
    m.box((0.0, 10.5, 0.16), (1.4, 2.8, 0.32), mat_idx=1)
    m.box((0.0, 10.2, 0.72), (0.72, 0.52, 0.96), mat_idx=1)
    m.box((0.0, 10.95, 0.92), (0.42, 0.96, 0.42), rot=(0.0, math.pi*0.25, 0.0), mat_idx=2)
    return m

def build_high_broken_crown() -> MeshBuilder:
    m = MeshBuilder()
    # Upper wall crown trim Y=18.5..20.4, inset <= 1.30
    m.box((0.0, 19.2, 0.42), (9.6, 1.2, 0.84), mat_idx=0)
    m.box((0.0, 19.9, 0.64), (9.8, 0.55, 1.28), mat_idx=1)
    for ox in (-3.2, 0.0, 3.2):
        m.box((ox, 18.4, 0.68), (0.78, 0.64, 0.68), mat_idx=2 if ox == 0.0 else 1)
    return m


ASSETS: list[dict[str, Any]] = [
    {"id": "limitless_floor", "tier": "Baseline", "solid": True, "builder": build_limitless_floor, "triCap": 32},
    {"id": "limitless_walls", "tier": "Baseline", "solid": True, "builder": build_limitless_walls, "triCap": 2400},
    {"id": "limitless_spawn_rings", "tier": "Baseline", "solid": False, "builder": build_spawn_rings, "triCap": 1400},
    {"id": "limitless_high_wall_relief", "tier": "HighOnly", "solid": False, "builder": build_high_wall_relief, "triCap": 120},
    {"id": "limitless_high_sconce_brazier", "tier": "HighOnly", "solid": False, "builder": build_high_sconce_brazier, "triCap": 80},
    {"id": "limitless_high_broken_crown", "tier": "HighOnly", "solid": False, "builder": build_high_broken_crown, "triCap": 120},
]


# --------------------------- Seamless PBR PNGs (dark floor <=70 luma!) ---------------------------

def _hash2(x: int, y: int, s: int) -> float:
    n = (x*374761393 + y*668265263 + s*1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFFFF) / float(0xFFFFFF)

def _tnoise(u: float, v: float, p: int, s: int) -> float:
    gx, gy = u*p, v*p; x0, y0 = int(math.floor(gx)), int(math.floor(gy)); fx, fy = gx-x0, gy-y0
    sx, sy = fx*fx*(3-2*fx), fy*fy*(3-2*fy); x1, y1 = (x0+1)%p, (y0+1)%p; x0, y0 = x0%p, y0%p
    return ((_hash2(x0,y0,s)*(1-sx)+_hash2(x1,y0,s)*sx)*(1-sy)+(_hash2(x0,y1,s)*(1-sx)+_hash2(x1,y1,s)*sx)*sy)

def _encode_png(w: int, h: int, ct: int, rows: list[bytes]) -> bytes:
    ch = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    return b"\x89PNG\r\n\x1a\n" + ch(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, ct, 0, 0, 0)) + ch(b"IDAT", zlib.compress(b"".join(b"\x00"+r for r in rows), 6)) + ch(b"IEND", b"")

def generate_arena_pbr_maps(size: int = 256, seed: int = 2026) -> dict[str, bytes]:
    out: dict[str, bytes] = {}
    for key, ch, ah, rbase in (("floor", PALETTE["floor"], PALETTE["floor_alt"], 0.72), ("wall", PALETTE["wall"], PALETTE["wall_alt"], 0.68)):
        br, bg, bb = _hex_rgb(ch); ar, ag, ab = _hex_rgb(ah); so = 23 if key == "floor" else 79
        height = [0.0]*(size*size); arows, rrows = [], []
        for y in range(size):
            v = y/float(size); arow, rrow = bytearray(size*3), bytearray(size); ri = int(v*4); bv = (v*4)%1
            for x in range(size):
                u = x/float(size); bu = ((u+(0.5 if ri%2 else 0.0))*2)%1
                ed = min(bu, 1-bu, bv, 1-bv); ehl = max(0.0, 1-ed/0.14)**2; mort = 1.0 if ed < 0.025 else 0.0
                n = _tnoise(u, v, 4, seed+so)*0.6 + _tnoise(u, v, 8, seed+so+11)*0.4
                t = max(0.0, min(1.0, 0.35 + n*0.55 - mort*0.55))
                height[y*size+x] = max(0.0, min(1.0, 0.55 + (n-0.5)*0.4 + ehl*0.14 - mort*0.38))
                arow[x*3] = _clamp_u8(ar+(br-ar)*t+ehl*8); arow[x*3+1] = _clamp_u8(ag+(bg-ag)*t+ehl*8); arow[x*3+2] = _clamp_u8(ab+(bb-ab)*t+ehl*8)
                rrow[x] = _clamp_u8(max(0.08, min(0.95, rbase+(n-0.5)*0.18+mort*0.16-ehl*0.08))*255)
            arows.append(bytes(arow)); rrows.append(bytes(rrow))
        nrows = []
        for y in range(size):
            ym, yp, y0 = ((y-1)%size)*size, ((y+1)%size)*size, y*size; nrow = bytearray(size*3)
            for x in range(size):
                dx = (height[y0+(x+1)%size]-height[y0+(x-1)%size])*16.0
                dy = (height[yp+x]-height[ym+x])*16.0
                nx, ny, nz = _vnorm((-dx, -dy, 1.0))
                nrow[x*3] = _clamp_u8((nx*0.5+0.5)*255); nrow[x*3+1] = _clamp_u8((ny*0.5+0.5)*255); nrow[x*3+2] = _clamp_u8((nz*0.5+0.5)*255)
            nrows.append(bytes(nrow))
        out[f"art11d_{key}_albedo.png"] = _encode_png(size, size, 2, arows)
        out[f"art11d_{key}_roughness.png"] = _encode_png(size, size, 0, rrows)
        out[f"art11d_{key}_normal.png"] = _encode_png(size, size, 2, nrows)
    tr_rows = []
    for y in range(size):
        v = y/float(size); ev = min(v, 1-v); row = bytearray(size)
        for x in range(size):
            u = x/float(size); ed = min(ev, u, 1-u); ehl = max(0.0, 1-ed/0.16)**2
            row[x] = _clamp_u8(max(0.08, min(0.85, 0.30 + (_tnoise(u, v*8.0, 8, seed+99)-0.5)*0.14 - ehl*0.10))*255)
        tr_rows.append(bytes(row))
    out["art11d_brushed_trim_roughness.png"] = _encode_png(size, size, 0, tr_rows)
    return out


def arena_manifest() -> dict[str, Any]:
    spawns = []
    for k in range(8):
        ang_deg = k * 45
        ang = math.radians(ang_deg)
        spawns.append({"index": k, "angleDegFromNorth": ang_deg, "position": [round(SPAWN_RADIUS*math.sin(ang), 3), 0.0, round(-SPAWN_RADIUS*math.cos(ang), 3)]})
    items = []
    for a in ASSETS:
        mb = a["builder"](); mn, mx = mb.bounds()
        items.append({
            "assetId": a["id"], "tier": a["tier"], "hasCollision": a["solid"],
            "isFloorOverlay": False, "castShadow": False, "containsFalseSummitReveal": False,
            "builtTriangles": len(mb.tris), "triCap": a["triCap"], "bboxMinGame": mn, "bboxMaxGame": mx,
        })
    return {
        "batch": "ART-11D",
        "ownerRequest": "#8241035982",
        "claudeSpec": "#8241065977",
        "status": "OFFLINE_PASS_UNTESTED_IN_BLENDER",
        "arenaDimensions": {"width": 100, "depth": 100, "wallHeight": 26, "floorY": 0, "clearCenterRadius": CLEAR_RADIUS},
        "playerStart": [0, 0, 0],
        "enemyEntrances": spawns,
        "presets": {
            "Low": "Baseline floor + walls + 8 flush spawn rings only; 0 HighOnly meshes; 0 accent lights",
            "Standard": "Baseline floor + walls + 8 flush spawn rings only; 0 HighOnly meshes; 0 accent lights",
            "High": "Baseline + additive HighOnly wall reliefs/sconces/broken crowns + 4 unshadowed PointLights (color #E04A7A, range 14, brightness 1.15)",
        },
        "assets": items,
    }


def _hex_rgba(h: str) -> tuple[float, float, float, float]:
    h = h.lstrip("#"); s = [int(h[i:i+2], 16)/255.0 for i in (0,2,4)]
    lin = lambda c: c/12.92 if c<=0.04045 else ((c+0.055)/1.055)**2.4
    return (lin(s[0]), lin(s[1]), lin(s[2]), 1.0)

def _assign_box_uvs(bm: Any, scale: float = 0.20) -> None:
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

def _generate_blender(out_dir: Path, seed: int) -> None:
    if not IN_BLENDER: raise RuntimeError("Blender required")
    tex_dir, exp_dir = out_dir/"textures", out_dir/"exports"
    tex_dir.mkdir(parents=True, exist_ok=True); exp_dir.mkdir(parents=True, exist_ok=True)
    for fn, d in generate_arena_pbr_maps(256, seed=seed).items(): (tex_dir/fn).write_bytes(d)
    tr_p = tex_dir/"art11d_brushed_trim_roughness.png"
    for a in ASSETS:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        pk = "floor" if "floor" in a["id"] else "wall"
        mats = []
        for idx, (lbl, met, emit) in enumerate((("body", 0.08, 0.0), ("trim", 0.82, 0.0), ("accent", 0.0, 2.0))):
            m = bpy.data.materials.new(f"{a['id']}_{lbl}"); m.use_nodes = True
            nt = m.node_tree; bs = nt.nodes.get("Principled BSDF")
            ch = (PALETTE[pk], PALETTE["trim"], PALETTE["accent"])[idx]
            bs.inputs["Base Color"].default_value = _hex_rgba(ch); bs.inputs["Metallic"].default_value = met
            if idx == 0:
                nt.links.new(_wire_image(nt, tex_dir/f"art11d_{pk}_albedo.png", "sRGB").outputs["Color"], bs.inputs["Base Color"])
                nt.links.new(_wire_image(nt, tex_dir/f"art11d_{pk}_roughness.png", "Non-Color").outputs["Color"], bs.inputs["Roughness"])
                nn = _wire_image(nt, tex_dir/f"art11d_{pk}_normal.png", "Non-Color")
                nm = nt.nodes.new("ShaderNodeNormalMap"); nm.inputs["Strength"].default_value = 0.85
                nt.links.new(nn.outputs["Color"], nm.inputs["Color"]); nt.links.new(nm.outputs["Normal"], bs.inputs["Normal"])
            elif idx == 1:
                nt.links.new(_wire_image(nt, tr_p, "Non-Color").outputs["Color"], bs.inputs["Roughness"])
            if emit > 0:
                bs.inputs["Emission Color"].default_value = _hex_rgba(ch); bs.inputs["Emission Strength"].default_value = emit
            mats.append(m)
        mb = a["builder"](); bm = bmesh.new(); bv = [bm.verts.new(game_to_blender(v)) for v in mb.verts]
        for (i0, i1, i2), mi in zip(mb.tris, mb.mat_ids):
            try: f = bm.faces.new((bv[i0], bv[i1], bv[i2])); f.material_index = mi
            except ValueError: pass
        bm.normal_update(); _assign_box_uvs(bm, scale=0.20)
        mesh = bpy.data.meshes.new(a["id"]); bm.to_mesh(mesh); bm.free()
        for m in mats: mesh.materials.append(m)
        o = bpy.data.objects.new(a["id"], mesh); bpy.context.scene.collection.objects.link(o)
        bpy.ops.file.pack_all(); bpy.ops.wm.save_as_mainfile(filepath=str(exp_dir/f"{a['id']}.blend"))
        bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
        bpy.ops.export_scene.gltf(filepath=str(exp_dir/f"{a['id']}.glb"), export_format="GLB", use_selection=True, export_yup=True, export_apply=True)
    (out_dir/"LIMITLESS_ARENA_MANIFEST.json").write_text(json.dumps(arena_manifest(), indent=2)+"\n", encoding="utf-8")

def main() -> None:
    argv = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else sys.argv[1:]
    p = argparse.ArgumentParser(); p.add_argument("--out-dir", default="/tmp/ascend-test/art11d_limitless_arena"); p.add_argument("--seed", type=int, default=2026); p.add_argument("--print-manifest-json", action="store_true")
    a = p.parse_args(argv)
    if a.print_manifest_json: print(json.dumps(arena_manifest(), indent=2)); return
    _generate_blender(Path(a.out_dir), seed=a.seed)

if __name__ == "__main__":
    main()
