// Plays in a real browser: keys, undo, restart, win, colour guide, stale timers.
// PLAYWRIGHT=... CHROME=... node tests/page.js [folder for screenshots]
const { chromium } = require(process.env.PLAYWRIGHT || 'playwright');
const path = require('path'), assert = require('assert'), shots = process.argv[2];
(async () => {
  const b = await chromium.launch(process.env.CHROME ? { executablePath: process.env.CHROME } : {});
  const p = await b.newPage({ viewport: { width: 1000, height: 960 } }), errors = [];
  p.on('pageerror', e => { errors.push(e.message); console.error('page error:', e.message); });
  await p.goto('file://' + path.resolve(__dirname, '../transition.html'));
  await p.waitForTimeout(400);
  const pos = () => p.evaluate(() => { const g = romek.game, i = g.player(); return [i % 26, i / 26 | 0]; });
  const title = () => p.evaluate(() => document.getElementById('level-title').lastChild.textContent);
  const shot = n => shots ? p.screenshot({ path: path.join(shots, n + '.png') }) : null;
  const keys = async s => { for (const c of s) { await p.keyboard.press({ U: 'ArrowUp', D: 'ArrowDown', L: 'ArrowLeft', R: 'ArrowRight' }[c]); await p.waitForTimeout(190); } };
  await shot('title');
  await p.keyboard.press('ArrowRight');
  assert.deepEqual(await pos(), [3, 6], 'nothing moves on the title screen');
  await p.keyboard.press('Enter');
  await keys('RR'); assert.deepEqual(await pos(), [5, 6]);
  await p.keyboard.press('z'); assert.deepEqual(await pos(), [4, 6], 'undo');
  await p.keyboard.press('r'); assert.deepEqual(await pos(), [3, 6], 'restart');
  await p.keyboard.press('z'); assert.deepEqual(await pos(), [4, 6], 'undo of restart');
  await p.keyboard.press('h'); await p.keyboard.press('ArrowRight'); await shot('guide');
  assert.deepEqual(await pos(), [4, 6], 'the colour guide holds the game'); await p.keyboard.press('h');

  await p.evaluate(() => romek.start(0));                 // a held key walks on, then bumps once
  await p.keyboard.down('ArrowLeft'); await p.waitForFunction(() => romek.game.player() % 26 === 1, null, { timeout: 5000 }); await p.waitForTimeout(300); await p.keyboard.up('ArrowLeft');
  assert.deepEqual(await pos(), [1, 6], 'held key');
  await p.evaluate(() => romek.start(0));
  await keys('RRRRUUUL'); assert(await p.evaluate(() => romek.game.won), 'level 1 is won');
  await p.waitForTimeout(700); await shot('win');
  await p.keyboard.press('z'); await p.waitForTimeout(2300);
  assert.equal(await title(), 'Room', 'undo after winning stops the jump to the next level');
  await keys('L'); await p.keyboard.press('r'); await p.waitForTimeout(2300);
  assert.equal(await title(), 'Room', 'restart after winning too');
  await keys('RRRRUUUL'); await p.waitForTimeout(2300);
  assert.equal(await title(), 'Door and Key', 'next level');

  await p.evaluate(() => romek.start(11));                // Swap: dies, wakes up in the body
  await keys('UUU'); await p.waitForTimeout(60); await shot('die'); await p.waitForTimeout(350); await shot('wake');
  await p.waitForTimeout(700); assert.deepEqual(await pos(), [5, 3], 'wakes up in the body');
  await p.evaluate(() => romek.start(14));                // No Escape: goes back to the start
  await keys('UUUUUUUR'); await shot('level15');
  await p.evaluate(() => { romek.start(18); }); await p.waitForTimeout(1700); await shot('level19');
  await p.evaluate(() => romek.start(7));                 // One Key: into the other room
  await keys('LLLRRRRRR'); await p.waitForTimeout(100); await shot('pan'); await p.waitForTimeout(600); await shot('room2');
  await p.evaluate(() => romek.start(9)); await p.waitForTimeout(1700); await shot('level10');
  await p.evaluate(() => romek.start(13)); await p.waitForTimeout(1700); await shot('level14');
  await p.evaluate(() => { romek.start(20); for (const d of 'URRRRRRRRRRRR') romek.step({ U: 'up', R: 'right' }[d]); });
  await p.waitForTimeout(2500); await shot('end');
  assert(await p.evaluate(() => romek.game.won), 'the last level is won');
  await p.reload(); await p.waitForTimeout(300);
  assert.match(await p.textContent('#btn-play'), /level 21/, 'progress is kept');
  assert.deepEqual(errors, []);
  await b.close();
  console.log('page: all good');
})().catch(e => { console.error(e.message); process.exit(1); });
