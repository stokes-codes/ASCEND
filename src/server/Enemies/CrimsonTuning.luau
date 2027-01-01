--!strict
-- The enemies of Floors 26 to 50, the Crimson Abyss. Fighter plays them. Every number is provisional.
local Moves = require("./Moves")
local fan, circle, line, ring = Moves.fan, Moves.circle, Moves.line, Moves.ring

local crimson: { [string]: Moves.Info } = {
    -- A fencer. Lunges and flicks, or holds up its blade and waits for you to hit it.
    MirrorDuelist = {
        prefix = "Duelist", maxHealth = 90, moveSpeed = 13, idle = { min = 0.5, max = 0.9 }, recover = 0.6, staggers = true,
        moves = {
            line("DuelistLunge", 0.65, 0, 9, 0.18, 16, 2, { follow = "DuelistFlick" }), fan("DuelistFlick", 0.45, 9.5, 110, 12, { follows = true }),
            {
                id = "DuelistGuard", shape = "Guard", windup = 1.3, minRange = 0, maxRange = 9, damage = 0, share = 0.25, cooldown = 6,
                follow = "DuelistRiposte",
            } :: Moves.Move,
            line("DuelistRiposte", 0.45, 0, 13, 0.2, 20, 0, { follows = true }),
        },
    },
    -- Charges past you and comes back the same way. Up close its halo breaks outward.
    ShardLancer = {
        prefix = "Lancer", maxHealth = 80, moveSpeed = 12, idle = { min = 0.6, max = 1.0 }, recover = 0.8, staggers = true,
        moves = {
            line("LancerCharge", 0.9, 9, 24, 0.45, 22, 5, { follow = "LancerReturn" }), line("LancerReturn", 0.5, 0, 20, 0.4, 16, 0, { follows = true }),
            fan("LancerPierce", 0.7, 14, 20, 18), circle("LancerHalo", 1.0, 8, 14, 5),
        },
    },
    -- Circles you, runs through you and strikes from the side you are not looking at.
    CrimsonVeil = {
        prefix = "Veil", maxHealth = 48, moveSpeed = 17, idle = { min = 0.8, max = 1.3 }, recover = 0.5, staggers = true, prowl = 10,
        moves = {
            -- Short enough that it is still near you when it turns around.
            line("VeilPass", 0.6, 4, 11, 0.24, 10, 2.5, { maxRange = 8, follow = "VeilBackstab" }), fan("VeilBackstab", 0.4, 9, 70, 16, { follows = true }),
            fan("VeilCross", 0.55, 7, 130, 12),
        },
    },
    -- Slow. Whatever its maul breaks flies on, much farther than the maul reaches.
    PaneShatterer = {
        prefix = "Pane", maxHealth = 150, moveSpeed = 8, idle = { min = 0.6, max = 1.0 }, recover = 1.1, staggers = false,
        moves = {
            fan("PaneCrush", 1.1, 10, 50, 26, { follow = "PaneShards" }), fan("PaneShards", 0.5, 18, 80, 12, { follows = true }),
            circle("PaneSpin", 1.15, 11, 22, 7), ring("PaneThrow", 1.1, 8, 18, { minRange = 11, cooldown = 5 }),
        },
    },
    -- Hides behind a shield of glass. Light goes through its baton as one thin ray, and comes out as many.
    PrismAegis = {
        prefix = "Aegis", maxHealth = 130, moveSpeed = 8, idle = { min = 0.7, max = 1.1 }, recover = 1.0, staggers = false,
        shield = { share = 0.3, arcDegrees = 130, turn = 95 },
        moves = {
            line("AegisBash", 0.6, 0, 8, 0.22, 14, 3), circle("AegisDome", 1.1, 12, 20, 7),
            fan("AegisBeam", 1.0, 22, 16, 20, { minRange = 6, cooldown = 4, follow = "AegisSplit" }),
            fan("AegisSplit", 0.5, 13, 110, 12, { follows = true }),
        },
    },
    -- Everything it sings comes back once, wider and weaker.
    EchoCantor = {
        prefix = "Echo", maxHealth = 55, moveSpeed = 11, idle = { min = 0.8, max = 1.3 }, recover = 0.9, staggers = true, keep = 12,
        moves = {
            ring("EchoNote", 1.0, 6, 14, { follow = "EchoAnswer" }), ring("EchoAnswer", 0.65, 8, 10, { follows = true }),
            circle("EchoPulse", 0.9, 7, 16, 5, { follow = "EchoReturn" }), circle("EchoReturn", 0.8, 11, 10, 0, { follows = true }),
        },
    },
    -- The elite. It has an answer at every distance.
    GlassTribune = {
        prefix = "Tribune", maxHealth = 320, moveSpeed = 10, idle = { min = 0.5, max = 0.9 }, recover = 1.0, staggers = false,
        moves = {
            fan("TribuneSweep", 0.85, 13, 160, 18, { follow = "TribuneThrust" }), fan("TribuneThrust", 0.5, 18, 24, 20, { follows = true }),
            line("TribuneMarch", 0.9, 9, 20, 0.4, 22, 5), circle("TribuneCrown", 1.25, 13, 24, 7),
            ring("TribuneRain", 1.1, 9, 18, { minRange = 10, cooldown = 4 }),
        },
    },
}
return crimson
