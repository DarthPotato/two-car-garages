// Two-Car Garages: the installer's helper (Node.js). No game files are in this package; everything is made from
// the player's own copy.
//
//   node twocar.js build <catalog_sp.zmt.xml> <realestate_data.zmt.xml> <garages.json> <mod folder>
//       Writes the two edited files into a vicerpf mod folder (pack/story000/story000.rpf/...): for each garage, its
//       contents template's indoor garage_01 becomes garage_02 (2 spots), the game's own spot (slotid_vehicle_0) moves
//       to car 1's place when one was recorded, and a slotid_vehicle_1 point is added for car 2. Both spots use the
//       floor height of the game's own spot. The input is the XML `vicerpf convert` writes; edits are made line by line,
//       so everything else stays as it was.
//   node twocar.js extract-core <editor.html> <folder>
//       Takes the save core (savecore.js, wbsign.js) out of the GTA VI save editor's page (0x000NULL/gta6-save-editor,
//       MIT), downloaded by the installer from its official address. Only the exact core this version was tested with is
//       accepted (SHA-256): exit code 4 if the page now has another one.
//   node twocar.js check-core <folder>
//       Exit code 0 if the folder already holds that core.
//   node twocar.js recover <saves folder>
//       Puts back the old files of a save if an earlier run was interrupted halfway through replacing them.
//   node twocar.js saves <core folder> <saves folder> <garages.json> [--write]
//       In every story save under the folder (the newest version of each slot), turns the garage_01 item of each listed
//       garage the save owns into garage_02. Checks the rebuilt save reads back with only those values changed before
//       writing anything. Exit codes: 2 some saves or garages left alone, 3 a save could not be put back after a failed
//       write, 4 the save core is not the tested one or can't be read (no save read or written), 5 no story saves found,
//       6 with --write: a save that could be upgraded could not be written and is as it was. Without --write it only reports. The installer backs up the whole saves folder first.
//   node twocar.js look <core folder> <saves folder> <garages.json>
//       Reads only: one line of JSON for each story save, for the Check My Setup report. Exit codes 0, 4 and 5 as above.
'use strict';
const fs = require('fs'), path = require('path'), crypto = require('crypto');

const GARAGE_01 = 0xb614395b, GARAGE_02 = 0x87d55cde;
const le = h => Buffer.from([h & 255, (h >>> 8) & 255, (h >>> 16) & 255, h >>> 24]).toString('hex');
const SLOT_INDOOR_LE = le(0x8d67a626);          // slotid_garage_container
const VEHICLE_0 = '0x2255FA35', VEHICLE_1 = '0x1142580E';
const CATALOG_IN_MOD = 'pack/story000/story000.rpf/data/itemdatabase/catalog_sp.rpf/catalog_sp.zmt.xml';
// The save core this version was tested with. A different one is never run: it writes saves.
const CORE_SHA256 = {
  'savecore.js': '32f313136c0d6a1dc72c3682b5e65b38e3b029718fa614857103fe204e84c290',
  'wbsign.js': '96d12f9bc6d6b5b8fe17b97137008c1f7b520fb1966ace5b674e25a124c48109',
};
const REALESTATE_IN_MOD = 'pack/story000/story000.rpf/levels/americas/script_data.rpf/realestate_data.zmt.xml';

function fail(msg) { console.error('ERROR: ' + msg); process.exit(1); }
const lines = file => fs.readFileSync(file, 'utf8').split(/(?<=\n)/);
const indent = l => l.length - l.trimStart().length;
const fmt = v => (Math.round(v * 10000) / 10000).toString();

// ---- build ---------------------------------------------------------------------------------------------------

