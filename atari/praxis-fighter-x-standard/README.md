# MOTHERFUCKERS · stock Atari XL/XE

Load `praxis-standard.xex` on a 64 KB Atari XL/XE with GTIA, ANTIC and one POKEY. The executable uses standard Atari graphics and audio on PAL or NTSC.

## Launch from WSL

Run `./run.sh` in this directory to open the included executable in Altirra with a stock PAL 800XL profile. Use `./run.sh -Ntsc` for NTSC.

## Title menu

Press **M** to toggle music or **B** to toggle blinking while keeping the music playing. The title ship’s engines and launch underline pulse when both options are on. Press **D** to choose the starting capacity: Super Easy (50), Very Easy (35), Quite Easy (20), or Easy (10). Press **L** to switch between Lives and Energy Meter. Both lose one point per damaging hit. In Lives mode the ship explodes for eight frames and returns at the starting position with half a second of immunity. In Energy Meter mode the ship stays in place and the bar scales to the selected capacity. Press **C** for Credits. **C** or **Escape** closes the popup. Fire starts the game.

## Controls

- Joystick port 1 moves the fighter. The three-way cannon fires automatically during play.
- Press the port 1 fire button to activate a one-second shield. A ring surrounds the fighter during that second. The bright mark at the right edge of the HUD returns after 30 seconds of active play, measured from activation. Release and press fire again to use it.
- Hold Shift or port 1 button 2/3 on a compatible joystick to focus and charge. The port 2 trigger also works. Release at full charge to strike an aligned enemy. Keep the extra joystick buttons released during startup for polarity detection.
- White rounds are incoming. The lower strip shows score, remaining ships and charge. After game over or victory, release and press fire to fly again.

## Stock-machine changes

After one minute of active play, the BOSS! card introduces Walker regardless of kills. Every defeated boss gets a YEAAHH!! celebration. After Walker and Gatekeeper, the FIGHT! card then opens another minute of regular enemies, continuing from the next encounter in the stage. The third level ends with Ion. A segmented energy bar above each boss shows its remaining health. Each boss takes about 15 seconds of sustained, aligned primary fire. All three bosses target a pilot who spends three seconds within four pixels of the same position on both axes. A dotted warning locks onto the current column for half a second. Move sideways before the beam fires. The final victory screen follows Ion. Running out of lives displays a full-screen GAME OVER card; release and press fire to restart.

The opening minute uses the cartridge’s encounter sequence and the VBXE adaptation’s movement, scoring, collision and POKEY sound effects. Eight simultaneous enemies share a pool of 48 hostile bullets. The fighter can have 12 shots in flight. The walker layers a slow seven-way fan, crossing wing fire, and three-shot bursts aimed at the fighter. The firing point of the fan sweeps across the hull. The three layers travel at one, two and three vertical pixels per update. Enemies arriving while all eight slots are occupied may be skipped. Gatekeeper drops alternating-speed bullet curtains with a moving gap. Ion locks a dotted warning on your column before firing a solid beam, with drifting wing shots alongside it.

The renderer uses narrow ANTIC mode 5 with a separate status strip. It swaps two screen and character banks in vertical blank. Empty cells reuse prebuilt projectile shapes. When objects overlap, the renderer modifies a private copy of the cell so both trajectories stay visible. The fighter uses two GTIA player planes and remains independently positioned within the playfield. Six hand-drawn enemy silhouettes fly against a black field with six dim stars. Bright white marks incoming rounds. The cannon, charged weapon, impacts, explosions and loss of a ship each have a short sound effect.

Normal launches and restarts show a single flashing FIGHT! card with a launch beep. It lasts about 0.9 seconds on PAL and NTSC. Each boss entrance uses a matching BOSS! card. The title, enemy waves and bosses share the title theme starting at its former 0:15 cue. The underline below FIRE / LAUNCH pulses with the music. Combat plays one effect at a time on the quietest available POKEY channel. The two-frame cannon sound yields whenever all four music channels are above volume 2. During play, percussion accents triggers brief violet screen flashes. Incoming rounds turn dark during each flash for contrast. The FIGHT! card cycles through Grand Prix’s original bright and dark palettes every two frames.

## Build

Run `./build.sh` with MADS on the path, or set `MADS` to the assembler executable. The normal build uses the included graphics and encounter tables. It also reads `combat.asm`, `combat-state.asm` and `sound.asm` from the sibling `praxis-fighter-x` directory and the tracker player and music from `../speed/grandprix/data`.

In the full project, `./build.sh --regenerate` rebuilds stock art and tables from the extracted cartridge assets with Python and Pillow. The stock and VBXE executables are separate build targets.

## Verification

`tools/verify.sh /path/to/atari800/src /path/to/xl-os.rom` runs the stock XEX under libatari800, including ANTIC and player DMA. It exercises the controls, refills all projectile slots with seven heavy enemies and the walker on screen, and counts completed display presentations over 120 video frames. It then plays the whole encounter sequence with a protected test pilot and checks victory, death and restart. The OS ROM and emulator are supplied by the tester.

## Music player

Open `music-player/index.html` in a browser to audition music-only PAL recordings from the game. Choose a cue and click the waveform or a named section to seek. Loop as in game repeats from the marked loop point.
