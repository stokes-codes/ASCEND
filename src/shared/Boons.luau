--!strict
-- Floor- and wave-scaled single-floor / single-wave passive boost cards (ART-16 V3).
-- Pure, engine-free shared catalog so server combat authority and client card UI always agree
-- on exact scaled numbers, tier badges, categories, and attribute serialization.

export type Category = "Sustain" | "Offense" | "Defense" | "Utility"
export type Mode = "Campaign" | "Limitless"
export type BoonId =
    "boon_passive_healing"
    | "boon_lifesteal"
    | "boon_second_wind"
    | "boon_attack_damage"
    | "boon_skill_damage"
    | "boon_heavy_impact"
    | "boon_damage_reduction"
    | "boon_dodge_reach"
    | "boon_parry_boost"
    | "boon_mana_regen"
    | "boon_cooldown_haste"
    | "boon_keen_focus"

export type Palette = { accent: { number }, deep: { number }, glow: { number } }
export type Definition = {
    id: BoonId,
    name: string,
    category: Category,
    glyph: string,
    description: string,
}
export type ScaledBoon = {
    id: BoonId,
    name: string,
    category: Category,
    glyph: string,
    description: string,
    floor: number,
    tier: string,
    mode: Mode,
    bigStat: string,
    subStat: string,
    scopeLabel: string,
    assetId: number?,
    healPerTick: number,
    tickInterval: number,
    healPerHit: number,
    reviveShare: number,
    safeSeconds: number,
    meleeBonus: number,
    skillBonus: number,
    finisherBonus: number,
    finisherStagger: number,
    damageReduction: number,
    dodgeBonus: number,
    parryStaggerBonus: number,
    parryBonusMana: number,
    manaRegenBonus: number,
    cooldownReduction: number,
    critChance: number,
    critMultiplier: number,
}
export type Offer = {
    offerId: string,
    mode: Mode,
    floor: number,
    wave: number,
    choices: { BoonId },
}
export type Active = {
    id: BoonId,
    mode: Mode,
    floor: number,
    wave: number,
    spent: boolean,
}

-- ART-16 V3 jewel-toned collectible card palettes (RGB, zero deprecated hexes).
local palettes: { [Category]: Palette } = table.freeze({
    Sustain = table.freeze({
        accent = table.freeze({ 28, 212, 124 }),
        deep = table.freeze({ 10, 62, 40 }),
        glow = table.freeze({ 72, 238, 158 }),
    }),
    Offense = table.freeze({
        accent = table.freeze({ 255, 78, 61 }),
        deep = table.freeze({ 82, 22, 20 }),
        glow = table.freeze({ 255, 134, 96 }),
    }),
    Defense = table.freeze({
        accent = table.freeze({ 48, 156, 255 }),
        deep = table.freeze({ 16, 48, 92 }),
        glow = table.freeze({ 114, 194, 255 }),
    }),
    Utility = table.freeze({
        accent = table.freeze({ 178, 92, 255 }),
        deep = table.freeze({ 54, 24, 90 }),
        glow = table.freeze({ 212, 150, 255 }),
    }),
} :: any)

-- Plug in Roblox Creator Hub rbxassetid numbers here once the 12 Blender EEVEE PNGs from PR #232 are uploaded.
-- While nil, BoonCardPicker renders crisp stylized geometric crests through PowerPicture's fallback slot.
local icons: { [string]: number? } = table.freeze({
    boon_passive_healing = nil,
    boon_lifesteal = nil,
    boon_second_wind = nil,
    boon_attack_damage = nil,
    boon_skill_damage = nil,
    boon_heavy_impact = nil,
    boon_damage_reduction = nil,
    boon_dodge_reach = nil,
    boon_parry_boost = nil,
    boon_mana_regen = nil,
    boon_cooldown_haste = nil,
    boon_keen_focus = nil,
} :: { [string]: number? })

