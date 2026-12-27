--!strict
-- Staged Lighting / Atmosphere / Bloom / ColorCorrection presets.
-- Future is the PC target; ShadowMap is the mobile / reduced-effects fallback.

local Theme = require("./Theme")

export type PresetName = "Sanctuary" | "CinderLanding"

local function colorOf(rgb: Theme.Rgb): Color3
	return Color3.fromRGB(rgb.r, rgb.g, rgb.b)
end

local function ensure(className: string, name: string, parent: Instance): Instance
	local existing = parent:FindFirstChild(name)
	if existing and existing.ClassName == className then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local created = Instance.new(className)
	created.Name = name
	created.Parent = parent
	return created
end

local function applyTechnology(lighting: Lighting, mobileSafe: boolean)
	local technology = if mobileSafe then Enum.Technology.ShadowMap else Enum.Technology.Future
	local lightingAny = lighting :: any
	local ok = pcall(function()
		lightingAny.Technology = technology
	end)
	if not ok then
		pcall(function()
			lightingAny.Technology = Enum.Technology.ShadowMap
		end)
	end
end

local function apply(preset: PresetName, lighting: Lighting?)
	local options = Theme.getOptions()
	local reduced = options.reducedEffects or options.mobileSafe
	local service = lighting or game:GetService("Lighting")
	applyTechnology(service, options.mobileSafe or reduced)

	local atmosphere = ensure("Atmosphere", "AscendAtmosphere", service) :: Atmosphere
	local bloom = ensure("BloomEffect", "AscendBloom", service) :: BloomEffect
	local grade = ensure("ColorCorrectionEffect", "AscendGrade", service) :: ColorCorrectionEffect

	service.GlobalShadows = not options.mobileSafe
	grade.Contrast = 0.1
	grade.Saturation = -0.06
	grade.TintColor = Color3.fromRGB(255, 255, 255)

	if preset == "Sanctuary" then
		service.Ambient = Color3.fromRGB(52, 42, 48)
		service.OutdoorAmbient = Color3.fromRGB(58, 44, 36)
		service.Brightness = 1.55
		service.ClockTime = 17.6
		service.GeographicLatitude = 18
		service.EnvironmentDiffuseScale = 0.45
		service.EnvironmentSpecularScale = 0.22
		atmosphere.Density = 0.26
		atmosphere.Offset = 0.12
		atmosphere.Color = Color3.fromRGB(104, 78, 58)
		atmosphere.Decay = Color3.fromRGB(62, 44, 46)
		atmosphere.Glare = 0.08
		atmosphere.Haze = 1.25
		bloom.Intensity = if reduced then 0.14 else 0.32
		bloom.Size = 18
		bloom.Threshold = 1.15
		grade.TintColor = Color3.fromRGB(255, 240, 222)
	else
		service.Ambient = Color3.fromRGB(36, 34, 48)
		service.OutdoorAmbient = Color3.fromRGB(24, 28, 40)
		service.Brightness = 1.22
		service.ClockTime = 0.15
		service.GeographicLatitude = 0
		service.EnvironmentDiffuseScale = 0.28
		service.EnvironmentSpecularScale = 0.16
		atmosphere.Density = 0.2
		atmosphere.Offset = 0.04
		atmosphere.Color = Color3.fromRGB(42, 40, 58)
		atmosphere.Decay = colorOf(Theme.palette.violetDeep)
		atmosphere.Glare = 0
		atmosphere.Haze = 0.95
		bloom.Intensity = if reduced then 0.07 else 0.18
		bloom.Size = 12
		bloom.Threshold = 1.35
	end

	if reduced then
		bloom.Enabled = options.reducedEffects == false
		atmosphere.Density *= 0.7
	else
		bloom.Enabled = true
	end
end

local function applySanctuary(lighting: Lighting?)
	apply("Sanctuary", lighting)
end

local function applyArena(lighting: Lighting?)
	apply("CinderLanding", lighting)
end

return table.freeze({
	apply = apply,
	applySanctuary = applySanctuary,
	applyArena = applyArena,
})
