--!strict
-- What the Robux shop sells. Looks only: nothing here changes a fight, and nothing is random.
-- Everything is a Roblox game pass, so Roblox remembers who owns it. Joshua makes the passes and sets the prices.
-- `passId` is 0 until then: a live game does not show the item, a test place gives it away. Names and colors are proposals.
export type Look = { slot: string, main: { number }, core: { number } }
export type Pass = { id: string, name: string, line: string, passId: number, picture: number, gives: { string } }
export type Art = { header: number, cardBack: number, vipRibbon: number }

local slots = table.freeze({ "Cape", "Halo", "Aura", "Trail", "Sword" })

local looks: { [string]: Look } = {
    VipCape = { slot = "Cape", main = { 74, 24, 128 }, core = { 214, 150, 255 } },
    VipHalo = { slot = "Halo", main = { 190, 120, 255 }, core = { 240, 220, 255 } },
    VipAura = { slot = "Aura", main = { 150, 80, 255 }, core = { 226, 196, 255 } },
    VipSword = { slot = "Sword", main = { 58, 30, 92 }, core = { 206, 140, 255 } },
    FrostCape = { slot = "Cape", main = { 38, 92, 140 }, core = { 170, 232, 255 } },
    FrostTrail = { slot = "Trail", main = { 90, 180, 240 }, core = { 226, 248, 255 } },
    FrostSword = { slot = "Sword", main = { 70, 120, 160 }, core = { 170, 236, 255 } },
    RoseCape = { slot = "Cape", main = { 110, 16, 44 }, core = { 255, 120, 160 } },
    RoseTrail = { slot = "Trail", main = { 226, 60, 110 }, core = { 255, 196, 214 } },
    RoseSword = { slot = "Sword", main = { 96, 20, 40 }, core = { 255, 104, 146 } },
}

local passes: { Pass } = {
    { id = "Vip", name = "VIP", line = "Cape, halo, aura and sword look.", passId = 0, picture = 0, gives = { "VipCape", "VipHalo", "VipAura", "VipSword" } },
    { id = "FrostCape", name = "Winterglass Cape", line = "A cape of pale blue ice.", passId = 0, picture = 0, gives = { "FrostCape" } },
    { id = "FrostTrail", name = "Winterglass Trail", line = "Cold light follows your steps.", passId = 0, picture = 0, gives = { "FrostTrail" } },
    { id = "FrostSword", name = "Winterglass Blade", line = "Any sword you hold turns to ice.", passId = 0, picture = 0, gives = { "FrostSword" } },
    { id = "RoseCape", name = "Thornrose Cape", line = "A deep red cape with a bright hem.", passId = 0, picture = 0, gives = { "RoseCape" } },
    { id = "RoseTrail", name = "Thornrose Trail", line = "Rose light follows your steps.", passId = 0, picture = 0, gives = { "RoseTrail" } },
    { id = "RoseSword", name = "Thornrose Blade", line = "Any sword you hold turns to rose.", passId = 0, picture = 0, gives = { "RoseSword" } },
}

-- The shop's own pictures. Like `picture` above: Gemini paints them, and 0 means not uploaded yet, so a plain look stays.
local art: Art = { header = 0, cardBack = 0, vipRibbon = 0 }

return table.freeze({ art = art, slots = slots, looks = table.freeze(looks), passes = table.freeze(passes) })
