# 4x4 Off-Road Racing • extended Atari edition

Use the standard XEX on a PAL Atari XL/XE with 64K of RAM and BASIC disabled. It uses ANTIC, GTIA and POKEY and does not need extended memory. The other XEX needs a VBXE FX board at $D600 or $D700 in standard memory mode. Both play with joystick 1, without a mouse. The two builds share the same front end. The VBXE version switches to its 320×200 graphics for the race.

## First drive

1. Use Up and Down to highlight Course, Difficulty and Truck. Left and Right cycle the options. Fire advances to the next row. Return the stick to center and release Fire between choices.
2. Select Beginner and Fire to Race for a quick drive without shops or fuel consumption. For the extended game, pick Amateur, Semi-Pro or Professional and choose Enter Town. Try the Highlander on Baja.
3. At the Custom Shop, buy a second tank if you want extra range. Use Fire to buy and Left to return an item. Selecting different tires exchanges the old set. A camper adds cargo space. The Stormtrooper includes a camper.
4. The Auto Mart sells parts and supplies. Consider a spare tire, a gas can and a map. Your cash, used space, capacity and load weight appear above the list. A heavier load reduces top speed and can increase fuel use. Choose Back to Town, then Start Race. Changing trucks resets purchases.
5. Hold Fire to accelerate, release it to coast, steer left and right and push Up to brake. Pull Down to open Field Service. On 64K and 128K, holding Fire behind a rival keeps a gap. Steer clear to pass on either side. On the softer courses mud tires reduce the risk of getting stuck. If stuck, tap Fire to rock free or press Fire with a winch installed.
6. On 64K and 128K Atari, drive through the three checkpoints for automatic fuel. Press Down or Space during the three-second refill notice for optional free repairs. On VBXE, select Refuel at each automatic stop and press Fire. Repairs and fuel at checkpoints use time without consuming inventory. Choose Resume Race to leave. A service delay can cost places.

## Service and scoring

The fuel readout is on the left. On standard Atari the six large symbols show engine, tires and cooling on the top row, then battery, oil and gearbox on the bottom. Each number is the current damage from 0 to 9. The VBXE status bars follow the same service order, from green for healthy to red for critical. Down opens the exact damage and spare counts. Damage ranges from 0 to 9. A 9 must be fixed to continue.

Select a component and press Fire to repair it with a matching spare. Water can substitute for coolant. A mechanic, tools and flashlight shorten repair time. Quick Fix repairs the worst component without a spare but reduces endurance. Field refueling uses a gas can. If the tank is empty without a can, select Refuel for a time-penalty tow. View Map requires a purchased map outside checkpoints.

You start with three trucks. On the standard builds there is no fixed collision limit. Critical part failures require service. A replacement costs time. At the end, choose Race Again to restore your original loadout or New Game to return to setup. For a new best time, change each initial with the stick and press Fire to accept it. Hall of Fame holds the best time and initials for each course and difficulty while the program runs. Beginner is unranked. Recording all four courses at one ranked level earns King of the Road.

## Scope

This is a playable adaptation of the DOS game. It uses original graphics converted from the supplied archive and rules informed by the [4x4 Off-Road Racing manual](https://www.freegameempire.com/games/4x4-Off-Road-Racing/manual). The maps are illustrative. Course layout, opponents, prices, truck ratings, damage, service times and the scoring model are approximations. A joystick list replaces walking between stores and pointing at individual parts. Records are session-only. The two versions target 25 and 50 updates per second respectively on PAL. NTSC timing differs. The previews use game output with an approximate Atari palette and text font.

## Build and verification

In the source archive, leave 4X4OffRoad.zip in the parent directory of full/. It contains the graphics and road files needed to rebuild. Install Python 3, Pillow, DejaVu Sans Mono Bold and MADS. From full/ run ./build.sh for offrace.xex and ./standard/build.sh for standard/offrace-xl.xex. In the original project checkout, ./run.sh and ./standard/run.sh use the neighboring Altirra toolkit.

For headless tests install py65 and NumPy. From full/ run python3 check.py xl or python3 check.py for a directed test of menus, service, a seeded finish and initials entry. python3 edge.py xl checks recovery and game-over conditions. python3 drive.py xl and python3 drive.py run joystick-driven races. python3 preview.py xl and python3 preview.py generate GIFs. The headless tests exercise the 6502 code with a simplified machine model. Use Altirra or a real machine to check raster timing.

The standard build keeps two road buffers at $4000 and $4800. While stopped it reuses that space for menus. The XEX loader copies 12 KB of menu artwork and 2 KB of truck data into the RAM beneath the OS ROM. It temporarily disables the OS during copies. The VBXE version uses its own video RAM for racing assets. Both builds use program space starting at $1000, so use a direct XEX loader that leaves this range free.
