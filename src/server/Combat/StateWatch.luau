--!strict
-- Decides when a player's combat state is worth a StateChanged message. Health, flags, statuses and cooldowns go
-- out on the next frame. Mana drains and refills all the time, so it only goes out in whole points, ten times a second.
local MANA_INTERVAL = 0.1

export type View = {
    health: number,
    mana: number,
    isDodging: boolean,
    isParrying: boolean,
    isBlocking: boolean,
    isStunned: boolean,
    activeStatuses: { string },
    cooldownEndsAt: { [string]: number },
}
export type Watch = { sent: View?, sentAt: number }

local FLAGS = table.freeze({ "health", "isDodging", "isParrying", "isBlocking", "isStunned" })

local function same(a: { [any]: any }, b: { [any]: any }): boolean
    for key, value in a do
        if b[key] ~= value then
            return false
        end
    end
    for key in b do
        if a[key] == nil then
            return false
        end
    end
    return true
end

local function new(): Watch
    return { sent = nil, sentAt = -math.huge }
end

local function changed(sent: View, view: View): boolean
    for _, key in FLAGS do
        if (sent :: any)[key] ~= (view :: any)[key] then
            return true
        end
    end
    return not same(sent.activeStatuses, view.activeStatuses) or not same(sent.cooldownEndsAt, view.cooldownEndsAt)
end

-- True when the caller should send now. The caller hands over fresh tables each time.
local function step(watch: Watch, view: View, now: number): boolean
    local sent = watch.sent
    if sent and not changed(sent, view) then
        local manaMoved = math.floor(sent.mana) ~= math.floor(view.mana)
        if not manaMoved or now - watch.sentAt < MANA_INTERVAL then
            return false
        end
    end
    watch.sent = view
    watch.sentAt = now
    return true
end

return table.freeze({ new = new, step = step })
