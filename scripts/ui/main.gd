extends Control
## Boot scene + screen router. Owns the loaded content and session settings.
## Screens: launch (built here), arena (scenes/arena), battle (scenes/battle).

const ARENA_SCENE := preload("res://scenes/arena/arena.tscn")
const BATTLE_SCENE := preload("res://scenes/battle/battle.tscn")
const OVERWORLD_SCRIPT := preload("res://scripts/overworld/overworld_screen.gd")
const INTRO_SCRIPT := preload("res://scripts/story/story_intro.gd")
const TITLE_BG := preload("res://assets/ui/title_bg.png")

var content: ContentDB
## Player settings (saved). Volumes are 0-100. text_speed: "slow", "normal", "fast" or "instant".
## clock: "game" (a day lasts 24 minutes), "pc" (your computer's clock) or "day" (always daytime).
var settings := {"reduced_motion": false, "sound": true, "music": true, "music_vol": 80, "sfx_vol": 80,
	"ambience_vol": 70, "text_speed": "normal", "clock": "game", "weather": true, "hud": true, "fullscreen": false,
	"battle_theme": "classic"}
## Levels, XP, unlocked things (see Progression). Loaded from and saved to `save_path`.
var progress: Dictionary = {}
var save_path := SaveGame.DEFAULT_PATH
var save_warning := ""
## Sound effects: assets/sfx/<name>.wav, made by tools/make_sfx.py (original, no outside files).
const SFX_NAMES := ["menu_move", "menu_select", "menu_back", "attack", "hit", "hit_super", "hit_weak",
	"faint", "guard", "send_out", "charge", "victory", "defeat", "transform", "heal", "level_up", "dodge",
	"bump", "encounter", "star", "flash", "door"]
## Extra sounds that are used when the file exists (made by tools/make_sfx2.py). Missing ones are skipped quietly.
const SFX_OPTIONAL := ["menu_open", "menu_close", "text_blip", "text_next", "error", "save", "toggle_on", "toggle_off",
	"slider_tick", "step_grass_1", "step_grass_2", "step_path_1", "step_path_2", "step_wood_1", "step_wood_2",
	"step_sand_1", "step_sand_2", "door_close", "item_get", "talk", "lights_on", "clock_chime", "splash",
	"hit_power", "hit_mind", "hit_soul", "hit_time", "hit_space", "hit_reality", "hit_neutral",
	"laser", "lightning", "web_shot", "shield_throw", "batarang", "katana_slash", "pistol_volley", "speed_blur",
	"low_hp", "xp_tick", "run_away", "blot_appear",
	# Astra round 3 (tools/make_sfx3.py)
	"stone_socket", "stone_swap", "gauntlet_open", "pocket_switch", "title_star", "title_start", "confirm_box",
	"xp_full", "crit_flash"]
