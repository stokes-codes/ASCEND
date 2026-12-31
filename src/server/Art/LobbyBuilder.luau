--!strict
-- The lobby: a room of its own with a gate for the campaign, a gate for Limitless, and the shop. Nothing of the campaign
-- happens here. The client draws Gemini's models over it (client/Art/ModelLayout).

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

-- A warm light at the campaign's gate, a violet one at the other, and one over the middle.
local function addLights(model: Model, origin: Vector3)
	local spots = {
		{ at = Vector3.new(-14, 12, -8), color = Theme.palette.emberLight, range = 50 },
		{ at = Vector3.new(14, 12, -8), color = Theme.palette.violetAccent, range = 50 },
		{ at = Vector3.new(0, 15, 6), color = Theme.palette.emberLight, range = 60 },
	}
	for _, spot in spots do
		local host = GothicKit.decor("LobbyLight", Vector3.new(0.4, 0.4, 0.4), CFrame.new(origin + spot.at), GothicKit.colorOf(spot.color), Enum.Material.SmoothPlastic, model)
		host.Transparency = 1
		local light = Instance.new("PointLight")
		light.Name = "LobbyPointLight"
		light.Color = GothicKit.colorOf(spot.color)
		light.Range = spot.range
		light.Brightness = 2.4
		light.Shadows = false
		light.Parent = host
	end
end

local function addGate(model: Model, origin: Vector3, x: number)
	local sanctuary = Layout.sanctuary
	local gold = GothicKit.colorOf(Theme.palette.sanctuaryGold)
	local post, lintel = sanctuary.gatePostSize, sanctuary.gateLintelSize
	for _, side in { -1, 1 } do
		GothicKit.solid("ModeGate", Vector3.new(post.x, post.y, post.z),
			origin + Vector3.new(x + side * sanctuary.gatePostX, sanctuary.gatePostY, Layout.lobby.gateZ), gold, Enum.Material.Metal, model)
	end
	GothicKit.solid("ModeGate", Vector3.new(lintel.x, lintel.y, lintel.z),
		origin + Vector3.new(x, sanctuary.gateLintelY, Layout.lobby.gateZ), gold, Enum.Material.Metal, model)
end

-- Three plinths before a dark back wall. What stands on them is drawn by the client.
local function addShop(model: Model, origin: Vector3)
	local at = origin + Vector3.new(Layout.lobby.shop.x, 0, Layout.lobby.shop.z)
	local gold, stone = GothicKit.colorOf(Theme.palette.sanctuaryGold), GothicKit.colorOf(Theme.palette.slateMid)
	GothicKit.solid("ShopStep", Vector3.new(5, 0.6, 16), at + Vector3.new(0, 0.3, 0), stone, Enum.Material.Basalt, model)
	GothicKit.decor("ShopBack", Vector3.new(0.5, 10, 15), CFrame.new(at + Vector3.new(2.2, 5.6, 0)), GothicKit.colorOf(Theme.palette.obsidian), Enum.Material.Slate, model)
	GothicKit.decor("ShopCrown", Vector3.new(1, 0.6, 16), CFrame.new(at + Vector3.new(2, 10.9, 0)), gold, Enum.Material.Metal, model)
	for index, z in { -5, 0, 5 } do
		local high = if index == 2 then 2.2 else 1.4
		GothicKit.solid("ShopPlinth", Vector3.new(2.6, high, 2.6), at + Vector3.new(0, 0.6 + high / 2, z), stone, Enum.Material.Marble, model)
		GothicKit.decor("ShopPlinthRim", Vector3.new(2.9, 0.2, 2.9), CFrame.new(at + Vector3.new(0, 0.6 + high, z)), gold, Enum.Material.Metal, model)
	end
end

local function addPad(model: Model, origin: Vector3): SpawnLocation
	local offset = Layout.lobby.spawnPadOffset
	local pad = Instance.new("SpawnLocation")
	pad.Name = "SpawnPad"
	pad.Anchored = true
	pad.Size = Vector3.new(8, 0.4, 8)
	pad.Position = origin + Vector3.new(offset.x, offset.y, offset.z)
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
		addGate(model, origin, x)
	end
	addShop(model, origin)
	addLights(model, origin)
	local pad = addPad(model, origin)
	model.Parent = parent
	return pad
end

return table.freeze({ build = build })
