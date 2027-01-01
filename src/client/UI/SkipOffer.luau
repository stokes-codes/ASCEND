--!strict
-- The button that skips a floor for Robux. Small and at the edge, and only there while the server allows it.
local Offer = {}

export type Rect = { x: number, y: number, w: number, h: number }
export type Price = { credits: number, isFree: boolean, price: number? }
export type Handle = { show: (offer: Price?) -> () }

local EDGE = 8

-- Under the button of FloorPanel.
function Offer.measure(_width: number, height: number): Rect
    return { x = EDGE, y = math.floor(height * 0.32) + 40 + EDGE, w = 96, h = 46 }
end

function Offer.text(offer: Price): string
    local second = if offer.credits > 0 then `{offer.credits} left` elseif offer.isFree then "Free test"
        elseif offer.price then `{offer.price} Robux` else "Robux"
    return "Skip floor\n" .. second
end

function Offer.new(playerGui: Instance, onPress: () -> ()): Handle
    local Theme = require(script.Parent.Slice0UITheme)
    local gui = Instance.new("ScreenGui")
    gui.Name, gui.ResetOnSpawn, gui.DisplayOrder, gui.Enabled = "ASCENDSkip", false, 39, false
    gui.Parent = playerGui
    local button = Instance.new("TextButton")
    button.Name = "Skip"
    Theme.styleButton(button)
    button.TextSize, button.TextWrapped = 14, true
    button.Parent = gui
    button.Activated:Connect(function()
        onPress()
    end)
    local function place()
        local rect = Offer.measure(gui.AbsoluteSize.X, gui.AbsoluteSize.Y)
        button.Position, button.Size = UDim2.fromOffset(rect.x, rect.y), UDim2.fromOffset(rect.w, rect.h)
    end
    gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
    place()
    return {
        show = function(offer: Price?)
            gui.Enabled = offer ~= nil
            if offer then
                button.Text = Offer.text(offer)
            end
        end,
    }
end

return table.freeze(Offer)
