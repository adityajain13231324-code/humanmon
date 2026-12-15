extends SceneTree
## Balance check: plays every key Chapter 1 fight many times with different luck (seeds) and prints win rates.
## Run: "$G" --headless --path . -s res://tests/balance_check.gd
##
## The player side uses the engine's autopilot (BattleEngine.auto_action: guard a charged boss attack,
## otherwise the move that hurts most) plus up to 3 Small Potions when the Humanmon out is below half HP.
## The enemy uses its real AI. Luck (crits, rolls, misses, status) comes from each battle's seed.
##
## It only FAILS when a fight leaves the wide band below. The bands are guard rails against accidental big
## changes, not targets: never retune numbers just to fit them. See docs/IMPLEMENTATION_DECISIONS.md.

const SEEDS := 40
const POTIONS := 3
const POTION_BELOW := 0.5   # same rule as ChatGPT batch 1's balance run, so numbers compare
const STARTERS := ["iron_man", "captain_america", "thor"]

## name -> [lowest, highest] win rate in percent.
const BANDS := {
	# Sable's Ink Warden is an optional boss at Lv 12 (owner's choice, 2026-12-15; create_battle still weakens
	# it: 7/8 HP, 7/12 ATK), so a lone starter at Lv 11 should usually win. Flag it if it ever turns into a wall.
	"alone_vs_warden": [60, 100],
	"pair_vs_warden": [80, 100],     # a second Humanmon should make it close to safe
	"mara": [60, 100],               # an early optional trainer: winnable for every starter
	"kenji": [20, 100],              # Flash vs Iron Man is a known hard matchup (batch 1: 70%); just not hopeless
	"goku_spar": [0, 100],           # information only: the spar is a lesson, losing is allowed
	"kratos_pair": [20, 100],        # Kratos fights to 0 HP (owner, 2026-12-15): a Lv15 team should pass sometimes
	# Jun's first battle at the fork: two heroes, the lead beats your starter's Stone. Losing is allowed
	# (the story goes on either way), but a lone starter should still win it some of the time.
	"rival_jun_1": [15, 100],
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
		_fight("alone_vs_warden", "%s Lv11 alone vs Ink Warden Lv12" % st, {st: 11}, "boss", 12, {"sable_warden": true})
	for st: String in STARTERS:
		_fight("pair_vs_warden", "%s Lv11 + Spider-Man Lv10 vs Ink Warden Lv12" % st, {st: 11, "spider_man": 10}, "boss", 12, {"sable_warden": true})
	for st: String in STARTERS:
		_fight("mara", "%s Lv6 vs Mara (Captain America Lv6)" % st, {st: 6}, "route1_mara", 6)
		_fight("kenji", "%s Lv7 vs Kenji (Flash Lv7)" % st, {st: 7}, "route1_kenji", 7)
	for st: String in STARTERS:
		_fight("goku_spar", "%s Lv7 vs Goku's spar (Lv%d)" % [st, BattleEngine.ROUTE1_SPAR_LEVEL], {st: 7}, BattleEngine.ROUTE1_SPAR, BattleEngine.ROUTE1_SPAR_LEVEL)
	for st: String in STARTERS:
		_fight("rival_jun_1", "%s Lv7 alone vs Rival Jun (2 heroes Lv%d)" % [st, RivalScenes.LEVEL], {st: 7}, RivalScenes.encounter_for({"starter": st}), RivalScenes.LEVEL)
	for st: String in STARTERS:
		_fight("kratos_pair", "%s Lv15 + Spider-Man Lv13 vs Kratos Lv30 (trust, to 0 HP)" % st, {st: 15, "spider_man": 13}, "pedestal_kratos", 30, {"trust": true})
	for st: String in STARTERS:
		_fight("", "%s Lv12 alone vs Kaito (Batman Lv12)" % st, {st: 12}, "kogane_kaito", 12)
		_fight("", "%s Lv12 + Spider-Man Lv10 vs Kaito (Lv12)" % st, {st: 12, "spider_man": 10}, "kogane_kaito", 12)
	for st: String in STARTERS:
		_fight("", "%s Lv11 vs Dojo Aki (Black Widow Lv11)" % st, {st: 11}, "kogane_dojo_aki", 11)
		_fight("", "%s Lv12 vs Dojo Jo (Rock Lee Lv12)" % st, {st: 12}, "kogane_dojo_jo", 12)
	# The Pagoda guardians one at a time, at full HP. The climb itself carries damage from floor to floor; its
	# levels were tuned with a whole-climb simulation (docs/IMPLEMENTATION_DECISIONS.md, "Pagoda balance").
	for f: Dictionary in Pagoda.FLOORS:
		for st: String in STARTERS:
			_fight("", "%s13+Spidey11+Naruto11 vs %s Lv%d" % [st, f["hero"], f["level"]],
					{st: 13, "spider_man": 11, "naruto": 11}, "pagoda_" + str(f["hero"]), int(f["level"]), {"guardian": true})
	for hero: String in ["naruto", "sasuke", "kakashi", "itachi", "madara", "minato", "rock_lee", "gaara"]:
		for st: String in STARTERS:
			_fight("", "%s Lv10 vs wild %s Lv11" % [st, hero], {st: 10}, "wild", 11, {"wild": hero})
	print("")
	print("BALANCE CHECK (%d seeds each, autopilot + %d Small Potions)" % [SEEDS, POTIONS])
	print("%-58s %6s  %-9s %s" % ["fight", "wins", "band", "avg turns"])
	for r: Dictionary in _rows:
		var band: Array = BANDS.get(r["band"], [])
		var label := "info only" if band.is_empty() else "%d-%d%%" % [band[0], band[1]]
		print("%-58s %5d%%  %-9s  %5.1f%s" % [r["name"], r["rate"], label, r["turns"], "" if r["ok"] else "   <-- OUT OF BAND"])
	print("")
	if _fails.is_empty():
		print("BALANCE: all %d fights inside their bands" % (BANDS.size() * STARTERS.size()))
	else:
		print("BALANCE: %d fight(s) outside their bands:" % _fails.size())
		for f in _fails:
			print("  - " + f)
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
		_fails.append("%s: %d%% wins, band %d-%d%%" % [name, rate, b[0], b[1]])


## The autopilot, plus a Small Potion on the Humanmon out when it's low (never into a charged boss hit).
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
