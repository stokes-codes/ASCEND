#!/usr/bin/env python3
"""Paint ASCEND power icons as engraved iron relief.

One artist language: forged bezel, upper-left light, hatch and grain,
asymmetric scenes that crop the well. Masters are 512 and 256 PNG.
"""

from __future__ import annotations

import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent
OUT_512 = ROOT / "png" / "512"
OUT_256 = ROOT / "png" / "256"

# Slice0UITheme.paletteRgb
P = {
    "obsidian": (10, 9, 12),
    "charcoal": (22, 20, 24),
    "slate": (36, 33, 40),
    "gold": (206, 168, 78),
    "ember": (232, 122, 48),
    "ivory": (246, 240, 228),
    "muted": (156, 152, 160),
    "crimsonDeep": (92, 18, 26),
    "sapphireDeep": (20, 44, 92),
    "locked": (86, 80, 96),
    "shadow": (8, 6, 10),
    "silver": (186, 190, 198),
    "silverDeep": (92, 96, 108),
    "recess": (6, 5, 8),
    "pearl": (236, 234, 228),
}

HERO = ("flame", "frost", "lightning", "basic", "dodge", "parry", "block", "sweep")
REST = (
    "hearthstep",
    "pyre-ring",
    "ashen-verdict",
    "volt-dash",
    "static-needle",
    "chain-flash",
    "stormstride",
    "frost-bolt",
    "rime-field",
    "iceguard",
    "stillheart",
)
POWERS = HERO + REST
STATES = ("ready", "cooldown", "locked")

ELEMENT = {
    "flame": "flame",
    "hearthstep": "flame",
    "pyre-ring": "flame",
    "ashen-verdict": "flame",
    "sweep": "flame",
    "frost": "frost",
    "frost-bolt": "frost",
    "rime-field": "frost",
    "iceguard": "frost",
    "stillheart": "frost",
    "lightning": "lightning",
    "volt-dash": "lightning",
    "static-needle": "lightning",
    "chain-flash": "lightning",
    "stormstride": "lightning",
    "basic": "steel",
    "dodge": "steel",
    "parry": "steel",
    "block": "steel",
}


def rgb(name: str) -> tuple[int, int, int]:
    return P[name]


def mix(a, b, t: float):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def seed_for(power: str, state: str) -> int:
    return abs(hash((power, state, "ascend-engrave"))) % (2**32)


def noise(h: int, w: int, seed: int, scale: float = 1.0) -> np.ndarray:
    rng = np.random.default_rng(seed)
    small_h = max(8, int(h / (18 * scale)))
    small_w = max(8, int(w / (18 * scale)))
    grid = rng.random((small_h, small_w))
    img = Image.fromarray((grid * 255).astype(np.uint8), "L").resize((w, h), Image.Resampling.BICUBIC)
    return np.asarray(img).astype(np.float32) / 255.0


def apply_grain(img: Image.Image, seed: int, amount: float = 0.10) -> Image.Image:
    arr = np.asarray(img).astype(np.float32)
    n = noise(arr.shape[0], arr.shape[1], seed, 0.7)
    n = (n - 0.5) * 255 * amount
    arr[..., 0] = np.clip(arr[..., 0] + n, 0, 255)
    arr[..., 1] = np.clip(arr[..., 1] + n * 0.92, 0, 255)
    arr[..., 2] = np.clip(arr[..., 2] + n * 0.85, 0, 255)
    return Image.fromarray(arr.astype(np.uint8), "RGBA" if arr.shape[-1] == 4 else "RGB")


def chamfer_poly(size: int, inset: float, chip: float = 0.0) -> list[tuple[float, float]]:
    s = size
    c = s * 0.16
    # Slightly unequal cuts so the bezel is forged, not a UI rounded-rect.
    return [
        (inset + c * 0.92, inset),
        (s - inset - c * 1.08, inset + chip),
        (s - inset, inset + c * 0.86),
        (s - inset - chip, s - inset - c * 1.12),
        (s - inset - c * 0.78, s - inset),
        (inset + c * 1.16, s - inset - chip * 0.4),
        (inset, s - inset - c * 0.94),
        (inset + chip * 0.6, inset + c * 1.04),
    ]


def mask_poly(size: int, pts) -> Image.Image:
    m = Image.new("L", (size, size), 0)
    ImageDraw.Draw(m).polygon(pts, fill=255)
    return m


