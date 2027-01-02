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
		"t_menu_contrast", "t_scan", "t_tonics", "t_teamup", "t_trust_data", "t_boss_phase", "t_ultimate", "t_priority_and_heal", "t_trainer_intro", "t_trainer_support", "t_sleep", "t_stat_stages", "t_enemy_scoring", "t_status_moves", "t_content_valid", "t_content_rejects_bad_data", "t_stone_chart", "t_damage_math", "t_luck", "t_xp_share", "t_trust_test",
		"t_turn_order", "t_switch_first", "t_guard", "t_uses_per_move", "t_knockouts_and_next_enemy",
		"t_replacement_and_defeat", "t_boss_charge", "t_clone_is_separate", "t_determinism",
		"t_every_fight_ends", "t_input_map", "t_sprite_sheets", "t_sound_files",
		"t_transform", "t_transform_strike", "t_items", "t_cure_items", "t_options_rejected",
		"t_progression_math", "t_give_xp", "t_levels_in_battle", "t_guard_menu", "t_dodge", "t_counter",
		"t_save_file", "t_town_map", "t_story_text", "t_story_data", "t_interiors", "t_hp_carry_over",
		"t_catching", "t_wild_data", "t_story_shinobi", "t_awake_catch", "t_wild_moods",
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

func t_stat_stages() -> void:
	for n in range(-6, 7):
		eq(Fighter.staged(840, n), 840 * (2 + n) / 2 if n >= 0 else 1680 / (2 - n), "stage multiplier %d" % n)
	var db := ContentDB.load_default()
	var s := battle(db, ["captain_america", "iron_man"], "first_fight")
	var f := s.fighter(0)
	var bash := db.get_move("shield_bash")
	f.stages["def"] = 6
	bash.chance = 100
	var events := BattleEngine.take_turn(s, {"kind": "move", "move": bash.id})
	check(of_type(events, "stat")[0]["text"].contains("won't go any higher"), "stat cap has its own message")
	BattleEngine.take_turn(s, {"kind": "switch", "to": 1})
	eq(f.stage_of("def"), 0, "switch clears stat stages")
	var foe := s.fighter(1)
	foe.stages["atk"] = 3
	foe.hp = 1
	BattleEngine.take_turn(s, {"kind": "move", "move": "laser"})
	eq(foe.stage_of("atk"), 0, "KO clears stages")
	for invalid in [
		{"stat": "unknown", "stages": 1, "target": "self", "chance": 100},
		{"stat": "atk", "stages": 0, "target": "self", "chance": 100},
		{"stat": "atk", "stages": 3, "target": "self", "chance": 100},
		{"stat": "atk", "stages": -1, "target": "party", "chance": 100},
	]:
		var errors: Array[String] = []
		MoveDef.from_dict({"id": "bad_stat", "name": "Bad Stat", "power": 20, "pp": 5, "stone": "neutral", "description": "Test", "effect": invalid}, errors, "test")
		check(not errors.is_empty(), "invalid stat effect rejected")
	var coach := battle(db, ["iron_man"], "route1_mara")
	coach.fighter(1).stages["def"] = 6
	check(BattleEngine.enemy_action(coach)["move"] != "shield_bash", "trainer avoids a maxed defense raise")


func t_sleep() -> void:
	var db := ContentDB.load_default()
	var s: BattleState = BattleEngine.create_battle(db, ["aerith_gainsborough", "iron_man"], "first_fight", {"bag": {"wake_bell": 1, "clear_charm": 1}})["state"]
	var actor := s.fighter(0)
	var foe := s.fighter(1)
	db.get_move("healing_wind").chance = 100
	BattleEngine._use_move(s, actor, "healing_wind", foe, false, [])
	eq(foe.sleep_turns, 2, "free sleep lasts two attempts")
	var ev: Array = []
	check(not BattleEngine._can_act_through_sleep(foe, ev) and not BattleEngine._can_act_through_sleep(foe, ev), "both sleep turns are skipped")
	check(BattleEngine._can_act_through_sleep(foe, ev) and foe.status == "", "wakes and acts next turn")
	var wake := {"kind":"item", "item":"wake_bell", "target":0}
	check(BattleEngine.check_action(s, wake) != "", "Wake Bell refuses an awake fighter")
	actor.status = "sleep"
	actor.sleep_turns = 3
	BattleEngine._use_item(s, wake, ev)
	check(actor.status == "" and actor.sleep_turns == 0, "Wake Bell clears sleep and its counter")
	actor.status = "sleep"
	BattleEngine._use_item(s, {"kind":"item", "item":"clear_charm", "target":0}, ev)
	check(actor.status == "", "Clear Charm cures sleep")
	check(ShopScreen.price_of("wake_bell") == 150, "Kogane sells Wake Bell at the single-cure price")
	actor.status = "sleep"
	actor.sleep_turns = 2
	BattleEngine.take_turn(s, {"kind": "switch", "to": 1})
	eq(actor.sleep_turns, 2, "switching preserves sleep on the bench")
	foe.hp = 1
	BattleEngine.take_turn(s, {"kind": "move", "move": "laser"})
	check(actor.status == "" and actor.sleep_turns == 0, "battle end clears status and sleep counters")
	s.luck = true
	var lengths: Dictionary = {}
	for seed_id in range(1, 21):
		s.seed = seed_id
		s.hits = 0
		foe.hp = 999
		foe.status = ""
		BattleEngine._use_move(s, actor, "healing_wind", foe, false, [])
		lengths[foe.sleep_turns] = true
		s.hits = 0
		foe.hp = 999
		foe.status = ""
		var prior := foe.sleep_turns
		BattleEngine._use_move(s, actor, "healing_wind", foe, false, [])
		eq(foe.sleep_turns, prior, "seed replays sleep length")
	check(lengths.has(1) and lengths.has(2) and lengths.has(3) and lengths.size() == 3, "leveled sleep ranges from one to three")
	foe.status = "burn"
	BattleEngine._use_move(s, actor, "healing_wind", foe, false, [])
	eq(foe.status, "burn", "sleep does not replace another status")


func t_trainer_support() -> void:
	var db := ContentDB.load_default()
	var enc := db.get_encounter("route1_mara")
	enc.bag["small_potion"] = 2
	enc.enemy_ids.assign(["captain_america", "flash"])
	var s: BattleState = BattleEngine.create_battle(db, ["thor"], enc.id)["state"]
	var foe := s.fighter(1)
	foe.hp = 1
	eq(BattleEngine.enemy_action(s)["kind"], "item", "trainer heals below 30 percent")
	var p := s.fighter(0)
	p.hp = 1
	check(BattleEngine.enemy_action(s)["kind"] != "item", "trainer attacks a nearly defeated player")
	p.hp = p.max_hp
	var item_events := BattleEngine.take_turn(s, {"kind": "guard", "style": "block"})
	check(not of_type(item_events, "heal").is_empty() and foe.hp > 1, "trainer healing uses battle events")
	foe.hp = 1
	check(BattleEngine.enemy_action(s)["kind"] != "item", "trainer heals each hero once")
	var swap: BattleState = BattleEngine.create_battle(db, ["thor"], enc.id)["state"]
	swap.active[1] = 1
	swap.fighter(0).def = db.get_character("captain_america")
	eq(BattleEngine.enemy_action(swap)["kind"], "switch", "disadvantaged trainer switches to a healthy teammate")
	var switched := BattleEngine.take_turn(swap, {"kind": "guard", "style": "block"})
	eq(of_type(switched, "switch")[0]["text"], "Mara sends out Captain America!", "trainer switch uses the same arrival line")
	check(swap.trainer_switched and swap.active[1] == 0 and BattleEngine.enemy_action(swap)["kind"] != "switch", "trainer makes only one switch")
	var ordinary := battle(db, ["thor"], "boss")
	check(ordinary.trainer_name.is_empty(), "Warden is exempt from trainer actions")


func t_trainer_intro() -> void:
	var db := ContentDB.load_default()
	var enc := db.get_encounter("route1_mara")
	enc.enemy_ids.assign(["captain_america", "flash"])
	var made := BattleEngine.create_battle(db, ["iron_man"], enc.id)
	var s: BattleState = made["state"]
	eq(made["events"][0]["text"], "Mara sends out Captain America!", "trainer intro comes before player send-out")
	s.fighter(1).hp = 1
	var result := BattleEngine.take_turn(s, {"kind": "move", "move": "laser"})
	eq(of_type(result, "send_out")[0]["text"], "Mara sends out The Flash!", "same trainer format after a KO")
	var errors: Array[String] = []
	EncounterDef.from_dict({"id": "bad_trainer", "name": "Test", "enemies": ["flash"], "trainer": " "}, errors, "test")
	check(not errors.is_empty(), "blank trainer is invalid")


func t_priority_and_heal() -> void:
	var db := ContentDB.load_default()
	var s := battle(db, ["flash"], "first_fight")
	var fast := s.fighter(0)
	fast.spd = 1
	s.fighter(1).spd = 99
	s.fighter(1).hp = 100
	var events := BattleEngine.take_turn(s, {"kind": "move", "move": "quick_hit"})
	eq(of_type(events, "move")[0]["uid"], fast.uid, "priority beats Speed in free mode")
	db.get_move(s.fighter(1).moves[0]).priority = 1
	s.fighter(1).hp = 100
	fast.hp = 100
	events = BattleEngine.take_turn(s, {"kind": "move", "move": "quick_hit"})
	eq(of_type(events, "move")[0]["side"], 1, "equal priority falls back to Speed")
	var errors: Array[String] = []
	var data := {"id": "qa_recover", "name": "Recover", "stone": "neutral", "power": 0, "pp": 5, "heal": 40, "description": "Recover health."}
	db.moves["qa_recover"] = MoveDef.from_dict(data, errors, "test")
	check(errors.is_empty(), "zero-power self-heal validates")
	for invalid in [{"power": 1}, {"heal": 0}, {"heal": 51}, {"priority": 0.5}, {"priority": -2}, {"priority": 3}]:
		errors.clear()
		var bad := data.duplicate()
		bad.merge(invalid, true)
		MoveDef.from_dict(bad, errors, "test")
		check(not errors.is_empty(), "rejects invalid healing or priority data")
	fast.moves.append("qa_recover")
	fast.pp["qa_recover"] = 5
	fast.hp = fast.max_hp - 1
	events.clear()
	BattleEngine._use_move(s, fast, "qa_recover", s.fighter(1), false, events)
	check(fast.hp == fast.max_hp and fast.pp["qa_recover"] == 4 and of_type(events, "heal").size() == 1, "heals only up to max HP")
	events.clear()
	BattleEngine._use_move(s, fast, "qa_recover", s.fighter(1), false, events)
	check(fast.pp["qa_recover"] == 3 and of_type(events, "heal_full")[0]["text"].contains("HP is full"), "full-HP heal still costs PP and gives its message")
	var trainer := battle(db, ["iron_man"], "route1_kenji")
	trainer.enemy_bag.clear()
	var foe := trainer.fighter(1)
	foe.moves.append("qa_recover")
	foe.pp["qa_recover"] = 5
	foe.hp = 1
	eq(BattleEngine.enemy_action(trainer)["move"], "qa_recover", "trainer heals below 30 percent")
	foe.heal_moves_used = 2
	check(BattleEngine.enemy_action(trainer)["move"] != "qa_recover", "trainer cannot use a third heal move")
	trainer.fighter(0).hp = 1
	if not foe.moves.has("quick_hit"):
		foe.moves[0] = "quick_hit"   # a trainer's hero carries 4 moves; make sure this one is among them
		foe.pp["quick_hit"] = 10
	eq(BattleEngine.enemy_action(trainer)["move"], "quick_hit", "trainer finishes with a lethal priority move")


func t_ultimate() -> void:
	var db := ContentDB.load_default()
	var s: BattleState = BattleEngine.create_battle(db, ["iron_man", "thor"], "first_fight", {"specials": ["ultimate"]})["state"]
	var actor := s.fighter(0)
	var foe := s.fighter(1)
	var ultimate := {"kind": "ultimate"}
	check(BattleEngine.check_action(s, ultimate) != "", "Ultimate starts empty")
	foe.max_hp = 999
	foe.hp = 999
	BattleEngine.take_turn(s, {"kind": "move", "move": "punch"})
	eq(actor.ultimate_meter, 2 * BattleEngine.ULTIMATE_PER_HIT, "one exchange charges on damage dealt and received")
	actor.ultimate_meter = 95
	BattleEngine.take_turn(s, {"kind": "move", "move": "punch"})
	eq(actor.ultimate_meter, 100, "meter caps at 100")
	eq(s.clone().fighter(0).ultimate_meter, 100, "clone keeps the meter")
	BattleEngine.take_turn(s, {"kind": "switch", "to": 1})
	eq(actor.ultimate_meter, 100, "bench keeps its meter")
	BattleEngine.take_turn(s, {"kind": "switch", "to": 0})
	check(BattleEngine.special_options(s).any(func(entry): return entry.id == "ultimate"), "full meter reveals Ultimate")
	check(BattleEngine.enemy_action(s)["kind"] != "ultimate", "enemy never uses Ultimate")
	var m := db.get_move(actor.def.ultimate)
	m.accuracy = 1
	var old_pp := int(actor.pp[m.id])
	s.luck = true
	var projected := BattleEngine.attack_luck(s.clone(), actor, m.id)
	var expected := BattleEngine.damage_against(db, actor, m.id, foe, int(projected["roll"]), bool(projected["crit"]), true)
	var normal := BattleEngine.damage_against(db, actor, m.id, foe, int(projected["roll"]), bool(projected["crit"]))
	actor.spd = 999
	var ev := BattleEngine.take_turn(s, ultimate)
	var landed := of_type(ev, "damage").filter(func(hit): return hit.side == 1)
	check(landed.size() == 1 and int(landed[0]["amount"]) == int(expected["damage"]) and int(expected["damage"]) > int(normal["damage"]), "Ultimate skips accuracy and uses boosted Stone damage")
	eq(actor.pp[m.id], old_pp, "Ultimate costs no PP")
	check(of_type(ev, "ultimate_meter")[0]["value"] == 0 and actor.ultimate_meter < 100, "Ultimate spends the meter")
	foe.hp = 1
	BattleEngine.take_turn(s, {"kind": "move", "move": "punch"})
	check(s.result == "victory" and actor.ultimate_meter == 0 and foe.ultimate_meter == 0, "battle end clears both meters")


