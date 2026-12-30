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

return table.freeze({ Cinderlock = cinderlock })
