--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local UIState = require(script.Parent.Parent.UI.Slice0UIState)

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

export type TellChanged = {
    sourceId: string,
    tellId: string,
    duration: number,
    startedAt: number,
}

local COLORS = table.freeze({
    charcoal = Color3.fromRGB(24, 22, 28),
    panel = Color3.fromRGB(38, 34, 44),
    purple = Color3.fromRGB(135, 92, 170),
    gold = Color3.fromRGB(218, 180, 88),
    health = Color3.fromRGB(176, 62, 62),
    mana = Color3.fromRGB(74, 118, 178),
    text = Color3.fromRGB(238, 232, 220),
    muted = Color3.fromRGB(176, 168, 182),
})
local function tellLabel(tellId: string): string
    if tellId == "StalkerSwipe" then return "Stalker Swipe" end
    if tellId == "StalkerLunge" then return "Stalker Lunge" end
    if tellId == "StalkerRecover" then return "Stalker Recover" end
    return tellId
end

local function formatTell(tell: TellChanged, remaining: number): string
    local label = tellLabel(tell.tellId)
    local cue = if tell.tellId == "StalkerRecover" then "[PUNISH WINDOW]" else "[!]"
    return cue .. " " .. label .. "  " .. string.format("%.1f", math.max(0, remaining)) .. "s"
end

local function createText(parent: Instance, name: string, text: string, size: number, position: UDim2?, anchor: Vector2?)
    local label = Instance.new("TextLabel")
    label.Name = name
    label.BackgroundTransparency = 1
    label.Font = Enum.Font.GothamMedium
    label.Text = text
    label.TextColor3 = COLORS.text
    label.TextSize = size
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.Position = position or UDim2.fromScale(0, 0)
    label.AnchorPoint = anchor or Vector2.new(0, 0)
    label.Size = UDim2.new(1, 0, 1, 0)
    label.Parent = parent
    return label
end

local function createPanel(parent: Instance, name: string, size: UDim2, position: UDim2, anchor: Vector2?)
    local panel = Instance.new("Frame")
    panel.Name = name
    panel.Size = size
    panel.Position = position
    panel.AnchorPoint = anchor or Vector2.new(0, 0)
    panel.BackgroundColor3 = COLORS.panel
    panel.BackgroundTransparency = 0.08
    panel.BorderSizePixel = 0
    panel.Parent = parent
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = panel
    return panel
end

local function setButtonStyle(button: TextButton)
    button.BackgroundColor3 = COLORS.panel
    button.BorderSizePixel = 0
    button.TextColor3 = COLORS.text
    button.Font = Enum.Font.GothamBold
    button.TextSize = 14
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = button
    local stroke = Instance.new("UIStroke")
    stroke.Color = COLORS.purple
    stroke.Thickness = 1
    stroke.Parent = button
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

local Slice0UI = {}

export type Controller = {
    init: () -> (),
    start: () -> (),
}

