# Job 034, native abilities

Apply 01-abilities.patch from atari/lich with patch -p1. Run python3 tools/test_abilities.py or supply ability names. Nineteen native cases passed in 13.3 seconds on this machine. Eight temporary builds, each with its own data, sources, XEX and labels. Within a group the tests restore the initial RAM image for each separate monster and call the native routines directly. The fixture takes the current game dictionary including quest strings and shortens the intro and win windows only. No live build. These are logic tests, not screenshot comparisons.

## Behavior versus the editor

The editor displays META.abilityDesc at editor/editor.js 594 and 619, from tools/lichdata.py 30–42. Tests exercised the native effects. JS comparison and exceptional cases below are source review.

- **Invisible.** src/game.asm 807–827 accepts all eight neighbors. editor/play.js 155 uses squared distance at most one, excluding diagonals. Native draw guard tested at (4,0), (1,0) and (1,1). Use the native eight-neighbor rule in the browser, specify diagonals in the tooltip.
- **Blink.** src/entity.asm 2198–2215 waits for the attack animation. At 1545–1591 it removes the attacker from the occupancy list before choosing a destination, so it can land back on itself. The unbounded retry can hang if a monster stands on stairs surrounded by non-floor or occupied cells. editor/play-engine.js 358 and 379–380 blinks immediately, excludes the current occupied cell and stops after 256 tries. Prefer a bound on Atari, retain its animation timing. No hang observed in the test.
- **Vampire.** src/entity.asm 1161–1175 and editor/play-engine.js 354 both roll vampire_chance, currently 30%. The tooltip implies every hit heals. Both implementations are right. Say “may heal itself when it hits”.
- **Bolt.** src/entity.asm 1224–1248 and editor/play-engine.js 357 require range above one. Non-bosses also confuse on adjacent hits, bosses only at distance. Keep both engines and clarify the tooltip.
- **Steal item and steal weapon.** src/entity.asm 1132–1158, 2813–2858 and editor/play-engine.js 347–354 agree. An empty bag or equipped-only item still spends the item special and replaces damage. No equipped weapon gives a normal hit and saves weapon theft for later. State these conditions. Equipped cursed weapons can be stolen.
- **Slow, still, pounce and summon.** src/entity.asm 1309–1330, 2642–2780 and editor/play-engine.js 338–370. Slow alternates movement attempts, not attacks. Still stops ordinary chase movement. Pounce requires a clear aligned leap of 2–8 cells. Summon retreats during cooldown and cannot spawn without a free neighbor. Both implement the intended single abilities. For mixed flags, summons take priority over ordinary movement and attacks. Native chase starts scanning at a random direction, browser scans left first, so equal-distance choices need not match. Prefer randomized ties if parity matters.
- **Hunter and flee combined.** Native wait_logic at src/entity.asm 1468–1481 forces chase for a hunter. Browser awaken at editor/play-engine.js 372–374 chooses flee when both flags are set. Prefer the browser for that combination, so detection and reaction remain independent. Separately, flee and hunter agree on their basic effects.
- **Treasure and boss.** src/entity.asm 1656–1693 and editor/play-engine.js 279–284 both give treasure priority over victory when combined. Keep them mutually exclusive in the editor or count a boss kill independently. Treasure needs a free inventory slot. Boss victory is triggered by the hero's killing hit. A forced combined monster was not tested.
- **Poison, paralyze, stun, curse and blind.** Native src/entity.asm 1110–1131, 1175–1224 and browser editor/play-engine.js 346–357 agree on the individual effects. Stun and curse replace the first attack. Paralyze is probabilistic. No further single-ability discrepancy identified.

## Robot versus player

In a private snapshot, the same 200 seeds (7919 × 1 through 200) gave 10 wins, 159 deaths and 31 stalls before 02-robot.patch. With the patch there were 22 wins, 178 deaths and no stalls. Among the original 31 stalls, 11 won and 20 died. This changes the bot policy, so rebaseline balance comparisons on both games. No game rules changed.

I recorded the map, entities, skipped targets and last search for all 31 stalls. A route to the exit or boss existed in all 31 terminal states, respecting each actual key. Examples in tools/balance.cjs before patching:

- 142542, floor 5. The bot excludes fleeing opponents after 30 pursuits, then empties the skip set every 50 actions when enclosed. The same runners are targeted and skipped again because the chase counters remain high. Both nearby runners reached 138 pursuits. Skipped enemies are still walls to the search (59–80).
- 997794, floor 1. Target was gate (19,13) with the key held. At (19,16) the retreat heuristic overrode north with south. The bot had spent 6000 turns, last loot at 20. Similar retreats in a crowd can keep the hero from ever reaching a door (85–99).

The fallback after 120 unchanged progress samples or 1800 actions aims directly at the exit or boss. Its search allows fighting through opponents, bumping doors, crossing traps and breaking pots including those previously skipped. Movement still uses g.act. Permanent blockers, walls, full bags and the key check still apply. The 6000-turn cutoff remains for genuinely unreachable goals.

## Player routes, separate from the robot sample

From the game root run node art-exchange/tests/reachability.cjs with Node 20. I instantiated the browser Game with each explicit depth 1–8 and seeds 1–500 per depth. These are fresh floors, not seeds replayed from floor 1. Flood fill uses cardinal movement, stairs as a terminal, a second pass with key, and adjacent interaction for solid props. Doors can open, and breakable containers can become walkable with a freed inventory slot. Shelves, chests and characters remain solid. Killable enemies and spikes are treated as traversable. This checks geometry, not survival, randomized loot or lucky teleportation. On 8 the objective is the boss.

**Ten blocked main routes and one additional isolated vault.** Even removing all entities left these disconnected. A single furniture cell changed to floor in each original layout restored the route. Coordinates are zero-based examples.

| Depth | Seeds | Objective | Piece and example |
|---|---|---|---|
| 7 | 76, 203, 206, 313, 424 | Stairs | 25, seed 313 at (24,10) |
| 7 | 56 | Vault only | 25 at (30,12) |
| 8 | 120, 156, 272, 346 | Boss | 25, seed 120 at (28,14) |
| 8 | 249 | Boss | 27 at (83,24) |

On 7 the gate and chamber were unreachable in 56, 76 and 313. The quest giver was cut off in 313. No required staircase depended on unlocking a gate. No further smash, slay, rhyme or accessible food-source deficit was detected. Floor 2 seed 400 has no reachable empty junk container, but starts with junk and a food item for Łatacz. A player arriving empty-handed may have different luck. No placed visitor blocked progression. Absent characters are distinct from blocked characters. The 2048-attempt placement limit can omit them. Mission absent on 9, 7 and 3 layouts at depths 1, 2 and 3 respectively. Visitors absent on 22 layouts at depth 2 and 3 layouts at depth 4. See reachability.log for seeds.

**Fix tested on a copy only.** Set zero-based pieces[25][4] and pieces[27][3] to 1 (walkable 64/80, still consumes the variant roll). All 1000 depth 7 and 8 layouts then passed. Verify the look before adopting. A general solution would validate room connectivity after furnishing. Native src/level.asm 750–808 iterates x then y, index 3*x+y. tools/make_data.py 256 stores the list as supplied, but editor/play-engine.js 41–46 reads 3*y+x. A transposed browser experiment removed most blocks but left 8/249. The browser seeds are not native Atari reproductions.
