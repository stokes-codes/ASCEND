--!strict
-- Staged client presentation. Not registered in Bootstrap; U01 owns client boot.
-- Applies reduced-effects / mobile-safe lighting locally and keeps a client VFX pool ready.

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

return table.freeze({
	applyLocalOptions = applyLocalOptions,
})
