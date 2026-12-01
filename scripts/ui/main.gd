extends Control
## Boot scene + screen router. Owns the loaded content and session settings.
## Screens: launch (built here), arena (scenes/arena), battle (scenes/battle).

const ARENA_SCENE := preload("res://scenes/arena/arena.tscn")
const BATTLE_SCENE := preload("res://scenes/battle/battle.tscn")
const OVERWORLD_SCRIPT := preload("res://scripts/overworld/overworld_screen.gd")
const INTRO_SCRIPT := preload("res://scripts/story/story_intro.gd")
const TITLE_BG := preload("res://assets/ui/title_bg.png")

var content: ContentDB
var settings := {"reduced_motion": false, "sound": true, "music": true}
## Levels, XP, unlocked things (see Progression). Loaded from and saved to `save_path`.
var progress: Dictionary = {}
var save_path := SaveGame.DEFAULT_PATH
var save_warning := ""
## Sound effects: assets/sfx/<name>.wav, made by tools/make_sfx.py (original, no outside files).
const SFX_NAMES := ["menu_move", "menu_select", "menu_back", "attack", "hit", "hit_super", "hit_weak",
	"faint", "guard", "send_out", "charge", "victory", "defeat", "transform", "heal", "level_up", "dodge",
	"bump", "encounter", "star", "flash", "door"]
var _sfx: Dictionary = {}
## Music loops: assets/music/<name>.wav, made by tools/make_music.py. `music_now` = what's playing ("" = silence).
var music_now := ""
var _music: AudioStreamPlayer
## Every sound the game asked for, in order (the UI smoke test reads this).
var sfx_log: Array[String] = []
## Remembered arena choices so "Back to Arena" keeps the setup.
var arena_choice := {
	"party": ["iron_man", "captain_america", "thor", "spider_man", "edward_elric", "flash"],
	"encounter": "first_fight",
}
var current: Control
## Story Mode: things that last until you leave to the title screen (Blots beaten, messages to show).
var story_session := {"beaten": [], "pending": [], "banner_map": ""}
## "story" while a Story Mode battle is running (XP goes to the story team, not the arena's).
var battle_context := ""
var _story_blot := ""
## The game draws at 640x360 ("2x pixels"). Menus, arena and battle were laid out at 320x180,
## so they live in `ui_root`, which is shown at 2x and looks exactly as before.
## New screens (story intro, overworld) are added at full 640x360 detail with `_set_screen(c, true)`.
const UI_SCALE := 2
var ui_root: Control
var _help: Control
var _options_box: Control
var _options_close := Callable()
var _last_focus: Control
var _help_rich: RichTextLabel


func _ready() -> void:
	theme = UIKit.make_theme()
	_setup_sfx()
	_music = AudioStreamPlayer.new()
	_music.volume_db = -7.0
	add_child(_music)
	var bg := ColorRect.new()
	bg.color = UIKit.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	ui_root = Control.new()
	ui_root.name = "UIRoot"
	ui_root.size = Vector2(320, 180)
	ui_root.scale = Vector2(UI_SCALE, UI_SCALE)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ui_root)
	content = ContentDB.load_default()
	if not content.is_valid():
		show_errors(content.errors)
		return
	var loaded := SaveGame.load_file(save_path, content)
	progress = loaded["progress"]
	save_warning = str(loaded["warning"])
	if typeof(progress.get("settings")) == TYPE_DICTIONARY:
		for k in progress["settings"]:
			if settings.has(k):
				settings[k] = progress["settings"][k]
	show_launch()


## Writes levels, unlocks and settings to the save file.
func save_now() -> void:
	progress["settings"] = settings.duplicate()
	var err := SaveGame.save_file(save_path, progress)
	if err != "":
		push_warning(err)


## After a win: every Humanmon in the team gets the XP. Returns the messages to show.
func award_xp(state: BattleState, party: Array) -> Array[String]:
	var target: Dictionary = progress["story"] if battle_context == "story" and progress.has("story") else progress
	var msgs := Progression.give_xp(target, content, party, Progression.xp_for_win(state))
	save_now()
	return msgs


