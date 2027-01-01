--!strict
-- Layered sounds. A cue of this table plays several Roblox Creator Store sounds together, each with its own
-- start, pitch, level and fade, instead of one mixed file that would have to be uploaded.
-- The recipes are those of docs/audio/LICENSES.md. Two things differ: a store sound cannot play backwards, so a
-- "reversed" layer swells instead, and the three Freesound layers, which no store sound covers, use a store one.
-- Measured in Studio on 2027-01-01: where each sound begins to be heard, its loudest moment and how loud that is.
-- No Roblox Instances. AudioController plays what this module describes.

export type Layer = {
	assetId: string,
	-- Seconds after the cue before this layer is heard.
	delay: number,
	-- Where in the store sound it starts. Skips the silence many of them begin with.
	from: number,
	-- Seconds it is heard. 0 in a looped bed.
	length: number,
	speed: number,
	-- Sound.Volume before master and bus volume.
	gain: number,
	fadeIn: number,
	fadeOut: number,
	-- Seconds from its start to its loudest moment.
	toPeak: number,
	-- Length of the whole store sound.
	seconds: number,
}

local GAIN_MAX = 4

type Clip = { from: number, peakAt: number, loudness: number, seconds: number }
local function clip(from: number, peakAt: number, loudness: number, seconds: number): Clip
	return { from = from, peakAt = peakAt, loudness = loudness, seconds = seconds }
end

