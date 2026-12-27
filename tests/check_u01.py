"""Static U01 client checks that the Luau CLI cannot execute without Roblox."""
from pathlib import Path

root = Path(__file__).resolve().parents[1]
ui = (root / "src/client/Controllers/Slice0UI.luau").read_text()
state = (root / "src/client/UI/Slice0UIState.luau").read_text()

assert 'skipButton.Size = UDim2.new(0, 92, 0, 48)' in ui, "Skip target is not 48px tall"
assert "skipConstraint.MinSize = Vector2.new(48, 48)" in ui, "Skip minimum size is missing"
assert "findCanonicalSkipReturn" in ui, "Canonical SkipReturn lookup is missing"
assert 'network:FindFirstChild("SkipReturn")' in ui, "SkipReturn is not read from ASCEND.Network"
assert 'skipReturnRemote = findAscendRemote("SkipReturn")' not in ui, "SkipReturn still uses the root fallback"
assert 'if fromNetwork and parent.Name == "SkipReturn" then skipReturnRemote = parent end' in ui
assert "UIState.isSkipRequestRejected(snapshot)" in ui
assert "skipPendingRunId = nil" in ui
assert "isRewardSettlementSnapshot" in state
assert 'return "ASCEND.Network.SkipReturn"' in state
print("U01 source checks passed")