## Resets levels and XP to a fresh save (keeps settings).
func reset_progress() -> void:
	var story: Variant = progress.get("story")
	progress = Progression.new_progress(content)
	if story != null:
		progress["story"] = story   # the arena reset never touches Story Mode
	save_now()


func _setup_sfx() -> void:
	for n in SFX_NAMES:
		var path := "res://assets/sfx/%s.wav" % n
		if not ResourceLoader.exists(path):
			push_warning("missing sound " + path)
			continue
		var p := AudioStreamPlayer.new()
		p.stream = load(path)
		add_child(p)
		_sfx[n] = p
	# Menu sounds for every screen: a blip when the arrow keys move the focus, a chirp when a button is pressed.
	get_viewport().gui_focus_changed.connect(func(_c: Control):
		for a in ["ui_up", "ui_down", "ui_left", "ui_right"]:
			if Input.is_action_pressed(a):
				sfx("menu_move")
				return)
	get_tree().node_added.connect(func(n: Node):
		if n is BaseButton:
			(n as BaseButton).pressed.connect(sfx.bind("menu_select")))


## Starts a music loop ("title", "town", "battle"), or stops the music with "". Keeps playing if it's already on.
func music(track: String) -> void:
	if track == music_now and (track == "" or _music.playing or not bool(settings.get("music", true))):
		return
	music_now = track
	_music.stop()
	if track == "" or not bool(settings.get("music", true)):
		return
	var path := "res://assets/music/%s.wav" % track
	if not ResourceLoader.exists(path):
		push_warning("missing music " + path)
		return
	var st: AudioStreamWAV = load(path)
	st.loop_mode = AudioStreamWAV.LOOP_FORWARD
	st.loop_begin = 0
	st.loop_end = int(st.get_length() * st.mix_rate)
	_music.stream = st
	_music.play()


## Plays a sound effect by name (see SFX_NAMES). Does nothing when sound is turned off.
func sfx(sound_name: String) -> void:
	sfx_log.append(sound_name)
	if not bool(settings.get("sound", true)) or not _sfx.has(sound_name):
		return
	var p: AudioStreamPlayer = _sfx[sound_name]
	p.play()


func _set_screen(c: Control, native := false) -> void:
	if current != null and is_instance_valid(current):
		current.queue_free()
	current = c
	if native:
		add_child(c)
	else:
		ui_root.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func show_errors(errors: Array) -> void:
	var root := Control.new()
	var p := PanelContainer.new()
	p.position = Vector2(8, 8)
	p.size = Vector2(304, 164)
	root.add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	v.add_child(UIKit.label("CONTENT ERRORS - the game will not guess missing data:", 8, UIKit.BAD))
	var r := UIKit.rich(7)
	r.custom_minimum_size = Vector2(296, 130)
	r.scroll_active = true
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	r.text = "\n".join(errors.map(func(e): return "- " + str(e)))
	v.add_child(r)
	var q := UIKit.button("Quit")
	q.pressed.connect(func(): get_tree().quit())
	v.add_child(q)
	_set_screen(root)
	q.grab_focus()
	for e in errors:
		push_error(str(e))


