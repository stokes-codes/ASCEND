--!strict
-- Stylized ART-16 V3 collectible 3-card passive boost picker + compact active-boon HUD pill.
-- Uses PowerPicture so uploaded Blender EEVEE PNG icons appear automatically once Boons.icons
-- has Creator Hub asset IDs, with crisp geometric category crests rendered immediately as fallback.
-- Zero deprecated gold/yellow hexes. Respects Theme.reducedMotionEnabled().

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Boons = require(ReplicatedStorage.ASCEND.Boons)
local PowerPicture = require(script.Parent.PowerPicture)
local Theme = require(script.Parent.Slice0UITheme)

export type Handle = {
    showOffer: (offer: Boons.Offer) -> (),
    hideOffer: () -> (),
    showActive: (active: Boons.Active?) -> (),
    hideActive: () -> (),
    isOpen: () -> boolean,
    pickIndex: (index: number) -> (),
    destroy: () -> (),
}

local CARD_W, CARD_H, CARD_GAP = 250, 366, 24
local DECK_W = CARD_W * 3 + CARD_GAP * 2
local STEEL_DARK = Color3.fromRGB(21, 25, 36)
local STEEL_MID = Color3.fromRGB(36, 43, 60)
local STEEL_LINE = Color3.fromRGB(108, 122, 152)
local INK_DARK = Color3.fromRGB(12, 15, 22)
local TEXT_WHITE = Color3.fromRGB(246, 248, 252)
local TEXT_SOFT = Color3.fromRGB(204, 212, 228)
local KEY_BG = Color3.fromRGB(28, 34, 48)

local function rgb(values: { number }): Color3
    return Color3.fromRGB(values[1], values[2], values[3])
end

local function corner(parent: GuiObject, radius: number)
    local ui = Instance.new("UICorner")
    ui.CornerRadius = UDim.new(0, radius)
    ui.Parent = parent
end

local function stroke(parent: GuiObject, color: Color3, thickness: number, transparency: number?): UIStroke
    local ui = Instance.new("UIStroke")
    ui.Color = color
    ui.Thickness = thickness
    ui.Transparency = transparency or 0
    ui.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    ui.Parent = parent
    return ui
end

local function shape(parent: GuiObject, name: string, size: UDim2, pos: UDim2, color: Color3, rot: number?, rad: number?): Frame
    local frame = Instance.new("Frame")
    frame.Name = name
    frame.AnchorPoint = Vector2.new(0.5, 0.5)
    frame.Size = size
    frame.Position = pos
    frame.BackgroundColor3 = color
    frame.BorderSizePixel = 0
    frame.Rotation = rot or 0
    frame.Active = false
    if rad and rad > 0 then
        corner(frame, rad)
    end
    frame.Parent = parent
    return frame
end

