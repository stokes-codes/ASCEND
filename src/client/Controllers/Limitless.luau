--!strict
-- Limitless on this screen: the power before the first wave, the waves with the attacks they open, and the result. The server
-- writes all of it on the player; TeamController calls refresh.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local GearPanel = require(script.Parent.Parent.UI.GearPanel)
local PowerChoice = require(script.Parent.Parent.UI.PowerChoice)
local PowerIcons = require(script.Parent.Parent.Art.PowerIcons)
local Skills = require(ReplicatedStorage.ASCEND.Skills)
local Theme = require(script.Parent.Parent.UI.Slice0UITheme)
local WavePanel = require(script.Parent.Parent.UI.WavePanel)

-- What the buttons between waves do.
export type Actions = { again: () -> (), shop: () -> (), goOn: () -> (), choosePower: (powerId: string) -> () }
export type Handle = { refresh: (isFree: boolean, isShopping: boolean) -> (), hasResult: () -> boolean, isChoosing: () -> boolean }
-- How long a new attack is explained.
local FRESH_SECONDS = 8

local function optionsOf(): { PowerChoice.Option }
    local options: { PowerChoice.Option } = {}
    for index, powerId in Skills.powers do
        local attacks: { string } = {}
        for at, actionId in Skills.order do
            local skill = Skills.get(powerId, actionId)
            attacks[at] = if skill then skill.name else ""
        end
        local icon = PowerIcons.icons[powerId]
        options[index] = {
            id = powerId, line = PowerChoice.lines[powerId] or "", attacks = attacks, color = GearPanel.powerColors[powerId],
            icon = if icon then icon.ready else nil,
        }
    end
    return options
end

-- The attacks of a power with the buttons of the device in the player's hands.
local function attacksOf(powerId: string?): { WavePanel.Attack }
    local kind = Theme.inputKind(UserInputService:GetLastInputType().Name)
    local attacks: { WavePanel.Attack } = {}
    for _, actionId in Skills.order do
        local skill = Skills.get(powerId, actionId)
        if skill then
            table.insert(attacks, { name = skill.name, line = skill.line, key = Theme.keybindLabel(actionId, kind) })
        end
    end
    return attacks
end

local function start(playerGui: Instance, actions: Actions): Handle
    local player = Players.LocalPlayer
    -- The run whose result was closed, and the one whose result is open.
    local read: string?, open: string? = nil, nil
    -- The wave that the player does not want to wait for.
    local ready: number? = nil
    local cameAt: number?, last: number? = nil, nil
    -- How many attacks were open the last time, and since when it is one more.
    local known, freshSince = 0, 0
    local choice = PowerChoice.new(playerGui, optionsOf(), Skills.everyWaves, actions.choosePower)
    local panel: WavePanel.Handle
    local function dismiss()
        read, open = open, nil
        panel.hideSummary()
    end
    panel = WavePanel.new(playerGui, {
        again = function()
            dismiss()
            actions.again()
        end,
        close = dismiss,
        shop = actions.shop,
        goOn = function()
            ready = tonumber(player:GetAttribute("Wave"))
            actions.goOn()
        end,
    })

    local function getStatus(): WavePanel.Status?
        local number, startedAt = tonumber(player:GetAttribute("Wave")), tonumber(player:GetAttribute("WaveStart"))
        if not number or not startedAt then
            return nil
        end
        return {
            number = number, startedAt = startedAt, kind = tostring(player:GetAttribute("WaveKind")),
            isBreak = player:GetAttribute("WaveBreak") == true,
            isChoosing = player:GetAttribute("WaveChoosing") == true, skills = tonumber(player:GetAttribute("WaveSkills")),
            power = player:GetAttribute("WavePower") :: any,
            nextAt = tonumber(player:GetAttribute("WaveAt")), kills = tonumber(player:GetAttribute("WaveKills")) or 0,
        }
    end

    return {
        -- Whether the result of a run is on the screen.
        hasResult = function(): boolean
            return open ~= nil
        end,
        -- Whether the powers are on the screen.
        isChoosing = function(): boolean
            return choice.isOpen()
        end,
        -- `isFree`: the player stands in the Sanctuary with nothing else open.
        refresh = function(isFree, isShopping)
            local status, now = getStatus(), Workspace:GetServerTimeNow()
            local skills = if status then status.skills or 0 else 0
            if skills ~= known then
                freshSince = if skills > known then now else 0
                known = skills
            end
            if status and status.isChoosing and skills == 0 then
                local limit = tonumber(player:GetAttribute("WaveChooseBy"))
                choice.show(if limit then limit - now else nil)
            else
                choice.hide()
            end
            if status then
                if status.nextAt or status.isChoosing then
                    cameAt = nil
                elseif last ~= status.number or not cameAt then
                    last, cameAt = status.number, now
                end
                panel.show(WavePanel.chipText(status, now), WavePanel.bannerText(status, now, cameAt), status.kind ~= "Wave" and not status.isBreak)
                panel.showHint(if isShopping then nil
                    else WavePanel.hintText(status, attacksOf(status.power), Skills.everyWaves, now - freshSince < FRESH_SECONDS))
                if status.isBreak and not isShopping then
                    panel.showBreak(ready == status.number)
                else
                    panel.hideBreak()
                end
            else
                last, cameAt = nil, nil
                panel.hide()
                panel.hideBreak()
            end
            local summary = WavePanel.parse(player:GetAttribute("WaveResult"))
            if summary and isFree and not status and summary.runId ~= read and open == nil then
                open = summary.runId
                panel.showSummary(summary)
            elseif open and not isFree then
                -- Something else took the screen. The result comes back after it.
                open = nil
                panel.hideSummary()
            end
        end,
    }
end

return table.freeze({ start = start })
