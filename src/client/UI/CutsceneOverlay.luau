--!strict
-- Passive client-only cutscene overlay. G01 can mount this and call show/hide.
-- Nothing here auto-plays a cutscene, talks to the server, or binds remotes.
-- Layout, skip debounce, and copy stay engine-free so CLI tests can require this module.
-- Roblox constructors no-op when Instance/Color3/UserInputService are missing.
-- Skip: click/tap the bottom-right button, Return on keyboard, and ButtonA when
-- the Skip button is focused (standard Roblox Activated). Space (Jump) and
-- ButtonB (D04 Dodge) are not skip keys.

local Theme = require("./Slice0UITheme")

local CutsceneOverlay = {}

export type LayoutRect = Theme.LayoutRect

export type OverlayLayout = {
	topBar: LayoutRect,
	bottomBar: LayoutRect,
	title: LayoutRect,
	subtitle: LayoutRect,
	skip: LayoutRect,
	pad: number,
}

export type SkipStyle = {
	fill: Theme.Rgb,
	fillDeep: Theme.Rgb,
	hover: Theme.Rgb,
	stroke: Theme.Rgb,
	text: Theme.Rgb,
	anchorX: number,
	anchorY: number,
	minWidth: number,
	minHeight: number,
}

export type ShowOptions = {
	title: string?,
	subtitle: string?,
	speaker: string?,
	onSkip: (() -> ())?,
	reducedMotion: boolean?,
}

export type OverlayInspect = {
	visible: boolean,
	destroyed: boolean,
	title: string,
	subtitle: string,
	speaker: string,
	skipConsumed: boolean,
	inputBound: boolean,
	reducedMotion: boolean,
	animated: boolean,
	displayOrder: number,
	skipAnchorX: number,
	skipAnchorY: number,
	skipLabel: string,
	layout: OverlayLayout,
}

export type CutsceneOverlayHandle = {
	show: (options: ShowOptions?) -> (),
	setSubtitle: (text: string?, speaker: string?) -> (),
	hide: () -> (),
	isVisible: () -> boolean,
	destroy: () -> (),
	requestSkip: () -> (),
	inspect: () -> OverlayInspect,
}

-- Above the combat HUD (default 0) and under DefeatScreen (50).
local DISPLAY_ORDER = 40
local SKIP_LABEL = "SKIP  >>"
local DEFAULT_WIDTH = 1280
local DEFAULT_HEIGHT = 720
local LETTERBOX_TWEEN = 0.22

CutsceneOverlay.copy = table.freeze({
	skip = SKIP_LABEL,
	skipWord = "SKIP",
	skipChevron = ">>",
})

function CutsceneOverlay.displayOrder(): number
	return DISPLAY_ORDER
end

-- BottomLetterbox is anchored by its lower edge.
function CutsceneOverlay.bottomOffset(shown: boolean, height: number): number
	return if shown then 0 else height
end

function CutsceneOverlay.letterboxDuration(reduced: boolean): number
	if reduced then
		return 0
	end
	return LETTERBOX_TWEEN
end

function CutsceneOverlay.skipMinSize(): (number, number)
	return 48, 48
end

function CutsceneOverlay.skipStyle(): SkipStyle
	return {
		fill = Theme.paletteRgb.crimson,
		fillDeep = Theme.paletteRgb.crimsonDeep,
		hover = Theme.paletteRgb.crimsonSheen,
		stroke = Theme.paletteRgb.edge,
		text = Theme.paletteRgb.ivory,
		anchorX = 1,
		anchorY = 1,
		minWidth = 48,
		minHeight = 48,
	}
end

function CutsceneOverlay.isSkipInput(keyName: string?, _userInputType: string?): boolean
	-- Return matches D04 victory Skip. Space is Jump and ButtonB is Dodge, so
	-- those keys must not skip. ButtonA reaches Skip through Activated when focused.
	return keyName == "Return"
end

function CutsceneOverlay.formatTitle(title: string?): string
	if type(title) ~= "string" then
		return ""
	end
	local trimmed = string.gsub(title, "^%s+", "")
	trimmed = string.gsub(trimmed, "%s+$", "")
	return trimmed
end

