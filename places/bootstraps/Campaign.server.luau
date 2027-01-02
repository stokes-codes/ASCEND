--!strict
-- Campaign Place bootstrap: 100-Floor Tower (preserves endings & return-to-lobby flow).
-- Kept inactive (enabled = false) until Place IDs and Spencer's DataStore adapter are approved.
local PlaceBoot = require(script.Parent.Places.PlaceBoot)
PlaceBoot.bootCampaign({ enabled = false })
