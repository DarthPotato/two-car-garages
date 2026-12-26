# Two-Car Garages: shared parts of install.ps1 and uninstall.ps1 (Windows PowerShell 5.1).
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$ModName = 'twocar-garages'
$ModVersion = '1.1.9'
$App = Join-Path $env:LOCALAPPDATA 'TwoCarGarages'          # tools, the built mod, save backups, the install record
$Record = Join-Path $App 'installed.json'
$ArchiveRel = 'rpf\pack\story000\story000.rpf'              # 1.0.x: the rebuilt 20 GB archive, under a mods folder
$LooseRel = "loose\$ModName"                               # 1.1: our loose files, under a mods folder
# The two small archives inside the story pack (mount story000) that hold the garage data, as loose files.
$LooseFiles = @('story000\data\itemdatabase\catalog_sp.rpf', 'story000\levels\americas\script_data.rpf')

# The tools, from their official releases only, each checked before use.
$VicerpfVersion = 'v0.5.0'
$VicerpfUrl = "https://github.com/0x000NULL/vicerpf/releases/download/$VicerpfVersion/vicerpf-$VicerpfVersion-windows-x64.zip"
$VicerpfSha256 = '3b998d65694b0b0a17f694053369ccef1c5ca83e520cd9be02b4f036f0f8c1ed'
# vicerpf-modloader 0.2 reads loose files (mods\loose\<mod>\<mount>\<path>) without rebuilding any archive. 0.2.7 is the first
# official one that works in larp-more-better, which maps the game before it loads the mods.
$LoaderVersion = 'v0.2.7'
$LoaderUrl = "https://github.com/0x000NULL/vicerpf-modloader/releases/download/$LoaderVersion/vicerpf_mods.dll"
$LoaderSha256 = '16e38cc67bef19b324ff9493ecbf9af4e2be0d38d78164de951ebe27ca143424'
# Official loaders older than that one. They do nothing in larp-more-better, so there they are replaced. Elsewhere 0.2.1 and newer
# are fine, and are only updated if this installer put them there.
$OlderLoaders = @{
  '0d09b392b65ce32cadcd727a5a9a7bc158ed28572deb2f0e100a0cea0310ea69' = 'v0.1.0'
  '7914c16d3349c9a123355cc4f73e91dd1a6ff98d6b621649fe9865c31ba44de2' = 'v0.1.1'
  '6e7fdf778cfdf6bfda37163cb4cfe75550572338e2643a6ba6164bf11c8a008f' = 'v0.2.0'
  '342c9e718b0dc9620e2ac4603783f467f84d5818d8e1c18af46782f7485c58bb' = 'v0.2.1'
  '2726fcc232bed54659b34a2b39702d8ca5a6cbfeb3ddfaee63c2ecf7b0229473' = 'v0.2.2'
  '525e9577c5acf8c3c684839bbc1cc7c98d0941414545eeddd3ce821baecc4062' = 'v0.2.3'
  'e4d6ed852ab97eef9cec891f29a19dd342445b5a404b7e5f0015e3ff0d7bd7c5' = 'v0.2.4'
  '345c13d16087f68435574a35525fad9b110b6db51bbcfe0513bc300c277df789' = 'v0.2.5'
  '39d4168ec53962440be1646e64f3c86f225d43780ff1a9c368ae4d6e8a11580a' = 'v0.2.6'
}
$NoLooseLoaders = @('v0.1.0', 'v0.1.1')                    # these can't read loose files at all
# The first one that works in larp-more-better. Not the same thing as $LoaderVersion once that is newer.
$LmbLoader = 'v0.2.7'
function Test-LmbLoader($version) { return [version]($version.TrimStart('v')) -ge [version]($LmbLoader.TrimStart('v')) }
# Newer official loaders: fine as they are. None yet. One that isn't listed is known by its signature (they have one since 0.2.5).
$NewerLoaders = @{}
function Test-NewerLoader($f) {
  if (-not (Test-Path -LiteralPath $f)) { return $false }
  try { $s = Get-AuthenticodeSignature -LiteralPath $f -ErrorAction Stop; return [bool]("$($s.Status)" -eq 'Valid' -and "$($s.SignerCertificate.Subject)" -match '^CN=Ethan Aldrich,') } catch { return $false }
}
# Versions 1.1.2 to 1.1.8 of this mod brought their own build of 0.2.1 for larp-more-better. It works, and the official one replaces it.
$PatchedLoaderSha256 = '9b264f47cea4e313d4eec45efa6432c344f32ff1bdd47f422fdf041ea2df91f8'
$KeptLoader = 'vicerpf_mods.dll.before-twocar'             # the loader that was there, put back by the uninstaller
$NodeVersion = 'v24.20.0'
$NodeUrl = "https://nodejs.org/dist/$NodeVersion/node-$NodeVersion-win-x64.zip"
$NodeSums = "https://nodejs.org/dist/$NodeVersion/SHASUMS256.txt"
# Its new address first, then the old one (which sends you to the new one).
$EditorUrls = @('https://vicehook.com/save-editor/editor.html', 'https://projects.ethanaldrich.net/gta6-save-editor/editor.html')

