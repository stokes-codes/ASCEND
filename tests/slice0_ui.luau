--!strict
local UIState = require("../src/client/UI/Slice0UIState")
local Theme = require("../src/client/UI/Slice0UITheme")
local TowerTuning = require("../src/server/Tower/Tuning") :: any
local Shop = require("../src/client/UI/Slice0Shop")

local function state(
    revision: number,
    health: number,
    mana: number,
    xp: number,
    gold: number,
    level: number?
): UIState.VictoryStateView
    return {
        revision = revision,
        health = health,
        maxHealth = 100,
        mana = mana,
        maxMana = 100,
        level = level or 1,
        xp = xp,
        gold = gold,
    }
end

local combatFull = state(5, 100, 100, 0, 0)
local paidFull = state(6, 100, 100, 8, 40, 2)
local returnedFull = state(7, 100, 100, 8, 40, 2)
local combatHurt = state(5, 40, 55, 0, 0)
local paidHurt = state(6, 40, 55, 8, 40, 2)
local returnedAfterHurt = state(7, 100, 100, 8, 40, 2)

-- Unrelated full-resource updates during the countdown still do not dismiss.
assert(not UIState.isVictoryReturnSnapshot("Cleared", 15, combatFull, nil, 5, 10, false))
assert(not UIState.isVictoryReturnSnapshot("Cleared", 15, paidFull, combatFull, 5, 10, false))

-- Payment snapshot with full HP/mana must not dismiss just because Skip is pending.
assert(UIState.isRewardSettlementSnapshot(combatFull, paidFull))
assert(not UIState.isVictoryReturnSnapshot("Cleared", 15, paidFull, combatFull, 5, 10, true))
assert(not UIState.isVictoryReturnSnapshot("Cleared", 15, paidHurt, combatHurt, 5, 10, true))

-- After Skip, a restored-resource snapshot is the return. An identical paid snapshot is not.
assert(not UIState.isVictoryReturnSnapshot("Cleared", 15, returnedFull, paidFull, 5, 10, true))
assert(UIState.isVictoryReturnSnapshot("Cleared", 15, returnedAfterHurt, paidHurt, 5, 10, true))

-- Deadline return still waits for a non-settlement, non-identical snapshot.
assert(not UIState.isVictoryReturnSnapshot("Cleared", 15, paidFull, combatFull, 5, 15, false))
assert(not UIState.isVictoryReturnSnapshot("Cleared", 15, returnedFull, paidFull, 5, 15, false))
assert(UIState.isIdenticalHudSnapshot(paidFull, returnedFull))
assert(UIState.isVictoryReturnSnapshot("Cleared", 15, returnedAfterHurt, paidHurt, 5, 15, false))

-- Missing baseline: first snapshot after Cleared is adopted, not treated as return.
assert(UIState.adoptVictoryBaseline(nil, nil, combatFull) == 5)
assert(not UIState.isVictoryReturnSnapshot("Cleared", 15, combatFull, nil, 5, 10, true))
assert(not UIState.isVictoryReturnSnapshot("Cleared", 15, paidFull, combatFull, 5, 10, true))
assert(not UIState.isVictoryReturnSnapshot("Cleared", 15, returnedFull, paidFull, 5, 16, false))

-- Skip RequestRejected is recognized; other request rejections are not.
assert(UIState.isSkipRequestRejected({ request = "SkipReturn", reason = "WrongPhase" }))
assert(not UIState.isSkipRequestRejected({ request = "StartRun", reason = "WrongPhase" }))
assert(not UIState.isSkipRequestRejected({ reason = "WrongPhase" }))

-- Lost post-return recovery may use existing C13 RequestSnapshot only when present.
assert(UIState.shouldRequestVictorySnapshot("Cleared", 15, 16, false, true))
assert(UIState.shouldRequestVictorySnapshot("Cleared", 15, 10, true, true))
assert(not UIState.shouldRequestVictorySnapshot("Cleared", 15, 10, false, true))
assert(not UIState.shouldRequestVictorySnapshot("Cleared", 15, 16, false, false))
assert(not UIState.shouldRequestVictorySnapshot("Combat", 15, 16, true, true))

