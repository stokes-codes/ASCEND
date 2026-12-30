--!strict
-- Who waits on Floors 51 to 100 once their monsters have real models: WaveMix takes these lists over then. Data only, provisional.
-- An opening weighs 6 and an answer 7 or 8, like those of WaveMix. Whoever helps others never comes twice or alone.
export type Lists = {
    from: number, to: number, debut: { [string]: number }, own: { [number]: { { string } } }, openings: { { string } }, answers: { { string } },
}

local CUTTER, CASTER, STRIDER, GUARD = "SeamCutter", "PlumblineCaster", "ShardStrider", "KeystoneGuard"
local BINDER, TILLER, ARCHON = "MortarBinder", "RiftTiller", "SurveyorArchon"
local SHATTERED: Lists = {
    from = 51, to = 75,
    debut = { [CUTTER] = 51, [CASTER] = 51, [STRIDER] = 53, [GUARD] = 54, [BINDER] = 55, [TILLER] = 56, [ARCHON] = 58 },
    own = {
        [51] = { { CUTTER, CUTTER }, { CUTTER, CASTER, CASTER }, { CASTER, CASTER, CASTER }, { CUTTER, CUTTER, CASTER } },
        [52] = { { CASTER, CASTER, CASTER }, { CUTTER, CUTTER, CASTER }, { CUTTER, CUTTER }, { CUTTER, CASTER, CASTER } },
        [53] = { { STRIDER, STRIDER }, { STRIDER, CUTTER, CASTER }, { CASTER, CASTER, STRIDER }, { STRIDER, CUTTER, CASTER } },
        [54] = { { GUARD, CASTER }, { GUARD, STRIDER }, { STRIDER, CUTTER } },
        [55] = { { BINDER, GUARD }, { BINDER, CUTTER, STRIDER }, { CASTER, CASTER, BINDER } },
        [56] = { { TILLER, CASTER }, { TILLER, STRIDER }, { BINDER, GUARD } },
        [57] = { { STRIDER, STRIDER }, { GUARD, BINDER, CASTER }, { TILLER, BINDER } },
        [58] = { { CUTTER, STRIDER }, { ARCHON, CASTER }, { CUTTER, STRIDER, BINDER } },
    },
    openings = {
        { GUARD, CASTER }, { STRIDER, STRIDER }, { TILLER, BINDER }, { CUTTER, STRIDER }, { BINDER, GUARD }, { CASTER, CASTER, BINDER },
        { TILLER, CASTER }, { CUTTER, CUTTER }, { CASTER, CASTER, CASTER },
    },
    answers = {
        { ARCHON, CASTER }, { TILLER, CUTTER }, { GUARD, STRIDER }, { BINDER, CUTTER, STRIDER }, { TILLER, GUARD }, { ARCHON, BINDER },
        { STRIDER, STRIDER, CASTER }, { GUARD, BINDER, CASTER }, { TILLER, STRIDER }, { CUTTER, CUTTER, BINDER }, { TILLER, BINDER, CASTER },
    },
}

local KNIGHT, HERALD, SCOUT, THRONE = "OathbreakerKnight", "DecreeHerald", "CrownlessScout", "ThroneWarden"
local SQUIRE, SENESCHAL, REGENT = "BannerSquire", "CenserSeneschal", "RegentHollow"
local FALLEN: Lists = {
    from = 76, to = 100,
    debut = { [SCOUT] = 76, [SQUIRE] = 76, [KNIGHT] = 77, [HERALD] = 78, [THRONE] = 79, [SENESCHAL] = 80, [REGENT] = 82 },
    own = {
        [76] = { { SCOUT, SCOUT }, { SCOUT, SCOUT, SQUIRE }, { SCOUT, SCOUT, SCOUT }, { SCOUT, SCOUT, SQUIRE }, { SCOUT, SCOUT } },
        [77] = { { KNIGHT, SCOUT }, { KNIGHT, KNIGHT, SQUIRE }, { KNIGHT, KNIGHT }, { KNIGHT, SCOUT, SQUIRE }, { KNIGHT, SCOUT } },
        [78] = { { HERALD, SCOUT }, { HERALD, KNIGHT, SQUIRE }, { HERALD, SCOUT, SCOUT }, { KNIGHT, KNIGHT, SQUIRE }, { HERALD, HERALD } },
        [79] = { { THRONE, SQUIRE }, { THRONE, HERALD }, { SCOUT, KNIGHT } },
        [80] = { { SENESCHAL, SCOUT }, { SENESCHAL, THRONE }, { KNIGHT, HERALD } },
        [81] = { { HERALD, KNIGHT }, { THRONE, SCOUT }, { SENESCHAL, KNIGHT } },
        [82] = { { SENESCHAL, HERALD }, { REGENT, SQUIRE }, { THRONE, KNIGHT } },
    },
    openings = {
        { THRONE, SQUIRE }, { SCOUT, HERALD }, { SENESCHAL, KNIGHT }, { SCOUT, SCOUT }, { HERALD, KNIGHT }, { SENESCHAL, SCOUT },
        { KNIGHT, KNIGHT }, { SENESCHAL, HERALD }, { KNIGHT, SCOUT },
    },
    answers = {
        { REGENT, SQUIRE }, { THRONE, HERALD }, { KNIGHT, SCOUT, SQUIRE }, { SENESCHAL, THRONE }, { HERALD, SCOUT, SQUIRE }, { THRONE, KNIGHT },
        { SENESCHAL, KNIGHT, SQUIRE }, { THRONE, SCOUT }, { REGENT, SQUIRE }, { KNIGHT, KNIGHT, SQUIRE }, { SENESCHAL, HERALD, SQUIRE }, { SCOUT, SCOUT, SQUIRE },
    },
}
return table.freeze({ SHATTERED = SHATTERED, FALLEN = FALLEN })
