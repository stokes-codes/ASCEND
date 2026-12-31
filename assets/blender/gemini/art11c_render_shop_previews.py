"""ART-11C — Robux Shop Item Previews (COS-02 V4 @ 14d4a93) & Shop Graphics Renderer.

Order from Claude #8245407945 (requested by Joshua):
  A. 7 item previews (512x512 opaque RGB PNG, color type 2, NO transparency, NO text, NO frame,
     subject inside centered circle so Roblox pass-icon circle crop preserves everything):
       - shop_vip.png         (VIP Sovereign set worn together: cape, halo, aura, sword)
       - shop_frost_cape.png  (rbx_eclipse_seraph_cape, worn, seen from behind)
       - shop_frost_trail.png (Eclipse trail ribbon behind walking blocky figure)
       - shop_frost_sword.png (rbx_eclipse_seraph_sword hero render)
       - shop_rose_cape.png   (rbx_abyssal_pyre_cape V4, worn, seen from behind)
       - shop_rose_trail.png  (Pyre trail ribbon behind walking blocky figure)
       - shop_rose_sword.png  (rbx_abyssal_pyre_sword hero render)
  B. 3 shop UI graphics:
       - shop_header.png      (1024x256 opaque RGB PNG, left half calm & dark for title overlay)
       - shop_card_back.png   (512x512 opaque RGB PNG, quiet dark texture, white text readable)
       - shop_vip_ribbon.png  (256x256 transparent RGBA PNG, gold/brass corner mark for VIP card)
  C. contact_sheet.png combining all 10 final PNGs + dedicated 96px square & circle-crop strip.

Offline usage (renders exact COS-02 V4 base renders + shop_card_back + shop_vip_ribbon):
    python3 assets/blender/gemini/art11c_render_shop_previews.py --mode base --out-dir /tmp/ascend-test/art11c
Contact sheet (after painted finish pass populates final/):
    python3 assets/blender/gemini/art11c_render_shop_previews.py --mode sheet --final-dir ... --out ...
"""

from __future__ import annotations

import argparse
import math
from pathlib import Path
import struct
import sys
from typing import Sequence
import zlib

# Resolve COS-02 generator (prefer V5 Eclipse Seraph revision per Claude #8246084790)
HERE = Path(__file__).resolve().parent
for cand in (HERE, HERE.parent / "cos02_v5_eclipse_seraph", HERE.parent / "cos02_robux_cosmetics"):
    if (cand / "cos02_robux_cosmetics.py").exists():
        sys.path.insert(0, str(cand))
        break
import cos02_robux_cosmetics as c2  # noqa: E402

Vec3 = tuple[float, float, float]
RGB = tuple[float, float, float]


def _clamp01(x: float) -> float:
    return 0.0 if x <= 0.0 else (1.0 if x >= 1.0 else x)


def _u8(x: float) -> int:
    return max(0, min(255, int(round(x * 255.0))))


def _hex(h: str) -> RGB:
    h = h.lstrip("#")
    return (int(h[0:2], 16) / 255.0, int(h[2:4], 16) / 255.0, int(h[4:6], 16) / 255.0)


def _vadd(a: Vec3, b: Vec3) -> Vec3:
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def _vsub(a: Vec3, b: Vec3) -> Vec3:
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def _vdot(a: Vec3, b: Vec3) -> float:
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def _vcross(a: Vec3, b: Vec3) -> Vec3:
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def _vnorm(a: Vec3) -> Vec3:
    ln = math.sqrt(_vdot(a, a))
    return (a[0] / ln, a[1] / ln, a[2] / ln) if ln > 1e-9 else (0.0, 0.0, 1.0)


def _rot_xyz(pt: Vec3, rx: float, ry: float, rz: float) -> Vec3:
    x, y, z = pt
    cx, sx = math.cos(rx), math.sin(rx); y, z = y * cx - z * sx, y * sx + z * cx
    cy, sy = math.cos(ry), math.sin(ry); x, z = x * cy + z * sy, -x * sy + z * cy
    cz, sz = math.cos(rz), math.sin(rz); x, y = x * cz - y * sz, x * sz + y * cz
    return (x, y, z)


def _encode_png(w: int, h: int, ct: int, rows: Sequence[bytes]) -> bytes:
    ch = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    return (
        b"\x89PNG\r\n\x1a\n"
        + ch(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, ct, 0, 0, 0))
        + ch(b"IDAT", zlib.compress(b"".join(b"\x00" + r for r in rows), 6))
        + ch(b"IEND", b"")
    )


def _paeth(a: int, b: int, c: int) -> int:
    p = a + b - c
    pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
    return a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)


def _decode_png(path: Path) -> tuple[int, int, int, list[bytes]]:
    data = path.read_bytes()
    pos, w, h, bd, ct_col, idat = 8, 0, 0, 0, -1, bytearray()
    while pos < len(data):
        ln = struct.unpack_from(">I", data, pos)[0]
        ct, pl = data[pos + 4 : pos + 8], data[pos + 8 : pos + 8 + ln]
        pos += 12 + ln
        if ct == b"IHDR":
            w, h, bd, ct_col = struct.unpack_from(">IIBB", pl)
        elif ct == b"IDAT":
            idat.extend(pl)
        elif ct == b"IEND":
            break
    bpp = {0: 1, 2: 3, 6: 4}[ct_col]
    stride = w * bpp
    raw = zlib.decompress(bytes(idat))
    rows: list[bytes] = []
    prev = bytearray(stride)
    for y in range(h):
        ft = raw[y * (1 + stride)]
        src = raw[y * (1 + stride) + 1 : (y + 1) * (1 + stride)]
        cur = bytearray(stride)
        for i in range(stride):
            a = cur[i - bpp] if i >= bpp else 0
            b = prev[i]
            c = prev[i - bpp] if i >= bpp else 0
            v = src[i]
            if ft == 0: cur[i] = v
            elif ft == 1: cur[i] = (v + a) & 0xFF
            elif ft == 2: cur[i] = (v + b) & 0xFF
            elif ft == 3: cur[i] = (v + ((a + b) >> 1)) & 0xFF
            else: cur[i] = (v + _paeth(a, b, c)) & 0xFF
        rows.append(bytes(cur))
        prev = cur
    return w, h, bpp, rows