-- Client RequestSnapshot cooldown is at least 3 seconds.
assert(UIState.snapshotRequestCooldown() >= 3)
assert(not UIState.canSendSnapshotRequest(10, 8))
assert(UIState.canSendSnapshotRequest(10, 7))
assert(UIState.canSendSnapshotRequest(13, 10))

-- Missed join snapshots retry after the C13 3 s wait, then stop on state or teardown.
assert(UIState.initialSnapshotDelay() >= 3)
assert(UIState.initialSnapshotRetryLimit() >= 2)
assert(UIState.initialSnapshotRetryDeadline() > UIState.initialSnapshotDelay())
assert(not UIState.shouldRequestInitialSnapshot(false, 2.9, 10, 0, true, 0))
assert(UIState.shouldRequestInitialSnapshot(false, 3, 10, 0, true, 0))
assert(not UIState.shouldRequestInitialSnapshot(true, 3, 10, 0, true, 0))
assert(not UIState.shouldRequestInitialSnapshot(false, 3, 10, 0, false, 0))
assert(not UIState.shouldRequestInitialSnapshot(false, 6, 10, 8, true, 1))
assert(UIState.shouldRequestInitialSnapshot(false, 6, 11, 8, true, 1))
assert(not UIState.shouldRequestInitialSnapshot(false, 21, 30, 0, true, UIState.initialSnapshotRetryLimit()))
assert(UIState.shouldKeepInitialSnapshotRetry(false, true, 3, 0))
assert(not UIState.shouldKeepInitialSnapshotRetry(true, true, 3, 1))
assert(not UIState.shouldKeepInitialSnapshotRetry(false, false, 3, 1))
assert(not UIState.shouldKeepInitialSnapshotRetry(false, true, UIState.initialSnapshotRetryDeadline(), 1))
assert(not UIState.shouldKeepInitialSnapshotRetry(false, true, 4, UIState.initialSnapshotRetryLimit()))

-- After a return there is no run, so C13 answers StateChanged only.
assert(not UIState.victoryRecoveryReturned(true, true, true, 1.5))
assert(not UIState.victoryRecoveryReturned(true, true, false, 0.4))
assert(UIState.victoryRecoveryReturned(true, true, false, 1))
assert(not UIState.victoryRecoveryReturned(true, false, false, 2))
assert(UIState.isVictoryRecoveryState(true, 6, 7))
assert(not UIState.isVictoryRecoveryState(true, 6, 6))
assert(not UIState.isVictoryRecoveryState(true, 6, 5))
assert(not UIState.isVictoryRecoveryState(false, 6, 7))
assert(UIState.isVictoryRecoveryState(true, nil, 1))

assert(UIState.canonicalSkipReturnPath() == "ASCEND.Network.SkipReturn")
assert(UIState.canonicalRequestSnapshotPath() == "ASCEND.Network.RequestSnapshot")
local minWidth, minHeight = UIState.skipButtonMinSize()
assert(minWidth >= 48 and minHeight >= 48)

-- StartRun Unavailable is "Choose a starter power first" only when powerId is missing.
local noPowerCopy = UIState.startRunRejectCopy("Unavailable", nil)
local notReadyCopy = UIState.startRunRejectCopy("Unavailable", "Flame")
assert(noPowerCopy == "Choose a starter power first")
assert(notReadyCopy == "Not available.")
assert(UIState.chooseFlamePromptVisible(nil, false))
assert(not UIState.chooseFlamePromptVisible(nil, true))
assert(not UIState.chooseFlamePromptVisible("Flame", false))

-- A new Cleared run hides a leftover level-up line; a later win must earn it again.
assert(not UIState.levelUpBannerVisible(true, 1, 2, true))
assert(UIState.levelUpBannerVisible(false, 1, 2, false))
assert(not UIState.levelUpBannerVisible(false, 2, 2, false))
assert(UIState.levelUpBannerVisible(false, 2, 2, true))
assert(UIState.clearedRewardBaseline(paidFull, combatFull) == combatFull)
assert(UIState.clearedRewardBaseline(combatFull, nil) == combatFull)
assert(UIState.clearedRewardBaseline(paidFull, paidFull) == paidFull)
assert(UIState.clearedRewardBaseline(nil, combatFull) == nil)

