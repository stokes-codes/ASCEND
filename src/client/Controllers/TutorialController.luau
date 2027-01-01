--!strict
-- Teaches the game on the first floor: arrows to the enemy, what to press, and a calmer picture while an attack is on its
-- way. The server makes those attacks slow (Enemies/Tuning.firstRun). LessonPlan decides what is taught when.
-- A first run of Limitless gets the keys only, while monsters are there.
-- Shown to players who have not cleared a floor, on this screen only. It never presses anything for them.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local FirstRun = require(ReplicatedStorage.ASCEND.FirstRun)
local Skills = require(ReplicatedStorage.ASCEND.Skills)
local HitFeed = require(script.Parent.Parent.Combat.HitFeed)
local Team = require(script.Parent.Team)
local LessonPlan = require(script.Parent.Parent.Combat.LessonPlan)
local GuideTrail = require(script.Parent.Parent.Effects.GuideTrail)
local Theme = require(script.Parent.Parent.UI.Slice0UITheme)

local REMOTE_TIMEOUT = 10
local GUI, TINT = "ASCENDTutorial", "ASCENDLesson"
local CARD = Vector2.new(430, 80)
local PRAISE_SECONDS, END_SECONDS = 0.8, 3
-- A hit this long after the own swing was accepted can be its work. Everybody in a team gets the health of the same enemies.
local SWING_COUNTS = 0.9
local TINT_SECONDS = 0.25

local SKIP_KEY = Enum.KeyCode.DPadDown

type Card = {
    skip: TextLabel, panel: Frame,
    gui: ScreenGui, scale: UIScale, key: TextLabel, text: TextLabel, note: TextLabel, bar: Frame, fill: Frame,
}

local function ink(name: string): Color3
    return assert(Theme.color(name))
end

local function buildCard(onSkip: () -> ()): Card
    local gui = Instance.new("ScreenGui")
    gui.Name = GUI
    gui.ResetOnSpawn = false
    gui.DisplayOrder = 5
    gui.Enabled = false
    local panel = Instance.new("Frame")
    panel.Name = "Card"
    panel.AnchorPoint = Vector2.new(0.5, 0)
    panel.Size = UDim2.fromOffset(CARD.X, CARD.Y)
    Theme.stylePanel(panel)
    panel.Parent = gui
    local scale = Instance.new("UIScale")
    scale.Parent = panel

    local function label(name: string, size: number, color: string, title: boolean): TextLabel
        local item = Instance.new("TextLabel")
        item.Name = name
        Theme.styleLabel(item, size, color, title)
        item.TextXAlignment = Enum.TextXAlignment.Left
        item.Parent = panel
        return item
    end
    local key = label("Key", 17, "obsidian", false)
    key.AnchorPoint = Vector2.new(0, 0.5)
    key.Position = UDim2.new(0, 16, 0, 36)
    key.Size = UDim2.fromOffset(0, 36)
    key.AutomaticSize = Enum.AutomaticSize.X
    key.BackgroundTransparency = 0
    key.BackgroundColor3 = ink("ivory")
    key.TextStrokeTransparency = 1
    key.TextXAlignment = Enum.TextXAlignment.Center
    Theme.applyCorner(key, 3)
    local pad = Instance.new("UIPadding")
    pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 12), UDim.new(0, 12)
    pad.Parent = key
    local text = label("Text", 18, "ivory", false)
    text.TextWrapped = true
    local note = label("Note", 13, "silver", false)

    local bar = Instance.new("Frame")
    bar.Name = "Time"
    bar.AnchorPoint = Vector2.new(0.5, 1)
    bar.Position = UDim2.new(0.5, 0, 1, -10)
    bar.Size = UDim2.new(1, -32, 0, 6)
    bar.BorderSizePixel = 0
    bar.BackgroundColor3 = ink("recess")
    bar.Parent = panel
    Theme.applyCorner(bar, 3)
    local fill = Instance.new("Frame")
    fill.Name = "Left"
    fill.BorderSizePixel = 0
    fill.Size = UDim2.fromScale(1, 1)
    fill.BackgroundColor3 = ink("ember")
    fill.Parent = bar
    Theme.applyCorner(fill, 3)

    -- Big enough for a thumb.
    local skip = Instance.new("TextButton")
    skip.Name = "SkipTips"
    skip.AnchorPoint = Vector2.new(0.5, 0)
    skip.Position = UDim2.new(0.5, 0, 1, 4)
    skip.Size = UDim2.fromOffset(180, 44)
    skip.BackgroundTransparency = 1
    skip.Text = ""
    -- On its own dark ground: the monster and its name are often right behind it.
    local skipText = Instance.new("TextLabel")
    skipText.Name = "Label"
    skipText.AnchorPoint = Vector2.new(0.5, 0)
    skipText.Position = UDim2.fromScale(0.5, 0)
    skipText.Size = UDim2.fromOffset(0, 28)
    skipText.AutomaticSize = Enum.AutomaticSize.X
    skipText.BackgroundColor3 = panel.BackgroundColor3
    skipText.BackgroundTransparency = panel.BackgroundTransparency
    skipText.BorderSizePixel = 0
    skipText.Text = "Skip tips"
    skipText.Font = Enum.Font.BuilderSansMedium
    skipText.TextSize = 16
    skipText.TextColor3 = ink("silver")
    local skipPadding = Instance.new("UIPadding")
    skipPadding.PaddingLeft, skipPadding.PaddingRight = UDim.new(0, 12), UDim.new(0, 12)
    skipPadding.Parent = skipText
    skipText.Parent = skip
    skip.Selectable = false
    skip.Activated:Connect(function()
        onSkip()
    end)
    skip.Parent = panel
    gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
    return { skip = skipText, panel = panel, gui = gui, scale = scale, key = key, text = text, note = note, bar = bar, fill = fill }
