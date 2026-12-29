--!strict
-- Feed accepted StateChanged snapshots only. Hidden HUD gains share one reveal.
local function new()
    local revision = -1
    local level: number? = nil
    local pending = false

    local function reveal(): boolean
        local show = pending
        pending = false
        return show
    end

    local function observe(nextRevision: number, nextLevel: number, visible: boolean): boolean
        if nextRevision <= revision then return false end
        local previous = level
        revision, level = nextRevision, nextLevel
        if previous ~= nil and previous ~= nextLevel then
            pending = nextLevel > previous
        end
        return visible and reveal()
    end

    return { observe = observe, reveal = reveal }
end

return table.freeze({ new = new })
