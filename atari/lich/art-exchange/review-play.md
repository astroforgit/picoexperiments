# Play view in Chrome

I tested a local copy of editor/index.html with headless Chrome and Playwright. I started in Play, checked the keyboard, then used the balance.cjs strategy with playCommand for movement, engine calls for inventory and automatic correct answers. I inspected 26 captured screens. These were automated games, with privileged map knowledge. One win in six does not establish a balance change against the README baseline.

| Seed | Last floor | Turns | Outcome |
|---|---|---|---|
|7919|8|3741|won|
|15838|8|3358|dead|
|23757|4|643|dead|
|31676|2|190|dead|
|39595|4|708|dead|
|47514|3|366|dead|

1. **The reading hint costs a wrong answer.** Seed 7919, floor 4, talk to Gnatosław. In a separate replay on turn 627 I followed the status line “Naciśnij Enter, aby czytać dalej.” It submitted option 1 immediately. Option 2 was correct and confusion went to 4. Show “↑↓ wybierz rym, Enter zatwierdź” whenever answers are on screen. Check the same prompt on floor 7.
2. **Close advances the story.** Embark on floor 1, focus canvas and press Escape on page 1. I got page 2 of 6. The pad advertises C as close. Either close the whole story on Escape/C or explicitly label these as next page during the intro.
3. **Intro spacing and unmatched quotation.** Start in Polish. Page 3 has a space before the comma in “jak żaba ,”. On page 5 the mage opens a quotation that never closes on page 6. Remove the space and close the quote after “posłusznie!”. The six pages fit in my captures.
