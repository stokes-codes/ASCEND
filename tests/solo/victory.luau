--!strict
-- Only run by check_solo.py on checkouts with the #84 module.
local screen = require("../../src/client/UI/VictoryScreen").new(nil)
for floor = 1, 4 do
    screen.show({floor = floor, reducedMotion = true})
    assert(screen.isVisible() and screen.inspect().title == "FLOOR CLEARED")
    screen.hide()
    assert(not screen.isVisible())
end
screen.destroy()
assert(screen.inspect().destroyed)
print("Cinematic victory title and cleanup passed")
