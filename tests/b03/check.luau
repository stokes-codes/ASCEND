--!strict
local C = require("./Chest")
type Profile = C.Profile
type Ticket = C.Ticket
local function ticket(offer: string, item: string, cost: number, unlock: string?): Ticket
    return {owner=17,offer=offer,revision=1,price=cost,cosmetic=item,unlock=unlock}
end
-- Fixed synthetic terms only. No real ability or class definition.
local paid = ticket("cloak", "obsidian-cloak", 60, nil)
local trim = ticket("trim", "brushed-gold-trim", 45, nil)
local earned = ticket("earned", "sample-badge", 0, "placeholder")
local issued: {[string]: Ticket} = {r1=paid,r2=trim,r3=earned,r4=paid}
local catalog: {[string]: Ticket} = {cloak=paid,trim=trim}
local function fresh(gold: number): Profile
    local old = {version=1,owner=17,gold=gold,owned={legacy=true}}
    local upgraded = assert(C.migrate(old))
    assert(upgraded.owned.legacy and upgraded.gold==gold and old.version==1)
    return upgraded
end

-- One fake atomic profile key. A changed base forces a fresh transform.
local disk = fresh(60)
local writes = 0
local function commit(id: string, fault: string?, interleave: (() -> ())?): string
    local base = disk
    local candidate, result = C.claim(base,17,id,issued,catalog)
    if interleave then interleave() end
    if disk ~= base then candidate, result = C.claim(disk,17,id,issued,catalog) end
    if candidate == disk then return result end
    if fault == "before" then return "Unknown" end
    disk = candidate
    writes += 1
    if fault == "lost" then return "Unknown" end
    return result
end

local function reboot()
    -- Only the stored snapshot and independent trusted ledger survive.
    local copy = table.clone(disk)
    copy.owned = table.clone(disk.owned)
    copy.permanent = table.clone(disk.permanent)
    copy.claims = {}
    for id, receipt in disk.claims do
        copy.claims[id] = {ticket=table.clone(receipt.ticket),result=receipt.result}
    end
    disk = assert(C.migrate(copy))
end

assert(commit("unknown")=="Invalid" and writes==0)
local unchanged, wrong = C.claim(disk,18,"r1",issued,catalog)
assert(unchanged==disk and wrong=="Invalid")
assert(commit("r1","before")=="Unknown")
reboot()
assert(disk.gold==60 and not disk.owned[paid.cosmetic] and not disk.claims.r1)
assert(commit("r1","lost")=="Unknown")
reboot()
assert(commit("r1")=="Duplicate" and writes==1 and disk.gold==0 and disk.owned[paid.cosmetic])
assert(commit("r3","before")=="Unknown")
assert(not disk.permanent.placeholder and not disk.owned[earned.cosmetic])
assert(commit("r3","lost")=="Unknown")
reboot()
assert(commit("r3")=="Duplicate" and disk.permanent.placeholder and disk.owned[earned.cosmetic])
assert(disk.gold==0 and writes==2 and disk.owned.legacy)
local rebound = table.clone(earned)
rebound.unlock = "different"
local _, conflict = C.claim(disk,17,"r3",{r3=rebound},catalog)
assert(conflict=="Conflict" and not disk.permanent.different)

disk = fresh(50)
assert(commit("r1")=="InsufficientGold")
reboot()
disk.gold += 10
assert(commit("r1")=="InsufficientGold" and disk.gold==60)
assert(commit("r4")=="Granted" and disk.gold==0)
disk = fresh(60)
local revised = table.clone(paid)
revised.revision = 2
catalog.cloak = revised
assert(commit("r1")=="Stale" and disk.gold==60)
catalog.cloak = paid
reboot()
assert(commit("r1")=="Stale" and not disk.owned[paid.cosmetic])

for _, rival in {"r1","r2","r4"} do
    disk = fresh(60)
    local outer = commit("r1",nil,function() assert(commit(rival)=="Granted") end)
    if rival=="r1" then assert(outer=="Duplicate" and disk.gold==0)
    elseif rival=="r2" then assert(outer=="InsufficientGold" and disk.gold==15)
    else assert(outer=="Owned" and disk.gold==0) end
    reboot()
    local debits = 0
    for _, receipt in disk.claims do
        if receipt.result=="Granted" then
            assert(disk.owned[receipt.ticket.cosmetic])
            debits += receipt.ticket.price
        end
    end
    assert(disk.gold+debits==60 and commit("r1")==outer)
end
local invalid = table.clone(disk)
invalid.version = 1
assert(not C.migrate(invalid))
assert(not C.migrate({version=2,owner=17,gold=0,owned={}}))
assert(not C.migrate({version=1,owner=17,gold=-1,owned={}}))
disk = fresh(0)
disk.owned[earned.cosmetic] = true
assert(commit("r3")=="Granted" and disk.permanent.placeholder and disk.gold==0)
disk = fresh(60)
local foreign = table.clone(paid)
foreign.owner = 18
local _, denied = C.claim(disk,17,"r1",{r1=foreign},catalog)
assert(denied=="Invalid")
local swapped = table.clone(paid)
swapped.cosmetic = trim.cosmetic
catalog.cloak = swapped
assert(commit("r1")=="Stale" and disk.gold==60)
print("B03 fake chest checks passed")
