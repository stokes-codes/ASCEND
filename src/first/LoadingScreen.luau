--!strict
-- The loading screen: the Forsaken Tower at night. Its windows light from the gate up and the view climbs with them.
-- Everything is drawn from plain parts and frames, so it stands there before anything is downloaded.
local Look = require("./LoadingLook")
local Tower = require("./LoadingTower")

local Screen = {}

-- Takes the state every frame, and how much of the screen is still there.
export type Handle = { step: (state: Look.State, lift: Look.Lift) -> (), close: () -> () }

local ORDER = 120
local EMBERS, STARS = 26, 46
local FIELD = 50
-- The fonts of the menus (Slice0UITheme), which is not here yet when this runs.
local TITLE_FONT, TEXT_FONT = Enum.Font.GrenzeGotisch, Enum.Font.BuilderSansMedium
local NIGHT, VIOLET, LILAC = Color3.fromRGB(10, 6, 20), Color3.fromRGB(104, 58, 168), Color3.fromRGB(218, 194, 248)
local IVORY, SILVER, EMBER = Color3.fromRGB(240, 234, 220), Color3.fromRGB(182, 176, 190), Color3.fromRGB(255, 132, 52)
-- Neon comes out much brighter and yellower here than it is written.
local UNLIT, LIT = Color3.fromRGB(20, 14, 32), Color3.fromRGB(222, 98, 44)
local COLORS = table.freeze({
    Stone = Color3.fromRGB(74, 62, 98), Trim = Color3.fromRGB(104, 90, 132), Roof = Color3.fromRGB(54, 40, 84),
    Window = UNLIT, Gate = Color3.fromRGB(190, 120, 255),
}) :: { [string]: Color3 }

type Mote = { frame: Frame, x: number, y: number, speed: number, sway: number, phase: number }

local function keys(points: { { number } }): NumberSequence
    local list: { NumberSequenceKeypoint } = {}
    for _, point in points do
        table.insert(list, NumberSequenceKeypoint.new(point[1], point[2]))
    end
    return NumberSequence.new(list)
end

local function fromVec(vec: { number }): Vector3
    return Vector3.new(vec[1], vec[2], vec[3])
end

