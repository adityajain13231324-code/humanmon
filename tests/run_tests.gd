extends SceneTree
## Headless rules tests for the simple 1 vs 1 battle. Run:
##   Godot_v4.7.2-stable_win64.exe --headless --path <project> -s res://tests/run_tests.gd
## Exits with code 1 if any check fails.

var _pass := 0
var _fail := 0
var _current := ""
var _failures: Array[String] = []
var _notes: Array[String] = []

const SIX := ["iron_man", "captain_america", "thor", "spider_man", "edward_elric", "flash"]


func _init() -> void:
	var tests := [
		"t_content_valid", "t_content_rejects_bad_data", "t_stone_chart", "t_damage_math",
		"t_turn_order", "t_switch_first", "t_guard", "t_uses_per_move", "t_knockouts_and_next_enemy",
		"t_replacement_and_defeat", "t_boss_charge", "t_clone_is_separate", "t_determinism",
		"t_every_fight_ends", "t_input_map", "t_sprite_sheets", "t_sound_files",
		"t_transform", "t_items", "t_options_rejected",
	]
	for t in tests:
		_current = t
		call(t)
	print("")
	for n in _notes:
		print("NOTE: " + n)
	print("")
	if _fail == 0:
		print("ALL TESTS PASSED: %d checks in %d tests" % [_pass, tests.size()])
	else:
		print("FAILED: %d of %d checks" % [_fail, _pass + _fail])
		for f in _failures:
			print("  - " + f)
	quit(0 if _fail == 0 else 1)


# ------------------------------------------------------------------ helpers

func check(cond: bool, what: String) -> void:
	if cond:
		_pass += 1
	else:
		_fail += 1
		_failures.append("[%s] %s" % [_current, what])
		printerr("FAIL [%s] %s" % [_current, what])


func eq(actual: Variant, expected: Variant, what: String) -> void:
	check(actual == expected, "%s: expected %s, got %s" % [what, str(expected), str(actual)])


## Default content plus test-only enemies/fights.
func content(extra: Array = []) -> ContentDB:
	var db := ContentDB.new()
	var blobs: Array = [{
		"characters": [
			{"id": "slow_dummy", "name": "Slow Dummy", "kind": "enemy", "stone": "soul", "hp": 500, "atk": 5, "def": 10, "spd": 1, "moves": ["bump"]},
			{"id": "tie_dummy", "name": "Tie Dummy", "kind": "enemy", "stone": "soul", "hp": 500, "atk": 5, "def": 10, "spd": 11, "moves": ["bump"]},
			{"id": "crusher", "name": "Crusher", "kind": "enemy", "stone": "soul", "hp": 500, "atk": 99, "def": 99, "spd": 99, "moves": ["bump"]},
		],
		"encounters": [
			{"id": "t_slow", "name": "t", "enemies": ["slow_dummy"]},
			{"id": "t_tie", "name": "t", "enemies": ["tie_dummy"]},
			{"id": "t_crusher", "name": "t", "enemies": ["crusher"]},
		],
	}]
	blobs.append_array(extra)
	db.load_files(ContentDB.DEFAULT_FILES, blobs)
	return db


func battle(db: ContentDB, party: Array, enc: String) -> BattleState:
	var r := BattleEngine.create_battle(db, party, enc)
	check(r["state"] != null, "battle %s created (%s)" % [enc, str(r["errors"])])
	return r["state"]


func of_type(ev: Array, t: String) -> Array:
	return ev.filter(func(e): return str(e["type"]) == t)


# ------------------------------------------------------------------ tests

func t_content_valid() -> void:
	var db := ContentDB.load_default()
	check(db.is_valid(), "default content is valid: %s" % str(db.errors))
	for id in SIX:
		check(db.characters.has(id), "has %s" % id)
		var c: CharacterDef = db.characters.get(id)
		if c != null:
			eq(c.moves.size(), 4, "%s has 4 moves" % id)
	eq(db.encounter_order.size(), 5, "five fights in the arena")


