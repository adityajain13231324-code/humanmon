extends SceneTree
## SPECIAL MOVES: every hero's deadly 1 PP signature attacks (data/moves/hero_specials.json), their rules in the
## engine, and their long cinematics on the real battle screen (one of every style, full motion and Reduced Motion).
## godot --headless --path . -s tests/hero_specials_test.gd

const BATTLE := preload("res://scenes/battle/battle.tscn")

var checks := 0
var failures := 0


class FixtureMain extends Node:
	var content := ContentDB.load_default()
	var progress := {"story": {}}
	var settings := {"battle_theme": "classic", "text_speed": "instant", "reduced_motion": false, "battle_speed": "2x"}

	func sfx(_n: String) -> void:
		pass

	func sfx_pitched(_n: String, _p: float) -> void:
		pass

	func music(_n: String, _f := 0.0) -> void:
		pass


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", title)


func battle(content: ContentDB, hero: String, level: int, foe_level := 30) -> BattleState:
	var r := BattleEngine.create_battle(content, [hero], "clock_warden",
		{"levels": {hero: level}, "moves": {hero: arts_first(content, hero, level)}, "enemy_level": foe_level, "story": true, "seed": 7, "specials": ["ultimate"]})
	return r["state"]


## Four moves with every SPECIAL MOVE the hero has learned by `level` in them (a hero carries 4: they share the
## slots with its FIGHT moves), the rest its newest FIGHT moves.
static func arts_first(content: ContentDB, hero: String, level: int) -> Array:
	var d := content.get_character(hero)
	var out: Array = []
	for r in Progression.learned_at(d, content, level):
		if bool(r["art"]):
			out.append(str(r["id"]))
	var normal := Progression.default_moveset(d, content, level, false)
	for i in range(normal.size() - 1, -1, -1):
		if out.size() < Progression.MOVE_SLOTS:
			out.append(normal[i])
	return out


func data_test() -> void:
	var content := ContentDB.load_default()
	check(content.errors.is_empty(), "the content loads: %s" % str(content.errors.slice(0, 3)))
	var styles := {}
	var missing: Array = []
	for hid in ContentDB.ROSTER:
		var ids: Array = content.specials_of(hid)
		if ids.size() < 2 or ids.size() > 3:
			missing.append(hid)
		for mid in ids:
			var m := content.get_move(mid)
			var art: Dictionary = content.art_recipes.get(mid, {})
			styles[str(art.get("style", ""))] = true
			check(m.pp == 1 and m.name.length() <= 12 and m.description != "", "%s is a 1 PP special with a short name and a description" % mid)
			check(str(art.get("motif", "")) in SpecialArtFX.MOTIFS, "%s uses a motif the effects know" % mid)
	check(missing.is_empty(), "every hero in the roster has 2 or 3 SPECIAL MOVES (missing: %s)" % str(missing))
	for st in SpecialArtFX.STYLES:
		check(styles.has(st), "some hero uses the %s style" % st)
	check(SpecialArtFX.STYLES == ContentDB.SpecialArtStyles.STYLES, "the content check and the effects agree on the styles")


func rules_test() -> void:
	var content := ContentDB.load_default()
	# unlocks by level: 8, 14, 26
	var s := battle(content, "goku", 7)
	check(s.fighter(0).arts.is_empty(), "no SPECIAL MOVES before level 8")
	var menu := BattleEngine.special_options(s)
	check(not menu.any(func(o): return str(o["id"]) == "arts"), "no SPECIAL MOVES among its four moves at level 7: SPECIAL doesn't list them")
	check(BattleEngine.art_options(s).is_empty(), "SPECIAL MOVES lists only the ones it knows")
	check(BattleEngine.check_action(s, {"kind": "art", "move": content.specials_of("goku")[0]}).contains("level 8"), "a locked special says the level it unlocks at")
	s = battle(content, "goku", 8)
	check(s.fighter(0).arts.size() == 1, "one special at level 8")
	s = battle(content, "goku", 13)
	check(s.fighter(0).arts.size() == 1, "one special at level 13")
	s = battle(content, "goku", 14)
	check(s.fighter(0).arts.size() == 2, "two specials at level 14")
	s = battle(content, "goku", 25)
	check(s.fighter(0).arts.size() == 2, "still two at level 25")
	s = battle(content, "goku", 26)
	check(s.fighter(0).arts.size() == 3, "all three at level 26")
	# once per battle, and deadly
	var mid: String = content.specials_of("goku")[0]
	var me := s.fighter(0)
	var foe_hp := s.fighter(1).hp
	var ev := BattleEngine.take_turn(s, {"kind": "art", "move": mid})
	check(ev.any(func(e): return str(e["type"]) == "move" and str(e.get("move", "")) == mid), "the special is used")
	check(s.fighter(1).hp < foe_hp or s.result != "", "it hits the foe")
	check(int(me.pp[mid]) == 0, "it spends its 1 PP")
	if s.result == "":
		check(BattleEngine.check_action(s, {"kind": "art", "move": mid}).contains("used up"), "it can't be used twice in one battle")
	# items that refill uses don't refill specials
	check(BattleEngine.is_art(mid) and not BattleEngine.is_art(me.moves[0]), "specials are told apart from normal moves")
	# the next battle gives it back
	var s2 := battle(content, "goku", 36)
	check(int(s2.fighter(0).pp[mid]) == 1, "the next battle starts with it ready again")
	# deadly: much more than the best normal move, without being a sure knockout at full HP
	for pair in [["goku", "kratos"], ["levi_ackerman", "thor"], ["naruto", "sasuke"], ["iron_man", "batman"]]:
		var a := Fighter.create(content.characters[pair[0]], content, 0, 0, 36, false, true)
		var t := Fighter.create(content.characters[pair[1]], content, 1, 0, 36, false, true)
		var best := 0
		for m in a.moves:
			best = maxi(best, int(BattleEngine.damage_against(content, a, m, t)["damage"]))
		var first := int(BattleEngine.damage_against(content, a, content.specials_of(pair[0])[0], t)["damage"])
		var last := int(BattleEngine.damage_against(content, a, content.specials_of(pair[0])[-1], t)["damage"])
		check(first >= best * 3 / 2, "%s's first special hits much harder than its best move (%d vs %d)" % [pair[0], first, best])
		check(last < t.max_hp, "%s's strongest special is not a sure knockout at full HP (%d of %d)" % [pair[0], last, t.max_hp])
	# enemies never get specials
	check(s.fighter(1).arts.is_empty(), "the other side has no SPECIAL MOVES")


