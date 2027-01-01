# ASCEND audio license ledger

Round 2 wiring on `feature/sfx-01-round2`. Nothing was uploaded. Playable IDs are existing Roblox Creator Store ProSoundEffects assets, plus leftover built-in UI hover/close clips.

Policy: Roblox Creator Store library (usable by `rbxassetid://` without a new upload) and verified CC0 Freesound layers in the approved masters. The layered masters are not uploaded: since 2027-01-01 `src/client/Audio/Layers.luau` plays the layers listed below live, by their own store ids, on Joshua's word ("Yes, build them"). Only when a cue has no mix there does its single store sound play. Two differences from the masters: a store sound cannot play backwards, so a reversed layer swells instead, and the Freesound layers, which have no store id, are replaced by 9114858583 (ice) and 9118747853 (wind).

| Cue | Asset ID | Source | License | Status |
|---|---|---|---|---|
| BasicSwing1 | `rbxassetid://9119749498` | Sword Swishes 1 | Roblox Creator Store License (free for Roblox experiences) | existing catalog clip |
| BasicSwing2 | `rbxassetid://9119750035` | Sword Swishes 2 | Roblox Creator Store License (free for Roblox experiences) | existing catalog clip |
| BasicSwing3 | `rbxassetid://9119750537` | Sword Whip 101 | Roblox Creator Store License (free for Roblox experiences) | existing catalog clip |
| Skill1Swing | `rbxassetid://9114428742` | Fireball Burning Whoosh By 1 | Roblox Creator Store License (free for Roblox experiences) | legacy; unused by Round 2 skill routing |
| HitKill | `rbxassetid://9119745892` | Sword Duel 102 | Roblox Creator Store License (free for Roblox experiences) | existing catalog clip |
| PlayerHurt | `rbxassetid://9117969687` | Punch Kit Beefy Hit 2 | Roblox Creator Store License (free for Roblox experiences) | existing catalog clip |
| BlockRaise | `rbxassetid://9119742469` | Sword Draw Clang Unsheathing Two Sabers 2 | Roblox Creator Store License (free for Roblox experiences) | existing catalog clip |
| BlockClang | `rbxassetid://9119747485` | Sword Long Metallic Ring Decay 3 | Roblox Creator Store License (free for Roblox experiences) | existing catalog clip |
| ParryWindow | `rbxassetid://9119743543` | Sword Draw Clang Unsheathing Two Sabers 15 | Roblox Creator Store License (free for Roblox experiences) | existing catalog clip |
| ParryFail | `rbxassetid://9119748903` | Sword Slide Into Scabbard 1 | Roblox Creator Store License (free for Roblox experiences) | existing catalog clip |
| DodgeWhoosh | `rbxassetid://9120701845` | Whoosh Bys Fast Passing Swooshes Tubular 2 | Roblox Creator Store License (free for Roblox experiences) | existing catalog clip |
| StalkerDeath | `rbxassetid://9114038441` | Demon Scream By Pained Screeches Wheezing 4 | Roblox Creator Store License (free for Roblox experiences) | fallback death for unknown enemies |
| VictoryStinger | `rbxassetid://9113802971` | Church Bell 1 | Roblox Creator Store License (free for Roblox experiences) | existing catalog clip |
| DefeatStinger | `rbxassetid://9120705982` | Whoosh Explosion 1 | Roblox Creator Store License (free for Roblox experiences) | existing catalog clip |
| UiHover | `rbxasset://sounds/clickfast.wav` | Roblox built-in clickfast.wav | Roblox engine built-in | placeholder UI hover |
| UiClose | `rbxasset://sounds/switch.wav` | Roblox built-in switch.wav | Roblox engine built-in | placeholder UI close |
| Floor1Ambience | `rbxassetid://9125351901` | Afterworld Ambience Weird Rumbling Ambience | Roblox Creator Store License (free for Roblox experiences) | existing catalog clip |
| FlameCinderSweep | `rbxassetid://9114446852` | Fire Whoosh 15 (SFX) (`9114446852`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| FlameCinderSweep2 | `rbxassetid://9114446277` | Fire Whoosh 6 (SFX) (`9114446277`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| FlameHearthstep | `rbxassetid://9114428748` | Fireball Burning Whoosh By 2 (SFX) (`9114428748`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| FlamePyreRing | `rbxassetid://9112780561` | Fire Whoosh 1 (SFX) (`9112780561`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| FlameAshenVerdict | `rbxassetid://9114428742` | Fireball Burning Whoosh By 1 (SFX) (`9114428742`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| FrostBolt | `rbxassetid://9126229255` | Whoosh By Fast Airy Swooshing Whipping Thuds (SFX) (`9126229255`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| FrostBolt2 | `rbxassetid://9126229255` | Whoosh By Fast Airy Swooshing Whipping Thuds (SFX) (`9126229255`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| FrostRimeField | `rbxassetid://9112796414` | Ice Cracking And Splintering 1 (SFX) (`9112796414`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| FrostIceguard | `rbxassetid://9114855870` | Ice Block Drop To Concrete Shatter 1 (SFX) (`9114855870`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| FrostStillheart | `rbxassetid://9120769331` | Wind Whoosh Sonic Boom Low End Impact 1 (SFX) (`9120769331`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| LightningVoltDash | `rbxassetid://9116275998` | Lightning Flashes Quick Electrical Bursts 13 (SFX) (`9116275998`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| LightningVoltDash2 | `rbxassetid://9116274415` | Lightning Flashes Quick Electrical Bursts 36 (SFX) (`9116274415`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| LightningStaticNeedle | `rbxassetid://9114246318` | Electricity Static 1 (SFX) (`9114246318`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| LightningChainFlash | `rbxassetid://9116276946` | Lightning Flashes Quick Electrical Bursts 21 (SFX) (`9116276946`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| LightningStormstride | `rbxassetid://9120016037` | Thunder Cracks Big Rumbling Blasts Booming 1 (SFX) (`9120016037`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| HitImpact | `rbxassetid://9119746759` | Sword Hit 3 (SFX) (`9119746759`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| HitImpact2 | `rbxassetid://9119746592` | Sword Hit 2 (SFX) (`9119746592`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| HitImpact3 | `rbxassetid://9119746751` | Sword Hit 4 (SFX) (`9119746751`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| HitImpact4 | `rbxassetid://9119028721` | Sever Metal Hit 2 (SFX) (`9119028721`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| ParryClang | `rbxassetid://9119072660` | Shield Clang As Hit Metal Sword Hubcap 1 (SFX) (`9119072660`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| ParryClang2 | `rbxassetid://9119072674` | Shield Clang As Hit Metal Sword Hubcap 2 (SFX) (`9119072674`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| EnemyTellMelee | `rbxassetid://9119748381` | Sword Scrape 102 (SFX) (`9119748381`) | Roblox Creator Store License (free for Roblox experiences) | direct Creator Store |
| EnemyTellRanged | `rbxassetid://9125572450` | Gasps Male Deep Breaths Fast Pants Frightene (SFX) (`9125572450`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| EnemyTellArea | `rbxassetid://9125883255` | Rock Scrape Huge Boulder Movement Across Dir (SFX) (`9125883255`) | Roblox Creator Store License (free for Roblox experiences) | direct Creator Store |
| EnemyTellBoss | `rbxassetid://9113804436` | Church Bell Tolling 1 (SFX) (`9113804436`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| UiClick | `rbxassetid://9118608925` | Rock Hits Rock On Rock Various Versions 8 (SFX) (`9118608925`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| UiClick2 | `rbxassetid://9118608925` | Rock Hits Rock On Rock Various Versions 8 (SFX) (`9118608925`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| UiClick3 | `rbxassetid://9118608925` | Rock Hits Rock On Rock Various Versions 8 (SFX) (`9118608925`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| UiClick4 | `rbxassetid://9118587698` | Rock Drop On Concrete Drops Breaks 3 (SFX) (`9118587698`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| PortalEnter | `rbxassetid://9114630316` | Gong Hit Resonant Trail 1 (SFX) (`9114630316`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| SanctuaryAmbience | `rbxassetid://9112780462` | Fireplace Constant Burning Flame 4 (SFX) (`9112780462`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| StalkerSwipeTell | `rbxassetid://9119748688` | Sword Scrape 5 (SFX) (`9119748688`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| StalkerLungeTell | `rbxassetid://9119748082` | Sword Scrape 101 (SFX) (`9119748082`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| StalkerRecoverTell | `rbxassetid://9113154271` | Armor Clink 7 (SFX) (`9113154271`) | Roblox Creator Store License (free for Roblox experiences) | direct Creator Store |
| HollowStalkerAttack | `rbxassetid://9120972321` | Wood Whoosh Slicing Air Quick Swings 4 (SFX) (`9120972321`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| HollowStalkerAttack2 | `rbxassetid://9120972321` | Wood Whoosh Slicing Air Quick Swings 4 (SFX) (`9120972321`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| HollowStalkerAttack3 | `rbxassetid://9120972321` | Wood Whoosh Slicing Air Quick Swings 4 (SFX) (`9120972321`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| HollowStalkerHurt | `rbxassetid://9113154271` | Armor Clink 7 (SFX) (`9113154271`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| HollowStalkerHurt2 | `rbxassetid://9113154271` | Armor Clink 7 (SFX) (`9113154271`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| HollowStalkerDeath | `rbxassetid://9113157481` | Armor Metal Clanks To Ground 1 (SFX) (`9113157481`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| CantorBoltTell | `rbxassetid://9125572450` | Gasps Male Deep Breaths Fast Pants Frightene (SFX) (`9125572450`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| CantorHymnTell | `rbxassetid://9113586144` | Breath Exhale 17 (SFX) (`9113586144`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| CantorRetreatTell | `rbxassetid://9125640290` | Magic Poofs Short Breathy Bursts Wheezy Punc (SFX) (`9125640290`) | Roblox Creator Store License (free for Roblox experiences) | direct Creator Store |
| AshCantorAttack | `rbxassetid://9114429740` | Fire Burst 5 (SFX) (`9114429740`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| AshCantorAttack2 | `rbxassetid://9114444052` | Fire Whoosh 5 (SFX) (`9114444052`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| AshCantorHurt | `rbxassetid://9116457897` | Male Vocal Grunts Coughs Panting 6 (SFX) (`9116457897`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| AshCantorHurt2 | `rbxassetid://9116457897` | Male Vocal Grunts Coughs Panting 6 (SFX) (`9116457897`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| AshCantorDeath | `rbxassetid://9113586144` | Breath Exhale 17 (SFX) (`9113586144`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| WardenSlamTell | `rbxassetid://9113764330` | Chains And Metal Impacts 4 (SFX) (`9113764330`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| WardenSweepTell | `rbxassetid://9114882298` | Iron Door Movement 3 (SFX) (`9114882298`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| WardenGuardTell | `rbxassetid://9125670027` | Metal Impact Railroad Hammer On 5 Ft I- Beam (SFX) (`9125670027`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| VaultWardenAttack | `rbxassetid://9113225187` | Axe Impact Big Hits Against Concrete 2 (SFX) (`9113225187`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| VaultWardenAttack2 | `rbxassetid://9125670027` | Metal Impact Railroad Hammer On 5 Ft I- Beam (SFX) (`9125670027`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| VaultWardenHurt | `rbxassetid://9113157634` | Armor Metal Clanks To Ground 3 (SFX) (`9113157634`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| VaultWardenHurt2 | `rbxassetid://9113157625` | Armor Metal Clanks To Ground 2 (SFX) (`9113157625`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| VaultWardenDeath | `rbxassetid://9113157634` | Armor Metal Clanks To Ground 3 (SFX) (`9113157634`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| ShardlingSwipeTell | `rbxassetid://9114658416` | Gravel Slide 1 (SFX) (`9114658416`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| SentinelShardlingAttack | `rbxassetid://9118608925` | Rock Hits Rock On Rock Various Versions 8 (SFX) (`9118608925`) | Roblox Creator Store License (free for Roblox experiences) | direct Creator Store |
| SentinelShardlingAttack2 | `rbxassetid://9118587698` | Rock Drop On Concrete Drops Breaks 3 (SFX) (`9118587698`) | Roblox Creator Store License (free for Roblox experiences) | direct Creator Store |
| SentinelShardlingHurt | `rbxassetid://9125869504` | Rock Cracks Rock Hitting Rock Impact Debris  (SFX) (`9125869504`) | Roblox Creator Store License (free for Roblox experiences) | direct Creator Store |
| SentinelShardlingHurt2 | `rbxassetid://9125869504` | Rock Cracks Rock Hitting Rock Impact Debris  (SFX) (`9125869504`) | Roblox Creator Store License (free for Roblox experiences) | direct Creator Store |
| SentinelShardlingDeath | `rbxassetid://9125869797` | Rock Drops Smashes Impacts Hits Some Rocking (SFX) (`9125869797`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| SentinelCleaveTell | `rbxassetid://9125441158` | Cinder Block Slide On Stone Plate Hollow Cou (SFX) (`9125441158`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| SentinelPulseTell | `rbxassetid://9118747853` | Rumble Ambience Interior Wind Turbo Shaft 5 (SFX) (`9118747853`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| SentinelGlyphTell | `rbxassetid://9114352479` | Evil Church Bell Twisted Bent Average 2 (SFX) (`9114352479`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| SentinelRushTell | `rbxassetid://9118240078` | Robot Footsteps Large Metal Clunks Heavy 1 (SFX) (`9118240078`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| HollowSentinelAttack | `rbxassetid://9118617342` | Rock Impact Large Hit Scrape 1 (SFX) (`9118617342`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| HollowSentinelAttack2 | `rbxassetid://9118585250` | Rock Cracks Big Boulder Hits 4 (SFX) (`9118585250`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| HollowSentinelHurt | `rbxassetid://9118612665` | Rock Impact 7 (SFX) (`9118612665`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| HollowSentinelHurt2 | `rbxassetid://9118612665` | Rock Impact 7 (SFX) (`9118612665`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| HollowSentinelDeath | `rbxassetid://9118694131` | Rock Tumble Ravine Crack Over Boulder 1 (SFX) (`9118694131`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| CinderlockTellMelee | `rbxassetid://9113764330` | Chains And Metal Impacts 4 (SFX) (`9113764330`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| CinderlockTellBreaker | `rbxassetid://9114428740` | Fireball Pass By 1 (SFX) (`9114428740`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| CinderlockAttack | `rbxassetid://9113445305` | Blacksmith Anvil Hammer Hits 1 (SFX) (`9113445305`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| CinderlockAttack2 | `rbxassetid://9113447467` | Blacksmith Anvil Hammer Hits 16 (SFX) (`9113447467`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| CinderlockHurt | `rbxassetid://9113133597` | Anvil Hits Ringing Metal Clinks Blacksmith 6 (SFX) (`9113133597`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| CinderlockDeath | `rbxassetid://9113445305` | Blacksmith Anvil Hammer Hits 1 (SFX) (`9113445305`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| GlasscrownTellBlade | `rbxassetid://9125647212` | Magic Whooshes Pass Bys Metallic Shimmering  (SFX) (`9125647212`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| GlasscrownTellMirror | `rbxassetid://9114590297` | Glass Break 1 (SFX) (`9114590297`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| GlasscrownAttack | `rbxassetid://9126229255` | Whoosh By Fast Airy Swooshing Whipping Thuds (SFX) (`9126229255`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| GlasscrownAttack2 | `rbxassetid://9126229255` | Whoosh By Fast Airy Swooshing Whipping Thuds (SFX) (`9126229255`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| GlasscrownHurt | `rbxassetid://9114590297` | Glass Break 1 (SFX) (`9114590297`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| GlasscrownDeath | `rbxassetid://9114591515` | Glass Breaks 2 (SFX) (`9114591515`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| RiftmasonTellStone | `rbxassetid://9118608925` | Rock Hits Rock On Rock Various Versions 8 (SFX) (`9118608925`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| RiftmasonTellRift | `rbxassetid://9120769331` | Wind Whoosh Sonic Boom Low End Impact 1 (SFX) (`9120769331`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| RiftmasonAttack | `rbxassetid://9118585250` | Rock Cracks Big Boulder Hits 4 (SFX) (`9118585250`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| RiftmasonAttack2 | `rbxassetid://9118617342` | Rock Impact Large Hit Scrape 1 (SFX) (`9118617342`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| RiftmasonHurt | `rbxassetid://9125869504` | Rock Cracks Rock Hitting Rock Impact Debris  (SFX) (`9125869504`) | Roblox Creator Store License (free for Roblox experiences) | direct Creator Store |
| RiftmasonDeath | `rbxassetid://9118694131` | Rock Tumble Ravine Crack Over Boulder 1 (SFX) (`9118694131`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| UncrownedTellBlade | `rbxassetid://9119742466` | Sword Draw Clang Unsheathing Two Sabers 1 (SFX) (`9119742466`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| UncrownedTellJudgment | `rbxassetid://9113804436` | Church Bell Tolling 1 (SFX) (`9113804436`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| UncrownedAttack | `rbxassetid://9119028721` | Sever Metal Hit 2 (SFX) (`9119028721`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| UncrownedAttack2 | `rbxassetid://9113225187` | Axe Impact Big Hits Against Concrete 2 (SFX) (`9113225187`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| UncrownedHurt | `rbxassetid://9119072674` | Shield Clang As Hit Metal Sword Hubcap 2 (SFX) (`9119072674`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |
| UncrownedDeath | `rbxassetid://9113804436` | Church Bell Tolling 1 (SFX) (`9113804436`) | Roblox Creator Store License (free for Roblox experiences) | placeholder pending layered upload |

## Round 2 master provenance

Each approved `.ogg` master, its layers, and whether the live cue is a direct Creator Store clip or an interim stand-in.

### Flame_CinderSweep_01.ogg — FlameCinderSweep / FlameCinderSweep

- Live asset: `rbxassetid://9114446852`
- Playback speed: 1.0 (ledger pitch 0.0 st)
- Loudness: -20.1 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Fire Whoosh 15 (SFX)](https://create.roblox.com/store/asset/9114446852) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Trimmed to 0.85s, pitch +0.0 st)
  - Creator Store [Flame Licks 8 (SFX)](https://create.roblox.com/store/asset/9114463219) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Flame licks crackle layer)

### Flame_CinderSweep_02.ogg — FlameCinderSweep / FlameCinderSweep2

- Live asset: `rbxassetid://9114446277`
- Playback speed: 0.944 (ledger pitch -1.0 st)
- Loudness: -19.3 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Fire Whoosh 6 (SFX)](https://create.roblox.com/store/asset/9114446277) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Trimmed to 0.85s, pitch -1.0 st)
  - Creator Store [Flame Licks 8 (SFX)](https://create.roblox.com/store/asset/9114463219) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Flame licks crackle layer)

### Flame_Hearthstep_01.ogg — FlameHearthstep / FlameHearthstep

- Live asset: `rbxassetid://9114428748`
- Playback speed: 0.944 (ledger pitch -1.0 st)
- Loudness: -18.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Fireball Burning Whoosh By 2 (SFX)](https://create.roblox.com/store/asset/9114428748) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Fireball burning whoosh, -1.0 st)
  - Creator Store [Cinder Block Slide On Stone Surface Course 4 (SFX)](https://create.roblox.com/store/asset/9113807250) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Cinder block stone drag layer)

### Flame_PyreRing_01.ogg — FlamePyreRing / FlamePyreRing

- Live asset: `rbxassetid://9112780561`
- Playback speed: 1.0 (ledger pitch 0.0 st)
- Loudness: -19.5 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Fire Whoosh 1 (SFX)](https://create.roblox.com/store/asset/9112780561) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Reversed 0.35s inhale)
  - Creator Store [Pyro Fire Ball Burst 7 (SFX)](https://create.roblox.com/store/asset/9117985933) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Pyro fireball burst, -1.5 st)

### Flame_AshenVerdict_01.ogg — FlameAshenVerdict / FlameAshenVerdict

- Live asset: `rbxassetid://9114428742`
- Playback speed: 1.0 (ledger pitch 0.0 st)
- Loudness: -23.5 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Fireball Burning Whoosh By 1 (SFX)](https://create.roblox.com/store/asset/9114428742) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Reversed 0.98s rising fire)
  - Creator Store [Pyro Fire Ball Burst 9 (SFX)](https://create.roblox.com/store/asset/9117983605) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Pyro burst, -2.5 st)
  - Creator Store [Rock Cracks Big Boulder Hits 4 (SFX)](https://create.roblox.com/store/asset/9118585250) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Big boulder impact, -2.0 st)
  - Creator Store [Fireplace Constant Burning Flame 4 (SFX)](https://create.roblox.com/store/asset/9112780462) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Settling fireplace embers)

### Frost_FrostBolt_01.ogg — FrostBolt / FrostBolt

- Live asset: `rbxassetid://9126229255`
- Playback speed: 1.091 (ledger pitch 1.5 st)
- Loudness: -18.5 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Whoosh By Fast Airy Swooshing Whipping Thuds (SFX)](https://create.roblox.com/store/asset/9126229255) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Fast airy whoosh, +1.5 st)
  - Creator Store [Ice Cracks 2 (SFX)](https://create.roblox.com/store/asset/9114858761) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Real ice crack, +1.0 st)

### Frost_FrostBolt_02.ogg — FrostBolt / FrostBolt2

- Live asset: `rbxassetid://9126229255`
- Playback speed: 1.091 (ledger pitch 1.5 st)
- Loudness: -19.7 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Whoosh By Fast Airy Swooshing Whipping Thuds (SFX)](https://create.roblox.com/store/asset/9126229255) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Fast airy whoosh, +1.5 st)
  - Creator Store [Ice Crack And Sizzle 1 (SFX)](https://create.roblox.com/store/asset/9114858178) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Real ice crack, +0.0 st)

### Frost_RimeField_01.ogg — FrostRimeField / FrostRimeField

- Live asset: `rbxassetid://9112796414`
- Playback speed: 0.944 (ledger pitch -1.0 st)
- Loudness: -23.6 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Ice Cracking And Splintering 1 (SFX)](https://create.roblox.com/store/asset/9112796414) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Ice cracking & splintering, -1.0 st)
  - CC0 Freesound [Ice - Lake fractures](https://freesound.org/people/Vrymaa/sounds/737896/) by Vrymaa — CC0 1.0 Universal (Real lake-ice fracture bed)

### Frost_Iceguard_01.ogg — FrostIceguard / FrostIceguard

- Live asset: `rbxassetid://9114855870`
- Playback speed: 0.891 (ledger pitch -2.0 st)
- Loudness: -18.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Ice Block Drop To Concrete Shatter 1 (SFX)](https://create.roblox.com/store/asset/9114855870) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Ice block drop to concrete, -2.0 st)
  - Creator Store [Ice Crackle Large Block Cracks 1 (SFX)](https://create.roblox.com/store/asset/9114858583) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Large ice block crackle, -1.0 st)

### Frost_Stillheart_01.ogg — FrostStillheart / FrostStillheart

- Live asset: `rbxassetid://9120769331`
- Playback speed: 0.891 (ledger pitch -2.0 st)
- Loudness: -19.7 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Wind Whoosh Sonic Boom Low End Impact 1 (SFX)](https://create.roblox.com/store/asset/9120769331) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Reversed low-end wind drop, -2.0 st)
  - Creator Store [Ice Block Drop To Concrete Shatter 4 (SFX)](https://create.roblox.com/store/asset/9114856300) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Heavy ice block shatter, -3.0 st)
  - CC0 Freesound [Ice - Lake fractures](https://freesound.org/people/Vrymaa/sounds/737896/) by Vrymaa — CC0 1.0 Universal (Deep lake-ice fracture tail, -2.0 st)

### Lightning_VoltDash_01.ogg — LightningVoltDash / LightningVoltDash

- Live asset: `rbxassetid://9116275998`
- Playback speed: 1.0 (ledger pitch 0.0 st)
- Loudness: -18.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Lightning Flashes Quick Electrical Bursts 13 (SFX)](https://create.roblox.com/store/asset/9116275998) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Quick electrical burst, +0.0 st)
  - Creator Store [Wood Whoosh Slicing Air Quick Swings 4 (SFX)](https://create.roblox.com/store/asset/9120972321) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Air-slicing swing, +1.0 st)

### Lightning_VoltDash_02.ogg — LightningVoltDash / LightningVoltDash2

- Live asset: `rbxassetid://9116274415`
- Playback speed: 0.944 (ledger pitch -1.0 st)
- Loudness: -18.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Lightning Flashes Quick Electrical Bursts 36 (SFX)](https://create.roblox.com/store/asset/9116274415) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Quick electrical burst, -1.0 st)
  - Creator Store [Wood Whoosh Slicing Air Quick Swings 4 (SFX)](https://create.roblox.com/store/asset/9120972321) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Air-slicing swing, +1.0 st)

### Lightning_StaticNeedle_01.ogg — LightningStaticNeedle / LightningStaticNeedle

- Live asset: `rbxassetid://9114246318`
- Playback speed: 1.059 (ledger pitch 1.0 st)
- Loudness: -18.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Electricity Static 1 (SFX)](https://create.roblox.com/store/asset/9114246318) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Short static charge, +1.0 st)
  - Creator Store [Lightning Storm Zaps Sharp Hissing Bursts 2 (SFX)](https://create.roblox.com/store/asset/9116281189) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Sharp lightning storm zap)

### Lightning_ChainFlash_01.ogg — LightningChainFlash / LightningChainFlash

- Live asset: `rbxassetid://9116276946`
- Playback speed: 1.0 (ledger pitch 0.0 st)
- Loudness: -18.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Lightning Flashes Quick Electrical Bursts 21 (SFX)](https://create.roblox.com/store/asset/9116276946) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Primary lightning burst)
  - Creator Store [Electric Arcing 6 (SFX)](https://create.roblox.com/store/asset/9114237705) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Secondary electric arc, +1.0 st)
  - Creator Store [Lightning Flashes Quick Electrical Bursts 13 (SFX)](https://create.roblox.com/store/asset/9116275998) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Tail spark, +2.0 st)

### Lightning_Stormstride_01.ogg — LightningStormstride / LightningStormstride

- Live asset: `rbxassetid://9120016037`
- Playback speed: 0.944 (ledger pitch -1.0 st)
- Loudness: -18.7 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Thunder Cracks Big Rumbling Blasts Booming 1 (SFX)](https://create.roblox.com/store/asset/9120016037) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Big rumbling thunder crack, -1.0 st)
  - Creator Store [Lightning Storm Zaps Sharp Hissing Bursts 2 (SFX)](https://create.roblox.com/store/asset/9116281189) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Close storm zap)
  - Creator Store [Thunder Distant Boom Thud Rapid Hits 20 (SFX)](https://create.roblox.com/store/asset/9120018172) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Distant rolling thunder boom, -1.5 st)

### Combat_HitImpact_01.ogg — HitImpact / HitImpact

- Live asset: `rbxassetid://9119746759`
- Playback speed: 1.0 (ledger pitch 0.0 st)
- Loudness: -18.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Sword Hit 3 (SFX)](https://create.roblox.com/store/asset/9119746759) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Trimmed 0.38s, pitch +0.0 st)
  - Creator Store [Body Hits Leather Baseball Glove 13 (SFX)](https://create.roblox.com/store/asset/9113514100) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Body thud layer, +0.0 st)

### Combat_HitImpact_02.ogg — HitImpact / HitImpact2

- Live asset: `rbxassetid://9119746592`
- Playback speed: 0.955 (ledger pitch -0.8 st)
- Loudness: -18.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Sword Hit 2 (SFX)](https://create.roblox.com/store/asset/9119746592) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Trimmed 0.38s, pitch -0.8 st)
  - Creator Store [Body Hits Leather Baseball Glove 13 (SFX)](https://create.roblox.com/store/asset/9113514100) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Body thud layer, -1.2 st)

### Combat_HitImpact_03.ogg — HitImpact / HitImpact3

- Live asset: `rbxassetid://9119746751`
- Playback speed: 1.041 (ledger pitch 0.7 st)
- Loudness: -18.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Sword Hit 4 (SFX)](https://create.roblox.com/store/asset/9119746751) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Trimmed 0.38s, pitch +0.7 st)
  - Creator Store [Rock Impact 7 (SFX)](https://create.roblox.com/store/asset/9118612665) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Body thud layer, +0.5 st)

### Combat_HitImpact_04.ogg — HitImpact / HitImpact4

- Live asset: `rbxassetid://9119028721`
- Playback speed: 0.972 (ledger pitch -0.5 st)
- Loudness: -18.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Sever Metal Hit 2 (SFX)](https://create.roblox.com/store/asset/9119028721) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Trimmed 0.38s, pitch -0.5 st)
  - Creator Store [Body Hits Leather Baseball Glove 13 (SFX)](https://create.roblox.com/store/asset/9113514100) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Body thud layer, +0.8 st)

### Combat_ParryClang_01.ogg — ParryClang / ParryClang

- Live asset: `rbxassetid://9119072660`
- Playback speed: 1.0 (ledger pitch 0.0 st)
- Loudness: -17.5 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Shield Clang As Hit Metal Sword Hubcap 1 (SFX)](https://create.roblox.com/store/asset/9119072660) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Shield/sword metal clang, +0.0 st)
  - Creator Store [Sword Draw Clang Unsheathing Two Sabers 1 (SFX)](https://create.roblox.com/store/asset/9119742466) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Saber steel overtone)

### Combat_ParryClang_02.ogg — ParryClang / ParryClang2

- Live asset: `rbxassetid://9119072674`
- Playback speed: 0.955 (ledger pitch -0.8 st)
- Loudness: -19.8 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Shield Clang As Hit Metal Sword Hubcap 2 (SFX)](https://create.roblox.com/store/asset/9119072674) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Shield/sword metal clang, -0.8 st)
  - Creator Store [Sword Draw Clang Unsheathing Two Sabers 1 (SFX)](https://create.roblox.com/store/asset/9119742466) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Saber steel overtone)

### Combat_EnemyTellMelee_01.ogg — EnemyTellMelee / EnemyTellMelee

- Live asset: `rbxassetid://9119748381`
- Playback speed: 1.029 (ledger pitch 0.5 st)
- Loudness: -18.0 LUFS
- Status: direct Creator Store
- Layers:
  - Creator Store [Sword Scrape 102 (SFX)](https://create.roblox.com/store/asset/9119748381) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Trimmed 0.62s sword scrape, +0.5 st)

### Combat_EnemyTellRanged_01.ogg — EnemyTellRanged / EnemyTellRanged

- Live asset: `rbxassetid://9125572450`
- Playback speed: 0.917 (ledger pitch -1.5 st)
- Loudness: -18.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Gasps Male Deep Breaths Fast Pants Frightene (SFX)](https://create.roblox.com/store/asset/9125572450) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Real deep breath inhale, -1.5 st)
  - Creator Store [Flame Licks 8 (SFX)](https://create.roblox.com/store/asset/9114463219) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Dry flame licks)

### Combat_EnemyTellArea_01.ogg — EnemyTellArea / EnemyTellArea

- Live asset: `rbxassetid://9125883255`
- Playback speed: 0.891 (ledger pitch -2.0 st)
- Loudness: -18.0 LUFS
- Status: direct Creator Store
- Layers:
  - Creator Store [Rock Scrape Huge Boulder Movement Across Dir (SFX)](https://create.roblox.com/store/asset/9125883255) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Huge boulder movement rumble, -2.0 st)

### Combat_EnemyTellBoss_01.ogg — EnemyTellBoss / EnemyTellBoss

- Live asset: `rbxassetid://9113804436`
- Playback speed: 0.866 (ledger pitch -2.5 st)
- Loudness: -17.8 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Church Bell Tolling 1 (SFX)](https://create.roblox.com/store/asset/9113804436) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Church bell toll, -2.5 st)
  - Creator Store [Cinder Block Slide On Stone Surface Course 4 (SFX)](https://create.roblox.com/store/asset/9113807250) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Cinder block stone slide, -2.0 st)

### UI_Click_01.ogg — UiClick / UiClick

- Live asset: `rbxassetid://9118608925`
- Playback speed: 1.029 (ledger pitch 0.5 st)
- Loudness: -24.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Rock Hits Rock On Rock Various Versions 8 (SFX)](https://create.roblox.com/store/asset/9118608925) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Trimmed 90ms rock tap, +0.5 st)
  - Creator Store [Iron Door Latch 3 (SFX)](https://create.roblox.com/store/asset/9114881875) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Trimmed 100ms iron latch, +0.0 st)

### UI_Click_02.ogg — UiClick / UiClick2

- Live asset: `rbxassetid://9118608925`
- Playback speed: 0.955 (ledger pitch -0.8 st)
- Loudness: -24.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Rock Hits Rock On Rock Various Versions 8 (SFX)](https://create.roblox.com/store/asset/9118608925) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Trimmed 90ms rock tap, -0.8 st)
  - Creator Store [Metal Latches 17 (SFX)](https://create.roblox.com/store/asset/9116725218) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Trimmed 100ms iron latch, -0.5 st)

### UI_Click_03.ogg — UiClick / UiClick3

- Live asset: `rbxassetid://9118608925`
- Playback speed: 1.072 (ledger pitch 1.2 st)
- Loudness: -24.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Rock Hits Rock On Rock Various Versions 8 (SFX)](https://create.roblox.com/store/asset/9118608925) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Trimmed 90ms rock tap, +1.2 st)
  - Creator Store [Metal Latches 2 (SFX)](https://create.roblox.com/store/asset/9116728376) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Trimmed 100ms iron latch, +0.8 st)

### UI_Click_04.ogg — UiClick / UiClick4

- Live asset: `rbxassetid://9118587698`
- Playback speed: 1.0 (ledger pitch 0.0 st)
- Loudness: -24.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Rock Drop On Concrete Drops Breaks 3 (SFX)](https://create.roblox.com/store/asset/9118587698) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Trimmed 90ms rock tap, +0.0 st)
  - Creator Store [Iron Door Latch 3 (SFX)](https://create.roblox.com/store/asset/9114881875) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Trimmed 100ms iron latch, -1.2 st)

### Transition_PortalEnter_01.ogg — PortalEnter / PortalEnter

- Live asset: `rbxassetid://9114630316`
- Playback speed: 0.891 (ledger pitch -2.0 st)
- Loudness: -19.3 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Gong Hit Resonant Trail 1 (SFX)](https://create.roblox.com/store/asset/9114630316) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Reversed 0.70s gong swell, -2.0 st)
  - Creator Store [Iron Door Movements 2 (SFX)](https://create.roblox.com/store/asset/9114882891) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Heavy iron door movement, -2.0 st)
  - Creator Store [Wind Whoosh Sonic Boom Low End Impact 1 (SFX)](https://create.roblox.com/store/asset/9120769331) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Low wind whoosh impact, -1.5 st)

### Ambience_Sanctuary_Loop.ogg — SanctuaryAmbience / SanctuaryAmbience

- Live asset: `rbxassetid://9112780462`
- Playback speed: 1.0 (ledger pitch 0.0 st)
- Loudness: -30.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Fireplace Constant Burning Flame 4 (SFX)](https://create.roblox.com/store/asset/9112780462) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Left channel fireplace bed)
  - Creator Store [Fireplace Constant Burning Flame 1 (SFX)](https://create.roblox.com/store/asset/9112780193) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Right channel fireplace bed)
  - CC0 Freesound [feeling of wind echoing through an old stone church or temple](https://freesound.org/people/szegvari/sounds/843126/) by szegvari — CC0 1.0 Universal (Dual-offset stereo stone-temple wind, -1.0 st)
  - Creator Store [Church Bell Tolling 1 (SFX)](https://create.roblox.com/store/asset/9113804436) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Two distant low-level church bell tolls)

### Enemy_HollowStalker_TellSwipe_01.ogg — StalkerSwipeTell / StalkerSwipeTell

- Live asset: `rbxassetid://9119748688`
- Playback speed: 1.059 (ledger pitch 1.0 st)
- Loudness: -24.5 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Sword Scrape 5 (SFX)](https://create.roblox.com/store/asset/9119748688) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Trimmed 0.55s sword scrape, +1.0 st)
  - Creator Store [Leather Chair 8 (SFX)](https://create.roblox.com/store/asset/9116254990) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Short leather creak)

### Enemy_HollowStalker_TellLunge_01.ogg — StalkerLungeTell / StalkerLungeTell

- Live asset: `rbxassetid://9119748082`
- Playback speed: 0.917 (ledger pitch -1.5 st)
- Loudness: -18.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Sword Scrape 101 (SFX)](https://create.roblox.com/store/asset/9119748082) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Sword scrape, -1.5 st)
  - Creator Store [Creature Vocal Spider Snarl Hiss Exhale 1 (SFX)](https://create.roblox.com/store/asset/9113991846) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Real creature snarl hiss exhale, -1.5 st)

### Enemy_HollowStalker_TellRecover_01.ogg — StalkerRecoverTell / StalkerRecoverTell

- Live asset: `rbxassetid://9113154271`
- Playback speed: 1.0 (ledger pitch 0.0 st)
- Loudness: -25.1 LUFS
- Status: direct Creator Store
- Layers:
  - Creator Store [Armor Clink 7 (SFX)](https://create.roblox.com/store/asset/9113154271) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Armor clink, trimmed 0.45s)

### Enemy_HollowStalker_Attack_01.ogg — HollowStalkerAttack / HollowStalkerAttack

- Live asset: `rbxassetid://9120972321`
- Playback speed: 1.029 (ledger pitch 0.5 st)
- Loudness: -18.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Wood Whoosh Slicing Air Quick Swings 4 (SFX)](https://create.roblox.com/store/asset/9120972321) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Quick swing whoosh, +0.5 st)
  - Creator Store [Sword Draw Clang Unsheathing Two Sabers 30 (SFX)](https://create.roblox.com/store/asset/9119744718) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Blade slash, +0.5 st)

### Enemy_HollowStalker_Attack_02.ogg — HollowStalkerAttack / HollowStalkerAttack2

- Live asset: `rbxassetid://9120972321`
- Playback speed: 1.059 (ledger pitch 1.0 st)
- Loudness: -18.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Wood Whoosh Slicing Air Quick Swings 4 (SFX)](https://create.roblox.com/store/asset/9120972321) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Quick swing whoosh, +1.0 st)
  - Creator Store [Sword Draw Clang Unsheathing Two Sabers 1 (SFX)](https://create.roblox.com/store/asset/9119742466) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Blade slash, +1.0 st)

### Enemy_HollowStalker_Attack_03.ogg — HollowStalkerAttack / HollowStalkerAttack3

- Live asset: `rbxassetid://9120972321`
- Playback speed: 1.091 (ledger pitch 1.5 st)
- Loudness: -18.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Wood Whoosh Slicing Air Quick Swings 4 (SFX)](https://create.roblox.com/store/asset/9120972321) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Quick swing whoosh, +1.5 st)
  - Creator Store [Sword Hit 2 (SFX)](https://create.roblox.com/store/asset/9119746592) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Blade slash, +1.5 st)

### Enemy_HollowStalker_Hurt_01.ogg — HollowStalkerHurt / HollowStalkerHurt

- Live asset: `rbxassetid://9113154271`
- Playback speed: 0.972 (ledger pitch -0.5 st)
- Loudness: -18.5 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Armor Clink 7 (SFX)](https://create.roblox.com/store/asset/9113154271) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Armor clink, -0.5 st)
  - Creator Store [Creature Vocal Spider Snarl Hiss Exhale 1 (SFX)](https://create.roblox.com/store/asset/9113991846) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Creature vocal snarl hiss, -0.5 st)

### Enemy_HollowStalker_Hurt_02.ogg — HollowStalkerHurt / HollowStalkerHurt2

- Live asset: `rbxassetid://9113154271`
- Playback speed: 1.059 (ledger pitch 1.0 st)
- Loudness: -18.5 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Armor Clink 7 (SFX)](https://create.roblox.com/store/asset/9113154271) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Armor clink, +1.0 st)
  - Creator Store [Creature Vocal Spider Snarl Hiss Exhale 1 (SFX)](https://create.roblox.com/store/asset/9113991846) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Creature vocal snarl hiss, +1.0 st)

### Enemy_HollowStalker_Death_01.ogg — HollowStalkerDeath / HollowStalkerDeath

- Live asset: `rbxassetid://9113157481`
- Playback speed: 1.0 (ledger pitch 0.0 st)
- Loudness: -18.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Armor Metal Clanks To Ground 1 (SFX)](https://create.roblox.com/store/asset/9113157481) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Armor metal clanks to ground)
  - Creator Store [Creature Vocal Spider Snarl Hiss Exhale 1 (SFX)](https://create.roblox.com/store/asset/9113991846) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Creature exhale, -2.5 st)

### Enemy_AshCantor_TellBolt_01.ogg — CantorBoltTell / CantorBoltTell

- Live asset: `rbxassetid://9125572450`
- Playback speed: 0.891 (ledger pitch -2.0 st)
- Loudness: -18.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Gasps Male Deep Breaths Fast Pants Frightene (SFX)](https://create.roblox.com/store/asset/9125572450) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Real male deep breath, -2.0 st)
  - Creator Store [Flame Licks 8 (SFX)](https://create.roblox.com/store/asset/9114463219) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Flame licks, +0.5 st)

### Enemy_AshCantor_TellHymn_01.ogg — CantorHymnTell / CantorHymnTell

- Live asset: `rbxassetid://9113586144`
- Playback speed: 0.866 (ledger pitch -2.5 st)
- Loudness: -18.5 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Breath Exhale 17 (SFX)](https://create.roblox.com/store/asset/9113586144) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Real breath exhale, -2.5 st)
  - Creator Store [Church Bell Tolling 2 (SFX)](https://create.roblox.com/store/asset/9113804573) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Soft distant bell harmonic, -1.0 st)
  - Creator Store [Fireplace Constant Burning Flame 4 (SFX)](https://create.roblox.com/store/asset/9112780462) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Warm hearth embers)

### Enemy_AshCantor_TellRetreat_01.ogg — CantorRetreatTell / CantorRetreatTell

- Live asset: `rbxassetid://9125640290`
- Playback speed: 0.944 (ledger pitch -1.0 st)
- Loudness: -19.5 LUFS
- Status: direct Creator Store
- Layers:
  - Creator Store [Magic Poofs Short Breathy Bursts Wheezy Punc (SFX)](https://create.roblox.com/store/asset/9125640290) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Breathy magic poof, -1.0 st)

### Enemy_AshCantor_Attack_01.ogg — AshCantorAttack / AshCantorAttack

- Live asset: `rbxassetid://9114429740`
- Playback speed: 1.029 (ledger pitch 0.5 st)
- Loudness: -18.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Fire Burst 5 (SFX)](https://create.roblox.com/store/asset/9114429740) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Real fire burst/whoosh, +0.5 st)
  - Creator Store [Magic Poofs Short Breathy Bursts Wheezy Punc (SFX)](https://create.roblox.com/store/asset/9125640290) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Breathy cast layer)

### Enemy_AshCantor_Attack_02.ogg — AshCantorAttack / AshCantorAttack2

- Live asset: `rbxassetid://9114444052`
- Playback speed: 0.972 (ledger pitch -0.5 st)
- Loudness: -21.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Fire Whoosh 5 (SFX)](https://create.roblox.com/store/asset/9114444052) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Real fire burst/whoosh, -0.5 st)
  - Creator Store [Magic Poofs Short Breathy Bursts Wheezy Punc (SFX)](https://create.roblox.com/store/asset/9125640290) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Breathy cast layer)

### Enemy_AshCantor_Hurt_01.ogg — AshCantorHurt / AshCantorHurt

- Live asset: `rbxassetid://9116457897`
- Playback speed: 0.944 (ledger pitch -1.0 st)
- Loudness: -19.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Male Vocal Grunts Coughs Panting 6 (SFX)](https://create.roblox.com/store/asset/9116457897) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Real male vocal grunt, -1.0 st)
  - Creator Store [Flame Licks 8 (SFX)](https://create.roblox.com/store/asset/9114463219) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Short ember puff)

### Enemy_AshCantor_Hurt_02.ogg — AshCantorHurt / AshCantorHurt2

- Live asset: `rbxassetid://9116457897`
- Playback speed: 0.881 (ledger pitch -2.2 st)
- Loudness: -18.9 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Male Vocal Grunts Coughs Panting 6 (SFX)](https://create.roblox.com/store/asset/9116457897) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Real male vocal grunt, -2.2 st)
  - Creator Store [Flame Licks 8 (SFX)](https://create.roblox.com/store/asset/9114463219) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Short ember puff)

### Enemy_AshCantor_Death_01.ogg — AshCantorDeath / AshCantorDeath

- Live asset: `rbxassetid://9113586144`
- Playback speed: 0.841 (ledger pitch -3.0 st)
- Loudness: -19.1 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Breath Exhale 17 (SFX)](https://create.roblox.com/store/asset/9113586144) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Long real breath exhale, -3.0 st)
  - Creator Store [Fireplace Constant Burning Flame 1 (SFX)](https://create.roblox.com/store/asset/9112780193) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Settling embers)

### Enemy_VaultWarden_TellSlam_01.ogg — WardenSlamTell / WardenSlamTell

- Live asset: `rbxassetid://9113764330`
- Playback speed: 0.891 (ledger pitch -2.0 st)
- Loudness: -18.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Chains And Metal Impacts 4 (SFX)](https://create.roblox.com/store/asset/9113764330) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Chains & metal impacts, -2.0 st)
  - Creator Store [Metal Groans Twisting Creaking Movement 6 (SFX)](https://create.roblox.com/store/asset/9116638811) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Metal twisting groan, -1.5 st)

### Enemy_VaultWarden_TellSweep_01.ogg — WardenSweepTell / WardenSweepTell

- Live asset: `rbxassetid://9114882298`
- Playback speed: 0.917 (ledger pitch -1.5 st)
- Loudness: -18.3 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Iron Door Movement 3 (SFX)](https://create.roblox.com/store/asset/9114882298) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Iron door movement drag, -1.5 st)
  - Creator Store [Chain- Link Fence Impacts Metal Rattle 1 (SFX)](https://create.roblox.com/store/asset/9113755181) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Chain metal rattle, -1.5 st)

### Enemy_VaultWarden_TellGuard_01.ogg — WardenGuardTell / WardenGuardTell

- Live asset: `rbxassetid://9125670027`
- Playback speed: 0.891 (ledger pitch -2.0 st)
- Loudness: -18.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Metal Impact Railroad Hammer On 5 Ft I- Beam (SFX)](https://create.roblox.com/store/asset/9125670027) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Railroad hammer on I-beam, -2.0 st)
  - Creator Store [Chain Rattle Glassy Metal Rattle 3 (SFX)](https://create.roblox.com/store/asset/9113763590) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Short chain settle, -1.0 st)

### Enemy_VaultWarden_Attack_01.ogg — VaultWardenAttack / VaultWardenAttack

- Live asset: `rbxassetid://9113225187`
- Playback speed: 0.917 (ledger pitch -1.5 st)
- Loudness: -17.5 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Axe Impact Big Hits Against Concrete 2 (SFX)](https://create.roblox.com/store/asset/9113225187) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Heavy iron/axe impact, -1.5 st)
  - Creator Store [Chains And Metal Impacts 4 (SFX)](https://create.roblox.com/store/asset/9113764330) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Heavy chain recoil, -1.5 st)

### Enemy_VaultWarden_Attack_02.ogg — VaultWardenAttack / VaultWardenAttack2

- Live asset: `rbxassetid://9125670027`
- Playback speed: 0.866 (ledger pitch -2.5 st)
- Loudness: -17.5 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Metal Impact Railroad Hammer On 5 Ft I- Beam (SFX)](https://create.roblox.com/store/asset/9125670027) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Heavy iron/axe impact, -2.5 st)
  - Creator Store [Chains And Metal Impacts 4 (SFX)](https://create.roblox.com/store/asset/9113764330) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Heavy chain recoil, -1.5 st)

### Enemy_VaultWarden_Hurt_01.ogg — VaultWardenHurt / VaultWardenHurt

- Live asset: `rbxassetid://9113157634`
- Playback speed: 0.917 (ledger pitch -1.5 st)
- Loudness: -18.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Armor Metal Clanks To Ground 3 (SFX)](https://create.roblox.com/store/asset/9113157634) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Heavy armor clank, -1.5 st)
  - Creator Store [Chain Rattle Glassy Metal Rattle 3 (SFX)](https://create.roblox.com/store/asset/9113763590) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Short chain jingle)

### Enemy_VaultWarden_Hurt_02.ogg — VaultWardenHurt / VaultWardenHurt2

- Live asset: `rbxassetid://9113157625`
- Playback speed: 0.891 (ledger pitch -2.0 st)
- Loudness: -18.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Armor Metal Clanks To Ground 2 (SFX)](https://create.roblox.com/store/asset/9113157625) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Heavy armor clank, -2.0 st)
  - Creator Store [Chain Rattle Glassy Metal Rattle 3 (SFX)](https://create.roblox.com/store/asset/9113763590) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Short chain jingle)

### Enemy_VaultWarden_Death_01.ogg — VaultWardenDeath / VaultWardenDeath

- Live asset: `rbxassetid://9113157634`
- Playback speed: 0.866 (ledger pitch -2.5 st)
- Loudness: -17.5 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Armor Metal Clanks To Ground 3 (SFX)](https://create.roblox.com/store/asset/9113157634) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Heavy armor clanks to ground, -2.5 st)
  - Creator Store [Chains And Metal Impacts 4 (SFX)](https://create.roblox.com/store/asset/9113764330) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Trailing chains, -2.0 st)
  - Creator Store [Rock Cracks Big Boulder Hits 4 (SFX)](https://create.roblox.com/store/asset/9118585250) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Floor impact thud, -2.0 st)

### Enemy_SentinelShardling_TellSwipe_01.ogg — ShardlingSwipeTell / ShardlingSwipeTell

- Live asset: `rbxassetid://9114658416`
- Playback speed: 1.122 (ledger pitch 2.0 st)
- Loudness: -19.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Gravel Slide 1 (SFX)](https://create.roblox.com/store/asset/9114658416) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Gravel slide, +2.0 st)
  - Creator Store [Rock Hits Rock On Rock Various Versions 8 (SFX)](https://create.roblox.com/store/asset/9118608925) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Small rock click, +2.0 st)

### Enemy_SentinelShardling_Attack_01.ogg — SentinelShardlingAttack / SentinelShardlingAttack

- Live asset: `rbxassetid://9118608925`
- Playback speed: 1.091 (ledger pitch 1.5 st)
- Loudness: -18.5 LUFS
- Status: direct Creator Store
- Layers:
  - Creator Store [Rock Hits Rock On Rock Various Versions 8 (SFX)](https://create.roblox.com/store/asset/9118608925) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Real rock-on-rock chop, +1.5 st)

### Enemy_SentinelShardling_Attack_02.ogg — SentinelShardlingAttack / SentinelShardlingAttack2

- Live asset: `rbxassetid://9118587698`
- Playback speed: 1.122 (ledger pitch 2.0 st)
- Loudness: -18.5 LUFS
- Status: direct Creator Store
- Layers:
  - Creator Store [Rock Drop On Concrete Drops Breaks 3 (SFX)](https://create.roblox.com/store/asset/9118587698) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Real rock-on-rock chop, +2.0 st)

### Enemy_SentinelShardling_Hurt_01.ogg — SentinelShardlingHurt / SentinelShardlingHurt

- Live asset: `rbxassetid://9125869504`
- Playback speed: 1.059 (ledger pitch 1.0 st)
- Loudness: -22.4 LUFS
- Status: direct Creator Store
- Layers:
  - Creator Store [Rock Cracks Rock Hitting Rock Impact Debris  (SFX)](https://create.roblox.com/store/asset/9125869504) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Real rock crack debris, +1.0 st)

### Enemy_SentinelShardling_Hurt_02.ogg — SentinelShardlingHurt / SentinelShardlingHurt2

- Live asset: `rbxassetid://9125869504`
- Playback speed: 1.136 (ledger pitch 2.2 st)
- Loudness: -23.0 LUFS
- Status: direct Creator Store
- Layers:
  - Creator Store [Rock Cracks Rock Hitting Rock Impact Debris  (SFX)](https://create.roblox.com/store/asset/9125869504) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Real rock crack debris, +2.2 st)

### Enemy_SentinelShardling_Death_01.ogg — SentinelShardlingDeath / SentinelShardlingDeath

- Live asset: `rbxassetid://9125869797`
- Playback speed: 1.091 (ledger pitch 1.5 st)
- Loudness: -20.7 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Rock Drops Smashes Impacts Hits Some Rocking (SFX)](https://create.roblox.com/store/asset/9125869797) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Rock drops & smashes, +1.5 st)
  - Creator Store [Gravel Slide 1 (SFX)](https://create.roblox.com/store/asset/9114658416) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Scattering gravel tail, +1.5 st)

### Boss_HollowSentinel_TellCleave_01.ogg — SentinelCleaveTell / SentinelCleaveTell

- Live asset: `rbxassetid://9125441158`
- Playback speed: 0.891 (ledger pitch -2.0 st)
- Loudness: -17.5 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Cinder Block Slide On Stone Plate Hollow Cou (SFX)](https://create.roblox.com/store/asset/9125441158) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Hollow cinder-block stone slide, -2.0 st)
  - Creator Store [Evil Church Bell Twisted Bent Average 1 (SFX)](https://create.roblox.com/store/asset/9114352428) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Evil church bell, -2.0 st)

### Boss_HollowSentinel_TellPulse_01.ogg — SentinelPulseTell / SentinelPulseTell

- Live asset: `rbxassetid://9118747853`
- Playback speed: 0.891 (ledger pitch -2.0 st)
- Loudness: -17.5 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Rumble Ambience Interior Wind Turbo Shaft 5 (SFX)](https://create.roblox.com/store/asset/9118747853) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Interior wind chamber rumble, -2.0 st)
  - Creator Store [Goliath Vocal Deep Growling Voice 17 (SFX)](https://create.roblox.com/store/asset/9114628321) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Real Goliath deep vocal growl, -2.0 st)

### Boss_HollowSentinel_TellGlyph_01.ogg — SentinelGlyphTell / SentinelGlyphTell

- Live asset: `rbxassetid://9114352479`
- Playback speed: 0.917 (ledger pitch -1.5 st)
- Loudness: -18.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Evil Church Bell Twisted Bent Average 2 (SFX)](https://create.roblox.com/store/asset/9114352479) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Twisted church bell, -1.5 st)
  - Creator Store [Rock Scrape On Concrete Constant Dragging Dr (SFX)](https://create.roblox.com/store/asset/9125883698) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Stone scraping concrete, -1.0 st)

### Boss_HollowSentinel_TellRush_01.ogg — SentinelRushTell / SentinelRushTell

- Live asset: `rbxassetid://9118240078`
- Playback speed: 1.0 (ledger pitch 0.0 st)
- Loudness: -20.3 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Robot Footsteps Large Metal Clunks Heavy 1 (SFX)](https://create.roblox.com/store/asset/9118240078) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Heavy metal clunk footstep 1)
  - Creator Store [Robot Footsteps Large Metal Clunks Heavy 21 (SFX)](https://create.roblox.com/store/asset/9118242144) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Heavy metal clunk footstep 2)

### Boss_HollowSentinel_Attack_01.ogg — HollowSentinelAttack / HollowSentinelAttack

- Live asset: `rbxassetid://9118617342`
- Playback speed: 0.891 (ledger pitch -2.0 st)
- Loudness: -20.9 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Rock Impact Large Hit Scrape 1 (SFX)](https://create.roblox.com/store/asset/9118617342) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Large rock/boulder impact, -2.0 st)
  - Creator Store [Church Bell Tolling 1 (SFX)](https://create.roblox.com/store/asset/9113804436) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Hollow bell weight, -3.0 st)

### Boss_HollowSentinel_Attack_02.ogg — HollowSentinelAttack / HollowSentinelAttack2

- Live asset: `rbxassetid://9118585250`
- Playback speed: 0.866 (ledger pitch -2.5 st)
- Loudness: -23.5 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Rock Cracks Big Boulder Hits 4 (SFX)](https://create.roblox.com/store/asset/9118585250) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Large rock/boulder impact, -2.5 st)
  - Creator Store [Church Bell Tolling 1 (SFX)](https://create.roblox.com/store/asset/9113804436) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Hollow bell weight, -3.0 st)

### Boss_HollowSentinel_Hurt_01.ogg — HollowSentinelHurt / HollowSentinelHurt

- Live asset: `rbxassetid://9118612665`
- Playback speed: 0.917 (ledger pitch -1.5 st)
- Loudness: -18.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Rock Impact 7 (SFX)](https://create.roblox.com/store/asset/9118612665) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Rock impact, -1.5 st)
  - Creator Store [Goliath Vocal Deep Growling Voice 22 (SFX)](https://create.roblox.com/store/asset/9114628818) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Goliath deep growl, -1.5 st)

### Boss_HollowSentinel_Hurt_02.ogg — HollowSentinelHurt / HollowSentinelHurt2

- Live asset: `rbxassetid://9118612665`
- Playback speed: 0.866 (ledger pitch -2.5 st)
- Loudness: -18.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Rock Impact 7 (SFX)](https://create.roblox.com/store/asset/9118612665) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Rock impact, -2.5 st)
  - Creator Store [Goliath Vocal Deep Growling Voice 22 (SFX)](https://create.roblox.com/store/asset/9114628818) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Goliath deep growl, -2.5 st)

### Boss_HollowSentinel_Death_01.ogg — HollowSentinelDeath / HollowSentinelDeath

- Live asset: `rbxassetid://9118694131`
- Playback speed: 0.891 (ledger pitch -2.0 st)
- Loudness: -19.4 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Rock Tumble Ravine Crack Over Boulder 1 (SFX)](https://create.roblox.com/store/asset/9118694131) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Rock tumble ravine collapse, -2.0 st)
  - Creator Store [Church Bell Tolling 1 (SFX)](https://create.roblox.com/store/asset/9113804436) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Fading church bell toll, -3.0 st)
  - Creator Store [Goliath Vocal Deep Growling Voice 17 (SFX)](https://create.roblox.com/store/asset/9114628321) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Final dying Goliath groan, -3.0 st)

### Boss_Cinderlock_TellMelee_01.ogg — CinderlockTellMelee / CinderlockTellMelee

- Live asset: `rbxassetid://9113764330`
- Playback speed: 0.917 (ledger pitch -1.5 st)
- Loudness: -17.5 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Chains And Metal Impacts 4 (SFX)](https://create.roblox.com/store/asset/9113764330) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Forge chain whip, -1.5 st)
  - Creator Store [Fire Whoosh 6 (SFX)](https://create.roblox.com/store/asset/9114446277) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Hot furnace whoosh, -1.0 st)

### Boss_Cinderlock_TellBreaker_01.ogg — CinderlockTellBreaker / CinderlockTellBreaker

- Live asset: `rbxassetid://9114428740`
- Playback speed: 0.917 (ledger pitch -1.5 st)
- Loudness: -19.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Fireball Pass By 1 (SFX)](https://create.roblox.com/store/asset/9114428740) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Reversed 0.60s furnace inhale, -1.5 st)
  - Creator Store [Anvil Hits Ringing Metal Clinks Blacksmith 6 (SFX)](https://create.roblox.com/store/asset/9113133597) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Ringing blacksmith anvil hit, -1.5 st)

### Boss_Cinderlock_Attack_01.ogg — CinderlockAttack / CinderlockAttack

- Live asset: `rbxassetid://9113445305`
- Playback speed: 0.891 (ledger pitch -2.0 st)
- Loudness: -20.2 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Blacksmith Anvil Hammer Hits 1 (SFX)](https://create.roblox.com/store/asset/9113445305) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Blacksmith anvil hammer hit, -2.0 st)
  - Creator Store [Pyro Fire Ball Burst 7 (SFX)](https://create.roblox.com/store/asset/9117985933) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Pyro fireball burst, -2.0 st)

### Boss_Cinderlock_Attack_02.ogg — CinderlockAttack / CinderlockAttack2

- Live asset: `rbxassetid://9113447467`
- Playback speed: 0.866 (ledger pitch -2.5 st)
- Loudness: -20.4 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Blacksmith Anvil Hammer Hits 16 (SFX)](https://create.roblox.com/store/asset/9113447467) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Blacksmith anvil hammer hit, -2.5 st)
  - Creator Store [Pyro Fire Ball Burst 7 (SFX)](https://create.roblox.com/store/asset/9117985933) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Pyro fireball burst, -2.0 st)

### Boss_Cinderlock_Hurt_01.ogg — CinderlockHurt / CinderlockHurt

- Live asset: `rbxassetid://9113133597`
- Playback speed: 0.944 (ledger pitch -1.0 st)
- Loudness: -18.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Anvil Hits Ringing Metal Clinks Blacksmith 6 (SFX)](https://create.roblox.com/store/asset/9113133597) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Anvil plate impact, -1.0 st)
  - Creator Store [Fire Burst 5 (SFX)](https://create.roblox.com/store/asset/9114429740) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Short furnace vent burst)

### Boss_Cinderlock_Death_01.ogg — CinderlockDeath / CinderlockDeath

- Live asset: `rbxassetid://9113445305`
- Playback speed: 0.841 (ledger pitch -3.0 st)
- Loudness: -16.8 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Blacksmith Anvil Hammer Hits 1 (SFX)](https://create.roblox.com/store/asset/9113445305) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Anvil crash, -3.0 st)
  - Creator Store [Chains And Metal Impacts 4 (SFX)](https://create.roblox.com/store/asset/9113764330) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Falling heavy chains, -2.5 st)
  - Creator Store [Fireplace Constant Burning Flame 4 (SFX)](https://create.roblox.com/store/asset/9112780462) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Dying furnace fire, -1.5 st)

### Boss_Glasscrown_TellBlade_01.ogg — GlasscrownTellBlade / GlasscrownTellBlade

- Live asset: `rbxassetid://9125647212`
- Playback speed: 1.029 (ledger pitch 0.5 st)
- Loudness: -18.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Magic Whooshes Pass Bys Metallic Shimmering  (SFX)](https://create.roblox.com/store/asset/9125647212) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Shimmering metallic whoosh, +0.5 st)
  - Creator Store [Glass Tinks 2 (SFX)](https://create.roblox.com/store/asset/9114619050) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Real glass tink chime)

### Boss_Glasscrown_TellMirror_01.ogg — GlasscrownTellMirror / GlasscrownTellMirror

- Live asset: `rbxassetid://9114590297`
- Playback speed: 0.944 (ledger pitch -1.0 st)
- Loudness: -18.6 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Glass Break 1 (SFX)](https://create.roblox.com/store/asset/9114590297) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Reversed 0.65s glass swell, -1.0 st)
  - Creator Store [Magic Zoom Up Sharp Tubular Whoosh Fast Hiss (SFX)](https://create.roblox.com/store/asset/9125648149) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Tubular mirror zoom, -1.0 st)
  - Creator Store [Glass Tinks 3 (SFX)](https://create.roblox.com/store/asset/9114619221) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Glass tink overtone)

### Boss_Glasscrown_Attack_01.ogg — GlasscrownAttack / GlasscrownAttack

- Live asset: `rbxassetid://9126229255`
- Playback speed: 1.091 (ledger pitch 1.5 st)
- Loudness: -18.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Whoosh By Fast Airy Swooshing Whipping Thuds (SFX)](https://create.roblox.com/store/asset/9126229255) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Fast razor whoosh, +1.5 st)
  - Creator Store [Glass Breaks 2 (SFX)](https://create.roblox.com/store/asset/9114591515) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Real glass break, -0.5 st)

### Boss_Glasscrown_Attack_02.ogg — GlasscrownAttack / GlasscrownAttack2

- Live asset: `rbxassetid://9126229255`
- Playback speed: 1.091 (ledger pitch 1.5 st)
- Loudness: -20.8 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Whoosh By Fast Airy Swooshing Whipping Thuds (SFX)](https://create.roblox.com/store/asset/9126229255) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Fast razor whoosh, +1.5 st)
  - Creator Store [Glass Break 2 (SFX)](https://create.roblox.com/store/asset/9114590265) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Real glass break, -1.5 st)

### Boss_Glasscrown_Hurt_01.ogg — GlasscrownHurt / GlasscrownHurt

- Live asset: `rbxassetid://9114590297`
- Playback speed: 1.029 (ledger pitch 0.5 st)
- Loudness: -20.4 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Glass Break 1 (SFX)](https://create.roblox.com/store/asset/9114590297) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Glass break, +0.5 st)
  - Creator Store [Glass Tinks 5 (SFX)](https://create.roblox.com/store/asset/9114618924) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Glass tink tail)

### Boss_Glasscrown_Death_01.ogg — GlasscrownDeath / GlasscrownDeath

- Live asset: `rbxassetid://9114591515`
- Playback speed: 0.891 (ledger pitch -2.0 st)
- Loudness: -18.8 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Glass Breaks 2 (SFX)](https://create.roblox.com/store/asset/9114591515) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Primary mirror shatter, -2.0 st)
  - Creator Store [Glass Break 2 (SFX)](https://create.roblox.com/store/asset/9114590265) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Secondary cascade, -1.0 st)
  - Creator Store [Glass Tinks 2 (SFX)](https://create.roblox.com/store/asset/9114619050) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Trailing glass tinks)

### Boss_Riftmason_TellStone_01.ogg — RiftmasonTellStone / RiftmasonTellStone

- Live asset: `rbxassetid://9118608925`
- Playback speed: 1.0 (ledger pitch 0.0 st)
- Loudness: -17.6 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Rock Hits Rock On Rock Various Versions 8 (SFX)](https://create.roblox.com/store/asset/9118608925) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Sharp granite chisel tap)
  - Creator Store [Rock Scrape Huge Boulder Movement Across Dir (SFX)](https://create.roblox.com/store/asset/9125883255) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Huge boulder movement, -1.5 st)

### Boss_Riftmason_TellRift_01.ogg — RiftmasonTellRift / RiftmasonTellRift

- Live asset: `rbxassetid://9120769331`
- Playback speed: 0.866 (ledger pitch -2.5 st)
- Loudness: -20.4 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Wind Whoosh Sonic Boom Low End Impact 1 (SFX)](https://create.roblox.com/store/asset/9120769331) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Reversed low-end wind boom pull, -2.5 st)
  - Creator Store [Rock Scrape On Concrete Constant Dragging Dr (SFX)](https://create.roblox.com/store/asset/9125883698) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Grinding concrete seam, -2.0 st)

### Boss_Riftmason_Attack_01.ogg — RiftmasonAttack / RiftmasonAttack

- Live asset: `rbxassetid://9118585250`
- Playback speed: 0.866 (ledger pitch -2.5 st)
- Loudness: -25.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Rock Cracks Big Boulder Hits 4 (SFX)](https://create.roblox.com/store/asset/9118585250) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Big boulder impact, -2.5 st)
  - Creator Store [Wind Whoosh Sonic Boom Low End Impact 1 (SFX)](https://create.roblox.com/store/asset/9120769331) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Low-end rift shock, -2.0 st)

### Boss_Riftmason_Attack_02.ogg — RiftmasonAttack / RiftmasonAttack2

- Live asset: `rbxassetid://9118617342`
- Playback speed: 0.891 (ledger pitch -2.0 st)
- Loudness: -20.2 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Rock Impact Large Hit Scrape 1 (SFX)](https://create.roblox.com/store/asset/9118617342) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Big boulder impact, -2.0 st)
  - Creator Store [Wind Whoosh Sonic Boom Low End Impact 1 (SFX)](https://create.roblox.com/store/asset/9120769331) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Low-end rift shock, -2.0 st)

### Boss_Riftmason_Hurt_01.ogg — RiftmasonHurt / RiftmasonHurt

- Live asset: `rbxassetid://9125869504`
- Playback speed: 0.917 (ledger pitch -1.5 st)
- Loudness: -26.8 LUFS
- Status: direct Creator Store
- Layers:
  - Creator Store [Rock Cracks Rock Hitting Rock Impact Debris  (SFX)](https://create.roblox.com/store/asset/9125869504) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Rock cracks & debris, -1.5 st)

### Boss_Riftmason_Death_01.ogg — RiftmasonDeath / RiftmasonDeath

- Live asset: `rbxassetid://9118694131`
- Playback speed: 0.866 (ledger pitch -2.5 st)
- Loudness: -23.9 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Rock Tumble Ravine Crack Over Boulder 1 (SFX)](https://create.roblox.com/store/asset/9118694131) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Ravine boulder collapse, -2.5 st)
  - Creator Store [Rock Drops Smashes Impacts Hits Some Rocking (SFX)](https://create.roblox.com/store/asset/9125869797) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Falling rock smashes, -2.0 st)
  - Creator Store [Wind Whoosh Sonic Boom Low End Impact 1 (SFX)](https://create.roblox.com/store/asset/9120769331) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Sealing rift low boom, -3.0 st)

### Boss_Uncrowned_TellBlade_01.ogg — UncrownedTellBlade / UncrownedTellBlade

- Live asset: `rbxassetid://9119742466`
- Playback speed: 0.917 (ledger pitch -1.5 st)
- Loudness: -17.9 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Sword Draw Clang Unsheathing Two Sabers 1 (SFX)](https://create.roblox.com/store/asset/9119742466) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Sword draw clang, -1.5 st)
  - Creator Store [Church Bell Tolling 2 (SFX)](https://create.roblox.com/store/asset/9113804573) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Cathedral bell overtone, -1.5 st)

### Boss_Uncrowned_TellJudgment_01.ogg — UncrownedTellJudgment / UncrownedTellJudgment

- Live asset: `rbxassetid://9113804436`
- Playback speed: 0.866 (ledger pitch -2.5 st)
- Loudness: -17.4 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Church Bell Tolling 1 (SFX)](https://create.roblox.com/store/asset/9113804436) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Church bell tolling 1, -2.5 st)
  - Creator Store [Gong Hit Resonant Trail 1 (SFX)](https://create.roblox.com/store/asset/9114630316) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Gong resonant trail, -2.0 st)

### Boss_Uncrowned_Attack_01.ogg — UncrownedAttack / UncrownedAttack

- Live asset: `rbxassetid://9119028721`
- Playback speed: 0.891 (ledger pitch -2.0 st)
- Loudness: -21.5 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Sever Metal Hit 2 (SFX)](https://create.roblox.com/store/asset/9119028721) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Heavy steel/axe cleave, -2.0 st)
  - Creator Store [Gong Hit Resonant Trail 3 (SFX)](https://create.roblox.com/store/asset/9114630450) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Resonant gong weight, -2.0 st)

### Boss_Uncrowned_Attack_02.ogg — UncrownedAttack / UncrownedAttack2

- Live asset: `rbxassetid://9113225187`
- Playback speed: 0.891 (ledger pitch -2.0 st)
- Loudness: -17.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Axe Impact Big Hits Against Concrete 2 (SFX)](https://create.roblox.com/store/asset/9113225187) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Heavy steel/axe cleave, -2.0 st)
  - Creator Store [Gong Hit Resonant Trail 3 (SFX)](https://create.roblox.com/store/asset/9114630450) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Resonant gong weight, -2.0 st)

### Boss_Uncrowned_Hurt_01.ogg — UncrownedHurt / UncrownedHurt

- Live asset: `rbxassetid://9119072674`
- Playback speed: 0.917 (ledger pitch -1.5 st)
- Loudness: -18.0 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Shield Clang As Hit Metal Sword Hubcap 2 (SFX)](https://create.roblox.com/store/asset/9119072674) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Shield/plate clang, -1.5 st)
  - Creator Store [Armor Metal Clanks To Ground 1 (SFX)](https://create.roblox.com/store/asset/9113157481) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Armor clank, -1.0 st)

### Boss_Uncrowned_Death_01.ogg — UncrownedDeath / UncrownedDeath

- Live asset: `rbxassetid://9113804436`
- Playback speed: 0.841 (ledger pitch -3.0 st)
- Loudness: -17.9 LUFS
- Status: placeholder pending layered upload
- Layers:
  - Creator Store [Church Bell Tolling 1 (SFX)](https://create.roblox.com/store/asset/9113804436) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Final cathedral bell toll, -3.0 st)
  - Creator Store [Gong Hit Resonant Trail 1 (SFX)](https://create.roblox.com/store/asset/9114630316) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Gong resonant finale, -2.5 st)
  - Creator Store [Rock Tumble Ravine Crack Over Boulder 1 (SFX)](https://create.roblox.com/store/asset/9118694131) by Pro Sound Effects — Roblox Creator Store License (free for Roblox experiences) (Settling tower masonry, -2.0 st)
  - CC0 Freesound [feeling of wind echoing through an old stone church or temple](https://freesound.org/people/szegvari/sounds/843126/) by szegvari — CC0 1.0 Universal (Fading temple corridor wind)

