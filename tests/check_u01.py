"""Static U01 client checks that the Luau CLI cannot execute without Roblox."""
import re
from pathlib import Path

root = Path(__file__).resolve().parents[1]
ui = (root / "src/client/Controllers/Slice0UI.luau").read_text()
entry = (root / "src/client/UI/SanctuaryView.luau").read_text()
state = (root / "src/client/UI/Slice0UIState.luau").read_text()
theme = (root / "src/client/UI/Slice0UITheme.luau").read_text()
shop = (root / "src/client/UI/Slice0Shop.luau").read_text()
cutscene = (root / "src/client/UI/CutsceneOverlay.luau").read_text()
bootstrap = (root / "src/client/Bootstrap.client.luau").read_text()

assert 'skipButton.Size = UDim2.new(0, 108, 0, 52)' in ui, "Skip target is not at least 48px tall"
assert "skipConstraint.MinSize = Vector2.new(48, 48)" in ui, "Skip minimum size is missing"
assert "findCanonicalNetworkRemote" in ui, "Canonical Network remote lookup is missing"
assert "network:FindFirstChild(name)" in ui, "Canonical remotes are not read from ASCEND.Network"
assert 'skipReturnRemote = findAscendRemote("SkipReturn")' not in ui, "SkipReturn still uses the root fallback"
assert 'parent.Name == "SkipReturn"' in ui and "skipReturnRemote = parent" in ui
assert "UIState.isSkipRequestRejected(snapshot)" in ui
assert "skipPendingRunId = nil" in ui
assert "isRewardSettlementSnapshot" in state
assert "isIdenticalHudSnapshot" in state
assert 'return "ASCEND.Network.SkipReturn"' in state
assert 'return "ASCEND.Network.RequestSnapshot"' in state
assert 'findCanonicalNetworkRemote("RequestSnapshot")' in ui
assert 'findCanonicalNetworkRemote("SkipReturn")' in ui
assert 'parent.Name == "RequestSnapshot"' in ui and "requestSnapshotRemote = parent" in ui
assert "UIState.canSendSnapshotRequest" in ui
assert "UIState.victoryRecoveryReturned" in ui
assert "UIState.isVictoryRecoveryState" in ui
assert "finishVictoryReturn" in ui
assert "Choose a starter power first" in state
assert "SanctuaryLayout.action" in ui

# G01 owns combat keys in CombatController. Polish must keep the button bridge.
assert "function Slice0UI.new(combat: CombatInput?, gear: GearShop?, offerTeam: ((visible: boolean) -> ())?)" in ui
assert "local function sendAction(actionId: string, released: boolean?)" in ui
assert "local function beginBlock()" in ui
assert "local function endBlock()" in ui
assert "controls.press(actionId)" in ui
assert "controls.release(actionId)" in ui
assert "onPressRefused" in ui
# The Sanctuary owns Enter only. Combat bindings remain in CombatController.
assert ui.count("UserInputService.InputBegan:Connect") == 1
keyboard = ui.split("UserInputService.InputBegan:Connect", 1)[1].split("end)", 1)[0]
assert "processed or UserInputService:GetFocusedTextBox()" in keyboard
assert re.findall(r"Enum.KeyCode\.(\w+)", keyboard) == ["Return", "KeypadEnter"]
assert "gui.Enabled and sanctuary.Visible" in ui
assert "activateEntry(" in keyboard and "sendAction(" not in keyboard
assert "beginBlock()" in ui
assert "endBlock()" in ui
assert "levelUpLabel.Visible = false" in ui
assert "levelUpBannerVisible" in ui
assert "levelUpBannerVisible" in state

# Developer-facing HUD copy is gone from the live controller.
for banned in (
    "Enter tower  |  StartRun Solo",
    "Snapshot ready",
    "Waiting for snapshot",
    '"READY"',
    "No active tell",
):
    assert banned not in ui, f"Developer-facing copy remains: {banned}"

