--!strict
-- VFX-01 Phase 3: distinctive visual identities for the three starter elements
-- (Flame, Lightning, Frost) across basic weapon trails, finisher slams, hit sparks,
-- kill rings, dodge afterimages, and elemental screen edges.
-- Engine-free so CLI tests verify palette separation and physics parameters directly.
-- Colors match src/client/Effects/SkillLook.luau. Zero deprecated gold/yellow hexes.

export type Element = "Flame" | "Lightning" | "Frost"
export type Rgb = { number }
export type Identity = {
    id: Element,
    core: Rgb,
    main: Rgb,
    deep: Rgb,
    ghost: Rgb,
    edge: Rgb,
    line: Rgb,
    trailLifetime: number,
    sparkRise: number,
    sparkDrag: number,
    sparkSpeedScale: number,
}

local IDENTITIES: { [Element]: Identity } = table.freeze({
    Flame = table.freeze({
        id = "Flame",
        core = table.freeze({ 255, 196, 140 }),
        main = table.freeze({ 255, 104, 36 }),
        deep = table.freeze({ 96, 34, 22 }),
        ghost = table.freeze({ 255, 148, 86 }),
        edge = table.freeze({ 255, 104, 28 }),
        line = table.freeze({ 255, 204, 120 }),
        trailLifetime = 0.16,
        sparkRise = 10,
        sparkDrag = 3.0,
        sparkSpeedScale = 1.0,
    }),
    Lightning = table.freeze({
        id = "Lightning",
        core = table.freeze({ 244, 238, 255 }),
        main = table.freeze({ 156, 120, 255 }),
        deep = table.freeze({ 56, 40, 112 }),
        ghost = table.freeze({ 176, 152, 255 }),
        edge = table.freeze({ 134, 96, 255 }),
        line = table.freeze({ 232, 224, 255 }),
        trailLifetime = 0.12,
        sparkRise = 0,
        sparkDrag = 5.0,
        sparkSpeedScale = 1.25,
    }),
    Frost = table.freeze({
        id = "Frost",
        core = table.freeze({ 236, 250, 255 }),
        main = table.freeze({ 120, 206, 255 }),
        deep = table.freeze({ 34, 78, 128 }),
        ghost = table.freeze({ 146, 220, 255 }),
        edge = table.freeze({ 86, 178, 240 }),
        line = table.freeze({ 220, 246, 255 }),
        trailLifetime = 0.20,
        sparkRise = -6,
        sparkDrag = 2.5,
        sparkSpeedScale = 0.85,
    }),
} :: any)

local ORDER: { Element } = table.freeze({ "Flame", "Lightning", "Frost" } :: { Element })

local function get(powerId: any): Identity
    if powerId == "Lightning" then
        return IDENTITIES.Lightning
    elseif powerId == "Frost" then
        return IDENTITIES.Frost
    end
    return IDENTITIES.Flame
end

local function colorDistance(a: Rgb, b: Rgb): number
    local dr, dg, db = a[1] - b[1], a[2] - b[2], a[3] - b[3]
    return math.sqrt(dr * dr + dg * dg + db * db)
end

return table.freeze({
    IDENTITIES = IDENTITIES,
    ORDER = ORDER,
    get = get,
    colorDistance = colorDistance,
})