function editCatalog(L, g) {
  const want = '<kEY hex="1">' + g.template + '00000000</kEY>';
  const starts = [];
  L.forEach((l, i) => { if (l.trim() === want && i > 0 && L[i - 1].includes('_0x6B6CD5A2')) starts.push(i); });
  if (starts.length !== 1) fail(g.name + ': its catalog template ' + g.template + ' was found ' + starts.length + ' times');
  const i = starts[0], ind = indent(L[i - 1]);
  let end = i;
  while (end < L.length && !(L[end].trim() === '</_0x063FA3F2>' && indent(L[end]) === ind)) end++;
  let indoor = false, changed = 0;
  for (let j = i; j < end; j++) {
    const s = L[j].trim();
    if (s === '<_0xAC2F285C hex="1">' + SLOT_INDOOR_LE + '</_0xAC2F285C>') indoor = true;
    if (indoor && s === '<kEY hex="1">' + le(GARAGE_01) + '</kEY>') {
      L[j] = L[j].replace(le(GARAGE_01), le(GARAGE_02)); changed++; indoor = false;
    } else if (indoor && s === '<kEY hex="1">' + le(GARAGE_02) + '</kEY>') fail(g.name + ': already 2-car in this catalog (was it edited before?)');
  }
  if (changed !== 1) fail(g.name + ': ' + changed + ' indoor 1-car garage items in its template, expected 1');
}

function editRealestate(L, g) {
  const at = [];
  L.forEach((l, i) => { if (l.trim() === '<_0x18C30179>' + g.id + '</_0x18C30179>') at.push(i); });
  if (at.length !== 1) fail(g.name + ': found ' + at.length + ' times in the real-estate data');
  let arr = at[0];
  while (!L[arr].trim().startsWith('<_0xC24408FC n="')) arr++;
  let arrEnd = arr;
  while (L[arrEnd].trim() !== '</_0xC24408FC>') arrEnd++;
  const isId = (l, id) => l.trim() === '<_0xACEC22BE>' + id + '</_0xACEC22BE>';
  if (L.slice(arr, arrEnd).some(l => isId(l, VEHICLE_1))) fail(g.name + ': already has a second spot (was it edited before?)');
  let v0 = arr;
  while (v0 < arrEnd && !isId(L[v0], VEHICLE_0)) v0++;
  if (v0 === arrEnd) fail(g.name + ': no parking spot in the real-estate data');
  let s = v0; while (!L[s].trim().startsWith('<Item type="_0xC2801431">')) s--;
  let e = v0; while (L[e].trim() !== '</Item>') e++;
  const set = (item, tag, value) => {
    const k = item.findIndex(l => l.trim().startsWith('<' + tag + '>'));
    if (k < 0) fail(g.name + ': no ' + tag + ' in the parking spot');
    const nl = item[k].endsWith('\r\n') ? '\r\n' : '\n';
    item[k] = ' '.repeat(indent(item[k])) + '<' + tag + '>' + value + '</' + tag + '>' + nl;
  };
  const posLine = L.slice(s, e + 1).find(l => l.includes('<_0x0C928991>'));
  const z = /<_0x0C928991>([^<]*)</.exec(posLine)[1].split(',')[2].trim();   // the game's floor height, as written
  const pos = c => fmt(c.x) + ', ' + fmt(c.y) + ', ' + z + ', ' + fmt(c.x);
  if (g.car1) {
    const item = L.slice(s, e + 1);
    set(item, '_0x0C928991', pos(g.car1)); set(item, '_0xE8ABC762', fmt(g.car1.heading));
    L.splice(s, item.length, ...item);
  }
  const item = L.slice(s, e + 1);
  set(item, '_0xACEC22BE', VEHICLE_1); set(item, '_0x0C928991', pos(g.car2)); set(item, '_0xE8ABC762', fmt(g.car2.heading));
  L.splice(arrEnd, 0, ...item);
  const n = parseInt(/n="(\d+)"/.exec(L[arr])[1], 10);
  L[arr] = L[arr].replace('n="' + n + '"', 'n="' + (n + 1) + '"');
}