## The owner's GBA-style sound pack (assets/sfx/gba/, from gba_rpg_sfx_pack_38.zip). A game sound listed here
## plays the pack's file instead of the built-in one; anything missing falls back to assets/sfx/<name>.wav.
const SFX_PACK_DIR := "res://assets/sfx/gba/%s.wav"
const SFX_PACK := {
	"menu_move": "ui/ui_cursor", "menu_select": "ui/ui_confirm", "menu_back": "ui/ui_cancel", "error": "ui/ui_error",
	"menu_open": "ui/ui_menu_open", "menu_close": "ui/ui_menu_close", "bag_open": "ui/ui_bag_open",
	"text_blip": "ui/ui_dialogue_blip", "save": "ui/ui_save_game",
	"step_path_1": "overworld/ow_step_stone", "step_path_2": "overworld/ow_step_stone",
	"step_wood_1": "overworld/ow_step_stone", "step_wood_2": "overworld/ow_step_stone",
	"step_grass_1": "overworld/ow_step_grass", "step_grass_2": "overworld/ow_step_grass",
	"step_sand_1": "overworld/ow_step_grass", "step_sand_2": "overworld/ow_step_grass",
	"bump": "overworld/ow_wall_bump", "door": "overworld/ow_door_open", "alert": "overworld/ow_alert_exclaim",
	"item_get": "overworld/ow_item_pickup", "heal": "overworld/ow_heal_station", "coin": "overworld/ow_shop_coin",
	"ledge": "overworld/ow_ledge_hop",
	"encounter": "battle/btl_encounter", "send_out": "battle/btl_deploy", "hp_drain": "battle/btl_hp_drain",
	"low_hp": "battle/btl_low_hp", "exp_fill": "battle/btl_exp_fill", "level_up": "battle/btl_level_up",
	"victory": "battle/btl_victory", "defeat": "battle/btl_defeat", "run_away": "battle/btl_flee",
	"charge": "battle/btl_stat_up",
	"hit_weak": "combat/cmb_hit_light", "hit": "combat/cmb_hit_heavy", "hit_super": "combat/cmb_hit_crit",
	"dodge": "combat/cmb_miss", "guard": "combat/cmb_block", "faint": "combat/cmb_ko",
	"laser": "combat/hero_repulsor_blast", "beam_charge": "combat/hero_repulsor_charge",
	"web_shot": "combat/hero_web_shot", "widows_bite": "combat/hero_widow_bite",
}
## Quieter sounds that play very often.
const SFX_DB := {"text_blip": -12.0, "step_grass_1": -10.0, "step_grass_2": -10.0, "step_path_1": -10.0,
	"step_path_2": -10.0, "step_wood_1": -10.0, "step_wood_2": -10.0, "step_sand_1": -10.0, "step_sand_2": -10.0,
	"xp_tick": -8.0, "slider_tick": -6.0}
const MUSIC_DB := -7.0
## Background sound loops from assets/ambience/ (rain, birds, crickets, sea...). Each "slot" plays one loop.
var _amb: Dictionary = {}       # slot -> AudioStreamPlayer
var _amb_now: Dictionary = {}   # slot -> track name
var _music_tween: Tween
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
## Tests set this to make the catch roll repeatable (0 = a new random seed every wild battle).
var wild_seed := 0
## Tests turn this off so no wild Humanmon wanders into a scripted walk.
var wild_spawns := true
var _help: Control
var _options_box: Control
var _last_focus: Control
var _help_rich: RichTextLabel


func _ready() -> void:
	theme = UIKit.make_theme()
	_setup_sfx()
	_music = AudioStreamPlayer.new()
	_music.volume_db = MUSIC_DB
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
	apply_settings()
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
	var names: Array = SFX_NAMES + SFX_OPTIONAL
	for k in SFX_PACK:
		if not k in names:
			names.append(k)
	for n in names:
		var path := "res://assets/sfx/%s.wav" % n
		if SFX_PACK.has(n) and ResourceLoader.exists(SFX_PACK_DIR % SFX_PACK[n]):
			path = SFX_PACK_DIR % SFX_PACK[n]
		if not ResourceLoader.exists(path):
			if n in SFX_NAMES:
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
## The stream for a track, set to loop. The owner's own files win: assets/music/<name>.ogg, then .mp3,
## then the built-in chiptune <name>.wav from tools/make_music.py. Short jingles (victory, heal_jingle) don't loop.
func music_stream(track: String, looping := true) -> AudioStream:
	for ext in ["ogg", "mp3", "wav"]:
		var path := "res://assets/music/%s.%s" % [track, ext]
		if not ResourceLoader.exists(path):
			continue
		var st: AudioStream = load(path)
		if st is AudioStreamWAV:
			var w := st as AudioStreamWAV
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD if looping else AudioStreamWAV.LOOP_DISABLED
			w.loop_begin = 0
			w.loop_end = int(w.get_length() * w.mix_rate)
		elif st is AudioStreamOggVorbis:
			(st as AudioStreamOggVorbis).loop = looping
		elif st is AudioStreamMP3:
			(st as AudioStreamMP3).loop = looping
		return st
	return null


func has_music(track: String) -> bool:
	for ext in ["ogg", "mp3", "wav"]:
		if ResourceLoader.exists("res://assets/music/%s.%s" % [track, ext]):
			return true
	return false