func t_content_rejects_bad_data() -> void:
	var db := ContentDB.new()
	db.load_files(ContentDB.DEFAULT_FILES, [{
		"moves": [{"id": "bad_power", "name": "Bad", "stone": "soul", "power": 0, "pp": 5, "description": ""},
			{"id": "long_name", "name": "Much Too Long Name", "stone": "soul", "power": 10, "pp": 5, "description": ""}],
		"characters": [{"id": "ghost", "name": "Ghost", "kind": "humanmon", "stone": "soul", "hp": 10, "atk": 1, "def": 1, "spd": 1, "moves": ["nope"]},
			{"id": "lazy_boss", "name": "Lazy", "kind": "boss", "stone": "soul", "hp": 10, "atk": 1, "def": 1, "spd": 1, "moves": ["bump"]},
			{"id": "no_art", "name": "No Art", "kind": "enemy", "stone": "soul", "hp": 10, "atk": 1, "def": 1, "spd": 1, "moves": ["bump"], "sheet": "res://assets/battle/sheets/missing.png"},
			{"id": "shape_enemy", "name": "Shape", "kind": "enemy", "stone": "soul", "hp": 10, "atk": 1, "def": 1, "spd": 1, "moves": ["bump"], "transform_name": "Big Shape"},
			{"id": "bad_art", "name": "Bad Art", "kind": "enemy", "stone": "soul", "hp": 10, "atk": 1, "def": 1, "spd": 1, "moves": ["bump"], "sheet": "assets/sheet.jpg"}],
		"encounters": [{"id": "empty_ref", "name": "x", "enemies": ["nobody"]}],
	}])
	check(not db.is_valid(), "bad data is rejected")
	var all := "\n".join(db.errors)
	check(all.contains("power must be"), "zero power reported")
	check(all.contains("longer than 12"), "long move name reported")
	check(all.contains("unknown move 'nope'"), "unknown move reported")
	check(all.contains("needs 'charge_move'"), "boss without charge move reported")
	check(all.contains("unknown enemy 'nobody'"), "unknown enemy reported")
	check(all.contains("file not found: res://assets/battle/sheets/missing.png"), "missing sprite sheet reported")
	check(all.contains("must be a res://...png path"), "badly written sprite sheet path reported")
	check(all.contains("only Humanmons can have a transform_name"), "enemy with a transform reported")


func t_stone_chart() -> void:
	for a in Stones.WHEEL:
		var s := 0
		var w := 0
		var n := 0
		for d in Stones.WHEEL:
			match Stones.effect(a, d):
				Stones.SUPER: s += 1
				Stones.WEAK: w += 1
				_: n += 1
		check(s == 2 and w == 2 and n == 2, "%s: 2 super / 2 weak / 2 normal (got %d/%d/%d)" % [a, s, w, n])
	for d in Stones.WHEEL:
		var s2 := 0
		for a in Stones.WHEEL:
			if Stones.effect(a, d) == Stones.SUPER:
				s2 += 1
		eq(s2, 2, "%s is hit super-effectively by exactly 2 Stones" % d)
	eq(Stones.effect("soul", "time"), Stones.SUPER, "Soul beats Time")
	eq(Stones.effect("soul", "mind"), Stones.SUPER, "Soul beats Mind")
	eq(Stones.effect("soul", "reality"), Stones.WEAK, "Soul is weak on Reality")
	eq(Stones.effect("soul", "space"), Stones.NORMAL, "Soul vs Space (opposite) is normal")
	eq(Stones.effect("mind", "mind"), Stones.NORMAL, "same Stone is normal")
	for d in Stones.WHEEL:
		eq(Stones.effect("neutral", d), Stones.NORMAL, "plain move vs %s is normal" % d)
	eq(Stones.multiplier(Stones.SUPER), Vector2i(2, 1), "super = x2")
	eq(Stones.multiplier(Stones.WEAK), Vector2i(1, 2), "weak = x0.5")


