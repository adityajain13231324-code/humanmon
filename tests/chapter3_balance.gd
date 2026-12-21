extends SceneTree
## Chapter 3 balance: plays every Chapter 3 fight many times with different luck (seeds) and prints win rates.
##   "$G" --headless --path . -s res://tests/chapter3_balance.gd
##
## Same player as tests/chapter2_balance.gd: the engine's autopilot (guard a charged boss attack, guard instead of
## attacking the turn before the Clock Warden rewinds, otherwise the move that hurts most) plus up to 3 Small
## Potions when the Humanmon out is below half HP. The enemy uses its real AI.
##
## Teams (docs/CHAPTER3.md, "Balance"): after the Rift Warden a usual team is the starter about Lv 19, Kratos 22
## and two Lv 16s. "usual" adds Dio (joins at Lv 23 before the tower) and what the North Rail gives on the way.
## It fails only when a fight leaves its wide band, a guard rail against accidental big changes.

const SEEDS := 40
const POTIONS := 3
const POTION_BELOW := 0.5
const STARTERS := ["iron_man", "captain_america", "thor"]
## Levels as on the maps (data/maps/*.json). Try others without editing: WARDEN=26 DIO=26 "$G" ...
var WARDEN := int(OS.get_environment("WARDEN")) if OS.get_environment("WARDEN") != "" else 29
var JUN := int(OS.get_environment("JUN")) if OS.get_environment("JUN") != "" else 23
var DIO := int(OS.get_environment("DIO")) if OS.get_environment("DIO") != "" else 30

