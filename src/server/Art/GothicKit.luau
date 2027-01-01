--!strict
-- Reusable gothic builders for Sanctuary, Floor 1, and later Floors 2–5.
-- Collision stays on simple named proxies. Every decorative part is anchored and non-queryable.

local Theme = require("./Theme")

export type KitPart = BasePart

local function colorOf(rgb: Theme.Rgb): Color3
	return Color3.fromRGB(rgb.r, rgb.g, rgb.b)
end

local function materialOf(name: string): Enum.Material
	return (Enum.Material :: any)[name] or Enum.Material.Slate
end

local function finish(part: BasePart, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, parent: Instance)
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cf
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
end

local function solid(name: string, size: Vector3, position: Vector3, color: Color3, material: Enum.Material, parent: Instance): Part
	local part = Instance.new("Part")
	finish(part, name, size, CFrame.new(position), color, material, parent)
	part.CanCollide = true
	return part
end

local function decor(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, parent: Instance): Part
	local part = Instance.new("Part")
	finish(part, name, size, cf, color, material, parent)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part:SetAttribute("AscendDecor", true)
	return part
end

export type Way = { half: number, height: number, depth: number }

-- The north wall with an opening in its middle, and the closed passage behind it. `face` is the foot of the wall's face.
local function addWayIn(model: Model, face: Vector3, width: number, way: Way, color: Color3, material: Enum.Material)
	local half, height, depth = way.half, way.height, way.depth
	local wing = width / 2 + 2 - half
	for _, side in { -1, 1 } do
		solid("Wall", Vector3.new(wing, 16, 2), face + Vector3.new(side * (half + wing / 2), 8, -1), color, material, model)
		solid("PassageWall", Vector3.new(1, height, depth - 2), face + Vector3.new(side * (half + 0.5), height / 2, -1 - depth / 2), color, material, model)
	end
	solid("Wall", Vector3.new(half * 2, 16 - height, 2), face + Vector3.new(0, (16 + height) / 2, -1), color, material, model)
	solid("PassageRoof", Vector3.new(half * 2 + 2, 1, depth - 2), face + Vector3.new(0, height + 0.5, -1 - depth / 2), color, material, model)
	solid("PassageFloor", Vector3.new(half * 2 + 2, 2, depth), face + Vector3.new(0, -1, -depth / 2), color, material, model)
	solid("PassageEnd", Vector3.new(half * 2 + 2, height + 3, 1), face + Vector3.new(0, height / 2, -depth - 0.5), color, material, model)
end

-- `way` opens the north wall.
local function addRoomShell(model: Model, origin: Vector3, width: number, depth: number, floorColor: Color3, floorMaterial: Enum.Material, way: Way?)
	solid("Floor", Vector3.new(width, 2, depth), origin - Vector3.yAxis, floorColor, floorMaterial, model)
	local wallColor = colorOf(Theme.palette.slateDeep)
	local wallMaterial = materialOf(Theme.materials.wall)
	for _, side in { -1, 1 } do
		if way and side == -1 then
			addWayIn(model, origin - Vector3.new(0, 0, depth / 2), width, way, wallColor, wallMaterial)
		else
			solid("Wall", Vector3.new(width + 4, 16, 2), origin + Vector3.new(0, 8, side * (depth / 2 + 1)), wallColor, wallMaterial, model)
		end
		solid(
			"Wall",
			Vector3.new(2, 16, depth),
			origin + Vector3.new(side * (width / 2 + 1), 8, 0),
			wallColor,
			wallMaterial,
			model
		)
	end
end

-- KIT_Wall_8 / KIT_Wall_16: a non-colliding inner course that sits on the collision wall.
local function wallBay(parent: Instance, cf: CFrame, width: number, height: number)
	local mid = colorOf(Theme.palette.slateMid)
	decor("KIT_WallBay", Vector3.new(width, height, 0.35), cf, mid, Enum.Material.Slate, parent)
	decor(
		"KIT_WallCourse",
		Vector3.new(width, 0.35, 0.45),
		cf * CFrame.new(0, height * 0.28, -0.08),
		colorOf(Theme.palette.obsidian),
		Enum.Material.Basalt,
		parent
	)
