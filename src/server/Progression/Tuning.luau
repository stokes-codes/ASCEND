--!strict
-- The XP curve from docs/MILESTONE_1_FIVE_FLOOR.md (C07). Server only.
local xpToNext: { number } = { 40, 55, 70, 90, 110, 135, 160, 190, 220, 255 }

return table.freeze({
    -- XP needed to leave each level.
    xpToNext = table.freeze(xpToNext),
    -- After the table, the first level needs this much more than the one before.
    laterStep = 35,
    -- From there the step grows by this much every two levels.
    laterStepGrowth = 5,
})
