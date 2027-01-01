--!strict
-- Bodies of the first enemies of Floors 6 to 25. BodyPlans explains the fields. Every place and size is measured from
-- Gemini's built models (ART-07 V2, 75d60c8, 50b22a2, c36bf74 and a0a61b7), whose left is our right because they are turned to face -Z.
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
    tellColor = { 255, 120, 90 }, tellCore = { 255, 238, 240 },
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

local cleaver = {
    height = 3.2, root = { 2.4, 2.8, 1.6 }, hip = -1.12, shoulder = { 1.37, 1.6 }, armLength = 2.8, legLength = 2.08, legOffset = 0.64,
    agentRadius = 2.5,
    limbs = {
        Torso = { at = { 0, -0.14, -0.1 }, size = { 2.48, 3.93, 2.21 } },
        Head = { at = { 0, 2, -0.68 }, size = { 1.05, 1.28, 1.14 } },
        Chest = { at = { 0.24, 0.32, -0.96 }, size = { 0.55, 0.97, 0.38 } },
        RightArm = { at = { 1.4, 0.37, -0.46 }, size = { 1.3, 2.33, 1.41 } },
        LeftArm = { at = { -1.34, -0.13, -0.55 }, size = { 1.07, 3.08, 1.48 } },
        RightLeg = { at = { 0.64, -2.16, 0.08 }, size = { 0.81, 2.08, 0.97 } },
        LeftLeg = { at = { -0.64, -2.15, -0.24 }, size = { 0.81, 2.1, 1.13 } },
    },
    decor = {
        { name = "Weapon", limb = "RightArm", at = { 1.46, -0.78, -2.26 }, size = { 0.36, 2.36, 3.32 }, color = IRON, material = "CorrodedMetal" },
        { name = "WeaponGlow", limb = "RightArm", at = { 1.5, -1.56, -2.84 }, size = { 0.24, 1.04, 2.28 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
    },
    color = { 62, 56, 58 }, chestColor = { 226, 60, 30 }, material = "Fabric",
    tellColor = { 165, 0, 125 }, tellCore = { 255, 190, 238 },
}

-- Its bowls hang on the yoke, so they swing when it turns or bows.
local acolyte = {
    height = 3.45, root = { 2, 2.4, 1.2 }, hip = -1.98, shoulder = { 1.19, 1.45 }, armLength = 1.4, legLength = 1.47, legOffset = 0.43,
    agentRadius = 2.5,
    limbs = {
        Torso = { at = { -0.11, -0.57, 0.06 }, size = { 2.12, 4.64, 1.72 } },
        Head = { at = { 0, 2.57, -0.2 }, size = { 1.34, 1.89, 1 } },
        Chest = { at = { -0.01, 0.57, -0.53 }, size = { 0.53, 0.56, 0.37 } },
        RightArm = { at = { 1.19, 0.76, -0.28 }, size = { 1.21, 1.39, 0.91 } },
        LeftArm = { at = { -1.19, 0.76, -0.27 }, size = { 1.21, 1.39, 0.92 } },
        RightLeg = { at = { 0.43, -2.72, -0.18 }, size = { 0.4, 1.47, 0.76 } },
        LeftLeg = { at = { -0.43, -2.72, -0.18 }, size = { 0.4, 1.47, 0.76 } },
    },
    decor = {
        { name = "Yoke", limb = "Torso", at = { 0, 1.54, 0.45 }, size = { 4.98, 2.18, 0.81 }, color = HORN, material = "Wood" },
        { name = "Weapon", limb = "Torso", at = { 2.02, 0.81, 0.05 }, size = { 1.45, 2.57, 1.45 }, color = IRON, material = "Metal" },
        { name = "WeaponGlow", limb = "Torso", at = { 2.02, 1.1, -0.02 }, size = { 0.96, 1.18, 0.96 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "SecondWeapon", limb = "Torso", at = { -2.02, 0.81, 0.05 }, size = { 1.45, 2.57, 1.45 }, color = IRON, material = "Metal" },
        { name = "SecondGlow", limb = "Torso", at = { -2.02, 1.1, -0.02 }, size = { 0.96, 1.18, 0.96 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
    },
    color = { 60, 54, 72 }, chestColor = { 120, 90, 230 }, material = "Fabric",
    tellColor = { 30, 70, 255 }, tellCore = { 190, 215, 255 },
}

local bulwark = {
    height = 3.6, root = { 3, 3, 2 }, hip = -1.47, shoulder = { 1.85, 1.96 }, armLength = 2.7, legLength = 2.13, legOffset = 0.82,
    agentRadius = 3,
    limbs = {
        Torso = { at = { 0, 0.25, 0.03 }, size = { 3.17, 4.8, 2.66 } },
        Head = { at = { 0, 2.7, -0.12 }, size = { 1.48, 1.76, 1.44 } },
        Chest = { at = { -0.02, 0.35, -0.9 }, size = { 0.76, 0.78, 0.43 } },
        RightArm = { at = { 1.85, 0.54, -0.51 }, size = { 1.52, 2.85, 2.38 } },
        LeftArm = { at = { -1.85, 0.72, -0.25 }, size = { 1.52, 2.49, 1.85 } },
        RightLeg = { at = { 0.82, -2.53, -0.12 }, size = { 1.05, 2.13, 1.32 } },
        LeftLeg = { at = { -0.82, -2.53, -0.12 }, size = { 1.05, 2.13, 1.32 } },
    },
    decor = {
        { name = "Shield", limb = "LeftArm", at = { -1.98, 0.07, -1.32 }, size = { 2.9, 6.75, 0.72 }, color = IRON, material = "Metal" },
        { name = "ShieldGlow", limb = "LeftArm", at = { -1.98, -0.73, -1.39 }, size = { 2.92, 4.69, 0.5 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
    },
    color = { 62, 78, 84 }, chestColor = { 60, 150, 210 }, material = "CorrodedMetal",
    tellColor = { 205, 255, 245 }, tellCore = { 244, 255, 252 },
}

local sower = {
    height = 3, root = { 2.2, 2.6, 1.6 }, hip = -1, shoulder = { 1.25, 1.55 }, armLength = 2.1, legLength = 2, legOffset = 0.56,
    agentRadius = 2.5,
    limbs = {
        Torso = { at = { 0, 0.56, 0.5 }, size = { 2.12, 4.8, 2.6 } },
        Head = { at = { 0, 2.27, -0.26 }, size = { 1.56, 1.45, 1.71 } },
        Chest = { at = { -0.02, 0.25, -0.65 }, size = { 0.61, 0.54, 0.41 } },
        RightArm = { at = { 1.27, 0.63, -0.37 }, size = { 1.02, 1.91, 1.57 } },
        LeftArm = { at = { -1.24, 0.32, -0.77 }, size = { 0.89, 2.41, 2.29 } },
        RightLeg = { at = { 0.56, -2, -0.31 }, size = { 0.59, 2.01, 1.04 } },
        LeftLeg = { at = { -0.57, -2, 0.14 }, size = { 0.61, 1.99, 0.86 } },
    },
    decor = {
        { name = "Weapon", limb = "RightArm", at = { 1.46, -0.39, -2.46 }, size = { 1.69, 1.25, 4.12 }, color = IRON, material = "Metal" },
        { name = "WeaponGlow", limb = "RightArm", at = { 1.4, -0.39, -3.67 }, size = { 1.28, 0.66, 1.87 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
    },
    color = { 74, 64, 54 }, chestColor = { 240, 90, 30 }, material = "Fabric",
    tellColor = { 80, 225, 40 }, tellCore = { 215, 255, 200 },
}

-- Its fists are furnaces, one on each arm.
local reaver = {
    height = 3.5, root = { 3, 3, 2 }, hip = -1.36, shoulder = { 1.8, 1.65 }, armLength = 3, legLength = 2.14, legOffset = 0.76,
    agentRadius = 3,
    limbs = {
        Torso = { at = { 0, 0.71, 0.17 }, size = { 3.11, 5.6, 2.58 } },
        Head = { at = { 0, 2.33, -0.25 }, size = { 1.78, 1.29, 1.18 } },
        Chest = { at = { 0, 0.48, -0.92 }, size = { 0.98, 0.22, 0.22 } },
        RightArm = { at = { 1.86, 0.23, -0.59 }, size = { 1.52, 3.07, 2.46 } },
        LeftArm = { at = { -1.86, 0.23, -0.59 }, size = { 1.52, 3.07, 2.46 } },
        RightLeg = { at = { 0.76, -2.43, -0.27 }, size = { 0.94, 2.14, 1.16 } },
        LeftLeg = { at = { -0.76, -2.43, 0 }, size = { 0.94, 2.13, 1.06 } },
    },
    decor = {
        { name = "WeaponGlow", limb = "RightArm", at = { 1.89, -0.77, -1.49 }, size = { 0.99, 0.98, 0.54 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "SecondGlow", limb = "LeftArm", at = { -1.95, -0.77, -1.49 }, size = { 0.99, 0.98, 0.54 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
    },
    color = { 78, 62, 56 }, chestColor = { 236, 70, 24 }, material = "CorrodedMetal",
    tellColor = { 125, 30, 0 }, tellCore = { 255, 185, 165 },
}

-- The wings hang on the arms, so a spread arm is a spread wing.
local moth = {
    height = 3, root = { 1.8, 2.4, 1.2 }, hip = -1.33, shoulder = { 0.9, 1.1 }, armLength = 1.5, legLength = 1.67, legOffset = 0.28,
    agentRadius = 2,
    limbs = {
        Torso = { at = { 0, -0.45, 0.06 }, size = { 1.67, 3.26, 1.39 } },
        Head = { at = { 0, 2.12, -0.08 }, size = { 2.38, 1.72, 0.76 } },
        Chest = { at = { 0, 0.42, -0.48 }, size = { 0.14, 0.62, 0.14 } },
        RightArm = { at = { 0.97, 0.45, -0.35 }, size = { 0.65, 1.55, 1.01 } },
        LeftArm = { at = { -0.97, 0.45, -0.35 }, size = { 0.65, 1.55, 1.01 } },
        RightLeg = { at = { 0.28, -2.16, -0.12 }, size = { 0.31, 1.67, 0.5 } },
        LeftLeg = { at = { -0.28, -2.16, -0.12 }, size = { 0.31, 1.67, 0.5 } },
    },
    decor = {
        { name = "RightWing", limb = "RightArm", at = { 1.75, 0.06, 0.92 }, size = { 2.49, 3.18, 0.44 }, color = { 74, 62, 92 }, material = "Fabric" },
        { name = "WeaponGlow", limb = "RightArm", at = { 1.75, 0.34, 0.82 }, size = { 1.25, 2, 0.15 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "LeftWing", limb = "LeftArm", at = { -1.76, 0.06, 0.9 }, size = { 2.48, 3.18, 0.44 }, color = { 74, 62, 92 }, material = "Fabric" },
        { name = "SecondGlow", limb = "LeftArm", at = { -1.75, 0.34, 0.82 }, size = { 1.25, 2, 0.15 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
    },
    color = { 58, 50, 72 }, chestColor = { 150, 90, 240 }, material = "Fabric",
    tellColor = { 185, 115, 185 }, tellCore = { 250, 215, 250 },
}

local phalanx = {
    height = 3.65, root = { 2.4, 2.8, 1.6 }, hip = -1.34, shoulder = { 1.55, 2 }, armLength = 2.2, legLength = 2.31, legOffset = 0.62,
    agentRadius = 2.5,
    limbs = {
        Torso = { at = { 0, -0.07, -0.01 }, size = { 2.28, 4.37, 1.88 } },
        Head = { at = { 0, 2.88, -0.11 }, size = { 1.06, 1.5, 1.11 } },
        Chest = { at = { 0, 0.81, -0.72 }, size = { 0.86, 0.2, 0.18 } },
        RightArm = { at = { 1.59, 0.99, -0.24 }, size = { 1.18, 2.25, 1.48 } },
        LeftArm = { at = { -1.59, 0.99, -0.24 }, size = { 1.18, 2.25, 1.48 } },
        RightLeg = { at = { 0.62, -2.5, -0.3 }, size = { 0.68, 2.31, 1.1 } },
        LeftLeg = { at = { -0.62, -2.5, 0.04 }, size = { 0.68, 2.31, 0.91 } },
    },
    decor = {
        { name = "Shield", limb = "LeftArm", at = { -2.18, 0.01, -0.82 }, size = { 0.72, 2.47, 1.67 }, color = IRON, material = "Metal" },
        { name = "SecondShield", limb = "RightArm", at = { 2.18, 0.01, -0.82 }, size = { 0.72, 2.47, 1.67 }, color = IRON, material = "Metal" },
        { name = "Weapon", limb = "RightArm", at = { 1.62, 0.03, -1.02 }, size = { 0.67, 1.12, 4.52 }, color = IRON, material = "Metal" },
        { name = "WeaponGlow", limb = "RightArm", at = { 1.64, 0.03, -3.93 }, size = { 0.43, 1.1, 1.42 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
    },
    color = { 66, 60, 78 }, chestColor = { 120, 90, 230 }, material = "CorrodedMetal",
    tellColor = { 60, 0, 190 }, tellCore = { 215, 200, 255 },
}

local scribe = {
    height = 3.55, root = { 1.8, 2.4, 1.2 }, hip = -1.98, shoulder = { 1, 1.05 }, armLength = 1.6, legLength = 1.57, legOffset = 0.36,
    agentRadius = 2.5,
    limbs = {
        Torso = { at = { 0, -0.77, 0 }, size = { 1.76, 4.51, 1.55 } },
        Head = { at = { 0, 2.19, -0.14 }, size = { 0.98, 1.45, 0.98 } },
        Chest = { at = { 0, 0.47, -0.56 }, size = { 0.16, 0.68, 0.16 } },
        RightArm = { at = { 1.1, 0.32, -1.01 }, size = { 0.69, 1.61, 2.44 } },
        LeftArm = { at = { -1.06, 0.38, -0.5 }, size = { 0.81, 1.46, 1.42 } },
        RightLeg = { at = { 0.36, -2.76, -0.17 }, size = { 0.35, 1.57, 0.69 } },
        LeftLeg = { at = { -0.36, -2.76, -0.17 }, size = { 0.35, 1.57, 0.69 } },
    },
    decor = {
        { name = "Tablet", limb = "Torso", at = { 0, 0.69, 0.84 }, size = { 2.58, 5.75, 0.41 }, color = IRON, material = "Slate" },
        { name = "WeaponGlow", limb = "RightArm", at = { 1.21, 0.95, -2.39 }, size = { 0.25, 0.66, 0.79 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
    },
    color = { 58, 68, 78 }, chestColor = { 60, 150, 210 }, material = "Fabric",
    tellColor = { 60, 255, 255 }, tellCore = { 215, 255, 255 },
}

-- The censer hangs on its chain from the right hand and swings with the wrist.
local censer = {
    height = 3.45, root = { 2.2, 2.8, 1.6 }, hip = -1.54, shoulder = { 1.3, 1.75 }, armLength = 2.2, legLength = 1.91, legOffset = 0.49,
    agentRadius = 2.5,
    limbs = {
        Torso = { at = { 0, -0.37, -0.06 }, size = { 1.96, 4.92, 1.83 } },
        Head = { at = { 0, 2.8, -0.08 }, size = { 1.63, 1.39, 1.55 } },
        Chest = { at = { 0, 1.21, -0.58 }, size = { 0.63, 0.63, 0.15 } },
        RightArm = { at = { 1.35, 1.11, -0.24 }, size = { 0.65, 1.54, 0.99 } },
        LeftArm = { at = { -1.33, 0.28, -0.28 }, size = { 0.63, 3.19, 1.08 } },
        RightLeg = { at = { 0.49, -2.49, -0.18 }, size = { 0.47, 1.91, 0.83 } },
        LeftLeg = { at = { -0.49, -2.49, -0.18 }, size = { 0.47, 1.91, 0.83 } },
    },
    decor = {
        { name = "Weapon", limb = "RightArm", at = { 1.32, -0.31, -0.52 }, size = { 0.28, 1.72, 0.28 }, color = IRON, material = "Metal" },
        { name = "WeaponHead", limb = "RightArm", at = { 1.32, -1.86, -0.52 }, size = { 2.12, 1.7, 2.12 }, color = IRON, material = "CorrodedMetal" },
        { name = "WeaponGlow", limb = "RightArm", at = { 1.32, -1.59, -0.52 }, size = { 1.44, 0.64, 1.44 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
    },
    color = { 62, 70, 64 }, chestColor = { 70, 190, 120 }, material = "Fabric",
    tellColor = { 25, 130, 70 }, tellCore = { 190, 255, 215 },
}

-- A harp stands on its back. Its strings light up.
local mender = {
    height = 3.5, root = { 2, 2.6, 1.4 }, hip = -1.99, shoulder = { 0.95, 1.1 }, armLength = 1.4, legLength = 1.51, legOffset = 0.32,
    agentRadius = 2,
    limbs = {
        Torso = { at = { 0, -0.83, 0.04 }, size = { 2.04, 4.38, 1.69 } },
        Head = { at = { 0, 2.21, -0.1 }, size = { 1.6, 1.58, 0.81 } },
        Chest = { at = { 0, 0.05, -0.5 }, size = { 0.5, 0.5, 0.31 } },
        RightArm = { at = { 1.09, 0.69, -0.35 }, size = { 0.73, 0.97, 1.03 } },
        LeftArm = { at = { -1.09, 0.69, -0.35 }, size = { 0.73, 0.97, 1.03 } },
        RightLeg = { at = { 0.32, -2.75, -0.15 }, size = { 0.33, 1.51, 0.63 } },
        LeftLeg = { at = { -0.32, -2.75, -0.15 }, size = { 0.33, 1.51, 0.63 } },
    },
    decor = {
        { name = "Harp", limb = "Torso", at = { 0, 1.76, 0.83 }, size = { 4.39, 3.53, 0.34 }, color = HORN, material = "Wood" },
        { name = "WeaponGlow", limb = "Torso", at = { 0, 1.88, 0.86 }, size = { 2.2, 2.4, 0.1 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
    },
    color = { 96, 92, 84 }, chestColor = { 150, 230, 160 }, material = "Fabric",
    tellColor = { 135, 240, 140 }, tellCore = { 230, 255, 232 },
}

-- The pipes of a furnace organ rise behind it. The crozier is taller than a person.
local precentor = {
    height = 4.75, root = { 3, 4, 2 }, hip = -2.22, shoulder = { 1.7, 1.7 }, armLength = 3.2, legLength = 2.53, legOffset = 0.7,
    agentRadius = 3,
    limbs = {
        Torso = { at = { 0, -1.05, 0.02 }, size = { 2.88, 5.84, 2.21 } },
        Head = { at = { 0, 2.92, -0.13 }, size = { 1.79, 1.9, 1.1 } },
        Chest = { at = { -0.02, 0.17, -0.76 }, size = { 0.8, 0.92, 0.47 } },
        RightArm = { at = { 1.87, 0.72, -0.23 }, size = { 1.34, 2.37, 1.58 } },
        LeftArm = { at = { -1.87, 0.87, -0.17 }, size = { 1.34, 2.08, 1.47 } },
        RightLeg = { at = { 0.7, -3.485, -0.17 }, size = { 0.6, 2.53, 0.98 } },
        LeftLeg = { at = { -0.7, -3.485, -0.17 }, size = { 0.6, 2.53, 0.98 } },
    },
    decor = {
        { name = "Weapon", limb = "RightArm", at = { 1.84, -0.53, -1.33 }, size = { 0.19, 7.2, 1.23 }, color = HORN, material = "Metal" },
        { name = "WeaponGlow", limb = "RightArm", at = { 1.84, 2.58, -1.42 }, size = { 0.6, 0.58, 0.52 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "Pipes", limb = "Torso", at = { 0, 1.51, 1.08 }, size = { 3.59, 5.03, 0.61 }, color = IRON, material = "CorrodedMetal" },
        { name = "SecondGlow", limb = "Torso", at = { 0, 4.39, 1.1 }, size = { 0.46, 0.8, 0.43 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "RightPipeGlow", limb = "Torso", at = { 1.2, 3.23, 1.1 }, size = { 0.46, 0.8, 0.43 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "LeftPipeGlow", limb = "Torso", at = { -1.2, 3.23, 1.1 }, size = { 0.46, 0.8, 0.43 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
    },
    color = { 70, 56, 54 }, chestColor = { 250, 90, 30 }, material = "CorrodedMetal",
    tellColor = { 0, 60, 140 }, tellCore = { 185, 225, 255 },
}

return table.freeze({
    CinderHound = hound, IroncladFlayer = flayer, AshBellCantor = bell, SootCleaver = cleaver, BrazierAcolyte = acolyte,
    GrateBulwark = bulwark, SlagSower = sower, KilnReaver = reaver, MothVesper = moth, RelicPhalanx = phalanx, CinderScribe = scribe,
    CenserWarden = censer, ChoirMender = mender, FurnacePrecentor = precentor,
})
