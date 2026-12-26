# Two-Car Garages installer. Run "Install Two-Car Garages.bat", or:
#   powershell -ExecutionPolicy Bypass -File install.ps1 [-GameDir <folder>] [-ModsFolder <folder>,...]
#     [-SavesFolder <folder>,...] [-Folder <launcher folder>] [-Dropped] [-Manual] [-NoAutoDetect] [-SkipSaves] [-SavesOnly] [-Check] [-DryRun] [-Yes]
# "Fix My Saves.bat" is this script with -SavesOnly: it upgrades the saves and leaves the mods folders and the game alone,
# unless the mod is missing somewhere and you say it may be installed too.
# "Check My Setup.bat" is this script with -Check: it only looks, and writes what it sees to a text file.
param(
  [string]$GameDir,
  [string[]]$ModsFolder = @(),
  [string[]]$SavesFolder = @(),
  [string]$Folder,
  [switch]$Dropped,
  [switch]$Manual,
  [switch]$NoAutoDetect,
  [switch]$SkipSaves,
  [switch]$SavesOnly,
  [switch]$Check,
  [switch]$DryRun,
  [switch]$Yes
)
. (Join-Path $PSScriptRoot 'common.ps1')
$Root = Split-Path $PSScriptRoot -Parent
$Garages = Join-Path $Root 'data\garages.json'
$Helper = Join-Path $PSScriptRoot 'twocar.js'
# Something was dropped onto the .bat. Windows puts quotes around it only when it has a space, so cmd splits a path with
# an & or a comma in it: the whole command line still has it.
if ($Dropped) {
  $tries = @(); if ("$env:TWOCAR_LINE" -match '(?i)(?:Install Two-Car Garages|Fix My Saves|Check My Setup)\.bat"?\s+(.+)$') { $t = $Matches[1].Trim(); $tries += $t, ($t -replace '"$', '') }
  $tries += "$env:TWOCAR_ARGS"
  foreach ($t in $tries) { $t = $t.Trim('"', ' '); if ($t -and $t.IndexOfAny([IO.Path]::GetInvalidPathChars()) -lt 0 -and (Test-Path -LiteralPath $t)) { $Folder = $t; break } }
  if (-not $Folder) { Write-Host 'What you dropped could not be read. You can drag it into this window in a moment.' -ForegroundColor Yellow }
}
if ($Check) { $SavesOnly = $true; $Yes = $true; $DryRun = $true }     # finds everything as Fix My Saves does, then ends in the report
if ($SavesOnly -and $SkipSaves) { Stop-Install '-SavesOnly and -SkipSaves together leave nothing to do.' }
Enter-Lock
$garageList = (Get-Content -LiteralPath $Garages -Raw | ConvertFrom-Json).garages

if ($Check) { Write-Host "Two-Car Garages ${ModVersion}, setup check: only looks, changes nothing." }
elseif ($SavesOnly) { Write-Host "Two-Car Garages ${ModVersion}, save fixer: gets your saves ready for the mod. Every save is backed up first." }
else { Write-Host "Two-Car Garages ${ModVersion}: makes $($garageList.Count) one-car garages hold two cars (GTA VI 1.0.2.1, story mode)." }
if ($Check) { } elseif ($DryRun) { Write-Warn 'Dry run: downloads its tools, builds and checks everything; changes no mods folder and no save.' } else { Assert-GameClosed }

# ---- 1. the game ---------------------------------------------------------------------------------------------
function Set-Game {
  Write-Step 'Game folder'
  $script:game = Find-GameDir $GameDir
  if (-not $game -or -not (Test-Path -LiteralPath (Join-Path $game 'game_scarlett_master.exe'))) { Stop-Install 'no game folder (the one with game_scarlett_master.exe).' }
  $script:story = Join-Path $game 'pack\story000\story000.rpf'
  if (-not (Test-Path -LiteralPath $story)) { Stop-Install "no pack\story000\story000.rpf in $game." }
  Write-Ok $game
}
if (-not $SavesOnly) { Set-Game }

