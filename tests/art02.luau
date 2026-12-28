--!strict
-- ART-02 palette, layout contracts, contrast and owner toggles. No Roblox instances.
local Layout = require("../src/server/Art/Layout")
local Theme = require("../src/server/Art/Theme")

local failures: { string } = {}
local count = 0
local function test(name: string, body: () -> ())
	count += 1
	local ok, err = pcall(body)
	if not ok then
		table.insert(failures, name .. "\n    " .. tostring(err))
	end
end
local function equal(actual: any, expected: any, label: string?)
	if actual ~= expected then
		error(`{label or "value"}: expected {expected}, got {actual}`, 2)
	end
end
local function near(actual: number, expected: number, eps: number, label: string)
	if math.abs(actual - expected) > eps then
		error(`{label}: expected {expected} ± {eps}, got {actual}`, 2)
	end
end

test("repo palette anchors stay exact", function()
	equal(Theme.palette.sanctuaryFloor.r, 38)
	equal(Theme.palette.sanctuaryFloor.g, 36)
	equal(Theme.palette.sanctuaryFloor.b, 42)
	equal(Theme.palette.arenaFloor.r, 72)
	equal(Theme.palette.arenaFloor.g, 69)
	equal(Theme.palette.arenaFloor.b, 76)
	equal(Theme.palette.sanctuaryGold.r, 196)
	equal(Theme.palette.tellGold.r, 235)
	equal(Theme.palette.tellGold.g, 200)
	equal(Theme.palette.tellGold.b, 110)
	equal(Theme.palette.stalkerBody.r, 45)
end)

test("tell gold on the arena floor stays at the ART-01 5.84:1 guide", function()
	local ratio = Theme.contrast(Theme.palette.tellGold, Theme.palette.arenaFloor)
	near(ratio, 5.84, 0.02, "tell contrast")
	if ratio < Theme.tellContrastFloor then
		error("tell contrast fell below 4.5:1")
	end
	local peak = Theme.contrast(Theme.palette.tellPeak, Theme.palette.arenaFloor)
	if peak < 4.5 then
		error("tell peak contrast fell below 4.5:1")
	end
end)

test("arena floor stays lighter than walls", function()
	if Theme.luminance(Theme.palette.arenaFloor) <= Theme.luminance(Theme.palette.slateDeep) then
		error("arena floor must stay lighter than wall slate")
	end
end)

test("D02/D03 mobile budgets stay at the documented caps", function()
	equal(Theme.budgets.sanctuary.baseParts, 180)
	equal(Theme.budgets.sanctuary.shadowedLights, 1)
	equal(Theme.budgets.sanctuary.unshadowedLights, 3)
	equal(Theme.budgets.sanctuary.particleEmitters, 6)
	equal(Theme.budgets.sanctuary.beamsOrTrails, 2)
	equal(Theme.budgets.sanctuary.vfxPool, 8)
	equal(Theme.budgets.arena.baseParts, 280)
	equal(Theme.budgets.arena.shadowedLights, 1)
	equal(Theme.budgets.arena.unshadowedLights, 4)
	equal(Theme.budgets.arena.particleEmitters, 12)
	equal(Theme.budgets.arena.roomEmitters, 4)
	equal(Theme.budgets.sanctuary.roomEmitters, 6)
	equal(Theme.budgets.arena.beamsOrTrails, 4)
	equal(Theme.budgets.arena.vfxPool, 16)
	equal(Theme.hitSparkSeconds < 0.25, true, "hit spark lifetime")
end)

test("tiny Stalker aura stays dimmer than tell gold and defaults PointLight off", function()
	if Theme.aura.fillTransparency < 0.9 then
		error("aura fill must stay very transparent")
	end
	if Theme.aura.outlineTransparency < 0.5 then
		error("aura outline must stay subtle")
	end
	equal(Theme.aura.usePointLight, false, "default aura PointLight")
	if Theme.luminance(Theme.palette.auraAsh) >= Theme.luminance(Theme.palette.tellGold) then
		error("aura ash must stay dimmer than tell gold")
	end
	if Theme.contrast(Theme.palette.tellGold, Theme.palette.arenaFloor) < 5.8 then
		error("tell contrast fell below 5.8:1")
	end
end)

test("owner look options toggle without changing defaults permanently", function()
	Theme.resetOptions()
	equal(Theme.getOptions().stalkerSilhouette, "chunky")
	equal(Theme.getOptions().keeperStyle, "marker")
	Theme.setOptions({ stalkerSilhouette = "lean", keeperStyle = "hooded", reducedEffects = true, mobileSafe = true })
	equal(Theme.getOptions().stalkerSilhouette, "lean")
	equal(Theme.getOptions().keeperStyle, "hooded")
	equal(Theme.getOptions().reducedEffects, true)
	equal(Theme.getOptions().mobileSafe, true)
	Theme.resetOptions()
	equal(Theme.getOptions().stalkerSilhouette, "chunky")
	equal(Theme.getOptions().keeperStyle, "marker")
end)

test("Sanctuary and Floor 1 layout contracts match the greybox", function()
	equal(Layout.sanctuary.width, 40)
	equal(Layout.sanctuary.depth, 40)
	equal(Layout.sanctuary.spawnPadOffset.x, 0)
	equal(Layout.sanctuary.spawnPadOffset.y, 0.2)
	equal(Layout.sanctuary.spawnPadOffset.z, 10)
	equal(Layout.sanctuary.spawnPadSize.x, 8)
	equal(Layout.sanctuary.keeperOffset.x, -9)
	equal(Layout.sanctuary.keeperOffset.y, 3)
	equal(Layout.sanctuary.keeperOffset.z, -8)
	equal(Layout.sanctuary.gatePostX, 4)
	equal(Layout.sanctuary.gateLintelY, 11.7)
	equal(Layout.arena.width, 80)
	equal(Layout.arena.depth, 60)
	equal(Layout.arena.pillarSize.x, 6)
	equal(Layout.arena.pillarSize.y, 4.5)
	equal(Layout.arena.pillarX, 13)
	equal(Layout.arena.southGateZ, 29.7)
	equal(Layout.arena.entranceOffset.z, 24)
	equal(Layout.standHeight, 3.5)
	equal(#Layout.arena.spawnOffsets, 5)
	equal(Layout.arena.spawnOffsets[1].x, -24)
	equal(Layout.arena.spawnOffsets[1].z, -22)
	equal(Layout.arena.spawnOffsets[2].z, -24)
	equal(Layout.arena.spawnOffsets[3].x, 24)
	equal(Layout.arena.spawnOffsets[4].x, -34)
	equal(Layout.arena.spawnOffsets[5].x, 34)
	equal(Layout.arena.spawnOffsets[5].z, -6)
end)

if #failures > 0 then
	error(`{count - #failures}/{count} passed\n` .. table.concat(failures, "\n"))
end
print(`{count} ART-02 theme tests passed`)
