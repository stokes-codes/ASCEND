# Power activation icon redesign — concept spec

Status: **concept only**. Not wired into Luau. No Roblox upload. No Studio playtest.

This pack replaces the current geometric HUD marks (`Theme.paintActionIcon` sword / dash / ring / shield / cross, and the starter-card glyphs `*`, `/`, `+`) with original illustrated ability art. It follows the ASCEND charcoal / obsidian HUD already in `src/client/UI/Slice0UITheme.luau`. It does not copy Diablo IV or any other game.

Owner direction on Issue #7 ([8240135445](https://github.com/stokes-codes/ASCEND/issues/7#issuecomment-8240135445)) assigned the live redesign to Astra. This branch is a review pack only.

## What exists today

On `main`, combat buttons are 58×58 ornate slots (48×48 minimum). `Theme.paintActionIcon` draws Frame primitives:

| Action | Current kind | Current read |
|---|---|---|
| Basic | `sword` | ivory blade, silver guard |
| Dodge | `dash` | three bars and a chevron |
| Parry | `ring` | hollow circle |
| Block | `shield` | rounded plate |
| Skill1 | `cross` | plus sign |

Starter cards still use text glyphs: Flame `*`, Lightning `/`, Frost `+`.

Ready: full ivory mark, keybind pill visible.  
Cooldown: mark faded to about 0.42, recess sweep and radial shade, remaining seconds in ivory.  
Stun: mark faded to 0.50.  
Locked starter cards: `locked` fill, muted title, `Locked` badge, not selectable.

The play copy on `feature/floor-mix` adds Skill2 `lane`, Skill3 `burst`, and Ultimate `crown`. Those generic kinds are why this pack draws the named Milestone 1 skills instead.

Bindings stay as they are. Key labels stay outside the icon, on the existing pill.

## Palette tokens

Values are `Slice0UITheme.paletteRgb`.

| Token | RGB | Icon use |
|---|---|---|
| `obsidian` | 10, 9, 12 | sheet background, tile fill |
| `charcoal` | 22, 20, 24 | inner tile |
| `recess` | 6, 5, 8 | cooldown / locked tile fill |
| `inset` | 12, 11, 14 | cooldown inner |
| `ivory` | 246, 240, 228 | ready metal and blades |
| `pearl` | 236, 234, 228 | ready highlight |
| `silver` | 186, 190, 198 | secondary metal |
| `silverDeep` | 92, 96, 108 | ready stroke, cooldown mix |
| `edge` | 214, 216, 222 | ready outer rim |
| `gold` | 206, 168, 78 | restrained metal accent, not a neon rim |
| `ember` | 232, 122, 48 | Flame and Cinder Sweep |
| `crimsonDeep` | 92, 18, 26 | Flame shadow |
| `sapphireDeep` | 20, 44, 92 | Frost / Lightning shadow |
| `sapphireSheen` | 96, 150, 214 | Frost facet, Lightning edge |
| `purple` | 135, 92, 170 | Lightning body, kept muted |
| `locked` | 86, 80, 96 | locked stroke, sealed bar, locked mix |
| `muted` | 156, 152, 160 | locked rivet highlight |
| `shadow` | 8, 6, 10 | sealed-bar well |

Typography on the preview sheet uses a serif title to stand in for `Merriweather` and a sans label to stand in for `GothamMedium`. The icons themselves carry no type.

Corner language: outer tile radius 16 (`panelCornerRadius`), inner 12 (`buttonCornerRadius`). Stroke stays near the theme’s 1.1–1.4 px bevel, scaled to the 128 px master.

## Silhouette rationale

Each mark is built to read in grayscale at 48 px. Color supports the read. It is never the only difference.

