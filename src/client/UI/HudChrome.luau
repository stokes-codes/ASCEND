--!strict
-- Reusable dark-fantasy HUD visual tokens, translucent beveled plates, crafted buttons,
-- and original geometric iconography for ASCEND.
-- Pure token definitions stay engine-free; Roblox constructors are guarded so CLI tests
-- can require this module safely. Zero deprecated gold/yellow hex literals.

local HudChrome = {}

export type ButtonVariant = "primary" | "secondary" | "utility"
export type AccentTone = "gold" | "slate" | "ember"
export type PlateOptions = {
	radius: number?,
	alpha: number?,
	accent: AccentTone?,
	topHighlight: boolean?,
}
export type ButtonOptions = {
	accent: AccentTone?,
	radius: number?,
	accentBar: boolean?,
}

local TOKENS = table.freeze({
	plateBg = table.freeze({ 16, 14, 22 }),
	recessBg = table.freeze({ 10, 8, 15 }),
	ivory = table.freeze({ 240, 234, 220 }),
	silver = table.freeze({ 174, 168, 184 }),
	gold = table.freeze({ 206, 168, 78 }),
	goldEdge = table.freeze({ 166, 134, 68 }),
	goldHighlight = table.freeze({ 232, 206, 142 }),
	slateEdge = table.freeze({ 88, 80, 114 }),
	slateHighlight = table.freeze({ 158, 146, 192 }),
	emberPrimary = table.freeze({ 172, 64, 32 }),
	emberHover = table.freeze({ 208, 84, 42 }),
	emberAccent = table.freeze({ 240, 110, 46 }),
	secondaryBg = table.freeze({ 24, 20, 34 }),
	secondaryHover = table.freeze({ 38, 33, 52 }),
	utilityBg = table.freeze({ 20, 17, 30 }),
	utilityHover = table.freeze({ 34, 29, 48 }),
	plateRadius = 8,
	buttonRadius = 8,
	pillRadius = 99,
	minTouch = 44,
})

HudChrome.tokens = TOKENS

local function hasVisuals(): boolean
	return Instance ~= nil and Color3 ~= nil and UDim2 ~= nil and UDim ~= nil and Enum ~= nil
end

local function rgb(values: { number }): Color3
	return Color3.fromRGB(values[1], values[2], values[3])
end

local function edgeColor(accent: AccentTone?): (Color3, Color3)
	if accent == "gold" then
		return rgb(TOKENS.goldEdge), rgb(TOKENS.goldHighlight)
	elseif accent == "ember" then
		return rgb(TOKENS.emberAccent), rgb(TOKENS.emberHover)
	end
	return rgb(TOKENS.slateEdge), rgb(TOKENS.slateHighlight)
end

local function ensureCorner(target: GuiObject, radius: number)
	local corner = target:FindFirstChildOfClass("UICorner")
	if corner == nil then
		corner = Instance.new("UICorner")
		corner.Parent = target
	end
	(corner :: UICorner).CornerRadius = if radius >= 99 then UDim.new(0.5, 0) else UDim.new(0, radius)
end

local function ensureStroke(target: GuiObject, color: Color3, thickness: number, transparency: number)
	local stroke = target:FindFirstChild("ChromeStroke")
	if stroke == nil or not stroke:IsA("UIStroke") then
		local existing = target:FindFirstChildOfClass("UIStroke")
		if existing ~= nil then
			stroke = existing
		else
			local created = Instance.new("UIStroke")
			created.Name = "ChromeStroke"
			created.Parent = target
			stroke = created
		end
	end
	local uiStroke = stroke :: UIStroke
	uiStroke.Color = color
	uiStroke.Thickness = thickness
	uiStroke.Transparency = transparency
	uiStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
end

local function ensureTopHighlight(target: GuiObject, color: Color3, transparency: number, inset: number)
	local existing = target:FindFirstChild("TopHighlight")
	if existing ~= nil and existing:IsA("Frame") then
		existing.BackgroundColor3 = color
		existing.BackgroundTransparency = transparency
		return
	end
	local strip = Instance.new("Frame")
	strip.Name = "TopHighlight"
	strip.AnchorPoint = Vector2.new(0.5, 0)
	strip.Position = UDim2.new(0.5, 0, 0, 1)
	strip.Size = UDim2.new(1, -inset * 2, 0, 1)
	strip.BackgroundColor3 = color
	strip.BackgroundTransparency = transparency
	strip.BorderSizePixel = 0
	strip.Active = false
	strip.ZIndex = math.max(2, target.ZIndex + 1)
	strip.Parent = target
end