end

-- KIT_Arch_Pointed_8: two jambs and a peaked lintel. Opening stays clear.
local function pointedArch(parent: Instance, origin: Vector3, width: number, height: number, facing: Vector3)
	local look = CFrame.lookAt(origin, origin + facing)
	local jamb = colorOf(Theme.palette.slateMid)
	local half = width / 2
	decor("KIT_Arch_Pointed_8", Vector3.new(0.7, height, 0.7), look * CFrame.new(-half, height / 2, 0), jamb, Enum.Material.Basalt, parent)
	decor("KIT_Arch_Pointed_8", Vector3.new(0.7, height, 0.7), look * CFrame.new(half, height / 2, 0), jamb, Enum.Material.Basalt, parent)
	decor(
		"KIT_Arch_Pointed_8",
		Vector3.new(width * 0.62, 0.55, 0.7),
		look * CFrame.new(-width * 0.18, height + 0.4, 0) * CFrame.Angles(0, 0, math.rad(32)),
		jamb,
		Enum.Material.Basalt,
		parent
	)
	decor(
		"KIT_Arch_Pointed_8",
		Vector3.new(width * 0.62, 0.55, 0.7),
		look * CFrame.new(width * 0.18, height + 0.4, 0) * CFrame.Angles(0, 0, math.rad(-32)),
		jamb,
		Enum.Material.Basalt,
		parent
	)
	decor(
		"KIT_ArchKey",
		Vector3.new(0.55, 0.9, 0.55),
		look * CFrame.new(0, height + 1.15, 0),
		colorOf(Theme.palette.obsidian),
		Enum.Material.Slate,
		parent
	)
end

local function brokenArch(parent: Instance, origin: Vector3, facing: Vector3)
	local look = CFrame.lookAt(origin, origin + facing)
	decor("KIT_Arch_Broken", Vector3.new(0.8, 7, 0.8), look * CFrame.new(-2.4, 3.5, 0), colorOf(Theme.palette.slateDeep), Enum.Material.Rock, parent)
	decor(
		"KIT_Arch_Broken",
		Vector3.new(3.2, 0.5, 0.7),
		look * CFrame.new(-0.6, 7.2, 0) * CFrame.Angles(0, 0, math.rad(28)),
		colorOf(Theme.palette.slateMid),
		Enum.Material.Rock,
		parent
	)
end

-- Dressing stays inside the Floor 1 6×6×4.5 collision proxy.
local function fracturedPillar(parent: Instance, origin: Vector3)
	decor("KIT_Pillar_Low", Vector3.new(5.2, 0.35, 5.2), CFrame.new(origin + Vector3.new(0, 2.05, 0)), colorOf(Theme.palette.slateMid), Enum.Material.Rock, parent)
	decor("KIT_Pillar_Low", Vector3.new(4.4, 3.6, 4.4), CFrame.new(origin + Vector3.new(0, 0.1, 0)), colorOf(Theme.palette.obsidian), Enum.Material.Basalt, parent)
	decor("KIT_PillarCap", Vector3.new(5.6, 0.3, 5.6), CFrame.new(origin + Vector3.new(0, 2.05, 0)), colorOf(Theme.palette.slateDeep), Enum.Material.Slate, parent)
end

local function tallPillar(parent: Instance, origin: Vector3, height: number)
	decor("KIT_Pillar_Tall", Vector3.new(2.2, height, 2.2), CFrame.new(origin + Vector3.new(0, height / 2, 0)), colorOf(Theme.palette.slateDeep), Enum.Material.Rock, parent)
end

-- Floor seams stay at or below 0.08 so tell strips at ~0.1 remain the brightest floor shapes.
local function floorSlab(parent: Instance, origin: Vector3, size: number)
	decor(
		"KIT_Floor_Slab",
		Vector3.new(size - 0.4, 0.06, size - 0.4),
		CFrame.new(origin + Vector3.new(0, 0.03, 0)),
		colorOf(Theme.palette.arenaFloor),
		Enum.Material.Slate,
		parent
	)
end