## Starts a music loop, or stops the music with "". `fade` (seconds) fades the old track out first.
func music(track: String, fade := 0.0) -> void:
	if track == music_now and (track == "" or _music.playing or not bool(settings.get("music", true))):
		return
	music_now = track
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	if fade > 0.0 and _music.playing:
		_music_tween = create_tween()
		_music_tween.tween_property(_music, "volume_db", -40.0, fade)
		_music_tween.tween_callback(_start_music.bind(track))
		return
	_start_music(track)


func _start_music(track: String) -> void:
	_music.stop()
	_music.volume_db = _music_db()
	if track == "" or track != music_now or not bool(settings.get("music", true)):
		return
	var st := music_stream(track)
	if st == null:
		push_warning("missing music " + track)
		return
	_music.stream = st
	_music.play()


func _music_db() -> float:
	return MUSIC_DB + linear_to_db(maxf(float(settings.get("music_vol", 80)) / 100.0, 0.001))


func _vol_db(key: String) -> float:
	return linear_to_db(maxf(float(settings.get(key, 80)) / 100.0, 0.001))


## Sets volumes and the window mode from `settings` (call after changing them).
func apply_settings() -> void:
	if _music_tween == null or not _music_tween.is_valid():
		_music.volume_db = _music_db()
	for n in _sfx:
		(_sfx[n] as AudioStreamPlayer).volume_db = float(SFX_DB.get(n, 0.0)) + _vol_db("sfx_vol")
	for slot in _amb:
		var p: AudioStreamPlayer = _amb[slot]
		p.volume_db = float(p.get_meta("base_db", 0.0)) + _vol_db("ambience_vol")
	if DisplayServer.get_name() != "headless":
		var fs := bool(settings.get("fullscreen", false))
		var mode := DisplayServer.window_get_mode()
		var is_fs := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
		if fs != is_fs:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fs else DisplayServer.WINDOW_MODE_WINDOWED)


## A background loop in a named slot ("bed" = rain/birds/crickets, "sea" = waves). "" fades the slot out.
## `db` is extra loudness for this place (e.g. -14 for rain heard from indoors).
func ambience(slot: String, track: String, db := 0.0, instant := false) -> void:
	if not _amb.has(slot):
		var np := AudioStreamPlayer.new()
		add_child(np)
		_amb[slot] = np
	var p: AudioStreamPlayer = _amb[slot]
	var on := bool(settings.get("sound", true))
	var target := db + _vol_db("ambience_vol")
	var path := "res://assets/ambience/%s.wav" % track
	if track == "" or not on or not ResourceLoader.exists(path):
		_amb_now[slot] = ""
		if p.playing:
			if instant:
				p.stop()
			else:
				var tw := create_tween()
				tw.tween_property(p, "volume_db", -50.0, 1.0)
				tw.tween_callback(func(): if str(_amb_now.get(slot, "")) == "": p.stop())
		return
	p.set_meta("base_db", db)
	if str(_amb_now.get(slot, "")) == track and p.playing:
		if absf(p.volume_db - target) > 0.5:
			create_tween().tween_property(p, "volume_db", target, 0.5)
		return
	_amb_now[slot] = track
	var st: AudioStream = load(path)
	if st is AudioStreamWAV:
		var w := st as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)
	p.stream = st
	p.volume_db = target if instant else -40.0
	p.play()
	if not instant:
		create_tween().tween_property(p, "volume_db", target, 1.5)


## A short tune from assets/music/ (item_jingle, partner_jingle, save_jingle, level_jingle) played once over the
## music, which dips while it plays. Returns false if the file doesn't exist (callers then play a sound effect).
func jingle(track: String) -> bool:
	sfx_log.append("jingle:" + track)
	if not has_music(track):
		return false
	if not bool(settings.get("music", true)):
		return true
	var st := music_stream(track, false)
	var p := AudioStreamPlayer.new()
	p.stream = st
	p.volume_db = _music_db() + 3.0
	add_child(p)
	p.play()
	if _music.playing:
		var tw := create_tween()
		tw.tween_property(_music, "volume_db", _music_db() - 14.0, 0.15)
		tw.tween_interval(maxf(0.2, st.get_length() - 0.3))
		tw.tween_property(_music, "volume_db", _music_db(), 0.6)
	p.finished.connect(p.queue_free)
	return true