function HudChrome.applyPlate(frame: GuiObject, opts: PlateOptions?)
	if not hasVisuals() then
		return
	end
	local options: PlateOptions = opts or {}
	local radius = options.radius or TOKENS.plateRadius
	local alpha = if options.alpha ~= nil then options.alpha else 0.16
	local edge, highlight = edgeColor(options.accent)
	frame.BackgroundColor3 = rgb(TOKENS.plateBg)
	frame.BackgroundTransparency = alpha
	frame.BorderSizePixel = 0
	ensureCorner(frame, radius)
	ensureStroke(frame, edge, 1.2, if options.accent == "gold" then 0.34 else 0.42)
	if options.topHighlight ~= false and radius < 99 then
		ensureTopHighlight(frame, highlight, 0.72, 6)
	end
end

function HudChrome.applyCraftedButton(button: TextButton, variant: ButtonVariant, opts: ButtonOptions?)
	if not hasVisuals() then
		return
	end
	local options: ButtonOptions = opts or {}
	local radius = options.radius or TOKENS.buttonRadius
	local restBg, hoverBg, strokeAlpha: number
	if variant == "primary" then
		restBg = rgb(TOKENS.emberPrimary)
		hoverBg = rgb(TOKENS.emberHover)
		strokeAlpha = 0.22
	elseif variant == "secondary" then
		restBg = rgb(TOKENS.secondaryBg)
		hoverBg = rgb(TOKENS.secondaryHover)
		strokeAlpha = 0.32
	else
		restBg = rgb(TOKENS.utilityBg)
		hoverBg = rgb(TOKENS.utilityHover)
		strokeAlpha = 0.30
	end
	local edge, highlight = edgeColor(options.accent or (if variant == "primary" then "gold" else "slate"))
	button.BackgroundColor3 = restBg
	button.BackgroundTransparency = if variant == "primary" then 0.04 else 0.08
	button.TextColor3 = rgb(TOKENS.ivory)
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	ensureCorner(button, radius)
	ensureStroke(button, edge, if variant == "primary" then 1.5 else 1.2, strokeAlpha)
	ensureTopHighlight(button, highlight, if variant == "primary" then 0.56 else 0.76, 6)

	if options.accentBar then
		local existing = button:FindFirstChild("AccentBar")
		if existing == nil then
			local bar = Instance.new("Frame")
			bar.Name = "AccentBar"
			bar.AnchorPoint = Vector2.new(0, 0.5)
			bar.Position = UDim2.new(0, 4, 0.5, 0)
			bar.Size = UDim2.new(0, 3, 0.56, 0)
			bar.BackgroundColor3 = if options.accent == "gold" then rgb(TOKENS.gold) else rgb(TOKENS.emberAccent)
			bar.BorderSizePixel = 0
			bar.Active = false
			bar.ZIndex = button.ZIndex + 1
			ensureCorner(bar, 2)
			bar.Parent = button
		end
	end

	local function setColor(color: Color3)
		local tweenOk, TweenService = pcall(game.GetService, game, "TweenService")
		local reduced = false
		pcall(function()
			reduced = game:GetService("GuiService").ReducedMotionEnabled
		end)
		if reduced or not tweenOk or TweenService == nil then
			button.BackgroundColor3 = color
			return
		end
		TweenService:Create(button, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			BackgroundColor3 = color,
		}):Play()
	end

	button.MouseEnter:Connect(function()
		setColor(hoverBg)
	end)
	button.MouseLeave:Connect(function()
		setColor(restBg)
	end)
	button.SelectionGained:Connect(function()
		setColor(hoverBg)
	end)
	button.SelectionLost:Connect(function()
		setColor(restBg)
	end)
end