function Slice0UI.new(): Controller
    local self: any = {}
    local player = Players.LocalPlayer
    local streamRevisions: {[string]: number} = {}
    local latestState: StateChanged? = nil
    local latestRun: RunChanged? = nil
    local latestTell: TellChanged? = nil
    local activeEncounterId: string? = nil
    local enemyRows: {[string]: Frame} = {}
    local actionButtons: {[string]: TextButton} = {}

    local gui = Instance.new("ScreenGui")
    gui.Name = "ASCENDSlice0"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = false

    local vitals = createPanel(gui, "Vitals", UDim2.new(0, 300, 0, 132), UDim2.new(0, 16, 0, 16))
    local powerLabel = createText(vitals, "Power", "Waiting for snapshot", 14, UDim2.new(0, 12, 0, 10))
    powerLabel.Size = UDim2.new(1, -24, 0, 18)
    local levelLabel = createText(vitals, "Level", "Level --", 14, UDim2.new(0, 12, 0, 28))
    levelLabel.Size = UDim2.new(1, -24, 0, 18)
    local healthLabel = createText(vitals, "Health", "Health --/--", 13, UDim2.new(0, 12, 0, 48))
    healthLabel.Size = UDim2.new(1, -24, 0, 16)
    local manaLabel = createText(vitals, "Mana", "Mana --/--", 13, UDim2.new(0, 12, 0, 68))
    manaLabel.Size = UDim2.new(1, -24, 0, 16)
    local xpLabel = createText(vitals, "XP", "XP --/--  Gold --", 13, UDim2.new(0, 12, 0, 88))
    xpLabel.Size = UDim2.new(1, -24, 0, 16)
    local waitingLabel = createText(vitals, "Waiting", "Waiting for snapshot", 12, UDim2.new(0, 12, 0, 108))
    waitingLabel.Size = UDim2.new(1, -24, 0, 16)
    waitingLabel.TextColor3 = COLORS.gold

    local runPanel = createPanel(gui, "Run", UDim2.new(0, 220, 0, 52), UDim2.new(0.5, 0, 0, 16), Vector2.new(0.5, 0))
    local runLabel = createText(runPanel, "RunLabel", "Sanctuary", 14)
    runLabel.Position = UDim2.fromOffset(12, 8)
    runLabel.Size = UDim2.new(1, -24, 0, 18)
    runLabel.TextXAlignment = Enum.TextXAlignment.Center

    local enemyPanel = createPanel(gui, "Enemies", UDim2.new(0, 260, 0, 180), UDim2.new(1, -16, 0, 16), Vector2.new(1, 0))
    enemyPanel.Visible = false
    local enemiesTitle = createText(enemyPanel, "Title", "Enemies", 14, UDim2.fromOffset(12, 8))
    enemiesTitle.Size = UDim2.new(1, -24, 0, 18)
    local bossLabel = createText(enemyPanel, "Boss", "", 13, UDim2.new(0, 12, 0, 28))
    bossLabel.Size = UDim2.new(1, -24, 0, 18)
    bossLabel.TextColor3 = COLORS.gold
    bossLabel.Visible = false
    local enemyList = Instance.new("ScrollingFrame")
    enemyList.Name = "EnemyList"
    enemyList.Position = UDim2.new(0, 12, 0, 48)
    enemyList.Size = UDim2.new(1, -24, 1, -78)
    enemyList.BackgroundTransparency = 1
    enemyList.BorderSizePixel = 0
    enemyList.ScrollBarThickness = 4
    enemyList.CanvasSize = UDim2.new(0, 0, 0, 0)
    enemyList.AutomaticCanvasSize = Enum.AutomaticSize.Y
    enemyList.Parent = enemyPanel
    local enemyLayout = Instance.new("UIListLayout")
    enemyLayout.Padding = UDim.new(0, 4)
    enemyLayout.SortOrder = Enum.SortOrder.LayoutOrder
    enemyLayout.Parent = enemyList
    local tellLabel = createText(enemyPanel, "Tell", "No active tell", 13, UDim2.new(0, 12, 1, -30))
    tellLabel.Size = UDim2.new(1, -24, 0, 18)
    tellLabel.TextColor3 = COLORS.gold

    local sanctuary = createPanel(gui, "Sanctuary", UDim2.new(0.9, 0, 0, 260), UDim2.new(0.5, 0, 0.5, 0), Vector2.new(0.5, 0.5))
    local sanctuaryConstraint = Instance.new("UISizeConstraint")
    sanctuaryConstraint.MaxSize = Vector2.new(560, 260)
    sanctuaryConstraint.Parent = sanctuary
    local sanctuaryTitle = createText(sanctuary, "Title", "Choose Flame", 20, UDim2.new(0, 20, 0, 16))
    sanctuaryTitle.Size = UDim2.new(1, -40, 0, 24)
    sanctuaryTitle.TextColor3 = COLORS.gold

    local flame = Instance.new("TextButton")
    flame.Name = "Flame"
    flame.Size = UDim2.new(0, 170, 0, 110)
    flame.Position = UDim2.new(0, 20, 0, 54)
    flame.Text = "Flame\nArea damage"
    setButtonStyle(flame)
    flame.Parent = sanctuary
    local lightning = Instance.new("TextButton")
    lightning.Name = "Lightning"
    lightning.Size = UDim2.new(0, 170, 0, 110)
    lightning.Position = UDim2.new(0.5, -85, 0, 54)
    lightning.Text = "Lightning\nLocked"
    setButtonStyle(lightning)
    lightning.AutoButtonColor = false
    lightning.TextColor3 = COLORS.muted
    lightning.Parent = sanctuary
    local frost = Instance.new("TextButton")
    frost.Name = "Frost"
    frost.Size = UDim2.new(0, 170, 0, 110)
    frost.Position = UDim2.new(1, -190, 0, 54)
    frost.Text = "Frost\nLocked"
    setButtonStyle(frost)
    frost.AutoButtonColor = false
    frost.TextColor3 = COLORS.muted
    frost.Parent = sanctuary

    local gate = Instance.new("TextButton")
    gate.Name = "EnterTower"
    gate.Size = UDim2.new(1, -40, 0, 48)
    gate.Position = UDim2.new(0, 20, 1, -68)
    gate.Text = "Enter tower  |  StartRun Solo"
    gate.Visible = false
    setButtonStyle(gate)
    gate.Parent = sanctuary

    local actions = createPanel(gui, "Actions", UDim2.new(0.55, 0, 0, 84), UDim2.new(0.5, 0, 1, -16), Vector2.new(0.5, 1))
    actions.Visible = false
    local actionsConstraint = Instance.new("UISizeConstraint")
    actionsConstraint.MaxSize = Vector2.new(390, 84)
    actionsConstraint.Parent = actions
    local actionIds = {"Basic", "Dodge", "Parry", "Block", "Skill1"}
    local actionLabels = {Basic = "BASIC", Dodge = "DODGE", Parry = "PARRY", Block = "BLOCK", Skill1 = "SWEEP"}
    for index, actionId in ipairs(actionIds) do
        local button = Instance.new("TextButton")
        button.Name = actionId
        button.Size = UDim2.new(0, 68, 0, 56)
        button.Position = UDim2.fromOffset(12 + (index - 1) * 74, 14)
        button.Text = actionLabels[actionId]
        setButtonStyle(button)
        button.Parent = actions
        actionButtons[actionId] = button
    end

    local flags = createPanel(gui, "Flags", UDim2.new(0, 176, 0, 84), UDim2.new(1, -16, 1, -16), Vector2.new(1, 1))
    flags.Visible = false
    local flagsLabel = createText(flags, "FlagsLabel", "READY", 13, UDim2.fromOffset(12, 12))
    flagsLabel.Size = UDim2.new(1, -24, 0, 50)
    flagsLabel.TextXAlignment = Enum.TextXAlignment.Center

    local reject = createPanel(gui, "Reject", UDim2.new(0, 260, 0, 44), UDim2.new(0, 16, 1, -16), Vector2.new(0, 1))
    reject.Visible = false
    local rejectLabel = createText(reject, "RejectLabel", "", 13, UDim2.fromOffset(12, 8))
    rejectLabel.Size = UDim2.new(1, -24, 0, 28)
    rejectLabel.TextColor3 = COLORS.gold

    local resultPanel = createPanel(gui, "Result", UDim2.new(0.9, 0, 0, 92), UDim2.new(0.5, 0, 0.5, 0), Vector2.new(0.5, 0.5))
    resultPanel.Visible = false
    local resultLabel = createText(resultPanel, "ResultLabel", "", 22)
    resultLabel.Position = UDim2.new(0, 12, 0, 4)
    resultLabel.Size = UDim2.new(1, -24, 0, 30)
    resultLabel.TextXAlignment = Enum.TextXAlignment.Center
    local countdownTrack = Instance.new("Frame")
    countdownTrack.Name = "VictoryCountdown"
    countdownTrack.Position = UDim2.new(0, 16, 0, 40)
    countdownTrack.Size = UDim2.new(1, -136, 0, 18)
    countdownTrack.BackgroundColor3 = COLORS.charcoal
    countdownTrack.BorderSizePixel = 0
    countdownTrack.Parent = resultPanel
    local countdownFill = Instance.new("Frame")
    countdownFill.Name = "Remaining"
    countdownFill.Size = UDim2.fromScale(1, 1)
    countdownFill.BackgroundColor3 = COLORS.gold
    countdownFill.BorderSizePixel = 0
    countdownFill.Parent = countdownTrack
    local countdownText = createText(resultPanel, "CountdownText", "", 13, UDim2.new(0, 16, 0, 62))
    countdownText.Size = UDim2.new(1, -32, 0, 20)
    countdownText.TextXAlignment = Enum.TextXAlignment.Center
    local skipButton = Instance.new("TextButton")
    skipButton.Name = "SkipReturn"
    skipButton.Position = UDim2.new(1, -108, 0, 32)
    skipButton.Size = UDim2.new(0, 92, 0, 48)
    local skipConstraint = Instance.new("UISizeConstraint")
    skipConstraint.MinSize = Vector2.new(48, 48)
    skipConstraint.Parent = skipButton
    skipButton.Text = "SKIP"
    skipButton.Selectable = true
    setButtonStyle(skipButton)
    skipButton.Parent = resultPanel
    local resultConstraint = Instance.new("UISizeConstraint")
    resultConstraint.MaxSize = Vector2.new(420, 112)
    resultConstraint.Parent = resultPanel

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
    local starterPowerRejectVisible = false

    local function showReject(message: string, cue: string?)
        local displayText = "[" .. string.upper(cue or "WAIT") .. "] " .. message
        rejectLabel.Text = displayText
        reject.Visible = true
        task.delay(2.5, function()
            if rejectLabel.Text == displayText then
                reject.Visible = false
            end
        end)
    end

    local function setSanctuary()
        sanctuary.Visible = true
        actions.Visible = false
        enemyPanel.Visible = false
        flags.Visible = false
        reject.Visible = false
    end

    local function setCombat()
        sanctuary.Visible = false
        actions.Visible = true
        enemyPanel.Visible = true
        flags.Visible = true
        resultPanel.Visible = false
    end

    local function isActiveCombat(): boolean
        return latestRun ~= nil
            and (latestRun.phase == "Combat" or latestRun.phase == "Boss")
            and sanctuary.Visible == false
    end

    local function sendAction(actionId: string, released: boolean?)
        if combatActionRemote == nil then
            showReject("Waiting.")
            return
        end
        local camera = workspace.CurrentCamera
        local aim = if camera ~= nil then camera.CFrame.LookVector else Vector3.new(0, 0, -1)
        if actionId == "Dodge" then
            local character = player.Character
            if character ~= nil then
                local humanoid = character:FindFirstChildOfClass("Humanoid")
                if humanoid ~= nil then
                    local moveDirection = humanoid.MoveDirection
                    moveDirection = Vector3.new(moveDirection.X, 0, moveDirection.Z)
                    if moveDirection.Magnitude >= 1e-3 then
                        aim = moveDirection
                    else
                        local root = character:FindFirstChild("HumanoidRootPart")
                        if root ~= nil and root:IsA("BasePart") then
                            aim = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
                        end
                    end
                end
            end
        end
        local payload: {[string]: any} = {actionId = actionId, aim = aim}
        if actionId == "Block" then
            payload.released = released
        end
        combatActionRemote:FireServer(payload)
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
        powerLabel.Text = "Flame" == state.powerId and "Flame" or "Power --"
        levelLabel.Text = "Level " .. UIState.formatNumber(state.level)
        healthLabel.Text = UIState.formatBar("HP", state.health, state.maxHealth)
        manaLabel.Text = UIState.formatBar("MP", state.mana, state.maxMana)
        xpLabel.Text = "XP " .. UIState.formatNumber(state.xp) .. "/" .. UIState.formatNumber(state.xpToNextLevel)
            .. "  Gold " .. UIState.formatNumber(state.gold)
        local showChooseFlame = UIState.chooseFlamePromptVisible(state.powerId, starterPowerRejectVisible)
        waitingLabel.Text = if showChooseFlame then "Choose Flame" else "Snapshot ready"
        waitingLabel.TextColor3 = COLORS.gold

        if state.powerId ~= nil then
            sanctuaryTitle.Text = "Flame selected"
            gate.Visible = true
        else
            sanctuaryTitle.Text = if showChooseFlame then "Choose Flame" else "Sanctuary"
            gate.Visible = false
        end

        local flagText: {string} = {}
        if state.isDodging then table.insert(flagText, "[DODGE]") end
        if state.isParrying then table.insert(flagText, "[PARRY]") end
        if state.isBlocking then table.insert(flagText, "[BLOCK]") end
        if state.isStunned then table.insert(flagText, "[STUN]") end
        flagsLabel.Text = if #flagText > 0 then table.concat(flagText, " ") else "READY"

        if victoryRecoveryAsked then
            victoryRecoveryGotState = true
            victoryRecoveryStateAt = os.clock()
        end

        local activeRun = latestRun
        if activeRun ~= nil and activeRun.phase == "Cleared" then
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
                latestRun = nil
                stateRevisionAtClear = nil
                skipPendingRunId = nil
                victoryRecoveryAsked = false
                victoryRecoveryGotState = false
                victoryRecoveryGotRun = false
                setSanctuary()
                resultPanel.Visible = false
                GuiService.SelectedObject = nil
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
        if run.encounterId ~= nil and run.encounterId ~= activeEncounterId then
            activeEncounterId = run.encounterId
            latestTell = nil
            tellLabel.Text = "No active tell"
        end
        if victoryRecoveryAsked then
            victoryRecoveryGotRun = true
        end
        local previousRun = latestRun
        if run.phase == "Cleared" then
            if previousRun == nil or previousRun.phase ~= "Cleared" or previousRun.runId ~= run.runId then
                stateRevisionAtClear = if latestState ~= nil then latestState.revision else nil
            end
        else
            stateRevisionAtClear = nil
            skipPendingRunId = nil
        end
        latestRun = run
        runLabel.Text = "F" .. tostring(run.floor) .. "  " .. run.phase

        if run.phase == "Cleared" or run.phase == "Defeat" or run.phase == "Conquest" then
            latestTell = nil
            tellLabel.Text = "No active tell"
            resultLabel.Text = run.phase
            resultPanel.Visible = true
            local isVictory = run.phase == "Cleared"
            local hasReturnDeadline = isVictory and run.returnsAt ~= nil
            countdownTrack.Visible = hasReturnDeadline
            countdownText.Visible = isVictory
            skipButton.Visible = hasReturnDeadline
            skipButton.Active = hasReturnDeadline
            if isVictory and run.returnsAt == nil then
                countdownText.Text = "Waiting for server return deadline"
            elseif not isVictory then
                countdownText.Text = ""
            end
            sanctuary.Visible = false
            actions.Visible = false
            enemyPanel.Visible = false
            flags.Visible = false
            if run.phase ~= "Cleared" then
                task.delay(2, function()
                    local currentRun = latestRun
                    if currentRun ~= nil and currentRun.runId == run.runId and currentRun.phase == run.phase then
                        setSanctuary()
                        resultPanel.Visible = false
                        latestRun = nil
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
            enemyList.Position = UDim2.new(0, 12, 0, 48)
            enemyList.Size = UDim2.new(1, -24, 1, -78)
        else
            bossLabel.Visible = false
            enemyList.Position = UDim2.new(0, 12, 0, 48)
            enemyList.Size = UDim2.new(1, -24, 1, -78)
        end
        for _, row in pairs(enemyRows) do
            row:Destroy()
        end
        table.clear(enemyRows)
        local seenEnemyIds: {[string]: boolean} = {}
        for index, enemy in ipairs(run.enemies) do
            if seenEnemyIds[enemy.enemyId] then
                -- Ignore duplicate enemy IDs.
            else
                seenEnemyIds[enemy.enemyId] = true
                local row = createPanel(enemyList, enemy.enemyId, UDim2.new(1, 0, 0, 34), UDim2.new(0, 0, 0, 0))
                row.LayoutOrder = index
                enemyRows[enemy.enemyId] = row
                local nameLabel = createText(row, "Name", enemy.archetypeId .. " " .. UIState.formatNumber(enemy.health) .. "/" .. UIState.formatNumber(enemy.maxHealth), 12)
                nameLabel.Position = UDim2.fromOffset(8, 8)
                nameLabel.Size = UDim2.new(1, -16, 0, 18)
            end
        end
        local tell = latestTell
        if tell ~= nil and not seenEnemyIds[tell.sourceId] and run.boss == nil then
            latestTell = nil
            tellLabel.Text = "No active tell"
        end
    end

    function self.init()
        gui.Parent = player.PlayerGui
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
            elseif parent.Name == "CombatTell" then
                parent.OnClientEvent:Connect(function(snapshot: any)
                    if not UIState.isTellSnapshot(snapshot) then
                        return
                    end
                    latestTell = snapshot
                    tellLabel.Text = formatTell(snapshot, snapshot.duration)
                end)
            elseif parent.Name == "ActionRejected" then
                parent.OnClientEvent:Connect(function(snapshot: any)
                    if not UIState.isRejectSnapshot(snapshot) then
                        showReject("Action failed.", "invalid")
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
                        waitingLabel.Text = "Snapshot ready"
                        sanctuaryTitle.Text = "Sanctuary"
                        local expectedReject = "[" .. string.upper(cue) .. "] " .. copy
                        task.delay(2.5, function()
                            if rejectLabel.Text == expectedReject then
                                starterPowerRejectVisible = false
                                local powerId = if latestState ~= nil then latestState.powerId else nil
                                if UIState.chooseFlamePromptVisible(powerId, false) then
                                    waitingLabel.Text = "Choose Flame"
                                    sanctuaryTitle.Text = "Choose Flame"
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
            countdownText.Text = "Returning to Sanctuary..."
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

        UserInputService.InputBegan:Connect(function(input, processed)
            if processed then
                return
            end
            if not isActiveCombat() then
                return
            end
            if input.UserInputType == Enum.UserInputType.MouseButton1 then
                sendAction("Basic")
            elseif input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.ButtonB then
                sendAction("Dodge")
            elseif input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonX then
                sendAction("Parry")
            elseif input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.ButtonL1 then
                beginBlock()
            elseif input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.ButtonY then
                sendAction("Skill1")
            end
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

        task.spawn(function()
            while gui.Parent ~= nil do
                local serverTime = workspace:GetServerTimeNow()
                local state = latestState
                if state ~= nil then
                    local cooldownEndsAt = state.cooldownEndsAt
                    for actionId, button in pairs(actionButtons) do
                        local remaining = UIState.cooldownRemaining(serverTime, cooldownEndsAt, actionId)
                        if remaining > 0 then
                            button.Text = actionLabels[actionId] .. "\n" .. string.format("%.1f", remaining)
                        else
                            button.Text = actionLabels[actionId]
                        end
                        button.AutoButtonColor = remaining <= 0
                    end
                end
                local tell = latestTell
                if tell ~= nil then
                    local remaining = tell.duration - (serverTime - tell.startedAt)
                    if remaining > 0 then
                        tellLabel.Text = formatTell(tell, remaining)
                    else
                        tellLabel.Text = "No active tell"
                        latestTell = nil
                    end
                end
                local run = latestRun
                if run ~= nil and run.phase == "Cleared" then
                    local remaining = UIState.victoryCountdownRemaining(run.returnsAt, serverTime)
                    if skipPendingRunId == run.runId then
                        countdownTrack.Visible = false
                        skipButton.Visible = false
                        countdownText.Visible = true
                        countdownText.Text = "Returning to Sanctuary..."
                    elseif remaining == nil then
                        countdownTrack.Visible = false
                        skipButton.Visible = false
                        countdownText.Visible = true
                        countdownText.Text = "Waiting for server return deadline"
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
                        countdownText.Text = "Returning to Sanctuary..."
                        skipButton.Active = false
                        skipButton.Visible = false
                        if GuiService.SelectedObject == skipButton then
                            GuiService.SelectedObject = nil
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
                        latestRun = nil
                        stateRevisionAtClear = nil
                        skipPendingRunId = nil
                        victoryRecoveryAsked = false
                        victoryRecoveryGotState = false
                        victoryRecoveryGotRun = false
                        setSanctuary()
                        resultPanel.Visible = false
                        GuiService.SelectedObject = nil
                    elseif UIState.victoryRecoveryReturned(
                        victoryRecoveryAsked,
                        victoryRecoveryGotState,
                        victoryRecoveryGotRun,
                        os.clock() - victoryRecoveryStateAt
                    )
                    then
                        latestRun = nil
                        stateRevisionAtClear = nil
                        skipPendingRunId = nil
                        victoryRecoveryAsked = false
                        victoryRecoveryGotState = false
                        victoryRecoveryGotRun = false
                        setSanctuary()
                        resultPanel.Visible = false
                        GuiService.SelectedObject = nil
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
