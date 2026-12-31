#!/usr/bin/env python3
"""Render the power-icon preview sheet on the in-game obsidian background."""

from __future__ import annotations

import io
from pathlib import Path

import cairosvg
from PIL import Image, ImageDraw, ImageFont

from generate_icons import POWERS, STATES, P, write_svgs

ROOT = Path(__file__).resolve().parent
SVG_DIR = ROOT / "svg"
OUT = ROOT / "preview-sheet.png"

BG = P["obsidian"]
CHAR = P["charcoal"]
IVORY = P["ivory"]
MUTED = P["muted"]
SILVER = P["silver"]
GOLD = P["gold"]
EDGE = P["edge"]


def font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    path = (
        "/usr/share/fonts/truetype/liberation/LiberationSerif-Bold.ttf"
        if bold
        else "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf"
    )
    return ImageFont.truetype(path, size)


def raster(svg_path: Path, size: int) -> Image.Image:
    png = cairosvg.svg2png(url=str(svg_path), output_width=size, output_height=size)
    return Image.open(io.BytesIO(png)).convert("RGBA")


def grayscale(im: Image.Image) -> Image.Image:
    g = im.convert("L")
    return Image.merge("RGBA", (g, g, g, im.split()[-1]))


def main() -> None:
    write_svgs()
    cols_ready = 96
    mobile = 48
    pad = 28
    left = 168
    row_h = 118
    header_h = 132
    gray_h = 86
    width = 1280
    height = header_h + len(POWERS) * row_h + gray_h + 48
    sheet = Image.new("RGB", (width, height), BG)
    draw = ImageDraw.Draw(sheet)

    draw.text((pad, 22), "ASCEND  ·  Power activation icons", font=font(28, True), fill=IVORY)
    draw.text(
        (pad, 60),
        "Concept sheet  ·  Ready / Cooldown / Locked  ·  large 96px and mobile 48px  ·  background obsidian {10, 9, 12}",
        font=font(15),
        fill=MUTED,
    )
    draw.text(
        (pad, 84),
        "Illustrated marks, distinct silhouettes, restrained ember / silver / sapphire. No emoji. Key labels stay outside the icon.",
        font=font(15),
        fill=SILVER,
    )

    headers = [
        (left, "Ready"),
        (left + 120, "Cooldown"),
        (left + 240, "Locked"),
        (left + 380, "Ready 48"),
        (left + 460, "CD 48"),
        (left + 540, "Lock 48"),
        (left + 640, "Gray 48"),
    ]
    for x, label in headers:
        draw.text((x, header_h - 22), label, font=font(13), fill=GOLD)

    for i, (pid, label, group) in enumerate(POWERS):
        y = header_h + i * row_h
        if i % 2 == 0:
            draw.rectangle((16, y, width - 16, y + row_h - 8), fill=CHAR)
        draw.text((pad, y + 28), label, font=font(18, True), fill=IVORY)
        draw.text((pad, y + 54), group, font=font(13), fill=MUTED)

        ready = raster(SVG_DIR / f"{pid}-ready.svg", cols_ready)
        cool = raster(SVG_DIR / f"{pid}-cooldown.svg", cols_ready)
        lock = raster(SVG_DIR / f"{pid}-locked.svg", cols_ready)
        sheet.paste(ready, (left, y + 8), ready)
        sheet.paste(cool, (left + 120, y + 8), cool)
        sheet.paste(lock, (left + 240, y + 8), lock)

        r48 = raster(SVG_DIR / f"{pid}-ready.svg", mobile)
        c48 = raster(SVG_DIR / f"{pid}-cooldown.svg", mobile)
        l48 = raster(SVG_DIR / f"{pid}-locked.svg", mobile)
        sheet.paste(r48, (left + 392, y + 32), r48)
        sheet.paste(c48, (left + 472, y + 32), c48)
        sheet.paste(l48, (left + 552, y + 32), l48)
        g48 = grayscale(r48)
        sheet.paste(g48, (left + 652, y + 32), g48)

    gy = header_h + len(POWERS) * row_h + 8
    draw.text((pad, gy), "Grayscale silhouette check at 48px, Ready state", font=font(14), fill=SILVER)
    x = pad
    for pid, _label, _group in POWERS:
        g = grayscale(raster(SVG_DIR / f"{pid}-ready.svg", 48))
        sheet.paste(g, (x, gy + 24), g)
        x += 56

    sheet.save(OUT, "PNG")
    print(f"wrote {OUT} {sheet.size}")


if __name__ == "__main__":
    main()
