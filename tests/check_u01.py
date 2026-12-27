"""Static U01 client checks that the Luau CLI cannot execute without Roblox."""
from pathlib import Path

root = Path(__file__).resolve().parents[1]
ui = (root / "src/client/Controllers/Slice0UI.luau").read_text()
state = (root / "src/client/UI/Slice0UIState.luau").read_text()

assert 'skipButton.Size = UDim2.new(0, 92, 0, 48)' in ui, "Skip target is not 48px tall"
assert "skipConstraint.MinSize = Vector2.new(48, 48)" in ui, "Skip minimum size is missing"
assert "findCanonicalNetworkRemote" in ui, "Canonical Network remote lookup is missing"
assert "network:FindFirstChild(name)" in ui, "Canonical remotes are not read from ASCEND.Network"
assert 'skipReturnRemote = findAscendRemote("SkipReturn")' not in ui, "SkipReturn still uses the root fallback"
assert 'if fromNetwork and parent.Name == "SkipReturn" then skipReturnRemote = parent end' in ui
assert "UIState.isSkipRequestRejected(snapshot)" in ui
assert "skipPendingRunId = nil" in ui
assert "isRewardSettlementSnapshot" in state
assert "isIdenticalHudSnapshot" in state
assert 'return "ASCEND.Network.SkipReturn"' in state
assert 'return "ASCEND.Network.RequestSnapshot"' in state
assert 'findCanonicalNetworkRemote("RequestSnapshot")' in ui
assert 'findCanonicalNetworkRemote("SkipReturn")' in ui
assert 'if fromNetwork and parent.Name == "RequestSnapshot" then requestSnapshotRemote = parent end' in ui
assert "UIState.canSendSnapshotRequest" in ui
assert "UIState.victoryRecoveryReturned" in ui
assert "UIState.isVictoryRecoveryState" in ui
assert "finishVictoryReturn" in ui
assert "Choose a starter power first" in state
assert "chooseFlamePromptVisible" in ui
print("U01 source checks passed")