# ---- 2. where to install -------------------------------------------------------------------------------------
Write-Step 'Finding your launchers'
$mods = New-Object System.Collections.ArrayList
$saves = New-Object System.Collections.ArrayList
$labels = @{}   # folder -> which launcher it's for, shown in the list
function Add-Unique($list, $p, $label) {
  if (-not $p) { return }
  $full = Resolve-RealPath $p                          # one entry per real folder, junctions followed
  $given = [IO.Path]::GetFullPath($p).TrimEnd('\')
  $have = $list | Where-Object { $_ -ieq $full }
  if (-not $have) { [void]$list.Add($full); $labels[$full.ToLower()] = $label + $(if ($given -ine $full) { ", via $given" } else { '' }) }
  elseif ($labels[$full.ToLower()] -notlike "*$label*") { $labels[$full.ToLower()] += " = $label (the same folder)" }
}
function Add-Saves($p, $label) {
  if (-not $p) { return }
  if ($NoAutoDetect -and $SavesFolder -and $label -ne 'given with -SavesFolder') { return }    # a test on copies: only what was named
  foreach ($c in @((Join-Path $p '7952987A\saves'), (Join-Path $p 'saves'), $p)) {
    if ((Test-Path -LiteralPath $c) -and (Split-Path $c -Leaf) -ieq 'saves') { Add-Unique $saves $c $label; $script:savesHits++ }
  }
}
$script:savesHits = 0
# VODKA's launcher keeps its folders in launcher-config.json, beside itself or in %APPDATA%. Not there or not readable: nothing.
function Add-VodkaConfig($dir) {
  $f = Join-Path $dir 'launcher-config.json'
  if (-not (Test-Path -LiteralPath $f)) { return }
  try {
    $p = (Get-Content -LiteralPath $f -Raw -Encoding UTF8 | ConvertFrom-Json).paths
    if ($p.modsDir -and (Test-Path -LiteralPath $p.modsDir -PathType Container)) { Add-Unique $mods $p.modsDir 'VODKA (extra mods folder in its launcher)' }
    if ($p.dataDir) { Add-Saves $p.dataDir 'VODKA (saves folder in its launcher)' }
  } catch { Write-Warn "could not read $f, so VODKA's own folder settings are not used." }
}
$victoryHome = if ($env:VICTORY_HOME) { $env:VICTORY_HOME } else { Join-Path $env:LOCALAPPDATA 'victory' }
$darnerHome = if ($env:DARNER_HOME) { $env:DARNER_HOME } else { Join-Path $env:LOCALAPPDATA 'darner' }
$larpHome = Join-Path $env:LOCALAPPDATA 'larp'
$lmbDirs = @{}  # mods folders that a larp-more-better uses, also when they are linked from elsewhere
$lmbLoaderToo = ''  # a mods folder that a larp-more-better on this PC may use as well: an old loader there is replaced
$ownSaves = @{}  # mods folders of launchers whose own saves were found
$lmbOff = @{}   # mods folders of a larp-more-better that is set to load no mods -> what to do about it
$lmbData = @{}  # mods folders of a larp-more-better that keeps its saves somewhere else -> where
# larp-more-better's settings, in lmb.toml beside its launcher. Only read, never written. Not there or not readable: nothing.
function Read-LmbConfig($top) {
  $f = Join-Path $top 'lmb.toml'
  if (-not (Test-Path -LiteralPath $f -PathType Leaf)) { return }
  try {
    $part = ''
    foreach ($line in @(Get-Content -LiteralPath $f -Encoding UTF8 -ErrorAction Stop)) {
      if ($line -match '^\s*\[+\s*([^\]]+?)\s*\]') { $part = $Matches[1]; continue }
      if ($line -notmatch '^\s*["'']?([A-Za-z0-9_]+)["'']?\s*=\s*(.*?)\s*$') { continue }
      $key = $Matches[1]; $v = $Matches[2]
      # a Windows path typed with single backslashes is taken as it is, as larp-more-better does
      if ($v -match '^"([A-Za-z]:\\(?!\\)[^"]*)"' -or $v -match '^"(\\\\[A-Za-z0-9_.-]+\\[^\\"][^"]*)"') { $v = $Matches[1] }
      elseif ($v -match '^"((?:[^"\\]|\\.)*)"') { $v = [regex]::Replace($Matches[1], '\\(.)', '$1') }
      elseif ($v -match "^'([^']*)'") { $v = $Matches[1] }
      else { $v = ($v -split '[#;]')[0].Trim() }
      $off = if ($part -eq 'mods' -and $key -eq 'clean_launch' -and $v.Trim() -match '^(true|on|1|yes)$') { 'Clean Session is on in larp-more-better, so it loads no mods. Turn it off on its Mods page.' }
      elseif ($part -eq 'overrides' -and $key -eq 'LARP_NO_MODS' -and $v.Trim() -eq '1') { "LARP_NO_MODS is set in $f, so larp-more-better loads no mods. Take that line out." }
      if ($off) { $lmbOff[(Resolve-RealPath (Join-Path $top 'mods')).ToLower()] = $off }
      if ($part -eq 'overrides' -and $key -eq 'LARP_DATA_DIR') {                 # empty: it uses larp's folder in AppData
        $d = if (-not $v) { Join-Path $larpHome 'data' } elseif ([IO.Path]::IsPathRooted($v)) { $v } else { Join-Path $top $v }
        $lmbData[(Resolve-RealPath (Join-Path $top 'mods')).ToLower()] = $d
        Add-Saves $d 'larp release package (portable, set in its launcher)'
      }
    }
  } catch { Write-Warn "could not read $f, so larp-more-better's own settings are not used." }
}
$noMods = @{}   # launchers found without a mods folder -> their folder
$byHand = Resolve-RealPath (Join-Path $Root 'Copy into your mods folder')   # for a launcher the installer can't handle: everything goes here

# A launcher's folder: VODKA, or a larp package (larp-more-better, the larp-amd builds...), whose game may be in its bin folder.
function Add-Launcher($dir, $name) {
  $hits = $script:savesHits
  $top = if ($name -ieq 'larp.exe' -and (Split-Path $dir -Leaf) -ieq 'bin') { Split-Path $dir } else { $dir }
  if ($name -ieq 'vodka.exe') { Add-Unique $mods (Join-Path $top 'mods') 'VODKA'; Add-Saves (Join-Path $top 'data') 'VODKA (portable)'; Add-VodkaConfig $top }
  elseif ($name -ieq 'larp-launcher.exe') { Add-Unique $mods (Join-Path $top 'mods') 'larp release package (larp-more-better...)'; $lmbDirs[(Resolve-RealPath (Join-Path $top 'mods')).ToLower()] = $true; Add-Saves (Join-Path $top 'data') 'larp release package (portable)'; Read-LmbConfig $top }
  else {   # larp and builds of it read %LOCALAPPDATA%\larp\mods; a package can have its own mods folder too
    Add-Unique $mods (Join-Path $larpHome 'mods') 'larp / LarpCity and larp builds made from source'
    if (Test-Path -LiteralPath (Join-Path $top 'mods')) { Add-Unique $mods (Join-Path $top 'mods') 'larp package' }
    Add-Saves (Join-Path $top 'data') 'larp package (portable)'
  }
  if ($script:savesHits -gt $hits) { foreach ($d in @($top) + $(if ($name -ieq 'larp.exe') { $larpHome })) { $ownSaves[(Resolve-RealPath (Join-Path $d 'mods')).ToLower()] = $true } }
}
# One of the launchers this mod hasn't been tried in: its mods folder is beside the program, or beside its bin folder. The
# saves are only upgraded where the mod goes too.
function Add-Other($dir, $name) {
  $dirs = @($dir); if ((Split-Path $dir -Leaf) -ieq 'bin') { $dirs += Split-Path $dir }
  $with = @($dirs | Where-Object { Test-Path -LiteralPath (Join-Path $_ 'mods') -PathType Container })
  if (-not $with) { $noMods[$name] = $dir; return }
  foreach ($d in $with) { Add-Unique $mods (Join-Path $d 'mods') "$name, not tried with this mod yet" }
  foreach ($d in $dirs) { Add-Saves (Join-Path $d 'data') $name }
  if ($name -eq "Bogdy's VIctory") { Add-Saves (Join-Path $env:LOCALAPPDATA 'VIctoryBogdy\data') $name }
}
# A mods folder of larp-more-better (mods, or bin\mods)? Then the whole launcher is added: its settings say where the saves are.
function Add-LmbOf($p) {
  $top = Split-Path ([IO.Path]::GetFullPath($p).TrimEnd('\'))
  if ($top -and (Split-Path $top -Leaf) -ieq 'bin' -and (Test-Path -LiteralPath (Join-Path (Split-Path $top) 'larp-launcher.exe'))) { $top = Split-Path $top }
  if (-not $top -or (Split-Path $p -Leaf) -ine 'mods' -or -not (Test-Path -LiteralPath (Join-Path $top 'larp-launcher.exe'))) { return $false }
  Add-Launcher $top 'larp-launcher.exe'
  return $true
}
# Just a mods folder was given: its launcher's saves are usually in the data folder beside it.
function Add-ModsOnly($p, $label) {
  $k = $saves.Count
  if (Add-LmbOf $p) { return }
  Add-Unique $mods $p $label
  $d = Join-Path (Split-Path ([IO.Path]::GetFullPath($p).TrimEnd('\'))) 'data'
  Add-Saves $d $label
  if ($saves.Count -eq $k -and -not (Test-Path -LiteralPath $d) -and -not $SavesOnly -and -not $SkipSaves) { Write-Note "no saves folder beside $p. Make sure the saves you play with are in the list." }
}
# A folder (or a program, or a shortcut to one) the player gave: a mods folder, a launcher's folder or a saves folder.
function Add-Given($p, $label) {
  if (Test-Path -LiteralPath $p -PathType Leaf) {
    if ($p -like '*.lnk') { try { $p = (New-Object -ComObject WScript.Shell).CreateShortcut($p).TargetPath } catch { } }
    if (-not $p) { return }
    if (-not (Test-Path -LiteralPath $p -PathType Container)) { $p = Split-Path $p }
  }
  if (-not $p -or -not (Test-Path -LiteralPath $p)) { return }
  $p = [IO.Path]::GetFullPath($p)
  if ((Split-Path $p -Leaf) -ieq 'mods') { Add-ModsOnly $p $label; return }
  if ([IO.File]::Exists((Join-Path $p 'game_scarlett_master.exe'))) { Add-Saves (Join-Path $p 'data') $label; $isLauncher = $true }   # the game's folder: only saves can be there
  foreach ($d in @($p, (Join-Path $p 'bin'))) {
    foreach ($n in @('vodka.exe', 'larp-launcher.exe', 'larp.exe')) { if (Test-Path -LiteralPath (Join-Path $d $n)) { Add-Launcher $d $n; $isLauncher = $true } }
    foreach ($n in $OtherExes.Keys) { if (Test-Path -LiteralPath (Join-Path $d $n)) { Add-Other $d $OtherExes[$n]; $isLauncher = $true } }
  }
  if ((Split-Path $p -Leaf) -ieq 'bin' -and (Test-Path -LiteralPath (Join-Path (Split-Path $p) 'larp-launcher.exe'))) { Add-Launcher (Split-Path $p) 'larp-launcher.exe'; $isLauncher = $true }
  if ($isLauncher) { return }
  if (Test-Path -LiteralPath (Join-Path $p 'mods') -PathType Container) { Add-Unique $mods (Join-Path $p 'mods') $label; Add-Saves (Join-Path $p 'data') $label; return }
  $k = $script:savesHits; Add-Saves $p $label
  # A mods folder can have any name (LARP_MODS_DIR): this one has mods in it.
  if ($script:savesHits -eq $k -and ((Test-Path -LiteralPath (Join-Path $p 'vicerpf_mods.dll')) -or (Test-Path -LiteralPath (Join-Path $p 'ViceHook.dll')) -or (Test-Path -LiteralPath (Join-Path $p 'loose') -PathType Container) -or @(Get-ChildItem -LiteralPath $p -Filter *.asi -File -ErrorAction SilentlyContinue).Count)) { Add-ModsOnly $p $label }
}
if (-not $NoAutoDetect) {
  if (Test-Path -LiteralPath $larpHome) {
    Add-Unique $mods (Join-Path $larpHome 'mods') 'larp / LarpCity and larp builds made from source'
    Add-Saves (Join-Path $larpHome 'data') 'larp / LarpCity (their shared saves folder)'
  }
  if (Test-Path -LiteralPath $victoryHome) { Add-Unique $mods (Join-Path $victoryHome 'mods') 'VIctory'; Add-Saves (Join-Path $victoryHome 'data') 'VIctory' }
  if (Test-Path -LiteralPath $darnerHome) { Add-Unique $mods (Join-Path $darnerHome 'mods') 'darner'; Add-Saves (Join-Path $darnerHome 'data') 'darner' }
  if ($env:LARP_MODS_DIR) { Add-Unique $mods $env:LARP_MODS_DIR 'LARP_MODS_DIR' }
  if ($env:LARP_DATA_DIR) { Add-Saves $env:LARP_DATA_DIR 'LARP_DATA_DIR' }
  Write-Note 'larp / LarpCity, VIctory and darner use fixed folders (found). Now looking for VODKA and larp release'
  Write-Note 'packages like larp-more-better, which keep their mods beside themselves; this can take a minute...'
  # larp packages (larp-more-better...) have larp-launcher.exe and load <its folder>\mods.
  $found = @(Find-Programs | Where-Object { $LauncherExes -contains $_.Name })
  foreach ($f in $found) { if ($f.Name -ne 'larp.exe' -or -not ($found | Where-Object { $_.Name -eq 'larp-launcher.exe' -and ($_.Folder -ieq $f.Folder -or $_.Folder -ieq (Split-Path $f.Folder)) })) { Add-Launcher $f.Folder $f.Name } }
  foreach ($f in @(Find-Programs | Where-Object { $OtherExes.ContainsKey($_.Name) })) { Add-Other $f.Folder $OtherExes[$f.Name] }
  if ($env:LARP_MODS_DIR -and ($found | Where-Object { $_.Name -eq 'larp-launcher.exe' })) { $lmbLoaderToo = (Resolve-RealPath $env:LARP_MODS_DIR) }
  if ($env:APPDATA) {
    foreach ($v in @('app.skuza.vodka', 'VODKA'), @('app.vglalala.vodka-rdna', 'Vodka-RDNA')) {
      $vodkaHome = Join-Path $env:APPDATA $v[0]
      Add-VodkaConfig $vodkaHome
      Add-Saves (Join-Path $vodkaHome 'data') $v[1]
    }
  }
  # Launchers with a folder of their own in AppData. ReVIctory is known to load mods from there; the others count only when
  # the mods folder is there already.
  $homes = @(@('ReVIctory', $env:LOCALAPPDATA, 'revictory'), @('Vodka-RDNA', $env:APPDATA, 'app.vglalala.vodka-rdna'), @('Kovak', $env:APPDATA, 'app.kovak'),
    @('MiniXS', $env:LOCALAPPDATA, 'minixs'), @('Larp-AMD', $env:LOCALAPPDATA, 'CNF-Larp-AMD'), @("Bogdy's VIctory", $env:LOCALAPPDATA, 'VIctoryBogdy'),
    @('JustCity', $env:LOCALAPPDATA, 'JustCity'), @('Leila', $env:LOCALAPPDATA, 'Leila'), @('kestrel-next', $env:LOCALAPPDATA, 'kestrel-next'),
    @('ReVive', $env:LOCALAPPDATA, 'VictoryX\game'), @('DarlingLucia', $env:LOCALAPPDATA, 'DarlingLucia'), @('Palmline', $env:LOCALAPPDATA, 'palmline'), @('TEQUILA', $env:LOCALAPPDATA, 'tequila'))
  foreach ($h in $homes) {
    if (-not $h[1]) { continue }
    $dir = Join-Path $h[1] $h[2]; $m = Join-Path $dir 'mods'
    if (-not (Test-Path -LiteralPath $dir -PathType Container)) { continue }
    if ($h[0] -ne 'ReVIctory' -and -not (Test-Path -LiteralPath $m -PathType Container)) { continue }
    Add-Unique $mods $m "$($h[0]), not tried with this mod yet"; Add-Saves (Join-Path $dir 'data') $h[0]
    $noMods.Remove($h[0])
  }
  $beside = @($game)
  if ($SavesOnly) {                                      # no game was looked up: every place it may be, without asking
    $beside = @($GameDir) + @(Find-Programs | Where-Object { $_.Name -ieq 'game_scarlett_master.exe' } | ForEach-Object Folder)
    try { $beside += (Get-Content -LiteralPath (Join-Path $App 'config.json') -Raw -ErrorAction Stop | ConvertFrom-Json).GameDir } catch { }
  }
  foreach ($g in $beside) { if ($g) { Add-Saves (Join-Path $g 'data') 'beside the game (VODKA)' } }
  # Folders added by hand in an earlier install: the search may not find them, and an old version left on there would lose cars.
  $rec = Read-Record
  foreach ($m in @($rec.Mods)) { if ($m.Path -and -not $m.ByHand -and $m.Path -ine $byHand -and ((Test-Path -LiteralPath (Join-Path $m.Path $LooseRel)) -or (Test-Path -LiteralPath (Join-Path $m.Path $ArchiveRel)))) { Add-Unique $mods $m.Path 'from an earlier install'; [void](Add-LmbOf $m.Path) } }
  foreach ($s in @($rec.Saves)) { if ($s -and (Test-Path -LiteralPath $s -PathType Container)) { Add-Unique $saves $s 'from an earlier install' } }
}
# (powershell -File passes "a,b" as one string: split lists here)
foreach ($m in ($ModsFolder | ForEach-Object { if (Test-Path -LiteralPath $_) { $_ } else { $_ -split '[,;]' } } | Where-Object { $_.Trim() })) { Add-ModsOnly $m.Trim() 'given with -ModsFolder' }
if ($Folder) {
  $n = $mods.Count; $k = $saves.Count; Add-Given $Folder.Trim('"', ' ') 'the folder you dropped'
  if ($mods.Count -eq $n -and $saves.Count -eq $k) { Write-Note "the folder you dropped adds nothing: it was found already (see the list), or it isn't a launcher's folder." }
}
if ($Manual) { Add-Unique $mods $byHand 'for you to copy by hand' }
foreach ($s in ($SavesFolder | ForEach-Object { if (Test-Path -LiteralPath $_) { $_ } else { $_ -split '[,;]' } } | Where-Object { $_.Trim() })) {
  $k = $script:savesHits; Add-Saves $s.Trim() 'given with -SavesFolder'
  if ($script:savesHits -eq $k) { Stop-Install "no saves folder at $($s.Trim()) (given with -SavesFolder). It has to be a folder called saves, or the data folder that holds it." }
}

# Launchers whose own saves weren't found, while other saves were. Only said, not a reason to stop: nothing may have been played there.
function Get-WithoutSaves {
  if ($SkipSaves -or -not $saves.Count) { return }
  $all = @($saves | ForEach-Object { $labels[$_.ToLower()] })
  if (($all -join ' ') -match 'added by you|given with|you dropped') { return }
  $have = @($all | Where-Object { $_ -notmatch '\(portable' -or $_ -match ' = ' }) -join ' '     # another launcher's own saves don't count for this one
  foreach ($m in $mods) {
    if ($ownSaves[$m.ToLower()] -or $lmbData[$m.ToLower()]) { continue }
    if ($lmbDirs[$m.ToLower()]) { $m; continue }            # its saves are beside it: the ones in AppData are another launcher's
    $l = $labels[$m.ToLower()]
    $kind = foreach ($k in 'VODKA', 'Vodka-RDNA', "Bogdy's VIctory", 'ReVIctory', 'larp', 'VIctory', 'darner') { if ($l -like "$k*") { $k; break } }
    if ($kind -and $have -notmatch [regex]::Escape($kind)) { $m }
  }
}
# larp-more-better's settings name a saves folder, but no saves from there are in the list. Not for a test on copies.
function Get-LmbMissing($m) {
  $d = $lmbData[$m.ToLower()]
  if (-not $d -or $SkipSaves -or ($NoAutoDetect -and $SavesFolder)) { return }
  $real = (Resolve-RealPath $d) + '\'
  if (-not ($saves | Where-Object { "$_\".StartsWith($real, [StringComparison]::OrdinalIgnoreCase) })) { return $d }
}
# Can the mod work in this mods folder as it is now? Nothing: yes. Otherwise what is wrong. Only looks.
# larp packages and larp-more-better take vicerpf_mods.dll from the first of three folders that has one, and that loader reads the loose folder beside itself.
function Get-Effective($m) {
  $top = Split-Path $m; $larpHomeMods = Join-Path $larpHome 'mods'
  $in = if ($lmbDirs[$m.ToLower()] -or (Test-Lmb $m)) { @($m, (Join-Path $top 'bin\mods'), $larpHomeMods) }
  elseif ("$($labels[$m.ToLower()])" -like '*larp package*') { @($(if (Test-Path -LiteralPath (Join-Path $top 'larp.exe')) { if (Split-Path $top) { Join-Path (Split-Path $top) 'mods' } }), $m, (Join-Path $top 'bin\mods'), $larpHomeMods) }
  foreach ($d in @($in)) { if ($d -and (Test-Path -LiteralPath (Join-Path $d 'vicerpf_mods.dll'))) { return $d } }
  return $m
}
# A build of the loader this mod doesn't know may be fine (a newer one, say): a remark, not a problem.
function Test-UnknownLoader($m) { $f = Join-Path (Get-Effective $m) 'vicerpf_mods.dll'; $h = Get-Sha $f; return [bool]($h -and $h -ne $PatchedLoaderSha256 -and -not (Test-Official $h) -and -not (Test-NewerLoader $f)) }
# The oldest official loader that works in this mods folder.
function Get-LoaderNeed($m) { if ($lmbDirs[$m.ToLower()] -or (Test-Lmb $m) -or $m -ieq $lmbLoaderToo -or $m -ieq $byHand) { "vicerpf-modloader $LmbLoader" } else { 'vicerpf-modloader v0.2.0' } }
function Get-ModProblems($m) {
  $e = Get-Effective $m; $lmb = [bool]($lmbDirs[$m.ToLower()] -or (Test-Lmb $m))
  if ((Test-Path -LiteralPath (Join-Path $e $ArchiveRel)) -and -not (Test-Path -LiteralPath (Join-Path $e $LooseRel))) { return 'only a rebuilt story000.rpf is there: version 1.0.x of this mod, which needs an update, or another mod' }
  $gone = @($LooseFiles | Where-Object { $f = Join-Path (Join-Path $e $LooseRel) $_; -not (Test-Path -LiteralPath $f) -or (Get-Item -LiteralPath $f).Length -lt 1000 })
  if ($gone.Count -eq $LooseFiles.Count) { "the mod's files are not there" } elseif ($gone.Count) { "one of the mod's two files is missing: $(Split-Path $gone[0] -Leaf)" }
  $dll = Join-Path $e 'vicerpf_mods.dll'
  if (-not (Test-Path -LiteralPath $dll)) {
    if (@('disabled', 'off') | Where-Object { Test-Path -LiteralPath "$dll.$_" }) { "the mod loader (vicerpf_mods.dll) is switched off: switch it on in your launcher's mods page" } else { 'the mod loader (vicerpf_mods.dll) is not there' }
  } else {
    $h = Get-Sha $dll
    if (-not $h) { "the mod loader (vicerpf_mods.dll) can't be read: a virus scanner or another program may be blocking it" }
    elseif ($OlderLoaders.ContainsKey($h)) { if ($lmb -and -not (Test-LmbLoader $OlderLoaders[$h])) { "the mod loader there ($($OlderLoaders[$h])) is too old for larp-more-better" } elseif ($NoLooseLoaders -contains $OlderLoaders[$h]) { 'the mod loader there is too old' } }
  }
  if ($lmbOff[$m.ToLower()]) { $lmbOff[$m.ToLower()] }
  if (($m -match '^[GT]:\\' -and $lmb) -or ($m -like 'G:\*' -and $labels[$m.ToLower()] -like '*VODKA*')) { "the game can't load the mod's files from a drive with this letter" }
  $loose = Join-Path $e 'loose'   # tested first: on a drive that isn't there, Get-ChildItem doesn't know -Directory and stops the script
  foreach ($o in @(if (Test-Path -LiteralPath $loose) { Get-ChildItem -LiteralPath $loose -Directory -ErrorAction SilentlyContinue })) {
    if ([string]::CompareOrdinal($o.Name.ToLower(), $ModName) -lt 0 -and ($LooseFiles | Where-Object { Test-Path -LiteralPath (Join-Path $o.FullName $_) })) { "the mod '$($o.Name)' changes the same game files, and the game takes that one" }
  }
}
function Show-Plan {
  Write-Host ''
  if (-not $SavesOnly) { Write-Host 'The mod goes into these mods folders:' }
  if ($SavesOnly) { }
  elseif ($mods.Count -eq 0) { Write-Warn '(none found)' } else { $mods | ForEach-Object { Write-Note ($_ + '   [' + $labels[$_.ToLower()] + ']') } }
  Write-Host ('These saves folders get their garages upgraded. Each is backed up first, to ' + (Join-Path $App 'save-backups') + ':')
  if ($SkipSaves) { Write-Warn '(skipped: -SkipSaves)' } elseif ($saves.Count -eq 0) { Write-Warn '(none found)' } else { $saves | ForEach-Object { Write-Note ($_ + '   [' + $labels[$_.ToLower()] + ']') } }
  if (-not $SavesOnly) { foreach ($m in @(Get-WithoutSaves)) { Write-Warn "No saves were found for the launcher of $m. If you have played there, add its saves folder too, or its cars can end up in no garage." } }
  foreach ($m in $mods) { $d = Get-LmbMissing $m; if ($d) { Write-Warn "larp-more-better in $(Split-Path $m) keeps its saves in $d, but there are none there now. If they are on a drive that isn't connected, connect it and run this again before you play." } }
  # its launcher makes this folder on first use
  if (-not $NoAutoDetect -and -not $lmbDirs.Count -and (Test-Path -LiteralPath (Join-Path $env:LOCALAPPDATA 'larp-more-better'))) { Write-Warn 'larp-more-better was used on this PC, but its folder was not found. If you play it, add that folder too (the one with larp-launcher.exe).' }
}
if ($Check) { . (Join-Path $PSScriptRoot 'check.ps1'); exit 0 }
Show-Plan
if (-not $SavesOnly) { foreach ($n in $noMods.Keys) { Write-Warn "$n was found in $($noMods[$n]), but it has no mods folder. If it can load mods, make a folder called mods there and run this again." } }
if (-not $SavesOnly -and -not $NoAutoDetect -and (Test-Path -LiteralPath (Join-Path $env:LOCALAPPDATA 'Leonida'))) { Write-Note "Do you play on Mandy (Leonida)? It isn't in the list by itself. Drag its bin\mods folder into this window, and then $(Join-Path $env:LOCALAPPDATA 'leonida\data') for its saves." }
if (-not $Yes) {
  Write-Host ''
  if ($SavesOnly) { Write-Host $(if ($saves.Count) { 'Are the saves you play with in the list? Then just press Enter.' } else { 'Your saves were not found.' }) -ForegroundColor Cyan }
  elseif ($mods.Count) { Write-Host 'Are your launcher and the saves you play with in the lists? Then just press Enter.' -ForegroundColor Cyan }
  else { Write-Host 'Your launcher was not found.' -ForegroundColor Cyan }
  Write-Host "Is it missing? Drag its folder (the one with vodka.exe, larp.exe...) from Explorer into this window and press Enter."
  Write-Host 'The same goes for a mods or saves folder you keep somewhere else.'
  if (-not $SavesOnly) { Write-Host 'Does that not work either? Type M: then you get a folder to copy into your mods folder yourself.' }
  while ($true) {
    $p = (Read-Host 'Drag a folder here, or press Enter to continue').Trim('"', "'", ' ')
    if (-not $p) { if (($SavesOnly -and $saves.Count) -or (-not $SavesOnly -and $mods.Count)) { break }; if ((Read-Host $(if ($SavesOnly) { 'There is no saves folder yet. Stop here? (Y/N)' } else { 'There is no mods folder to install into yet. Stop here? (Y/N)' })) -match '^[Yy]') { Write-Host 'Cancelled: nothing was changed.'; exit 0 }; continue }
    if ($p -ieq 'm' -and -not $SavesOnly) { Add-Unique $mods $byHand 'for you to copy by hand'; Write-Ok "it will be made in: $byHand"; continue }
    Write-Note 'checking it...'
    if (-not (Test-Path -LiteralPath $p)) { Write-Warn "no such folder: $p"; continue }
    $n = $mods.Count; $k = $saves.Count; $noMods.Clear()
    Add-Given $p 'added by you'
    if ($noMods.Count -and -not $SavesOnly) { Write-Warn "that launcher has no mods folder. If it can load mods, make a folder called mods in it, then drag it here again."; continue }
    if (-not $SavesOnly) { for ($x = $n; $x -lt $mods.Count; $x++) { Write-Ok ('added as a MODS folder: ' + $mods[$x]) } }
    for ($x = $k; $x -lt $saves.Count; $x++) { Write-Ok ('added as a SAVES folder: ' + $saves[$x]) }
    if ($SavesOnly -and $saves.Count -eq $k) { Write-Warn 'no new saves folder there: it is in the list already, or it is not a saves folder or a launcher with one.' }
    elseif ($mods.Count -eq $n -and $saves.Count -eq $k -and (Test-Path -LiteralPath (Join-Path $p 'game_scarlett_master.exe'))) { Write-Warn "that is the game's folder. Your launcher's folder is needed: the one with vodka.exe, larp.exe or the like." }
    elseif ($mods.Count -eq $n -and $saves.Count -eq $k) { Write-Warn "nothing new there: it is in the list already, or it isn't a launcher's, mods or saves folder." }
  }
  Write-Host ''
  Write-Host 'The final list (check the folders you added are in it):' -ForegroundColor Cyan
  Show-Plan
}
if ($SavesOnly) {
  if (-not $saves.Count) { Stop-Install "no saves folder was found. Drop your launcher's folder, or its saves folder, onto Fix My Saves.bat." }
  # Upgraded saves without the mod are no good either: the game then sees garages that are full, and refuses new cars.
  $off = @($mods | Where-Object { $_ -ine $byHand -and @(Get-ModProblems $_).Count })
  if ($off.Count) {
    Write-Host ''
    Write-Warn "The mod is NOT working in:"
    foreach ($m in $off) { Write-Warn "   $m   [$($labels[$m.ToLower()])]"; Get-ModProblems $m | ForEach-Object { Write-Warn "      $_" } }
    Write-Warn 'If you play there, fixed saves are not enough: without the mod the game says your garages are full and takes no new cars.'
    if (-not $Yes -and -not $DryRun -and (Read-Host 'Install the mod there too, along with fixing your saves? Press Enter for yes, or type N for just the saves') -notmatch '^\s*[Nn]') {
      $g = Find-GameDir $GameDir
      if (-not (Test-GameDir $g)) { Write-Warn "The game's folder was not found, so the mod can't be installed now. Your saves can still be fixed." }
      else {
        # not where its own saves weren't found: there the mod would go in beside saves that aren't upgraded
        $GameDir = $g; if (-not $NoAutoDetect) { Add-Saves (Join-Path $g 'data') 'beside the game (VODKA)' }
        $wait = @(Get-WithoutSaves | Where-Object { $off -contains $_ }); foreach ($m in $wait) { $mods.Remove($m) }
        if ($wait.Count) { Write-Warn 'Not installed there, because no saves were found for it. Run Install Two-Car Garages.bat and drag its saves folder in:'; $wait | ForEach-Object { Write-Warn "   $_" } }
        if ($mods.Count) { $SavesOnly = $false; Set-Game; Show-Plan }
      }
    }
  } elseif (-not $mods.Count) { Write-Warn "No launcher's mods folder was found, so it could not be checked that the mod is on. Fixed saves need the mod." }
  if ($SavesOnly -and -not $Yes -and (Read-Host 'Back up and fix these saves now? (Y/N)') -notmatch '^[Yy]') { Write-Host 'Cancelled: nothing was changed.'; exit 0 }
}
if (-not $SavesOnly) {
if ($mods.Count -eq 0) { Stop-Install "no launcher was found. Drop your launcher's folder (the one with vodka.exe, larp.exe or the like) onto Install Two-Car Garages.bat." }
if ($SkipSaves -and -not $Yes -and -not $DryRun -and (Read-Host "Saves are skipped. Are the ones you play with upgraded already, or haven't you played yet? (Y/N)") -notmatch '^[Yy]') {
  Stop-Install 'run this again without -SkipSaves: it upgrades your saves first.'
}
Write-Host ''
Write-Note 'The mod adds about 10 MB to each mods folder: two small edited archives, which the mod loader gives the'
Write-Note 'game as loose files. Nothing of the game is rebuilt. (Version 1.0.x wrote a 20 GB archive copy; it is removed.)'
if (-not $Yes) {
  $a = Read-Host 'Install now? (Y/N)'
  if ($a -notmatch '^[Yy]') { Write-Host 'Cancelled: nothing was changed.'; exit 0 }
}
}

# ---- 3. tools ---------------------------------------------------------------------------------------------------
Write-Step 'Tools'
New-Item -ItemType Directory -Force $App | Out-Null
if (-not $SavesOnly) {
  $vicerpf = Get-Vicerpf; Write-Ok "vicerpf: $vicerpf"
  $loader = Get-Loader; Write-Ok "mod loader ${LoaderVersion}: $loader"
}
$node = Get-Node; Write-Ok "Node.js: $node"
if (-not $SavesOnly) {
$exe = Join-Path $game 'game_scarlett_master.exe'
Save-Json @{ GameDir = $game } (Join-Path $App 'config.json')

# ---- 4. build the edit from your own game files ------------------------------------------------------------------
Write-Step 'Building the edit from your game files'
$work = Join-Path $App 'build'
if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force }
New-Item -ItemType Directory -Force $work | Out-Null
# 1. the two small archives, as your game has them
$orig = Join-Path $work 'orig'
Invoke-Vicerpf $vicerpf @('extract', $story, '-p', 'data/itemdatabase/catalog_sp.rpf', '-o', $orig, '--exe', $exe)
Invoke-Vicerpf $vicerpf @('extract', $story, '-p', 'levels/americas/script_data.rpf', '-o', $orig, '--exe', $exe)
$origCat = Join-Path $orig 'story000.rpf\data\itemdatabase\catalog_sp.rpf'
$origRea = Join-Path $orig 'story000.rpf\levels\americas\script_data.rpf'
if (-not (Test-Path -LiteralPath $origCat) -or -not (Test-Path -LiteralPath $origRea)) { Stop-Install 'vicerpf did not extract the two archives (is this build 1.0.2.1?).' }
# 2. their garage data as XML, and the garage changes on it
Invoke-Vicerpf $vicerpf @('convert', "$origCat/catalog_sp.zmt", '-o', (Join-Path $work 'catalog'), '--exe', $exe)
Invoke-Vicerpf $vicerpf @('convert', "$origRea/realestate_data.zmt", '-o', (Join-Path $work 'realestate'), '--exe', $exe)
$cat = @(Get-ChildItem -LiteralPath (Join-Path $work 'catalog') -Recurse -Filter *.zmt.xml)
$rea = @(Get-ChildItem -LiteralPath (Join-Path $work 'realestate') -Recurse -Filter *.zmt.xml)
if ($cat.Count -ne 1 -or $rea.Count -ne 1) { Stop-Install 'vicerpf did not convert the two files (is this build 1.0.2.1?).' }
$edits = Join-Path $work 'edits'
& $node $Helper build $cat[0].FullName $rea[0].FullName $Garages $edits
if ($LASTEXITCODE -ne 0) { Stop-Install 'building the edit failed (see above).' }
$editCat = Join-Path $edits 'pack\story000\story000.rpf\data\itemdatabase\catalog_sp.rpf\catalog_sp.zmt.xml'
$editRea = Join-Path $edits 'pack\story000\story000.rpf\levels\americas\script_data.rpf\realestate_data.zmt.xml'
# 3. rebuild just those two archives: a small folder holding them stands in for the game folder
$mini = Join-Path $work 'mini'; $miniMod = Join-Path $work 'mini-mod'; $packed = Join-Path $work 'packed'
New-Item -ItemType Directory -Force $mini, (Join-Path $miniMod 'catalog_sp.rpf'), (Join-Path $miniMod 'script_data.rpf') | Out-Null
Copy-Item -LiteralPath $origCat, $origRea $mini
Copy-Item -LiteralPath $editCat (Join-Path $miniMod 'catalog_sp.rpf')
Copy-Item -LiteralPath $editRea (Join-Path $miniMod 'script_data.rpf')
Invoke-Vicerpf $vicerpf @('mod', 'pack', $mini, $miniMod, '-o', $packed, '--exe', $exe)
$newCat = Join-Path $packed 'catalog_sp.rpf'; $newRea = Join-Path $packed 'script_data.rpf'
if (-not (Test-Path -LiteralPath $newCat) -or -not (Test-Path -LiteralPath $newRea)) { Stop-Install 'vicerpf did not write the two archives.' }
# 4. check: read back, they hold exactly the garage changes
$readBack = Join-Path $work 'check'
Invoke-Vicerpf $vicerpf @('convert', "$newCat/catalog_sp.zmt", '-o', $readBack, '--exe', $exe)
Invoke-Vicerpf $vicerpf @('convert', "$newRea/realestate_data.zmt", '-o', $readBack, '--exe', $exe)
function Get-XmlData($f) { ((Get-Content -LiteralPath $f -Raw) -replace "`r", '' -replace '(?m)^\s*<!--.*-->\s*\n', '') }   # the data, without comments
foreach ($pair in @(@('catalog_sp.zmt.xml', $editCat), @('realestate_data.zmt.xml', $editRea))) {
  $back = @(Get-ChildItem -LiteralPath $readBack -Recurse -Filter $pair[0])
  if ($back.Count -ne 1 -or (Get-XmlData $back[0].FullName) -cne (Get-XmlData $pair[1])) {
    Stop-Install "the rebuilt $($pair[0]) does not read back as the garage changes."
  }
}
Write-Ok ('built and checked: two archives, {0:N1} MB' -f (((Get-Item -LiteralPath $newCat).Length + (Get-Item -LiteralPath $newRea).Length) / 1MB))
}

# ---- 5. saves, before the mod goes in ------------------------------------------------------------------------------
# With the mod's files on, a save whose garages are still garage_01 loses cars: the game picks the second spot, which such a
# garage doesn't have, and the car you switch out of ends up in no garage (tested in the game, 2026-12-23). So every save is
# checked first, then upgraded, and the mod's files go in last. The other way round (save upgraded, files off) loses nothing.
# Cars in no garage: what the player has to do in the game. twocar.js writes it when there are any.
function Show-StillToDo { if ($env:TWOCAR_NOTE -and (Test-Path -LiteralPath $env:TWOCAR_NOTE)) { Write-Host ''; Get-Content -LiteralPath $env:TWOCAR_NOTE | ForEach-Object { Write-Host $_ -ForegroundColor Yellow } } }
# Said at every stop before the mod goes in: an earlier version may still be on.
function Stop-BeforeMod($t, [switch]$Quiet) {
  $rec = Read-Record
  $on = @(@($mods) + @($rec.Mods | ForEach-Object { $_.Path }) | Where-Object { $_ -and ((Test-Path -LiteralPath (Join-Path $_ $LooseRel)) -or (Test-Path -LiteralPath (Join-Path $_ $ArchiveRel))) } | Sort-Object -Unique)
  if ($on.Count) {
    Write-Host ''
    Write-Warn 'The mod from an earlier install is still on in:'; $on | ForEach-Object { Write-Warn "   $_" }
    Write-Warn "Don't play a save that isn't upgraded with it. Until this works, you can turn the mod off with Uninstall Two-Car Garages.bat."
  }
  Show-StillToDo
  if ($Quiet) { Write-Host $t; exit 2 }
  Stop-Install $t
}
$risk = "With the mod on, a save that isn't upgraded can lose track of your cars: they end up in no garage."
$savesState = if ($SkipSaves) { 'skipped' } elseif (-not $saves.Count) { 'none' } else { 'ok' }
if ($savesState -eq 'ok') {
  Write-Step 'Upgrading the garages you own in your saves'
  $modState = 'Nothing was changed.'
  $html = Join-Path $App 'editor.html'; $core = Join-Path $App 'savecore'
  & $node $Helper check-core $core
  if ($LASTEXITCODE -ne 0) {
    $changed = $false
    foreach ($url in $EditorUrls) {                      # the next address if one is gone or has another page now
      $code = 1
      if (-not (Get-Download $url $html -MayFail)) { continue }
      & $node $Helper extract-core $html $core
      $code = $LASTEXITCODE
      if ($code -eq 0) { break }
      if ($code -eq 4) { $changed = $true }
    }
    if ($code -ne 0 -and $changed) { Stop-BeforeMod "the save editor this needs for your saves has changed, so your saves were not touched. $modState Look for a newer version of Two-Car Garages." }
    if ($code -ne 0) { Stop-BeforeMod "could not prepare the save editor core (see above), so your saves were not touched. $modState Check your internet connection and run this again." }
  }
  $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'; $n = 0
  $env:TWOCAR_NOTE = Join-Path $App 'still-to-do.txt'; if (Test-Path -LiteralPath $env:TWOCAR_NOTE) { Remove-Item -LiteralPath $env:TWOCAR_NOTE -Force }
  $storySaves = $false; $notReady = @(); $withStory = @(); $unwritten = $false
  Write-Note 'checking every save first, about 10 seconds for each...'
  foreach ($s in $saves) {
    Write-Note $s
    if (-not $DryRun) {
      Assert-GameClosed @($s)
      & $node $Helper recover $s                        # an earlier run that was interrupted: its old save first
      if ($LASTEXITCODE -ne 0) { Stop-Install "an earlier run was interrupted in $s and could not be sorted out. See 'Something went wrong with a save?' in the README." }
    }
    & $node $Helper saves $core $s $Garages
    $code = $LASTEXITCODE
    if (@(0, 2, 5) -notcontains $code) { Stop-BeforeMod "checking $s failed (see above). $modState" }
    if ($code -ne 5) { $storySaves = $true; $withStory += $s }
    if ($code -eq 2) { $savesState = 'partly'; $notReady += $s }
  }
  if ($notReady.Count -and $SavesOnly) { Write-Warn "Some saves or garages can't be fixed: see 'left alone' above. $risk Don't play those." }
  elseif ($notReady.Count) {
    Write-Warn "Some saves or garages can't be upgraded: see 'left alone' above. $risk"
    if (-not $DryRun) {
      if ($Yes) { Stop-BeforeMod "this version was not installed. $modState To install it anyway, run this without -Yes." }
      if ((Read-Host "Install anyway? Then don't play the saves that were left alone. (Y/N)") -notmatch '^[Yy]') { Stop-BeforeMod 'Stopped: nothing was changed.' -Quiet }
    }
  }
  foreach ($s in $withStory) {
    if ($DryRun) { continue }
    Write-Note $s
    Assert-GameClosed @($s)
    # A short name (Windows paths end at 260 characters, saves have long ones); a text file says where it came from. It
    # is called .incomplete until it is checked.
    $n++; $backup = Join-Path $App ("save-backups\$stamp-$n-" + [guid]::NewGuid().ToString('N').Substring(0, 6)); $part = "$backup.incomplete"
    New-Item -ItemType Directory -Force (Split-Path $backup) | Out-Null
    try {
      Copy-Item -LiteralPath $s $part -Recurse
      $from = @(Get-ChildItem -LiteralPath $s -Recurse -File -Force); $to = @(Get-ChildItem -LiteralPath $part -Recurse -File -Force)
      if ($from.Count -ne $to.Count) { throw 'the copy is not complete' }
      foreach ($f in $from) {
        $c = $part + $f.FullName.Substring($s.Length)
        if ((Get-FileHash -LiteralPath $f.FullName).Hash -ne (Get-FileHash -LiteralPath $c).Hash) { throw "$($f.Name) was not copied right" }
      }
      if (Test-Path -LiteralPath $backup) { throw "$backup exists already" }
      Set-Content -LiteralPath "$backup.txt" -Value (@("Copy of $s") + $(if ($notReady -contains $s) { 'Not all saves in it could be read when it was made: a backup from before that may be better. See the README.' })) -Encoding UTF8
      [IO.Directory]::Move($part, $backup)
    } catch { Stop-Install "could not back up $s ($($_.Exception.Message)), so it was left as it was, and nothing after it was done. Run this again." }
    Write-Note "backed up to $backup"
    Assert-GameClosed @($s)
    Write-Note 'upgrading, about 10 seconds for each save. Please leave this window open...'
    & $node $Helper saves $core $s $Garages --write
    switch ($LASTEXITCODE) {
      0 { }
      2 { $savesState = 'partly'; if ($notReady -notcontains $s) { $unwritten = $true }; Write-Warn 'some saves or garages were left alone (see above).' }
      3 { Stop-Install "a save in $s could not be written, nor its old files put back. Close every program that uses your saves and run this again: it puts them back. If that doesn't work, move everything out of $s, copy everything in $backup into it, then run Fix My Saves.bat before you play." }
      4 { Stop-Install "the save editor files could not be read, so no garages were upgraded in $s. Run this again." }
      { $_ -eq 5 -or $_ -eq 6 } { $savesState = 'partly'; $unwritten = $true; Write-Warn 'a save could not be written, so it was left as it was (see above).' }
      default { Stop-Install "upgrading the saves in $s stopped unexpectedly (see above). Run this again: it sorts out anything left unfinished. A backup is in $backup." }
    }
  }
  if ($unwritten -and -not $SavesOnly) {                  # it was fine a moment ago: something has it open
    Write-Warn "Close every program that uses your saves (cloud sync, save tools) and run this again. $risk"
    if ($Yes) { Stop-BeforeMod 'this version was not installed. The other saves are upgraded, which does no harm.' }
    if ((Read-Host "Install anyway? Then don't play the saves that were left alone. (Y/N)") -notmatch '^[Yy]') { Stop-BeforeMod 'Stopped: the mod was not installed. The other saves are upgraded, which does no harm.' -Quiet }
  }
  if (-not $storySaves) { $savesState = 'nostory' }
  $noStory = @($saves | Where-Object { $withStory -notcontains $_ })
}
function Show-NoStory { if ($noStory.Count) { Write-Warn 'No story saves were found in these. If you play there, run this again and drag the right saves folder in:'; $noStory | ForEach-Object { Write-Warn "   $_" } } }
if ($SavesOnly) {
  Write-Host ''
  if ($savesState -eq 'nostory') { Write-Warn 'No story saves were found in these folders, so there was nothing to fix. Run this again and drag in the saves folder you play with.'; exit 1 }
  if ($DryRun) { Write-Host 'Dry run finished: no save was changed.' -ForegroundColor Green }
  elseif ($savesState -eq 'ok') {
    Write-Host 'Done: the saves in these folders are ready for Two-Car Garages:' -ForegroundColor Green
    $withStory | ForEach-Object { Write-Host "   $_" }
    if ($off.Count) { Write-Warn 'The mod itself is still NOT working in these. Run Install Two-Car Garages.bat before you play there:'; $off | ForEach-Object { Write-Warn "   $_" } }
    $on = @($mods | Where-Object { $off -notcontains $_ -and $_ -ine $byHand })
    if ($on.Count) { Write-Host 'The mod is installed in:'; $on | ForEach-Object { Write-Host "   $_   [$($labels[$_.ToLower()])]" } }
    elseif (-not $off.Count) { Write-Warn 'The mod itself was not checked. If it is not installed yet, run Install Two-Car Garages.bat.' }
    Write-Host 'If you start the game from another folder, run this again and drag that folder in.'
  } else { Write-Warn "Finished, but some saves or garages are NOT ready: see 'left alone' above. $risk Don't play those." }
  if (-not $DryRun) { Write-Host 'Save backups are in:'; Write-Host "   $(Join-Path $App 'save-backups')" }
  Show-NoStory
  Show-StillToDo
  if ($savesState -eq 'partly') { exit 2 }
  exit 0
}
if (-not $DryRun -and $savesState -ne 'ok' -and $savesState -ne 'partly') {
  $what = switch ($savesState) { 'skipped' { 'Your saves are skipped.' } 'none' { 'No saves folder was found.' } default { 'No story saves were found.' } }
  Write-Warn "$what $risk"
  if ($savesState -ne 'skipped') {
    if ($Yes) { Stop-BeforeMod 'this version was not installed. Name your saves folder with -SavesFolder <folder>, or add -SkipSaves if you have not played yet.' }
    if ((Read-Host 'Have you already played the story in this launcher? (Y/N)') -notmatch '^[Nn]') {
      Stop-BeforeMod "your saves have to be upgraded first, so this version was not installed. Run this again and drag your saves folder into the window when it asks."
    }
  }
}

# ---- 6. install into each mods folder (after the saves: see 5) --------------------------------------------------------------------------
# 1.0.x wrote a rebuilt 20 GB story000.rpf (vicerpf mod install) or a hard link to one: take it out of this folder.
function Remove-OldArchive($m, $prev) {
  $mj = Join-Path $m 'vicerpf\mods.json'
  if ((Test-Path -LiteralPath $mj) -and ((Get-Content -LiteralPath $mj -Raw | ConvertFrom-Json).mods | Where-Object { $_.name -eq $ModName })) {
    Invoke-Vicerpf $vicerpf @('mod', 'uninstall', $game, $ModName, '--mods', $m)
    Write-Ok "$m : the 1.0.x archive copy is removed"
  } elseif ($prev -and $prev.Method -eq 'link' -and (Test-Path -LiteralPath (Join-Path $m $ArchiveRel))) {
    Remove-Item -LiteralPath (Join-Path $m $ArchiveRel) -Force
    Write-Ok "$m : the 1.0.x shared archive link is removed"
  }
  foreach ($d in @('rpf\pack\story000', 'rpf\pack', 'rpf')) {
    $p = Join-Path $m $d
    if ((Test-Path -LiteralPath $p) -and -not (Get-OtherFiles $p)) { Remove-Item -LiteralPath $p -Recurse -Force }
  }
}
$old = Read-Record
# Mods folders where the files are in, but the mod can't work (yet) -> why. Said at the end, in place of 'Done'.
$notYet = @{}
function Add-NotYet($m, $why) { $notYet[$m] = @($notYet[$m] | Where-Object { $_ }) + $why }
$installed = New-Object System.Collections.ArrayList
if (-not $DryRun) {
  Write-Step 'Installing'
  Assert-GameClosed @($saves)
  # The record is written as each folder is done, a new folder's before its files, so the uninstaller knows about all of
  # them even if this stops halfway. Folders from an earlier install keep their old entry until their turn is over.
  $keep = if ($old) { @($old.Mods | Where-Object { $p = $_.Path; -not ($mods | Where-Object { $_ -ieq $p }) }) } else { @() }
  function Save-Record {
    $done = @($installed | ForEach-Object Path)
    $before = if ($old) { @($old.Mods | Where-Object { $p = $_.Path; ($mods | Where-Object { $_ -ieq $p }) -and $done -notcontains $p }) } else { @() }
    $known = @($saves) + @($old.Saves | Where-Object { $_ -and $saves -notcontains $_ })
    Save-Json @{ Version = $ModVersion; Game = $game; Date = (Get-Date -Format s); Mods = @($installed) + $before + $keep; Saves = $known } $Record
  }
  $failed = @(); $failedIn = @()
  foreach ($m in $mods) { try {
    New-Item -ItemType Directory -Force $m | Out-Null
    $prev = if ($old) { $old.Mods | Where-Object { $_.Path -ieq $m } } else { $null }
    Remove-OldArchive $m $prev
    # the mod loader: 0.2 or newer reads loose files
    $dll = Join-Path $m 'vicerpf_mods.dll'
    $was = if (Test-Path -LiteralPath $dll) { (Get-FileHash -LiteralPath $dll -Algorithm SHA256).Hash.ToLower() } else { '' }
    $lmb = (Test-Lmb $m) -or $lmbDirs[$m.ToLower()] -or $m -ieq $lmbLoaderToo -or $m -ieq $byHand        # by hand: may be for larp-more-better
    # switched off in VODKA's launcher: a second copy beside it would work, but the launcher then can't switch either
    $parked = if (-not $was) { @('disabled', 'off') | Where-Object { Test-Path -LiteralPath "$dll.$_" } } else { $null }
    $there = if ($parked) { Get-Sha "$dll.$(@($parked)[0])" } else { $was }
    # ours, and still the same one. The build for larp-more-better only ever came from this mod.
    $added = [bool]($there -and ($there -eq $PatchedLoaderSha256 -or ($prev -and $prev.AddedLoader -and $there -eq (Get-RecordedLoader $prev))))
    # Loader: the one that is ours there now. The new one's hash goes in when it is in place, or a copy that fails would leave a wrong record.
    $entry = [pscustomobject]@{ Path = $m; Method = 'loose'; AddedLoader = ($added -or -not ($was -or $parked)); Loader = $(if ($added) { $there } else { $LoaderSha256 }); ByHand = ($m -ieq $byHand) }
    [void]$installed.Add($entry); Save-Record
    $official = if ($OlderLoaders.ContainsKey($was)) { $OlderLoaders[$was] } elseif ($NewerLoaders.ContainsKey($was)) { $NewerLoaders[$was] } else { '' }
    if ($parked) {
      $again = if ($lmb -and $OlderLoaders.ContainsKey($there) -and -not (Test-LmbLoader $OlderLoaders[$there])) { ' Then close the launcher and run this again: that loader is too old for larp-more-better, and this replaces it.' }
      Add-NotYet $m "the mod loader is switched off. Switch vicerpf_mods.dll on in your launcher's mods page.$again"
      Write-Warn "$m : the mod loader (vicerpf_mods.dll) is switched off here. Switch it on in your launcher's mods page, or garages stay one-car."
    }
    elseif (-not $was) { Copy-Whole $loader $dll; Write-Ok "$m : mod loader $LoaderVersion added" }
    elseif ($was -eq $LoaderSha256) {
      # Put in by the player, not by an earlier run: the older one that was put aside here is out of date, and mustn't come back.
      $aside = Join-Path $m $KeptLoader
      if (-not $added -and (-not $prev -or (Get-RecordedLoader $prev) -ne $LoaderSha256) -and (Test-Path -LiteralPath $aside) -and (Test-Official (Get-Sha $aside))) { Remove-Item -LiteralPath $aside -Force }
    }
    elseif ($was -eq $PatchedLoaderSha256) { Copy-Whole $loader $dll; $entry.Loader = $LoaderSha256; Write-Ok "$m : this mod's own build of the mod loader replaced by the official $LoaderVersion" }
    elseif ($OlderLoaders.ContainsKey($was) -and (($lmb -and -not (Test-LmbLoader $official)) -or $added -or $NoLooseLoaders -contains $official -or $official -eq 'v0.2.0')) {
      if ($lmb -and -not $added) { Copy-Whole $dll (Join-Path $m $KeptLoader) }              # put back by the uninstaller
      Copy-Whole $loader $dll; $entry.Loader = $LoaderSha256; Write-Ok "$m : mod loader updated from $official to $LoaderVersion"
    }
    elseif ($official) { $entry.AddedLoader = $false; Write-Ok "$m : mod loader $official is here already" }
    elseif (Test-NewerLoader $dll) { $entry.AddedLoader = $false; Write-Ok "$m : a mod loader newer than $LoaderVersion is here already" }
    else {
      $entry.AddedLoader = $false; $need = Get-LoaderNeed $m
      Add-NotYet $m "a mod loader this installer doesn't know is there. It is fine if it is $need or newer. If garages stay one-car, delete vicerpf_mods.dll in this folder and run this again."
      Write-Warn "$m : another build of the mod loader is here, left alone (this mod needs $need or newer here)"
    }
    # these letters mean something else inside the game (seen in the launchers' code, not tried)
    if ($m -like 'G:\*' -and $labels[$m.ToLower()] -like '*VODKA*') { Add-NotYet $m "VODKA can't load this mod's files from a drive with the letter G:. Move this mods folder to another drive (with VODKA, if it is inside VODKA's folder) and run this again." }
    if ($m -match '^[GT]:\\' -and $m -ine $byHand -and ($lmbDirs[$m.ToLower()] -or (Test-Lmb $m))) { Add-NotYet $m "larp-more-better can't load this mod's files from a drive with the letter G: or T:. Move it to another drive and run this again." }
    if ($lmbOff[$m.ToLower()]) { Add-NotYet $m $lmbOff[$m.ToLower()] }
    if (Get-LmbMissing $m) { Add-NotYet $m "its saves are set to be in $($lmbData[$m.ToLower()]), but none were found there. If you have played there, connect that drive and run this again before you play. If you haven't yet, it is ready." }
    Save-Record
    # another mod with the same files: the loader takes the folder whose name comes first
    foreach ($o in @(Get-ChildItem -LiteralPath (Join-Path $m 'loose') -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -ine $ModName })) {
      if ($LooseFiles | Where-Object { Test-Path -LiteralPath (Join-Path $o.FullName $_) }) {
        Write-Warn "$m : the mod '$($o.Name)' changes the same game files. Only one of the two can work: the one whose folder name comes first."
        if ([string]::CompareOrdinal($o.Name.ToLower(), $ModName.ToLower()) -lt 0) { Add-NotYet $m "the mod '$($o.Name)' changes the same game files, and the game takes that one. Use only one of the two: remove '$($o.Name)' from the loose folder, or uninstall this mod." }
      }
    }
    # the two small archives, as loose files under the story pack's mount
    $dst = Join-Path $m $LooseRel
    # Copied beside it first and moved in as one, so the game never gets one without the other. Not in loose: the loader reads all of that.
    $side = Get-Beside $m; $tmp = Join-Path $side "$ModName.new"
    if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force }
    foreach ($pair in @(@($newCat, $LooseFiles[0]), @($newRea, $LooseFiles[1]))) {
      $to = Join-Path $tmp $pair[1]
      New-Item -ItemType Directory -Force (Split-Path $to) | Out-Null
      Copy-Item -LiteralPath $pair[0] $to
      if ((Get-FileHash -LiteralPath $pair[0]).Hash -ne (Get-FileHash -LiteralPath $to).Hash) { throw "$(Split-Path $to -Leaf) was not copied right" }
    }
    New-Item -ItemType Directory -Force (Split-Path $dst) | Out-Null
    $aside = Join-Path $side "$ModName.old"
    if (Test-Path -LiteralPath $aside) { Remove-Item -LiteralPath $aside -Recurse -Force }
    if (Test-Path -LiteralPath $dst) { [IO.Directory]::Move($dst, $aside) }
    try { [IO.Directory]::Move($tmp, $dst) } catch { if (Test-Path -LiteralPath $aside) { [IO.Directory]::Move($aside, $dst) }; throw }
    if (Test-Path -LiteralPath $aside) { Remove-Item -LiteralPath $aside -Recurse -Force -ErrorAction SilentlyContinue }
    Write-Ok "$m : installed"
  } catch {
    $why = if ($_.Exception -is [UnauthorizedAccessException]) { 'If it is under Program Files, run the installer as administrator.' } else { 'Close the game, its launcher and anything else that uses this folder, then run this again.' }
    $failed += "$m : a file there could not be written ($($_.Exception.Message)). $why"; $failedIn += $m; Write-Warn $failed[-1]
  } }
  if ($failed.Count -eq $mods.Count) { Show-StillToDo; Stop-Install ('the mod could not be put into any mods folder: see above.' + $(if ($savesState -eq 'ok') { ' Your saves are ready for it already, so just run this again.' } else { ' Run this again.' })) }
}

Write-Host ''
if ($DryRun) {
  Write-Host 'Dry run finished: no mods folder and no save was changed.' -ForegroundColor Green
  if ($savesState -eq 'partly') { Write-Warn 'Some saves or garages could not be upgraded (see above).'; exit 2 }
  exit 0
}
# A last look: everything that went in is still there. Virus scanners take files away a moment later.
foreach ($m in $mods) {
  if ($failedIn -contains $m) { continue }
  $gone = @(for ($x = 0; $x -lt 2; $x++) { $f = Join-Path (Join-Path $m $LooseRel) $LooseFiles[$x]; if (-not (Test-Path -LiteralPath $f) -or (Get-Item -LiteralPath $f).Length -ne (Get-Item -LiteralPath @($newCat, $newRea)[$x]).Length) { Split-Path $f -Leaf } })
  $dll = Join-Path $m 'vicerpf_mods.dll'
  if (-not (Test-Path -LiteralPath $dll) -and -not (@('disabled', 'off') | Where-Object { Test-Path -LiteralPath "$dll.$_" })) { $gone += 'vicerpf_mods.dll' }
  if ($gone.Count) { Add-NotYet $m "$($gone -join ' and ') went missing right after it was copied. A virus scanner may have taken it: allow it there, then run this again." }
  if ($m -ieq $byHand) { Add-NotYet $m "one step is left for you: copy everything in this folder (the loose folder and vicerpf_mods.dll) into your launcher's mods folder." }
}
$ready = @($mods | Where-Object { $failedIn -notcontains $_ -and -not $notYet[$_] })
if ($ready.Count) {
  Write-Host 'Done: the mod is installed. Start the game through your launcher as usual.' -ForegroundColor Green
  Write-Host "Two-Car Garages $ModVersion is ready in:"
  $ready | ForEach-Object { Write-Host "   $_   [$($labels[$_.ToLower()])]" }
}
$waiting = @($mods | Where-Object { $notYet[$_] -and $failedIn -notcontains $_ })
if ($waiting.Count) {
  Write-Warn $(if ($ready.Count) { 'NOT ready yet in:' } else { "NOT ready yet: the mod's files are in, but something is left to do." })
  foreach ($m in $waiting) { Write-Warn "   $m"; $notYet[$m] | ForEach-Object { Write-Warn "      $_" } }
}
if ($failed.Count) { Write-Warn 'NOT installed in:'; $failed | ForEach-Object { Write-Warn "   $_" } }
switch ($savesState) {
  'ok' { Write-Host 'The garages from the list that you own are two-car garages now, in the saves in:' }
  'partly' { Write-Warn "Not every save could be upgraded: don't play the ones that were left alone (see above). The saves looked at are in:" }
  'skipped' { Write-Warn "Your saves were skipped. $risk Run this again without -SkipSaves before you play a save from before today." }
  'nostory' { Write-Warn "No story saves were found, so there was nothing to upgrade. $risk If you have some, run this again and drag your saves folder in before you play." }
  'none' { Write-Warn "No saves folder was found. $risk If you have saves, run this again and drag your saves folder in before you play." }
}
if ($savesState -eq 'ok' -or $savesState -eq 'partly') {
  $withStory | ForEach-Object { Write-Host "   $_" }
  Write-Host 'Only the 11 garages in the README change, and only the ones you own. Your other garages stay as they are.'
  Show-NoStory
  Write-Host 'Do you add, download or restore a save later, or play with saves in another folder? Run this again before you play it.'
  Write-Host 'Save backups are in:'
  Write-Host "   $(Join-Path $App 'save-backups')"
}
$into = ($mods | ForEach-Object { $labels[$_.ToLower()] }) -join ' '
if ($into -cmatch 'ReVIctory') { Write-Warn 'ReVIctory only loads mods with VICTORY_MODS=1: set it under Launch Overrides in its launcher.' }
if ($into -match 'Nerr') { Write-Warn "Nerr's larp only loads mods when 'Load local DLL and ASI mods' is on, on its Mods page." }
Show-StillToDo

