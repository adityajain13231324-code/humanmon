extends SceneTree
## Roster balance: every hero fights every other hero 1 on 1, many times, and the results show who is too strong
## or close to useless. It also checks each ULTIMATE against the hero's best normal move.
##   "$G" --headless --path . -s res://tests/balance_roster.gd
##   SEEDS=4 LEVELS=20,40 "$G" --headless --path . -s res://tests/balance_roster.gd     (more fights)
##
## How a fight is played (Story rules, the luck on):
##   - Hero A is yours: ULTIMATE as soon as the meter is full, a SPECIAL MOVE (1 use a battle) when it hits
##     harder than anything else, otherwise the move that hurts most (the engine's autopilot).
##   - Hero B is a wild hero at the same level with the real enemy AI.
##   Every pair is played both ways round, so each hero is judged as your fighter and as the one you face.
## A hero's SCORE is the average of its win rate as your fighter and as the wild one (50 = middle of the pack).
## Only heroes you can use in Story and the Arena count (preview-only ones are left out).
##
## It FAILS (a guard rail, not a target) when a hero's score leaves 35-65 or a fight cannot start.
## Everything else is printed for reading. TRANSFORM is judged on its own at the end (TRANSFORM=0 skips it).

const SCORE_BAND := [35.0, 65.0]

var SEEDS := int(OS.get_environment("SEEDS")) if OS.get_environment("SEEDS") != "" else 2
var LEVELS: Array = (OS.get_environment("LEVELS").split(",") as Array) if OS.get_environment("LEVELS") != "" else ["15", "35"]
var ONLY := OS.get_environment("ONLY")   # comma list: just these heroes against everyone (quick checks)

var _db: ContentDB
var _fails: Array[String] = []
var _heroes: Array[String] = []
var _stats := {}          # hero -> {pw, pg, ww, wg, turns, ult, ult_dmg, moves{}}
var _battles := 0
var _transform_first := false
var _transform_deltas: Array = []
var ARTS := OS.get_environment("ARTS") != "0"   # use the SPECIAL MOVES (ARTS=0 plays without them)
var _draws := 0


func _initialize() -> void:
	_db = ContentDB.load_default()
	if not _db.is_valid():
		printerr("content errors: ", _db.errors)
		quit(1)
		return
	for id in _db.characters:
		var c: CharacterDef = _db.characters[id]
		if c.kind == "humanmon" and not c.preview_only:
			_heroes.append(str(id))
	_heroes.sort()
	var only: Array = [] if ONLY == "" else Array(ONLY.split(","))
	var started := Time.get_ticks_msec()
	_ultimates()
	for lv_text in LEVELS:
		var lv := int(lv_text)
		_stats = {}
		for h in _heroes:
			_stats[h] = {"pw": 0.0, "pg": 0, "ww": 0.0, "wg": 0, "turns": 0, "ult": 0, "ult_dmg": 0, "moves": {}, "wmoves": {}, "dmg": {}}
		for a in _heroes:
			for b in _heroes:
				if a == b or (not only.is_empty() and not only.has(a) and not only.has(b)):
					continue
				for i in SEEDS:
					_fight(a, b, lv, 7919 * i + 104729 * lv + 13)
		_report(lv)
	if OS.get_environment("TRANSFORM") != "0":
		_transform_study()
	print("")
	print("%d battles in %.1f s (%d draws at the turn cap)" % [_battles, (Time.get_ticks_msec() - started) / 1000.0, _draws])
	print("ROSTER BALANCE: %s" % ("all heroes inside 35-65" if _fails.is_empty()
		else "%d problems: %s" % [_fails.size(), str(_fails)]))
	quit(0 if _fails.is_empty() else 1)


## One fight: a is yours, b is wild.
func _fight(a: String, b: String, lv: int, seed: int) -> void:
	var o := {"levels": {a: lv}, "enemy_level": lv, "wild": b, "wild_mood": "", "story": true,
		"specials": ["transform", "ultimate"], "seed": seed}
	var made := BattleEngine.create_battle(_db, [a], "wild", o)
	var s: BattleState = made["state"]
	if s == null:
		_fails.append("%s vs %s: %s" % [a, b, str(made["errors"])])
		return
	var sa: Dictionary = _stats[a]
	var guard := 0
	while s.result == "" and guard < 300:
		guard += 1
		var act := _player_action(s)
		var ev := BattleEngine.take_turn(s, act)
		var last_side := -1
		var last_move := ""
		for e: Dictionary in ev:
			if str(e.get("type", "")) == "move":
				last_side = int(e.get("side", -1))
				last_move = str(e.get("move", ""))
				if last_side == 0:
					if bool(e.get("ultimate", false)):
						sa["ult"] += 1
					else:
						(sa["moves"] as Dictionary)[last_move] = int((sa["moves"] as Dictionary).get(last_move, 0)) + 1
				else:
					var mb: Dictionary = (_stats[b] as Dictionary)["wmoves"]
					mb[last_move] = int(mb.get(last_move, 0)) + 1
			elif str(e.get("type", "")) == "damage" and last_side >= 0 and int(e.get("side", -1)) != last_side:
				var who: Dictionary = _stats[a if last_side == 0 else b]
				var d: Dictionary = who["dmg"]
				d[last_move] = int(d.get(last_move, 0)) + int(e.get("hp_lost", 0))
				if last_side == 0 and act.get("kind", "") == "ultimate" and last_move == _db.get_character(a).ultimate:
					sa["ult_dmg"] += int(e.get("hp_lost", 0))
	_battles += 1
	var win := 1.0 if s.result == "victory" else 0.5 if s.result == "draw" or s.result == "" else 0.0
	if win == 0.5:
		_draws += 1
	sa["pw"] += win
	sa["pg"] += 1
	sa["turns"] += s.turn - 1
	var sb: Dictionary = _stats[b]
	sb["ww"] += 1.0 - win
	sb["wg"] += 1


