extends SceneTree
## Rules for three Kogane extras, without screens (tests/pagoda_live.gd plays them on the real screens):
##   - the Kogane Inn's rest (WorldTime.rest): by day until night, at night until morning
##   - the team check at the Pagoda door (Pagoda.team_warnings)
##   - the Kogane Dojo's daily paid spar (DojoSpar), and that its marks survive a save
## Run: godot --headless --path . -s res://tests/kogane_extras_test.gd

var checks := 0
var failures := 0


func _initialize() -> void:
	var content := ContentDB.new()
	content.load_files(ContentDB.DEFAULT_FILES)
	_check(content.is_valid(), "content loads")
	_inn()
	_door(content)
	_dojo(content)
	print("KOGANE EXTRAS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", what)


func _inn() -> void:
	var game := {"clock": "game"}
	# [clock now, expected target, clock after, day after]  (day starts at 1)
	for c in [[12 * 60, "night", WorldTime.REST_NIGHT, 1], [8 * 60, "night", WorldTime.REST_NIGHT, 1],
			[18 * 60, "night", WorldTime.REST_NIGHT, 1], [19 * 60, "morning", WorldTime.REST_MORNING, 2],
			[22 * 60, "morning", WorldTime.REST_MORNING, 2], [3 * 60, "morning", WorldTime.REST_MORNING, 1],
			[6 * 60 + 30, "night", WorldTime.REST_NIGHT, 1]]:
		var s := {"clock": float(c[0]), "day": 1}
		var got := WorldTime.rest(s, game)
		_check(got == c[1] and is_equal_approx(float(s["clock"]), float(c[2])) and int(s["day"]) == c[3],
			"resting at %s sleeps until %s (day %d), got %s at %s day %d" % [WorldTime.clock_text(c[0]), c[1], c[3], got, WorldTime.clock_text(float(s["clock"])), int(s["day"])])
	_check(WorldTime.night_amount(WorldTime.REST_NIGHT) == 1.0 and WorldTime.night_amount(WorldTime.REST_MORNING) == 0.0, "you wake in full dark or full daylight")
	for m in ["pc", "day"]:
		var s := {"clock": 600.0, "day": 4}
		_check(WorldTime.rest(s, {"clock": m}) == "" and s["clock"] == 600.0 and s["day"] == 4, "on the %s clock a rest leaves the time alone" % m)
	var text := StoryText.load_file()
	for t: Dictionary in (text.section("npcs")["kogane_innkeeper"] as Dictionary)["talk"]:
		var lines: Dictionary = t.get("rest_lines", {})
		_check(t.get("event", "") == "inn_rest" and lines.has("night") and lines.has("morning") and lines.has("rest") and not t.get("decline_lines", []).is_empty(),
			"every innkeeper greeting offers the rest, with lines for night, morning, a plain rest and NO")


func _door(content: ContentDB) -> void:
	var s := Story.new_story("T")
	Story.give_starter(s, "iron_man")
	_check(str(Pagoda.team_warnings(s, content)) == str(["small", "low"]), "a lone Lv 5 starter: too few heroes and too weak")
	(s["humanmons"]["iron_man"] as Dictionary)["level"] = 13
	_check(str(Pagoda.team_warnings(s, content)) == str(["small"]), "a lone Lv 13 starter: too few heroes")
	Story.add_caught(s, "batman", 12, 30)
	Story.add_caught(s, "flash", 12, 30)
	var stones := {}
	for id in s["party"]:
		stones[content.get_character(id).stone] = true
	_check(stones.size() > 1, "test team: Iron Man, Batman and Flash are more than one Stone")
	_check(Pagoda.team_warnings(s, content).is_empty(), "three mixed heroes at Lv 12-13: no warning")
	(s["humanmons"]["iron_man"] as Dictionary)["level"] = 10
	(s["humanmons"]["batman"] as Dictionary)["level"] = 10
	(s["humanmons"]["flash"] as Dictionary)["level"] = 10
	_check(str(Pagoda.team_warnings(s, content)) == str(["low"]), "strongest hero Lv 10 against a Lv 12 guardian: train first")
	(s["humanmons"]["flash"] as Dictionary)["level"] = 11
	_check(Pagoda.team_warnings(s, content).is_empty(), "Lv 11 is close enough (one below the first guardian)")
	var mono := Story.new_story("M")
	var same: Array = []
	var first_stone := ""
	for id: String in content.characters:
		var d: CharacterDef = content.characters[id]
		if d.kind != "humanmon" or d.stone == "":
			continue
		if first_stone == "":
			first_stone = d.stone
		if d.stone == first_stone and same.size() < 3:
			same.append(id)
	for id in same:
		Story.add_caught(mono, id, 14, 30)
	_check(same.size() == 3 and str(Pagoda.team_warnings(mono, content)) == str(["one_stone"]), "three heroes of one Stone (%s): warned about the colour" % first_stone)
	var lines := Pagoda.team_warning_lines(["small", "one_stone", "low"])
	_check(lines.size() == 4 and str(lines[0]) == Pagoda.TEAM_WARN_HEAD and str(lines[3]).contains("Lv %d" % int(Pagoda.FLOORS[0]["level"])), "the charm reads its heading, then one line per warning")
	_check(Pagoda.team_warning_lines([]).is_empty(), "nothing to say for a ready team")


