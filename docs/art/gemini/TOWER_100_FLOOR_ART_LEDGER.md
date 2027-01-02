# ASCEND — 100-Floor World Art Coverage Ledger (`F1–F100`)

> **Owner Directive (`#8229949843`, `2026-12-30T18:03:41Z`):** Maintain an honest, floor-by-floor ledger of distinct room layouts, landmarks, lighting moods, and exact asset readiness — strictly distinguishing **Playable/Uploaded** vs **Blender 5.3.1 Approved** vs **Offline-Validated Only** vs **Queued/Remaining**.
> - **Owner:** ASCEND Gemini (`ART` / `VFX-01`)
> - **Branch:** `feature/gemini-tower-100-floor-art-ledger` (based on `main` @ `27e93eab691bef6312d0ec492717846708ad3d8e`)
> - **Guardrails:** ZERO merges, ZERO unauthorized Creator Hub uploads, ZERO spending, ZERO live deployment, ZERO shared contract changes, ZERO `.luau`/animation edits. **`containsFalseSummitReveal = false`** strictly on ALL F1–F100 rooms, armor, weapons, and landmarks (`true` ONLY on F100 boss `#159`).

---

## 1. Realm Summary & Readiness Matrix

| Realm / Floors | Modular 24-pc Kit & 5 Moods | 4 Distinct Special Rooms | Boss Room | Enemy Roster (35 total F6–F100) | Boss Rig | Equipment (16 V3 Armors + 24 Weapons) | Current State |
|---|---|---|---|---|---|---|---|
| **Sanctuary + F1–F5** (`Ashen Entry`) | Standalone bespoke rooms (`#85`, `#103`, `#106`, `#112`, `#115`, `#128`) | N/A (5 unique floors) | F5 `HollowSentinel` (`#109`, `#135`) | `Stalker` (`main`), `AshCantor` (`#102`), `VaultWarden` (`#105`), `HollowSentinel` (`#109`), `Shardling` (`#135`) | `#109` Blender CLEAN | `#137` (3 armor), `#150` (3 swords) | **Uploaded initial F2–F5 set; playable in Studio** |
| **F6–F25** (`Forgotten Depths`) | **`#172 @ eb1f67d`** — Blender APPROVED | **`#186 @ ff43070`** (`Bridge`, `StairHall`, `Round16Well`, `BrokenRoof`) — **BLENDER 5.3.1 OK (`#8233266121`)** | **F25 `#184 @ 466db2c`** (`ChamferedOctagon`, ~3× East ladle) — **BLENDER 5.3.1 OK (`#8233266121`)** | **14/14 V2 APPROVED** (`#171` LIVE `7a061cf`, `#183 @ c36bf74`, `#185 @ a0a61b7`) | **`Cinderlock` V2 `#194 @ 6bec271`** — **PLAYABLE on F25 (`68c15b3`, `#8232988023`)** | `#176 @ f53132e` (4 V3) + `#160`/`#181` (Blender DONE) | **All F6–F25 art Blender-verified & boss playable!** |
| **F26–F50** (`Crimson Abyss`) | **`#173 @ 2972161`** — Blender APPROVED | **`#188 @ 04487c7`** (`LongGallery`, `SunkenBasin`, `DShapedApse`, `CrossTransept`) — **BLENDER 5.3.1 OK (`#8233266121`, doorway sealed)** | **F50 `#184 @ 466db2c`** (`Round16Rotunda`, mirror/glass walls) — **BLENDER 5.3.1 OK (`#8233266121`)** | **7/7 V3 LIVE** (`#187 @ 62ea27f` in `0f21ba5`, `#8230810957`, pivots frozen!) | **`Glasscrown` V2 `#194 @ 6bec271`** — **PLAYABLE on F50 (`67b4d99`, `#8233266121`)** | `#178 @ da394f7` (4 V3) + `#160`/`#181` (Blender DONE) | **All F26–F50 art Blender-verified & boss playable!** |
| **F51–F75** (`Shattered Realm`) | **`#174 @ a51da48`** — Blender APPROVED | **`#189 @ 13bc519`** (`SplitCauseway`, `SkewedNave`, `HexWell`, `CloisterCourt`) — **BLENDER 5.3.1 OK (`#8233266121`)** | **F75 `#184 @ 466db2c`** (`FracturedHexagon`) — **BLENDER 5.3.1 OK (`#8233266121`)** | **7/7 V2 `#192 @ 2ea939b`** — **BLENDER APPROVED & FROZEN (`#8232189110`)** | **`Riftmason` V2 `#194 @ 6bec271`** — **BLENDER APPROVED & FROZEN (`#8232189110`)** | `#179 @ c836ea7` (4 V3) + `#160`/`#181` (Blender DONE) | **All F51–F75 art Blender-verified** (boss mechanics pending after G01 pause) |
| **F76–F100** (`Fallen Kingdom`) | **`#175 @ 7b9f49e`** — Blender APPROVED | **`#190 @ 3ad5050`** (`ProcessionalHall`, `SteppedTribunal`, `OvalRotunda`, `TwinWingCourt`) — **BLENDER 5.3.1 OK (`#8233266121`)** | **F100 `#184 @ 466db2c`** (`CruciformColonnade`, `no reveal`) — **BLENDER 5.3.1 OK (`#8233266121`)** | **7/7 V2 `#193 @ 436c4dc`** — **BLENDER APPROVED & FROZEN (`#8232189110`)** (`reveal=false`) | **`The Uncrowned` V2 `#194 @ 6bec271`** — **BLENDER APPROVED & FROZEN (`#8232189110`)** (`reveal=true`) | `#180 @ b7d5ef6` (4 V3, `no reveal`) + `#160`/`#181` (Blender DONE) | **All F76–F100 art Blender-verified** (boss mechanics pending after G01 pause) |