-- Stylized layered geometric crest drawn inside the artwork window when no uploaded PNG is loaded yet.
local function buildCrest(parent: Frame, glyph: string, accent: Color3, glow: Color3, deep: Color3)
    parent:ClearAllChildren()
    local halo = shape(parent, "Halo", UDim2.fromOffset(92, 92), UDim2.fromScale(0.5, 0.5), glow, 0, 46)
    halo.BackgroundTransparency = 0.72
    stroke(halo, glow, 2, 0.35)

    local diamond = shape(parent, "Diamond", UDim2.fromOffset(66, 66), UDim2.fromScale(0.5, 0.5), deep, 45, 8)
    diamond.BackgroundTransparency = 0.25
    stroke(diamond, accent, 2.5, 0.1)

    if glyph == "heart" then
        shape(parent, "LobeL", UDim2.fromOffset(30, 30), UDim2.fromScale(0.41, 0.44), glow, 0, 15)
        shape(parent, "LobeR", UDim2.fromOffset(30, 30), UDim2.fromScale(0.59, 0.44), glow, 0, 15)
        shape(parent, "Point", UDim2.fromOffset(32, 32), UDim2.fromScale(0.5, 0.56), glow, 45, 4)
        shape(parent, "CrossV", UDim2.fromOffset(7, 22), UDim2.fromScale(0.5, 0.5), TEXT_WHITE, 0, 3)
        shape(parent, "CrossH", UDim2.fromOffset(22, 7), UDim2.fromScale(0.5, 0.5), TEXT_WHITE, 0, 3)
    elseif glyph == "fang" then
        shape(parent, "Blade", UDim2.fromOffset(14, 62), UDim2.fromScale(0.5, 0.48), TEXT_WHITE, 32, 4)
        shape(parent, "Edge", UDim2.fromOffset(8, 48), UDim2.fromScale(0.47, 0.45), glow, 32, 3)
        shape(parent, "Drop", UDim2.fromOffset(18, 18), UDim2.fromScale(0.62, 0.65), accent, 45, 5)
    elseif glyph == "phoenix" then
        shape(parent, "WingL", UDim2.fromOffset(42, 16), UDim2.fromScale(0.35, 0.47), glow, -24, 6)
        shape(parent, "WingR", UDim2.fromOffset(42, 16), UDim2.fromScale(0.65, 0.47), glow, 24, 6)
        shape(parent, "Core", UDim2.fromOffset(24, 34), UDim2.fromScale(0.5, 0.52), TEXT_WHITE, 0, 12)
        shape(parent, "Spark", UDim2.fromOffset(14, 14), UDim2.fromScale(0.5, 0.30), accent, 45, 3)
    elseif glyph == "sword" then
        shape(parent, "Blade", UDim2.fromOffset(14, 64), UDim2.fromScale(0.5, 0.45), TEXT_WHITE, 28, 3)
        shape(parent, "Guard", UDim2.fromOffset(38, 8), UDim2.fromScale(0.42, 0.62), glow, 28, 3)
        shape(parent, "Pommel", UDim2.fromOffset(12, 12), UDim2.fromScale(0.34, 0.72), accent, 45, 6)
    elseif glyph == "flame" then
        shape(parent, "Outer", UDim2.fromOffset(46, 56), UDim2.fromScale(0.5, 0.54), accent, 0, 23)
        shape(parent, "Tip", UDim2.fromOffset(28, 28), UDim2.fromScale(0.5, 0.33), glow, 45, 4)
        shape(parent, "Inner", UDim2.fromOffset(24, 34), UDim2.fromScale(0.5, 0.58), TEXT_WHITE, 0, 12)
    elseif glyph == "hammer" then
        shape(parent, "Shaft", UDim2.fromOffset(10, 62), UDim2.fromScale(0.5, 0.56), TEXT_SOFT, 20, 3)
        shape(parent, "Head", UDim2.fromOffset(48, 26), UDim2.fromScale(0.44, 0.35), glow, 20, 5)
        shape(parent, "Band", UDim2.fromOffset(14, 28), UDim2.fromScale(0.44, 0.35), TEXT_WHITE, 20, 2)
    elseif glyph == "shield" then
        local outer = shape(parent, "Plate", UDim2.fromOffset(50, 56), UDim2.fromScale(0.5, 0.5), glow, 0, 12)
        stroke(outer, TEXT_WHITE, 2, 0.25)
        shape(parent, "Inlay", UDim2.fromOffset(32, 38), UDim2.fromScale(0.5, 0.5), deep, 0, 8)
        shape(parent, "Core", UDim2.fromOffset(16, 16), UDim2.fromScale(0.5, 0.5), accent, 45, 3)
    elseif glyph == "boot" then
        shape(parent, "Ankle", UDim2.fromOffset(24, 42), UDim2.fromScale(0.45, 0.46), glow, 0, 6)
        shape(parent, "Sole", UDim2.fromOffset(46, 18), UDim2.fromScale(0.53, 0.62), TEXT_WHITE, 0, 7)
        shape(parent, "Streak1", UDim2.fromOffset(26, 5), UDim2.fromScale(0.24, 0.38), TEXT_WHITE, -10, 2)
        shape(parent, "Streak2", UDim2.fromOffset(20, 5), UDim2.fromScale(0.20, 0.52), glow, -10, 2)
    elseif glyph == "ring" then
        local outer = shape(parent, "Ring", UDim2.fromOffset(56, 56), UDim2.fromScale(0.5, 0.5), deep, 0, 28)
        outer.BackgroundTransparency = 0.6
        stroke(outer, glow, 6, 0)
        shape(parent, "StarV", UDim2.fromOffset(8, 38), UDim2.fromScale(0.5, 0.5), TEXT_WHITE, 0, 4)
        shape(parent, "StarH", UDim2.fromOffset(38, 8), UDim2.fromScale(0.5, 0.5), TEXT_WHITE, 0, 4)
    elseif glyph == "drop" then
        shape(parent, "Bulb", UDim2.fromOffset(44, 44), UDim2.fromScale(0.5, 0.58), glow, 0, 22)
        shape(parent, "Top", UDim2.fromOffset(30, 30), UDim2.fromScale(0.5, 0.42), glow, 45, 4)
        shape(parent, "Highlight", UDim2.fromOffset(10, 22), UDim2.fromScale(0.41, 0.55), TEXT_WHITE, 18, 5)
    elseif glyph == "hourglass" then
        shape(parent, "TopTri", UDim2.fromOffset(34, 34), UDim2.fromScale(0.5, 0.36), glow, 45, 4)
        shape(parent, "BotTri", UDim2.fromOffset(34, 34), UDim2.fromScale(0.5, 0.64), accent, 45, 4)
        shape(parent, "CapT", UDim2.fromOffset(48, 8), UDim2.fromScale(0.5, 0.23), TEXT_WHITE, 0, 3)
        shape(parent, "CapB", UDim2.fromOffset(48, 8), UDim2.fromScale(0.5, 0.77), TEXT_WHITE, 0, 3)
    else
        local eye = shape(parent, "Iris", UDim2.fromOffset(60, 36), UDim2.fromScale(0.5, 0.5), glow, 0, 18)
        stroke(eye, TEXT_WHITE, 2.5, 0.1)
        shape(parent, "PupilOuter", UDim2.fromOffset(26, 26), UDim2.fromScale(0.5, 0.5), deep, 0, 13)
        shape(parent, "Pupil", UDim2.fromOffset(12, 12), UDim2.fromScale(0.5, 0.5), TEXT_WHITE, 45, 3)
    end
