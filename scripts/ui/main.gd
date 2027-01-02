extends Control
## Boot scene + screen router. Owns the loaded content and session settings.
## Screens: launch (built here), arena (scenes/arena), battle (scenes/battle).

const ARENA_SCENE := preload("res://scenes/arena/arena.tscn")
const BATTLE_SCENE := preload("res://scenes/battle/battle.tscn")
const OVERWORLD_SCRIPT := preload("res://scripts/overworld/overworld_screen.gd")
const INTRO_SCRIPT := preload("res://scripts/story/story_intro.gd")
const ROUTE1_SPAR_MAP := "route1_fork"
const ROUTE1_SPAR_ACTOR := "route1_goku"
const ROUTE1_SPAR_FLAG := "route1_spar_complete"
const SPAR_FX := "res://assets/route1/goku/vfx_%s.png"

var content: ContentDB
## Player settings (saved). Volumes are 0-100. text_speed: "slow", "normal", "fast" or "instant".
## clock: "game" (a day lasts 24 minutes), "pc" (your computer's clock) or "day" (always daytime).
var settings := {"reduced_motion": false, "sound": true, "music": true, "music_vol": 80, "sfx_vol": 80,
	"ambience_vol": 70, "text_speed": "normal", "clock": "game", "weather": true, "hud": true, "minimap": true, "partner": false, "partner_v2": true, "fullscreen": false,
	"battle_theme": "classic", "title_theme": "classic", "battle_speed": SaveGame.DEFAULT_BATTLE_SPEED, "run_style": "toggle", "low_effects": false,
	"graphics": "quality", "sfx_style": "cute"}
## Levels, XP, unlocked things (see Progression). Loaded from and saved to `save_path`.
var progress: Dictionary = {}
var save_path := SaveGame.DEFAULT_PATH
var save_warning := ""
var _save_error_panel: PanelContainer
var _save_error_timer: Timer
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
	"xp_full", "crit_flash", "comet_device_answer",
	"route1_gentle_heal", "route1_departure_gust", "route1_stone_deflect",
	# battle status feedback (owner pack)
	"miss", "stun",
	# the Pagoda Trial's sounds (the owner's Gemini sound pack 10; levels in data/audio/sfx_levels.json)
	"pagoda_gong", "stairs_wood", "rope_drop", "tea_pour", "lantern_light"]
## Songs with an intro that plays once: after the end they loop back to this many seconds in, not to the start.
const MUSIC_LOOP_START := {"rift_warden_battle": 5.53, "valgrim_battle": 4.51, "skystep_haven": 10.44,
	# Chapter 3 (tools/make_ch3_flow_music.py): each plays its opening once, then loops from here
	"clockspire": 4.5, "clockspire_awake": 0.75, "north_rail": 2.25,
	"grand_library": 1.55, "stopped_tower": 1.7, "clock_warden_battle": 3.5, "clockspire_battle": 1.1,
	"clockspire_old_quarter": 2.2, "clockspire_wild_battle": 1.55}
## Cues that play once and stop instead of looping, and where in the file they start. The ropeway ride is 9 s, so
## its 28 s cue starts at 16 s: the soaring part plays over the clouds and it settles just as the car docks.
const MUSIC_ONE_SHOT := {"ropeway_ride": 16.0}
## Chapter 2 sounds the owner makes (prompts in the Chapter 2 Gemini prompts doc): assets/sfx/chapter2/<name>.wav,
## played as "ch2_<name>". Each is optional: until its file is in, nothing plays.
const SFX_CHAPTER2 := ["ch2_ropeway_start", "ch2_ropeway_tower", "ch2_ropeway_dock", "ch2_wind_bell"]
## Chapter 3 sounds the owner makes (prompts in the Chapter 3 Gemini prompts doc): assets/sfx/chapter3/<name>.wav,
## played as "ch3_<name>". Optional like Chapter 2's: until a file is in, nothing plays.
const SFX_CHAPTER3 := ["ch3_step_blink", "ch3_cart_roll", "ch3_clock_restart"]
## Chapter 5, 6 and 7 sounds (assets/sfx/chapter5/<name>.wav, played as "ch5_<name>"; assets/sfx/chapter6/ as "ch6_",
## assets/sfx/chapter7/ as "ch7_").
## Optional like Chapter 3's: until a file is in, nothing plays.
const SFX_CHAPTER5 := ["ch5_magnet", "ch5_smash", "ch5_crane", "ch5_plate", "ch6_echo", "ch6_page", "story_card", "story_boss",
	"ch7_tear", "ch7_rewrite", "ch7_fade"]
## Game-feel sounds made by tools/make_sfx_feel.py.
const SFX_FEEL := ["catch_sting", "heavy_hit", "shelf_roll", "time_rewind"]   # time_rewind: REWIND (ElevenLabs, tools/import_rewind_sfx.py)
## Valgrim's storm (assets/sfx/storm/, made by tools/make_storm_sfx.py).
const SFX_STORM := ["storm_thunder", "storm_rumble", "storm_charge", "storm_crack", "storm_zap", "storm_whoosh",
	"storm_impact", "storm_howl"]
## SPECIAL MOVES (assets/sfx/special/: tools/make_special_sfx.py, then ElevenLabs takes via tools/import_special_sfx.py).
const SFX_SPECIAL := ["sp_title", "sp_charge_short", "sp_charge_long", "sp_beam", "sp_whoosh", "sp_zip", "sp_hit1", "sp_hit2",
	"sp_hit3", "sp_boom", "sp_rumble", "sp_fall", "sp_slice", "sp_freeze", "sp_shatter", "sp_domain_open", "sp_domain_close",
	"sp_erupt", "sp_spin", "sp_cyclone", "sp_giant", "sp_swing", "sp_comet", "sp_launch", "sp_rattle", "sp_fire", "sp_ice",
	"sp_zap", "sp_magic", "sp_wind", "sp_water"]
## The owner's GBA-style sound pack (assets/sfx/gba/, from gba_rpg_sfx_pack_38.zip). A game sound listed here
## plays the pack's file instead of the built-in one; anything missing falls back to assets/sfx/<name>.wav.
const SFX_PACK_DIR := "res://assets/sfx/gba/%s.wav"
const SFX_PACK := {
	"menu_move": "ui/ui_cursor", "menu_select": "ui/ui_confirm", "menu_back": "ui/ui_cancel", "error": "ui/ui_error",
	"menu_open": "ui/ui_menu_open", "menu_close": "ui/ui_menu_close", "bag_open": "ui/ui_bag_open",
	"text_blip": "ui/ui_dialogue_blip", "save": "ui/ui_save_game",
	"step_path_1": "overworld/ow_step_stone", "step_path_2": "overworld/ow_step_stone",
	"step_wood_1": "overworld/ow_step_stone", "step_wood_2": "overworld/ow_step_stone",
	"step_sand_1": "overworld/ow_step_grass", "step_sand_2": "overworld/ow_step_grass",
	"bump": "overworld/ow_wall_bump", "door": "overworld/ow_door_open", "alert": "overworld/ow_alert_exclaim",
	"item_get": "overworld/ow_item_pickup", "heal": "overworld/ow_heal_station", "coin": "overworld/ow_shop_coin",
	"ledge": "overworld/ow_ledge_hop",
	"encounter": "battle/btl_encounter", "send_out": "battle/btl_deploy", "hp_drain": "battle/btl_hp_drain",
	"low_hp": "battle/btl_low_hp", "exp_fill": "battle/btl_exp_fill", "level_up": "battle/btl_level_up",
	"victory": "battle/btl_victory", "defeat": "battle/btl_defeat", "run_away": "battle/btl_flee",
	"charge": "battle/btl_stat_up",
	"hit_weak": "combat/cmb_hit_light", "hit": "combat/cmb_hit_heavy", "hit_super": "combat/cmb_hit_crit",
	"dodge": "combat/cmb_miss", "miss": "combat/cmb_miss", "stun": "overworld/ow_alert_exclaim", "guard": "combat/cmb_block", "faint": "combat/cmb_ko",
	"laser": "combat/hero_repulsor_blast", "beam_charge": "combat/hero_repulsor_charge",
	"web_shot": "combat/hero_web_shot", "widows_bite": "combat/hero_widow_bite",
}
## Cute sound effects (ElevenLabs Sound Effects v3, made by tools/make_cute_sfx.py): with OPTIONS > SOUND > Sound style
## on "cute" (the default) these names play assets/sfx/cute/<name>.wav; "classic" keeps the GBA pack above.
## Their levels are the "cute/<name>" entries that tools/level_sfx.py writes.
const SFX_CUTE_DIR := "res://assets/sfx/cute/%s.wav"
var _sfx_classic := {}   # name -> the Classic file, so the style can switch back without a restart
var _sfx_style_now := ""
## Quieter sounds that play very often.
const SFX_DB := {"text_blip": -12.0, "step_grass_1": -10.0, "step_grass_2": -10.0, "step_path_1": -10.0,
	"step_path_2": -10.0, "step_wood_1": -10.0, "step_wood_2": -10.0, "step_sand_1": -10.0, "step_sand_2": -10.0,
	"comet_device_answer": -7.0, "menu_move": -12.0, "menu_select": -7.0, "menu_back": -8.0, "xp_tick": -8.0, "slider_tick": -6.0}
## Music at full volume, in dB. The music slider is even in decibels below that (MUSIC_RANGE_DB from 100 down to 1, then
## silence at 0), so every step sounds like the same change and low settings are really quiet. It used to be a plain
## linear gain from -7 dB, where 10 of 100 was still only 20 dB down ("too loud even at 10", owner, Dec 20 2026).
const MUSIC_DB := -9.0
const MUSIC_LEVELS := "res://data/audio/music_levels.json"

## Songs and jingles play through Godot's own mixer in the browser too ("stream"), like on desktop. The web's
## default ("sample") hands each whole song to the browser up front: fine for short sounds, but the long .ogg/.mp3
## songs (most of Chapters 2 and 3, every battle once index.music.pck is in) stayed silent there (owner, Dec 21 2026:
## "while battling theres no music"). Desktop builds only have stream playback, so nothing changes there.
## In the browser (no threads) Godot mixes those streams between frames into a buffer that the browser plays from, so
## a frame that takes longer than the buffer (a battle starting, a big picture loading, a downloaded file being added)
## left gaps and crackles in the music while the sound effects (browser samples) played on (owner, Dec 23 2026: "with
## goku i was fighting there was music or smth"). project.godot's audio/driver/output_latency.web is 300 ms (was
## 100): the buffer is about 0.35 s, so the music rides over those frames. Sound effects don't go through it.
const MUSIC_PLAYBACK := AudioServer.PLAYBACK_TYPE_STREAM
const MUSIC_RANGE_DB := 42.0
## Per-sound volume changes from tools/level_sfx.py (data/audio/sfx_levels.json). They replace SFX_DB
## for the sounds they list, so every effect sits at the same loudness for its kind.
const SFX_LEVELS_PATH := "res://data/audio/sfx_levels.json"
var sfx_levels: Dictionary = {}
## Background loops recorded quietly get a lift so they can be heard under the music (dB).
const AMBIENCE_GAIN := {"birds_day": 10.0, "crickets_night": 9.0, "wind": 6.0, "rain_light": 4.0, "cave_drips": 0.0}
## Background sound loops from assets/ambience/ (rain, birds, crickets, sea...). Each "slot" plays one loop.
var _amb: Dictionary = {}       # slot -> AudioStreamPlayer
var _amb_now: Dictionary = {}   # slot -> track name
var _amb_tweens: Dictionary = {} # slot -> current gain tween
var _amb_targets: Dictionary = {} # slot -> target gain while playing
var ambience_hushed := false     # Goku's "the wind just stopped": background loops stay silent until cleared
var _music_tween: Tween
var _fade_in_next := false   # the next song fades in (a stand-in handing over to the full song)
var _music_levels: Dictionary = {}   # data/audio/music_levels.json, read once
var _duck_tween: Tween
var _sfx: Dictionary = {}
var _last_step_player: AudioStreamPlayer
## Music loops: assets/music/<name>.wav, made by tools/make_music.py. `music_now` = what's playing ("" = silence).
var music_now := ""
var online_next: Dictionary = {}   # a friend battle to ask for once the map is free: {kind "battle"/"rematch", peer}
var _music: AudioStreamPlayer
## The battle songs this fight would like, best first (see battle_music()). The browser build can start a battle
## before the owner's songs have downloaded; music_pack_arrived() then picks again from this list.
var _battle_music_wants: Array = []
## Every sound the game asked for, in order (the UI smoke test reads this).
var sfx_log: Array[String] = []
var muted_for_skip := false   # a seen cutscene is being skipped: no sounds while it races through
## Remembered arena choices so "Back to Arena" keeps the setup.
var training_choice := {"fighter": "iron_man", "roster_page": 0}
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
var _story_route_trial: Dictionary = {}
## Only true while the already-saved spar recovery scene is being shown.
var route1_spar_departing := false
var _route1_spar_result := ""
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
var _toast_overlay := preload("res://scripts/ui/ui_toast.gd").new()
var _story_slots_panel: SaveSlotsScreen
## The Custom Hero picked in the creator, waiting for the new story to begin ({} = the usual hero).
var pending_avatar: Dictionary = {}
var _last_focus: Control
var _help_rich: RichTextLabel
var _bg: ColorRect   # the plain background behind every screen


