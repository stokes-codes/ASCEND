--!strict
-- Cinematic floor-cleared veil. Atmosphere only: the Result panel still owns the
-- title, spoils, countdown and Skip so C13 and U01 hooks stay on ASCENDSlice0.Result.
-- Layout, copy, and inspect state stay engine-free so CLI tests can require this module.

local Theme = require("./Slice0UITheme")

local VictoryScreen = {}

-- Above the combat HUD (0) and cutscene (40), under the defeat veil (50).
-- Slice0UI raises ASCENDSlice0 above this veil while Result is showing.
local DISPLAY_ORDER = 48
local MOTES = 22
local GLOW_LAYERS = 10
local TITLE_SIZE = 50
local DEFAULT_WIDTH = 1280
local DEFAULT_HEIGHT = 720

export type ShowOptions = {
	floor: number?,
	title: string?,
	reducedMotion: boolean?,
}

export type VictoryInspect = {
	visible: boolean,
	destroyed: boolean,
	reducedMotion: boolean,
	animated: boolean,
	displayOrder: number,
	title: string,
	floorLabel: string,
	shade: number,
	titleAlpha: number,
	rule: number,
	rewards: number,
	motes: boolean,
	hiding: boolean,
	connections: number,
}

export type VictoryScreenHandle = {
	show: (options: ShowOptions?) -> (),
	hide: () -> (),
	isVisible: () -> boolean,
	destroy: () -> (),
	inspect: () -> VictoryInspect,
}

type Edge = { frame: Frame, strength: number }
type Mote = { frame: Frame, x: number, y: number, speed: number, sway: number, phase: number }

function VictoryScreen.displayOrder(): number
	return DISPLAY_ORDER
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

local function paint(name: string): Color3
	return Theme.color(name) or Color3.new()
end

local function disconnect(connection: any)
	if connection ~= nil then
		pcall(function()
			connection:Disconnect()
		end)
	end
end

