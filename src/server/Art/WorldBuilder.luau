--!strict
-- Polished Sanctuary and Floor 1 Cinder Landing. Collision proxies match the greybox contract exactly.

local PracticeGround = require(game:GetService("ReplicatedStorage").ASCEND.PracticeGround)
local GothicKit = require("./GothicKit")
local Layout = require("./Layout")
local LobbyBuilder = require("./LobbyBuilder")
local LightingPresets = require("./LightingPresets")
local Theme = require("./Theme")
local VfxPool = require("./VfxPool")

export type Arena = { model: Model, entrance: CFrame, spawnPoints: { Vector3 } }

local sanctuaryPool: VfxPool.Pool? = nil
local arenaPools: { [Model]: VfxPool.Pool } = {}

local function colorOf(rgb: Theme.Rgb): Color3
	return GothicKit.colorOf(rgb)
end

local function addSanctuaryLights(model: Model, origin: Vector3, keeper: BasePart)
	local keyHost = GothicKit.decor(
		"SanctuaryKey",
		Vector3.new(0.4, 0.4, 0.4),
		CFrame.new(origin + Vector3.new(0, 14, 0)),
		colorOf(Theme.palette.emberLight),
		Enum.Material.SmoothPlastic,
		model
	)
	keyHost.Transparency = 1
	local key = Instance.new("PointLight")
	key.Name = "SanctuaryKeyLight"
	key.Color = colorOf(Theme.palette.emberLight)
	key.Range = 36
	key.Brightness = 1.1
	key.Shadows = not Theme.getOptions().mobileSafe
	key.Parent = keyHost

	local fillHost = GothicKit.decor(
		"SanctuaryFill",
		Vector3.new(0.4, 0.4, 0.4),
		CFrame.new(origin + Vector3.new(12, 8, -6)),
		colorOf(Theme.palette.violetAccent),
		Enum.Material.SmoothPlastic,
		model
	)
	fillHost.Transparency = 1
	local fill = Instance.new("PointLight")
	fill.Name = "SanctuaryFillLight"
	fill.Color = colorOf(Theme.palette.violetAccent)
	fill.Range = 22
	fill.Brightness = 0.45
	fill.Shadows = false
	fill.Parent = fillHost

	local keeperLight = Instance.new("PointLight")
	keeperLight.Color = colorOf(Theme.palette.sanctuaryPurple)
	keeperLight.Range = Layout.sanctuary.keeperLightRange
	keeperLight.Brightness = 0.8
	keeperLight.Shadows = false
	keeperLight.Parent = keeper
end

local function dressKeeper(model: Model, origin: Vector3, keeper: BasePart)
	if Theme.getOptions().keeperStyle ~= "hooded" then
		return
	end
	local base = origin + Vector3.new(Layout.sanctuary.keeperOffset.x, 0, Layout.sanctuary.keeperOffset.z)
	GothicKit.decor("KeeperRobe", Vector3.new(2.4, 4.2, 1.8), CFrame.new(base + Vector3.new(0, 2.2, 0)), colorOf(Theme.palette.obsidian), Enum.Material.Slate, model)
	GothicKit.decor("KeeperHood", Vector3.new(1.6, 1.5, 1.6), CFrame.new(base + Vector3.new(0, 5.1, 0)), colorOf(Theme.palette.slateDeep), Enum.Material.Slate, model)
	GothicKit.decor("KeeperHearth", Vector3.new(0.7, 0.35, 0.7), CFrame.new(base + Vector3.new(1.4, 1.1, 0.6)), colorOf(Theme.palette.sanctuaryPurple), Enum.Material.Neon, model)
	keeper.Transparency = 1
end

