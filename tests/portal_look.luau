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

print("portal look checks passed")
