--!strict
-- How the enemies move on the player's own screen: walks, wind-ups, strikes. Angles in degrees, distances in studs, no
-- Roblox instances. The server decides when and where an attack lands. These tests fail when an animation strikes at
-- another moment, hides its warning, or looks like that of another enemy.
local EnemyClips = require("../src/client/Effects/EnemyClips") :: any
local StalkerMotion = require("../src/client/Effects/StalkerMotion") :: any
local StalkerPose = require("../src/server/Enemies/StalkerPose") :: any
local EnemyTuning = require("../src/server/Enemies/Tuning") :: any
local Future = require("../src/server/Enemies/FutureTuning") :: any

local Depths = require("../src/server/Enemies/DepthsTuning") :: any
local FRAME = 1 / 60
local CHANNELS: { string } = StalkerMotion.CHANNELS
local STUDS = { drop = true, rise = true, fore = true, side = true, dim = true }
local ANGLES: { string } = {}
for _, channel in CHANNELS do
    if not (STUDS :: any)[channel] then
        table.insert(ANGLES, channel)
    end
end
-- Speeds as the animator gives them: as if the body were as tall as a Stalker.
local KINDS: { [string]: { speed: number, recover: string } } = {
    HollowStalker = { speed = EnemyTuning.HollowStalker.moveSpeed, recover = "StalkerRecover" },
    AshCantor = { speed = Future.AshCantor.moveSpeed / 1.1, recover = "CantorRecover" },
    VaultWarden = { speed = Future.VaultWarden.moveSpeed / 1.2, recover = "WardenRecover" },
    HollowSentinel = { speed = Future.HollowSentinel.moveSpeed / 1.6, recover = "SentinelRecover" },
    SentinelShardling = { speed = Future.SentinelShardling.moveSpeed / 0.5, recover = "ShardlingRecover" },
    CinderHound = { speed = Depths.CinderHound.moveSpeed / 0.617, recover = "HoundRecover" },
    IroncladFlayer = { speed = Depths.IroncladFlayer.moveSpeed / 1.367, recover = "FlayerRecover" },
    AshBellCantor = { speed = Depths.AshBellCantor.moveSpeed / 1.183, recover = "BellRecover" },
    SootCleaver = { speed = Depths.SootCleaver.moveSpeed / 1.067, recover = "CleaverRecover" },
    BrazierAcolyte = { speed = Depths.BrazierAcolyte.moveSpeed / 1.15, recover = "AcolyteRecover" },
    GrateBulwark = { speed = Depths.GrateBulwark.moveSpeed / 1.2, recover = "BulwarkRecover" },
    SlagSower = { speed = Depths.SlagSower.moveSpeed, recover = "SowerRecover" },
    KilnReaver = { speed = Depths.KilnReaver.moveSpeed / 1.167, recover = "KilnRecover" },
    MothVesper = { speed = Depths.MothVesper.moveSpeed, recover = "MothRecover" },
    RelicPhalanx = { speed = Depths.RelicPhalanx.moveSpeed / 1.217, recover = "PhalanxRecover" },
    CinderScribe = { speed = Depths.CinderScribe.moveSpeed / 1.183, recover = "ScribeRecover" },
    CenserWarden = { speed = Depths.CenserWarden.moveSpeed / 1.15, recover = "CenserRecover" },
    ChoirMender = { speed = Depths.ChoirMender.moveSpeed / 1.167, recover = "MenderRecover" },
    FurnacePrecentor = { speed = Depths.FurnacePrecentor.moveSpeed / 1.583, recover = "PrecentorRecover" },
    MirrorDuelist = { speed = Depths.MirrorDuelist.moveSpeed / 1.179, recover = "DuelistRecover" },
    ShardLancer = { speed = Depths.ShardLancer.moveSpeed / 1.181, recover = "LancerRecover" },
    CrimsonVeil = { speed = Depths.CrimsonVeil.moveSpeed / 0.924, recover = "VeilRecover" },
    PaneShatterer = { speed = Depths.PaneShatterer.moveSpeed / 1.03, recover = "PaneRecover" },
    PrismAegis = { speed = Depths.PrismAegis.moveSpeed / 1.267, recover = "AegisRecover" },
    EchoCantor = { speed = Depths.EchoCantor.moveSpeed / 1.157, recover = "EchoRecover" },
    GlassTribune = { speed = Depths.GlassTribune.moveSpeed / 1.457, recover = "TribuneRecover" },
}
-- `lands` is the time between the end of the wind-up and the blow, `rest` when the server lets the enemy move again.
local ATTACKS: { [string]: { kind: string, windup: number, lands: number, rest: number } } = {
    StalkerSwipe = { kind = "HollowStalker", windup = 0.55, lands = 0, rest = 0.45 },
    StalkerLunge = { kind = "HollowStalker", windup = 0.8, lands = 0, rest = 0.28 + 0.45 },
    CantorBolt = { kind = "AshCantor", windup = 0.7, lands = 0, rest = 0.45 },
    CantorHymn = { kind = "AshCantor", windup = 1, lands = 0.35, rest = 0.45 },
    CantorRetreat = { kind = "AshCantor", windup = 0.4, lands = 0, rest = 0.3 + 0.45 },
    WardenSlam = { kind = "VaultWarden", windup = 0.95, lands = 0, rest = 0.8 },
    WardenSweep = { kind = "VaultWarden", windup = 0.75, lands = 0, rest = 0.8 },
    SentinelCleave = { kind = "HollowSentinel", windup = 0.8, lands = 0, rest = 0.65 },
    SentinelPulse = { kind = "HollowSentinel", windup = 1.1, lands = 0, rest = 0.65 },
    SentinelGlyph = { kind = "HollowSentinel", windup = 1.2, lands = 0.5, rest = 0.65 },
    SentinelRush = { kind = "HollowSentinel", windup = 0.7, lands = 0, rest = 0.36 + 1.1 },
    ShardlingSwipe = { kind = "SentinelShardling", windup = 0.9, lands = 0, rest = 0.7 },
    HoundPounce = { kind = "CinderHound", windup = 0.6, lands = 0, rest = 0.3 + 0.5 },
    HoundBite = { kind = "CinderHound", windup = 0.55, lands = 0, rest = 0.5 },
    FlayerLeft = { kind = "IroncladFlayer", windup = 0.8, lands = 0, rest = 1 },
    FlayerRight = { kind = "IroncladFlayer", windup = 0.5, lands = 0, rest = 1 },
    FlayerWhirl = { kind = "IroncladFlayer", windup = 1.2, lands = 0, rest = 1 },
    FlayerCharge = { kind = "IroncladFlayer", windup = 0.85, lands = 0, rest = 0.45 + 1 },
    BellKnell = { kind = "AshBellCantor", windup = 1.1, lands = 0, rest = 0.7 },
    BellToll = { kind = "AshBellCantor", windup = 1.1, lands = 0, rest = 0.7 },
    CleaverChop = { kind = "SootCleaver", windup = 0.95, lands = 0, rest = 0.9 },
    CleaverDrag = { kind = "SootCleaver", windup = 0.7, lands = 0, rest = 0.9 },
    AcolyteCoals = { kind = "BrazierAcolyte", windup = 0.95, lands = 0, rest = 0.6 },
    AcolyteCoalsAgain = { kind = "BrazierAcolyte", windup = 0.7, lands = 0, rest = 0.6 },
    AcolytePour = { kind = "BrazierAcolyte", windup = 0.9, lands = 0, rest = 0.6 },
    BulwarkShove = { kind = "GrateBulwark", windup = 0.75, lands = 0, rest = 0.28 + 1.1 },
    BulwarkSlam = { kind = "GrateBulwark", windup = 0.85, lands = 0, rest = 1.1 },
    SowerSlag = { kind = "SlagSower", windup = 1, lands = 0, rest = 0.4 },
    SowerScoop = { kind = "SlagSower", windup = 0.65, lands = 0, rest = 0.4 },
    KilnJab = { kind = "KilnReaver", windup = 0.7, lands = 0, rest = 0.22 + 0.95 },
    KilnHook = { kind = "KilnReaver", windup = 0.5, lands = 0, rest = 0.95 },
    KilnErupt = { kind = "KilnReaver", windup = 1.05, lands = 0, rest = 0.95 },
    MothDive = { kind = "MothVesper", windup = 0.65, lands = 0, rest = 0.36 + 0.55 },
    MothDust = { kind = "MothVesper", windup = 0.8, lands = 0, rest = 0.55 },
    PhalanxThrust = { kind = "RelicPhalanx", windup = 0.8, lands = 0, rest = 0.8 },
    PhalanxBash = { kind = "RelicPhalanx", windup = 0.6, lands = 0, rest = 0.8 },
    ScribeVerse = { kind = "CinderScribe", windup = 0.9, lands = 0, rest = 0.6 },
    ScribeVerseAgain = { kind = "CinderScribe", windup = 0.55, lands = 0, rest = 0.6 },
    ScribeVerseLast = { kind = "CinderScribe", windup = 0.7, lands = 0, rest = 0.6 },
    ScribeLine = { kind = "CinderScribe", windup = 0.85, lands = 0, rest = 0.6 },
    CenserSwing = { kind = "CenserWarden", windup = 1, lands = 0, rest = 0.85 },
    CenserCast = { kind = "CenserWarden", windup = 0.8, lands = 0, rest = 0.85 },
    CenserDrag = { kind = "CenserWarden", windup = 0.5, lands = 0, rest = 0.85 },
    MenderMend = { kind = "ChoirMender", windup = 1.4, lands = 0, rest = 0.7 },
    MenderNote = { kind = "ChoirMender", windup = 0.95, lands = 0, rest = 0.7 },
    MenderChord = { kind = "ChoirMender", windup = 0.7, lands = 0, rest = 0.7 },
    PrecentorSweep = { kind = "FurnacePrecentor", windup = 0.9, lands = 0, rest = 1 },
    PrecentorReturn = { kind = "FurnacePrecentor", windup = 0.55, lands = 0, rest = 1 },
    PrecentorOrgan = { kind = "FurnacePrecentor", windup = 1.3, lands = 0, rest = 1 },
    PrecentorSermon = { kind = "FurnacePrecentor", windup = 1, lands = 0, rest = 1 },
    DuelistLunge = { kind = "MirrorDuelist", windup = 0.65, lands = 0, rest = 0.18 + 0.6 },
    DuelistFlick = { kind = "MirrorDuelist", windup = 0.45, lands = 0, rest = 0.6 },
    DuelistGuard = { kind = "MirrorDuelist", windup = 1.3, lands = 0, rest = 0.6 },
    DuelistRiposte = { kind = "MirrorDuelist", windup = 0.45, lands = 0, rest = 0.2 + 0.6 },
    LancerCharge = { kind = "ShardLancer", windup = 0.9, lands = 0, rest = 0.45 + 0.8 },
    LancerReturn = { kind = "ShardLancer", windup = 0.5, lands = 0, rest = 0.4 + 0.8 },
    LancerPierce = { kind = "ShardLancer", windup = 0.7, lands = 0, rest = 0.8 },
    LancerHalo = { kind = "ShardLancer", windup = 1, lands = 0, rest = 0.8 },
    VeilPass = { kind = "CrimsonVeil", windup = 0.6, lands = 0, rest = 0.24 + 0.5 },
    VeilBackstab = { kind = "CrimsonVeil", windup = 0.4, lands = 0, rest = 0.5 },
    VeilCross = { kind = "CrimsonVeil", windup = 0.55, lands = 0, rest = 0.5 },
    PaneCrush = { kind = "PaneShatterer", windup = 1.1, lands = 0, rest = 1.1 },
    PaneShards = { kind = "PaneShatterer", windup = 0.5, lands = 0, rest = 1.1 },
    PaneSpin = { kind = "PaneShatterer", windup = 1.15, lands = 0, rest = 1.1 },
    PaneThrow = { kind = "PaneShatterer", windup = 1.1, lands = 0, rest = 1.1 },
    AegisBash = { kind = "PrismAegis", windup = 0.6, lands = 0, rest = 0.22 + 1 },
    AegisBeam = { kind = "PrismAegis", windup = 1, lands = 0, rest = 1 },
    AegisSplit = { kind = "PrismAegis", windup = 0.5, lands = 0, rest = 1 },
    AegisDome = { kind = "PrismAegis", windup = 1.1, lands = 0, rest = 1 },
    EchoNote = { kind = "EchoCantor", windup = 1, lands = 0, rest = 0.9 },
    EchoAnswer = { kind = "EchoCantor", windup = 0.65, lands = 0, rest = 0.9 },
    EchoPulse = { kind = "EchoCantor", windup = 0.9, lands = 0, rest = 0.9 },
    EchoReturn = { kind = "EchoCantor", windup = 0.8, lands = 0, rest = 0.9 },
    TribuneSweep = { kind = "GlassTribune", windup = 0.85, lands = 0, rest = 1 },
    TribuneThrust = { kind = "GlassTribune", windup = 0.5, lands = 0, rest = 1 },
    TribuneMarch = { kind = "GlassTribune", windup = 0.9, lands = 0, rest = 0.4 + 1 },
    TribuneCrown = { kind = "GlassTribune", windup = 1.25, lands = 0, rest = 1 },
    TribuneRain = { kind = "GlassTribune", windup = 1.1, lands = 0, rest = 1 },
}