func t_boss_phase() -> void:
	var db := ContentDB.load_default()
	for leveled in [false, true]:
		var o := {"levels": {"iron_man": 8}, "moves": {"iron_man": ["punch", "laser", "missiles", "flight_dive"]}, "enemy_level": 9, "seed": 15} if leveled else {}
		var s: BattleState = BattleEngine.create_battle(db, ["iron_man"], "boss", o)["state"]
		var foe := s.fighter(1)
		foe.atk = 1
		foe.def_stat = 20
		foe.max_hp = 300
		foe.hp = 151
		var p := s.fighter(0)
		p.atk = 40
		var attack := {"kind": "move", "move": "punch"}
		var events := BattleEngine.take_turn(s, attack)
		var phase_events := of_type(events, "phase")
		var stat_events := of_type(events, "stat")
		check(phase_events.size() == 1 and stat_events.size() == 1 and events.find(phase_events[0]) + 1 == events.find(stat_events[0]), "phase text comes before its Defense raise")
		eq(foe.stage_of("def"), 1, "crossing half HP raises Defense")
		eq(s.clone().fighter(1).phases_used, [50], "clone preserves the triggered phase")
		foe.hp = 151
		check(of_type(BattleEngine.take_turn(s, attack), "phase").is_empty(), "phase cannot repeat")
		var ko: BattleState = BattleEngine.create_battle(db, ["iron_man"], "boss", o)["state"]
		ko.fighter(1).max_hp = 2
		ko.fighter(1).hp = 2
		ko.fighter(0).atk = 999
		check(of_type(BattleEngine.take_turn(ko, attack), "phase").is_empty() and ko.result == "victory", "crossing through a knockout does not trigger a phase")
	var errors: Array[String] = []
	for bad in [
		{"at_hp": 100, "text": "Test", "effect": {"stat": "def", "stages": 1, "target": "self"}},
		{"at_hp": 50, "text": "Test", "effect": {"status": "burn"}},
		{"at_hp": 50, "text": "", "effect": {"stat": "def", "stages": 1, "target": "self"}},
		{"at_hp": 50, "text": "Test", "effect": {"stat": "def", "stages": 3, "target": "self"}},
	]:
		errors.clear()
		EncounterDef.from_dict({"id": "bad_phase", "name": "Test", "enemies": ["ink_warden"], "phases": [bad]}, errors, "test")
		check(not errors.is_empty(), "malformed phase rejected")


func t_trust_data() -> void:
	var db := ContentDB.load_default()
	for id in ["pedestal_kratos", "trust_spider_man"]:
		var enc := db.get_encounter(id)
		enc.bag["small_potion"] = 1
		var made := BattleEngine.create_battle(db, ["iron_man"], id)
		var s: BattleState = made["state"]
		check(s.trust and s.enemy_bag.is_empty(), "trust data excludes trainer items")
		check(str(made["events"][0]["text"]).ends_with("wants to test you!"), "trust intro from encounter data")
	var errors: Array[String] = []
	EncounterDef.from_dict({"id": "bad_trust", "name": "Test", "enemies": ["flash"], "trust": "yes"}, errors, "test")
	check("\n".join(errors).contains("trust must be a boolean"), "trust rejects a string value")


func t_teamup() -> void:
	var db := ContentDB.load_default()
	var action := {"kind": "teamup", "to": 1}
	for party in [["iron_man", "captain_america"], ["captain_america", "iron_man"], ["iron_man", "thor"]]:
		var made := BattleEngine.create_battle(db, party, "first_fight", {"specials": ["teamup"]})
		var s: BattleState = made["state"]
		var p := s.fighter(0)
		var partner: Fighter = s.teams[0][1]
		var foe := s.fighter(1)
		foe.hp = 999
		var replay := s.clone()
		var old_pp := [p.pp.duplicate(), partner.pp.duplicate()]
		var events := BattleEngine.take_turn(s, action)
		eq(events, BattleEngine.take_turn(replay, action), "free team-up replays exactly")
		var named: bool = not party.has("thor")
		eq(of_type(events, "teamup")[0]["name"], "Shield Ricochet Beam" if named else "", "named combo works in either order")
		var hits := of_type(events, "damage").filter(func(hit): return hit["side"] == 1)
		eq(hits.size(), 2, "both heroes have a recorded hit")
		for i in hits.size():
			var source: Fighter = s.teams[0][i]
			var strongest: String = {"iron_man": "mega_beam", "captain_america": "hero_charge", "thor": "thunderstorm"}[source.def.id]
			var base := int(BattleEngine.damage_against(db, source, strongest, foe)["damage"])
			eq(int(hits[i]["amount"]), base * 6 / 5 if named else base, "each hit uses its own stats and the named multiplier")
		check([p.pp, partner.pp] == old_pp and s.fighter(0) == p and not partner.fought, "team-up spends no PP and leaves the lead and XP eligibility")
		check(BattleEngine.check_action(s.clone(), action) != "", "used team-up stays spent, including in clone")
	var ko: BattleState = BattleEngine.create_battle(db, ["iron_man", "thor"], "first_fight", {"specials": ["teamup"]})["state"]
	var benched: Fighter = ko.teams[0][1]
	benched.hp = 0
	check(BattleEngine.check_action(ko, action) != "", "knocked-out bench is refused")
	benched.hp = 1
	ko.fighter(1).hp = 1
	check(of_type(BattleEngine.take_turn(ko, action), "teamup_partner").is_empty(), "the partner stays out of playback after a first-hit KO")
	check(BattleEngine.check_action(battle(db, ["iron_man", "thor"], "first_fight"), action) != "", "free fights must explicitly opt in")
	var solo: BattleState = BattleEngine.create_battle(db, ["iron_man"], "first_fight", {"specials": ["teamup"]})["state"]
	check(BattleEngine.check_action(solo, action) != "", "empty bench is refused")
	db.load_files([], [{"team_ups": [{"pair": ["captain_america", "iron_man"], "name": "Duplicate"}, {"pair": ["iron_man", "missing_hero"], "name": "Unknown"}]}])
	check("\n".join(db.errors).contains("duplicate team-up pair"), "reverse duplicates are rejected")
	check("\n".join(db.errors).contains("unknown Humanmon"), "unknown pair members are rejected")


func t_tonics() -> void:
	var db := ContentDB.load_default()
	var bag := {"power_tonic": 1, "guard_tonic": 1, "swift_tonic": 1, "star_salve": 1}
	var s: BattleState = BattleEngine.create_battle(db, ["iron_man", "thor"], "first_fight", {"bag": bag})["state"]
	var fighter := s.fighter(0)
	for pair in [["power_tonic", "atk"], ["guard_tonic", "def"], ["swift_tonic", "spd"]]:
		var item: String = pair[0]
		var stat: String = pair[1]
		var use := {"kind": "item", "target": 0, "item": item}
		fighter.stages[stat] = 6
		var turn := s.turn
		var refused := BattleEngine.take_turn(s, use)
		check(s.turn == turn and s.bag[item] == 1 and not of_type(refused, "error").is_empty(), "a capped tonic is refused for free")
		fighter.stages[stat] = 0
		var events: Array = []
		BattleEngine._use_item(s, use, events)
		eq(fighter.stage_of(stat), 1, "tonic raises the correct stat by one")
		check(not of_type(events, "stat").is_empty() and not s.bag.has(item), "tonic emits a badge event and consumes the item")
		check(ShopScreen.price_of(item) == 250, "tonic is sold for G250")
	fighter.status = "sleep"
	fighter.sleep_turns = 3
	fighter.hp = 1
	var effects: Array = []
	BattleEngine._use_item(s, {"kind": "item", "target": 0, "item": "star_salve"}, effects)
	check(fighter.hp == fighter.max_hp and fighter.status == "" and fighter.sleep_turns == 0, "salve completely heals and cures")
	check(of_type(effects, "heal").size() == 1 and of_type(effects, "cure").size() == 1, "salve reuses ordinary heal and cure playback")
	eq(ShopScreen.price_of("star_salve"), 0, "Star Salve is a find, not Mart stock")
	for c: CharacterDef in db.characters.values():
		check(db.get_item("star_salve").amount >= Progression.hp_at(c.hp, Progression.MAX_LEVEL), "field salve covers the whole authored roster")


func t_scan() -> void:
	var db := ContentDB.load_default()
	var s: BattleState = BattleEngine.create_battle(db, ["iron_man"], "first_fight", {"specials": ["scan"]})["state"]
	var before := s.snapshot()
	var event: Dictionary = BattleEngine.scan(s)[0]
	eq(event["type"], "scan", "scan is the only event")
	eq(event["index"], s.active[1], "scan identifies the active foe")
	eq(s.snapshot(), before, "scan takes no turn and changes no ordinary combat state")
	eq(BattleEngine.scan(s.clone())[0]["type"], "error", "cloning preserves the spent scan")
	eq(BattleEngine.scan(s)[0]["type"], "error", "cannot scan twice")
	check(BattleEngine.enemy_action(s)["kind"] != "scan", "enemy never scans")


func t_enemy_scoring() -> void:
	var db := ContentDB.load_default()
	var s := battle(db, ["iron_man"], "boss")
	var boss := s.fighter(1)
	s.turn = boss.def.charge_every
	eq(BattleEngine.enemy_action(s)["kind"], "charge", "boss charge schedule")
	s.turn = 1
	var strong := db.get_move("laser")
	var neutral := db.get_move("punch")
	strong.power = neutral.power
	for stone in Stones.WHEEL:
		if Stones.effect(stone,s.fighter(0).def.stone) == Stones.SUPER:
			strong.stone = stone
			break
	boss.moves.assign(["punch","laser"])
	eq(BattleEngine.enemy_action(s)["move"], "laser", "effective attack beats neutral at equal power")
	var spar := battle(db,["iron_man"],BattleEngine.ROUTE1_SPAR)
	eq(BattleEngine.enemy_action(spar)["move"], "instant_transmission_strike", "scripted Goku opener")


func t_status_moves() -> void:
	var db := ContentDB.load_default()
	var state := battle(db, ["thor"], "boss")
	var actor := state.fighter(0)
	var target := state.fighter(1)
	var move := db.get_move("lightning")
	move.accuracy = 1
	move.chance = 100
	var events := []
	BattleEngine._use_move(state, actor, move.id, target, false, events)
	check(of_type(events,"miss").is_empty() and target.status == "stun", "free mode hits and guaranteed stun applies")
	eq(target.effective_speed(), maxi(1,target.spd / 2), "stun halves speed")
	state.luck = true
	var saw_skip := false
	var saw_miss := false
	for i in range(64):
		state.seed = i
		events.clear()
		BattleEngine._use_move(state, target, target.moves[0], actor, false, events)
		saw_skip = saw_skip or not of_type(events,"stunned").is_empty()
		events.clear()
		BattleEngine._use_move(state, actor, move.id, target, false, events)
		saw_miss = saw_miss or not of_type(events,"miss").is_empty()
		if saw_miss and saw_skip:
			break
	check(saw_miss and saw_skip, "leveled seed rolls produce misses and stun skips")
	state.luck = false
	actor.status = "burn"
	actor.hp = actor.max_hp
	var expected := BattleEngine.compute(move.power,maxi(1,actor.atk/2),target.def_stat,move.stone,actor.def.stone,target.def.stone,false,false,actor.level)
	eq(BattleEngine.damage_against(db,actor,move.id,target)["damage"], expected["damage"], "burn halves attack")
	target.charging = false
	state.turn = target.def.charge_every
	events = BattleEngine.take_turn(state, {"kind":"move","move":"lightning"})
	check(not of_type(events,"burn").is_empty() and of_type(events,"burn")[0]["hp_lost"] == maxi(1,actor.max_hp/16), "burn ticks at turn end")
	for invalid in [{"accuracy":0},{"accuracy":101},{"effect":{"status":"freeze","chance":20}},{"effect":{"status":"burn","chance":1.5}}]:
		var data := {"id":"sample","name":"Sample","description":"sample","power":20,"pp":5,"stone":"neutral"}
		data.merge(invalid,true)
		var errors: Array[String] = []
		MoveDef.from_dict(data,errors,"test")
		check(not errors.is_empty(),"reject invalid move metadata")


