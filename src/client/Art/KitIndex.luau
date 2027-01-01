--!strict
-- Finds one of Gemini's uploaded models by its name. The data is in Kits, written by tools/kits/gen.py. No Roblox instances.
-- `tint` is laid over the texture of `surface`.
export type Look = { surface: string?, tint: { number }?, color: { number }?, glow: boolean?, metal: boolean? }
export type Piece = { mesh: number, look: string, at: { number }, size: { number } }
export type Kit = { looks: { [string]: Look }, assets: { [string]: { [string]: Piece } } }

local Finishes = require("./Finishes")

local kits: { [string]: Kit } = {
    Shop = require("./Kits/Shop"),
    Bastion = require("./Kits/Bastion"),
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

-- The same pieces with other colors, under a name of their own.
for name, finish in Finishes do
    local plain = found[finish.of]
    local pieces: { [string]: Piece }, looks: { [string]: Look } = {}, {}
    for place, piece in plain.pieces do
        local old, look = plain.looks[piece.look], `{piece.look}@{name}`
        looks[look] = if old.surface then { surface = old.surface, tint = finish.tint, glow = old.glow, metal = old.metal }
            else { color = if old.glow then finish.glow else finish.trim, glow = if finish.isPlain then nil else old.glow, metal = old.metal or finish.isPlain }
        local function scaled(p: { number }): { number }
            local size = finish.size
            return if size then { p[1] * size, p[2] * size, p[3] * size } else p
        end
        pieces[place] = { mesh = piece.mesh, look = look, at = scaled(piece.at), size = scaled(piece.size) }
    end
    found[name] = { pieces = pieces, looks = looks }
end

local function find(asset: string): Found?
    return found[asset]
end

return table.freeze({ kits = kits, finishes = Finishes, find = find })
