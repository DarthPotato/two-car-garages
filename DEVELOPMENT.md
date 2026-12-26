# Developing Two-Car Garages

Turns 11 one-car garages into the game's own two-car garages. It edits two small game data files and one value per owned garage in
story saves. No code of this mod runs while the game runs. What players see, install options and history: [README](README.md).

State: 1.1.9, for game build 1.0.2.1. What was never tested is under "Known limits".

## The one rule: saves first, mod files last

The mod has two halves that must match: the **files** (loose archives in a mods folder) and the **save** (each owned garage's item).

| Mod files | Garage in the save | What happens (seen in game, on save copies) |
| --- | --- | --- |
| off | `garage_01` | Normal game. The car you leave parks in a free garage (control run, 1 of 1) |
| **on** | **`garage_01`** | **Broken.** The car you leave goes to no garage (3 of 3) |
| off | `garage_02` | Nothing lost. The second car is hidden but can be called and sold. The phone can count more cars than spots, and then refuses new registrations |
| on | `garage_02` | As intended |

The broken case, step by step:

1. The files tell the game the property has two spots.
2. The player switches cars. The game picks the second spot for the car that is left. (`garage_02` lists `slotid_vehicle_1` before
   `slotid_vehicle_0` in the catalog. That it tries spot 1 first is inferred from this and from the saves. Nobody has read the parking code.)
3. The saved item is still `garage_01`, which has no such slot. The game does not fall back to the free first spot.
4. The car stays in `vehicle_storage_personal`, with property 0 and parking spot 0, and drops out of the list of cars in use.
   It is not lost: ScooterBros still lists it and can deliver it.
5. That storage has 5 places **for both characters together**, and the cars in use take places too. In the test it was full with 3 stuck
   cars plus the 2 in use. When it is full, a new registration is not stored.
6. When it is full, **a parked car can't be delivered either**: the camera goes up to the sky, then "Sorry, we couldn't deliver your vehicle".
   A parked car needs a place in that storage first. Seen on a player's save with 5 of 5 taken: ordinary parked cars failed, also one in
   a garage this mod doesn't touch. A stuck car came (it has a place already), and so did a special edition car (those have a storage of their own).
   Buying a garage changes nothing.

The repair is the normal save upgrade, and then the player has to free the places: call a stuck car (ScooterBros shows it as active), then
call the next. The game parks the one you leave (every one that was called and left, on two different saves). Parked cars come again and
registering works. **Right after the upgrade the places are still full**, so the tools say this last, and Check My Setup reports it.

**Don't move the stuck cars in the save.** 1.1.8 nearly did. Written with the same fields the game writes, two of three cars were
**deleted by the game on loading**. The inventory's `Items` list (`0xABB1E011`, low 4 bits: table, the rest: row) is the load order, and every item
must come after its parent there. That held in all 10 game-written saves we checked; the edit broke it for exactly the two cars that were lost. A
version that also moves the list entries of the car and everything under it was never tried. The tools only count stuck cars.

This is why `install.ps1` checks and upgrades every save **before** it touches a mods folder, and stops if one can't be upgraded. A stop
halfway leaves "files off, save upgraded", which loses nothing. (If an older version's files are still on, the stop message says so.) Up to 1.1.4
the order was the other way round. Never put it back.

## Source map

| File | Job |
| --- | --- |
| `Install...bat`, `Fix My Saves.bat`, `Check My Setup.bat`, `Uninstall...bat` | Start the scripts. Pass on a dropped folder. Refuse to run from inside a zip |
| `scripts/common.ps1` | Version, pinned tools and hashes, downloads, launcher search, link resolving, lock, install record |
| `scripts/install.ps1` | The whole install. `-SavesOnly` is Fix My Saves: it also looks if the mod is on (`Get-ModProblems`) and can go on to the full install. `-Check` is Check My Setup |
| `scripts/check.ps1` | The report of Check My Setup, run by `install.ps1 -Check` once launchers and saves are found. Must change nothing |
| `scripts/uninstall.ps1` | Undoes what the install record lists. Never changes saves |
| `scripts/twocar.js` | Node helper: builds the edit, checks the save core, upgrades and recovers saves. `look` only reads, for the report |
| `data/garages.json` | The 11 garages: property id, catalog template, both spots. Its `version` field is not used by anything |
| `dev/tests/save-writing.js` | Offline tests of save writing and recovery |
| `dev/recorder/` | ViceHook Lua mod the spots were recorded with. Not shipped. Also holds the old, switched-off "stand-in second car" |
| `dev/research/` | Read-only scripts: garage templates, property list, item tree in a save |

## How it works inside

**Game data.** Capacity is the garage item: `garage_01` = `0xB614395B` (1 car), `garage_02` = `0x87D55CDE` (2). Ids are joaat hashes.

- `catalog_sp.zmt`: each property names a contents template (container > garage item). `editCatalog` swaps the item behind
  `slotid_garage_container`, the indoor one, in 11 templates. Outdoor (`..._ambient`) garages stay as they are.
- `realestate_data.zmt`: `editRealestate` moves point `slotid_vehicle_0` to car 1's place and adds `slotid_vehicle_1` for car 2. Height comes
  from the game's own spot, because a recorded height is a car's centre and depends on the car.
- Edits are made line by line on the XML that vicerpf writes. Each garage must match exactly once, or the build stops.
- The catalog also has inventory paths that name `garage_01` for these properties. The mod leaves them alone. What reads them is unknown.

**Build of the archives.** `install.ps1` extracts the two small archives from the player's story pack, converts, edits, and repacks only those
two from a small stand-in game folder. It then reads them back and compares. vicerpf gets a list of four names (`VICERPF_NAMES`), so it
doesn't scan the whole game for names. The loader serves the result from `mods\loose\twocar-garages\story000\...`.

**Saves.** A save version is a folder `vN` with files `0` and `1`. Only the newest complete `vN` of each slot is changed.

- The inventory is JSAV entry `0xD3F59A5E`. `mainRows` reads it as a table of guid, parent, item and slot. The path to an owned garage is
  property (`0xE99F1E83`) > container (`0x8D67A626`) > garage slot (`0x48C26615`).
- Guids are 64-bit. JavaScript numbers would round them, so `exact()` keeps them as text, and the change is made in the raw text.
- Before writing: rebuild, reopen, and check that only the wanted values changed and every other part of the save is identical.
- `writeSave` keeps the old files and a marker with the hashes of old and new files, then renames. `recover` uses that marker after a power
  cut. It never touches files it doesn't know, such as a save played since. One known and one unknown file: it stops (exit 3) and keeps
  the marker and both old files. The same if another program writes to the save during the upgrade.
- `countCars` counts all cars, the places taken in the personal storage, and cars in no garage: no property, spot or impound entry, with a
  car record, and not in the tracking entry `0x39F9D084`. Special edition cars are kept in a storage of their own
  (`vehicle_storage_exclusive`) and take none of the 5 places, but can end up in no garage too. It is a report only.
- With `TWOCAR_NOTE` set to a file, `saves --write` puts its advice for stuck cars there, and the installer shows it last.

**Exit codes of `twocar.js`**

| Code | Meaning | Installer |
| --- | --- | --- |
| 0 | Fine, or nothing to do | Goes on |
| 1 | Wrong use, a build error, or a crash | Stops |
| 2 | Some saves or garages left alone | Asks. With `-Yes` it stops |
| 3 | A half-written save could not be put back (`saves --write` or `recover`) | Stops and says where the backup or the README's help is |
| 4 | The save core is not the tested one, or is missing | Tries the next address, then stops |
| 5 | No story saves in this folder | Asks if the story was played. With `-Yes` it stops |
| 6 | With `--write`: a save that could be upgraded could not be written, and is as it was | Asks. With `-Yes` it stops |

For 2 and 6, Fix My Saves only warns. `install.ps1` itself ends with 0 (done or cancelled), 1 (stopped, or nothing to fix) or 2 (a "no" at "Install anyway?", or
saves left alone by Fix My Saves or a dry run).

## The save core and its pin

Decrypting, rebuilding and signing saves is done by `savecore.js` and `wbsign.js` from the
[GTA VI save editor](https://github.com/0x000NULL/gta6-save-editor). They are **downloaded, never bundled**: this repo and its zips hold only
our own files, and nothing that comes from the game. The mod loader is downloaded too. Don't commit these files or put them in a zip.

Both files are SHA-256 pinned (`CORE_SHA256` in `twocar.js`), because they write players' saves. If the page has other code, `extract-core`
gives exit code 4 and nothing is changed. To update the pin:

1. Download the page from `$EditorUrls` (`common.ps1`). If only the address moved, change that list. The pin stays.
2. Take out the inline `<script>` that contains `const SaveCore = (() =>` (that is `savecore.js`) and the one just before it (`wbsign.js`).
   Hash the exact text between the tags, as UTF-8.
3. Compare with the old core (the installer keeps it in `%LOCALAPPDATA%\TwoCarGarages\savecore`). Read every change. `openContainer`,
   `buildContainer` and the `jsav.entries` layout must still be there.
4. Put in the new hashes. On **copies** of saves, run
   `node scripts/twocar.js saves <core folder> <saves folder> data/garages.json`, then again with `--write`, then a third time: "nothing to change".
5. Load an upgraded copy in the game before you release.

## Build and test

There is nothing to compile. You need Windows PowerShell 5.1, Node.js 18 or newer, and your own game for the archive build. The installer gets vicerpf
v0.5.0, the loader v0.2.7 and, if needed, Node.js by itself. Versions and hashes are at the top of `common.ps1`.

- `node dev/tests/save-writing.js`: 14 cases (blocked writes, power cuts, damaged copies). Ends with "all passed". No game needed.
- `lua tools/test.lua` inside `dev/recorder` (Lua 5.4): the recorder against a fake game.
- `powershell -ExecutionPolicy Bypass -File scripts\install.ps1 -DryRun`: the real build and checks. Changes no mods folder and no save, but
  downloads the tools and writes its own working folder. It still asks questions; add `-Yes` to skip them.
- To install into a test copy only, add `-NoAutoDetect -ModsFolder <folder> -SavesFolder <folder>`. Without `-NoAutoDetect` it takes every launcher
  and every save it finds on the PC, also your real ones.

The maintainer also has a private rig: a stand-in vicerpf, redirected `USERPROFILE`, `LOCALAPPDATA`, `APPDATA` and `TEMP`, a fake drive and
made-up saves. It isn't public because it holds game archives. If you change the installer, cover these cases again:

- [ ] Good save with `-Yes`. One broken save: with `-Yes` it stops, typed N stops, typed Y goes on. Run twice: nothing left to change
- [ ] No saves: "played already" stops, "new player" goes on, `-Yes` stops, `-SkipSaves` goes on
- [ ] Save read-only, or locked between check and write. An older version of the mod still on: the stop message says so
- [ ] Core: both addresses down, first one down, page changed
- [ ] Fix My Saves: no game on the PC, broken save, dry run, no saves, saves beside the game, game folder dropped
- [ ] Only a mods folder given: the saves beside it are found
- [ ] VODKA in hidden AppData, `launcher-config.json` (with a UTF-8 mark, and broken), larp-amd's `bin` folder, larp-more-better,
      the other launchers with and without a mods folder, folders named in the settings of launcher builders
- [ ] Dropped folder, program or shortcut. Paths with spaces and `( ) & , ; = ! % ^ ' [ ]` and accents. The package in such a folder too
- [ ] Loader: none, older, newer, unknown, switched off (`.disabled`, `.off`), locked, larp-more-better with an official one
- [ ] Linked mods folder, one unwritable folder of several, only unwritable folders, remembered game drive gone, incomplete game folder
- [ ] A folder known only from `installed.json`. A launcher without saves beside one that has them. `-SavesFolder` missing, or with a comma
- [ ] A slot in the old layout beside a normal one. `installed.json` and `config.json` full of zero bytes. A half-copied `twocar-garages.new`
- [ ] The launcher inside the game's own folder, dragged in. A mods folder with another name. A `package.json` with `"type":"module"` above it all
- [ ] Uninstall with a file of the first of two folders held open: the second is still done, the first stays in the record
- [ ] Update with one of the mod's two files held open: both old files are still there, never one without the other
- [ ] A launcher whose data folder has both `7952987A\saves` and `saves`: both are upgraded. `-NoAutoDetect` with `-SavesFolder`: only that one
- [ ] `loose` as a link to another folder. A `vicerpf_mods.dll.before-twocar` that isn't ours: left alone. A read-only loader
- [ ] Both `installed.json` and its `.bak` damaged: the uninstaller says so and stops
- [ ] larp-more-better's `lmb.toml`: Clean Session on and off, `LARP_NO_MODS`, `LARP_DATA_DIR` (both kinds of quotes, single backslashes, relative, empty, any case, a folder that isn't there), a damaged or locked file.
      The same when only its mods folder is given, or is known from an earlier install.
      Its folder not found while `%LOCALAPPDATA%\larp-more-better` exists. No saves of its own beside larp's in AppData
- [ ] The end of the install: "Done" names only folders that can work. Every reason for "NOT ready yet", alone and beside a good folder
- [ ] Uninstall after each: over 1.1.1, by hand, helper folder gone, unplugged drive, run twice, the player's old loader put back

In-game checklist before a release that changes the archives, the save step or the loader (copies of saves only):

- [ ] The log shows both archives read from the loose folder, on VODKA or larp, and on larp-more-better
- [ ] A garage takes a second car, the door opens for it, and both are back after a reload and after a death
- [ ] Register, switch and sell a car. Save, load, and look for lost, double or returning cars
- [ ] Load an old `garage_01` save after Fix My Saves and switch cars three times
- [ ] Uninstall with two cars inside: the second car can still be called

## What it writes

In `%LOCALAPPDATA%\TwoCarGarages`: `tools\`, `build\`, `savecore\`, `editor.html`, `twocar-names.txt`, `config.json` (`GameDir`), `installed.json`, and `save-backups\` (a folder per
saves folder, with a `.txt` naming the source; `.incomplete` means don't use). `installed.json` has `Version`, `Game`, `Date`, `Saves`, and `Mods`
with `Path`, `Method` (`loose`; `vicerpf` or `link` from 1.0.x), `AddedLoader`, `Loader` (hash) and `ByHand`. An unreadable one is replaced by its `.bak`.
It is written before a new folder's
files, so the uninstaller also knows about half-done installs. In a mods folder: `loose\twocar-garages\`, `vicerpf_mods.dll`, and
`vicerpf_mods.dll.before-twocar` if a player's loader was replaced. For a moment also `twocar-garages.new` and `twocar-garages.old` beside `loose`.

## Launchers and script hosts

- The mod needs no ViceHook, VISE or Kerosene. It needs vicerpf-modloader 0.2 or newer, in larp-more-better 0.2.7. Only the recorder needs ViceHook (0.9.1 or newer).
- larp-more-better: the official loader hooks the game there from v0.2.7 on. Older ones start and do nothing. 1.1.2 to 1.1.8 shipped a patched 0.2.1
  (`$PatchedLoaderSha256`), which the installer now replaces. Checked in the game 2026-12-25 on larp-more-better 0.8.1 and VODKA 0.9.2: both archives read, copied
  save loaded, no second car parked. Not tried in the game: v0.2.7 on Mandy. Rebuilt archives, which this mod doesn't use, still need
  [pull request 1](https://github.com/0x000NULL/vicerpf-modloader/pull/1).
- A new loader release: move the old pin into `$OlderLoaders`, set the new version and hash. Leave `$LmbLoader` as it is: it is the first version
  that works in larp-more-better, and older ones are called too old there. Until then the installer knows the new one by its signature
  (`Test-NewerLoader`: a valid one by the loader's author, on a file with a hash we don't know) and leaves it alone.
- The record's `Loader` is the hash of the loader that is ours in that folder now. It changes only after the new one is in place.
- larp-more-better reads mods from `mods`, `bin\mods` and `%LOCALAPPDATA%\larp\mods`, in that order, and loads only the first file of each name. Its
  saves are in `data` beside it, unless `[overrides] LARP_DATA_DIR` in `lmb.toml` says otherwise. `[mods] clean_launch = true` means it loads no
  mods. The installer reads that file and never writes it. Don't put the loader into `%LOCALAPPDATA%\larp\mods` "to be safe": every
  larp-more-better on the PC would then load the mod, also ones whose saves aren't upgraded.
- VODKA can switch mods off, and a new mod profile there starts with everything off. It can't load loose files from a real drive G:.
  larp-more-better can't from G: or T: (both from the launchers' code, not tried).
- For two mods with the same archive, the loose folder whose name comes first wins. The installer warns about it.

Measured in larp-more-better: 1.9 to 2.0 microseconds a file read (1.8 to 1.9 without the loader's hooks), nothing per frame. The mod takes about
9 MB per mods folder. Checking or upgrading takes about 10 seconds a save.

## Known limits and open reports

- **Sold cars that come back: open, never reproduced.** In tests on copies, a sold car was gone from the car list, the car records and the
  tracking list, and had not returned one save later. If someone reports it, compare the car's guid and serial before and after.
- The tracking entry `0x39F9D084` can name a car that isn't in the car list. That is normal: its list `0x464DEF97` (`AmbientVehicleSaveData`) holds
  cars the player took but doesn't own. In tests, newly registered cars were there first and in the car list a few saves later. The
  game drops the others by itself. The tools leave that list alone.
- A garage bought after installing: seen as `garage_02` in one save, but we never bought one ourselves in a test.
- Never tested: the launchers the README calls "not tried".
- The upgrade can't cover saves restored later or older `vN` folders. Hence Fix My Saves.
- When cars go missing, first rule out other garage mods. One that adds its own lots loses the cars in them if the game saves without it.

## Traps

- 1.1.1 and older could leave a save half written when Windows blocked its second file. Keep `writeSave` as all or nothing.
- Windows PowerShell 5.1: use `-LiteralPath` (`[ ]` in names). `Expand-Archive` and `Invoke-WebRequest` fail in such folders. Its `Join-Path` stops on a
  missing drive, so `common.ps1` replaces it. `-File` passes `a,b` as one text. Scripts must stay plain ASCII.
- cmd splits a dropped path at `&` and `,`. The .bat hands over the raw command line, and `install.ps1` finds the path in it.
- AppData is hidden: a normal folder listing skips it. Two names can be one folder (junctions), so `Resolve-RealPath` comes first.
- **A restored backup must go into an empty saves folder.** The launchers load the highest `vN` they find and delete the others, so a copy
  laid over newer saves changes nothing. (`current()` in larp's and VODKA's `xgamesave.rs`.)
- Saves from older launcher builds have no `vN`: the files are in the slot's folder with a `.display` file, and the launcher converts them
  when the game starts. `twocar.js` reports them and leaves them alone.
- A file of the mod can be open while the installer runs. So its folder is moved out of `loose` in one go, never deleted in place: one of its
  two files without the other is a broken game.
- Not handled, known: copies of saves nested inside the saves folder are upgraded too; a damaged download of `vicerpf.exe` or `node.exe` that
  was kept from an earlier run isn't checked again.
- Saves have long paths, so backup names are short (260-character limit). The game's program has many names, so `Assert-GameClosed` also tests
  whether `crashes.log` beside the saves is held open.

## Release

1. Set `$ModVersion` in `scripts/common.ps1`, and the version line, Changes and Tested in the README.
2. Run the tests, a dry run, and the checklists that apply.
3. Zip with the maintainer's packaging script. It takes the version from `common.ps1`, puts Windows line endings in `.bat` and `.ps1`, refuses
   anything but plain ASCII in those two and the maintainer's Windows user name in any file, and writes a `.sha256`.
   By hand: a `TwoCarGarages/` folder with the four `.bat` files, `LICENSE`, `README.md`, `data/` and `scripts/`. **Never** `dev/`, game files, built archives, saves or the save core.
4. Unzip it and run it once from there. Tag `vX.Y.Z` and attach the zip and its `.sha256`.

To add a garage: record both spots with the recorder (its `mod` folder goes to `scripts\twocar` beside `ViceMenu.asi`), add it to `data/garages.json` (headings there run from -pi to pi, the recorder writes 0 to 2 pi), and find its
template with `dev/research/garage_templates.py <catalog_sp.zmt.xml>` (Python 3). An installer run leaves that XML in its `build\catalog` folder.
`template` in the JSON is the key as the XML writes it: the first 8 hex digits, low byte first. Update the garage list and count in the README too.

## Ideas dropped, and why

- **Rebuilding the 20 GB story archive** (1.0.x): replaced when the loader learned loose files.
- **A Lua stand-in for the second car:** the game didn't treat it as its own parked car. Survives switched off in the recorder.
- **Giving `garage_01` itself two spots in the catalog:** no save step, but it also changes garages outside the 11, and a car in spot 1 of a
  `garage_01` might be stranded without the mod. Never tested.
- **Moving stuck cars by editing the save:** not needed, the game does it.
- **A plugin that does it all in memory:** never built. It would have to run before the game looks at any garage, and if it failed to load you
  would be back in the broken case.