func _ready() -> void:
	_save_from_command_line()
	theme = UIKit.make_theme()
	_setup_sfx()
	get_tree().node_added.connect(_on_node_added)
	_music = AudioStreamPlayer.new()
	_music.volume_db = MUSIC_DB
	_music.playback_type = MUSIC_PLAYBACK
	add_child(_music)
	var bg := ColorRect.new()
	bg.color = UIKit.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_bg = bg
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
	var loaded := SaveGame.load_file(save_path, content, StorySlots.valid_profile_payload.bind(content))
	progress = loaded["progress"]
	save_warning = str(loaded["warning"])
	if typeof(progress.get("settings")) == TYPE_DICTIONARY:
		for k in progress["settings"]:
			if settings.has(k):
				settings[k] = progress["settings"][k]
		# The partner used to follow you by default; it is off by default now (owner, 2026-12-17).
		# A save from before that change gets it switched off once; after that your own choice is kept.
		if not bool(progress["settings"].get("partner_v2", false)):
			settings["partner"] = false
			settings["partner_v2"] = true
		# Saves from before the Graphics setting: "Low effects" on becomes Balanced (same look as before).
		if not progress["settings"].has("graphics"):
			settings["graphics"] = "balanced" if bool(settings.get("low_effects", false)) else "quality"
	apply_settings()
	if OS.has_feature("web"):
		settings["fullscreen"] = false  # a browser page always opens in a window; the page's button or the setting goes full screen
	else:
		apply_window_mode()
	add_child(_toast_overlay)
	OnlineClient.shared().prewake()   # the free online server takes a minute to wake: start it now, in the background
	# Browser build: a saved story on a later map gets that map's pictures (index.world.pck) fetched before the songs
	var loader := get_node_or_null("/root/WebMusicLoader")
	if loader != null and loader.has_method("prefer"):
		loader.call("prefer", _web_map_pending())
	show_launch()


func toast(message: String) -> void:
	_toast_overlay.show_message(message, bool(settings.get("reduced_motion", false)))


func item_toast(id: String, amount: int) -> void:
	var item: ItemDef = content.items.get(id)
	if item != null and amount > 0:
		toast("Got %s" % item.name if amount == 1 else "Got %s ×%d" % [item.name, amount])


func _process(delta: float) -> void:
	_music_loop_check()
	# The map and battle screens paint the whole screen themselves: skip the plain background under them
	# (one less full-screen layer to blend each frame; nothing on screen changes).
	if _bg != null:
		var c: CanvasItem = current if is_instance_valid(current) else null
		_bg.visible = not (c != null and c.is_inside_tree() and c.visible and c.modulate.a >= 1.0 and c.self_modulate.a >= 1.0
				and (c is OverworldScreen or c.has_method("_do_action")))
	if _options_box != null:
		return
	var on_field := current is OverworldScreen and (current as OverworldScreen).menu == null
	if on_field or battle_context == "story":
		var active: Dictionary = progress.get("story", {})
		if not active.is_empty():
			active["play_seconds"] = minf(float(active.get("play_seconds", 0.0)) + delta, Story.MAX_PLAY_SECONDS)


## Writes levels, unlocks and settings. An empty result means the save succeeded.
## "--save-file=friend" after "--" on the command line plays from user://friend.json instead of the usual save,
## so two game windows on one PC (Play-Online-Test.bat) never write over each other's progress.
func _save_from_command_line() -> void:
	if save_path != SaveGame.DEFAULT_PATH:
		return   # a test chose its own file
	for arg in OS.get_cmdline_user_args():
		if str(arg).begins_with("--save-file="):
			var n := str(arg).trim_prefix("--save-file=").validate_filename().replace(".", "_").left(32)
			if n != "":
				save_path = "user://%s.json" % n


## OPTIONS > GAME > Back up save: the whole save (your story, levels and settings) as one file. In the browser it
## downloads; on a PC it goes to Documents. Returns the line the toast shows. (Playtest review, Dec 21 2026.)
func export_save() -> String:
	save_now()
	var text := FileAccess.get_file_as_string(save_path)
	if text.strip_edges() == "":
		return "There's no save to back up yet."
	var file_name := "humanmon_backup_%s.json" % Time.get_date_string_from_system()
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(text.to_utf8_buffer(), file_name, "application/json")
		return "Backup downloading: %s" % file_name
	var folder := OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	if folder == "" or DisplayServer.get_name() == "headless":
		folder = ProjectSettings.globalize_path("user://")
	var path := folder.path_join(file_name)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return "Couldn't write the backup file."
	f.store_string(text)
	f.close()
	return "Backup saved: %s" % path


## OPTIONS > GAME > Restore save: pick a backup file, check it, ask, then load it. The game you had becomes the
## previous save (.bak), so a wrong pick can still be undone by restoring that.
func import_save() -> void:
	var text := await _pick_backup_text()
	if text == "":
		return
	var check_path := "user://restore_check.json"
	var f := FileAccess.open(check_path, FileAccess.WRITE)
	if f == null:
		toast("Couldn't read that file.")
		return
	f.store_string(text)
	f.close()
	var loaded := SaveGame.load_file(check_path, content, StorySlots.valid_profile_payload.bind(content))
	for leftover in DirAccess.get_files_at("user://"):
		if leftover.begins_with("restore_check"):
			DirAccess.remove_absolute("user://" + leftover)
	if str(loaded["warning"]) != "":
		sfx("error")
		toast("That file isn't a HUMANMON save.")
		return
	var story: Dictionary = (loaded["progress"] as Dictionary).get("story", {})
	var who := "%s's story" % str(story.get("name", "")) if not story.is_empty() else "this backup"
	var apply := func() -> void:
		var err := SaveGame.save_file(save_path, loaded["progress"], StorySlots.valid_profile_payload.bind(content))
		if err != "":
			toast("Couldn't load the backup: %s" % err)
			return
		if get_tree().current_scene == self:
			get_tree().reload_current_scene()   # starts again from the title with the restored save
		else:
			progress = loaded["progress"]
			show_launch()
	_confirm("Load %s? Your current game becomes the previous save." % who, apply, get_viewport().gui_get_focus_owner())


## The text of the backup file the player picks: the browser's file picker on the web, the system one on a PC.
## Returns "" if they cancel.
func _pick_backup_text() -> String:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("""(function(){window.__hmRestore=null;const i=document.createElement('input');
			i.type='file';i.accept='.json,application/json';
			i.addEventListener('cancel',()=>{window.__hmRestore='';});
			i.addEventListener('change',()=>{const f=i.files&&i.files[0];if(!f){window.__hmRestore='';return;}
			f.text().then(t=>{window.__hmRestore=t;},()=>{window.__hmRestore='';});});
			i.click();})()""", true)
		var until := Time.get_ticks_msec() + 180000
		while Time.get_ticks_msec() < until:
			await get_tree().process_frame
			var got: Variant = JavaScriptBridge.eval("window.__hmRestore", true)
			if got != null:
				JavaScriptBridge.eval("window.__hmRestore=null", true)
				return str(got)
		return ""
	var dialog := FileDialog.new()
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.filters = PackedStringArray(["*.json ; HUMANMON backup"])
	dialog.use_native_dialog = true
	dialog.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	add_child(dialog)
	var picked := [""]
	dialog.file_selected.connect(func(p: String): picked[0] = p)
	dialog.popup_centered_ratio(0.7)
	while is_instance_valid(dialog) and dialog.visible:
		await get_tree().process_frame
	if is_instance_valid(dialog):
		dialog.queue_free()
	return FileAccess.get_file_as_string(picked[0]) if picked[0] != "" else ""


func save_now() -> String:
	progress["settings"] = settings.duplicate()
	var err := SaveGame.save_file(save_path, progress, StorySlots.valid_profile_payload.bind(content))
	if err != "":
		push_warning(err)
		_show_save_error()
	elif _save_error_panel != null:
		_save_error_panel.hide()
	return err


## Automatic saves also make failures visible without stealing input or showing false success.
func _show_save_error() -> void:
	if _save_error_panel == null:
		_save_error_panel = PanelContainer.new()
		_save_error_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_save_error_panel)
		_save_error_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		_save_error_panel.offset_left = -172
		_save_error_panel.offset_right = 172
		_save_error_panel.offset_top = 12
		_save_error_panel.offset_bottom = 40
		var label := Label.new()
		label.text = "Couldn't save progress. Try again."
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_save_error_panel.add_child(label)
		_save_error_timer = Timer.new()
		_save_error_timer.one_shot = true
		_save_error_timer.timeout.connect(_save_error_panel.hide)
		add_child(_save_error_timer)
	_save_error_panel.show()
	_save_error_timer.start(5.0)


## After a win: every Humanmon in the team gets the XP. Returns the messages to show.
func award_xp(state: BattleState, party: Array) -> Array[String]:
	var msgs: Array[String] = []
	for e: Dictionary in award_xp_events(state, party):
		if str(e.get("text", "")) != "":
			msgs.append(str(e["text"]))
	return msgs


## The same award as events (Progression.give_xp_events), so the battle screen can stage level-ups and new moves.
func award_xp_events(state: BattleState, party: Array) -> Array[Dictionary]:
	if state.training or BattleEngine.is_route1_spar(state):
		return []
	var story_battle := battle_context == "story" and progress.has("story")
	var target: Dictionary = progress["story"] if story_battle else progress
	var events := Progression.give_xp_events(target, content, party, Progression.xp_for_win(state), Progression.fought_ids(state))
	# Persist Story XP with the rest of the battle results on Continue.
	if not story_battle:
		save_now()
	return events


## The save a battle's XP went to: the story's own (Story Mode) or the Arena's.
func _xp_target() -> Dictionary:
	return progress["story"] if battle_context == "story" and progress.has("story") else progress


## The four moves hero `id` knows in the save the last battle used (the forget-a-move prompt shows them).
func moveset_of(id: String) -> Array:
	return Progression.moveset_of(_xp_target(), content, id)