function build(catalog, realestate, garagesFile, out) {
  const G = JSON.parse(fs.readFileSync(garagesFile, 'utf8')).garages;
  const cat = lines(catalog), rea = lines(realestate);
  for (const g of G) { editCatalog(cat, g); editRealestate(rea, g); console.log('  ' + g.name); }
  for (const [rel, L] of [[CATALOG_IN_MOD, cat], [REALESTATE_IN_MOD, rea]]) {
    const p = path.join(out, ...rel.split('/'));
    fs.mkdirSync(path.dirname(p), {recursive: true});
    fs.writeFileSync(p, L.join(''));
  }
  console.log(G.length + ' garages written to ' + out);
}

// ---- the save editor's core ------------------------------------------------------------------------------------

const coreOk = (name, data) => crypto.createHash('sha256').update(data).digest('hex') === CORE_SHA256[name];

function checkCore(dir) {
  let ok = true;
  try { ok = Object.keys(CORE_SHA256).every(f => coreOk(f, fs.readFileSync(path.join(dir, f)))); } catch (e) { ok = false; }
  if (!ok) process.exit(4);
}

function extractCore(html, outDir) {
  const page = fs.readFileSync(html, 'utf8');
  const scripts = [...page.matchAll(/<script>([\s\S]*?)<\/script>/g)].map(m => m[1]);
  const i = scripts.findIndex(s => s.includes('const SaveCore = (() =>'));
  if (i < 1) fail('the save editor page has no save core (has the page changed?)');
  if (!/module\.exports/.test(scripts[i]) || !/module\.exports/.test(scripts[i - 1])) fail('the save editor core has an unknown shape');
  if (!coreOk('savecore.js', scripts[i]) || !coreOk('wbsign.js', scripts[i - 1])) {
    console.error('The save editor has changed since this version of the mod was tested, so it is not used on your saves.');
    process.exit(4);
  }
  fs.mkdirSync(outDir, {recursive: true});
  fs.writeFileSync(path.join(outDir, 'package.json'), '{"type":"commonjs"}');   // whatever a package.json further up says
  fs.writeFileSync(path.join(outDir, 'savecore.js'), scripts[i]);
  fs.writeFileSync(path.join(outDir, 'wbsign.js'), scripts[i - 1]);
  global.WBSIGN = require(path.resolve(outDir, 'wbsign.js'));
  const C = require(path.resolve(outDir, 'savecore.js'));
  for (const f of ['openContainer', 'buildContainer']) if (typeof C[f] !== 'function') fail('the save editor core has no ' + f);
  console.log('save core ready in ' + outDir);
}

// ---- saves -----------------------------------------------------------------------------------------------------

const exact = t => JSON.parse(t.replace(/([\[,:]\s*)(-?\d{16,})(?=\s*[,\]}])/g, '$1"$2"'));
const col = (t, k) => t[k].$data || t[k];
const hex8 = h => (h >>> 0).toString(16).padStart(8, '0');
const H = v => '0x' + hex8(v).toUpperCase();

function mainRows(text) {
  const inv = Object.values(Object.values(exact(text))[0])[0]['$0x789bdd41'][0];
  const parents = col(inv, '$0xd558e4da'), t = inv['$0xfc8f2620'];
  const G = col(t, '$0xb4bfeab1'), P = col(t, '$0xc5730137'), I = col(t, '$0xbe8e255c'), S = col(t, '$0x12ae4287');
  return G.map((g, i) => ({pos: i, guid: String(g), pguid: String(parents[P[i]]), item: I[i] >>> 0, slot: S[i] >>> 0, raw: I[i]}));
}

