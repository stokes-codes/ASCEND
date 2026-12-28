# SFX-01 cue coverage and asset provenance

Status: **implementation notes for the current client cue table**, plus a **proposal-only** Floor 1+ / cutscene / voice-line roadmap. This file does not change combat timing, remotes, or animation contracts. Headless checks do not prove live Roblox Studio playback.

Public combat, tell, stinger, and Floor 1 IDs below are the ProSoundEffects Creator Store sounds already wired in `src/client/Audio/Cues.luau`. UI clicks stay on built-in Roblox engine clips. Empty `assetId` values are mute-safe placeholders: `Router` drops them as `empty-asset` and never throws.

Joshua's Slice 0 playtest rejected water and other off-genre engine clips for combat. Those filenames remain on the forbidden list in `Cues.forbiddenCombat()`.

## Current cue table

| Cue | Asset ID | Provenance | Bus | Volume | playbackSpeed | pitchJitter | Limitations |
|---|---|---|---|---|---|---|---|
| BasicSwing1 | `rbxassetid://9119749498` | Public ProSoundEffects Creator Store (Sword Swishes 1) | sfx | 0.62 | 0.96 | 0.05 | Catalog clip, not an original ASCEND recording. Needs Studio mix listen. |
| BasicSwing2 | `rbxassetid://9119750035` | Public ProSoundEffects Creator Store (Sword Swishes 2) | sfx | 0.64 | 0.94 | 0.05 | Same as above. |
| BasicSwing3 | `rbxassetid://9119750537` | Public ProSoundEffects Creator Store (Sword Whip 101) | sfx | 0.76 | 0.90 | 0.04 | Heavier combo finisher; confirm it still reads on mobile speakers. |
| Skill1Swing | `rbxassetid://9114428742` | Public ProSoundEffects Creator Store (Fireball Burning Whoosh By 1) | sfx | 0.74 | 0.92 | 0.04 | Flame presentation only. |
| HitImpact | `rbxassetid://9119746759` | Public ProSoundEffects Creator Store (Sword Hit 3) | sfx | 0.70 | 0.93 | 0.05 | Spatial. Misses stay quiet. Must not regress to `impact_water.mp3`. |
| HitKill | `rbxassetid://9119745892` | Public ProSoundEffects Creator Store (Sword Duel 102) | sfx | 0.80 | 0.88 | 0.04 | Spatial killing-blow layer under Stalker death. |
| PlayerHurt | `rbxassetid://9117969687` | Public ProSoundEffects Creator Store (Punch Kit Beefy Hit 2) | sfx | 0.68 | 0.90 | 0.04 | Open hit only; Block uses BlockClang. |
| BlockRaise | `rbxassetid://9119742469` | Public ProSoundEffects Creator Store (Unsheathing Two Sabers 2) | sfx | 0.46 | 0.95 | 0.03 | Guard-up cue, quieter than the absorb clang. |
| BlockClang | `rbxassetid://9119747485` | Public ProSoundEffects Creator Store (Long Metallic Ring Decay 3) | sfx | 0.74 | 0.94 | 0.04 | Block absorb. |
| ParryWindow | `rbxassetid://9119743543` | Public ProSoundEffects Creator Store (Unsheathing Two Sabers 15) | sfx | 0.48 | 1.00 | 0.03 | Window open, not the success confirm. |
| ParryClang | `rbxassetid://9119747736` | Public ProSoundEffects Creator Store (Long Metallic Ring Decay 5) | sfx | 0.82 | 0.96 | 0.03 | Successful parry. Must stay readable with audio muted via pose and mana tick. |
| ParryFail | `rbxassetid://9119748903` | Public ProSoundEffects Creator Store (Slide Into Scabbard 1) | sfx | 0.40 | 0.92 | 0.02 | Shared source clip with StalkerRecoverTell, different speed/volume. |
| DodgeWhoosh | `rbxassetid://9120701845` | Public ProSoundEffects Creator Store (Fast Passing Swooshes Tubular 2) | sfx | 0.60 | 1.00 | 0.04 | Local input and snapshot echo share rapid-repeat suppression. |
| StalkerSwipeTell | `rbxassetid://9119748718` | Public ProSoundEffects Creator Store (Sword Scrape 402) | sfx | 0.68 | 0.94 | 0.03 | Spatial support only. Tell pose and floor shape remain mandatory. |
| StalkerLungeTell | `rbxassetid://9113985604` | Public ProSoundEffects Creator Store (Creature Roar / Gate Creaks 1) | sfx | 0.70 | 0.88 | 0.03 | Spatial support only. |
| StalkerRecoverTell | `rbxassetid://9119748903` | Public ProSoundEffects Creator Store (Slide Into Scabbard 1) | sfx | 0.38 | 0.85 | 0.02 | Lowered recover; same source as ParryFail. |
| StalkerDeath | `rbxassetid://9114038441` | Public ProSoundEffects Creator Store (Demon Pained Screeches 4) | sfx | 0.72 | 0.92 | 0.03 | No extra gore. Spatial. |
| VictoryStinger | `rbxassetid://9113802971` | Public ProSoundEffects Creator Store (Church Bell 1) | sfx | 0.78 | 0.96 | 0.00 | **Long toll, about 24 s.** Studio must confirm it does not overrun the 5 s victory countdown, Skip, or Sanctuary return. A shorter licensed replacement is still open. |
| DefeatStinger | `rbxassetid://9120705982` | Public ProSoundEffects Creator Store (Whoosh Explosion 1) | sfx | 0.80 | 0.90 | 0.00 | Confirm it does not mask the defeat overlay. |
| UiHover | `rbxasset://sounds/clickfast.wav` | Roblox built-in UI click | ui | 0.28 | 1.00 | 0.00 | Placeholder engine clip. Combat must not reuse UI/engine files. |
| UiClick | `rbxasset://sounds/button.wav` | Roblox built-in UI click | ui | 0.46 | 1.00 | 0.00 | Placeholder engine clip. |
| UiClose | `rbxasset://sounds/switch.wav` | Roblox built-in UI click | ui | 0.40 | 1.00 | 0.00 | Placeholder engine clip. |
| SanctuaryAmbience | `""` | Silent placeholder | ambience | 0.22 | 1.00 | 0.00 | Stays silent until an original or verified licensed bed exists. Empty ID no-ops. |
| Floor1Ambience | `rbxassetid://9125351901` | Public ProSoundEffects Creator Store (Afterworld rumbling ambience) | ambience | 0.18 | 1.00 | 0.00 | Subtle loop. Confirm it does not mask tells. |
| FootstepStone | `""` | Silent placeholder | sfx | 0.34 | 1.00 | 0.04 | Planned material hook. Not routed from movement yet. |
| FootstepAsh | `""` | Silent placeholder | sfx | 0.32 | 0.98 | 0.04 | Planned material hook. Not routed from movement yet. |
| FootstepMetal | `""` | Silent placeholder | sfx | 0.36 | 1.02 | 0.03 | Planned material hook. Not routed from movement yet. |
| FootstepWood | `""` | Silent placeholder | sfx | 0.34 | 0.97 | 0.04 | Planned material hook. Not routed from movement yet. |
| ChestOpen | `""` | Silent placeholder | sfx | 0.58 | 0.96 | 0.02 | Planned reward hook. No chest runtime in this package. |
| RewardGrant | `""` | Silent placeholder | sfx | 0.52 | 1.00 | 0.00 | Planned reward hook. Server still owns grants. |
| CutsceneStinger | `""` | Silent placeholder | sfx | 0.70 | 1.00 | 0.00 | Planned cutscene hook. Skip cutoff is not wired to U01 Skip in this package. |
| KeeperChime | `""` | Silent placeholder | sfx | 0.48 | 1.00 | 0.00 | Planned Keeper presentation hook. |
| BossIntroHit | `""` | Silent placeholder | sfx | 0.76 | 0.92 | 0.00 | Planned boss-intro hook. HollowSentinel remains the temporary test boss. |
| VoiceKeeper | `""` | Silent placeholder; proposal-only voice slot | sfx | 0.80 | 1.00 | 0.00 | Gated on STORY-01 copy lock, Joshua approval, and Roblox Creator Hub upload/moderation. |
| VoiceBossCinderlock | `""` | Silent placeholder; proposal-only voice slot | sfx | 0.82 | 1.00 | 0.00 | Same gate. Canon boss name only; no voice take exists. |
| VoiceBossGlasscrown | `""` | Silent placeholder; proposal-only voice slot | sfx | 0.82 | 1.00 | 0.00 | Same gate. |
| VoiceBossRiftmason | `""` | Silent placeholder; proposal-only voice slot | sfx | 0.82 | 1.00 | 0.00 | Same gate. |
| VoiceBossUncrowned | `""` | Silent placeholder; proposal-only voice slot | sfx | 0.82 | 1.00 | 0.00 | Same gate. |