## Pokemon's "forget a move" after a level-up: hero `id` learns `mid` in place of `forget`. "" when done, or why not.
## The forgotten move's spent uses are dropped, so it comes back full if it's ever learned again.
func teach_move(id: String, mid: String, forget := "") -> String:
	var target := _xp_target()
	var err := Progression.teach_move(target, content, id, mid, forget)
	if err == "" and forget != "" and target != progress:
		Story.forget_pp(target, id, forget)
	if err == "" and target == progress:
		save_now()   # Story saves with the rest of the battle results on Continue
	return err


## Resets levels and XP to a fresh save (keeps settings).
func reset_progress() -> void:
	var story: Variant = progress.get("story")
	progress = Progression.new_progress(content)
	if story != null:
		progress["story"] = story   # the arena reset never touches Story Mode
	save_now()


func _setup_sfx() -> void:
	if FileAccess.file_exists(SFX_LEVELS_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SFX_LEVELS_PATH))
		if parsed is Dictionary and (parsed as Dictionary).get("levels") is Dictionary:
			sfx_levels = (parsed as Dictionary)["levels"]
	var names: Array = SFX_NAMES + SFX_OPTIONAL + ["route_pickup", "route_trainer_notice", "sable_charge_warning",
		"shinobi_cast", "shinobi_wind", "shinobi_wind_hit", "shinobi_impact"] + SFX_CHAPTER2 + SFX_CHAPTER3 + SFX_CHAPTER5 + SFX_FEEL + SFX_STORM + SFX_SPECIAL
	for k in SFX_PACK:
		if not k in names:
			names.append(k)
	for n in names:
		var path := "res://assets/sfx/%s.wav" % n
		if str(n).begins_with("shinobi_"):
			path = "res://assets/sfx/shinobi/%s.wav" % n
		if str(n).begins_with("ch2_"):
			path = "res://assets/sfx/chapter2/%s.wav" % str(n).trim_prefix("ch2_")
		if str(n).begins_with("storm_"):
			path = "res://assets/sfx/storm/%s.wav" % n
		if str(n).begins_with("sp_"):
			path = "res://assets/sfx/special/%s.wav" % n
		if str(n).begins_with("ch3_"):
			path = "res://assets/sfx/chapter3/%s.wav" % str(n).trim_prefix("ch3_")
		if str(n).begins_with("ch5_"):
			path = "res://assets/sfx/chapter5/%s.wav" % str(n).trim_prefix("ch5_")
		if str(n).begins_with("ch6_"):
			path = "res://assets/sfx/chapter6/%s.wav" % str(n).trim_prefix("ch6_")
		if str(n).begins_with("ch7_"):   # Chapter 7: the Tear, the Unwritten rewriting itself, the Blank's fade
			path = "res://assets/sfx/chapter7/%s.wav" % str(n).trim_prefix("ch7_")
		if str(n).begins_with("story_"):   # chapter cards and boss entrances (assets/sfx/story/)
			path = "res://assets/sfx/story/%s.wav" % str(n).trim_prefix("story_")
		if n == "sable_charge_warning":
			path = "res://assets/sfx/route1/sable_charge_warning.wav"
		if SFX_PACK.has(n) and ResourceLoader.exists(SFX_PACK_DIR % SFX_PACK[n]):
			path = SFX_PACK_DIR % SFX_PACK[n]
		path = owner_audio("sfx", str(n), path)
		_sfx_classic[n] = path
		var chosen := sfx_path(str(n))
		if not ResourceLoader.exists(chosen):
			if n in SFX_NAMES:
				push_warning("missing sound " + path)
			continue
		var p := AudioStreamPlayer.new()
		p.stream = load(chosen)
		add_child(p)
		_sfx[n] = p
	_sfx_style_now = sfx_style()
	# Menu sounds for every screen: a blip when the arrow keys move the focus, a chirp when a button is pressed.
	get_viewport().gui_focus_changed.connect(func(_c: Control):
		for a in ["ui_up", "ui_down", "ui_left", "ui_right"]:
			if Input.is_action_pressed(a):
				sfx("menu_move")
				return)
	get_tree().node_added.connect(func(n: Node):
		if n is BaseButton:
			var button := n as BaseButton
			var select_sound := sfx.bind("menu_select")
			if not button.pressed.is_connected(select_sound):
				button.pressed.connect(select_sound))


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
			(st as AudioStreamOggVorbis).loop_offset = float(MUSIC_LOOP_START.get(track, 0.0))
		elif st is AudioStreamMP3:
			(st as AudioStreamMP3).loop = looping
			(st as AudioStreamMP3).loop_offset = float(MUSIC_LOOP_START.get(track, 0.0))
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
		if not _stand_in_playing(track) or (_music_tween != null and _music_tween.is_valid()):
			return   # (a swap that is already fading in is left to finish)
	var swapping := track == music_now and _stand_in_playing(track)
	music_now = track
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_cancel_music_duck()
	if swapping:
		# the browser's stand-in tune hands over to the real song with a short crossfade, not a cut
		fade = maxf(fade, 1.0)
		_fade_in_next = true
	if fade > 0.0 and _music.playing:
		_music_tween = create_tween()
		_music_tween.tween_property(_music, "volume_db", -40.0, fade)
		_music_tween.tween_callback(_start_music.bind(track))
		return
	_start_music(track)


func _start_music(track: String) -> void:
	_music.stop()
	var fade_in := _fade_in_next
	_fade_in_next = false
	_music.volume_db = _music_db()
	if track == "" or track != music_now or not bool(settings.get("music", true)):
		return
	var st := music_stream(track, not MUSIC_ONE_SHOT.has(track))
	if st == null:
		push_warning("missing music " + track)
		return
	_music.stream = st
	_music.volume_db = _music_db()   # this song's own level (music_levels.json)
	_music.play(minf(float(MUSIC_ONE_SHOT.get(track, 0.0)), maxf(0.0, st.get_length() - 1.0)))
	if fade_in:
		# the full song taking over from its stand-in comes in softly instead of with a jump
		_music.volume_db = -40.0
		_music_tween = create_tween()
		_music_tween.tween_property(_music, "volume_db", _music_db(), 1.5)
	if OS.has_feature("web"):
		print("music: %s (%s)" % [track, st.resource_path.get_file()])   # in the browser console, to check a playtest


## The level of a music file from data/audio/music_levels.json (tools/measure_music_levels.py): "gain_db" brings
## every song to about the same loudness, "loop_end" is where a song's silent tail starts. {} if it isn't listed.
func music_level(stream: AudioStream) -> Dictionary:
	if stream == null or stream.resource_path == "":
		return {}
	if _music_levels.is_empty():
		var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(MUSIC_LEVELS)) if FileAccess.file_exists(MUSIC_LEVELS) else null
		_music_levels = (doc as Dictionary).get("files", {}) if doc is Dictionary else {"": {}}
	var got: Variant = _music_levels.get(stream.resource_path.get_file(), {})
	return got if got is Dictionary else {}


## Songs that end in a silent tail go back to their loop start just before it, so the loop has no gap.
func _music_loop_check() -> void:
	if not _music.playing or _music.stream == null:
		return
	var end := float(music_level(_music.stream).get("loop_end", 0.0))
	if end > 0.0 and _music.get_playback_position() >= end:
		_music.seek(float(MUSIC_LOOP_START.get(music_now, 0.0)))


## True while the built-in .wav of `track` plays although the owner's .ogg/.mp3 of it is now in (the browser build
## gets most songs a little after the start): music() then swaps it for the real song.
func _stand_in_playing(track: String) -> bool:
	if track == "" or not _music.playing or not (_music.stream is AudioStreamWAV):
		return false
	return ResourceLoader.exists("res://assets/music/%s.ogg" % track) or ResourceLoader.exists("res://assets/music/%s.mp3" % track)


## Starts the first song in `wants` whose file is in ("" entries are skipped), e.g. a boss's own song, then the
## shared one. If none is in yet (the browser build is still downloading the songs), the last one is asked for,
## and music_pack_arrived() picks again from the list once the songs arrive.
func battle_music(wants: Array, fade := 0.0) -> void:
	_battle_music_wants = []
	for t in wants:
		if str(t) != "" and not _battle_music_wants.has(str(t)):
			_battle_music_wants.append(str(t))
	for t in _battle_music_wants:
		if has_music(t):
			music(t, fade)
			return
	music(str(_battle_music_wants.back()) if not _battle_music_wants.is_empty() else "", fade)


## Browser build only: scripts/web/web_music_loader.gd calls this once the owner's songs have downloaded. A fight
## that started before they arrived switches to its own song now (nothing else asks for battle music until it ends).
## On the map, Atmosphere asks for its song twice a second, so music() swaps a stand-in .wav there by itself.
func music_pack_arrived() -> void:
	if music_now == "":
		return
	var want := music_now
	if not _battle_music_wants.is_empty() and battle_context != "":
		for t in _battle_music_wants:
			if has_music(str(t)):
				want = str(t)
				break
	if want != music_now or not _music.playing or _music.stream is AudioStreamWAV:
		var from_stand_in := _music.playing and _music.stream is AudioStreamWAV
		music_now = ""   # so music() starts it again even when the name is the same
		_fade_in_next = from_stand_in   # a crossfade from the stand-in, not a cut
		music(want, 1.0 if from_stand_in else 0.4)


func _music_db() -> float:
	var vol := int(settings.get("music_vol", 80))
	return music_vol_db(vol) + (float(music_level(_music.stream).get("gain_db", 0.0)) if vol > 0 else 0.0)


## The music's loudness for a slider value (0-100): 100 = MUSIC_DB, each point MUSIC_RANGE_DB / 100 quieter, 0 = silent.
## For example 80 = -17.4 dB, 50 = -30 dB, 10 = -46.8 dB.
static func music_vol_db(vol: int) -> float:
	if vol <= 0:
		return -80.0
	return MUSIC_DB + vol_slider_db(vol)


## The gain of a sound slider ("sfx_vol" also sets the voices, "ambience_vol" the world sounds), on the same even
## decibel scale as the music (owner, Dec 20 2026: "have that scale for all those sounds aswell"): 100 = full,
## each point MUSIC_RANGE_DB / 100 quieter, 0 = silent. 80 = -8.4 dB, 50 = -21 dB, 10 = -37.8 dB.
func _vol_db(key: String) -> float:
	return vol_slider_db(int(settings.get(key, 80)))


static func vol_slider_db(vol: int) -> float:
	if vol <= 0:
		return -80.0
	return -MUSIC_RANGE_DB * (1.0 - clampf(float(vol), 0.0, 100.0) / 100.0)


## Sets volumes from `settings` (call after changing them). Full screen is apply_window_mode().
func apply_settings() -> void:
	apply_graphics()
	KeyBindings.apply(settings)   # the player's own keys (OPTIONS > CONTROLS > Change keys)
	if not bool(settings.get("music", true)):
		if _music_tween != null and _music_tween.is_valid():
			_music_tween.kill()
		_cancel_music_duck()
		_music.stop()
		for p in get_tree().get_nodes_in_group("music_jingle"):
			if p.get_parent() == self:
				p.stop()
				p.queue_free()
	elif not _music.playing and music_now != "":
		_start_music(music_now)
	if _music_tween == null or not _music_tween.is_valid():
		_cancel_music_duck()
		_music.volume_db = _music_db()
	var sound := bool(settings.get("sound", true))
	_apply_sfx_style()
	for n in _sfx:
		var p: AudioStreamPlayer = _sfx[n]
		p.volume_db = sfx_db(n) + _vol_db("sfx_vol")
		if not sound:
			p.stop()
	if not sound:
		ambience_stop()
		if _voice_player != null:
			_voice_player.stop()
		for p in get_tree().get_nodes_in_group("ambience_one_shot"):
			if p.get_parent() == self:
				p.stop()
				p.queue_free()
	else:
		for slot in _amb:
			var p: AudioStreamPlayer = _amb[slot]
			if not str(_amb_now.get(slot, "")).is_empty():
				_adjust_ambience_gain(slot, p, float(p.get_meta("base_db", 0.0)) + _vol_db("ambience_vol"))