# Windows PowerShell's own Join-Path stops with an error for a drive that isn't there (an unplugged one, a changed letter).
function Join-Path([string]$Path, [string]$ChildPath) { [IO.Path]::Combine($Path, $ChildPath) }

function Write-Step($t) { Write-Host ''; Write-Host "== $t" -ForegroundColor Cyan }
function Write-Ok($t) { Write-Host "   $t" -ForegroundColor Green }
function Write-Note($t) { Write-Host "   $t" }
function Write-Warn($t) { Write-Host "   $t" -ForegroundColor Yellow }

function Stop-Install($t) {
  Write-Host ''
  Write-Host "STOPPED: $t" -ForegroundColor Red
  Write-Host 'Nothing after this point was changed. The log is in the window above.'
  exit 1
}

# By name (larp-more-better's game is larp-znver5.exe and the like, larp-launcher.exe starts it). $SavesFolders: also
# stops if a program has one of them in use under another name: larp and its forks keep crashes.log, beside the saves
# folder, open while the game runs.
function Assert-GameClosed([string[]]$SavesFolders = @()) {
  $running = Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -match '^(foxhound|darner|larp|larpcity|vodka|oceandrive|game_scarlett_master|kovak|minixs|justcity|leila|kestrel-next|darlinglucia|palmline|tequila|yotikz|leonida)$|^(larp-|victory|revictory|clancy)' }
  if ($running) { Stop-Install ("Close the game and its launcher first (running: " + (($running | ForEach-Object ProcessName | Select-Object -Unique) -join ', ') + ').') }
  foreach ($s in $SavesFolders) {
    if (-not $s -or -not (Test-Path -LiteralPath $s)) { continue }          # e.g. on an unplugged drive
    $log = Join-Path (Split-Path $s) 'crashes.log'
    if (-not [IO.File]::Exists($log)) { continue }
    try { [IO.File]::Open($log, 'Open', 'Read', 'None').Close() }
    catch { if ($_.Exception.InnerException.HResult -eq 0x80070020) { Stop-Install "Close the game first: a program has $log open, as launchers do while the game runs." } }
  }
}

# One installer or uninstaller at a time.
function Enter-Lock {
  $script:Lock = New-Object Threading.Mutex($false, 'Local\TwoCarGarages')
  $mine = $false
  try { $mine = $script:Lock.WaitOne(0) } catch [Threading.AbandonedMutexException] { $mine = $true }
  if (-not $mine) { Stop-Install 'the installer or uninstaller is already running in another window.' }
}

