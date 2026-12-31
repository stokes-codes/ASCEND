--!strict
-- Connects LimitlessService to a real arena, characters and the clock, and puts it in front of the tower: whatever asks the
-- tower about a player or an encounter gets the answer of the mode it belongs to. Keep rules out of this file.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local EnemyService = require("../../Enemies/EnemyService")
local Greybox = require("../../Tower/Roblox/Greybox")
local LimitlessService = require("../LimitlessService")
local RoomBuilder = require("../../Tower/Roblox/RoomBuilder")
local ServiceTypes = require("../../ServiceTypes")
local TowerRuntime = require("../../Tower/Roblox/TowerRuntime")
local TowerService = require("../../Tower/TowerService")

-- South of the Sanctuary. The floors of the tower are north of it.
local FIRST_ARENA, SPACING = Vector3.new(0, 100, 320), 160
-- The old character still stands in the arena while its replacement loads.
local LINGER = 5
-- What the player's screen shows (Controllers/Limitless).
local STATUS = { "Wave", "WaveKind", "WaveAt", "WaveCleared", "WaveKills", "WaveStart", "WaveFloor" }

export type Hooks = {
    combat: ServiceTypes.CombatService,
    mend: (player: Player, share: number) -> (),
    enemies: ServiceTypes.EnemyService,
    spawn: (encounterId: string, floor: number, seed: number, options: EnemyService.Options) -> TowerService.Result,
    getSnapshots: (encounterId: string) -> { TowerService.EnemySnapshot },
    getPower: (player: Player) -> string?,
    getLevel: ((player: Player) -> number)?,
    onRunChanged: (player: Player, snapshot: TowerService.RunSnapshot) -> (),
    onReturned: (player: Player) -> (),
}
type Slot = { index: number, arena: Greybox.Arena }

local function create(hooks: Hooks)
    local slots: { [string]: Slot } = {}
    local taken: { [number]: boolean } = {}

    local function getLiving(player: Player): Model?
        local character = player.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        local isThere = character and character:FindFirstChild("HumanoidRootPart") and character:IsDescendantOf(Workspace)
        return if isThere and humanoid and humanoid.Health > 0 then character else nil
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

    local limitless = LimitlessService.new({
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
        enterArena = function(player: Player, encounterId: string): boolean
            local character = getLiving(player)
            if character then
                character:PivotTo(slots[encounterId].arena.entrance)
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
        clear = hooks.enemies.ClearEncounter,
        countAlive = hooks.enemies.GetAliveCount,
        getSnapshots = hooks.getSnapshots,
        getPower = hooks.getPower,
        getLevel = hooks.getLevel or function(): number
            return 1
        end,
        onRunChanged = function(player: Player, snapshot: TowerService.RunSnapshot)
            if player.Parent == Players then
                hooks.onRunChanged(player, snapshot)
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
            player:SetAttribute("WaveAt", status.nextAt)
            player:SetAttribute("Wave", status.number)
        end,
        onReturned = function(player: Player, summary: LimitlessService.Summary)
            player:SetAttribute("WaveResult", `{summary.runId}|{summary.cleared}|{summary.kills}|{math.floor(summary.seconds)}`)
            hooks.onReturned(player)
        end,
    })

    return {
        -- The tower's runtime with Limitless in front of it.
        over = function(tower: TowerRuntime.Runtime): TowerRuntime.Runtime
            local both = table.clone(tower)
            local begin = tower.service.BeginRun :: (player: Player, modeId: any) -> TowerService.Result
            both.service = {
                BeginRun = function(player: Player, modeId: any)
                    if modeId ~= "Limitless" then
                        return if limitless.IsInRun(player) then { ok = false, reason = "Conflict" } else begin(player, modeId)
                    elseif tower.isInRun(player) then
                        return { ok = false, reason = "Conflict" }
                    end
                    -- Nobody waits for a team in there.
                    begin(player, "Cancel")
                    return limitless.BeginRun(player)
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
                return if slot then slot.arena.spawnPoints else {}
            end
            both.publish = function(player)
                return limitless.Publish(player) or tower.publish(player)
            end
            both.isInRun = function(player)
                return limitless.IsInRun(player) or tower.isInRun(player)
            end
            both.isShopOpen = function(player)
                return not limitless.IsInRun(player) and tower.isShopOpen(player)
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
                return if LimitlessService.owns(encounterId) then limitless.GetMembers(encounterId) else tower.getStanding(encounterId)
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