local function dressSanctuary(model: Model, origin: Vector3)
	local s = Layout.sanctuary
	for _, x in { -14, -7, 7, 14 } do
		GothicKit.pilaster(model, origin + Vector3.new(x, 0, -19.2))
		GothicKit.pilaster(model, origin + Vector3.new(x, 0, 19.2))
	end
	for _, z in { -10, 0, 10 } do
		GothicKit.pilaster(model, origin + Vector3.new(-19.2, 0, z))
		GothicKit.pilaster(model, origin + Vector3.new(19.2, 0, z))
	end

	GothicKit.pointedArch(model, origin + Vector3.new(-12, 0, -19.1), 7, 10, Vector3.zAxis)
	GothicKit.pointedArch(model, origin + Vector3.new(12, 0, -19.1), 7, 10, Vector3.zAxis)
	GothicKit.brokenArch(model, origin + Vector3.new(-19.1, 0, 0), Vector3.xAxis)
	GothicKit.brokenArch(model, origin + Vector3.new(19.1, 0, 0), -Vector3.xAxis)
	GothicKit.gateFrame(model, origin + Vector3.new(0, 0, s.gatePostZ), Vector3.zAxis)

	local ember = colorOf(Theme.palette.ember)
	local ash = colorOf(Theme.palette.slateMid)
	for _, offset in {
		Vector3.new(-16, 0, -12),
		Vector3.new(16, 0, -12),
		Vector3.new(-16, 0, 12),
		Vector3.new(16, 0, 12),
	} do
		local flame = GothicKit.brazier(model, origin + offset)
		GothicKit.addAshEmitter(flame, 2, ember)
	end

	for _, x in { -16, 16 } do
		GothicKit.plinth(model, origin + Vector3.new(x, 0, -18.4), 5)
		GothicKit.plinth(model, origin + Vector3.new(x, 0, 18.4), 5)
		GothicKit.buttress(model, origin + Vector3.new(x, 0, -18.6))
		GothicKit.sconce(model, origin + Vector3.new(x, 8.5, -18.7))
		GothicKit.chain(model, origin + Vector3.new(x, 14.8, -18.5), 3.2)
	end
	GothicKit.cornice(model, origin + Vector3.new(0, 0, -19.15), 36, true)
	GothicKit.cornice(model, origin + Vector3.new(0, 0, 19.15), 36, true)
	GothicKit.flagstone(model, origin + Vector3.new(-10, 0, 0), 6)
	GothicKit.flagstone(model, origin + Vector3.new(10, 0, 0), 6)
	GothicKit.runeInlay(model, origin + Vector3.new(-12, 0, 6))
	GothicKit.runeInlay(model, origin + Vector3.new(12, 0, 6))
	local _, heroFlame = GothicKit.sanctuaryHero(model, origin)
	GothicKit.addAshEmitter(heroFlame, 3, ember)
	local sanctuaryAsh = GothicKit.decor("SanctuaryAshHost", Vector3.new(0.2, 0.2, 0.2), CFrame.new(origin + Vector3.new(0, 12, 0)), ash, Enum.Material.SmoothPlastic, model)
	sanctuaryAsh.Transparency = 1
	GothicKit.addAshEmitter(sanctuaryAsh, 1, ash)

	GothicKit.floorBorder(model, origin, 40, 40, true)
	GothicKit.ceilingRib(model, origin, 36, true)
	GothicKit.ceilingRib(model, origin + Vector3.new(0, 0, -8), 36, true)
	GothicKit.rubble(model, origin + Vector3.new(-17, 0, -16), false)
	GothicKit.rubble(model, origin + Vector3.new(17, 0, 16), true)

	-- Still Flame shrine beside the Keeper. Set dressing only; no prompt or remote.
	GothicKit.decor(
		"FlameShrine",
		Vector3.new(1.4, 0.5, 1.4),
		CFrame.new(origin + Vector3.new(-6.4, 0.25, -8)),
		colorOf(Theme.palette.slateDeep),
		Enum.Material.Metal,
		model
	)
	GothicKit.decor(
		"FlameShrineLight",
		Vector3.new(0.55, 0.7, 0.55),
		CFrame.new(origin + Vector3.new(-6.4, 0.85, -8)),
		colorOf(Theme.palette.ember),
		Enum.Material.Neon,
		model
	)

	-- Flush dais around the spawn pad. Top stays below the pad so the 8×8 pad remains the walk surface.
	GothicKit.decor(
		"SpawnDais",
		Vector3.new(10, 0.12, 10),
		CFrame.new(origin + Vector3.new(0, 0.06, 10)),
		colorOf(Theme.palette.slateMid),
		Enum.Material.Slate,
		model
	)
