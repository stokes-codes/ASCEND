--!strict
-- The enemies of Floors 6 to 25. Fighter plays them. Every number is provisional.
-- Times are seconds, distances are studs, arcs are full angles in degrees, health and damage are those of Floor 1.

-- Fan and Circle go off around the enemy, Line is a dash, Ring lies on the floor where the player was going. Mend hurts
-- nobody: it gives hurt enemies within `radius` a `share` of their full health back, `most` times in a fight.
export type Move = {
    id: string, shape: "Fan" | "Circle" | "Line" | "Ring" | "Mend", windup: number, damage: number,
    -- How far away the player may be for it to begin.
    minRange: number, maxRange: number,
    reach: number?, arcDegrees: number?, radius: number?, distance: number?, duration: number?, hitRadius: number?,
    cooldown: number?, recover: number?,
    -- The attack that always comes after it. That one has `follows` and is never chosen on its own.
    follow: string?, follows: boolean?,
    share: number?, most: number?,
}
export type Info = {
    -- What the names of its attacks and poses begin with.
    prefix: string,
    maxHealth: number, moveSpeed: number, idle: { min: number, max: number }, recover: number, staggers: boolean, moves: { Move },
    -- Runs around the player this far away while it waits.
    prowl: number?,
    -- Walks off when the player is nearer than this.
    keep: number?,
    -- The share of a hit that gets through from the front, and how fast it turns with the player, in degrees a second.
    shield: { share: number, arcDegrees: number, turn: number }?,
}

local function fan(id: string, windup: number, reach: number, arc: number, damage: number, more: any?): Move
    local move: any = { id = id, shape = "Fan", windup = windup, minRange = 0, maxRange = reach - 1, reach = reach, arcDegrees = arc, damage = damage }
    for key, value in more or {} do
        move[key] = value
    end
    return move
end
local function circle(id: string, windup: number, radius: number, damage: number, cooldown: number): Move
    return { id = id, shape = "Circle", windup = windup, minRange = 0, maxRange = radius - 2, radius = radius, damage = damage, cooldown = cooldown }
end
local function line(id: string, windup: number, minRange: number, distance: number, duration: number, damage: number, cooldown: number, follow: string?): Move
    return {
        id = id, shape = "Line", windup = windup, minRange = minRange, maxRange = distance, distance = distance, duration = duration,
        hitRadius = 2.5, damage = damage, cooldown = cooldown, follow = follow,
    }
end
local function ring(id: string, windup: number, radius: number, damage: number, more: any?): Move
    local move: any = { id = id, shape = "Ring", windup = windup, minRange = 0, maxRange = 30, radius = radius, damage = damage }
    for key, value in more or {} do
        move[key] = value
    end
    return move
end

