class_name MoveChoreo
extends RefCounted
## Staged animations for the moves that have a "stage" recipe (data/moves/hero_new_moves.json), drawn in
## code, and the Transform auras. BattleScreen calls play() from _staged_attack when a move has a recipe;
## it moves the attacker (and sometimes the target) with tweens and adds short-lived effects to
## BattleScreen._mfx, which BattleScreen draws with draw_fx() every frame.
##
## Every choreography has the same beats as the other staged attacks: wind-up, travel (a dash, a leap, a
## shot), the hit, the target's reaction and the way home. play() returns the second the damage lands
## ("contact") and how long the whole thing takes ("total"), both in real seconds.
##
## Recipe: {chor, c1, c2, hits, shape, motion}. See tools/make_hero_new_moves.py for the list.

const CHORS := ["combo", "uppercut", "dash_through", "ground_wave", "volley", "eruption", "bolt", "vortex",
	"grab_slam", "beam_sweep", "rain", "bind", "spin_dash", "dive", "burst"]
const AURAS := ["lightning", "flame", "gamma", "stars", "glyph", "armor", "jets", "sparks", "frost", "dark",
	"petals", "ki", "void"]
## What the hit leaves where it lands (BattleScreen._impact_fx kinds).
const IMPACT := {"combo": "blade", "dash_through": "blade", "spin_dash": "blade", "uppercut": "blunt",
	"dive": "blunt", "ground_wave": "blunt", "grab_slam": "blunt", "burst": "beam", "beam_sweep": "beam",
	"bolt": "beam", "eruption": "blunt", "vortex": "cast", "bind": "cast", "volley": "", "rain": ""}
const DUST := Color("d8cbb4")


static func has_chor(rec: Dictionary) -> bool:
	return str(rec.get("chor", "")) in CHORS


static func col(rec: Dictionary, key: String, fallback: Color) -> Color:
	var h := str(rec.get(key, ""))
	return Color(h) if h.is_valid_html_color() else fallback


## Plays one recipe. bs is the BattleScreen. Returns {"contact": seconds, "total": seconds, "fx": impact}.
static func play(bs: Object, side: int, att: Dictionary, tgt: Dictionary, rec: Dictionary, stone_col: Color) -> Dictionary:
	bs.call("_stop_stage", side)
	var c := {
		"bs": bs, "side": side, "att": att, "tgt": tgt, "rec": rec,
		"r": float(bs.call("_attack_rate")),
		"c1": col(rec, "c1", stone_col), "c2": col(rec, "c2", Color.WHITE),
		"hits": maxi(1, int(rec.get("hits", 1))), "shape": str(rec.get("shape", "")),
		"root": att["root"], "home": att["home"],
		"ac": bs.call("_sp_center", att), "tc": bs.call("_sp_center", tgt),
		"troot": tgt["root"], "thome": tgt["home"],
		"few": bool(bs.call("_low_effects")),
	}
	var dir: Vector2 = ((c["tc"] as Vector2) - (c["ac"] as Vector2)).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2(1, 0) if side == 0 else Vector2(-1, 0)
	c["dir"] = dir
	var tw: Tween = (bs as Node).create_tween().set_speed_scale(c["r"])
	c["tw"] = tw
	(bs.get("_stage_tween") as Array)[side] = {"tw": tw, "root": att["root"], "home": att["home"]}
	var troot: Control = c["troot"]
	var aroot: Control = c["root"]
	if aroot.get_parent() == troot.get_parent() and aroot.get_index() < troot.get_index():
		aroot.get_parent().move_child(aroot, troot.get_index())   # the attacker is drawn over the one it runs into
	var out: Dictionary
	match str(rec.get("chor", "")):
		"combo":
			out = _combo(c)
		"uppercut":
			out = _uppercut(c)
		"dash_through":
			out = _dash_through(c)
		"ground_wave":
			out = _ground_wave(c)
		"volley":
			out = _volley(c)
		"eruption":
			out = _eruption(c)
		"bolt":
			out = _bolt(c)
		"vortex":
			out = _vortex(c)
		"grab_slam":
			out = _grab_slam(c)
		"beam_sweep":
			out = _beam_sweep(c)
		"rain":
			out = _rain(c)
		"bind":
			out = _bind(c)
		"spin_dash":
			out = _spin_dash(c)
		"dive":
			out = _dive(c)
		_:
			out = _burst_palm(c)
	tw.tween_callback(func():
		(bs.get("_stage_tween") as Array)[side] = null)
	var kind := str(IMPACT.get(str(rec.get("chor", "")), ""))
	out["fx"] = {"kind": kind, "col": c["c1"]}
	return out


# ------------------------------------------------------------------ helpers

## Real seconds for tween seconds.
static func _real(c: Dictionary, x: float) -> float:
	return x / float(c["r"])


static func _add(c: Dictionary, fx: Dictionary) -> void:
	fx["t"] = 0.0
	(c["bs"].get("_mfx") as Array).append(fx)


static func _spark(c: Dictionary, at: Vector2, big := false) -> void:
	var col: Color = c["c1"]
	_add(c, {"kind": "star", "at": at, "dur": 0.22, "col": col, "c2": c["c2"], "r": 26.0 if big else 16.0,
		"rot": randf() * TAU})
	c["bs"].call("_burst", at, col, 4 if c["few"] else (12 if big else 7), 150.0 if big else 110.0)


## Shape-flavoured mark for one blow of a combo.
static func _blow(c: Dictionary, at: Vector2, big: bool) -> void:
	var bs: Object = c["bs"]
	var col: Color = c["c1"]
	match str(c["shape"]):
		"blade", "water", "shard":
			var ang := randf_range(-1.1, 1.1)
			var off := Vector2.from_angle(ang) * (40.0 if big else 30.0)
			(bs.get("_slashes") as Array).append({"a": at - off, "b": at + off, "t": 0.0, "dur": 0.3, "col": col})
			if str(c["shape"]) == "water":
				_add(c, {"kind": "arc", "at": at, "dur": 0.32, "col": col, "r": 30.0, "a0": ang})
			_spark(c, at, big)
		"bolt":
			_add(c, {"kind": "bolt", "from": at + Vector2(randf_range(-30, 30), -46), "to": at, "dur": 0.18, "col": col, "w": 3.0, "seed": randi()})
			_spark(c, at, big)
		"smoke":
			_add(c, {"kind": "puff", "at": at, "dur": 0.4, "col": Color("5a5a6a"), "r": 22.0})
			_spark(c, at, big)
		_:
			_spark(c, at, big)
	bs.call("_sfx", "attack")


## A short jolt of the target (always back home well before the hit lands).
static func _jolt(c: Dictionary, amount: float) -> void:
	var troot: Control = c["troot"]
	var home: Vector2 = c["thome"]
	var push := Vector2(c["dir"]) * amount
	var t2: Tween = (c["bs"] as Node).create_tween().set_speed_scale(c["r"])
	t2.tween_property(troot, "position", home + push, 0.03)
	t2.tween_property(troot, "position", home, 0.06)


static func _dest_near(c: Dictionary, gap_k := 0.34) -> Vector2:
	var tgt: Dictionary = c["tgt"]
	var att: Dictionary = c["att"]
	var gap := float(tgt["size"]) * gap_k + float(att["size"]) * 0.2
	return Vector2(c["home"]) + (Vector2(c["tc"]) - Vector2(c["dir"]) * gap - Vector2(c["ac"]))


static func _depth(c: Dictionary) -> float:
	return clampf(lerpf(1.0, float(c["tgt"]["size"]) / maxf(float(c["att"]["size"]), 1.0), 0.6), 0.78, 1.22)


## Crouch back before going.
static func _windup(c: Dictionary, wind := 0.08) -> void:
	var tw: Tween = c["tw"]
	var root: Control = c["root"]
	tw.tween_property(root, "position", Vector2(c["home"]) - Vector2(c["dir"]) * 12.0, wind).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		c["bs"].call("_burst", c["bs"].call("_feet", c["att"]), DUST, 5, 80.0))


static func _run_to(c: Dictionary, dest: Vector2, dash := 0.15) -> void:
	var tw: Tween = c["tw"]
	var root: Control = c["root"]
	var start: Vector2 = Vector2(c["home"]) - Vector2(c["dir"]) * 12.0
	var depth := _depth(c)
	var col: Color = c["c1"]
	tw.tween_method(func(k: float):
		root.position = start.lerp(dest, k)
		root.scale = Vector2.ONE.lerp(Vector2.ONE * depth, k)
		_trail(c, col), 0.0, 1.0, dash).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


static func _trail(c: Dictionary, col: Color) -> void:
	if c["few"]:
		return
	var p: Vector2 = c["bs"].call("_sp_center", c["att"])
	_add(c, {"kind": "ghost", "at": p, "dur": 0.2, "col": col, "size": float(c["att"]["size"]) * 0.5})


