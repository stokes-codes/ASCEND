--!strict
-- The XP curve from docs/MILESTONE_1_FIVE_FLOOR.md (C07) up to level 10. Server only.
local xpToNext: { number } = { 40, 55, 70, 90, 110, 135, 160, 190, 220, 255 }

return table.freeze({
    -- XP needed to leave each level.
    xpToNext = table.freeze(xpToNext),
    -- After the table, each level needs this much more than the one before. The document let that step grow, which took
    -- six floors for one level at level 50. Joshua, 2026-12-29: "keep the game fast pace". Provisional.
    laterStep = 6,
    -- The last level. XP after it is dropped.
    levelCap = 100,
})