func t_content_valid() -> void:
	var db := ContentDB.load_default()
	check(db.is_valid(), "default content is valid: %s" % str(db.errors))
	for id in SIX:
		check(db.characters.has(id), "has %s" % id)
		var c: CharacterDef = db.characters.get(id)
		if c != null:
			eq(c.moves.size(), 6, "%s has 6 moves (4 first ones + 2 from hero_new_moves.json)" % id)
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
	# Pokemon formula at level 50: Iron Man ATK stat 103, Smudge DEF stat 68, Ink Warden ATK/DEF 89, Iron Man DEF 75.
	eq(Progression.stat_at(14, 50), 103, "ATK 14 at level 50 = 2*98*50/100+5 = 103")
	eq(Progression.stat_at(9, 50), 68, "DEF 9 at level 50 = 68")
	# Laser (Mind 45) on Smudge: (22*45*103/68)/50+2 = 31, x1.5 same Stone = 46, x2 super = 92
	eq(int(BattleEngine.compute(45, 103, 68, "mind", "mind", "space", false, false, 50)["damage"]), 92, "Laser on Smudge")
	# Punch (plain 35): (22*35*103/68)/50+2 = 25
	eq(int(BattleEngine.compute(35, 103, 68, "neutral", "mind", "space", false, false, 50)["damage"]), 25, "Punch on Smudge")
	# Not very effective: Laser on Ink Warden (Soul, DEF 89): 24 x1.5 = 36 x0.5 = 18
	var r := BattleEngine.compute(45, 103, 89, "mind", "mind", "soul", false, false, 50)
	eq(int(r["damage"]), 18, "Laser on Ink Warden")
	eq(str(r["effect"]), Stones.WEAK, "Mind on Soul is not very effective")
	# Ink Flood (Soul 90) by Warden on Iron Man: 144; guarded = 72
	eq(int(BattleEngine.compute(90, 89, 75, "soul", "soul", "mind", false, false, 50)["damage"]), 144, "Ink Flood on Iron Man")
	eq(int(BattleEngine.compute(90, 89, 75, "soul", "soul", "mind", true, false, 50)["damage"]), 72, "Guard halves Ink Flood")
	# Luck: a critical hit is x1.5, the roll is 85-100%
	eq(int(BattleEngine.compute(35, 103, 68, "neutral", "mind", "space", false, false, 50, 100, true)["damage"]), 37, "critical Punch = 25 x1.5 -> 37")
	eq(int(BattleEngine.compute(35, 103, 68, "neutral", "mind", "space", false, false, 50, 85)["damage"]), 21, "lowest roll: 25 x85% -> 21")
	check(bool(BattleEngine.compute(35, 103, 68, "neutral", "mind", "space", false, false, 50, 100, true)["crit"]), "the result says it was a critical hit")
	# Level matters: the same stats at level 5 do far less
	check(int(BattleEngine.compute(35, 103, 68, "neutral", "mind", "space", false, false, 5)["damage"]) < 10, "low-level attacker hits softly")
	# Always at least 1
	eq(int(BattleEngine.compute(1, 1, 99, "neutral", "mind", "soul", true, false, 1)["damage"]), 1, "minimum damage is 1")
	check(not bool(BattleEngine.compute(35, 103, 68, "neutral", "neutral", "space", false)["same_stone"]), "plain moves never get the same-Stone bonus")

func t_luck() -> void:
	var db := content()
	# Leveled battles roll 85-100% and can crit (1 in 24); the same seed replays exactly.
	var amounts := []
	var crits := 0
	for seed in 40:
		var r := BattleEngine.create_battle(db, ["iron_man"], "t_slow", {"levels": {"iron_man": 30}, "moves": {"iron_man": ["punch", "laser"]}, "enemy_level": 30, "seed": seed})
		var st: BattleState = r["state"]
		check(st.luck, "leveled battle has luck")
		var full := int(BattleEngine.damage_against(db, st.fighter(0), "punch", st.fighter(1))["damage"])
		var ev := BattleEngine.take_turn(st, {"kind": "move", "move": "punch"})
		var hit: Dictionary = of_type(ev, "damage").filter(func(e): return int(e["side"]) == 1)[0]
		var amt := int(hit["amount"])
		if bool(hit.get("crit", false)):
			crits += 1
			check(amt >= full * 3 / 2 * 85 / 100 - 1 and amt <= full * 3 / 2, "crit is x1.5 with a roll (%d vs %d)" % [amt, full])
		else:
			check(amt >= full * 85 / 100 - 1 and amt <= full, "roll stays within 85-100%% (%d vs %d)" % [amt, full])
		amounts.append(amt)
	check(amounts.min() < amounts.max(), "damage varies from battle to battle")
	check(crits < 20, "critical hits are rare (%d of 40)" % crits)
	var a := BattleEngine.create_battle(db, ["iron_man"], "t_slow", {"levels": {"iron_man": 30}, "enemy_level": 30, "seed": 7})["state"] as BattleState
	var b := BattleEngine.create_battle(db, ["iron_man"], "t_slow", {"levels": {"iron_man": 30}, "enemy_level": 30, "seed": 7})["state"] as BattleState
	for i in 3:
		BattleEngine.take_turn(a, {"kind": "move", "move": "punch"})
		BattleEngine.take_turn(b, {"kind": "move", "move": "punch"})
	eq(var_to_str(a.snapshot()), var_to_str(b.snapshot()), "the same seed and choices give the same battle")
	# A level gap matters: level 5 vs a level 20 opponent barely scratches it.
	var gap := BattleEngine.create_battle(db, ["iron_man"], "t_slow", {"levels": {"iron_man": 5}, "enemy_level": 20})["state"] as BattleState
	gap.luck = false
	var low := int(BattleEngine.damage_against(db, gap.fighter(0), "laser", gap.fighter(1))["damage"])
	var even := BattleEngine.create_battle(db, ["iron_man"], "t_slow", {"levels": {"iron_man": 20}, "enemy_level": 20})["state"] as BattleState
	var same := int(BattleEngine.damage_against(db, even.fighter(0), "laser", even.fighter(1))["damage"])
	check(low * 2 < same, "a level-5 attacker does far less than a level-20 one (%d vs %d)" % [low, same])


func t_xp_share() -> void:
	var db := content()
	var p := Progression.new_progress(db)
	var ev := Progression.give_xp_events(p, db, ["iron_man", "thor"], 100, ["iron_man"])
	var gains: Array = ev.filter(func(e): return e["kind"] == "gain")
	eq(int(gains[0]["xp"]), 100, "the one who fought gets all the XP")
	eq(int(gains[1]["xp"]), 50, "the bench gets half (XP Share)")
	var s := battle_opt(db, ["iron_man", "thor"], "t_slow", {"levels": {"iron_man": 5, "thor": 5}})
	eq(Progression.fought_ids(s), ["iron_man"], "only the lead has fought at the start")
	BattleEngine.take_turn(s, {"kind": "switch", "to": 1})
	eq(Progression.fought_ids(s), ["iron_man", "thor"], "switching in counts as fighting")


func t_trust_test() -> void:
	var db := ContentDB.load_default()
	if not db.encounters.has("pedestal_kratos"):
		return
	# Kratos at Lv30 tests a Lv14 team: he holds back (at most TRUST_HIT % of your HP per hit) but never yields.
	var s: BattleState = BattleEngine.create_battle(db, ["thor"], "pedestal_kratos", {"levels": {"thor": 14}, "enemy_level": 30, "trust": true, "seed": 3})["state"]
	check(s.trust and s.fighter(1).level == 30, "trust test keeps the hero at full level")
	var hits := of_type(BattleEngine.take_turn(s, {"kind": "move", "move": "slam"}), "damage").filter(func(e): return int(e["side"]) == 0)
	for h in hits:
		check(int(h["hp_lost"]) <= s.fighter(0).max_hp * BattleEngine.TRUST_HIT / 100, "a trust hit takes at most 30%% of your HP (%d)" % int(h["hp_lost"]))
	check(not s.trust_yields, "Kratos's trust test is fought to 0 HP")
	s.fighter(0).hp = s.fighter(0).max_hp
	s.fighter(1).hp = s.fighter(1).max_hp / 2 + 3
	var ev := BattleEngine.take_turn(s, {"kind": "move", "move": "hammer_throw"})
	eq(of_type(ev, "yield").size(), 0, "Kratos does not yield at half HP")
	check(s.result == "" and s.fighter(1).alive(), "Kratos keeps fighting below half HP")
	s.fighter(0).hp = s.fighter(0).max_hp
	s.fighter(1).hp = 1
	ev = BattleEngine.take_turn(s, {"kind": "move", "move": "hammer_throw"})
	eq(s.result, "victory", "knocking Kratos out wins his trust test")
	# Spider-Man still yields at half HP.
	var spidey: BattleState = BattleEngine.create_battle(db, ["thor"], "trust_spider_man", {"levels": {"thor": 14}, "enemy_level": 10, "seed": 3})["state"]
	check(spidey.trust and spidey.trust_yields, "Spider-Man's trust test still ends with a yield")
	spidey.fighter(1).hp = spidey.fighter(1).max_hp / 2 + 3
	ev = BattleEngine.take_turn(spidey, {"kind": "move", "move": "hammer_throw"})
	eq(of_type(ev, "yield").size(), 1, "dropping Spider-Man to half HP makes him yield")
	eq(spidey.result, "victory", "a yield counts as winning the trust test")
	var bad: Array[String] = []
	EncounterDef.from_dict({"id": "bad_yield", "name": "Test", "enemies": ["flash"], "trust": true, "yields": "no"}, bad, "test")
	check("\n".join(bad).contains("yields must be a boolean"), "yields rejects a string value")
	var plain: BattleState = BattleEngine.create_battle(db, ["thor"], "route1_mara", {"levels": {"thor": 14}, "enemy_level": 6})["state"]
	check(not plain.trust, "ordinary battles are not trust tests")
	var explicit: BattleState = BattleEngine.create_battle(db, ["thor"], "route1_mara", {"trust": true})["state"]
	check(explicit.trust and explicit.enemy_bag.is_empty(), "an explicit trust option still works on unflagged data")
	var burned: BattleState = BattleEngine.create_battle(db, ["thor"], "trust_spider_man", {"trust": true})["state"]
	var hero := burned.fighter(1)
	hero.hp = hero.max_hp / 2 + 1
	hero.status = "burn"
	var ticks := BattleEngine.take_turn(burned, {"kind": "guard", "style": "block"})
	eq(of_type(ticks, "burn").size(), 1, "burn reaches the trust threshold on a guarded turn")
	eq(of_type(ticks, "yield").size(), 1, "burn triggers one surrender")
	eq(of_type(ticks, "ko").size(), 1, "surrender resolves the opponent once")
	eq(burned.result, "victory", "burn surrender wins the trust test")



func t_turn_order() -> void:
	var db := content()
	# Flash (SPD 16) vs slow dummy (SPD 1): Flash first
	var s := battle(db, ["flash"], "t_slow")
	var mv := of_type(BattleEngine.take_turn(s, {"kind": "move", "move": "quick_hit"}), "move")
	eq(int(mv[0]["side"]), 0, "faster Humanmon attacks first")
	# Iron Man (SPD 11) vs Scrawl (SPD 12): Scrawl first
	s = battle(db, ["iron_man"], "blot_pair")
	s.fighter(1).hp = 1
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
	s.fighter(1).hp = 1          # Pokemon numbers: a same-level fight takes a few hits, so start Smudge on its last legs
	var ev := BattleEngine.take_turn(s, {"kind": "move", "move": "laser"})
	eq(of_type(ev, "effect").size(), 1, "super effective message shown")
	eq(str(of_type(ev, "effect")[0]["text"]), "It's super effective!", "message text")
	eq(of_type(ev, "ko").size(), 1, "Smudge is knocked out")
	eq(of_type(ev, "move").size(), 1, "a knocked-out enemy doesn't get to attack")
	eq(s.result, "victory", "beating the only enemy wins")
	check(BattleEngine.check_action(s, {"kind": "move", "move": "punch"}) != "", "no actions after the battle ends")
	s = battle(db, ["iron_man"], "blot_pair")
	s.fighter(1).hp = 1
	ev = BattleEngine.take_turn(s, {"kind": "move", "move": "laser"})
	eq(str(ev[ev.size() - 1]["type"]), "send_out", "next enemy comes out")
	eq(s.active[1], 1, "Scrawl is now the enemy")
	eq(s.result, "", "battle continues")


func t_replacement_and_defeat() -> void:
	var db := content()
	var s := battle(db, ["iron_man", "thor"], "t_crusher")
	s.fighter(0).hp = 1
	var ev := BattleEngine.take_turn(s, {"kind": "move", "move": "punch"})
	eq(of_type(ev, "ko").size(), 1, "Iron Man is knocked out")
	eq(s.phase, "replace", "you must pick who goes next")
	eq(str(ev[ev.size() - 1]["type"]), "need_replacement", "game asks who goes next")
	check(BattleEngine.check_action(s, {"kind": "move", "move": "punch"}) != "", "can't attack while choosing a replacement")
	check(str(BattleEngine.choose_replacement(s, 0)[0]["type"]) == "error", "can't send out a knocked-out Humanmon")
	BattleEngine.choose_replacement(s, 1)
	eq(s.fighter(0).def.id, "thor", "Thor comes out")
	eq(s.phase, "choose", "back to choosing")
	s.fighter(0).hp = 1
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
	# Ink Flood on Cap (level 50: Warden ATK 89, Cap DEF 103): (22*90*89/103)/50+2 = 36 x1.5 = 54; guarded -> 27
	eq(hp_before - s.fighter(0).hp, 27, "Guard halves Ink Flood on Cap (54 -> 27)")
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
	# Every sheet named in the data must be a 384x256 or 768x512 Arcade Sprite Studio sheet (6x4 frames).
	var db := ContentDB.load_default()
	var count := 0
	for id in db.characters:
		var c: CharacterDef = db.characters[id]
		for path in [c.sheet, c.sheet_transform]:
			if path == "":
				continue
			count += 1
			var tex: Texture2D = load(path)
			eq(FighterSprite.check_sheet(tex), "", "%s sheet %s is 384x256 or 768x512" % [id, path])
			if tex != null:
				var img := tex.get_image()
				check(img.detect_alpha() != Image.ALPHA_NONE and img.get_pixel(0, 0).a == 0.0, "%s sheet has a transparent background" % id)
	check(count >= 18, "all 9 heroes have normal + transform sheets (found %d)" % count)
	for id in ContentDB.ROSTER:
		check(db.get_character(id) != null and db.get_character(id).sheet != "", "%s is in the game with art" % id)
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
	for n in ["menu_move", "menu_select", "menu_back", "attack", "hit", "hit_super", "hit_weak", "faint", "guard", "send_out", "charge", "victory", "defeat", "transform", "heal", "level_up", "dodge", "bump", "encounter", "star", "flash", "door"]:
		var path := "res://assets/sfx/%s.wav" % n
		check(ResourceLoader.exists(path) and load(path) is AudioStreamWAV, "sound %s exists" % n)