end

-- Two targets to try a power on. Each screen puts a stone Stalker over the block (client/Art/ModelLayout, "Effigy").
local function addTargets(model: Model, origin: Vector3)
	for index, at in PracticeGround.dummies do
		local target = Instance.new("Model")
		target.Name = "Dummy"
		target:SetAttribute("Dummy", index)
		target.PrimaryPart = GothicKit.solid("EffigyBody", Vector3.new(1.6, 5.4, 2), origin + Vector3.new(at[1], 2.7, at[2]),
			colorOf(Theme.palette.slateMid), Enum.Material.Basalt, target)
		target.Parent = model
	end
	local lamp = GothicKit.decor("PracticeLight", Vector3.new(0.4, 0.4, 0.4), CFrame.new(origin + Vector3.new(9, 9, 0.5)),
		colorOf(Theme.palette.emberLight), Enum.Material.SmoothPlastic, model)
	lamp.Transparency = 1
	local light = Instance.new("PointLight")
	light.Color = colorOf(Theme.palette.emberLight)
	light.Range = 20
	light.Brightness = 1.6
	light.Shadows = false
	light.Parent = lamp
end

local function createSanctuary(origin: Vector3, parent: Instance): SpawnLocation
	local model = Instance.new("Model")
	model.Name = "Sanctuary"
	GothicKit.addRoomShell(
		model,
		origin,
		Layout.sanctuary.width,
		Layout.sanctuary.depth,
		colorOf(Theme.palette.sanctuaryFloor),
		GothicKit.materialOf(Theme.materials.sanctuaryFloor),
		Layout.sanctuary.passage
	)

	local gold = colorOf(Theme.palette.sanctuaryGold)
	for _, side in { -1, 1 } do
		-- Not across the way in.
		local opening = Layout.sanctuary.passage.half
		GothicKit.solid("Trim", Vector3.new(20 - opening, 0.4, 0.4), origin + Vector3.new(side * (20 + opening) / 2, 0.2, -19.8), gold, Enum.Material.Metal, model)
		GothicKit.solid("Trim", Vector3.new(0.4, 0.4, 40), origin + Vector3.new(side * 19.8, 0.2, 0), gold, Enum.Material.Metal, model)
		GothicKit.solid("TowerGate", Vector3.new(1.5, 11, 1.5), origin + Vector3.new(side * 4, 5.5, -19), gold, Enum.Material.Metal, model)
	end
	GothicKit.solid("TowerGate", Vector3.new(9.5, 1.5, 1.5), origin + Vector3.new(0, 11.7, -19), gold, Enum.Material.Metal, model)

	GothicKit.solid("Trim", Vector3.new(40, 0.4, 0.4), origin + Vector3.new(0, 0.2, 19.8), gold, Enum.Material.Metal, model)

	local keeper = GothicKit.solid(
		"Keeper",
		Vector3.new(2, 6, 2),
		origin + Vector3.new(-9, 3, -8),
		colorOf(Theme.palette.sanctuaryPurple),
		Enum.Material.SmoothPlastic,
		model
	)

	local pad = Instance.new("SpawnLocation")
	pad.Name = "SpawnPad"
	pad.Anchored = true
	pad.Size = Vector3.new(8, 0.4, 8)
	pad.Position = origin + Vector3.new(0, 0.2, 10)
	pad.Color = gold
	pad.Material = Enum.Material.Metal
	pad.TopSurface = Enum.SurfaceType.Smooth
	pad.BottomSurface = Enum.SurfaceType.Smooth
	pad.Neutral = true
	pad.Duration = 0
	pad.Parent = model

	dressSanctuary(model, origin)
	dressKeeper(model, origin, keeper)
	addTargets(model, origin)
	addSanctuaryLights(model, origin, keeper)
	model.Parent = parent

	sanctuaryPool = VfxPool.create(model, Theme.budgets.sanctuary.vfxPool)
	-- One fixed server preset. Per-player Sanctuary/Floor looks stay staged for U01.
	pcall(function()
		LightingPresets.applySanctuary()
	end)
	return pad