-- Those of Floors 51 to 100, from their tables.
local REALMS = { require("../src/server/Enemies/ShatteredTuning") :: any, require("../src/server/Enemies/FallenTuning") :: any, require("../src/server/Enemies/BossTuning") :: any }
local BodyPlans = require("../src/server/Enemies/BodyPlans") :: any
local NEW: { string } = {}
for _, realm in REALMS do
    for kind, info in realm do
        table.insert(NEW, kind)
        KINDS[kind] = { speed = info.moveSpeed / (BodyPlans[kind].height / 3), recover = info.prefix .. "Recover" }
        for _, move in info.moves do
            ATTACKS[move.id] = { kind = kind, windup = move.windup, lands = 0, rest = (move.duration or 0) + info.recover }
        end
    end
end

local failures: { string } = {}
local count = 0
local function test(name: string, body: () -> ())
    count += 1
    local ok, err = pcall(body)
    if not ok then
        table.insert(failures, `{name}: {err}`)
    end
end
local function check(condition: boolean, message: string)
    if not condition then
        error(message, 2)
    end
end
local function near(actual: number, expected: number, tolerance: number, label: string)
    check(math.abs(actual - expected) <= tolerance, `{label}: expected {expected} within {tolerance}, got {actual}`)
end

-- Plays frames and returns every one of them. Each frame is copied, because StalkerMotion reuses its motion table.
local function play(state: any, seconds: number, input: any): { any }
    local frames: { any } = {}
    for _ = 1, math.round(seconds / FRAME) do
        local full: any = { deltaTime = FRAME, speed = 0, pose = "Idle", age = 100, reduced = false }
        for key, value in input do
            full[key] = value
        end
        table.insert(frames, table.clone(StalkerMotion.step(state, full) :: any))
    end
    return frames
