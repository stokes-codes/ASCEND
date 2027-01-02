--!strict
-- Listens for server-replicated BoonOffer / BoonActive attributes, presents the ART-16 V3
-- collectible card picker without colliding with the Shop or Limitless starter power screen,
-- supports [1]/[2]/[3] keyboard shortcuts + tap/click + gamepad selection, and sends PickBoon.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Boons = require(ReplicatedStorage.ASCEND.Boons)
local BoonCardPicker = require(script.Parent.Parent.UI.BoonCardPicker)
local FinalBlow = require(script.Parent.Parent.Effects.FinalBlow)
local FinishMotion = require(script.Parent.Parent.Effects.FinishMotion)

export type Handle = {
    refresh: (isShopping: boolean, isChoosingPower: boolean) -> (),
    isOpen: () -> boolean,
}

local function start(playerGui: Instance): Handle
    local player = Players.LocalPlayer
    local lastSentOffer: string? = nil
    local lastShopping, lastChoosing = false, false
    local lastSeenOfferId: string? = nil
    local offerArrivedAt: number? = nil
    local waitingFinalBlow = false

    local function isFinalKillOrSceneActive(): boolean
        if FinalBlow.isPlaying() then
            return true
        end
        if playerGui:FindFirstChild("ASCENDFinalBlow") ~= nil then
            return true
        end
        local camera = Workspace.CurrentCamera
        if camera ~= nil and camera.CameraType == Enum.CameraType.Scriptable then
            return true
        end
        if not GuiService.ReducedMotionEnabled and offerArrivedAt ~= nil then
            if (os.clock() - offerArrivedAt) < (FinishMotion.SECONDS + 0.15) then
                return true
            end
        end
        return false
    end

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
        if offer then
            if offer.offerId ~= lastSeenOfferId then
                lastSeenOfferId = offer.offerId
                offerArrivedAt = os.clock()
            end
        else
            lastSeenOfferId = nil
            offerArrivedAt = nil
        end
        if offer and offer.offerId ~= lastSentOffer and not isShopping and not isChoosingPower then
            if isFinalKillOrSceneActive() then
                picker.hideOffer()
                if not waitingFinalBlow then
                    waitingFinalBlow = true
                    task.spawn(function()
                        while player:GetAttribute("BoonOffer") ~= nil and isFinalKillOrSceneActive() do
                            task.wait(0.05)
                        end
                        waitingFinalBlow = false
                        refresh(lastShopping, lastChoosing)
                    end)
                end
            else
                picker.showOffer(offer)
            end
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
