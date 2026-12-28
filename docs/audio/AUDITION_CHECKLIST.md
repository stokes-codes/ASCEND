# SFX-01 Roblox Studio audition checklist

Status: **not run**. This checklist is for Joshua / QA in a disposable Studio playtest. Headless Luau, Python, Rojo, and `luau-lsp` checks do **not** prove live playback, mix, latency, or device output.

Use current `main` plus the SFX-01 sprint branch. Keep `src/server/Bootstrap.server.luau` OFF unless a separate integration owner enables a test place. Sync with Rojo, press Play, and listen on PC first, then mobile and controller if available.

Record: place file, branch, commit, device, preset, mute state, and whether each row passed, failed, or was blocked.

## Setup

1. Confirm Output shows the client and server `[ASCEND]` ready lines and no audio errors.
2. Confirm Sanctuary is silent (`SanctuaryAmbience` asset ID is empty).
3. Enter Floor 1 and confirm the Afterworld rumble bed starts under combat, quieter than tells and hits.
4. Note the active mix preset. Default bus values are master 1, sfx 1, ui 0.85, ambience 0.7.

## Combat mix balance

1. Land Basic 1 / 2 / 3. Swings should read as sword movement, not water, jump, or UI clicks.
2. Miss on purpose. A miss stays quiet; a connect plays HitImpact.
3. Kill a Stalker. HitKill and StalkerDeath should layer without clipping into noise.
4. Take an open hit. PlayerHurt plays. Block a hit. BlockClang replaces PlayerHurt.
5. Open Parry, succeed once, fail once. ParryClang and ParryFail stay distinct.
6. Dodge. One whoosh, not a double trigger from local input plus the snapshot echo.
7. Watch a swipe tell and a lunge tell. Audio supports the pose and floor shape. Mute master and confirm the tell still reads.
8. Repeat a short combo on PC speakers and, if possible, a phone speaker. Heavy hits should stay heavier than Basic 1.

## Victory bell tail length

1. Clear Floor 1. VictoryStinger is Church Bell 1 (`rbxassetid://9113802971`), about **24 seconds**.
2. Time the bell against the 5-second victory countdown and auto-return.
3. Fail this row if the toll is still loud in Sanctuary after return, or if it masks the next run start.
4. Repeat with Skip as soon as Skip is available. Note whether the bell continues after the overlay closes.
5. Do not treat a shorter replacement as approved until Joshua auditions a verified licensed ID.

## Anti-repetition feel

1. Mash Basic through several combo resets. Consecutive swings of the same cue should not sound like a stuck sample.
2. Land several hits in a row. HitImpact should vary slightly in pitch/speed without becoming comic.
3. Confirm UI clicks stay stable (zero jitter) and do not warble.
4. Headless tests freeze this cycling; Studio is the only place to judge feel.

## Mix presets

Call the client preset API from a Studio command bar or a later U01 settings surface. This package does not add a HUD.

1. `Default`: baseline combat + Floor 1 bed.
2. `CombatFocus`: ambience drops; swings, tells, and impacts stay forward.
3. `LowAmbience`: beds sit further back; UI remains usable.
4. `CutsceneDuck`: sfx and ambience duck; UI stays readable. Use this when judging a future Keeper line or cutscene, even while those cues are still silent.
5. After each preset, fire one swing, one UI click, and listen to the bed. Note any preset that makes tells hard to hear.

## Mute / unmute

1. Toggle master mute. All buses go silent. Unmute restores the previous preset levels.
2. Mute sfx only. UI clicks still play. Combat swings and hits stop.
3. Mute ui only. Hover/click/close stop. Combat continues.
4. Mute ambience only. Floor 1 bed goes silent. Hits and tells continue.
5. Set a bus volume to 0, then restore it. No stuck voices, no error spam in Output.
6. Mute does not need to hide tells: pose and floor shape still carry the attack.

## Cutscene / stinger skip cutoff

1. On victory, press Skip. Record whether VictoryStinger stops, fades, or continues.
2. Current package limitation: Skip is owned by U01 / Tower return. Audio teardown runs on arena removal, respawn, and leave. If the bell survives Skip, log it as a known cutoff gap rather than a silent pass.
3. Defeat has no Skip. DefeatStinger should finish or be cleaned up on Sanctuary return without leaking into the next fight.
4. Planned CutsceneStinger, KeeperChime, and BossIntroHit are empty and must stay silent. Confirm no error when those hooks are requested.
5. Future voice lines, if approved later, must stop immediately on the bottom-right red Skip control. That gate is proposal-only until STORY-01 copy lock, Joshua approval, and Creator Hub upload/moderation.

## Teardown / cleanup on respawn or leave

1. Mid-combo, reset the character. One-shots stop. No leftover sword or hit voices after respawn. Volume/preset survive.
2. Clear or leave the arena so the `Enemies` folder is removed. Voices release. Ambience returns toward Sanctuary (still silent).
3. Leave the experience / stop Play. No audio errors on shutdown. A second Play starts clean.
4. Die and respawn during Floor 1 rumble. The bed does not stack a second loop.
5. Trigger a missing or empty cue path if a debug hook is available. Output stays free of audio exceptions.

## Pass / fail notes

- Pass requires an actual listen. A green headless suite is not a pass for this checklist.
- Log device, volume, and whether Reduced Motion or mute was on.
- File mix or bell-length issues on the SFX-01 sprint PR. Do not enable server Bootstrap to work around an audio finding.
