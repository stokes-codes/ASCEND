--!strict
local CutsceneOverlay = require("../src/client/UI/CutsceneOverlay")
local Theme = require("../src/client/UI/Slice0UITheme")

local function brightness(rgb: Theme.Rgb): number
	local function channel(value: number): number
		local c = value / 255
		return if c <= 0.04045 then c / 12.92 else ((c + 0.055) / 1.055) ^ 2.4
	end
	return 0.2126 * channel(rgb[1]) + 0.7152 * channel(rgb[2]) + 0.0722 * channel(rgb[3])
end

-- DisplayOrder sits above the combat HUD and under DefeatScreen.
assert(CutsceneOverlay.displayOrder() > 0)
assert(CutsceneOverlay.displayOrder() < 50)
assert(CutsceneOverlay.displayOrder() < 100)

-- Skip chrome is unmistakably red, with a light border and a 48px touch target.
local style = CutsceneOverlay.skipStyle()
assert(style.fill[1] > style.fill[2] and style.fill[1] > style.fill[3], "skip fill is not red")
assert(style.fillDeep[1] > style.fillDeep[2] and style.fillDeep[1] > style.fillDeep[3], "skip deep fill is not red")
assert(style.hover[1] > style.hover[2] and style.hover[1] > style.hover[3], "skip hover is not red")
assert(style.stroke[1] > 180 and style.stroke[2] > 180 and style.stroke[3] > 180, "skip border is not light")
assert(style.anchorX == 1 and style.anchorY == 1)
assert(style.minWidth >= 48 and style.minHeight >= 48)
local skipMinW, skipMinH = CutsceneOverlay.skipMinSize()
assert(skipMinW >= 48 and skipMinH >= 48)
assert(brightness(style.text) > brightness(style.fill), "skip label contrast is too low")
assert(CutsceneOverlay.copy.skip == "SKIP  >>")
assert(string.find(CutsceneOverlay.copy.skip, "SKIP", 1, true) ~= nil)
assert(string.find(CutsceneOverlay.copy.skip, ">>", 1, true) ~= nil)

-- Keyboard skip is Return only. Space (Jump) and ButtonB (Dodge) must not skip.
-- ButtonA reaches Skip through Activated when the button is focused.
assert(CutsceneOverlay.isSkipInput("Return", "Keyboard"))
assert(CutsceneOverlay.isSkipInput("Return", nil))
assert(not CutsceneOverlay.isSkipInput("Space", "Keyboard"))
assert(not CutsceneOverlay.isSkipInput("Space", nil))
assert(not CutsceneOverlay.isSkipInput("ButtonB", "Gamepad1"))
assert(not CutsceneOverlay.isSkipInput("ButtonA", "Gamepad1"))
assert(not CutsceneOverlay.isSkipInput("E", "Keyboard"))
assert(not CutsceneOverlay.isSkipInput(nil, nil))

assert(CutsceneOverlay.formatTitle("  THE KEEPER  ") == "THE KEEPER")
assert(CutsceneOverlay.formatTitle(nil) == "")
assert(CutsceneOverlay.formatSubtitle("The tower remembers.", "Keeper") == "Keeper  ·  The tower remembers.")
assert(CutsceneOverlay.formatSubtitle("A quiet hall.", nil) == "A quiet hall.")
assert(CutsceneOverlay.formatSubtitle("", "Keeper") == "")
assert(CutsceneOverlay.formatSubtitle(nil, "Keeper") == "")

assert(CutsceneOverlay.letterboxDuration(true) == 0)
assert(CutsceneOverlay.letterboxDuration(false) > 0)
assert(CutsceneOverlay.safePad(1280, 720) >= 16)
assert(CutsceneOverlay.safePad(844, 390) >= 20)
assert(CutsceneOverlay.safePad(1280, 720, 0, 24) >= 32)