local function floorBorder(parent: Instance, origin: Vector3, width: number, depth: number, gold: boolean)
	local color = if gold then colorOf(Theme.palette.sanctuaryGold) else colorOf(Theme.palette.slateMid)
	local material = if gold then Enum.Material.Metal else Enum.Material.Slate
	decor("KIT_Trim", Vector3.new(width - 1, 0.08, 0.28), CFrame.new(origin + Vector3.new(0, 0.04, depth / 2 - 0.4)), color, material, parent)
	decor("KIT_Trim", Vector3.new(width - 1, 0.08, 0.28), CFrame.new(origin + Vector3.new(0, 0.04, -(depth / 2 - 0.4))), color, material, parent)
	decor("KIT_Trim", Vector3.new(0.28, 0.08, depth - 1), CFrame.new(origin + Vector3.new(width / 2 - 0.4, 0.04, 0)), color, material, parent)
	decor("KIT_Trim", Vector3.new(0.28, 0.08, depth - 1), CFrame.new(origin + Vector3.new(-(width / 2 - 0.4), 0.04, 0)), color, material, parent)
end

local function brazier(parent: Instance, position: Vector3)
	decor("KIT_Brazier", Vector3.new(1.1, 1.4, 1.1), CFrame.new(position + Vector3.new(0, 0.7, 0)), colorOf(Theme.palette.slateDeep), Enum.Material.Metal, parent)
	decor("KIT_BrazierBowl", Vector3.new(1.4, 0.35, 1.4), CFrame.new(position + Vector3.new(0, 1.5, 0)), colorOf(Theme.palette.obsidian), Enum.Material.Metal, parent)
	local flame = decor("KIT_BrazierFlame", Vector3.new(0.7, 0.9, 0.7), CFrame.new(position + Vector3.new(0, 2.05, 0)), colorOf(Theme.palette.ember), Enum.Material.Neon, parent)
	flame.Transparency = 0.15
	return flame
end

local function gateFrame(parent: Instance, origin: Vector3, facing: Vector3)
	pointedArch(parent, origin, 8, 11, facing)
	decor("KIT_GatePinnacle", Vector3.new(0.45, 2.2, 0.45), CFrame.new(origin + Vector3.new(-4.6, 12.4, 0)), colorOf(Theme.palette.sanctuaryGold), Enum.Material.Metal, parent)
	decor("KIT_GatePinnacle", Vector3.new(0.45, 2.2, 0.45), CFrame.new(origin + Vector3.new(4.6, 12.4, 0)), colorOf(Theme.palette.sanctuaryGold), Enum.Material.Metal, parent)
end

local function rubble(parent: Instance, position: Vector3, large: boolean)
	local size = if large then Vector3.new(2.2, 0.7, 1.6) else Vector3.new(1.2, 0.4, 0.9)
	decor(if large then "KIT_Rubble_M" else "KIT_Rubble_S", size, CFrame.new(position + Vector3.new(0, size.Y / 2, 0)), colorOf(Theme.palette.slateDeep), Enum.Material.Rock, parent)
end

local function pewBroken(parent: Instance, position: Vector3)
	decor("KIT_Pew_Broken", Vector3.new(4.5, 1.1, 1.2), CFrame.new(position + Vector3.new(0, 0.55, 0)), colorOf(Theme.palette.slateMid), Enum.Material.Slate, parent)
end

local function rail(parent: Instance, cf: CFrame, length: number)
	decor("KIT_Rail", Vector3.new(length, 0.25, 0.25), cf, colorOf(Theme.palette.sanctuaryGold), Enum.Material.Metal, parent)
end

local function dais(parent: Instance, origin: Vector3, width: number, depth: number)
	decor("KIT_Dais_2", Vector3.new(width, 2, depth), CFrame.new(origin + Vector3.new(0, 1, 0)), colorOf(Theme.palette.slateMid), Enum.Material.Slate, parent)
end

local function ramp(parent: Instance, origin: Vector3)
	decor("KIT_Ramp_3", Vector3.new(6, 0.4, 8), CFrame.new(origin + Vector3.new(0, 1.5, 0)) * CFrame.Angles(math.rad(-20), 0, 0), colorOf(Theme.palette.slateMid), Enum.Material.Slate, parent)
end

