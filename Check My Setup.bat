@echo off
rem Two-Car Garages: looks at your launchers, the mod and your saves, and writes what it sees to a text file. Changes nothing.
rem Double-click it, or drop the folder of the launcher you play with on it if that isn't in the report.
setlocal DisableDelayedExpansion
if not exist "%~dp0scripts\install.ps1" goto :zipped
set "FIRST=%~1"
if not defined FIRST goto :plain
if "%FIRST:~0,1%"=="-" goto :options
rem A folder was dropped. The installer reads its path itself: cmd splits one with an ^& or a comma in it.
set TWOCAR_ARGS=%*
set "TWOCAR_PS=%~dp0scripts\install.ps1"
setlocal EnableDelayedExpansion
set "TWOCAR_LINE=!CMDCMDLINE!"
powershell -NoProfile -ExecutionPolicy Bypass -File "!TWOCAR_PS!" -Check -Dropped
goto :end
:options
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\install.ps1" -Check %*
goto :end
:plain
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\install.ps1" -Check
:end
echo.
pause
exit /b
:zipped
echo Unzip the whole folder first (right-click the zip, Extract All), then run this again from there.
echo.
pause
exit /b 1
