--!strict
-- A painted icon in a slot, with the drawn one under it until Roblox has the picture.
export type Picture = { image: ImageLabel, show: (number?) -> () }
export type Shelf = {
    -- Loads pictures before they are needed. Does not wait.
    want: (assets: { number }) -> (),
    isThere: (asset: number) -> boolean,
    onChange: (fn: () -> ()) -> (),
}

local function source(asset: number): string
    return "rbxassetid://" .. string.format("%.0f", asset)
end

-- `load` answers for each picture whether it came.
local function newShelf(load: (assets: { number }, done: (asset: number, isThere: boolean) -> ()) -> ()): Shelf
    local states: { [number]: ("Coming" | "There")? } = {}
    local listeners: { () -> () } = {}
    return {
        want = function(assets)
            local missing: { number } = {}
            for _, asset in assets do
                if not states[asset] then
                    states[asset] = "Coming"
                    table.insert(missing, asset)
                end
            end
            if #missing == 0 then
                return
            end
            load(missing, function(asset, isThere)
                -- One that did not come is asked for again the next time.
                states[asset] = if isThere then "There" else nil
                for _, listener in listeners do
                    listener()
                end
            end)
        end,
        isThere = function(asset)
            return states[asset] == "There"
        end,
        onChange = function(fn)
            table.insert(listeners, fn)
        end,
    }
end

-- All slots share what is loaded.
local shared = newShelf(function(assets, done)
    -- Asked by address alone, Roblox answers "Failure" even for a picture that it has (seen in Studio). An image gets the truth.
    local wanted: { Instance }, numbers = {}, {} :: { [string]: number }
    for _, asset in assets do
        local image = Instance.new("ImageLabel")
        image.Image = source(asset)
        table.insert(wanted, image)
        numbers[source(asset)] = asset
    end
    task.spawn(function()
        local answered: { [number]: boolean } = {}
        pcall(function()
            game:GetService("ContentProvider"):PreloadAsync(wanted, function(id: string, status: Enum.AssetFetchStatus)
                local asset = numbers[id]
                if asset then
                    answered[asset] = true
                    done(asset, status == Enum.AssetFetchStatus.Success)
                end
            end)
        end)
        for _, asset in assets do
            if not answered[asset] then
                done(asset, false)
            end
        end
    end)
end)

local function bind(image: ImageLabel, fallback: GuiObject?, shelf: Shelf): (number?) -> ()
    local selected: number? = nil
    local function refresh()
        local isThere = selected ~= nil and shelf.isThere(selected)
        image.Visible = isThere
        if fallback then
            fallback.Visible = not isThere
        end
    end
    shelf.onChange(refresh)
    refresh()
    return function(asset: number?)
        if selected == asset then
            return
        end
        selected = asset
        if asset then
            image.Image = source(asset)
            shelf.want({ asset })
        end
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
    return { image = image, show = bind(image, fallback, shared) }
end

return table.freeze({ new = new, bind = bind, newShelf = newShelf, want = shared.want })
