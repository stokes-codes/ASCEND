--!strict
-- The Robux shop: what is sold, who owns it and what they wear. No purchase may ever be granted that Roblox does not confirm.
local Service = require("../src/server/Store/StoreService") :: any
local Store = require("../src/shared/Store") :: any
local StorePanel = require("../src/client/UI/StorePanel") :: any
local Theme = require("../src/client/UI/Slice0UITheme") :: any

local count = 0
local function check(passed: any, label: string)
    count += 1
    if not passed then
        error(label, 2)
    end
end

-- What is sold --
local seen: { [string]: boolean }, perSlot = {}, {} :: { [string]: number }
local inPass: { [string]: number } = {}
for id, look in Store.looks do
    check(table.find(Store.slots, look.slot) ~= nil, `{id}: slot`)
    perSlot[look.slot] = (perSlot[look.slot] or 0) + 1
    for _, color in { look.main, look.core } do
        check(#color == 3 and math.min(color[1], color[2], color[3]) >= 0 and math.max(color[1], color[2], color[3]) <= 255, `{id}: color`)
        -- The gold of the enemies' warnings must stay theirs.
        check(not (color[1] > 225 and color[2] > 170 and color[2] < 215 and color[3] < 110), `{id} looks like a warning`)
    end
end
for _, pass in Store.all do
    check(not seen[pass.id], `{pass.id} is there twice`)
    seen[pass.id] = true
    check(pass.passId == 0, `{pass.id}: Joshua has not made a pass yet`)
    check(#pass.name > 0 and #pass.name <= 20 and #pass.line > 0 and #pass.line <= 60, `{pass.id}: words`)
    check((#pass.gives > 0) ~= (pass.gear ~= nil), `{pass.id} gives nothing, or a look and gear`)
    local slots: { [string]: boolean } = {}
    for _, look in pass.gives do
        check(Store.looks[look] ~= nil, `{pass.id}: no look {look}`)
        inPass[look] = (inPass[look] or 0) + 1
        check(not slots[Store.looks[look].slot], `{pass.id} gives two of one slot`)
        slots[Store.looks[look].slot] = true
    end
    for key in pass do
        check(table.find({ "id", "name", "line", "passId", "picture", "gives", "floor", "rarity", "gear" }, key) ~= nil, `{pass.id}: what is {key}?`)
    end
end
for id in Store.looks do
    check(inPass[id] == 1, `{id} is in {tostring(inPass[id])} passes`)
end
check(Store.passes[1].id == "Vip" and #Store.passes[1].gives == 4 and #Store.passes == 9, "VIP, a sword, an armor and six looks")
-- Joshua, 2027-01-01, ordered a sword and an armor for Robux. Nothing else for Robux changes a fight, and the card says what
-- they do, in the words of the Gold shop.
local Gear = require("../src/shared/Gear") :: any
local GearState = require("../src/client/UI/GearState") :: any
local arms = {}
for _, pass in Store.all do
    if pass.gear then
        local item = Gear.armor[pass.gear] or Gear.swordById(pass.gear)
        check(item ~= nil and item.isPremium == true and item.name == pass.name, `{pass.id}: no such gear`)
        check(table.find(Store.passes, pass) ~= nil, `{pass.id} is not for sale`)
        arms[pass.gear] = pass
        local line = string.lower(pass.line)
        for _, effect in GearState.effects({ protection = item.protection or 0, power = item.power }) do
            local number = string.match(effect, "^(%d+%%)")
            check(number ~= nil and string.find(line, number :: string, 1, true) ~= nil, `{pass.id} does not say {effect}`)
        end
    end
end
check(arms.eclipse_blade ~= nil and arms.eclipse_plate ~= nil, "the sword and the armor")
check(Store.lookOf(arms.eclipse_blade).slot == "Sword" and Store.lookOf(arms.eclipse_plate).slot == "Armor", "their kinds")
check(Store.lookOf(Store.passes[1]) == Store.looks.VipCape, "a look by its first piece")
check(not string.find(StorePanel.copy.note, "Looks only"), "the shop says that nothing makes you stronger")
for _, pass in Store.passes do
    check(pass.floor == nil, `{pass.id} is for sale and earned`)
end
local lastFloor = 0
for _, pass in Store.earned do
    check(pass.floor > lastFloor and pass.floor <= 100, `{pass.id}: floor {pass.floor}`)
    lastFloor = pass.floor
end
check(#Store.earned == 30 and #Store.all == 64, "thirty looks to earn, and 25 out of crates")
local KitIndex = require("../src/client/Art/KitIndex") :: any
for id in arms do check(KitIndex.find(id) ~= nil, `{id}: no model`) end
for id, look in Store.looks do
    check(look.model == nil or KitIndex.find(look.model) ~= nil, `{id}: no model {look.model}`)
    check(look.model ~= nil or look.slot == "Aura" or look.slot == "Trail", `{id} has no model`)
end

-- Requests --
check(Service.parse({ action = "Buy", id = "Vip" }) ~= nil, "a plain request")
for index, bad in { 5, "Buy", {}, { action = "Buy" }, { action = "Steal", id = "Vip" }, { action = "Buy", id = 3 },
    { action = "Buy", id = string.rep("x", 99) }, { action = "Buy", id = "Vip", price = 0 } } :: { any } do
    check(Service.parse(bad) == nil, `bad request {index}`)
end

-- Owning and wearing --
local PASSES = {
    { id = "Vip", passId = 11, gives = { "CapeA", "HaloA" } },
    { id = "CapeB", passId = 12, gives = { "CapeB" } },
    { id = "Later", passId = 0, gives = { "HaloB" } },
    { id = "Low", passId = 0, floor = 5, gives = { "CapeC" } },
    { id = "High", passId = 0, floor = 50, gives = { "HaloC" } },
}
local LOOKS = { CapeA = { slot = "Cape" }, HaloA = { slot = "Halo" }, CapeB = { slot = "Cape" }, HaloB = { slot = "Halo" }, CapeC = { slot = "Cape" }, HaloC = { slot = "Halo" } }
type Fake = { service: any, real: { [number]: boolean }, prompts: { number }, state: any, here: { [string]: boolean }, broken: boolean, waited: number }
local function setup(isFree: boolean): Fake
    local fake: Fake = { service = nil, real = {}, prompts = {}, state = {}, here = { ann = true }, broken = false, waited = 0 }
    fake.service = Service.new({
        passes = PASSES, looks = LOOKS, isFree = isFree,
        ownsPass = function(_player: any, passId: number): boolean
            if fake.broken then
                error("HTTP 500")
            end
            return fake.real[passId] == true
        end,
        prompt = function(_player: any, passId: number)
            table.insert(fake.prompts, passId)
        end,
        isHere = function(player: any): boolean
            return fake.here[player] == true
        end,
        wait = function(seconds: number)
            fake.waited += seconds
        end,
        onChanged = function(player: any, owned: { string }, worn: { [string]: string })
            fake.state[player] = { owned = table.concat(owned, ","), worn = worn }
        end,
    })
    return fake
end

local f = setup(false)
f.service.Load("ann")
check(f.state.ann.owned == "" and next(f.state.ann.worn) == nil, "starts with nothing")
check(f.service.Wear("ann", "Vip").reason == "NotOwned", "wears what is not theirs")
check(f.service.Buy("ann", "Nope").reason == "Invalid" and f.service.Buy("ann", "Later").reason == "NotForSale", "nothing to buy")
check(#f.prompts == 0, "asked for money for nothing")
check(f.service.Buy("ann", "Vip").ok and f.prompts[1] == 11 and #f.prompts == 1, "Roblox asks")
check(f.state.ann.owned == "", "owned before it was paid")
-- A client can claim a purchase that never happened.
f.service.Purchased("ann", 11, true)
check(f.state.ann.owned == "" and f.waited > 5, "a claimed purchase was granted")
f.service.Purchased("ann", 11, false)
f.service.Purchased("ann", 999, true)
check(f.state.ann.owned == "", "a closed window or a strange pass was granted")
f.real[11] = true
f.service.Purchased("ann", 11, true)
check(f.state.ann.owned == "Vip" and f.state.ann.worn.Cape == "CapeA" and f.state.ann.worn.Halo == "HaloA", "paid, but not worn")
check(f.service.Buy("ann", "Vip").reason == "Owned" and #f.prompts == 1, "paid twice")
f.real[12] = true
f.service.Purchased("ann", 12, true)
check(f.state.ann.owned == "Vip,CapeB" and f.state.ann.worn.Cape == "CapeB" and f.state.ann.worn.Halo == "HaloA", "one look per slot")
f.service.TakeOff("ann", "Vip")
check(f.state.ann.worn.Cape == "CapeB" and f.state.ann.worn.Halo == nil, "took off something else")
check(f.service.Wear("ann", "Vip").ok and f.state.ann.worn.Cape == "CapeA", "changes back")
-- Roblox does not answer: nobody loses anything.
f.broken = true
check(f.service.Wear("ann", "CapeB").ok and f.state.ann.worn.Cape == "CapeB", "an outage took a cape away")
f.service.Load("ann")
check(f.state.ann.owned == "Vip,CapeB", "an outage took it all away")
f.broken = false
-- A free trial that ended.
f.real[11] = nil
f.service.Wear("ann", "Vip")
check(f.state.ann.owned == "CapeB" and f.state.ann.worn.Halo == nil and f.state.ann.worn.Cape == "CapeB", "a trial that ended goes on")
-- Bought another day: there again on arrival, nothing worn yet.
f.service.Forget("ann")
f.service.Load("ann")
check(f.state.ann.owned == "CapeB" and next(f.state.ann.worn) == nil, "owned on arrival")
-- Left while Roblox was asked.
f.service.Forget("ann")
f.here.ann, f.state.ann = false, nil
f.service.Load("ann")
f.service.Purchased("ann", 12, true)
check(f.state.ann == nil, "somebody who left has a state")

check(StorePanel.buttonText({ isOwned = false, isWorn = false, isFree = true, isBusy = false, floor = 12 }) == "Clear Floor 12", "what an earned look asks for")
check(StorePanel.buttonText({ isOwned = true, isWorn = false, isFree = true, isBusy = false, floor = 12 }) == "Wear", "an earned look that is there")
-- Looks that only climbing gives: never for sale, never given away.
for _, isFree in { false, true } do
    local e: Fake = setup(isFree)
    e.service.Earn("ann", 99)
    check(e.state.ann == nil, "earned before arriving")
    e.service.Load("ann")
    check(e.service.Buy("ann", "Low").reason == "NotEarned" and #e.prompts == 0, "an earned look was sold")
    e.service.Earn("ann", 4)
    check(e.state.ann.owned == "", "too low")
    e.service.Earn("ann", 5)
    check(e.state.ann.owned == "Low" and next(e.state.ann.worn) == nil, "earned, and not put on by itself")
    e.service.Earn("ann", 5)
    e.service.Earn("ann", 1)
    check(e.state.ann.owned == "Low", "a lower floor took it away")
    check(e.service.Wear("ann", "Low").ok and e.state.ann.worn.Cape == "CapeC", "it can be worn")
    e.service.Load("ann")
    check(e.state.ann.owned == "Low" and e.state.ann.worn.Cape == "CapeC", "asking Roblox took it away")
    e.service.Earn("ann", 80)
    check(e.state.ann.owned == "Low,High", "everything up to that floor")
end

-- A test place gives away what has no pass yet, and only that.
local g: Fake = setup(true)
g.service.Load("ann")
check(g.service.Buy("ann", "Later").ok and g.state.ann.owned == "Later" and g.state.ann.worn.Halo == "HaloB", "free in a test place")
check(g.service.Buy("ann", "Vip").ok and #g.prompts == 1 and g.state.ann.owned == "Later", "a real pass costs in a test place too")
g.service.Load("ann")
check(g.state.ann.owned == "Later", "looking again took the free one away")

-- Roblox answers late, and not in the order it was asked. Every question waits here until the test answers it.
type Slow = { service: any, asked: { { passId: number, answer: (any) -> () } }, waits: { () -> () }, state: any, told: number, isHere: boolean }
local function slowSetup(): Slow
    local slow: Slow = { service = nil, asked = {}, waits = {}, state = nil, told = 0, isHere = true }
    local function hold(list: { any }, make: (thread: thread) -> any): any
        table.insert(list, make(coroutine.running()))
        return coroutine.yield()
    end
    slow.service = Service.new({
        passes = PASSES, looks = LOOKS, isFree = false,
        ownsPass = function(_player: any, passId: number): boolean
            local answer = hold(slow.asked, function(thread)
                return { passId = passId, answer = function(value: any) assert(coroutine.resume(thread, value)) end }
            end)
            if answer == "down" then
                error("HTTP 500")
            end
            return answer
        end,
        prompt = function() end,
        isHere = function(): boolean return slow.isHere end,
        wait = function()
            hold(slow.waits, function(thread)
                return function() assert(coroutine.resume(thread)) end
            end)
        end,
        onChanged = function(_player: any, owned: { string }, worn: { [string]: string })
            slow.told += 1
            slow.state = { owned = table.concat(owned, ","), worn = worn }
        end,
    })
    return slow
end
local function run(act: any, ...: any)
    assert(coroutine.resume(coroutine.create(act), ...))
end
-- Ann arrives and owns both.
local function arrived(): Slow
    local slow = slowSetup()
    run(slow.service.Load, "ann")
    slow.asked[1].answer(true)
    slow.asked[2].answer(true)
    assert(slow.state.owned == "Vip,CapeB")
    table.clear(slow.asked)
    return slow
end

local s = arrived()
run(s.service.Wear, "ann", "Vip")
run(s.service.Wear, "ann", "Vip")
s.asked[2].answer(false)
s.asked[1].answer(true)
check(s.state.owned == "CapeB" and next(s.state.worn) == nil, "an old yes beat a newer no")
s = arrived()
run(s.service.Wear, "ann", "Vip")
run(s.service.Wear, "ann", "Vip")
s.asked[2].answer("down")
s.asked[1].answer(true)
check(s.state.owned == "Vip,CapeB" and s.state.worn.Cape == "CapeA", "no answer is not a newer answer")

s = arrived()
run(s.service.Wear, "ann", "Vip")
run(s.service.Wear, "ann", "CapeB")
s.asked[2].answer(true)
s.asked[1].answer(true)
check(s.state.worn.Cape == "CapeB", "the cape that was chosen first came back")
check(s.state.worn.Halo == "HaloA", "the halo was not replaced by anything")
s = arrived()
run(s.service.Wear, "ann", "Vip")
s.service.TakeOff("ann", "Vip")
s.asked[1].answer(true)
check(next(s.state.worn) == nil, "taken off, and it came back")
s = arrived()
run(s.service.Wear, "ann", "Vip")
s.asked[1].answer(true)
run(s.service.Wear, "ann", "CapeB")
s.service.TakeOff("ann", "Vip")
s.asked[2].answer(true)
check(s.state.worn.Cape == "CapeB" and s.state.worn.Halo == nil, "taking one off stopped the other")
-- Somebody buys, waits for Roblox and puts something else on meanwhile.
s = arrived()
run(s.service.Purchased, "ann", 11, true)
run(s.service.Wear, "ann", "CapeB")
s.asked[2].answer(true)
s.asked[1].answer(true)
check(s.state.worn.Cape == "CapeB" and s.state.worn.Halo == "HaloA", "a purchase changed a newer choice")

-- A purchase check that takes something away shows that, once.
s = arrived()
run(s.service.Wear, "ann", "Vip")
s.asked[1].answer(true)
s.told = 0
run(s.service.Purchased, "ann", 11, true)
s.asked[2].answer(false)
check(s.state.owned == "CapeB" and next(s.state.worn) == nil and s.told == 1, "lost, but still shown")
s.waits[1]()
s.asked[3].answer(false)
check(s.told == 1, "nothing changed, nothing to tell")

-- Nobody asks about somebody who left.
s = slowSetup()
run(s.service.Load, "ann")
s.isHere = false
s.asked[1].answer(true)
check(#s.asked == 1 and s.told == 0, "went on asking on arrival")
s = arrived()
run(s.service.Purchased, "ann", 11, true)
s.asked[1].answer(false)
s.isHere = false
s.service.Forget("ann")
s.waits[1]()
check(#s.asked == 1, "went on asking after the purchase")

-- Pictures: 0 until they are uploaded.
for _, pass in Store.passes do
    check(type(pass.picture) == "number" and pass.picture >= 0 and pass.picture % 1 == 0, pass.id .. ": picture")
end
for _, name in { "header", "vipRibbon" } do
    local id = Store.art[name]
    check(type(id) == "number" and id >= 0 and id % 1 == 0, "art " .. name)
end
check(StorePanel.imageOf(0) == "" and StorePanel.imageOf(123) == "rbxassetid://123", "image address")

-- The screen --
check(StorePanel.buttonText({ isOwned = false, isWorn = false, isFree = true, isBusy = false }) == "Try it free", "free")
check(StorePanel.buttonText({ isOwned = false, isWorn = false, isFree = false, price = 199, isBusy = false }) == "199 Robux", "a price")
check(StorePanel.buttonText({ isOwned = false, isWorn = false, isFree = false, isBusy = false }) == "Buy", "no price yet")
check(StorePanel.buttonText({ isOwned = true, isWorn = false, isFree = false, isBusy = false }) == "Wear", "owned")
check(StorePanel.buttonText({ isOwned = true, isWorn = true, isFree = false, isBusy = false }) == "Take off", "worn")
for _, size in { { 1920, 1080 }, { 1280, 720 }, { 1198, 419 }, { 844, 390 }, { 768, 1024 }, { 667, 317 }, { 568, 320 }, { 390, 786 }, { 360, 640 }, { 320, 510 } } do
    local width, height = size[1], size[2]
    local at = `{width}x{height}`
    local layout = StorePanel.measure(width, height, #Store.passes)
    local panel = layout.panel
    check(panel.x >= 0 and panel.y >= 0 and panel.x + panel.w <= width and panel.y + panel.h <= height, `{at}: the panel leaves the screen`)
    for _, name in { "title", "close", "note", "list" } do
        local rect = layout[name]
        check(rect.w > 0 and rect.h > 0 and rect.x >= 0 and rect.y >= 0 and rect.x + rect.w <= panel.w and rect.y + rect.h <= panel.h, `{at}: {name}`)
        for _, other in { "title", "close", "note", "list" } do
            check(other == name or not Theme.rectsOverlap(rect, layout[other]), `{at}: {name} covers {other}`)
        end
    end
    check(layout.close.w >= 44 and layout.list.h >= 100, `{at}: the list has room`)
    check(#layout.cards == #Store.passes, `{at}: cards`)
    local header = layout.header
    check(header.x == 0 and header.y == 0 and header.w == panel.w and header.h >= layout.note.y + layout.note.h, `{at}: the strip is behind the title`)
    check(not Theme.rectsOverlap(header, layout.list), `{at}: the strip covers the list`)
    local isRoomy = width >= 768 and height >= 700
    for index, card in layout.cards do
        local frame = card.frame
        -- The previews are square, and a stretched or tiny one sells nothing.
        check(card.picture.w == card.picture.h and card.picture.w >= (if isRoomy then 180 else 100), `{at}: picture {index} is {card.picture.w}x{card.picture.h}`)
        check(frame.x >= 2 and frame.y >= 2 and frame.x + frame.w <= layout.list.w - 6 and frame.y + frame.h <= layout.canvas - 2, `{at}: card {index} leaves the list`)
        check(card.button.h >= 44 and card.button.w >= 100 and card.name.w >= 110, `{at}: card {index} is too small`)
        local parts = { card.picture, card.name, card.line, card.button }
        for first, a in parts do
            check(a.x >= 0 and a.y >= 0 and a.x + a.w <= frame.w and a.y + a.h <= frame.h, `{at}: part {first} leaves card {index}`)
            for second = first + 1, #parts do
                check(not Theme.rectsOverlap(a, parts[second]), `{at}: parts {first} and {second} of card {index}`)
            end
        end
        for other = index + 1, #layout.cards do
            check(not Theme.rectsOverlap(frame, layout.cards[other].frame), `{at}: cards {index} and {other}`)
        end
    end
end
-- A card gets its picture when it is in sight, or one row below. There are thirty with a model of their own.
do
    local layout = StorePanel.measure(1280, 720, 37)
    local function near(index: number, scroll: number): boolean
        return StorePanel.isNear(layout.cards[index].frame, scroll, layout.list.h)
    end
    check(near(1, 0) and near(4, 0) and not near(30, 0), "the first cards first")
    local below = layout.cards[30].frame.y
    check(near(30, below) and not near(1, below), "the others once they are scrolled to")
    local all = 0
    for index in layout.cards do
        all += if near(index, 0) then 1 else 0
    end
    check(all <= 16, `{all} pictures at once`)
end

print(`Robux shop checks passed ({count})`)
