-- Run: luau tests/portal_look.luau
-- What the screen shows while a player goes through a gate.
local PortalLook = require("../src/client/Effects/PortalLook") :: any

local SECONDS = 1.2
local FRAME = 1 / 60

local function near(a: number, b: number): boolean
    return math.abs(a - b) < 1e-6
end

for _, reduced in { false, true } do
    local before = PortalLook.enter(0, SECONDS, reduced)
    assert(before.light == 0 and before.body == 1 and before.glow == 0, "nothing changes at the first frame")
    for age = FRAME, SECONDS + 0.5, FRAME do
        local look = PortalLook.enter(age, SECONDS, reduced)
        for name, value in look do
            assert(value >= 0 and value <= 1, `{name} {value} at {age}`)
        end
        -- One slow swell of light. It never flickers.
        assert(look.light >= before.light and look.light - before.light < 0.07, `light jumps at {age}`)
        assert(look.body <= before.body and look.body - before.body > -0.12, `body jumps at {age}`)
        if reduced then
            assert(look.pull == 0, "reduced motion keeps the camera still")
        end
        before = look
    end
    -- The server moves the player when the crossing ends. Nobody may see that.
    local moved = PortalLook.enter(SECONDS, SECONDS, reduced)
    assert(near(moved.light, 1) and near(moved.body, 0), "the move is covered")

    local arrived = PortalLook.leave(0, reduced)
    assert(near(arrived.light, 1) and near(arrived.body, 0), "the new room starts covered")
    for age = FRAME, PortalLook.leaveSeconds, FRAME do
        local look = PortalLook.leave(age, reduced)
        assert(look.light <= arrived.light and arrived.light - look.light < 0.07, `light jumps at {age}`)
        assert(look.body >= arrived.body, `body goes back at {age}`)
        assert(not reduced or look.pull == 0, "reduced motion keeps the camera still")
        arrived = look
    end
    -- The fight has started by now, so the view has to be clear soon.
    assert(PortalLook.leave(0.6, reduced).light < 0.05, "the room is clear after 0.6 seconds")
    local done = PortalLook.leave(PortalLook.leaveSeconds, reduced)
    assert(near(done.light, 0) and near(done.body, 1) and near(done.pull, 0) and near(done.glow, 0), "nothing is left over")
end

-- The rings of light in the passage of the hall. Their pieces run around the doorway, all the same distance apart.
local RINGS, PIECES = PortalLook.rings, PortalLook.pieces
for phase = 0, 7, 0.13 do
    local last = PortalLook.piece(PIECES, phase)
    for index = 1, PIECES do
        local at = PortalLook.piece(index, phase)
        assert(math.abs(at.x) <= 3.05 and at.y >= 0.2 and at.y <= 10.8, `a piece in the wall at {at.x}, {at.y}`)
        local apart = math.sqrt((at.x - last.x) ^ 2 + (at.y - last.y) ^ 2)
        assert(apart > 1 and apart < 3, `pieces {apart} apart`)
        last = at
    end
    -- A whole turn later everything is where it was, so the motion never jumps.
    local now, later = PortalLook.piece(3, phase), PortalLook.piece(3, phase + 2 * math.pi)
    assert(math.abs(now.x - later.x) < 1e-6 and math.abs(now.y - later.y) < 1e-6, "a turn does not close")
end
-- It wakes from the front to the back, and sleeps again.
for ring = 1, RINGS do
    assert(near(PortalLook.lit(0, ring), 0) and near(PortalLook.lit(1, ring), 1), `ring {ring} is half awake`)
    for open = 0.02, 1, 0.02 do
        assert(PortalLook.lit(open, ring) >= PortalLook.lit(open - 0.02, ring), "goes dark while it wakes")
        assert(ring == 1 or PortalLook.lit(open, ring) <= PortalLook.lit(open, ring - 1), "the back wakes before the front")
    end
end
assert(PortalLook.lit(0.3, 1) > PortalLook.lit(0.3, RINGS) + 0.5, "the rings wake all at once")
-- Livelier the nearer somebody is, and never a jump on the way.
assert(near(PortalLook.near(40), 0) and near(PortalLook.near(3), 1), "does not notice who comes")
for distance = 0, 40, 0.25 do
    local step = PortalLook.near(distance) - PortalLook.near(distance + 0.25)
    assert(step >= 0 and step < 0.05, `jumps at {distance}`)
end

print("portal look checks passed")
