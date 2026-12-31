--!strict
-- Crates on this screen: what each can hold, the Gold, and the requests. Controllers/Store opens it out of the shop.
-- The server rolls. This only plays what came out.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LookPreview = require(script.Parent.Parent.Art.LookPreview)
local CratePanel = require(script.Parent.Parent.UI.CratePanel)
local ASCEND = ReplicatedStorage.ASCEND
local Goods = require(ASCEND.Crates)
local Store = require(ASCEND.Store)

-- Without an answer the button comes back.
local BUSY_SECONDS = 4

export type Handle = { open: () -> (), close: () -> (), isOpen: () -> boolean, refresh: () -> () }

local function rgb(color: { number }): Color3
    return Color3.fromRGB(color[1], color[2], color[3])
end

-- Nil when this server has no crates.
local function start(playerGui: Instance, network: Instance, actions: { owns: (id: string) -> boolean, wear: (id: string) -> (), back: () -> () }): Handle?
    local request, answer = network:FindFirstChild("CrateRequest"), network:FindFirstChild("CrateAnswer")
    local state, snapshot = network:FindFirstChild("StateChanged"), network:FindFirstChild("RequestSnapshot")
    if not request or not request:IsA("RemoteEvent") or not answer or not answer:IsA("RemoteEvent") then
        return nil
    end
    local passes: { [string]: Store.Pass } = {}
    for _, pass in Store.crated do
        passes[pass.id] = pass
    end
    local places: { [string]: number }, rarities: { { name: string, color: Color3 } } = {}, {}
    for index, rarity in Goods.rarities do
        places[rarity.id] = index
        rarities[index] = { name = rarity.id, color = rgb(rarity.color) }
    end
    local crates: { CratePanel.Crate } = {}
    for index, crate in Goods.crates do
        local odds: { { name: string, chance: string, color: Color3 } } = {}
        for place, rarity in rarities do
            odds[place] = { name = rarity.name, chance = Goods.percent(crate.odds[rarity.name]), color = rarity.color }
        end
        local rows: { CratePanel.Row } = {}
        for order, row in Goods.contents(crate, Store.crated) do
            rows[order] = {
                id = row.id, name = row.name, kind = Store.looks[row.id].slot, chance = Goods.percent(row.share), color = rarities[places[row.rarity]].color,
            }
        end
        crates[index] = { id = crate.id, name = crate.name, price = crate.price, main = rgb(crate.color), light = rgb(crate.light), odds = odds, rows = rows }
    end

    local gold: number? = nil
    local token, busyUntil = 0, 0
    local panel: CratePanel.Handle

    local function render()
        local owned: { [string]: boolean } = {}
        for id in passes do
            owned[id] = actions.owns(id)
        end
        panel.render(gold, owned, os.clock() < busyUntil)
    end

    panel = CratePanel.new(playerGui, crates, rarities, {
        open = function(id)
            local crate = Goods.crateById(id)
            if os.clock() < busyUntil or not crate or (gold and gold < crate.price) then
                return
            end
            token += 1
            busyUntil = os.clock() + BUSY_SECONDS
            request:FireServer({ id = id, token = token })
            task.delay(BUSY_SECONDS + 0.05, render)
            render()
        end,
        wear = actions.wear, back = actions.back,
        preview = function(id, parent)
            return LookPreview.show(Store.looks[passes[id].gives[1]], parent)
        end,
    })
    answer.OnClientEvent:Connect(function(result: any)
        if type(result) ~= "table" then
            return
        end
        if type(result.gold) == "number" then
            gold = result.gold
        end
        if result.token == token then
            busyUntil = 0
            local pass = if result.ok then passes[result.item] else nil
            if pass and panel.isOpen() then
                panel.reveal({ isNew = result.isNew == true, back = tonumber(result.back) or 0, item = pass.id, name = pass.name, rarity = places[result.rarity] })
            elseif not result.ok and panel.isOpen() then
                panel.refuse(if result.reason == "NotEnoughGold" then CratePanel.copy.short else CratePanel.copy.failed)
            end
        end
        render()
    end)
    if state and state:IsA("RemoteEvent") then
        state.OnClientEvent:Connect(function(update: any)
            if type(update) == "table" and type(update.gold) == "number" then
                gold = update.gold
                render()
            end
        end)
    end

    return {
        open = function()
            if gold == nil and snapshot and snapshot:IsA("RemoteEvent") then
                snapshot:FireServer()
            end
            render()
            panel.open()
        end,
        close = panel.close,
        isOpen = panel.isOpen,
        refresh = render,
    }
end

return table.freeze({ start = start })
