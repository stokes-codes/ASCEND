--!strict
-- Dark-fantasy cue table for ASCEND client audio.
-- Round 2 wires the approved 70-cue set. Single-source Creator Store clips use
-- rbxassetid:// directly. Layered masters stay as interim stand-ins until Joshua
-- approves upload. Empty or unloadable IDs skip playback; they never throw.
-- This module has no Roblox Instance dependency so headless Luau can require it.

export type Bus = "sfx" | "ui" | "ambience"
export type Cue = {
	id: string,
	family: string,
	bus: Bus,
	-- Relative loudness before master / bus volume. Clamped to [0, 1] at play time.
	volume: number,
	looped: boolean,
	-- Seconds before the same family may fire again. Rapid repeats are dropped.
	minInterval: number,
	-- Maximum overlapping one-shots of this family. Extra requests reuse or drop instead of stacking.
	maxVoices: number,
	-- rbxassetid:// for combat; rbxasset:// for leftover UI placeholders; "" disables the cue.
	assetId: string,
	placeholder: boolean,
	-- 3D tell audio is optional; mute-safe visuals remain mandatory.
	spatial: boolean,
	-- Base Sound.PlaybackSpeed. Recreates the ledger pitch in semitones.
	playbackSpeed: number,
	-- Max +/- PlaybackSpeed jitter. Runtime applies it; tests pass a fixed unit.
	pitchJitter: number,
	note: string,
}

local SPEED_MIN = 0.5
local SPEED_MAX = 1.5
local JITTER_MAX = 0.08

-- Public ProSoundEffects catalog IDs, verified as AssetType Sound.
local SFX = table.freeze({
	swing1 = "rbxassetid://9119749498", -- Sword Swishes 1
	swing2 = "rbxassetid://9119750035", -- Sword Swishes 2
	swing3 = "rbxassetid://9119750537", -- Sword Whip 101
	skill1 = "rbxassetid://9114428742", -- Fireball Burning Whoosh By 1
	kill = "rbxassetid://9119745892", -- Sword Duel 102
	hurt = "rbxassetid://9117969687", -- Punch Kit Beefy Hit 2
	blockRaise = "rbxassetid://9119742469", -- Sword Draw Clang Unsheathing Two Sabers 2
	blockClang = "rbxassetid://9119747485", -- Sword Long Metallic Ring Decay 3
	parryWindow = "rbxassetid://9119743543", -- Sword Draw Clang Unsheathing Two Sabers 15
	sheathe = "rbxassetid://9119748903", -- Sword Slide Into Scabbard 1
	dodge = "rbxassetid://9120701845", -- Whoosh Bys Fast Passing Swooshes Tubular 2
	death = "rbxassetid://9114038441", -- Demon Scream By Pained Screeches Wheezing 4
	victory = "rbxassetid://9113802971", -- Church Bell 1
	defeat = "rbxassetid://9120705982", -- Whoosh Explosion 1
	floor1 = "rbxassetid://9125351901", -- Afterworld Ambience Weird Rumbling Ambience
	uiHover = "rbxasset://sounds/clickfast.wav",
	uiClose = "rbxasset://sounds/switch.wav",
})

local function cue(
	id: string,
	bus: Bus,
	volume: number,
	looped: boolean,
	minInterval: number,
	maxVoices: number,
	assetId: string,
	spatial: boolean,
	playbackSpeed: number,
	pitchJitter: number,
	placeholder: boolean,
	note: string,
	family: string?
): Cue
	return {
		id = id,
		family = family or id,
		bus = bus,
		volume = volume,
		looped = looped,
		minInterval = minInterval,
		maxVoices = maxVoices,
		assetId = assetId,
		placeholder = placeholder,
		spatial = spatial,
		playbackSpeed = playbackSpeed,
		pitchJitter = pitchJitter,
		note = note,
	}
end