## Stops every background loop (leaving Story Mode).
func ambience_stop() -> void:
	for slot in _amb:
		_amb_now[slot] = ""
		(_amb[slot] as AudioStreamPlayer).stop()


## A one-shot from assets/ambience/ (thunder).
func ambience_once(track: String) -> void:
	var path := "res://assets/ambience/%s.wav" % track
	if not bool(settings.get("sound", true)) or not ResourceLoader.exists(path):
		return
	var p := AudioStreamPlayer.new()
	p.stream = load(path)
	p.volume_db = _vol_db("ambience_vol")
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


## A speaker's short voice clip (assets/sfx/dialogue/<id>.wav, made with Astra). Returns false when
## that person has no clip, so the text box falls back to the typing blips.
var _voice_player: AudioStreamPlayer
var _voice_cache := {}

func voice(id: String) -> bool:
	var path := "res://assets/sfx/dialogue/%s.wav" % id
	if not _voice_cache.has(id):
		_voice_cache[id] = load(path) if ResourceLoader.exists(path) else null
	if _voice_cache[id] == null:
		return false
	sfx_log.append("voice_" + id)
	if not bool(settings.get("sound", true)):
		return true
	if _voice_player == null:
		_voice_player = AudioStreamPlayer.new()
		add_child(_voice_player)
	_voice_player.stream = _voice_cache[id]
	_voice_player.volume_db = -4.0 + _vol_db("sfx_vol")
	_voice_player.play()
	return true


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
		move_child(c, ui_root.get_index())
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
	ambience_stop()
	battle_context = ""
	story_session = {"beaten": [], "pending": [], "banner_map": ""}
	# the picture (logo, night sky, six lights, Hopewell rooftops) is made by tools/make_title.py;
	# TitleMenu draws it at 640x360 with the gold menu, sparkles and shooting stars
	var root := TitleMenu.new()
	root.main = self
	root.name = "Title"
	root.bg = TITLE_BG
	root.warning = save_warning
	var story_buttons: Array = []
	if (progress.get("story", {}) as Dictionary).is_empty():
		var b_story := Button.new()
		b_story.text = "Story Mode"
		b_story.pressed.connect(func(): sfx("title_start"); show_story_intro())
		story_buttons.append(b_story)
	else:
		var b_cont := Button.new()
		b_cont.text = "Continue Story"
		b_cont.pressed.connect(func(): sfx("title_start"); show_overworld())
		var b_new := Button.new()
		b_new.text = "New Story"
		b_new.pressed.connect(func(): _confirm("Start a new story? Your current story (team and levels) will be erased.", show_story_intro, b_new))
		story_buttons.append(b_cont)
		story_buttons.append(b_new)
	var b_arena := Button.new()
	b_arena.text = "Test Arena"
	b_arena.pressed.connect(show_arena)
	var b_help := Button.new()
	b_help.text = "Controls & Help"
	b_help.pressed.connect(func(): _last_focus = b_help; show_help())
	var b_opts := Button.new()
	b_opts.text = "Options"
	b_opts.pressed.connect(func(): _options(b_opts))
	var b_quit := Button.new()
	b_quit.text = "Quit"
	b_quit.pressed.connect(func(): get_tree().quit())
	_set_screen(root, true)
	for btn in story_buttons + [b_arena, b_help, b_opts, b_quit]:
		root.add_choice(btn)
	(story_buttons[0] as Button).grab_focus()


## The OPTIONS screen (scripts/ui/settings_screen.gd) over whatever is showing. Focus goes back to
## `back_focus` when it closes.
func _options(back_focus: Control) -> void:
	open_settings(back_focus)


func open_settings(back_focus: Control = null) -> SettingsScreen:
	var scr := SettingsScreen.new()
	scr.main = self
	scr.name = "Options"
	add_child(scr)
	_options_box = scr
	scr.closed.connect(func():
		_options_box = null
		if back_focus != null and is_instance_valid(back_focus):
			back_focus.grab_focus())
	return scr


