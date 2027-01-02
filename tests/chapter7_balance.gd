extends SceneTree
## Chapter 7 balance: plays Chapter 7's fights many times with different luck (seeds) and prints win rates, and checks
## the Unwritten's own rules first (it starts in Reality and rewrites itself in a new Stone at each sixth of its HP, the
## Blank drains your hero's Attack every 3rd turn, and ERASE comes every 5th).
##   "$G" --headless --path . -s res://tests/chapter7_balance.gd
##
## Same player as tests/chapter6_balance.gd: the engine's autopilot plus up to 3 Small Potions.
## Teams (docs/CHAPTER7.md): you leave Chapter 6 around Lv 46 to 48. Gojo joins on the Fading Road at Lv 47. The usual
## team at the Unwritten is the starter Lv 49 and five heroes at Lv 46 to 48; it should nearly always win, while a
## rushed team of three often loses.

const SEEDS := 40
const POTIONS := 3
const POTION_BELOW := 0.5
const STARTERS := ["iron_man", "captain_america", "thor"]
var BOSS := int(OS.get_environment("BOSS")) if OS.get_environment("BOSS") != "" else 50

const BANDS := {
	"trainers": [45, 100],
	"gojo": [35, 100],
	"jun": [45, 100],
	"boss_rushed": [0, 100],
	"boss_usual": [70, 100],
	"boss_ready": [85, 100],
}

var _db: ContentDB
var _rows: Array = []
var _fails: Array = []


func _initialize() -> void:
	_db = ContentDB.load_default()
	if not _db.is_valid():
		printerr("content errors: ", _db.errors)
		quit(1)
		return
	_boss_rules()
	for st: String in STARTERS:
		var arrive := {st: 47, "hulk": 46, "kratos": 45, "dio_brando": 44, "spider_man": 44}
		_fight("trainers", "%s arriving team vs Cartographer Vell (3 heroes Lv%d)" % [st, _lv("fr_vell")], arrive, "fr_vell", _lv("fr_vell"))
		_fight("trainers", "%s arriving team vs the Sketch Twins (double)" % st, arrive, "fr_sketch_twins", _lv("fr_sketch_twins"))
		_fight("trainers", "%s arriving team vs the Lost Walker" % st, arrive, "fr_walker", _lv("fr_walker"))
		_fight("gojo", "%s arriving team vs Gojo's trust test (Lv%d)" % [st, _lv("trust_gojo_satoru")], arrive, "trust_gojo_satoru", _lv("trust_gojo_satoru"))
		var deep := {st: 48, "hulk": 47, "gojo_satoru": 47, "kratos": 46, "dio_brando": 45, "spider_man": 45}
		_fight("jun", "%s team vs Jun under the Tear (6 heroes Lv%d)" % [st, _lv("hm_jun")], deep, "hm_jun", _lv("hm_jun"))
	for st: String in STARTERS:
		_fight("boss_rushed", "RUSHED %s Lv47 + Hulk 46 + Kratos 45 vs Unwritten Lv%d" % [st, BOSS], {st: 47, "hulk": 46, "kratos": 45}, "unwritten", BOSS)
		_fight("boss_usual", "USUAL %s Lv49 + 5x Lv46-48 vs Unwritten" % st,
				{st: 49, "hulk": 48, "gojo_satoru": 48, "kratos": 47, "dio_brando": 46, "spider_man": 46}, "unwritten", BOSS)
		_fight("boss_ready", "READY %s Lv50 + 5x Lv48-50 vs Unwritten" % st,
				{st: 50, "hulk": 50, "gojo_satoru": 49, "kratos": 49, "dio_brando": 48, "spider_man": 48}, "unwritten", BOSS)
	print("")
	print("CHAPTER 7 BALANCE (%d seeds each, autopilot + %d Small Potions)" % [SEEDS, POTIONS])
	print("%-66s %6s  %-9s %s" % ["fight", "wins", "band", "avg turns"])
	for r: Dictionary in _rows:
		var band: Array = BANDS.get(r["band"], [])
		var label := "info only" if band.is_empty() else "%d-%d%%" % [band[0], band[1]]
		print("%-66s %5d%%  %-9s  %5.1f%s" % [r["name"], r["rate"], label, r["turns"], "" if r["ok"] else "   <-- OUT OF BAND"])
	print("")
	print("CHAPTER 7 BALANCE: %s" % ("all fights inside their bands" if _fails.is_empty() else "%d outside: %s" % [_fails.size(), str(_fails)]))
	quit(0 if _fails.is_empty() else 1)


