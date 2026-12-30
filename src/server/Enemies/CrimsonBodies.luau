--!strict
-- Bodies of the enemies of Floors 26 to 50. BodyPlans explains the fields. Every place and size is measured from Gemini's
-- built models (ART-07 V2 group 3, 62ea27f), whose left is our right because they are turned to face -Z.
local SILVER, GLOW_AT_REST = { 170, 178, 192 }, { 58, 54, 66 }

-- A fencer with a mirror for a blade. Its crest hangs over behind.
local duelist = {
    height = 3.6, root = { 2.2, 2.8, 1.6 }, hip = -1.36, shoulder = { 1.12, 1.52 }, armLength = 2.2, legLength = 2.24, legOffset = 0.45,
    agentRadius = 2,
    limbs = {
        Torso = { at = { 0.03, -0.21, 0 }, size = { 2.18, 4.18, 1.53 } },
        Head = { at = { 0.16, 2.61, 0.27 }, size = { 0.99, 1.73, 2.01 } },
        Chest = { at = { 0, 0.5, -0.64 }, size = { 0.65, 1.06, 0.35 } },
        RightArm = { at = { 0.99, 1.1, -0.71 }, size = { 1.3, 2.14, 1.79 } },
        LeftArm = { at = { -1.07, 1.08, 0.38 }, size = { 1.56, 0.91, 1.56 } },
        RightLeg = { at = { 0.43, -2.48, -0.73 }, size = { 0.67, 2.24, 1.57 } },
        LeftLeg = { at = { -0.46, -2.48, 0.56 }, size = { 0.69, 2.24, 1.17 } },
    },
    decor = {
        { name = "Weapon", limb = "RightArm", at = { 1.2, 0.39, -2.78 }, size = { 1, 1.13, 3.25 }, color = SILVER, material = "Metal" },
        { name = "WeaponGlow", limb = "RightArm", at = { 1.2, 0.28, -3.15 }, size = { 0.38, 0.38, 3.06 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "Mantle", limb = "Torso", at = { 0.44, 0.19, 0.92 }, size = { 1.67, 4.61, 0.94 }, color = SILVER, material = "Metal" },
    },
    color = { 194, 31, 62 }, chestColor = { 227, 30, 74 }, material = "Fabric",
    tellColor = { 225, 235, 255 }, tellCore = { 255, 255, 255 },
}

-- A ring of broken glass stands behind its shoulders.
local lancer = {
    height = 3.5, root = { 2.2, 2.8, 1.4 }, hip = -1.69, shoulder = { 1.06, 1.54 }, armLength = 2.2, legLength = 1.81, legOffset = 0.39,
    agentRadius = 2,
    limbs = {
        Torso = { at = { 0.05, -0.13, -0.12 }, size = { 2.18, 4.6, 1.18 } },
        Head = { at = { 0, 2.63, -0.42 }, size = { 1.09, 1.91, 0.89 } },
        Chest = { at = { 0, 0.46, -0.76 }, size = { 0.14, 0.96, 0.4 } },
        RightArm = { at = { 0.84, 0.88, -0.68 }, size = { 1.19, 2.36, 1.35 } },
        LeftArm = { at = { -0.85, 0.95, -0.64 }, size = { 1.18, 2.21, 1.3 } },
        RightLeg = { at = { 0.39, -2.595, -0.43 }, size = { 0.51, 1.81, 1.05 } },
        LeftLeg = { at = { -0.39, -2.595, 0.29 }, size = { 0.51, 1.81, 0.78 } },
    },
    decor = {
        { name = "Weapon", limb = "RightArm", at = { 1.18, 0.02, -1.42 }, size = { 0.8, 1.34, 4.55 }, color = SILVER, material = "Metal" },
        { name = "WeaponGlow", limb = "RightArm", at = { 1.18, 0.02, -4.2 }, size = { 0.52, 0.52, 1.52 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "Halo", limb = "Torso", at = { 0, 1.8, 0.92 }, size = { 3.69, 4.41, 0.28 }, color = SILVER, material = "Metal" },
        { name = "SecondGlow", limb = "Torso", at = { 0, 3, 0.92 }, size = { 2.36, 1.59, 0.3 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
    },
    color = { 184, 29, 56 }, chestColor = { 227, 30, 74 }, material = "Fabric",
    tellColor = { 60, 150, 255 }, tellCore = { 200, 228, 255 },
}

-- Small, bent, and under a hat as wide as itself. A dagger in each hand.
local veil = {
    height = 3, root = { 2, 2.4, 1.6 }, hip = -1.22, shoulder = { 1, 1.64 }, armLength = 1.8, legLength = 1.78, legOffset = 0.4,
    agentRadius = 2,
    limbs = {
        Torso = { at = { -0.02, 0.14, -0.01 }, size = { 2.14, 2.97, 1.67 } },
        Head = { at = { 0, 1.99, -0.52 }, size = { 2.79, 1.11, 2.68 } },
        Chest = { at = { 0, 1.24, -0.74 }, size = { 0.53, 0.53, 0.13 } },
        RightArm = { at = { 0.82, 0.62, -0.79 }, size = { 1.15, 1.65, 1.34 } },
        LeftArm = { at = { -0.81, 0.62, -0.79 }, size = { 1.14, 1.65, 1.34 } },
        RightLeg = { at = { 0.4, -2.11, -0.37 }, size = { 0.54, 1.78, 0.97 } },
        LeftLeg = { at = { -0.4, -2.11, 0.23 }, size = { 0.54, 1.78, 0.71 } },
    },
    decor = {
        { name = "Weapon", limb = "RightArm", at = { 1.18, 0.08, -1.2 }, size = { 0.45, 0.45, 0.44 }, color = SILVER, material = "Metal" },
        { name = "WeaponGlow", limb = "RightArm", at = { 1.18, -0.03, -1.98 }, size = { 0.3, 0.5, 1.25 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "SecondWeapon", limb = "LeftArm", at = { -1.18, 0.08, -1.2 }, size = { 0.45, 0.45, 0.44 }, color = SILVER, material = "Metal" },
        { name = "SecondGlow", limb = "LeftArm", at = { -1.18, -0.03, -1.98 }, size = { 0.3, 0.5, 1.25 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "Ribbons", limb = "Torso", at = { 0, -0.71, 1.33 }, size = { 1.9, 3.15, 1.44 }, color = SILVER, material = "Metal" },
    },
    color = { 204, 33, 65 }, chestColor = { 227, 30, 74 }, material = "Fabric",
    tellColor = { 255, 40, 150 }, tellCore = { 255, 205, 230 },
}

-- A glazier gone wrong: a rack of glass on its back, a block of it on its maul.
local shatterer = {
    height = 3.4, root = { 2.8, 3, 2 }, hip = -1.26, shoulder = { 1.4, 1.86 }, armLength = 2.6, legLength = 2.14, legOffset = 0.6,
    agentRadius = 2.5,
    limbs = {
        Torso = { at = { 0, 0.61, -0.19 }, size = { 3, 3.85, 2.1 } },
        Head = { at = { 0, 2.28, -0.6 }, size = { 1.33, 1, 1.26 } },
        Chest = { at = { -0.28, 0.78, -1.16 }, size = { 0.6, 0.98, 0.48 } },
        RightArm = { at = { 1.38, 0.42, -0.65 }, size = { 1.68, 2.61, 1.66 } },
        LeftArm = { at = { -1.38, 0.37, -0.6 }, size = { 1.68, 2.7, 1.57 } },
        RightLeg = { at = { 0.6, -2.33, -0.28 }, size = { 0.78, 2.14, 1.19 } },
        LeftLeg = { at = { -0.6, -2.33, 0.06 }, size = { 0.78, 2.14, 1 } },
    },
    decor = {
        { name = "Weapon", limb = "RightArm", at = { 1.58, -1.22, -2.33 }, size = { 2.02, 2.09, 3.85 }, color = SILVER, material = "Metal" },
        { name = "WeaponGlow", limb = "RightArm", at = { 1.95, -1.18, -3.84 }, size = { 1.46, 0.84, 1.68 }, color = GLOW_AT_REST, material = "SmoothPlastic" },
        { name = "Rack", limb = "Torso", at = { 0, 2.19, 0.78 }, size = { 2.56, 2.6, 0.75 }, color = SILVER, material = "Metal" },
    },
    color = { 182, 29, 57 }, chestColor = { 227, 30, 74 }, material = "Fabric",
    tellColor = { 0, 215, 190 }, tellCore = { 205, 255, 248 },
}

return table.freeze({
    MirrorDuelist = duelist, ShardLancer = lancer, CrimsonVeil = veil, PaneShatterer = shatterer,
})
