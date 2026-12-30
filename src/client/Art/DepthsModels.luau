--!strict
-- Gemini's models of the first enemies of Floors 6 to 25 (ART-07 V2, 75d60c8). ModelLayout explains the fields. Written by
-- a script from the built files, turned to face -Z, which swaps the artist's left and right. Each limb has up to two
-- pieces, one for each material. `size` is that of the mesh, for the tests.
local function piece(mesh: number, limb: string, offset: { number }, size: { number }, glows: boolean?)
    return { mesh = mesh, limb = limb, offset = offset, size = size, glows = glows == true }
end

local hound = {
    BackLeftLeg_Main = piece(75172128239592, "BackLeftLeg", { 0, 0.073, 0.061 }, { 0.574, 1.797, 1.057 }),
    BackLeftLeg_Trim = piece(74023938378139, "BackLeftLeg", { -0.002, -0.88, -0.237 }, { 0.34, 0.2, 0.713 }),
    BackRightLeg_Main = piece(71841877360367, "BackRightLeg", { 0, 0.073, 0.061 }, { 0.574, 1.797, 1.057 }),
    BackRightLeg_Trim = piece(114678097317012, "BackRightLeg", { 0.002, -0.88, -0.237 }, { 0.34, 0.2, 0.713 }),
    Chest = piece(124307000495919, "Chest", { 0, 0, 0.002 }, { 0.96, 0.798, 1.441 }),
    FrontLeftLeg_Main = piece(132464142072692, "FrontLeftLeg", { 0, 0.077, 0.247 }, { 0.458, 1.617, 0.625 }),
    FrontLeftLeg_Trim = piece(128530504003579, "FrontLeftLeg", { -0.026, -0.78, -0.201 }, { 0.34, 0.2, 0.703 }),
    FrontRightLeg_Main = piece(130497691235465, "FrontRightLeg", { 0, 0.077, 0.247 }, { 0.458, 1.617, 0.625 }),
    FrontRightLeg_Trim = piece(114341231327591, "FrontRightLeg", { 0.026, -0.78, -0.201 }, { 0.34, 0.2, 0.703 }),
    Head_Main = piece(75254562263276, "Head", { 0, 0.038, -0.147 }, { 0.88, 0.854, 1.54 }),
    Head_Trim = piece(94676807801152, "Head", { 0, -0.003, 0.058 }, { 1.041, 1.664, 1.706 }),
    Tail_Trim = piece(70616197474665, "Tail", { 0, 0.003, 0 }, { 0.32, 1.565, 1.881 }),
    Torso_Main = piece(94453539322463, "Torso", { 0, -0.045, 0 }, { 1.32, 1.138, 3.243 }),
    Torso_Trim = piece(107671666120384, "Torso", { 0, -0.003, -0.091 }, { 1.46, 2.334, 3.027 }),
    WeaponGlow = piece(98717138459324, "WeaponGlow", { 0, -0.001, 0.001 }, { 0.44, 0.274, 0.983 }, true),
}
local flayer = {
    Chest = piece(77565108859561, "Chest", { 0, 0, 0 }, { 0.78, 0.8, 0.26 }),
    Head_Main = piece(99056660465633, "Head", { 0, -0.25, 0 }, { 1.28, 1.3, 1.255 }),
    Head_Trim = piece(132672602524870, "Head", { 0, 0.065, -0.205 }, { 3.618, 1.654, 0.864 }),
    LeftArm_Main = piece(99400061428938, "LeftArm", { 0.068, -0.154, -0.057 }, { 1.016, 2.651, 1.191 }),
    LeftArm_Trim = piece(135657806744567, "LeftArm", { -0.004, -0.004, -0.002 }, { 1.828, 3.594, 1.684 }),
    LeftLeg_Main = piece(70733061719385, "LeftLeg", { 0.001, 0.094, 0.068 }, { 1.379, 2.922, 1.086 }),
    LeftLeg_Trim = piece(94327161501239, "LeftLeg", { 0.1, -0.583, -0.06 }, { 0.84, 1.934, 1.12 }),
    RightArm_Main = piece(108594439320985, "RightArm", { -0.068, -0.154, -0.057 }, { 1.016, 2.651, 1.191 }),
    RightArm_Trim = piece(117264069788345, "RightArm", { 0.004, -0.004, -0.002 }, { 1.828, 3.594, 1.684 }),
    RightLeg_Main = piece(118287695978159, "RightLeg", { -0.001, 0.094, 0.068 }, { 1.379, 2.922, 1.086 }),
    RightLeg_Trim = piece(111675527063079, "RightLeg", { -0.1, -0.583, -0.06 }, { 0.84, 1.934, 1.12 }),
    SecondGlow = piece(102962179637004, "SecondGlow", { 0, 0, 0 }, { 0.734, 0.24, 1 }, true),
    SecondWeapon_Main = piece(126840350245968, "SecondWeapon", { -0.01, -0.84, 0.07 }, { 0.717, 0.52, 0.994 }),
    SecondWeapon_Trim = piece(77728746061578, "SecondWeapon", { -0.002, 0.091, 0.001 }, { 0.827, 2, 1.909 }),
    Torso_Main = piece(138341678972683, "Torso", { 0, 0.29, -0.09 }, { 3.52, 3.94, 2.13 }),
    Torso_Trim = piece(78392824738063, "Torso", { 0, -0.004, 0.003 }, { 3.07, 6.572, 2.644 }),
    WeaponGlow = piece(113734856251563, "WeaponGlow", { 0, 0, 0 }, { 0.734, 0.24, 1 }, true),
    Weapon_Main = piece(92623269713041, "Weapon", { 0.01, -0.84, 0.07 }, { 0.717, 0.52, 0.994 }),
    Weapon_Trim = piece(126912956849937, "Weapon", { 0.002, 0.091, 0.001 }, { 0.828, 2, 1.909 }),
}
local bell = {
    Chest = piece(123158851146582, "Chest", { 0, 0, 0 }, { 0.44, 0.6, 0.38 }),
    Head_Main = piece(85409953383296, "Head", { -0.025, -0.358, -0.556 }, { 0.506, 1.445, 0.472 }),
    Head_Trim = piece(86815179180513, "Head", { 0, 0.004, 0.004 }, { 1.88, 2.316, 1.86 }),
    LeftArm_Main = piece(120266228328705, "LeftArm", { 0.003, 0.075, 0.142 }, { 0.816, 2.022, 1.024 }),
    LeftArm_Trim = piece(131138889153336, "LeftArm", { -0.23, -0.961, -0.444 }, { 0.226, 0.263, 0.428 }),
    LeftLeg_Main = piece(110238291112303, "LeftLeg", { 0, 0.087, 0.14 }, { 0.34, 1.461, 0.379 }),
    LeftLeg_Trim = piece(71425494216518, "LeftLeg", { 0, -0.7, -0.04 }, { 0.32, 0.24, 0.56 }),
    RightArm_Main = piece(127474953506132, "RightArm", { -0.003, 0.075, 0.142 }, { 0.816, 2.022, 1.024 }),
    RightArm_Trim = piece(94731056377099, "RightArm", { 0.23, -0.961, -0.444 }, { 0.226, 0.263, 0.428 }),
    RightLeg_Main = piece(90258550244528, "RightLeg", { 0, 0.087, 0.14 }, { 0.34, 1.461, 0.379 }),
    RightLeg_Trim = piece(78128439009913, "RightLeg", { 0, -0.7, -0.04 }, { 0.32, 0.24, 0.56 }),
    Torso_Main = piece(127409968504528, "Torso", { 0, -0.35, 0.016 }, { 1.872, 4.58, 1.732 }),
    Torso_Trim = piece(122665550548508, "Torso", { 0, 0.422, -0.041 }, { 2, 4.45, 1.677 }),
    WeaponGlow = piece(133707012392991, "WeaponGlow", { 0, 0, 0 }, { 0.44, 0.62, 0.44 }, true),
    WeaponHead_Trim = piece(136384095850522, "WeaponHead", { 0, -0.002, 0 }, { 1.12, 1.536, 1.12 }),
    Weapon_Trim = piece(128086930276615, "Weapon", { -0.002, -0.001, -0.004 }, { 0.365, 6.598, 0.391 }),
}

return table.freeze({ CinderHound = hound, IroncladFlayer = flayer, AshBellCantor = bell })
