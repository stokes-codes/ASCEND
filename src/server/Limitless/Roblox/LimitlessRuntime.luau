--!strict
-- Connects LimitlessService to a real arena, characters and the clock, and puts it in front of the tower: whatever asks the
-- tower about a player or an encounter gets the answer of the mode it belongs to. Keep rules out of this file.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local EnemyService = require("../../Enemies/EnemyService")
local Greybox = require("../../Tower/Roblox/Greybox")
local Gathering = require("../../Tower/Gathering")
local LimitlessService = require("../LimitlessService")
local RoomBuilder = require("../../Tower/Roblox/RoomBuilder")
local ServiceTypes = require("../../ServiceTypes")
local TowerRuntime = require("../../Tower/Roblox/TowerRuntime")
local TowerService = require("../../Tower/TowerService")

-- South of the Sanctuary. The floors of the tower are north of it.
local FIRST_ARENA, SPACING = Vector3.new(0, 100, 320), 160
-- Where the players of a team come in, and how much nearer to the middle the enemies of each next one come up. The floor is flat.
local PLACES = { Vector3.zero, Vector3.new(-4, 0, 0), Vector3.new(4, 0, 0), Vector3.new(0, 0, -4) }
local PART_STEP = 4
-- The old character still stands in the arena while its replacement loads.
local LINGER = 5
-- What the player's screen shows (Controllers/Limitless).
local STATUS = { "Wave", "WaveKind", "WaveAt", "WaveCleared", "WaveKills", "WaveStart", "WaveFloor", "WaveBreak", "WaveChoosing", "WaveChooseBy", "WavePower", "WaveSkills" }

export type Hooks = {
    combat: ServiceTypes.CombatService,
    isLoading: (player: Player) -> boolean,
    mend: (player: Player, share: number) -> (),
    enemies: ServiceTypes.EnemyService,
    spawn: (encounterId: string, floor: number, seed: number, options: EnemyService.Options) -> TowerService.Result,
    getSnapshots: (encounterId: string) -> { TowerService.EnemySnapshot },
    withdraw: (encounterId: string) -> (),
    giveBack: (encounterId: string) -> (),
    offersRevive: (player: Player) -> boolean,
    onChanged: (player: Player, state: "Down" | "Fighting") -> (),
    -- Gold for a wave. The ID is new for each one.
    pay: (player: Player, transactionId: string, gold: number) -> (),
    getLevel: ((player: Player) -> number)?,
    join: (player: Player, encounterId: string) -> TowerService.Result,
    setStrength: (encounterId: string, strength: number) -> (),
    onWaiting: (player: Player, waiting: TowerService.Waiting?) -> (),
    onRunChanged: (player: Player, snapshot: TowerService.RunSnapshot, state: string?, parts: string?) -> (),
    onReturned: (player: Player) -> (),
    -- What to pick from before the first wave, and who has another power now.
    powers: { string }?,
    onPower: ((player: Player) -> ())?,
    onWaveCleared: ((player: Player, clearedWave: number, nextWave: number, nextStrength: number) -> ())?,
    onWaveStarted: ((player: Player, wave: number, strength: number) -> ())?,
}
type Slot = { index: number, arena: Greybox.Arena }

