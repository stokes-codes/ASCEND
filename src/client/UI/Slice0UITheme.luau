--!strict
-- Dark-fantasy presentation helpers for Slice 0 UI.
-- Pure copy, palette, and motion math stay engine-free so CLI tests can require this module.
-- Roblox visual constructors are guarded and no-op when Instance/Color3/TweenService are missing.

local Theme = {}

export type Rgb = {number}

local PALETTE_RGB = table.freeze({
	obsidian = table.freeze({12, 10, 14}),
	charcoal = table.freeze({24, 22, 28}),
	slate = table.freeze({38, 34, 44}),
	panel = table.freeze({28, 24, 34}),
	panelRaised = table.freeze({42, 36, 50}),
	gold = table.freeze({218, 180, 88}),
	ember = table.freeze({232, 122, 48}),
	parchment = table.freeze({238, 232, 220}),
	ivory = table.freeze({246, 240, 228}),
	muted = table.freeze({168, 158, 176}),
	crimson = table.freeze({176, 48, 52}),
	crimsonDeep = table.freeze({112, 28, 34}),
	sapphire = table.freeze({62, 112, 186}),
	sapphireDeep = table.freeze({32, 62, 118}),
	xp = table.freeze({196, 154, 72}),
	purple = table.freeze({135, 92, 170}),
	locked = table.freeze({86, 80, 96}),
	stroke = table.freeze({196, 158, 78}),
	shadow = table.freeze({8, 6, 10}),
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
	waitingDeadline = "Awaiting the tower's return",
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
})

Theme.keybinds = table.freeze({
	Basic = "LMB",
	Dodge = "Shift",
	Parry = "F",
	Block = "Q",
	Skill1 = "E",
} :: {[string]: string})

Theme.controllerKeybinds = table.freeze({
	Basic = "R2",
	Dodge = "B",
	Parry = "X",
	Block = "L1",
	Skill1 = "Y",
} :: {[string]: string})

Theme.actionNames = table.freeze({
	Basic = "BASIC",
	Dodge = "DODGE",
	Parry = "PARRY",
	Block = "BLOCK",
	Skill1 = "SWEEP",
} :: {[string]: string})

Theme.actionGlyphs = table.freeze({
	Basic = "*",
	Dodge = ">",
	Parry = "O",
	Block = "#",
	Skill1 = "+",
} :: {[string]: string})

Theme.powerGlyphs = table.freeze({
	Flame = "*",
	Lightning = "/",
	Frost = "+",
} :: {[string]: string})

local DEVELOPER_STRINGS = table.freeze({
	"Enter tower  |  StartRun Solo",
	"Snapshot ready",
	"Waiting for snapshot",
	"READY",
	"No active tell",
})

function Theme.developerFacingStrings(): {string}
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
	-- Classic Roblox chat occupies the top-left. Keep bars below that band.
	if type(height) == "number" and height == height and height > 0 then
		return math.max(64, math.floor(height * 0.16))
	end
	return 96
end

export type LayoutRect = {
	x: number,
	y: number,
	w: number,
	h: number,
}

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

function Theme.hudLayout(width: number, height: number): {[string]: LayoutRect}
	local viewW = if type(width) == "number" and width > 0 then width else 1280
	local viewH = if type(height) == "number" and height > 0 then height else 720
	local margin = math.max(8, math.floor(math.min(viewW, viewH) * 0.02))
	local vitalsTop = Theme.vitalsTopOffset(viewH)
	local vitalsW = math.min(260, math.max(168, math.floor(viewW * 0.28)))
	local vitalsH = math.min(64, math.max(48, math.floor(viewH * 0.12)))
	local runW = math.min(200, math.floor(viewW * 0.22))
	local runH = 32
	local bossW = math.min(360, math.floor(viewW * 0.42))
	local bossH = 36
	local actionsW = math.min(math.floor(viewW - margin * 2), 280)
	local actionsH = 48
	local actionsY = viewH - margin - actionsH
	local vitalsBottom = vitalsTop + vitalsH
	if vitalsBottom + 24 > actionsY then
		actionsH = math.max(48, actionsY - vitalsBottom - 24)
		actionsY = viewH - margin - actionsH
	end
	local sanctW = math.min(math.floor(viewW * 0.88), 640)
	local sanctTop = vitalsBottom + margin
	local sanctBottom = viewH - margin
	local sanctH = math.max(160, math.min(360, sanctBottom - sanctTop))
	if sanctTop + sanctH > sanctBottom then
		sanctH = math.max(140, sanctBottom - sanctTop)
	end
	local sanctY = sanctTop + math.max(0, math.floor((sanctBottom - sanctTop - sanctH) / 2))
	local resultH = math.min(200, math.floor(viewH * 0.40))
	local resultY = math.max(vitalsBottom + margin, math.floor((viewH - resultH) / 2))
	if resultY + resultH > viewH - margin then
		resultY = math.max(margin, viewH - margin - resultH)
	end
	return {
		vitals = { x = margin, y = vitalsTop, w = vitalsW, h = vitalsH },
		run = { x = math.floor((viewW - runW) / 2), y = margin, w = runW, h = runH },
		enemies = { x = math.floor((viewW - bossW) / 2), y = margin + runH + 6, w = bossW, h = bossH },
		sanctuary = { x = math.floor((viewW - sanctW) / 2), y = sanctY, w = sanctW, h = sanctH },
		actions = { x = math.floor((viewW - actionsW) / 2), y = actionsY, w = actionsW, h = actionsH },
		result = {
			x = math.floor(viewW * 0.08),
			y = resultY,
			w = math.floor(viewW * 0.84),
			h = resultH,
		},
	}