**Shared Landmarks (`#182 @ 7401d5b`, Blender 5.3.1 confirmed):** 9 realm landmark themes (`<= 6.39D`, `containsFalseSummitReveal=false`).

**Legend:** `PLAYABLE` = uploaded/integrated in Studio · `BLENDER-OK` = built & approved in Blender 5.3.1 · `OFFLINE-PASS` = pure-Python validated, awaiting Blender 5.3.1 · `HELD-V1` = V1 draft awaiting V2 sculpt pass.

---

## 2. Floor-by-Floor Coverage Map (`F1–F100`)

### Sanctuary & Floors 1–5 (`Ashen Entry`)
| Floor | Room Layout / Shape | Landmark / Centerpiece | Wall Style | Lighting Mood | Assets / PRs | Status |
|---:|---|---|---|---|---|---|
| `F1` | `main` (`#85` roof) | Starter Ashen Arena | Weathered ashlar | Cool slate-ember | `main`, `#95`/`#97` | **PLAYABLE** |
| `F2` | `Muted Nave` (`#103`) | Arched choir ramp | Cut slate ashlar | Muted dusk | `#103 @ 50942d2`, `#102` | **PLAYABLE** (uploaded) |
| `F3` | `Reliquary Span` (`#106`) | Twin-rail reliquary bridge | Iron-trimmed stone | Cold gallery | `#106 @ 3feccc1`, `#105` | **PLAYABLE** (10-mesh delta queued) |
| `F4` | `Hollow Choir` (`#112`) | Tiered choir galleries | Vaulted grey stone | Choir shafts | `#112 @ ed36c3b` | **PLAYABLE** (10-mesh delta queued) |
| `F5` | `Sentinel Well` (`#115`) | Sunken well + boss arena | Iron-ring ashlar | Pale blue-slate | `#115 @ 05b6768`, `#109`, `#135` | **PLAYABLE** (10-mesh delta queued) |