// Cars the save lists in no garage. With the mod on and a garage still garage_01, a car the player switches out of stays in
// the storage for cars in use (5 places for both characters together). When that is full, new cars can't be registered, and
// ScooterBros can't deliver a parked car either (sky camera, "couldn't deliver your vehicle"): it needs a place there first.
// A stuck car has one, so it still comes. The game parks it by itself once the garage is upgraded and the player calls it and
// then another one (tested in the game). Only counted here: DEVELOPMENT.md says what happened when this moved cars itself.
const PERSONAL_STORAGE = joaat('vehicle_storage_personal');
const EXCLUSIVE_STORAGE = joaat('vehicle_storage_exclusive');
function joaat(s) {
  let h = 0;
  for (const c of s) { h = (h + c.charCodeAt(0)) >>> 0; h = (h + (h << 10)) >>> 0; h = (h ^ (h >>> 6)) >>> 0; }
  h = (h + (h << 3)) >>> 0; h = (h ^ (h >>> 11)) >>> 0;
  return (h + (h << 15)) >>> 0;
}
const PLACES = 5, IS_OUT = 0x800;
function countCars(text, tracked) {
  const inv = Object.values(Object.values(exact(text))[0])[0]['$0x789bdd41'][0], t = inv['$0x6ebbccb1'], n = {cars: 0, inUse: 0, noGarage: 0};
  if (!t) return n;
  const parents = col(inv, '$0xd558e4da'), storage = new Map(mainRows(text).map(r => [r.guid, r.item]));
  const [P, PROP, PARK, IMP, SER, REC, BITS] = ['$0xc5730137', '$0xb4ca9f4d', '$0xc63eb2eb', '$0x3ac987de', '$0x851442d9', '$0xd65b1f97', '$0x28ce0fff'].map(k => col(t, k));
  const inUse = new Set((tracked.match(/-?\d+/g) || []).map(x => Number(x) >>> 0));
  P.forEach((p, i) => {
    const kind = storage.get(String(parents[p])), own = kind === PERSONAL_STORAGE;
    n.cars++; if (own) n.inUse++;
    // special edition cars have a storage of their own: they can get stuck too, but take none of the 5 places
    if ((own || kind === EXCLUSIVE_STORAGE && !(BITS[i] & IS_OUT)) && !(PROP[i] >>> 0) && !(PARK[i] >>> 0) && !(IMP[i] >>> 0) && REC[i] >>> 0 && !inUse.has(SER[i] >>> 0)) n.noGarage++;
  });
  return n;
}

function itemIdsSpan(text) {
  const a = text.indexOf('"$0x789bdd41"'), b = text.indexOf('"$0xfc8f2620"', a), c = text.indexOf('"$0xbe8e255c"', b);
  const d = text.indexOf('"$data"', c);
  if (a < 0 || b < 0 || c < 0 || d < 0) throw new Error('unknown inventory layout');
  const open = text.indexOf('[', d), close = text.indexOf(']', open);
  return [open + 1, close];
}

// Slots in the launchers' older layout: the files are in the slot's folder itself, with a .display file and no vN folder. The
// launcher turns them into v1 the next time the game starts.
function oldLayout(root) {
  const out = [];
  const walk = d => {
    const es = fs.readdirSync(d, {withFileTypes: true}), v = es.some(e => e.isDirectory() && /^v\d+$/.test(e.name));
    if (!v && es.some(e => e.isFile() && e.name === '.display')) out.push(d);
    if (!v) for (const e of es) if (e.isDirectory()) walk(path.join(d, e.name));
  };
  walk(root);
  return out;
}
// The newest complete version folder of every save slot under the folder.
function containers(root) {
  const out = [];
  const walk = d => {
    for (const e of fs.readdirSync(d, {withFileTypes: true})) {
      if (!e.isDirectory()) continue;
      const p = path.join(d, e.name);
      const vs = fs.readdirSync(p, {withFileTypes: true}).filter(x => x.isDirectory() && /^v\d+$/.test(x.name)
        && fs.existsSync(path.join(p, x.name, '0')) && fs.existsSync(path.join(p, x.name, '1')));
      if (vs.length) out.push(path.join(p, vs.sort((x, y) => parseInt(y.name.slice(1)) - parseInt(x.name.slice(1)))[0].name));
      else walk(p);
    }
  };
  walk(root);
  return out;
}

