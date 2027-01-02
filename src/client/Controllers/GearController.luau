--!strict
-- Chests, armor, swords and what a level gives, on this screen. The server owns all of it: this shows what the server said,
-- sends one ID per press and plays the opening after the server took the Gold. Without the server's gear remotes
-- (the real game does not start them) it stays asleep and the old shop preview opens instead.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")

local ChestOpening = require(script.Parent.Parent.Effects.ChestOpening)
local GearModels = require(script.Parent.Parent.Art.GearModels)
local OthersGear = require(script.Parent.Parent.Effects.OthersGear)
local Gear = require(ReplicatedStorage.ASCEND.Gear)
local Trials = require(ReplicatedStorage.ASCEND.Trials)
local VictoryScreen = require(script.Parent.Parent.UI.VictoryScreen)
local GearLayout = require(script.Parent.Parent.UI.GearLayout)
local GearPanel = require(script.Parent.Parent.UI.GearPanel)
local GearState = require(script.Parent.Parent.UI.GearState)
local SwordModels = require(script.Parent.Parent.Art.SwordModels)
local Settings = require(script.Parent.Parent.UI.Settings)
local SettingsPanel = require(script.Parent.Parent.UI.SettingsPanel)
local HudChrome = require(script.Parent.Parent.UI.HudChrome)
local Theme = require(script.Parent.Parent.UI.Slice0UITheme)
local UIState = require(script.Parent.Parent.UI.Slice0UIState)

local REMOTE_TIMEOUT = 10
-- An answer that takes longer is lost. The next press asks again and the server never charges twice.
local ANSWER_SECONDS = 5
local LIMB_TIMEOUT = 20
local HUD = "ASCENDSlice0"

export type Shop = {
    ready: () -> boolean,
    -- `state` is the last StateChanged. Later ones arrive here by themselves.
    open: (state: any, onClosed: () -> ()) -> (),
    close: () -> (),
    -- Selects something for a controller, in the settings or in the shop.
    focus: () -> (),
    -- While this is true, nothing behind the settings may answer a key.
    inSettings: () -> boolean,
    -- The button in the Sanctuary and between floors, and what a press does.
    -- `hasShop` is false in the lobby, which has only the settings.
    offer: (visible: boolean, hasShop: boolean) -> (),
    onPress: (act: () -> ()) -> (),
}

