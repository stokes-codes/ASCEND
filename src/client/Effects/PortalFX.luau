--!strict
-- Cheap lobby portal motion for Claude to wire. This module only draws.
-- It does not decide gate travel, party size, or rewards.
-- Do not register it here. Call PortalFX.start after the Bastion lobby is shown.

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

export type PresetName = "High" | "Low"

export type Options = {
	preset: PresetName?,
	reduced: boolean?,
	parent: Instance?,
	campaignTexture: string?,
	limitlessTexture: string?,
}

export type Handle = {
	stop: () -> (),
	setPreset: (name: PresetName) -> (),
}

type Preset = {
	scrollStudsPerSecond: number,
	veilTransparency: { number },
	emittersPerPortal: number,
	particlesPerPortal: number,
	particleRate: number,
	lightBrightness: number,
	lightRange: number,
}

local PRESETS: { [PresetName]: Preset } = {
	High = {
		scrollStudsPerSecond = 0.35,
		veilTransparency = { 0.28, 0.42, 0.55 },
		emittersPerPortal = 2,
		particlesPerPortal = 10,
		particleRate = 5,
		lightBrightness = 0.85,
		lightRange = 16,
	},
	Low = {
		scrollStudsPerSecond = 0.18,
		veilTransparency = { 0.4, 0.55, 0.68 },
		emittersPerPortal = 1,
		particlesPerPortal = 3,
		particleRate = 3,
		lightBrightness = 0.45,
		lightRange = 12,
	},
}

local GATES = {
	{
		id = "Campaign",
		at = Vector3.new(-40, 0, -28),
		color = Color3.fromRGB(232, 138, 62),
		label = "Campaign",
	},
	{
		id = "Limitless",
		at = Vector3.new(40, 0, -28),
		color = Color3.fromRGB(132, 112, 214),
		label = "Limitless",
	},
}

local FALLBACK_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"

local running: Handle? = nil

local function detectPreset(requested: PresetName?): PresetName
	if requested == "High" or requested == "Low" then
		return requested
	end
	local ok, quality = pcall(function()
		return settings().Rendering.QualityLevel
	end)
	if ok and quality ~= nil then
		local level = quality :: Enum.QualityLevel
		if level == Enum.QualityLevel.Level01 or level == Enum.QualityLevel.Level02 or level == Enum.QualityLevel.Level03 then
			return "Low"
		end
	end
	return "High"
end

local function makePart(name: string, size: Vector3, cf: CFrame, color: Color3, transparency: number, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = color
	part.Transparency = transparency
	part.Size = size
	part.CFrame = cf
	part.Parent = parent
	return part
end

local function addScrollTexture(part: BasePart, textureId: string, color: Color3): Texture
	local tex = Instance.new("Texture")
	tex.Name = "PortalScroll"
	tex.Face = Enum.NormalId.Front
	tex.Texture = textureId
	tex.StudsPerTileU = 6
	tex.StudsPerTileV = 8
	tex.Color3 = color
	tex.Transparency = 0.18
	tex.Parent = part
	local back = tex:Clone()
	back.Face = Enum.NormalId.Back
	back.Parent = part
	return tex
end

local function addEmitter(parent: BasePart, color: Color3, rate: number, countCap: number): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "PortalMotes"
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 0.35
	emitter.LightInfluence = 0.4
	emitter.Size = NumberSequence.new(0.18, 0.02)
	emitter.Lifetime = NumberRange.new(0.7, 1.2)
	emitter.Speed = NumberRange.new(0.4, 1.1)
	emitter.SpreadAngle = Vector2.new(18, 18)
	emitter.Rate = rate
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-20, 20)
	emitter.EmissionDirection = Enum.NormalId.Front
	emitter:SetAttribute("ParticleCap", countCap)
	emitter.Parent = parent
	return emitter
end

local function findImportedPortal(gateId: string): Instance?
	local needle = if gateId == "Campaign" then "campaign_portal" else "limitless_portal"
	for _, inst in Workspace:GetDescendants() do
		if string.find(string.lower(inst.Name), needle, 1, true) then
			return inst
		end
	end
	return nil
end

