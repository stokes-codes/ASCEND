--!strict
-- Server-authoritative state for the first-time Pre-Lobby Prologue & Tutorial.
-- Pure Luau (zero Roblox instances) so every transition can be tested directly.
--
-- Lifecycle:
--   First-time player (level=1, xp=0, not completed):
--     Join -> "Awaken" (Sanctuary opening cutscene + power roll; Skip Tutorial is REJECTED)
--     Power chosen -> "Tutorial" (2 gentle tutorial floors; Skip Tutorial is UNLOCKED)
--     Floor 2 cleared OR Skip Tutorial -> "Done" (graduated to Lobby; Campaign/Limitless never replay)
--   Returning player (xp > 0, level > 1, or already completed UserId):
--     Join -> "Done" (straight into Lobby)

type Player = any
export type Stage = "Awaken" | "Tutorial" | "Done"
export type Result = { ok: true } | { ok: false, reason: "Invalid" | "WrongPhase" }
export type Dependencies = {
    tutorialFloors: number?,
    onChanged: ((player: Player, stage: Stage, completed: boolean) -> ())?,
    onGraduate: ((player: Player) -> ())?,
}

local DEFAULT_TUTORIAL_FLOORS = 2

local function parseSkip(payload: any): boolean
    if payload == nil then
        return true
    end
    if type(payload) ~= "table" then
        return false
    end
    for _ in pairs(payload) do
        return false
    end
    return true
end

local function userIdOf(player: Player): number?
    local id = if type(player) == "table" or type(player) == "userdata" then player.UserId else nil
    return if type(id) == "number" then id else nil
end

local function new(deps: Dependencies?)
    local hooks: Dependencies = deps or {}
    local tutorialFloors = math.max(1, math.floor(hooks.tutorialFloors or DEFAULT_TUTORIAL_FLOORS))
    local completed: { [number]: boolean } = {}
    local stages: { [Player]: Stage } = {}

    local function emit(player: Player, stage: Stage)
        local uid = userIdOf(player)
        local isDone = stage == "Done" or (uid ~= nil and completed[uid] == true)
        if hooks.onChanged then
            hooks.onChanged(player, stage, isDone)
        end
    end

    local function markCompleted(player: Player)
        local uid = userIdOf(player)
        if uid ~= nil then
            completed[uid] = true
        end
        stages[player] = "Done"
        emit(player, "Done")
    end

    local service = {}

    function service.OnJoin(player: Player, isNewProfile: boolean, hasPower: boolean): Stage
        local uid = userIdOf(player)
        local stage: Stage
        if (uid ~= nil and completed[uid]) or not isNewProfile then
            if uid ~= nil then
                completed[uid] = true
            end
            stage = "Done"
        elseif hasPower then
            stage = "Tutorial"
        else
            stage = "Awaken"
        end
        stages[player] = stage
        emit(player, stage)
        return stage
    end

    function service.OnPowerChosen(player: Player)
        if stages[player] == "Awaken" then
            stages[player] = "Tutorial"
            emit(player, "Tutorial")
        end
    end

    -- Returns true when clearing this floor finishes the prologue and should graduate the player to the Lobby.
    function service.OnFloorCleared(player: Player, clearedFloor: number): boolean
        if stages[player] == "Tutorial" and clearedFloor >= tutorialFloors then
            markCompleted(player)
            return true
        end
        return false
    end

    -- Strictly enforces that Skip Tutorial is ONLY allowed AFTER rolling a power (stage == "Tutorial").
    function service.Skip(player: Player, hasPower: boolean, payload: any): Result
        if not parseSkip(payload) then
            return { ok = false, reason = "Invalid" }
        end
        if stages[player] ~= "Tutorial" or not hasPower then
            return { ok = false, reason = "WrongPhase" }
        end
        markCompleted(player)
        if hooks.onGraduate then
            hooks.onGraduate(player)
        end
        return { ok = true }
    end

    function service.StageOf(player: Player): Stage
        return stages[player] or "Done"
    end

    function service.IsActive(player: Player): boolean
        local stage = stages[player]
        return stage == "Awaken" or stage == "Tutorial"
    end

    function service.IsLearning(player: Player, floor: number): boolean
        return stages[player] == "Tutorial" and floor >= 1 and floor <= tutorialFloors
    end

    function service.HasCompleted(player: Player): boolean
        local uid = userIdOf(player)
        return uid ~= nil and completed[uid] == true
    end

    function service.CleanupPlayer(player: Player)
        stages[player] = nil
    end

    return service
end

return table.freeze({
    new = new,
    parseSkip = parseSkip,
    DEFAULT_TUTORIAL_FLOORS = DEFAULT_TUTORIAL_FLOORS,
})
