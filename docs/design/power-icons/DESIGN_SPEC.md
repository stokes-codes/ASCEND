# Power activation icon redesign — concept spec

Status: **concept only**. Not wired into Luau. No Roblox upload. No Studio playtest.

The owner chose the engraved iron vector set. Revision 4.2 is the primary pack. It keeps revision 4: same chipped bezel, upper-left light, hatch and grain, asymmetric scenes, Ready ember rim, Cooldown radial shadow, and Locked chains with an iron strap. Inner art stays heavy, with bevels, highlight edges, cast shadows, and layered planes.

Revision 4.1 polished silhouettes that failed at 48 px. Revision 4.2 redraws Lightning only: a jagged upright zigzag with two thinner forks and a bright strike, in a restrained violet-white. The revision 4.1 Lightning read as a block.

Revision 2 masters stay in `archive/rev2/` for comparison. Revision 4 Ready masters stay in `archive/rev4/`. Revision 4.1 Lightning stays in `archive/rev4.1/`. Painted revision 3 is archived in `archive/painted-rev3/` and is not the chosen direction. The first SVGs stay in `svg-v1/`. Upload copies live in `export/`.

This pack is review art for the HUD ability buttons. It follows `src/client/UI/Slice0UITheme.luau`. It does not copy Diablo IV or any other game. Astra remains the owner-assigned implementer for live HUD wiring.

## What the first pack got wrong

Verified against `preview-sheet-v1.png`:

- Each power was a centered clip-art glyph on the same rounded tile.
- Shapes were symmetric and geometric.
- Fills were flat, with one bright accent.
- Some marks were thin line art and others were filled plates.
- Flame, sword, ring, and hex lattice read as stock motifs.
- Locked used a small bar badge laid on top of the tile.

Revision 2 fixed the frame and the engraved language. The remaining weakness was thin inner art: Basic was a diagonal line, Parry was a circle and a bar, Static Needle was a hairline.

## Illustration language

One treatment for the set: **engraved iron relief**.

- Light comes from the upper left.
- Primary shapes have volume: a lit plane, a shaded plane, a highlight edge, and a cast shadow.
- Hatch stays inside the shape. Grain sits on the iron and in the well.
- Secondary marks — sparks, fragments, motion, impact — stay smaller than the main silhouette.
- Compositions are slightly asymmetric and often crop the well.
- Accent color is restrained and earthy. No neon, no bloom, no emoji flame, no single jewel dot as the identity.

The frame is an ASCEND bezel, not a rounded square:

- Chamfered iron plate with unequal corner cuts.
- A chip bitten from the upper-right iron.
- Four rivets of slightly different size.
- Inner lip carries a muted element tint: warm iron for Flame, cold iron for Frost, pale iron for Lightning, steel with a trace of gold for the shared actions.
- Ready adds a faint ember rim on the well.

## Palette

Values stay on `Slice0UITheme.paletteRgb`. Element color is secondary to the silhouette.

| Token | RGB | Use |
|---|---|---|
| `obsidian` | 10, 9, 12 | sheet and well |
| `charcoal` | 22, 20, 24 | sheet bands |
| `recess` / `shadow` | 6, 5, 8 / 8, 6, 10 | cooldown shade, locked darkening |
| `silver` / `silverDeep` | 186, 190, 198 / 92, 96, 108 | iron and blades |
| `pearl` / `ivory` | 236, 234, 228 / 246, 240, 228 | lit edges |
| `ember` / `gold` | 232, 122, 48 / 206, 168, 78 | Flame and Sweep, kept muted |
| `crimsonDeep` | 92, 18, 26 | Flame shadow |
| `sapphireDeep` | 20, 44, 92 | Frost and Lightning shadow |
| `locked` | 86, 80, 96 | chains and seal strap |
| `slate` / `muted` | 36, 33, 40 / 156, 152, 160 | stone and worn cloth |

## Scenes

All 19 powers share the same craft. Silhouette still has to read at 48 px and in grayscale, and each mark has to stay distinct from the others.

