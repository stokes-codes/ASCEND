"""Revision 4 scenes: heavier engraved forms on the revision 2 bezel."""

from __future__ import annotations

import math

from PIL import Image, ImageDraw

from paint_icons import Painter, hatch_poly, mix, rgb


def _shadow(img, pts, dx, dy):
    shifted = [(x + dx, y + dy) for x, y in pts]
    ImageDraw.Draw(img, "RGBA").polygon(shifted, fill=rgb("shadow") + (190,))
    return img


def _plate(img, pts, fill, hatch_col, step, angle):
    ImageDraw.Draw(img, "RGBA").polygon(pts, fill=fill + (255,))
    return hatch_poly(img, pts, hatch_col, step=step, angle=angle, width=1)


def _lit_edge(img, pts, color, width):
    if len(pts) < 2:
        return img
    ImageDraw.Draw(img, "RGBA").line(pts, fill=color, width=width, joint="curve")
    return img


def _shard(d, cx, cy, ang, length, width, fill):
    rad = math.radians(ang)
    px, py = math.cos(rad), math.sin(rad)
    nx, ny = -py, px
    tip = (cx + px * length, cy + py * length)
    left = (cx + nx * width, cy + ny * width)
    right = (cx - nx * width, cy - ny * width)
    d.polygon([left, tip, right], fill=fill)


def basic_scene(p: Painter, img: Image.Image) -> Image.Image:
    u = p.u
    d = ImageDraw.Draw(img, "RGBA")
    # Bold slash crescent so the cut reads even at 48 px.
    d.pieslice((u(48), u(36), u(530), u(518)), 196, 332, fill=mix(rgb("silver"), rgb("obsidian"), 0.42) + (230,))
    d.pieslice((u(108), u(96), u(478), u(466)), 206, 322, fill=rgb("obsidian") + (255,))
    d.arc((u(64), u(52), u(516), u(504)), 198, 330, fill=rgb("ivory") + (210,), width=max(6, int(u(12))))
    d.arc((u(88), u(76), u(494), u(482)), 206, 322, fill=rgb("pearl") + (120,), width=max(3, int(u(5))))

    shade = [
        (u(168), u(418)),
        (u(228), u(368)),
        (u(418), u(128)),
        (u(492), u(72)),
        (u(468), u(156)),
        (u(248), u(412)),
        (u(204), u(452)),
    ]
    lit = [
        (u(132), u(386)),
        (u(188), u(332)),
        (u(404), u(96)),
        (u(456), u(68)),
        (u(418), u(128)),
        (u(228), u(368)),
        (u(168), u(418)),
    ]
    img = _shadow(img, shade, u(10), u(12))
    img = _plate(img, shade, rgb("silverDeep"), rgb("shadow") + (80,), u(7), 48)
    img = _plate(img, lit, rgb("silver"), rgb("silverDeep") + (70,), u(7), 42)
    d = ImageDraw.Draw(img, "RGBA")
    fuller = [(u(176), u(368)), (u(214), u(332)), (u(416), u(112)), (u(442), u(136)), (u(214), u(356))]
    d.polygon(fuller, fill=mix(rgb("pearl"), rgb("silver"), 0.2) + (245,))
    d.line([(u(196), u(348)), (u(448), u(92))], fill=rgb("ivory") + (220,), width=max(3, int(u(4))))
    d.line([(u(168), u(418)), (u(468), u(156))], fill=rgb("shadow") + (170,), width=max(3, int(u(4))))

    # Long crossguard, clearly across the blade.
    guard = [
        (u(52), u(356)),
        (u(118), u(286)),
        (u(168), u(318)),
        (u(228), u(356)),
        (u(176), u(416)),
        (u(112), u(444)),
        (u(58), u(412)),
    ]
    img = _shadow(img, guard, u(6), u(8))
    img = _plate(img, guard, rgb("silverDeep"), rgb("silver") + (70,), u(6), 16)
    d = ImageDraw.Draw(img, "RGBA")
    d.line([(u(72), u(360)), (u(140), u(304))], fill=rgb("pearl") + (190,), width=max(3, int(u(4))))
    grip = [(u(68), u(408)), (u(142), u(376)), (u(182), u(456)), (u(104), u(488))]
    d.polygon(grip, fill=mix(rgb("crimsonDeep"), rgb("shadow"), 0.18) + (255,))
    for i in range(5):
        y = u(414 + i * 12)
        d.line([(u(88), y), (u(158), y - u(14))], fill=rgb("muted") + (170,), width=max(2, int(u(2))))
    d.ellipse((u(84), u(460), u(152), u(512)), fill=mix(rgb("gold"), rgb("silverDeep"), 0.42) + (255,))
    d.ellipse((u(102), u(474), u(130), u(498)), fill=rgb("silver") + (190,))
    d.polygon([(u(468), u(84)), (u(508), u(58)), (u(486), u(118))], fill=rgb("pearl") + (230,))
    d.polygon([(u(392), u(168)), (u(428), u(142)), (u(412), u(188))], fill=rgb("silver") + (210,))
    d.polygon([(u(332), u(236)), (u(364), u(214)), (u(350), u(256))], fill=rgb("ivory") + (180,))
    return img