func t_damage_math() -> void:
	# Laser (Mind 45) by Iron Man (ATK 14) on Smudge (Space, DEF 9): 45*14/9/2 = 35, x2 super, x1.5 same Stone = 105
	eq(int(BattleEngine.compute(45, 14, 9, "mind", "mind", "space", false)["damage"]), 105, "Laser on Smudge")
	# Punch (plain 35): 35*14/9/2 = 27.2 -> 27
	eq(int(BattleEngine.compute(35, 14, 9, "neutral", "mind", "space", false)["damage"]), 27, "Punch on Smudge")
	# Not very effective: Laser on Ink Warden (Soul, DEF 12): 45*14/12/2 = 26.25 x0.5 x1.5 = 19.69 -> 20
	var r := BattleEngine.compute(45, 14, 12, "mind", "mind", "soul", false)
	eq(int(r["damage"]), 20, "Laser on Ink Warden")
	eq(str(r["effect"]), Stones.WEAK, "Mind on Soul is not very effective")
	# Ink Flood (Soul 90) by Warden (ATK 12) on Iron Man (Mind, DEF 10): 54 x2 x1.5 = 162; guarded = 81
	eq(int(BattleEngine.compute(90, 12, 10, "soul", "soul", "mind", false)["damage"]), 162, "Ink Flood on Iron Man")
	eq(int(BattleEngine.compute(90, 12, 10, "soul", "soul", "mind", true)["damage"]), 81, "Guard halves Ink Flood")
	# Exactly .5 rounds up: 35*1/7/2 = 2.5 -> 3
	eq(int(BattleEngine.compute(35, 1, 7, "neutral", "mind", "soul", false)["damage"]), 3, "2.5 rounds up to 3")
	# Always at least 1
	eq(int(BattleEngine.compute(1, 1, 99, "neutral", "mind", "soul", true)["damage"]), 1, "minimum damage is 1")
	check(not bool(BattleEngine.compute(35, 14, 9, "neutral", "neutral", "space", false)["same_stone"]), "plain moves never get the same-Stone bonus")


func t_turn_order() -> void:
	var db := content()
	# Flash (SPD 16) vs slow dummy (SPD 1): Flash first
	var s := battle(db, ["flash"], "t_slow")
	var mv := of_type(BattleEngine.take_turn(s, {"kind": "move", "move": "quick_hit"}), "move")
	eq(int(mv[0]["side"]), 0, "faster Humanmon attacks first")
	# Iron Man (SPD 11) vs Scrawl (SPD 12): Scrawl first
	s = battle(db, ["iron_man"], "blot_pair")
	BattleEngine.take_turn(s, {"kind": "move", "move": "laser"})   # KOs Smudge, Scrawl comes out
	eq(s.fighter(1).def.id, "scrawl_blot", "Scrawl comes out next")
	mv = of_type(BattleEngine.take_turn(s, {"kind": "move", "move": "punch"}), "move")
	eq(int(mv[0]["side"]), 1, "faster enemy attacks first")
	# Tie (SPD 11 vs 11): your Humanmon first
	s = battle(db, ["iron_man"], "t_tie")
	mv = of_type(BattleEngine.take_turn(s, {"kind": "move", "move": "punch"}), "move")
	eq(int(mv[0]["side"]), 0, "speed tie: your Humanmon goes first")


func t_switch_first() -> void:
	var db := content()
	var s := battle(db, ["iron_man", "captain_america"], "t_slow")
	var ev := BattleEngine.take_turn(s, {"kind": "switch", "to": 1})
	eq(str(ev[0]["type"]), "switch", "switch happens before anything else")
	eq(s.fighter(0).def.id, "captain_america", "Cap is now fighting")
	var dmg := of_type(ev, "damage")
	eq(dmg.size(), 1, "only the enemy attacks on a switch turn")
	eq(str(dmg[0]["uid"]), s.fighter(0).uid, "the enemy's hit lands on the newcomer")
	check(BattleEngine.check_action(s, {"kind": "switch", "to": 1}) != "", "can't switch to who is already fighting")


func t_guard() -> void:
	var db := content()
	var s := battle(db, ["captain_america"], "t_slow")
	var normal := int(of_type(BattleEngine.take_turn(s, {"kind": "move", "move": "kick"}), "damage")[1]["amount"])
	var ev := BattleEngine.take_turn(s, {"kind": "guard"})
	eq(str(ev[0]["type"]), "guard", "Guard happens before attacks")
	var guarded := int(of_type(ev, "damage")[0]["amount"])
	check(guarded < normal, "Guard lowers damage (%d -> %d)" % [normal, guarded])
	check(BattleEngine.check_action(s, {"kind": "guard"}).contains("two turns in a row"), "can't Guard two turns in a row")
	check(not BattleEngine.can_guard(s), "Guard button disabled right after guarding")
	BattleEngine.take_turn(s, {"kind": "move", "move": "kick"})
	check(BattleEngine.can_guard(s), "Guard allowed again after a turn off")