local LIST: { Cue } = {
	cue("BasicSwing1", "sfx", 0.62, false, 0.08, 2, SFX.swing1, false, 0.96, 0.05, false, "ProSoundEffects Sword Swishes 1", "BasicSwing1"),
	cue("BasicSwing2", "sfx", 0.64, false, 0.08, 2, SFX.swing2, false, 0.94, 0.05, false, "ProSoundEffects Sword Swishes 2", "BasicSwing2"),
	cue("BasicSwing3", "sfx", 0.76, false, 0.08, 2, SFX.swing3, false, 0.90, 0.04, false, "ProSoundEffects Sword Whip 101, heavier combo finisher", "BasicSwing3"),
	cue("Skill1Swing", "sfx", 0.74, false, 0.20, 1, SFX.skill1, false, 0.92, 0.04, false, "Legacy Flame whoosh; Flame Skill1 now uses FlameCinderSweep", "Skill1Swing"),
	cue("HitKill", "sfx", 0.80, false, 0.08, 2, SFX.kill, true, 0.88, 0.04, false, "ProSoundEffects Sword Duel 102, heavy killing-blow impact", "HitKill"),
	cue("PlayerHurt", "sfx", 0.68, false, 0.10, 1, SFX.hurt, false, 0.90, 0.04, false, "ProSoundEffects Punch Kit Beefy Hit 2", "PlayerHurt"),
	cue("BlockRaise", "sfx", 0.46, false, 0.12, 1, SFX.blockRaise, false, 0.95, 0.03, false, "ProSoundEffects unsheathe clang, guard comes up", "BlockRaise"),
	cue("BlockClang", "sfx", 0.74, false, 0.08, 2, SFX.blockClang, false, 0.94, 0.04, false, "ProSoundEffects metallic ring, Block absorb", "BlockClang"),
	cue("ParryWindow", "sfx", 0.48, false, 0.12, 1, SFX.parryWindow, false, 1.00, 0.03, false, "ProSoundEffects unsheathe, parry window opens", "ParryWindow"),
	cue("ParryFail", "sfx", 0.40, false, 0.12, 1, SFX.sheathe, false, 0.92, 0.02, false, "ProSoundEffects sword slide into scabbard", "ParryFail"),
	cue("DodgeWhoosh", "sfx", 0.60, false, 0.16, 1, SFX.dodge, false, 1.00, 0.04, false, "ProSoundEffects fast passing whoosh", "DodgeWhoosh"),
	cue("StalkerDeath", "sfx", 0.72, false, 0.10, 3, SFX.death, true, 0.92, 0.03, false, "Fallback death for unknown enemies; HollowStalker uses HollowStalkerDeath", "StalkerDeath"),
	cue("VictoryStinger", "sfx", 0.78, false, 1.00, 1, SFX.victory, false, 0.96, 0.00, false, "ProSoundEffects Church Bell 1, gothic toll", "VictoryStinger"),
	cue("DefeatStinger", "sfx", 0.80, false, 1.00, 1, SFX.defeat, false, 0.90, 0.00, false, "ProSoundEffects Whoosh Explosion 1", "DefeatStinger"),
	cue("UiHover", "ui", 0.28, false, 0.06, 1, SFX.uiHover, false, 1.00, 0.00, true, "Built-in UI hover click", "UiHover"),
	cue("UiClose", "ui", 0.40, false, 0.08, 1, SFX.uiClose, false, 1.00, 0.00, true, "Built-in UI shrink-close", "UiClose"),
	cue("Floor1Ambience", "ambience", 0.18, true, 0.00, 1, SFX.floor1, false, 1.00, 0.00, false, "ProSoundEffects Afterworld rumbling ambience, subtle loop", "Floor1Ambience"),
	-- Round 2 approved cues. Variant families keep the ledger cue id as `family`.
	cue("FlameCinderSweep", "sfx", 0.55, false, 0.18, 1, "rbxassetid://9114446852", false, 1.000, 0.03, true, "Interim Creator Store stand-in for layered master Flame_CinderSweep_01.ogg; waiting on approved upload. Best source: Fire Whoosh 15 (SFX) (9114446852)", "FlameCinderSweep"),
	cue("FlameCinderSweep2", "sfx", 0.60, false, 0.18, 1, "rbxassetid://9114446277", false, 0.944, 0.03, true, "Interim Creator Store stand-in for layered master Flame_CinderSweep_02.ogg; waiting on approved upload. Best source: Fire Whoosh 6 (SFX) (9114446277)", "FlameCinderSweep"),
	cue("FlameHearthstep", "sfx", 0.70, false, 0.18, 1, "rbxassetid://9114428748", false, 0.944, 0.03, true, "Interim Creator Store stand-in for layered master Flame_Hearthstep_01.ogg; waiting on approved upload. Best source: Fireball Burning Whoosh By 2 (SFX) (9114428748)", "FlameHearthstep"),
	cue("FlamePyreRing", "sfx", 0.59, false, 0.18, 1, "rbxassetid://9112780561", false, 1.000, 0.03, true, "Interim Creator Store stand-in for layered master Flame_PyreRing_01.ogg; waiting on approved upload. Best source: Fire Whoosh 1 (SFX) (9112780561)", "FlamePyreRing"),
	cue("FlameAshenVerdict", "sfx", 0.37, false, 0.18, 1, "rbxassetid://9114428742", false, 1.000, 0.03, true, "Interim Creator Store stand-in for layered master Flame_AshenVerdict_01.ogg; waiting on approved upload. Best source: Fireball Burning Whoosh By 1 (SFX) (9114428742)", "FlameAshenVerdict"),
	cue("FrostBolt", "sfx", 0.66, false, 0.18, 1, "rbxassetid://9126229255", false, 1.091, 0.03, true, "Interim Creator Store stand-in for layered master Frost_FrostBolt_01.ogg; waiting on approved upload. Best source: Whoosh By Fast Airy Swooshing Whipping Thuds (SFX) (9126229255)", "FrostBolt"),
	cue("FrostBolt2", "sfx", 0.58, false, 0.18, 1, "rbxassetid://9126229255", false, 1.091, 0.03, true, "Interim Creator Store stand-in for layered master Frost_FrostBolt_02.ogg; waiting on approved upload. Best source: Whoosh By Fast Airy Swooshing Whipping Thuds (SFX) (9126229255)", "FrostBolt"),
	cue("FrostRimeField", "sfx", 0.37, false, 0.18, 1, "rbxassetid://9112796414", false, 0.944, 0.03, true, "Interim Creator Store stand-in for layered master Frost_RimeField_01.ogg; waiting on approved upload. Best source: Ice Cracking And Splintering 1 (SFX) (9112796414)", "FrostRimeField"),
	cue("FrostIceguard", "sfx", 0.70, false, 0.18, 1, "rbxassetid://9114855870", false, 0.891, 0.03, true, "Interim Creator Store stand-in for layered master Frost_Iceguard_01.ogg; waiting on approved upload. Best source: Ice Block Drop To Concrete Shatter 1 (SFX) (9114855870)", "FrostIceguard"),
	cue("FrostStillheart", "sfx", 0.58, false, 0.18, 1, "rbxassetid://9120769331", false, 0.891, 0.03, true, "Interim Creator Store stand-in for layered master Frost_Stillheart_01.ogg; waiting on approved upload. Best source: Wind Whoosh Sonic Boom Low End Impact 1 (SFX) (9120769331)", "FrostStillheart"),
	cue("LightningVoltDash", "sfx", 0.70, false, 0.18, 1, "rbxassetid://9116275998", false, 1.000, 0.03, true, "Interim Creator Store stand-in for layered master Lightning_VoltDash_01.ogg; waiting on approved upload. Best source: Lightning Flashes Quick Electrical Bursts 13 (SFX) (9116275998)", "LightningVoltDash"),
	cue("LightningVoltDash2", "sfx", 0.70, false, 0.18, 1, "rbxassetid://9116274415", false, 0.944, 0.03, true, "Interim Creator Store stand-in for layered master Lightning_VoltDash_02.ogg; waiting on approved upload. Best source: Lightning Flashes Quick Electrical Bursts 36 (SFX) (9116274415)", "LightningVoltDash"),
	cue("LightningStaticNeedle", "sfx", 0.70, false, 0.18, 1, "rbxassetid://9114246318", false, 1.059, 0.03, true, "Interim Creator Store stand-in for layered master Lightning_StaticNeedle_01.ogg; waiting on approved upload. Best source: Electricity Static 1 (SFX) (9114246318)", "LightningStaticNeedle"),
	cue("LightningChainFlash", "sfx", 0.70, false, 0.18, 1, "rbxassetid://9116276946", false, 1.000, 0.03, true, "Interim Creator Store stand-in for layered master Lightning_ChainFlash_01.ogg; waiting on approved upload. Best source: Lightning Flashes Quick Electrical Bursts 21 (SFX) (9116276946)", "LightningChainFlash"),
	cue("LightningStormstride", "sfx", 0.65, false, 0.18, 1, "rbxassetid://9120016037", false, 0.944, 0.03, true, "Interim Creator Store stand-in for layered master Lightning_Stormstride_01.ogg; waiting on approved upload. Best source: Thunder Cracks Big Rumbling Blasts Booming 1 (SFX) (9120016037)", "LightningStormstride"),
	cue("HitImpact", "sfx", 0.70, false, 0.04, 3, "rbxassetid://9119746759", true, 1.000, 0.04, true, "Interim Creator Store stand-in for layered master Combat_HitImpact_01.ogg; waiting on approved upload. Best source: Sword Hit 3 (SFX) (9119746759)", "HitImpact"),
	cue("HitImpact2", "sfx", 0.70, false, 0.04, 3, "rbxassetid://9119746592", true, 0.955, 0.04, true, "Interim Creator Store stand-in for layered master Combat_HitImpact_02.ogg; waiting on approved upload. Best source: Sword Hit 2 (SFX) (9119746592)", "HitImpact"),
	cue("HitImpact3", "sfx", 0.70, false, 0.04, 3, "rbxassetid://9119746751", true, 1.041, 0.04, true, "Interim Creator Store stand-in for layered master Combat_HitImpact_03.ogg; waiting on approved upload. Best source: Sword Hit 4 (SFX) (9119746751)", "HitImpact"),
	cue("HitImpact4", "sfx", 0.70, false, 0.04, 3, "rbxassetid://9119028721", true, 0.972, 0.04, true, "Interim Creator Store stand-in for layered master Combat_HitImpact_04.ogg; waiting on approved upload. Best source: Sever Metal Hit 2 (SFX) (9119028721)", "HitImpact"),
	cue("ParryClang", "sfx", 0.74, false, 0.10, 1, "rbxassetid://9119072660", false, 1.000, 0.03, true, "Interim Creator Store stand-in for layered master Combat_ParryClang_01.ogg; waiting on approved upload. Best source: Shield Clang As Hit Metal Sword Hubcap 1 (SFX) (9119072660)", "ParryClang"),
	cue("ParryClang2", "sfx", 0.57, false, 0.10, 1, "rbxassetid://9119072674", false, 0.955, 0.03, true, "Interim Creator Store stand-in for layered master Combat_ParryClang_02.ogg; waiting on approved upload. Best source: Shield Clang As Hit Metal Sword Hubcap 2 (SFX) (9119072674)", "ParryClang"),
	cue("EnemyTellMelee", "sfx", 0.70, false, 0.20, 3, "rbxassetid://9119748381", true, 1.029, 0.03, false, "Round 2 Combat_EnemyTellMelee_01: Creator Store Sword Scrape 102 (SFX); Trimmed 0.62s sword scrape, +0.5 st", "EnemyTellMelee"),
	cue("EnemyTellRanged", "sfx", 0.70, false, 0.20, 3, "rbxassetid://9125572450", true, 0.917, 0.03, true, "Interim Creator Store stand-in for layered master Combat_EnemyTellRanged_01.ogg; waiting on approved upload. Best source: Gasps Male Deep Breaths Fast Pants Frightene (SFX) (9125572450)", "EnemyTellRanged"),
	cue("EnemyTellArea", "sfx", 0.70, false, 0.20, 3, "rbxassetid://9125883255", true, 0.891, 0.03, false, "Round 2 Combat_EnemyTellArea_01: Creator Store Rock Scrape Huge Boulder Movement Across Dir (SFX); Huge boulder movement rumble, -2.0 st", "EnemyTellArea"),
	cue("EnemyTellBoss", "sfx", 0.72, false, 0.20, 3, "rbxassetid://9113804436", true, 0.866, 0.03, true, "Interim Creator Store stand-in for layered master Combat_EnemyTellBoss_01.ogg; waiting on approved upload. Best source: Church Bell Tolling 1 (SFX) (9113804436)", "EnemyTellBoss"),
	cue("UiClick", "ui", 0.36, false, 0.05, 2, "rbxassetid://9118608925", false, 1.029, 0.00, true, "Interim Creator Store stand-in for layered master UI_Click_01.ogg; waiting on approved upload. Best source: Rock Hits Rock On Rock Various Versions 8 (SFX) (9118608925)", "UiClick"),
	cue("UiClick2", "ui", 0.36, false, 0.05, 2, "rbxassetid://9118608925", false, 0.955, 0.00, true, "Interim Creator Store stand-in for layered master UI_Click_02.ogg; waiting on approved upload. Best source: Rock Hits Rock On Rock Various Versions 8 (SFX) (9118608925)", "UiClick"),
	cue("UiClick3", "ui", 0.36, false, 0.05, 2, "rbxassetid://9118608925", false, 1.072, 0.00, true, "Interim Creator Store stand-in for layered master UI_Click_03.ogg; waiting on approved upload. Best source: Rock Hits Rock On Rock Various Versions 8 (SFX) (9118608925)", "UiClick"),
	cue("UiClick4", "ui", 0.36, false, 0.05, 2, "rbxassetid://9118587698", false, 1.000, 0.00, true, "Interim Creator Store stand-in for layered master UI_Click_04.ogg; waiting on approved upload. Best source: Rock Drop On Concrete Drops Breaks 3 (SFX) (9118587698)", "UiClick"),
	cue("PortalEnter", "sfx", 0.60, false, 1.00, 1, "rbxassetid://9114630316", false, 0.891, 0.00, true, "Interim Creator Store stand-in for layered master Transition_PortalEnter_01.ogg; waiting on approved upload. Best source: Gong Hit Resonant Trail 1 (SFX) (9114630316)", "PortalEnter"),
	cue("SanctuaryAmbience", "ambience", 0.18, true, 0.00, 1, "rbxassetid://9112780462", false, 1.000, 0.00, true, "Interim Creator Store stand-in for layered master Ambience_Sanctuary_Loop.ogg; waiting on approved upload. Best source: Fireplace Constant Burning Flame 4 (SFX) (9112780462)", "SanctuaryAmbience"),
	cue("StalkerSwipeTell", "sfx", 0.33, false, 0.20, 3, "rbxassetid://9119748688", true, 1.059, 0.03, true, "Interim Creator Store stand-in for layered master Enemy_HollowStalker_TellSwipe_01.ogg; waiting on approved upload. Best source: Sword Scrape 5 (SFX) (9119748688)", "StalkerSwipeTell"),
	cue("StalkerLungeTell", "sfx", 0.70, false, 0.20, 3, "rbxassetid://9119748082", true, 0.917, 0.03, true, "Interim Creator Store stand-in for layered master Enemy_HollowStalker_TellLunge_01.ogg; waiting on approved upload. Best source: Sword Scrape 101 (SFX) (9119748082)", "StalkerLungeTell"),
	cue("StalkerRecoverTell", "sfx", 0.31, false, 0.20, 3, "rbxassetid://9113154271", true, 1.000, 0.02, false, "Round 2 Enemy_HollowStalker_TellRecover_01: Creator Store Armor Clink 7 (SFX); Armor clink, trimmed 0.45s", "StalkerRecoverTell"),
	cue("HollowStalkerAttack", "sfx", 0.70, false, 0.12, 2, "rbxassetid://9120972321", true, 1.029, 0.04, true, "Interim Creator Store stand-in for layered master Enemy_HollowStalker_Attack_01.ogg; waiting on approved upload. Best source: Wood Whoosh Slicing Air Quick Swings 4 (SFX) (9120972321)", "HollowStalkerAttack"),
	cue("HollowStalkerAttack2", "sfx", 0.70, false, 0.12, 2, "rbxassetid://9120972321", true, 1.059, 0.04, true, "Interim Creator Store stand-in for layered master Enemy_HollowStalker_Attack_02.ogg; waiting on approved upload. Best source: Wood Whoosh Slicing Air Quick Swings 4 (SFX) (9120972321)", "HollowStalkerAttack"),
	cue("HollowStalkerAttack3", "sfx", 0.70, false, 0.12, 2, "rbxassetid://9120972321", true, 1.091, 0.04, true, "Interim Creator Store stand-in for layered master Enemy_HollowStalker_Attack_03.ogg; waiting on approved upload. Best source: Wood Whoosh Slicing Air Quick Swings 4 (SFX) (9120972321)", "HollowStalkerAttack"),
	cue("HollowStalkerHurt", "sfx", 0.66, false, 0.10, 2, "rbxassetid://9113154271", true, 0.972, 0.04, true, "Interim Creator Store stand-in for layered master Enemy_HollowStalker_Hurt_01.ogg; waiting on approved upload. Best source: Armor Clink 7 (SFX) (9113154271)", "HollowStalkerHurt"),
	cue("HollowStalkerHurt2", "sfx", 0.66, false, 0.10, 2, "rbxassetid://9113154271", true, 1.059, 0.04, true, "Interim Creator Store stand-in for layered master Enemy_HollowStalker_Hurt_02.ogg; waiting on approved upload. Best source: Armor Clink 7 (SFX) (9113154271)", "HollowStalkerHurt"),
	cue("HollowStalkerDeath", "sfx", 0.70, false, 0.10, 3, "rbxassetid://9113157481", true, 1.000, 0.03, true, "Interim Creator Store stand-in for layered master Enemy_HollowStalker_Death_01.ogg; waiting on approved upload. Best source: Armor Metal Clanks To Ground 1 (SFX) (9113157481)", "HollowStalkerDeath"),
	cue("CantorBoltTell", "sfx", 0.70, false, 0.20, 3, "rbxassetid://9125572450", true, 0.891, 0.03, true, "Interim Creator Store stand-in for layered master Enemy_AshCantor_TellBolt_01.ogg; waiting on approved upload. Best source: Gasps Male Deep Breaths Fast Pants Frightene (SFX) (9125572450)", "CantorBoltTell"),
	cue("CantorHymnTell", "sfx", 0.66, false, 0.20, 3, "rbxassetid://9113586144", true, 0.866, 0.03, true, "Interim Creator Store stand-in for layered master Enemy_AshCantor_TellHymn_01.ogg; waiting on approved upload. Best source: Breath Exhale 17 (SFX) (9113586144)", "CantorHymnTell"),
	cue("CantorRetreatTell", "sfx", 0.59, false, 0.20, 3, "rbxassetid://9125640290", true, 0.944, 0.02, false, "Round 2 Enemy_AshCantor_TellRetreat_01: Creator Store Magic Poofs Short Breathy Bursts Wheezy Punc (SFX); Breathy magic poof, -1.0 st", "CantorRetreatTell"),
	cue("AshCantorAttack", "sfx", 0.70, false, 0.12, 2, "rbxassetid://9114429740", true, 1.029, 0.04, true, "Interim Creator Store stand-in for layered master Enemy_AshCantor_Attack_01.ogg; waiting on approved upload. Best source: Fire Burst 5 (SFX) (9114429740)", "AshCantorAttack"),
	cue("AshCantorAttack2", "sfx", 0.50, false, 0.12, 2, "rbxassetid://9114444052", true, 0.972, 0.04, true, "Interim Creator Store stand-in for layered master Enemy_AshCantor_Attack_02.ogg; waiting on approved upload. Best source: Fire Whoosh 5 (SFX) (9114444052)", "AshCantorAttack"),
	cue("AshCantorHurt", "sfx", 0.62, false, 0.10, 2, "rbxassetid://9116457897", true, 0.944, 0.04, true, "Interim Creator Store stand-in for layered master Enemy_AshCantor_Hurt_01.ogg; waiting on approved upload. Best source: Male Vocal Grunts Coughs Panting 6 (SFX) (9116457897)", "AshCantorHurt"),
	cue("AshCantorHurt2", "sfx", 0.63, false, 0.10, 2, "rbxassetid://9116457897", true, 0.881, 0.04, true, "Interim Creator Store stand-in for layered master Enemy_AshCantor_Hurt_02.ogg; waiting on approved upload. Best source: Male Vocal Grunts Coughs Panting 6 (SFX) (9116457897)", "AshCantorHurt"),
	cue("AshCantorDeath", "sfx", 0.62, false, 0.10, 3, "rbxassetid://9113586144", true, 0.841, 0.03, true, "Interim Creator Store stand-in for layered master Enemy_AshCantor_Death_01.ogg; waiting on approved upload. Best source: Breath Exhale 17 (SFX) (9113586144)", "AshCantorDeath"),
	cue("WardenSlamTell", "sfx", 0.70, false, 0.20, 3, "rbxassetid://9113764330", true, 0.891, 0.03, true, "Interim Creator Store stand-in for layered master Enemy_VaultWarden_TellSlam_01.ogg; waiting on approved upload. Best source: Chains And Metal Impacts 4 (SFX) (9113764330)", "WardenSlamTell"),
	cue("WardenSweepTell", "sfx", 0.68, false, 0.20, 3, "rbxassetid://9114882298", true, 0.917, 0.03, true, "Interim Creator Store stand-in for layered master Enemy_VaultWarden_TellSweep_01.ogg; waiting on approved upload. Best source: Iron Door Movement 3 (SFX) (9114882298)", "WardenSweepTell"),
	cue("WardenGuardTell", "sfx", 0.70, false, 0.20, 3, "rbxassetid://9125670027", true, 0.891, 0.02, true, "Interim Creator Store stand-in for layered master Enemy_VaultWarden_TellGuard_01.ogg; waiting on approved upload. Best source: Metal Impact Railroad Hammer On 5 Ft I- Beam (SFX) (9125670027)", "WardenGuardTell"),
	cue("VaultWardenAttack", "sfx", 0.74, false, 0.12, 2, "rbxassetid://9113225187", true, 0.917, 0.04, true, "Interim Creator Store stand-in for layered master Enemy_VaultWarden_Attack_01.ogg; waiting on approved upload. Best source: Axe Impact Big Hits Against Concrete 2 (SFX) (9113225187)", "VaultWardenAttack"),
	cue("VaultWardenAttack2", "sfx", 0.74, false, 0.12, 2, "rbxassetid://9125670027", true, 0.866, 0.04, true, "Interim Creator Store stand-in for layered master Enemy_VaultWarden_Attack_02.ogg; waiting on approved upload. Best source: Metal Impact Railroad Hammer On 5 Ft I- Beam (SFX) (9125670027)", "VaultWardenAttack"),
	cue("VaultWardenHurt", "sfx", 0.70, false, 0.10, 2, "rbxassetid://9113157634", true, 0.917, 0.04, true, "Interim Creator Store stand-in for layered master Enemy_VaultWarden_Hurt_01.ogg; waiting on approved upload. Best source: Armor Metal Clanks To Ground 3 (SFX) (9113157634)", "VaultWardenHurt"),
	cue("VaultWardenHurt2", "sfx", 0.70, false, 0.10, 2, "rbxassetid://9113157625", true, 0.891, 0.04, true, "Interim Creator Store stand-in for layered master Enemy_VaultWarden_Hurt_02.ogg; waiting on approved upload. Best source: Armor Metal Clanks To Ground 2 (SFX) (9113157625)", "VaultWardenHurt"),
	cue("VaultWardenDeath", "sfx", 0.74, false, 0.10, 3, "rbxassetid://9113157634", true, 0.866, 0.03, true, "Interim Creator Store stand-in for layered master Enemy_VaultWarden_Death_01.ogg; waiting on approved upload. Best source: Armor Metal Clanks To Ground 3 (SFX) (9113157634)", "VaultWardenDeath"),
	cue("ShardlingSwipeTell", "sfx", 0.62, false, 0.20, 3, "rbxassetid://9114658416", true, 1.122, 0.03, true, "Interim Creator Store stand-in for layered master Enemy_SentinelShardling_TellSwipe_01.ogg; waiting on approved upload. Best source: Gravel Slide 1 (SFX) (9114658416)", "ShardlingSwipeTell"),
	cue("SentinelShardlingAttack", "sfx", 0.66, false, 0.12, 2, "rbxassetid://9118608925", true, 1.091, 0.04, false, "Round 2 Enemy_SentinelShardling_Attack_01: Creator Store Rock Hits Rock On Rock Various Versions 8 (SFX); Real rock-on-rock chop, +1.5 st", "SentinelShardlingAttack"),
	cue("SentinelShardlingAttack2", "sfx", 0.66, false, 0.12, 2, "rbxassetid://9118587698", true, 1.122, 0.04, false, "Round 2 Enemy_SentinelShardling_Attack_02: Creator Store Rock Drop On Concrete Drops Breaks 3 (SFX); Real rock-on-rock chop, +2.0 st", "SentinelShardlingAttack"),
	cue("SentinelShardlingHurt", "sfx", 0.42, false, 0.10, 2, "rbxassetid://9125869504", true, 1.059, 0.04, false, "Round 2 Enemy_SentinelShardling_Hurt_01: Creator Store Rock Cracks Rock Hitting Rock Impact Debris  (SFX); Real rock crack debris, +1.0 st", "SentinelShardlingHurt"),
	cue("SentinelShardlingHurt2", "sfx", 0.39, false, 0.10, 2, "rbxassetid://9125869504", true, 1.136, 0.04, false, "Round 2 Enemy_SentinelShardling_Hurt_02: Creator Store Rock Cracks Rock Hitting Rock Impact Debris  (SFX); Real rock crack debris, +2.2 st", "SentinelShardlingHurt"),
	cue("SentinelShardlingDeath", "sfx", 0.51, false, 0.10, 3, "rbxassetid://9125869797", true, 1.091, 0.03, true, "Interim Creator Store stand-in for layered master Enemy_SentinelShardling_Death_01.ogg; waiting on approved upload. Best source: Rock Drops Smashes Impacts Hits Some Rocking (SFX) (9125869797)", "SentinelShardlingDeath"),
	cue("SentinelCleaveTell", "sfx", 0.74, false, 0.20, 3, "rbxassetid://9125441158", true, 0.891, 0.03, true, "Interim Creator Store stand-in for layered master Boss_HollowSentinel_TellCleave_01.ogg; waiting on approved upload. Best source: Cinder Block Slide On Stone Plate Hollow Cou (SFX) (9125441158)", "SentinelCleaveTell"),
	cue("SentinelPulseTell", "sfx", 0.74, false, 0.20, 3, "rbxassetid://9118747853", true, 0.891, 0.03, true, "Interim Creator Store stand-in for layered master Boss_HollowSentinel_TellPulse_01.ogg; waiting on approved upload. Best source: Rumble Ambience Interior Wind Turbo Shaft 5 (SFX) (9118747853)", "SentinelPulseTell"),
	cue("SentinelGlyphTell", "sfx", 0.70, false, 0.20, 3, "rbxassetid://9114352479", true, 0.917, 0.03, true, "Interim Creator Store stand-in for layered master Boss_HollowSentinel_TellGlyph_01.ogg; waiting on approved upload. Best source: Evil Church Bell Twisted Bent Average 2 (SFX) (9114352479)", "SentinelGlyphTell"),
	cue("SentinelRushTell", "sfx", 0.54, false, 0.20, 3, "rbxassetid://9118240078", true, 1.000, 0.03, true, "Interim Creator Store stand-in for layered master Boss_HollowSentinel_TellRush_01.ogg; waiting on approved upload. Best source: Robot Footsteps Large Metal Clunks Heavy 1 (SFX) (9118240078)", "SentinelRushTell"),
	cue("HollowSentinelAttack", "sfx", 0.50, false, 0.12, 2, "rbxassetid://9118617342", true, 0.891, 0.04, true, "Interim Creator Store stand-in for layered master Boss_HollowSentinel_Attack_01.ogg; waiting on approved upload. Best source: Rock Impact Large Hit Scrape 1 (SFX) (9118617342)", "HollowSentinelAttack"),
	cue("HollowSentinelAttack2", "sfx", 0.37, false, 0.12, 2, "rbxassetid://9118585250", true, 0.866, 0.04, true, "Interim Creator Store stand-in for layered master Boss_HollowSentinel_Attack_02.ogg; waiting on approved upload. Best source: Rock Cracks Big Boulder Hits 4 (SFX) (9118585250)", "HollowSentinelAttack"),
	cue("HollowSentinelHurt", "sfx", 0.70, false, 0.10, 2, "rbxassetid://9118612665", true, 0.917, 0.04, true, "Interim Creator Store stand-in for layered master Boss_HollowSentinel_Hurt_01.ogg; waiting on approved upload. Best source: Rock Impact 7 (SFX) (9118612665)", "HollowSentinelHurt"),
	cue("HollowSentinelHurt2", "sfx", 0.70, false, 0.10, 2, "rbxassetid://9118612665", true, 0.866, 0.04, true, "Interim Creator Store stand-in for layered master Boss_HollowSentinel_Hurt_02.ogg; waiting on approved upload. Best source: Rock Impact 7 (SFX) (9118612665)", "HollowSentinelHurt"),
	cue("HollowSentinelDeath", "sfx", 0.60, false, 0.10, 3, "rbxassetid://9118694131", true, 0.891, 0.03, true, "Interim Creator Store stand-in for layered master Boss_HollowSentinel_Death_01.ogg; waiting on approved upload. Best source: Rock Tumble Ravine Crack Over Boulder 1 (SFX) (9118694131)", "HollowSentinelDeath"),
	cue("CinderlockTellMelee", "sfx", 0.74, false, 0.18, 1, "rbxassetid://9113764330", false, 0.917, 0.03, true, "Interim Creator Store stand-in for layered master Boss_Cinderlock_TellMelee_01.ogg; waiting on approved upload. Best source: Chains And Metal Impacts 4 (SFX) (9113764330)", "CinderlockTellMelee"),
	cue("CinderlockTellBreaker", "sfx", 0.62, false, 0.18, 1, "rbxassetid://9114428740", false, 0.917, 0.03, true, "Interim Creator Store stand-in for layered master Boss_Cinderlock_TellBreaker_01.ogg; waiting on approved upload. Best source: Fireball Pass By 1 (SFX) (9114428740)", "CinderlockTellBreaker"),
	cue("CinderlockAttack", "sfx", 0.54, false, 0.12, 2, "rbxassetid://9113445305", true, 0.891, 0.04, true, "Interim Creator Store stand-in for layered master Boss_Cinderlock_Attack_01.ogg; waiting on approved upload. Best source: Blacksmith Anvil Hammer Hits 1 (SFX) (9113445305)", "CinderlockAttack"),
	cue("CinderlockAttack2", "sfx", 0.53, false, 0.12, 2, "rbxassetid://9113447467", true, 0.866, 0.04, true, "Interim Creator Store stand-in for layered master Boss_Cinderlock_Attack_02.ogg; waiting on approved upload. Best source: Blacksmith Anvil Hammer Hits 16 (SFX) (9113447467)", "CinderlockAttack"),
	cue("CinderlockHurt", "sfx", 0.70, false, 0.10, 2, "rbxassetid://9113133597", true, 0.944, 0.04, true, "Interim Creator Store stand-in for layered master Boss_Cinderlock_Hurt_01.ogg; waiting on approved upload. Best source: Anvil Hits Ringing Metal Clinks Blacksmith 6 (SFX) (9113133597)", "CinderlockHurt"),
	cue("CinderlockDeath", "sfx", 0.80, false, 0.10, 3, "rbxassetid://9113445305", true, 0.841, 0.03, true, "Interim Creator Store stand-in for layered master Boss_Cinderlock_Death_01.ogg; waiting on approved upload. Best source: Blacksmith Anvil Hammer Hits 1 (SFX) (9113445305)", "CinderlockDeath"),
	cue("GlasscrownTellBlade", "sfx", 0.70, false, 0.18, 1, "rbxassetid://9125647212", false, 1.029, 0.03, true, "Interim Creator Store stand-in for layered master Boss_Glasscrown_TellBlade_01.ogg; waiting on approved upload. Best source: Magic Whooshes Pass Bys Metallic Shimmering  (SFX) (9125647212)", "GlasscrownTellBlade"),
	cue("GlasscrownTellMirror", "sfx", 0.65, false, 0.18, 1, "rbxassetid://9114590297", false, 0.944, 0.03, true, "Interim Creator Store stand-in for layered master Boss_Glasscrown_TellMirror_01.ogg; waiting on approved upload. Best source: Glass Break 1 (SFX) (9114590297)", "GlasscrownTellMirror"),
	cue("GlasscrownAttack", "sfx", 0.70, false, 0.12, 2, "rbxassetid://9126229255", true, 1.091, 0.04, true, "Interim Creator Store stand-in for layered master Boss_Glasscrown_Attack_01.ogg; waiting on approved upload. Best source: Whoosh By Fast Airy Swooshing Whipping Thuds (SFX) (9126229255)", "GlasscrownAttack"),
	cue("GlasscrownAttack2", "sfx", 0.51, false, 0.12, 2, "rbxassetid://9126229255", true, 1.091, 0.04, true, "Interim Creator Store stand-in for layered master Boss_Glasscrown_Attack_02.ogg; waiting on approved upload. Best source: Whoosh By Fast Airy Swooshing Whipping Thuds (SFX) (9126229255)", "GlasscrownAttack"),
	cue("GlasscrownHurt", "sfx", 0.53, false, 0.10, 2, "rbxassetid://9114590297", true, 1.029, 0.04, true, "Interim Creator Store stand-in for layered master Boss_Glasscrown_Hurt_01.ogg; waiting on approved upload. Best source: Glass Break 1 (SFX) (9114590297)", "GlasscrownHurt"),
	cue("GlasscrownDeath", "sfx", 0.64, false, 0.10, 3, "rbxassetid://9114591515", true, 0.891, 0.03, true, "Interim Creator Store stand-in for layered master Boss_Glasscrown_Death_01.ogg; waiting on approved upload. Best source: Glass Breaks 2 (SFX) (9114591515)", "GlasscrownDeath"),
	cue("RiftmasonTellStone", "sfx", 0.73, false, 0.18, 1, "rbxassetid://9118608925", false, 1.000, 0.03, true, "Interim Creator Store stand-in for layered master Boss_Riftmason_TellStone_01.ogg; waiting on approved upload. Best source: Rock Hits Rock On Rock Various Versions 8 (SFX) (9118608925)", "RiftmasonTellStone"),
	cue("RiftmasonTellRift", "sfx", 0.53, false, 0.18, 1, "rbxassetid://9120769331", false, 0.866, 0.03, true, "Interim Creator Store stand-in for layered master Boss_Riftmason_TellRift_01.ogg; waiting on approved upload. Best source: Wind Whoosh Sonic Boom Low End Impact 1 (SFX) (9120769331)", "RiftmasonTellRift"),
	cue("RiftmasonAttack", "sfx", 0.31, false, 0.12, 2, "rbxassetid://9118585250", true, 0.866, 0.04, true, "Interim Creator Store stand-in for layered master Boss_Riftmason_Attack_01.ogg; waiting on approved upload. Best source: Rock Cracks Big Boulder Hits 4 (SFX) (9118585250)", "RiftmasonAttack"),
	cue("RiftmasonAttack2", "sfx", 0.54, false, 0.12, 2, "rbxassetid://9118617342", true, 0.891, 0.04, true, "Interim Creator Store stand-in for layered master Boss_Riftmason_Attack_02.ogg; waiting on approved upload. Best source: Rock Impact Large Hit Scrape 1 (SFX) (9118617342)", "RiftmasonAttack"),
	cue("RiftmasonHurt", "sfx", 0.25, false, 0.10, 2, "rbxassetid://9125869504", true, 0.917, 0.04, false, "Round 2 Boss_Riftmason_Hurt_01: Creator Store Rock Cracks Rock Hitting Rock Impact Debris  (SFX); Rock cracks & debris, -1.5 st", "RiftmasonHurt"),
	cue("RiftmasonDeath", "sfx", 0.35, false, 0.10, 3, "rbxassetid://9118694131", true, 0.866, 0.03, true, "Interim Creator Store stand-in for layered master Boss_Riftmason_Death_01.ogg; waiting on approved upload. Best source: Rock Tumble Ravine Crack Over Boulder 1 (SFX) (9118694131)", "RiftmasonDeath"),
	cue("UncrownedTellBlade", "sfx", 0.71, false, 0.18, 1, "rbxassetid://9119742466", false, 0.917, 0.03, true, "Interim Creator Store stand-in for layered master Boss_Uncrowned_TellBlade_01.ogg; waiting on approved upload. Best source: Sword Draw Clang Unsheathing Two Sabers 1 (SFX) (9119742466)", "UncrownedTellBlade"),
	cue("UncrownedTellJudgment", "sfx", 0.75, false, 0.18, 1, "rbxassetid://9113804436", false, 0.866, 0.03, true, "Interim Creator Store stand-in for layered master Boss_Uncrowned_TellJudgment_01.ogg; waiting on approved upload. Best source: Church Bell Tolling 1 (SFX) (9113804436)", "UncrownedTellJudgment"),
	cue("UncrownedAttack", "sfx", 0.47, false, 0.12, 2, "rbxassetid://9119028721", true, 0.891, 0.04, true, "Interim Creator Store stand-in for layered master Boss_Uncrowned_Attack_01.ogg; waiting on approved upload. Best source: Sever Metal Hit 2 (SFX) (9119028721)", "UncrownedAttack"),
	cue("UncrownedAttack2", "sfx", 0.79, false, 0.12, 2, "rbxassetid://9113225187", true, 0.891, 0.04, true, "Interim Creator Store stand-in for layered master Boss_Uncrowned_Attack_02.ogg; waiting on approved upload. Best source: Axe Impact Big Hits Against Concrete 2 (SFX) (9113225187)", "UncrownedAttack"),
	cue("UncrownedHurt", "sfx", 0.70, false, 0.10, 2, "rbxassetid://9119072674", true, 0.917, 0.04, true, "Interim Creator Store stand-in for layered master Boss_Uncrowned_Hurt_01.ogg; waiting on approved upload. Best source: Shield Clang As Hit Metal Sword Hubcap 2 (SFX) (9119072674)", "UncrownedHurt"),
	cue("UncrownedDeath", "sfx", 0.71, false, 0.10, 3, "rbxassetid://9113804436", true, 0.841, 0.03, true, "Interim Creator Store stand-in for layered master Boss_Uncrowned_Death_01.ogg; waiting on approved upload. Best source: Church Bell Tolling 1 (SFX) (9113804436)", "UncrownedDeath"),
}