-- Theme helpers stay engine-free for CLI tests and keep player-facing copy.
assert(Theme.fillRatio(50, 100) == 0.5)
assert(Theme.fillRatio(0, 100) == 0)
assert(Theme.fillRatio(120, 100) == 1)
assert(Theme.fillRatio(10, 0) == 0)
assert(Theme.cooldownSweep(0.5, 1.0) == 0.5)
assert(Theme.cooldownSweep(2, 1) == 1)
assert(Theme.cooldownSweep(1, 0) == 0)
assert(Theme.countUpValue(0, 40, 0.4, 0.8) == 20)
assert(Theme.countUpValue(0, 40, 1, 0.8) == 40)
assert(Theme.vitalsTopOffset() >= 8)
assert(Theme.vitalsTopOffset(390) >= 8)
assert(Theme.floorLabel(1) == "Floor 1")
assert(Theme.floorLabel(nil) == Theme.copy.sanctuary)
assert(Theme.floorChipText(1) == "Floor 1")
assert(Theme.vitalReadout(78, 100) == "78 / 100")

-- Slice0UI and the tutorial use inset coordinates. Cutscenes hide the HUD and
-- draw in full-screen coordinates. Model a 200x44 Roblox menu/chat strip there.
local Overlay = require("../src/client/UI/CutsceneOverlay")
for _, screen in {{320,568}, {568,320}, {430,932}, {932,430}, {768,1024}, {1024,768}, {1366,768}} do
    local width, height = screen[1], screen[2]
    local scene = Overlay.layout(width, height, 0, 0)
    local items: { [string]: Theme.LayoutRect } = {
        roblox = { x = 0, y = 0, w = 200, h = 44 },
        title = scene.title, subtitle = scene.subtitle, skip = scene.skip,
    }
    for name, rect in items do
        assert(Theme.rectInside(rect, width, height), name)
        for other, box in items do
            assert(name >= other or not Theme.rectsOverlap(rect, box), `{width}x{height} {name}/{other}`)
        end
    end
    local hud = Theme.hudLayout(width, height)
    assert(not Theme.rectsOverlap(hud.floor, hud.reject), `{width}x{height} floor/message`)
end

local function assertLayoutFits(width: number, height: number)
    local layout = Theme.hudLayout(width, height)
    for _, name in ipairs({
        "progress",
        "floor",
        "vitals",
        "enemies",
        "sanctuary",
        "shop",
        "actions",
        "menu",
        "result",
    }) do
        local rect = layout[name]
        assert(rect ~= nil, name .. " missing")
        assert(Theme.rectInside(rect, width, height), name .. " leaves the viewport")
    end
    assert(layout.progress.x > width * 0.5, "Coin and level cluster stays on the top-right")
    assert(layout.vitals.y > height * 0.7, "HP and mana sit on the bottom band")
    assert(layout.actions.y > height * 0.7, "Ability slots sit on the bottom band")
    assert(layout.menu.x > width * 0.5, "Menu chip stays on the bottom-right")
    assert(not Theme.rectsOverlap(layout.sanctuary, layout.vitals), "Sanctuary overlaps vitals")
    assert(not Theme.rectsOverlap(layout.actions, layout.vitals), "Actions overlap vitals")
    assert(not Theme.rectsOverlap(layout.actions, layout.menu), "Actions overlap the menu chip")
    assert(not Theme.rectsOverlap(layout.progress, layout.floor), "Progress overlaps the floor label")
    -- In a boss fight the floor's name, the boss and a short message stand under each other.
    local rows = Theme.bossRows(width, height)
    local place = ` at {width} x {height}`
    assert(not Theme.rectsOverlap(rows.boss, layout.floor), "The boss bar covers the floor label" .. place)
    assert(not Theme.rectsOverlap(rows.message, rows.boss), "A message covers the boss bar" .. place)
    assert(not Theme.rectsOverlap(rows.poise, rows.boss) and not Theme.rectsOverlap(rows.poise, rows.message), "The break bar has no room" .. place)
    assert(not Theme.rectsOverlap(rows.message, layout.floor), "A message covers the floor label" .. place)
    assert(not Theme.rectsOverlap(rows.message, layout.vitals), "A message covers the health bar" .. place)
    assert(not Theme.rectsOverlap(rows.message, layout.actions), "A message covers the buttons" .. place)
    assert(not Theme.rectsOverlap(rows.message, layout.progress), "A message covers the Gold" .. place)
    assert(layout.actions.h >= 40, "Ability slots stay touch-sized")
    assert(not Theme.rectsOverlap(layout.result, layout.vitals), "Result overlaps vitals")
    assert(layout.result.h >= Theme.resultPanelMinHeight(), "Result panel is shorter than countdown and Skip")
    local resultMaxW, resultMaxH = Theme.resultPanelMaxSize()
    local resultW = math.min(layout.result.w, resultMaxW)
    local resultH = math.min(layout.result.h, resultMaxH)
    assert(Theme.resultChromeFits(resultW, resultH), "Countdown or Skip leaves the Result panel")
    assert(layout.sanctuary.h >= 180, "Sanctuary is too short for the close header")
    assert(Theme.hudKeepsPlayfieldClear(width, height), "Combat HUD enters the middle 70%")
    local _, cardBand = Theme.sanctuaryCardBand(layout.sanctuary.h)
    assert(cardBand >= 64, "Power cards stay cramped on a short Sanctuary")
