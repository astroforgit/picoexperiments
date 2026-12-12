/* Run from any directory after ./build.sh. Optional --web uses the editor's
   Play area endpoint. The fixture contains one joystick byte per game update. */
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const assert = require('node:assert/strict');

async function loadGame() {
  const root = path.resolve(__dirname, '..');
  const read = file => fs.readFileSync(path.join(root, file));
  const labels = Object.fromEntries([...read('gen/nexus.lbl').toString().matchAll(/^al ([\da-f]+) \._(\w+)$/gmi)]
    .map(([, addr, name]) => [name, parseInt(addr, 16)]));
  const atari = read('rumcajs.xex');
  let image = atari;
  if (process.argv.includes('--web')) {
    const response = await fetch('http://127.0.0.1:8743/play', {
      method: 'POST', headers: {'Content-Type': 'application/json'},
      body: JSON.stringify({area: 0, levels: JSON.parse(read('nexus/levels.json'))})
    });
    assert.equal(response.status, 200);
    image = Buffer.from(await response.arrayBuffer());
    assert(image.equals(atari), 'Web playtest differs from the Atari release');
  }
  const Machine = vm.runInThisContext(read('editor/cpu6502.js') + '\n' + read('editor/vbxe.js') + '\nRumcajsMachine;');
  const machine = new Machine(image);
  return {machine,labels,read};
}
module.exports = {loadGame};

async function main() {
  const {machine,labels,read} = await loadGame();
  const inputs = read('tests/campaign.inputs');
  let index = 0, previous = -1, earnedBombs = false;
  const visits = [];
  const readByte = machine.rd.bind(machine);
  machine.rd = addr => {
    if (addr === 0xd300) {
      machine.keys = inputs[index++] || 0;
      const zone = machine.m[labels.zone];
      if (zone !== previous) {
        visits.push(zone + 1);
        previous = zone;
      }
      if (machine.m[labels.bombs] && !earnedBombs) {
        assert.equal(zone, 5, 'Bombs must first be collected in Area 6');
        earnedBombs = true;
      }
      assert.equal(machine.m[labels.respawn], 0, 'Player died during replay');
    }
    return readByte(addr);
  };
  while (index < inputs.length && !machine.m[labels.winning]) machine.frame();
  assert(machine.m[labels.winning], 'Ending did not trigger');
  assert(earnedBombs);
  assert.deepEqual(visits, [3,4,5,6,5,4,3,2,1]);
  console.log('Ending reached with ' + machine.m[labels.hp] + ' heart(s). Areas ' + visits.join(' -> '));
}
if (require.main === module) main().catch(error => { console.error(error); process.exitCode = 1; });
