--!strict
local Vault = require("../src/client/Art/VaultLayout")

-- Compare the actual wedge cross section at the wall with the pitched slabs.
local function check(room: string, width: number, depth: number, line: number, bays: number)
    local parts = Vault.plan(room, width, depth)
    local count, rails, ribs = 0, 0, 0
    for _, p in parts do
        assert(p.width > 0 and p.height > 0 and p.depth > 0)
        local bottom = p.y - (math.abs(math.sin(p.roll)) * p.width + math.abs(math.cos(p.roll)) * p.height) / 2
        assert(bottom >= 16 and (math.abs(p.x) > 6 or bottom > 18 or p.name == "Course"))
        if p.name == "Slate" then
            assert(p.depth >= depth + 4 and p.z == 0)
            count += 1
        elseif p.name == "Stringer" then
            assert(math.abs(p.x) == line)
            rails += 1
        elseif p.name == "Rib" then
            ribs += 1
        end
    end
    assert(count == 4 and rails == 2 and ribs == 4 * bays)
    for _, side in { -1, 1 } do
        for step = -width * 2 - 4, width * 2 + 4 do
            local x = step / 4
            local top = 16
            for _, p in parts do
                if p.z ~= side * (depth / 2 + 1) then continue end
                if p.name == "Gable" then
                    local distance = (x - p.x) * math.sin(p.yaw)
                    if math.abs(distance) <= p.depth / 2 then
                        top = math.max(top, p.y + p.height * distance / p.depth)
                    end
                elseif (p.name == "Course" or p.name == "Spandrel") and math.abs(x) <= p.width / 2 then
                    top = math.max(top, p.y + p.height / 2)
                end
            end
            local sealed = false
            for _, p in parts do
                if p.name ~= "Slate" then continue end
                local dx, dy = x - p.x, top - p.y
                local c, s = math.cos(p.roll), math.sin(p.roll)
                if math.abs(dx * c + dy * s) <= p.width / 2 and math.abs(dy * c - dx * s) <= p.height / 2 then
                    sealed = true
                end
            end
            assert(sealed, `{room} open gable at {x}`)
        end
    end
    print(room, #parts, "vault pieces, both gables sealed")
end

check("Sanctuary", 40, 40, 8.5, 3)
check("CinderLanding", 80, 60, 13, 5)
assert(#Vault.plan("Sanctuary", 80, 60) == 0)
assert(#Vault.plan("Other", 40, 40) == 0)