# The loader an earlier version of this installer put in place. Records that don't say are from 1.1.0 or 1.1.1, which had one
# loader (1.1.2 may have written them again under its own version). Unknown for 1.0.x.
# One of the official loaders? The installer only ever puts those aside.
function Test-Official($hash) { return $hash -eq $LoaderSha256 -or $OlderLoaders.ContainsKey([string]$hash) -or $NewerLoaders.ContainsKey([string]$hash) }
# A file's SHA-256, or '' if it can't be read (a virus scanner or another program holds it).
function Get-Sha($f) { try { (Get-FileHash -LiteralPath $f -Algorithm SHA256 -ErrorAction Stop).Hash.ToLower() } catch { '' } }
# Written beside its place and moved in, so there is never half a file.
function Copy-Whole($from, $to) {
  $new = "$to.twocar-new"
  Copy-Item -LiteralPath $from $new -Force
  if ((Get-FileHash -LiteralPath $from).Hash -ne (Get-FileHash -LiteralPath $new).Hash) { throw "$(Split-Path $to -Leaf) was not copied right" }
  try {
    if ([IO.File]::Exists($to)) { Set-ItemProperty -LiteralPath $to -Name IsReadOnly -Value $false; [IO.File]::Replace($new, $to, [NullString]::Value) } else { [IO.File]::Move($new, $to) }
  } catch { Remove-Item -LiteralPath $new -Force -ErrorAction SilentlyContinue; throw }
}
# Beside the loose folder, on the same drive also when loose is a link to another one: a folder can be moved in one go there.
function Get-Beside($m) { return Split-Path (Resolve-RealPath (Join-Path $m 'loose')) }
# The mod's folder is moved out of loose in one go, then deleted: never one of its two files without the other.
function Remove-LooseMod($m) {
  $dst = Join-Path $m $LooseRel; $side = Get-Beside $m; $old = Join-Path $side "$ModName.old"
  foreach ($d in $old, (Join-Path $side "$ModName.new")) { if (Test-Path -LiteralPath $d) { Remove-Item -LiteralPath $d -Recurse -Force } }
  if (-not (Test-Path -LiteralPath $dst)) { return $false }
  [IO.Directory]::Move($dst, $old)
  Remove-Item -LiteralPath $old -Recurse -Force -ErrorAction SilentlyContinue
  return $true
}
function Get-RecordedLoader($entry) {
  if ($entry.Loader) { return $entry.Loader }
  if ($entry.Method -eq 'loose') { return '342c9e718b0dc9620e2ac4603783f467f84d5818d8e1c18af46782f7485c58bb' }
  return ''
}

# $MayFail: returns $false instead of stopping.
function Get-Download($url, $file, [switch]$MayFail) {
  Write-Note "downloading $url"
  for ($try = 1; ; $try++) {
    try { (New-Object Net.WebClient).DownloadFile($url, $file); if ($MayFail) { return $true }; return }   # (Invoke-WebRequest fails in folders with [ ])
    catch {
      Remove-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue
      if ($MayFail -and $try -ge 2) { Write-Warn "could not download it ($($_.Exception.Message))"; return $false }
      if ($try -ge 3) { Stop-Install "could not download $url ($($_.Exception.Message)). Check your internet connection and run this again." }
      Start-Sleep 2
    }
  }
}

# Unpacks a zip into a folder (Expand-Archive fails in folders with [ ] in their name). $Only: just the file of that name.
# Files get their real name when they are complete, so an unpack that was cut off is done again.
function Expand-Zip($zip, $dir, $Only) {
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $base = [IO.Path]::GetFullPath($dir).TrimEnd('\') + '\'
  $z = [IO.Compression.ZipFile]::OpenRead($zip)
  try {
    foreach ($e in $z.Entries) {
      if (-not $e.Name -or ($Only -and $e.Name -ne $Only)) { continue }
      $to = [IO.Path]::GetFullPath((Join-Path $base $e.FullName))
      if (-not $to.StartsWith($base, [StringComparison]::OrdinalIgnoreCase)) { throw "unexpected path in $zip" }
      [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($to))
      [IO.Compression.ZipFileExtensions]::ExtractToFile($e, "$to.part", $true)
      if ([IO.File]::Exists($to)) { [IO.File]::Delete($to) }
      [IO.File]::Move("$to.part", $to)
    }
  } finally { $z.Dispose() }
}

# A tool that was just unpacked: a virus scanner may have taken it.
function Assert-Tool($exe, $name, $dir) {
  if (-not $exe -or -not [IO.File]::Exists($exe)) { Stop-Install "$name was downloaded but is gone again: a virus scanner probably removed it. Allow this folder in your virus scanner, then run this again: $dir" }
  return $exe
}

function Get-Vicerpf {
  $dir = Join-Path $App "tools\vicerpf-$VicerpfVersion"
  $exe = Get-ChildItem -LiteralPath $dir -Recurse -Filter vicerpf.exe -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($exe) { return $exe.FullName }
  New-Item -ItemType Directory -Force $dir | Out-Null
  $zip = Join-Path $dir 'vicerpf.zip'
  Get-Download $VicerpfUrl $zip
  if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLower() -ne $VicerpfSha256) { Remove-Item -LiteralPath $zip; Stop-Install 'the vicerpf download does not match its published SHA-256.' }
  try { Expand-Zip $zip $dir; Remove-Item -LiteralPath $zip } catch { Stop-Install "vicerpf could not be unpacked ($($_.Exception.Message)). A virus scanner may be blocking it. Allow this folder in your virus scanner, then run this again: $dir" }
  return Assert-Tool (Get-ChildItem -LiteralPath $dir -Recurse -Filter vicerpf.exe | Select-Object -First 1).FullName 'vicerpf.exe' $dir
}

