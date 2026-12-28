--!strict
-- Private, in-memory receipt model shared by the CLI and isolated Studio place.
local function new(isBoss: (number) -> boolean)
    type Record = {owner: number, confirmed: boolean}
    type Store = {[string]: Record}
    type Session = {owner: number, run: string, floor: number, pending: string?, live: boolean}
    local records: Store = {}
    local sessions: {[number]: Session?} = {}
    local events: {{run: string, floor: number, phase: string, settled: boolean?}} = {}
    local writes = 0
    local serial = 0

    local function key(s: Session): string
        return `{s.owner}/{s.run}/{s.floor}`
    end

    local function emit(s: Session, phase: string, settled: boolean?)
        table.insert(events, {run=s.run, floor=s.floor, phase=phase, settled=settled})
    end

    local function start(owner: number): Session
        assert(not sessions[owner])
        for _, record in records do
            assert(record.owner ~= owner or record.confirmed, "resolve outstanding receipt before retry")
        end
        serial += 1
        local s: Session = {owner=owner, run=`attempt-{serial}`, floor=1, live=true, pending=nil}
        sessions[owner] = s
        emit(s, "Combat")
        return s
    end

    local function detach(s: Session)
        if sessions[s.owner] == s then sessions[s.owner] = nil end
        s.live = false
    end

    -- Model the two independent failure windows after a durable victory record.
    local function reconcile(owner: number, id: string, loseReply: boolean): boolean
        local record = records[id]
        if not record or record.owner ~= owner then return false end
        if not record.confirmed then
            record.confirmed = true
            writes += 1
        end
        return not loseReply
    end

    local function resolve(s: Session, id: string, won: boolean): boolean
        if sessions[s.owner] ~= s or not s.live or s.pending or key(s) ~= id then return false end
        if won then
            assert(not records[id])
            records[id] = {owner=s.owner, confirmed=false}
            s.pending = id
        else
            emit(s, "Defeat")
            emit(s, "Sanctuary")
            detach(s)
        end
        return true
    end

    local function acknowledge(s: Session, id: string): boolean
        if sessions[s.owner] ~= s or s.pending ~= id or not records[id].confirmed then return false end
        s.pending = nil
        if isBoss(s.floor) then
            emit(s, "Conquest", true)
            emit(s, "Sanctuary")
            detach(s)
        else
            emit(s, "Cleared", true)
            s.floor += 1
            emit(s, if isBoss(s.floor) then "Boss" else "Combat")
        end
        return true
    end

    return {
        start = start, detach = detach, key = key, resolve = resolve,
        reconcile = reconcile, acknowledge = acknowledge,
        sessions = sessions, records = records, events = events,
        writes = function(): number return writes end,
    }
end

return new