// Replacing a save's two files. The old ones are kept beside them until the new ones are in, with a marker that holds
// the hashes of the old and the new files: if this is interrupted (window closed, power cut), `recover` sorts it out on
// the next run. Every file is written beside its place and renamed, so a file is always whole.
const PENDING = 'twocar-pending', OLD = n => n + '.twocar-old', NEW = n => n + '.twocar-new', NAMES = ['0', '1'];
const sha = d => crypto.createHash('sha256').update(d).digest('hex');
const at = (dir, n) => path.join(dir, n);
function writeSynced(file, data) {
  const h = fs.openSync(file, 'w');
  try { fs.writeFileSync(h, data); fs.fsyncSync(h); } finally { fs.closeSync(h); }
}
const current = dir => NAMES.map(n => fs.existsSync(at(dir, n)) ? sha(fs.readFileSync(at(dir, n))) : null);
// Puts the old files back. `old` holds both, already checked, before anything is touched. `mine`: the hashes of what we wrote.
// Anything else in their place is from another program, and stays.
function putBack(dir, old, hashes, mine) {
  NAMES.forEach((n, i) => { if (sha(old[i]) !== hashes[i]) throw new Error('the kept copy of file ' + n + ' is damaged'); });
  const now = current(dir);
  if (now.some((h, i) => h !== null && h !== hashes[i] && h !== mine[i])) throw new Error('another program changed it meanwhile');
  NAMES.forEach((n, i) => {
    if (now[i] === hashes[i]) return;
    writeSynced(at(dir, NEW(n)), old[i]); fs.renameSync(at(dir, NEW(n)), at(dir, n));
  });
  if (current(dir).some((h, i) => h !== hashes[i])) throw new Error('the old files could not be put back');
}
function tidy(dir) {                                        // the marker first: without it the copies mean nothing
  for (const f of [PENDING, PENDING + '-new', ...NAMES.map(OLD), ...NAMES.map(NEW)]) {
    try { fs.rmSync(at(dir, f), {force: true}); } catch (e) { if (f === PENDING) return false; }
  }
  return true;
}
// Writes both files, or puts both old ones back. `before` is what the save was read from: if it changed since, nothing
// is written. An error with .damaged set means putting back didn't work either; the kept copies and the marker then stay.
function writeSave(dir, before, after, check) {
  before = before.map(d => Buffer.from(d)); after = after.map(d => Buffer.from(d));
  const was = before.map(sha), will = after.map(sha);
  try {
    if (fs.existsSync(at(dir, PENDING))) throw new Error('an interrupted upgrade is still open here');
    if (current(dir).some((h, i) => h !== was[i])) throw new Error('it changed while it was being upgraded; is the game open?');
    for (const n of NAMES) fs.accessSync(at(dir, n), fs.constants.W_OK);
    NAMES.forEach((n, i) => { writeSynced(at(dir, OLD(n)), before[i]); writeSynced(at(dir, NEW(n)), after[i]); });
    writeSynced(at(dir, PENDING + '-new'), JSON.stringify({note: 'Two-Car Garages was replacing this save. Run its installer again to sort it out.', old: was, new: will}));
    if (current(dir).some((h, i) => h !== was[i])) throw new Error('another program changed it meanwhile');
    fs.renameSync(at(dir, PENDING + '-new'), at(dir, PENDING));
  } catch (e) { if (!fs.existsSync(at(dir, PENDING))) tidy(dir); throw e; }      // nothing replaced yet
  try {
    for (const n of NAMES) fs.renameSync(at(dir, NEW(n)), at(dir, n));
    if (current(dir).some((h, i) => h !== will[i])) throw new Error('the files were not written as they should be');
    check();
    if (!tidy(dir)) throw new Error('could not finish');
  } catch (e) {
    try { putBack(dir, before, was, will); } catch (e2) { e.damaged = true; }
    if (!e.damaged) tidy(dir);                              // if the marker stays, `recover` finds the old files in place
    throw e;
  }
}