const ALL_ON := {"specials": ["transform"], "bag": {"small_potion": 3, "big_potion": 1, "ether": 2, "revive_shard": 1}}


func battle_opt(db: ContentDB, party: Array, enc: String, opts: Dictionary) -> BattleState:
	var r := BattleEngine.create_battle(db, party, enc, opts)
	check(r["state"] != null, "battle %s created (%s)" % [enc, str(r["errors"])])
	if r["state"] != null:
		(r["state"] as BattleState).luck = false   # exact numbers here; t_luck checks the rolls
	return r["state"]


func t_transform() -> void:
	var db := content()
	# Locked by default (in the story it is unlocked later).
	var locked := battle(db, ["iron_man"], "first_fight")
	eq(BattleEngine.check_action(locked, {"kind": "transform"}), "Transform isn't unlocked yet.", "Transform starts locked")
	var s := battle_opt(db, ["iron_man", "spider_man"], "first_fight", ALL_ON)
	var me := s.fighter(0)
	eq(me.max_hp, 155, "Iron Man at level 50 has 95 + 50 + 10 = 155 HP")
	eq(BattleEngine.transform_cost(me), 31, "Iron Man's Transform costs 20% of 155 = 31 HP")
	eq(BattleEngine.check_action(s, {"kind": "transform"}), "", "Transform allowed when unlocked")
	var ev := BattleEngine.take_turn(s, {"kind": "transform"})
	eq(str(ev[0]["type"]), "transform", "Transform happens before the enemy attacks")
	eq(str(ev[0]["form"]), "War Machine Armor", "Iron Man becomes War Machine Armor")
	check(me.transformed, "Iron Man is transformed")
	var smudge_hit := int(of_type(ev, "damage")[0]["amount"])
	eq(me.hp, 155 - 31 - smudge_hit, "HP = 155 - 31 (cost) - Smudge's hit")
	eq(BattleEngine.check_action(s, {"kind": "transform"}), "Iron Man has already transformed.", "only once per battle")
	# Damage x1.5: Laser on Smudge was 92, transformed 92 x1.5 = 138
	eq(int(BattleEngine.compute(45, 103, 68, "mind", "mind", "space", false, true, 50)["damage"]), 138, "transformed Laser does 138")
	var ev2 := BattleEngine.take_turn(s, {"kind": "move", "move": "laser"})
	eq(int(of_type(ev2, "damage")[0]["amount"]), 138, "transformed Laser hits Smudge for 138")
	eq(s.result, "victory", "and wins")
	# Not enough HP: needs MORE than the cost.
	var s2 := battle_opt(db, ["spider_man"], "first_fight", ALL_ON)
	s2.fighter(0).hp = 32       # Spider-Man at level 50: 160 HP, cost 32
	eq(BattleEngine.check_action(s2, {"kind": "transform"}), "Not enough HP to transform (needs more than 32).", "can't transform at 32 HP or less")
	s2.fighter(0).hp = 33
	eq(BattleEngine.check_action(s2, {"kind": "transform"}), "", "can transform at 33 HP")
	# Stays transformed after switching out and back in.
	var s3 := battle_opt(db, ["iron_man", "spider_man"], "t_slow", ALL_ON)
	BattleEngine.take_turn(s3, {"kind": "transform"})
	BattleEngine.take_turn(s3, {"kind": "switch", "to": 1})
	BattleEngine.take_turn(s3, {"kind": "switch", "to": 0})
	check(s3.fighter(0).transformed, "still transformed after switching back in")
	check(not s3.teams[0][1].transformed, "Spider-Man did not transform")
	var opts := BattleEngine.special_options(s3)
	eq(opts.size(), 2, "SPECIAL menu has Transform and SPECIAL MOVES")
	eq(str(opts[1]["id"]), "arts", "SPECIAL MOVES comes after Transform")
	check(not bool(opts[0]["enabled"]) and str(opts[0]["reason"]).contains("already"), "menu shows why Transform is off")


## TRANSFORM picked together with a move: the form strikes the same turn (review fix, Dec 2026).
func t_transform_strike() -> void:
	var db := content()
	var s := battle_opt(db, ["iron_man", "spider_man"], "first_fight", ALL_ON)
	var me := s.fighter(0)
	eq(BattleEngine.check_action(s, {"kind": "transform", "move": "not_a_move"}), "Iron Man doesn't know that move.", "the move with TRANSFORM is checked")
	var before := int(me.pp["laser"])
	var preview: Array = BattleEngine.move_options(s, true)
	check(preview.size() == BattleEngine.move_options(s).size(), "the FIGHT list after TRANSFORM shows the same moves")
	eq(BattleEngine.check_action(s, {"kind": "transform", "move": "laser"}), "", "TRANSFORM + Laser is allowed")
	var ev := BattleEngine.take_turn(s, {"kind": "transform", "move": "laser"})
	eq(str(ev[0]["type"]), "transform", "the transform comes first")
	check(me.transformed, "Iron Man is transformed")
	var hits: Array = of_type(ev, "damage")
	check(not hits.is_empty() and int(hits[0]["amount"]) == 138, "the transformed Laser lands the same turn for 138 (%s)" % str(hits))
	eq(int(me.pp["laser"]), before - 1, "Laser spends one use")
	eq(s.result, "victory", "and wins in one turn")
	# asleep: the transform waits, and no attack comes out of the same pick
	var s2 := battle_opt(db, ["iron_man"], "t_slow", ALL_ON)
	s2.fighter(0).status = "sleep"
	s2.fighter(0).sleep_turns = 2
	var ev2 := BattleEngine.take_turn(s2, {"kind": "transform", "move": "laser"})
	check(not s2.fighter(0).transformed, "a sleeping hero doesn't transform")
	eq(of_type(ev2, "asleep").size(), 1, "and only one 'fast asleep' line")


func t_items() -> void:
	var db := content()
	var s := battle_opt(db, ["iron_man", "spider_man"], "t_slow", ALL_ON)
	eq(BattleEngine.item_options(s).size(), 4, "4 kinds of items in the test bag")
	eq(BattleEngine.check_action(s, {"kind": "item", "item": "small_potion", "target": 0}), "Can't use Small Potion on Iron Man (HP is full).", "no potion at full HP")
	s.fighter(0).hp = 50
	var ev := BattleEngine.take_turn(s, {"kind": "item", "item": "small_potion", "target": 0})
	eq(str(ev[0]["type"]), "item", "item is used first")
	eq(str(ev[1]["text"]), "Iron Man got back 20 HP.", "potion message")
	eq(int(s.bag["small_potion"]), 2, "one potion used")
	var hp_now := s.fighter(0).hp
	s.fighter(0).hp = s.fighter(0).max_hp - 5
	BattleEngine.take_turn(s, {"kind": "item", "item": "big_potion", "target": 0})
	check(s.fighter(0).hp <= s.fighter(0).max_hp, "potion never goes above max HP (%d)" % s.fighter(0).hp)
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
	r.fighter(0).hp = 1
	BattleEngine.take_turn(r, {"kind": "move", "move": "punch"})
	check(not r.teams[0][0].alive(), "Crusher knocks out Iron Man")
	BattleEngine.choose_replacement(r, 1)
	var targets := BattleEngine.item_targets(r, "revive_shard")
	check(bool(targets[0]["enabled"]) and not bool(targets[1]["enabled"]), "Revive Shard only works on the knocked-out one")
	var ev3 := BattleEngine.take_turn(r, {"kind": "item", "item": "revive_shard", "target": 0})
	eq(r.teams[0][0].hp, 78, "revived with half of 155 = 77.5 -> 78 HP")
	eq(str(ev3[1]["text"]), "Iron Man is back in the fight with 78 HP!", "revive message")
	check(bool(BattleEngine.item_targets(r, "small_potion")[0]["enabled"]), "revived Humanmon can be healed")


func t_cure_items() -> void:
	var db := content()
	check(db.items.has("burn_balm") and db.get_item("burn_balm").kind == "cure" and db.get_item("clear_charm").status == "any", "the three cure items load")
	var s := battle_opt(db, ["iron_man", "spider_man"], "t_slow", {"bag": {"burn_balm": 1, "jolt_tonic": 1, "clear_charm": 1}})
	eq(BattleEngine.check_action(s, {"kind": "item", "item": "burn_balm", "target": 0}), "Can't use Burn Balm on Iron Man (nothing to cure).", "no cure without a status")
	eq(int(s.bag["burn_balm"]), 1, "a refused cure costs nothing")
	s.fighter(0).status = "stun"
	eq(BattleEngine.check_action(s, {"kind": "item", "item": "burn_balm", "target": 0}), "Can't use Burn Balm on Iron Man (not burned).", "Burn Balm doesn't cure stun")
	var ev := BattleEngine.take_turn(s, {"kind": "item", "item": "jolt_tonic", "target": 0})
	var cures := of_type(ev, "cure")
	check(cures.size() == 1 and str(cures[0]["text"]) == "Iron Man can move freely again!" and str(cures[0]["status"]) == "stun", "Jolt Tonic cures stun with a message")
	check(s.fighter(0).status == "" and not s.bag.has("jolt_tonic"), "status cleared and the tonic used up")
	s.fighter(0).status = "burn"
	BattleEngine.take_turn(s, {"kind": "item", "item": "clear_charm", "target": 0})
	check(s.fighter(0).status == "" and not s.bag.has("clear_charm"), "Clear Charm cures a burn")
	s.teams[0][1].status = "burn"
	eq(BattleEngine.check_action(s, {"kind": "item", "item": "burn_balm", "target": 1}), "", "a cure works on a benched teammate too")
	# Kogane Mart sells the two single cures, next to the potions
	var shops: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/shops.json"))["shops"]
	var kogane_ids: Array = (shops["kogane"]["stock"] as Array).map(func(x: Dictionary) -> String: return str(x["id"]))
	check(kogane_ids.has("burn_balm") and kogane_ids.has("jolt_tonic") and not kogane_ids.has("clear_charm"), "Kogane Mart stocks Burn Balm and Jolt Tonic (Clear Charm is a find)")
	# Clear Charm: a hidden pickup on the fork, on a free, reachable cell
	var fork: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/route1_fork.json"))
	var charm: Array = (fork["pickups"] as Array).filter(func(x: Dictionary) -> bool: return x["item"] == "clear_charm")
	check(charm.size() == 1 and str(charm[0]["texture"]) == "", "one hidden Clear Charm on the fork")
	if charm.size() == 1:
		var cell := Vector2i(int(charm[0]["x"]), int(charm[0]["y"]))
		var grid: Array = fork["blocked"]
		check(str(grid[cell.y])[cell.x] == ".", "the Clear Charm cell is walkable")
		var taken := false
		for group in ["npcs", "signs", "warps"]:
			for o: Dictionary in fork.get(group, []):
				if int(o.get("x", -1)) == cell.x and int(o.get("y", -1)) == cell.y:
					taken = true
		check(not taken, "nothing else stands on the Clear Charm cell")
		var start: Array = fork["spawns"]["entrance"]
		var seen := {Vector2i(int(start[0]), int(start[1])): true}
		var todo: Array[Vector2i] = [Vector2i(int(start[0]), int(start[1]))]
		while not todo.is_empty():
			var c: Vector2i = todo.pop_back()
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = c + d
				if n.y >= 0 and n.y < grid.size() and n.x >= 0 and n.x < str(grid[n.y]).length() and str(grid[n.y])[n.x] == "." and not seen.has(n):
					seen[n] = true
					todo.append(n)
		check(seen.has(cell), "the Clear Charm can be reached from the fork's entrance")
	# Validation
	var bad := ContentDB.new()
	bad.load_files(ContentDB.DEFAULT_FILES, [{"items": [
		{"id": "odd_cure", "name": "Odd Cure", "kind": "cure", "status": "unknown", "description": "x"},
		{"id": "odd_potion", "name": "Odd Potion", "kind": "heal", "amount": 5, "status": "burn", "description": "x"}]}])
	var errs := "\n".join(bad.errors)
	check(errs.contains("cures, so it needs a 'status' of burn, stun, sleep, any"), "a cure with a bad status is reported")
	check(errs.contains("only cure items use one"), "a status on a non-cure item is reported")


func t_options_rejected() -> void:
	var db := content()
	var r := BattleEngine.create_battle(db, ["iron_man"], "first_fight", {"specials": ["fly"], "bag": {"magic_bean": 1}})
	check(r["state"] == null, "bad options are rejected")
	var all := "\n".join(r["errors"])
	check(all.contains("Unknown special 'fly'"), "unknown special reported")
	check(all.contains("Unknown item 'magic_bean'"), "unknown item reported")
	var db2 := ContentDB.load_default()
	eq(db2.test_bag.size(), 4, "items.json has a test bag with 4 items")



# ------------------------------------------------------------------ M3: levels, XP, guard styles, save

