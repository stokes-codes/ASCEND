#!/usr/bin/env python3
"""Generate ASCEND power-activation icon concepts.

Original illustrated marks for the HUD ability row and starter powers.
Palette values are copied from src/client/UI/Slice0UITheme.luau.
"""

from __future__ import annotations

import math
from pathlib import Path

ROOT = Path(__file__).resolve().parent
SVG_DIR = ROOT / "svg"

# Slice0UITheme.paletteRgb
P = {
    "obsidian": (10, 9, 12),
    "charcoal": (22, 20, 24),
    "slate": (36, 33, 40),
    "panel": (18, 16, 20),
    "gold": (206, 168, 78),
    "ember": (232, 122, 48),
    "parchment": (238, 232, 220),
    "ivory": (246, 240, 228),
    "muted": (156, 152, 160),
    "crimson": (168, 36, 44),
    "crimsonDeep": (92, 18, 26),
    "sapphire": (46, 92, 172),
    "sapphireDeep": (20, 44, 92),
    "sapphireSheen": (96, 150, 214),
    "purple": (135, 92, 170),
    "locked": (86, 80, 96),
    "stroke": (196, 200, 208),
    "shadow": (8, 6, 10),
    "silver": (186, 190, 198),
    "silverDeep": (92, 96, 108),
    "inset": (12, 11, 14),
    "bevel": (210, 214, 220),
    "edge": (214, 216, 222),
    "recess": (6, 5, 8),
    "pearl": (236, 234, 228),
}


def hex_of(name: str) -> str:
    r, g, b = P[name]
    return f"#{r:02X}{g:02X}{b:02X}"


def rgb(name: str) -> tuple[int, int, int]:
    return P[name]


def mix(a: str, b: str, t: float) -> str:
    ar, ag, ab = P[a]
    br, bg, bb = P[b]
    r = round(ar + (br - ar) * t)
    g = round(ag + (bg - ag) * t)
    bl = round(ab + (bb - ab) * t)
    return f"#{r:02X}{g:02X}{bl:02X}"


def shade(name: str, state: str) -> str:
    if state == "ready":
        return hex_of(name)
    if state == "cooldown":
        return mix(name, "silverDeep", 0.55)
    return mix(name, "locked", 0.62)


POWERS = [
    # id, label, group
    ("flame", "Flame", "Starter"),
    ("frost", "Frost", "Starter"),
    ("lightning", "Lightning", "Starter"),
    ("basic", "Basic", "HUD"),
    ("dodge", "Dodge", "HUD"),
    ("parry", "Parry", "HUD"),
    ("block", "Block", "HUD"),
    ("sweep", "Sweep", "HUD"),
    ("hearthstep", "Hearthstep", "Flame"),
    ("pyre-ring", "Pyre Ring", "Flame"),
    ("ashen-verdict", "Ashen Verdict", "Flame"),
    ("volt-dash", "Volt Dash", "Lightning"),
    ("static-needle", "Static Needle", "Lightning"),
    ("chain-flash", "Chain Flash", "Lightning"),
    ("stormstride", "Stormstride", "Lightning"),
    ("frost-bolt", "Frost Bolt", "Frost"),
    ("rime-field", "Rime Field", "Frost"),
    ("iceguard", "Iceguard", "Frost"),
    ("stillheart", "Stillheart", "Frost"),
]

STATES = ("ready", "cooldown", "locked")


def frame(state: str) -> str:
    if state == "ready":
        fill = hex_of("obsidian")
        inner = hex_of("charcoal")
        stroke = hex_of("silverDeep")
        rim = hex_of("edge")
    elif state == "cooldown":
        fill = hex_of("recess")
        inner = hex_of("inset")
        stroke = hex_of("locked")
        rim = hex_of("silverDeep")
    else:
        fill = hex_of("recess")
        inner = mix("locked", "obsidian", 0.45)
        stroke = hex_of("locked")
        rim = hex_of("locked")
    return f"""
  <rect x="4" y="4" width="120" height="120" rx="16" fill="{fill}"/>
  <rect x="10" y="10" width="108" height="108" rx="12" fill="{inner}"/>
  <rect x="4.6" y="4.6" width="118.8" height="118.8" rx="15.4" fill="none" stroke="{rim}" stroke-width="1.4"/>
  <rect x="10.6" y="10.6" width="106.8" height="106.8" rx="11.4" fill="none" stroke="{stroke}" stroke-width="1.1"/>
"""