def hatch_poly(base: Image.Image, pts, color, step=7, angle=38, width=1):
    """Hatch only inside a polygon so the cut follows the form."""
    mask = Image.new("L", base.size, 0)
    ImageDraw.Draw(mask).polygon(pts, fill=255)
    layer = Image.new("RGBA", base.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    x0, y0, x1, y1 = min(xs), min(ys), max(xs), max(ys)
    rad = math.radians(angle)
    dx, dy = math.cos(rad), math.sin(rad)
    span = int((x1 - x0) + (y1 - y0) + 8)
    step = max(3, int(step))
    for i in range(-span, span, step):
        x = x0 + i
        d.line([(x, y0 - 4), (x + (y1 - y0 + 8) * dx / max(abs(dy), 0.25), y1 + 4)], fill=color, width=width)
    layer.putalpha(Image.composite(layer.split()[-1], Image.new("L", base.size, 0), mask))
    return Image.alpha_composite(base, layer)


def metal_fill(base, light, dark, t):
    return mix(dark, light, t)


class Painter:
    def __init__(self, size: int, power: str, state: str):
        self.size = size
        self.power = power
        self.state = state
        self.s = size / 512
        self.seed = seed_for(power, state)
        self.img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        self.draw = ImageDraw.Draw(self.img, "RGBA")

    def u(self, v: float) -> float:
        return v * self.s

    def paint(self) -> Image.Image:
        self.draw_bezel()
        well = self.well_mask()
        scene = Image.new("RGBA", (self.size, self.size), (0, 0, 0, 0))
        scene = SCENES[self.power](self, scene)
        scene = apply_grain(scene, self.seed + 3, 0.08)
        clipped = Image.new("RGBA", scene.size, (0, 0, 0, 0))
        clipped.paste(scene, (0, 0), Image.composite(scene.split()[-1], Image.new("L", scene.size, 0), well))
        self.img = Image.alpha_composite(self.img, clipped)
        self.draw_well_rim()
        if self.state == "ready":
            self.ember_rim()
        elif self.state == "cooldown":
            self.cooldown_sweep()
        else:
            self.locked_chains()
        self.img = apply_grain(self.img, self.seed, 0.07)
        return self.img

    def well_mask(self) -> Image.Image:
        return mask_poly(self.size, chamfer_poly(self.size, self.u(78)))

    def draw_bezel(self):
        size = self.size
        outer = chamfer_poly(size, self.u(10), chip=self.u(7))
        mid = chamfer_poly(size, self.u(34), chip=self.u(4))
        inner = chamfer_poly(size, self.u(62))
        well = chamfer_poly(size, self.u(78))

        iron = rgb("silverDeep") if self.state != "locked" else mix(rgb("locked"), rgb("shadow"), 0.25)
        iron_hi = rgb("silver") if self.state == "ready" else mix(rgb("silverDeep"), rgb("muted"), 0.35)
        iron_lo = rgb("shadow")
        well_col = rgb("obsidian") if self.state == "ready" else rgb("recess")

        layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        d = ImageDraw.Draw(layer, "RGBA")
        d.polygon(outer, fill=iron_lo + (255,))
        d.polygon(mid, fill=iron + (255,))
        # Upper-left bevel catch, lower-right shade.
        d.line(outer[:3], fill=iron_hi + (220,), width=max(2, int(self.u(5))))
        d.line(outer[4:7], fill=iron_lo + (230,), width=max(2, int(self.u(6))))
        d.polygon(inner, fill=mix(iron, iron_lo, 0.45) + (255,))
        d.polygon(well, fill=well_col + (255,))

        # Element tint lives in the inner lip, muted and earthy.
        tint = {
            "flame": mix(rgb("ember"), rgb("crimsonDeep"), 0.45),
            "frost": mix(rgb("sapphireDeep"), rgb("silver"), 0.35),
            "lightning": mix(rgb("sapphireDeep"), rgb("muted"), 0.4),
            "steel": mix(rgb("silverDeep"), rgb("gold"), 0.18),
        }[ELEMENT[self.power]]
        if self.state != "ready":
            tint = mix(tint, rgb("locked"), 0.45)
        d.line(inner + [inner[0]], fill=tint + (180,), width=max(2, int(self.u(4))))

        # Corner rivets, slightly different sizes.
        rivets = [
            (self.u(52), self.u(50), self.u(7)),
            (size - self.u(50), self.u(54), self.u(6)),
            (self.u(48), size - self.u(52), self.u(6.5)),
            (size - self.u(54), size - self.u(48), self.u(7.5)),
        ]
        for x, y, r in rivets:
            d.ellipse((x - r, y - r, x + r, y + r), fill=iron_lo + (255,))
            d.ellipse((x - r * 0.55, y - r * 0.62, x + r * 0.35, y + r * 0.28), fill=iron_hi + (210,))

        # A chip bitten out of the upper-right iron.
        chip = [
            (size - self.u(78), self.u(18)),
            (size - self.u(46), self.u(28)),
            (size - self.u(62), self.u(46)),
        ]
        d.polygon(chip, fill=rgb("shadow") + (255,))

        layer = apply_grain(layer, self.seed + 11, 0.12)
        self.img = Image.alpha_composite(self.img, layer)
        self.draw = ImageDraw.Draw(self.img, "RGBA")

    def draw_well_rim(self):
        well = chamfer_poly(self.size, self.u(78))
        self.draw.line(well + [well[0]], fill=rgb("shadow") + (200,), width=max(2, int(self.u(3))))

    def ember_rim(self):
        well = chamfer_poly(self.size, self.u(74))
        col = mix(rgb("ember"), rgb("gold"), 0.35)
        self.draw.line(well + [well[0]], fill=col + (90,), width=max(1, int(self.u(2.4))))

    def cooldown_sweep(self):
        overlay = Image.new("RGBA", (self.size, self.size), (0, 0, 0, 0))
        d = ImageDraw.Draw(overlay, "RGBA")
        cx = cy = self.size / 2
        r = self.u(210)
        # Radial shade from 12 o'clock, about 210 degrees remaining.
        d.pieslice((cx - r, cy - r, cx + r, cy + r), start=-90, end=130, fill=rgb("shadow") + (175,))
        well = self.well_mask()
        overlay.putalpha(Image.composite(overlay.split()[-1], Image.new("L", overlay.size, 0), well))
        self.img = Image.alpha_composite(self.img, overlay)
        # Desaturate the whole icon.
        arr = np.asarray(self.img).astype(np.float32)
        gray = arr[..., 0] * 0.30 + arr[..., 1] * 0.50 + arr[..., 2] * 0.20
        for i in range(3):
            arr[..., i] = arr[..., i] * 0.42 + gray * 0.58
        arr[..., 0:3] *= 0.78
        self.img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
        self.draw = ImageDraw.Draw(self.img, "RGBA")

    def locked_chains(self):
        arr = np.asarray(self.img).astype(np.float32)
        arr[..., 0:3] *= 0.55
        self.img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
        d = ImageDraw.Draw(self.img, "RGBA")
        iron = rgb("locked")
        dark = rgb("shadow")
        # Chain links wrapped into the lower bezel, not a floating badge.
        links = [
            (self.u(78), self.u(400), self.u(28), self.u(16)),
            (self.u(118), self.u(418), self.u(26), self.u(15)),
            (self.u(156), self.u(404), self.u(28), self.u(16)),
            (self.u(330), self.u(406), self.u(28), self.u(16)),
            (self.u(368), self.u(422), self.u(26), self.u(15)),
            (self.u(406), self.u(402), self.u(28), self.u(16)),
        ]
        for x, y, w, h in links:
            d.ellipse((x, y, x + w, y + h), outline=iron + (255,), width=max(2, int(self.u(4))))
            d.ellipse((x + self.u(4), y + self.u(3), x + w - self.u(4), y + h - self.u(3)), outline=dark + (180,), width=max(1, int(self.u(2))))
        # Seal is a riveted iron strap across the bottom lip of the frame.
        d.polygon(
            [
                (self.u(188), self.u(438)),
                (self.u(324), self.u(434)),
                (self.u(330), self.u(468)),
                (self.u(182), self.u(472)),
            ],
            fill=dark + (255,),
            outline=iron + (255,),
        )
        d.line([(self.u(200), self.u(452)), (self.u(312), self.u(448))], fill=iron + (255,), width=max(2, int(self.u(4))))
        d.ellipse((self.u(196), self.u(446), self.u(208), self.u(458)), fill=rgb("silverDeep") + (255,))
        d.ellipse((self.u(304), self.u(444), self.u(316), self.u(456)), fill=rgb("silverDeep") + (255,))
        self.draw = d


def stroke(d, pts, color, width):
    d.line(pts, fill=color, width=width, joint="curve")


def flame_scene(p: Painter, img: Image.Image) -> Image.Image:
    u = p.u
    d = ImageDraw.Draw(img, "RGBA")
    bowl = [(u(142), u(392)), (u(368), u(376)), (u(350), u(458)), (u(158), u(468))]
    d.polygon(bowl, fill=rgb("silverDeep") + (255,))
    img = hatch_poly(img, bowl, rgb("silver") + (80,), step=u(8), angle=24, width=max(1, int(u(1.4))))
    d = ImageDraw.Draw(img, "RGBA")
    d.polygon([(u(164), u(400)), (u(346), u(388)), (u(336), u(428)), (u(176), u(438))], fill=rgb("shadow") + (255,))
    # Uneven carved tongues, tallest off-center, tips cropped by the well.
    outer = [
        (u(196), u(404)),
        (u(168), u(318)),
        (u(206), u(268)),
        (u(188), u(196)),
        (u(232), u(236)),
        (u(248), u(168)),
        (u(236), u(108)),
        (u(286), u(176)),
        (u(304), u(128)),
        (u(292), u(78)),
        (u(338), u(150)),
        (u(372), u(118)),
        (u(356), u(196)),
        (u(398), u(230)),
        (u(362), u(292)),
        (u(384), u(348)),
        (u(330), u(404)),
    ]
    mid = [
        (u(214), u(400)),
        (u(198), u(320)),
        (u(236), u(274)),
        (u(224), u(210)),
        (u(262), u(246)),
        (u(274), u(176)),
        (u(268), u(132)),
        (u(308), u(196)),
        (u(328), u(168)),
        (u(318), u(230)),
        (u(352), u(268)),
        (u(328), u(330)),
        (u(300), u(400)),
    ]
    core = [
        (u(236), u(396)),
        (u(228), u(330)),
        (u(258), u(292)),
        (u(250), u(236)),
        (u(280), u(268)),
        (u(292), u(214)),
        (u(286), u(176)),
        (u(314), u(230)),
        (u(300), u(300)),
        (u(276), u(396)),
    ]
    d.polygon(outer, fill=mix(rgb("crimsonDeep"), rgb("ember"), 0.28) + (255,))
    img = hatch_poly(img, outer, rgb("shadow") + (70,), step=u(7), angle=62, width=max(1, int(u(1.2))))
    d = ImageDraw.Draw(img, "RGBA")
    d.polygon(mid, fill=mix(rgb("ember"), rgb("crimsonDeep"), 0.18) + (255,))
    d.polygon(core, fill=mix(rgb("gold"), rgb("ember"), 0.35) + (255,))
    d.line([(u(292), u(176)), (u(278), u(128)), (u(304), u(168))], fill=rgb("ivory") + (170,), width=max(2, int(u(2.6))))
    d.line([(u(250), u(300)), (u(236), u(250))], fill=mix(rgb("gold"), rgb("ivory"), 0.3) + (140,), width=max(1, int(u(2))))
    return img


def frost_scene(p: Painter, img: Image.Image) -> Image.Image:
    u = p.u
    d = ImageDraw.Draw(img, "RGBA")
    slab = [(u(88), u(348)), (u(246), u(292)), (u(292), u(438)), (u(104), u(462))]
    d.polygon(slab, fill=rgb("slate") + (255,))
    img = hatch_poly(img, slab, rgb("silverDeep") + (90,), step=u(7), angle=48, width=max(1, int(u(1.3))))
    d = ImageDraw.Draw(img, "RGBA")
    ice = mix(rgb("pearl"), rgb("sapphireDeep"), 0.32)
    shade = mix(rgb("sapphireDeep"), rgb("shadow"), 0.15)
    shards = [
        [(u(214), u(168)), (u(252), u(246)), (u(236), u(392)), (u(196), u(268)), (u(188), u(210))],
        [(u(286), u(108)), (u(338), u(214)), (u(318), u(404)), (u(268), u(236)), (u(262), u(168))],
        [(u(348), u(176)), (u(438), u(228)), (u(456), u(292)), (u(392), u(348)), (u(336), u(268))],
    ]
    for i, pts in enumerate(shards):
        d.polygon(pts, fill=(shade if i == 2 else ice) + (255,))
        img = hatch_poly(img, pts, rgb("sapphireDeep") + (55,), step=u(6), angle=70 + i * 8, width=max(1, int(u(1.1))))
        d = ImageDraw.Draw(img, "RGBA")
        d.line([pts[0], pts[1]], fill=rgb("pearl") + (200,), width=max(2, int(u(2.4))))
    # Rime creeping off the slab toward the rim.
    d.line([(u(150), u(330)), (u(128), u(300)), (u(146), u(276))], fill=ice + (210,), width=max(2, int(u(3))))
    d.line([(u(430), u(300)), (u(468), u(318))], fill=ice + (180,), width=max(2, int(u(2.5))))
    return img


def lightning_scene(p: Painter, img: Image.Image) -> Image.Image:
    u = p.u
    d = ImageDraw.Draw(img, "RGBA")
    spike = [(u(206), u(438)), (u(238), u(268)), (u(292), u(248)), (u(276), u(446))]
    d.polygon(spike, fill=rgb("silverDeep") + (255,))
    img = hatch_poly(img, spike, rgb("silver") + (80,), step=u(6), angle=74, width=max(1, int(u(1.2))))
    d = ImageDraw.Draw(img, "RGBA")
    # Strike enters from the cropped top and splits the spike.
    bolt = [
        (u(318), u(64)),
        (u(268), u(168)),
        (u(312), u(162)),
        (u(236), u(292)),
        (u(286), u(278)),
        (u(214), u(392)),
        (u(348), u(236)),
        (u(300), u(244)),
        (u(372), u(118)),
        (u(332), u(128)),
    ]
    col = mix(rgb("pearl"), rgb("sapphireDeep"), 0.18)
    d.polygon(bolt, fill=col + (255,))
    img = hatch_poly(img, bolt, rgb("sapphireDeep") + (50,), step=u(8), angle=30, width=max(1, int(u(1))))
    d = ImageDraw.Draw(img, "RGBA")
    d.line([(u(314), u(78)), (u(276), u(160))], fill=rgb("ivory") + (200,), width=max(2, int(u(2.6))))
    d.line([(u(238), u(268)), (u(176), u(236))], fill=rgb("silver") + (210,), width=max(2, int(u(3))))
    d.line([(u(292), u(248)), (u(352), u(228))], fill=rgb("muted") + (200,), width=max(2, int(u(2.4))))
    d.polygon([(u(248), u(300)), (u(230), u(338)), (u(262), u(322))], fill=rgb("shadow") + (255,))
    return img


def basic_scene(p: Painter, img: Image.Image) -> Image.Image:
    u = p.u
    d = ImageDraw.Draw(img, "RGBA")
    blade = [(u(168), u(392)), (u(198), u(360)), (u(438), u(78)), (u(468), u(104)), (u(214), u(384))]
    d.polygon(blade, fill=rgb("silver") + (255,))
    img = hatch_poly(img, blade, rgb("silverDeep") + (70,), step=u(7), angle=48, width=max(1, int(u(1.2))))
    d = ImageDraw.Draw(img, "RGBA")
    fuller = [(u(196), u(368)), (u(214), u(350)), (u(430), u(100)), (u(442), u(112)), (u(220), u(362))]
    d.polygon(fuller, fill=rgb("pearl") + (230,))
    d.line([(u(210), u(356)), (u(448), u(96))], fill=rgb("ivory") + (180,), width=max(1, int(u(2))))
    guard = [(u(112), u(352)), (u(214), u(328)), (u(230), u(362)), (u(128), u(388))]
    d.polygon(guard, fill=rgb("silverDeep") + (255,))
    img = hatch_poly(img, guard, rgb("silver") + (70,), step=u(6), angle=20, width=max(1, int(u(1))))
    d = ImageDraw.Draw(img, "RGBA")
    grip = [(u(104), u(378)), (u(148), u(362)), (u(172), u(424)), (u(126), u(444))]
    d.polygon(grip, fill=mix(rgb("crimsonDeep"), rgb("shadow"), 0.25) + (255,))
    for i in range(4):
        y = u(382 + i * 12)
        d.line([(u(116), y), (u(158), y - u(8))], fill=rgb("muted") + (160,), width=max(1, int(u(1.6))))
    d.ellipse((u(108), u(428), u(146), u(466)), fill=mix(rgb("gold"), rgb("silverDeep"), 0.42) + (255,))
    d.arc((u(240), u(120), u(490), u(370)), 210, 310, fill=rgb("ivory") + (80,), width=max(2, int(u(2.5))))
    return img


def dodge_scene(p: Painter, img: Image.Image) -> Image.Image:
    u = p.u
    d = ImageDraw.Draw(img, "RGBA")
    cloak = [(u(62), u(318)), (u(128), u(188)), (u(196), u(214)), (u(168), u(292)), (u(214), u(348)), (u(150), u(430)), (u(74), u(408))]
    d.polygon(cloak, fill=rgb("slate") + (255,))
    img = hatch_poly(img, cloak, rgb("muted") + (80,), step=u(7), angle=64, width=max(1, int(u(1.2))))
    d = ImageDraw.Draw(img, "RGBA")
    # Hood and leading shoulder, cropped left, moving right.
    d.polygon([(u(118), u(196)), (u(168), u(168)), (u(188), u(214)), (u(142), u(236))], fill=rgb("silverDeep") + (255,))
    cuts = [
        [(u(168), u(250)), (u(188), u(236)), (u(318), u(176)), (u(304), u(198))],
        [(u(186), u(304)), (u(208), u(288)), (u(372), u(214)), (u(356), u(238))],
        [(u(176), u(358)), (u(198), u(344)), (u(348), u(286)), (u(332), u(308))],
    ]
    cols = [rgb("silverDeep"), rgb("silver"), rgb("pearl")]
    for pts, col in zip(cuts, cols):
        d.polygon(pts, fill=col + (230,))
    d.polygon([(u(300), u(214)), (u(392), u(188)), (u(418), u(228)), (u(336), u(262)), (u(292), u(248))], fill=rgb("ivory") + (255,))
    return img


def parry_scene(p: Painter, img: Image.Image) -> Image.Image:
    u = p.u
    d = ImageDraw.Draw(img, "RGBA")
    # Worn ring, slightly oval, sitting low and left of center.
    d.ellipse((u(128), u(168), u(368), u(418)), outline=rgb("silverDeep") + (255,), width=max(10, int(u(26))))
    d.ellipse((u(146), u(186), u(350), u(400)), outline=rgb("silver") + (255,), width=max(6, int(u(14))))
    d.ellipse((u(176), u(216), u(320), u(370)), outline=rgb("shadow") + (255,), width=max(3, int(u(5))))
    # Blade enters from the cropped upper right and catches the rim.
    blade = [(u(292), u(268)), (u(468), u(78)), (u(498), u(104)), (u(322), u(292))]
    d.polygon(blade, fill=rgb("pearl") + (255,))
    img = hatch_poly(img, blade, rgb("silverDeep") + (60,), step=u(6), angle=42, width=max(1, int(u(1.1))))
    d = ImageDraw.Draw(img, "RGBA")
    d.line([(u(300), u(262)), (u(274), u(292))], fill=mix(rgb("gold"), rgb("ember"), 0.35) + (230,), width=max(3, int(u(4))))
    d.line([(u(286), u(248)), (u(258), u(226))], fill=rgb("ivory") + (200,), width=max(2, int(u(2.4))))
    d.line([(u(312), u(286)), (u(338), u(304))], fill=rgb("ivory") + (160,), width=max(2, int(u(2))))
    # Worn nick on the ring.
    d.polygon([(u(168), u(250)), (u(188), u(238)), (u(196), u(262))], fill=rgb("shadow") + (255,))
    return img


def block_scene(p: Painter, img: Image.Image) -> Image.Image:
    u = p.u
    d = ImageDraw.Draw(img, "RGBA")
    shield = [
        (u(142), u(108)),
        (u(368), u(96)),
        (u(404), u(246)),
        (u(348), u(438)),
        (u(248), u(478)),
        (u(138), u(424)),
        (u(104), u(244)),
    ]
    d.polygon(shield, fill=rgb("silverDeep") + (255,))
    inner = [
        (u(166), u(136)),
        (u(348), u(126)),
        (u(374), u(246)),
        (u(328), u(410)),
        (u(248), u(442)),
        (u(162), u(400)),
        (u(136), u(244)),
    ]
    d.polygon(inner, fill=rgb("silver") + (255,))
    img = hatch_poly(img, inner, rgb("pearl") + (40,), step=u(8), angle=58, width=max(1, int(u(1.1))))
    d = ImageDraw.Draw(img, "RGBA")
    d.line([(u(252), u(142)), (u(244), u(424))], fill=rgb("silverDeep") + (220,), width=max(3, int(u(5))))
    # Impact scar and a bitten rim, not a centered jewel.
    d.polygon([(u(292), u(188)), (u(352), u(172)), (u(338), u(224)), (u(286), u(230))], fill=rgb("shadow") + (255,))
    d.line([(u(286), u(184)), (u(334), u(206))], fill=rgb("ivory") + (150,), width=max(2, int(u(2.6))))
    d.ellipse((u(222), u(248), u(274), u(300)), fill=rgb("silverDeep") + (255,))
    d.ellipse((u(236), u(260), u(258), u(282)), fill=mix(rgb("gold"), rgb("silverDeep"), 0.5) + (255,))
    d.line([(u(150), u(120)), (u(176), u(148))], fill=rgb("pearl") + (140,), width=max(2, int(u(2))))
    return img


def sweep_scene(p: Painter, img: Image.Image) -> Image.Image:
    u = p.u
    d = ImageDraw.Draw(img, "RGBA")
    # Burning wake leaving the right rim.
    d.pieslice((u(60), u(150), u(520), u(520)), 198, 352, fill=mix(rgb("crimsonDeep"), rgb("ember"), 0.32) + (255,))
    d.pieslice((u(108), u(196), u(486), u(486)), 204, 346, fill=rgb("obsidian") + (255,))
    d.arc((u(78), u(164), u(508), u(508)), 200, 348, fill=mix(rgb("ember"), rgb("gold"), 0.28) + (230,), width=max(4, int(u(7))))
    blade_a = [(u(146), u(372)), (u(168), u(348)), (u(392), u(118)), (u(430), u(108)), (u(418), u(146)), (u(186), u(368))]
    blade_b = [(u(148), u(132)), (u(176), u(112)), (u(214), u(128)), (u(424), u(352)), (u(396), u(378)), (u(168), u(156))]
    d.polygon(blade_a, fill=rgb("pearl") + (255,))
    d.polygon(blade_b, fill=rgb("silver") + (255,))
    img = hatch_poly(img, blade_a, rgb("silverDeep") + (55,), step=u(7), angle=46, width=max(1, int(u(1.1))))
    img = hatch_poly(img, blade_b, rgb("silverDeep") + (55,), step=u(7), angle=-40, width=max(1, int(u(1.1))))
    d = ImageDraw.Draw(img, "RGBA")
    d.line([(u(176), u(348)), (u(412), u(124))], fill=rgb("ivory") + (150,), width=max(1, int(u(2))))
    return img


def _wrap(fn):
    def scene(p: Painter, img: Image.Image) -> Image.Image:
        fn(p, ImageDraw.Draw(img, "RGBA"))
        return img
    return scene


def hearthstep_scene(p: Painter, d: ImageDraw.ImageDraw):
    u = p.u
    d.polygon([(u(80), u(400)), (u(430), u(180)), (u(470), u(220)), (u(120), u(450))], fill=mix(rgb("crimsonDeep"), rgb("ember"), 0.35) + (255,))
    for x, y in ((140, 360), (210, 310), (290, 255), (370, 210)):
        d.ellipse((u(x), u(y), u(x + 36), u(y + 18)), fill=rgb("ember") + (230,))
    d.polygon([(u(400), u(170)), (u(470), u(150)), (u(450), u(210))], fill=rgb("gold") + (255,))


def pyre_ring_scene(p: Painter, d: ImageDraw.ImageDraw):
    u = p.u
    d.ellipse((u(110), u(130), u(410), u(430)), outline=mix(rgb("ember"), rgb("crimsonDeep"), 0.3) + (255,), width=max(8, int(u(18))))
    for ang, length in ((-80, 70), (20, 54), (140, 62), (230, 48)):
        rad = math.radians(ang)
        x = u(260) + math.cos(rad) * u(150)
        y = u(280) + math.sin(rad) * u(150)
        d.polygon(
            [(x, y), (x + math.cos(rad) * u(length), y + math.sin(rad) * u(length) - u(18)), (x + u(16), y + u(10))],
            fill=rgb("gold") + (255,),
        )


def ashen_verdict_scene(p: Painter, d: ImageDraw.ImageDraw):
    u = p.u
    d.rectangle((u(120), u(360), u(400), u(430)), outline=rgb("gold") + (255,), width=max(3, int(u(5))))
    d.polygon([(u(250), u(80)), (u(286), u(250)), (u(250), u(230)), (u(214), u(250))], fill=rgb("pearl") + (255,))
    d.rectangle((u(238), u(240), u(262), u(340)), fill=rgb("silver") + (255,))
    d.polygon([(u(180), u(340)), (u(330), u(340)), (u(256), u(400))], fill=mix(rgb("ember"), rgb("crimsonDeep"), 0.25) + (255,))


def volt_dash_scene(p: Painter, d: ImageDraw.ImageDraw):
    u = p.u
    d.polygon([(u(70), u(390)), (u(360), u(150)), (u(410), u(190)), (u(120), u(440))], fill=mix(rgb("sapphireDeep"), rgb("muted"), 0.25) + (255,))
    d.polygon([(u(350), u(140)), (u(480), u(110)), (u(430), u(210))], fill=rgb("pearl") + (255,))
    d.line([(u(150), u(360)), (u(330), u(200))], fill=rgb("ivory") + (160,), width=max(2, int(u(3))))


def static_needle_scene(p: Painter, d: ImageDraw.ImageDraw):
    u = p.u
    d.line([(u(90), u(420)), (u(400), u(120))], fill=rgb("pearl") + (255,), width=max(3, int(u(5))))
    d.polygon([(u(400), u(120)), (u(470), u(80)), (u(430), u(160))], fill=mix(rgb("pearl"), rgb("sapphireDeep"), 0.2) + (255,))
    d.polygon([(u(78), u(400)), (u(120), u(372)), (u(140), u(414)), (u(98), u(442))], fill=rgb("silverDeep") + (255,))


def chain_flash_scene(p: Painter, d: ImageDraw.ImageDraw):
    u = p.u
    nodes = [(150, 300, 28), (270, 180, 36), (400, 290, 24)]
    for x, y, r in nodes:
        d.ellipse((u(x - r), u(y - r), u(x + r), u(y + r)), fill=rgb("silverDeep") + (255,), outline=rgb("pearl") + (255,), width=max(2, int(u(3))))
    d.line([(u(176), u(286)), (u(240), u(200))], fill=rgb("pearl") + (230,), width=max(3, int(u(5))))
    d.line([(u(300), u(196)), (u(378), u(274))], fill=rgb("pearl") + (230,), width=max(3, int(u(5))))


def stormstride_scene(p: Painter, d: ImageDraw.ImageDraw):
    u = p.u
    d.arc((u(90), u(140), u(430), u(400)), 200, 40, fill=rgb("silver") + (220,), width=max(3, int(u(6))))
    d.arc((u(140), u(100), u(390), u(440)), 40, 220, fill=rgb("muted") + (200,), width=max(3, int(u(5))))
    d.polygon([(u(220), u(400)), (u(250), u(250)), (u(230), u(240)), (u(290), u(120)), (u(270), u(250)), (u(310), u(260)), (u(250), u(410))], fill=rgb("pearl") + (255,))


def frost_bolt_scene(p: Painter, d: ImageDraw.ImageDraw):
    u = p.u
    d.polygon([(u(90), u(340)), (u(340), u(140)), (u(400), u(180)), (u(150), u(390))], fill=mix(rgb("pearl"), rgb("sapphireDeep"), 0.25) + (255,))
    d.polygon([(u(340), u(140)), (u(470), u(100)), (u(410), u(200))], fill=rgb("pearl") + (255,))
    d.polygon([(u(120), u(370)), (u(80), u(430)), (u(160), u(400))], fill=rgb("silver") + (255,))


def rime_field_scene(p: Painter, d: ImageDraw.ImageDraw):
    u = p.u
    d.ellipse((u(100), u(120), u(420), u(440)), outline=rgb("silver") + (255,), width=max(3, int(u(6))))
    plates = [(180, 200), (260, 170), (330, 220), (200, 290), (290, 300), (240, 360)]
    for x, y in plates:
        d.polygon(
            [(u(x), u(y - 28)), (u(x + 26), u(y - 8)), (u(x + 18), u(y + 24)), (u(x - 20), u(y + 16)), (u(x - 24), u(y - 10))],
            outline=rgb("pearl") + (230,),
            fill=mix(rgb("sapphireDeep"), rgb("slate"), 0.4) + (255,),
        )


def iceguard_scene(p: Painter, d: ImageDraw.ImageDraw):
    u = p.u
    d.polygon(
        [(u(160), u(140)), (u(350), u(120)), (u(390), u(260)), (u(330), u(430)), (u(180), u(420)), (u(120), u(250))],
        fill=mix(rgb("sapphireDeep"), rgb("slate"), 0.35) + (255,),
        outline=rgb("pearl") + (255,),
    )
    d.line([(u(180), u(230)), (u(340), u(220))], fill=rgb("silver") + (220,), width=max(3, int(u(5))))
    d.line([(u(190), u(290)), (u(320), u(284))], fill=rgb("pearl") + (180,), width=max(2, int(u(3))))


def stillheart_scene(p: Painter, d: ImageDraw.ImageDraw):
    u = p.u
    d.polygon(
        [(u(256), u(400)), (u(140), u(260)), (u(170), u(170)), (u(256), u(220)), (u(340), u(160)), (u(380), u(260))],
        fill=mix(rgb("sapphireDeep"), rgb("pearl"), 0.25) + (255,),
    )
    d.polygon([(u(256), u(300)), (u(230), u(240)), (u(256), u(256)), (u(282), u(236))], fill=rgb("pearl") + (255,))
    d.line([(u(256), u(120)), (u(256), u(160))], fill=rgb("silver") + (200,), width=max(2, int(u(3))))


for _name in (
    "hearthstep",
    "pyre-ring",
    "ashen-verdict",
    "volt-dash",
    "static-needle",
    "chain-flash",
    "stormstride",
    "frost-bolt",
    "rime-field",
    "iceguard",
    "stillheart",
):
    pass


SCENES = {
    "flame": flame_scene,
    "frost": frost_scene,
    "lightning": lightning_scene,
    "basic": basic_scene,
    "dodge": dodge_scene,
    "parry": parry_scene,
    "block": block_scene,
    "sweep": sweep_scene,
    "hearthstep": _wrap(hearthstep_scene),
    "pyre-ring": _wrap(pyre_ring_scene),
    "ashen-verdict": _wrap(ashen_verdict_scene),
    "volt-dash": _wrap(volt_dash_scene),
    "static-needle": _wrap(static_needle_scene),
    "chain-flash": _wrap(chain_flash_scene),
    "stormstride": _wrap(stormstride_scene),
    "frost-bolt": _wrap(frost_bolt_scene),
    "rime-field": _wrap(rime_field_scene),
    "iceguard": _wrap(iceguard_scene),
    "stillheart": _wrap(stillheart_scene),
}


def write_svg(power: str, state: str) -> None:
    svg_dir = ROOT / "svg"
    svg_dir.mkdir(parents=True, exist_ok=True)
    href = f"../png/512/{power}-{state}.png"
    (svg_dir / f"{power}-{state}.svg").write_text(
        f'''<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="512" height="512" viewBox="0 0 512 512" role="img" aria-label="{power} {state}">
  <title>{power} — {state}</title>
  <image width="512" height="512" href="{href}" xlink:href="{href}"/>
</svg>
''',
        encoding="utf-8",
    )


def write_all() -> None:
    from rev4_scenes import SCENES as REV4

    SCENES.clear()
    SCENES.update(REV4)
    OUT_512.mkdir(parents=True, exist_ok=True)
    OUT_256.mkdir(parents=True, exist_ok=True)
    for power in POWERS:
        for state in STATES:
            master = Painter(512, power, state).paint()
            master.save(OUT_512 / f"{power}-{state}.png")
            master.resize((256, 256), Image.Resampling.LANCZOS).save(OUT_256 / f"{power}-{state}.png")
            write_svg(power, state)
    print(f"wrote {len(POWERS) * len(STATES)} masters at 512 and 256, plus SVG wrappers")


if __name__ == "__main__":
    write_all()
