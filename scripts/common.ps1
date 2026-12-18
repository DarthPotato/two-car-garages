# Two-Car Garages: shared parts of install.ps1 and uninstall.ps1 (Windows PowerShell 5.1).
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$ModName = 'twocar-garages'
$ModVersion = '1.0.1'
$App = Join-Path $env:LOCALAPPDATA 'TwoCarGarages'          # tools, the built mod, save backups, the install record
$Record = Join-Path $App 'installed.json'
$ArchiveRel = 'rpf\pack\story000\story000.rpf'              # where the loader finds the rebuilt archive, under a mods folder

# The tools, from their official releases only, each checked before use.
$VicerpfVersion = 'v0.4.0'
$VicerpfUrl = "https://github.com/0x000NULL/vicerpf/releases/download/$VicerpfVersion/vicerpf-$VicerpfVersion-windows-x64.zip"
$VicerpfSha256 = '6a3161dfe80466b796e583e94589dca2a98610c4bb42ef494fcf3df600ca86fa'
$NodeVersion = 'v24.20.0'
$NodeUrl = "https://nodejs.org/dist/$NodeVersion/node-$NodeVersion-win-x64.zip"
$NodeSums = "https://nodejs.org/dist/$NodeVersion/SHASUMS256.txt"
$EditorUrl = 'https://projects.ethanaldrich.net/gta6-save-editor/editor.html'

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

function Assert-GameClosed {
  $names = 'victory', 'foxhound', 'darner', 'larp', 'vodka', 'OceanDrive', 'game_scarlett_master'
  $running = Get-Process -ErrorAction SilentlyContinue | Where-Object { $names -contains $_.ProcessName }
  if ($running) { Stop-Install ("Close the game first (running: " + (($running | ForEach-Object ProcessName | Select-Object -Unique) -join ', ') + ').') }
}

function Get-Download($url, $file) {
  Write-Note "downloading $url"
  Invoke-WebRequest -Uri $url -OutFile $file -UseBasicParsing
}

function Get-Vicerpf {
  $dir = Join-Path $App "tools\vicerpf-$VicerpfVersion"
  $exe = Get-ChildItem $dir -Recurse -Filter vicerpf.exe -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($exe) { return $exe.FullName }
  New-Item -ItemType Directory -Force $dir | Out-Null
  $zip = Join-Path $dir 'vicerpf.zip'
  Get-Download $VicerpfUrl $zip
  if ((Get-FileHash $zip -Algorithm SHA256).Hash.ToLower() -ne $VicerpfSha256) { Remove-Item $zip; Stop-Install 'the vicerpf download does not match its published SHA-256.' }
  Expand-Archive $zip $dir -Force; Remove-Item $zip
  return (Get-ChildItem $dir -Recurse -Filter vicerpf.exe | Select-Object -First 1).FullName
}

function Get-Node {
  $onPath = Get-Command node -ErrorAction SilentlyContinue
  if ($onPath) {
    $v = (& $onPath.Source --version) -replace '^v', ''
    if ([int]($v.Split('.')[0]) -ge 18) { return $onPath.Source }
  }
  $dir = Join-Path $App "tools\node-$NodeVersion"
  $exe = Get-ChildItem $dir -Recurse -Filter node.exe -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($exe) { return $exe.FullName }
  New-Item -ItemType Directory -Force $dir | Out-Null
  $zip = Join-Path $dir 'node.zip'; $sums = Join-Path $dir 'SHASUMS256.txt'
  Get-Download $NodeUrl $zip
  Get-Download $NodeSums $sums
  $want = (Select-String -Path $sums -Pattern ("node-$NodeVersion-win-x64.zip") -SimpleMatch | Select-Object -First 1).Line.Split(' ')[0]
  if ((Get-FileHash $zip -Algorithm SHA256).Hash.ToLower() -ne $want) { Remove-Item $zip; Stop-Install 'the Node.js download does not match its published SHA-256.' }
  Expand-Archive $zip $dir -Force; Remove-Item $zip, $sums
  return (Get-ChildItem $dir -Recurse -Filter node.exe | Select-Object -First 1).FullName
}

# Runs vicerpf with an empty name list: entries are found by their names' hashes, so the slow name scan isn't needed.
function Invoke-Vicerpf {
  param([string]$Exe, [string[]]$Arguments)
  $names = Join-Path $App 'empty-names.txt'
  if (-not (Test-Path $names)) { New-Item -ItemType File -Force $names | Out-Null }
  $env:VICERPF_NAMES = $names
  & $Exe @Arguments
  if ($LASTEXITCODE -ne 0) { Stop-Install ("vicerpf " + ($Arguments -join ' ') + " failed (exit $LASTEXITCODE).") }
}

function Find-GameDir([string]$given) {
  if ($given) { return $given }
  $cfg = Join-Path $App 'config.json'
  if (Test-Path $cfg) { $g = (Get-Content $cfg -Raw | ConvertFrom-Json).GameDir; if ($g -and (Test-Path (Join-Path $g 'game_scarlett_master.exe'))) { return $g } }
  Write-Note 'looking for the game folder (game_scarlett_master.exe) on your drives...'
  foreach ($d in (Get-PSDrive -PSProvider FileSystem | Where-Object { $_.Free -ne $null -and $_.Root -match '^[A-Z]:\\$' })) {
    $hit = Get-ChildItem $d.Root -Filter game_scarlett_master.exe -Recurse -Depth 3 -ErrorAction SilentlyContinue |
      Where-Object { $_.FullName -notmatch '\\(Windows|ProgramData|\$Recycle\.Bin)\\' } | Select-Object -First 1
    if ($hit) { return $hit.DirectoryName }
  }
  Add-Type -AssemblyName System.Windows.Forms
  $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
  $dlg.Description = 'Pick the GTA VI game folder (the one with game_scarlett_master.exe)'
  if ($dlg.ShowDialog() -eq 'OK') { return $dlg.SelectedPath }
  return $null
}

# vodka.exe / larp.exe copies: a game layer's own folder, not a build tool's.
function Find-LayerExes([string]$name, [int]$depth = 5) {
  $roots = @($env:USERPROFILE) + (Get-PSDrive -PSProvider FileSystem | Where-Object { $_.Free -ne $null -and $_.Root -match '^[A-Z]:\\$' } | ForEach-Object Root)
  $found = foreach ($r in $roots) {
    Get-ChildItem $r -Filter $name -Recurse -Depth $depth -ErrorAction SilentlyContinue |
      Where-Object { $_.FullName -notmatch '\\(deps|build|incremental|examples|Windows|ProgramData|\$Recycle\.Bin)\\' }
  }
  $found | Sort-Object FullName -Unique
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
        if (-not [IO.Path]::IsPathRooted($t)) { $t = Join-Path (Split-Path $cur) $t }
        $rest = if ($i + 1 -lt $parts.Count) { '\' + (($parts[($i + 1)..($parts.Count - 1)]) -join '\') } else { '' }
        $full = ([IO.Path]::GetFullPath($t).TrimEnd('\')) + $rest; $changed = $true; break
      }
    }
    if (-not $changed) { return $full }
  }
  return $full
}

function Read-Record {
  if (Test-Path $Record) { return Get-Content $Record -Raw | ConvertFrom-Json }
  return $null
}
