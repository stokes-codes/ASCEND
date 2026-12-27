if not game:GetService("RunService"):IsStudio() then return end
local s = script.Parent
game:GetService("Players").CharacterAutoLoads = false
local store = require(s.Data.DataService).new()
local progression = require(s.Progression.ProgressionService).new(store.applyGrant)
local economy = require(s.Economy.EconomyService).new(store.applyGrant)
local session = require(s.SessionWiring).create({
    data = store.service, progression = progression,
    grantEncounterRewards = require(s.Progression.EncounterRewards).new(progression, economy),
})
require(game:GetService("ReplicatedStorage").ASCEND.Lifecycle).boot(session.components)
