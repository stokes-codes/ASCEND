--!strict
-- Bodies of the first enemies of Floors 6 to 25. BodyPlans explains the fields. Every place and size is measured from
-- Gemini's built models (ART-07 V2, 75d60c8), whose left is our right because they are turned to face -Z.
local IRON, HORN, GLOW_AT_REST = { 92, 88, 98 }, { 150, 134, 112 }, { 58, 54, 66 }

local hound = {
    height = 1.85, root = { 1.2, 1.6, 3 }, hip = -0.25, shoulder = { 0.64, -0.25 }, armLength = 1.6, legLength = 1.6, legOffset = 0.62,
    agentRadius = 2.5,
    limbs = {
        Torso = { at = { 0, 0.05, -0.01 }, size = { 1.46, 2.33, 3.24 } },
        Head = { at = { 0, 0.4, -1.96 }, size = { 1.04, 1.66, 1.83 } },
        Chest = { at = { 0, -0.35, -0.56 }, size = { 0.96, 0.8, 1.44 } },
        FrontRightLeg = { at = { 0.64, -0.97, -1.23 }, size = { 0.46, 1.77, 1.11 } },
        FrontLeftLeg = { at = { -0.64, -0.97, -1.23 }, size = { 0.46, 1.77, 1.11 } },
        BackRightLeg = { at = { 0.63, -0.87, 1.23 }, size = { 0.57, 1.95, 1.18 } },
        BackLeftLeg = { at = { -0.63, -0.87, 1.23 }, size = { 0.57, 1.95, 1.18 } },
    },
    decor = {
        { name = "WeaponGlow", limb = "Head", at = { 0, 0.18, -2.26 }, size = { 0.44, 0.27, 0.98 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "Tail", limb = "Torso", at = { 0, 0.8, 2.37 }, size = { 0.32, 1.56, 1.88 }, color = HORN, material = "Slate" },
    },
    color = { 90, 97, 110 }, chestColor = { 255, 94, 26 }, material = "Slate",
    tellColor = { 255, 120, 90 }, tellCore = { 255, 214, 200 },
}

local flayer = {
    height = 4.1, root = { 3, 3, 2 }, hip = -1.2, shoulder = { 1.92, 1.65 }, armLength = 3.6, legLength = 2.9, legOffset = 0.82,
    agentRadius = 3,
    limbs = {
        Torso = { at = { 0, 0.04, -0.05 }, size = { 3.52, 6.57, 2.64 } },
        Head = { at = { 0, 3.06, -0.22 }, size = { 3.62, 1.79, 1.26 } },
        Chest = { at = { 0, 0.7, -1.06 }, size = { 0.78, 0.8, 0.26 } },
        RightArm = { at = { 2.11, 0.5, -0.12 }, size = { 1.83, 3.59, 1.68 } },
        LeftArm = { at = { -2.11, 0.5, -0.12 }, size = { 1.83, 3.59, 1.68 } },
        RightLeg = { at = { 1.1, -2.55, -0.12 }, size = { 1.38, 3.1, 1.23 } },
        LeftLeg = { at = { -1.1, -2.55, -0.12 }, size = { 1.38, 3.1, 1.23 } },
    },
    decor = {
        { name = "Weapon", limb = "RightArm", at = { 2.47, -2.06, -0.99 }, size = { 0.83, 2.19, 1.91 }, color = IRON, material = "Metal" },
        { name = "WeaponGlow", limb = "RightArm", at = { 2.48, -2.9, -0.92 }, size = { 0.73, 0.24, 1 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "SecondWeapon", limb = "LeftArm", at = { -2.47, -2.06, -0.99 }, size = { 0.83, 2.19, 1.91 }, color = IRON, material = "Metal" },
        { name = "SecondGlow", limb = "LeftArm", at = { -2.48, -2.9, -0.92 }, size = { 0.73, 0.24, 1 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
    },
    color = { 54, 50, 52 }, chestColor = { 255, 78, 24 }, material = "CorrodedMetal",
    tellColor = { 255, 200, 190 }, tellCore = { 255, 240, 236 },
}

local bell = {
    height = 3.55, root = { 2, 2.4, 1.2 }, hip = -1.9, shoulder = { 1.02, 1.17 }, armLength = 2.2, legLength = 1.65, legOffset = 0.38,
    agentRadius = 2,
    limbs = {
        Torso = { at = { 0, -0.57, 0.09 }, size = { 2, 5.29, 1.76 } },
        Head = { at = { 0, 2.46, -0.2 }, size = { 1.88, 2.32, 1.86 } },
        Chest = { at = { 0, 0.31, -0.77 }, size = { 0.44, 0.6, 0.38 } },
        RightArm = { at = { 1.27, 0.19, -0.39 }, size = { 0.82, 2.18, 1.31 } },
        LeftArm = { at = { -1.27, 0.19, -0.39 }, size = { 0.82, 2.18, 1.31 } },
        RightLeg = { at = { 0.38, -2.73, -0.12 }, size = { 0.34, 1.64, 0.65 } },
        LeftLeg = { at = { -0.38, -2.73, -0.12 }, size = { 0.34, 1.64, 0.65 } },
    },
    decor = {
        { name = "Weapon", limb = "RightArm", at = { 1.51, -0.03, -0.75 }, size = { 0.36, 6.6, 0.39 }, color = HORN, material = "Wood" },
        { name = "WeaponHead", limb = "RightArm", at = { 1.58, 2.42, -0.78 }, size = { 1.12, 1.54, 1.12 }, color = HORN, material = "CorrodedMetal" },
        { name = "WeaponGlow", limb = "RightArm", at = { 1.58, 1.62, -0.78 }, size = { 0.44, 0.62, 0.44 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
    },
    color = { 58, 56, 74 }, chestColor = { 143, 98, 200 }, material = "Fabric",
    tellColor = { 255, 50, 205 }, tellCore = { 255, 205, 242 },
}

return table.freeze({ CinderHound = hound, IroncladFlayer = flayer, AshBellCantor = bell })
