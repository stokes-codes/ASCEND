--!strict
-- What covers the screen while a player goes from one place of the game to another. Run: luau tests/travel_screen.luau
local TravelScreen = require("../src/client/UI/TravelScreen") :: any

local checks = 0
local function is(state: any, title: string?, line: string?, what: string)
    local words = TravelScreen.words(state)
    checks += 1
    local got = if words then `{words.title}: {words.line}` else "nothing"
    local want = if title then `{title}: {line}` else "nothing"
    if got ~= want then
        error(`{what}: {got} instead of {want}`, 2)
    end
end

-- One file that is not published, as in Studio: nothing ever covers the screen.
is({ place = "Whole", room = "Lobby" }, nil, nil, "one place")
is({ place = nil, room = nil }, nil, nil, "before the server said anything")
-- The lobby is open until the trip begins.
is({ place = "Lobby", room = "Lobby" }, nil, nil, "in the lobby")
is({ place = "Lobby", room = "Lobby", crossing = "Tower" }, "The Forsaken Tower", "On your way", "to the campaign")
is({ place = "Lobby", room = "Lobby", crossing = "Limitless" }, "Limitless", "On your way", "to the waves")
-- There, a player stands in a lobby nobody can use until the run begins.
is({ place = "Tower", room = "Lobby" }, "The Forsaken Tower", "Getting ready", "arrived")
is({ place = "Limitless", room = "Lobby" }, "Limitless", "Getting ready", "arrived for waves")
is({ place = "Tower", room = "Lobby", count = 1, size = 3 }, "The Forsaken Tower", "1 of 3 players here", "a team gathers")
is({ place = "Tower", room = "Sanctuary" }, nil, nil, "in the hall of the tower")
is({ place = "Limitless", room = "Lobby", isPlaying = true }, nil, nil, "in the arena")
is({ place = "Limitless", room = "Lobby", isOver = true }, "Lobby", "On your way back", "after the last wave")
is({ place = "Tower", room = "Lobby", crossing = "Lobby" }, "Lobby", "On your way back", "home")
is({ place = "Tower", room = "Sanctuary", crossing = "Lobby" }, "Lobby", "On your way back", "home from the hall")
-- The way did not open: they are still in the lobby and may try again.
is({ place = "Lobby", room = "Lobby", hasFailed = true }, "Lobby", "Roblox could not open the way. Try again.", "failed")
is({ place = "Lobby", room = "Lobby", crossing = "Tower", hasFailed = true }, "The Forsaken Tower", "On your way", "the next try")

print(`Travel screen checks passed ({checks})`)
