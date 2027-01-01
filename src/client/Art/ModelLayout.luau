--!strict
-- Where the uploaded models sit and which greybox parts they replace. Plain data, so tests can check it.
-- The meshes come from assets/blender, are centered on their own middle and use studs. The Stalker is turned to
-- face -Z, which swaps its sides: the artist's LeftArm is the RightArm here.

local BossModels = require("./BossModels")
local CrimsonModels = require("./CrimsonModels")
local DepthsModels = require("./DepthsModels")
local FallenModels = require("./FallenModels")
local ShatteredModels = require("./ShatteredModels")

-- Roblox asset ids. A changed model is a new upload with a new id. The textures are in Surfaces.model.json.
local meshes: { [string]: number } = {
    Brazier_Coals = 95328122614286,
    Brazier_Iron = 72202326386026,
    Brazier_Slate = 109218942811445,
    Gate = 139948029946513,
    Keeper = 112446020549576,
    Lantern = 111271210074103,
    Pillar_Iron = 116466437151509,
    Pillar_Slate = 135329576075787,
    Pillar_Trim = 104750279582542,
    Stalker_Chest = 139544297847295,
    Stalker_Eyes = 87175631219770,
    Stalker_Head = 106188633465255,
    Stalker_LeftArm = 126617239310058,
    Stalker_LeftForearm = 79521928161972,
    Stalker_LeftLeg = 78225070557327,
    Stalker_RightArm = 124960773435793,
    Stalker_RightForearm = 86885841387682,
    Stalker_RightLeg = 74252152613415,
    Stalker_Torso = 92560675224764,
    Warden_Chest = 77440651162493,
    Warden_Head = 118299772627195,
    Warden_LeftArm = 105675205834376,
    Warden_LeftLeg = 74759972572124,
    Warden_RightArm = 114881272327538,
    Warden_RightLeg = 97309920059234,
    Warden_ShieldGlow = 130133275018498,
    Warden_Torso = 70926380247435,
    Warden_VaultMaul = 113077306521638,
    Warden_VaultShield = 79668890388472,
    Warden_WeaponGlow = 120607656880089,
}

-- The rest places from StalkerBody, from its root, which is `rootHeight` above the floor.
local rootHeight = 3
local limbRest: { [string]: { number } } = {
    Torso = { 0, 0.2, 0 },
    Head = { 0, 2.1, -0.2 },
    Chest = { 0, 0.5, -0.5 },
    LeftArm = { -1.45, -0.4, 0 },
    RightArm = { 1.45, -0.4, 0 },
    LeftLeg = { -0.43, -2, 0 },
    RightLeg = { 0.43, -2, 0 },
}

-- `glows` pieces turn gold with the arm while a swipe winds up.
export type StalkerPiece = { limb: string, offset: { number }, glows: boolean }
local stalker: { [string]: StalkerPiece } = {
    Torso = { limb = "Torso", offset = { 0, 0.007, 0.076 }, glows = false },
    Head = { limb = "Head", offset = { 0, 0.101, 0.274 }, glows = false },
    Eyes = { limb = "Head", offset = { 0, -0.052, -0.424 }, glows = false },
    Chest = { limb = "Chest", offset = { 0, -0.02, 0.166 }, glows = false },
    LeftArm = { limb = "LeftArm", offset = { 0.09, 1.12, 0 }, glows = false },
    LeftForearm = { limb = "LeftArm", offset = { -0.145, -0.54, -0.162 }, glows = true },
    RightArm = { limb = "RightArm", offset = { -0.09, 1.12, 0 }, glows = false },
    RightForearm = { limb = "RightArm", offset = { 0.145, -0.54, -0.162 }, glows = true },
    LeftLeg = { limb = "LeftLeg", offset = { 0.03, 0.185, -0.051 }, glows = false },
    RightLeg = { limb = "RightLeg", offset = { -0.03, 0.185, -0.051 }, glows = false },
}

