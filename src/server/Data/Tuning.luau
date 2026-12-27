--!strict
-- Profile values. Server only.
return table.freeze({
    startLevel = 1,
    -- The most XP or Gold one grant may add. Floor 5 pays 120 XP and 100 Gold; ECONOMY.md tests up to 500 Gold.
    maxGrant = 1000,
})
