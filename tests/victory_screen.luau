--!strict
local VictoryScreen = require("../src/client/UI/VictoryScreen")
local Theme = require("../src/client/UI/Slice0UITheme")
local TowerTuning = require("../src/server/Tower/Tuning") :: any
local FinishMotion = require("../src/client/Effects/FinishMotion") :: any

local function brightness(rgb: Theme.Rgb): number
	local function channel(value: number): number
		local c = value / 255
		return if c <= 0.04045 then c / 12.92 else ((c + 0.055) / 1.055) ^ 2.4
	end
	return 0.2126 * channel(rgb[1]) + 0.7152 * channel(rgb[2]) + 0.0722 * channel(rgb[3])
end

-- DisplayOrder sits above the combat HUD and cutscene, and under DefeatScreen.
assert(VictoryScreen.displayOrder() > 40)
assert(VictoryScreen.displayOrder() < 50)

assert(Theme.victoryTitle(1) == "FLOOR CLEARED")
assert(Theme.victoryFloorCaption(1) == "FLOOR 1")
assert(Theme.victoryFloorCaption(nil) == Theme.copy.floorPrefix)
assert(Theme.copy.floorClear == "Floor Cleared")
assert(Theme.copy.skip == "SKIP")

-- Reveal starts from nothing, shows the title, and settles before the return deadline.
local function victoryLook(age: number, reduced: boolean?): Theme.VictoryLook
	return Theme.victoryLook(age, reduced == true)
end
do
	local start = victoryLook(0)
	assert(start.shade == 0 and start.title == 0 and start.rewards == 0, "nothing at the first moment")
	-- The final kill is slow and dark for a moment first. The screen comes in as it ends, without a gap of full light.
	local wait = Theme.VICTORY_WAIT
	assert(victoryLook(wait).shade == 0 and victoryLook(wait).title == 0, "the final kill is not covered")
	assert(FinishMotion.sample(wait, false).slash == 0 and wait >= FinishMotion.SLOW, "it starts after the slow motion")
	for step = 0, 40 do
		local age = wait + step / 40
		assert(FinishMotion.sample(age, false).dark + victoryLook(age).shade > 0.7, "the light jumps back at " .. age)
	end
	for step = 0, 50 do
		local age = step / 50 * TowerTuning.victoryDelay
		local look = victoryLook(age)
		for _, name in ipairs({ "shade", "title", "rule", "rewards" }) do
			local value = (look :: any)[name]
			assert(value >= 0 and value <= 1, name .. " leaves 0 to 1")
		end
		assert(age < 0.7 + Theme.VICTORY_WAIT or look.title == 1, "title late at " .. age)
		assert(age < 1.1 + Theme.VICTORY_WAIT or look.rewards == 1, "spoils late at " .. age)
	end
	assert(victoryLook(Theme.VICTORY_WAIT + 0.28).titleScale > 1 and math.abs(victoryLook(Theme.VICTORY_WAIT + 1.4).titleScale - 1) < 0.02, "the title settles")
	assert(victoryLook(0.6).motes == true)
	assert(victoryLook(TowerTuning.victoryDelay).title == 1)
	assert(victoryLook(TowerTuning.victoryDelay).rewards == 1)
end

-- Reduced motion keeps the fades and drops everything that moves.
for step = 0, 40 do
	local look = victoryLook(step / 20, true)
	assert(look.titleScale == 1 and look.motes == false, "moves with reduced motion")
	assert(look.rule == 1 and look.rewards == 1, "reduced motion snaps the rule and spoils")
end
assert(victoryLook(1, true).title == 1)

-- The way out starts opaque and ends clear.
assert(Theme.victoryLift(0) == 1 and Theme.victoryLift(10) == 0)
assert(Theme.victoryLift(0.1) > Theme.victoryLift(0.2))

local function assertVictoryLayout(width: number, height: number)
	assert(
		Theme.victoryLayoutFits(width, height),
		"victory layout leaves the Result container at " .. width .. "x" .. height
	)
	local layout = Theme.victoryLayout(width, height)
	assert(layout.skip.w >= 48 and layout.skip.h >= 48, "Skip target too small at " .. width)
	assert(not Theme.rectsOverlap(layout.skip, layout.countdown), "Skip collides with the countdown at " .. width)
	assert(not Theme.rectsOverlap(layout.skip, layout.countdownText), "Skip collides with countdown copy at " .. width)
	assert(not Theme.rectsOverlap(layout.title, layout.rule), "the line crosses the title at " .. width)
	assert(
		layout.title.h * 0.78 * 0.72 * #Theme.victoryTitle(1) <= layout.title.w + 8,
		"the title does not fit at " .. width
	)
	assert(layout.rewards.y > layout.rule.y, "spoils sit below the divider at " .. width)
	assert(layout.skip.y > layout.rewards.y, "Skip sits below the spoils at " .. width)
