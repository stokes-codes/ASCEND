--!strict
-- Connects TowerService to real arenas, characters, the server clock and Heartbeat.
-- Keep rules out of this file: it needs Studio to test, and TowerService does not.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Bastion = require(game:GetService("ReplicatedStorage").ASCEND.Bastion)
local PracticeGround = require(game:GetService("ReplicatedStorage").ASCEND.PracticeGround)
local Foes = require("../Foes")
local GateBuilder = require("./GateBuilder")
local Gates = require("../Gates")
local Greybox = require("./Greybox")
local Hall = require("../Hall")
local RoomBuilder = require("./RoomBuilder")
local ServiceTypes = require("../../ServiceTypes")
local TowerService = require("../TowerService")
local Tuning = require("../Tuning")

-- High enough to stay clear of a test place's own baseplate.
local SANCTUARY = Vector3.new(0, 100, 0)
-- Away from the tower, whose rooms go east.
local LOBBY = Vector3.new(-160, 100, 0)
-- Under an open sky, so nothing of the tower's rooms may be in sight.
local BASTION = Vector3.new(-3000, 100, 0)
-- The practice targets at the height of a body: those of the Sanctuary, then those of the lobby's training area. The number
-- of each is also on its model (Art/WorldBuilder, Art/LobbyBuilder).
local DUMMIES: { Vector3 } = {}
for _, at in PracticeGround.dummies do
    table.insert(DUMMIES, SANCTUARY + Vector3.new(at[1], 3, at[2]))
end
if Bastion.isOpen then
    for _, at in Bastion.dummies do
        table.insert(DUMMIES, BASTION + Vector3.new(at[1], 3, at[2]))
    end
end
-- Whoever practises already leaves a little later, so nobody flickers on the edge.
local YARD_MARGIN = 2
-- How high a root part is over the floor, and the way in through the Sanctuary's gate (Art/Layout.sanctuary.passage), from
-- the middle of its floor. It begins inside the arch, so nobody goes up by only coming near.
local STAND = Vector3.new(0, 3.5, 0)
local GATE_HALF, GATE_NEAR, GATE_FAR = 4, -18.5, -31
local FIRST_ARENA = Vector3.new(0, 100, -150)
local ARENA_SPACING = 120
-- Where the players of a team come in, so nobody stands inside another. North is -Z.
local PLACES = { Vector3.zero, Vector3.new(-3.5, 0, 0), Vector3.new(3.5, 0, 0), Vector3.new(0, 0, -3.5) }
-- The enemies of the second, third and fourth player come up this much nearer to the middle for each player.
local PART_STEP = 4
-- The old character still stands in the arena while its replacement loads.
local ARENA_LINGER = 5

