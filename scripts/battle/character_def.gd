class_name CharacterDef
extends RefCounted
## A Humanmon or an enemy. Read-only after loading.

const KINDS := ["humanmon", "enemy", "boss"]

var id := ""
var name := ""
var kind := ""
var preview_only := false
var stone := ""
var hp := 0
var atk := 0
var def := 0
var spd := 0
var moves: Array[String] = []
var ultimate := ""
## Humanmons: the level each move unlocks at (same order as `moves`). Empty = all at level 1.
var move_levels: Array[int] = []
## Extra attacks listed under SPECIAL, never FIGHT. Progressive Humanmons use the parallel level list.
var special_moves: Array[String] = []
var special_move_levels: Array[int] = []
var special_group := ""
var description := ""
## Boss only: every `charge_every` turns it spends a turn gathering power, then uses `charge_move`.
var charge_move := ""
var charge_every := 0
## Boss only (the Lantern Warden): once a phase has hit, it charges every `charge_every_hurt` turns instead.
var charge_every_hurt := 0
## Boss only (the Clock Warden): every `rewind_every` turns, whatever damage it took that turn is wound back.
## The turn before, the battle warns you, so you can GUARD, heal or power up instead of wasting a big hit.
var rewind_every := 0
## The Iron Warden (Chapter 5): armour plates. While any are left, every hit on it does half; a Power hero's move,
## a Power move or any super-effective hit cracks one off (BattleEngine._use_move).
var plates := 0
## The Echo Warden (Chapter 6): it throws back the move your hero used last turn, and a move you use twice in a
## row only does half to it (BattleEngine.enemy_action, _use_move).
var echo := false
## The Unwritten (Chapter 7): the Stones it writes itself in, in order. It starts in the first; each of its encounter's
## phases that names a "shift" rewrites it into that Stone (BattleEngine._check_phases). Empty = it keeps `stone`.
var shifts: Array[String] = []
## The Unwritten (Chapter 7): every `fade_every` turns the Blank drains colour from your hero out (its Attack falls one
## stage). Switching out clears it, like every stage.
var fade_every := 0
## Optional boss words (the hidden Creator): what the battle says when it rewinds ("rewind_text"), the warning the turn
## before ("rewind_warn") and when it comes out ("arrival"). %s is the boss's name. Empty = the Clock Warden's words.
var rewind_text := ""
var rewind_warn := ""
var arrival := ""
## Art (optional; a placeholder box is drawn when empty).
## `sheet`: a 384x256 sprite sheet from the Arcade Sprite Studio (6 columns x 4 rows of 64x64:
## idle, attack, hurt, defeat), facing right. `sheet_transform`: the same layout for the Transform look.
var sheet := ""
var sheet_transform := ""
var field_sheet := ""  # optional 3×4 overworld look for roster preview
## SPECIAL -> Transform (Humanmons only). The name of the new form, e.g. "Symbiote Suit". Empty = can't transform.
var transform_name := ""


## A copy with another name (the hidden Creator's void form takes the player's name). Everything else is shared.
func renamed(new_name: String) -> CharacterDef:
	var c := CharacterDef.new()
	for prop in get_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var v: Variant = get(prop["name"])
			c.set(prop["name"], v.duplicate() if v is Array or v is Dictionary else v)
	c.name = new_name
	return c


## The level move number `i` unlocks at.
func move_level(i: int) -> int:
	return move_levels[i] if i < move_levels.size() else 1


func special_move_level(i: int) -> int:
	return special_move_levels[i] if i < special_move_levels.size() else 1


