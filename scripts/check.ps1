# Two-Car Garages: the report of "Check My Setup.bat". install.ps1 -Check runs this after it found the launchers and the saves.
# Only looks: it writes one text file, and downloads the save reader if it isn't here yet. No user name, no car names, no plates.
$report = New-Object System.Collections.Generic.List[string]
function Hide-Name([string]$t) {
  if ($env:USERPROFILE) { $t = [regex]::Replace($t, [regex]::Escape($env:USERPROFILE), '<you>', 'IgnoreCase') }
  $t = [regex]::Replace($t, '(?i)(\\Users\\)[^\\\]\r\n]+', '$1<you>')
  # also inside a longer folder name, unless the name is a word the report needs
  foreach ($n in @("$env:USERNAME", "$(if ($env:USERPROFILE) { Split-Path $env:USERPROFILE -Leaf })") | Select-Object -Unique) {
    if ($n.Length -gt 3 -and 'vodka launcher victory darner larp larpcity mods game games data saves save user users loader install setup garages report appdata local start last'.Split(' ') -notcontains $n) { $t = [regex]::Replace($t, '(?i)' + [regex]::Escape($n), '<you>') }
    elseif ($n) { $t = [regex]::Replace($t, '(?i)(?<=\\)' + [regex]::Escape($n) + '(?=\\|$)', '<you>') }
  }
  return $t
}
function Out-Line($t, $color) { $report.Add((Hide-Name $t)); if ($color) { Write-Host (Hide-Name $t) -ForegroundColor $color } else { Write-Host (Hide-Name $t) } }
function Get-LoaderName($dll) {
  if (-not (Test-Path -LiteralPath $dll)) { return 'none' }
  $h = Get-Sha $dll; if (-not $h) { return "there, but can't be read" }
  if ($h -eq $PatchedLoaderSha256) { return 'v0.2.1 for larp-more-better, from an older version of this mod' }
  if ($h -eq $LoaderSha256) { return $LoaderVersion }
  if ($OlderLoaders[$h]) { return $OlderLoaders[$h] }; if ($NewerLoaders[$h]) { return $NewerLoaders[$h] }
  if (Test-NewerLoader $dll) { return "newer than $LoaderVersion ($($h.Substring(0, 12)))" }
  return "unknown ($($h.Substring(0, 12)))"
}
# What the mod loader wrote at the last start from this folder: when, by which program, and whether the game took the mod's files.
function Read-LoaderLog($dir) {
  $f = Join-Path $dir 'vicerpf_mods.log'
  if (-not (Test-Path -LiteralPath $f)) { return }
  try {
    $r = [pscustomobject]@{ Dir = $dir; Time = (Get-Item -LiteralPath $f).LastWriteTime; Exe = ''; Got = @{} }
    $in = New-Object IO.StreamReader([IO.File]::Open($f, 'Open', 'Read', 'ReadWrite, Delete'))
    try {
      for ($n = 0; $n -lt 200000 -and $null -ne ($l = $in.ReadLine()); $n++) {
        if ($l -match '^command line:\s*(?:"([^"]+)"|(\S+))') { $r.Exe = "$($Matches[1])$($Matches[2])" }
        elseif ($l -like 'loose story000:*' -and $l -match "\\$ModName\\") { foreach ($x in 'script_data.rpf', 'catalog_sp.rpf') { if ($l -match [regex]::Escape($x)) { $r.Got[$x] = $true } } }
      }
    } finally { $in.Dispose() }
    return $r
  } catch { }
}
$todo = New-Object System.Collections.ArrayList
Write-Host ''
Out-Line "Two-Car Garages $ModVersion setup report, $(Get-Date -Format 'yyyy-MM-dd HH:mm')"
$rec = Read-Record
if ($rec) { Out-Line "Last install: version $($rec.Version), $("$($rec.Date)" -replace 'T', ' ')" } else { Out-Line 'Last install: none on record' }

