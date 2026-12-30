--!strict
-- The enemies of Floors 51 to 75, the Shattered Realm. Masons who measure, cut and open the floor. Fighter plays them.
-- Every number is provisional. Not in the game yet: they still need their bodies, clips and warnings.
local Moves = require("./Moves")
local fan, circle, line, ring = Moves.fan, Moves.circle, Moves.line, Moves.ring

local shattered: { [string]: Moves.Info } = {
    -- Chops, and the seam it cut runs on through the floor.
    SeamCutter = {
        prefix = "Seam", maxHealth = 120, moveSpeed = 12, idle = { min = 0.5, max = 0.9 }, recover = 0.9, staggers = true,
        moves = {
            fan("SeamChop", 0.85, 10, 50, 22, { follow = "SeamRip" }), fan("SeamRip", 0.55, 20, 18, 14, { follows = true }),
            fan("SeamDrag", 0.7, 8, 200, 14, { cooldown = 4 }),
        },
    },
    -- Its weight hangs over you and goes where you go. Just before it drops it stops following.
    PlumblineCaster = {
        prefix = "Plumb", maxHealth = 64, moveSpeed = 10, idle = { min = 0.7, max = 1.1 }, recover = 0.8, staggers = true, keep = 14,
        moves = {
            fan("PlumbBeam", 1.0, 22, 14, 18, { cooldown = 3 }), ring("PlumbDrop", 1.7, 6, 20, { minRange = 5, tracks = 0.6 }),
        },
    },
    -- Steps out of the room and back in behind you. A mark shows where.
    ShardStrider = {
        prefix = "Shard", maxHealth = 66, moveSpeed = 17, idle = { min = 0.7, max = 1.1 }, recover = 0.7, staggers = true, prowl = 11,
        moves = {
            Moves.blink("ShardBlink", 0.7, 20, 5, "ShardReturn", 4), fan("ShardReturn", 0.5, 9, 110, 16, { follows = true }),
            line("ShardRush", 0.6, 4, 14, 0.26, 13, 2),
        },
    },
    -- A shield like the stone that holds an arch.
    KeystoneGuard = {
        prefix = "Keystone", maxHealth = 150, moveSpeed = 8, idle = { min = 0.6, max = 1.0 }, recover = 1.0, staggers = false,
        shield = { share = 0.3, arcDegrees = 130, turn = 100 },
        moves = {
            line("KeystoneBash", 0.7, 3, 11, 0.26, 16, 4), fan("KeystoneSlam", 0.95, 9, 60, 24), circle("KeystoneFall", 1.15, 11, 20, 8),
        },
    },
    -- Ties one of the others to itself, and hardly anything hurts that one. Hit the Binder and the bond breaks.
    MortarBinder = {
        prefix = "Mortar", maxHealth = 72, moveSpeed = 10, idle = { min = 0.8, max = 1.2 }, recover = 0.8, staggers = true, keep = 15,
        moves = {
            Moves.support("MortarSeal", "Bond", 1.2, 30, 11, { share = 0.25, seconds = 9 }),
            ring("MortarCast", 1.0, 7, 14, { minRange = 6 }), circle("MortarSpill", 0.9, 8, 14, 4),
        },
    },
    -- The floor it breaks stays broken for as long as it lives, or until the crack closes.
    RiftTiller = {
        prefix = "Tiller", maxHealth = 145, moveSpeed = 9, idle = { min = 0.5, max = 0.9 }, recover = 0.95, staggers = true,
        moves = {
            ring("TillerFracture", 1.1, 7, 16, { minRange = 6, cooldown = 7, lingers = { seconds = 6, every = 0.8, damage = 6 } }),
            fan("TillerScoop", 0.75, 9, 130, 18, { follow = "TillerFling" }), fan("TillerFling", 0.55, 16, 40, 12, { follows = true }),
        },
    },
    -- The elite. It draws a cross on the floor, finds it wrong, and draws it again between the first lines.
    SurveyorArchon = {
        prefix = "Archon", maxHealth = 370, moveSpeed = 10, idle = { min = 0.5, max = 0.8 }, recover = 1.0, staggers = false,
        moves = {
            Moves.cross("ArchonVerdict", 1.2, 22, 5, 0, 22, 6, { follow = "ArchonRevision" }),
            Moves.cross("ArchonRevision", 0.85, 22, 5, 45, 18, 0, { follows = true }),
            fan("ArchonRule", 0.85, 13, 170, 18), ring("ArchonPlumb", 1.6, 6.5, 18, { minRange = 10, cooldown = 5, tracks = 0.6 }),
        },
    },
}
return shattered
