--!strict
-- Standalone fake standard DataStore. Never enables Studio storage access.
local Adapter = require("../src/server/Data/RewardStoreAdapter")
local reads, writes, calls = 0, 0, 0
local stored: any = nil
local fail = false
local conflict = false
local info: any = nil
local ids: {number} = {}
local tags: any = {}
local function version(users: {number}, metadata: any)
    return {
        GetUserIds = function() return users end,
        GetMetadata = function() return metadata end,
    }
end
local store = {}
function store:GetAsync(key: string, options: any)
    assert(key == "profile/17" and options.UseCache == false)
    reads += 1
    if fail then error("read outage") end
    return stored, info
end
function store:UpdateAsync(_key: string, edit: any)
    calls += 1
    if fail then error("write outage") end
    local value, users, metadata = edit(stored, info)
    if conflict then
        conflict = false
        stored = 8
        info = version({ 17, 18 }, { source = "newer" })
        value, users, metadata = edit(stored, info)
    end
    if value == nil then return nil end
    stored, ids, tags = value, users, metadata
    info = version(ids, tags)
    writes += 1
    return stored, info
end
local adapter = Adapter.new(store, function(name)
    assert(name == "DataStoreGetOptions")
    return { UseCache = true }
end)
local key = "profile/17"
local function add(old: any): number return (old or 0) + 1 end
assert(adapter.read(key) == nil)
assert(reads == 1 and calls == 0)
assert(adapter.update(key, add) == 1)
assert(#ids == 1 and ids[1] == 17)
conflict = true
assert(adapter.update(key, add) == 9)
assert(ids[2] == 18 and tags.source == "newer")
assert(adapter.update(key, function() return nil end) == nil)
assert(adapter.read(key) == 9 and calls == 3 and writes == 2)
fail = true
assert(not pcall(adapter.read, key))
assert(not pcall(adapter.update, key, add))
fail = false
info = nil
assert(not pcall(adapter.update, key, add))
stored = nil
assert(not pcall(adapter.update, "profile/0", add))
assert(adapter.update("profile/-1", add) == 1 and #ids == 0)

-- Use the actual staged journal over the fake store, retaining only persistent
-- values across service recreation. An uncached read must see pending work.
local Journal = require("../src/server/Data/RewardJournal")
stored, info, writes = nil, nil, 0
local journal = Journal.new(adapter.update, nil, adapter.read)
assert(journal.enqueue(17, "checkpoint", 48, 40).ok)
local restarted = Journal.new(adapter.update, nil, adapter.read)
assert(restarted.resume(17).ok)
assert(restarted.resume(17).ok)
local loaded, profile = restarted.load(17)
assert(loaded.ok and profile and profile.level == 2 and profile.xp == 8 and profile.gold == 40)
assert(writes == 2 and ids[1] == 17)
fail = true
local unavailable, missing = restarted.load(17)
assert(not unavailable.ok and unavailable.reason == "Unavailable" and missing == nil)
-- Simulate a backend that masks callback failures as cancellations. Even
-- after one good candidate, the last invocation must complete successfully.
local maskedErrors = 0
local masked = Adapter.new({
    UpdateAsync = function(_: any, _: string, edit: any)
        local candidate = edit(nil, nil)
        if type(candidate) == "table" then
            candidate.encounters = {} -- competing base still needs this grant
        end
        local ok = pcall(edit, candidate, nil) -- existing value without key info
        if not ok then maskedErrors += 1 end
        return nil
    end,
}, function() return {} end)
assert(not pcall(masked.update, key, add), "masked callback error looked like a cancel")
local failedJournal = Journal.new(masked.update, nil, masked.read)
local failedResult = failedJournal.enqueue(17, "masked", 48, 40)
assert(not failedResult.ok and failedResult.reason == "Unavailable")
assert(maskedErrors == 2)
local neverCalled = Adapter.new({
    UpdateAsync = function() return nil end,
}, function() return {} end)
assert(not pcall(neverCalled.update, key, add), "missing callback looked like a cancel")
print("Reward store adapter checks passed")
