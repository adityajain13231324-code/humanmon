extends SceneTree
## Chapter 4 balance: plays Chapter 4's fights many times with different luck (seeds) and prints win rates, and checks
## the Lantern Warden's own rules first.
##   "$G" --headless --path . -s res://tests/chapter4_balance.gd
##
## Same player as tests/chapter3_balance.gd: the engine's autopilot (guard a charged boss, otherwise the move that
## hurts most) plus up to 3 Small Potions when a hero is below half HP. The enemy uses its real AI.
##
## Teams (docs/CHAPTER4.md): the plan's usual team at the Warden is the starter Lv 30, a tank Lv 30 (Swamp Thing, once
## his art is in; Kratos stands in) and three heroes at Lv 27 to 28; it should win about 85 to 90% of the time. It
## fails only when a fight leaves its wide band, a guard rail against accidental big changes.

const SEEDS := 40
const POTIONS := 3
const POTION_BELOW := 0.5
const STARTERS := ["iron_man", "captain_america", "thor"]
var WARDEN := int(OS.get_environment("WARDEN")) if OS.get_environment("WARDEN") != "" else 34

const BANDS := {
	"trainers": [45, 100],
	"optional": [35, 100],       # Ottilie stands off the path on her lookout: a harder fight for some starters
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
		var arrive := {st: 26, "kratos": 27, "dio_brando": 25, "spider_man": 24, "black_widow": 24}
		_fight("trainers", "%s arriving team vs Tam (2 heroes Lv26)" % st, arrive, "mire_tam", 26)
		_fight("optional", "%s arriving team vs Ottilie (3 heroes Lv25)" % st, arrive, "mire_ottilie", 25)
		var mid := {st: 28, "kratos": 29, "dio_brando": 27, "spider_man": 26, "black_widow": 26}
		_fight("jun", "%s team vs Jun on the lagoon (4 heroes Lv27)" % st, mid, "lagoon_jun", 27)
		var deep := {st: 29, "kratos": 30, "dio_brando": 28, "spider_man": 27, "black_widow": 27}
		_fight("trainers", "%s team vs Fog Hermit Ivo (3 heroes Lv28)" % st, deep, "mg_ivo", 28)
		_fight("trainers", "%s team vs the Glass Duo (double, 4 heroes Lv28)" % st, deep, "mh_glass_duo", 28)
	for st: String in STARTERS:
		var usual := {st: 30, "kratos": 30, "dio_brando": 28, "spider_man": 27, "black_widow": 27}
		_fight("warden_rushed", "RUSHED %s Lv27 + Kratos 28 + Dio 26 vs Lantern Warden Lv%d" % [st, WARDEN], {st: 27, "kratos": 28, "dio_brando": 26}, "lantern_warden", WARDEN)
		_fight("warden_usual", "USUAL %s Lv30 + Kratos 30 + 3x Lv27-28 vs Warden" % st, usual, "lantern_warden", WARDEN)
		_fight("warden_ready", "READY %s Lv32 + Kratos 32 + 3x Lv30 vs Warden" % st,
				{st: 32, "kratos": 32, "dio_brando": 30, "spider_man": 30, "black_widow": 30}, "lantern_warden", WARDEN)
	print("")
	print("CHAPTER 4 BALANCE (%d seeds each, autopilot + %d Small Potions)" % [SEEDS, POTIONS])
	print("%-66s %6s  %-9s %s" % ["fight", "wins", "band", "avg turns"])
	for r: Dictionary in _rows:
		var band: Array = BANDS.get(r["band"], [])
		var label := "info only" if band.is_empty() else "%d-%d%%" % [band[0], band[1]]
		print("%-66s %5d%%  %-9s  %5.1f%s" % [r["name"], r["rate"], label, r["turns"], "" if r["ok"] else "   <-- OUT OF BAND"])
	print("")
	print("CHAPTER 4 BALANCE: %s" % ("all fights inside their bands" if _fails.is_empty() else "%d outside: %s" % [_fails.size(), str(_fails)]))
	quit(0 if _fails.is_empty() else 1)


## The Lantern Warden (docs/CHAPTER4.md): a glass Reflection of your lead two levels lower, Lantern Draw every 4th turn
## (GUARD keeps your light), a second Reflection drawn from whoever leads when the first falls, and every 3rd turn once
## its glass cracks.
func _warden_rules() -> void:
	var made := BattleEngine.create_battle(_db, ["thor", "kratos"], "lantern_warden", {"levels": {"thor": 30, "kratos": 31}, "enemy_level": 34, "seed": 7})
	var s: BattleState = made["state"]
	if s == null:
		_fails.append("warden: battle could not start %s" % str(made["errors"]))
		return
	var ref := DoubleBattle.in_slot(s, 1, 1)
	if not (s.double and ref != null and ref.glass and ref.def.id == "thor" and ref.def.name == "Glass Thor" and ref.level == 28):
		_fails.append("warden: the Reflection should be a glass Thor, Lv 28")
	var warden := DoubleBattle.in_slot(s, 1, 0)
	# Lantern Draw: no GUARD, the light goes and the Warden heals
	var hero := DoubleBattle.in_slot(s, 0, 0)
	hero.ultimate_meter = 60
	warden.hp = warden.max_hp / 2 + 5
	var before := warden.hp
	var ev: Array = []
	warden.charging = true
	LanternReflection.draw(s, warden, hero, ev)
	if hero.ultimate_meter != 0 or warden.hp <= before or warden.charging:
		_fails.append("warden: Lantern Draw should take the light and heal the Warden")
	# with GUARD the hero keeps it
	hero.ultimate_meter = 60
	hero.guarding = true
	before = warden.hp
	LanternReflection.draw(s, warden, hero, ev)
	if hero.ultimate_meter != 60 or warden.hp != before:
		_fails.append("warden: GUARD should keep your light")
	hero.guarding = false
	# the cadence: every 4th turn, every 3rd once cracked
	DoubleBattle.focus(s, warden, hero)
	warden.charging = false
	s.turn = 4
	var four := str(BattleEngine.enemy_action(s).get("kind", "")) == "charge"
	s.turn = 3
	var three_whole := str(BattleEngine.enemy_action(s).get("kind", "")) == "charge"
	warden.phases_used.append(50)
	var three_cracked := str(BattleEngine.enemy_action(s).get("kind", "")) == "charge"
	if not four or three_whole or not three_cracked:
		_fails.append("warden: Lantern Draw should come every 4th turn, every 3rd once cracked (%s %s %s)" % [four, three_whole, three_cracked])
	# the second Reflection: drawn from whoever leads now
	s.slots[0][0] = 1   # Kratos leads now
	s.slots[0][1] = 0
	ref.hp = 0
	ev.clear()
	DoubleBattle._after_attacks(s, ev)
	var second := DoubleBattle.in_slot(s, 1, 1)
	if second == null or not second.glass or second.def.id != "kratos" or second.level != 29:
		_fails.append("warden: the second Reflection should be drawn from Kratos, who leads now")
	print("warden rules: reflection=%s draw ok, cadence=%s/%s/%s, second=%s" % [ref.def.name, four, three_whole, three_cracked,
			second.def.name if second != null else "none"])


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
