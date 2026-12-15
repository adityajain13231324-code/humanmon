extends SceneTree
## Plays whole Pagoda climbs (scripts/game/pagoda.gd) many times and prints how far each kind of team gets.
## Information only, not part of tools/check_everything.py: run it after changing a guardian, a hero's numbers or
## the climb rules. It is how the guardian levels were chosen (docs/IMPLEMENTATION_DECISIONS.md, "The Pagoda Trial").
##   "$G" --headless --path . -s res://tests/pagoda_climb_sim.gd
## Try other levels without editing anything:  LEVELS=12,13,13,13,14,16 "$G" ...
## Like the real climb: damage carries from floor to floor, items used are gone, the tea after floor 5 heals once.
## The player side plays like a person would: switches to a hero who does well against this guardian, uses
## ULTIMATE when it's charged and TEAM-UP once, and a potion when the hero out is low. NAIVE=1 turns switching off.

const SEEDS := 40
const BAG := {"small_potion": 5, "big_potion": 1}
const TEAMS := {
	"one hero Lv13": {"iron_man": 13},
	"two heroes Lv12/10": {"iron_man": 12, "spider_man": 10},
	"three Lv13/11/11 (mind lead)": {"iron_man": 13, "spider_man": 11, "naruto": 11},
	"three Lv13/11/11 (soul lead)": {"captain_america": 13, "spider_man": 11, "kakashi": 11},
	"three Lv13/11/11 (power lead)": {"thor": 13, "spider_man": 11, "gaara": 11},
	"four Lv13/12/12/12": {"thor": 13, "spider_man": 12, "naruto": 12, "batman": 12},
	"four Lv15/13/13/13": {"iron_man": 15, "spider_man": 13, "naruto": 13, "batman": 13},
}

var _db: ContentDB
var _switching := OS.get_environment("NAIVE") == ""


func _initialize() -> void:
	_db = ContentDB.load_default()
	var levels := []
	for i in Pagoda.FLOORS.size():
		levels.append(_level(i))
	print("PAGODA CLIMBS (%d each), guardian levels %s, %s" % [SEEDS, str(levels), "switching" if _switching else "no switching"])
	for name: String in TEAMS:
		var team: Dictionary = TEAMS[name]
		var reached := [0, 0, 0, 0, 0, 0]
		var cleared := 0
		for seed in SEEDS:
			var hp := {}
			var bag := BAG.duplicate()
			var won_all := true
			for i in Pagoda.FLOORS.size():
				var f: Dictionary = Pagoda.FLOORS[i]
				var o := {"levels": team.duplicate(), "enemy_level": _level(i), "bag": bag.duplicate(), "hp": hp.duplicate(),
					"seed": 1000 + seed * 7919 + i * 31, "guardian": true, "story": true, "specials": ["scan", "ultimate", "teamup"]}
				var made := BattleEngine.create_battle(_db, team.keys(), "pagoda_" + str(f["hero"]), o)
				var s: BattleState = made["state"]
				if s == null:
					printerr("battle could not start: ", made["errors"])
					quit(1)
					return
				var guard := 0
				while s.result == "" and guard < 500:
					guard += 1
					if s.phase == "replace":
						BattleEngine.choose_replacement(s, _best(s, true))
					else:
						BattleEngine.take_turn(s, _act(s))
				if s.result != "victory":
					won_all = false
					break
				reached[i] += 1
				bag = {}
				for k in s.bag:
					if int(s.bag[k]) > 0:
						bag[k] = int(s.bag[k])
				for fi in s.teams[0]:
					hp[(fi as Fighter).def.id] = maxi(1, (fi as Fighter).hp)
				if i == Pagoda.HEAL_AFTER:
					hp = {}   # the keeper's tea
			if won_all:
				cleared += 1
		print("%-30s wins per floor %s   cleared %3d%%" % [name, str(reached), roundi(100.0 * cleared / SEEDS)])
	quit(0)


func _level(i: int) -> int:
	var e := OS.get_environment("LEVELS")
	return int(Pagoda.FLOORS[i]["level"]) if e == "" else int(e.split(",")[i])


func _act(s: BattleState) -> Dictionary:
	var me := s.fighter(0)
	if _switching:
		var b := _best(s, false)
		if b != me.index and _score(s, s.teams[0][b]) > _score(s, me) * 1.5:
			var sw := {"kind": "switch", "to": b}
			if BattleEngine.check_action(s, sw) == "":
				return sw
	for it in ["big_potion", "small_potion"]:
		if int(s.bag.get(it, 0)) > 0 and me.hp < me.max_hp * 0.4 and not s.fighter(1).charging:
			var use := {"kind": "item", "item": it, "target": me.index}
			if BattleEngine.check_action(s, use) == "":
				return use
	if BattleEngine.check_action(s, {"kind": "ultimate"}) == "":
		return {"kind": "ultimate"}
	var tu := BattleEngine.teamup_options(s)
	if not tu.is_empty() and s.fighter(1).hp > s.fighter(1).max_hp * 0.4:
		var t := {"kind": "teamup", "to": int(tu[0]["index"])}
		if BattleEngine.check_action(s, t) == "":
			return t
	var a := BattleEngine.auto_action(s)
	if str(a.get("kind", "")) == "move" and str(a.get("move", "")) == "":
		a["move"] = MoveDef.WILD_SWING
	return a


## How well a hero would do against the guardian out now: its best hit, times its HP, over the guardian's best hit.
func _score(s: BattleState, f: Fighter) -> float:
	var foe := s.fighter(1)
	var best := 0
	for mid in f.def.moves:
		best = maxi(best, int(BattleEngine.damage_against(s.content, f, mid, foe)["damage"]))
	var hurt := 0
	for mid in foe.def.moves:
		hurt = maxi(hurt, int(BattleEngine.damage_against(s.content, foe, mid, f)["damage"]))
	return float(best) * f.hp / maxf(1.0, float(hurt))


func _best(s: BattleState, other_than_active: bool) -> int:
	var bi := -1
	var bs := -1.0
	for f in s.teams[0]:
		var fi := f as Fighter
		if not fi.alive() or (other_than_active and fi.index == s.active[0]):
			continue
		var sc := _score(s, fi)
		if sc > bs:
			bs = sc
			bi = fi.index
	return bi if bi >= 0 else BattleEngine.auto_replacement(s)
