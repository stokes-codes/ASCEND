--!strict
-- Gemini's models of the enemies of Floors 26 to 50 (ART-07 V2 group 3, 62ea27f). ModelLayout explains the fields.
-- Written by a script from the built files, turned to face -Z, which swaps the artist's left and right. Each limb has up
-- to two pieces, one for each material. `size` is that of the mesh, for the tests.
local function piece(mesh: number, limb: string, offset: { number }, size: { number }, glows: boolean?)
    return { mesh = mesh, limb = limb, offset = offset, size = size, glows = glows == true }
end

local duelist = {
    Chest = piece(107676451049020, "Chest", { 0, 0, 0 }, { 0.646, 1.058, 0.351 }),
    Head_Main = piece(82242311164734, "Head", { -0.06, -0.41, -0.51 }, { 0.88, 0.92, 0.88 }),
    Head_Trim = piece(96069871648234, "Head", { 0.117, 0.01, 0.004 }, { 0.754, 1.708, 2.008 }),
    LeftArm_Main = piece(130522760670875, "LeftArm", { 0.074, 0, -0.082 }, { 1.417, 0.914, 1.273 }),
    LeftArm_Trim = piece(122932407136549, "LeftArm", { -0.012, 0.191, 0.004 }, { 1.524, 0.459, 1.556 }),
    LeftLeg_Main = piece(104918449525928, "LeftLeg", { -0.004, 0.029, 0.003 }, { 0.688, 2.165, 1.172 }),
    LeftLeg_Trim = piece(131312028277265, "LeftLeg", { -0.14, -0.98, 0.2 }, { 0.42, 0.28, 0.78 }),
    Mantle_Trim = piece(137447101421490, "Mantle", { 0, 0, 0.004 }, { 1.671, 4.609, 0.94 }),
    RightArm_Main = piece(131631551268535, "RightArm", { -0.137, -0.296, 0.069 }, { 0.993, 1.354, 1.346 }),
    RightArm_Trim = piece(108317203687773, "RightArm", { 0, -0.001, 0 }, { 1.3, 2.144, 1.787 }),
    RightLeg_Main = piece(81944868333637, "RightLeg", { 0.002, 0.038, 0.174 }, { 0.666, 2.165, 1.223 }),
    RightLeg_Trim = piece(82526818347230, "RightLeg", { 0.11, -0.98, -0.39 }, { 0.42, 0.28, 0.78 }),
    Torso_Main = piece(137524767579869, "Torso", { 0.096, -0.07, 0.052 }, { 1.994, 4.045, 1.429 }),
    Torso_Trim = piece(112014093280953, "Torso", { -0.03, 0.078, -0.076 }, { 2.11, 4.012, 1.379 }),
    WeaponGlow = piece(86921008579267, "WeaponGlow", { 0, 0, 0 }, { 0.38, 0.38, 3.06 }, true),
    Weapon_Trim = piece(139733223554069, "Weapon", { 0.003, -0.003, -0.005 }, { 1.001, 1.128, 3.25 }),
}
local lancer = {
    Chest = piece(126280103511156, "Chest", { 0, 0, 0 }, { 0.14, 0.956, 0.398 }),
    Halo_Trim = piece(105207983154148, "Halo", { 0, -0.005, 0 }, { 3.689, 4.41, 0.28 }),
    Head_Main = piece(97377945553058, "Head", { 0, -0.62, 0.06 }, { 0.84, 0.66, 0.762 }),
    Head_Trim = piece(114038808554423, "Head", { 0, 0.013, -0.09 }, { 1.092, 1.885, 0.72 }),
    LeftArm_Main = piece(95224916462808, "LeftArm", { 0.029, -0.141, 0.106 }, { 1.136, 1.542, 1.092 }),
    LeftArm_Trim = piece(131361481415506, "LeftArm", { -0.266, 0.004, -0.033 }, { 0.644, 2.209, 1.225 }),
    LeftLeg_Main = piece(111407129965536, "LeftLeg", { -0.002, 0.053, 0 }, { 0.512, 1.689, 0.777 }),
    LeftLeg_Trim = piece(133786205876018, "LeftLeg", { -0.05, -0.765, 0.01 }, { 0.4, 0.28, 0.72 }),
    RightArm_Main = piece(75735449140420, "RightArm", { -0.01, -0.14, 0.093 }, { 1.162, 1.673, 1.155 }),
    RightArm_Trim = piece(110362558587936, "RightArm", { 0.276, -0.001, -0.039 }, { 0.644, 2.357, 1.276 }),
    RightLeg_Main = piece(70648261396644, "RightLeg", { 0.002, 0.054, 0.126 }, { 0.512, 1.693, 0.789 }),
    RightLeg_Trim = piece(86929486834863, "RightLeg", { 0.05, -0.765, -0.17 }, { 0.4, 0.28, 0.72 }),
    SecondGlow = piece(125554941231843, "SecondGlow", { 0, 0.003, 0 }, { 2.362, 1.593, 0.3 }, true),
    Torso_Main = piece(72858820549534, "Torso", { -0.05, 0.089, 0.003 }, { 1.68, 3.478, 1.183 }),
    Torso_Trim = piece(90756709050102, "Torso", { 0.002, 0.004, -0.01 }, { 2.183, 4.6, 0.99 }),
    WeaponGlow = piece(129387064163991, "WeaponGlow", { 0, 0, 0 }, { 0.52, 0.52, 1.52 }, true),
    Weapon_Trim = piece(119781605946472, "Weapon", { 0, 0, 0.004 }, { 0.8, 1.339, 4.552 }),
}
local veil = {
    Chest = piece(92993081662326, "Chest", { 0, 0, 0 }, { 0.53, 0.53, 0.13 }),
    Head_Main = piece(76379849509176, "Head", { 0, -0.23, -0.02 }, { 0.76, 0.44, 0.76 }),
    Head_Trim = piece(91800158237585, "Head", { 0, 0.002, 0 }, { 2.79, 1.105, 2.676 }),
    LeftArm_Main = piece(80499577325116, "LeftArm", { 0.02, 0.094, 0.102 }, { 1.097, 1.474, 1.133 }),
    LeftArm_Trim = piece(75681067450105, "LeftArm", { -0.363, -0.594, -0.431 }, { 0.418, 0.458, 0.474 }),
    LeftLeg_Main = piece(103743275195788, "LeftLeg", { -0.004, 0.052, -0.003 }, { 0.538, 1.681, 0.705 }),
    LeftLeg_Trim = piece(137776353942875, "LeftLeg", { -0.06, -0.77, -0.01 }, { 0.36, 0.24, 0.66 }),
    Ribbons_Trim = piece(113294847091547, "Ribbons", { 0, 0.005, -0.003 }, { 1.898, 3.149, 1.441 }),
    RightArm_Main = piece(111686217714223, "RightArm", { -0.03, 0.094, 0.102 }, { 1.097, 1.474, 1.133 }),
    RightArm_Trim = piece(109825562212504, "RightArm", { 0.367, -0.594, -0.431 }, { 0.418, 0.458, 0.474 }),
    RightLeg_Main = piece(85599330009027, "RightLeg", { 0.004, 0.053, 0.13 }, { 0.538, 1.683, 0.719 }),
    RightLeg_Trim = piece(97197531913811, "RightLeg", { 0.06, -0.77, -0.15 }, { 0.36, 0.24, 0.66 }),
    SecondGlow = piece(105667699636520, "SecondGlow", { 0, 0.002, -0.002 }, { 0.3, 0.505, 1.247 }, true),
    SecondWeapon_Trim = piece(135786216922055, "SecondWeapon", { 0, 0, 0 }, { 0.45, 0.45, 0.44 }),
    Torso_Main = piece(84995136394886, "Torso", { 0.02, 0.004, -0.076 }, { 1.44, 2.968, 1.531 }),
    Torso_Trim = piece(102893861998061, "Torso", { 0.001, 0.026, 0.123 }, { 2.136, 2.587, 1.416 }),
    WeaponGlow = piece(121019806440985, "WeaponGlow", { 0, 0.002, -0.002 }, { 0.3, 0.505, 1.247 }, true),
    Weapon_Trim = piece(121638370216126, "Weapon", { 0, 0, 0 }, { 0.45, 0.45, 0.44 }),
}
local shatterer = {
    Chest = piece(136312061519936, "Chest", { 0, 0, 0 }, { 0.601, 0.978, 0.479 }),
    Head_Main = piece(97699591045827, "Head", { 0, 0, -0.02 }, { 1.08, 1, 1.04 }),
    Head_Trim = piece(134037004181959, "Head", { 0, -0.02, 0 }, { 1.33, 0.74, 1.265 }),
    LeftArm_Main = piece(81898945380558, "LeftArm", { 0.12, 0.047, -0.037 }, { 1.433, 2.212, 1.287 }),
    LeftArm_Trim = piece(71673371824158, "LeftArm", { -0.05, 0, -0.004 }, { 1.58, 2.7, 1.573 }),
    LeftLeg_Main = piece(127755847406002, "LeftLeg", { 0.006, 0.071, 0.063 }, { 0.76, 2.008, 0.872 }),
    LeftLeg_Trim = piece(127771299755781, "LeftLeg", { -0.08, -0.91, -0.02 }, { 0.62, 0.32, 0.96 }),
    Rack_Trim = piece(135445372918141, "Rack", { 0, -0.002, 0.004 }, { 2.555, 2.597, 0.749 }),
    RightArm_Main = piece(128891880783287, "RightArm", { -0.121, 0.03, -0.019 }, { 1.437, 2.15, 1.343 }),
    RightArm_Trim = piece(82313962502499, "RightArm", { 0.05, -0.004, 0.001 }, { 1.58, 2.609, 1.663 }),
    RightLeg_Main = piece(90903437790845, "RightLeg", { -0.006, 0.071, 0.157 }, { 0.76, 2.008, 0.872 }),
    RightLeg_Trim = piece(136147935658097, "RightLeg", { 0.08, -0.91, -0.12 }, { 0.62, 0.32, 0.96 }),
    Torso_Main = piece(137416774274180, "Torso", { 0, -0.196, -0.001 }, { 2.84, 3.468, 2.102 }),
    Torso_Trim = piece(132397194856325, "Torso", { 0, 0.315, -0.042 }, { 3.002, 3.217, 1.767 }),
    WeaponGlow = piece(139152321667598, "WeaponGlow", { 0.002, 0, 0 }, { 1.456, 0.837, 1.68 }, true),
    Weapon_Trim = piece(118194223859290, "Weapon", { 0, -0.005, -0.004 }, { 2.02, 2.086, 3.855 }),
}

return table.freeze({
    MirrorDuelist = duelist, ShardLancer = lancer, CrimsonVeil = veil, PaneShatterer = shatterer,
})
