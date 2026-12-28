--!strict
-- Staged B01 storage boundary. Only trusted server clears may call enqueue.
-- Inject a per-key atomic update: retry the transform on contention, cancel on nil,
-- return the committed value, throw on failure. No service or live store is opened here.
local Progression = require("../Progression/ProgressionService")
local Economy = require("../Economy/EconomyService")
local Rewards = require("../Progression/EncounterRewards")
local Tuning = require("./Tuning")
local DataService = require("./DataService")
local StoreAdapter = require("./RewardStoreAdapter")

type Profile = DataService.Profile
type Result = DataService.Result
type Entry = { xp: number, gold: number, xpDone: boolean, goldDone: boolean }
type Record = { schema: number, profile: Profile, encounters: { [string]: Entry } }
type Update = (key: string, transform: (any) -> Record?) -> Record?
type Grant = (player: any, amount: number, transactionId: string) -> Result
local MAX_SAFE = 9007199254740991

-- Schema 1 was issued with this ceiling. Never reinterpret old debt using live tuning.
local SCHEMA_1_MAX = 1000

-- Conservative schema 1 admission guard: budget 256 bytes per canonical
-- receipt (128 ASCII id bytes, four fields and punctuation). Keep a MiB
-- outside the receipt budget for profile overhead and settlement growth.
-- Verify actual encoded sizes in Studio before activation. Never age out a
-- GUID: a delayed server could then replay it as a new payment.
local RECEIPT_LIMIT = 12288
local MAX_FAILED_RECEIPTS = 4

-- A busy grant can conflict before reaching storage. Bound that work
-- alongside outages while preserving the reason for worker backoff.
local function retryable(answer: Result): boolean
    return not answer.ok and (answer.reason == "Unavailable" or answer.reason == "Conflict")
end

local function freeSlots(r: Record): number
    local remaining = RECEIPT_LIMIT
    for _ in r.encounters do
        remaining -= 1
        if remaining == 0 then break end
    end
    return remaining
end

local function validUser(uid: number): boolean
    return type(uid) == "number" and uid ~= 0 and math.abs(uid) <= MAX_SAFE and uid % 1 == 0
end

local function integer(n: any, limit: number): boolean
    return type(n) == "number" and n >= 0 and n <= limit and n % 1 == 0
end

local function validId(id: any): boolean
    return type(id) == "string" and #id > 0 and #id <= 128 and string.match(id, "^[%w_:%-]+$") ~= nil
end

-- Schema 1 rebuilds the root and exposes shallow profile copies. Reject
-- extensions at every level until a compatible migration defines them.
local function validProfile(p: any): boolean
    if type(p) ~= "table" then return false end
    for key in pairs(p) do
        if key ~= "version" and key ~= "level" and key ~= "xp" and key ~= "gold" then return false end
    end
    return p.version == 1 and integer(p.level, MAX_SAFE) and p.level >= 1
        and integer(p.xp, MAX_SAFE) and integer(p.gold, MAX_SAFE)
end

local function valid(r: any): boolean
    if type(r) ~= "table" or r.schema ~= 1 or not validProfile(r.profile) or type(r.encounters) ~= "table" then
        return false
    end
    for key in pairs(r) do
        if key ~= "schema" and key ~= "profile" and key ~= "encounters" then return false end
    end
    for id, e in r.encounters do
        if not validId(id) or type(e) ~= "table" or not integer(e.xp, SCHEMA_1_MAX)
            or not integer(e.gold, SCHEMA_1_MAX) or type(e.xpDone) ~= "boolean"
            or type(e.goldDone) ~= "boolean" or (e.xp == 0 and not e.xpDone)
            or (e.gold == 0 and not e.goldDone)
            -- Schema 1 never pays positive Gold before XP. A zero component
            -- starts complete, so XP-only entitlements remain valid.
            or (e.gold > 0 and e.goldDone and not e.xpDone) then
            return false
        end
        for key in pairs(e) do
            if key ~= "xp" and key ~= "gold" and key ~= "xpDone" and key ~= "goldDone" then return false end
        end
    end
    return true
end

local function fail(reason: string): Result
    return { ok = false, reason = reason }
end

-- Preserve the public failure reason through the component services.
-- Identity distinguishes shared budget exhaustion from a backend error.
local budgetDenied = fail("Unavailable")
table.freeze(budgetDenied)