end
-- A whole attack, from standing: the frames of the wind-up, then those after it.
local function attack(name: string, reduced: boolean?, windup: number?): ({ any }, { any })
    local info = ATTACKS[name]
    local state = StalkerMotion.new(1, info.kind)
    play(state, 1, { reduced = reduced == true })
    local seconds = windup or info.windup
    local before, after = {}, {}
    for index = 1, math.round((seconds + info.rest) / FRAME) do
        local age = index * FRAME
        local input = {
            pose = if age <= seconds then name else KINDS[info.kind].recover, attack = name, attackAge = age,
            attackSeconds = seconds, reduced = reduced == true,
        }
        table.insert(if age <= seconds then before else after, play(state, FRAME, input)[1])
    end
    return before, after
end
local function range(frames: { any }, key: string): number
    local low: number, high: number = math.huge, -math.huge
    for _, frame in frames do
        low, high = math.min(low, frame[key]) :: number, math.max(high, frame[key]) :: number
    end
    return high - low
end
local function average(frames: { any }, key: string): number
    local sum = 0
    for _, frame in frames do
        sum += frame[key]
    end
    return sum / #frames
end
-- The most any joint differs between two frames, and which.
local function apart(one: any, two: any): (number, string)
    local most, which = 0, ""
    for _, channel in ANGLES do
        local change = math.abs(one[channel] - two[channel])
        if change > most then
            most, which = change, channel
        end
    end
    return most, which
