--!strict
-- Makes the Sanctuary a lobby: a wing on both sides of the hall, a gate for every way to play, and the shop.
-- The hall keeps its floor, pad, Keeper and roof. Gemini's pieces replace the plain ones later.

local GothicKit = require("./GothicKit")
local Layout = require("./Layout")
local Theme = require("./Theme")

local HALL = Layout.sanctuary.width / 2
local THICK = 2

-- Dressing of the closed hall that would stand in a gate or in the way to a wing.
local function isInTheWay(at: Vector3): boolean
	local x = math.abs(at.X)
	return x > HALL - 1.5 or (x > 8 and at.Z < -11 and at.Y < 15)
end

local function clear(model: Model, origin: Vector3)
	local gone: { Instance } = {}
	for _, child in model:GetChildren() do
		if child:IsA("BasePart") then
			local part = child :: BasePart
			local isSideWall = part.Name == "Wall" and part.Size.X == THICK
			local isSideTrim = part.Name == "Trim" and part.Size.X < 1
			if isSideWall or isSideTrim or (part:GetAttribute("AscendDecor") == true and isInTheWay(part.Position - origin)) then
				table.insert(gone, part)
			end
		end
	end
	for _, part in gone do
		part:Destroy()
	end
end

local function addWing(model: Model, origin: Vector3, side: number)
	local lobby = Layout.lobby
	local stone, slate = GothicKit.colorOf(Theme.palette.slateDeep), Enum.Material.Slate
	local wall = GothicKit.materialOf(Theme.materials.wall)
	local gold = GothicKit.colorOf(Theme.palette.sanctuaryGold)
	local depth, high = Layout.sanctuary.depth, lobby.wallHeight
	local long = lobby.width / 2 - HALL
	local middle = side * (HALL + long / 2)
	GothicKit.solid("WingFloor", Vector3.new(long, 2, depth), origin + Vector3.new(middle, -1, 0),
		GothicKit.colorOf(Theme.palette.sanctuaryFloor), GothicKit.materialOf(Theme.materials.sanctuaryFloor), model)
	GothicKit.solid("Wall", Vector3.new(THICK, high, depth + THICK * 2), origin + Vector3.new(side * (lobby.width / 2 + 1), high / 2, 0), stone, wall, model)
	for _, z in { -1, 1 } do
		-- Starts where the end wall of the hall stops.
		GothicKit.solid("Wall", Vector3.new(long - THICK, high, THICK), origin + Vector3.new(middle + side, high / 2, z * (depth / 2 + 1)), stone, wall, model)
		GothicKit.decor("KIT_Trim", Vector3.new(long - 1, 0.08, 0.28), CFrame.new(origin + Vector3.new(middle, 0.04, z * (depth / 2 - 0.4))), gold, Enum.Material.Metal, model)
	end
	GothicKit.solid("WingRoof", Vector3.new(long + THICK, 1, depth + THICK * 2), origin + Vector3.new(middle + side, high + 0.5, 0), stone, slate, model)
	for _, z in lobby.columnZ do
		GothicKit.solid("Column", Vector3.new(THICK, 16, THICK), origin + Vector3.new(side * (HALL + 1), 8, z), GothicKit.colorOf(Theme.palette.slateMid), Enum.Material.Basalt, model)
		GothicKit.decor("KIT_ColumnFoot", Vector3.new(2.6, 1, 2.6), CFrame.new(origin + Vector3.new(side * (HALL + 1), 0.5, z)), gold, Enum.Material.Metal, model)
	end
	GothicKit.decor("KIT_Trim", Vector3.new(0.28, 0.08, depth - 1), CFrame.new(origin + Vector3.new(side * (HALL + 1), 0.04, 0)), gold, Enum.Material.Metal, model)
	for _, z in { -13, 0, 13 } do
		GothicKit.decor("KIT_WingRib", Vector3.new(long, 0.7, 0.8), CFrame.new(origin + Vector3.new(middle, high - 0.35, z)), GothicKit.colorOf(Theme.palette.obsidian), slate, model)
	end

	local host = GothicKit.decor("WingLight", Vector3.new(0.4, 0.4, 0.4), CFrame.new(origin + Vector3.new(middle, 14, 2)), gold, Enum.Material.SmoothPlastic, model)
	host.Transparency = 1
	local light = Instance.new("PointLight")
	light.Name = "WingPointLight"
	light.Color = GothicKit.colorOf(if side < 0 then Theme.palette.emberLight else Theme.palette.violetAccent)
	light.Range = 34
	light.Brightness = 1
	light.Shadows = false
	light.Parent = host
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

local function open(model: Model, origin: Vector3)
	clear(model, origin)
	for _, side in { -1, 1 } do
		addWing(model, origin, side)
	end
	for _, x in Layout.lobby.gateX do
		addGate(model, origin, x)
	end
	addShop(model, origin)
	-- WorldModels then sets a model on every gate.
	model:SetAttribute("Lobby", true)
end

return table.freeze({ open = open })
