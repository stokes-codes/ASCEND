--!strict
-- Offline review fixture only. Wave splits on 2 and 4 are design proposals.
-- Each inner list is a wave. Wave two starts on prior clear or at 8 seconds.
local stalker, cantor, warden = "HollowStalker", "AshCantor", "VaultWarden"
export type Floor = { name: string, waves: {{string}}, temporaryBoss: boolean? }
local floors: {Floor} = {
    {name = "Cinder Landing", waves = {{stalker, stalker}, {stalker, stalker, stalker}}},
    {name = "Muted Nave", waves = {{stalker, stalker, stalker}, {stalker, stalker, cantor}}},
    {name = "Reliquary Span", waves = {{cantor, cantor, stalker}, {warden, stalker}}},
    {name = "Hollow Choir", waves = {{stalker, stalker, stalker}, {cantor, cantor, warden}}},
    {name = "Sentinel Well", waves = {{"HollowSentinel"}}, temporaryBoss = true},
}
local milestones = table.freeze({
    [25] = "Cinderlock", [50] = "Glasscrown", [75] = "Riftmason", [100] = "The Uncrowned",
})

local function validate(list: {Floor})
    assert(#list == 5, "expected five rooms")
    local seen: {[string]: boolean} = {}
    for i = 1, 5 do
        local room = list[i]
        assert(room.name ~= "" and not seen[room.name], "invalid or repeated room")
        seen[room.name] = true
        assert((room.temporaryBoss == true) == (i == 5), "wrong temporary boss slot")
        assert(#room.waves >= 1 and #room.waves <= 2, "unsupported wave count")
        if i == 5 then assert(#room.waves == 1 and #room.waves[1] == 1, "boss must be alone") end
        for w = 1, #room.waves do
            local wave = room.waves[w]
            assert(#wave > 0, "empty wave")
            for slot = 1, #wave do
                local enemy = wave[slot]
                if i == 5 then
                    assert(enemy == "HollowSentinel", "wrong dev boss")
                else
                    assert(enemy == stalker or enemy == cantor or enemy == warden, "unknown regular enemy")
                end
            end
        end
    end
end

validate(floors)
for _, room in floors do
    for _, wave in room.waves do table.freeze(wave) end
    table.freeze(room.waves)
    table.freeze(room)
end
return table.freeze({floors = table.freeze(floors), milestones = milestones, validate = validate, secondWaveAt = 5})