local BY_ID: { [string]: Cue } = {}
local IDS: { string } = {}
for _, entry in LIST do
	BY_ID[entry.id] = entry
	table.insert(IDS, entry.id)
end
table.freeze(LIST)
table.freeze(BY_ID)
table.freeze(IDS)

-- Cues the SFX-01 assignment requires. Tests fail if any of these is missing.
local REQUIRED: { string } = table.freeze({
	"BasicSwing1",
	"BasicSwing2",
	"BasicSwing3",
	"HitImpact",
	"BlockClang",
	"ParryClang",
	"DodgeWhoosh",
	"StalkerSwipeTell",
	"StalkerLungeTell",
	"StalkerDeath",
	"VictoryStinger",
	"DefeatStinger",
	"UiHover",
	"UiClick",
	"UiClose",
	"SanctuaryAmbience",
	"Floor1Ambience",
	"PortalEnter",
	"FlameCinderSweep",
	"FlameHearthstep",
	"FlamePyreRing",
	"FlameAshenVerdict",
	"FrostBolt",
	"FrostRimeField",
	"FrostIceguard",
	"FrostStillheart",
	"LightningVoltDash",
	"LightningStaticNeedle",
	"LightningChainFlash",
	"LightningStormstride",
})

local FAMILIES: { [string]: { string } } = {
	["FlameCinderSweep"] = table.freeze({ "FlameCinderSweep", "FlameCinderSweep2" }),
	["FlameHearthstep"] = table.freeze({ "FlameHearthstep" }),
	["FlamePyreRing"] = table.freeze({ "FlamePyreRing" }),
	["FlameAshenVerdict"] = table.freeze({ "FlameAshenVerdict" }),
	["FrostBolt"] = table.freeze({ "FrostBolt", "FrostBolt2" }),
	["FrostRimeField"] = table.freeze({ "FrostRimeField" }),
	["FrostIceguard"] = table.freeze({ "FrostIceguard" }),
	["FrostStillheart"] = table.freeze({ "FrostStillheart" }),
	["LightningVoltDash"] = table.freeze({ "LightningVoltDash", "LightningVoltDash2" }),
	["LightningStaticNeedle"] = table.freeze({ "LightningStaticNeedle" }),
	["LightningChainFlash"] = table.freeze({ "LightningChainFlash" }),
	["LightningStormstride"] = table.freeze({ "LightningStormstride" }),
	["HitImpact"] = table.freeze({ "HitImpact", "HitImpact2", "HitImpact3", "HitImpact4" }),
	["ParryClang"] = table.freeze({ "ParryClang", "ParryClang2" }),
	["EnemyTellMelee"] = table.freeze({ "EnemyTellMelee" }),
	["EnemyTellRanged"] = table.freeze({ "EnemyTellRanged" }),
	["EnemyTellArea"] = table.freeze({ "EnemyTellArea" }),
	["EnemyTellBoss"] = table.freeze({ "EnemyTellBoss" }),
	["UiClick"] = table.freeze({ "UiClick", "UiClick2", "UiClick3", "UiClick4" }),
	["PortalEnter"] = table.freeze({ "PortalEnter" }),
	["SanctuaryAmbience"] = table.freeze({ "SanctuaryAmbience" }),
	["StalkerSwipeTell"] = table.freeze({ "StalkerSwipeTell" }),
	["StalkerLungeTell"] = table.freeze({ "StalkerLungeTell" }),
	["StalkerRecoverTell"] = table.freeze({ "StalkerRecoverTell" }),
	["HollowStalkerAttack"] = table.freeze({ "HollowStalkerAttack", "HollowStalkerAttack2", "HollowStalkerAttack3" }),
	["HollowStalkerHurt"] = table.freeze({ "HollowStalkerHurt", "HollowStalkerHurt2" }),
	["HollowStalkerDeath"] = table.freeze({ "HollowStalkerDeath" }),
	["CantorBoltTell"] = table.freeze({ "CantorBoltTell" }),
	["CantorHymnTell"] = table.freeze({ "CantorHymnTell" }),
	["CantorRetreatTell"] = table.freeze({ "CantorRetreatTell" }),
	["AshCantorAttack"] = table.freeze({ "AshCantorAttack", "AshCantorAttack2" }),
	["AshCantorHurt"] = table.freeze({ "AshCantorHurt", "AshCantorHurt2" }),
	["AshCantorDeath"] = table.freeze({ "AshCantorDeath" }),
	["WardenSlamTell"] = table.freeze({ "WardenSlamTell" }),
	["WardenSweepTell"] = table.freeze({ "WardenSweepTell" }),
	["WardenGuardTell"] = table.freeze({ "WardenGuardTell" }),
	["VaultWardenAttack"] = table.freeze({ "VaultWardenAttack", "VaultWardenAttack2" }),
	["VaultWardenHurt"] = table.freeze({ "VaultWardenHurt", "VaultWardenHurt2" }),
	["VaultWardenDeath"] = table.freeze({ "VaultWardenDeath" }),
	["ShardlingSwipeTell"] = table.freeze({ "ShardlingSwipeTell" }),
	["SentinelShardlingAttack"] = table.freeze({ "SentinelShardlingAttack", "SentinelShardlingAttack2" }),
	["SentinelShardlingHurt"] = table.freeze({ "SentinelShardlingHurt", "SentinelShardlingHurt2" }),
	["SentinelShardlingDeath"] = table.freeze({ "SentinelShardlingDeath" }),
	["SentinelCleaveTell"] = table.freeze({ "SentinelCleaveTell" }),
	["SentinelPulseTell"] = table.freeze({ "SentinelPulseTell" }),
	["SentinelGlyphTell"] = table.freeze({ "SentinelGlyphTell" }),
	["SentinelRushTell"] = table.freeze({ "SentinelRushTell" }),
	["HollowSentinelAttack"] = table.freeze({ "HollowSentinelAttack", "HollowSentinelAttack2" }),
	["HollowSentinelHurt"] = table.freeze({ "HollowSentinelHurt", "HollowSentinelHurt2" }),
	["HollowSentinelDeath"] = table.freeze({ "HollowSentinelDeath" }),
	["CinderlockTellMelee"] = table.freeze({ "CinderlockTellMelee" }),
	["CinderlockTellBreaker"] = table.freeze({ "CinderlockTellBreaker" }),
	["CinderlockAttack"] = table.freeze({ "CinderlockAttack", "CinderlockAttack2" }),
	["CinderlockHurt"] = table.freeze({ "CinderlockHurt" }),
	["CinderlockDeath"] = table.freeze({ "CinderlockDeath" }),
	["GlasscrownTellBlade"] = table.freeze({ "GlasscrownTellBlade" }),
	["GlasscrownTellMirror"] = table.freeze({ "GlasscrownTellMirror" }),
	["GlasscrownAttack"] = table.freeze({ "GlasscrownAttack", "GlasscrownAttack2" }),
	["GlasscrownHurt"] = table.freeze({ "GlasscrownHurt" }),
	["GlasscrownDeath"] = table.freeze({ "GlasscrownDeath" }),
	["RiftmasonTellStone"] = table.freeze({ "RiftmasonTellStone" }),
	["RiftmasonTellRift"] = table.freeze({ "RiftmasonTellRift" }),
	["RiftmasonAttack"] = table.freeze({ "RiftmasonAttack", "RiftmasonAttack2" }),
	["RiftmasonHurt"] = table.freeze({ "RiftmasonHurt" }),
	["RiftmasonDeath"] = table.freeze({ "RiftmasonDeath" }),
	["UncrownedTellBlade"] = table.freeze({ "UncrownedTellBlade" }),
	["UncrownedTellJudgment"] = table.freeze({ "UncrownedTellJudgment" }),
	["UncrownedAttack"] = table.freeze({ "UncrownedAttack", "UncrownedAttack2" }),
	["UncrownedHurt"] = table.freeze({ "UncrownedHurt" }),
	["UncrownedDeath"] = table.freeze({ "UncrownedDeath" }),
}
table.freeze(FAMILIES)


