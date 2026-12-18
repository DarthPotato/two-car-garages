# Two-Car Garages

You can easily squeeze two cars into those 1-car garages they sell, so why don't we do that and almost double the
number of vehicles we can register?

This GTA VI story-mode mod turns 11 one-car garages into real two-car garages: every garage sold in the Vice City
Real Estate app, except the small storage unit from the Halifax mission, which really is too small. The game handles
both cars itself: the door opens for the second car, both cars are registered, they come back on their own spots after
you die or reload, and ScooterBros sees them like any other parked car.

It changes two pieces of the game's data (which garage size each property gets, and where each car parks) and
upgrades the garages you already own in your saves. No game files are included: the installer builds the edit from
your own copy.

**Version 1.0.1.** Made for GTA VI 1.0.2.1 (Xbox Series build) running on PC under a compatibility
layer (VIctory, darner, larp and its forks such as VODKA). Story mode only. Not affiliated with Rockstar Games or
Take-Two.

## Quick install

1. Close the game.
2. Unzip this folder anywhere.
3. Double-click **Install Two-Car Garages.bat**. If Windows warns about a file from the internet, choose **Run**
   (or **More info > Run anyway**).
4. It lists the folders it found, each labelled with its launcher. **Press Enter, type Y**, and wait a few minutes.
   Then play as usual.

Details, options and uninstalling are below.

## The garages

- 7th Ave Garage
- Atlantic Court Garage
- Bonita Court Garage
- Del Rio Boulevard Garage
- Mitchel Auto Center
- Paradise Garage (its indoor part; its outdoor spot is unchanged)
- Persistence Road Garage
- Port Gellhorn Station Garage
- Shore Court Garage (its indoor part; its outdoor spot is unchanged)
- Vela Rota Drive Garage
- Wyatt Motors

Each one has two parking spots recorded in the game: car 1's spot moves to one side and car 2 gets the other side.
Story garages that are already two-car, houses, the small store-and-bolt garage and GTA+ garages are not changed.

## What you need

- GTA VI 1.0.2.1 running under a PC layer, and the game closed while you install.
- About **21 GB free** on the drive of your mods folder (see "Why 20 GB?").
- Windows 10 or 11 and an internet connection for the first install.

## Install

1. Back up your saves yourself too, if you like (the installer also does).
2. Close the game.
3. Unzip this folder anywhere and double-click **Install Two-Car Garages.bat**.
4. It shows the mods folders and saves folders it found, each labelled with its launcher (larp / LarpCity, VODKA,
   larp-more-better, VIctory, darner), and where your saves get backed up. Most people just press Enter. Only if one
   of your launchers keeps its mods or saves somewhere custom (a launch script that sets `LARP_DATA_DIR` or
   `LARP_MODS_DIR`, or a portable install), paste that folder when it asks.
5. Type **Y**. Building and installing takes a few minutes, most of it writing the 20 GB archive copy.
6. Start the game through your launcher as usual.

What the installer does, in order:

1. Finds the game folder (the one with `game_scarlett_master.exe`), your launchers' mods folders and your saves.
2. Downloads its tools into `%LOCALAPPDATA%\TwoCarGarages\tools`, each from its official release and checked:
   [vicerpf](https://github.com/0x000NULL/vicerpf) v0.4.0 (SHA-256 pinned) and, if you don't have Node.js 18 or
   newer, [Node.js](https://nodejs.org) v24.20.0 (checked against nodejs.org's SHASUMS256).
3. Extracts the two data files from your game with vicerpf, applies the garage changes, and checks the result with
   `vicerpf mod check`.
4. Installs it with vicerpf's mod loader ([vicerpf-modloader](https://github.com/0x000NULL/vicerpf-modloader),
   downloaded and checked by vicerpf) into each mods folder. Folders on the same drive share one copy (a hard link),
   so it takes 20 GB once, not per launcher.
5. Copies each saves folder to `%LOCALAPPDATA%\TwoCarGarages\save-backups`, then upgrades the garages from the list
   that each save owns. For that it uses the save core of the
   [GTA VI save editor](https://github.com/0x000NULL/gta6-save-editor) (MIT), downloaded from its official page. In
   each save it changes one value per garage (the garage item `garage_01` becomes `garage_02`), and only after
   rebuilding the save and checking that it reads back with nothing else changed. A save it can't check is left alone.

Options for the command line (`scripts\install.ps1`): `-DryRun` (build and check everything, change nothing),
`-GameDir`, `-ModsFolder a,b`, `-SavesFolder a,b`, `-NoAutoDetect`, `-SkipSaves`, `-Yes`.

## Known issue: larp-more-better

The mod installs into larp-more-better, but the current mod loader (vicerpf-modloader 0.1.x) doesn't hook there yet,
so its garages stay one-car. A fix is waiting to be merged:
[vicerpf-modloader#1](https://github.com/0x000NULL/vicerpf-modloader/pull/1). Once it's in a loader release, a new
version of this mod will use it. larp / LarpCity, VODKA, VIctory and darner work now.

## Uninstall

Close the game and double-click **Uninstall Two-Car Garages.bat**. It removes the mod from every folder it was
installed into (and the mod loader, if the installer added it and nothing else uses it).

Your saves aren't changed. A garage that holds two cars will show only one without the mod, but the second car is
**not lost**: it stays registered, and when you take it out it becomes your personal car like any other. If you want
it parked somewhere specific, drive it out before uninstalling.

## Questions

**Why 20 GB?** The two data files sit inside the game's 20 GB story archive, and vicerpf's mod loader can only swap
whole archives. So the mod writes one edited copy of that archive; your original stays untouched. Archive mods of
other kinds cost whatever their archive weighs (from under 1 GB to 76 GB). A future version may patch the data in
memory instead, which would drop this.

**Do I need to re-run it after copying saves between launchers?** The garage upgrade lives in the save, so it travels
with it. The mod itself has to be in each launcher's mods folder: run the installer again and add that launcher's
folder.

**Garages I buy later?** Garages from the list that you buy after installing should come as two-car garages
straight away (not tested yet, since our test saves already owned them all).

**Other mods?** Plugin mods (ViceHook, Kerosene, Homestead...) don't touch archives and are fine as far as we know.
Other vicerpf mods are merged by vicerpf; if another mod changes the same two files, the later one wins.

**Something went wrong with a save?** Copy the folder from `%LOCALAPPDATA%\TwoCarGarages\save-backups` back over your
saves folder (game closed).

## Tested

On VODKA and larp (larp forks), GTA VI 1.0.2.1. Port Gellhorn Station Garage held two cars, kept them through a reload
and a death, and the door opened for the second car. Uninstalling with two cars inside: the garage went back to one
visible car, and the second car stayed registered. The other garages were spot-checked on larp the same way (the second
car goes in, both fit, both come back after a reload). The installer was run on two launchers at once (one shared
archive copy) and upgraded 8 save slots.

## How it works

GTA VI decides how many cars a garage holds by the **garage item** the property gets: `garage_01` has one spot,
`garage_02` two (the item catalog, `pack/story000/story000.rpf/data/itemdatabase/catalog_sp.rpf/catalog_sp.zmt`, gives
each property a contents template: property > garage container > `garage_0N`). Where each car parks is in the
real-estate data (`.../levels/americas/script_data.rpf/realestate_data.zmt`): every garage lists points, and a point named
`slotid_vehicle_N` is spot N's position and heading. One-car garages only have spot 0.

For each of the 11 garages the mod:

1. switches its catalog template's indoor `garage_01` to `garage_02`;
2. moves spot 0 to one side and adds spot 1 on the other, both recorded in the game with a real car (and both at the
   floor height of the game's own spot);
3. upgrades the garages you already own in your saves (the catalog only applies when a garage is first given to you):
   the one `garage_01` value of that garage becomes `garage_02`.

The installer does all three from your own files. `data/garages.json` holds the garages and their recorded spots.

## Contributing: more garages

`dev/recorder` is the ViceHook Lua mod the spots were recorded with (ViceHook 0.9.1 or newer; copy its `mod` folder to
`scripts\twocar` next to `ViceMenu.asi`). In a garage, park a car where car 1 should go and use **Record car #1 spot**,
then where car 2 should go and **Record car #2 spot**; it checks the gap and writes `spots.txt`. Offline tests:
`lua tools/test.lua` inside `dev/recorder` (Lua 5.4). `dev/research` has the scripts used to read the catalog, the
real-estate data and saves; `dev/spots-recorded.txt` is the raw recording.

## Changes

- **1.0.1:** two launcher folders that are really one folder (a junction or link, for example a VIctory folder that
  points to darner's) are installed into once; 1.0.0 gave the second name its own 20 GB copy.
- **1.0.0:** first release.

## Credits

- **vicerpf** and **vicerpf-modloader** by 0x000NULL (MIT): reading, rebuilding and loading game archives.
- **GTA VI save editor** by 0x000NULL (MIT): its save core (decrypting, rebuilding and signing saves) is downloaded
  and used by the installer.
- **Save Garage** by NotHGM (GPL-3.0): its notes on how saves store garages (`garage_0N` has N spots) made the save
  step possible. No code from it is used.
- **ViceHook** by 0x000NULL (MIT): the spots were recorded in game with a ViceHook Lua mod.
- **Kerosene's research wiki** (kerosene.gg/research): the item catalog and RPF9 write-ups.

## License

MIT for this package's scripts and data (see LICENSE). The tools it downloads keep their own licences.