end

assertLayoutFits(1920, 1080)
assertLayoutFits(1280, 720)
assertLayoutFits(1024, 768)
assertLayoutFits(960, 540)
assertLayoutFits(800, 450)
assertLayoutFits(844, 390)
assertLayoutFits(667, 375)
assertLayoutFits(390, 844)
local skipWidth, skipHeight = Theme.skipMinSize()
assert(skipWidth >= 48 and skipHeight >= 48)
assert(Theme.copy.chooseFlame == "Choose Flame")
assert(Theme.copy.play == "Play")
assert(Theme.copy.sanctuary == "Sanctuary")
assert(Theme.isDeveloperFacingCopy("Snapshot ready"))
assert(Theme.isDeveloperFacingCopy("Waiting for snapshot"))
assert(Theme.isDeveloperFacingCopy("READY"))
assert(Theme.isDeveloperFacingCopy("No active tell"))
assert(Theme.isDeveloperFacingCopy("Enter tower  |  StartRun Solo"))
assert(not Theme.isDeveloperFacingCopy(Theme.copy.chooseFlame))
assert(not Theme.hasRobloxVisuals())
assert(Theme.getTweenService() == nil)
assert(Theme.keybinds.Basic == "LMB")
assert(Theme.controllerKeybinds.Basic == "R2")
assert(Theme.actionNames.Skill1 == "Sweep")
assert(Theme.tellCue("StalkerRecover", false) == "[PUNISH WINDOW]")
assert(Theme.tellCue("StalkerRecover", true) == "[PUNISH]")
assert(Theme.tellCue("StalkerSwipe", true) == "[!]")
assert(Theme.inputKind("Gamepad1") == "gamepad")
assert(Theme.inputKind("Touch") == "touch")
assert(Theme.inputKind("Keyboard") == "keyboard")
assert(Theme.keybindLabel("Dodge", "keyboard") == "Shift")
assert(Theme.keybindLabel("Dodge", "gamepad") == "B")
assert(Theme.keybindLabel("Dodge", "touch") == "")
assert(Theme.needsEnemyFallback(2, 2) == false)
assert(Theme.needsEnemyFallback(2, 1) == true)
assert(Theme.enemyDisplayName("HollowStalker") == "Hollow Stalker")
assert(Theme.enemyDisplayName("AshCantor") == "Ash Cantor" and Theme.enemyDisplayName("VaultWarden") == "Vault Warden")
assert(Theme.enemyDisplayName("HollowSentinel") == "Hollow Sentinel" and Theme.enemyDisplayName("") == "Foe")
assert(Theme.fallbackEnemyLabel("HollowStalker", 2, "30", "60") == "Hollow Stalker 2  30/60")
assert(Theme.needsEnemyFallback(0, 0) == false)
assert(Theme.actionIconKinds.Basic == "sword")
assert(Theme.actionIconKinds.Dodge == "dash")
assert(Theme.actionIconKinds.Parry == "ring")
assert(Theme.actionIconKinds.Block == "shield")
assert(Theme.actionIconKinds.Skill1 == "cross")
assert(Theme.shopTabsTop(260) >= 64)
assert(Theme.shopTabsTop(460) >= 64)
assert(Theme.shopBodyTop(260) > Theme.shopTabsTop(260))