## Options > Graphics. Quality draws everything at the screen's own sharpness. Balanced is the same with
## fewer moving effects (the old "Low effects"). Performance also draws the game at its pixel size (640x360)
## and scales that picture up, so the graphics card fills far fewer pixels: much faster on phones and
## high-resolution screens, but text looks blockier. Saved as settings["graphics"]; "low_effects" follows it.
func apply_graphics() -> void:
	if not is_inside_tree():
		return
	var win := get_window()
	var want := Window.CONTENT_SCALE_MODE_VIEWPORT if str(settings.get("graphics", "quality")) == "performance" \
			else Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	if win.content_scale_mode != want:
		win.content_scale_mode = want


## True when the game window is full screen right now. In the browser the player can also go full
## screen or leave it with the page's own button or Esc, so the real window is asked, not the setting.
func is_fullscreen() -> bool:
	if DisplayServer.get_name() == "headless":
		return bool(settings.get("fullscreen", false))
	var mode := DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


## Puts the window in or out of full screen to match settings["fullscreen"]. Only called when the
## player changes that setting (or presses F11), and once at start on desktop. apply_settings() used
## to do this on every settings change; in the browser that queued a full-screen request that fired
## on the player's next tap, so tapping anything in Settings jumped back to full screen (owner, 2026-12-18).
func apply_window_mode() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var fs := bool(settings.get("fullscreen", false))
	if fs != is_fullscreen():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fs else DisplayServer.WINDOW_MODE_WINDOWED)


## A background loop in a named slot ("bed" = rain/birds/crickets, "sea" = waves). "" fades the slot out.
## `db` is extra loudness for this place (e.g. -14 for rain heard from indoors).
func ambience(slot: String, track: String, db := 0.0, instant := false) -> void:
	if ambience_hushed and not track.is_empty():
		return
	var path := ambience_path(track)
	var on := bool(settings.get("sound", true))
	var stop := track.is_empty() or not on or not ResourceLoader.exists(path)
	if not _amb.has(slot):
		if stop:
			return
		var np := AudioStreamPlayer.new()
		add_child(np)
		_amb[slot] = np
	var p: AudioStreamPlayer = _amb[slot]
	var previous := str(_amb_now.get(slot, ""))
	if stop:
		if not p.playing or (previous.is_empty() and not instant and on):
			return
		_cancel_ambience_fade(slot)
		_amb_now[slot] = ""
		_amb_targets.erase(slot)
		if instant or not on:
			p.stop()
		else:
			var tw := create_tween()
			_amb_tweens[slot] = tw
			tw.tween_property(p, "volume_db", -50.0, 1.0)
			tw.tween_callback(p.stop)
		return
	db += float(AMBIENCE_GAIN.get(track, 0.0))
	var target := db + _vol_db("ambience_vol")
	p.set_meta("base_db", db)
	if previous == track and p.playing:
		_adjust_ambience_gain(slot, p, target)
		return
	_cancel_ambience_fade(slot)
	_amb_now[slot] = track
	_amb_targets[slot] = target
	var st: AudioStream = load(path)
	if st is AudioStreamWAV:
		var w := st as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)
	elif st is AudioStreamOggVorbis:
		(st as AudioStreamOggVorbis).loop = true
	elif st is AudioStreamMP3:
		(st as AudioStreamMP3).loop = true
	p.stop()
	p.stream = st
	p.volume_db = target if instant else -40.0
	p.play()
	if not instant:
		var tw := create_tween()
		_amb_tweens[slot] = tw
		tw.tween_property(p, "volume_db", target, 1.5)


func _cancel_ambience_fade(slot: String) -> void:
	var tw: Tween = _amb_tweens.get(slot)
	if tw != null and tw.is_valid():
		tw.kill()
	_amb_tweens.erase(slot)


func _adjust_ambience_gain(slot: String, p: AudioStreamPlayer, target: float) -> void:
	if is_equal_approx(float(_amb_targets.get(slot, INF)), target):
		return
	_cancel_ambience_fade(slot)
	_amb_targets[slot] = target
	if not is_equal_approx(p.volume_db, target):
		var tw := create_tween()
		_amb_tweens[slot] = tw
		tw.tween_property(p, "volume_db", target, 0.5)


## A short tune from assets/music/ (item_jingle, partner_jingle, save_jingle, level_jingle, move_jingle) played once over the
## music, which dips while it plays. Returns false if the file doesn't exist (callers then play a sound effect).
func jingle(track: String) -> bool:
	sfx_log.append("jingle:" + track)
	if not has_music(track):
		return false
	if not bool(settings.get("music", true)):
		return true
	var st := music_stream(track, false)
	var p := AudioStreamPlayer.new()
	p.playback_type = MUSIC_PLAYBACK
	p.stream = st
	var vol := int(settings.get("music_vol", 80))
	p.volume_db = music_vol_db(vol) + 3.0 + (float(music_level(st).get("gain_db", 0.0)) if vol > 0 else 0.0)
	add_child(p)
	p.add_to_group("music_jingle")
	p.play()
	if _music.playing and (_music_tween == null or not _music_tween.is_valid()):
		_cancel_music_duck()
		_duck_tween = create_tween()
		_duck_tween.tween_property(_music, "volume_db", _music_db() - 14.0, 0.15)
		_duck_tween.tween_interval(maxf(0.2, st.get_length() - 0.3))
		_duck_tween.tween_property(_music, "volume_db", _music_db(), 0.6)
	p.finished.connect(p.queue_free)
	return true


func _cancel_music_duck() -> void:
	if _duck_tween != null and _duck_tween.is_valid():
		_duck_tween.kill()
	_duck_tween = null


## Stops every background loop (leaving Story Mode).
## Fades every background loop out and keeps it quiet (the map re-asks for its sounds twice a second) until
## ambience_hushed is cleared again.
func ambience_hush() -> void:
	ambience_hushed = true
	for slot in _amb:
		ambience(slot, "")


func ambience_stop() -> void:
	for slot in _amb:
		_cancel_ambience_fade(slot)
		_amb_targets.erase(slot)
		_amb_now[slot] = ""
		(_amb[slot] as AudioStreamPlayer).stop()


## The owner's own version of a sound wins over the built-in one: assets/<folder>/gemini/<name>.ogg, .mp3 or .wav
## (for example made with Gemini; see docs/GEMINI_SOUND_PROMPTS.txt). `folder` is "sfx" or "ambience".
func owner_audio(folder: String, sound_name: String, fallback: String) -> String:
	if sound_name.is_empty():
		return fallback
	for ext in ["ogg", "mp3", "wav"]:
		var p := "res://assets/%s/gemini/%s.%s" % [folder, sound_name, ext]
		if ResourceLoader.exists(p):
			return p
	return fallback


## Where a background loop's file is: the owner's own version first (assets/ambience/gemini/), then
## assets/ambience/<track>.wav, then .ogg (place sounds live in assets/ambience/places/, track "places/<name>").
func ambience_path(track: String) -> String:
	var wav := "res://assets/ambience/%s.wav" % track
	var path := owner_audio("ambience", track, wav)
	if path == wav and not ResourceLoader.exists(wav) and ResourceLoader.exists("res://assets/ambience/%s.ogg" % track):
		path = "res://assets/ambience/%s.ogg" % track
	return path


## A one-shot from assets/ambience/ (thunder).
func ambience_once(track: String) -> void:
	var path := owner_audio("ambience", track, "res://assets/ambience/%s.wav" % track)
	if not bool(settings.get("sound", true)) or not ResourceLoader.exists(path):
		return
	var p := AudioStreamPlayer.new()
	p.stream = load(path)
	p.volume_db = _vol_db("ambience_vol")
	add_child(p)
	p.add_to_group("ambience_one_shot")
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
## The volume change for one sound effect: the levelled value if there is one, else the old SFX_DB table.
## A soft echo on everything you hear (the cave). Off everywhere else.
func set_echo(on: bool) -> void:
	var found := -1
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i).resource_name == "cave_echo":
			found = i
	if on and found < 0:
		var r := AudioEffectReverb.new()
		r.resource_name = "cave_echo"
		r.room_size = 0.55
		r.damping = 0.55
		r.spread = 0.6
		r.predelay_msec = 70.0
		r.predelay_feedback = 0.25
		r.hipass = 0.15
		r.dry = 1.0
		r.wet = 0.14
		AudioServer.add_bus_effect(0, r)
	elif not on and found >= 0:
		AudioServer.remove_bus_effect(0, found)


func echo_on() -> bool:
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i).resource_name == "cave_echo":
			return true
	return false


func sfx_db(sound_name: String) -> float:
	if is_cute_sfx(sound_name):
		return float(sfx_levels.get("cute/" + sound_name, 0.0))
	return float(sfx_levels.get(sound_name, SFX_DB.get(sound_name, 0.0)))


## "cute" or "classic" (OPTIONS > SOUND > Sound style).
func sfx_style() -> String:
	return "classic" if str(settings.get("sfx_style", "cute")) == "classic" else "cute"


## True when this sound plays its cute version: the style is cute and a cute file exists for it.
func is_cute_sfx(sound_name: String) -> bool:
	return sfx_style() == "cute" and ResourceLoader.exists(SFX_CUTE_DIR % sound_name)


## The file a sound plays under the current Sound style.
func sfx_path(sound_name: String) -> String:
	if is_cute_sfx(sound_name):
		return SFX_CUTE_DIR % sound_name
	return str(_sfx_classic.get(sound_name, ""))


## Swaps the cute and Classic files after the Sound style changes.
func _apply_sfx_style() -> void:
	if _sfx_style_now == sfx_style():
		return
	_sfx_style_now = sfx_style()
	for n in _sfx_classic:
		if not ResourceLoader.exists(SFX_CUTE_DIR % n):
			continue
		var path := sfx_path(str(n))
		if not ResourceLoader.exists(path):
			continue
		if not _sfx.has(n):
			var p := AudioStreamPlayer.new()
			add_child(p)
			_sfx[n] = p
		(_sfx[n] as AudioStreamPlayer).stream = load(path)


func sfx(sound_name: String) -> void:
	sfx_pitched(sound_name, 1.0)


## Every button in the game gives the same small answer when pressed: a quick squash-and-back, and the confirm
## sound unless the screen already played a sound of its own for that press (checked at the end of the frame).
func _on_node_added(n: Node) -> void:
	if n is BaseButton and not n.has_meta("no_press_feedback"):
		var cb := _press_feedback.bind(n)
		if not (n as BaseButton).pressed.is_connected(cb):   # a button moved to a new parent is added again
			(n as BaseButton).pressed.connect(cb)


