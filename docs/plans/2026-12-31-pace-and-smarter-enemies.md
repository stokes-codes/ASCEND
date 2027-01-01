# Pace, Floors 1 to 4, and smarter enemies

Owner: Joshua, hub 8272826542, confirmed in chat on 2026-12-31 ("Yes, all of it"). Run inline, one task after the other.
Power attack looks, the practice for a new power and the boss defeat scenes get their own plans.

**Goal:** Floors 1 to 4 are a little easier and not slower, less waiting between fights, and enemies from Floor 6 on work together.

## Constraints
- Server decides everything. No change to Types.luau or ServiceTypes.luau. No uploads, no merge.
- Warnings keep their length on every floor. Enemies get no more health or damage.
- Floors 6 to 100 keep the idle times, chains and lead they have now. Bosses keep their rules.
- Every number is provisional until somebody has played it.

## Tasks
1. **Measure.** `tests/tempo.luau`: the real EnemyService against a player who walks up, fights and misses a fixed share of the
   dodges. Prints per floor: seconds to the first attack, seconds to clear, damage taken, share of fights won, quiet seconds.
2. **Floors 1 to 4** (`Enemies/Tuning.luau`). Same walking speed, fewer second blows, slightly longer idle, slightly less health.
   Done when: damage taken falls by 10 to 35 % on each of them, and no floor takes longer to clear.
   The anchor for Floors 6 and up is the old Floor 4, so nothing changes there (test compares exact numbers).
3. **Less waiting.** `Tower/Tuning.nextFloorDelay` 4 to 3, Limitless first wait 4 to 3, between waves 5 to 3. The shop still
   holds the timer, and the break after five waves stays.
4. **Smarter enemies** (`Enemies/Fighter.luau`, new `Pressure.craft`, 0 to Floor 5, from 0.3 on Floor 6 to 1 on Floor 70):
   - they come from different sides: left, right, straight, in turn;
   - one that waits for its turn walks around the player instead of standing still, and never steps off an edge;
   - one with a shield comes straight and stays in front of the player.
   Bosses and those that already prowl are left alone.

## What could go wrong, and its test
- A narrow bridge or a wall beside the player: walks straight (`floor_pressure`).
- An enemy circles forever and never attacks: `random_fights` on all floors, 25 s limit.
- It circles out of its own reach: stays within the distance it had.
- Two players: sides are given per fight, as for Stalkers.

Dropped after measuring: "never the same attack twice". Of 19 monsters 13 do it in no or few cases already, and the others have only
one attack at that distance.
