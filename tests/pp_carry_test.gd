extends SceneTree
## Move uses (PP) carry from battle to battle in Story Mode, and only healing refills them (Story.PP_KEY,
## owner 2026-12-20). Checks what a long trip without healing does: a team with every move spent still has
## Wild Swing and can finish the battle, SPECIAL MOVES stay spent and say how to get them back, the Arena still
## starts full, a heal refills everything, and an old save with the Pagoda's old key loads cleanly.
## godot --headless --path . -s res://tests/pp_carry_test.gd

var checks := 0
var failures := 0
var db: ContentDB


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", title)


func story_battle(party: Dictionary, enc: String, pp: Dictionary, level := 5) -> BattleState:
	var r := BattleEngine.create_battle(db, party.keys(), enc, {"levels": party, "enemy_level": level, "story": true,
		"seed": 7, "specials": [], "bag": {}, "pp": pp})
	check(r["state"] != null, "story battle starts: %s" % str(r["errors"]))
	return r["state"]


## Plays a battle to its end with whatever the hero can do (first enabled move, else Wild Swing).
func play_out(s: BattleState, max_turns := 200) -> int:
	var turns := 0
	while s.result == "" and turns < max_turns:
		turns += 1
		if s.phase == "replace":
			for f: Fighter in s.teams[0]:
				if f.alive() and f.index != s.active[0]:
					BattleEngine.choose_replacement(s, f.index)
					break
			continue
		var opts := BattleEngine.move_options(s)
		var pick := ""
		for o: Dictionary in opts:
			if bool(o["enabled"]):
				pick = (o["move"] as MoveDef).id
				break
		if pick == "":
			return -1
		BattleEngine.take_turn(s, {"kind": "move", "move": pick})
	return turns


func run() -> void:
	db = ContentDB.load_default()
	var hero := "iron_man"
	var def := db.get_character(hero)
	var party := {hero: 30}

	# 1. Every regular move spent: Wild Swing is the only FIGHT button and the battle still ends.
	var spent := {}
	for mid in def.moves:
		spent[str(mid)] = 0
	var s := story_battle(party, "first_fight", {hero: spent}, 3)
	var opts := BattleEngine.move_options(s)
	check(opts.size() == 1 and (opts[0]["move"] as MoveDef).id == MoveDef.WILD_SWING and bool(opts[0]["enabled"]),
		"with every move spent, FIGHT offers Wild Swing (no dead end)")
	check(s.pp_carries, "a story battle knows its uses carry over")
	var t := play_out(s)
	check(t > 0 and s.result != "", "a team with every move spent can still finish the battle (%d turns, %s)" % [t, s.result])

	# 2. The uses left are kept after the battle and the next battle starts with them.
	var story := {"party": [hero], "humanmons": {hero: {"level": 30, "xp": 0}}}
	var b := story_battle(party, "first_fight", {}, 3)
	var used := str(b.fighter(0).moves[0])   # one of the four moves it knows
	b.fighter(0).pp[used] = 1
	Story.keep_pp(story, b.teams[0], db)
	check(int(story[Story.PP_KEY][hero][used]) == 1, "uses left are saved after a battle")
	var next := story_battle(party, "first_fight", story[Story.PP_KEY], 3)
	check(int(next.fighter(0).pp[used]) == 1, "the next battle starts with the same uses left")
	Story.clear_party_hp(story)
	check(not story.has(Story.PP_KEY), "healing the team refills every move")

	# 3. SPECIAL MOVES: 1 use, spent until a heal in Story; once per battle in the Arena.
	var arts: Array = db.specials_of(hero)
	if not arts.is_empty():
		var art := str(arts[arts.size() - 1])   # its newest SPECIAL MOVE: the one in its default four
		var high := {hero: 60}
		var st := story_battle(high, "first_fight", {hero: {art: 0}}, 3)
		var reason := BattleEngine.check_action(st, {"kind": "art", "move": art})
		check(reason.contains("Heal your team"), "a spent SPECIAL MOVE in Story says healing brings it back: " + reason)
		var info := ""
		for o: Dictionary in BattleEngine.special_options(st):
			if str(o["id"]) == "arts":
				info = str(o["info"])
		check(not info.contains("once per battle") and info.contains("healing"), "the SPECIAL MOVES button doesn't promise once per battle in Story: " + info)
		var arena: BattleState = BattleEngine.create_battle(db, [hero], "first_fight", {"levels": high, "enemy_level": 3, "seed": 7})["state"]
		check(arena != null and not arena.pp_carries and int(arena.fighter(0).pp.get(art, 0)) == 1, "the Arena starts every SPECIAL MOVE full")
		check(arena != null and BattleEngine.check_action(arena, {"kind": "art", "move": art}) == "", "the Arena's SPECIAL MOVE is usable")
		check(st.clone().pp_carries, "a REWIND copy of the battle keeps the carry-over rule")

	# 4. Old saves: the Pagoda's old key is dropped, the new one is kept and cleaned.
	var old := {"version": 1, "name": "Max", "map": "hopewell_town", "pos": [8, 19], "party": [hero],
		"humanmons": {hero: {"level": 12, "xp": 0}}, "flags": {"has_starter": true},
		"pagoda_pp": {hero: {used: 0}}, Story.PP_KEY: {hero: {used: 2, "not_a_move": 1}, "not_mine": {used: 0}}}
	var clean := Story.clean(old, db)
	check(not clean.has("pagoda_pp"), "an old save's Pagoda uses are dropped")
	check(clean.has(Story.PP_KEY) and clean[Story.PP_KEY].has(hero) and not clean[Story.PP_KEY][hero].has("not_a_move")
		and not clean[Story.PP_KEY].has("not_mine"), "saved uses keep only real moves of your own heroes")
	var bad := Story.clean({"version": 1, "party": [hero], "humanmons": {hero: {"level": 5, "xp": 0}}, Story.PP_KEY: "junk"}, db)
	check(not bad.has(Story.PP_KEY), "a broken uses entry in a save is ignored")

	print("PP CARRY: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