const BANDS := {
	"plank_blot": [75, 100],     # the first Chapter 3 fight: should feel safe
	"trainers": [45, 100],       # optional trainers: winnable, not free
	"dio": [45, 100],            # the trust test: a real fight with the team you arrive with
	"florian": [40, 100],
	# The Clock Warden is Lv 29 since 2026-12-21 (owner: "have clock warden at lvl 29"; it was 24). It is meant to be
	# the wall of Chapter 3 now: a team that skipped everything should mostly lose, the usual team wins about half
	# the time, and a team that trained a few levels in the Clockspire grass should usually win.
	"warden_rushed": [5, 100],
	"warden_usual": [35, 100],
	"warden_ready": [65, 100],
	"jun": [45, 100],
	"echoes": [30, 98],          # the optional double boss after the Warden: hard, but a good team can do it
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
	_rewind_rule()
	for st: String in STARTERS:
		var arrive := {st: 19, "kratos": 22, "spider_man": 16, "naruto": 16}
		_fight("plank_blot", "%s Lv19 + Kratos 22 + 2x Lv16 vs Plank Blots Lv20" % st, arrive, "rail_plank_blot", 20)
		_fight("trainers", "%s team vs Rosa (2 heroes Lv20)" % st, arrive, "rail_rosa", 20)
		_fight("trainers", "%s team vs Otto (2 heroes Lv19)" % st, arrive, "rail_otto", 19)
		_fight("trainers", "%s team vs the Lamplighter Twins (double, 4 heroes Lv19)" % st, {st: 21, "kratos": 23, "spider_man": 18, "black_widow": 18}, "oq_twins", 19)
		_fight("dio", "%s Lv20 + Kratos 23 + 2x Lv18 vs Dio Lv%d" % [st, DIO], {st: 20, "kratos": 23, "spider_man": 18, "black_widow": 18}, "trust_dio_brando", DIO)
	for st: String in STARTERS:
		var usual := {st: 22, "kratos": 24, "dio_brando": 23, "spider_man": 20, "black_widow": 20}
		_fight("florian", "%s usual team vs Florian (3 heroes Lv23)" % st, usual, "tower_florian", 23)
		_fight("trainers", "%s usual team vs Tock Blots Lv23" % st, usual, "tower_tock_blots", 23)
		_fight("warden_rushed", "RUSHED %s Lv20 + Kratos 23 + Dio 23 vs Clock Warden Lv%d" % [st, WARDEN], {st: 20, "kratos": 23, "dio_brando": 23}, "clock_warden", WARDEN)
		_fight("warden_usual", "USUAL %s Lv22 + Kratos 24 + Dio 23 + 2x Lv20 vs Warden" % st, usual, "clock_warden", WARDEN)
		_fight("warden_ready", "READY %s Lv26 + Kratos 27 + Dio 26 + 2x Lv24 vs Warden" % st,
				{st: 26, "kratos": 27, "dio_brando": 26, "spider_man": 24, "black_widow": 24}, "clock_warden", WARDEN)
		_fight("", "%s Lv22 alone vs Clock Warden Lv%d" % [st, WARDEN], {st: 22}, "clock_warden", WARDEN)
		_fight("", "HINTED %s usual team with Aerith 20 instead of Widow vs Warden" % st,
				{st: 22, "kratos": 24, "dio_brando": 23, "spider_man": 20, "aerith_gainsborough": 20}, "clock_warden", WARDEN)
		_fight("echoes", "%s usual team (after the Warden) vs the Warden Echoes (double boss Lv29)" % st, {st: 24, "kratos": 25, "dio_brando": 25, "spider_man": 22, "black_widow": 22}, "warden_echoes", 29)
		_fight("trainers", "%s usual team (after the Warden) vs Collector Viktor (double, 3 villains Lv26)" % st, {st: 24, "kratos": 25, "dio_brando": 25, "spider_man": 22, "black_widow": 22}, "cs_viktor", 26)
		_fight("trainers", "%s usual team (after the Warden) vs the library apprentices (double, 4 heroes Lv24)" % st, {st: 24, "kratos": 25, "dio_brando": 25, "spider_man": 22, "black_widow": 22}, "library_apprentices", 24)
		_fight("jun", "%s usual team (after the Warden) vs Jun (3 heroes Lv%d)" % [st, JUN], {st: 24, "kratos": 25, "dio_brando": 25, "spider_man": 22, "black_widow": 22}, "clockspire_jun", JUN)
	for hero: String in ["black_widow", "flash", "hulk", "deadpool", "darth_vader", "aerith_gainsborough", "loki", "goku"]:
		_fight("", "iron_man Lv20 vs wild %s Lv21" % hero, {"iron_man": 20}, "wild", 21, {"wild": hero})
	print("")
	print("CHAPTER 3 BALANCE (%d seeds each, autopilot + %d Small Potions)" % [SEEDS, POTIONS])
	print("%-66s %6s  %-9s %s" % ["fight", "wins", "band", "avg turns"])
	for r: Dictionary in _rows:
		var band: Array = BANDS.get(r["band"], [])
		var label := "info only" if band.is_empty() else "%d-%d%%" % [band[0], band[1]]
		print("%-66s %5d%%  %-9s  %5.1f%s" % [r["name"], r["rate"], label, r["turns"], "" if r["ok"] else "   <-- OUT OF BAND"])
	print("")
	print("CHAPTER 3 BALANCE: %s" % ("all fights inside their bands" if _fails.is_empty() else "%d outside: %s" % [_fails.size(), str(_fails)]))
	quit(0 if _fails.is_empty() else 1)


## The Clock Warden's rewind (docs/IMPLEMENTATION_DECISIONS.md): on every 5th turn the damage you did that turn is
## undone; the turn before, a tip warns you; a boss without "rewind_every" never rewinds.
func _rewind_rule() -> void:
	var made := BattleEngine.create_battle(_db, ["thor"], "clock_warden", {"levels": {"thor": 30}, "enemy_level": 26, "seed": 7})
	var s: BattleState = made["state"]
	if s == null:
		_fails.append("rewind: battle could not start")
		return
	var foe := s.fighter(1)
	var warned := false
	var rewound := false
	while s.result == "" and s.turn <= 5:
		var before := foe.hp
		var t := s.turn
		var ev := BattleEngine.take_turn(s, {"kind": "move", "move": str(s.fighter(0).moves[0])})   # one of its four
		for e: Dictionary in ev:
			if str(e.get("text", "")).contains("start to spin backwards"):
				warned = warned or t == 4
			if bool(e.get("rewind", false)):
				rewound = t == 5 and foe.hp == before
	if not warned:
		_fails.append("rewind: no warning the turn before")
	if not rewound:
		_fails.append("rewind: turn 5 did not undo the damage")
	var rift := BattleEngine.create_battle(_db, ["thor"], "rift_warden", {"levels": {"thor": 30}, "enemy_level": 19, "seed": 7})
	if BattleEngine.rewind_turn(rift["state"]):
		_fails.append("rewind: the Rift Warden should never rewind")
	print("rewind rule: warned=%s rewound=%s" % [warned, rewound])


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


## A double battle: the autopilot for each hero, with a Small Potion for whoever is below half HP.
func _double_actions(s: BattleState) -> Array:
	var acts := DoubleBattle.auto_actions(s)
	for slot in DoubleBattle.live_slots(s, 0):
		var me := DoubleBattle.in_slot(s, 0, slot)
		if int(s.bag.get("small_potion", 0)) > 0 and me.hp < me.max_hp * POTION_BELOW:
			acts[slot] = {"kind": "item", "item": "small_potion", "target": me.index}
			break   # one potion a turn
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