static func from_dict(d: Dictionary, errors: Array[String], source: String) -> CharacterDef:
	var c := CharacterDef.new()
	c.id = str(d.get("id", ""))
	var where := "%s: character '%s'" % [source, c.id]
	if c.id == "":
		errors.append("%s: a character is missing its id" % source)
		return null
	for f in ["name", "kind", "stone", "hp", "atk", "def", "spd", "moves"]:
		if not d.has(f):
			errors.append("%s is missing '%s'" % [where, f])
			return null
	c.name = str(d["name"])
	c.kind = str(d["kind"])
	c.preview_only = bool(d.get("preview_only", false))
	c.stone = str(d["stone"])
	c.hp = int(d["hp"])
	c.atk = int(d["atk"])
	c.def = int(d["def"])
	c.spd = int(d["spd"])
	for m in d["moves"]:
		c.moves.append(str(m))
	for lv in d.get("move_levels", []):
		c.move_levels.append(int(lv))
	for mid in d.get("special_moves", []):
		c.special_moves.append(str(mid))
	c.special_group = str(d.get("special_group", "batmobile" if c.id == "batman_arkham" else ""))
	if c.special_group not in ["", "batmobile", "jutsu"]:
		errors.append("%s has an unknown special_group" % where)
	if d.has("ultimate"):
		var signature: Variant = d["ultimate"]
		if not signature is String or not (c.moves.has(signature) or (c.special_group == "jutsu" and c.special_moves.has(signature))):
			errors.append("%s ultimate must name a regular move or a signature jutsu in its kit" % where)
		else:
			c.ultimate = signature
	for lv in d.get("special_move_levels", []):
		c.special_move_levels.append(int(lv))
	if not c.special_moves.is_empty():
		if c.kind != "humanmon" or c.special_moves.size() > 4:
			errors.append("%s: only Humanmons can list up to 4 Special moves" % where)
		var seen := {}
		for mid in c.special_moves:
			if seen.has(mid) or c.moves.has(mid):
				errors.append("%s: duplicate or regular move '%s' in special_moves" % [where, mid])
			seen[mid] = true
	if not c.special_move_levels.is_empty():
		if c.special_move_levels.size() != c.special_moves.size():
			errors.append("%s: one unlock level is required per Special move" % where)
		for lv in c.special_move_levels:
			if lv < 1 or lv > 50:
				errors.append("%s: Special move levels must be 1-50 (got %d)" % [where, lv])
	c.description = str(d.get("description", ""))
	c.charge_move = str(d.get("charge_move", ""))
	c.charge_every = int(d.get("charge_every", 0))
	c.charge_every_hurt = int(d.get("charge_every_hurt", 0))
	c.rewind_every = int(d.get("rewind_every", 0))
	c.plates = int(d.get("plates", 0))
	c.echo = bool(d.get("echo", false))
	c.fade_every = int(d.get("fade_every", 0))
	for s in d.get("shifts", []):
		c.shifts.append(str(s))
	if (not c.shifts.is_empty() or c.fade_every != 0) and c.kind != "boss":
		errors.append("%s: only bosses can shift Stones or fade" % where)
	for s in c.shifts:
		if not Stones.is_stone(s):
			errors.append("%s: unknown Stone '%s' in shifts" % [where, s])
	if c.fade_every != 0 and c.fade_every < 2:
		errors.append("%s: 'fade_every' must be 2 or more" % where)
	c.rewind_text = str(d.get("rewind_text", ""))
	c.rewind_warn = str(d.get("rewind_warn", ""))
	c.arrival = str(d.get("arrival", ""))
	if (c.rewind_text != "" or c.rewind_warn != "" or c.arrival != "") and c.kind != "boss":
		errors.append("%s: only bosses can have their own rewind or arrival words" % where)
	c.transform_name = str(d.get("transform_name", ""))
	if c.transform_name != "" and c.kind != "humanmon":
		errors.append("%s: only Humanmons can have a transform_name" % where)
	c.sheet = str(d.get("sheet", ""))
	c.sheet_transform = str(d.get("sheet_transform", ""))
	c.field_sheet = str(d.get("field_sheet", ""))
	for key in ["sheet", "sheet_transform", "field_sheet"]:
		var path := str(c.get(key))
		if path == "":
			continue
		if not path.begins_with("res://") or not path.ends_with(".png"):
			errors.append("%s: '%s' must be a res://...png path (got '%s')" % [where, key, path])
		elif not ResourceLoader.exists(path) and not WebDeferred.listed(path):   # the web build fetches some later
			errors.append("%s: '%s' file not found: %s" % [where, key, path])
	if not KINDS.has(c.kind):
		errors.append("%s has unknown kind '%s'" % [where, c.kind])
	if not Stones.is_stone(c.stone):
		errors.append("%s has unknown stone '%s'" % [where, c.stone])
	if c.hp < 1 or c.atk < 1 or c.def < 1 or c.spd < 1:
		errors.append("%s needs HP, ATK, DEF and SPD of at least 1" % where)
	if c.preview_only:
		if c.kind != "humanmon" or not c.moves.is_empty() or not c.special_moves.is_empty() or c.transform_name != "":
			errors.append("%s: preview-only Humanmons can't have a battle kit" % where)
	elif c.moves.is_empty() or c.moves.size() > 4:
		errors.append("%s must have 1-4 moves (has %d)" % [where, c.moves.size()])
	if not c.move_levels.is_empty():
		if c.move_levels.size() != c.moves.size():
			errors.append("%s: 'move_levels' needs one level per move (%d moves, %d levels)" % [where, c.moves.size(), c.move_levels.size()])
		elif not c.move_levels.has(1):
			errors.append("%s: at least one move must unlock at level 1" % where)
		for lv in c.move_levels:
			if lv < 1 or lv > 50:
				errors.append("%s: move levels must be 1-50 (got %d)" % [where, lv])
	if c.kind == "boss":
		if c.charge_move == "" or c.charge_every < 2:
			errors.append("%s is a boss: it needs 'charge_move' and 'charge_every' of 2 or more" % where)
	elif c.charge_move != "":
		errors.append("%s: only bosses can have a charge_move" % where)
	if (c.plates != 0 or c.echo) and c.kind != "boss":
		errors.append("%s: only bosses can have armour plates or echo" % where)
	if c.plates < 0 or c.plates > 6:
		errors.append("%s: 'plates' must be 0-6" % where)
	if c.rewind_every != 0 and (c.kind != "boss" or c.rewind_every < 2):
		errors.append("%s: only bosses can rewind, and 'rewind_every' must be 2 or more" % where)
	return c