end

local function addArenaLights(model: Model, origin: Vector3)
	local options = Theme.getOptions()
	local keyHost = GothicKit.decor(
		"ArenaKey",
		Vector3.new(0.4, 0.4, 0.4),
		CFrame.new(origin + Vector3.new(0, 15, 0)),
		Color3.fromRGB(180, 196, 220),
		Enum.Material.SmoothPlastic,
		model
	)
	keyHost.Transparency = 1
	local key = Instance.new("PointLight")
	key.Name = "ArenaKeyLight"
	key.Color = Color3.fromRGB(176, 196, 220)
	key.Range = 48
	key.Brightness = 1.15
	key.Shadows = not options.mobileSafe
	key.Parent = keyHost

	local corners = {
		Vector3.new(-32, 7, -22),
		Vector3.new(32, 7, -22),
		Vector3.new(-32, 7, 18),
		Vector3.new(32, 7, 18),
	}
	for index, offset in corners do
		local host = GothicKit.decor(
			"ArenaCorner",
			Vector3.new(0.3, 0.3, 0.3),
			CFrame.new(origin + offset),
			colorOf(Theme.palette.violetAccent),
			Enum.Material.SmoothPlastic,
			model
		)
		host.Transparency = 1
		local light = Instance.new("PointLight")
		light.Name = "ArenaCornerLight"
		light.Color = colorOf(Theme.palette.violetAccent)
		light.Range = 18
		light.Brightness = 0.4
		light.Shadows = false
		light.Parent = host
		if index == 4 then
			break
		end
	end
end

local function dressArena(model: Model, origin: Vector3)
	for _, x in { -28, -14, 14, 28 } do
		GothicKit.pointedArch(model, origin + Vector3.new(x, 0, -29.1), 8, 10, Vector3.zAxis)
		GothicKit.wallBay(model, CFrame.new(origin + Vector3.new(x, 8, -29.15)), 8, 12)
	end
	for _, z in { -16, 0, 16 } do
		GothicKit.pointedArch(model, origin + Vector3.new(-39.1, 0, z), 8, 10, Vector3.xAxis)
		GothicKit.pointedArch(model, origin + Vector3.new(39.1, 0, z), 8, 10, -Vector3.xAxis)
	end
	GothicKit.brokenArch(model, origin + Vector3.new(-20, 0, 29.1), -Vector3.zAxis)
	GothicKit.brokenArch(model, origin + Vector3.new(20, 0, 29.1), -Vector3.zAxis)
	GothicKit.gateFrame(model, origin + Vector3.new(0, 0, 29.2), -Vector3.zAxis)

	local ember = colorOf(Theme.palette.ember)
	local ash = colorOf(Theme.palette.violetDeep)
	local brazierOffsets = {
		Vector3.new(-36, 0, -20),
		Vector3.new(36, 0, -20),
		Vector3.new(-36, 0, 8),
		Vector3.new(36, 0, 8),
		Vector3.new(-18, 0, -27),
		Vector3.new(18, 0, -27),
	}
	for index, offset in brazierOffsets do
		local flame = GothicKit.brazier(model, origin + offset)
		-- Four braziers carry wisps so Floor 1 stays inside the 12-emitter cap with Stalker auras.
		-- Two braziers carry wisps so Floor 1 can keep 4 room emitters plus Stalker/Burn motes.
		if index <= Theme.budgets.arena.roomEmitters - 2 then
			GothicKit.addAshEmitter(flame, 2, ember)
		end
	end

	for _, x in { -30, 30 } do
		GothicKit.buttress(model, origin + Vector3.new(x, 0, -28.3))
		GothicKit.plinth(model, origin + Vector3.new(x, 0, -28.1), 6)
		GothicKit.sconce(model, origin + Vector3.new(x, 8.2, -28.4))
		GothicKit.chain(model, origin + Vector3.new(x, 14.6, -28.2), 3.4)
	end
	GothicKit.cornice(model, origin + Vector3.new(0, 0, -29.15), 74, true)
	GothicKit.cornice(model, origin + Vector3.new(0, 0, 29.15), 74, true)
	GothicKit.flagstone(model, origin + Vector3.new(-22, 0, 8), 7)
	GothicKit.flagstone(model, origin + Vector3.new(22, 0, 8), 7)
	GothicKit.runeInlay(model, origin + Vector3.new(-24, 0, -8))
	GothicKit.runeInlay(model, origin + Vector3.new(24, 0, -8))
	local crown = GothicKit.arenaHero(model, origin)
	GothicKit.addAshEmitter(crown, 3, ember)
	local arenaAsh = GothicKit.decor("ArenaAshHost", Vector3.new(0.2, 0.2, 0.2), CFrame.new(origin + Vector3.new(0, 13, -8)), ash, Enum.Material.SmoothPlastic, model)
	arenaAsh.Transparency = 1
	GothicKit.addAshEmitter(arenaAsh, 1, ash)

	GothicKit.rubble(model, origin + Vector3.new(-37, 0, 22), false)
	GothicKit.rubble(model, origin + Vector3.new(37, 0, 22), true)
	GothicKit.floorBorder(model, origin, 80, 60, false)
	GothicKit.ceilingRib(model, origin, 70, true)