## A small YES/NO box over the current screen.
func _confirm(text: String, on_yes: Callable, back_focus: Control) -> void:
	var d := GoldDialog.new()
	d.name = "Confirm"
	d.title = "ARE YOU SURE?"
	sfx("confirm_box")
	d.box = Rect2(140, 116, 360, 132)
	d.add_child(GoldDialog.label(text, Rect2(160, 134, 320, 58), 14))
	var no := GoldDialog.gold_button("NO", Rect2(196, 202, 110, 30))
	var yes := GoldDialog.gold_button("YES", Rect2(334, 202, 110, 30))
	d.add_child(no)
	d.add_child(yes)
	no.focus_neighbor_right = no.get_path_to(yes)
	yes.focus_neighbor_left = yes.get_path_to(no)
	for btn in [no, yes]:
		(btn as Button).focus_neighbor_top = NodePath(".")
		(btn as Button).focus_neighbor_bottom = NodePath(".")
	var close_no := func():
		d.queue_free()
		if back_focus != null and is_instance_valid(back_focus):
			back_focus.grab_focus()
	no.pressed.connect(close_no)
	d.on_cancel = close_no
	yes.pressed.connect(func(): d.queue_free(); on_yes.call())
	add_child(d)
	no.grab_focus()


# ================================================================== Story Mode

## Name entry + the opening cutscene. Ends by calling begin_story(name).
func show_story_intro() -> void:
	music("menu" if has_music("menu") else "title")
	ambience_stop()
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
	# the overworld picks its own music and background sounds (town, night, rain, rooms): see Atmosphere
	battle_context = ""
	var o: Control = OVERWORLD_SCRIPT.new()
	o.set("main", self)
	_set_screen(o, true)


## A Blot battle from the town map. The story team fights at its own levels with the story bag.
func start_story_battle(encounter_id: String, enemy_level: int, blot_id: String) -> void:
	music("boss" if encounter_id == "boss" and has_music("boss") else "battle")
	ambience_stop()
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
	b.set("background", story_background())
	_set_screen(b, true)


## A wild Humanmon from the grass (see OverworldScreen and data/story/wild_humanmons.json).
## Same as a Blot battle, plus the Infinity Stones so it can be caught. `key` is its id on the map.
func start_wild_battle(wild_id: String, level: int, key: String) -> void:
	music("battle")
	ambience_stop()
	var story: Dictionary = progress["story"]
	var party: Array = story.get("party", [])
	var o := Progression.battle_options(story, party)
	o["bag"] = (story.get("bag", {}) as Dictionary).duplicate()
	o["enemy_level"] = level
	o["hp"] = (story.get("hp", {}) as Dictionary).duplicate()
	o["wild"] = wild_id
	o["stones"] = Story.stones(story)
	o["seed"] = wild_seed if wild_seed != 0 else randi()
	battle_context = "story"
	_story_blot = key
	var b: Control = BATTLE_SCENE.instantiate()
	b.set("main", self)
	b.set("party_ids", party.duplicate())
	b.set("encounter_id", "wild")
	b.set("options", o)
	b.set("story", true)
	b.set("background", story_background())
	_set_screen(b, true)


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
	if state != null and state.wild != "":
		_wild_done(story, state, fled)
	elif state != null and not fled and state.result != "":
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


## After a wild battle: caught -> joins the team; knocked out -> gone from the grass; ran -> it stays.
func _wild_done(story: Dictionary, state: BattleState, fled: bool) -> void:
	var wild_list: Array = story_session.get_or_add("wild", [])
	var enemy := state.fighter(1)
	if state.result == "caught":
		Story.add_caught(story, enemy.def.id, enemy.level, enemy.hp)
		(story_session["pending"] as Array).append("%s is now in your gauntlet! Press Esc and pick GAUNTLET to see your team." % enemy.def.name)
		if not Story.has(story, "first_catch"):
			Story.set_flag(story, "first_catch")
	if state.result in ["caught", "victory"]:
		story_session["wild"] = wild_list.filter(func(w): return str(w.get("key", "")) != _story_blot)
	elif state.result == "defeat":
		story_session["wild"] = wild_list.filter(func(w): return str(w.get("key", "")) != _story_blot)
		story["map"] = Story.TOWN
		story["pos"] = Story.HOME.duplicate()
		story["facing"] = "down"
		story.erase("hp")
		(story_session["pending"] as Array).append_array(StoryText.load_file().section("events").get("defeat", []))