# --------------------------- Simple Software Z-Buffer Rasterizer ---------------------------

class Scene:
    def __init__(self) -> None:
        self.tris: list[tuple[Vec3, Vec3, Vec3, RGB, float, float]] = []  # p0,p1,p2,rgb,metal,emissive

    def add_mesh(
        self,
        mb: c2.MeshBuilder,
        mats: Sequence[tuple[RGB, float, float]],
        offset: Vec3 = (0.0, 0.0, 0.0),
        rot: Vec3 = (0.0, 0.0, 0.0),
        scale: float = 1.0,
    ) -> None:
        tverts = [_vadd(offset, _rot_xyz((v[0] * scale, v[1] * scale, v[2] * scale), *rot)) for v in mb.verts]
        for (a, b, c), mi in zip(mb.tris, mb.mat_ids):
            rgb, met, em = mats[mi]
            self.tris.append((tverts[a], tverts[b], tverts[c], rgb, met, em))

    def add_box(self, center: Vec3, size: Vec3, rgb: RGB, metal: float = 0.05, em: float = 0.0, rot: Vec3 = (0.0, 0.0, 0.0)) -> None:
        mb = c2.MeshBuilder()
        mb.box_z((0.0, 0.0, 0.0), size, rot=rot, mat_idx=0)
        self.add_mesh(mb, [(rgb, metal, em)], offset=center)

    def add_pivoted_box(self, pivot: Vec3, local_offset: Vec3, size: Vec3, rot: Vec3, rgb: RGB, metal: float = 0.05) -> None:
        mb = c2.MeshBuilder()
        mb.box_z(local_offset, size, mat_idx=0)
        self.add_mesh(mb, [(rgb, metal, 0.0)], offset=pivot, rot=rot)

    def add_blocky_mannequin(self, walking: bool = False) -> None:
        """Plain blocky faceless Roblox-style figure (Z up, front = -Y, back = +Y)."""
        body = _hex("#464B58")
        limb = _hex("#363B46")
        head = _hex("#5A6070")
        # Torso (2.0W x 1.0D x 2.0H centered at Z=-0.2, top=+0.8, bottom=-1.2)
        self.add_box((0.0, 0.0, -0.2), (2.0, 1.0, 2.0), body, metal=0.06)
        # Head (1.18 cube, NO face!)
        self.add_box((0.0, 0.0, 1.48), (1.18, 1.18, 1.18), head, metal=0.04)
        if walking:
            # Simple upright stride with proper hip/shoulder pivots (feet near ground, arms clear of torso)
            # _rot_xyz around +X: rx > 0 swings downward limb toward +Y (back); rx < 0 swings toward -Y (forward)
            self.add_pivoted_box((-1.50, 0.0, 0.72), (0.0, 0.0, -0.92), (0.92, 0.92, 1.92), (0.24, 0.0, 0.0), limb)
            self.add_pivoted_box((1.50, 0.0, 0.72), (0.0, 0.0, -0.92), (0.92, 0.92, 1.92), (-0.24, 0.0, 0.0), limb)
            self.add_pivoted_box((-0.52, 0.0, -1.20), (0.0, 0.0, -0.96), (0.94, 0.94, 1.96), (-0.28, 0.0, 0.0), limb)
            self.add_pivoted_box((0.52, 0.0, -1.20), (0.0, 0.0, -0.96), (0.94, 0.94, 1.96), (0.28, 0.0, 0.0), limb)
        else:
            self.add_box((-1.50, 0.0, -0.2), (0.95, 0.95, 1.95), limb)
            self.add_box((1.50, 0.0, -0.2), (0.95, 0.95, 1.95), limb)
            self.add_box((-0.52, 0.0, -2.18), (0.96, 0.96, 1.98), limb)
            self.add_box((0.52, 0.0, -2.18), (0.96, 0.96, 1.98), limb)