local function start(options: Options?): Handle
	if running then
		running.stop()
	end
	local opts = options or {}
	local presetName = detectPreset(opts.preset)
	local preset = PRESETS[presetName]
	local reduced = opts.reduced == true
	local folder = Instance.new("Folder")
	folder.Name = "ASCENDPortalFX"
	folder.Parent = opts.parent or Workspace

	local scrolls: { Texture } = {}
	local lights: { PointLight } = {}
	local emitters: { ParticleEmitter } = {}

	for _, gate in GATES do
		local model = Instance.new("Model")
		model.Name = "PortalFX_" .. gate.id
		model.Parent = folder
		local origin = CFrame.new(gate.at) * CFrame.new(0, 6.35, 4.8)
		local textureId = if gate.id == "Campaign"
			then (opts.campaignTexture or FALLBACK_TEXTURE)
			else (opts.limitlessTexture or FALLBACK_TEXTURE)
		local imported = findImportedPortal(gate.id)
		if imported then
			-- Mesh already has recessed rings and veils. Scroll a Texture on those parts.
			for _, inst in imported:GetDescendants() do
				if inst:IsA("BasePart") then
					inst.CanCollide = false
					inst.CanQuery = false
					inst.CanTouch = false
					if string.find(string.lower(inst.Name), "portal", 1, true) then
						table.insert(scrolls, addScrollTexture(inst, textureId, gate.color))
					end
				end
			end
			if imported:IsA("BasePart") then
				imported.CanCollide = false
			end
		else
			for index, depth in { 0.0, -0.38, -0.76 } do
				local veil = makePart(
					"Veil" .. index,
					Vector3.new(6.4 - index * 0.7, 8.8 - index * 0.8, 0.06),
					origin * CFrame.new(0, 0, depth),
					gate.color,
					preset.veilTransparency[index],
					model
				)
				table.insert(scrolls, addScrollTexture(veil, textureId, gate.color))
			end
		end
		local host = makePart("PortalLight", Vector3.new(0.3, 0.3, 0.3), origin, gate.color, 1, model)
		local light = Instance.new("PointLight")
		light.Name = "PortalPointLight"
		light.Color = gate.color
		light.Brightness = if reduced then preset.lightBrightness * 0.6 else preset.lightBrightness
		light.Range = preset.lightRange
		light.Shadows = false
		light.Parent = host
		table.insert(lights, light)
		local emitterCount = if reduced then 0 else preset.emittersPerPortal
		for i = 1, emitterCount do
			local moteHost = makePart(
				"MoteHost" .. i,
				Vector3.new(0.2, 0.2, 0.2),
				origin * CFrame.new((i - 1.5) * 1.4, -1.2, 0.1),
				gate.color,
				1,
				model
			)
			table.insert(emitters, addEmitter(moteHost, gate.color, preset.particleRate, preset.particlesPerPortal))
		end
		-- Overhead label anchor only. The readable Campaign / Limitless words live on the sign meshes.
		local labelHost = makePart(
			"LabelAnchor_" .. gate.label,
			Vector3.new(0.2, 0.2, 0.2),
			CFrame.new(gate.at + Vector3.new(0, if gate.id == "Campaign" then 16.45 else 15.85, 5.4)),
			gate.color,
			1,
			model
		)
		labelHost:SetAttribute("PortalLabel", gate.label)
	end

	local conn: RBXScriptConnection? = nil
	if not reduced then
		conn = RunService.RenderStepped:Connect(function(dt)
			local step = preset.scrollStudsPerSecond * dt
			for _, tex in scrolls do
				tex.OffsetStudsU = (tex.OffsetStudsU + step) % 6
				tex.OffsetStudsV = (tex.OffsetStudsV + step * 0.55) % 8
			end
		end)
	end

	local handle: Handle
	handle = {
		stop = function()
			if conn then
				conn:Disconnect()
				conn = nil
			end
			folder:Destroy()
			if running == handle then
				running = nil
			end
		end,
		setPreset = function(name: PresetName)
			presetName = name
			preset = PRESETS[name]
			for _, light in lights do
				light.Brightness = preset.lightBrightness
				light.Range = preset.lightRange
			end
			for _, emitter in emitters do
				emitter.Rate = preset.particleRate
			end
		end,
	}
	running = handle
	return handle
end

return table.freeze({
	start = start,
	presets = PRESETS,
})
