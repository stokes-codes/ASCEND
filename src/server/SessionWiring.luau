--!strict
-- Staged C23 composition. Bootstrap remains responsible for the activation decision.
local Players = game:GetService("Players")
local root = game:GetService("ReplicatedStorage").ASCEND
local TowerWiring = require(script.Parent.TowerWiring)
local StarterPower = require(script.Parent.Powers.StarterPower)
local SessionRequestAdapter = require(script.Parent.Network.SessionRequestAdapter)
local SnapshotRequestAdapter = require(script.Parent.Network.SnapshotRequestAdapter)
local FirstRun = require(root.FirstRun)
local Places = require(root.Places)
local Skills = require(root.Skills)
local Trials = require(root.Trials)
local Services = require(script.Parent.ServiceTypes)

type Dependencies = {
    data: Services.DataService,
    progression: Services.ProgressionService,
    grantEncounterRewards: (Player, string, number, number) -> Services.Result,
    -- Level and armor. Optional: only the play copy has armor.
    getBoost: ((Player) -> { dealt: number, taken: number, blade: number? })?,
    -- Skills that open with levels, and changing the power. Optional: only the play copy has them.
    skills: boolean?,
    -- Brings progress from one place to the next. Without it the lobby, the tower and the arena are one place.
    carry: {
        leave: (player: Player) -> boolean,
        arrive: (player: Player) -> boolean,
    }?,
    -- Optional explicit role enforced by mode-specific Rojo targets (Tower / Limitless).
    forcedRole: Places.Role?,
}

