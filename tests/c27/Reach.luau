--!strict
-- A gallery prompt can arrive before the server receives the jump position.
-- Allow a short resample window, never a larger activation radius.
return function(radius: number, sample: () -> number?, pause: () -> ()): boolean
    for attempt = 0, 6 do
        local distance = sample()
        if distance == nil then return false end
        if distance <= radius then return true end
        if radius ~= 4 or not (distance <= 7) or attempt == 6 then return false end
        pause()
    end
    return false
end
