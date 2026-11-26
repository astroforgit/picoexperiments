# Praxis Fighter X wave editor

Open the bundled praxis-wave-editor.html in a desktop browser. All assets and the game template are embedded. Save project writes editable JSON. Export Atari XEX writes a playable custom copy.

Select a wave and a spawn, then choose a compiled enemy profile, adjust its scroll trigger or entry offsets, or drag its stage marker. New wave and Clone wave use available spawn slots. Each project supports 369 entries. Continue in an exported game replays the last entered wave, including a custom wave. Multipart bosses restart together. The initial 353 entries are grouped by consecutive profile and scroll gap for editing. Health applies across the selected profile. Hull replacements apply to all spawns of an enemy type and scale into its existing sprite poses. Bosses use the original movement, weapons and multipart logic. The inspector preserves the midboss and walker required for stage progression.

The art folder contains indexed transparent PNGs. The hangar lists the cartridge original first, followed by Salvage and Abyss variants at the original dimensions for each of the 12 types. Browse enemy type to inspect an alternative without changing the selected spawn. Cartridge original restores the cartridge fighter across all scripts, while Restore wave defaults brings back the shipped wave variations. The earlier general-purpose hulls use 24- or 48-pixel square canvases. The PNG palette is embedded; its transparent index is zero. Use the individual images for future enemy designs.

After running the normal game build, run `python3 editor/build_editor.py praxis-wave-editor.html` from the port directory. The editor builder assembles a temporary template with sixteen extra spawn slots and embeds it in the standalone HTML.
