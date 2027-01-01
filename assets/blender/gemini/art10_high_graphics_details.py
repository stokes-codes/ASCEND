"""ART-10 — Additive High Graphics Preset Visual Fidelity Layer for ASCEND F1–F100.

Owner Request #8240086787:
  - Opt-in `HighOnly` decorative architectural variants, upgraded 512x512 seamless procedural
    PBR maps (albedo + roughness + tangent-space normal), and bounded lighting-accent specs
    for all 5 Tower realm bands covering EXACTLY F1–F100 (capped per #8231791205).
  - Retains 100% of existing Low/Standard baseline assets and collision geometry unchanged.
  - Zero edits to frozen PRs (#183–#194), zero .luau, zero animation clips, zero contracts.

Hard guardrails:
  - `hasCollision = false`, `changesCollisionGeometry = false` on all 20 additive meshes.
  - Wall inset depth strictly `<= 1.40` studs (under `tests/room_camera.luau` 1.60 limit).
  - `isFloorOverlay = false` on all meshes (protects F100 rule: white on floor = safe only).
  - `containsFalseSummitReveal = false` on all meshes, textures, and lighting accents.
  - Max High accent lights per room `<= 4`, `shadows = false`, subordinate to combat warnings.
  - Zero deprecated yellow/gold hexes anywhere in source or docs.

Offline validation:
    python3 assets/blender/gemini/validate_art10_high_graphics_details.py
Headless Blender 5.3.1 export:
    blender --background --factory-startup --python-exit-code 1 \
      --python assets/blender/gemini/art10_high_graphics_details.py -- \
      --out-dir /tmp/ascend-test/art10_high_graphics --seed 2026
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

WALL_INSET_MAX = 1.40  # <= 1.60 room_camera.luau hard limit
TEX_SIZE = 512
BOSS_FLOORS = {25, 50, 75, 100}
SPECIAL_FLOOR_BANDS = {
    "forgotten_depths": {10, 15, 19, 22},
    "crimson_abyss": {31, 36, 42, 46},
    "shattered_realm": {57, 62, 67, 72},
    "fallen_kingdom": {81, 86, 91, 96},
}


# --------------------------- Pure-Python vector & mesh builder ---------------------------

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
    cx, sx = math.cos(rx), math.sin(rx); y, z = y * cx - z * sx, y * sx + z * cx
    cy, sy = math.cos(ry), math.sin(ry); x, z = x * cy + z * sy, -x * sy + z * cy
    cz, sz = math.cos(rz), math.sin(rz); x, y = x * cz - y * sz, x * sz + y * cz
    return (x, y, z)


def _signed_volume(verts: Sequence[Vec3], tris: Sequence[Tri]) -> float:
    return sum(_vdot(verts[a], _vcross(verts[b], verts[c])) for a, b, c in tris) / 6.0


def _centroid(pts: Sequence[Vec3]) -> Vec3:
    n = float(len(pts))
    return (sum(p[0] for p in pts) / n, sum(p[1] for p in pts) / n, sum(p[2] for p in pts) / n)


def _make_ring(center: Vec3, rx: float, ry: float, segs: int, rot: Vec3 = (0.0, 0.0, 0.0)) -> list[Vec3]:
    return [
        _vadd(
            center,
            _rot_xyz((rx * math.cos(2.0 * math.pi * i / segs), ry * math.sin(2.0 * math.pi * i / segs), 0.0), *rot),
        )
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
        sv: list[Vec3] = []
        st: list[Tri] = []
        for r in rings:
            sv.extend(r)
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

    def tube(self, pts: Sequence[Vec3], radii: Sequence[float], segs: int = 6, mat_idx: int = 0, closed: bool = False) -> None:
        n = len(pts)
        tangs = [
            _vnorm(
                _vsub(pts[(i + 1) % n], pts[(i - 1) % n])
                if closed
                else (_vsub(pts[1], pts[0]) if i == 0 else (_vsub(pts[-1], pts[-2]) if i == n - 1 else _vsub(pts[i + 1], pts[i - 1])))
            )
            for i in range(n)
        ]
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
            rings.append([
                _vadd(pts[i], _vadd(_vmul(u, r * math.cos(2.0 * math.pi * s / segs)), _vmul(v, r * math.sin(2.0 * math.pi * s / segs))))
                for s in range(segs)
            ])
        if closed:
            sv: list[Vec3] = []
            st: list[Tri] = []
            for r in rings:
                sv.extend(r)
            for ri in range(n):
                rn = (ri + 1) % n
                a0, b0 = ri * segs, rn * segs
                for si in range(segs):
                    sn = (si + 1) % segs
                    st.append((a0 + si, a0 + sn, b0 + sn))
                    st.append((a0 + si, b0 + sn, b0 + si))
            self.add_shell(sv, st, mat_idx)
        else:
            self.loft(rings, mat_idx=mat_idx)

    def torus(self, center: Vec3, major_r: float, minor_r: float, major_segs: int = 12, minor_segs: int = 5, rot: Vec3 = (0.0, 0.0, 0.0), mat_idx: int = 1) -> None:
        pts = [
            _vadd(center, _rot_xyz((major_r * math.cos(2.0 * math.pi * i / major_segs), major_r * math.sin(2.0 * math.pi * i / major_segs), 0.0), *rot))
            for i in range(major_segs)
        ]
        self.tube(pts, [minor_r] * major_segs, segs=minor_segs, mat_idx=mat_idx, closed=True)

    def box(self, center: Vec3, size: Vec3, rot: Vec3 = (0.0, 0.0, 0.0), taper_top: tuple[float, float] = (1.0, 1.0), mat_idx: int = 0) -> None:
        hx, hy, hz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
        tx, ty = taper_top
        bot = [_vadd(center, _rot_xyz(p, *rot)) for p in ((-hx, -hy, -hz), (hx, -hy, -hz), (hx, hy, -hz), (-hx, hy, -hz))]
        top = [_vadd(center, _rot_xyz(p, *rot)) for p in ((-hx * tx, -hy * ty, hz), (hx * tx, -hy * ty, hz), (hx * tx, hy * ty, hz), (-hx * tx, hy * ty, hz))]
        self.loft([bot, top], mat_idx=mat_idx)

    def spike(self, base: Vec3, tip: Vec3, radius: float, segs: int = 4, mat_idx: int = 2) -> None:
        self.tube([base, _vadd(_vmul(base, 0.52), _vmul(tip, 0.48)), tip], [radius, radius * 0.54, max(0.03, radius * 0.14)], segs=segs, mat_idx=mat_idx)

    def bounds(self) -> tuple[list[float], list[float]]:
        return (
            [round(min(v[i] for v in self.verts), 4) for i in range(3)],
            [round(max(v[i] for v in self.verts), 4) for i in range(3)],
        )


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


# --------------------------- Realm Definitions (Strictly F1–F100) ---------------------------

@dataclass(frozen=True)
class RealmBand:
    realm_id: str
    display_name: str
    floor_start: int
    floor_end: int
    stone_hex: str
    stone_alt_hex: str
    trim_hex: str
    accent_hex: str
    vein_hex: str | None
    texture_motif: str
    light_color_hex: str
    light_range: float
    light_brightness: float
    max_lights_per_room: int
    atmosphere_density_delta: float
    specular_bias: float
    roughness_base: float
    roughness_span: float


REALMS: tuple[RealmBand, ...] = (
    RealmBand(
        realm_id="ashen_entry",
        display_name="Ashen Entry (F1–F5)",
        floor_start=1,
        floor_end=5,
        stone_hex="#4B4340",
        stone_alt_hex="#36302E",
        trim_hex="#A8836B",
        accent_hex="#E85A3A",
        vein_hex=None,
        texture_motif="basalt_ashlar",
        light_color_hex="#F07B4A",
        light_range=12.0,
        light_brightness=1.15,
        max_lights_per_room=3,
        atmosphere_density_delta=0.02,
        specular_bias=0.35,
        roughness_base=0.72,
        roughness_span=0.16,
    ),
    RealmBand(
        realm_id="forgotten_depths",
        display_name="Forgotten Depths (F6–F25)",
        floor_start=6,
        floor_end=25,
        stone_hex="#443835",
        stone_alt_hex="#2E2624",
        trim_hex="#9A7B64",
        accent_hex="#F26A36",
        vein_hex="#7A3624",
        texture_motif="kiln_slag",
        light_color_hex="#F27642",
        light_range=13.0,
        light_brightness=1.25,
        max_lights_per_room=4,
        atmosphere_density_delta=0.03,
        specular_bias=0.40,
        roughness_base=0.68,
        roughness_span=0.20,
    ),
    RealmBand(
        realm_id="crimson_abyss",
        display_name="Crimson Abyss (F26–F50)",
        floor_start=26,
        floor_end=50,
        stone_hex="#5A3042",
        stone_alt_hex="#3A1D2B",
        trim_hex="#D2DCEB",
        accent_hex="#E04A7A",
        vein_hex="#9E2448",
        texture_motif="faceted_obsidian",
        light_color_hex="#E6628E",
        light_range=13.5,
        light_brightness=1.20,
        max_lights_per_room=4,
        atmosphere_density_delta=0.025,
        specular_bias=0.62,
        roughness_base=0.36,
        roughness_span=0.22,
    ),
    RealmBand(
        realm_id="shattered_realm",
        display_name="Shattered Realm (F51–F75)",
        floor_start=51,
        floor_end=75,
        stone_hex="#474C62",
        stone_alt_hex="#2E3242",
        trim_hex="#C4AE84",
        accent_hex="#A45BFF",
        vein_hex="#6A44A8",
        texture_motif="astrolabe_slate",
        light_color_hex="#AE72FF",
        light_range=14.0,
        light_brightness=1.18,
        max_lights_per_room=4,
        atmosphere_density_delta=0.03,
        specular_bias=0.52,
        roughness_base=0.50,
        roughness_span=0.22,
    ),
    RealmBand(
        realm_id="fallen_kingdom",
        display_name="Fallen Kingdom (F76–F100)",
        floor_start=76,
        floor_end=100,
        stone_hex="#A4AAB8",
        stone_alt_hex="#828A9C",
        trim_hex="#5B6478",
        accent_hex="#B8D4FF",
        vein_hex="#C8B07C",
        texture_motif="sovereign_marble",
        light_color_hex="#B8D4FF",
        light_range=13.0,
        light_brightness=1.05,
        max_lights_per_room=4,
        atmosphere_density_delta=0.015,
        specular_bias=0.58,
        roughness_base=0.34,
        roughness_span=0.18,
    ),
)


# --------------------------- 20 Additive High-Only Meshes (5 realms x 4 roles) ---------------------------

# Local coordinate convention:
#   - X = along wall (-w..+w)
#   - Y = protrusion INTO room from wall plane (0.0 = flush against wall, MUST stay <= 1.40)
#   - Z = vertical height above room floor (studs)

def _build_wall_relief(realm_idx: int) -> MeshBuilder:
    m = MeshBuilder()
    # Backing recessed plate flush at Y=0..0.28
    m.box((0.0, 0.14, 5.2), (6.4, 0.28, 7.6), mat_idx=0)
    # Brushed-metal bevel frame (0.82 metallic)
    for sx in (-3.05, 3.05):
        m.box((sx, 0.42, 5.2), (0.34, 0.44, 7.8), mat_idx=1)
    for sz in (1.45, 8.95):
        m.box((0.0, 0.44, sz), (6.44, 0.48, 0.36), mat_idx=1)
    if realm_idx == 0:
        # Ashen Entry: vertical ashlar ribs + small keystone seal
        for ox in (-1.8, -0.6, 0.6, 1.8):
            m.box((ox, 0.46, 5.2), (0.42, 0.42, 6.2), taper_top=(0.86, 0.85), mat_idx=0)
        m.box((0.0, 0.64, 7.4), (0.95, 0.56, 0.95), rot=(0.0, math.pi * 0.25, 0.0), mat_idx=2)
    elif realm_idx == 1:
        # Forgotten Depths: riveted furnace grate relief
        for ox in (-1.9, -0.95, 0.0, 0.95, 1.9):
            m.box((ox, 0.46, 5.2), (0.28, 0.46, 6.4), mat_idx=1)
        for sz in (3.0, 5.2, 7.4):
            m.box((0.0, 0.56, sz), (5.6, 0.34, 0.30), mat_idx=0)
        m.box((0.0, 0.68, 5.2), (1.1, 0.34, 0.42), mat_idx=2)
    elif realm_idx == 2:
        # Crimson Abyss: faceted mirror-glass lancet chevrons
        for sgn in (-1.0, 1.0):
            m.box((sgn * 1.35, 0.48, 4.9), (0.55, 0.46, 5.6), rot=(0.0, sgn * 0.14, 0.0), taper_top=(0.55, 0.8), mat_idx=1)
            m.spike((sgn * 0.65, 0.58, 3.2), (sgn * 0.22, 0.86, 7.8), 0.26, segs=4, mat_idx=2)
    elif realm_idx == 3:
        # Shattered Realm: tilted astrolabe ring inset
        m.torus((0.0, 0.52, 5.2), 1.95, 0.14, major_segs=14, minor_segs=4, rot=(math.pi * 0.5, 0.0, 0.0), mat_idx=1)
        m.torus((0.0, 0.64, 5.2), 1.15, 0.10, major_segs=12, minor_segs=4, rot=(math.pi * 0.5, 0.24, 0.0), mat_idx=2)
        m.box((0.0, 0.48, 5.2), (0.28, 0.38, 6.4), mat_idx=1)
    else:
        # Fallen Kingdom: classical fluted marble pilaster bay with tiny crest seam
        for ox in (-1.95, -0.65, 0.65, 1.95):
            m.box((ox, 0.46, 5.2), (0.48, 0.44, 6.4), taper_top=(0.94, 0.92), mat_idx=0)
        m.box((0.0, 0.60, 8.2), (1.35, 0.46, 0.56), mat_idx=1)
        m.box((0.0, 0.72, 8.2), (0.52, 0.30, 0.26), mat_idx=2)
    return m


def _build_cornice_crown(realm_idx: int) -> MeshBuilder:
    m = MeshBuilder()
    # Mounted high along wall top (Z >= 9.0) — completely out of camera/combat corridor
    m.box((0.0, 0.36, 9.6), (8.2, 0.72, 0.85), mat_idx=0)
    m.box((0.0, 0.66, 10.25), (8.4, 1.08, 0.55), taper_top=(1.0, 1.08), mat_idx=1)
    m.box((0.0, 0.84, 10.75), (8.5, 1.04, 0.38), mat_idx=0)
    dentil_count = 7 if realm_idx in (0, 4) else 5
    span = 6.6
    for i in range(dentil_count):
        ox = -span * 0.5 + i * (span / max(1, dentil_count - 1))
        if realm_idx == 2:
            m.spike((ox, 0.72, 9.8), (ox, 1.06, 9.05), 0.22, segs=4, mat_idx=2 if i == dentil_count // 2 else 1)
        elif realm_idx == 3:
            m.box((ox, 0.82, 9.45), (0.44, 0.44, 0.44), rot=(0.0, math.pi * 0.25, 0.0), mat_idx=2 if i % 2 == 1 else 1)
        else:
            m.box((ox, 0.72, 9.25), (0.52, 0.54, 0.50), mat_idx=2 if (realm_idx == 1 and i == dentil_count // 2) else 1)
    return m


def _build_sconce_bracket(realm_idx: int) -> MeshBuilder:
    m = MeshBuilder()
    # Backplate anchored at Y=0..0.24, Z=5.8..8.2; max protrusion strictly <= 1.36
    m.box((0.0, 0.14, 7.0), (1.08, 0.28, 2.2), taper_top=(0.76, 0.9), mat_idx=1)
    m.tube([(0.0, 0.24, 6.4), (0.0, 0.68, 6.72), (0.0, 0.92, 7.12)], [0.16, 0.13, 0.11], segs=6, mat_idx=1)
    if realm_idx in (0, 1):
        # Iron brazier cup + sculpted ember flame
        m.loft([_make_ring((0.0, 0.92, 7.14), 0.24, 0.22, 6), _make_ring((0.0, 0.92, 7.56), 0.36, 0.34, 6)], mat_idx=1)
        m.spike((0.0, 0.92, 7.50), (0.0, 0.92, 8.38), 0.22, segs=5, mat_idx=2)
    elif realm_idx == 2:
        # Floating prism shard inside brushed-silver cradle
        m.box((0.0, 0.92, 7.22), (0.48, 0.44, 0.20), mat_idx=1)
        m.spike((0.0, 0.92, 7.36), (0.0, 0.92, 8.32), 0.20, segs=4, mat_idx=2)
    elif realm_idx == 3:
        # Mini brass orrery halo + rift crystal core
        m.torus((0.0, 0.92, 7.62), 0.38, 0.05, major_segs=10, minor_segs=4, rot=(math.pi * 0.5, 0.3, 0.0), mat_idx=1)
        m.box((0.0, 0.92, 7.62), (0.26, 0.26, 0.42), rot=(0.0, 0.0, math.pi * 0.25), mat_idx=2)
    else:
        # Sovereign lantern cage (elevated pale-blue accent, NOT on floor)
        m.box((0.0, 0.92, 7.18), (0.52, 0.52, 0.16), mat_idx=1)
        m.box((0.0, 0.92, 8.06), (0.56, 0.56, 0.20), taper_top=(0.58, 0.58), mat_idx=1)
        m.box((0.0, 0.92, 7.62), (0.30, 0.30, 0.62), mat_idx=2)
    return m


def _build_pillar_collar(realm_idx: int) -> MeshBuilder:
    m = MeshBuilder()
    # Non-colliding decorative wrap band mounted around existing perimeter column at Z=6.2..7.8
    # Inner face tucked flush, outer projection <= 1.25 studs from pillar center
    segs = 8 if realm_idx in (0, 1, 4) else (6 if realm_idx == 2 else 10)
    r_inner = 0.88
    m.loft([_make_ring((0.0, 0.0, 6.2), r_inner, r_inner, segs), _make_ring((0.0, 0.0, 7.1), r_inner + 0.16, r_inner + 0.16, segs), _make_ring((0.0, 0.0, 7.6), r_inner + 0.08, r_inner + 0.08, segs)], mat_idx=0)
    m.torus((0.0, 0.0, 6.28), r_inner + 0.06, 0.09, major_segs=12, minor_segs=4, mat_idx=1)
    m.torus((0.0, 0.0, 7.56), r_inner + 0.10, 0.10, major_segs=12, minor_segs=4, mat_idx=1)
    n_gems = 4
    for i in range(n_gems):
        a = i * (2.0 * math.pi / n_gems) + (math.pi * 0.25 if realm_idx == 3 else 0.0)
        gx, gy = (r_inner + 0.16) * math.cos(a), (r_inner + 0.16) * math.sin(a)
        m.box((gx, gy, 6.96), (0.20, 0.20, 0.42), rot=(0.0, 0.0, a), mat_idx=2)
    return m


ROLE_SPECS: tuple[tuple[str, int, Callable[[int], MeshBuilder], str], ...] = (
    ("wall_relief_panel", 360, _build_wall_relief, "wall_mid"),
    ("cornice_crown_trim", 320, _build_cornice_crown, "wall_top"),
    ("sconce_bracket_accent", 320, _build_sconce_bracket, "wall_sconce"),
    ("pillar_filigree_collar", 320, _build_pillar_collar, "pillar_high"),
)


# --------------------------- Seamless 512x512 Procedural PBR Texture Generator ---------------------------

def _hash2(x: int, y: int, seed: int) -> float:
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFFFF) / float(0xFFFFFF)


def _tile_noise(u: float, v: float, period: int, seed: int) -> float:
    gx, gy = u * period, v * period
    x0, y0 = int(math.floor(gx)), int(math.floor(gy))
    fx, fy = gx - x0, gy - y0
    sx, sy = fx * fx * (3.0 - 2.0 * fx), fy * fy * (3.0 - 2.0 * fy)
    x1, y1 = (x0 + 1) % period, (y0 + 1) % period
    x0, y0 = x0 % period, y0 % period
    n00 = _hash2(x0, y0, seed)
    n10 = _hash2(x1, y0, seed)
    n01 = _hash2(x0, y1, seed)
    n11 = _hash2(x1, y1, seed)
    return (n00 * (1.0 - sx) + n10 * sx) * (1.0 - sy) + (n01 * (1.0 - sx) + n11 * sx) * sy


def _fbm_tile(u: float, v: float, seed: int) -> float:
    return (
        0.52 * _tile_noise(u, v, 4, seed)
        + 0.28 * _tile_noise(u, v, 8, seed + 17)
        + 0.14 * _tile_noise(u, v, 16, seed + 37)
        + 0.06 * _tile_noise(u, v, 32, seed + 71)
    )


def _encode_png(w: int, h: int, color_type: int, rows: list[bytes]) -> bytes:
    def chunk(tag: bytes, data: bytes) -> bytes:
        crc = zlib.crc32(tag + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)

    raw = b"".join(b"\x00" + r for r in rows)
    ihdr = struct.pack(">IIBBBBB", w, h, 8, color_type, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(raw, level=6)) + chunk(b"IEND", b"")


def _clamp_u8(x: float) -> int:
    return 0 if x <= 0.0 else (255 if x >= 255.0 else int(round(x)))


def generate_realm_pbr_maps(realm: RealmBand, size: int = TEX_SIZE, seed: int = 2026) -> dict[str, bytes]:
    """Generate 3 seamless PBR PNGs (albedo RGB, roughness L, tangent-space normal RGB)."""
    base_rgb = hex_to_rgb(realm.stone_hex)
    alt_rgb = hex_to_rgb(realm.stone_alt_hex)
    vein_rgb = hex_to_rgb(realm.vein_hex) if realm.vein_hex else None
    r_seed = seed + sum(ord(c) for c in realm.realm_id) * 13

    # Build normalized height grid [0..1] first so normal map matches exact surface detail
    # Downsample noise evaluation to 128x128 bilinearly? No — 512x512 pure math in Python is ~2.5s per realm,
    # so use 128x128 macro + fast deterministic micro variation? Actually keep exact 512x512 via
    # fast precomputed grid upsampling for smooth low-freq FBM + exact per-pixel bevels/joints!
    g_n = 64
    macro = [[_fbm_tile(ix / g_n, iy / g_n, r_seed) for ix in range(g_n)] for iy in range(g_n)]

    def sample_macro(u: float, v: float) -> float:
        fx, fy = u * g_n, v * g_n
        x0, y0 = int(fx) % g_n, int(fy) % g_n
        x1, y1 = (x0 + 1) % g_n, (y0 + 1) % g_n
        tx, ty = fx - int(fx), fy - int(fy)
        return (
            (macro[y0][x0] * (1.0 - tx) + macro[y0][x1] * tx) * (1.0 - ty)
            + (macro[y1][x0] * (1.0 - tx) + macro[y1][x1] * tx) * ty
        )

    height = [0.0] * (size * size)
    alb_rows: list[bytes] = []
    rgh_rows: list[bytes] = []
    vein_hits = 0

    for y in range(size):
        v = y / float(size)
        alb_row = bytearray(size * 3)
        rgh_row = bytearray(size)
        y_off = y * size
        for x in range(size):
            u = x / float(size)
            n = sample_macro(u, v)
            # Crisp ashlar/tile seam bevel formula matching approved trim standard
            row_idx = int(v * 4.0)
            u_off = (u + (0.5 if row_idx % 2 == 1 else 0.0)) % 1.0
            bu = (u_off * 2.0) % 1.0
            bv = (v * 4.0) % 1.0
            ed_d = min(bu, 1.0 - bu, bv, 1.0 - bv)
            edge_hl = max(0.0, 1.0 - ed_d / 0.14) ** 2
            mortar = 1.0 if ed_d < 0.022 else 0.0

            h_val = 0.55 + (n - 0.5) * 0.42 + edge_hl * 0.14 - mortar * 0.40
            # Blend base/alt stone tones
            blend = max(0.0, min(1.0, 0.35 + n * 0.58 - mortar * 0.55))
            r = alt_rgb[0] + (base_rgb[0] - alt_rgb[0]) * blend + edge_hl * 14.0
            g = alt_rgb[1] + (base_rgb[1] - alt_rgb[1]) * blend + edge_hl * 14.0
            b = alt_rgb[2] + (base_rgb[2] - alt_rgb[2]) * blend + edge_hl * 14.0

            rough = realm.roughness_base + (n - 0.5) * realm.roughness_span + mortar * 0.18 - edge_hl * 0.10

            # Realm-specific signature detail
            if realm.texture_motif == "sovereign_marble" and vein_rgb is not None:
                # Sparse meandering gold-brass marble veins (strictly < 12% pixel coverage)
                warp = math.sin(2.0 * math.pi * (u * 2.0 + v * 1.0 + n * 0.85))
                if abs(warp) < 0.095 and mortar == 0.0:
                    vt = (1.0 - abs(warp) / 0.095) ** 1.6
                    r = r + (vein_rgb[0] - r) * vt * 0.72
                    g = g + (vein_rgb[1] - g) * vt * 0.72
                    b = b + (vein_rgb[2] - b) * vt * 0.72
                    rough -= vt * 0.14
                    h_val += vt * 0.06
                    vein_hits += 1
            elif realm.texture_motif == "kiln_slag" and vein_rgb is not None:
                warp = math.sin(2.0 * math.pi * (u * 3.0 - v * 2.0 + n * 0.9))
                if warp > 0.86 and mortar == 0.0:
                    vt = (warp - 0.86) / 0.14
                    r += (vein_rgb[0] - r) * vt * 0.65
                    g += (vein_rgb[1] - g) * vt * 0.65
                    b += (vein_rgb[2] - b) * vt * 0.65
                    rough += vt * 0.10
                    vein_hits += 1
            elif realm.texture_motif == "faceted_obsidian" and vein_rgb is not None:
                facet = math.sin(2.0 * math.pi * (u * 2.0 + v * 2.0)) * math.cos(2.0 * math.pi * (u * 1.0 - v * 3.0))
                if facet > 0.68 and mortar == 0.0:
                    vt = (facet - 0.68) / 0.32
                    r += (vein_rgb[0] - r) * vt * 0.55
                    g += (vein_rgb[1] - g) * vt * 0.55
                    b += (vein_rgb[2] - b) * vt * 0.55
                    rough -= vt * 0.12
                    h_val += vt * 0.10
                    vein_hits += 1
            elif realm.texture_motif == "astrolabe_slate" and vein_rgb is not None:
                # Subtle concentric inscribed arc
                du, dv = u - 0.5, v - 0.5
                rad = math.sqrt(du * du + dv * dv)
                if abs(rad - 0.34) < 0.012 or abs(rad - 0.18) < 0.008:
                    r += (vein_rgb[0] - r) * 0.45
                    g += (vein_rgb[1] - g) * 0.45
                    b += (vein_rgb[2] - b) * 0.45
                    h_val -= 0.12
                    rough -= 0.08
                    vein_hits += 1

            height[y_off + x] = max(0.0, min(1.0, h_val))
            i3 = x * 3
            alb_row[i3] = _clamp_u8(r)
            alb_row[i3 + 1] = _clamp_u8(g)
            alb_row[i3 + 2] = _clamp_u8(b)
            rgh_row[x] = _clamp_u8(max(0.05, min(0.98, rough)) * 255.0)
        alb_rows.append(bytes(alb_row))
        rgh_rows.append(bytes(rgh_row))

    # Derive seamless tangent-space normal map from height field via periodic central differences
    nrm_rows: list[bytes] = []
    strength = 18.0
    for y in range(size):
        ym = ((y - 1) % size) * size
        yp = ((y + 1) % size) * size
        y0 = y * size
        nrow = bytearray(size * 3)
        for x in range(size):
            xm = (x - 1) % size
            xp = (x + 1) % size
            dx = (height[y0 + xp] - height[y0 + xm]) * strength
            dy = (height[yp + x] - height[ym + x]) * strength
            nx, ny, nz = _vnorm((-dx, -dy, 1.0))
            i3 = x * 3
            nrow[i3] = _clamp_u8((nx * 0.5 + 0.5) * 255.0)
            nrow[i3 + 1] = _clamp_u8((ny * 0.5 + 0.5) * 255.0)
            nrow[i3 + 2] = _clamp_u8((nz * 0.5 + 0.5) * 255.0)
        nrm_rows.append(bytes(nrow))

    return {
        f"art10_{realm.realm_id}_albedo.png": _encode_png(size, size, 2, alb_rows),
        f"art10_{realm.realm_id}_roughness.png": _encode_png(size, size, 0, rgh_rows),
        f"art10_{realm.realm_id}_normal.png": _encode_png(size, size, 2, nrm_rows),
    }


def measure_vein_ratio(realm: RealmBand, size: int = 128, seed: int = 2026) -> float:
    """Quick deterministic check verifying sparse marble vein coverage (< 12%)."""
    if realm.texture_motif != "sovereign_marble":
        return 0.0
    r_seed = seed + sum(ord(c) for c in realm.realm_id) * 13
    g_n = 32
    macro = [[_fbm_tile(ix / g_n, iy / g_n, r_seed) for ix in range(g_n)] for iy in range(g_n)]
    hits = 0
    for y in range(size):
        v = y / float(size)
        row_idx = int(v * 4.0)
        bv = (v * 4.0) % 1.0
        for x in range(size):
            u = x / float(size)
            u_off = (u + (0.5 if row_idx % 2 == 1 else 0.0)) % 1.0
            bu = (u_off * 2.0) % 1.0
            ed_d = min(bu, 1.0 - bu, bv, 1.0 - bv)
            if ed_d < 0.022:
                continue
            n = macro[int(v * g_n) % g_n][int(u * g_n) % g_n]
            if abs(math.sin(2.0 * math.pi * (u * 2.0 + v * 1.0 + n * 0.85))) < 0.095:
                hits += 1
    return hits / float(size * size)


# --------------------------- Manifest & Per-Floor Coverage (Strictly F1–F100) ---------------------------

def _realm_for_floor(floor_num: int) -> RealmBand:
    for r in REALMS:
        if r.floor_start <= floor_num <= r.floor_end:
            return r
    raise ValueError(f"Floor {floor_num} outside strictly enforced 1..100 cap")


def _floor_room_class(floor_num: int, realm: RealmBand) -> str:
    if floor_num in BOSS_FLOORS:
        return "boss"
    if floor_num in SPECIAL_FLOOR_BANDS.get(realm.realm_id, set()):
        return "special"
    if floor_num <= 5:
        return "entry"
    return "standard"


def high_graphics_manifest() -> dict[str, Any]:
    assets: list[dict[str, Any]] = []
    realm_tri_totals: dict[str, dict[str, int]] = {}
    for ri, realm in enumerate(REALMS):
        role_tris: dict[str, int] = {}
        for role_name, tri_cap, builder, mount_zone in ROLE_SPECS:
            mb = builder(ri)
            mn, mx = mb.bounds()
            role_tris[role_name] = len(mb.tris)
            wall_inset = round(mx[1], 4) if mount_zone.startswith("wall") else round(max(abs(mn[0]), abs(mx[0]), abs(mn[1]), abs(mx[1])), 4)
            assets.append({
                "assetId": f"high_{realm.realm_id}_{role_name}",
                "realmId": realm.realm_id,
                "role": role_name,
                "mountZone": mount_zone,
                "presetTier": "HighOnly",
                "builtTriangles": len(mb.tris),
                "triCap": tri_cap,
                "wallInsetOrRadius": wall_inset,
                "hasCollision": False,
                "changesCollisionGeometry": False,
                "isFloorOverlay": False,
                "castShadow": False,
                "containsFalseSummitReveal": False,
                "bboxMinBlender": mn,
                "bboxMaxBlender": mx,
                "colors": [realm.stone_hex, realm.trim_hex, realm.accent_hex],
                "trimMetallic": 0.82,
            })
        realm_tri_totals[realm.realm_id] = role_tris

    per_floor: list[dict[str, Any]] = []
    for f in range(1, 101):
        realm = _realm_for_floor(f)
        rc = _floor_room_class(f, realm)
        rt = realm_tri_totals[realm.realm_id]
        # Instance counts keep High preset cleanly bounded on every room class
        if rc == "boss":
            counts = {"wall_relief_panel": 4, "cornice_crown_trim": 4, "sconce_bracket_accent": 4, "pillar_filigree_collar": 4}
            lights = realm.max_lights_per_room
        elif rc == "special":
            counts = {"wall_relief_panel": 3, "cornice_crown_trim": 4, "sconce_bracket_accent": 3, "pillar_filigree_collar": 2}
            lights = min(3, realm.max_lights_per_room)
        elif rc == "entry":
            counts = {"wall_relief_panel": 2, "cornice_crown_trim": 2, "sconce_bracket_accent": 2, "pillar_filigree_collar": 2}
            lights = min(3, realm.max_lights_per_room)
        else:
            counts = {"wall_relief_panel": 2, "cornice_crown_trim": 2, "sconce_bracket_accent": 2, "pillar_filigree_collar": 2}
            lights = 2
        high_delta_tris = sum(rt[k] * v for k, v in counts.items())
        per_floor.append({
            "floor": f,
            "realmId": realm.realm_id,
            "roomClass": rc,
            "baselinePreserved": True,
            "highAdditiveInstances": sum(counts.values()),
            "highDeltaTris": high_delta_tris,
            "highAccentLights": lights,
            "pbrSetId": f"art10_{realm.realm_id}_512",
        })

    return {
        "batch": "ART-10",
        "ownerRequest": "#8240086787",
        "status": "OFFLINE_PASS_UNTESTED_IN_BLENDER",
        "campaignFloorCap": 100,
        "presetModel": {
            "Low": "Existing baseline only; 0 ART-10 additive meshes/lights; warnings unchanged",
            "Standard": "Existing baseline only; 0 ART-10 additive meshes/lights; warnings unchanged",
            "High": "Opt-in additive HighOnly meshes + 512x512 PBR maps + <=4 unshadowed accent lights/room; warnings unchanged",
        },
        "realmCount": len(REALMS),
        "assetCount": len(assets),
        "textureCount": len(REALMS) * 3,
        "realms": [
            {
                "realmId": r.realm_id,
                "displayName": r.display_name,
                "floors": [r.floor_start, r.floor_end],
                "textureMotif": r.texture_motif,
                "palette": {"stone": r.stone_hex, "stoneAlt": r.stone_alt_hex, "trim": r.trim_hex, "accent": r.accent_hex, "vein": r.vein_hex},
                "lightingAccent": {
                    "colorHex": r.light_color_hex,
                    "rangeStuds": r.light_range,
                    "brightness": r.light_brightness,
                    "maxPerRoom": r.max_lights_per_room,
                    "shadows": False,
                },
                "pbrMaps": [
                    f"art10_{r.realm_id}_albedo.png",
                    f"art10_{r.realm_id}_roughness.png",
                    f"art10_{r.realm_id}_normal.png",
                ],
                "atmosphereDensityDelta": r.atmosphere_density_delta,
                "specularBias": r.specular_bias,
            }
            for r in REALMS
        ],
        "assets": assets,
        "perFloorCoverage": per_floor,
    }


def _hex_rgba(h: str) -> tuple[float, float, float, float]:
    h = h.lstrip("#")
    s = [int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]
    lin = lambda c: c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (lin(s[0]), lin(s[1]), lin(s[2]), 1.0)


def _generate_brushed_trim_roughness(size: int = 256, seed: int = 2026) -> bytes:
    """Seamless brushed-metal trim roughness PNG (directional grain + bevel edge highlight)."""
    rows: list[bytes] = []
    for y in range(size):
        v = y / float(size)
        row = bytearray(size)
        ed_v = min(v, 1.0 - v)
        for x in range(size):
            u = x / float(size)
            ed_u = min(u, 1.0 - u)
            ed_d = min(ed_u, ed_v)
            edge_hl = max(0.0, 1.0 - ed_d / 0.16) ** 2
            streak = (_tile_noise(u, v, 4, seed + 5) * 0.35 + _tile_noise(u, v * 8.0, 8, seed + 31) * 0.65) - 0.5
            rough = 0.30 + streak * 0.14 - edge_hl * 0.11
            row[x] = _clamp_u8(max(0.08, min(0.85, rough)) * 255.0)
        rows.append(bytes(row))
    return _encode_png(size, size, 0, rows)


def _assign_box_uvs(bm: Any, scale: float = 0.25) -> None:
    """Deterministic tri-planar box-projected UVs based on dominant face normal axis."""
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        nx, ny, nz = abs(face.normal.x), abs(face.normal.y), abs(face.normal.z)
        for loop in face.loops:
            co = loop.vert.co
            if nx >= ny and nx >= nz:
                u, v = co.y * scale, co.z * scale
            elif ny >= nx and ny >= nz:
                u, v = co.x * scale, co.z * scale
            else:
                u, v = co.x * scale, co.y * scale
            loop[uv_layer].uv = (u, v)


def _wire_image_node(nt: Any, img_path: Path, colorspace: str) -> Any:
    img = bpy.data.images.load(str(img_path), check_existing=True)
    img.colorspace_settings.name = colorspace
    node = nt.nodes.new("ShaderNodeTexImage")
    node.image = img
    return node


def _generate_blender(out_dir: Path, seed: int) -> None:
    if not IN_BLENDER:
        raise RuntimeError("Blender required for .blend/.glb export")
    tex_dir, exp_dir = out_dir / "textures", out_dir / "exports"
    tex_dir.mkdir(parents=True, exist_ok=True)
    exp_dir.mkdir(parents=True, exist_ok=True)

    trim_rgh_path = tex_dir / "art10_brushed_trim_roughness.png"
    trim_rgh_path.write_bytes(_generate_brushed_trim_roughness(256, seed=seed))

    for ri, realm in enumerate(REALMS):
        maps = generate_realm_pbr_maps(realm, size=TEX_SIZE, seed=seed)
        for fn, data in maps.items():
            (tex_dir / fn).write_bytes(data)

        alb_path = tex_dir / f"art10_{realm.realm_id}_albedo.png"
        rgh_path = tex_dir / f"art10_{realm.realm_id}_roughness.png"
        nrm_path = tex_dir / f"art10_{realm.realm_id}_normal.png"

        for role_name, _cap, builder, _zone in ROLE_SPECS:
            asset_id = f"high_{realm.realm_id}_{role_name}"
            bpy.ops.wm.read_factory_settings(use_empty=True)
            mats = []
            for idx, (lbl, met, emit, rough) in enumerate((
                ("stone", 0.08, 0.0, realm.roughness_base),
                ("trim", 0.82, 0.0, 0.30),
                ("accent", 0.0, 1.85, 0.25),
            )):
                m = bpy.data.materials.new(f"{asset_id}_{lbl}")
                m.use_nodes = True
                nt = m.node_tree
                bs = nt.nodes.get("Principled BSDF")
                col_hex = (realm.stone_hex, realm.trim_hex, realm.accent_hex)[idx]
                bs.inputs["Base Color"].default_value = _hex_rgba(col_hex)
                bs.inputs["Metallic"].default_value = met
                bs.inputs["Roughness"].default_value = rough
                if idx == 0:
                    n_alb = _wire_image_node(nt, alb_path, "sRGB")
                    nt.links.new(n_alb.outputs["Color"], bs.inputs["Base Color"])
                    n_rgh = _wire_image_node(nt, rgh_path, "Non-Color")
                    nt.links.new(n_rgh.outputs["Color"], bs.inputs["Roughness"])
                    n_nrm = _wire_image_node(nt, nrm_path, "Non-Color")
                    nmap = nt.nodes.new("ShaderNodeNormalMap")
                    nmap.inputs["Strength"].default_value = 0.85
                    nt.links.new(n_nrm.outputs["Color"], nmap.inputs["Color"])
                    nt.links.new(nmap.outputs["Normal"], bs.inputs["Normal"])
                elif idx == 1:
                    n_tr = _wire_image_node(nt, trim_rgh_path, "Non-Color")
                    nt.links.new(n_tr.outputs["Color"], bs.inputs["Roughness"])
                if emit > 0.0:
                    bs.inputs["Emission Color"].default_value = _hex_rgba(col_hex)
                    bs.inputs["Emission Strength"].default_value = emit
                mats.append(m)

            mb = builder(ri)
            bm = bmesh.new()
            bv = [bm.verts.new(v) for v in mb.verts]
            for (a, b, c), mi in zip(mb.tris, mb.mat_ids):
                try:
                    f = bm.faces.new((bv[a], bv[b], bv[c]))
                    f.material_index = mi
                except ValueError:
                    pass
            bm.normal_update()
            _assign_box_uvs(bm, scale=0.25)
            mesh = bpy.data.meshes.new(asset_id)
            bm.to_mesh(mesh)
            bm.free()
            for m in mats:
                mesh.materials.append(m)
            obj = bpy.data.objects.new(asset_id, mesh)
            bpy.context.scene.collection.objects.link(obj)
            bpy.ops.file.pack_all()
            bpy.ops.wm.save_as_mainfile(filepath=str(exp_dir / f"{asset_id}.blend"))
            bpy.ops.object.select_all(action="DESELECT")
            obj.select_set(True)
            bpy.context.view_layer.objects.active = obj
            bpy.ops.export_scene.gltf(
                filepath=str(exp_dir / f"{asset_id}.glb"),
                export_format="GLB",
                use_selection=True,
                export_yup=True,
                export_apply=True,
            )

    (out_dir / "HIGH_GRAPHICS_MANIFEST.json").write_text(json.dumps(high_graphics_manifest(), indent=2) + "\n", encoding="utf-8")


def main() -> None:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:]
    p = argparse.ArgumentParser()
    p.add_argument("--out-dir", default="/tmp/ascend-test/art10_high_graphics")
    p.add_argument("--seed", type=int, default=2026)
    p.add_argument("--print-manifest-json", action="store_true")
    a = p.parse_args(argv)
    if a.print_manifest_json:
        print(json.dumps(high_graphics_manifest(), indent=2))
        return
    _generate_blender(Path(a.out_dir), seed=a.seed)


if __name__ == "__main__":
    main()
