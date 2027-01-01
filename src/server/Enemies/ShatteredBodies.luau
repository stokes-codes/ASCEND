--!strict
-- Bodies of the enemies of Floors 51 to 75. BodyPlans explains the fields. Every place and size is measured from Gemini's
-- built models (ART-07 V2 group 4, 2ea939b), whose left is our right because they are turned to face -Z.
-- The models are not uploaded, so nobody wears them yet.
local STONE, TRIM, GLOW_AT_REST = { 92, 84, 112 }, { 176, 150, 104 }, { 58, 54, 66 }

-- A mason who cuts where the plan says there is a wall. Two slabs stand on its shoulders.
local seamCutter = {
    height = 3.5, root = { 2, 2.8, 1.4 }, hip = -1.4, shoulder = { 1.12, 1.64 }, armLength = 1.9, legLength = 2.1, legOffset = 0.51,
    agentRadius = 2,
    limbs = {
        Torso = { at = { 0, 0, -0.24 }, size = { 2.36, 4.1, 1.65 } },
        Head = { at = { 0, 2.7, -0.31 }, size = { 0.86, 1.53, 0.88 } },
        Chest = { at = { -0.18, 0.52, -0.82 }, size = { 0.6, 1.03, 0.36 } },
        RightArm = { at = { 1.06, 0.81, -0.61 }, size = { 1.39, 1.9, 1.63 } },
        LeftArm = { at = { -1.07, 0.9, -0.52 }, size = { 1.37, 1.73, 1.48 } },
        RightLeg = { at = { 0.51, -2.45, -0.31 }, size = { 0.61, 2.1, 1.11 } },
        LeftLeg = { at = { -0.51, -2.45, 0.07 }, size = { 0.61, 2.1, 0.89 } },
    },
    decor = {
        { name = "Weapon", limb = "RightArm", at = { 1.34, 0.42, -2.38 }, size = { 0.81, 1.29, 3.2 }, color = TRIM, material = "Metal" },
        { name = "WeaponGlow", limb = "RightArm", at = { 1.34, 0.24, -4.19 }, size = { 0.56, 0.56, 0.86 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "Slabs", limb = "Torso", at = { 0, 0.79, 0.65 }, size = { 2.76, 2.97, 0.51 }, color = TRIM, material = "Metal" },
    },
    color = STONE, chestColor = { 164, 91, 255 }, material = "Slate",
    tellColor = { 235, 235, 255 }, tellCore = { 255, 255, 255 },
}

-- A frame with two weights on its back, and a staff taller than itself.
local plumblineCaster = {
    height = 3.4, root = { 1.5, 2.7, 1.1 }, hip = -1.73, shoulder = { 0.87, 1.19 }, armLength = 1.8, legLength = 1.67, legOffset = 0.36,
    agentRadius = 2,
    limbs = {
        Torso = { at = { 0, -0.5, 0.04 }, size = { 1.82, 4.52, 1.14 } },
        Head = { at = { 0, 2.53, -0.02 }, size = { 1.03, 1.58, 0.79 } },
        Chest = { at = { 0, 0.44, -0.44 }, size = { 0.62, 0.62, 0.14 } },
        RightArm = { at = { 0.81, 0.98, -0.51 }, size = { 1.03, 1.42, 1.56 } },
        LeftArm = { at = { -0.82, 1.26, -0.43 }, size = { 1.01, 0.9, 1.41 } },
        RightLeg = { at = { 0.36, -2.56, -0.15 }, size = { 0.39, 1.67, 0.7 } },
        LeftLeg = { at = { -0.36, -2.56, -0.15 }, size = { 0.39, 1.67, 0.7 } },
    },
    decor = {
        { name = "Weapon", limb = "RightArm", at = { 1.08, 0.39, -0.94 }, size = { 0.85, 5.74, 0.24 }, color = TRIM, material = "Metal" },
        { name = "WeaponGlow", limb = "RightArm", at = { 1.08, 3.06, -0.94 }, size = { 0.44, 1, 0.44 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "Frame", limb = "Torso", at = { 0, 1.51, 0.92 }, size = { 2.6, 2.95, 0.4 }, color = TRIM, material = "Metal" },
        { name = "LeftPlumbGlow", limb = "Torso", at = { -1.1, -0.21, 0.92 }, size = { 0.32, 0.66, 0.32 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "RightPlumbGlow", limb = "Torso", at = { 1.1, -0.21, 0.92 }, size = { 0.32, 0.66, 0.32 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
    },
    color = STONE, chestColor = { 164, 91, 255 }, material = "Slate",
    tellColor = { 70, 170, 255 }, tellCore = { 216, 238, 255 },
}

-- Thin, with a blade on each arm and vanes behind it.
local shardStrider = {
    height = 3.1, root = { 1.4, 2.5, 0.9 }, hip = -1.32, shoulder = { 0.86, 1.42 }, armLength = 1.8, legLength = 1.78, legOffset = 0.39,
    agentRadius = 2,
    limbs = {
        Torso = { at = { 0, 0.13, -0.15 }, size = { 1.6, 3.11, 1.34 } },
        Head = { at = { 0, 2.38, -0.1 }, size = { 0.58, 1.44, 1.6 } },
        Chest = { at = { 0, 0.5, -0.78 }, size = { 0.16, 0.89, 0.43 } },
        RightArm = { at = { 0.8, 0.71, -0.81 }, size = { 1.1, 1.67, 1.37 } },
        LeftArm = { at = { -0.8, 0.71, -0.81 }, size = { 1.1, 1.67, 1.37 } },
        RightLeg = { at = { 0.39, -2.21, -0.41 }, size = { 0.52, 1.78, 1.02 } },
        LeftLeg = { at = { -0.39, -2.21, 0.27 }, size = { 0.52, 1.78, 0.74 } },
    },
    decor = {
        { name = "Weapon", limb = "RightArm", at = { 1.14, 0.14, -1.96 }, size = { 0.14, 0.24, 1.56 }, color = TRIM, material = "Metal" },
        { name = "WeaponGlow", limb = "RightArm", at = { 1.14, 0.11, -3.04 }, size = { 0.32, 0.38, 1.02 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "SecondWeapon", limb = "LeftArm", at = { -1.14, 0.14, -1.96 }, size = { 0.14, 0.24, 1.56 }, color = TRIM, material = "Metal" },
        { name = "SecondGlow", limb = "LeftArm", at = { -1.14, 0.11, -3.04 }, size = { 0.32, 0.38, 1.02 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "Vanes", limb = "Torso", at = { 0, -0.12, 1.11 }, size = { 1.71, 2.44, 1.06 }, color = TRIM, material = "Metal" },
    },
    color = STONE, chestColor = { 164, 91, 255 }, material = "Slate",
    tellColor = { 130, 70, 255 }, tellCore = { 228, 214, 255 },
}

-- Its shield is a stone out of an arch.
local keystoneGuard = {
    height = 3.5, root = { 2.5, 2.8, 1.7 }, hip = -1.22, shoulder = { 1.26, 1.85 }, armLength = 2.14, legLength = 2.28, legOffset = 0.6,
    agentRadius = 2.5,
    limbs = {
        Torso = { at = { 0, 0.12, 0 }, size = { 2.96, 4.39, 1.68 } },
        Head = { at = { 0, 2.9, -0.06 }, size = { 1.36, 1.09, 1.11 } },
        Chest = { at = { 0, 0.8, -0.84 }, size = { 0.98, 0.22, 0.2 } },
        RightArm = { at = { 1.2, 0.9, -0.46 }, size = { 1.42, 2.14, 1.57 } },
        LeftArm = { at = { -1.2, 0.9, -0.46 }, size = { 1.42, 2.14, 1.57 } },
        RightLeg = { at = { 0.6, -2.36, -0.17 }, size = { 0.71, 2.28, 1.06 } },
        LeftLeg = { at = { -0.6, -2.36, -0.17 }, size = { 0.71, 2.28, 1.06 } },
    },
    decor = {
        { name = "Weapon", limb = "RightArm", at = { 1.58, 0.78, -0.98 }, size = { 0.56, 2.69, 0.63 }, color = TRIM, material = "Metal" },
        { name = "WeaponGlow", limb = "RightArm", at = { 1.58, 2.48, -0.98 }, size = { 0.56, 0.88, 0.56 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "Shield", limb = "LeftArm", at = { -1.72, 0.31, -1.17 }, size = { 2.76, 3.54, 0.54 }, color = TRIM, material = "Metal" },
        { name = "ShieldGlow", limb = "LeftArm", at = { -1.72, 0.32, -1.38 }, size = { 0.34, 1.88, 0.18 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
    },
    color = STONE, chestColor = { 164, 91, 255 }, material = "Slate",
    tellColor = { 255, 60, 0 }, tellCore = { 255, 222, 212 },
}

-- Two slabs on its back, and light between them.
local mortarBinder = {
    height = 3.1, root = { 1.6, 2.5, 1.1 }, hip = -1.43, shoulder = { 1.02, 1.65 }, armLength = 1.8, legLength = 1.67, legOffset = 0.33,
    agentRadius = 2,
    limbs = {
        Torso = { at = { 0, -0.27, 0.06 }, size = { 1.88, 4.49, 1.25 } },
        Head = { at = { 0, 2.52, 0.08 }, size = { 1.4, 1.12, 1.29 } },
        Chest = { at = { 0, 0.6, -0.56 }, size = { 0.75, 0.75, 0.16 } },
        RightArm = { at = { 0.96, 1.56, -0.29 }, size = { 1.31, 1.17, 1.2 } },
        LeftArm = { at = { -0.96, 1.56, -0.29 }, size = { 1.3, 1.17, 1.2 } },
        RightLeg = { at = { 0.33, -2.27, -0.14 }, size = { 0.37, 1.67, 0.67 } },
        LeftLeg = { at = { -0.33, -2.27, -0.14 }, size = { 0.37, 1.67, 0.67 } },
    },
    decor = {
        { name = "WeaponGlow", limb = "Torso", at = { 1.06, 3.54, 0.89 }, size = { 0.4, 0.96, 0.4 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "SecondGlow", limb = "Torso", at = { -1.06, 3.54, 0.89 }, size = { 0.4, 0.96, 0.4 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "Slabs", limb = "Torso", at = { 0, 1.22, 0.89 }, size = { 3.02, 3.94, 0.38 }, color = TRIM, material = "Metal" },
    },
    color = STONE, chestColor = { 164, 91, 255 }, material = "Slate",
    tellColor = { 90, 235, 90 }, tellCore = { 222, 255, 222 },
}

-- Bent under a cairn, with a spade as long as itself.
local riftTiller = {
    height = 3.1, root = { 2.4, 2.5, 1.7 }, hip = -0.96, shoulder = { 1.32, 1.73 }, armLength = 2.43, legLength = 2.14, legOffset = 0.6,
    agentRadius = 2.5,
    limbs = {
        Torso = { at = { 0, 0.71, -0.2 }, size = { 2.88, 3.47, 2.08 } },
        Head = { at = { 0, 2.61, -0.66 }, size = { 1.12, 1.02, 1.11 } },
        Chest = { at = { -0.24, 1.04, -1.18 }, size = { 0.59, 0.96, 0.47 } },
        RightArm = { at = { 1.26, 0.63, -0.74 }, size = { 1.44, 2.43, 1.48 } },
        LeftArm = { at = { -1.26, 0.58, -0.69 }, size = { 1.44, 2.52, 1.4 } },
        RightLeg = { at = { 0.6, -2.03, -0.28 }, size = { 0.78, 2.14, 1.19 } },
        LeftLeg = { at = { -0.6, -2.03, 0.06 }, size = { 0.78, 2.14, 1 } },
    },
    decor = {
        { name = "Weapon", limb = "RightArm", at = { 1.58, -0.55, -2.24 }, size = { 1.28, 1.34, 3.67 }, color = TRIM, material = "Metal" },
        { name = "WeaponGlow", limb = "RightArm", at = { 1.58, -0.88, -4.41 }, size = { 0.72, 0.72, 0.9 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "Cairn", limb = "Torso", at = { 0, 2.39, 0.94 }, size = { 2.41, 2.94, 0.68 }, color = TRIM, material = "Metal" },
    },
    color = STONE, chestColor = { 164, 91, 255 }, material = "Slate",
    tellColor = { 255, 50, 220 }, tellCore = { 255, 214, 248 },
}

-- The elite of the Shattered Realm: three arches behind it and a rule that measures you.
local surveyorArchon = {
    height = 4, root = { 3, 3.2, 2 }, hip = -1.34, shoulder = { 1.44, 2.42 }, armLength = 2.27, legLength = 2.66, legOffset = 0.7,
    agentRadius = 2.5,
    limbs = {
        Torso = { at = { 0, 0.1, -0.02 }, size = { 3.97, 6.52, 2.21 } },
        Head = { at = { -0.01, 3.43, -0.07 }, size = { 1.53, 1.1, 1.49 } },
        Chest = { at = { 0, 1.08, -0.8 }, size = { 0.28, 1.24, 0.18 } },
        RightArm = { at = { 1.38, 1.4, -0.44 }, size = { 1.6, 2.27, 1.54 } },
        LeftArm = { at = { -1.39, 1.6, -0.41 }, size = { 1.57, 1.88, 1.5 } },
        RightLeg = { at = { 0.7, -2.67, -0.31 }, size = { 0.6, 2.66, 1.11 } },
        LeftLeg = { at = { -0.7, -2.67, 0.08 }, size = { 0.6, 2.66, 0.92 } },
    },
    decor = {
        { name = "Weapon", limb = "RightArm", at = { 1.84, 0.79, -1.19 }, size = { 0.23, 8.1, 0.97 }, color = TRIM, material = "Metal" },
        { name = "WeaponGlow", limb = "RightArm", at = { 1.84, 4.95, -1.62 }, size = { 0.48, 1.56, 0.74 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "SecondGlow", limb = "Torso", at = { 0, 5.14, 1.11 }, size = { 0.4, 0.76, 0.4 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "Fins", limb = "Torso", at = { 0, 2.33, 1.11 }, size = { 3.24, 5.21, 0.56 }, color = TRIM, material = "Metal" },
        { name = "LeftFinGlow", limb = "Torso", at = { -1.36, 3.92, 1.11 }, size = { 0.43, 0.82, 0.4 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "RightFinGlow", limb = "Torso", at = { 1.36, 3.92, 1.11 }, size = { 0.43, 0.82, 0.4 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
    },
    color = STONE, chestColor = { 164, 91, 255 }, material = "Slate",
    tellColor = { 0, 225, 200 }, tellCore = { 205, 255, 248 },
}

return table.freeze({
    SeamCutter = seamCutter, PlumblineCaster = plumblineCaster, ShardStrider = shardStrider,
    KeystoneGuard = keystoneGuard, MortarBinder = mortarBinder, RiftTiller = riftTiller,
    SurveyorArchon = surveyorArchon,
})
