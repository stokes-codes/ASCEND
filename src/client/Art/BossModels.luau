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

return table.freeze({
    Cinderlock = cinderlock,
})
