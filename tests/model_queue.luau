--!strict
-- The models of the enemies load in the order a player meets them. Until its model is here an enemy is made of blocks.
local Foes = require("../src/server/Tower/Foes") :: any
local ModelQueue = require("../src/client/Art/ModelQueue") :: any
local Tuning = require("../src/server/Enemies/Tuning") :: any
local Kinds = require("../src/server/Enemies/Kinds") :: any

local count = 0
local function equal(actual: any, expected: any, what: string)
    count += 1
    if actual ~= expected then
        error(`{what}: expected {expected}, got {actual}`, 2)
    end
end

-- The server's list --
equal(Foes.ahead(1, 1), "HollowStalker", "the only floor of the real game")
equal(string.split(Foes.ahead(1, 100), ",")[1], "HollowStalker", "the first enemy of all")
equal(string.split(Foes.ahead(25, 100), ",")[1], "Cinderlock", "a boss comes first on its floor")
assert(string.find(Foes.ahead(5, 5), "SentinelShardling"), "the helpers of the Sentinel are missing")
for floor = 1, 100 do
    local names = string.split(Foes.ahead(floor, 100), ",")
    local place: { [string]: number } = {}
    for index, name in names do
        equal(place[name], nil, `{name} twice on floor {floor}`)
        place[name] = index
        assert(Kinds[name], `nobody is called {name}`)
    end
    -- Everybody of this floor stands before everybody who only comes later.
    local here, last = 0, 0
    local own: { [string]: boolean } = {}
    for _, wave in Tuning.encounterAt(floor).waves do
        for _, slot in wave.slots or { { kind = "HollowStalker" } } do
            here += if own[slot.kind] then 0 else 1
            own[slot.kind] = true
            assert(place[slot.kind], `{slot.kind} is missing on floor {floor}`)
            last = math.max(last, place[slot.kind])
        end
    end
    assert(last <= here + 1, `floor {floor}: somebody of a later floor comes first`)
    -- Nobody is news on the next floor, nor on the one after it.
    for step = 1, 2 do
        if floor + step <= 100 then
            for _, wave in Tuning.encounterAt(floor + step).waves do
                for _, slot in wave.slots or {} do
                    assert(place[slot.kind], `floor {floor} does not announce {slot.kind} of floor {floor + step}`)
                end
            end
        end
    end
    count += 1
end

-- The queue on the screen --
local queue = ModelQueue.new()
equal(queue.take(), nil, "nothing wanted")
queue.want({ "A", "B", "C" })
equal(queue.take(), "A", "first")
equal(queue.isReady("A"), false, "still loading")
queue.want({ "C", "A", "D" })
equal(queue.take(), "C", "the newest list goes first, and nothing loads twice")
queue.done("A", true)
equal(queue.isReady("A"), true, "here")
queue.done("C", false)
equal(queue.isReady("C"), false, "did not load")
equal(queue.need("C"), false, "failed")
equal(queue.take(), "D", "a model that failed does not try again in every frame")
queue.want({ "C" })
equal(queue.take(), "C", "but it does on the next floor")
equal(queue.need("E"), true, "somebody new")
equal(queue.need("E"), false, "asked in the next frame")
equal(queue.take(), "E", "an enemy that already stands here goes before those that come later")
equal(queue.take(), "B", "what was wanted earlier still comes")
equal(queue.take(), nil, "and nothing is left")
queue.done("E", true)
queue.need("E")
equal(queue.take(), nil, "what is here never loads again")

print(`{count} model queue checks passed`)