def parry_scene(p: Painter, img: Image.Image) -> Image.Image:
    u = p.u
    d = ImageDraw.Draw(img, "RGBA")
    # Thick ward ring, worn and slightly off-center.
    d.ellipse((u(96), u(168), u(368), u(448)), fill=rgb("shadow") + (170,))
    d.ellipse((u(84), u(150), u(356), u(430)), fill=rgb("silverDeep") + (255,))
    d.ellipse((u(108), u(174), u(332), u(406)), fill=rgb("silver") + (255,))
    d.ellipse((u(156), u(222), u(284), u(358)), fill=rgb("obsidian") + (255,))
    d.arc((u(108), u(174), u(332), u(406)), 198, 338, fill=rgb("pearl") + (210,), width=max(4, int(u(6))))
    d.arc((u(84), u(150), u(356), u(430)), 20, 110, fill=rgb("shadow") + (180,), width=max(3, int(u(5))))
    d.polygon([(u(128), u(248)), (u(158), u(226)), (u(170), u(262)), (u(142), u(276))], fill=rgb("shadow") + (255,))
    d.polygon([(u(300), u(360)), (u(328), u(348)), (u(318), u(382))], fill=rgb("silverDeep") + (255,))

    blade_shade = [(u(286), u(292)), (u(322), u(258)), (u(486), u(86)), (u(512), u(118)), (u(348), u(292)), (u(312), u(318))]
    blade_lit = [(u(268), u(274)), (u(304), u(238)), (u(478), u(72)), (u(504), u(98)), (u(322), u(258)), (u(286), u(292))]
    img = _shadow(img, blade_shade, u(8), u(9))
    img = _plate(img, blade_shade, rgb("silverDeep"), rgb("shadow") + (70,), u(6), 40)
    img = _plate(img, blade_lit, rgb("pearl"), rgb("silverDeep") + (55,), u(6), 38)
    d = ImageDraw.Draw(img, "RGBA")
    d.line([(u(304), u(238)), (u(492), u(86))], fill=rgb("ivory") + (200,), width=max(2, int(u(3))))

    # Spark burst at the catch: chunky shards that still read at 48 px.
    cx, cy = u(304), u(258)
    sparks = (
        (-58, 108, 16, rgb("ivory")),
        (-22, 92, 15, mix(rgb("gold"), rgb("ivory"), 0.4)),
        (14, 118, 17, rgb("pearl")),
        (46, 84, 14, mix(rgb("gold"), rgb("ember"), 0.35)),
        (186, 72, 13, rgb("silver")),
        (228, 64, 12, rgb("pearl")),
        (92, 70, 13, rgb("ivory")),
        (-96, 78, 12, mix(rgb("gold"), rgb("ivory"), 0.3)),
    )
    for ang, length, width, col in sparks:
        _shard(d, cx, cy, ang, u(length), u(width), col + (240,))
    d.polygon([(u(286), u(240)), (u(322), u(214)), (u(314), u(274))], fill=rgb("ivory") + (245,))
    d.polygon([(u(268), u(268)), (u(248), u(292)), (u(286), u(286))], fill=mix(rgb("gold"), rgb("ivory"), 0.35) + (220,))
    return img


def static_needle_scene(p: Painter, img: Image.Image) -> Image.Image:
    u = p.u
    d = ImageDraw.Draw(img, "RGBA")
    # Round static halo first, so the 48 px read is a circle plus an upright line.
    d.ellipse((u(78), u(118), u(442), u(482)), fill=rgb("shadow") + (150,))
    d.ellipse((u(92), u(132), u(428), u(468)), outline=mix(rgb("silver"), rgb("sapphireDeep"), 0.22) + (255,), width=max(10, int(u(18))))
    d.ellipse((u(118), u(158), u(402), u(442)), outline=rgb("pearl") + (170,), width=max(3, int(u(5))))
    d.arc((u(92), u(132), u(428), u(468)), 200, 330, fill=rgb("ivory") + (210,), width=max(4, int(u(6))))

    shade = [
        (u(268), u(456)),
        (u(292), u(448)),
        (u(286), u(168)),
        (u(268), u(148)),
        (u(250), u(176)),
        (u(244), u(448)),
    ]
    lit = [
        (u(228), u(448)),
        (u(256), u(440)),
        (u(262), u(156)),
        (u(248), u(78)),
        (u(232), u(156)),
        (u(220), u(440)),
    ]
    img = _shadow(img, shade, u(6), u(8))
    img = _plate(img, shade, mix(rgb("silverDeep"), rgb("sapphireDeep"), 0.3), rgb("shadow") + (70,), u(6), 84)
    img = _plate(img, lit, mix(rgb("pearl"), rgb("sapphireDeep"), 0.12), rgb("sapphireDeep") + (50,), u(6), 86)
    d = ImageDraw.Draw(img, "RGBA")
    d.line([(u(232), u(156)), (u(224), u(436))], fill=rgb("ivory") + (210,), width=max(2, int(u(3))))
    d.polygon([(u(248), u(78)), (u(236), u(36)), (u(262), u(36)), (u(268), u(92))], fill=rgb("ivory") + (255,))
    grip = [(u(206), u(430)), (u(292), u(424)), (u(298), u(468)), (u(200), u(474))]
    img = _plate(img, grip, rgb("silverDeep"), rgb("silver") + (70,), u(5), 6)
    d = ImageDraw.Draw(img, "RGBA")
    d.ellipse((u(222), u(456), u(278), u(508)), fill=mix(rgb("silver"), rgb("sapphireDeep"), 0.22) + (255,))

    sparks = (
        (168, 196, 16),
        (352, 188, 15),
        (392, 300, 14),
        (148, 312, 15),
        (196, 412, 13),
        (340, 404, 14),
        (256, 148, 12),
    )
    for x, y, s in sparks:
        d.polygon(
            [(u(x), u(y - s)), (u(x + s * 0.7), u(y)), (u(x), u(y + s)), (u(x - s * 0.7), u(y))],
            fill=rgb("ivory") + (235,),
        )
    return img


def volt_dash_scene(p: Painter, img: Image.Image) -> Image.Image:
    u = p.u
    d = ImageDraw.Draw(img, "RGBA")
    # Afterimage streaks behind the dash.
    for pts, col in (
        ([(u(36), u(292)), (u(132), u(228)), (u(116), u(268)), (u(44), u(328))], rgb("silverDeep")),
        ([(u(48), u(356)), (u(156), u(284)), (u(138), u(324)), (u(56), u(392))], rgb("muted")),
        ([(u(64), u(420)), (u(176), u(348)), (u(156), u(388)), (u(72), u(456))], rgb("silver")),
    ):
        d.polygon(pts, fill=col + (220,))

    # Wide travel bolt with a readable zigzag silhouette.
    trail = [
        (u(52), u(408)),
        (u(168), u(324)),
        (u(112), u(292)),
        (u(236), u(220)),
        (u(180), u(188)),
        (u(316), u(112)),
        (u(268), u(80)),
        (u(392), u(36)),
        (u(448), u(96)),
        (u(348), u(140)),
        (u(396), u(176)),
        (u(268), u(248)),
        (u(316), u(284)),
        (u(188), u(356)),
        (u(236), u(392)),
        (u(108), u(456)),
    ]
    img = _shadow(img, trail, u(8), u(10))
    img = _plate(img, trail, mix(rgb("sapphireDeep"), rgb("muted"), 0.18), rgb("silver") + (50,), u(8), 36)
    d = ImageDraw.Draw(img, "RGBA")
    d.polygon(
        [
            (u(148), u(348)),
            (u(220), u(292)),
            (u(176), u(260)),
            (u(268), u(204)),
            (u(228), u(172)),
            (u(332), u(112)),
            (u(368), u(140)),
            (u(292), u(188)),
            (u(328), u(220)),
            (u(220), u(276)),
            (u(256), u(308)),
            (u(168), u(364)),
        ],
        fill=mix(rgb("pearl"), rgb("sapphireDeep"), 0.16) + (235,),
    )
    head = [(u(348), u(56)), (u(500), u(28)), (u(516), u(100)), (u(444), u(156)), (u(384), u(120))]
    img = _shadow(img, head, u(6), u(7))
    d = ImageDraw.Draw(img, "RGBA")
    d.polygon(head, fill=rgb("ivory") + (255,))
    d.polygon([(u(400), u(72)), (u(484), u(52)), (u(456), u(108))], fill=rgb("pearl") + (210,))
    d.polygon([(u(80), u(268)), (u(144), u(232)), (u(124), u(272))], fill=rgb("pearl") + (210,))
    d.polygon([(u(100), u(460)), (u(172), u(428)), (u(148), u(468))], fill=rgb("silver") + (210,))
    return img


