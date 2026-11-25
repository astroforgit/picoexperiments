# Praxis Fighter X · stock Atari XL/XE

Load `praxis-standard.xex` on a 64 KB Atari XL/XE with GTIA, ANTIC and one POKEY. The executable uses standard Atari graphics and audio on PAL or NTSC.

## Launch from WSL

Run `./run.sh` in this directory to open the included executable in Altirra with a stock PAL 800XL profile. Use `./run.sh -Ntsc` for NTSC.

## Controls

- Tap the number **2** on the title screen or during play to try the walker boss. Tap it again to leave. After victory or game over, practice returns automatically to the title or your suspended run. Practice has its own lives and score.
- Joystick port 1 moves the fighter. Hold fire for a three-way spread.
- Hold Shift or port 1 button 2/3 on a compatible joystick to focus and charge. The port 2 trigger also works. Release at full charge to strike an aligned enemy. Keep the extra joystick buttons released during startup for polarity detection.
- White rounds are incoming. The lower strip shows score, remaining ships and charge. After game over or victory, release and press fire to fly again.

## Stock-machine changes

The stage uses the cartridge’s 351 combat entries and the VBXE adaptation’s movement, scoring, collision and POKEY sound effects. Eight simultaneous enemies share a pool of 48 hostile bullets. The fighter can have 12 shots in flight. The walker layers a slow seven-way fan, crossing wing fire, and three-shot bursts aimed at the fighter. The firing point of the fan sweeps across the hull. The three layers travel at one, two and three vertical pixels per update. Enemies arriving while all eight slots are occupied may be skipped. The walker waits for an available slot.

The renderer uses narrow ANTIC mode 5 with a separate status strip. It swaps two screen and character banks in vertical blank. Empty cells reuse prebuilt projectile shapes. When objects overlap, the renderer modifies a private copy of the cell so both trajectories stay visible. The fighter uses two GTIA player planes and remains independently positioned within the playfield. Four hand-drawn enemy silhouettes fly against a black field with six dim stars. Bright white marks incoming rounds. The cannon, charged weapon, impacts, explosions and loss of a ship each have a short sound effect.

Normal launches and restarts show the Grand Prix 3–2–1–START cards with their countdown beeps. Each card lasts about 0.9 seconds on PAL and NTSC. Boss practice starts immediately. Speed Maza supplies the title and gameplay music. Combat sounds take priority on their POKEY channels. The stars and enemy accents pulse with the music while incoming rounds stay white.

## Build

Run `./build.sh` with MADS on the path, or set `MADS` to the assembler executable. The normal build uses the included graphics and encounter tables. It also reads `combat.asm`, `combat-state.asm` and `sound.asm` from the sibling `praxis-fighter-x` directory and the tracker player and music from `../speed/grandprix/data`. Regenerating the countdown lettering uses `../speed/grandprix/grandprix.asm`.

In the full project, `./build.sh --regenerate` rebuilds stock art and tables from the extracted cartridge assets with Python and Pillow. The stock and VBXE executables are separate build targets.

## Verification

`tools/verify.sh /path/to/atari800/src /path/to/xl-os.rom` runs the stock XEX under libatari800, including ANTIC and player DMA. It exercises the controls, refills all projectile slots with seven heavy enemies and the walker on screen, and counts completed display presentations over 120 video frames. It then plays the whole encounter sequence with a protected test pilot and checks victory, death and restart. The OS ROM and emulator are supplied by the tester.