func t_uses_per_move() -> void:
	var db := content()
	var s := battle(db, ["iron_man"], "t_slow")
	eq(int(s.fighter(0).pp["laser"]), 15, "Laser starts with 15 uses")
	BattleEngine.take_turn(s, {"kind": "move", "move": "laser"})
	eq(int(s.fighter(0).pp["laser"]), 14, "using Laser costs 1 use")
	eq(int(s.fighter(0).pp["punch"]), 30, "other moves keep their uses")
	s.fighter(0).pp["mega_beam"] = 0
	check(BattleEngine.check_action(s, {"kind": "move", "move": "mega_beam"}).contains("no uses left"), "a move with 0 uses can't be picked")
	check(BattleEngine.check_action(s, {"kind": "move", "move": "wild_swing"}) != "", "Wild Swing not allowed while moves remain")
	for mid in s.fighter(0).pp:
		s.fighter(0).pp[mid] = 0
	var opts := BattleEngine.move_options(s)
	eq(opts.size(), 1, "when every move is used up, only one option remains")
	eq((opts[0]["move"] as MoveDef).id, "wild_swing", "...and it's Wild Swing")
	var ev := BattleEngine.take_turn(s, {"kind": "move", "move": "wild_swing"})
	eq(of_type(ev, "damage").size(), 2, "Wild Swing still hits")


func t_knockouts_and_next_enemy() -> void:
	var db := content()
	var s := battle(db, ["iron_man"], "first_fight")
	var ev := BattleEngine.take_turn(s, {"kind": "move", "move": "laser"})
	eq(of_type(ev, "effect").size(), 1, "super effective message shown")
	eq(str(of_type(ev, "effect")[0]["text"]), "It's super effective!", "message text")
	eq(of_type(ev, "ko").size(), 1, "Smudge is knocked out")
	eq(of_type(ev, "move").size(), 1, "a knocked-out enemy doesn't get to attack")
	eq(s.result, "victory", "beating the only enemy wins")
	check(BattleEngine.check_action(s, {"kind": "move", "move": "punch"}) != "", "no actions after the battle ends")
	s = battle(db, ["iron_man"], "blot_pair")
	ev = BattleEngine.take_turn(s, {"kind": "move", "move": "laser"})
	eq(str(ev[ev.size() - 1]["type"]), "send_out", "next enemy comes out")
	eq(s.active[1], 1, "Scrawl is now the enemy")
	eq(s.result, "", "battle continues")


func t_replacement_and_defeat() -> void:
	var db := content()
	var s := battle(db, ["iron_man", "thor"], "t_crusher")
	var ev := BattleEngine.take_turn(s, {"kind": "move", "move": "punch"})
	eq(of_type(ev, "ko").size(), 1, "Iron Man is knocked out")
	eq(s.phase, "replace", "you must pick who goes next")
	eq(str(ev[ev.size() - 1]["type"]), "need_replacement", "game asks who goes next")
	check(BattleEngine.check_action(s, {"kind": "move", "move": "punch"}) != "", "can't attack while choosing a replacement")
	check(str(BattleEngine.choose_replacement(s, 0)[0]["type"]) == "error", "can't send out a knocked-out Humanmon")
	BattleEngine.choose_replacement(s, 1)
	eq(s.fighter(0).def.id, "thor", "Thor comes out")
	eq(s.phase, "choose", "back to choosing")
	ev = BattleEngine.take_turn(s, {"kind": "move", "move": "slam"})
	eq(s.result, "defeat", "losing everyone is a defeat")
	eq(str(ev[ev.size() - 1]["type"]), "defeat", "defeat message")


