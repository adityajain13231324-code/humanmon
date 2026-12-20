extends Node
## Browser playtest only: the web build ships most music in a second file, index.music.pck, so the
## game starts without waiting for ~45 MB of songs. This downloads that file in the background and
## adds it to the game. Until it arrives, Main.music_stream() falls back to the chiptune .wav that
## web/split_presets.py keeps in the main file (battle, town and the jingles), or to silence.
## On desktop builds this does nothing.
## web/vercel_build.sh makes the split; the desktop build keeps every song in one file.

const PACK_NAME := "index.music.pck"
const PROBE := "res://assets/music/battle.mp3"   # a song that only the music file holds on the web
## Where the downloaded file is written before it is added to the game. In the browser this is memory only
## (the songs come again with the page next time), so it never fills the player's saved data.
const SAVE_PATHS := ["/tmp/humanmon_web_music.pck", "user://web_music.pck"]

var _http: HTTPRequest


func _ready() -> void:
	var url := _pack_url()
	if url == "" or ResourceLoader.exists(PROBE):
		return
	_http = HTTPRequest.new()
	# The whole file comes back in memory and is written out here. HTTPRequest.download_file left nothing on disk
	# in the browser build, so the music file "could not open" and every Flow song stayed silent (Dec 20 2026).
	_http.use_threads = false
	add_child(_http)
	_http.request_completed.connect(_on_done)
	if _http.request(url) != OK:
		push_warning("web music: could not start the download")


## The music file's address: next to index.html in the browser, or from --web-music-url=<url> (for tests).
func _pack_url() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--web-music-url="):
			return arg.trim_prefix("--web-music-url=")
	if OS.has_feature("web"):
		return str(JavaScriptBridge.eval("new URL('%s', location.href).href" % PACK_NAME, true))
	return ""


func _on_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_http.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		push_warning("web music: download failed (%d, HTTP %d)" % [result, code])
		return
	if body.size() < 16 or body.slice(0, 4).get_string_from_ascii() != "GDPC":
		push_warning("web music: the download isn't a music file (%d bytes)" % body.size())
		return
	var loaded := false
	for path: String in SAVE_PATHS:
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
		push_warning("web music: could not open the music file at %s (%d bytes)" % [path, body.size()])
	if not loaded:
		return
	print("web music: loaded (%d MB)" % (body.size() >> 20))
	# Swap the stand-ins (the chiptune .wav, or silence) for the real songs: a battle that is on picks its own song
	# again, and the map's song upgrades itself on Atmosphere's next sound check (Main.music()).
	var main := get_tree().root.get_node_or_null("Main")
	if main != null and main.has_method("music_pack_arrived"):
		main.call("music_pack_arrived")
