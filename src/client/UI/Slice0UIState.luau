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

function UIState.isSkipRequestRejected(snapshot: any): boolean
    return UIState.isRejectSnapshot(snapshot) and snapshot.request == "SkipReturn"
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
        -- A win has one, and a defeat after which the player can still get up.
        and (type(snapshot.returnsAt) ~= "number" or not isFinite(snapshot.returnsAt)
            or (snapshot.phase ~= "Cleared" and snapshot.phase ~= "Defeat"))
    then
        return false
    end
    -- Every entry, as whoever reads the list goes through all of it.
    for _, enemy in snapshot.enemies do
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

export type RunPhase = "Combat" | "Boss" | "Cleared" | "Defeat" | "Conquest"

export type VictoryStateView = {
    revision: number,
    health: number,
    maxHealth: number,
    mana: number,
    maxMana: number,
    level: number,
    xp: number,
    gold: number,
}

function UIState.victoryCountdownRemaining(returnsAt: number?, serverTime: number): number?
    if returnsAt == nil then
        return nil
    end
    if not isFinite(returnsAt) or not isFinite(serverTime) then
        return nil
    end
    return math.clamp(returnsAt - serverTime, 0, 5)
end

-- A win without a time of return either goes up by itself after 4 seconds or waits at a gate. This is just past that
-- moment, so only a waiting gate is ever uncovered by it.
local GATE_SCREEN_SECONDS = 4.5

-- A floor is won and the run goes on. A win that ends the run has a time of return.
function UIState.betweenFloors(phase: RunPhase, returnsAt: number?): boolean
    return phase == "Cleared" and returnsAt == nil
end

-- The top of the tower. Its win leads to a question, not to another floor.
UIState.LAST_FLOOR = 100

function UIState.victoryScreenLapsed(returnsAt: number?, secondsSinceClear: number): boolean
    return returnsAt == nil and secondsSinceClear >= GATE_SCREEN_SECONDS
end

function UIState.isRewardSettlementSnapshot(previous: VictoryStateView?, state: VictoryStateView): boolean
    if previous == nil then
        return false
    end
    local sameVitals = previous.health == state.health
        and previous.maxHealth == state.maxHealth
        and previous.mana == state.mana
        and previous.maxMana == state.maxMana
    local rewardsChanged = previous.level ~= state.level
        or previous.xp ~= state.xp
        or previous.gold ~= state.gold
    return sameVitals and rewardsChanged
end

function UIState.isIdenticalHudSnapshot(previous: VictoryStateView?, state: VictoryStateView): boolean
    if previous == nil then
        return false
    end
    return previous.health == state.health
        and previous.maxHealth == state.maxHealth
        and previous.mana == state.mana
        and previous.maxMana == state.maxMana
        and previous.level == state.level
        and previous.xp == state.xp
        and previous.gold == state.gold
end

function UIState.adoptVictoryBaseline(
    stateRevisionAtClear: number?,
    previousState: VictoryStateView?,
    state: VictoryStateView
): number?
    if stateRevisionAtClear ~= nil then
        return stateRevisionAtClear
    end
    if previousState ~= nil then
        return previousState.revision
    end
    -- Cleared arrived before any StateChanged. The first snapshot is the baseline,
    -- not proof that Tower already returned the player.
    return state.revision
end

function UIState.isVictoryReturnSnapshot(
    phase: RunPhase,
    returnsAt: number?,
    state: VictoryStateView,
    previousState: VictoryStateView?,
    stateRevisionAtClear: number?,
    serverTime: number,
    skipRequested: boolean
): boolean
    if phase ~= "Cleared" then
        return false
    end
    local baseline: number? = stateRevisionAtClear
    if baseline == nil and previousState ~= nil then
        baseline = previousState.revision
    end
    if type(baseline) ~= "number" or state.revision <= baseline then
        return false
    end
    if state.health < state.maxHealth or state.mana < state.maxMana then
        return false
    end
    -- C23 publishes a paid HUD snapshot while the run is still Cleared. That
    -- snapshot can already have full HP/mana, so Skip alone must not dismiss.
    if UIState.isRewardSettlementSnapshot(previousState, state) then
        return false
    end
    -- A duplicate paid snapshot can match the last HUD values except revision.
    -- That is not proof that Tower already returned the player.
    if UIState.isIdenticalHudSnapshot(previousState, state) then
        return false
    end
    return skipRequested or UIState.victoryCountdownRemaining(returnsAt, serverTime) == 0
end

function UIState.snapshotRequestCooldown(): number
    return 3
end

function UIState.canSendSnapshotRequest(nowClock: number, lastSentAt: number): boolean
    if not isFinite(nowClock) or not isFinite(lastSentAt) then
        return false
    end
    return nowClock - lastSentAt >= UIState.snapshotRequestCooldown()
end

function UIState.initialSnapshotDelay(): number
    return 3
end

function UIState.initialSnapshotRetryLimit(): number
    return 6
end

function UIState.initialSnapshotRetryDeadline(): number
    return UIState.initialSnapshotDelay() + UIState.snapshotRequestCooldown() * UIState.initialSnapshotRetryLimit()