Out-Line ''; Out-Line 'THE MOD' Cyan
$since = [datetime]::MinValue; if ($rec) { try { $since = [datetime]$rec.Date } catch { } }   # an older log says nothing about this install
$logs = @(); $offIn = @(); $onIn = @(); $dirs = @($mods | Where-Object { $_ -ine $byHand })
foreach ($n in $noMods.Keys) { Out-Line "  $($noMods[$n])   [$n]"; Out-Line '    no mods folder there' Yellow; [void]$todo.Add("$n has no mods folder. If it can load mods, make a folder called mods in $($noMods[$n]), then run Install Two-Car Garages.bat.") }
if (-not $dirs.Count -and -not $noMods.Count) { Out-Line '  No launcher with a mods folder was found.' Yellow; [void]$todo.Add("Drag the folder of the launcher you play with onto Check My Setup.bat (the folder with vodka.exe, larp.exe, larp-launcher.exe or the like).") }
foreach ($m in $dirs) {
  $e = Get-Effective $m; $bad = @(Get-ModProblems $m)
  Out-Line "  $m   [$($labels[$m.ToLower()])]"
  if ($e -ine $m) { Out-Line "    this launcher takes the mod loader from $e" }
  Out-Line "    mod loader: $(Get-LoaderName (Join-Path $e 'vicerpf_mods.dll'))"
  if ($bad.Count) { $offIn += $m; Out-Line '    the mod is NOT working here:' Yellow; foreach ($b in $bad) { Out-Line "      $b" Yellow } } else { $onIn += $m; Out-Line '    the mod is installed here' Green }
  $took = $false
  foreach ($d in @($m, $e, (Join-Path (Split-Path $m) 'bin\mods')) | Select-Object -Unique) {
    $l = Read-LoaderLog $d; if (-not $l -or ($logs | Where-Object { $_.Dir -ieq $l.Dir })) { continue }
    $l | Add-Member On (-not $bad.Count) -Force; $logs += $l; if ($l.Got.Count -eq 2) { $took = $true }
    Out-Line "    last start with this loader: $($l.Time.ToString('yyyy-MM-dd HH:mm')), $($l.Exe)$(if ($l.Time -le $since) { ' (before the last install of this mod)' })"
    Out-Line "      the game took the mod's files: $(if ($l.Got.Count -eq 2) { 'yes, both' } elseif ($l.Got.Count) { 'only one of the two' } else { 'no (or it was closed before your save was loaded)' })"
  }
  if (-not $bad.Count -and -not $took -and (Test-UnknownLoader $m)) { Out-Line "    this build of the mod loader isn't known to this mod. It is fine if it is $(Get-LoaderNeed $m) or newer. If garages stay one-car, delete vicerpf_mods.dll there and run Install Two-Car Garages.bat." Yellow }
  if (-not $bad.Count -and -not $took) {
    if ("$($labels[$m.ToLower()])" -cmatch 'ReVIctory') { [void]$todo.Add('ReVIctory only loads mods with VICTORY_MODS=1: set it under Launch Overrides in its launcher.') }
    elseif ("$($labels[$m.ToLower()])" -match 'Nerr') { [void]$todo.Add("Nerr's larp only loads mods when 'Load local DLL and ASI mods' is on, on its Mods page.") }
  }
}

Out-Line ''; Out-Line 'YOUR SAVES' Cyan
$oneCar = 0; $stuck = 0; $full = 0; $stories = 0; $unread = 0; $older = 0; $oddOnes = 0; $noNode = $false
if (-not $saves.Count) { Out-Line '  No saves folder was found.' Yellow }
else {
  New-Item -ItemType Directory -Force $App | Out-Null
  $node = Find-Node
  # A download that fails stops the script, so it runs in a window of its own: the report has to be written either way.
  if (-not $node) {
    Write-Note 'getting Node.js, to read your saves with (once)...'
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -Command ". '$((Join-Path $PSScriptRoot 'common.ps1').Replace("'", "''"))'; [void](Get-Node)" | Out-Null
    $node = Find-Node
  }
}
if ($saves.Count -and -not $node) { $noNode = $true; Out-Line '  Your saves could not be looked at: Node.js could not be downloaded.' Yellow; [void]$todo.Add('Your saves could not be looked at, because Node.js could not be downloaded. Check your internet connection and firewall, then run this again.') }
elseif ($saves.Count) {
  try {
  $html = Join-Path $App 'editor.html'; $core = Join-Path $App 'savecore'
  & $node $Helper check-core $core | Out-Null
  if ($LASTEXITCODE -ne 0) { foreach ($url in $EditorUrls) { if ((Get-Download $url $html -MayFail)) { & $node $Helper extract-core $html $core | Out-Null; if ($LASTEXITCODE -eq 0) { break } } } }
  foreach ($s in $saves) {
    Out-Line "  $s   [$($labels[$s.ToLower()])]"
    $lines = @(& $node $Helper look $core $s $Garages); $code = $LASTEXITCODE
    if (@(0, 5) -notcontains $code) { $unread++; Out-Line '    could not be read (is there an internet connection?)' Yellow; continue }
    if ($code -eq 5) { Out-Line '    no story saves here' }
    foreach ($j in $lines) {
      try { $x = $j | ConvertFrom-Json } catch { $unread++; Out-Line '    a save here could not be read' Yellow; continue }
      if ($x.problem -eq 'older layout') { $older++; Out-Line "    $($x.save): in an older layout, which your launcher hasn't converted yet" Yellow; continue }
      if ($x.problem) { $unread++; Out-Line "    $($x.save): could not be read ($($x.problem))" Yellow; continue }
      $stories++; $one = @($x.one).Count; $odd = @($x.odd).Count; if ($one) { $oneCar++ }; if ($x.noGarage) { $stuck++ }; if ($x.inUse -ge 5) { $full++ }; if ($odd) { $oddOnes++ }
      $c = if ($one -or $odd) { 'Yellow' } else { $null }
      Out-Line "    $($x.save), saved $(([datetime]$x.saved).ToLocalTime().ToString('yyyy-MM-dd HH:mm')): of the garages this mod changes, $(@($x.two).Count) are two-car, $one still one-car$(if ($odd) { ", $odd unknown" }). $($x.cars) cars, $($x.inUse) of 5 places for cars in use taken, $($x.noGarage) in no garage" $c
      if ($one) { Out-Line "      still one-car: $(@($x.one) -join ', ')" Yellow }
      if ($odd) { Out-Line "      unknown: $(@($x.odd) -join ', ')" Yellow }
      if ($x.inUse -ge 5) { Out-Line "      all 5 places are taken: the game can't deliver parked cars, and new cars won't register" Yellow }
    }
  }
  } catch { $unread++; Out-Line "  Your saves could not be looked at: $($_.Exception.Message)" Yellow }
}

