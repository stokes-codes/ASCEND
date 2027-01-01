# How each boss ends (proposal)

Status: **Cinderlock is built** (Joshua's yes, 2027-01-01), 6.6 s so that both lines can be read. His later wins keep the
usual final kill instead of a short fall. The others wait for a verdict on him, and for STORY-01 to check the words.
Every line of text is a proposal. Boss names are final and unchanged.

## The thread
From the lore bible: each of the four was a climber who refused to go back and kept a duty instead. The fight ends the duty,
so each of them gets to put it down. Nobody is cut apart and there is no blood: they let go, and become ash.

The player's own story moves with them. At first they only want to go home. By Floor 100 they know that people are still in
there, and that is the choice the ending already asks for.

| Floor | Boss | What they let go of | What the player learns |
|---|---|---|---|
| 5 | Hollow Sentinel | the test | the tower lets you pass |
| 25 | Cinderlock | the lock | he was a climber too |
| 50 | Glasscrown | the other faces | you can lose yourself in here |
| 75 | Riftmason | the broken stair | somebody can repair it |
| 100 | The Uncrowned | the throne | the way out was behind it all along |

## The scenes
Times count from the moment the final-kill flash is over.

**Hollow Sentinel, 2.5 s, no camera.** It comes in saying "None shall pass untested." Now it kneels as it did at the start,
plants its weapon, and the light in its chest goes out.
- Sentinel: "Tested."

**Cinderlock, 5 s.** His chains drop one after the other. The furnace in his chest shrinks from a blaze to a small hearth
fire. He lays the hammer down in front of the player and turns to ash, and the gate behind him unlocks.
- Keeper: "He locked it so no one else would burn."
- You: "He was a climber. Like me."

**Glasscrown, 5 s.** Her reflections stand around her. One by one they copy her last move, bow and go dark. The last one is
a moment late, and that is how she knows which one she is. She takes off the crown, and it breaks like glass.
- Keeper: "She wore every face but her own."
- You: "How long until that is me?"

**Riftmason, 5.5 s.** The broken plates of the floor drift back and close. He sets the last stone himself, leans on it, and
becomes part of the wall he was walled into. Where he stood there are steps.
- Keeper: "He broke every stair behind him."
- You: "Then he built the last one for us."

**The Uncrowned, 7 s.** He walks back to the throne and does not sit down. The unfinished crown slips and rolls to the
player's feet. The throne splits, and daylight falls through it. It goes straight over into the ending that exists.
- Uncrowned: "I was first. I never looked behind it."

## Rules for all of them
- XP and Gold are paid before the scene starts, as today. Skipping, dying, leaving or watching twice changes nothing.
- Skip stays red and bottom right. Return, a tap or D-pad down skips too. Reduced motion shows still pictures.
- Each screen plays and skips its own scene. Nobody waits for a teammate, and nobody can skip it for somebody else.
- The whole scene plays the first time in a visit. After that only the boss's own fall, 2.5 s, without the camera.
- In Limitless the bosses fall in the short way. There the fight goes on.
- The approved final-kill flash, victory screen and ending stay as they are.

## What it takes
- Bodies, rigs and the scene player exist. Needed are one fall per boss in `BossClips`, and the scenes in `CutsceneShots`.
  No new models and no uploads. Sounds come from the audio lead, and the scenes work without them.
- On Floors 25, 50 and 75 the wait before the next floor must be as long as the scene (today 3 s), and must end early once
  everybody has skipped. That is a small server change inside `Tower`, with no change to shared contracts.
- Checks before it counts as done: paid exactly once with skip, death and leaving in the middle; two players, one skipping;
  the boss visible once, and gone afterwards; camera and controls handed back in every case.

## One thing to settle with STORY-01
The lore bible still says that 50 more floors appear after Floor 100. Joshua has since decided on exactly 100 floors and a
choice at the end. This proposal follows Joshua, and the bible needs that correction.

## Order
Cinderlock first, in a play copy, as the example to judge. The other three follow once Joshua likes it.