local CLIPS: { [string]: Clip } = {
	["9112780193"] = clip(0.05, 0.2, 30, 36.01), -- Fireplace Constant Burning Flame 1
	["9112780462"] = clip(0.45, 0.5, 35, 42.75), -- Fireplace Constant Burning Flame 4
	["9112780561"] = clip(0, 1.1, 33, 49.01), -- Fire Whoosh 1
	["9112796414"] = clip(0, 2, 81, 46.01), -- Ice Cracking And Splintering 1
	["9113133597"] = clip(0, 0, 121, 0.75), -- Anvil Hits Ringing Metal Clinks Blacksmith 6
	["9113154271"] = clip(0.45, 1.8, 217, 3.14), -- Armor Clink 7
	["9113157481"] = clip(0.15, 0.3, 358, 1.93), -- Armor Metal Clanks To Ground 1
	["9113157625"] = clip(0.25, 0.3, 312, 1.61), -- Armor Metal Clanks To Ground 2
	["9113157634"] = clip(0.55, 0.7, 545, 2.26), -- Armor Metal Clanks To Ground 3
	["9113225187"] = clip(0, 0.3, 638, 1.59), -- Axe Impact Big Hits Against Concrete 2
	["9113445305"] = clip(0, 0, 187, 1.43), -- Blacksmith Anvil Hammer Hits 1
	["9113447467"] = clip(0, 0, 195, 1.28), -- Blacksmith Anvil Hammer Hits 16
	["9113514100"] = clip(0, 0, 147, 0.83), -- Body Hits Leather Baseball Glove 13
	["9113586144"] = clip(0.05, 0.2, 10, 3.26), -- Breath Exhale 17
	["9113755181"] = clip(0.25, 0.4, 377, 4.25), -- Chain- Link Fence Impacts Metal Rattle 1
	["9113763590"] = clip(0.35, 0.5, 194, 0.87), -- Chain Rattle Glassy Metal Rattle 3
	["9113764330"] = clip(0.05, 0.2, 618, 2.31), -- Chains And Metal Impacts 4
	["9113804436"] = clip(0, 1.8, 153, 18), -- Church Bell Tolling 1
	["9113804573"] = clip(0.45, 1.7, 86, 25.71), -- Church Bell Tolling 2
	["9113807250"] = clip(0.25, 2.4, 154, 23.16), -- Cinder Block Slide On Stone Surface Course 4
	["9113991846"] = clip(0.15, 0.2, 392, 2.48), -- Creature Vocal Spider Snarl Hiss Exhale 1
	["9114038441"] = clip(1.35, 2.5, 130, 7.21), -- Demon Scream By Pained Screeches Wheezing 4
	["9114237705"] = clip(0.75, 1.3, 70, 1.58), -- Electric Arcing 6
	["9114246318"] = clip(0.65, 2.4, 107, 3.02), -- Electricity Static 1
	["9114352428"] = clip(0.65, 1.4, 97, 8.24), -- Evil Church Bell Twisted Bent Average 1
	["9114352479"] = clip(0.75, 1.2, 106, 11.85), -- Evil Church Bell Twisted Bent Average 2
	["9114428740"] = clip(0.45, 1.3, 172, 3.99), -- Fireball Pass By 1
	["9114428742"] = clip(0.05, 0.8, 451, 5.79), -- Fireball Burning Whoosh By 1
	["9114428748"] = clip(0.65, 1.3, 446, 5.44), -- Fireball Burning Whoosh By 2
	["9114429740"] = clip(0.15, 0.3, 346, 8.77), -- Fire Burst 5
	["9114444052"] = clip(0.15, 0.2, 151, 1.29), -- Fire Whoosh 5
	["9114446277"] = clip(0.15, 0.3, 231, 1.5), -- Fire Whoosh 6
	["9114446852"] = clip(0.05, 0.2, 128, 0.83), -- Fire Whoosh 15
	["9114463219"] = clip(0.35, 0.5, 186, 1.69), -- Flame Licks 8
	["9114590265"] = clip(0, 0.5, 156, 5.02), -- Glass Break 2
	["9114590297"] = clip(0.75, 0.8, 191, 3.4), -- Glass Break 1
	["9114591515"] = clip(0.95, 1.2, 672, 2.79), -- Glass Breaks 2
	["9114618924"] = clip(0.05, 0.1, 42, 2.72), -- Glass Tinks 5
	["9114619050"] = clip(0.05, 0.1, 43, 3.01), -- Glass Tinks 2
	["9114619221"] = clip(0.05, 0.1, 34, 2.73), -- Glass Tinks 3
	["9114628321"] = clip(0.05, 0.7, 200, 1.67), -- Goliath Vocal Deep Growling Voice 17
	["9114628818"] = clip(0.05, 1.3, 194, 2.12), -- Goliath Vocal Deep Growling Voice 22
	["9114630316"] = clip(0, 0.2, 154, 7.02), -- Gong Hit Resonant Trail 1
	["9114630450"] = clip(0, 0.1, 144, 3.62), -- Gong Hit Resonant Trail 3
	["9114658416"] = clip(0.15, 0.3, 248, 2.02), -- Gravel Slide 1
	["9114855870"] = clip(0.15, 0.2, 252, 2.1), -- Ice Block Drop To Concrete Shatter 1
	["9114856300"] = clip(0.35, 0.4, 416, 2.3), -- Ice Block Drop To Concrete Shatter 4
	["9114858178"] = clip(0.25, 1, 242, 13.9), -- Ice Crack And Sizzle 1
	["9114858583"] = clip(0.15, 0.5, 421, 4.05), -- Ice Crackle Large Block Cracks 1
	["9114858761"] = clip(0.05, 0.5, 135, 5.97), -- Ice Cracks 2
	["9114881875"] = clip(0.45, 0.5, 84, 1.72), -- Iron Door Latch 3
	["9114882298"] = clip(0.65, 0.8, 82, 4.07), -- Iron Door Movement 3
	["9114882891"] = clip(0.25, 0.6, 173, 2.76), -- Iron Door Movements 2
	["9116254990"] = clip(0.25, 0.3, 79, 1.99), -- Leather Chair 8
	["9116274415"] = clip(0.05, 0.6, 158, 2.55), -- Lightning Flashes Quick Electrical Bursts 36
	["9116275998"] = clip(0, 0.7, 281, 1.27), -- Lightning Flashes Quick Electrical Bursts 13
	["9116276946"] = clip(0.05, 0.6, 343, 1.55), -- Lightning Flashes Quick Electrical Bursts 21
	["9116281189"] = clip(0.15, 0.6, 215, 2.42), -- Lightning Storm Zaps Sharp Hissing Bursts 2
	["9116457897"] = clip(0.15, 0.2, 110, 15.29), -- Male Vocal Grunts Coughs Panting 6
	["9116638811"] = clip(0.65, 1.5, 193, 12.2), -- Metal Groans Twisting Creaking Movement 6
	["9116725218"] = clip(0, 0, 175, 2.01), -- Metal Latches 17
	["9116728376"] = clip(0, 0, 175, 1.4), -- Metal Latches 2
	["9117983605"] = clip(0.35, 0.4, 445, 1.48), -- Pyro Fire Ball Burst 9
	["9117985933"] = clip(0.25, 0.3, 294, 1.93), -- Pyro Fire Ball Burst 7
	["9118240078"] = clip(0, 0.2, 123, 0.88), -- Robot Footsteps Large Metal Clunks Heavy 1
	["9118242144"] = clip(0.15, 0.2, 138, 1.02), -- Robot Footsteps Large Metal Clunks Heavy 21
	["9118585250"] = clip(0, 0, 235, 3.18), -- Rock Cracks Big Boulder Hits 4
	["9118587698"] = clip(0.05, 0.1, 144, 1.62), -- Rock Drop On Concrete Drops Breaks 3
	["9118608925"] = clip(0, 0, 298, 0.92), -- Rock Hits Rock On Rock Various Versions 8
	["9118612665"] = clip(0.05, 0.1, 554, 2.14), -- Rock Impact 7
	["9118617342"] = clip(0.05, 0.1, 868, 0.86), -- Rock Impact Large Hit Scrape 1
	["9118694131"] = clip(0.65, 1.3, 51, 4.89), -- Rock Tumble Ravine Crack Over Boulder 1
	["9118747853"] = clip(0, 1, 47, 40.14), -- Rumble Ambience Interior Wind Turbo Shaft 5
	["9119028721"] = clip(0, 0, 567, 0.93), -- Sever Metal Hit 2
	["9119072660"] = clip(0, 0, 696, 0.74), -- Shield Clang As Hit Metal Sword Hubcap 1
	["9119072674"] = clip(0, 0, 486, 1.26), -- Shield Clang As Hit Metal Sword Hubcap 2
	["9119742466"] = clip(0, 0.2, 55, 0.68), -- Sword Draw Clang Unsheathing Two Sabers 1
	["9119744718"] = clip(0, 0, 131, 0.4), -- Sword Draw Clang Unsheathing Two Sabers 30
	["9119746592"] = clip(0.05, 0.2, 638, 1.19), -- Sword Hit 2
	["9119746751"] = clip(0, 0, 452, 1.29), -- Sword Hit 4
	["9119746759"] = clip(0, 0, 441, 1.21), -- Sword Hit 3
	["9119748082"] = clip(0.15, 1.2, 241, 2.25), -- Sword Scrape 101
	["9119748381"] = clip(0.15, 0.2, 89, 2.34), -- Sword Scrape 102
	["9119748688"] = clip(0.85, 1, 115, 4.47), -- Sword Scrape 5
	["9120016037"] = clip(0.35, 0.4, 245, 8.78), -- Thunder Cracks Big Rumbling Blasts Booming 1
	["9120018172"] = clip(0.25, 0.7, 93, 4.53), -- Thunder Distant Boom Thud Rapid Hits 20
	["9120701845"] = clip(1.05, 1.2, 177, 2.45), -- Whoosh Bys Fast Passing Swooshes Tubular 2
	["9120769331"] = clip(0.15, 0.3, 851, 5.83), -- Wind Whoosh Sonic Boom Low End Impact 1
	["9120972321"] = clip(0, 0.1, 142, 0.56), -- Wood Whoosh Slicing Air Quick Swings 4
	["9125441158"] = clip(0.25, 0.8, 103, 10.54), -- Cinder Block Slide On Stone Plate Hollow Cou
	["9125572450"] = clip(0.05, 0.1, 182, 1.44), -- Gasps Male Deep Breaths Fast Pants Frightene
	["9125640290"] = clip(0, 0, 143, 1.04), -- Magic Poofs Short Breathy Bursts Wheezy Punc
	["9125647212"] = clip(1.15, 1.4, 43, 2.94), -- Magic Whooshes Pass Bys Metallic Shimmering
	["9125648149"] = clip(0.05, 0.2, 175, 0.72), -- Magic Zoom Up Sharp Tubular Whoosh Fast Hiss
	["9125670027"] = clip(0.35, 0.4, 140, 3.96), -- Metal Impact Railroad Hammer On 5 Ft I- Beam
	["9125869504"] = clip(0, 0, 84, 1.33), -- Rock Cracks Rock Hitting Rock Impact Debris
	["9125869797"] = clip(0, 0, 152, 1.08), -- Rock Drops Smashes Impacts Hits Some Rocking
	["9125883255"] = clip(0.45, 1.6, 202, 6.4), -- Rock Scrape Huge Boulder Movement Across Dir
	["9125883698"] = clip(0.05, 0.3, 101, 1.57), -- Rock Scrape On Concrete Constant Dragging Dr
	["9126229255"] = clip(0.05, 0.1, 457, 1.02), -- Whoosh By Fast Airy Swooshing Whipping Thuds
}