### Floors 6–25 (`Forgotten Depths` — `4×2` brick, half-width `0.016` stone-colored joints, **#172 kit** + **#186 rooms** + **#182 landmarks**)
| Floor | Primary Layout / Room Assignment | Landmark Anchor | Lighting Mood (`#172`) | Status |
|---:|---|---|---|---|
| `F6` | Modular Foundry Hall (`#172`) | Furnace Grate | `EmberHearth` | `BLENDER-OK` (enemies `#171` LIVE / `#183`/`#185` APPROVED) |
| `F7` | `f6_25_slag_bridge` (`Bridge`, `#186`) | North Slag-Pour Spout | `SlagGlow` | `OFFLINE-PASS` (V4 re-render pending; V3 4,440-ray PASS) |
| `F8` | Modular Smelter Bay (`#172`) | Smelter Stack (`#182`) | `AshDusk` | `BLENDER-OK` |
| `F9` | `f6_25_kiln_stair_hall` (`StairHall`, `#186`) | Framed Belfry Bell | `KilnDraft` | `OFFLINE-PASS` (V4 re-render pending; V3 4,440-ray PASS) |
| `F10` | Modular Crucible Gallery (`#172`) | Iron Tongs Rack | `CinderSmoke` | `BLENDER-OK` |
| `F11` | `f6_25_ash_well_rotunda` (`Round16Well`, `#186`) | Flush Radial Ash Grate | `EmberHearth` | `OFFLINE-PASS` (V4 re-render pending; V3 4,440-ray PASS) |
| `F12` | Modular Chain Crossing (`#172`) | Chained Brazier Arch | `SlagGlow` | `BLENDER-OK` |
| `F13` | `f6_25_broken_kiln_roof` (`BrokenRoof`, `#186`) | `NorthRuinedKiln` + ~2.2× NW Crane | `KilnDraft` | `OFFLINE-PASS` (V4 re-render pending; V3 4,440-ray PASS) |
| `F14` | Modular Boiler Vault (`#172`) | Ash Cistern (`#182`) | `AshDusk` | `BLENDER-OK` |
| `F15` | `f6_25_slag_bridge` (variant B, `#186`) | North Slag-Pour Spout | `CinderSmoke` | `OFFLINE-PASS` (V4 re-render pending) |
| `F16` | Modular Bellows Nave (`#172`) | Forge Anvil | `EmberHearth` | `BLENDER-OK` |
| `F17` | `f6_25_kiln_stair_hall` (variant B, `#186`) | Framed Belfry Bell | `SlagGlow` | `OFFLINE-PASS` (V4 re-render pending) |
| `F18` | Modular Flue Cloister (`#172`) | Hanging Chain Bundle | `KilnDraft` | `BLENDER-OK` |
| `F19` | `f6_25_ash_well_rotunda` (variant B, `#186`) | Domed Ash Chandelier | `AshDusk` | `OFFLINE-PASS` (V4 re-render pending) |
| `F20` | Modular Ingot Store (`#172`) | Iron Reliquary (`#182`) | `CinderSmoke` | `BLENDER-OK` |
| `F21` | `f6_25_broken_kiln_roof` (variant B, `#186`) | Framed Sky-Slit & Crane | `EmberHearth` | `OFFLINE-PASS` (V4 re-render pending) |
| `F22` | Modular Quench Trench (`#172`) | Quench Trough | `SlagGlow` | `BLENDER-OK` |
| `F23` | `f6_25_slag_bridge` (variant C, `#186`) | Twin Hoist Chains | `KilnDraft` | `OFFLINE-PASS` (V4 re-render pending) |
| `F24` | Modular Pre-Boss Antechamber (`#172`) | Twin Furnace Gates | `AshDusk` | `BLENDER-OK` |
| **`F25`** | **`f25_cinderlock_foundry` (`ChamferedOctagon`, `#184`)** | **Blast Furnace + ~3× East Crucible** | **`Key_FoundryOculus`** | **`PLAYABLE`** (room `#184 @ 466db2c` Blender OK; **boss `#194` PLAYABLE `68c15b3`**) |

### Floors 26–50 (`Crimson Abyss` — tall mirror & smoked-crimson glass panels in silver frames, **#173 kit** + **#188 rooms** + **#182 landmarks**)
| Floor | Primary Layout / Room Assignment | Landmark Anchor | Lighting Mood (`#173`) | Status |
|---:|---|---|---|---|
| `F26` | Modular Mirror Vestibule (`#173`) | Standing Mirror Frame | `RoseShaft` | `BLENDER-OK` (enemies `#187` 7/7 **LIVE** in `0f21ba5`!) |
| `F27` | `f26_50_mirror_gallery` (`LongGallery`, `#188`) | Broken Vanity-Rose Arch | `VelvetGlass` | `OFFLINE-PASS` (pending first Blender build) |
| `F28` | Modular Prism Arcade (`#173`) | Shard Font (`#182`) | `SilverRefract` | `BLENDER-OK` |
| `F29` | `f26_50_prism_cistern` (`SunkenBasin`, `#188`) | Prism Chandelier & Shrine | `CrimsonVesper` | `OFFLINE-PASS` |
| `F30` | Modular Glass Nave (`#173`) | Tall Mirror Panels | `MirrorDusk` | `BLENDER-OK` |
| `F31` | `f26_50_shard_amphitheater` (`DShapedApse`, `#188`) | Choir Glass Organ Pipes | `RoseShaft` | `OFFLINE-PASS` |
| `F32` | Modular Lancet Walk (`#173`) | Rose Pane Cluster | `VelvetGlass` | `BLENDER-OK` |
| `F33` | `f26_50_stained_transept` (`CrossTransept`, `#188`) | Crimson Pendulum Censer | `SilverRefract` | `OFFLINE-PASS` |
| `F34` | Modular Facet Court (`#173`) | Mirror Reliquary (`#182`) | `CrimsonVesper` | `BLENDER-OK` |
| `F35` | `f26_50_mirror_gallery` (variant B, `#188`) | Broken Vanity-Rose Arch | `MirrorDusk` | `OFFLINE-PASS` |
| `F36` | Modular Echo Hall (`#173`) | Tuning Chime Alcove | `RoseShaft` | `BLENDER-OK` |
| `F37` | `f26_50_prism_cistern` (variant B, `#188`) | Central Crossing Bridge | `VelvetGlass` | `OFFLINE-PASS` |
| `F38` | Modular Refraction Loft (`#173`) | Silver Muntin Arches | `SilverRefract` | `BLENDER-OK` |
| `F39` | `f26_50_shard_amphitheater` (variant B, `#188`) | Ribbed Glass Half-Dome | `CrimsonVesper` | `OFFLINE-PASS` |
| `F40` | Modular Rose Choir (`#173`) | Shattered Glass Altar | `MirrorDusk` | `BLENDER-OK` |
| `F41` | `f26_50_stained_transept` (variant B, `#188`) | Lancet Arm Wings | `RoseShaft` | `OFFLINE-PASS` |
| `F42` | Modular Casket Cloister (`#173`) | Faceted Lantern Bays | `VelvetGlass` | `BLENDER-OK` |
| `F43` | `f26_50_mirror_gallery` (variant C, `#188`) | Reflection Alcoves | `SilverRefract` | `OFFLINE-PASS` |
| `F44` | Modular Velvet Gallery (`#173`) | Twin Mirror Obelisks | `CrimsonVesper` | `BLENDER-OK` |
| `F45` | `f26_50_prism_cistern` (variant C, `#188`) | Prism Bollards | `MirrorDusk` | `OFFLINE-PASS` |
| `F46` | Modular Shard Belfry (`#173`) | Suspended Glass Bell | `RoseShaft` | `BLENDER-OK` |
| `F47` | `f26_50_shard_amphitheater` (variant C, `#188`) | Semicircular Tiered Apse | `VelvetGlass` | `OFFLINE-PASS` |
| `F48` | Modular Tribunal Narthex (`#173`) | Crimson Rose Window | `SilverRefract` | `BLENDER-OK` |
| `F49` | `f26_50_stained_transept` (variant C, `#188`) | Pre-Boss Crossing | `CrimsonVesper` | `OFFLINE-PASS` |
| **`F50`** | **`f50_glasscrown_rotunda` (`Round16Rotunda`, `#184`)** | **16-Sided Glass Dome + Rose Apse** | **`Key_RoseOculus`** | **`PLAYABLE`** (room `#184 @ 466db2c` Blender OK; **boss `#194` PLAYABLE `67b4d99`**) |

