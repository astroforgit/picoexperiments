# Into the Dark — alternate arcade opening

From diabolic, with MADS on PATH or the MADS environment variable set, run

    python3 cinematic.py kult-cinematic-directors.xex
    python3 -m unittest test_cinematic
    python3 cinematic_preview.py preview.mp4

The optional preview uses NumPy and FFmpeg and also writes a looping GIF.
Its synth audio is for the MP4 only. The game retains its own sound effects.

The alternate XEX leads directly into the game from kult-diabolic-nointro.xex.
Build again after changing the game. The intro uses detailed fighter and Kraken
frames from cinematic_ink.py (art/jet.1bpp and art/void.1bpp) and the title from title-art.bin.
Export editable sheets or rebuild with the returned EDIT directory using

    python3 cinematic_art.py GrafX2-Cinematic.zip
    python3 cinematic_art.py edited.xex --art EDIT
    python3 cinematic_art.py edited.mp4 --art EDIT

Use the new 104-pixel-wide cells for both sprites. Fire or Esc skips playback. The loader must still
read all segments. Use a fast XEX loader for smooth transitions between
batches. Slow SIO will pause the animation and increase loading time.

The 6502 player alternates two 320 × 160 screens at $3000 and $5000. Each
batch at $7400 contains runs of changed bytes relative to the same buffer
two frames earlier. A run contains a byte count, a little-endian destination
and literal bytes. Zero ends a frame and a second zero ends the batch.
The player targets four PAL ticks per frame. The tests execute the INIT
routines using py65 and read back the pixels through the ANTIC display lists.
They do not emulate real disk timing or the complete Atari OS.