local defs: { [string]: Definition } = {
    boon_passive_healing = table.freeze({
        id = "boon_passive_healing",
        name = "Hearth Regen",
        category = "Sustain",
        glyph = "heart",
        description = "Restore health every 2 seconds in combat.",
    }) :: Definition,
    boon_lifesteal = table.freeze({
        id = "boon_lifesteal",
        name = "Siphon Blade",
        category = "Sustain",
        glyph = "fang",
        description = "Every melee hit restores health.",
    }) :: Definition,
    boon_second_wind = table.freeze({
        id = "boon_second_wind",
        name = "Last Breath",
        category = "Sustain",
        glyph = "phoenix",
        description = "Survive one fatal blow with brief safety.",
    }) :: Definition,
    boon_attack_damage = table.freeze({
        id = "boon_attack_damage",
        name = "Keen Steel",
        category = "Offense",
        glyph = "sword",
        description = "Basic sword strikes hit harder.",
    }) :: Definition,
    boon_skill_damage = table.freeze({
        id = "boon_skill_damage",
        name = "Cinder Surge",
        category = "Offense",
        glyph = "flame",
        description = "Elemental skills deal extra damage.",
    }) :: Definition,
    boon_heavy_impact = table.freeze({
        id = "boon_heavy_impact",
        name = "Crushing Blow",
        category = "Offense",
        glyph = "hammer",
        description = "Combo finishers hit harder and stagger foes.",
    }) :: Definition,
    boon_damage_reduction = table.freeze({
        id = "boon_damage_reduction",
        name = "Iron Ward",
        category = "Defense",
        glyph = "shield",
        description = "Take reduced damage from enemy hits.",
    }) :: Definition,
    boon_dodge_reach = table.freeze({
        id = "boon_dodge_reach",
        name = "Windstep",
        category = "Defense",
        glyph = "boot",
        description = "Dodge dashes carry you farther.",
    }) :: Definition,
    boon_parry_boost = table.freeze({
        id = "boon_parry_boost",
        name = "Riposte Crest",
        category = "Defense",
        glyph = "ring",
        description = "Parries stagger longer and restore extra mana.",
    }) :: Definition,
    boon_mana_regen = table.freeze({
        id = "boon_mana_regen",
        name = "Mana Spring",
        category = "Utility",
        glyph = "drop",
        description = "Mana regenerates much faster.",
    }) :: Definition,
    boon_cooldown_haste = table.freeze({
        id = "boon_cooldown_haste",
        name = "Quickened Sigil",
        category = "Utility",
        glyph = "hourglass",
        description = "All elemental skills recharge faster.",
    }) :: Definition,
    boon_keen_focus = table.freeze({
        id = "boon_keen_focus",
        name = "Tower's Eye",
        category = "Utility",
        glyph = "eye",
        description = "Gain critical hit chance for 1.5x damage.",
    }) :: Definition,
}
table.freeze(defs)

local order: { BoonId } = table.freeze({
    "boon_passive_healing",
    "boon_lifesteal",
    "boon_second_wind",
    "boon_attack_damage",
    "boon_skill_damage",
    "boon_heavy_impact",
    "boon_damage_reduction",
    "boon_dodge_reach",
    "boon_parry_boost",
    "boon_mana_regen",
    "boon_cooldown_haste",
    "boon_keen_focus",
} :: { BoonId })

local function get(id: any): Definition?
    return if type(id) == "string" then defs[id] else nil
end

local function paletteOf(category: Category): Palette
    return palettes[category]
end

local function tierFor(floor: number): string
    local clamped = math.max(1, math.floor(floor))
    if clamped <= 25 then
        return "I"
    elseif clamped <= 50 then
        return "II"
    elseif clamped <= 75 then
        return "III"
    elseif clamped <= 100 then
        return "IV"
    end
    return "V"
end

local function percent(share: number): number
    return math.round(share * 100)
end

