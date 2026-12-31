--!strict
-- A single listener per slot. A late signal always checks the current picture.
export type Picture = { image: ImageLabel, show: (number?) -> () }

local function bind(image: ImageLabel, fallback: GuiObject?): (number?) -> ()
    local selected: number? = nil
    local function refresh()
        local loaded = selected ~= nil and image.IsLoaded
        image.ImageTransparency = if loaded then 0 else 1
        if fallback then
            fallback.Visible = not loaded
        end
    end
    image:GetPropertyChangedSignal("IsLoaded"):Connect(refresh)
    refresh()
    return function(asset: number?)
        if selected == asset then return end
        selected = asset
        image.Image = if asset then "rbxassetid://" .. string.format("%.0f", asset) else ""
        refresh()
    end
end

local function new(parent: GuiObject, fallback: GuiObject?): Picture
    local image = Instance.new("ImageLabel")
    image.Name = "PowerPicture"
    image.BackgroundTransparency = 1
    image.ScaleType = Enum.ScaleType.Fit
    image.Active = false
    image.Parent = parent
    return { image = image, show = bind(image, fallback) }
end

return table.freeze({ new = new, bind = bind })
