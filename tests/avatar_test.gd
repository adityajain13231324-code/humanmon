extends SceneTree
## The Custom Hero (title menu -> Custom Hero), without opening a window:
##   - every part in assets/avatar/parts.json is there, and every choice paints all three views
##   - the game paints a look exactly like tools/preview_avatar.py (tests/avatar_ref/, remade with
##     `python tools/preview_avatar.py --refs`)
##   - looks are cleaned (bad saves or bad data from another player can't break anything) and survive a save
##   - only the player's pictures change: a story without a Custom Hero is exactly as before
##   - the creator screen and the main menu path: Custom Hero -> START STORY -> name -> the story as that hero
## Run: godot --headless --path . -s res://tests/avatar_test.gd

const BOOT := preload("res://scenes/boot/main.tscn")

var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", what)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	_manifest()
	_matches_preview()
	_every_choice()
	_cleaning()
	var content := ContentDB.new()
	content.load_files(ContentDB.DEFAULT_FILES)
	_check(content.is_valid(), "content loads")
	_saves(content)
	_usual_hero()
	await _creator()
	await _menu_path()
	AvatarPainter.set_active({})
	print("AVATAR: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _manifest() -> void:
	var man := AvatarLook.manifest()
	_check(not man.is_empty(), "assets/avatar/parts.json loads")
	_check(AvatarLook.slots().size() >= 14, "at least 14 things to change (got %d)" % AvatarLook.slots().size())
	var options := 0
	for s: Dictionary in AvatarLook.slots():
		options += (s.get("options", []) as Array).size()
	_check(options >= 90, "lots of choices: %d" % options)
	var missing := []
	for p: Dictionary in man.get("parts", []):
		if not ResourceLoader.exists(AvatarPainter.DIR + str(p["file"])):
			missing.append(p["file"])
	_check(missing.is_empty(), "every part picture is in assets/avatar (missing: %s)" % [missing.slice(0, 5)])
	var d := AvatarLook.default_look()
	_check(d.get("hair") == "spiky" and d.get("top") == "hoodie" and (d["colors"] as Dictionary).get("top") == "3c78d8",
		"the starting look is the usual hero: spiky brown hair, blue hoodie")


func _ref(name: String) -> Image:
	return Image.load_from_file(ProjectSettings.globalize_path("res://tests/avatar_ref/" + name))


func _same(a: Image, b: Image) -> int:
	if a == null or b == null or a.get_size() != b.get_size():
		return -1
	a.convert(Image.FORMAT_RGBA8)
	b.convert(Image.FORMAT_RGBA8)
	var da := a.get_data()
	var db := b.get_data()
	var diff := 0
	for i in range(0, da.size(), 4):
		if da[i + 3] == 0 and db[i + 3] == 0:
			continue
		if da[i] != db[i] or da[i + 1] != db[i + 1] or da[i + 2] != db[i + 2] or da[i + 3] != db[i + 3]:
			diff += 1
	return diff


func _matches_preview() -> void:
	var f := FileAccess.open("res://tests/avatar_ref/looks.json", FileAccess.READ)
	_check(f != null, "reference looks are there")
	if f == null:
		return
	var looks: Array = JSON.parse_string(f.get_as_text())
	for i in looks.size():
		var lk := AvatarLook.clean(looks[i])
		for c in [["walk", false, "", "walk"], ["walk", true, "", "walk_plain"], ["portrait", false, "", "portrait"],
				["portrait", false, "startled", "portrait_startled"], ["summon", false, "", "summon"]]:
			var got := AvatarPainter.compose(lk, str(c[0]), bool(c[1]), str(c[2]))
			var diff := _same(got, _ref("look%d_%s.png" % [i, c[3]]))
			_check(diff == 0, "look %d %s painted like the preview (%d pixels differ)" % [i, c[3], diff])


func _every_choice() -> void:
	var sizes := {"walk": Vector2i(96, 192), "portrait": Vector2i(64, 64), "summon": Vector2i(640, 160)}
	var bad := []
	for s: Dictionary in AvatarLook.slots():
		for o: Dictionary in s.get("options", []):
			var lk := AvatarLook.default_look()
			lk[s["id"]] = o["id"]
			for v in sizes:
				var img := AvatarPainter.compose(lk, v)
				if img.get_size() != sizes[v] or img.get_used_rect().size.x < 8:
					bad.append("%s=%s (%s)" % [s["id"], o["id"], v])
	_check(bad.is_empty(), "every choice paints the map sprite, the face and the battle pose: %s" % [bad.slice(0, 6)])
	var d := AvatarLook.default_look()
	var with_g := AvatarPainter.compose(d, "walk")
	var plain := AvatarPainter.compose(d, "walk", true)
	_check(_same(with_g, plain) > 0, "the opening shows the hero without the gauntlet")
	var startled := AvatarPainter.compose(d, "portrait", false, "startled")
	_check(_same(startled, AvatarPainter.compose(d, "portrait")) > 0, "a startled face for [startled] lines")
	# each frame of the map sheet keeps its figure inside its own 32x48 cell (nothing spills into the next pose)
	for slot_id in ["hair", "acc", "hat"]:
		for id in AvatarLook.option_ids(slot_id):
			var lk := AvatarLook.default_look()
			lk[slot_id] = id
			lk["build"] = "sturdy"
			var img := AvatarPainter.compose(lk, "walk")
			for r in 4:
				for c in 3:
					var used := img.get_region(Rect2i(c * 32, r * 48, 32, 48)).get_used_rect()
					if used.size.x < 10 or used.size.y < 30:
						bad.append("%s=%s frame %d,%d" % [slot_id, id, c, r])
	_check(bad.is_empty(), "every walking frame has a whole figure: %s" % [bad.slice(0, 6)])
	var t0 := Time.get_ticks_msec()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 6:
		AvatarPainter.compose(AvatarLook.random_look(rng), "walk")
	var ms := Time.get_ticks_msec() - t0
	_check(ms < 3000, "painting a map sprite is quick (%d ms for six)" % ms)


func _cleaning() -> void:
	_check(AvatarLook.clean(null).is_empty() and AvatarLook.clean("hair").is_empty(), "nothing in, nothing out")
	var junk := {"hair": "laser_eyes", "top": 42, "build": "giant", "colors": {"hair": "zzzzzz", "top": "#ff0000", "skin": "ABCDEF", "nope": "123456"}, "extra_key": "x"}
	var c := AvatarLook.clean(junk)
	_check(c["hair"] == "spiky" and c["top"] == "hoodie" and c["build"] == "average", "unknown parts fall back to the usual hero's")
	_check((c["colors"] as Dictionary)["skin"] == "abcdef" and (c["colors"] as Dictionary)["hair"] == "6a4028"
		and (c["colors"] as Dictionary)["top"] == "3c78d8" and not (c["colors"] as Dictionary).has("nope") and not c.has("extra_key"),
		"only real colors are kept")
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var a := AvatarLook.random_look(rng)
	rng.seed = 2026
	var b := AvatarLook.random_look(rng)
	_check(a == b and AvatarLook.clean(a) == a, "RANDOM makes a valid hero, the same one for the same seed")
	var wire := AvatarLook.to_wire(a)
	_check(AvatarLook.from_wire(wire) == a and wire.length() < 700, "a look fits in one short message for another player (%d chars)" % wire.length())
	_check(AvatarLook.from_wire("x".repeat(5000)) == AvatarLook.default_look() and AvatarLook.from_wire("[1,2]") == AvatarLook.default_look(),
		"bad messages from another player give the usual hero")
	var lk := AvatarLook.default_look()
	AvatarLook.cycle(lk, "hair", -1)
	_check(lk["hair"] == AvatarLook.option_ids("hair")[-1], "LEFT on the first hair wraps round to the last")


func _saves(content: ContentDB) -> void:
	var plain := Story.new_story("Ren")
	_check(not plain.has("avatar") and not Story.clean(plain, content).has("avatar"), "a normal story has no Custom Hero")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var lk := AvatarLook.random_look(rng)
	var s := Story.new_story("Ren")
	s["avatar"] = lk
	var back := Story.clean(JSON.parse_string(JSON.stringify(s)), content)
	_check(back.get("avatar") == lk, "the Custom Hero survives a save and load")
	var cleaned_plain := Story.clean(plain, content)
	var cleaned_custom := back.duplicate(true)
	cleaned_custom.erase("avatar")
	_check(cleaned_custom == cleaned_plain, "a Custom Hero story is the same story apart from the look")
	s["avatar"] = {"hair": "<script>", "colors": "red"}
	_check(Story.clean(s, content).get("avatar") == AvatarLook.default_look(), "a broken look in a save turns into the usual hero")


func _usual_hero() -> void:
	AvatarPainter.set_active({})
	_check(not AvatarPainter.has_custom() and AvatarPainter.player_walk().resource_path == AvatarPainter.PLAYER_WALK
		and AvatarPainter.player_walk(true).resource_path == AvatarPainter.PLAYER_PLAIN, "no Custom Hero: the usual map sprite")
	_check(AvatarPainter.player_portrait() == null, "no Custom Hero: the usual face from assets/portraits")
	_check(AvatarPainter.player_summon() != null and AvatarPainter.player_summon().resource_path == AvatarPainter.PLAYER_SUMMON, "no Custom Hero: the usual battle intro")
	var lk := AvatarLook.default_look()
	lk["hair"] = "afro"
	AvatarPainter.set_active(lk)
	var walk := AvatarPainter.player_walk()
	_check(walk is ImageTexture and walk.get_size() == Vector2(96, 192), "a Custom Hero walks with their own 96x192 sheet")
	_check(AvatarPainter.player_portrait("startled").get_size() == Vector2(64, 64), "and has their own face")
	_check(AvatarPainter.player_summon().get_size() == Vector2(640, 160), "and their own battle intro strip")
	_check(AvatarPainter.player_walk() == walk, "the same look is painted once and reused")
	AvatarPainter.set_active({})


func _creator() -> void:
	var c := CharacterCreator.new()
	root.add_child(c)
	await _frames(3)
	_check(c.rows.size() == AvatarLook.slots().size() and c.rows[0].has_focus(), "one row per part, the first one focused")
	var before := str(c.look["hair"])
	c.change("hair", 1)
	_check(str(c.look["hair"]) != before, "RIGHT changes the hair")
	c.set_channel("top", Color("d84040"))
	_check((c.look["colors"] as Dictionary)["top"] == "d84040", "a swatch colors the top")
	var hair_row := AvatarLook.slots().map(func(s): return s["id"]).find("hair")
	c.rows[hair_row].grab_focus()
	await _frames(2)
	_check(c.swatches.size() > 10, "the hair row offers colors (%d swatches)" % c.swatches.size())
	var got := []
	c.finished.connect(func(look: Dictionary): got.append(look))
	c.bottom[-1].pressed.emit()
	_check(got.size() == 1 and got[0] == AvatarLook.clean(c.look), "START STORY hands over the finished look")
	c.queue_free()
	await _frames(2)


func _menu_path() -> void:
	var path := "user://avatar-test-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var main: Node = BOOT.instantiate()
	main.set("save_path", path)
	root.add_child(main)
	await _frames(8)
	var title := main.get("current") as TitleMenu
	var names := []
	if title != null:
		for b in title.buttons:
			names.append(b.text)
	_check(names.has("Custom Hero"), "the title menu has Custom Hero: %s" % [names])
	main.call("show_character_creator")
	await _frames(4)
	_check(main.get("current") is CharacterCreator, "Custom Hero opens the creator")
	var lk := AvatarLook.default_look()
	lk["hair"] = "twintails"
	(lk["colors"] as Dictionary)["hair"] = "f06a9a"
	main.call("start_custom_story", lk)
	await _frames(4)
	_check(main.get("current") is StoryIntro and AvatarPainter.has_custom(), "START STORY goes to name entry as the new hero")
	main.call("begin_story", "Mika")
	await _frames(6)
	var story: Dictionary = (main.get("progress") as Dictionary).get("story", {})
	_check(story.get("avatar") == AvatarLook.clean(lk) and story.get("name") == "Mika", "the new story keeps the hero's look")
	var ow := main.get("current") as OverworldScreen
	_check(ow != null and ow.player.sprite.texture is ImageTexture, "the hero walks the map as themselves")
	main.call("show_launch")
	await _frames(4)
	_check(not AvatarPainter.has_custom(), "back at the title the usual hero is restored")
	main.call("show_overworld")
	await _frames(6)
	ow = main.get("current") as OverworldScreen
	_check(ow != null and ow.player.sprite.texture is ImageTexture and AvatarPainter.active == AvatarLook.clean(lk), "Continue Story brings the Custom Hero back")
	main.call("show_launch")
	await _frames(4)
	main.queue_free()
	await _frames(3)
	for suffix in ["", ".story-previous.json", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
