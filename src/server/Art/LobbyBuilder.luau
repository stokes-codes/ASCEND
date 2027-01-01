--!strict
-- The lobby: a room of its own with a gate for the campaign, a gate for Limitless, and the shop. Nothing of the campaign
-- happens here. The client draws Gemini's models over it (client/Art/ModelLayout).
-- `buildBastion` is the one Joshua picked to come after it (shared/Bastion), still as gray blocks.

local Bastion = require(game:GetService("ReplicatedStorage").ASCEND.Bastion)
local Modes = require(game:GetService("ReplicatedStorage").ASCEND.Modes)
local PracticeGround = require(game:GetService("ReplicatedStorage").ASCEND.PracticeGround)
local GothicKit = require("./GothicKit")
local Layout = require("./Layout")
local Theme = require("./Theme")

local THICK = 2
-- The models' walls and ceiling stand on the lines of the layout. These stay behind them and stop the camera.
local BEHIND = 0.2

local function addShell(model: Model, origin: Vector3)
	local lobby = Layout.lobby
	local stone, wall = GothicKit.colorOf(Theme.palette.slateDeep), GothicKit.materialOf(Theme.materials.wall)
	local wide, deep, high = lobby.width, lobby.depth, lobby.wallHeight
	GothicKit.solid("Floor", Vector3.new(wide, THICK, deep), origin - Vector3.yAxis,
		GothicKit.colorOf(Theme.palette.sanctuaryFloor), GothicKit.materialOf(Theme.materials.sanctuaryFloor), model)
	GothicKit.solid("Roof", Vector3.new(wide + THICK * 2, 1, deep + THICK * 2), origin + Vector3.new(0, high + 0.5 + BEHIND, 0), stone, wall, model)
	for _, side in { -1, 1 } do
		GothicKit.solid("Wall", Vector3.new(wide + THICK * 2, high, THICK), origin + Vector3.new(0, high / 2, side * (deep / 2 + 1 + BEHIND)), stone, wall, model)
		GothicKit.solid("Wall", Vector3.new(THICK, high, deep), origin + Vector3.new(side * (wide / 2 + 1 + BEHIND), high / 2, 0), stone, wall, model)
	end
end

type Spot = { at: Vector3, color: Theme.Rgb, range: number }
-- A warm light at the campaign's gate, a violet one at the other, and one over the middle.
local LIGHTS: { Spot } = {
	{ at = Vector3.new(-14, 12, -8), color = Theme.palette.emberLight, range = 50 },
	{ at = Vector3.new(14, 12, -8), color = Theme.palette.violetAccent, range = 50 },
	{ at = Vector3.new(0, 15, 6), color = Theme.palette.emberLight, range = 60 },
}

local function addLights(model: Model, origin: Vector3, spots: { Spot })
	for _, spot in spots do
		local host = GothicKit.decor("LobbyLight", Vector3.new(0.4, 0.4, 0.4), CFrame.new(origin + spot.at), GothicKit.colorOf(spot.color), Enum.Material.SmoothPlastic, model)
		host.Transparency = 1
		local light = Instance.new("PointLight")
		light.Name = "LobbyPointLight"
		light.Color = GothicKit.colorOf(spot.color)
		light.Range = spot.range
		light.Brightness = 1
		light.Shadows = false
		light.Parent = host
	end
end

-- `at` is the floor in the middle of the gate.
local function addGate(model: Model, at: Vector3)
	local sanctuary = Layout.sanctuary
	local gold = GothicKit.colorOf(Theme.palette.sanctuaryGold)
	local post, lintel = sanctuary.gatePostSize, sanctuary.gateLintelSize
	for _, side in { -1, 1 } do
		GothicKit.solid("ModeGate", Vector3.new(post.x, post.y, post.z),
			at + Vector3.new(side * sanctuary.gatePostX, sanctuary.gatePostY, 0), gold, Enum.Material.Metal, model)
	end
	GothicKit.solid("ModeGate", Vector3.new(lintel.x, lintel.y, lintel.z),
		at + Vector3.new(0, sanctuary.gateLintelY, 0), gold, Enum.Material.Metal, model)