static func _home_hop(c: Dictionary, from: Vector2, dur := 0.2) -> void:
	var tw: Tween = c["tw"]
	var root: Control = c["root"]
	var home: Vector2 = c["home"]
	var depth := root.scale.x
	tw.tween_method(func(k: float):
		root.position = from.lerp(home, k) + Vector2(0, -sin(k * PI) * 16.0)
		root.scale = Vector2.ONE * lerpf(depth, 1.0, k)
		root.rotation = 0.0, 0.0, 1.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func():
		root.scale = Vector2.ONE
		root.rotation = 0.0
		root.modulate.a = 1.0)


static func _blink_home(c: Dictionary) -> void:
	var tw: Tween = c["tw"]
	var root: Control = c["root"]
	tw.tween_property(root, "modulate:a", 0.0, 0.05)
	tw.tween_callback(func():
		root.position = c["home"]
		root.scale = Vector2.ONE
		root.rotation = 0.0)
	tw.tween_property(root, "modulate:a", 1.0, 0.15)


static func _swing(c: Dictionary) -> void:
	(c["tw"] as Tween).tween_callback(func(): c["bs"].call("_swing", c["att"]))


static func _shake(c: Dictionary, amount: float) -> void:
	var bs: Object = c["bs"]
	bs.set("_shake", maxf(float(bs.get("_shake")), amount))


static func _crater(c: Dictionary, big: bool) -> void:
	var feet: Vector2 = c["bs"].call("_feet", c["tgt"])
	var rings: Array = c["bs"].get("_rings")
	rings.append({"at": feet, "t": 0.0, "dur": 0.45, "col": DUST, "r0": 10.0, "r1": 90.0 if big else 70.0, "w": 4.0, "squash": 0.3})
	rings.append({"at": Vector2(c["tc"]), "t": 0.0, "dur": 0.3, "col": Color(c["c1"]).lerp(Color.WHITE, 0.3), "r0": 10.0, "r1": 60.0, "w": 5.0})
	c["bs"].call("_burst", feet, DUST, 6 if c["few"] else 14, 140.0)
	_shake(c, 7.0 if big else 5.0)


# ------------------------------------------------------------------ the choreographies