func _player_action(s: BattleState) -> Dictionary:
	if s.phase == "replace":
		return {"kind": "switch", "to": BattleEngine.auto_replacement(s)}
	if _transform_first and s.turn == 1 and BattleEngine.check_action(s, {"kind": "transform"}) == "":
		# TRANSFORM goes with the autopilot's attack (the form strikes the same turn); TRANSFORM_ALONE=1 = the old turn-long transform
		var pick := BattleEngine.auto_action(s)
		if OS.get_environment("TRANSFORM_ALONE") != "1" and str(pick.get("kind", "")) == "move" \
				and BattleEngine.check_action(s, {"kind": "transform", "move": pick["move"]}) == "":
			return {"kind": "transform", "move": pick["move"]}
		return {"kind": "transform"}
	if BattleEngine.check_action(s, {"kind": "ultimate"}) == "":
		return {"kind": "ultimate"}
	var auto := BattleEngine.auto_action(s)
	if ARTS:
		# a SPECIAL MOVE (1 use a battle) when it hits harder than the autopilot's pick
		var f := s.fighter(0)
		var best := int(BattleEngine.damage_against(_db, f, str(auto.get("move", MoveDef.WILD_SWING)), s.fighter(1))["damage"]) if auto.get("kind", "") == "move" else 0
		var pick := ""
		for mid in f.arts:
			if BattleEngine.check_action(s, {"kind": "art", "move": mid}) != "":
				continue
			var d := int(BattleEngine.damage_against(_db, f, mid, s.fighter(1))["damage"])
			if d > best:
				best = d
				pick = mid
		if pick != "":
			return {"kind": "art", "move": pick}
	return auto


## Every ULTIMATE (from a full meter: x1.5 power, no PP) against the hero's best normal move, both at level 30
## on a target with no Stone weakness, so only power, the hero's own Stone bonus and its ATK count.
func _ultimates() -> void:
	print("ULTIMATES (level 30, neutral target, full roll; ratio = ULTIMATE / the hero's next best move)")
	var rows: Array = []
	for h in _heroes:
		var c: CharacterDef = _db.get_character(h)
		if c.ultimate == "":
			continue
		var me := Fighter.create(c, _db, 0, 0, 30, false)
		var best := 0
		var best_id := ""
		for mid in c.moves:
			if mid == c.ultimate:
				continue
			var d := _neutral_hit(me, mid, false)
			if d > best:
				best = d
				best_id = mid
		var ult := _neutral_hit(me, c.ultimate, true)
		var ratio := float(ult) / maxf(1.0, float(best))
		rows.append([h, c.ultimate, ult, best_id, best, ratio])
	rows.sort_custom(func(x: Array, y: Array) -> bool: return float(x[5]) < float(y[5]))
	for r: Array in rows:
		print("  %-22s %-28s %4d   next best %-28s %4d   x%.2f" % [r[0], r[1], r[2], r[3], r[4], r[5]])
	var none: Array[String] = []
	for h in _heroes:
		if _db.get_character(h).ultimate == "":
			none.append(h)
	print("  no ULTIMATE: %s" % ", ".join(none))
	_dominated()


## Damage of one hit on a level-30 target with average DEF and no Stone weakness.
func _neutral_hit(me: Fighter, mid: String, ultimate: bool) -> int:
	var m := _db.get_move(mid)
	if m == null or m.heal > 0 or m.power <= 0:
		return 0
	var power := m.power * 3 / 2 if ultimate else m.power
	return int(BattleEngine.compute(power, me.atk, Progression.stat_at(11, 30), m.stone, me.def.stone, Stones.NEUTRAL,
		false, false, 30)["damage"])


