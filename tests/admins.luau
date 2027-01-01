--!strict
-- Who may skip floors. Joshua, 2027-01-01: "give only admin the ability to skip floors".
local Admins = require("../src/server/Admins") :: any

local function nobody(): number error("nobody asks") end
local function may(id: number, place: any): boolean
    return Admins.isAdmin({ UserId = id }, place)
end

local mine = { isStudio = false, creatorId = 77, isGroup = false, ownerOf = nobody }
assert(may(77, mine), "the owner of the game")
assert(not may(78, mine) and not may(0, mine) and not may(-1, mine), "nobody else")
-- A group owns the game: only the owner of the group. A group can have the number of a player.
local group = { isStudio = false, creatorId = 77, isGroup = true, ownerOf = function(id: number) return if id == 77 then 5 else 0 end }
assert(may(5, group) and not may(6, group) and not may(77, group), "the owner of the group")
assert(not may(5, { isStudio = false, creatorId = 77, isGroup = true, ownerOf = function() error("HTTP 500") end }), "no answer is a no")
-- A local file has no owner, and only whoever builds the game opens one.
assert(may(3, { isStudio = true, creatorId = 0, isGroup = false, ownerOf = nobody }), "a test in Studio")
assert(not may(0, { isStudio = false, creatorId = 0, isGroup = false, ownerOf = nobody }), "no owner is not player 0")
assert(may(9, { isStudio = false, creatorId = 77, isGroup = false, ownerOf = nobody, extra = { 9 } }), "somebody on the list")
assert(#Admins.extra == 0, "Joshua has put nobody on the list yet")

-- Requests: a floor and nothing else.
assert(Admins.parse({ floor = 12 }) == 12)
for index, bad in { 12, "12", {}, { floor = "12" }, { floor = 1.5 }, { floor = 0 }, { floor = -3 }, { floor = 101 }, { floor = 0 / 0 },
    { floor = math.huge }, { floor = 12, player = 5 } } :: { any } do
    assert(Admins.parse(bad) == nil, `bad request {index}`)
end
assert(Admins.parse(nil) == nil)
print("Admin checks passed")
