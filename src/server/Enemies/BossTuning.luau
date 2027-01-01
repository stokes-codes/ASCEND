--!strict
-- The bosses at the end of every 25 floors, from docs/FUTURE_ATTACK_LIBRARY.md. Fighter plays them. Every number is provisional.
local Moves = require("./Moves")
local fan, circle, line, wave = Moves.fan, Moves.circle, Moves.line, Moves.wave
local beam, echo, blink, grid, ring = Moves.beam, Moves.echo, Moves.blink, Moves.grid, Moves.ring
local rain, eclipse, haven = Moves.rain, Moves.eclipse, Moves.haven

-- As long as the scene that shows it (client/Effects/EnemyClips).
local RISE = 5
-- What each break asks for.
local TRIALS: { [string]: { Moves.Trial } } = {
    -- The furnace runs over. Ring after ring, each with its gap somewhere else, until it has burnt out.
    Cinderlock = {
        { word = "Endure", moves = { "ForgeEmbers", "ForgeEmbers", "ForgeEmbers" } },
        { word = "Endure", moves = { "ForgeEmbers", "ForgeCrescent", "ForgeEmbers" } },
    },
    -- All of her are glass but one.
    Glasscrown = {
        { word = "Find", moves = { "MirrorShades", "MirrorShades", "MirrorShades" } },
        { word = "Find", moves = { "MirrorShades", "MirrorEcho", "MirrorShades", "MirrorShades" } },
    },
    -- First those who still build for him, while he pulls the floor away under everybody. Then the floor alone.
    Riftmason = {
        { word = "Helpers", moves = { "RiftGrid" }, helpers = { kind = "PlumblineCaster", count = 2 }, seconds = 24 },
        { word = "Endure", moves = { "RiftWell", "RiftGrid", "RiftCrumble", "RiftWell" } },
    },
    -- His last two knights, under falling swords. Then everything the tower has left, and one place to stand.
    Uncrowned = {
        { word = "Helpers", moves = { "CrownBlades" }, helpers = { kind = "CrownlessScout", count = 2 }, seconds = 24 },
        { word = "Endure", moves = { "CrownEclipse", "CrownJudgment" } },
    },
}
local shades: any = blink("MirrorShades", 0.9, 34, 9, "MirrorReap", 14)
shades.shades, shades.from, shades.opens, shades.recover = 3, 2, 1.6, 2.4
shades.minRange = 0
local gate: any = blink("RiftGate", 0.95, 36, 11, "RiftCharge", 8)
gate.minRange = 0

