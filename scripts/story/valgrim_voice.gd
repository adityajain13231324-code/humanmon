class_name ValgrimVoice
extends RefCounted
## Valgrim's voice (the ropeway storm lesson, StormLesson). Every line lives in data/story/valgrim_voice.json with
## its words. `play` plays the owner's recording of a line when it is there (res://assets/voice/valgrim/<id>.ogg,
## .wav or .mp3, or the same name in user://voice/valgrim/ for a quick test without re-importing) and returns how
## long it lasts. His words always show on screen, so the lesson plays the same before the recordings are in.

const DATA_PATH := "res://data/story/valgrim_voice.json"
const NAME := "Valgrim"
const EXTS := ["ogg", "wav", "mp3"]
## Which of his supers has a line (it plays as the set piece starts).
const MOVE_LINES := {
	"valgrim_sky_splitter": "valgrim_sky_splitter",
	"valgrim_thunder_rain": "valgrim_thunder_rain",
	"valgrim_godfall": "valgrim_godfall",
	"valgrim_storms_end": "valgrim_storms_end",
}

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


## The line as the dialogue box shows it: "Valgrim: [stern] words" (the tag picks his portrait face).
static func dialog_line(id: String) -> String:
	var e: Dictionary = lines().get(id, {})
	var face := str(e.get("face", ""))
	return "%s: %s%s" % [str(e.get("speaker", NAME)), "[%s] " % face if face != "" else "", text(id)]


## The owner's recording of a line, or null while it isn't in yet.
static func stream(id: String) -> AudioStream:
	for ext: String in EXTS:
		var p := "res://assets/voice/valgrim/%s.%s" % [id, ext]
		if ResourceLoader.exists(p):
			return load(p)
	for ext: String in EXTS:
		var u := "user://voice/valgrim/%s.%s" % [id, ext]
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
		_player.name = "ValgrimVoice"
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


## Says one of his lines in a scene: plays the recording (if it's in) and shows his words with his portrait.
static func speak(main: Node, dialog: DialogueBox, id: String) -> void:
	play(main, id)
	await dialog.say([dialog_line(id)])
	stop()