// Sorts out what an interrupted run left behind, anywhere under the folder. Two files it doesn't know (a backup was copied
// over) are left as they are. A file that is gone comes back; one known and one unknown file is for the player to decide. Exit code 3 if a half-written save could not be put back.
function recover(root) {
  const walk = d => {
    const names = fs.readdirSync(d, {withFileTypes: true});
    if (names.some(e => e.name === PENDING)) {
      const label = '  ' + path.basename(path.dirname(d)).split('~')[0] + '/' + path.basename(d) + ': ';
      try {
        const m = JSON.parse(fs.readFileSync(at(d, PENDING), 'utf8')), now = current(d);
        if (!Array.isArray(m.old) || !Array.isArray(m.new) || m.old.length !== 2 || m.new.length !== 2) throw new Error('its marker is damaged');
        const whole = h => now.every((x, i) => x === h[i]), strange = now.filter((x, i) => x !== null && x !== m.old[i] && x !== m.new[i]).length;
        if (!whole(m.old) && !whole(m.new) && strange < 2) {
          putBack(d, NAMES.map(n => fs.readFileSync(at(d, OLD(n)))), m.old, m.new);
          console.log(label + 'an earlier run was interrupted here, the old save is back');
        } else if (strange) console.log(label + 'an earlier run was interrupted here, but the save was changed since: left as it is');
        if (!tidy(d)) throw new Error('its marker could not be removed');
      } catch (e) { console.error(label + 'an interrupted upgrade could not be sorted out (' + e.message + ')\n  in ' + d); process.exit(3); }
    } else if (names.some(e => /^([01]\.twocar-(old|new)|twocar-pending-new)$/.test(e.name))) tidy(d);
    for (const e of names) if (e.isDirectory()) walk(path.join(d, e.name));
  };
  walk(root);
}

