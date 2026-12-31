--!strict
-- The one big thing that a room is remembered by: Gemini's model and the blocks that make it solid. Written by
-- tools/kits/rooms/solids.py from the models. The player's screen shows the model (client/Art/RoomDresser).
-- `boxes`: x and z of the middle, width, height, depth, from the foot of the landmark.
export type Landmark = { asset: string, boxes: { { number } } }

local landmarks: { [string]: Landmark } = {
    ColdFurnace = { asset = "landmark_cold_furnace", boxes = {
        { 0, 0, 10, 12, 5 },
        { 0, 0.2, 6, 12, 6.5 },
        { 0, 0, 12, 12, 3 },
    } },
    HangingBell = { asset = "landmark_hanging_bell", boxes = {
        { 0, 0, 6, 12, 6 },
        { 0, 0, 9, 12, 3 },
        { -6.2, 0, 2.5, 12, 2 },
        { 6.2, 0, 2.5, 12, 2 },
        { 0, 0, 3, 12, 7 },
        { 0, 0, 8, 12, 4 },
    } },
    SlagFall = { asset = "landmark_slag_fall", boxes = {
        { 0, 0, 9, 12, 5 },
        { 0, 0.5, 4, 12, 6 },
        { 0, 1.2, 11, 12, 1.5 },
    } },
    FallenCrane = { asset = "landmark_collapsed_crane", boxes = {
        { -5.2, 0, 4.5, 10.5, 5 },
        { 5, 0, 4, 3.2, 5 },
        { -2.2, 0, 1.5, 10.5, 2 },
        { 8.8, 0, 2.5, 10.5, 1 },
    } },
    PrayerWall = { asset = "landmark_prayer_wall", boxes = {
        { 0, 0, 16, 12, 5 },
    } },
    GreatMirror = { asset = "landmark_grand_mirror", boxes = {
        { 0, 0, 7, 12, 4 },
        { -0.2, -0.2, 9.5, 12, 2.5 },
        { 0, 0, 13, 12, 1 },
        { 0.2, 0.2, 9.5, 12, 2.5 },
    } },
    ShardTree = { asset = "ShardTree", boxes = {
        { 0, 0, 4, 12, 5 },
        { 0, 0, 5, 12, 3 },
        { 0, 0, 6, 12, 1 },
    } },
    DrownedOrgan = { asset = "landmark_glass_organ", boxes = {
        { 0, 0, 13, 12, 5 },
    } },
    GlassBridge = { asset = "GlassBridge", boxes = {
        { -8, 0, 3, 12, 4 },
        { 8, 0, 3, 12, 4 },
    } },
    RedWindow = { asset = "RedWindow", boxes = {
        { 0, 0.2, 15, 12, 3.5 },
    } },
    CrimsonFont = { asset = "landmark_crimson_font", boxes = {
        { 0, 0, 5, 12, 4 },
        { 0, 0, 7, 12, 2 },
        { 0, 0, 8, 12, 1 },
        { 0, 0, 6, 12, 3 },
    } },
    FallenRose = { asset = "landmark_fallen_rose", boxes = {
        { 0, 0, 8, 12, 3 },
        { 0, 0, 12, 12, 1 },
        { 0, 0, 3, 12, 4 },
        { 0, 0, 9, 12, 2 },
    } },
    VeiledThrone = { asset = "landmark_veiled_throne", boxes = {
        { 0, 0, 10, 12, 5 },
    } },
    FloatingArch = { asset = "landmark_suspended_arch", boxes = {
        { -6.2, 0, 3.5, 12, 4 },
        { 6.2, 0, 3.5, 12, 4 },
    } },
    SplitStair = { asset = "SplitStair", boxes = {
        { -1.8, 0.2, 10.5, 12, 5.5 },
        { -8, 0.2, 2, 12, 2.5 },
        { -0.5, 0, 8, 12, 6 },
    } },
    HaltedClock = { asset = "HaltedClock", boxes = {
        { 0, 0, 9, 12, 4 },
    } },
    MasonColossus = { asset = "MasonColossus", boxes = {
        { 0.5, 0, 14, 12, 4 },
        { -2, -0.2, 6, 12, 5.5 },
        { 0.5, 0, 15, 12, 3 },
        { -0.2, 0, 8.5, 12, 5 },
    } },
    RiftWell = { asset = "RiftWell", boxes = {
        { 0, 0, 7, 12, 4 },
        { 0, 0, 4, 12, 6 },
        { 0, 0, 8, 12, 3 },
    } },
    FallenViaduct = { asset = "landmark_collapsed_viaduct", boxes = {
        { -4, 0, 4, 11.5, 5 },
        { 3.5, 0, 3, 5.2, 4 },
        { 6.2, 1.2, 1.5, 11.5, 1.5 },
    } },
    MonolithAltar = { asset = "landmark_monolith_altar", boxes = {
        { 0, 0, 8, 12, 3 },
        { 0, 0, 3, 12, 4 },
        { 0, 0, 10, 12, 1 },
        { 0, 0, 9, 12, 2 },
    } },
    PlumblineFrame = { asset = "landmark_plumbline_frame", boxes = {
        { 0, 0, 6, 12, 2 },
        { 0, 0, 11, 12, 1 },
        { 0, 0, 4, 12, 3 },
    } },
    RiftObelisk = { asset = "landmark_rift_obelisk", boxes = {
        { 0, 0, 7, 12, 4 },
    } },
    EmptyThrone = { asset = "landmark_empty_dais", boxes = {
        { 0, 0, 15, 12, 7 },
    } },
    TornBanners = { asset = "TornBanners", boxes = {
        { -7.2, 0, 1.5, 12, 1 },
        { 7.2, 0, 1.5, 12, 1 },
        { -5.2, 0.2, 1.5, 12, 0.5 },
        { -3.2, 0.2, 1.5, 12, 0.5 },
        { -1.2, 0.2, 1.5, 12, 0.5 },
        { 1.2, 0.2, 1.5, 12, 0.5 },
        { 3.2, 0.2, 1.5, 12, 0.5 },
    } },
    RoyalTomb = { asset = "landmark_royal_sarcophagus", boxes = {
        { 0, 0, 17, 11.3, 6 },
    } },
    BrokenCrown = { asset = "landmark_broken_crown", boxes = {
        { 0, 0, 9, 12, 4 },
        { 0, 0, 5, 12, 5 },
        { 0, 0, 11, 12, 2 },
    } },
    LastGate = { asset = "LastGate", boxes = {
        { -7, 0, 4, 12, 4 },
        { 7, 0, 4, 12, 4 },
        { 0, 0, 9, 12, 1 },
    } },
    FallenColonnade = { asset = "landmark_fallen_colonnade", boxes = {
        { -4.5, 0, 4, 12, 4 },
        { 4.5, 0, 4, 12, 4 },
    } },
    HeraldicArch = { asset = "landmark_heraldic_arch", boxes = {
        { -4.8, 0, 3.5, 12, 4 },
        { 4.8, 0, 3.5, 12, 4 },
    } },
}
return landmarks
