--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local UIState = require(script.Parent.Parent.UI.Slice0UIState)
local Theme = require(script.Parent.Parent.UI.Slice0UITheme)
local DefeatScreen = require(script.Parent.Parent.UI.DefeatScreen)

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
    cooldownEndsAt: {[string]: number},
    isDodging: boolean,
    isParrying: boolean,
    isBlocking: boolean,
    isStunned: boolean,
    activeStatuses: {string},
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
    enemies: {EnemySnapshot},
    boss: {name: string, health: number, maxHealth: number}? ,
}

local function createText(parent: Instance, name: string, text: string, size: number, position: UDim2?, anchor: Vector2?)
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

local function createBar(parent: Instance, name: string, fillName: string, yScale: number, fillColor: string, deepColor: string): (Frame, Frame, TextLabel)
    local track = Instance.new("Frame")
    track.Name = name
    track.Position = UDim2.new(0.04, 0, yScale, 0)
    track.Size = UDim2.new(0.92, 0, 0.28, 0)
    track.BackgroundColor3 = Theme.color("obsidian") or Color3.fromRGB(12, 10, 14)
    track.BorderSizePixel = 0
    track.Parent = parent
    Theme.applyCorner(track, 6)
    Theme.applyStroke(track, "locked", 1)
    local fill = Instance.new("Frame")
    fill.Name = fillName
    fill.Size = UDim2.fromScale(1, 1)
    fill.BackgroundColor3 = Theme.color(fillColor) or Color3.fromRGB(176, 48, 52)
    fill.BorderSizePixel = 0
    fill.Parent = track
    Theme.applyCorner(fill, 6)
    Theme.applyVerticalGradient(fill, fillColor, deepColor)
    local overlay = createText(track, name .. "Value", "", 12)
    overlay.TextXAlignment = Enum.TextXAlignment.Center
    overlay.ZIndex = 2
    return track, fill, overlay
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
export type CombatInput = {
    press: (actionId: string) -> (),
    release: (actionId: string) -> (),
    setOnRefused: (callback: (actionId: string, reason: string) -> ()) -> (),
}