end

function Theme.skipMinSize(): (number, number)
	return 48, 48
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

function Theme.enemyDisplayName(archetypeId: string): string
	if archetypeId == "HollowStalker" then
		return "Hollow Stalker"
	end
	if type(archetypeId) ~= "string" or archetypeId == "" then
		return "Foe"
	end
	return archetypeId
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
	local entry = (PALETTE_RGB :: {[string]: Rgb})[name]
	if entry == nil then
		return nil
	end
	return rgbColor(entry)
end

function Theme.getTweenService(): any
	local ok, service = pcall(function()
		return game:GetService("TweenService")
	end)
	if ok then
		return service
	end
	return nil
end

local activeTweens: {[Instance]: any} = {}

function Theme.tween(instance: Instance, duration: number, props: {[string]: any}): boolean
	local previous = activeTweens[instance]
	if previous ~= nil then
		pcall(function()
			previous:Cancel()
		end)
		activeTweens[instance] = nil
	end
	local tweenService = Theme.getTweenService()
	if tweenService == nil then
		for key, value in pairs(props) do
			(instance :: any)[key] = value
		end
		return false
	end
	local created: any = nil
	local ok = pcall(function()
		local info = TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		created = tweenService:Create(instance, info, props)
		created:Play()
		created.Completed:Connect(function()
			if activeTweens[instance] == created then
				activeTweens[instance] = nil
			end
		end)
	end)
	if not ok then
		for key, value in pairs(props) do
			(instance :: any)[key] = value
		end
		return false
	end
	activeTweens[instance] = created
	return true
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

function Theme.stylePanel(panel: Frame)
	if not Theme.hasRobloxVisuals() then
		return
	end
	local fill = Theme.color("panel")
	if fill ~= nil then
		panel.BackgroundColor3 = fill
	end
	panel.BackgroundTransparency = 0.08
	panel.BorderSizePixel = 0
	Theme.applyCorner(panel, 10)
	Theme.applyStroke(panel, "stroke", 1.4)
	Theme.applyVerticalGradient(panel, "panelRaised", "obsidian")
end

function Theme.styleButton(button: TextButton, accentName: string?)
	if not Theme.hasRobloxVisuals() then
		return
	end
	local fill = Theme.color(if accentName == "ember" then "ember" else "slate")
	if fill ~= nil then
		button.BackgroundColor3 = fill
	end
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	button.Font = Enum.Font.GothamBold
	button.TextSize = 14
	local text = Theme.color("ivory")
	if text ~= nil then
		button.TextColor3 = text
	end
	Theme.applyCorner(button, 8)
	Theme.applyStroke(button, accentName or "purple", 1.2)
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
			Theme.tween(button, 0.12, {BackgroundColor3 = hover})
		end
	end
	local function showRest()
		local rest = restColor()
		if rest ~= nil then
			Theme.tween(button, 0.12, {BackgroundColor3 = rest})
		end
	end
	button.MouseEnter:Connect(showHover)
	button.MouseLeave:Connect(showRest)
	button.SelectionGained:Connect(showHover)
	button.SelectionLost:Connect(showRest)
	local existing = button:FindFirstChildOfClass("UIScale")
	local scale: UIScale
	if existing ~= nil then
		scale = existing
	else
		scale = Instance.new("UIScale")
		scale.Parent = button
	end
	button.MouseButton1Down:Connect(function()
		Theme.tween(button, 0.08, {BackgroundTransparency = 0.12})
		Theme.tween(scale, 0.08, {Scale = 0.96})
	end)
	button.MouseButton1Up:Connect(function()
		Theme.tween(button, 0.08, {BackgroundTransparency = 0})
		Theme.tween(scale, 0.1, {Scale = 1})
	end)
end

function Theme.setBarFill(fill: Frame, ratio: number, animate: boolean)
	local clamped = math.clamp(ratio, 0, 1)
	if math.abs(fill.Size.X.Scale - clamped) < 0.001 and fill.Size.X.Offset == 0 then
		return
	end
	local goal = UDim2.new(clamped, 0, 1, 0)
	if animate then
		Theme.tween(fill, 0.18, {Size = goal})
	else
		fill.Size = goal
	end
end

function Theme.playEntrance(panel: GuiObject)
	if not Theme.hasRobloxVisuals() then
		panel.Visible = true
		return
	end
	panel.Visible = true
	panel.BackgroundTransparency = 0.35
	Theme.tween(panel, 0.22, {BackgroundTransparency = 0.08})
	local existing = panel:FindFirstChildOfClass("UIScale")
	local scale: UIScale
	if existing ~= nil then
		scale = existing
	else
		scale = Instance.new("UIScale")
		scale.Parent = panel
	end
	scale.Scale = 0.94
	Theme.tween(scale, 0.18, {Scale = 1})
end

function Theme.playPulse(target: GuiObject)
	if not Theme.hasRobloxVisuals() then
		return
	end
	local existing = target:FindFirstChildOfClass("UIScale")
	local scale: UIScale
	if existing ~= nil then
		scale = existing
	else
		scale = Instance.new("UIScale")
		scale.Parent = target
	end
	scale.Scale = 1.06
	Theme.tween(scale, 0.16, {Scale = 1})
end

return table.freeze(Theme)
