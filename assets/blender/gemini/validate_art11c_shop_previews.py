"""Strict offline validator for ART-11C Robux Shop Previews & Shop UI Graphics.

Checks all 11 PNGs under docs/art/gemini/art11c_shop_previews/ (or --dir) plus
zero deprecated yellow/gold hex literals inside art11c_render_shop_previews.py.
"""

from __future__ import annotations

import argparse
import colorsys
import math
from pathlib import Path
import struct
import sys
import zlib

PREVIEWS = (
    "shop_vip.png",
    "shop_frost_cape.png",
    "shop_frost_trail.png",
    "shop_frost_sword.png",
    "shop_rose_cape.png",
    "shop_rose_trail.png",
    "shop_rose_sword.png",
)

# Split fragments so this validator file itself never contains literal banned hex strings
BANNED_HEXES = (
    "".join(("#", "EBC", "86E")),
    "".join(("#", "F5C", "542")),
    "".join(("#", "FFD", "700")),
    "".join(("#", "EAB", "308")),
)


def _paeth(a: int, b: int, c: int) -> int:
    p = a + b - c
    pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
    return a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)


def decode_png(path: Path) -> tuple[int, int, int, int, list[bytes]]:
    data = path.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError(f"{path.name}: bad PNG signature")
    pos, w, h, bd, ct_col, interlace = 8, 0, 0, 0, -1, 0
    idat = bytearray()
    saw_end = False
    while pos < len(data):
        if pos + 8 > len(data):
            raise ValueError(f"{path.name}: truncated chunk header")
        ln = struct.unpack_from(">I", data, pos)[0]
        ct = data[pos + 4 : pos + 8]
        pl = data[pos + 8 : pos + 8 + ln]
        crc_got = struct.unpack_from(">I", data, pos + 8 + ln)[0]
        crc_exp = zlib.crc32(ct + pl) & 0xFFFFFFFF
        if crc_got != crc_exp:
            raise ValueError(f"{path.name}: CRC mismatch in {ct!r}")
        pos += 12 + ln
        if ct == b"IHDR":
            w, h, bd, ct_col, comp, filt, interlace = struct.unpack_from(">IIBBBBB", pl)
            if bd != 8 or comp != 0 or filt != 0 or interlace != 0:
                raise ValueError(f"{path.name}: unexpected IHDR bd={bd} comp={comp} filt={filt} int={interlace}")
        elif ct == b"IDAT":
            idat.extend(pl)
        elif ct == b"IEND":
            saw_end = True
            break
    if not saw_end or w <= 0 or h <= 0:
        raise ValueError(f"{path.name}: missing IEND or invalid dims")
    bpp = {0: 1, 2: 3, 6: 4}.get(ct_col)
    if bpp is None:
        raise ValueError(f"{path.name}: unsupported color_type={ct_col}")
    raw = zlib.decompress(bytes(idat))
    stride = w * bpp
    if len(raw) != h * (1 + stride):
        raise ValueError(f"{path.name}: unexpected decompressed size {len(raw)} vs {h * (1 + stride)}")
    rows: list[bytes] = []
    prev = bytearray(stride)
    for y in range(h):
        ft = raw[y * (1 + stride)]
        if ft > 4:
            raise ValueError(f"{path.name}: invalid PNG filter {ft} on row {y}")
        src = raw[y * (1 + stride) + 1 : (y + 1) * (1 + stride)]
        cur = bytearray(stride)
        for i in range(stride):
            a = cur[i - bpp] if i >= bpp else 0
            b = prev[i]
            c = prev[i - bpp] if i >= bpp else 0
            v = src[i]
            if ft == 0:
                cur[i] = v
            elif ft == 1:
                cur[i] = (v + a) & 0xFF
            elif ft == 2:
                cur[i] = (v + b) & 0xFF
            elif ft == 3:
                cur[i] = (v + ((a + b) >> 1)) & 0xFF
            else:
                cur[i] = (v + _paeth(a, b, c)) & 0xFF
        rows.append(bytes(cur))
        prev = cur
    return w, h, ct_col, bpp, rows


def luma(r: int, g: int, b: int) -> float:
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def avg_corner_rgb(w: int, h: int, bpp: int, rows: list[bytes], box: int = 36) -> tuple[float, float, float]:
    sr = sg = sb = cnt = 0.0
    for cy, cx in ((0, 0), (0, w - box), (h - box, 0), (h - box, w - box)):
        for y in range(cy, cy + box):
            row = rows[y]
            for x in range(cx, cx + box):
                i = x * bpp
                sr += row[i]; sg += row[i + 1]; sb += row[i + 2]; cnt += 1.0
    return (sr / cnt, sg / cnt, sb / cnt)