-- share: how loud this layer is beside the others, 1 is the loudness of the whole cue.
type Part = { id: string, semitones: number, share: number, delay: number, length: number, fadeIn: number, fadeOut: number }
local function part(id: string, semitones: number, share: number, delay: number, length: number, fadeIn: number, fadeOut: number): Part
	return { id = id, semitones = semitones, share = share, delay = delay, length = length, fadeIn = fadeIn, fadeOut = fadeOut }
end

local MIXES: { [string]: { Layer } } = {}
local IDS: { string } = {}
local FETCH: { string } = {}
local wanted: { [string]: boolean } = {}

local function mix(id: string, loudness: number, parts: { Part })
	local layers: { Layer } = {}
	for _, entry in parts do
		local source = CLIPS[entry.id]
		local speed = 2 ^ (entry.semitones / 12)
		local assetId = "rbxassetid://" .. entry.id
		local layer: Layer = {
			assetId = assetId,
			delay = entry.delay,
			from = source.from,
			length = entry.length,
			speed = speed,
			gain = math.min(GAIN_MAX, loudness * entry.share / source.loudness),
			fadeIn = entry.fadeIn,
			fadeOut = entry.fadeOut,
			toPeak = math.max(0, source.peakAt - source.from) / speed,
			seconds = source.seconds,
		}
		table.insert(layers, layer)
		if not wanted[assetId] then
			wanted[assetId] = true
			table.insert(FETCH, assetId)
		end
	end
	MIXES[id] = table.freeze(layers)
	table.insert(IDS, id)
