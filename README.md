# Two-Car Garages

![Two-Car Garages: two cars in one garage](docs/title.jpg)

You can easily squeeze two cars into those 1-car garages they sell, so why don't we do that and almost double the
number of vehicles we can register?

This GTA VI story-mode mod turns 11 one-car garages into real two-car garages: every garage sold in the Vice City
Real Estate app, except the small storage unit from the Halifax mission, which really is too small. The game handles
both cars itself: the door opens for the second car, both cars are registered, they come back on their own spots after
you die or reload, and ScooterBros sees them like any other parked car.

It changes two pieces of the game's data (which garage size each property gets, and where each car parks) and
upgrades the garages you already own in your saves. No game files are included: the installer builds the edit from
your own copy.

**Version 1.1.9.** Made for GTA VI 1.0.2.1 (Xbox Series build) running on PC under a compatibility
layer (VIctory, darner, larp and its forks such as VODKA). Story mode only. Not affiliated with Rockstar Games or
Take-Two.

## Quick install

1. Close the game and its launcher.
2. Unzip this folder anywhere.
3. Double-click **Install Two-Car Garages.bat**. If Windows warns about a file from the internet, choose **Run**
   (or **More info > Run anyway**).
4. It lists the folders it found, each labelled with its launcher. **Press Enter, type Y**, and wait a few minutes.
   Then play as usual. If it says **NOT ready yet** for a folder, it also says what is left to do there.

**Cars missing from your garages, or new cars that won't register?** See [Fix My Saves](#fix-my-saves).

**Garages still one-car, or not sure it's on?** Double-click **Check My Setup.bat**. It [changes nothing and tells you](#check-my-setup) what's wrong.

**Your launcher isn't listed?** Drag its folder (the one with `vodka.exe`, `larp.exe` or the like) onto **Install Two-Car
Garages.bat**, or into its window when it asks. **By hand:** type **M** there, and it makes a folder **Copy into your mods
folder** next to itself; copy what's in it into your launcher's mods folder. (It's built from your own game files, so it
can't be a download.) Let the installer upgrade your saves **before** you copy the mod in: let it find them, or drag in your saves folder.

Details, options and uninstalling are below.

## Fix My Saves

The mod and your saves have to match:

- **The mod is on, but a save was never upgraded:** the game parks cars in a second spot that the save doesn't have. Each time you switch
  cars, the one you leave ends up in no garage. After a few of those, new cars can't be registered even though the game shows free spots.
- **A save is upgraded, but the mod isn't on:** the game shows one car in each garage, says your garages are full and takes no new cars.

This can happen if an earlier version installed the mod without finding your saves, if you copied the mod in by hand, if you start the
game from another folder than the one the mod is in, or if you load a save that you downloaded, restored or brought from another PC.

1. Close the game and its launcher.
2. Double-click **Fix My Saves.bat**. It lists the saves folders it found. If yours isn't there, drag it (or your launcher's folder) into
   the window. If the mod isn't working in one of your launchers, it says so: press Enter to install it there too.
3. It backs everything up and upgrades the garages you own.
4. If it says some cars are **in no garage**, there is one more thing to do in the game. Load that save, open ScooterBros and call a car
   that it shows as **active**, not a parked one. Get in, then call the next active one. The one you leave goes into a free garage spot. Do
   that until you have called each active one, then save. (All garages full? Sell a car or buy a garage first.)

**"Couldn't deliver your vehicle", and the camera looks up at the sky?** That is step 4. The game has 5 places for cars in use, for Jason and
Lucia together. Cars in no garage take them up. When all 5 are taken, a parked car can't be delivered and a new one can't be registered,
and buying a garage doesn't help. The active cars still come, because they have a place already.

It only changes the newest version of each save. Installing the mod does the same, so you don't need both. A car the game never added
to your cars can't be brought back.

## Check My Setup

**Check My Setup.bat** only looks; it changes no mod, no save and nothing of the game. It shows:

- each launcher it found, whether the mod is working there and, if not, why;
- when the game was last started with the mod loader from that folder, by which program, and whether the game took this mod's files;
- each story save: how many garages are two-car, which aren't yet, and how many cars are in no garage;
- what to do about it.

