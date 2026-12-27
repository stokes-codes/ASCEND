--!strict
-- Each bootstrap passes an explicit dependency-first list of bound callbacks.
-- init and start must return promptly. Yielding is rejected so one component
-- cannot stall later callbacks or the ready log. Spawn background work inside
-- start after connecting listeners; do not wait or loop on the boot thread.
export type Component = {
    name: string,
    init: () -> (),
    start: () -> (),
}

local function invoke(phase: string, name: string, callback: () -> ())
    local thread = coroutine.create(callback)
    local ok, err = coroutine.resume(thread)
    if not ok then
        error("[ASCEND] " .. phase .. " failed: " .. name .. ": " .. debug.traceback(thread, tostring(err)), 0)
    end
    if coroutine.status(thread) ~= "dead" then
        pcall(coroutine.close, thread)
        error("[ASCEND] " .. phase .. " yielded: " .. name, 0)
    end
end

local function boot(components: {Component})
    -- ipairs alone silently truncates a list at the first missing registration.
    local count = 0
    for _ in pairs(components) do
        count += 1
    end

    local names: {string} = {}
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
        names[index] = name
        initializers[index] = component.init
        starters[index] = component.start
    end

    for index, init in ipairs(initializers) do
        invoke("init", names[index], init)
    end
    for index, start in ipairs(starters) do
        invoke("start", names[index], start)
    end
end

return table.freeze({ boot = boot })