end

-- part(sound, semitones, share, delay, length, fade in, fade out). What the player does comes first: it is fetched first.
mix("HitImpact", 230, {
	part("9119746759", 0, 1, 0, 0.38, 0, 0.12),
	part("9113514100", 0, 0.7, 0, 0.38, 0, 0.12),
})
mix("HitImpact2", 230, {
	part("9119746592", -0.8, 1, 0, 0.38, 0, 0.12),
	part("9113514100", -1.2, 0.7, 0, 0.38, 0, 0.12),
})
mix("HitImpact3", 230, {
	part("9119746751", 0.7, 1, 0, 0.38, 0, 0.12),
	part("9118612665", 0.5, 0.7, 0, 0.38, 0, 0.12),
})
mix("HitImpact4", 230, {
	part("9119028721", -0.5, 1, 0, 0.38, 0, 0.12),
	part("9113514100", 0.8, 0.7, 0, 0.38, 0, 0.12),
})
mix("ParryClang", 300, {
	part("9119072660", 0, 1, 0, 0.7, 0, 0.3),
	part("9119742466", 0, 0.6, 0, 0.68, 0, 0.3),
})
mix("ParryClang2", 300, {
	part("9119072674", -0.8, 1, 0, 0.7, 0, 0.3),
	part("9119742466", 0, 0.6, 0, 0.68, 0, 0.3),
})
mix("DodgeWhoosh", 150, {
	part("9120701845", 0, 1, 0, 0.6, 0, 0.2),
})
mix("UiClick", 55, {
	part("9118608925", 0.5, 1, 0, 0.18, 0, 0.06),
	part("9114881875", 0, 0.7, 0, 0.18, 0, 0.06),
})
mix("UiClick2", 55, {
	part("9118608925", -0.8, 1, 0, 0.18, 0, 0.06),
	part("9116725218", -0.5, 0.7, 0, 0.18, 0, 0.06),
})
mix("UiClick3", 55, {
	part("9118608925", 1.2, 1, 0, 0.18, 0, 0.06),
	part("9116728376", 0.8, 0.7, 0, 0.18, 0, 0.06),
})
mix("UiClick4", 55, {
	part("9118587698", 0, 1, 0, 0.18, 0, 0.06),
	part("9114881875", -1.2, 0.7, 0, 0.18, 0, 0.06),
})
mix("FlameCinderSweep", 220, {
	part("9114446852", 0, 1, 0, 0.77, 0, 0.35),
	part("9114463219", 0, 0.6, 0.03, 1.34, 0, 0.35),
})
mix("FlameCinderSweep2", 220, {
	part("9114446277", -1, 1, 0, 1.1, 0, 0.35),
	part("9114463219", 0, 0.6, 0.03, 1.34, 0, 0.35),
})
mix("FlameHearthstep", 220, {
	part("9114428748", -1, 1, 0, 1.1, 0, 0.35),
	part("9113807250", 0, 0.6, 0, 1.1, 0, 0.35),
})
mix("FlamePyreRing", 220, {
	part("9112780561", 0, 0.6, 0, 0.48, 0.42, 0.06),
	part("9117985933", -1.5, 1, 0.37, 1.03, 0, 0.35),
})
mix("FrostBolt", 220, {
	part("9126229255", 1.5, 1, 0, 0.88, 0, 0.35),
	part("9114858761", 1, 0.6, 0, 1.1, 0, 0.35),
})
mix("FrostBolt2", 220, {
	part("9126229255", 1.5, 1, 0, 0.88, 0, 0.35),
	part("9114858178", 0, 0.6, 0, 1.1, 0, 0.35),
})
mix("FrostRimeField", 220, {
	part("9112796414", -1, 1, 0, 1.1, 0, 0.35),
	part("9114858583", -3, 0.35, 0.49, 0.91, 0.1, 0.35),
})
mix("FrostIceguard", 220, {
	part("9114855870", -2, 1, 0, 1.1, 0, 0.35),
	part("9114858583", -1, 0.6, 0, 1.1, 0, 0.35),
})
mix("LightningVoltDash", 220, {
	part("9116275998", 0, 1, 0, 1.1, 0, 0.35),
	part("9120972321", 1, 0.6, 0, 0.52, 0, 0.35),
})
mix("LightningVoltDash2", 220, {
	part("9116274415", -1, 1, 0, 1.1, 0, 0.35),
	part("9120972321", 1, 0.6, 0, 0.52, 0, 0.35),
})
mix("LightningStaticNeedle", 220, {
	part("9114246318", 1, 1, 0, 1.1, 0, 0.35),
	part("9116281189", 0, 0.6, 0, 1.1, 0, 0.35),
})
mix("LightningChainFlash", 220, {
	part("9116276946", 0, 1, 0, 1.1, 0, 0.35),
	part("9114237705", 1, 0.6, 0, 0.78, 0, 0.35),
	part("9116275998", 2, 0.35, 0.45, 0.95, 0.1, 0.35),
})
mix("FlameAshenVerdict", 300, {
	part("9114428742", 0, 0.6, 0, 1.06, 0.95, 0.06),
	part("9117983605", -2.5, 1, 0.94, 1.3, 0, 0.8),
	part("9118585250", -2, 0.4, 1, 1.9, 0, 0.8),
	part("9112780462", 0, 0.35, 1.1, 1.79, 0.1, 0.8),
})
mix("FrostStillheart", 300, {
	part("9120769331", -2, 0.6, 0, 0.57, 0.51, 0.06),
	part("9114856300", -3, 1, 0.45, 2.31, 0, 0.8),
	part("9114858583", -4, 0.35, 0.61, 2.29, 0.1, 0.8),
})
mix("LightningStormstride", 300, {
	part("9120016037", -1, 1, 0.29, 2.61, 0, 0.8),
	part("9116281189", 0, 0.6, 0, 2.27, 0, 0.8),
	part("9120018172", -1.5, 0.35, 0.44, 2.46, 0.1, 0.8),
})
mix("PortalEnter", 220, {
	part("9114630316", -2, 0.6, 0, 0.76, 0.68, 0.06),
	part("9114882891", -2, 1, 0.31, 2.19, 0, 0.7),
	part("9120769331", -1.5, 0.4, 0.54, 1.96, 0, 0.7),
})
mix("EnemyTellMelee", 120, {
	part("9119748381", 0.5, 1, 0, 0.8, 0, 0.25),
})
mix("EnemyTellRanged", 120, {
	part("9125572450", -1.5, 1, 0, 0.8, 0, 0.25),
	part("9114463219", 0, 0.6, 0, 0.8, 0, 0.25),
})
mix("EnemyTellArea", 120, {
	part("9125883255", -2, 1, 0, 0.8, 0, 0.25),
})
mix("EnemyTellBoss", 180, {
	part("9113804436", -2.5, 1, 0, 1.2, 0, 0.4),
	part("9113807250", -2, 0.6, 0, 1.2, 0, 0.4),
})
mix("SanctuaryAmbience", 12, {
	part("9112780462", 0, 1, 0, 0, 0, 0),
	part("9112780193", 0, 0.8, 0, 0, 0, 0),
	part("9118747853", -1, 0.3, 0.15, 0, 0, 0),
	part("9113804436", 0, 0.22, 0, 0, 0, 0),
})
mix("StalkerSwipeTell", 120, {
	part("9119748688", 1, 1, 0, 0.8, 0, 0.25),
	part("9116254990", 0, 0.6, 0, 0.8, 0, 0.25),
})
mix("StalkerLungeTell", 120, {
	part("9119748082", -1.5, 1, 0, 0.8, 0, 0.25),
	part("9113991846", -1.5, 0.6, 0, 0.8, 0, 0.25),
})
mix("StalkerRecoverTell", 120, {
	part("9113154271", 0, 1, 0, 0.8, 0, 0.25),
})
mix("HollowStalkerAttack", 140, {
	part("9120972321", 0.5, 1, 0, 0.54, 0, 0.25),
	part("9119744718", 0.5, 0.6, 0, 0.38, 0, 0.25),
})
mix("HollowStalkerAttack2", 140, {
	part("9120972321", 1, 1, 0, 0.52, 0, 0.25),
	part("9119742466", 1, 0.6, 0, 0.64, 0, 0.25),
})
mix("HollowStalkerAttack3", 140, {
	part("9120972321", 1.5, 1, 0, 0.51, 0, 0.25),
	part("9119746592", 1.5, 0.6, 0, 0.8, 0, 0.25),
})
mix("HollowStalkerHurt", 85, {
	part("9113154271", -0.5, 1, 0, 0.45, 0, 0.15),
	part("9113991846", -0.5, 0.6, 0, 0.45, 0, 0.15),
})
mix("HollowStalkerHurt2", 85, {
	part("9113154271", 1, 1, 0, 0.45, 0, 0.15),
	part("9113991846", 1, 0.6, 0, 0.45, 0, 0.15),
})
mix("HollowStalkerDeath", 150, {
	part("9113157481", 0, 1, 0, 1.5, 0, 0.5),
	part("9113991846", -2.5, 0.6, 0, 1.5, 0, 0.5),
})
mix("CantorBoltTell", 120, {
	part("9125572450", -2, 1, 0, 0.8, 0, 0.25),
	part("9114463219", 0.5, 0.6, 0, 0.8, 0, 0.25),
})
mix("CantorHymnTell", 120, {
	part("9113586144", -2.5, 1, 0, 0.8, 0, 0.25),
	part("9113804573", -1, 0.6, 0, 0.8, 0, 0.25),
	part("9112780462", 0, 0.4, 0, 0.8, 0, 0.25),
})
mix("CantorRetreatTell", 120, {
	part("9125640290", -1, 1, 0, 0.8, 0, 0.25),
})
mix("AshCantorAttack", 140, {
	part("9114429740", 0.5, 1, 0, 0.8, 0, 0.25),
	part("9125640290", 0, 0.6, 0, 0.8, 0, 0.25),
})
mix("AshCantorAttack2", 140, {
	part("9114444052", -0.5, 1, 0, 0.8, 0, 0.25),
	part("9125640290", 0, 0.6, 0, 0.8, 0, 0.25),
})
mix("AshCantorHurt", 85, {
	part("9116457897", -1, 1, 0, 0.45, 0, 0.15),
	part("9114463219", 0, 0.6, 0, 0.45, 0, 0.15),
})
mix("AshCantorHurt2", 85, {
	part("9116457897", -2.2, 1, 0, 0.45, 0, 0.15),
	part("9114463219", 0, 0.6, 0, 0.45, 0, 0.15),
})
mix("AshCantorDeath", 150, {
	part("9113586144", -3, 1, 0, 1.5, 0, 0.5),
	part("9112780193", 0, 0.6, 0.3, 1.7, 0.05, 0.5),
})
mix("WardenSlamTell", 120, {
	part("9113764330", -2, 1, 0, 0.8, 0, 0.25),
	part("9116638811", -1.5, 0.6, 0, 0.8, 0, 0.25),
})
mix("WardenSweepTell", 120, {
	part("9114882298", -1.5, 1, 0, 0.8, 0, 0.25),
	part("9113755181", -1.5, 0.6, 0, 0.8, 0, 0.25),
})
mix("WardenGuardTell", 120, {
	part("9125670027", -2, 1, 0, 0.8, 0, 0.25),
	part("9113763590", -1, 0.6, 0.15, 0.55, 0.05, 0.25),
})
mix("VaultWardenAttack", 140, {
	part("9113225187", -1.5, 1, 0, 0.8, 0, 0.25),
	part("9113764330", -1.5, 0.6, 0, 0.8, 0, 0.25),
})
mix("VaultWardenAttack2", 140, {
	part("9125670027", -2.5, 1, 0, 0.8, 0, 0.25),
	part("9113764330", -1.5, 0.6, 0, 0.8, 0, 0.25),
})
mix("VaultWardenHurt", 85, {
	part("9113157634", -1.5, 1, 0, 0.45, 0, 0.15),
	part("9113763590", 0, 0.6, 0, 0.45, 0, 0.15),
})
mix("VaultWardenHurt2", 85, {
	part("9113157625", -2, 1, 0, 0.45, 0, 0.15),
	part("9113763590", 0, 0.6, 0, 0.45, 0, 0.15),
})
mix("VaultWardenDeath", 150, {
	part("9113157634", -2.5, 1, 0, 1.5, 0, 0.5),
	part("9113764330", -2, 0.6, 0.3, 1.7, 0.05, 0.5),
	part("9118585250", -2, 0.4, 0, 1.5, 0, 0.5),
})
mix("ShardlingSwipeTell", 120, {
	part("9114658416", 2, 1, 0, 0.8, 0, 0.25),
	part("9118608925", 2, 0.6, 0, 0.8, 0, 0.25),
})
mix("SentinelShardlingAttack", 140, {
	part("9118608925", 1.5, 1, 0, 0.8, 0, 0.25),
})
mix("SentinelShardlingAttack2", 140, {
	part("9118587698", 2, 1, 0, 0.8, 0, 0.25),
})
mix("SentinelShardlingHurt", 85, {
	part("9125869504", 1, 1, 0, 0.45, 0, 0.15),
})
mix("SentinelShardlingHurt2", 85, {
	part("9125869504", 2.2, 1, 0, 0.45, 0, 0.15),
})
mix("SentinelShardlingDeath", 150, {
	part("9125869797", 1.5, 1, 0, 0.98, 0, 0.5),
	part("9114658416", 1.5, 0.6, 0.3, 1.7, 0.05, 0.5),
})
mix("SentinelCleaveTell", 180, {
	part("9125441158", -2, 1, 0, 1.2, 0, 0.4),
	part("9114352428", -2, 0.6, 0, 1.2, 0, 0.4),
})
mix("SentinelPulseTell", 180, {
	part("9118747853", -2, 1, 0, 1.2, 0, 0.4),
	part("9114628321", -2, 0.6, 0, 1.2, 0, 0.4),
})
mix("SentinelGlyphTell", 180, {
	part("9114352479", -1.5, 1, 0, 1.2, 0, 0.4),
	part("9125883698", -1, 0.6, 0, 1.2, 0, 0.4),
})
mix("SentinelRushTell", 180, {
	part("9118240078", 0, 1, 0, 0.88, 0, 0.4),
	part("9118242144", 0, 1, 0.4, 0.87, 0, 0.4),
})
mix("HollowSentinelAttack", 220, {
	part("9118617342", -2, 1, 0, 0.9, 0, 0.45),
	part("9113804436", -3, 0.6, 0, 1.3, 0, 0.45),
})
mix("HollowSentinelAttack2", 220, {
	part("9118585250", -2.5, 1, 0, 1.3, 0, 0.45),
	part("9113804436", -3, 0.6, 0, 1.3, 0, 0.45),
})
mix("HollowSentinelHurt", 130, {
	part("9118612665", -1.5, 1, 0, 0.6, 0, 0.2),
	part("9114628818", -1.5, 0.6, 0, 0.6, 0, 0.2),
})
mix("HollowSentinelHurt2", 130, {
	part("9118612665", -2.5, 1, 0, 0.6, 0, 0.2),
	part("9114628818", -2.5, 0.6, 0, 0.6, 0, 0.2),
})
mix("HollowSentinelDeath", 290, {
	part("9118694131", -2, 1, 0, 4, 0, 1.5),
	part("9113804436", -3, 0.6, 0.7, 3.8, 0.05, 1.5),
	part("9114628321", -3, 0.4, 0.7, 1.92, 0.05, 1.5),
})
mix("CinderlockTellMelee", 180, {
	part("9113764330", -1.5, 1, 0, 1.2, 0, 0.4),
	part("9114446277", -1, 0.6, 0, 1.2, 0, 0.4),
})
mix("CinderlockTellBreaker", 180, {
	part("9114428740", -1.5, 0.6, 0, 0.65, 0.59, 0.06),
	part("9113133597", -1.5, 1, 0.6, 0.81, 0, 0.4),
})
mix("CinderlockAttack", 220, {
	part("9113445305", -2, 1, 0, 1.3, 0, 0.45),
	part("9117985933", -2, 0.6, 0, 1.3, 0, 0.45),
})
mix("CinderlockAttack2", 220, {
	part("9113447467", -2.5, 1, 0, 1.3, 0, 0.45),
	part("9117985933", -2, 0.6, 0, 1.3, 0, 0.45),
})
mix("CinderlockHurt", 130, {
	part("9113133597", -1, 1, 0, 0.6, 0, 0.2),
	part("9114429740", 0, 0.6, 0, 0.6, 0, 0.2),
})
mix("CinderlockDeath", 290, {
	part("9113445305", -3, 1, 0, 1.7, 0, 1.5),
	part("9113764330", -2.5, 0.6, 0.7, 2.6, 0.05, 1.5),
	part("9112780462", -1.5, 0.4, 0.7, 3.8, 0.05, 1.5),
})
mix("GlasscrownTellBlade", 180, {
	part("9125647212", 0.5, 1, 0, 1.2, 0, 0.4),
	part("9114619050", 0, 0.6, 0, 1.2, 0, 0.4),
})
mix("GlasscrownTellMirror", 180, {
	part("9114590297", -1, 0.6, 0, 0.71, 0.63, 0.06),
	part("9125648149", -1, 1, 0.49, 0.7, 0, 0.4),
	part("9114619221", 0, 0.4, 0.6, 0.9, 0, 0.4),
})
mix("GlasscrownAttack", 220, {
	part("9126229255", 1.5, 1, 0, 0.88, 0, 0.45),
	part("9114591515", -0.5, 0.6, 0, 1.3, 0, 0.45),
})
mix("GlasscrownAttack2", 220, {
	part("9126229255", 1.5, 1, 0, 0.88, 0, 0.45),
	part("9114590265", -1.5, 0.6, 0, 1.3, 0, 0.45),
})
mix("GlasscrownHurt", 130, {
	part("9114590297", 0.5, 1, 0, 0.6, 0, 0.2),
	part("9114618924", 0, 0.6, 0.15, 0.74, 0.05, 0.2),
})
mix("GlasscrownDeath", 290, {
	part("9114591515", -2, 1, 0, 2.06, 0, 1.5),
	part("9114590265", -1, 0.6, 0.7, 3.8, 0.05, 1.5),
	part("9114619050", 0, 0.4, 0.7, 2.96, 0.05, 1.5),
})
mix("RiftmasonTellStone", 180, {
	part("9118608925", 0, 1, 0, 0.92, 0, 0.4),
	part("9125883255", -1.5, 0.6, 0, 1.2, 0, 0.4),
})
mix("RiftmasonTellRift", 180, {
	part("9120769331", -2.5, 0.6, 0, 0.65, 0.59, 0.06),
	part("9125883698", -2, 1, 0.32, 1.18, 0, 0.4),
})
mix("RiftmasonAttack", 220, {
	part("9118585250", -2.5, 1, 0, 1.3, 0, 0.45),
	part("9120769331", -2, 0.6, 0, 1.3, 0, 0.45),
})
mix("RiftmasonAttack2", 220, {
	part("9118617342", -2, 1, 0, 0.9, 0, 0.45),
	part("9120769331", -2, 0.6, 0, 1.3, 0, 0.45),
})
mix("RiftmasonHurt", 130, {
	part("9125869504", -1.5, 1, 0, 0.6, 0, 0.2),
})
mix("RiftmasonDeath", 290, {
	part("9118694131", -2.5, 1, 0, 4, 0, 1.5),
	part("9125869797", -2, 0.6, 0.7, 1.21, 0.05, 1.16),
	part("9120769331", -3, 0.4, 0, 4, 0, 1.5),
})
mix("UncrownedTellBlade", 180, {
	part("9119742466", -1.5, 1, 0, 0.74, 0, 0.4),
	part("9113804573", -1.5, 0.6, 0, 1.2, 0, 0.4),
})
mix("UncrownedTellJudgment", 180, {
	part("9113804436", -2.5, 1, 0, 1.2, 0, 0.4),
	part("9114630316", -2, 0.6, 0, 1.2, 0, 0.4),
})
mix("UncrownedAttack", 220, {
	part("9119028721", -2, 1, 0, 1.04, 0, 0.45),
	part("9114630450", -2, 0.6, 0, 1.3, 0, 0.45),
})
mix("UncrownedAttack2", 220, {
	part("9113225187", -2, 1, 0, 1.3, 0, 0.45),
	part("9114630450", -2, 0.6, 0, 1.3, 0, 0.45),
})
mix("UncrownedHurt", 130, {
	part("9119072674", -1.5, 1, 0, 0.6, 0, 0.2),
	part("9113157481", -1, 0.6, 0, 0.6, 0, 0.2),
})
mix("UncrownedDeath", 290, {
	part("9113804436", -3, 1, 0, 4, 0, 1.5),
	part("9114630316", -2.5, 0.6, 0, 4, 0, 1.5),
	part("9118694131", -2, 0.4, 0.7, 3.8, 0.05, 1.5),
	part("9118747853", -2, 0.3, 0.7, 3.8, 0.05, 1.5),
})
mix("StalkerDeath", 110, {
	part("9114038441", -1.4, 1, 0, 1.6, 0, 0.5),
})
table.freeze(MIXES)
table.freeze(IDS)
table.freeze(FETCH)

local function get(id: string): { Layer }?
	return MIXES[id]
end

-- 0 to 1: how far up a layer is, this many seconds after the cue began.
local function level(layer: { delay: number, length: number, fadeIn: number, fadeOut: number }, since: number): number
	local at = since - layer.delay
	if at < 0 or at >= layer.length then
		return 0
	end
	local up = if layer.fadeIn > 0 then at / layer.fadeIn else 1
	local down = if layer.fadeOut > 0 then (layer.length - at) / layer.fadeOut else 1
	return math.clamp(math.min(up, down), 0, 1)
end

-- Seconds until the last layer has ended. 0 for a cue without a mix.
local function span(id: string): number
	local last = 0
	local layers = MIXES[id]
	if layers == nil then
		return last
	end
	for _, layer in layers do
		last = math.max(last, layer.delay + layer.length)
	end
	return last
end

return table.freeze({
	get = get,
	ids = function(): { string }
		return IDS
	end,
	clips = function(): { string }
		return FETCH
	end,
	level = level,
	span = span,
	GAIN_MAX = GAIN_MAX,
})
