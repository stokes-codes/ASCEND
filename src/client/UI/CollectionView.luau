--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Gear = require(ReplicatedStorage.ASCEND.Gear)
local State = require(script.Parent.CollectionState)
local Icons = require(script.Parent.CollectionIcons)
local Theme = require(script.Parent.Slice0UITheme)

export type Focus = { button: TextButton, action: ("Buy" | "Wear" | "Power")? }
type Row = { tab: State.Tab, id: string, focus: Focus, label: TextLabel, badge: TextLabel }
local HEIGHT, STEP = 68, 76
local function ink(key: string): Color3
    return assert(Theme.color(key), key)
end

local function new(panel: Frame, equip: (string) -> ())
    local list = Instance.new("ScrollingFrame")
    list.Name = "Collection"
    list.Visible = false
    list.BackgroundTransparency = 1
    list.BorderSizePixel = 0
    list.ScrollBarThickness = 5
    list.ScrollBarImageColor3 = ink("silver")
    list.ScrollingDirection = Enum.ScrollingDirection.Y
    list.Parent = panel
    local rows: { Row } = {}
    local active: State.Tab? = nil
    local snapshot: State.View? = nil
    local function add(tab: State.Tab, id: string, name: string)
        local button = Instance.new("TextButton")
        button.Name = id
        button.Text = ""
        button.Size = UDim2.new(1, -12, 0, HEIGHT)
        button.Visible = false
        button.Selectable = true
        button.BorderSizePixel = 0
        button.Parent = list
        Theme.applyCorner(button, 4)
        local icon = Instance.new("Frame")
        icon.Name = "Silhouette"
        icon.BackgroundTransparency = 1
        icon.BackgroundColor3 = ink("silver")
        icon.Position = UDim2.fromOffset(12, 15)
        icon.Size = UDim2.fromOffset(38, 38)
        icon.Parent = button
        Icons.draw(icon, id, tab == "Armor")
        local label = Instance.new("TextLabel")
        label.Name = "ItemName"
        Theme.styleLabel(label, 16, "ivory", true)
        label.Text = name
        label.TextWrapped = true
        label.TextXAlignment = Enum.TextXAlignment.Left
        label.Position = UDim2.fromOffset(62, 2)
        label.Size = UDim2.new(1, -164, 1, -4)
        label.Parent = button
        local badge = Instance.new("TextLabel")
        badge.Name = "Status"
        Theme.styleLabel(badge, 14, "silver", false)
        badge.Size = UDim2.new(0, 92, 1, -12)
        badge.Position = UDim2.new(1, -98, 0, 6)
        badge.TextWrapped = true
        badge.Parent = button
        local focus: Focus = {button=button, action=nil}
        table.insert(rows, {tab=tab, id=id, focus=focus, label=label, badge=badge})
        button.Activated:Connect(function()
            local view = snapshot
            if not view or not list.Visible or not panel.Visible or active ~= tab then return end
            local _, allowed = State.status(tab, id, view)
            if allowed then equip(id) end
        end)
        button.SelectionGained:Connect(function()
            local y = button.Position.Y.Offset
            local top = list.CanvasPosition.Y
            local bottom = y + HEIGHT - list.AbsoluteWindowSize.Y
            list.CanvasPosition = Vector2.new(0, math.max(0, math.max(bottom, math.min(top, y))))
        end)
    end

    local armor: { [string]: State.Item } = {}
    local offered: { string } = {}
    for id, item in Gear.armor do armor[id] = { id=id, name=item.name } end
    for _, chest in Gear.chests do table.insert(offered, chest.armorId) end
    for _, item in State.armorOrder(armor, offered) do add("Armor", item.id, item.name) end
    add("Swords", Gear.starter.id, Gear.starter.name)
    for _, item in Gear.swords do add("Swords", item.id, item.name) end
    add("Swords", Gear.premiumSword.id, Gear.premiumSword.name)

    local function render(view: State.View)
        snapshot = view
        for _, row in rows do
            local status, allowed = State.status(row.tab, row.id, view)
            local button = row.focus.button
            row.focus.action = if allowed then "Wear" else nil
            button.AutoButtonColor = allowed
            button.BackgroundColor3 = ink(if status == "Equipped" then "lifted" else "charcoal")
            row.label.TextColor3 = ink(if status == "Locked" then "silver" else "ivory")
            row.badge.Text = if allowed then "Owned\nEquip" else status
            row.badge.TextColor3 = ink(if status == "Equipped" then "gold" elseif allowed then "ivory" else "silver")
        end
    end
    local function show(tab: State.Tab?, above: TextButton)
        active = tab
        list.Visible = tab ~= nil
        list.CanvasPosition = Vector2.zero
        local count = 0
        local previous: TextButton? = nil
        for _, row in rows do
            local button = row.focus.button
            button.Visible = row.tab == tab
            if button.Visible then
                button.Position = UDim2.fromOffset(2, count * STEP + 2)
                button.NextSelectionUp = previous or above
                button.NextSelectionDown = above
                if previous then previous.NextSelectionDown = button end
                previous = button
                count += 1
            end
        end
        list.CanvasSize = UDim2.fromOffset(0, count * STEP)
    end
    local function cards(): { Focus }
        local result: { Focus } = {}
        for _, row in rows do
            if row.tab == active then table.insert(result, row.focus) end
        end
        return result
    end
    return { list = list, show = show, cards = cards, render = render }
end
return table.freeze({ new = new })
