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
	grade.Contrast = 0.08
	grade.Saturation = -0.05
	grade.TintColor = Color3.fromRGB(255, 255, 255)

	if preset == "Sanctuary" then
		service.Ambient = colorOf(Theme.palette.violetDeep)
		service.OutdoorAmbient = Color3.fromRGB(48, 40, 36)
		service.Brightness = 1.4
		service.ClockTime = 17.4
		service.GeographicLatitude = 20
		service.EnvironmentDiffuseScale = 0.4
		service.EnvironmentSpecularScale = 0.2
		atmosphere.Density = 0.22
		atmosphere.Offset = 0.1
		atmosphere.Color = Color3.fromRGB(92, 74, 62)
		atmosphere.Decay = Color3.fromRGB(58, 42, 48)
		atmosphere.Glare = 0.05
		atmosphere.Haze = 1.1
		bloom.Intensity = if reduced then 0.15 else 0.35
		bloom.Size = 18
		bloom.Threshold = 1.1
		grade.TintColor = Color3.fromRGB(255, 244, 230)
	else
		service.Ambient = colorOf(Theme.palette.violetDeep)
		service.OutdoorAmbient = Color3.fromRGB(28, 30, 42)
		service.Brightness = 1.15
		service.ClockTime = 0.2
		service.GeographicLatitude = 0
		service.EnvironmentDiffuseScale = 0.25
		service.EnvironmentSpecularScale = 0.15
		atmosphere.Density = 0.18
		atmosphere.Offset = 0.05
		atmosphere.Color = Color3.fromRGB(46, 42, 62)
		atmosphere.Decay = colorOf(Theme.palette.violetDeep)
		atmosphere.Glare = 0
		atmosphere.Haze = 0.8
		bloom.Intensity = if reduced then 0.08 else 0.22
		bloom.Size = 14
		bloom.Threshold = 1.25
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