function CutsceneOverlay.formatSubtitle(text: string?, speaker: string?): string
	local line = CutsceneOverlay.formatTitle(text)
	local who = CutsceneOverlay.formatTitle(speaker)
	if line == "" then
		return ""
	end
	if who == "" then
		return line
	end
	return who .. "  ·  " .. line
end

-- Leave time to read even the shortest Keeper shot before the next cut.
function CutsceneOverlay.revealDuration(length: number, reduced: boolean): number
	if reduced or length <= 1 then
		return 0
	end
	return math.min(0.8, length / 44)
end

local function viewSize(width: number, height: number): (number, number)
	local viewW = if type(width) == "number" and width == width and width > 0 then width else DEFAULT_WIDTH
	local viewH = if type(height) == "number" and height == height and height > 0 then height else DEFAULT_HEIGHT
	return viewW, viewH
end

function CutsceneOverlay.safePad(width: number, height: number, insetRight: number?, insetBottom: number?): number
	local viewW, viewH = viewSize(width, height)
	local compact = viewH < 500 or viewW < 960
	local base = if compact then 20 else 16
	local insetX = if type(insetRight) == "number" and insetRight == insetRight then math.max(0, insetRight) else 0
	local insetY = if type(insetBottom) == "number" and insetBottom == insetBottom then math.max(0, insetBottom) else 0
	local inset = math.max(insetX, insetY)
	local extra = if compact then 12 else 8
	return math.max(base, math.floor(inset + extra))
end

function CutsceneOverlay.layout(
	width: number,
	height: number,
	insetRight: number?,
	insetBottom: number?
): OverlayLayout
	local viewW, viewH = viewSize(width, height)
	local compact = viewH < 500 or viewW < 960
	local pad = CutsceneOverlay.safePad(viewW, viewH, insetRight, insetBottom)
	local barH = math.clamp(math.floor(viewH * 0.10), 36, 88)
	local skipW = if compact then 112 else 128
	local skipH = 48
	local skipX = viewW - pad - skipW
	local skipY = viewH - pad - skipH
	if skipX < pad then
		skipW = math.max(48, viewW - pad * 2)
		skipX = viewW - pad - skipW
	end
	if skipY < pad then
		skipY = math.max(0, viewH - skipH)
	end

	local titleH = if compact then 28 else 34
	local titleW = math.min(math.floor(viewW * 0.72), 640)
	local titleX = math.floor((viewW - titleW) / 2)
	local titleY = barH + 8

	-- On narrow screens stack the dialogue above Skip. Reserve a rail for the speaker.
	local room = skipX - 16 - pad
	local stacked = room < 320
	local subtitleW = math.min(760, if stacked then viewW - 2 * pad else room)
	local subtitleX = math.floor((viewW - subtitleW) / 2)
	if not stacked then
		subtitleX = math.min(subtitleX, skipX - 16 - subtitleW)
	end
	local subtitleH = if subtitleW < 300 then 60 elseif compact then 44 else 52
	local baseline = if stacked then skipY - 8 else viewH - math.max(8, insetBottom or 0)
	local subtitleY = baseline - subtitleH
	local bottomH = math.max(barH, viewH - subtitleY + 30)

	return {
		topBar = { x = 0, y = 0, w = viewW, h = barH },
		bottomBar = { x = 0, y = viewH - bottomH, w = viewW, h = bottomH },
		title = { x = titleX, y = titleY, w = titleW, h = titleH },
		subtitle = { x = subtitleX, y = subtitleY, w = subtitleW, h = subtitleH },
		skip = { x = skipX, y = skipY, w = skipW, h = skipH },
		pad = pad,
	}
end

function CutsceneOverlay.layoutFits(width: number, height: number, insetRight: number?, insetBottom: number?): boolean
	local viewW, viewH = viewSize(width, height)
	local layout = CutsceneOverlay.layout(viewW, viewH, insetRight, insetBottom)
	if not Theme.rectInside(layout.skip, viewW, viewH) then
		return false
	end
	if layout.skip.w < 48 or layout.skip.h < 48 then
		return false
	end
	if layout.skip.x + layout.skip.w > viewW - layout.pad + 0.5 then
		return false
	end
	if layout.skip.y + layout.skip.h > viewH - layout.pad + 0.5 then
		return false
	end
	if Theme.rectsOverlap(layout.skip, layout.subtitle) then
		return false
	end
	if Theme.rectsOverlap(layout.skip, layout.title) then
		return false
	end
	if not Theme.rectInside(layout.subtitle, viewW, viewH) then
		return false
	end
	if not Theme.rectInside(layout.title, viewW, viewH) then
		return false
	end
	return true
