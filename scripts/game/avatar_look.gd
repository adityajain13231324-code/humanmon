class_name AvatarLook
extends RefCounted
## A Custom Hero's look: one part per slot (hair, eyes, top...) and a color per channel.
##
## The parts and their names live in assets/avatar/parts.json (made by tools/make_avatar_parts.py).
## A look is plain JSON (strings only), for example
##   {"v": 1, "build": "average", "hair": "spiky", ..., "colors": {"skin": "f8d0a8", "hair": "6a4028", ...}}
## It is saved in the story as story["avatar"] and only changes how the player looks, nothing else.
## The same dictionary can be sent to another player as it is (to_wire / from_wire); clean() makes any
## received or loaded look safe, so a broken or hostile one can never crash the game.

const MANIFEST := "res://assets/avatar/parts.json"
const VERSION := 1
const MAX_WIRE := 2048

static var _man: Dictionary = {}


static func manifest() -> Dictionary:
	if _man.is_empty():
		var f := FileAccess.open(MANIFEST, FileAccess.READ)
		if f != null:
			var d: Variant = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_man = d
	return _man


## [{id, name, options: [{id, name}], colors: [channel...]}] in the creator's order.
static func slots() -> Array:
	return manifest().get("slots", [])


static func slot(slot_id: String) -> Dictionary:
	for s: Dictionary in slots():
		if str(s.get("id", "")) == slot_id:
			return s
	return {}


static func option_ids(slot_id: String) -> Array:
	var out := []
	for o: Dictionary in slot(slot_id).get("options", []):
		out.append(str(o.get("id", "")))
	return out


static func option_name(slot_id: String, option_id: String) -> String:
	for o: Dictionary in slot(slot_id).get("options", []):
		if str(o.get("id", "")) == option_id:
			return str(o.get("name", option_id))
	return option_id


static func channels() -> Array:
	return manifest().get("channels", [])


static func channel_name(ch: String) -> String:
	return str((manifest().get("color_names", {}) as Dictionary).get(ch, ch.capitalize()))


## Ready-made colors for a channel (skin, hair and eyes have their own; clothes share one set).
static func presets(ch: String) -> Array:
	var p: Dictionary = manifest().get("presets", {})
	if p.has(ch):
		return p[ch]
	if ch == "hair2":
		return p.get("hair", [])
	return p.get("cloth", [])


## The usual hero: spiky brown hair, blue hoodie, red sneakers.
static func default_look() -> Dictionary:
	var d: Dictionary = (manifest().get("default", {}) as Dictionary).duplicate(true)
	d["v"] = VERSION
	return d


static func is_hex(s: Variant) -> bool:
	if typeof(s) != TYPE_STRING or (s as String).length() != 6:
		return false
	return (s as String).is_valid_hex_number(false)


## A safe copy: unknown slots, parts and colors are replaced by the usual hero's. {} for non-dictionaries.
static func clean(data: Variant) -> Dictionary:
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	var src: Dictionary = data
	var out := default_look()
	for s: Dictionary in slots():
		var id := str(s.get("id", ""))
		var v: Variant = src.get(id)
		if typeof(v) == TYPE_STRING and option_ids(id).has(v):
			out[id] = v
	var cols: Variant = src.get("colors")
	if typeof(cols) == TYPE_DICTIONARY:
		for ch in channels():
			var c: Variant = (cols as Dictionary).get(ch)
			if is_hex(c):
				(out["colors"] as Dictionary)[ch] = (c as String).to_lower()
	return out


static func color(look: Dictionary, ch: String) -> Color:
	var c: Variant = (look.get("colors", {}) as Dictionary).get(ch, "")
	if not is_hex(c):
		c = (default_look()["colors"] as Dictionary).get(ch, "808080")
	return Color.html(str(c))


static func set_color(look: Dictionary, ch: String, c: Color) -> void:
	(look.get_or_add("colors", {}) as Dictionary)[ch] = c.to_html(false).to_lower()


## Steps a slot to the next (dir 1) or previous (dir -1) part.
static func cycle(look: Dictionary, slot_id: String, dir: int) -> void:
	var ids := option_ids(slot_id)
	if ids.is_empty():
		return
	var i := ids.find(str(look.get(slot_id, ids[0])))
	look[slot_id] = ids[posmod(i + dir, ids.size())]


## A random hero, for the RANDOM button. Same seed, same hero.
static func random_look(rng: RandomNumberGenerator) -> Dictionary:
	var out := default_look()
	for s: Dictionary in slots():
		var ids := option_ids(str(s["id"]))
		if not ids.is_empty():
			out[s["id"]] = ids[rng.randi_range(0, ids.size() - 1)]
	# fewer odd faces: most random heroes keep a normal face
	if rng.randf() < 0.7:
		out["facial"] = "none"
	if rng.randf() < 0.6:
		out["glasses"] = "none"
	if rng.randf() < 0.5:
		out["acc"] = "none"
	if rng.randf() < 0.5:
		out["hat"] = "none"
	for ch in channels():
		var pool := presets(ch)
		if not pool.is_empty():
			(out["colors"] as Dictionary)[ch] = str(pool[rng.randi_range(0, pool.size() - 1)])
	return out


## The look as one short line of text, ready to send to another player (multiplayer, later).
static func to_wire(look: Dictionary) -> String:
	return JSON.stringify(clean(look), "", true)


## Reads what to_wire() made. Anything too long or not a look gives the usual hero.
static func from_wire(text: String) -> Dictionary:
	if text.length() > MAX_WIRE:
		return default_look()
	var d: Variant = JSON.parse_string(text)
	var out := clean(d)
	return out if not out.is_empty() else default_look()


## Same look -> same key (used for the picture cache).
static func key(look: Dictionary) -> String:
	return to_wire(look)
