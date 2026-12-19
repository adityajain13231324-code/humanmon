extends Node
## Browser playtest only: the web build ships most music in a second file, index.music.pck, so the
## game starts without waiting for ~45 MB of songs. This downloads that file in the background and
## adds it to the game. Until it arrives, Main.music_stream() falls back to the chiptune .wav or
## silence, as it already does for a song that isn't there. On desktop builds this does nothing.
## web/vercel_build.sh makes the split; the desktop build keeps every song in one file.

const PACK_NAME := "index.music.pck"
const PROBE := "res://assets/music/battle.mp3"   # a song that only the music file holds on the web
const SAVE_PATH := "user://web_music.pck"

var _http: HTTPRequest


func _ready() -> void:
	var url := _pack_url()
	if url == "" or ResourceLoader.exists(PROBE):
		return
	_http = HTTPRequest.new()
	_http.download_file = SAVE_PATH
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


func _on_done(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_http.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		push_warning("web music: download failed (%d, HTTP %d)" % [result, code])
		return
	if not ProjectSettings.load_resource_pack(SAVE_PATH, false):
		push_warning("web music: could not open the music file")
		return
	print("web music: loaded")
	# Swap the stand-in tune for the real song if one is playing now.
	var main := get_tree().root.get_node_or_null("Main")
	if main != null and str(main.get("music_now")) != "" and main.has_method("_start_music"):
		var player = main.get("_music")
		if player == null or not (player.stream is AudioStreamOggVorbis or player.stream is AudioStreamMP3):
			main.call("_start_music", main.get("music_now"))
