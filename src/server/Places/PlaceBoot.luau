--!strict
-- Mode-specific server bootstraps for the three-place ASCEND architecture:
--   Lobby     (Cliffside Bastion start place): NO TowerService, TowerRuntime, LimitlessRuntime, or combat arenas.
--   Campaign  (100-floor tower place): full SessionWiring with forcedRole = "Tower".
--   Limitless (endless wave arena place): full SessionWiring with forcedRole = "Limitless".
--
-- All three stay safely draft-gated until opts.enabled == true AND Places.isSplit() == true AND
-- a persistence Carry adapter is supplied (coordinating with Spencer's same-universe DataStores).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local PersistenceBridge = require(script.Parent.PersistenceBridge)
local Travel = require(script.Parent.Roblox.Travel)

export type BootOptions = {
    enabled: boolean?,
    carry: Travel.Carry?,
}

local function checkGate(expectedRole: "Lobby" | "Tower" | "Limitless", opts: BootOptions?): (boolean, Travel.Carry?)
    local ascend = assert(ReplicatedStorage:WaitForChild("ASCEND", 10), "Missing ReplicatedStorage.ASCEND")
    local Places = require(ascend:WaitForChild("Places") :: ModuleScript)
    local options: BootOptions = opts or {}
    if options.enabled ~= true then
        print(`[ASCEND] {expectedRole} draft bootstrap loaded (inactive until owner enables live multi-place).`)
        return false, nil
    end
    if not Places.isSplit() then
        warn(`[ASCEND] {expectedRole} bootstrap refused: Places.ids has unconfigured/zero Place IDs.`)
        return false, nil
    end
    local actual = Places.roleOf(game.PlaceId)
    if actual ~= expectedRole then
        warn(`[ASCEND] {expectedRole} bootstrap refused: PlaceId {game.PlaceId} resolves to {actual}.`)
        return false, nil
    end
    local carry = options.carry or PersistenceBridge.createCarry(nil)
    return true, carry
end

local function bootLobby(opts: BootOptions?): boolean
    local ready, carry = checkGate("Lobby", opts)
    if not ready or not carry then
        return false
    end

    Players.CharacterAutoLoads = false
    local ascend = assert(ReplicatedStorage:WaitForChild("ASCEND", 10), "Missing ReplicatedStorage.ASCEND")
    local Config = require(ascend.Config)
    local Lifecycle = require(ascend.Lifecycle)
    local Bastion = require(ascend.Bastion)
    local Gear = require(ascend.Gear)
    local PracticeHits = require(ascend.PracticeHits)
    local Skills = require(ascend.Skills)
    local Trials = require(ascend.Trials)

    local server = script.Parent.Parent
    local LobbyBuilder = require(server.Art.LobbyBuilder)
    local CombatWiring = require(server.CombatWiring)
    local Practice = require(server.Combat.Practice)
    local DataService = require(server.Data.DataService)
    local EconomyService = require(server.Economy.EconomyService)
    local GearService = require(server.Progression.GearService)
    local ProgressionService = require(server.Progression.ProgressionService)
    local StarterPower = require(server.Powers.StarterPower)
    local PlayerSpawn = require(server.PlayerSpawn)
    local PlacesWiring = require(server.PlacesWiring)
    local StoreWiring = require(server.StoreWiring)
    local GearWiring = require(server.GearWiring)
    local CrateWiring = require(server.CrateWiring)
    local SessionRequestAdapter = require(server.Network.SessionRequestAdapter)
    local SnapshotRequestAdapter = require(server.Network.SnapshotRequestAdapter)

    assert(not ascend:FindFirstChild("Network"), "ASCEND.Network already exists")
    local network = Instance.new("Folder")
    network.Name = "Network"
    network:SetAttribute("Skills", true)
    local function event(name: string): RemoteEvent
        local remote = Instance.new("RemoteEvent")
        remote.Name = name
        remote.Parent = network
        return remote
    end

    local store = DataService.new()
    local progression = ProgressionService.new(store.applyGrant)
    local _economy = EconomyService.new(store.applyGrant)
    local gear = GearService.new({
        catalog = Gear :: any,
        getProfile = store.service.GetProfile,
        applyGrant = store.applyGrant,
        isShopOpen = function(): boolean
            return true
        end,
        getFloor = function(): number?
            return nil
        end,
    })

    local function levelOf(player: Player): number
        local profile = store.service.GetProfile(player)
        return if profile then profile.level else 1
    end
    local power = StarterPower.new({
        level = levelOf,
        isInRun = function(): boolean
            return false
        end,
        trials = Trials :: any,
        onTrial = function(player: Player, powerId: string, done: number)
            player:SetAttribute(Trials[powerId].attribute, done)
        end,
    })

    -- Bastion practice yard only — zero Tower/Limitless combat arenas instantiated in Lobby.
    local bastionOrigin = Vector3.zero
    local dummyPlaces: { Vector3 } = {}
    for _, at in Bastion.dummies do
        table.insert(dummyPlaces, bastionOrigin + Vector3.new(at[1], 2.75, at[2]))
    end
    local noEnemies = {
        getTargets = function()
            return {}
        end,
        damage = function()
            return "Gone" :: "Gone"
        end,
        stagger = function()
            return false
        end,
        slow = function() end,
    }
    local combat: any
    local practice = Practice.new({
        now = os.clock,
        hits = PracticeHits :: any,
        places = dummyPlaces :: any,
        mayPractise = function(player: Player, isOn: boolean): boolean
            local char = player.Character
            local root = char and char:FindFirstChild("HumanoidRootPart")
            if not root or not root:IsA("BasePart") then
                return false
            end
            local rel = root.Position - bastionOrigin
            return math.abs(rel.Y) < 20 and Bastion.isInYard(rel.X, rel.Z, if isOn then 2 else 0)
        end,
        join = function(player: Player, encounterId: string)
            return combat.service.BindEncounter(player, encounterId)
        end,
        leave = function(player: Player, encounterId: string)
            return combat.service.UnbindEncounter(player, encounterId)
        end,
        onChanged = function(player: Player, isOn: boolean)
            player:SetAttribute("Practice", if isOn then true else nil)
        end,
        onHits = function(player: Player, text: string)
            player:SetAttribute("PracticeHits", text)
        end,
    }, noEnemies)

    combat = CombatWiring.create({
        data = store.service,
        progression = progression,
        getPower = power.GetPower,
        getBoost = gear.GetBoost,
        getSkills = function(player: Player)
            return Skills.open(power.GetPower(player), levelOf(player))
        end,
        onDeed = power.Deed,
        CombatAction = event("CombatAction"),
        ActionRejected = event("ActionRejected"),
        StateChanged = event("StateChanged"),
        enemies = practice.enemies,
        onPlayerDefeated = function(player: Player)
            combat.SpawnPlayer(player)
        end,
    })

    local spawn = PlayerSpawn.create(combat.SpawnPlayer, combat.RemovePlayer)
    local places = assert(PlacesWiring.create({
        network = network,
        carry = carry,
        forcedRole = "Lobby",
        isReady = function(player: Player): boolean
            return combat.service.GetCombatState(player) ~= nil
        end,
        begin = function(): any
            return { ok = false, reason = "Unavailable" }
        end,
        isAway = function(): boolean
            return false
        end,
    }), "PlacesWiring failed to activate Lobby role")

    local shop = StoreWiring.create({ network = network })
    local gearWiring = GearWiring.create({
        gear = gear,
        network = network,
        publish = combat.publish,
        browse = function() end,
        premium = shop.premium,
    })
    local crateWiring = CrateWiring.create({
        network = network,
        data = store.service,
        applyGrant = store.applyGrant,
        isShopOpen = function(): boolean
            return true
        end,
        publish = combat.publish,
        looks = { give = shop.give, keep = shop.keep },
    })

    local requests = {
        ChoosePower = event("ChoosePower"),
        StartRun = event("StartRun"),
        RequestRejected = event("RequestRejected"),
        power = power,
        startRun = places.startRun :: any,
        publish = combat.publish,
    }
    local requestSnapshot = event("RequestSnapshot")
    local towerFolder = Instance.new("Folder")
    towerFolder.Name = "Tower"

    Lifecycle.boot({
        {
            name = "BastionLobby",
            init = function()
                towerFolder.Parent = Workspace
                local pad = LobbyBuilder.buildBastion(bastionOrigin, towerFolder)
                local function enterLobby(player: Player)
                    player.RespawnLocation = pad
                    player:SetAttribute("Room", "Lobby")
                end
                Players.PlayerAdded:Connect(enterLobby)
                for _, player in Players:GetPlayers() do
                    enterLobby(player)
                end
            end,
            start = function()
                RunService.Heartbeat:Connect(function()
                    practice.Step()
                end)
                Players.PlayerRemoving:Connect(practice.HandlePlayerLeaving)
            end,
        },
        combat.component,
        spawn.component,
        shop.component,
        gearWiring.component,
        crateWiring.component,
        places.component,
        {
            name = "LobbyRequests",
            init = function()
                assert(not ascend:FindFirstChild("Network"), "ASCEND.Network already exists")
            end,
            start = function()
                SessionRequestAdapter.bind(requests)
                SnapshotRequestAdapter.bind(requestSnapshot, combat.publish, function() end)
                network.Parent = ascend
                Players.PlayerAdded:Connect(function(player)
                    task.defer(combat.publish, player)
                end)
                for _, player in Players:GetPlayers() do
                    combat.publish(player)
                end
            end,
        },
    })

    print(("[ASCEND] Lobby ready (Cliffside Bastion, no combat arenas): %s"):format(Config.GameName))
    return true
end

local function bootCombatPlace(expectedRole: "Tower" | "Limitless", opts: BootOptions?): boolean
    local ready, carry = checkGate(expectedRole, opts)
    if not ready or not carry then
        return false
    end

    Players.CharacterAutoLoads = false
    local ascend = assert(ReplicatedStorage:WaitForChild("ASCEND", 10), "Missing ReplicatedStorage.ASCEND")
    local Config = require(ascend.Config)
    local Lifecycle = require(ascend.Lifecycle)
    local Gear = require(ascend.Gear)

    local server = script.Parent.Parent
    local sessionWiringModule = assert(server:FindFirstChild("SessionWiring"), "Missing SessionWiring")
    local SessionWiring = require(sessionWiringModule :: ModuleScript)
    local DataService = require(server.Data.DataService)
    local ProgressionService = require(server.Progression.ProgressionService)
    local EconomyService = require(server.Economy.EconomyService)
    local EncounterRewards = require(server.Progression.EncounterRewards)
    local GearService = require(server.Progression.GearService)
    local GearWiring = require(server.GearWiring)
    local CrateWiring = require(server.CrateWiring)

    local store = DataService.new()
    local progression = ProgressionService.new(store.applyGrant)
    local economy = EconomyService.new(store.applyGrant)
    local rewards = EncounterRewards.new(progression, economy)
    local session: any
    local gear = GearService.new({
        catalog = Gear :: any,
        getProfile = store.service.GetProfile,
        applyGrant = store.applyGrant,
        isShopOpen = function(player: Player): boolean
            return session ~= nil and session.isShopOpen(player)
        end,
        getFloor = function(player: Player): number?
            return if session then session.floorOf(player) else nil
        end,
    })
    session = SessionWiring.create({
        data = store.service,
        progression = progression,
        grantEncounterRewards = rewards,
        getBoost = gear.GetBoost,
        skills = true,
        carry = carry,
        forcedRole = expectedRole,
    })
    local gearWiring = GearWiring.create({
        gear = gear,
        network = session.network,
        publish = session.publish,
        browse = session.browse,
        premium = session.premium,
    })
    local crateWiring = CrateWiring.create({
        network = session.network,
        data = store.service,
        applyGrant = store.applyGrant,
        isShopOpen = session.isShopOpen,
        publish = session.publish,
        looks = session.looks,
    })
    local components = table.clone(session.components)
    local insertAt = #components
    for i, comp in components do
        if comp.name == "SessionRequests" then
            insertAt = i
            break
        end
    end
    table.insert(components, insertAt, gearWiring.component)
    table.insert(components, insertAt + 1, crateWiring.component)
    Lifecycle.boot(components)
    print(("[ASCEND] %s ready: %s"):format(expectedRole, Config.GameName))
    return true
end

local function bootCampaign(opts: BootOptions?): boolean
    return bootCombatPlace("Tower", opts)
end

local function bootLimitless(opts: BootOptions?): boolean
    return bootCombatPlace("Limitless", opts)
end

return table.freeze({
    bootLobby = bootLobby,
    bootCampaign = bootCampaign,
    bootLimitless = bootLimitless,
})