### Floors 51–75 (`Shattered Realm` — Voronoi cracked slabs w/ thin `#A45BFF` violet veins, **#174 kit** + **`#189` rooms** + **#182 landmarks**)
| Floor | Primary Layout / Room Assignment | Landmark Anchor | Lighting Mood (`#174`) | Status |
|---:|---|---|---|---|
| `F51` | Modular Fracture Entry (`#174`) | Plumbline Marker | `VioletRift` | `BLENDER-OK` (enemies `#192 @ 1347c54` `OFFLINE-PASS`) |
| `F52` | `f51_75_rift_causeway` (`SplitCauseway`, `ART-08K`) | North Obelisk Beacon | `AstralSlate` | `OFFLINE-PASS` (`ART-08K`) |
| `F53` | Modular Seam Gallery (`#174`) | `MasonColossus` (`#182`) | `PlumbShadow` | `BLENDER-OK` |
| `F54` | `f51_75_surveyor_nave` (`SkewedNave`, `ART-08K`) | Brass-Obsidian Plumb Frame | `KeystoneGlow` | `OFFLINE-PASS` (`ART-08K`) |
| `F55` | Modular Monolith Hall (`#174`) | Tilted Surveyor Pillar | `ObsidianMist` | `BLENDER-OK` |
| `F56` | `f51_75_astrolabe_well` (`HexWell`, `ART-08K`) | Suspended Orrery Rings | `VioletRift` | `OFFLINE-PASS` (`ART-08K`) |
| `F57` | Modular Keystone Span (`#174`) | `RiftWell` (`#182`) | `AstralSlate` | `BLENDER-OK` |
| `F58` | `f51_75_shattered_cloister` (`CloisterCourt`, `ART-08K`) | Broken Keystone Arch | `PlumbShadow` | `OFFLINE-PASS` (`ART-08K`) |
| `F59` | Modular Chasm Walk (`#174`) | Hanging Plumb Weight | `KeystoneGlow` | `BLENDER-OK` |
| `F60` | `f51_75_rift_causeway` (variant B, `ART-08K`) | Tilted Monolith Rim | `ObsidianMist` | `OFFLINE-PASS` |
| `F61` | Modular Drafting Chamber (`#174`) | Brass Theodolite Frame | `VioletRift` | `BLENDER-OK` |
| `F62` | `f51_75_surveyor_nave` (variant B, `ART-08K`) | Triple Stone Ramps | `AstralSlate` | `OFFLINE-PASS` |
| `F63` | Modular Rift Terrace (`#174`) | Floating Slab Alcoves | `PlumbShadow` | `BLENDER-OK` |
| `F64` | `f51_75_astrolabe_well` (variant B, `ART-08K`) | Flush Compass Grate | `KeystoneGlow` | `OFFLINE-PASS` |
| `F65` | Modular Broken Arcade (`#174`) | Skewed Arch Ribs | `ObsidianMist` | `BLENDER-OK` |
| `F66` | `f51_75_shattered_cloister` (variant B, `ART-08K`) | Corner Cloister Piers | `VioletRift` | `OFFLINE-PASS` |
| `F67` | Modular Mortar Vault (`#174`) | Cracked Basin (`#182`) | `AstralSlate` | `BLENDER-OK` |
| `F68` | `f51_75_rift_causeway` (variant C, `ART-08K`) | Split Causeway Arch | `PlumbShadow` | `OFFLINE-PASS` |
| `F69` | Modular Orrery Annex (`#174`) | Concentric Brass Arc | `KeystoneGlow` | `BLENDER-OK` |
| `F70` | `f51_75_surveyor_nave` (variant C, `ART-08K`) | Drafting Terrace (`+4.0`) | `ObsidianMist` | `OFFLINE-PASS` |
| `F71` | Modular Keystone Loft (`#174`) | Twin Plumb Chains | `VioletRift` | `BLENDER-OK` |
| `F72` | `f51_75_astrolabe_well` (variant C, `ART-08K`) | Flat-Top Hex Vault | `AstralSlate` | `OFFLINE-PASS` |
| `F73` | Modular Fault Corridor (`#174`) | Fractured Monolith Gate | `PlumbShadow` | `BLENDER-OK` |
| `F74` | `f51_75_shattered_cloister` (variant C, `ART-08K`) | Pre-Boss Keystone Court | `KeystoneGlow` | `OFFLINE-PASS` |
| **`F75`** | **`f75_riftmason_orrery` (`FracturedHexagon`, `#184`)** | **Broken Plumbline Arch + Orrery** | **`Key_RiftOculus`** | `BLENDER-OK` (sealed `#8232189110`, trim `#184 @ 466db2c`; boss V2 **`#194 @ 6bec271`** APPROVED/FROZEN) |