end

type CardWidgets = {
    button: TextButton,
    scale: UIScale,
    frameStroke: UIStroke,
    topPill: TextLabel,
    tierBadge: TextLabel,
    artBg: Frame,
    artGrad: UIGradient,
    fallback: Frame,
    picture: PowerPicture.Picture,
    titleBanner: TextLabel,
    bigStat: TextLabel,
    subStat: TextLabel,
    scopeText: TextLabel,
    keyChip: TextLabel,
    gem: Frame,
}

local function new(playerGui: Instance, onPick: (offerId: string, boonId: Boons.BoonId) -> (), onDismiss: (offerId: string) -> ()): Handle
    local gui = Instance.new("ScreenGui")
    gui.Name = "ASCENDBoonPicker"
    gui.DisplayOrder = 42
    gui.IgnoreGuiInset = true
    gui.ResetOnSpawn = false
    gui.Enabled = false
    gui.Parent = playerGui

    local scrim = Instance.new("Frame")
    scrim.Name = "Scrim"
    scrim.Size = UDim2.fromScale(1, 1)
    scrim.BackgroundColor3 = Color3.fromRGB(6, 9, 15)
    scrim.BackgroundTransparency = 0.28
    scrim.BorderSizePixel = 0
    scrim.Active = true
    scrim.Parent = gui

    local container = Instance.new("Frame")
    container.Name = "Deck"
    container.AnchorPoint = Vector2.new(0.5, 0.5)
    container.Position = UDim2.fromScale(0.5, 0.5)
    container.Size = UDim2.fromOffset(DECK_W, 500)
    container.BackgroundTransparency = 1
    container.Parent = scrim

    local deckScale = Instance.new("UIScale")
    deckScale.Parent = container

    local heading = Instance.new("TextLabel")
    heading.Name = "Heading"
    heading.BackgroundTransparency = 1
    heading.Size = UDim2.new(1, 0, 0, 44)
    heading.Position = UDim2.fromOffset(0, 0)
    heading.Font = Enum.Font.GothamBlack
    heading.Text = "CHOOSE YOUR BOOST"
    heading.TextColor3 = TEXT_WHITE
    heading.TextSize = 32
    heading.Parent = container

    local subtitle = Instance.new("TextLabel")
    subtitle.Name = "Subtitle"
    subtitle.BackgroundTransparency = 1
    subtitle.Size = UDim2.new(1, 0, 0, 24)
    subtitle.Position = UDim2.fromOffset(0, 42)
    subtitle.Font = Enum.Font.GothamBold
    subtitle.TextColor3 = TEXT_SOFT
    subtitle.TextSize = 15
    subtitle.Parent = container

    local row = Instance.new("Frame")
    row.Name = "Cards"
    row.BackgroundTransparency = 1
    row.Size = UDim2.fromOffset(DECK_W, CARD_H)
    row.Position = UDim2.fromOffset(0, 82)
    row.Parent = container

    local layout = Instance.new("UIListLayout")
    layout.FillDirection = Enum.FillDirection.Horizontal
    layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    layout.VerticalAlignment = Enum.VerticalAlignment.Center
    layout.Padding = UDim.new(0, CARD_GAP)
    layout.Parent = row

    local currentOffer: Boons.Offer? = nil
    local cards: { CardWidgets } = {}

    local function pickIndex(index: number)
        local offer = currentOffer
        if not offer or not gui.Enabled then
            return
        end
        local boonId = offer.choices[index]
        if boonId then
            onPick(offer.offerId, boonId)
        end
    end

    for index = 1, 3 do
        local button = Instance.new("TextButton")
        button.Name = "Card" .. index
        button.Size = UDim2.fromOffset(CARD_W, CARD_H)
        button.BackgroundColor3 = STEEL_DARK
        button.BorderSizePixel = 0
        button.AutoButtonColor = false
        button.Selectable = true
        button.Text = ""
        button.LayoutOrder = index
        corner(button, 16)
        local frameStroke = stroke(button, STEEL_LINE, 3)
        button.Parent = row

        local scale = Instance.new("UIScale")
        scale.Parent = button

        -- Top header bar inside the beveled frame.
        local topPill = Instance.new("TextLabel")
        topPill.Name = "Category"
        topPill.Size = UDim2.fromOffset(106, 22)
        topPill.Position = UDim2.fromOffset(14, 14)
        topPill.Font = Enum.Font.GothamBlack
        topPill.TextSize = 11
        topPill.TextColor3 = INK_DARK
        topPill.BackgroundColor3 = STEEL_LINE
        topPill.BorderSizePixel = 0
        corner(topPill, 6)
        topPill.Parent = button

        local tierBadge = Instance.new("TextLabel")
        tierBadge.Name = "Tier"
        tierBadge.AnchorPoint = Vector2.new(1, 0)
        tierBadge.Size = UDim2.fromOffset(66, 22)
        tierBadge.Position = UDim2.new(1, -14, 0, 14)
        tierBadge.Font = Enum.Font.GothamBlack
        tierBadge.TextSize = 11
        tierBadge.TextColor3 = TEXT_WHITE
        tierBadge.BackgroundColor3 = STEEL_MID
        tierBadge.BorderSizePixel = 0
        corner(tierBadge, 6)
        tierBadge.Parent = button

        -- Top center diamond gem accent (V3 signature).
        local gem = shape(button, "Gem", UDim2.fromOffset(16, 16), UDim2.new(0.5, 0, 0, 2), STEEL_LINE, 45, 3)
        stroke(gem, TEXT_WHITE, 1.5, 0.25)

        -- Artwork frame with gradient + PowerPicture + geometric fallback crest.
        local artBg = Instance.new("Frame")
        artBg.Name = "ArtSlot"
        artBg.Size = UDim2.fromOffset(CARD_W - 28, 168)
        artBg.Position = UDim2.fromOffset(14, 46)
        artBg.BackgroundColor3 = STEEL_MID
        artBg.BorderSizePixel = 0
        artBg.ClipsDescendants = true
        corner(artBg, 12)
        stroke(artBg, STEEL_LINE, 1.5, 0.45)
        artBg.Parent = button

        local artGrad = Instance.new("UIGradient")
        artGrad.Rotation = 90
        artGrad.Parent = artBg

        local fallback = Instance.new("Frame")
        fallback.Name = "Crest"
        fallback.Size = UDim2.fromScale(1, 1)
        fallback.BackgroundTransparency = 1
        fallback.Parent = artBg

        local picture = PowerPicture.new(artBg, fallback)
        picture.image.Size = UDim2.fromOffset(148, 148)
        picture.image.AnchorPoint = Vector2.new(0.5, 0.5)
        picture.image.Position = UDim2.fromScale(0.5, 0.5)

        -- Bold title banner overlapping the bottom edge of the artwork panel.
        local titleBanner = Instance.new("TextLabel")
        titleBanner.Name = "Title"
        titleBanner.Size = UDim2.fromOffset(CARD_W - 24, 34)
        titleBanner.Position = UDim2.fromOffset(12, 206)
        titleBanner.BackgroundColor3 = STEEL_MID
        titleBanner.BorderSizePixel = 0
        titleBanner.Font = Enum.Font.GothamBlack
        titleBanner.TextColor3 = TEXT_WHITE
        titleBanner.TextSize = 18
        corner(titleBanner, 8)
        stroke(titleBanner, STEEL_LINE, 1.5, 0.35)
        titleBanner.Parent = button

        -- Floor-scaled headline stat.
        local bigStat = Instance.new("TextLabel")
        bigStat.Name = "BigStat"
        bigStat.BackgroundTransparency = 1
        bigStat.Size = UDim2.fromOffset(CARD_W - 20, 46)
        bigStat.Position = UDim2.fromOffset(10, 248)
        bigStat.Font = Enum.Font.GothamBlack
        bigStat.TextColor3 = TEXT_WHITE
        bigStat.TextSize = 27
        bigStat.TextScaled = false
        bigStat.Parent = button

        local subStat = Instance.new("TextLabel")
        subStat.Name = "SubStat"
        subStat.BackgroundTransparency = 1
        subStat.Size = UDim2.fromOffset(CARD_W - 20, 20)
        subStat.Position = UDim2.fromOffset(10, 292)
        subStat.Font = Enum.Font.GothamBold
        subStat.TextColor3 = TEXT_SOFT
        subStat.TextSize = 12
        subStat.Parent = button

        -- Footer strip: scope tag + key chip.
        local footer = Instance.new("Frame")
        footer.Name = "Footer"
        footer.Size = UDim2.fromOffset(CARD_W - 28, 30)
        footer.Position = UDim2.fromOffset(14, CARD_H - 42)
        footer.BackgroundColor3 = INK_DARK
        footer.BorderSizePixel = 0
        corner(footer, 8)
        footer.Parent = button

        local scopeText = Instance.new("TextLabel")
        scopeText.Name = "Scope"
        scopeText.BackgroundTransparency = 1
        scopeText.Size = UDim2.new(1, -46, 1, 0)
        scopeText.Position = UDim2.fromOffset(10, 0)
        scopeText.Font = Enum.Font.GothamBold
        scopeText.TextXAlignment = Enum.TextXAlignment.Left
        scopeText.TextColor3 = TEXT_SOFT
        scopeText.TextSize = 11
        scopeText.Parent = footer

        local keyChip = Instance.new("TextLabel")
        keyChip.Name = "KeyChip"
        keyChip.AnchorPoint = Vector2.new(1, 0.5)
        keyChip.Size = UDim2.fromOffset(26, 20)
        keyChip.Position = UDim2.new(1, -6, 0.5, 0)
        keyChip.BackgroundColor3 = KEY_BG
        keyChip.BorderSizePixel = 0
        keyChip.Font = Enum.Font.GothamBlack
        keyChip.TextColor3 = TEXT_WHITE
        keyChip.TextSize = 12
        keyChip.Text = tostring(index)
        corner(keyChip, 5)
        keyChip.Parent = footer

        local function setLift(lifted: boolean)
            if Theme.reducedMotionEnabled() then
                scale.Scale = 1
                frameStroke.Thickness = if lifted then 4 else 3
                return
            end
            Theme.tween(scale, 0.12, { Scale = if lifted then 1.045 else 1 })
            frameStroke.Thickness = if lifted then 4 else 3
        end
        button.MouseEnter:Connect(function() setLift(true) end)
        button.MouseLeave:Connect(function() setLift(false) end)
        button.SelectionGained:Connect(function() setLift(true) end)
        button.SelectionLost:Connect(function() setLift(false) end)
        button.Activated:Connect(function()
            pickIndex(index)
        end)

        cards[index] = {
            button = button,
            scale = scale,
            frameStroke = frameStroke,
            topPill = topPill,
            tierBadge = tierBadge,
            artBg = artBg,
            artGrad = artGrad,
            fallback = fallback,
            picture = picture,
            titleBanner = titleBanner,
            bigStat = bigStat,
            subStat = subStat,
            scopeText = scopeText,
            keyChip = keyChip,
            gem = gem,
        }
    end

    local skip = Instance.new("TextButton")
    skip.Name = "Skip"
    skip.AnchorPoint = Vector2.new(0.5, 0)
    skip.Size = UDim2.fromOffset(144, 34)
    skip.Position = UDim2.new(0.5, 0, 0, 464)
    skip.BackgroundColor3 = STEEL_MID
    skip.BorderSizePixel = 0
    skip.Font = Enum.Font.GothamBold
    skip.Text = "Skip Boost"
    skip.TextColor3 = TEXT_SOFT
    skip.TextSize = 14
    skip.Selectable = true
    corner(skip, 8)
    stroke(skip, STEEL_LINE, 1.5, 0.5)
    skip.Parent = container
    skip.Activated:Connect(function()
        if currentOffer then
            onDismiss(currentOffer.offerId)
        end
    end)

    -- Compact active-boon HUD badge (top-left below safe inset; clear of vitals, floor/boss, and gold).
    local hud = Instance.new("ScreenGui")
    hud.Name = "ASCENDBoonHud"
    hud.DisplayOrder = 12
    hud.ResetOnSpawn = false
    hud.Enabled = false
    hud.Parent = playerGui

    local pill = Instance.new("Frame")
    pill.Name = "ActiveBoon"
    pill.Size = UDim2.fromOffset(224, 52)
    pill.Position = UDim2.fromOffset(14, 14)
    pill.BackgroundColor3 = STEEL_DARK
    pill.BackgroundTransparency = 0.08
    pill.BorderSizePixel = 0
    corner(pill, 10)
    local pillStroke = stroke(pill, STEEL_LINE, 2)
    pill.Parent = hud

    local dot = shape(pill, "AccentDot", UDim2.fromOffset(12, 12), UDim2.fromOffset(18, 26), STEEL_LINE, 45, 3)

    local pillName = Instance.new("TextLabel")
    pillName.Name = "BoonName"
    pillName.BackgroundTransparency = 1
    pillName.Size = UDim2.fromOffset(182, 20)
    pillName.Position = UDim2.fromOffset(32, 7)
    pillName.Font = Enum.Font.GothamBlack
    pillName.TextXAlignment = Enum.TextXAlignment.Left
    pillName.TextColor3 = TEXT_WHITE
    pillName.TextSize = 13
    pillName.Parent = pill

    local pillStat = Instance.new("TextLabel")
    pillStat.Name = "BoonStat"
    pillStat.BackgroundTransparency = 1
    pillStat.Size = UDim2.fromOffset(182, 18)
    pillStat.Position = UDim2.fromOffset(32, 26)
    pillStat.Font = Enum.Font.GothamBold
    pillStat.TextXAlignment = Enum.TextXAlignment.Left
    pillStat.TextColor3 = TEXT_SOFT
    pillStat.TextSize = 12
    pillStat.Parent = pill

    local function fitViewport()
        local size = gui.AbsoluteSize
        if size.X <= 0 or size.Y <= 0 then
            deckScale.Scale = 1
            return
        end
        deckScale.Scale = math.clamp(math.min((size.X - 32) / DECK_W, (size.Y - 32) / 508), 0.42, 1.05)
    end
    local sizeConn = gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitViewport)

    local function showOffer(offer: Boons.Offer)
        local tier = Boons.tierFor(offer.floor)
        subtitle.Text = if offer.mode == "Limitless"
            then `ACTIVE FOR WAVE {offer.wave}  ·  SCALED TO FLOOR {offer.floor}  ·  TIER {tier}`
            else `ACTIVE FOR FLOOR {offer.floor} ONLY  ·  TIER {tier}`
        for index, widget in cards do
            local boonId = offer.choices[index]
            local info = Boons.scaled(boonId, offer.floor, offer.mode)
            if info then
                local palette = Boons.paletteOf(info.category)
                local accent = rgb(palette.accent)
                local deep = rgb(palette.deep)
                local glow = rgb(palette.glow)
                widget.frameStroke.Color = accent
                widget.topPill.BackgroundColor3 = accent
                widget.topPill.Text = string.upper(info.category)
                widget.tierBadge.Text = `TIER {info.tier}`
                widget.tierBadge.TextColor3 = glow
                widget.gem.BackgroundColor3 = glow
                widget.artGrad.Color = ColorSequence.new(accent, deep)
                buildCrest(widget.fallback, info.glyph, accent, glow, deep)
                widget.picture.show(info.assetId)
                widget.titleBanner.Text = string.upper(info.name)
                widget.bigStat.Text = info.bigStat
                widget.bigStat.TextColor3 = glow
                widget.subStat.Text = info.subStat
                widget.scopeText.Text = info.scopeLabel
                widget.button.Visible = true
            else
                widget.button.Visible = false
            end
        end
        currentOffer = offer
        fitViewport()
        local wasOpen = gui.Enabled
        gui.Enabled = true
        if not wasOpen and string.sub(UserInputService:GetLastInputType().Name, 1, 7) == "Gamepad" then
            GuiService.SelectedObject = cards[2].button
        end
    end

    local function hideOffer()
        local selected = GuiService.SelectedObject
        if selected and selected:IsDescendantOf(gui) then
            GuiService.SelectedObject = nil
        end
        currentOffer = nil
        gui.Enabled = false
    end

    local function showActive(active: Boons.Active?)
        if not active then
            hud.Enabled = false
            return
        end
        local info = Boons.scaled(active.id, active.floor, active.mode)
        if not info then
            hud.Enabled = false
            return
        end
        local palette = Boons.paletteOf(info.category)
        local accent = rgb(palette.accent)
        local glow = rgb(palette.glow)
        pillStroke.Color = if active.spent then STEEL_LINE else accent
        dot.BackgroundColor3 = if active.spent then STEEL_LINE else glow
        local where = if active.mode == "Limitless" then `W{active.wave}` else `F{active.floor}`
        pillName.Text = `{string.upper(info.name)} · {where}`
        pillStat.Text = if active.spent then "USED" else info.bigStat
        pillStat.TextColor3 = if active.spent then TEXT_SOFT else glow
        hud.Enabled = true
    end

    return {
        showOffer = showOffer,
        hideOffer = hideOffer,
        showActive = showActive,
        hideActive = function()
            hud.Enabled = false
        end,
        isOpen = function(): boolean
            return gui.Enabled
        end,
        pickIndex = pickIndex,
        destroy = function()
            sizeConn:Disconnect()
            hideOffer()
            gui:Destroy()
            hud:Destroy()
        end,
    }
end

return table.freeze({ new = new })