local function pilaster(parent: Instance, position: Vector3)
	decor("KIT_Pilaster", Vector3.new(1.3, 14, 1.3), CFrame.new(position + Vector3.new(0, 7, 0)), colorOf(Theme.palette.slateMid), Enum.Material.Basalt, parent)
end

local function ceilingRib(parent: Instance, origin: Vector3, length: number, alongX: boolean)
	local size = if alongX then Vector3.new(length, 0.4, 0.5) else Vector3.new(0.5, 0.4, length)
	decor("KIT_CeilingRib", size, CFrame.new(origin + Vector3.new(0, 15.6, 0)), colorOf(Theme.palette.obsidian), Enum.Material.Slate, parent)
end

local function plinth(parent: Instance, position: Vector3, width: number)
	decor("KIT_Plinth", Vector3.new(width, 0.7, 1.1), CFrame.new(position + Vector3.new(0, 0.35, 0)), colorOf(Theme.palette.slateMid), Enum.Material.Slate, parent)
	decor("KIT_PlinthStep", Vector3.new(width - 0.4, 0.35, 0.8), CFrame.new(position + Vector3.new(0, 0.85, 0)), colorOf(Theme.palette.obsidian), Enum.Material.Basalt, parent)
end

local function buttress(parent: Instance, position: Vector3)
	decor("KIT_Buttress", Vector3.new(1.4, 10, 1.6), CFrame.new(position + Vector3.new(0, 5, 0)), colorOf(Theme.palette.slateDeep), Enum.Material.Basalt, parent)
	decor("KIT_ButtressCap", Vector3.new(1.7, 0.4, 1.9), CFrame.new(position + Vector3.new(0, 10.1, 0)), colorOf(Theme.palette.slateMid), Enum.Material.Slate, parent)
end

local function cornice(parent: Instance, origin: Vector3, length: number, alongX: boolean)
	local size = if alongX then Vector3.new(length, 0.45, 0.7) else Vector3.new(0.7, 0.45, length)
	decor("KIT_Cornice", size, CFrame.new(origin + Vector3.new(0, 15.2, 0)), colorOf(Theme.palette.slateMid), Enum.Material.Slate, parent)
end

-- Flagstone tops stay at or below 0.08 so tell strips remain the brightest floor shapes.
local function flagstone(parent: Instance, position: Vector3, size: number)
	decor(
		"KIT_Flagstone",
		Vector3.new(size, 0.05, size),
		CFrame.new(position + Vector3.new(0, 0.025, 0)),
		colorOf(Theme.palette.slateMid),
		Enum.Material.Slate,
		parent
	)
end

local function runeInlay(parent: Instance, position: Vector3)
	decor("KIT_RuneInlay", Vector3.new(2.4, 0.04, 2.4), CFrame.new(position + Vector3.new(0, 0.02, 0)), colorOf(Theme.palette.obsidian), Enum.Material.Slate, parent)
end

local function sconce(parent: Instance, position: Vector3)
	decor("KIT_Sconce", Vector3.new(0.28, 0.7, 0.28), CFrame.new(position), colorOf(Theme.palette.slateDeep), Enum.Material.Metal, parent)
	local flame = decor("KIT_SconceFlame", Vector3.new(0.28, 0.4, 0.28), CFrame.new(position + Vector3.new(0, 0.5, 0)), colorOf(Theme.palette.ember), Enum.Material.Neon, parent)
	flame.Transparency = 0.2
	return flame
end

local function chain(parent: Instance, position: Vector3, length: number)
	decor("KIT_Chain", Vector3.new(0.12, length, 0.12), CFrame.new(position + Vector3.new(0, -length / 2, 0)), colorOf(Theme.palette.slateDeep), Enum.Material.Metal, parent)
end

local function addAshEmitter(host: BasePart, rate: number, color: Color3): ParticleEmitter?
	local options = Theme.getOptions()
	if options.reducedEffects or options.mobileSafe then
		return nil
	end
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "AscendAshEmitter"
	emitter.Rate = rate
	emitter.Lifetime = NumberRange.new(1.4, 2.2)
	emitter.Speed = NumberRange.new(0.2, 0.6)
	emitter.SpreadAngle = Vector2.new(25, 25)
	emitter.Size = NumberSequence.new(0.18, 0.04)
	emitter.Transparency = NumberSequence.new(0.45, 1)
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 0.2
	emitter.Parent = host
	return emitter
