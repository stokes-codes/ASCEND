-- No engine or mock waves. Hand-step the real enemy service between target lists.
local drive = require("./Drive")
local EnemyService = require("../../src/server/Enemies/EnemyService")
local Tuning = require("../../src/server/Enemies/Tuning")
-- As many as Floor 1 sends today.
local waves = Tuning.encounters[1].waves
assert(#waves == 2, "two waves")
local first, total = waves[1].count, waves[1].count + waves[2].count
local time, clears, spawned = 0, 0, 0
local bodies = {}
local service = EnemyService.new({
    now = function() return time end,
    getSpawnPoints = function() return {vector.zero, vector.one * 20, vector.one * 40} end,
    spawnBody = function(id, _, position)
        spawned += 1
        bodies[id] = {position = position, facing = vector.create(0, 0, -1)}
    end,
    getPose = function(id) return bodies[id] end,
    removeBody = function(id) bodies[id] = nil end,
    halt = function() end,
    pose = function() end,
}, {
    getTargetPosition = function() return nil end,
    onCleared = function(id)
        assert(id == "qa")
        clears += 1
    end,
})
assert(service.SpawnEncounter("qa", 1, 17).ok)
local access = service.Enemies
assert(#access.getTargets("qa") == first)
local function step()
    time += 1/60
    service.Step()
end
local killed = drive(access, "qa", function() return clears == 0 end, step)
assert(killed == total and spawned == total and clears == 1 and not next(bodies))
assert(service.SpawnEncounter("left", 1, 17).ok)
assert(drive(access, "left", function() return false end, step) == 0)
assert(service.GetAliveCount("left") == first and clears == 1)
service.ClearEncounter("left")
assert(not next(bodies))
print("C13 two waves, single clear and cancellation passed")
