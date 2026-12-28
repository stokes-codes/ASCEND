-- Run: luau tests/gate_layout.luau
-- The blocks of the gate: a player must fit through, and the light must fill the arch from the ground up.
local GateLayout = require("../src/server/Tower/GateLayout") :: any

local checks = 0
local function check(value: boolean, message: string)
    checks += 1
    assert(value, message)
end

local blocks = 0
for name, list in GateLayout.stone do
    for index, block in list do
        blocks += 1
        local where = `{name} {index}`
        check(#block == 7, `{where} has a middle, a size and a turn`)
        check(block[4] > 0 and block[5] > 0 and block[6] > 0, `{where} has a size`)
        check(block[2] - block[5] / 2 >= -0.01 or block[7] ~= 0, `{where} is not under the ground`)
        -- 6.9 wide and 9 high stays free, above the flat threshold.
        if name ~= "GatePlinth" then
            local low, near = block[2] - block[5] / 2, math.abs(block[1]) - block[4] / 2
            check(near >= 3.45 or low >= 9, `{where} is not in the way`)
        end
    end
end
check(blocks > 30, "the whole gate is there")
check(blocks <= 45, "and stays cheap to draw")

local veil = GateLayout.veil
check(veil.width > 7 and veil.width < 7.3, "the light reaches both pillars")
check(veil.shoulder > 10 and veil.peak > 12 and veil.peak < 13, "the light goes up into the point of the arch")
check(#GateLayout.flames == 2, "two torches")
for _, flame in GateLayout.flames do
    check(math.abs(flame[1]) > 4 and flame[2] > 5 and flame[3] > 1, "torches hang on the entrance side of the pillars")
end
print(`gate layout checks passed ({checks})`)
