--!strict
-- Recovery proposal, not a live checkpoint or chest award rule.
-- Each case starts with a synthetic, independently earned entitlement.
local Chest = require("./Chest")
local owner = 17
local key = "sample-earned-id"
local ticket: Chest.Ticket = {
    owner=owner, offer="fixture", revision=1, price=0, cosmetic="badge", unlock=nil,
}
type Disk = {
    profile: Chest.Profile,
    issued: {[string]: Chest.Ticket},
    entered: {[string]: boolean},
}
local function blank(): Disk
    return {
        profile=assert(Chest.migrate({version=1,owner=owner,gold=40,owned={}})),
        issued={}, entered={},
    }
end
local function restart(d: Disk): Disk
    local issued: {[string]: Chest.Ticket} = {}
    for id, row in d.issued do issued[id] = table.clone(row) end
    return {profile=assert(Chest.migrate(d.profile,issued)), issued=issued, entered=table.clone(d.entered)}
end

-- This is a trusted server observation, never a client request. Replaying
-- a stored fact is independent of permission to move the current body.
type Entry = {user: number, run: string, floor: number, paid: boolean, arrived: boolean}
local function observe(d: Disk, e: Entry): boolean
    if e.user~=owner or not e.paid or not e.arrived or e.floor<2 or e.floor>5 then return false end
    local id = e.run..":"..tostring(e.floor)
    if d.entered[id] then return false end
    d.entered[id] = true
    return true
end

local function claim(d: Disk): string
    local p, result = Chest.claim(d.profile,owner,key,d.issued,{})
    d.profile = p
    return result
end

local cases = 0
for destination=2,5 do
    for _, first in {"entry","claim"} do
        for cut=0,2 do
            local d = blank()
            local e: Entry = {user=owner,run="runA",floor=destination,paid=false,arrived=false}
            assert(not observe(d,e))
            e.paid = true
            assert(not observe(d,e)) -- paid, but disconnected during crossing
            e.arrived = true
            e.user = 18
            assert(not observe(d,e))
            e.user = owner
            e.paid = false
            assert(not observe(d,e))
            e.paid = true
            assert(claim(d)=="Invalid") -- payment alone issues no chest
            d.issued[key] = table.clone(ticket)
            local entrySaved = cut==2 or (cut==1 and first=="entry")
            local claimSaved = cut==2 or (cut==1 and first=="claim")
            if first=="entry" and entrySaved then assert(observe(d,e)) end
            if claimSaved then assert(claim(d)=="Granted") end
            if first=="claim" and entrySaved then assert(observe(d,e)) end
            d = restart(d)
            local id = e.run..":"..tostring(destination)
            assert((d.entered[id]==true)==entrySaved)
            assert((d.profile.owned.badge==true)==claimSaved)
            -- Only replay the entry if its durable evidence survived.
            if entrySaved then assert(not observe(d,e)) end
            assert(claim(d)==(if claimSaved then "Duplicate" else "Granted"))
            d = restart(d)
            assert(claim(d)=="Duplicate" and d.profile.gold==40)
            assert(d.profile.owned.badge and d.profile.claims[key].result=="Granted")
            assert((d.entered[id]==true)==entrySaved)
            assert(not d.entered["runB:"..tostring(destination)])
            cases += 1
        end
    end
end
assert(cases==24)
print("B03 checkpoint isolation passed", cases)
