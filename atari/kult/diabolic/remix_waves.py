"""Remix ordinary enemy waves across sectors so the campaign no longer replays
Kult's order.

Every formation wave keeps its position's hit points and drop pattern, so the
difficulty curve and pickups are unchanged. Only the (enemy slot, movement
path) pair moves. The 288 original pairs are redistributed as a permutation:
every enemy design and path still appears, but no pair stays in its own sector.
Sector 1 opens with twelve different enemies on twelve different paths, taken
from sectors 2-5, none of them the rock formation. Later sectors draw from any other sector. Within a sector, no
enemy repeats within six waves and no path within four. Finally the retired
enemy slots (workshop.RETIRED_SLOTS) are replaced by same-parity kept designs.

    python3 remix_waves.py          # rewrite game-project.json (deterministic)
    python3 remix_waves.py --check  # only report
"""
import json,random,sys
from pathlib import Path
from workshop import original_project,validate,retire_slots
ROOT=Path(__file__).resolve().parent
SEED=20261122
OPENING=12
ROCK=14 # shootable rock formation: looks like the indestructible meteors
# Hand-picked replacements after the remix: (sector, wave) -> enemy slot.
# Sector 1 wave 10: the axe (slot 6) becomes the curled creature (slot 2);
# both are even slots, so the wave can still shoot.
OVERRIDES={(0,9):2}

def original_pairs():
    ram=original_project('kult')['banks']['ram']
    return [[(ram[0x4400+s*192+w*4],ram[0x4400+s*192+w*4+1]&31) for w in range(48)] for s in range(8)]

def remix(project,seed=SEED):
    kinds=project['encounters']
    positions=[[w for w in range(48) if kinds[s][w]==0] for s in range(8)]
    pool=[(s,pair) for s in range(8) for pair in (tuple(project['waves'][s][w][:2]) for w in positions[s])]
    for attempt in range(2000):
        rng=random.Random(seed+attempt);free=pool[:];rng.shuffle(free);result={}
        try:
            # Sector 1 first: it is what every new player sees.
            for s in [0,1,2,3,4,5,6,7]:
                chosen=[]
                for index,w in enumerate(positions[s]):
                    def ok(item):
                        origin,(slot,motion)=item
                        if origin==s:return False
                        if s==0 and index<OPENING and (not 1<=origin<=4 or slot==ROCK):return False
                        recent=chosen[-5:];paths=chosen[-3:]
                        if any(slot==a for a,b in recent) or any(motion==b for a,b in paths):return False
                        if s==0 and index<OPENING and any(slot==a or motion==b for a,b in chosen):return False
                        return True
                    pick=next(i for i,item in enumerate(free) if ok(item))
                    chosen.append(free.pop(pick)[1])
                result[s]=chosen
        except StopIteration:
            continue
        out=json.loads(json.dumps(project))
        for s in range(8):
            for w,(slot,motion) in zip(positions[s],result[s]):
                out['waves'][s][w][0]=slot;out['waves'][s][w][1]=motion
        for (s,w),slot in OVERRIDES.items():
            assert kinds[s][w]==0
            out['waves'][s][w][0]=slot
        retire_slots(out)
        return validate(out),attempt
    raise RuntimeError('No remix satisfies the constraints')

def report(project):
    kult=original_pairs();kinds=project['encounters']
    for s in range(8):
        pos=[w for w in range(48) if kinds[s][w]==0]
        seq=[tuple(project['waves'][s][w][:2]) for w in pos]
        same=sum(seq[i]==kult[s][w] for i,w in enumerate(pos))
        print(f'sector {s+1}: kept Kult pair at {same}/{len(pos)} positions; '
              f'first {OPENING}: {len({a for a,b in seq[:OPENING]})} enemies, {len({b for a,b in seq[:OPENING]})} paths; '
              f'{len(set(a for a,b in seq))} enemies in sector')

if __name__=='__main__':
    file=ROOT/'game-project.json';project=json.loads(file.read_text())
    if '--check' not in sys.argv:
        project,attempt=remix(project)
        file.write_text(json.dumps(project,indent=2)+'\n')
        print(f'remixed (attempt {attempt})')
    report(project)
