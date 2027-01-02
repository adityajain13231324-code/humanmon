extends SceneTree
## Chapter 2 balance: plays every Chapter 2 fight many times with different luck (seeds) and prints win rates.
##   "$G" --headless --path . -s res://tests/chapter2_balance.gd
##
## Same player as tests/balance_check.gd: the engine's autopilot (guard a charged boss attack, otherwise the move
## that hurts most) plus up to 3 Small Potions when the Humanmon out is below half HP. The enemy uses its real AI.
##
## The teams are what a player has at each point (docs/CHAPTER2.md, "Balance"): Kratos always joins at Lv 20
## before the Anchor Cage can be fixed. "rushed" skips every optional fight and wild hero; "usual" fights the
## trainers and a few wild heroes on the way. It fails only when a fight leaves its wide band, a guard rail
## against accidental big changes.

const SEEDS := 40
const POTIONS := 3
const POTION_BELOW := 0.5
const STARTERS := ["iron_man", "captain_america", "thor"]
## Levels as on the maps (data/maps/*.json). Try others without editing: WARDEN=24 ROOK=15 INES=16 "$G" ...
var WARDEN := int(OS.get_environment("WARDEN")) if OS.get_environment("WARDEN") != "" else 24
var ROOK := int(OS.get_environment("ROOK")) if OS.get_environment("ROOK") != "" else 15
var INES := int(OS.get_environment("INES")) if OS.get_environment("INES") != "" else 17

const BANDS := {
	"gear_blot": [70, 100],      # the first Chapter 2 fight, with one tower to fix: should feel safe
	"rook": [50, 100],           # optional trainers: winnable, not free
	"ines": [40, 100],
	# the boss: Lv 24 since the owner asked for a harder Rift Warden (2026-12-21), so a rushed two-hero team is info
	# only now, and the usual team is the one most players bring: Minato joins at Lv 20 on the Pagoda roof
	"warden_usual": [65, 100],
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
	for st: String in STARTERS:
		_fight("gear_blot", "%s Lv15 + Kratos Lv20 vs Gear Blot Lv15" % st, {st: 15, "kratos": 20}, "cable_gear_blot", 15)
		_fight("", "%s Lv15 alone vs Gear Blot Lv15" % st, {st: 15}, "cable_gear_blot", 15)
	for st: String in STARTERS:
		_fight("rook", "%s Lv16 + Kratos Lv20 vs Rook (2 heroes Lv%d)" % [st, ROOK], {st: 16, "kratos": 20}, "skysteps_rook", ROOK)
		_fight("ines", "%s Lv16 + Kratos Lv20 vs Ines (2 heroes Lv%d)" % [st, INES], {st: 16, "kratos": 20}, "skysteps_ines", INES)
	for st: String in STARTERS:
		# two Power heroes and nothing else against a Space boss is a Stone wall on purpose (info only): the
		# hints in Skystep Haven point players to a Mind hero or a third teammate
		_fight("", "RUSHED %s Lv15 + Kratos Lv20 vs Rift Warden Lv%d" % [st, WARDEN], {st: 15, "kratos": 20}, "rift_warden", WARDEN)
		_fight("", "NO MINATO %s Lv17 + Kratos 21 + Spidey 14 + Naruto 14 vs Warden" % st,
				{st: 17, "kratos": 21, "spider_man": 14, "naruto": 14}, "rift_warden", WARDEN)
		_fight("", "%s Lv17 alone vs Rift Warden Lv%d" % [st, WARDEN], {st: 17}, "rift_warden", WARDEN)
		# the team most players bring now: Minato joins at Lv 20 on the Pagoda roof before the Skysteps
		_fight("warden_usual", "USUAL WITH MINATO %s Lv17 + Kratos 21 + Minato 20 + Spidey 16 vs Warden" % st,
				{st: 17, "kratos": 21, "minato": 20, "spider_man": 16}, "rift_warden", WARDEN)
	for hero: String in ["boba_fett", "loki", "edward_elric", "thor"]:
		_fight("", "iron_man Lv16 vs wild %s Lv18" % hero, {"iron_man": 16}, "wild", 18, {"wild": hero})
	print("")
	print("CHAPTER 2 BALANCE (%d seeds each, autopilot + %d Small Potions)" % [SEEDS, POTIONS])
	print("%-66s %6s  %-9s %s" % ["fight", "wins", "band", "avg turns"])
	for r: Dictionary in _rows:
		var band: Array = BANDS.get(r["band"], [])
		var label := "info only" if band.is_empty() else "%d-%d%%" % [band[0], band[1]]
		print("%-66s %5d%%  %-9s  %5.1f%s" % [r["name"], r["rate"], label, r["turns"], "" if r["ok"] else "   <-- OUT OF BAND"])
	print("")
	print("CHAPTER 2 BALANCE: %s" % ("all fights inside their bands" if _fails.is_empty() else "%d outside: %s" % [_fails.size(), str(_fails)]))
	quit(0 if _fails.is_empty() else 1)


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
			if s.phase == "replace":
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