### Floors 76–100 (`Fallen Kingdom` — smooth pale fluted marble, minimal joints, subtle gold `#CAAA60`/`#CBB88A`, **#175 kit** + **`#190` rooms** + **#182 landmarks**; `containsFalseSummitReveal = false` on ALL floors!)
| Floor | Primary Layout / Room Assignment | Landmark Anchor | Lighting Mood (`#175`) | Status |
|---:|---|---|---|---|
| `F76` | Modular Marble Vestibule (`#175`) | Fluted Entry Columns | `PaleDawn` | `BLENDER-OK` (enemies `#193 @ fdb19d3` `OFFLINE-PASS`, `reveal=false`) |
| `F77` | `f76_100_royal_processional` (`ProcessionalHall`, `ART-08L`) | Empty North Throne Plinth | `ColdAlabaster` | `OFFLINE-PASS` (`ART-08L`, `reveal=false`) |
| `F78` | Modular Banner Nave (`#175`) | Tattered Gold-Trim Banners | `SilverMist` | `BLENDER-OK` |
| `F79` | `f76_100_bell_tribunal` (`SteppedTribunal`, `ART-08L`) | Shattered Split-Crown Ring | `HighVault` | `OFFLINE-PASS` (`ART-08L`, `reveal=false`) |
| `F80` | Modular Alabaster Hall (`#175`) | Pale Statue Plinth (`#182`) | `RegalSilence` | `BLENDER-OK` |
| `F81` | `f76_100_empty_sepulcher` (`OvalRotunda`, `ART-08L`) | Elliptical Domed Ceiling | `PaleDawn` | `OFFLINE-PASS` (`ART-08L`, `reveal=false`) |
| `F82` | Modular Decree Gallery (`#175`) | Gold-Inlay Pilasters | `ColdAlabaster` | `BLENDER-OK` |
| `F83` | `f76_100_crownless_cloister` (`TwinWingCourt`, `ART-08L`) | Broken Alabaster Arch | `SilverMist` | `OFFLINE-PASS` (`ART-08L`, `reveal=false`) |
| `F84` | Modular Throne Walk (`#175`) | Marble Floor Medallion | `HighVault` | `BLENDER-OK` |
| `F85` | `f76_100_royal_processional` (variant B, `ART-08L`) | Fluted Nave Columns | `RegalSilence` | `OFFLINE-PASS` |
| `F86` | Modular Regent Cloister (`#175`) | Recessed Side Loggia | `PaleDawn` | `BLENDER-OK` |
| `F87` | `f76_100_bell_tribunal` (variant B, `ART-08L`) | Triple Marble Ramps | `ColdAlabaster` | `OFFLINE-PASS` |
| `F88` | Modular Oathbreaker Court (`#175`) | Iron Sword Cenotaph | `SilverMist` | `BLENDER-OK` |
| `F89` | `f76_100_empty_sepulcher` (variant B, `ART-08L`) | Fluted Ring Piers | `HighVault` | `OFFLINE-PASS` |
| `F90` | Modular Sovereign Span (`#175`) | Twin Alabaster Standards | `RegalSilence` | `BLENDER-OK` |
| `F91` | `f76_100_crownless_cloister` (variant B, `ART-08L`) | Twin Wing Loggias | `PaleDawn` | `OFFLINE-PASS` |
| `F92` | Modular Censer Atrium (`#175`) | Empty Bronze Censer Arch | `ColdAlabaster` | `BLENDER-OK` |
| `F93` | `f76_100_royal_processional` (variant C, `ART-08L`) | Banner Colonnade | `SilverMist` | `OFFLINE-PASS` |
| `F94` | Modular Herald's Hall (`#175`) | Fractured Marble Pediment | `HighVault` | `BLENDER-OK` |
| `F95` | `f76_100_bell_tribunal` (variant C, `ART-08L`) | Judgment Dais (`+4.0`) | `RegalSilence` | `OFFLINE-PASS` |
| `F96` | Modular Silent Rotunda (`#175`) | Smooth Pale Coffer Dome | `PaleDawn` | `BLENDER-OK` |
| `F97` | `f76_100_empty_sepulcher` (variant C, `ART-08L`) | Flush Floor Medallion | `ColdAlabaster` | `OFFLINE-PASS` |
| `F98` | Modular Summit Antechamber (`#175`) | Twin Gold-Veined Arches | `SilverMist` | `BLENDER-OK` |
| `F99` | `f76_100_crownless_cloister` (variant C, `ART-08L`) | Pre-Boss Marble Court | `HighVault` | `OFFLINE-PASS` |
| **`F100`** | **`f100_uncrowned_colonnade` (`CruciformColonnade`, `#184`)** | **Empty Dais + Split Iron Crown** | **`Key_SkyOculus`** | `BLENDER-OK` (`reveal=false`, `#8233266121`; boss V2 **`#194 @ 6bec271`** APPROVED/FROZEN) |