end
local function total(one: any, two: any): number
    local sum = 0
    for _, channel in ANGLES do
        sum += math.abs(one[channel] - two[channel])
    end
    return sum
end
local function walk(kind: string, reduced: boolean?): { any }
    local state = StalkerMotion.new(1, kind)
    play(state, 1, { speed = KINDS[kind].speed, reduced = reduced == true })
    return play(state, 3, { speed = KINDS[kind].speed, reduced = reduced == true })
end

test("every attack of every enemy has its own clip, long enough for its warning", function()
    for name in StalkerPose do
        if name ~= "Idle" and name ~= "Stagger" and not EnemyClips.ENTRANCES[name] and not EnemyClips.HELD[name] and not string.find(name, "Recover$") then
            check(EnemyClips.get(name) ~= nil, `{name} has no clip`)
        end
    end
end)

-- The server keeps the Sentinel harmless for exactly as long as this lasts.
test("the Sentinel kneels in the dark, lights up, stands and lifts its weapon", function()
    local rise = Future.HollowSentinel.rise
    local state = StalkerMotion.new(1, "HollowSentinel")
    local frames = {}
    for index = 1, math.round((rise + 1) / FRAME) do
        local age = index * FRAME
        table.insert(frames, play(state, FRAME, { age = age, pose = if age <= rise then "SentinelRise" else "Idle" })[1])
    end
    local function when(age: number): any return frames[math.round(age / FRAME)] end
    for _, age in { 0.05, 1, 1.95 } do
        local pose = when(age)
        check(pose.dim > 0.95, `its chest is lit at {age} s`)
        check(math.abs(pose.leftLeg) > 40 and pose.pitch < -20 and pose.head < -20, `it does not kneel at {age} s`)
        near(pose.rise, 0, 1e-6, "it does not come out of the floor")
    end
    check(when(2.7).dim < 0.1, "its chest stays dark")
    check(math.abs(when(2.7).leftLeg) > 40, "the light comes before it moves")
    check(math.abs(when(3.9).leftLeg) < 25 and when(3.9).pitch > -15, "it does not stand")
    local highest, at = 0, 0
    for index, frame in frames do
        if frame.rightArm > highest then highest, at = frame.rightArm, index * FRAME end
    end
    check(highest > 140, `it lifts its weapon to {highest} degrees`)
    check(at > 4 and at < 4.7, `at {at} s`)
    local stance = EnemyClips.STANCES.HollowSentinel
    for _, joint in { "pitch", "rightArm", "leftArm", "leftLeg" } do
        near(when(rise)[joint], stance[joint], 4, `ready, {joint}`)
    end
    for index = 2, #frames do
        local change, joint = apart(frames[index - 1], frames[index])
        check(change < 14, `{joint} jumps {change} degrees at {index * FRAME} s`)
    end
    near(EnemyClips.ENTRANCES.SentinelRise.seconds, rise, 1e-6, "as long as the server waits")
end)

test("an enemy that stands still breathes, each in its own stance", function()
    local stances: { [string]: any } = {}
    for kind in KINDS do
        local state = StalkerMotion.new(1, kind)
        play(state, 1, {})
        local frames = play(state, 6, {})
        check(range(frames, "pitch") > 0.5 and range(frames, "pitch") < 8, `{kind} breathing moved {range(frames, "pitch")} degrees`)
        check(range(frames, "leftLeg") < 8 and range(frames, "rightLeg") < 8, `{kind} keeps its feet planted`)
        for other, stance in stances do
            local difference = total(stance, frames[1])
            check(difference > 60, `{kind} stands like {other}, only {difference} degrees apart`)
        end
        stances[kind] = frames[1]
    end
end)

test("every enemy walks in its own way", function()
    local stalker, cantor, warden, sentinel = walk("HollowStalker"), walk("AshCantor"), walk("VaultWarden"), walk("HollowSentinel")
    check(average(stalker, "pitch") < -25, `the Stalker runs low, at {average(stalker, "pitch")} degrees`)
    check(range(stalker, "leftArm") > 50, "the Stalker claws its way forward")
    check(average(cantor, "rise") > 0.25, "the Cantor floats")
    check(range(cantor, "leftLeg") < 20 and range(cantor, "rightLeg") < 20, "the Cantor does not step")
    check(range(cantor, "rise") > 0.15, "the Cantor bobs")
    check(range(warden, "roll") > 10, `the Warden sways with its weight, {range(warden, "roll")} degrees`)
    check(average(warden, "leftArm") > 35, "the Warden walks behind its shield")
    check(math.abs(average(sentinel, "pitch")) < 10 and range(sentinel, "roll") < 7, "the Sentinel walks upright")
    check(range(sentinel, "leftLeg") > 40, "the Sentinel takes long steps")
    local shardling = walk("SentinelShardling")
    check(range(shardling, "roll") > 14, `the shardling waddles, {range(shardling, "roll")} degrees`)
    check(math.abs(average(shardling, "leftArm")) < 30, "the shardling does not run like a Stalker")
end)