end

local function createArena(origin: Vector3, parent: Instance): Arena
	local model = Instance.new("Model")
	model.Name = Layout.arena.name
	GothicKit.addRoomShell(
		model,
		origin,
		Layout.arena.width,
		Layout.arena.depth,
		colorOf(Theme.palette.arenaFloor),
		GothicKit.materialOf(Theme.materials.arenaFloor)
	)

	local charcoal = colorOf(Theme.palette.slateDeep)
	for _, side in { -1, 1 } do
		local pillar = GothicKit.solid(
			"Pillar",
			Vector3.new(6, 4.5, 6),
			origin + Vector3.new(side * 13, 2.25, 0),
			charcoal,
			Enum.Material.Rock,
			model
		)
		GothicKit.fracturedPillar(model, origin + Vector3.new(side * 13, 0, 0))
		pillar.Material = Enum.Material.Rock
		GothicKit.solid(
			"SouthGate",
			Vector3.new(1.5, 11, 0.5),
			origin + Vector3.new(side * 4, 5.5, 29.7),
			colorOf(Theme.palette.sanctuaryGold),
			Enum.Material.Metal,
			model
		)
	end

	dressArena(model, origin)
	addArenaLights(model, origin)
	model.Parent = parent

	arenaPools[model] = VfxPool.create(model, Theme.budgets.arena.vfxPool)
	model.Destroying:Connect(function()
		arenaPools[model] = nil
	end)

	local entrance = origin + Vector3.new(0, Layout.standHeight, 24)
	local spawnPoints: { Vector3 } = {}
	for _, offset in Layout.arena.spawnOffsets do
		table.insert(spawnPoints, origin + Vector3.new(offset.x, offset.y, offset.z))
	end
	return { model = model, entrance = CFrame.lookAt(entrance, entrance - Vector3.zAxis), spawnPoints = spawnPoints }
end

local function getSanctuaryPool(): VfxPool.Pool?
	return sanctuaryPool
end

local function getArenaPool(model: Model): VfxPool.Pool?
	return arenaPools[model]
end

return table.freeze({
	createSanctuary = createSanctuary,
	createLobby = LobbyBuilder.build,
	createBastion = LobbyBuilder.buildBastion,
	createArena = createArena,
	getSanctuaryPool = getSanctuaryPool,
	getArenaPool = getArenaPool,
})
