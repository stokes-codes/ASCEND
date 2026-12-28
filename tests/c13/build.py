"""Build a disposable Studio fault-injection place. Never patch the working source tree."""
import argparse
from pathlib import Path
import shutil
import subprocess
import tempfile

parser = argparse.ArgumentParser()
parser.add_argument("--miss-first-request", action="store_true",
                    help="Consume the first join request without replying in the disposable place")
args = parser.parse_args()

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
    shutil.copy(here / "Drive.luau", server / "QADrive.luau")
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
            if player:GetAttribute("QARound") == 1 then
                player:SetAttribute("QADropReturn", true)
            end
            combat.publish(player)
        end,""")
    replace(server / "Network/SnapshotRequestAdapter.luau", "publishRun(player)", """
                local inRun = publishRun(player)
                local missed = player:GetAttribute("QAMissed")
                print("[C13 QA] Replay", player.UserId, missed, inRun)
                if missed and not inRun then
                    player:SetAttribute("QA" .. missed .. "Recovered", true)
                    player:SetAttribute("QAMissed", nil)
                end""")
    if args.miss_first_request:
        # Consume a real cooldown slot. Never ask for recovery on the observer's behalf.
        replace(server / "Network/SnapshotRequestAdapter.luau", "nextAllowed[player] = time + WAIT", """
        nextAllowed[player] = time + WAIT
        print("[C13 QA] Request accepted", player.UserId, workspace:GetServerTimeNow())
        if player:GetAttribute("QAMissed") == "Join" and not player:GetAttribute("QASilent") then
            player:SetAttribute("QASilent", true)
            print("[C13 QA] Silent join request", player.UserId)
            return
        end""")
        replace(place / "src/client/Controllers/Slice0UI.luau", "attempts += 1", """attempts += 1
                        print("[C13 QA] Join sent", attempts, workspace:GetServerTimeNow())""")
        replace(place / "src/client/RecoveryQA.client.luau", "state = value", """
    if not state then print("[C13 QA] State received", value.revision, workspace:GetServerTimeNow()) end
    state = value""")
        replace(place / "src/client/RecoveryQA.client.luau", 'print("[C13 QA] PASS join recovery", player.UserId)', """
assert(player:GetAttribute("QASilent"), "[C13 QA] Silent request not exercised")
print("[C13 QA] PASS join recovery", player.UserId, workspace:GetServerTimeNow())""")
    # Defeat the real spawned enemies server-side. No client damage or reward controls.
    replace(server / "EncounterWiring.luau", "enemies = enemies.service,", "enemies = enemies.service, qa = enemies.enemies,")
    replace(server / "TowerWiring.luau", "deps.RunChanged:FireClient(player, snapshot)", """deps.RunChanged:FireClient(player, snapshot)
                if snapshot.phase == "Combat" and player:GetAttribute("QARun") ~= snapshot.runId then
                    local round = (player:GetAttribute("QARound") or 0) + 1
                    player:SetAttribute("QARound", round)
                    player:SetAttribute("QARun", snapshot.runId)
                    local id = snapshot.encounterId
                    local function active()
                        return player.Parent == Players and lookup(id) == player
                    end
                    task.delay(2, function()
                        if not active() then return end
                        if round == 2 then
                            local enemy = assert(encounters.qa.getTargets(id)[1])
                            assert(combat.service.ApplyIncomingDamage(player, 10000, enemy.id).ok)
                        else
                            local drive = require(script.Parent.QADrive)
                            local count = drive(encounters.qa, id, active, function() task.wait() end)
                            print("[C13 QA] Enemies defeated", player.UserId, count)
                        end
                    end)
                end""")
    output = "ASCEND-Solo-Retry.rbxlx" if args.miss_first_request else "ASCEND-C13-QA.rbxlx"
    subprocess.run(["rojo", "build", str(place / "default.project.json"), "-o", output], check=True)
