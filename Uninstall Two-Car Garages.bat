@echo off
rem Two-Car Garages: removes the mod from every mods folder it was installed into. Saves are not changed.
if not exist "%~dp0scripts\uninstall.ps1" (
  echo Unzip the whole folder first ^(right-click the zip, Extract All^), then run this again from there.
  echo.
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\uninstall.ps1" %*
echo.
pause
