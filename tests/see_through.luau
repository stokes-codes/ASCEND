--!strict
-- A pillar between the camera and the player turns see-through, and comes back when it is out of the way.
local SeeThrough = require("../src/client/Art/SeeThrough") :: any

local pillar = { at = vector.create(10, 11, -5), half = vector.create(2, 11, 2), turn = 0 }
local head = vector.create(14, 4.5, -5)

-- In the way: with the back to it, and with the camera inside it.
assert(SeeThrough.isBetween(pillar, head, vector.create(4, 8, -5)))
assert(SeeThrough.isBetween(pillar, head, vector.create(10, 8, -5)))
-- Not in the way: beside it, in front of it, over it, and behind the player.
assert(not SeeThrough.isBetween(pillar, head, vector.create(14, 8, 7)))
assert(not SeeThrough.isBetween(pillar, head, vector.create(13, 6, -5)))
assert(not SeeThrough.isBetween(pillar, vector.create(14, 30, -5), vector.create(4, 34, -5)))
assert(not SeeThrough.isBetween(pillar, head, vector.create(24, 8, -5)))
-- A camera straight above, and one that sits on the player.
assert(not SeeThrough.isBetween(pillar, head, vector.create(14, 20, -5)))
assert(not SeeThrough.isBetween(pillar, head, head))
-- A turned one is hit where it stands: its corner reaches 2.8 to the side, a straight one only 2.
local past = { vector.create(12.5, 4, 5), vector.create(12.5, 4, -15) }
assert(not SeeThrough.isBetween(pillar, past[1], past[2]))
assert(SeeThrough.isBetween({ at = pillar.at, half = pillar.half, turn = 45 }, past[1], past[2]))
-- Turned like Roblox turns: a long one at 30 degrees points its +z end to +x.
local long = { at = vector.zero, half = vector.create(0.5, 5, 6), turn = 30 }
assert(SeeThrough.isBetween(long, vector.create(2.5, 4, 4.33), vector.create(2.5, -4, 4.33)))
assert(not SeeThrough.isBetween(long, vector.create(-2.5, 4, 4.33), vector.create(-2.5, -4, 4.33)))

-- It fades and comes back smoothly, whatever the frame rate, and stops exactly at its ends.
for _, rate in { 30, 60, 144 } do
    local shown, before = 0, 0
    for _ = 1, rate do
        shown = SeeThrough.fade(shown, true, 1 / rate)
        assert(shown >= before and shown <= SeeThrough.FADED, "it only fades")
        before = shown
    end
    assert(shown == SeeThrough.FADED and shown < 1, "it is still seen a little")
    local steps = 0
    while shown > 0 do
        shown = SeeThrough.fade(shown, false, 1 / rate)
        steps += 1
        assert(steps <= rate, "it never came back")
    end
    assert(shown == 0 and steps / rate <= 0.5)
end
-- A long hang does not overshoot.
assert(SeeThrough.fade(0, true, 5) == SeeThrough.FADED and SeeThrough.fade(SeeThrough.FADED, false, 5) == 0)

print("See-through checks passed")