Is the launcher you play with missing from the list? Drag its folder onto Check My Setup.bat. The same text goes into **My setup
report.txt** next to it, to send when you ask for help. Your Windows user name is left out. Folder names are in it, so have a look first.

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
- About **10 MB** per launcher. (1.0.x needed a 20 GB archive copy; 1.1.0 removes it.)
- Windows 10 or 11 and an internet connection for the first install.

## Install

1. Back up your saves yourself too, if you like (the installer also does).
2. Close the game and its launcher (the installer also checks, but can't recognise every launcher).
3. Unzip this folder anywhere and double-click **Install Two-Car Garages.bat**.
4. It shows the mods folders and saves folders it found, each labelled with its launcher (larp / LarpCity, VODKA,
   larp-more-better, larp-amd builds, VIctory, darner, and others, see below), and where your saves get backed up. Most people just press Enter.
   If a launcher is missing, or keeps its mods or saves somewhere custom (a launch script that sets `LARP_DATA_DIR` or
   `LARP_MODS_DIR`), drag that folder into the window.
5. Type **Y**. It takes a minute or two.
6. Start the game through your launcher as usual.

What the installer does, in order:

1. Finds the game folder (the one with `game_scarlett_master.exe`), your launchers' mods folders and your saves.
2. Downloads its tools into `%LOCALAPPDATA%\TwoCarGarages\tools`, each from its official release and checked:
   [vicerpf](https://github.com/0x000NULL/vicerpf) v0.5.0 and the mod loader
   [vicerpf-modloader](https://github.com/0x000NULL/vicerpf-modloader) v0.2.7 (both SHA-256 pinned) and, if you don't have Node.js 18 or
   newer, [Node.js](https://nodejs.org) v24.20.0 (checked against nodejs.org's SHASUMS256).
3. Takes the two small archives that hold the garage data out of your game (`catalog_sp.rpf` and `script_data.rpf`
   in the story pack), applies the garage changes, rebuilds just those two with vicerpf (about 9 MB) and checks that
   they read back with exactly those changes.
4. Checks all your saves, copies each saves folder to `%LOCALAPPDATA%\TwoCarGarages\save-backups`, then upgrades the garages from the list
   that each save owns. For that it uses the save core of the
   [GTA VI save editor](https://github.com/0x000NULL/gta6-save-editor) (MIT), downloaded from its official page and
   SHA-256 pinned (kept for next time): if the page has other code by then, the installer stops before it changes anything, until this mod is
   updated. In
   each save it changes one value per garage (the garage item `garage_01` becomes `garage_02`), and only after
   rebuilding the save and checking that it reads back with nothing else changed. A save it can't check is left alone,
   and if writing one fails, its old files are put back. If the installer is closed or the PC goes off in the middle of
   that, running the installer again puts the old files back first, unless that save was changed since.
   This comes before the mod goes in. If a save can't be upgraded, the installer stops and asks; if it finds no story saves, it asks whether you
   have played already.
5. Puts them in each mods folder as loose files (`mods\loose\twocar-garages\story000\...`), which the mod loader
   gives the game in place of its own. Nothing of the game is rebuilt. It adds the loader where there is none, updates
   an official one that is too old for this mod (in larp-more-better: older than 0.2.7) or that this installer had added, and removes 1.0.x's 20 GB archive copy (or its shared link) if it finds it.

Options for the command line (`scripts\install.ps1`): `-DryRun` (build and check everything, but change no mods folder
and no save),
`-GameDir`, `-ModsFolder a,b`, `-SavesFolder a,b`, `-Folder <launcher folder>` (what drag and drop uses), `-Manual` (the folder to copy by hand), `-NoAutoDetect`, `-SkipSaves`, `-SavesOnly` (what Fix My Saves does), `-Check` (what Check My Setup does),
`-Yes` (no questions; it then stops if a save can't be upgraded or none is found. Add `-SkipSaves` if you haven't played yet).

## larp-more-better

It works there since 1.1.2. The official mod loader (vicerpf-modloader) works there from v0.2.7 on, and that is what the installer puts
in. Versions 1.1.2 to 1.1.8 of this mod brought their own build of the loader for larp-more-better. It keeps working, and this version
replaces it with the official one, so you can update the loader like anyone else: the installer knows newer official ones by their signature and leaves them alone. An older official loader that was there is kept and put
back when you uninstall.

Garages still one-car there? Run **Check My Setup.bat** first. If the larp-more-better you start isn't in its list, drag that folder onto it,
then onto the installer.

- **Installed with 1.1.1 or older?** Those said "installed", but their mod loader does nothing in larp-more-better. Run the newest installer.
- **Unpacked a new version into a new folder?** It starts with its own empty mods and saves folders, so run the installer again. An update
  into the same folder (its own updater, or the drop-in zip) keeps the mod. Did you import saves later? Run **Fix My Saves** before you
  play them.
- **Clean Session on?** Then it loads no mods at all. After a crash, the button **Relaunch Without Mods** turns it on, and it stays on until
  you turn it off on the Mods page. The installer tells you if it is on.
- **Installed another mod since?** It may have brought its own `vicerpf_mods.dll`. Run the installer again.
- Only the [11 garages in the list](#the-garages) change, and only the ones you own.

If none of that is it, open an issue with `My setup report.txt`, and `vicerpf_mods.log` from larp-more-better's mods folder after one
start of the game. Folder paths in the log can show your Windows user name: cover it if you don't want it public.

## Uninstall

Close the game and double-click **Uninstall Two-Car Garages.bat**. It removes the mod from every folder it was
installed into (and the mod loader, if the installer added it and nothing else uses it).

Your saves stay upgraded. A garage that holds two cars will show only one without the mod, but the second car is
**not lost**: it stays registered, and when you take it out it becomes your personal car like any other. The game does count it as one too
many, though, so it may say your garages are full and take no new cars. To play on without the mod, sell or move cars until each of those
garages holds one, or go back to a save backup from before the mod.

If you copied the mod into a mods folder by hand, take it out there by hand too: delete `loose\twocar-garages`, and `vicerpf_mods.dll` if no
other mod needs it.

## Questions

**How big is it?** About 9 MB in each mods folder. Version 1.0.x wrote an edited copy of the game's 20 GB story
archive, because the mod loader could only swap whole archives then; since vicerpf-modloader 0.2 it can read loose
files, so 1.1.0 ships just the two small archives that hold the garage data. Installing 1.1.0 over 1.0.x removes the
20 GB copy.

**Do I need to re-run it after copying saves between launchers?** The garage upgrade lives in the save, so it travels
with it. The mod itself has to be in each launcher's mods folder: run the installer again and add that launcher's
folder.

**I restored an old save, or downloaded one.** Run Fix My Saves.bat before you play it.

**My game or my launcher is on another drive.** The installer looks for the game and for launchers on every drive (a
few folders deep, and in AppData, where VODKA's setup puts itself; if the game isn't found, it asks for its folder). If it misses
one, drop the launcher's folder on the installer, or run it from PowerShell in the unzipped folder and name them:
`powershell -ExecutionPolicy Bypass -File scripts\install.ps1 -GameDir D:\Games\GTA6 -ModsFolder C:\path\to\launcher\mods`
(add `-SavesFolder <folder>` for saves it didn't find). Your saves are backed up first either way.

**VODKA on a drive G:?** VODKA can't load loose files from a real drive with the letter G: (says the mod loader's 0.2.6 release
page), so keep its mods folder on another drive. The installer warns you.

**Other launchers.** The installer also looks for ReVIctory, Kovak, MiniXS, Vodka-RDNA, Bogdy's VIctory, Nerr's larp, JustCity, Leila, ReVive,
kestrel-next, DarlingLucia, Palmline, TEQUILA, yotikz, clancy-larp, and what AmericasLauncher and VILauncher build. The mod hasn't been tried in the game on these.
Apart from ReVIctory it uses them only if they have a mods folder already. ReVIctory loads mods only with `VICTORY_MODS=1` (Launch
Overrides), Nerr's larp only with "Load local DLL and ASI mods" on. Kelvaroq can't load this mod.

**Mandy (Leonida)?** The mod works on Mandy 2.2.0 (tried with the files copied in by hand), but the installer doesn't find it by itself yet. Drag
two folders into its window, one after the other: `bin\mods` in Mandy's folder (make it if it isn't there), and `%LOCALAPPDATA%\leonida\data` with its
saves. Both are needed: without the second one, your garages aren't upgraded and cars can end up in no garage.

**The mod loader is switched off?** VODKA's launcher can switch mods off, and a new mod profile there starts with everything off.
Switch `vicerpf_mods.dll` on in it.

**Garages I buy later?** Garages from the list that you buy after installing should come as two-car garages
straight away. We've seen that in one save, but haven't bought one ourselves in a test.

**Other mods?** Plugin mods (ViceHook, Kerosene, Homestead...) don't touch archives and are fine as far as we know.
Other vicerpf mods keep working. If another mod also replaces `catalog_sp.rpf` or `script_data.rpf`, only one of
them can win (for loose files, the mod whose folder name comes first); the installer tells you when it finds one.

**Something went wrong with a save?** Close the game and open `%LOCALAPPDATA%\TwoCarGarages\save-backups`. Each backup is
a folder with a `.txt` of the same name that says which saves folder it is a copy of. Pick the newest one **whose
`.txt` names the saves folder you want to repair** (not one ending in `.incomplete`). **First move everything out of that saves
folder** and keep it somewhere: launchers load the newest version they find there and delete the older ones, so just copying
over it brings nothing back. Then copy everything in the backup into the empty saves folder. These backups are from before the upgrade, so run **Fix My Saves.bat** before you play (or uninstall the mod).
Backups from before 1.1.2 have the saves folder in their name instead.

## Tested

1.1.9 changes which mod loader the installer uses, and what it says about Mandy. The two mod files are the same. With the official v0.2.7,
larp-more-better 0.8.1 and VODKA 0.9.2 read both of the mod's archives and loaded a copied save into the world (VODKA with VISE 1.0.0 and our other
mods beside it). We didn't park a second car in those runs.
27 December, same files and loader: on Anachronic 1.0.1 and larp-more-better 0.9.1 (both with VISE 1.1.0) a second car was parked and saved, and no car
in the save lost its garage. On larp-more-better the game was closed and started again after that, and both cars were still there.
The installer ran in stand-in launcher folders with made-up saves: with no loader, 0.1.1, 0.2.0, 0.2.1, 0.2.6, 0.2.7, our own older build, an
unknown one and a switched-off one, most of them also over 1.1.8, and uninstalled again. For Mandy, dragging in its two folders also ran only
in stand-in folders. The game run on Mandy had the files copied in by hand and loader 0.2.1.

On VODKA and larp (larp forks), GTA VI 1.0.2.1. Port Gellhorn Station Garage held two cars, kept them through a reload
and a death, and the door opened for the second car. Uninstalling with two cars inside: the garage went back to one
visible car, and the second car stayed registered. The other garages were spot-checked on larp the same way (the second
car goes in, both fit, both come back after a reload).

1.1.0's loose files: installed by the installer on VODKA with the official vicerpf-modloader 0.2.1, the game read both
small archives from the loose folder, reached the world and closed normally, with no failed read. The same in
larp-more-better with the loader fix from vicerpf-modloader#1 (Kerosene loaded beside it). The two archives the
installer builds are byte for byte the ones 1.0.x's rebuilt 20 GB archive held. Upgrading a 1.0.x install (three
launchers sharing one 20 GB copy) removed the copy and freed the space.

1.1.5, in the game on VODKA with copies of a real save: with the mod on and the save not upgraded, every car that was switched out ended up in
no garage, and once the game's five places for such cars and the cars in use were full, registering stopped working. With the mod off, the same save parked its cars normally. After the save was
upgraded, the stuck cars that were called and switched out went back into garages, and registering and selling worked again. A second broken save,
repaired with Fix My Saves, did the same (selling wasn't tried there). The new
installer order and Fix My Saves ran in stand-in launcher folders with made-up saves.

1.1.8, in the game on VODKA with copies of a broken save where all 5 places were taken: parked cars could not be delivered. After Fix My Saves
and calling the active cars one after another, each one left went into a garage, parked cars came again, and every car was still there. The mod's
own files are the same. The installer, Fix My Saves and Check My Setup ran in stand-in launcher folders with made-up saves.

1.1.7 changes only the installer and what it says. It ran in stand-in launcher folders with made-up saves, next to 1.1.6 on the same
cases. It was not started in the game again: the files it installs are the same.

1.1.6 changes only the installer, the uninstaller and Fix My Saves. They ran in stand-in launcher folders with made-up saves, next to 1.1.5
on the same cases. It was not started in the game again: the files it installs are the same.

1.1.4: the other launchers, linked and write-protected mods folders, a game on a drive that is gone, dropped folders with special characters
and uninstalling after a copy by hand, in the same kind of stand-in folders.

1.1.3: installing by itself, by drag and drop and by hand, switched-off, unknown and locked mod loaders, and uninstalling, run in stand-in launcher folders with
made-up saves; not run in the game again, since the mod itself is the same.

1.1.2: first install, update, reinstall and uninstall, run in stand-in launcher folders on Windows with a copy of a real save,
also without Node.js. The two archives are the same as before. In larp-more-better 0.8.1 the bundled loader gave the game both
archives. Save writing has its own tests, with failed writes and power cuts (`node dev/tests/save-writing.js`).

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

The installer does all three from your own files. Both data files sit in small archives inside the 20 GB story
archive (`catalog_sp.rpf` about 6 MB, `script_data.rpf` about 3.5 MB); the installer rebuilds just those two and
vicerpf-modloader 0.2 serves them to the game as loose files under the story pack's mount (`story000`).
`data/garages.json` holds the garages and their recorded spots.

## Contributing: more garages

Working on the mod? Read [DEVELOPMENT.md](DEVELOPMENT.md) first.

`dev/recorder` is the ViceHook Lua mod the spots were recorded with (ViceHook 0.9.1 or newer; copy its `mod` folder to
`scripts\twocar` next to `ViceMenu.asi`). In a garage, park a car where car 1 should go and use **Record car #1 spot**,
then where car 2 should go and **Record car #2 spot**; it checks the gap and writes `spots.txt`. Offline tests:
`lua tools/test.lua` inside `dev/recorder` (Lua 5.4). `dev/research` has the scripts used to read the catalog, the
real-estate data and saves; `dev/spots-recorded.txt` is the raw recording.

## Changes

- **1.1.9:** the installer puts in the official mod loader (vicerpf-modloader v0.2.7) in larp-more-better too, where it works now. The build
  this mod used to bring for it is gone, and is replaced if you have it. The garages are the same: if yours work, you don't have to update.
  - Other launchers get v0.2.7 too where the installer adds the loader, or had added it before.
  - Mandy (Leonida): it works on 2.2.0, and the installer says which two folders to drag in.
  - Newer official loaders are left alone.
- **1.1.8:** the save fix checks both halves, and a new setup check. The two mod files are unchanged.
  - **Fix My Saves** also checks that the mod is on. If it isn't, it says so and offers to install it. Upgraded saves without the mod show
    full garages and take no new cars.
  - It says which cars to call, and in which order, when the game says it can't deliver your vehicle. The cause is known now: cars in no
    garage take up the game's 5 places for cars in use.
  - New: **Check My Setup.bat** shows what is on, what isn't and why, and writes a short report you can send. It changes nothing.
  - The installer finds launchers in more places: ones that were started on this PC before, and ones you have a shortcut to.
  - The uninstaller says what an upgraded save does without the mod.
- **1.1.7:** the installer says "Done" only for the folders where the mod can work, and lists them. For any other folder it says **NOT
  ready yet** and why: mod loader switched off, unknown or taken by a virus scanner, another mod that wins, a G: or T: drive, or files you
  still have to copy. In larp-more-better it also sees that Clean Session is on, finds saves you moved elsewhere in its settings, and warns if
  it has no saves of its own yet. It says which garages of a save are two-car already, or that the save owns none of the 11. The mod itself is unchanged: if your garages
  work, there is no need to update.
- **1.1.6:** a careful look at everything that could still go wrong. An update now also covers folders you added by hand last time. The
  installer names a launcher whose saves it didn't find, saves in an older layout, and a `-SavesFolder` that isn't there, instead of just
  saying Done. If another program (cloud sync, say) writes to a save during the upgrade, that save is left alone and nothing is thrown
  away. An update that is interrupted, or finds a file in use, leaves the version you had working. The uninstaller goes on when one folder is locked, and says which one is left. A damaged settings file no longer stops
  either of them. **The steps for restoring a backup were wrong here:** see "Something went wrong with a save?".
- **1.1.5:** fixes cars that end up in no garage and new cars that won't register. **Please update, and let it upgrade your saves.**
  - The installer upgrades your saves first and turns the mod on last. Before, it did it the other way round, so if your saves weren't found
    or couldn't be upgraded, you got the mod without the upgrade, and the game lost track of cars.
  - It stops if a save can't be upgraded, instead of only mentioning it.
  - New: **Fix My Saves.bat**, for a save you restored, downloaded or brought over, or if the mod is already on.
  - It tells you when a save has cars in no garage, and how to get them parked.
  - The save editor's page has a new address.
- **1.1.4:** the installer again. If your garages work, there is nothing to update.
  - It finds more launchers (see "Other launchers"). Not tried in the game on those yet.
  - It works again after the game's drive got another letter. Before, it stopped with an error each time.
  - Dropping a folder with `&`, `,` or `( )` in its path works.
  - A mods folder it can't write to no longer stops the rest of the install, and a leftover, incomplete game folder no longer gets in the way.
  - larp-more-better with a linked mods folder gets the loader that works there.
  - It says so when a virus scanner took one of its tools, and what to delete if you copied the mod by hand.
- **1.1.3:** the installer finds more launchers. The mod itself is unchanged: if your garages work, there is nothing to update.
  - It finds VODKA where its setup program puts it (in the hidden AppData folder), and the saves VODKA keeps there. Before,
    garages you already owned could stay one-car on VODKA.
  - It finds larp-amd builds and other launchers that only have a `larp.exe`. (Not tried in the game on those yet.)
  - Drop your launcher's folder on the installer, or drag it into its window. Or type M for a folder to copy by hand.
  - It knows vicerpf-modloader 0.2.6, and says so when the loader is switched off, when it's one it doesn't know, or when a file is in use.
  - Uninstalling also removes the mod loader in folders that 1.1.0 or 1.1.1 had put it in.
- **1.1.2:** larp-more-better works, and a review of the installer. The mod itself is unchanged: if your garages work, there
  is nothing to update.
  - The installer puts a mod loader with the needed fix into larp-more-better.
  - If Windows blocked one of a save's two files while it was being upgraded, the save could end up broken (the backup
    was fine). Now the old files are put back, also after a closed window or a power cut (run the installer again).
  - Only one installer or uninstaller runs at a time.
  - It notices larp-more-better's running game (it has another program name), and most launchers by the log file they
    keep open beside your saves.
  - The save editor's code is checked before it is used on your saves.
  - Backups have short names, so long folder names no longer stop them, and each is checked to be complete.
  - Folder names with `[ ]` or letters like the Polish l work.
  - It only says your garages were upgraded if they were.
  - Removing old files no longer takes hidden files or text notes of yours with it.
  - If installing stops halfway, the uninstaller still knows what to remove. It also remembers folders on an unplugged
    drive, and leaves a mod loader you have replaced since.
  - Clear messages for failed downloads, another mod that changes the same files, and
    starting it from inside the zip.
- **1.1.1:** the installer no longer skips launchers on another drive than Windows (it stopped with "no mods folder to
  install into"). The mod itself is unchanged: if 1.1.0 installed for you, there is nothing to update.
- **1.1.0:** no more 20 GB: the two small archives are installed as loose files (about 9 MB), which
  vicerpf-modloader 0.2 serves in place of the game's. Installing over 1.0.x removes the 20 GB copy. vicerpf 0.5.0.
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
