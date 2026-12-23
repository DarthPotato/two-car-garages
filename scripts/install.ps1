# Two-Car Garages installer. Run "Install Two-Car Garages.bat", or:
#   powershell -ExecutionPolicy Bypass -File install.ps1 [-GameDir <folder>] [-ModsFolder <folder>,...]
#     [-SavesFolder <folder>,...] [-NoAutoDetect] [-SkipSaves] [-DryRun] [-Yes]
param(
  [string]$GameDir,
  [string[]]$ModsFolder = @(),
  [string[]]$SavesFolder = @(),
  [switch]$NoAutoDetect,
  [switch]$SkipSaves,
  [switch]$DryRun,
  [switch]$Yes
)
. (Join-Path $PSScriptRoot 'common.ps1')
$Root = Split-Path $PSScriptRoot -Parent
$Garages = Join-Path $Root 'data\garages.json'
$Helper = Join-Path $PSScriptRoot 'twocar.js'
Enter-Lock
$garageList = (Get-Content -LiteralPath $Garages -Raw | ConvertFrom-Json).garages

Write-Host "Two-Car Garages ${ModVersion}: makes $($garageList.Count) one-car garages hold two cars (GTA VI 1.0.2.1, story mode)."
if ($DryRun) { Write-Warn 'Dry run: downloads its tools, builds and checks everything; changes no mods folder and no save.' } else { Assert-GameClosed }

# ---- 1. the game ---------------------------------------------------------------------------------------------
Write-Step 'Game folder'
$game = Find-GameDir $GameDir
if (-not $game -or -not (Test-Path -LiteralPath (Join-Path $game 'game_scarlett_master.exe'))) { Stop-Install 'no game folder (the one with game_scarlett_master.exe).' }
$story = Join-Path $game 'pack\story000\story000.rpf'
if (-not (Test-Path -LiteralPath $story)) { Stop-Install "no pack\story000\story000.rpf in $game." }
Write-Ok $game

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
  foreach ($c in @((Join-Path $p '7952987A\saves'), (Join-Path $p 'saves'), $p)) {
    if ((Test-Path -LiteralPath $c) -and (Split-Path $c -Leaf) -ieq 'saves') { Add-Unique $saves $c $label; return }
  }
}
$victoryHome = if ($env:VICTORY_HOME) { $env:VICTORY_HOME } else { Join-Path $env:LOCALAPPDATA 'victory' }
$darnerHome = if ($env:DARNER_HOME) { $env:DARNER_HOME } else { Join-Path $env:LOCALAPPDATA 'darner' }
$larpHome = Join-Path $env:LOCALAPPDATA 'larp'
if (-not $NoAutoDetect) {
  if (Test-Path -LiteralPath $larpHome) {
    Add-Unique $mods (Join-Path $larpHome 'mods') 'larp / LarpCity and larp builds made from source'
    Add-Saves (Join-Path $larpHome 'data') 'larp / LarpCity / larp-more-better (their shared saves folder)'
  }
  if (Test-Path -LiteralPath $victoryHome) { Add-Unique $mods (Join-Path $victoryHome 'mods') 'VIctory'; Add-Saves (Join-Path $victoryHome 'data') 'VIctory' }
  if (Test-Path -LiteralPath $darnerHome) { Add-Unique $mods (Join-Path $darnerHome 'mods') 'darner'; Add-Saves (Join-Path $darnerHome 'data') 'darner' }
  if ($env:LARP_MODS_DIR) { Add-Unique $mods $env:LARP_MODS_DIR 'LARP_MODS_DIR' }
  if ($env:LARP_DATA_DIR) { Add-Saves $env:LARP_DATA_DIR 'LARP_DATA_DIR' }
  Write-Note 'larp / LarpCity, VIctory and darner use fixed folders (found). Now looking for VODKA and larp release'
  Write-Note 'packages like larp-more-better, which keep their mods beside themselves; this can take a minute...'
  foreach ($v in (Find-LayerExes 'vodka.exe' 5)) { Add-Unique $mods (Join-Path $v.DirectoryName 'mods') 'VODKA'; Add-Saves (Join-Path $v.DirectoryName 'data') 'VODKA (portable)' }
  # larp release packages (larp-more-better...) have larp-launcher.exe and load <its folder>\mods; larp itself (and
  # builds made from source) read %LOCALAPPDATA%\larp\mods, found above. Old larp.exe copies are not searched.
  foreach ($l in (Find-LayerExes 'larp-launcher.exe' 6)) { Add-Unique $mods (Join-Path $l.DirectoryName 'mods') 'larp release package (larp-more-better...)'; Add-Saves (Join-Path $l.DirectoryName 'data') 'larp release package (portable)' }
}
# (powershell -File passes "a,b" as one string: split lists here)
foreach ($m in ($ModsFolder | ForEach-Object { $_ -split '[,;]' } | Where-Object { $_.Trim() })) { Add-Unique $mods $m.Trim() 'given with -ModsFolder' }
foreach ($s in ($SavesFolder | ForEach-Object { $_ -split '[,;]' } | Where-Object { $_.Trim() })) { Add-Saves $s.Trim() 'given with -SavesFolder' }

