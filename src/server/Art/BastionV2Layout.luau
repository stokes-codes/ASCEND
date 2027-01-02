--!strict
-- ART-17 V2.2: Cliffside Bastion Lobby V2 layout, dark-gothic palette & mobile budgets.
-- Engine-independent so offline checks and future live integration share one source of truth.
-- Matches src/shared/Bastion.luau's exported contract (live Bastion.luau stays untouched until approved).

export type World = "Tower" | "Limitless"
export type GateDef = { world: World, label: string, sublabel: string, at: { number }, front: number }
export type BayDef = { mode: string, world: World, size: number, at: { number } }
export type Rgb = { r: number, g: number, b: number }

local WALK_SPEED = 16
local WIDTH, DEPTH = 116, 92
local SPAWN = { 0, 32 }
local WAYSTONE = { 0, 4 }
local WAYSTONE_RADIUS = 3.4

local gates: { GateDef } = {
	{ world = "Tower", label = "CAMPAIGN", sublabel = "TOWER CLIMB", at = { -28, -28 }, front = 5.4 },
	{ world = "Limitless", label = "LIMITLESS", sublabel = "ENDLESS WAVES", at = { 28, -28 }, front = 8.7 },
}

local bays: { BayDef } = {
	{ mode = "Solo", world = "Tower", size = 1, at = { -40, -11 } },
	{ mode = "Duo", world = "Tower", size = 2, at = { -32, -14 } },
	{ mode = "Trio", world = "Tower", size = 3, at = { -24, -14 } },
	{ mode = "Squad", world = "Tower", size = 4, at = { -16, -11 } },
	{ mode = "Limitless", world = "Limitless", size = 1, at = { 16, -11 } },
	{ mode = "LimitlessDuo", world = "Limitless", size = 2, at = { 24, -14 } },
	{ mode = "LimitlessTrio", world = "Limitless", size = 3, at = { 32, -14 } },
	{ mode = "LimitlessSquad", world = "Limitless", size = 4, at = { 40, -11 } },
}

local SHOP = { -36, 15 }
local YARD = { 36, 15 }
local YARD_RADIUS = 10.5
local DUMMIES: { { number } } = { { 32, 15 }, { 40, 15 } }
local TOWER = { 0, -118 }
local BAY_REACH = 3.5
local GATE_HALF, GATE_BEHIND = 4, 2.5
local SHOP_NEAR = { 8.5, 7.5 }

-- Dark-gothic contrast palette: charcoal/slate shadows + selective warm amber pools.
-- Zero banned saturated yellow-gold hexes.
local palette = table.freeze({
	charcoal = { r = 34, g = 37, b = 48 } :: Rgb, -- #222530
	slateShadow = { r = 50, g = 54, b = 66 } :: Rgb, -- #323642
	ashlarWarm = { r = 76, g = 74, b = 73 } :: Rgb, -- #4C4A49
	oakTimber = { r = 69, g = 49, b = 35 } :: Rgb, -- #453123
	forgedIron = { r = 30, g = 33, b = 41 } :: Rgb, -- #1E2129
	amberLight = { r = 224, g = 159, b = 82 } :: Rgb, -- #E09F52
	campaignPurple = { r = 109, g = 74, b = 224 } :: Rgb, -- #6D4AE0
	campaignCore = { r = 10, g = 6, b = 18 } :: Rgb, -- #0A0612
	campaignCloth = { r = 62, g = 38, b = 110 } :: Rgb, -- #3E266E
	limitlessCrimson = { r = 184, g = 34, b = 54 } :: Rgb, -- #B82236
	limitlessCore = { r = 18, g = 4, b = 6 } :: Rgb, -- #120406
	limitlessCloth = { r = 112, g = 24, b = 38 } :: Rgb, -- #701826
	moss = { r = 57, g = 80, b = 62 } :: Rgb, -- #39503E
	mistTint = { r = 42, g = 48, b = 68 } :: Rgb, -- #2A3044
})

local budgets = table.freeze({
	maxLights = 14,
	maxMaterials = 10,
	parapetHeight = 4.5,
	guardHeight = 48,
	centralAvenueWidth = 22,
	branchAisleWidth = 14,
})

local function isIn(at: { number }, x: number, z: number, wide: number, long: number): boolean
	return math.abs(x - at[1]) <= wide and math.abs(z - at[2]) <= long
end

local function bayAt(x: number, z: number): string?
	for _, bay in bays do
		if (x - bay.at[1]) ^ 2 + (z - bay.at[2]) ^ 2 <= BAY_REACH ^ 2 then
			return bay.mode
		end
	end
	return nil
end

local function gateAt(x: number, z: number): string?
	for _, gate in gates do
		local before = z - gate.at[2]
		if math.abs(x - gate.at[1]) <= GATE_HALF and before <= gate.front and before >= -GATE_BEHIND then
			return if gate.world == "Tower" then "Solo" else "Limitless"
		end
	end
	return nil
end

local function isAtShop(x: number, z: number): boolean
	return isIn(SHOP, x, z, SHOP_NEAR[1], SHOP_NEAR[2])
end

local function isInYard(x: number, z: number, margin: number?): boolean
	local extra = margin or 0
	return (x - YARD[1]) ^ 2 + (z - YARD[2]) ^ 2 <= (YARD_RADIUS + extra) ^ 2
end

return table.freeze({
	version = "bastion-v2.2-dark-gothic",
	walkSpeed = WALK_SPEED,
	width = WIDTH,
	depth = DEPTH,
	minX = -58,
	maxX = 58,
	minZ = -42,
	maxZ = 50,
	spawn = SPAWN,
	waystone = WAYSTONE,
	waystoneRadius = WAYSTONE_RADIUS,
	gates = gates,
	bays = bays,
	bayReach = BAY_REACH,
	shop = SHOP,
	yard = YARD,
	yardRadius = YARD_RADIUS,
	dummies = DUMMIES,
	tower = TOWER,
	infoBoards = { { -14, 2 }, { 14, 2 } },
	keeperSpot = { 0, -28 },
	socialOverlooks = { { -26, 38 }, { 26, 38 } },
	palette = palette,
	budgets = budgets,
	bayAt = bayAt,
	gateAt = gateAt,
	isAtShop = isAtShop,
	isInYard = isInYard,
})
