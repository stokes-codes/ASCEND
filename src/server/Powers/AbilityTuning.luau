--!strict
-- Elemental skill values from docs/MILESTONE_1_FIVE_FLOOR.md at rank 0. Not used by the running game yet.
-- Flame Basic and Cinder Sweep are live and stay in Combat/Tuning. Times are seconds, distances are studs.
-- "Provisional" marks a number the docs do not give. Joshua has not approved those.
local LINE_HALF_WIDTH = 2 -- Provisional. The brief only calls the lines thin and readable on a phone.

local Flame = {
    Skill2 = {
        name = "Hearthstep", manaCost = 18, cooldown = 7, damage = 14, length = 10, halfWidth = LINE_HALF_WIDTH,
        trail = { duration = 3, damagePerSecond = 6 },
    },
    Skill3 = { name = "Pyre Ring", manaCost = 28, cooldown = 10, damage = 26, radius = 12, knockback = 6 },
    Ultimate = {
        name = "Ashen Verdict", manaCost = 50, cooldown = 45, damage = 55, radius = 18, delay = 1,
        burn = { damagePerTick = 6, tickInterval = 1, ticks = 4 },
    },
}
local Lightning = {
    Skill1 = {
        name = "Volt Dash", manaCost = 16, cooldown = 4.5, damage = 12, length = 16, halfWidth = LINE_HALF_WIDTH,
        invulnerability = 0.12,
    },
    Skill2 = {
        name = "Static Needle", manaCost = 14, cooldown = 3.5, damage = 18, length = 28, halfWidth = LINE_HALF_WIDTH,
        interrupt = 0.25,
    },
    Skill3 = { name = "Chain Flash", manaCost = 26, cooldown = 9, damages = { 20, 14, 10 }, jumpRange = 10, jumps = 2 },
    Ultimate = {
        name = "Stormstride", manaCost = 50, cooldown = 45, duration = 4, moveMultiplier = 1.35, basicBonusDamage = 6,
        dodgeCooldownMultiplier = 0.70,
    },
}
local Frost = {
    Skill1 = {
        name = "Frost Bolt", manaCost = 16, cooldown = 4, damage = 16, length = 26, halfWidth = LINE_HALF_WIDTH, chill = 2,
    },
    Skill2 = {
        name = "Rime Field", manaCost = 24, cooldown = 9, radius = 10, duration = 4, damagePerSecond = 6, chillPerSecond = 1,
    },
    Skill3 = { name = "Iceguard", manaCost = 20, cooldown = 12, duration = 4, damageMultiplier = 0.50, attackerChill = 2 },
    Ultimate = { name = "Stillheart", manaCost = 50, cooldown = 45, damage = 30, radius = 16, chill = 3, freeze = 1.25 },
}

for _, power in { Flame, Lightning, Frost } :: { any } do
    for _, skill in power do
        for _, value in skill do
            if type(value) == "table" then
                table.freeze(value)
            end
        end
        table.freeze(skill)
    end
    table.freeze(power)
end

return table.freeze({
    Flame = Flame,
    Lightning = Lightning,
    Frost = Frost,
    Chill = table.freeze({
        maxStacks = 5,
        duration = 4,
        slowPerStack = 0.06,
        freeze = 1,
        bossSlow = 1,
        bossMoveMultiplier = 0.60,
        bossStacksLeft = 2,
    }),
})
