#!/usr/bin/env python3
"""Render the revised preview sheet, including hero old-versus-new."""

from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

from paint_icons import HERO, POWERS, STATES, P, write_all

ROOT = Path(__file__).resolve().parent
PNG = ROOT / "png" / "256"
REV2 = ROOT / "archive" / "rev2" / "png" / "256"
REV4 = ROOT / "archive" / "rev4" / "png" / "256"
REV41 = ROOT / "archive" / "rev4.1" / "png" / "256"
OUT = ROOT / "preview-sheet.png"

CHANGED = ("hearthstep", "lightning", "static-needle", "frost-bolt", "iceguard", "rime-field")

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


def load_rev2(power: str, size: int) -> Image.Image:
    im = Image.open(REV2 / f"{power}-ready.png").convert("RGBA")
    return im.resize((size, size), Image.Resampling.LANCZOS)


def load_rev4(power: str, size: int) -> Image.Image:
    im = Image.open(REV4 / f"{power}-ready.png").convert("RGBA")
    return im.resize((size, size), Image.Resampling.LANCZOS)


def load_rev41(power: str, size: int) -> Image.Image:
    im = Image.open(REV41 / f"{power}-ready.png").convert("RGBA")
    return im.resize((size, size), Image.Resampling.LANCZOS)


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
    polish_h = 132
    bolt_h = 108
    gray_h = 86
    width = 1280
    height = header_h + compare_h + polish_h + bolt_h + len(POWERS) * row_h + gray_h + 36
    sheet = Image.new("RGB", (width, height), BG)
    draw = ImageDraw.Draw(sheet)

    draw.text((pad, 20), "ASCEND  ·  Power activation icons  ·  revision 4.2", font=font(26, True), fill=IVORY)
    draw.text(
        (pad, 56),
        "Engraved iron relief  ·  Ready / Cooldown / Locked  ·  96px and 48px  ·  background obsidian {10, 9, 12}",
        font=font(15),
        fill=MUTED,
    )
    draw.text(
        (pad, 80),
        "Revision 4.2 redraws Lightning as a jagged forked bolt. Other revision 4.1 icons stay as they were.",
        font=font(15),
        fill=SILVER,
    )

    draw.text((pad, 112), "Hero set  ·  revision 2 ready  vs  revision 4.2 ready", font=font(14), fill=GOLD)
    x = pad
    for power in HERO:
        old = load_rev2(power, 56)
        new = load_new(power, "ready", 56)
        sheet.paste(old, (x, 132), old)
        sheet.paste(new, (x + 60, 132), new)
        draw.text((x, 192), LABELS[power][0], font=font(12), fill=MUTED)
        x += 150

    polish_top = header_h + compare_h
    draw.text((pad, polish_top), "Revision 4.1  ·  before  vs  after, Ready", font=font(14), fill=GOLD)
    x = pad
    for power in CHANGED:
        before = load_rev4(power, 48)
        after = load_new(power, "ready", 48)
        sheet.paste(before, (x, polish_top + 24), before)
        sheet.paste(after, (x + 54, polish_top + 24), after)
        draw.text((x, polish_top + 78), LABELS[power][0], font=font(12), fill=MUTED)
        x += 200

    bolt_top = header_h + compare_h + polish_h
    draw.text((pad, bolt_top), "Lightning  ·  revision 4.1  vs  revision 4.2, Ready", font=font(14), fill=GOLD)
    before_bolt = load_rev41("lightning", 56)
    after_bolt = load_new("lightning", "ready", 56)
    sheet.paste(before_bolt, (pad, bolt_top + 24), before_bolt)
    sheet.paste(after_bolt, (pad + 64, bolt_top + 24), after_bolt)
    draw.text((pad + 132, bolt_top + 42), "4.1 block  →  4.2 zigzag bolt", font=font(13), fill=MUTED)

    headers = [
        (left, "Ready"),
        (left + 120, "Cooldown"),
        (left + 240, "Locked"),
        (left + 380, "Ready 48"),
        (left + 460, "CD 48"),
        (left + 540, "Lock 48"),
        (left + 640, "Gray 48"),
    ]
    top = header_h + compare_h + polish_h + bolt_h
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