$noSaves = @(Get-WithoutSaves); foreach ($m in $noSaves) { Out-Line "  no saves were found for the launcher of $m" Yellow }
foreach ($m in $mods) { $d = Get-LmbMissing $m; if ($d) { Out-Line "  larp-more-better in $(Split-Path $m) keeps its saves in $d, but there are none there now" Yellow; [void]$todo.Add('Some saves are set to be in a folder where none were found. If that drive is not connected, connect it and run this again.') } }

Out-Line ''; Out-Line 'WHAT TO DO' Cyan
$last = $logs | Sort-Object Time -Descending | Select-Object -First 1
if ($offIn.Count) { [void]$todo.Add("If you play with one of the launchers marked NOT working above, run Install Two-Car Garages.bat. Upgraded saves without the mod make the game say your garages are full.") }
if ($oneCar) { [void]$todo.Add("$oneCar $(if ($oneCar -eq 1) { 'save is' } else { 'saves are' }) not upgraded: run Fix My Saves.bat. With the mod on, those saves lose track of cars.") }
if ($stuck -or $full) {
  $why = if ($stuck) { "Some cars are in no garage. All but GTA+ cars take up the game's 5 places for cars in use." } else { "All 5 of the game's places for cars in use are taken, so parked cars can't be delivered and new cars won't register." }
  [void]$todo.Add("$why After Fix My Saves.bat says the save is ready: load that save, open ScooterBros and call a car it shows as active, not a parked one. Get in, then call the next active one. The one you leave gets parked. Do that until you have called each active one, then save. If all your garages are full, sell a car or buy a garage first.")
}
if ($noSaves.Count) { [void]$todo.Add("No saves were found for $(if ($noSaves.Count -eq 1) { 'one launcher' } else { "$($noSaves.Count) launchers" }), see above. If you have played there, drag its saves folder onto Fix My Saves.bat, or its cars can end up in no garage. If not, that's fine.") }
if ($older) { [void]$todo.Add('Some saves are in an older layout. Start the game once without the mod, close it, then run Fix My Saves.bat.') }
if ($oddOnes) { [void]$todo.Add('A save has a garage this mod does not know. Send this report along with your question.') }
if (-not $stories -and -not $unread -and -not $older -and -not $noNode) { [void]$todo.Add('No story saves were found. If you have played already, drag the saves folder you play with onto Fix My Saves.bat.') }
if ($unread) { [void]$todo.Add('Something could not be read, see above. Close the game and run this again.') }
if ($last -and $last.On -and $last.Time -gt $since -and $last.Got.Count -lt 2) { [void]$todo.Add('At the last start the game did not take the files of this mod. If you did load your save that time, send this report along with your question.') }
if (-not $todo.Count) { [void]$todo.Add('The mod and your saves look right here. If your garages still hold one car, you probably start the game from a folder that is not listed above: drag that folder onto Check My Setup.bat, then onto Install Two-Car Garages.bat.') }
foreach ($t in $todo) { Out-Line "  - $t" }

$to = $null
foreach ($d in @($Root, $App)) { try { $f = Join-Path $d 'My setup report.txt'; [IO.File]::WriteAllLines($f, $report, (New-Object Text.UTF8Encoding $true)); $to = $f; break } catch { } }
Write-Host ''
if ($to) { Write-Host 'This is also in a text file you can send when you ask for help (your Windows user name is left out; have a look at the folder names first):' -ForegroundColor Green; Write-Host "   $to" }
