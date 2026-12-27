extends Node
## Browser playtest only: the web build ships the early game's songs and the weather sounds in index.music.pck
## (loaded first), later chapters' art and other heroes' battle sheets in index.world.pck, later chapters' songs and
## place sounds in index.music2.pck, and art and voices the
## game can start without (other heroes' special-move strips, the boss voice recordings) in a last one, index.extra.pck,
## so the game starts without waiting for them. This downloads them one after the other in the background and adds
## them to the game. Until the music arrives, Main.music_stream() falls back to the chiptune .wav that
## web/split_presets.py keeps in the main file (battle, town and the jingles), or to silence; until the extra file
## arrives, special moves use the normal attack pose and boss lines show as text only.
## On desktop builds this does nothing.
## web/vercel_build.sh makes the split; the desktop build keeps everything in one file.

## name, a file only that pack holds on the web (to tell whether it's needed), and the Main method to call after.
## index.world.pck (Dec 22 2026): later chapters' art, other heroes' battle sheets, the ULTIMATE bursts. Its probe is
## the first file in data/web_deferred.json (written by web/split_presets.py; only the web build has it).
## Since Dec 23 2026 the songs come in two files: index.music.pck (what the start of the game plays: the menu, the
## opening, Hopewell, Route 1, the shared battle song, Goku's spar, jingles, weather) comes FIRST, because when it
## waited behind the world file the first fights played the chiptune stand-ins and swapped songs mid-fight. The later
## chapters' songs (index.music2.pck, probe from data/web_deferred.json) come after the world file.
## Since Dec 27 2026 the title song is out of the main file (a shorter first loading screen) and comes first of all, in
## the small index.title.pck: the title screen is quiet for a moment until it is in (the browser only plays sound after
## the first click or key press anyway), then Main.music_pack_arrived() starts it.
## Since Dec 27 2026 the art of the maps and battles waits in index.early.pck, fetched right after the title song, so the
## first download (the loading screen before the title) holds only what the title, options and opening use. Main waits
## for it before it shows a map or a fight (Main.when_web_ready(), Main.show_overworld()).
const PACKS := [
	["index.title.pck", "", "music_pack_arrived"],
	["index.early.pck", "", "world_pack_arrived"],
	["index.music.pck", "res://assets/music/battle.mp3", "music_pack_arrived"],
	["index.world.pck", "", "world_pack_arrived"],
	["index.music2.pck", "", "music_pack_arrived"],
	["index.extra.pck", "res://assets/battle/move_strips/goku_classic_kamehameha.png", ""],
]
## How much of a download is read each frame. Godot's default (64 KB) capped a download at about 4 MB a second at 60
## frames a second (less in a busy battle), so the 50 MB of songs took 15-30 s even on a fast line.
const CHUNK := 4 << 20
const DEFERRED_PATH := "res://data/web_deferred.json"
## How long Main.show_overworld() waits for a map's pictures before it opens the map anyway.
const WAIT_MOST := 120.0

signal pack_done(pack_name: String, loaded: bool)

var _deferred := {}       # res:// path -> pack name, for files that arrive later on the web
var _done := {}           # pack name -> true once it loaded or failed
const PACK_NAME := "index.music.pck"   # (the first file, kept for older tests and tools)
const PROBE := "res://assets/music/battle.mp3"
## Where a downloaded file is written before it is added to the game. In the browser this is memory only
## (the files come again with the page next time), so it never fills the player's saved data.
const SAVE_DIRS := ["/tmp/", "user://"]

var _http: HTTPRequest
## How many times a download is tried before the game goes on without that file.
const TRIES := 3
var _tries := {}
var _queue: Array = []
var _now: Array = []


func _ready() -> void:
	_read_deferred()
	for pack: Array in PACKS:
		var url := _pack_url(str(pack[0]))
		var probe := str(pack[1]) if str(pack[1]) != "" else _first_deferred(str(pack[0]))
		if url != "" and probe != "" and not ResourceLoader.exists(probe):
			_queue.append([url] + pack)
		else:
			_done[str(pack[0])] = true
	_next()


func _read_deferred() -> void:
	if not FileAccess.file_exists(DEFERRED_PATH):
		return
	var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(DEFERRED_PATH))
	if not doc is Dictionary:
		return
	for pack_name: String in doc:
		if doc[pack_name] is Array:
			for path in doc[pack_name]:
				_deferred[str(path)] = pack_name