func _press_feedback(b: BaseButton) -> void:
	_check_press_sound.call_deferred(sfx_log.size())
	if bool(settings.get("reduced_motion", false)) or not is_instance_valid(b) or not b.is_inside_tree():
		return
	b.pivot_offset = b.size * 0.5
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2(0.94, 0.94), 0.04)
	tw.tween_property(b, "scale", Vector2.ONE, 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _check_press_sound(before: int) -> void:
	if sfx_log.size() == before:
		sfx("menu_select")


## Plays a sound a little higher or lower (1.0 = as recorded). The log keeps the plain name.
func sfx_pitched(sound_name: String, pitch: float) -> void:
	sfx_log.append(sound_name)
	if muted_for_skip or not bool(settings.get("sound", true)) or not _sfx.has(sound_name):
		return
	var p: AudioStreamPlayer = _sfx[sound_name]
	p.pitch_scale = clampf(pitch, 0.5, 2.0)
	if sound_name.begins_with("step_"):
		if _last_step_player != null and _last_step_player != p and _last_step_player.playing:
			_last_step_player.stop()
		_last_step_player = p
	p.play()


func _set_screen(c: Control, native := false) -> void:
	set_echo(false)   # a cave map turns it back on when it builds
	if is_instance_valid(current):
		if current.has_meta("menu_open_tween"):
			GauntletUI.menu_exit(current, self)
		else:
			current.queue_free()
	current = c
	if native:
		add_child(c)
		move_child(c, ui_root.get_index())
	else:
		ui_root.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tell_page_scene(c)


## The browser page's Credits / Full screen buttons sit over the top-right corner, where a battle shows the enemy's
## level. The page makes them faint during battles (owner, Dec 21 2026: "make them transparent a bit when in battle").
func _tell_page_scene(c: Control) -> void:
	if not OS.has_feature("web"):
		return
	var scene := "battle" if c.get_script() != null and str((c.get_script() as Script).resource_path).ends_with("battle_screen.gd") else "field"
	JavaScriptBridge.eval("document.documentElement.dataset.hmScene='%s'" % scene, true)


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
	_reset_story_session()
	pending_avatar = {}
	AvatarPainter.set_active({})
	music("title")
	ambience_stop()
	battle_context = ""
	# TitleMenu keeps both starting-menu looks without changing how choices work.
	var root := TitleMenu.new()
	root.main = self
	root.name = "Title"
	root.set_look(str(settings.get("title_theme", "classic")))
	root.warning = save_warning
	var story_buttons: Array = []
	if (progress.get("story", {}) as Dictionary).is_empty():
		var b_story := Button.new()
		b_story.text = "Play Story"
		b_story.pressed.connect(show_story_intro)
		story_buttons.append(b_story)
	else:
		var b_cont := Button.new()
		b_cont.text = "Continue Story"
		b_cont.pressed.connect(show_overworld)
		var b_new := Button.new()
		b_new.text = "New Story"
		b_new.pressed.connect(func(): _confirm("Start a new story? Your current game moves to Previous Story. Manual slots stay untouched.", show_story_intro, b_new))
		story_buttons.append(b_cont)
		story_buttons.append(b_new)
	var has_checkpoint := progress.has("story")
	if not has_checkpoint:
		for entry: Dictionary in list_story_slots():
			if entry["status"] != "empty":
				has_checkpoint = true
				break
	if has_checkpoint:
		var b_load := Button.new()
		b_load.text = "Load Game"
		b_load.pressed.connect(func(): open_story_slots("load", b_load))
		story_buttons.insert(1, b_load)
	var b_multi := Button.new()
	b_multi.text = "Multiplayer"
	b_multi.pressed.connect(func(): when_web_ready(func(): show_multiplayer(b_multi)))
	story_buttons.append(b_multi)
	var b_custom := Button.new()
	b_custom.text = "Custom Hero"
	b_custom.pressed.connect(show_character_creator)
	story_buttons.append(b_custom)
	var b_arena := Button.new()
	b_arena.text = "Test Arena"
	b_arena.pressed.connect(func(): when_web_ready(show_arena))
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
	GauntletUI.menu_enter(root, self)
	for btn in story_buttons + [b_arena, b_help, b_opts, b_quit]:
		root.add_choice(btn)
	(story_buttons[0] as Button).grab_focus()


## MULTIPLAYER on the title screen: the online box (scripts/net/online_screen.gd) with a note on how it works.
## Hosting or joining keeps your own world and save; ENTER YOUR WORLD then loads your story with friends in it.
func show_multiplayer(back_focus: Control = null) -> OnlineScreen:
	var box := OnlineScreen.new()
	box.name = "Multiplayer"
	box.main = self
	box.lobby = true
	box.story = progress.get("story", {})
	add_child(box)
	box.closed.connect(func():
		if back_focus != null and is_instance_valid(back_focus) and back_focus.is_visible_in_tree():
			back_focus.grab_focus())
	return box


## A friend battle (scripts/net/versus_link.gd): your team against your friend's, over the online room.
## Nothing in the save changes (no XP, HP or items), and afterwards you are back where you stood.
func start_versus(link: VersusLink) -> void:
	battle_music(["battle"])   # (also forgets the last fight's song list, so a late song file can't pick from it)
	ambience_stop()
	battle_context = "versus"
	var b: Control = BATTLE_SCENE.instantiate()
	b.set("main", self)
	b.set("party_ids", [])
	b.set("encounter_id", VersusBattle.ENCOUNTER)
	b.set("options", {"versus": link})
	b.set("background", story_background())
	_set_screen(b, true)


func versus_done(link: VersusLink) -> void:
	if link != null and is_instance_valid(link):
		online_next = {"kind": "rematch", "peer": link.peer}   # back on the map, OnlineLayer offers a rematch
		link.close()
	show_overworld()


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


## The Custom Hero screen (scripts/ui/character_creator.gd). Its START STORY button begins a new story,
## name entry and opening included, as that hero. The look is all that changes.
func show_character_creator() -> void:
	music("menu" if has_music("menu") else "title")
	ambience_stop()
	var c := CharacterCreator.new()
	c.main = self
	c.name = "CharacterCreator"
	if has_active_story():
		# a story is going: start from its hero, and SAVE keeps a new look on it (no new game needed)
		c.can_save = true
		var current_look: Variant = (progress["story"] as Dictionary).get("avatar")
		if typeof(current_look) == TYPE_DICTIONARY and not (current_look as Dictionary).is_empty():
			c.look = AvatarLook.clean(current_look)
		c.saved.connect(save_custom_look)
	c.finished.connect(func(look: Dictionary):
		if has_active_story():
			_confirm("Start a new story as this hero? Your current game moves to Previous Story. Manual slots stay untouched.",
					func(): start_custom_story(look), c.bottom[-1])
		else:
			start_custom_story(look))
	c.cancelled.connect(show_launch)
	_set_screen(c, true)
	GauntletUI.menu_enter(c, self)


## Custom Hero > SAVE: your current story plays on as this hero (map, dialogue, battle intro, and what friends
## see online). Nothing else in the story changes.
func save_custom_look(look: Dictionary) -> void:
	var story: Dictionary = progress.get("story", {})
	if story.is_empty():
		return
	story["avatar"] = AvatarLook.clean(look)
	AvatarPainter.set_active(story["avatar"])
	var err := save_now()
	if err.is_empty():
		sfx("save")
		toast("Hero saved. Your story and your friends online now see this look.")
	else:
		toast("Couldn't save the look: " + err)
	show_launch()


## Name entry and the opening, then the story, as a Custom Hero.
func start_custom_story(look: Dictionary) -> void:
	pending_avatar = AvatarLook.clean(look)
	AvatarPainter.set_active(pending_avatar)
	show_story_intro()


## Starts a fresh story only after safely stashing the current story, if present.
func begin_story(player_name: String) -> void:
	var story := Story.new_story(player_name)
	Story.set_flag(story, "intro_done")
	if not pending_avatar.is_empty():
		story["avatar"] = pending_avatar.duplicate(true)
		pending_avatar = {}
	var err := _activate_story(story)
	if not err.is_empty():
		save_warning = "Couldn't start a new story. Your current game was kept."
		push_warning(err)
		show_launch()


func has_active_story() -> bool:
	return not (progress.get("story", {}) as Dictionary).is_empty()


func is_story_in_field() -> bool:
	return current is OverworldScreen and battle_context.is_empty()


func open_story_slots(mode: String, back_focus: Control = null) -> SaveSlotsScreen:
	if is_instance_valid(_story_slots_panel):
		return _story_slots_panel
	var panel := SaveSlotsScreen.new()
	panel.name = "StorySlots"
	panel.main = self
	panel.mode = "save" if mode == "save" else "load"
	add_child(panel)
	_story_slots_panel = panel
	panel.closed.connect(func():
		_story_slots_panel = null
		if is_instance_valid(back_focus) and back_focus.is_visible_in_tree() and not back_focus.get_parent().is_queued_for_deletion():
			back_focus.grab_focus())
	return panel


func list_story_slots() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var areas := {}
	for slot_id in range(StorySlots.PREVIOUS + 1):
		var entry := StorySlots.inspect_slot(save_path, slot_id, content)
		if slot_id == StorySlots.PREVIOUS and entry["status"] == "empty":
			continue
		entry["id"] = slot_id
		var story: Dictionary = entry.get("story", {})
		if not story.is_empty():
			var map_id := str(story.get("map", Story.TOWN))
			if not areas.has(map_id):
				var field := TownMap.load_file("res://data/maps/%s.json" % map_id)
				areas[map_id] = field.display_name if field.errors.is_empty() else "Hopewell Town"
			entry["area"] = areas[map_id]
			var party: Array = story.get("party", [])
			entry["party_label"] = "No partner yet"
			if not party.is_empty():
				var lead := str(party[0])
				var hero := content.get_character(lead)
				var rec: Dictionary = (story.get("humanmons", {}) as Dictionary).get(lead, {})
				if hero != null:
					entry["party_label"] = "Lv. %d %s  /  Party %d" % [int(rec.get("level", 1)), hero.name, party.size()]
		list.append(entry)
	return list


func write_story_slot(slot_id: int) -> String:
	if not is_story_in_field() or slot_id < 1 or slot_id > StorySlots.MANUAL_COUNT:
		return "A manual checkpoint can only be written in the field."
	var field := current as OverworldScreen
	if field.player == null or field.player.moving:
		return "Wait until the current step is finished."
	var s: Dictionary = (progress["story"] as Dictionary).duplicate(true)
	s["pos"] = [field.player.cell.x, field.player.cell.y]
	s["facing"] = field.player.facing
	return StorySlots.write_slot(save_path, slot_id, s, content)


func load_story_slot(slot_id: int) -> String:
	var entry := StorySlots.inspect_slot(save_path, slot_id, content)
	if entry["status"] not in ["ready", "recovered"]:
		return "No readable checkpoint was found in that slot."
	var story: Dictionary = entry["story"]
	# Continue at the title does not rewrite an unchanged legacy save.
	if slot_id == StorySlots.AUTO and not is_story_in_field() and progress.get("story", {}) == story:
		_reset_story_session()
		show_overworld()
		return ""
	return _activate_story(story)


func _activate_story(story: Dictionary) -> String:
	var old: Dictionary = progress.get("story", {})
	if not old.is_empty() and old != story:
		var backup_error := StorySlots.write_slot(save_path, StorySlots.PREVIOUS, old, content)
		if not backup_error.is_empty():
			return backup_error
	var candidate := progress.duplicate(true)
	candidate["story"] = story.duplicate(true)
	candidate["settings"] = settings.duplicate()
	var issue := SaveGame.save_file(save_path, candidate, StorySlots.valid_profile_payload.bind(content))
	if not issue.is_empty():
		return issue
	progress = candidate
	save_warning = ""
	_reset_story_session()
	show_overworld()
	return ""


func _reset_story_session() -> void:
	story_session = {"beaten": [], "pending": [], "banner_map": ""}
	_story_route_trial = {}
	_story_blot = ""
	route1_spar_departing = false
	_route1_spar_result = ""


func show_overworld() -> void:
	# Browser build: the maps' art comes in index.early.pck just after the title shows, and a later chapter's map waits
	# for its pictures (index.world.pck): see scripts/web/web_music_loader.gd
	if web_start_pending():
		_show_web_loading("Loading the game...")
		await get_node("/root/WebMusicLoader").wait_pack(WEB_START_PACK)
	var waiting := _web_map_pending()
	if not waiting.is_empty():
		_show_web_loading()
		await get_node("/root/WebMusicLoader").wait_for(waiting)
	# the overworld picks its own music and background sounds (town, night, rain, rooms): see Atmosphere
	battle_context = ""
	_battle_music_wants = []
	ambience_hushed = false
	AvatarPainter.set_active((progress.get("story", {}) as Dictionary).get("avatar"))
	var o: Control = OVERWORLD_SCRIPT.new()
	o.set("main", self)
	_set_screen(o, true)


## The pictures of the story's current map that the browser build is still downloading (none on desktop).
func _web_map_pending() -> Array:
	var loader := get_node_or_null("/root/WebMusicLoader")
	var map_id := str((progress.get("story", {}) as Dictionary).get("map", ""))
	var path := "res://data/maps/%s.json" % map_id
	if loader == null or not loader.has_method("pending_of") or map_id == "" or not FileAccess.file_exists(path):
		return []
	var refs: Array = []
	var re := RegEx.create_from_string("res://[^\"]+\\.png")
	for m in re.search_all(FileAccess.get_file_as_string(path)):
		refs.append(m.get_string())
	return loader.call("pending_of", refs)


## A plain "Loading..." screen while a map's pictures arrive.
func _show_web_loading(text := "Loading the next area...") -> void:
	var c := ColorRect.new()
	c.color = Color("101014")
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 16)
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.grow_vertical = Control.GROW_DIRECTION_BOTH
	c.add_child(l)
	_set_screen(c, true)


