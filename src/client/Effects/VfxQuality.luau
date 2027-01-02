--!strict
-- Pure VFX-01 Phase 6 performance presets, distance culling, rolling particle budget,
-- and accessibility scaling (reduced flash / reduced shake / reduced motion).
-- Engine-free so CLI tests verify every rule directly without Roblox instances.
-- Enemy attack warnings (isCriticalTell == true) stay readable at every preset.

export type Quality = "Low" | "Medium" | "High"
export type Preset = {
    quality: Quality,
    particleScale: number,
    maxParticlesPerBurst: number,
    maxParticlesPerSecond: number,
    maxActiveLights: number,
    fadeDistance: number,
    cullDistance: number,
    shakeScale: number,
    flashScale: number,
    allowPointLights: boolean,
    tellMinScale: number,
}
export type Budget = {
    take: (
        now: number,
        requested: number,
        quality: any,
        reducedMotion: boolean,
        distance: number?,
        isCriticalTell: boolean?
    ) -> number,
    used: (now: number) -> number,
    reset: () -> (),
}

local PRESETS: { [Quality]: Preset } = table.freeze({
    Low = table.freeze({
        quality = "Low",
        particleScale = 0.35,
        maxParticlesPerBurst = 14,
        maxParticlesPerSecond = 80,
        maxActiveLights = 1,
        fadeDistance = 40,
        cullDistance = 65,
        shakeScale = 0.5,
        flashScale = 0.4,
        allowPointLights = false,
        tellMinScale = 1.0,
    }),
    Medium = table.freeze({
        quality = "Medium",
        particleScale = 0.65,
        maxParticlesPerBurst = 28,
        maxParticlesPerSecond = 160,
        maxActiveLights = 3,
        fadeDistance = 65,
        cullDistance = 100,
        shakeScale = 0.85,
        flashScale = 0.75,
        allowPointLights = true,
        tellMinScale = 1.0,
    }),
    High = table.freeze({
        quality = "High",
        particleScale = 1.0,
        maxParticlesPerBurst = 48,
        maxParticlesPerSecond = 260,
        maxActiveLights = 6,
        fadeDistance = 105,
        cullDistance = 160,
        shakeScale = 1.0,
        flashScale = 1.0,
        allowPointLights = true,
        tellMinScale = 1.0,
    }),
} :: any)

local ORDER: { Quality } = table.freeze({ "High", "Medium", "Low" } :: { Quality })

local function defaultQuality(isTouchOnly: boolean): Quality
    return if isTouchOnly then "Medium" else "High"
end

local function presetOf(quality: any): Preset
    if quality == "Low" then
        return PRESETS.Low
    elseif quality == "Medium" then
        return PRESETS.Medium
    end
    return PRESETS.High
end

-- Enemy attack warnings (isCriticalTell == true) never fade or cull with distance.
local function distanceFactor(distance: number?, quality: any, isCriticalTell: boolean?): number
    if isCriticalTell == true or distance == nil then
        return 1.0
    end
    local preset = presetOf(quality)
    if distance <= preset.fadeDistance then
        return 1.0
    elseif distance >= preset.cullDistance then
        return 0.0
    end
    return 1.0 - (distance - preset.fadeDistance) / (preset.cullDistance - preset.fadeDistance)
end

local function effectiveShake(strength: number, quality: any, reducedMotion: boolean, reducedShake: boolean): number
    if reducedMotion or reducedShake or strength <= 0 then
        return 0
    end
    return strength * presetOf(quality).shakeScale
end

local function effectiveFlash(intensity: number, quality: any, reducedMotion: boolean, reducedFlash: boolean): number
    if intensity <= 0 then
        return 0
    end
    local preset = presetOf(quality)
    local accessScale = if reducedMotion or reducedFlash then 0.35 else 1.0
    return intensity * preset.flashScale * accessScale
end

local function allowLight(
    quality: any,
    reducedMotion: boolean,
    reducedFlash: boolean,
    activeLights: number,
    distance: number?
): boolean
    if reducedMotion or reducedFlash then
        return false
    end
    local preset = presetOf(quality)
    if not preset.allowPointLights or activeLights >= preset.maxActiveLights then
        return false
    end
    return distanceFactor(distance, preset.quality, false) > 0
end

-- Rolling 1-second particle budget. Guarantees critical enemy tells remain readable even under load.
local function newBudget(): Budget
    local entries: { { at: number, count: number } } = {}

    local function prune(now: number): number
        local total = 0
        local writeIdx = 1
        for readIdx = 1, #entries do
            local entry = entries[readIdx]
            if now - entry.at < 1.0 then
                entries[writeIdx] = entry
                writeIdx += 1
                total += entry.count
            end
        end
        for i = #entries, writeIdx, -1 do
            entries[i] = nil
        end
        return total
    end

    return {
        take = function(
            now: number,
            requested: number,
            quality: any,
            reducedMotion: boolean,
            distance: number?,
            isCriticalTell: boolean?
        ): number
            local safeReq = math.max(0, math.floor(requested))
            if safeReq == 0 then
                return 0
            end
            local current = prune(now)
            if isCriticalTell == true then
                local guaranteed = math.min(safeReq, math.max(4, math.ceil(safeReq * 0.5)))
                table.insert(entries, { at = now, count = guaranteed })
                return guaranteed
            end
            local preset = presetOf(quality)
            local dist = distanceFactor(distance, preset.quality, false)
            if dist <= 0 then
                return 0
            end
            local scale = preset.particleScale * (if reducedMotion then 0.4 else 1.0) * dist
            local wanted = math.min(preset.maxParticlesPerBurst, math.max(1, math.ceil(safeReq * scale)))
            local perSecCap = if reducedMotion
                then math.ceil(preset.maxParticlesPerSecond * 0.5)
                else preset.maxParticlesPerSecond
            local remaining = math.max(0, perSecCap - current)
            local granted = math.min(wanted, remaining)
            if granted > 0 then
                table.insert(entries, { at = now, count = granted })
            end
            return granted
        end,
        used = function(now: number): number
            return prune(now)
        end,
        reset = function()
            table.clear(entries)
        end,
    }
end

return table.freeze({
    PRESETS = PRESETS,
    ORDER = ORDER,
    defaultQuality = defaultQuality,
    presetOf = presetOf,
    distanceFactor = distanceFactor,
    effectiveShake = effectiveShake,
    effectiveFlash = effectiveFlash,
    allowLight = allowLight,
    newBudget = newBudget,
})
