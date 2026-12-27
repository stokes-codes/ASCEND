--!strict
-- Joints a combat pose may move. CombatController looks these up once per character instead of scanning every
-- descendant on each pose frame.
local NAMES = table.freeze({
    RightShoulder = true,
    LeftShoulder = true,
    Waist = true,
})

local function wanted(name: string): boolean
    return (NAMES :: { [string]: boolean })[name] == true
end

-- A Motor6D or AnimationConstraint whose name a pose actually uses.
local function usable(name: string, className: string, isMotor: boolean): boolean
    return wanted(name) and (isMotor or className == "AnimationConstraint")
end

return table.freeze({ wanted = wanted, usable = usable })
