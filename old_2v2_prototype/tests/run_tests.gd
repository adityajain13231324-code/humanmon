extends SceneTree
## Headless rules tests. Run:
##   Godot_v4.7.2-stable_win64.exe --headless --path <project> -s res://tests/run_tests.gd
## Exits with code 1 if any check fails.

var _pass := 0
var _fail := 0
var _current := ""
var _failures: Array[String] = []
var _notes: Array[String] = []

const P := ["iron_man", "captain_america", "thor", "spider_man", "edward_elric", "flash"]


func _init() -> void:
	var tests := [
		"t_content_valid", "t_content_rejects_bad_data", "t_affinity_chart", "t_formula_fixtures",
		"t_attunement_neutral_rounding_min", "t_modifiers_guard_status", "t_shield_and_edward",
		"t_energy_rules", "t_guard_rules", "t_switch_and_locked_slots", "t_order_rules",
		"t_speed_lend", "t_stagger", "t_boss_fixture", "t_status_expiry_refresh_burn",
		"t_passives", "t_charge", "t_powers", "t_ko_retarget_replacement", "t_victory_defeat_restart",
		"t_preview_non_mutation", "t_determinism", "t_stalemate", "t_encounters_terminate",
		"t_vader_sample_scenario", "t_input_map",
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


func base_content(extra: Array = []) -> ContentDB:
	var db := ContentDB.new()
	var files: Array = ContentDB.DEFAULT_FILES.duplicate()
	files.append_array(ContentDB.FIXTURE_FILES)
	db.load_files(files, extra)
	if not db.is_valid():
		for e in db.errors:
			printerr("CONTENT ERROR: " + e)
	return db


## A test-only enemy and its single move.
func t_enemy(id: String, aff: String, spd: int, rule: String = "left", power: int = 20, quick: bool = false,
		target: String = "enemy", hp: int = 200, atk: int = 10, def: int = 10, effects: Array = []) -> Dictionary:
	return {
		"moves": [{"id": id + "_move", "name": id + " move", "affinity": aff, "cost": 0, "power": power,
			"target": target, "quick": quick, "effects": effects}],
		"characters": [{"id": id, "name": id, "kind": "enemy", "affinity": aff, "hp": hp, "atk": atk, "def": def,
			"spd": spd, "moves": [id + "_move"], "ai": [{"move": id + "_move", "target": rule}]}],
	}


func enc_blob(id: String, enemies: Array) -> Dictionary:
	return {"encounters": [{"id": id, "name": id, "enemies": enemies}]}


func battle(db: ContentDB, party: Array, enc: String, opts: Dictionary = {}) -> BattleState:
	var r := BattleEngine.create_battle(db, party, enc, opts)
	if r["state"] == null:
		printerr("create_battle failed: " + str(r["errors"]))
		return null
	var s: BattleState = r["state"]
	BattleEngine.start_round(s)
	return s


func act(kind: String, move: String = "", slot: int = 0, to: String = "") -> Dictionary:
	return {"kind": kind, "move": move, "target_slot": slot, "switch_to": to}


func plan(actions: Dictionary, power: Dictionary = {}) -> Dictionary:
	return {"actions": actions, "power": power}


func of_type(ev: Array, type: String) -> Array:
	return ev.filter(func(e): return str(e["type"]) == type)


func actor_order(ev: Array) -> Array:
	var out: Array = []
	for e in of_type(ev, "action_started"):
		out.append(str(e["actor"]))
	return out


func dmg_events(ev: Array, target: String, move: String = "") -> Array:
	return of_type(ev, "damage_resolved").filter(func(e): return str(e["target"]) == target and (move == "" or str(e["move"]) == move))


func dmg(ev: Array, target: String, move: String = "") -> int:
	var d := dmg_events(ev, target, move)
	return int(d[0]["damage"]) if not d.is_empty() else -1


func next_round(s: BattleState) -> void:
	if s.phase == "replacement":
		BattleEngine.auto_replacements(s)
	BattleEngine.start_round(s)


# ------------------------------------------------------------------ content

func t_content_valid() -> void:
	var db := ContentDB.load_default()
	check(db.is_valid(), "default content loads without errors: %s" % str(db.errors))
	var expected := {
		"iron_man": ["mind", 95, 14, 10, 11], "captain_america": ["soul", 120, 11, 14, 10],
		"thor": ["power", 115, 14, 12, 9], "spider_man": ["space", 100, 11, 10, 13],
		"edward_elric": ["reality", 120, 11, 14, 9], "flash": ["time", 90, 12, 9, 16],
	}
	for id in expected:
		var c := db.get_character(id)
		check(c != null, "%s exists" % id)
		if c == null:
			continue
		var x: Array = expected[id]
		eq([c.affinity, c.hp, c.atk, c.def, c.spd], x, "%s stats" % id)
		eq(c.move_ids.size(), 4, "%s has 4 base moves" % id)
		check(c.passive != "", "%s has a passive" % id)
	var fx := base_content()
	check(fx.is_valid(), "content + test fixtures load without errors: %s" % str(fx.errors))
	for id in db.characters:
		check(not ContentDB.PROTOTYPE_SIX.has(id) or db.characters[id].kind == "humanmon", "prototype entries are Humanmons")
	check(not db.characters.has("kratos_fixture"), "fixtures are NOT in the playable content")


func t_content_rejects_bad_data() -> void:
	var cases := [
		[{"characters": [{"id": "x", "name": "X", "kind": "humanmon", "affinity": "mind", "hp": 10, "atk": 1, "def": 1, "spd": 1, "moves": ["nope"]}]}, "missing move"],
		[{"characters": [{"id": "x", "name": "X", "kind": "humanmon", "affinity": "mind", "hp": 10, "atk": 1, "def": 0, "spd": 1, "moves": ["strike"]}]}, "DEF must be positive"],
		[{"characters": [{"id": "x", "name": "X", "kind": "humanmon", "affinity": "neutral", "hp": 10, "atk": 1, "def": 1, "spd": 1, "moves": ["strike"]}]}, "invalid affinity"],
		[{"moves": [{"id": "bad", "name": "Bad", "affinity": "mind", "cost": 1, "power": 10, "target": "enemy", "effects": [{"type": "explode"}]}]}, "unsupported effect"],
		[{"characters": [{"id": "x", "name": "X", "kind": "humanmon", "affinity": "mind", "hp": 10, "atk": 1, "def": 1, "spd": 1, "moves": ["strike"], "passive": "laser_eyes"}]}, "unknown passive"],
		[{"moves": [{"id": "bad2", "name": "Bad", "affinity": "mind", "cost": 9, "power": 10, "target": "enemy"}]}, "cost"],
		[{"encounters": [{"id": "e", "name": "E", "enemies": ["ghost"]}]}, "missing character"],
	]
	for cs in cases:
		var db := ContentDB.new()
		db.load_files(ContentDB.DEFAULT_FILES, [cs[0]])
		check(not db.is_valid(), "rejects: %s" % cs[1])
		var hit := false
		for e in db.errors:
			if str(e).find(str(cs[1])) >= 0:
				hit = true
		check(hit, "error message mentions '%s' (got %s)" % [cs[1], str(db.errors)])
	var good := ContentDB.load_default()
	var r := BattleEngine.create_battle(good, ["iron_man", "nobody"], "blot_pair")
	check(r["state"] == null and str(r["errors"]).find("nobody") >= 0, "unknown party member is an explicit error, not substituted")
	r = BattleEngine.create_battle(good, ["iron_man"], "no_such_encounter")
	check(r["state"] == null, "unknown encounter is an explicit error")


# ------------------------------------------------------------------ affinity + damage

func t_affinity_chart() -> void:
	# Literal chart from the plan: rows = move Stone, cols = defender Stone.
	var cols := ["power", "space", "reality", "soul", "time", "mind"]
	var chart := {
		"power":   [1.0, 0.75, 1.5, 1.5, 1.0, 0.75],
		"space":   [1.5, 1.0, 1.5, 1.0, 0.75, 0.75],
		"reality": [0.75, 0.75, 1.0, 1.5, 1.5, 1.0],
		"soul":    [0.75, 1.0, 0.75, 1.0, 1.5, 1.5],
		"time":    [1.0, 1.5, 0.75, 0.75, 1.0, 1.5],
		"mind":    [1.5, 1.5, 1.0, 0.75, 0.75, 1.0],
	}
	var cells := 0
	for row in chart:
		for i in 6:
			eq(Stones.matchup_float(row, cols[i]), chart[row][i], "matchup %s vs %s" % [row, cols[i]])
			cells += 1
	eq(cells, 36, "all 36 cells checked")
	for a in Stones.WHEEL:
		var row_counts := {1.5: 0, 0.75: 0, 1.0: 0}
		var col_counts := {1.5: 0, 0.75: 0, 1.0: 0}
		for d in Stones.WHEEL:
			row_counts[Stones.matchup_float(a, d)] += 1
			col_counts[Stones.matchup_float(d, a)] += 1
			var m1 := Stones.label(a, d)
			var m2 := Stones.label(d, a)
			if m1 == Stones.STRONG:
				eq(m2, Stones.WEAK, "%s>%s implies %s weak vs %s" % [a, d, d, a])
		eq(row_counts, {1.5: 2, 0.75: 2, 1.0: 2}, "row %s distribution" % a)
		eq(col_counts, {1.5: 2, 0.75: 2, 1.0: 2}, "column %s distribution" % a)
		eq(Stones.matchup_float(a, a), 1.0, "%s mirror is neutral" % a)
		eq(Stones.matchup_float(a, Stones.opposite(a)), 1.0, "%s vs opposite is neutral" % a)
	eq([Stones.opposite("soul"), Stones.opposite("time"), Stones.opposite("mind")], ["space", "power", "reality"], "opposite pairs")
	for d in Stones.WHEEL:
		eq(Stones.matchup_float("neutral", d), 1.0, "Neutral tag is x1.0 vs %s" % d)


func t_formula_fixtures() -> void:
	var text := FileAccess.get_file_as_string("res://data/fixtures/test_content.json")
	var data: Dictionary = JSON.parse_string(text)
	var mods_map := {"weaken": {"name": "Weaken", "f": DamageCalc.WEAKEN}}
	for f in data["formula_fixtures"]:
		var mods: Array = []
		for m in f["mods"]:
			mods.append(mods_map[m])
		var r := DamageCalc.compute(int(f["power"]), int(f["atk"]), int(f["def"]), f["move"], f["user"], f["defender"], mods)
		eq(int(r["damage"]), int(f["expected"]), str(f["name"]))


func t_attunement_neutral_rounding_min() -> void:
	# Attunement only when move Stone == user Stone.
	var on := DamageCalc.compute(30, 10, 10, "mind", "mind", "mind")
	var off := DamageCalc.compute(30, 10, 10, "mind", "power", "mind")
	eq(int(on["damage"]), 36, "attuned 30 x1.2 = 36")
	eq(int(off["damage"]), 30, "off-affinity: no Attunement")
	check(bool(on["attuned"]) and not bool(off["attuned"]), "attuned flags")
	var n := DamageCalc.compute(15, 10, 10, "neutral", "neutral", "soul")
	eq(int(n["damage"]), 15, "Neutral Strike: x1.0, no Attunement")
	check(not bool(n["attuned"]), "Neutral never attunes")
	# Exact half rounds up (no float drift): 30*11/12*1.5*1.2 = 49.5 -> 50 ; 30*13/12*1.5*1.2 = 58.5 -> 59
	eq(int(DamageCalc.compute(30, 11, 12, "reality", "reality", "soul")["damage"]), 50, "49.5 rounds up to 50")
	eq(int(DamageCalc.compute(30, 13, 12, "power", "power", "soul")["damage"]), 59, "58.5 rounds up to 59")
	eq(int(DamageCalc.compute(20, 12, 13, "soul", "soul", "power")["damage"]), 17, "16.6 rounds to 17")
	eq(int(DamageCalc.compute(1, 7, 10, "mind", "power", "power")["damage"]), 1, "0.7 -> 1 (minimum and rounding agree)")
	eq(int(DamageCalc.compute(1, 1, 50, "power", "mind", "space", [{"name": "Weaken", "f": DamageCalc.WEAKEN}])["damage"]), 1, "tiny hit floors at minimum 1")
	eq(DamageCalc.round_half_up(5, 2), 3, "2.5 -> 3")
	eq(DamageCalc.round_half_up(7, 2), 4, "3.5 -> 4")
	eq(DamageCalc.round_half_up(9, 4), 2, "2.25 -> 2")
	var bad := DamageCalc.compute(30, 10, 0, "mind", "mind", "mind")
	check(str(bad.get("error", "")) != "" and int(bad["damage"]) == 0, "DEF 0 is rejected, not divided")
	# Non-damaging moves never inflict the minimum 1.
	var db := base_content([t_enemy("dummy", "power", 1, "left", 0, false, "self", 200, 10, 10, [{"type": "status", "status": "fortify", "rounds": 2}]), enc_blob("e_dummy", ["dummy"])])
	var s := battle(db, ["captain_america", "iron_man"], "e_dummy")
	var ev := BattleEngine.resolve_round(s, plan({"P1_captain_america": act("move", "shield_wall"), "P2_iron_man": act("guard")}))
	eq(of_type(ev, "damage_resolved").size(), 0, "status-only round deals no damage")
	eq(s.get_c("P1_captain_america").hp, 120, "Shield Wall does not hurt anyone")


func t_modifiers_guard_status() -> void:
	var base := DamageCalc.compute(40, 10, 10, "power", "mind", "power")  # 40
	eq(int(base["damage"]), 40, "baseline 40")
	var cases := [
		[[{"name": "Guard", "f": DamageCalc.GUARD}], 20], [[{"name": "Fortify", "f": DamageCalc.FORTIFY}], 30],
		[[{"name": "Expose", "f": DamageCalc.EXPOSE}], 50], [[{"name": "Empower", "f": DamageCalc.EMPOWER}], 50],
		[[{"name": "Weaken", "f": DamageCalc.WEAKEN}], 30],
		[[{"name": "Empower", "f": DamageCalc.EMPOWER}, {"name": "Weaken", "f": DamageCalc.WEAKEN}], 38],  # 37.5 -> 38
		[[{"name": "Guard", "f": DamageCalc.GUARD}, {"name": "Fortify", "f": DamageCalc.FORTIFY}], 15],
	]
	for cs in cases:
		eq(int(DamageCalc.compute(40, 10, 10, "power", "mind", "power", cs[0])["damage"]), cs[1], "modifiers %s" % str(cs[0].map(func(x): return x["name"])))
	# In-battle: Guard halves an enemy hit on the guarding Humanmon.
	var db := base_content([t_enemy("hitter", "power", 1, "left", 30), enc_blob("e_hit", ["hitter"])])
	var s := battle(db, ["thor", "iron_man"], "e_hit")
	var ev := BattleEngine.resolve_round(s, plan({"P1_thor": act("guard"), "P2_iron_man": act("strike", "", 0)}))
	# 30 * 10/12 * 1.0 (Power vs Power) * 1.0 (enemy not attuned? enemy is Power using Power -> attuned 1.2) = 30 ; Guard -> 15
	eq(dmg(ev, "P1_thor"), 15, "Guarded Thor takes 30 -> 15")


func t_shield_and_edward() -> void:
	var db := base_content([t_enemy("hitter", "power", 1, "right", 30), enc_blob("e_hit", ["hitter"])])
	var s := battle(db, ["edward_elric", "iron_man", "thor"], "e_hit")
	# Edward shields Iron Man (slot 1). Hitter: 30 * 10/10 * 0.75 (Power vs Mind) * 1.2 = 27 -> fully absorbed.
	var ev := BattleEngine.resolve_round(s, plan({"P1_edward_elric": act("move", "stone_wall", 1), "P2_iron_man": act("strike", "", 0)}))
	var d := dmg_events(ev, "P2_iron_man")
	eq(int(d[0]["damage"]), 27, "displayed damage is the resolved hit")
	eq(int(d[0]["absorbed"]), 27, "Shield absorbs all 27")
	eq(int(d[0]["hp_loss"]), 0, "HP damage 0")
	eq(s.get_c("P2_iron_man").hp, 95, "Iron Man HP unchanged")
	eq(s.get_c("P2_iron_man").shield_amount(1), 3, "Shield 30 -> 3 left")
	# Edward: 2 Energy - 2 cost + 1 Equivalent Exchange = 1
	eq(s.get_c("P1_edward_elric").energy, 1, "Equivalent Exchange +1 Energy")
	# Larger shield wins: reapplying 30 over 3 replaces; a smaller one would be ignored.
	next_round(s)
	s.get_c("P2_iron_man").statuses["shield"]["amount"] = 40
	ev = BattleEngine.resolve_round(s, plan({"P1_edward_elric": act("strike", "", 0), "P2_iron_man": act("strike", "", 0)}))
	# 27 into 40 -> 13 left (then the Shield expires at the end of round 2, its last round).
	var part := dmg_events(ev, "P2_iron_man")
	eq([int(part[0]["absorbed"]), int(part[0]["hp_loss"])], [27, 0], "shield partially used (27 of 40)")
	check(not s.get_c("P2_iron_man").statuses.has("shield"), "Shield applied in round 1 expires after round 2")
	next_round(s)
	s.get_c("P1_edward_elric").energy = 2
	ev = BattleEngine.resolve_round(s, plan({"P1_edward_elric": act("move", "stone_wall", 1), "P2_iron_man": act("switch", "", 0, "P3_thor")}))
	check(of_type(ev, "status_changed").any(func(e): return str(e["status"]) == "shield" and str(e["change"]) == "applied"), "Stone Wall 30 replaces the 13 shield")
	# The shield now protects slot R... Iron Man switched out BEFORE Stone Wall resolved, so Thor (new occupant of slot R) got the Shield.
	eq(int(dmg_events(ev, "P3_thor")[0]["absorbed"]), 30, "ally-target moves are slot-locked: Thor (new slot R occupant) got the Shield")
	# Edward in reserve still gains Energy when his Shield absorbs.
	var s2 := battle(db, ["edward_elric", "iron_man", "thor"], "e_hit")
	s2.get_c("P2_iron_man").statuses["shield"] = {"from": 1, "expires": 3, "amount": 30, "source": "P1_edward_elric", "seq": 99}
	BattleEngine.resolve_round(s2, plan({"P1_edward_elric": act("switch", "", 0, "P3_thor"), "P2_iron_man": act("strike", "", 0)}))
	eq(s2.get_c("P1_edward_elric").energy, 3, "Edward in reserve: 2 + 1 (Shield owner gains Energy)")
	var s3 := battle(base_content([t_enemy("hitter", "power", 1, "right", 30), t_enemy("hitter2", "power", 1, "right", 30), enc_blob("e_hit2", ["hitter", "hitter2"])]), ["edward_elric", "iron_man"], "e_hit2")
	s3.get_c("P2_iron_man").statuses["shield"] = {"from": 1, "expires": 3, "amount": 60, "source": "P1_edward_elric", "seq": 99}
	BattleEngine.resolve_round(s3, plan({"P1_edward_elric": act("strike", "", 0), "P2_iron_man": act("strike", "", 0)}))
	eq(s3.get_c("P1_edward_elric").energy, 4, "Equivalent Exchange only once per round: 2 + 1 (Strike) + 1 (EE once, not twice) = 4")


func t_energy_rules() -> void:
	var db := base_content()
	var s := battle(db, P, "stalemate_test")
	for c in s.combatants:
		var cc: Combatant = c
		if cc.side == 0:
			eq(cc.energy, 2, "%s first planning Energy is 2 (start 1 + round 1)" % cc.uid)
	# Reserves gain too; cap 5.
	for i in 6:
		BattleEngine.resolve_round(s, plan({"P1_iron_man": act("guard") if i % 2 == 0 else act("strike", "", 0), "P2_captain_america": act("guard") if i % 2 == 0 else act("strike", "", 0)}))
		if s.result != "":
			break
		next_round(s)
	check(s.get_c("P6_flash").energy == 5, "reserve Energy rises to the cap 5 (got %d)" % s.get_c("P6_flash").energy)
	check(s.get_c("P1_iron_man").energy <= 5, "Energy never exceeds 5")
	# Unaffordable moves are disabled with a reason; invalid plans are rejected without mutation.
	var s2 := battle(db, P, "blot_pair")
	var opts := BattleEngine.action_options(s2, "P1_iron_man")
	var uni: Dictionary = opts.filter(func(o): return str(o["move"]) == "unibeam")[0]
	check(not bool(uni["enabled"]) and str(uni["reason"]).find("Needs 4 Energy") >= 0, "Unibeam disabled with reason: %s" % uni["reason"])
	var before := var_to_str(s2.snapshot())
	var ev := BattleEngine.resolve_round(s2, plan({"P1_iron_man": act("move", "unibeam", 0), "P2_captain_america": act("strike", "", 0)}))
	eq(str(ev[0]["type"]), "error", "unaffordable plan rejected")
	eq(var_to_str(s2.snapshot()), before, "rejected plan does not mutate state")
	ev = BattleEngine.resolve_round(s2, plan({"P1_iron_man": act("strike", "", 0)}))
	eq(str(ev[0]["type"]), "error", "plan missing an action is rejected")
	# Costs are paid when the action resolves; Strike +1.
	ev = BattleEngine.resolve_round(s2, plan({"P1_iron_man": act("move", "smart_missiles"), "P2_captain_america": act("strike", "", 0)}))
	eq(s2.get_c("P1_iron_man").energy, 0, "Smart Missiles cost 2 paid (2 -> 0)")
	eq(s2.get_c("P2_captain_america").energy, 3, "Strike gains +1 (2 -> 3)")
	# A canceled action costs nothing: Iron Man KO'd before acting keeps nothing, but a fizzle refunds by never charging.
	var db2 := base_content([t_enemy("fast_killer", "soul", 30, "left", 200), enc_blob("e_fk", ["fast_killer"])])
	var s3 := battle(db2, ["iron_man", "captain_america"], "e_fk")
	ev = BattleEngine.resolve_round(s3, plan({"P1_iron_man": act("move", "repulsor_blast", 0), "P2_captain_america": act("strike", "", 0)}))
	check(of_type(ev, "action_canceled").any(func(e): return str(e["actor"]) == "P1_iron_man"), "KO'd Iron Man's action is canceled")


func t_guard_rules() -> void:
	var db := base_content()
	var s := battle(db, ["iron_man", "captain_america", "thor"], "blot_pair")
	BattleEngine.resolve_round(s, plan({"P1_iron_man": act("guard"), "P2_captain_america": act("guard")}))
	eq(s.get_c("P1_iron_man").energy, 3, "Guard +1 Energy")
	next_round(s)
	var g: Dictionary = BattleEngine.action_options(s, "P1_iron_man").filter(func(o): return str(o["kind"]) == "guard")[0]
	check(not bool(g["enabled"]), "no Guard two rounds in a row: %s" % g["reason"])
	var ev := BattleEngine.resolve_round(s, plan({"P1_iron_man": act("guard"), "P2_captain_america": act("strike", "", 0)}))
	eq(str(ev[0]["type"]), "error", "consecutive Guard rejected")
	# Per instance, not per slot: Iron Man switches out; Thor in the same slot may Guard.
	BattleEngine.resolve_round(s, plan({"P1_iron_man": act("switch", "", 0, "P3_thor"), "P2_captain_america": act("strike", "", 0)}))
	next_round(s)
	ev = BattleEngine.resolve_round(s, plan({"P3_thor": act("guard"), "P2_captain_america": act("guard")}))
	check(str(ev[0]["type"]) != "error", "Thor may Guard in the slot Iron Man guarded from")
	eq(s.get_c("P1_iron_man").last_guard_round, 1, "Guard history stays with the Iron Man instance")


func t_switch_and_locked_slots() -> void:
	var db := base_content([t_enemy("puncher", "power", 5, "right", 20), enc_blob("e_p", ["puncher"])])
	var s := battle(db, ["captain_america", "iron_man", "thor", "flash"], "e_p")
	eq(int(s.intents[0]["target_slot"]), 1, "intent locked to slot R (Iron Man)")
	var ev := BattleEngine.resolve_round(s, plan({"P1_captain_america": act("strike", "", 0), "P2_iron_man": act("switch", "", 0, "P3_thor")}))
	eq(str(ev.filter(func(e): return str(e["type"]) in ["switched", "action_started"])[0]["type"]), "switched", "switch resolves before attacks")
	# 20 * 10/12 * 1.0 * 1.2 = 20
	eq(dmg(ev, "P3_thor"), 20, "newcomer Thor takes the slot-locked hit")
	eq(s.get_c("P2_iron_man").hp, 95, "Iron Man (switched out) is untouched")
	check(not actor_order(ev).has("P3_thor"), "incoming Thor does not act this round")
	next_round(s)
	ev = BattleEngine.resolve_round(s, plan({"P1_captain_america": act("switch", "", 0, "P4_flash"), "P3_thor": act("switch", "", 0, "P4_flash")}))
	check(str(ev[0]["type"]) == "error" and str(ev[0]["errors"]).find("both slots") >= 0, "one reserve cannot fill both slots")


func t_order_rules() -> void:
	# Haste beats Quick.
	var db := base_content([t_enemy("quicky", "soul", 20, "left", 10, true), t_enemy("speedy", "soul", 12, "left", 10),
		t_enemy("tie9", "soul", 9, "left", 10), enc_blob("e_q", ["quicky"]), enc_blob("e_s", ["speedy"]), enc_blob("e_t", ["tie9"])])
	var s := battle(db, ["captain_america", "iron_man"], "e_q")
	s.charge = 1
	var ev := BattleEngine.resolve_round(s, plan({"P1_captain_america": act("strike", "", 0), "P2_iron_man": act("move", "repulsor_blast", 0)}, {"id": "haste", "target": "P2_iron_man"}))
	eq(actor_order(ev), ["P2_iron_man", "E1_quicky", "P1_captain_america"], "Haste > Quick > normal")
	# Quick beats a faster normal action.
	s = battle(db, ["thor", "iron_man"], "e_s")
	ev = BattleEngine.resolve_round(s, plan({"P1_thor": act("move", "lightning_bolt", 0), "P2_iron_man": act("strike", "", 0)}))
	eq(actor_order(ev), ["P1_thor", "E1_speedy", "P2_iron_man"], "Quick SPD 9 before normal SPD 12; then SPD order")
	# Slow: a Slowed faster enemy acts after unslowed slower characters.
	s = battle(db, ["captain_america", "edward_elric"], "e_s")
	s.get_c("E1_speedy").statuses["slow"] = {"from": 1, "expires": 2, "amount": 0, "source": "", "seq": 1}
	ev = BattleEngine.resolve_round(s, plan({"P1_captain_america": act("strike", "", 0), "P2_edward_elric": act("strike", "", 0)}))
	eq(actor_order(ev), ["P1_captain_america", "P2_edward_elric", "E1_speedy"], "Slowed SPD 12 goes after SPD 10 and 9")
	# Ties: player side first, then left slot.
	s = battle(db, ["edward_elric", "thor"], "e_t")
	ev = BattleEngine.resolve_round(s, plan({"P1_edward_elric": act("strike", "", 0), "P2_thor": act("strike", "", 0)}))
	eq(actor_order(ev), ["P1_edward_elric", "P2_thor", "E1_tie9"], "SPD 9 tie: player first, left slot first")
	# Haste ignores Slow; a Slowed Quick move stays in the Quick bracket.
	s = battle(db, ["thor", "iron_man"], "e_s")
	s.charge = 1
	s.get_c("P1_thor").statuses["slow"] = {"from": 1, "expires": 2, "amount": 0, "source": "", "seq": 1}
	ev = BattleEngine.resolve_round(s, plan({"P1_thor": act("move", "lightning_bolt", 0), "P2_iron_man": act("strike", "", 0)}))
	eq(actor_order(ev), ["P1_thor", "E1_speedy", "P2_iron_man"], "Slowed Quick still precedes normal moves")
	s = battle(db, ["thor", "iron_man"], "e_q")
	s.charge = 1
	s.get_c("P1_thor").statuses["slow"] = {"from": 1, "expires": 2, "amount": 0, "source": "", "seq": 1}
	ev = BattleEngine.resolve_round(s, plan({"P1_thor": act("strike", "", 0), "P2_iron_man": act("strike", "", 0)}, {"id": "haste", "target": "P1_thor"}))
	eq(actor_order(ev)[0], "P1_thor", "Haste beats Slow")


func t_speed_lend() -> void:
	var db := base_content([t_enemy("speedy", "soul", 12, "left", 10), enc_blob("e_s", ["speedy"])])
	var s := battle(db, ["flash", "iron_man"], "e_s")
	var p := plan({"P1_flash": act("move", "speed_lend", 1), "P2_iron_man": act("move", "repulsor_blast", 0)})
	var prov := BattleEngine.provisional_order(s, p).map(func(e): return str(e["actor"]))
	eq(prov, ["P1_flash", "E1_speedy", "P2_iron_man"], "provisional order (before Speed Lend resolves)")
	var pv := BattleEngine.preview_plan(s, p)
	var ev := BattleEngine.resolve_round(s, p)
	eq(actor_order(ev), ["P1_flash", "P2_iron_man", "E1_speedy"], "Speed Lend makes Iron Man Quick mid-round")
	eq(actor_order(pv["events"]), actor_order(ev), "full-plan preview shows the real order")
	eq(s.get_c("P2_iron_man").energy, 3, "Iron Man 2 + 2 (Speed Lend) - 1 (Repulsor) = 3")
	eq(s.get_c("P1_flash").energy, 1, "Flash 2 - 2 + 1 (Speed Force, acted first) = 1")
	# Lend on an ally who already acted (Hasted) has no priority effect.
	s = battle(db, ["flash", "iron_man"], "e_s")
	s.charge = 1
	ev = BattleEngine.resolve_round(s, plan({"P1_flash": act("move", "speed_lend", 1), "P2_iron_man": act("move", "repulsor_blast", 0)}, {"id": "haste", "target": "P2_iron_man"}))
	eq(actor_order(ev)[0], "P2_iron_man", "Hasted Iron Man acts before Flash's Quick Speed Lend")
	check(of_type(ev, "priority_changed").any(func(e): return bool(e.get("no_effect", false))), "Speed Lend after the ally acted: no priority change")
	eq(s.get_c("P1_flash").energy, 0, "Flash was not first: no Speed Force (2 - 2 = 0)")


func t_stagger() -> void:
	var db := base_content([t_enemy("puncher", "power", 5, "left", 20), t_enemy("racer", "power", 20, "left", 10), enc_blob("e_p", ["puncher"]), enc_blob("e_r", ["racer"])])
	var s := battle(db, ["spider_man", "captain_america"], "e_p")
	s.get_c("P1_spider_man").energy = 5
	var ev := BattleEngine.resolve_round(s, plan({"P1_spider_man": act("move", "web_trap", 0), "P2_captain_america": act("strike", "", 0)}))
	check(of_type(ev, "action_canceled").any(func(e): return str(e["cause"]) == "Staggered"), "regular enemy loses its action")
	eq(s.get_c("E1_puncher").stagger_immune_until, 2, "immune through next round")
	next_round(s)
	s.get_c("P1_spider_man").energy = 5
	ev = BattleEngine.resolve_round(s, plan({"P1_spider_man": act("move", "web_trap", 0), "P2_captain_america": act("strike", "", 0)}))
	check(of_type(ev, "status_changed").any(func(e): return str(e["change"]) == "immune"), "Stagger immunity blocks a second Stagger")
	check(not of_type(ev, "action_canceled").any(func(e): return str(e.get("cause", "")) == "Staggered"), "immune enemy acts normally")
	next_round(s)
	s.get_c("P1_spider_man").energy = 5
	ev = BattleEngine.resolve_round(s, plan({"P1_spider_man": act("move", "web_trap", 0), "P2_captain_america": act("strike", "", 0)}))
	check(of_type(ev, "action_canceled").any(func(e): return str(e["cause"]) == "Staggered"), "Stagger works again after immunity ends")
	# Staggered after acting: the NEXT round's action is lost.
	s = battle(db, ["spider_man", "captain_america"], "e_r")
	s.get_c("P1_spider_man").energy = 5
	ev = BattleEngine.resolve_round(s, plan({"P1_spider_man": act("move", "web_trap", 0), "P2_captain_america": act("strike", "", 0)}))
	check(actor_order(ev)[0] == "E1_racer", "fast enemy acted before the Web Trap")
	check(s.get_c("E1_racer").statuses.has("stagger"), "Stagger waits for the next action")
	next_round(s)
	ev = BattleEngine.resolve_round(s, plan({"P1_spider_man": act("strike", "", 0), "P2_captain_america": act("strike", "", 0)}))
	check(of_type(ev, "action_canceled").any(func(e): return str(e["cause"]) == "Staggered"), "carried Stagger cancels next round's action")


func t_boss_fixture() -> void:
	var db := base_content()
	var s := battle(db, ["spider_man", "captain_america", "thor"], "boss_fixture")
	eq(s.intents.size(), 2, "boss reveals two intents")
	eq([str(s.intents[0]["move"]), str(s.intents[1]["move"])], ["mire_grip", "ink_lash"], "phase 1 pattern by priority")
	s.get_c("P1_spider_man").energy = 5
	var ev := BattleEngine.resolve_round(s, plan({"P1_spider_man": act("move", "web_trap", 0), "P2_captain_america": act("strike", "", 0)}))
	check(of_type(ev, "action_delayed").size() == 1, "Stagger delays (not cancels) one boss action")
	var types: Array = ev.map(func(e): return str(e["type"]))
	var delayed_at := types.find("action_delayed")
	var last_start := -1
	for i in ev.size():
		if str(ev[i]["type"]) == "action_started" and str(ev[i]["actor"]) == "E1_ink_warden":
			last_start = i
	var cap_start := -1
	for i in ev.size():
		if str(ev[i]["type"]) == "action_started" and str(ev[i]["actor"]) == "P2_captain_america":
			cap_start = i
	check(last_start > cap_start and last_start > delayed_at, "delayed boss action resolves at end of round, after everyone else")
	check(types.find("round_finished") > last_start, "...but before the round finishes")
	eq(of_type(ev, "action_started").filter(func(e): return str(e["actor"]) == "E1_ink_warden").size(), 2, "boss still performs both actions")
	# Cooldowns: Mire Grip (cd 2) unavailable next round.
	next_round(s)
	check(not s.intents.any(func(i): return str(i["move"]) == "mire_grip"), "cooldown 2 skips Mire Grip in round 2")
	# Phase 2 + charge
	var s2 := battle(db, ["spider_man", "captain_america", "thor"], "boss_fixture")
	s2.get_c("E1_ink_warden").hp = 100
	BattleEngine.resolve_round(s2, plan({"P1_spider_man": act("guard"), "P2_captain_america": act("guard")}))
	eq(s2.get_c("E1_ink_warden").phase, 1, "phase 2 at <= 50% HP (checked at end of round)")
	next_round(s2)
	check(s2.intents.any(func(i): return str(i["kind"]) == "charge"), "phase 2 starts charging Ink Deluge")
	BattleEngine.resolve_round(s2, plan({"P1_spider_man": act("strike", "", 0), "P2_captain_america": act("strike", "", 0)}))
	next_round(s2)
	check(s2.intents.size() > 0 and str(s2.intents[0]["kind"]) == "release", "charged attack releases the next round")


func t_status_expiry_refresh_burn() -> void:
	var db := base_content()
	var s := battle(db, ["captain_america", "edward_elric"], "stalemate_test")
	BattleEngine.resolve_round(s, plan({"P1_captain_america": act("move", "shield_wall"), "P2_edward_elric": act("guard")}))
	var cap := s.get_c("P1_captain_america")
	next_round(s)
	check(cap.has_status("taunt", 2) and cap.has_status("fortify", 2), "2-round status still active in round 2")
	BattleEngine.resolve_round(s, plan({"P1_captain_america": act("guard"), "P2_edward_elric": act("strike", "", 0)}))
	next_round(s)
	check(not cap.statuses.has("taunt"), "2-round status gone in round 3 (applied R1 = R1 + R2)")
	# Refresh: reapply while active extends, never stacks.
	cap.energy = 5
	BattleEngine.resolve_round(s, plan({"P1_captain_america": act("move", "shield_wall"), "P2_edward_elric": act("guard")}))
	next_round(s)
	cap.energy = 5
	var ev := BattleEngine.resolve_round(s, plan({"P1_captain_america": act("move", "shield_wall"), "P2_edward_elric": act("strike", "", 0)}))
	check(of_type(ev, "status_changed").any(func(e): return str(e["change"]) == "refreshed"), "reapplying refreshes")
	eq(int(cap.statuses["taunt"]["expires"]), 5, "refreshed in round 4 -> through round 5")
	# Reserve ticking: statuses expire on schedule while in reserve.
	var s2 := battle(db, ["edward_elric", "captain_america", "thor"], "stalemate_test")
	s2.get_c("P3_thor").statuses["weaken"] = {"from": 1, "expires": 1, "amount": 0, "source": "", "seq": 1}
	BattleEngine.resolve_round(s2, plan({"P1_edward_elric": act("guard"), "P2_captain_america": act("guard")}))
	check(not s2.get_c("P3_thor").statuses.has("weaken"), "reserve's status expired at end of round 1")
	# Burn: 8% max HP at end of round for 3 rounds, bypasses Shield, active only.
	var s3 := battle(db, ["captain_america", "edward_elric"], "stalemate_test")
	var c3 := s3.get_c("P1_captain_america")
	c3.statuses["burn"] = {"from": 1, "expires": 3, "amount": 0, "source": "", "seq": 1}
	c3.statuses["shield"] = {"from": 1, "expires": 9, "amount": 30, "source": "P2_edward_elric", "seq": 2}
	var burns := 0
	for r in 4:
		var e2 := BattleEngine.resolve_round(s3, plan({"P1_captain_america": act("guard") if r % 2 == 0 else act("strike", "", 0), "P2_edward_elric": act("guard") if r % 2 == 0 else act("strike", "", 0)}))
		burns += dmg_events(e2, "P1_captain_america", "burn").size()
		next_round(s3)
	eq(burns, 3, "Burn ticks exactly 3 times")
	eq(c3.hp, 120 - 30, "each Burn = 8% of 120 = 9.6 -> 10")
	eq(c3.shield_amount(s3.round_no), 30, "Burn bypasses Shield")


func t_passives() -> void:
	var db := base_content([
		t_enemy("puncher", "power", 5, "left", 20), t_enemy("soulhit", "soul", 5, "right", 20),
		t_enemy("soulhit2", "soul", 4, "right", 20), t_enemy("spread", "power", 20, "all", 20, false, "all_enemies"),
		t_enemy("single", "power", 5, "left", 20), t_enemy("quickfast", "power", 20, "left", 5, true),
		enc_blob("e_qf", ["quickfast"]), enc_blob("e_p", ["puncher"]), enc_blob("e_sh", ["soulhit", "soulhit2"]), enc_blob("e_sp", ["spread", "single"])])
	# Cap: once per battle below 25% and surviving.
	var s := battle(db, ["captain_america", "iron_man"], "e_p")
	var cap := s.get_c("P1_captain_america")
	cap.hp = 40
	var ev := BattleEngine.resolve_round(s, plan({"P1_captain_america": act("strike", "", 0), "P2_iron_man": act("strike", "", 0)}))
	# 20 * 10/14 * 1.5 * 1.2 = 25.7 -> 26 -> 14 HP (< 30) -> heal 30 -> 44, Fortify.
	eq(dmg(ev, "P1_captain_america"), 26, "Power vs Soul hit")
	eq(cap.hp, 44, "Cap heals 25% (30) after dropping below 25%")
	check(cap.statuses.has("fortify"), "Cap gains Fortify")
	next_round(s)
	cap.hp = 20
	ev = BattleEngine.resolve_round(s, plan({"P1_captain_america": act("strike", "", 0), "P2_iron_man": act("strike", "", 0)}))
	check(of_type(ev, "passive_triggered").filter(func(e): return str(e["passive"]) == "i_can_do_this_all_day").is_empty(), "Cap's passive does not trigger twice")
	# Adaptive Armor: first STRONG hit only, Fortify AFTER the hit.
	s = battle(db, ["captain_america", "iron_man"], "e_sh")
	ev = BattleEngine.resolve_round(s, plan({"P1_captain_america": act("strike", "", 0), "P2_iron_man": act("strike", "", 0)}))
	var hits := dmg_events(ev, "P2_iron_man")
	# 20 * 10/10 * 1.5 * 1.2 = 36 ; second hit under Fortify = 27
	eq([int(hits[0]["damage"]), int(hits[1]["damage"])], [36, 27], "first STRONG hit full, second reduced by Adaptive Armor's Fortify")
	next_round(s)
	ev = BattleEngine.resolve_round(s, plan({"P1_captain_america": act("strike", "", 0), "P2_iron_man": act("guard")}))
	check(of_type(ev, "passive_triggered").filter(func(e): return str(e["passive"]) == "adaptive_armor").is_empty(), "Adaptive Armor only once per battle")
	# Spider-Sense: spread hits do not consume it; the first single-target hit is halved.
	s = battle(db, ["spider_man", "captain_america"], "e_sp")
	ev = BattleEngine.resolve_round(s, plan({"P1_spider_man": act("strike", "", 0), "P2_captain_america": act("strike", "", 0)}))
	var sp := dmg_events(ev, "P1_spider_man")
	# spread: 20 * 10/10 * 0.75 (Power vs Space) * 1.2 = 18 ; single: 18 * 0.5 = 9
	eq([int(sp[0]["damage"]), int(sp[1]["damage"])], [18, 9], "spread full, then single-target halved by Spider-Sense")
	next_round(s)
	ev = BattleEngine.resolve_round(s, plan({"P1_spider_man": act("strike", "", 0), "P2_captain_america": act("strike", "", 0)}))
	eq(int(dmg_events(ev, "P1_spider_man")[1]["damage"]), 18, "Spider-Sense used up")
	# Thor's Storm Surge: +2 per knockout.
	s = battle(db, ["thor", "captain_america"], "e_p")
	s.get_c("E1_puncher").hp = 1
	ev = BattleEngine.resolve_round(s, plan({"P1_thor": act("move", "mjolnir_strike", 0), "P2_captain_america": act("guard")}))
	eq(s.get_c("P1_thor").energy, 3, "Thor 2 - 1 + 2 (Storm Surge) = 3")
	# Flash's Speed Force: only when his action resolves first.
	s = battle(db, ["flash", "captain_america"], "e_p")
	BattleEngine.resolve_round(s, plan({"P1_flash": act("move", "mach_jab", 0), "P2_captain_america": act("guard")}))
	eq(s.get_c("P1_flash").energy, 2, "Flash 2 - 1 + 1 (first to act) = 2")
	s = battle(db, ["flash", "captain_america"], "e_qf")
	BattleEngine.resolve_round(s, plan({"P1_flash": act("move", "mach_jab", 0), "P2_captain_america": act("guard")}))
	eq(s.get_c("P1_flash").energy, 1, "faster enemy acted first: no Speed Force (2 - 1 = 1)")
	# Spartan Rage (fixture Kratos): first drop below 50%.
	s = battle(db, ["kratos_fixture", "captain_america"], "e_p")
	s.get_c("P1_kratos_fixture").hp = 80
	ev = BattleEngine.resolve_round(s, plan({"P1_kratos_fixture": act("strike", "", 0), "P2_captain_america": act("guard")}))
	check(s.get_c("P1_kratos_fixture").statuses.has("empower"), "Spartan Rage grants Empower below 50%")


func t_charge() -> void:
	var db := base_content([t_enemy("spc", "space", 1, "left", 1, false, "enemy", 300, 1, 10), t_enemy("spc2", "space", 1, "left", 1, false, "enemy", 300, 1, 10),
		t_enemy("killer", "soul", 30, "right", 300), enc_blob("e_two", ["spc", "spc2"]), enc_blob("e_k", ["killer", "spc"])])
	var s := battle(db, ["iron_man", "captain_america"], "e_two")
	eq(s.charge, 0, "short party: Charge starts at 0")
	var ev := BattleEngine.resolve_round(s, plan({"P1_iron_man": act("move", "smart_missiles"), "P2_captain_america": act("strike", "", 0)}))
	eq(of_type(ev, "damage_resolved").filter(func(e): return str(e["label"]) == "STRONG").size(), 2, "two STRONG hits")
	eq(s.charge, 1, "STRONG hits grant at most +1 per round")
	next_round(s)
	BattleEngine.resolve_round(s, plan({"P1_iron_man": act("move", "repulsor_blast", 0), "P2_captain_america": act("strike", "", 0)}))
	eq(s.charge, 2, "next round's STRONG hit grants +1 again")
	next_round(s)
	s.charge = 3
	BattleEngine.resolve_round(s, plan({"P1_iron_man": act("move", "repulsor_blast", 0), "P2_captain_america": act("strike", "", 0)}))
	eq(s.charge, 3, "Charge caps at 3")
	# Ally KO grants +1, once per KO.
	var s2 := battle(db, ["captain_america", "iron_man", "thor"], "e_k")
	ev = BattleEngine.resolve_round(s2, plan({"P1_captain_america": act("guard"), "P2_iron_man": act("guard")}))
	eq(of_type(ev, "knocked_out").size(), 1, "one KO event")
	eq(s2.charge, 1, "ally KO grants +1 Charge")
	# Full Gauntlet
	var full := BattleEngine.create_battle(db, P, "blot_pair")
	eq((full["state"] as BattleState).charge, 1, "six unique affinities: Charge starts at 1")
	var five := BattleEngine.create_battle(db, P.slice(0, 5), "blot_pair")
	eq((five["state"] as BattleState).charge, 0, "five members, all unique: no bonus")
	var dup := BattleEngine.create_battle(db, ["iron_man", "captain_america", "thor", "spider_man", "edward_elric", "boba_fixture"], "blot_pair")
	eq((dup["state"] as BattleState).charge, 0, "six members with a duplicate Stone: no bonus")


func t_powers() -> void:
	var db := base_content()
	var s := battle(db, ["thor", "captain_america"], "stalemate_test")
	var thor := s.get_c("P1_thor")
	thor.hp = 50
	thor.statuses["slow"] = {"from": 1, "expires": 2, "amount": 0, "source": "", "seq": 1}
	thor.statuses["weaken"] = {"from": 1, "expires": 2, "amount": 0, "source": "", "seq": 2}
	s.charge = 2
	var ev := BattleEngine.resolve_round(s, plan({"P1_thor": act("strike", "", 0), "P2_captain_america": act("guard")}, {"id": "mend", "target": "P1_thor"}))
	eq(str(ev[0]["type"]), "charge_changed", "Gauntlet Power resolves first")
	eq(thor.hp, 85, "Mend heals 30% of 115 = 34.5 -> 35")
	check(not thor.statuses.has("weaken") and thor.statuses.has("slow"), "Mend removes ONE debuff by priority (Weaken before Slow)")
	eq(s.charge, 0, "Mend costs 2")
	# Charge that would only be earned this round cannot be spent.
	next_round(s)
	ev = BattleEngine.resolve_round(s, plan({"P1_thor": act("strike", "", 0), "P2_captain_america": act("strike", "", 0)}, {"id": "haste", "target": "P1_thor"}))
	check(str(ev[0]["type"]) == "error" and str(ev[0]["errors"]).find("Charge") >= 0, "Haste with 0 Charge is rejected")
	# KO'd allies cannot be Mended.
	s.charge = 3
	thor.ko = true
	thor.hp = 0
	ev = BattleEngine.resolve_round(s, plan({"P2_captain_america": act("strike", "", 0)}, {"id": "mend", "target": "P1_thor"}))
	check(str(ev[0]["type"]) == "error", "Mend cannot target a knocked-out ally")
	# Haste wasted on a switching ally is rejected with an explanation.
	var s2 := battle(db, ["thor", "captain_america", "iron_man"], "stalemate_test")
	s2.charge = 1
	ev = BattleEngine.resolve_round(s2, plan({"P1_thor": act("switch", "", 0, "P3_iron_man"), "P2_captain_america": act("strike", "", 0)}, {"id": "haste", "target": "P1_thor"}))
	check(str(ev[0]["type"]) == "error" and str(ev[0]["errors"]).find("wasted") >= 0, "Haste on a switching ally is rejected")


func t_ko_retarget_replacement() -> void:
	var db := base_content([t_enemy("a1", "space", 1, "left", 1, false, "enemy", 100, 1, 10), t_enemy("a2", "space", 1, "left", 1, false, "enemy", 100, 1, 10),
		t_enemy("killer", "soul", 30, "right", 300), enc_blob("e_aa", ["a1", "a2"]), enc_blob("e_k", ["killer", "a1"])])
	var s := battle(db, ["iron_man", "thor"], "e_aa")
	s.get_c("E1_a1").hp = 1
	var ev := BattleEngine.resolve_round(s, plan({"P1_iron_man": act("move", "repulsor_blast", 0), "P2_thor": act("move", "mjolnir_strike", 0)}))
	check(s.get_c("E1_a1").ko, "slot L enemy KO'd by Iron Man")
	check(of_type(ev, "action_started").any(func(e): return str(e["actor"]) == "P2_thor" and str(e["redirect"]).find("retarget") >= 0), "Thor retargets to the other foe")
	check(of_type(ev, "action_canceled").any(func(e): return str(e["actor"]) == "E1_a1"), "KO'd enemy does not act")
	# Fizzle when nobody is left mid-round (an enemy reserve only arrives at end of round).
	var db2 := base_content([t_enemy("b1", "space", 1, "left", 1, false, "enemy", 1, 1, 10), t_enemy("b2", "space", 1, "left", 1, false, "enemy", 100, 1, 10), enc_blob("e_b", ["b1", "b2"])])
	var s2 := battle(db2, ["iron_man", "thor"], "e_b")
	s2.get_c("E2_b2").hp = 1
	ev = BattleEngine.resolve_round(s2, plan({"P1_iron_man": act("move", "smart_missiles"), "P2_thor": act("move", "mjolnir_strike", 0)}))
	eq(s2.result, "victory", "spread KO of both ends the battle immediately")
	# Replacement: free, at end of round, chosen by the player; KO'd allies are not valid.
	var s3 := battle(db, ["captain_america", "iron_man", "thor", "flash"], "e_k")
	ev = BattleEngine.resolve_round(s3, plan({"P1_captain_america": act("guard"), "P2_iron_man": act("guard")}))
	eq(s3.phase, "replacement", "Iron Man KO'd -> replacement phase")
	eq(s3.pending_replacements, [1], "slot R needs a replacement")
	eq(s3.result, "", "losing one active with reserves is not defeat")
	var bad := BattleEngine.choose_replacement(s3, 1, "P2_iron_man")
	eq(str(bad[0]["type"]), "error", "KO'd ally cannot be the replacement")
	bad = BattleEngine.choose_replacement(s3, 1, "P1_captain_america")
	eq(str(bad[0]["type"]), "error", "an active ally cannot be the replacement")
	BattleEngine.choose_replacement(s3, 1, "P4_flash")
	eq(s3.active_at(0, 1).uid, "P4_flash", "Flash fills slot R")
	eq(s3.phase, "round_over", "ready for next round")
	# Both actives down with reserves alive -> still not defeat.
	var killer2 := base_content([t_enemy("k2", "soul", 30, "all", 300, false, "all_enemies"), enc_blob("e_k2", ["k2"])])
	var s5 := battle(killer2, ["iron_man", "flash", "thor"], "e_k2")
	ev = BattleEngine.resolve_round(s5, plan({"P1_iron_man": act("guard"), "P2_flash": act("guard")}))
	eq(s5.result, "", "both actives KO'd with a living reserve is not defeat")
	eq(s5.pending_replacements, [0], "only one replacement because only one reserve is alive")


func t_victory_defeat_restart() -> void:
	var db := base_content([t_enemy("weak", "time", 1, "left", 1, false, "enemy", 1, 1, 10), t_enemy("killer", "soul", 30, "all", 999, false, "all_enemies"),
		enc_blob("e_w", ["weak"]), enc_blob("e_k", ["killer"])])
	var s := battle(db, ["captain_america"], "e_w")
	BattleEngine.resolve_round(s, plan({"P1_captain_america": act("strike", "", 0)}))
	eq(s.result, "victory", "victory when every enemy is down")
	eq(s.phase, "finished", "finished phase")
	var s2 := battle(db, ["iron_man", "flash"], "e_k")
	BattleEngine.resolve_round(s2, plan({"P1_iron_man": act("guard"), "P2_flash": act("guard")}))
	eq(s2.result, "defeat", "defeat when the whole party is down")
	# Restart = a brand-new state from the same inputs; all resources/flags/intents reset.
	var a := battle(base_content(), P, "blot_pair")
	BattleEngine.resolve_round(a, BattleEngine.auto_plan(a))
	var fresh1 := battle(base_content(), P, "blot_pair")
	var fresh2 := battle(base_content(), P, "blot_pair")
	eq(var_to_str(fresh1.snapshot()), var_to_str(fresh2.snapshot()), "restart produces an identical fresh state")
	check(var_to_str(a.snapshot()) != var_to_str(fresh1.snapshot()), "played state differs from fresh state")


func t_preview_non_mutation() -> void:
	var db := base_content()
	var s := battle(db, ["spider_man", "iron_man", "thor"], "blot_pair")
	var before := var_to_str(s.snapshot())
	for it in s.intents:
		BattleEngine.forecast_targets(s, str(it["actor"]), str(it["move"]), int(it["target_slot"]))
	BattleEngine.forecast_hit(s, "E1_smudge_blot", "P1_spider_man", "ink_jab")
	var p := plan({"P1_spider_man": act("move", "web_swing_kick", 0), "P2_iron_man": act("move", "repulsor_blast", 1)})
	var pv := BattleEngine.preview_plan(s, p)
	BattleEngine.provisional_order(s, p)
	eq(var_to_str(s.snapshot()), before, "forecasts and plan preview never mutate live state")
	check(not bool(s.get_c("P1_spider_man").flags.get("spider_sense_used", false)), "preview did not consume Spider-Sense")
	eq(s.get_c("P2_iron_man").energy, 2, "preview did not spend Energy")
	var ev := BattleEngine.resolve_round(s, p)
	eq(var_to_str(pv["events"]), var_to_str(ev), "completed-plan preview events == real resolution events")
	eq(var_to_str((pv["state"] as BattleState).snapshot()), var_to_str(s.snapshot()), "preview end state == real end state")


func t_determinism() -> void:
	for enc in ["blot_pair", "blot_trio", "boss_fixture"]:
		var r1 := BattleEngine.simulate(base_content(), P, enc)
		var r2 := BattleEngine.simulate(base_content(), P, enc)
		eq(var_to_str(r1["events"]), var_to_str(r2["events"]), "identical inputs reproduce identical events (%s)" % enc)
		eq(var_to_str((r1["state"] as BattleState).snapshot()), var_to_str((r2["state"] as BattleState).snapshot()), "identical final state (%s)" % enc)


func t_stalemate() -> void:
	var planner := func(st: BattleState) -> Dictionary:
		var acts := {}
		for c in st.living_active(0):
			var cc: Combatant = c
			if cc.last_guard_round == st.round_no - 1:
				var mv := "shield_wall" if cc.def.id == "captain_america" else "stone_wall"
				acts[cc.uid] = {"kind": "move", "move": mv, "target_slot": st.slot_of(cc.uid)}
			else:
				acts[cc.uid] = {"kind": "guard"}
		return {"actions": acts, "power": {}}
	var r := BattleEngine.simulate(base_content(), ["captain_america", "edward_elric"], "stalemate_test", {"round_cap": 20}, planner)
	eq(r["result"], "stalemate", "no-damage loop ends as stalemate at the round cap")
	check(r["result"] != "victory", "a stalemate is never reported as a win")
	eq(r["rounds"], 20, "stopped at the cap")


func t_encounters_terminate() -> void:
	var db := base_content()
	for eid in ContentDB.load_default().encounter_order:
		var r := BattleEngine.simulate(db, P, eid)
		check(r["result"] in ["victory", "defeat"], "%s terminates (got %s)" % [eid, r["result"]])
		_notes.append("autopilot %s: %s in %d rounds" % [eid, r["result"], r["rounds"]])


func t_vader_sample_scenario() -> void:
	# The plan's sample battle, replayed with ALL current rules. Corrected expectations are documented in
	# docs/IMPLEMENTATION_DECISIONS.md: Spider-Sense halves Vader's round-1 Saber Strike (43 -> 22).
	var db := base_content()
	var party := ["spider_man", "iron_man", "kratos_fixture", "edward_elric", "flash", "boba_fixture"]
	var s := battle(db, party, "vader_sample")
	var V := "E1_vader_fixture"
	eq(s.charge, 0, "no Soul in party: Charge 0")
	# Round 1
	eq([s.intents[0]["move"], s.intents[0]["target_slot"], s.intents[1]["move"], s.intents[1]["target_slot"]], ["force_choke", 1, "saber_strike", 0], "R1 intents: Choke -> Iron Man (highest ATK), Strike -> Spider-Man (tie -> left)")
	var f := BattleEngine.forecast_targets(s, V, "force_choke", 1)
	eq(int(f[0]["damage"]), 43, "R1 Choke forecast on Iron Man = 43 STRONG")
	f = BattleEngine.forecast_targets(s, V, "saber_strike", 0)
	eq(int(f[0]["damage"]), 22, "R1 Strike forecast on Spider-Man = 22 (Spider-Sense; prose said 43)")
	var ev := BattleEngine.resolve_round(s, plan({"P1_spider_man": act("move", "web_swing_kick", 0), "P2_iron_man": act("switch", "", 0, "P3_kratos_fixture")}))
	eq(dmg(ev, V), 33, "R1 Kick 33")
	eq(dmg(ev, "P3_kratos_fixture"), 17, "R1 Choke redirected by slot lock to Kratos: 17")
	eq(dmg(ev, "P1_spider_man"), 22, "R1 Strike on Spider-Man: 22 (CORRECTED from 43)")
	eq([s.get_c(V).hp, s.get_c("P3_kratos_fixture").hp, s.get_c("P1_spider_man").hp], [287, 118, 78], "after R1")
	check(s.get_c("P3_kratos_fixture").statuses.has("weaken"), "Kratos Weakened")
	eq(s.charge, 0, "R1 Charge 0")
	# Round 2
	next_round(s)
	eq([s.intents[0]["move"], s.intents[0]["target_slot"], s.intents[1]["move"]], ["saber_strike", 0, "saber_throw"], "R2 intents: Strike -> Spider-Man, Throw -> both")
	var f1 := BattleEngine.forecast_targets(s, V, "saber_strike", 0)
	var f2 := BattleEngine.forecast_targets(s, V, "saber_throw", -1)
	eq([int(f1[0]["damage"]), int(f2[0]["damage"]), int(f2[1]["damage"])], [43, 26, 15], "R2 forecasts: 43 + 26 on Spider-Man, 15 on Kratos")
	_notes.append("Vader sample R2: Spider-Man would take 69 at 78 HP and SURVIVE at 9 (prose: KO at 57 HP). The scenario keeps the prose's switch to Edward.")
	ev = BattleEngine.resolve_round(s, plan({"P1_spider_man": act("switch", "", 0, "P4_edward_elric"), "P3_kratos_fixture": act("move", "leviathan_axe_throw", 0)}))
	eq(dmg(ev, "P4_edward_elric", "saber_strike"), 23, "R2 Strike -> Edward 23")
	eq(dmg(ev, "P4_edward_elric", "saber_throw"), 14, "R2 Throw -> Edward 14")
	eq(dmg(ev, "P3_kratos_fixture", "saber_throw"), 15, "R2 Throw -> Kratos 15")
	eq(dmg(ev, V), 44, "R2 Weakened Axe 44 STRONG")
	eq([s.get_c(V).hp, s.get_c("P4_edward_elric").hp, s.get_c("P3_kratos_fixture").hp, s.charge], [243, 83, 103, 1], "after R2")
	check(not s.get_c("P3_kratos_fixture").statuses.has("weaken"), "Weaken expired end of R2")
	# Round 3
	next_round(s)
	eq([s.intents[0]["move"], s.intents[0]["target_slot"], s.intents[1]["move"], s.intents[1]["target_slot"]], ["force_choke", 1, "saber_strike", 0], "R3 intents: Choke -> Kratos (most damage), Strike -> Edward (lowest HP%)")
	ev = BattleEngine.resolve_round(s, plan({"P4_edward_elric": act("move", "transmute_blade", 0), "P3_kratos_fixture": act("move", "leviathan_axe_throw", 0)}, {"id": "haste", "target": "P3_kratos_fixture"}))
	eq(actor_order(ev), ["P3_kratos_fixture", "P4_edward_elric", V, V], "R3 order: Hasted Kratos, Edward, Vader x2")
	var vh := dmg_events(ev, V)
	eq([int(vh[0]["damage"]), int(vh[1]["damage"])], [59, 50], "R3 Axe 59 (full power), Blade 50")
	eq(dmg(ev, "P3_kratos_fixture"), 17, "R3 Choke -> Kratos 17")
	eq(dmg(ev, "P4_edward_elric"), 23, "R3 Strike -> Edward 23")
	eq([s.get_c(V).hp, s.get_c("P3_kratos_fixture").hp, s.get_c("P4_edward_elric").hp, s.charge], [134, 86, 60, 1], "after R3 (Charge 1 -> 0 -> 1)")
	eq(s.get_c(V).phase, 1, "phase 2 begins at 134 <= 160")
	# Round 4
	next_round(s)
	check(s.intents.any(func(i): return str(i["kind"]) == "charge" and str(i["move"]) == "dark_side_surge"), "R4: charging Dark Side Surge")
	check(s.intents.any(func(i): return str(i["move"]) == "saber_strike" and int(i["target_slot"]) == 0), "R4: Strike -> Edward")
	ev = BattleEngine.resolve_round(s, plan({"P4_edward_elric": act("move", "transmute_blade", 0), "P3_kratos_fixture": act("move", "leviathan_axe_throw", 0)}))
	vh = dmg_events(ev, V)
	eq([int(vh[0]["damage"]), int(vh[1]["damage"])], [50, 44], "R4 Blade 50, Weakened Axe 44")
	eq([s.get_c(V).hp, s.get_c("P4_edward_elric").hp, s.charge], [40, 37, 2], "after R4")
	# Round 5
	next_round(s)
	f = BattleEngine.forecast_targets(s, V, "dark_side_surge", -1)
	eq([int(f[0]["damage"]), int(f[1]["damage"])], [35, 37], "R5 Surge forecast: 35 Edward, 37 Kratos")
	ev = BattleEngine.resolve_round(s, plan({"P4_edward_elric": act("move", "transmute_blade", 0), "P3_kratos_fixture": act("move", "leviathan_axe_throw", 0)}))
	eq(s.result, "victory", "R5 Edward's Blade defeats Vader before the Surge")
	check(not of_type(ev, "action_started").any(func(e): return str(e["actor"]) == V), "Vader never acts in R5")


func t_input_map() -> void:
	for a in ["ui_accept", "ui_cancel", "ui_up", "ui_down", "ui_left", "ui_right", "matchup_ref"]:
		check(InputMap.has_action(a), "InputMap has '%s'" % a)
	var want := {"ui_accept": [KEY_ENTER, KEY_Z], "ui_cancel": [KEY_ESCAPE, KEY_X], "ui_up": [KEY_UP, KEY_W],
		"ui_down": [KEY_DOWN, KEY_S], "ui_left": [KEY_LEFT, KEY_A], "ui_right": [KEY_RIGHT, KEY_D], "matchup_ref": [KEY_TAB]}
	for a in want:
		if not InputMap.has_action(a):
			continue
		var keys: Array = []
		for e in InputMap.action_get_events(a):
			if e is InputEventKey:
				keys.append((e as InputEventKey).physical_keycode if (e as InputEventKey).physical_keycode != 0 else (e as InputEventKey).keycode)
		for k in want[a]:
			check(keys.has(k), "%s includes key %s" % [a, OS.get_keycode_string(k)])
	if InputMap.has_action("ui_focus_next"):
		var tab_focus := false
		for e in InputMap.action_get_events("ui_focus_next"):
			if e is InputEventKey and ((e as InputEventKey).keycode == KEY_TAB or (e as InputEventKey).physical_keycode == KEY_TAB):
				tab_focus = true
		check(not tab_focus, "Tab no longer moves focus (reserved for the matchup reference)")
