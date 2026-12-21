# 4x4 Off-Road Racing for Atari XL/XE

Use a stock PAL XL/XE with 64K RAM, BASIC off, joystick in port 1.
Choose your course, difficulty and truck with left/right. Move with up/down and confirm with fire. In the race hold fire to accelerate, steer left/right, push up to brake or straight down for service. Space also opens service.

Build from full/standard with bash build.sh using Python 3, Pillow, NumPy and MADS on PATH. The result is offrace-xl.xex.
The PNG sheets in art are build inputs. scenery.py packs four 160 x 36 ANTIC E horizons and twelve 160 x 25 ANTIC D cards.
Course previews share their scenery with the race. The map page keeps the checkpoint and progress display.

For tests with py65, run python3 check.py xl and python3 edge.py xl in full.
Run python3 standard/preview-xl.py xl there for a simulated preview with approximate PAL colors and font.

## Longer races and overtaking

All four courses now cover 262,144 distance units, twice the previous length.
Each of the 64 route sections has 4,096 units. Hazards approach at the original
rate during the first half of a section. The second half is clear for passing.
Fuel is charged once per section. The three automatic stops for fuel stay at
25%, 50% and 75%. The gaps between rivals also double.

Keep FIRE held to follow a truck in your lane. Your speed eases down by up to
4 mph and the gap holds. Pull out on either side until the trucks are clear
and the throttle opens again. Braking lets the truck ahead get away.

## Damage and fuel update

The previous Amateur Stormtrooper could take 9 damage from a single hit because subtraction wrapped around. The stock edition now clamps the severity before adding it. Clean road travel no longer wears parts by distance alone. A slow contact below 24 mph costs speed without part damage. Following a rival costs no damage. Side scrapes can cause wear only once per rival. On 64 KB Amateur, rival contact only reduces speed and obstacle hits below 36 mph cause no part damage. There is no six-hit wreck rule. Diagonal steering no longer requests a stop.

FUEL shows the tank level. CANS shows the spare cans bought at the Auto Mart. The second tank adds 25 at the start. At the 25%, 50% and 75% checkpoints, the tank refills automatically at speed. A can can also be used manually in field service. If you run dry between checkpoints the game uses one automatically and adds two seconds. With no can available, select REFUEL for an emergency tow. Beginner disables fuel use and wear.

The original manual describes automatic checkpoints, separate reserve supplies, damage and roadside work. The rates, pooled second tank and automatic can use are adaptations for this version.
https://www.freegameempire.com/games/4x4-Off-Road-Racing/manual

Run python3 standard/service_test.py xl or python3 standard/service_test.py xe to check pit access and impact handling. Run python3 standard/balance.py xl from full for the fuel and wear regression tests. Run python3 drive.py xl for a complete joystick race and restart.

## Checkpoint and repair guidance

The race header shows the next checkpoint, approach and finish. A damaging hit shows the affected part and its current damage out of 9. During the three-second refill notice press Space or straight Down for free repairs, or keep racing. Release the stick and Fire before selecting an item. Move with Up or Down to override the suggestion. A critical roadside failure highlights the broken part and suggests Quick Fix if no suitable spare is available.

The preview GIF follows a short drive and a manual stop. The separate pit.png and ready.png previews use a simulated checkpoint crossing in the test harness.

## Driving and workshop update

This is a PAL 64 KB XL/XE XEX. High scores are held in memory only. There is no disk I/O for scores.

- The road uses eight scrolling phases and a continuous turn table. Objects follow the same projected curve as the road. Rocks and striped barriers are the two hazards.
- Cars choose an open lane before overtaking. Every fourth ranked opponent tries to block your line before committing. You can steer around them. Impacts briefly throw sparks and reduce speed.
- Daylight changes through sunset, night and dawn with race progress. Georgia has rain and Michigan has snow. Weather is visual. The controls and tyre rules are unchanged.
- The engine uses two POKEY voices. A third voice plays rough-ground and impact noises. The service menu silences them.
- Service shows six symbols in the same order as the dashboard. Orange shows accumulated damage, cyan shows the remaining margin. Move the stick to highlight the relevant part. The numbers below show exact damage and spares.

From full run python3 standard/effects_test.py xl to generate a montage of seeded race conditions, stages.png, conditions.gif and garage.png. The test checks the register changes and the service display. Use the actual XEX for sound. The preview approximates the Atari character set and PAL palette.

## Automatic gearbox and puddles

The stock version now uses a four-speed automatic. Hold Fire to accelerate and watch G1 through G4 beside your position. It changes up at 18, 34 and 54 mph. It changes down below 14, 28 and 46 mph. A short power cut lets revs fall on a shift. Pitch and the tachometer use the same rev index, and the engine channels quieten at cruise. Top speeds before cargo and damage are 72, 68, 76 and 74 mph for the Highlander, Stormtrooper, Tarantula and Katana respectively. These are tuning choices for the port.

