--!strict
-- Dark-fantasy presentation helpers for Slice 0 UI.
-- Pure copy, palette, and motion math stay engine-free so CLI tests can require this module.
-- Roblox visual constructors are guarded and no-op when Instance/Color3/TweenService are missing.

local Theme = {}

export type Rgb = { number }

local PALETTE_RGB = table.freeze({
	obsidian = table.freeze({ 10, 9, 12 }),
	charcoal = table.freeze({ 22, 20, 24 }),
	slate = table.freeze({ 36, 33, 40 }),
	panel = table.freeze({ 18, 16, 20 }),
	panelRaised = table.freeze({ 32, 28, 36 }),
	gold = table.freeze({ 206, 168, 78 }),
	ember = table.freeze({ 232, 122, 48 }),
	parchment = table.freeze({ 238, 232, 220 }),
	ivory = table.freeze({ 246, 240, 228 }),
	muted = table.freeze({ 156, 152, 160 }),
	crimson = table.freeze({ 168, 36, 44 }),
	crimsonDeep = table.freeze({ 92, 18, 26 }),
	crimsonSheen = table.freeze({ 214, 86, 88 }),
	sapphire = table.freeze({ 46, 92, 172 }),
	sapphireDeep = table.freeze({ 20, 44, 92 }),
	sapphireSheen = table.freeze({ 96, 150, 214 }),
	xp = table.freeze({ 214, 216, 220 }),
	xpDeep = table.freeze({ 148, 152, 160 }),
	xpSheen = table.freeze({ 246, 246, 248 }),
	purple = table.freeze({ 135, 92, 170 }),
	locked = table.freeze({ 86, 80, 96 }),
	stroke = table.freeze({ 196, 200, 208 }),
	shadow = table.freeze({ 8, 6, 10 }),
	silver = table.freeze({ 186, 190, 198 }),
	silverDeep = table.freeze({ 92, 96, 108 }),
	inset = table.freeze({ 12, 11, 14 }),
	bevel = table.freeze({ 210, 214, 220 }),
	-- Defeat-screen tokens stay intact for DefeatScreen.luau.
	void = table.freeze({ 12, 6, 20 }),
	violetDeep = table.freeze({ 38, 15, 68 }),
	violet = table.freeze({ 168, 112, 232 }),
	lilac = table.freeze({ 218, 194, 248 }),
	mist = table.freeze({ 26, 18, 32 }),
	plum = table.freeze({ 36, 24, 44 }),
	pearl = table.freeze({ 236, 234, 228 }),
	edge = table.freeze({ 214, 216, 222 }),
	recess = table.freeze({ 6, 5, 8 }),
})

Theme.paletteRgb = PALETTE_RGB

Theme.copy = table.freeze({
	awakening = "The Sanctuary stirs...",
	chooseFlame = "Choose Flame",
	chooseStarter = "Choose a starter power",
	flameSelected = "Flame bound",
	starter = "Starter",
	enterTower = "Enter the tower",
	sanctuary = "Sanctuary",
	floorClear = "Floor Cleared",
	fallen = "You fell",
	conquest = "Conquest",
	returning = "Returning to Sanctuary...",
	waitingDeadline = "The tower opens the way",
	gateOpen = "The way up is open",
	rewardsSettling = "Spoils settling...",
	levelUp = "Level up",
	locked = "Locked",
	flameTitle = "Flame",
	flameBody = "Area damage. Sweep and burn.",
	lightningTitle = "Lightning",
	lightningBody = "A later climb unlocks this path.",
	frostTitle = "Frost",
	frostBody = "A later climb unlocks this path.",
	enemies = "Foes",
	skip = "SKIP",
	shop = "Shop",
	menu = "Menu",
	play = "Play",
	floorPrefix = "FLOOR",
	coins = "Coins",
	level = "LEVEL",
	buyCoinsTitle = "Buy Coins",
	previewOnly = "Preview only. Purchases stay server-owned and are not wired.",
})

-- Not frozen: SettingsController writes the keys the player chose in here, and every hint reads them from here.
Theme.keybinds = {
	Basic = "LMB",
	Dodge = "Shift",
	Parry = "F",
	Block = "Q",
	Skill1 = "E",
	Skill2 = "R",
	Skill3 = "T",
	Ultimate = "G",
} :: { [string]: string }

Theme.controllerKeybinds = table.freeze({
	Basic = "R2",
	Dodge = "B",
	Parry = "X",
	Block = "L1",
	Skill1 = "Y",
	Skill2 = "R1",
	Skill3 = "L2",
	Ultimate = "D-UP",
} :: { [string]: string })

Theme.actionNames = table.freeze({
	Basic = "BASIC",
	Dodge = "DODGE",
	Parry = "PARRY",
	Block = "BLOCK",
	Skill1 = "SWEEP",
	Skill2 = "SKILL 2",
	Skill3 = "SKILL 3",
	Ultimate = "ULTIMATE",
} :: { [string]: string })

Theme.actionGlyphs = table.freeze({
	Basic = "*",
	Dodge = ">",
	Parry = "O",
	Block = "#",
	Skill1 = "+",
} :: { [string]: string })

Theme.actionIconKinds = table.freeze({
	Basic = "sword",
	Dodge = "dash",
	Parry = "ring",
	Block = "shield",
	Skill1 = "cross",
	Skill2 = "lane",
	Skill3 = "burst",
	Ultimate = "crown",
} :: { [string]: string })

Theme.powerGlyphs = table.freeze({
	Flame = "*",
	Lightning = "/",
	Frost = "+",
} :: { [string]: string })

local DEVELOPER_STRINGS = table.freeze({
	"Enter tower  |  StartRun Solo",
	"Snapshot ready",
	"Waiting for snapshot",
	"READY",
	"No active tell",
})

function Theme.developerFacingStrings(): { string }
	return DEVELOPER_STRINGS
end

function Theme.isDeveloperFacingCopy(text: string): boolean
	for _, banned in ipairs(DEVELOPER_STRINGS) do
		if text == banned then
			return true
		end
	end
	return false
end

function Theme.fillRatio(current: number, maximum: number): number
	if type(current) ~= "number" or type(maximum) ~= "number" then
		return 0
	end
	if current ~= current or maximum ~= maximum or maximum <= 0 then
		return 0
	end
	return math.clamp(current / maximum, 0, 1)
end

function Theme.cooldownSweep(remaining: number, peakRemaining: number): number
	if type(remaining) ~= "number" or type(peakRemaining) ~= "number" then
		return 0
	end
	if remaining ~= remaining or peakRemaining ~= peakRemaining or peakRemaining <= 0 then
		return 0
	end
	return math.clamp(remaining / peakRemaining, 0, 1)
end

function Theme.lerpNumber(fromValue: number, toValue: number, alpha: number): number
	if type(fromValue) ~= "number" or type(toValue) ~= "number" or type(alpha) ~= "number" then
		return 0
	end
	local t = math.clamp(alpha, 0, 1)
	return fromValue + (toValue - fromValue) * t
end

function Theme.countUpValue(fromValue: number, toValue: number, elapsed: number, duration: number): number
	if duration <= 0 then
		return toValue
	end
	return Theme.lerpNumber(fromValue, toValue, elapsed / duration)
end

function Theme.vitalsTopOffset(height: number?): number
	-- Kept for older layout callers. Combat HP now sits on the bottom-left band.
	if type(height) == "number" and height == height and height > 0 then
		return math.max(8, math.floor(height * 0.02))
	end
	return 16
end

export type LayoutRect = {
	x: number,
	y: number,
	w: number,
	h: number,
}

function Theme.playfieldRect(width: number, height: number): LayoutRect
	local viewW = if type(width) == "number" and width > 0 then width else 1280
	local viewH = if type(height) == "number" and height > 0 then height else 720
	return {
		x = viewW * 0.15,
		y = viewH * 0.15,
		w = viewW * 0.70,
		h = viewH * 0.70,
	}
end

function Theme.floorLabel(floor: number?): string
	if type(floor) ~= "number" or floor ~= floor then
		return Theme.copy.sanctuary
	end
	return Theme.copy.floorPrefix .. " " .. tostring(math.max(1, math.floor(floor)))
end

function Theme.floorChipText(floor: number?): string
	local label = Theme.floorLabel(floor)
	local spaced = ""
	for index = 1, #label do
		if index > 1 then
			spaced ..= " "
		end
		spaced ..= string.sub(label, index, index)
	end
	return spaced
end

function Theme.vitalReadout(current: number, maximum: number): string
	local function whole(value: number): string
		if type(value) ~= "number" or value ~= value then
			return "0"
		end
		return tostring(math.max(0, math.floor(value + 0.5)))
	end
	return whole(current) .. " / " .. whole(maximum)
end

function Theme.rectInside(rect: LayoutRect, width: number, height: number): boolean
	return rect.x >= 0
		and rect.y >= 0
		and rect.w > 0
		and rect.h > 0
		and rect.x + rect.w <= width + 0.5
		and rect.y + rect.h <= height + 0.5
end

function Theme.rectsOverlap(a: LayoutRect, b: LayoutRect): boolean
	return a.x < b.x + b.w and a.x + a.w > b.x and a.y < b.y + b.h and a.y + a.h > b.y
