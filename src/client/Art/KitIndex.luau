--!strict
-- Finds one of Gemini's uploaded models by its name. The data is in Kits, written by tools/kits/gen.py. No Roblox instances.
export type Look = { surface: string?, color: { number }?, glow: boolean?, metal: boolean? }
export type Piece = { mesh: number, look: string, at: { number }, size: { number } }
export type Kit = { looks: { [string]: Look }, assets: { [string]: { [string]: Piece } } }

local kits: { [string]: Kit } = {
    Shop = require("./Kits/Shop"),
    Cosmetics = require("./Kits/Cosmetics"),
    Armor = require("./Kits/Armor"),
    Weapons = require("./Kits/Weapons"),
    Details = require("./Kits/Details"),
    Kits = require("./Kits/Kits"),
    Bossrooms = require("./Kits/Bossrooms"),
    Depths = require("./Kits/Depths"),
    Crimson = require("./Kits/Crimson"),
    Shattered = require("./Kits/Shattered"),
    Fallen = require("./Kits/Fallen"),
}

type Found = { pieces: { [string]: Piece }, looks: { [string]: Look } }
local found: { [string]: Found } = {}
for _, kit in kits do
    for asset, pieces in kit.assets do
        found[asset] = { pieces = pieces, looks = kit.looks }
    end
end

local function find(asset: string): Found?
    return found[asset]
end

return table.freeze({ kits = kits, find = find })
