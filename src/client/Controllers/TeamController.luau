--!strict
-- Climbing together: choosing a duo, trio or squad, waiting for the others, their health in the fight, and getting up
-- after a fall. The server decides all of it and writes it on the players; this only shows it and sends four requests.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Team = require(script.Parent.Team)
local TeamPanel = require(script.Parent.Parent.UI.TeamPanel)

local REMOTE_TIMEOUT = 10
local REFRESH = 0.2
-- The defeat screen has the first moments for itself.
local CARD_AFTER = 2.2
-- Without an answer from the server the button comes back.
local BUSY_SECONDS = 3

local function new()
    local player = Players.LocalPlayer
    local panel: TeamPanel.Handle? = nil
    local mayGather = false
    local run: { runId: string, phase: string, returnsAt: number? }? = nil
    local fellAt: number?, busyUntil = nil :: number?, 0
    local price: number? = nil
    local askedPrice = false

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
        send("StartRun", { modeId = mode })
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

    local function refresh()
        local shown = panel
        if not shown then
            return
        end
        local mode = player:GetAttribute("WaitMode")
        if mayGather and network() and (network() :: Instance):GetAttribute("Skills") == true and player:GetAttribute("RunId") == nil then
            shown.showLobby(if type(mode) == "string" then {
                mode = mode, count = tonumber(player:GetAttribute("WaitCount")) or 1, size = tonumber(player:GetAttribute("WaitSize")) or 2,
            } else nil)
        else
            shown.hideLobby()
        end

        local current = run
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
        shown.showCard(offerNow(), TeamPanel.lineText(standing, left), isBusy)
    end

    return {
        -- Slice0UI says when the Sanctuary has room for the buttons.
        offer = function(visible: boolean)
            if mayGather ~= visible then
                mayGather = visible
                refresh()
            end
        end,
        init = function() end,
        start = function()
            panel = TeamPanel.new(player:WaitForChild("PlayerGui"), {
                choose = choose,
                cancel = function()
                    choose("Cancel")
                end,
                getUp = function()
                    busyUntil = os.clock() + BUSY_SECONDS
                    send("Revive")
                    refresh()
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
                            if type(update) == "table" and type(update.runId) == "string" and type(update.phase) == "string" then
                                run = {
                                    runId = update.runId, phase = update.phase,
                                    returnsAt = if type(update.returnsAt) == "number" then update.returnsAt else nil,
                                }
                                if update.phase ~= "Defeat" then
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