local SKILL_CUES: { [string]: { [string]: string } } = {
	Flame = { Skill1 = "FlameCinderSweep", Skill2 = "FlameHearthstep", Skill3 = "FlamePyreRing", Ultimate = "FlameAshenVerdict" },
	Frost = { Skill1 = "FrostBolt", Skill2 = "FrostRimeField", Skill3 = "FrostIceguard", Ultimate = "FrostStillheart" },
	Lightning = { Skill1 = "LightningVoltDash", Skill2 = "LightningStaticNeedle", Skill3 = "LightningChainFlash", Ultimate = "LightningStormstride" },
}
table.freeze(SKILL_CUES.Flame)
table.freeze(SKILL_CUES.Frost)
table.freeze(SKILL_CUES.Lightning)
table.freeze(SKILL_CUES)

-- Exact CombatTell ids from HollowStalker, AshCantor, VaultWarden, SentinelShardling,
-- HollowSentinel and the four realm bosses.
local TELL_CUES: { [string]: string } = {
	StalkerSwipe = "StalkerSwipeTell",
	StalkerLunge = "StalkerLungeTell",
	StalkerRecover = "StalkerRecoverTell",
	CantorBolt = "CantorBoltTell",
	CantorHymn = "CantorHymnTell",
	CantorRetreat = "CantorRetreatTell",
	WardenSlam = "WardenSlamTell",
	WardenSweep = "WardenSweepTell",
	WardenGuard = "WardenGuardTell",
	ShardlingSwipe = "ShardlingSwipeTell",
	SentinelCleave = "SentinelCleaveTell",
	SentinelPulse = "SentinelPulseTell",
	SentinelGlyph = "SentinelGlyphTell",
	SentinelRush = "SentinelRushTell",
	ForgeCrescent = "CinderlockTellMelee",
	ForgeBackhand = "CinderlockTellMelee",
	ForgeLunge = "CinderlockTellMelee",
	ForgeBreaker = "CinderlockTellBreaker",
	ForgeEmbers = "CinderlockTellBreaker",
	ForgeFlare = "CinderlockTellBreaker",
	MirrorSweep = "GlasscrownTellBlade",
	MirrorThrust = "GlasscrownTellBlade",
	MirrorReap = "GlasscrownTellBlade",
	MirrorStep = "GlasscrownTellBlade",
	MirrorBeam = "GlasscrownTellMirror",
	MirrorReturn = "GlasscrownTellMirror",
	MirrorShades = "GlasscrownTellMirror",
	MirrorEcho = "GlasscrownTellMirror",
	RiftSwing = "RiftmasonTellStone",
	RiftMaul = "RiftmasonTellStone",
	RiftCharge = "RiftmasonTellStone",
	RiftGate = "RiftmasonTellStone",
	RiftGrid = "RiftmasonTellRift",
	RiftRelay = "RiftmasonTellRift",
	RiftWell = "RiftmasonTellRift",
	RiftCrumble = "RiftmasonTellRift",
	CrownCut = "UncrownedTellBlade",
	CrownReturn = "UncrownedTellBlade",
	CrownLunge = "UncrownedTellBlade",
	CrownFall = "UncrownedTellBlade",
	CrownBlades = "UncrownedTellBlade",
	CrownEclipse = "UncrownedTellJudgment",
	CrownPulse = "UncrownedTellJudgment",
	CrownJudgment = "UncrownedTellJudgment",
	CrownVerdict = "UncrownedTellJudgment",
}
table.freeze(TELL_CUES)