| Power | Scene | 48 px read |
|---|---|---|
| Flame | Uneven fire rising from a hatched brazier, tallest tongue off-center | Vertical fire mass |
| Frost | Three unequal shards breaking from a cracked slab, one shard in shadow | Tall crystal cluster |
| Lightning | Jagged upright zigzag, two thinner forks, bright strike | Forked zigzag |
| Basic | Heavy blade with fuller, long crossguard, grip and pommel, slash crescent | Diagonal sword plus arc |
| Dodge | Cloak cropped on the left, hood, three unequal cuts, shoulder leading right | Rightward motion |
| Parry | Worn ward ring, blade catching the rim, chunky spark burst at the catch | Ring plus spark |
| Block | Shield with thickness, ridge, worn boss, impact scar on the lit side | Broad shield mass |
| Sweep | Two tapered blades crossing over a burning arc that leaves the right rim | X over a crescent |
| Hearthstep | Ember-lit boot with a bright sole and two trailing footprints | Boot mass |
| Pyre Ring | Thick burning ring with unequal tongues | Ring of fire |
| Ashen Verdict | Sword planted in a stone plate, ember burst at the strike | Upright sword |
| Volt Dash | Wide travel bolt with afterimage streaks | Diagonal zigzag |
| Static Needle | Upright needle through a round static halo, with orbiting sparks | Circle plus line |
| Chain Flash | Three iron links joined by thick electric hops | Linked rings |
| Stormstride | Stride bolt inside an orbital arc | Bolt in a ring |
| Frost Bolt | Chunky low-angle crystal arrowhead with a frost trail | Horizontal arrowhead |
| Rime Field | Large ice plates under a broken frost arc | Scattered plates |
| Iceguard | Ice-clad shield with large side crystals and a crown shard | Spiked shield |
| Stillheart | Faceted heart with a stilling spike | Heart mass |

## State rules

**Ready.** Full engraved detail. Faint ember rim on the well. Key label stays outside the icon.

**Cooldown.** The icon is desaturated and darkened. A radial shadow sweeps from 12 o'clock across the well. The silhouette stays readable. The HUD can still draw its own seconds label.

**Locked.** The whole icon is darkened. Chain links and a riveted iron strap are drawn into the lower bezel. There is no separate badge floating over the art. The power remains recognizable.

Stun stays a HUD fade. It is not a fourth master.

## Export sizes

| Use | Size | File |
|---|---|---|
| Master | 512×512 PNG | `png/512/<power>-<state>.png` |
| Upload / HUD source | 256×256 PNG | `png/256/<power>-<state>.png` |
| SVG wrapper | 512 SVG around the 512 PNG | `svg/<power>-<state>.svg` |
| Mobile check | 48×48 | shown on the preview sheet |
| Preview | sheet | `preview-sheet.png` |

Transparent outside the bezel. The painter `paint_icons.py` plus `rev4_scenes.py` is the source of truth. SVG files wrap the engraved PNG masters, because flat SVG fills cannot carry the hatch, grain, and bevels.

## Roblox wiring (proposal only)

After Joshua approves a set, and only on the branch that owns the HUD files:

1. Claude uploads the 256 px PNGs in `export/`. Record asset ids in `export/manifest.json`. Do not upload from this concept branch.
2. Astra wires the filled ids into the HUD. Keep action ids and keybinds.
3. Show the matching state image in the existing ability slot. Fall back to the current Frame icon if an id is missing.
4. Leave keybind pills and the seconds label in place. The cooldown master already carries a sweep, so the HUD sweep can stay subtle or be reduced after a Studio check.

No remote, contract, or timing change.

## Files

- `png/512/` and `png/256/` — revision 4.2 engraved masters
- `svg/` — revision 4.2 SVG wrappers
- `preview-sheet.png` — revision 4.2 sheet, with a revision 2 hero comparison, the 4.1 before/after row, and a Lightning 4.1 vs 4.2 row
- `export/` — 256 px upload copies, `manifest.json`, and `UPLOAD.md`
- `paint_icons.py` — bezel, states, and export
- `rev4_scenes.py` — engraved inner scenes
- `render_preview.py` — preview sheet
- `archive/rev2/` — revision 2 engraved masters
- `archive/rev4/` — revision 4 ready masters used for the before row
- `archive/rev4.1/` — revision 4.1 Lightning masters
- `archive/painted-rev3/` — painted revision 3, archived
- `preview-sheet-v1.png` — first pack
- `svg-v1/` — first-pack SVGs

```bash
python3 docs/design/power-icons/paint_icons.py
python3 docs/design/power-icons/render_preview.py
```

## Out of scope

- Luau HUD edits
- Asset upload
- Merge
- Changing Astra’s file ownership
