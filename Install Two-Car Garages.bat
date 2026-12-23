@echo off
rem Two-Car Garages: installs the mod and upgrades your saves (backups first). Close the game before running.
if not exist "%~dp0scripts\install.ps1" (
  echo Unzip the whole folder first ^(right-click the zip, Extract All^), then run this again from there.
  echo.
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\install.ps1" %*
echo.
pause
