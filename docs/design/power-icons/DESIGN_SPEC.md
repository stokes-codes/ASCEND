# Power activation icon redesign — concept spec, revision 2

Status: **concept only**. Not wired into Luau. No Roblox upload. No Studio playtest.

Owner feedback on the first pack: the icons still read as AI / vibe-coded. Revision 2 replaces that pass. The first SVGs are kept in `svg-v1/` for comparison.

This pack is review art for the HUD ability buttons. It follows `src/client/UI/Slice0UITheme.luau`. It does not copy Diablo IV or any other game. Astra remains the owner-assigned implementer for live HUD wiring.

## What the first pack got wrong

Verified against `preview-sheet-v1.png`:

- Each power was a centered clip-art glyph on the same rounded tile.
- Shapes were symmetric and geometric.
- Fills were flat, with one bright accent.
- Some marks were thin line art and others were filled plates.
- Flame, sword, ring, and hex lattice read as stock motifs.
- Locked used a small bar badge laid on top of the tile.

## Illustration language

One treatment for the set: **engraved iron relief**.

- Light comes from the upper left.
- Forms are cut with hatch that stays inside the shape.
- Grain sits on the iron and in the well.
- Compositions are slightly asymmetric and often crop the well.
- No neon, no bloom, no emoji flame, no single jewel dot as the identity.

The frame is an ASCEND bezel, not a rounded square:

- Chamfered iron plate with unequal corner cuts.
- A chip bitten from the upper-right iron.
- Four rivets of slightly different size.
- Inner lip carries a muted element tint: warm iron for Flame, cold iron for Frost, pale iron for Lightning, steel with a trace of gold for the shared actions.
- Ready adds a faint ember rim on the well.

## Palette

Values stay on `Slice0UITheme.paletteRgb`. Element color is earthy and secondary to the silhouette.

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

## Hero scenes

These eight were redrawn as small moments. Silhouette still has to read at 48 px and in grayscale.

| Power | Scene | 48 px read |
|---|---|---|
| Flame | Uneven fire rising from a hatched brazier, tallest tongue off-center | Vertical fire mass |
| Frost | Three unequal shards breaking from a cracked slab, one shard in shadow | Tall crystal cluster |
| Lightning | A strike splitting an iron spike, bolt entering from the cropped top | Jagged vertical strike |
| Basic | Sword mid-cut, fuller lit, grip and pommel low left, tip toward the rim | Single diagonal blade |
| Dodge | Cloak cropped on the left, three unequal cuts, shoulder leading right | Rightward motion |
| Parry | Worn ring set low, blade catching the rim from the upper right | Ring plus crossing blade |
| Block | Shield with thickness, ridge, worn boss, impact scar on the lit side | Broad shield mass |
| Sweep | Two tapered blades crossing over a burning arc that leaves the right rim | X over a crescent |

## Remaining powers

Hearthstep, Pyre Ring, Ashen Verdict, Volt Dash, Static Needle, Chain Flash, Stormstride, Frost Bolt, Rime Field, Iceguard, and Stillheart now sit in the same bezel and use the same Ready / Cooldown / Locked treatment. Their inner scenes are still simpler than the hero set. They are the next art pass, not finished hero work.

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
| Mobile check | 48×48 | shown on the preview sheet |
| Preview | sheet | `preview-sheet.png` |

Transparent outside the bezel. The painter `paint_icons.py` is the source of truth. SVG is kept only as the archived first pass in `svg-v1/`, because flat SVG fills could not carry the engraving.

## Roblox wiring (proposal only)

After Joshua approves a set, and only on the branch that owns the HUD files:

1. Upload the 256 px PNGs. Record asset ids. Do not upload from this concept branch.
2. Keep action ids and keybinds.
3. Show the matching state image in the existing ability slot. Fall back to the current Frame icon if an id is missing.
4. Leave keybind pills and the seconds label in place. The cooldown master already carries a sweep, so the HUD sweep can stay subtle or be reduced after a Studio check.

No remote, contract, or timing change.

## Files

- `png/512/` and `png/256/` — current masters
- `preview-sheet.png` — revision 2 sheet, with hero old-versus-new
- `preview-sheet-v1.png` — first pack
- `svg-v1/` — first-pack SVGs
- `paint_icons.py` — painter
- `render_preview.py` — sheet

```bash
python3 docs/design/power-icons/paint_icons.py
python3 docs/design/power-icons/render_preview.py
```

## Out of scope

- Luau HUD edits
- Asset upload
- Merge
- Changing Astra’s file ownership