export type Hooks = {
    combat: ServiceTypes.CombatService,
    -- Whoever is moved before their body has loaded is thrown back to the pad.
    isLoading: (player: Player) -> boolean,
    enemies: ServiceTypes.EnemyService,
    getSnapshots: (encounterId: string) -> { TowerService.EnemySnapshot },
    -- The session's chosen power. A run cannot start without one.
    getPower: (player: Player) -> string?,
    -- For the XP of low floors. Without it every floor pays in full.
    getLevel: ((player: Player) -> number)?,
    -- C11 adapter around ProgressionService and EconomyService.
    grantEncounterRewards: (player: Player, transactionId: string, xp: number, gold: number) -> ServiceTypes.Result,
    -- Payload for the RunChanged remote.
    onRunChanged: (player: Player, snapshot: TowerService.RunSnapshot) -> (),
    -- Combat state is fresh again: publish StateChanged.
    onReturned: (player: Player) -> (),
    -- The answer after Floor 100. Optional: only the play copy asks.
    onEnding: ((player: Player, choice: string) -> ())?,
    -- Where the player's next climb begins. Optional: without it every climb begins at the bottom.
    onCheckpoint: ((player: Player, floor: number?, isFresh: boolean) -> ())?,
    -- Duo, trio and squad, and getting up again. Optional like the ending. With them there is a lobby, and the Sanctuary is
    -- the first room of the campaign.
    teams: TowerService.Teams?,
    onFloorCleared: ((player: Player, clearedFloor: number, nextFloor: number?) -> ())?,
    onFloorStarted: ((player: Player, floor: number) -> ())?,
    -- Optional first-time pre-lobby prologue hooks.
    prologue: {
        onJoin: (player: Player) -> boolean,
        isActive: (player: Player) -> boolean,
        onFloorCleared: (player: Player, clearedFloor: number) -> boolean,
    }?,
}
export type Teams = TowerService.Teams
export type Runtime = {
    service: ServiceTypes.TowerService,
    -- Pass these three to CombatRuntime.create and EnemyRuntime.create.
    onPlayerDefeated: (player: Player, encounterId: string) -> (),
    onEncounterCleared: (encounterId: string) -> (),
    getSpawnPoints: (encounterId: string, floor: number) -> { Vector3 },
    -- Resends RunChanged, for RequestSnapshot. False when the player has no run.
    publish: (player: Player) -> boolean,
    -- From the first floor until the player is back in the Sanctuary.
    isInRun: (player: Player) -> boolean,
    -- In the Sanctuary, between the lobby and the first floor.
    isInHall: (player: Player) -> boolean,
    -- With a living body in the training area of the lobby, or with a power in the practice corner of the Sanctuary.
    -- `isOn`: practising already.
    isInYard: (player: Player, isOn: boolean) -> boolean,
    -- In the Sanctuary and between floors. `browse` holds the timer to the next floor.
    isShopOpen: (player: Player) -> boolean,
    browse: (player: Player, open: boolean) -> (),
    floorOf: (player: Player) -> number?,
    -- For SkipReturnAdapter. Ends the countdown after a win, and ignores a run that is not this player's or is not won.
    skipReturn: (player: Player, runId: string) -> (),
    -- For EndingAdapter. The one answer after Floor 100.
    chooseEnding: (player: Player, runId: string, choice: string) -> (),
    -- For SkipFloorAdapter, which asks only for admins.
    skipTo: (player: Player, floor: number) -> (),
    -- For SkipAheadWiring: one floor up, never past a boss or a scene that is not beaten.
    mayPass: (player: Player) -> boolean,
    pass: (player: Player) -> TowerService.Result,
    -- Whether the next climb begins at the bottom although there is a checkpoint.
    startFresh: (player: Player, isFresh: any) -> TowerService.Result,
    -- For teams: whom an encounter is after, everybody in its run, and the room it is a part of.
    getStanding: (encounterId: string) -> { Player },
    getPrey: (encounterId: string, isAlive: ((player: Player) -> boolean)?) -> Player?,
    getMembers: (encounterId: string) -> { Player },
    getRoom: (encounterId: string) -> string,
    -- For ReviveWiring.
    revive: (player: Player) -> TowerService.Result,
    holdRevive: (player: Player) -> (),
    stateOf: (player: Player) -> string?,
    partOf: (player: Player) -> string?,
    graduateToLobby: (player: Player) -> (),
    -- Register with Lifecycle.boot, after Combat.
    component: { name: string, init: () -> (), start: () -> () },
}
type Slot = {
    index: number, origin: Vector3, arena: Greybox.Arena, gate: Vector3?, gateModel: Model?,
    -- The bodies that were brought in. Another one of the same player stands in the Sanctuary.
    visitors: { [Player]: Model },
}

local function getLiving(player: Player): (Model?, BasePart?)
    local character = player.Character
    local root = character and character:FindFirstChild("HumanoidRootPart")
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if character and root and root:IsA("BasePart") and humanoid and humanoid.Health > 0
        and character:IsDescendantOf(Workspace) then
        return character, root
    end
    return nil, nil
end

local function getRoom(encounterId: string): string
    return (string.gsub(encounterId, "#%d+$", ""))
end