end

local function getTint(): ColorCorrectionEffect
    local known = Lighting:FindFirstChild(TINT)
    if known and known:IsA("ColorCorrectionEffect") then
        return known
    end
    local tint = Instance.new("ColorCorrectionEffect")
    tint.Name = TINT
    tint.Parent = Lighting
    return tint
end

local function new()
    local plan = LessonPlan.new()
    local trail = GuideTrail.new()
    local feed = HitFeed.new()
    local card: Card? = nil
    local profile: { level: number, xp: number }? = nil
    local mana, skillReadyAt = 0, 0
    -- Of the player's own first attack.
    local skillName: string?, skillMana = nil :: string?, 0
    -- The server's own number for a swing, and when it was heard of. Empty once it counted.
    local swing: number?, swungAt: number? = nil :: number?, nil :: number?
    local alive: { [string]: boolean } = {}
    -- `over` lasts for the visit: whoever skipped the hints does not get them again. A plan that is done stays done.
    local running, over = false, false
    local endsAt: number? = nil
    local praisedUntil = 0
    local learned = 0
    local isSlow = false
    local link: RBXScriptConnection? = nil
    local skipKey: RBXScriptConnection? = nil

    -- A calmer, colder picture while the player has time to think.
    local function setSlow(slow: boolean)
        if slow ~= isSlow then
            isSlow = slow
            TweenService:Create(getTint(), TweenInfo.new(TINT_SECONDS), {
                Saturation = if slow then -0.45 else 0,
                Contrast = if slow then 0.12 else 0,
                TintColor = if slow then Color3.fromRGB(214, 204, 255) else Color3.new(1, 1, 1),
            }):Play()
        end
    end

    local function stop()
        running = false
        if link then
            link:Disconnect()
            link = nil
        end
        if skipKey then
            skipKey:Disconnect()
            skipKey = nil
        end
        trail.hide()
        setSlow(false)
        if card then
            card.gui:Destroy()
            card = nil
        end
    end

    local function nearest(root: BasePart): (Model?, number)
        local enemies = Workspace:FindFirstChild("Enemies")
        local best: Model?, least = nil, math.huge
        for _, model in if enemies then enemies:GetChildren() else {} do
            local body = if model:IsA("Model") and alive[tostring(model:GetAttribute("EnemyId"))] then model.PrimaryPart else nil
            local distance = if body then (body.Position - root.Position).Magnitude else math.huge
            if distance < least then
                best, least = model :: Model, distance
            end
        end
        return best, least
    end

    local function draw(shown: Card, hint: LessonPlan.Hint, now: number)
        local kind = Theme.inputKind(UserInputService:GetLastInputType().Name) :: any
        local text, key = LessonPlan.words(hint.id, kind, Theme :: any, skillName, not hint.isDefence)
        local isPraise = now < praisedUntil and not hint.isDefence
        shown.text.Text = if hint.id == "Parry" and hint.isNow then "NOW!" else text
        shown.key.Text = key
        shown.skip.Text = if kind == "gamepad" then "Skip tips: D-pad down" else "Skip tips"
        shown.key.BackgroundColor3 = ink(if hint.isDefence and hint.isNow then "ember" else "ivory")
        shown.note.Text = if isPraise then "Good." elseif hint.id == "Basic" then `{hint.count} of {hint.of}` else ""
        shown.bar.Visible = hint.isDefence
        shown.fill.Size = UDim2.fromScale(hint.left, 1)
        shown.key.Visible = true
    end

    local function say(shown: Card, text: string)
        shown.key.Visible, shown.bar.Visible = false, false
        shown.text.Text, shown.note.Text = text, ""
    end

    local function arrange(shown: Card)
        local width = if shown.key.Visible then shown.key.AbsoluteSize.X / shown.scale.Scale + 14 else 0
        shown.text.Position = UDim2.fromOffset(16 + width, 12)
        shown.text.Size = UDim2.new(1, -32 - width, 0, 48)
        shown.note.Position = UDim2.new(0, 16 + width, 0, 53)
        shown.note.Size = UDim2.new(1, -32 - width, 0, 16)
        -- Under the floor's name and the Gold, on every screen.
        local view = shown.gui.AbsoluteSize
        shown.panel.Position = UDim2.new(0.5, 0, 0, Theme.tutorialTop(view.Y))
        shown.scale.Scale = math.clamp(math.min(view.X / 900, view.Y / 560), 0.72, 1.15)
    end

    local function step()
        local shown = card
        local character = Players.LocalPlayer.Character
        local root = character and character:FindFirstChild("HumanoidRootPart")
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        local camera = Workspace.CurrentCamera
        -- The short scenes and the last blow have the screen to themselves.
        if not shown or not root or not root:IsA("BasePart") or not humanoid or not camera
            or camera.CameraType == Enum.CameraType.Scriptable then
            trail.hide()
            setSlow(false)
            if shown then
                shown.gui.Enabled = false
            end
            return
        end
        local now = os.clock()
        local enemy, distance = nearest(root)
        if plan.isShort and not enemy and not endsAt then
            -- Between two waves, and while a power is being picked.
            trail.hide()
            shown.gui.Enabled = false
            return
        end
        local hint = LessonPlan.hint(plan, Workspace:GetServerTimeNow(), distance, mana >= skillMana and now >= skillReadyAt)
        local known = 0
        for _ in plan.learned do
            known += 1
        end
        if known > learned then
            praisedUntil = now + PRAISE_SECONDS
        end
        learned = known
        if LessonPlan.isOver(plan) then
            endsAt = endsAt or now + END_SECONDS
            if now >= (endsAt :: number) then
                stop()
                return
            end
        end
        setSlow(hint ~= nil and hint.isDefence)
        if enemy and distance > LessonPlan.NEAR and not (hint and hint.isDefence) then
            trail.show(root, root.Position.Y - root.Size.Y / 2 - humanoid.HipHeight, enemy)
        else
            trail.hide()
        end
        if endsAt then
            say(shown, if plan.isShort then "You are ready." else "You are ready. Clear the floor.")
        elseif hint then
            draw(shown, hint, now)
        elseif now < praisedUntil then
            say(shown, "Good.")
        else
            say(shown, "Keep striking. Watch for its next attack.")
        end
        arrange(shown)
        shown.gui.Enabled = true
    end

    local function begin(isShort: boolean)
        if running or over then
            return
        end
        plan = LessonPlan.follow(plan, isShort)
        if LessonPlan.isOver(plan) then
            return
        end
        endsAt, learned = nil, 0
        for _ in plan.learned do
            learned += 1
        end
        running = true
        local function skipAll()
            over = true
            stop()
        end
        card = buildCard(skipAll)
        -- A controller has no pointer for the button. This key does nothing in a fight.
        skipKey = UserInputService.InputBegan:Connect(function(input, processed)
            local shown = card
            if input.KeyCode == SKIP_KEY and not processed and shown and shown.gui.Enabled then
                skipAll()
            end
        end)
        link = RunService.RenderStepped:Connect(step)
    end

    local function onState(update: any)
        if type(update) ~= "table" or type(update.level) ~= "number" or type(update.xp) ~= "number"
            or type(update.health) ~= "number" or type(update.mana) ~= "number" then
            return
        end
        profile = { level = update.level, xp = update.xp }
        mana = update.mana
        local first = Skills.get(update.powerId, "Skill1")
        skillName = if first then first.name else nil
        skillMana = if first then first.mana else 0
        local swingEnds = tonumber((update.cooldownEndsAt or {}).Basic)
        if swingEnds and (not swing or swingEnds > swing) then
            swing, swungAt = swingEnds, os.clock()
        end
        local readyAt = tonumber((update.cooldownEndsAt or {}).Skill1)
        local left = if readyAt then readyAt - Workspace:GetServerTimeNow() else 0
        skillReadyAt = os.clock() + math.max(left, 0)
        local result = HitFeed.state(feed, update, os.clock())
        if running then
            LessonPlan.noteState(plan, {
                isDodging = update.isDodging == true, isBlocking = update.isBlocking == true,
                isParrying = update.isParrying == true, skillUsed = left > 0,
            }, Workspace:GetServerTimeNow())
            if result.parried then
                LessonPlan.noteParried(plan)
            end
        end
    end

    local function onRun(update: any)
        if type(update) ~= "table" or type(update.enemies) ~= "table" or type(update.floor) ~= "number" then
            return
        end
        table.clear(alive)
        for _, enemy in update.enemies do
            if enemy.health > 0 then
                alive[enemy.enemyId] = true
            end
        end
        local hits = HitFeed.run(feed, update, Team.isGone)
        -- Limitless has no floors.
        local isShort = update.floor == 0
        if update.phase == "Combat" and (FirstRun.isLearning(profile, update.floor) or isShort and FirstRun.isNew(profile)) then
            begin(isShort)
            LessonPlan.noteAlive(plan, alive)
            if #hits > 0 and swungAt then
                if os.clock() - swungAt < SWING_COUNTS then
                    LessonPlan.noteHits(plan, 1)
                end
                swungAt = nil
            end
        elseif running then
            stop()
        end
    end

    local function onTell(tell: any)
        if running and type(tell) == "table" and type(tell.startedAt) == "number" and type(tell.duration) == "number" then
            LessonPlan.noteTell(plan, tell, Workspace:GetServerTimeNow())
        end
    end

    local function listen(name: string, handle: (any) -> ())
        while true do
            local ascend = ReplicatedStorage:WaitForChild("ASCEND", REMOTE_TIMEOUT)
            local network = ascend and ascend:WaitForChild("Network", REMOTE_TIMEOUT)
            local event = network and network:WaitForChild(name, REMOTE_TIMEOUT)
            if event and event:IsA("RemoteEvent") then
                event.OnClientEvent:Connect(handle)
                return
            end
            task.wait(5)
        end
    end

    return {
        init = function() end,
        start = function()
            task.spawn(listen, "StateChanged", onState)
            task.spawn(listen, "RunChanged", onRun)
            task.spawn(listen, "CombatTell", onTell)
        end,
    }
end

return table.freeze({ new = new })
