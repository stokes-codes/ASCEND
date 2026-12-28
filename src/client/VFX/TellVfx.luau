--!strict
-- Passive client-side enemy attack warning presenter synchronized to authoritative CombatTell.
-- Keep unwired while server StalkerBody draws Stalker markings to avoid double-drawn tells.
-- Geometry matches src/server/Enemies/TellShape.luau (StalkerLunge width = 6, from = -3, to = 17).
-- Never modifies damage, hitboxes, or server tell timing.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Presets = require(script.Parent.Presets)
local Runtime = require(script.Parent.Runtime)
local TellPlan = require(script.Parent.TellPlan)

local FOLDER_NAME = "ASCENDTellVfx"
local FLOOR_DROP = 2.86
local FAN_SLICES = 10

local TELL_GOLD = Runtime.toColor3(Presets.TELL.gold)
local TELL_PEAK = Runtime.toColor3(Presets.TELL.peak)
local TELL_OUTLINE = Runtime.toColor3(Presets.TELL.outline)
local RECOVER_ASH = Runtime.toColor3(Presets.TELL.recoverAsh)

type Visual = {
	entry: TellPlan.ActiveTell,
	model: Model?,
	origin: CFrame,
	outlines: { Part },
	fills: { Part },
}

local tracker = TellPlan.newTracker()
local visuals: { [string]: Visual } = {}
local folder: Folder? = nil
local renderConn: RBXScriptConnection? = nil

local function getFolder(): Folder
	local current = folder
	if current and current.Parent then
		return current
	end
	local created = Instance.new("Folder")
	created.Name = FOLDER_NAME
	created.Parent = Workspace
	folder = created
	return created
end

local function makeTellPart(name: string, color: Color3, material: Enum.Material, transparency: number): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = material
	part.Color = color
	part.Transparency = transparency
	part.Size = Vector3.new(0.2, 0.06, 0.2)
	part.Parent = getFolder()
	return part
end

local function destroyVisual(visual: Visual)
	for _, part in visual.outlines do
		if part.Parent then
			part:Destroy()
		end
	end
	for _, part in visual.fills do
		if part.Parent then
			part:Destroy()
		end
	end
	table.clear(visual.outlines)
	table.clear(visual.fills)
end

local function findEnemyModel(sourceId: string): Model?
	local enemies = Workspace:FindFirstChild("Enemies")
	if not enemies then
		return nil
	end
	for _, child in enemies:GetChildren() do
		if child:IsA("Model") and child:GetAttribute("EnemyId") == sourceId then
			return child
		end
	end
	return nil
end

local function groundFrame(root: BasePart): CFrame
	local look = root.CFrame.LookVector
	local flatLook = Vector3.new(look.X, 0, look.Z)
	local dir = if flatLook.Magnitude > 1e-3 then flatLook.Unit else -Vector3.zAxis
	local floorPos = Vector3.new(root.Position.X, root.Position.Y - FLOOR_DROP, root.Position.Z)
	return CFrame.lookAt(floorPos, floorPos + dir)
end

local function updateFan(visual: Visual, base: CFrame, sample: TellPlan.FrameSample)
	local spec = visual.entry.spec
	local sliceDeg = spec.arcDegrees / FAN_SLICES
	local fullWidth = 2 * spec.reach * math.tan(math.rad(sliceDeg / 2))
	local fillReach = math.max(0.4, spec.reach * sample.fillScale)
	local fillWidth = 2 * fillReach * math.tan(math.rad(sliceDeg / 2))
	local fillColor = TELL_GOLD:Lerp(TELL_PEAK, sample.peakBlend)

	for index = 1, FAN_SLICES do
		local angle = (index - 0.5) * sliceDeg - spec.arcDegrees / 2
		local rot = CFrame.Angles(0, math.rad(angle), 0)
		local outline: Part? = visual.outlines[index]
		if outline then
			outline.Size = Vector3.new(fullWidth + spec.outlinePadding, 0.04, spec.reach + spec.outlinePadding)
			outline.CFrame = base * rot * CFrame.new(0, index * 0.001, -spec.reach / 2)
			outline.Transparency = sample.outlineTransparency
		end
		local fill: Part? = visual.fills[index]
		if fill then
			fill.Size = Vector3.new(fillWidth, 0.06, fillReach)
			fill.CFrame = base * rot * CFrame.new(0, 0.02 + index * 0.001, -fillReach / 2)
			fill.Color = fillColor
			fill.Transparency = sample.fillTransparency
		end
	end
end

