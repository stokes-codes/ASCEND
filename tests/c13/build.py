"""Build a disposable Studio fault-injection place. Never patch the working source tree."""
from pathlib import Path
import shutil
import subprocess
import tempfile

here = Path(__file__).resolve().parent
root = here.parents[1]

def replace(path, old, new):
    source = path.read_text()
    if source.count(old) != 1:
        raise RuntimeError(f"Review changed fixture hook in {path.name}: {old}")
    path.write_text(source.replace(old, new))

with tempfile.TemporaryDirectory() as tmp:
    place = Path(tmp)
    shutil.copytree(root / "src", place / "src")
    shutil.copy(root / "default.project.json", place)
    server = place / "src/server"
    shutil.copy(here / "Server.luau", server / "Bootstrap.server.luau")
    shutil.copy(here / "Client.luau", place / "src/client/RecoveryQA.client.luau")
    # Drop the first state and the immediate return state at the transport boundary.
    replace(server / "CombatWiring.luau", "deps.StateChanged:FireClient(player, message)", """
        if nextRevision == 1 or player:GetAttribute("QADropReturn") then
            local stage = if nextRevision == 1 then "Join" else "Return"
            player:SetAttribute("QADropReturn", nil)
            player:SetAttribute("QAMissed", stage)
            print("[C13 QA] Dropped", stage, player.UserId)
            return true
        end
        deps.StateChanged:FireClient(player, message)""")
    replace(server / "TowerWiring.luau", "onReturned = function(player) combat.publish(player) end,", """
        onReturned = function(player)
            player:SetAttribute("QADropReturn", true)
            combat.publish(player)
        end,""")
    replace(server / "Network/SnapshotRequestAdapter.luau", "publishRun(player)", """
                local inRun = publishRun(player)
                local missed = player:GetAttribute("QAMissed")
                if missed and not inRun then
                    player:SetAttribute("QA" .. missed .. "Recovered", true)
                    player:SetAttribute("QAMissed", nil)
                end""")
    # Defeat the real spawned enemies server-side. No client damage or reward controls.
    replace(server / "EncounterWiring.luau", "enemies = enemies.service,", "enemies = enemies.service, qa = enemies.enemies,")
    replace(server / "TowerWiring.luau", "deps.RunChanged:FireClient(player, snapshot)", """deps.RunChanged:FireClient(player, snapshot)
                if snapshot.phase == "Combat" and not player:GetAttribute("QARun") then
                    player:SetAttribute("QARun", true)
                    task.delay(1, function()
                        for _, enemy in encounters.qa.getTargets(snapshot.encounterId) do
                            encounters.qa.damage(enemy.id, 10000)
                        end
                    end)
                end""")
    subprocess.run(["rojo", "build", str(place / "default.project.json"), "-o", "ASCEND-C13-QA.rbxlx"], check=True)