local function create(hooks: Hooks)
    local slots: { [string]: Slot } = {}
    local taken: { [number]: boolean } = {}

    local function getLiving(player: Player): Model?
        local character = player.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        local isThere = character and character:FindFirstChild("HumanoidRootPart") and character:IsDescendantOf(Workspace)
        return if isThere and humanoid and humanoid.Health > 0 and not hooks.isLoading(player) then character else nil
    end
    local function setFoes(encounterId: string, foes: { string })
        local slot = slots[encounterId]
        if slot then
            -- An attribute holds a text and no list.
            slot.arena.model:SetAttribute("Foes", table.concat(foes, ","))
        end
    end
    local function forgetStatus(player: Player)
        for _, name in STATUS do
            player:SetAttribute(name, nil)
        end
    end

    local limitless: typeof(LimitlessService.new({} :: LimitlessService.World, {} :: LimitlessService.Dependencies))
    limitless = LimitlessService.new({
        now = function(): number
            return Workspace:GetServerTimeNow()
        end,
        newRunId = function(): string
            return HttpService:GenerateGUID(false)
        end,
        newSeed = function(): number
            return Random.new():NextInteger(1, 2 ^ 30)
        end,
        openArena = function(encounterId: string, foes: { string })
            local index = 0
            while taken[index] do
                index += 1
            end
            taken[index] = true
            -- The screen looks for its room among those of the tower.
            local tower = assert(Workspace:FindFirstChild("Tower"), "the tower is not built yet")
            local arena = RoomBuilder.createArena(FIRST_ARENA + Vector3.xAxis * index * SPACING, tower)
            arena.model:SetAttribute("Room", 0)
            slots[encounterId] = { index = index, arena = arena }
            setFoes(encounterId, foes)
            -- Last: from now on the screen finds it.
            arena.model:SetAttribute("EncounterId", encounterId)
        end,
        expect = setFoes,
        hasBody = function(player: Player): boolean
            return getLiving(player) ~= nil
        end,
        enterArena = function(player: Player, encounterId: string, place: number): boolean
            local character = getLiving(player)
            if character then
                character:PivotTo(slots[encounterId].arena.entrance + (PLACES[place] or Vector3.zero))
            end
            return character ~= nil
        end,
        closeArena = function(encounterId: string)
            local slot = slots[encounterId]
            slots[encounterId] = nil
            task.delay(LINGER, function()
                slot.arena.model:Destroy()
                taken[slot.index] = nil
            end)
        end,
    }, {
        combat = {
            GetCombatState = hooks.combat.GetCombatState,
            BindEncounter = hooks.combat.BindEncounter,
            UnbindEncounter = hooks.combat.UnbindEncounter,
            SpawnPlayer = hooks.combat.SpawnPlayer,
            Mend = hooks.mend,
        },
        spawn = hooks.spawn,
        join = hooks.join, setStrength = hooks.setStrength, onWaiting = hooks.onWaiting,
        clear = hooks.enemies.ClearEncounter,
        countAlive = hooks.enemies.GetAliveCount,
        getSnapshots = hooks.getSnapshots,
        withdraw = hooks.withdraw, giveBack = hooks.giveBack, offersRevive = hooks.offersRevive, onChanged = hooks.onChanged,
        pay = hooks.pay, powers = hooks.powers, onPower = hooks.onPower,
        onWaveCleared = hooks.onWaveCleared, onWaveStarted = hooks.onWaveStarted,
        getLevel = hooks.getLevel or function(): number
            return 1
        end,
        onRunChanged = function(player: Player, snapshot: TowerService.RunSnapshot)
            if player.Parent == Players then
                hooks.onRunChanged(player, snapshot, limitless.StateOf(player), limitless.PartsOf(player))
            end
        end,
        onStatus = function(player: Player, status: LimitlessService.Status?)
            if not status then
                forgetStatus(player)
                return
            end
            player:SetAttribute("WaveStart", status.startedAt)
            player:SetAttribute("WaveCleared", status.cleared)
            player:SetAttribute("WaveKills", status.kills)
            player:SetAttribute("WaveFloor", status.strength)
            player:SetAttribute("WaveKind", status.kind)
            player:SetAttribute("WaveBreak", status.isBreak)
            player:SetAttribute("WaveAt", status.nextAt)
            player:SetAttribute("WaveChoosing", status.isChoosing or nil)
            player:SetAttribute("WaveChooseBy", status.chooseBy)
            player:SetAttribute("WavePower", status.power)
            player:SetAttribute("WaveSkills", status.skills)
            player:SetAttribute("Wave", status.number)
        end,
        onReturned = function(player: Player, summary: LimitlessService.Summary)
            player:SetAttribute("WaveResult", `{summary.runId}|{summary.cleared}|{summary.kills}|{math.floor(summary.seconds)}`)
            hooks.onReturned(player)
        end,
    })

    return {
        loadoutOf = limitless.LoadoutOf, choosePower = limitless.ChoosePower,
        -- The tower's runtime with Limitless in front of it.
        over = function(tower: TowerRuntime.Runtime): TowerRuntime.Runtime
            local both = table.clone(tower)
            local begin = tower.service.BeginRun :: (player: Player, modeId: any) -> TowerService.Result
            both.service = {
                BeginRun = function(player: Player, modeId: any): TowerService.Result
                    local isAway = tower.isInRun(player) or tower.isInHall(player)
                    if limitless.IsInRun(player) or (isAway and LimitlessService.isMode(modeId)) then
                        return { ok = false, reason = "Conflict" }
                    elseif isAway then
                        return begin(player, modeId)
                    end
                    -- The lock and the door of the team they wait with, wherever that is.
                    if Gathering.isAct(modeId) then
                        local result = limitless.BeginRun(player, modeId)
                        return if result.ok then result else begin(player, modeId)
                    end
                    -- Nobody waits in two lines.
                    if LimitlessService.isMode(modeId) then
                        begin(player, "Cancel")
                        return limitless.BeginRun(player, modeId)
                    end
                    local hasLeft = limitless.BeginRun(player, "Cancel").ok
                    if hasLeft and modeId == "Cancel" then
                        return { ok = true }
                    end
                    return begin(player, modeId)
                end,
                CompleteFloor = tower.service.CompleteFloor,
            } :: any
            both.onPlayerDefeated = function(player, encounterId)
                if LimitlessService.owns(encounterId) then
                    limitless.OnPlayerDefeated(player, encounterId)
                else
                    tower.onPlayerDefeated(player, encounterId)
                end
            end
            both.onEncounterCleared = function(encounterId)
                if LimitlessService.owns(encounterId) then
                    limitless.OnEncounterCleared(encounterId)
                else
                    tower.onEncounterCleared(encounterId)
                end
            end
            both.getSpawnPoints = function(encounterId, floor)
                if not LimitlessService.owns(encounterId) then
                    return tower.getSpawnPoints(encounterId, floor)
                end
                local slot = slots[tower.getRoom(encounterId)]
                local nearer = PART_STEP * (limitless.PlaceOf(encounterId) - 1)
                if not slot or nearer == 0 then
                    return if slot then slot.arena.spawnPoints else {}
                end
                local points: { Vector3 } = {}
                for index, point in slot.arena.spawnPoints do
                    local way = (slot.arena.entrance.Position - point) * Vector3.new(1, 0, 1)
                    points[index] = point + way.Unit * nearer
                end
                return points
            end
            both.publish = function(player)
                return limitless.Publish(player) or tower.publish(player)
            end
            both.isInRun = function(player)
                return limitless.IsInRun(player) or tower.isInRun(player)
            end
            both.isShopOpen = function(player)
                return if limitless.IsInRun(player) then limitless.IsShopOpen(player) else tower.isShopOpen(player)
            end
            both.browse = function(player, open)
                if limitless.IsInRun(player) then
                    limitless.Browse(player, open)
                else
                    tower.browse(player, open)
                end
            end
            both.revive = function(player)
                return if limitless.IsInRun(player) then limitless.Revive(player) else tower.revive(player)
            end
            both.holdRevive = function(player)
                if limitless.IsInRun(player) then
                    limitless.HoldRevive(player)
                else
                    tower.holdRevive(player)
                end
            end
            both.stateOf = function(player)
                return if limitless.IsInRun(player) then limitless.StateOf(player) else tower.stateOf(player)
            end
            both.floorOf = function(player)
                return limitless.FloorOf(player) or tower.floorOf(player)
            end
            both.skipReturn = function(player, runId)
                if limitless.IsInRun(player) then
                    limitless.SkipReturn(player, runId)
                else
                    tower.skipReturn(player, runId)
                end
            end
            both.getPrey = function(encounterId, isAlive)
                return if LimitlessService.owns(encounterId) then limitless.GetPrey(encounterId, isAlive) else tower.getPrey(encounterId, isAlive)
            end
            both.getMembers = function(encounterId)
                return if LimitlessService.owns(encounterId) then limitless.GetMembers(encounterId) else tower.getMembers(encounterId)
            end
            both.getStanding = function(encounterId)
                return if LimitlessService.owns(encounterId) then limitless.GetStanding(encounterId) else tower.getStanding(encounterId)
            end
            return both
        end,
        component = {
            name = "Limitless",
            init = function() end,
            start = function()
                Players.PlayerRemoving:Connect(limitless.HandlePlayerLeaving)
                RunService.Heartbeat:Connect(limitless.Step)
            end,
        },
    }
end

return table.freeze({ create = create })