function VictoryScreen.new(parent: any?): VictoryScreenHandle
	local host = resolveParent(parent)
	local destroyed = false
	local visible = false
	local reduced = false
	local titleText = Theme.victoryTitle(nil)
	local floorLabel = Theme.victoryFloorCaption(nil)
	local shownAt: number? = nil
	local hiddenAt: number? = nil
	local held = 0
	local viewW = DEFAULT_WIDTH
	local viewH = DEFAULT_HEIGHT
	local generation = 0

	local gui: ScreenGui? = nil
	local tint: Frame? = nil
	local mist: Frame? = nil
	local edges: { Edge } = {}
	local motes: { Mote } = {}
	local glows: { Frame } = {}
	local title: TextLabel? = nil
	local titleScale: UIScale? = nil
	local floorCaption: TextLabel? = nil
	local rule: Frame? = nil
	local gem: Frame? = nil
	local renderConnection: any = nil
	local sizeConnection: any = nil

	local function connectionCount(): number
		local count = 0
		if renderConnection ~= nil then
			count += 1
		end
		if sizeConnection ~= nil then
			count += 1
		end
		return count
	end

	local function currentLook(age: number): Theme.VictoryLook
		return Theme.victoryLook(age, reduced)
	end

	local function inspect(): VictoryInspect
		local age = 0
		if shownAt ~= nil then
			age = if hiddenAt ~= nil then held else math.max(0, os.clock() - shownAt)
		end
		local look = currentLook(age)
		local lift = if hiddenAt ~= nil then Theme.victoryLift(os.clock() - hiddenAt) else 1
		return {
			visible = visible,
			destroyed = destroyed,
			reducedMotion = reduced,
			animated = visible and not reduced,
			displayOrder = DISPLAY_ORDER,
			title = titleText,
			floorLabel = floorLabel,
			shade = look.shade * lift,
			titleAlpha = look.title * lift,
			rule = look.rule * lift,
			rewards = look.rewards * lift,
			motes = look.motes and visible and lift > 0,
			hiding = hiddenAt ~= nil and visible,
			connections = connectionCount(),
		}
	end

	local function stopMotion()
		disconnect(renderConnection)
		renderConnection = nil
		shownAt, hiddenAt = nil, nil
		held = 0
		if gui ~= nil then
			gui.Enabled = false
		end
	end

	local function readViewport()
		if gui ~= nil then
			local size = gui.AbsoluteSize
			if size.X > 1 and size.Y > 1 then
				viewW = size.X
				viewH = size.Y
			end
		end
	end

	local function draw(age: number, lift: number)
		local shadeFrame = tint
		if gui == nil or shadeFrame == nil then
			return
		end
		readViewport()
		local look = currentLook(age)
		local layout = Theme.victoryLayout(viewW, viewH)
		local function middle(rect: Theme.LayoutRect): UDim2
			return UDim2.fromOffset(rect.x + rect.w / 2, rect.y + rect.h / 2)
		end
		shadeFrame.BackgroundTransparency = 1 - 0.78 * look.shade * lift
		if mist ~= nil then
			mist.BackgroundTransparency = 1 - 0.42 * look.shade * lift
		end
		for _, item in edges do
			item.frame.BackgroundTransparency = 1 - item.strength * look.shade * lift
		end
		local shown = look.title * lift
		if title ~= nil then
			title.Position = middle(layout.title)
			title.Size = UDim2.fromOffset(TITLE_SIZE * 12, TITLE_SIZE * 1.25)
			title.Text = titleText
			title.TextTransparency = 1 - shown
		end
		if titleScale ~= nil then
			titleScale.Scale = layout.title.h * 0.78 / TITLE_SIZE * look.titleScale
		end
		if floorCaption ~= nil then
			floorCaption.Position = middle(layout.floor)
			floorCaption.Size = UDim2.fromOffset(layout.floor.w, layout.floor.h)
			floorCaption.Text = floorLabel
			floorCaption.TextTransparency = 1 - 0.86 * shown
		end
		for index, glow in glows do
			local spread = index / GLOW_LAYERS
			glow.Position = middle(layout.title)
			glow.Size = UDim2.fromOffset(layout.title.h * (1.4 + 4.2 * spread), layout.title.h * (0.12 + 1.5 * spread))
			glow.BackgroundTransparency = 1 - 0.022 * shown
		end
		if rule ~= nil then
			rule.Position = middle(layout.rule)
			rule.Size = UDim2.fromOffset(layout.rule.w * look.rule, layout.rule.h)
			rule.BackgroundTransparency = 1 - shown
		end
		if gem ~= nil then
			gem.Position = middle(layout.rule)
			gem.BackgroundTransparency = 1 - shown
		end
		for _, mote in motes do
			mote.frame.Visible = look.motes
			if look.motes then
				local drift = (mote.y - age * mote.speed) % 1
				mote.frame.Position = UDim2.fromScale(mote.x + math.sin(age * 1.6 + mote.phase) * mote.sway, drift)
				local fromMiddle = math.min(math.abs(mote.x - 0.5) * 2.4, 1)
				mote.frame.BackgroundTransparency = 1 - (0.12 + 0.38 * fromMiddle) * look.shade * lift
			end
		end
	end

	local function step()
		if destroyed then
			stopMotion()
			return
		end
		local now = os.clock()
		local shown = shownAt
		if not shown then
			stopMotion()
			return
		end
		local hidden = hiddenAt
		if hidden then
			local lift = Theme.victoryLift(now - hidden)
			if lift <= 0 then
				visible = false
				stopMotion()
			else
				draw(held, lift)
			end
		else
			draw(now - shown, 1)
		end
	end

	local function buildVisuals()
		if not Theme.hasRobloxVisuals() then
			return
		end
		local created = Instance.new("ScreenGui")
		created.Name = "ASCENDVictory"
		created.ResetOnSpawn = false
		-- Match ASCENDSlice0 so the Result spoils share the same inset as the veil.
		created.IgnoreGuiInset = false
		created.DisplayOrder = DISPLAY_ORDER
		created.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		created.Enabled = false
		created.Parent = host
		gui = created

		local shade = Instance.new("Frame")
		shade.Name = "Tint"
		shade.BackgroundColor3 = paint("obsidian")
		shade.BackgroundTransparency = 1
		shade.BorderSizePixel = 0
		shade.Size = UDim2.fromScale(1, 1)
		shade.Active = false
		shade.ZIndex = 1
		shade.Parent = created
		tint = shade

		local wash = Instance.new("Frame")
		wash.Name = "Mist"
		wash.BackgroundColor3 = paint("mist")
		wash.BackgroundTransparency = 1
		wash.BorderSizePixel = 0
		wash.Size = UDim2.fromScale(1, 1)
		wash.Active = false
		wash.ZIndex = 2
		wash.Parent = created
		mist = wash

		local function edge(
			name: string,
			color: string,
			size: UDim2,
			position: UDim2,
			rotation: number,
			strength: number
		)
			local frame = Instance.new("Frame")
			frame.Name = name
			frame.BackgroundColor3 = paint(color)
			frame.BackgroundTransparency = 1
			frame.BorderSizePixel = 0
			frame.Size = size
			frame.Position = position
			frame.ZIndex = 3
			frame.Active = false
			frame.Parent = created
			local gradient = Instance.new("UIGradient")
			gradient.Rotation = rotation
			gradient.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.45, 0.5),
				NumberSequenceKeypoint.new(1, 1),
			})
			gradient.Parent = frame
			table.insert(edges, { frame = frame, strength = strength })
		end
		edge("Top", "void", UDim2.fromScale(1, 0.58), UDim2.fromScale(0, 0), 90, 0.92)
		edge("Bottom", "violetDeep", UDim2.fromScale(1, 0.48), UDim2.fromScale(0, 0.52), -90, 0.62)
		edge("Left", "violetDeep", UDim2.fromScale(0.38, 1), UDim2.fromScale(0, 0), 0, 0.7)
		edge("Right", "violetDeep", UDim2.fromScale(0.38, 1), UDim2.fromScale(0.62, 0), 180, 0.7)

		for _ = 1, MOTES do
			local mote = Instance.new("Frame")
			mote.Name = "Mote"
			mote.BackgroundColor3 = paint(if math.random() < 0.45 then "pearl" else "silver")
			mote.BackgroundTransparency = 1
			mote.BorderSizePixel = 0
			local size = math.random(2, 5)
			mote.Size = UDim2.fromOffset(size, size)
			mote.Rotation = 45
			mote.ZIndex = 4
			mote.Active = false
			mote.Parent = created
			table.insert(motes, {
				frame = mote,
				x = math.random(),
				y = math.random(),
				speed = 0.03 + math.random() * 0.08,
				sway = 0.003 + math.random() * 0.01,
				phase = math.random() * 6,
			})
		end

		for _ = 1, GLOW_LAYERS do
			local glow = Instance.new("Frame")
			glow.Name = "Glow"
			glow.BackgroundColor3 = paint("pearl")
			glow.BackgroundTransparency = 1
			glow.BorderSizePixel = 0
			glow.AnchorPoint = Vector2.new(0.5, 0.5)
			glow.ZIndex = 5
			glow.Active = false
			glow.Parent = created
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(1, 0)
			corner.Parent = glow
			table.insert(glows, glow)
		end

		local words = Instance.new("TextLabel")
		words.Name = "Title"
		words.BackgroundTransparency = 1
		words.Text = titleText
		Theme.styleLabel(words, TITLE_SIZE, "pearl", true)
		words.TextStrokeTransparency = 1
		words.TextTransparency = 1
		words.AnchorPoint = Vector2.new(0.5, 0.5)
		words.ZIndex = 6
		words.Parent = created
		local shine = Instance.new("UIGradient")
		shine.Rotation = 90
		shine.Color = ColorSequence.new(paint("pearl"), paint("silver"))
		shine.Parent = words
		local scale = Instance.new("UIScale")
		scale.Parent = words
		title = words
		titleScale = scale

		local caption = Instance.new("TextLabel")
		caption.Name = "FloorCaption"
		caption.BackgroundTransparency = 1
		caption.Text = floorLabel
		Theme.styleLabel(caption, 16, "silver", true)
		caption.TextStrokeTransparency = 1
		caption.TextTransparency = 1
		caption.AnchorPoint = Vector2.new(0.5, 0.5)
		caption.TextXAlignment = Enum.TextXAlignment.Center
		caption.ZIndex = 6
		caption.Parent = created
		floorCaption = caption

		local line = Instance.new("Frame")
		line.Name = "Rule"
		line.BackgroundColor3 = paint("silver")
		line.BackgroundTransparency = 1
		line.BorderSizePixel = 0
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.ZIndex = 6
		line.Active = false
		line.Parent = created
		local fade = Instance.new("UIGradient")
		fade.Rotation = 0
		fade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		fade.Parent = line
		rule = line

		local jewel = Instance.new("Frame")
		jewel.Name = "Gem"
		jewel.BackgroundColor3 = paint("pearl")
		jewel.BackgroundTransparency = 1
		jewel.BorderSizePixel = 0
		jewel.AnchorPoint = Vector2.new(0.5, 0.5)
		jewel.Size = UDim2.fromOffset(8, 8)
		jewel.Rotation = 45
		jewel.ZIndex = 7
		jewel.Active = false
		jewel.Parent = created
		gem = jewel

		sizeConnection = created:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			if destroyed or not visible then
				return
			end
			readViewport()
			local shown = shownAt
			if shown ~= nil then
				local age = if hiddenAt ~= nil then held else math.max(0, os.clock() - shown)
				local lift = if hiddenAt ~= nil then Theme.victoryLift(os.clock() - hiddenAt) else 1
				draw(age, lift)
			end
		end)
	end

	buildVisuals()

	local function show(options: ShowOptions?)
		if destroyed then
			return
		end
		generation += 1
		stopMotion()
		local opts: ShowOptions = if type(options) == "table" then options else {}
		if type(opts.reducedMotion) == "boolean" then
			reduced = opts.reducedMotion
		else
			reduced = Theme.reducedMotionEnabled()
		end
		if type(opts.title) == "string" and opts.title ~= "" then
			titleText = string.upper(opts.title)
		else
			titleText = Theme.victoryTitle(opts.floor)
		end
		floorLabel = Theme.victoryFloorCaption(opts.floor)
		visible = true
		shownAt = os.clock()
		hiddenAt = nil
		held = 0
		readViewport()
		draw(if reduced then 1 else 0, 1)
		if gui ~= nil then
			gui.Enabled = true
		end
		local runService = tryService("RunService")
		if runService ~= nil then
			local ok, connection = pcall(function()
				return runService.RenderStepped:Connect(step)
			end)
			if ok then
				renderConnection = connection
			end
		end
	end

	local function hide()
		if destroyed then
			return
		end
		-- A second hide during the return fade must not cut the 0.4 s lift.
		if hiddenAt ~= nil then
			return
		end
		if not visible then
			stopMotion()
			return
		end
		if shownAt ~= nil then
			hiddenAt = os.clock()
			held = os.clock() - shownAt
			if reduced or gui == nil then
				visible = false
				stopMotion()
			end
			return
		end
		visible = false
		stopMotion()
	end

	local function destroy()
		if destroyed then
			return
		end
		destroyed = true
		visible = false
		generation += 1
		stopMotion()
		disconnect(sizeConnection)
		sizeConnection = nil
		local screen = gui
		if screen ~= nil then
			pcall(function()
				screen:Destroy()
			end)
			gui = nil
		end
		table.clear(edges)
		table.clear(motes)
		table.clear(glows)
	end

	return {
		show = show,
		hide = hide,
		isVisible = function()
			return visible and not destroyed
		end,
		destroy = destroy,
		inspect = inspect,
	}
end

VictoryScreen.mount = VictoryScreen.new

return table.freeze(VictoryScreen)
