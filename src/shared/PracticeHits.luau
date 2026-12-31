--!strict
-- The damage numbers of the training area on their way to the screen of the player who hit. They travel in one attribute,
-- and the network may skip a value of it. So it holds every hit of the last moment, each with its own number.
-- "12:1:35.5,13:2:35.5" is hit 12 on dummy 1 and hit 13 on dummy 2.
local KEPT_SECONDS = 1

export type Notes = { count: number, hits: { { id: number, dummy: number, damage: number, at: number } } }
export type Hit = { dummy: number, damage: number }

local function new(): Notes
    return { count = 0, hits = {} }
end

local function add(notes: Notes, dummy: number, damage: number, now: number)
    while notes.hits[1] and now - notes.hits[1].at > KEPT_SECONDS do
        table.remove(notes.hits, 1)
    end
    notes.count += 1
    table.insert(notes.hits, { id = notes.count, dummy = dummy, damage = damage, at = now })
end

local function text(notes: Notes): string
    local parts: { string } = {}
    for _, hit in notes.hits do
        table.insert(parts, string.format("%d:%d:%.2f", hit.id, hit.dummy, hit.damage))
    end
    return table.concat(parts, ",")
end

-- What came after hit `last`, and the last one now.
local function fresh(value: any, last: number): ({ Hit }, number)
    local hits: { Hit } = {}
    if type(value) ~= "string" then
        return hits, last
    end
    for id, dummy, damage in string.gmatch(value, "(%d+):(%d+):([%d%.]+)") do
        local number, much = tonumber(id), tonumber(damage)
        if number and much and number > last then
            table.insert(hits, { dummy = tonumber(dummy) :: number, damage = much })
            last = number
        end
    end
    return hits, last
end

return table.freeze({ new = new, add = add, text = text, fresh = fresh })