-- Scales all 12 passive boosts by effective floor level (Limitless passes its wave's equivalent floor strength).
-- Flat healing tracks Combat/Tuning HP growth (+8% per floor) so Hearth Regen and Siphon Blade stay meaningful
-- from Floor 1 through Floor 100+, while percentages rise smoothly across Tiers I-V with safe caps.
local function scaled(id: any, effectiveFloor: number, mode: Mode?): ScaledBoon?
    local def = get(id)
    if not def then
        return nil
    end
    local safeMode: Mode = if mode == "Limitless" then "Limitless" else "Campaign"
    local floor = math.max(1, math.floor(if type(effectiveFloor) == "number" and effectiveFloor == effectiveFloor then effectiveFloor else 1))
    local above = floor - 1
    local scopeLabel = if safeMode == "Limitless" then "NEXT WAVE ONLY" else "NEXT FLOOR ONLY"

    local out: ScaledBoon = {
        id = def.id,
        name = def.name,
        category = def.category,
        glyph = def.glyph,
        description = def.description,
        floor = floor,
        tier = tierFor(floor),
        mode = safeMode,
        bigStat = "",
        subStat = "",
        scopeLabel = scopeLabel,
        assetId = icons[def.id],
        healPerTick = 0,
        tickInterval = 2.0,
        healPerHit = 0,
        reviveShare = 0,
        safeSeconds = 0,
        meleeBonus = 0,
        skillBonus = 0,
        finisherBonus = 0,
        finisherStagger = 0,
        damageReduction = 0,
        dodgeBonus = 0,
        parryStaggerBonus = 0,
        parryBonusMana = 0,
        manaRegenBonus = 0,
        cooldownReduction = 0,
        critChance = 0,
        critMultiplier = 1.5,
    }

    if def.id == "boon_passive_healing" then
        out.healPerTick = math.round(4 * (1 + 0.08 * above))
        out.tickInterval = 2.0
        out.bigStat = `+{out.healPerTick} HP / 2s`
        out.subStat = "PASSIVE REGEN"
    elseif def.id == "boon_lifesteal" then
        out.healPerHit = math.round(3 * (1 + 0.08 * above))
        out.bigStat = `+{out.healPerHit} HP / HIT`
        out.subStat = "MELEE LIFESTEAL"
    elseif def.id == "boon_second_wind" then
        out.reviveShare = math.clamp(0.25 + 0.0020 * above, 0.25, 0.45)
        out.safeSeconds = 1.5
        out.bigStat = `REVIVE {percent(out.reviveShare)}% HP`
        out.subStat = if safeMode == "Limitless" then "ONCE NEXT WAVE" else "ONCE NEXT FLOOR"
    elseif def.id == "boon_attack_damage" then
        out.meleeBonus = math.clamp(0.16 + 0.0020 * above, 0.16, 0.40)
        out.bigStat = `+{percent(out.meleeBonus)}% DMG`
        out.subStat = "MELEE ATTACKS"
    elseif def.id == "boon_skill_damage" then
        out.skillBonus = math.clamp(0.20 + 0.0025 * above, 0.20, 0.50)
        out.bigStat = `+{percent(out.skillBonus)}% DMG`
        out.subStat = "ELEMENTAL SKILLS"
    elseif def.id == "boon_heavy_impact" then
        out.finisherBonus = math.clamp(0.30 + 0.0025 * above, 0.30, 0.60)
        out.finisherStagger = math.clamp(0.35 + 0.0020 * above, 0.35, 0.55)
        out.bigStat = `+{percent(out.finisherBonus)}% DMG`
        out.subStat = "HEAVY FINISHER"
    elseif def.id == "boon_damage_reduction" then
        out.damageReduction = math.clamp(0.18 + 0.0014 * above, 0.18, 0.35)
        out.bigStat = `-{percent(out.damageReduction)}% DMG`
        out.subStat = "DAMAGE TAKEN"
    elseif def.id == "boon_dodge_reach" then
        out.dodgeBonus = math.clamp(0.20 + 0.0015 * above, 0.20, 0.38)
        out.bigStat = `+{percent(out.dodgeBonus)}% DODGE`
        out.subStat = "DASH DISTANCE"
    elseif def.id == "boon_parry_boost" then
        out.parryStaggerBonus = math.clamp(0.25 + 0.0025 * above, 0.25, 0.55)
        out.parryBonusMana = 4
        out.bigStat = `+{percent(out.parryStaggerBonus)}% STAGGER`
        out.subStat = "ON PARRY"
    elseif def.id == "boon_mana_regen" then
        out.manaRegenBonus = math.clamp(0.35 + 0.0030 * above, 0.35, 0.70)
        out.bigStat = `+{percent(out.manaRegenBonus)}% MANA`
        out.subStat = "FASTER REGEN"
    elseif def.id == "boon_cooldown_haste" then
        out.cooldownReduction = math.clamp(0.20 + 0.0015 * above, 0.20, 0.38)
        out.bigStat = `-{percent(out.cooldownReduction)}% CD`
        out.subStat = "SKILL COOLDOWNS"
    elseif def.id == "boon_keen_focus" then
        out.critChance = math.clamp(0.15 + 0.0020 * above, 0.15, 0.38)
        out.critMultiplier = 1.5
        out.bigStat = `+{percent(out.critChance)}% CRIT`
        out.subStat = "1.5x CRIT HITS"
    end

    return out
end

-- Pure deterministic LCG Fisher-Yates shuffle returning 3 distinct BoonIds.
-- Identical behavior in Roblox and standalone Luau CLI tests.
local function rollThree(seed: number): { BoonId }
    local state = math.abs(math.floor(if type(seed) == "number" and seed == seed then seed else 1)) % 2147483647
    if state == 0 then
        state = 123456789
    end
    local function nextInt(maxVal: number): number
        state = (state * 1103515245 + 12345) % 2147483648
        return (state % maxVal) + 1
    end
    local pool: { BoonId } = table.clone(order)
    for i = #pool, 2, -1 do
        local j = nextInt(i)
        pool[i], pool[j] = pool[j], pool[i]
    end
    return { pool[1], pool[2], pool[3] }
end

local function parseMode(raw: string): Mode?
    if raw == "Campaign" or raw == "Limitless" then
        return raw
    end
    return nil
end

local function parsePositiveInt(raw: string, allowZero: boolean): number?
    local n = tonumber(raw)
    if not n or n % 1 ~= 0 or n < (if allowZero then 0 else 1) then
        return nil
    end
    return n
end

-- Format: offerId|mode|floor|wave|id1,id2,id3
local function encodeOffer(offer: Offer): string
    return `{offer.offerId}|{offer.mode}|{math.max(1, math.floor(offer.floor))}|{math.max(0, math.floor(offer.wave))}|{table.concat(offer.choices, ",")}`
end

local function decodeOffer(raw: any): Offer?
    if type(raw) ~= "string" or raw == "" or #raw > 256 then
        return nil
    end
    local parts = string.split(raw, "|")
    if #parts ~= 5 then
        return nil
    end
    local offerId = parts[1]
    local mode = parseMode(parts[2])
    local floor = parsePositiveInt(parts[3], false)
    local wave = parsePositiveInt(parts[4], true)
    if offerId == "" or #offerId > 64 or not mode or not floor or wave == nil then
        return nil
    end
    local rawIds = string.split(parts[5], ",")
    if #rawIds ~= 3 then
        return nil
    end
    local choices: { BoonId } = {}
    local seen: { [string]: boolean } = {}
    for _, rawId in rawIds do
        local def = get(rawId)
        if not def or seen[def.id] then
            return nil
        end
        seen[def.id] = true
        table.insert(choices, def.id)
    end
    return {
        offerId = offerId,
        mode = mode,
        floor = floor,
        wave = wave,
        choices = choices,
    }
end

-- Format: boonId|mode|floor|wave|spent(0/1)
local function encodeActive(active: Active): string
    return `{active.id}|{active.mode}|{math.max(1, math.floor(active.floor))}|{math.max(0, math.floor(active.wave))}|{if active.spent then "1" else "0"}`
end

local function decodeActive(raw: any): Active?
    if type(raw) ~= "string" or raw == "" or #raw > 160 then
        return nil
    end
    local parts = string.split(raw, "|")
    if #parts ~= 5 then
        return nil
    end
    local def = get(parts[1])
    local mode = parseMode(parts[2])
    local floor = parsePositiveInt(parts[3], false)
    local wave = parsePositiveInt(parts[4], true)
    local spent = parts[5]
    if not def or not mode or not floor or wave == nil or (spent ~= "0" and spent ~= "1") then
        return nil
    end
    return {
        id = def.id,
        mode = mode,
        floor = floor,
        wave = wave,
        spent = spent == "1",
    }
end

return table.freeze({
    order = order,
    icons = icons,
    palettes = palettes,
    get = get,
    paletteOf = paletteOf,
    tierFor = tierFor,
    scaled = scaled,
    rollThree = rollThree,
    encodeOffer = encodeOffer,
    decodeOffer = decodeOffer,
    encodeActive = encodeActive,
    decodeActive = decodeActive,
})
