--!strict
-- Bodies of the bosses of Floors 25 to 100. BodyPlans explains the fields. Every place and size is measured from Gemini's built
-- models (ART-09 V2, 6bec271), whose left is our right because they are turned to face -Z. Written by a script.
local GLOW_AT_REST = { 58, 54, 66 }

-- A smith in broken shackles. The furnace in his chest burns behind a grate.
local cinderlock = {
    height = 5.7, root = { 3.6, 3.42, 2.16 }, hip = -2.2, shoulder = { 2.46, 2.4 }, armLength = 5.23, legLength = 3.5, legOffset = 1.2,
    agentRadius = 3,
    limbs = {
        Torso = { at = { 0, 1.22, -0.11 }, size = { 5.46, 7.45, 3.27 } },
        Head = { at = { 0, 4.6, -0.35 }, size = { 2.56, 2.2, 2.56 } },
        Chest = { at = { 0, 0.5, -1.46 }, size = { 1.64, 2.5, 0.59 } },
        RightArm = { at = { 2.4, 0.08, -0.39 }, size = { 3.16, 5.23, 2.37 } },
        LeftArm = { at = { -2.42, 0.19, -0.23 }, size = { 3.12, 5.03, 2.05 } },
        RightLeg = { at = { 1.2, -3.95, -0.25 }, size = { 1.4, 3.5, 2.04 } },
        LeftLeg = { at = { -1.2, -3.95, -0.25 }, size = { 1.4, 3.5, 2.04 } },
    },
    decor = {
        { name = "Weapon", limb = "RightArm", at = { 2.85, -3.39, -1.85 }, size = { 3.08, 3.33, 5.64 }, color = { 132, 96, 78 }, material = "Metal" },
        { name = "WeaponGlow", limb = "RightArm", at = { 3.41, -3.55, -4.13 }, size = { 2.28, 1.37, 2.64 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "Shackles", limb = "Torso", at = { 0, 0.54, 0 }, size = { 4.71, 4.3, 4.48 }, color = { 132, 96, 78 }, material = "Metal" },
    },
    color = { 58, 46, 48 }, chestColor = { 255, 96, 40 }, material = "Slate",
    tellColor = { 255, 64, 24 }, tellCore = { 255, 206, 184 },
}

-- A queen of mirror glass under a ring of blades, with a halberd as tall as she is.
local glasscrown = {
    height = 6.2, root = { 3.6, 3.72, 2.16 }, hip = -2.54, shoulder = { 2, 1.99 }, armLength = 3.84, legLength = 3.66, legOffset = 1.03,
    agentRadius = 3,
    limbs = {
        Torso = { at = { 0, 0.91, -0.1 }, size = { 5.99, 7.03, 2.18 } },
        Head = { at = { 0, 4.87, -0.16 }, size = { 3.18, 2.85, 2.24 } },
        Chest = { at = { 0, 0.55, -1.32 }, size = { 1.44, 2.2, 0.62 } },
        RightArm = { at = { 1.94, 0.37, -0.64 }, size = { 2.23, 3.84, 2.17 } },
        LeftArm = { at = { -1.95, 0.59, -0.58 }, size = { 2.2, 3.43, 2.05 } },
        RightLeg = { at = { 1.03, -4.37, -0.27 }, size = { 1.16, 3.66, 1.69 } },
        LeftLeg = { at = { -1.03, -4.37, -0.27 }, size = { 1.16, 3.66, 1.69 } },
    },
    decor = {
        { name = "Weapon", limb = "RightArm", at = { 2.55, -0.18, -1.73 }, size = { 0.38, 10.73, 1.81 }, color = { 178, 184, 206 }, material = "Metal" },
        { name = "WeaponGlow", limb = "RightArm", at = { 2.55, 4.94, -2.61 }, size = { 0.72, 2.15, 1.18 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "CrownGlow", limb = "Head", at = { 0, 5.4, -0.86 }, size = { 0.64, 1.3, 0.64 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "Halo", limb = "Head", at = { 0, 4.8, 0.55 }, size = { 4.26, 4.15, 0.36 }, color = { 178, 184, 206 }, material = "Metal" },
        { name = "Mantle", limb = "Torso", at = { 0, 2.38, 1.34 }, size = { 5.31, 7.25, 0.88 }, color = { 178, 184, 206 }, material = "Metal" },
    },
    color = { 74, 70, 92 }, chestColor = { 255, 96, 196 }, material = "Slate",
    tellColor = { 236, 84, 255 }, tellCore = { 250, 224, 255 },
}

-- A mason sewn up with rope, a plumb line for a face and the keystones of the tower on his shoulders.
local riftmason = {
    height = 6.6, root = { 3.6, 3.96, 2.16 }, hip = -2.72, shoulder = { 2.28, 2.17 }, armLength = 4.46, legLength = 3.88, legOffset = 1.2,
    agentRadius = 3,
    limbs = {
        Torso = { at = { 0, -0.75, 0.04 }, size = { 4.85, 8.7, 3.78 } },
        Head = { at = { 0, 5.23, -0.25 }, size = { 2.38, 2.69, 2.26 } },
        Chest = { at = { 0, 0.5, -1.42 }, size = { 0.58, 2.45, 0.36 } },
        RightArm = { at = { 2.22, 0.24, -0.6 }, size = { 2.68, 4.46, 2.32 } },
        LeftArm = { at = { -2.22, 0.37, -0.49 }, size = { 2.64, 4.22, 2.13 } },
        RightLeg = { at = { 1.2, -4.66, -0.27 }, size = { 1.38, 3.88, 2.01 } },
        LeftLeg = { at = { -1.2, -4.66, -0.27 }, size = { 1.38, 3.88, 2.01 } },
    },
    decor = {
        { name = "Weapon", limb = "RightArm", at = { 2.85, -3.04, -1.94 }, size = { 1.92, 3.66, 5.75 }, color = { 120, 132, 150 }, material = "Metal" },
        { name = "WeaponGlow", limb = "RightArm", at = { 2.85, -3.55, -5.4 }, size = { 1.36, 1.36, 1.5 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "Keystones", limb = "Torso", at = { 0, 4.28, 1.9 }, size = { 6.22, 2.85, 0.99 }, color = { 120, 132, 150 }, material = "Metal" },
        { name = "PlumbGlow", limb = "Head", at = { 0, 4.43, -1.06 }, size = { 0.56, 1.65, 0.56 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
    },
    color = { 52, 60, 74 }, chestColor = { 64, 220, 255 }, material = "Slate",
    tellColor = { 28, 150, 255 }, tellCore = { 200, 240, 255 },
}

-- A king in black plate with an empty place where the crown was, and a sword as long as a man.
local uncrowned = {
    height = 6.5, root = { 3.6, 3.9, 2.16 }, hip = -2.45, shoulder = { 2.2, 2.79 }, armLength = 4.48, legLength = 4.05, legOffset = 1.18,
    agentRadius = 3,
    limbs = {
        Torso = { at = { 0, 0.77, -0.1 }, size = { 7.94, 9.73, 3.43 } },
        Head = { at = { 0, 5.5, -0.22 }, size = { 2.04, 2.1, 2.04 } },
        Chest = { at = { 0, 1.1, -1.4 }, size = { 0.96, 2.2, 0.52 } },
        RightArm = { at = { 2.14, 0.85, -0.6 }, size = { 2.57, 4.48, 2.29 } },
        LeftArm = { at = { -2.14, 0.98, -0.5 }, size = { 2.57, 4.24, 2.1 } },
        RightLeg = { at = { 1.18, -4.47, -0.25 }, size = { 1.52, 4.05, 1.86 } },
        LeftLeg = { at = { -1.18, -4.47, -0.25 }, size = { 1.52, 4.05, 1.86 } },
    },
    decor = {
        { name = "Weapon", limb = "RightArm", at = { 2.8, -0.8, -4.1 }, size = { 2.93, 0.96, 7.36 }, color = { 150, 146, 168 }, material = "Metal" },
        { name = "WeaponGlow", limb = "RightArm", at = { 2.8, -0.8, -5.3 }, size = { 0.92, 0.92, 6.1 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "CrestGlow", limb = "Head", at = { 0, 5.65, -1.02 }, size = { 0.96, 0.24, 0.22 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "Halo", limb = "Head", at = { 0, 6.46, 0.55 }, size = { 5.14, 2.04, 0.44 }, color = { 150, 146, 168 }, material = "Metal" },
        { name = "Mantle", limb = "Torso", at = { 0, -0.35, 2.09 }, size = { 5.76, 6.9, 1.46 }, color = { 150, 146, 168 }, material = "Metal" },
    },
    color = { 38, 36, 48 }, chestColor = { 255, 90, 170 }, material = "Slate",
    tellColor = { 255, 20, 170 }, tellCore = { 255, 226, 240 },
}

return table.freeze({ Cinderlock = cinderlock, Glasscrown = glasscrown, Riftmason = riftmason, Uncrowned = uncrowned })