-- The artist's sides are swapped here as well: the maul is in the right hand and the shield on the left arm.
-- `limb` names a part of BodyPlans, which may be a piece that hangs on a limb.
local warden: { [string]: StalkerPiece } = {
    Torso = { limb = "Torso", offset = { 0.005, -0.165, 0.041 }, glows = false },
    Head = { limb = "Head", offset = { 0.002, 0, -0.057 }, glows = false },
    Chest = { limb = "Chest", offset = { 0, 0, 0 }, glows = false },
    LeftArm = { limb = "RightArm", offset = { 0.09, 0.25, 0.003 }, glows = false },
    RightArm = { limb = "LeftArm", offset = { -0.088, 0.25, 0.001 }, glows = false },
    LeftLeg = { limb = "RightLeg", offset = { 0.003, 0.061, -0.088 }, glows = false },
    RightLeg = { limb = "LeftLeg", offset = { -0.001, 0.061, -0.089 }, glows = false },
    VaultMaul = { limb = "Weapon", offset = { 0, -0.375, -0.004 }, glows = false },
    VaultShield = { limb = "Shield", offset = { 0.005, 0, -0.001 }, glows = false },
    WeaponGlow = { limb = "WeaponGlow", offset = { 0, 0, 0.01 }, glows = true },
    ShieldGlow = { limb = "ShieldGlow", offset = { -0.08, 0, 0 }, glows = true },
}

-- Where its limbs rest, from its root (server/Enemies/BodyPlans), which is `wardenHeight` above the floor.
local wardenHeight = 3.6
local wardenRest: { [string]: { number } } = {
    Torso = { 0, 0.55, 0 }, Head = { 0, 2.84, -0.05 }, Chest = { 0, 0.75, -0.78 },
    LeftArm = { -1.62, -0.23, 0 }, RightArm = { 1.62, -0.23, 0 }, LeftLeg = { -0.78, -2.275, 0 }, RightLeg = { 0.78, -2.275, 0 },
    Shield = { -2.41, -0.77, -0.28 }, ShieldGlow = { -2.68, -0.65, -0.28 }, Weapon = { 2.18, -0.9, -0.07 }, WeaponGlow = { 2.18, -2.26, -0.07 },
}

-- Every enemy with a model, by archetype. The others show the parts from BodyPlans.
-- `prefix` starts the mesh names. `looks` names the pieces that do not have the look of `look`.
-- `chestHeight` is the chest light at rest, which a tell makes larger.
export type Enemy = { prefix: string, look: string, looks: { [string]: string }, chestHeight: number, pieces: { [string]: StalkerPiece } }
local enemies: { [string]: Enemy } = {
    HollowStalker = {
        prefix = "Stalker_", look = "Stalker", looks = { Eyes = "Eyes", Chest = "Chest" }, chestHeight = 0.7, pieces = stalker,
    },
    -- Its colors are in the mesh.
    VaultWarden = {
        prefix = "Warden_", look = "Painted", looks = { Chest = "ColdLight", WeaponGlow = "Unlit", ShieldGlow = "Unlit" },
        chestHeight = 0.94, pieces = warden,
    },
}

-- Those of Floors 6 to 50. Their textures come in pairs, for the body and for the bone or metal on it.
for _, realm in { DepthsModels, CrimsonModels, ShatteredModels, FallenModels, BossModels } :: { any } do
    for name, pieces in realm do
        local prefix = name .. "_"
        local looks: { [string]: string } = { Chest = "ColdLight" }
        for pieceName, piece in pieces do
            meshes[prefix .. pieceName] = piece.mesh
            if piece.glows then
                looks[pieceName] = "Unlit"
            elseif string.find(pieceName, "_Trim", 1, true) then
                looks[pieceName] = prefix .. "Trim"
            end
        end
        enemies[name] = { prefix = prefix, look = prefix .. "Main", looks = looks, chestHeight = pieces.Chest.size[2], pieces = pieces }
    end
end

-- `look` is a set of textures or one of the plain materials in ModelLibrary.
export type Part = { mesh: string, center: { number }, look: string }
local kinds: { [string]: { Part } } = {
    Gate = {
        { mesh = "Gate", center = { 0, 8.91, 0.035 }, look = "Gate" },
    },
    Keeper = {
        { mesh = "Keeper", center = { 0, 2.993, 0 }, look = "Keeper" },
        { mesh = "Lantern", center = { 0, 2.615, 0.71 }, look = "Lantern" },
    },
    Pillar = {
        { mesh = "Pillar_Slate", center = { 0, 2.25, 0 }, look = "Slate" },
        { mesh = "Pillar_Trim", center = { 0, 2.325, 0 }, look = "Trim" },
        { mesh = "Pillar_Iron", center = { 0, 2.239, 0 }, look = "Iron" },
    },
    Brazier = {
        { mesh = "Brazier_Slate", center = { 0, 1.092, 0 }, look = "Slate" },
        { mesh = "Brazier_Iron", center = { 0, 2.266, 0 }, look = "Iron" },
        { mesh = "Brazier_Coals", center = { 0.014, 2.675, 0 }, look = "Coals" },
    },
    -- A Hollow Stalker of stone, to practise on. Filled below.
    Effigy = {},
    -- A Vault Warden of stone, on guard. Filled below.
    Guard = {},
}
for name, piece in stalker do
    local rest = limbRest[piece.limb]
    table.insert(kinds.Effigy, {
        mesh = "Stalker_" .. name, look = if name == "Eyes" or name == "Chest" then "Lantern" else "Effigy",
        center = { rest[1] + piece.offset[1], rootHeight + rest[2] + piece.offset[2], rest[3] + piece.offset[3] },
    })