-- Lane spans spec.from..spec.to (for StalkerLunge: -3..17, width 6), matching TellShape.luau.
local function updateLane(visual: Visual, base: CFrame, sample: TellPlan.FrameSample)
	local spec = visual.entry.spec
	local outline: Part? = visual.outlines[1]
	local fill: Part? = visual.fills[1]
	local totalLength = math.max(0.5, spec.to - spec.from)
	local centerZ = -(spec.from + spec.to) / 2
	local fillLength = math.max(0.5, totalLength * sample.fillScale)
	local fillCenterZ = -(spec.from + fillLength / 2)
	local fillColor = TELL_GOLD:Lerp(TELL_PEAK, sample.peakBlend)
	if outline then
		outline.Size = Vector3.new(spec.width + spec.outlinePadding * 2, 0.04, totalLength + spec.outlinePadding * 2)
		outline.CFrame = base * CFrame.new(0, 0, centerZ)
		outline.Transparency = sample.outlineTransparency
	end
	if fill then
		fill.Size = Vector3.new(spec.width, 0.06, fillLength)
		fill.CFrame = base * CFrame.new(0, 0.025, fillCenterZ)
		fill.Color = fillColor
		fill.Transparency = sample.fillTransparency
	end
end

local function clearTell(sourceId: string)
	TellPlan.clearSource(tracker, sourceId)
	local existing: Visual? = visuals[sourceId]
	if existing ~= nil then
		visuals[sourceId] = nil
		destroyVisual(existing)
	end
end

local function clearAll()
	TellPlan.clearAll(tracker)
	for sourceId, visual in visuals do
		destroyVisual(visual)
		visuals[sourceId] = nil
	end
end

local function ensureStep()
	if renderConn ~= nil then
		return
	end
	renderConn = RunService.PreRender:Connect(function()
		local serverNow = Workspace:GetServerTimeNow()
		local caps = Runtime.effectiveCaps()
		local expiredIds: { string } = {}
		for sourceId, visual in visuals do
			local model = visual.model
			if not model or not model.Parent then
				model = findEnemyModel(sourceId)
				visual.model = model
			end
			local root = if model then model.PrimaryPart else nil
			if root then
				visual.origin = groundFrame(root)
			end
			local sample = TellPlan.sample(visual.entry, serverNow, caps)
			local currentModel = visual.model
			if sample.expired or (currentModel and not currentModel.Parent) then
				table.insert(expiredIds, sourceId)
			elseif visual.entry.spec.kind == "fan" then
				updateFan(visual, visual.origin, sample)
			elseif visual.entry.spec.kind == "lane" then
				updateLane(visual, visual.origin, sample)
			end
		end
		for _, sourceId in expiredIds do
			clearTell(sourceId)
		end
	end)
end

local function showTell(payload: any, modelHint: Model?)
	local entry = TellPlan.ingest(tracker, payload)
	if entry == nil then
		return
	end
	local old: Visual? = visuals[entry.sourceId]
	if old ~= nil then
		destroyVisual(old)
		visuals[entry.sourceId] = nil
	end

	local model = modelHint or findEnemyModel(entry.sourceId)
	local root = if model then model.PrimaryPart else nil
	if not root then
		return
	end

	-- Non-damaging recover tell: emit a subtle spent-ash puff only (never draw a threat shape).
	if not entry.spec.damaging then
		Runtime.burst(root.Position + Vector3.new(0, 0.5, 0), {
			count = 6,
			speed = 7,
			color = ColorSequence.new(RECOVER_ASH, TELL_OUTLINE),
			texture = Presets.TEXTURES.smoke,
			sizeStart = 0.65,
			sizeEnd = 1.4,
			lifetimeMin = 0.25,
			lifetimeMax = 0.42,
			acceleration = Vector3.new(0, 4, 0),
			lightEmission = 0.1,
			priority = "Tell",
		})
		return
	end

	ensureStep()
	local base = groundFrame(root)
	local outlines: { Part } = {}
	local fills: { Part } = {}
	if entry.spec.kind == "fan" then
		for i = 1, FAN_SLICES do
			table.insert(outlines, makeTellPart("TellOutline_" .. tostring(i), TELL_OUTLINE, Enum.Material.SmoothPlastic, 0.2))
			table.insert(fills, makeTellPart("TellFill_" .. tostring(i), TELL_GOLD, Enum.Material.Neon, 0.58))
		end
	elseif entry.spec.kind == "lane" then
		table.insert(outlines, makeTellPart("TellLaneOutline", TELL_OUTLINE, Enum.Material.SmoothPlastic, 0.2))
		table.insert(fills, makeTellPart("TellLaneFill", TELL_GOLD, Enum.Material.Neon, 0.58))
	end

	local visual: Visual = {
		entry = entry,
		model = model,
		origin = base,
		outlines = outlines,
		fills = fills,
	}
	visuals[entry.sourceId] = visual

	-- Draw initial frame immediately so zero frames are missed on tell arrival.
	local initialSample = TellPlan.sample(entry, Workspace:GetServerTimeNow(), Runtime.effectiveCaps())
	if entry.spec.kind == "fan" then
		updateFan(visual, base, initialSample)
	elseif entry.spec.kind == "lane" then
		updateLane(visual, base, initialSample)
	end
end

local TellVfx = {
	showTell = showTell,
	clearTell = clearTell,
	clearAll = clearAll,
}
table.freeze(TellVfx)
return TellVfx