end

local function sanctuaryHero(parent: Instance, origin: Vector3)
	-- Gate dressing stays outside the 8-stud opening and the pad-to-gate lane.
	decor("HeroTowerGate", Vector3.new(11.2, 0.55, 0.7), CFrame.new(origin + Vector3.new(0, 13.15, -19)), colorOf(Theme.palette.sanctuaryGold), Enum.Material.Metal, parent)
	decor("HeroTowerGateCrest", Vector3.new(1.4, 1.6, 0.5), CFrame.new(origin + Vector3.new(0, 14.1, -19)), colorOf(Theme.palette.obsidian), Enum.Material.Basalt, parent)
	local hearth = decor("HeroRunicHearth", Vector3.new(3.2, 0.35, 3.2), CFrame.new(origin + Vector3.new(0, 0.18, -15.2)), colorOf(Theme.palette.slateDeep), Enum.Material.Metal, parent)
	local flame = decor("HeroRunicFlame", Vector3.new(1.1, 0.7, 1.1), CFrame.new(origin + Vector3.new(0, 0.7, -15.2)), colorOf(Theme.palette.ember), Enum.Material.Neon, parent)
	flame.Transparency = 0.18
	decor("HeroRunicRing", Vector3.new(4.1, 0.06, 4.1), CFrame.new(origin + Vector3.new(0, 0.03, -15.2)), colorOf(Theme.palette.sanctuaryGold), Enum.Material.Metal, parent)
	return hearth, flame
end

local function arenaHero(parent: Instance, origin: Vector3)
	-- North backdrop behind the Stalker spawns. Non-colliding and outside the fight floor.
	decor("HeroCinderCrown", Vector3.new(16, 0.7, 1.1), CFrame.new(origin + Vector3.new(0, 13.4, -29.2)), colorOf(Theme.palette.slateMid), Enum.Material.Basalt, parent)
	decor("HeroCinderCrownPeak", Vector3.new(2.2, 2.4, 0.8), CFrame.new(origin + Vector3.new(0, 14.8, -29.2)), colorOf(Theme.palette.obsidian), Enum.Material.Rock, parent)
	decor("HeroCinderArchL", Vector3.new(0.8, 8, 0.8), CFrame.new(origin + Vector3.new(-7.2, 9.2, -29.2)), colorOf(Theme.palette.slateDeep), Enum.Material.Basalt, parent)
	decor("HeroCinderArchR", Vector3.new(0.8, 8, 0.8), CFrame.new(origin + Vector3.new(7.2, 9.2, -29.2)), colorOf(Theme.palette.slateDeep), Enum.Material.Basalt, parent)
	local ember = decor("HeroCinderEmber", Vector3.new(1.3, 0.8, 0.5), CFrame.new(origin + Vector3.new(0, 12.4, -29.05)), colorOf(Theme.palette.ember), Enum.Material.Neon, parent)
	ember.Transparency = 0.2
	return ember
end

return table.freeze({
	colorOf = colorOf,
	materialOf = materialOf,
	solid = solid,
	decor = decor,
	addRoomShell = addRoomShell,
	wallBay = wallBay,
	pointedArch = pointedArch,
	brokenArch = brokenArch,
	fracturedPillar = fracturedPillar,
	tallPillar = tallPillar,
	floorSlab = floorSlab,
	floorBorder = floorBorder,
	brazier = brazier,
	gateFrame = gateFrame,
	rubble = rubble,
	pewBroken = pewBroken,
	rail = rail,
	dais = dais,
	ramp = ramp,
	pilaster = pilaster,
	ceilingRib = ceilingRib,
	plinth = plinth,
	buttress = buttress,
	cornice = cornice,
	flagstone = flagstone,
	runeInlay = runeInlay,
	sconce = sconce,
	chain = chain,
	addAshEmitter = addAshEmitter,
	sanctuaryHero = sanctuaryHero,
	arenaHero = arenaHero,
})
