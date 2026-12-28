--!strict
local P = require("./Preview")
local cloak, trim = "obsidian-cloak", "brushed-gold-trim"
local function fresh(gold: number): P.Profile
    local p = P.migrate({version=1, gold=gold, xp=8, level=2})
    assert(p and p.version==3 and not next(p.owned) and not next(p.equipped))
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
    local exact = P.purchase(fresh(item.priceGold),item.id,P.catalogVersion,"r1")
    assert(exact.gold==0 and exact.owned[item.id].paid==item.priceGold)
    local low, refusal = P.purchase(fresh(item.priceGold-1),item.id,1,"r1")
    assert(refusal=="InsufficientGold" and low.gold==item.priceGold-1 and not next(low.owned))
end
rejected(original,"cinder-cache",1,"wrong","Invalid")
rejected(original,cloak,0,"old","StaleOffer")
rejected(original,cloak,1,"","Invalid")
local _, unowned = P.equip(original,"cloak",cloak)
assert(unowned=="NotOwned")
local purchased, answer = P.purchase(original,cloak,1,"r1")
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
rejected(restored,cloak,1,"r1","Duplicate")
rejected(restored,trim,1,"r1","Conflict")
rejected(restored,cloak,1,"r2","Owned")

-- Simulate two transforms observing the same initial record. The second
-- always retries against the winning commit, never its stale candidate.
local function race(balance: number, first: string, second: string, status: string, remaining: number)
    local base = fresh(balance)
    local stale, initial = P.purchase(base,second,1,"r2")
    assert(initial=="Purchased" and stale~=base)
    local winner = P.purchase(base,first,1,"r1")
    local latest, result = P.purchase(winner,second,1,"r2")
    assert(result==status and latest.gold==remaining and latest.owned[first])
    if status=="Purchased" then assert(latest.owned[second]) else assert(latest.owned==winner.owned) end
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
-- A refused confirmation stays spent even across a reload and new earnings.
local denied, reason = P.purchase(fresh(50),cloak,1,"r1")
assert(reason=="InsufficientGold" and denied.lastConfirmation==1)
local funded = table.clone(denied)
funded.gold = 80
local active = P.migrate(funded)
assert(active)
rejected(active,cloak,1,"r1","Expired")
rejected(active,trim,1,"r1","Expired")
local confirmed = P.purchase(active,cloak,1,"r2")
assert(confirmed.gold==20 and confirmed.owned[cloak])
rejected(confirmed,cloak,0,"r3","Owned")
rejected(confirmed,trim,1,"r1","Expired")
rejected(active,cloak,1,"r01","Invalid")
local newer = P.purchase(fresh(200),trim,1,"r7")
rejected(newer,cloak,1,"r6","Expired")
rejected(newer,cloak,1,"r7","Conflict")
local historical = P.migrate({version=2,level=1,xp=0,gold=30,equipped={cloak=cloak},
    owned={[cloak]={requestId="r4",paid=50,catalogVersion=0}}})
assert(historical and historical.owned[cloak].paid==50 and historical.lastConfirmation==4)
rejected(historical,cloak,0,"r4","Duplicate")
local rollback = table.clone(historical)
rollback.lastConfirmation = 3
assert(not P.migrate(rollback))
-- A fake trusted issuer per profile session. Keep the lookup outside the
-- requester and reject old session handles even if a serial is reused.
type Intent = {item: string, revision: number, request: string}
local function issuer(snapshot: P.Profile)
    local counter = snapshot.lastConfirmation
    local closed = false
    local issued: {[Intent]: boolean} = {}
    local function issue(item: string, revision: number): Intent
        assert(not closed)
        counter += 1
        local intent: Intent = {item=item, revision=revision, request="r"..tostring(counter)}
        local handle = intent
        table.freeze(handle)
        issued[intent] = true
        return intent
    end
    local function submit(latest: P.Profile, intent: Intent, item: string, revision: number): (P.Profile, string)
        if not issued[intent] or item ~= intent.item or revision ~= intent.revision then
            return latest, "Unbound"
        end
        return P.purchase(latest, intent.item, intent.revision, intent.request)
    end
    local function close()
        closed = true
        table.clear(issued)
    end
    return issue, submit, close
end

local function checkBinding()
    local base = fresh(105)
    local issue, submit = issuer(base)
    local old = issue(cloak, 0)
    local unchanged, stale = submit(base, old, cloak, 0)
    assert(stale=="StaleOffer" and unchanged==base and base.lastConfirmation==0)
    local function unbound(intent: Intent, item: string, revision: number)
        local after, status = submit(base, intent, item, revision)
        assert(after==base and status=="Unbound")
    end
    unbound(old, cloak, 1)
    local a, b = issue(cloak, 1), issue(trim, 1)
    assert(table.isfrozen(a) and a.request=="r2" and b.request=="r3")
    unbound(a, trim, 1)
    unbound(table.clone(a), cloak, 1)
    local otherIssue = issuer(base)
    unbound(otherIssue(cloak, 1), cloak, 1)

    -- Two handlers observe the same snapshot. Retry the losing intent
    -- against the winner's committed state in both possible orders.
    local left, leftStatus = submit(base, a, cloak, 1)
    local right, rightStatus = submit(base, b, trim, 1)
    assert(leftStatus=="Purchased" and rightStatus=="Purchased")
    local both, bought = submit(left, b, trim, 1)
    assert(bought=="Purchased" and both.gold==0 and both.owned[cloak] and both.owned[trim])
    local onlyTrim, expired = submit(right, a, cloak, 1)
    assert(expired=="Expired" and onlyTrim==right and right.gold==60 and not right.owned[cloak])
    local retry, duplicate = submit(both, b, trim, 1)
    assert(duplicate=="Duplicate" and retry==both)
end
checkBinding()

local function checkMigration(legacy: P.Profile)
    local issue, submit, close = issuer(legacy)
    local pending = issue(trim, 1)
    assert(pending.request=="r5")
    local copy = table.clone(legacy)
    copy.gold += 15
    local reloaded = assert(P.migrate(copy))
    close()
    local oldState, late = submit(reloaded, pending, trim, 1)
    assert(late=="Unbound" and oldState==reloaded)
    local reissue, resubmit = issuer(reloaded)
    local replacement = reissue(trim, 1)
    assert(replacement.request==pending.request)
    local same, status = resubmit(reloaded, pending, trim, 1)
    assert(status=="Unbound" and same==reloaded)
    local untouched, cross = submit(legacy, replacement, trim, 1)
    assert(cross=="Unbound" and untouched==legacy)
    local paid, accepted = resubmit(reloaded, replacement, trim, 1)
    assert(accepted=="Purchased" and paid.gold==0)
    local dressed = P.equip(paid, "trim", trim)
    local saved = assert(P.migrate(dressed))
    assert(saved.equipped.cloak==cloak and saved.equipped.trim==trim)
    assert(saved.owned[cloak].paid==50 and saved.owned[cloak].catalogVersion==0)
    assert(saved.owned[trim].paid==45 and saved.lastConfirmation==5)
    assert(saved.level==legacy.level and saved.xp==legacy.xp and saved.gold==0)
end
checkMigration(historical)
print("B01 cosmetic preview checks passed")