-- Optional read must bypass stale caches, return nil only for absence and throw
-- on failure. All grant decisions still use the atomic transform's latest base.
local function new(update: Update, admissionLimit: number?, read: ((string) -> any)?)
    -- A caller may tighten admission, never expand it beyond tuning or schema.
    local cap = math.min(admissionLimit or Tuning.maxGrant, Tuning.maxGrant, SCHEMA_1_MAX)
    assert(integer(cap, SCHEMA_1_MAX) and cap >= 1, "invalid admission cap")
    local jobs: { [number]: boolean } = {}
    local busy: { [number]: boolean } = {}
    local resumeAfter: {[number]: string} = {}

    -- Serialize this server's writes before yielding. Other servers must compete
    -- on the same key. Never write a cached profile back on leave.
    local function transact(uid: number, edit: ((Record) -> Result?)?, recoveryScan: boolean?): (Result, Record?)
        if not validUser(uid) then
            return fail("Invalid"), nil
        end
        if busy[uid] then
            return fail("Conflict"), nil
        end
        busy[uid] = true
        local result: Result = fail("Unavailable")
        local observed: Record? = nil
        local function transform(old: any): Record?
            -- This callback may run multiple times. Use only the latest base.
            observed = nil
            result = fail("Unavailable")
            local r: Record
            if old == nil then
                r = { schema = 1, profile = { version = 1, level = Tuning.startLevel, xp = 0, gold = 0 }, encounters = {} }
            elseif valid(old) then
                r = { schema = 1, profile = table.clone(old.profile), encounters = table.clone(old.encounters) }
            else
                -- A bad stored record needs intervention, not a timed retry.
                -- Keep load and live-grant failures closed as Unavailable.
                if recoveryScan then result = fail("Invalid") end
                return nil
            end
            -- A read or unchanged pending replay cancels without committing.
            local decision = if edit then edit(r) else nil
            if not decision then
                observed = r
                result = { ok = true } :: Result
                return nil
            end
            result = decision
            if not result.ok then
                return nil
            end
            assert(validProfile(r.profile), "invalid profile after grant")
            return r
        end
        local key = "profile/" .. string.format("%.0f", uid)
        local function execute(): Record?
            if not edit and read then
                return transform(read(key))
            end
            return update(key, transform)
        end
        local ok, saved = pcall(execute)
        busy[uid] = nil
        if not ok and StoreAdapter.isBudgetDenied(saved) then return budgetDenied, nil end
        if not ok then return fail("Unavailable"), nil end
        if observed then return result, observed end
        if result.ok and saved == nil then
            return fail("Unavailable"), nil
        end
        return result, saved
    end

    -- Advisory only. Gate new runs before capacity is exhausted. This read
    -- cannot reserve a slot, so recheck inside every atomic admission attempt.
    local function remainingSlots(uid: number): (Result, number?)
        local result, r = transact(uid, nil)
        return result, if r then freeSlots(r) else nil
    end

    local function enqueue(uid: number, id: string, xp: number, gold: number): Result
        if not validId(id) or not integer(xp, SCHEMA_1_MAX) or not integer(gold, SCHEMA_1_MAX) then
            return fail("Invalid")
        end
        local result = transact(uid, function(r): Result?
            local e = r.encounters[id]
            if e then
                if e.xp ~= xp or e.gold ~= gold then
                    return fail("Invalid")
                end
                -- Duplicate means fully settled to Tower. A pending replay must continue.
                if e.xpDone and e.goldDone then
                    return fail("Duplicate")
                end
                return nil
            elseif xp > cap or gold > cap then
                return fail("Invalid")
            elseif freeSlots(r) == 0 then
                -- Do not acknowledge unseen debt. The caller must retain it.
                return fail("Unavailable")
            else
                r.encounters[id] = { xp = xp, gold = gold, xpDone = xp == 0, goldDone = gold == 0 }
            end
            return { ok = true }
        end)
        return result
    end

    -- Mutate only the current transform's candidate. A retry always gets a
    -- fresh profile and cloned receipt, including after another server wins.
    local function applyTo(r: Record, kind: string, amount: number, id: string, change: (Profile) -> ()): Result
        local prior = r.encounters[id]
        if not prior or amount ~= (if kind == "Experience" then prior.xp else prior.gold) then
            return fail("Invalid")
        end
        local e = table.clone(prior)
        if kind == "Experience" then
            if e.xpDone then return fail("Duplicate") end
            e.xpDone = true
        else
            if e.goldDone then return fail("Duplicate") end
            if not e.xpDone then return fail("Conflict") end
            e.goldDone = true
        end
        change(r.profile)
        r.encounters[id] = e
        return { ok = true }
    end

    -- Single-component boundary for partial recovery and injected services.
    local applyGrant: DataService.ApplyGrant = function(player, kind, amount, id, change)
        if not player or not validId(id) or (kind ~= "Experience" and kind ~= "Gold")
            or not integer(amount, SCHEMA_1_MAX) or amount == 0 then
            return fail("Invalid")
        end
        local result = transact(player.UserId, function(r): Result
            return applyTo(r, kind, amount, id, change)
        end)
        return result
    end

    -- XP and Gold keep distinct receipts and run in order through the existing
    -- services. No nested storage operation or external effect in the transform.
    local function settle(uid: number, id: string, xp: number, gold: number): Result
        local result = transact(uid, function(r): Result?
            local e = r.encounters[id]
            if not e or e.xp ~= xp or e.gold ~= gold then return fail("Invalid") end
            if e.xpDone and e.goldDone then return nil end
            local stage: DataService.ApplyGrant = function(_, kind, amount, tx, change)
                return applyTo(r, kind, amount, tx, change)
            end
            local pay = Rewards.new(Progression.new(stage), Economy.new(stage))
            return pay({ UserId = uid }, id, if e.xpDone then 0 else xp, if e.goldDone then 0 else gold)
        end)
        return result
    end

    -- Bind to a dedicated key namespace. Preserve user IDs and metadata in
    -- the caller's storage adapter if that backend stores either separately.
    local function load(uid: number): (Result, Profile?)
        local result, r = transact(uid, nil)
        return result, if r then table.clone(r.profile) else nil
    end

    -- One pass on join or worker retry. A failed entry must not starve later ones.
    local function recoverPass(uid: number, experience: Grant?, gold: Grant?): Result
        local result, r = transact(uid, nil, true)
        if not r then
            if not result.ok and result.reason == "Invalid" then resumeAfter[uid] = nil end
            return result
        end
        local player = { UserId = uid }
        local failures = 0
        local function paid(grant: Grant, amount: number, id: string): boolean
            -- Preserve the original result object for shared denial detection.
            local ok, answer = pcall(grant, player, amount, id)
            if not ok or type(answer) ~= "table" then
                failures += 1
                result = fail("Unavailable")
                return false
            end
            if answer.ok == true or (answer.ok == false and answer.reason == "Duplicate") then return true end
            result = if answer.ok == false and answer.reason then answer else fail("Unavailable")
            if retryable(result) then failures += 1 end
            return false
        end
        -- Stable ordering survives a reshuffled read. This cursor is only
        -- a fairness hint. Every pass wraps and rechecks durable receipts.
        local pending: {string} = {}
        for id, e in r.encounters do
            if not (e.xpDone and e.goldDone) then table.insert(pending, id) end
        end
        table.sort(pending)
        local after = resumeAfter[uid]
        local start = 1
        if after then
            while start <= #pending and pending[start] <= after do start += 1 end
        end
        local previous: string? = nil
        for offset = 0, #pending - 1 do
            local id = pending[(start - 1 + offset) % #pending + 1]
            local e = r.encounters[id]
            if experience and gold then
                if (e.xpDone or paid(experience, e.xp, id)) and not e.goldDone then
                    paid(gold, e.gold, id)
                end
            else
                local settled = settle(uid, id, e.xp, e.gold)
                if not settled.ok then
                    if retryable(settled) then failures += 1 end
                    result = settled
                end
            end
            if rawequal(result, budgetDenied) then
                -- A failed write can consume the whole window. Resume at
                -- the denied receipt, even if its XP already committed.
                if previous then resumeAfter[uid] = previous end
                return result
            end
            previous = id
            if failures >= MAX_FAILED_RECEIPTS then
                resumeAfter[uid] = id
                return result
            end
        end
        resumeAfter[uid] = nil
        return result
    end

    -- Live payment and recovery share one per-user reservation across yields.
    -- Conflict before admission means the caller must retain and retry that ID.
    local function runJob(uid: number, job: () -> Result): Result
        if not validUser(uid) then return fail("Invalid") end
        if jobs[uid] then return fail("Conflict") end
        jobs[uid] = true
        local ok, answer = pcall(job)
        jobs[uid] = nil
        if not ok then return fail("Unavailable") end
        return answer
    end

    local function recover(uid: number, experience: Grant, gold: Grant): Result
        return runJob(uid, function(): Result
            return recoverPass(uid, experience, gold)
        end)
    end

    local function grantEncounterRewards(player: any, id: string, xp: number, gold: number): Result
        if not player then return fail("Invalid") end
        local uid = player.UserId
        return runJob(uid, function(): Result
            local saved = enqueue(uid, id, xp, gold)
            if not saved.ok or (xp == 0 and gold == 0) then return saved end
            return settle(uid, id, xp, gold)
        end)
    end

    return {
        -- Only retire a stopped or abandoned scan. Leaving the game
        -- does not end an offline retry. No persisted receipt is removed.
        forgetCursor = (function(uid: number)
            resumeAfter[uid] = nil
        end) :: ((number) -> ())?,
        remainingSlots = remainingSlots,
        enqueue = enqueue, applyGrant = applyGrant, load = load, recover = recover,
        grantEncounterRewards = grantEncounterRewards,
        resume = function(uid: number): Result
            return runJob(uid, function(): Result
                return recoverPass(uid, nil, nil)
            end)
        end,
    }
end

return table.freeze({ new = new, receiptLimit = RECEIPT_LIMIT })