local ENEMY_ATTACK: { [string]: string } = {
	HollowStalker = "HollowStalkerAttack",
	AshCantor = "AshCantorAttack",
	VaultWarden = "VaultWardenAttack",
	SentinelShardling = "SentinelShardlingAttack",
	HollowSentinel = "HollowSentinelAttack",
	Cinderlock = "CinderlockAttack",
	Glasscrown = "GlasscrownAttack",
	Riftmason = "RiftmasonAttack",
	Uncrowned = "UncrownedAttack",
}
table.freeze(ENEMY_ATTACK)

local ENEMY_HURT: { [string]: string } = {
	HollowStalker = "HollowStalkerHurt",
	AshCantor = "AshCantorHurt",
	VaultWarden = "VaultWardenHurt",
	SentinelShardling = "SentinelShardlingHurt",
	HollowSentinel = "HollowSentinelHurt",
	Cinderlock = "CinderlockHurt",
	Glasscrown = "GlasscrownHurt",
	Riftmason = "RiftmasonHurt",
	Uncrowned = "UncrownedHurt",
}
table.freeze(ENEMY_HURT)

local ENEMY_DEATH: { [string]: string } = {
	HollowStalker = "HollowStalkerDeath",
	AshCantor = "AshCantorDeath",
	VaultWarden = "VaultWardenDeath",
	SentinelShardling = "SentinelShardlingDeath",
	HollowSentinel = "HollowSentinelDeath",
	Cinderlock = "CinderlockDeath",
	Glasscrown = "GlasscrownDeath",
	Riftmason = "RiftmasonDeath",
	Uncrowned = "UncrownedDeath",
}
table.freeze(ENEMY_DEATH)