func _dojo(content: ContentDB) -> void:
	var game := {"clock": "game"}
	var a := "kogane_dojo_student_a"
	var b := "kogane_dojo_student_b"
	var s := Story.new_story("D")
	Story.give_starter(s, "iron_man")
	s["day"] = 3
	_check(not DojoSpar.ready(s, game, a), "no rematch before the first win")
	Story.set_flag(s, "kogane_dojo_aki_won")
	_check(DojoSpar.ready(s, game, a) and not DojoSpar.ready(s, game, b), "after beating Aki, Aki (only) will spar again")
	_check(DojoSpar.level(s, a) == 11 and DojoSpar.level(s, b) == 12, "never below the first match's level (11 / 12)")
	(s["humanmons"]["iron_man"] as Dictionary)["level"] = 18
	_check(DojoSpar.level(s, a) == 18 and DojoSpar.level(s, b) == 19, "Aki matches your strongest hero, Jo one above")
	(s["humanmons"]["iron_man"] as Dictionary)["level"] = 50
	_check(DojoSpar.level(s, b) == DojoSpar.MAX_LEVEL, "at most Lv %d" % DojoSpar.MAX_LEVEL)
	(s["humanmons"]["iron_man"] as Dictionary)["level"] = 13
	s["money"] = 99
	_check(not DojoSpar.pay(s, game, a) and Story.money(s) == 99 and DojoSpar.ready(s, game, a), "G99 can't pay the entry, and nothing changes")
	s["money"] = 300
	_check(DojoSpar.pay(s, game, a) and Story.money(s) == 200 and not DojoSpar.ready(s, game, a), "paying uses up today's spar")
	_check(not DojoSpar.pay(s, game, a) and Story.money(s) == 200, "no second spar the same day")
	s["day"] = 4
	_check(DojoSpar.ready(s, game, a), "a new day, a new spar")
	_check(DojoSpar.day_key(s, {"clock": "pc"}) == Time.get_date_string_from_system(), "on the PC clock a day is today's date")
	# the numbers: a win nets one Small Potion; a day of both spars stays far below a big prize
	var potion := ShopScreen.price_of("small_potion")
	_check(DojoSpar.PURSE - DojoSpar.FEE == potion, "a win nets G%d, one Small Potion" % potion)
	_check(2 * (DojoSpar.PURSE - DojoSpar.FEE) < 240, "both spars in a day pay less than one first-time trainer win")
	var xp := Progression.BASE_XP * 13 / 7 * Progression.TRAINER_XP_PERCENT / 100
	_check(xp * 3 >= Progression.xp_to_next(13) and xp * 2 <= Progression.xp_to_next(13) + 20, "a Lv 13 spar is worth about half a level (%d of %d XP)" % [xp, Progression.xp_to_next(13)])
	# the marks survive a save (and junk in them doesn't)
	var saved := s.duplicate(true)
	(saved["dojo_spar"] as Dictionary)["someone_else"] = "day 1"
	(saved["dojo_spar"] as Dictionary)[b] = 7
	var loaded := Story.clean(JSON.parse_string(JSON.stringify(saved)), content)
	_check((loaded.get("dojo_spar", {}) as Dictionary) == {a: "day 3"}, "the save keeps the students' marks and drops anything else")
	var text := StoryText.load_file()
	for id in [a, b]:
		var spar: Dictionary = (text.section("npcs")[id] as Dictionary).get("spar", {})
		_check(not spar.get("done_today", []).is_empty() and not spar.get("no_money", []).is_empty(), id + " has lines for 'tomorrow' and 'no money'")
