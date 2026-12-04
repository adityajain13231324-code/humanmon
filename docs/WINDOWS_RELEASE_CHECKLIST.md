# Windows launch and export checks

## Run from source

Double-click `Play-Humanmon.bat`. It uses `HUMANMON_GODOT` first if set (an unquoted full path to the Godot executable), then looks in `tools\godot`, beside the project, and on `PATH`. It recognizes `Godot_v4.7.2-stable_win64.exe`, `godot.exe`, and `godot4.exe`. Use the matching Godot 4.7.2 build for repeatable testing. The launcher neither installs nor downloads the editor. On a fresh checkout it opens the editor for import; press F5 once the import finishes. You can also open `project.godot` manually.

## Verify a Windows export

Install the Godot export templates matching the editor version, import the project, then use **Project → Export → Windows Desktop → Export Project** with **Export With Debug** unchecked. The preset embeds the game data; a source checkout and the launcher are not needed to play the exported build.

Copy only the generated release artifact(s) to a clean Windows machine or VM with no Godot installed and test:

- Boot, new game, and resuming from a newly created save.
- At least one Arena battle: sprites, hit feedback, and music/SFX through speakers or headphones.
- Story intro, arrival in Hopewell, and entering the Humanmon Center.
- Keyboard and mouse Back, window sizing, and clean exit.
- No missing assets or source folder dependency.

Record the editor/template version and Windows setup with the result. A source playtest does not prove the exported build works on another PC.
