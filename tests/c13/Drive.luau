-- Only copied into the temporary Studio place. The owner check ends work on
-- disconnect or unbind. A wave can be empty until the next enemy step.
return function(enemies, id, stillBound, waitFrame)
    local killed = 0
    for _ = 1, 120 do
        if not stillBound() then return killed end
        for _, target in enemies.getTargets(id) do
            if not stillBound() then return killed end
            if enemies.damage(target.id, 10000) == "Killed" then killed += 1 end
        end
        if not stillBound() then return killed end
        waitFrame()
    end
    error("[C13 QA] Encounter did not clear")
end
