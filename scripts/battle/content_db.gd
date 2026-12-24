class_name ContentDB
extends RefCounted
## Loads and checks all JSON content. Never guesses missing data:
## every problem goes into `errors`, and the game shows them instead of starting.

const DEFAULT_FILES := [
	"res://data/moves/moves.json",
	"res://data/moves/team_ups.json",
	"res://data/moves/batmobile_arena_moves.json",
	"res://data/moves/shinobi_jutsu.json",
	"res://data/moves/new_heroes_moves.json",
	"res://data/moves/storm_god_moves.json",
	"res://data/moves/hero_specials.json",
	"res://data/moves/hero_new_moves.json",
	"res://data/characters/humanmons.json",
	"res://data/characters/batman_arena_variants.json",
	"res://data/characters/arena_alternate_looks.json",
	"res://data/characters/arena_guest_fighters.json",
	"res://data/characters/shinobi_fighters.json",
	"res://data/characters/new_heroes.json",
	"res://data/characters/enemies.json",
	"res://data/encounters/encounters.json",
	"res://data/items/items.json",
]
## Order of the six in the arena's team picker.
const PROTOTYPE_SIX := ["iron_man", "captain_america", "thor", "spider_man", "edward_elric", "flash"]
## Every playable hero in the arena list (the first six, then the newer models).
const ROSTER := ["iron_man", "captain_america", "thor", "spider_man", "edward_elric", "flash", "batman", "black_widow", "deadpool",
	"kratos", "aerith_gainsborough", "goku", "loki",
	"boba_fett", "darth_vader", "dio_brando", "hulk", "gojo_satoru",
	"batman_arkham", "miles_morales", "spider_man_2099", "joker", "superman",
	"naruto", "sasuke", "kakashi", "itachi", "madara", "minato", "rock_lee", "gaara",
	"luffy", "saitama", "wonder_woman", "sukuna", "levi_ackerman", "geralt", "master_chief", "tanjiro", "sung_jinwoo",
	"cloud_strife", "ryu", "dante", "wesker", "kazuya", "gon", "killua", "deku", "all_might", "asta", "bane", "harley_quinn", "vergil", "heihachi", "scorpion", "green_lantern", "black_adam", "lex_luthor", "sub_zero", "jotaro", "raiden", "chun_li", "lara_croft", "shao_kahn", "akuma"]

## The levels at which a hero's first, second and third SPECIAL MOVE unlock.
const ART_LEVELS := [8, 14, 26]
const SpecialArtStyles := preload("res://scripts/battle/special_art_styles.gd")

var moves: Dictionary = {}        # id -> MoveDef
var characters: Dictionary = {}   # id -> CharacterDef
var team_ups: Dictionary = {}
var encounters: Dictionary = {}   # id -> EncounterDef
var encounter_order: Array[String] = []
var items: Dictionary = {}        # id -> ItemDef
## SPECIAL MOVES (1 PP each, data/moves/hero_specials.json): hero id -> [move ids], unlocked at ART_LEVELS in order.
var hero_specials: Dictionary = {}
## The look of each special (style, colours, motif): move id -> Dictionary. See scripts/ui/special_art_fx.gd.
var art_recipes: Dictionary = {}
## New normal moves (data/moves/hero_new_moves.json): hero id -> [[move id, unlock level], ...]. They are
## merged into each hero's FIGHT list (sorted by level) once everything has loaded.
var hero_new_moves: Dictionary = {}
## How a move with no authored clip is staged (chor, colours, hits, shape): move id -> Dictionary.
## See scripts/ui/move_choreo.gd. Moves without a recipe use AttackStaging's guess from the id.
var stage_recipes: Dictionary = {}
## Transform forms: hero id -> {stats, aura, title, upgrade: {base move: powered-up move}, scale, ...}.
var hero_transforms: Dictionary = {}
## The bag the Test Arena gives you: item id -> how many.
var test_bag: Dictionary = {}
var errors: Array[String] = []


static func load_default() -> ContentDB:
	var db := ContentDB.new()
	db.load_files(DEFAULT_FILES)
	return db


func is_valid() -> bool:
	return errors.is_empty()


