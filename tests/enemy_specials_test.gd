extends SceneTree
## Enemy SPECIAL MOVES (owner, 2026-12-20): Jun shows the first one in his first fight, then trainer heroes
## sometimes use theirs (1 use each). godot --headless --path . -s res://tests/enemy_specials_test.gd
var failures := 0
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", message)


func _run() -> void:
	var content := ContentDB.load_default()
	_check(content != null, "content loads")
	# Jun's lesson
	var opts := {"story": true, "levels": {"iron_man": 6}, "enemy_level": 6, "tutorial": "transform", "special_lesson": true, "seed": 3}
	var r := BattleEngine.create_battle(content, ["iron_man"], "rival_jun_1_vs_iron_man", opts)
	var s: BattleState = r["state"]
	var jun: Fighter = s.fighter(1)
	var art := str(content.specials_of(jun.def.id)[0])
	_check(s.special_lesson and jun.arts == [art] and int(jun.pp[art]) == 1, "Jun's lead knows its first SPECIAL MOVE at Lv 6, 1 use")
	_check(str(BattleEngine.enemy_action(s).get("move", "")) != art, "turn 1: he doesn't open with it")
	var used_turn := -1
	var lesson_said := false
	var uses := 0
	for t in 12:
		if s.result != "":
			break
		var me := s.fighter(0)
		var hp_before := me.hp
		var ev := BattleEngine.take_turn(s, {"kind": "move", "move": str(me.moves[0])})
		for e: Dictionary in ev:
			if str(e["type"]) == "move" and int(e.get("side", 0)) == 1 and str(e.get("move", "")) == art:
				uses += 1
				if used_turn < 0:
					used_turn = s.turn - 1
					_check(hp_before - me.hp <= me.max_hp * BattleEngine.SPECIAL_LESSON_HIT / 100 + 1, "his lesson special holds back")
			if str(e["type"]) == "special_lesson":
				lesson_said = true
		if s.result == "" and s.phase == "replace":
			BattleEngine.choose_replacement(s, BattleEngine.auto_replacement(s))
	_check(used_turn == BattleEngine.SPECIAL_LESSON_TURN, "Jun uses it on turn %d (was %d)" % [BattleEngine.SPECIAL_LESSON_TURN, used_turn])
	_check(lesson_said, "Jun explains it right after")
	_check(uses == 1, "only once: 1 use (used %d times)" % uses)
	# No lesson, no enemy specials before Jun
	var plain: BattleState = BattleEngine.create_battle(content, ["iron_man"], "rival_jun_1_vs_iron_man", {"story": true, "levels": {"iron_man": 20}, "enemy_level": 20})["state"]
	_check(not plain.enemy_specials and plain.fighter(1).arts.is_empty(), "before Jun's lesson enemies have no SPECIAL MOVES")
	# After the lesson: trainer heroes know theirs by level and use each at most once
	var used_total := 0
	var battles_with_use := 0
	for seed in 20:
		var b: BattleState = BattleEngine.create_battle(content, ["thor", "iron_man"], "rival_jun_1_vs_thor",
				{"story": true, "levels": {"thor": 20, "iron_man": 20}, "enemy_level": 16, "enemy_specials": true, "seed": seed})["state"]
		if seed == 0:
			_check(b.fighter(1).arts.size() == 1 and b.fighter(1).moves.size() + b.fighter(1).arts.size() == Progression.MOVE_SLOTS,
				"a Lv 16 enemy hero carries four moves, its newest SPECIAL MOVE among them (the four-move rule)")
		var counts := {}
		for t in 40:
			if b.result != "":
				break
			if b.phase == "replace":
				BattleEngine.choose_replacement(b, BattleEngine.auto_replacement(b))
				continue
			var ev := BattleEngine.take_turn(b, BattleEngine.auto_action(b))
			for e: Dictionary in ev:
				if str(e["type"]) == "move" and int(e.get("side", 0)) == 1 and BattleEngine.is_art(str(e.get("move", ""))):
					var key := str(e["uid"]) + str(e["move"])
					counts[key] = int(counts.get(key, 0)) + 1
		for k in counts:
			_check(int(counts[k]) == 1, "each enemy SPECIAL MOVE is used at most once (%s: %d)" % [k, counts[k]])
			used_total += 1
		if not counts.is_empty():
			battles_with_use += 1
	_check(battles_with_use >= 5, "enemies use specials in a fair share of battles (%d of 20)" % battles_with_use)
	_check(battles_with_use < 20 or used_total > 0, "sanity")
	# Wild heroes never get them
	var wild: BattleState = BattleEngine.create_battle(content, ["thor"], "", {"wild": "loki", "levels": {"thor": 20}, "enemy_level": 20, "enemy_specials": true})["state"]
	_check(wild != null and wild.fighter(1).arts.is_empty(), "wild heroes never use SPECIAL MOVES")
	print("ENEMY SPECIALS: %d checks, %d failures (enemy specials used in %d of 20 battles, %d uses of 80 possible)" % [checks, failures, battles_with_use, used_total])
	quit(1 if failures > 0 else 0)