function saves(coreDir, root, garagesFile, write) {
  checkCore(coreDir);
  const pkg = path.join(coreDir, 'package.json'); if (!fs.existsSync(pkg)) fs.writeFileSync(pkg, '{"type":"commonjs"}');   // an earlier version didn't write it
  global.WBSIGN = require(path.resolve(coreDir, 'wbsign.js'));
  const C = require(path.resolve(coreDir, 'savecore.js'));
  const ids = new Map(JSON.parse(fs.readFileSync(garagesFile, 'utf8')).garages.map(g => [parseInt(g.id, 16) >>> 0, g.name]));
  const open = files => C.openContainer(...files.map(f => new Uint8Array(f)));
  const load = d => NAMES.map(n => fs.readFileSync(at(d, n)));
  let upgraded = 0, problems = 0, stories = 0, stuck = 0, unwritten = 0;
  for (const dir of oldLayout(root)) { console.log('  ' + path.basename(dir) + ': left alone (an older save layout: start the game once without the mod, close it, then run this again)'); problems++; }
  for (const dir of containers(root)) {
    const slot = path.basename(path.dirname(dir)).split('~')[0] + '/' + path.basename(dir);
    let c, files;
    try { files = load(dir); c = open(files); } catch (e) { console.log('  ' + slot + ': could not be opened, left alone (' + e.message + ')'); problems++; continue; }
    const before0 = problems; let lost = 0, writing = false;
    const entry = c.jsav && c.jsav.entries.find(e => hex8(e.hash) === 'd3f59a5e');
    if (!entry) continue;                                   // not a story save
    stories++;
    try {                                                   // only a report: whatever happens here changes nothing
      const inUse = c.jsav.entries.find(e => hex8(e.hash) === '39f9d084');
      const n = inUse ? countCars(entry.text, inUse.text) : {noGarage: 0}; lost = n.noGarage;
      if (lost) { console.log('  ' + slot + ' (' + c.label + '): ' + lost + (lost === 1 ? ' car is' : ' cars are') + ' in no garage, and ' + n.inUse + ' of the ' + PLACES + ' places for cars in use are taken'); }
    } catch (e) { }
    try {
      const text = entry.text, rows = mainRows(text);
      const changes = [], already = [];
      for (const [pid, name] of ids) {
        const prop = rows.find(r => r.item === pid && r.slot === 0xe99f1e83);
        if (!prop) continue;                                // not owned in this save
        const cont = rows.filter(r => r.pguid === prop.guid && r.slot === 0x8d67a626);
        const gar = cont.flatMap(k => rows.filter(r => r.pguid === k.guid && r.slot === 0x48c26615));
        if (gar.length !== 1) { console.log('  ' + slot + ': ' + name + ' has an unexpected layout, left alone'); problems++; continue; }
        if (gar[0].item === GARAGE_01) changes.push({row: gar[0].pos, raw: gar[0].raw, name});
        else if (gar[0].item === GARAGE_02) already.push(name);
        else { console.log('  ' + slot + ': ' + name + ' holds an unknown garage item, left alone'); problems++; }
      }
      if (!changes.length) { console.log('  ' + slot + ' (' + c.label + '): nothing to change, ' + (already.length ? 'two-car already: ' + already.join(', ') : problems > before0 ? 'see above' : 'none of the 11 garages is owned')); continue; }
      const [s0, s1] = itemIdsSpan(text);
      const el = text.slice(s0, s1).split(',');
      if (el.length !== rows.length) throw new Error('inventory columns disagree');
      for (const ch of changes) {
        const old = el[ch.row].trim();
        if (Number(old) >>> 0 !== GARAGE_01) throw new Error('row ' + ch.row + ' is not a 1-car garage');
        el[ch.row] = el[ch.row].replace(old, Number(old) < 0 ? String(GARAGE_02 | 0) : String(GARAGE_02));
      }
      entry.text = text.slice(0, s0) + el.join(',') + text.slice(s1);
      const after = mainRows(entry.text), before = rows;
      const diff = after.filter((r, i) => r.item !== before[i].item || r.guid !== before[i].guid || r.pguid !== before[i].pguid || r.slot !== before[i].slot);
      if (diff.length !== changes.length || diff.some(r => r.item !== GARAGE_02)) throw new Error('unexpected changes');
      const wanted = entry.text, {b0, b1} = C.buildContainer(c);
      const back = C.openContainer(b0, b1), orig = open(files);
      const k = orig.jsav.entries.findIndex(e => hex8(e.hash) === 'd3f59a5e');
      const now = back.jsav.entries, was = orig.jsav.entries;
      if (now.length !== was.length || !was.every((e, j) => hex8(e.hash) === hex8(now[j].hash))) throw new Error('the rebuilt save has other parts');
      if (!was.every((e, j) => j === k || e.text === now[j].text)) throw new Error('other parts of the save would change');
      if (now[k].text !== wanted) throw new Error('the rebuilt save does not read back');
      const what = changes.map(ch => ch.name).join(', ');
      // read-only, or open in another program: found out before anything is changed
      try { for (const f of NAMES) fs.closeSync(fs.openSync(at(dir, f), 'r+')); } catch (e) { writing = true; throw new Error('its files are read-only or in use: ' + e.message); }
      if (!write) { console.log('  ' + slot + ' (' + c.label + '): would make 2-car: ' + what); upgraded++; continue; }
      writing = true;
      writeSave(dir, files, [b0, b1], () => {
        if (open(load(dir)).jsav.entries[k].text !== wanted) throw new Error('the written save does not read back');
      });
      console.log('  ' + slot + ' (' + c.label + '): now 2-car: ' + what);
      upgraded++;
    } catch (e) {
      if (e.damaged) {
        console.log('  ' + slot + ': WRITING FAILED and the old files could not be put back (' + e.message + ').');
        process.exit(3);
      }
      console.log('  ' + slot + ': left alone (' + e.message + ')');
      problems++; if (writing) unwritten++;
    } finally { if (problems === before0) stuck += lost; }  // the advice below would lose more cars in a save that was left alone
  }
  console.log((write ? 'saves upgraded: ' : 'saves to upgrade: ') + upgraded + (problems ? ', left alone with a problem: ' + problems : ''));
  if (stuck && write) {
    const advice = ['ONE MORE THING TO DO IN THE GAME: some cars are in no garage. They are not lost, but they (all but GTA+ cars) take up the 5 places the game',
      'has for cars in use. With all 5 taken it says it can\'t deliver your parked cars, and new cars won\'t register.',
      '1. Load that save and open ScooterBros. Call a car that it shows as active, not one that is parked. Get in.',
      '2. Call the next active one. The one you leave goes into a free garage spot. Do that until you have called each active one.',
      '3. Save. Now parked cars come again, and new cars register. (All garages full? Sell a car or buy a garage first.)'];
    let noted = false;                                      // the installer says it last, where it is seen
    if (process.env.TWOCAR_NOTE) try { fs.writeFileSync(process.env.TWOCAR_NOTE, advice.join('\r\n')); noted = true; } catch (e) { }
    if (!noted) console.log('\n  ' + advice.join('\n  '));
  }
  if (write && unwritten) process.exitCode = 6;
  else if (problems) process.exitCode = 2;
  else if (!stories) { console.log('  no story saves here'); process.exitCode = 5; }
}

