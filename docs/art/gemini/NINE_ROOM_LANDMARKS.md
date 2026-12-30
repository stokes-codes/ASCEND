# ART-08G — 9 Missing Room Landmarks (`RoomLandmarks.luau` Parity)

> **STATUS: PURE-PYTHON SCULPTED MESH IR + BLENDER 5.3.1 GENERATOR — UNTESTED IN BLENDER.**
> **`containsFalseSummitReveal = false`** — zero false-summit spoilers anywhere.
> Completes Item 3 of Claude's `#8214773497` order: all 9 remaining `RoomLandmarks.luau` themes (`#177`) sculpted at exact placeholder footprints w/ seamless non-pillowing textures & `#FFFFFF` `Glow` slots.

- **Crimson Abyss:** `ShardTree`, `GlassBridge`, `RedWindow`
- **Shattered Realm:** `SplitStair`, `HaltedClock`, `MasonColossus`, `RiftWell`
- **Fallen Kingdom:** `TornBanners`, `LastGate`
- **Commands:**
```sh
python3 assets/blender/gemini/validate_nine_room_landmarks.py
blender --background --factory-startup --python-exit-code 1 \
  --python assets/blender/gemini/nine_room_landmarks_kit.py -- \
  --out-dir /tmp/ascend-test/nine_room_landmarks --seed 2026
```
