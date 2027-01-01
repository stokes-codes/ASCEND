--!strict
-- The three powers and what each skill costs, does and needs. The server decides with these numbers; the client shows
-- the same ones and answers a key at once with them. Values: docs/MILESTONE_1_FIVE_FLOOR.md, except where noted.
-- PROVISIONAL (Joshua, 2026-12-29: "at a certain point able to change your power ups and unlock new powers within
-- those powerup"): the levels.
export type Shape = "arc" | "path" | "ring" | "area" | "chain" | "self"
export type Field = { damage: number, interval: number, ticks: number, chill: number }
export type Skill = {
    name: string,
    line: string,
    -- The level that opens it.
    level: number,
    mana: number,
    cooldown: number,
    -- Seconds from the key to the strike, matched to the pose.
    windup: number,
    shape: Shape,
    -- Studs: the length of a path, the radius of a ring, how far a chain or an area can be aimed.
    reach: number,
    -- Studs to both sides of a path, the radius of an area, the jump of a chain.
    width: number,
    damage: number,
    -- An area that shows where it lands stays there. Others land where the player aims at the strike.
    placed: boolean?,
    -- Damage of the later targets of a chain.
    falloff: { number }?,
    burn: { damagePerTick: number, tickInterval: number, ticks: number }?,
    field: Field?,
    stagger: number?,
    chill: number?,
    -- Seconds that it freezes at five Chill, where it is not the usual one second.
    freeze: number?,
    -- The skill carries the player along its path.
    dash: { distance: number, duration: number, invulnerability: number }?,
    -- The next hit in this time does only this share of its damage.
    ward: { seconds: number, share: number }?,
    -- `dodge` is the share of the usual wait between dodges.
    storm: { seconds: number, speed: number, bonus: number, dodge: number }?,
}
export type Kit = { [string]: Skill }

local ORDER = table.freeze({ "Skill1", "Skill2", "Skill3", "Ultimate" })
-- From this level the Sanctuary offers every power.
local CHANGE_LEVEL = 5
-- In Limitless one more attack opens after this many waves each, whatever the level. tests/limitless.luau compares.
local EVERY_WAVES = 5
local POWERS = table.freeze({ "Flame", "Lightning", "Frost" })

local flame: Kit = {
    Skill1 = {
        name = "Cinder Sweep", line = "Burns enemies in a wide arc.", level = 1, mana = 22, cooldown = 5,
        windup = 0.18, shape = "arc", reach = 16, width = 0, damage = 22,
        burn = { damagePerTick = 4, tickInterval = 1, ticks = 3 },
    },
    Skill2 = {
        name = "Hearthstep", line = "A line of fire that keeps burning.", level = 3, mana = 18, cooldown = 7,
        windup = 0.28, shape = "path", reach = 10, width = 3, damage = 14,
        field = { damage = 6, interval = 1, ticks = 3, chill = 0 },
    },
    Skill3 = {
        name = "Pyre Ring", line = "Fire bursts out all around you.", level = 6, mana = 28, cooldown = 10,
        windup = 0.42, shape = "ring", reach = 12, width = 0, damage = 26, stagger = 0.4,
    },
    Ultimate = {
        name = "Ashen Verdict", line = "A great fire falls where you aim.", level = 10, mana = 50, cooldown = 45,
        windup = 1, shape = "area", reach = 18, width = 18, damage = 55, placed = true,
        burn = { damagePerTick = 6, tickInterval = 1, ticks = 4 },
    },
}
local lightning: Kit = {
    Skill1 = {
        name = "Volt Dash", line = "Dash through enemies.", level = 1, mana = 16, cooldown = 4.5,
        windup = 0.05, shape = "path", reach = 16, width = 3, damage = 12,
        dash = { distance = 16, duration = 0.28, invulnerability = 0.12 },
    },
    Skill2 = {
        name = "Static Needle", line = "A long bolt that interrupts.", level = 3, mana = 14, cooldown = 3.5,
        windup = 0.31, shape = "path", reach = 28, width = 2, damage = 18, stagger = 0.25,
    },
    Skill3 = {
        name = "Chain Flash", line = "Jumps to two more enemies.", level = 6, mana = 26, cooldown = 9,
        windup = 0.35, shape = "chain", reach = 18, width = 10, damage = 20, falloff = { 14, 10 },
    },
    Ultimate = {
        name = "Stormstride", line = "Faster feet and stronger strikes for 4 seconds.", level = 10, mana = 50, cooldown = 45,
        windup = 0.34, shape = "self", reach = 0, width = 0, damage = 0,
        storm = { seconds = 4, speed = 1.35, bonus = 6, dodge = 0.70 },
    },
}
local frost: Kit = {
    Skill1 = {
        name = "Frost Bolt", line = "A cold bolt. Chill slows, five freeze.", level = 1, mana = 16, cooldown = 4,
        windup = 0.18, shape = "path", reach = 26, width = 2, damage = 16, chill = 2,
    },
    Skill2 = {
        name = "Rime Field", line = "Frozen ground that hurts and chills.", level = 3, mana = 24, cooldown = 9,
        windup = 0.39, shape = "area", reach = 18, width = 10, damage = 0,
        field = { damage = 6, interval = 1, ticks = 4, chill = 1 },
    },
    Skill3 = {
        name = "Iceguard", line = "Halves one hit within 4s and chills the attacker.", level = 6, mana = 20, cooldown = 12,
        windup = 0.31, shape = "self", reach = 0, width = 0, damage = 0, ward = { seconds = 4, share = 0.5 },
    },
    Ultimate = {
        name = "Stillheart", line = "A burst of cold that can freeze everyone near.", level = 10, mana = 50, cooldown = 45,
        windup = 0.51, shape = "ring", reach = 16, width = 0, damage = 30, chill = 3, freeze = 1.25,
    },
}
local kits: { [string]: Kit } = { Flame = flame, Lightning = lightning, Frost = frost }
for _, kit in kits do
    for _, skill in kit do
        table.freeze(skill)
    end
    table.freeze(kit)
end

local function get(powerId: string?, actionId: string): Skill?
    local kit = if powerId then kits[powerId] else nil
    return if kit then kit[actionId] else nil
end

-- The Chill of one sword hit. Only Frost has any.
local function basicChill(powerId: string?): number
    return if powerId == "Frost" then 1 else 0
end

-- What a player of this level can use.
local function open(powerId: string?, level: number): Kit
    local result: Kit = {}
    for _, actionId in ORDER do
        local skill = get(powerId, actionId)
        if skill and level >= skill.level then
            result[actionId] = skill
        end
    end
    return result
end

-- The first skills of a power, whatever the level. A Limitless run opens them one after the other.
local function first(powerId: string?, count: number): Kit
    local result: Kit = {}
    for index, actionId in ORDER do
        local skill = get(powerId, actionId)
        if skill and index <= count then
            result[actionId] = skill
        end
    end
    return result
end

-- What a player can use now. `runSkills` is the player attribute WaveSkills, which only a Limitless run sets.
local function usable(powerId: string?, level: number, runSkills: any): Kit
    return if type(runSkills) == "number" then first(powerId, runSkills) else open(powerId, level)
end

-- The next skill that is still closed, for the menu.
local function nextUp(powerId: string?, level: number): Skill?
    for _, actionId in ORDER do
        local skill = get(powerId, actionId)
        if skill and level < skill.level then
            return skill
        end
    end
    return nil
end

return table.freeze({
    kits = table.freeze(kits), order = ORDER, powers = POWERS, changeLevel = CHANGE_LEVEL, get = get, open = open, first = first, usable = usable, everyWaves = EVERY_WAVES, nextUp = nextUp,
    basicChill = basicChill,
})
