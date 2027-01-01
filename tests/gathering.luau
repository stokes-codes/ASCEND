--!strict
-- Teams in the lobby: open to anybody until they are full, or locked, and then the others have to ask. The real Gathering.
local Gathering = require("../src/server/Tower/Gathering") :: any
local Panel = require("../src/client/UI/TeamPanel") :: any

local passed = 0
local function test(name: string, run: () -> ())
    local ok, problem = pcall(run)
    assert(ok, `{name}: {problem}`)
    passed += 1
end
local function check(ok: boolean, what: string)
    assert(ok, what)
end

local function lobby()
    local shown: { [any]: any }, started, bodies = {}, {} :: { any }, {} :: { [any]: boolean }
    local line = Gathering.new({
        sizes = { Solo = 1, Duo = 2, Trio = 3 },
        isReady = function() return true end,
        hasBody = function(player) return bodies[player] ~= false end,
        idOf = function(player) return player end,
        onWaiting = function(player, how) shown[player] = how end,
        start = function(team, mode)
            table.insert(started, { mode = mode, team = table.concat(team, " ") })
            return { ok = true }
        end,
    })
    return { line = line, shown = shown, started = started, bodies = bodies }
end

test("an open team takes anybody until it is full, and then it starts", function()
    local at = lobby()
    at.line.Join("Ann", "Trio")
    check(at.shown.Ann.isOwner and not at.shown.Ann.isLocked and at.shown.Ann.count == 1, "first")
    at.line.Join("Bo", "Trio")
    check(at.shown.Bo.count == 2 and not at.shown.Bo.isOwner and at.shown.Bo.owner == "Ann", "second")
    at.line.Join("Cy", "Trio")
    check(#at.started == 1 and at.started[1].team == "Ann Bo Cy" and at.shown.Ann == nil, "starts")
end)

test("a locked team lets nobody in without a yes", function()
    local at = lobby()
    at.line.Join("Ann", "Duo")
    check(at.line.Act("Ann", "Lock").ok and at.shown.Ann.isLocked, "locked")
    at.line.Join("Bo", "Duo")
    check(#at.started == 0 and at.shown.Bo.door == "Locked" and at.shown.Bo.owner == "Ann" and at.shown.Ann.count == 1, "at the door")
    check(at.shown.Ann.asks == nil, "standing there is not asking")
    check(not at.line.Act("Bo", "Yes:Bo").ok and not at.line.Act("Bo", "Unlock").ok, "not for the one outside")
    check(at.line.Act("Bo", "Ask").ok and at.shown.Bo.door == "Asked" and at.shown.Ann.asks == "Bo", "asks")
    check(not at.line.Act("Ann", "Yes:Cy").ok, "nobody by that name")
    check(at.line.Act("Ann", "Yes:Bo").ok and at.started[1].team == "Ann Bo", "let in")
end)

test("a no is for this team, and there is another way to play", function()
    local at = lobby()
    at.line.Join("Ann", "Duo") at.line.Act("Ann", "Lock")
    at.line.Join("Bo", "Duo") at.line.Act("Bo", "Ask")
    check(at.line.Act("Ann", "No:Bo").ok and at.shown.Bo.door == "Refused" and at.shown.Ann.asks == nil, "no")
    check(not at.line.Act("Bo", "Ask").ok, "asks once")
    check(at.line.Act("Bo", "Own").ok and at.shown.Bo.door == nil and at.shown.Bo.isOwner and not at.shown.Bo.isLocked, "own team, open")
    at.line.Join("Cy", "Duo")
    check(at.started[1].team == "Bo Cy" and at.shown.Ann.count == 1, "a locked team blocks nobody")
    at.line.Join("Bo", "Duo")
    check(at.shown.Bo.door == nil, "not at the same door again")
end)

test("askers come one after the other, and one who walks off is forgotten", function()
    local at = lobby()
    at.line.Join("Ann", "Trio") at.line.Act("Ann", "Lock")
    for _, name in { "Bo", "Cy", "Di" } do
        at.line.Join(name, "Trio") at.line.Act(name, "Ask")
    end
    check(at.shown.Ann.asks == "Bo", "first come")
    check(at.line.Leave("Bo") and at.shown.Ann.asks == "Cy" and at.shown.Bo == nil, "walks off")
    at.line.Act("Ann", "Yes:Cy")
    check(at.shown.Cy.count == 2 and at.shown.Cy.door == nil and at.shown.Ann.asks == "Di", "next")
end)

test("unlocking lets in who stands there, and the rest get a team of their own", function()
    local at = lobby()
    at.line.Join("Ann", "Duo") at.line.Act("Ann", "Lock")
    at.line.Join("Bo", "Duo") at.line.Join("Cy", "Duo")
    check(at.line.Act("Ann", "Unlock").ok and at.started[1].team == "Ann Bo", "in")
    check(at.shown.Cy.isOwner and at.shown.Cy.door == nil, "rest")
end)

test("nobody is left at the door of a team that is gone", function()
    local at = lobby()
    at.line.Join("Ann", "Duo") at.line.Act("Ann", "Lock")
    at.line.Join("Bo", "Duo") at.line.Act("Bo", "Ask")
    at.line.Leave("Ann")
    check(at.shown.Bo.isOwner and at.shown.Bo.door == nil and at.shown.Bo.count == 1, "own team")
end)

test("the lock stays when the owner leaves, with the next one in charge", function()
    local at = lobby()
    at.line.Join("Ann", "Trio") at.line.Join("Bo", "Trio")
    check(not at.line.Act("Bo", "Lock").ok, "only the owner")
    at.line.Act("Ann", "Lock") at.line.Leave("Ann")
    check(at.shown.Bo.isOwner and at.shown.Bo.isLocked, "next")
end)

test("somebody in an open team can go private, and the others find each other", function()
    local at = lobby()
    at.line.Join("Ann", "Trio") at.line.Join("Bo", "Trio")
    check(at.line.Act("Bo", "Own").ok and at.shown.Bo.isLocked and at.shown.Bo.isOwner and at.shown.Ann.count == 1, "own")
    at.line.Act("Bo", "Unlock")
    check(at.shown.Bo.count == 2 and at.shown.Ann.count == 2 and at.shown.Bo.owner == "Ann", "two open teams become one")
end)

test("random: everybody is in one place, no team is too big, and no lock is passed without a yes", function()
    local random = Random and Random.new(7)
    local function pick(n: number): number return if random then random:NextInteger(1, n) else math.random(n) end
    math.randomseed(7)
    for _ = 1, 60 do
        local at = lobby()
        local names = { "A", "B", "C", "D", "E", "F" }
        for _ = 1, 200 do
            local who = names[pick(#names)]
            local before = at.shown[who]
            local way = pick(9)
            local starts = #at.started
            if way <= 2 then at.line.Join(who, if pick(2) == 1 then "Duo" else "Trio")
            elseif way == 3 then at.line.Leave(who)
            elseif way == 4 then at.line.Act(who, "Lock")
            elseif way == 5 then at.line.Act(who, "Unlock")
            elseif way == 6 then at.line.Act(who, "Ask")
            elseif way == 7 then at.line.Act(who, "Own")
            elseif before and before.asks then at.line.Act(who, (if way == 8 then "Yes:" else "No:") .. before.asks)
            end
            at.bodies[names[pick(#names)]] = pick(4) > 1
            at.line.Step()
            local teams: { [string]: number } = {}
            for _, how in at.shown do
                check(how.count <= how.size, "too big")
                if how.door then
                    check(how.door ~= "Asked" or at.shown[how.owner].isOwner, "asks somebody in charge")
                    check(at.shown[how.owner].isLocked and at.shown[how.owner].mode == how.mode, "door of a locked team")
                else
                    teams[how.owner] = (teams[how.owner] or 0) + 1
                end
            end
            for owner, count in teams do
                check(at.shown[owner].count == count and at.shown[owner].isOwner, "count is true")
            end
            for index = starts + 1, #at.started do
                check(#string.split(at.started[index].team, " ") == (if at.started[index].mode == "Duo" then 2 else 3), "full team")
            end
        end
    end
end)

test("the row offers what the server takes, and always a way out", function()
    local function now(more: any): any
        local base = { mode = "Duo", count = 1, size = 2, isLocked = false, isOwner = false, owner = "Ann", door = nil, asks = nil }
        for key, value in more do (base :: any)[key] = value end
        return base
    end
    local function acts(more: any): string
        local list = {}
        for _, choice in Panel.choices(now(more)) do
            check(choice.act == "Cancel" or Gathering.isAct(choice.act), choice.act)
            table.insert(list, choice.act)
        end
        check(#list <= 3, "three buttons")
        return table.concat(list, " ")
    end
    check(acts({ isOwner = true }) == "Lock Cancel", "owner")
    check(acts({ isOwner = true, isLocked = true }) == "Unlock Cancel", "locked")
    check(acts({}) == "Own Cancel", "member")
    check(acts({ isLocked = true }) == "Cancel", "member of a private team")
    check(acts({ isLocked = true, door = "Locked" }) == "Ask Own Cancel", "door")
    check(acts({ isLocked = true, door = "Asked" }) == "Own Cancel", "asked")
    check(acts({ isOwner = true, isLocked = true, asks = { id = 12, name = "Bo" } }) == "Yes:12 No:12", "answer")
    check(Panel.lobbyText(now({ isLocked = true, door = "Refused" })) == "Ann said no.", "words")
    check(Gathering.isAct("Duo") == false and Gathering.isAct("Yes:") == false and Gathering.isAct(nil) == false, "no act")
    for count = 1, 3 do
        local row = Panel.lobbyRow({ x = 8, y = 500, w = 359, h = 48 }, count)
        local last = row.buttons[count]
        check(math.abs(last.x + last.w - 359) < 0.01 and last.y + last.h == row.panel.h and last.w >= 100, "fits a phone")
    end
end)

print(`Gathering checks passed ({passed})`)
