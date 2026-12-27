--!strict
-- Turns an untrusted CombatAction payload into a validated request. Never trusts client vectors or lengths.
local BlockRelease = require("../Network/BlockRelease")

local MIN_AIM = 1e-3
local MAX_REQUEST_ID_BYTES = 36

local ACTIONS: { [any]: boolean } = table.freeze({
    Basic = true,
    Dodge = true,
    Parry = true,
    Block = true,
    Skill1 = true,
    Skill2 = true,
    Skill3 = true,
    Ultimate = true,
} :: { [any]: boolean })
local FIELDS: { [any]: boolean } =
    table.freeze({ actionId = true, aim = true, requestId = true, released = true } :: { [any]: boolean })

export type Request = { actionId: string, aim: vector, released: boolean, requestId: string? }
export type ParseResult =
    { ok: true, request: Request }
    | { ok: false, reason: "Invalid" | "Unavailable", actionId: string?, requestId: string? }

local function flatUnit(value: vector): vector?
    local flat = vector.create(value.x, 0, value.z)
    return if vector.magnitude(flat) >= MIN_AIM then vector.normalize(flat) else nil
end

-- facing is the server-side HumanoidRootPart look vector, used only when a dodge has no usable direction.
local function parse(payload: any, facing: vector?): ParseResult
    if type(payload) ~= "table" then
        return { ok = false, reason = "Invalid" }
    end
    local actionId: string? = if ACTIONS[payload.actionId] then payload.actionId else nil
    local requestId: string? = nil
    if type(payload.requestId) == "string" and #payload.requestId <= MAX_REQUEST_ID_BYTES then
        requestId = payload.requestId
    end
    local function reject(reason: "Invalid" | "Unavailable"): ParseResult
        return { ok = false, reason = reason, actionId = actionId, requestId = requestId }
    end

    if not actionId or (payload.requestId ~= nil and not requestId) then
        return reject("Invalid")
    end
    for field in payload do
        if not FIELDS[field] then
            return reject("Invalid")
        end
    end
    if not BlockRelease.isValid(actionId, payload.released) then
        return reject("Invalid")
    end
    -- Vector3 is Luau's native vector type. A NaN, infinite or overflowing component makes the length fail here.
    if type(payload.aim) ~= "vector" then
        return reject("Invalid")
    end
    -- Studio narrows this to Vector3, which it does not accept as a vector.
    local aim = (payload.aim :: any) :: vector
    local length = vector.magnitude(aim)
    if length ~= length or length == math.huge then
        return reject("Invalid")
    end

    local direction: vector? = nil
    if actionId == "Dodge" then
        direction = flatUnit(aim) or (if facing then flatUnit(facing) else nil)
        if not direction then
            return reject("Unavailable")
        end
    elseif length >= MIN_AIM then
        direction = vector.normalize(aim)
    end
    if not direction then
        return reject("Invalid")
    end
    return {
        ok = true,
        request = { actionId = actionId, aim = direction, released = payload.released == true, requestId = requestId },
    }
end

return table.freeze({ parse = parse })
