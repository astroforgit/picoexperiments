// Stage a real map approach, then use joystick input alone for each crossing.
const assert = require('node:assert/strict');
const {loadGame} = require('./campaign_replay.cjs');

async function test() {
  const {machine,labels,read} = await loadGame();
  const levels = JSON.parse(read('nexus/levels.json'));
  const order = [5,4,0,1,2,3];
  const names = ['Raven','Bat','Spikes'];
  const ram = machine.m;
  const word = (address,value) => {
    ram[address] = value;
    ram[address+1] = value >> 8;
  };
  while (machine.pc !== labels.update) machine.step();
  const initial = ram.slice();
  const seen = new Set();
  for (const [zone,area] of order.entries()) {
    const objects = levels[area].filter(row => row[0] >= 64);
    for (const [index,[kind,col,row]] of objects.entries()) {
      if (kind < 91) continue;
      seen.add(kind);
      const x = (col-1)*8;
      const floor = row*8 + (kind === 93 ? 0 : 24);
      const direction = zone === 1 ? -1 : 1;
      const start = x - direction*34;
      function cross(jumpAt,phase=64) {
        ram.set(initial);
        ram[labels.zone] = zone;
        word(labels.spawnx,start);
        word(labels.spawny,floor);
        machine.call(labels.load);
        ram[labels.clock60] = phase - 17*index;
        const hp = ram[labels.hp];
        let airborne = false;
        for (let tick=0; tick<65; tick++) {
          const jump = tick >= jumpAt && tick < jumpAt+8;
          machine.keys = (direction > 0 ? 8 : 4) | (jump ? 1 : 0);
          machine.call(labels.update);
          if (tick===0) assert(ram[labels.ground], 'Approach must start on solid ground');
          if (machine.rw(labels.py) < floor) airborne = true;
          if (ram[labels.hp] !== hp || ram[labels.respawn]) return false;
          if (direction*(machine.rw(labels.px)-x) >= 18 && ram[labels.ground])
            return jumpAt === Infinity || airborne;
        }
        return false;
      }
      const walk = cross(Infinity);
      const windows = [];
      for (let tick=1;tick<=28;tick++)
        if (cross(tick)) windows.push(tick);
      const title = names[kind-91] + ' in Area ' + (zone+1) + ' at ' + col + ',' + row;
      console.log(title, 'walk safe:',walk, 'safe jump starts:',windows.join(','));
      assert(!walk, title + ' should punish walking into an active hazard');
      assert(windows.length >= 3 && windows.length < 28, title + ' needs a fair timing window');
      if (kind===93) assert(cross(Infinity,0), title + ' must allow a retracted crossing');
    }
  }
  assert.deepEqual([...seen].sort(),[91,92,93]);
}
test().catch(error => { console.error(error); process.exitCode = 1; });