-- Original 8-tooth dark-fantasy iron gear icon built purely from geometric frames.
function HudChrome.paintGearIcon(parent: GuiObject): Frame?
	if not hasVisuals() then
		return nil
	end
	local existing = parent:FindFirstChild("GearIcon")
	if existing ~= nil then
		existing:Destroy()
	end
	local icon = Instance.new("Frame")
	icon.Name = "GearIcon"
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.new(0, 9, 0.5, 0)
	icon.Size = UDim2.fromOffset(16, 16)
	icon.BackgroundTransparency = 1
	icon.Active = false
	icon.ZIndex = parent.ZIndex + 2
	icon.Parent = parent

	for i = 0, 3 do
		local tooth = Instance.new("Frame")
		tooth.Name = "Tooth" .. i
		tooth.AnchorPoint = Vector2.new(0.5, 0.5)
		tooth.Position = UDim2.fromScale(0.5, 0.5)
		tooth.Size = UDim2.fromOffset(4, 15)
		tooth.Rotation = i * 45
		tooth.BackgroundColor3 = rgb(TOKENS.ivory)
		tooth.BorderSizePixel = 0
		tooth.Active = false
		tooth.ZIndex = icon.ZIndex
		ensureCorner(tooth, 1)
		tooth.Parent = icon
	end
	local rim = Instance.new("Frame")
	rim.Name = "Rim"
	rim.AnchorPoint = Vector2.new(0.5, 0.5)
	rim.Position = UDim2.fromScale(0.5, 0.5)
	rim.Size = UDim2.fromOffset(11, 11)
	rim.BackgroundColor3 = rgb(TOKENS.ivory)
	rim.BorderSizePixel = 0
	rim.Active = false
	rim.ZIndex = icon.ZIndex + 1
	ensureCorner(rim, 99)
	rim.Parent = icon
	local hole = Instance.new("Frame")
	hole.Name = "Hole"
	hole.AnchorPoint = Vector2.new(0.5, 0.5)
	hole.Position = UDim2.fromScale(0.5, 0.5)
	hole.Size = UDim2.fromOffset(5, 5)
	hole.BackgroundColor3 = rgb(TOKENS.utilityBg)
	hole.BorderSizePixel = 0
	hole.Active = false
	hole.ZIndex = icon.ZIndex + 2
	ensureCorner(hole, 99)
	hole.Parent = icon
	return icon
end

-- Original antique-gold bound chest/crest emblem for Shop & Powers.
function HudChrome.paintShopIcon(parent: GuiObject): Frame?
	if not hasVisuals() then
		return nil
	end
	local existing = parent:FindFirstChild("ShopIcon")
	if existing ~= nil then
		existing:Destroy()
	end
	local icon = Instance.new("Frame")
	icon.Name = "ShopIcon"
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.new(0, 10, 0.5, 0)
	icon.Size = UDim2.fromOffset(16, 14)
	icon.BackgroundTransparency = 1
	icon.Active = false
	icon.ZIndex = parent.ZIndex + 2
	icon.Parent = parent

	local body = Instance.new("Frame")
	body.Name = "Body"
	body.Position = UDim2.fromOffset(0, 4)
	body.Size = UDim2.fromOffset(16, 10)
	body.BackgroundColor3 = rgb(TOKENS.gold)
	body.BorderSizePixel = 0
	body.Active = false
	body.ZIndex = icon.ZIndex
	ensureCorner(body, 2)
	body.Parent = icon

	local lid = Instance.new("Frame")
	lid.Name = "Lid"
	lid.Position = UDim2.fromOffset(1, 0)
	lid.Size = UDim2.fromOffset(14, 5)
	lid.BackgroundColor3 = rgb(TOKENS.goldHighlight)
	lid.BorderSizePixel = 0
	lid.Active = false
	lid.ZIndex = icon.ZIndex
	ensureCorner(lid, 2)
	lid.Parent = icon

	local clasp = Instance.new("Frame")
	clasp.Name = "Clasp"
	clasp.AnchorPoint = Vector2.new(0.5, 0.5)
	clasp.Position = UDim2.fromScale(0.5, 0.45)
	clasp.Size = UDim2.fromOffset(4, 5)
	clasp.BackgroundColor3 = rgb(TOKENS.recessBg)
	clasp.BorderSizePixel = 0
	clasp.Active = false
	clasp.ZIndex = icon.ZIndex + 1
	ensureCorner(clasp, 1)
	clasp.Parent = icon
	return icon
end

-- Beveled antique-gold coin medallion inside the top-right progression cluster.
function HudChrome.paintCoinEmblem(coin: Frame)
	if not hasVisuals() then
		return
	end
	coin.BackgroundColor3 = rgb(TOKENS.gold)
	coin.BorderSizePixel = 0
	ensureCorner(coin, 99)
	ensureStroke(coin, rgb(TOKENS.goldHighlight), 1, 0.25)
	local inner = coin:FindFirstChild("CoinInner")
	if inner == nil then
		local dot = Instance.new("Frame")
		dot.Name = "CoinInner"
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Position = UDim2.fromScale(0.5, 0.5)
		dot.Size = UDim2.fromOffset(8, 8)
		dot.BackgroundColor3 = rgb(TOKENS.recessBg)
		dot.BackgroundTransparency = 0.55
		dot.BorderSizePixel = 0
		dot.Rotation = 45
		dot.Active = false
		dot.ZIndex = coin.ZIndex + 1
		dot.Parent = coin
	end
end

return table.freeze(HudChrome)
