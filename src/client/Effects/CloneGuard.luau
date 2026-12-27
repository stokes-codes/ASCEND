--!strict
-- Roblox Clone returns nil when Archivable is false. Ghost copies must skip those parts.
local function usable(archivable: boolean, cloned: any): boolean
    return archivable == true and cloned ~= nil
end

return table.freeze({ usable = usable })
