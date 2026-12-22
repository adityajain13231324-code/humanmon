extends SceneTree
## New normal moves, Transform forms and the Transform lesson in Jun's first fight.
##   data/moves/hero_new_moves.json (tools/make_hero_new_moves.py), scripts/ui/move_choreo.gd,
##   BattleEngine (form stats, form moves, the lesson), BattleScreen (choreographies, auras, coaching).
## Run: godot --headless --path . -s res://tests/hero_new_moves_test.gd

const BATTLE := preload("res://scenes/battle/battle.tscn")


class FixtureMain extends Node:
	var content := ContentDB.load_default()
	var progress := {"story": {}}
	var settings := {"battle_theme": "classic", "text_speed": "instant", "reduced_motion": false}

	func sfx(_n: String) -> void:
		pass

	func sfx_pitched(_n: String, _p: float) -> void:
		pass

	func music(_n: String, _f := 0.0) -> void:
		pass


var _count := 0
var _fail := 0
var db: ContentDB


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, description: String) -> void:
	_count += 1
	if not ok:
		_fail += 1
		printerr("FAIL: ", description)


func _run() -> void:
	db = ContentDB.load_default()
	_check(db.is_valid(), "content loads: %s" % str(db.errors.slice(0, 5)))
	_data_rules()
	_form_rules()
	_lesson_rules()
	await _every_choreography_on_screen()
	await _transform_on_screen()
	await _lesson_on_screen()
	print("HERO NEW MOVES: %d checks, %d failures" % [_count, _fail])
	quit(1 if _fail > 0 else 0)


func _data_rules() -> void:
	# look-alikes (Arkham Batman, Miles, 2099) share their base hero's kit, new moves included
	const LOOKALIKES := {"batman_arkham": "batman", "miles_morales": "spider_man", "spider_man_2099": "spider_man"}
	for alt in LOOKALIKES:
		_check(db.hero_new_moves.get(alt, []) == db.hero_new_moves.get(LOOKALIKES[alt], ["none"]), "%s learns the same new moves as %s" % [alt, LOOKALIKES[alt]])
	var story_heroes: Array = db.hero_new_moves.keys().filter(func(h): return not LOOKALIKES.has(h))
	_check(story_heroes.size() == 52, "52 Story heroes get new moves (%d)" % story_heroes.size())
	var seen := {}
	var chors := {}
	for hid in story_heroes:
		var c := db.get_character(hid)
		_check(c.moves.size() == 6, "%s has 6 FIGHT moves" % hid)
		# the old four keep their own order; each new move sits before the first old move learned later
		var added: Array = db.hero_new_moves.get(hid, []).map(func(row): return str(row[0]))
		var ok := true
		for i in c.moves.size():
			if not added.has(c.moves[i]):
				continue
			for j in range(i + 1, c.moves.size()):
				if not added.has(c.moves[j]):
					if c.move_levels[j] <= c.move_levels[i]:
						ok = false
					break
			for j in i:
				if not added.has(c.moves[j]) and c.move_levels[j] > c.move_levels[i]:
					ok = false
		_check(ok, "%s's new moves sit where they unlock, old moves keep their order" % hid)
		var news: Array = db.hero_new_moves[hid]
		_check(int(news[0][1]) == 3 and int(news[1][1]) == 8, "%s learns its new moves at Lv 3 and Lv 8" % hid)
		var stones := {}
		for row in news:
			var mid := str(row[0])
			var m := db.get_move(mid)
			_check(not seen.has(mid), "%s is only %s's" % [mid, hid])
			seen[mid] = true
			_check(m.power >= 40 and m.power <= 60 and m.pp >= 10 and m.name.length() <= 12 and m.description != "",
				"%s is a normal move (power %d, %d PP, short name)" % [mid, m.power, m.pp])
			_check(not BattleEngine.is_art(mid) and m.pp > 1, "%s is not a 1 PP SPECIAL" % mid)
			var rec: Dictionary = db.stage_recipes.get(mid, {})
			_check(MoveChoreo.has_chor(rec), "%s has a choreography" % mid)
			chors[str(rec.get("chor", ""))] = true
			stones[m.stone] = true
		_check(stones.size() == 2, "%s's two new moves use different Stones" % hid)
		# the old shared moves (Punch, Kick, Slam) are no longer the only plain options
		var unique := 0
		for mid in c.moves:
			if not mid in ["punch", "kick", "slam"]:
				unique += 1
		_check(unique >= 5, "%s has at least five moves of its own" % hid)
	_check(chors.size() == MoveChoreo.CHORS.size(), "every choreography is used (%d of %d)" % [chors.size(), MoveChoreo.CHORS.size()])
	_check(db.get_character("naruto").moves.size() == 4, "Shinobi fighters keep their four authored moves")