Each race has 32 clear sections, 12 rocks, 8 barricades and 12 pools. Hitting water slows the truck by one eighth, rounded down, without damaging any part. Watch for reflected white ripples, spray and the SPLASH! message.

Run python3 standard/automatic_test.py xl from full to check acceleration, braking, sound registers, all 308 gear/speed combinations, all four layouts and a drive through water. The generated gears.gif is silent.

## Opening screen

The PAL XL/XE builds show TITLE.PCK until you press FIRE.
Release FIRE before selecting a menu item. The first
87 lines use ANTIC E. The lettering and credits use ANTIC F. The display
list switches to a fresh 4 KB bank on line 100. An XEX INIT segment uses
$5000 through $7150 before the game loads its own graphics there.
Run python3 standard/opening_test.py from full after building to exercise
early and delayed FIRE in both editions. The PNG is a palette approximation of the 200 artwork lines.

## 130XE Enhanced Edition

Run ./build-xe.sh in this directory. The output is offrace-xe.xex.
Use a PAL 130XE-compatible 128 KB memory configuration with BASIC off,
standard GTIA and a direct XEX loader that supports INIT segments.
In the original repository ./run.sh -Xe chooses the 128 KB Altirra profile.
Use offrace-xl.xex on a 64 KB machine. The XE release assumes extended RAM.

The loader parks terrain code, course layouts and 48 scaled and aligned
sprite variants in the first 16 KB XE bank. PORTB $E3 selects the bank for
CPU access while ANTIC keeps reading main RAM. XECALL restores PORTB.
The masked blitter caches one sprite in $1F50 and $9550. The boot title
and race overwrite the staging areas. Two more banks hold the four trucks. The fourth remains free.

Each course has four distinct 16-section legs. Logs launch the truck at
24 mph or above, with longer jumps from 48 mph. Mud halves entry speed
and limits acceleration, with a shorter penalty with mud tyres.
Ice produces a short lateral slide. Potholes slow the truck without
damage below 32 mph. Rocks damage tyres and barriers damage the radiator.
Potholes target tyres below 56 mph and the gearbox from 56 mph.
On Amateur the Highlander takes 1 point from 36 mph, 2 from 50 and
3 from 65. Armour, difficulty and quick fixes modify the cost within
1–3 points. Beginner takes none.

Fast deep mud (50 mph) costs one electrical point. Every second jump
launched at 56 mph or faster costs one tyre point on landing. Every
third side scrape from 55 mph on Amateur, or second from 44 on higher
levels, costs one engine point. Roadside driving at 16 mph or faster
for 75 continuous grounded updates costs one point, alternating oil and
engine. Short excursions reset when back on the road. Run
python3 standard/wear_test.py xe from full to verify damage and digits.
These are tuning choices for this port. Jump height is visual and doesn't grant immunity.

From full run python3 standard/xe_test.py xe, python3 drive.py xe and
python3 standard/xe_preview.py xe. The preview seeds the distance, truck
speed, position and rank before approaching the first Baja log. The
headless machine models CPU bank switching but not precise ANTIC timing.

### Enhanced XE race

Use ./start-128.sh in the original checkout, or load offrace-xe.xex with
BASIC disabled on a PAL 130XE. Hold FIRE to accelerate.
The chequered start and finish lines span the road from edge to edge.
Run python3 standard/rival_test.py xe or xl from full to check rival colours, projection and contact.
The further truck previews the next overtake and the
nearer driver handles contact. The two share a distance model.

Thirteen profiles remap the 42 road rows and the 64 object depths.
The skyline stays fixed. Uphill acceleration is slower, and descents
help acceleration below 53 mph. Each truck has five steering poses,
two tyre and suspension phases and four horizontal alignments. The
front end uses the original DOS title image. The default 64 KB build
retains its own handling and graphics.

A part reading 5/9 or above now affects its own system. Engine damage
slows acceleration and produces exhaust smoke. Tyres reduce steering
response. A damaged radiator builds heat under sustained throttle above
45 mph. Lift off to cool it. Faulty electrics dim the road highlights
intermittently from dusk. Oil trouble causes drag near maximum speed.
Gearbox damage lengthens shifts and at 7/9 limits the truck to third gear.
Repair at a checkpoint by pressing Space or straight Down while the free
service notice is visible. Refuelling remains automatic.

POKEY channels 1 and 2 provide the engine and exhaust. Channel 3 carries
surface and impact noise. Channel 4 adds shift, braking, mud and landing
sounds. The four engines have different secondary pitches.

From full run python3 standard/enhanced_test.py xe for the sprite, road,
damage and sound checks. The cycle sample sums the race subroutines plus
a fixed allowance for dispatch. It forces cold pose and terrain caches.
It excludes display DMA, interrupts and waiting for refresh and cannot
establish frame rate on hardware. Run python3 standard/enhanced_preview.py
xe to record a silent GIF of six seeded driving scenes. Course, position,
model, time, speed and opponent spacing are set between scenes.