end

local function tryService(name: string): any
	local ok, service = pcall(function()
		return game:GetService(name)
	end)
	if ok then
		return service
	end
	return nil
end

local function readGuiInset(): (number, number)
	local guiService = tryService("GuiService")
	if guiService == nil then
		return 0, 0
	end
	local insetRight = 0
	local insetBottom = 0
	pcall(function()
		local topLeft, bottomRight = guiService:GetGuiInset()
		if topLeft ~= nil and bottomRight ~= nil then
			insetRight = math.max(0, bottomRight.X)
			insetBottom = math.max(0, bottomRight.Y)
		end
	end)
	return insetRight, insetBottom
end

local missingPlayerGuiWarned = false

local function emitWarn(message: string)
	pcall(function()
		warn(message)
	end)
end

local function warnMissingPlayerGui()
	if missingPlayerGuiWarned then
		return
	end
	missingPlayerGuiWarned = true
	emitWarn("[ASCEND] CutsceneOverlay: PlayerGui could not be resolved; overlay GUI was not mounted.")
end

local function resolveParent(parent: any): any
	if parent ~= nil then
		return parent
	end
	local players = tryService("Players")
	if players == nil then
		return nil
	end
	local localPlayer = players.LocalPlayer
	if localPlayer == nil then
		return nil
	end
	local ok, playerGui = pcall(function()
		return localPlayer:FindFirstChildOfClass("PlayerGui") or localPlayer:WaitForChild("PlayerGui", 2)
	end)
	if ok then
		return playerGui
	end
	return nil
end

local function paint(name: string): Color3?
	return Theme.color(name)
end

local function disconnectAll(connections: { any })
	for index = #connections, 1, -1 do
		local connection = connections[index]
		if connection ~= nil then
			pcall(function()
				connection:Disconnect()
			end)
		end
		connections[index] = nil
	end
end

