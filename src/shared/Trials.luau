--!strict
-- How Lightning and Frost are earned (Joshua, 2026-12-30: "Yes, both" to earning them by playing). Flame needs nothing.
-- The server counts from Skills.changeLevel on, over all runs of a visit. The client shows the same numbers.
-- PROVISIONAL: the deeds and how many.
export type Deed = "Evaded" | "Parried"
export type Trial = {
    deed: Deed,
    count: number,
    -- For the button, before the numbers.
    word: string,
    line: string,
    -- The player attribute that carries the progress to the client.
    attribute: string,
}

local trials: { [string]: Trial } = {
    Lightning = table.freeze({
        deed = "Evaded", count = 15, word = "DODGED", line = "Dodge through 15 attacks", attribute = "TrialLightning",
    }) :: any,
    Frost = table.freeze({
        deed = "Parried", count = 15, word = "PARRIED", line = "Parry 15 attacks", attribute = "TrialFrost",
    }) :: any,
}

return table.freeze(trials)