func show_launch() -> void:
	music("title")
	battle_context = ""
	story_session = {"beaten": [], "pending": [], "banner_map": ""}
	var root := Control.new()
	# the picture (logo, night sky, six lights, Hopewell rooftops) is made by tools/make_title.py
	var bg := TextureRect.new()
	bg.texture = TITLE_BG
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE   # (set before the size, or the picture keeps its 640x360 size)
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.position = Vector2.ZERO
	bg.size = Vector2(320, 180)
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	var v := VBoxContainer.new()
	v.position = Vector2(110, 60)
	v.size = Vector2(100, 110)
	v.add_theme_constant_override("separation", 3)
	root.add_child(v)
	var story_buttons: Array = []
	if (progress.get("story", {}) as Dictionary).is_empty():
		var b_story := UIKit.button("Story Mode")
		b_story.pressed.connect(show_story_intro)
		story_buttons.append(b_story)
	else:
		var b_cont := UIKit.button("Continue Story")
		b_cont.pressed.connect(show_overworld)
		var b_new := UIKit.button("New Story")
		b_new.pressed.connect(func(): _confirm("Start a new story? Your current story (team and levels) will be erased.", show_story_intro, b_new))
		story_buttons.append(b_cont)
		story_buttons.append(b_new)
	var b_arena := UIKit.button("Test Arena")
	b_arena.pressed.connect(show_arena)
	var b_help := UIKit.button("Controls & Help")
	b_help.pressed.connect(func(): _last_focus = b_help; show_help())
	var b_opts := UIKit.button("Options")
	b_opts.pressed.connect(func(): _options(b_opts))
	var b_quit := UIKit.button("Quit")
	b_quit.pressed.connect(func(): get_tree().quit())
	for b in story_buttons + [b_arena, b_help, b_opts, b_quit]:
		(b as Button).custom_minimum_size = Vector2(100, 14)
		(b as Button).alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(b)
	var foot := UIKit.label("Arrows/WASD move  -  Enter/Z select  -  Esc/X back", 6, Color("fff0c8"))
	foot.add_theme_color_override("font_outline_color", Color("1a1424"))
	foot.add_theme_constant_override("outline_size", 2)
	foot.position = Vector2(0, 169)
	foot.size = Vector2(320, 10)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(foot)
	if save_warning != "":
		var warn := UIKit.label(save_warning, 6, UIKit.BAD)
		warn.position = Vector2(4, 150)
		warn.size = Vector2(312, 14)
		warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		root.add_child(warn)
	_set_screen(root)
	(story_buttons[0] as Button).grab_focus()


## Sound, music and reduced motion, in a small box over the title screen (Esc or Back closes it).
func _options(back_focus: Control) -> void:
	var p := PanelContainer.new()
	p.name = "Options"
	p.position = Vector2(100, 62)
	p.size = Vector2(120, 70)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	p.add_child(v)
	var head := UIKit.label("OPTIONS", 8)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	var b_sound := UIKit.button(_sound_text())
	b_sound.pressed.connect(func():
		settings["sound"] = not bool(settings["sound"])
		save_now()
		b_sound.text = _sound_text())
	var b_music := UIKit.button(_music_text())
	b_music.pressed.connect(func():
		settings["music"] = not bool(settings["music"])
		save_now()
		b_music.text = _music_text()
		var now := music_now
		music_now = ""
		music(now if bool(settings["music"]) else ""))
	var b_motion := UIKit.button(_motion_text())
	b_motion.pressed.connect(func():
		settings["reduced_motion"] = not bool(settings["reduced_motion"])
		save_now()
		b_motion.text = _motion_text())
	var b_back := UIKit.button("Back")
	var close := func():
		p.queue_free()
		back_focus.grab_focus()
	b_back.pressed.connect(close)
	for b in [b_sound, b_music, b_motion, b_back]:
		(b as Button).custom_minimum_size = Vector2(110, 14)
		(b as Button).alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(b)
	current.add_child(p)
	# keep the arrow keys inside the box (wrap from Back to the top)
	var btns := [b_sound, b_music, b_motion, b_back]
	for i in btns.size():
		var b: Button = btns[i]
		b.focus_neighbor_top = b.get_path_to(btns[(i + 3) % 4])
		b.focus_neighbor_bottom = b.get_path_to(btns[(i + 1) % 4])
		b.focus_neighbor_left = b.get_path_to(b)
		b.focus_neighbor_right = b.get_path_to(b)
	_options_box = p
	_options_close = close
	b_sound.grab_focus()


## A small YES/NO box over the current screen.
func _confirm(text: String, on_yes: Callable, back_focus: Control) -> void:
	var p := PanelContainer.new()
	p.position = Vector2(40, 60)
	p.size = Vector2(240, 60)
	var v := VBoxContainer.new()
	p.add_child(v)
	var l := UIKit.label(text, 8)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(230, 0)
	v.add_child(l)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(h)
	var no := UIKit.button("NO")
	var yes := UIKit.button("YES")
	for b in [no, yes]:
		(b as Button).custom_minimum_size = Vector2(60, 14)
		h.add_child(b)
	no.pressed.connect(func(): p.queue_free(); back_focus.grab_focus())
	yes.pressed.connect(func(): p.queue_free(); on_yes.call())
	current.add_child(p)
	no.grab_focus()


