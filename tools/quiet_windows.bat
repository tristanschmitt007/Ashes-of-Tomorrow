@echo off
rem ============================================================================
rem  ASHES OF TOMORROW - a test run with a window that stays out of the way
rem
rem    tools\quiet_windows.bat --test=t_perf
rem
rem  The run has its own user folder (%TEMP%\aot_quiet), so it never touches the
rem  saves and settings of the player. In that folder lies "start.cfg" (a copy of
rem  tools\quiet.cfg): the engine reads it before it opens the window, which is
rem  then small, beyond the edge of the desktop and never takes the keyboard.
rem  GODOT can name the Godot 4.8 program (the "console" one shows the output).
rem ============================================================================
setlocal EnableExtensions
cd /d "%~dp0.."
if not defined GODOT for %%F in ("%CD%\Godot*console*.exe" "%CD%\Godot*.exe") do if not defined GODOT set "GODOT=%%~fF"
if not defined GODOT set "GODOT=godot"
set "APPDATA=%TEMP%\aot_quiet"
set "HOME_DIR=%APPDATA%\Godot\app_userdata\Ashes of Tomorrow"
if not exist "%HOME_DIR%" mkdir "%HOME_DIR%"
copy /y "tools\quiet.cfg" "%HOME_DIR%\start.cfg" >nul
"%GODOT%" --path . -- %* --quiet-window
exit /b %ERRORLEVEL%
