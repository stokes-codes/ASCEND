--!strict
-- Offline B02 model. One user's fake disk survives a crash. XP is
-- cumulative here, before progression converts it to levels.
type Ticket = {id: string, xp: number, gold: number}
type Receipt = {xp: number, gold: number, paidXP: boolean, paidGold: boolean}
type Disk = {receipts: {[string]: Receipt}, xp: number, gold: number, writes: number}
type Step = "admit" | "xp" | "gold"
type Fault = "before" | "lost" | "none"
local steps: {Step} = {"admit", "xp", "gold"}
local clear: Ticket = {id="floor1", xp=48, gold=40}

local function blank(): Disk
    return {receipts={}, xp=0, gold=0, writes=0}
end

-- Each call observes the latest committed record, never a server cache.
-- Both a dropped write and a lost reply look ambiguous to the caller.
local function update(d: Disk, t: Ticket, step: Step, fault: Fault): string
    local r = d.receipts[t.id]
    if r and (r.xp ~= t.xp or r.gold ~= t.gold) then return "Mismatch" end
    if fault == "before" then return "Unknown" end
    if step == "admit" then
        if r then return "Duplicate" end
        d.receipts[t.id] = {xp=t.xp, gold=t.gold, paidXP=false, paidGold=false}
    elseif not r then
        return "Missing"
    elseif step == "xp" then
        if r.paidXP then return "Duplicate" end
        r.paidXP = true
        d.xp += r.xp
    else
        if not r.paidXP then return "PendingXP" end
        if r.paidGold then return "Duplicate" end
        r.paidGold = true
        d.gold += r.gold
    end
    d.writes += 1
    return if fault == "lost" then "Unknown" else "Saved"
end

-- Reconnect discards all request state. Only saved amounts can be used.
local function reconnect(d: Disk)
    for id, r in d.receipts do
        local t = {id=id, xp=r.xp, gold=r.gold}
        for _, step: Step in steps do
            local outcome = update(d, t, step, "none")
            assert(outcome == "Saved" or outcome == "Duplicate")
        end
    end
end

local function settled(d: Disk)
    local r = d.receipts[clear.id]
    assert(r and r.paidXP and r.paidGold)
    assert(d.xp == 48 and d.gold == 40 and d.writes == 3)
end

local faults: {Fault} = {"before", "lost"}
for cut = 1, 3 do
    for _, fault: Fault in faults do
        local d = blank()
        for i = 1, cut-1 do assert(update(d, clear, steps[i], "none") == "Saved") end
        assert(update(d, clear, steps[cut], fault) == "Unknown")
        local committed = if fault == "lost" then cut else cut-1
        assert(d.writes == committed)
        assert(d.xp == (if committed >= 2 then 48 else 0))
        assert(d.gold == (if committed == 3 then 40 else 0))
        reconnect(d)
        reconnect(d)
        if committed == 0 then
            -- Known P0: the restart sees the same evidence as no clear.
            local absent = blank()
            reconnect(absent)
            assert(next(d.receipts) == nil and next(absent.receipts) == nil)
            assert(d.writes == 0 and d.xp == absent.xp and d.gold == absent.gold)
        else
            settled(d)
        end
    end
end

-- Each server follows admit -> XP -> Gold. Enumerate every ordering of
-- their atomic operations for the same clear, including stale retries.
local orders = 0
local function race(order: string, a: number, b: number)
    if a < 3 then race(order.."A", a+1, b) end
    if b < 3 then race(order.."B", a, b+1) end
    if a+b < 6 then return end
    local d = blank()
    local position: {[string]: number} = {A=0, B=0}
    for i = 1, 6 do
        local server = string.sub(order, i, i)
        position[server] += 1
        local phase: Step = steps[position[server]]
        local result = update(d, clear, phase, "none")
        assert(result == "Saved" or result == "Duplicate", order)
        assert(d.xp <= 48 and d.gold <= 40 and (d.gold == 0 or d.xp == 48), order)
    end
    settled(d)
    reconnect(d)
    settled(d)
    orders += 1
end
race("", 0, 0)
assert(orders == 20)

local disk = blank()
assert(update(disk, clear, "xp", "none") == "Missing")
assert(update(disk, clear, "admit", "none") == "Saved")
assert(update(disk, clear, "gold", "none") == "PendingXP")
for _, t in {{id=clear.id,xp=49,gold=40}, {id=clear.id,xp=48,gold=41}} do
    for _, step: Step in steps do assert(update(disk, t, step, "none") == "Mismatch") end
end
assert(disk.writes == 1 and disk.xp == 0 and disk.gold == 0)
reconnect(disk)
settled(disk)
print("B02: 6 crash cases, 20 two-server orders, mismatch and ordering checks passed. Pre-admission gap reproduced.")
