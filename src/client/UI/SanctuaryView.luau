--!strict
-- The first power: choose it, and see it come. It never opens again after that.
local PowerIcons = require(script.Parent.Parent.Art.PowerIcons)
local PowerPicture = require(script.Parent.PowerPicture)
local Theme = require(script.Parent.Slice0UITheme)
local HudChrome = require(script.Parent.HudChrome)
local Layout = require(script.Parent.SanctuaryLayout)

local function ink(token: string): Color3
    return assert(Theme.color(token))
end

local function line(parent: GuiObject, x: number, y: number, w: number, h: number, token: string, rotation: number)
    local mark = Instance.new("Frame")
    mark.Name = "Inlay"
    mark.BackgroundColor3 = ink(token)
    mark.BorderSizePixel = 0
    mark.AnchorPoint = Vector2.new(0.5, 0.5)
    mark.Position = UDim2.fromScale(x, y)
    mark.Size = UDim2.fromScale(w, h)
    mark.Rotation = rotation
    mark.Parent = parent
    return mark
end

-- One reusable sigil, built once without uploaded imagery, animation or frame callbacks.
local function emblem(parent: Frame)
    local crest = Instance.new("Frame")
    crest.Name = "Emblem"
    crest.BackgroundTransparency = 1
    crest.Parent = parent
    for i = 1, 3 do
        local size = 1 - (i - 1) * 0.21
        local glow = line(crest, 0.5, 0.5, size, size, "ember", 0)
        glow.BackgroundTransparency = 0.95 - i * 0.02
        local curve = Instance.new("UICorner")
        curve.CornerRadius = UDim.new(1, 0)
        curve.Parent = glow
    end
    for _, size in { 0.65, 0.58 } do
        local ring = line(crest, 0.5, 0.5, size, size, "gold", 45)
        ring.BackgroundTransparency = 1
        local stroke = Instance.new("UIStroke")
        stroke.Color = ink("gold")
        stroke.Transparency = if size > 0.6 then 0.25 else 0.68
        stroke.Parent = ring
    end
    for _, offset in { 0.04, 0.96 } do
        line(crest, offset, 0.5, 0.04, 0.04, "gold", 45)
        line(crest, 0.5, offset, 0.04, 0.04, "gold", 45)
    end
    -- Horizontal spans in a 24-unit grid. The inner flame rises through the ember.
    local spans = {
        {12,12}, {12,13}, {11,13}, {10,14}, {10,14}, {9,14}, {9,15}, {8,15},
        {7,16}, {7,16}, {6,17}, {6,17}, {6,17}, {7,16}, {8,15}, {10,13},
    }
    for i, span in spans do
        local left, right = span[1], span[2]
        line(crest, (left + right + 1) / 48, (i + 3.5) / 24,
            (right - left + 1) / 24, 1.08 / 24, if i < 9 then "ember" else "crimsonSheen", 0)
    end
    for i, span in { {11,11}, {11,12}, {10,13}, {10,13}, {9,14}, {9,14}, {9,14}, {10,13} } do
        line(crest, (span[1] + span[2] + 1) / 48, (i + 11.5) / 24,
            (span[2] - span[1] + 1) / 24, 1.08 / 24, if i < 5 then "gold" else "ivory", 0)
    end
    line(crest, 0.31, 0.38, 0.045, 0.045, "ember", 45)
    line(crest, 0.68, 0.32, 0.034, 0.034, "gold", 45)
    return crest
end

local function new(gui: ScreenGui)
    local panel = Instance.new("Frame")
    panel.Name = "Sanctuary"
    panel.Visible = false
    Theme.stylePanel(panel)
    HudChrome.applyPlate(panel, { accent = "gold", alpha = 0.06 })
    panel.Parent = gui
    local scale = Instance.new("UIScale")
    scale.Parent = panel
    local crest = emblem(panel)
    local starter = PowerPicture.new(panel, crest)
    starter.show(PowerIcons.icons.Flame.ready)
    local function label(name: string, text: string, token: string, size: number, isTitle: boolean): TextLabel
        local item = Instance.new("TextLabel")
        item.Name = name
        item.TextXAlignment = Enum.TextXAlignment.Left
        Theme.styleLabel(item, size, token, isTitle)
        item.Text = text
        item.Parent = panel
        return item
    end
    local kicker = label("StarterBadge", "Your first power", "ember", 14, false)
    local title = label("Title", Theme.copy.flameTitle, "ivory", 34, true)
    local detail = label("Ability", "Cinder Sweep burns enemies in a wide arc.", "ivory", 16, false)
    detail.TextWrapped = true
    local locked = label("LockedBadge", "Lightning and Frost open later", "silver", 13, false)
    locked.TextWrapped = true
    local flame = Instance.new("TextButton")
    flame.Name, flame.Text, flame.Selectable = "Flame", Theme.copy.chooseFlame, true
    Theme.styleButton(flame, "ember")
    HudChrome.applyCraftedButton(flame, "primary", { accent = "gold" })
    flame.TextSize = 18
    flame.Parent = panel
    local function place(widget: GuiObject, rect: Theme.LayoutRect)
        widget.Position = UDim2.fromOffset(rect.x, rect.y)
        widget.Size = UDim2.fromOffset(rect.w, rect.h)
    end
    local function resize(w: number, h: number)
        local rect = Layout.measure(w, h)
        place(crest, rect.crest)
        place(starter.image, rect.crest)
        place(title, rect.title)
        title.TextSize = math.clamp(math.floor(rect.title.w / 5.6), 22, if h >= 240 then 46 else 32)
        place(flame, rect.primary)
        place(locked, rect.locked)
        locked.TextSize = if rect.locked.w < 210 then 13 else 14
        detail.Visible = rect.detail ~= nil
        if rect.detail then place(detail, rect.detail) end
        kicker.Visible = rect.kicker ~= nil
        if rect.kicker then place(kicker, rect.kicker) end
    end
    local function selectFlame(bound: boolean)
        title.Text = if bound then Theme.copy.flameSelected else Theme.copy.flameTitle
        kicker.Text = if bound then "You carry" else "Your first power"
        flame.Visible = not bound
    end
    return { panel = panel, flame = flame, resize = resize, selectFlame = selectFlame }
end

return table.freeze({new = new})