end

-- `hudLayout` as it is drawn in the Sanctuary: with the limits of the two boxes from Slice0UI and the size the player chose.
-- The Gold box grows from the upper right corner, the bars from the lower left.
function Theme.sanctuaryHud(width: number, height: number, scale: number): { [string]: LayoutRect }
	local hud = Theme.hudLayout(width, height)
	local gold, bars = hud.progress, hud.vitals
	local goldW, goldH = math.clamp(gold.w, 132, 260) * scale, math.clamp(gold.h, 44, 80) * scale
	local barsW, barsH = math.clamp(bars.w, 148, 340) * scale, math.clamp(bars.h, 44, 72) * scale
	hud.progress = { x = gold.x + gold.w - goldW, y = gold.y, w = goldW, h = goldH }
	hud.vitals = { x = bars.x, y = bars.y + bars.h - barsH, w = barsW, h = barsH }
	return hud
end

-- Where the two rows of buttons and the health bar really are in a fight, after the size the player chose (`scale`).
-- A row holds buttons of 58 (or 50) with gaps of 8, all times the `scale` in the answer.
function Theme.fightRows(
	width: number,
	height: number,
	scale: number
): { scale: number, actions: LayoutRect, skills: LayoutRect, vitals: LayoutRect }
	local hud = Theme.hudLayout(width, height)
	local margin = hud.vitals.x
	local full, later = 5 * 58 + 4 * 8, 3 * 50 + 2 * 8
	-- The limits of the bar itself, from Slice0UI.
	local vitalsW, vitalsH = math.clamp(hud.vitals.w, 148, 340) * scale, math.clamp(hud.vitals.h, 44, 72) * scale
	local bottom = height - margin
	if height > width or width < 560 then
		-- One over the other: the row, the health bar, the later skills.
		local k = math.min(scale, (width - margin * 2) / full)
		local actionsY = bottom - 58 * k
		local vitalsY = actionsY - 6 - vitalsH
		return {
			scale = k,
			actions = { x = (width - full * k) / 2, y = actionsY, w = full * k, h = 58 * k },
			vitals = { x = margin, y = vitalsY, w = vitalsW, h = vitalsH },
			skills = { x = (width - later * k) / 2, y = vitalsY - 6 - 50 * k, w = later * k, h = 50 * k },
		}
	end
	-- Side by side. The row stays in the middle unless the health bar needs the room.
	local left, right = margin + vitalsW + 8, width - margin - hud.menu.w
	local k = math.min(scale, (right - left) / full)
	local x = math.max(left, (width - full * k) / 2)
	local actionsY = bottom - 58 * k
	return {
		scale = k,
		actions = { x = x, y = actionsY, w = full * k, h = 58 * k },
		vitals = { x = margin, y = bottom - vitalsH, w = vitalsW, h = vitalsH },
		skills = { x = x + (full - later) * k / 2, y = actionsY - 6 - 50 * k, w = later * k, h = 50 * k },
	}
end

-- The boss bar under the floor's name, and where a short message goes while it is there.
local BOSS_BAR_HEIGHT, BOSS_GAP = 24, 4
-- Floor, boss and messages do not scale. Reserve the largest Settings size
-- so their positions stay stable when the player changes the HUD.
local MAX_HUD_SCALE = 1.15

-- TutorialController can use this inset-relative offset when the view resizes.
-- Even the smallest Gold panel is 44 pixels high before HUD scaling.
function Theme.tutorialTop(height: number): number
	return math.max(height * 0.165, math.ceil(44 * MAX_HUD_SCALE) + 2)
end

function Theme.bossRows(width: number, height: number): { boss: LayoutRect, message: LayoutRect }
	local hud = Theme.sanctuaryHud(width, height, MAX_HUD_SCALE)
	local top = math.max(hud.enemies.y, hud.floor.y + hud.floor.h + 3)
	if hud.enemies.x + hud.enemies.w + BOSS_GAP > hud.progress.x then
		top = math.max(top, math.ceil(hud.progress.y + hud.progress.h) + BOSS_GAP)
	end
	local message = hud.reject
	return {
		boss = { x = hud.enemies.x, y = top, w = hud.enemies.w, h = BOSS_BAR_HEIGHT },
		message = { x = message.x, y = math.max(message.y, top + BOSS_BAR_HEIGHT + BOSS_GAP), w = message.w, h = message.h },
	}
end

function Theme.hudLayout(width: number, height: number): { [string]: LayoutRect }
	local viewW = if type(width) == "number" and width > 0 then width else 1280
	local viewH = if type(height) == "number" and height > 0 then height else 720
	local margin = math.max(8, math.floor(math.min(viewW, viewH) * 0.02))
	local compact = viewH < 500 or viewW < 960
	local topBand = viewH * 0.15
	local bottomBandTop = viewH * 0.85

	local progressW = math.min(if compact then 196 else 248, math.floor(viewW * 0.34))
	local progressH = if compact then 50 else 76
	if margin + progressH > topBand then
		progressH = math.max(40, math.floor(topBand - margin))
	end
	local progressX = viewW - margin - progressW
	-- TutorialController starts the first-floor card at 16.5% of the inset view.
	local tipsTop = math.floor(viewH * 0.165)
	local tallGold = math.ceil(math.max(44, progressH) * MAX_HUD_SCALE)
	local progressY = math.clamp(tipsTop - tallGold - 2, 0, margin)
	local textRight = progressX + progressW - math.ceil(math.max(progressW, 132) * MAX_HUD_SCALE) - 4

	local floorW = if compact then 128 else 156
	local floorH = if tipsTop < 50 then 18 elseif compact then 22 else 28
	local floorX = math.max(0, math.min(math.floor((viewW - floorW) / 2), textRight - floorW))
	local rejectH = if compact then 22 else 28
	local floorY = math.clamp(tipsTop - floorH - rejectH - 6, 0, margin)

	local rejectW = math.min(if compact then 200 else 240, math.max(144, math.floor(viewW * 0.28)))
	local rejectX = math.max(0, math.min(math.floor((viewW - rejectW) / 2), textRight - rejectW))
	local rejectY = floorY + floorH + (if tipsTop < 50 then 2 else 4)

	local vitalsW = math.min(if compact then 228 else 332, math.floor(viewW * 0.36))
	local vitalsH = if compact then 48 else 68
	local menuW = if compact then 96 else 120
	local menuH = 48
	local slot = if compact then 48 else 58
	local gap = if compact then 6 else 8
	local actionsW = slot * 5 + gap * 4
	local actionsH = slot
	local bottomH = math.max(vitalsH, actionsH, menuH)
	local bottomY = viewH - margin - bottomH
	if bottomY < bottomBandTop then
		bottomY = math.floor(bottomBandTop)
		bottomH = math.max(44, viewH - margin - bottomY)
		vitalsH = math.min(vitalsH, bottomH)
		actionsH = math.min(actionsH, bottomH)
		slot = math.min(slot, actionsH)
		actionsW = slot * 5 + gap * 4
	end

	local vitalsX = margin
	local vitalsY = viewH - margin - vitalsH
	local actionsX = math.floor((viewW - actionsW) / 2)
	local actionsY = viewH - margin - actionsH
	local menuX = viewW - margin - menuW
	local menuY = viewH - margin - menuH
	if vitalsY < bottomBandTop then
		vitalsY = math.ceil(bottomBandTop)
		vitalsH = math.max(40, viewH - margin - vitalsY)
	end
	if actionsY < bottomBandTop then
		actionsY = math.ceil(bottomBandTop)
		actionsH = math.max(40, viewH - margin - actionsY)
	end
	if menuY < bottomBandTop then
		menuY = math.min(viewH - menuH, math.ceil(bottomBandTop))
	end

	if viewH > viewW or viewW < 560 then
		-- Portrait stacks the ability row above HP and the menu chip so the
		-- three bottom widgets stay disjoint and inside the lower band.
		actionsW = math.min(actionsW, viewW - margin * 2)
		slot = math.max(40, math.floor((actionsW - gap * 4) / 5))
		actionsW = slot * 5 + gap * 4
		actionsH = slot
		actionsX = math.floor((viewW - actionsW) / 2)
		actionsY = viewH - margin - actionsH
		vitalsW = math.min(vitalsW, math.floor(viewW * 0.52))
		vitalsX = margin
		vitalsY = actionsY - 6 - vitalsH
		menuX = viewW - margin - menuW
		menuY = vitalsY + math.max(0, math.floor((vitalsH - menuH) / 2))
		if vitalsY < bottomBandTop then
			vitalsY = math.floor(bottomBandTop)
			menuY = vitalsY
		end
	else
		if vitalsX + vitalsW + 8 > actionsX then
			vitalsW = math.max(148, actionsX - 8 - vitalsX)
		end
		if actionsX + actionsW + 8 > menuX then
			local available = menuX - 8 - actionsX
			if available > 0 then
				actionsW = available
				slot = math.max(40, math.floor((actionsW - gap * 4) / 5))
				actionsW = slot * 5 + gap * 4
				actionsH = slot
				actionsX = math.floor((viewW - actionsW) / 2)
				actionsY = viewH - margin - actionsH
			end
		end
	end

	local runW = floorW
	local runH = floorH
	local bossW = math.min(if compact then 240 else 360, math.floor(viewW * 0.42))
	local bossH = if compact then 28 else 36
	local bossY = floorY + floorH + 4
	if bossY + bossH > topBand then
		bossY = math.max(margin, math.floor(topBand - bossH))
	end

	local topReserve = math.max(progressY + progressH, floorY + floorH, rejectY + rejectH) + margin
	local bottomReserve = viewH - math.min(vitalsY, actionsY, menuY) + margin
	local sanctW = math.min(math.floor(viewW * 0.88), 640)
	local sanctTop = topReserve
	-- If the floor chip consumes the left corner, allow GearLayout.entry
	-- to place Shop below it and Settings below the Gold panel on tall phones.
	if floorX < margin + 112 then
		sanctTop = math.max(sanctTop, floorY + floorH + 6 + 44 + 4)
		if viewH >= 480 then
			sanctTop = math.max(sanctTop, progressY + tallGold + 8 + 44 + 4)
		end
	end
	local sanctBottom = viewH - bottomReserve
	local availableH = math.max(160, sanctBottom - sanctTop)
	local sanctH = math.min(if compact then 280 else 360, availableH)
	sanctH = math.max(math.min(200, availableH), sanctH)
	if sanctH > availableH then
		sanctH = availableH
	end
	local sanctY = sanctTop + math.max(0, math.floor((availableH - sanctH) / 2))

	local shopW = math.min(math.floor(viewW * 0.92), if compact then 760 else 820)
	local shopH = math.min(if compact then 300 else 460, availableH)
	shopH = math.max(math.min(220, availableH), shopH)
	local shopY = sanctTop + math.max(0, math.floor((availableH - shopH) / 2))

	local resultMinH = Theme.resultPanelMinHeight()
	local resultH = math.max(resultMinH, math.min(if compact then 188 else 200, math.floor(viewH * 0.40)))
	if resultH > viewH - margin * 2 then
		resultH = math.max(resultMinH, viewH - margin * 2)
	end
	local resultY = math.max(topReserve, math.floor((viewH - resultH) / 2))
	if resultY + resultH > viewH - bottomReserve then
		resultY = math.max(margin, viewH - bottomReserve - resultH)
	end
	if resultY + resultH > viewH - margin then
		resultY = math.max(margin, viewH - margin - resultH)
	end

	return {
		progress = { x = progressX, y = progressY, w = progressW, h = progressH },
		floor = { x = floorX, y = floorY, w = floorW, h = floorH },
		reject = { x = rejectX, y = rejectY, w = rejectW, h = rejectH },
		vitals = { x = vitalsX, y = vitalsY, w = vitalsW, h = vitalsH },
		run = { x = floorX, y = floorY, w = runW, h = runH },
		enemies = { x = math.floor((viewW - bossW) / 2), y = bossY, w = bossW, h = bossH },
		sanctuary = { x = math.floor((viewW - sanctW) / 2), y = sanctY, w = sanctW, h = sanctH },
		shop = { x = math.floor((viewW - shopW) / 2), y = shopY, w = shopW, h = shopH },
		actions = { x = actionsX, y = actionsY, w = actionsW, h = actionsH },
		menu = { x = menuX, y = menuY, w = menuW, h = menuH },
		result = {
			x = math.floor(viewW * 0.08),
			y = resultY,
			w = math.floor(viewW * 0.84),
			h = resultH,
		},
	}