local bosses: { [string]: Moves.Info } = {
    -- Floor 25, "dodge and punish". The smith who forged the locks of the Depths, chained to his own anvil. His armor lets
    -- little through, until his hammer sticks in the floor and the furnace in his chest stands open.
    Cinderlock = {
        prefix = "Forge", maxHealth = 900, moveSpeed = 10, idle = { min = 0.7, max = 1.1 }, recover = 0.9, staggers = false,
        armor = 0.7, phases = { 0.66, 0.33 }, breaks = 1.8, pace = 0.75,
        rise = RISE, poise = 5, down = 3.5,
        trials = TRIALS.Cinderlock,
        moves = {
            fan("ForgeCrescent", 0.85, 13, 150, 20, { follow = "ForgeBackhand" }),
            fan("ForgeBackhand", 0.6, 13, 110, 16, { follows = true, from = 2 }),
            line("ForgeLunge", 0.9, 9, 24, 0.4, 22, 5, { hitRadius = 3.5 }),
            circle("ForgeBreaker", 1.25, 12, 32, 8, { recover = 2.2, opens = 1.6 }),
            wave("ForgeEmbers", 1.2, 30, 1.8, 65, 100, 20, 10, { from = 2, follow = "ForgeFlare" }),
            wave("ForgeFlare", 0.95, 30, 1.8, 65, -170, 20, 0, { from = 3, follows = true, keepsAim = true }),
        },
    },
    -- Floor 50, "observation". The queen of the mirrors, who could no longer tell herself from her reflections. Everything she
    -- does can be seen coming by whoever looks closely, and she is open only to whoever finds the real one.
    Glasscrown = {
        prefix = "Mirror", maxHealth = 850, moveSpeed = 12, idle = { min = 0.6, max = 1.0 }, recover = 0.8, staggers = false,
        armor = 0.75, phases = { 0.68, 0.34 }, breaks = 1.8, pace = 0.75,
        rise = RISE, poise = 5, down = 3.5,
        trials = TRIALS.Glasscrown,
        moves = {
            fan("MirrorSweep", 0.75, 14, 120, 18),
            line("MirrorThrust", 0.8, 10, 24, 0.32, 20, 5, { hitRadius = 2.5 }),
            blink("MirrorStep", 0.8, 34, 7, "MirrorReap", 8),
            fan("MirrorReap", 1, 13, 100, 20, { follows = true }),
            beam("MirrorBeam", 1.1, 32, 2, -60, 240, 2.6, 20, 11, { follow = "MirrorReturn" }),
            beam("MirrorReturn", 0.9, 32, 2, 60, -240, 2.6, 20, 0, { from = 3, follows = true }),
            shades,
            echo("MirrorEcho", 2.1, 34, 0.9, 24, 15, { from = 2 }),
        },
    },
    -- Floor 75, "positioning". The mason who laid the rooms of the tower and was walled into the last one. He never aims at
    -- the player alone: he changes which part of the floor is worth standing on.
    Riftmason = {
        prefix = "Rift", maxHealth = 900, moveSpeed = 10, idle = { min = 0.6, max = 1.0 }, recover = 0.85, staggers = false,
        armor = 0.75, phases = { 0.68, 0.34 }, breaks = 1.8, pace = 0.75,
        rise = RISE, poise = 5, down = 3.5,
        trials = TRIALS.Riftmason,
        moves = {
            fan("RiftSwing", 0.8, 13, 130, 20),
            circle("RiftMaul", 1.2, 12, 32, 9, { recover = 2.2, opens = 1.6 }),
            gate,
            line("RiftCharge", 0.75, 0, 26, 0.4, 22, 0, { hitRadius = 3.2, follows = true }),
            grid("RiftGrid", 1.5, 9, 36, 0.95, 22, 12, { follow = "RiftRelay" }),
            grid("RiftRelay", 1.1, 13, 39, 1.1, 22, 0, { from = 3, follows = true }),
            ring("RiftWell", 1.8, 9, 28, { cooldown = 11, from = 2, pulls = { radius = 30, speed = 7 } }),
            ring("RiftCrumble", 1, 8, 16, { cooldown = 7, from = 2, lingers = { seconds = 6, every = 0.6, damage = 7 } }),
        },
    },
    -- Floor 100, everything at once. The first who ever climbed the tower, and who took its throne instead of the way out.
    -- He begins as a man with a sword and ends as the tower itself, and even then he always leaves one place to stand.
    Uncrowned = {
        prefix = "Crown", maxHealth = 1100, moveSpeed = 12, idle = { min = 0.55, max = 0.95 }, recover = 0.8, staggers = false,
        armor = 0.75, phases = { 0.7, 0.36 }, breaks = 2, pace = 0.75,
        rise = RISE, poise = 6, down = 3.5,
        trials = TRIALS.Uncrowned,
        moves = {
            fan("CrownCut", 0.8, 14, 130, 20, { follow = "CrownReturn" }),
            fan("CrownReturn", 0.55, 14, 120, 18, { follows = true, follow = "CrownFall" }),
            circle("CrownFall", 1.2, 13, 32, 0, { follows = true, recover = 2, opens = 1.6 }),
            line("CrownLunge", 0.85, 9, 27, 0.35, 22, 5, { hitRadius = 2.8 }),
            rain("CrownBlades", 1.1, 6, 0.6, 0.9, 5, 14, 13, { from = 2 }),
            eclipse("CrownEclipse", 1.4, 11, 38, 2, 1, 26, 12, { from = 2, follow = "CrownPulse" }),
            eclipse("CrownPulse", 0.9, 11, 38, 3, 0.95, 26, 0, { from = 3, follows = true }),
            haven("CrownJudgment", 2.1, 6.5, 18, 44, 18, { from = 3, follow = "CrownVerdict" }),
            haven("CrownVerdict", 1.6, 6, 16, 44, 0, { from = 3, follows = true, recover = 3, opens = 2 }),
        },
    },
}
return bosses