local KNOWN_ENEMIES: { string } = table.freeze({
	"HollowStalker",
	"AshCantor",
	"VaultWarden",
	"SentinelShardling",
	"HollowSentinel",
	"Cinderlock",
	"Glasscrown",
	"Riftmason",
	"Uncrowned",
})

local NO_ATTACK_TELL: { [string]: boolean } = {
	StalkerRecover = true,
	CantorRetreat = true,
	WardenGuard = true,
	ShardlingRecover = true,
	SentinelRecover = true,
	DuelistGuard = true,
	MenderMend = true,
	MortarSeal = true,
	BannerCadence = true,
}
table.freeze(NO_ATTACK_TELL)

local RANGED_HINTS = { "Bolt", "Beam", "Hymn", "Knell", "Needle", "Sermon", "Verse", "Note", "Echo" }
local AREA_HINTS = { "Slam", "Ring", "Grid", "Well", "Crumble", "Pulse", "Glyph", "Breaker", "Embers", "Flare", "Hymn", "Pour", "Toll", "Organ", "Whirl", "Dust", "Coals", "Slag", "Erupt", "Rain", "Eclipse", "Haven", "Wave", "Decree", "Cross", "Halo" }

-- Engine clips Joshua's playtest rejected for combat. UI may still use leftover built-in clicks.
local FORBIDDEN_COMBAT: { string } = table.freeze({
	"impact_water.mp3",
	"action_jump.mp3",
	"action_get_up.mp3",
	"action_falling.mp3",
	"electronicpingshort.wav",
	"uuhhh.mp3",
})