end

export type DefeatLook = {
	shade: number,
	title: number,
	titleScale: number,
	rule: number,
	close: number,
	ash: boolean,
}

local function smooth(value: number): number
	local t = math.clamp(value, 0, 1)
	return t * t * (3 - 2 * t)
end

-- What the defeat screen shows, in seconds after the defeat. The slash and the slow motion of the hit come first.
-- It is dark after 1.95 s, just before the server brings the new body (C14, 2 s).
function Theme.defeatLook(age: number, reduced: boolean): DefeatLook
	-- The slash and the slow motion of the killing hit come first.
	local title = smooth((age - 0.65) / 0.4)
	local settle = 1 - math.clamp((age - 0.65) / 0.9, 0, 1)
	return {
		shade = smooth((age - 0.35) / 0.5),
		title = title,
		titleScale = if reduced then 1 else 1 + 0.22 * settle * settle * settle,
		rule = if reduced then 1 else smooth((age - 0.75) / 0.5),
		close = smooth((age - 1.6) / 0.35),
		ash = not reduced,
	}
end

-- How much of the defeat screen is left, in seconds after the return to the Sanctuary.
function Theme.defeatLift(age: number): number
	return 1 - smooth(age / 0.45)
end

-- Keep the settled size and limit only entrance zoom. Use victoryLayout's capital width estimate.
function Theme.resultTitleSize(width: number, letters: number, base: number, zoom: number): number
	local fit = (width - 12) / (math.max(1, letters) * 0.72)
	return math.min(base * zoom, math.max(base, fit))
end

-- Title and line sit above the middle and the note below it, so the body is never covered.
function Theme.defeatLayout(width: number, height: number): { [string]: LayoutRect }
	local titleW = width * 0.94
	local titleH = math.min(height * 0.2, titleW / 4.7, 190)
	local titleY = height * 0.33 - titleH
	local ruleW = math.min(titleH * 5, width * 0.8)
	return {
		title = { x = (width - titleW) / 2, y = titleY, w = titleW, h = titleH },
		rule = { x = (width - ruleW) / 2, y = height * 0.35, w = ruleW, h = 2 },
		note = { x = width * 0.1, y = height * 0.86, w = width * 0.8, h = 20 },
	}
end

export type VictoryLook = {
	shade: number,
	title: number,
	titleScale: number,
	rule: number,
	rewards: number,
	motes: boolean,
}

export type VictoryLayout = {
	title: LayoutRect,
	floor: LayoutRect,
	rule: LayoutRect,
	rewards: LayoutRect,
	xp: LayoutRect,
	gold: LayoutRect,
	levelUp: LayoutRect,
	countdown: LayoutRect,
	countdownText: LayoutRect,
	skip: LayoutRect,
}

-- Seconds the final kill has the screen for itself (FinishMotion). Reduced motion has no slow motion to wait for.
Theme.VICTORY_WAIT = 0.75

-- What the floor-cleared screen shows, in seconds after Cleared. Skip stays reachable
-- from the first frame; the title, rule and spoils fade in after it.
function Theme.victoryLook(age: number, reduced: boolean): VictoryLook
	if not reduced then
		age -= Theme.VICTORY_WAIT
	end
	local title = smooth((age - 0.16) / 0.48)
	local settle = 1 - math.clamp((age - 0.16) / 1.05, 0, 1)
	return {
		shade = smooth(age / 0.42),
		title = title,
		titleScale = if reduced then 1 else 1 + 0.18 * settle * settle * settle,
		rule = if reduced then 1 else smooth((age - 0.34) / 0.55),
		rewards = if reduced then 1 else smooth((age - 0.52) / 0.42),
		motes = not reduced,
	}
end

-- How much of the victory screen is left, in seconds after the return to the Sanctuary.
function Theme.victoryLift(age: number): number
	return 1 - smooth(age / 0.4)
end

function Theme.victoryTitle(floor: number?): string
	return string.upper(Theme.copy.floorClear)
end

function Theme.victoryFloorCaption(floor: number?): string
	if type(floor) ~= "number" or floor ~= floor then
		return Theme.copy.floorPrefix
	end
	return Theme.floorLabel(floor)
end