function Show-Plan {
  Write-Host ''
  Write-Host 'The mod goes into these mods folders:'
  if ($mods.Count -eq 0) { Write-Warn '(none found)' } else { $mods | ForEach-Object { Write-Note ($_ + '   [' + $labels[$_.ToLower()] + ']') } }
  Write-Host ('These saves folders get their garages upgraded. Each is backed up first, to ' + (Join-Path $App 'save-backups') + ':')
  if ($SkipSaves) { Write-Warn '(skipped: -SkipSaves)' } elseif ($saves.Count -eq 0) { Write-Warn '(none found)' } else { $saves | ForEach-Object { Write-Note ($_ + '   [' + $labels[$_.ToLower()] + ']') } }
}
Show-Plan
if (-not $Yes) {
  Write-Host ''
  Write-Host 'Most people just press Enter here.' -ForegroundColor Cyan
  Write-Host 'Only if a launcher of yours keeps its mods or saves somewhere custom (a launch script setting'
  Write-Host 'LARP_DATA_DIR or LARP_MODS_DIR, a portable install) and it is missing above: paste that folder.'
  while ($true) {
    $p = (Read-Host 'Paste a folder, or press Enter to continue').Trim('"', ' ')
    if (-not $p) { break }
    Write-Note 'checking it...'
    if (-not (Test-Path -LiteralPath $p)) { Write-Warn "no such folder: $p"; continue }
    if ((Split-Path $p -Leaf) -ieq 'mods') {
      $before = $mods.Count; Add-Unique $mods $p 'added by you'
      if ($mods.Count -gt $before) { Write-Ok ('added as a MODS folder: ' + $mods[$mods.Count - 1]) } else { Write-Warn 'that mods folder is already in the list' }
    } else {
      $before = $saves.Count; Add-Saves $p 'added by you'
      if ($saves.Count -gt $before) { Write-Ok ('added as a SAVES folder: ' + $saves[$saves.Count - 1]) }
      else {
        $already = @($saves | Where-Object { $_ -ieq [IO.Path]::GetFullPath((Join-Path $p '7952987A\saves')).TrimEnd('\') -or $_ -ieq [IO.Path]::GetFullPath($p).TrimEnd('\') })
        if ($already) { Write-Warn 'that saves folder is already in the list' } else { Write-Warn 'not a mods folder, and no saves in it (expected ...\data or ...\saves)' }
      }
    }
  }
  Write-Host ''
  Write-Host 'The final list (check the folders you added are in it):' -ForegroundColor Cyan
  Show-Plan
}
if ($mods.Count -eq 0) { Stop-Install 'no mods folder to install into. Run again with -ModsFolder <folder>.' }
Write-Host ''
Write-Note 'The mod adds about 10 MB to each mods folder: two small edited archives, which the mod loader gives the'
Write-Note 'game as loose files. Nothing of the game is rebuilt. (Version 1.0.x wrote a 20 GB archive copy; it is removed.)'
if (-not $Yes) {
  $a = Read-Host 'Install now? (Y/N)'
  if ($a -notmatch '^[Yy]') { Write-Host 'Cancelled: nothing was changed.'; exit 0 }
}

# ---- 3. tools ---------------------------------------------------------------------------------------------------
Write-Step 'Tools'
New-Item -ItemType Directory -Force $App | Out-Null
$vicerpf = Get-Vicerpf; Write-Ok "vicerpf: $vicerpf"
$loader = Get-Loader; Write-Ok "mod loader ${LoaderVersion}: $loader"
$node = Get-Node; Write-Ok "Node.js: $node"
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
$check = Join-Path $work 'check'
Invoke-Vicerpf $vicerpf @('convert', "$newCat/catalog_sp.zmt", '-o', $check, '--exe', $exe)
Invoke-Vicerpf $vicerpf @('convert', "$newRea/realestate_data.zmt", '-o', $check, '--exe', $exe)
function Get-XmlData($f) { ((Get-Content -LiteralPath $f -Raw) -replace "`r", '' -replace '(?m)^\s*<!--.*-->\s*\n', '') }   # the data, without comments
foreach ($pair in @(@('catalog_sp.zmt.xml', $editCat), @('realestate_data.zmt.xml', $editRea))) {
  $back = @(Get-ChildItem -LiteralPath $check -Recurse -Filter $pair[0])
  if ($back.Count -ne 1 -or (Get-XmlData $back[0].FullName) -ne (Get-XmlData $pair[1])) {
    Stop-Install "the rebuilt $($pair[0]) does not read back as the garage changes."
  }
}
Write-Ok ('built and checked: two archives, {0:N1} MB' -f (((Get-Item -LiteralPath $newCat).Length + (Get-Item -LiteralPath $newRea).Length) / 1MB))

# ---- 5. install into each mods folder --------------------------------------------------------------------------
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
$lmbLeft = $false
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
  foreach ($m in $mods) {
    New-Item -ItemType Directory -Force $m | Out-Null
    $prev = if ($old) { $old.Mods | Where-Object { $_.Path -ieq $m } } else { $null }
    Remove-OldArchive $m $prev
    # the mod loader: 0.2 or newer reads loose files
    $dll = Join-Path $m 'vicerpf_mods.dll'
    $was = if (Test-Path -LiteralPath $dll) { (Get-FileHash -LiteralPath $dll -Algorithm SHA256).Hash.ToLower() } else { '' }
    $added = [bool]($prev -and $prev.AddedLoader -and $was -eq (Get-RecordedLoader $prev $old.Version))   # ours, and still the same one
    $lmb = Test-Lmb $m
    $use = $loader; $useHash = $LoaderSha256; $useName = $LoaderVersion
    if ($lmb) {
      if ((Test-Path -LiteralPath $LmbLoader) -and (Get-FileHash -LiteralPath $LmbLoader -Algorithm SHA256).Hash.ToLower() -eq $LmbLoaderSha256) { $use = $LmbLoader; $useHash = $LmbLoaderSha256; $useName = "$LoaderVersion for larp-more-better" }
      elseif ($was -eq $LmbLoaderSha256) { $useHash = $LmbLoaderSha256 }                     # installed already: all it needs
      else { $lmbLeft = $true; Write-Warn "$m : loader\vicerpf_mods.dll is missing from this package (did a virus scanner take it?). Without it garages stay one-car in larp-more-better." }
    }
    $entry = [pscustomobject]@{ Path = $m; Method = 'loose'; AddedLoader = ($added -or -not $was); Loader = $useHash }
    [void]$installed.Add($entry); Save-Record
    $official = if ($was -eq $LoaderSha256) { $LoaderVersion } elseif ($OlderLoaders.ContainsKey($was)) { $OlderLoaders[$was] } elseif ($NewerLoaders.ContainsKey($was)) { $NewerLoaders[$was] } else { '' }
    if (-not $was) { Copy-Item -LiteralPath $use $dll; Write-Ok "$m : mod loader $useName added" }
    elseif ($was -eq $useHash) { }
    elseif ($was -eq $LmbLoaderSha256) { $entry.AddedLoader = $false }                       # works everywhere
    elseif ($lmb -and $useHash -eq $LmbLoaderSha256 -and $official) {                        # an official one does nothing there
      if (-not $added) { Copy-Item -LiteralPath $dll (Join-Path $m $KeptLoader) -Force }
      Copy-Item -LiteralPath $use $dll -Force; Write-Ok "$m : mod loader $official replaced by $useName"
    }
    elseif ($OlderLoaders.ContainsKey($was)) { Copy-Item -LiteralPath $use $dll -Force; Write-Ok "$m : mod loader updated from $official to $useName" }
    elseif ($official) { $entry.AddedLoader = $false; Write-Ok "$m : mod loader $official is here already" }
    else { $entry.AddedLoader = $false; Write-Warn "$m : another build of the mod loader is here, left alone (loose files need vicerpf-modloader 0.2 or newer)" }
    Save-Record
    # another mod with the same files: the loader takes the folder whose name comes first
    foreach ($o in @(Get-ChildItem -LiteralPath (Join-Path $m 'loose') -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -ine $ModName })) {
      if ($LooseFiles | Where-Object { Test-Path -LiteralPath (Join-Path $o.FullName $_) }) {
        Write-Warn "$m : the mod '$($o.Name)' changes the same game files. Only one of the two can work: the one whose folder name comes first."
      }
    }
    # the two small archives, as loose files under the story pack's mount
    $dst = Join-Path $m $LooseRel
    if (Test-Path -LiteralPath $dst) { Remove-Item -LiteralPath $dst -Recurse -Force }
    foreach ($pair in @(@($newCat, $LooseFiles[0]), @($newRea, $LooseFiles[1]))) {
      $to = Join-Path $dst $pair[1]
      New-Item -ItemType Directory -Force (Split-Path $to) | Out-Null
      Copy-Item -LiteralPath $pair[0] $to
    }
    Write-Ok "$m : installed"
  }
}

# ---- 6. saves -------------------------------------------------------------------------------------------------------
$savesState = if ($SkipSaves) { 'skipped' } elseif (-not $saves.Count) { 'none' } else { 'ok' }
if ($savesState -eq 'ok') {
  Write-Step 'Upgrading the garages you own in your saves'
  $modState = if ($DryRun) { 'This was a dry run.' } else { 'The mod itself is installed; garages you already own stay one-car for now.' }
  $html = Join-Path $App 'editor.html'; $core = Join-Path $App 'savecore'
  & $node $Helper check-core $core
  if ($LASTEXITCODE -ne 0) {
    Get-Download $EditorUrl $html
    & $node $Helper extract-core $html $core
    if ($LASTEXITCODE -eq 4) { Stop-Install "the save editor this needs for your saves has changed, so your saves were not touched. $modState Look for a newer version of Two-Car Garages." }
    if ($LASTEXITCODE -ne 0) { Stop-Install "could not prepare the save editor core (see above), so your saves were not touched. $modState Run this again later for the saves." }
  }
  $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'; $n = 0
  $storySaves = $false
  foreach ($s in $saves) {
    Write-Note $s
    if ($DryRun) {
      & $node $Helper saves $core $s $Garages
      if ($LASTEXITCODE -ne 5) { $storySaves = $true }
      if ($LASTEXITCODE -eq 2) { $savesState = 'partly' } elseif (@(0, 5) -notcontains $LASTEXITCODE) { Stop-Install "checking $s failed (see above)." }
      continue
    }
    Assert-GameClosed @($s)
    & $node $Helper recover $s                          # an earlier run that was interrupted: its old save first
    if ($LASTEXITCODE -ne 0) { Stop-Install "an earlier run was interrupted in $s and could not be sorted out. See 'Something went wrong with a save?' in the README." }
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
      Set-Content -LiteralPath "$backup.txt" -Value "Copy of $s" -Encoding UTF8
      [IO.Directory]::Move($part, $backup)
    } catch { Stop-Install "could not back up $s ($($_.Exception.Message)), so no garages were upgraded there. The mod itself is installed." }
    Write-Note "backed up to $backup"
    & $node $Helper saves $core $s $Garages --write
    if ($LASTEXITCODE -ne 5) { $storySaves = $true }
    switch ($LASTEXITCODE) {
      0 { }
      2 { $savesState = 'partly'; Write-Warn 'some saves or garages were left alone (see above); those garages stay one-car.' }
      3 { Stop-Install "a save in $s could not be written, nor its old files put back. Close every program that uses your saves and run this again: it puts them back. If that doesn't work, copy everything in $backup over what is in $s." }
      4 { Stop-Install "the save editor files could not be read, so no garages were upgraded in $s. Run this again." }
      5 { }
      default { Stop-Install "upgrading the saves in $s stopped unexpectedly (see above). Run this again: it sorts out anything left unfinished. A backup is in $backup." }
    }
  }
  if (-not $storySaves) { $savesState = 'nostory' }
}

Write-Host ''
if ($DryRun) {
  Write-Host 'Dry run finished: no mods folder and no save was changed.' -ForegroundColor Green
  if ($savesState -eq 'partly') { Write-Warn 'Some saves or garages could not be upgraded (see above).'; exit 2 }
  exit 0
}
Write-Host 'Done: the mod is installed. Start the game through your launcher as usual.' -ForegroundColor Green
switch ($savesState) {
  'ok' { Write-Host 'The garages from the list that you own in your saves are two-car garages now. Save backups are in:' }
  'partly' { Write-Warn 'Not every save or garage could be upgraded (see above). Save backups are in:' }
  'skipped' { Write-Warn 'Your saves were skipped, so garages you already own stay one-car until you run this without -SkipSaves.' }
  'nostory' { Write-Warn 'No story saves were found, so there was nothing to upgrade. If you have some, run this again and paste your saves folder.' }
  'none' { Write-Warn 'No saves folder was found, so garages you already own stay one-car. Run this again and paste your saves folder.' }
}
if ($savesState -eq 'ok' -or $savesState -eq 'partly') { Write-Host "   $(Join-Path $App 'save-backups')" }
if ($lmbLeft) { Write-Warn 'In larp-more-better the garages stay one-car: see above.' }
