--!strict
-- Crates: six tiers that give one look each, for Gold that is only earned. The odds on the screen have to be the real ones,
-- nobody may pay without getting something, and nothing from the Robux shop or from a cleared floor may be in a crate.
-- Expected values are the provisional numbers of 2026-12-31, written out by hand.
local Crates = require("../src/shared/Crates") :: any
local CrateMotion = require("../src/client/Effects/CrateMotion") :: any
local CratePanel = require("../src/client/UI/CratePanel") :: any
local CrateService = require("../src/server/Store/CrateService") :: any
local DataService = require("../src/server/Data/DataService") :: any
local KitIndex = require("../src/client/Art/KitIndex") :: any
local Store = require("../src/shared/Store") :: any
local StoreService = require("../src/server/Store/StoreService") :: any

local count = 0
local function check(passed: any, label: string)
    count += 1
    if not passed then
        error(label, 2)
    end
end

-- Tiers and odds --
local EXPECTED = {
    { "ashen", 50, 20, { 8000, 1800, 190, 10, 0 } }, { "ember", 120, 48, { 6200, 3000, 700, 96, 4 } },
    { "crimson", 250, 100, { 4400, 3600, 1650, 320, 30 } }, { "rift", 450, 180, { 2400, 4200, 2500, 800, 100 } },
    { "oath", 700, 280, { 800, 3600, 3800, 1500, 300 } }, { "throne", 1000, 400, { 0, 1800, 4500, 2900, 800 } },
}
local NAMES = { "Common", "Rare", "Epic", "Legendary", "Mythic" }
check(#Crates.crates == 6 and #Crates.rarities == 5, "six crates, five rarities")
for index, row in EXPECTED :: { any } do
    local crate, sum = Crates.crates[index], 0
    check(crate.id == row[1] and crate.price == row[2] and crate.back == row[3], `{row[1]}: price`)
    for place, name in NAMES do
        check(Crates.rarities[place].id == name and crate.odds[name] == row[4][place], `{row[1]}: {name}`)
        sum += crate.odds[name]
    end
    check(sum == 10000, `{row[1]}: the odds are {sum}`)
    check(crate.price <= 1000 and crate.back < crate.price, `{row[1]}: a repeat may not earn Gold`)
end
for index = 2, 6 do
    local low, high = Crates.crates[index - 1].odds, Crates.crates[index].odds
    check(high.Mythic > low.Mythic and high.Legendary > low.Legendary and high.Common < low.Common, `crate {index} is not better`)
end

-- What is inside --
local pool = Crates.pool(Store.all)
local sizes = { Common = 8, Rare = 6, Epic = 5, Legendary = 4, Mythic = 2 }
for name, size in sizes do
    check(#pool[name] == size, `{name}: {#pool[name]} looks`)
end
check(#Store.crated == 25, "25 looks only from crates")
for _, pass in Store.crated do
    check(pass.passId == 0 and pass.floor == nil and sizes[pass.rarity], `{pass.id} is for sale, or from a floor`)
end
for _, list in { Store.passes, Store.earned } do
    for _, pass in list do
        check(pass.rarity == nil, `{pass.id} would be in a crate`)
    end
end
-- A finish is one of Gemini's models with other colors, and nothing that has to be uploaded.
local finishes = 0
for _, pass in Store.crated do
    for _, id in pass.gives do
        local look = Store.looks[id]
        if look.model then
            local finish = KitIndex.finishes[look.model]
            check(finish ~= nil, `{id}: {look.model} is no finish`)
            finishes += 1
            local made, plain = KitIndex.find(look.model), KitIndex.find(finish.of)
            for name, piece in plain.pieces do
                local other = made.pieces[name]
                check(other.mesh == piece.mesh and other.size == piece.size and other.look ~= piece.look, `{id}: {name}`)
                local old, new = plain.looks[piece.look], made.looks[other.look]
                check(new.surface == old.surface and new.glow == old.glow and new.metal == old.metal, `{id}: {name} is another material`)
                check(if old.surface then new.tint == finish.tint elseif old.glow then new.color == finish.glow else new.color == finish.trim, `{id}: {name} has the old color`)
            end
        end
    end
end
check(finishes == 17, `{finishes} finishes`)

-- The numbers on the screen --
check(Crates.percent(8000) == "80%" and Crates.percent(4) == "0.04%" and Crates.percent(1650) == "16.5%" and Crates.percent(0) == "0%", "percent")
local function chance(index: number, rarity: string): string
    return Crates.percent(Crates.share(Crates.crates[index], rarity, pool))
end
check(chance(1, "Common") == "10%" and chance(1, "Legendary") == "0.025%" and chance(1, "Mythic") == "0%", "odds of one look, first crate")
check(chance(2, "Mythic") == "0.02%" and chance(6, "Mythic") == "4%" and chance(6, "Legendary") == "7.25%", "odds of one look, others")
local rows = Crates.contents(Crates.crates[6], Store.all)
check(#rows == 17 and rows[1].rarity == "Mythic" and rows[17].rarity == "Rare", "the best first, and nothing that cannot come")
local total = 0
for _, row in Crates.contents(Crates.crates[3], Store.all) do
    total += row.share
end
check(math.abs(total - 10000) < 1e-6, "everything together is 100 %")

-- Opening one --
local ada, bo = { UserId = 1 }, { UserId = 2 }
local function setup(gold: number): any
    local s: any = { open = true, rolls = {}, asked = {}, given = {} }
    local data = DataService.new()
    s.data = data
    if gold > 0 then
        data.applyGrant(ada, "Gold", gold, "start", function(profile: any) profile.gold += gold end)
    end
    s.service = CrateService.new({
        crates = Crates.crates, rarities = NAMES, pool = pool,
        getProfile = data.service.GetProfile, applyGrant = data.applyGrant,
        isShopOpen = function() return s.open end,
        give = function(player: any, id: string) table.insert(s.given, `{player.UserId}:{id}`) end,
        random = function(most: number): number
            table.insert(s.asked, most)
            return table.remove(s.rolls, 1) or 1
        end,
    })
    function s.gold(): number return data.service.GetProfile(ada).gold end
    return s
end

local s = setup(300)
s.rolls = { 1, 3 }
local first = s.service.Open(ada, "ember")
check(first.ok and first.rarity == "Common" and first.item == pool.Common[3] and first.isNew and first.back == 0, "the first look")
check(s.gold() == 180 and s.given[1] == `1:{pool.Common[3]}` and s.asked[1] == 10000 and s.asked[2] == 8, "paid once, and given")
s.rolls = { 6200, 3 }
local again = s.service.Open(ada, "ember")
check(again.ok and not again.isNew and again.back == 48 and s.gold() == 108 and #s.given == 1, "a look they have gives Gold back")
check(s.service.Open(ada, "ember").reason == "NotEnoughGold" and s.gold() == 108, "not enough")
check(s.service.Open(ada, "nope").ok == false, "a refusal is not a success")
check(s.service.Open(ada, "nope").reason == "Invalid" and s.service.Open(ada, "Rare").reason == "Invalid", "no such crate")
s.open = false
check(s.service.Open(ada, "ashen").reason == "InRun" and s.gold() == 108, "in a fight")
check(table.concat(s.service.Owned(ada), ",") == pool.Common[3] and #s.service.Owned(bo) == 0, "remembered, by player")

-- Every edge of the odds.
for index, row in EXPECTED :: { any } do
    local below = 0
    for place, name in NAMES do
        local weight = row[4][place]
        if weight > 0 then
            for _, roll in { below + 1, below + weight } do
                local edge = setup(1000)
                edge.rolls = { roll, 1 }
                check(edge.service.Open(ada, row[1]).rarity == name, `{row[1]}: roll {roll} is not {name}`)
            end
        end
        below += weight
    end
end

-- Many openings come out as the screen says, and Gold never comes from nowhere.
math.randomseed(7)
for _, index in { 1, 6 } do
    local crate = Crates.crates[index]
    local many = setup(1000)
    many.service = CrateService.new({
        crates = Crates.crates, rarities = NAMES, pool = pool,
        getProfile = function() return { gold = 1e9 } end, applyGrant = function() return { ok = true } end,
        isShopOpen = function() return true end, give = function() end,
        random = function(most: number): number return math.random(most) end,
    })
    local got: { [string]: number } = {}
    for _ = 1, 40000 do
        local result = many.service.Open(ada, crate.id)
        got[result.rarity] = (got[result.rarity] or 0) + 1
    end
    for name, weight in crate.odds do
        check(math.abs((got[name] or 0) / 40000 - weight / 10000) < 0.01, `{crate.id}: {name} came {got[name]} times`)
    end
end

-- Requests --
check(CrateService.parse({ id = "ashen", token = 3 }).id == "ashen", "a plain request")
check(CrateService.parse({ id = string.rep("a", 24), token = 1 }).token == 1, "the first request")
for index, bad in { 5, {}, { id = "ashen" }, { id = 3, token = 1 }, { id = "ashen", token = 0 }, { id = "ashen", token = 1.5 }, { id = "ashen", token = 0 / 0 },
    { id = string.rep("x", 50), token = 1 }, { id = "ashen", token = 1, price = 0 }, { id = "ashen", token = "1" } } :: { any } do
    check(CrateService.parse(bad) == nil, `bad request {index}`)
end

-- With the real shop: worn like every other look, never bought, and there again after leaving --
local shown: any, kept = nil, { pool.Mythic[1] }
local shop = StoreService.new({
    passes = Store.all, looks = Store.looks, isFree = true, ownsPass = function() return false end, prompt = function() error("asked for Robux") end,
    isHere = function() return true end, wait = function() end,
    kept = function() return kept end,
    onChanged = function(_player: any, owned: { string }, worn: any) shown = { owned = table.concat(owned, ","), worn = worn } end,
})
shop.Give("ada", pool.Rare[1])
check(shown == nil, "given before arriving")
shop.Load("ada")
check(shown.owned == pool.Mythic[1], "not there again after leaving")
check(shop.Buy("ada", pool.Rare[1]).reason == "NotEarned" and shop.Wear("ada", pool.Rare[1]).reason == "NotOwned", "taken without a crate")
shop.Give("ada", pool.Rare[1])
check(string.find(shown.owned, pool.Rare[1], 1, true) and next(shown.worn) == nil, "given, and not put on by itself")
check(shop.Wear("ada", pool.Rare[1]).ok and next(shown.worn) ~= nil, "it can be worn")
shop.Give("ada", "VipCape")
shop.Give("ada", "Vip")
check(not string.find(shown.owned, "Vip", 1, true), "a crate gave VIP away")

-- The screen --
for _, size in { { 568, 320 }, { 667, 375 }, { 844, 390 }, { 1024, 768 }, { 1280, 720 }, { 1920, 1080 }, { 390, 844 } } do
    local layout = CratePanel.measure(size[1], size[2])
    local label = `{size[1]} x {size[2]}`
    local panel = layout.panel
    check(panel.x >= 0 and panel.y >= 0 and panel.x + panel.w <= size[1] and panel.y + panel.h <= size[2], `{label}: panel`)
    local boxes: { any } = { layout.title, layout.gold, layout.back, layout.close, layout.picture, layout.name, layout.open, layout.note, layout.list }
    table.move(layout.tabs, 1, #layout.tabs, #boxes + 1, boxes)
    table.move(layout.odds, 1, #layout.odds, #boxes + 1, boxes)
    check(#layout.tabs == 6 and #layout.odds == 5, `{label}: rows`)
    for a, one in boxes do
        check(one.w > 0 and one.h > 0 and one.x >= 0 and one.y >= 0 and one.x + one.w <= panel.w + 0.01 and one.y + one.h <= panel.h + 0.01, `{label}: box {a} is outside`)
        for b = a + 1, #boxes do
            local two = boxes[b]
            check(one.x + one.w <= two.x + 0.01 or two.x + two.w <= one.x + 0.01 or one.y + one.h <= two.y + 0.01 or two.y + two.h <= one.y + 0.01, `{label}: {a} is on {b}`)
        end
    end
    for _, press in { layout.back, layout.close, layout.open, layout.tabs[1] } do
        check(press.w >= 44 and press.h >= 44, `{label}: too small to touch`)
    end
    check(layout.list.h >= 72, `{label}: no room for what is inside`)
    local reveal = CratePanel.measureReveal(panel.w, panel.h)
    local last = 0
    for _, box in { reveal.picture, reveal.rarity, reveal.name, reveal.line, reveal.wear } do
        check(box.y >= last - 0.01 and box.x >= 0 and box.x + box.w <= panel.w, `{label}: reveal`)
        last = box.y + box.h
    end
    check(last <= panel.h and reveal.wear.h >= 44 and reveal.wear.x + reveal.wear.w <= reveal.again.x and reveal.again.x + reveal.again.w <= reveal.done.x
        and reveal.done.x + reveal.done.w <= panel.w, `{label}: reveal buttons`)
end
check(CratePanel.openText(250, 300, false) == "Open for 250 Gold" and CratePanel.openText(250, 200, false) == "50 more Gold", "button")
check(CratePanel.openText(250, nil, false) == "Open for 250 Gold" and CratePanel.openText(250, 300, true) == "One moment...", "button, busy")
check(CratePanel.resultText({ isNew = true, back = 0 }) == "New look" and CratePanel.resultText({ isNew = false, back = 48 }) == "You have it already. 48 Gold back.", "result")

-- The moment it opens: the light climbs up to the rarity and never past it, and the look is there at the end --
for _, reduced in { false, true } do
    for rarity = 1, 5 do
        local last = 1
        for step = 0, 200 do
            local age = step / 200 * CrateMotion.SECONDS
            local look = CrateMotion.sample(age, rarity, reduced)
            check(look.rarity >= last and look.rarity <= rarity, "the light went down, or too far")
            last = look.rarity
            check(look.item >= 0 and look.item <= 1 and look.chest >= 0 and look.chest <= 1 and (look.item == 0 or age >= CrateMotion.OPENS), "the look came before the lid")
            check(not reduced or look.shake == 0, "shakes with reduced motion")
        end
        local final = CrateMotion.sample(CrateMotion.SECONDS, rarity, reduced)
        check(final.rarity == rarity and final.item == 1 and final.chest == 0, "not finished at the end")
    end
end

print(`{count} crate checks passed`)
