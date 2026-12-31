--!strict
-- Limitless on this screen. The server writes the wave and the result on the player; TeamController calls refresh.
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local WavePanel = require(script.Parent.Parent.UI.WavePanel)

export type Handle = { refresh: (isFree: boolean) -> () }

local function start(playerGui: Instance, again: () -> ()): Handle
    local player = Players.LocalPlayer
    -- The run whose result was closed, and the one whose result is open.
    local read: string?, open: string? = nil, nil
    local cameAt: number?, last: number? = nil, nil
    local panel: WavePanel.Handle
    local function dismiss()
        read, open = open, nil
        panel.hideSummary()
    end
    panel = WavePanel.new(playerGui, {
        again = function()
            dismiss()
            again()
        end,
        close = dismiss,
    })

    local function getStatus(): WavePanel.Status?
        local number, startedAt = tonumber(player:GetAttribute("Wave")), tonumber(player:GetAttribute("WaveStart"))
        if not number or not startedAt then
            return nil
        end
        return {
            number = number, startedAt = startedAt, kind = tostring(player:GetAttribute("WaveKind")),
            nextAt = tonumber(player:GetAttribute("WaveAt")), kills = tonumber(player:GetAttribute("WaveKills")) or 0,
        }
    end

    return {
        -- `isFree`: the player stands in the Sanctuary with nothing else open.
        refresh = function(isFree)
            local status, now = getStatus(), Workspace:GetServerTimeNow()
            if status then
                if status.nextAt then
                    cameAt = nil
                elseif last ~= status.number or not cameAt then
                    last, cameAt = status.number, now
                end
                panel.show(WavePanel.chipText(status, now), WavePanel.bannerText(status, now, cameAt), status.kind ~= "Wave")
            else
                last, cameAt = nil, nil
                panel.hide()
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