assert "HealthBar" in ui and "ManaBar" in ui and "XPBar" in ui
assert "Theme.hudLayout" in ui
assert "UDim2.fromScale" in ui
assert "applyHudLayout" in ui
assert "gui.AbsoluteSize" in ui
assert 'run.phase == "Boss"' in ui
assert "progressLabel" in ui
assert "Emblem" in entry
assert "StarterBadge" in entry
assert 'button.BackgroundColor3 = ink("ember")' in entry
assert 'flame.Visible = not bound' in entry
assert 'gate.NextSelectionUp = close' in entry
assert 'close.NextSelectionDown = gate' in entry
assert 'label("LockedBadge"' in entry
assert "void" in theme and "violetDeep" in theme and "lilac" in theme
assert "pearl" in theme and "edge" in theme and "mist" in theme
assert 'xp = table.freeze({ 214, 216, 220 })' in theme
assert "function Theme.styleMistPanel" in theme
assert "function Theme.styleGlassPill" in theme
assert "function Theme.vitalReadout" in theme
assert 'name .. "Tag"' in ui
assert '"HP"' in ui and '"MP"' in ui
assert "KeybindPill" in ui
assert "Theme.paintActionIcon" in ui
assert "function Theme.paintActionIcon" in theme
assert 'Parry = "ring"' in theme
assert 'Block = "shield"' in theme
assert 'kind == "ring"' in theme
assert "function Theme.rememberActionIconFadeTargets" in theme
assert "Theme.rememberActionIconFadeTargets(icon)" in theme
assert "icon:GetDescendants()" not in theme.split("function Theme.setActionIconFade", 1)[1].split("function Theme.shopTabsTop", 1)[0]
assert 'Theme.applyStroke(track, "silverDeep", 1)' not in ui
assert "trackStroke.Color = silver" in ui
assert "function UIState.shouldRequestInitialSnapshot" in state
assert "function UIState.shouldKeepInitialSnapshotRetry" in state
assert "UIState.shouldRequestInitialSnapshot" in ui
assert "UIState.shouldKeepInitialSnapshotRetry" in ui
assert "task.delay(3, function()" not in ui
assert 'snapshotRemote:FireServer({ version = 1 })' in ui
assert "function Theme.resultChromeLayout" in theme
assert "function Theme.resultChromeFits" in theme
assert "Theme.resultChromeLayout" in ui
assert "resultConstraint.MinSize" in ui
assert "function Theme.shopTabsTop" in theme
assert "Theme.shopTabsTop(layout.shop.h)" in ui
assert "function Theme.playTabSwap" in theme
assert "function Theme.styleTab" in theme
assert 'Theme.styleButton(shopAction, "violet")' in ui
assert 'Theme.styleButton(shopAction, "ember")' not in ui
assert "BillboardGui" in ui
assert "ASCENDEnemyBar" in ui
assert "enemyPanel.AutomaticSize" in ui
assert 'Name = "EnemyFallback"' not in ui
assert "tellLabel" not in ui
assert "Theme.tellCue" in theme
assert "enemyDisplayName" in theme
assert "flame.Activated:Connect" in ui
assert "refreshEnemyFallback" in ui
assert "Theme.foeTitle" in ui
assert "actions.BackgroundTransparency = 1" in ui
assert "actionsConstraint.MaxSize = Vector2.new(340, 64)" in ui
assert "flags.Visible = false" in ui
assert "paintStun(state.isStunned)" in ui
assert "enemyPanel.Visible = inCombat and bossLabel.Visible" in ui
assert 'parent.Name == "CombatTell"' not in ui
assert "runPanel.Visible = false" in ui
assert "CooldownRadial" in ui
assert 'shopPlus.Name = "ShopPlus"' in ui
assert 'shopPanel.Name = "Shop"' not in ui
assert 'createPanel(gui, "Shop"' in ui
assert "PowerChests" in shop
assert "BuyCoins" in shop
assert "MarketplaceService" not in ui
assert "MarketplaceService" not in shop
assert "ProcessReceipt" not in ui
assert "ProcessReceipt" not in shop
assert "reject.Visible = true" not in ui
assert "selectShopOffer" in ui
assert "restyleShopCards" in ui
assert "shopOfferCards[offer.id] = card" in ui
# Joshua, 2026-12-30: the shop is open between floors too, and nowhere else in a run.
assert "if shopOpen or (latestRun ~= nil and not between) then" in ui
assert "UIState.betweenFloors(run.phase, run.returnsAt)" in ui
assert "function Shop.canOpenDuringCombat" in shop
assert "shopPlus.Visible = inSanctuary" in ui
assert "table.freeze(OFFERS)" in shop
assert "Nothing is random." in shop
assert "The shop is not open yet." in shop
assert "MouseButton1Down:Connect" not in theme
assert "MouseButton1Up:Connect" not in theme
assert "GuiService.SelectedObject = if powerChosen then gate else flame" in ui
assert "layout.menu" in ui
assert "entry.resize(layout.sanctuary.w, layout.sanctuary.h)" in ui
assert "FLOOR" in theme
assert "LastInputTypeChanged" in ui
assert "Theme.keybindLabel" in ui
assert "CooldownSweep" in ui
assert "Keybind" in ui
assert 'Theme.copy.enterTower' in entry
assert 'Theme.copy.chooseFlame' in ui
assert "SanctuaryView.new(gui)" in ui
assert "gate.Visible = powerChosen" in ui
assert "clearedRewardBaseline" in ui
assert "clearedRewardBaseline" in state
assert "enteringResult" in ui
assert "LockedBadge" in entry
assert "RewardXP" in ui and "RewardGold" in ui
assert "LevelUp" in ui
assert "require(script.Parent.Parent.UI.Slice0UITheme)" in ui

assert "function Theme.fillRatio" in theme
assert "function Theme.cooldownSweep" in theme
assert "function Theme.hasRobloxVisuals" in theme
assert "function Theme.getTweenService" in theme
assert "vitalsTopOffset" in theme
assert "function Theme.hudLayout" in theme
assert "function Theme.rectsOverlap" in theme
assert "function Theme.rectInside" in theme
assert "Choose Flame" in theme
assert "Enter the tower" in theme

