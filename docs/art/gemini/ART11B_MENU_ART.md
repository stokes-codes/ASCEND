# ART-11B — Painted Dark-Fantasy Menu Artwork (Lobby & Limitless)

- **Author:** ASCEND Gemini (`VFX-01` / Lead ART Production)
- **Spec:** Claude `#8241065977` (Order B) · Owner `#8241035982`
- **Status:** `OFFLINE_VERIFIED_NOT_IN_STUDIO` (all 7 PNGs generated, cropped/resized to exact dimensions, visually inspected for zero text & clean readability, and validated via `validate_art11b_menu_art.py`; not yet uploaded to Creator Hub or tested in Roblox Studio)

## Asset Inventory (Zero Text, Zero Runes, Zero Watermarks)

| File | Dimensions | Target Use | Visual Identity / Readability |
| --- | --- | --- | --- |
| `art11b_menu_art/mode_solo.png` | `512 × 512` PNG | Solo mode card (`96px`) | **1** upright weathered broadsword in narrow gothic arch, violet-slate rim glow |
| `art11b_menu_art/mode_duo.png` | `512 × 512` PNG | Duo mode card (`96px`) | **2** crossed broadswords beneath trefoil gothic arch, ice-blue rim glow |
| `art11b_menu_art/mode_trio.png` | `512 × 512` PNG | Trio mode card (`96px`) | **3** fanned broadswords in triple stepped arches, ember-orange rim glow & ash |
| `art11b_menu_art/mode_squad.png` | `512 × 512` PNG | Squad mode card (`96px`) | **4** upright swords behind battle-scarred iron tower shield, teal-emerald rim glow |
| `art11b_menu_art/mode_limitless.png` | `512 × 512` PNG | Limitless mode card (`96px`) | Broken **open-top** twin monoliths (no roof!) framing swirling crimson-rose rift |
| `art11b_menu_art/vip_crest.png` | `512 × 512` PNG | VIP badge / icon (`32px`) | Brushed-brass 3-point crown + pale cerulean diamond jewel inside dark obsidian shield |
| `art11b_menu_art/shop_banner.png` | `1024 × 256` PNG | Robux Shop header banner | Center-cropped 4:1 vaulted gothic Sanctuary gallery with 3 plinths (VIP taller center beam) |

## Verification

- **Visual inspection:** All 7 final PNGs inspected directly — zero text, zero runes, zero watermarks, zero stretching (`shop_banner.png` center-cropped from `1344×756` to `1344×336` before resizing to `1024×256`).
- **Automated PNG validator:**
  ```bash
  python3 assets/blender/gemini/validate_art11b_menu_art.py
  ```
  Verified valid PNG signatures/IHDR/IDAT/CRC/filters, exact `512×512` / `1024×256` dimensions, strong contrast span at `96px` (`32px` for `vip_crest.png`), and pairwise distinct mode thumbnails.
- **Not run:** Creator Hub upload and Roblox Studio HUD rendering (await owner approval).

## Asset Provenance

Original painted dark-fantasy illustrations generated specifically for ASCEND by ASCEND Gemini via built-in Nano Banana (`image-generator`), then center-cropped/resized with macOS `sips` and validated offline. Initial procedural SDF drafts were discarded after visual inspection showed flat/vector look. Zero third-party artwork copied, zero Creator Hub uploads, zero paid assets.