// Reads only, for Check My Setup: one line of JSON for each story save. No plates, no car names.
function look(coreDir, root, garagesFile) {
  checkCore(coreDir);
  global.WBSIGN = require(path.resolve(coreDir, 'wbsign.js'));
  const C = require(path.resolve(coreDir, 'savecore.js'));
  const ids = new Map(JSON.parse(fs.readFileSync(garagesFile, 'utf8')).garages.map(g => [parseInt(g.id, 16) >>> 0, g.name]));
  const out = o => console.log(JSON.stringify(o).replace(/[\u0080-\uffff]/g, c => '\\u' + c.charCodeAt(0).toString(16).padStart(4, '0')));   // plain ASCII: PowerShell reads it with the PC's own code page
  let stories = 0;
  for (const dir of oldLayout(root)) out({save: path.basename(dir).split('~')[0], problem: 'older layout'});
  for (const dir of containers(root)) {
    const o = {save: path.basename(path.dirname(dir)).split('~')[0] + '/' + path.basename(dir)};
    try {
      o.saved = fs.statSync(at(dir, '0')).mtime.toISOString();
      const c = C.openContainer(...NAMES.map(n => new Uint8Array(fs.readFileSync(at(dir, n)))));
      const part = h => c.jsav && c.jsav.entries.find(e => hex8(e.hash) === h), entry = part('d3f59a5e');
      if (!entry) continue;
      stories++;
      const rows = mainRows(entry.text); o.two = []; o.one = []; o.odd = [];
      for (const [pid, name] of ids) {
        const prop = rows.find(r => r.item === pid && r.slot === 0xe99f1e83); if (!prop) continue;
        const cont = rows.filter(r => r.pguid === prop.guid && r.slot === 0x8d67a626), gar = cont.flatMap(k => rows.filter(r => r.pguid === k.guid && r.slot === 0x48c26615));
        (gar.length !== 1 ? o.odd : gar[0].item === GARAGE_02 ? o.two : gar[0].item === GARAGE_01 ? o.one : o.odd).push(name);
      }
      Object.assign(o, countCars(entry.text, part('39f9d084') ? part('39f9d084').text : ''));
    } catch (e) { o.problem = String(e.message).slice(0, 120); }
    out(o);
  }
  if (!stories) process.exitCode = 5;
}

const [cmd, ...a] = process.argv.slice(2);
if (cmd === 'build' && a.length === 4) build(...a);
else if (cmd === 'recover' && a.length === 1) recover(a[0]);
else if (cmd === 'check-core' && a.length === 1) checkCore(a[0]);
else if (cmd === 'extract-core' && a.length === 2) extractCore(...a);
else if (cmd === 'saves' && a.length >= 3) saves(a[0], a[1], a[2], a.includes('--write'));
else if (cmd === 'look' && a.length === 3) look(...a);
else fail('usage: build | recover | check-core | extract-core | saves | look (see the top of this file)');