# Click, open, and shrink-close motion stay on the client UI helpers.
assert "function Theme.bindClickMotion" in theme
assert "function Theme.playPanelOpen" in theme
assert "function Theme.playPanelClose" in theme
assert "function Theme.hidePanelNow" in theme
assert "function Theme.forcePanelHidden" in theme
assert "function Theme.cancelTween" in theme
assert "Theme.hidePanelNow(reject)" in ui
assert "function Theme.closeButtonOverlapsStats" in theme
assert "function Theme.hudKeepsPlayfieldClear" in theme
assert "function Theme.sanctuaryCardBand" in theme
assert "require(script.Parent.Parent.UI.Slice0Shop)" in ui
assert "function Theme.reducedMotionEnabled" in theme
assert "function Theme.requestPanelOpen" in theme
assert "function Theme.requestPanelClose" in theme
assert "function Theme.completePanelMotion" in theme
assert "Theme.panelCloseToScale()" in theme
assert "Theme.bindClickMotion(button)" in ui
assert "Theme.playPanelOpen(sanctuary)" in ui
assert "Theme.playPanelClose(sanctuary)" in ui
assert "Theme.playPanelClose(resultPanel)" in ui
assert 'close.Name = "Close"' in entry
assert 'close.Text = "×"' in entry
assert "Enum.KeyCode.KeypadEnter" in ui
assert 'sanctuaryReopen.Name = "SanctuaryReopen"' in ui
assert "skipButton.Visible = hasReturnDeadline" in ui

# Passive cutscene overlay: bottom-right red Skip, no boot auto-play.
assert "--!strict" in cutscene
assert "function CutsceneOverlay.new" in cutscene or "CutsceneOverlay.new = new" in cutscene
assert "CutsceneOverlay.mount = new" in cutscene
assert 'skip.Name = "Skip"' in cutscene
assert "skip.AnchorPoint = Vector2.new(1, 1)" in cutscene
assert "UDim2.new(1, -layout.pad, 1, -layout.pad)" in cutscene
assert 'paint("crimson")' in cutscene
assert 'Theme.applyVerticalGradient(skip, "crimson", "crimsonDeep")' in cutscene
# Keep the caption out of the button gradient and center both parts as one label.
assert 'skip.Text = ""' in cutscene
assert "caption.Text = CutsceneOverlay.copy.skip" in cutscene
assert 'caption.TextColor3 = paint("ivory")' in cutscene
assert "caption.Parent = skip" in cutscene
assert "caption.Size = UDim2.fromScale(1, 1)" in cutscene
assert 'Theme.applyStroke(skip, "edge", 1.4)' in cutscene
assert "constraint.MinSize = Vector2.new(48, 48)" in cutscene
assert 'created.Name = "ASCENDCutscene"' in cutscene
assert "created.DisplayOrder = DISPLAY_ORDER" in cutscene
assert "local DISPLAY_ORDER = 40" in cutscene
assert "TopLetterbox" in cutscene and "BottomLetterbox" in cutscene
assert "Theme.reducedMotionEnabled" in cutscene
assert "GuiService" in cutscene
assert 'keyName == "Return"' in cutscene
assert 'keyName == "Space"' not in cutscene
assert 'keyName == "ButtonB"' not in cutscene
assert "pcall(function()" in cutscene
assert "callback()" in cutscene
assert "CutsceneOverlay onSkip failed" in cutscene
assert "PlayerGui could not be resolved" in cutscene
assert "skipConsumed" in cutscene
assert "CutsceneOverlay" not in bootstrap
assert "ASCENDCutscene" not in bootstrap

# Cinematic floor-cleared veil stays client-only and keeps Result / Skip hooks.
victory = (root / "src/client/UI/VictoryScreen.luau").read_text()
assert "--!strict" in victory
assert "function VictoryScreen.new" in victory or "VictoryScreen.new = new" in victory
assert "VictoryScreen.mount = VictoryScreen.new" in victory
assert 'created.Name = "ASCENDVictory"' in victory
assert "created.DisplayOrder = DISPLAY_ORDER" in victory
assert "local DISPLAY_ORDER = 48" in victory
assert "Theme.reducedMotionEnabled" in victory
assert "Theme.victoryLook" in victory
assert "Theme.victoryLayout" in victory
assert "Theme.victoryLift" in victory
assert 'require(script.Parent.Parent.UI.VictoryScreen)' in ui
assert "victoryScreen.show" in ui
assert "hideVictoryCinematic" in ui
assert "showVictoryCinematic" in ui
assert "Theme.victoryLayout" in ui
assert 'createText(resultPanel, "RewardXP"' in ui
assert 'createText(resultPanel, "RewardGold"' in ui
assert 'skipButton.Name = "SkipReturn"' in ui
assert 'countdownTrack.Name = "VictoryCountdown"' in ui
assert "DefeatScreen" not in victory
print("U01 source checks passed")