local function get(id: string): Cue?
	return BY_ID[id]
end

local function ids(): { string }
	return IDS
end

local function required(): { string }
	return REQUIRED
end

local function familyOf(id: string): string
	local cue = BY_ID[id]
	return if cue then cue.family else id
end

local function variants(family: string): { string }
	return FAMILIES[family] or { family }
end

-- unit is in [0, 1]. Avoids the previous variant when the family has more than one.
local function pick(family: string, lastId: string?, unit: number?): string
	local options = variants(family)
	if #options == 0 then
		return family
	end
	if #options == 1 then
		return options[1]
	end
	local sample = 0
	if type(unit) == "number" and unit == unit then
		sample = math.clamp(unit, 0, 0.999)
	end
	local filtered: { string } = {}
	for _, id in options do
		if id ~= lastId then
			table.insert(filtered, id)
		end
	end
	if #filtered == 0 then
		filtered = options
	end
	local index = math.floor(sample * #filtered) + 1
	return filtered[index]
end

local function skillCue(powerId: string?, actionId: string): string?
	local power = if powerId == "Flame" or powerId == "Frost" or powerId == "Lightning" then powerId else "Flame"
	local kit = SKILL_CUES[power]
	return if kit then kit[actionId] else nil
end

local function tellCue(tellId: string, archetypeId: string?, isBoss: boolean?): string?
	local exact = TELL_CUES[tellId]
	if exact ~= nil then
		return exact
	end
	if isBoss == true then
		return "EnemyTellBoss"
	end
	for _, hint in AREA_HINTS do
		if string.find(tellId, hint, 1, true) ~= nil then
			return "EnemyTellArea"
		end
	end
	for _, hint in RANGED_HINTS do
		if string.find(tellId, hint, 1, true) ~= nil then
			return "EnemyTellRanged"
		end
	end
	if archetypeId == nil or archetypeId == "" then
		return "EnemyTellMelee"
	end
	return "EnemyTellMelee"
end

local function attackCue(archetypeId: string?): string
	if type(archetypeId) == "string" and ENEMY_ATTACK[archetypeId] then
		return ENEMY_ATTACK[archetypeId]
	end
	return "HitImpact"
end

local function hurtCue(archetypeId: string?): string?
	if type(archetypeId) == "string" then
		return ENEMY_HURT[archetypeId]
	end
	return nil
end

local function deathCue(archetypeId: string?): string
	if type(archetypeId) == "string" and ENEMY_DEATH[archetypeId] then
		return ENEMY_DEATH[archetypeId]
	end
	return "StalkerDeath"
end

local function playsAttack(tellId: string): boolean
	if NO_ATTACK_TELL[tellId] then
		return false
	end
	if string.find(tellId, "Recover", 1, true) ~= nil then
		return false
	end
	if string.find(tellId, "Retreat", 1, true) ~= nil then
		return false
	end
	return true
end

local function knownEnemies(): { string }
	return KNOWN_ENEMIES
end

local function skillCues(): { [string]: { [string]: string } }
	return SKILL_CUES
end

-- True when the ID is a non-empty Roblox sound URI the client may try to load.
local function assetPlayable(assetId: any): boolean
	if type(assetId) ~= "string" or assetId == "" then
		return false
	end
	if string.match(assetId, "^rbxassetid://%d+$") ~= nil then
		return assetId ~= "rbxassetid://0"
	end
	if string.sub(assetId, 1, 11) == "rbxasset://" and #assetId > 11 then
		return true
	end
	return false
end

-- unit is in [-1, 1]. Tests pass a fixed unit so playback stays deterministic.
local function playbackRate(cue: Cue, unit: number?): number
	local base = if type(cue.playbackSpeed) == "number" and cue.playbackSpeed == cue.playbackSpeed then cue.playbackSpeed else 1
	local jitter = if type(cue.pitchJitter) == "number" and cue.pitchJitter == cue.pitchJitter then cue.pitchJitter else 0
	jitter = math.clamp(jitter, 0, JITTER_MAX)
	local sample = 0
	if type(unit) == "number" and unit == unit then
		sample = math.clamp(unit, -1, 1)
	end
	return math.clamp(base + sample * jitter, SPEED_MIN, SPEED_MAX)
end

local function forbiddenCombat(): { string }
	return FORBIDDEN_COMBAT
end

local function placeholders(): { [string]: string }
	return SFX :: any
end

local function families(): { [string]: { string } }
	return FAMILIES
end

return table.freeze({
	get = get,
	ids = ids,
	required = required,
	tellCue = tellCue,
	skillCue = skillCue,
	skillCues = skillCues,
	attackCue = attackCue,
	hurtCue = hurtCue,
	deathCue = deathCue,
	playsAttack = playsAttack,
	knownEnemies = knownEnemies,
	familyOf = familyOf,
	variants = variants,
	families = families,
	pick = pick,
	assetPlayable = assetPlayable,
	playbackRate = playbackRate,
	forbiddenCombat = forbiddenCombat,
	placeholders = placeholders,
	list = LIST,
	SPEED_MIN = SPEED_MIN,
	SPEED_MAX = SPEED_MAX,
	JITTER_MAX = JITTER_MAX,
})