func _form_rules() -> void:
	_check(db.hero_transforms.size() == 18, "every hero with a Transform has a form entry")
	for hid in db.hero_transforms:
		var t: Dictionary = db.hero_transforms[hid]
		_check(str((t.get("aura", {}) as Dictionary).get("kind", "")) in MoveChoreo.AURAS, "%s's form has a known aura" % hid)
		_check(not (t.get("stats", {}) as Dictionary).is_empty(), "%s's form has its own stats" % hid)
	var plain := ["captain_america", "edward_elric", "flash", "batman", "black_widow", "deadpool", "boba_fett", "hulk"]
	for hid in plain:
		_check(not (db.transform_of(hid).get("upgrade", {}) as Dictionary).is_empty(), "%s's plain-looking form powers up a move" % hid)
	# Flash: Speed Force gives SPD +2 and turns Quick Hit into Lightning Toss.
	var r := BattleEngine.create_battle(db, ["flash"], "first_fight", {"specials": ["transform"], "levels": {"flash": 20}, "moves": {"flash": ["quick_hit", "speed_tornado"]}, "enemy_level": 5})
	var s: BattleState = r["state"]
	var before := BattleEngine.move_options(s)
	_check(not before[0].has("as"), "base Flash shows plain Quick Hit")
	var ev := BattleEngine.take_turn(s, {"kind": "transform"})
	var stat_ev := ev.filter(func(e): return e["type"] == "stat" and e["stat"] == "spd" and int(e["side"]) == 0)
	_check(s.fighter(0).transformed and s.fighter(0).stage_of("spd") == 2 and stat_ev.size() == 1, "Speed Force raises SPD by 2")
	var tev := ev.filter(func(e): return e["type"] == "transform")
	_check(tev.size() == 1 and str(tev[0].get("title", "")) == "SPEED FORCE!", "the transform event carries the form's title")
	var opts := BattleEngine.move_options(s)
	_check(opts[0].has("as") and (opts[0]["as"] as MoveDef).id == "lightning_toss", "FIGHT shows Lightning Toss in place of Quick Hit")
	var pp := int(s.fighter(0).pp["quick_hit"])
	ev = BattleEngine.take_turn(s, {"kind": "move", "move": "quick_hit"})
	var mv := ev.filter(func(e): return e["type"] == "move" and int(e["side"]) == 0)
	_check(mv.size() == 1 and str(mv[0]["move"]) == "lightning_toss", "transformed Flash really uses Lightning Toss")
	_check(int(s.fighter(0).pp["quick_hit"]) == pp - 1, "it spends Quick Hit's uses")
	# A form without an upgrade keeps its moves.
	r = BattleEngine.create_battle(db, ["goku"], "first_fight", {"specials": ["transform"], "levels": {"goku": 20}, "enemy_level": 5})
	s = r["state"]
	BattleEngine.take_turn(s, {"kind": "transform"})
	_check(BattleEngine.move_options(s).all(func(o): return not o.has("as")), "Super Saiyan keeps Goku's moves")
	# The upgrade's text in the menu
	_check(BattleEngine.form_perk_text(db, "batman") == ", DEF +2, SPD -1", "Armoured Batsuit menu text")


