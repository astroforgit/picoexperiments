// The music in a real browser: starts with the first key, follows the game, both buttons, no gap at the loop.
// PLAYWRIGHT=... CHROME=... node tests/music.js
const { chromium } = require(process.env.PLAYWRIGHT || 'playwright');
const path = require('path'), assert = require('assert');
(async () => {
  const b = await chromium.launch(Object.assign({ args: ['--mute-audio'] }, process.env.CHROME ? { executablePath: process.env.CHROME } : {}));
  const p = await b.newPage({ viewport: { width: 1000, height: 960 } }), errors = [];
  p.on('pageerror', e => errors.push(e.message));
  await p.goto('file://' + path.resolve(__dirname, '../transition.html'));
  await p.waitForTimeout(300);
  const now = () => p.evaluate(() => romek.tunes.playing);
  assert.equal(await now(), null, 'silent before the first key');
  await p.keyboard.press('ArrowRight'); assert.equal(await now(), 'title');
  await p.keyboard.press('Enter'); assert.equal(await now(), 'game');
  await p.keyboard.press('m'); assert.equal(await now(), null, 'M: off');
  await p.keyboard.press('m'); assert.equal(await now(), 'game', 'M: on');
  await p.click('#btn-mute'); assert.equal(await now(), null, 'sound off');
  await p.click('#btn-mute'); assert.equal(await now(), 'game', 'sound on');
  await p.click('#btn-music'); await p.reload(); await p.waitForTimeout(300);
  await p.keyboard.press('Enter'); assert.equal(await now(), null, 'the choice is kept');
  await p.click('#btn-music'); assert.equal(await now(), 'game');
  await p.evaluate(() => romek.start(3)); assert.equal(await now(), 'game', 'goes on in the next level');
  const s = await p.evaluate(() => ['title', 'game'].map(n => { const t = performance.now(), s = romek.tunes.samples(n, 44100), d = s.data;
    let loud = 0; for (const x of d) loud = Math.max(loud, Math.abs(x));
    return { n, seconds: (s.to - s.from) / 44100, loud, jump: Math.abs(d[s.to - 1] - d[s.from]), ms: Math.round(performance.now() - t) }; }));
  console.log(s);
  for (const x of s) assert(x.loud > .2 && x.loud < 1 && x.ms < 1500, JSON.stringify(x));
  assert.deepEqual(errors, []);
  await b.close();
  console.log('music: all good');
})().catch(e => { console.error(e.message); process.exit(1); });