-- Full-screen cinematic layout. Rewards sit in a centered strip; countdown and Skip
-- stay inside the Result container on desktop and mobile.
function Theme.victoryLayout(width: number, height: number): VictoryLayout
	local viewW = if type(width) == "number" and width > 0 then width else 1280
	local viewH = if type(height) == "number" and height > 0 then height else 720
	local compact = viewH < 500 or viewW < 960
	local pad = math.max(12, math.floor(math.min(viewW, viewH) * 0.03))
	local titleW = math.min(viewW * 0.92, 920)
	local titleGlyphs = math.max(1, #string.upper(Theme.copy.floorClear))
	local titleH =
		math.min(if compact then 52 else 88, viewH * 0.16, titleW / 5.4, titleW / (titleGlyphs * 0.72 * 0.78))
	titleH = math.max(32, titleH)
	local titleY = math.max(pad, viewH * (if compact then 0.16 else 0.22) - titleH * 0.15)
	local floorH = if compact then 18 else 22
	local floorY = titleY + titleH + (if compact then 2 else 6)
	local ruleW = math.min(titleH * 5.2, viewW * 0.72)
	local ruleY = floorY + floorH + (if compact then 8 else 12)
	local rewardsH = if compact then 22 else 26
	local rewardsY = ruleY + 14
	local rewardsW = math.min(viewW - pad * 2, if compact then 420 else 560)
	local rewardsX = math.floor((viewW - rewardsW) / 2)
	local gap = if compact then 10 else 16
	local colW = math.floor((rewardsW - gap * 2) / 3)
	local levelY = rewardsY + rewardsH + 4
	local skipW = 108
	local skipH = 52
	local skipX = math.floor((viewW - skipW) / 2)
	local skipY = math.min(viewH - pad - skipH, math.max(levelY + 28, viewH * (if compact then 0.72 else 0.74)))
	if skipY + skipH > viewH - pad then
		skipY = math.max(pad, viewH - pad - skipH)
	end
	local countdownW = math.min(math.max(160, viewW * 0.36), viewW - pad * 2)
	local countdownX = math.floor((viewW - countdownW) / 2)
	local countdownY = skipY - (if compact then 44 else 50)
	if countdownY < levelY + 22 then
		countdownY = math.max(levelY + 8, skipY - 48)
	end
	local textY = countdownY + 22
	if textY + 20 > skipY - 4 then
		textY = math.max(countdownY + 18, skipY - 24)
	end
	-- Keep Skip from colliding with the countdown copy on short screens.
	if skipY < textY + 20 then
		skipY = math.min(viewH - pad - skipH, textY + 22)
	end
	return {
		title = { x = (viewW - titleW) / 2, y = titleY, w = titleW, h = titleH },
		floor = { x = viewW * 0.1, y = floorY, w = viewW * 0.8, h = floorH },
		rule = { x = (viewW - ruleW) / 2, y = ruleY, w = ruleW, h = 2 },
		rewards = { x = rewardsX, y = rewardsY, w = rewardsW, h = rewardsH },
		xp = { x = rewardsX, y = rewardsY, w = colW, h = rewardsH },
		gold = { x = rewardsX + colW + gap, y = rewardsY, w = colW, h = rewardsH },
		levelUp = { x = rewardsX + (colW + gap) * 2, y = rewardsY, w = colW, h = rewardsH },
		countdown = { x = countdownX, y = countdownY, w = countdownW, h = 18 },
		countdownText = { x = countdownX, y = textY, w = countdownW, h = 20 },
		skip = { x = skipX, y = skipY, w = skipW, h = skipH },
	}
end

function Theme.victoryLayoutFits(width: number, height: number): boolean
	local viewW = if type(width) == "number" and width > 0 then width else 1280
	local viewH = if type(height) == "number" and height > 0 then height else 720
	local layout = Theme.victoryLayout(viewW, viewH)
	for _, name in ipairs({
		"title",
		"floor",
		"rule",
		"rewards",
		"xp",
		"gold",
		"levelUp",
		"countdown",
		"countdownText",
		"skip",
	}) do
		local rect = (layout :: any)[name]
		if rect == nil or not Theme.rectInside(rect, viewW, viewH) then
			return false
		end
	end
	if layout.skip.w < 48 or layout.skip.h < 48 then
		return false
	end
	if Theme.rectsOverlap(layout.skip, layout.countdown) then
		return false
	end
	if Theme.rectsOverlap(layout.skip, layout.countdownText) then
		return false
	end
	if Theme.rectsOverlap(layout.skip, layout.title) then
		return false
	end
	if Theme.rectsOverlap(layout.skip, layout.rewards) then
		return false
	end
	if Theme.rectsOverlap(layout.title, layout.rule) then
		return false
	end
	if Theme.rectsOverlap(layout.rewards, layout.rule) then
		return false
	end
	if Theme.rectsOverlap(layout.xp, layout.gold) or Theme.rectsOverlap(layout.gold, layout.levelUp) then
		return false
	end
	return true
end

function Theme.sanctuaryCardBand(panelH: number): (number, number)
	local height = if type(panelH) == "number" and panelH > 0 then panelH else 280
	local compact = height < 240
	local top = if compact then 86 else 102
	local bottom = if compact then 56 else 60
	local band = math.max(64, height - top - bottom)
	return top, band
end

function Theme.hudKeepsPlayfieldClear(width: number, height: number): boolean
	local layout = Theme.hudLayout(width, height)
	local playfield = Theme.playfieldRect(width, height)
	for _, name in ipairs({ "progress", "floor", "vitals", "actions", "menu" }) do
		local rect = layout[name]
		if rect ~= nil and Theme.rectsOverlap(rect, playfield) then
			return false
		end
	end
	return true
end

function Theme.skipMinSize(): (number, number)
	return 48, 48
end

function Theme.resultPanelMinHeight(): number
	return 176
end

function Theme.resultPanelMaxSize(): (number, number)
	return 460, 220
end

export type ResultChrome = {
	countdown: LayoutRect,
	countdownText: LayoutRect,
	skip: LayoutRect,
}

function Theme.resultChromeLayout(panelW: number, panelH: number): ResultChrome
	local width = if type(panelW) == "number" and panelW > 0 then panelW else 460
	local height = if type(panelH) == "number" and panelH > 0 then panelH else Theme.resultPanelMinHeight()
	local pad = 12
	local skipW = 108
	local skipH = 52
	local skipX = math.max(pad, width - pad - skipW)
	local skipY = math.max(pad, height - pad - skipH)
	local countdownW = math.max(48, skipX - pad - 8)
	local countdownY = skipY + 4
	local textY = countdownY + 24
	if textY + 20 > height - 8 then
		textY = math.max(pad, height - 8 - 20)
	end
	return {
		countdown = { x = pad, y = countdownY, w = countdownW, h = 18 },
		countdownText = { x = pad, y = textY, w = countdownW, h = 20 },
		skip = { x = skipX, y = skipY, w = skipW, h = skipH },
	}
end

function Theme.resultChromeFits(panelW: number, panelH: number): boolean
	local chrome = Theme.resultChromeLayout(panelW, panelH)
	local width = if type(panelW) == "number" and panelW > 0 then panelW else 460
	local height = if type(panelH) == "number" and panelH > 0 then panelH else Theme.resultPanelMinHeight()
	return Theme.rectInside(chrome.countdown, width, height)
		and Theme.rectInside(chrome.countdownText, width, height)
		and Theme.rectInside(chrome.skip, width, height)
		and chrome.skip.h >= 48
		and chrome.skip.w >= 48
end

function Theme.tellCue(tellId: string, narrow: boolean): string
	if tellId == "StalkerRecover" then
		return if narrow then "[PUNISH]" else "[PUNISH WINDOW]"
	end
	return "[!]"
end

function Theme.foeTitle(count: number): string
	if type(count) ~= "number" or count ~= count then
		return "Foes 0"
	end
	return "Foes " .. tostring(math.max(0, math.floor(count)))
end

function Theme.inputKind(lastInputName: string): string
	if type(lastInputName) ~= "string" then
		return "keyboard"
	end
	if string.find(lastInputName, "Gamepad", 1, true) ~= nil then
		return "gamepad"
	end
	if lastInputName == "Touch" then
		return "touch"
	end
	return "keyboard"
end

function Theme.keybindLabel(actionId: string, kind: string): string
	if kind == "touch" then
		return ""
	end
	if kind == "gamepad" then
		return Theme.controllerKeybinds[actionId] or ""
	end
	return Theme.keybinds[actionId] or ""
end

-- Names that are more than their id.
local TITLES: { [string]: string } = { Uncrowned = "The Uncrowned" }
function Theme.enemyDisplayName(archetypeId: string): string
	if type(archetypeId) ~= "string" or archetypeId == "" then
		return "Foe"
	end
	-- HollowSentinel reads as Hollow Sentinel.
	return TITLES[archetypeId] or (string.gsub(archetypeId, "(%l)(%u)", "%1 %2"))
end

function Theme.fallbackEnemyLabel(archetypeId: string, index: number, healthText: string, maxHealthText: string): string
	local name = Theme.enemyDisplayName(archetypeId)
	local slot = if type(index) == "number" then math.max(1, math.floor(index)) else 1
	return name .. " " .. tostring(slot) .. "  " .. healthText .. "/" .. maxHealthText
end

function Theme.needsEnemyFallback(livingCount: number, billboardCount: number): boolean
	if type(livingCount) ~= "number" or type(billboardCount) ~= "number" then
		return false
	end
	return livingCount > 0 and billboardCount < livingCount
end

local visualsChecked = false
local visualsReady = false

function Theme.hasRobloxVisuals(): boolean
	if visualsChecked then
		return visualsReady
	end
	visualsChecked = true
	visualsReady = pcall(function()
		return Color3.fromRGB(0, 0, 0)
	end)
	return visualsReady
end

local function rgbColor(entry: Rgb): Color3
	return Color3.fromRGB(entry[1], entry[2], entry[3])
end

function Theme.color(name: string): Color3?
	if not Theme.hasRobloxVisuals() then
		return nil
	end
	local entry = (PALETTE_RGB :: { [string]: Rgb })[name]
	if entry == nil then
		return nil
	end
	return rgbColor(entry)
end

function Theme.getTweenService(): any
	local ok, service = pcall(function()
		return game:GetService("TweenService")
	end)
	if ok and service ~= nil then
		local usable = pcall(function()
			return service.Create
		end)
		if usable then
			return service
		end
	end
	return nil
end

local activeTweens: { [any]: any } = {}
local tweenConnections: { [any]: any } = {}

function Theme.cancelTween(instance: any)
	if instance == nil then
		return
	end
	local previous = activeTweens[instance]
	if previous ~= nil then
		pcall(function()
			previous:Cancel()
		end)
		activeTweens[instance] = nil
	end
	local connection = tweenConnections[instance]
	if connection ~= nil then
		pcall(function()
			connection:Disconnect()
		end)
		tweenConnections[instance] = nil
	end
end

function Theme.tween(
	instance: any,
	duration: number,
	props: { [string]: any },
	easingStyle: any?,
	easingDirection: any?
): boolean
	if instance == nil or type(props) ~= "table" then
		return false
	end
	Theme.cancelTween(instance)
	local tweenService = Theme.getTweenService()
	if tweenService == nil then
		for key, value in pairs(props) do
			pcall(function()
				instance[key] = value
			end)
		end
		return false
	end
	local created: any = nil
	local ok = pcall(function()
		local style = easingStyle
		local direction = easingDirection
		if style == nil then
			style = Enum.EasingStyle.Quad
		end
		if direction == nil then
			direction = Enum.EasingDirection.Out
		end
		local info = TweenInfo.new(duration, style, direction)
		created = tweenService:Create(instance, info, props)
		created:Play()
		tweenConnections[instance] = created.Completed:Connect(function()
			if activeTweens[instance] == created then
				activeTweens[instance] = nil
			end
			local connection = tweenConnections[instance]
			if connection ~= nil then
				pcall(function()
					connection:Disconnect()
				end)
				tweenConnections[instance] = nil
			end
		end)
	end)
	if not ok then
		for key, value in pairs(props) do
			pcall(function()
				instance[key] = value
			end)
		end
		return false
	end
	activeTweens[instance] = created
	return true
end

export type PanelMotionPhase = "closed" | "opening" | "open" | "closing"

export type PanelMotionState = {
	generation: number,
	phase: PanelMotionPhase,
	visible: boolean,
	scale: number,
}

function Theme.panelOpenFromScale(): number
	return 0.82
end

function Theme.panelCloseToScale(): number
	return 0
end

function Theme.panelRestScale(): number
	return 1
end

function Theme.panelOpenDuration(): number
	return 0.2
end

function Theme.panelCloseDuration(): number
	return 0.16
end

function Theme.clickPressScale(): number
	return 0.9
end

function Theme.clickHoverScale(): number
	return 1.05
end

function Theme.clickBounceScale(): number
	return 1.06
end

function Theme.clickRestScale(): number
	return 1
end

function Theme.closeButtonMinSize(): (number, number)
	return 48, 48
end

function Theme.sanctuaryHeaderReserve(): number
	return 56
end

function Theme.sanctuaryStatsTop(): number
	return 58
end

function Theme.sanctuaryStatsHeight(): number
	return 18
end

function Theme.closeButtonOverlapsStats(statsY: number, statsH: number): boolean
	if type(statsY) ~= "number" or type(statsH) ~= "number" then
		return true
	end
	local closeTop = 8
	local closeBottom = 8 + 48
	return statsY < closeBottom and statsY + statsH > closeTop
end

function Theme.reducedMotionEnabled(): boolean
	local enabled = false
	pcall(function()
		enabled = game:GetService("GuiService").ReducedMotionEnabled == true
	end)
	return enabled
end

function Theme.createPanelMotion(visible: boolean?): PanelMotionState
	local shown = visible == true
	return {
		generation = 0,
		phase = if shown then "open" else "closed",
		visible = shown,
		scale = if shown then Theme.panelRestScale() else Theme.panelCloseToScale(),
	}
end

function Theme.requestPanelOpen(state: PanelMotionState): PanelMotionState
	return {
		generation = state.generation + 1,
		phase = "opening",
		visible = true,
		scale = Theme.panelOpenFromScale(),
	}
end

function Theme.requestPanelClose(state: PanelMotionState): PanelMotionState
	if state.phase == "closed" and not state.visible then
		return {
			generation = state.generation,
			phase = "closed",
			visible = false,
			scale = Theme.panelRestScale(),
		}
	end
	return {
		generation = state.generation + 1,
		phase = "closing",
		visible = true,
		scale = state.scale,
	}
end

function Theme.forcePanelHidden(state: PanelMotionState): PanelMotionState
	return {
		generation = state.generation + 1,
		phase = "closed",
		visible = false,
		scale = Theme.panelRestScale(),
	}
end

function Theme.completePanelMotion(state: PanelMotionState, generation: number, finishedPhase: string): PanelMotionState
	if type(generation) ~= "number" or generation ~= state.generation then
		return {
			generation = state.generation,
			phase = state.phase,
			visible = state.visible,
			scale = state.scale,
		}
	end
	if finishedPhase == "opening" and state.phase == "opening" then
		return {
			generation = state.generation,
			phase = "open",
			visible = true,
			scale = Theme.panelRestScale(),
		}
	end
	if finishedPhase == "closing" and state.phase == "closing" then
		return {
			generation = state.generation,
			phase = "closed",
			visible = false,
			scale = Theme.panelRestScale(),
		}
	end
	return {
		generation = state.generation,
		phase = state.phase,
		visible = state.visible,
		scale = state.scale,
	}
end

function Theme.panelMotionIsSettledVisible(state: PanelMotionState): boolean
	return state.visible and (state.phase == "open" or state.phase == "opening")
end

function Theme.panelMotionIsHidden(state: PanelMotionState): boolean
	return (not state.visible) and state.phase == "closed"
end

function Theme.applyCorner(parent: Instance, radius: number)
	if not Theme.hasRobloxVisuals() then
		return
	end
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

function Theme.applyStroke(parent: Instance, colorName: string, thickness: number)
	if not Theme.hasRobloxVisuals() then
		return
	end
	local stroke = Instance.new("UIStroke")
	local color = Theme.color(colorName)
	if color ~= nil then
		stroke.Color = color
	end
	stroke.Thickness = thickness
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
end

function Theme.applyPadding(parent: Instance, pixels: number)
	if not Theme.hasRobloxVisuals() then
		return
	end
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, pixels)
	padding.PaddingBottom = UDim.new(0, pixels)
	padding.PaddingLeft = UDim.new(0, pixels)
	padding.PaddingRight = UDim.new(0, pixels)
	padding.Parent = parent