## Browser build only (Dec 27 2026): the first download holds what the title screen, the options, the Custom Hero maker
## and the opening use; the art of every map and fight follows in this file a few seconds later (web/split_presets.py).
const WEB_START_PACK := "index.early.pck"


## True while the browser build is still downloading the map and battle art (never on desktop).
func web_start_pending() -> bool:
	var loader := get_node_or_null("/root/WebMusicLoader")
	return loader != null and loader.has_method("pack_pending") and bool(loader.call("pack_pending", WEB_START_PACK))


var _web_gate: Control = null

## Runs `then` once the map and battle art is in. Until then a small "Loading the game..." note covers the screen and
## holds every key and click, so the title's Test Arena and Multiplayer never open a fight without its pictures.
func when_web_ready(then: Callable) -> void:
	if not web_start_pending():
		then.call()
		return
	if _web_gate != null and is_instance_valid(_web_gate):
		return   # already waiting for it (a second press)
	_web_gate = _WebGate.new()
	_web_gate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_web_gate)
	await get_node("/root/WebMusicLoader").wait_pack(WEB_START_PACK)
	if is_instance_valid(_web_gate):
		_web_gate.queue_free()
	_web_gate = null
	then.call()


## The note while the art downloads: it covers the screen and swallows input.
class _WebGate extends ColorRect:
	func _init() -> void:
		color = Color(0.06, 0.06, 0.08, 0.82)
		mouse_filter = Control.MOUSE_FILTER_STOP
		var l := Label.new()
		l.text = "Loading the game..."
		l.add_theme_font_size_override("font_size", 16)
		l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.grow_horizontal = Control.GROW_DIRECTION_BOTH
		l.grow_vertical = Control.GROW_DIRECTION_BOTH
		add_child(l)

	func _input(_event: InputEvent) -> void:
		get_viewport().set_input_as_handled()


## Browser build only: index.world.pck has arrived (other heroes' sheets, later maps, ULTIMATE bursts). A battle on
## screen swaps its initials for the real sheets.
func world_pack_arrived() -> void:
	if current != null and current.has_method("web_pack_arrived"):
		current.call("web_pack_arrived")


## A Blot battle from the town map. The story team fights at its own levels with the story bag.
func start_story_battle(encounter_id: String, enemy_level: int, blot_id: String, route_trial: Dictionary = {}) -> void:
	_story_route_trial = route_trial.duplicate()
	# the fighter's own song (a Warden's, a guardian's), then the shared one if that file isn't in
	battle_music([str(route_trial.get("music", "")), str(route_trial.get("music_fallback", "")),
			"boss" if encounter_id == "boss" else "", "battle"])
	ambience_stop()
	var story: Dictionary = progress["story"]
	var party: Array = story.get("party", [])
	var o := Progression.battle_options(story, party)
	o["story"] = true
	o["specials"].append_array(["scan", "ultimate", "teamup"])
	o["bag"] = (story.get("bag", {}) as Dictionary).duplicate()
	o["enemy_level"] = enemy_level
	o["player_name"] = str(story.get("name", ""))   # the hidden Creator's void form takes your name
	if blot_id == "sable_ink_warden":
		o["sable_warden"] = true
	if str(route_trial.get("tutorial", "")) != "":
		o["tutorial"] = str(route_trial["tutorial"])   # Jun's first fight teaches TRANSFORM (BattleScreen coaches it)
		if o["tutorial"] == "transform" and not (o["specials"] as Array).has("transform"):
			(o["specials"] as Array).append("transform")
	if bool(route_trial.get("guardian", false)):
		o["guardian"] = true   # a Pagoda guardian: a real match (no holding back), and no Stone can catch them
	elif str((route_trial.get("recruit", {}) as Dictionary).get("id", "")) != "":
		o["trust"] = true
	o["hp"] = (story.get("hp", {}) as Dictionary).duplicate()
	o["pp"] = (story.get(Story.PP_KEY, {}) as Dictionary).duplicate(true)   # uses left; only healing refills them
	# Enemy heroes use their SPECIAL MOVES too, once Jun has shown you one (his first fight is the lesson)
	o["enemy_specials"] = Story.has(story, RivalScenes.DONE_FLAG)
	if bool(route_trial.get("special_lesson", false)):
		o["special_lesson"] = true
	battle_context = "story"
	_story_blot = blot_id
	var b: Control = BATTLE_SCENE.instantiate()
	b.set("main", self)
	b.set("party_ids", party.duplicate())
	b.set("encounter_id", encounter_id)
	b.set("options", o)
	b.set("story", true)
	b.set("background", str(route_trial.get("background", story_background())))
	_set_screen(b, true)


## Valgrim's lesson on the ropeway (StormLesson.ride_up has played the first half of the ride).
func start_storm_lesson() -> void:
	var story: Dictionary = progress["story"]
	var party: Array = story.get("party", [])
	var o := Progression.battle_options(story, party)
	o["story"] = true
	o["specials"].append_array(["scan", "ultimate", "teamup"])
	o["bag"] = (story.get("bag", {}) as Dictionary).duplicate()
	o["hp"] = (story.get("hp", {}) as Dictionary).duplicate()
	o["pp"] = (story.get(Story.PP_KEY, {}) as Dictionary).duplicate(true)
	o["enemy_level"] = BattleEngine.STORM_LESSON_LEVEL
	o["seed"] = int(Time.get_ticks_usec() % 1000000)
	battle_music(["valgrim_battle", "boss", "battle"], 0.3)   # Valgrim's own song (the Rift Warden has its own)
	ambience_stop()
	save_now()
	battle_context = "story"
	_story_blot = ""
	var b: Control = BATTLE_SCENE.instantiate()
	b.set("main", self)
	b.set("party_ids", party.duplicate())
	b.set("encounter_id", BattleEngine.STORM_LESSON)
	b.set("options", o)
	b.set("story", true)
	b.set("background", "ropeway_storm")
	_set_screen(b, true)


## Goku's one-shot Route 1 lesson. The map holds input while the player talks.
func offer_route1_spar(overworld: Control, _actor: Actor = null) -> bool:
	return await route1_goku_cutscene(overworld)


## Goku notices you in the Route 1 clearing and walks over himself. Cinema bars, a camera pan,
## a short exchange, a heal, a power-up, then straight into the spar (no way to skip or decline).
## Returns true once the battle has started.
func route1_goku_cutscene(overworld: Control) -> bool:
	var story: Dictionary = progress.get("story", {})
	if current != overworld or str(story.get("map", "")) != ROUTE1_SPAR_MAP or Story.has(story, ROUTE1_SPAR_FLAG):
		return false
	var dialog: DialogueBox = overworld.get("dialog")
	var player: Actor = overworld.get("player")
	var npcs: Dictionary = overworld.get("npcs")
	var goku: Actor = npcs.get(ROUTE1_SPAR_ACTOR)
	var session: Dictionary = overworld.get("session")
	if dialog == null or player == null or goku == null or (story.get("party", []) as Array).is_empty():
		return false
	if bool(session.get("goku_scene_running", false)):
		return false
	session["goku_scene_running"] = true
	session["goku_met"] = true
	overworld.set("busy", true)
	overworld.call("_suspend_movement")
	dialog.portrait_overrides["Goku"] = ROUTE1_SPAR_ACTOR
	var who := str(story.get("name", "You"))
	var quick := bool(settings.get("reduced_motion", false))
	# 1. The wind falls away. Film bars slide in and the camera finds him.
	ambience_hush()
	overworld.call("cinema_bars", true)
	await get_tree().create_timer(0.3 if quick else 0.8).timeout
	await overworld.call("pan_camera", goku.position + Vector2(0, -24), 1.1)
	await get_tree().create_timer(0.2 if quick else 0.5).timeout
	goku.face("left")
	await get_tree().create_timer(0.25 if quick else 0.45).timeout
	goku.face("right")
	await get_tree().create_timer(0.25 if quick else 0.45).timeout
	goku.face(TownMap.dir_name(_rough_dir(player.cell - goku.cell)))
	goku.show_emote("!")
	sfx("alert")
	await get_tree().create_timer(0.7).timeout
	await dialog.say(["[curious] ...Funny. The wind just stopped.", "[curious] Your gauntlet didn't."], "Goku")
	# 2. He walks over; the camera rides along between you.
	await overworld.call("walk_up_to_player", goku)   # the camera glides along with him (one smooth move)
	await overworld.call("pan_camera", (goku.position + player.position) / 2.0 + Vector2(0, -16), 0.35)
	# 3. The exchange.
	await dialog.say([
		"Goku: You came up through the meadow with them? Not bad at all.",
		"Goku: [focused] Six Stones on your wrist, and every one of them is asleep. But your partner isn't.",
		"%s: Who are you?" % who,
		"Goku: [proud] Name's Goku. I just like a good fight, and I've got a feeling about you.",
		"Goku: No stakes. I'll patch your team up first.",
	])
	story["pos"] = [player.cell.x, player.cell.y]
	story["facing"] = player.facing
	Story.clear_party_hp(story)
	Story.note_seen(story, BattleEngine.ROUTE1_SPARRING_FIGHTER)
	save_now()
	sfx("route1_gentle_heal")
	await _spar_fx(player, "heal_ring_96x96_8f", 8, Vector2(0, -12), 0.47)
	await dialog.say([
		"%s: ...All right. Let's do this." % who,
		"Goku: [focused] Heh. That's the spirit. Don't hold back. I won't make it easy.",
	])
	if not is_instance_valid(overworld) or current != overworld or not is_instance_valid(goku):
		ambience_hushed = false
		session["goku_scene_running"] = false
		if is_instance_valid(overworld):
			overworld.call("release_camera", 0.0)
			overworld.call("cinema_bars", false, 0.0)
		return false
	# 4. Power-up: a golden aura flares, gusts swirl, the ground shakes, a white flash.
	sfx("charge")
	var aura := _goku_aura(goku)
	for i in (1 if quick else 3):
		overworld.set("cam_shake", 3.0 + i * 2.0)
		_spar_fx(goku, "air_ribbon_64x96_6f", 6, Vector2(-14 + 14 * i, -30), 0.42)
		await get_tree().create_timer(0.45).timeout
	overworld.call("screen_flash", 0.85, 0.5)
	await dialog.say(["Goku: [focused] Here I come!"])
	await overworld.call("boss_splash", "goku", "Goku", "Lv %d  ·  Wandering Martial Artist" % BattleEngine.ROUTE1_SPAR_LEVEL)
	# 5. Into battle.
	await overworld.call("_encounter_transition", goku, Color("f8e8b0"), 3, 0.7, false)
	if is_instance_valid(aura):
		aura.queue_free()
	session["goku_scene_running"] = false
	var party: Array = story.get("party", [])
	var o := Progression.battle_options(story, party)
	o["story"] = true
	o["specials"].append_array(["scan", "ultimate", "teamup"])
	o["bag"] = (story.get("bag", {}) as Dictionary).duplicate()
	o["stones"] = Story.stones(story)
	o["seed"] = int(Time.get_ticks_usec() % 1000000)
	battle_music(["spar_goku_battle", "battle"], 0.22)
	ambience_stop()
	battle_context = "story"
	_story_blot = ""
	var b: Control = BATTLE_SCENE.instantiate()
	b.set("main", self)
	b.set("party_ids", party.duplicate())
	b.set("encounter_id", BattleEngine.ROUTE1_SPAR)
	b.set("options", o)
	b.set("story", true)
	b.set("background", "route1_spar")
	_set_screen(b, true)
	return true