## Plays one special on the real battle screen and returns the state.
func screen(hero: String, n: int, reduced: bool) -> Dictionary:
	var proxy := FixtureMain.new()
	proxy.settings["reduced_motion"] = reduced
	root.add_child(proxy)
	var b := BATTLE.instantiate() as Control
	b.set("main", proxy)
	b.set("party_ids", [hero])
	b.set("encounter_id", "clock_warden")
	b.set("options", {"levels": {hero: 50}, "moves": {hero: arts_first(proxy.content, hero, 50)}, "enemy_level": 30, "story": true, "seed": 3, "specials": ["ultimate"]})
	b.set("story", true)
	proxy.add_child(b)
	await settle(b, 6000)
	var st: BattleState = b.get("state")
	var mid: String = proxy.content.specials_of(hero)[n - 1]
	b.call("_show_special")
	var shown := false
	for c in (b.get("_menu_area") as Control).get_children():
		if c is Button and str(c.get_meta("special_id", "")) == "arts":
			shown = true
	b.call("_show_arts")
	var buttons := 0
	for c in (b.get("_menu_area") as Control).get_children():
		if c is Button and c.has_meta("move_id"):
			buttons += 1
	var fx_seen := false
	var foe_hp := st.fighter(1).hp
	b.call("_do_action", {"kind": "art", "move": mid, "target": 0})
	var deadline := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < deadline:
		for c in b.get_children():
			if c is SpecialArtFX:
				fx_seen = true
		var m := str(b.get("mode"))
		if not bool(b.get("_busy")) and (m == "main" or m == "end" or m == "replace"):
			break
		if not bool(b.get("_typing")) and int(b.get("_attack_side")) < 0 and bool(b.get("_waiting")):
			b.call("_do_advance")
		await process_frame
	var left := 0
	for c in b.get_children():
		if c is SpecialArtFX:
			left += 1
	var out := {"menu": shown, "buttons": buttons, "fx": fx_seen, "left": left, "hit": st.fighter(1).hp < foe_hp or st.result == "victory",
		"hero_visible": (b.get("_sprite")[0]["root"] as Control).modulate.a > 0.99, "hud": (b.get("_hud") as Control).modulate.a > 0.99}
	proxy.queue_free()
	await process_frame
	return out


func settle(b: Control, ms: int) -> void:
	var deadline := Time.get_ticks_msec() + ms
	await process_frame
	while Time.get_ticks_msec() < deadline:
		var m := str(b.get("mode"))
		if not bool(b.get("_busy")) and (m == "main" or m == "end" or m == "replace"):
			return
		if not bool(b.get("_typing")) and int(b.get("_attack_side")) < 0 and bool(b.get("_waiting")):
			b.call("_do_advance")
		await process_frame


func screens_test() -> void:
	var content := ContentDB.load_default()
	# one hero for every style
	var picked := {}
	for hid in ContentDB.ROSTER:
		var ids: Array = content.specials_of(hid)
		for i in ids.size():
			var st := str((content.art_recipes[ids[i]] as Dictionary)["style"])
			if not picked.has(st):
				picked[st] = [hid, i + 1]
	for st in SpecialArtFX.STYLES:
		var pick: Array = picked[st]
		var r: Dictionary = await screen(pick[0], pick[1], false)
		check(r["menu"] and r["buttons"] == content.specials_of(pick[0]).size(), "%s: the SPECIAL tab opens SPECIAL MOVES with every special listed" % st)
		check(r["fx"] and r["left"] == 0, "%s: the cinematic plays and cleans up after itself" % st)
		check(r["hit"], "%s: the hit lands" % st)
		check(r["hero_visible"] and r["hud"], "%s: the hero and the battle HUD come back afterwards" % st)
	var q: Dictionary = await screen("goku", 1, true)
	check(q["fx"] and q["left"] == 0 and q["hit"], "Reduced Motion plays the short calm version")


func run() -> void:
	AudioServer.set_bus_mute(0, true)
	Engine.time_scale = 6.0
	data_test()
	rules_test()
	await screens_test()
	print("HERO SPECIALS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
