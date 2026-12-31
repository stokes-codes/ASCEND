--!strict
-- Teammates wear what the server says they wear, on every screen.
local OthersGear = require("../src/client/Effects/OthersGear") :: any

local count = 0
local function check(passed: boolean, label: string)
    count += 1
    if not passed then
        error(label, 2)
    end
end
local function signal(): any
    local made: any = { listeners = {} }
    function made:Connect(act: any): any
        self.listeners[act] = true
        return { Disconnect = function() self.listeners[act] = nil end }
    end
    function made.fire(...: any)
        for act in table.clone(made.listeners) do
            act(...)
        end
    end
    function made.size(): number
        local size = 0
        for _ in made.listeners do size += 1 end
        return size
    end
    return made
end
local function newBody(parts: number): any
    return { parts = parts, ChildAdded = signal(), armor = nil, sword = nil }
end
local function limb(isPart: boolean): any
    return { IsA = function(_: any, class: string) return isPart and class == "BasePart" end }
end
local function newPlayer(character: any): any
    local values: { [string]: any }, changed: { [string]: any } = {}, {}
    local made: any = { Character = character, CharacterAdded = signal(), CharacterAppearanceLoaded = signal() }
    function made:GetAttribute(name: string): any return values[name] end
    function made:GetAttributeChangedSignal(name: string): any
        changed[name] = changed[name] or signal()
        return changed[name]
    end
    function made.set(name: string, value: any)
        values[name] = value
        if changed[name] then changed[name].fire() end
    end
    return made
end

local queue: { () -> () } = {}
local function flush()
    while #queue > 0 do
        (table.remove(queue, 1) :: any)()
    end
end
local dressed = 0
local skills: any = {
    hasLimbs = function(body: any): boolean return body.parts >= 5 end,
    dress = function(body: any, id: any) dressed += 1 body.armor = id body.ChildAdded.fire(limb(false)) end,
    hold = function(body: any, id: any) body.sword = id body.ChildAdded.fire(limb(false)) end,
    later = function(act: () -> ()) table.insert(queue, act) end,
}

local me, friend = newPlayer(newBody(6)), newPlayer(newBody(6))
me.set("WornArmor", "ashen_guard")
friend.set("WornArmor", "sentinel_plate")
friend.set("WornSword", "vaultsplitter")
local players: any = { PlayerAdded = signal(), PlayerRemoving = signal(), GetPlayers = function() return { me, friend } end }
OthersGear.start(players, me, skills)
flush()
check(friend.Character.armor == "sentinel_plate" and friend.Character.sword == "vaultsplitter", "a teammate who is there already wears their gear")
check(me.Character.armor == nil, "the own body belongs to GearController, chest scene and all")

-- Two changes at once are one new outfit.
dressed = 0
friend.set("WornArmor", "ashen_guard")
friend.set("WornSword", "gravebrand")
flush()
check(dressed == 1 and friend.Character.armor == "ashen_guard" and friend.Character.sword == "gravebrand", "a change in the shop shows, once")
friend.set("WornArmor", nil)
flush()
check(friend.Character.armor == nil and friend.Character.sword == "gravebrand", "taken off armor goes")
friend.set("WornArmor", 7)
flush()
check(friend.Character.armor == nil, "only a name is armor")
friend.set("WornArmor", "ashen_guard")
flush()

-- A new body arrives part by part, and the old one is left alone.
local old, new = friend.Character, newBody(0)
friend.Character = new
friend.CharacterAdded.fire(new)
flush()
check(new.armor == nil, "a body without arms waits")
dressed = 0
for parts = 1, 6 do
    new.parts = parts
    new.ChildAdded.fire(limb(true))
end
flush()
check(new.armor == "ashen_guard" and new.sword == "gravebrand" and dressed == 1, "the new body is dressed once its limbs are there")
check(old.ChildAdded.size() == 0, "nobody listens to the old body")
friend.CharacterAppearanceLoaded.fire(new)
flush()
check(dressed == 2, "the player's own look can change the size of the body")

-- Somebody joins, and somebody leaves before their turn comes.
local late = newPlayer(nil)
late.set("WornSword", "vaultsplitter")
players.PlayerAdded.fire(late)
flush()
late.Character = newBody(6)
late.CharacterAdded.fire(late.Character)
flush()
check(late.Character.sword == "vaultsplitter", "who joins later is dressed too")
late.set("WornSword", "gravebrand")
players.PlayerRemoving.fire(late)
flush()
check(late.Character.sword == "vaultsplitter" and late.Character.ChildAdded.size() == 0, "who left is left alone")

print(`Teammates' gear checks passed ({count})`)