end

-- Three plinths before a dark back wall. What stands on them is drawn by the client. `back`: 1 with the wall in the east.
local function addShop(model: Model, at: Vector3, back: number)
	local gold, stone = GothicKit.colorOf(Theme.palette.sanctuaryGold), GothicKit.colorOf(Theme.palette.slateMid)
	GothicKit.solid("ShopStep", Vector3.new(5, 0.6, 16), at + Vector3.new(0, 0.3, 0), stone, Enum.Material.Basalt, model)
	GothicKit.decor("ShopBack", Vector3.new(0.5, 10, 15), CFrame.new(at + Vector3.new(back * 2.2, 5.6, 0)), GothicKit.colorOf(Theme.palette.obsidian), Enum.Material.Slate, model)
	GothicKit.decor("ShopCrown", Vector3.new(1, 0.6, 16), CFrame.new(at + Vector3.new(back * 2, 10.9, 0)), gold, Enum.Material.Metal, model)
	for index, z in { -5, 0, 5 } do
		local high = if index == 2 then 2.2 else 1.4
		GothicKit.solid("ShopPlinth", Vector3.new(2.6, high, 2.6), at + Vector3.new(0, 0.6 + high / 2, z), stone, Enum.Material.Marble, model)
		GothicKit.decor("ShopPlinthRim", Vector3.new(2.9, 0.2, 2.9), CFrame.new(at + Vector3.new(0, 0.6 + high, z)), gold, Enum.Material.Metal, model)
	end
end

local function addPad(model: Model, at: Vector3): SpawnLocation
	local pad = Instance.new("SpawnLocation")
	pad.Name = "SpawnPad"
	pad.Anchored = true
	pad.Size = Vector3.new(8, 0.4, 8)
	pad.Position = at
	pad.Color = GothicKit.colorOf(Theme.palette.sanctuaryGold)
	pad.Material = Enum.Material.Metal
	pad.TopSurface = Enum.SurfaceType.Smooth
	pad.BottomSurface = Enum.SurfaceType.Smooth
	pad.Neutral = true
	pad.Duration = 0
	pad.Parent = model
	return pad
end

-- Returns where players come in.
local function build(origin: Vector3, parent: Instance): SpawnLocation
	local model = Instance.new("Model")
	model.Name = "Lobby"
	addShell(model, origin)
	for _, x in Layout.lobby.gateX do
		addGate(model, origin + Vector3.new(x, 0, Layout.lobby.gateZ))
	end
	addShop(model, origin + Vector3.new(Layout.lobby.shop.x, 0, Layout.lobby.shop.z), 1)
	addLights(model, origin, LIGHTS)
	local offset = Layout.lobby.spawnPadOffset
	local pad = addPad(model, origin + Vector3.new(offset.x, offset.y, offset.z))
	model.Parent = parent
	return pad
end

-- An open terrace. The low wall is to look over, and what holds the players in is the unseen guard above it.
local PARAPET, GUARD = 3.5, 48
local function addTerrace(model: Model, origin: Vector3)
	local stone, wall = GothicKit.colorOf(Theme.palette.slateDeep), GothicKit.materialOf(Theme.materials.wall)
	local wide, deep = Bastion.width, Bastion.depth
	GothicKit.solid("Floor", Vector3.new(wide, THICK, deep), origin - Vector3.yAxis, stone, GothicKit.materialOf(Theme.materials.sanctuaryFloor), model)
	local function side(size: Vector3, at: Vector3)
		GothicKit.solid("Wall", Vector3.new(size.X, PARAPET, size.Z), at + Vector3.new(0, PARAPET / 2, 0), stone, wall, model)
		local guard = GothicKit.solid("Guard", Vector3.new(size.X, GUARD, size.Z), at + Vector3.new(0, GUARD / 2, 0), stone, wall, model)
		guard.Transparency, guard.CastShadow = 1, false
	end
	for _, way in { -1, 1 } do
		side(Vector3.new(wide + THICK * 2, 0, THICK), origin + Vector3.new(0, 0, way * (deep / 2 + 1)))
		side(Vector3.new(THICK, 0, deep), origin + Vector3.new(way * (wide / 2 + 1), 0, 0))
	end
