--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local PowerIcons = require(script.Parent.Parent.Art.PowerIcons)
local PowerPicture = require(script.Parent.Parent.UI.PowerPicture)
local UIState = require(script.Parent.Parent.UI.Slice0UIState)
local Theme = require(script.Parent.Parent.UI.Slice0UITheme)
local BossTrial = require(script.Parent.Parent.UI.BossTrial)
local DefeatScreen = require(script.Parent.Parent.UI.DefeatScreen)
local Farewell = require(script.Parent.Parent.Effects.Farewell)
local VictoryScreen = require(script.Parent.Parent.UI.VictoryScreen)
local SanctuaryView = require(script.Parent.Parent.UI.SanctuaryView)
local SanctuaryLayout = require(script.Parent.Parent.UI.SanctuaryLayout)
local LevelPulse = require(script.Parent.Parent.UI.LevelPulse)
local Shop = require(script.Parent.Parent.UI.Slice0Shop)
local Settings = require(script.Parent.Parent.UI.Settings)
local GearLayout = require(script.Parent.Parent.UI.GearLayout)
local GearState = require(script.Parent.Parent.UI.GearState)
local Gear = require(ReplicatedStorage.ASCEND.Gear)
local Skills = require(ReplicatedStorage.ASCEND.Skills)
local Trials = require(ReplicatedStorage.ASCEND.Trials)

local LATER: { [string]: boolean } = { Skill2 = true, Skill3 = true, Ultimate = true }

export type StateChanged = {
    version: number,
    revision: number,
    powerId: ("Flame" | "Lightning" | "Frost")?,
    level: number,
    xp: number,
    xpToNextLevel: number,
    gold: number,
    health: number,
    maxHealth: number,
    mana: number,
    maxMana: number,
    cooldownEndsAt: { [string]: number },
    isDodging: boolean,
    isParrying: boolean,
    isBlocking: boolean,
    isStunned: boolean,
    activeStatuses: { string },
}

export type EnemySnapshot = {
    enemyId: string,
    archetypeId: string,
    health: number,
    maxHealth: number,
    isBoss: boolean,
}

export type RunChanged = {
    version: number,
    revision: number,
    runId: string,
    returnsAt: number?,
    floor: number,
    phase: "Combat" | "Boss" | "Cleared" | "Defeat" | "Conquest",
    encounterId: string?,
    enemies: { EnemySnapshot },
    boss: { name: string, health: number, maxHealth: number }?,
}

local function createText(
    parent: Instance,
    name: string,
    text: string,
    size: number,
    position: UDim2?,
    anchor: Vector2?
)
    local label = Instance.new("TextLabel")
    label.Name = name
    label.BackgroundTransparency = 1
    label.Text = text
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Position = position or UDim2.fromScale(0, 0)
    label.AnchorPoint = anchor or Vector2.new(0, 0)
    label.Size = UDim2.new(1, 0, 1, 0)
    Theme.styleLabel(label, size, "parchment", false)
    label.Parent = parent
    return label
end

local function createPanel(parent: Instance, name: string, size: UDim2, position: UDim2, anchor: Vector2?)
    local panel = Instance.new("Frame")
    panel.Name = name
    panel.Size = size
    panel.Position = position
    panel.AnchorPoint = anchor or Vector2.new(0, 0)
    Theme.stylePanel(panel)
    panel.Parent = parent
    return panel
end

local function createBar(
    parent: Instance,
    name: string,
    fillName: string,
    yScale: number,
    fillColor: string,
    deepColor: string,
    sheenColor: string,
    tagText: string?
): (Frame, Frame, TextLabel)
    local track = Instance.new("Frame")
    track.Name = name
    track.Position = UDim2.new(0.04, 0, yScale, 0)
    track.Size = UDim2.new(0.92, 0, 0.28, 0)
    track.BackgroundColor3 = Theme.color("recess") or Color3.fromRGB(6, 5, 8)
    track.BorderSizePixel = 0
    track.ClipsDescendants = true
    track.Parent = parent
    Theme.styleBarHousing(track)
    local fill = Instance.new("Frame")
    fill.Name = fillName
    fill.Size = UDim2.fromScale(1, 1)
    fill.BackgroundColor3 = Theme.color(fillColor) or Color3.fromRGB(168, 36, 44)
    fill.BorderSizePixel = 0
    fill.Parent = track
    Theme.applyCorner(fill, 7)
    Theme.applyBarSheen(fill, sheenColor, deepColor)
    if tagText ~= nil and tagText ~= "" then
        local tag = createText(track, name .. "Tag", tagText, 11)
        tag.Position = UDim2.fromOffset(8, 0)
        tag.Size = UDim2.new(0.28, 0, 1, 0)
        tag.TextXAlignment = Enum.TextXAlignment.Left
        tag.ZIndex = 3
        Theme.styleLabel(tag, 11, "ivory", true)
    end
    local overlay = createText(track, name .. "Value", "", 12)
    overlay.TextXAlignment = if tagText ~= nil then Enum.TextXAlignment.Right else Enum.TextXAlignment.Center
    overlay.Position = if tagText ~= nil then UDim2.new(0.32, 0, 0, 0) else UDim2.fromScale(0, 0)
    overlay.Size = if tagText ~= nil then UDim2.new(0.66, -8, 1, 0) else UDim2.fromScale(1, 1)
    overlay.ZIndex = 3
    Theme.styleLabel(overlay, 12, "ivory", false)
    return track, fill, overlay
end

-- Only a server with skills says so. Without it the HUD stays as it was in Slice 0.
local function skillsOn(): boolean
    local ascend = ReplicatedStorage:FindFirstChild("ASCEND")
    local network = ascend and ascend:FindFirstChild("Network")
    return network ~= nil and network:GetAttribute("Skills") == true
end

local function findAscendRemote(name: string): RemoteEvent?
    local ascend = ReplicatedStorage:FindFirstChild("ASCEND")
    if ascend == nil then
        return nil
    end

    local network = ascend:FindFirstChild("Network")
    local remote = ascend:FindFirstChild(name)
    if remote == nil and network ~= nil then
        remote = network:FindFirstChild(name)
    end
    if remote ~= nil and remote:IsA("RemoteEvent") then
        return remote
    end
    return nil
end

local function findCanonicalNetworkRemote(name: string): RemoteEvent?
    local ascend = ReplicatedStorage:FindFirstChild("ASCEND")
    if ascend == nil then
        return nil
    end
    local network = ascend:FindFirstChild("Network")
    if network == nil then
        return nil
    end
    local remote = network:FindFirstChild(name)
    if remote ~= nil and remote:IsA("RemoteEvent") then
        return remote
    end
    return nil
end

local function findEnemyModel(enemyId: string): Model?
    local folder = Workspace:FindFirstChild("Enemies")
    if folder ~= nil then
        for _, child in ipairs(folder:GetChildren()) do
            if child:IsA("Model") and child:GetAttribute("EnemyId") == enemyId then
                return child
            end
        end
    end
    return nil
end

local Slice0UI = {}

export type Controller = {
    init: () -> (),
    start: () -> (),
}

-- What the combat buttons need. CombatController owns the keys, aim and timing.
-- The chests the server really sells. Without them the shop stays a preview.
export type GearShop = {
    ready: () -> boolean,
    open: (state: any, onClosed: () -> ()) -> (),
    close: () -> (),
    focus: () -> (),
    inSettings: () -> boolean,
    offer: (visible: boolean, hasShop: boolean) -> (),
    onPress: (act: () -> ()) -> (),
}

export type CombatInput = {
    press: (actionId: string) -> (),
    release: (actionId: string) -> (),
    setOnRefused: (callback: (actionId: string, reason: string) -> ()) -> (),
}

-- TeamController's part. `pick` opens the screen with the ways to play, and is false where there is only one.
-- Between two waves of Limitless it has the button for the shop.
export type Lobby = {
    offer: (visible: boolean) -> (),
    pick: (modeId: string?) -> boolean,
    onShop: (open: () -> ()) -> (),
    setShopping: (isOpen: boolean) -> (),
    -- A screen that lies over the lobby, with its own button for a controller.
    hasScreen: () -> boolean,
}

