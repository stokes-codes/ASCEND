--!strict
-- What makes every floor its own room: a shape, one large landmark, the cover to fight around and a mood of light.
-- Joshua, 2026-12-30: every floor has to feel new, and mixing pieces that exist is fine.
-- Fixed rules, no dice: a floor is the same room for everybody. tests/room_mix.luau proves that no two are alike.
-- PROVISIONAL: the names. Gemini's pieces follow them.
local WholeRooms = require("./WholeRooms")

export type Mix = {
    realm: number,
    layout: string,
    mirrored: boolean,
    landmark: string,
    cover: string,
    mood: string,
}

local FIRST, TOP, REALM = 6, 100, 25

local LAYOUTS = table.freeze({
    "LongHall", "Cross", "Pillars", "TwoLevels", "Ring", "SplitWall", "Courtyard", "Diagonal", "Narrows", "Arena",
})
local COVERS = table.freeze({ "Scattered", "Rows", "Corners", "Centre" })

-- One list per realm: Ashen Forge, Crimson Abyss, Shattered Realm, Fallen Kingdom.
local LANDMARKS = table.freeze({
    table.freeze({ "ColdFurnace", "HangingBell", "SlagFall", "FallenCrane", "PrayerWall" }),
    table.freeze({ "GreatMirror", "ShardTree", "DrownedOrgan", "GlassBridge", "RedWindow", "CrimsonFont", "FallenRose", "VeiledThrone" }),
    table.freeze({
        "FloatingArch", "SplitStair", "HaltedClock", "MasonColossus", "RiftWell", "FallenViaduct", "MonolithAltar", "PlumblineFrame", "RiftObelisk",
    }),
    table.freeze({ "EmptyThrone", "TornBanners", "RoyalTomb", "BrokenCrown", "LastGate", "FallenColonnade", "HeraldicArch" }),
})
local MOODS = table.freeze({
    table.freeze({ "Ember", "Soot", "Slag", "Kiln", "Ash" }),
    table.freeze({ "Wine", "Rose", "Dusk", "Garnet", "Tide" }),
    table.freeze({ "Slate", "Violet", "Storm", "Void", "Frostlight" }),
    table.freeze({ "Moon", "Candle", "Mourning", "Bone", "Dawnless" }),
})

local function of(floor: number): Mix?
    if floor < FIRST or floor > TOP or floor % 1 ~= 0 then
        return nil
    end
    local realm = math.ceil(floor / REALM)
    -- The steps since the realm began, and how often all shapes went by.
    local first = math.max(FIRST, (realm - 1) * REALM + 1)
    local step = floor - first
    local mood = MOODS[realm][(step * 2 + step // #LAYOUTS) % #MOODS[realm] + 1]
    local whole = WholeRooms[floor]
    if whole then
        -- Gemini made this room in one piece, for a boss or for this floor.
        return { realm = realm, layout = whole.asset, mirrored = false, landmark = whole.asset, cover = "Open", mood = mood }
    end
    -- The mixed ones go on where the last one was, their shapes even from realm to realm.
    local mixed = floor - FIRST
    for below = FIRST, floor - 1 do
        if WholeRooms[below] then
            mixed -= 1
            step -= if below >= first then 1 else 0
        end
    end
    local round = step // #LAYOUTS
    return {
        realm = realm,
        layout = LAYOUTS[mixed % #LAYOUTS + 1],
        mirrored = round % 2 == 1,
        -- Moves on by one each time the shapes start again: a shape never comes back round the same landmark.
        landmark = LANDMARKS[realm][(step + round) % #LANDMARKS[realm] + 1],
        cover = COVERS[(step + round) % #COVERS + 1],
        mood = mood,
    }
end

return table.freeze({ layouts = LAYOUTS, covers = COVERS, landmarks = LANDMARKS, moods = MOODS, of = of })
