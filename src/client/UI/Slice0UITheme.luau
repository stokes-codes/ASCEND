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
	-- The defeat screen.
	void = table.freeze({12, 6, 20}),
	violetDeep = table.freeze({58, 24, 98}),
	violet = table.freeze({168, 112, 232}),
	lilac = table.freeze({218, 194, 248}),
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
	local sanctW = math.min(math.floor(viewW * 0.88), 640)
	local sanctTop = vitalsBottom + margin
	local sanctBottom = viewH - margin
	local sanctH = math.max(220, math.min(360, sanctBottom - sanctTop))
	if sanctTop + sanctH > sanctBottom then
		sanctH = math.max(180, sanctBottom - sanctTop)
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

-- What the defeat screen shows, in seconds after the defeat. The first 0.16 s are under the impact frame.
-- It is dark after 1.95 s, just before the server brings the new body (C14, 2 s).
function Theme.defeatLook(age: number, reduced: boolean): DefeatLook
	local title = smooth((age - 0.2) / 0.5)
	local settle = 1 - math.clamp((age - 0.2) / 1.1, 0, 1)
	return {
		shade = smooth(age / 0.45),
		title = title,
		titleScale = if reduced then 1 else 1 + 0.22 * settle * settle * settle,
		rule = if reduced then 1 else smooth((age - 0.35) / 0.6),
		close = smooth((age - 1.6) / 0.35),
		ash = not reduced,
	}
end

-- How much of the defeat screen is left, in seconds after the return to the Sanctuary.
function Theme.defeatLift(age: number): number
	return 1 - smooth(age / 0.45)
end

-- Title and line sit above the middle and the note below it, so the body is never covered.
function Theme.defeatLayout(width: number, height: number): {[string]: LayoutRect}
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

local activeTweens: {[any]: any} = {}
local tweenConnections: {[any]: any} = {}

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

function Theme.tween(instance: any, duration: number, props: {[string]: any}, easingStyle: any?, easingDirection: any?): boolean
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
			Theme.tween(scale, 0.12, {Scale = Theme.clickHoverScale()})
		end
	end
	local function showRest()
		hovering = false
		if not pressed then
			Theme.tween(scale, 0.12, {Scale = Theme.clickRestScale()})
		end
	end
	local function press()
		pressed = true
		if Theme.reducedMotionEnabled() then
			scale.Scale = Theme.clickPressScale()
			return
		end
		Theme.tween(scale, 0.07, {Scale = Theme.clickPressScale()})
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
			Theme.tween(scale, 0.1, {Scale = Theme.clickBounceScale()}, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			task.delay(0.1, function()
				if button.Parent == nil or scale.Parent == nil then
					return
				end
				if not pressed then
					Theme.tween(scale, 0.1, {Scale = restScale()})
				end
			end)
		else
			Theme.tween(scale, 0.12, {Scale = restScale()})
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
	local function isPressInput(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
			or input.KeyCode == Enum.KeyCode.ButtonA
	end
	button.MouseButton1Down:Connect(press)
	button.MouseButton1Up:Connect(release)
	button.InputBegan:Connect(function(input: InputObject)
		if isPressInput(input) then
			press()
		end
	end)
	button.InputEnded:Connect(function(input: InputObject)
		if isPressInput(input) then
			release()
		end
	end)
	button.Activated:Connect(function()
		if pressed then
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
	Theme.bindClickMotion(button)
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

type PanelRuntime = {
	state: PanelMotionState,
	scale: UIScale?,
	token: number,
	restTransparency: number,
	destroyBound: boolean,
	onClosed: (() -> ())?,
	suppressed: {GuiButton}?,
}

local panelRuntime: {[any]: PanelRuntime} = {}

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
	local suppressed: {GuiButton} = {}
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
	local faded = Theme.tween(panel, Theme.panelOpenDuration(), {BackgroundTransparency = runtime.restTransparency})
	local scaled = false
	if scale ~= nil then
		scaled = Theme.tween(scale, Theme.panelOpenDuration(), {Scale = Theme.panelRestScale()})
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
	local faded = Theme.tween(panel, Theme.panelCloseDuration(), {BackgroundTransparency = 1})
	local scaled = false
	if scale ~= nil then
		scaled = Theme.tween(scale, Theme.panelCloseDuration(), {Scale = Theme.panelCloseToScale()})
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
	Theme.tween(scale, 0.16, {Scale = Theme.panelRestScale()})
end

return table.freeze(Theme)