end

function Theme.applyVerticalGradient(parent: Instance, topName: string, bottomName: string)
	if not Theme.hasRobloxVisuals() then
		return
	end
	local top = Theme.color(topName)
	local bottom = Theme.color(bottomName)
	if top == nil or bottom == nil then
		return
	end
	for _, child in ipairs(parent:GetChildren()) do
		if child:IsA("UIGradient") then
			child:Destroy()
		end
	end
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new(top, bottom)
	gradient.Parent = parent
end

function Theme.styleLabel(label: TextLabel, size: number, colorName: string, title: boolean?)
	if not Theme.hasRobloxVisuals() then
		return
	end
	label.BackgroundTransparency = 1
	label.Font = if title then Enum.Font.Merriweather else Enum.Font.GothamMedium
	label.TextSize = size
	local color = Theme.color(colorName)
	if color ~= nil then
		label.TextColor3 = color
	end
	label.TextStrokeTransparency = 0.45
	local shadow = Theme.color("shadow")
	if shadow ~= nil then
		label.TextStrokeColor3 = shadow
	end
end

function Theme.panelCornerRadius(): number
	return 16
end

function Theme.buttonCornerRadius(): number
	return 12
end

function Theme.tabCornerRadius(): number
	return 18
end

function Theme.applyBevel(panel: GuiObject)
	if not Theme.hasRobloxVisuals() then
		return
	end
	Theme.applyStroke(panel, "edge", 1.1)
	local inner = Instance.new("Frame")
	inner.Name = "BevelInset"
	inner.BackgroundTransparency = 1
	inner.BorderSizePixel = 0
	inner.Position = UDim2.fromOffset(3, 3)
	inner.Size = UDim2.new(1, -6, 1, -6)
	inner.Active = false
	inner.Parent = panel
	Theme.applyCorner(inner, 12)
	Theme.applyStroke(inner, "recess", 1)
end

function Theme.applyBarSheen(fill: Frame, topName: string, bottomName: string)
	if not Theme.hasRobloxVisuals() then
		return
	end
	Theme.applyVerticalGradient(fill, topName, bottomName)
	local gloss = Instance.new("Frame")
	gloss.Name = "Sheen"
	gloss.BackgroundColor3 = Theme.color("pearl") or Color3.fromRGB(236, 234, 228)
	gloss.BackgroundTransparency = 0.72
	gloss.BorderSizePixel = 0
	gloss.Size = UDim2.new(1, 0, 0.38, 0)
	gloss.Active = false
	gloss.ZIndex = fill.ZIndex + 1
	gloss.Parent = fill
	Theme.applyCorner(gloss, 6)
end

function Theme.styleBarHousing(track: Frame)
	if not Theme.hasRobloxVisuals() then
		return
	end
	local fill = Theme.color("recess")
	if fill ~= nil then
		track.BackgroundColor3 = fill
	end
	track.BorderSizePixel = 0
	Theme.applyCorner(track, 8)
	Theme.applyStroke(track, "shadow", 1.2)
	Theme.applyVerticalGradient(track, "inset", "recess")