def frost_bolt_scene(p: Painter, img: Image.Image) -> Image.Image:
    u = p.u
    ice = mix(rgb("pearl"), rgb("sapphireDeep"), 0.34)
    deep = mix(rgb("sapphireDeep"), rgb("slate"), 0.18)
    d = ImageDraw.Draw(img, "RGBA")
    # Frost trail stays behind the arrowhead and lower than the body.
    trail = [
        [(u(36), u(292)), (u(92), u(268)), (u(108), u(304)), (u(52), u(328))],
        [(u(48), u(348)), (u(118), u(328)), (u(132), u(364)), (u(60), u(384))],
        [(u(72), u(248)), (u(128), u(232)), (u(140), u(262)), (u(84), u(278))],
    ]
    for pts in trail:
        d.polygon(pts, fill=mix(rgb("sapphireDeep"), rgb("pearl"), 0.28) + (220,))

    shade = [
        (u(108), u(312)),
        (u(176), u(292)),
        (u(292), u(284)),
        (u(318), u(304)),
        (u(292), u(344)),
        (u(176), u(356)),
        (u(112), u(344)),
    ]
    lit = [
        (u(100), u(276)),
        (u(176), u(252)),
        (u(300), u(244)),
        (u(322), u(268)),
        (u(292), u(284)),
        (u(176), u(292)),
        (u(108), u(312)),
    ]
    img = _shadow(img, shade, u(8), u(9))
    img = _plate(img, shade, deep, rgb("shadow") + (70,), u(7), 8)
    img = _plate(img, lit, ice, rgb("sapphireDeep") + (55,), u(7), 4)
    d = ImageDraw.Draw(img, "RGBA")
    d.polygon([(u(176), u(252)), (u(300), u(244)), (u(292), u(268)), (u(176), u(276))], fill=rgb("pearl") + (200,))

    # Chunky low-angle arrowhead, clearly wider than the shaft.
    head_shade = [
        (u(300), u(300)),
        (u(372), u(292)),
        (u(508), u(318)),
        (u(456), u(372)),
        (u(348), u(368)),
        (u(292), u(336)),
    ]
    head_lit = [
        (u(292), u(248)),
        (u(368), u(196)),
        (u(508), u(292)),
        (u(508), u(318)),
        (u(372), u(292)),
        (u(300), u(300)),
    ]
    img = _shadow(img, head_shade, u(6), u(7))
    img = _plate(img, head_shade, mix(rgb("sapphireDeep"), rgb("pearl"), 0.16), rgb("shadow") + (60,), u(6), 18)
    img = _plate(img, head_lit, mix(rgb("pearl"), rgb("sapphireDeep"), 0.18), rgb("sapphireDeep") + (45,), u(6), 12)
    d = ImageDraw.Draw(img, "RGBA")
    d.polygon([(u(368), u(196)), (u(508), u(292)), (u(456), u(300)), (u(392), u(228))], fill=rgb("ivory") + (230,))
    d.line([(u(320), u(236)), (u(448), u(268))], fill=rgb("pearl") + (190,), width=max(2, int(u(3))))
    d.polygon([(u(148), u(300)), (u(196), u(286)), (u(188), u(322))], fill=rgb("pearl") + (180,))
    d.polygon([(u(56), u(400)), (u(28), u(444)), (u(96), u(424))], fill=ice + (210,))
    d.polygon([(u(132), u(392)), (u(108), u(436)), (u(168), u(416))], fill=mix(rgb("pearl"), rgb("sapphireDeep"), 0.4) + (200,))
    return img


def hearthstep_scene(p: Painter, img: Image.Image) -> Image.Image:
    u = p.u
    d = ImageDraw.Draw(img, "RGBA")
    # Two ember prints trail the step. The boot is the dominant mass.
    prints = (
        [(u(52), u(404)), (u(86), u(378)), (u(128), u(390)), (u(136), u(418)), (u(100), u(440)), (u(58), u(430))],
        [(u(108), u(448)), (u(150), u(420)), (u(198), u(434)), (u(206), u(464)), (u(164), u(488)), (u(116), u(476))],
    )
    for pts in prints:
        img = _shadow(img, pts, u(3), u(4))
        ImageDraw.Draw(img, "RGBA").polygon(pts, fill=mix(rgb("ember"), rgb("gold"), 0.18) + (245,))
        ImageDraw.Draw(img, "RGBA").line(pts[:3], fill=rgb("ivory") + (180,), width=max(2, int(u(3))))

    shade = [
        (u(214), u(196)),
        (u(292), u(176)),
        (u(318), u(236)),
        (u(300), u(286)),
        (u(348), u(312)),
        (u(430), u(328)),
        (u(468), u(364)),
        (u(452), u(404)),
        (u(392), u(424)),
        (u(236), u(436)),
        (u(176), u(408)),
        (u(168), u(352)),
        (u(196), u(292)),
        (u(188), u(236)),
    ]
    lit = [
        (u(176), u(176)),
        (u(262), u(152)),
        (u(292), u(214)),
        (u(274), u(268)),
        (u(322), u(292)),
        (u(408), u(304)),
        (u(448), u(340)),
        (u(430), u(376)),
        (u(368), u(396)),
        (u(214), u(408)),
        (u(156), u(380)),
        (u(148), u(328)),
        (u(176), u(268)),
        (u(164), u(216)),
    ]
    img = _shadow(img, shade, u(8), u(10))
    img = _plate(img, shade, rgb("silverDeep"), rgb("shadow") + (70,), u(7), 28)
    img = _plate(img, lit, rgb("silver"), rgb("silverDeep") + (55,), u(7), 22)
    d = ImageDraw.Draw(img, "RGBA")
    d.line([(u(176), u(176)), (u(262), u(152)), (u(292), u(214))], fill=rgb("ivory") + (220,), width=max(3, int(u(5))))
    d.line([(u(164), u(216)), (u(176), u(268)), (u(148), u(328))], fill=rgb("pearl") + (180,), width=max(3, int(u(4))))
    # Ember sole with a clear light edge, so the boot holds at 48 px.
    sole = [
        (u(156), u(380)),
        (u(214), u(408)),
        (u(368), u(396)),
        (u(430), u(376)),
        (u(448), u(400)),
        (u(392), u(428)),
        (u(220), u(444)),
        (u(148), u(412)),
    ]
    d.polygon(sole, fill=mix(rgb("ember"), rgb("crimsonDeep"), 0.16) + (255,))
    d.line([(u(168), u(392)), (u(230), u(420)), (u(380), u(408)), (u(436), u(388))], fill=rgb("gold") + (230,), width=max(3, int(u(5))))
    d.line([(u(176), u(384)), (u(236), u(408))], fill=rgb("ivory") + (200,), width=max(2, int(u(3))))
    d.polygon([(u(292), u(214)), (u(318), u(236)), (u(300), u(286)), (u(274), u(268))], fill=mix(rgb("ember"), rgb("gold"), 0.25) + (220,))
    d.polygon([(u(448), u(340)), (u(484), u(328)), (u(468), u(364))], fill=rgb("gold") + (210,))
    return img


