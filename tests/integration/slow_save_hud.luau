-- Run via python3 tests/check_slow_save.py. No Roblox instances or storage.
local h = require("../tower_service")
local UIState = require("../../src/client/UI/Slice0UIState")
local Theme = table.clone(require("../../src/client/UI/Slice0UITheme"))
Theme.setBarFill = function() end

local function check(delay)
    local t = h.tower()
    local streamRevisions, enemyBars = {}, {}
    local latestRun, latestState, stateBeforeLatest
    local victoryLapsed, sanctuaryCollapsed, shopOpen = false, false, false
    local GuiService, UserInputService = {}, {}
    local workspace = { GetServerTimeNow = function() return t.now end }
    local function noop() end
    local defeatScreen = { hide = noop }
    local function currentInputKind() return "gamepad" end
    local function clearEnemyBars() table.clear(enemyBars) end
    local closeShop, paintStun, setFlameCardSelected, refreshEnemyFallback = noop, noop, noop, noop
    local hideVictoryCinematic, showVictoryCinematic = noop, noop
    local sanctuary, gate, flame, sanctuaryTitle, sanctuaryReopen, sanctuaryClose = {}, {}, {}, {}, {}, {}
    local menuChip, shopPlus, actions, enemyPanel, flags, runPanel = {}, {}, {}, {}, {}, {}
    local floorChip, floorLabel, runLabel, bossLabel, reject, rejectLabel = {}, {}, {}, {}, {}, {}
    local progress, vitals, healthLabel, manaLabel, healthFill, manaFill = {}, {}, {}, {}, {}, {}
    local progressLabel, goldBadge, shopBalance, xpLabel, xpFill = {}, {}, {}, {}, {}
    local resultPanel, resultLabel, levelUpLabel, rewardXp, rewardGold = {}, {}, {}, {}, {}
    local resultScale, countdownTrack, countdownText, skipButton = {}, {}, {}, {}
    local stateRevisionAtClear, skipPendingRunId, victoryBaseline, rewardAnimStartedAt
    local victoryRecoveryAsked, victoryRecoveryGotState, victoryRecoveryGotRun, victoryRecoveryRevisionAtAsk
    -- INSERT HUD HANDLERS

    local function profile(revision, paid, health)
        updateState({
            version = 1, revision = revision, powerId = "Flame",
            level = if paid then 2 else 1, gold = if paid then 40 else 0,
            xp = if paid then 8 else 0, xpToNextLevel = if paid then 55 else 40,
            health = health, maxHealth = 100, mana = 100, maxMana = 100,
            isStunned = false, isDodging = false, isParrying = false, isBlocking = false,
            activeStatuses = {}, cooldownEndsAt = {},
        })
    end
    local function home()
        assert(not latestRun and sanctuary.Visible and gate.Visible and GuiService.SelectedObject == gate)
        assert(floorLabel.Text == Theme.floorChipText(nil) and not actions.Visible)
        assert(not victoryLapsed and not reject.Visible and not resultPanel.Visible)
        assert(not countdownText.Visible and not skipButton.Active and not bossLabel.Visible)
    end
    profile(1, false, 60)
    local key = t.begin()
    updateRun(h.last(t))
    assert(actions.Visible and not sanctuary.Visible)
    victoryLapsed, reject.Visible, rejectLabel.Text = true, true, Theme.copy.gateOpen
    t.service.OnEncounterCleared(key)
    local securing = h.last(t)
    local invalid = table.clone(securing)
    invalid.revision, invalid.returnsAt = 1000, 999
    updateRun(invalid)
    assert(latestRun.phase == "Combat")
    updateRun(securing)
    assert(latestRun.phase == "Securing" and floorLabel.Text == "SAVING…")
    assert(not actions.Visible and not sanctuary.Visible and not shopPlus.Visible)
    assert(not reject.Visible and not victoryLapsed and not countdownText.Visible and not resultPanel.Visible)
    t.onGrant = function() coroutine.yield() end
    local worker = coroutine.create(t.service.Step)
    assert(coroutine.resume(worker) and coroutine.status(worker) == "suspended")
    t.play(t.now + delay)
    if delay == 12 then
        assert(h.last(t).phase == "Returned")
        updateRun(h.last(t))
        home()
        assert(goldBadge.Text == "0")
    end
    assert(coroutine.resume(worker) and coroutine.status(worker) == "dead")
    local terminal = h.last(t)
    if delay < 10 then
        assert(terminal.phase == "Cleared")
        updateRun(terminal)
        assert(resultPanel.Visible and skipButton.Visible)
        profile(2, true, 60)
        t.play(t.now + 6)
        profile(3, true, 100)
    else
        assert(terminal.phase == "Returned")
        profile(2, true, 100)
        profile(1, false, 60)
    end
    updateRun(securing)
    updateRun(terminal)
    home()
    assert(goldBadge.Text == "40" and xpLabel.Text == "8/55")
    assert(#t.returned == 1 and t.count("gate") == 0 and #t.grants == 1)
    local fresh = t.begin()
    updateRun(h.last(t))
    updateRun(terminal)
    t.service.OnEncounterCleared(key)
    t.service.Step()
    assert(fresh ~= key and latestRun.encounterId == fresh and actions.Visible and not sanctuary.Visible)
    assert(#t.grants == 1 and not resultPanel.Visible)
    print("HUD transition passed", delay)
end

for _, seconds in { 0, 3, 12 } do check(seconds) end