local function assertOverlayLayout(width: number, height: number, insetRight: number?, insetBottom: number?)
	local layout = CutsceneOverlay.layout(width, height, insetRight, insetBottom)
	assert(CutsceneOverlay.layoutFits(width, height, insetRight, insetBottom), "overlay leaves the viewport at " .. width)
	assert(layout.skip.w >= 48 and layout.skip.h >= 48, "skip target too small at " .. width)
	assert(layout.skip.x > width * 0.5, "skip stays on the right at " .. width)
	assert(layout.skip.y > height * 0.5, "skip stays on the bottom at " .. width)
	assert(math.abs((layout.skip.x + layout.skip.w) - (width - layout.pad)) < 0.51, "skip is not pinned to the right pad")
	assert(math.abs((layout.skip.y + layout.skip.h) - (height - layout.pad)) < 0.51, "skip is not pinned to the bottom pad")
	assert(layout.skip.x + layout.skip.w <= width - layout.pad + 0.5, "skip clips the right edge")
	assert(layout.skip.y + layout.skip.h <= height - layout.pad + 0.5, "skip clips the bottom edge")
	assert(not Theme.rectsOverlap(layout.skip, layout.subtitle), "subtitle collides with Skip at " .. width)
	assert(not Theme.rectsOverlap(layout.skip, layout.title), "title collides with Skip at " .. width)
	assert(layout.topBar.y == 0 and layout.topBar.w == width, "top letterbox missing")
	assert(layout.bottomBar.y + layout.bottomBar.h == height, "bottom letterbox missing")
	local shownTop = height + CutsceneOverlay.bottomOffset(true, layout.bottomBar.h) - layout.bottomBar.h
	local hiddenTop = height + CutsceneOverlay.bottomOffset(false, layout.bottomBar.h) - layout.bottomBar.h
	assert(shownTop == layout.bottomBar.y and hiddenTop == height)
	assert(layout.subtitle.y >= shownTop and layout.subtitle.y + layout.subtitle.h <= height)
	assert(layout.subtitle.y > height * 0.55, "subtitle stays on the bottom band")
	assert(layout.title.y < height * 0.3, "title stays on the top band")
end

assertOverlayLayout(1920, 1080)
assertOverlayLayout(1280, 720)
assertOverlayLayout(1024, 768)
assertOverlayLayout(960, 540)
assertOverlayLayout(844, 390)
assertOverlayLayout(667, 375)
assertOverlayLayout(390, 844)
assertOverlayLayout(800, 450, 0, 20)
assertOverlayLayout(1280, 720, 12, 18)

assert(CutsceneOverlay.revealDuration(0, false) == 0)
assert(CutsceneOverlay.revealDuration(45, true) == 0)
assert(CutsceneOverlay.revealDuration(10, false) < CutsceneOverlay.revealDuration(30, false))
assert(CutsceneOverlay.revealDuration(200, false) <= 0.8)
for w = 320, 1440, 16 do
	for h = 320, 960, 16 do
		local l = CutsceneOverlay.layout(w, h, 0, 24)
		assert(CutsceneOverlay.layoutFits(w, h, 0, 24))
		assert(l.subtitle.w >= 240 and l.subtitle.h >= 44)
		assert(l.subtitle.y >= l.bottomBar.y + 24)
		assert(l.subtitle.y + l.subtitle.h <= h - 24)
	end
end

-- Mounting stays hidden. Show/hide, title, and subtitle follow the public API.
local overlay = CutsceneOverlay.new(nil)
assert(not overlay.isVisible())
local mounted = overlay.inspect()
assert(mounted.visible == false)
assert(mounted.destroyed == false)
assert(mounted.displayOrder == CutsceneOverlay.displayOrder())
assert(mounted.skipAnchorX == 1 and mounted.skipAnchorY == 1)
assert(mounted.skipLabel == "SKIP  >>")
assert(mounted.inputBound == false)

overlay.show({
	title = "FLOOR 25 · CINDERLOCK",
	subtitle = "The lock still burns.",
	speaker = "Keeper",
})
assert(overlay.isVisible())
local shown = overlay.inspect()
assert(shown.visible)
assert(shown.title == "FLOOR 25 · CINDERLOCK")
assert(shown.subtitle == "The lock still burns.")
assert(shown.speaker == "Keeper")
assert(shown.skipConsumed == false)
assert(shown.reducedMotion == false)
assert(shown.animated == true)

overlay.setSubtitle("Hold the line.", "Cinderlock")
local updated = overlay.inspect()
assert(updated.subtitle == "Hold the line.")
assert(updated.speaker == "Cinderlock")
assert(updated.title == "FLOOR 25 · CINDERLOCK")
overlay.setSubtitle("", nil)
assert(overlay.inspect().subtitle == "")
local empty = overlay.inspect().layout
assert(empty.bottomBar.h == empty.topBar.h)
overlay.setSubtitle("Stay close.", "Keeper")
local talking = overlay.inspect().layout
assert(talking.bottomBar.h >= talking.subtitle.h + 24)
overlay.setSubtitle("", nil)
assert(CutsceneOverlay.formatSubtitle(overlay.inspect().subtitle, overlay.inspect().speaker) == "")