end

function Theme.stylePanel(panel: Frame)
	if not Theme.hasRobloxVisuals() then
		return
	end
	local fill = Theme.color("charcoal")
	if fill ~= nil then
		panel.BackgroundColor3 = fill
	end
	panel.BackgroundTransparency = 0.06
	panel.BorderSizePixel = 0
	Theme.applyCorner(panel, Theme.panelCornerRadius())
	Theme.applyBevel(panel)
	Theme.applyVerticalGradient(panel, "slate", "obsidian")
end

function Theme.styleMistPanel(panel: Frame)
	if not Theme.hasRobloxVisuals() then
		return
	end
	local fill = Theme.color("obsidian")
	if fill ~= nil then
		panel.BackgroundColor3 = fill
	end
	panel.BackgroundTransparency = 0.04
	Theme.applyVerticalGradient(panel, "plum", "obsidian")
	local mist = Instance.new("Frame")
	mist.Name = "MistWash"
	mist.BackgroundColor3 = Theme.color("mist") or Color3.fromRGB(26, 18, 32)
	mist.BackgroundTransparency = 0.55
	mist.BorderSizePixel = 0
	mist.Size = UDim2.fromScale(1, 1)
	mist.Active = false
	mist.ZIndex = 0
	mist.Parent = panel
	Theme.applyCorner(mist, Theme.panelCornerRadius())
	Theme.applyVerticalGradient(mist, "plum", "obsidian")
end

function Theme.styleGlassPill(panel: Frame)
	if not Theme.hasRobloxVisuals() then
		return
	end
	local fill = Theme.color("obsidian")
	if fill ~= nil then
		panel.BackgroundColor3 = fill
	end
	panel.BackgroundTransparency = 0.18
	panel.BorderSizePixel = 0
	Theme.applyCorner(panel, 14)
	local stroke = panel:FindFirstChildOfClass("UIStroke")
	if stroke ~= nil then
		local color = Theme.color("edge")
		if color ~= nil then
			stroke.Color = color
		end
		stroke.Thickness = 1
	else
		Theme.applyStroke(panel, "edge", 1)
	end
	local bevel = panel:FindFirstChild("BevelInset")
	if bevel ~= nil and bevel:IsA("GuiObject") then
		bevel.Visible = false
	end
	Theme.applyVerticalGradient(panel, "charcoal", "obsidian")
end

local function paintIconPart(
	parent: GuiObject,
	name: string,
	size: UDim2,
	position: UDim2,
	rotation: number,
	colorName: string,
	radius: number?
): Frame?
	if not Theme.hasRobloxVisuals() then
		return nil
	end
	local part = Instance.new("Frame")
	part.Name = name
	part.AnchorPoint = Vector2.new(0.5, 0.5)
	part.Size = size
	part.Position = position
	part.Rotation = rotation
	part.BorderSizePixel = 0
	part.BackgroundTransparency = 0
	part.Active = false
	part.ZIndex = parent.ZIndex + 1
	local color = Theme.color(colorName)
	if color ~= nil then
		part.BackgroundColor3 = color
	end
	part.Parent = parent
	if radius ~= nil then
		Theme.applyCorner(part, radius)
	end
	return part
end

local actionIconFadeTargets: { [any]: { any } } = {}

function Theme.forgetActionIconFadeTargets(icon: any)
	if icon ~= nil then
		actionIconFadeTargets[icon] = nil
	end
end

function Theme.rememberActionIconFadeTargets(icon: any)
	if icon == nil then
		return
	end
	local targets = {}
	if Theme.hasRobloxVisuals() then
		for _, child in ipairs(icon:GetDescendants()) do
			table.insert(targets, child)
		end
	end
	actionIconFadeTargets[icon] = targets
end

function Theme.paintActionIcon(parent: any, actionId: string)
	if not Theme.hasRobloxVisuals() or parent == nil then
		return
	end
	local existing = parent:FindFirstChild("Icon")
	if existing ~= nil then
		Theme.forgetActionIconFadeTargets(existing)
		existing:Destroy()
	end
	local icon = Instance.new("Frame")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.BorderSizePixel = 0
	icon.Position = UDim2.fromScale(0.12, 0.06)
	icon.Size = UDim2.fromScale(0.76, 0.52)
	icon.Active = false
	icon.ZIndex = 4
	icon.Parent = parent
	local kind = Theme.actionIconKinds[actionId]
	if kind == "sword" then
		paintIconPart(icon, "Blade", UDim2.fromScale(0.16, 0.72), UDim2.fromScale(0.54, 0.40), 38, "ivory", 2)
		paintIconPart(icon, "Tip", UDim2.fromScale(0.16, 0.16), UDim2.fromScale(0.70, 0.16), 45, "pearl", 1)
		paintIconPart(icon, "Guard", UDim2.fromScale(0.46, 0.10), UDim2.fromScale(0.42, 0.62), 38, "silver", 2)
		paintIconPart(icon, "Grip", UDim2.fromScale(0.10, 0.22), UDim2.fromScale(0.30, 0.78), 38, "silverDeep", 2)
		paintIconPart(icon, "Pommel", UDim2.fromScale(0.14, 0.14), UDim2.fromScale(0.22, 0.90), 0, "pearl", 99)
	elseif kind == "dash" then
		paintIconPart(icon, "DashA", UDim2.fromScale(0.62, 0.10), UDim2.fromScale(0.46, 0.28), 0, "ivory", 3)
		paintIconPart(icon, "DashB", UDim2.fromScale(0.50, 0.10), UDim2.fromScale(0.54, 0.50), 0, "pearl", 3)
		paintIconPart(icon, "DashC", UDim2.fromScale(0.38, 0.10), UDim2.fromScale(0.60, 0.72), 0, "silver", 3)
		paintIconPart(icon, "ChevronA", UDim2.fromScale(0.10, 0.28), UDim2.fromScale(0.78, 0.28), 38, "ivory", 2)
		paintIconPart(icon, "ChevronB", UDim2.fromScale(0.10, 0.28), UDim2.fromScale(0.78, 0.28), -38, "ivory", 2)
	elseif kind == "shield" then
		local body =
			paintIconPart(icon, "Body", UDim2.fromScale(0.62, 0.70), UDim2.fromScale(0.50, 0.46), 0, "ivory", 8)
		if body ~= nil then
			Theme.applyStroke(body, "silver", 1.2)
		end
		paintIconPart(icon, "Point", UDim2.fromScale(0.34, 0.34), UDim2.fromScale(0.50, 0.72), 45, "ivory", 2)
		paintIconPart(icon, "Boss", UDim2.fromScale(0.18, 0.18), UDim2.fromScale(0.50, 0.44), 0, "obsidian", 99)
		paintIconPart(icon, "Ridge", UDim2.fromScale(0.08, 0.42), UDim2.fromScale(0.50, 0.46), 0, "silverDeep", 2)
	elseif kind == "ring" then
		local ring =
			paintIconPart(icon, "Ring", UDim2.fromScale(0.70, 0.70), UDim2.fromScale(0.50, 0.50), 0, "ivory", 99)
		if ring ~= nil then
			Theme.applyStroke(ring, "pearl", 1.4)
		end
		paintIconPart(icon, "Hole", UDim2.fromScale(0.42, 0.42), UDim2.fromScale(0.50, 0.50), 0, "obsidian", 99)
		paintIconPart(icon, "Inner", UDim2.fromScale(0.18, 0.18), UDim2.fromScale(0.50, 0.50), 0, "pearl", 99)
	elseif kind == "lane" then
		paintIconPart(icon, "Lane", UDim2.fromScale(0.16, 0.80), UDim2.fromScale(0.46, 0.52), 45, "ivory", 3)
		paintIconPart(icon, "Head", UDim2.fromScale(0.26, 0.26), UDim2.fromScale(0.74, 0.24), 45, "pearl", 2)
		paintIconPart(icon, "Trail", UDim2.fromScale(0.08, 0.40), UDim2.fromScale(0.26, 0.42), 45, "silver", 3)
	elseif kind == "burst" then
		for index = 0, 3 do
			paintIconPart(icon, "Ray" .. index, UDim2.fromScale(0.10, 0.84), UDim2.fromScale(0.50, 0.50), index * 45, "ivory", 2)
		end
		paintIconPart(icon, "Heart", UDim2.fromScale(0.40, 0.40), UDim2.fromScale(0.50, 0.50), 0, "obsidian", 99)
		paintIconPart(icon, "Core", UDim2.fromScale(0.20, 0.20), UDim2.fromScale(0.50, 0.50), 0, "pearl", 99)
	elseif kind == "crown" then
		paintIconPart(icon, "Band", UDim2.fromScale(0.72, 0.18), UDim2.fromScale(0.50, 0.80), 0, "ivory", 2)
		for index = 0, 2 do
			paintIconPart(icon, "Point" .. index, UDim2.fromScale(0.24, 0.24),
				UDim2.fromScale(0.22 + index * 0.28, if index == 1 then 0.30 else 0.46), 45, "pearl", 2)
			paintIconPart(icon, "Stem" .. index, UDim2.fromScale(0.12, 0.40), UDim2.fromScale(0.22 + index * 0.28, 0.60), 0, "ivory", 1)
		end
	else
		paintIconPart(icon, "Vertical", UDim2.fromScale(0.12, 0.72), UDim2.fromScale(0.50, 0.50), 0, "ivory", 2)
		paintIconPart(icon, "Horizontal", UDim2.fromScale(0.72, 0.12), UDim2.fromScale(0.50, 0.50), 0, "ivory", 2)
		paintIconPart(icon, "Core", UDim2.fromScale(0.20, 0.20), UDim2.fromScale(0.50, 0.50), 45, "pearl", 2)
		paintIconPart(icon, "Spark", UDim2.fromScale(0.10, 0.10), UDim2.fromScale(0.74, 0.26), 45, "silver", 2)
	end
	Theme.rememberActionIconFadeTargets(icon)
