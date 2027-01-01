--!strict
-- The size and shape of every enemy, in studs. Everything is measured from the root, which floats `height` above the feet.
-- Joints sit where Gemini's models have theirs, so a model can cover its body part by part.
local CrimsonBodies = require("./CrimsonBodies")
local DepthsBodies = require("./DepthsBodies")
local BossBodies = require("./BossBodies")
local FallenBodies = require("./FallenBodies")
local ShatteredBodies = require("./ShatteredBodies")

export type Rgb = { number }
export type Limb = { at: { number }, size: { number } }
-- A piece that hangs on a limb and moves with it.
export type Decor = { name: string, limb: string, at: { number }, size: { number }, color: Rgb, material: string, turn: { number }? }
export type Plan = {
    height: number,
    root: { number },
    hip: number,
    shoulder: { number },
    armLength: number,
    legLength: number,
    legOffset: number,
    -- How much room it needs to walk.
    agentRadius: number,
    limbs: { [string]: Limb },
    decor: { Decor },
    color: Rgb,
    chestColor: Rgb,
    -- What its warnings and attacks look like: the color, and the brighter middle and edges.
    tellColor: Rgb,
    tellCore: Rgb,
    material: string,
}

local GLOW_AT_REST = { 58, 54, 66 }

local stalker: Plan = {
    height = 3, root = { 2, 2, 1 }, hip = -1, shoulder = { 1.45, 1.1 }, armLength = 3, legLength = 2, legOffset = 0.43,
    agentRadius = 2,
    limbs = {
        Torso = { at = { 0, 0.2, 0 }, size = { 2, 2.4, 1 } },
        Head = { at = { 0, 2.1, -0.2 }, size = { 1.1, 1.2, 1.1 } },
        Chest = { at = { 0, 0.5, -0.5 }, size = { 0.7, 0.7, 0.2 } },
        LeftArm = { at = { -1.45, -0.4, 0 }, size = { 0.7, 3, 0.7 } },
        RightArm = { at = { 1.45, -0.4, 0 }, size = { 0.7, 3, 0.7 } },
        LeftLeg = { at = { -0.43, -2, 0 }, size = { 0.75, 2, 0.9 } },
        RightLeg = { at = { 0.43, -2, 0 }, size = { 0.75, 2, 0.9 } },
    },
    -- StalkerLook adds its plates.
    decor = {},
    color = { 45, 43, 48 }, chestColor = { 255, 70, 74 }, material = "Basalt",
    tellColor = { 226, 30, 52 }, tellCore = { 255, 176, 170 },
}

local ROBE, COLLAR, MASK = { 46, 41, 54 }, { 74, 68, 82 }, { 196, 190, 186 }
local cantor: Plan = {
    height = 3.3, root = { 2, 2, 1 }, hip = -1.05, shoulder = { 1.12, 1.48 }, armLength = 3.78, legLength = 2.25, legOffset = 0.34,
    agentRadius = 2,
    limbs = {
        Torso = { at = { 0, 0.55, 0 }, size = { 1.7, 3.2, 1 } },
        Head = { at = { 0, 2.57, 0 }, size = { 1.1, 1.5, 1.1 } },
        Chest = { at = { 0, 0.66, -0.52 }, size = { 0.18, 0.64, 0.12 } },
        LeftArm = { at = { -1.12, -0.41, 0 }, size = { 0.45, 3.78, 0.5 } },
        RightArm = { at = { 1.12, -0.41, 0 }, size = { 0.45, 3.78, 0.5 } },
        LeftLeg = { at = { -0.34, -2.175, 0 }, size = { 0.5, 2.25, 0.65 } },
        RightLeg = { at = { 0.34, -2.175, 0 }, size = { 0.5, 2.25, 0.65 } },
    },
    decor = {
        { name = "Robe", limb = "Torso", at = { 0, -1.35, 0.05 }, size = { 1.55, 1.9, 1.15 }, color = ROBE, material = "Fabric" },
        { name = "Mantle", limb = "Torso", at = { 0, 1.75, 0 }, size = { 2.5, 0.55, 1.35 }, color = COLLAR, material = "Slate" },
        { name = "Stole", limb = "Torso", at = { 0, -0.55, -0.56 }, size = { 0.5, 2.4, 0.08 }, color = COLLAR, material = "Fabric" },
        { name = "Collar", limb = "Torso", at = { 0, 2.35, 0.55 }, size = { 1.7, 1.3, 0.16 }, color = COLLAR, material = "Slate", turn = { 12, 0, 0 } },
        { name = "Mask", limb = "Head", at = { 0, 2.5, -0.56 }, size = { 0.66, 0.95, 0.1 }, color = MASK, material = "Marble" },
    },
    color = ROBE, chestColor = { 150, 110, 220 }, material = "Slate",
    tellColor = { 152, 34, 255 }, tellCore = { 240, 205, 255 },
}

