# Two-Car Garages uninstaller. Run "Uninstall Two-Car Garages.bat", or:
#   powershell -ExecutionPolicy Bypass -File uninstall.ps1 [-Yes]
# Takes the mod out of every mods folder the installer put it in. Saves are not changed: an upgraded garage keeps
# its second slot in the save, but without the mod the game shows one car there; the second car stays registered
# (take it out and it becomes your personal car, as with any car).
param([switch]$Yes)
. (Join-Path $PSScriptRoot 'common.ps1')

Enter-Lock
$rec = Read-Record
if (-not $rec -and (Test-Path -LiteralPath $Record)) { Stop-Install "the install record is damaged, so it is not known where the mod is. Run Install Two-Car Garages.bat again: it finds the folders and writes a new record. Then run this." }
if (-not $rec -or -not $rec.Mods) { Write-Host ('Two-Car Garages is not installed (no install record in ' + $App + ').'); exit 0 }
Assert-GameClosed @($rec.Saves | Where-Object { $_ })
Write-Host 'Two-Car Garages will be removed from:'
$rec.Mods | ForEach-Object { Write-Host "   $($_.Path)" }
Write-Host ''
Write-Host 'Before you remove it: a garage with two cars shows only one without the mod. The second car is not lost;'
Write-Host 'it stays registered. If you want it parked somewhere, drive it out of the garage first.'
if (-not $Yes) {
  $a = Read-Host 'Remove now? (Y/N)'
  if ($a -notmatch '^[Yy]') { Write-Host 'Cancelled: nothing was changed.'; exit 0 }
}

$vicerpf = $null
$missing = @()   # not there now
$failed = @()    # there, but something in it could not be removed
$byHand = $false
# shared copies first: they point at a vicerpf-installed folder's archive
foreach ($m in @($rec.Mods | Sort-Object { if ($_.Method -eq 'vicerpf') { 1 } else { 0 } })) {
  Write-Step $m.Path
  try {                                                     # one folder that can't be changed must not leave the mod on in the others
  $hand = $m.ByHand -or (Split-Path $m.Path -Leaf) -ieq 'Copy into your mods folder'
  if ($hand) { $byHand = $true }
  if ($hand -and -not (Test-Path -LiteralPath $m.Path)) { Write-Note 'this folder is gone already'; continue }
  if (-not (Test-Path -LiteralPath $m.Path)) { Write-Warn 'this folder is not there now (an unplugged drive?), skipped'; $missing += $m; continue }
  $archive = Join-Path $m.Path $ArchiveRel
  if ($m.Method -eq 'loose') {
    if (Remove-LooseMod $m.Path) { Write-Ok 'removed its loose files' }
    $looseDir = Join-Path $m.Path 'loose'
    if ((Test-Path -LiteralPath $looseDir) -and -not (Get-ChildItem -LiteralPath $looseDir -Force)) { Remove-Item -LiteralPath $looseDir -Force }
  } elseif ($m.Method -eq 'link') {
    if (Test-Path -LiteralPath $archive) { Remove-Item -LiteralPath $archive -Force; Write-Ok 'removed the shared copy' }
  } else {
    if (-not $vicerpf) { $vicerpf = Get-Vicerpf }
    Invoke-Vicerpf $vicerpf @('mod', 'uninstall', $rec.Game, $ModName, '--mods', $m.Path)
    Write-Ok 'removed with vicerpf'
  }
  $rpf = Join-Path $m.Path 'rpf'
  $left = @(Get-OtherFiles $rpf)
  $looseLeft = Test-Path -LiteralPath (Join-Path $m.Path 'loose')          # other mods' loose files still need the loader
  $kept = Join-Path $m.Path $KeptLoader
  $isKept = (Test-Path -LiteralPath $kept) -and (Test-Official (Get-FileHash -LiteralPath $kept -Algorithm SHA256).Hash.ToLower())   # anything else isn't from here
  $dll = Join-Path $m.Path 'vicerpf_mods.dll'
  if (($m.AddedLoader -or $isKept -or (Get-Sha $dll) -eq $PatchedLoaderSha256) -and $left.Count -eq 0 -and -not $looseLeft) {
    $h = if (Test-Path -LiteralPath $dll) { (Get-FileHash -LiteralPath $dll -Algorithm SHA256).Hash.ToLower() } else { '' }
    if ($h -and $isKept -and (Get-FileHash -LiteralPath $kept -Algorithm SHA256).Hash.ToLower() -eq $h) {   # it was never replaced
      Remove-Item -LiteralPath $kept -Force; Write-Ok 'the mod loader that was there before is still in place'; continue
    }
    if (-not $h -and $isKept) { [IO.File]::Move($kept, $dll); Write-Ok 'put back the mod loader that was there before' }
    elseif ($h -and ($h -eq (Get-RecordedLoader $m) -or $h -eq $PatchedLoaderSha256)) {   # still the one this mod put there
      Remove-Item -LiteralPath $dll -Force
      if ($isKept) { [IO.File]::Move($kept, $dll); Write-Ok 'put back the mod loader that was there before'; continue }
      if (Test-Path -LiteralPath $rpf) { Remove-Item -LiteralPath $rpf -Recurse -Force }
      Write-Ok 'removed the mod loader the installer had added (no other mods there use it)'
    } elseif ($h) { Write-Note 'left the mod loader (vicerpf_mods.dll) there: it is not known to be the one the installer added. It does nothing without mods.' }
  }
  } catch {
    $failed += $m; Write-Warn "not everything could be removed here ($($_.Exception.Message))."
    if ($_.Exception -is [UnauthorizedAccessException]) { Write-Warn 'If it is under Program Files, run the uninstaller as administrator.' } else { Write-Warn 'Close the game, its launcher and anything else that uses this folder.' }
  }
}
if ($missing.Count + $failed.Count) {
  Save-Json @{ Version = $rec.Version; Game = $rec.Game; Date = $rec.Date; Mods = @($missing) + @($failed); Saves = @($rec.Saves) } $Record
  if ($missing.Count) { Write-Warn 'Run this again when the skipped folders are back, to remove the mod there too.' }
} else { Remove-Item -LiteralPath $Record -Force }
Write-Host ''
if ($failed.Count) {
  Write-Warn 'Two-Car Garages is still in these folders. Run this again to take it out:'; $failed | ForEach-Object { Write-Warn "   $($_.Path)" }
  Write-Host 'Your save backups are still in:'
}
elseif ($missing.Count) { Write-Warn 'Two-Car Garages is removed, except from the skipped folders. Your save backups are still in:' }
else { Write-Host 'Two-Car Garages is removed. Your save backups are still in:' -ForegroundColor Green }
Write-Host "   $(Join-Path $App 'save-backups')"
if ($byHand) { Write-Warn "You copied the mod into a mods folder yourself. Take it out there too: delete loose\twocar-garages, and vicerpf_mods.dll if no other mod needs it." }
Write-Host 'Your saves stay upgraded. Without the mod the game shows one car in each of those garages and counts the second one as'
Write-Host 'too many: it may say your garages are full and take no new cars. The second cars are not lost, you can still call them.'
Write-Host 'To play on without the mod, sell or move cars until each of those garages has one, or go back to a save backup from before it.'
if ($failed.Count) { exit 1 }