# ================================================================== Story Mode

## Name entry + the opening cutscene. Ends by calling begin_story(name).
func show_story_intro() -> void:
	music("title")
	var s: Control = INTRO_SCRIPT.new()
	s.set("main", self)
	_set_screen(s, true)


## Starts a fresh story (erases the old one) and puts the player outside their house.
func begin_story(player_name: String) -> void:
	var story := Story.new_story(player_name)
	Story.set_flag(story, "intro_done")
	progress["story"] = story
	story_session = {"beaten": [], "pending": [], "banner_map": ""}
	save_now()
	show_overworld()


func show_overworld() -> void:
	music("town")
	battle_context = ""
	var o: Control = OVERWORLD_SCRIPT.new()
	o.set("main", self)
	_set_screen(o, true)


## A Blot battle from the town map. The story team fights at its own levels with the story bag.
func start_story_battle(encounter_id: String, enemy_level: int, blot_id: String) -> void:
	music("battle")
	var story: Dictionary = progress["story"]
	var party: Array = story.get("party", [])
	var o := Progression.battle_options(story, party)
	o["bag"] = (story.get("bag", {}) as Dictionary).duplicate()
	o["enemy_level"] = enemy_level
	o["hp"] = (story.get("hp", {}) as Dictionary).duplicate()
	battle_context = "story"
	_story_blot = blot_id
	var b: Control = BATTLE_SCENE.instantiate()
	b.set("main", self)
	b.set("party_ids", party.duplicate())
	b.set("encounter_id", encounter_id)
	b.set("options", o)
	b.set("story", true)
	_set_screen(b)


## Back from a Story Mode battle. Items used are gone; a beaten Blot stays away; losing sends you home.
func story_battle_done(state: BattleState, fled := false) -> void:
	battle_context = ""
	var story: Dictionary = progress["story"]
	var events := StoryText.load_file().section("events")
	if state != null:
		var bag := {}
		for k in state.bag:
			if int(state.bag[k]) > 0:
				bag[k] = int(state.bag[k])
		story["bag"] = bag
		# HP carries over to the next battle (until the Center or Mom heals the team)
		var hp := {}
		for f in state.teams[0]:
			hp[(f as Fighter).def.id] = maxi(1, (f as Fighter).hp)
		story["hp"] = hp
	if state != null and not fled and state.result != "":
		if state.result == "victory":
			(story_session["beaten"] as Array).append(_story_blot)
			if not Story.has(story, "first_win"):
				Story.set_flag(story, "first_win")
				(story_session["pending"] as Array).append_array(events.get("first_win", []))
		else:
			story["map"] = Story.TOWN
			story["pos"] = Story.HOME.duplicate()
			story["facing"] = "down"
			story.erase("hp")   # Mom lets your team rest
			(story_session["pending"] as Array).append_array(events.get("defeat", []))
	_story_blot = ""
	save_now()
	show_overworld()


func _music_text() -> String:
	return "Music: %s" % ("ON" if bool(settings.get("music", true)) else "OFF")


func _sound_text() -> String:
	return "Sound: %s" % ("ON" if bool(settings["sound"]) else "OFF")


func _motion_text() -> String:
	return "Reduced motion: %s" % ("ON" if bool(settings["reduced_motion"]) else "OFF")


func show_help() -> void:
	if _help != null and is_instance_valid(_help):
		_help.queue_free()
	_help = PanelContainer.new()
	_help.position = Vector2(6, 6)
	_help.size = Vector2(308, 168)
	var v := VBoxContainer.new()
	_help.add_child(v)
	v.add_child(UIKit.label("CONTROLS & HOW A ROUND WORKS", 8))
	var r := UIKit.rich(7)
	r.custom_minimum_size = Vector2(300, 136)
	r.scroll_active = true
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	r.text = HELP_TEXT
	_help_rich = r
	v.add_child(r)
	var close := UIKit.button("Close (Esc)")
	close.pressed.connect(close_help)
	v.add_child(close)
	ui_root.add_child(_help)
	close.grab_focus()


