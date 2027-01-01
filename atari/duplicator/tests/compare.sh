#!/bin/sh
# compare.sh ENGINE_DIR SEED GAMES: random games in the model and in the official PuzzleScript engine
cd "$(dirname "$0")/.." || exit 1
t=$(mktemp -d); trap 'rm -r "$t"' EXIT
bin/model random "$2" "$3" > "$t/games"
bin/model play < "$t/games" > "$t/model"
node tests/engine.js "$1" < "$t/games" > "$t/engine" || exit 1
python3 - "$t" <<'P'
import sys
bad = 0
A, B = (open(f'{sys.argv[1]}/{n}').read().splitlines() for n in ('engine', 'model'))
assert len(A) == len(B)
for a, b in zip(A, B):
    if a != b:
        bad += 1
        a, b = a.split(), b.split()
        k = next((i for i in range(2, min(len(a), len(b))) if a[i] != b[i]), 0)
        if bad < 4:
            print('level', a[0], 'path', a[1][:k - 1])
            if len(a[k]) == len(b[k]) == 187:
                for y in range(11):
                    print(' ', (a[k - 1][y * 17:y * 17 + 17] if k > 2 else '').ljust(17), a[k][y * 17:y * 17 + 17], b[k][y * 17:y * 17 + 17])
            else: print(a[k][:20], b[k][:20])
print(f'{len(A) - bad} of {len(A)} games equal')
sys.exit(bool(bad))
P