def chain_flash_scene(p: Painter, img: Image.Image) -> Image.Image:
    u = p.u
    d = ImageDraw.Draw(img, "RGBA")
    hops = [
        [
            (u(156), u(328)),
            (u(188), u(268)),
            (u(156), u(244)),
            (u(208), u(196)),
            (u(176), u(176)),
            (u(228), u(140)),
        ],
        [
            (u(292), u(148)),
            (u(336), u(196)),
            (u(304), u(228)),
            (u(360), u(268)),
            (u(332), u(292)),
            (u(384), u(324)),
        ],
    ]
    for pts in hops:
        d.line(pts, fill=rgb("pearl") + (245,), width=max(10, int(u(18))), joint="curve")
        d.line(pts, fill=rgb("ivory") + (180,), width=max(4, int(u(7))), joint="curve")

    links = [(132, 348, 92, 64), (256, 148, 108, 74), (404, 332, 88, 60)]
    for x, y, w, h in links:
        d.ellipse((u(x - w / 2 + 8), u(y - h / 2 + 10), u(x + w / 2 + 8), u(y + h / 2 + 10)), fill=rgb("shadow") + (180,))
        d.ellipse((u(x - w / 2), u(y - h / 2), u(x + w / 2), u(y + h / 2)), fill=rgb("silverDeep") + (255,))
        d.ellipse((u(x - w / 2 + 10), u(y - h / 2 + 10), u(x + w / 2 - 10), u(y + h / 2 - 10)), fill=rgb("silver") + (255,))
        d.ellipse((u(x - w / 2 + 24), u(y - h / 2 + 18), u(x + w / 2 - 24), u(y + h / 2 - 18)), fill=rgb("obsidian") + (255,))
        d.arc((u(x - w / 2 + 8), u(y - h / 2 + 8), u(x + w / 2 - 8), u(y + h / 2 - 8)), 200, 340, fill=rgb("pearl") + (210,), width=max(3, int(u(4))))
    d.polygon([(u(228), u(140)), (u(256), u(112)), (u(248), u(164))], fill=rgb("ivory") + (235,))
    d.polygon([(u(384), u(324)), (u(420), u(300)), (u(404), u(348))], fill=rgb("pearl") + (225,))
    d.polygon([(u(156), u(328)), (u(132), u(300)), (u(168), u(312))], fill=rgb("ivory") + (210,))
    return img


def flame_scene(p: Painter, img: Image.Image) -> Image.Image:
    u = p.u
    bowl = [(u(118), u(384)), (u(394), u(364)), (u(370), u(468)), (u(138), u(482))]
    img = _shadow(img, bowl, u(6), u(8))
    img = _plate(img, bowl, rgb("silverDeep"), rgb("silver") + (80,), u(7), 22)
    d = ImageDraw.Draw(img, "RGBA")
    d.polygon([(u(148), u(398)), (u(364), u(382)), (u(350), u(434)), (u(164), u(448))], fill=rgb("shadow") + (255,))
    d.line([(u(132), u(392)), (u(372), u(372))], fill=rgb("pearl") + (140,), width=max(2, int(u(3))))
    outer = [
        (u(176), u(412)), (u(142), u(308)), (u(194), u(246)), (u(166), u(168)),
        (u(226), u(216)), (u(244), u(132)), (u(224), u(68)), (u(292), u(152)),
        (u(320), u(88)), (u(304), u(42)), (u(360), u(136)), (u(408), u(92)),
        (u(376), u(186)), (u(428), u(228)), (u(376), u(302)), (u(408), u(364)), (u(332), u(416)),
    ]
    mid = [
        (u(204), u(408)), (u(182), u(312)), (u(230), u(258)), (u(210), u(190)),
        (u(262), u(232)), (u(278), u(154)), (u(266), u(104)), (u(320), u(182)),
        (u(350), u(144)), (u(332), u(218)), (u(372), u(268)), (u(338), u(344)), (u(300), u(408)),
    ]
    core = [
        (u(230), u(404)), (u(216), u(324)), (u(254), u(276)), (u(244), u(214)),
        (u(282), u(252)), (u(296), u(190)), (u(286), u(148)), (u(324), u(216)),
        (u(304), u(300)), (u(274), u(404)),
    ]
    img = _shadow(img, outer, u(6), u(8))
    d = ImageDraw.Draw(img, "RGBA")
    d.polygon(outer, fill=mix(rgb("crimsonDeep"), rgb("ember"), 0.32) + (255,))
    img = hatch_poly(img, outer, rgb("shadow") + (60,), step=u(7), angle=64, width=1)
    d = ImageDraw.Draw(img, "RGBA")
    d.polygon(mid, fill=mix(rgb("ember"), rgb("crimsonDeep"), 0.12) + (255,))
    d.polygon(core, fill=mix(rgb("gold"), rgb("ember"), 0.3) + (255,))
    d.line([(u(300), u(156)), (u(286), u(92)), (u(320), u(146))], fill=rgb("ivory") + (180,), width=max(2, int(u(3))))
    d.polygon([(u(146), u(196)), (u(132), u(168)), (u(164), u(184))], fill=rgb("ember") + (220,))
    d.polygon([(u(416), u(164)), (u(438), u(144)), (u(428), u(182))], fill=rgb("gold") + (200,))
    d.polygon([(u(168), u(268)), (u(148), u(248)), (u(176), u(252))], fill=mix(rgb("ember"), rgb("gold"), 0.3) + (200,))
    return img


