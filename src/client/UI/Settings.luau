--!strict
-- What the player chose: a key for each action and how the HUD looks. Plain data, no Roblox instances.
-- Kept for this visit only. Saving belongs to B03 (Spencer's Astra).
export type Hud = {
    size: string,
    skillBar: boolean,
    effects: boolean,
    numbers: boolean,
    vfxQuality: string,
    reducedFlash: boolean,
    reducedShake: boolean,
}
export type Answer = { ok: true, swapped: string? } | { ok: false, reason: string }

-- Attack stays on the mouse. A controller keeps its buttons for now.
local ORDER: { string } = table.freeze({ "Dodge", "Parry", "Block", "Skill1", "Skill2", "Skill3", "Ultimate" }) :: any
local NAMES: { [string]: string } = table.freeze({
    Dodge = "Dodge", Parry = "Parry", Block = "Block", Skill1 = "Skill 1", Skill2 = "Skill 2", Skill3 = "Skill 3",
    Ultimate = "Ultimate",
}) :: any
local DEFAULTS: { [string]: string } = table.freeze({
    Dodge = "LeftShift", Parry = "F", Block = "Q", Skill1 = "E", Skill2 = "R", Skill3 = "T", Ultimate = "G",
}) :: any
-- Walking, jumping and the keys Roblox uses itself stay free.
local TAKEN: { [string]: boolean } = table.freeze({ W = true, A = true, S = true, D = true, I = true, O = true }) :: any
local OTHERS: { [string]: string } = table.freeze({
    LeftShift = "Shift", LeftControl = "Ctrl", LeftAlt = "Alt",
    One = "1", Two = "2", Three = "3", Four = "4", Five = "5", Six = "6", Seven = "7", Eight = "8", Nine = "9", Zero = "0",
}) :: any
local SIZES: { [string]: number } = table.freeze({ Small = 0.85, Normal = 1, Large = 1.15 }) :: any
local SIZE_ORDER = table.freeze({ "Small", "Normal", "Large" })
local VFX_QUALITIES = table.freeze({ "High", "Medium", "Low" })
local VFX_VALID: { [string]: boolean } = table.freeze({ High = true, Medium = true, Low = true }) :: any

local keys: { [string]: string } = table.clone(DEFAULTS)
local hud: Hud = {
    size = "Normal",
    skillBar = true,
    effects = true,
    numbers = true,
    vfxQuality = "High",
    reducedFlash = false,
    reducedShake = false,
}
local listeners: { () -> () } = {}

local function tell()
    for _, listener in listeners do
        listener()
    end
end

local function label(keyName: string): string
    return OTHERS[keyName] or keyName
end

local function allowed(keyName: string): boolean
    return not TAKEN[keyName] and (OTHERS[keyName] ~= nil or string.match(keyName, "^%u$") ~= nil)
end

local function keyOf(actionId: string): string?
    return keys[actionId]
end

local function actionOf(keyName: string): string?
    for actionId, key in keys do
        if key == keyName then
            return actionId
        end
    end
    return nil
end

-- A key that already does something else trades places, so no action is ever without one.
local function bind(actionId: string, keyName: string): Answer
    local old = keys[actionId]
    if not old then
        return { ok = false, reason = "This key cannot be changed." }
    elseif not allowed(keyName) then
        return { ok = false, reason = "That key is needed for something else. Pick a letter, a number, Shift, Ctrl or Alt." }
    end
    local other = actionOf(keyName)
    if other == actionId then
        return { ok = true }
    end
    keys[actionId] = keyName
    if other then
        keys[other] = old
    end
    tell()
    return { ok = true, swapped = other }
end

local function getHud(): Hud
    return table.clone(hud)
end

local function setHud(name: string, value: any)
    if name == "size" and SIZES[value] then
        hud.size = value
    elseif name == "vfxQuality" and VFX_VALID[value] then
        hud.vfxQuality = value
    elseif (name == "skillBar" or name == "effects" or name == "numbers" or name == "reducedFlash" or name == "reducedShake") and type(value) == "boolean" then
        (hud :: any)[name] = value
    else
        return
    end
    tell()
end

local function nextSize(): string
    return SIZE_ORDER[(table.find(SIZE_ORDER, hud.size) or 0) % #SIZE_ORDER + 1]
end

local function nextVfxQuality(): string
    return VFX_QUALITIES[(table.find(VFX_QUALITIES, hud.vfxQuality) or 0) % #VFX_QUALITIES + 1]
end

local function scale(): number
    return SIZES[hud.size]
end

local function reset()
    keys = table.clone(DEFAULTS)
    hud = {
        size = "Normal",
        skillBar = true,
        effects = true,
        numbers = true,
        vfxQuality = "High",
        reducedFlash = false,
        reducedShake = false,
    }
    tell()
end

local function onChanged(listener: () -> ())
    table.insert(listeners, listener)
end

return table.freeze({
    ORDER = ORDER, NAMES = NAMES, VFX_QUALITIES = VFX_QUALITIES,
    keyOf = keyOf, actionOf = actionOf, label = label, allowed = allowed, bind = bind,
    hud = getHud, setHud = setHud, nextSize = nextSize, nextVfxQuality = nextVfxQuality,
    scale = scale, reset = reset, onChanged = onChanged,
})