end

-- A round plate, and behind it as many posts as players go together.
local function addBay(model: Model, at: Vector3, size: number, color: Color3)
	local plate = GothicKit.decor("Bay", Vector3.new(0.2, Bastion.bayReach * 2, Bastion.bayReach * 2), CFrame.new(at + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		color, Enum.Material.Basalt, model)
	plate.Shape = Enum.PartType.Cylinder
	for index = 1, size do
		GothicKit.solid("BayPost", Vector3.new(0.9, 4, 0.9), at + Vector3.new((index - (size + 1) / 2) * 1.6, 2, -Bastion.bayReach - 1), color, Enum.Material.Basalt, model)
	end
end

-- The dummies, and what is only there to look at, as tall as it will be.
local function addExtras(model: Model, origin: Vector3)
	local stone = GothicKit.colorOf(Theme.palette.slateMid)
	-- The client finds a dummy by its number, to show what a hit did. Those of the Sanctuary come first.
	for index, at in Bastion.dummies do
		local dummy = Instance.new("Model")
		dummy.Name = "Dummy"
		dummy:SetAttribute("Dummy", #PracticeGround.dummies + index)
		dummy.PrimaryPart = GothicKit.solid("Body", Vector3.new(2, 5.5, 1.2), origin + Vector3.new(at[1], 2.75, at[2]), stone, Enum.Material.Basalt, dummy)
		dummy.Parent = model
	end
	local function block(name: string, place: string, x: number, size: Vector3)
		local at = Bastion.extras[place]
		GothicKit.solid(name, size, origin + Vector3.new(at[1] + x, size.Y / 2, at[2]), stone, Enum.Material.Basalt, model)
	end
	block("Board", "boardTower", 0, Vector3.new(3, 4.5, 1))
	block("Board", "boardLimitless", 0, Vector3.new(3, 4.5, 1))
	for _, x in { -5, 0, 5 } do
		block("Statue", "statues", x, Vector3.new(2.4, 9, 2.4))
	end
	for _, x in { -3, 3 } do
		block("BellPost", "bell", x, Vector3.new(1, 9, 1))
	end
end

-- Returns where players come in.
local function buildBastion(origin: Vector3, parent: Instance): SpawnLocation
	local model = Instance.new("Model")
	model.Name = "Bastion"
	addTerrace(model, origin)
	local function on(at: { number }): Vector3
		return origin + Vector3.new(at[1], 0, at[2])
	end
	local ember, violet = Theme.palette.emberLight, Theme.palette.violetAccent
	local lights: { Spot } = {
		{ at = Vector3.new(Bastion.spawn[1], 12, Bastion.spawn[2]), color = ember, range = 50 },
		{ at = Vector3.new(Bastion.shop[1] + 4, 10, Bastion.shop[2]), color = ember, range = 40 },
	}
	-- One over each dummy, a little toward the middle of the terrace, so that the side a player sees is lit.
	for _, at in Bastion.dummies do
		table.insert(lights, { at = Vector3.new(at[1], 11, at[2] + 5), color = ember, range = 34 })
	end
	for _, gate in Bastion.gates do
		addGate(model, on(gate.at))
		local color = if gate.world == "Tower" then ember else violet
		table.insert(lights, { at = Vector3.new(gate.at[1], 12, gate.at[2] + 8), color = color, range = 60 })
	end
	for _, bay in Bastion.bays do
		local mode = Modes.get(bay.mode)
		if mode then
			addBay(model, on(bay.at), mode.size, GothicKit.colorOf(if mode.world == "Tower" then Theme.palette.slateMid else Theme.palette.obsidian))
		end
	end
	addShop(model, on(Bastion.shop), -1)
	addExtras(model, origin)
	addLights(model, origin, lights)
	local pad = addPad(model, on(Bastion.spawn) + Vector3.new(0, 0.2, 0))
	model.Parent = parent
	return pad
end

return table.freeze({ build = build, buildBastion = buildBastion })
