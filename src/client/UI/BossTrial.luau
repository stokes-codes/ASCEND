--!strict
-- What a boss fight asks for, in words: a headline when a trial begins or the boss falls, its words in the boss bar for as long
-- as it lasts, and the thin bar that fills with every parry. Reads what the server writes on the boss's model. Provisional words.
local Theme = require("./Slice0UITheme")

local WORDS: { [string]: string } = {
    Endure = "Outlast it", Find = "Strike the real one", Helpers = "Defeat its guards",
}
local OPEN = "It is down. Strike!"
local SHOWN_SECONDS, OPEN_SECONDS, FADE_SECONDS = 2.6, 1.4, 0.35
local AFTER_SCENE = 5.5
-- Over the HUD and below its tips, under the scenes.
local DISPLAY_ORDER = 12

export type View = { watch: (model: Model?) -> (), title: (name: string) -> string, place: (width: number, height: number) -> () }

-- `gui` is the HUD, `label` the name in the boss bar and `value` its health, which makes room: nothing hurts it in a trial.
local function new(gui: ScreenGui, label: TextLabel, value: TextLabel): View
    local TweenService = game:GetService("TweenService")
    local GuiService = game:GetService("GuiService")

    local track = Instance.new("Frame")
    track.Name = "Poise"
    track.BorderSizePixel = 0
    track.BackgroundColor3 = Color3.fromRGB(12, 8, 20)
    track.BackgroundTransparency = 0.25
    track.Visible = false
    track.Parent = gui
    local fill = Instance.new("Frame")
    fill.Name = "Fill"
    fill.BorderSizePixel = 0
    fill.Size = UDim2.fromScale(0, 1)
    fill.BackgroundColor3 = Color3.fromRGB(240, 214, 150)
    fill.Parent = track

    local model: Model?, links = nil, {} :: { RBXScriptConnection }
    local bossName = ""
    local headline: ScreenGui? = nil

    local function say(text: string, seconds: number)
        if headline then
            headline:Destroy()
        end
        local sheet = Instance.new("ScreenGui")
        sheet.Name = "ASCENDBossTrial"
        sheet.ResetOnSpawn = false
        sheet.DisplayOrder = DISPLAY_ORDER
        local word = Instance.new("TextLabel")
        word.AnchorPoint = Vector2.new(0.5, 0.5)
        word.Position = UDim2.fromScale(0.5, 0.47)
        word.Size = UDim2.fromScale(0.7, 0.085)
        word.BackgroundTransparency = 1
        word.Font = Enum.Font.Merriweather
        word.Text = text
        word.TextScaled = true
        word.TextColor3 = Color3.fromRGB(246, 236, 214)
        word.TextStrokeColor3 = Color3.fromRGB(12, 8, 20)
        word.TextStrokeTransparency = 0.15
        local limit = Instance.new("UITextSizeConstraint")
        limit.MaxTextSize = 44
        limit.Parent = word
        word.Parent = sheet
        sheet.Parent = gui.Parent
        headline = sheet
        task.delay(seconds, function()
            if headline ~= sheet then
                return
            end
            headline = nil
            if GuiService.ReducedMotionEnabled then
                sheet:Destroy()
                return
            end
            local tween = TweenService:Create(word, TweenInfo.new(FADE_SECONDS), { TextTransparency = 1, TextStrokeTransparency = 1 })
            tween.Completed:Once(function()
                sheet:Destroy()
            end)
            tween:Play()
        end)
    end

    -- A boss floor is where the next climb begins. Said once its scene is over.
    local player = game:GetService("Players").LocalPlayer
    player:GetAttributeChangedSignal("Checkpoint"):Connect(function()
        local floor = player:GetAttribute("Checkpoint")
        if type(floor) == "number" and floor > 1 then
            task.delay(AFTER_SCENE, function()
                -- The farewell of a boss takes longer, and the victory screen comes after it.
                while workspace.CurrentCamera.CameraType == Enum.CameraType.Scriptable do
                    task.wait(AFTER_SCENE)
                end
                if player:GetAttribute("Checkpoint") == floor then
                    say(`Checkpoint: Floor {floor}`, SHOWN_SECONDS)
                end
            end)
        end
    end)

    local function asked(): string?
        local word = if model then model:GetAttribute("Trial") else nil
        return if type(word) == "string" then WORDS[word] else nil
    end

    local function title(name: string): string
        bossName = name
        local words = asked()
        value.Visible = words == nil
        return if words then `{name}: {words}` else name
    end

    local function readPoise()
        local poise = if model then tonumber(model:GetAttribute("Poise")) else nil
        track.Visible = poise ~= nil
        fill.Size = UDim2.fromScale(math.clamp(poise or 0, 0, 1), 1)
    end

    local function watch(found: Model?)
        if found == model then
            return
        end
        for _, link in links do
            link:Disconnect()
        end
        table.clear(links)
        model = found
        readPoise()
        if not found then
            return
        end
        local function readTrial()
            local words = asked()
            label.Text = title(bossName)
            if words then
                say(words, SHOWN_SECONDS)
            end
        end
        table.insert(links, found:GetAttributeChangedSignal("Poise"):Connect(readPoise))
        table.insert(links, found:GetAttributeChangedSignal("Trial"):Connect(readTrial))
        table.insert(links, found:GetAttributeChangedSignal("Pose"):Connect(function()
            if string.find(tostring(found:GetAttribute("Pose")), "Down$") then
                say(OPEN, OPEN_SECONDS)
            end
        end))
        if asked() then
            readTrial()
        end
    end

    return {
        watch = watch,
        title = title,
        place = function(width: number, height: number)
            local rect = Theme.bossRows(width, height).poise
            track.Position = UDim2.fromScale(rect.x / width, rect.y / height)
            track.Size = UDim2.fromScale(rect.w / width, rect.h / height)
        end,
    }
end

return table.freeze({ new = new, WORDS = WORDS })
