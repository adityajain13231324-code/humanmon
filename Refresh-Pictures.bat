@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem Makes the game notice pictures and sounds you changed (for example with tools\pixel_editor.html).
rem Run it after saving a picture, then play as usual.
for %%D in ("%~dp0.") do set "PROJECT=%%~fD"
if not exist "%PROJECT%\project.godot" goto missing_project

set "ENGINE="
if defined HUMANMON_GODOT goto use_override

rem Check the project's portable Godot locations before looking on PATH.
for %%D in ("%PROJECT%\tools\godot" "%PROJECT%") do (
  for %%E in (Godot_v4.7.2-stable_win64.exe godot.exe godot4.exe) do (
    if not defined ENGINE if exist "%%~D\%%E" if not exist "%%~D\%%E\*" set "ENGINE=%%~D\%%E"
  )
)
if defined ENGINE goto launch
for %%E in (godot.exe godot4.exe Godot_v4.7.2-stable_win64.exe) do (
  if not defined ENGINE if not "%%~$PATH:E"=="" set "ENGINE=%%~$PATH:E"
)
if not defined ENGINE goto missing_engine
goto launch

:use_override
for %%E in ("%HUMANMON_GODOT%") do set "ENGINE=%%~fE"
if not exist "%ENGINE%" goto bad_override
if exist "%ENGINE%\*" goto bad_override
for %%E in ("%ENGINE%") do if /i not "%%~xE"==".exe" goto bad_override

:launch
echo Refreshing the game's pictures and sounds. This takes a few seconds...
"%ENGINE%" --headless --path "%PROJECT%" --import >nul 2>&1
if errorlevel 1 goto failed_import
echo Done. Your changes will show the next time you play.
"%SystemRoot%\System32\timeout.exe" /t 4 >nul
exit /b 0

:failed_import
echo Godot could not refresh the pictures. Open the project in the Godot editor once instead.
goto failed

:missing_project
echo HUMANMON's project.godot was not found beside this launcher.
goto failed

:missing_engine
echo Godot was not found next to the project, in tools\godot, or on PATH.
echo Set HUMANMON_GODOT to the full path of your Godot 4.7.2 executable.
goto failed

:bad_override
echo HUMANMON_GODOT does not point to a Godot executable.
echo Check the path or unset it to search the project folders and PATH.
goto failed

:failed
pause
exit /b 1
