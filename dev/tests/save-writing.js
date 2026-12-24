// Tests of twocar.js's writeSave and recover on small stand-in files. Run: node dev/tests/save-writing.js
'use strict';
const fs = require('fs'), os = require('os'), path = require('path'), cp = require('child_process'), assert = require('assert');
const js = path.join(__dirname, '../../scripts/twocar.js');
const {writeSave} = new Function('require', 'process', fs.readFileSync(js, 'utf8').split('const [cmd, ...a]')[0] + ';return {writeSave}')(require, process);
const O = ['old0', 'old1'].map(s => Buffer.from(s)), N = ['new0', 'new1'].map(s => Buffer.from(s));
if (process.argv[2] === 'cut') {                             // a power cut at the given rename
  const rn = fs.renameSync; let n = 0;
  fs.renameSync = (a, b) => { if (++n === +process.argv[4]) process.exit(9); rn(a, b); if (process.argv[5] && n === +process.argv[4] - 1) process.exit(9); };
  writeSave(process.argv[3], O, N, () => { if (process.argv[4] === 'check') process.exit(9); }); process.exit(0);
}
const root = fs.mkdtempSync(path.join(os.tmpdir(), 'twocar [t] ')), d = path.join(root, 'SARC1~x', 'v5'), f = n => path.join(d, n);
const real = {renameSync: fs.renameSync, openSync: fs.openSync, rmSync: fs.rmSync};
const reset = () => { Object.assign(fs, real); fs.rmSync(root, {recursive: true, force: true}); fs.mkdirSync(d, {recursive: true}); O.forEach((b, i) => fs.writeFileSync(f(i + ''), b)); };
const state = () => fs.readdirSync(d).map(n => /^[01]$/.test(n) ? n + '=' + fs.readFileSync(f(n)) : n).join(' ');
const attempt = check => { let e; try { writeSave(d, O, N, check || (() => {})); } catch (x) { e = x; } Object.assign(fs, real); return e; };
const recover = () => cp.spawnSync(process.execPath, [js, 'recover', root], {encoding: 'utf8'});
const cut = at => cp.spawnSync(process.execPath, [__filename, 'cut', d, at]);
const OLD = '0=old0 1=old1', NEW = '0=new0 1=new1';
const tests = {
  'normal': () => { assert(!attempt()); assert.equal(state(), NEW); },
  'read-only file': () => { fs.chmodSync(f('1'), 0o444); const e = attempt(); fs.chmodSync(f('1'), 0o666); assert(e && !e.damaged); assert.equal(state(), OLD); },
  'check fails': () => { const e = attempt(() => { throw new Error('x'); }); assert(e && !e.damaged); assert.equal(state(), OLD); },
  'save changed since it was read': () => { fs.writeFileSync(f('0'), 'played'); assert(attempt()); assert.equal(state(), '0=played 1=old1'); },
  'second rename blocked': () => { let n = 0; fs.renameSync = (a, b) => { if (++n === 3) throw new Error('x'); real.renameSync(a, b); }; const e = attempt(); assert(e && !e.damaged); assert.equal(state(), OLD); },
  'nothing works after the first rename, then recover': () => { let n = 0; fs.renameSync = (a, b) => { if (++n >= 3) { fs.openSync = fs.rmSync = () => { throw new Error('y'); }; throw new Error('x'); } real.renameSync(a, b); }; assert(attempt().damaged); assert.equal(recover().status, 0); assert.equal(state(), OLD); },
  'cut before the marker': () => { cut('1'); assert.equal(recover().status, 0); assert.equal(state(), OLD); },
  'cut before the first file': () => { cut('2'); assert.equal(recover().status, 0); assert.equal(state(), OLD); },
  'cut between the files': () => { cut('3'); assert.match(state(), /0=new0 .*1=old1/); assert.equal(recover().status, 0); assert.equal(state(), OLD); },
  'cut after both files': () => { cut('check'); assert.equal(recover().status, 0); assert.equal(state(), NEW); },
  'cut, then played on: newer files stay': () => { cut('3'); fs.writeFileSync(f('0'), 'newer0'); fs.writeFileSync(f('1'), 'newer1'); assert.equal(recover().status, 0); assert.equal(state(), '0=newer0 1=newer1'); },
  'cut, a kept copy is missing: nothing touched': () => { cut('3'); fs.rmSync(f('1.twocar-old')); fs.rmSync(f('0.twocar-old')); assert.equal(recover().status, 3); assert.match(state(), /0=new0 1=old1/); },
  'cut, a kept copy is damaged: nothing touched': () => { cut('3'); fs.writeFileSync(f('0.twocar-old'), 'ol'); assert.equal(recover().status, 3); assert.match(state(), /0=new0/); },
  'another program saves during the upgrade': () => { const w = fs.openSync; let done; fs.openSync = (p, m) => { if (!done && /pending-new$/.test(p)) { done = 1; fs.writeFileSync(f('0'), 'played'); } return w(p, m); }; const e = attempt(); assert(e && !e.damaged); assert.equal(state(), '0=played 1=old1'); },
  'another program saves between the two files': () => { let n = 0; fs.renameSync = (a, b) => { if (++n === 3) { fs.writeFileSync(f('0'), 'played'); throw new Error('x'); } real.renameSync(a, b); }; const e = attempt(); assert(e && e.damaged); assert.match(state(), /0=played .*0\.twocar-old.* 1=old1 .*1\.twocar-old/); },
  'cut, then one file is gone: it comes back': () => { for (const n of ['0', '1']) { reset(); cut('3'); fs.rmSync(f(n)); assert.equal(recover().status, 0); assert.equal(state(), OLD); } },
  'cut, then both files are gone: they come back': () => { cut('3'); fs.rmSync(f('0')); fs.rmSync(f('1')); assert.equal(recover().status, 0); assert.equal(state(), OLD); },
  'cut, then one unknown file: nothing touched, nothing thrown away': () => { cut('3'); fs.writeFileSync(f('0'), 'other'); assert.equal(recover().status, 3); assert.match(state(), /0=other .*0\.twocar-old .*1=old1 .*1\.twocar-old .*twocar-pending/); },
  'marker left, files intact, copies gone': () => { cut('2'); fs.rmSync(f('0.twocar-old')); fs.rmSync(f('1.twocar-old')); assert.equal(recover().status, 0); assert.equal(state(), OLD); },
};
let bad = 0;
for (const [name, t] of Object.entries(tests)) { reset(); try { t(); console.log('ok    ' + name); } catch (e) { bad++; console.log('FAIL  ' + name + ': ' + e.message + ' | ' + state()); } }
Object.assign(fs, real); fs.rmSync(root, {recursive: true, force: true});
console.log(bad ? bad + ' failed' : 'all passed'); process.exit(bad ? 1 : 0);
