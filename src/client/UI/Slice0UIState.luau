--!strict

local UIState = {}

export type SnapshotRevision = {
    version: number?,
    revision: number?,
}

local function isFinite(value: number): boolean
    return value == value and value ~= math.huge and value ~= -math.huge
end

function UIState.isCurrent(streamRevisions: {[string]: number}, stream: string, snapshot: SnapshotRevision): boolean
    if type(snapshot) ~= "table" then
        return false
    end
    local version = snapshot.version
    if version ~= 1 then
        return false
    end

    local revision = snapshot.revision
    if type(revision) ~= "number" or not isFinite(revision) or revision < 0 then
        return false
    end

    local previous = streamRevisions[stream]
    if previous ~= nil and revision < previous then
        return false
    end
    streamRevisions[stream] = revision
    return true
end

function UIState.isTellSnapshot(snapshot: any): boolean
    if type(snapshot) ~= "table" then
        return false
    end
    if type(snapshot.sourceId) ~= "string" or type(snapshot.tellId) ~= "string" then
        return false
    end
    if type(snapshot.duration) ~= "number" or not isFinite(snapshot.duration) or snapshot.duration < 0 then
        return false
    end
    if type(snapshot.startedAt) ~= "number" or not isFinite(snapshot.startedAt) then
        return false
    end
    return true
end

function UIState.isEnemySnapshot(snapshot: any): boolean
    if type(snapshot) ~= "table" then
        return false
    end
    if type(snapshot.enemyId) ~= "string" or type(snapshot.archetypeId) ~= "string" then
        return false
    end
    if type(snapshot.health) ~= "number" or not isFinite(snapshot.health) then
        return false
    end
    if type(snapshot.maxHealth) ~= "number" or not isFinite(snapshot.maxHealth) then
        return false
    end
    if type(snapshot.isBoss) ~= "boolean" then
        return false
    end
    return true
end

function UIState.isRejectSnapshot(snapshot: any): boolean
    return type(snapshot) == "table" and type(snapshot.reason) == "string"
end

function UIState.isStateSnapshot(snapshot: any): boolean
    if type(snapshot) ~= "table" then
        return false
    end
    local numberFields = {"level", "xp", "xpToNextLevel", "gold", "health", "maxHealth", "mana", "maxMana"}
    for _, field in ipairs(numberFields) do
        if type(snapshot[field]) ~= "number" or not isFinite(snapshot[field]) then
            return false
        end
    end
    if type(snapshot.cooldownEndsAt) ~= "table" then
        return false
    end
    for actionId, endsAt in pairs(snapshot.cooldownEndsAt) do
        if type(actionId) ~= "string" or type(endsAt) ~= "number" or not isFinite(endsAt) then
            return false
        end
    end
    for _, field in ipairs({"isDodging", "isParrying", "isBlocking", "isStunned"}) do
        if type(snapshot[field]) ~= "boolean" then
            return false
        end
    end
    if type(snapshot.activeStatuses) ~= "table" then
        return false
    end
    if snapshot.powerId ~= nil
        and snapshot.powerId ~= "Flame"
        and snapshot.powerId ~= "Lightning"
        and snapshot.powerId ~= "Frost"
    then
        return false
    end
    return snapshot.version == 1
end

function UIState.isRunSnapshot(snapshot: any): boolean
    if type(snapshot) ~= "table" or snapshot.version ~= 1 then
        return false
    end
    if type(snapshot.runId) ~= "string" then
        return false
    end
    if type(snapshot.floor) ~= "number" or not isFinite(snapshot.floor) then
        return false
    end
    if snapshot.phase ~= "Combat" and snapshot.phase ~= "Boss"
        and snapshot.phase ~= "Cleared" and snapshot.phase ~= "Defeat" and snapshot.phase ~= "Conquest"
    then
        return false
    end
    if type(snapshot.enemies) ~= "table" then
        return false
    end
    if snapshot.returnsAt ~= nil
        and (type(snapshot.returnsAt) ~= "number" or not isFinite(snapshot.returnsAt) or snapshot.phase ~= "Cleared")
    then
        return false
    end
    for _, enemy in ipairs(snapshot.enemies) do
        if not UIState.isEnemySnapshot(enemy) then
            return false
        end
    end
    if snapshot.boss ~= nil then
        local boss = snapshot.boss
        if type(boss) ~= "table" or type(boss.name) ~= "string"
            or type(boss.health) ~= "number" or not isFinite(boss.health)
            or type(boss.maxHealth) ~= "number" or not isFinite(boss.maxHealth)
        then
            return false
        end
    end
    return true
end

function UIState.victoryCountdownRemaining(returnsAt: number?, serverTime: number): number?
    if returnsAt == nil then
        return nil
    end
    if not isFinite(returnsAt) or not isFinite(serverTime) then
        return nil
    end
    return math.clamp(returnsAt - serverTime, 0, 5)
end

function UIState.isVictoryReturnSnapshot(
    run: {phase: string, returnsAt: number?},
    state: {revision: number, health: number, maxHealth: number, mana: number, maxMana: number},
    stateRevisionAtClear: number?,
    serverTime: number,
    skipRequested: boolean
): boolean
    if run.phase ~= "Cleared" or stateRevisionAtClear == nil or state.revision <= stateRevisionAtClear then
        return false
    end
    if state.health < state.maxHealth or state.mana < state.maxMana then
        return false
    end
    return skipRequested or UIState.victoryCountdownRemaining(run.returnsAt, serverTime) == 0
end

function UIState.formatNumber(value: number, fallback: string?): string
    if type(value) ~= "number" or not isFinite(value) then
        return fallback or "--"
    end
    return tostring(math.max(0, math.floor(value)))
end

function UIState.formatBar(label: string, current: number, maximum: number): string
    local currentText = UIState.formatNumber(current)
    local maximumText = UIState.formatNumber(maximum)
    return label .. " " .. currentText .. "/" .. maximumText
end

function UIState.cooldownRemaining(serverTimeNow: number, cooldownEndsAt: {[string]: number}?, actionId: string): number
    if cooldownEndsAt == nil then
        return 0
    end
    local endTime = cooldownEndsAt[actionId]
    if type(endTime) ~= "number" or not isFinite(endTime) then
        return 0
    end
    return math.max(0, endTime - serverTimeNow)
end

function UIState.actionRejectCopy(reason: string?): (string, string)
    local copy: {[string]: {string}} = {
        Invalid = {"Action failed.", "broken-square"},
        Unavailable = {"Skill locked.", "lock"},
        Conflict = {"Busy.", "body-block"},
        Duplicate = {"Already sent.", "repeat"},
        Cooldown = {"Not ready.", "pip"},
        InsufficientMana = {"Not enough mana.", "hatch"},
        Dead = {"You fell.", "defeat"},
        WrongPhase = {"Not now.", "phase"},
        RateLimited = {"Too fast.", "cap"},
    }
    local entry = if reason ~= nil then copy[reason] else nil
    if entry == nil then
        return "Waiting.", "wait"
    end
    return entry[1], entry[2]
end

function UIState.requestRejectCopy(reason: string?): (string, string)
    local copy: {[string]: {string}} = {
        Invalid = {"Request failed.", "deny"},
        Unavailable = {"Not available.", "lock"},
        Conflict = {"Already done.", "selected"},
        WrongPhase = {"Not now.", "phase"},
        RateLimited = {"Wait.", "hourglass"},
    }
    local entry = if reason ~= nil then copy[reason] else nil
    if entry == nil then
        return "Waiting.", "wait"
    end
    return entry[1], entry[2]
end

return table.freeze(UIState)
