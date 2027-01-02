--!strict
-- The lobby and climbing together: choosing how to play, waiting for the others, their health in the fight, and getting up
-- after a fall. The server decides all of it and writes it on the players; this only shows it and sends four requests.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Admin = require(script.Parent.Admin)
local BoonController = require(script.Parent.BoonController)
local Limitless = require(script.Parent.Limitless)
local PrologueController = require(script.Parent.PrologueController)
local SkipAhead = require(script.Parent.SkipAhead)
local Store = require(script.Parent.Store)
local Team = require(script.Parent.Team)
local BayStep = require(script.Parent.Parent.Effects.BayStep)
local ModeGates = require(script.Parent.Parent.Effects.ModeGates)
local SafeGlow = require(script.Parent.Parent.Effects.SafeGlow)
local ModeScreen = require(script.Parent.Parent.UI.ModeScreen)
local TravelScreen = require(script.Parent.Parent.UI.TravelScreen)
local TeamPanel = require(script.Parent.Parent.UI.TeamPanel)
local Modes = require(ReplicatedStorage.ASCEND.Modes)

local REMOTE_TIMEOUT = 10
local REFRESH = 0.2
-- Hidden during a scene.
local HUD = "ASCENDSlice0"
-- The defeat screen has the first moments for itself.
local CARD_AFTER = 2.2
-- How long it says that Roblox could not take them anywhere.
local FAILED_SECONDS = 3
-- Without an answer from the server the button comes back.
local BUSY_SECONDS = 3

