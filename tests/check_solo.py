"""Run the offline proposal against the UI available in this checkout."""
from pathlib import Path
import subprocess

root = Path(__file__).resolve().parents[1]
ui = (root / "src/client/Controllers/Slice0UI.luau").read_text()
for hook in (
    'createPanel(gui, "Result",',
    'resultLabel.Text = Theme.copy.floorClear',
    'resultPanel.Visible = true',
    'skipButton.Name = "SkipReturn"',
    'run.phase ~= "Cleared" or run.returnsAt == nil',
    'skipReturnRemote:FireServer({ runId = run.runId })',
):
    if hook not in ui:
        raise AssertionError(f"Review Result hook: {hook}")

subprocess.run(["luau", "tests/solo_smoke.luau"], cwd=root, check=True)
victory = root / "src/client/UI/VictoryScreen.luau"
if victory.exists() or "VictoryScreen.new(" in ui:
    if not victory.exists() or "showVictoryCinematic(run.floor)" not in ui:
        raise AssertionError("VictoryScreen and Result integration disagree")
    subprocess.run(["luau", "tests/solo/victory.luau"], cwd=root, check=True)
else:
    print("Base Result hooks passed. Cinematic VictoryScreen unavailable in this checkout.")