static func _combo(c: Dictionary) -> Dictionary:
	var tw: Tween = c["tw"]
	var root: Control = c["root"]
	var dir: Vector2 = c["dir"]
	var tc: Vector2 = c["tc"]
	var hits: int = c["hits"]
	var blink := str(c["rec"].get("motion", "")) == "blink"
	var dest := _dest_near(c)
	_windup(c, 0.07)
	var lead := 0.07
	if blink:
		tw.tween_property(root, "modulate:a", 0.0, 0.05)
		tw.tween_callback(func():
			_add(c, {"kind": "puff", "at": c["bs"].call("_sp_center", c["att"]), "dur": 0.3, "col": c["c1"], "r": 18.0})
			root.position = dest
			root.scale = Vector2.ONE * _depth(c))
		tw.tween_property(root, "modulate:a", 1.0, 0.05)
		lead += 0.1
	else:
		_run_to(c, dest, 0.15)
		lead += 0.15
	_swing(c)
	# the quick blows: each one hops the attacker to another side when it blinks
	var gap := float(c["tgt"]["size"]) * 0.36
	for h in hits - 1:
		var spot := dest
		if blink:
			var a := float(h) * 2.1 + 0.6
			spot = dest + Vector2(cos(a) * gap * 0.9, -absf(sin(a)) * gap * 0.6) + dir * (gap * 1.4 if h % 2 == 0 else 0.0)
			tw.tween_property(root, "modulate:a", 0.25, 0.02)
			tw.tween_callback(func(): root.position = spot)
			tw.tween_property(root, "modulate:a", 1.0, 0.02)
			lead += 0.04
		tw.tween_property(root, "position", spot + dir * 10.0, 0.04)
		var at := tc + Vector2(randf_range(-18, 18), randf_range(-26, 10))
		tw.tween_callback(func():
			_blow(c, at, false)
			_jolt(c, 5.0)
			_shake(c, 2.5))
		tw.tween_property(root, "position", spot - dir * 4.0, 0.05)
		lead += 0.09
	if blink:
		tw.tween_callback(func(): root.position = dest)
	# the last blow is the one that lands
	tw.tween_property(root, "position", dest + dir * 12.0, 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	lead += 0.05
	tw.tween_callback(func(): _blow(c, tc, true))
	tw.tween_interval(0.18)
	if blink:
		_blink_home(c)
		return {"contact": _real(c, lead), "total": _real(c, lead + 0.18 + 0.2)}
	_home_hop(c, dest + dir * 12.0)
	return {"contact": _real(c, lead), "total": _real(c, lead + 0.18 + 0.2)}


static func _uppercut(c: Dictionary) -> Dictionary:
	var tw: Tween = c["tw"]
	var root: Control = c["root"]
	var dir: Vector2 = c["dir"]
	var tc: Vector2 = c["tc"]
	var troot: Control = c["troot"]
	var thome: Vector2 = c["thome"]
	var dest := _dest_near(c, 0.3)
	_windup(c, 0.07)
	_run_to(c, dest, 0.15)
	# crouch low, then spring up through the foe
	tw.tween_property(root, "position", dest + Vector2(0, 10), 0.06)
	_swing(c)
	var lift := 64.0
	tw.tween_callback(func():
		_spark(c, tc + Vector2(0, 10), true)
		_add(c, {"kind": "rise", "at": tc + Vector2(0, 40), "dur": 0.35, "col": c["c1"], "h": 120.0, "w": 16.0})
		_shake(c, 3.0)
		c["bs"].call("_sfx", "attack")
		var t2: Tween = (c["bs"] as Node).create_tween().set_speed_scale(c["r"])
		t2.tween_property(troot, "position", thome + Vector2(0, -lift), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t2.tween_property(troot, "rotation", 0.25 * (1.0 if c["side"] == 0 else -1.0), 0.0)
		t2.tween_interval(0.08)
		t2.tween_property(troot, "position", thome, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t2.parallel().tween_property(troot, "rotation", 0.0, 0.14))
	tw.tween_property(root, "position", dest + Vector2(0, -40), 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.1)
	var contact := 0.07 + 0.15 + 0.06 + 0.38
	tw.tween_callback(func(): _crater(c, false))
	tw.tween_property(root, "position", dest, 0.1)
	_home_hop(c, dest)
	return {"contact": _real(c, contact), "total": _real(c, 0.07 + 0.15 + 0.06 + 0.14 + 0.1 + 0.1 + 0.2)}


static func _dash_through(c: Dictionary) -> Dictionary:
	var tw: Tween = c["tw"]
	var root: Control = c["root"]
	var dir: Vector2 = c["dir"]
	var tc: Vector2 = c["tc"]
	var ac: Vector2 = c["ac"]
	var home: Vector2 = c["home"]
	var beyond := home + (tc + dir * (float(c["tgt"]["size"]) * 0.55 + 20.0) - ac)
	var depth := _depth(c)
	var col: Color = c["c1"]
	_windup(c, 0.1)
	_swing(c)
	var start := home - dir * 12.0
	tw.tween_callback(func():
		_add(c, {"kind": "lines", "a": ac, "b": tc + dir * 80.0, "dur": 0.4, "col": col, "n": 6}))
	tw.tween_method(func(k: float):
		root.position = start.lerp(beyond, k)
		root.scale = Vector2.ONE.lerp(Vector2.ONE * depth, k)
		_trail(c, col), 0.0, 1.0, 0.12).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	var shape := str(c["shape"])
	tw.tween_callback(func():
		match shape:
			"bolt":
				_add(c, {"kind": "bolt", "from": ac, "to": tc + dir * 90.0, "dur": 0.3, "col": col, "w": 3.0, "seed": randi()})
			"flame":
				_add(c, {"kind": "fire_line", "a": ac, "b": tc + dir * 60.0, "dur": 0.45, "col": col, "c2": c["c2"]})
			"web":
				_add(c, {"kind": "tether", "a": ac + Vector2(0, -60), "b": tc + Vector2(0, -60), "dur": 0.35, "col": Color.WHITE})
			_:
				pass
		c["bs"].call("_sfx", "dodge"))
	# a beat of stillness behind the foe, then the cut opens
	tw.tween_interval(0.14)
	tw.tween_callback(func():
		var slashes: Array = c["bs"].get("_slashes")
		slashes.append({"a": tc - dir * 46.0 + Vector2(0, -12), "b": tc + dir * 46.0 + Vector2(0, 12), "t": 0.0, "dur": 0.4, "col": col})
		if shape in ["blade", "spear", "dark"]:
			slashes.append({"a": tc + Vector2(-20, -36), "b": tc + Vector2(20, 30), "t": -0.05, "dur": 0.4, "col": Color(c["c2"])})
		_spark(c, tc, true)
		_add(c, {"kind": "flashline", "a": tc - dir * 70.0, "b": tc + dir * 70.0, "dur": 0.25, "col": Color.WHITE})
		_shake(c, 4.0))
	tw.tween_interval(0.14)
	_blink_home(c)
	return {"contact": _real(c, 0.1 + 0.12 + 0.14), "total": _real(c, 0.1 + 0.12 + 0.14 + 0.14 + 0.2)}


static func _ground_wave(c: Dictionary) -> Dictionary:
	var tw: Tween = c["tw"]
	var root: Control = c["root"]
	var home: Vector2 = c["home"]
	var bs: Object = c["bs"]
	var a_feet: Vector2 = bs.call("_feet", c["att"])
	var t_feet: Vector2 = bs.call("_feet", c["tgt"])
	# hop and stamp
	tw.tween_property(root, "position", home + Vector2(0, -26), 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_swing(c)
	tw.tween_property(root, "position", home, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var travel := 0.32
	tw.tween_callback(func():
		_shake(c, 4.0)
		(bs.get("_rings") as Array).append({"at": a_feet, "t": 0.0, "dur": 0.35, "col": DUST, "r0": 8.0, "r1": 60.0, "w": 3.0, "squash": 0.3})
		var n := 4 if c["few"] else 7
		for i in n:
			var k := float(i + 1) / float(n + 1)
			_add(c, {"kind": "pillar", "at": a_feet.lerp(t_feet, k), "dur": 0.45, "delay": travel * k / float(c["r"]),
				"col": c["c1"], "c2": c["c2"], "h": 34.0 + 26.0 * k, "w": 24.0, "shape": c["shape"]})
		_add(c, {"kind": "crack", "a": a_feet, "b": t_feet, "dur": 0.8, "grow": travel / float(c["r"]), "col": Color(0.15, 0.1, 0.08)}))
	tw.tween_interval(travel)
	tw.tween_callback(func():
		_add(c, {"kind": "pillar", "at": t_feet, "dur": 0.55, "delay": 0.0, "col": c["c1"], "c2": c["c2"],
			"h": 110.0, "w": 34.0, "shape": c["shape"]})
		_crater(c, true))
	tw.tween_interval(0.2)
	return {"contact": _real(c, 0.17 + travel), "total": _real(c, 0.17 + travel + 0.2)}


static func _volley(c: Dictionary) -> Dictionary:
	var tw: Tween = c["tw"]
	var root: Control = c["root"]
	var home: Vector2 = c["home"]
	var dir: Vector2 = c["dir"]
	var ac: Vector2 = c["ac"]
	var tc: Vector2 = c["tc"]
	var hits: int = c["hits"]
	var shape := str(c["shape"]) if str(c["shape"]) != "" else "orb"
	var origin := ac + dir * float(c["att"]["size"]) * 0.28 + Vector2(0, -float(c["att"]["size"]) * 0.08)
	tw.tween_property(root, "position", home - dir * 10.0, 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_swing(c)
	tw.tween_callback(func():
		_add(c, {"kind": "glow", "at": origin, "dur": 0.16, "col": c["c1"], "r": 14.0}))
	tw.tween_interval(0.12)
	var travel := clampf(ac.distance_to(tc) / 700.0, 0.2, 0.38)
	if shape in ["bullet", "bolt"]:
		travel *= 0.55
	var gap := 0.07 if hits > 3 else 0.1
	var spread := 0.0 if hits == 1 else 1.0
	var big := hits == 1
	var bs: Object = c["bs"]
	for i in hits:
		var lane := (float(i) / float(maxi(hits - 1, 1)) - 0.5) * 2.0 * spread
		var arc := -40.0 * lane if shape in ["disc", "orb", "rock", "star", "spear"] else -14.0 * lane
		if shape in ["orb", "rock", "star"] and hits > 1:
			arc -= 26.0   # lobbed things go up first
		var aim := tc + Vector2(randf_range(-10, 10), randf_range(-14, 8)) * (1.0 if hits > 1 else 0.0)
		tw.tween_callback(func():
			_add(c, {"kind": "proj", "from": origin, "to": aim, "dur": travel / float(c["r"]), "col": c["c1"], "c2": c["c2"],
				"shape": shape, "arc": arc, "big": big, "spin": randf() * TAU})
			bs.call("_sfx", "attack" if i == 0 else "dodge"))
		# a small spark where each one lands (the last one is the contact)
		var land_after := travel
		tw.tween_callback(func():
			var t2: Tween = (bs as Node).create_tween().set_speed_scale(c["r"])
			t2.tween_interval(land_after)
			t2.tween_callback(func():
				_spark(c, aim, big or i == hits - 1)
				if i < hits - 1:
					_jolt(c, 4.0)))
		if i < hits - 1:
			tw.tween_interval(gap)
	# recoil, then settle
	tw.tween_property(root, "position", home - dir * 16.0, 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(root, "position", home, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	var fire_end := 0.2 + gap * float(hits - 1)
	var contact := fire_end + travel
	return {"contact": _real(c, contact), "total": _real(c, maxf(contact + 0.12, fire_end + 0.23))}


static func _eruption(c: Dictionary) -> Dictionary:
	var tw: Tween = c["tw"]
	var root: Control = c["root"]
	var home: Vector2 = c["home"]
	var bs: Object = c["bs"]
	var t_feet: Vector2 = bs.call("_feet", c["tgt"])
	_swing(c)
	tw.tween_property(root, "position", home + Vector2(0, -10), 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		_add(c, {"kind": "glow", "at": c["ac"], "dur": 0.35, "col": c["c1"], "r": 30.0})
		_add(c, {"kind": "marker", "at": t_feet, "dur": 0.4 / float(c["r"]), "col": c["c1"], "r": 46.0, "shape": c["shape"]}))
	tw.tween_interval(0.34)
	tw.tween_callback(func():
		_add(c, {"kind": "pillar", "at": t_feet, "dur": 0.6, "delay": 0.0, "col": c["c1"], "c2": c["c2"], "h": 150.0, "w": 52.0, "shape": c["shape"]})
		var n := 2 if c["few"] else 4
		for i in n:
			var off := Vector2(randf_range(-40, 40), 0)
			_add(c, {"kind": "pillar", "at": t_feet + off, "dur": 0.45, "delay": 0.04 * i, "col": c["c1"], "c2": c["c2"], "h": 60.0, "w": 18.0, "shape": c["shape"]})
		_crater(c, true)
		bs.call("_sfx", "attack"))
	tw.tween_property(root, "position", home, 0.18)
	return {"contact": _real(c, 0.44 + 0.03), "total": _real(c, 0.44 + 0.18 + 0.1)}


static func _bolt(c: Dictionary) -> Dictionary:
	var tw: Tween = c["tw"]
	var root: Control = c["root"]
	var home: Vector2 = c["home"]
	var tc: Vector2 = c["tc"]
	var hits: int = c["hits"]
	var bs: Object = c["bs"]
	_swing(c)
	tw.tween_property(root, "position", home + Vector2(0, -12), 0.1)
	tw.tween_callback(func():
		_add(c, {"kind": "dim", "dur": (0.3 + 0.14 * hits) / float(c["r"]), "a": 0.35})
		_add(c, {"kind": "glow", "at": Vector2(c["ac"]) + Vector2(0, -30), "dur": 0.3, "col": c["c1"], "r": 22.0}))
	tw.tween_interval(0.16)
	for i in hits:
		var at := tc + Vector2(randf_range(-16, 16) if i < hits - 1 else 0.0, randf_range(-10, 10))
		tw.tween_callback(func():
			_add(c, {"kind": "bolt", "from": Vector2(at.x + randf_range(-30, 30), -10), "to": at, "dur": 0.32, "col": c["c1"], "w": 6.0 if i == hits - 1 else 4.0, "seed": randi()})
			_spark(c, at, i == hits - 1)
			bs.set("_flash", maxf(float(bs.get("_flash")), 0.3))
			_shake(c, 3.0 + i)
			bs.call("_sfx", "stun" if i == hits - 1 else "attack"))
		if i < hits - 1:
			tw.tween_interval(0.14)
	tw.tween_property(root, "position", home, 0.2)
	var contact := 0.26 + 0.14 * float(hits - 1)
	return {"contact": _real(c, contact), "total": _real(c, contact + 0.22)}


static func _vortex(c: Dictionary) -> Dictionary:
	var tw: Tween = c["tw"]
	var root: Control = c["root"]
	var home: Vector2 = c["home"]
	var dir: Vector2 = c["dir"]
	var ac: Vector2 = c["ac"]
	var tc: Vector2 = c["tc"]
	var troot: Control = c["troot"]
	var bs: Object = c["bs"]
	tw.tween_property(root, "position", home - dir * 8.0, 0.08)
	_swing(c)
	var travel := 0.18
	tw.tween_callback(func():
		_add(c, {"kind": "proj", "from": ac + dir * 20.0, "to": tc, "dur": travel / float(c["r"]), "col": c["c1"], "c2": c["c2"],
			"shape": "orb", "arc": 0.0, "big": false, "spin": 0.0}))
	tw.tween_interval(travel)
	var spin := 0.5
	tw.tween_callback(func():
		_add(c, {"kind": "vortex", "at": tc, "dur": (spin + 0.15) / float(c["r"]), "col": c["c1"], "c2": c["c2"], "r": 90.0, "shape": c["shape"]})
		bs.call("_sfx", "charge")
		var t2: Tween = (bs as Node).create_tween().set_speed_scale(c["r"])
		var thome: Vector2 = c["thome"]
		t2.tween_method(func(k: float):
			troot.position = thome + Vector2(sin(k * TAU * 3.0) * 6.0, -sin(k * PI) * 18.0), 0.0, 1.0, spin))
	tw.tween_property(root, "position", home, 0.2)
	tw.tween_interval(spin - 0.2)
	tw.tween_callback(func():
		troot.position = c["thome"]
		_spark(c, tc, true)
		(bs.get("_rings") as Array).append({"at": tc, "t": 0.0, "dur": 0.35, "col": c["c1"], "r0": 10.0, "r1": 80.0, "w": 5.0})
		_shake(c, 4.0))
	return {"contact": _real(c, 0.08 + travel + spin), "total": _real(c, 0.08 + travel + spin + 0.12)}


static func _grab_slam(c: Dictionary) -> Dictionary:
	var tw: Tween = c["tw"]
	var root: Control = c["root"]
	var home: Vector2 = c["home"]
	var dir: Vector2 = c["dir"]
	var ac: Vector2 = c["ac"]
	var tc: Vector2 = c["tc"]
	var troot: Control = c["troot"]
	var thome: Vector2 = c["thome"]
	var bs: Object = c["bs"]
	var tether := str(c["shape"]) in ["rope", "chain", "web", "bolt"]
	var lift_t := 0.2
	var drop_t := 0.12
	if tether:
		# a line shoots out, hooks the foe, and the attacker hauls it up and over
		tw.tween_property(root, "position", home - dir * 10.0, 0.08)
		_swing(c)
		tw.tween_callback(func():
			_add(c, {"kind": "tether", "a": ac + dir * 18.0, "b": tc, "dur": (0.16 + lift_t + drop_t + 0.1) / float(c["r"]),
				"col": c["c1"], "shape": c["shape"], "grow": 0.12 / float(c["r"]), "follow": troot, "fhome": thome, "fc": tc}))
		tw.tween_interval(0.16)
		tw.tween_callback(func():
			_spark(c, tc, false)
			bs.call("_sfx", "attack"))
		var start := 0.08 + 0.16
		_lift_and_slam(c, start, lift_t, drop_t)
		tw.tween_property(root, "position", home - dir * 22.0 + Vector2(0, 4), lift_t)
		tw.tween_interval(drop_t)
		tw.tween_property(root, "position", home, 0.18)
		return {"contact": _real(c, start + lift_t + drop_t), "total": _real(c, start + lift_t + drop_t + 0.2)}
	var dest := _dest_near(c, 0.26)
	_windup(c, 0.07)
	_run_to(c, dest, 0.14)
	_swing(c)
	tw.tween_callback(func():
		_spark(c, tc + Vector2(0, -8), false)
		bs.call("_sfx", "attack"))
	var start2 := 0.07 + 0.14
	_lift_and_slam(c, start2, lift_t, drop_t)
	tw.tween_property(root, "position", dest + Vector2(0, -30), lift_t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(root, "position", dest + Vector2(0, 4), drop_t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_interval(0.12)
	_home_hop(c, dest + Vector2(0, 4))
	return {"contact": _real(c, start2 + lift_t + drop_t), "total": _real(c, start2 + lift_t + drop_t + 0.12 + 0.2)}


## The foe goes up, tips over, and comes down hard on its spot. Lands exactly at start + lift + drop.
static func _lift_and_slam(c: Dictionary, start: float, lift_t: float, drop_t: float) -> void:
	var troot: Control = c["troot"]
	var thome: Vector2 = c["thome"]
	var bs: Object = c["bs"]
	var t2: Tween = (bs as Node).create_tween().set_speed_scale(c["r"])
	var flip := 0.9 * (1.0 if int(c["side"]) == 0 else -1.0)
	var aroot: Control = c["root"]
	t2.tween_interval(start)
	t2.tween_callback(func():
		# lifted foes are drawn over the one lifting them
		if troot.get_parent() == aroot.get_parent() and troot.get_index() < aroot.get_index():
			troot.get_parent().move_child(troot, aroot.get_index()))
	t2.tween_property(troot, "position", thome + Vector2(-Vector2(c["dir"]).x * 40.0, -110.0), lift_t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t2.parallel().tween_property(troot, "rotation", flip, lift_t)
	t2.tween_property(troot, "position", thome, drop_t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t2.parallel().tween_property(troot, "rotation", 0.0, drop_t)
	t2.tween_callback(func():
		troot.rotation = 0.0
		_crater(c, true)
		bs.call("_sfx", "attack"))


static func _beam_sweep(c: Dictionary) -> Dictionary:
	var tw: Tween = c["tw"]
	var root: Control = c["root"]
	var home: Vector2 = c["home"]
	var dir: Vector2 = c["dir"]
	var ac: Vector2 = c["ac"]
	var tc: Vector2 = c["tc"]
	var bs: Object = c["bs"]
	var origin := ac + dir * float(c["att"]["size"]) * 0.3 + Vector2(0, -8)
	tw.tween_property(root, "position", home - dir * 10.0, 0.08)
	_swing(c)
	tw.tween_callback(func():
		_add(c, {"kind": "glow", "at": origin, "dur": 0.2, "col": c["c1"], "r": 16.0}))
	tw.tween_interval(0.14)
	var sweep := 0.36
	tw.tween_callback(func():
		_add(c, {"kind": "sweep", "from": origin, "to": tc, "dur": sweep / float(c["r"]), "col": c["c1"], "c2": c["c2"], "h": 90.0})
		bs.call("_sfx", "charge"))
	tw.tween_property(root, "position", home - dir * 18.0, 0.06)
	tw.tween_interval(sweep * 0.5 - 0.06)
	tw.tween_callback(func():
		_spark(c, tc, true)
		bs.set("_flash", maxf(float(bs.get("_flash")), 0.22))
		_shake(c, 3.0))
	tw.tween_interval(sweep * 0.5)
	tw.tween_property(root, "position", home, 0.16)
	return {"contact": _real(c, 0.22 + sweep * 0.5), "total": _real(c, 0.22 + sweep + 0.16)}


static func _rain(c: Dictionary) -> Dictionary:
	var tw: Tween = c["tw"]
	var root: Control = c["root"]
	var home: Vector2 = c["home"]
	var tc: Vector2 = c["tc"]
	var hits: int = c["hits"]
	var bs: Object = c["bs"]
	var shape := str(c["shape"]) if str(c["shape"]) != "" else "orb"
	if c["few"]:
		hits = maxi(3, hits / 2)
	# up into the air
	tw.tween_property(root, "position", home + Vector2(0, -46), 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_swing(c)
	var gap := 0.045
	var fall := 0.22
	for i in hits:
		var at := tc + Vector2(randf_range(-44, 44), randf_range(-20, 24))
		if i == hits - 1:
			at = tc
		tw.tween_callback(func():
			var from := Vector2(at.x + randf_range(-60, -20) * (1.0 if int(c["side"]) == 0 else -1.0), -20.0)
			_add(c, {"kind": "proj", "from": from, "to": at, "dur": fall / float(c["r"]), "col": c["c1"], "c2": c["c2"],
				"shape": shape, "arc": 0.0, "big": false, "spin": randf() * TAU})
			var t2: Tween = (bs as Node).create_tween().set_speed_scale(c["r"])
			t2.tween_interval(fall)
			t2.tween_callback(func():
				_spark(c, at, i == hits - 1)
				if i % 3 == 0:
					bs.call("_sfx", "attack")))
		tw.tween_interval(gap)
	tw.tween_property(root, "position", home, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var contact := 0.14 + gap * float(hits - 1) + fall
	return {"contact": _real(c, contact), "total": _real(c, maxf(contact + 0.1, 0.14 + gap * hits + 0.16))}


static func _bind(c: Dictionary) -> Dictionary:
	var tw: Tween = c["tw"]
	var root: Control = c["root"]
	var home: Vector2 = c["home"]
	var dir: Vector2 = c["dir"]
	var ac: Vector2 = c["ac"]
	var tc: Vector2 = c["tc"]
	var troot: Control = c["troot"]
	var bs: Object = c["bs"]
	var tsize := float(c["tgt"]["size"])
	tw.tween_property(root, "position", home - dir * 8.0, 0.08)
	_swing(c)
	var shape := str(c["shape"])
	tw.tween_callback(func():
		if shape in ["rope", "chain", "web"]:
			_add(c, {"kind": "tether", "a": ac + dir * 18.0, "b": tc, "dur": 0.5 / float(c["r"]), "col": c["c1"], "shape": shape, "grow": 0.12 / float(c["r"])})
		else:
			_add(c, {"kind": "marker", "at": bs.call("_feet", c["tgt"]), "dur": 0.55 / float(c["r"]), "col": c["c1"], "r": tsize * 0.5, "shape": shape}))
	tw.tween_interval(0.12)
	var squeeze := 0.42
	tw.tween_callback(func():
		_add(c, {"kind": "bind", "at": tc, "dur": (squeeze + 0.12) / float(c["r"]), "col": c["c1"], "c2": c["c2"], "r0": tsize * 0.75, "r1": tsize * 0.32, "shape": shape})
		bs.call("_sfx", "guard")
		var t2: Tween = (bs as Node).create_tween().set_speed_scale(c["r"])
		t2.tween_interval(squeeze * 0.6)
		t2.tween_property(troot, "scale", Vector2(0.92, 1.04), squeeze * 0.4)
		t2.tween_property(troot, "scale", Vector2.ONE, 0.08))
	tw.tween_property(root, "position", home, 0.2)
	tw.tween_interval(squeeze - 0.2)
	tw.tween_callback(func():
		_spark(c, tc, true)
		(bs.get("_rings") as Array).append({"at": tc, "t": 0.0, "dur": 0.32, "col": c["c1"], "r0": tsize * 0.3, "r1": tsize * 0.9, "w": 4.0}))
	return {"contact": _real(c, 0.2 + squeeze), "total": _real(c, 0.2 + squeeze + 0.12)}


static func _spin_dash(c: Dictionary) -> Dictionary:
	var tw: Tween = c["tw"]
	var root: Control = c["root"]
	var home: Vector2 = c["home"]
	var dir: Vector2 = c["dir"]
	var tc: Vector2 = c["tc"]
	var ac: Vector2 = c["ac"]
	var hits: int = c["hits"]
	var col: Color = c["c1"]
	var spin_dir := 1.0 if int(c["side"]) == 0 else -1.0
	var near := home + (tc - dir * 30.0 - ac)
	var far := home + (tc + dir * 40.0 - ac)
	var depth := _depth(c)
	_windup(c, 0.08)
	var start := home - dir * 12.0
	var lead := 0.08
	var legs: Array = [[start, near]]
	for h in hits:
		legs.append([near, far] if h % 2 == 0 else [far, near])
	for li in legs.size():
		var a: Vector2 = legs[li][0]
		var b: Vector2 = legs[li][1]
		var d := 0.16 if li == 0 else 0.11
		tw.tween_method(func(k: float):
			root.position = a.lerp(b, k) + Vector2(0, -sin(k * PI) * 10.0)
			root.scale = Vector2.ONE * (depth if li > 0 else lerpf(1.0, depth, k))
			root.rotation = k * TAU * spin_dir
			_trail(c, col), 0.0, 1.0, d)
		lead += d
		if li > 0:
			var last := li == legs.size() - 1
			tw.tween_callback(func():
				_add(c, {"kind": "arc", "at": tc, "dur": 0.3, "col": col, "r": 34.0, "a0": randf() * TAU})
				_blow(c, tc + Vector2(randf_range(-10, 10), randf_range(-18, 8)), last)
				if not last:
					_jolt(c, 5.0)
				_shake(c, 2.5))
	tw.tween_callback(func(): root.rotation = 0.0)
	tw.tween_interval(0.1)
	var end: Vector2 = legs[legs.size() - 1][1]
	_home_hop(c, end)
	return {"contact": _real(c, lead), "total": _real(c, lead + 0.1 + 0.2)}


static func _dive(c: Dictionary) -> Dictionary:
	var tw: Tween = c["tw"]
	var root: Control = c["root"]
	var home: Vector2 = c["home"]
	var dir: Vector2 = c["dir"]
	var tc: Vector2 = c["tc"]
	var ac: Vector2 = c["ac"]
	var bs: Object = c["bs"]
	var above := home + (tc - ac) + Vector2(-dir.x * 10.0, -230.0)
	var land := home + (tc - ac) + Vector2(-dir.x * 18.0, -8.0)
	var depth := _depth(c)
	# crouch, then leap out of the top of the screen
	tw.tween_property(root, "position", home + Vector2(0, 8), 0.07)
	tw.tween_callback(func():
		bs.call("_burst", bs.call("_feet", c["att"]), DUST, 6, 100.0)
		_add(c, {"kind": "rise", "at": Vector2(c["ac"]) + Vector2(0, 30), "dur": 0.3, "col": c["c1"], "h": 140.0, "w": 10.0}))
	tw.tween_property(root, "position", home + Vector2(0, -260), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		_add(c, {"kind": "shadow", "at": bs.call("_feet", c["tgt"]), "dur": 0.3 / float(c["r"]), "col": c["c1"], "r": 40.0})
		root.position = above
		root.scale = Vector2.ONE * depth)
	tw.tween_interval(0.2)
	_swing(c)
	tw.tween_property(root, "position", land, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		_spark(c, tc + Vector2(0, -20), true)
		_crater(c, true)
		bs.set("_flash", maxf(float(bs.get("_flash")), 0.2))
		_add(c, {"kind": "pillar", "at": bs.call("_feet", c["tgt"]), "dur": 0.4, "delay": 0.0, "col": c["c1"], "c2": c["c2"], "h": 50.0, "w": 70.0, "shape": "wave"}))
	tw.tween_interval(0.16)
	_home_hop(c, land, 0.24)
	return {"contact": _real(c, 0.07 + 0.16 + 0.2 + 0.1), "total": _real(c, 0.07 + 0.16 + 0.2 + 0.1 + 0.16 + 0.24)}


static func _burst_palm(c: Dictionary) -> Dictionary:
	var tw: Tween = c["tw"]
	var dir: Vector2 = c["dir"]
	var tc: Vector2 = c["tc"]
	var bs: Object = c["bs"]
	var dest := _dest_near(c, 0.42)
	_windup(c, 0.08)
	_run_to(c, dest, 0.13)
	var palm := tc - dir * float(c["tgt"]["size"]) * 0.25
	tw.tween_callback(func():
		_add(c, {"kind": "glow", "at": palm, "dur": 0.14, "col": c["c1"], "r": 20.0}))
	tw.tween_interval(0.12)
	_swing(c)
	var root: Control = c["root"]
	tw.tween_property(root, "position", dest + dir * 10.0, 0.05)
	tw.tween_callback(func():
		_add(c, {"kind": "bloom", "at": tc, "dur": 0.5, "col": c["c1"], "c2": c["c2"], "r": 70.0, "shape": c["shape"]})
		_spark(c, tc, true)
		bs.set("_flash", maxf(float(bs.get("_flash")), 0.3))
		_shake(c, 5.0)
		bs.call("_sfx", "attack"))
	tw.tween_interval(0.16)
	_home_hop(c, dest + dir * 10.0)
	return {"contact": _real(c, 0.08 + 0.13 + 0.12 + 0.05), "total": _real(c, 0.08 + 0.13 + 0.12 + 0.05 + 0.16 + 0.2)}


# ------------------------------------------------------------------ drawing

## How long an effect lives (seconds).
static func life(fx: Dictionary) -> float:
	return float(fx.get("delay", 0.0)) + float(fx["dur"]) + (0.12 if str(fx["kind"]) == "proj" else 0.0)


static func draw_fx(ci: CanvasItem, fx: Dictionary) -> void:
	var t := float(fx["t"]) - float(fx.get("delay", 0.0))
	if t < 0.0:
		return
	var dur := maxf(float(fx["dur"]), 0.001)
	var k := clampf(t / dur, 0.0, 1.0)
	var fade := 1.0 - k
	var col: Color = fx.get("col", Color.WHITE)
	match str(fx["kind"]):
		"star":
			var at: Vector2 = fx["at"]
			var r := float(fx["r"]) * (0.6 + 0.6 * sqrt(k))
			_star(ci, at, r, r * 0.28, 4, float(fx["rot"]), Color(col, fade))
			_star(ci, at, r * 0.6, r * 0.2, 4, float(fx["rot"]) + PI / 4.0, Color(Color(fx["c2"]), fade))
			ci.draw_circle(at, r * 0.25, Color(1, 1, 1, fade))
		"ghost":
			var at2: Vector2 = fx["at"]
			var s := float(fx["size"])
			ci.draw_circle(at2, s * 0.5, Color(col, 0.16 * fade))
			ci.draw_rect(Rect2(at2 - Vector2(s * 0.22, s * 0.55), Vector2(s * 0.44, s * 1.1)), Color(col, 0.12 * fade))
		"puff":
			var at3: Vector2 = fx["at"]
			for i in 5:
				var a := TAU * float(i) / 5.0
				ci.draw_circle(at3 + Vector2.from_angle(a) * float(fx["r"]) * k, float(fx["r"]) * (0.5 + 0.4 * k), Color(col, 0.5 * fade))
		"arc":
			var at4: Vector2 = fx["at"]
			var a0 := float(fx["a0"])
			ci.draw_arc(at4, float(fx["r"]) * (0.7 + 0.5 * k), a0 - 1.4 + k, a0 + 0.6 + k * 1.6, 16, Color(col, 0.8 * fade), 5.0 * fade + 1.0)
			ci.draw_arc(at4, float(fx["r"]) * (0.7 + 0.5 * k), a0 - 1.4 + k, a0 + 0.6 + k * 1.6, 16, Color(1, 1, 1, 0.8 * fade), 1.5)
		"bolt":
			_draw_bolt(ci, fx["from"], fx["to"], int(fx["seed"]) + int(t * 30.0), Color(col, fade), float(fx["w"]))
		"rise":
			var at5: Vector2 = fx["at"]
			var h := float(fx["h"]) * minf(1.0, k * 3.0)
			var w := float(fx["w"]) * fade
			ci.draw_rect(Rect2(at5.x - w * 0.5, at5.y - h, w, h), Color(col, 0.45 * fade))
			ci.draw_rect(Rect2(at5.x - w * 0.18, at5.y - h, w * 0.36, h), Color(1, 1, 1, 0.7 * fade))
		"lines":
			var a6: Vector2 = fx["a"]
			var b6: Vector2 = fx["b"]
			var d6 := (b6 - a6).normalized()
			var side6 := Vector2(-d6.y, d6.x)
			for i in int(fx["n"]):
				var o := side6 * (float(i) - float(fx["n"]) * 0.5) * 9.0 + side6 * sin(float(i) * 7.0) * 4.0
				var head := a6.lerp(b6, minf(1.0, k * 2.5)) + o
				var tail := a6.lerp(b6, maxf(0.0, k * 2.5 - 0.6)) + o
				ci.draw_line(tail, head, Color(col, 0.6 * fade), 2.0)
		"flashline":
			ci.draw_line(fx["a"], fx["b"], Color(col, fade), 6.0 * fade + 1.0)
		"fire_line":
			var a7: Vector2 = fx["a"]
			var b7: Vector2 = fx["b"]
			for i in 10:
				var q := float(i) / 9.0
				var p := a7.lerp(b7, q) + Vector2(0, sin(q * 20.0 + t * 30.0) * 4.0)
				var rr := (6.0 + 6.0 * sin(q * PI)) * fade
				ci.draw_circle(p, rr * 1.6, Color(col, 0.35 * fade))
				ci.draw_circle(p, rr, Color(Color(fx["c2"]), 0.8 * fade))
		"tether":
			var a8: Vector2 = fx["a"]
			var b8: Vector2 = fx["b"]
			var follow: Variant = fx.get("follow")
			if follow is Control and is_instance_valid(follow):
				b8 = Vector2(fx["fc"]) + ((follow as Control).position - Vector2(fx["fhome"]))
			var g := clampf(t / maxf(float(fx.get("grow", 0.0)), 0.001), 0.0, 1.0)
			var head8 := a8.lerp(b8, g)
			var fade8 := clampf((1.0 - k) * 4.0, 0.0, 1.0)
			match str(fx.get("shape", "")):
				"chain":
					var n := int(a8.distance_to(head8) / 9.0)
					for i in n:
						var p := a8.lerp(head8, float(i) / float(maxi(n, 1)))
						ci.draw_arc(p, 3.5, 0.0, TAU, 8, Color(col, fade8), 2.0)
				"bolt":
					_draw_bolt(ci, a8, head8, int(t * 30.0), Color(col, fade8), 3.0)
				_:
					ci.draw_line(a8, head8, Color(col, fade8), 3.0)
					ci.draw_line(a8, head8, Color(1, 1, 1, 0.7 * fade8), 1.0)
			if g >= 1.0:
				ci.draw_circle(head8, 6.0, Color(col, fade8))
		"pillar":
			_draw_pillar(ci, fx, k)
		"crack":
			var g2 := clampf(t / maxf(float(fx["grow"]), 0.001), 0.0, 1.0)
			var a9: Vector2 = fx["a"]
			var b9: Vector2 = fx["b"]
			var prev := a9
			for i in 12:
				var q := float(i + 1) / 12.0
				if q > g2:
					break
				var p := a9.lerp(b9, q) + Vector2(0, sin(q * 37.0) * 3.0)
				ci.draw_line(prev, p, Color(col, 0.8 * fade), 3.0)
				prev = p
		"proj":
			_draw_proj(ci, fx, t)
		"glow":
			var at10: Vector2 = fx["at"]
			var r10 := float(fx["r"]) * (0.4 + 0.8 * k)
			ci.draw_circle(at10, r10 * 1.8, Color(col, 0.18 * (1.0 - k * 0.5)))
			ci.draw_circle(at10, r10, Color(col, 0.55))
			ci.draw_circle(at10, r10 * 0.45, Color(1, 1, 1, 0.9))
		"marker":
			var at11: Vector2 = fx["at"]
			var r11 := float(fx["r"]) * (0.5 + 0.5 * minf(1.0, k * 2.0))
			_ellipse(ci, at11, r11, 0.3, Color(col, 0.9 * (0.5 + 0.5 * sin(t * 30.0))), 3.0)
			_ellipse(ci, at11, r11 * 0.7, 0.3, Color(col, 0.5), 2.0)
			if str(fx.get("shape", "")) == "glyph":
				for i in 6:
					var a := float(i) * TAU / 6.0 + t * 3.0
					var p := at11 + Vector2(cos(a) * r11 * 0.85, sin(a) * r11 * 0.85 * 0.3)
					ci.draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color(1, 1, 1, 0.9))
		"dim":
			var a12 := float(fx["a"]) * sin(k * PI)
			ci.draw_rect(Rect2(Vector2(-20, -20), Vector2(680, 400)), Color(0.02, 0.02, 0.08, a12))
		"vortex":
			var at13: Vector2 = fx["at"]
			var grow := sin(minf(k, 0.85) / 0.85 * PI * 0.5)
			var r13 := float(fx["r"]) * grow
			var fade13 := 1.0 - maxf(0.0, k - 0.85) / 0.15
			# a funnel: wide at the top, tight at the bottom, turning fast
			ci.draw_circle(at13, r13 * 0.55, Color(col, 0.14 * fade13))
			for arm in 6:
				var pts := PackedVector2Array()
				for i in 16:
					var q := float(i) / 15.0
					var a := float(arm) * TAU / 6.0 + q * 5.0 + t * 16.0
					var rr := r13 * (0.25 + 0.85 * q)
					pts.append(at13 + Vector2(cos(a) * rr, sin(a) * rr * 0.32) + Vector2(0, 40.0 - q * 110.0) * grow)
				ci.draw_polyline(pts, Color(col, 0.35 * fade13), 7.0)
				ci.draw_polyline(pts, Color(col if arm % 2 == 0 else Color(fx["c2"]), 0.9 * fade13), 3.0)
			if str(fx.get("shape", "")) == "bolt" and int(t * 12.0) % 2 == 0:
				var a2 := t * 9.0
				_draw_bolt(ci, at13 + Vector2(cos(a2), sin(a2) * 0.3) * r13, at13 + Vector2(-cos(a2), -0.6) * r13 * 0.6, int(t * 40.0), Color(col, fade13), 2.0)
		"bind":
			_draw_bind(ci, fx, k, t)
		"sweep":
			var from14: Vector2 = fx["from"]
			var to14: Vector2 = fx["to"]
			var h14 := float(fx["h"])
			var end14 := to14 + Vector2(0, lerpf(-h14 * 0.5, h14 * 0.5, k))
			var w14 := 10.0 * (0.8 + 0.2 * sin(t * 60.0))
			var fade14 := 1.0 if k < 0.85 else (1.0 - k) / 0.15
			ci.draw_line(from14, end14, Color(col, 0.35 * fade14), w14 * 2.2)
			ci.draw_line(from14, end14, Color(col, 0.9 * fade14), w14)
			ci.draw_line(from14, end14, Color(Color(fx["c2"]), fade14), w14 * 0.35)
			ci.draw_circle(end14, w14, Color(1, 1, 1, fade14))
		"shadow":
			var at15: Vector2 = fx["at"]
			_ellipse_fill(ci, at15, float(fx["r"]) * (0.3 + 0.9 * k), 0.28, Color(0, 0, 0, 0.35 * minf(1.0, k * 2.0)))
			_ellipse(ci, at15, float(fx["r"]) * (1.4 - 0.6 * k), 0.28, Color(col, 0.6), 2.0)
		"bloom":
			var at16: Vector2 = fx["at"]
			var r16 := float(fx["r"])
			var e := 1.0 - pow(1.0 - k, 3.0)
			ci.draw_circle(at16, r16 * e, Color(col, 0.35 * fade))
			ci.draw_circle(at16, r16 * 0.55 * e, Color(Color(fx["c2"]), 0.6 * fade))
			for i in 10:
				var a := float(i) * TAU / 10.0 + 0.3
				ci.draw_line(at16 + Vector2.from_angle(a) * r16 * 0.3 * e, at16 + Vector2.from_angle(a) * r16 * 1.3 * e, Color(col, fade), 3.0)
			if str(fx.get("shape", "")) == "dark":
				_star(ci, at16, r16 * 1.1 * e, r16 * 0.12, 6, 0.2, Color(0.05, 0, 0.05, 0.8 * fade))
				_star(ci, at16, r16 * 0.9 * e, r16 * 0.08, 6, 0.2, Color(col, fade))


static func _star(ci: CanvasItem, at: Vector2, r_out: float, r_in: float, points: int, rot: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in points * 2:
		var a := rot + float(i) * PI / float(points)
		pts.append(at + Vector2.from_angle(a) * (r_out if i % 2 == 0 else r_in))
	if r_out > 1.0:
		ci.draw_colored_polygon(pts, col)


static func _ellipse(ci: CanvasItem, at: Vector2, rad: float, squash: float, col: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for i in 25:
		var a := TAU * float(i) / 24.0
		pts.append(at + Vector2(cos(a) * rad, sin(a) * rad * squash))
	ci.draw_polyline(pts, col, w)


static func _ellipse_fill(ci: CanvasItem, at: Vector2, rad: float, squash: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * float(i) / 24.0
		pts.append(at + Vector2(cos(a) * rad, sin(a) * rad * squash))
	if rad > 0.5:
		ci.draw_colored_polygon(pts, col)


static func _draw_bolt(ci: CanvasItem, from: Vector2, to: Vector2, seed: int, col: Color, w: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var pts := PackedVector2Array()
	var d := to - from
	var side := Vector2(-d.y, d.x).normalized()
	pts.append(from)
	for i in range(1, 8):
		var q := float(i) / 8.0
		pts.append(from + d * q + side * rng.randf_range(-14.0, 14.0))
	pts.append(to)
	ci.draw_polyline(pts, Color(col, col.a * 0.4), w * 3.0)
	ci.draw_polyline(pts, col, w)
	ci.draw_polyline(pts, Color(1, 1, 1, col.a), maxf(1.0, w * 0.35))


static func _draw_pillar(ci: CanvasItem, fx: Dictionary, k: float) -> void:
	var at: Vector2 = fx["at"]
	var col: Color = fx["col"]
	var c2: Color = Color(fx["c2"])
	var up := minf(1.0, k * 4.0)
	var fade := 1.0 if k < 0.6 else (1.0 - k) / 0.4
	if bool(fx.get("soft", false)):
		fade *= 0.45   # a Transform's column of light: the hero stays visible through it
	var h := float(fx["h"]) * up
	var w := float(fx["w"])
	match str(fx.get("shape", "")):
		"rock":
			for i in 3:
				var x := at.x + (float(i) - 1.0) * w * 0.35
				var hh := h * (0.65 + 0.35 * float(i % 2))
				var pts := PackedVector2Array([Vector2(x - w * 0.22, at.y), Vector2(x - w * 0.12, at.y - hh), Vector2(x + w * 0.06, at.y - hh * 1.08), Vector2(x + w * 0.22, at.y)])
				ci.draw_colored_polygon(pts, Color(col.darkened(0.35), fade))
				ci.draw_polyline(pts, Color(c2, fade), 1.5)
		"shard", "blade", "spear":
			for i in 5:
				var x2 := at.x + (float(i) - 2.0) * w * 0.22
				var hh2 := h * (1.0 - absf(float(i) - 2.0) * 0.22)
				var pts2 := PackedVector2Array([Vector2(x2 - w * 0.1, at.y), Vector2(x2, at.y - hh2), Vector2(x2 + w * 0.1, at.y)])
				ci.draw_colored_polygon(pts2, Color(col, 0.85 * fade))
				ci.draw_line(Vector2(x2, at.y), Vector2(x2, at.y - hh2), Color(c2, fade), 1.5)
		"flame":
			for i in 8:
				var q := float(i) / 7.0
				var p := Vector2(at.x + sin(q * 9.0 + k * 20.0) * w * 0.15, at.y - h * q)
				var rr := w * 0.5 * (1.0 - q * 0.7)
				ci.draw_circle(p, rr, Color(col, 0.55 * fade))
				ci.draw_circle(p, rr * 0.5, Color(c2, 0.8 * fade))
		"wave":
			_ellipse(ci, at, w * (0.4 + k), 0.25, Color(col, fade), 4.0)
			_ellipse(ci, at, w * (0.2 + k * 0.8), 0.25, Color(c2, fade), 2.0)
		_:
			ci.draw_rect(Rect2(at.x - w * 0.5, at.y - h, w, h), Color(col, 0.45 * fade))
			ci.draw_rect(Rect2(at.x - w * 0.2, at.y - h, w * 0.4, h), Color(c2, 0.8 * fade))
			ci.draw_circle(Vector2(at.x, at.y - h), w * 0.5, Color(col, 0.4 * fade))


static func _draw_proj(ci: CanvasItem, fx: Dictionary, t: float) -> void:
	var dur := maxf(float(fx["dur"]), 0.001)
	var k := clampf(t / dur, 0.0, 1.0)
	if t > dur:
		return
	var from: Vector2 = fx["from"]
	var to: Vector2 = fx["to"]
	var p := from.lerp(to, k) + Vector2(0, sin(k * PI) * float(fx["arc"]))
	var dir := (to - from).normalized()
	var col: Color = fx["col"]
	var c2: Color = Color(fx["c2"])
	var big := bool(fx.get("big", false))
	var s := 2.2 if big else 1.5
	var spin := float(fx.get("spin", 0.0)) + t * 25.0
	match str(fx["shape"]):
		"disc":
			var pts := PackedVector2Array()
			for i in 16:
				var a := TAU * float(i) / 16.0
				pts.append(p + Vector2(cos(a) * 12.0 * s, sin(a) * 5.0 * s).rotated(sin(spin) * 0.3))
			ci.draw_colored_polygon(pts, Color(col, 0.9))
			ci.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(c2, 1.0), 2.0)
			ci.draw_line(p - dir * 30.0, p, Color(col, 0.3), 6.0)
		"blade", "spear", "arrow":
			var length := (34.0 if str(fx["shape"]) == "spear" else 18.0) * s
			ci.draw_line(p - dir * length * 2.0, p - dir * length, Color(col, 0.3), 3.0)
			ci.draw_line(p - dir * length, p, Color(col, 1.0), 3.0)
			ci.draw_colored_polygon(PackedVector2Array([p + dir * 8.0 * s, p + Vector2(-dir.y, dir.x) * 4.0 * s, p - Vector2(-dir.y, dir.x) * 4.0 * s]), c2)
		"star", "shard":
			_star(ci, p, 10.0 * s, 4.0 * s, 5 if str(fx["shape"]) == "star" else 3, spin, Color(col, 1.0))
			ci.draw_circle(p, 3.0 * s, c2)
			ci.draw_line(p - dir * 26.0, p, Color(col, 0.35), 4.0)
		"rock":
			var pts2 := PackedVector2Array()
			for i in 6:
				var a := spin + TAU * float(i) / 6.0
				pts2.append(p + Vector2.from_angle(a) * (11.0 + 3.0 * float(i % 2)) * s)
			ci.draw_colored_polygon(pts2, Color(col.darkened(0.2), 1.0))
			ci.draw_polyline(pts2 + PackedVector2Array([pts2[0]]), Color(c2, 0.9), 2.0)
		"bullet":
			ci.draw_line(p - dir * 16.0, p, Color(col, 0.8), 3.0)
			ci.draw_circle(p, 2.6, Color(1, 1, 1))
		"bolt":
			_draw_bolt(ci, p - dir * 34.0, p, int(spin * 10.0), Color(col, 1.0), 3.0)
		"flame":
			for j in 4:
				ci.draw_circle(p - dir * float(j) * 7.0, (9.0 - j * 2.0) * s, Color(col if j > 0 else c2, 0.8))
		"petal":
			ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -6).rotated(spin), p + Vector2(4, 0).rotated(spin), p + Vector2(0, 6).rotated(spin), p + Vector2(-4, 0).rotated(spin)]), col)
		_:
			var r := 12.0 * s * (0.85 + 0.15 * sin(t * 40.0))
			for j in 4:
				ci.draw_circle(p - dir * float(j + 1) * r * 0.55, r * (0.8 - j * 0.15), Color(col, 0.35 - j * 0.07))
			ci.draw_circle(p, r * 1.3, Color(col, 0.35))
			ci.draw_circle(p, r, Color(col, 0.95))
			ci.draw_circle(p, r * 0.5, c2)


static func _draw_bind(ci: CanvasItem, fx: Dictionary, k: float, t: float) -> void:
	var at: Vector2 = fx["at"]
	var col: Color = fx["col"]
	var c2: Color = Color(fx["c2"])
	var tight := minf(1.0, k / 0.75)
	var e := 1.0 - pow(1.0 - tight, 2.0)
	var r := lerpf(float(fx["r0"]), float(fx["r1"]), e)
	var fade := 1.0 if k < 0.8 else (1.0 - k) / 0.2
	var shape := str(fx.get("shape", ""))
	for j in 3:
		var y := (float(j) - 1.0) * r * 0.7
		var rot := t * (6.0 if j % 2 == 0 else -6.0)
		var c := at + Vector2(0, y)
		match shape:
			"chain":
				for i in 14:
					var a := rot + TAU * float(i) / 14.0
					ci.draw_arc(c + Vector2(cos(a) * r, sin(a) * r * 0.32), 3.5, 0.0, TAU, 8, Color(col, fade), 2.0)
			"shard":
				for i in 8:
					var a2 := rot * 0.3 + TAU * float(i) / 8.0
					var p := c + Vector2(cos(a2) * r, sin(a2) * r * 0.32)
					_star(ci, p, 9.0, 3.0, 3, a2, Color(col, 0.9 * fade))
			"dark":
				for i in 6:
					var a3 := rot * 0.5 + TAU * float(i) / 6.0
					var p2 := c + Vector2(cos(a3) * r, sin(a3) * r * 0.32)
					ci.draw_line(p2 + Vector2(0, 24), p2, Color(col, 0.8 * fade), 5.0)
					ci.draw_circle(p2, 5.0, Color(col.lightened(0.2), fade))
			_:
				_ellipse(ci, c, r, 0.32, Color(col, 0.9 * fade), 3.0)
				_ellipse(ci, c, r, 0.32, Color(c2, 0.6 * fade), 1.0)
				if shape == "glyph":
					for i in 6:
						var a4 := rot + TAU * float(i) / 6.0
						var p3 := c + Vector2(cos(a4) * r, sin(a4) * r * 0.32)
						ci.draw_rect(Rect2(p3 - Vector2(2, 2), Vector2(4, 4)), Color(c2, fade))


# ------------------------------------------------------------------ Transform auras

## The form's look on screen, drawn every frame while the hero is transformed. layer "back" is drawn
## behind the fighters, "front" over them. at = centre of the fighter, size = its slot size.
static func draw_aura(ci: CanvasItem, aura: Dictionary, at: Vector2, size: float, feet: Vector2, t: float, layer: String, low := false) -> void:
	var kind := str(aura.get("kind", ""))
	var c1 := col(aura, "c1", Color.WHITE)
	var c2 := col(aura, "c2", Color.WHITE)
	var pulse := 0.5 + 0.5 * sin(t * 4.0)
	if layer == "back":
		match kind:
			"ki", "gamma", "flame", "void", "dark":
				# a flame-shaped glow behind the body
				var n := 7 if low else 12
				for i in n:
					var q := float(i) / float(n)
					var x := (q - 0.5) * size * 0.7
					var h := size * (0.55 + 0.25 * sin(t * 9.0 + float(i) * 1.7))
					var base := feet + Vector2(x, 0)
					ci.draw_colored_polygon(PackedVector2Array([base + Vector2(-size * 0.07, 0), base + Vector2(x * 0.15, -h), base + Vector2(size * 0.07, 0)]),
						Color(c1, 0.22 + 0.1 * pulse))
				ci.draw_circle(at, size * 0.42, Color(c1, 0.1 + 0.05 * pulse))
			"stars", "armor", "sparks", "lightning", "jets", "frost", "petals", "glyph":
				ci.draw_circle(at, size * (0.44 + 0.03 * pulse), Color(c1, 0.12))
		match kind:
			"glyph", "void", "stars":
				_ellipse(ci, feet, size * 0.48, 0.24, Color(c1, 0.6 + 0.3 * pulse), 2.0)
				_ellipse(ci, feet, size * 0.36, 0.24, Color(c2, 0.4), 1.0)
				for i in 8:
					var a := t * 1.2 + float(i) * TAU / 8.0
					var p := feet + Vector2(cos(a) * size * 0.42, sin(a) * size * 0.42 * 0.24)
					ci.draw_rect(Rect2(p - Vector2(1.5, 1.5), Vector2(3, 3)), Color(c2, 0.9))
			"gamma", "flame":
				_ellipse(ci, feet, size * (0.42 + 0.04 * pulse), 0.22, Color(c1, 0.5), 3.0)
		return
	# front layer: small moving details over the body
	var count := 3 if low else 6
	match kind:
		"lightning", "sparks":
			for i in count:
				var ph := fposmod(t * 3.0 + float(i) * 0.37, 1.0)
				if ph > 0.35:
					continue
				var a := float(i) * 2.3 + floorf(t * 3.0 + float(i) * 0.37) * 1.7
				var p := at + Vector2(cos(a) * size * 0.32, sin(a) * size * 0.42)
				_draw_bolt(ci, p, p + Vector2.from_angle(a + 1.6) * size * 0.25, i * 13 + int(t * 20.0), Color(c1, 1.0 - ph / 0.35), 1.5)
		"ki", "gamma", "flame", "petals", "frost", "dark", "void":
			for i in count:
				var ph := fposmod(t * 0.9 + float(i) / float(count), 1.0)
				var x := sin(float(i) * 12.9) * size * 0.34
				var p := feet + Vector2(x, -ph * size * 0.95)
				var c := c1 if i % 2 == 0 else c2
				if kind == "petals":
					ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -3), p + Vector2(2.5, 0), p + Vector2(0, 3), p + Vector2(-2.5, 0)]), Color(c, 1.0 - ph))
				else:
					ci.draw_circle(p, 2.2 * (1.0 - ph) + 0.8, Color(c, 1.0 - ph))
		"stars":
			for i in count:
				var a := t * 1.6 + float(i) * TAU / float(count)
				var p := at + Vector2(cos(a) * size * 0.44, sin(a) * size * 0.16 - size * 0.05)
				_star(ci, p, 4.0, 1.6, 5, t * 2.0, Color(c1, 0.6 + 0.4 * sin(a)))
		"armor":
			# a glint that runs down the plates now and then
			var ph := fposmod(t * 0.5, 1.0)
			if ph < 0.3:
				var y := lerpf(-size * 0.45, size * 0.4, ph / 0.3)
				ci.draw_line(at + Vector2(-size * 0.22, y), at + Vector2(size * 0.22, y - 8.0), Color(c2, 0.55 * sin(ph / 0.3 * PI)), 3.0)
		"jets":
			for i in 2:
				var p := feet + Vector2((float(i) - 0.5) * size * 0.18, -size * 0.18)
				var fl := 8.0 + 5.0 * sin(t * 40.0 + float(i))
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-4, 0), p + Vector2(0, fl * 1.6), p + Vector2(4, 0)]), Color(c1, 0.9))
				ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-2, 0), p + Vector2(0, fl), p + Vector2(2, 0)]), Color(c2, 1.0))
		"glyph":
			for i in 3:
				var a := t * 2.0 + float(i) * TAU / 3.0
				var p := at + Vector2(cos(a) * size * 0.4, sin(a) * size * 0.12)
				ci.draw_arc(p, 4.0, 0.0, TAU, 8, Color(c1, 0.8), 1.5)


