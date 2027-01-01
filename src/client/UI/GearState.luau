--!strict
-- What the chest screen says. Only words and choices, no Roblox instances. The server decides again on every press.
type Chest = { id: string, name: string, price: number, armorId: string }
type Sword = { id: string, price: number }
type Armor = { protection: number, power: number }
export type View = {
    gold: number,
    owned: { [string]: boolean },
    worn: string?,
    sword: string?,
    -- The chest, armor or sword the server has not answered about yet.
    pending: string?,
}
export type Card = {
    button: string,
    look: "Buy" | "Short" | "Wear" | "Worn" | "Wait",
    -- What still has to be done for it.
    task: string?,
    action: ("Buy" | "Wear" | "Power")?,
    id: string?,
}

local REFUSALS: { [string]: string } = {
    NotEnoughGold = "Not enough Gold yet. Clear floors to earn more.",
    InRun = "Clear this floor first.",
    Owned = "That is already yours.",
    NotOwned = "Buy it first.",
}

local function percent(share: number): string
    return `{math.round(share * 100)}%`
end

local function card(chest: Chest, view: View): Card
    local armorId = chest.armorId
    if view.pending == chest.id or view.pending == armorId then
        return { button = "...", look = "Wait" }
    elseif view.owned[armorId] then
        if view.worn == armorId then
            return { button = "Wearing", look = "Worn" }
        end
        return { button = "Wear", look = "Wear", action = if view.pending then nil else "Wear", id = armorId }
    elseif view.gold < chest.price then
        return { button = `{chest.price - view.gold} more Gold`, look = "Short" }
    end
    return { button = `Open for {chest.price} Gold`, look = "Buy", action = if view.pending then nil else "Buy", id = chest.id }
end

local function swordCard(sword: Sword, view: View): Card
    -- The same rules as a chest whose content has its own name, in other words.
    local shown = table.clone(view) :: View
    shown.worn = view.sword
    local result = card({ id = sword.id, name = "", price = sword.price, armorId = sword.id }, shown)
    if result.look == "Buy" then
        result.button = `Buy for {sword.price} Gold`
    elseif result.look == "Wear" then
        result.button = "Take"
    elseif result.look == "Worn" then
        result.button = "In hand"
    end
    return result
end

-- How many cards the shop shows at once. A tiny window shows fewer (`size`).
local SHELF = 3

-- The first one the shop shows: the best one owned, so that what comes next stands beside it. Swords or chests.
local function shelf(goods: { any }, owned: { [string]: boolean }, size: number?): number
    local best = 1
    for index, item in goods do
        best = if owned[item.armorId or item.id] then index else best
    end
    return math.clamp(best, 1, math.max(#goods - (size or SHELF) + 1, 1))
end

-- One press on an arrow. `count` is how many there are.
local function turnShelf(first: number, step: number, count: number, size: number?): number
    local shown = size or SHELF
    return math.clamp(first + step * shown, 1, math.max(count - shown + 1, 1))
end

type PowerView = { powerId: string?, level: number, pending: string? }

type Trial = { count: number, word: string, line: string }

-- `changeLevel` is Skills.changeLevel. `trial` is what earns this power (shared/Trials), and `done` how much of it is done.
local function powerCard(powerId: string, view: PowerView, changeLevel: number, trial: Trial?, done: number?): Card
    if view.pending == powerId then
        return { button = "...", look = "Wait" }
    elseif view.powerId == powerId then
        return { button = "Your power", look = "Worn" }
    elseif view.level < changeLevel then
        return { button = `Level {changeLevel}`, look = "Short", task = if trial then trial.line else nil }
    elseif trial and (done or 0) < trial.count then
        return { button = `{trial.word} {done or 0} / {trial.count}`, look = "Short", task = trial.line }
    end
    return { button = "Use", look = "Buy", action = if view.pending then nil else "Power", id = powerId }
end

local function effects(armor: Armor): { string }
    local lines = {}
    if armor.protection > 0 then
        table.insert(lines, percent(armor.protection) .. " less damage taken")
    end
    if armor.power > 0 then
        table.insert(lines, percent(armor.power) .. " more damage dealt")
    end
    return lines
end

local LAST_FLOOR = 100

local function sharpLine(sharpTo: number): string
    return if sharpTo >= LAST_FLOOR then "Never goes dull" else `Sharp up to Floor {sharpTo}`
end

-- `share` is Gear.keenness on that floor. Nothing while the sword is sharp.
local function dullLine(floor: number, share: number): string?
    return if share < 1 then `Your sword does {percent(share)} damage on Floor {floor}` else nil
end

-- The same for the small sign in a fight, which has room for about 30 letters.
local function dullNote(share: number): string?
    return if share < 1 then `Dull: {percent(share)} damage` else nil
end

local function levelLine(level: number, power: number, maxMana: number): string
    local gives = if power > 0 then `     +{percent(power)} damage` else ""
    return `Level {level}{gives}     {math.floor(maxMana)} mana`
end

-- `gain` is the damage the next level adds.
local function nextLine(xp: number, needed: number, gain: number): string
    local gives = if gain > 1e-6 then `: +{percent(gain)} damage` else ""
    return `{math.max(0, needed - xp)} XP to the next level{gives}`
end

local function refusal(reason: any): string
    return REFUSALS[tostring(reason)] or "That did not work. Try again."
end

-- What to do with an answer. `token` is the try that is waiting. An answer to an earlier try, one that ran out of time,
-- is ignored: what it changed on the server still arrives through the attributes.
local function outcome(token: number?, answer: any): "Ignore" | "Open" | "Done" | "Refuse"
    if not token or type(answer) ~= "table" or answer.token ~= token then
        return "Ignore"
    elseif answer.action == "Buy" and (answer.ok == true or answer.reason == "Owned") then
        -- Owned: only a chest that is not owned can be pressed, so an earlier try paid for it and its answer was late.
        return "Open"
    end
    return if answer.ok == true then "Done" else "Refuse"
end

-- From the player's OwnedArmor attribute.
local function readOwned(text: any): { [string]: boolean }
    local owned = {}
    if type(text) == "string" then
        for armorId in string.gmatch(text, "[^,]+") do
            owned[armorId] = true
        end
    end
    return owned
end

-- Absolute server time keeps a reopened shop on the same team deadline.
local function shopSeconds(deadline: any, now: number): number?
    if type(deadline) == "number" and deadline > now and deadline < math.huge then
        return math.ceil(deadline - now)
    end
    return nil
end

return table.freeze({
    shopSeconds = shopSeconds,
    SHELF = SHELF, shelf = shelf, turnShelf = turnShelf, card = card, swordCard = swordCard, powerCard = powerCard, effects = effects, sharpLine = sharpLine, dullLine = dullLine, dullNote = dullNote, levelLine = levelLine, nextLine = nextLine, refusal = refusal, outcome = outcome, readOwned = readOwned,
})
