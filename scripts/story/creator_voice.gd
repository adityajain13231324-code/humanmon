class_name CreatorVoice
extends RefCounted
## The hidden Creator boss's voice (docs/CREATOR_BOSS.md). Every line lives in data/story/creator_voice.json with
## its words. `play` plays the owner's recording of a line when it is there (res://assets/voice/creator/<id>.ogg,
## .wav or .mp3, or the same name in user://voice/creator/ for a quick test without re-importing) and returns how
## long it lasts. The words always show on screen, so the fight works the same before the recordings are in.
## `battle_cue` says which line, if any, goes with one battle event.

const DATA_PATH := "res://data/story/creator_voice.json"
const ENCOUNTER := "creator_boss"
const HOODED := "the_creator"
const UNMASKED := "creator_unmasked"
const SPEAKER := "The Creator"
const EXTS := ["ogg", "wav", "mp3"]
## The cold, short lines: the big moves speak every time, a knock-out of your hero the first three times.
const MOVE_LINES := {}
const ERASED_TIMES := 3

static var _data: Dictionary = {}
static var _player: AudioStreamPlayer
## Every line asked for, in order (tests read it; it works with sound off too).
static var played: Array[String] = []


static func lines() -> Dictionary:
	if _data.is_empty() and FileAccess.file_exists(DATA_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if parsed is Dictionary:
			for entry: Dictionary in (parsed as Dictionary).get("lines", []):
				_data[str(entry.get("id", ""))] = entry
	return _data


static func text(id: String) -> String:
	return str((lines().get(id, {}) as Dictionary).get("text", ""))


static func form(id: String) -> String:
	return str((lines().get(id, {}) as Dictionary).get("form", "hooded"))


## The line as the dialogue box shows it: "The Creator: [unmasked] words" (the tag picks the unmasked portrait).
static func dialog_line(id: String) -> String:
	return "%s: %s%s" % [SPEAKER, "[unmasked] " if form(id) == "unmasked" else "", text(id)]


## The owner's recording of a line, or null while it isn't in yet.
static func stream(id: String) -> AudioStream:
	for ext: String in EXTS:
		var p := "res://assets/voice/creator/%s.%s" % [id, ext]
		if ResourceLoader.exists(p):
			return load(p)
	for ext: String in EXTS:
		var u := "user://voice/creator/%s.%s" % [id, ext]
		if not FileAccess.file_exists(u):
			continue
		match ext:
			"ogg":
				return AudioStreamOggVorbis.load_from_file(u)
			"wav":
				return AudioStreamWAV.load_from_file(u)
			"mp3":
				var mp3 := AudioStreamMP3.new()
				mp3.data = FileAccess.get_file_as_bytes(u)
				return mp3
	return null


static func has_recording(id: String) -> bool:
	return stream(id) != null


## Plays a line's recording (if it's in and sound is on). Returns its length in seconds, 0 when nothing played.
static func play(main: Node, id: String) -> float:
	played.append(id)
	var s := stream(id)
	if s == null or main == null:
		return 0.0
	var settings: Variant = main.get("settings")
	if settings is Dictionary and not bool((settings as Dictionary).get("sound", true)):
		return 0.0
	if _player == null or not is_instance_valid(_player):
		_player = AudioStreamPlayer.new()
		_player.name = "CreatorVoice"
		main.add_child(_player)
	_player.stream = s
	var vol := 0.0
	if main.has_method("_vol_db"):
		vol = float(main.call("_vol_db", "sfx_vol"))
	_player.volume_db = 2.0 + vol   # a voice sits a little above the sound effects
	_player.play()
	return s.get_length()


static func stop() -> void:
	if _player != null and is_instance_valid(_player):
		_player.stop()


## Which line goes with this battle event, or "". `mem` is one dictionary per battle (lines already used).
## The fight is a mirror match (CreatorMirror): his ink copies of your team, his own pen, then his void form.
static func battle_cue(state: BattleState, e: Dictionary, mem: Dictionary) -> String:
	if state == null or state.encounter_id != ENCOUNTER:
		return ""
	var t := str(e.get("type", ""))
	var side := int(e.get("side", -1))
	var who := state.get_by_uid(str(e.get("uid", ""))) if e.has("uid") else null
	var boss := who != null and who.def.id == UNMASKED
	var id := ""
	match t:
		"send_out":
			if side == 1:
				if boss:
					id = "creator_unmask"
				elif not mem.has("creator_battle_start"):
					id = "creator_battle_start"
		"tip":
			if str(e.get("creator_hand", "")) == "warn":
				id = "creator_charge"
			elif bool(e.get("rewind_warn", false)):
				id = "creator_undo_warn"
		"damage":
			if str(e.get("creator_hand", "")) == "hit":
				id = "creator_final_draft"
		"charge":
			if side == 1 and boss:
				id = "creator_end_charge"
		"move":
			if side == 1 and MOVE_LINES.has(str(e.get("move", ""))):
				var entry: Array = MOVE_LINES[str(e["move"])]
				id = str(entry[0])
				if bool(entry[1]) and mem.has(id):
					id = ""
		"heal":
			if side == 1 and bool(e.get("rewind", false)):
				id = "creator_undo"
		"ko":
			if side == 0:
				var n := int(mem.get("_erased", 0))
				if n < ERASED_TIMES:
					mem["_erased"] = n + 1
					id = "creator_erased"
			elif side == 1 and boss:
				id = "creator_defeat"
			elif side == 1 and not mem.has("creator_phase_1"):
				var total := CreatorMirror.copies_total(state)
				if total >= 2 and CreatorMirror.copies_left(state) * 2 <= total:
					id = "creator_phase_1"   # half his copies are down
		"defeat":
			id = "creator_win"
	if id != "":
		mem[id] = true
	return id