def _render_scene(
    scene: Scene,
    w: int,
    h: int,
    bg_center: RGB,
    bg_edge: RGB,
    yaw: float,
    pitch: float,
    target: Vec3,
    scale_px: float,
    rim_col: RGB,
    aura_glow: tuple[RGB, float, float, float] | None = None,
    trail_ribbon: tuple[RGB, list[tuple[float, float, float]], float] | None = None,
    motes: tuple[RGB, int, int] | None = None,
) -> list[list[RGB]]:
    """Fast pure-Python Z-buffered painterly rasterizer w/ rim lighting, micro-grain, ink outline & motes."""
    # Pre-build background gradient (darker outer, richer center inside inscribed circle)
    img = [[(0.0, 0.0, 0.0)] * w for _ in range(h)]
    zbuf = [[1e9] * w for _ in range(h)]
    em_mask = [[0.0] * w for _ in range(h)]
    em_col = [[(0.0, 0.0, 0.0)] * w for _ in range(h)]
    is_em = [[False] * w for _ in range(h)]
    cx_p, cy_p = w * 0.5, h * 0.5
    inv_r = 2.0 / min(w, h)
    for y in range(h):
        dy = (y - cy_p) * inv_r
        row = img[y]
        for x in range(w):
            dx = (x - cx_p) * inv_r
            d = min(1.3, math.hypot(dx, dy))
            t = _clamp01(d / 1.05) ** 1.32
            # Subtle atmospheric painterly swirl in background
            sw = (math.sin(dx * 5.2 + dy * 3.1) * math.cos(dx * 2.4 - dy * 4.8)) * 0.018
            r = bg_center[0] + (bg_edge[0] - bg_center[0]) * t + sw
            g = bg_center[1] + (bg_edge[1] - bg_center[1]) * t + sw
            b = bg_center[2] + (bg_edge[2] - bg_center[2]) * t + sw * 1.2
            if aura_glow is not None:
                ac, gx, gy, rad_g = aura_glow
                gd = math.hypot(dx - gx, dy - gy)
                ring = math.exp(-((gd - rad_g * 0.68) / 0.20) ** 2) * 0.24
                core = math.exp(-(gd * gd) / (rad_g * rad_g * 0.52)) * 0.58
                ga = ring + core
                r += ac[0] * ga; g += ac[1] * ga; b += ac[2] * ga
            row[x] = (_clamp01(r), _clamp01(g), _clamp01(b))

    cy, sy = math.cos(yaw), math.sin(yaw)
    cp, sp = math.cos(pitch), math.sin(pitch)
    cam_dist = 14.0

    def project(p: Vec3) -> tuple[float, float, float]:
        dx, dy, dz = p[0] - target[0], p[1] - target[1], p[2] - target[2]
        # World: X right, +Y back (behind wearer), Z up
        rx = dx * cy - dy * sy
        ry = dx * sy + dy * cy
        rz = dz * cp - ry * sp
        depth = dz * sp + ry * cp + cam_dist
        persp = cam_dist / max(1.5, depth)
        return (cx_p + rx * scale_px * persp, cy_p - rz * scale_px * persp, depth)

    key_dir = _vnorm((0.52, 0.58, 0.62))
    fill_dir = _vnorm((-0.60, 0.25, 0.45))

    for p0, p1, p2, rgb, met, em in scene.tris:
        # Compute world normal & lighting
        n = _vnorm(_vcross(_vsub(p1, p0), _vsub(p2, p0)))
        nd_k = max(0.0, abs(_vdot(n, key_dir)))
        nd_f = max(0.0, abs(_vdot(n, fill_dir)))
        nd_v = abs(n[0] * (-sy) + n[1] * cy)
        rim = (1.0 - _clamp01(nd_v)) ** 2.1 * 0.62
        spec = (nd_k ** (10.0 if met > 0.5 else 4.0)) * (0.56 if met > 0.5 else 0.14)

        if em > 0.0:
            # Preserve rich saturated hue on emissive surfaces instead of clipping flat white
            ef = 0.56 + 0.38 * nd_k + 0.10 * nd_f
            col = (
                _clamp01(rgb[0] * ef + spec * 0.10),
                _clamp01(rgb[1] * ef + spec * 0.10),
                _clamp01(rgb[2] * ef + spec * 0.10),
            )
        else:
            lit = 0.26 + 0.74 * nd_k + 0.24 * nd_f
            col = (
                _clamp01(rgb[0] * lit + spec + rim_col[0] * rim),
                _clamp01(rgb[1] * lit + spec + rim_col[1] * rim),
                _clamp01(rgb[2] * lit + spec + rim_col[2] * rim),
            )

        s0, s1, s2 = project(p0), project(p1), project(p2)
        denom = (s1[1] - s2[1]) * (s0[0] - s2[0]) + (s2[0] - s1[0]) * (s0[1] - s2[1])
        if abs(denom) < 1e-6:
            continue
        inv_d = 1.0 / denom
        x0 = max(0, int(math.floor(min(s0[0], s1[0], s2[0]))))
        x1 = min(w - 1, int(math.ceil(max(s0[0], s1[0], s2[0]))))
        y0 = max(0, int(math.floor(min(s0[1], s1[1], s2[1]))))
        y1 = min(h - 1, int(math.ceil(max(s0[1], s1[1], s2[1]))))
        is_em_tri = em > 0.0
        for y in range(y0, y1 + 1):
            py = y + 0.5
            for x in range(x0, x1 + 1):
                px = x + 0.5
                a = ((s1[1] - s2[1]) * (px - s2[0]) + (s2[0] - s1[0]) * (py - s2[1])) * inv_d
                b = ((s2[1] - s0[1]) * (px - s2[0]) + (s0[0] - s2[0]) * (py - s2[1])) * inv_d
                c = 1.0 - a - b
                if a >= -1e-4 and b >= -1e-4 and c >= -1e-4:
                    z = a * s0[2] + b * s1[2] + c * s2[2]
                    if z < zbuf[y][x]:
                        zbuf[y][x] = z
                        # Subtle woven / hammered micro-texture modulation per pixel
                        tex_n = (_hash2(x >> 1, y >> 1, 71) - 0.5) * 0.045 + math.sin((x * 0.45 + y * 0.25)) * 0.015
                        mod = 1.0 + tex_n * (0.55 if is_em_tri else 1.0)
                        img[y][x] = (_clamp01(col[0] * mod), _clamp01(col[1] * mod), _clamp01(col[2] * mod))
                        is_em[y][x] = is_em_tri
                        if is_em_tri:
                            em_mask[y][x] = 1.0
                            em_col[y][x] = rgb
                        else:
                            em_mask[y][x] = 0.0

    # Crisp dark silhouette ink outline on depth discontinuities (boosts 96px icon readability)
    outline_dark = [[0.0] * w for _ in range(h)]
    for y in range(1, h - 1):
        zr = zbuf[y]
        zru = zbuf[y - 1]
        zrd = zbuf[y + 1]
        for x in range(1, w - 1):
            zc = zr[x]
            if zc > 1e8:
                continue
            if is_em[y][x]:
                continue
            dmax = max(
                zr[x - 1] - zc, zr[x + 1] - zc,
                zru[x] - zc, zrd[x] - zc,
            )
            if dmax > 0.65:
                outline_dark[y][x] = 0.52 if dmax > 100.0 else 0.28
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            od = outline_dark[y][x]
            if od > 0.0:
                r, g, b = img[y][x]
                f = 1.0 - od
                img[y][x] = (r * f, g * f, b * f)

    # Optional additive tall flat swept trail band behind walking figure (1.40 st tall at back -> zero-seam smooth X sweep!)
    if trail_ribbon is not None:
        tcol, pts_3d, start_h_world = trail_ribbon
        top_pts = [project((p[0], p[1], p[2] + start_h_world * 0.5 * (1.0 - (i / (len(pts_3d) - 1)) * 0.87))) for i, p in enumerate(pts_3d)]
        bot_pts = [project((p[0], p[1], p[2] - start_h_world * 0.5 * (1.0 - (i / (len(pts_3d) - 1)) * 0.87))) for i, p in enumerate(pts_3d)]
        n_seg = len(pts_3d) - 1
        # Monotonic screen-X lookup per column prevents ANY perpendicular seam ticks or stair-steps
        col_data: list[tuple[float, float, float, float] | None] = [None] * w
        for i in range(n_seg):
            mx0 = 0.5 * (top_pts[i][0] + bot_pts[i][0])
            mx1 = 0.5 * (top_pts[i + 1][0] + bot_pts[i + 1][0])
            x_lo, x_hi = min(mx0, mx1), max(mx0, mx1)
            dx = mx1 - mx0
            if abs(dx) < 1e-4:
                continue
            ix0 = max(0, int(math.floor(x_lo)))
            ix1 = min(w - 1, int(math.ceil(x_hi)))
            for x in range(ix0, ix1 + 1):
                if x < x_lo or x > x_hi:
                    continue
                t = (x - mx0) / dx
                y_top = top_pts[i][1] + (top_pts[i + 1][1] - top_pts[i][1]) * t
                y_bot = bot_pts[i][1] + (bot_pts[i + 1][1] - bot_pts[i][1]) * t
                depth = (0.5 * (top_pts[i][2] + bot_pts[i][2])) * (1.0 - t) + (0.5 * (top_pts[i + 1][2] + bot_pts[i + 1][2])) * t
                u = (i + t) / float(n_seg)
                col_data[x] = (y_top, y_bot, depth, u)
        for x in range(w):
            cd = col_data[x]
            if cd is None:
                continue
            y_top, y_bot, depth, u = cd
            y_mid = 0.5 * (y_top + y_bot)
            half_h = max(2.0, 0.5 * abs(y_bot - y_top))
            fade = (1.0 - u) ** 0.78
            y0 = max(0, int(math.floor(y_mid - half_h - 32)))
            y1 = min(h - 1, int(math.ceil(y_mid + half_h + 32)))
            for y in range(y0, y1 + 1):
                if depth < zbuf[y][x] + 0.04:
                    dy_band = abs(y - y_mid)
                    if dy_band <= half_h:
                        v_norm = dy_band / half_h
                        body_a = (0.86 - 0.22 * (v_norm ** 2.0)) * fade
                        core_a = math.exp(-((v_norm * 2.4) ** 2)) * 0.28 * fade
                        alpha = min(1.0, body_a + core_a)
                    else:
                        out_d = dy_band - half_h
                        alpha = math.exp(-((out_d / 10.0) ** 2)) * 0.38 * fade
                    if alpha > 0.01:
                        r, g, b = img[y][x]
                        img[y][x] = (
                            _clamp01(r + (tcol[0] * 0.88 + 0.12) * alpha * 0.96),
                            _clamp01(g + (tcol[1] * 0.88 + 0.12) * alpha * 0.96),
                            _clamp01(b + (tcol[2] * 0.88 + 0.12) * alpha * 0.96),
                        )

    # Gentle smooth bloom on emissive pixels (1/4 res normalized, halo only outside core so hues stay rich)
    em_pts = [(x, y, em_col[y][x]) for y in range(0, h, 2) for x in range(0, w, 2) if em_mask[y][x] > 0.0]
    if em_pts:
        bw, bh = w // 4, h // 4
        b_buf = [[(0.0, 0.0, 0.0)] * bw for _ in range(bh)]
        for ex, ey, ec in em_pts:
            bx, by = min(bw - 1, ex // 4), min(bh - 1, ey // 4)
            for oy in range(-3, 4):
                ny = by + oy
                if not (0 <= ny < bh): continue
                for ox in range(-3, 4):
                    nx = bx + ox
                    if not (0 <= nx < bw): continue
                    d2 = ox * ox + oy * oy
                    if d2 <= 9:
                        wt = math.exp(-d2 / 3.2) * 0.032
                        br, bg, bb = b_buf[ny][nx]
                        b_buf[ny][nx] = (br + ec[0] * wt, bg + ec[1] * wt, bb + ec[2] * wt)
        # Softly compress bloom buffer so wide emissive areas never blow out to white
        for by in range(bh):
            brow = b_buf[by]
            for bx in range(bw):
                br, bg, bb = brow[bx]
                if br > 0.0 or bg > 0.0 or bb > 0.0:
                    m = max(br, bg, bb)
                    sc_b = (0.44 * (1.0 - math.exp(-m / 0.44))) / m
                    brow[bx] = (br * sc_b, bg * sc_b, bb * sc_b)
        for y in range(h):
            fy = (y + 0.5) / 4.0 - 0.5
            y0 = max(0, min(bh - 1, int(math.floor(fy)))); y1 = min(bh - 1, y0 + 1); ty = _clamp01(fy - y0)
            for x in range(w):
                fx = (x + 0.5) / 4.0 - 0.5
                x0 = max(0, min(bw - 1, int(math.floor(fx)))); x1 = min(bw - 1, x0 + 1); tx = _clamp01(fx - x0)
                c00, c10, c01, c11 = b_buf[y0][x0], b_buf[y0][x1], b_buf[y1][x0], b_buf[y1][x1]
                br = (c00[0]*(1-tx)+c10[0]*tx)*(1-ty)+(c01[0]*(1-tx)+c11[0]*tx)*ty
                bg = (c00[1]*(1-tx)+c10[1]*tx)*(1-ty)+(c01[1]*(1-tx)+c11[1]*tx)*ty
                bb = (c00[2]*(1-tx)+c10[2]*tx)*(1-ty)+(c01[2]*(1-tx)+c11[2]*tx)*ty
                att = 0.14 if is_em[y][x] else 1.0
                r, g, b = img[y][x]
                img[y][x] = (_clamp01(r + br * att), _clamp01(g + bg * att), _clamp01(b + bb * att))

    # Delicate set-matched drifting motes inside the circle-crop safe zone
    if motes is not None:
        mcol, mseed, mcount = motes
        for i in range(mcount):
            ang = _hash2(i, mseed, 11) * math.tau
            rad = 0.24 + _hash2(i, mseed, 23) * 0.56
            mx = cx_p + math.cos(ang) * rad * (w * 0.48)
            my = cy_p + math.sin(ang) * rad * (h * 0.48)
            msz = 1.6 + _hash2(i, mseed, 37) * 3.8
            mint = 0.35 + _hash2(i, mseed, 53) * 0.55
            ir = int(math.ceil(msz * 3.0))
            x0, x1 = max(0, int(mx) - ir), min(w - 1, int(mx) + ir)
            y0, y1 = max(0, int(my) - ir), min(h - 1, int(my) + ir)
            for y in range(y0, y1 + 1):
                for x in range(x0, x1 + 1):
                    d2 = (x - mx) ** 2 + (y - my) ** 2
                    glow = math.exp(-d2 / (msz * msz * 0.9)) * mint * 0.65
                    core = math.exp(-d2 / max(0.35, msz * msz * 0.14)) * mint * 0.72
                    a_m = glow + core
                    if a_m > 0.01:
                        r, g, b = img[y][x]
                        img[y][x] = (
                            _clamp01(r + mcol[0] * a_m),
                            _clamp01(g + mcol[1] * a_m),
                            _clamp01(b + mcol[2] * a_m),
                        )

    return img


def _save_rgb_img(path: Path, img: list[list[RGB]]) -> None:
    h, w = len(img), len(img[0])
    rows = []
    for y in range(h):
        row = bytearray(w * 3)
        for x in range(w):
            r, g, b = img[y][x]
            i3 = x * 3
            row[i3] = _u8(r); row[i3 + 1] = _u8(g); row[i3 + 2] = _u8(b)
        rows.append(bytes(row))
    path.write_bytes(_encode_png(w, h, 2, rows))


def _mat_tuple(colors: tuple[str, str, str]) -> list[tuple[RGB, float, float]]:
    return [(_hex(colors[0]), 0.18, 0.0), (_hex(colors[1]), 0.82, 0.0), (_hex(colors[2]), 0.0, 1.0)]


# --------------------------- Render All 7 Exact COS-02 V4 Base Previews ---------------------------

def render_base_previews(out_dir: Path) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)
    S = 512

    vip_cols = ("#2D2538", "#D8C496", "#B8D4FF")
    frost_cols = ("#2B3044", "#CBD6E8", "#78CEFF")
    rose_cols = ("#2E1E24", "#A87C68", "#FF4A6E")

    # 1. shop_vip.png: whole Sovereign set worn together (REAR 3/4 view; sword turned outward clear of arm!)
    sc = Scene()
    sc.add_blocky_mannequin(walking=False)
    sc.add_mesh(c2._vip_cape(), _mat_tuple(vip_cols))
    sc.add_mesh(c2._vip_halo(), _mat_tuple(vip_cols), offset=(0.0, 0.0, 1.48))
    sc.add_mesh(c2._vip_sword(), _mat_tuple(("#3A3246", "#D8C496", "#B8D4FF")), offset=(2.58, 0.35, -0.45), rot=(0.14, 0.40, -0.05), scale=0.80)
    _save_rgb_img(out_dir / "shop_vip.png", _render_scene(sc, S, S, _hex("#342848"), _hex("#120E1A"), yaw=math.pi - 0.32, pitch=0.14, target=(0.45, 0.35, 0.05), scale_px=60.0, rim_col=_hex("#D8C496"), aura_glow=(_hex("#B8D4FF"), -0.04, 0.02, 0.72), motes=(_hex("#D8C496"), 101, 18)))

    # 2. shop_frost_cape.png: V5 rbx_eclipse_seraph_cape worn, REAR view (dark-blue center strip w/ thin pale edge!)
    sc = Scene()
    sc.add_blocky_mannequin(walking=False)
    sc.add_mesh(c2._seraph_cape(), _mat_tuple(frost_cols))
    _save_rgb_img(out_dir / "shop_frost_cape.png", _render_scene(sc, S, S, _hex("#1E334D"), _hex("#0C1520"), yaw=math.pi - 0.24, pitch=0.10, target=(0.0, 0.55, -0.35), scale_px=70.0, rim_col=_hex("#78CEFF"), motes=(_hex("#78CEFF"), 202, 16)))

    # 3. shop_frost_trail.png: upright stride side-rear view + tall 1.4-stud tapering flat Eclipse ribbon behind mid-back
    sc = Scene()
    sc.add_blocky_mannequin(walking=True)
    pts = [(math.sin(t * 1.3) * 0.18, 0.52 + t * 4.25, -0.20 + math.sin(t * 2.0) * 0.14) for t in [i / 24.0 for i in range(25)]]
    _save_rgb_img(out_dir / "shop_frost_trail.png", _render_scene(sc, S, S, _hex("#1D344E"), _hex("#0B141E"), yaw=math.pi * 0.56, pitch=0.06, target=(0.0, 1.45, -0.28), scale_px=64.0, rim_col=_hex("#78CEFF"), trail_ribbon=(_hex("#78CEFF"), pts, 1.40), motes=(_hex("#78CEFF"), 303, 20)))

    # 4. shop_frost_sword.png: V5 rbx_eclipse_seraph_sword hero shot (~85% of circle diagonal, bright ice glow behind blade!)
    sc = Scene()
    sc.add_mesh(c2._seraph_sword(), _mat_tuple(("#3A4360", "#E2ECFA", "#78CEFF")), rot=(0.0, math.pi * 0.25, 0.0))
    _save_rgb_img(out_dir / "shop_frost_sword.png", _render_scene(sc, S, S, _hex("#234062"), _hex("#0B1420"), yaw=math.pi - 0.10, pitch=0.08, target=(1.02, 0.0, 0.96), scale_px=103.0, rim_col=_hex("#A8DFFF"), aura_glow=(_hex("#78CEFF"), 0.02, 0.02, 0.62), motes=(_hex("#78CEFF"), 404, 16)))

    # 5. shop_rose_cape.png: rbx_abyssal_pyre_cape V4 worn, REAR view (kept in base_renders; final uses accepted painted PNG)
    sc = Scene()
    sc.add_blocky_mannequin(walking=False)
    sc.add_mesh(c2._pyre_cape(), _mat_tuple(rose_cols))
    _save_rgb_img(out_dir / "shop_rose_cape.png", _render_scene(sc, S, S, _hex("#3E1B26"), _hex("#160A0E"), yaw=math.pi - 0.24, pitch=0.10, target=(0.0, 0.55, -0.35), scale_px=70.0, rim_col=_hex("#FF4A6E"), motes=(_hex("#FF4A6E"), 505, 16)))

    # 6. shop_rose_trail.png: upright stride side-rear view + tall 1.4-stud tapering flat Pyre ribbon behind mid-back
    sc = Scene()
    sc.add_blocky_mannequin(walking=True)
    pts = [(math.sin(t * 1.9) * 0.18, 0.52 + t * 4.25, -0.20 + math.cos(t * 2.4) * 0.15) for t in [i / 24.0 for i in range(25)]]
    _save_rgb_img(out_dir / "shop_rose_trail.png", _render_scene(sc, S, S, _hex("#421D28"), _hex("#170A0F"), yaw=math.pi * 0.56, pitch=0.06, target=(0.0, 1.45, -0.28), scale_px=64.0, rim_col=_hex("#FF4A6E"), trail_ribbon=(_hex("#FF4A6E"), pts, 1.40), motes=(_hex("#FF4A6E"), 606, 22)))

    # 7. shop_rose_sword.png: rbx_abyssal_pyre_sword hero shot (~85% of circle diagonal, brighter rose glow behind blade!)
    sc = Scene()
    sc.add_mesh(c2._pyre_sword(), _mat_tuple(("#3E2830", "#D09E88", "#FF4A6E")), rot=(0.0, math.pi * 0.25, 0.0))
    _save_rgb_img(out_dir / "shop_rose_sword.png", _render_scene(sc, S, S, _hex("#522230"), _hex("#160A0E"), yaw=math.pi - 0.10, pitch=0.08, target=(0.98, 0.0, 0.96), scale_px=103.0, rim_col=_hex("#FF829B"), aura_glow=(_hex("#FF4A6E"), 0.02, 0.02, 0.62), motes=(_hex("#FF4A6E"), 707, 18)))


