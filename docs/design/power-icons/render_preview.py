#!/usr/bin/env python3
"""Render the revised preview sheet, including hero old-versus-new."""

from __future__ import annotations

import io
from pathlib import Path

import cairosvg
from PIL import Image, ImageDraw, ImageFont

from paint_icons import HERO, POWERS, STATES, P, write_all

ROOT = Path(__file__).resolve().parent
PNG = ROOT / "png" / "256"
V1 = ROOT / "svg-v1"
OUT = ROOT / "preview-sheet.png"

BG = P["obsidian"]
CHAR = P["charcoal"]
IVORY = P["ivory"]
MUTED = P["muted"]
SILVER = P["silver"]
GOLD = P["gold"]

LABELS = {
    "flame": ("Flame", "Starter"),
    "frost": ("Frost", "Starter"),
    "lightning": ("Lightning", "Starter"),
    "basic": ("Basic", "HUD"),
    "dodge": ("Dodge", "HUD"),
    "parry": ("Parry", "HUD"),
    "block": ("Block", "HUD"),
    "sweep": ("Sweep", "HUD"),
    "hearthstep": ("Hearthstep", "Flame"),
    "pyre-ring": ("Pyre Ring", "Flame"),
    "ashen-verdict": ("Ashen Verdict", "Flame"),
    "volt-dash": ("Volt Dash", "Lightning"),
    "static-needle": ("Static Needle", "Lightning"),
    "chain-flash": ("Chain Flash", "Lightning"),
    "stormstride": ("Stormstride", "Lightning"),
    "frost-bolt": ("Frost Bolt", "Frost"),
    "rime-field": ("Rime Field", "Frost"),
    "iceguard": ("Iceguard", "Frost"),
    "stillheart": ("Stillheart", "Frost"),
}


def font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    path = (
        "/usr/share/fonts/truetype/liberation/LiberationSerif-Bold.ttf"
        if bold
        else "/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf"
    )
    return ImageFont.truetype(path, size)


def load_new(power: str, state: str, size: int) -> Image.Image:
    im = Image.open(PNG / f"{power}-{state}.png").convert("RGBA")
    return im.resize((size, size), Image.Resampling.LANCZOS)


def load_old(power: str, size: int) -> Image.Image:
    png = cairosvg.svg2png(url=str(V1 / f"{power}-ready.svg"), output_width=size, output_height=size)
    return Image.open(io.BytesIO(png)).convert("RGBA")


def grayscale(im: Image.Image) -> Image.Image:
    g = im.convert("L")
    return Image.merge("RGBA", (g, g, g, im.split()[-1]))


def main() -> None:
    write_all()
    pad = 28
    left = 168
    row_h = 118
    header_h = 148
    compare_h = 168
    gray_h = 86
    width = 1280
    height = header_h + compare_h + len(POWERS) * row_h + gray_h + 36
    sheet = Image.new("RGB", (width, height), BG)
    draw = ImageDraw.Draw(sheet)

    draw.text((pad, 20), "ASCEND  ·  Power activation icons  ·  revision 2", font=font(26, True), fill=IVORY)
    draw.text(
        (pad, 56),
        "Engraved iron relief  ·  Ready / Cooldown / Locked  ·  96px and 48px  ·  background obsidian {10, 9, 12}",
        font=font(15),
        fill=MUTED,
    )
    draw.text(
        (pad, 80),
        "Hero set redrawn as scenes in a chipped iron bezel. Remaining powers share the frame; their scenes are the next pass.",
        font=font(15),
        fill=SILVER,
    )

    draw.text((pad, 112), "Hero set  ·  old ready  vs  new ready", font=font(14), fill=GOLD)
    x = pad
    for power in HERO:
        old = load_old(power, 56)
        new = load_new(power, "ready", 56)
        sheet.paste(old, (x, 132), old)
        sheet.paste(new, (x + 60, 132), new)
        draw.text((x, 192), LABELS[power][0], font=font(12), fill=MUTED)
        x += 150

    headers = [
        (left, "Ready"),
        (left + 120, "Cooldown"),
        (left + 240, "Locked"),
        (left + 380, "Ready 48"),
        (left + 460, "CD 48"),
        (left + 540, "Lock 48"),
        (left + 640, "Gray 48"),
    ]
    top = header_h + compare_h
    for x, label in headers:
        draw.text((x, top - 22), label, font=font(13), fill=GOLD)

    for i, power in enumerate(POWERS):
        y = top + i * row_h
        if i % 2 == 0:
            draw.rectangle((16, y, width - 16, y + row_h - 8), fill=CHAR)
        label, group = LABELS[power]
        draw.text((pad, y + 28), label, font=font(18, True), fill=IVORY)
        draw.text((pad, y + 54), group, font=font(13), fill=MUTED)
        sheet.paste(load_new(power, "ready", 96), (left, y + 8), load_new(power, "ready", 96))
        sheet.paste(load_new(power, "cooldown", 96), (left + 120, y + 8), load_new(power, "cooldown", 96))
        sheet.paste(load_new(power, "locked", 96), (left + 240, y + 8), load_new(power, "locked", 96))
        r48 = load_new(power, "ready", 48)
        sheet.paste(r48, (left + 392, y + 32), r48)
        sheet.paste(load_new(power, "cooldown", 48), (left + 472, y + 32), load_new(power, "cooldown", 48))
        sheet.paste(load_new(power, "locked", 48), (left + 552, y + 32), load_new(power, "locked", 48))
        sheet.paste(grayscale(r48), (left + 652, y + 32), grayscale(r48))

    gy = top + len(POWERS) * row_h + 8
    draw.text((pad, gy), "Grayscale silhouette check at 48px, Ready state", font=font(14), fill=SILVER)
    x = pad
    for power in POWERS:
        g = grayscale(load_new(power, "ready", 48))
        sheet.paste(g, (x, gy + 24), g)
        x += 56

    sheet.save(OUT, "PNG")
    print(f"wrote {OUT} {sheet.size}")


if __name__ == "__main__":
    main()