end

function Theme.setActionIconFade(icon: any, fade: number)
	if icon == nil then
		return
	end
	local clamped = math.clamp(fade, 0, 1)
	if icon:IsA("TextLabel") then
		icon.TextTransparency = clamped
	end
	local children = actionIconFadeTargets[icon]
	if children == nil then
		Theme.rememberActionIconFadeTargets(icon)
		children = actionIconFadeTargets[icon]
	end
	if children == nil then
		return
	end
	for _, child in ipairs(children) do
		local node = child :: any
		if node:IsA("GuiObject") then
			node.BackgroundTransparency = clamped
		end
		if node:IsA("UIStroke") then
			node.Transparency = clamped
		end
	end
end

function Theme.shopTabsTop(shopHeight: number): number
	if type(shopHeight) == "number" and shopHeight < 300 then
		return 64
	end
	return 68
end

function Theme.shopBodyTop(shopHeight: number): number
	return Theme.shopTabsTop(shopHeight) + 40
end

function Theme.styleOrnateSlot(slot: GuiObject)
	if not Theme.hasRobloxVisuals() then
		return
	end
	local fill = Theme.color("obsidian")
	if fill ~= nil then
		slot.BackgroundColor3 = fill
	end
	slot.BackgroundTransparency = 0.02
	slot.BorderSizePixel = 0
	Theme.applyCorner(slot, 12)
	Theme.applyBevel(slot)
	Theme.applyVerticalGradient(slot, "charcoal", "recess")
	local shade = Instance.new("Frame")
	shade.Name = "InnerShadow"
	shade.BackgroundColor3 = Theme.color("recess") or Color3.fromRGB(6, 5, 8)
	shade.BackgroundTransparency = 0.45
	shade.BorderSizePixel = 0
	shade.Position = UDim2.fromOffset(4, 4)
	shade.Size = UDim2.new(1, -8, 1, -8)
	shade.Active = false
	shade.ZIndex = 1
	shade.Parent = slot
	Theme.applyCorner(shade, 8)
end

function Theme.styleButton(button: TextButton, accentName: string?)
	if not Theme.hasRobloxVisuals() then
		return
	end
	local primary = accentName == "violet" or accentName == "ember"
	local locked = accentName == "locked"
	local fill = Theme.color(if locked then "locked" elseif primary then "pearl" else "charcoal")
	if fill ~= nil then
		button.BackgroundColor3 = fill
	end
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	button.Font = Enum.Font.GothamBold
	button.TextSize = 14
	local text = Theme.color(if primary then "obsidian" else "ivory")
	if text ~= nil then
		button.TextColor3 = text
	end
	Theme.applyCorner(button, Theme.buttonCornerRadius())
	Theme.applyStroke(button, if locked then "locked" elseif primary then "edge" else "silverDeep", 1.2)
end

function Theme.styleTab(button: TextButton)
	Theme.styleButton(button, "lilac")
	if not Theme.hasRobloxVisuals() then
		return
	end
	local corner = button:FindFirstChildOfClass("UICorner")
	if corner ~= nil then
		corner.CornerRadius = UDim.new(0, Theme.tabCornerRadius())
	end
end

local function ensureScale(target: GuiObject): UIScale?
	if not Theme.hasRobloxVisuals() then
		return nil
	end
	local existing = target:FindFirstChildOfClass("UIScale")
	if existing ~= nil then
		return existing
	end
	local scale = Instance.new("UIScale")
	scale.Scale = Theme.panelRestScale()
	scale.Parent = target
	return scale
end