def frost_scene(p: Painter, img: Image.Image) -> Image.Image:
    u = p.u
    slab = [(u(68), u(336)), (u(256), u(278)), (u(312), u(452)), (u(88), u(478))]
    img = _shadow(img, slab, u(6), u(8))
    img = _plate(img, slab, rgb("slate"), rgb("silverDeep") + (90,), u(7), 50)
    ice = mix(rgb("pearl"), rgb("sapphireDeep"), 0.28)
    shade = mix(rgb("sapphireDeep"), rgb("shadow"), 0.12)
    shards = [
        [(u(188), u(142)), (u(252), u(246)), (u(228), u(418)), (u(168), u(268)), (u(158), u(190))],
        [(u(272), u(72)), (u(352), u(206)), (u(322), u(430)), (u(246), u(228)), (u(238), u(142))],
        [(u(348), u(160)), (u(468), u(224)), (u(484), u(306)), (u(396), u(372)), (u(322), u(268))],
    ]
    for i, pts in enumerate(shards):
        img = _shadow(img, pts, u(7), u(8))
        img = _plate(img, pts, shade if i == 2 else ice, rgb("sapphireDeep") + (55,), u(6), 68 + i * 6)
        d = ImageDraw.Draw(img, "RGBA")
        d.line([pts[0], pts[1]], fill=rgb("pearl") + (210,), width=max(2, int(u(3))))
        d.line([pts[1], pts[2]], fill=rgb("shadow") + (120,), width=max(2, int(u(3))))
    d = ImageDraw.Draw(img, "RGBA")
    d.polygon([(u(136), u(300)), (u(108), u(262)), (u(156), u(274))], fill=ice + (230,))
    d.polygon([(u(436), u(312)), (u(490), u(332)), (u(452), u(356))], fill=ice + (200,))
    d.polygon([(u(214), u(168)), (u(196), u(128)), (u(236), u(156))], fill=rgb("pearl") + (200,))
    return img


def _ribbon(points, half):
    """Closed polygon around a jagged centerline. half may be one width or one per point."""
    left = []
    right = []
    count = len(points)
    for i, (x, y) in enumerate(points):
        if i == 0:
            dx, dy = points[1][0] - x, points[1][1] - y
        elif i == count - 1:
            dx, dy = x - points[i - 1][0], y - points[i - 1][1]
        else:
            dx = points[i + 1][0] - points[i - 1][0]
            dy = points[i + 1][1] - points[i - 1][1]
        length = math.hypot(dx, dy) or 1.0
        nx, ny = -dy / length, dx / length
        width = half[i] if isinstance(half, (list, tuple)) else half
        left.append((x + nx * width, y + ny * width))
        right.append((x - nx * width, y - ny * width))
    return left + right[::-1]


def lightning_scene(p: Painter, img: Image.Image) -> Image.Image:
    u = p.u
    # Classic upright zigzag, two thinner forks, bright strike. Not a dash, needle, ring, or arrow.
    violet = mix(rgb("pearl"), rgb("locked"), 0.28)
    core = mix(rgb("ivory"), rgb("locked"), 0.12)
    shade_col = mix(rgb("silverDeep"), rgb("sapphireDeep"), 0.42)

    main = [
        (u(292), u(52)),
        (u(338), u(112)),
        (u(236), u(168)),
        (u(318), u(236)),
        (u(214), u(300)),
        (u(286), u(352)),
        (u(248), u(404)),
    ]
    widths = [u(28), u(26), u(24), u(22), u(18), u(14), u(5)]
    bolt = _ribbon(main, widths)
    lit = _ribbon(
        [(x - u(8), y - u(6)) for x, y in main],
        [w * 0.62 for w in widths],
    )
    img = _shadow(img, bolt, u(7), u(9))
    img = _plate(img, bolt, shade_col, rgb("shadow") + (80,), u(7), 62)
    img = _plate(img, lit, violet, rgb("sapphireDeep") + (50,), u(6), 48)

    fork_a = _ribbon(
        [(u(236), u(168)), (u(168), u(194)), (u(118), u(246))],
        [u(11), u(8), u(3)],
    )
    fork_b = _ribbon(
        [(u(318), u(236)), (u(378), u(258)), (u(424), u(308))],
        [u(10), u(7), u(3)],
    )
    img = _shadow(img, fork_a, u(4), u(5))
    img = _shadow(img, fork_b, u(4), u(5))
    img = _plate(img, fork_a, mix(violet, rgb("silver"), 0.25), rgb("shadow") + (60,), u(5), 40)
    img = _plate(img, fork_b, mix(core, rgb("silver"), 0.15), rgb("sapphireDeep") + (40,), u(5), 28)

    d = ImageDraw.Draw(img, "RGBA")
    d.line([(u(286), u(64)), (u(326), u(112)), (u(232), u(164))], fill=rgb("ivory") + (220,), width=max(3, int(u(4))))
    d.line([(u(300), u(224)), (u(214), u(292))], fill=core + (180,), width=max(2, int(u(3))))

    # Bright impact inside the well, large enough to hold at 48 px.
    tip_x, tip_y = u(248), u(408)
    d.polygon(
        [
            (tip_x, tip_y - u(26)),
            (tip_x + u(24), tip_y),
            (tip_x, tip_y + u(22)),
            (tip_x - u(24), tip_y),
        ],
        fill=rgb("ivory") + (245,),
    )
    d.polygon(
        [
            (tip_x, tip_y - u(12)),
            (tip_x + u(11), tip_y),
            (tip_x, tip_y + u(12)),
            (tip_x - u(11), tip_y),
        ],
        fill=rgb("pearl") + (255,),
    )
    d.polygon([(u(214), u(418)), (u(176), u(432)), (u(228), u(428))], fill=violet + (230,))
    d.polygon([(u(282), u(418)), (u(324), u(434)), (u(270), u(428))], fill=rgb("pearl") + (220,))
    return img


