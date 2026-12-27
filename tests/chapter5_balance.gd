extends SceneTree
## Chapter 5 balance: plays Chapter 5's fights many times with different luck (seeds) and prints win rates, and checks
## the Iron Warden's own rules (armour plates, Molten Pour cadence) first.
##   "$G" --headless --path . -s res://tests/chapter5_balance.gd
##
## Same player as tests/chapter4_balance.gd: the engine's autopilot (guard a charged boss, otherwise the move that
## hurts most) plus up to 3 Small Potions when a hero is below half HP. The enemy uses its real AI.
##
## Teams (docs/CHAPTER5.md): you leave Chapter 4 around Lv 32. The usual team at the Iron Warden is the starter Lv 38,
## Hulk Lv 37 (he joins at 36 after his trust test) and three heroes at Lv 34 to 36; it should nearly always win, while a rushed team often loses. Jun stands at Lv 33 so every starter has a fair
## fight. It fails only when a fight leaves its wide band, a guard rail against accidental big changes.

const SEEDS := 40
const POTIONS := 3
const POTION_BELOW := 0.5
const STARTERS := ["iron_man", "captain_america", "thor"]
var WARDEN := int(OS.get_environment("WARDEN")) if OS.get_environment("WARDEN") != "" else 44

const BANDS := {
	"trainers": [45, 100],
	"hulk": [40, 100],
	"jun": [45, 100],
	"warden_rushed": [0, 100],
	"warden_usual": [70, 100],
	"warden_ready": [85, 100],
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
	_warden_rules()
	for st: String in STARTERS:
		var arrive := {st: 33, "kratos": 33, "dio_brando": 31, "spider_man": 30, "black_widow": 30}
		_fight("trainers", "%s arriving team vs Welder Nia (3 heroes Lv%d)" % [st, _lv("sc_nia")], arrive, "sc_nia", _lv("sc_nia"))
		_fight("trainers", "%s arriving team vs Scrapper Duke (2 heroes Lv%d)" % [st, _lv("sc_duke")], arrive, "sc_duke", _lv("sc_duke"))
		_fight("trainers", "%s arriving team vs the Rivet Twins (double)" % st, arrive, "sc_rivet_twins", _lv("sc_rivet_twins"))
		var town := {st: 35, "kratos": 35, "dio_brando": 33, "spider_man": 32, "black_widow": 32}
		_fight("hulk", "%s town team vs Hulk's trust test (Lv%d)" % [st, _lv("trust_hulk")], town, "trust_hulk", _lv("trust_hulk"))
		var gate := {st: 36, "hulk": 36, "kratos": 36, "dio_brando": 34, "spider_man": 33}
		_fight("jun", "%s team + Hulk vs Jun at the gate (4 heroes Lv%d)" % [st, _lv("im_jun")], gate, "im_jun", _lv("im_jun"))
		_fight("trainers", "%s team + Hulk vs the Smelter Blots (double)" % st, gate, "df_smelter_blots", _lv("df_smelter_blots"))
		_fight("trainers", "%s team + Hulk vs Scrap Knight Valdis (3 heroes Lv%d)" % [st, _lv("df_valdis")], gate, "df_valdis", _lv("df_valdis"))
	for st: String in STARTERS:
		_fight("warden_rushed", "RUSHED %s Lv35 + Hulk 36 + Kratos 35 vs Iron Warden Lv%d" % [st, WARDEN], {st: 35, "hulk": 36, "kratos": 35}, "iron_warden", WARDEN)
		_fight("warden_usual", "USUAL %s Lv38 + Hulk 37 + 3x Lv34-36 vs Warden" % st,
				{st: 38, "hulk": 37, "kratos": 36, "dio_brando": 35, "spider_man": 34}, "iron_warden", WARDEN)
		_fight("warden_ready", "READY %s Lv40 + Hulk 39 + 3x Lv37 vs Warden" % st,
				{st: 40, "hulk": 39, "kratos": 37, "dio_brando": 37, "spider_man": 37}, "iron_warden", WARDEN)
	print("")
	print("CHAPTER 5 BALANCE (%d seeds each, autopilot + %d Small Potions)" % [SEEDS, POTIONS])
	print("%-66s %6s  %-9s %s" % ["fight", "wins", "band", "avg turns"])
	for r: Dictionary in _rows:
		var band: Array = BANDS.get(r["band"], [])
		var label := "info only" if band.is_empty() else "%d-%d%%" % [band[0], band[1]]
		print("%-66s %5d%%  %-9s  %5.1f%s" % [r["name"], r["rate"], label, r["turns"], "" if r["ok"] else "   <-- OUT OF BAND"])
	print("")
	print("CHAPTER 5 BALANCE: %s" % ("all fights inside their bands" if _fails.is_empty() else "%d outside: %s" % [_fails.size(), str(_fails)]))
	quit(0 if _fails.is_empty() else 1)


## The level each Chapter 5 fight uses on its map (data/maps/*.json): the trainer's or trust hero's "level".
func _lv(encounter: String) -> int:
	if OS.get_environment("LV_" + encounter) != "":
		return int(OS.get_environment("LV_" + encounter))
	for id in ["scrap_canyon", "ironmouth", "dead_foundry", "foundry_crucible"]:
		var m := TownMap.load_file("res://data/maps/%s.json" % id)
		for n: Dictionary in m.npcs:
			if str(n.get("encounter", "")) == encounter:
				return int(n.get("level", 30))
	return 30


## The Iron Warden (docs/CHAPTER5.md): 3 armour plates, each halving every hit until a Power hero or a super-effective
## hit cracks it off; Molten Pour every 4th turn, every 3rd once it glows red-hot.
func _warden_rules() -> void:
	var made := BattleEngine.create_battle(_db, ["hulk", "iron_man"], "iron_warden", {"levels": {"hulk": 37, "iron_man": 38}, "enemy_level": WARDEN, "seed": 7})
	var s: BattleState = made["state"]
	if s == null:
		_fails.append("warden: battle could not start %s" % str(made["errors"]))
		return
	var w := s.fighter(1)
	if w.plates != 3:
		_fails.append("warden: it should start with 3 plates (%d)" % w.plates)
	var hulk := s.fighter(0)
	var power := ""
	for mid in hulk.moves:
		var mv := _db.get_move(mid)
		if mv.power > 0 and mv.heal == 0:
			power = mid
			break
	var ev: Array = []
	BattleEngine._use_move(s, hulk, power, w, false, ev)
	if w.plates != 2:
		_fails.append("warden: Hulk's hit should crack a plate off (%d left)" % w.plates)
	w.charging = false
	s.turn = 4
	var four := str(BattleEngine.enemy_action(s).get("kind", "")) == "charge"
	s.turn = 3
	var three_whole := str(BattleEngine.enemy_action(s).get("kind", "")) == "charge"
	w.phases_used.append(50)
	var three_hot := str(BattleEngine.enemy_action(s).get("kind", "")) == "charge"
	if not four or three_whole or not three_hot:
		_fails.append("warden: Molten Pour should come every 4th turn, every 3rd once red-hot (%s %s %s)" % [four, three_whole, three_hot])
	print("warden rules: plates 3 -> %d after Hulk, cadence=%s/%s/%s" % [w.plates, four, three_whole, three_hot])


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