local function new(parent: any): CutsceneOverlayHandle
	local host = resolveParent(parent)
	if host == nil then
		warnMissingPlayerGui()
	end
	local destroyed = false
	local visible = false
	local skipConsumed = false
	local inputBound = false
	local reducedMotion = false
	local titleText = ""
	local subtitleText = ""
	local speakerText = ""
	local onSkip: (() -> ())? = nil
	local viewW = DEFAULT_WIDTH
	local viewH = DEFAULT_HEIGHT
	local insetRight = 0
	local insetBottom = 0
	local generation = 0

	local gui: ScreenGui? = nil
	local topBar: Frame? = nil
	local bottomBar: Frame? = nil
	local titleBanner: Frame? = nil
	local titleLabel: TextLabel? = nil
	local subtitleLabel: TextLabel? = nil
	local nameplate: TextLabel? = nil
	local skipButton: TextButton? = nil
	local connections: { any } = {}
	local inputConnections: { any } = {}

	local function currentLayout(): OverlayLayout
		local layout = CutsceneOverlay.layout(viewW, viewH, insetRight, insetBottom)
		-- The roll prompt sits below this overlay at 76% of screen height.
		if subtitleText == "" then
			layout.bottomBar.h = layout.topBar.h
			layout.bottomBar.y = viewH - layout.bottomBar.h
		end
		return layout
	end

	local function applyCopy()
		if titleLabel ~= nil then
			titleLabel.Text = titleText
		end
		if titleBanner ~= nil then
			titleBanner.Visible = titleText ~= ""
		end
		local plate = nameplate
		if plate then
			plate.Text = string.upper(speakerText)
			plate.Visible = visible and speakerText ~= "" and subtitleText ~= ""
		end
		local line = subtitleLabel
		if line then
			Theme.cancelTween(line)
			line.Text = subtitleText
			line.Visible = visible and subtitleText ~= ""
			line.MaxVisibleGraphemes = -1
			if line.Visible and speakerText ~= "" and not reducedMotion then
				local count = 0
				for _ in utf8.graphemes(subtitleText) do
					count += 1
				end
				local duration = CutsceneOverlay.revealDuration(count, reducedMotion)
				if duration > 0 then
					line.MaxVisibleGraphemes = 1
					Theme.tween(line, duration, { MaxVisibleGraphemes = count }, Enum.EasingStyle.Linear)
				end
			end
		end
	end

	local function applyLayout()
		local layout = currentLayout()
		if topBar ~= nil then
			topBar.Size = UDim2.new(1, 0, 0, layout.topBar.h)
		end
		if bottomBar ~= nil then
			bottomBar.Size = UDim2.new(1, 0, 0, layout.bottomBar.h)
		end
		if titleBanner ~= nil then
			titleBanner.Position = UDim2.fromOffset(layout.title.x, layout.title.y)
			titleBanner.Size = UDim2.fromOffset(layout.title.w, layout.title.h)
		end
		if subtitleLabel ~= nil then
			subtitleLabel.TextSize = if layout.subtitle.h == 52 then 20 else 16
			subtitleLabel.Position = UDim2.fromOffset(layout.subtitle.x, layout.subtitle.y)
			subtitleLabel.Size = UDim2.fromOffset(layout.subtitle.w, layout.subtitle.h)
		end
		if nameplate ~= nil then
			nameplate.Position = UDim2.fromOffset(layout.subtitle.x + layout.subtitle.w / 2, layout.subtitle.y - 24)
		end
		if skipButton ~= nil then
			skipButton.AnchorPoint = Vector2.new(1, 1)
			skipButton.Position = UDim2.new(1, -layout.pad, 1, -layout.pad)
			skipButton.Size = UDim2.fromOffset(layout.skip.w, layout.skip.h)
		end
	end

	local function readViewport()
		insetRight, insetBottom = readGuiInset()
		if gui ~= nil then
			local size = gui.AbsoluteSize
			if size.X > 0 and size.Y > 0 then
				viewW = size.X
				viewH = size.Y
			end
		end
	end

	local function setLetterboxShown(shown: boolean, animate: boolean)
		-- Headless tests never build the letterbox frames. Return before touching UDim2.
		if topBar == nil and bottomBar == nil then
			return
		end
		local layout = currentLayout()
		local topGoal = if shown then UDim2.fromOffset(0, 0) else UDim2.fromOffset(0, -layout.topBar.h)
		local bottomGoal = UDim2.new(0, 0, 1, CutsceneOverlay.bottomOffset(shown, layout.bottomBar.h))
		-- Copy into annotated locals so the legacy solver keeps Frame? after the
		-- combined nil check above, which otherwise refines bottomBar to Frame.
		local top: Frame? = topBar
		if top ~= nil then
			Theme.cancelTween(top)
			if animate then
				Theme.tween(top, LETTERBOX_TWEEN, { Position = topGoal })
			else
				top.Position = topGoal
			end
		end
		local bottom: Frame? = bottomBar
		if bottom ~= nil then
			Theme.cancelTween(bottom)
			if animate then
				Theme.tween(bottom, LETTERBOX_TWEEN, { Position = bottomGoal })
			else
				bottom.Position = bottomGoal
			end
		end
	end

	local function unbindInput()
		disconnectAll(inputConnections)
		inputBound = false
	end

	local function requestSkip()
		if destroyed or not visible or skipConsumed then
			return
		end
		skipConsumed = true
		local callback = onSkip
		if callback ~= nil then
			local ok, err = pcall(function()
				callback()
			end)
			if not ok then
				emitWarn("[ASCEND] CutsceneOverlay onSkip failed: " .. tostring(err))
			end
		end
	end

	local function focusSkip()
		local skip: TextButton? = skipButton
		if skip == nil then
			return
		end
		local userInput = tryService("UserInputService")
		local guiService = tryService("GuiService")
		if userInput == nil or guiService == nil then
			return
		end
		local gamepadEnabled = false
		pcall(function()
			gamepadEnabled = userInput.GamepadEnabled == true
		end)
		if not gamepadEnabled then
			return
		end
		pcall(function()
			guiService.SelectedObject = skip
		end)
	end

	local function clearSkipFocus()
		local skip: TextButton? = skipButton
		if skip == nil then
			return
		end
		local guiService = tryService("GuiService")
		if guiService == nil then
			return
		end
		pcall(function()
			if guiService.SelectedObject == skip then
				guiService.SelectedObject = nil
			end
		end)
	end

	local function disableGui()
		local currentGui: ScreenGui? = gui
		if currentGui ~= nil then
			currentGui.Enabled = false
		end
	end

	local function bindInput()
		unbindInput()
		if destroyed or not visible then
			return
		end
		local userInput = tryService("UserInputService")
		if userInput == nil then
			return
		end
		local ok, connection = pcall(function()
			return userInput.InputBegan:Connect(function(input: InputObject, processed: boolean)
				if processed or destroyed or not visible then
					return
				end
				local keyName = ""
				local inputType = ""
				pcall(function()
					keyName = input.KeyCode.Name
					inputType = input.UserInputType.Name
				end)
				if CutsceneOverlay.isSkipInput(keyName, inputType) then
					requestSkip()
				end
			end)
		end)
		if ok and connection ~= nil then
			table.insert(inputConnections, connection)
			inputBound = true
		end
	end

	local function hideNow()
		generation += 1
		visible = false
		applyCopy()
		unbindInput()
		clearSkipFocus()
		if skipButton ~= nil then
			skipButton.Visible = false
			skipButton.Active = false
		end
		setLetterboxShown(false, false)
		disableGui()
	end

	local function buildVisuals()
		if host == nil or not Theme.hasRobloxVisuals() then
			return
		end
		local created = Instance.new("ScreenGui")
		created.Name = "ASCENDCutscene"
		created.ResetOnSpawn = false
		created.IgnoreGuiInset = true
		created.DisplayOrder = DISPLAY_ORDER
		created.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		created.Enabled = false
		created.Parent = host
		gui = created

		local top = Instance.new("Frame")
		top.Name = "TopLetterbox"
		top.BackgroundColor3 = paint("obsidian") or Color3.fromRGB(10, 9, 12)
		top.BackgroundTransparency = 0.06
		top.BorderSizePixel = 0
		top.Size = UDim2.new(1, 0, 0, 72)
		top.Position = UDim2.fromOffset(0, -72)
		top.ZIndex = 1
		top.Parent = created
		Theme.applyVerticalGradient(top, "obsidian", "charcoal")
		topBar = top

		local bottom = Instance.new("Frame")
		bottom.Name = "BottomLetterbox"
		bottom.BackgroundColor3 = paint("obsidian") or Color3.fromRGB(10, 9, 12)
		bottom.BackgroundTransparency = 0.06
		bottom.BorderSizePixel = 0
		bottom.AnchorPoint = Vector2.new(0, 1)
		bottom.Size = UDim2.new(1, 0, 0, 72)
		bottom.Position = UDim2.new(0, 0, 1, 0)
		bottom.ZIndex = 1
		bottom.Parent = created
		Theme.applyVerticalGradient(bottom, "charcoal", "obsidian")
		bottomBar = bottom

		local banner = Instance.new("Frame")
		banner.Name = "TitleBanner"
		banner.BackgroundColor3 = paint("obsidian") or Color3.fromRGB(10, 9, 12)
		banner.BackgroundTransparency = 0.12
		banner.BorderSizePixel = 0
		banner.Visible = false
		banner.ZIndex = 2
		banner.Parent = created
		Theme.applyCorner(banner, 10)
		Theme.applyStroke(banner, "edge", 1.1)
		Theme.applyVerticalGradient(banner, "charcoal", "obsidian")
		local mist = Instance.new("Frame")
		mist.Name = "MistWash"
		mist.BackgroundColor3 = paint("mist") or Color3.fromRGB(26, 18, 32)
		mist.BackgroundTransparency = 0.72
		mist.BorderSizePixel = 0
		mist.Size = UDim2.fromScale(1, 1)
		mist.Active = false
		mist.ZIndex = 2
		mist.Parent = banner
		Theme.applyCorner(mist, 10)
		titleBanner = banner

		local title = Instance.new("TextLabel")
		title.Name = "Title"
		title.BackgroundTransparency = 1
		title.Size = UDim2.fromScale(1, 1)
		title.Text = ""
		title.ZIndex = 3
		Theme.styleLabel(title, 18, "ivory", true)
		title.TextXAlignment = Enum.TextXAlignment.Center
		title.Parent = banner
		titleLabel = title

		local speaker = Instance.new("TextLabel")
		speaker.Name = "Speaker"
		speaker.AnchorPoint = Vector2.new(0.5, 0)
		speaker.Size = UDim2.fromOffset(136, 22)
		speaker.BackgroundColor3 = paint("panelRaised") or Color3.fromRGB(32, 28, 36)
		speaker.BorderSizePixel = 0
		speaker.Font = Enum.Font.GothamBold
		speaker.TextSize = 13
		speaker.TextColor3 = paint("gold") or Color3.fromRGB(206, 168, 78)
		speaker.TextTruncate = Enum.TextTruncate.AtEnd
		speaker.Visible = false
		speaker.ZIndex = 3
		speaker.Parent = created
		Theme.applyCorner(speaker, 4)
		Theme.applyStroke(speaker, "gold", 1)
		nameplate = speaker

		local subtitle = Instance.new("TextLabel")
		subtitle.Name = "Subtitle"
		subtitle.BackgroundTransparency = 1
		subtitle.Text = ""
		subtitle.Visible = false
		subtitle.ZIndex = 3
		Theme.styleLabel(subtitle, 16, "parchment", false)
		subtitle.TextXAlignment = Enum.TextXAlignment.Center
		subtitle.TextWrapped = true
		subtitle.Parent = created
		subtitleLabel = subtitle

		local skip = Instance.new("TextButton")
		skip.Name = "Skip"
		skip.AnchorPoint = Vector2.new(1, 1)
		skip.Position = UDim2.new(1, -16, 1, -16)
		skip.Size = UDim2.fromOffset(128, 48)
		skip.BackgroundColor3 = paint("crimson") or Color3.fromRGB(168, 36, 44)
		skip.BorderSizePixel = 0
		skip.AutoButtonColor = false
		skip.Text = ""
		skip.Visible = false
		skip.Active = false
		skip.Selectable = true
		skip.ZIndex = 4
		skip.Parent = created
		Theme.applyCorner(skip, Theme.buttonCornerRadius())
		Theme.applyStroke(skip, "edge", 1.4)
		Theme.applyVerticalGradient(skip, "crimson", "crimsonDeep")
		local constraint = Instance.new("UISizeConstraint")
		constraint.MinSize = Vector2.new(48, 48)
		constraint.Parent = skip
		Theme.bindHoverPress(skip, "crimsonSheen", "crimson")
		skipButton = skip

		-- Keep the lettering off the gradient so the word and arrows stay ivory together.
		local caption = Instance.new("TextLabel")
		caption.Name = "Caption"
		caption.BackgroundTransparency = 1
		caption.Size = UDim2.fromScale(1, 1)
		caption.Font = Enum.Font.GothamBold
		caption.Text = CutsceneOverlay.copy.skip
		caption.TextSize = 18
		caption.TextColor3 = paint("ivory") or Color3.fromRGB(246, 240, 228)
		caption.ZIndex = 5
		caption.Parent = skip

		table.insert(
			connections,
			skip.Activated:Connect(function()
				requestSkip()
			end)
		)
		table.insert(
			connections,
			created:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
				if destroyed then
					return
				end
				readViewport()
				applyLayout()
				if visible then
					setLetterboxShown(true, false)
				end
			end)
		)
	end

	buildVisuals()

	local function show(options: ShowOptions?)
		if destroyed then
			return
		end
		generation += 1
		local token = generation
		local opts: ShowOptions = if type(options) == "table" then options else {}
		titleText = CutsceneOverlay.formatTitle(opts.title)
		subtitleText = CutsceneOverlay.formatTitle(opts.subtitle)
		speakerText = CutsceneOverlay.formatTitle(opts.speaker)
		onSkip = if type(opts.onSkip) == "function" then opts.onSkip else nil
		skipConsumed = false
		if type(opts.reducedMotion) == "boolean" then
			reducedMotion = opts.reducedMotion
		else
			reducedMotion = Theme.reducedMotionEnabled()
		end
		visible = true
		readViewport()
		applyCopy()
		applyLayout()
		if gui ~= nil then
			gui.Enabled = true
		end
		if skipButton ~= nil then
			skipButton.Visible = true
			skipButton.Active = true
		end
		focusSkip()
		local animate = CutsceneOverlay.letterboxDuration(reducedMotion) > 0
		setLetterboxShown(true, animate)
		bindInput()
		if animate and gui ~= nil then
			task.delay(LETTERBOX_TWEEN, function()
				if destroyed or generation ~= token or not visible then
					return
				end
				setLetterboxShown(true, false)
			end)
		end
	end

	local function setSubtitle(text: string?, speaker: string?)
		if destroyed then
			return
		end
		local line = CutsceneOverlay.formatTitle(text)
		local who = CutsceneOverlay.formatTitle(speaker)
		if line == subtitleText and who == speakerText then
			return
		end
		local changedBand = (line == "") ~= (subtitleText == "")
		subtitleText, speakerText = line, who
		applyCopy()
		if visible and changedBand then
			applyLayout()
		end
	end

	local function hide()
		if destroyed then
			return
		end
		if not visible then
			unbindInput()
			return
		end
		generation += 1
		local token = generation
		visible = false
		applyCopy()
		unbindInput()
		clearSkipFocus()
		if skipButton ~= nil then
			skipButton.Visible = false
			skipButton.Active = false
		end
		local animate = CutsceneOverlay.letterboxDuration(reducedMotion) > 0
		setLetterboxShown(false, animate)
		-- Headless mounts have no ScreenGui and no task.delay. Snap closed.
		local currentGui: ScreenGui? = gui
		if not animate or currentGui == nil then
			disableGui()
			return
		end
		task.delay(LETTERBOX_TWEEN, function()
			if destroyed or generation ~= token or visible then
				return
			end
			disableGui()
		end)
	end

	local function isVisible(): boolean
		return visible and not destroyed
	end

	local function destroy()
		if destroyed then
			return
		end
		hideNow()
		destroyed = true
		onSkip = nil
		disconnectAll(connections)
		unbindInput()
		local top: Frame? = topBar
		if top ~= nil then
			Theme.cancelTween(top)
		end
		local bottom: Frame? = bottomBar
		if bottom ~= nil then
			Theme.cancelTween(bottom)
		end
		local skip: TextButton? = skipButton
		if skip ~= nil then
			Theme.cancelTween(skip)
			local stroke = skip:FindFirstChildOfClass("UIStroke")
			if stroke ~= nil then
				Theme.cancelTween(stroke)
			end
			local scale = skip:FindFirstChildOfClass("UIScale")
			if scale ~= nil then
				Theme.cancelTween(scale)
			end
		end
		local currentGui: ScreenGui? = gui
		if currentGui ~= nil then
			pcall(function()
				currentGui:Destroy()
			end)
			gui = nil
		end
		topBar = nil
		bottomBar = nil
		titleBanner = nil
		titleLabel = nil
		subtitleLabel = nil
		nameplate = nil
		skipButton = nil
	end

	local function inspect(): OverlayInspect
		return {
			visible = visible and not destroyed,
			destroyed = destroyed,
			title = titleText,
			subtitle = subtitleText,
			speaker = speakerText,
			skipConsumed = skipConsumed,
			inputBound = inputBound,
			reducedMotion = reducedMotion,
			animated = visible and CutsceneOverlay.letterboxDuration(reducedMotion) > 0,
			displayOrder = DISPLAY_ORDER,
			skipAnchorX = 1,
			skipAnchorY = 1,
			skipLabel = SKIP_LABEL,
			layout = currentLayout(),
		}
	end

	return {
		show = show,
		setSubtitle = setSubtitle,
		hide = hide,
		isVisible = isVisible,
		destroy = destroy,
		requestSkip = requestSkip,
		inspect = inspect,
	}
end

CutsceneOverlay.new = new
CutsceneOverlay.mount = new

return table.freeze(CutsceneOverlay)
