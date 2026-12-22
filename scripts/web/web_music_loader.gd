extends Node
## Browser playtest only: the web build ships most music in a second file, index.music.pck, and art and voices the
## game can start without (other heroes' special-move strips, the boss voice recordings) in a third, index.extra.pck,
## so the game starts without waiting for them. This downloads them one after the other in the background and adds
## them to the game. Until the music arrives, Main.music_stream() falls back to the chiptune .wav that
## web/split_presets.py keeps in the main file (battle, town and the jingles), or to silence; until the extra file
## arrives, special moves use the normal attack pose and boss lines show as text only.
## On desktop builds this does nothing.
## web/vercel_build.sh makes the split; the desktop build keeps everything in one file.

## name, a file only that pack holds on the web (to tell whether it's needed), and the Main method to call after.
const PACKS := [
	["index.music.pck", "res://assets/music/battle.mp3", "music_pack_arrived"],
	["index.extra.pck", "res://assets/battle/move_strips/goku_classic_kamehameha.png", ""],
]
const PACK_NAME := "index.music.pck"   # (the first file, kept for older tests and tools)
const PROBE := "res://assets/music/battle.mp3"
## Where a downloaded file is written before it is added to the game. In the browser this is memory only
## (the files come again with the page next time), so it never fills the player's saved data.
const SAVE_DIRS := ["/tmp/", "user://"]

var _http: HTTPRequest
var _queue: Array = []
var _now: Array = []


func _ready() -> void:
	for pack: Array in PACKS:
		var url := _pack_url(str(pack[0]))
		if url != "" and not ResourceLoader.exists(str(pack[1])):
			_queue.append([url] + pack)
	_next()


func _next() -> void:
	if _queue.is_empty():
		return
	_now = _queue.pop_front()
	_http = HTTPRequest.new()
	# The whole file comes back in memory and is written out here. HTTPRequest.download_file left nothing on disk
	# in the browser build, so the music file "could not open" and every Flow song stayed silent (Dec 20 2026).
	_http.use_threads = false
	add_child(_http)
	_http.request_completed.connect(_on_done)
	if _http.request(str(_now[0])) != OK:
		push_warning("web packs: could not start the download of %s" % _now[1])
		_http.queue_free()
		_next()


## A file's address: next to index.html in the browser, or from --web-music-url=<url> / --web-extra-url=<url>
## (for tests).
func _pack_url(pack_name: String) -> String:
	var flag := "--web-music-url=" if pack_name == "index.music.pck" else "--web-extra-url="
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(flag):
			return arg.trim_prefix(flag)
	if OS.has_feature("web"):
		return str(JavaScriptBridge.eval("new URL('%s', location.href).href" % pack_name, true))
	return ""


func _on_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_http.queue_free()
	var pack_name := str(_now[1])
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		push_warning("web packs: %s download failed (%d, HTTP %d)" % [pack_name, result, code])
		_next()
		return
	if body.size() < 16 or body.slice(0, 4).get_string_from_ascii() != "GDPC":
		push_warning("web packs: %s isn't a game file (%d bytes)" % [pack_name, body.size()])
		_next()
		return
	var loaded := false
	for dir: String in SAVE_DIRS:
		var path := dir + "humanmon_web_" + pack_name
		if path.begins_with("/"):
			DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f == null:
			continue
		f.store_buffer(body)
		f.close()
		if ProjectSettings.load_resource_pack(path, false):
			loaded = true
			break
		push_warning("web packs: could not open %s at %s (%d bytes)" % [pack_name, path, body.size()])
	if loaded:
		print("web packs: %s loaded (%d MB)" % [pack_name, body.size() >> 20])
		# Swap the stand-ins (the chiptune .wav, or silence) for the real songs: a battle that is on picks its own
		# song again, and the map's song upgrades itself on Atmosphere's next sound check (Main.music()).
		var then := str(_now[3])
		var main := get_tree().root.get_node_or_null("Main")
		if then != "" and main != null and main.has_method(then):
			main.call(then)
	_next()