func _first_deferred(pack_name: String) -> String:
	for path: String in _deferred:
		if _deferred[path] == pack_name:
			return path
	return ""


## True while `path` is a file that a pack still downloading will bring (the web build only).
func is_pending(path: String) -> bool:
	var pack_name := str(_deferred.get(path, ""))
	return pack_name != "" and not _done.has(pack_name) and not ResourceLoader.exists(path)


## The ones of these files still on their way.
func pending_of(paths: Array) -> Array:
	return paths.filter(func(p): return is_pending(str(p)))


## Fetches the packs that hold any of these files sooner: right after the title song and the start file, ahead of the
## other waiting packs (a pack already downloading carries on). Main calls it at the start with the saved story's map
## pictures, so someone continuing in a later chapter gets index.world.pck before the early chapters' songs.
func prefer(paths: Array) -> void:
	var want := {}
	for p in paths:
		var pack_name := str(_deferred.get(str(p), ""))
		if pack_name != "":
			want[pack_name] = true
	if want.is_empty():
		return
	var first: Array = []
	var preferred: Array = []
	var rest: Array = []
	for q: Array in _queue:
		if str(q[1]) in ["index.title.pck", "index.early.pck"]:
			first.append(q)
		elif want.has(str(q[1])):
			preferred.append(q)
		else:
			rest.append(q)
	_queue = first + preferred + rest


## True while the pack named `pack_name` is still on its way (the web build only; false once it loaded or failed).
func pack_pending(pack_name: String) -> bool:
	return not _done.has(pack_name)


## Waits until the pack named `pack_name` has loaded or failed (or `most` seconds pass).
func wait_pack(pack_name: String, most := WAIT_MOST) -> void:
	var left := most
	while pack_pending(pack_name) and left > 0.0:
		await get_tree().create_timer(0.25).timeout
		left -= 0.25


## Waits until none of these files is still on its way (or WAIT_MOST seconds pass).
func wait_for(paths: Array, most := WAIT_MOST) -> void:
	var left := most
	while not pending_of(paths).is_empty() and left > 0.0:
		await get_tree().create_timer(0.25).timeout
		left -= 0.25


func _next() -> void:
	if _queue.is_empty():
		return
	_now = _queue.pop_front()
	_http = HTTPRequest.new()
	# The whole file comes back in memory and is written out here. HTTPRequest.download_file left nothing on disk
	# in the browser build, so the music file "could not open" and every Flow song stayed silent (Dec 20 2026).
	_http.use_threads = false
	_http.download_chunk_size = CHUNK
	add_child(_http)
	_http.request_completed.connect(_on_done)
	if _http.request(str(_now[0])) != OK:
		push_warning("web packs: could not start the download of %s" % _now[1])
		_http.queue_free()
		_finish(str(_now[1]), false)


## A file's address: next to index.html in the browser, or from --web-title-url=<url> / --web-early-url=<url> /
## --web-music-url=<url> / --web-music2-url=<url> / --web-world-url=<url> / --web-extra-url=<url> (for tests).
func _pack_url(pack_name: String) -> String:
	var flag: String = {"index.title.pck": "--web-title-url=", "index.early.pck": "--web-early-url=", "index.music.pck": "--web-music-url=", "index.world.pck": "--web-world-url=",
			"index.music2.pck": "--web-music2-url="}.get(pack_name, "--web-extra-url=")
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
		# a dropped connection gets two more tries, a few seconds apart, before the game goes on without the file
		var tries := int(_tries.get(pack_name, 0)) + 1
		_tries[pack_name] = tries
		if tries < TRIES:
			_queue.push_front(_now)
			get_tree().create_timer(2.0 * tries).timeout.connect(_next)
			return
		_finish(pack_name, false)
		return
	if body.size() < 16 or body.slice(0, 4).get_string_from_ascii() != "GDPC":
		push_warning("web packs: %s isn't a game file (%d bytes)" % [pack_name, body.size()])
		_finish(pack_name, false)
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
	_finish(pack_name, loaded)


func _finish(pack_name: String, loaded: bool) -> void:
	_done[pack_name] = true
	pack_done.emit(pack_name, loaded)
	_next()
