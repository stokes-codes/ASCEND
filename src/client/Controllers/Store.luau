--!strict
-- The Robux shop on this screen: what is for sale, its price, and the requests. TeamController opens it.
-- The server decides who owns and wears what, and writes it on the player.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LookPreview = require(script.Parent.Parent.Art.LookPreview)
local Cosmetics = require(script.Parent.Parent.Effects.Cosmetics)
local Crates = require(script.Parent.Crates)
local StorePanel = require(script.Parent.Parent.UI.StorePanel)
local Goods = require(ReplicatedStorage.ASCEND.Store)

local REMOTE_TIMEOUT = 10
-- Without an answer the button comes back.
local BUSY_SECONDS = 3

export type Handle = { isThere: () -> boolean, open: () -> (), close: () -> (), isOpen: () -> boolean }

local function rgb(color: { number }): Color3
    return Color3.fromRGB(color[1], color[2], color[3])
end

local function start(playerGui: Instance): Handle
    local player = Players.LocalPlayer
    local request: RemoteEvent? = nil
    local isFree = false
    local prices: { [string]: number } = {}
    local busy: { [string]: number } = {}
    local panel: StorePanel.Handle
    local crates: Crates.Handle? = nil

    local function owns(id: string): boolean
        local owned = player:GetAttribute("OwnedPasses")
        return type(owned) == "string" and table.find(string.split(owned, ","), id) ~= nil
    end
    -- Everything of this item that no other item has replaced counts, as long as something is left.
    local function wears(pass: Goods.Pass): boolean
        if pass.gear then
            return player:GetAttribute("Worn" .. Goods.lookOf(pass).slot) == pass.gear
        end
        for _, look in pass.gives do
            if player:GetAttribute("Look" .. Goods.looks[look].slot) == look then
                return true
            end
        end
        return false
    end
    local function render()
        local states: { [string]: StorePanel.State } = {}
        for _, pass in Goods.all do
            -- A look out of a crate has a card once somebody has it.
            if (if pass.rarity then owns(pass.id) else pass.passId ~= 0 or isFree or pass.floor ~= nil) then
                states[pass.id] = {
                    isOwned = owns(pass.id), isWorn = wears(pass), isFree = pass.passId == 0, price = prices[pass.id], floor = pass.floor, isGear = pass.gear ~= nil,
                    isBusy = os.clock() < (busy[pass.id] or 0),
                }
            end
        end
        panel.render(states)
    end

    local items: { StorePanel.Item } = {}
    for _, pass in Goods.all do
        local first = Goods.lookOf(pass)
        table.insert(items, {
            id = pass.id, name = pass.name, line = pass.line, main = rgb(first.main), core = rgb(first.core),
            kinds = if #pass.gives > 1 then "VIP" else first.slot, picture = pass.picture,
        })
    end
    panel = StorePanel.new(playerGui, items, Goods.art, function(id)
        local remote = request
        if not remote or os.clock() < (busy[id] or 0) then
            return
        end
        for _, pass in Goods.all do
            if pass.id == id and (owns(id) or not (pass.floor or pass.rarity)) then
                busy[id] = os.clock() + BUSY_SECONDS
                remote:FireServer({ action = if not owns(id) then "Buy" elseif wears(pass) then "TakeOff" else "Wear", id = id })
                task.delay(BUSY_SECONDS + 0.05, render)
                render()
            end
        end
    end, function(id, parent)
        for _, pass in Goods.all do
            if pass.id == id then
                return LookPreview.show(Goods.lookOf(pass), parent)
            end
        end
        return false
    end, function()
        if crates then
            panel.close()
            crates.open()
        end
    end)

    local function onServer()
        table.clear(busy)
        render()
        if crates then
            crates.refresh()
        end
    end
    player:GetAttributeChangedSignal("OwnedPasses"):Connect(onServer)
    for _, slot in Goods.slots do
        player:GetAttributeChangedSignal("Look" .. slot):Connect(onServer)
    end
    for _, name in { "WornSword", "WornArmor" } do
        player:GetAttributeChangedSignal(name):Connect(onServer)
    end
    MarketplaceService.PromptGamePassPurchaseFinished:Connect(onServer)

    task.spawn(function()
        local ascend = ReplicatedStorage:WaitForChild("ASCEND", REMOTE_TIMEOUT)
        local network = ascend and ascend:WaitForChild("Network", REMOTE_TIMEOUT)
        -- The folder arrives complete, so a remote that is missing now is not coming.
        local remote = network and network:WaitForChild("StoreRequest", 2)
        if not network or not remote or not remote:IsA("RemoteEvent") then
            return
        end
        isFree = network:GetAttribute("StoreFree") == true
        request = remote
        Cosmetics.start(Goods.looks, Goods.slots)
        crates = Crates.start(playerGui, network, {
            owns = owns,
            wear = function(id)
                remote:FireServer({ action = "Wear", id = id })
            end,
            back = function()
                render()
                panel.open()
            end,
        })
        panel.setCrates(crates ~= nil)
        render()
        for _, pass in Goods.passes do
            if pass.passId ~= 0 then
                task.spawn(function()
                    -- Asked on this screen, because Roblox can give every player their own price.
                    local ran, info = pcall(function(): any
                        return MarketplaceService:GetProductInfoAsync(pass.passId, Enum.InfoType.GamePass)
                    end)
                    if ran and type(info) == "table" and type(info.PriceInRobux) == "number" then
                        prices[pass.id] = info.PriceInRobux
                        render()
                    end
                end)
            end
        end
    end)

    return {
        isThere = function()
            if not request then
                return false
            elseif crates then
                return true
            end
            for _, pass in Goods.passes do
                if pass.passId ~= 0 or isFree then
                    return true
                end
            end
            return false
        end,
        open = function()
            render()
            panel.open()
        end,
        close = function()
            panel.close()
            if crates then
                crates.close()
            end
        end,
        isOpen = function()
            return panel.isOpen() or (crates ~= nil and crates.isOpen())
        end,
    }
end

return table.freeze({ start = start })
