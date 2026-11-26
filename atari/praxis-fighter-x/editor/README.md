# Praxis Fighter X wave editor

Open the bundled praxis-wave-editor.html in a desktop browser. All assets and the game template are embedded. Save project writes editable JSON. Export Atari XEX writes a playable custom copy.

Select a wave and a spawn, then choose a compiled enemy profile, adjust its scroll trigger or entry offsets, or drag its stage marker. New wave and Clone wave use available spawn slots. Each project supports 369 entries. The initial 353 entries are grouped by consecutive profile and scroll gap for editing. Health applies across the selected profile. Hull replacements apply to all spawns of an enemy type and scale into its existing sprite poses. Bosses use the original movement, weapons and multipart logic. The inspector preserves the midboss and walker required for stage progression.

The art folder contains indexed transparent PNGs. Regular hulls are 24 by 24 pixels and boss hulls are 48 by 48 pixels. The PNG palette is embedded; its transparent index is zero. Use the individual images for future enemy designs.

After running the normal game build, run `python3 editor/build_editor.py praxis-wave-editor.html` from the port directory. The editor builder assembles a temporary template with sixteen extra spawn slots and embeds it in the standalone HTML.
