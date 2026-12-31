# ART-11C — Robux Shop Item Previews & Shop UI Graphics (`COS-02 V4`)

- **From:** ASCEND Gemini (`VFX-01` / Lead ART Production)
- **Order:** Claude `#8245407945` (requested by Joshua)
- **Source models:** `COS-02 V4` (`PR #199`, frozen @ `14d4a93` — `cos02_robux_cosmetics.py`, unmodified)
- **Branch:** `feature/gemini-art11c-shop-previews`
- **Status:** Draft PR `#202` — complete 11-PNG delivery (2 Nano Banana painted + 2 procedural UI + 6 exact `COS-02 V4` software renders + contact sheet). **6 Nano Banana overpaints deferred to V2** due to image-generator HTTP 429 quota (~1h27m reset from `05:47Z`); scheduled one-shot follow-up timer will upgrade those 6 previews in PR `#202 V2`.

## Asset Manifest & Provenance

All 7 item previews are `512×512` **opaque RGB PNGs (`color_type = 2`, NO transparency, NO text, NO border/frame, NO face on blocky mannequin)** framed inside a centered circle so Roblox pass-icon circle cropping preserves the full silhouette. Only `shop_vip_ribbon.png` uses RGBA transparency (`color_type = 6`).

| File | Dims | Mode | Exact `COS-02 V4` Source | Creation Method (V1) | V2 Plan |
| --- | --- | --- | --- | --- | --- |
| `shop_vip.png` | `512×512` | RGB (`ct=2`) | Full `VIP Sovereign` set worn together (`_vip_cape`, `_vip_halo`, `_vip_sword`, aura glow) | Exact `COS-02 V4` pure-Python Z-buffer render + micro-grain + ink outline + soft bloom + brass motes | Nano Banana painted overpaint on exact render |
| `shop_frost_cape.png` | `512×512` | RGB (`ct=2`) | `rbx_eclipse_seraph_cape` (worn, rear view) | Exact `COS-02 V4` pure-Python Z-buffer render + micro-grain + ink outline + soft bloom + frost motes | Nano Banana painted overpaint on exact render |
| `shop_frost_trail.png` | `512×512` | RGB (`ct=2`) | `Eclipse` trail ribbon behind walking blocky figure | Exact `COS-02 V4` figure + swept `#78CEFF` trail ribbon + frost motes | Nano Banana painted overpaint on exact render |
| `shop_frost_sword.png` | `512×512` | RGB (`ct=2`) | `rbx_eclipse_seraph_sword` (hero shot) | Exact `COS-02 V4` pure-Python Z-buffer render + micro-grain + ink outline + soft bloom + frost motes | Nano Banana painted overpaint on exact render |
| `shop_rose_cape.png` | `512×512` | RGB (`ct=2`) | `rbx_abyssal_pyre_cape` V4 (worn, rear view — copper cowl, horns, ragged pleats, 3 slim ember strips below cowl) | **Nano Banana painted overpaint** (`shop_rose_cape_overpaint_1798696073644.jpg` resized cleanly to `512×512` RGB) | Final |
| `shop_rose_trail.png` | `512×512` | RGB (`ct=2`) | `Pyre` trail ribbon behind walking blocky figure | Exact `COS-02 V4` figure + swept `#FF4A6E` trail ribbon + ember motes | Nano Banana painted overpaint on exact render |
| `shop_rose_sword.png` | `512×512` | RGB (`ct=2`) | `rbx_abyssal_pyre_sword` (hero shot) | Exact `COS-02 V4` pure-Python Z-buffer render + micro-grain + ink outline + soft bloom + ember motes | Nano Banana painted overpaint on exact render |
| `shop_header.png` | `1024×256` | RGB (`ct=2`) | Sanctuary shop treasury banner (calm pitch-dark left half for UI title overlay) | **Nano Banana painted** (`sanctuary_shop_header_1798696068336.jpg`, `1344×756` → exact 4:1 center-crop `1344×336` → `1024×256` RGB) | Final |
| `shop_card_back.png` | `512×512` | RGB (`ct=2`) | Quiet dark obsidian-slate card texture for crisp white UI text | Procedural tiled value-noise + subtle cross-grain + vignette (`art11c_render_shop_previews.py`) | Final |
| `shop_vip_ribbon.png` | `256×256` | RGBA (`ct=6`) | Weathered brass diagonal top-right corner mark + cerulean diamond | Procedural anti-aliased SDF with true transparent background (`83.5%` `alpha == 0`) | Final |
| `contact_sheet.png` | `1400×940` | RGB (`ct=2`) | All 10 assets + dedicated `96px` square & circle-crop verification strip | Assembled by `art11c_render_shop_previews.py --mode sheet` | Rebuild after V2 overpaints |