local function create(deps: Dependencies)
    assert(not root:FindFirstChild("Network"), "ASCEND.Network already exists")
    local network = Instance.new("Folder")
    network.Name = "Network"
    local function event(name: string): RemoteEvent
        local remote = Instance.new("RemoteEvent")
        remote.Name = name
        remote.Parent = network
        return remote
    end

    local stack: typeof(TowerWiring.create({} :: TowerWiring.Dependencies))
    local function levelOf(player: Player): number
        local profile = deps.data.GetProfile(player)
        return if profile then profile.level else 1
    end
    local power = StarterPower.new(if deps.skills then {
        level = levelOf,
        isInRun = function(player: Player): boolean
            return stack.isInRun(player)
        end,
        trials = Trials :: any,
        onTrial = function(player: Player, powerId: string, done: number)
            player:SetAttribute(Trials[powerId].attribute, done)
        end,
    } else nil)
    -- The client shows skills and the change of power only when the server has them.
    network:SetAttribute("Skills", deps.skills == true)
    local onReturned: ((Player) -> ())? = nil
    local boons = if deps.skills then require(script.Parent.BoonWiring).create({ network = network }) else nil
    local activeRole: Places.Role = deps.forcedRole or Places.roleOf(game.PlaceId)
    local hostsPrologue = deps.carry == nil or activeRole == "Whole" or activeRole == "Lobby"
    local prologue = if deps.skills and hostsPrologue then require(script.Parent.PrologueWiring).create({
        network = network,
        hasPower = function(player: Player): boolean
            return power.GetPower(player) ~= nil
        end,
        onGraduate = function(player: Player)
            stack.graduateToLobby(player)
        end,
    }) else nil
    stack = TowerWiring.create({
        data = deps.data, progression = deps.progression, getPower = power.GetPower,
        getBoost = deps.getBoost,
        getBoon = if boons then boons.service.GetModifier else nil,
        boons = if boons then {
            offer = function(player: Player, mode: "Campaign" | "Limitless", targetFloor: number, targetWave: number)
                boons.service.Offer(player, mode, targetFloor, targetWave)
            end,
            activate = boons.service.ActivateNext,
            expire = boons.service.ExpireActive,
            clear = boons.service.Clear,
        } else nil,
        isLearning = if prologue then prologue.service.IsLearning else nil,
        prologue = if prologue then {
            onJoin = function(player: Player): boolean
                local profile = deps.data.GetProfile(player)
                return prologue.service.OnJoin(player, FirstRun.isNew(profile), power.GetPower(player) ~= nil) ~= "Done"
            end,
            isActive = prologue.service.IsActive,
            onFloorCleared = prologue.service.OnFloorCleared,
        } else nil,
        getSkills = if deps.skills then function(player: Player)
            return Skills.open(power.GetPower(player), levelOf(player))
        end else nil,
        picks = if deps.skills then { powers = Skills.powers :: any, open = Skills.first } else nil,
        onDeed = if deps.skills then power.Deed else nil,
        getLevel = if deps.skills then levelOf else nil,
        grantEncounterRewards = deps.grantEncounterRewards,
        CombatAction = event("CombatAction"), CombatTell = event("CombatTell"),
        StateChanged = event("StateChanged"), ActionRejected = event("ActionRejected"),
        RunChanged = event("RunChanged"), SkipReturn = event("SkipReturn"),
        ChooseEnding = if deps.skills then event("ChooseEnding") else nil,
        Revive = if deps.skills then event("Revive") else nil,
        SkipFloor = if deps.skills then event("SkipFloor") else nil,
        SkipAhead = if deps.skills then event("SkipAhead") else nil,
        network = network,
        onReturned = function(player: Player)
            if onReturned then onReturned(player) end
        end,
        -- For the closing scene and the Keeper. The count tells two equal answers apart. Not saved.
        onEnding = if deps.skills then function(player: Player, choice: string)
            player:SetAttribute("Ending", choice)
            player:SetAttribute("Endings", (tonumber(player:GetAttribute("Endings")) or 0) + 1)
        end else nil,
    })
    local places = if deps.skills then require(script.Parent.PlacesWiring).create({
        network = network, begin = stack.tower.BeginRun, carry = deps.carry, forcedRole = deps.forcedRole,
        isReady = function(player: Player): boolean
            return stack.combat.service.GetCombatState(player) ~= nil
        end,
        isAway = function(player: Player): boolean
            return stack.isInRun(player) or stack.isInHall(player)
        end,
    }) else nil
    onReturned = if places then places.onReturned else nil
    -- The same request picks the power of a Limitless run.
    local choosing = table.clone(power)
    choosing.ChoosePower = function(player: Player, powerId: string)
        local inLimitless = stack.choosePower(player, powerId)
        if inLimitless then
            return inLimitless
        end
        local res = power.ChoosePower(player, powerId)
        if res.ok and prologue then
            prologue.service.OnPowerChosen(player)
        end
        return res
    end
    local startRun: (Player, string) -> any = if places then places.startRun :: any else stack.tower.BeginRun :: any
    local requests = {
        ChoosePower = event("ChoosePower"), StartRun = event("StartRun"),
        RequestRejected = event("RequestRejected"), power = choosing,
        startRun = (function(player: Player, modeId: string): any
            if prologue and prologue.service.IsActive(player) then
                return { ok = false, reason = "WrongPhase" }
            end
            -- No way to play, only where the next climb begins.
            if modeId == "Fresh" or modeId == "Checkpoint" then
                return { ok = stack.startFresh(player, modeId == "Fresh").ok }
            end
            return startRun(player, modeId)
        end) :: any, publish = stack.combat.publish,
    }
    local requestSnapshot = event("RequestSnapshot")

    local disconnect: (() -> ())? = nil
    local disconnectSnapshots: (() -> ())? = nil
    local joined: RBXScriptConnection? = nil
    local components = table.clone(stack.components)
    -- The Robux shop. Its remote has to be in the folder before that is published.
    local shop = if deps.skills then require(script.Parent.StoreWiring).create({ network = network }) else nil
    if shop then
        table.insert(components, shop.component)
    end
    if boons then
        table.insert(components, boons.component)
    end
    if prologue then
        table.insert(components, prologue.component)
    end
    if places then
        table.insert(components, places.component)
    end
    table.insert(components, {
        name = "SessionRequests",
        init = function()
            assert(not root:FindFirstChild("Network"), "ASCEND.Network already exists")
        end,
        start = function()
            assert(not disconnect and not root:FindFirstChild("Network"), "Session already bound")
            disconnect = SessionRequestAdapter.bind(requests)
            disconnectSnapshots = SnapshotRequestAdapter.bind(requestSnapshot, stack.combat.publish, stack.publishRun)
            -- Publish the folder only after all handlers are listening.
            network.Parent = root
            joined = Players.PlayerAdded:Connect(function(player)
                -- Let PlayerSpawn register combat state first.
                task.defer(stack.combat.publish, player)
            end)
            for _, player in Players:GetPlayers() do
                stack.combat.publish(player)
            end
        end,
    })

    return {
        components = components,
        -- For GearWiring, which adds its remotes before the folder is published.
        network = network,
        isInRun = stack.isInRun,
        -- For GearService and GearWiring.
        isShopOpen = stack.isShopOpen,
        browse = stack.browse,
        floorOf = stack.floorOf,
        publish = stack.combat.publish,
        -- For CrateWiring.
        looks = if shop then { give = shop.give, keep = shop.keep } else nil,
        -- For GearWiring.
        premium = if shop then shop.premium else nil,
        disconnectNetwork = function()
            if joined then joined:Disconnect() end
            if disconnect then disconnect() end
            if disconnectSnapshots then disconnectSnapshots() end
            if boons then boons.disconnectNetwork() end
            if prologue then prologue.disconnectNetwork() end
            stack.disconnectNetwork()
        end,
    }
end

return table.freeze({create = create})
