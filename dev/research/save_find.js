// Finds rows holding given 32-bit values in a story save's Inventory_2 tables (read-only), and prints those rows.
// node save_find.js <core dir> <container dir> <hex value> [...]
const path = require('path'), fs = require('fs');
const [coreDir, dir, ...vals] = process.argv.slice(2);
global.WBSIGN = require(path.resolve(coreDir, 'wbsign.js'));
const C = require(path.resolve(coreDir, 'savecore.js'));
const c = C.openContainer(new Uint8Array(fs.readFileSync(path.join(dir, '0'))), new Uint8Array(fs.readFileSync(path.join(dir, '1'))));
let N = {};
try { const j = JSON.parse(fs.readFileSync(path.resolve(coreDir, 'names.json'), 'utf8')); N = Object.assign({}, j.guess, j.names); } catch (e) {}
const nm = k => { const m = /^\$0x([0-9a-f]{8})$/i.exec(k); return m && N[m[1].toLowerCase()] ? N[m[1].toLowerCase()] : k; };
const want = new Set(vals.map(v => parseInt(v, 16) >>> 0));
const doc = JSON.parse(c.jsav.entries.find(e => (e.hash >>> 0).toString(16) === 'd3f59a5e').text);
const invs = Object.values(Object.values(doc)[0])[0]['$0x789bdd41'];
invs.forEach((inv, ii) => {
  for (const [tk, table] of Object.entries(inv)) {
    if (!table || typeof table !== 'object' || Array.isArray(table)) continue;
    const cols = Object.entries(table).map(([k, v]) => [k, Array.isArray(v) ? v : v && v.$data]).filter(([, v]) => Array.isArray(v));
    if (!cols.length) continue;
    const rows = new Set();
    for (const [, arr] of cols) arr.forEach((x, r) => { if (typeof x === 'number' && want.has(x >>> 0)) rows.add(r); });
    for (const r of [...rows].sort((a, b) => a - b)) {
      console.log('inventory ' + ii + ' (id ' + inv[Object.keys(inv)[0]] + ') table ' + nm(tk) + ' row ' + r + ':');
      console.log('   ' + cols.map(([k, arr]) => nm(k) + '=' + (typeof arr[r] === 'number' && Number.isInteger(arr[r]) && Math.abs(arr[r]) > 65535 ? '0x' + (arr[r] >>> 0).toString(16) : JSON.stringify(arr[r]))).join('  '));
    }
  }
});