# vicerpf-modloader, its official release, checked against the pinned SHA-256.
function Get-Loader {
  $dir = Join-Path $App "tools\vicerpf-modloader-$LoaderVersion"
  $dll = Join-Path $dir 'vicerpf_mods.dll'
  if ((Test-Path -LiteralPath $dll) -and (Get-FileHash -LiteralPath $dll -Algorithm SHA256).Hash.ToLower() -eq $LoaderSha256) { return $dll }
  New-Item -ItemType Directory -Force $dir | Out-Null
  Get-Download $LoaderUrl $dll
  if ((Get-FileHash -LiteralPath $dll -Algorithm SHA256).Hash.ToLower() -ne $LoaderSha256) { Remove-Item -LiteralPath $dll; Stop-Install 'the mod loader download does not match its published SHA-256.' }
  return $dll
}

# Only looks for one that is here already: nothing if there is none.
function Find-Node {
  try { $p = Get-Command node -ErrorAction Stop; if ([int](((& $p.Source --version) -replace '^v', '').Split('.')[0]) -ge 18) { return $p.Source } } catch { }
  $e = Get-ChildItem -LiteralPath (Join-Path $App "tools\node-$NodeVersion") -Recurse -Filter node.exe -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($e) { return $e.FullName }
}
function Get-Node {
  $onPath = Get-Command node -ErrorAction SilentlyContinue
  if ($onPath) {
    $v = (& $onPath.Source --version) -replace '^v', ''
    if ([int]($v.Split('.')[0]) -ge 18) { return $onPath.Source }
  }
  $dir = Join-Path $App "tools\node-$NodeVersion"
  $exe = Get-ChildItem -LiteralPath $dir -Recurse -Filter node.exe -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($exe) { return $exe.FullName }
  New-Item -ItemType Directory -Force $dir | Out-Null
  $zip = Join-Path $dir 'node.zip'; $sums = Join-Path $dir 'SHASUMS256.txt'
  Get-Download $NodeUrl $zip
  Get-Download $NodeSums $sums
  $want = (Select-String -LiteralPath $sums -Pattern ("node-$NodeVersion-win-x64.zip") -SimpleMatch | Select-Object -First 1).Line.Split(' ')[0]
  if ((Get-FileHash -LiteralPath $zip -Algorithm SHA256).Hash.ToLower() -ne $want) { Remove-Item -LiteralPath $zip; Stop-Install 'the Node.js download does not match its published SHA-256.' }
  Expand-Zip $zip $dir 'node.exe'; Remove-Item -LiteralPath $zip, $sums
  return Assert-Tool (Get-ChildItem -LiteralPath $dir -Recurse -Filter node.exe | Select-Object -First 1).FullName 'node.exe' $dir
}

# Runs vicerpf with a name list of just the four names this mod needs (the two small archives and the files in
# them), so vicerpf's slow scan of the whole game for names isn't needed.
function Invoke-Vicerpf {
  param([string]$Exe, [string[]]$Arguments)
  $names = Join-Path $App 'twocar-names.txt'
  Set-Content -LiteralPath $names -Value @('data/itemdatabase/catalog_sp', 'levels/americas/script_data', 'catalog_sp', 'realestate_data') -Encoding ascii
  $env:VICERPF_NAMES = $names
  & $Exe @Arguments
  if ($LASTEXITCODE -ne 0) { Stop-Install ("vicerpf " + ($Arguments -join ' ') + " failed (exit $LASTEXITCODE).") }
}