function Theme.bindClickMotion(button: any)
	if not Theme.hasRobloxVisuals() or button == nil then
		return
	end
	local scale = ensureScale(button)
	if scale == nil then
		return
	end
	local hovering = false
	local pressed = false
	local function restScale(): number
		return if hovering then Theme.clickHoverScale() else Theme.clickRestScale()
	end
	local function showHover()
		hovering = true
		if not pressed and not Theme.reducedMotionEnabled() then
			Theme.tween(scale, 0.12, { Scale = Theme.clickHoverScale() })
		end
	end
	local function showRest()
		hovering = false
		if not pressed then
			if Theme.reducedMotionEnabled() then
				scale.Scale = Theme.clickRestScale()
				return
			end
			Theme.tween(scale, 0.12, { Scale = Theme.clickRestScale() })
		end
	end
	local function press()
		pressed = true
		if Theme.reducedMotionEnabled() then
			scale.Scale = Theme.clickPressScale()
			return
		end
		Theme.tween(scale, 0.07, { Scale = Theme.clickPressScale() })
	end
	local function release()
		pressed = false
		if Theme.reducedMotionEnabled() then
			scale.Scale = restScale()
			return
		end
		local bounceOk = pcall(function()
			return Enum.EasingStyle.Back
		end)
		if bounceOk then
			Theme.tween(
				scale,
				0.1,
				{ Scale = Theme.clickBounceScale() },
				Enum.EasingStyle.Back,
				Enum.EasingDirection.Out
			)
			task.delay(0.1, function()
				if button.Parent == nil or scale.Parent == nil then
					return
				end
				if not pressed then
					Theme.tween(scale, 0.1, { Scale = restScale() })
				end
			end)
		else
			Theme.tween(scale, 0.12, { Scale = restScale() })
		end
	end
	button.MouseEnter:Connect(showHover)
	button.MouseLeave:Connect(function()
		pressed = false
		showRest()
	end)
	button.SelectionGained:Connect(showHover)
	button.SelectionLost:Connect(function()
		pressed = false
		showRest()
	end)
	local pointerPress = false
	local function isPressInput(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
			or input.KeyCode == Enum.KeyCode.ButtonA
	end
	-- MouseButton1Down/Up also fire with InputBegan/Ended, so one click used to
	-- press and release two or three times. Pointer input owns press/release.
	button.InputBegan:Connect(function(input: InputObject)
		if isPressInput(input) then
			pointerPress = true
			press()
		end
	end)
	button.InputEnded:Connect(function(input: InputObject)
		if isPressInput(input) then
			pointerPress = false
			release()
		end
	end)
	button.Activated:Connect(function()
		if pressed or pointerPress then
			return
		end
		press()
		task.defer(release)
	end)
	pcall(function()
		button.Destroying:Connect(function()
			Theme.cancelTween(scale)
			Theme.cancelTween(button)
		end)
	end)
end

function Theme.bindHoverPress(button: GuiButton, hoverColorName: string, restColorName: string | () -> string)
	if not Theme.hasRobloxVisuals() then
		return
	end
	local hover = Theme.color(hoverColorName)
	local function restColor(): Color3?
		local name = if type(restColorName) == "function" then restColorName() else restColorName
		return Theme.color(name)
	end
	local function showHover()
		if hover ~= nil then
			if Theme.reducedMotionEnabled() then
				button.BackgroundColor3 = hover
			else
				Theme.tween(button, 0.12, { BackgroundColor3 = hover })
			end
		end
		local stroke = button:FindFirstChildOfClass("UIStroke")
		if stroke ~= nil then
			if Theme.reducedMotionEnabled() then
				stroke.Thickness = 2.2
			else
				Theme.tween(stroke, 0.12, { Thickness = 2.2 })
			end
		end
	end
	local function showRest()
		local rest = restColor()
		if rest ~= nil then
			if Theme.reducedMotionEnabled() then
				button.BackgroundColor3 = rest
			else
				Theme.tween(button, 0.12, { BackgroundColor3 = rest })
			end
		end
		local stroke = button:FindFirstChildOfClass("UIStroke")
		if stroke ~= nil then
			if Theme.reducedMotionEnabled() then
				stroke.Thickness = 1.4
			else
				Theme.tween(stroke, 0.12, { Thickness = 1.4 })
			end
		end
	end
	button.MouseEnter:Connect(showHover)
	button.MouseLeave:Connect(showRest)
	button.SelectionGained:Connect(showHover)
	button.SelectionLost:Connect(showRest)
	Theme.bindClickMotion(button)
end

function Theme.setBarFill(fill: Frame, ratio: number, animate: boolean)
	local clamped = math.clamp(ratio, 0, 1)
	if math.abs(fill.Size.X.Scale - clamped) < 0.001 and fill.Size.X.Offset == 0 then
		return
	end
	local goal = UDim2.new(clamped, 0, 1, 0)
	if animate then
		Theme.tween(fill, 0.18, { Size = goal })
	else
		fill.Size = goal
	end
end

type PanelRuntime = {
	state: PanelMotionState,
	scale: UIScale?,
	token: number,
	restTransparency: number,
	destroyBound: boolean,
	onClosed: (() -> ())?,
	suppressed: { GuiButton }?,
}

local panelRuntime: { [any]: PanelRuntime } = {}

local function readPanelRuntime(panel: GuiObject): PanelRuntime
	local existing = panelRuntime[panel]
	if existing ~= nil then
		return existing
	end
	local created: PanelRuntime = {
		state = Theme.createPanelMotion(panel.Visible),
		scale = nil,
		token = 0,
		restTransparency = panel.BackgroundTransparency,
		destroyBound = false,
		onClosed = nil,
		suppressed = nil,
	}
	panelRuntime[panel] = created
	return created
end

local function restorePanelButtons(runtime: PanelRuntime)
	local suppressed = runtime.suppressed
	if suppressed == nil then
		return
	end
	for _, button in ipairs(suppressed) do
		pcall(function()
			button.Active = true
		end)
	end
	runtime.suppressed = nil
end

local function suppressPanelButtons(panel: GuiObject, runtime: PanelRuntime)
	restorePanelButtons(runtime)
	local suppressed: { GuiButton } = {}
	pcall(function()
		for _, descendant in ipairs(panel:GetDescendants()) do
			if descendant:IsA("GuiButton") and descendant.Active then
				descendant.Active = false
				table.insert(suppressed, descendant)
			end
		end
	end)
	runtime.suppressed = suppressed
end

local function settlePanelHidden(panel: GuiObject, runtime: PanelRuntime)
	runtime.state = Theme.completePanelMotion(runtime.state, runtime.state.generation, "closing")
	panel.Visible = false
	panel.BackgroundTransparency = runtime.restTransparency
	if runtime.scale ~= nil then
		runtime.scale.Scale = Theme.panelRestScale()
	end
	restorePanelButtons(runtime)
end

local function settlePanelShown(panel: GuiObject, runtime: PanelRuntime)
	runtime.state = Theme.completePanelMotion(runtime.state, runtime.state.generation, "opening")
	panel.Visible = true
	panel.BackgroundTransparency = runtime.restTransparency
	if runtime.scale ~= nil then
		runtime.scale.Scale = Theme.panelRestScale()
	end
	restorePanelButtons(runtime)
end

local function bindPanelDestroy(panel: GuiObject, runtime: PanelRuntime)
	if runtime.destroyBound then
		return
	end
	runtime.destroyBound = true
	pcall(function()
		panel.Destroying:Connect(function()
			Theme.releasePanelMotion(panel)
		end)
	end)
end

function Theme.releasePanelMotion(panel: any)
	if panel == nil then
		return
	end
	local runtime = panelRuntime[panel]
	if runtime ~= nil then
		if runtime.scale ~= nil then
			Theme.cancelTween(runtime.scale)
		end
		Theme.cancelTween(panel)
		panelRuntime[panel] = nil
	end
end

function Theme.hidePanelNow(panel: any)
	if panel == nil then
		return
	end
	if not Theme.hasRobloxVisuals() then
		pcall(function()
			panel.Visible = false
		end)
		return
	end
	local runtime = readPanelRuntime(panel)
	runtime.token += 1
	runtime.onClosed = nil
	if runtime.scale ~= nil then
		Theme.cancelTween(runtime.scale)
	end
	Theme.cancelTween(panel)
	runtime.state = Theme.forcePanelHidden(runtime.state)
	panel.Visible = false
	panel.BackgroundTransparency = runtime.restTransparency
	local scale = runtime.scale or ensureScale(panel)
	runtime.scale = scale
	if scale ~= nil then
		scale.Scale = Theme.panelRestScale()
	end
	restorePanelButtons(runtime)
	bindPanelDestroy(panel, runtime)
end

function Theme.playPanelOpen(panel: any)
	if panel == nil then
		return
	end
	if not Theme.hasRobloxVisuals() then
		pcall(function()
			panel.Visible = true
		end)
		return
	end
	local runtime = readPanelRuntime(panel)
	if (runtime.state.phase == "opening" or runtime.state.phase == "open") and panel.Visible then
		panel.Visible = true
		restorePanelButtons(runtime)
		return
	end
	runtime.token += 1
	runtime.onClosed = nil
	local token = runtime.token
	runtime.state = Theme.requestPanelOpen(runtime.state)
	local generation = runtime.state.generation
	local scale = ensureScale(panel)
	runtime.scale = scale
	restorePanelButtons(runtime)
	panel.Visible = true
	if Theme.reducedMotionEnabled() then
		if scale ~= nil then
			scale.Scale = Theme.panelRestScale()
		end
		panel.BackgroundTransparency = runtime.restTransparency
		settlePanelShown(panel, runtime)
		bindPanelDestroy(panel, runtime)
		return
	end
	if scale ~= nil then
		Theme.cancelTween(scale)
		scale.Scale = Theme.panelOpenFromScale()
	end
	panel.BackgroundTransparency = math.clamp(runtime.restTransparency + 0.28, 0, 1)
	local faded = Theme.tween(panel, Theme.panelOpenDuration(), { BackgroundTransparency = runtime.restTransparency })
	local scaled = false
	if scale ~= nil then
		scaled = Theme.tween(scale, Theme.panelOpenDuration(), { Scale = Theme.panelRestScale() })
	end
	local function finish()
		if panelRuntime[panel] ~= runtime or runtime.token ~= token then
			return
		end
		if runtime.state.generation ~= generation then
			return
		end
		settlePanelShown(panel, runtime)
	end
	if not faded and not scaled then
		finish()
		return
	end
	task.delay(Theme.panelOpenDuration(), finish)
	bindPanelDestroy(panel, runtime)
end

function Theme.playPanelClose(panel: any, onClosed: (() -> ())?)
	if panel == nil then
		if onClosed ~= nil then
			onClosed()
		end
		return
	end
	if not Theme.hasRobloxVisuals() then
		pcall(function()
			panel.Visible = false
		end)
		if onClosed ~= nil then
			onClosed()
		end
		return
	end
	local runtime = readPanelRuntime(panel)
	if not panel.Visible then
		runtime.state = Theme.forcePanelHidden(runtime.state)
		restorePanelButtons(runtime)
		if onClosed ~= nil then
			onClosed()
		end
		return
	end
	if runtime.state.phase == "closing" then
		if onClosed ~= nil then
			runtime.onClosed = onClosed
		end
		return
	end
	if runtime.state.phase == "closed" and not panel.Visible then
		if onClosed ~= nil then
			onClosed()
		end
		return
	end
	runtime.token += 1
	runtime.onClosed = onClosed
	local token = runtime.token
	runtime.state = Theme.requestPanelClose(runtime.state)
	local generation = runtime.state.generation
	local scale = ensureScale(panel)
	runtime.scale = scale
	suppressPanelButtons(panel, runtime)
	panel.Visible = true
	if Theme.reducedMotionEnabled() then
		settlePanelHidden(panel, runtime)
		local closed = runtime.onClosed
		runtime.onClosed = nil
		if closed ~= nil then
			closed()
		end
		bindPanelDestroy(panel, runtime)
		return
	end
	local faded = Theme.tween(panel, Theme.panelCloseDuration(), { BackgroundTransparency = 1 })
	local scaled = false
	if scale ~= nil then
		scaled = Theme.tween(scale, Theme.panelCloseDuration(), { Scale = Theme.panelCloseToScale() })
	end
	local function finish()
		if panelRuntime[panel] ~= runtime or runtime.token ~= token then
			return
		end
		if runtime.state.generation ~= generation or runtime.state.phase ~= "closing" then
			return
		end
		settlePanelHidden(panel, runtime)
		local closed = runtime.onClosed
		runtime.onClosed = nil
		if closed ~= nil then
			closed()
		end
	end
	if not faded and not scaled then
		finish()
		return
	end
	task.delay(Theme.panelCloseDuration(), finish)
	bindPanelDestroy(panel, runtime)
end

function Theme.playTabSwap(panel: any)
	if panel == nil or not Theme.hasRobloxVisuals() then
		return
	end
	local scale = ensureScale(panel)
	if scale == nil then
		return
	end
	if Theme.reducedMotionEnabled() then
		scale.Scale = Theme.panelRestScale()
		return
	end
	scale.Scale = 0.96
	Theme.tween(scale, 0.14, { Scale = Theme.panelRestScale() })
end

function Theme.playEntrance(panel: any)
	Theme.playPanelOpen(panel)
end

function Theme.playPulse(target: any)
	if not Theme.hasRobloxVisuals() then
		return
	end
	local scale = ensureScale(target)
	if scale == nil then
		return
	end
	scale.Scale = Theme.clickBounceScale()
	Theme.tween(scale, 0.16, { Scale = Theme.panelRestScale() })
end

return table.freeze(Theme)