func _lesson_rules() -> void:
	var r := BattleEngine.create_battle(db, ["iron_man"], "rival_jun_1_vs_iron_man",
		{"specials": ["transform"], "levels": {"iron_man": 6}, "enemy_level": 6, "story": true, "tutorial": "transform", "seed": 4})
	var s: BattleState = r["state"]
	_check(s != null and s.tutorial == "transform", "the Jun battle carries the Transform lesson")
	var ev: Array = r["events"]
	_check(ev.any(func(e): return e["type"] == "lesson") and ev.any(func(e): return e["type"] == "tip" and str(e["text"]).contains("TRANSFORM")),
		"the lesson starts with the gauntlet answering Jun's shard and a tip")
	_check(BattleEngine.transform_lesson_open(s) and BattleEngine.transform_cost_now(s, s.fighter(0)) == 0, "the first Transform is free")
	_check(BattleEngine.special_options(s)[0]["enabled"], "TRANSFORM is unlocked in the lesson")
	# Not transforming at first: a reminder after the second turn
	BattleEngine.take_turn(s, {"kind": "guard", "style": "block"})
	ev = BattleEngine.take_turn(s, {"kind": "move", "move": "punch"})
	_check(s.result != "" or ev.any(func(e): return e["type"] == "tip" and str(e["text"]).contains("still glowing")), "a reminder after turn 2")
	if s.result != "":
		return
	var hp := s.fighter(0).hp
	ev = BattleEngine.take_turn(s, {"kind": "transform"})
	var tev := ev.filter(func(e): return e["type"] == "transform")
	_check(tev.size() == 1 and int(tev[0]["cost"]) == 0, "the lesson's Transform costs no HP")
	_check(s.fighter(0).hp <= hp and not BattleEngine.transform_lesson_open(s), "the lesson is done once you transform")
	_check(ev.any(func(e): return e["type"] == "tip" and str(e["text"]).contains("once per battle")), "it explains the normal cost afterwards")
	# Without the lesson the cost is normal
	var r2 := BattleEngine.create_battle(db, ["iron_man"], "rival_jun_1_vs_iron_man", {"specials": ["transform"], "levels": {"iron_man": 6}, "enemy_level": 6, "story": true})
	var s2: BattleState = r2["state"]
	_check(BattleEngine.transform_cost_now(s2, s2.fighter(0)) == BattleEngine.transform_cost(s2.fighter(0)), "outside the lesson Transform costs HP")
	_check(not (r2["events"] as Array).any(func(e): return e["type"] == "lesson"), "no lesson outside Jun's fight")
	# Progression: the flag keeps Transform in SPECIAL
	var opts := Progression.battle_options({"flags": {"transform_unlocked": true}}, ["iron_man"])
	_check((opts["specials"] as Array).has("transform"), "transform_unlocked keeps TRANSFORM in SPECIAL")


func _start(party: Array, enc: String, extra := {}) -> Array:
	var proxy := FixtureMain.new()
	root.add_child(proxy)
	var b := BATTLE.instantiate() as Control
	b.set("main", proxy)
	b.set("party_ids", party)
	b.set("encounter_id", enc)
	var levels := {}
	for p in party:
		levels[p] = 30
	var o := {"levels": levels, "enemy_level": 12, "story": true, "seed": 5, "specials": ["transform"]}
	o.merge(extra, true)
	b.set("options", o)
	b.set("story", true)
	proxy.add_child(b)
	await _settle(b)
	return [proxy, b]


func _settle(b: Control) -> void:
	var deadline := Time.get_ticks_msec() + 20000
	await process_frame
	while Time.get_ticks_msec() < deadline:
		var m := str(b.get("mode"))
		if not b.get("_busy") and (m == "main" or m == "end" or m == "replace"):
			return
		if not b.get("_typing") and int(b.get("_attack_side")) < 0:
			b.call("_do_advance")
		await process_frame