func close_help() -> void:
	if _help != null and is_instance_valid(_help):
		_help.queue_free()
	_help = null
	if _last_focus != null and is_instance_valid(_last_focus):
		_last_focus.grab_focus()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		sfx("menu_back")
	if _help != null and is_instance_valid(_help) and UIKit.scroll_rich(_help_rich, event):
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _options_box != null and is_instance_valid(_options_box) and event.is_action_pressed("ui_cancel"):
		_options_close.call()
		_options_box = null
		get_viewport().set_input_as_handled()
		return
	if _help != null and is_instance_valid(_help) and event.is_action_pressed("ui_cancel"):
		close_help()
		get_viewport().set_input_as_handled()


func show_arena() -> void:
	music("title")
	var a: Control = ARENA_SCENE.instantiate()
	a.set("main", self)
	_set_screen(a)


func start_battle(party: Array, encounter_id: String) -> void:
	music("battle")
	arena_choice["party"] = party.duplicate()
	arena_choice["encounter"] = encounter_id
	var b: Control = BATTLE_SCENE.instantiate()
	b.set("main", self)
	b.set("party_ids", party.duplicate())
	b.set("encounter_id", encounter_id)
	b.set("options", battle_options(party))
	_set_screen(b)


## Arena battle setup from the save: your team's levels (moves and GUARD styles unlock by level),
## Transform if unlocked, the test bag from data/items/items.json, and enemies at your team's average level.
func battle_options(party: Array) -> Dictionary:
	var o := Progression.battle_options(progress, party)
	o["bag"] = content.test_bag.duplicate()
	o["enemy_level"] = Progression.arena_enemy_level(progress, party)
	return o


const HELP_TEXT := """[b]Keys[/b]
Arrows / WASD: move.   Z / Enter: choose, and go to the next message.   X / Esc: back.
Tab: Stone chart.   L: all messages from this battle.   The mouse works too.

[b]How a battle works (like Pokemon)[/b]
It's 1 vs 1. Each turn you pick one thing:
- FIGHT: use one of your moves (up to 4, more unlock as you level up). Each move has a number of uses (like 15/15). Strong moves have only a few.
- GUARD: BLOCK takes half damage (not two turns in a row). DODGE (level 8) takes no damage if you're faster than the enemy, then rests 3 turns. COUNTER (level 15) takes the hit, then hits back with half of it.
- SPECIAL: TRANSFORM into a new form (Iron Man: War Machine Armor, Spider-Man: Symbiote Suit...). It costs 20% of max HP, then attacks do x1.5 damage for the rest of the battle. Once per battle.
- TEAM: switch to another Humanmon. Switching uses your turn, and the enemy still attacks.
- ITEMS: Potions give back HP, an Ether refills a move's uses, a Revive Shard brings back a knocked-out Humanmon. Using an item takes your turn.
- YIELD: give up and go back to the arena.

[b]Levels[/b]
Win a battle and EVERY Humanmon in your team gets XP. Levelling up makes them stronger (more HP, ATK and SPD).
Moves unlock as they level up: 2 moves at the start, a 3rd at level 5, a 4th at level 12. Your progress is saved automatically.
In the Test Arena, enemies are the same level as your team (the average).

Then the turn plays out, one message at a time:
- Switching, items, Transform and Guard happen first.
- Then the faster fighter (higher SPD) attacks first. If it's a tie, you go first.
- A knocked-out fighter doesn't get to attack.
- When an enemy is knocked out, the next one comes out. When yours is, you pick who goes next.
- Knock out every enemy to win.

[b]Stones (like Pokemon types)[/b]
Soul > Time > Mind > Space > Power > Reality > back to Soul.
Each Stone is SUPER EFFECTIVE (x2) on the next two, and NOT VERY EFFECTIVE (x1/2) on the two before it.
PLAIN moves (Punch, Kick...) do normal damage to everyone.
A move with the same Stone as its user does x1.5 (shown as "+bonus").
The FIGHT menu does NOT tell you if a move will work well. Learn it by trying (or press Tab for the Stone chart).

[b]Boss[/b]
When a boss "gathers power", its next attack is huge. Use GUARD on that turn!

There's no luck: the same choices always give the same result.
"""
