--!strict
-- Each bootstrap passes an explicit dependency-first list of bound callbacks.
export type Component = {
    name: string,
    init: () -> (),
    start: () -> (),
}

local function boot(components: {Component})
    -- ipairs alone silently truncates a list at the first missing registration.
    local count = 0
    for _ in pairs(components) do
        count += 1
    end

    local initializers: {() -> ()} = {}
    local starters: {() -> ()} = {}
    local seen: {[string]: boolean} = {}
    for index = 1, count do
        local component = assert(components[index], "Expected a dense component list at index " .. index)
        local name = component.name
        assert(type(name) == "string" and name ~= "" and not seen[name], "Invalid or duplicate component: " .. tostring(name))
        assert(type(component.init) == "function" and type(component.start) == "function",
            "Missing lifecycle callback: " .. name)
        seen[name] = true
        initializers[index] = component.init
        starters[index] = component.start
    end

    for _, init in ipairs(initializers) do
        init()
    end
    for _, start in ipairs(starters) do
        start()
    end
end

return table.freeze({ boot = boot })