end

assertVictoryLayout(1920, 1080)
assertVictoryLayout(1280, 720)
assertVictoryLayout(1024, 768)
assertVictoryLayout(960, 540)
assertVictoryLayout(800, 450)
assertVictoryLayout(844, 390)
assertVictoryLayout(667, 375)
assertVictoryLayout(390, 844)
assertVictoryLayout(375, 667)
assertVictoryLayout(812, 375)
assertVictoryLayout(1009, 418)
assertVictoryLayout(3440, 1440)

-- Pearl/silver triumph stays readable on obsidian, without a gold bar.
do
	local obsidian, pearl, silver, mist =
		Theme.paletteRgb.obsidian, Theme.paletteRgb.pearl, Theme.paletteRgb.silver, Theme.paletteRgb.mist
	assert(brightness(obsidian) < 0.02, "the veil is not dark")
	assert(pearl[1] > 220 and pearl[2] > 220, "triumph glow is not pearl")
	assert(silver[1] > 170 and silver[2] > 170, "rule is not silver")
	assert(mist[3] > mist[1], "mist is not a dark purple")
	assert((brightness(pearl) + 0.05) / (brightness(obsidian) + 0.05) >= 4.5, "title contrast is too low")
end

-- Mounting stays hidden. Show/hide, reduced motion, and destroy follow the public API.
local screen = VictoryScreen.new(nil)
assert(not screen.isVisible())
local mounted = screen.inspect()
assert(mounted.visible == false)
assert(mounted.destroyed == false)
assert(mounted.displayOrder == VictoryScreen.displayOrder())
assert(mounted.connections == 0)

screen.show({ floor = 1, title = Theme.copy.floorClear })
assert(screen.isVisible())
local shown = screen.inspect()
assert(shown.visible)
assert(shown.title == "FLOOR CLEARED")
assert(shown.floorLabel == "FLOOR 1")
assert(shown.reducedMotion == false)
assert(shown.animated == true)
assert(shown.destroyed == false)

screen.hide()
assert(not screen.isVisible())
local hidden = screen.inspect()
assert(hidden.visible == false)
assert(hidden.connections == 0)
assert(hidden.motes == false)

-- A second show starts a new clear and can carry a different floor.
screen.show({ floor = 2 })
assert(screen.isVisible())
assert(screen.inspect().floorLabel == "FLOOR 2")
assert(screen.inspect().title == "FLOOR CLEARED")

-- Reduced motion snaps with no motion.
screen.show({
	floor = 1,
	reducedMotion = true,
})
local reduced = screen.inspect()
assert(reduced.reducedMotion == true)
assert(reduced.animated == false)
assert(Theme.victoryLook(0, true).motes == false)
assert(Theme.victoryLook(0, true).titleScale == 1)
screen.hide()
assert(not screen.isVisible())
assert(screen.inspect().connections == 0)

-- Hide while already hidden stays clean.
screen.hide()
assert(not screen.isVisible())
assert(screen.inspect().connections == 0)

-- Destroy unbinds, hides, and ignores later show calls.
screen.show({ floor = 1 })
screen.destroy()
assert(not screen.isVisible())
local gone = screen.inspect()
assert(gone.destroyed)
assert(gone.visible == false)
assert(gone.connections == 0)
screen.show({ floor = 3 })
assert(not screen.isVisible())
screen.hide()
screen.destroy()

-- mount is the same constructor the HUD can call.
local mountedScreen = VictoryScreen.mount(nil)
assert(not mountedScreen.isVisible())
mountedScreen.show({ floor = 1 })
assert(mountedScreen.isVisible())
assert(mountedScreen.inspect().title == "FLOOR CLEARED")
mountedScreen.destroy()

-- Headless construction must not throw when Roblox Instances are missing.
assert(not Theme.hasRobloxVisuals())

print("Victory screen checks passed")