end

for name, piece in warden do
    local rest = wardenRest[piece.limb]
    table.insert(kinds.Guard, {
        mesh = "Warden_" .. name, look = if name == "Chest" then "Lantern" else "Guard",
        center = { rest[1] + piece.offset[1], wardenHeight + rest[2] + piece.offset[2], rest[3] + piece.offset[3] },
    })
end

-- `at` is the middle of the model's foot, from the middle of the room's floor. The braziers are the only new places.
-- `replaces` names the parts to hide, those of the greybox and those of ART-02.
-- `turn` is in degrees around the up axis.
export type Room = { pieces: { { kind: string, at: { number }, turn: number? } }, replaces: { [string]: boolean } }
local world: { [string]: Room } = {
    Sanctuary = {
        pieces = {
            { kind = "Gate", at = { 0, 0, -19 } },
            { kind = "Keeper", at = { -9, 0, -8 } },
            { kind = "Brazier", at = { -8.5, 0, -17 } },
            { kind = "Brazier", at = { 8.5, 0, -17 } },
            -- On PracticeGround.dummies, looking at the altar.
            { kind = "Effigy", at = { 13, 0, -3 }, turn = 90 },
            { kind = "Effigy", at = { 13, 0, 4 }, turn = 90 },
        },
        replaces = {
            EffigyBody = true, TowerGate = true, Keeper = true, HeroTowerGate = true, KeeperRobe = true, KeeperHood = true, KeeperHearth = true,
            -- They would stand in the way into the gate.
            HeroRunicHearth = true, HeroRunicFlame = true, HeroRunicRing = true,
        },
    },
    -- The room to pick a way to play in (server/Art/LobbyBuilder). KitRooms has the rest of it.
    Lobby = {
        pieces = {
            { kind = "Brazier", at = { -26, 0, -15 } },
            { kind = "Brazier", at = { 0, 0, -16 } },
            { kind = "Brazier", at = { 26, 0, -15 } },
            { kind = "Brazier", at = { -36, 0, 16 } },
            { kind = "Brazier", at = { 36, 0, 16 } },
        },
        replaces = { ModeGate = true, ShopStep = true, ShopBack = true, ShopCrown = true, ShopPlinth = true, ShopPlinthRim = true },
    },
    -- The lobby on the cliff (shared/Bastion). KitRooms has the rest of it. The guards look at whoever arrives.
    Bastion = {
        pieces = {
            { kind = "Guard", at = { -20, 1.2, 8 }, turn = 180 },
            { kind = "Guard", at = { -12, 1.2, 8 }, turn = 180 },
            { kind = "Guard", at = { -4, 1.2, 8 }, turn = 180 },
        },
        replaces = {
            Floor = true, Wall = true, Bay = true, BayPost = true, GateWall = true, ShopWall = true, Board = true, BellPost = true,
            RingPost = true, Statue = true, Body = true,
        },
    },
    CinderLanding = {
        pieces = {
            { kind = "Pillar", at = { -13, 0, 0 } },
            { kind = "Pillar", at = { 13, 0, 0 } },
        },
        replaces = { Pillar = true, KIT_Pillar_Low = true, KIT_PillarCap = true },
    },
}

local function isReplaced(room: string, partName: string): boolean
    return world[room] ~= nil and world[room].replaces[partName] == true
end

return table.freeze({
    meshes = meshes, rootHeight = rootHeight, limbRest = limbRest,
    stalker = stalker, warden = warden, wardenRest = wardenRest, wardenHeight = wardenHeight, enemies = enemies, kinds = kinds, world = world, isReplaced = isReplaced,
})
