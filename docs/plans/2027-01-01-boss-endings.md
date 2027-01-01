# How each boss ends (proposal)

Status: **all five are built** (Joshua's yes, 2027-01-01). Later wins keep the usual final kill instead of a short fall.
The words follow the lore bible (STORY-01, `feature/spencer-grok-storyline-01`): short lines, and no boss is called he or
she. They are still proposals. The story director was asked on the hub (issue 7, comment 8292493185).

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

**Hollow Sentinel, 2.5 s, no camera.** It comes in saying "None shall pass untested." Now it kneels as it did at the start,
and the light in its chest goes out. The statue stays.
- Sentinel: "Tested."
- Keeper: "The well goes still."

**Cinderlock, 6.6 s.** The chains drop one after the other. The furnace in the chest shrinks from a blaze to a small hearth
fire. Cinderlock lays the hammer down in front of the player and turns to ash.
- Keeper: "The Tower kept the vow. It forgot the climber."
- You: "So that was a climber. Like me."

**Glasscrown, 5.8 s.** Four reflections stand in the hall. One by one they bow and go dark, the last one a moment late. The
real one takes off the crown, and it breaks like glass.
- Keeper: "They wore every face but their own."
- You: "How long until that is me?"

**Riftmason, 6.2 s.** The broken plates of the floor drift back and close. Riftmason sets the last stone and leans on it.
Where they knelt, a stair rises towards the gate.
- Keeper: "They broke every floor behind them."
- You: "Then they built the last stair for us."

**The Uncrowned, 7.4 s.** Walks back to the high seat and does not sit down. The unfinished crown slips and rolls to the
player's feet. Daylight opens behind the seat. Then comes the question of the ending that exists. This is the place where
the bible allows the false summit to be told.
- The Uncrowned: "I reached the top. It was only a lid."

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
- Checks: `tests/cutscene.luau`. In Studio every scene ran once, and Floor 100 was skipped once. Not tried: two real
  players, a phone, reduced motion.

## Open with STORY-01
- The bible says that 50 more floors appear after Floor 100. Joshua has since decided on exactly 100 floors and a choice at
  the end. The scene follows Joshua: behind the lid is the way out.
- In the ending "Go home" the Keeper says "No one has ever stood where you stand." The Uncrowned did. Proposed instead:
  "Others stood here. No one ever walked out."
- The entrance lines in the game differ from the drafts in `BOSS_INTRO_SCRIPTS.md`.
