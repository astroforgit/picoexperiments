# MOTHERFUCKERS · stock Atari XL/XE

Load `praxis-standard.xex` on a 64 KB Atari XL/XE with GTIA, ANTIC and one POKEY. The executable uses standard Atari graphics and audio on PAL or NTSC.

## Launch from WSL

Run `./run.sh` in this directory to open the included executable in Altirra with a stock PAL 800XL profile. Use `./run.sh -Ntsc` for NTSC.

## Title menu

Press **M** to toggle music or **B** to toggle blinking while keeping the music playing. The title ship’s engines and launch underline pulse when both options are on. Press **D** to choose the starting capacity: Super Easy (50), Very Easy (35), Quite Easy (20), or Easy (10). Press **L** to switch between Lives and Energy Meter. Both lose one point per damaging hit. In Lives mode the ship explodes for eight frames and returns at the starting position with half a second of immunity. In Energy Meter mode the ship stays in place and the bar scales to the selected capacity. Press **C** for Credits. **C** or **Escape** closes the popup. Fire starts the game.

## Controls

The original fighter, Lance interceptor and Manta flying wing are chosen randomly at the start of each run. After 10 seconds without taking damage the fighter changes to the next hull. A second 10-second streak unlocks the third. Damage restarts the unfinished streak. Earned upgrades carry across hits and levels until the run ends. All three hulls share weapons, handling and collision size.
- Joystick port 1 moves the fighter. The three-way cannon fires automatically during play.
- Press the port 1 fire button to activate a one-second shield. A ring surrounds the fighter during that second. The SHIELD field shows a filling bar, seconds remaining and RDY when available. Recharge takes 30 seconds on the starting hull, 25 on the second and 20 on the third. Each upgrade also subtracts five seconds from a recharge already underway. Release and press fire again to use it.
- Hold Shift or port 1 button 2/3 on a compatible joystick to focus and charge. The port 2 trigger also works. Release at full charge to strike an aligned enemy. Keep the extra joystick buttons released during startup for polarity detection.
- White rounds are incoming. The lower strip shows score, remaining ships and charge. After game over or victory, release and press fire to fly again.

## Stock-machine changes

After one minute of active play, the BOSS! card introduces Walker regardless of kills. Every defeated boss gets a YEAAHH!! celebration. After Walker and Gatekeeper, the FIGHT! card then opens another minute of regular enemies, continuing from the next encounter in the stage. The third level ends with Ion. A segmented energy bar above each boss shows its remaining health. Each boss takes about 15 seconds of sustained, aligned primary fire. Each boss opens with eight seconds of its own attack, followed by ten seconds of a randomly selected Pattern Studio preset. Every later phase independently draws from seven equally likely attacks: the original for eight seconds or any of the six presets for ten seconds. The timer starts after the BOSS! card. Enemy bullets and laser warnings clear at each switch. During their original attack, all three bosses target a pilot who spends three seconds within four pixels of the same position on both axes. A dotted warning locks onto the current column for half a second. Move sideways before the beam fires. The final victory screen follows Ion. Running out of lives displays a full-screen GAME OVER card; release and press fire to restart.

Each regular stage repeats three separate waves. The cartridge enemies open with their three-way spreads. A Harp and a Nautilus each fire one stream of thin, four-scanline dashes. Both ships sweep their streams sideways across the field as the bullets descend. Staggered pauses leave gaps to cross. Finally, a fixed ship runs one complete Pattern Studio preset. Successive solo encounters rotate through Classic Rotating Spiral, Blooming Star Flower, Targeted Fan, Harmonic Wavy Rings, Delayed Acceleration Burst, and Curving Swarm Vortex. The rotation carries through boss fights and restarts at Spiral on a new game. The emitter becomes vulnerable after its final burst. Hostile bullets clear on each handoff, and the original spawn sequence resumes where it paused.

The opening minute uses the cartridge’s encounter sequence and the VBXE adaptation’s movement, scoring, collision and POKEY sound effects. Eight simultaneous enemies share a pool of 48 hostile bullets. The fighter can have 12 shots in flight. The walker layers a slow seven-way fan, crossing wing fire, and three-shot bursts aimed at the fighter. The firing point of the fan sweeps across the hull. The three layers travel at one, two and three vertical pixels per update. Enemies arriving while all eight slots are occupied may be skipped. Gatekeeper alternates crests and troughs at a common fall speed. A four-lane opening shifts by at most two lanes between waves. Ion locks a dotted warning on your column before firing a solid beam, while its wing guns weave a slow sine ribbon and a fast cosine ribbon. Their vertical speeds are one and three pixels per update, and their launch positions oscillate. Gatekeeper’s curtain height follows a cosine arc. Ordinary enemies alternate single shots and split salvos, and guns suppress launches close to the pilot.

The renderer uses narrow ANTIC mode 5 with a separate status strip. It swaps two screen and character banks in vertical blank. Empty cells reuse prebuilt projectile shapes. When objects overlap, the renderer modifies a private copy of the cell so both trajectories stay visible. The fighter uses two GTIA player planes and remains independently positioned within the playfield. Six hand-drawn enemy silhouettes fly against a black field with six dim stars. Bright white marks incoming rounds. The cannon, charged weapon, impacts, explosions and loss of a ship each have a short sound effect.

Normal launches and restarts show a single flashing FIGHT! card with a launch beep. It lasts about 0.9 seconds on PAL and NTSC. Each boss entrance uses a matching BOSS! card. The title, enemy waves and bosses share the title theme starting at its former 0:15 cue. The underline below FIRE / LAUNCH pulses with the music. Combat plays one effect at a time on the quietest available POKEY channel. The two-frame cannon sound yields whenever all four music channels are above volume 2. During play, percussion accents triggers brief violet screen flashes. Incoming rounds turn dark during each flash for contrast. The FIGHT! card cycles through Grand Prix’s original bright and dark palettes every two frames.

## Build

Run `./build.sh` with MADS on the path, or set `MADS` to the assembler executable. The normal build uses the included graphics and encounter tables. It also reads `combat.asm`, `combat-state.asm` and `sound.asm` from the sibling `praxis-fighter-x` directory and the tracker player and music from `../speed/grandprix/data`.

In the full project, `./build.sh --regenerate` rebuilds stock art and tables from the extracted cartridge assets with Python and Pillow. The stock and VBXE executables are separate build targets.

## Verification

`tools/verify.sh /path/to/atari800/src /path/to/xl-os.rom` runs the stock XEX under libatari800, including ANTIC and player DMA. It exercises the controls, refills all projectile slots with seven heavy enemies and the walker on screen, and counts completed display presentations over 120 video frames. It then plays the whole encounter sequence with a protected test pilot and checks victory, death and restart. A second test pilots the actual game through all three levels at heights 84, 100 and 112 on PAL and NTSC. It projects visible threats 32 updates ahead and changes horizontal input at most once every four updates. All six runs must win without shielding or losing a life. The OS ROM and emulator are supplied by the tester.

## Music player

Open `music-player/index.html` in a browser to audition music-only PAL recordings from the game. Choose a cue and click the waveform or a named section to seek. Loop as in game repeats from the marked loop point.
