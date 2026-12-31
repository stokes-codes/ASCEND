--!strict
-- The painted icons on the buttons and cards. A picture shows as soon as Roblox says that it has it, and until then, or if it
-- never comes, the drawn icon stays. ImageLabel.IsLoaded cannot say so: seen in Studio, it changes without a signal, stays
-- true for a moment after a swap, and stays false for a picture nobody can see.
local Pictures = require("../src/client/UI/PowerPicture") :: any
local Icons = require("../src/client/Art/PowerIcons")

-- What was asked of Roblox, and its answers when the test wants them.
local asked: { [number]: number } = {}
local answers: { [number]: (boolean) -> () } = {}
local shelf = Pictures.newShelf(function(assets: { number }, done: (number, boolean) -> ())
    for _, asset in assets do
        asked[asset] = (asked[asset] or 0) + 1
        answers[asset] = function(isThere)
            done(asset, isThere)
        end
    end
end)
local function newSlot(): (any, any, (number?) -> ())
    local image: any, fallback: any = {}, { Visible = true }
    return image, fallback, Pictures.bind(image, fallback, shelf)
end
local function source(asset: number): string
    return "rbxassetid://" .. string.format("%.0f", asset)
end

local image, fallback, show = newSlot()
local function isDrawn(): boolean
    return fallback.Visible and not image.Visible
end
local function isPainted(asset: number): boolean
    return not fallback.Visible and image.Visible and image.Image == source(asset)
end
assert(isDrawn(), "nothing chosen yet")
local states = 0
for _, id in { "Flame", "Frost", "Lightning" } do
    for _, action in { "Basic", "Block", "Parry", "Dodge", "Skill1", "Skill2", "Skill3", "Ultimate" } do
        local set = assert(Icons.of(id, action))
        for _, asset in { set.ready, set.cooldown, set.locked } do
            local isNew = asked[asset] == nil
            show(asset)
            assert(isNew == isDrawn() and (isNew or isPainted(asset)), "a picture that is there needs no wait")
            answers[asset](true)
            assert(isPainted(asset))
            show(asset)
            assert(asked[asset] == 1, "asked twice")
            states += 1
        end
    end
end

-- A second slot gets the same picture at once.
local other, otherFallback, showOther = newSlot()
showOther(Icons.icons.Dodge.ready)
assert(other.Visible and not otherFallback.Visible and asked[Icons.icons.Dodge.ready] == 1)

-- An answer that comes late does not bring back the picture of before.
show(Icons.icons.Flame.ready)
show(Icons.icons.Frost.ready)
answers[Icons.icons.Flame.ready](true)
assert(isDrawn(), "the picture of another power")
answers[Icons.icons.Frost.ready](true)
assert(isPainted(Icons.icons.Frost.ready))
-- One that never comes leaves the drawn icon, and is asked for again the next time.
show(Icons.icons.Lightning.ready)
answers[Icons.icons.Lightning.ready](false)
assert(isDrawn(), "an empty button")
show(nil)
assert(isDrawn())
show(Icons.icons.Lightning.ready)
assert(asked[Icons.icons.Lightning.ready] == 2)
answers[Icons.icons.Lightning.ready](true)
assert(isPainted(Icons.icons.Lightning.ready))

-- Fetched ahead for a power: its card and every button in every state, and nothing of the others.
local ahead = Icons.forPower("Frost")
assert(#ahead == 27 and #Icons.forPower(nil) == 12)
for _, id in { Icons.icons.FrostSkill3.cooldown, Icons.icons.Dodge.cooldown, Icons.icons.Frost.ready } do
    assert(table.find(ahead, id))
end
assert(not table.find(ahead, Icons.icons.FlameSkill1.ready))
shelf.want(ahead)
assert(asked[Icons.icons.FrostSkill3.cooldown] == 1, "it was there already")
assert(asked[Icons.icons.Frost.cooldown] == 1)
print(`Power pictures passed ({states} action states, late and failed loads, power switch)`)