func t_progression_math() -> void:
	var db := content()
	eq(Progression.hp_at(95, 1), 12, "HP 95 at level 1 = 1 + 1 + 10")
	eq(Progression.hp_at(95, 10), 39, "HP 95 at level 10 = 19 + 10 + 10")
	eq(Progression.stat_at(14, 10), 24, "ATK 14 at level 10 = 2*98*10/100+5 = 24")
	eq(Progression.stat_at(11, 50), 82, "SPD 11 at level 50 = 82")
	eq(Progression.xp_to_next(1), 7, "level 1 -> 2 needs 2^3 - 1^3 = 7 XP")
	eq(Progression.xp_to_next(10), 331, "level 10 -> 11 needs 11^3 - 10^3 = 331 XP")
	var im := db.get_character("iron_man")
	eq(Progression.moves_at(im, 1), ["punch", "laser"] as Array[String], "Iron Man knows 2 moves at level 1")
	eq(Progression.moves_at(im, 3), ["punch", "laser", "repulsor_jab"] as Array[String], "first new move at level 3")
	eq(Progression.moves_at(im, 5), ["punch", "laser", "repulsor_jab", "missiles"] as Array[String], "Missiles at level 5")
	eq(Progression.moves_at(im, 8).size(), 5, "second new move at level 8")
	eq(Progression.moves_at(im, 12).size(), 6, "all 6 moves at level 12")
	eq(Progression.guard_level("block"), 1, "Block from the start")
	eq(Progression.guard_level("dodge"), 8, "Dodge at level 8")
	eq(Progression.guard_level("counter"), 15, "Counter at level 15")
	var p := Progression.new_progress(db)
	eq((p["humanmons"] as Dictionary).size(), ContentDB.ROSTER.size(), "a new save has every Humanmon")
	eq(Progression.level_of(p, "thor"), 1, "everyone starts at level 1")
	check(bool(p["flags"]["transform_unlocked"]), "Transform starts unlocked (no story yet)")
	p["humanmons"]["iron_man"]["level"] = 4
	eq(Progression.arena_enemy_level(p, ["iron_man", "thor"]), 3, "arena enemies: average of 4 and 1 = 2.5 -> 3")
	var o := Progression.battle_options(p, ["iron_man", "thor"])
	eq(o["levels"], {"iron_man": 4, "thor": 1}, "battle options carry the team's levels")
	eq(o["specials"], ["transform"], "battle options carry Transform when unlocked")
	p["flags"]["transform_unlocked"] = false
	eq(Progression.battle_options(p, ["thor"])["specials"], [], "no Transform when locked")


func t_give_xp() -> void:
	var db := content()
	var p := Progression.new_progress(db)
	var msgs := Progression.give_xp(p, db, ["iron_man", "spider_man"], 7)
	eq(msgs[0], "Your team got 7 XP!", "first message is the XP total")
	check(msgs.has("Iron Man grew to level 2!"), "Iron Man levels up")
	check(msgs.has("Spider-Man grew to level 2!"), "the whole team gets the XP, not just the fighter")
	eq(Progression.level_of(p, "thor"), 1, "Humanmons not in the team get nothing")
	eq(int(p["humanmons"]["iron_man"]["xp"]), 0, "leftover XP is 0")
	# 2 -> 5 needs 19 + 37 + 61 = 117, plus 7 left over
	msgs = Progression.give_xp(p, db, ["iron_man"], 124)
	eq(Progression.level_of(p, "iron_man"), 5, "several levels at once")
	eq(int(p["humanmons"]["iron_man"]["xp"]), 7, "leftover XP is kept")
	check(msgs.has("Iron Man learned Missiles!"), "new move announced at level 5")
	msgs = Progression.give_xp(p, db, ["iron_man"], 1000000)
	eq(Progression.level_of(p, "iron_man"), 50, "level stops at 50")
	eq(int(p["humanmons"]["iron_man"]["xp"]), 0, "no XP stored at the top level")
	check(msgs.has("Iron Man can now DODGE!"), "Dodge announced at level 8")
	check(msgs.has("Iron Man can now COUNTER!"), "Counter announced at level 15")
	check(msgs.has("Iron Man wants to learn Mega Beam."), "big move offered at level 12 (four moves known: it asks)")
	eq(Progression.give_xp(p, db, ["thor"], 0).size(), 0, "0 XP = no messages")
	# The FireRed staging data: the XP bar's start and end, stat gains per level, and each new move as its own event.
	var p2 := Progression.new_progress(db)
	var ev := Progression.give_xp_events(p2, db, ["iron_man"], 131)
	var gain: Dictionary = ev.filter(func(e): return e["kind"] == "gain")[0]
	check(gain["from_level"] == 1 and gain["from_xp"] == 0 and gain["to_level"] == 5 and gain["to_xp"] == 7, "the XP bar knows where it starts and ends (%s)" % str(gain))
	var lv: Array = ev.filter(func(e): return e["kind"] == "level")
	eq(lv.size(), 4, "one level-up event per level gained")
	var iron := db.get_character("iron_man")
	check(lv[0]["before"] == Progression.stats_at(iron, 1) and lv[0]["after"] == Progression.stats_at(iron, 2), "the stat box compares the old and new level")
	check(int(lv[0]["after"]["HP"]) >= int(lv[0]["before"]["HP"]) and int(lv[0]["after"]["DEF"]) >= int(lv[0]["before"]["DEF"]), "HP and DEF both grow (Pokemon rule)")
	var mv: Array = ev.filter(func(e): return e["kind"] == "move")
	check(mv.size() >= 1 and mv.any(func(e): return e["text"] == "Iron Man learned Missiles!"), "learning a move is its own event")
	var texts: Array = ev.filter(func(e): return str(e.get("text", "")) != "").map(func(e): return e["text"])
	var p3 := Progression.new_progress(db)
	eq(texts, Array(Progression.give_xp(p3, db, ["iron_man"], 131)), "give_xp says exactly what the events say")
	# XP for a win: 100 x enemy level / 7, x1.5 from a trainer, bosses x3
	var s := battle_opt(db, ["iron_man"], "t_slow", {"levels": {"iron_man": 1}, "enemy_level": 3})
	eq(Progression.xp_for_win(s), 63, "one level-3 trainer enemy gives 42 x1.5 = 63 XP")
	var b := battle_opt(db, ["iron_man"], "boss", {"levels": {"iron_man": 1}, "enemy_level": 2})
	var expect := 0
	for f in b.teams[1]:
		expect += 28 * (3 if (f as Fighter).def.kind == "boss" else 1) * 150 / 100
	check(expect > 0, "boss fight has enemies")
	eq(Progression.xp_for_win(b), expect, "boss gives 3x XP")


func t_levels_in_battle() -> void:
	var db := content()
	# Free mode (no levels given): level 50 numbers, every move and guard style, no luck.
	var free := battle(db, ["iron_man"], "t_slow")
	eq(free.fighter(0).level, BattleEngine.FREE_LEVEL, "free mode is level 50")
	check(not free.luck, "free mode has no damage rolls or critical hits")
	eq(free.fighter(0).moves.size(), 6, "free mode knows all moves")
	eq(BattleEngine.check_action(free, {"kind": "guard", "style": "counter"}), "", "free mode can Counter")
	# Level 1 from a save: only 2 moves, Dodge and Counter locked.
	var s := battle_opt(db, ["iron_man"], "t_slow", {"levels": {"iron_man": 1}})
	eq(s.fighter(0).moves, ["punch", "laser"] as Array[String], "level 1 knows 2 moves")
	eq(BattleEngine.move_options(s).size(), 2, "FIGHT menu shows 2 moves")
	check(BattleEngine.check_action(s, {"kind": "move", "move": "mega_beam"}) != "", "can't use a locked move")
	eq(BattleEngine.check_action(s, {"kind": "guard", "style": "dodge"}), "Dodge unlocks at level 8.", "Dodge locked at level 1")
	eq(BattleEngine.check_action(s, {"kind": "guard", "style": "counter"}), "Counter unlocks at level 15.", "Counter locked at level 1")
	eq(BattleEngine.check_action(s, {"kind": "guard"}), "", "Block works at level 1")
	# Level 10 stats
	var t := battle_opt(db, ["iron_man"], "t_slow", {"levels": {"iron_man": 10}, "moves": {"iron_man": ["punch", "laser", "missiles", "flight_dive"]}, "enemy_level": 5})
	var im := t.fighter(0)
	eq(im.max_hp, Progression.hp_at(95, 10), "HP grows with level")
	eq(im.hp, im.max_hp, "starts at full HP")
	eq(im.atk, Progression.stat_at(14, 10), "ATK grows with level")
	eq(im.def_stat, Progression.stat_at(10, 10), "DEF grows with level too")
	eq(im.spd, Progression.stat_at(11, 10), "SPD grows with level")
	var foe := t.fighter(1)
	eq(foe.level, 5, "enemy level from options")
	eq(foe.max_hp, Progression.hp_at(500, 5), "enemy HP grows too")
	check(foe.moves.size() <= Progression.MOVE_SLOTS and foe.moves == foe.def.moves.slice(0, foe.moves.size()), "a Blot knows its own (at most 4) moves")
	# Higher level hits harder
	var hit1 := int(of_type(BattleEngine.take_turn(s, {"kind": "move", "move": "punch"}), "damage")[0]["amount"])
	var hit10 := int(of_type(BattleEngine.take_turn(t, {"kind": "move", "move": "punch"}), "damage")[0]["amount"])
	check(hit10 > hit1, "level 10 punches harder than level 1 (%d > %d)" % [hit10, hit1])
	# Silly numbers are clamped
	var c := battle_opt(db, ["iron_man"], "t_slow", {"levels": {"iron_man": 999}, "enemy_level": -4})
	eq(c.fighter(0).level, 50, "level clamped to 50")
	eq(c.fighter(1).level, 1, "enemy level clamped to 1")


func t_guard_menu() -> void:
	var db := content()
	var s := battle_opt(db, ["spider_man"], "t_slow", {"levels": {"spider_man": 1}})
	var o := BattleEngine.guard_options(s)
	eq(o.map(func(x): return x["style"]), ["block", "dodge", "counter"], "GUARD menu has Block, Dodge, Counter")
	check(bool(o[0]["enabled"]), "Block enabled")
	check(not bool(o[1]["enabled"]) and str(o[1]["reason"]).contains("level 8"), "Dodge locked with a reason")
	check(not bool(o[2]["enabled"]) and str(o[2]["reason"]).contains("level 15"), "Counter locked with a reason")
	check(str(o[0]["info"]) != "", "each style has a description")
	eq(BattleEngine.check_action(s, {"kind": "guard", "style": "fly"}), "Unknown guard.", "unknown guard style rejected")


func t_dodge() -> void:
	var db := content()
	var s := battle_opt(db, ["spider_man"], "t_slow", {"levels": {"spider_man": 8}, "moves": {"spider_man": ["flip_kick", "web_shot"]}, "enemy_level": 8})
	eq(BattleEngine.check_action(s, {"kind": "guard", "style": "dodge"}), "", "level 8 + faster = can Dodge")
	var ev := BattleEngine.take_turn(s, {"kind": "guard", "style": "dodge"})
	eq(of_type(ev, "dodged").size(), 1, "the attack is dodged")
	eq(of_type(ev, "damage").size(), 0, "no damage at all")
	eq(s.fighter(0).hp, s.fighter(0).max_hp, "still full HP")
	eq(BattleEngine.check_action(s, {"kind": "guard", "style": "dodge"}), "Dodge needs a rest (3 more turns).", "rest after a dodge")
	BattleEngine.take_turn(s, {"kind": "move", "move": "flip_kick"})
	BattleEngine.take_turn(s, {"kind": "move", "move": "flip_kick"})
	eq(BattleEngine.check_action(s, {"kind": "guard", "style": "dodge"}), "Dodge needs a rest (1 more turn).", "rest counts down")
	eq(BattleEngine.check_action(s, {"kind": "guard"}), "", "Block is allowed during the Dodge rest")
	BattleEngine.take_turn(s, {"kind": "move", "move": "flip_kick"})
	eq(BattleEngine.check_action(s, {"kind": "guard", "style": "dodge"}), "", "Dodge ready again after 3 turns")
	# Too slow
	var c := battle_opt(db, ["spider_man"], "t_crusher", {"levels": {"spider_man": 8}, "enemy_level": 8})
	check(BattleEngine.check_action(c, {"kind": "guard", "style": "dodge"}).begins_with("Too slow to dodge Crusher"), "can't dodge a faster enemy")
	# Equal speed is not enough: Iron Man L1 (SPD 11) vs Tie Dummy (SPD 11), free mode
	var t := battle(db, ["iron_man"], "t_tie")
	check(BattleEngine.check_action(t, {"kind": "guard", "style": "dodge"}).begins_with("Too slow"), "a speed tie can't dodge")


func t_counter() -> void:
	var db := content()
	var s := battle_opt(db, ["captain_america"], "t_slow", {"levels": {"captain_america": 15}})
	var foe := s.fighter(1)
	var ev := BattleEngine.take_turn(s, {"kind": "guard", "style": "counter"})
	var dmg := of_type(ev, "damage")
	eq(dmg.size(), 1, "Counter takes the full hit")
	var took := int(dmg[0]["amount"])
	var normal := int(BattleEngine.damage_against(db, foe, "bump", s.fighter(0))["damage"])
	eq(took, normal, "the hit is not reduced")
	var back := of_type(ev, "counter")
	eq(back.size(), 1, "then hits back")
	eq(int(back[0]["amount"]), maxi(1, (took + 1) / 2), "hit back = half, rounded up")
	eq(foe.hp, foe.max_hp - int(back[0]["amount"]), "the enemy loses that HP")
	check(BattleEngine.check_action(s, {"kind": "guard", "style": "counter"}).contains("two turns in a row"), "can't Counter two turns in a row")
	check(BattleEngine.check_action(s, {"kind": "guard"}).contains("two turns in a row"), "can't Block right after a Counter")
	# Knocked out = no counter
	var k := battle_opt(db, ["captain_america"], "t_slow", {"levels": {"captain_america": 15}})
	k.fighter(0).hp = 1
	var ev2 := BattleEngine.take_turn(k, {"kind": "guard", "style": "counter"})
	eq(of_type(ev2, "ko").size(), 1, "Cap is knocked out")
	eq(of_type(ev2, "counter").size(), 0, "no counter after being knocked out")


