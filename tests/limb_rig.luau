--!strict
-- How each limb of any body follows the one motion that every enemy has. Run: luau tests/limb_rig.luau
local LimbRig = require("../src/client/Effects/LimbRig") :: any

local count = 0
local function equal(actual: any, expected: any, label: string)
    count += 1
    if actual ~= expected then
        error(`{label}: expected {expected}, got {actual}`, 2)
    end
end
local function motion(change: any): any
    local all: any = {
        leftArm = 11, leftSpread = 12, leftTwist = 13, rightArm = 21, rightSpread = 22, rightTwist = 23,
        leftLeg = 31, leftLegSpread = 32, rightLeg = 41, rightLegSpread = 42,
    }
    for key, value in change or {} do all[key] = value end
    return all
end
local function swing(name: string, change: any?, time: number?, reduced: boolean?): any
    local into = LimbRig.new()
    return if LimbRig.swing(name, motion(change), time or 0, reduced == true, into) then into else nil
end
local function is(name: string, forward: number, spread: number, twist: number, side: number, lower: boolean)
    local s = swing(name)
    equal(s.forward, forward, name .. " forward")
    equal(s.spread, spread, name .. " spread")
    equal(s.twist, twist, name .. " twist")
    equal(s.side, side, name .. " side")
    equal(s.lower, lower, name .. " hangs from the hips")
    equal(s.jointX, 0, name .. " joint x")
    equal(s.jointY, 0.5, name .. " hangs from its top")
end

-- Two arms and two legs move as they always did.
is("LeftArm", 11, 12, 13, -1, false)
is("RightArm", 21, 22, 23, 1, false)
is("LeftLeg", 31, 32, 0, -1, true)
is("RightLeg", 41, 42, 0, 1, true)

-- Four legs trot: the legs across from each other go together. Front legs hang from the chest.
is("FrontLeftLeg", 31, 32, 0, -1, false)
is("BackRightLeg", 31, 32, 0, 1, true)
is("FrontRightLeg", 41, 42, 0, 1, false)
is("BackLeftLeg", 41, 42, 0, -1, true)

-- Wings beat together, each from the edge at the body. Reduced motion holds them still.
local highest: number = -math.huge
local lowest: number = math.huge
for i = 0, 60 do
    local left, right = swing("LeftWing", nil, i / 30), swing("RightWing", nil, i / 30)
    equal(left.spread, right.spread, "both wings")
    equal(left.side, -right.side, "mirrored")
    equal(left.jointX, 0.5, "left wing hangs from its right edge")
    equal(right.jointX, -0.5, "right wing hangs from its left edge")
    highest = math.max(highest, left.spread)
    lowest = math.min(lowest, left.spread)
    equal(swing("LeftWing", nil, i / 30, true).spread, swing("LeftWing", nil, 0, true).spread, "still")
end
equal(highest - lowest > 30, true, "a beat can be seen")

-- Everything else keeps its place on the chest.
for _, name in { "Torso", "Chest", "Carapace", "StoneShell" } do
    equal(swing(name), nil, name)
end
for name, leg in { LeftLeg = true, FrontRightLeg = true, LeftArm = false, Torso = false, RightWing = false } :: { [string]: boolean } do
    equal(LimbRig.isLeg(name), leg, name)
end

-- The body sinks by what the straightest leg loses. Without legs it floats.
local straight = { leftLeg = 0, leftLegSpread = 0, rightLeg = 60, rightLegSpread = 0 }
equal(LimbRig.sink({ "LeftLeg", "RightLeg" }, motion(straight)), 0, "one straight leg carries it")
equal(LimbRig.sink({}, motion()), 0, "no legs")
local both = LimbRig.sink({ "LeftLeg", "RightLeg" }, motion({ leftLeg = 60, leftLegSpread = 0, rightLeg = 60, rightLegSpread = 0 }))
equal(math.abs(both - 0.5) < 1e-9, true, "both at 60 degrees reach half as far")
equal(math.abs(LimbRig.sink({ "RightLeg" }, motion(straight)) - 0.5) < 1e-9, true, "one leg")

-- The table is used again: no garbage for every limb of every enemy on every frame.
local into = LimbRig.new()
LimbRig.swing("LeftWing", motion(), 1, false, into)
LimbRig.swing("LeftArm", motion(), 1, false, into)
equal(into.jointX, 0, "nothing is left of the last limb")
equal(into.jointY, 0.5, "nothing is left of the last limb")
print(`Limb checks passed ({count})`)