func t_boss_charge() -> void:
	var db := content()
	var s := battle(db, ["captain_america"], "boss")
	var ev1 := BattleEngine.take_turn(s, {"kind": "move", "move": "kick"})
	eq(str(of_type(ev1, "move")[1]["move"]), "ink_lash", "turn 1: boss uses its best normal move")
	BattleEngine.take_turn(s, {"kind": "move", "move": "kick"})
	var ev3 := BattleEngine.take_turn(s, {"kind": "move", "move": "kick"})
	eq(of_type(ev3, "charge").size(), 1, "turn 3: boss gathers power")
	eq(of_type(ev3, "tip").size(), 1, "turn 3: the game tells you to Guard")
	eq(of_type(ev3, "damage").size(), 1, "turn 3: the boss doesn't attack while gathering")
	check(s.fighter(1).charging, "boss is charged")
	var hp_before := s.fighter(0).hp
	var ev4 := BattleEngine.take_turn(s, {"kind": "guard"})
	var big := of_type(ev4, "move")
	eq(str(big[0]["move"]), "ink_flood", "turn 4: boss unleashes Ink Flood")
	check(str(big[0]["text"]).contains("unleashes"), "big attack has its own message")
	# Ink Flood on Cap: 90*12/14/2 = 38.57 x1.5 = 57.9; guarded -> 28.9 -> 29
	eq(hp_before - s.fighter(0).hp, 29, "Guard halves Ink Flood on Cap (58 -> 29)")
	check(not s.fighter(1).charging, "boss back to normal after the big attack")


func t_clone_is_separate() -> void:
	var db := content()
	var s := battle(db, ["iron_man"], "t_slow")
	var before := var_to_str(s.snapshot())
	var c := s.clone()
	BattleEngine.take_turn(c, {"kind": "move", "move": "laser"})
	eq(var_to_str(s.snapshot()), before, "playing a turn on a copy leaves the real battle alone")


func t_determinism() -> void:
	var db := content()
	var a := BattleEngine.simulate(db, SIX, "blot_trio")
	var b := BattleEngine.simulate(db, SIX, "blot_trio")
	eq(var_to_str(a["events"]), var_to_str(b["events"]), "same choices give exactly the same battle")


func t_every_fight_ends() -> void:
	var db := content()
	for eid in ContentDB.load_default().encounter_order:
		var r := BattleEngine.simulate(db, SIX, eid)
		check(str(r["result"]) in ["victory", "defeat"], "%s ends with a winner (got '%s')" % [eid, r["result"]])
		_notes.append("autopilot %s (full team): %s in %d turns" % [eid, r["result"], int(r["turns"])])
	var solo := BattleEngine.simulate(db, ["iron_man"], "boss")
	_notes.append("autopilot boss with Iron Man alone: %s in %d turns" % [solo["result"], int(solo["turns"])])


func t_input_map() -> void:
	var want := {"ui_accept": [KEY_ENTER, KEY_Z], "ui_cancel": [KEY_ESCAPE, KEY_X], "ui_up": [KEY_UP, KEY_W],
		"ui_down": [KEY_DOWN, KEY_S], "ui_left": [KEY_LEFT, KEY_A], "ui_right": [KEY_RIGHT, KEY_D], "matchup_ref": [KEY_TAB], "toggle_log": [KEY_L]}
	for a in want:
		check(InputMap.has_action(a), "InputMap has '%s'" % a)
		if not InputMap.has_action(a):
			continue
		var keys: Array = []
		for e in InputMap.action_get_events(a):
			if e is InputEventKey:
				keys.append((e as InputEventKey).physical_keycode if (e as InputEventKey).physical_keycode != 0 else (e as InputEventKey).keycode)
		for k in want[a]:
			check(keys.has(k), "%s includes key %s" % [a, OS.get_keycode_string(k)])


func t_sprite_sheets() -> void:
	# Every sheet named in the data must be a 384x256 Arcade Sprite Studio sheet (6x4 frames of 64x64).
	var db := ContentDB.load_default()
	var count := 0
	for id in db.characters:
		var c: CharacterDef = db.characters[id]
		for path in [c.sheet, c.sheet_transform]:
			if path == "":
				continue
			count += 1
			var tex: Texture2D = load(path)
			eq(FighterSprite.check_sheet(tex), "", "%s sheet %s is 384x256" % [id, path])
			if tex != null:
				var img := tex.get_image()
				check(img.detect_alpha() != Image.ALPHA_NONE and img.get_pixel(0, 0).a == 0.0, "%s sheet has a transparent background" % id)
	check(count >= 4, "Iron Man and Spider-Man have normal + transform sheets (found %d)" % count)
	check(db.get_character("iron_man").sheet != "" and db.get_character("spider_man").sheet != "", "Iron Man and Spider-Man have art")
	# The animator: attack plays once and returns to idle; defeat stays on its last frame.
	var fs := FighterSprite.new()
	fs.set_sheet(load(db.get_character("iron_man").sheet))
	eq(fs.anim, "idle", "starts on idle")
	fs.play("attack")
	for i in 7:
		fs._process(0.1)
	eq(fs.anim, "idle", "attack goes back to idle after 6 frames")
	fs.play("defeat")
	for i in 20:
		fs._process(0.1)
	eq([fs.anim, fs.frame], ["defeat", 5], "defeat stays on its last frame")
	eq(fs.history, ["idle", "attack", "defeat"], "animation history")
	fs.free()