function Screen.new(playerGui: Instance, reduced: boolean): Handle
    local gui = Instance.new("ScreenGui")
    gui.Name, gui.IgnoreGuiInset, gui.ResetOnSpawn, gui.DisplayOrder = "ASCENDCurtain", true, false, ORDER
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

    -- What is on the screen, and how see-through it is at rest. All of it leaves together.
    local faded: { { item: any, property: string, rest: number } } = {}
    local function fades(item: any, property: string, rest: number)
        item[property] = rest
        table.insert(faded, { item = item, property = property, rest = rest })
    end

    local function box(name: string, color: Color3, clear: number, layer: number): Frame
        local frame = Instance.new("Frame")
        frame.Name, frame.BackgroundColor3, frame.BorderSizePixel, frame.ZIndex = name, color, 0, layer
        fades(frame, "BackgroundTransparency", clear)
        frame.Parent = gui
        return frame
    end
    local function gradient(frame: Frame, rotation: number, colors: ColorSequence?, clear: NumberSequence?)
        local item = Instance.new("UIGradient")
        item.Rotation = rotation
        if colors then
            item.Color = colors
        end
        if clear then
            item.Transparency = clear
        end
        item.Parent = frame
    end
    local function round(frame: Frame)
        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(1, 0)
        corner.Parent = frame
        frame.AnchorPoint = Vector2.new(0.5, 0.5)
    end

    local sky = box("Sky", Color3.new(1, 1, 1), 0, 1)
    sky.Size = UDim2.fromScale(1, 1)
    -- Nothing behind it can be pressed.
    sky.Active = true
    gradient(sky, 90, ColorSequence.new({
        ColorSequenceKeypoint.new(0, NIGHT), ColorSequenceKeypoint.new(0.55, Color3.fromRGB(46, 24, 80)),
        ColorSequenceKeypoint.new(0.82, Color3.fromRGB(92, 50, 132)), ColorSequenceKeypoint.new(1, Color3.fromRGB(38, 20, 62)),
    }))

    local random = Random.new(7)
    local stars: { { frame: Frame, x: number, y: number } } = {}
    for _ = 1, STARS do
        local star = box("Star", LILAC, random:NextNumber(0.35, 0.8), 2)
        local size = random:NextInteger(1, 2)
        star.Size = UDim2.fromOffset(size, size)
        table.insert(stars, { frame = star, x = random:NextNumber(), y = random:NextNumber(-0.25, 0.6) })
    end

    -- Soft rings around the moon, large to small, then the moon.
    local moon: { { frame: Frame, size: number } } = {}
    for index = 1, 7 do
        local glow = box("MoonGlow", VIOLET, 0.91, 3)
        round(glow)
        table.insert(moon, { frame = glow, size = 1.9 - index * 0.11 })
    end
    local disc = box("Moon", LILAC, 0.08, 4)
    round(disc)
    gradient(disc, 60, ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 110, 200)))
    table.insert(moon, { frame = disc, size = 1 })

    local view = Instance.new("ViewportFrame")
    view.Name, view.Size, view.BackgroundTransparency, view.ZIndex = "Tower", UDim2.fromScale(1, 1), 1, 5
    view.Ambient, view.LightColor = Color3.fromRGB(58, 42, 92), Color3.fromRGB(196, 158, 255)
    view.LightDirection = Vector3.new(0.9, -0.55, -0.35)
    fades(view, "ImageTransparency", 0)
    view.Parent = gui
    local camera = Instance.new("Camera")
    camera.FieldOfView = FIELD
    camera.Parent = view
    view.CurrentCamera = camera

    local windows: { { part: BasePart, turn: number } } = {}
    for _, piece in Tower.pieces() do
        local part: BasePart = if piece.shape == "Corner" then Instance.new("CornerWedgePart") else Instance.new("Part")
        part.Anchored, part.CanCollide, part.CastShadow = true, false, false
        part.Size = fromVec(piece.size)
        part.CFrame = CFrame.new(fromVec(piece.at)) * CFrame.Angles(0, math.rad(piece.yaw), 0)
            * CFrame.Angles(0, 0, math.rad(piece.roll))
        part.Color = COLORS[piece.role]
        part.Material = if piece.role == "Window" or piece.role == "Gate" then Enum.Material.Neon else Enum.Material.SmoothPlastic
        part.Parent = view
        if piece.lights then
            table.insert(windows, { part = part, turn = piece.lights })
        end
    end

    -- Mist over the foot of the tower, and a dark side for the words.
    local mist = box("Mist", Color3.fromRGB(70, 38, 108), 0, 6)
    gradient(mist, -90, nil, keys({ { 0, 0.05 }, { 0.35, 0.42 }, { 1, 1 } }))
    local shade = box("Shade", NIGHT, 0, 7)
    gradient(shade, 0, nil, keys({ { 0, 0.12 }, { 0.55, 0.55 }, { 1, 1 } }))

    local motes: { Mote } = {}
    for index = 1, EMBERS do
        local mote = box("Ember", if index % 3 == 0 then LILAC else EMBER, 0.3, 8)
        local size = random:NextInteger(2, 4)
        mote.Size, mote.Rotation = UDim2.fromOffset(size, size), 45
        table.insert(motes, {
            frame = mote, x = random:NextNumber(0.3, 1), y = random:NextNumber(), speed = random:NextNumber(0.03, 0.09),
            sway = random:NextNumber(0.004, 0.014), phase = random:NextNumber(0, 6),
        })
    end

    local function word(name: string, text: string, font: Enum.Font, color: Color3): TextLabel
        local label = Instance.new("TextLabel")
        label.Name, label.Text, label.Font, label.TextColor3, label.ZIndex = name, text, font, color, 9
        label.BackgroundTransparency, label.TextXAlignment = 1, Enum.TextXAlignment.Left
        label.Parent = gui
        return label
    end
    local title = word("Title", "Ascend", TITLE_FONT, IVORY)
    local subtitle = word("Subtitle", "The Forsaken Tower", TEXT_FONT, LILAC)
    local line = word("Line", "", TEXT_FONT, SILVER)
    line.TextWrapped, line.TextYAlignment = true, Enum.TextYAlignment.Bottom
    gui.Parent = playerGui
    -- The title waits for its own letters. Until they are here Roblox would draw it in others.
    local hasLetters, sinceLetters = false, 0
    task.spawn(function()
        local ask = Instance.new("GetTextBoundsParams")
        ask.Text, ask.Font, ask.Size = title.Text, title.FontFace, 50
        pcall(function()
            game:GetService("TextService"):GetTextBoundsAsync(ask)
        end)
        hasLetters = true
    end)

    local function place(label: TextLabel, rect: Look.Rect, size: number)
        label.Position, label.Size, label.TextSize = UDim2.fromOffset(rect.x, rect.y), UDim2.fromOffset(rect.w, rect.h), size
    end

    local placed = Vector2.zero
    local towerX = 0.5
    local function arrange(size: Vector2)
        placed = size
        local layout = Look.layout(size.X, size.Y)
        towerX = layout.towerX
        place(title, layout.title, layout.titleSize)
        place(subtitle, layout.subtitle, layout.subtitleSize)
        place(line, layout.line, layout.lineSize)
        local isWide = size.X > size.Y
        shade.Size = UDim2.fromScale(if isWide then 0.66 else 1, 1)
        shade.Visible = isWide
        mist.Size, mist.Position = UDim2.fromScale(1, 0.55), UDim2.fromScale(0, 0.45)
    end

    local function step(state: Look.State, lift: Look.Lift)
        local size = gui.AbsoluteSize
        if size.X < 2 or size.Y < 2 then
            return
        elseif size ~= placed then
            arrange(size)
        end
        local now, share = state.now, Look.share(state)
        local climb = if reduced then 0.45 else share

        local at = Look.view(share, reduced)
        -- Turned aside, so the tower stands beside the words.
        local across = (towerX - 0.5) * 2 * math.tan(math.rad(FIELD / 2)) * size.X / size.Y
        camera.CFrame = CFrame.lookAt(fromVec(at.from), fromVec(at.to)) * CFrame.Angles(0, math.atan(across), 0)

        for _, window in windows do
            window.part.Color = UNLIT:Lerp(LIT, Look.glow(share, window.turn))
        end
        local wide = math.min(size.X, size.Y) * 0.62
        for _, ring in moon do
            ring.frame.Size = UDim2.fromOffset(wide * ring.size, wide * ring.size)
            ring.frame.Position = UDim2.fromScale(towerX - 0.1, 0.24 + 0.2 * climb)
        end
        for _, star in stars do
            star.frame.Position = UDim2.fromScale(star.x, star.y + 0.25 * climb)
        end
        for _, mote in motes do
            mote.frame.Visible = not reduced
            mote.frame.Position = UDim2.fromScale(mote.x + math.sin(now * 1.4 + mote.phase) * mote.sway, 1 - (mote.y + now * mote.speed) % 1)
        end
        for _, item in faded do
            item.item[item.property] = 1 - (1 - item.rest) * (if item.item == sky then lift.sky else lift.picture)
        end
        -- The mist is left below as the view climbs.
        mist.BackgroundTransparency = 1 - (1 - 0.55 * climb) * lift.picture
        if hasLetters and sinceLetters == 0 then
            sinceLetters = now
        end
        local words = if hasLetters then math.clamp((now - sinceLetters) / 0.6, 0, 1) * lift.picture else 0
        title.TextTransparency, subtitle.TextTransparency = 1 - words, 1 - words
        line.Text = Look.line(now)
        line.TextTransparency = 1 - Look.lineFade(now) * lift.picture
    end

    return {
        step = step,
        close = function()
            gui:Destroy()
        end,
    }
end

return table.freeze(Screen)