-- Click and panel motion helpers stay engine-free and keep rest/press scales readable.
assert(Theme.clickPressScale() < Theme.clickRestScale())
assert(Theme.clickHoverScale() > Theme.clickRestScale())
assert(Theme.clickBounceScale() > Theme.clickRestScale())
assert(Theme.panelOpenFromScale() < Theme.panelRestScale())
assert(Theme.panelCloseToScale() == 0)
assert(Theme.panelOpenDuration() > 0 and Theme.panelOpenDuration() <= 0.25)
assert(Theme.panelCloseDuration() > 0 and Theme.panelCloseDuration() <= 0.25)
local closeMinW, closeMinH = Theme.closeButtonMinSize()
assert(closeMinW >= 48 and closeMinH >= 48)

-- Rapid open/close must ignore stale completions so a panel never sticks hidden or half-scaled.
local function checkVisiblePhase(panel: Theme.PanelMotionState, phase: Theme.PanelMotionPhase, message: string?)
    assert(panel.visible and panel.phase == phase, message or phase)
end
local motion = Theme.createPanelMotion(false)
assert(Theme.panelMotionIsHidden(motion))
motion = Theme.requestPanelOpen(motion)
local firstOpen = motion.generation
checkVisiblePhase(motion, "opening")
motion = Theme.requestPanelClose(motion)
local firstClose = motion.generation
assert(firstClose ~= firstOpen)
checkVisiblePhase(motion, "closing")
motion = Theme.completePanelMotion(motion, firstOpen, "opening")
checkVisiblePhase(motion, "closing", "stale open must not settle during close")
motion = Theme.requestPanelOpen(motion)
local secondOpen = motion.generation
checkVisiblePhase(motion, "opening")
motion = Theme.completePanelMotion(motion, firstClose, "closing")
checkVisiblePhase(motion, "opening", "stale close must not hide a reopened panel")
assert(motion.scale == Theme.panelOpenFromScale())
motion = Theme.completePanelMotion(motion, secondOpen, "opening")
assert(motion.visible and motion.phase == "open" and motion.scale == Theme.panelRestScale())
assert(Theme.panelMotionIsSettledVisible(motion))
motion = Theme.requestPanelClose(motion)
local lastClose = motion.generation
motion = Theme.completePanelMotion(motion, lastClose, "closing")
assert(Theme.panelMotionIsHidden(motion))
assert(motion.scale == Theme.panelRestScale(), "closed panels reset scale for the next open")

-- Immediate hide must cancel an in-flight open so a later close cannot flash the panel back.
motion = Theme.requestPanelOpen(Theme.createPanelMotion(false))
local interruptedOpen = motion.generation
motion = Theme.forcePanelHidden(motion)
assert(Theme.panelMotionIsHidden(motion))
motion = Theme.completePanelMotion(motion, interruptedOpen, "opening")
assert(Theme.panelMotionIsHidden(motion), "stale open must not revive an immediately hidden panel")
assert(not Theme.closeButtonOverlapsStats(Theme.sanctuaryStatsTop(), Theme.sanctuaryStatsHeight()))
assert(Theme.closeButtonOverlapsStats(43, 21), "legacy Gold row still overlaps the close header")
assert(Theme.sanctuaryHeaderReserve() >= 56)
assert(Theme.reducedMotionEnabled() == false)

-- Headless close/open helpers must not throw when TweenService and Instances are missing.
Theme.playPanelOpen(nil :: any)
Theme.playPanelClose(nil :: any)
Theme.hidePanelNow(nil :: any)
Theme.cancelTween(nil)
assert(Theme.getTweenService() == nil)

-- Defeat screen: starts from nothing, shows the title, and is dark before the new body arrives.
local function defeatLook(age: number, reduced: boolean?): any
    return Theme.defeatLook(age, reduced == true)