func t_sound_files() -> void:
	for n in ["menu_move", "menu_select", "menu_back", "attack", "hit", "hit_super", "hit_weak", "faint", "guard", "send_out", "charge", "victory", "defeat", "transform", "heal"]:
		var path := "res://assets/sfx/%s.wav" % n
		check(ResourceLoader.exists(path) and load(path) is AudioStreamWAV, "sound %s exists" % n)


const ALL_ON := {"specials": ["transform"], "bag": {"small_potion": 3, "big_potion": 1, "ether": 2, "revive_shard": 1}}


func battle_opt(db: ContentDB, party: Array, enc: String, opts: Dictionary) -> BattleState:
	var r := BattleEngine.create_battle(db, party, enc, opts)
	check(r["state"] != null, "battle %s created (%s)" % [enc, str(r["errors"])])
	return r["state"]


func t_transform() -> void:
	var db := content()
	# Locked by default (in the story it is unlocked later).
	var locked := battle(db, ["iron_man"], "first_fight")
	eq(BattleEngine.check_action(locked, {"kind": "transform"}), "Transform isn't unlocked yet.", "Transform starts locked")
	var s := battle_opt(db, ["iron_man", "spider_man"], "first_fight", ALL_ON)
	var me := s.fighter(0)
	eq(BattleEngine.transform_cost(me), 19, "Iron Man's Transform costs 20% of 95 = 19 HP")
	eq(BattleEngine.check_action(s, {"kind": "transform"}), "", "Transform allowed when unlocked")
	var ev := BattleEngine.take_turn(s, {"kind": "transform"})
	eq(str(ev[0]["type"]), "transform", "Transform happens before the enemy attacks")
	eq(str(ev[0]["form"]), "War Machine Armor", "Iron Man becomes War Machine Armor")
	check(me.transformed, "Iron Man is transformed")
	var smudge_hit := int(of_type(ev, "damage")[0]["amount"])
	eq(me.hp, 95 - 19 - smudge_hit, "HP = 95 - 19 (cost) - Smudge's hit")
	eq(BattleEngine.check_action(s, {"kind": "transform"}), "Iron Man has already transformed.", "only once per battle")
	# Damage x1.5: Laser on Smudge was 105, now 45*14*2*1.5*1.5/(9*2) = 157.5 -> 158
	eq(int(BattleEngine.compute(45, 14, 9, "mind", "mind", "space", false, true)["damage"]), 158, "transformed Laser does 158")
	var ev2 := BattleEngine.take_turn(s, {"kind": "move", "move": "laser"})
	eq(int(of_type(ev2, "damage")[0]["amount"]), 158, "transformed Laser hits Smudge for 158")
	eq(s.result, "victory", "and wins")
	# Not enough HP: needs MORE than the cost.
	var s2 := battle_opt(db, ["spider_man"], "first_fight", ALL_ON)
	s2.fighter(0).hp = 20
	eq(BattleEngine.check_action(s2, {"kind": "transform"}), "Not enough HP to transform (needs more than 20).", "can't transform at 20 HP or less")
	s2.fighter(0).hp = 21
	eq(BattleEngine.check_action(s2, {"kind": "transform"}), "", "can transform at 21 HP")
	# Stays transformed after switching out and back in.
	var s3 := battle_opt(db, ["iron_man", "spider_man"], "t_slow", ALL_ON)
	BattleEngine.take_turn(s3, {"kind": "transform"})
	BattleEngine.take_turn(s3, {"kind": "switch", "to": 1})
	BattleEngine.take_turn(s3, {"kind": "switch", "to": 0})
	check(s3.fighter(0).transformed, "still transformed after switching back in")
	check(not s3.teams[0][1].transformed, "Spider-Man did not transform")
	var opts := BattleEngine.special_options(s3)
	eq(opts.size(), 1, "SPECIAL menu has Transform")
	check(not bool(opts[0]["enabled"]) and str(opts[0]["reason"]).contains("already"), "menu shows why Transform is off")