# The game's folder has the program and the story pack; a leftover folder may have only the program.
function Test-GameDir($g) { [bool]($g -and [IO.File]::Exists((Join-Path $g 'game_scarlett_master.exe')) -and [IO.File]::Exists((Join-Path $g 'pack\story000\story000.rpf'))) }
function Find-GameDir([string]$given) {
  if ($given) { return $given }
  $cfg = Join-Path $App 'config.json'
  if (Test-Path -LiteralPath $cfg) { $g = try { (Get-Content -LiteralPath $cfg -Raw | ConvertFrom-Json).GameDir } catch { $null }; if (Test-GameDir $g) { return $g } }   # damaged: look for it again
  Write-Note 'looking for the game folder (game_scarlett_master.exe) on your drives...'
  $hits = @(Find-Programs | Where-Object { $_.Name -ieq 'game_scarlett_master.exe' } | ForEach-Object Folder)
  foreach ($g in $hits) { if (Test-GameDir $g) { return $g } }
  foreach ($g in $hits) { Write-Warn "$g has game_scarlett_master.exe but no pack\story000\story000.rpf, so it is not a whole game." }
  try {
    Add-Type -AssemblyName System.Windows.Forms
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.Description = 'Pick the GTA VI game folder (the one with game_scarlett_master.exe)'
    if ($dlg.ShowDialog() -eq 'OK') { return $dlg.SelectedPath }
  } catch { }   # no folder window on this PC
  $p = (Read-Host 'Not found. Drag your game folder (the one with game_scarlett_master.exe) into this window and press Enter').Trim('"', "'", ' ')
  if ($p -and (Test-Path -LiteralPath $p -PathType Leaf)) { $p = Split-Path $p }
  return $p
}

