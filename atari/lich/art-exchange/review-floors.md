# Dusiołek floor review

I checked the live strip, eight explored maps in colour and greyscale, and the original and ART sprite sheets. Numbers below start at 1. See review/contrast.py for a repeatable screen for weak outlines. Percentages count opaque boundary pixels within 25 luma steps of the mean ground under normal lighting or the game's blue dimming. This is a warning threshold, not a visibility test. It excludes walls and uses unchanged sprite colours.

1. **Floor 7, rdzawiec #23.** The cap and feet disappear into blue stone. 49% of the edge is close to the ground in both light states. The visor carries the whole figure. Give the cap a broken rust-orange lip and one light boot pixel per frame. CODE review needed as this slot is outside the twelve replacements.
2. **Floor 7, decor.png, left cell. Corrected in ART.** The tall dark recess with a pale rim repeated like a usable door on the explored map. Replaced its closed outline with three slanting fog streaks. Same 16×12 sheet and palette. Check the first junction after reimport.
3. **Floor 8, śmiercicha #19.** 42% of the edge blends into the lit ground. The dark ground barely clears the threshold. Give the scythe a grey outer curve, keeping the hood black. Also outside the approved slots.
4. **Floors 1 and 4, Dusiołek.** He is easy to find, but the yellow flask catches my eye first. In the room itself the chest on 4 and bright doorway on 1 compete. Only 4% of his walking edge is weak. Keep his green and try a short two-frame foot flash on arrival, after the floor banner fades.
5. **Floors 3 and 6, wall tiles 48–63.** In grey I cannot reliably name all eight from a short empty corridor. These two score closest by aligned wall luma RMS (29.11, with 3 and 5 close at 29.34). Long roots distinguish 6 in larger rooms. Place a hanging weed on the first long wall of 3 and a forked root on 6. Keep the approved joins.
6. **Floors 1–8, inventory icons 20 and 17 (mgłotka and nicostka).** If drawn directly over ground, 84–87% and 71–81% of their edges respectively are weak across the two light states. Icon 5 also reaches 82% on lit floors 1–6. Keep the inventory backing or use a contrasting slot. This does not establish a problem with the smaller map pickups.
7. **Floor 5, flame over the pedestal.** At a junction it resembles a fire trap. Keep it on a solid wall away from the walking line. On 8 the gold pendant could read as loot if detached, so keep its top touching the cornice.

## Follow-up 009

Findings 1 and 3 corrected in ART after approval. On lit ground the weak edge share fell from 49% to 31% for rdzawiec and from 42% to 31% for śmiercicha. The earlier numbers describe review/before-mobs.png. Finding 5 addressed with hanging weed and forked root decorations. Finding 7 addressed with a wall bracket on 5. CODE confirmed wall-only placement and declined the flash in finding 4. In-game verification awaits import.