func t_save_file() -> void:
	var db := content()
	var folder := "user://save_rule_test_%d_%s" % [Time.get_ticks_usec(), Crypto.new().generate_random_bytes(4).hex_encode()]
	eq(DirAccess.make_dir_absolute(ProjectSettings.globalize_path(folder)), OK, "create isolated test save folder")
	var path := folder.path_join("progress.json")
	var r := SaveGame.load_file(path, db)
	eq(r["warning"], "", "no save file = fresh save, no warning")
	eq(Progression.level_of(r["progress"], "flash"), 1, "fresh save is level 1")
	var p: Dictionary = r["progress"]
	p["humanmons"]["flash"] = {"level": 7, "xp": 33}
	p["settings"] = {"sound": false}
	eq(SaveGame.save_file(path, p), "", "initial save works")
	var r2 := SaveGame.load_file(path, db)
	eq(Progression.level_of(r2["progress"], "flash"), 7, "level comes back after loading")
	eq(int(r2["progress"]["humanmons"]["flash"]["xp"]), 33, "XP comes back after loading")
	eq(bool(r2["progress"]["settings"]["sound"]), false, "settings come back after loading")
	# A blocked backup must not truncate or replace the live save.
	var backup := path + ".bak"
	eq(DirAccess.make_dir_absolute(ProjectSettings.globalize_path(backup)), OK, "simulate a blocked backup destination")
	var before := FileAccess.get_file_as_string(path)
	p["humanmons"]["flash"]["level"] = 8
	check(not SaveGame.save_file(path, p).is_empty(), "a save reports failure if the backup cannot be rotated")
	eq(FileAccess.get_file_as_string(path), before, "a failed save leaves the live save byte-for-byte intact")
	eq(DirAccess.remove_absolute(ProjectSettings.globalize_path(backup)), OK, "clear the simulated blocked backup")
	eq(SaveGame.save_file(path, p), "", "a subsequent save can replace the live file")
	eq(FileAccess.get_file_as_string(backup), before, "the previous good save remains in the backup")
	p["humanmons"]["flash"]["level"] = 9
	eq(SaveGame.save_file(path, p), "", "rotate onto an existing backup")
	# Two corrupt payloads must both be preserved. Backup recovery does not consume the backup.
	for payload in ["{this is not json", "[\"not a save\"]"]:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(payload)
		f.close()
		var recovery := SaveGame.load_file(path, db)
		check(str(recovery["warning"]).contains("broken") and str(recovery["warning"]).contains("backup"), "a broken save gives a truthful backup recovery warning")
		eq(Progression.level_of(recovery["progress"], "flash"), 8, "the previous save can still be played")
		check(not FileAccess.file_exists(path), "the corrupt file is no longer at the live path")
	var quarantined: Array[String] = []
	var dir := DirAccess.open(folder)
	for name in dir.get_files():
		if name.begins_with("progress.json.bad"):
			quarantined.append(FileAccess.get_file_as_string(folder.path_join(name)))
	eq(quarantined.size(), 2, "each bad save gets its own quarantine file")
	check(quarantined.has("{this is not json") and quarantined.has("[\"not a save\"]"), "both original broken payloads were preserved")
	eq(Progression.level_of(SaveGame.load_file(path, db)["progress"], "flash"), 8, "backup recovery remains available after quarantine")

	# Valid JSON with malformed individual fields is not a broken save. Keep the healthy fields.
	var mixed := {
		"humanmons": {"iron_man": {"level": [], "xp": {}}, "thor": {"level": 1.0e30, "xp": -5}, "nobody": {"level": 3}, "flash": {"level": 7, "xp": null}},
		"flags": {"transform_unlocked": false},
		"settings": {"sound": false, "sfx_vol": {}, "music_vol": 500, "ambience_vol": -4, "weather": [], "clock": "pc", "battle_theme": "typo"},
		"story": {"name": "Ava", "map": "hopewell_town", "pos": [{}, 20], "party": ["iron_man", "thor", false],
			"humanmons": {"iron_man": {"level": null, "xp": 18}, "thor": {"level": 6, "xp": [4]}},
			"bag": {"small_potion": [], "ether": 120}, "hp": {"iron_man": {}, "thor": 1.0e30}, "flags": {"has_starter": true}},
	}
	eq(SaveGame.save_file(path, mixed), "", "stage valid JSON containing malformed fields")
	var mixed_load := SaveGame.load_file(path, db)
	eq(mixed_load["warning"], "", "field-level fallback does not quarantine valid JSON")
	var cl: Dictionary = mixed_load["progress"]
	eq(cl["humanmons"]["iron_man"], {"level": 1, "xp": 0}, "arrays and objects never reach int conversion")
	eq(Progression.level_of(cl, "thor"), 50, "a very large but finite level is clamped before converting")
	eq(cl["humanmons"]["thor"]["xp"], 0, "negative XP becomes 0")
	eq(cl["humanmons"]["flash"], {"level": 7, "xp": 0}, "null XP does not discard a healthy level")
	check(not (cl["humanmons"] as Dictionary).has("nobody"), "unknown Humanmons are dropped")
	eq((cl["humanmons"] as Dictionary).size(), ContentDB.ROSTER.size(), "every Humanmon is present")
	eq(cl["flags"]["transform_unlocked"], false, "healthy flags are kept")
	eq(cl["settings"], {"sound": false, "music_vol": 100, "ambience_vol": 0, "clock": "pc"}, "settings fall back individually and valid settings are kept")
	var story: Dictionary = cl["story"]
	eq(story["name"], "Ava", "continue keeps the story name")
	eq(story["pos"], [Story.HOME[0], 20], "only the invalid coordinate falls back")
	eq(story["humanmons"]["iron_man"], {"level": 1, "xp": 18}, "story progression keeps valid XP")
	eq(story["humanmons"]["thor"], {"level": 6, "xp": 0}, "story progression keeps a valid level")
	eq(story["party"], ["iron_man", "thor"], "members with repaired stats stay on the team")
	eq(story["bag"], {"ether": 99}, "bad counts are dropped, valid counts are bounded")
	eq(story["hp"], {"thor": Progression.hp_at(db.get_character("thor").hp, 6)}, "bad HP falls back to full and excessive HP is capped")
	for name in dir.get_files():
		dir.remove(name)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))



# ------------------------------------------------------------------ Story Mode (M4)

func _next_to(map: TownMap, c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d in TownMap.DIRS.values():
		var n: Vector2i = c + d
		if map.in_bounds(n) and not map.is_blocked(n):
			out.append(n)
	return out


func _reachable(map: TownMap, from: Vector2i, target: Vector2i, extra: Dictionary = {}) -> bool:
	for n in _next_to(map, target):
		if n == from or not map.find_path(from, n, extra).is_empty():
			return true
	return false


func t_town_map() -> void:
	var map := TownMap.load_file("res://data/maps/hopewell_town.json")
	eq(map.errors.size(), 0, "town map loads without errors %s" % str(map.errors))
	eq(Vector2i(map.width, map.height), Vector2i(60, 46), "town is 60x46 tiles")
	check(ResourceLoader.exists(map.ground_path) and ResourceLoader.exists(map.above_path), "town pictures exist")
	eq(map.buildings.size(), 12, "12 buildings")
	var sp := map.spawn("home")
	var home := Vector2i(int(sp[0]), int(sp[1]))
	check(not map.is_blocked(home), "the start spot is walkable")
	eq(home, Vector2i(Story.HOME[0], Story.HOME[1]), "Story.HOME matches the map's home spawn")
	for b in map.buildings:
		for dc in b["doors"]:
			var door := Vector2i(int(dc[0]), int(dc[1]))
			check(map.is_blocked(door), "%s door is part of the building" % b["id"])
			var front := door + Vector2i(0, 1)
			check(not map.is_blocked(front) and (front == home or not map.find_path(home, front).is_empty()), "you can walk up to the %s door" % b["id"])
	var people := {}
	for n in map.npcs:
		var c := Vector2i(int(n["x"]), int(n["y"]))
		check(not map.is_blocked(c), "%s stands on a walkable tile" % n["id"])
		if str(n.get("move", "")) != "hidden":
			people[c] = true
	for n in map.npcs:
		if str(n.get("move", "")) == "hidden":
			continue
		var c := Vector2i(int(n["x"]), int(n["y"]))
		var others := people.duplicate()
		others.erase(c)
		check(_reachable(map, home, c, others), "you can walk up to %s and talk" % n["id"])
	var gate := Vector2i(29, 12)
	for b in map.blots:
		var c := Vector2i(int(b["x"]), int(b["y"]))
		check(map.is_tall_grass(c), "%s sits in tall grass" % b["id"])
		check(_reachable(map, home, c), "%s can be reached once the meadow is open" % b["id"])
		check(not _reachable(map, home, c, {gate: true}), "%s can't be reached while Ranger Kim blocks the gate" % b["id"])
	for s in map.signs:
		var ok := false
		for cc in s["cells"]:
			if _reachable(map, home, Vector2i(int(cc[0]), int(cc[1]))):
				ok = true
		check(ok, "sign %s can be read" % s["id"])
	# doors you can walk through
	var door_warps := map.warps.filter(func(w: Dictionary) -> bool: return w.get("kind") == "door")
	eq(door_warps.size(), 13, "13 building door tiles still lead inside")
	eq(map.warps.size(), 17, "both the west trail and north Route 1 have two lanes")
	for western_row in [29, 30]:
		var edge := Vector2i(0, western_row)
		var west := map.warp_at(edge)
		check(west.get("to") == Story.COMET_HOLLOW and west.get("kind") == "step", "both visible trail lanes exit to Comet Hollow")
		check(not map.find_path(home, edge).is_empty(), "west trail is reachable from home")
	check(map.is_blocked(Vector2i(0, 28)) and map.is_blocked(Vector2i(0, 31)), "west tree line still bounds the trail opening")
	for w in door_warps:
		var c := Vector2i(int(w["x"]), int(w["y"]))
		check(not map.door_at(c).is_empty() and str(w["kind"]) == "door", "warp at %s is a building door" % str(c))
		var inside := TownMap.load_file("res://data/maps/%s.json" % w["to"])
		check(inside.errors.is_empty() and inside.spawns.has(str(w["spawn"])), "the %s door leads to a room with an entrance" % w["to"])
		check(Story.MAPS.has(str(w["to"])), "%s is a known Story map" % w["to"])
	check(map.is_water(Vector2i(10, 44)), "the sea is water")
	check(map.find_path(home, Vector2i(10, 44)).is_empty(), "you can't walk into the sea")


func t_story_text() -> void:
	var map := TownMap.load_file("res://data/maps/hopewell_town.json")
	var text := StoryText.load_file()
	eq(text.errors.size(), 0, "dialogue file loads")
	eq(text.check_map(map), [] as Array[String], "every person, sign and door has text")
	for k in ["cards", "night", "wish", "star", "split", "morning", "gauntlet", "mom_call", "end"]:
		check(not (text.section("intro").get(k, []) as Array).is_empty(), "intro has '%s' lines" % k)
	eq(StoryText.fill("Hi {name}, {hero}!", {"name": "Max", "hero": "Thor"}), "Hi Max, Thor!", "placeholders are filled")
	# talking changes with flags
	var first := text.pick_talk("mom", {})
	check((first.get("set", []) as Array).has("met_mom"), "Mom's first talk sets met_mom")
	var later := text.pick_talk("mom", {"met_mom": true})
	check(later != first, "Mom says something new after the first talk")
	eq(str(text.pick_talk("hale", {}).get("event", "")), "choose_starter", "Professor Hale gives the starter")
	check(not text.pick_talk("hale", {"has_starter": true}).has("event"), "...only once")
	check(StoryText.conditions_met(["!a", "b"], {"b": true}) and not StoryText.conditions_met(["!a"], {"a": true}), "'!flag' means not set")
	var layout: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/cutscene.json"))
	check(typeof(layout) == TYPE_DICTIONARY and (layout["sockets"] as Dictionary).size() == 6, "the gauntlet has six stone sockets")
	for f in ["night_town", "bedroom_night", "bedroom_morning", "gauntlet"]:
		check(ResourceLoader.exists("res://assets/story/%s.png" % f), "cutscene picture %s exists" % f)


func t_interiors() -> void:
	var town := TownMap.load_file("res://data/maps/hopewell_town.json")
	var text := StoryText.load_file()
	for id in Story.MAPS:
		if id == Story.TOWN:
			continue
		var m := TownMap.load_file("res://data/maps/%s.json" % id)
		eq(m.errors.size(), 0, "%s loads %s" % [id, str(m.errors)])
		if not m.errors.is_empty():
			continue
		# a GLOW lantern clears its fog for good, so count the cells it opens as walkable (the player has GLOW by then)
		for g: Dictionary in m.glow_spots:
			for c: Array in g.get("opens", []):
				m.set_blocked(Vector2i(int(c[0]), int(c[1])), false)
		if id == Story.COMET_HOLLOW:
			check(not m.indoor and m.width == 30 and m.height == 22, "Comet Hollow is a 30-by-22 outdoor map")
			check(ResourceLoader.exists(m.lights_path), "Comet Hollow has a night light overlay")
			check(not m.find_path(Vector2i(27, 16), Vector2i(14, 12)).is_empty(), "crater entrance connects to device approach")
		elif not Story.LARGE_ROUTE_MAPS.has(id):
			# 448 = the Kogane dojo's practice hall (14 tiles tall), the biggest room; it scrolls a little more
			check(m.indoor and m.width * 32 <= 640 and m.height * 32 <= 448, "%s is an indoor room about one screen big (taller ones scroll a little)" % id)
		check(ResourceLoader.exists(m.ground_path) and (m.above_path == "" or ResourceLoader.exists(m.above_path)), "%s pictures exist" % id)
		eq(text.check_map(m), [] as Array[String], "%s: every person and sign has text" % id)
		var sp := m.spawn("entrance")
		var entry := Vector2i(int(sp[0]), int(sp[1]))
		check(m.spawns.has("entrance") and not m.is_blocked(entry), "%s entrance is walkable" % id)
		check(m.warp_at(entry).is_empty(), "%s: arriving doesn't put you straight back on the doormat" % id)
		var mats := 0
		for w in m.warps:
			var c := Vector2i(int(w["x"]), int(w["y"]))
			var dest := TownMap.load_file("res://data/maps/%s.json" % w["to"])
			if str(w["kind"]) == "door":   # stairs (walk into them like a door): up from the tile below, down from the tile above
				var down := str(w.get("dir", "up")) == "down"
				check(dest.errors.is_empty() and dest.spawns.has(str(w["spawn"])), "%s: the stairs lead to %s" % [id, w["to"]])
				var front := c + (Vector2i.UP if down else Vector2i.DOWN)
				check(front == entry or not m.find_path(entry, front).is_empty(), "%s: the stairs can be reached" % id)
				if down and not Story.LARGE_ROUTE_MAPS.has(id) and not dest.indoor:
					mats += 1   # the Pagoda's stairs down lead out of the building
				continue
			mats += 1
			check(str(w["kind"]) == "step" and Story.MAPS.has(str(w["to"])), "%s doormat leads out" % id)
			check(not m.is_blocked(c) and (c - entry).length() <= 1.5 or not m.find_path(entry, c).is_empty(), "%s doormat can be reached" % id)
			var out := dest.spawn(str(w["spawn"]))
			check(dest.spawns.has(str(w["spawn"])) and not dest.is_blocked(Vector2i(int(out[0]), int(out[1]))), "%s doormat puts you outside its door" % id)
		# the Lantern Lagoon has no doormat: Marisol's ferry (talk event "ferry") is the way out
		var ferry := m.npcs.any(func(n: Dictionary) -> bool:
			return (((text.section("npcs").get(str(n["id"]), {}) as Dictionary).get("talk", []) as Array).any(
					func(t: Dictionary) -> bool: return str(t.get("event", "")) == "ferry")))
		check(mats >= 1 or ferry, "%s has a way out" % id)
		var people := {}
		for n in m.npcs:
			if not n.has("hide_if"):   # someone who leaves later (a Blot you beat, a cart you move) isn't a wall for good
				people[Vector2i(int(n["x"]), int(n["y"]))] = true
		for n in m.npcs:
			var c := Vector2i(int(n["x"]), int(n["y"]))
			check(not m.is_blocked(c), "%s: %s stands on a walkable tile" % [id, n["id"]])
			var others := people.duplicate()
			others.erase(c)
			var ok := _reachable(m, entry, c, others)
			# a ferry or a crane (talk event "ferry") can land you somewhere you can't walk to, like Ironmouth's scrapyard
			for who: Dictionary in text.section("npcs").values():
				for t: Dictionary in who.get("talk", []):
					if not ok and str(t.get("event", "")) == "ferry" and str(t.get("to", "")) == id and m.spawns.has(str(t.get("spawn", ""))):
						var fs := m.spawn(str(t["spawn"]))
						ok = _reachable(m, Vector2i(int(fs[0]), int(fs[1])), c, others)
			# behind a counter: stand on the far side of the counter (1 or 2 tiles deep) and talk across it
			for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0)]:
				if ok or not m.is_counter(c + d):
					continue
				var front: Vector2i = c + d * 2
				if m.is_counter(front):
					front = c + d * 3
				ok = not m.is_blocked(front) and (front == entry or not m.find_path(entry, front, others).is_empty())
			check(ok, "%s: you can talk to %s" % [id, n["id"]])
		for sg in m.signs:
			var ok := false
			for cc in sg["cells"]:
				if _reachable(m, entry, Vector2i(int(cc[0]), int(cc[1])), people):
					ok = true
			check(ok, "%s: %s can be read" % [id, sg["id"]])
	var lab := TownMap.load_file("res://data/maps/lab.json")
	check(lab.npcs.any(func(n): return n["id"] == "hale"), "Professor Hale is in his lab")
	eq(str(text.pick_talk("nurse", {"has_starter": true}).get("event", "")), "nurse_heal", "the nurse heals your team")
	var gift := text.pick_talk("clerk", {})
	check(str(gift.get("event", "")) == "give" and int((gift.get("items", {}) as Dictionary).get("small_potion", 0)) == 2, "the clerk gives 2 Small Potions once")
	check(not text.pick_talk("clerk", {"got_gift": true}).has("event"), "...and only once")
	eq(str(text.pick_talk("mom", {"met_mom": true, "has_starter": true}).get("event", "")), "heal", "Mom lets your team rest")
	# saves on a room keep the room; unknown rooms go back to town
	var db := content()
	eq(Story.clean({"map": "lab", "pos": [3, 4]}, db)["map"], "lab", "a save inside the lab stays in the lab")
	var lost := Story.clean({"map": "moon_base", "pos": [3, 4]}, db)
	check(lost["map"] == Story.TOWN and lost["pos"] == Story.HOME, "an unknown map goes back to town, in front of home")