local depths: { [string]: Info } = {
    -- Quick and weak. Runs around you, then jumps.
    CinderHound = {
        prefix = "Hound", maxHealth = 42, moveSpeed = 17, idle = { min = 0.9, max = 1.5 }, recover = 0.5, staggers = true, prowl = 9,
        moves = { line("HoundPounce", 0.6, 5, 14, 0.3, 14, 2.5), fan("HoundBite", 0.55, 6, 80, 10) },
    },
    -- One slow heavy chop, or a wide low drag for somebody who tries to get behind it.
    SootCleaver = {
        prefix = "Cleaver", maxHealth = 78, moveSpeed = 12, idle = { min = 0.6, max = 1.0 }, recover = 0.9, staggers = true,
        moves = { fan("CleaverChop", 0.95, 9, 40, 24), fan("CleaverDrag", 0.7, 7, 200, 14, { cooldown = 4 }) },
    },
    -- Throws coals to where you are, and empties both bowls around itself when you come close.
    BrazierAcolyte = {
        prefix = "Acolyte", maxHealth = 52, moveSpeed = 11, idle = { min = 0.7, max = 1.1 }, recover = 0.6, staggers = true, keep = 13,
        moves = {
            ring("AcolyteCoals", 0.95, 6, 14, { follow = "AcolyteCoalsAgain", minRange = 6 }), ring("AcolyteCoalsAgain", 0.7, 6, 14, { follows = true }),
            circle("AcolytePour", 0.9, 8, 16, 5),
        },
    },
    -- The bell on its head rings around it. Its staff rings under you.
    AshBellCantor = {
        prefix = "Bell", maxHealth = 56, moveSpeed = 10, idle = { min = 0.8, max = 1.2 }, recover = 0.7, staggers = true, keep = 14,
        moves = { ring("BellKnell", 1.1, 9, 18, { minRange = 6 }), circle("BellToll", 1.1, 12, 20, 6) },
    },
    -- Hides behind a furnace grate. Walk around it, or hit it after it swung.
    GrateBulwark = {
        prefix = "Bulwark", maxHealth = 125, moveSpeed = 8, idle = { min = 0.7, max = 1.1 }, recover = 1.1, staggers = false,
        shield = { share = 0.35, arcDegrees = 130, turn = 80 },
        moves = { line("BulwarkShove", 0.75, 4, 10, 0.28, 16, 5), fan("BulwarkSlam", 0.85, 8, 110, 20) },
    },
    -- Sows slag where you want to go.
    SlagSower = {
        prefix = "Sower", maxHealth = 60, moveSpeed = 11, idle = { min = 0.4, max = 0.7 }, recover = 0.4, staggers = true, keep = 11,
        moves = { ring("SowerSlag", 1.0, 7.5, 12, { minRange = 5 }), fan("SowerScoop", 0.65, 7, 120, 14) },
    },
    -- A boxer with furnaces for fists: a jab that closes the gap, then a wide hook. From afar it hits the floor and the fire
    -- comes up under you.
    KilnReaver = {
        prefix = "Kiln", maxHealth = 135, moveSpeed = 10, idle = { min = 0.6, max = 1.0 }, recover = 0.95, staggers = false,
        moves = {
            line("KilnJab", 0.7, 0, 8, 0.22, 14, 2.5, "KilnHook"), fan("KilnHook", 0.5, 9, 150, 18, { follows = true }),
            ring("KilnErupt", 1.05, 7, 18, { minRange = 8, cooldown = 6 }),
        },
    },
    -- Circles wide, then dives through you. Close by, it shakes the dust off its wings.
    MothVesper = {
        prefix = "Moth", maxHealth = 40, moveSpeed = 16, idle = { min = 0.8, max = 1.3 }, recover = 0.55, staggers = true, prowl = 12,
        moves = { line("MothDive", 0.65, 4, 18, 0.36, 13, 2), circle("MothDust", 0.8, 7, 12, 3) },
    },
    -- Two shields and a long spear. The shields turn with you, but let more through than the Bulwark's grate.
    -- Inside the reach of its spear it only has the shields.
    RelicPhalanx = {
        prefix = "Phalanx", maxHealth = 105, moveSpeed = 9, idle = { min = 0.6, max = 1.0 }, recover = 0.8, staggers = true,
        shield = { share = 0.5, arcDegrees = 160, turn = 110 },
        moves = { fan("PhalanxThrust", 0.8, 14, 20, 20, { minRange = 6 }), fan("PhalanxBash", 0.6, 7, 150, 14) },
    },
    -- Writes three signs in a row under your feet, the last one the widest, or draws one long line at you.
    CinderScribe = {
        prefix = "Scribe", maxHealth = 54, moveSpeed = 10, idle = { min = 0.8, max = 1.2 }, recover = 0.6, staggers = true, keep = 14,
        moves = {
            ring("ScribeVerse", 0.9, 5, 11, { follow = "ScribeVerseAgain" }), ring("ScribeVerseAgain", 0.55, 5, 11, { follows = true, follow = "ScribeVerseLast" }),
            ring("ScribeVerseLast", 0.7, 7.5, 15, { follows = true }), fan("ScribeLine", 0.85, 18, 16, 16, { cooldown = 4 }),
        },
    },
    -- Slow and tall. Its censer swings around it, or flies out on its chain and is dragged back through you.
    CenserWarden = {
        prefix = "Censer", maxHealth = 110, moveSpeed = 9, idle = { min = 0.6, max = 1.1 }, recover = 0.85, staggers = true,
        moves = {
            circle("CenserSwing", 1.0, 10, 20, 4), fan("CenserCast", 0.8, 15, 28, 16, { follow = "CenserDrag" }),
            fan("CenserDrag", 0.5, 12, 80, 14, { follows = true }),
        },
    },
    -- Hit this one first. It heals the others, and a stagger stops the song.
    ChoirMender = {
        prefix = "Mender", maxHealth = 50, moveSpeed = 10, idle = { min = 0.8, max = 1.2 }, recover = 0.7, staggers = true, keep = 16,
        moves = {
            { id = "MenderMend", shape = "Mend", windup = 1.4, minRange = 0, maxRange = 40, damage = 0, radius = 30, share = 0.25, most = 3, cooldown = 7 } :: Move,
            ring("MenderNote", 0.95, 6.5, 12, { minRange = 7 }), fan("MenderChord", 0.7, 9, 160, 12, { cooldown = 3 }),
        },
    },
    -- The elite of the upper Depths. Its crozier sweeps out and back, its pipes blow around it, and it preaches fire at you.
    FurnacePrecentor = {
        prefix = "Precentor", maxHealth = 340, moveSpeed = 9, idle = { min = 0.5, max = 0.9 }, recover = 1.0, staggers = false,
        moves = {
            fan("PrecentorSweep", 0.9, 12, 160, 20, { follow = "PrecentorReturn" }), fan("PrecentorReturn", 0.55, 12, 160, 16, { follows = true }),
            circle("PrecentorOrgan", 1.3, 14, 24, 7), ring("PrecentorSermon", 1.0, 8, 18, { minRange = 9, cooldown = 6 }),
        },
    },
    -- The elite of Floor 10: left flail, right flail, and both at once around itself.
    IroncladFlayer = {
        prefix = "Flayer", maxHealth = 300, moveSpeed = 11, idle = { min = 0.6, max = 0.9 }, recover = 1.0, staggers = false,
        moves = {
            fan("FlayerLeft", 0.8, 10, 130, 18, { follow = "FlayerRight" }), fan("FlayerRight", 0.5, 10, 130, 18, { follows = true }),
            circle("FlayerWhirl", 1.2, 12, 24, 7), line("FlayerCharge", 0.85, 10, 20, 0.45, 22, 8),
        },
    },
}
for _, info in depths do
    for _, move in info.moves do
        table.freeze(move)
    end
    table.freeze(info.moves)
    table.freeze(info)
end
return table.freeze(depths)