local IRON, STEEL, FACE = { 58, 53, 58 }, { 92, 88, 98 }, { 50, 47, 58 }
local warden: Plan = {
    height = 3.6, root = { 2.6, 2.4, 1.6 }, hip = -0.95, shoulder = { 1.62, 1.6 }, armLength = 3.66, legLength = 2.65, legOffset = 0.78,
    agentRadius = 2.5,
    limbs = {
        Torso = { at = { 0, 0.55, 0 }, size = { 2.5, 3.1, 1.5 } },
        Head = { at = { 0, 2.84, -0.05 }, size = { 1.15, 1.5, 1.2 } },
        Chest = { at = { 0, 0.75, -0.78 }, size = { 0.14, 0.94, 0.08 } },
        LeftArm = { at = { -1.62, -0.23, 0 }, size = { 0.9, 3.66, 0.95 } },
        RightArm = { at = { 1.62, -0.23, 0 }, size = { 0.9, 3.66, 0.95 } },
        LeftLeg = { at = { -0.78, -2.275, 0 }, size = { 1, 2.65, 1.1 } },
        RightLeg = { at = { 0.78, -2.275, 0 }, size = { 1, 2.65, 1.1 } },
    },
    decor = {
        { name = "PauldronL", limb = "Torso", at = { -1.65, 1.75, 0 }, size = { 1.35, 0.95, 1.5 }, color = STEEL, material = "CorrodedMetal", turn = { 0, 0, 16 } },
        { name = "PauldronR", limb = "Torso", at = { 1.65, 1.75, 0 }, size = { 1.35, 0.95, 1.5 }, color = STEEL, material = "CorrodedMetal", turn = { 0, 0, -16 } },
        { name = "Helm", limb = "Head", at = { 0, 3.05, -0.5 }, size = { 1.2, 0.5, 0.4 }, color = STEEL, material = "CorrodedMetal" },
        { name = "Shield", limb = "LeftArm", at = { -2.41, -0.77, -0.28 }, size = { 0.45, 3.9, 1.77 }, color = FACE, material = "Slate" },
        { name = "ShieldGlow", limb = "LeftArm", at = { -2.68, -0.65, -0.28 }, size = { 0.12, 1.63, 0.64 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "Weapon", limb = "RightArm", at = { 2.18, -0.9, -0.07 }, size = { 0.28, 3.7, 0.28 }, color = IRON, material = "Metal" },
        { name = "WeaponHead", limb = "RightArm", at = { 2.18, -2.85, -0.07 }, size = { 1.19, 1.35, 1.37 }, color = STEEL, material = "CorrodedMetal" },
        { name = "WeaponGlow", limb = "RightArm", at = { 2.18, -2.26, -0.07 }, size = { 1.24, 0.14, 1.42 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
    },
    color = { 52, 48, 58 }, chestColor = { 167, 180, 194 }, material = "Slate",
    tellColor = { 24, 214, 176 }, tellCore = { 200, 255, 240 },
}

local sentinel: Plan = {
    height = 4.8, root = { 3.4, 3, 2 }, hip = -1.2, shoulder = { 2.15, 2.15 }, armLength = 4.81, legLength = 3.6, legOffset = 1.02,
    agentRadius = 3,
    limbs = {
        Torso = { at = { 0, 0.75, 0 }, size = { 3.4, 4.2, 1.9 } },
        Head = { at = { 0, 3.8, -0.1 }, size = { 1.3, 2, 1.25 } },
        Chest = { at = { 0, 0.95, -0.98 }, size = { 0.18, 1.56, 0.12 } },
        LeftArm = { at = { -2.15, -0.255, 0 }, size = { 1.1, 4.81, 1.15 } },
        RightArm = { at = { 2.15, -0.255, 0 }, size = { 1.1, 4.81, 1.15 } },
        LeftLeg = { at = { -1.02, -3, 0 }, size = { 1.25, 3.6, 1.4 } },
        RightLeg = { at = { 1.02, -3, 0 }, size = { 1.25, 3.6, 1.4 } },
    },
    decor = {
        { name = "PauldronL", limb = "Torso", at = { -2.25, 2.45, 0 }, size = { 1.7, 1.25, 1.9 }, color = STEEL, material = "CorrodedMetal", turn = { 0, 0, 18 } },
        { name = "PauldronR", limb = "Torso", at = { 2.25, 2.45, 0 }, size = { 1.7, 1.25, 1.9 }, color = STEEL, material = "CorrodedMetal", turn = { 0, 0, -18 } },
        { name = "Gorget", limb = "Torso", at = { 0, 2.95, 0 }, size = { 2.2, 0.6, 1.6 }, color = FACE, material = "Slate" },
        { name = "Brow", limb = "Head", at = { 0, 4.2, -0.62 }, size = { 1.4, 0.6, 0.35 }, color = STEEL, material = "CorrodedMetal" },
        { name = "Weapon", limb = "RightArm", at = { 2.72, -0.83, -0.08 }, size = { 0.5, 7.7, 0.5 }, color = IRON, material = "Metal" },
        { name = "WeaponGlow", limb = "RightArm", at = { 2.72, -3.44, -0.18 }, size = { 0.88, 1.77, 0.62 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
    },
    color = { 44, 42, 52 }, chestColor = { 167, 180, 194 }, material = "Slate",
    tellColor = { 120, 160, 255 }, tellCore = { 240, 245, 255 },
}

-- A piece of the Sentinel, half as tall as the player.
local shardling: Plan = {
    height = 1.5, root = { 1.4, 1.6, 1 }, hip = -0.64, shoulder = { 0.85, 0.58 }, armLength = 1.3, legLength = 0.86, legOffset = 0.34,
    agentRadius = 1.5,
    limbs = {
        Torso = { at = { 0, 0.05, 0 }, size = { 1.44, 1.53, 0.88 } },
        Head = { at = { 0, 1.025, -0.02 }, size = { 0.76, 0.75, 0.64 } },
        Chest = { at = { 0, 0.06, -0.46 }, size = { 0.16, 0.72, 0.1 } },
        LeftArm = { at = { -0.85, -0.07, 0 }, size = { 0.42, 1.3, 0.56 } },
        RightArm = { at = { 0.85, -0.07, 0 }, size = { 0.42, 1.3, 0.56 } },
        LeftLeg = { at = { -0.34, -1.07, 0 }, size = { 0.44, 0.86, 0.56 } },
        RightLeg = { at = { 0.34, -1.07, 0 }, size = { 0.44, 0.86, 0.56 } },
    },
    decor = {
        { name = "WeaponGlow", limb = "RightArm", at = { 0.85, -0.42, -0.08 }, size = { 0.46, 0.52, 0.6 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
    },
    color = FACE, chestColor = { 167, 180, 194 }, material = "Slate",
    tellColor = { 120, 160, 255 }, tellCore = { 240, 245, 255 },
}

local plans: { [string]: Plan } = {
    HollowStalker = stalker, AshCantor = cantor, VaultWarden = warden, HollowSentinel = sentinel,
    SentinelShardling = shardling,
}
for _, realm in { DepthsBodies, CrimsonBodies, ShatteredBodies, FallenBodies, BossBodies } :: { any } do
    for name, plan in realm :: { [string]: Plan } do
        plans[name] = plan
    end
end
return table.freeze(plans)
