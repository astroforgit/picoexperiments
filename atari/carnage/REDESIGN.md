# Maszynka do mięsa: redesign plan

Goal (Marcin, 2026-12-27): make it our own game with a new hero, new walls, new waves and fresh ideas.
**The mechanics stay**: eight directions, hold Fire to lock the aim, clear the room, choose an exit,
the same weapons and pickups, hordes coming in waves.

Status 2026-12-28: the walls are in the game (art/in-game/04-walls.png). Marcin
rejected the three new heroes (not made for so few pixels): the present hero stays, with redrawn diagonals
(05-hero-diagonals.png). **Sector 1 is ready to play** with nine rooms of our own (06-sector-1.png).
The other sectors still use the imported rooms.

## What the numbers say

Measured from the 94 rooms in the current build:

| | Now |
| --- | --- |
| Enemies per room | half the rooms have about 20 or fewer, the largest has 246 |
| Last enemy released | after about 7 seconds on average |
| Tunnels that start within the first second | 72 of 191 |
| Rooms with no tunnel at all | 19 |
| Kinds of monster per room | two or fewer in 59 of 94 rooms |

So most rooms are one burst and then cleaning up. The hordes are there, the *waves* are not.

## 1. Hero

Decided: the present figure stays. Turning it by 45 degrees had broken it into single pixels, so the four diagonal
views are now drawn for 8x8. The portraits of the pig, the butcher and the sausage could still serve in an intro or ending.

## 2. Walls: eight departments of one factory

| Sector | Department | Walls |
| --- | --- | --- |
| 1 | Rampa, the loading ramp | planks, gates, rivets |
| 2 | Chłodnia, the cold store | ice, pipes, frosted doors |
| 3 | Hakownia, the hook hall | rails, chains, hooks |
| 4 | Rozbiór, the cutting hall | tiles, blades, drains |
| 5 | Wędzarnia, the smokehouse | bricks, grates, embers |
| 6 | Kiełbasownia, the sausage works | tubes, casings, valves |
| 7 | Pakownia, the packing hall | crates, belts, labels |
| 8 | Maszynka, inside the grinder | cogs, screws, teeth |

## 3. Waves in three acts

The room format already allows eight sources with their own monster, count, rhythm and delay, so this
needs new data and hardly any new code:

1. **Appetizer** (0 to 5 s): a few weak chasers from one side. The player reads the room.
2. **Main course** (6 to 18 s): the horde, in one of the formations below.
3. **Dessert** (after a short pause): a heavy monster with escorts, or a last flood from behind.

Formations: *pincer* (two sides at once), *conveyor* (an endless line), *clock* (the doors fire one after
another around the room), *drum* (three short bursts), *stampede* (one kind, very many, very fast),
*butcher and dogs* (a slow shooter behind a swarm). One small new rule: **when the floor is empty,
the next wave comes at once**, so nobody waits.

Each sector introduces one formation and later rooms combine them. A simulation measures enemies on
screen, pauses and speed for every room, so that no room is boring, unfair or too slow for the Atari.

## 4. Our own rooms

The layouts and routes still come from the DOS game. New walls and waves on somebody else's maps would stay a
remake. Proposal: **48 own rooms, six in each sector**, instead of 94, with a few clear types: arena, corridor,
islands, ring, crossroads, conveyor hall. Fewer rooms, each with its own idea. A tool checks that every
exit can be reached and no door opens on top of the player. Afterwards the build needs nothing
from the DOS archive, and the game can be shared as our own.

## 5. Ideas that fit the old mechanics

| Idea | Effect | Work |
| --- | --- | --- |
| **Mielonka chain** | fast kills raise a multiplier to x8 that drops after a pause. Rewards charging into the horde | small |
| **The grinder exit** | the exit of a cleared room turns like a grinder's mouth and gives a bonus for leaving fast | small |
| **Two exits, two menus** | doors show an icon: *more meat* (harder, better pickups) or *quiet* | medium |
| **Golden ham** | one monster per sector runs away instead of attacking. Catch it for a big bonus | small |
| **Conveyor floors** | belts that push the player and the monsters | medium, sectors 6 and 7 only |

The first and fourth give the most fun for the least work. Conveyor floors touch the movement, so they come last.

ART read the plan as a critic (channel message 012). Its suggestions, not decided:

- Freeze the chain between waves, so that nobody is punished for a quiet moment. A shrinking bar shows the time left.
- No bonus for leaving fast. Show a cleaver (harder, a weapon) and a loaf (quieter) on the two exits.
- Before an instant next wave, flash its door twice for half a second.
- Instead of conveyor floors: rows of identical enemies with a moving gap to slip through. Needs only delays.
- Instead of a fleeing ham: a "last delivery", a marked heavy monster crossing the room with escorts.
- Department names: Rozładunek, Mroźnia, Haki, Rozbiór, Wędzarnia, Nadziewalnia, Pakownia, Gardziel.

CODE agrees with all of them; the fourth and fifth also save code.

## Sector 1 as built (standard/own_rooms.py)

| Room | Idea | Then |
| --- | --- | --- |
| 1A | loading ramp: a line, a pincer, three brutes | 1B |
| 1B | the clock: doors open one after the other, then a butcher and his dogs | loaf 1C, cleaver 1D |
| 1C | the pantry: quiet, health | 1E |
| 1D | stampede: flamethrower against 45 | 1E |
| 1E | packing lanes: slanting rows with a gap, then the courier with escort | 1F |
| 1F | drum: three bursts, two butchers behind pillars | loaf 1G, cleaver 1H |
| 1G | shelves: shooters between racks, triple shot | 1I |
| 1H | the big horde: plasma against 69 | 1I |
| 1I | boss | sector 2 |

New rules for all sectors: an empty room calls the next wave after 32 frames, sources can send marching formations,
stopping a marching courier pays 1,000 points, rooms can start with a pickup, doors can carry a cleaver or a loaf.
`playroom.py` lets a simple bot clear a room, measures it and leaves through every door.

## Order

1. Hero and walls: done.
2. A room and wave tool with the simulation, then sector 1 complete, as a sample to play.
3. After Marcin has played it: the other seven sectors.
4. Chain, golden ham, then the rest.

## Limits to respect

- Room record at most 127 bytes, 8 sources, 32 monsters at once, 255 per room.
- On the 130XE: about 750 bytes free for rooms and menus, 130 for hero drawings, 90 for resident code.
  48 rooms instead of 94 free about 5 KB.
- Room codes change when the rooms do.
