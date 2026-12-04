# Story save slots

- In the field, pause and choose **Save Game**. Five manual slots are available. The first empty one is selected by default. To replace a slot, confirm deliberately (Cancel is selected first).
- **Load Game** is on both the title and the field's pause menu. Select a checkpoint to see its area preview, player name, in-game day, lead Humanmon and level, party size, and local save date.
- **Continue Story** resumes the active autosave. The existing single save is already the autosave; merely opening Save or Load does not migrate or rewrite it.
- Manual slots do not move with the autosave. Loading a manual checkpoint makes it the active story and leaves the manual slot itself unchanged. Starting a new story or switching checkpoint keeps the story you leave in **Previous Story**, one rotating recovery slot. Use a manual slot if you want to keep that story indefinitely.
- A checkpoint records saved Story progress, team, HP, items, flags, location and time. It is not a mid-battle snapshot. Test Arena progress and Options stay shared.
- Damaged checkpoints with a usable backup are marked **Recovered**. The menu never overwrites a file just by browsing.

The Windows Playtest keeps its existing profile location. In source, `tests/story_slot_storage.gd` verifies independent files, timestamp and recovery; `tests/story_slots_integration.gd` drives keyboard, mouse and controller events through the real title, field and confirmation menus. Use a disposable user-data profile for tests.
