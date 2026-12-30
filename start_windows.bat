@echo off
rem ============================================================================
rem  ASHES OF TOMORROW - start on Windows
rem
rem  Starts the game with a Godot 4.8 program. It looks for one
rem    1. next to this file: any file named Godot*.exe, then
rem    2. in the PATH: godot.exe or godot4.exe.
rem  On the first start Godot prepares the pictures and sounds. That takes
rem  one to two minutes and happens only once.
rem
rem  Written without labels on purpose, so that it also runs when a tool has
rem  turned its line ends into Unix ones.
rem ============================================================================
setlocal EnableExtensions
title Ashes of Tomorrow
cd /d "%~dp0"

if not exist "project.godot" (
    echo.
    echo  This file must stay in the game folder, next to project.godot.
    echo  Put it back there and start it again.
    echo.
    pause
    exit /b 1
)

set "GODOT="

rem --- 1. a Godot program next to this file. The "console" twin is only a helper: skip it.
for %%F in ("%~dp0Godot*.exe") do (
    echo %%~nxF | findstr /i "console" >nul || if not defined GODOT set "GODOT=%%~fF"
)

rem --- 2. a Godot program in the PATH
for %%N in (godot.exe godot4.exe) do (
    if not defined GODOT for /f "delims=" %%P in ('where %%N 2^>nul') do if not defined GODOT set "GODOT=%%P"
)

if not defined GODOT (
    echo.
    echo  ASHES OF TOMORROW needs the program "Godot", version 4.8, to run,
    echo  and none was found.
    echo.
    echo  What to do:
    echo    1. Open  https://godotengine.org/download/windows/  in your browser.
    echo    2. Download "Godot Engine" 4.8. Take the standard one, not ".NET". It is free.
    echo    3. Unpack the zip file. Inside is a file like
    echo         Godot_v4.8-stable_win64.exe
    echo    4. Put that file into this folder, next to start_windows.bat:
    echo         "%~dp0"
    echo    5. Start start_windows.bat again.
    echo.
    echo  Nothing has to be installed.
    echo.
    pause
    exit /b 1
)

rem --- is it a Godot 4.8?
set "VER="
for /f "delims=" %%V in ('call "%GODOT%" --version 2^>nul') do if not defined VER set "VER=%%V"
if not defined VER set "VER=4.8 assumed"
if not "%VER:~0,3%"=="4.8" (
    echo.
    echo  Found Godot version %VER%
    echo  The game is made for Godot 4.8. Another version may refuse to open it
    echo  or show errors. Godot 4.8 is free: https://godotengine.org/download/windows/
    echo.
    choice /c YN /m "Start anyway"
    if errorlevel 2 exit /b 1
)

rem --- first start: let Godot import the assets
if not exist ".godot\imported" (
    echo.
    echo  First start: Godot prepares the pictures and sounds of the game.
    echo  This takes one to two minutes and happens only once. Please wait ...
    echo.
    "%GODOT%" --headless --path . --import
)
if not exist ".godot\imported" (
    echo.
    echo  Godot could not prepare the game. Start the Godot program yourself,
    echo  choose "Import", pick the file project.godot in this folder, wait until
    echo  the bar at the bottom is done, close Godot and start this file again.
    echo.
    pause
    exit /b 1
)

echo  Starting Ashes of Tomorrow ...
start "" "%GODOT%" --path .
exit /b 0