test("the enemies of the depths move like what they are", function()
    local hound, flayer, bell = walk("CinderHound"), walk("IroncladFlayer"), walk("AshBellCantor")
    check(range(hound, "leftLeg") > 60 and range(hound, "pitch") > 8, "the Hound bounds")
    check(range(flayer, "leftArm") > 30 and range(flayer, "roll") > 8, "the Flayer swings its flails as it walks")
    check(range(bell, "leftLeg") < 34 and range(bell, "headRoll") > 12, "the Bell Cantor shuffles and its bell swings")
    check(average(bell, "rise") < 0.1, "the Bell Cantor does not float like the Ash Cantor")
    local cleaver, acolyte, bulwark, sower = walk("SootCleaver"), walk("BrazierAcolyte"), walk("GrateBulwark"), walk("SlagSower")
    check(range(cleaver, "leftLeg") - range(cleaver, "rightLeg") > 10, "the Cleaver limps on the side of its weapon")
    check(average(cleaver, "rightTwist") < -90, "the Cleaver drags its blade behind it")
    check(range(acolyte, "roll") > 10 and range(acolyte, "leftLeg") < 46, "the Acolyte's yoke swings over short steps")
    check(average(bulwark, "yaw") < -8 and range(bulwark, "leftArm") < 14, "the Bulwark keeps its grate in front of it")
    check(range(sower, "yaw") > 14, "the Sower swings its ladle from side to side")
    local reaver, moth, phalanx, scribe = walk("KilnReaver"), walk("MothVesper"), walk("RelicPhalanx"), walk("CinderScribe")
    check(range(reaver, "roll") > 12 and average(reaver, "leftArm") > 30 and average(reaver, "rightArm") > 30, "the Reaver rolls its shoulders behind raised fists")
    check(average(moth, "rise") > 0.3 and range(moth, "leftSpread") > 40 and range(moth, "leftLeg") < 12, "the Moth flies on its wings")
    check(average(phalanx, "leftArm") > 35 and range(phalanx, "leftArm") < 10 and range(phalanx, "roll") < 5, "the Phalanx marches straight behind its shields")
    check(average(scribe, "head") > 14 and range(scribe, "rightArm") < 10 and range(scribe, "leftArm") < 10, "the Scribe reads while it walks")
    local censer, mender, precentor = walk("CenserWarden"), walk("ChoirMender"), walk("FurnacePrecentor")
    check(range(censer, "rightArm") > 24 and range(censer, "leftArm") < 8, "the Warden's censer swings as it walks, and nothing else")
    check(range(mender, "leftLeg") < 26 and range(mender, "rightArm") < 8 and average(mender, "rightArm") > 50, "the Mender prays while it walks")
    check(range(precentor, "rightArm") > 14 and math.abs(average(precentor, "pitch")) < 8 and range(precentor, "leftLeg") > 30, "the Precentor strides upright and plants its crozier")
end)

test("the enemies of the Abyss move like what they are", function()
    local duelist, lancer, veil, shatterer = walk("MirrorDuelist"), walk("ShardLancer"), walk("CrimsonVeil"), walk("PaneShatterer")
    check(average(duelist, "yaw") > 20 and range(duelist, "rightArm") < 10, "the Duelist comes side-on, its blade still")
    check(range(lancer, "leftArm") > 30 and range(lancer, "rightArm") < 14, "the Lancer runs with its lance level")
    check(average(veil, "leftArm") < -40 and average(veil, "rightArm") < -40 and range(veil, "leftLeg") > 60, "the Veil runs low, its daggers behind it")
    check(range(shatterer, "roll") > 10 and average(shatterer, "pitch") < -8, "the Shatterer sways under its maul")
    local aegis, echo, tribune = walk("PrismAegis"), walk("EchoCantor"), walk("GlassTribune")
    check(average(aegis, "yaw") < -8 and range(aegis, "leftArm") < 10, "the Aegis walks behind its shield")
    check(average(echo, "leftArm") > 20 and average(echo, "rightArm") > 20 and range(echo, "leftLeg") < 45, "the Echo Cantor glides, its hands up")
    check(average(tribune, "pitch") > -4 and range(tribune, "rightArm") < 10, "the Tribune walks upright, its glaive like a staff")
end)

test("the enemies of Floors 51 to 100 move like what they are", function()
    local seam, plumb, shard, keystone = walk("SeamCutter"), walk("PlumblineCaster"), walk("ShardStrider"), walk("KeystoneGuard")
    check(range(seam, "leftLeg") > 40 and average(seam, "pitch") < -12, "the Cutter plods, bent under its slabs")
    check(range(plumb, "leftLeg") < 14 and range(plumb, "roll") < 4, "the Caster hangs as still as its weights")
    check(range(shard, "leftLeg") > 60 and average(shard, "pitch") < -20, "the Strider runs low")
    check(average(keystone, "leftArm") > 45 and range(keystone, "leftArm") < 18, "the Guard walks behind its stone")
    local oath, scout, throne, regent = walk("OathbreakerKnight"), walk("CrownlessScout"), walk("ThroneWarden"), walk("RegentHollow")
    check(range(oath, "leftLeg") > 30, "the Knight strides")
    check(range(scout, "leftLeg") > 60 and average(scout, "drop") > 0.1, "the Scout runs crouched")
    check(average(throne, "leftArm") > 45, "the Warden keeps its shield up")
    check(math.abs(average(regent, "pitch")) < 8, "the Regent does not bend")
end)