| Power | Silhouette | Why this shape |
|---|---|---|
| Flame | Tall hearth tongue, split tip, square ember core | Starter identity. Warmer and more vertical than Lightning’s fork. |
| Frost | Three crystal shards, long center, two shorter sides | Angular cluster. Distinct from Flame’s curve and Lightning’s bolt. |
| Lightning | Forked bolt with a side spark | Thin angular cut, matching Arc Cuts language. |
| Basic | Diagonal arming sword, guard, gold pommel | Shared Basic. Same job on every starter. |
| Dodge | Three rising afterimage cuts and a lean arrow | Motion, not a menu of bars. Not a second Volt Dash. |
| Parry | Open ward ring, gold catch, small notch | Hollow ring. Cannot be mistaken for Block. |
| Block | Kite shield, ridge, gold boss | Closed frontal mass. |
| Sweep | Crossed blades over a 70° ember cone | Keeps the current cross read and adds the Cinder Sweep fan. |
| Hearthstep | Forward ember lane with three step marks | Flame Skill2. A travel lane, not Dodge. |
| Pyre Ring | Broken fire ring with three tongues | Flame Skill3. Flame ring, not Parry’s metal ring. |
| Ashen Verdict | Downward blade onto a square-cut ground plate | Ultimate delay circle with a square rim, as the telegraph brief asks. |
| Volt Dash | Thick travel wedge and a forked head | Lightning Skill1. Wider than Static Needle, straighter than Dodge. |
| Static Needle | Hairline needle, diamond grip, bright tip | Lightning Skill2. Thin line, readable on a phone. |
| Chain Flash | Three nodes joined by hop links | Lightning Skill3. Count of targets is the shape. |
| Stormstride | Upright stride inside two orbiting arcs | Lightning Ultimate. Aura and stride, not a second bolt. |
| Frost Bolt | Broad crystal shard with a short trail | Frost Skill1. Solid shard, not CantorBolt’s round mote. |
| Rime Field | Circle of hex plates | Frost Skill2. Lattice ground, not a hostile gold ring. |
| Iceguard | Body-hugging hexagonal shell with two bands | Frost Skill3. Close ward. Not Block’s kite and not Parry’s ring. |
| Stillheart | Inward crystal heart with three ticks | Frost Ultimate. Gather-then-nova. |

Power-specific Basics (Ember Cuts, Arc Cuts, Rime Cuts) stay on the shared Basic sword unless Joshua asks for tinted variants.

## State rules

**Ready.** Full mark. Ivory / pearl metal. One restrained accent: ember for Flame, sapphire / purple for Lightning, ice-white and sapphire for Frost. Outer rim `edge`, inner stroke `silverDeep`. No bloom, no neon gradient.

**Cooldown.** Same silhouette. Colors mixed 55% toward `silverDeep`. Tile fill `recess` / `inset`. A light recess veil sits over the mark. The HUD still owns the sweep, radial shade, and remaining-seconds label. The icon itself stays identifiable while dimmed.

**Locked.** Same silhouette, mixed 62% toward `locked`. Tile stroke `locked`. A sealed iron bar with two rivets sits on the bottom of the tile. The power remains recognizable. The bar is the non-color locked cue. Starter cards can keep the existing `Locked` word beside the card.

Stun continues to use the current fade. It is not a fourth icon file.

## Export sizes

| Use | Size | Notes |
|---|---|---|
| Master SVG | 128×128 viewBox | Source of truth in `svg/` |
| HUD desktop | 58 px slot, icon drawn inside | Matches current `Slice0UI` slot |
| HUD mobile | 48 px | Minimum touch target |
| Upload PNG | 128×128 and 256×256 | Transparent outside the rounded tile, or keep the charcoal tile if the ImageLabel replaces the painted Frame icon |
| Preview sheet | `preview-sheet.png` | Every power, three states, 96 px and 48 px, grayscale 48 px, background `obsidian` |

Filename pattern: `svg/<power-id>-<ready\|cooldown\|locked>.svg`.

## Roblox upload and wiring (proposal only)

Do this only after Joshua approves a set, and only on the branch that owns the HUD files.

1. Rasterize approved SVGs to PNG at 128 and 256.
2. Upload through the owner’s Roblox account. Record each asset id. Do not upload from this concept branch.
3. Keep `Theme.actionIconKinds` and the action ids. Add an optional `Theme.actionIconAssets` map from action id + state to `rbxassetid://…`.
4. In `paintActionIcon`, if an asset id exists, parent an `ImageLabel` named `Icon` in the same 0.76 × 0.52 well. If the id is missing, keep the current Frame drawing as fallback.
5. Drive Ready / Cooldown / Locked by swapping `Image`, or by tinting one Ready image and keeping the sealed bar as a child. Prefer three images so Locked stays readable when the mark is muted.
6. Leave keybind pills, cooldown sweep, radial shade, and remaining-seconds text unchanged.
7. Skill1 art should follow the chosen power: Cinder Sweep, Volt Dash, or Frost Bolt. Skill2, Skill3, and Ultimate use the named marks in this pack when those slots are shown.
8. Starter cards can swap the text glyph for the Flame / Frost / Lightning Ready or Locked image.

No remote, contract, or timing change.

## Files

- `svg/` — 19 powers × 3 states
- `preview-sheet.png` — review sheet
- `generate_icons.py` — regenerates the SVGs from the theme tokens
- `render_preview.py` — regenerates the sheet

Regenerate:

```bash
python3 docs/design/power-icons/generate_icons.py
python3 docs/design/power-icons/render_preview.py
```

## Out of scope

- Luau HUD edits
- Asset upload
- Merge
- Changing Astra’s file ownership
