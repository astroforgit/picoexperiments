# Difficulty

Select **Options → Difficulty** on the Atari title screen. Fire/Return cycles
Easy, Normal, Hard. Easy is selected when loading the XEX; the choice persists
between games until the emulator reloads it. Sound and Back remain separate
menu entries. Changing a selection only redraws the affected menu rows.

| Setting | Easy | Normal | Hard |
| --- | --- | --- | --- |
| Wave enemy HP | 1 | Original 4 → 2; other HP → 1 | Original wave HP |
| Subboss HP (current project) | 16 | 32 | 32 |
| Main boss HP | 50 | 100 | 100 |
| Extra-life pickup patterns | 7 of 32 | 3 of 32 | None |
| Ordinary/mixed enemy shooting | Off | On | On |
| Boss action/projectile updates | 6 of 7 updates | Every update | Every update |
| Laser warning | 63 PAL frames | 50 PAL frames | 50 PAL frames |
| Dedicated meteor/boss rock lanes | 6 | 8 | 8 |

Extra lives use a heart inside a circular pickup and raise total lives to a
maximum of 9. They replace one existing drop in eligible patterns, so ordinary
waves still award at most two items. Rare bomb drops are preserved. Empty drop patterns remain empty. The
mixed encounter keeps its existing two rocks and six enemy ships. Meteor
invulnerability is unchanged.

Player movement, player bullets, weapon damage, consumable capacity (9), and
Time/Shield/Bomb recharge are unchanged. Time slow composes with Easy pacing;
it still leaves the player and player bullets at normal speed.

`game-project.json` retains the original HP data. Native loading applies the
selected difficulty, so Hard preserves the previous gameplay settings. The web
wave editor's stored HP and its existing simulation are unchanged by this native
menu setting.

Implementation uses six unused star-table tails, excluding visible star rows.
The native loader restores these helpers in its second pass. Tests execute the
shipped 6502 code for HP, pickup allocation, pacing, collisions, meteor draining,
menu navigation and star-table isolation. Historical trajectory regression
fixtures explicitly select Hard.