end
do
    local start = defeatLook(0)
    assert(start.shade == 0 and start.title == 0 and start.rule == 0 and start.close == 0, "nothing at the first moment")
    for step = 0, 40 do
        local age = step / 40 * TowerTuning.defeatDelay
        local look = defeatLook(age)
        for _, name in ipairs({"shade", "title", "rule", "close"}) do
            local value = (look :: any)[name]
            assert(value >= 0 and value <= 1, name .. " leaves 0 to 1")
        end
        -- The body has to stay in view while it falls and lies still.
        assert(age > 1.5 or look.close == 0, "closes too early at " .. age)
        assert(age < 1.1 or look.title == 1, "title late at " .. age)
        -- The slash and the slow motion of the hit come first.
        assert(age > 0.6 or look.title == 0, "words over the slash at " .. age)
        assert(age > 0.3 or look.shade == 0, "darkens the slash at " .. age)
    end
    assert(defeatLook(TowerTuning.defeatDelay).close == 1, "dark when the new body arrives")
    assert(defeatLook(0.75).titleScale > 1 and math.abs(defeatLook(1.5).titleScale - 1) < 0.01, "the title settles")
    assert(defeatLook(0.6).ash == true)
end

-- Reduced motion keeps the fades and drops everything that moves.
for step = 0, 40 do
    local look = defeatLook(step / 20, true)
    assert(look.titleScale == 1 and look.ash == false, "moves with reduced motion")
    assert(look.title == 0 or look.rule == 1, "the line does not grow")
end
assert(defeatLook(1.1, true).title == 1 and defeatLook(2, true).close == 1)

-- The way out starts dark and ends clear.
assert(Theme.defeatLift(0) == 1 and Theme.defeatLift(10) == 0)
assert(Theme.defeatLift(0.1) > Theme.defeatLift(0.2))