## The power-up the moment a hero transforms (one-off effects for BattleScreen._mfx).
static func transform_burst(bs: Object, at: Vector2, feet: Vector2, size: float, aura: Dictionary) -> void:
	var c1 := col(aura, "c1", Color.WHITE)
	var c2 := col(aura, "c2", Color.WHITE)
	var mfx: Array = bs.get("_mfx")
	mfx.append({"kind": "bloom", "at": at, "t": 0.0, "dur": 0.6, "col": c1, "c2": c2, "r": size * 0.9, "shape": ""})
	mfx.append({"kind": "pillar", "at": feet, "t": 0.0, "delay": 0.0, "dur": 0.7, "col": c1, "c2": c2, "h": size * 1.6, "w": size * 0.5, "soft": true, "shape": "flame" if str(aura.get("kind", "")) in ["flame", "ki", "gamma"] else ""})
	var rings: Array = bs.get("_rings")
	rings.append({"at": feet, "t": 0.0, "dur": 0.55, "col": c1, "r0": 10.0, "r1": size * 1.1, "w": 4.0, "squash": 0.3})
	rings.append({"at": at, "t": 0.0, "dur": 0.45, "col": c2, "r0": 8.0, "r1": size * 0.8, "w": 3.0})
	if str(aura.get("kind", "")) in ["lightning", "sparks"]:
		for i in 3:
			mfx.append({"kind": "bolt", "from": Vector2(at.x + randf_range(-40, 40), -10.0), "to": at + Vector2(randf_range(-14, 14), 0), "t": 0.0, "delay": 0.08 * i, "dur": 0.25, "col": c1, "w": 4.0, "seed": randi()})
	bs.call("_burst", at, c1, 18, 200.0)


## The charge before the swap: power gathers in toward the hero. Returns nothing; lives `dur` seconds.
static func transform_gather(bs: Object, at: Vector2, size: float, aura: Dictionary, dur: float) -> void:
	var c1 := col(aura, "c1", Color.WHITE)
	var mfx: Array = bs.get("_mfx")
	mfx.append({"kind": "vortex", "at": at, "t": 0.0, "dur": dur, "col": c1, "c2": col(aura, "c2", Color.WHITE), "r": size * 0.8, "shape": ""})
	mfx.append({"kind": "glow", "at": at + Vector2(0, size * 0.3), "t": 0.0, "dur": dur, "col": c1, "r": size * 0.16})
