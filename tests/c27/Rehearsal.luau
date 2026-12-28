--!strict
-- Manual test inputs only. Each instance belongs to one server-side rehearsal.
type Floor = {name: string, waves: {{string}}, temporaryBoss: boolean?}
type Event = {run: string, floor: number, phase: string, settled: boolean?}
type Marker = {id: string, kind: string, feet: {number}}
type Room = {size: {number}, entry: {number}, waves: {{{number}}}, blocks: {{number}}}

-- Require flat support and six studs of headroom at each marker.
local function checkFeet(room: Room, point: {number})
    local supported = false
    for _, b in room.blocks do
        -- Transform the marker into the block's local horizontal axes.
        local a = math.rad(b[7] or 0)
        local x, z = point[1]-b[1], point[3]-b[3]
        local dx = math.abs(x*math.cos(a)-z*math.sin(a)) - b[4]/2
        local dz = math.abs(x*math.sin(a)+z*math.cos(a)) - b[6]/2
        local top = b[2]+b[5]/2
        if not b[7] and top == point[2] and dx <= -3 and dz <= -3 then
            supported = true
        elseif top > point[2] and b[2]-b[5]/2 < point[2]+6 then
            assert(math.max(dx,0)^2 + math.max(dz,0)^2 >= 9, "blocked marker")
        end
    end
    assert(supported, "unsupported marker")
end

local function new(run: string, floors: {Floor}, rooms: {Room})
    assert(run ~= "" and #floors == 5 and #rooms == #floors)
    for n, floor in floors do
        local room = rooms[n]
        checkFeet(room, room.entry)
        assert(#room.waves == #floor.waves and (floor.temporaryBoss == true) == (n == 5))
        for w, wave in floor.waves do
            assert(#wave > 0 and #room.waves[w] == #wave)
            for _, point in room.waves[w] do
                checkFeet(room, point)
                assert(math.abs(point[1])+3 <= room.size[1]/2 and math.abs(point[3])+3 <= room.size[2]/2)
            end
        end
    end
    local events: {Event} = {}
    local live: {[string]: Marker} = {}
    local receipts: {[string]: boolean} = {}
    local floor, wave, active, pending = 1, 0, true, false
    local function key(): string return `{run}/{floor}` end
    local function emit(phase: string, settled: boolean?)
        table.insert(events, {run=run, floor=floor, phase=phase, settled=settled})
    end
    local function spawn()
        wave += 1
        for i, kind in floors[floor].waves[wave] do
            local id = `{key()}/{wave}/{i}`
            live[id] = {id=id, kind=kind, feet=rooms[floor].waves[wave][i]}
        end
    end
    local function enter()
        wave = 0
        emit(if floors[floor].temporaryBoss then "Boss" else "Combat")
        spawn()
    end
    local function leave()
        active = false
        table.clear(live)
        emit("Sanctuary")
    end
    local function clear(id: string): boolean
        if not active or pending or not live[id] then return false end
        live[id] = nil
        if not next(live) then
            if wave < #floors[floor].waves then spawn() else pending = true end
        end
        return true
    end
    local function confirm(id: string, accepted: boolean): boolean
        if not active or not pending or id ~= key() or receipts[id] or not accepted then return false end
        receipts[id] = true
        pending = false
        if floors[floor].temporaryBoss then
            emit("Conquest", true)
            leave()
        else
            emit("Cleared", true)
            floor += 1
            enter()
        end
        return true
    end
    local function defeat(): boolean
        if not active or pending then return false end
        emit("Defeat")
        leave()
        return true
    end
    enter()
    return {
        events=events, live=live, receipts=receipts, clear=clear, confirm=confirm, defeat=defeat,
        floor=function() return floor end, wave=function() return wave end,
        pending=function(): string? return if pending then key() else nil end,
        active=function() return active end,
    }
end
return new
