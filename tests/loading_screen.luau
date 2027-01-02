-- Loading screen: when it opens, what it shows on the way, and the tower it draws.
local Look = require("../src/first/LoadingLook")
local Tower = require("../src/first/LoadingTower")

-- It waits for a body, then for the lights of the room.
assert(not Look.isOver({ now = 5, loadedAt = 1, bodyAt = nil }), "opened without a body")
assert(not Look.isOver({ now = 2 + Look.ROOM_SECONDS - 0.1, loadedAt = 1, bodyAt = 2 }), "opened before the lights were in")
assert(Look.isOver({ now = 2 + Look.ROOM_SECONDS, loadedAt = 1, bodyAt = 2 }), "stayed closed")
-- A body that never comes does not lock anybody out. A slow download is not a missing body.
assert(not Look.isOver({ now = 40, loadedAt = nil, bodyAt = nil }), "gave up during the download")
assert(Look.isOver({ now = 30 + Look.BODY_LATEST, loadedAt = 30, bodyAt = nil }), "waited for ever for a body")
assert(Look.isOver({ now = Look.LATEST, loadedAt = nil, bodyAt = nil }), "no last way out")

-- Skip is strictly gated behind loadedAt + bodyAt + assetsReady.
assert(not Look.canSkip({ now = 5, loadedAt = nil, bodyAt = nil, assetsReady = true }), "skip allowed before loaded")
assert(not Look.canSkip({ now = 5, loadedAt = 1, bodyAt = nil, assetsReady = true }), "skip allowed without body")
assert(not Look.canSkip({ now = 5, loadedAt = 1, bodyAt = 2, assetsReady = false }), "skip allowed before assets ready")
assert(not Look.canSkip({ now = 5, loadedAt = 1, bodyAt = 2, assetsReady = nil }), "skip allowed with nil assetsReady")
assert(Look.canSkip({ now = 5, loadedAt = 1, bodyAt = 2, assetsReady = true }), "skip blocked when everything ready")
assert(not Look.isOver({ now = 3, loadedAt = 1, bodyAt = 2, assetsReady = false, skipped = true }), "skipped before assets ready")
assert(not Look.isOver({ now = 3, loadedAt = 1, bodyAt = 2, assetsReady = nil, skipped = true }), "skipped with nil assetsReady")
assert(Look.isOver({ now = 3, loadedAt = 1, bodyAt = 2, assetsReady = true, skipped = true }), "skip ignored once assets ready")

-- The climb never goes back, starts at the gate and ends at the top when the screen opens.
local last = 0
for step = 0, 400 do
    local now = step * 0.05
    local share = Look.share({ now = now, loadedAt = if now >= 3 then 3 else nil, bodyAt = if now >= 5 then 5 else nil })
    assert(share >= last - 1e-9 and share <= 1, `share went from {last} to {share} at {now}`)
    assert(share - last < 0.2, `share jumped by {share - last}`)
    last = share
end
assert(Look.share({ now = 0, loadedAt = nil, bodyAt = nil }) == 0, "starts part way up")
assert(math.abs(Look.share({ now = 5 + Look.ROOM_SECONDS, loadedAt = 3, bodyAt = 5 }) - 1) < 1e-6, "not at the top in the end")
assert(Look.share({ now = 55, loadedAt = nil, bodyAt = nil }) < 0.9, "an endless download looked finished")

-- Fading out.
-- The tower and the words go first, then the night behind them, so the room never shows through the moon.
for _, name in { "picture", "sky" } do
    assert(Look.lift(0)[name] == 1 and Look.lift(Look.LIFT_SECONDS)[name] == 0 and Look.lift(99)[name] == 0, name)
end
local half = Look.lift(Look.LIFT_SECONDS / 2)
assert(half.picture == 0 and half.sky == 1, "the room shows through the picture")
assert(Look.liftDuration(true) == Look.SKIP_LIFT_SECONDS and Look.liftDuration(false) == Look.LIFT_SECONDS, "lift duration")
assert(Look.SKIP_LIFT_SECONDS > 0 and Look.SKIP_LIFT_SECONDS < Look.LIFT_SECONDS, "skip lift duration")
local skippedDone = Look.lift(Look.SKIP_LIFT_SECONDS, Look.SKIP_LIFT_SECONDS)
assert(skippedDone.picture == 0 and skippedDone.sky == 0, "skip lift did not clear")

