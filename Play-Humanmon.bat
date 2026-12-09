@echo off
setlocal EnableExtensions DisableDelayedExpansion
rem Launch the project with Godot 4.7.2 or a compatible Godot 4.7 build.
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
if not exist "%PROJECT%\.godot\global_script_class_cache.cfg" if "%~1"=="" goto first_import
start "" /d "%PROJECT%" "%ENGINE%" --path "%PROJECT%" %*
if errorlevel 1 goto failed_launch
exit /b 0

:first_import
echo No Godot import cache yet. Opening the editor; press F5 when the import finishes.
start "" /d "%PROJECT%" "%ENGINE%" --editor --path "%PROJECT%"
if errorlevel 1 goto failed_launch
exit /b 0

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

:failed_launch
echo Windows could not start Godot. Check the executable path and build.
:failed
pause
exit /b 1