Default bus mix before a named preset: master `1`, sfx `1`, ui `0.85`, ambience `0.7`. Named presets live in `src/client/Audio/Presets.luau`: `Default`, `CombatFocus`, `LowAmbience`, `CutsceneDuck`.

Consecutive plays of a cue with non-zero `pitchJitter` cycle discrete PlaybackSpeed values so rapid swings and impacts avoid an identical back-to-back rate. Headless tests can freeze the jitter unit through `Router.setVariationUnit`.

## Mix presets

| Preset | Master | SFX | UI | Ambience | Intent |
|---|---|---|---|---|---|
| Default | 1.00 | 1.00 | 0.85 | 0.70 | Original bus defaults. |
| CombatFocus | 1.00 | 1.00 | 0.70 | 0.35 | Keep swings, tells, and impacts forward. |
| LowAmbience | 1.00 | 0.90 | 0.85 | 0.25 | Quieter Sanctuary / Floor 1 beds. |
| CutsceneDuck | 1.00 | 0.35 | 0.90 | 0.20 | Duck combat and beds under a future cutscene or Keeper line. |

These numbers are audition starting points. They are not Studio-measured loudness.

## Planned Floor 1+ / cutscene / voice-line roadmap

Proposal only. No new licensed IDs are assigned here. No paid assets. No Creator Hub uploads.