func t_hp_carry_over() -> void:
	var db := content()
	var full := battle_opt(db, ["thor"], "first_fight", {"levels": {"thor": 5}})
	var max_hp := full.fighter(0).max_hp
	eq(full.fighter(0).hp, max_hp, "without 'hp' a hero starts at full HP")
	var hurt := battle_opt(db, ["thor"], "first_fight", {"levels": {"thor": 5}, "hp": {"thor": 7}})
	eq(hurt.fighter(0).hp, 7, "'hp' carries HP into the battle")
	var zero := battle_opt(db, ["thor"], "first_fight", {"levels": {"thor": 5}, "hp": {"thor": 0}})
	eq(zero.fighter(0).hp, 1, "carried HP is at least 1")
	var big := battle_opt(db, ["thor"], "first_fight", {"levels": {"thor": 5}, "hp": {"thor": 9999}})
	eq(big.fighter(0).hp, max_hp, "carried HP is never above max")
	var s := Story.new_story("Ava")
	Story.give_starter(s, "thor")
	s["hp"] = {"thor": 12, "nobody": 5}
	var c := Story.clean(s, db)
	eq(c.get("hp", {}), {"thor": 12}, "the save keeps HP for team members only")
	s["hp"] = {"thor": -4}
	eq(Story.clean(s, db).get("hp", {}), {"thor": 1}, "saved HP is at least 1")


func t_story_data() -> void:
	var db := content()
	eq(Story.clean_name("   "), Story.DEFAULT_NAME, "an empty name becomes the default")
	eq(Story.clean_name("Bartholomew Jr"), "Bartholome", "names are cut to 10 letters")
	var s := Story.new_story("Ava")
	check((s["party"] as Array).is_empty() and not Story.has(s, "has_starter"), "a new story has no partner yet")
	Story.give_starter(s, "thor")
	eq(s["party"], ["thor"], "the starter joins the team")
	eq(Progression.level_of(s, "thor"), Story.STARTER_LEVEL, "the starter is level 5")
	eq(int(s["bag"]["small_potion"]), 3, "3 Small Potions come with it")
	check(Story.has(s, "has_starter"), "has_starter flag is set")
	var opts := Progression.battle_options(s, s["party"])
	eq(opts["specials"], [], "no Transform in Story Mode yet")
	eq(int(opts["levels"]["thor"]), 5, "story battles use story levels")
	var msgs := Progression.give_xp(s, db, s["party"], 500)
	check(Progression.level_of(s, "thor") > 5 and not msgs.is_empty(), "story XP levels up the story team")
	# saving keeps the story; the arena levels stay separate
	var progress := Progression.new_progress(db)
	progress["story"] = s
	var round_trip := SaveGame.clean(JSON.parse_string(JSON.stringify(progress)), db)
	check(round_trip.has("story"), "the story survives save + load")
	eq(round_trip["story"]["party"], ["thor"], "the team survives save + load")
	eq(Progression.level_of(round_trip, "thor"), 1, "arena levels are separate from story levels")
	var bad := Story.clean({"name": "X", "party": ["nobody", "thor"], "humanmons": {"thor": {"level": 80}}, "flags": {"has_starter": true}, "bag": {"fake": 3, "small_potion": 500}, "pos": "here"}, db)
	eq(bad["party"], ["thor"], "unknown team members are dropped")
	eq(Progression.level_of(bad, "thor"), 50, "story levels are clamped")
	check(not (bad["bag"] as Dictionary).has("fake") and int(bad["bag"]["small_potion"]) == 99, "story bag is cleaned")
	eq(bad["pos"], Story.HOME, "a broken position goes back home")
	var no_team := Story.clean({"flags": {"has_starter": true}}, db)
	check(not Story.has(no_team, "has_starter"), "a starter flag without a team is undone")
	check(SaveGame.clean({}, db).get("story") == null, "no story in the save = no story")


# ------------------------------------------------------------------ catching (Infinity Stones)

const ALL_STONES := ["soul", "time", "mind", "space", "power", "reality"]


func wild_battle(db: ContentDB, party: Array, wild: String, lv: int, seed: int, levels := {}) -> BattleState:
	var lv_map := levels.duplicate()
	for id in party:
		if not lv_map.has(id):
			lv_map[id] = lv
	var r := BattleEngine.create_battle(db, party, "", {"wild": wild, "enemy_level": lv, "levels": lv_map, "stones": ALL_STONES, "seed": seed})
	check(r["state"] != null, "wild battle created (%s)" % str(r["errors"]))
	return r["state"]


func t_catching() -> void:
	var db := content()
	# Spider-Man is a Space Humanmon
	var sm: CharacterDef = db.get_character("spider_man")
	eq(sm.stone, "space", "Spider-Man's Stone (test assumes Space)")
	var s := wild_battle(db, ["iron_man"], "spider_man", 5, 1)
	eq(s.wild, "spider_man", "the battle knows it's a wild Humanmon")
	eq(s.teams[1].size(), 1, "one wild Humanmon")
	eq(s.fighter(1).def.id, "spider_man", "the enemy is the wild Humanmon")
	eq(s.fighter(1).moves.size(), Progression.moves_at(sm, 5).size(), "a wild Humanmon knows the moves of its level")
	# chance: same Stone > a Stone that beats it > neutral > a Stone it beats; lower HP = better
	var same := BattleEngine.catch_chance(s, "space")
	var strong := BattleEngine.catch_chance(s, "mind")      # Mind beats Space (next on the wheel)
	var weak := BattleEngine.catch_chance(s, "power")       # Space beats Power
	var neutral := BattleEngine.catch_chance(s, "soul")          # opposite on the wheel: neutral
	eq(BattleEngine.stone_match("space", "space"), "same", "same Stone")
	eq(BattleEngine.stone_match("mind", "space"), "strong", "Mind beats Space")
	eq(BattleEngine.stone_match("power", "space"), "weak", "Space beats Power")
	eq(BattleEngine.stone_match("soul", "space"), "", "Soul vs Space is neutral")
	eq(BattleEngine.stone_match("reality", "space"), "weak", "Space beats Reality too")
	check(same > strong and strong > neutral and neutral > weak, "Stone order: same %.2f > strong %.2f > neutral %.2f > weak %.2f" % [same, strong, neutral, weak])
	check(absf(neutral - 0.2) < 0.001, "full HP, same level, neutral Stone = 20%% (got %.3f)" % neutral)
	check(absf(same - 0.4) < 0.001, "full HP, same Stone = 40%% (got %.3f)" % same)
	s.fighter(1).hp = maxi(1, s.fighter(1).max_hp / 10)
	var low := BattleEngine.catch_chance(s, "soul")
	check(low > neutral * 2.5, "low HP makes catching much easier (%.2f vs %.2f)" % [low, neutral])
	check(BattleEngine.catch_chance(s, "space") <= BattleEngine.CATCH_MAX, "never above 95%")
	s.fighter(1).hp = s.fighter(1).max_hp
	# level gap
	var hi := wild_battle(db, ["iron_man"], "spider_man", 10, 1, {"iron_man": 5})
	check(BattleEngine.catch_chance(hi, "soul") < neutral, "a higher-level wild Humanmon is harder to catch")
	check(BattleEngine.catch_chance(hi, "power") >= BattleEngine.CATCH_MIN, "never below 5%")
	# rules
	var arena := battle(db, ["iron_man"], "t_slow")
	check(BattleEngine.check_action(arena, {"kind": "catch", "stone": "space"}).contains("wild"), "can't catch outside a wild battle")
	var none := BattleEngine.create_battle(db, ["iron_man"], "", {"wild": "spider_man", "seed": 1})["state"] as BattleState
	check(BattleEngine.check_action(none, {"kind": "catch", "stone": "space"}) != "", "can't use a Stone you don't carry")
	check(not BattleEngine.create_battle(db, ["spider_man"], "", {"wild": "spider_man"})["errors"].is_empty(), "can't meet a wild copy of a team member")
	check(not BattleEngine.create_battle(db, ["iron_man"], "", {"wild": "slow_dummy"})["errors"].is_empty(), "only Humanmons can be wild")
	var full := wild_battle(db, ["iron_man", "captain_america", "thor", "edward_elric", "flash", "batman"], "spider_man", 5, 1)
	check(BattleEngine.check_action(full, {"kind": "catch", "stone": "space"}).contains("full"), "a full gauntlet can't catch more")
	# find a seed that misses and one that catches, with the same Stone on turn 1
	var miss_seed := -1
	var hit_seed := -1
	for sd in 200:
		var t := wild_battle(db, ["iron_man"], "spider_man", 5, sd)
		var r := BattleEngine.catch_roll(t, "reality")
		if r >= BattleEngine.catch_chance(t, "reality") and miss_seed < 0:
			miss_seed = sd
		if r < BattleEngine.catch_chance(t, "reality") and hit_seed < 0:
			hit_seed = sd
	check(miss_seed >= 0 and hit_seed >= 0, "some seeds catch and some miss (%d / %d)" % [hit_seed, miss_seed])
	# a miss: the Stone is used up for this battle, the wild Humanmon attacks
	var m := wild_battle(db, ["iron_man"], "spider_man", 5, miss_seed)
	var hp_before := m.fighter(0).hp
	var ev := BattleEngine.take_turn(m, {"kind": "catch", "stone": "reality"})
	eq(of_type(ev, "catch_throw").size(), 1, "the Stone is thrown")
	eq(of_type(ev, "escaped").size(), 1, "it broke free")
	check(of_type(ev, "catch_shake").size() <= 2, "a miss shakes 0-2 times")
	eq(m.result, "", "the battle goes on after a miss")
	check(m.fighter(0).hp < hp_before, "the wild Humanmon attacks after breaking free")
	check(m.stones_used.has("reality"), "the Stone is recharging")
	check(BattleEngine.check_action(m, {"kind": "catch", "stone": "reality"}).contains("recharging"), "the same Stone can't be used twice in one battle")
	eq(BattleEngine.check_action(m, {"kind": "catch", "stone": "space"}), "", "another Stone still works")
	# a catch ends the battle at once
	var h := wild_battle(db, ["iron_man"], "spider_man", 5, hit_seed)
	var hp_me := h.fighter(0).hp
	var ev2 := BattleEngine.take_turn(h, {"kind": "catch", "stone": "reality"})
	eq(of_type(ev2, "catch_shake").size(), 3, "a catch shakes three times")
	eq(of_type(ev2, "caught").size(), 1, "caught")
	eq(h.result, "caught", "the battle result is 'caught'")
	eq(h.phase, "over", "the battle is over")
	eq(h.fighter(0).hp, hp_me, "no attack after a catch")
	# the same seed and choices always give the same result
	var a1 := wild_battle(db, ["iron_man"], "spider_man", 5, 77)
	var a2 := wild_battle(db, ["iron_man"], "spider_man", 5, 77)
	BattleEngine.take_turn(a1, {"kind": "catch", "stone": "mind"})
	BattleEngine.take_turn(a2, {"kind": "catch", "stone": "mind"})
	eq(a1.snapshot(), a2.snapshot(), "catching is repeatable with the same seed")
	var c := a1.clone()
	eq(c.stones_used, a1.stones_used, "clone keeps the used Stones")
	# over many seeds, the chance shown is roughly what happens
	var caught_n := 0
	for sd in 400:
		var t := wild_battle(db, ["iron_man"], "spider_man", 5, 1000 + sd)
		if BattleEngine.catch_roll(t, "space") < BattleEngine.catch_chance(t, "space"):
			caught_n += 1
	check(caught_n > 120 and caught_n < 200, "about 40%% of same-Stone throws at full HP catch (%d of 400)" % caught_n)
	_notes.append("catch at full HP: neutral %d%%, same Stone %d%%, low HP neutral %d%%" % [roundi(neutral * 100), roundi(same * 100), roundi(low * 100)])


