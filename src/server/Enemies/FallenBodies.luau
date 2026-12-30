--!strict
-- Bodies of the enemies of Floors 76 to 100. BodyPlans explains the fields. Every place and size is measured from Gemini's
-- built models (ART-07 V2 group 5, 436c4dc), whose left is our right because they are turned to face -Z.
-- The models are not uploaded, so nobody wears them yet.
local STONE, TRIM, GLOW_AT_REST = { 66, 74, 96 }, { 188, 176, 150 }, { 58, 54, 66 }

-- A knight with half a mantle and a sword that burns along its edge.
local oathbreakerKnight = {
    height = 3.6, root = { 2, 2.9, 1.3 }, hip = -1.44, shoulder = { 1.15, 2.11 }, armLength = 2.3, legLength = 2.16, legOffset = 0.53,
    agentRadius = 2,
    limbs = {
        Torso = { at = { 0, -0.1, -0.2 }, size = { 2.32, 4.26, 1.62 } },
        Head = { at = { 0, 2.8, 0.11 }, size = { 0.88, 1.68, 1.7 } },
        Chest = { at = { 0, 0.5, -0.78 }, size = { 0.63, 1.04, 0.32 } },
        RightArm = { at = { 1.09, 1.08, -0.61 }, size = { 1.43, 2.3, 1.7 } },
        LeftArm = { at = { -1.09, 1.16, -0.49 }, size = { 1.41, 2.15, 1.5 } },
        RightLeg = { at = { 0.53, -2.52, -0.36 }, size = { 0.58, 2.16, 1.12 } },
        LeftLeg = { at = { -0.53, -2.52, 0.13 }, size = { 0.58, 2.16, 0.87 } },
    },
    decor = {
        { name = "Weapon", limb = "RightArm", at = { 1.34, 0.24, -2.79 }, size = { 0.92, 0.81, 3.28 }, color = TRIM, material = "Metal" },
        { name = "WeaponGlow", limb = "RightArm", at = { 1.34, 0.24, -3.13 }, size = { 0.44, 0.44, 3.02 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "Mantle", limb = "Torso", at = { 0.15, -0.16, 0.78 }, size = { 1.88, 3.32, 1.28 }, color = TRIM, material = "Metal" },
    },
    color = STONE, chestColor = { 184, 212, 255 }, material = "Slate",
    tellColor = { 255, 50, 50 }, tellCore = { 255, 218, 218 },
}

-- It carries the arch it speaks under.
local decreeHerald = {
    height = 3.5, root = { 2.1, 2.8, 1.5 }, hip = -1.77, shoulder = { 0.88, 1.13 }, armLength = 1.8, legLength = 1.73, legOffset = 0.36,
    agentRadius = 2,
    limbs = {
        Torso = { at = { 0, -0.27, 0.04 }, size = { 2.51, 5.09, 1.52 } },
        Head = { at = { 0, 2.59, 0.02 }, size = { 1.4, 1.86, 1.01 } },
        Chest = { at = { 0, 0.38, -0.52 }, size = { 0.62, 0.62, 0.14 } },
        RightArm = { at = { 0.82, 0.9, -0.53 }, size = { 1.05, 1.46, 1.52 } },
        LeftArm = { at = { -0.82, 1.18, -0.45 }, size = { 1.01, 0.93, 1.38 } },
        RightLeg = { at = { 0.36, -2.63, -0.15 }, size = { 0.39, 1.73, 0.7 } },
        LeftLeg = { at = { -0.36, -2.63, -0.15 }, size = { 0.39, 1.73, 0.7 } },
    },
    decor = {
        { name = "Weapon", limb = "RightArm", at = { 1.08, 0.05, -0.94 }, size = { 0.19, 5.26, 0.88 }, color = TRIM, material = "Metal" },
        { name = "WeaponGlow", limb = "RightArm", at = { 1.08, 3.1, -0.94 }, size = { 0.44, 0.96, 0.44 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "Arch", limb = "Torso", at = { 0, 1.47, 0.92 }, size = { 2.63, 3.37, 0.22 }, color = TRIM, material = "Metal" },
        { name = "LeftArchGlow", limb = "Torso", at = { -1.26, 2.3, 0.92 }, size = { 0.56, 0.9, 0.32 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "RightArchGlow", limb = "Torso", at = { 1.26, 2.3, 0.92 }, size = { 0.56, 0.9, 0.32 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
    },
    color = STONE, chestColor = { 184, 212, 255 }, material = "Slate",
    tellColor = { 60, 160, 255 }, tellCore = { 214, 236, 255 },
}

-- A hood, a cloak, two daggers.
local crownlessScout = {
    height = 2.8, root = { 1.7, 2.2, 1.1 }, hip = -1.02, shoulder = { 0.85, 1.69 }, armLength = 1.8, legLength = 1.78, legOffset = 0.39,
    agentRadius = 2,
    limbs = {
        Torso = { at = { -0.03, 0.46, -0.21 }, size = { 1.98, 3.16, 1.66 } },
        Head = { at = { 0, 2.35, -0.5 }, size = { 2.04, 0.94, 2.02 } },
        Chest = { at = { 0, 0.8, -0.78 }, size = { 0.16, 0.89, 0.43 } },
        RightArm = { at = { 0.79, 0.98, -0.79 }, size = { 1.11, 1.66, 1.37 } },
        LeftArm = { at = { -0.79, 0.98, -0.79 }, size = { 1.11, 1.66, 1.37 } },
        RightLeg = { at = { 0.39, -1.91, -0.38 }, size = { 0.52, 1.78, 0.98 } },
        LeftLeg = { at = { -0.39, -1.91, 0.24 }, size = { 0.52, 1.78, 0.72 } },
    },
    decor = {
        { name = "Weapon", limb = "RightArm", at = { 1.14, 0.42, -1.24 }, size = { 0.5, 0.5, 0.44 }, color = TRIM, material = "Metal" },
        { name = "WeaponGlow", limb = "RightArm", at = { 1.14, 0.31, -2.05 }, size = { 0.32, 0.53, 1.27 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "SecondWeapon", limb = "LeftArm", at = { -1.14, 0.42, -1.24 }, size = { 0.5, 0.5, 0.44 }, color = TRIM, material = "Metal" },
        { name = "SecondGlow", limb = "LeftArm", at = { -1.14, 0.31, -2.05 }, size = { 0.32, 0.53, 1.27 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "Cloak", limb = "Torso", at = { 0, -0.45, 1.31 }, size = { 1.87, 3.03, 1.4 }, color = TRIM, material = "Metal" },
    },
    color = STONE, chestColor = { 184, 212, 255 }, material = "Slate",
    tellColor = { 140, 60, 255 }, tellCore = { 230, 212, 255 },
}

-- The royal shield, and a halberd to keep you away from it.
local throneWarden = {
    height = 3.8, root = { 2.9, 3, 1.9 }, hip = -1.5, shoulder = { 1.27, 1.57 }, armLength = 2.14, legLength = 2.3, legOffset = 0.6,
    agentRadius = 2.5,
    limbs = {
        Torso = { at = { 0, 0.07, 0 }, size = { 3.37, 4.92, 1.68 } },
        Head = { at = { 0, 2.93, -0.11 }, size = { 1.88, 1.8, 1.04 } },
        Chest = { at = { 0, 0.52, -0.84 }, size = { 0.98, 0.22, 0.2 } },
        RightArm = { at = { 1.21, 0.62, -0.46 }, size = { 1.44, 2.14, 1.57 } },
        LeftArm = { at = { -1.21, 0.62, -0.46 }, size = { 1.44, 2.14, 1.57 } },
        RightLeg = { at = { 0.6, -2.65, -0.17 }, size = { 0.71, 2.3, 1.06 } },
        LeftLeg = { at = { -0.6, -2.65, -0.17 }, size = { 0.71, 2.3, 1.06 } },
    },
    decor = {
        { name = "Weapon", limb = "RightArm", at = { 1.6, 0.25, -1.28 }, size = { 0.23, 6.25, 1.09 }, color = TRIM, material = "Metal" },
        { name = "WeaponGlow", limb = "RightArm", at = { 1.6, 3.46, -1.14 }, size = { 0.48, 1.12, 0.48 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "Shield", limb = "LeftArm", at = { -1.74, -0.01, -1.16 }, size = { 2.84, 3.54, 0.42 }, color = TRIM, material = "Metal" },
        { name = "ShieldGlow", limb = "LeftArm", at = { -1.74, 0.12, -1.36 }, size = { 0.34, 1.98, 0.18 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
    },
    color = STONE, chestColor = { 184, 212, 255 }, material = "Slate",
    tellColor = { 0, 215, 190 }, tellCore = { 205, 255, 248 },
}

-- Two pennants of a house that is gone.
local bannerSquire = {
    height = 3.3, root = { 1.8, 2.6, 1.2 }, hip = -1.63, shoulder = { 0.91, 1.47 }, armLength = 2.15, legLength = 1.67, legOffset = 0.39,
    agentRadius = 2,
    limbs = {
        Torso = { at = { 0, -0.18, 0 }, size = { 2.16, 3.85, 1.48 } },
        Head = { at = { 0, 2.47, 0.37 }, size = { 0.84, 1.47, 1.71 } },
        Chest = { at = { 0, 0.4, -0.52 }, size = { 0.79, 0.79, 0.18 } },
        RightArm = { at = { 0.85, 0.52, -0.41 }, size = { 1.18, 2.15, 1.41 } },
        LeftArm = { at = { -1.12, 0.7, -0.22 }, size = { 1.64, 1.88, 1.04 } },
        RightLeg = { at = { 0.39, -2.46, -0.13 }, size = { 0.43, 1.67, 0.7 } },
        LeftLeg = { at = { -0.39, -2.46, -0.13 }, size = { 0.43, 1.67, 0.7 } },
    },
    decor = {
        { name = "WeaponGlow", limb = "Torso", at = { 2.11, 2.61, 0.92 }, size = { 0.58, 0.58, 0.38 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "SecondGlow", limb = "Torso", at = { -2.11, 2.61, 0.92 }, size = { 0.58, 0.58, 0.38 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "Banners", limb = "Torso", at = { -0.01, 1.08, 1.11 }, size = { 4.7, 2.86, 0.69 }, color = TRIM, material = "Metal" },
    },
    color = STONE, chestColor = { 184, 212, 255 }, material = "Slate",
    tellColor = { 90, 235, 90 }, tellCore = { 222, 255, 222 },
}

-- Everything about it is robe, except the censer on its chain.
local censerSeneschal = {
    height = 3.4, root = { 1.9, 2.7, 1.3 }, hip = -1.42, shoulder = { 1.06, 1.9 }, armLength = 1.86, legLength = 1.98, legOffset = 0.48,
    agentRadius = 2,
    limbs = {
        Torso = { at = { 0, -0.09, -0.07 }, size = { 2.18, 4.49, 1.91 } },
        Head = { at = { 0, 2.74, -0.24 }, size = { 1.31, 1.16, 1.25 } },
        Chest = { at = { 0, 0.6, -0.68 }, size = { 0.67, 0.67, 0.15 } },
        RightArm = { at = { 1, 1.09, -0.43 }, size = { 1.18, 1.86, 1.12 } },
        LeftArm = { at = { -1, 1.4, -0.42 }, size = { 1.14, 1.25, 1.12 } },
        RightLeg = { at = { 0.48, -2.41, -0.16 }, size = { 0.49, 1.98, 0.84 } },
        LeftLeg = { at = { -0.48, -2.41, -0.16 }, size = { 0.49, 1.98, 0.84 } },
    },
    decor = {
        { name = "Weapon", limb = "RightArm", at = { 1.34, -1.34, -0.52 }, size = { 1.24, 1.04, 1.24 }, color = TRIM, material = "Metal" },
        { name = "WeaponGlow", limb = "RightArm", at = { 1.34, -1.22, -0.52 }, size = { 1.56, 0.28, 1.48 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "Chain", limb = "RightArm", at = { 1.34, -0.19, -0.58 }, size = { 0.28, 1.55, 0.36 }, color = TRIM, material = "Metal" },
    },
    color = STONE, chestColor = { 184, 212, 255 }, material = "Slate",
    tellColor = { 255, 60, 200 }, tellCore = { 255, 216, 244 },
}

-- The elite of the Fallen Kingdom: the fins of a crown behind it, and nobody inside.
local regentHollow = {
    height = 4.3, root = { 3, 3.4, 2 }, hip = -1.6, shoulder = { 1.44, 2.18 }, armLength = 2.29, legLength = 2.7, legOffset = 0.7,
    agentRadius = 2.5,
    limbs = {
        Torso = { at = { 0, -0.15, -0.02 }, size = { 4.01, 6.58, 2.21 } },
        Head = { at = { 0, 3.49, -0.05 }, size = { 1.79, 1.71, 1.02 } },
        Chest = { at = { 0, 0.84, -0.8 }, size = { 0.28, 1.24, 0.18 } },
        RightArm = { at = { 1.38, 1.15, -0.44 }, size = { 1.6, 2.29, 1.54 } },
        LeftArm = { at = { -1.39, 1.35, -0.41 }, size = { 1.58, 1.9, 1.5 } },
        RightLeg = { at = { 0.7, -2.95, -0.31 }, size = { 0.6, 2.7, 1.11 } },
        LeftLeg = { at = { -0.7, -2.95, 0.08 }, size = { 0.6, 2.7, 0.92 } },
    },
    decor = {
        { name = "Weapon", limb = "RightArm", at = { 1.84, 0.38, -3.11 }, size = { 0.86, 0.52, 3.74 }, color = TRIM, material = "Metal" },
        { name = "WeaponGlow", limb = "RightArm", at = { 1.84, 0.38, -3.38 }, size = { 0.52, 0.52, 3.72 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "SecondGlow", limb = "Torso", at = { 0, 4.92, 1.11 }, size = { 0.4, 0.76, 0.4 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "Fins", limb = "Torso", at = { 0, 2.1, 1.11 }, size = { 3.28, 5.23, 0.56 }, color = TRIM, material = "Metal" },
        { name = "LeftFinGlow", limb = "Torso", at = { -1.39, 3.7, 1.11 }, size = { 0.44, 0.82, 0.4 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "RightFinGlow", limb = "Torso", at = { 1.39, 3.7, 1.11 }, size = { 0.44, 0.82, 0.4 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
    },
    color = STONE, chestColor = { 184, 212, 255 }, material = "Slate",
    tellColor = { 225, 235, 255 }, tellCore = { 255, 255, 255 },
}

return table.freeze({
    OathbreakerKnight = oathbreakerKnight, DecreeHerald = decreeHerald, CrownlessScout = crownlessScout,
    ThroneWarden = throneWarden, BannerSquire = bannerSquire, CenserSeneschal = censerSeneschal,
    RegentHollow = regentHollow,
})
