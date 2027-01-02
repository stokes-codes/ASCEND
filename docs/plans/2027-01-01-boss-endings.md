# How each boss ends (proposal)

Status: **all five are built** (Joshua's yes, 2027-01-01). Later wins keep the usual final kill instead of a short fall.
The words are the story director's (issue 7, comment 8292676057, the newer of two scripts). No boss is called he or she.
Joshua on the five scenes, 2027-01-01: "i like".

## The thread
From the lore bible: each of the four was a climber who refused to go back and kept a duty instead. The fight ends the duty,
so each of them gets to put it down. Nobody is cut apart and there is no blood: they let go, and become ash.

The player's own story moves with them. At first they only want to go home. By Floor 100 they know that people are still in
there, and that is the choice the ending already asks for.

| Floor | Boss | What they let go of | What the player learns |
|---|---|---|---|
| 5 | Hollow Sentinel | the test | the tower lets you pass |
| 25 | Cinderlock | the lock | that was a climber too |
| 50 | Glasscrown | the other faces | you can lose yourself in here |
| 75 | Riftmason | the broken stair | somebody can repair it |
| 100 | The Uncrowned | the throne | the way out was behind it all along |

## The scenes
Times count from the moment the final-kill flash is over.

| Floor | Length | What happens | Lines |
|---|---|---|---|
| 5 Hollow Sentinel | 6.2 s, the player keeps control | Kneels as at the start, the light in its chest goes out, the statue stays | Sentinel: "You have learned to stand." Keeper: "The first seal is broken." You: "Then I keep climbing." |
| 25 Cinderlock | 8 s | The chains drop, the furnace shrinks to a hearth fire, the hammer is laid down, ash | Cinderlock: "I had forgotten the sky." Keeper: "The Tower kept the vow. It forgot the climber." You: "You can rest now." |
| 50 Glasscrown | 10 s | Four reflections bow and go dark, the last one late. The crown comes off and breaks like glass | Glasscrown: "At last, my own face." Keeper: "The Tower made them forget who they were." You: "I won't forget." |
| 75 Riftmason | 9.6 s | The floor closes, the last stone is set, a stair rises where they knelt | Riftmason: "One last stair. Not for me. For you." Keeper: "Even here, someone chose to help." You: "I'll finish the climb." |
| 100 The Uncrowned | 12 s | Walks to the high seat and does not sit, the crown rolls to the player, daylight opens behind the seat | The Uncrowned: "I thought the crown was freedom. I was wrong." Keeper: "Others stood here. No one ever walked out." You: "Then it's time someone did." |

Entrances of 25 and 100, the question after Floor 100 and both endings have the director's words too. The entrance of 100 is
shortened, because the whole line cannot be read in 3 s.

## Leaving and staying
Built on Joshua's yes (2027-01-01) after the same script. `EndingShots` has the times and paths, `EndingStage` the place. It is on
the player's screen only, far from everything else, from uploaded models and Roblox ground. The hero is a copy, so the real
player never moves, and in a team everybody sees the end they chose.

| Choice | Length | What happens | Title |
|---|---|---|---|
| Go home | 20 s | The crown stays on the floor. Steps of light lead up through the empty seat. Outside: the gate, the whole tower at dawn, a look back, then towards the sun | ASCENDED / The Tower is behind you. |
| Stay and help | 15.2 s | The hero turns from the light and walks back to the dark way down. From outside a light goes down the tower | ASCENDED / A new purpose. |

The light that goes down the tower is my addition to the script. Before this, the closing scene waited for the player in the hall,
but since the new lobby they come back to the lobby. It now waits for the player's body, wherever that is.

## Rules for all of them
- XP and Gold are paid before the scene starts, as today. Skipping, dying, leaving or watching twice changes nothing.
- Skip stays red and bottom right. Return, a tap or D-pad down skips too. Reduced motion shows still pictures.
- Each screen plays and skips its own scene. Nobody waits for a teammate, and nobody can skip it for somebody else.
- The whole scene plays the first time in a visit.
- In Limitless the bosses fall in the short way. There the fight goes on.
- The approved final-kill flash, victory screen and ending stay as they are.

## How it is built
- `CutsceneShots.Farewells` has the times, cameras and lines, `BossClips` and `EnemyClips` the movements, `FarewellStage` the
  body and `FarewellProps` the chains, reflections, stones and the seat. The stones and the seat are kit models that are
  already in the game. No uploads, no new sounds.
- After Floor 100 the question waits until the scene is over or skipped, on each screen by itself.
- Checks: `tests/cutscene.luau`. In Studio every scene ran to its end, and Floor 100 was skipped once (before it got longer). Not tried: two real
  players, a phone, reduced motion.

## Open
- The lore bible still says that 50 more floors appear after Floor 100. Joshua decided on exactly 100, the director agrees,
  and the bible needs that correction from STORY-01.
