--!strict
-- LocalScripts can start before the client DataModel finishes loading. Wait for
-- game.Loaded first so the ten-second module timeouts measure replication, not
-- initial load. Missing dependencies still fail closed after those timeouts.
if not game:IsLoaded() then
    game.Loaded:Wait()
end

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ascend = assert(ReplicatedStorage:WaitForChild("ASCEND", 10), "Missing ReplicatedStorage.ASCEND")

local function waitForModule(name: string)
    local child = ascend:WaitForChild(name, 10)
    assert(child and child:IsA("ModuleScript"), "Missing or invalid ASCEND." .. name)
end

-- Keep replication waits separate so Studio can resolve both require paths.
waitForModule("Config")
waitForModule("Lifecycle")
local Config = require(ReplicatedStorage.ASCEND.Config)
local Lifecycle = require(ReplicatedStorage.ASCEND.Lifecycle)

local clientRoot = script.Parent
local controllers = clientRoot:WaitForChild("Controllers", 10)
assert(controllers and controllers:IsA("Folder"), "Missing ASCEND client Controllers")
local uiStateFolder = clientRoot:WaitForChild("UI", 10)
assert(uiStateFolder and uiStateFolder:IsA("Folder"), "Missing ASCEND client UI")
local uiStateModule = uiStateFolder:WaitForChild("Slice0UIState", 10)
assert(uiStateModule and uiStateModule:IsA("ModuleScript"), "Missing ASCEND client UI.Slice0UIState")
local uiModule = controllers:WaitForChild("Slice0UI", 10)
assert(uiModule and uiModule:IsA("ModuleScript"), "Missing ASCEND client Controllers.Slice0UI")

local combatModule = controllers:WaitForChild("CombatController", 10)
assert(combatModule and combatModule:IsA("ModuleScript"), "Missing ASCEND client Controllers.CombatController")
local audioModule = controllers:WaitForChild("AudioController", 10)
assert(audioModule and audioModule:IsA("ModuleScript"), "Missing ASCEND client Controllers.AudioController")
local cutsceneModule = controllers:WaitForChild("CutsceneController", 10)
assert(cutsceneModule and cutsceneModule:IsA("ModuleScript"), "Missing ASCEND client Controllers.CutsceneController")
local floorModule = controllers:WaitForChild("FloorController", 10)
assert(floorModule and floorModule:IsA("ModuleScript"), "Missing ASCEND client Controllers.FloorController")
local gateModule = controllers:WaitForChild("GateController", 10)
assert(gateModule and gateModule:IsA("ModuleScript"), "Missing ASCEND client Controllers.GateController")
local gearModule = controllers:WaitForChild("GearController", 10)
assert(gearModule and gearModule:IsA("ModuleScript"), "Missing ASCEND client Controllers.GearController")
local tutorialModule = controllers:WaitForChild("TutorialController", 10)
assert(tutorialModule and tutorialModule:IsA("ModuleScript"), "Missing ASCEND client Controllers.TutorialController")
local drillModule = controllers:WaitForChild("DrillController", 10)
assert(drillModule and drillModule:IsA("ModuleScript"), "Missing ASCEND client Controllers.DrillController")
local endingModule = controllers:WaitForChild("EndingController", 10)
assert(endingModule and endingModule:IsA("ModuleScript"), "Missing ASCEND client Controllers.EndingController")
local teamModule = controllers:WaitForChild("TeamController", 10)
assert(teamModule and teamModule:IsA("ModuleScript"), "Missing ASCEND client Controllers.TeamController")

local Slice0UI = require(script.Parent.Controllers.Slice0UI)
local CombatController = require(script.Parent.Controllers.CombatController)
local AudioController = require(script.Parent.Controllers.AudioController)
local CutsceneController = require(script.Parent.Controllers.CutsceneController)
local FloorController = require(script.Parent.Controllers.FloorController)
local GateController = require(script.Parent.Controllers.GateController)
local GearController = require(script.Parent.Controllers.GearController)
local TutorialController = require(script.Parent.Controllers.TutorialController)
local DrillController = require(script.Parent.Controllers.DrillController)
local EndingController = require(script.Parent.Controllers.EndingController)
local TeamController = require(script.Parent.Controllers.TeamController)
local combat = CombatController.new()
local team = TeamController.new()
local gear = GearController.new()
local ui = Slice0UI.new(combat, gear.shop, team)
local audio = AudioController.new()
combat.setOnAction(audio.act)
local cutscene = CutsceneController.new(combat.arise, combat.settle)
local floors = FloorController.new()
local gates = GateController.new(function()
    -- In a team the others can leave while this player still watches a chest open.
    gear.makeWay()
    audio.enterPortal()
end)
local tutorial = TutorialController.new()
local drills = DrillController.new()
local ending = EndingController.new(cutscene.playEnding)

Lifecycle.boot({
    {name = "CombatController", init = combat.init, start = combat.start},
    {name = "Slice0UI", init = ui.init, start = ui.start},
    {name = "GearController", init = gear.init, start = gear.start},
    {name = "AudioController", init = audio.init, start = audio.start},
    {name = "CutsceneController", init = cutscene.init, start = cutscene.start},
    {name = "FloorController", init = floors.init, start = floors.start},
    {name = "GateController", init = gates.init, start = gates.start},
    {name = "TutorialController", init = tutorial.init, start = tutorial.start},
    {name = "DrillController", init = drills.init, start = drills.start},
    {name = "EndingController", init = ending.init, start = ending.start},
    {name = "TeamController", init = team.init, start = team.start},
})
print(("[ASCEND] Client ready: %s"):format(Config.GameName))
