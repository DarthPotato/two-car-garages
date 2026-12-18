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
$garageList = (Get-Content $Garages -Raw | ConvertFrom-Json).garages

Write-Host "Two-Car Garages ${ModVersion}: makes $($garageList.Count) one-car garages hold two cars (GTA VI 1.0.2.1, story mode)."
if ($DryRun) { Write-Warn 'Dry run: builds and checks everything, installs and writes nothing.' } else { Assert-GameClosed }

# ---- 1. the game ---------------------------------------------------------------------------------------------
Write-Step 'Game folder'
$game = Find-GameDir $GameDir
if (-not $game -or -not (Test-Path (Join-Path $game 'game_scarlett_master.exe'))) { Stop-Install 'no game folder (the one with game_scarlett_master.exe).' }
$story = Join-Path $game 'pack\story000\story000.rpf'
if (-not (Test-Path $story)) { Stop-Install "no pack\story000\story000.rpf in $game." }
New-Item -ItemType Directory -Force $App | Out-Null
@{ GameDir = $game } | ConvertTo-Json | Set-Content (Join-Path $App 'config.json')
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
    if ((Test-Path $c) -and (Split-Path $c -Leaf) -ieq 'saves') { Add-Unique $saves $c $label; return }
  }
}
$victoryHome = if ($env:VICTORY_HOME) { $env:VICTORY_HOME } else { Join-Path $env:LOCALAPPDATA 'victory' }
$darnerHome = if ($env:DARNER_HOME) { $env:DARNER_HOME } else { Join-Path $env:LOCALAPPDATA 'darner' }
$larpHome = Join-Path $env:LOCALAPPDATA 'larp'
if (-not $NoAutoDetect) {
  if (Test-Path $larpHome) {
    Add-Unique $mods (Join-Path $larpHome 'mods') 'larp / LarpCity and larp builds made from source'
    Add-Saves (Join-Path $larpHome 'data') 'larp / LarpCity / larp-more-better (their shared saves folder)'
  }
  if (Test-Path $victoryHome) { Add-Unique $mods (Join-Path $victoryHome 'mods') 'VIctory'; Add-Saves (Join-Path $victoryHome 'data') 'VIctory' }
  if (Test-Path $darnerHome) { Add-Unique $mods (Join-Path $darnerHome 'mods') 'darner'; Add-Saves (Join-Path $darnerHome 'data') 'darner' }
  if ($env:LARP_MODS_DIR) { Add-Unique $mods $env:LARP_MODS_DIR 'LARP_MODS_DIR' }
  if ($env:LARP_DATA_DIR) { Add-Saves $env:LARP_DATA_DIR 'LARP_DATA_DIR' }
  Write-Note 'larp / LarpCity, VIctory and darner use fixed folders (found). Now looking for VODKA and larp release'
  Write-Note 'packages like larp-more-better, which keep their mods beside themselves; this can take a minute...'
  foreach ($v in (Find-LayerExes 'vodka.exe' 5)) { Add-Unique $mods (Join-Path $v.DirectoryName 'mods') 'VODKA'; Add-Saves (Join-Path $v.DirectoryName 'data') 'VODKA (portable)' }
  # larp release packages (larp-more-better...) have larp-launcher.exe and load <its folder>\mods; larp itself (and
  # builds made from source) read %LOCALAPPDATA%\larp\mods, found above. Old larp.exe copies are not searched.
  foreach ($l in (Find-LayerExes 'larp-launcher.exe' 6)) { Add-Unique $mods (Join-Path $l.DirectoryName 'mods') 'larp release package (larp-more-better...)'; Add-Saves (Join-Path $l.DirectoryName 'data') 'larp release package (portable)' }
  # A folder on another drive would need its own 20 GB copy: only when you add it yourself.
  $home0 = Split-Path $env:LOCALAPPDATA -Qualifier
  $other = @($mods | Where-Object { (Split-Path $_ -Qualifier) -ine $home0 })
  foreach ($o in $other) { [void]$mods.Remove($o); Write-Warn "found $o, on another drive: not included (it would need its own 20 GB copy; add it below if you want it)" }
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
    if (-not (Test-Path $p)) { Write-Warn "no such folder: $p"; continue }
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
$drive = Get-PSDrive ((Split-Path $mods[0] -Qualifier).TrimEnd(':'))
$needGB = 21
Write-Host ''
Write-Note ("The mod needs about $needGB GB free on " + $drive.Name + ': (' + [math]::Round($drive.Free / 1GB) + ' GB free now): one edited copy of a 20 GB game archive.')
Write-Note 'Other mods folders on the same drive share that copy; a folder on another drive, or one that already holds other vicerpf mods, gets its own.'
if ($drive.Free -lt $needGB * 1GB -and -not $DryRun) { Stop-Install "not enough free space on $($drive.Name):." }
if (-not $Yes) {
  $a = Read-Host 'Install now? (Y/N)'
  if ($a -notmatch '^[Yy]') { Write-Host 'Cancelled: nothing was changed.'; exit 0 }
}

# ---- 3. tools ---------------------------------------------------------------------------------------------------
Write-Step 'Tools'
$vicerpf = Get-Vicerpf; Write-Ok "vicerpf: $vicerpf"
$node = Get-Node; Write-Ok "Node.js: $node"

# ---- 4. build the edit from your own game files ------------------------------------------------------------------
Write-Step 'Building the edit from your game files'
$work = Join-Path $App 'build'
if (Test-Path $work) { Remove-Item $work -Recurse -Force }
New-Item -ItemType Directory -Force $work | Out-Null
Invoke-Vicerpf $vicerpf @('convert', "$story/data/itemdatabase/catalog_sp.rpf/catalog_sp.zmt", '-o', (Join-Path $work 'catalog'))
Invoke-Vicerpf $vicerpf @('convert', "$story/levels/americas/script_data.rpf/realestate_data.zmt", '-o', (Join-Path $work 'realestate'))
$cat = @(Get-ChildItem (Join-Path $work 'catalog') -Recurse -Filter *.zmt.xml)
$rea = @(Get-ChildItem (Join-Path $work 'realestate') -Recurse -Filter *.zmt.xml)
if ($cat.Count -ne 1 -or $rea.Count -ne 1) { Stop-Install 'vicerpf did not extract the two files (is this build 1.0.2.1?).' }
$modDir = Join-Path $App "mod\$ModName"
if (Test-Path $modDir) { Remove-Item $modDir -Recurse -Force }
& $node $Helper build $cat[0].FullName $rea[0].FullName $Garages $modDir
if ($LASTEXITCODE -ne 0) { Stop-Install 'building the edit failed (see above).' }
Invoke-Vicerpf $vicerpf @('mod', 'init', $modDir, '--name', $ModName, '--game', $game)
Invoke-Vicerpf $vicerpf @('mod', 'check', $game, $modDir)
Write-Ok 'built and checked'

# ---- 5. install into each mods folder --------------------------------------------------------------------------
$old = Read-Record
$installed = New-Object System.Collections.ArrayList
if (-not $DryRun) {
  Write-Step 'Installing'
  Assert-GameClosed
  $primary = $null
  foreach ($m in $mods) {
    New-Item -ItemType Directory -Force $m | Out-Null
    $archive = Join-Path $m $ArchiveRel
    $prev = if ($old) { $old.Mods | Where-Object { $_.Path -ieq $m } } else { $null }
    if ($prev -and $prev.Method -eq 'link' -and (Test-Path $archive)) { Remove-Item $archive -Force }   # relinked below
    $managed = Test-Path (Join-Path $m 'vicerpf\mods.json')
    if ($managed -and $primary) {
      # set up by an earlier run with only this mod in it: take that copy out and share the primary's instead
      $list = Get-Content (Join-Path $m 'vicerpf\mods.json') -Raw | ConvertFrom-Json
      if (-not ($list.mods | Where-Object { $_.name -ne $ModName }) -and ((Split-Path $m -Qualifier) -ieq (Split-Path $primary -Qualifier))) {
        Invoke-Vicerpf $vicerpf @('mod', 'uninstall', $game, $ModName, '--mods', $m)
        $managed = Test-Path (Join-Path $m 'vicerpf\mods.json')
        if ($managed) { $l2 = Get-Content (Join-Path $m 'vicerpf\mods.json') -Raw | ConvertFrom-Json; if (-not $l2.mods) { $managed = $false } }
      }
    }
    $hadLoader = Test-Path (Join-Path $m 'vicerpf_mods.dll')
    if ($prev) { $hadLoader = $hadLoader -and -not $prev.AddedLoader }
    $sameDrive = $primary -and ((Split-Path $m -Qualifier) -ieq (Split-Path $primary -Qualifier))
    if ($sameDrive -and -not $managed -and -not (Test-Path $archive)) {
      if (-not (Test-Path (Join-Path $m 'vicerpf_mods.dll'))) { Invoke-Vicerpf $vicerpf @('mod', 'loader', '--mods', $m, '--yes') }
      New-Item -ItemType Directory -Force (Split-Path $archive) | Out-Null
      New-Item -ItemType HardLink -Path $archive -Target (Join-Path $primary $ArchiveRel) | Out-Null
      [void]$installed.Add([pscustomobject]@{ Path = $m; Method = 'link'; AddedLoader = -not $hadLoader; LinkedFrom = $primary })
      Write-Ok "$m (shares the copy in $primary)"
    } else {
      Invoke-Vicerpf $vicerpf @('mod', 'loader', '--mods', $m, '--yes')
      Invoke-Vicerpf $vicerpf @('mod', 'install', $game, $modDir, '--mods', $m)
      # this folder's copy holds only our edit (no other vicerpf mod), so other folders may share it
      $list = Get-Content (Join-Path $m 'vicerpf\mods.json') -Raw | ConvertFrom-Json
      $alone = -not ($list.mods | Where-Object { $_.name -ne $ModName })
      if (-not $primary -and $alone) { $primary = $m }
      [void]$installed.Add([pscustomobject]@{ Path = $m; Method = 'vicerpf'; AddedLoader = -not $hadLoader })
      Write-Ok "$m"
    }
  }
  $keep = if ($old) { @($old.Mods | Where-Object { $p = $_.Path; -not ($mods | Where-Object { $_ -ieq $p }) }) } else { @() }
  @{ Version = $ModVersion; Game = $game; Date = (Get-Date -Format s); Mods = @($installed) + $keep; Saves = @($saves) } |
    ConvertTo-Json -Depth 4 | Set-Content $Record
}

# ---- 6. saves -------------------------------------------------------------------------------------------------------
if (-not $SkipSaves -and $saves.Count) {
  Write-Step 'Upgrading the garages you own in your saves'
  $html = Join-Path $App 'editor.html'; $core = Join-Path $App 'savecore'
  Get-Download $EditorUrl $html
  & $node $Helper extract-core $html $core
  if ($LASTEXITCODE -ne 0) { Stop-Install 'could not prepare the save editor core (see above). The mod is installed; run this again later for the saves.' }
  foreach ($s in $saves) {
    Write-Note $s
    if ($DryRun) { & $node $Helper saves $core $s $Garages; continue }
    Assert-GameClosed
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $backup = Join-Path $App ('save-backups\' + (($s -replace '[:\\/]+', '_').Trim('_')) + '-' + $stamp)
    Copy-Item $s $backup -Recurse
    Write-Note "backed up to $backup"
    & $node $Helper saves $core $s $Garages --write
    if ($LASTEXITCODE -eq 2) { Write-Warn 'some saves were left alone (see above); they keep their 1-car garages.' }
    elseif ($LASTEXITCODE -ne 0) { Stop-Install "upgrading $s failed. Your backup is in $backup." }
  }
}

Write-Host ''
if ($DryRun) { Write-Host 'Dry run finished: nothing was installed or written.' -ForegroundColor Green; exit 0 }
Write-Host 'Done. Start the game through your launcher as usual.' -ForegroundColor Green
Write-Host 'Your owned garages from the list now hold two cars. Save backups are in:'
Write-Host "   $(Join-Path $App 'save-backups')"