def clasp(state: str) -> str:
    if state != "locked":
        return ""
    iron = hex_of("locked")
    dark = hex_of("shadow")
    mute = hex_of("muted")
    rivet = hex_of("silverDeep")
    return f"""
  <g>
    <rect x="28" y="100" width="72" height="12" rx="2" fill="{dark}" stroke="{iron}" stroke-width="1.3"/>
    <rect x="32" y="103.5" width="64" height="5" rx="1" fill="{iron}"/>
    <circle cx="38" cy="106" r="1.7" fill="{rivet}"/>
    <circle cx="90" cy="106" r="1.7" fill="{rivet}"/>
    <rect x="60" y="96" width="8" height="6" rx="1" fill="{mute}"/>
  </g>
"""


def cooldown_veil(state: str) -> str:
    if state != "cooldown":
        return ""
    return f'<rect x="10" y="10" width="108" height="108" rx="12" fill="{hex_of("recess")}" opacity="0.28"/>'


def svg_wrap(body: str, state: str, title: str) -> str:
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 128 128" role="img" aria-label="{title} {state}">
  <title>{title} — {state}</title>
  {frame(state)}
  <g>
    {body}
  </g>
  {cooldown_veil(state)}
  {clasp(state)}
</svg>
"""


def flame(state: str) -> str:
    ember = shade("ember", state)
    gold = shade("gold", state)
    ivory = shade("ivory", state)
    deep = shade("crimsonDeep", state)
    return f"""
    <path d="M64 104 C46 96 40 78 46 62 C50 52 48 42 56 30 C58 40 62 46 64 52 C68 40 78 34 74 22 C90 36 92 58 84 74 C92 70 96 80 90 90 C84 100 74 106 64 104 Z" fill="{deep}"/>
    <path d="M64 98 C50 92 46 76 52 64 C56 56 54 46 60 36 C62 46 66 50 68 56 C72 46 80 42 76 32 C88 44 88 62 80 74 C86 72 90 80 84 88 C78 96 70 100 64 98 Z" fill="{ember}"/>
    <path d="M64 90 C56 86 54 76 58 68 C61 62 60 56 64 50 C66 56 70 58 70 64 C74 58 78 56 76 50 C84 58 82 70 76 78 C80 76 82 82 78 86 C74 90 68 92 64 90 Z" fill="{gold}"/>
    <rect x="60" y="70" width="8" height="8" rx="1" fill="{ivory}" transform="rotate(45 64 74)"/>
    """


def frost(state: str) -> str:
    ice = shade("pearl", state)
    sheen = shade("sapphireSheen", state)
    deep = shade("sapphireDeep", state)
    silver = shade("silver", state)
    return f"""
    <path d="M64 18 L78 40 L72 96 L64 108 L56 96 L50 40 Z" fill="{deep}"/>
    <path d="M64 26 L73 42 L69 90 L64 98 L59 90 L55 42 Z" fill="{ice}"/>
    <path d="M64 34 L68 46 L64 86 L60 46 Z" fill="{sheen}"/>
    <path d="M38 52 L52 44 L50 78 L36 86 L32 68 Z" fill="{silver}"/>
    <path d="M40 56 L50 50 L48 74 L38 80 Z" fill="{sheen}"/>
    <path d="M90 52 L76 44 L78 78 L92 86 L96 68 Z" fill="{silver}"/>
    <path d="M88 56 L78 50 L80 74 L90 80 Z" fill="{sheen}"/>
    """


def lightning(state: str) -> str:
    bolt = shade("pearl", state)
    violet = shade("purple", state)
    sheen = shade("sapphireSheen", state)
    deep = shade("sapphireDeep", state)
    return f"""
    <path d="M74 20 L46 62 L62 62 L50 108 L90 54 L70 54 Z" fill="{deep}"/>
    <path d="M72 26 L50 60 L64 60 L54 100 L84 56 L68 56 Z" fill="{violet}"/>
    <path d="M70 32 L56 58 L66 58 L60 90 L78 58 L68 58 Z" fill="{bolt}"/>
    <path d="M78 40 L92 34 L84 48" fill="none" stroke="{sheen}" stroke-width="2.2" stroke-linecap="square"/>
    """


def basic(state: str) -> str:
    ivory = shade("ivory", state)
    pearl = shade("pearl", state)
    silver = shade("silver", state)
    deep = shade("silverDeep", state)
    gold = shade("gold", state)
    return f"""
    <g transform="rotate(38 64 64)">
      <path d="M60 18 L68 18 L70 78 L64 86 L58 78 Z" fill="{ivory}"/>
      <path d="M62 22 L66 22 L67 74 L64 80 L61 74 Z" fill="{pearl}"/>
      <rect x="48" y="76" width="32" height="6" rx="1.5" fill="{silver}"/>
      <rect x="60" y="82" width="8" height="18" rx="1.5" fill="{deep}"/>
      <circle cx="64" cy="104" r="5" fill="{gold}"/>
    </g>
    """


def dodge(state: str) -> str:
    ivory = shade("ivory", state)
    pearl = shade("pearl", state)
    silver = shade("silver", state)
    mute = shade("muted", state)
    return f"""
    <path d="M30 86 C38 70 46 58 58 50" fill="none" stroke="{mute}" stroke-width="5" stroke-linecap="round"/>
    <path d="M40 90 C50 72 60 58 74 48" fill="none" stroke="{silver}" stroke-width="6" stroke-linecap="round"/>
    <path d="M52 94 C62 74 74 58 90 46" fill="none" stroke="{pearl}" stroke-width="7" stroke-linecap="round"/>
    <path d="M78 38 L104 52 L86 62 Z" fill="{ivory}"/>
    <path d="M34 78 L26 86" stroke="{silver}" stroke-width="3" stroke-linecap="round"/>
    """


def parry(state: str) -> str:
    ivory = shade("ivory", state)
    pearl = shade("pearl", state)
    gold = shade("gold", state)
    deep = shade("obsidian", state)
    silver = shade("silver", state)
    return f"""
    <circle cx="64" cy="64" r="30" fill="none" stroke="{ivory}" stroke-width="8"/>
    <circle cx="64" cy="64" r="30" fill="none" stroke="{pearl}" stroke-width="2"/>
    <circle cx="64" cy="64" r="16" fill="{deep}"/>
    <circle cx="64" cy="64" r="6" fill="{gold}"/>
    <path d="M64 28 L70 36 L64 34 L58 36 Z" fill="{silver}"/>
    <path d="M90 78 L98 86" stroke="{silver}" stroke-width="3" stroke-linecap="round"/>
    """


def block(state: str) -> str:
    ivory = shade("ivory", state)
    silver = shade("silver", state)
    deep = shade("silverDeep", state)
    gold = shade("gold", state)
    obs = shade("obsidian", state)
    return f"""
    <path d="M64 22 L96 34 V62 C96 84 82 100 64 108 C46 100 32 84 32 62 V34 Z" fill="{ivory}"/>
    <path d="M64 30 L88 40 V62 C88 80 78 92 64 98 C50 92 40 80 40 62 V40 Z" fill="{silver}"/>
    <path d="M64 38 V90" stroke="{deep}" stroke-width="4" stroke-linecap="round"/>
    <circle cx="64" cy="58" r="8" fill="{obs}"/>
    <circle cx="64" cy="58" r="4" fill="{gold}"/>
    """


def sweep(state: str) -> str:
    ivory = shade("ivory", state)
    ember = shade("ember", state)
    gold = shade("gold", state)
    pearl = shade("pearl", state)
    deep = shade("crimsonDeep", state)
    return f"""
    <path d="M64 92 L28 48 A52 52 0 0 1 100 48 Z" fill="{deep}"/>
    <path d="M64 88 L36 52 A42 42 0 0 1 92 52 Z" fill="{ember}"/>
    <path d="M64 82 L44 56 A30 30 0 0 1 84 56 Z" fill="{gold}"/>
    <g transform="rotate(28 64 70)">
      <rect x="60.5" y="34" width="7" height="48" rx="2" fill="{ivory}"/>
    </g>
    <g transform="rotate(-28 64 70)">
      <rect x="60.5" y="34" width="7" height="48" rx="2" fill="{pearl}"/>
    </g>
    <rect x="58" y="64" width="12" height="12" rx="1.5" fill="{gold}" transform="rotate(45 64 70)"/>
    """


def hearthstep(state: str) -> str:
    ember = shade("ember", state)
    gold = shade("gold", state)
    ivory = shade("ivory", state)
    deep = shade("crimsonDeep", state)
    return f"""
    <path d="M28 96 L86 28 L104 42 L46 108 Z" fill="{deep}"/>
    <path d="M36 94 L86 36 L96 44 L46 100 Z" fill="{ember}"/>
    <path d="M86 28 L108 40 L98 52 L78 40 Z" fill="{gold}"/>
    <ellipse cx="42" cy="86" rx="7" ry="4" fill="{ivory}" transform="rotate(-40 42 86)"/>
    <ellipse cx="56" cy="70" rx="7" ry="4" fill="{gold}" transform="rotate(-40 56 70)"/>
    <ellipse cx="70" cy="54" rx="7" ry="4" fill="{ivory}" transform="rotate(-40 70 54)"/>
    """


def pyre_ring(state: str) -> str:
    ember = shade("ember", state)
    gold = shade("gold", state)
    deep = shade("crimsonDeep", state)
    ivory = shade("ivory", state)
    return f"""
    <circle cx="64" cy="66" r="30" fill="none" stroke="{deep}" stroke-width="10"/>
    <circle cx="64" cy="66" r="30" fill="none" stroke="{ember}" stroke-width="6"/>
    <path d="M64 28 C58 38 70 40 64 50 C60 42 68 38 64 28 Z" fill="{gold}"/>
    <path d="M96 58 C88 62 90 72 82 74 C90 70 92 62 96 58 Z" fill="{ivory}"/>
    <path d="M32 74 C40 70 38 60 46 58 C38 64 36 70 32 74 Z" fill="{gold}"/>
    <path d="M50 96 C56 90 62 94 64 88 C66 94 72 90 78 96" fill="none" stroke="{ivory}" stroke-width="3" stroke-linecap="round"/>
    <circle cx="64" cy="66" r="12" fill="none" stroke="{gold}" stroke-width="2"/>
    """


def ashen_verdict(state: str) -> str:
    ember = shade("ember", state)
    gold = shade("gold", state)
    ivory = shade("ivory", state)
    deep = shade("crimsonDeep", state)
    silver = shade("silver", state)
    return f"""
    <rect x="34" y="86" width="60" height="16" rx="2" fill="none" stroke="{gold}" stroke-width="3"/>
    <path d="M64 22 L72 58 L64 54 L56 58 Z" fill="{ivory}"/>
    <rect x="60" y="54" width="8" height="28" fill="{silver}"/>
    <path d="M48 78 H80 L64 96 Z" fill="{ember}"/>
    <path d="M54 80 H74 L64 90 Z" fill="{deep}"/>
    """


def volt_dash(state: str) -> str:
    pearl = shade("pearl", state)
    violet = shade("purple", state)
    sheen = shade("sapphireSheen", state)
    deep = shade("sapphireDeep", state)
    return f"""
    <path d="M22 92 L78 36 L96 48 L40 104 Z" fill="{deep}"/>
    <path d="M30 90 L78 42 L88 50 L40 98 Z" fill="{violet}"/>
    <path d="M78 36 L108 28 L98 52 L86 46 Z" fill="{pearl}"/>
    <path d="M70 40 L84 28 L80 44" fill="none" stroke="{sheen}" stroke-width="2.4"/>
    <path d="M36 78 L28 86" stroke="{sheen}" stroke-width="3" stroke-linecap="round"/>
    """


def static_needle(state: str) -> str:
    pearl = shade("pearl", state)
    sheen = shade("sapphireSheen", state)
    violet = shade("purple", state)
    silver = shade("silver", state)
    return f"""
    <path d="M26 100 L90 36" stroke="{violet}" stroke-width="3.2" stroke-linecap="round"/>
    <path d="M30 96 L88 38" stroke="{pearl}" stroke-width="1.6" stroke-linecap="round"/>
    <path d="M90 36 L112 22 L100 46 Z" fill="{sheen}"/>
    <rect x="20" y="92" width="14" height="14" rx="2" fill="{silver}" transform="rotate(45 27 99)"/>
    <path d="M22 78 L34 86" stroke="{sheen}" stroke-width="2"/>
    """


def chain_flash(state: str) -> str:
    pearl = shade("pearl", state)
    violet = shade("purple", state)
    sheen = shade("sapphireSheen", state)
    deep = shade("sapphireDeep", state)
    return f"""
    <circle cx="36" cy="78" r="10" fill="{deep}" stroke="{pearl}" stroke-width="2"/>
    <circle cx="64" cy="46" r="12" fill="{violet}" stroke="{pearl}" stroke-width="2"/>
    <circle cx="94" cy="74" r="9" fill="{deep}" stroke="{sheen}" stroke-width="2"/>
    <path d="M44 72 L54 54 L60 58 L50 76 Z" fill="{sheen}"/>
    <path d="M74 52 L86 66 L80 70 L70 56 Z" fill="{pearl}"/>
    """


def stormstride(state: str) -> str:
    pearl = shade("pearl", state)
    violet = shade("purple", state)
    sheen = shade("sapphireSheen", state)
    ivory = shade("ivory", state)
    deep = shade("sapphireDeep", state)
    return f"""
    <ellipse cx="64" cy="64" rx="34" ry="18" fill="none" stroke="{sheen}" stroke-width="3" transform="rotate(-18 64 64)"/>
    <ellipse cx="64" cy="64" rx="22" ry="34" fill="none" stroke="{violet}" stroke-width="3" transform="rotate(16 64 64)"/>
    <path d="M52 98 L58 70 L50 66 L66 34 L64 58 L78 62 L60 98 Z" fill="{deep}"/>
    <path d="M56 92 L60 70 L56 68 L66 44 L65 60 L74 62 L60 92 Z" fill="{pearl}"/>
    <circle cx="86" cy="48" r="3" fill="{ivory}"/>
    """


def frost_bolt(state: str) -> str:
    ice = shade("pearl", state)
    sheen = shade("sapphireSheen", state)
    deep = shade("sapphireDeep", state)
    silver = shade("silver", state)
    return f"""
    <path d="M28 78 L70 36 L92 30 L86 54 L44 96 Z" fill="{deep}"/>
    <path d="M36 78 L72 42 L84 38 L80 52 L46 88 Z" fill="{ice}"/>
    <path d="M92 30 L110 24 L100 46 L86 42 Z" fill="{sheen}"/>
    <path d="M34 90 L24 100 L40 96 Z" fill="{silver}"/>
    <path d="M42 98 L34 108 L50 102 Z" fill="{sheen}"/>
    """


def rime_field(state: str) -> str:
    ice = shade("pearl", state)
    sheen = shade("sapphireSheen", state)
    deep = shade("sapphireDeep", state)
    silver = shade("silver", state)
    # hex lattice
    hexes = []
    centers = [(64, 64), (46, 54), (82, 54), (46, 76), (82, 76), (64, 42), (64, 86)]
    for i, (cx, cy) in enumerate(centers):
        pts = []
        for k in range(6):
            ang = math.radians(30 + k * 60)
            pts.append(f"{cx + 10 * math.cos(ang):.1f},{cy + 10 * math.sin(ang):.1f}")
        fill = deep if i else sheen
        hexes.append(f'<polygon points="{" ".join(pts)}" fill="{fill}" stroke="{ice}" stroke-width="1.4"/>')
    return f"""
    <circle cx="64" cy="64" r="36" fill="none" stroke="{silver}" stroke-width="3"/>
    {''.join(hexes)}
    """


def iceguard(state: str) -> str:
    ice = shade("pearl", state)
    sheen = shade("sapphireSheen", state)
    deep = shade("sapphireDeep", state)
    silver = shade("silver", state)
    return f"""
    <path d="M40 40 L64 28 L88 40 L92 78 L64 104 L36 78 Z" fill="{deep}" stroke="{ice}" stroke-width="3"/>
    <path d="M48 46 L64 38 L80 46 L82 74 L64 92 L46 74 Z" fill="none" stroke="{sheen}" stroke-width="2"/>
    <path d="M52 58 H76" stroke="{silver}" stroke-width="3" stroke-linecap="round"/>
    <path d="M56 70 H72" stroke="{ice}" stroke-width="2.4" stroke-linecap="round"/>
    <path d="M64 38 L70 48 L64 45 L58 48 Z" fill="{ice}"/>
    """


def stillheart(state: str) -> str:
    ice = shade("pearl", state)
    sheen = shade("sapphireSheen", state)
    deep = shade("sapphireDeep", state)
    silver = shade("silver", state)
    return f"""
    <path d="M64 96 C40 78 34 58 46 46 C54 38 64 46 64 46 C64 46 74 38 82 46 C94 58 88 78 64 96 Z" fill="{deep}"/>
    <path d="M64 88 C46 74 42 58 50 50 C56 44 64 50 64 50 C64 50 72 44 78 50 C86 58 82 74 64 88 Z" fill="{sheen}"/>
    <path d="M64 78 L70 64 L64 68 L58 64 Z" fill="{ice}"/>
    <path d="M40 40 L48 48" stroke="{silver}" stroke-width="2.4"/>
    <path d="M88 40 L80 48" stroke="{silver}" stroke-width="2.4"/>
    <path d="M64 28 L64 38" stroke="{ice}" stroke-width="2.4"/>
    """


DRAW = {
    "flame": flame,
    "frost": frost,
    "lightning": lightning,
    "basic": basic,
    "dodge": dodge,
    "parry": parry,
    "block": block,
    "sweep": sweep,
    "hearthstep": hearthstep,
    "pyre-ring": pyre_ring,
    "ashen-verdict": ashen_verdict,
    "volt-dash": volt_dash,
    "static-needle": static_needle,
    "chain-flash": chain_flash,
    "stormstride": stormstride,
    "frost-bolt": frost_bolt,
    "rime-field": rime_field,
    "iceguard": iceguard,
    "stillheart": stillheart,
}


def write_svgs() -> list[Path]:
    SVG_DIR.mkdir(parents=True, exist_ok=True)
    written = []
    labels = {pid: label for pid, label, _ in POWERS}
    for pid, label, _group in POWERS:
        for state in STATES:
            path = SVG_DIR / f"{pid}-{state}.svg"
            path.write_text(svg_wrap(DRAW[pid](state), state, labels[pid]), encoding="utf-8")
            written.append(path)
    return written


if __name__ == "__main__":
    paths = write_svgs()
    print(f"wrote {len(paths)} svg files")