def dodge_scene(p: Painter, img: Image.Image) -> Image.Image:
    u = p.u
    # Cloak cropped on the left; motion cuts and the leading shoulder carry the dash.
    cloak = [
        (u(28), u(468)),
        (u(40), u(300)),
        (u(72), u(196)),
        (u(120), u(140)),
        (u(176), u(116)),
        (u(220), u(156)),
        (u(196), u(220)),
        (u(228), u(284)),
        (u(204), u(360)),
        (u(236), u(448)),
        (u(168), u(492)),
        (u(56), u(488)),
    ]
    img = _shadow(img, cloak, u(8), u(10))
    img = _plate(img, cloak, rgb("slate"), rgb("muted") + (85,), u(7), 64)
    d = ImageDraw.Draw(img, "RGBA")
    d.polygon(
        [(u(56), u(292)), (u(96), u(188)), (u(148), u(148)), (u(132), u(228)), (u(88), u(340)), (u(48), u(420))],
        fill=mix(rgb("muted"), rgb("slate"), 0.25) + (160,),
    )
    d.line([(u(140), u(220)), (u(108), u(448))], fill=rgb("shadow") + (150,), width=max(3, int(u(4))))
    d.line([(u(176), u(248)), (u(156), u(460))], fill=rgb("muted") + (110,), width=max(2, int(u(3))))

    hood = [
        (u(112), u(196)),
        (u(128), u(128)),
        (u(168), u(72)),
        (u(204), u(56)),
        (u(236), u(96)),
        (u(248), u(148)),
        (u(228), u(196)),
        (u(176), u(220)),
        (u(128), u(212)),
    ]
    img = _shadow(img, hood, u(5), u(6))
    img = _plate(img, hood, rgb("silverDeep"), rgb("silver") + (70,), u(5), 28)
    d = ImageDraw.Draw(img, "RGBA")
    # Face is a side opening toward the dash, not a hole through the hood.
    d.polygon(
        [(u(196), u(112)), (u(228), u(128)), (u(232), u(168)), (u(204), u(184)), (u(188), u(148))],
        fill=rgb("shadow") + (245,),
    )
    d.line([(u(168), u(80)), (u(204), u(60))], fill=rgb("pearl") + (190,), width=max(2, int(u(3))))
    d.line([(u(132), u(140)), (u(168), u(84))], fill=rgb("pearl") + (140,), width=max(2, int(u(3))))

    cuts = [
        [(u(188), u(236)), (u(236), u(204)), (u(392), u(132)), (u(356), u(176))],
        [(u(196), u(312)), (u(252), u(272)), (u(456), u(176)), (u(416), u(224))],
        [(u(180), u(384)), (u(236), u(344)), (u(424), u(260)), (u(384), u(308))],
    ]
    cols = [rgb("silverDeep"), rgb("silver"), rgb("pearl")]
    for pts, col in zip(cuts, cols):
        img = _shadow(img, pts, u(4), u(5))
        ImageDraw.Draw(img, "RGBA").polygon(pts, fill=col + (240,))

    shoulder = [
        (u(248), u(188)),
        (u(332), u(148)),
        (u(428), u(140)),
        (u(484), u(188)),
        (u(456), u(244)),
        (u(348), u(268)),
        (u(268), u(244)),
    ]
    img = _shadow(img, shoulder, u(6), u(7))
    img = _plate(img, shoulder, rgb("ivory"), rgb("silver") + (40,), u(6), 20)
    d = ImageDraw.Draw(img, "RGBA")
    d.line([(u(276), u(196)), (u(440), u(160))], fill=rgb("pearl") + (200,), width=max(2, int(u(3))))
    d.polygon([(u(456), u(168)), (u(512), u(140)), (u(488), u(204))], fill=rgb("pearl") + (220,))
    d.polygon([(u(220), u(448)), (u(276), u(416)), (u(248), u(472))], fill=rgb("muted") + (210,))
    d.polygon([(u(48), u(460)), (u(24), u(496)), (u(96), u(480))], fill=rgb("silverDeep") + (200,))
    return img


def block_scene(p: Painter, img: Image.Image) -> Image.Image:
    u = p.u
    shield = [
        (u(124), u(88)), (u(388), u(74)), (u(432), u(246)), (u(366), u(458)),
        (u(246), u(500)), (u(118), u(442)), (u(82), u(244)),
    ]
    img = _shadow(img, shield, u(9), u(11))
    img = _plate(img, shield, rgb("silverDeep"), rgb("silver") + (50,), u(8), 50)
    inner = [
        (u(154), u(122)), (u(362), u(110)), (u(396), u(246)), (u(340), u(424)),
        (u(246), u(458)), (u(148), u(412)), (u(118), u(244)),
    ]
    img = _plate(img, inner, rgb("silver"), rgb("pearl") + (40,), u(8), 58)
    d = ImageDraw.Draw(img, "RGBA")
    d.line([(u(154), u(122)), (u(362), u(110))], fill=rgb("pearl") + (160,), width=max(2, int(u(3))))
    d.line([(u(252), u(132)), (u(240), u(440))], fill=rgb("silverDeep") + (230,), width=max(5, int(u(8))))
    d.polygon([(u(292), u(176)), (u(372), u(154)), (u(352), u(226)), (u(284), u(234))], fill=rgb("shadow") + (255,))
    d.line([(u(286), u(172)), (u(346), u(204))], fill=rgb("ivory") + (160,), width=max(2, int(u(3))))
    d.ellipse((u(210), u(242), u(286), u(318)), fill=rgb("silverDeep") + (255,))
    d.ellipse((u(230), u(260), u(266), u(296)), fill=mix(rgb("gold"), rgb("silverDeep"), 0.48) + (255,))
    d.polygon([(u(142), u(114)), (u(176), u(98)), (u(166), u(146))], fill=rgb("pearl") + (180,))
    d.polygon([(u(368), u(128)), (u(404), u(148)), (u(372), u(168))], fill=rgb("shadow") + (200,))
    return img


