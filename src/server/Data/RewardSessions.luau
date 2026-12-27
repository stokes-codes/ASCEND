--!strict
-- Passive read-through view for server snapshots. Bind synchronously on join,
-- before any yielding work. Only the journal owns writes. Never flush on leave.
local DataService = require("./DataService")
type Profile = DataService.Profile
type Result = DataService.Result
type Load = (number) -> (Result, Profile?)
type Session = { player: any, profile: Profile?, loading: boolean, dirty: boolean }

local function new(load: Load)
    local sessions: {[number]: Session} = {}

    local function current(player: any): Session?
        if not player then return nil end
        local session = sessions[player.UserId]
        return if session and session.player == player then session else nil
    end

    local function join(player: any): boolean
        if not player then return false end
        local uid = player.UserId
        if type(uid) ~= "number" or uid == 0 or uid % 1 ~= 0 or math.abs(uid) > 9007199254740991 then
            return false
        end
        if not current(player) then
            sessions[uid] = { player = player, profile = nil, loading = false, dirty = false }
        end
        return true
    end

    local function leave(player: any)
        if current(player) then sessions[player.UserId] = nil end
    end

    -- Called by UserId after settlement or an ambiguous write, even if the
    -- original Player left. A replacement session also needs a fresh snapshot.
    local function invalidate(uid: number)
        local session = sessions[uid]
        if session then
            session.profile = nil
            session.dirty = true
        end
    end

    -- One read per attempt. Schedule a fresh attempt on Conflict/Unavailable.
    -- A refresh failure never changes the outcome of a committed grant.
    local function refresh(player: any): Result
        local session = current(player)
        if not session then return { ok = false, reason = "Invalid" } end
        if session.loading then return { ok = false, reason = "Conflict" } end
        session.loading = true
        session.profile = nil
        session.dirty = false
        local ok, result, profile = pcall(load, player.UserId)
        session.loading = false
        if current(player) ~= session or session.dirty then
            return { ok = false, reason = "Conflict" }
        end
        if not ok or type(result) ~= "table" then return { ok = false, reason = "Unavailable" } end
        if not result.ok then return result end
        if not profile then return { ok = false, reason = "Unavailable" } end
        session.profile = table.clone(profile)
        return { ok = true }
    end

    local function GetProfile(player: any): Profile?
        local session = current(player)
        return if session and session.profile then table.clone(session.profile) else nil
    end

    return table.freeze({
        join = join, leave = leave, refresh = refresh, invalidate = invalidate,
        service = table.freeze({ GetProfile = GetProfile }),
    })
end

return table.freeze({ new = new })
