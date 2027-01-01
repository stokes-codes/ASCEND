--!strict
-- The colors of each mood of RoomMix, 0 to 255. `glow` is the only light in the room. Provisional.
export type Rgb = { number }
export type Mood = { stone: Rgb, trim: Rgb, metal: Rgb, glow: Rgb, cloth: Rgb, ambient: Rgb, haze: Rgb }

local moods: { [string]: Mood } = {
    Ember = {
        stone = { 58, 50, 50 }, trim = { 84, 70, 64 }, metal = { 44, 40, 42 }, glow = { 255, 122, 44 },
        cloth = { 94, 34, 26 }, ambient = { 106, 84, 80 }, haze = { 64, 34, 24 },
    },
    Soot = {
        stone = { 40, 39, 44 }, trim = { 62, 58, 62 }, metal = { 34, 33, 37 }, glow = { 255, 164, 82 },
        cloth = { 58, 44, 46 }, ambient = { 93, 87, 97 }, haze = { 34, 30, 34 },
    },
    Slag = {
        stone = { 66, 54, 48 }, trim = { 98, 76, 60 }, metal = { 50, 42, 38 }, glow = { 255, 84, 26 },
        cloth = { 110, 48, 24 }, ambient = { 112, 82, 71 }, haze = { 80, 36, 16 },
    },
    Kiln = {
        stone = { 82, 60, 50 }, trim = { 120, 88, 68 }, metal = { 56, 44, 40 }, glow = { 255, 190, 96 },
        cloth = { 124, 60, 40 }, ambient = { 106, 85, 75 }, haze = { 86, 54, 34 },
    },
    Ash = {
        stone = { 84, 80, 80 }, trim = { 112, 106, 104 }, metal = { 56, 54, 56 }, glow = { 255, 142, 70 },
        cloth = { 80, 68, 66 }, ambient = { 99, 91, 95 }, haze = { 72, 66, 66 },
    },
    Wine = {
        stone = { 54, 36, 46 }, trim = { 92, 58, 72 }, metal = { 48, 38, 48 }, glow = { 232, 52, 92 },
        cloth = { 104, 20, 44 }, ambient = { 112, 77, 99 }, haze = { 54, 18, 32 },
    },
    Rose = {
        stone = { 92, 70, 80 }, trim = { 142, 108, 118 }, metal = { 70, 56, 66 }, glow = { 255, 128, 160 },
        cloth = { 150, 54, 82 }, ambient = { 110, 80, 99 }, haze = { 88, 46, 62 },
    },
    Dusk = {
        stone = { 58, 48, 70 }, trim = { 94, 78, 104 }, metal = { 48, 42, 58 }, glow = { 255, 120, 104 },
        cloth = { 92, 42, 78 }, ambient = { 97, 82, 117 }, haze = { 62, 38, 64 },
    },
    Garnet = {
        stone = { 44, 30, 36 }, trim = { 78, 46, 52 }, metal = { 38, 30, 36 }, glow = { 255, 36, 48 },
        cloth = { 126, 16, 28 }, ambient = { 116, 77, 86 }, haze = { 60, 14, 20 },
    },
    Tide = {
        stone = { 46, 56, 66 }, trim = { 76, 92, 102 }, metal = { 40, 48, 58 }, glow = { 244, 92, 120 },
        cloth = { 60, 40, 66 }, ambient = { 78, 92, 110 }, haze = { 36, 44, 58 },
    },
    Slate = {
        stone = { 60, 62, 74 }, trim = { 92, 96, 112 }, metal = { 48, 50, 62 }, glow = { 128, 150, 255 },
        cloth = { 52, 54, 92 }, ambient = { 85, 89, 109 }, haze = { 42, 46, 66 },
    },
    Violet = {
        stone = { 58, 46, 78 }, trim = { 96, 80, 122 }, metal = { 46, 40, 62 }, glow = { 176, 92, 255 },
        cloth = { 78, 40, 120 }, ambient = { 97, 79, 129 }, haze = { 52, 30, 84 },
    },
    Storm = {
        stone = { 52, 60, 70 }, trim = { 86, 98, 110 }, metal = { 42, 48, 58 }, glow = { 112, 210, 255 },
        cloth = { 38, 64, 86 }, ambient = { 78, 92, 109 }, haze = { 38, 54, 70 },
    },
    Void = {
        stone = { 32, 30, 42 }, trim = { 58, 52, 76 }, metal = { 28, 26, 38 }, glow = { 216, 78, 255 },
        cloth = { 56, 22, 78 }, ambient = { 93, 82, 123 }, haze = { 24, 16, 38 },
    },
    Frostlight = {
        stone = { 88, 98, 112 }, trim = { 136, 150, 164 }, metal = { 66, 74, 88 }, glow = { 176, 236, 255 },
        cloth = { 74, 100, 132 }, ambient = { 95, 110, 130 }, haze = { 78, 98, 120 },
    },
    Moon = {
        stone = { 74, 78, 90 }, trim = { 116, 122, 136 }, metal = { 56, 60, 72 }, glow = { 196, 214, 255 },
        cloth = { 54, 62, 98 }, ambient = { 84, 91, 118 }, haze = { 56, 64, 88 },
    },
    Candle = {
        stone = { 78, 66, 56 }, trim = { 126, 106, 82 }, metal = { 62, 54, 46 }, glow = { 255, 206, 120 },
        cloth = { 112, 32, 38 }, ambient = { 103, 87, 74 }, haze = { 68, 50, 34 },
    },
    Mourning = {
        stone = { 44, 42, 48 }, trim = { 78, 74, 82 }, metal = { 38, 36, 42 }, glow = { 226, 182, 120 },
        cloth = { 30, 28, 38 }, ambient = { 91, 88, 100 }, haze = { 38, 34, 42 },
    },
    Bone = {
        stone = { 122, 114, 102 }, trim = { 158, 150, 134 }, metal = { 78, 72, 66 }, glow = { 255, 226, 168 },
        cloth = { 108, 78, 60 }, ambient = { 114, 106, 95 }, haze = { 96, 88, 74 },
    },
    Dawnless = {
        stone = { 50, 46, 66 }, trim = { 108, 90, 72 }, metal = { 52, 46, 54 }, glow = { 255, 178, 84 },
        cloth = { 92, 32, 72 }, ambient = { 92, 84, 115 }, haze = { 46, 32, 58 },
    },
}

return table.freeze(moods)
