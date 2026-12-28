--!strict
-- ART-02 palette, materials, budgets and owner-tunable look options.
-- RGB anchors come from the current greybox and ART-01. Engine-independent so CLI tests can require this module.
-- Open owner picks stay here: stalkerSilhouette, keeperStyle, reducedEffects, mobileSafe.

export type Rgb = { r: number, g: number, b: number }
export type Budget = {
	baseParts: number,
	meshParts: number,
	shadowedLights: number,
	unshadowedLights: number,
	particleEmitters: number,
	roomEmitters: number,
	beamsOrTrails: number,
	vfxPool: number,
}
export type Options = {
	-- "chunky" is the Roblox-native block look. "lean" is the painted predator look.
	stalkerSilhouette: "chunky" | "lean",
	-- "marker" keeps the 2×6×2 purple Keeper. "hooded" adds a visual-only figure around it.
	keeperStyle: "marker" | "hooded",
	reducedEffects: boolean,
	mobileSafe: boolean,
}

local function rgb(r: number, g: number, b: number): Rgb
	return { r = r, g = g, b = b }
end

local palette = table.freeze({
	sanctuaryFloor = rgb(38, 36, 42), -- #26242A
	arenaFloor = rgb(72, 69, 76), -- #48454C; do not lighten without re-checking tell contrast
	sanctuaryGold = rgb(196, 150, 62), -- #C4963E
	sanctuaryPurple = rgb(150, 110, 220), -- #966EDC
	stalkerBody = rgb(45, 43, 48), -- #2D2B30
	tellGold = rgb(235, 200, 110), -- #EBC86E on #48454C = 5.84:1
	obsidian = rgb(20, 19, 26), -- #14131A
	slateDeep = rgb(42, 40, 51), -- #2A2833
	slateMid = rgb(59, 57, 68), -- #3B3944
	ember = rgb(232, 118, 58), -- #E8763A
	emberLight = rgb(242, 162, 74), -- #F2A24A
	violetAccent = rgb(123, 91, 196), -- #7B5BC4
	violetDeep = rgb(58, 42, 92), -- #3A2A5C
	tellOutline = rgb(26, 20, 8), -- #1A1408
	tellPeak = rgb(255, 233, 168), -- #FFE9A8
	stalkerEye = rgb(232, 118, 58), -- ember eyes; never tell gold
	auraAsh = rgb(92, 74, 110), -- dark violet-ash aura, kept dimmer than tells
})

local materials = table.freeze({
	sanctuaryFloor = "Cobblestone",
	arenaFloor = "Slate",
	wall = "Basalt",
	pillar = "Rock",
	trim = "Metal",
	ember = "Neon",
	lava = "CrackedLava",
	obsidian = "Slate",
})

local budgets = table.freeze({
	sanctuary = table.freeze({
		baseParts = 180,
		meshParts = 24,
		shadowedLights = 1,
		unshadowedLights = 3,
		particleEmitters = 6,
		roomEmitters = 6,
		beamsOrTrails = 2,
		vfxPool = 8,
	}) :: Budget,
	arena = table.freeze({
		baseParts = 280,
		meshParts = 40,
		shadowedLights = 1,
		unshadowedLights = 4,
		particleEmitters = 12,
		roomEmitters = 4,
		beamsOrTrails = 4,
		vfxPool = 16,
	}) :: Budget,
})

-- Tiny Stalker aura. Highlight + neon shell + optional wisp. PointLight stays off
-- by default so Floor 1 can keep its four unshadowed room lights inside the cap.
local aura = table.freeze({
	fillTransparency = 0.94,
	outlineTransparency = 0.58,
	reducedFillTransparency = 0.98,
	reducedOutlineTransparency = 0.78,
	shellTransparency = 0.82,
	lightRange = 5.5,
	lightBrightness = 0.16,
	usePointLight = false,
	wispRate = 3,
	wispLifetime = 0.55,
})

local defaultOptions: Options = {
	stalkerSilhouette = "chunky",
	keeperStyle = "marker",
	reducedEffects = false,
	mobileSafe = false,
}

local current: Options = table.clone(defaultOptions)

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

local function getOptions(): Options
	return table.clone(current)
end

local function setOptions(patch: { [string]: any })
	if patch.stalkerSilhouette == "chunky" or patch.stalkerSilhouette == "lean" then
		current.stalkerSilhouette = patch.stalkerSilhouette
	end
	if patch.keeperStyle == "marker" or patch.keeperStyle == "hooded" then
		current.keeperStyle = patch.keeperStyle
	end
	if type(patch.reducedEffects) == "boolean" then
		current.reducedEffects = patch.reducedEffects
	end
	if type(patch.mobileSafe) == "boolean" then
		current.mobileSafe = patch.mobileSafe
	end
end

local function resetOptions()
	current = table.clone(defaultOptions)
end

return table.freeze({
	palette = palette,
	materials = materials,
	budgets = budgets,
	aura = aura,
	defaultOptions = table.freeze(table.clone(defaultOptions)),
	tellContrastFloor = 4.5,
	hitSparkSeconds = 0.24,
	deathFadeSeconds = 0.4,
	luminance = luminance,
	contrast = contrast,
	getOptions = getOptions,
	setOptions = setOptions,
	resetOptions = resetOptions,
})