def sweep_scene(p: Painter, img: Image.Image) -> Image.Image:
    u = p.u
    d = ImageDraw.Draw(img, "RGBA")
    d.pieslice((u(36), u(128), u(540), u(540)), 194, 356, fill=mix(rgb("crimsonDeep"), rgb("ember"), 0.32) + (255,))
    d.pieslice((u(92), u(184), u(500), u(500)), 202, 348, fill=rgb("obsidian") + (255,))
    d.arc((u(56), u(144), u(526), u(526)), 196, 352, fill=mix(rgb("ember"), rgb("gold"), 0.25) + (240,), width=max(6, int(u(12))))
    blade_a = [(u(118), u(392)), (u(158), u(352)), (u(408), u(88)), (u(464), u(78)), (u(442), u(142)), (u(176), u(384))]
    blade_b = [(u(122), u(112)), (u(172), u(82)), (u(226), u(112)), (u(452), u(368)), (u(408), u(410)), (u(148), u(148))]
    img = _shadow(img, blade_a, u(7), u(8))
    img = _shadow(img, blade_b, u(7), u(8))
    img = _plate(img, blade_a, rgb("pearl"), rgb("silverDeep") + (55,), u(7), 46)
    img = _plate(img, blade_b, rgb("silver"), rgb("silverDeep") + (55,), u(7), -40)
    d = ImageDraw.Draw(img, "RGBA")
    d.line([(u(168), u(352)), (u(428), u(104))], fill=rgb("ivory") + (170,), width=max(2, int(u(3))))
    d.polygon([(u(442), u(142)), (u(486), u(118)), (u(464), u(176))], fill=mix(rgb("ember"), rgb("gold"), 0.3) + (230,))
    d.polygon([(u(148), u(168)), (u(112), u(148)), (u(136), u(196))], fill=rgb("pearl") + (200,))
    return img


def pyre_ring_scene(p: Painter, img: Image.Image) -> Image.Image:
    u = p.u
    d = ImageDraw.Draw(img, "RGBA")
    d.ellipse((u(78), u(108), u(442), u(472)), fill=rgb("shadow") + (160,))
    d.ellipse((u(68), u(96), u(432), u(460)), fill=mix(rgb("crimsonDeep"), rgb("ember"), 0.28) + (255,))
    d.ellipse((u(104), u(132), u(396), u(424)), fill=mix(rgb("ember"), rgb("crimsonDeep"), 0.18) + (255,))
    d.ellipse((u(140), u(168), u(360), u(388)), fill=rgb("obsidian") + (255,))
    d.arc((u(104), u(132), u(396), u(424)), 200, 340, fill=mix(rgb("gold"), rgb("ember"), 0.3) + (200,), width=max(4, int(u(6))))
    tongues = (
        [(u(236), u(108)), (u(214), u(48)), (u(252), u(78)), (u(268), u(28)), (u(292), u(86)), (u(268), u(118))],
        [(u(392), u(196)), (u(448), u(156)), (u(428), u(214)), (u(472), u(228)), (u(416), u(248))],
        [(u(168), u(392)), (u(128), u(448)), (u(176), u(424)), (u(156), u(472)), (u(206), u(428))],
        [(u(96), u(248)), (u(48), u(228)), (u(86), u(268)), (u(42), u(292)), (u(108), u(286))],
    )
    for pts in tongues:
        d.polygon(pts, fill=mix(rgb("ember"), rgb("gold"), 0.22) + (255,))
    d.polygon([(u(248), u(78)), (u(262), u(48)), (u(276), u(86))], fill=rgb("gold") + (230,))
    return img


def ashen_verdict_scene(p: Painter, img: Image.Image) -> Image.Image:
    u = p.u
    plate = [(u(86), u(348)), (u(430), u(336)), (u(416), u(456)), (u(100), u(468))]
    img = _shadow(img, plate, u(6), u(7))
    img = _plate(img, plate, rgb("silverDeep"), rgb("gold") + (60,), u(7), 8)
    d = ImageDraw.Draw(img, "RGBA")
    d.line([(u(100), u(356)), (u(412), u(344))], fill=rgb("pearl") + (120,), width=max(2, int(u(3))))
    blade = [(u(236), u(48)), (u(286), u(48)), (u(312), u(248)), (u(268), u(228)), (u(214), u(248)), (u(204), u(168))]
    img = _shadow(img, blade, u(7), u(8))
    img = _plate(img, blade, rgb("pearl"), rgb("silverDeep") + (55,), u(6), 80)
    d = ImageDraw.Draw(img, "RGBA")
    d.polygon([(u(248), u(64)), (u(274), u(64)), (u(286), u(220)), (u(256), u(220))], fill=rgb("ivory") + (200,))
    guard = [(u(188), u(236)), (u(328), u(228)), (u(336), u(268)), (u(180), u(276))]
    img = _plate(img, guard, rgb("silverDeep"), rgb("silver") + (60,), u(5), 12)
    d = ImageDraw.Draw(img, "RGBA")
    d.rectangle((u(232), u(268), u(280), u(348)), fill=rgb("silver") + (255,))
    burst = [(u(148), u(336)), (u(368), u(328)), (u(256), u(424))]
    d.polygon(burst, fill=mix(rgb("ember"), rgb("crimsonDeep"), 0.2) + (255,))
    d.polygon([(u(188), u(344)), (u(328), u(338)), (u(256), u(396))], fill=mix(rgb("gold"), rgb("ember"), 0.25) + (230,))
    d.polygon([(u(168), u(360)), (u(140), u(392)), (u(196), u(384))], fill=rgb("ember") + (210,))
    d.polygon([(u(348), u(352)), (u(386), u(384)), (u(332), u(380))], fill=rgb("gold") + (200,))
    return img


def stormstride_scene(p: Painter, img: Image.Image) -> Image.Image:
    u = p.u
    d = ImageDraw.Draw(img, "RGBA")
    d.arc((u(64), u(116), u(456), u(424)), 198, 42, fill=rgb("silver") + (230,), width=max(7, int(u(12))))
    d.arc((u(118), u(76), u(412), u(464)), 28, 222, fill=rgb("muted") + (210,), width=max(5, int(u(9))))
    stride = [
        (u(196), u(428)),
        (u(244), u(248)),
        (u(206), u(230)),
        (u(312), u(78)),
        (u(278), u(248)),
        (u(340), u(266)),
        (u(246), u(440)),
    ]
    img = _shadow(img, stride, u(7), u(8))
    img = _plate(img, stride, rgb("pearl"), rgb("silverDeep") + (55,), u(6), 70)
    d = ImageDraw.Draw(img, "RGBA")
    d.line([(u(244), u(248)), (u(292), u(108))], fill=rgb("ivory") + (180,), width=max(2, int(u(3))))
    d.polygon([(u(312), u(148)), (u(360), u(122)), (u(336), u(184))], fill=rgb("ivory") + (220,))
    d.polygon([(u(168), u(392)), (u(128), u(420)), (u(176), u(428))], fill=rgb("silver") + (210,))
    d.polygon([(u(348), u(300)), (u(396), u(286)), (u(372), u(328))], fill=rgb("pearl") + (200,))
    return img


