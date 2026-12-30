--!strict
-- The enemies of Floors 76 to 100, the Fallen Kingdom. A court that still gives orders. Fighter plays them.
-- Every number is provisional. Not in the game yet: they still need their bodies, clips and warnings.
local Moves = require("./Moves")
local fan, circle, line, ring = Moves.fan, Moves.circle, Moves.line, Moves.ring

local fallen: { [string]: Moves.Info } = {
    -- Three beats: out, back, and through you.
    OathbreakerKnight = {
        prefix = "Oath", maxHealth = 140, moveSpeed = 12, idle = { min = 0.5, max = 0.9 }, recover = 1.1, staggers = true,
        moves = {
            fan("OathCut", 0.7, 10, 140, 16, { follow = "OathReversal" }), fan("OathReversal", 0.5, 10, 140, 14, { follows = true, follow = "OathBreak" }),
            line("OathBreak", 0.6, 0, 13, 0.24, 20, 0, { follows = true }), line("OathCharge", 0.85, 10, 20, 0.4, 20, 6),
        },
    },
    -- Reads out an order. Whoever still walks when it ends is punished.
    DecreeHerald = {
        prefix = "Decree", maxHealth = 74, moveSpeed = 10, idle = { min = 0.8, max = 1.2 }, recover = 0.8, staggers = true, keep = 14,
        moves = {
            Moves.decree("DecreeStill", "Still", 1.7, 18, 9), ring("DecreeSigil", 1.0, 7.5, 16, { minRange = 5 }), circle("DecreeArch", 0.95, 8, 14, 4),
        },
    },
    -- Gone from where it stood, and its daggers close behind you.
    CrownlessScout = {
        prefix = "Scout", maxHealth = 60, moveSpeed = 18, idle = { min = 0.7, max = 1.1 }, recover = 0.6, staggers = true, prowl = 12,
        moves = {
            fan("ScoutScissor", 0.55, 8, 100, 14), Moves.blink("ScoutVanish", 0.65, 22, 5, "ScoutAmbush", 5),
            fan("ScoutAmbush", 0.45, 9, 80, 16, { follows = true }),
        },
    },
    -- Keeps you at the point of its halberd. Behind the shield it is a wall.
    ThroneWarden = {
        prefix = "Throne", maxHealth = 160, moveSpeed = 8, idle = { min = 0.6, max = 1.0 }, recover = 1.0, staggers = false,
        shield = { share = 0.3, arcDegrees = 140, turn = 100 },
        moves = {
            fan("ThroneThrust", 0.85, 16, 20, 22, { minRange = 6 }), line("ThroneWall", 0.75, 0, 9, 0.24, 14, 4, { follow = "ThroneReap" }),
            fan("ThroneReap", 0.6, 12, 150, 16, { follows = true }),
        },
    },
    -- While its banner is up the others run faster and hit harder. It ends with the Squire.
    BannerSquire = {
        prefix = "Banner", maxHealth = 76, moveSpeed = 12, idle = { min = 0.7, max = 1.1 }, recover = 0.8, staggers = true, keep = 13,
        moves = {
            Moves.support("BannerCadence", "Rally", 1.1, 34, 11, { seconds = 6, speed = 1.25, force = 1.25 }),
            ring("BannerStake", 0.95, 6.5, 14, { minRange = 6 }), fan("BannerSweep", 0.65, 8, 150, 12),
        },
    },
    -- Its censer flies in a wide circle. Beside it you are safe, until the smoke comes down there.
    CenserSeneschal = {
        prefix = "Seneschal", maxHealth = 130, moveSpeed = 9, idle = { min = 0.5, max = 0.9 }, recover = 0.95, staggers = true,
        moves = {
            Moves.halo("SeneschalOrbit", 1.25, 6, 16, 20, 4, { follow = "SeneschalSmoke" }), circle("SeneschalSmoke", 0.95, 8, 16, 0, { follows = true }),
            fan("SeneschalCast", 0.8, 15, 26, 16),
        },
    },
    -- The elite. Its two orders say the opposite of each other.
    RegentHollow = {
        prefix = "Regent", maxHealth = 430, moveSpeed = 10, idle = { min = 0.5, max = 0.8 }, recover = 1.05, staggers = false,
        moves = {
            fan("RegentSentence", 0.9, 13, 120, 22, { follow = "RegentAppeal" }), fan("RegentAppeal", 0.55, 15, 60, 18, { follows = true }),
            Moves.decree("RegentEdict", "Still", 1.6, 18, 12, { follow = "RegentPursuit" }),
            Moves.decree("RegentPursuit", "Move", 1.2, 18, 0, { follows = true }),
            Moves.halo("RegentCrown", 1.25, 6, 17, 22, 8), line("RegentMarch", 0.85, 10, 20, 0.4, 20, 6),
        },
    },
}
return fallen