-- A Hound has no arms: only its body, head and legs show.
test("a Hound's attacks show on the parts it has", function()
    local seen = { "pitch", "yaw", "roll", "head", "headYaw", "headRoll", "leftLeg", "rightLeg" }
    for _, name in { "HoundPounce", "HoundBite" } do
        local before, after = attack(name)
        local wind, blow = 0, 0
        for _, channel in seen do
            local held = before[math.floor(#before * 0.8)][channel]
            wind = math.max(wind, math.abs(held - before[1][channel])) :: number
            blow = math.max(blow, math.abs(after[4][channel] - held)) :: number
        end
        check(wind > 35 and blow > 45, `{name} shows {wind} degrees of warning and {blow} of blow`)
    end
end)

test("legs swing in turn, and steps follow the distance covered", function()
    for _, kind in { "HollowStalker", "VaultWarden", "HollowSentinel", "SentinelShardling", "CinderHound", "IroncladFlayer", "SootCleaver", "BrazierAcolyte", "GrateBulwark", "SlagSower",
        "KilnReaver", "RelicPhalanx", "CinderScribe", "CenserWarden", "ChoirMender", "FurnacePrecentor",
        "MirrorDuelist", "ShardLancer", "CrimsonVeil", "PaneShatterer", "PrismAegis", "EchoCantor", "GlassTribune", table.unpack(NEW) } do
        for index, frame in walk(kind) do
            check(frame.leftLeg * frame.rightLeg <= 20, `{kind} legs swing the same way in frame {index}`)
        end
        local speed = KINDS[kind].speed
        local function steps(atSpeed: number, frame: number): number
            local state = StalkerMotion.new(1, kind)
            local found, last = 0, 0
            for _ = 1, math.round(280 / atSpeed / frame) do
                local pose = StalkerMotion.step(state, { deltaTime = frame, speed = atSpeed, pose = "Idle", age = 100, reduced = false })
                local apartNow = pose.leftLeg - pose.rightLeg
                if last * apartNow < 0 then
                    found += 1
                end
                last = apartNow
            end
            return found
        end
        local normal = steps(speed, FRAME)
        check(normal >= 30 and normal <= 90, `{kind} takes {normal} steps in 280 studs`)
        near(steps(speed / 2, FRAME), normal, 2, `{kind} steps at half speed`)
        near(steps(speed, 1 / 30), normal, 2, `{kind} steps at 30 frames a second`)
    end
end)

test("a wind-up is a clear pose, held until just before the blow", function()
    for name, info in ATTACKS do
        for _, reduced in { false, true } do
            local before = attack(name, reduced)
            local held = before[math.floor(#before * 0.8)]
            local change = apart(before[1], held)
            check(change > 40, `{name} winds up by only {change} degrees`)
            local from = math.ceil(#before * 0.55)
            for index = from, math.floor(#before * 0.86) do
                local moved, which = apart(before[from], before[index])
                check(moved < 30, `{name} is already moving its {which} by {moved} at {index} of {#before}`)
            end
        end
        check(info.windup > 0, name)
    end
end)

test("the blow falls when the attack lands, however long the wind-up was", function()
    for name, info in ATTACKS do
        for _, windup in { info.windup, info.windup * 0.75 } do
            local before, after = attack(name, false, windup)
            local held = before[math.floor(#before * 0.84)]
            local index = math.max(1, math.round((info.lands + 0.07) / FRAME))
            local moved, which = apart(held, after[index])
            check(moved > 45, `{name} moved {moved} ({which}) at its blow`)
        end
    end
end)

test("no two attacks look the same, neither before nor after the blow", function()
    local held: { [string]: any }, struck: { [string]: any } = {}, {}
    for name, info in ATTACKS do
        local before, after = attack(name)
        held[name] = before[math.floor(#before * 0.8)]
        struck[name] = after[math.max(1, math.round((info.lands + 0.08) / FRAME))]
    end
    for name in ATTACKS do
        for other in ATTACKS do
            if name < other then
                check(total(held[name], held[other]) > 90, `{name} and {other} wind up alike`)
                check(total(struck[name], struck[other]) > 90, `{name} and {other} strike alike`)
            end
        end
    end
end)

test("after an attack the enemy is back in its stance, without a jump", function()
    for name, info in ATTACKS do
        local state = StalkerMotion.new(1, info.kind)
        local stance = play(state, 1, {})
        local last = stance[#stance]
        for index = 1, math.round((info.windup + info.rest + 0.5) / FRAME) do
            local age = index * FRAME
            local pose = if age <= info.windup then name elseif age <= info.windup + info.rest then KINDS[info.kind].recover else "Idle"
            local frame = play(state, FRAME, { pose = pose, attack = name, attackAge = age, attackSeconds = info.windup })[1]
            local moved, which = apart(last, frame)
            local striking = age > info.windup * 0.86 and age < info.windup + info.lands + 0.4
            check(moved <= (if striking then 56 else 22), `{name} {which} jumped {moved} at {age}`)
            last = frame
        end
        check(total(last, stance[1]) < 60, `{name} ends {total(last, stance[1])} degrees from its stance`)
    end
end)

test("a guard is held for as long as it lasts", function()
    local state = StalkerMotion.new(1, "VaultWarden")
    play(state, 1, {})
    local held: { any } = {}
    for index = 1, math.round(1.7 / FRAME) do
        local frame = play(state, FRAME, { pose = "WardenGuard", attack = "WardenGuard", attackAge = index * FRAME, attackSeconds = 0.5 })[1]
        if index * FRAME > 0.5 then
            table.insert(held, frame)
        end
    end
    check(average(held, "leftArm") > 70 and range(held, "leftArm") < 8, "the shield stays up")
end)

test("a hit jolts an enemy for a moment and never bends a warning", function()
    for kind in KINDS do
        local hit, quiet = StalkerMotion.new(1, kind), StalkerMotion.new(1, kind)
        play(hit, 1, {})
        play(quiet, 1, {})
        StalkerMotion.flinch(hit)
        check(math.abs(play(hit, 0.05, {})[3].pitch - play(quiet, 0.05, {})[3].pitch) > 6, `{kind} does not react`)
        near(play(hit, 0.6, {})[36].pitch, play(quiet, 0.6, {})[36].pitch, 0.1, `{kind} after the jolt`)
    end
    for name, info in ATTACKS do
        local hit, quiet = StalkerMotion.new(1, info.kind), StalkerMotion.new(1, info.kind)
        play(hit, 1, {})
        play(quiet, 1, {})
        StalkerMotion.flinch(hit)
        for index = 1, math.round(info.windup / FRAME) do
            local input = { pose = name, attack = name, attackAge = index * FRAME, attackSeconds = info.windup }
            local difference = apart(play(hit, FRAME, input)[1], play(quiet, FRAME, input)[1])
            check(difference < 1e-6, `a hit bends {name} by {difference}`)
        end
    end
end)

test("a parried enemy hitches once and then holds a swaying stagger", function()
    local state = StalkerMotion.new(1, "HollowStalker")
    play(state, 0.55, { pose = "StalkerSwipe", attack = "StalkerSwipe", attackAge = 0.4, attackSeconds = 0.55 })
    local frames = play(state, 1.2, { pose = "Stagger", attack = "StalkerSwipe", attackAge = 0.6, attackSeconds = 0.55 })
    check(range({ table.unpack(frames, 1, 20) }, "roll") > 6, "it hitches")
    local late = range({ table.unpack(frames, 40) }, "roll")
    check(late > 0.3 and late < 4, `held sway of {late} degrees`)
    check(math.abs(frames[60].leftArm - 30) < 3, "the arms hang")
    for index = 2, #frames do
        check(apart(frames[index], frames[index - 1]) <= 30, `the stagger jumped at {index}`)
    end
end)

test("an attack still counts when its time did not arrive", function()
    local state = StalkerMotion.new(1, "VaultWarden")
    play(state, 1, {})
    local frames = play(state, 0.65, { pose = "WardenSlam" })
    check(frames[#frames].rightArm > 120, "the maul goes up")
end)

test("a new enemy rises out of the floor and is up before it can attack", function()
    for kind in KINDS do
        local state = StalkerMotion.new(1, kind)
        local settled = StalkerMotion.new(1, kind)
        local function depth(age: number): number
            local input = { deltaTime = FRAME, speed = 0, pose = "Idle", age = age, reduced = false }
            local low = StalkerMotion.step(state, input).rise
            input.age = 100
            return StalkerMotion.step(settled, input).rise - low
        end
        check(depth(0) > 2, `{kind} starts below the floor`)
        check(depth(0.2) < depth(0.1), `{kind} comes up`)
        near(depth(0.7), 0, 1e-6, `{kind} is up by the earliest tell`)
    end
end)

test("a dead enemy folds forward and sinks", function()
    local start, finish = table.clone(StalkerMotion.collapse(0) :: any), table.clone(StalkerMotion.collapse(1) :: any)
    for _, channel in CHANNELS do
        near(start[channel], 0, 1e-6, `start {channel}`)
    end
    check(finish.pitch < -40 and finish.drop > 1 and finish.drop < 2.5, "folds forward without falling through the floor")
end)

test("enemies of one kind do not move in step with each other", function()
    local one = play(StalkerMotion.new(1, "HollowStalker"), 1, { speed = 14 })
    local two = play(StalkerMotion.new(2, "HollowStalker"), 1, { speed = 14 })
    local most = 0
    for index, frame in one do
        most = math.max(most, math.abs(frame.leftLeg - two[index].leftLeg))
    end
    check(most > 5, `only {most} degrees apart`)
end)

test("reduced motion keeps the walk and the blow, and drops the shaking and swaying", function()
    check(range(walk("HollowStalker", true), "leftLeg") > 40, "still walks")
    check(range(walk("VaultWarden", true), "roll") < 1, "no sway")
    for name, info in ATTACKS do
        local before, after = attack(name, true)
        local held = before[math.floor(#before * 0.84)]
        local moved = apart(held, after[math.max(1, math.round((info.lands + 0.07) / FRAME))])
        check(moved > 30, `{name} moved only {moved} with reduced motion`)
        for index = math.ceil(#before * 0.66), math.floor(#before * 0.84) do
            check(apart(before[index], before[index - 1]) < 3, `{name} shakes with reduced motion`)
        end
    end
end)

test("an enemy that starts to hunt rears up once, and one that never stood still does not", function()
    for kind, info in KINDS do
        local alerted, calm = StalkerMotion.new(1, kind), StalkerMotion.new(1, kind)
        play(alerted, 1.2, {})
        play(calm, 1.2, { age = 0 })
        local loud = play(alerted, 0.4, { speed = info.speed })
        local quiet = play(calm, 0.4, { speed = info.speed, age = 0.1 })
        check(loud[8].leftSpread - quiet[8].leftSpread > 12, `{kind} gives no sign`)
        near(play(alerted, 0.5, { speed = info.speed })[30].leftSpread, play(calm, 0.5, { speed = info.speed })[30].leftSpread, 0.5, `{kind} after it`)
    end
end)

test("the motion table is used again, and every enemy has its own", function()
    local one, two = StalkerMotion.new(1, "AshCantor"), StalkerMotion.new(2, "AshCantor")
    local input = { deltaTime = FRAME, speed = 0, pose = "Idle", age = 100, reduced = false }
    check(StalkerMotion.step(one, input) == StalkerMotion.step(one, input), "one table for each enemy")
    check(StalkerMotion.step(one, input) ~= StalkerMotion.step(two, input), "not shared")
    check(StalkerMotion.collapse(0) == StalkerMotion.collapse(1), "collapse reuses its table")
end)

test("a heavy step is reported once, for the dust", function()
    for kind, heavy in { VaultWarden = true, HollowSentinel = true, HollowStalker = false, AshCantor = false, IroncladFlayer = true, CinderHound = false,
        GrateBulwark = true, SootCleaver = false, BrazierAcolyte = false, SlagSower = false,
        KilnReaver = true, MothVesper = false, RelicPhalanx = false, CinderScribe = false,
        CenserWarden = false, ChoirMender = false, FurnacePrecentor = true,
        MirrorDuelist = false, ShardLancer = false, CrimsonVeil = false, PaneShatterer = true,
        PrismAegis = true, EchoCantor = false, GlassTribune = true,
        SeamCutter = true, PlumblineCaster = false, ShardStrider = false, KeystoneGuard = true, MortarBinder = false, RiftTiller = true,
        CrownlessScout = false, ThroneWarden = true, BannerSquire = false } :: { [string]: boolean } do
        local steps = 0
        for _, frame in walk(kind) do
            if frame.footfall ~= 0 then
                steps += 1
            end
        end
        check(if heavy then steps >= 4 and steps <= 12 else steps == 0, `{kind} reported {steps} heavy steps in 3 s`)
    end
end)

-- Found by Original Astra: a screen that missed the warning (a lag spike, an enemy that just came into range) played the
-- recovery of whatever attack it had last seen.
test("a missed warning never recovers from another attack", function()
    for name, info in ATTACKS do
        local recover, rest = KINDS[info.kind].recover, info.rest * 0.5
        -- What it should look like: the same moment for somebody who saw the warning.
        local _, seen = attack(name)
        local late = { pose = recover, attack = name, attackAge = info.windup + rest, attackSeconds = info.windup }
        for other, its in ATTACKS do
            if its.kind == info.kind and other ~= name then
                local state = StalkerMotion.new(1, info.kind)
                play(state, its.windup, { pose = other })
                play(state, its.rest, { pose = recover })
                play(state, 1, {})
                -- The server still says which attack it was: that one, at its own moment.
                play(state, FRAME, late)
                check(state.attack == name, `{name} missed after {other}: it recovers from "{state.attack}"`)
                -- The server does not say: standing, not an old attack.
                state = StalkerMotion.new(1, info.kind)
                play(state, its.windup, { pose = other })
                play(state, its.rest, { pose = recover })
                play(state, 1, {})
                play(state, FRAME, { pose = recover, attack = recover, attackAge = 0, attackSeconds = info.rest })
                check(state.label == "Loose", `unknown attack after {other}: it plays "{state.label}"`)
            end
        end
        -- Somebody who just arrived.
        local fresh = StalkerMotion.new(1, info.kind)
        local first = play(fresh, FRAME, late)[1]
        check(fresh.attack == name, `{name} seen first in its recovery plays "{fresh.label}"`)
        local expected = seen[math.max(math.round(rest / FRAME), 1)]
        local gap, joint = apart(first, expected)
        check(gap < 12, `{name} seen first in its recovery: {joint} is {gap} degrees off`)
        -- The name of the attack may reach this screen some frames after the pose.
        local slow = StalkerMotion.new(1, info.kind)
        play(slow, 2 * FRAME, { pose = recover })
        play(slow, FRAME, late)
        check(slow.attack == name and slow.label == name, `{name} named late plays "{slow.label}"`)
        -- An attack of long ago is no reason either.
        local old = StalkerMotion.new(1, info.kind)
        play(old, FRAME, { pose = recover, attack = name, attackAge = 60, attackSeconds = info.windup })
        check(old.label == "Loose", `{name} of a minute ago is played again`)
    end
end)

if #failures > 0 then
    error(`{#failures} of {count} failed:\n` .. table.concat(failures, "\n"))
end
print(`Enemy motion checks passed ({count})`)