def rime_field_scene(p: Painter, img: Image.Image) -> Image.Image:
    u = p.u
    d = ImageDraw.Draw(img, "RGBA")
    # Broken frost arc, not a closed ring, so this stays apart from Pyre Ring.
    d.arc((u(72), u(88), u(456), u(468)), 208, 28, fill=mix(rgb("pearl"), rgb("sapphireDeep"), 0.28) + (230,), width=max(8, int(u(14))))
    d.arc((u(96), u(112), u(432), u(444)), 214, 20, fill=rgb("silver") + (160,), width=max(3, int(u(4))))
    plates = [
        [(u(132), u(168)), (u(196), u(140)), (u(228), u(188)), (u(188), u(236)), (u(124), u(214))],
        [(u(248), u(124)), (u(324), u(108)), (u(356), u(164)), (u(300), u(204)), (u(236), u(176))],
        [(u(348), u(196)), (u(424), u(176)), (u(452), u(236)), (u(396), u(276)), (u(332), u(248))],
        [(u(156), u(268)), (u(228), u(244)), (u(260), u(304)), (u(204), u(348)), (u(140), u(320))],
        [(u(276), u(292)), (u(352), u(272)), (u(380), u(332)), (u(320), u(372)), (u(256), u(344))],
        [(u(196), u(372)), (u(268), u(352)), (u(292), u(412)), (u(228), u(448)), (u(168), u(416))],
    ]
    ice = mix(rgb("pearl"), rgb("sapphireDeep"), 0.32)
    deep = mix(rgb("sapphireDeep"), rgb("slate"), 0.12)
    for i, pts in enumerate(plates):
        img = _shadow(img, pts, u(5), u(6))
        fill = ice if i % 2 == 0 else deep
        ImageDraw.Draw(img, "RGBA").polygon(pts, fill=fill + (255,))
        ImageDraw.Draw(img, "RGBA").line([pts[0], pts[1]], fill=rgb("ivory") + (210,), width=max(2, int(u(3))))
    return img


def iceguard_scene(p: Painter, img: Image.Image) -> Image.Image:
    u = p.u
    shell = [(u(138), u(118)), (u(372), u(96)), (u(424), u(262)), (u(348), u(456)), (u(160), u(442)), (u(96), u(250))]
    img = _shadow(img, shell, u(8), u(9))
    img = _plate(img, shell, mix(rgb("sapphireDeep"), rgb("slate"), 0.28), rgb("pearl") + (40,), u(7), 40)
    inner = [(u(168), u(150)), (u(348), u(132)), (u(388), u(262)), (u(328), u(420)), (u(184), u(408)), (u(132), u(250))]
    img = _plate(img, inner, mix(rgb("sapphireDeep"), rgb("pearl"), 0.16), rgb("silver") + (40,), u(7), 48)
    d = ImageDraw.Draw(img, "RGBA")
    d.line([(u(168), u(150)), (u(348), u(132))], fill=rgb("pearl") + (180,), width=max(2, int(u(3))))
    d.line([(u(176), u(226)), (u(360), u(212))], fill=rgb("silver") + (230,), width=max(4, int(u(6))))
    d.line([(u(186), u(292)), (u(340), u(282))], fill=rgb("pearl") + (190,), width=max(3, int(u(4))))
    d.polygon([(u(250), u(128)), (u(286), u(164)), (u(250), u(152)), (u(214), u(164))], fill=rgb("pearl") + (220,))
    # Side crystals are large enough to change the 48 px silhouette away from Block.
    left = [(u(132), u(214)), (u(36), u(176)), (u(20), u(268)), (u(72), u(332)), (u(140), u(292))]
    right = [(u(372), u(196)), (u(476), u(156)), (u(508), u(248)), (u(456), u(324)), (u(368), u(284))]
    crown = [(u(214), u(128)), (u(256), u(36)), (u(292), u(48)), (u(318), u(132)), (u(256), u(156))]
    for pts in (left, right, crown):
        img = _shadow(img, pts, u(5), u(6))
        ImageDraw.Draw(img, "RGBA").polygon(pts, fill=mix(rgb("pearl"), rgb("sapphireDeep"), 0.22) + (245,))
        ImageDraw.Draw(img, "RGBA").line([pts[0], pts[1], pts[2]], fill=rgb("ivory") + (200,), width=max(2, int(u(3))))
    d = ImageDraw.Draw(img, "RGBA")
    d.polygon([(u(348), u(420)), (u(408), u(484)), (u(316), u(456))], fill=mix(rgb("pearl"), rgb("sapphireDeep"), 0.3) + (220,))
    return img


def stillheart_scene(p: Painter, img: Image.Image) -> Image.Image:
    u = p.u
    heart = [(u(256), u(436)), (u(108), u(262)), (u(154), u(142)), (u(256), u(208)), (u(364), u(132)), (u(412), u(262))]
    img = _shadow(img, heart, u(8), u(9))
    img = _plate(img, heart, mix(rgb("sapphireDeep"), rgb("pearl"), 0.2), rgb("sapphireDeep") + (55,), u(7), 55)
    d = ImageDraw.Draw(img, "RGBA")
    d.polygon([(u(256), u(208)), (u(154), u(142)), (u(196), u(196)), (u(256), u(248))], fill=mix(rgb("pearl"), rgb("sapphireDeep"), 0.22) + (180,))
    d.polygon([(u(256), u(324)), (u(214), u(232)), (u(256), u(258)), (u(300), u(222))], fill=rgb("pearl") + (240,))
    d.line([(u(256), u(88)), (u(256), u(148))], fill=rgb("silver") + (210,), width=max(4, int(u(6))))
    d.polygon([(u(142), u(172)), (u(112), u(132)), (u(168), u(154))], fill=rgb("pearl") + (210,))
    d.polygon([(u(378), u(168)), (u(416), u(132)), (u(396), u(196))], fill=rgb("pearl") + (210,))
    d.polygon([(u(256), u(88)), (u(240), u(64)), (u(272), u(64))], fill=rgb("ivory") + (200,))
    return img


SCENES = {
    "flame": flame_scene,
    "frost": frost_scene,
    "lightning": lightning_scene,
    "basic": basic_scene,
    "dodge": dodge_scene,
    "parry": parry_scene,
    "block": block_scene,
    "sweep": sweep_scene,
    "hearthstep": hearthstep_scene,
    "pyre-ring": pyre_ring_scene,
    "ashen-verdict": ashen_verdict_scene,
    "volt-dash": volt_dash_scene,
    "static-needle": static_needle_scene,
    "chain-flash": chain_flash_scene,
    "stormstride": stormstride_scene,
    "frost-bolt": frost_bolt_scene,
    "rime-field": rime_field_scene,
    "iceguard": iceguard_scene,
    "stillheart": stillheart_scene,
}
