--!strict
-- The painted icons of the powers and the attack buttons (PR 197, revision 4.2), as image IDs. `ready` is the normal one.
-- Keys: the power for its card, the button for what everybody can do, and power and button together for a skill.
export type Icon = { ready: number, cooldown: number, locked: number }

local icons: { [string]: Icon } = {
    Flame = { ready = 103275795885337, cooldown = 95850401466906, locked = 127106115877597 },
    Frost = { ready = 93953697407943, cooldown = 118681832229589, locked = 123611896382409 },
    Lightning = { ready = 87821673723765, cooldown = 98868702787917, locked = 83263480296243 },
    Basic = { ready = 83179584644499, cooldown = 137828869274321, locked = 134827707627163 },
    Dodge = { ready = 132937815876772, cooldown = 87972420375479, locked = 71453639005175 },
    Parry = { ready = 137748179472861, cooldown = 134410413006626, locked = 92552539771437 },
    Block = { ready = 101072285294971, cooldown = 103481774887748, locked = 81499654676249 },
    -- Cinder Sweep
    FlameSkill1 = { ready = 115347254407354, cooldown = 106016445054492, locked = 122484223299907 },
    -- Hearthstep
    FlameSkill2 = { ready = 102891917422059, cooldown = 83859560240455, locked = 108395543691051 },
    -- Pyre Ring
    FlameSkill3 = { ready = 110808759516812, cooldown = 115737575861884, locked = 94988376292842 },
    -- Ashen Verdict
    FlameUltimate = { ready = 104380031972420, cooldown = 72488919051578, locked = 86281531025525 },
    -- Volt Dash
    LightningSkill1 = { ready = 71236427082813, cooldown = 137081431592238, locked = 128628750389185 },
    -- Static Needle
    LightningSkill2 = { ready = 95393742402492, cooldown = 132379647448909, locked = 111275038801649 },
    -- Chain Flash
    LightningSkill3 = { ready = 109292245119564, cooldown = 125149086519887, locked = 87884153787998 },
    -- Stormstride
    LightningUltimate = { ready = 120420563326434, cooldown = 84777896380182, locked = 82036325847900 },
    -- Frost Bolt
    FrostSkill1 = { ready = 91107099023438, cooldown = 100245306575550, locked = 111227541351645 },
    -- Rime Field
    FrostSkill2 = { ready = 100548885241570, cooldown = 120008905318791, locked = 87371643801733 },
    -- Iceguard
    FrostSkill3 = { ready = 84202451795861, cooldown = 136224223121361, locked = 114464785662439 },
    -- Stillheart
    FrostUltimate = { ready = 82868511707862, cooldown = 103222159880661, locked = 111589619506148 },
}

-- The icon of a button for somebody with this power. Nil for a skill as long as they have none.
local function of(powerId: string?, actionId: string): Icon?
    return icons[actionId] or icons[`{powerId}{actionId}`]
end

-- Every picture somebody with this power can get to see.
local function forPower(powerId: string?): { number }
    local list: { number } = {}
    local names = { "Basic", "Dodge", "Parry", "Block" }
    if powerId then
        for _, name in { "", "Skill1", "Skill2", "Skill3", "Ultimate" } do
            table.insert(names, powerId .. name)
        end
    end
    for _, name in names do
        local icon = icons[name]
        if icon then
            table.insert(list, icon.ready)
            table.insert(list, icon.cooldown)
            table.insert(list, icon.locked)
        end
    end
    return list
end

return table.freeze({ icons = table.freeze(icons), of = of, forPower = forPower })