def downsampled_luma_span(w: int, h: int, bpp: int, rows: list[bytes], sz: int = 96) -> tuple[float, float, float]:
    mn, mx = 255.0, 0.0
    sx_step = w / sz
    sy_step = h / sz
    for oy in range(sz):
        y0 = int(oy * sy_step); y1 = max(y0 + 1, int((oy + 1) * sy_step))
        for ox in range(sz):
            x0 = int(ox * sx_step); x1 = max(x0 + 1, int((ox + 1) * sx_step))
            s = cnt = 0.0
            for y in range(y0, min(h, y1)):
                row = rows[y]
                for x in range(x0, min(w, x1)):
                    i = x * bpp
                    s += luma(row[i], row[i + 1], row[i + 2]); cnt += 1.0
            v = s / cnt
            if v < mn: mn = v
            if v > mx: mx = v
    return mn, mx, mx - mn


def circle_vs_border_luma(w: int, h: int, bpp: int, rows: list[bytes]) -> tuple[float, float, float]:
    cx, cy = w * 0.5, h * 0.5
    rad = min(w, h) * 0.42
    in_vals = []
    out_sum = out_cnt = 0.0
    for y in range(0, h, 2):
        row = rows[y]
        for x in range(0, w, 2):
            d = math.hypot(x - cx, y - cy)
            i = x * bpp
            lv = luma(row[i], row[i + 1], row[i + 2])
            if d <= rad:
                in_vals.append(lv)
            elif d >= min(w, h) * 0.52:
                out_sum += lv; out_cnt += 1.0
    in_mean = sum(in_vals) / len(in_vals)
    in_sorted = sorted(in_vals)
    in_p90 = in_sorted[int(len(in_sorted) * 0.90)]
    out_mean = out_sum / max(1.0, out_cnt)
    return in_mean, in_p90, out_mean


def rgb_hue_deg(rgb: tuple[float, float, float]) -> float:
    h, s, v = colorsys.rgb_to_hsv(rgb[0] / 255.0, rgb[1] / 255.0, rgb[2] / 255.0)
    return h * 360.0


