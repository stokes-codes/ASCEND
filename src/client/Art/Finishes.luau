--!strict
-- Gemini's models in other colors: the looks out of crates, and the first sword. The shapes and textures are the ones that are uploaded already.
-- `glow` is for the lit parts, `trim` for the metal, `tint` is laid over the texture and can only darken it.
-- A plain one has no lit parts: they get the color of `glow` as metal. `size` makes the whole thing smaller.
export type Finish = { of: string, glow: { number }, trim: { number }, tint: { number }, isPlain: boolean?, size: number? }

local MOSS = { glow = { 96, 232, 128 }, trim = { 92, 122, 84 }, tint = { 170, 235, 170 } }
local TIDE = { glow = { 64, 170, 255 }, trim = { 84, 120, 168 }, tint = { 150, 200, 255 } }
local VENOM = { glow = { 176, 255, 64 }, trim = { 60, 74, 48 }, tint = { 200, 255, 150 } }
local BLOOD = { glow = { 255, 44, 60 }, trim = { 132, 40, 50 }, tint = { 255, 130, 130 } }
local STARLIT = { glow = { 130, 240, 255 }, trim = { 226, 232, 250 }, tint = { 190, 210, 255 } }
local VOIDLIGHT = { glow = { 255, 96, 214 }, trim = { 34, 26, 48 }, tint = { 130, 100, 170 } }
local ECLIPSE = { glow = { 236, 220, 255 }, trim = { 222, 220, 232 }, tint = { 96, 93, 102 } }

local function finish(of: string, colors: { glow: { number }, trim: { number }, tint: { number } }): Finish
    return { of = of, glow = colors.glow, trim = colors.trim, tint = colors.tint }
end

local finishes: { [string]: Finish } = {
    -- The broadsword of the last floors, short and in dull iron.
    plain_sword = {
        of = "royal_broadsword", glow = { 92, 88, 84 }, trim = { 120, 110, 98 }, tint = { 176, 164, 150 }, isPlain = true, size = 0.8,
    },
    -- The sword and the armor for Robux.
    eclipse_blade = finish("keystone_blade", ECLIPSE),
    eclipse_plate = finish("uncrowned_champion", ECLIPSE),
    crate_moss_cape = finish("cape_cinder_tatter", MOSS),
    crate_moss_halo = finish("halo_smelter_ring", MOSS),
    crate_moss_sword = finish("skin_sword_bellows_falchion", MOSS),
    crate_tide_cape = finish("cape_oath_pennant", TIDE),
    crate_tide_halo = finish("halo_plumb_orrery", TIDE),
    crate_tide_sword = finish("skin_sword_facet_rapier", TIDE),
    crate_venom_sword = finish("skin_sword_lantern_sabre", VENOM),
    crate_venom_armor = finish("skin_armor_emberforged", VENOM),
    crate_blood_cape = finish("cape_rift_surveyor", BLOOD),
    crate_blood_halo = finish("halo_broken_diadem", BLOOD),
    crate_blood_armor = finish("skin_armor_keeper_ward", BLOOD),
    crate_starlit_cape = finish("cape_lantern_veil", STARLIT),
    crate_starlit_halo = finish("halo_prism_crown", STARLIT),
    crate_starlit_sword = finish("skin_sword_keystone_edge", STARLIT),
    crate_starlit_armor = finish("skin_armor_astrolabe", STARLIT),
    crate_void_sword = finish("skin_sword_oath_claymore", VOIDLIGHT),
    crate_void_armor = finish("skin_armor_regent_marble", VOIDLIGHT),
}

return table.freeze(finishes)