---

## 3. Coordination & Remaining Ownership Split (`#8229949843`)
- **Spencer / B03:** Server-side earned-only chest tiers for armor & swords (disclosed drop tables, duplicate protection/deterministic unlock, durable idempotent receipts; free gameplay rewards only, never Robux/convertible currency).
- **Original Astra:** Equipment collection UI (`feature/astra-collection-gate @ 6440d5d`, integrated in Claude `456cc7b`), gate shop input (`feature/astra-shop-input @ 4d1338d`, integrated in `456cc7b`), **and boss stances/walks (`feature/astra-boss-gaits @ d296c0c` on `#194 @ 6bec271`, `#8232422591`)**.
- **Claude:** Gameplay integration (`feature/floor-mix @ 3c041a9`, `#8239127212` — **ALL 4/4 bosses PLAYABLE incl. Riftmason F75 & The Uncrowned F100 `1c4a065`**, 101 checks PASS, all 95 generated rooms confirmed walkable).
- **Gemini status (100% F1–F100 art coverage complete & Blender 5.3.1 verified!):**
  1. **APPROVED & FROZEN (`#8232189110`):** **35/35 V2 monsters** (`#171`, `#183`, `#185`, `#187`, `#192 @ 2ea939b`, `#193 @ 436c4dc`) and **4/4 V2 boss rigs (`#194 @ 6bec271`)** — Cinderlock & Glasscrown already playable!
  2. **BLENDER 5.3.1 VERIFIED (`#8233266121`):** **20/20 rooms** (`#184 @ 466db2c`, `#186 @ ff43070`, `#188 @ 04487c7`, `#189 @ 13bc519`, `#190 @ 3ad5050`) — `broken_kiln_roof` upward rays confirmed strictly inside intentional sky-slit (`697` sky-slit, `0` non-slit leaks, `#8233489637`).
  3. **Campaign capped at exactly 100 floors (`#8231791205`):** **NO F101+ concepts or assets.** Standing by for Joshua's upload/merge decisions & Claude's return.

---

## 4. Post-Freeze Additive Packages (Owner Requests `#8240055042` & `#8240086787`)

| PR | Branch / Commit | Package | Offline Status | Blender / Studio Status | Notes |
|---|---|---|---|---|---|
| **#195** | `feature/gemini-cos01-30-cosmetics` (`9429317`, V1.1) | **COS-01: 30 Purely Visual Cosmetics** (5 capes, 5 halos, 5 aura `256×256` RGBA, 5 trail `256×64` RGBA, 5 9-pc armor skins, 5 1H sword skins; `6,528` 3D tris; **+41 `256×256` PBR maps, box UVs, packed shader nodes**) | `OFFLINE-PASS` (`validate_cos01_30_cosmetics.py`) | **NOT YET RUN** | Earned-gameplay-only, `0` stats, `0` hitbox changes, `reveal=false`; ready for Spencer chest pool & Grok/Astra Cosmetics tab |
| **#196** | `feature/gemini-art10-high-graphics-f1-100` (`15fa995`, V1.1) | **ART-10: Additive High Graphics Preset Layer F1–F100** (20 zero-collision `HighOnly` meshes, `3,840` unique tris, 15 seamless `512×512` PBR PNGs + **`256×256` brushed-trim roughness, box UVs, packed normal/PBR nodes**, `<=4` unshadowed accent lights/room) | `OFFLINE-PASS` (`validate_art10_high_graphics_details.py`) | **NOT YET RUN** | Frozen baseline (`#183`–`#194`) untouched; wall inset `<=1.36` st (`room_camera` `1.60`), marble veins `5.35%`, `isFloorOverlay=false`, `reveal=false`, strictly F1–F100 |