## A soft golden glow behind Goku that swells and pulses while he powers up.
func _goku_aura(goku: Actor) -> Sprite2D:
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.95, 0.6, 0.95))
	g.set_color(1, Color(1.0, 0.75, 0.2, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 96
	tex.height = 128
	var aura := Sprite2D.new()
	aura.texture = tex
	aura.position = Vector2(0, -26)
	aura.show_behind_parent = true
	aura.scale = Vector2(0.2, 0.2)
	aura.modulate.a = 0.0
	goku.add_child(aura)
	if bool(settings.get("reduced_motion", false)):
		aura.scale = Vector2.ONE
		aura.modulate.a = 0.7
		return aura
	var tw := aura.create_tween()
	tw.set_parallel()
	tw.tween_property(aura, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(aura, "modulate:a", 0.85, 0.3)
	tw.chain().tween_callback(func():
		var pulse := aura.create_tween().set_loops()
		pulse.tween_property(aura, "scale", Vector2(1.15, 1.08), 0.18)
		pulse.tween_property(aura, "scale", Vector2(0.95, 1.0), 0.18))
	return aura


## The main direction of an offset (for turning to face someone).
static func _rough_dir(d: Vector2i) -> Vector2i:
	if absi(d.x) >= absi(d.y):
		return Vector2i(signi(d.x), 0) if d.x != 0 else Vector2i.DOWN
	return Vector2i(0, signi(d.y))


func _finish_route1_spar(story: Dictionary, state: BattleState, fled: bool) -> void:
	ambience_hushed = false
	# Do not use the common defeat/catch path: it moves the player home or edits the roster.
	# Preserve anything used from the bag; Goku's heal below refills HP and move uses.
	Story.clear_party_hp(story)
	if fled or state.result not in ["victory", "defeat", "draw"]:
		(story_session["pending"] as Array).append("Goku: Take a breather. I'll be right here when you're ready.")
	else:
		Story.set_flag(story, ROUTE1_SPAR_FLAG)
		_route1_spar_result = state.result
		route1_spar_departing = true
	_story_blot = ""
	# Save position, healing and exit unlock together before the purely visual departure.
	save_now()
	show_overworld()


## Let the normal map fade finish first. The Overworld keeps movement suspended until this returns.
func finish_route1_spar_arrival(overworld: Control) -> void:
	if not route1_spar_departing:
		return
	var result := _route1_spar_result
	_route1_spar_result = ""
	if current != overworld or str(progress.get("story", {}).get("map", "")) != ROUTE1_SPAR_MAP:
		route1_spar_departing = false
		return
	var dialog: DialogueBox = overworld.get("dialog")
	var player: Actor = overworld.get("player")
	var npcs: Dictionary = overworld.get("npcs")
	var actor: Actor = npcs.get(ROUTE1_SPAR_ACTOR)
	if dialog != null and player != null:
		dialog.portrait_overrides["Goku"] = ROUTE1_SPAR_ACTOR
		var lesson := "[proud] You watched my hands. Next time, watch my feet."
		if result == "victory":
			lesson = "[proud] You read me clean. I'll remember that."
		elif result == "draw":
			lesson = "[proud] You held your ground. Let's call it even."
		await overworld.call("cinema_bars", true)
		await dialog.say([lesson, "Hold still. Let's get your team back on its feet."], "Goku")
		sfx("route1_gentle_heal")
		await _spar_fx(player, "heal_ring_96x96_8f", 8, Vector2(0, -12), 0.47)
		await dialog.say(["Three ways out of here. Pick the one you actually want to see.", "And if the wind stops again... listen."], "Goku")
	if is_instance_valid(actor):
		if not bool(settings.get("reduced_motion", false)):
			# The camera stays on you while he goes: a crouch, a gust of leaves across the screen, then a slow
			# ~1.5 s rise that speeds up and fades high above the trees. Kept in front of the trees while it plays.
			actor.z_index = 6
			actor.face("up")
			var base_y := actor.position.y
			var crouch := actor.create_tween()
			crouch.tween_property(actor, "position:y", base_y + 3.0, 0.16).set_trans(Tween.TRANS_SINE)
			await crouch.finished
			sfx("route1_departure_gust")
			_leaf_sweep(overworld)
			_spar_fx(actor, "air_ribbon_64x96_6f", 6, Vector2(0, -40), 0.42)
			var lift := actor.create_tween().set_parallel(true)
			lift.tween_property(actor, "position:y", base_y - 260.0, 1.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			lift.tween_property(actor, "modulate:a", 0.0, 0.45).set_delay(1.05)
			await lift.finished
			await get_tree().create_timer(0.35).timeout   # a beat of stillness before you can move again
		else:
			sfx("route1_departure_gust")
		actor.hide()
		overworld.call("cinema_bars", false)
		npcs.erase(ROUTE1_SPAR_ACTOR)
		story_session.erase("actor_spot")
		actor.queue_free()
	route1_spar_departing = false


## Goku's take-off: a gust carries a handful of pixel leaves across the whole screen (right to left), then they're gone.
func _leaf_sweep(overworld: Control) -> void:
	var greens := [Color("4f9a34"), Color("74bd45"), Color("9ad35a"), Color("3d7f2c")]
	var rng := RandomNumberGenerator.new()
	rng.seed = 1977
	for i in 16:
		var leaf := Polygon2D.new()
		leaf.polygon = PackedVector2Array([Vector2(-3, 0), Vector2(0, -2), Vector2(3, 0), Vector2(0, 2)])
		leaf.color = greens[i % greens.size()]
		leaf.z_index = 20
		var y0 := rng.randf_range(30.0, 330.0)
		leaf.position = Vector2(660.0 + rng.randf_range(0.0, 140.0), y0)
		leaf.rotation = rng.randf_range(0.0, TAU)
		overworld.add_child(leaf)
		var time := rng.randf_range(0.9, 1.4)
		var tw := leaf.create_tween().set_parallel(true)
		tw.tween_property(leaf, "position", Vector2(-40.0, y0 + rng.randf_range(-70.0, 30.0)), time).set_delay(rng.randf_range(0.0, 0.45)).set_trans(Tween.TRANS_SINE)
		tw.tween_property(leaf, "rotation", leaf.rotation + rng.randf_range(4.0, 9.0), time + 0.45)
		tw.chain().tween_callback(leaf.queue_free)


func _spar_fx(at: Node2D, name: String, frames: int, offset: Vector2, duration: float) -> void:
	if bool(settings.get("reduced_motion", false)) or not is_instance_valid(at):
		return
	var path := SPAR_FX % name
	if not ResourceLoader.exists(path):
		return
	var fx := Sprite2D.new()
	fx.texture = load(path)
	fx.hframes = frames
	fx.position = offset
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fx.z_index = 2
	at.add_child(fx)
	var tw := fx.create_tween()
	tw.tween_property(fx, "frame", frames - 1, duration)
	await tw.finished
	fx.queue_free()


## A wild Humanmon from the grass (see OverworldScreen and data/story/wild_humanmons.json).
## Same as a Blot battle, plus the Infinity Stones so it can be caught. `key` is its id on the map.
func start_wild_battle(wild_id: String, level: int, key: String, mood := "") -> void:
	battle_music([_wild_music_for_map(), "battle"])
	ambience_stop()
	var story: Dictionary = progress["story"]
	var party: Array = story.get("party", [])
	var o := Progression.battle_options(story, party)
	o["story"] = true
	o["specials"].append_array(["scan", "ultimate", "teamup"])
	o["bag"] = (story.get("bag", {}) as Dictionary).duplicate()
	o["enemy_level"] = level
	o["hp"] = (story.get("hp", {}) as Dictionary).duplicate()
	o["pp"] = (story.get(Story.PP_KEY, {}) as Dictionary).duplicate(true)
	o["wild"] = wild_id
	o["wild_mood"] = mood
	o["box_room"] = Story.box_has_room(story)   # a sixth catch goes to the PC box
	o["stones"] = Story.stones(story)
	o["awake_stones"] = Story.awake_stones(story)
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
		var hp: Dictionary = story.get("hp", {})
		var minimum_hp := 0 if state.guardian else 1
		for f in state.teams[0]:
			hp[(f as Fighter).def.id] = maxi(minimum_hp, (f as Fighter).hp)
		story["hp"] = hp
		# Move uses carry over too; only healing the team refills them (Story.PP_KEY)
		Story.keep_pp(story, state.teams[0], content)
	if state != null and BattleEngine.is_storm_lesson(state):
		# Valgrim's lesson: win or lose, the story moves on; the ropeway scene after it heals the team
		StormLesson.finish(self)
		_story_blot = ""
		save_now()
		show_overworld()
		return
	if state != null and BattleEngine.is_route1_spar(state):
		_finish_route1_spar(story, state, fled)
		return
	if not _story_route_trial.is_empty():
		_finish_route_trial(story, state, fled)
		return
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
			Story.clear_party_hp(story)   # Mom lets your team rest
			(story_session["pending"] as Array).append_array(events.get("defeat", []))
	_story_blot = ""
	save_now()
	show_overworld()


## Route challenges share the real result and XP checkpoint. Only a win marks a fixed opponent.
func _finish_route_trial(story: Dictionary, state: BattleState, fled: bool) -> void:
	var trial := _story_route_trial
	_story_route_trial = {}
	var pending: Array = story_session["pending"]
	var rival := str(trial.get("rival", ""))
	if state != null and str(trial.get("tutorial", "")) == "transform" and not Story.has(story, "transform_unlocked"):
		# The lesson sticks, win or lose: TRANSFORM stays in SPECIAL from now on.
		Story.set_flag(story, "transform_unlocked")
		pending.append("Your gauntlet remembers that feeling. TRANSFORM is now in SPECIAL in every battle.")
	if state != null and not fled:
		if rival != "":
			# A rival battle happens once: win or lose, the story moves on (see RivalScenes).
			Story.set_flag(story, rival + "_done")
			story_session["rival_departing"] = state.result
		if state.result == "victory":
			var flag := str(trial.get("flag", ""))
			if flag != "":
				Story.set_flag(story, flag)
			var floor_i := int(trial.get("pagoda_floor", -1))
			if floor_i >= 0:
				story_session["pagoda_won"] = floor_i   # the map drops the rope and lights a lantern
				story_session["pagoda_tea"] = Pagoda.after_win(story, floor_i)   # said on the map after the rope drops
			# A boss with an after-battle scene (the Ink Warden) says these lines inside the scene instead.
			var scene := str(trial.get("after_scene", ""))
			var said: Array = []
			if bool(trial.get("boss", false)):
				said.append("The ink ring sinks into the stone. The way back is quiet now.")
			var woke := Story.awaken_for_flag(story, flag)
			if woke != "":
				said.append("The %s Stone on your gauntlet flares with light! It is awake now. (%d/6 awakened)" % [woke.capitalize(), Story.awake_stones(story).size()])
				jingle("stone_awaken_jingle")   # the owner's jingle, if it's in assets/music
				if woke == FieldPowers.REVEAL_STONE:
					said.append_array(FieldPowers.REVEAL_LEARNED)
				elif woke == FieldPowers.STEP_STONE:
					said.append_array(FieldPowers.STEP_LEARNED)
				elif woke == LanternScenes.GLOW_STONE:
					said.append_array(LanternScenes.GLOW_LEARNED)
					Story.set_flag(story, LanternScenes.FLAG_GLOW)
				elif woke == FieldPowers.SMASH_STONE:
					said.append_array(FieldPowers.SMASH_LEARNED)
				elif woke == FieldPowers.ECHO_STONE:
					said.append_array(FieldPowers.ECHO_LEARNED)
					if Story.awake_stones(story).size() == 6:
						said.append("All six Stones are awake. The gauntlet's gold turns slowly, softly white.")
				elif woke == "time":
					said.append_array(FieldPowers.TIME_WOKE)
					said.append_array(StillThings.LEARNED)
					Story.set_flag(story, StillThings.FLAG_LEARNED)
					sfx("clock_chime")
					sfx("ch3_clock_restart")   # the owner's sound, if it's in
			if flag == "clock_warden_defeated":
				# REWIND (BattleEngine.use_rewind): the Warden's own power is yours now, once per battle
				said.append("You learned REWIND! Once per battle, SPECIAL > REWIND undoes the last turn.")
			if scene != "":
				story_session["after_scene"] = {"kind": scene, "lines": said, "stone": woke}
			else:
				pending.append_array(said)
			var prize := int(trial.get("prize", 0))
			if prize > 0:
				Story.add_money(story, prize)
				pending.append("You got %s for winning!" % Story.money_text(prize))
			var gifts: Dictionary = trial.get("items", {})
			var bag: Dictionary = story.get_or_add("bag", {})
			for k in gifts:
				if content.items.has(str(k)) and int(gifts[k]) > 0:
					bag[str(k)] = mini(int(bag.get(str(k), 0)) + int(gifts[k]), 99)
					pending.append("You received %s x%d!" % [(content.items[str(k)] as ItemDef).name, int(gifts[k])])
			var recruit: Dictionary = trial.get("recruit", {})
			var joined: Array = []
			if str(recruit.get("id", "")) != "" and content.characters.has(str(recruit["id"])):
				var rid := str(recruit["id"])
				var rname: String = (content.characters[rid] as CharacterDef).name
				var where := Story.recruit(story, rid, int(recruit.get("level", 1)))
				if where == "party":
					joined.append("%s joined your team at Lv %d!" % [rname, int(recruit.get("level", 1))])
				elif where == "box":
					joined.append("%s went to the PC box." % rname)
			# The person you beat says their piece where they stand (and a partner hero joins you there).
			if rival == "" and scene == "" and _story_blot != "":
				story_session["after_battle"] = {"id": _story_blot, "joined": joined, "hero": str(recruit.get("id", ""))}
			else:
				pending.append_array(joined)
		elif state.result == "defeat" and int(trial.get("pagoda_floor", -1)) >= 0:
			pending.append_array(Pagoda.after_loss(story))   # the climb is over: outside the door, healed
		elif state.result == "defeat" and rival != "":
			Story.clear_party_hp(story)   # no walk home after a rival battle; your team gets back up
		elif state.result == "defeat":
			# Retreat to the near side rather than punishing exploration with a long walk from home.
			var map_id := str(story.get("map", "route1"))
			var dest := TownMap.load_file("res://data/maps/%s.json" % map_id)
			if dest.errors.is_empty() and dest.spawns.has("entrance"):
				var sp := dest.spawn("entrance")
				story["pos"] = [int(sp[0]), int(sp[1])]
				story["facing"] = str(sp[2])
			Story.clear_party_hp(story)
			pending.append("You catch your breath by the entrance. Everyone can go again.")
	_story_blot = ""
	save_now()
	show_overworld()


## After a wild battle: caught -> joins the team; knocked out -> gone from the grass; ran -> it stays.
func _wild_done(story: Dictionary, state: BattleState, fled: bool) -> void:
	var wild_list: Array = story_session.get_or_add("wild", [])
	var enemy := state.fighter(1)
	if state.result == "caught":
		var known: Array = enemy.moves.duplicate()
		var went := Story.add_caught(story, enemy.def.id, enemy.level, enemy.hp, known)
		if went == "box":
			(story_session["pending"] as Array).append("%s went to the PC box." % enemy.def.name)
		else:
			(story_session["pending"] as Array).append("%s is now in your gauntlet! Press Esc and pick GAUNTLET to see your team." % enemy.def.name)
		if not Story.has(story, "first_catch"):
			Story.set_flag(story, "first_catch")
	if state.result in ["caught", "victory", "wild_fled"]:
		story_session["wild"] = wild_list.filter(func(w): return str(w.get("key", "")) != _story_blot)
	elif state.result == "defeat":
		story_session["wild"] = wild_list.filter(func(w): return str(w.get("key", "")) != _story_blot)
		story["map"] = Story.TOWN
		story["pos"] = Story.HOME.duplicate()
		story["facing"] = "down"
		Story.clear_party_hp(story)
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
	d.title = "CONTROLS"
	d.box = Rect2(36, 22, 568, 318)
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.position = Vector2(58, 46)
	r.size = Vector2(524, 231)
	r.scroll_active = true
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	r.add_theme_font_override("normal_font", GauntletUI.font())
	r.add_theme_font_override("bold_font", GauntletUI.font())
	r.add_theme_font_size_override("normal_font_size", 13)
	r.add_theme_font_size_override("bold_font_size", 15)
	r.add_theme_color_override("default_color", GauntletUI.TEXT)
	r.add_theme_constant_override("line_separation", 2)
	r.text = help_text().replace("[b]", "[b][color=#f8e09a]").replace("[/b]", "[/color][/b]")
	_help_rich = r
	d.add_child(r)
	var close := GoldDialog.gold_button("Close (Esc)", Rect2(250, 299, 140, 28))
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
	KeyBindings.note_event(event)
	if event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_F11 or event.physical_keycode == KEY_F11):
		settings["fullscreen"] = not is_fullscreen()
		apply_window_mode()
		save_now()
		get_viewport().set_input_as_handled()
		return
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
	GauntletUI.menu_enter(a, self)


func show_training_picker(arena_draft: Dictionary = {}) -> void:
	if arena_draft.has("party"):
		arena_choice["party"] = (arena_draft["party"] as Array).duplicate()
		arena_choice["encounter"] = str(arena_draft["encounter"])
	music("menu" if has_music("menu") else "title")
	ambience_stop()
	var a: Control = ARENA_SCENE.instantiate()
	a.set("main", self)
	a.set("training_picker", true)
	_set_screen(a, true)
	GauntletUI.menu_enter(a, self)


func start_training(fighter_id: String) -> void:
	if fighter_id not in ContentDB.ROSTER or content.get_character(fighter_id).preview_only:
		return
	training_choice["fighter"] = fighter_id
	battle_music(["battle"])
	var b: Control = BATTLE_SCENE.instantiate()
	b.set("main", self)
	b.set("party_ids", [fighter_id])
	b.set("encounter_id", BattleEngine.TRAINING_ENCOUNTER)
	b.set("options", {"training": true})
	b.set("background", "training_ground")
	_set_screen(b, true)


func start_battle(party: Array, encounter_id: String) -> void:
	battle_music(["boss" if encounter_id == "boss" else "", "battle"])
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
## Areas with their own battle backdrop (Gemini pack 2 / the cave's own); others use the meadow.
const STORY_BACKGROUNDS := {"windline_ridge": "windline_ridge", "sable_ink_cave": "sable_ink_cave", "kogane_wheel_cave": "sable_ink_cave", "kogane_crossing": "kogane_street",
		"kogane_bamboo_grove": "bamboo_grove", "windline_cable_trail": "windline_ridge", "skystep_haven": "windline_ridge",
		"skysteps": "skysteps", "north_rail": "north_rail", "clockspire": "clockspire", "stopped_tower": "stopped_tower",
		"stopped_tower_top": "stopped_tower", "mire_path": "deep_forest", "lanternwick": "town_night", "lantern_lagoon": "town_night", "mirror_grove_maze": "deep_forest", "mirror_grove_hall": "deep_forest", "mirror_grove_pool": "deep_forest"}


## Maps whose wild heroes fight to their own song (the owner's Flow "Wild Gears" in Chapter 3). Others use "battle".
const WILD_MUSIC := {"north_rail": "clockspire_wild_battle", "clockspire": "clockspire_wild_battle"}


## The song for a wild battle on the map you are on: the map's own wild theme if it has one and the file is in.
func wild_battle_track() -> String:
	var t := _wild_music_for_map()
	return t if t != "" and has_music(t) else "battle"


func _wild_music_for_map() -> String:
	return str(WILD_MUSIC.get(str((progress.get("story", {}) as Dictionary).get("map", "")), ""))


func story_background() -> String:
	var story: Dictionary = progress.get("story", {})
	var night := WorldTime.night_amount(WorldTime.now(story, settings)) > 0.5
	var map := str(story.get("map", ""))
	if map == "route1":
		return "route1_dusk" if night else "route1_day"   # Route 1's own tall grass backdrop
	if STORY_BACKGROUNDS.has(map):
		return str(STORY_BACKGROUNDS[map])
	return "meadow_night" if night else "meadow"


## Arena battle setup from the save: your team's levels (moves and GUARD styles unlock by level),
## Transform if unlocked, the test bag from data/items/items.json, and enemies at your team's average level.
func battle_options(party: Array) -> Dictionary:
	var o := Progression.battle_options(progress, party)
	o["bag"] = content.test_bag.duplicate()
	o["enemy_level"] = Progression.arena_enemy_level(progress, party)
	return o


const HELP_TEXT := """[b]Exploring Hopewell[/b]
{move} / D-pad / left stick     Move
{run_keys} / controller {run_pad}                         Run (tap or hold: see Options)
{accept_keys} / controller {accept_pad}                    Talk, inspect or advance dialogue
Esc / {menu_pad}                                     Open the field menu

[b]In a menu[/b]
{move} / D-pad     Move the selection
{accept_keys} / {accept_pad}                        Confirm
{back_keys} / {back_pad}                           Go back

[b]During a fight[/b]
{chart_keys} / {chart_pad}     Read the Stone matchup chart
{log_keys} / {log_pad}        Read the battle log

Pick one command each turn. Fight spends a move use. Guard reduces incoming damage. Team switches your active Humanmon. Items use a supply from your bag. Special shows unlocked powers. Yield is available in eligible encounters.

Change any key in OPTIONS > CONTROLS > Change keys.
F11     Toggle full screen
"""


## The help page with the player's own keys (KeyBindings) in place of the {...} names.
func help_text() -> String:
	var t := HELP_TEXT
	var keys_of := func(action: String) -> String:
		var names: Array = []
		for k in KeyBindings.keys(settings, action) + (KeyBindings.DEFAULTS[action]["fixed"] as Array):
			if int(k) != KEY_KP_ENTER:
				names.append(KeyBindings.key_name(int(k)))
		return " / ".join(names)
	var moves: Array = []
	for d in ["ui_up", "ui_left", "ui_down", "ui_right"]:
		moves.append_array(KeyBindings.keys(settings, d).map(func(k): return KeyBindings.key_name(int(k))))
	t = t.replace("{move}", "Arrows / " + "".join(moves))
	for pair in [["accept", "ui_accept"], ["back", "ui_cancel"], ["run", "field_run"], ["menu", "field_menu"], ["chart", "matchup_ref"], ["log", "toggle_log"]]:
		t = t.replace("{%s_keys}" % pair[0], keys_of.call(pair[1])).replace("{%s_pad}" % pair[0], KeyBindings.describe_pad(settings, pair[1]))
	return t

