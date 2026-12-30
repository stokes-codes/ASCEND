--!strict
-- Gemini's models of the bosses of Floors 25 to 100 (ART-09 V2, 6bec271). ModelLayout explains the fields.
-- Written by a script from the built files, turned to face -Z, which swaps the artist's left and right. Each limb has up
-- to two pieces, one for each material. `size` is that of the mesh, for the tests.
local function piece(mesh: number, limb: string, offset: { number }, size: { number }, glows: boolean?)
    return { mesh = mesh, limb = limb, offset = offset, size = size, glows = glows == true }
end

local cinderlock = {
    Chest = piece(107707710812112, "Chest", { 0, 0, 0 }, { 1.64, 2.5, 0.589 }),
    Head_Main = piece(94099616574207, "Head", { 0, 0, -0.03 }, { 2.16, 2.2, 2.04 }),
    Head_Trim = piece(75896437456582, "Head", { 0, 0.12, 0 }, { 2.56, 1.48, 2.56 }),
    LeftArm_Main = piece(131738102948448, "LeftArm", { 0.194, 0.124, -0.043 }, { 2.74, 4.33, 1.893 }),
    LeftArm_Trim = piece(104440257426711, "LeftArm", { -0.16, -0.005, -0.001 }, { 2.8, 5.03, 2.055 }),
    LeftLeg_Main = piece(124961547591056, "LeftLeg", { 0.005, 0.089, 0.256 }, { 1.398, 3.332, 1.526 }),
    LeftLeg_Trim = piece(116034901387066, "LeftLeg", { -0.12, -1.47, -0.1 }, { 1.15, 0.56, 1.85 }),
    RightArm_Main = piece(77589287744404, "RightArm", { -0.18, 0.122, -0.03 }, { 2.792, 4.543, 2.158 }),
    RightArm_Trim = piece(132652320461918, "RightArm", { 0.18, 0.004, 0.004 }, { 2.8, 5.232, 2.365 }),
    RightLeg_Main = piece(91324066235591, "RightLeg", { -0.005, 0.089, 0.256 }, { 1.398, 3.332, 1.526 }),
    RightLeg_Trim = piece(100565809547403, "RightLeg", { 0.12, -1.47, -0.1 }, { 1.15, 0.56, 1.85 }),
    Shackles_Trim = piece(135771151250806, "Shackles", { 0, 0.002, 0 }, { 4.709, 4.303, 4.48 }),
    Torso_Main = piece(83732233198112, "Torso", { 0, -0.489, -0.002 }, { 4.9, 6.462, 3.263 }),
    Torso_Trim = piece(135763095492242, "Torso", { 0, 0.854, 0.009 }, { 5.46, 5.751, 3.263 }),
    WeaponGlow = piece(134633170647262, "WeaponGlow", { -0.001, 0, 0 }, { 2.282, 1.37, 2.64 }, true),
    Weapon_Trim = piece(111708085295025, "Weapon", { 0, 0.004, -0.003 }, { 3.08, 3.328, 5.64 }),
}
local glasscrown = {
    Chest = piece(108151042313675, "Chest", { 0, 0, 0 }, { 1.44, 2.2, 0.624 }),
    CrownGlow = piece(133742140308410, "CrownGlow", { 0, 0, 0 }, { 0.64, 1.3, 0.64 }, true),
    Halo_Trim = piece(94721002466150, "Halo", { 0, 0, 0 }, { 4.26, 4.153, 0.36 }),
    Head_Main = piece(75902025599598, "Head", { 0, -0.82, -0.02 }, { 1.76, 1.2, 1.76 }),
    Head_Trim = piece(91432862458610, "Head", { 0, 0.496, 0 }, { 3.179, 1.869, 2.24 }),
    LeftArm_Main = piece(71952080504064, "LeftArm", { 0.004, 0.132, 0.112 }, { 2.198, 3.157, 1.837 }),
    LeftArm_Trim = piece(119698509090302, "LeftArm", { -0.535, -1.298, -0.601 }, { 0.812, 0.835, 0.84 }),
    LeftLeg_Main = piece(130970119129361, "LeftLeg", { 0.019, 0.105, 0.261 }, { 1.121, 3.454, 1.177 }),
    LeftLeg_Trim = piece(82240595059150, "LeftLeg", { -0.09, -1.57, -0.05 }, { 0.98, 0.52, 1.58 }),
    Mantle_Trim = piece(101906071201161, "Mantle", { 0, 0.002, 0.002 }, { 5.309, 7.245, 0.881 }),
    RightArm_Main = piece(140279260284419, "RightArm", { 0.002, 0.169, 0.083 }, { 2.226, 3.509, 1.998 }),
    RightArm_Trim = piece(86806922996028, "RightArm", { 0.606, -1.493, -0.683 }, { 0.806, 0.85, 0.804 }),
    RightLeg_Main = piece(73849455553351, "RightLeg", { -0.019, 0.105, 0.261 }, { 1.121, 3.454, 1.177 }),
    RightLeg_Trim = piece(91942840629244, "RightLeg", { 0.09, -1.57, -0.05 }, { 0.98, 0.52, 1.58 }),
    Torso_Main = piece(76379786523878, "Torso", { 0, -0.535, 0.02 }, { 4.3, 5.95, 2.148 }),
    Torso_Trim = piece(111132377695311, "Torso", { 0, 0.676, -0.293 }, { 5.986, 5.682, 1.587 }),
    WeaponGlow = piece(128106952759443, "WeaponGlow", { 0, 0.003, 0.004 }, { 0.72, 2.152, 1.181 }, true),
    Weapon_Trim = piece(132699932107891, "Weapon", { 0, -0.004, -0.002 }, { 0.381, 10.733, 1.806 }),
}
local riftmason = {
    Chest = piece(123129439424347, "Chest", { 0, 0, 0 }, { 0.58, 2.45, 0.36 }),
    Head_Main = piece(102757532542563, "Head", { 0, -0.48, 0 }, { 1.62, 1.72, 1.48 }),
    Head_Trim = piece(105413010440459, "Head", { 0, 0.087, 0 }, { 2.38, 2.517, 2.264 }),
    Keystones_Trim = piece(105368529744263, "Keystones", { -0.001, 0.002, -0.003 }, { 6.217, 2.846, 0.991 }),
    LeftArm_Main = piece(102192550958174, "LeftArm", { -0.004, 0.168, 0.041 }, { 2.644, 3.879, 2.043 }),
    LeftArm_Trim = piece(77759727632552, "LeftArm", { -0.611, -1.66, -0.633 }, { 0.856, 0.913, 0.875 }),
    LeftLeg_Main = piece(116628549118652, "LeftLeg", { -0.002, 0.1, 0.262 }, { 1.381, 3.677, 1.494 }),
    LeftLeg_Trim = piece(100917107968473, "LeftLeg", { -0.12, -1.66, -0.08 }, { 1.15, 0.56, 1.85 }),
    PlumbGlow = piece(92780416219360, "PlumbGlow", { 0, -0.005, 0 }, { 0.56, 1.65, 0.56 }, true),
    RightArm_Main = piece(79355253339825, "RightArm", { 0, 0.168, 0.052 }, { 2.68, 4.122, 2.226 }),
    RightArm_Trim = piece(122447764648901, "RightArm", { 0.615, -1.78, -0.724 }, { 0.858, 0.912, 0.871 }),
    RightLeg_Main = piece(87211197289560, "RightLeg", { 0.002, 0.1, 0.262 }, { 1.381, 3.677, 1.494 }),
    RightLeg_Trim = piece(131120011897136, "RightLeg", { 0.12, -1.66, -0.08 }, { 1.15, 0.56, 1.85 }),
    Torso_Main = piece(128166696736135, "Torso", { 0, 0.009, -0.24 }, { 4.76, 8.683, 2.832 }),
    Torso_Trim = piece(126805414394392, "Torso", { 0, -0.26, 0 }, { 4.85, 8.17, 3.783 }),
    WeaponGlow = piece(82996698931006, "WeaponGlow", { 0, 0, 0 }, { 1.36, 1.36, 1.5 }, true),
    Weapon_Trim = piece(103201349691495, "Weapon", { 0, 0.001, 0.003 }, { 1.92, 3.657, 5.746 }),
}
local uncrowned = {
    Chest = piece(84627712583251, "Chest", { 0, 0, 0 }, { 0.96, 2.2, 0.52 }),
    CrestGlow = piece(103961238166038, "CrestGlow", { 0, 0, 0 }, { 0.96, 0.24, 0.22 }, true),
    Halo_Trim = piece(116063299075557, "Halo", { 0, 0.002, 0 }, { 5.142, 2.041, 0.44 }),
    Head_Main = piece(101686415059432, "Head", { 0, 0, 0 }, { 1.88, 2.1, 1.88 }),
    Head_Trim = piece(97634255448541, "Head", { 0, -0.073, 0 }, { 2.04, 1.195, 2.04 }),
    LeftArm_Main = piece(80156518745579, "LeftArm", { -0.004, 0.177, 0.049 }, { 2.568, 3.892, 2.003 }),
    LeftArm_Trim = piece(134521321701804, "LeftArm", { -0.65, -1.669, -0.622 }, { 0.841, 0.895, 0.845 }),
    LeftLeg_Main = piece(76528734692822, "LeftLeg", { 0.039, 0.109, 0.241 }, { 1.438, 3.83, 1.377 }),
    LeftLeg_Trim = piece(130567204316148, "LeftLeg", { -0.06, -0.895, -0.032 }, { 1.4, 2.27, 1.796 }),
    Mantle_Trim = piece(101968195506240, "Mantle", { 0, 0, -0.002 }, { 5.755, 6.9, 1.463 }),
    RightArm_Main = piece(134848405301534, "RightArm", { 0.002, 0.178, 0.051 }, { 2.566, 4.133, 2.185 }),
    RightArm_Trim = piece(113701575597871, "RightArm", { 0.652, -1.788, -0.722 }, { 0.841, 0.895, 0.841 }),
    RightLeg_Main = piece(72430142233367, "RightLeg", { -0.039, 0.109, 0.241 }, { 1.438, 3.83, 1.377 }),
    RightLeg_Trim = piece(138434699834197, "RightLeg", { 0.06, -0.895, -0.032 }, { 1.4, 2.27, 1.796 }),
    Torso_Main = piece(113553715767124, "Torso", { 0, 0.13, 0.02 }, { 5.046, 6.8, 2.557 }),
    Torso_Trim = piece(89007712238108, "Torso", { 0, -0.004, 0 }, { 7.94, 9.732, 3.432 }),
    WeaponGlow = piece(133429251080133, "WeaponGlow", { 0, 0, 0 }, { 0.92, 0.92, 6.1 }, true),
    Weapon_Main = piece(108295139133184, "Weapon", { 0, 0, -0.4 }, { 0.44, 0.24, 4.95 }),
    Weapon_Trim = piece(138136573296653, "Weapon", { 0, 0, 0.003 }, { 2.931, 0.96, 7.356 }),
}

return table.freeze({
    Cinderlock = cinderlock, Glasscrown = glasscrown, Riftmason = riftmason, Uncrowned = uncrowned,
})
