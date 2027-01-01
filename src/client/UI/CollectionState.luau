--!strict
-- Inventory comes from the same owner snapshot as the shop. Never predict an equip.
export type Tab = "Armor" | "Swords"
export type Item = { id: string, name: string }
export type View = { owned: { [string]: boolean }, worn: string?, sword: string?, pending: string? }
export type Status = "Locked" | "Owned" | "Equipped" | "Equipping"

local function status(tab: Tab, id: string, view: View): (Status, boolean)
    if view.owned[id] ~= true then return "Locked", false end
    if id == (if tab == "Armor" then view.worn else view.sword) then return "Equipped", false end
    if view.pending == id then return "Equipping", false end
    return "Owned", view.pending == nil
end

-- Retain the shop's initial order, then append earned sets without a shop offer.
local function armorOrder(armor: { [string]: Item }, offered: { string }): { Item }
    local result: { Item } = {}
    local seen: { [string]: boolean } = {}
    for _, id in offered do
        if armor[id] and not seen[id] then
            table.insert(result, armor[id])
            seen[id] = true
        end
    end
    local rest: { string } = {}
    for id in armor do
        if not seen[id] then table.insert(rest, id) end
    end
    table.sort(rest)
    for _, id in rest do table.insert(result, armor[id]) end
    return result
end

-- Use the existing header's horizontal bounds, keeping the Gold and Close slots clear.
local function tabWidth(left: number, right: number): number
    return math.min(146, math.floor((right - left - 16) / 4))
end

return table.freeze({ status = status, armorOrder = armorOrder, tabWidth = tabWidth })
