# 309 bytes of main program space for Dusiołek

Measured on a private git archive of 3c6c9e5a, under atari/lich. Run patch -p1 < art-exchange/memory/01-entity.patch from there, similarly for any of the others. All six apply independently, in any order. Keep the low RAM reservations below when adding features.

| Patch | Bytes saved | Main end | Loader end | New RAM in use | Safety check |
|---|---:|---|---|---|---|
| Baseline | 0 | $8FD9 | $8F9B | — | clean build |
| 01 entity | 119 | $8F62 | $8F24 | $1D00–$1D76 | rl_j is $1D22, safely inside a page for indirect JMP. cl_opt keeps four bytes and every word keeps both halves. |
| 02 level | 73 | $8F90 | $8F52 | $1D80–$1DC8 | pm_list keeps NENT entries for both place_mob and vault_fill. No shared temporary storage. |
| 03 items | 59 | $8F9E | $8F60 | $1E00–$1E3A | gd_pool retains 32 slots for depth selection, altar and anvil. os_p remains two bytes. |
| 04 windows | 29 | $8FBC | $8F7E | $1E40–$1E5C | Only zero workspace moved. Pointer pairs remain contiguous and HUD sentinels keep their original initializers. |
| 05 text | 15 | $8FCA | $8F8C | $1E60–$1E6E | String and cache counters are separate from cache keys. Default ink and shadow are untouched. |
| 06 util | 14 | $8FCB | $8F8D | $1E70–$1E7D | RNG result bytes and multiply temporaries retain distinct addresses and order. The random algorithm is unchanged. |
| Combined | 309 | $8EA4 | $8E66 | as above | 348 bytes before $9000 |

## Measurement and caller checks

Each patch was applied alone with zero fuzz and built with ./build.sh, then reversed. The combined build was made separately. Missions ended at $9F6F in every build. The XEX fell from 117902 to 117593 bytes. The loading and main savings overlap and must not be added together.

I checked all 197 relocated symbol addresses against both MADS label lists. All were originally in $2000 through STAGE_CODE-1, outside the mission overlay. Only zero data definitions became absolute equates. Existing instructions, register and flag contracts, stack use, and caller interfaces are unchanged. No copy or clearing loop was added. clear_ram at lich.asm 536–546 already zeros $0400–$1FFF before play. TC_END is $1CA4. The reservations use gaps above it and finish below $2000. Each patch checks the cache boundary and its own end at assembly time. Reserve the complete range $1D00–$1E7F for these blocks, including the growth gaps. This trades otherwise idle low RAM for main segment capacity.

## Combined regression tests

- tools/test_quests.py started once, all eight parts passed including three visitors.
- tools/test_containers.py, test_intro.py, test_junk.py and test_scenery.py passed. These include all eight scenery sets, six intro pages, and the item and event windows.
- tools/test_abilities.py requires an ability argument. With blink, its stock legacy fixture fails on both baseline and patched builds before execution. Its intro and win lines exceed the limits, then three quest strings are missing. In separate throwaway copies only, I added these two lines immediately after g = LD.default_game() in the test fixture.

      g['windows'].update(ml_intro=['^test'],ml_win=['^win'])
      g['texts'].update(s_q_ready='ready',s_q_wrong='wrong',s_q_locked='locked')

  The adapted blink test ran ten turns on each build. Both logs and the turn-four screenshot were byte-identical. Other ability cases were not tested. No test fixture change is in these patches.

## Rejected options

Moving the HUD's nonzero defaults would require initialization code. Aliasing pm_list and gd_pool would add a lifetime dependency across mission and item routines. Replacing indexed tile tables with arithmetic would add work inside drawing or map loops. Shortening branches near the range limit would be fragile as the game grows.
