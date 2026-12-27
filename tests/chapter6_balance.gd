extends SceneTree
## Chapter 6 balance: plays Chapter 6's fights many times with different luck (seeds) and prints win rates, and checks
## the Echo Warden's own rules (it throws your last move back, a move used twice in a row does half) first.
##   "$G" --headless --path . -s res://tests/chapter6_balance.gd
##
## Same player as tests/chapter5_balance.gd: the engine's autopilot plus up to 3 Small Potions. The autopilot changes
## moves on its own (it picks whatever hurts most), so the Warden's "learned it" rule bites only now and then.
##
## Teams (docs/CHAPTER6.md): you leave Chapter 5 around Lv 40. The usual team at the Echo Warden is the starter Lv 46,
## Hulk Lv 45 and three heroes at Lv 42 to 44; it should nearly always win, while a rushed team often loses.

const SEEDS := 40
const POTIONS := 3
const POTION_BELOW := 0.5
const STARTERS := ["iron_man", "captain_america", "thor"]
var WARDEN := int(OS.get_environment("WARDEN")) if OS.get_environment("WARDEN") != "" else 48

const BANDS := {
	"trainers": [45, 100],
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
		var arrive := {st: 42, "hulk": 41, "kratos": 40, "dio_brando": 38, "spider_man": 38}
		_fight("trainers", "%s arriving team vs Archivist Penn (3 heroes Lv%d)" % [st, _lv("ea_penn")], arrive, "ea_penn", _lv("ea_penn"))
		_fight("trainers", "%s arriving team vs the Twin Readers (double)" % st, arrive, "ea_twin_readers", _lv("ea_twin_readers"))
		var deep := {st: 44, "hulk": 43, "kratos": 42, "dio_brando": 40, "spider_man": 40}
		_fight("jun", "%s team vs Jun at the white door (Lv%d)" % [st, _lv("ea_jun")], deep, "ea_jun", _lv("ea_jun"))
	for st: String in STARTERS:
		_fight("warden_rushed", "RUSHED %s Lv43 + Hulk 42 + Kratos 41 vs Echo Warden Lv%d" % [st, WARDEN], {st: 43, "hulk": 42, "kratos": 41}, "echo_warden", WARDEN)
		_fight("warden_usual", "USUAL %s Lv46 + Hulk 45 + 3x Lv42-44 vs Warden" % st,
				{st: 46, "hulk": 45, "kratos": 44, "dio_brando": 43, "spider_man": 42}, "echo_warden", WARDEN)
		_fight("warden_ready", "READY %s Lv48 + Hulk 47 + 3x Lv45 vs Warden" % st,
				{st: 48, "hulk": 47, "kratos": 45, "dio_brando": 45, "spider_man": 45}, "echo_warden", WARDEN)
	print("")
	print("CHAPTER 6 BALANCE (%d seeds each, autopilot + %d Small Potions)" % [SEEDS, POTIONS])
	print("%-66s %6s  %-9s %s" % ["fight", "wins", "band", "avg turns"])
	for r: Dictionary in _rows:
		var band: Array = BANDS.get(r["band"], [])
		var label := "info only" if band.is_empty() else "%d-%d%%" % [band[0], band[1]]
		print("%-66s %5d%%  %-9s  %5.1f%s" % [r["name"], r["rate"], label, r["turns"], "" if r["ok"] else "   <-- OUT OF BAND"])
	print("")
	print("CHAPTER 6 BALANCE: %s" % ("all fights inside their bands" if _fails.is_empty() else "%d outside: %s" % [_fails.size(), str(_fails)]))
	quit(0 if _fails.is_empty() else 1)


## The level each Chapter 6 fight uses on its map (data/maps/*.json): the trainer's or trust hero's "level".
func _lv(encounter: String) -> int:
	if OS.get_environment("LV_" + encounter) != "":
		return int(OS.get_environment("LV_" + encounter))
	for id in ["echo_archive", "echo_stacks"]:
		var m := TownMap.load_file("res://data/maps/%s.json" % id)
		for n: Dictionary in m.npcs:
			if str(n.get("encounter", "")) == encounter:
				return int(n.get("level", 30))
	return 30


## The Echo Warden (docs/CHAPTER6.md): it throws back the move you used last turn, a move used twice in a row only does
## half to it, and the Silence comes every 5th turn.
func _warden_rules() -> void:
	var made := BattleEngine.create_battle(_db, ["thor"], "echo_warden", {"levels": {"thor": 46}, "enemy_level": WARDEN, "seed": 7})
	var s: BattleState = made["state"]
	if s == null:
		_fails.append("warden: battle could not start %s" % str(made["errors"]))
		return
	var w := s.fighter(1)
	var me := s.fighter(0)
	var mid := ""
	for m in me.moves:
		var mv := _db.get_move(m)
		if mv.power > 0 and mv.heal == 0 and not BattleEngine.is_art(m):
			mid = m
			break
	s.echo_last = mid
	var copy := BattleEngine.echo_move(s)
	if copy != mid:
		_fails.append("warden: it should throw back %s (got %s)" % [mid, copy])
	var ev: Array = []
	s.echo_repeat = false
	w.hp = w.max_hp
	BattleEngine._use_move(s, me, mid, w, false, ev)
	var first := w.max_hp - w.hp
	s.echo_repeat = true
	w.hp = w.max_hp
	BattleEngine._use_move(s, me, mid, w, false, ev)
	var again := w.max_hp - w.hp
	if again > first * 0.75:
		_fails.append("warden: the same move twice should do about half (%d then %d)" % [first, again])
	s.echo_last = ""
	w.charging = false
	s.turn = 5
	var five := str(BattleEngine.enemy_action(s).get("kind", "")) == "charge"
	s.turn = 4
	var four := str(BattleEngine.enemy_action(s).get("kind", "")) == "charge"
	if not five or four:
		_fails.append("warden: the Silence should come every 5th turn (%s %s)" % [five, four])
	print("warden rules: echoes %s, %d then %d damage, silence=%s/%s" % [copy, first, again, five, four])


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