func t_wild_data() -> void:
	var db := content()
	var f := FileAccess.open("res://data/story/wild_humanmons.json", FileAccess.READ)
	check(f != null, "data/story/wild_humanmons.json exists")
	if f == null:
		return
	var d: Variant = JSON.parse_string(f.get_as_text())
	check(typeof(d) == TYPE_DICTIONARY, "wild_humanmons.json is a JSON object")
	var areas: Dictionary = d.get("areas", {})
	var wild_ids: Dictionary = {}
	check(not areas.is_empty(), "at least one area")
	for aid in areas:
		var a: Dictionary = areas[aid]
		check(Story.MAPS.has(str(a.get("map", ""))), "%s: map is a Story map" % aid)
		var lv: Array = a.get("level", [])
		check(lv.size() == 2 and int(lv[0]) >= 1 and int(lv[1]) >= int(lv[0]), "%s: level range" % aid)
		for p in a.get("pool", []):
			var id := str((p as Dictionary).get("id", ""))
			wild_ids[id] = true
			check(db.characters.has(id) and (db.characters[id] as CharacterDef).kind == "humanmon", "%s: '%s' is a Humanmon" % [aid, id])
			check(int((p as Dictionary).get("weight", 0)) > 0, "%s: '%s' has a weight" % [aid, id])
	var lines: Dictionary = d.get("lines", {})
	for id in wild_ids:
		var l: Dictionary = lines.get(id, {})
		for k in ["appear", "escape", "caught"]:
			check(not (l.get(k, []) as Array).is_empty(), "%s has '%s' lines" % [id, k])


func _contrast(a: Color, b: Color) -> float:
	var x := a.srgb_to_linear().get_luminance()
	var y := b.srgb_to_linear().get_luminance()
	return (maxf(x, y) + 0.05) / (minf(x, y) + 0.05)


func t_menu_contrast() -> void:
	for tint: Color in [GauntletUI.choice_text(true), GauntletUI.TEXT, GauntletUI.TEXT_DIM]:
		check(_contrast(tint, GauntletUI.SELECT_FILL) >= 4.5, "selected menu labels and hints meet 4.5:1 contrast")
	var button := GoldDialog.gold_button("YES", Rect2(0, 0, 100, 26))
	var fill := (button.get_theme_stylebox("focus") as StyleBoxFlat).bg_color
	check(_contrast(button.get_theme_color("font_focus_color"), fill) >= 4.5, "focused native buttons use the same readable palette")
	button.free()


func t_story_shinobi() -> void:
	var db := content()
	for id: String in ["naruto", "sasuke", "kakashi", "itachi", "madara", "minato", "rock_lee", "gaara"]:
		var d := db.get_character(id)
		eq(d.move_levels, [1, 1, 5, 12], id + " has a four-move Story learnset")
		eq(d.ultimate, d.special_moves[0], id + " uses the existing signature for Ultimate")
		eq(Progression.moves_at(d, 1), d.moves.slice(0, 2), id + " starts with two moves")
		eq(Progression.moves_at(d, 11), d.moves.slice(0, 3), id + " knows three moves at Lv 11")
		var made := BattleEngine.create_battle(db, ["iron_man"], "wild", {
			"wild": id, "levels": {"iron_man": 10}, "enemy_level": 11, "stones": [d.stone], "specials": ["scan"],
		})
		var s: BattleState = made["state"]
		eq(s.fighter(1).moves, d.moves.slice(0, 3), id + " follows the Story learnset in the wild")
		eq(of_type(BattleEngine.scan(s), "scan").size(), 1, id + " supports SCAN")
		s.fighter(1).hp = 1
		for seed in range(100):
			s.seed = seed
			if BattleEngine.catch_roll(s, d.stone) < BattleEngine.catch_chance(s, d.stone):
				break
		BattleEngine.take_turn(s, {"kind": "catch", "stone": d.stone})
		eq(s.result, "caught", id + " is catchable")
		var story := {"party": ["iron_man"]}
		check(Story.add_caught(story, id, s.fighter(1).level, s.fighter(1).hp) == "party", id + " joins the Story team")
		eq(Progression.level_of(story, id), 11, id + " keeps its catch level")
		var gains := Progression.give_xp_events(story, db, [id], Progression.xp_to_next(11))
		check(gains.any(func(e: Dictionary) -> bool: return e["kind"] == "learn" and e["move"] == d.moves[3]), id + " wants its fourth FIGHT move at Lv 12 (its 4 slots hold 3 moves and a SPECIAL MOVE)")
		eq(Progression.teach_move(story, db, id, d.moves[3], d.moves[0]), "", id + " forgets its first move for it")
		eq(Progression.moveset_of(story, db, id).size(), 4, id + " still knows exactly 4")
		var player: BattleState = BattleEngine.create_battle(db, [id, "iron_man"], "t_slow", {
			"story": true, "levels": {id: 12, "iron_man": 10}, "specials": ["transform", "ultimate", "teamup"]
		})["state"]
		player.fighter(1).max_hp = 1000
		player.fighter(1).hp = 1000
		var shinobi := player.fighter(0)
		shinobi.ultimate_meter = 100
		var pp: int = shinobi.pp[d.ultimate]
		var events := BattleEngine.take_turn(player, {"kind": "ultimate"})
		check(of_type(events, "move").any(func(e: Dictionary) -> bool: return e["move"] == d.ultimate and e.get("ultimate", false)), id + " executes the signature as Ultimate")
		eq(shinobi.pp[d.ultimate], pp, id + " Ultimate spends no signature PP")
		check(BattleEngine.check_action(player, {"kind": "transform"}).contains("No alternate form"), id + " explains unavailable Transform")
		BattleEngine.take_turn(player, {"kind": "switch", "to": 1})
		events = BattleEngine.take_turn(player, {"kind": "teamup", "to": 0})
		check(of_type(events, "teamup_partner").size() == 1, id + " participates from the bench in TEAM-UP")


func t_awake_catch() -> void:
	var db := content()
	var options := {"levels": {"iron_man": 10}, "enemy_level": 10, "wild": "naruto", "stones": ["soul", "mind"], "awake_stones": ["soul"]}
	var awake: BattleState = BattleEngine.create_battle(db, ["iron_man"], "wild", options)["state"]
	var dim: BattleState = BattleEngine.create_battle(db, ["iron_man"], "wild", options.merged({"awake_stones": []}, true))["state"]
	check(is_equal_approx(BattleEngine.catch_chance(awake, "soul"), 0.50), "awake matching Stone moves 40% to 50%")
	eq(BattleEngine.catch_chance(awake, "mind"), BattleEngine.catch_chance(dim, "mind"), "dim Stone keeps ordinary odds")
	eq(awake.clone().awake_stones, ["soul"], "cloning preserves awake Stones")
	var events := BattleEngine.take_turn(awake, {"kind": "catch", "stone": "soul"})
	check(str(of_type(events, "catch_throw")[0]["text"]).contains("awake Soul Stone"), "awake throw has its own cue")
	events = BattleEngine.take_turn(dim, {"kind": "catch", "stone": "soul"})
	check(not str(of_type(events, "catch_throw")[0]["text"]).contains("awake"), "dim throw keeps its original cue")
	options.erase("levels")
	var free: BattleState = BattleEngine.create_battle(db, ["iron_man"], "wild", options)["state"]
	options.erase("awake_stones")
	var bare: BattleState = BattleEngine.create_battle(db, ["iron_man"], "wild", options)["state"]
	eq(BattleEngine.catch_chance(free, "soul"), BattleEngine.catch_chance(bare, "soul"), "free-mode catch rates stay unchanged")
	eq(BattleEngine.take_turn(free, {"kind": "catch", "stone": "soul"}), BattleEngine.take_turn(bare, {"kind": "catch", "stone": "soul"}), "free-mode throw plays identically")


func t_wild_moods() -> void:
	var db := content()
	var party := ["iron_man"]
	var o := {"levels": {"iron_man": 10}, "enemy_level": 10, "wild": "naruto", "wild_mood": "proud"}
	var proud := BattleEngine.create_battle(db, party, "wild", o)
	var s: BattleState = proud["state"]
	eq(s.fighter(1).stage_of("atk"), 1, "proud starts at +1 Attack")
	eq(proud["events"][1]["text"], "Naruto is fired up!", "proud line follows the wild arrival")
	eq(proud["events"][0]["type"], "send_out", "normal arrival plays first")
	o["wild_mood"] = "sleepy"
	var sleepy := BattleEngine.create_battle(db, party, "wild", o)
	s = sleepy["state"]
	eq(s.fighter(1).status, "sleep", "sleepy starts asleep")
	check(s.fighter(1).sleep_turns in [1, 2, 3], "sleepy uses standard sleep duration")
	eq(sleepy["events"][1]["text"], "Naruto is fast asleep...", "sleepy line follows the wild arrival")
	eq(of_type(BattleEngine.take_turn(s, {"kind": "guard", "style": "block"}), "asleep").size(), 1, "sleepy misses its first action")
	o["wild_mood"] = "shy"
	s = BattleEngine.create_battle(db, party, "wild", o)["state"]
	s.fighter(0).max_hp = 1000
	s.fighter(0).hp = 1000
	var first := BattleEngine.take_turn(s, {"kind": "guard", "style": "block"})
	eq(of_type(first, "wild_fled").size(), 0, "shy cannot run on turn 1")
	var action := {"kind": "move", "move": s.fighter(0).moves[0]}
	s.fighter(1).max_hp = 1000
	s.fighter(1).hp = 1000
	var escaped := false
	for seed in range(100):
		s.seed = seed
		var trial := s.clone()
		var events := BattleEngine.take_turn(trial, action)
		if trial.result == "wild_fled":
			escaped = true
			eq(trial.phase, "over", "shy escape ends the battle")
			eq(of_type(events, "wild_fled")[0]["text"], "Naruto ran away!", "shy escape announces the hero")
			eq(BattleEngine.take_turn(s.clone(), action), events, "same seed produces the same escape")
			eq(Progression.xp_for_win(trial), 0, "fleeing awards no XP")
			break
	check(escaped, "a seeded shy hero can flee on turn 2")
	o["wild_mood"] = ""
	var plain := BattleEngine.create_battle(db, party, "wild", o)
	o.erase("wild_mood")
	var default_mood := BattleEngine.create_battle(db, party, "wild", o)
	eq(plain["events"], default_mood["events"], "empty mood keeps normal opening")
	eq(BattleEngine.take_turn(plain["state"], action), BattleEngine.take_turn(default_mood["state"], action), "empty mood keeps normal seeded combat")
	o.erase("levels")
	var free := BattleEngine.create_battle(db, party, "wild", o)
	for mood: String in ["shy", "proud", "sleepy"]:
		o["wild_mood"] = mood
		var same := BattleEngine.create_battle(db, party, "wild", o)
		eq(same["state"].wild_mood, "", "free mode ignores " + mood)
		eq(same["events"], free["events"], "free mode keeps the opening for " + mood)
	o["training"] = true
	var training := BattleEngine.create_battle(db, party, "training_dummy", o)
	eq(training["state"].wild_mood, "", "training ignores wild mood options")