# The folders that hold one of these programs, on every drive: a launcher's own folder, not a build tool's. AppData is hidden,
# and VODKA-Setup.exe installs there, so it is looked at by itself. Folders that link elsewhere are skipped (OneDrive's are not links).
# The whole PC is looked at once: the game and the launchers together.
$LauncherExes = @('vodka.exe', 'larp-launcher.exe', 'larp.exe')
# Other launchers: used only where a mods folder is there already. The mod hasn't been tried in any of these.
$OtherExes = @{
  'kovak.exe' = 'Kovak'; 'MiniXS.exe' = 'MiniXS'; 'larp-nerr.exe' = "Nerr's larp"; 'ReVictory-RDNA3.exe' = 'ReVictory-RDNA3'
  'victory-amd.exe' = "Bogdy's VIctory"; 'victory-nvidia.exe' = "Bogdy's VIctory"; 'victory-intel.exe' = "Bogdy's VIctory"
  'JustCity.exe' = 'JustCity'; 'leila.exe' = 'Leila'; 'kestrel-next.exe' = 'kestrel-next'; 'DarlingLucia.exe' = 'DarlingLucia'
  'palmline.exe' = 'Palmline'; 'tequila.exe' = 'TEQUILA'; 'Yotikz.exe' = 'yotikz'; 'Clancy Launcher.exe' = 'clancy-larp'
}
$script:Programs = $null
function Find-Programs {
  if ($null -eq $script:Programs) {
    $script:Programs = @(Search-Programs (@('game_scarlett_master.exe') + $LauncherExes + @($OtherExes.Keys)) 6)
    # the ones that were started on this PC, wherever they are: the search above doesn't go everywhere
    $have = @{}; foreach ($p in $script:Programs) { $have["$($p.Folder)\$($p.Name)".ToLower()] = $true }
    $script:Programs += @(foreach ($f in @(Get-StartedPrograms)) {
      try {
        if ($f -notmatch '^[A-Za-z]:\\') { continue }
        $n = Split-Path $f -Leaf; $d = Split-Path $f
        if ($n -like 'larp-*.exe' -and (Split-Path $d -Leaf) -ieq 'bin') { $n = 'larp-launcher.exe'; $d = Split-Path $d }   # larp-more-better's game, bin\larp-znver5.exe and the like
        if (($LauncherExes -notcontains $n -and -not $OtherExes.ContainsKey($n)) -or $have["$d\$n".ToLower()] -or -not [IO.File]::Exists([IO.Path]::Combine($d, $n))) { continue }
        $have["$d\$n".ToLower()] = $true; [pscustomobject]@{ Name = $n; Folder = $d.TrimEnd('\') }
      } catch { }
    })
  }
  $script:Programs
}
# Programs this PC knows were started or pinned: Windows' own list of program names it has shown, and shortcuts on the desktop,
# in the Start menu and on the taskbar. Only read. Nothing there or not readable: nothing.
function Get-StartedPrograms {
  try { foreach ($n in (Get-Item -LiteralPath 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\MuiCache' -ErrorAction Stop).GetValueNames()) { if ($n -match '^(.+\.exe)\.FriendlyAppName$') { $Matches[1] } } } catch { }
  try {
    $ws = New-Object -ComObject WScript.Shell
    $where = @(@('Desktop', 'CommonDesktopDirectory', 'Programs', 'CommonPrograms') | ForEach-Object { [Environment]::GetFolderPath($_) }) + $(if ($env:APPDATA) { Join-Path $env:APPDATA 'Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar' })
    foreach ($w in $where) { if ($w -and [IO.Directory]::Exists($w)) { foreach ($l in @(Get-ChildItem -LiteralPath $w -Filter *.lnk -File -Recurse -ErrorAction SilentlyContinue)) { try { $ws.CreateShortcut($l.FullName).TargetPath } catch { } } } }
  } catch { }
}
# Where AmericasLauncher and VILauncher put the launchers they build or install: deeper in AppData than the search goes, or
# in a folder that their settings name.
function Get-BuilderFolders {
  $l = $env:LOCALAPPDATA; if (-not $l) { return }
  foreach ($p in 'AmericasLauncher\sources', 'VILauncher\target', 'Mandyhub\target', 'VI Launcher\target', 'VIctoryBogdy\launcher\versions') { Join-Path $l $p }
  $settings = @(, @((Join-Path $l 'AmericasLauncher\config.json'), 'VodkaInstallDir', 'CustomRunnersDir'))
  if ($env:APPDATA) { $settings += , @((Join-Path $env:APPDATA 'VILauncher\settings.json'), 'install_dir') }
  foreach ($s in $settings) {
    try {
      if (-not [IO.File]::Exists($s[0])) { continue }
      $j = [IO.File]::ReadAllText($s[0]) | ConvertFrom-Json
      foreach ($k in $s[1..9]) { if ($k -and $j.$k -is [string] -and $j.$k -match '^[A-Za-z]:[\\/]..') { $j.$k } }
    } catch { }
  }
}
function Search-Programs([string[]]$names, [int]$depth) {
  $skip = @('windows', 'programdata', '$recycle.bin', 'system volume information', 'appdata', 'node_modules', '.git', 'winsxs', 'windowsapps')
  $todo = New-Object System.Collections.Queue; $seen = @{}
  foreach ($d in (Get-PSDrive -PSProvider FileSystem | Where-Object { $_.Free -ne $null -and $_.Root -match '^[A-Z]:\\$' })) { $todo.Enqueue(@($d.Root, $depth)) }
  $todo.Enqueue(@($env:USERPROFILE, $depth))
  foreach ($a in @($env:LOCALAPPDATA, $env:APPDATA)) { if ($a) { $todo.Enqueue(@($a, 3)) } }
  foreach ($a in @(Get-BuilderFolders)) { if ([IO.Directory]::Exists($a)) { $todo.Enqueue(@($a, 5)) } }
  while ($todo.Count) {
    $dir, $left = $todo.Dequeue()
    if (-not $dir) { continue }
    $key = $dir.TrimEnd('\').ToLower()
    if ($seen.ContainsKey($key) -and $seen[$key] -ge $left) { continue }
    $again = $seen.ContainsKey($key); $seen[$key] = $left
    if (-not $again) { foreach ($n in $names) { if ([IO.File]::Exists([IO.Path]::Combine($dir, $n))) { [pscustomobject]@{ Name = $n; Folder = $dir.TrimEnd('\') } } } }
    if ($left -le 0) { continue }
    try { $subs = (New-Object IO.DirectoryInfo $dir).GetDirectories() } catch { continue }
    foreach ($s in $subs) {
      if ($skip -contains $s.Name) { continue }
      if ($s.FullName -match '\\(target|release|debug)\\([^\\]+\\)*(deps|build|incremental|examples)$') { continue }      # Rust's build folders
      if (($s.Attributes -band [IO.FileAttributes]::ReparsePoint) -and (Get-Item -LiteralPath $s.FullName -Force -ErrorAction SilentlyContinue).LinkType) { continue }
      $todo.Enqueue(@($s.FullName, ($left - 1)))
    }
  }
}

# The folder a path really is, following junctions and symbolic links on the way (two names for one folder,
# like a %LOCALAPPDATA%\victory junction to darner, must not be treated as two folders).
function Resolve-RealPath([string]$p) {
  $full = [IO.Path]::GetFullPath($p).TrimEnd('\')
  for ($round = 0; $round -lt 8; $round++) {
    $parts = $full.Split('\'); $cur = $parts[0] + '\'; $changed = $false
    for ($i = 1; $i -lt $parts.Count; $i++) {
      $cur = Join-Path $cur $parts[$i]
      $item = Get-Item -LiteralPath $cur -Force -ErrorAction SilentlyContinue
      if ($item -and ($item.LinkType -eq 'Junction' -or $item.LinkType -eq 'SymbolicLink') -and $item.Target) {
        $t = @($item.Target)[0]
        if ($t -like 'Volume{*' -or $t -like '\\?\Volume{*') { continue }          # a whole drive that is mounted in a folder: that is its name
        if (-not [IO.Path]::IsPathRooted($t)) { $t = Join-Path (Split-Path $cur) $t }
        $rest = if ($i + 1 -lt $parts.Count) { '\' + (($parts[($i + 1)..($parts.Count - 1)]) -join '\') } else { '' }
        $full = ([IO.Path]::GetFullPath($t).TrimEnd('\')) + $rest; $changed = $true; break
      }
    }
    if (-not $changed) { return $full }
  }
  return $full
}

# UTF-8 with a mark: Windows PowerShell's default would lose letters like the Polish l in a user name.
# Written beside the old file, read back, then swapped in, so a full disk or a closed window can't lose the old one.
function Save-Json($data, $file) {
  $new = "$file.new"
  ConvertTo-Json $data -Depth 4 | Set-Content -LiteralPath $new -Encoding UTF8
  if (-not (Get-Content -LiteralPath $new -Raw | ConvertFrom-Json)) { throw "could not write $file" }
  if ([IO.File]::Exists($file)) { [IO.File]::Replace($new, $file, "$file.bak") } else { [IO.File]::Move($new, $file) }
}

# Files of other mods or of the user under a mods folder's rpf folder (hidden ones too); vicerpf-signed.txt is vicerpf's own.
function Get-OtherFiles($dir) {
  if (Test-Path -LiteralPath $dir) { Get-ChildItem -LiteralPath $dir -Recurse -File -Force | Where-Object { $_.Name -ne 'vicerpf-signed.txt' } }
}

# larp-more-better's folder has larp-launcher.exe, and its game is bin\larp-znver5.exe or the like.
function Test-Lmb($mods) {
  $top = Split-Path $mods
  if (Test-Path -LiteralPath (Join-Path $top 'larp-launcher.exe')) { return $true }
  $bin = Join-Path $top 'bin'
  return [bool]((Test-Path -LiteralPath $bin) -and (Get-ChildItem -LiteralPath $bin -Filter 'larp-*.exe' -File))
}

# A damaged one (a power cut) must not stop the installer or the uninstaller: then the copy from before it counts.
function Read-Record {
  foreach ($f in $Record, "$Record.bak") {
    if (-not (Test-Path -LiteralPath $f)) { if ($f -eq $Record) { return $null }; continue }
    try { $r = Get-Content -LiteralPath $f -Raw | ConvertFrom-Json; if ($r -and $r.Mods) { return $r } } catch { }
    Write-Warn "the install record $f can't be read."
  }
  return $null
}