# --------------------------- Procedural UI Graphics (card back + VIP corner ribbon) ---------------------------

def _hash2(x: int, y: int, s: int) -> float:
    n = (x * 374761393 + y * 668265263 + s * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFFFF) / float(0xFFFFFF)


def _tnoise(u: float, v: float, p: int, s: int) -> float:
    gx, gy = u * p, v * p; x0, y0 = int(math.floor(gx)), int(math.floor(gy)); fx, fy = gx - x0, gy - y0
    sx, sy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy); x1, y1 = (x0 + 1) % p, (y0 + 1) % p; x0, y0 = x0 % p, y0 % p
    return ((_hash2(x0, y0, s) * (1 - sx) + _hash2(x1, y0, s) * sx) * (1 - sy) + (_hash2(x0, y1, s) * (1 - sx) + _hash2(x1, y1, s) * sx) * sy)


def generate_card_back(path: Path, size: int = 512) -> None:
    """Quiet dark obsidian-slate linen/stone texture (mean luma ~28-36/255, max <= 62/255)."""
    rows: list[bytes] = []
    for y in range(size):
        v = y / float(size)
        row = bytearray(size * 3)
        for x in range(size):
            u = x / float(size)
            n = _tnoise(u, v, 4, 301) * 0.55 + _tnoise(u, v, 8, 317) * 0.30 + _tnoise(u, v, 16, 331) * 0.15
            # Subtle brushed cross-grain + gentle center vignette so white text pops effortlessly
            grain = math.sin(2.0 * math.pi * (u * 32.0 + v * 32.0)) * 0.015
            vig = 1.0 - 0.32 * math.hypot(u - 0.5, v - 0.5)
            r = (24.0 + n * 16.0 + grain * 40.0) * vig
            g = (23.0 + n * 16.0 + grain * 40.0) * vig
            b = (32.0 + n * 20.0 + grain * 45.0) * vig
            i3 = x * 3
            row[i3] = max(10, min(60, int(round(r))))
            row[i3 + 1] = max(10, min(60, int(round(g))))
            row[i3 + 2] = max(14, min(68, int(round(b))))
        rows.append(bytes(row))
    path.write_bytes(_encode_png(size, size, 2, rows))