-- Lines: short, one at a time, no dashes, and somebody has time to read one.
assert(#Look.LINES >= 3)
for _, line in Look.LINES do
    assert(#line <= 60 and not string.find(line, "—", 1, true), line)
end
assert(Look.line(0) == Look.LINES[1] and Look.line(Look.LINE_SECONDS) == Look.LINES[2])
assert(Look.LINE_SECONDS >= 3)
assert(Look.lineFade(Look.LINE_SECONDS / 2) == 1 and Look.lineFade(0) == 0)

-- The words stay on the screen and off the tower, on a phone, a desktop and a narrow window.
for _, size in { { 1920, 1080 }, { 1280, 720 }, { 844, 390 }, { 667, 375 }, { 390, 844 }, { 1024, 768 } } do
    local w, h = size[1], size[2]
    local layout = Look.layout(w, h)
    for _, name in { "title", "subtitle", "line" } do
        local rect = layout[name]
        assert(rect.x >= 16 and rect.y >= 40 and rect.x + rect.w <= w - 16 and rect.y + rect.h <= h - 12, `{name} at {w}x{h}`)
    end
    assert(layout.title.y + layout.title.h <= layout.subtitle.y and layout.subtitle.y + layout.subtitle.h <= layout.line.y, `overlap {w}x{h}`)
    assert(layout.titleSize <= 100 and layout.titleSize >= 44, "title size")
    local skip = layout.skip
    assert(skip.x >= 16 and skip.y >= 40 and skip.x + skip.w <= w - 16 and skip.y + skip.h <= h - 12 and skip.h >= 44, `skip bounds {w}x{h}`)
    for _, name in { "title", "subtitle", "line" } do
        local rect = layout[name]
        local apart = rect.x + rect.w <= skip.x or skip.x + skip.w <= rect.x or rect.y + rect.h <= skip.y or skip.y + skip.h <= rect.y
        assert(apart, `skip overlaps {name} at {w}x{h}`)
    end
    if w > h then
        assert(layout.line.x + layout.line.w <= w * 0.52, `words over the tower at {w}x{h}`)
    end
end

-- The tower: windows light from the gate up, all of them by the end, and it stays cheap to draw.
local pieces = Tower.pieces()
assert(#pieces > 120 and #pieces < 420, `pieces {#pieces}`)
local windows, highest, top = 0, 0, 0
for _, piece in pieces do
    assert(piece.size[1] > 0 and piece.size[2] > 0 and piece.size[3] > 0, "flat piece")
    assert(piece.shape == "Block" or piece.shape == "Corner", piece.shape)
    top = math.max(top, piece.at[2] + piece.size[2] / 2)
    if piece.role == "Window" then
        windows += 1
        highest = math.max(highest, piece.lights or 0)
        assert((piece.lights or -1) > 0 and (piece.lights or 2) < 1, "window without a turn")
    end
end
assert(windows >= 40, `windows {windows}`)
assert(math.abs(top - Tower.HEIGHT) < 1, `height {top}`)
for _, piece in pieces do
    for _, other in pieces do
        if piece.role == "Window" and other.role == "Window" and piece.at[2] > other.at[2] + 12 then
            assert((piece.lights or 0) > (other.lights or 0), "an upper window lit first")
        end
    end
end
assert(Look.glow(0.5, 0.6) == 0 and Look.glow(1, 0.6) == 1, "a window lights when its turn comes")

-- The view climbs, never inside the stone.
local low, high = Look.view(0, false), Look.view(1, false)
assert(high.from[2] > low.from[2] + 20 and high.to[2] > low.to[2] + 20, "no climb")
for step = 0, 20 do
    local view = Look.view(step / 20, false)
    assert(math.sqrt(view.from[1] ^ 2 + view.from[3] ^ 2) > 30, "inside the tower")
end
-- Reduced motion: one still view.
local still, later = Look.view(0, true), Look.view(1, true)
assert(still.from[2] == later.from[2] and still.to[2] == later.to[2], "moved with reduced motion")
print("loading screen passed")