## Loads files, then optional inline blobs (used by tests), then checks everything once.
func load_files(paths: Array, extra_blobs: Array = []) -> void:
	for p in paths:
		_load_file(str(p))
	for i in extra_blobs.size():
		_ingest(extra_blobs[i], "inline[%d]" % i)
	_cross_check()


func _load_file(path: String) -> void:
	if not FileAccess.file_exists(path):
		errors.append("Content file not found: %s" % path)
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		errors.append("%s: JSON error on line %d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return
	if typeof(json.data) != TYPE_DICTIONARY:
		errors.append("%s: top level must be an object" % path)
		return
	_ingest(json.data, path)


static func teamup_key(a: String, b: String) -> String:
	return "%s|%s" % ([a, b] if a < b else [b, a])


func _read_team_ups(entries: Variant, source: String) -> void:
	if not entries is Array:
		errors.append("%s: team_ups must be an array" % source)
		return
	for entry in entries:
		if not entry is Dictionary or not entry.get("pair") is Array or entry["pair"].size() != 2 or not entry.get("name") is String or entry["name"].strip_edges().is_empty():
			errors.append("%s: each team-up needs two hero IDs and a name" % source)
			continue
		var pair: Array = entry["pair"]
		if not pair[0] is String or not pair[1] is String or pair[0].is_empty() or pair[1].is_empty() or pair[0] == pair[1]:
			errors.append("%s: a team-up needs two different hero IDs" % source)
			continue
		var key := teamup_key(pair[0], pair[1])
		if team_ups.has(key):
			errors.append("%s: duplicate team-up pair %s" % [source, key])
		else:
			team_ups[key] = entry["name"].strip_edges()


func _ingest(blob: Dictionary, source: String) -> void:
	if blob.has("team_ups"):
		_read_team_ups(blob["team_ups"], source)
	for d in blob.get("moves", []):
		var m := MoveDef.from_dict(d, errors, source)
		if m == null:
			continue
		if moves.has(m.id):
			errors.append("%s: duplicate move id '%s'" % [source, m.id])
		else:
			moves[m.id] = m
			if d.has("art"):
				art_recipes[m.id] = (d["art"] as Dictionary).duplicate(true) if d["art"] is Dictionary else {}
			if d.has("stage"):
				if d["stage"] is Dictionary:
					stage_recipes[m.id] = (d["stage"] as Dictionary).duplicate(true)
				else:
					errors.append("%s: move '%s' stage must be an object" % [source, m.id])
	for hid in blob.get("hero_moves", {}):
		var rows: Variant = blob["hero_moves"][hid]
		if not rows is Array:
			errors.append("%s: hero_moves '%s' must be a list" % [source, hid])
			continue
		hero_new_moves[str(hid)] = (rows as Array).duplicate(true)
	for hid in blob.get("hero_transforms", {}):
		var t: Variant = blob["hero_transforms"][hid]
		if not t is Dictionary:
			errors.append("%s: hero_transforms '%s' must be an object" % [source, hid])
			continue
		hero_transforms[str(hid)] = (t as Dictionary).duplicate(true)
	if blob.has("hero_specials"):
		var hs: Variant = blob["hero_specials"]
		if not hs is Dictionary:
			errors.append("%s: hero_specials must be an object" % source)
		else:
			for hid in hs:
				var ids: Array[String] = []
				for mid in hs[hid]:
					ids.append(str(mid))
				if hero_specials.has(hid):
					errors.append("%s: hero_specials lists '%s' twice" % [source, hid])
				hero_specials[str(hid)] = ids
	for d in blob.get("characters", []):
		var c := CharacterDef.from_dict(d, errors, source)
		if c == null:
			continue
		if characters.has(c.id):
			errors.append("%s: duplicate character id '%s'" % [source, c.id])
		else:
			characters[c.id] = c
	for d in blob.get("items", []):
		var it := ItemDef.from_dict(d, errors, source)
		if it == null:
			continue
		if items.has(it.id):
			errors.append("%s: duplicate item id '%s'" % [source, it.id])
		else:
			items[it.id] = it
	if blob.has("test_bag"):
		test_bag = (blob["test_bag"] as Dictionary).duplicate()
	for d in blob.get("encounters", []):
		var e := EncounterDef.from_dict(d, errors, source)
		if e == null:
			continue
		if encounters.has(e.id):
			errors.append("%s: duplicate encounter id '%s'" % [source, e.id])
		else:
			encounters[e.id] = e
			if not e.story_only:
				encounter_order.append(e.id)


func _cross_check() -> void:
	_merge_new_moves()
	_check_transforms()
	if not moves.has(MoveDef.WILD_SWING):
		errors.append("moves: the built-in move '%s' (used when every move is out of uses) is missing" % MoveDef.WILD_SWING)
	for cid in characters:
		var c: CharacterDef = characters[cid]
		for mid in c.moves + c.special_moves:
			if not moves.has(mid):
				errors.append("character '%s' uses unknown move '%s'" % [cid, mid])
			elif mid == MoveDef.WILD_SWING:
				errors.append("character '%s' cannot list '%s' as a normal move" % [cid, mid])
		if c.ultimate != "" and moves.has(c.ultimate) and (moves[c.ultimate] as MoveDef).heal > 0:
			errors.append("character '%s' ultimate needs to deal damage" % cid)
		if c.kind != "humanmon" and c.moves.size() > Progression.MOVE_SLOTS:
			errors.append("'%s' lists %d moves; enemies and bosses know at most %d" % [cid, c.moves.size(), Progression.MOVE_SLOTS])
		if c.charge_move != "" and not moves.has(c.charge_move):
			errors.append("boss '%s' has unknown charge_move '%s'" % [cid, c.charge_move])
	for hid in hero_specials:
		var ids: Array = hero_specials[hid]
		if not characters.has(hid) or (characters[hid] as CharacterDef).kind != "humanmon":
			errors.append("hero_specials uses unknown hero '%s'" % hid)
		if ids.size() > ART_LEVELS.size():
			errors.append("hero '%s' has more than %d SPECIAL MOVES" % [hid, ART_LEVELS.size()])
		for mid in ids:
			if not moves.has(mid):
				errors.append("hero '%s' SPECIAL MOVE '%s' is unknown" % [hid, mid])
			elif (moves[mid] as MoveDef).pp != 1:
				errors.append("SPECIAL MOVE '%s' must have pp 1" % mid)
			elif not art_recipes.has(mid):
				errors.append("SPECIAL MOVE '%s' needs an art recipe" % mid)
			elif not str((art_recipes[mid] as Dictionary).get("style", "")) in SpecialArtStyles.STYLES:
				errors.append("SPECIAL MOVE '%s' has an unknown style" % mid)
	for iid in test_bag:
		if not items.has(iid):
			errors.append("test_bag uses unknown item '%s'" % iid)
		elif int(test_bag[iid]) < 1:
			errors.append("test_bag: '%s' count must be 1 or more" % iid)
	for pair: String in team_ups:
		for id in pair.split("|"):
			if not characters.has(id) or (characters[id] as CharacterDef).kind != "humanmon":
				errors.append("team-up pair '%s' uses unknown Humanmon '%s'" % [pair, id])
	for eid in encounters:
		var e: EncounterDef = encounters[eid]
		var is_boss := func(id: String) -> bool: return characters.has(id) and (characters[id] as CharacterDef).kind == "boss"
		for phase: Dictionary in e.phases:
			# a phase names its boss ("enemy"), or every enemy in the fight must be a boss
			var who := str(phase.get("enemy", ""))
			if (who != "" and not is_boss.call(who)) or (who == "" and not e.enemy_ids.all(is_boss)):
				errors.append("encounter '%s' phases require boss fighters" % eid)
				break
		for phase: Dictionary in e.phases:
			if str(phase.get("enemy", "")) != "" and not e.enemy_ids.has(str(phase["enemy"])):
				errors.append("encounter '%s' has a phase for '%s', who isn't in it" % [eid, phase["enemy"]])
		for id in e.bag:
			if not items.has(id):
				errors.append("encounter '%s' bag uses unknown item '%s'" % [eid, id])
		for x in e.enemy_ids:
			if not characters.has(x):
				errors.append("encounter '%s' uses unknown enemy '%s'" % [eid, x])
			elif (characters[x] as CharacterDef).kind == "humanmon" and not e.story_only:
				errors.append("encounter '%s' lists Humanmon '%s' as an enemy" % [eid, x])


func get_move(id: String) -> MoveDef:
	if not moves.has(id):
		push_error("ContentDB: unknown move '%s'" % id)
		return null
	return moves[id]


func get_character(id: String) -> CharacterDef:
	if not characters.has(id):
		push_error("ContentDB: unknown character '%s'" % id)
		return null
	return characters[id]


func get_item(id: String) -> ItemDef:
	if not items.has(id):
		push_error("ContentDB: unknown item '%s'" % id)
		return null
	return items[id]


func get_encounter(id: String) -> EncounterDef:
	if not encounters.has(id):
		push_error("ContentDB: unknown encounter '%s'" % id)
		return null
	return encounters[id]


## A hero's SPECIAL MOVES (may be empty).
func specials_of(hero_id: String) -> Array:
	return hero_specials.get(hero_id, [])


static func art_level(i: int) -> int:
	return int(ART_LEVELS[clampi(i, 0, ART_LEVELS.size() - 1)])


## Adds every hero's new normal moves to its FIGHT list, then sorts the list by unlock level (stable, so
## moves that unlock together keep their order and the old Lv 1 moves stay first).
func _merge_new_moves() -> void:
	for hid in hero_new_moves:
		if not characters.has(hid) or (characters[hid] as CharacterDef).kind != "humanmon":
			errors.append("hero_moves uses unknown hero '%s'" % hid)
			continue
		var c: CharacterDef = characters[hid]
		if c.move_levels.size() != c.moves.size():
			errors.append("hero_moves: '%s' needs a level for each of its old moves" % hid)
			continue
		var rows: Array = []
		for i in c.moves.size():
			rows.append([c.moves[i], c.move_level(i), i])
		for row in hero_new_moves[hid]:
			if not row is Array or (row as Array).size() != 2:
				errors.append("hero_moves '%s': each entry is [move id, level]" % hid)
				continue
			var mid := str(row[0])
			var lv := int(row[1])
			if not moves.has(mid):
				errors.append("hero '%s' new move '%s' is unknown" % [hid, mid])
				continue
			if c.moves.has(mid):
				continue   # already merged (load_files ran twice)
			if lv < 1 or lv > 50:
				errors.append("hero '%s' new move '%s' level must be 1-50" % [hid, mid])
			if (moves[mid] as MoveDef).power <= 0 or not stage_recipes.has(mid):
				errors.append("hero '%s' new move '%s' needs power and a stage recipe" % [hid, mid])
			# The old moves keep their own order (some lists are not sorted by level);
			# a new move goes in front of the first old move learned later than it.
			var at := rows.size()
			for k in rows.size():
				if int(rows[k][1]) > lv:
					at = k
					break
			rows.insert(at, [mid, lv, -1])
		c.moves.clear()
		c.move_levels.clear()
		for r in rows:
			c.moves.append(str(r[0]))
			c.move_levels.append(int(r[1]))


func _check_transforms() -> void:
	for hid in hero_transforms:
		var t: Dictionary = hero_transforms[hid]
		if not characters.has(hid) or (characters[hid] as CharacterDef).transform_name == "":
			errors.append("hero_transforms: '%s' has no Transform" % hid)
			continue
		for stat in t.get("stats", {}):
			if not str(stat) in ["atk", "def", "spd"] or absi(int(t["stats"][stat])) > 2:
				errors.append("hero_transforms '%s': stats are atk, def or spd, -2 to 2" % hid)
		var up: Dictionary = t.get("upgrade", {})
		for base in up:
			if not (characters[hid] as CharacterDef).moves.has(str(base)):
				errors.append("hero_transforms '%s': upgrade from '%s', a move it doesn't have" % [hid, base])
			if not moves.has(str(up[base])):
				errors.append("hero_transforms '%s': upgrade to unknown move '%s'" % [hid, up[base]])


## The move a hero actually uses: the powered-up one when it is transformed and its form upgrades `mid`.
func form_move(hero_id: String, mid: String, transformed: bool) -> String:
	if not transformed:
		return mid
	return str((hero_transforms.get(hero_id, {}) as Dictionary).get("upgrade", {}).get(mid, mid))


func transform_of(hero_id: String) -> Dictionary:
	return hero_transforms.get(hero_id, {})