def generate_vip_ribbon(path: Path, size: int = 256) -> None:
    """Crisp weathered-brass diagonal top-right corner ribbon mark w/ TRUE transparent RGBA background."""
    # Diagonal band defined by s = (x/size) + (1 - y/size) where top-right corner has s = 2.0
    rows: list[bytes] = []
    aa = 2.0 / size
    gold_hi = _hex("#E2CFA0")
    gold_mid = _hex("#B89862")
    gold_lo = _hex("#6E542B")
    jewel = _hex("#CBE6FF")
    for y in range(size):
        v = (y + 0.5) / size
        row = bytearray(size * 4)
        for x in range(size):
            u = (x + 0.5) / size
            s = u + (1.0 - v)  # top-right corner = 2.0, diagonal center line ~1.52
            band_d = abs(s - 1.54) - 0.14
            # Soft drop shadow underneath ribbon
            sh_d = abs(s - 1.505) - 0.145
            a_rib = 1.0 - _clamp01((band_d + aa * 0.5) / aa)
            a_sh = (1.0 - _clamp01((sh_d + aa * 2.0) / (aa * 4.0))) * 0.42

            # Tiny faceted cerulean diamond centered on the ribbon at (u=0.77, v=0.23)
            dd = abs(u - 0.77) + abs(v - 0.23) - 0.055
            a_gem = 1.0 - _clamp01((dd + aa * 0.5) / aa)

            if a_rib > 0.001:
                t_g = _clamp01((s - 1.40) / 0.28)
                sheen = 0.5 + 0.5 * math.sin((u - v) * 18.0)
                col = (
                    gold_lo[0] + (gold_hi[0] - gold_lo[0]) * (0.35 + 0.45 * sheen),
                    gold_lo[1] + (gold_hi[1] - gold_lo[1]) * (0.35 + 0.45 * sheen),
                    gold_lo[2] + (gold_hi[2] - gold_lo[2]) * (0.35 + 0.45 * sheen),
                )
                # Crisp dark metallic hairline trim edges
                if abs(s - 1.418) < 0.014 or abs(s - 1.662) < 0.014:
                    col = (gold_hi[0] * 0.92, gold_hi[1] * 0.92, gold_hi[2] * 0.92)
                elif t_g < 0.08 or t_g > 0.92:
                    col = gold_lo
                if a_gem > 0.01:
                    col = (
                        col[0] * (1.0 - a_gem) + jewel[0] * a_gem,
                        col[1] * (1.0 - a_gem) + jewel[1] * a_gem,
                        col[2] * (1.0 - a_gem) + jewel[2] * a_gem,
                    )
                r, g, b, a = col[0], col[1], col[2], max(a_rib, a_sh)
            elif a_sh > 0.001:
                r, g, b, a = 0.0, 0.0, 0.0, a_sh
            else:
                r, g, b, a = 0.0, 0.0, 0.0, 0.0
            i4 = x * 4
            row[i4] = _u8(r); row[i4 + 1] = _u8(g); row[i4 + 2] = _u8(b); row[i4 + 3] = _u8(a)
        rows.append(bytes(row))
    path.write_bytes(_encode_png(size, size, 6, rows))