local function new()
    local player = Players.LocalPlayer
    local panel: TeamPanel.Handle? = nil
    local modes: ModeScreen.Handle? = nil
    local gates = ModeGates.new(Modes.list, Modes.gateAt)
    -- The gate the player walked into. They have to step out before it opens the screen again.
    local atGate: string? = nil
    local atShop = false
    -- The spots of the Bastion. A server with the lobby of before has none.
    local spots = BayStep.new()
    local store: Store.Handle? = nil
    local boons: BoonController.Handle? = nil
    local prologue: PrologueController.Handle? = nil
    local limitless: Limitless.Handle? = nil
    local admin: Admin.Handle? = nil
    local skip: SkipAhead.Handle? = nil
    local mayGather = false
    local run: TeamPanel.Run? = nil
    local revisions: { [string]: number } = {}
    local fellAt: number?, busyUntil = nil :: number?, 0
    local price: number? = nil
    local askedPrice = false
    local travel: TravelScreen.Handle? = nil
    local failures, failedUntil = 0, 0
    -- "Again" takes the same number of players. After a trip the server knows how many that was.
    local lastLimitless: string? = nil
    -- Slice0UI has the shop.
    local openShop: (() -> ())? = nil
    local isShopping = false
    local hadWaiting = false

    local function network(): Instance?
        local ascend = ReplicatedStorage:FindFirstChild("ASCEND")
        return ascend and ascend:FindFirstChild("Network")
    end
    local function send(name: string, ...: any)
        local folder = network()
        local remote = folder and folder:FindFirstChild(name)
        if remote and remote:IsA("RemoteEvent") then
            remote:FireServer(...)
        end
    end
    local function choose(mode: string)
        local picked = Modes.get(mode)
        if picked and picked.world == "Limitless" then
            lastLimitless = mode
        end
        send("StartRun", { modeId = mode })
    end

    -- The server has teams and the player stands in the lobby with nothing else open.
    local function mayPick(): boolean
        local folder = network()
        return mayGather and folder ~= nil and folder:GetAttribute("Skills") == true and player:GetAttribute("RunId") == nil
            and player:GetAttribute("Room") ~= "Sanctuary"
    end

    -- In the hall of the campaign, with a power and nothing else on the screen.
    -- Hidden during the first-time pre-lobby prologue so players walk the gate or click Skip Tutorial.
    local function isInHall(): boolean
        if player:GetAttribute("PrologueStage") ~= nil then
            return false
        end
        local hud = player.PlayerGui:FindFirstChild(HUD)
        return mayGather and player:GetAttribute("Room") == "Sanctuary" and player:GetAttribute("RunId") == nil
            and hud ~= nil and hud:IsA("ScreenGui") and hud.Enabled
    end

    local function offerNow(): TeamPanel.Offer?
        local folder = network()
        local product = folder and tonumber(folder:GetAttribute("ReviveProduct")) or 0
        local isFree = folder ~= nil and folder:GetAttribute("ReviveFree") == true
        if product == 0 and not isFree then
            return nil
        end
        if product ~= 0 and not askedPrice then
            askedPrice = true
            task.spawn(function()
                local ok, info = pcall(function()
                    return MarketplaceService:GetProductInfoAsync(product, Enum.InfoType.Product)
                end)
                price = if ok and type(info) == "table" then tonumber(info.PriceInRobux) else nil
            end)
        end
        return { credits = tonumber(player:GetAttribute("Revives")) or 0, isFree = isFree, price = price }
    end

    -- Watches a teammate while the own body lies there. The new body gets the camera by itself.
    local function watchMate(mates: { Player })
        local camera = Workspace.CurrentCamera
        if not camera or camera.CameraType == Enum.CameraType.Scriptable then
            return
        end
        local first: Humanoid? = nil
        for _, mate in mates do
            local humanoid = mate.Character and mate.Character:FindFirstChildOfClass("Humanoid")
            if humanoid and mate:GetAttribute("Fallen") ~= true then
                if camera.CameraSubject == humanoid then
                    return
                end
                first = first or humanoid
            end
        end
        if first then
            camera.CameraSubject = first
        end
    end

    -- What Roblox does between the places of the game, see PlacesWiring.
    local function showTravel()
        local folder, screen = network(), travel
        if not folder or not screen then
            return
        end
        local failed = tonumber(player:GetAttribute("CrossingFailed")) or 0
        if failed ~= failures then
            failures, failedUntil = failed, os.clock() + FAILED_SECONDS
        end
        screen.show(TravelScreen.words({
            place = folder:GetAttribute("Place") :: any, room = player:GetAttribute("Room") :: any, crossing = player:GetAttribute("Crossing") :: any,
            isPlaying = player:GetAttribute("Wave") ~= nil, isOver = player:GetAttribute("WaveResult") ~= nil, hasFailed = os.clock() < failedUntil,
            count = tonumber(player:GetAttribute("WaitCount")), size = tonumber(player:GetAttribute("WaitSize")),
        }))
    end

    local function nameOf(id: any): string?
        local other = if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
        return if other then other.DisplayName else nil
    end

    local function readWaiting(mode: any): TeamPanel.Waiting?
        if type(mode) ~= "string" then
            return nil
        end
        local known = Modes.get(mode)
        local asks = player:GetAttribute("WaitAsks")
        local door = player:GetAttribute("WaitDoor")
        local asker = nameOf(asks)
        return {
            mode = if known then known.name else mode, count = tonumber(player:GetAttribute("WaitCount")) or 1, size = tonumber(player:GetAttribute("WaitSize")) or 2,
            isLocked = player:GetAttribute("WaitLocked") == true, isOwner = player:GetAttribute("WaitOwner") == player.UserId,
            owner = nameOf(player:GetAttribute("WaitOwner")), door = if type(door) == "string" then door else nil,
            asks = if asker then { id = asks :: number, name = asker } else nil,
        }
    end

    -- For the signs: the open team of each spot, else a private one.
    local function teamLines(): { [string]: string }
        local lines: { [string]: string } = {}
        local isOpen: { [string]: boolean } = {}
        for _, other in Players:GetPlayers() do
            local mode = other:GetAttribute("WaitMode")
            if type(mode) == "string" and other:GetAttribute("WaitOwner") == other.UserId and not isOpen[mode] then
                isOpen[mode] = other:GetAttribute("WaitLocked") ~= true
                lines[mode] = `{other:GetAttribute("WaitCount")} of {other:GetAttribute("WaitSize")} · {if isOpen[mode] then "Open" else "Private"}`
            end
        end
        return lines
    end

    local function refresh()
        showTravel()
        local shown = panel
        if not shown then
            return
        end
        local mode = player:GetAttribute("WaitMode")
        local waiting = readWaiting(mode)
        local picker = modes
        if picker then
            local shop = store
            if not mayPick() then
                if picker.isOpen() then
                    picker.close()
                end
                if shop and shop.isOpen() then
                    shop.close()
                end
            end
            picker.setWaiting(if waiting then {
                mode = waiting.mode, count = waiting.count, size = waiting.size, text = TeamPanel.lobbyText(waiting),
            } else nil)
            -- The lock and the door are in the row under it.
            if waiting and not hadWaiting and picker.isOpen() then
                picker.close()
            end
            hadWaiting = waiting ~= nil
            gates.show(mayPick())
            gates.setTeams(teamLines())
            local bay, isThere = gates.atBay(player.Character)
            local isBusy = picker.isOpen() or (shop ~= nil and shop.isOpen())
            local now = os.clock()
            local wish = spots.step(now, {
                isHere = isThere and mayPick(), isBusy = isBusy, bay = bay, waiting = if type(mode) == "string" then mode else nil,
            })
            if wish then
                choose(wish)
            end
            -- It stays lit under whoever waits on it.
            gates.fill(bay, if bay ~= nil and bay == mode then 1 else spots.share(now))
            local gate = gates.at(player.Character)
            if gate ~= atGate then
                atGate = gate
                if gate and not waiting and not picker.isOpen() and not (shop and shop.isOpen()) then
                    picker.open(gate)
                end
            end
            if shop and shop.isThere() then
                picker.setStore(true)
                local isNear = gates.atShop(player.Character)
                if isNear ~= atShop then
                    atShop = isNear
                    if isNear and mayPick() and not picker.isOpen() and not shop.isOpen() then
                        shop.open()
                    end
                end
            end
        end
        if waiting and mayPick() and not (picker and picker.isOpen()) then
            shown.showLobby(waiting)
        elseif isInHall() and player:GetAttribute("Practice") ~= true then
            -- In practice the attacks are down there.
            local reason = player:GetAttribute("HallWait")
            shown.showHall(if type(reason) == "string" then reason else nil, tonumber(player:GetAttribute("Checkpoint")), player:GetAttribute("StartsFresh") == true)
        else
            shown.hideLobby()
        end

        local waves = limitless
        if waves then
            waves.refresh(mayPick() and not waiting and not (picker and picker.isOpen()) and not (store and store.isOpen()), isShopping)
        end
        if boons then
            boons.refresh(isShopping, waves ~= nil and waves.isChoosing())
        end

        local current = run
        if prologue then
            prologue.refresh(if current then current.floor else 0)
        end
        if admin and skip then
            local hud = player.PlayerGui:FindFirstChild(HUD)
            local isClimbing = current ~= nil and current.floor > 0 and player:GetAttribute("RunId") == current.runId
                and (current.phase == "Combat" or current.phase == "Boss" or current.phase == "Cleared")
            local hasRoom = isClimbing and not isShopping and hud ~= nil and hud:IsA("ScreenGui") and hud.Enabled
            admin.refresh(if hasRoom then (current :: TeamPanel.Run).floor else nil)
            skip.refresh(hasRoom and (current :: TeamPanel.Run).phase ~= "Cleared")
        end
        local mates = Team.mates()
        local rows: { TeamPanel.Mate } = {}
        local standing = 0
        for index, mate in mates do
            local fallen = mate:GetAttribute("Fallen") == true
            standing += if fallen then 0 else 1
            if index <= 3 then
                table.insert(rows, {
                    name = mate.DisplayName, fallen = fallen,
                    health = tonumber(mate:GetAttribute("Health")) or 0, maxHealth = tonumber(mate:GetAttribute("MaxHealth")) or 1,
                })
            end
        end
        shown.showMates(rows)

        local isHeld = current ~= nil and current.phase == "Defeat" and player:GetAttribute("RunId") == current.runId
        local left = if current and current.returnsAt then current.returnsAt - Workspace:GetServerTimeNow() else nil
        local isBusy = os.clock() < busyUntil
        if not TeamPanel.showsCard(isHeld, #mates, left, isBusy) then
            fellAt = nil
            shown.hideCard()
            return
        end
        fellAt = fellAt or os.clock()
        if os.clock() - (fellAt :: number) < CARD_AFTER then
            return
        end
        watchMate(mates)
        shown.showCard(offerNow(), TeamPanel.lineText(standing, left, current ~= nil and current.floor == 0), isBusy)
    end

    return {
        -- Slice0UI says when the Sanctuary has room for the buttons.
        offer = function(visible: boolean)
            if mayGather ~= visible then
                mayGather = visible
                refresh()
            end
        end,
        -- The shop between two waves: how to open it, and whether it is open.
        onShop = function(open: () -> ())
            openShop = open
        end,
        setShopping = function(isOpen: boolean)
            if isShopping ~= isOpen then
                isShopping = isOpen
                refresh()
            end
        end,
        -- Opens the mode screen. False when this server has only the plain way in.
        pick = function(modeId: string?): boolean
            local picker = modes
            if not picker or not mayPick() then
                return false
            end
            -- Behind the open store the press is used up and does nothing.
            if not picker.isOpen() and not (store and store.isOpen()) then
                picker.open(modeId)
                refresh()
            end
            return true
        end,
        hasScreen = function(): boolean
            return (modes ~= nil and modes.isOpen()) or (store ~= nil and store.isOpen()) or (boons ~= nil and boons.isOpen()) or (limitless ~= nil and (limitless.hasResult() or limitless.isChoosing()))
        end,
        init = function() end,
        start = function()
            SafeGlow.start()
            local playerGui = player:WaitForChild("PlayerGui")
            store = Store.start(playerGui)
            boons = BoonController.start(playerGui)
            prologue = PrologueController.start(playerGui)
            admin = Admin.start(playerGui)
            skip = SkipAhead.start(playerGui)
            travel = TravelScreen.new(playerGui)
            limitless = Limitless.start(playerGui, {
                again = function()
                    local last = Modes.get(lastLimitless or player:GetAttribute("WaveMode"))
                    choose(if last and last.world == "Limitless" then last.id else "Limitless")
                end,
                choosePower = function(powerId)
                    send("ChoosePower", { powerId = powerId })
                end,
                shop = function()
                    if openShop then
                        openShop()
                    end
                end,
                goOn = function()
                    if run then
                        send("SkipReturn", { runId = run.runId })
                    end
                end,
            })
            modes = ModeScreen.new(playerGui, Modes.list, Modes.pictures :: any, {
                choose = choose,
                cancel = function()
                    choose("Cancel")
                end,
                store = function()
                    if modes and store and mayPick() then
                        modes.close()
                        store.open()
                    end
                end,
            })
            panel = TeamPanel.new(playerGui, {
                act = choose,
                cancel = function()
                    choose("Cancel")
                end,
                getUp = function()
                    busyUntil = os.clock() + BUSY_SECONDS
                    send("Revive")
                    refresh()
                end,
                startFresh = function(isFresh)
                    choose(if isFresh then "Fresh" else "Checkpoint")
                end,
                leave = function()
                    if run then
                        send("SkipReturn", { runId = run.runId })
                    end
                end,
            })
            task.spawn(function()
                while true do
                    refresh()
                    task.wait(REFRESH)
                end
            end)
            task.spawn(function()
                while true do
                    local ascend = ReplicatedStorage:WaitForChild("ASCEND", REMOTE_TIMEOUT)
                    local folder = ascend and ascend:WaitForChild("Network", REMOTE_TIMEOUT)
                    local event = folder and folder:WaitForChild("RunChanged", REMOTE_TIMEOUT)
                    if event and event:IsA("RemoteEvent") then
                        event.OnClientEvent:Connect(function(update: any)
                            local newer = TeamPanel.readRun(revisions, update)
                            if newer then
                                run = newer
                                if newer.phase ~= "Defeat" then
                                    busyUntil = 0
                                end
                                refresh()
                            end
                        end)
                        return
                    end
                    task.wait(5)
                end
            end)
        end,
    }
end

return table.freeze({ new = new })