overlay.hide()
assert(not overlay.isVisible())
assert(overlay.inspect().inputBound == false)

-- A second show starts a new cutscene and can carry a different title.
overlay.show({ title = "THE KEEPER" })
assert(overlay.isVisible())
assert(overlay.inspect().title == "THE KEEPER")
assert(overlay.inspect().subtitle == "")

-- Rapid skip activations fire onSkip once per cutscene.
local fires = 0
overlay.show({
	title = "FLOOR 1",
	onSkip = function()
		fires += 1
	end,
})
overlay.requestSkip()
overlay.requestSkip()
overlay.requestSkip()
assert(fires == 1, "spam skip must fire once")
assert(overlay.inspect().skipConsumed)
overlay.hide()
overlay.show({
	onSkip = function()
		fires += 1
	end,
})
overlay.requestSkip()
overlay.requestSkip()
assert(fires == 2, "a new cutscene may skip once more")

-- Skip while hidden does nothing.
overlay.hide()
overlay.requestSkip()
assert(fires == 2)

-- Space and ButtonB must not trigger skip. Return and Activated (requestSkip) do, once.
local gated = 0
overlay.show({
	title = "FLOOR 1",
	onSkip = function()
		gated += 1
	end,
})
if CutsceneOverlay.isSkipInput("Space", "Keyboard") then
	overlay.requestSkip()
end
if CutsceneOverlay.isSkipInput("ButtonB", "Gamepad1") then
	overlay.requestSkip()
end
assert(gated == 0, "Space and ButtonB must not skip")
assert(overlay.inspect().skipConsumed == false)
if CutsceneOverlay.isSkipInput("Return", "Keyboard") then
	overlay.requestSkip()
end
overlay.requestSkip() -- Activated / second confirm
assert(gated == 1, "Return and Activated must skip once")
assert(overlay.inspect().skipConsumed)
overlay.hide()

-- An erroring onSkip must not crash requestSkip or later hide/destroy cleanup.
local errorOverlay = CutsceneOverlay.new(nil)
errorOverlay.show({
	title = "THE KEEPER",
	onSkip = function()
		error("onSkip boom")
	end,
})
local skipOk = pcall(function()
	errorOverlay.requestSkip()
end)
assert(skipOk, "erroring onSkip must not throw from requestSkip")
assert(errorOverlay.inspect().skipConsumed)
errorOverlay.hide()
assert(not errorOverlay.isVisible())
assert(errorOverlay.inspect().inputBound == false)
errorOverlay.destroy()
assert(errorOverlay.inspect().destroyed)
assert(errorOverlay.inspect().inputBound == false)

-- Reduced motion snaps letterbox motion instead of tweening.
overlay.show({
	title = "THE KEEPER",
	reducedMotion = true,
})
local reduced = overlay.inspect()
assert(reduced.reducedMotion == true)
assert(reduced.animated == false)
assert(CutsceneOverlay.letterboxDuration(reduced.reducedMotion) == 0)
overlay.hide()
assert(not overlay.isVisible())

-- Destroy unbinds, hides, and ignores later show/skip calls.
overlay.show({
	title = "FLOOR 1",
	onSkip = function()
		fires += 1
	end,
})
overlay.destroy()
assert(not overlay.isVisible())
local gone = overlay.inspect()
assert(gone.destroyed)
assert(gone.visible == false)
assert(gone.inputBound == false)
overlay.show({ title = "SHOULD NOT SHOW" })
assert(not overlay.isVisible())
overlay.requestSkip()
assert(fires == 2)
overlay.setSubtitle("nope", "Keeper")
overlay.hide()
overlay.destroy()

-- mount is the same constructor G01 can call.
local mountedOverlay = CutsceneOverlay.mount(nil)
assert(not mountedOverlay.isVisible())
mountedOverlay.show({ title = "SANCTUARY" })
assert(mountedOverlay.isVisible())
assert(mountedOverlay.inspect().title == "SANCTUARY")
mountedOverlay.destroy()

-- Headless construction must not throw when Roblox Instances are missing.
assert(not Theme.hasRobloxVisuals())

print("Cutscene overlay checks passed")
