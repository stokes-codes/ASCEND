--!strict
-- Canonical VFX palettes, built-in Roblox engine texture URIs, and WCAG contrast helpers.
-- Engine-independent so headless tests verify tell readability on #48454C and elemental separation.
-- Zero external or uploaded assets: procedural instances + rbxasset:// engine textures only.

export type Rgb = { r: number, g: number, b: number }
export type ElementId = "Flame" | "Lightning" | "Frost"

export type ElementPalette = {
	core: Rgb,
	primary: Rgb,
	deep: Rgb,
	ash: Rgb,
	scorch: Rgb,
}

export type ElementTable = {
	Flame: ElementPalette,
	Lightning: ElementPalette,
	Frost: ElementPalette,
}

local function rgb(r: number, g: number, b: number): Rgb
	local color: Rgb = { r = r, g = g, b = b }
	table.freeze(color)
	return color
end

-- Built-in Roblox engine particle textures only (no external Creator Hub uploads).
local TEXTURES = {
	sparks = "rbxasset://textures/particles/fire_sparks_main.dds",
	smoke = "rbxasset://textures/particles/smoke_main.dds",
}
table.freeze(TEXTURES)

-- Distinct elemental visual identities per D02 / D03:
--   Flame:     warmer ember orange-gold, body-attached (never confused with pale-gold tells)
--   Lightning: cold white-violet angular arcs (prototype palette; active only when ability exists)
--   Frost:     pale ice-white geometric rime (prototype palette; active only when ability exists)
local FLAME_PALETTE: ElementPalette = {
	core = rgb(255, 212, 152),
	primary = rgb(255, 108, 38),
	deep = rgb(198, 56, 22),
	ash = rgb(88, 38, 28),
	scorch = rgb(36, 24, 24),
}
table.freeze(FLAME_PALETTE)

local LIGHTNING_PALETTE: ElementPalette = {
	core = rgb(244, 238, 255),
	primary = rgb(176, 148, 255),
	deep = rgb(98, 72, 198),
	ash = rgb(58, 48, 92),
	scorch = rgb(38, 32, 62),
}
table.freeze(LIGHTNING_PALETTE)

local FROST_PALETTE: ElementPalette = {
	core = rgb(244, 252, 255),
	primary = rgb(184, 228, 246),
	deep = rgb(112, 174, 212),
	ash = rgb(138, 166, 184),
	scorch = rgb(56, 82, 102),
}
table.freeze(FROST_PALETTE)

local ELEMENTS: ElementTable = {
	Flame = FLAME_PALETTE,
	Lightning = LIGHTNING_PALETTE,
	Frost = FROST_PALETTE,
}
table.freeze(ELEMENTS)

-- Shared defensive, hostile tell, and progression colors aligned with Theme.luau and D02/D03.
local DEFENSE = {
	parryGold = rgb(255, 216, 114),
	parryPeak = rgb(255, 250, 232),
	blockGold = rgb(214, 174, 92),
	blockCharcoal = rgb(58, 52, 62),
	blockBreakAsh = rgb(112, 98, 118),
	dodgeCharcoal = rgb(58, 52, 60),
	dodgeEmber = rgb(255, 154, 72),
	hurtEdge = rgb(190, 24, 24),
	hurtText = rgb(255, 96, 86),
}
table.freeze(DEFENSE)

local TELL = {
	-- #EBC86E on #48454C arena floor = 5.84:1 contrast (passes >= 4.5:1 floor).
	gold = rgb(235, 200, 110),
	peak = rgb(255, 233, 168),
	outline = rgb(26, 20, 8),
	arenaFloor = rgb(72, 69, 76),
	recoverAsh = rgb(124, 114, 136),
}
table.freeze(TELL)

local PROGRESSION = {
	spawnAsh = rgb(96, 80, 118),
	deathAsh = rgb(59, 57, 68),
	victoryPearl = rgb(236, 232, 246),
	victoryGold = rgb(218, 182, 104),
	defeatEmber = rgb(216, 76, 44),
}
table.freeze(PROGRESSION)

local TELL_CONTRAST_FLOOR = 4.5

local function channel(value: number): number
	local scaled = value / 255
	if scaled <= 0.04045 then
		return scaled / 12.92
	end
	return ((scaled + 0.055) / 1.055) ^ 2.4
end

local function luminance(color: Rgb): number
	return 0.2126 * channel(color.r) + 0.7152 * channel(color.g) + 0.0722 * channel(color.b)
end

local function contrast(a: Rgb, b: Rgb): number
	local lighter = math.max(luminance(a), luminance(b))
	local darker = math.min(luminance(a), luminance(b))
	return (lighter + 0.05) / (darker + 0.05)
end

local function colorDistance(a: Rgb, b: Rgb): number
	local dr = a.r - b.r
	local dg = a.g - b.g
	local db = a.b - b.b
	return math.sqrt(dr * dr + dg * dg + db * db)
end

local function isBuiltinTexture(uri: string): boolean
	return string.sub(uri, 1, 11) == "rbxasset://"
end

local function element(id: string?): ElementPalette
	if id == "Lightning" then
		return ELEMENTS.Lightning
	elseif id == "Frost" then
		return ELEMENTS.Frost
	end
	return ELEMENTS.Flame
end

local Presets = {
	TEXTURES = TEXTURES,
	ELEMENTS = ELEMENTS,
	DEFENSE = DEFENSE,
	TELL = TELL,
	PROGRESSION = PROGRESSION,
	TELL_CONTRAST_FLOOR = TELL_CONTRAST_FLOOR,
	luminance = luminance,
	contrast = contrast,
	colorDistance = colorDistance,
	isBuiltinTexture = isBuiltinTexture,
	element = element,
}
table.freeze(Presets)
return Presets
