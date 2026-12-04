# Selected ability recharge

The former blank top strip now contains three equal 84-pixel panels: Time,
Shield, Bomb. Keys 1, 2 and 3 select Time, Shield and Bomb directly; Tab cycles
the selection once per key press. Only the selected item recharges; switching
preserves each item's partial progress.

A fire-button click changes weapons as soon as the button is released. Holding
fire shoots, as in the native game. Button 2 or 3 of a two-button joystick
(POT0/POT1), or joystick 2's fire, uses the selected item once per press; see
the README's *Controls* for the detection rules. Items cannot be used while the
pilot is dead. The existing Z/X/C, Space and Shift shortcuts remain available
for Time, Shield and Bomb respectively.

Recharge uses active PAL display frames. During Time slow, it advances at
one-third speed with the hazards; click detection remains at normal speed.
At normal speed, based on a wave of about nine seconds:

| Item | Full recharge | Nominal waves |
| --- | --- | --- |
| Time | 675 frames / 13.5 seconds | 1.5 |
| Shield | 1350 frames / 27 seconds | 3 |
| Bomb | 2250 frames / 45 seconds | 5 |

A full bar adds one item, then starts again. All inventories retain their
nine-item limit and original starting stock of three. At capacity the bar displays full
and recharge pauses. Pause/death do not earn charge. New Game resets selection
and progress; stage changes and respawning retain them.

The top display uses sixteen hires bitmap lines plus four blank lines above and
below. Its total height remains 24 scanlines, so enemy/star raster timing and
collision coordinates do not change. The three panels are drawn only when the
selection, counts or visible progress change.

Memory: bitmap $4C50–$4E4F; state/cache $4E50–$4E74; controller $CE00–$CFFF;
HUD renderer $E380–$E45F. The title bitmap compressor asserts that its data ends
before $CE00. The new bitmap/state gap is explicitly included in the RLE loader.

Verification: `test_abilities.py` exercises rates, caps, Tab and 1/2/3 selection,
weapon clicks, second buttons with both pot wirings, joystick 2 fire, the
release-first rule, holding fire, empty inventories, pause/death, interrupt
safety, panel write bounds and ANTIC timing. `verify-emulator.ps1 -CheckAbilities`
exercises the actual fire, Tab and joystick 2 input sites, consumption and Time
recharge in Altirra.
