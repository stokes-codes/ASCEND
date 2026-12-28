--!strict
-- Offline oracle for one synthetic account. Inputs are a trusted history
-- and an independently constructed snapshot. Never infer or repair a clear.
type Grant = {id: string, amount: number}
type Purchase = {request: string, item: string, revision: number, paid: number}
type Snapshot = {
    gold: number, totalXP: number, owned: {[string]: Purchase},
    equipped: {[string]: string},
}

-- A migrated revision-zero cloak keeps its old price. Amounts are examples
-- from the cosmetic fixture, not an economy or persistence contract.
local prices: {[number]: {[string]: number}} = {
    [0]={["obsidian-cloak"]=50}, [1]={["obsidian-cloak"]=60, ["brushed-gold-trim"]=45},
}
local slots: {[string]: string} = {["obsidian-cloak"]="cloak", ["brushed-gold-trim"]="trim"}
local openingGold = 50
local function reconcile(xp: {Grant}, gold: {Grant}, sales: {Purchase}, state: Snapshot): string
    local balance, earnedXP = openingGold, 0
    local seenXP: {[string]: number} = {}
    local seenGold: {[string]: number} = {}
    for _, row in xp do
        if row.amount ~= 48 then return "XPAmount" end
        if not seenXP[row.id] then
            seenXP[row.id] = row.amount
            earnedXP += row.amount
        end
    end
    for _, row in gold do
        if not seenXP[row.id] then return "GoldBeforeXP" end
        if row.amount ~= 40 then return "GoldAmount" end
        if not seenGold[row.id] then
            seenGold[row.id] = row.amount
            balance += row.amount
        end
    end
    local byRequest: {[string]: Purchase} = {}
    local byItem: {[string]: Purchase} = {}
    for _, row in sales do
        local catalog = prices[row.revision]
        if not catalog or catalog[row.item] ~= row.paid then return "Price" end
        local prior = byRequest[row.request]
        if prior then
            if prior.item ~= row.item or prior.revision ~= row.revision then return "Rebound" end
        else
            if byItem[row.item] then return "DoubleDebit" end
            byRequest[row.request] = row
            byItem[row.item] = row
            balance -= row.paid
        end
    end
    if balance < 0 then return "Overspent" end
    if state.gold ~= balance then return "Balance" end
    if state.totalXP ~= earnedXP then return "XP" end
    for item, sale in byItem do
        local receipt = state.owned[item]
        if not receipt or receipt.item ~= item or receipt.request ~= sale.request
            or receipt.paid ~= sale.paid or receipt.revision ~= sale.revision then return "Receipt" end
    end
    for item in state.owned do
        if not byItem[item] then return "Unpaid" end
    end
    for slot, item in state.equipped do
        if not byItem[item] or slot ~= slots[item] then return "Equipment" end
    end
    for id in seenXP do
        if not seenGold[id] then return "PendingGold" end
    end
    return "Balanced"
end

local a = {id="runA:floor1", amount=48}
local b = {id="runB:floor1", amount=48}
local ga = {id=a.id, amount=40}
local gb = {id=b.id, amount=40}
local cloak = {request="r4", item="obsidian-cloak", revision=0, paid=50}
local trim = {request="r5", item="brushed-gold-trim", revision=1, paid=45}
local function snapshot(): Snapshot
    return {gold=35,totalXP=96,owned={[cloak.item]=table.clone(cloak),[trim.item]=table.clone(trim)},
        equipped={cloak=cloak.item,trim=trim.item}}
end
local function check(state: Snapshot): string
    return reconcile({a,b}, {ga,gb}, {cloak,trim}, state)
end

-- A restart may expose an XP-only grant. Pending Gold cannot fund trim.
local partial: Snapshot = {gold=40,totalXP=96,owned={[cloak.item]=cloak},equipped={cloak=cloak.item}}
assert(reconcile({a,b}, {ga}, {cloak}, partial) == "PendingGold")
assert(reconcile({a,b}, {ga}, {cloak,trim}, partial) == "Overspent")
assert(reconcile({a}, {ga,gb}, {cloak}, partial) == "GoldBeforeXP")
assert(check(snapshot()) == "Balanced")

-- All permutations of two records plus a replay in each input stream.
-- History order is arbitrary. This checks reconciliation after commit,
-- not validation of a sequence of proposed transactions.
local function retries<T>(first: T, second: T): {{T}}
    return {{first,first,second},{first,second,first},{second,first,first},
        {second,second,first},{second,first,second},{first,second,second}}
end
local orders = 0
for _, x in retries(a,b) do
    for _, g in retries(ga,gb) do
        for _, s in retries(cloak,trim) do
            assert(reconcile(x,g,s,snapshot()) == "Balanced")
            orders += 1
        end
    end
end
assert(orders == 216)

local bad = snapshot()
bad.gold += 40
assert(check(bad) == "Balance")
bad = snapshot()
bad.totalXP -= 48
assert(check(bad) == "XP")
bad = snapshot()
bad.owned = {[cloak.item]=bad.owned[cloak.item]}
assert(check(bad) == "Receipt")
bad = snapshot()
bad.owned[cloak.item].paid = 60
assert(check(bad) == "Receipt")
bad = snapshot()
bad.equipped.trim = cloak.item
assert(check(bad) == "Equipment")
bad = snapshot()
bad.owned.extra = table.clone(trim)
assert(check(bad) == "Unpaid")
local changed = table.clone(trim)
changed.request = cloak.request
assert(reconcile({a,b},{ga,gb},{cloak,changed},snapshot()) == "Rebound")
changed.request = "r6"
assert(reconcile({a,b},{ga,gb},{cloak,trim,changed},snapshot()) == "DoubleDebit")
changed.revision = 99
assert(reconcile({a,b},{ga,gb},{cloak,changed},snapshot()) == "Price")
assert(reconcile({a,{id=a.id,amount=49}},{ga},{cloak},partial) == "XPAmount")
assert(reconcile({a,b},{ga,{id=a.id,amount=41}},{cloak},partial) == "GoldAmount")
print("Reconciliation passed: 216 replay combinations, partial grants and inconsistent snapshots")