| Slot | Cue hooks | Provenance target | Status | Notes |
|---|---|---|---|---|
| Material footsteps: stone | FootstepStone | Licensed natural footstep, later original if recorded | Hook only, `""` | Needs ART-02 / floor material tags before routing. Mute-safe: movement still reads from animation. |
| Material footsteps: ash | FootstepAsh | Licensed natural footstep | Hook only, `""` | Floor 1 ash / cinder read. |
| Material footsteps: metal | FootstepMetal | Licensed natural footstep | Hook only, `""` | Grates, gates, Sanctuary metal. |
| Material footsteps: wood | FootstepWood | Licensed natural footstep | Hook only, `""` | Doors, props, later rest rooms. |
| Movement | DodgeWhoosh now; future land / jump hooks | Existing dodge clip; later licensed movement | Dodge live; others unplanned as separate cues | Do not restore rejected `action_jump.mp3` / `action_falling.mp3`. |
| Enemy cues | StalkerSwipeTell, StalkerLungeTell, StalkerRecoverTell, StalkerDeath | Current ProSoundEffects set | Live | Future archetypes need distinct tells. Audio stays support; pose and shape stay mandatory. |
| UI | UiHover, UiClick, UiClose | Built-in clicks now; original UI later | Live placeholders | U01 owns settings chrome. Volume/mute/preset APIs are ready. |
| Chest / reward | ChestOpen, RewardGrant | Licensed chest and confirm | Hook only, `""` | Server owns grants. Client cue must never imply a payout. |
| Sanctuary ambience | SanctuaryAmbience | Original bed preferred | Silent `""` | Keep silent rather than reuse a rejected engine loop. |
| Floor 1 ambience | Floor1Ambience | Current Afterworld rumble | Live | Recheck against tell readability. |
| Cutscene stingers | CutsceneStinger, VictoryStinger, DefeatStinger | Victory/defeat live; cutscene empty | Partial | Victory bell tail is the open Studio risk. Skip should eventually cut stingers; that wiring is not in this package. |
| Keeper chime | KeeperChime | Licensed or original chime | Hook only, `""` | Coordinate with STORY-01 Keeper copy. |
| Boss intro hits | BossIntroHit | Licensed impact / braam | Hook only, `""` | One hit, not a loop. HollowSentinel stays temporary. |
| Optional ElevenLabs voice lines | VoiceKeeper, VoiceBossCinderlock, VoiceBossGlasscrown, VoiceBossRiftmason, VoiceBossUncrowned | Future ElevenLabs takes, only after gates | **Proposal-only** | Gated on STORY-01 copy lock, Joshua approval, and Roblox Creator Hub upload/moderation. Empty IDs fall back to text. No spending or upload in this package. |

## Out of scope for this package

- Live Roblox Studio Play / listening
- Replacing the ~24 s VictoryStinger without a verified shorter licensed ID and Joshua's audition
- Wiring footsteps, chests, cutscenes, or voice to CombatController, Slice0UI, or animation modules
- Server Bootstrap activation, remotes, `Types`, or `ServiceTypes`