def hue_dist(a: float, b: float) -> float:
    d = abs(a - b) % 360.0
    return min(d, 360.0 - d)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--dir", required=True, help="Directory holding all 11 PNGs")
    ap.add_argument("--script", required=True, help="Path to art11c_render_shop_previews.py")
    args = ap.parse_args()

    d = Path(args.dir)
    script = Path(args.script)
    errors: list[str] = []

    print(f"Validating ART-11C directory: {d}")

    # 1. Source scan for deprecated hex literals
    src_text = script.read_text(encoding="utf-8").upper()
    for hx in BANNED_HEXES:
        if hx in src_text:
            errors.append(f"Deprecated hex literal found in {script.name}: {hx}")
    print("  [src] banned-hex scan done")

    # 2. Check all 7 item previews
    set_bg: dict[str, tuple[float, float, float]] = {}
    for fn in PREVIEWS:
        p = d / fn
        if not p.exists():
            errors.append(f"Missing {fn}")
            continue
        w, h, ct, bpp, rows = decode_png(p)
        if (w, h) != (512, 512):
            errors.append(f"{fn}: expected 512x512, got {w}x{h}")
        if ct != 2:
            errors.append(f"{fn}: expected opaque RGB ct=2, got ct={ct}")
        mn, mx, span = downsampled_luma_span(w, h, bpp, rows, 96)
        in_mean, in_p90, out_mean = circle_vs_border_luma(w, h, bpp, rows)
        crgb = avg_corner_rgb(w, h, bpp, rows)
        if span < 100.0:
            errors.append(f"{fn}: 96px luma span {span:.1f} < 100")
        if in_mean <= out_mean:
            errors.append(f"{fn}: inscribed circle mean {in_mean:.1f} <= outer border {out_mean:.1f}")
        print(f"  [{fn}] {w}x{h} ct={ct} 96px_span={span:.1f} (min={mn:.1f}, max={mx:.1f}) circle={in_mean:.1f}/p90={in_p90:.1f} border={out_mean:.1f} corner_rgb=({crgb[0]:.1f},{crgb[1]:.1f},{crgb[2]:.1f}) hue={rgb_hue_deg(crgb):.0f}d")
        if fn == "shop_vip.png":
            set_bg["vip"] = crgb
        elif fn == "shop_frost_cape.png":
            set_bg["frost"] = crgb
        elif fn == "shop_rose_cape.png":
            set_bg["rose"] = crgb

    if len(set_bg) == 3:
        hv, hf, hr = rgb_hue_deg(set_bg["vip"]), rgb_hue_deg(set_bg["frost"]), rgb_hue_deg(set_bg["rose"])
        dvf, dvr, dfr = hue_dist(hv, hf), hue_dist(hv, hr), hue_dist(hf, hr)
        print(f"  [set hues] vip={hv:.1f}d frost={hf:.1f}d rose={hr:.1f}d | dists: v-f={dvf:.1f}d v-r={dvr:.1f}d f-r={dfr:.1f}d")
        if min(dvf, dvr, dfr) < 25.0:
            errors.append(f"Set background hues too close: v-f={dvf:.1f}, v-r={dvr:.1f}, f-r={dfr:.1f}")

    # 3. shop_header.png
    hp = d / "shop_header.png"
    if not hp.exists():
        errors.append("Missing shop_header.png")
    else:
        w, h, ct, bpp, rows = decode_png(hp)
        if (w, h) != (1024, 256):
            errors.append(f"shop_header.png: expected 1024x256, got {w}x{h}")
        if ct != 2:
            errors.append(f"shop_header.png: expected ct=2, got {ct}")
        lsum = lcnt = rsum = rcnt = 0.0
        for y in range(h):
            row = rows[y]
            for x in range(w):
                i = x * bpp
                lv = luma(row[i], row[i + 1], row[i + 2])
                if x < w // 2:
                    lsum += lv; lcnt += 1.0
                else:
                    rsum += lv; rcnt += 1.0
        lm, rm = lsum / lcnt, rsum / rcnt
        print(f"  [shop_header.png] {w}x{h} ct={ct} left_mean={lm:.1f} right_mean={rm:.1f}")
        if lm > 50.0:
            errors.append(f"shop_header.png: left-half mean luma {lm:.1f} > 50")

    # 4. shop_card_back.png
    cp = d / "shop_card_back.png"
    if not cp.exists():
        errors.append("Missing shop_card_back.png")
    else:
        w, h, ct, bpp, rows = decode_png(cp)
        if (w, h) != (512, 512):
            errors.append(f"shop_card_back.png: expected 512x512, got {w}x{h}")
        if ct != 2:
            errors.append(f"shop_card_back.png: expected ct=2, got {ct}")
        s = mx = cnt = 0.0
        for y in range(h):
            row = rows[y]
            for x in range(w):
                i = x * bpp
                lv = luma(row[i], row[i + 1], row[i + 2])
                s += lv; cnt += 1.0
                if lv > mx: mx = lv
        mean_cb = s / cnt
        print(f"  [shop_card_back.png] {w}x{h} ct={ct} mean={mean_cb:.1f} max={mx:.1f}")
        if mean_cb > 50.0:
            errors.append(f"shop_card_back.png: mean luma {mean_cb:.1f} > 50")
        if mx > 90.0:
            errors.append(f"shop_card_back.png: max luma {mx:.1f} > 90")

    # 5. shop_vip_ribbon.png
    rp = d / "shop_vip_ribbon.png"
    if not rp.exists():
        errors.append("Missing shop_vip_ribbon.png")
    else:
        w, h, ct, bpp, rows = decode_png(rp)
        if (w, h) != (256, 256):
            errors.append(f"shop_vip_ribbon.png: expected 256x256, got {w}x{h}")
        if ct != 6:
            errors.append(f"shop_vip_ribbon.png: expected RGBA ct=6, got {ct}")
        zeros = total = 0
        for y in range(h):
            row = rows[y]
            for x in range(w):
                total += 1
                if row[x * bpp + 3] == 0:
                    zeros += 1
        pct = 100.0 * zeros / total
        print(f"  [shop_vip_ribbon.png] {w}x{h} ct={ct} transparent_zero_pct={pct:.1f}%")
        if pct < 40.0:
            errors.append(f"shop_vip_ribbon.png: transparent pixel pct {pct:.1f}% < 40%")

    # 6. contact_sheet.png
    sp = d / "contact_sheet.png"
    if not sp.exists():
        errors.append("Missing contact_sheet.png")
    else:
        w, h, ct, bpp, rows = decode_png(sp)
        if (w, h) != (1400, 940) or ct != 2:
            errors.append(f"contact_sheet.png: expected 1400x940 ct=2, got {w}x{h} ct={ct}")
        print(f"  [contact_sheet.png] {w}x{h} ct={ct}")

    if errors:
        print("\nVALIDATION FAILED:")
        for e in errors:
            print(f"  - {e}")
        return 1
    print("\nALL ART-11C VALIDATION CHECKS PASSED!")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