function Slice0UI.new(combat: CombatInput?, gear: GearShop?, team: Lobby?): Controller
    local self: any = {}
    local player = Players.LocalPlayer
    local streamRevisions: { [string]: number } = {}
    local latestState: StateChanged? = nil
    local latestRun: RunChanged? = nil
    local enemyBars: { [string]: BillboardGui? } = {}
    local pictures: { [string]: PowerPicture.Picture } = {}
    local fetched: string? = nil
    local actionButtons: { [string]: TextButton } = {}
    local actionKeyLabels: { [string]: TextLabel } = {}
    local actionSweeps: { [string]: Frame? } = {}
    local actionCooldownLabels: { [string]: TextLabel? } = {}
    local cooldownPeaks: { [string]: number? } = {}

    local gui = Instance.new("ScreenGui")
    gui.Name = "ASCENDSlice0"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = false
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    local defeatScreen = DefeatScreen.new()
    local victoryScreen = VictoryScreen.new()
    local victoryCinematic = false

    local function polishHudPlate(frame: GuiObject, radius: number, bgAlpha: number, strokeColor: Color3, strokeAlpha: number)
        frame.BackgroundColor3 = Color3.fromRGB(14, 11, 22)
        frame.BackgroundTransparency = bgAlpha
        frame.BorderSizePixel = 0
        local corner = frame:FindFirstChildOfClass("UICorner")
        if corner == nil then
            corner = Instance.new("UICorner")
            corner.Parent = frame
        end
        (corner :: UICorner).CornerRadius = UDim.new(0, radius)
        local stroke = frame:FindFirstChildOfClass("UIStroke")
        if stroke == nil then
            stroke = Instance.new("UIStroke")
            stroke.Parent = frame
        end
        local uiStroke = stroke :: UIStroke
        uiStroke.Color = strokeColor
        uiStroke.Thickness = 1.2
        uiStroke.Transparency = strokeAlpha
        uiStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    end

    local vitals = createPanel(gui, "Vitals", UDim2.fromScale(0.28, 0.12), UDim2.fromScale(0.02, 0.86))
    polishHudPlate(vitals, 8, 0.22, Color3.fromRGB(86, 76, 112), 0.40)
    local vitalsConstraint = Instance.new("UISizeConstraint")
    vitalsConstraint.MaxSize = Vector2.new(340, 72)
    vitalsConstraint.MinSize = Vector2.new(148, 44)
    vitalsConstraint.Parent = vitals
    local _, healthFill, healthLabel =
        createBar(vitals, "HealthBar", "HealthFill", 0.10, "crimson", "crimsonDeep", "crimsonSheen", "HP")
    local _, manaFill, manaLabel =
        createBar(vitals, "ManaBar", "ManaFill", 0.58, "sapphire", "sapphireDeep", "sapphireSheen", "MP")
    Theme.liftLabel(healthLabel)
    Theme.liftLabel(manaLabel)
    local healthTrack = vitals:FindFirstChild("HealthBar")
    if healthTrack ~= nil and healthTrack:IsA("Frame") then
        healthTrack.Size = UDim2.new(0.92, 0, 0.40, 0)
    end
    local manaTrack = vitals:FindFirstChild("ManaBar")
    if manaTrack ~= nil and manaTrack:IsA("Frame") then
        manaTrack.Size = UDim2.new(0.92, 0, 0.28, 0)
    end

    local progress =
        createPanel(gui, "Progress", UDim2.fromScale(0.22, 0.12), UDim2.fromScale(0.98, 0.02), Vector2.new(1, 0))
    polishHudPlate(progress, 8, 0.22, Color3.fromRGB(86, 76, 112), 0.40)
    local progressConstraint = Instance.new("UISizeConstraint")
    progressConstraint.MaxSize = Vector2.new(260, 80)
    progressConstraint.MinSize = Vector2.new(132, 44)
    progressConstraint.Parent = progress
    local coinIcon = Instance.new("Frame")
    coinIcon.Name = "CoinIcon"
    coinIcon.Position = UDim2.fromOffset(8, 8)
    coinIcon.Size = UDim2.fromOffset(18, 18)
    coinIcon.BackgroundColor3 = Theme.color("gold") or Color3.fromRGB(206, 168, 78)
    coinIcon.BorderSizePixel = 0
    coinIcon.Parent = progress
    Theme.applyCorner(coinIcon, 99)
    local goldBadge = createText(progress, "GoldBadge", "0", 16, UDim2.fromOffset(30, 6))
    goldBadge.Size = UDim2.new(1, -78, 0, 22)
    Theme.styleLabel(goldBadge, 16, "pearl", true)
    local shopPlus = Instance.new("TextButton")
    shopPlus.Name = "ShopPlus"
    shopPlus.AnchorPoint = Vector2.new(1, 0)
    shopPlus.Position = UDim2.new(1, -6, 0, 6)
    shopPlus.Size = UDim2.fromOffset(28, 28)
    shopPlus.Text = "+"
    shopPlus.Selectable = true
    Theme.styleButton(shopPlus, "lilac")
    local plusCorner = shopPlus:FindFirstChildOfClass("UICorner")
    if plusCorner then
        plusCorner.CornerRadius = UDim.new(0, 6)
    end
    local plusStroke = Instance.new("UIStroke")
    plusStroke.Color = Color3.fromRGB(118, 102, 148)
    plusStroke.Thickness = 1
    plusStroke.Transparency = 0.35
    plusStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    plusStroke.Parent = shopPlus
    Theme.bindHoverPress(shopPlus, "lifted", "slate")
    shopPlus.Parent = progress
    local progressLabel = createText(progress, "Progress", "Level --", 15, UDim2.fromOffset(8, 32))
    progressLabel.Size = UDim2.new(1, -16, 0, 18)
    Theme.styleLabel(progressLabel, 15, "ivory", true)
    local xpTrack, xpFill, xpLabel = createBar(progress, "XPBar", "XPFill", 0.72, "xp", "xpDeep", "xpSheen", nil)

    -- A tint over the track also works when XP wraps to zero. Never tween the
    -- authoritative fill size or display intermediate levels.
    local levelPulse = LevelPulse.new()
    local function fitText(label: TextLabel | TextButton, maxSize: number)
        (label :: TextLabel).TextScaled = true
        local limit = Instance.new("UITextSizeConstraint")
        limit.MinTextSize = 8
        limit.MaxTextSize = maxSize
        limit.Parent = label
    end
    fitText(progressLabel, 16)
    fitText(goldBadge, 18)
    Theme.liftLabel(progressLabel)
    Theme.liftLabel(goldBadge)
    fitText(xpLabel, 12)

    local function bindLevelCue()
        local tint = Instance.new("Frame")
        tint.Name = "LevelTint"
        tint.Size = UDim2.fromScale(1, 1)
        tint.BorderSizePixel = 0
        tint.BackgroundColor3 = assert(Theme.color("gold"))
        tint.BackgroundTransparency = 1
        tint.ZIndex = 2
        Theme.applyCorner(tint, 7)
        tint.Parent = xpTrack
        local resting = progressLabel.TextColor3
        local fade: Tween? = nil
        local labelFade: Tween? = nil
        local generation = 0
        local function show()
            generation += 1
            local current = generation
            if fade then fade:Cancel() end
            if labelFade then labelFade:Cancel() end
            progressLabel.TextColor3 = tint.BackgroundColor3
            tint.BackgroundTransparency = 0.78
            if Theme.reducedMotionEnabled() then
                task.delay(0.7, function()
                    if current == generation and tint.Parent then
                        tint.BackgroundTransparency = 1
                        progressLabel.TextColor3 = resting
                    end
                end)
                return
            end
            local service = game:GetService("TweenService")
            local timing = TweenInfo.new(0.48, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
            local bar = service:Create(tint, timing, { BackgroundTransparency = 1 })
            local label = service:Create(progressLabel, timing, { TextColor3 = resting })
            fade, labelFade = bar, label
            bar:Play()
            label:Play()
        end
        progress:GetPropertyChangedSignal("Visible"):Connect(function()
            if progress.Visible and levelPulse.reveal() then show() end
        end)
        return show
    end
    local showLevelCue = bindLevelCue()
    xpTrack.Position = UDim2.new(0.04, 0, 1, -16)
    xpTrack.Size = UDim2.new(0.92, 0, 0, 10)

    local floorChip =
        createPanel(gui, "FloorChip", UDim2.fromScale(0.16, 0.04), UDim2.fromScale(0.5, 0.02), Vector2.new(0.5, 0))
    Theme.styleGlassPill(floorChip)
    polishHudPlate(floorChip, 99, 0.28, Color3.fromRGB(96, 86, 126), 0.38)
    local floorLabel = createText(floorChip, "FloorLabel", Theme.copy.sanctuary, 13)
    floorLabel.Size = UDim2.fromScale(1, 1)
    floorLabel.TextXAlignment = Enum.TextXAlignment.Center
    Theme.styleLabel(floorLabel, 20, "ivory", true)
    Theme.liftLabel(floorLabel)

    -- The boss bar, a thin strip under the floor name. The panel it replaces grew over the middle of the fight.
    local enemyPanel = Instance.new("Frame")
    enemyPanel.Name = "Enemies"
    enemyPanel.BackgroundTransparency = 1
    enemyPanel.AutomaticSize = Enum.AutomaticSize.None
    enemyPanel.Visible = false
    enemyPanel.Parent = gui
    local bossTrack, bossFill, bossValue =
        createBar(enemyPanel, "BossBar", "BossFill", 0, "crimson", "crimsonDeep", "crimsonSheen", nil)
    bossTrack.Position = UDim2.fromScale(0, 0)
    bossTrack.Size = UDim2.fromScale(1, 1)
    bossValue.TextXAlignment = Enum.TextXAlignment.Right
    bossValue.Size = UDim2.new(1, -10, 1, 0)
    local bossLabel = createText(bossTrack, "Boss", "", 13)
    bossLabel.Position = UDim2.fromOffset(10, 0)
    bossLabel.Size = UDim2.new(1, -20, 1, 0)
    bossLabel.ZIndex = 3
    Theme.styleLabel(bossLabel, 13, "ivory", true)
    bossLabel.Visible = false
    local bossTrial = BossTrial.new(gui, bossLabel, bossValue)

    local entry = SanctuaryView.new(gui)
    local sanctuary, flame = entry.panel, entry.flame

    -- The way in for somebody who does not walk to a gate.
    local playButton = Instance.new("TextButton")
    playButton.Name = "Play"
    playButton.AnchorPoint = Vector2.new(1, 1)
    playButton.Size = UDim2.fromOffset(120, 48)
    playButton.Text = Theme.copy.play
    playButton.Visible = false
    playButton.Selectable = true
    Theme.styleButton(playButton, "ember")
    local playCorner = playButton:FindFirstChildOfClass("UICorner")
    if playCorner then
        playCorner.CornerRadius = UDim.new(0, 8)
    end
    Theme.bindHoverPress(playButton, "emberHot", "ember")
    playButton.Parent = gui
    local playButtonConstraint = Instance.new("UISizeConstraint")
    playButtonConstraint.MinSize = Vector2.new(48, 48)
    playButtonConstraint.Parent = playButton


    local actions =
        createPanel(gui, "Actions", UDim2.fromScale(0.28, 0.1), UDim2.fromScale(0.5, 0.98), Vector2.new(0.5, 1))
    actions.Visible = false
    actions.BackgroundTransparency = 1
    local actionsConstraint = Instance.new("UISizeConstraint")
    actionsConstraint.MaxSize = Vector2.new(340, 64)
    actionsConstraint.MinSize = Vector2.new(240, 48)
    actionsConstraint.Parent = actions
    -- Skills that open later get their own row over the bar, so the five buttons of the first floors stay where they are.
    local skillRow = Instance.new("Frame")
    skillRow.Name = "Skills"
    skillRow.BackgroundTransparency = 1
    skillRow.Visible = false
    skillRow.Parent = gui
    local actionIds = { "Basic", "Dodge", "Parry", "Block", "Skill1", "Skill2", "Skill3", "Ultimate" }
    local actionLayout = Instance.new("UIListLayout")
    actionLayout.FillDirection = Enum.FillDirection.Horizontal
    actionLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    actionLayout.VerticalAlignment = Enum.VerticalAlignment.Center
    actionLayout.Padding = UDim.new(0, 8)
    actionLayout.SortOrder = Enum.SortOrder.LayoutOrder
    actionLayout.Parent = actions
    actionLayout:Clone().Parent = skillRow
    for order, actionId in ipairs(actionIds) do
        local button = Instance.new("TextButton")
        button.Name = actionId
        button.LayoutOrder = order
        local later = LATER[actionId] == true
        button.Size = if later then UDim2.fromOffset(50, 50) else UDim2.fromOffset(58, 58)
        button.Text = ""
        button.Visible = not later
        Theme.styleButton(button, "lilac")
        Theme.styleOrnateSlot(button)
        button.Parent = if later then skillRow else actions
        local buttonConstraint = Instance.new("UISizeConstraint")
        buttonConstraint.MinSize = Vector2.new(48, 48)
        buttonConstraint.Parent = button
        local aspect = Instance.new("UIAspectRatioConstraint")
        aspect.AspectRatio = 1
        aspect.Parent = button
        Theme.paintActionIcon(button, actionId)
        local picture = PowerPicture.new(button, button:FindFirstChild("Icon") :: GuiObject?)
        picture.image.ZIndex = 3
        picture.image.Position = UDim2.fromOffset(2, 2)
        pictures[actionId] = picture
        local keyPill = Instance.new("Frame")
        keyPill.Name = "KeybindPill"
        keyPill.AnchorPoint = Vector2.new(0.5, 1)
        keyPill.Position = UDim2.new(0.5, 0, 1, -3)
        keyPill.Size = UDim2.new(0.72, 0, 0, 15)
        keyPill.BackgroundColor3 = Color3.fromRGB(10, 8, 16)
        keyPill.BackgroundTransparency = 0.08
        keyPill.BorderSizePixel = 0
        keyPill.ZIndex = 5
        keyPill.Parent = button
        local pillCorner = Instance.new("UICorner")
        pillCorner.CornerRadius = UDim.new(0, 4)
        pillCorner.Parent = keyPill
        local pillStroke = Instance.new("UIStroke")
        pillStroke.Color = Color3.fromRGB(84, 76, 108)
        pillStroke.Thickness = 1
        pillStroke.Transparency = 0.4
        pillStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
        pillStroke.Parent = keyPill
        local keyBadge = createText(keyPill, "Keybind", Theme.keybinds[actionId], 10)
        keyBadge.Size = UDim2.fromScale(1, 1)
        keyBadge.TextXAlignment = Enum.TextXAlignment.Center
        keyBadge.ZIndex = 6
        Theme.styleLabel(keyBadge, 10, "pearl", false)
        local cooldownLabel = createText(button, "Cooldown", "", 14)
        cooldownLabel.TextXAlignment = Enum.TextXAlignment.Center
        cooldownLabel.ZIndex = 5
        Theme.styleLabel(cooldownLabel, 14, "ivory", false)
        cooldownLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
        cooldownLabel.TextStrokeTransparency = 0.35
        cooldownLabel.AnchorPoint = Vector2.new(0.5, 0.5)
        cooldownLabel.Size = UDim2.new(1, 0, 0, 18)
        local sweep = Instance.new("Frame")
        sweep.Name = "CooldownSweep"
        sweep.BackgroundColor3 = Theme.color("recess") or Color3.fromRGB(6, 5, 8)
        sweep.BackgroundTransparency = 0.55
        sweep.BorderSizePixel = 0
        sweep.Size = UDim2.fromScale(1, 0)
        sweep.Position = UDim2.fromScale(0, 1)
        sweep.AnchorPoint = Vector2.new(0, 1)
        sweep.Visible = false
        sweep.Active = false
        sweep.ZIndex = 4
        sweep.Parent = button
        local sweepCorner = Instance.new("UICorner")
        sweepCorner.CornerRadius = UDim.new(0, 8)
        sweepCorner.Parent = sweep
        local radial = Instance.new("Frame")
        radial.Name = "CooldownRadial"
        radial.AnchorPoint = Vector2.new(0.5, 0.5)
        radial.Position = UDim2.fromScale(0.5, 0.42)
        radial.Size = UDim2.fromScale(0.72, 0.72)
        radial.BackgroundColor3 = Theme.color("recess") or Color3.fromRGB(6, 5, 8)
        radial.BackgroundTransparency = 0.35
        radial.BorderSizePixel = 0
        radial.Visible = false
        radial.Active = false
        radial.ZIndex = 2
        radial.Parent = button
        Theme.applyCorner(radial, 99)
        Theme.bindClickMotion(button)
        actionButtons[actionId] = button
        actionKeyLabels[actionId] = keyBadge
        actionSweeps[actionId] = sweep
        actionCooldownLabels[actionId] = cooldownLabel
    end

    local reject =
        createPanel(gui, "Reject", UDim2.fromScale(0.24, 0.05), UDim2.fromScale(0.5, 0.08), Vector2.new(0.5, 0))
    reject.Visible = false
    local rejectLabel = createText(reject, "RejectLabel", "", 13, UDim2.fromOffset(12, 4))
    rejectLabel.Size = UDim2.new(1, -24, 1, -8)
    rejectLabel.TextXAlignment = Enum.TextXAlignment.Center
    Theme.styleLabel(rejectLabel, 13, "ivory", false)

    local resultPanel =
        createPanel(gui, "Result", UDim2.fromScale(0.84, 0.4), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
    resultPanel.Visible = false
    local resultConstraint = Instance.new("UISizeConstraint")
    local resultMaxW, resultMaxH = Theme.resultPanelMaxSize()
    resultConstraint.MaxSize = Vector2.new(resultMaxW, resultMaxH)
    resultConstraint.MinSize = Vector2.new(240, Theme.resultPanelMinHeight())
    resultConstraint.Parent = resultPanel
    local resultScale = Instance.new("UIScale")
    resultScale.Parent = resultPanel
    local resultLabel = createText(resultPanel, "ResultLabel", "", 24)
    resultLabel.Position = UDim2.new(0, 16, 0, 10)
    resultLabel.Size = UDim2.new(1, -32, 0, 30)
    resultLabel.TextXAlignment = Enum.TextXAlignment.Center
    Theme.styleLabel(resultLabel, 24, "ivory", true)
    local floorCaption = createText(resultPanel, "FloorCaption", "", 16)
    floorCaption.Size = UDim2.new(1, -32, 0, 20)
    floorCaption.TextXAlignment = Enum.TextXAlignment.Center
    Theme.styleLabel(floorCaption, 16, "silver", true)
    floorCaption.Visible = false
    local rewardXp = createText(resultPanel, "RewardXP", "", 14, UDim2.new(0, 20, 0, 46))
    rewardXp.Size = UDim2.new(1, -40, 0, 18)
    rewardXp.TextXAlignment = Enum.TextXAlignment.Center
    local rewardGold = createText(resultPanel, "RewardGold", "", 14, UDim2.new(0, 20, 0, 66))
    rewardGold.Size = UDim2.new(1, -40, 0, 18)
    rewardGold.TextXAlignment = Enum.TextXAlignment.Center
    local levelUpLabel = createText(resultPanel, "LevelUp", "", 16, UDim2.new(0, 20, 0, 86))
    levelUpLabel.Size = UDim2.new(1, -40, 0, 20)
    levelUpLabel.TextXAlignment = Enum.TextXAlignment.Center
    Theme.styleLabel(levelUpLabel, 16, "pearl", true)
    levelUpLabel.Visible = false
    local countdownTrack = Instance.new("Frame")
    countdownTrack.Name = "VictoryCountdown"
    countdownTrack.Position = UDim2.new(0, 16, 0, 116)
    countdownTrack.Size = UDim2.new(1, -148, 0, 18)
    countdownTrack.BackgroundColor3 = Theme.color("recess") or Color3.fromRGB(6, 5, 8)
    countdownTrack.BorderSizePixel = 0
    countdownTrack.Parent = resultPanel
    Theme.styleBarHousing(countdownTrack)
    local countdownFill = Instance.new("Frame")
    countdownFill.Name = "Remaining"
    countdownFill.Size = UDim2.fromScale(1, 1)
    countdownFill.BackgroundColor3 = Theme.color("pearl") or Color3.fromRGB(236, 234, 228)
    countdownFill.BorderSizePixel = 0
    countdownFill.Parent = countdownTrack
    Theme.applyCorner(countdownFill, 8)
    Theme.applyBarSheen(countdownFill, "xpSheen", "xpDeep")
    local countdownText = createText(resultPanel, "CountdownText", "", 13, UDim2.new(0, 16, 0, 140))
    countdownText.Size = UDim2.new(1, -148, 0, 20)
    countdownText.TextXAlignment = Enum.TextXAlignment.Center
    local skipButton = Instance.new("TextButton")
    skipButton.Name = "SkipReturn"
    skipButton.Position = UDim2.new(1, -124, 0, 112)
    skipButton.Size = UDim2.new(0, 108, 0, 52)
    local skipConstraint = Instance.new("UISizeConstraint")
    skipConstraint.MinSize = Vector2.new(48, 48)
    skipConstraint.Parent = skipButton
    skipButton.Text = Theme.copy.skip
    skipButton.Selectable = true
    Theme.styleButton(skipButton, "violet")
    Theme.bindHoverPress(skipButton, "emberHot", "ember")
    skipButton.Parent = resultPanel

    local shopPanel =
        createPanel(gui, "Shop", UDim2.fromScale(0.86, 0.62), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
    Theme.styleMistPanel(shopPanel)
    shopPanel.Visible = false
    local shopScale = Instance.new("UIScale")
    shopScale.Parent = shopPanel
    local shopTitle = createText(shopPanel, "Title", Theme.copy.shop, 22, UDim2.fromOffset(16, 10))
    shopTitle.Size = UDim2.new(1, -120, 0, 28)
    Theme.styleLabel(shopTitle, 22, "ivory", true)
    local shopBalance = createText(shopPanel, "Balance", "0", 14, UDim2.new(1, -168, 0, 14))
    shopBalance.Size = UDim2.fromOffset(96, 22)
    shopBalance.TextXAlignment = Enum.TextXAlignment.Right
    Theme.styleLabel(shopBalance, 14, "ivory", true)
    local shopClose = Instance.new("TextButton")
    shopClose.Name = "ShopClose"
    shopClose.AnchorPoint = Vector2.new(1, 0)
    shopClose.Position = UDim2.new(1, -8, 0, 8)
    shopClose.Size = UDim2.fromOffset(48, 48)
    shopClose.Text = "X"
    shopClose.Selectable = true
    Theme.styleButton(shopClose, "lilac")
    Theme.bindHoverPress(shopClose, "lifted", "slate")
    shopClose.Parent = shopPanel
    local shopTabs = Instance.new("Frame")
    shopTabs.Name = "Tabs"
    shopTabs.BackgroundTransparency = 1
    shopTabs.Position = UDim2.fromOffset(12, 68)
    shopTabs.Size = UDim2.new(1, -24, 0, 36)
    shopTabs.Parent = shopPanel
    local shopTabLayout = Instance.new("UIListLayout")
    shopTabLayout.FillDirection = Enum.FillDirection.Horizontal
    shopTabLayout.Padding = UDim.new(0, 8)
    shopTabLayout.SortOrder = Enum.SortOrder.LayoutOrder
    shopTabLayout.Parent = shopTabs
    local shopTabButtons: { [string]: TextButton } = {}
    for order, tab in ipairs(Shop.tabs) do
        local tabButton = Instance.new("TextButton")
        tabButton.Name = tab.id
        tabButton.LayoutOrder = order
        tabButton.Size = UDim2.new(0.24, -6, 1, 0)
        tabButton.Text = tab.label
        tabButton.Selectable = true
        Theme.styleTab(tabButton)
        fitText(tabButton, 14)
        Theme.bindHoverPress(tabButton, "lifted", "slate")
        tabButton.Parent = shopTabs
        shopTabButtons[tab.id] = tabButton
    end
    local shopBody = Instance.new("Frame")
    shopBody.Name = "Body"
    shopBody.BackgroundTransparency = 1
    shopBody.Position = UDim2.fromOffset(12, 108)
    shopBody.Size = UDim2.new(1, -24, 1, -120)
    shopBody.Parent = shopPanel
    local shopBodyScale = Instance.new("UIScale")
    shopBodyScale.Parent = shopBody
    local shopCards = Instance.new("ScrollingFrame")
    shopCards.Name = "Cards"
    shopCards.BackgroundTransparency = 1
    shopCards.BorderSizePixel = 0
    shopCards.ScrollBarThickness = 4
    shopCards.CanvasSize = UDim2.new(0, 0, 0, 0)
    shopCards.AutomaticCanvasSize = Enum.AutomaticSize.Y
    shopCards.Size = UDim2.new(0.58, -8, 1, 0)
    shopCards.Parent = shopBody
    local shopCardLayout = Instance.new("UIListLayout")
    shopCardLayout.Padding = UDim.new(0, 8)
    shopCardLayout.SortOrder = Enum.SortOrder.LayoutOrder
    shopCardLayout.Parent = shopCards
    -- Allow long preview copy to flow above the action in short phone viewports.
    local shopDetail = Instance.new("ScrollingFrame")
    shopDetail.Name = "Detail"
    shopDetail.Position = UDim2.fromScale(0.58, 0)
    shopDetail.Size = UDim2.new(0.42, 0, 1, 0)
    shopDetail.BackgroundTransparency = 1
    shopDetail.BorderSizePixel = 0
    shopDetail.CanvasSize = UDim2.fromOffset(0, 0)
    shopDetail.AutomaticCanvasSize = Enum.AutomaticSize.Y
    shopDetail.ScrollBarThickness = 4
    shopDetail.Parent = shopBody
    local detailList = Instance.new("UIListLayout")
    detailList.SortOrder = Enum.SortOrder.LayoutOrder
    detailList.HorizontalAlignment = Enum.HorizontalAlignment.Center
    detailList.Padding = UDim.new(0, 8)
    detailList.Parent = shopDetail
    local shopDetailTitle = createText(shopDetail, "DetailTitle", "", 16, UDim2.fromOffset(10, 10))
    shopDetailTitle.Size = UDim2.new(1, -20, 0, 22)
    Theme.styleLabel(shopDetailTitle, 16, "ivory", true)
    local shopDetailBody = createText(shopDetail, "DetailBody", "", 13, UDim2.fromOffset(10, 36))
    shopDetailBody.Size = UDim2.new(1, -14, 0, 0)
    shopDetailBody.TextWrapped = true
    shopDetailBody.TextYAlignment = Enum.TextYAlignment.Top
    Theme.styleLabel(shopDetailBody, 13, "muted", false)
    local shopAction = Instance.new("TextButton")
    shopAction.Name = "ShopAction"
    shopAction.Position = UDim2.new(0, 10, 1, -92)
    shopAction.Size = UDim2.new(1, -20, 0, 40)
    shopAction.Text = "Preview"
    shopAction.Selectable = true
    Theme.styleButton(shopAction, "violet")
    Theme.bindHoverPress(shopAction, "emberHot", "ember")
    shopAction.Parent = shopDetail
    local shopStatus = createText(shopDetail, "Status", "", 12, UDim2.new(0, 10, 1, -40))
    shopStatus.Size = UDim2.new(1, -20, 0, 28)
    shopStatus.TextWrapped = true
    Theme.styleLabel(shopStatus, 12, "silver", false)

    for index, label in {shopDetailTitle, shopDetailBody, shopStatus} do
        label.LayoutOrder = if index == 3 then 4 else index
        label.Size = UDim2.new(1, -14, 0, 0)
        label.TextWrapped = true
        label.AutomaticSize = Enum.AutomaticSize.Y
    end
    shopAction.LayoutOrder = 3
    fitText(shopAction, 14)

    local combatActionRemote: RemoteEvent? = nil
    local choosePowerRemote: RemoteEvent? = nil
    local startRunRemote: RemoteEvent? = nil
    local requestSnapshotRemote: RemoteEvent? = nil
    local skipReturnRemote: RemoteEvent? = nil
    local isBlockHeld = false
    local blockTouchInput: InputObject? = nil
    local lastSkipSentAt = 0
    local lastSnapshotRequestAt = 0
    local stateRevisionAtClear: number? = nil
    local clearedAt = 0
    -- The win screen has made way for the gate, and stays away until the next win.
    local victoryLapsed = false
    local skipPendingRunId: string? = nil
    local stateBeforeLatest: StateChanged? = nil
    local victoryRecoveryAsked = false
    local victoryRecoveryGotState = false
    local victoryRecoveryGotRun = false
    local victoryRecoveryStateAt = 0
    local victoryRecoveryRevisionAtAsk: number? = nil
    local closeShop: () -> ()
    local shopOpen = false
    local shopTab = "PowerChests"
    local shopSelectedId: string? = nil
    local shopOfferCards: { [string]: TextButton } = {}
    local paintShopDetail: () -> ()
    local victoryBaseline: StateChanged? = nil
    local rewardAnimStartedAt: number? = nil
    local rewardAnimFromXp = 0
    local rewardAnimFromGold = 0
    local rewardAnimToXp = 0
    local rewardAnimToGold = 0
    local rewardAnimFromLevel = 1
    local rewardAnimToLevel = 1

    local function showReject(message: string)
        rejectLabel.Text = message
        Theme.playPanelOpen(reject)
        task.delay(2.5, function()
            if rejectLabel.Text == message then
                Theme.playPanelClose(reject)
            end
        end)
    end
    -- A power was just earned. It is taken in the shop.
    for powerId, trial in Trials do
        player:GetAttributeChangedSignal(trial.attribute):Connect(function()
            if player:GetAttribute(trial.attribute) == trial.count then
                showReject(`{powerId} earned: see the shop`)
            end
        end)
    end

    local function currentInputKind(): string
        local last = UserInputService:GetLastInputType()
        return Theme.inputKind(last.Name)
    end

    -- The wave after which a Limitless run opens an attack, as its slot shows it.
    local lockedTill: { [string]: string? } = {}
    local function showAction(actionId: string, powerId: string?, cooling: boolean, stunned: boolean)
        local icons = PowerIcons.of(powerId, actionId)
        local asset = if not icons then nil
            elseif cooling then icons.cooldown
            elseif stunned or lockedTill[actionId] then icons.locked
            else icons.ready
        pictures[actionId].show(asset)
    end

    -- Which buttons are on the bar: the skills the player opened, and only if they want a bar at all.
    local function paintActions()
        local state = latestState
        local runSkills = player:GetAttribute("WaveSkills")
        local opened = if skillsOn() and state ~= nil then Skills.usable(state.powerId, state.level, runSkills) else {}
        -- A Limitless run shows from the start what it will open.
        local showsLocked = skillsOn() and state ~= nil and state.powerId ~= nil and type(runSkills) == "number"
        if state and fetched ~= (state.powerId or "") then
            fetched = state.powerId or ""
            PowerPicture.want(PowerIcons.forPower(state.powerId))
        end
        local now = Workspace:GetServerTimeNow()
        for actionId, button in pairs(actionButtons) do
            local wanted = Settings.hud().skillBar or currentInputKind() == "touch"
            local isLocked = LATER[actionId] == true and opened[actionId] == nil
            lockedTill[actionId] = if isLocked and showsLocked then `W{(table.find(Skills.order, actionId) :: number - 1) * Skills.everyWaves}` else nil
            button.Visible = wanted and (not isLocked or showsLocked)
            if button.Visible and state then
                showAction(actionId, state.powerId, UIState.cooldownRemaining(now, state.cooldownEndsAt, actionId) > 0, state.isStunned)
            end
        end
    end

    local function refreshKeybinds()
        local kind = currentInputKind()
        for actionId, label in pairs(actionKeyLabels) do
            local text = Theme.keybindLabel(actionId, kind)
            label.Text = text
            local cooldownLabel = actionCooldownLabels[actionId]
            local shown = text ~= ""
            local bottom = if shown then 18 else 2
            pictures[actionId].image.Size = UDim2.new(1, -4, 1, -2 - bottom)
            if cooldownLabel then
                cooldownLabel.Position = UDim2.new(0.5, 0, 0.5, (2 - bottom) / 2)
            end
            label.Visible = shown
            local pill = label.Parent
            if pill ~= nil and pill:IsA("GuiObject") and pill.Name == "KeybindPill" then
                pill.Visible = shown
            end
        end
    end

    local function paintStun(stunned: boolean)
        local fade = if stunned then 0.5 else 0
        for _, button in pairs(actionButtons) do
            button.BackgroundTransparency = fade
            button.AutoButtonColor = false
            local stroke = button:FindFirstChildOfClass("UIStroke")
            if stroke ~= nil then
                stroke.Transparency = fade
            end
            for _, child in ipairs(button:GetDescendants()) do
                if child:IsA("TextLabel") then
                    child.TextTransparency = if child.Name == "Cooldown" or child.Name == "Keybind" then 0 else fade
                elseif child:IsA("UIStroke") then
                    child.Transparency = fade
                end
            end
            Theme.setActionIconFade(button:FindFirstChild("Icon") :: GuiObject?, fade)
        end
    end

    local function clearEnemyBars()
        for _, billboard in pairs(enemyBars) do
            if billboard ~= nil then
                billboard:Destroy()
            end
        end
        table.clear(enemyBars)
    end

    local function refreshEnemyFallback()
        local inCombat = latestRun ~= nil and (latestRun.phase == "Combat" or latestRun.phase == "Boss")
        enemyPanel.Visible = inCombat and bossLabel.Visible
        if not enemyPanel.Visible then
            bossTrial.watch(nil)
        end
    end

    local function attachEnemyBar(enemy: EnemySnapshot)
        -- A boss has the bar at the top of the screen.
        if enemy.isBoss then
            return
        end
        local model = findEnemyModel(enemy.enemyId)
        if model == nil then
            return
        end
        local adornee = model:FindFirstChild("Head") or model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
        if adornee == nil or not adornee:IsA("BasePart") then
            return
        end
        local existing = enemyBars[enemy.enemyId]
        if existing ~= nil then
            existing:Destroy()
        end
        local billboard = Instance.new("BillboardGui")
        billboard.Name = "ASCENDEnemyBar"
        billboard.AlwaysOnTop = true
        billboard.Size = UDim2.fromOffset(118, 34)
        -- The adornee is the head. A Stalker of height 3 gets 3.4, as before.
        billboard.StudsOffset = Vector3.new(0, 3.4 * (tonumber(model:GetAttribute("BodyHeight")) or 3) / 3, 0)
        billboard.Adornee = adornee
        billboard.Parent = gui
        local nameLabel = createText(billboard, "Name", Theme.enemyDisplayName(enemy.archetypeId), 11)
        nameLabel.Size = UDim2.new(1, 0, 0, 14)
        nameLabel.TextXAlignment = Enum.TextXAlignment.Center
        Theme.styleLabel(nameLabel, 11, "ivory", true)
        local track = Instance.new("Frame")
        track.Name = "Track"
        track.Position = UDim2.fromOffset(0, 16)
        track.Size = UDim2.new(1, 0, 0, 16)
        track.BackgroundColor3 = Theme.color("recess") or Color3.fromRGB(6, 5, 8)
        track.BorderSizePixel = 0
        track.ClipsDescendants = true
        track.Parent = billboard
        Theme.styleBarHousing(track)
        local fill = Instance.new("Frame")
        fill.Name = "Fill"
        fill.Size = UDim2.new(Theme.fillRatio(enemy.health, enemy.maxHealth), 0, 1, 0)
        fill.BackgroundColor3 = Theme.color("crimson") or Color3.fromRGB(168, 36, 44)
        fill.BorderSizePixel = 0
        fill.Parent = track
        Theme.applyCorner(fill, 7)
        Theme.applyBarSheen(fill, "crimsonSheen", "crimsonDeep")
        local value = createText(
            track,
            "Value",
            UIState.formatNumber(enemy.health) .. "/" .. UIState.formatNumber(enemy.maxHealth),
            11
        )
        value.TextXAlignment = Enum.TextXAlignment.Center
        value.ZIndex = 3
        Theme.styleLabel(value, 11, "ivory", false)
        enemyBars[enemy.enemyId] = billboard
    end

    -- XP, Gold and Skip come in with the title, after the final kill had the screen for itself.
    local function spoilsMayShow(): boolean
        -- Never while a beaten boss says goodbye.
        return clearedAt < math.huge and (GuiService.ReducedMotionEnabled or os.clock() - clearedAt >= Theme.VICTORY_WAIT + 0.4)
    end

    -- The shop between floors waits until the final blow had the screen for itself.
    local function mayShopBetween(): boolean
        local run = latestRun
        return run ~= nil and UIState.betweenFloors(run.phase, run.returnsAt) and run.floor < UIState.LAST_FLOOR and gear ~= nil and gear.ready() and spoilsMayShow()
    end

    -- "Lobby", or "Sanctuary" for the hall of the campaign. nil on a server without a lobby, where the Sanctuary is both.
    local function isInRoom(name: string): boolean
        return player:GetAttribute("Room") == name
    end

    -- In the training area of the lobby. The attack keys work there, and no run comes with it.
    local function isPractising(): boolean
        return player:GetAttribute("Practice") == true
    end

    -- Between two waves of Limitless the shop is open.
    local function isWaveBreak(): boolean
        local run = latestRun
        return run ~= nil and run.floor == 0 and #run.enemies == 0 and player:GetAttribute("WaveBreak") == true
            and gear ~= nil and gear.ready()
    end

    -- When the player got their power. The panel shows that for a moment and never comes back.
    local boundAt: number? = nil
    local entryShown: string? = nil
    local function refreshEntry()
        local hasPower = latestState ~= nil and latestState.powerId ~= nil
        local since = if boundAt then os.clock() - boundAt else nil
        local shown = SanctuaryLayout.entry(latestState ~= nil, hasPower, since, shopOpen or latestRun ~= nil or isInRoom("Lobby"))
        if shown == entryShown then
            return
        end
        local wasOpen = entryShown ~= nil
        entryShown = shown
        if shown then
            entry.selectFlame(shown == "Bound")
        end
        if shown and not wasOpen then
            Theme.playPanelOpen(sanctuary)
        elseif not shown then
            Theme.playPanelClose(sanctuary)
        end
    end

    local function refreshSanctuaryChrome()
        local inSanctuary = latestRun == nil
            or (
                latestRun.phase ~= "Combat"
                and latestRun.phase ~= "Boss"
                and latestRun.phase ~= "Cleared"
                and latestRun.phase ~= "Defeat"
                and latestRun.phase ~= "Conquest"
            )
        local powerChosen = latestState ~= nil and latestState.powerId ~= nil
        refreshEntry()
        -- The lobby is for picking a way to play. The altar and the shop for Gold are in the campaign's hall, and its gate
        -- is the way up, so there is no button for that.
        local isLobby = isInRoom("Lobby")
        playButton.Visible = (powerChosen or isLobby) and not isInRoom("Sanctuary") and inSanctuary and not shopOpen and entryShown == nil
        shopPlus.Visible = inSanctuary and not shopOpen and not isLobby
        shopPlus.Active = shopPlus.Visible
        if gear then
            gear.offer((inSanctuary or mayShopBetween()) and not shopOpen, not isLobby)
        end
        if team then
            team.offer(inSanctuary and (powerChosen or isLobby) and not shopOpen)
            team.setShopping(shopOpen)
        end
    end

    local function restResultChrome()
        victoryCinematic = false
        gui.DisplayOrder = 0
        resultConstraint.MaxSize = Vector2.new(Theme.resultPanelMaxSize())
        resultConstraint.MinSize = Vector2.new(240, Theme.resultPanelMinHeight())
        Theme.stylePanel(resultPanel)
        resultLabel.TextTransparency = 0
        resultLabel.Visible = true
        floorCaption.Visible = false
        rewardXp.TextXAlignment = Enum.TextXAlignment.Left
        rewardGold.TextXAlignment = Enum.TextXAlignment.Left
        Theme.styleLabel(rewardXp, 14, "parchment", false)
        Theme.styleLabel(rewardGold, 14, "parchment", false)
        Theme.styleLabel(countdownText, 13, "parchment", false)
    end

    local function applyVictoryResultLayout(width: number, height: number)
        local layout = Theme.victoryLayout(width, height)
        resultPanel.AnchorPoint = Vector2.new(0, 0)
        resultPanel.Position = UDim2.fromScale(0, 0)
        resultPanel.Size = UDim2.fromScale(1, 1)
        resultConstraint.MaxSize = Vector2.new(100000, 100000)
        resultConstraint.MinSize = Vector2.new(240, Theme.resultPanelMinHeight())
        resultPanel.BackgroundTransparency = 1
        -- The cinematic title lives on ASCENDVictory; ResultLabel stays named for observers.
        resultLabel.Visible = true
        resultLabel.TextTransparency = 1
        resultLabel.Position = UDim2.fromOffset(layout.title.x, layout.title.y)
        resultLabel.Size = UDim2.fromOffset(layout.title.w, layout.title.h)
        floorCaption.Visible = false
        rewardXp.Position = UDim2.fromOffset(layout.xp.x, layout.xp.y)
        rewardXp.Size = UDim2.fromOffset(layout.xp.w, layout.xp.h)
        rewardXp.TextXAlignment = Enum.TextXAlignment.Center
        Theme.styleLabel(rewardXp, 16, "pearl", true)
        rewardGold.Position = UDim2.fromOffset(layout.gold.x, layout.gold.y)
        rewardGold.Size = UDim2.fromOffset(layout.gold.w, layout.gold.h)
        rewardGold.TextXAlignment = Enum.TextXAlignment.Center
        Theme.styleLabel(rewardGold, 16, "pearl", true)
        levelUpLabel.Position = UDim2.fromOffset(layout.levelUp.x, layout.levelUp.y)
        levelUpLabel.Size = UDim2.fromOffset(layout.levelUp.w, layout.levelUp.h)
        countdownTrack.Position = UDim2.fromOffset(layout.countdown.x, layout.countdown.y)
        countdownTrack.Size = UDim2.fromOffset(layout.countdown.w, layout.countdown.h)
        countdownText.Position = UDim2.fromOffset(layout.countdownText.x, layout.countdownText.y)
        countdownText.Size = UDim2.fromOffset(layout.countdownText.w, layout.countdownText.h)
        Theme.styleLabel(countdownText, 14, "silver", false)
        skipButton.Position = UDim2.fromOffset(layout.skip.x, layout.skip.y)
        skipButton.Size = UDim2.fromOffset(layout.skip.w, layout.skip.h)
    end

    local function showVictoryCinematic(floor: number?)
        victoryCinematic = true
        gui.DisplayOrder = VictoryScreen.displayOrder() + 1
        vitals.Visible = false
        progress.Visible = false
        floorChip.Visible = false
        victoryScreen.show({ floor = floor, title = Theme.copy.floorClear })
        applyVictoryResultLayout(gui.AbsoluteSize.X, gui.AbsoluteSize.Y)
    end

    local function hideVictoryCinematic()
        if victoryCinematic or victoryScreen.isVisible() then
            victoryScreen.hide()
        end
        restResultChrome()
    end

    local function endVictory()
        victoryLapsed = true
        hideVictoryCinematic()
        Theme.playPanelClose(resultPanel)
        vitals.Visible = true
        progress.Visible = true
        floorChip.Visible = true
    end

    -- The victory screen that waited for a boss.
    Farewell.shared.onOver(function(encounterId: string)
        local run = latestRun
        if run and run.encounterId == encounterId and run.phase == "Cleared" and clearedAt == math.huge then
            clearedAt = os.clock()
            rewardAnimStartedAt = if rewardAnimStartedAt then clearedAt else nil
            showVictoryCinematic(run.floor)
        end
    end)

    local function uncoverGate()
        endVictory()
        showReject(Theme.copy.gateOpen)
    end

    local function focusEntry()
        if not gui.Enabled or currentInputKind() ~= "gamepad" or (team and team.hasScreen()) then
            return
        end
        if entryShown == "Choose" and flame.Visible then
            GuiService.SelectedObject = flame
        elseif playButton.Visible then
            GuiService.SelectedObject = playButton
        elseif gear and not isPractising() then
            gear.focus()
        else
            GuiService.SelectedObject = nil
        end
    end

    local function setSanctuary()
        defeatScreen.hide()
        hideVictoryCinematic()
        actions.Visible = isPractising()
        enemyPanel.Visible = false
        Theme.hidePanelNow(reject)
        floorChip.Visible = true
        floorLabel.Text = if isInRoom("Lobby") then Theme.copy.lobby else Theme.floorChipText(nil)
        progress.Visible = true
        vitals.Visible = true
        clearEnemyBars()
        refreshSanctuaryChrome()
        focusEntry()
    end

    local function finishVictoryReturn()
        latestRun = nil
        stateRevisionAtClear = nil
        skipPendingRunId = nil
        victoryRecoveryAsked = false
        victoryRecoveryGotState = false
        victoryRecoveryGotRun = false
        victoryRecoveryRevisionAtAsk = nil
        victoryBaseline = nil
        rewardAnimStartedAt = nil
        levelUpLabel.Visible = false
        levelUpLabel.Text = ""
        hideVictoryCinematic()
        Theme.playPanelClose(resultPanel)
        setSanctuary()
        if currentInputKind() ~= "gamepad" then
            GuiService.SelectedObject = nil
        end
    end

    local function setCombat()
        defeatScreen.hide()
        hideVictoryCinematic()
        if not isWaveBreak() then
            closeShop()
        end
        actions.Visible = true
        enemyPanel.Visible = false
        floorChip.Visible = latestRun == nil or latestRun.floor >= 1
        progress.Visible = true
        vitals.Visible = true
        Theme.playPanelClose(resultPanel)
        refreshSanctuaryChrome()
    end

    local function isActiveCombat(): boolean
        return isPractising() or (latestRun ~= nil and (latestRun.phase == "Combat" or latestRun.phase == "Boss"))
    end

    local function sendAction(actionId: string, released: boolean?)
        local controls = combat
        if combatActionRemote == nil or controls == nil then
            showReject("Waiting.")
            return
        end
        if released then
            controls.release(actionId)
        else
            controls.press(actionId)
        end
    end

    -- CombatController owns the keys and says why a press could not work.
    local function onPressRefused(show: (reason: string) -> ())
        if combat ~= nil then
            combat.setOnRefused(function(_actionId: string, reason: string)
                show(reason)
            end)
        end
    end

    local function beginBlock()
        if isActiveCombat() and not isBlockHeld then
            isBlockHeld = true
            sendAction("Block", false)
        end
    end

    local function endBlock()
        if isBlockHeld then
            isBlockHeld = false
            blockTouchInput = nil
            sendAction("Block", true)
        end
    end

    local function scaleOf(part: GuiObject): UIScale
        local scale = part:FindFirstChild("HudSize")
        if scale and scale:IsA("UIScale") then
            return scale
        end
        local made = Instance.new("UIScale")
        made.Name = "HudSize"
        made.Parent = part
        return made
    end

    -- The size the player chose. Each part grows from its own corner, so it stays on the screen.
    local function dock(part: GuiObject, anchor: Vector2)
        local at, size = part.Position, part.Size
        part.AnchorPoint = anchor
        part.Position = UDim2.fromScale(at.X.Scale + size.X.Scale * anchor.X, at.Y.Scale + size.Y.Scale * anchor.Y)
        scaleOf(part).Scale = Settings.scale()
    end

    -- Short messages make room for the boss bar.
    local placeMessage = function() end
    enemyPanel:GetPropertyChangedSignal("Visible"):Connect(function()
        placeMessage()
    end)

    local function applyHudLayout()
        local view = gui.AbsoluteSize
        if view.X <= 1 or view.Y <= 1 then
            local camera = Workspace.CurrentCamera
            view = if camera ~= nil then camera.ViewportSize else Vector2.new(1280, 720)
        end
        local width = math.max(view.X, 1)
        local height = math.max(view.Y, 1)
        local layout = Theme.hudLayout(width, height)
        local function place(guiObject: GuiObject, rect: Theme.LayoutRect, anchor: Vector2?)
            guiObject.AnchorPoint = anchor or Vector2.new(0, 0)
            guiObject.Position = UDim2.fromScale(rect.x / width, rect.y / height)
            guiObject.Size = UDim2.fromScale(rect.w / width, rect.h / height)
        end
        place(vitals, layout.vitals)
        place(progress, layout.progress)
        local hud = SanctuaryLayout.progress(layout.progress.w, layout.progress.h)
        local function inProgress(widget: GuiObject, rect: Theme.LayoutRect)
            widget.AnchorPoint = Vector2.zero
            widget.Position = UDim2.fromOffset(rect.x, rect.y)
            widget.Size = UDim2.fromOffset(rect.w, rect.h)
        end
        inProgress(progressLabel, hud.level)
        inProgress(xpTrack, hud.xp)
        inProgress(shopPlus, hud.shop)
        goldBadge.Size = UDim2.fromOffset(hud.shop.x - 32, 18)
        goldBadge.Position = UDim2.fromOffset(30, 5)
        coinIcon.Position = UDim2.fromOffset(8, 5)
        place(floorChip, layout.floor, Vector2.new(0.5, 0))
        floorChip.AnchorPoint = Vector2.new(0, 0)
        local bossRows = Theme.bossRows(width, height)
        placeMessage = function()
            place(reject, if enemyPanel.Visible then bossRows.message else layout.reject)
        end
        placeMessage()
        place(enemyPanel, bossRows.boss)
        bossTrial.place(width, height)
        place(sanctuary, layout.sanctuary)
        entry.resize(layout.sanctuary.w, layout.sanctuary.h)
        place(shopPanel, layout.shop)
        local tabsTop = Theme.shopTabsTop(layout.shop.h)
        local bodyTop = Theme.shopBodyTop(layout.shop.h)
        shopTabs.Position = UDim2.fromOffset(12, tabsTop)
        shopBody.Position = UDim2.fromOffset(12, bodyTop)
        shopBody.Size = UDim2.new(1, -24, 1, -(bodyTop + 12))
        place(playButton, layout.menu)
        playButton.AnchorPoint = Vector2.new(0, 0)
        dock(progress, Vector2.new(1, 0))
        -- The bars and the two rows keep clear of each other. In the Sanctuary there are no rows, only the bars.
        local rows = Theme.fightRows(width, height, Settings.scale())
        for part, rect in { [actions] = rows.actions, [skillRow] = rows.skills } :: { [Frame]: Theme.LayoutRect } do
            part.AnchorPoint = Vector2.zero
            part.Position = UDim2.fromOffset(rect.x, rect.y)
            part.Size = UDim2.fromOffset(rect.w / rows.scale, rect.h / rows.scale)
            scaleOf(part).Scale = rows.scale
        end
        if actions.Visible then
            vitals.AnchorPoint = Vector2.zero
            vitals.Position = UDim2.fromOffset(rows.vitals.x, rows.vitals.y)
            scaleOf(vitals).Scale = Settings.scale()
        else
            dock(vitals, Vector2.new(0, 1))
        end
        if victoryCinematic then
            applyVictoryResultLayout(width, height)
        else
            place(resultPanel, layout.result)
            local resultMaxWidth, resultMaxHeight = Theme.resultPanelMaxSize()
            local resultW = math.min(layout.result.w, resultMaxWidth)
            local resultH = math.min(math.max(layout.result.h, Theme.resultPanelMinHeight()), resultMaxHeight)
            local chrome = Theme.resultChromeLayout(resultW, resultH)
            resultLabel.Position = UDim2.new(0, 16, 0, 10)
            resultLabel.Size = UDim2.new(1, -32, 0, 30)
            rewardXp.Position = UDim2.new(0, 20, 0, 46)
            rewardXp.Size = UDim2.new(1, -40, 0, 18)
            rewardGold.Position = UDim2.new(0, 20, 0, 66)
            rewardGold.Size = UDim2.new(1, -40, 0, 18)
            levelUpLabel.Position = UDim2.new(0, 20, 0, 86)
            levelUpLabel.Size = UDim2.new(1, -40, 0, 20)
            countdownTrack.Position = UDim2.fromOffset(chrome.countdown.x, chrome.countdown.y)
            countdownTrack.Size = UDim2.fromOffset(chrome.countdown.w, chrome.countdown.h)
            countdownText.Position = UDim2.fromOffset(chrome.countdownText.x, chrome.countdownText.y)
            countdownText.Size = UDim2.fromOffset(chrome.countdownText.w, chrome.countdownText.h)
            skipButton.Position = UDim2.fromOffset(chrome.skip.x, chrome.skip.y)
            skipButton.Size = UDim2.fromOffset(chrome.skip.w, chrome.skip.h)
        end
    end

    local function paintVitals(state: StateChanged, animate: boolean)
        healthLabel.Text = Theme.vitalReadout(state.health, state.maxHealth)
        manaLabel.Text = Theme.vitalReadout(state.mana, state.maxMana)
        Theme.setBarFill(healthFill, Theme.fillRatio(state.health, state.maxHealth), animate)
        Theme.setBarFill(manaFill, Theme.fillRatio(state.mana, state.maxMana), animate)
        local capped = UIState.isMaxLevel(state.level, state.xpToNextLevel)
        progressLabel.Text = Theme.copy.level .. " " .. UIState.formatNumber(state.level) .. (if capped then " · MAX" else "")
        xpTrack.Visible = not capped
        goldBadge.Text = UIState.formatNumber(state.gold)
        shopBalance.Text = UIState.formatNumber(state.gold)
        if not capped then
            xpLabel.Text = UIState.formatNumber(state.xp) .. "/" .. UIState.formatNumber(state.xpToNextLevel)
            Theme.setBarFill(xpFill, Theme.fillRatio(state.xp, state.xpToNextLevel), animate)
        end
    end

    local function clearShopCards()
        table.clear(shopOfferCards)
        for _, child in ipairs(shopCards:GetChildren()) do
            if child:IsA("GuiObject") and child.Name ~= "UIListLayout" then
                child:Destroy()
            end
        end
    end

    local function restyleShopCards()
        for offerId, card in pairs(shopOfferCards) do
            local selected = shopSelectedId == offerId
            local fill = Theme.color(if selected then "lifted" else "slate")
            if fill ~= nil then
                card.BackgroundColor3 = fill
            end
        end
    end

    local function selectShopOffer(offerId: string)
        shopDetail.CanvasPosition = Vector2.zero
        shopSelectedId = offerId
        restyleShopCards()
        paintShopDetail()
        if currentInputKind() == "gamepad" then
            local selectedCard = shopOfferCards[offerId]
            if selectedCard then
                GuiService.SelectedObject = selectedCard
            end
        end
    end

    paintShopDetail = function()
        local gold = if latestState ~= nil then latestState.gold else 0
        shopBalance.Text = UIState.formatNumber(gold)
        if shopTab == "BuyCoins" then
            local copy = Shop.buyCoinsCopy()
            shopDetailTitle.Text = copy.title
            shopDetailBody.Text = copy.body
            shopAction.Text = copy.action
            shopAction.Active = false
            shopStatus.Text = "Concept mockup. No real-money purchase is available."
            return
        end
        if shopTab == "Inventory" then
            local powerName = if latestState ~= nil and latestState.powerId ~= nil then latestState.powerId else "None"
            shopDetailTitle.Text = "Inventory"
            shopDetailBody.Text = "Bound power: "
                .. powerName
                .. "\nGold: "
                .. UIState.formatNumber(gold)
                .. "\nOwned gear appears here after a later shop contract."
            shopAction.Text = "Close"
            shopAction.Active = true
            shopStatus.Text = ""
            return
        end
        local offer = if shopSelectedId ~= nil then Shop.offerById(shopSelectedId) else nil
        if offer == nil then
            shopDetailTitle.Text = "Select an offer"
            shopDetailBody.Text = Shop.previewOnlyCopy()
            shopAction.Text = "Preview"
            shopAction.Active = false
            shopStatus.Text = Shop.previewOnlyCopy()
            return
        end
        shopDetailTitle.Text = offer.name
        shopDetailBody.Text = offer.detail
            .. "\n"
            .. Shop.contentsLine(offer)
            .. "\n"
            .. Shop.formatPrice(offer.priceGold)
        shopAction.Text = "Preview"
        shopAction.Active = true
        if gold < offer.priceGold then
            shopStatus.Text = Shop.insufficientCopy()
        else
            shopStatus.Text = Shop.previewOnlyCopy()
        end
    end

    local function renderShopTab()
        clearShopCards()
        shopDetail.CanvasPosition = Vector2.zero
        for _, button in pairs(shopTabButtons) do
            local color = Theme.color(if button.Name == shopTab then "ivory" else "muted")
            if color ~= nil then
                button.TextColor3 = color
            end
        end
        if shopTab == "BuyCoins" or shopTab == "Inventory" then
            shopSelectedId = nil
            paintShopDetail()
            return
        end
        local offers = Shop.offersForTab(shopTab)
        if shopSelectedId == nil and offers[1] ~= nil then
            shopSelectedId = offers[1].id
        end
        for order, offer in ipairs(offers) do
            local card = Instance.new("TextButton")
            card.Name = offer.id
            card.LayoutOrder = order
            card.Size = UDim2.new(1, 0, 0, 64)
            card.Text = ""
            card.AutoButtonColor = false
            Theme.styleButton(card, "lilac")
            Theme.bindHoverPress(card, "lifted", function()
                return if shopSelectedId == offer.id then "lifted" else "slate"
            end)
            card.Parent = shopCards
            shopOfferCards[offer.id] = card
            local nameLabel = createText(card, "Name", offer.name, 14, UDim2.fromOffset(10, 6))
            nameLabel.Size = UDim2.new(1, -20, 0, 18)
            Theme.styleLabel(nameLabel, 14, "ivory", true)
            local contents = createText(card, "Contents", Shop.contentsLine(offer), 12, UDim2.fromOffset(10, 26))
            contents.Size = UDim2.new(1, -20, 0, 16)
            Theme.styleLabel(contents, 12, "muted", false)
            contents.TextTruncate = Enum.TextTruncate.AtEnd
            fitText(nameLabel, 14)
            local price = createText(card, "Price", Shop.formatPrice(offer.priceGold), 12, UDim2.fromOffset(10, 42))
            price.Size = UDim2.new(1, -20, 0, 16)
            Theme.styleLabel(price, 12, "pearl", false)
            card.Activated:Connect(function()
                selectShopOffer(offer.id)
            end)
        end
        restyleShopCards()
        paintShopDetail()
    end

    closeShop = function()
        if not shopOpen then
            return
        end
        shopOpen = false
        if gear then
            gear.close()
        end
        Theme.playPanelClose(shopPanel)
        refreshSanctuaryChrome()
        if latestRun == nil then
            focusEntry()
        end
    end

    local function openShop()
        local between = mayShopBetween()
        if shopOpen or not UIState.mayOpenShop(player:GetAttribute("Room"), latestRun ~= nil, between or isWaveBreak()) then
            return
        end
        shopOpen = true
        if between and not victoryLapsed then
            endVictory()
        end
        if gear and gear.ready() then
            gear.open(latestState, closeShop)
            refreshSanctuaryChrome()
            return
        end
        shopStatus.Text = ""
        renderShopTab()
        Theme.playPanelOpen(shopPanel)
        refreshSanctuaryChrome()
        if currentInputKind() == "gamepad" then
            local firstTab = shopTabButtons[shopTab]
            if firstTab then
                GuiService.SelectedObject = firstTab
            end
        end
    end

    local function updateState(snapshot: any)
        if not UIState.isCurrent(streamRevisions, "state", snapshot) then
            return
        end
        if not UIState.isStateSnapshot(snapshot) then
            return
        end
        local state = snapshot :: StateChanged
        local previousState = latestState
        stateBeforeLatest = previousState
        local before = latestState
        latestState = state
        paintActions()
        if skillsOn() and before ~= nil and before.powerId == state.powerId and state.level > before.level then
            local last = Skills.nextUp(state.powerId, before.level)
            if last and state.level >= last.level then
                showReject(`New skill: {last.name}`)
            end
        end
        local badge = sanctuary:FindFirstChild("LockedBadge", true)
        if skillsOn() and badge and badge:IsA("TextLabel") then
            badge.Text = if state.level >= Skills.changeLevel then "Check power trials in the shop"
                else `Power trials start at level {Skills.changeLevel}`
        end
        paintVitals(state, previousState ~= nil)
        paintStun(state.isStunned)
        local powerChosen = state.powerId ~= nil
        -- The power of a Limitless run is picked in the arena and is no gift of the altar.
        if powerChosen and latestRun == nil and previousState ~= nil and previousState.powerId == nil then
            boundAt = os.clock()
        end
        if powerChosen and GuiService.SelectedObject == flame then
            GuiService.SelectedObject = nil
        end
        refreshSanctuaryChrome()
        vitals.Visible = latestRun == nil or latestRun.phase ~= "Defeat"

        if UIState.isVictoryRecoveryState(victoryRecoveryAsked, victoryRecoveryRevisionAtAsk, state.revision) then
            victoryRecoveryGotState = true
            victoryRecoveryStateAt = os.clock()
        end

        local activeRun = latestRun
        if activeRun ~= nil and activeRun.phase == "Cleared" then
            if victoryBaseline == nil then
                victoryBaseline = previousState or state
            end
            if
                UIState.isRewardSettlementSnapshot(previousState, state)
                or (
                    previousState ~= nil
                    and (
                        previousState.xp ~= state.xp
                        or previousState.gold ~= state.gold
                        or previousState.level ~= state.level
                    )
                )
            then
                local fromState = previousState or victoryBaseline or state
                rewardAnimFromXp = fromState.xp
                rewardAnimFromGold = fromState.gold
                rewardAnimFromLevel = fromState.level
                rewardAnimToXp = state.xp
                rewardAnimToGold = state.gold
                rewardAnimToLevel = state.level
                rewardAnimStartedAt = os.clock()
                levelUpLabel.Visible =
                    UIState.levelUpBannerVisible(false, fromState.level, state.level, levelUpLabel.Visible)
                if levelUpLabel.Visible then
                    levelUpLabel.Text = Theme.copy.levelUp .. "  ·  Level " .. UIState.formatNumber(state.level)
                end
            end
            if stateRevisionAtClear == nil then
                stateRevisionAtClear = UIState.adoptVictoryBaseline(nil, previousState, state)
            end
            if
                UIState.isVictoryReturnSnapshot(
                    activeRun.phase,
                    activeRun.returnsAt,
                    state,
                    previousState,
                    stateRevisionAtClear,
                    workspace:GetServerTimeNow(),
                    skipPendingRunId == activeRun.runId
                )
            then
                finishVictoryReturn()
            end
        end

        if latestRun ~= nil and (latestRun.phase == "Combat" or latestRun.phase == "Boss") then
            setCombat()
        end
    end

    local function updateRun(snapshot: any)
        if not UIState.isCurrent(streamRevisions, "run", snapshot) then
            return
        end
        if not UIState.isRunSnapshot(snapshot) then
            return
        end
        local run = snapshot :: RunChanged
        if victoryRecoveryAsked then
            victoryRecoveryGotRun = true
        end
        local previousRun = latestRun
        if run.phase == "Cleared" then
            if previousRun == nil or previousRun.phase ~= "Cleared" or previousRun.runId ~= run.runId then
                stateRevisionAtClear = if latestState ~= nil then latestState.revision else nil
                local baseline = UIState.clearedRewardBaseline(latestState, stateBeforeLatest)
                victoryBaseline = if baseline ~= nil then baseline :: StateChanged else latestState
                rewardAnimStartedAt = nil
                levelUpLabel.Visible = UIState.levelUpBannerVisible(true, nil, 1, levelUpLabel.Visible)
                levelUpLabel.Text = ""
                local rewarded = latestState
                local fromState = victoryBaseline
                if
                    rewarded ~= nil
                    and fromState ~= nil
                    and (
                        rewarded.xp ~= fromState.xp
                        or rewarded.gold ~= fromState.gold
                        or rewarded.level ~= fromState.level
                    )
                then
                    rewardAnimFromXp = fromState.xp
                    rewardAnimFromGold = fromState.gold
                    rewardAnimFromLevel = fromState.level
                    rewardAnimToXp = rewarded.xp
                    rewardAnimToGold = rewarded.gold
                    rewardAnimToLevel = rewarded.level
                    rewardAnimStartedAt = os.clock()
                    levelUpLabel.Visible = UIState.levelUpBannerVisible(false, fromState.level, rewarded.level, false)
                    if levelUpLabel.Visible then
                        levelUpLabel.Text = Theme.copy.levelUp .. "  ·  Level " .. UIState.formatNumber(rewarded.level)
                    end
                end
            end
        else
            stateRevisionAtClear = nil
            skipPendingRunId = nil
        end
        latestRun = run
        if not isActiveCombat() then
            endBlock()
        end
        floorLabel.Text = Theme.floorChipText(run.floor)
        -- Limitless has no floor and shows its wave there (UI/WavePanel).
        floorChip.Visible = (run.phase == "Combat" or run.phase == "Boss") and run.floor >= 1
        if run.phase == "Cleared" or run.phase == "Defeat" or run.phase == "Conquest" then
            if run.phase == "Cleared" then
                resultLabel.Text = Theme.copy.floorClear
            else
                resultLabel.Text = Theme.copy.conquest
            end
            local enteringResult = previousRun == nil
                or previousRun.phase ~= run.phase
                or previousRun.runId ~= run.runId
            if run.phase == "Defeat" then
                -- A defeat owns the whole screen and has no panel.
                hideVictoryCinematic()
                Theme.hidePanelNow(resultPanel)
                vitals.Visible = false
                progress.Visible = false
                if enteringResult then
                    -- A fallen player may still get up while the server keeps the run.
                    defeatScreen.show(player:GetAttribute("RunId") ~= run.runId)
                end
            elseif run.phase == "Cleared" then
                defeatScreen.hide()
                local wonIn = run.encounterId
                local isFarewell = wonIn ~= nil and Farewell.shared.plays({ phase = "Cleared", encounterId = wonIn, floor = run.floor })
                if enteringResult then
                    clearedAt = if isFarewell then math.huge else os.clock()
                    victoryLapsed = false
                    if isFarewell then
                        vitals.Visible, progress.Visible, floorChip.Visible = false, false, false
                    else
                        showVictoryCinematic(run.floor)
                    end
                    resultPanel.Visible = spoilsMayShow()
                    resultScale.Scale = Theme.panelRestScale()
                elseif not victoryLapsed and not isFarewell then
                    if not victoryScreen.isVisible() then
                        showVictoryCinematic(run.floor)
                    else
                        victoryCinematic = true
                        applyVictoryResultLayout(gui.AbsoluteSize.X, gui.AbsoluteSize.Y)
                    end
                    resultPanel.Visible = spoilsMayShow()
                end
            else
                -- EndingController asks its question over an empty screen.
                hideVictoryCinematic()
                defeatScreen.hide()
                Theme.hidePanelNow(resultPanel)
                vitals.Visible = false
                progress.Visible = false
            end
            local isVictory = run.phase == "Cleared"
            local hasReturnDeadline = isVictory and run.returnsAt ~= nil
            countdownTrack.Visible = hasReturnDeadline
            countdownText.Visible = isVictory
            skipButton.Visible = hasReturnDeadline
            skipButton.Active = hasReturnDeadline
            rewardXp.Visible = isVictory
            rewardGold.Visible = isVictory
            if isVictory then
                local state = latestState
                if state ~= nil then
                    rewardXp.Text = UIState.rewardProgress(state.level, state.xp, state.xpToNextLevel, false)
                    rewardGold.Text = "Gold  " .. UIState.formatNumber(state.gold)
                else
                    rewardXp.Text = Theme.copy.rewardsSettling
                    rewardGold.Text = ""
                end
            else
                rewardXp.Text = ""
                rewardGold.Text = ""
                levelUpLabel.Visible = false
            end
            if isVictory and run.returnsAt == nil then
                countdownText.Text = Theme.copy.waitingDeadline
            elseif not isVictory then
                countdownText.Text = ""
            end
            -- The same win can arrive again while the player is in the shop between floors.
            if enteringResult or not mayShopBetween() then
                closeShop()
            end
            refreshSanctuaryChrome()
            actions.Visible = false
            enemyPanel.Visible = false
            clearEnemyBars()
            if run.phase == "Defeat" then
                task.delay(2, function()
                    local currentRun = latestRun
                    if currentRun ~= nil and currentRun.runId == run.runId and currentRun.phase == run.phase then
                        if player:GetAttribute("RunId") == run.runId then
                            defeatScreen.hide()
                            return
                        end
                        latestRun = nil
                        hideVictoryCinematic()
                        Theme.playPanelClose(resultPanel)
                        setSanctuary()
                        if currentInputKind() ~= "gamepad" then
                            GuiService.SelectedObject = nil
                        end
                    end
                end)
            elseif hasReturnDeadline and UserInputService.GamepadEnabled then
                GuiService.SelectedObject = skipButton
            end
            return
        end

        countdownTrack.Visible = false
        countdownText.Visible = false
        skipButton.Visible = false
        skipButton.Active = false
        if GuiService.SelectedObject == skipButton then
            GuiService.SelectedObject = nil
        end

        setCombat()
        if gear and gear.ready() and (previousRun == nil or previousRun.floor ~= run.floor) then
            local dull = GearState.dullNote(Gear.keenness(player:GetAttribute("WornSword") :: any, run.floor))
            if dull then
                showReject(dull)
            end
        end
        if run.boss ~= nil then
            for _, enemy in run.enemies do
                if enemy.isBoss then
                    bossTrial.watch(findEnemyModel(enemy.enemyId))
                end
            end
            bossLabel.Text = bossTrial.title(Theme.enemyDisplayName(run.boss.name))
            bossValue.Text = UIState.formatNumber(run.boss.health) .. "/" .. UIState.formatNumber(run.boss.maxHealth)
            Theme.setBarFill(bossFill, Theme.fillRatio(run.boss.health, run.boss.maxHealth), true)
            bossLabel.Visible = true
        else
            bossLabel.Visible = false
        end
        local seenEnemyIds: { [string]: boolean } = {}
        for _, enemy in ipairs(run.enemies) do
            if seenEnemyIds[enemy.enemyId] then
                -- Ignore duplicate enemy IDs.
            else
                seenEnemyIds[enemy.enemyId] = true
                local existing = enemyBars[enemy.enemyId]
                if existing == nil then
                    attachEnemyBar(enemy)
                else
                    local track = existing:FindFirstChild("Track")
                    if track ~= nil then
                        local fill = track:FindFirstChild("Fill")
                        local value = track:FindFirstChild("Value")
                        if fill ~= nil and fill:IsA("Frame") then
                            Theme.setBarFill(fill, Theme.fillRatio(enemy.health, enemy.maxHealth), true)
                        end
                        if value ~= nil and value:IsA("TextLabel") then
                            value.Text = UIState.formatNumber(enemy.health)
                                .. "/"
                                .. UIState.formatNumber(enemy.maxHealth)
                        end
                    end
                end
            end
        end
        for enemyId, billboard in pairs(enemyBars) do
            if not seenEnemyIds[enemyId] then
                if billboard ~= nil then
                    billboard:Destroy()
                end
                enemyBars[enemyId] = nil
            end
        end
        refreshEnemyFallback()
    end

    function self.init()
        gui.Parent = player.PlayerGui
        applyHudLayout()
        gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(applyHudLayout)
        setSanctuary()
    end

    function self.start()
        local ascend = ReplicatedStorage:FindFirstChild("ASCEND")
        if ascend == nil then
            return
        end
        combatActionRemote = findAscendRemote("CombatAction")
        choosePowerRemote = findAscendRemote("ChoosePower")
        startRunRemote = findAscendRemote("StartRun")
        requestSnapshotRemote = findCanonicalNetworkRemote("RequestSnapshot")
        skipReturnRemote = findCanonicalNetworkRemote("SkipReturn")
        -- The answer after Floor 100 is in, and the player is back.
        player:GetAttributeChangedSignal("Endings"):Connect(function()
            if latestRun ~= nil and latestRun.phase == "Conquest" then
                finishVictoryReturn()
            end
        end)
        -- The server let go of a run that was lost.
        player:GetAttributeChangedSignal("RunId"):Connect(function()
            if player:GetAttribute("RunId") == nil and latestRun ~= nil and latestRun.phase == "Defeat" then
                finishVictoryReturn()
            end
        end)

        player:GetAttributeChangedSignal("WaveSkills"):Connect(paintActions)
        player:GetAttributeChangedSignal("Practice"):Connect(function()
            if latestRun ~= nil then
                return
            end
            actions.Visible = isPractising()
            -- A chosen button would take the first press of a controller.
            if currentInputKind() == "gamepad" then
                GuiService.SelectedObject = if not isPractising() and playButton.Visible then playButton else nil
            end
        end)
        player:GetAttributeChangedSignal("Room"):Connect(function()
            if player:GetAttribute("Room") == "Lobby" then
                latestRun = nil
                floorChip.Visible = false
                hideVictoryCinematic()
                defeatScreen.hide()
                closeShop()
                setSanctuary()
            elseif latestRun == nil then
                closeShop()
                setSanctuary()
            end
        end)

        local network = ascend:FindFirstChild("Network")
        local receiveConnections: { [string]: boolean } = {}
        local function refreshSendRemotes(parent: Instance, fromNetwork: boolean)
            if parent:IsA("RemoteEvent") then
                if parent.Name == "CombatAction" then
                    combatActionRemote = parent
                end
                if parent.Name == "ChoosePower" then
                    choosePowerRemote = parent
                end
                if parent.Name == "StartRun" then
                    startRunRemote = parent
                end
                if fromNetwork and parent.Name == "RequestSnapshot" then
                    requestSnapshotRemote = parent
                end
                if fromNetwork and parent.Name == "SkipReturn" then
                    skipReturnRemote = parent
                end
            end
        end
        local function connectReceiveRemote(parent: Instance)
            if not parent:IsA("RemoteEvent") or receiveConnections[parent.Name] then
                return
            end
            receiveConnections[parent.Name] = true
            if parent.Name == "StateChanged" then
                parent.OnClientEvent:Connect(function(snapshot: any)
                    updateState(snapshot)
                    local accepted = latestState
                    if accepted and accepted == snapshot
                        and levelPulse.observe(accepted.revision, accepted.level, progress.Visible) then
                        showLevelCue()
                    end
                end)
            elseif parent.Name == "RunChanged" then
                parent.OnClientEvent:Connect(updateRun)
            elseif parent.Name == "ActionRejected" then
                parent.OnClientEvent:Connect(function(snapshot: any)
                    if not UIState.isRejectSnapshot(snapshot) then
                        showReject("Action failed.")
                        return
                    end
                    -- CombatController tries these again by itself.
                    if snapshot.reason == "Cooldown" or snapshot.reason == "Conflict" then
                        return
                    end
                    local copy = UIState.actionRejectCopy(snapshot.reason)
                    showReject(copy)
                end)
            elseif parent.Name == "RequestRejected" then
                parent.OnClientEvent:Connect(function(snapshot: any)
                    if not UIState.isRejectSnapshot(snapshot) then
                        showReject("Request failed.")
                        return
                    end
                    if UIState.isSkipRequestRejected(snapshot) then
                        skipPendingRunId = nil
                    end
                    local currentPowerId = if latestState ~= nil then latestState.powerId else nil
                    local copy: string
                    if snapshot.request == "StartRun" then
                        copy = UIState.startRunRejectCopy(snapshot.reason, currentPowerId)
                    else
                        copy = UIState.requestRejectCopy(snapshot.reason)
                    end
                    showReject(copy)
                end)
            end
        end
        local function refreshRemote(parent: Instance, fromNetwork: boolean)
            refreshSendRemotes(parent, fromNetwork)
            connectReceiveRemote(parent)
        end
        ascend.ChildAdded:Connect(function(child)
            refreshRemote(child, false)
        end)
        local networkConnection: RBXScriptConnection? = nil
        local function watchNetwork(folder: Instance)
            if folder.Name ~= "Network" or not folder:IsA("Folder") then
                return
            end
            network = folder
            if networkConnection ~= nil then
                networkConnection:Disconnect()
            end
            networkConnection = network.ChildAdded:Connect(function(child)
                refreshRemote(child, true)
            end)
            for _, child in ipairs(network:GetChildren()) do
                refreshRemote(child, true)
            end
        end
        ascend.ChildAdded:Connect(watchNetwork)
        if network ~= nil then
            watchNetwork(network)
        end
        for _, child in ipairs(ascend:GetChildren()) do
            refreshRemote(child, false)
        end
        if network ~= nil then
            for _, child in ipairs(network:GetChildren()) do
                refreshRemote(child, true)
            end
        end

        local lastEntry = -math.huge
        local function mayPress(): boolean
            if not gui.Enabled or shopOpen or latestRun ~= nil or (gear ~= nil and gear.inSettings()) or os.clock() - lastEntry < 0.25 then
                return false
            end
            lastEntry = os.clock()
            return true
        end
        local function choosePower()
            if entryShown ~= "Choose" or not mayPress() then
                return
            elseif choosePowerRemote then
                choosePowerRemote:FireServer({ powerId = "Flame" })
            else
                showReject("Waiting.")
            end
        end
        local function play()
            if latestState == nil or isInRoom("Sanctuary") or (latestState.powerId == nil and not isInRoom("Lobby")) or not mayPress() or (team and team.pick()) then
                return
            elseif startRunRemote then
                startRunRemote:FireServer({ modeId = "Solo" })
            else
                showReject("Waiting.")
            end
        end
        flame.Activated:Connect(choosePower)
        playButton.Activated:Connect(play)
        UserInputService.InputBegan:Connect(function(input, processed)
            if processed or UserInputService:GetFocusedTextBox() then return end
            if input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.KeypadEnter then
                if entryShown == "Choose" then
                    choosePower()
                else
                    play()
                end
            elseif input.KeyCode.Name == GearLayout.KEY and Settings.actionOf(GearLayout.KEY) == nil
                and gui.Enabled and gear and gear.ready() and not gear.inSettings() then
                if shopOpen then
                    closeShop()
                else
                    openShop()
                end
            end
        end)
        shopPlus.Activated:Connect(function()
            openShop()
        end)
        if gear then
            gear.onPress(openShop)
        end
        if team then
            team.onShop(openShop)
        end
        shopClose.Activated:Connect(function()
            closeShop()
        end)
        shopAction.Activated:Connect(function()
            if shopTab == "Inventory" then
                closeShop()
                return
            end
            if shopTab == "BuyCoins" then
                shopStatus.Text = "Concept mockup. No real-money purchase is available."
                return
            end
            shopStatus.Text = Shop.previewOnlyCopy()
        end)
        for tabId, tabButton in pairs(shopTabButtons) do
            tabButton.Activated:Connect(function()
                if Shop.isKnownTab(tabId) then
                    shopTab = tabId
                    shopSelectedId = nil
                    renderShopTab()
                    Theme.playTabSwap(shopBody)
                end
            end)
        end
        skipButton.Activated:Connect(function()
            local run = latestRun
            if run == nil or run.phase ~= "Cleared" or run.returnsAt == nil then
                return
            end
            local remaining = UIState.victoryCountdownRemaining(run.returnsAt, workspace:GetServerTimeNow())
            if remaining == nil or remaining <= 0 then
                return
            end
            if skipReturnRemote == nil then
                showReject("Waiting for return control.")
                return
            end
            local now = os.clock()
            if now - lastSkipSentAt < 0.25 then
                return
            end
            lastSkipSentAt = now
            skipReturnRemote:FireServer({ runId = run.runId })
            skipPendingRunId = run.runId
            countdownText.Text = Theme.copy.returning
            countdownTrack.Visible = false
            skipButton.Visible = false
            if GuiService.SelectedObject == skipButton then
                GuiService.SelectedObject = nil
            end
        end)
        for actionId, button in pairs(actionButtons) do
            if actionId == "Block" then
                button.InputBegan:Connect(function(input: InputObject)
                    if
                        input.UserInputType == Enum.UserInputType.MouseButton1
                        or input.UserInputType == Enum.UserInputType.Touch
                        or input.KeyCode == Enum.KeyCode.ButtonL1
                    then
                        -- A second finger must not take ownership of a held block.
                        if isBlockHeld or not isActiveCombat() then
                            return
                        end
                        if input.UserInputType == Enum.UserInputType.Touch then
                            blockTouchInput = input
                        end
                        beginBlock()
                    end
                end)
                button.InputEnded:Connect(function(input: InputObject)
                    if
                        input.UserInputType == Enum.UserInputType.MouseButton1
                        or input.UserInputType == Enum.UserInputType.Touch
                        or input.KeyCode == Enum.KeyCode.ButtonL1
                    then
                        local heldTouch = blockTouchInput
                        if
                            input.UserInputType == Enum.UserInputType.Touch
                            and heldTouch ~= nil
                            and input ~= (heldTouch :: InputObject)
                        then
                            return
                        end
                        endBlock()
                    end
                end)
            else
                button.Activated:Connect(function()
                    if isActiveCombat() then
                        sendAction(actionId)
                    end
                end)
            end
        end

        onPressRefused(function(reason: string)
            local copy = UIState.actionRejectCopy(reason)
            showReject(copy)
        end)
        UserInputService.InputEnded:Connect(function(input: InputObject)
            local heldTouch = blockTouchInput
            local releasedHeldTouch = false
            if heldTouch ~= nil and input.UserInputType == Enum.UserInputType.Touch then
                local touch = heldTouch :: InputObject
                releasedHeldTouch = input == touch
            end
            if input.KeyCode.Name == Settings.keyOf("Block") or input.KeyCode == Enum.KeyCode.ButtonL1 or releasedHeldTouch then
                endBlock()
            end
        end)
        UserInputService.WindowFocusReleased:Connect(endBlock)
        refreshKeybinds()
        Settings.onChanged(function()
            for _, actionId in Settings.ORDER do
                Theme.keybinds[actionId] = Settings.label(Settings.keyOf(actionId) or "")
            end
            refreshKeybinds()
            applyHudLayout()
            paintActions()
        end)
        actions:GetPropertyChangedSignal("Visible"):Connect(function()
            skillRow.Visible = actions.Visible
            applyHudLayout()
        end)
        UserInputService.LastInputTypeChanged:Connect(function()
            refreshKeybinds()
            paintActions()
            if gear and gear.inSettings() then
                gear.focus()
            elseif shopOpen and gear and gear.ready() then
                gear.focus()
            elseif latestRun == nil and currentInputKind() == "gamepad" then
                if shopOpen then
                    GuiService.SelectedObject = shopClose
                else
                    focusEntry()
                end
            end
        end)

        task.spawn(function()
            while gui.Parent ~= nil do
                if entryShown == "Bound" then
                    refreshSanctuaryChrome()
                end
                local serverTime = workspace:GetServerTimeNow()
                local state = latestState
                if state ~= nil then
                    local cooldownEndsAt = state.cooldownEndsAt
                    for actionId, button in pairs(actionButtons) do
                        local remaining = UIState.cooldownRemaining(serverTime, cooldownEndsAt, actionId)
                        if button.Visible then
                            showAction(actionId, state.powerId, remaining > 0, state.isStunned)
                        end
                        local sweep = actionSweeps[actionId]
                        local cooldownLabel = actionCooldownLabels[actionId]
                        local glyph = button:FindFirstChild("Icon")
                        if remaining > 0 then
                            local storedPeak = cooldownPeaks[actionId]
                            local peak = if storedPeak == nil or remaining > storedPeak then remaining else storedPeak
                            cooldownPeaks[actionId] = peak
                            if cooldownLabel ~= nil then
                                cooldownLabel.Text = string.format("%.1f", remaining)
                            end
                            if glyph ~= nil and glyph:IsA("GuiObject") then
                                Theme.setActionIconFade(glyph, if state.isStunned then 0.5 else 0.42)
                            end
                            if sweep ~= nil then
                                sweep.Visible = true
                                sweep.Size = UDim2.new(1, 0, Theme.cooldownSweep(remaining, peak), 0)
                            end
                            local radial = button:FindFirstChild("CooldownRadial")
                            if radial ~= nil and radial:IsA("Frame") then
                                radial.Visible = true
                                local shade = Theme.cooldownSweep(remaining, peak)
                                radial.BackgroundTransparency = 0.18 + (1 - shade) * 0.5
                            end
                            button.AutoButtonColor = false
                        else
                            cooldownPeaks[actionId] = nil
                            if cooldownLabel ~= nil then
                                cooldownLabel.Text = lockedTill[actionId] or ""
                            end
                            if glyph ~= nil and glyph:IsA("GuiObject") then
                                Theme.setActionIconFade(glyph, if state.isStunned then 0.5 else 0)
                            end
                            if sweep ~= nil then
                                sweep.Visible = false
                                sweep.Size = UDim2.fromScale(1, 0)
                            end
                            local radial = button:FindFirstChild("CooldownRadial")
                            if radial ~= nil and radial:IsA("Frame") then
                                radial.Visible = false
                            end
                            button.AutoButtonColor = false
                        end
                    end
                end
                local run = latestRun
                if run ~= nil and (run.phase == "Combat" or run.phase == "Boss") then
                    for _, enemy in ipairs(run.enemies) do
                        local billboard = enemyBars[enemy.enemyId]
                        if billboard == nil then
                            attachEnemyBar(enemy)
                        else
                            local track = billboard:FindFirstChild("Track")
                            if track ~= nil then
                                local fill = track:FindFirstChild("Fill")
                                local value = track:FindFirstChild("Value")
                                if fill ~= nil and fill:IsA("Frame") then
                                    Theme.setBarFill(fill, Theme.fillRatio(enemy.health, enemy.maxHealth), true)
                                end
                                if value ~= nil and value:IsA("TextLabel") then
                                    value.Text = UIState.formatNumber(enemy.health)
                                        .. "/"
                                        .. UIState.formatNumber(enemy.maxHealth)
                                end
                            end
                        end
                    end
                    refreshEnemyFallback()
                end
                if run ~= nil and run.phase == "Cleared" then
                    if not victoryLapsed and not resultPanel.Visible and spoilsMayShow() then
                        resultPanel.Visible = true
                        refreshSanctuaryChrome()
                    end
                    local remaining = UIState.victoryCountdownRemaining(run.returnsAt, serverTime)
                    if skipPendingRunId == run.runId then
                        countdownTrack.Visible = false
                        skipButton.Visible = false
                        countdownText.Visible = true
                        countdownText.Text = Theme.copy.returning
                    elseif remaining == nil then
                        countdownTrack.Visible = false
                        skipButton.Visible = false
                        countdownText.Visible = true
                        countdownText.Text = Theme.copy.waitingDeadline
                        if GuiService.SelectedObject == skipButton then
                            GuiService.SelectedObject = nil
                        end
                    elseif remaining > 0 then
                        countdownTrack.Visible = true
                        skipButton.Visible = true
                        skipButton.Active = true
                        countdownText.Visible = true
                        countdownText.Text = "Returning in " .. string.format("%.1f", remaining) .. "s"
                        countdownFill.Size = UDim2.new(remaining / 5, 0, 1, 0)
                    else
                        countdownFill.Size = UDim2.new(0, 0, 1, 0)
                        countdownText.Text = Theme.copy.returning
                        skipButton.Active = false
                        skipButton.Visible = false
                        if GuiService.SelectedObject == skipButton then
                            GuiService.SelectedObject = nil
                        end
                    end
                    local animStart = rewardAnimStartedAt
                    if animStart ~= nil then
                        local elapsed = os.clock() - animStart
                        local shownGold = Theme.countUpValue(rewardAnimFromGold, rewardAnimToGold, elapsed, 0.8)
                        rewardGold.Text = "Gold  " .. UIState.formatNumber(shownGold)
                        local xpNow = latestState
                        if xpNow ~= nil then
                            local leveledUp = rewardAnimToLevel > rewardAnimFromLevel
                            local shownXp = if leveledUp then xpNow.xp
                                else Theme.countUpValue(rewardAnimFromXp, rewardAnimToXp, elapsed, 0.8)
                            rewardXp.Text = UIState.rewardProgress(xpNow.level, shownXp, xpNow.xpToNextLevel, leveledUp)
                        end
                        if elapsed >= 0.35 then
                            levelUpLabel.Visible = UIState.levelUpBannerVisible(
                                false,
                                rewardAnimFromLevel,
                                rewardAnimToLevel,
                                levelUpLabel.Visible
                            )
                            if levelUpLabel.Visible then
                                levelUpLabel.Text = Theme.copy.levelUp
                                    .. "  ·  Level "
                                    .. UIState.formatNumber(rewardAnimToLevel)
                                Theme.playPulse(levelUpLabel)
                            end
                        end
                        if elapsed >= 0.8 then
                            rewardAnimStartedAt = nil
                        end
                    else
                        local settled = latestState
                        if settled ~= nil then
                            rewardXp.Text = UIState.rewardProgress(settled.level, settled.xp, settled.xpToNextLevel, false)
                            rewardGold.Text = "Gold  " .. UIState.formatNumber(settled.gold)
                        end
                    end
                    if
                        not victoryLapsed
                        and UIState.victoryScreenLapsed(run.returnsAt, os.clock() - clearedAt)
                    then
                        uncoverGate()
                    end
                    local currentState = latestState
                    if
                        currentState ~= nil
                        and UIState.isVictoryReturnSnapshot(
                            run.phase,
                            run.returnsAt,
                            currentState,
                            stateBeforeLatest,
                            stateRevisionAtClear,
                            serverTime,
                            skipPendingRunId == run.runId
                        )
                    then
                        finishVictoryReturn()
                    elseif
                        UIState.victoryRecoveryReturned(
                            victoryRecoveryAsked,
                            victoryRecoveryGotState,
                            victoryRecoveryGotRun,
                            os.clock() - victoryRecoveryStateAt
                        )
                    then
                        finishVictoryReturn()
                    elseif
                        UIState.shouldRequestVictorySnapshot(
                            run.phase,
                            run.returnsAt,
                            serverTime,
                            skipPendingRunId == run.runId,
                            requestSnapshotRemote ~= nil
                        )
                    then
                        local snapshotRemote = requestSnapshotRemote
                        local nowClock = os.clock()
                        if
                            snapshotRemote ~= nil and UIState.canSendSnapshotRequest(nowClock, lastSnapshotRequestAt)
                        then
                            lastSnapshotRequestAt = nowClock
                            victoryRecoveryAsked = true
                            victoryRecoveryGotState = false
                            victoryRecoveryGotRun = false
                            local stateAtAsk = latestState
                            victoryRecoveryRevisionAtAsk = if stateAtAsk ~= nil then stateAtAsk.revision else nil
                            snapshotRemote:FireServer({ version = 1 })
                        end
                    end
                end
                task.wait(0.1)
            end
        end)

        task.spawn(function()
            local startedAt = os.clock()
            local attempts = 0
            while
                UIState.shouldKeepInitialSnapshotRetry(
                    latestState ~= nil,
                    gui.Parent ~= nil,
                    os.clock() - startedAt,
                    attempts
                )
            do
                local elapsed = os.clock() - startedAt
                if elapsed < UIState.initialSnapshotDelay() then
                    task.wait(UIState.initialSnapshotDelay() - elapsed)
                else
                    local snapshotRemote = requestSnapshotRemote
                    local nowClock = os.clock()
                    if
                        snapshotRemote ~= nil
                        and UIState.shouldRequestInitialSnapshot(
                            latestState ~= nil,
                            elapsed,
                            nowClock,
                            lastSnapshotRequestAt,
                            true,
                            attempts
                        )
                    then
                        lastSnapshotRequestAt = nowClock
                        attempts += 1
                        snapshotRemote:FireServer({ version = 1 })
                    end
                    task.wait(0.25)
                end
            end
        end)
    end

    return table.freeze(self)
end

return table.freeze(Slice0UI)