local function new()
    local player = Players.LocalPlayer
    local view: GearPanel.Shown = {
        powerId = nil, skills = false, trials = {}, gold = 0, owned = {}, worn = nil, sword = nil, pending = nil, level = 1, xp = 0, xpToNextLevel = 0, maxMana = 0, message = nil, nextFloor = nil, isBreak = false,
    }
    local gui: ScreenGui? = nil
    local panel: GearPanel.Panel? = nil
    local entry: TextButton? = nil
    local settingsEntry: TextButton? = nil
    local settings: SettingsPanel.Panel? = nil
    local choosePower: RemoteEvent? = nil
    local requests: RemoteEvent? = nil
    local browsing: RemoteEvent? = nil
    local opened, openedAt = false, 0
    local whenClosed: (() -> ())? = nil
    local whenPressed: (() -> ())? = nil
    local offered, shopOffered = false, false
    local opening: ChestOpening.Handle? = nil
    local turning: RBXScriptConnection? = nil
    local asked = 0
    -- The number of the request that is waiting.
    local token: number? = nil

    local function render()
        if panel then
            panel.render(view)
        end
    end

    local function dressNow()
        local character = player.Character
        if character and not opening then
            GearModels.dress(character, view.worn)
            SwordModels.hold(character, view.sword)
        end
    end

    local function readGear()
        view.owned = GearState.readOwned(player:GetAttribute("OwnedArmor"))
        local worn = player:GetAttribute("WornArmor")
        view.worn = if type(worn) == "string" then worn else nil
        local sword = player:GetAttribute("WornSword")
        view.sword = if type(sword) == "string" then sword else nil
        -- These only change after a success, so an older "did not work" is not true any more.
        view.message = nil
        dressNow()
        render()
    end

    local function close()
        if not opened then
            return
        end
        opened = false
        view.message = nil
        if browsing then
            browsing:FireServer(false)
        end
        if turning then
            turning:Disconnect()
            turning = nil
        end
        if panel then
            panel.setVisible(false)
        end
        local callback = whenClosed
        whenClosed = nil
        if callback then
            callback()
        end
    end

    local function selectFirst()
        local shown = panel
        if shown and UserInputService:GetLastInputType().Name:find("Gamepad", 1, true) then
            local cards = shown.cards()
            for _, card in cards do
                if GuiService.SelectedObject == card.button then
                    return
                end
            end
            for _, card in cards do
                if card.action then
                    GuiService.SelectedObject = card.button
                    return
                end
            end
            GuiService.SelectedObject = cards[1].button
        end
    end

    -- Somebody picked up a controller. While a chest opens nothing is selected, because any press ends that scene.
    local function focus()
        if settings and settings.isOpen() then
            settings.focus()
        elseif opened and not opening and gui and gui.Enabled then
            selectFirst()
        elseif not opened and not opening and gui and gui.Enabled then
            GuiService.SelectedObject = if entry and entry.Visible then entry else nil
        end
    end

    -- How far the player is with earning each power.
    local function readTrials()
        for powerId, trial in Trials do
            local done = player:GetAttribute(trial.attribute)
            view.trials[powerId] = if type(done) == "number" then done else 0
        end
        if panel then
            panel.render(view)
        end
    end

    local function readState(state: any)
        for _, key in { "gold", "level", "xp", "xpToNextLevel", "maxMana" } do
            if type(state) == "table" and type(state[key]) == "number" then
                (view :: any)[key] = state[key]
            end
        end
        if type(state) == "table" then
            -- Somebody without a power gets one for a Limitless run and has none again after it.
            view.powerId = if type(state.powerId) == "string" then state.powerId else nil
            -- The server took the change of power.
            if view.pending ~= nil and view.pending == state.powerId then
                view.pending = nil
            end
        end
    end

    local function open(state: any, onClosed: () -> ())
        local shown = panel
        if opened or not shown then
            return
        end
        readState(state)
        opened, openedAt, whenClosed = true, os.clock(), onClosed
        view.message, view.isBreak = nil, player:GetAttribute("WaveBreak") == true
        render()
        local function updateTimer()
            local deadline = player:GetAttribute("TeamShopEndsAt")
            shown.setShopSeconds(if deadline ~= nil then GearState.shopSeconds(deadline, Workspace:GetServerTimeNow()) else nil)
        end
        updateTimer()
        shown.setVisible(true)
        if browsing then
            browsing:FireServer(true)
        end
        turning = RunService.PreRender:Connect(function()
            updateTimer()
            shown.turn(os.clock() - openedAt, view.owned, GuiService.ReducedMotionEnabled)
        end)
        selectFirst()
    end

    local function playOpening(armorId: string)
        local character, screen = player.Character, player:FindFirstChildOfClass("PlayerGui")
        if opening or not character or not screen then
            return
        elseif not GearModels.isReady(armorId) then
            -- Nothing to show yet. It is put on as soon as it is loaded.
            dressNow()
            return
        end
        local hud = screen:FindFirstChild(HUD)
        GearModels.undress(character)
        opening = ChestOpening.play(character, armorId, screen, function()
            opening = nil
            if hud and hud:IsA("ScreenGui") then
                hud.Enabled = true
            end
            dressNow()
            selectFirst()
        end)
        if opening then
            GuiService.SelectedObject = nil
            if hud and hud:IsA("ScreenGui") then
                hud.Enabled = false
            end
        else
            dressNow()
        end
    end

    -- The answer is the next StateChanged. A refusal says nothing here, so the wait ends by itself.
    local function usePower(id: string)
        local remote = choosePower
        if not remote or view.pending then
            return
        end
        view.pending, view.message = id, nil
        render()
        remote:FireServer({ powerId = id })
        task.delay(ANSWER_SECONDS, function()
            if view.pending == id then
                view.pending, view.message = nil, GearState.refusal(nil)
                render()
            end
        end)
    end

    local function ask(action: "Buy" | "Wear" | "Power", id: string)
        if action == "Power" then
            return usePower(id)
        end
        local remote = requests
        if not remote or view.pending then
            return
        end
        view.pending, view.message = id, nil
        asked += 1
        local mine = asked
        token = mine
        render()
        remote:FireServer({ action = action, id = id, token = mine })
        task.delay(ANSWER_SECONDS, function()
            if token == mine then
                token, view.pending = nil, nil
                view.message = GearState.refusal(nil)
                render()
            end
        end)
    end

    local function onAnswer(answer: any)
        local outcome = GearState.outcome(token, answer)
        if outcome == "Ignore" then
            return
        end
        token, view.pending = nil, nil
        if outcome == "Refuse" then
            view.message = GearState.refusal(answer.reason)
        elseif outcome == "Open" and opened then
            local chest = Gear.chestById(answer.id)
            if chest then
                playOpening(chest.armorId)
            end
        end
        render()
    end

    local function onState(state: any)
        readState(state)
        render()
    end

    local function placeEntry()
        local button, screen = entry, gui
        if button and screen then
            local size = screen.AbsoluteSize
            local hud = Theme.sanctuaryHud(size.X, size.Y, Settings.scale()) :: any
            local at, place = GearLayout.entries(size.X, size.Y, hud)
            if view.nextFloor then
                at = GearLayout.gateEntry(size.X, Theme.victoryLayout(size.X, size.Y).skip)
                screen.DisplayOrder = VictoryScreen.displayOrder() + 2
            else
                screen.DisplayOrder = 10
            end
            button.Position = UDim2.fromOffset(at.x, at.y)
            button.Size = UDim2.fromOffset(at.w, at.h)
            local compactShop = at.w < (if view.nextFloor then 82 else 146)
            button.Text = if view.nextFloor and at.w >= 82 and UserInputService:GetLastInputType().Name:find("Gamepad", 1, true) then "Shop [X]"
                elseif compactShop then "Shop"
                elseif not view.nextFloor then "Shop & Powers"
                elseif UserInputService.KeyboardEnabled and Settings.actionOf(GearLayout.KEY) == nil then `Shop [{GearLayout.KEY}]`
                else "Shop"
            button.TextSize = if compactShop then 14 else 13
            local shopIcon = button:FindFirstChild("ShopIcon")
            if shopIcon and shopIcon:IsA("Frame") then
                shopIcon.Visible = at.w >= 96
            end
            local other = settingsEntry
            if other then
                local compactSet = place.w < 88
                other.Text = if compactSet then "Set" else "Settings"
                other.TextSize = 13
                other.Position = UDim2.fromOffset(place.x, place.y)
                other.Size = UDim2.fromOffset(place.w, place.h)
                local gearIcon = other:FindFirstChild("GearIcon")
                if gearIcon and gearIcon:IsA("Frame") then
                    gearIcon.Visible = not compactSet
                end
            end
        end
    end

    -- The shop, a chest that opens and the settings make way for a fight or a gate.
    local function makeWay()
        if opening then
            opening.finish()
        end
        if settings then
            settings.close()
        end
        close()
    end

    local function onRun(run: any)
        -- A fight never waits for a menu. Between two waves of Limitless there is none.
        local isBreak = player:GetAttribute("WaveBreak") == true and type(run) == "table" and type(run.enemies) == "table" and #run.enemies == 0
        if type(run) == "table" and (run.phase == "Combat" or run.phase == "Boss") and not isBreak then
            makeWay()
        end
        local between = type(run) == "table" and type(run.floor) == "number" and UIState.betweenFloors(run.phase, run.returnsAt) and run.floor < UIState.LAST_FLOOR
        view.nextFloor = if between then run.floor + 1 else nil
        placeEntry()
        render()
    end

    -- What listens to the limbs of the body the player has now.
    local limbs: RBXScriptConnection? = nil

    -- A new body arrives part by part, and Roblox can swap a limb later. Armor needs all of them, and the new ones.
    local function onCharacter(character: Model)
        -- Late news of a body that is already replaced.
        if player.Character ~= character then
            return
        end
        local isFitting = false
        local function fit()
            if isFitting then
                return
            end
            isFitting = true
            task.defer(function()
                isFitting = false
                if player.Character == character and GearModels.hasLimbs(character) then
                    dressNow()
                end
            end)
        end
        if limbs then
            limbs:Disconnect()
        end
        limbs = character.ChildAdded:Connect(function(child)
            if child:IsA("BasePart") then
                fit()
            end
        end)
        fit()
        task.delay(LIMB_TIMEOUT, function()
            -- A body that never gets complete wears what fits on it.
            if player.Character == character and not GearModels.hasLimbs(character) then
                dressNow()
            end
        end)
    end

    local function build()
        local screen = Instance.new("ScreenGui")
        screen.Name = "ASCENDGear"
        screen.ResetOnSpawn = false
        screen.DisplayOrder = 10
        screen.Parent = player:WaitForChild("PlayerGui")
        gui = screen
        local function polishCornerButton(target: TextButton, accentBar: boolean)
            local restColor = if accentBar then Color3.fromRGB(22, 18, 34) else Color3.fromRGB(18, 15, 26)
            local hoverColor = if accentBar then Color3.fromRGB(38, 32, 56) else Color3.fromRGB(32, 27, 46)
            target.BackgroundColor3 = restColor
            target.BackgroundTransparency = 0.08
            target.BorderSizePixel = 0
            local corner = target:FindFirstChildOfClass("UICorner")
            if corner == nil then
                corner = Instance.new("UICorner")
                corner.Parent = target
            end
            (corner :: UICorner).CornerRadius = UDim.new(0, 8)
            local stroke = Instance.new("UIStroke")
            stroke.Color = if accentBar then Color3.fromRGB(118, 102, 148) else Color3.fromRGB(82, 74, 106)
            stroke.Thickness = 1.2
            stroke.Transparency = if accentBar then 0.25 else 0.38
            stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
            stroke.Parent = target
            if accentBar then
                local bar = Instance.new("Frame")
                bar.Name = "Accent"
                bar.AnchorPoint = Vector2.new(0, 0.5)
                bar.Position = UDim2.new(0, 5, 0.5, 0)
                bar.Size = UDim2.new(0, 3, 0.56, 0)
                bar.BackgroundColor3 = Color3.fromRGB(240, 110, 46)
                bar.BorderSizePixel = 0
                bar.Active = false
                local barCorner = Instance.new("UICorner")
                barCorner.CornerRadius = UDim.new(0, 2)
                barCorner.Parent = bar
                bar.Parent = target
            end
            target.MouseEnter:Connect(function()
                target.BackgroundColor3 = hoverColor
            end)
            target.MouseLeave:Connect(function()
                target.BackgroundColor3 = restColor
            end)
            target.SelectionGained:Connect(function()
                target.BackgroundColor3 = hoverColor
            end)
            target.SelectionLost:Connect(function()
                target.BackgroundColor3 = restColor
            end)
        end

        local button = Instance.new("TextButton")
        button.Name = "OpenChests"
        button.Selectable = true
        button.Visible = shopOffered
        button.TextXAlignment = Enum.TextXAlignment.Center
        Theme.styleButton(button, "lilac")
        HudChrome.applyCraftedButton(button, "utility", { accent = "gold" })
        HudChrome.paintShopIcon(button)
        local shopPad = Instance.new("UIPadding")
        shopPad.PaddingLeft = UDim.new(0, 22)
        shopPad.PaddingRight = UDim.new(0, 6)
        shopPad.Parent = button
        button.Parent = screen
        button.Activated:Connect(function()
            if whenPressed then
                whenPressed()
            end
        end)
        entry = button
        local other = Instance.new("TextButton")
        other.Name = "OpenSettings"
        other.Text = "Settings"
        other.Selectable = true
        other.Visible = offered
        other.TextXAlignment = Enum.TextXAlignment.Center
        Theme.styleButton(other, "lilac")
        HudChrome.applyCraftedButton(other, "utility", { accent = "slate" })
        HudChrome.paintGearIcon(other)
        local setPad = Instance.new("UIPadding")
        setPad.PaddingLeft = UDim.new(0, 20)
        setPad.PaddingRight = UDim.new(0, 4)
        setPad.Parent = other
        other.Parent = screen
        local made = SettingsPanel.new(screen, function()
            -- Back to where the controller came from, unless a run started.
            if other.Visible and UserInputService:GetLastInputType().Name:find("Gamepad", 1, true) then
                GuiService.SelectedObject = other
            end
        end)
        settings = made
        other.Activated:Connect(function()
            made.open()
        end)
        settingsEntry = other
        Settings.onChanged(function()
            render()
            placeEntry()
        end)
        screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeEntry)
        placeEntry()
        local shown = GearPanel.new(screen, ask, close)
        shown.hideNow()
        panel = shown
        -- Goes away together with the HUD: in story scenes, while a chest opens and on the way through a gate.
        local hud = player.PlayerGui:WaitForChild(HUD, REMOTE_TIMEOUT)
        if hud and hud:IsA("ScreenGui") then
            hud:GetPropertyChangedSignal("Enabled"):Connect(function()
                screen.Enabled = hud.Enabled
            end)
            screen.Enabled = hud.Enabled
        end
    end

    local function connect()
        local ascend = ReplicatedStorage:WaitForChild("ASCEND", REMOTE_TIMEOUT)
        local network = ascend and ascend:WaitForChild("Network", REMOTE_TIMEOUT)
        if not network then
            return
        end
        -- The folder arrives complete, so a remote that is missing now is not coming.
        local request, answer = network:WaitForChild("GearRequest", 2), network:FindFirstChild("GearAnswer")
        local state, run = network:FindFirstChild("StateChanged"), network:FindFirstChild("RunChanged")
        if not (request and request:IsA("RemoteEvent") and answer and answer:IsA("RemoteEvent")
            and state and state:IsA("RemoteEvent") and run and run:IsA("RemoteEvent")) then
            return
        end
        build()
        requests = request
        local browse = network:FindFirstChild("GearBrowse")
        if browse and browse:IsA("RemoteEvent") then
            browsing = browse
        end
        local power = network:FindFirstChild("ChoosePower")
        if power and power:IsA("RemoteEvent") then
            choosePower = power
        end
        view.skills = network:GetAttribute("Skills") == true
        render()
        answer.OnClientEvent:Connect(onAnswer)
        state.OnClientEvent:Connect(onState)
        run.OnClientEvent:Connect(onRun)
        player:GetAttributeChangedSignal("OwnedArmor"):Connect(readGear)
        player:GetAttributeChangedSignal("WornArmor"):Connect(readGear)
        player:GetAttributeChangedSignal("WornSword"):Connect(readGear)
        for _, trial in Trials do
            player:GetAttributeChangedSignal(trial.attribute):Connect(readTrials)
        end
        readTrials()
        player.CharacterAdded:Connect(onCharacter)
        -- The player's own look can change the size of the body after that.
        player.CharacterAppearanceLoaded:Connect(onCharacter)
        local device = ""
        UserInputService.LastInputTypeChanged:Connect(function(input)
            if view.nextFloor then placeEntry() end
            -- The power cards name the buttons of the device in use. A mouse that moves and clicks is still the same one.
            local now = Theme.inputKind(input.Name)
            if now ~= device then
                device = now
                if opened and view.skills then render() end
            end
        end)
        UserInputService.InputBegan:Connect(function(input, processed)
            -- Use the touch button's path only during the between-floor offer.
            if input.KeyCode == Enum.KeyCode.ButtonX and view.nextFloor and offered and not opened
                and not opening and gui and gui.Enabled and not processed and not UserInputService:GetFocusedTextBox()
                and not (settings and settings.isOpen()) and whenPressed then
                whenPressed()
            elseif input.KeyCode == Enum.KeyCode.ButtonB and settings and settings.isOpen() then
                settings.close()
            elseif opened and not opening and input.KeyCode == Enum.KeyCode.ButtonB then
                close()
            end
        end)
        readGear()
        if player.Character then
            onCharacter(player.Character)
        end
        OthersGear.start(Players, player, {
            hasLimbs = GearModels.hasLimbs, dress = GearModels.dress, hold = SwordModels.hold,
            later = function(act)
                task.defer(act)
            end,
        })
    end

    local shop: Shop = {
        ready = function()
            return requests ~= nil
        end,
        open = open,
        close = close,
        focus = focus,
        inSettings = function()
            return settings ~= nil and settings.isOpen()
        end,
        offer = function(visible: boolean, hasShop: boolean)
            offered, shopOffered = visible, visible and hasShop
            if entry then
                entry.Visible = shopOffered
            end
            if settingsEntry then
                settingsEntry.Visible = visible and not view.nextFloor
            end
        end,
        onPress = function(act: () -> ())
            whenPressed = act
        end,
    }
    return {
        shop = shop,
        makeWay = makeWay,
        init = function() end,
        start = function()
            task.spawn(connect)
        end,
    }
end

return table.freeze({ new = new })
