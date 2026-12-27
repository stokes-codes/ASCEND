--!strict
-- Staged client presentation. Not registered in Bootstrap; U01 owns client boot.
-- Per-player lighting and reduced-effects belong here once U01 registers the module.
-- Theme.reducedEffects on the server is prototype-only shared state, not a shipped toggle.

local function applyLocalOptions(reducedEffects: boolean, mobileSafe: boolean)
	local lighting = game:GetService("Lighting")
	if mobileSafe then
		pcall(function()
			(lighting :: any).Technology = Enum.Technology.ShadowMap
		end)
		lighting.GlobalShadows = false
	end
	local bloom = lighting:FindFirstChild("AscendBloom")
	if bloom and bloom:IsA("BloomEffect") and reducedEffects then
		bloom.Intensity = math.min(bloom.Intensity, 0.1)
	end
end

local function applyLocalPreset(preset: "Sanctuary" | "CinderLanding")
	local lighting = game:GetService("Lighting")
	if preset == "Sanctuary" then
		lighting.ClockTime = 17.6
		lighting.Brightness = 1.55
	else
		lighting.ClockTime = 0.15
		lighting.Brightness = 1.22
	end
end

return table.freeze({
	applyLocalOptions = applyLocalOptions,
	applyLocalPreset = applyLocalPreset,
})
