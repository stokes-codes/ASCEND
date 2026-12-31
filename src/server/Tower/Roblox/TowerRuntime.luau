--!strict
-- Connects TowerService to real arenas, characters, the server clock and Heartbeat.
-- Keep rules out of this file: it needs Studio to test, and TowerService does not.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Foes = require("../Foes")
local GateBuilder = require("./GateBuilder")
local Gates = require("../Gates")
local Greybox = require("./Greybox")
local RoomBuilder = require("./RoomBuilder")
local ServiceTypes = require("../../ServiceTypes")
local TowerService = require("../TowerService")
local Tuning = require("../Tuning")

-- High enough to stay clear of a test place's own baseplate.
local SANCTUARY = Vector3.new(0, 100, 0)
local FIRST_ARENA = Vector3.new(0, 100, -150)
local ARENA_SPACING = 120
-- The old character still stands in the arena while its replacement loads.
local ARENA_LINGER = 5

export type Hooks = {
    combat: ServiceTypes.CombatService,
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
}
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
    -- In the Sanctuary and between floors. `browse` holds the timer to the next floor.
    isShopOpen: (player: Player) -> boolean,
    browse: (player: Player, open: boolean) -> (),
    floorOf: (player: Player) -> number?,
    -- For SkipReturnAdapter. Ends the countdown after a win, and ignores a run that is not this player's or is not won.
    skipReturn: (player: Player, runId: string) -> (),
    -- For EndingAdapter. The one answer after Floor 100.
    chooseEnding: (player: Player, runId: string, choice: string) -> (),
    -- Register with Lifecycle.boot, after Combat.
    component: { name: string, init: () -> (), start: () -> () },
}
type Slot = {
    index: number, origin: Vector3, arena: Greybox.Arena, gate: Vector3?, gateModel: Model?,
    -- The body that was brought in. Another one of the same player stands in the Sanctuary.
    visitor: Model?,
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

local function create(hooks: Hooks): Runtime
    local folder = Instance.new("Folder")
    folder.Name = "Tower"
    -- For the client, which loads the next room ahead of time.
    folder:SetAttribute("LastFloor", Tuning.lastFloor)
    folder:SetAttribute("Foes", Foes.ahead(Tuning.firstFloor, Tuning.lastFloor))
    local slots: { [string]: Slot } = {}
    local taken: { [number]: boolean } = {}

    local tower = TowerService.new({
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
            arena.model:SetAttribute("Foes", Foes.ahead(floor, Tuning.lastFloor))
            slots[encounterId] = { index = index, origin = origin, arena = arena, gate = nil, gateModel = nil }
        end,
        enterArena = function(player: Player, encounterId: string): boolean
            local character = getLiving(player)
            -- A dead character would never respawn: only the Sanctuary replaces it.
            if not character then
                return false
            end
            local slot = slots[encounterId]
            character:PivotTo(slot.arena.entrance)
            slot.visitor = character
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
            if not character or not root or character ~= slots[encounterId].visitor then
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
        onReturned = hooks.onReturned,
        onEnding = hooks.onEnding,
        onGrantFailed = function(player: Player, transactionId: string, reason: string)
            warn(`[ASCEND] Floor rewards for {player.UserId} are still owed ({reason}): {transactionId}`)
        end,
    })

    return {
        service = { BeginRun = tower.BeginRun, CompleteFloor = tower.CompleteFloor },
        onPlayerDefeated = tower.OnPlayerDefeated,
        onEncounterCleared = tower.OnEncounterCleared,
        getSpawnPoints = function(encounterId: string, _floor: number): { Vector3 }
            local slot = slots[encounterId]
            return if slot then slot.arena.spawnPoints else {}
        end,
        publish = tower.Publish,
        isInRun = tower.IsInRun,
        isShopOpen = tower.IsShopOpen,
        browse = tower.Browse,
        floorOf = tower.FloorOf,
        skipReturn = function(player: Player, runId: string)
            tower.SkipReturn(player, runId)
        end,
        chooseEnding = function(player: Player, runId: string, choice: string)
            tower.ChooseEnding(player, runId, choice)
        end,
        component = {
            name = "Tower",
            init = function()
                folder.Parent = Workspace
                local pad = Greybox.createSanctuary(SANCTUARY, folder)
                local function useSanctuary(player: Player)
                    player.RespawnLocation = pad
                end
                Players.PlayerAdded:Connect(useSanctuary)
                for _, player in Players:GetPlayers() do
                    useSanctuary(player)
                end
            end,
            start = function()
                Players.PlayerRemoving:Connect(tower.HandlePlayerLeaving)
                RunService.Heartbeat:Connect(tower.Step)
            end,
        },
    }
end

return table.freeze({ create = create })