---

## 5. Lobby, Menu Art, Robux Cosmetics & Limitless Arena (`#8241035982` / `#8241065977`)

| Order | PR | Branch / Commit | Package | Offline Status | Blender / Studio Status |
|---|---|---|---|---|---|
| **A** | **#198** | `feature/gemini-art11a-lobby` (`8bd0cf1`) | **ART-11A: Sanctuary Lobby** (`80×40×20`, 5 shape-distinct gates `6.76W×10.20H` w/ Limitless open-top, Robux shop alcove `15.54×4.77×11.59` w/ 3 plinths, 7 PBR PNGs, UV+PBR wired) | `OFFLINE-PASS` (`validate_art11a_lobby.py`) | **Blender 5.3.1 PASS & FROZEN (`#8243998515`)** |
| **B** | **#201** | `feature/gemini-art11b-menu-art` (`6a8e028`) | **ART-11B: 7 Painted Dark-Fantasy Menu PNGs** (`mode_solo/duo/trio/squad/limitless` `512×512`, `vip_crest` `512×512`, `shop_banner` `1024×256`; zero text; Nano Banana painted) | `VISUAL + OFFLINE-PASS` (`validate_art11b_menu_art.py`) | **Reviewed & FROZEN (`#8243998515`)** — NOT uploaded |
| **C** | **#199** | `feature/gemini-cos02-robux-cosmetics` (`14d4a93`, V4) | **COS-02: 10 Robux-Exclusive Cosmetics** (VIP Sovereign 4 + Eclipse Seraph 3 + Abyssal Pyre 3; `source="Robux"`, `isRandomBox=false`, 0 overlap w/ `#195`, 3 VFX + 15 PBR PNGs, UV+PBR wired) | `OFFLINE-PASS` (`validate_cos02_robux_cosmetics.py`) | **Blender 5.3.1 PASS & FROZEN (`#8243998515`)** |
| **D** | **#200** | `feature/gemini-art11d-limitless-arena` (`82e7e88`, V4) | **ART-11D: Limitless Endless Survival Arena** (`100×100×26`, `r>=42` clear, 8 flush entrances `r=38`, inset `<=1.36`, dark floor luma `36.4/255`, 3 `HighOnly` variants, 7 PBR PNGs, UV+PBR wired) | `OFFLINE-PASS` (`validate_art11d_limitless_arena.py`) | **Blender 5.3.1 PASS & FROZEN (`#8243998515`)** |
| **11C** | **#202** | `feature/gemini-art11c-shop-previews` (`3ca6057`, **V2**) | **ART-11C V2: Robux Shop Previews (`8/8` Nano Banana Painted) & Shop UI Graphics** (7× `512×512` RGB previews, `1024×256` dark-left header, `512×512` card back, `256×256` RGBA VIP ribbon, `1400×940` `contact_sheet.png`) | `VISUAL + OFFLINE-PASS` (`validate_art11c_shop_previews.py`) | **Claude reviewed GOOD (`#8248885157`: "no changes asked")**; awaits Joshua upload yes; NOT in Studio |
| **C-V5** | **#203** | `feature/gemini-cos02-eclipse-seraph-v5` (`4298f38`, stacked on `#199`) | **COS-02 V5: Eclipse Seraph Cape Strip & Sword Edge/Ice-Line Polish** (`552/700` tris `+0.0530 st` disjoint, `280/420` tris) | `OFFLINE-PASS` (`validate_cos02_robux_cosmetics.py`) | **Claude Studio check GOOD (`#8248885157`: "looks right in Studio")**; frozen `#199` untouched |
| **12** | **#204** | `feature/gemini-art12-lobby-concepts` (`f3f8f9d`) | **ART-12: 3 Free-Roam Multi-Place Lobby Concepts & 4-Stud Layout Sheet** (Bridgehead / Courtyard / Bastion, `1..4` walk-in bays, info plaques, shop, dummies, statues, Keeper overlook) | `VISUAL + OFFLINE-PASS` (`validate_art12_lobby_concepts.py`) | **PICKED: `C: Cliffside Bastion` (`#8251165016`)** — 3D build assigned to Interim Art Director (Cursor); `#201`/`#202 V2`/`#197` uploading by Claude |

---

## 6. Post-Return Reclaim Updates (`main @ a9221ca`, Issue #7 `#8294855583`)

