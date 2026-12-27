--!strict
-- Each bootstrap passes an explicit dependency-first list of bound callbacks.
export type Component = {
    name: string,
    init: () -> (),
    start: () -> (),
}

local function boot(components: {Component})
    local seen: {[string]: boolean} = {}
    for _, component in ipairs(components) do
        local name = component.name
        assert(name ~= "" and not seen[name], "Invalid or duplicate component: " .. name)
        assert(type(component.init) == "function" and type(component.start) == "function",
            "Missing lifecycle callback: " .. name)
        seen[name] = true
    end

    for _, component in ipairs(components) do
        component.init()
    end
    for _, component in ipairs(components) do
        component.start()
    end
end

return table.freeze({ boot = boot })