func _music_text() -> String:
	return "Music: %s" % ("ON" if bool(settings.get("music", true)) else "OFF")


func _sound_text() -> String:
	return "Sound: %s" % ("ON" if bool(settings["sound"]) else "OFF")


func _motion_text() -> String:
	return "Reduced motion: %s" % ("ON" if bool(settings["reduced_motion"]) else "OFF")


func show_help() -> void:
	if _help != null and is_instance_valid(_help):
		_help.queue_free()
	var d := GoldDialog.new()
	d.name = "Help"
	d.title = "CONTROLS & HOW A ROUND WORKS"
	d.box = Rect2(36, 22, 568, 318)
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.position = Vector2(58, 46)
	r.size = Vector2(524, 240)
	r.scroll_active = true
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	r.add_theme_font_override("normal_font", GauntletUI.font())
	r.add_theme_font_override("bold_font", GauntletUI.font())
	r.add_theme_font_size_override("normal_font_size", 13)
	r.add_theme_font_size_override("bold_font_size", 15)
	r.add_theme_color_override("default_color", GauntletUI.TEXT)
	r.add_theme_constant_override("line_separation", 2)
	r.text = HELP_TEXT.replace("[b]", "[b][color=#f8e09a]").replace("[/b]", "[/color][/b]")
	_help_rich = r
	d.add_child(r)
	var close := GoldDialog.gold_button("Close (Esc)", Rect2(250, 298, 140, 28))
	close.pressed.connect(close_help)
	d.add_child(close)
	_help = d
	add_child(d)
	close.grab_focus()


func close_help() -> void:
	if _help != null and is_instance_valid(_help):
		_help.queue_free()
	_help = null
	if _last_focus != null and is_instance_valid(_last_focus):
		_last_focus.grab_focus()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11:
		settings["fullscreen"] = not bool(settings.get("fullscreen", false))
		apply_settings()
		save_now()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel") and not event.is_echo() and not (_options_box != null and is_instance_valid(_options_box)):
		sfx("menu_back")
	if _help != null and is_instance_valid(_help) and UIKit.scroll_rich(_help_rich, event):
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _help != null and is_instance_valid(_help) and event.is_action_pressed("ui_cancel"):
		close_help()
		get_viewport().set_input_as_handled()


func show_arena() -> void:
	music("menu" if has_music("menu") else "title")
	ambience_stop()
	var a: Control = ARENA_SCENE.instantiate()
	a.set("main", self)
	_set_screen(a, true)


func start_battle(party: Array, encounter_id: String) -> void:
	music("boss" if encounter_id == "boss" and has_music("boss") else "battle")
	arena_choice["party"] = party.duplicate()
	arena_choice["encounter"] = encounter_id
	var b: Control = BATTLE_SCENE.instantiate()
	b.set("main", self)
	b.set("party_ids", party.duplicate())
	b.set("encounter_id", encounter_id)
	b.set("options", battle_options(party))
	b.set("background", ARENA_BACKGROUNDS.get(encounter_id, ""))
	_set_screen(b, true)


## Astra's battle backgrounds (assets/battle/backgrounds/<name>_background.png): one per arena fight.
const ARENA_BACKGROUNDS := {"first_fight": "hopewell", "blot_pair": "meadow", "blot_trio": "lab", "big_blot": "town_night", "boss": "ink_void"}


## Story battles happen in the meadow: the sunrise meadow by day, the moonlit one at night.
func story_background() -> String:
	var story: Dictionary = progress.get("story", {})
	return "meadow_night" if WorldTime.night_amount(WorldTime.now(story, settings)) > 0.5 else "meadow"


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