## One move for every choreography: the attacker leaves home, effects are drawn, the hit waits for the
## move, and both fighters end up back on their spots at full size.
func _every_choreography_on_screen() -> void:
	var picks := {}
	for mid in db.stage_recipes:
		var ch := str((db.stage_recipes[mid] as Dictionary).get("chor", ""))
		if picks.has(ch):
			continue
		for hid in db.hero_new_moves:
			if (db.get_character(hid).moves as Array).has(mid):
				picks[ch] = [hid, mid]
				break
	_check(picks.size() == MoveChoreo.CHORS.size(), "a hero to show every choreography")
	for ch in picks:
		var hid := str(picks[ch][0])
		var mid := str(picks[ch][1])
		var pair := await _start([hid], "first_fight", {"moves": {hid: [mid]}})   # the move to show is one of its four
		var b: Control = pair[1]
		var sp: Dictionary = (b.get("_sprite") as Array)[0]
		var foe: Dictionary = (b.get("_sprite") as Array)[1]
		var aroot: Control = sp["root"]
		var froot: Control = foe["root"]
		b.call("_do_action", {"kind": "move", "move": mid})
		await process_frame
		var contact := float(b.get("_attack_contact_time"))
		var finish := float(b.get("_attack_finish_time"))
		var moved := 0.0
		var fx := 0
		for i in 360:
			await process_frame
			moved = maxf(moved, aroot.position.distance_to(sp["home"]))
			fx = maxi(fx, (b.get("_mfx") as Array).size())
			if int(b.get("_attack_side")) < 0 and i > 30:
				break
		_check(contact > 0.15 and finish >= contact, "%s (%s): the hit lands after the wind-up (%.2f of %.2f s)" % [ch, mid, contact, finish])
		_check(fx > 0, "%s (%s): draws its effects" % [ch, mid])
		_check(moved > 6.0, "%s (%s): the attacker moves (%.0f px)" % [ch, mid, moved])
		await _settle(b)
		for i in 40:
			await process_frame
		_check(aroot.position.distance_to(sp["home"]) < 1.5 and aroot.scale.is_equal_approx(Vector2.ONE) and is_zero_approx(aroot.rotation),
			"%s (%s): the attacker is back home" % [ch, mid])
		_check(froot.position.distance_to(foe["home"]) < 1.5 and is_zero_approx(froot.rotation) and froot.scale.is_equal_approx(Vector2.ONE),
			"%s (%s): the target is back on its spot" % [ch, mid])
		(pair[0] as Node).queue_free()
		await process_frame


func _transform_on_screen() -> void:
	var pair := await _start(["hulk"], "first_fight")
	var b: Control = pair[1]
	b.call("_do_action", {"kind": "transform"})
	var saw_title := false
	var saw_fx := false
	for i in 300:
		await process_frame
		saw_fx = saw_fx or not (b.get("_mfx") as Array).is_empty()
		for p in b.get("_popups"):
			saw_title = saw_title or str(p["text"]) == "WORLDBREAKER!"
		if not b.get("_busy") and str(b.get("mode")) == "main":
			break
	var st: BattleState = b.get("state")
	_check(st.fighter(0).transformed and st.fighter(0).stage_of("def") == 1, "Worldbreaker: transformed with DEF +1")
	_check(saw_fx and saw_title, "the power-up plays with its title")
	var sp: Dictionary = (b.get("_sprite") as Array)[0]
	_check(str(sp["uid"]).ends_with("|T") and (sp["root"] as Control).position.distance_to(sp["home"]) < 1.5, "the form's sheet is on and the hero is back on its spot")
	(pair[0] as Node).queue_free()
	await process_frame


func _lesson_on_screen() -> void:
	var pair := await _start(["iron_man"], "rival_jun_1_vs_iron_man", {"tutorial": "transform", "levels": {"iron_man": 6}, "enemy_level": 6})
	var b: Control = pair[1]
	_check(str(b.get("mode")) == "main", "the lesson battle reaches the command menu")
	var fo := b.get_viewport().gui_get_focus_owner()
	_check(fo is Button and (fo as Button).text == "SPECIAL", "the lesson puts the cursor on SPECIAL")
	_check(bool(b.call("_coaching_transform")), "the coaching arrow is up")
	b.call("_show_special")
	await process_frame
	fo = b.get_viewport().gui_get_focus_owner()
	_check(fo is Button and str((fo as Button).get_meta("special_id", "")) == "transform", "SPECIAL opens on TRANSFORM")
	_check(str((b.get("_side_info") as RichTextLabel).text).contains("Free this time"), "the menu says this one is free")
	(fo as Button).pressed.emit()
	await process_frame
	_check(str(b.get("mode")) == "transform_fight", "TRANSFORM opens the move list for the form's strike")
	var st: BattleState = b.get("state")
	var strike: String = st.fighter(0).moves[0]
	var pp_before := int(st.fighter(0).pp[strike])
	b.call("_do_action", {"kind": "transform", "move": strike})
	await _settle(b)
	_check(st.fighter(0).transformed and st.tutorial_transformed, "the hero transformed in the lesson")
	_check(int(st.fighter(0).pp[strike]) == pp_before - 1 or st.result != "", "the form struck in the same turn")
	_check(not bool(b.call("_coaching_transform")), "the coaching stops once you transform")
	(pair[0] as Node).queue_free()
	await process_frame
