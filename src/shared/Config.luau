--!strict
local Config = {
    GameName = "ASCEND: The Forsaken Tower",
    InitialTowerFloors = 100,
    FloorsPerAscension = 50,
    CheckpointInterval = 25,
    PrototypeFloors = 5,
    StarterPowers = table.freeze({"Flame", "Lightning", "Frost"}),
}
return table.freeze(Config)
