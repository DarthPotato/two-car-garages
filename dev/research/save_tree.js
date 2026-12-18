// Prints the item tree under a property in a story save's Lucia inventory (read-only).
// Layout (Save Garage's notes, NotHGM): Inventory_2 > Inventories[0]; lists 1 main ($0xfc8f2620) and 2 vehicles
// ($0x6ebbccb1), each with Guids, a parent column ($0xc5730137: an index into ParentGuids $0xd558e4da), ItemIds
// ($0xbe8e255c), SlotIds ($0x12ae4287).
// node save_tree.js <core dir> <container dir> <property id hex> [...]
const path = require('path'), fs = require('fs');
const [coreDir, dir, ...props] = process.argv.slice(2);
global.WBSIGN = require(path.resolve(coreDir, 'wbsign.js'));
const C = require(path.resolve(coreDir, 'savecore.js'));
const c = C.openContainer(new Uint8Array(fs.readFileSync(path.join(dir, '0'))), new Uint8Array(fs.readFileSync(path.join(dir, '1'))));
// 64-bit numbers (GUIDs) don't fit a JavaScript number: keep every integer of 16+ digits as a string.
const exact = t => JSON.parse(t.replace(/([\[,:]\s*)(-?\d{16,})(?=\s*[,\]}])/g, '$1"$2"'));
const doc = exact(c.jsav.entries.find(e => (e.hash >>> 0).toString(16) === 'd3f59a5e').text);
const inv = Object.values(Object.values(doc)[0])[0]['$0x789bdd41'][0];
const H = v => '0x' + (v >>> 0).toString(16).padStart(8, '0');
const NAMES = {0xb614395b: 'garage_01', 0x87d55cde: 'garage_02', 0xfb904456: 'garage_03', 0x48c26615: 'slotid_garage',
  0x8d67a626: 'slotid_garage_container', 0xbbaa729f: 'slotid_garage_container_ambient', 0xe99f1e83: 'slotid_property',
  0xbad2e902: 'property_storage', 0x2255fa35: 'slotid_vehicle_0', 0x1142580e: 'slotid_vehicle_1'};
const name = v => NAMES[v >>> 0] || H(v);
const col = (t, k) => t[k].$data || t[k];
const parents = col(inv, '$0xd558e4da');
const rows = [];
for (const [li, key] of [[1, '$0xfc8f2620'], [2, '$0x6ebbccb1']]) {
  const t = inv[key], G = col(t, '$0xb4bfeab1'), P = col(t, '$0xc5730137'), I = col(t, '$0xbe8e255c'), S = col(t, '$0x12ae4287');
  G.forEach((g, i) => rows.push({list: li, pos: i, guid: String(g), parent: P[i], pguid: String(parents[P[i]]), item: I[i] >>> 0, slot: S[i] >>> 0}));
}
const byGuid = new Map(rows.map(r => [r.guid, r]));
const show = (r, pre, depth = 0) => {
  if (depth > (+process.env.DEPTH || 6)) return;
  console.log(pre + (r.list === 1 ? 'main' : 'vehicles') + ' row ' + r.pos + ': ' + name(r.item) + ' in ' + name(r.slot) + ' (guid ' + r.guid + ')');
  rows.filter(k => k.pguid === r.guid && k !== r).forEach(k => show(k, pre + '  ', depth + 1));
};
for (const p of props) {
  const r = rows.find(x => x.list === 1 && x.item === (parseInt(p, 16) >>> 0) && x.slot === 0xe99f1e83);
  if (!r) { console.log(p + ': not owned in this save'); continue; }
  const up = byGuid.get(r.pguid);
  console.log('== ' + p + ' (under ' + (up ? name(up.item) : '?') + ')');
  show(r, '  ');
}