## The level each Chapter 7 fight uses on its map (data/maps/*.json): the trainer's or trust hero's "level".
func _lv(encounter: String) -> int:
	if OS.get_environment("LV_" + encounter) != "":
		return int(OS.get_environment("LV_" + encounter))
	for id in ["fading_road", "hollowmere", "the_blank"]:
		var m := TownMap.load_file("res://data/maps/%s.json" % id)
		for n: Dictionary in m.npcs:
			if str(n.get("encounter", "")) == encounter:
				return int(n.get("level", 30))
	return 30


## The Unwritten (docs/CHAPTER7.md): Reality first, a new Stone at every sixth of its HP (all six by the end), the Blank
## drains your Attack every 3rd turn, and ERASE comes every 5th.
func _boss_rules() -> void:
	var made := BattleEngine.create_battle(_db, ["thor"], "unwritten", {"levels": {"thor": 48}, "enemy_level": BOSS, "seed": 7})
	var s: BattleState = made["state"]
	if s == null:
		_fails.append("boss: battle could not start %s" % str(made["errors"]))
		return
	var u := s.fighter(1)
	var seen: Array[String] = [u.stone()]
	for pct in [80, 60, 45, 30, 10]:
		var before := u.hp
		u.hp = u.max_hp * pct / 100
		var ev: Array = []
		BattleEngine._check_phases(s, u, before, ev)
		seen.append(u.stone())
	if seen != ["reality", "space", "time", "soul", "power", "mind"]:
		_fails.append("boss: it should write itself in all six Stones in order (got %s)" % str(seen))
	u.charging = false
	s.turn = 5
	var five := str(BattleEngine.enemy_action(s).get("kind", "")) == "charge"
	s.turn = 4
	var four := str(BattleEngine.enemy_action(s).get("kind", "")) == "charge"
	if not five or four:
		_fails.append("boss: ERASE should come every 5th turn (%s %s)" % [five, four])
	var me := s.fighter(0)
	me.stages.clear()
	s.turn = 3
	var ev2: Array = []
	BattleEngine._fade(s, ev2)
	var faded := me.stage_of("atk") == -1
	s.turn = 4
	BattleEngine._fade(s, ev2)
	if not faded or me.stage_of("atk") != -1:
		_fails.append("boss: the Blank should drain Attack on turn 3 only (%s, now %d)" % [faded, me.stage_of("atk")])
	print("boss rules: stones %s, erase=%s/%s, fade=%s" % [str(seen), five, four, faded])


func _fight(band: String, name: String, levels: Dictionary, encounter: String, enemy_level: int, extra := {}) -> void:
	var wins := 0
	var turns := 0
	for seed in SEEDS:
		var o := {"levels": levels.duplicate(), "enemy_level": enemy_level, "bag": {"small_potion": POTIONS}, "seed": 1000 + seed * 7919}
		o.merge(extra)
		var made := BattleEngine.create_battle(_db, levels.keys(), encounter, o)
		var s: BattleState = made["state"]
		if s == null:
			_fails.append("%s: battle could not start (%s)" % [name, str(made["errors"])])
			return
		var guard := 0
		while s.result == "" and guard < 400:
			guard += 1
			if s.double:
				DoubleBattle.take_turn(s, _double_actions(s))
			elif s.phase == "replace":
				BattleEngine.choose_replacement(s, BattleEngine.auto_replacement(s))
			else:
				BattleEngine.take_turn(s, _player_action(s))
		turns += s.turn - 1
		if s.result == "victory":
			wins += 1
	var rate := roundi(100.0 * wins / SEEDS)
	var b: Array = BANDS.get(band, [])
	var ok: bool = b.is_empty() or (rate >= int(b[0]) and rate <= int(b[1]))
	_rows.append({"band": band, "name": name, "rate": rate, "turns": float(turns) / SEEDS, "ok": ok})
	if not ok:
		_fails.append("%s: %d%%" % [name, rate])


func _double_actions(s: BattleState) -> Array:
	var acts := DoubleBattle.auto_actions(s)
	for slot in DoubleBattle.live_slots(s, 0):
		var me := DoubleBattle.in_slot(s, 0, slot)
		if int(s.bag.get("small_potion", 0)) > 0 and me.hp < me.max_hp * POTION_BELOW:
			acts[slot] = {"kind": "item", "item": "small_potion", "target": me.index}
			break
	return acts


func _player_action(s: BattleState) -> Dictionary:
	var me := s.fighter(0)
	if int(s.bag.get("small_potion", 0)) > 0 and me.hp < me.max_hp * POTION_BELOW and not s.fighter(1).charging:
		var use := {"kind": "item", "item": "small_potion", "target": me.index}
		if BattleEngine.check_action(s, use) == "":
			return use
	var a := BattleEngine.auto_action(s)
	if str(a.get("kind", "")) == "move" and str(a.get("move", "")) == "":
		a["move"] = MoveDef.WILD_SWING
	return a
