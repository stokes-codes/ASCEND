--!strict
local P = require("./Preview")
local cloak, trim = "obsidian-cloak", "brushed-gold-trim"
local function fresh(gold: number): P.Profile
    local p = P.migrate({version=1, gold=gold, xp=8, level=2})
    assert(p and p.version==2 and not next(p.owned) and not next(p.equipped))
    return p
end
local function rejected(p: P.Profile, id: string, revision: number, request: string, expected: string)
    local after, status = P.purchase(p,id,revision,request)
    assert(after==p and status==expected)
end
local original = fresh(60)
assert(#P.offers==3 and table.isfrozen(P.offers))
for _, item in P.offers do
    assert(table.isfrozen(item))
    local exact = P.purchase(fresh(item.priceGold),item.id,P.catalogVersion,"exact")
    assert(exact.gold==0 and exact.owned[item.id].paid==item.priceGold)
    rejected(fresh(item.priceGold-1),item.id,1,"low","InsufficientGold")
end
rejected(original,"cinder-cache",1,"wrong","Invalid")
rejected(original,cloak,0,"old","StaleOffer")
rejected(original,cloak,1,"","Invalid")
local _, unowned = P.equip(original,"cloak",cloak)
assert(unowned=="NotOwned")
local purchased, answer = P.purchase(original,cloak,1,"one")
assert(answer=="Purchased" and original.gold==60 and not original.owned[cloak])
assert(purchased.level==2 and purchased.xp==8 and purchased.gold==0)
local _, mismatch = P.equip(purchased,"trim",cloak)
assert(mismatch=="Invalid")
local worn = P.equip(purchased,"cloak",cloak)
local restored = P.migrate(worn)
assert(restored and restored.equipped.cloak==cloak and restored.gold==0)
assert(restored.owned~=worn.owned and restored.owned[cloak]~=worn.owned[cloak])
assert(table.isfrozen(restored) and table.isfrozen(restored.owned[cloak]))
local removed = P.equip(restored,"cloak",nil)
assert(not removed.equipped.cloak and removed.owned[cloak] and restored.equipped.cloak==cloak)
-- Lost commit reply followed by a restart and replay.
rejected(restored,cloak,1,"one","Duplicate")
rejected(restored,trim,1,"one","Conflict")
rejected(restored,cloak,1,"two","Owned")

-- Simulate two transforms observing the same initial record. The second
-- always retries against the winning commit, never its stale candidate.
local function race(balance: number, first: string, second: string, status: string, remaining: number)
    local base = fresh(balance)
    local stale, initial = P.purchase(base,second,1,"second")
    assert(initial=="Purchased" and stale~=base)
    local winner = P.purchase(base,first,1,"first")
    local latest, result = P.purchase(winner,second,1,"second")
    assert(result==status and latest.gold==remaining and latest.owned[first])
    if status=="Purchased" then assert(latest.owned[second]) else assert(latest==winner) end
end
race(60,cloak,trim,"InsufficientGold",0)
race(60,trim,cloak,"InsufficientGold",15)
race(120,cloak,cloak,"Owned",60)
race(105,trim,cloak,"Purchased",0)
for _, value in {-1, 0/0, math.huge, 1.5, 9007199254740992} do
    assert(not P.migrate({version=1,level=1,xp=0,gold=value}))
end
local broken: any = table.clone(restored)
broken.equipped = {aura=cloak}
assert(not P.migrate(broken))
broken.equipped = {}
broken.owned = {[cloak]={requestId="x",paid=1,catalogVersion=1}}
assert(not P.migrate(broken))
broken.owned = {[cloak]={requestId="x",paid=60,catalogVersion=1}, [trim]={requestId="x",paid=45,catalogVersion=1}}
assert(not P.migrate(broken))
assert(not P.migrate({version=3,level=1,xp=0,gold=60}))
assert(not P.migrate({version=1,level=1,xp=0,gold=60,encounters={}}))
assert(not P.migrate({version=2,level=1,xp=0,gold=60}))
print("B01 cosmetic preview checks passed")
