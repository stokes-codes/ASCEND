--!strict
-- Every floor of the tower is its own room (Joshua, 2026-12-30). Run: luau tests/room_mix.luau
local RoomMix = require("../src/server/Tower/RoomMix") :: any

local count = 0
local function check(ok: boolean, message: string)
    count += 1
    if not ok then
        error(message, 2)
    end
end

local WholeRooms = require("../src/server/Tower/WholeRooms") :: any
local BOSSES = { [25] = true, [50] = true, [75] = true, [100] = true }
local function key(mix: any): string
    return `{mix.realm} {mix.layout} {mix.mirrored} {mix.landmark} {mix.cover} {mix.mood}`
end

-- Floors 1 to 5 keep the rooms they have.
for floor = 1, 5 do
    check(RoomMix.of(floor) == nil, `floor {floor} has a room already`)
end

-- Gemini's whole rooms: one to a boss, four more to every realm, none twice.
local wholes, perRealm = {}, { 0, 0, 0, 0 }
for floor, whole in WholeRooms do
    check(not wholes[whole.asset], `{whole.asset} is there twice`)
    wholes[whole.asset] = true
    perRealm[math.ceil(floor / 25)] += 1
end
for realm = 1, 4 do check(perRealm[realm] == 5, `realm {realm}: {perRealm[realm]} whole rooms`) end

local seen: { [string]: number } = {}
local rooms: { [string]: number } = {}
for floor = 6, 100 do
    local mix = RoomMix.of(floor)
    check(mix ~= nil, `floor {floor} has a mix`)
    check(mix.realm == math.ceil(floor / 25), `floor {floor}: realm {mix.realm}`)
    check(not BOSSES[floor] or WholeRooms[floor] ~= nil, `floor {floor}: a boss without a room`)
    check((table.find(RoomMix.layouts, mix.layout) == nil) == (WholeRooms[floor] ~= nil), `floor {floor}: {mix.layout}`)
    check(table.find(RoomMix.moods[mix.realm], mix.mood) ~= nil, `floor {floor}: mood {mix.mood}`)
    check(table.find(RoomMix.landmarks[mix.realm], mix.landmark) ~= nil or WholeRooms[floor] ~= nil, `floor {floor}: {mix.landmark}`)
    local text = key(mix)
    check(seen[text] == nil, `floor {floor} is floor {seen[text]} again`)
    seen[text] = floor
    -- The same shape may come back in a realm, but never round the same landmark. A mirror image is no new room.
    local plain = `{mix.realm} {mix.layout} {mix.landmark}`
    check(rooms[plain] == nil, `floor {floor} feels like floor {rooms[plain]}`)
    rooms[plain] = floor
    check(key(RoomMix.of(floor)) == text, `floor {floor} is the same for everybody`)
end

for floor = 7, 100 do
    local here, before = RoomMix.of(floor), RoomMix.of(floor - 1)
    for _, part in { "layout", "landmark", "cover", "mood" } do
        check(here[part] ~= before[part], `floors {floor - 1} and {floor} share the {part} {here[part]}`)
    end
end
for floor = 6, 100 do
    for later = floor + 1, math.min(100, floor + 5) do
        check(RoomMix.of(floor).layout ~= RoomMix.of(later).layout, `floors {floor} and {later} have one shape`)
    end
end

-- Every shape and every landmark is used in every realm.
for realm = 1, 4 do
    local layouts, landmarks, moods = {}, {}, {}
    for floor = math.max(6, realm * 25 - 24), realm * 25 - 1 do
        local mix = RoomMix.of(floor)
        layouts[mix.layout], landmarks[mix.landmark], moods[mix.mood] = true, true, true
    end
    for _, name in RoomMix.layouts do check(layouts[name] ~= nil, `realm {realm} misses {name}`) end
    for _, name in RoomMix.landmarks[realm] do check(landmarks[name] ~= nil, `realm {realm} misses {name}`) end
    for _, name in RoomMix.moods[realm] do check(moods[name] ~= nil, `realm {realm} misses {name}`) end
end
check(#RoomMix.layouts == 10, "ten shapes")

-- Names of one realm never appear in another: a new realm has new things to see.
local owner: { [string]: number } = {}
for realm = 1, 4 do
    for _, list in { RoomMix.landmarks[realm], RoomMix.moods[realm] } do
        for _, name in list do
            check(owner[name] == nil, `{name} is in realms {owner[name]} and {realm}`)
            owner[name] = realm
        end
    end
end
for _, floor in { 0, 101, 6.5 } do
    check(RoomMix.of(floor) == nil, `no floor {floor}`)
end
print(`Room mix checks passed ({count})`)