-- The middle of the screen belongs to the body, on phones and on desktops.
for _, size in ipairs({{375, 667}, {667, 375}, {812, 375}, {1009, 418}, {1280, 720}, {1920, 1080}, {3440, 1440}}) do
    local width, height = size[1], size[2]
    local layout = Theme.defeatLayout(width, height)
    for _, name in ipairs({"title", "rule", "note"}) do
        local rect = layout[name]
        assert(Theme.rectInside(rect, width, height), name .. " outside at " .. width)
        assert(rect.y + rect.h <= height * 0.4 or rect.y >= height * 0.8, name .. " covers the body at " .. width)
    end
    assert(not Theme.rectsOverlap(layout.title, layout.rule), "the line crosses the title at " .. width)
    -- About 0.72 of the height per capital letter in this font.
    assert(layout.title.h * 0.8 * 0.72 * #Theme.copy.fallen <= layout.title.w, "the title does not fit at " .. width)
end

-- Dark and purple, and still easy to read.
local function brightness(rgb: any): number
    local function channel(value: number): number
        local c = value / 255
        return if c <= 0.04045 then c / 12.92 else ((c + 0.055) / 1.055) ^ 2.4
    end
    return 0.2126 * channel(rgb[1]) + 0.7152 * channel(rgb[2]) + 0.0722 * channel(rgb[3])
end
do
    local void, violet, lilac = Theme.paletteRgb.void, Theme.paletteRgb.violet, Theme.paletteRgb.lilac
    assert(brightness(void) < 0.01, "the shade is not dark")
    for _, rgb in ipairs({void, violet, lilac}) do
        assert(rgb[3] > rgb[1] and rgb[1] > rgb[2], "not purple")
    end
    for _, rgb in ipairs({violet, lilac}) do
        assert((brightness(rgb) + 0.05) / (brightness(void) + 0.05) >= 4.5, "hard to read")
    end
end

-- Shop mockup stays deterministic, priced in Gold, and non-monetized.
assert(Shop.isKnownTab("PowerChests"))
assert(Shop.isKnownTab("Cosmetics"))
assert(Shop.isKnownTab("Inventory"))
assert(Shop.isKnownTab("BuyCoins"))
assert(not Shop.isKnownTab("Robux"))
local chests = Shop.offersForTab("PowerChests")
assert(#chests >= 2)
assert(chests[1].selectable == false)
assert(#chests[1].contents >= 1)
assert(chests[2].selectable == true)
local cosmetics = Shop.offersForTab("Cosmetics")
assert(#cosmetics >= 2)
assert(cosmetics[1].cosmetic == true)
assert(Shop.formatPrice(40) == "40 Gold")
assert(string.find(Shop.contentsLine(chests[2]), "Choose one:", 1, true) ~= nil)
assert(string.find(Shop.buyCoinsCopy().body, "Concept mockup", 1, true) ~= nil)
assert(Shop.buyCoinsCopy().action == "Unavailable")
assert(string.find(Shop.previewOnlyCopy(), "not open yet", 1, true) ~= nil)
assert(Shop.canOpenDuringCombat() == false)
assert(table.isfrozen(chests[1]))
assert(table.isfrozen(chests[1].contents))
assert(table.isfrozen(Shop.tabs))
assert(table.isfrozen(Shop.tabs[1]))
assert(Shop.tabs[1].id == "PowerChests")
local frozenOk = pcall(function()
    chests[1].priceGold = 1
end)
assert(not frozenOk, "shop offers must stay frozen")

-- Floor-cleared cinematic helpers stay engine-free and keep Skip inside the Result container.
assert(Theme.victoryTitle(1) == "FLOOR CLEARED")
assert(Theme.victoryLayoutFits(1280, 720))
assert(Theme.victoryLayoutFits(844, 390))
assert(Theme.victoryLook(0, false).title == 0)
assert(Theme.victoryLook(1, true).titleScale == 1)
assert(Theme.victoryLift(0) == 1)

assert(Theme.paletteRgb.void[1] == 12 and Theme.paletteRgb.violet[2] == 112)
assert(Theme.paletteRgb.lilac[3] == 248)
assert(Theme.paletteRgb.xp[1] > 180 and Theme.paletteRgb.xp[2] > 180)
assert(Theme.paletteRgb.pearl[1] > 220)
-- One small corner on everything.
assert(Theme.panelCornerRadius() == 4)
assert(Theme.buttonCornerRadius() == 3)
assert(Theme.tabCornerRadius() == 3)

-- A win without a time of return clears its own screen, so the gate behind it can be seen.
assert(not UIState.victoryScreenLapsed(nil, 0))
assert(not UIState.victoryScreenLapsed(nil, 4.2))
assert(UIState.victoryScreenLapsed(nil, 4.5))
assert(not UIState.victoryScreenLapsed(105, 60), "a counted return keeps its screen")
assert(Theme.copy.gateOpen == "The way up is open")

-- Names above enemies and on the boss bar.
assert(Theme.enemyDisplayName("HollowSentinel") == "Hollow Sentinel")
assert(Theme.enemyDisplayName("Uncrowned") == "The Uncrowned", "Joshua's final name")

-- A message with one broken part is never drawn: a screen that stops halfway shows nothing at all.
local NAN, HUGE = 0 / 0, math.huge
local BROKEN: { [string]: { any } } = {
    number = { "missing", "12", true, {}, NAN, HUGE, -HUGE },
    string = { "missing", 12, true, {} },
    boolean = { "missing", 1, "true", {} },
    table = { "missing", 12, "list", true },
}
local function breakEach(name: string, accepts: (any) -> boolean, whole: () -> any, optional: { [string]: boolean }?)
    assert(accepts(whole()), `{name}: a whole message is refused`)
    for _, nothing in { 12, "text", true, false } :: { any } do
        assert(not accepts(nothing), `{name}: takes {nothing}`)
    end
    assert(not accepts(nil), `{name}: takes nothing`)
    for field, value in whole() do
        for _, bad in BROKEN[type(value)] do
            local message = whole()
            local isMissing = bad == "missing"
            message[field] = if isMissing then nil else bad
            local isFine = isMissing and optional ~= nil and optional[field] == true
            assert(accepts(message) == isFine, `{name}: {field} = {tostring(bad)}`)
        end
    end
end
local function enemy(): any
    return { enemyId = "run1:1", archetypeId = "HollowStalker", health = 30, maxHealth = 60, isBoss = false }
end
local function boss(): any
    return { name = "HollowSentinel", health = 400, maxHealth = 900 }
end
local function stats(): any
    return {
        version = 1, level = 3, xp = 20, xpToNextLevel = 90, gold = 15, health = 80, maxHealth = 100, mana = 40, maxMana = 100,
        cooldownEndsAt = { Dodge = 12.5 }, activeStatuses = {}, powerId = "Flame",
        isDodging = false, isParrying = false, isBlocking = true, isStunned = false,
    }
end
local function floorRun(): any
    return { version = 1, runId = "run1", floor = 3, phase = "Cleared", enemies = { enemy(), enemy() }, returnsAt = 100, boss = boss() }
end
breakEach("tell", UIState.isTellSnapshot, function()
    return { sourceId = "run1:1", tellId = "StalkerSwipe", duration = 0.55, startedAt = 100 }
end)
breakEach("enemy", UIState.isEnemySnapshot, enemy)
breakEach("state", UIState.isStateSnapshot, stats, { powerId = true })
breakEach("run", UIState.isRunSnapshot, floorRun, { returnsAt = true, boss = true })
breakEach("boss", function(message)
    local run = floorRun()
    -- No boss at all is a floor without one.
    run.boss = if message == nil then false else message
    return UIState.isRunSnapshot(run)
end, boss)
breakEach("second enemy", function(message)
    local run = floorRun()
    run.enemies[2] = if message == nil then false else message
    return UIState.isRunSnapshot(run)
end, enemy)
breakEach("refusal", UIState.isRejectSnapshot, function() return { reason = "Cooldown" } end)
for _, powerId in { "Flame", "Lightning", "Frost" } do
    local message = stats()
    message.powerId = powerId
    assert(UIState.isStateSnapshot(message), powerId)
end
for _, cooldowns in { { Dodge = "soon" }, { Dodge = NAN }, { 12 } } :: { any } do
    local message = stats()
    message.cooldownEndsAt = cooldowns
    assert(not UIState.isStateSnapshot(message), "a broken cooldown")
end
for phase, mayReturn in { Combat = false, Boss = false, Conquest = false, Cleared = true, Defeat = true } do
    local message = floorRun()
    message.phase = phase
    assert(UIState.isRunSnapshot(message) == mayReturn, `{phase} with a time of return`)
    message.returnsAt = nil
    assert(UIState.isRunSnapshot(message), phase)
end
-- An older message never replaces a newer one, and a broken one does not count as news.
local seen: { [string]: number } = {}
assert(UIState.isCurrent(seen, "state", { version = 1, revision = 4 }))
for _, old in { { version = 1, revision = 3 }, { version = 2, revision = 9 }, { version = 1 }, { version = 1, revision = -1 },
    { version = 1, revision = NAN }, { version = 1, revision = HUGE }, { version = 1, revision = "9" }, "text" } :: { any } do
    assert(not UIState.isCurrent(seen, "state", old), "took an old or broken message")
end
assert(seen.state == 4 and UIState.isCurrent(seen, "run", { version = 1, revision = 0 }), "each kind counts for itself")

-- A payment is told apart from everything else by what changed.
for _, field in { "level", "xp", "gold", "health", "maxHealth", "mana", "maxMana" } do
    local before = state(5, 90, 80, 10, 20)
    local after: any = state(6, 90, 80, 10, 20)
    assert(UIState.isIdenticalHudSnapshot(before, after) and not UIState.isRewardSettlementSnapshot(before, after))
    after[field] += 1
    local isReward = field == "level" or field == "xp" or field == "gold"
    assert(not UIState.isIdenticalHudSnapshot(before, after), field)
    assert(UIState.isRewardSettlementSnapshot(before, after) == isReward, field)
    assert(UIState.clearedRewardBaseline(after, before) == (if isReward then before else after), field)
    after.xp += 1
    assert(UIState.isRewardSettlementSnapshot(before, after) == isReward, `{field} and XP`)
end
assert(not UIState.isIdenticalHudSnapshot(nil, combatFull) and not UIState.isRewardSettlementSnapshot(nil, combatFull))

-- The shop: in the Sanctuary, and in a run only between two floors or waves.
assert(not UIState.mayOpenShop("Lobby", false, false) and UIState.mayOpenShop("Sanctuary", false, false))
assert(UIState.mayOpenShop("Lobby", true, true) and not UIState.mayOpenShop("Sanctuary", true, false))

print("Slice 0 UI checks passed")