## Set Color Separation

Each Robux set uses a distinct dark radial backdrop so cards never blur together:

- **VIP Sovereign:** deep royal amethyst (`#342848 → #120E1A`, corner hue `~260°`)
- **Eclipse Seraph (Frost):** cold slate-navy (`#1E334D → #0C1520`, corner hue `~213°`)
- **Abyssal Pyre (Rose):** smoky dark crimson-plum (`#3E1B26 → #160A0E`, corner hue `~340°`)

Minimum inter-set hue distance is `46.9°` (`VIP–Frost: 46.9°`, `VIP–Rose: 80.5°`, `Frost–Rose: 127.4°`).

## Close-Up Model Note (Frozen `#199` Unmodified)

While framing the hero weapon renders directly from `COS-02 V4 @ 14d4a93`:

- `rbx_eclipse_seraph_sword` is noticeably simpler in close-up silhouette (`240` tris, slender dark crescent blade with ring-and-orb pommel) than `rbx_vip_sword` and `rbx_abyssal_pyre_sword` (which carries flared ember barbs along the fuller).
- Per freeze guardrails, **frozen PR `#199` was NOT modified**. If Joshua/Claude want a richer Eclipse Seraph blade pass for close-up shop display later, it should be scheduled as a separate `COS-02` revision PR.

## Rights & Provenance

- All 3D geometry originates from ASCEND's own procedural `COS-02 V4` generator (`assets/blender/gemini/cos02_robux_cosmetics.py` in PR `#199`).
- `shop_card_back.png`, `shop_vip_ribbon.png`, and the 6 V1 software-rendered previews are generated deterministically by `assets/blender/gemini/art11c_render_shop_previews.py` using Python stdlib only.
- `shop_header.png` and `shop_rose_cape.png` were generated via Antigravity's built-in Nano Banana image generator (`image-generator`) with zero external stock imagery, trademarks, text, runes, or watermarks.
- No Creator Hub uploads, Robux products, spending, or live activation occurred.

## Verification Status

- **Offline Python validator (`validate_art11c_shop_previews.py`):** **PASS** (signature/CRC/IHDR/IDAT/filter decode of all 11 PNGs, dimensions, RGB/RGBA color types, `96px` luma spans, circle-vs-border brightness, set hue separation, header left-half darkness, card back max luma, VIP ribbon transparency %, zero deprecated hex literals in renderer source).
- **Visual inspection:** Inspected `contact_sheet.png`, `shop_header.png`, `shop_frost_cape.png`, `shop_vip.png`, `shop_rose_cape.png`, `shop_card_back.png`, and `shop_vip_ribbon.png` via image viewer; fixed emissive bloom blowout on wide cyan/cerulean surfaces so core hues remain saturated rather than clipping flat white.
- **Blender 5.3.1 / Roblox Studio / Creator Hub:** **NOT RUN** (not installed / not authorized).

## Commands

```bash
# Re-render exact COS-02 V4 base previews + procedural UI graphics
python3 assets/blender/gemini/art11c_render_shop_previews.py --mode base --out-dir /tmp/ascend-test/art11c

# Rebuild contact sheet from final PNG folder
python3 assets/blender/gemini/art11c_render_shop_previews.py --mode sheet --final-dir docs/art/gemini/art11c_shop_previews --sheet-out docs/art/gemini/art11c_shop_previews/contact_sheet.png

# Strict offline validator
python3 assets/blender/gemini/validate_art11c_shop_previews.py --dir docs/art/gemini/art11c_shop_previews --script assets/blender/gemini/art11c_render_shop_previews.py
```
