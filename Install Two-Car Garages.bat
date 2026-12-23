@echo off
rem Two-Car Garages: installs the mod and upgrades your saves (backups first). Close the game before running.
rem Double-click it, or drop your launcher's folder on it if it doesn't find your launcher by itself.
if not exist "%~dp0scripts\install.ps1" (
  echo Unzip the whole folder first ^(right-click the zip, Extract All^), then run this again from there.
  echo.
  pause
  exit /b 1
)
set "DROP="
if not "%~1"=="" if exist "%~1" set "DROP=%~1"
if defined DROP (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\install.ps1" -Folder "%DROP%"
) else (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\install.ps1" %*
)
echo.
pause