end

function UIState.shouldKeepInitialSnapshotRetry(
    hasState: boolean,
    guiAlive: boolean,
    elapsedSinceListen: number,
    attempts: number
): boolean
    if hasState or not guiAlive then
        return false
    end
    if type(elapsedSinceListen) ~= "number" or not isFinite(elapsedSinceListen) then
        return false
    end
    if type(attempts) ~= "number" or not isFinite(attempts) then
        return false
    end
    if attempts >= UIState.initialSnapshotRetryLimit() then
        return false
    end
    return elapsedSinceListen < UIState.initialSnapshotRetryDeadline()
end

function UIState.shouldRequestInitialSnapshot(
    hasState: boolean,
    elapsedSinceListen: number,
    nowClock: number,
    lastSentAt: number,
    hasRemote: boolean,
    attempts: number
): boolean
    if hasState or not hasRemote then
        return false
    end
    if type(elapsedSinceListen) ~= "number" or not isFinite(elapsedSinceListen) then
        return false
    end
    if type(attempts) ~= "number" or attempts >= UIState.initialSnapshotRetryLimit() then
        return false
    end
    if elapsedSinceListen < UIState.initialSnapshotDelay() then
        return false
    end
    return UIState.canSendSnapshotRequest(nowClock, lastSentAt)
end

function UIState.shouldRequestVictorySnapshot(
    phase: RunPhase,
    returnsAt: number?,
    serverTime: number,
    skipRequested: boolean,
    hasRequestSnapshotRemote: boolean
): boolean
    if not hasRequestSnapshotRemote or phase ~= "Cleared" then
        return false
    end
    -- Ask after Skip or after the server deadline, when the return update may be missing.
    return skipRequested or UIState.victoryCountdownRemaining(returnsAt, serverTime) == 0
end

function UIState.canonicalRequestSnapshotPath(): string
    return "ASCEND.Network.RequestSnapshot"
end

-- C13 answers StateChanged first, then RunChanged only while a run still exists.
-- After Tower returns, RequestSnapshot yields StateChanged alone.
function UIState.isVictoryRecoveryState(asked: boolean, revisionAtAsk: number?, stateRevision: number): boolean
    if not asked or not isFinite(stateRevision) then
        return false
    end
    if revisionAtAsk == nil then
        return true
    end
    return isFinite(revisionAtAsk) and stateRevision > revisionAtAsk
end

function UIState.victoryRecoveryReturned(
    asked: boolean,
    gotState: boolean,
    gotRun: boolean,
    elapsedSinceState: number
): boolean
    if not asked or not gotState or gotRun then
        return false
    end
    return isFinite(elapsedSinceState) and elapsedSinceState >= 1
end

function UIState.canonicalSkipReturnPath(): string
    return "ASCEND.Network.SkipReturn"
end

function UIState.skipButtonMinSize(): (number, number)
    return 48, 48
end

function UIState.formatNumber(value: number, fallback: string?): string
    if type(value) ~= "number" or not isFinite(value) then
        return fallback or "--"
    end
    return tostring(math.max(0, math.floor(value)))
end

-- Draft signal for the play copy. Gear starts at level 1 with no target before the first snapshot.
function UIState.isMaxLevel(level: number, target: number): boolean
    return level > 1 and target == 0
end

function UIState.rewardProgress(level: number, xp: number, target: number, leveledUp: boolean): string
    if UIState.isMaxLevel(level, target) then
        return "Level " .. UIState.formatNumber(level) .. "  ·  highest"
    end
    local amount = "XP  " .. UIState.formatNumber(xp)
    return if leveledUp then amount .. "/" .. UIState.formatNumber(target) else amount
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

function UIState.startRunRejectCopy(reason: string?, powerId: string?): (string, string)
    if reason == "Unavailable" and powerId == nil then
        return "Choose a starter power first", "lock"
    end
    return UIState.requestRejectCopy(reason)
end

function UIState.chooseFlamePromptVisible(powerId: string?, starterPowerRejectVisible: boolean): boolean
    return powerId == nil and not starterPowerRejectVisible
end

function UIState.clearedRewardBaseline(
    latest: VictoryStateView?,
    before: VictoryStateView?
): VictoryStateView?
    if latest == nil then
        return nil
    end
    if before ~= nil
        and (before.level ~= latest.level or before.xp ~= latest.xp or before.gold ~= latest.gold)
    then
        return before
    end
    return latest
end

-- `room` is the player's attribute, which stays "Lobby" during Limitless. `isPause`: between two floors or two waves.
function UIState.mayOpenShop(room: any, hasRun: boolean, isPause: boolean): boolean
    return if hasRun then isPause else room ~= "Lobby"
end

function UIState.levelUpBannerVisible(
    isNewClearedRun: boolean,
    previousLevel: number?,
    currentLevel: number,
    currentlyVisible: boolean
): boolean
    if isNewClearedRun then
        return false
    end
    if type(currentLevel) ~= "number" then
        return false
    end
    if previousLevel ~= nil and currentLevel > previousLevel then
        return true
    end
    return currentlyVisible
end

return table.freeze(UIState)
