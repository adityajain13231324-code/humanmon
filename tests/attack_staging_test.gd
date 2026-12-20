extends SceneTree
## Staged attacks (scripts/ui/attack_staging.gd): which moves dash, shoot or cast, and the battle screen
## really moving the attacker across and back. Run: godot --headless --path . -s res://tests/attack_staging_test.gd

const BATTLE := preload("res://scenes/battle/battle.tscn")


class FixtureMain extends Node:
	var content := ContentDB.load_default()
	var progress := {"story": {}}
	var settings := {"battle_theme": "classic", "text_speed": "instant", "reduced_motion": false}

	func sfx(_n: String) -> void:
		pass

	func sfx_pitched(_n: String, _p: float) -> void:
		pass


var _count := 0
var _fail := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, description: String) -> void:
	_count += 1
	if not ok:
		_fail += 1
		printerr("FAIL: ", description)


func _run() -> void:
	_rules()
	await _melee_on_screen(false)
	await _melee_on_screen(true)
	await _ranged_on_screen()
	print("ATTACK STAGING: %d checks, %d failures" % [_count, _fail])
	quit(1 if _fail > 0 else 0)


func _rules() -> void:
	_check(AttackStaging.style("gum_gum_whip", 46) == "melee", "a whip is melee")
	_check(AttackStaging.style("hadoken", 50) == "ranged" and AttackStaging.shot("hadoken") == "orb", "Hadoken is an orb")
	_check(AttackStaging.shot("rifle_burst") == "bullets", "a rifle fires bullets")
	_check(AttackStaging.shot("spartan_laser") == "beam" and AttackStaging.shot("kamehameha") == "beam", "lasers and Kamehameha are beams")
	_check(AttackStaging.shot("aard") == "wave", "Aard is a wave")
	_check(AttackStaging.style("kakashi_lightning_blade", 60) == "melee", "Raikiri is close-in")
	_check(AttackStaging.style("itachi_tsukuyomi", 60) == "cast", "Tsukuyomi is cast")
	_check(AttackStaging.style("focus_punch", 0) == "none", "a move with no power keeps the lunge")
	var db := ContentDB.load_default()
	var styles := {}
	for c in ["luffy", "saitama", "master_chief", "ryu", "geralt", "sung_jinwoo"]:
		for m in db.get_character(c).moves:
			var md := db.get_move(m)
			styles[AttackStaging.style(m, md.power)] = true
	_check(styles.has("melee") and styles.has("ranged") and styles.has("cast"), "the new heroes use all three kinds")


func _start(party: Array, enc: String, reduced: bool) -> Array:
	var proxy := FixtureMain.new()
	proxy.settings["reduced_motion"] = reduced
	root.add_child(proxy)
	var b := BATTLE.instantiate() as Control
	b.set("main", proxy)
	b.set("party_ids", party)
	b.set("encounter_id", enc)
	var levels := {}
	for p in party:
		levels[p] = 30
	var moves := {}
	for p in party:
		moves[p] = ["gum_gum_whip", "rifle_burst"]   # the moves staged below are among its four (others dropped)
	b.set("options", {"levels": levels, "moves": moves, "enemy_level": 12, "story": true, "seed": 5})
	b.set("story", true)
	proxy.add_child(b)
	var deadline := Time.get_ticks_msec() + 15000
	while (b.get("_busy") or b.get("mode") != "main") and Time.get_ticks_msec() < deadline:
		b.call("_do_advance")
		await process_frame
	for i in 60:
		await process_frame
	return [proxy, b]


func _melee_on_screen(reduced: bool) -> void:
	var pair := await _start(["luffy"], "first_fight", reduced)
	var b: Control = pair[1]
	var sp: Dictionary = (b.get("_sprite") as Array)[0]
	var root_node: Control = sp["root"]
	var home: Vector2 = sp["home"]
	var foe_x := ((b.get("_sprite") as Array)[1]["home"] as Vector2).x
	b.call("_do_action", {"kind": "move", "move": "gum_gum_whip"})
	var furthest := 0.0
	var contact := float(b.get("_attack_contact_time"))
	for i in 240:
		await process_frame
		furthest = maxf(furthest, root_node.position.x - home.x)
		if int(b.get("_attack_side")) < 0 and i > 20:
			break
	var tag := "reduced motion" if reduced else "normal"
	if reduced:
		_check(furthest < 1.0, "%s: no dash across" % tag)
	else:
		_check(furthest > (foe_x - home.x) * 0.4, "%s: the attacker dashes most of the way to the foe (%.0f px)" % [tag, furthest])
		_check(contact > 0.3, "%s: the hit waits for the dash" % tag)
	for i in 30:
		await process_frame
	_check(root_node.position.distance_to(home) < 1.0 and root_node.scale.is_equal_approx(Vector2.ONE), "%s: back home at full size" % tag)
	(pair[0] as Node).queue_free()
	await process_frame


func _ranged_on_screen() -> void:
	var pair := await _start(["master_chief"], "first_fight", false)
	var b: Control = pair[1]
	b.call("_do_action", {"kind": "move", "move": "rifle_burst"})
	var saw_shot := false
	for i in 240:
		await process_frame
		saw_shot = saw_shot or not (b.get("_shots") as Array).is_empty()
		if int(b.get("_attack_side")) < 0 and i > 20:
			break
	_check(saw_shot, "a ranged move sends a shot across")
	(pair[0] as Node).queue_free()
	await process_frame