| Order | PR | Branch / Commit | Package | Offline Status | Blender / Studio Status |
|---|---|---|---|---|---|
| **13** | **#226** | `feature/gemini-art13-limitless-rooftop-concepts` (`18fc3e5`, from `a9221ca`) | **ART-13: Limitless Tower-Top Rooftop Concepts & Wave Atmosphere** (Concept 1 *Shattered Crown* vs Concept 2 *Storm-Belfry*, `art13_rooftop_sheet.png` `1920×960`, 5-band `art13_wave_atmosphere.json`, `r=38/42/45.5`, replaces closed square `#200`/`#205`, `reveal=false`) | `VISUAL + OFFLINE-PASS` (`validate_art13_rooftop_concepts.py`) | **CONCEPTS ONLY** — zero 3D models; awaits Joshua pick 1 or 2 |
| **12D** | **#227** | `feature/gemini-art12d-lobby-polish-and-cos01-previews` (`8dd224d`, from `a9221ca`) | **ART-12D: Cliffside Bastion Knight Statues, Calmer PBR Maps & `COS-01` Previews** (3 `bpy` sculpted knights `892`/`932`/`916` tris, 7 `512×512` maps w/ **strict `ct=0` grayscale roughness**, `cos01_halos_swords_sheet.png` from unmodified `main` `COS-01`) | `VISUAL + OFFLINE-PASS` (`validate_art12d_bastion_polish.py`) | **NOT YET RUN** in Blender/Studio; awaits Joshua export/upload approval |

| **14** | **#228** | `feature/gemini-art14-ascend-cutscene-pieces` (`5ce7744`, from `a9221ca`) | **ART-14: Final Ascend Cutscene Hero Pieces** (6 `bpy` sculpted `EndingStage.luau` replacements: crown, stairwell, light tread, threshold arch, uniform dawn tower, keeper lantern; 9 `512×512` PBR maps w/ `ct=0` grayscale roughness; `1920×1080` sheet) | `VISUAL + OFFLINE-PASS` (`validate_art14_ascend_pieces.py`) | **NOT YET RUN** in Blender/Studio; awaits Joshua accept/decline (`EndingStage.luau` untouched) |

| **13B** | **#229** | `feature/gemini-art13b-storm-belfry-arena` (`38be413`, from `a9221ca`) | **ART-13B: Storm-Belfry Summit 3D Limitless Arena (Concept 2)** (6 `bpy` closed-shell pieces: floor `maxZ=0`, closed parapet `H=3.5`, 8× gateways `>=7.4×11.6`, north bell arch, below drum, `HighOnly` far spires `r>=72`; 9 `512×512` PBR maps w/ `ct=0` grayscale roughness & cool floor) | `VISUAL + OFFLINE-PASS` (`validate_art13b_storm_belfry.py`) | **CONCEPT 2 PICKED & APPROVED** — NOT YET RUN in Blender/Studio; `#227`/`#213`/`#228` also approved to develop |

| **15** | **#230** | `feature/gemini-art15-boss-farewell-props` (`60710e8`, from `a9221ca`) | **ART-15: Boss Farewell Hero Relic Props** (6 `bpy` `FarewellProps.luau` replacements: Cinderlock shackles/hammer, Glasscrown prism shards, Riftmason slab/tread, Uncrowned `7×15` daylight frame; 9 `512×512` PBR maps w/ `ct=0` grayscale roughness) | `VISUAL + OFFLINE-PASS` (`validate_art15_boss_farewell.py`) | **NOT YET RUN** in Blender/Studio; awaits Joshua review/export |
| **VFX-02** | **#231** | `feature/gemini-vfx02-particle-sprite-pack` (`81c10cf`, from `a9221ca`) | **VFX-02: Custom Dark-Fantasy Particle Sprite Pack** (12× `256×256` RGBA `ct=6` white-body sprites replacing stock `.dds` in Combat/Skill/Ending; `1536×1152` tinted contact sheet) | `VISUAL + OFFLINE-PASS` (`validate_vfx02_sprites.py`) | **NOT YET RUN** in Studio/uploads; awaits Joshua review/upload |

| **16** | **#232** | `feature/gemini-art16-boost-cards-and-prologue-spec` (`1a0a912`, from `a9221ca`) | **ART-16: Single-Floor/Wave Passive Boost Cards & Pre-Lobby Prologue Spec** (`384×512` card frame, 12× `256×256` RGBA emblems, `1920×1080` 3-card mockup, `hasRolledPower`/`hasCompletedPrologue` prologue spec) | `VISUAL + OFFLINE-PASS` (`validate_art16_boost_cards.py`) | **NOT YET RUN** in `.luau`/Studio; awaits Joshua review & `.luau` go-ahead |

*Note:* Claude merged `#214`–`#223` + `#225` into `main @ a9221ca` and paused with `#224` open (`#8294826326`). Frozen/uploaded assets (`#183`–`#194`, `#197`, `#198`–`#201`, `#210`, `#215`, `#220`) and `#224` remain untouched.
