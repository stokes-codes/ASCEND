--!strict
-- Passive B01 composition. Construct once per server with its shared journal.
-- No player bindings, remotes or live storage here. Tower retains the original
-- entitlement until confirmed, including on pre-admission Conflict.
-- Only trusted Tower calls grant. A departed Player can identify previously
-- earned debt by UserId. Only the current session receives the refreshed view.
local DataService = require("./DataService")
local Sessions = require("./RewardSessions")
local Recovery = require("./RewardRecovery")
type Result = DataService.Result
type Journal = {
    resume: (number) -> Result,
    forgetCursor: ((number) -> ())?,
    load: (number) -> (Result, DataService.Profile?),
    grantEncounterRewards: (any, string, number, number) -> Result,
}
type Schedule = (number, () -> ()) -> ()

local function new(journal: Journal, schedule: Schedule, publish: (any) -> boolean?, report: (number, string) -> ())
    local sessions = Sessions.new(journal.load)
    local players: {[number]: any} = {}
    local needsScan: {[number]: boolean} = {}
    local scanning: {[number]: boolean} = {}
    local reading: {[number]: boolean} = {}
    local publishing: {[number]: {}} = {}
    -- Only current sessions need a reminder after their timer was rejected.
    -- A later grant normally refreshes without scanning the journal.
    local missedScan: {[number]: boolean} = {}
    local stopped = false

    local function retireScan(uid: number)
        local forget = journal.forgetCursor
        if forget then forget(uid) end
    end

    local function invalidate(uid: number)
        reading[uid] = nil
        publishing[uid] = nil
        sessions.invalidate(uid)
    end

    -- Retry an explicit rejection or exception once, without repeating any
    -- storage work. The publisher must build a fresh, owner-only snapshot.
    -- Successful handoff is not acknowledgement from the client.
    local function push(uid: number, player: any)
        local token = {}
        publishing[uid] = token
        local sent, accepted = pcall(publish, player)
        if publishing[uid] ~= token then return end
        if sent and accepted ~= false then
            publishing[uid] = nil
            return
        end
        pcall(report, uid, "PublishFailed")
        if publishing[uid] ~= token then return end
        local scheduling = true
        local function retry()
            if publishing[uid] ~= token then return end
            publishing[uid] = nil
            if scheduling then
                pcall(report, uid, "PublishScheduleFailed")
                return
            end
            local ok, result = pcall(publish, player)
            if not ok or result == false then pcall(report, uid, "PublishRetryFailed") end
        end
        local queued = pcall(schedule, 1, retry)
        scheduling = false
        if not queued and publishing[uid] == token then
            publishing[uid] = nil
            pcall(report, uid, "PublishScheduleFailed")
        end
    end

    local function process(uid: number): Result
        if needsScan[uid] then
            -- Clear before yielding so a new request can mark another scan.
            needsScan[uid] = nil
            scanning[uid] = true
            local ok, result = pcall(journal.resume, uid)
            scanning[uid] = nil
            if stopped then
                -- A yielding write may recreate the hint after stop.
                retireScan(uid)
                return { ok = true }
            end
            if not ok then
                needsScan[uid] = true
                return { ok = false, reason = "Unavailable" }
            end
            if not result.ok then
                if result.reason ~= "Invalid" then needsScan[uid] = true end
                return result
            end
            if needsScan[uid] then return { ok = true } end
        end
        -- A failed profile read retries only this stage. Never make a HUD
        -- failure change the returned payment result or repeat a grant.
        local player = players[uid]
        if not player then return { ok = true } end
        -- One worker serializes reads per user. Invalidation while yielding
        -- already requested a fresh pass, or the player left. Finish this
        -- obsolete attempt quietly so the queued pass runs without backoff.
        reading[uid] = true
        local loaded = sessions.refresh(player)
        local superseded = not reading[uid]
        reading[uid] = nil
        if superseded then return { ok = true } end
        if not loaded.ok then return loaded end
        if not stopped and players[uid] == player and not needsScan[uid] then
            push(uid, player)
        end
        return { ok = true }
    end

    local worker = Recovery.new(process, schedule, function(uid, reason)
        -- Retire offline flags before reporting can re-enter. Preserve an
        -- unfinished scan for the next grant in this same session.
        if reason == "ScheduleFailed" then
            retireScan(uid)
            if players[uid] and needsScan[uid] then missedScan[uid] = true end
            needsScan[uid] = nil
        end
        report(uid, reason)
    end)
    local function requestScan(uid: number, discovery: boolean): boolean
        if stopped or type(uid) ~= "number" or uid == 0 or uid % 1 ~= 0 or math.abs(uid) > 9007199254740991 then
            return false
        end
        if discovery and not worker.canDiscover(uid) then return false end
        missedScan[uid] = nil
        needsScan[uid] = true
        invalidate(uid)
        return worker.request(uid, discovery)
    end

    local function recover(uid: number): boolean
        return requestScan(uid, false)
    end

    -- A listing is a hint, not evidence of new debt. Local sessions already
    -- recover on join and on ambiguous writes. Consume their keys without
    -- invalidating the HUD. Explicit recover requests still force a fresh scan.
    local function admitOffline(uid: number): boolean
        if stopped then return false end
        if players[uid] or scanning[uid] then return true end
        return requestScan(uid, true)
    end

    local function join(player: any): boolean
        if stopped or not sessions.join(player) then return false end
        players[player.UserId] = player
        return recover(player.UserId)
    end

    local function leave(player: any)
        if not player then return end
        if players[player.UserId] == player then
            missedScan[player.UserId] = nil
            publishing[player.UserId] = nil
            players[player.UserId] = nil
            reading[player.UserId] = nil
        end
        sessions.leave(player)
    end

    local function grant(player: any, id: string, xp: number, gold: number): Result
        if stopped then return { ok = false, reason = "Unavailable" } end
        local result = journal.grantEncounterRewards(player, id, xp, gold)
        if stopped then return result end
        if result.ok or result.reason == "Duplicate" then
            local uid = player.UserId
            if players[uid] and missedScan[uid] then
                recover(uid)
            elseif players[uid] then
                invalidate(uid)
                worker.request(uid)
            end
        elseif result.reason == "Unavailable" then
            -- An acknowledgement may have been lost after a durable write.
            recover(player.UserId)
        end
        return result
    end

    return table.freeze({
        join = join, leave = leave, recover = recover, service = sessions.service,
        admitOffline = admitOffline,
        grantEncounterRewards = grant,
        stop = function()
            stopped = true
            worker.stop()
            for uid in needsScan do retireScan(uid) end
            for uid in scanning do retireScan(uid) end
            for _, player in players do sessions.leave(player) end
            table.clear(publishing)
            table.clear(scanning)
            table.clear(reading)
            table.clear(players)
            table.clear(missedScan)
            table.clear(needsScan)
        end,
    })
end

return table.freeze({ new = new })
