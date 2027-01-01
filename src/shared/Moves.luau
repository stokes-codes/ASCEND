--!strict
-- One accepted move of a player as text. The server writes it on the player as `Move`, and the screens of others draw it.
-- The number makes two equal moves two texts. "End" takes a guard down.
export type Move = { number: number, name: string, aim: vector }

local function text(number: number, name: string, aim: vector): string
    return string.format("%d:%s:%.3f:%.3f:%.3f", number, name, aim.x, aim.y, aim.z)
end

local function read(value: any): Move?
    if type(value) ~= "string" then
        return nil
    end
    local parts = string.split(value, ":")
    local number, x, y, z = tonumber(parts[1]), tonumber(parts[3]), tonumber(parts[4]), tonumber(parts[5])
    if #parts ~= 5 or not number or not x or not y or not z then
        return nil
    end
    local aim = vector.create(x, y, z)
    local length = vector.magnitude(aim)
    -- Also false for a number that is none.
    if not (length > 0.5 and length < 2) then
        return nil
    end
    return { number = number, name = parts[2], aim = aim / length }
end

return table.freeze({ text = text, read = read })
