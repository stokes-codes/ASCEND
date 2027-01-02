--!strict
-- Floor- and wave-scaled single-floor / single-wave passive boost card tests (ART-16 V3).
-- Covers Boons catalog math, serialization, deterministic 3-card rolls, BoonService strict
-- expiry & validation, and CombatService behavior for all 12 boons.

local Boons = require("../src/shared/Boons")
local BoonService = require("../src/server/Boons/BoonService")
local CombatService = require("../src/server/Combat/CombatService")
local Tuning = require("../src/server/Combat/Tuning")

assert(#Boons.order == 12, "Expected 12 approved ART-16 V3 boons")

-- 1. Floor/wave scaling across Floors 1, 2, 25, 50, 75, 100, 150.
local floors = { 1, 2, 25, 50, 75, 100, 150 }
for _, id in Boons.order do
    local prevScore = -math.huge
    for _, floor in floors do
        local info = assert(Boons.scaled(id, floor, "Campaign"), `missing scaled boon {id}`)
        local score = info.healPerTick
            + info.healPerHit
            + info.reviveShare
            + info.meleeBonus
            + info.skillBonus
            + info.finisherBonus
            + info.damageReduction
            + info.dodgeBonus
            + info.parryStaggerBonus
            + info.manaRegenBonus
            + info.cooldownReduction
            + info.critChance
        assert(score >= prevScore, `{id} did not scale monotonically at floor {floor}`)
        assert(info.bigStat ~= "" and info.subStat ~= "", `{id} missing card copy`)
        prevScore = score
    end
end

assert(Boons.scaled("boon_passive_healing", 2, "Campaign").healPerTick == 4)
assert(Boons.scaled("boon_passive_healing", 50, "Campaign").healPerTick == 20)
assert(Boons.scaled("boon_passive_healing", 100, "Campaign").healPerTick == 36)
assert(Boons.scaled("boon_lifesteal", 2, "Campaign").healPerHit == 3)
assert(Boons.scaled("boon_lifesteal", 100, "Campaign").healPerHit == 27)
assert(Boons.scaled("boon_damage_reduction", 150, "Limitless").damageReduction == 0.35)
assert(Boons.scaled("boon_attack_damage", 150, "Limitless").meleeBonus == 0.40)
assert(Boons.scaled("boon_skill_damage", 150, "Limitless").skillBonus == 0.50)
assert(Boons.scaled("boon_second_wind", 100, "Limitless").scopeLabel == "NEXT WAVE ONLY")
assert(Boons.tierFor(1) == "I" and Boons.tierFor(25) == "I")
assert(Boons.tierFor(26) == "II" and Boons.tierFor(50) == "II")
assert(Boons.tierFor(51) == "III" and Boons.tierFor(75) == "III")
assert(Boons.tierFor(76) == "IV" and Boons.tierFor(100) == "IV")
assert(Boons.tierFor(101) == "V")

-- 2. Deterministic distinct 3-card rolls across 50 seeds.
for seed = 1, 50 do
    local rolled = Boons.rollThree(seed * 37)
    assert(#rolled == 3, "rollThree must return exactly 3 cards")
    assert(rolled[1] ~= rolled[2] and rolled[1] ~= rolled[3] and rolled[2] ~= rolled[3], "cards must be distinct")
    for _, id in rolled do
        assert(Boons.get(id) ~= nil, `unknown rolled boon {id}`)
    end
end
assert(table.concat(Boons.rollThree(4242), ",") == table.concat(Boons.rollThree(4242), ","))

-- 3. Serialization round-trip + malformed payload rejection.
local offerSample: Boons.Offer = {
    offerId = "Campaign:2:0:1",
    mode = "Campaign",
    floor = 2,
    wave = 0,
    choices = { "boon_passive_healing", "boon_attack_damage", "boon_damage_reduction" },
}
local decodedOffer = assert(Boons.decodeOffer(Boons.encodeOffer(offerSample)))
assert(decodedOffer.offerId == offerSample.offerId and decodedOffer.floor == 2 and #decodedOffer.choices == 3)
assert(Boons.decodeOffer("bad|data") == nil)
assert(Boons.decodeOffer("id|Campaign|2|0|boon_passive_healing,boon_passive_healing,boon_lifesteal") == nil)
assert(Boons.decodeOffer("id|Bogus|2|0|boon_passive_healing,boon_lifesteal,boon_attack_damage") == nil)

local activeSample: Boons.Active = {
    id = "boon_second_wind",
    mode = "Limitless",
    floor = 11,
    wave = 6,
    spent = true,
}
local decodedActive = assert(Boons.decodeActive(Boons.encodeActive(activeSample)))
assert(decodedActive.id == "boon_second_wind" and decodedActive.spent == true and decodedActive.wave == 6)
assert(Boons.decodeActive("boon_second_wind|Limitless|11|6|2") == nil)

-- 4. BoonService strict validation, late-pick, single-floor / single-wave expiry, and clear.
local events: { BoonService.Snapshot } = {}
local boons = BoonService.new({
    catalog = Boons,
    onChanged = function(_p, snap)
        table.insert(events, snap)
    end,
})
local p = { name = "Hero" }
boons.Offer(p, "Campaign", 2, 0, 101)
local snap = boons.GetSnapshot(p)
assert(snap.offer ~= nil and snap.active == nil)

-- Reject malformed, extra fields, wrong offerId, and unoffered boon.
assert(not boons.Pick(p, { offerId = snap.offer.offerId, boonId = snap.offer.choices[1], extra = 1 }).ok)
assert(not boons.Pick(p, { offerId = "wrong-id", boonId = snap.offer.choices[1] }).ok)
local unoffered: Boons.BoonId = "boon_passive_healing"
for _, id in Boons.order do
    if not table.find(snap.offer.choices, id) then
        unoffered = id
        break
    end
end
assert(not boons.Pick(p, { offerId = snap.offer.offerId, boonId = unoffered }).ok)

-- Pick valid card -> queued until ActivateNext -> active for Floor 2 ONLY -> wiped on Floor 3.
assert(boons.Pick(p, { offerId = snap.offer.offerId, boonId = snap.offer.choices[1] }).ok)
assert(not boons.Pick(p, { offerId = snap.offer.offerId, boonId = snap.offer.choices[1] }).ok)
assert(boons.GetModifier(p) == nil, "queued boon must not activate before next floor starts")
boons.ActivateNext(p, "Campaign", 2, 0)
local activeMod = assert(boons.GetModifier(p))
assert(activeMod.id == snap.offer.choices[1] and activeMod.floor == 2)
boons.ExpireActive(p)
assert(boons.GetModifier(p) == nil, "active boon must expire when floor clears")
boons.ActivateNext(p, "Campaign", 3, 0)
assert(boons.GetModifier(p) == nil, "active boon must never persist into Floor 3")

-- Late pick during live floor activates immediately for that floor only.
boons.Offer(p, "Limitless", 25, 13, 202)
local waveOffer = assert(boons.GetSnapshot(p).offer)
boons.ActivateNext(p, "Limitless", 25, 13)
assert(boons.Pick(p, { offerId = waveOffer.offerId, boonId = waveOffer.choices[2] }).ok)
assert(boons.GetModifier(p) ~= nil and boons.GetModifier(p).floor == 25)
boons.Clear(p)
assert(boons.GetModifier(p) == nil and boons.GetSnapshot(p).offer == nil)

-- 5. CombatService integration with floor-scaled boons.
local function runCombatCase(boonId: Boons.BoonId, floor: number, fn: (combat: any, hero: any, state: { now: number, hp: number, dealt: { number }, staggered: { number }, dashed: { number }, safe: { number } }) -> ())
    local tracker = { now = 100, hp = 100, dealt = {} :: { number }, staggered = {} :: { number }, dashed = {} :: { number }, safe = {} :: { number } }
    local svc = BoonService.new({ catalog = Boons })
    local hero = { id = "hero" }
    local activeMod: BoonService.CombatModifier? = nil
    local enemies = {
        getTargets = function()
            return { { id = "e1", position = vector.create(0, 0, -4) } }
        end,
        damage = function(_id: string, amount: number)
            table.insert(tracker.dealt, amount)
            tracker.hp -= amount
            return "Hit" :: "Hit"
        end,
        stagger = function(_id: string, seconds: number)
            table.insert(tracker.staggered, seconds)
            return true
        end,
        slow = function() end,
    }
    local combat = CombatService.new({
        now = function() return tracker.now end,
        getPose = function() return { position = vector.zero, facing = vector.create(0, 0, -1) } end,
        getPing = function() return 0 end,
        dash = function(_p, _dir, dist) table.insert(tracker.dashed, dist) end,
        setMoveMultiplier = function() end,
        spawnCharacter = function() end,
        getBoon = function() return activeMod end,
        onSafe = function(_p, seconds) table.insert(tracker.safe, seconds) end,
    }, enemies, function()
        tracker.safe = { -1 }
    end)
    combat.SpawnPlayer(hero)
    assert(combat.BindEncounter(hero, "enc-1").ok)
    -- Seed a known offer containing boonId by finding a matching seed.
    local foundSeed = 1
    for s = 1, 200 do
        if table.find(Boons.rollThree(s), boonId) then
            foundSeed = s
            break
        end
    end
    svc.Offer(hero, "Campaign", floor, 0, foundSeed)
    local offer = assert(svc.GetSnapshot(hero).offer)
    assert(svc.Pick(hero, { offerId = offer.offerId, boonId = boonId }).ok)
    svc.ActivateNext(hero, "Campaign", floor, 0)
    activeMod = svc.GetModifier(hero)
    assert(activeMod ~= nil and activeMod.id == boonId)
    fn(combat, hero, tracker)
end

-- Hearth Regen ticks every 2s with floor-50 scaling (+20 HP / 2s).
runCombatCase("boon_passive_healing", 50, function(combat, hero, t)
    assert(combat.ApplyIncomingDamage(hero, 50, "e1", false).ok)
    t.now += 0.5
    combat.Step()
    assert(combat.GetCombatState(hero).health == 50)
    t.now += 2.0
    combat.Step()
    assert(combat.GetCombatState(hero).health == 70, "expected +20 HP tick at floor 50")
end)

-- Siphon Blade restores floor-scaled flat HP per melee hit (+15 HP at floor 50).
runCombatCase("boon_lifesteal", 50, function(combat, hero, t)
    assert(combat.ApplyIncomingDamage(hero, 40, "e1", false).ok)
    t.now += 0.1
    combat.Step()
    assert(combat.HandleAction(hero, { actionId = "Basic", aim = vector.create(0, 0, -1) }).ok)
    t.now += 0.12
    combat.Step()
    assert(combat.GetCombatState(hero).health == 75)
end)

-- Last Breath prevents the first fatal blow once, then allows the second fatal blow.
runCombatCase("boon_second_wind", 50, function(combat, hero, t)
    assert(combat.ApplyIncomingDamage(hero, 200, "e1", false).ok)
    t.now += 0.1
    combat.Step()
    assert(combat.GetCombatState(hero).health == 35, "expected 35% revive HP at floor 50")
    assert(#t.safe == 1 and t.safe[1] == 1.5)
    t.now += 2.0
    assert(combat.ApplyIncomingDamage(hero, 200, "e1", false).ok)
    t.now += 0.1
    combat.Step()
    assert(t.safe[1] == -1, "second fatal blow must defeat the player")
end)

-- Keen Steel boosts Basic melee damage without boosting Skill1.
runCombatCase("boon_attack_damage", 50, function(combat, hero, t)
    assert(combat.HandleAction(hero, { actionId = "Basic", aim = vector.create(0, 0, -1) }).ok)
    t.now += 0.12
    combat.Step()
    assert(t.dealt[1] == 13, `expected 13 (+26% of 10), got {t.dealt[1]}`)
    t.now += 0.5
    assert(combat.HandleAction(hero, { actionId = "Skill1", aim = vector.create(0, 0, -1) }).ok)
    t.now += 0.25
    combat.Step()
    assert(t.dealt[2] == 22, "Keen Steel must not boost Skill1")
end)

-- Cinder Surge boosts Skill1 damage without boosting Basic melee.
runCombatCase("boon_skill_damage", 50, function(combat, hero, t)
    assert(combat.HandleAction(hero, { actionId = "Basic", aim = vector.create(0, 0, -1) }).ok)
    t.now += 0.12
    combat.Step()
    assert(t.dealt[1] == 10, "Cinder Surge must not boost Basic melee")
    t.now += 0.5
    assert(combat.HandleAction(hero, { actionId = "Skill1", aim = vector.create(0, 0, -1) }).ok)
    t.now += 0.25
    combat.Step()
    assert(t.dealt[2] == 29, `expected 29 (+32% of 22), got {t.dealt[2]}`)
end)

-- Crushing Blow empowers combo step 3 finisher and staggers.
runCombatCase("boon_heavy_impact", 2, function(combat, hero, t)
    for step = 1, 3 do
        assert(combat.HandleAction(hero, { actionId = "Basic", aim = vector.create(0, 0, -1) }).ok)
        t.now += 0.32
        combat.Step()
    end
    assert(t.dealt[1] == 10 and t.dealt[2] == 12)
    assert(t.dealt[3] == 23, `expected 23 (+30% of 18), got {t.dealt[3]}`)
    assert(#t.staggered == 1 and t.staggered[1] > 0.34)
end)

-- Iron Ward reduces incoming damage.
runCombatCase("boon_damage_reduction", 100, function(combat, hero, t)
    assert(combat.ApplyIncomingDamage(hero, 50, "e1", false).ok)
    t.now += 0.1
    combat.Step()
    assert(combat.GetCombatState(hero).health == 66, "expected -32% dmg taken (34 dmg) at floor 100")
end)

-- Windstep increases Dodge dash distance.
runCombatCase("boon_dodge_reach", 2, function(combat, hero, t)
    assert(combat.HandleAction(hero, { actionId = "Dodge", aim = vector.create(0, 0, -1) }).ok)
    assert(math.abs(t.dashed[1] - Tuning.Dodge.distance * 1.2015) < 0.01)
end)

-- Quickened Sigil reduces Skill1 cooldown.
runCombatCase("boon_cooldown_haste", 2, function(combat, hero, t)
    assert(combat.HandleAction(hero, { actionId = "Skill1", aim = vector.create(0, 0, -1) }).ok)
    local endsAt = combat.GetCooldownEndsAt(hero).Skill1
    assert(math.abs((endsAt - t.now) - Tuning.Skill1.cooldown * 0.80) < 0.01)
end)

-- Mana Spring accelerates mana regeneration.
runCombatCase("boon_mana_regen", 2, function(combat, hero, t)
    assert(combat.HandleAction(hero, { actionId = "Skill1", aim = vector.create(0, 0, -1) }).ok)
    local spentMana = combat.GetCombatState(hero).mana
    t.now += Tuning.Player.manaRegenDelay + 1.0
    combat.Step()
    local gained = combat.GetCombatState(hero).mana - spentMana
    assert(math.abs(gained - Tuning.Player.manaRegenPerSecond * 1.35) < 0.1)
end)

-- Riposte Crest increases parry stagger and bonus mana.
runCombatCase("boon_parry_boost", 2, function(combat, hero, t)
    assert(combat.HandleAction(hero, { actionId = "Skill1", aim = vector.create(0, 0, -1) }).ok)
    t.now += 0.35
    combat.Step()
    local beforeMana = combat.GetCombatState(hero).mana
    assert(combat.HandleAction(hero, { actionId = "Parry", aim = vector.create(0, 0, -1) }).ok)
    assert(combat.ApplyIncomingDamage(hero, 20, "e1", true).ok)
    t.now += 0.05
    combat.Step()
    assert(#t.staggered == 1 and math.abs(t.staggered[1] - Tuning.Parry.stagger * 1.2525) < 0.01)
    assert(combat.GetCombatState(hero).mana >= beforeMana + Tuning.Parry.manaRestored + 4)
end)

-- Tower's Eye triggers deterministic 1.5x crits (at floor 100 critChance=0.35 -> every 3rd hit).
runCombatCase("boon_keen_focus", 100, function(combat, hero, t)
    for _ = 1, 3 do
        assert(combat.HandleAction(hero, { actionId = "Basic", aim = vector.create(0, 0, -1) }).ok)
        t.now += 0.32
        combat.Step()
    end
    assert(t.dealt[3] == 27, `expected 1.5x crit on 3rd hit (27), got {t.dealt[3]}`)
end)

-- Second check: floor 2 exact scaling check for Crushing Blow.
assert(math.abs(Boons.scaled("boon_dodge_reach", 2, "Campaign").dodgeBonus - 0.2015) < 0.0001)
print("All ART-16 V3 floor/wave boon checks passed")