## Moves that can never be the better pick: learned no earlier than another of the hero's moves that hits at least
## as hard, as often and with the same Stone, while adding nothing (no status, stat change or priority).
func _dominated() -> void:
	var out: Array[String] = []
	for h in _heroes:
		var c: CharacterDef = _db.get_character(h)
		for i in c.moves.size():
			var m := _db.get_move(c.moves[i])
			if m == null or c.moves[i] == c.ultimate or m.heal > 0 or m.status != "" or m.stat != "" or m.priority > 0:
				continue
			for j in c.moves.size():
				var o := _db.get_move(c.moves[j])
				if i == j or o == null or c.moves[j] == c.ultimate or o.heal > 0:
					continue
				var o_stab := o.stone == c.stone
				var m_stab := m.stone == c.stone
				if c.move_level(j) <= c.move_level(i) and o.accuracy >= m.accuracy and (o.stone == m.stone or (o_stab and not m_stab)) \
						and o.power * (3 if o_stab else 2) >= m.power * (3 if m_stab else 2) and o.pp >= m.pp and not (o.power == m.power and j > i):
					out.append("%s.%s (%d) is never better than %s (%d)" % [h, m.id, m.power, o.id, o.power])
					break
	print("  moves that are never the better pick: %d" % out.size())
	for line in out:
		print("    " + line)


func _report(lv: int) -> void:
	var rows: Array = []
	for h in _heroes:
		var st: Dictionary = _stats[h]
		if int(st["pg"]) == 0 or int(st["wg"]) == 0:
			continue
		var pr := 100.0 * float(st["pw"]) / int(st["pg"])
		var wr := 100.0 * float(st["ww"]) / int(st["wg"])
		rows.append({"h": h, "score": (pr + wr) / 2.0, "pr": pr, "wr": wr, "turns": float(st["turns"]) / int(st["pg"]),
			"ult": float(st["ult"]) / int(st["pg"]), "st": st})
	rows.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["score"]) > float(y["score"]))
	print("")
	print("ROSTER AT LEVEL %d (%d seeds a pairing, both ways round)" % [lv, SEEDS])
	print("%-4s %-22s %-8s %6s %6s %6s %6s %5s  %s" % ["#", "hero", "stone", "SCORE", "yours", "wild", "turns", "ults", "moves used (yours, % of picks)"])
	var i := 0
	for r: Dictionary in rows:
		i += 1
		var c: CharacterDef = _db.get_character(str(r["h"]))
		var picks: Dictionary = (r["st"] as Dictionary)["moves"]
		var total := 0
		for k in picks:
			total += int(picks[k])
		var parts: Array[String] = []
		for mid in c.moves:
			if mid == c.ultimate and c.ultimate != "":
				continue
			parts.append("%s %d" % [mid, roundi(100.0 * int(picks.get(mid, 0)) / maxi(1, total))])
		var out := not (float(r["score"]) >= SCORE_BAND[0] and float(r["score"]) <= SCORE_BAND[1])
		print("%-4d %-22s %-8s %6.1f %6.1f %6.1f %6.1f %5.2f  %s%s" % [i, r["h"], c.stone, r["score"], r["pr"], r["wr"], r["turns"], r["ult"],
			", ".join(parts), "   <-- OUT OF BAND" if out else ""])
		if out:
			_fails.append("Lv%d %s score %.1f" % [lv, r["h"], r["score"]])


## Is TRANSFORM worth its HP cost? Each hero that can transform fights everyone at level 30, once
## transforming on the first turn and once not, with the same luck.
func _transform_study() -> void:
	print("")
	print("TRANSFORM on turn 1 vs never (level 30, %d seeds, win rate as your fighter)" % SEEDS)
	for a in _heroes:
		var c: CharacterDef = _db.get_character(a)
		if c.transform_name == "" or c.sheet_transform == "":
			continue
		var res := []
		for t in [false, true]:
			_transform_first = t
			_stats = {}
			for h in _heroes:
				_stats[h] = {"pw": 0.0, "pg": 0, "ww": 0.0, "wg": 0, "turns": 0, "ult": 0, "ult_dmg": 0, "moves": {}, "wmoves": {}, "dmg": {}}
			for b in _heroes:
				if b != a:
					for i in SEEDS:
						_fight(a, b, 30, 7919 * i + 31)
			res.append(100.0 * float(_stats[a]["pw"]) / maxi(1, int(_stats[a]["pg"])))
		_transform_first = false
		print("  %-22s never %5.1f   turn 1 %5.1f   (%+.1f)" % [a, res[0], res[1], float(res[1]) - float(res[0])])
		_transform_deltas.append(float(res[1]) - float(res[0]))
	if not _transform_deltas.is_empty():
		var total := 0.0
		for d in _transform_deltas:
			total += d
		print("  average %+.1f over %d heroes (min %+.1f, max %+.1f)" % [total / _transform_deltas.size(), _transform_deltas.size(), _transform_deltas.min(), _transform_deltas.max()])