function Slice0UI.new(combat: CombatInput?): Controller
    local self: any = {}
    local player = Players.LocalPlayer
    local streamRevisions: {[string]: number} = {}
    local latestState: StateChanged? = nil
    local latestRun: RunChanged? = nil
    local enemyBars: {[string]: BillboardGui?} = {}
    local flameSelected = false
    local actionButtons: {[string]: TextButton} = {}
    local actionKeyLabels: {[string]: TextLabel} = {}
    local actionSweeps: {[string]: Frame?} = {}
    local actionCooldownLabels: {[string]: TextLabel?} = {}
    local cooldownPeaks: {[string]: number?} = {}

    local gui = Instance.new("ScreenGui")
    gui.Name = "ASCENDSlice0"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = false
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    local defeatScreen = DefeatScreen.new()

    local vitals = createPanel(gui, "Vitals", UDim2.fromScale(0.28, 0.14), UDim2.fromScale(0.02, 0.16))
    local vitalsConstraint = Instance.new("UISizeConstraint")
    vitalsConstraint.MaxSize = Vector2.new(260, 64)
    vitalsConstraint.MinSize = Vector2.new(160, 44)
    vitalsConstraint.Parent = vitals
    local _, healthFill, healthLabel = createBar(vitals, "HealthBar", "HealthFill", 0.12, "crimson", "crimsonDeep")
    local _, manaFill, manaLabel = createBar(vitals, "ManaBar", "ManaFill", 0.56, "sapphire", "sapphireDeep")

    local runPanel = createPanel(gui, "Run", UDim2.fromScale(0.22, 0.05), UDim2.fromScale(0.5, 0.02), Vector2.new(0.5, 0))
    local runConstraint = Instance.new("UISizeConstraint")
    runConstraint.MaxSize = Vector2.new(220, 40)
    runConstraint.Parent = runPanel
    local runLabel = createText(runPanel, "RunLabel", Theme.copy.sanctuary, 16)
    runLabel.Position = UDim2.fromScale(0.06, 0.18)
    runLabel.Size = UDim2.fromScale(0.88, 0.64)
    runLabel.TextXAlignment = Enum.TextXAlignment.Center
    Theme.styleLabel(runLabel, 16, "gold", true)

    local enemyPanel = createPanel(gui, "Enemies", UDim2.fromScale(0.26, 0.16), UDim2.fromScale(0.98, 0.02), Vector2.new(1, 0))
    enemyPanel.Visible = false
    local enemyConstraint = Instance.new("UISizeConstraint")
    enemyConstraint.MaxSize = Vector2.new(260, 240)
    enemyConstraint.Parent = enemyPanel
    enemyPanel.AutomaticSize = Enum.AutomaticSize.Y
    local enemyPad = Instance.new("UIPadding")
    enemyPad.PaddingTop = UDim.new(0, 8)
    enemyPad.PaddingBottom = UDim.new(0, 8)
    enemyPad.PaddingLeft = UDim.new(0, 10)
    enemyPad.PaddingRight = UDim.new(0, 10)
    enemyPad.Parent = enemyPanel
    local enemyStack = Instance.new("UIListLayout")
    enemyStack.Padding = UDim.new(0, 4)
    enemyStack.SortOrder = Enum.SortOrder.LayoutOrder
    enemyStack.Parent = enemyPanel
    local enemiesTitle = createText(enemyPanel, "Title", Theme.foeTitle(0), 14)
    enemiesTitle.Size = UDim2.new(1, 0, 0, 18)
    enemiesTitle.LayoutOrder = 1
    Theme.styleLabel(enemiesTitle, 14, "gold", true)
    enemiesTitle.Visible = false
    local bossLabel = createText(enemyPanel, "Boss", "", 13)
    bossLabel.Size = UDim2.new(1, 0, 0, 16)
    bossLabel.AutomaticSize = Enum.AutomaticSize.Y
    bossLabel.TextWrapped = true
    bossLabel.LayoutOrder = 2
    Theme.styleLabel(bossLabel, 13, "gold", false)
    bossLabel.Visible = false

    local sanctuary = createPanel(gui, "Sanctuary", UDim2.fromScale(0.86, 0.58), UDim2.fromScale(0.5, 0.58), Vector2.new(0.5, 0.5))
    sanctuary.Visible = false
    local sanctuaryConstraint = Instance.new("UISizeConstraint")
    sanctuaryConstraint.MaxSize = Vector2.new(640, 380)
    sanctuaryConstraint.MinSize = Vector2.new(260, 180)
    sanctuaryConstraint.Parent = sanctuary
    local sanctuaryScale = Instance.new("UIScale")
    sanctuaryScale.Parent = sanctuary
    local sanctuaryTitle = createText(sanctuary, "Title", Theme.copy.chooseFlame, 22, UDim2.fromScale(0.04, 0.04))
    sanctuaryTitle.Size = UDim2.new(1, -64, 0, 28)
    sanctuaryTitle.Position = UDim2.fromOffset(8, 8)
    local sanctuaryClose = Instance.new("TextButton")
    sanctuaryClose.Name = "Close"
    sanctuaryClose.AnchorPoint = Vector2.new(1, 0)
    sanctuaryClose.Position = UDim2.new(1, -8, 0, 8)
    sanctuaryClose.Size = UDim2.fromOffset(48, 48)
    sanctuaryClose.Text = "X"
    sanctuaryClose.Visible = false
    sanctuaryClose.Selectable = true
    sanctuaryClose.ZIndex = 5
    Theme.styleButton(sanctuaryClose, "gold")
    Theme.bindHoverPress(sanctuaryClose, "panelRaised", "slate")
    sanctuaryClose.Parent = sanctuary
    local sanctuaryCloseConstraint = Instance.new("UISizeConstraint")
    sanctuaryCloseConstraint.MinSize = Vector2.new(48, 48)
    sanctuaryCloseConstraint.Parent = sanctuaryClose
    sanctuaryTitle.TextXAlignment = Enum.TextXAlignment.Center
    Theme.styleLabel(sanctuaryTitle, 22, "gold", true)
    local progressLabel = createText(sanctuary, "Progress", "Level --", 13, UDim2.new(0.04, 0, 0, Theme.sanctuaryStatsTop()))
    progressLabel.Size = UDim2.new(0.44, 0, 0, Theme.sanctuaryStatsHeight())
    local goldBadge = createText(sanctuary, "GoldBadge", "Gold --", 13, UDim2.new(0.52, 0, 0, Theme.sanctuaryStatsTop()))
    goldBadge.Size = UDim2.new(0.44, 0, 0, Theme.sanctuaryStatsHeight())
    goldBadge.TextXAlignment = Enum.TextXAlignment.Right
    Theme.styleLabel(goldBadge, 13, "gold", false)
    local xpTrack, xpFill, xpLabel = createBar(sanctuary, "XPBar", "XPFill", 0.22, "xp", "gold")
    xpTrack.Position = UDim2.new(0.04, 0, 0, 80)
    xpTrack.Size = UDim2.new(0.92, 0, 0, 16)
    local cardRow = Instance.new("Frame")
    cardRow.Name = "PowerCards"
    cardRow.BackgroundTransparency = 1
    cardRow.Position = UDim2.new(0.04, 0, 0, 102)
    cardRow.Size = UDim2.new(0.92, 0, 1, -158)
    cardRow.Parent = sanctuary
    local cardLayout = Instance.new("UIListLayout")
    cardLayout.FillDirection = Enum.FillDirection.Horizontal
    cardLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    cardLayout.Padding = UDim.new(0, 10)
    cardLayout.SortOrder = Enum.SortOrder.LayoutOrder
    cardLayout.Parent = cardRow

    local function createPowerCard(name: string, title: string, body: string, glyph: string, order: number, locked: boolean): TextButton
        local card = Instance.new("TextButton")
        card.Name = name
        card.Size = UDim2.new(if locked then 0.26 else 0.40, 0, if locked then 0.86 else 1, 0)
        card.LayoutOrder = order
        card.Text = ""
        card.AutoButtonColor = false
        Theme.styleButton(card, if locked then "locked" else "gold")
        card.Parent = cardRow
        local emblem = Instance.new("Frame")
        emblem.Name = "Emblem"
        emblem.BackgroundColor3 = Theme.color("obsidian") or Color3.fromRGB(12, 10, 14)
        emblem.BackgroundTransparency = 0.2
        emblem.BorderSizePixel = 0
        emblem.Position = UDim2.fromScale(0.28, 0.06)
        emblem.Size = UDim2.fromScale(0.44, 0.34)
        emblem.Parent = card
        Theme.applyCorner(emblem, 8)
        Theme.applyStroke(emblem, if locked then "locked" else "gold", 1.2)
        local icon = createText(emblem, "Icon", glyph, if locked then 22 else 28)
        icon.Size = UDim2.fromScale(1, 1)
        icon.TextXAlignment = Enum.TextXAlignment.Center
        Theme.styleLabel(icon, if locked then 22 else 28, if locked then "muted" else "ember", true)
        local titleLabel = createText(card, "Title", title, 18, UDim2.fromScale(0.06, 0.42))
        titleLabel.Size = UDim2.fromScale(0.88, 0.14)
        titleLabel.TextXAlignment = Enum.TextXAlignment.Center
        Theme.styleLabel(titleLabel, 18, if locked then "muted" else "ivory", true)
        local bodyLabel = createText(card, "Body", body, 13, UDim2.fromScale(0.08, 0.56))
        bodyLabel.Size = UDim2.fromScale(0.84, 0.22)
        bodyLabel.TextWrapped = true
        bodyLabel.TextXAlignment = Enum.TextXAlignment.Center
        Theme.styleLabel(bodyLabel, 13, "muted", false)
        if locked then
            local badge = createText(card, "LockedBadge", Theme.copy.locked, 12, UDim2.fromScale(0.08, 0.80))
            badge.Size = UDim2.fromScale(0.84, 0.14)
            badge.TextXAlignment = Enum.TextXAlignment.Center
            Theme.styleLabel(badge, 12, "gold", false)
            card.Active = false
            card.Selectable = false
        else
            local badge = createText(card, "StarterBadge", Theme.copy.starter, 12, UDim2.fromScale(0.08, 0.80))
            badge.Size = UDim2.fromScale(0.84, 0.14)
            badge.TextXAlignment = Enum.TextXAlignment.Center
            Theme.styleLabel(badge, 12, "gold", false)
            Theme.bindHoverPress(card, "panelRaised", function()
                return if flameSelected then "panelRaised" else "slate"
            end)
        end
        return card
    end

    local flame = createPowerCard("Flame", Theme.copy.flameTitle, Theme.copy.flameBody, Theme.powerGlyphs.Flame, 1, false)
    createPowerCard("Lightning", Theme.copy.lightningTitle, Theme.copy.lightningBody, Theme.powerGlyphs.Lightning, 2, true)
    createPowerCard("Frost", Theme.copy.frostTitle, Theme.copy.frostBody, Theme.powerGlyphs.Frost, 3, true)
    flame.Selectable = true

    local gate = Instance.new("TextButton")
    gate.Name = "EnterTower"
    gate.Size = UDim2.new(0.92, 0, 0, 48)
    gate.Position = UDim2.new(0.04, 0, 1, -52)
    gate.Text = Theme.copy.enterTower
    gate.Visible = false
    Theme.styleButton(gate, "ember")
    Theme.bindHoverPress(gate, "gold", "ember")
    gate.Parent = sanctuary
    local gateConstraint = Instance.new("UISizeConstraint")
    gateConstraint.MinSize = Vector2.new(48, 48)
    gateConstraint.Parent = gate

    local sanctuaryReopen = Instance.new("TextButton")
    sanctuaryReopen.Name = "SanctuaryReopen"
    sanctuaryReopen.AnchorPoint = Vector2.new(0.5, 0.5)
    sanctuaryReopen.Size = UDim2.fromOffset(168, 48)
    sanctuaryReopen.Text = Theme.copy.sanctuary
    sanctuaryReopen.Visible = false
    sanctuaryReopen.Selectable = true
    Theme.styleButton(sanctuaryReopen, "ember")
    Theme.bindHoverPress(sanctuaryReopen, "gold", "ember")
    sanctuaryReopen.Parent = gui
    local sanctuaryReopenConstraint = Instance.new("UISizeConstraint")
    sanctuaryReopenConstraint.MinSize = Vector2.new(48, 48)
    sanctuaryReopenConstraint.Parent = sanctuaryReopen

    local actions = createPanel(gui, "Actions", UDim2.fromScale(0.28, 0.08), UDim2.fromScale(0.5, 0.98), Vector2.new(0.5, 1))
    actions.Visible = false
    actions.BackgroundTransparency = 1
    local actionsStroke = actions:FindFirstChildOfClass("UIStroke")
    if actionsStroke ~= nil then
        actionsStroke.Enabled = false
    end
    local actionsConstraint = Instance.new("UISizeConstraint")
    actionsConstraint.MaxSize = Vector2.new(280, 48)
    actionsConstraint.MinSize = Vector2.new(264, 48)
    actionsConstraint.Parent = actions
    local actionIds = {"Basic", "Dodge", "Parry", "Block", "Skill1"}
    local actionX = 0.014
    for _, actionId in ipairs(actionIds) do
        local button = Instance.new("TextButton")
        button.Name = actionId
        local buttonW = if actionId == "Basic" then 0.20 else 0.178
        button.Size = UDim2.fromScale(buttonW, 1)
        button.Position = UDim2.fromScale(actionX, 0)
        actionX += buttonW + 0.014
        button.Text = ""
        Theme.styleButton(button, "gold")
        button.Parent = actions
        local buttonConstraint = Instance.new("UISizeConstraint")
        buttonConstraint.MinSize = Vector2.new(if actionId == "Basic" then 56 else 48, 48)
        buttonConstraint.Parent = button
        local glyph = createText(button, "Icon", Theme.actionGlyphs[actionId], 16, UDim2.fromScale(0, 0.04))
        glyph.Size = UDim2.fromScale(1, 0.52)
        glyph.TextXAlignment = Enum.TextXAlignment.Center
        Theme.styleLabel(glyph, 16, "ember", true)
        local nameLabel = createText(button, "ActionName", Theme.actionNames[actionId], 10, UDim2.fromScale(0, 0.54))
        nameLabel.Size = UDim2.fromScale(1, 0.22)
        nameLabel.TextXAlignment = Enum.TextXAlignment.Center
        nameLabel.Visible = false
        local keyBadge = createText(button, "Keybind", Theme.keybinds[actionId], 10, UDim2.fromScale(0, 0.56))
        keyBadge.Size = UDim2.fromScale(1, 0.38)
        keyBadge.TextXAlignment = Enum.TextXAlignment.Center
        Theme.styleLabel(keyBadge, 10, "gold", false)
        local cooldownLabel = createText(button, "Cooldown", "", 10, UDim2.fromScale(0, 0.56))
        cooldownLabel.Size = UDim2.fromScale(1, 0.38)
        cooldownLabel.TextXAlignment = Enum.TextXAlignment.Center
        Theme.styleLabel(cooldownLabel, 10, "ivory", false)
        local sweep = Instance.new("Frame")
        sweep.Name = "CooldownSweep"
        sweep.BackgroundColor3 = Theme.color("obsidian") or Color3.fromRGB(12, 10, 14)
        sweep.BackgroundTransparency = 0.35
        sweep.BorderSizePixel = 0
        sweep.Size = UDim2.fromScale(1, 0)
        sweep.Position = UDim2.fromScale(0, 1)
        sweep.AnchorPoint = Vector2.new(0, 1)
        sweep.Visible = false
        sweep.Active = false
        sweep.Parent = button
        Theme.applyCorner(sweep, 8)
        Theme.bindClickMotion(button)
        actionButtons[actionId] = button
        actionKeyLabels[actionId] = keyBadge
        actionSweeps[actionId] = sweep
        actionCooldownLabels[actionId] = cooldownLabel
    end

    local flags = createPanel(gui, "Flags", UDim2.fromScale(0.16, 0.1), UDim2.fromScale(0.98, 0.98), Vector2.new(1, 1))
    flags.Visible = false
    local flagsLabel = createText(flags, "FlagsLabel", "", 13, UDim2.fromOffset(12, 12))
    flagsLabel.Size = UDim2.new(1, -24, 0, 50)
    flagsLabel.TextXAlignment = Enum.TextXAlignment.Center
    flagsLabel.Visible = false

    local reject = createPanel(gui, "Reject", UDim2.fromScale(0.24, 0.07), UDim2.fromScale(0.02, 0.98), Vector2.new(0, 1))
    reject.Visible = false
    local rejectLabel = createText(reject, "RejectLabel", "", 13, UDim2.fromOffset(12, 8))
    rejectLabel.Size = UDim2.new(1, -24, 0, 28)
    Theme.styleLabel(rejectLabel, 13, "gold", false)

    local resultPanel = createPanel(gui, "Result", UDim2.fromScale(0.84, 0.4), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
    resultPanel.Visible = false
    local resultConstraint = Instance.new("UISizeConstraint")
    resultConstraint.MaxSize = Vector2.new(460, 220)
    resultConstraint.Parent = resultPanel
    local resultScale = Instance.new("UIScale")
    resultScale.Parent = resultPanel
    local resultLabel = createText(resultPanel, "ResultLabel", "", 24)
    resultLabel.Position = UDim2.new(0, 16, 0, 10)
    resultLabel.Size = UDim2.new(1, -32, 0, 30)
    resultLabel.TextXAlignment = Enum.TextXAlignment.Center
    Theme.styleLabel(resultLabel, 24, "gold", true)
    local rewardXp = createText(resultPanel, "RewardXP", "", 14, UDim2.new(0, 20, 0, 46))
    rewardXp.Size = UDim2.new(1, -40, 0, 18)
    local rewardGold = createText(resultPanel, "RewardGold", "", 14, UDim2.new(0, 20, 0, 66))
    rewardGold.Size = UDim2.new(1, -40, 0, 18)
    local levelUpLabel = createText(resultPanel, "LevelUp", "", 16, UDim2.new(0, 20, 0, 86))
    levelUpLabel.Size = UDim2.new(1, -40, 0, 20)
    levelUpLabel.TextXAlignment = Enum.TextXAlignment.Center
    Theme.styleLabel(levelUpLabel, 16, "ember", true)
    levelUpLabel.Visible = false
    local countdownTrack = Instance.new("Frame")
    countdownTrack.Name = "VictoryCountdown"
    countdownTrack.Position = UDim2.new(0, 16, 0, 116)
    countdownTrack.Size = UDim2.new(1, -148, 0, 18)
    countdownTrack.BackgroundColor3 = Theme.color("obsidian") or Color3.fromRGB(12, 10, 14)
    countdownTrack.BorderSizePixel = 0
    countdownTrack.Parent = resultPanel
    Theme.applyCorner(countdownTrack, 6)
    Theme.applyStroke(countdownTrack, "stroke", 1)
    local countdownFill = Instance.new("Frame")
    countdownFill.Name = "Remaining"
    countdownFill.Size = UDim2.fromScale(1, 1)
    countdownFill.BackgroundColor3 = Theme.color("gold") or Color3.fromRGB(218, 180, 88)
    countdownFill.BorderSizePixel = 0
    countdownFill.Parent = countdownTrack
    Theme.applyCorner(countdownFill, 6)
    Theme.applyVerticalGradient(countdownFill, "gold", "ember")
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
    Theme.styleButton(skipButton, "ember")
    Theme.bindHoverPress(skipButton, "panelRaised", "slate")
    skipButton.Parent = resultPanel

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
    local skipPendingRunId: string? = nil
    local stateBeforeLatest: StateChanged? = nil
    local victoryRecoveryAsked = false
    local victoryRecoveryGotState = false
    local victoryRecoveryGotRun = false
    local victoryRecoveryStateAt = 0
    local victoryRecoveryRevisionAtAsk: number? = nil
    local starterPowerRejectVisible = false
    local sanctuaryCollapsed = false
    local victoryBaseline: StateChanged? = nil
    local rewardAnimStartedAt: number? = nil
    local rewardAnimFromXp = 0
    local rewardAnimFromGold = 0
    local rewardAnimToXp = 0
    local rewardAnimToGold = 0
    local rewardAnimFromLevel = 1
    local rewardAnimToLevel = 1

    local function showReject(message: string, cue: string?)
        local displayText = "[" .. string.upper(cue or "WAIT") .. "] " .. message
        rejectLabel.Text = displayText
        reject.Visible = true
        Theme.playPanelOpen(reject)
        task.delay(2.5, function()
            if rejectLabel.Text == displayText then
                Theme.playPanelClose(reject)
            end
        end)
    end

    local function currentInputKind(): string
        local last = UserInputService:GetLastInputType()
        return Theme.inputKind(last.Name)
    end

    local function refreshKeybinds()
        local kind = currentInputKind()
        for actionId, label in pairs(actionKeyLabels) do
            local text = Theme.keybindLabel(actionId, kind)
            label.Text = text
            local cooldownLabel = actionCooldownLabels[actionId]
            local cooling = cooldownLabel ~= nil and cooldownLabel.Text ~= ""
            label.Visible = text ~= "" and not cooling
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
            for _, child in ipairs(button:GetChildren()) do
                if child:IsA("TextLabel") then
                    child.TextTransparency = fade
                end
            end
        end
    end

    local function clearEnemyBars()
        for _, billboard in pairs(enemyBars) do
            if billboard ~= nil then
                billboard:Destroy()
            end
        end
        table.clear(enemyBars)
        enemiesTitle.Text = Theme.foeTitle(0)
    end

    local function refreshEnemyFallback(_enemies: {EnemySnapshot})
        local inCombat = latestRun ~= nil
            and (latestRun.phase == "Combat" or latestRun.phase == "Boss")
        enemyPanel.Visible = inCombat and bossLabel.Visible
        enemiesTitle.Visible = false
    end

    local function attachEnemyBar(enemy: EnemySnapshot)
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
        billboard.Size = UDim2.fromOffset(92, 22)
        billboard.StudsOffset = Vector3.new(0, 3.4, 0)
        billboard.Adornee = adornee
        billboard.Parent = gui
        local track = Instance.new("Frame")
        track.Name = "Track"
        track.Size = UDim2.fromScale(1, 1)
        track.BackgroundColor3 = Theme.color("obsidian") or Color3.fromRGB(12, 10, 14)
        track.BorderSizePixel = 0
        track.Parent = billboard
        Theme.applyCorner(track, 4)
        Theme.applyStroke(track, "stroke", 1)
        local fill = Instance.new("Frame")
        fill.Name = "Fill"
        fill.Size = UDim2.new(Theme.fillRatio(enemy.health, enemy.maxHealth), 0, 1, 0)
        fill.BackgroundColor3 = Theme.color("crimson") or Color3.fromRGB(176, 48, 52)
        fill.BorderSizePixel = 0
        fill.Parent = track
        Theme.applyCorner(fill, 4)
        local value = createText(track, "Value", UIState.formatNumber(enemy.health) .. "/" .. UIState.formatNumber(enemy.maxHealth), 11)
        value.TextXAlignment = Enum.TextXAlignment.Center
        enemyBars[enemy.enemyId] = billboard
    end

    local function setFlameCardSelected(selected: boolean)
        flameSelected = selected
        local stroke = flame:FindFirstChildOfClass("UIStroke")
        if stroke ~= nil then
            local color = Theme.color(if selected then "ember" else "gold")
            if color ~= nil then
                stroke.Color = color
            end
            stroke.Thickness = if selected then 2.2 else 1.2
        end
        if selected then
            local glow = Theme.color("panelRaised")
            if glow ~= nil then
                flame.BackgroundColor3 = glow
            end
        end
    end

    local function refreshSanctuaryChrome()
        local inSanctuary = latestRun == nil
            or (latestRun.phase ~= "Combat" and latestRun.phase ~= "Boss"
                and latestRun.phase ~= "Cleared" and latestRun.phase ~= "Defeat"
                and latestRun.phase ~= "Conquest")
        local powerChosen = latestState ~= nil and latestState.powerId ~= nil
        sanctuaryClose.Visible = powerChosen and not sanctuaryCollapsed and inSanctuary
        if sanctuaryCollapsed and inSanctuary then
            sanctuaryReopen.Visible = true
            sanctuaryReopen.Text = if powerChosen then Theme.copy.sanctuary else Theme.copy.chooseFlame
        else
            sanctuaryReopen.Visible = false
        end
    end

    local function setSanctuary()
        defeatScreen.hide()
        sanctuaryCollapsed = false
        actions.Visible = false
        enemyPanel.Visible = false
        flags.Visible = false
        Theme.hidePanelNow(reject)
        runLabel.Text = Theme.copy.sanctuary
        runPanel.Visible = true
        vitals.Visible = true
        sanctuaryReopen.Visible = false
        clearEnemyBars()
        Theme.playPanelOpen(sanctuary)
        refreshSanctuaryChrome()
        if currentInputKind() == "gamepad" then
            GuiService.SelectedObject = flame
        end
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
        Theme.playPanelClose(resultPanel)
        setSanctuary()
        if currentInputKind() ~= "gamepad" then
            GuiService.SelectedObject = nil
        end
    end

    local function setCombat()
        defeatScreen.hide()
        sanctuaryCollapsed = false
        sanctuaryReopen.Visible = false
        vitals.Visible = true
        sanctuaryClose.Visible = false
        Theme.playPanelClose(sanctuary)
        actions.Visible = true
        enemyPanel.Visible = false
        flags.Visible = false
        runPanel.Visible = false
        Theme.playPanelClose(resultPanel)
    end

    local function isActiveCombat(): boolean
        return latestRun ~= nil
            and (latestRun.phase == "Combat" or latestRun.phase == "Boss")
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
        place(runPanel, layout.run, Vector2.new(0, 0))
        runPanel.AnchorPoint = Vector2.new(0, 0)
        enemyPanel.AnchorPoint = Vector2.new(0, 0)
        enemyPanel.Position = UDim2.fromScale(layout.enemies.x / width, layout.enemies.y / height)
        enemyPanel.Size = UDim2.fromScale(layout.enemies.w / width, 0)
        place(sanctuary, layout.sanctuary)
        sanctuaryReopen.Position = UDim2.fromScale(
            (layout.sanctuary.x + layout.sanctuary.w / 2) / width,
            (layout.sanctuary.y + layout.sanctuary.h / 2) / height
        )
        place(actions, layout.actions)
        place(resultPanel, layout.result)
    end

    local function paintVitals(state: StateChanged, animate: boolean)
        healthLabel.Text = UIState.formatBar("HP", state.health, state.maxHealth)
        manaLabel.Text = UIState.formatBar("MP", state.mana, state.maxMana)
        Theme.setBarFill(healthFill, Theme.fillRatio(state.health, state.maxHealth), animate)
        Theme.setBarFill(manaFill, Theme.fillRatio(state.mana, state.maxMana), animate)
        progressLabel.Text = "Level " .. UIState.formatNumber(state.level)
        goldBadge.Text = "Gold " .. UIState.formatNumber(state.gold)
        xpLabel.Text = "XP " .. UIState.formatNumber(state.xp) .. "/" .. UIState.formatNumber(state.xpToNextLevel)
        Theme.setBarFill(xpFill, Theme.fillRatio(state.xp, state.xpToNextLevel), animate)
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
        latestState = state
        paintVitals(state, previousState ~= nil)
        paintStun(state.isStunned)
        local showChooseFlame = UIState.chooseFlamePromptVisible(state.powerId, starterPowerRejectVisible)

        if state.powerId ~= nil then
            sanctuaryTitle.Text = Theme.copy.flameSelected
            gate.Visible = true
            setFlameCardSelected(true)
        else
            sanctuaryTitle.Text = if showChooseFlame then Theme.copy.chooseFlame else Theme.copy.chooseStarter
            gate.Visible = false
            setFlameCardSelected(false)
        end
        refreshSanctuaryChrome()
        vitals.Visible = latestRun == nil or latestRun.phase ~= "Defeat"

        flags.Visible = false

        if UIState.isVictoryRecoveryState(victoryRecoveryAsked, victoryRecoveryRevisionAtAsk, state.revision) then
            victoryRecoveryGotState = true
            victoryRecoveryStateAt = os.clock()
        end

        local activeRun = latestRun
        if activeRun ~= nil and activeRun.phase == "Cleared" then
            if victoryBaseline == nil then
                victoryBaseline = previousState or state
            end
            if UIState.isRewardSettlementSnapshot(previousState, state) or (previousState ~= nil and (previousState.xp ~= state.xp or previousState.gold ~= state.gold or previousState.level ~= state.level)) then
                local fromState = previousState or victoryBaseline or state
                rewardAnimFromXp = fromState.xp
                rewardAnimFromGold = fromState.gold
                rewardAnimFromLevel = fromState.level
                rewardAnimToXp = state.xp
                rewardAnimToGold = state.gold
                rewardAnimToLevel = state.level
                rewardAnimStartedAt = os.clock()
                levelUpLabel.Visible = UIState.levelUpBannerVisible(false, fromState.level, state.level, levelUpLabel.Visible)
                if levelUpLabel.Visible then
                    levelUpLabel.Text = Theme.copy.levelUp .. "  ·  Level " .. UIState.formatNumber(state.level)
                end
            end
            if stateRevisionAtClear == nil then
                stateRevisionAtClear = UIState.adoptVictoryBaseline(nil, previousState, state)
            end
            if UIState.isVictoryReturnSnapshot(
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
                if rewarded ~= nil and fromState ~= nil
                    and (rewarded.xp ~= fromState.xp or rewarded.gold ~= fromState.gold or rewarded.level ~= fromState.level)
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
        if run.phase == "Boss" then
            runLabel.Text = "Floor " .. tostring(run.floor) .. "  ·  Boss"
        elseif run.phase == "Combat" then
            runLabel.Text = "Floor " .. tostring(run.floor)
        elseif run.phase == "Cleared" then
            runLabel.Text = Theme.copy.floorClear
        elseif run.phase == "Defeat" then
            runLabel.Text = Theme.copy.fallen
        else
            runLabel.Text = Theme.copy.conquest
        end

        if run.phase == "Cleared" or run.phase == "Defeat" or run.phase == "Conquest" then
            if run.phase == "Cleared" then
                resultLabel.Text = Theme.copy.floorClear
            else
                resultLabel.Text = Theme.copy.conquest
            end
            local enteringResult = previousRun == nil or previousRun.phase ~= run.phase or previousRun.runId ~= run.runId
            if run.phase == "Defeat" then
                -- A defeat owns the whole screen and has no panel.
                Theme.hidePanelNow(resultPanel)
                vitals.Visible = false
                if enteringResult then
                    defeatScreen.show()
                end
            elseif enteringResult then
                defeatScreen.hide()
                Theme.playEntrance(resultPanel)
            else
                resultPanel.Visible = true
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
                    rewardXp.Text = "XP  " .. UIState.formatNumber(state.xp)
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
            sanctuaryCollapsed = false
            sanctuaryReopen.Visible = false
            sanctuaryClose.Visible = false
            Theme.playPanelClose(sanctuary)
            actions.Visible = false
            enemyPanel.Visible = false
            flags.Visible = false
            clearEnemyBars()
            if run.phase ~= "Cleared" then
                task.delay(2, function()
                    local currentRun = latestRun
                    if currentRun ~= nil and currentRun.runId == run.runId and currentRun.phase == run.phase then
                        latestRun = nil
                        Theme.playPanelClose(resultPanel)
                        setSanctuary()
                        GuiService.SelectedObject = nil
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
        if run.boss ~= nil then
            bossLabel.Text = "[BOSS] " .. run.boss.name .. " " .. UIState.formatNumber(run.boss.health)
                .. "/" .. UIState.formatNumber(run.boss.maxHealth)
            bossLabel.Visible = true
        else
            bossLabel.Visible = false
        end
        local seenEnemyIds: {[string]: boolean} = {}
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
                            value.Text = UIState.formatNumber(enemy.health) .. "/" .. UIState.formatNumber(enemy.maxHealth)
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
        refreshEnemyFallback(run.enemies)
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

        local network = ascend:FindFirstChild("Network")
        local receiveConnections: {[string]: boolean} = {}
        local function refreshSendRemotes(parent: Instance, fromNetwork: boolean)
            if parent:IsA("RemoteEvent") then
                if parent.Name == "CombatAction" then combatActionRemote = parent end
                if parent.Name == "ChoosePower" then choosePowerRemote = parent end
                if parent.Name == "StartRun" then startRunRemote = parent end
                if fromNetwork and parent.Name == "RequestSnapshot" then requestSnapshotRemote = parent end
                if fromNetwork and parent.Name == "SkipReturn" then skipReturnRemote = parent end
            end
        end
        local function connectReceiveRemote(parent: Instance)
            if not parent:IsA("RemoteEvent") or receiveConnections[parent.Name] then
                return
            end
            receiveConnections[parent.Name] = true
            if parent.Name == "StateChanged" then
                parent.OnClientEvent:Connect(updateState)
            elseif parent.Name == "RunChanged" then
                parent.OnClientEvent:Connect(updateRun)
            elseif parent.Name == "ActionRejected" then
                parent.OnClientEvent:Connect(function(snapshot: any)
                    if not UIState.isRejectSnapshot(snapshot) then
                        showReject("Action failed.", "invalid")
                        return
                    end
                    -- CombatController tries these again by itself.
                    if snapshot.reason == "Cooldown" or snapshot.reason == "Conflict" then
                        return
                    end
                    local copy, cue = UIState.actionRejectCopy(snapshot.reason)
                    showReject(copy, cue)
                end)
            elseif parent.Name == "RequestRejected" then
                parent.OnClientEvent:Connect(function(snapshot: any)
                    if not UIState.isRejectSnapshot(snapshot) then
                        showReject("Request failed.", "invalid")
                        return
                    end
                    if UIState.isSkipRequestRejected(snapshot) then
                        skipPendingRunId = nil
                    end
                    local currentPowerId = if latestState ~= nil then latestState.powerId else nil
                    local copy: string
                    local cue: string
                    if snapshot.request == "StartRun" then
                        copy, cue = UIState.startRunRejectCopy(snapshot.reason, currentPowerId)
                    else
                        copy, cue = UIState.requestRejectCopy(snapshot.reason)
                    end
                    if copy == "Choose a starter power first" then
                        starterPowerRejectVisible = true
                        sanctuaryTitle.Text = Theme.copy.chooseStarter
                        local expectedReject = "[" .. string.upper(cue) .. "] " .. copy
                        task.delay(2.5, function()
                            if rejectLabel.Text == expectedReject then
                                starterPowerRejectVisible = false
                                local powerId = if latestState ~= nil then latestState.powerId else nil
                                if UIState.chooseFlamePromptVisible(powerId, false) then
                                    sanctuaryTitle.Text = Theme.copy.chooseFlame
                                end
                            end
                        end)
                    end
                    showReject(copy, cue)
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

        flame.Activated:Connect(function()
            if choosePowerRemote == nil then
                showReject("Waiting.")
                return
            end
            choosePowerRemote:FireServer({powerId = "Flame"})
        end)
        gate.Activated:Connect(function()
            if startRunRemote == nil then
                showReject("Waiting.")
                return
            end
            startRunRemote:FireServer({modeId = "Solo"})
        end)
        sanctuaryClose.Activated:Connect(function()
            local powerChosen = latestState ~= nil and latestState.powerId ~= nil
            if not powerChosen or latestRun ~= nil then
                return
            end
            sanctuaryCollapsed = true
            sanctuaryClose.Visible = false
            Theme.playPanelClose(sanctuary, function()
                if sanctuaryCollapsed and latestRun == nil then
                    refreshSanctuaryChrome()
                    if currentInputKind() == "gamepad" then
                        GuiService.SelectedObject = sanctuaryReopen
                    end
                end
            end)
        end)
        sanctuaryReopen.Activated:Connect(function()
            if latestRun ~= nil then
                return
            end
            sanctuaryCollapsed = false
            sanctuaryReopen.Visible = false
            Theme.playPanelOpen(sanctuary)
            refreshSanctuaryChrome()
            if currentInputKind() == "gamepad" then
                GuiService.SelectedObject = flame
            end
        end)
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
            skipReturnRemote:FireServer({runId = run.runId})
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
                    if input.UserInputType == Enum.UserInputType.MouseButton1
                        or input.UserInputType == Enum.UserInputType.Touch
                        or input.KeyCode == Enum.KeyCode.ButtonL1
                    then
                        if input.UserInputType == Enum.UserInputType.Touch then
                            blockTouchInput = input
                        end
                        beginBlock()
                    end
                end)
                button.InputEnded:Connect(function(input: InputObject)
                    if input.UserInputType == Enum.UserInputType.MouseButton1
                        or input.UserInputType == Enum.UserInputType.Touch
                        or input.KeyCode == Enum.KeyCode.ButtonL1
                    then
                        local heldTouch = blockTouchInput
                        if input.UserInputType == Enum.UserInputType.Touch and heldTouch ~= nil and input ~= (heldTouch :: InputObject) then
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
            local copy, cue = UIState.actionRejectCopy(reason)
            showReject(copy, cue)
        end)
        UserInputService.InputEnded:Connect(function(input: InputObject)
            local heldTouch = blockTouchInput
            local releasedHeldTouch = false
            if heldTouch ~= nil and input.UserInputType == Enum.UserInputType.Touch then
                local touch = heldTouch :: InputObject
                releasedHeldTouch = input == touch
            end
            if input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.ButtonL1 or releasedHeldTouch then
                endBlock()
            end
        end)
        UserInputService.WindowFocusReleased:Connect(endBlock)
        refreshKeybinds()
        UserInputService.LastInputTypeChanged:Connect(function()
            refreshKeybinds()
            if latestRun == nil and currentInputKind() == "gamepad" then
                GuiService.SelectedObject = if sanctuaryCollapsed then sanctuaryReopen else flame
            end
        end)

        task.spawn(function()
            while gui.Parent ~= nil do
                local serverTime = workspace:GetServerTimeNow()
                local state = latestState
                if state ~= nil then
                    local cooldownEndsAt = state.cooldownEndsAt
                    for actionId, button in pairs(actionButtons) do
                        local remaining = UIState.cooldownRemaining(serverTime, cooldownEndsAt, actionId)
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
                            local keyBadge = actionKeyLabels[actionId]
                            keyBadge.Visible = false
                            if glyph ~= nil and glyph:IsA("TextLabel") then
                                glyph.Visible = true
                            end
                            if sweep ~= nil then
                                sweep.Visible = true
                                sweep.Size = UDim2.new(1, 0, Theme.cooldownSweep(remaining, peak), 0)
                            end
                            button.AutoButtonColor = false
                        else
                            cooldownPeaks[actionId] = nil
                            if cooldownLabel ~= nil then
                                cooldownLabel.Text = ""
                            end
                            local keyBadge = actionKeyLabels[actionId]
                            keyBadge.Visible = keyBadge.Text ~= ""
                            if glyph ~= nil and glyph:IsA("TextLabel") then
                                glyph.Visible = true
                            end
                            if sweep ~= nil then
                                sweep.Visible = false
                                sweep.Size = UDim2.fromScale(1, 0)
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
                                    value.Text = UIState.formatNumber(enemy.health) .. "/" .. UIState.formatNumber(enemy.maxHealth)
                                end
                            end
                        end
                    end
                    refreshEnemyFallback(run.enemies)
                end
                if run ~= nil and run.phase == "Cleared" then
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
                        if rewardAnimToLevel > rewardAnimFromLevel then
                            local xpNow = latestState
                            if xpNow ~= nil then
                                rewardXp.Text = "XP  " .. UIState.formatNumber(xpNow.xp) .. "/" .. UIState.formatNumber(xpNow.xpToNextLevel)
                            end
                        else
                            local shownXp = Theme.countUpValue(rewardAnimFromXp, rewardAnimToXp, elapsed, 0.8)
                            rewardXp.Text = "XP  " .. UIState.formatNumber(shownXp)
                        end
                        if elapsed >= 0.35 then
                            levelUpLabel.Visible = UIState.levelUpBannerVisible(false, rewardAnimFromLevel, rewardAnimToLevel, levelUpLabel.Visible)
                    if levelUpLabel.Visible then
                        levelUpLabel.Text = Theme.copy.levelUp .. "  ·  Level " .. UIState.formatNumber(rewardAnimToLevel)
                        Theme.playPulse(levelUpLabel)
                    end
                        end
                        if elapsed >= 0.8 then
                            rewardAnimStartedAt = nil
                        end
                    else
                        local settled = latestState
                        if settled ~= nil then
                            rewardXp.Text = "XP  " .. UIState.formatNumber(settled.xp)
                            rewardGold.Text = "Gold  " .. UIState.formatNumber(settled.gold)
                        end
                    end
                    local currentState = latestState
                    if currentState ~= nil and UIState.isVictoryReturnSnapshot(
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
                    elseif UIState.victoryRecoveryReturned(
                        victoryRecoveryAsked,
                        victoryRecoveryGotState,
                        victoryRecoveryGotRun,
                        os.clock() - victoryRecoveryStateAt
                    )
                    then
                        finishVictoryReturn()
                    elseif UIState.shouldRequestVictorySnapshot(
                        run.phase,
                        run.returnsAt,
                        serverTime,
                        skipPendingRunId == run.runId,
                        requestSnapshotRemote ~= nil
                    )
                    then
                        local snapshotRemote = requestSnapshotRemote
                        local nowClock = os.clock()
                        if snapshotRemote ~= nil and UIState.canSendSnapshotRequest(nowClock, lastSnapshotRequestAt) then
                            lastSnapshotRequestAt = nowClock
                            victoryRecoveryAsked = true
                            victoryRecoveryGotState = false
                            victoryRecoveryGotRun = false
                            local stateAtAsk = latestState
                            victoryRecoveryRevisionAtAsk = if stateAtAsk ~= nil then stateAtAsk.revision else nil
                            snapshotRemote:FireServer({version = 1})
                        end
                    end
                end
                task.wait(0.1)
            end
        end)

        task.delay(3, function()
            local snapshotRemote = requestSnapshotRemote
            local nowClock = os.clock()
            if latestState == nil and snapshotRemote ~= nil and UIState.canSendSnapshotRequest(nowClock, lastSnapshotRequestAt) then
                lastSnapshotRequestAt = nowClock
                snapshotRemote:FireServer({version = 1})
            end
        end)
    end

    return table.freeze(self)
end

return table.freeze(Slice0UI)
