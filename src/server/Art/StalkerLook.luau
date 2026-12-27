--!strict
-- Visual-only HollowStalker dressing. Core limb sizes and pose welds stay on StalkerBody.
-- Toggle Theme.options.stalkerSilhouette between "chunky" and "lean".

local Theme = require("./Theme")

local function colorOf(rgb: Theme.Rgb): Color3
	return Color3.fromRGB(rgb.r, rgb.g, rgb.b)
end

local function addPlate(model: Model, root: BasePart, name: string, size: Vector3, offset: CFrame, collisionGroup: string)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = colorOf(Theme.palette.stalkerBody)
	part.Material = Enum.Material.Basalt
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = true
	part.CollisionGroup = collisionGroup
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CFrame = root.CFrame * offset
	part.Parent = model
	local weld = Instance.new("Weld")
	weld.Part0 = root
	weld.Part1 = part
	weld.C0 = offset
	weld.Parent = part
	return part
end

local function apply(model: Model, root: BasePart, collisionGroup: string)
	local options = Theme.getOptions()
	local chunky = options.stalkerSilhouette == "chunky"
	local shoulder = if chunky then Vector3.new(1.15, 0.7, 1.05) else Vector3.new(0.7, 0.45, 0.7)
	local crest = if chunky then Vector3.new(0.9, 0.7, 0.9) else Vector3.new(0.45, 0.85, 0.55)
	addPlate(model, root, "LookShoulderL", shoulder, CFrame.new(-1.15, 1.15, 0), collisionGroup)
	addPlate(model, root, "LookShoulderR", shoulder, CFrame.new(1.15, 1.15, 0), collisionGroup)
	addPlate(model, root, "LookCrest", crest, CFrame.new(0, 2.55, -0.15), collisionGroup)
	if chunky then
		addPlate(model, root, "LookHip", Vector3.new(1.8, 0.45, 1.05), CFrame.new(0, -0.85, 0), collisionGroup)
	else
		addPlate(model, root, "LookRib", Vector3.new(1.3, 1.4, 0.25), CFrame.new(0, 0.15, 0.45), collisionGroup)
	end

	-- Violet rim separates the dark body from masonry. Chest glow stays the hunt read, not a tell.
	local highlight = Instance.new("Highlight")
	highlight.Name = "StalkerRim"
	highlight.FillTransparency = 1
	highlight.OutlineColor = colorOf(Theme.palette.violetAccent)
	highlight.OutlineTransparency = if options.reducedEffects then 0.35 else 0.12
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = model
end

return table.freeze({ apply = apply })
