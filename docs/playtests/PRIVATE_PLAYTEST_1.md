# Private playtest 1: checklist and feedback form

Status: draft by Claude (G01), 2026-12-31. Ordered by Joshua (issue 7, comment 8260474187, confirmed in chat).
Nothing here invites anybody or makes anything public. Joshua decides who tests, when and with which copy.

## Before anybody is invited

| Needed | Who | State on 2026-12-31 |
|---|---|---|
| Models of the Cliffside Bastion and `lobby_collisions.json` | Interim Art Director | Open |
| Joshua has seen pictures of the lobby and said yes to the upload | Joshua | Open, needs the models |
| New lobby switched on (`OPEN` in `src/shared/Bastion.luau`) and walked through once more | Claude (G01) | Ready, waits for the two rows above |
| Private Roblox place, for a test with several people | Joshua | Open. A file for Studio works for one person |
| Shop: buying is off | Claude (G01) | Done. Every product ID is 0 |
| Saving | Spencer's Astra | Not in this test. See "Tell the testers" |

## Tell the testers

- Nothing is saved. Level, Gold, armor, swords and looks are gone when you leave.
- Nothing costs Robux. In Studio the shop gives its looks away, so that you can try them. In a private place it only shows the looks that
  climbing gives, and you get those by clearing the floor on the card.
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
5. Standing on a spot with a number of players starts that team size.

**Shop and looks**
6. You put on a cape, a halo and a sword look, and see all three.
7. You take them off, and nothing stays behind.
8. You reset your character. What you wore is still on.

**Campaign**
9. You get a power at the altar, and it is clear what it does.
10. You clear Floor 1. You always know why you were hit.
11. You reach Floor 5 or fall trying. Write down the floor.
12. After a fall you know what to do next.

**Limitless**
13. The first waves are easy, and it gets harder step by step. Write down the wave where it got hard.
14. In the break between waves you can buy something, and the fight goes on afterwards.

**With a second person (private place only)**
15. Both of you arrive in the same room and fight the same enemies.
16. One of you falls. The other can go on, and it gets fair for one person.
17. You see each other's armor, sword and looks.
18. You see each other attack, dodge and block. *Known gap on 2026-12-31: you do not. Being built.*

**Devices** (each one you have)
19. Keyboard and mouse. 20. Controller, all menus without a mouse. 21. Phone, all buttons can be reached and no text is cut off.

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
