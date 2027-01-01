--!strict
-- The training area of the lobby and the practice corner of the Sanctuary. Whoever stands in one is in an encounter of their own against two dummies, so swords and
-- skills follow the rules of a real fight. A dummy never falls and never hits back, and nothing is paid for it.
-- A real encounter takes a player out at any time, see CombatService.

-- Encounters of the tower are GUIDs, so no real one starts like this.
local PREFIX = "Practice:"

type Player = any
export type Target = { id: string, position: vector }
-- src/shared/PracticeHits, handed in because server rules cannot load shared modules outside Roblox.
export type Hits = {
    new: () -> any,
    add: (notes: any, dummy: number, damage: number, now: number) -> (),
    text: (notes: any) -> string,
}
type Enemies = {
    getTargets: (encounterId: string) -> { Target },
    damage: (enemyId: string, amount: number, from: vector?) -> "Hit" | "Killed" | "Gone",
    stagger: (enemyId: string, seconds: number) -> boolean,
    slow: (enemyId: string, multiplier: number, seconds: number, by: any?) -> (),
}
export type World = {
    now: () -> number,
    hits: Hits,
    -- Where the dummies stand.
    places: { vector },
    -- In one of the two with a living body, and in no run. `isOn`: practising already.
    mayPractise: (player: Player, isOn: boolean) -> boolean,
    join: (player: Player, encounterId: string) -> { ok: boolean, reason: string? },
    leave: (player: Player, encounterId: string) -> any,
    onChanged: (player: Player, isOn: boolean) -> (),
    -- For their screen, see PracticeHits. At most once a step.
    onHits: (player: Player, text: string) -> (),
}
type Place = { player: Player, encounterId: string, targets: { Target }, notes: any, isNew: boolean, isOn: boolean }

local function owns(id: string): boolean
    return string.sub(id, 1, #PREFIX) == PREFIX
end

-- `enemies` are the real ones. Combat gets the ones returned here, which answer for the dummies too.
local function new(world: World, enemies: Enemies)
    local places: { [Player]: Place } = {}
    local byEncounter: { [string]: Place } = {}
    local byDummy: { [string]: { place: Place, index: number } } = {}
    local made = 0

    local function add(player: Player): Place
        made += 1
        local place: Place = {
            player = player, encounterId = PREFIX .. made, targets = {}, notes = world.hits.new(), isNew = false, isOn = false,
        }
        for index, position in world.places do
            local id = `{place.encounterId}:{index}`
            table.insert(place.targets, { id = id, position = position })
            byDummy[id] = { place = place, index = index }
        end
        places[player] = place
        byEncounter[place.encounterId] = place
        return place
    end

    local function turn(place: Place, isOn: boolean)
        if place.isOn ~= isOn then
            place.isOn = isOn
            world.onChanged(place.player, isOn)
        end
    end

    local practice = {}
    practice.enemies = {
        getTargets = function(encounterId: string): { Target }
            local place = byEncounter[encounterId]
            return if place then place.targets else enemies.getTargets(encounterId)
        end,
        damage = function(enemyId: string, amount: number, from: vector?): "Hit" | "Killed" | "Gone"
            local dummy = byDummy[enemyId]
            if not dummy then
                return if owns(enemyId) then "Gone" else enemies.damage(enemyId, amount, from)
            end
            world.hits.add(dummy.place.notes, dummy.index, amount, world.now())
            dummy.place.isNew = true
            return "Hit"
        end,
        stagger = function(enemyId: string, seconds: number): boolean
            return owns(enemyId) or enemies.stagger(enemyId, seconds)
        end,
        slow = function(enemyId: string, multiplier: number, seconds: number, by: any?)
            if not owns(enemyId) then
                enemies.slow(enemyId, multiplier, seconds, by)
            end
        end,
    }

    -- Once per frame, after the combat rules.
    function practice.step(players: { Player })
        for _, player in players do
            local place = places[player]
            if world.mayPractise(player, place ~= nil and place.isOn) then
                local mine = place or add(player)
                -- Joining again changes nothing, and brings back whoever got a new body.
                local result = world.join(player, mine.encounterId)
                turn(mine, result.ok or result.reason == "Duplicate")
            elseif place and place.isOn then
                world.leave(player, place.encounterId)
                turn(place, false)
            end
            if place and place.isNew then
                place.isNew = false
                world.onHits(player, world.hits.text(place.notes))
            end
        end
    end

    function practice.forget(player: Player)
        local place = places[player]
        if place then
            for _, target in place.targets do
                byDummy[target.id] = nil
            end
            byEncounter[place.encounterId] = nil
            places[player] = nil
        end
    end

    function practice.count(): number
        local count = 0
        for _ in places do
            count += 1
        end
        return count
    end
    return practice
end

return table.freeze({ new = new, owns = owns })
