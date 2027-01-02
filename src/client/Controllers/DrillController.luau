--!strict
-- Lets the player try a new attack at once. In the practice corner of the Sanctuary it goes through the whole power, as often
-- as they walk in, and in a fight it names an attack that just opened. SkillDrill decides what is asked for and when it
-- counts. Only a card on this screen: the fight goes on, nothing is paid for it and nobody waits.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local FirstRun = require(ReplicatedStorage.ASCEND.FirstRun)
local PracticeHits = require(ReplicatedStorage.ASCEND.PracticeHits)
local Skills = require(ReplicatedStorage.ASCEND.Skills)
local HitFeed = require(script.Parent.Parent.Combat.HitFeed)
local SkillDrill = require(script.Parent.Parent.Combat.SkillDrill)
local LessonCard = require(script.Parent.Parent.UI.LessonCard)
local Theme = require(script.Parent.Parent.UI.Slice0UITheme)
local Team = require(script.Parent.Team)

local GUI = "ASCENDDrill"
local REMOTE_TIMEOUT = 10
local DONE_SECONDS = 2.5
local PRACTISE_WORDS = "Practise here"

local function ink(name: string): Color3
    return assert(Theme.color(name))
end

local function new()
    local player = Players.LocalPlayer
    local drill = SkillDrill.new()
    local feed = HitFeed.new()
    local card: LessonCard.Card? = nil
    local sign: BillboardGui? = nil
    -- `inFight`: enemies are there now.
    local practising, inFight = false, false
    local latest: any = nil
    local lastHit = 0
    -- "You are ready." stays until then.
    local doneUntil = 0
    -- When each attack was last ready again, by the server's clock.
    local readyAt: { [string]: number } = {}

    local function close()
        if card then
            card.gui:Destroy()
            card = nil
        end
    end

    local function skip()
        SkillDrill.skip(drill)
        doneUntil = 0
        close()
    end

    local function isInScene(): boolean
        local camera = Workspace.CurrentCamera
        return not camera or camera.CameraType == Enum.CameraType.Scriptable
    end

    local function isCovered(): boolean
        local tips = player:FindFirstChildOfClass("PlayerGui")
        return isInScene()
            -- The tips of the first run have the same place on the screen.
            or (tips ~= nil and tips:FindFirstChild("ASCENDTutorial") ~= nil)
    end

    local function note(hint: SkillDrill.Hint): string
        local left = (readyAt[hint.slot] or 0) - Workspace:GetServerTimeNow()
        local skill = Skills.get(latest.powerId, hint.slot)
        if left > 0.5 then
            return if hint.hasMissed then `Missed. Ready in {math.ceil(left)}` else `Ready in {math.ceil(left)}`
        elseif skill and latest.mana < skill.mana then
            return "Your mana is coming back"
        elseif hint.hasMissed then
            return "Missed. Try again"
        end
        return if practising then `{hint.step} of {hint.of}` else "New attack"
    end

    -- Over the two targets, for whoever has a power and is not at it yet. Not in a scene.
    local function paintSign()
        local isWanted = not practising and latest ~= nil and latest.powerId ~= nil and player:GetAttribute("Room") == "Sanctuary"
            and not isInScene()
        local current = sign
        if isWanted and not (current and current.Parent) then
            local tower = Workspace:FindFirstChild("Tower")
            local room = tower and tower:FindFirstChild("Sanctuary")
            local target = room and room:FindFirstChild("Dummy")
            local body = if target and target:IsA("Model") then target.PrimaryPart else nil
            if body then
                local made = Instance.new("BillboardGui")
                made.Name = "ASCENDPractise"
                made.Size = UDim2.fromOffset(160, 30)
                made.StudsOffsetWorldSpace = Vector3.new(0, 4.6, 3.5)
                made.MaxDistance = 45
                made.LightInfluence = 0
                made.Adornee = body
                local label = Instance.new("TextLabel")
                label.Size = UDim2.fromScale(1, 1)
                Theme.styleLabel(label, 17, "ivory", false)
                label.BackgroundTransparency = 1
                label.TextXAlignment = Enum.TextXAlignment.Center
                label.TextStrokeTransparency = 0.4
                label.Text = PRACTISE_WORDS
                label.Parent = made
                made.Parent = player:WaitForChild("PlayerGui")
                sign = made
            end
        elseif current and current.Enabled ~= isWanted then
            current.Enabled = isWanted
        end
    end

    local function step(seconds: number)
        paintSign()
        local now = os.clock()
        local hint = if latest then SkillDrill.hint(drill, now) else nil
        local isWanted = (practising or inFight) and (hint ~= nil or now < doneUntil)
        if not isWanted then
            close()
            return
        elseif isCovered() then
            if card then
                card.gui.Enabled = false
            end
            return
        end
        local shown = card or LessonCard.build(GUI, skip)
        card = shown
        local kind = Theme.inputKind(UserInputService:GetLastInputType().Name)
        shown.bar.Visible, shown.key.Visible = false, hint ~= nil
        if hint then
            doneUntil = now + DONE_SECONDS
            shown.text.Text = SkillDrill.words(hint.skill)
            shown.key.Text = Theme.keybindLabel(hint.slot, kind)
            shown.key.BackgroundColor3 = ink("ivory")
            shown.note.Text = note(hint)
            if not practising then
                SkillDrill.shown(drill, seconds)
            end
        else
            shown.text.Text = if practising then "You are ready for the tower." else "Good. Keep using it."
            shown.note.Text = ""
        end
        shown.skip.Text = LessonCard.skipText(kind)
        -- The targets stand still before the player, and the card would be over their heads.
        LessonCard.arrange(shown, practising)
        shown.gui.Enabled = true
    end

    local function sync()
        local state = latest
        if state then
            local power: string? = state.powerId
            SkillDrill.sync(drill, power, Skills.usable(power, state.level, player:GetAttribute("WaveSkills")) :: any, FirstRun.isNew(state))
        end
    end

    local function onState(update: any)
        if type(update) ~= "table" or type(update.level) ~= "number" or type(update.xp) ~= "number" or type(update.mana) ~= "number" then
            return
        end
        latest = update
        sync()
        for slot, ends in update.cooldownEndsAt or {} do
            local at = tonumber(ends)
            -- A newer end than before is a new use.
            if at and at > (readyAt[slot] or 0) + 0.05 then
                readyAt[slot] = at
                if at > Workspace:GetServerTimeNow() then
                    SkillDrill.used(drill, slot, os.clock())
                end
            end
        end
        HitFeed.state(feed, update, os.clock())
    end

    local function onRun(update: any)
        if type(update) ~= "table" or type(update.enemies) ~= "table" then
            return
        end
        inFight = false
        for _, enemy in update.enemies do
            inFight = inFight or enemy.health > 0
        end
        inFight = inFight and (update.phase == "Combat" or update.phase == "Boss")
        if #HitFeed.run(feed, update, Team.isGone) > 0 then
            SkillDrill.landed(drill, os.clock())
        end
    end

    local function onPractice()
        practising = player:GetAttribute("Practice") == true
        if practising then
            SkillDrill.restart(drill)
        end
        doneUntil = 0
    end

    local function onPracticeHits()
        local hits, last = PracticeHits.fresh(player:GetAttribute("PracticeHits"), lastHit)
        lastHit = last
        if #hits > 0 then
            SkillDrill.landed(drill, os.clock())
        end
    end

    local function listen(name: string, handle: (any) -> ())
        while true do
            local ascend = ReplicatedStorage:WaitForChild("ASCEND", REMOTE_TIMEOUT)
            local network = ascend and ascend:WaitForChild("Network", REMOTE_TIMEOUT)
            if network and network:GetAttribute("Skills") ~= true then
                -- The game without skills has one attack, and the first floor teaches it.
                return
            end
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
            local function dismissForLobby()
                if player:GetAttribute("Room") == "Lobby" or player:GetAttribute("PrologueDone") == true then
                    inFight = false
                    practising = false
                    doneUntil = 0
                    close()
                end
            end
            task.spawn(listen, "StateChanged", onState)
            task.spawn(listen, "RunChanged", onRun)
            player:GetAttributeChangedSignal("Practice"):Connect(onPractice)
            player:GetAttributeChangedSignal("PracticeHits"):Connect(onPracticeHits)
            player:GetAttributeChangedSignal("WaveSkills"):Connect(sync)
            player:GetAttributeChangedSignal("PrologueDone"):Connect(dismissForLobby)
            player:GetAttributeChangedSignal("Room"):Connect(dismissForLobby)
            player.CharacterAdded:Connect(dismissForLobby)
            UserInputService.InputBegan:Connect(function(input, processed)
                if input.KeyCode == LessonCard.SKIP_KEY and not processed and card and card.gui.Enabled then
                    skip()
                end
            end)
            RunService.RenderStepped:Connect(step)
        end,
    }
end

return table.freeze({ new = new })