func t_items() -> void:
	var db := content()
	var s := battle_opt(db, ["iron_man", "spider_man"], "t_slow", ALL_ON)
	eq(BattleEngine.item_options(s).size(), 4, "4 kinds of items in the test bag")
	eq(BattleEngine.check_action(s, {"kind": "item", "item": "small_potion", "target": 0}), "Can't use Small Potion on Iron Man (HP is full).", "no potion at full HP")
	s.fighter(0).hp = 50
	var ev := BattleEngine.take_turn(s, {"kind": "item", "item": "small_potion", "target": 0})
	eq(str(ev[0]["type"]), "item", "item is used first")
	eq(str(ev[1]["text"]), "Iron Man got back 30 HP.", "potion message")
	eq(int(s.bag["small_potion"]), 2, "one potion used")
	var hp_now := s.fighter(0).hp
	s.fighter(0).hp = 90
	BattleEngine.take_turn(s, {"kind": "item", "item": "big_potion", "target": 0})
	check(s.fighter(0).hp <= 95, "potion never goes above max HP (%d)" % s.fighter(0).hp)
	check(not s.bag.has("big_potion"), "last Big Potion is gone from the bag")
	eq(BattleEngine.check_action(s, {"kind": "item", "item": "big_potion", "target": 0}), "You don't have any Big Potion left.", "can't use an item you don't have")
	# Ether
	eq(BattleEngine.check_action(s, {"kind": "item", "item": "ether", "target": 0, "move": "laser"}), "Can't use Ether on Iron Man (uses are full).", "no Ether when nothing is used")
	BattleEngine.take_turn(s, {"kind": "move", "move": "laser"})
	eq(int(s.fighter(0).pp["laser"]), 14, "Laser used once")
	eq(BattleEngine.check_action(s, {"kind": "item", "item": "ether", "target": 0, "move": "punch"}), "Punch still has all its uses.", "Ether needs a used move")
	BattleEngine.take_turn(s, {"kind": "item", "item": "ether", "target": 0, "move": "laser"})
	eq(int(s.fighter(0).pp["laser"]), 15, "Ether refills Laser")
	eq(BattleEngine.check_action(s, {"kind": "item", "item": "ether", "target": 1, "move": "web_shot"}), "Can't use Ether on Spider-Man (not out now).", "Ether only on the one out now")
	# Revive
	var r := battle_opt(db, ["iron_man", "spider_man"], "t_crusher", ALL_ON)
	BattleEngine.take_turn(r, {"kind": "move", "move": "punch"})
	check(not r.teams[0][0].alive(), "Crusher knocks out Iron Man")
	BattleEngine.choose_replacement(r, 1)
	var targets := BattleEngine.item_targets(r, "revive_shard")
	check(bool(targets[0]["enabled"]) and not bool(targets[1]["enabled"]), "Revive Shard only works on the knocked-out one")
	var ev3 := BattleEngine.take_turn(r, {"kind": "item", "item": "revive_shard", "target": 0})
	eq(r.teams[0][0].hp, 48, "revived with half of 95 = 47.5 -> 48 HP")
	eq(str(ev3[1]["text"]), "Iron Man is back in the fight with 48 HP!", "revive message")
	check(bool(BattleEngine.item_targets(r, "small_potion")[0]["enabled"]), "revived Humanmon can be healed")


func t_options_rejected() -> void:
	var db := content()
	var r := BattleEngine.create_battle(db, ["iron_man"], "first_fight", {"specials": ["fly"], "bag": {"magic_bean": 1}})
	check(r["state"] == null, "bad options are rejected")
	var all := "\n".join(r["errors"])
	check(all.contains("Unknown special 'fly'"), "unknown special reported")
	check(all.contains("Unknown item 'magic_bean'"), "unknown item reported")
	var db2 := ContentDB.load_default()
	eq(db2.test_bag.size(), 4, "items.json has a test bag with 4 items")
