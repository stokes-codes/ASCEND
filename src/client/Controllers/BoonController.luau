--!strict
-- Listens for server-replicated BoonOffer / BoonActive attributes, presents the ART-16 V3
-- collectible card picker without colliding with the Shop or Limitless starter power screen,
-- supports [1]/[2]/[3] keyboard shortcuts + tap/click + gamepad selection, and sends PickBoon.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Boons = require(ReplicatedStorage.ASCEND.Boons)
local BoonCardPicker = require(script.Parent.Parent.UI.BoonCardPicker)

export type Handle = {
    refresh: (isShopping: boolean, isChoosingPower: boolean) -> (),
    isOpen: () -> boolean,
}

local function start(playerGui: Instance): Handle
    local player = Players.LocalPlayer
    local lastSentOffer: string? = nil
    local lastShopping, lastChoosing = false, false

    local function sendPick(payload: { [string]: any })
        local ascend = ReplicatedStorage:FindFirstChild("ASCEND")
        local network = ascend and ascend:FindFirstChild("Network")
        local remote = network and network:FindFirstChild("PickBoon")
        if remote and remote:IsA("RemoteEvent") then
            remote:FireServer(payload)
        end
    end

    local picker: BoonCardPicker.Handle
    picker = BoonCardPicker.new(playerGui, function(offerId: string, boonId: Boons.BoonId)
        if lastSentOffer == offerId then
            return
        end
        lastSentOffer = offerId
        picker.hideOffer()
        sendPick({ offerId = offerId, boonId = boonId })
    end, function(offerId: string)
        if lastSentOffer == offerId then
            return
        end
        lastSentOffer = offerId
        picker.hideOffer()
        sendPick({ offerId = offerId, dismiss = true })
    end)

    local function refresh(isShopping: boolean, isChoosingPower: boolean)
        lastShopping, lastChoosing = isShopping, isChoosingPower
        local offer = Boons.decodeOffer(player:GetAttribute("BoonOffer"))
        local active = Boons.decodeActive(player:GetAttribute("BoonActive"))
        if active then
            picker.showActive(active)
        else
            picker.hideActive()
        end
        if offer and offer.offerId ~= lastSentOffer and not isShopping and not isChoosingPower then
            picker.showOffer(offer)
        else
            picker.hideOffer()
        end
    end

    player:GetAttributeChangedSignal("BoonOffer"):Connect(function()
        local raw = player:GetAttribute("BoonOffer")
        if raw == nil then
            lastSentOffer = nil
        end
        refresh(lastShopping, lastChoosing)
    end)
    player:GetAttributeChangedSignal("BoonActive"):Connect(function()
        picker.showActive(Boons.decodeActive(player:GetAttribute("BoonActive")))
    end)

    UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
        if processed or UserInputService:GetFocusedTextBox() or not picker.isOpen() then
            return
        end
        if input.KeyCode == Enum.KeyCode.One then
            picker.pickIndex(1)
        elseif input.KeyCode == Enum.KeyCode.Two then
            picker.pickIndex(2)
        elseif input.KeyCode == Enum.KeyCode.Three then
            picker.pickIndex(3)
        end
    end)

    return {
        refresh = refresh,
        isOpen = picker.isOpen,
    }
end

return table.freeze({ start = start })
