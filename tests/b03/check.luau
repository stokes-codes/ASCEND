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

-- The hook models the only possible interruption. Discard speculative
-- work across that boundary, even if the profile identity did not change.
-- The final transform and disk swap cannot yield in this fixture.
local disk = fresh(60)
local writes = 0
local function commit(id: string, fault: string?, interleave: (() -> ())?): string
    if interleave then
        C.claim(disk,17,id,issued,catalog)
        interleave()
    end
    local candidate, result = C.claim(disk,17,id,issued,catalog)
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
    disk = assert(C.migrate(copy,issued))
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
-- Catalog changes do not require a profile write. A speculative grant
-- must be discarded even if the same profile is still on disk.
for _, change in {"revision", "price", "remove", "unlock", "both"} do
    disk = fresh(60)
    catalog.cloak = table.clone(paid)
    local prior = writes
    local outcome = commit("r1",nil,function()
        if change=="revision" then catalog.cloak.revision += 1
        elseif change=="price" then catalog.cloak.price = 90
        elseif change=="unlock" then catalog.cloak.unlock = "other"
        elseif change=="both" then
            catalog.cloak.revision += 1
            catalog.cloak.price = 90
        else catalog = {trim=trim} end
    end)
    assert(outcome=="Stale" and disk.gold==60 and not disk.owned[paid.cosmetic],change)
    assert(writes==prior+1 and (disk :: Profile).claims.r1.result=="Stale")
    catalog.cloak = paid
    reboot()
    assert(commit("r1")=="Stale" and writes==prior+1)
    assert(commit("r4")=="Granted" and disk.gold==0)
end

-- Even if a rival changes the same table, evaluate the latest state.
disk = fresh(60)
local function applyRival(target: Profile, rival: Profile)
    target.gold, target.owned, target.claims = rival.gold, rival.owned, rival.claims
end
local raced = commit("r1",nil,function()
    local rival, status = C.claim(disk,17,"r2",issued,catalog)
    assert(status=="Granted")
    applyRival(disk, rival)
end)
assert(raced=="InsufficientGold" and disk.gold==15 and disk.claims.r2.result=="Granted")
assert(disk.owned[trim.cosmetic] and not disk.owned[paid.cosmetic])
-- Loading must reject malformed receipts before serving a replay.
disk = fresh(60)
assert(commit("r1")=="Granted" and commit("r3")=="Granted")
local function corrupt(edit: (any) -> ())
    local raw: any = table.clone(disk)
    raw.owned = table.clone(disk.owned)
    raw.permanent = table.clone(disk.permanent)
    raw.claims = {}
    for key, entry in disk.claims do
        raw.claims[key] = {ticket=table.clone(entry.ticket), result=entry.result}
    end
    edit(raw)
    assert(C.migrate(raw,issued)==nil)
end
corrupt(function(p) p.claims.r1.result = "Unknown" end)
corrupt(function(p) p.claims.r1.ticket = nil end)
corrupt(function(p) p.claims.r1.ticket.owner = 18 end)
corrupt(function(p) p.claims.r1.ticket.price = 59 end)
corrupt(function(p) p.claims.r1.ticket.extra = true end)
corrupt(function(p) p.claims.r1 = false end)
corrupt(function(p) p.claims.r4 = p.claims.r1 end)
corrupt(function(p) p.claims.r3.result = "Stale" end)
corrupt(function(p) p.claims.r3.ticket.unlock = "different" end)
corrupt(function(p) p.owned[paid.cosmetic] = nil end)
corrupt(function(p) p.permanent.placeholder = nil end)
corrupt(function(p) p.owned.legacy = 1 end)
corrupt(function(p) p.claims.r1.extra = true end)
corrupt(function(p) p.otherVersionField = true end)
assert(not C.migrate(disk,{}))
assert(not C.migrate(disk))
local badRevision = table.clone(paid)
badRevision.revision = -1
local _, badStatus = C.claim(fresh(60),17,"x",{x=badRevision},{cloak=badRevision})
assert(badStatus=="Invalid")
local migrated = assert(C.migrate(disk,issued))
local rawDisk: Profile = disk
rawDisk.claims.r1.ticket.price = 1
disk.permanent.placeholder = false
assert(migrated.claims.r1.ticket.price==60 and migrated.permanent.placeholder)
-- Independent earned claims and the provisional overlap policy. Interrupt
-- the outer claim after a rival commits, then retry both after reconnect.
local function checkRaces()
    local bundle = ticket("bundle", "bundle-cloak", 60, "placeholder")
    issued.bundle = bundle
    catalog.bundle = bundle
    issued.other = ticket("other", "other-badge", 0, "other-unlock")
    issued.shared = ticket("shared", "bundle-cloak", 0, "other-unlock")
    local cases = 0
    for _, pair in {{"r3","other"}, {"r3","bundle"}, {"shared","bundle"}} do
        for _, reversed in {false,true} do
            local first = pair[if reversed then 2 else 1]
            local second = pair[if reversed then 1 else 2]
            for _, fault in {"before","lost"} do
                disk = fresh(60)
                local count = writes
                local result = commit(second,fault,function()
                    assert(commit(first)=="Granted")
                end)
                assert(result=="Unknown")
                reboot()
                assert(disk.claims[first].result=="Granted")
                assert((disk.claims[second]~=nil)==(fault=="lost"))
                local blocked = second=="bundle"
                local replay = if blocked then "Owned" else "Duplicate"
                local expected = if fault=="before" and not blocked then "Granted" else replay
                assert(commit(second)==expected)
                reboot()
                assert(commit(first)=="Duplicate")
                assert(commit(second)==replay and writes==count+2)
                assert(disk.gold==(if first=="bundle" then 0 else 60))
                assert(disk.owned.legacy and disk.owned[issued[first].cosmetic])
                assert(disk.permanent[assert(issued[first].unlock)])
                if blocked then
                    -- Refusing a paid bundle must not grant its missing half.
                    if first=="r3" then assert(not disk.owned[bundle.cosmetic])
                    else assert(not disk.permanent.placeholder) end
                else
                    assert(disk.owned[issued[second].cosmetic])
                    assert(disk.permanent[assert(issued[second].unlock)])
                end
                cases += 1
            end
        end
    end
    assert(cases==12)
end
checkRaces()
print("B03 fake chest checks passed")
