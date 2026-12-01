@echo off
rem Double-click to play the HUMANMON combat prototype (runs the project with the bundled Godot 4.7.2).
set "GODOT=C:\Users\Yashwant Kumar Jain\Documents\Codex\2026-10-20\here-is-a-drafted-idea-im-2\work\tools\godot\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" (
  echo Godot was not found at:
  echo   %GODOT%
  echo Open the project in your own Godot 4.7 editor instead: Import, pick project.godot, then press F5.
  pause
  exit /b 1
)
start "" "%GODOT%" --path "%~dp0." %*