# --------------------------- Contact Sheet (All 10 Assets + 96px Square & Circle Strip) ---------------------------

def _blit_scaled(
    dst: list[bytearray], dw: int, dh: int,
    src_rows: list[bytes], sw: int, sh: int, sbpp: int,
    dx: int, dy: int, tw: int, th: int,
    circle_mask: bool = False, checker: bool = False,
) -> None:
    for oy in range(th):
        y = dy + oy
        if not (0 <= y < dh): continue
        sy = min(sh - 1, int((oy + 0.5) * sh / th))
        srow = src_rows[sy]
        drow = dst[y]
        for ox in range(tw):
            x = dx + ox
            if not (0 <= x < dw): continue
            if circle_mask:
                cx, cy = (ox + 0.5) / tw * 2.0 - 1.0, (oy + 0.5) / th * 2.0 - 1.0
                if cx * cx + cy * cy > 1.0:
                    continue
            sx = min(sw - 1, int((ox + 0.5) * sw / tw))
            si = sx * sbpp
            sr, sg, sb = srow[si], srow[si + 1], srow[si + 2]
            sa = (srow[si + 3] / 255.0) if sbpp == 4 else 1.0
            di = x * 3
            if checker and sa < 0.999:
                ck = 74 if ((ox // 10 + oy // 10) % 2 == 0) else 44
                sr = int(round(ck * (1.0 - sa) + sr * sa))
                sg = int(round(ck * (1.0 - sa) + sg * sa))
                sb = int(round(ck * (1.0 - sa) + sb * sa))
            drow[di] = sr; drow[di + 1] = sg; drow[di + 2] = sb


def build_contact_sheet(final_dir: Path, out_path: Path) -> None:
    """1400x940 contact sheet: all 7 previews + 3 shop graphics + 96px square & circle-crop strips."""
    W, H = 1400, 940
    bg = bytearray([18, 18, 24] * W)
    canvas = [bytearray(bg) for _ in range(H)]
    previews = [
        "shop_vip.png", "shop_frost_cape.png", "shop_frost_trail.png", "shop_frost_sword.png",
        "shop_rose_cape.png", "shop_rose_trail.png", "shop_rose_sword.png",
    ]
    # Top row: 4 previews (220x220); Second row: 3 previews (220x220) + VIP ribbon (220x220) + card back (220x220)
    pad = 24
    tw = 240
    for idx, fn in enumerate(previews[:4]):
        sw, sh, sbpp, srows = _decode_png(final_dir / fn)
        _blit_scaled(canvas, W, H, srows, sw, sh, sbpp, pad + idx * (tw + 20), 24, tw, tw)
    for idx, fn in enumerate(previews[4:]):
        sw, sh, sbpp, srows = _decode_png(final_dir / fn)
        _blit_scaled(canvas, W, H, srows, sw, sh, sbpp, pad + idx * (tw + 20), 284, tw, tw)
    # Card back & VIP ribbon over checkerboard on right side of row 2
    sw, sh, sbpp, srows = _decode_png(final_dir / "shop_card_back.png")
    _blit_scaled(canvas, W, H, srows, sw, sh, sbpp, pad + 3 * (tw + 20), 284, tw, tw)
    sw, sh, sbpp, srows = _decode_png(final_dir / "shop_vip_ribbon.png")
    _blit_scaled(canvas, W, H, srows, sw, sh, sbpp, pad + 4 * (tw + 20), 284, tw, tw, checker=True)
    # Shop header (scaled cleanly preserving exact 4:1 ratio -> 920x230)
    sw, sh, sbpp, srows = _decode_png(final_dir / "shop_header.png")
    _blit_scaled(canvas, W, H, srows, sw, sh, sbpp, pad, 548, 920, 230)
    # Dedicated 96px SQUARE strip + 96px CIRCLE-CROP strip (Roblox pass icon test!)
    sx_off = 968
    for idx, fn in enumerate(previews):
        sw, sh, sbpp, srows = _decode_png(final_dir / fn)
        if idx < 4:
            _blit_scaled(canvas, W, H, srows, sw, sh, sbpp, sx_off + idx * 104, 548, 96, 96)
            _blit_scaled(canvas, W, H, srows, sw, sh, sbpp, sx_off + idx * 104, 654, 96, 96, circle_mask=True)
        else:
            j = idx - 4
            _blit_scaled(canvas, W, H, srows, sw, sh, sbpp, pad + j * 212, 804, 96, 96)
            _blit_scaled(canvas, W, H, srows, sw, sh, sbpp, pad + j * 212 + 104, 804, 96, 96, circle_mask=True)

    out_path.write_bytes(_encode_png(W, H, 2, [bytes(r) for r in canvas]))


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("--mode", choices=("base", "sheet"), default="base")
    p.add_argument("--out-dir", default="/tmp/ascend-test/art11c")
    p.add_argument("--final-dir", default="")
    p.add_argument("--sheet-out", default="")
    a = p.parse_args()
    out = Path(a.out_dir)
    if a.mode == "base":
        render_base_previews(out / "base_renders")
        (out / "ui").mkdir(parents=True, exist_ok=True)
        generate_card_back(out / "ui" / "shop_card_back.png", 512)
        generate_vip_ribbon(out / "ui" / "shop_vip_ribbon.png", 256)
        print(f"BASE_DONE: {out}")
    else:
        fd = Path(a.final_dir)
        so = Path(a.sheet_out) if a.sheet_out else (fd / "contact_sheet.png")
        build_contact_sheet(fd, so)
        print(f"SHEET_DONE: {so}")


if __name__ == "__main__":
    main()
