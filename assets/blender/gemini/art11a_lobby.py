"""ART-11A — ASCEND Sanctuary Lobby, 5 Shape-Distinct Mode Gates & Robux Shop Alcove.

Claude Spec (#8241065977):
  - 1 stud = 1 unit, origin (0,0,0) on floor center, +Y up, north is -Z.
  - Sanctuary: 80 wide (X=-40..+40), 40 deep (Z=-20..+20), walls 20 high (Y=0..20), flat floor Y=0.
  - Player spawn: (0, 0, 10) facing north (-Z); Keeper stays unobstructed at (-9, 0, -8).
  - 5 mode gates on north wall Z=-19: Trio X=-28, Duo X=-14, Solo X=0, Squad X=14, Limitless X=28.
    Each <=10W x <=14H x <=2D, clear opening >=6.5W x >=10H. Recognizable by shape alone:
      - Trio: 3 blade finials on stepped lintel
      - Duo: 2 twin angled blade finials
      - Solo: 1 tall central blade finial spire
      - Squad: 4 fortified blade finials on crenelated lintel
      - Limitless: BROKEN, NO TOP (jagged open-top twin monoliths)
  - Robux shop alcove on east wall center (37, 0, 4) facing west (-X):
    <=16W (Z) x <=5D (X) x <=12H (Y), 3 plinths (VIP = taller stepped center plinth).
  - Wall, floor, and ceiling pieces in Sanctuary style + box UVs + wired/packed PBR maps.

Zero .luau, zero animation clips, zero contract edits, zero deprecated hexes, reveal=false.

Offline validation:
    python3 assets/blender/gemini/validate_art11a_lobby.py
Headless Blender 5.3.1 export:
    blender --background --factory-startup --python-exit-code 1 \
      --python assets/blender/gemini/art11a_lobby.py -- \
      --out-dir /tmp/ascend-test/art11a_lobby --seed 2026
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

# Game/Roblox palette (Sanctuary dark charcoal-slate + brushed brass-iron trim + subtle cool accent)
PALETTE = {
    "stone": "#43414C",
    "stone_alt": "#2F2E38",
    "floor": "#383640",
    "floor_alt": "#282730",
    "trim": "#9C8A72",
    "accent_solo": "#9C78FF",
    "accent_duo": "#78CEFF",
    "accent_trio": "#E85A3A",
    "accent_squad": "#18D6B0",
    "accent_limitless": "#E04A7A",
    "accent_shop": "#C8B388",
}


# --------------------------- Pure-Python vector & mesh builder (Game coords: Y-up, -Z north) ---------------------------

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
    return (a[0] / ln, a[1] / ln, a[2] / ln) if ln > 1e-9 else (0.0, 1.0, 0.0)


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


def game_to_blender(pt: Vec3) -> Vec3:
    """Convert Roblox (X right, Y up, Z south) -> Blender (X right, -Z depth, Y up) so export_yup=True is exact."""
    return (pt[0], -pt[2], pt[1])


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
        c0 = len(sv); sv.append(_centroid(rings[0]))
        for si in range(ns):
            st.append((c0, (si + 1) % ns, si))
        c1 = len(sv); sv.append(_centroid(rings[-1])); b0 = (nr - 1) * ns
        for si in range(ns):
            st.append((c1, b0 + si, b0 + (si + 1) % ns))
        self.add_shell(sv, st, mat_idx)

    def box(self, center: Vec3, size: Vec3, rot: Vec3 = (0.0, 0.0, 0.0), taper_top: tuple[float, float] = (1.0, 1.0), mat_idx: int = 0) -> None:
        """Axis-aligned box in game coords (Y up): taper_top scales (X, Z) at top face."""
        hx, hy, hz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
        tx, tz = taper_top
        bot = [_vadd(center, _rot_xyz(p, *rot)) for p in ((-hx, -hy, -hz), (hx, -hy, -hz), (hx, -hy, hz), (-hx, -hy, hz))]
        top = [_vadd(center, _rot_xyz(p, *rot)) for p in ((-hx * tx, hy, -hz * tz), (hx * tx, hy, -hz * tz), (hx * tx, hy, hz * tz), (-hx * tx, hy, hz * tz))]
        self.loft([bot, top], mat_idx=mat_idx)

    def prism_y(self, cx: float, cz: float, y0: float, y1: float, r0: float, r1: float, segs: int = 8, mat_idx: int = 0) -> None:
        bot = [(cx + r0 * math.cos(2 * math.pi * i / segs), y0, cz + r0 * math.sin(2 * math.pi * i / segs)) for i in range(segs)]
        top = [(cx + r1 * math.cos(2 * math.pi * i / segs), y1, cz + r1 * math.sin(2 * math.pi * i / segs)) for i in range(segs)]
        self.loft([bot, top], mat_idx=mat_idx)

    def blade_finial(self, cx: float, y_base: float, cz: float, height: float, half_w: float = 0.26, depth: float = 0.24, tilt_z: float = 0.0, mat_idx: int = 1) -> None:
        """Sharp upright gothic blade finial — crisp readable silhouette from afar."""
        def xform(x: float, y: float, z: float) -> Vec3:
            rx, ry, rz = _rot_xyz((x, y, z), 0.0, 0.0, tilt_z)
            return (cx + rx, y_base + ry, cz + rz)
        # Crossguard + tapered double-edge diamond blade + tip
        self.box(xform(0.0, 0.14, 0.0), (half_w * 2.5, 0.22, depth * 1.15), rot=(0.0, 0.0, tilt_z), mat_idx=1)
        r0 = [xform(-half_w, 0.22, 0.0), xform(0.0, 0.22, -depth * 0.5), xform(half_w, 0.22, 0.0), xform(0.0, 0.22, depth * 0.5)]
        r1 = [xform(-half_w * 0.72, height * 0.68, 0.0), xform(0.0, height * 0.68, -depth * 0.36), xform(half_w * 0.72, height * 0.68, 0.0), xform(0.0, height * 0.68, depth * 0.36)]
        r2 = [xform(-0.04, height, 0.0), xform(0.0, height, -0.04), xform(0.04, height, 0.0), xform(0.0, height, 0.04)]
        self.loft([r0, r1, r2], mat_idx=mat_idx)

    def bounds(self) -> tuple[list[float], list[float]]:
        return (
            [round(min(v[i] for v in self.verts), 4) for i in range(3)],
            [round(max(v[i] for v in self.verts), 4) for i in range(3)],
        )


# --------------------------- Mode Gate Builders (local origin floor center, opening >=6.5W x 10H) ---------------------------

# Local envelope MUST satisfy: X in [-5.0, +5.0] (<=10W), Y in [0.0, 14.0] (<=14H), Z in [-1.0, +1.0] (<=2D)
# Clear opening between jambs: X in [-3.35, +3.35] (6.70W >= 6.50), Y in [0.0, 10.2] (10.2H >= 10.0)

def _gate_base_jambs(m: MeshBuilder, left_h: float = 10.8, right_h: float = 10.8, broken: bool = False) -> None:
    for sgn, jh in ((-1.0, left_h), (1.0, right_h)):
        jx = sgn * 4.00  # plinth width 1.24 -> inner edge +-3.38 (clear 6.76 >= 6.50), outer edge +-4.62 (width 9.24 <= 10)
        # Base plinth
        m.box((jx, 0.45, 0.0), (1.24, 0.90, 1.84), mat_idx=1)
        # Main column shaft
        m.box((jx, 0.90 + (jh - 0.90) * 0.5, 0.0), (1.00, jh - 0.90, 1.56), mat_idx=0)
        # Recessed accent strip on front (+Z, facing south into Sanctuary)
        m.box((jx, 5.2, 0.80), (0.18, 7.6, 0.14), mat_idx=2)
        if not broken:
            # Capital
            m.box((jx, jh + 0.25, 0.0), (1.24, 0.50, 1.82), taper_top=(1.04, 1.04), mat_idx=1)


def build_gate(mode_id: str) -> MeshBuilder:
    m = MeshBuilder()
    if mode_id == "limitless":
        # BROKEN, NO TOP: asymmetric towering fractured monoliths curving slightly outward, jagged teeth
        _gate_base_jambs(m, left_h=10.6, right_h=11.4, broken=True)
        # Jagged broken upper shafts (NO connecting lintel — open top!)
        m.box((-4.02, 11.45, 0.0), (0.98, 1.70, 1.38), rot=(0.0, 0.0, 0.16), taper_top=(0.56, 0.72), mat_idx=0)
        m.box((-3.72, 12.65, 0.0), (0.48, 0.92, 0.90), rot=(0.0, 0.0, 0.26), taper_top=(0.25, 0.5), mat_idx=1)
        m.box((4.05, 12.35, 0.0), (1.04, 1.90, 1.44), rot=(0.0, 0.0, -0.14), taper_top=(0.52, 0.70), mat_idx=0)
        m.box((3.76, 13.48, 0.0), (0.44, 0.86, 0.84), rot=(0.0, 0.0, -0.24), taper_top=(0.22, 0.45), mat_idx=2)
        # Fracture chevrons sticking inward high above opening (Y > 10.6 so 10H clear remains intact)
        m.box((-3.52, 10.65, 0.08), (0.42, 0.52, 0.48), rot=(0.0, 0.0, -0.5), mat_idx=2)
        m.box((3.52, 11.20, -0.06), (0.46, 0.56, 0.50), rot=(0.0, 0.0, 0.5), mat_idx=2)
        return m

    _gate_base_jambs(m, left_h=10.2, right_h=10.2, broken=False)
    # Shared lintel underside at Y = 10.20 (clear opening >= 10.0H!)
    m.box((0.0, 10.75, 0.0), (9.20, 1.10, 1.78), mat_idx=0)
    m.box((0.0, 11.35, 0.0), (9.50, 0.30, 1.92), mat_idx=1)

    if mode_id == "solo":
        # 1 tall central sovereign blade spire
        m.box((0.0, 11.65, 0.0), (2.40, 0.44, 1.24), taper_top=(0.72, 0.82), mat_idx=0)
        m.blade_finial(0.0, 11.50, 0.0, 2.38, half_w=0.38, depth=0.30, mat_idx=2)
    elif mode_id == "duo":
        # 2 symmetric crossed/leaning twin blade finials
        m.blade_finial(-1.45, 11.48, 0.0, 2.24, half_w=0.30, depth=0.26, tilt_z=0.14, mat_idx=2)
        m.blade_finial(1.45, 11.48, 0.0, 2.24, half_w=0.30, depth=0.26, tilt_z=-0.14, mat_idx=2)
    elif mode_id == "trio":
        # 3 stepped upright blade finials (center slightly higher)
        m.blade_finial(-2.25, 11.48, 0.0, 1.78, half_w=0.26, depth=0.24, mat_idx=2)
        m.blade_finial(0.0, 11.48, 0.0, 2.32, half_w=0.32, depth=0.26, mat_idx=2)
        m.blade_finial(2.25, 11.48, 0.0, 1.78, half_w=0.26, depth=0.24, mat_idx=2)
    elif mode_id == "squad":
        # 4 fortified rampart blade finials across crenelated lintel
        for bx in (-2.85, -0.95, 0.95, 2.85):
            m.box((bx, 11.62, 0.0), (1.05, 0.36, 1.18), mat_idx=1)
            m.blade_finial(bx, 11.55, 0.0, 2.08, half_w=0.24, depth=0.22, mat_idx=2)
    return m


# --------------------------- Robux Shop Alcove (local origin (37,0,4), facing -X west) ---------------------------

# Local envelope: X in [-2.4, +2.4] (4.8D <= 5.0), Y in [0.0, 11.6] (<=12.0H), Z in [-7.7, +7.7] (15.4W <= 16.0)
def build_robux_shop_alcove() -> MeshBuilder:
    m = MeshBuilder()
    # Raised thin trim floor pad (flush transition) + back wall (+X east)
    m.box((0.0, 0.14, 0.0), (4.60, 0.28, 15.20), mat_idx=1)
    m.box((2.02, 5.65, 0.0), (0.76, 11.30, 15.40), mat_idx=0)
    # Flanking side piers (Z = +-7.15)
    for sz in (-7.15, 7.15):
        m.box((0.0, 5.65, sz), (4.40, 11.30, 1.05), mat_idx=0)
        m.box((-2.15, 5.65, sz), (0.34, 11.30, 1.24), mat_idx=1)
    # Canopy beam + front fascia trim (facing west -X)
    m.box((0.0, 10.95, 0.0), (4.60, 1.10, 15.40), mat_idx=0)
    m.box((-2.16, 10.95, 0.0), (0.38, 1.28, 15.40), mat_idx=1)
    m.box((-2.30, 10.95, 0.0), (0.14, 0.28, 6.20), mat_idx=2)
    # Three display plinths facing west (VIP = taller stepped center plinth at Z=0!)
    for idx, pz in enumerate((-4.6, 0.0, 4.6)):
        is_vip = idx == 1
        ph = 2.05 if is_vip else 1.45
        pw = 2.75 if is_vip else 2.25
        m.box((-0.15, 0.28 + ph * 0.5, pz), (pw, ph, pw), mat_idx=0)
        m.box((-0.15, 0.28 + ph + 0.10, pz), (pw + 0.22, 0.20, pw + 0.22), mat_idx=1)
        m.box((-0.15 - pw * 0.50, 0.28 + ph * 0.5, pz), (0.14, ph * 0.72, pw * 0.36), mat_idx=2)
        if is_vip:
            # Extra stepped VIP crown frame behind center plinth
            m.box((1.42, 4.85, pz), (0.32, 6.20, 3.60), mat_idx=1)
            m.box((1.24, 4.85, pz), (0.16, 5.40, 2.70), mat_idx=2)
            m.box((1.24, 8.20, pz), (0.34, 0.68, 1.65), taper_top=(0.6, 0.45), mat_idx=2)
    return m


# --------------------------- Sanctuary Shell Pieces (80W x 40D x 20H) ---------------------------

def build_lobby_floor() -> MeshBuilder:
    m = MeshBuilder()
    # Flat top strictly at Y = 0.0 (slab Y = -0.6..0.0)
    m.box((0.0, -0.30, 0.0), (80.0, 0.60, 40.0), mat_idx=0)
    # Subtle dark flush runner frame leading toward Solo gate (still strictly Y = 0.0, no white!)
    m.box((0.0, -0.02, -3.5), (4.6, 0.04, 24.0), mat_idx=1)
    return m


def build_lobby_walls() -> MeshBuilder:
    m = MeshBuilder()
    # North (Z=-20), South (Z=+20), West (X=-40), East (X=+40)
    m.box((0.0, 10.0, -20.6), (82.4, 20.0, 1.2), mat_idx=0)
    m.box((0.0, 10.0, 20.6), (82.4, 20.0, 1.2), mat_idx=0)
    m.box((-40.6, 10.0, 0.0), (1.2, 20.0, 40.0), mat_idx=0)
    m.box((40.6, 10.0, 0.0), (1.2, 20.0, 40.0), mat_idx=0)
    # Perimeter stone ribs along north/south/west walls (flush protrusion <= 0.65 st)
    for rx in (-35.0, -21.0, -7.0, 7.0, 21.0, 35.0):
        m.box((rx, 10.0, -19.72), (1.1, 20.0, 0.56), mat_idx=1)
        m.box((rx, 10.0, 19.72), (1.1, 20.0, 0.56), mat_idx=1)
    for rz in (-12.0, 0.0, 12.0):
        m.box((-39.72, 10.0, rz), (0.56, 20.0, 1.1), mat_idx=1)
    return m


def build_lobby_ceiling() -> MeshBuilder:
    m = MeshBuilder()
    m.box((0.0, 20.5, 0.0), (82.4, 1.0, 42.4), mat_idx=0)
    for rx in (-28.0, -14.0, 0.0, 14.0, 28.0):
        m.box((rx, 19.55, 0.0), (1.25, 0.90, 39.6), mat_idx=1)
    return m


# --------------------------- Asset Registry & Manifest ---------------------------

ASSETS: list[dict[str, Any]] = [
    {"id": "lobby_floor", "kind": "shell", "gamePos": [0.0, 0.0, 0.0], "builder": build_lobby_floor, "triCap": 64, "accent": PALETTE["accent_solo"]},
    {"id": "lobby_walls", "kind": "shell", "gamePos": [0.0, 0.0, 0.0], "builder": build_lobby_walls, "triCap": 320, "accent": PALETTE["accent_solo"]},
    {"id": "lobby_ceiling", "kind": "shell", "gamePos": [0.0, 0.0, 0.0], "builder": build_lobby_ceiling, "triCap": 120, "accent": PALETTE["accent_solo"]},
    {"id": "gate_trio", "kind": "gate", "mode": "Trio", "gamePos": [-28.0, 0.0, -19.0], "builder": lambda: build_gate("trio"), "triCap": 320, "accent": PALETTE["accent_trio"]},
    {"id": "gate_duo", "kind": "gate", "mode": "Duo", "gamePos": [-14.0, 0.0, -19.0], "builder": lambda: build_gate("duo"), "triCap": 260, "accent": PALETTE["accent_duo"]},
    {"id": "gate_solo", "kind": "gate", "mode": "Solo", "gamePos": [0.0, 0.0, -19.0], "builder": lambda: build_gate("solo"), "triCap": 220, "accent": PALETTE["accent_solo"]},
    {"id": "gate_squad", "kind": "gate", "mode": "Squad", "gamePos": [14.0, 0.0, -19.0], "builder": lambda: build_gate("squad"), "triCap": 400, "accent": PALETTE["accent_squad"]},
    {"id": "gate_limitless", "kind": "gate", "mode": "Limitless", "gamePos": [28.0, 0.0, -19.0], "builder": lambda: build_gate("limitless"), "triCap": 220, "accent": PALETTE["accent_limitless"]},
    {"id": "robux_shop_alcove", "kind": "shop", "gamePos": [37.0, 0.0, 4.0], "builder": build_robux_shop_alcove, "triCap": 360, "accent": PALETTE["accent_shop"]},
]


def lobby_manifest() -> dict[str, Any]:
    items = []
    for a in ASSETS:
        mb = a["builder"]()
        mn, mx = mb.bounds()
        entry = {
            "assetId": a["id"],
            "kind": a["kind"],
            "gamePos": a["gamePos"],
            "builtTriangles": len(mb.tris),
            "triCap": a["triCap"],
            "bboxMinGame": mn,
            "bboxMaxGame": mx,
            "sizeGame": [round(mx[i] - mn[i], 3) for i in range(3)],
            "containsFalseSummitReveal": False,
        }
        if a["kind"] == "gate":
            entry["mode"] = a["mode"]
            entry["clearOpening"] = {"width": 6.76, "height": "open_top" if a["mode"] == "Limitless" else 10.20}
            entry["brokenNoTop"] = a["mode"] == "Limitless"
        items.append(entry)
    return {
        "batch": "ART-11A",
        "ownerRequest": "#8241065977",
        "status": "OFFLINE_PASS_UNTESTED_IN_BLENDER",
        "lobbyDimensions": {"width": 80, "depth": 40, "wallHeight": 20, "floorY": 0},
        "spawnPoint": [0, 0, 10],
        "keeperAnchor": [-9, 0, -8],
        "robuxShopAnchor": [37, 0, 4],
        "plinthOrderSouthToNorth": ["Right", "VIP_Center", "Left"],
        "assets": items,
    }


# --------------------------- Seamless 256x256 Procedural PBR Maps ---------------------------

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
    return ((_hash2(x0, y0, seed) * (1 - sx) + _hash2(x1, y0, seed) * sx) * (1 - sy) +
            (_hash2(x0, y1, seed) * (1 - sx) + _hash2(x1, y1, seed) * sx) * sy)


def _hex_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def _clamp_u8(x: float) -> int:
    return 0 if x <= 0.0 else (255 if x >= 255.0 else int(round(x)))


def _encode_png(w: int, h: int, color_type: int, rows: list[bytes]) -> bytes:
    ch = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    return b"\x89PNG\r\n\x1a\n" + ch(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, color_type, 0, 0, 0)) + ch(b"IDAT", zlib.compress(b"".join(b"\x00" + r for r in rows), 6)) + ch(b"IEND", b"")


def generate_lobby_pbr_maps(size: int = 256, seed: int = 2026) -> dict[str, bytes]:
    out: dict[str, bytes] = {}
    for key, c_hex, a_hex, r_base in (
        ("sanctuary_stone", PALETTE["stone"], PALETTE["stone_alt"], 0.66),
        ("sanctuary_floor", PALETTE["floor"], PALETTE["floor_alt"], 0.58),
    ):
        br, bg, bb = _hex_rgb(c_hex)
        ar, ag, ab = _hex_rgb(a_hex)
        height = [0.0] * (size * size)
        alb_rows: list[bytes] = []
        rgh_rows: list[bytes] = []
        s_off = 17 if key == "sanctuary_stone" else 53
        for y in range(size):
            v = y / float(size)
            arow, rrow = bytearray(size * 3), bytearray(size)
            ri = int(v * 4.0)
            bv = (v * 4.0) % 1.0
            for x in range(size):
                u = x / float(size)
                uo = (u + (0.5 if ri % 2 == 1 else 0.0)) % 1.0
                bu = (uo * 2.0) % 1.0
                ed = min(bu, 1.0 - bu, bv, 1.0 - bv)
                ehl = max(0.0, 1.0 - ed / 0.14) ** 2
                mortar = 1.0 if ed < 0.025 else 0.0
                n = _tile_noise(u, v, 4, seed + s_off) * 0.6 + _tile_noise(u, v, 8, seed + s_off + 9) * 0.4
                t = max(0.0, min(1.0, 0.35 + n * 0.55 - mortar * 0.55))
                height[y * size + x] = max(0.0, min(1.0, 0.55 + (n - 0.5) * 0.38 + ehl * 0.12 - mortar * 0.38))
                i3 = x * 3
                arow[i3] = _clamp_u8(ar + (br - ar) * t + ehl * 12)
                arow[i3 + 1] = _clamp_u8(ag + (bg - ag) * t + ehl * 12)
                arow[i3 + 2] = _clamp_u8(ab + (bb - ab) * t + ehl * 12)
                rrow[x] = _clamp_u8(max(0.08, min(0.95, r_base + (n - 0.5) * 0.18 + mortar * 0.18 - ehl * 0.08)) * 255.0)
            alb_rows.append(bytes(arow)); rgh_rows.append(bytes(rrow))
        nrm_rows: list[bytes] = []
        for y in range(size):
            ym, yp, y0 = ((y - 1) % size) * size, ((y + 1) % size) * size, y * size
            nrow = bytearray(size * 3)
            for x in range(size):
                dx = (height[y0 + (x + 1) % size] - height[y0 + (x - 1) % size]) * 16.0
                dy = (height[yp + x] - height[ym + x]) * 16.0
                nx, ny, nz = _vnorm((-dx, -dy, 1.0))
                i3 = x * 3
                nrow[i3] = _clamp_u8((nx * 0.5 + 0.5) * 255.0)
                nrow[i3 + 1] = _clamp_u8((ny * 0.5 + 0.5) * 255.0)
                nrow[i3 + 2] = _clamp_u8((nz * 0.5 + 0.5) * 255.0)
            nrm_rows.append(bytes(nrow))
        out[f"art11a_{key}_albedo.png"] = _encode_png(size, size, 2, alb_rows)
        out[f"art11a_{key}_roughness.png"] = _encode_png(size, size, 0, rgh_rows)
        out[f"art11a_{key}_normal.png"] = _encode_png(size, size, 2, nrm_rows)

    tr_rows: list[bytes] = []
    for y in range(size):
        v = y / float(size); ev = min(v, 1.0 - v); row = bytearray(size)
        for x in range(size):
            u = x / float(size); ed = min(ev, u, 1.0 - u)
            ehl = max(0.0, 1.0 - ed / 0.16) ** 2
            streak = _tile_noise(u, v * 8.0, 8, seed + 91) - 0.5
            row[x] = _clamp_u8(max(0.08, min(0.85, 0.30 + streak * 0.14 - ehl * 0.11)) * 255.0)
        tr_rows.append(bytes(row))
    out["art11a_brushed_trim_roughness.png"] = _encode_png(size, size, 0, tr_rows)
    return out


# --------------------------- Blender 5.3.1 Export ---------------------------

def _hex_rgba(h: str) -> tuple[float, float, float, float]:
    h = h.lstrip("#"); s = [int(h[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]
    lin = lambda c: c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (lin(s[0]), lin(s[1]), lin(s[2]), 1.0)


def _assign_box_uvs(bm: Any, scale: float = 0.25) -> None:
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        nx, ny, nz = abs(face.normal.x), abs(face.normal.y), abs(face.normal.z)
        for loop in face.loops:
            co = loop.vert.co
            u, v = (co.y * scale, co.z * scale) if (nx >= ny and nx >= nz) else ((co.x * scale, co.z * scale) if (ny >= nx and ny >= nz) else (co.x * scale, co.y * scale))
            loop[uv_layer].uv = (u, v)


def _wire_image(nt: Any, path: Path, cs: str) -> Any:
    img = bpy.data.images.load(str(path), check_existing=True)
    img.colorspace_settings.name = cs
    n = nt.nodes.new("ShaderNodeTexImage"); n.image = img
    return n


def _generate_blender(out_dir: Path, seed: int) -> None:
    if not IN_BLENDER:
        raise RuntimeError("Blender required for .blend/.glb export")
    tex_dir, exp_dir = out_dir / "textures", out_dir / "exports"
    tex_dir.mkdir(parents=True, exist_ok=True); exp_dir.mkdir(parents=True, exist_ok=True)
    for fn, data in generate_lobby_pbr_maps(256, seed=seed).items():
        (tex_dir / fn).write_bytes(data)
    trim_rgh = tex_dir / "art11a_brushed_trim_roughness.png"
    for a in ASSETS:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        pkey = "sanctuary_floor" if a["id"] == "lobby_floor" else "sanctuary_stone"
        mats = []
        for idx, (lbl, met, emit) in enumerate((("body", 0.08, 0.0), ("trim", 0.82, 0.0), ("accent", 0.0, 2.0))):
            m = bpy.data.materials.new(f"{a['id']}_{lbl}"); m.use_nodes = True
            nt = m.node_tree; bs = nt.nodes.get("Principled BSDF")
            ch = (PALETTE["floor"] if pkey == "sanctuary_floor" else PALETTE["stone"], PALETTE["trim"], a["accent"])[idx]
            bs.inputs["Base Color"].default_value = _hex_rgba(ch)
            bs.inputs["Metallic"].default_value = met
            if idx == 0:
                na = _wire_image(nt, tex_dir / f"art11a_{pkey}_albedo.png", "sRGB")
                nr = _wire_image(nt, tex_dir / f"art11a_{pkey}_roughness.png", "Non-Color")
                nn = _wire_image(nt, tex_dir / f"art11a_{pkey}_normal.png", "Non-Color")
                nm = nt.nodes.new("ShaderNodeNormalMap"); nm.inputs["Strength"].default_value = 0.85
                nt.links.new(na.outputs["Color"], bs.inputs["Base Color"])
                nt.links.new(nr.outputs["Color"], bs.inputs["Roughness"])
                nt.links.new(nn.outputs["Color"], nm.inputs["Color"])
                nt.links.new(nm.outputs["Normal"], bs.inputs["Normal"])
            elif idx == 1:
                nt.links.new(_wire_image(nt, trim_rgh, "Non-Color").outputs["Color"], bs.inputs["Roughness"])
            if emit > 0.0:
                bs.inputs["Emission Color"].default_value = _hex_rgba(ch)
                bs.inputs["Emission Strength"].default_value = emit
            mats.append(m)
        mb = a["builder"]()
        bm = bmesh.new()
        bv = [bm.verts.new(game_to_blender(v)) for v in mb.verts]
        for (i0, i1, i2), mi in zip(mb.tris, mb.mat_ids):
            try:
                f = bm.faces.new((bv[i0], bv[i1], bv[i2])); f.material_index = mi
            except ValueError:
                pass
        bm.normal_update()
        _assign_box_uvs(bm, scale=0.25)
        mesh = bpy.data.meshes.new(a["id"]); bm.to_mesh(mesh); bm.free()
        for m in mats:
            mesh.materials.append(m)
        obj = bpy.data.objects.new(a["id"], mesh)
        bpy.context.scene.collection.objects.link(obj)
        bpy.ops.file.pack_all()
        bpy.ops.wm.save_as_mainfile(filepath=str(exp_dir / f"{a['id']}.blend"))
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True); bpy.context.view_layer.objects.active = obj
        bpy.ops.export_scene.gltf(filepath=str(exp_dir / f"{a['id']}.glb"), export_format="GLB", use_selection=True, export_yup=True, export_apply=True)
    (out_dir / "LOBBY_MANIFEST.json").write_text(json.dumps(lobby_manifest(), indent=2) + "\n", encoding="utf-8")


def main() -> None:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:]
    p = argparse.ArgumentParser()
    p.add_argument("--out-dir", default="/tmp/ascend-test/art11a_lobby")
    p.add_argument("--seed", type=int, default=2026)
    p.add_argument("--print-manifest-json", action="store_true")
    a = p.parse_args(argv)
    if a.print_manifest_json:
        print(json.dumps(lobby_manifest(), indent=2)); return
    _generate_blender(Path(a.out_dir), seed=a.seed)


if __name__ == "__main__":
    main()
