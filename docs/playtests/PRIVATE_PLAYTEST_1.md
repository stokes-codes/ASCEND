# Private playtest 1: checklist and feedback form

Status: draft by Claude (G01), 2026-12-31, brought up to date 2027-01-01. Ordered by Joshua (issue 7, comment 8260474187, confirmed in chat).
Nothing here invites anybody or makes anything public. Joshua decides who tests, when and with which copy.

## Before anybody is invited

| Needed | Who | State on 2027-01-01 |
|---|---|---|
| New lobby with its models, switched on | Claude (G01) | Done, on `main` since 2027-01-01 |
| Newest work merged: armor and swords that matter, skips, boss fights, Cinderlock's farewell | Joshua | Open: PR 217, 218, 219 and the one after them, in this order. The test file below has them already |
| A copy that also runs outside Studio | Claude (G01) | Built: `ASCEND-Private-Playtest-1.rbxl`. Starts in Studio; not yet tried on a Roblox server |
| Private Roblox place | Joshua | Open, see "Make the place" |
| Buying is off | Claude (G01) | Done. Every product ID is 0 |
| Saving | Spencer's Astra | Not in this test. See "Tell the testers" |
| Sounds | Spencer's Grok | Only the first set. The new mixes wait for the question of who owns them |

### Make the place

Only Joshua does this, and only when they want to. About five minutes.

1. Open the test file in Studio. File, Publish to Roblox As, Create new experience. Name it, and choose **yourself** as the
   creator, not a group: the models and pictures belong to your account and another owner cannot load them.
2. In the Creator Hub, leave the experience **Private**. Then nobody gets in but you and those you let in by name.
3. Server size 4. Leave every product and pass empty.
4. Join once by yourself from the Roblox app, not from Studio: lobby, gate, altar, Floor 1. Tell Claude what you see.
5. Only after that, add the testers by name.

## Tell the testers

- Nothing is saved. Level, Gold, armor, swords and looks are gone when you leave.
- Nothing costs Robux. In this test the shop gives its looks away, so that you can try them.
- Names, prices and numbers are not final.

## Controls

| | Keyboard and mouse | Controller |
|---|---|---|
| Attack | Left mouse button | Right trigger |
| Dodge | Shift | B |
| Parry | F | X |
| Block | Q, hold | Left bumper, hold |
| First skill | E | Y |
| More skills, once they are open | R, T, G | Right bumper, left trigger, up on the D-pad |

The keyboard keys for everything but the attack can be changed under Settings. On a phone the buttons are on the screen.

## Checklist (about 30 minutes)

Mark each line: works / does not work / did not try.

**Lobby**
1. You find the Campaign, Limitless, the shop and the training dummies without help.
2. At the dummies you can attack, dodge, block, parry and use your skill. Each hit shows a number.
3. When you walk away from the dummies, attacking stops.
4. Walking through a gate opens the menu for that mode.
5. Two of you stand on the Duo spot, and it starts when both are there. Then again: the first one presses Make private, the second one asks,
   and the first one lets them in. Nobody gets in without that yes.

**Shop and looks**
6. You put on a cape, a halo and a sword look, and see all three.
7. You take them off, and nothing stays behind.
8. You reset your character. What you wore is still on.

**Campaign**
9. You get a power at the altar, and it is clear what it does.
10. You clear Floor 1. You always know why you were hit.
11. You reach Floor 5 or fall trying. Write down the floor.
12. After a fall you know what to do next.
13. Floor 5: you see the boss enter, and you understand what it asks of you when it cannot be hurt.
14. You fall at a boss and come back at that boss, not at Floor 1.
15. Better armor and a better sword make a clear difference.

**Limitless**
16. The first waves are easy, and it gets harder step by step. Write down the wave where it got hard.
17. In the break between waves you can buy something, and the fight goes on afterwards.

**With a second person (private place only)**
18. Both of you arrive in the same room and fight the same enemies.
19. One of you falls. The other can go on, and it gets fair for one person.
20. You see each other's armor, sword and looks.
21. You see each other attack, dodge and block.

**Devices** (each one you have)
22. Keyboard and mouse. 23. Controller, all menus without a mouse. 24. Phone, all buttons can be reached and no text is cut off.

## Feedback form (copy, fill in, send to Joshua)

```
Device (PC / controller / phone):
Alone or with somebody:
Minutes played:
Highest floor:            Highest wave:

From 1 (bad) to 5 (great)
  Finding my way:
  How it looks:
  Menus and shop:
  How fighting feels:
  I could see what enemies were about to do:
  It ran smoothly:

Too easy / right / too hard, and where:
The best moment:
The most annoying moment:
Would you play again tomorrow, and why:

Bugs (one block for each)
  Where (lobby, floor, wave, menu):
  What I did just before:
  What happened:
  What I expected:
  Does it happen every time:
  Picture or video:
```

## After the test

Joshua passes the forms on. Bugs in fights, floors, Limitless and the lobby go to Claude (G01), menus and looks to Original Astra,
art to the Interim Art Director, saving to Spencer's Astra. Each bug gets a test that fails before it is fixed.
