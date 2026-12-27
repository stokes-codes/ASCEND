--!strict
-- Slice 0 timings the client needs to answer a key press at once. They only decide what is sent and shown.
-- The server judges every action with src/server/Combat/Tuning.luau, and tests/combat_input.luau fails when
-- the two differ. Times are seconds, distances are studs, arcs are full angles in degrees.
export type Swing = { windup: number, active: number, reach: number, arcDegrees: number }

local combo: { Swing } = {
    { windup = 0.08, active = 0.12, reach = 8, arcDegrees = 50 },
    { windup = 0.08, active = 0.12, reach = 8, arcDegrees = 50 },
    { windup = 0.12, active = 0.16, reach = 10, arcDegrees = 80 },
}
for _, swing in combo do
    table.freeze(swing)
end

return table.freeze({
    Basic = table.freeze({ combo = table.freeze(combo), cooldown = 0.28, comboReset = 0.70 }),
    Skill1 = table.freeze({
        windup = 0.18, active = 0.10, reach = 16, arcDegrees = 70, manaCost = 22, cooldown = 5,
    }),
    Dodge = table.freeze({ distance = 12, duration = 0.28, manaCost = 10, cooldown = 1.10 }),
    Parry = table.freeze({ window = 0.18, failRecovery = 0.35, cooldown = 1.40 }),
})