-- The same points for every part of a room, moved towards the middle so two enemies never come up in one place. A point
-- without floor under it, or with a step, stays where it was.
local function pointsFor(slot: Slot, part: number): { Vector3 }
    local points = slot.arena.spawnPoints
    if part <= 1 then
        return points
    end
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Include
    params.FilterDescendantsInstances = { slot.arena.model }
    local middle = Vector3.zero
    for _, point in points do
        middle += point / #points
    end
    local moved: { Vector3 } = {}
    for index, point in points do
        local way = (middle - point) * Vector3.new(1, 0, 1)
        local to = if way.Magnitude > 1 then point + way.Unit * math.min(PART_STEP * (part - 1), way.Magnitude) else point
        local old = Workspace:Raycast(point + Vector3.yAxis, -Vector3.yAxis * 12, params)
        local new = Workspace:Raycast(to + Vector3.yAxis, -Vector3.yAxis * 12, params)
        moved[index] = if old and new and math.abs(old.Position.Y - new.Position.Y) < 0.5 then to else point
    end
    return moved
end

local function create(hooks: Hooks): Runtime
    local folder = Instance.new("Folder")
    folder.Name = "Tower"
    -- For the client, which loads the next room ahead of time.
    folder:SetAttribute("LastFloor", Tuning.lastFloor)
    folder:SetAttribute("Foes", Foes.ahead(Tuning.firstFloor, Tuning.lastFloor))
    local slots: { [string]: Slot } = {}
    local taken: { [number]: boolean } = {}

    local tower: typeof(TowerService.new({} :: TowerService.World, {} :: TowerService.Dependencies))
    local hall: typeof(Hall.new({} :: Hall.World))? = nil
    local pads: { [string]: SpawnLocation } = {}
    local graduated: { [Player]: boolean } = {}
    -- The player's screen reads the attribute, and a new body comes up in that room.
    local function setRoom(player: Player, room: Hall.Room)
        if pads[room] then
            player.RespawnLocation = pads[room]
        end
        player:SetAttribute("Room", room)
    end
    tower = TowerService.new({
        now = function(): number
            return Workspace:GetServerTimeNow()
        end,
        newRunId = function(): string
            return HttpService:GenerateGUID(false)
        end,
        newSeed = function(): number
            return Random.new():NextInteger(1, 2 ^ 31 - 2)
        end,
        -- Every run gets its own arena, so two players never share a fight.
        openArena = function(encounterId: string, floor: number)
            local index = 0
            while taken[index] do
                index += 1
            end
            taken[index] = true
            local origin = FIRST_ARENA + Vector3.xAxis * index * ARENA_SPACING
            local arena = if floor > 1
                then RoomBuilder.create(floor, origin, folder)
                else Greybox.createArena(origin, folder)
            -- The client finds its own room by this.
            arena.model:SetAttribute("EncounterId", encounterId)
            -- Which room this is, and which one to get ready for.
            arena.model:SetAttribute("Room", floor)
            arena.model:SetAttribute("NextRoom", if floor < Tuning.lastFloor then floor + 1 else nil)
            RoomBuilder.announce(arena.model, floor)
            arena.model:SetAttribute("Foes", Foes.ahead(floor, Tuning.lastFloor))
            slots[encounterId] = { index = index, origin = origin, arena = arena, gate = nil, gateModel = nil, visitors = {} }
        end,
        hasBody = function(player: Player): boolean
            return getLiving(player) ~= nil and not hooks.isLoading(player)
        end,
        enterArena = function(player: Player, encounterId: string, place: number): boolean
            local character = getLiving(player)
            -- A dead character would never respawn: only the Sanctuary replaces it.
            if not character or hooks.isLoading(player) then
                return false
            end
            local slot = slots[encounterId]
            character:PivotTo(slot.arena.entrance + (PLACES[place] or Vector3.zero))
            slot.visitors[player] = character
            return true
        end,
        openGate = function(encounterId: string, floor: number)
            local slot, at = slots[encounterId], Gates.of(floor)
            local ground = slot.origin + Vector3.new(at[1], at[2], at[3])
            slot.gate = ground
            slot.gateModel = GateBuilder.create(ground, floor + 1, slot.arena.model)
        end,
        crossGate = function(encounterId: string, seconds: number)
            local gate = slots[encounterId].gateModel
            if gate then
                -- The player's screen plays the crossing when it sees this.
                gate:SetAttribute("Crossing", seconds)
            end
        end,
        checkGate = function(player: Player, encounterId: string): "Waiting" | "Through" | "Gone"
            local character, root = getLiving(player)
            local gate = slots[encounterId].gate
            -- Whoever resets their character after a win gets the next one in the Sanctuary, where no gate can be reached.
            if not character or not root or character ~= slots[encounterId].visitors[player] then
                return "Gone"
            end
            local offset = if gate then root.Position - gate else nil
            local near = offset and Vector3.new(offset.X, 0, offset.Z).Magnitude <= GateBuilder.reach
            return if near then "Through" else "Waiting"
        end,
        closeArena = function(encounterId: string)
            local slot = slots[encounterId]
            slots[encounterId] = nil
            task.delay(ARENA_LINGER, function()
                slot.arena.model:Destroy()
                taken[slot.index] = nil
            end)
        end,
    }, {
        combat = hooks.combat,
        enemies = hooks.enemies,
        getSnapshots = hooks.getSnapshots,
        getPower = hooks.getPower, getLevel = hooks.getLevel,
        grantEncounterRewards = hooks.grantEncounterRewards,
        onRunChanged = hooks.onRunChanged,
        gather = if hooks.teams then function(players: { Player }): TowerService.Result
            local room = assert(hall, "no hall")
            return room.Enter(players)
        end else nil,
        onReturned = function(player: Player, runId: string)
            if graduated[player] then
                graduated[player] = nil
                setRoom(player, "Lobby")
            elseif hall then
                hall.Return(player, runId)
            end
            hooks.onReturned(player)
        end,
        onEnding = hooks.onEnding,
        onCheckpoint = hooks.onCheckpoint,
        onFloorCleared = hooks.onFloorCleared,
        onFloorStarted = hooks.onFloorStarted,
        onPrologueCleared = if hooks.prologue then function(player: Player, clearedFloor: number): boolean
            if hooks.prologue.onFloorCleared(player, clearedFloor) then
                -- Route SpawnPlayer directly onto pads.Lobby when returnToSanctuary runs after victoryDelay/Skip.
                graduated[player] = true
                setRoom(player, "Lobby")
                return true
            end
            return false
        end else nil,
        teams = hooks.teams,
        onGrantFailed = function(player: Player, transactionId: string, reason: string)
            warn(`[ASCEND] Floor rewards for {player.UserId} are still owed ({reason}): {transactionId}`)
        end,
    })

    if hooks.teams then
        hall = Hall.new({
            now = function(): number
                return Workspace:GetServerTimeNow()
            end,
            hasPower = function(player: Player): boolean
                return hooks.getPower(player) ~= nil
            end,
            enter = function(player: Player, place: number): boolean
                local character = if hooks.isLoading(player) then nil else getLiving(player)
                if character then
                    character:PivotTo(pads.Sanctuary.CFrame + STAND + (PLACES[place] or Vector3.zero))
                end
                return character ~= nil
            end,
            isAtGate = function(player: Player): boolean
                local _, root = getLiving(player)
                local at = if root then root.Position - SANCTUARY else nil
                return at ~= nil and math.abs(at.X) <= GATE_HALF and at.Z <= GATE_NEAR and at.Z > GATE_FAR and math.abs(at.Y) < 20
            end,
            isInRun = tower.IsInRun,
            spawn = hooks.combat.SpawnPlayer,
            start = tower.Start,
            onRoom = setRoom,
            onLeft = hooks.onReturned,
            onWait = function(player: Player, reason: string?)
                player:SetAttribute("HallWait", reason)
            end,
            cross = function(player: Player, seconds: number)
                -- Another value each time, because the screen only hears about a change.
                player:SetAttribute("GateSeconds", seconds)
                player:SetAttribute("GateAt", Workspace:GetServerTimeNow())
            end,
        })
    end

    local function graduateToLobby(player: Player)
        graduated[player] = true
        setRoom(player, "Lobby")
        if tower.ForceExit(player) then
            return
        end
        graduated[player] = nil
        if hall and hall.IsIn(player) then
            hall.Leave(player)
            return
        end
        setRoom(player, "Lobby")
        hooks.combat.SpawnPlayer(player)
        hooks.onReturned(player)
    end

    -- The lobby's gates bring somebody into the hall, and "Cancel" there leads back.
    local function beginRun(player: Player, modeId: any): TowerService.Result
        if hall and hall.IsIn(player) then
            if modeId == "Cancel" then
                hall.Leave(player)
                return { ok = true }
            end
            return { ok = false, reason = "Conflict" }
        end
        return tower.BeginRun(player, modeId)
    end

    return {
        service = { BeginRun = beginRun, CompleteFloor = tower.CompleteFloor },
        onPlayerDefeated = tower.OnPlayerDefeated,
        onEncounterCleared = tower.OnEncounterCleared,
        getSpawnPoints = function(encounterId: string, _floor: number): { Vector3 }
            local slot = slots[getRoom(encounterId)]
            return if slot then pointsFor(slot, tonumber(string.match(encounterId, "#(%d+)$")) or 1) else {}
        end,
        publish = tower.Publish,
        isInRun = tower.IsInRun,
        isInHall = function(player: Player): boolean
            return hall ~= nil and hall.IsIn(player)
        end,
        isInYard = function(player: Player, isOn: boolean): boolean
            -- Without the hall there is no lobby either.
            if not hall or hooks.isLoading(player) then
                return false
            end
            local _, root = getLiving(player)
            if not root then
                return false
            end
            local isInside = hall.IsIn(player)
            if player:GetAttribute("Room") == "Sanctuary" then
                local at = root.Position - SANCTUARY
                return isInside and hooks.getPower(player) ~= nil and math.abs(at.Y) < 20
                    and PracticeGround.isInside(at.X, at.Z, if isOn then PracticeGround.margin else 0)
            end
            local at = root.Position - BASTION
            return Bastion.isOpen and not isInside and player:GetAttribute("Room") == "Lobby" and math.abs(at.Y) < 20
                and Bastion.isInYard(at.X, at.Z, if isOn then YARD_MARGIN else 0)
        end,
        isShopOpen = tower.IsShopOpen,
        browse = tower.Browse,
        floorOf = tower.FloorOf,
        skipReturn = function(player: Player, runId: string)
            tower.SkipReturn(player, runId)
        end,
        chooseEnding = function(player: Player, runId: string, choice: string)
            tower.ChooseEnding(player, runId, choice)
        end,
        skipTo = function(player: Player, floor: number)
            tower.SkipTo(player, floor)
        end,
        mayPass = tower.MayPass,
        pass = tower.Pass,
        startFresh = tower.StartFresh,
        getPrey = tower.GetPrey,
        getStanding = tower.GetStanding,
        getMembers = tower.GetMembers,
        getRoom = getRoom,
        revive = tower.Revive,
        holdRevive = tower.HoldRevive,
        stateOf = tower.StateOf,
        partOf = tower.PartOf,
        graduateToLobby = graduateToLobby,
        component = {
            name = "Tower",
            init = function()
                folder.Parent = Workspace
                pads.Sanctuary = Greybox.createSanctuary(SANCTUARY, folder)
                if hall then
                    pads.Lobby = if Bastion.isOpen then Greybox.createBastion(BASTION, folder) else Greybox.createLobby(LOBBY, folder)
                end
                local function comeIn(player: Player)
                    if hall then
                        if hooks.prologue and hooks.prologue.onJoin(player) then
                            setRoom(player, "Sanctuary")
                            hall.Return(player, `prologue:{player.UserId}`)
                        else
                            setRoom(player, "Lobby")
                        end
                    else
                        player.RespawnLocation = pads.Sanctuary
                    end
                end
                Players.PlayerAdded:Connect(comeIn)
                for _, player in Players:GetPlayers() do
                    comeIn(player)
                end
            end,
            start = function()
                Players.PlayerRemoving:Connect(tower.HandlePlayerLeaving)
                RunService.Heartbeat:Connect(function()
                    tower.Step()
                    if hooks.teams then
                        -- For the countdown on the screen. Setting the same value again sends nothing.
                        for _, player in Players:GetPlayers() do
                            player:SetAttribute("TeamShopEndsAt", tower.ShopEndsAt(player))
                        end
                    end
                end)
                if hall then
                    Players.PlayerRemoving:Connect(hall.HandlePlayerLeaving)
                    RunService.Heartbeat:Connect(hall.Step)
                end
            end,
        },
    }
end

return table.freeze({ create = create, dummies = DUMMIES })
