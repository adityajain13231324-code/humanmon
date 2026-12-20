class_name AvatarPainter
extends RefCounted
## Paints a Custom Hero (AvatarLook) from the layered parts in assets/avatar/.
##
## Each part picture has grey panels, one per color channel, then a panel of fixed colors
## (tools/avatar_kit.py). Painting = recolor each grey panel with the look's color, add a 1px outline
## around the part (like tools/make_people.py), then stack the parts by "z". tools/preview_avatar.py
## does exactly the same in Python.
##
## Views: "walk" (96x192 map sheet, same layout as assets/overworld/people/player.png),
## "portrait" (64x64 dialogue face) and "summon" (640x160: four 160x160 frames from behind, raising
## the gauntlet, like assets/battle/trainers/player_summon.png).
##
## `active` is the look of the story being played. Empty = the usual hero, and every helper below
## then returns the original pictures, so a story without a Custom Hero is exactly as before.

const DIR := "res://assets/avatar/"
const CELL := {"walk": Vector2i(32, 48), "portrait": Vector2i(64, 64), "summon": Vector2i(80, 80)}
const CACHE_MAX := 40
const PLAYER_WALK := "res://assets/overworld/people/player.png"
const PLAYER_PLAIN := "res://assets/overworld/people/player_plain.png"
const PLAYER_SUMMON := "res://assets/battle/trainers/player_summon.png"

static var active: Dictionary = {}

static var _parts: Dictionary = {}      # file -> {w, h, chans: [[idx, grey]...], fix: [idx, rgba]}
static var _tex: Dictionary = {}        # key -> ImageTexture
static var _order: Array = []           # cache keys, oldest first


## Sets (or clears, with {}) the look used by the player's sprite, face and battle intro.
static func set_active(look: Variant) -> void:
	if typeof(look) != TYPE_DICTIONARY or (look as Dictionary).is_empty():
		active = {}
	else:
		active = AvatarLook.clean(look)


static func has_custom() -> bool:
	return not active.is_empty()


## The player's map sheet (3x4 frames of 32x48). plain = without the gauntlet (the opening scenes).
static func player_walk(plain := false) -> Texture2D:
	if active.is_empty():
		return load(PLAYER_PLAIN if plain else PLAYER_WALK)
	return texture(active, "walk", plain)


## The player's dialogue face, or null for the usual hero (the dialogue box then uses assets/portraits).
## tag: "" or "startled".
static func player_portrait(tag := "") -> Texture2D:
	if active.is_empty():
		return null
	return texture(active, "portrait", false, "startled" if tag == "startled" else "")


## The battle intro strip (4 frames of 160x160), or null when the picture is missing.
static func player_summon() -> Texture2D:
	if active.is_empty():
		return load(PLAYER_SUMMON) if ResourceLoader.exists(PLAYER_SUMMON) else null
	return texture(active, "summon")


static func texture(look: Dictionary, view: String, plain := false, expression := "") -> ImageTexture:
	var k := "%s|%s|%s|%s" % [view, plain, expression, AvatarLook.key(look)]
	if _tex.has(k):
		_order.erase(k)
		_order.append(k)
		return _tex[k]
	var tex := ImageTexture.create_from_image(compose(look, view, plain, expression))
	_tex[k] = tex
	_order.append(k)
	while _order.size() > CACHE_MAX:
		_tex.erase(_order.pop_front())
	return tex


## The parts of a look for one view, bottom first.
static func parts_for(look: Dictionary, view: String, plain := false, expression := "") -> Array:
	var out := []
	var build := str(look.get("build", "average"))
	for p: Dictionary in AvatarLook.manifest().get("parts", []):
		if str(p.get("view", "")) != view:
			continue
		var b := str(p.get("build", ""))
		if b != "" and b != build:
			continue
		var s := str(p.get("slot", ""))
		var ok := false
		if s == "body":
			ok = true
		elif s == "gauntlet":
			ok = not plain
		else:
			var want := str(look.get(s, ""))
			if expression == "startled" and s == "eyes":
				want = "wide"
			elif expression == "startled" and s == "mouth":
				want = "open"
			ok = str(p.get("option", "")) == want
		if ok:
			out.append(p)
	# parts.json lists the parts bottom first (z order), so `out` is already in drawing order
	return out


static func compose(look: Dictionary, view: String, plain := false, expression := "") -> Image:
	var size: Array = (AvatarLook.manifest().get("views", {}) as Dictionary).get(view, [32, 32])
	var w := int(size[0])
	var h := int(size[1])
	var cell: Vector2i = CELL.get(view, Vector2i(w, h))
	var out := PackedByteArray()
	out.resize(w * h * 4)
	out.fill(0)
	for p: Dictionary in parts_for(look, view, plain, expression):
		var part := _part(str(p["file"]), w, h, (p.get("channels", []) as Array).size(), bool(p.get("fixed", false)))
		if part.is_empty():
			continue
		var mask := PackedByteArray()
		mask.resize(w * h)
		mask.fill(0)
		var chans: Array = p.get("channels", [])
		var layer_idx := PackedInt32Array()
		var layer_rgba := PackedByteArray()
		for k: int in chans.size():
			var c := AvatarLook.color(look, str(chans[k]))
			var cr := c.r8
			var cg := c.g8
			var cb := c.b8
			var panel: Array = (part["chans"] as Array)[k]
			var ids: PackedInt32Array = panel[0]
			var greys: PackedByteArray = panel[1]
			for n: int in ids.size():
				var i := ids[n]
				var g := greys[n]
				var rgb := _recolor(g, cr, cg, cb)
				layer_idx.append(i)
				layer_rgba.append(rgb.x)
				layer_rgba.append(rgb.y)
				layer_rgba.append(rgb.z)
				layer_rgba.append(255)
				mask[i] = 1
		var fix: Array = part["fix"]
		if not fix.is_empty():
			var fids: PackedInt32Array = fix[0]
			var frgba: PackedByteArray = fix[1]
			for n: int in fids.size():
				var i := fids[n]
				layer_idx.append(i)
				for q in 4:
					layer_rgba.append(frgba[n * 4 + q])
				mask[i] = 1
		# the outline ring: empty pixels next to the part, inside the same frame
		var oc: Variant = p.get("outline")
		if typeof(oc) == TYPE_STRING and str(oc) != "":
			var ocol: Color
			if str(oc).begins_with("#"):
				ocol = Color.html(str(oc))
			else:
				ocol = outline_color(AvatarLook.color(look, str(oc)))
			var o := Vector3i(ocol.r8, ocol.g8, ocol.b8)
			var outside_only := str(p.get("outline_mode", "")) == "outside"   # hair: no line across the face
			for i: int in layer_idx:
				var x := i % w
				var y := i / w
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nx := x + d.x
					var ny := y + d.y
					if nx < 0 or ny < 0 or nx >= w or ny >= h:
						continue
					if nx / cell.x != x / cell.x or ny / cell.y != y / cell.y:
						continue
					var j := ny * w + nx
					if mask[j] == 0 and not (outside_only and out[j * 4 + 3] != 0):
						mask[j] = 2
						out[j * 4] = o.x
						out[j * 4 + 1] = o.y
						out[j * 4 + 2] = o.z
						out[j * 4 + 3] = 255
		for n: int in layer_idx.size():
			var i := layer_idx[n]
			var a := layer_rgba[n * 4 + 3]
			if a == 0:
				continue
			out[i * 4] = layer_rgba[n * 4]
			out[i * 4 + 1] = layer_rgba[n * 4 + 1]
			out[i * 4 + 2] = layer_rgba[n * 4 + 2]
			out[i * 4 + 3] = 255
	var img := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, out)
	if view == "summon":
		img.resize(w * 2, h * 2, Image.INTERPOLATE_NEAREST)
	return img


## Grey 128 = the color; darker greys darken it, lighter ones move it towards white (pixelart.shade).
static func _recolor(g: int, r: int, gg: int, b: int) -> Vector3i:
	if g <= 128:
		var f := g / 128.0
		return Vector3i(int(r * f), int(gg * f), int(b * f))
	var t := (g - 128) / 127.0
	return Vector3i(int(r + (255 - r) * t), int(gg + (255 - gg) * t), int(b + (255 - b) * t))


## The dark, slightly blue outline of a part (tools/make_people.py oc()).
static func outline_color(c: Color) -> Color:
	var d := Vector3i(int(c.r8 * 0.35), int(c.g8 * 0.35), int(c.b8 * 0.35))
	var ink := Vector3i(0x28, 0x20, 0x38)
	return Color8(int(d.x + (ink.x - d.x) * 0.45), int(d.y + (ink.y - d.y) * 0.45), int(d.z + (ink.z - d.z) * 0.45))


## Reads a part picture once and keeps only its inked pixels.
static func _part(file: String, w: int, h: int, nchan: int, has_fix: bool) -> Dictionary:
	if _parts.has(file):
		return _parts[file]
	var path := DIR + file
	if not ResourceLoader.exists(path):
		push_warning("Custom Hero part missing: " + path)
		_parts[file] = {}
		return {}
	var tex: Texture2D = load(path)
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var iw := img.get_width()
	var data := img.get_data()
	var chans := []
	for k: int in nchan:
		var ids := PackedInt32Array()
		var greys := PackedByteArray()
		for y: int in h:
			for x: int in w:
				var s := (y * iw + k * w + x) * 4
				if data[s + 3] > 0:
					ids.append(y * w + x)
					greys.append(data[s])
		chans.append([ids, greys])
	var fix := []
	if has_fix:
		var ids := PackedInt32Array()
		var rgba := PackedByteArray()
		for y: int in h:
			for x: int in w:
				var s := (y * iw + nchan * w + x) * 4
				if data[s + 3] > 0:
					ids.append(y * w + x)
					for q in 4:
						rgba.append(data[s + q])
		fix = [ids, rgba]
	var part := {"chans": chans, "fix": fix}
	_parts[file] = part
	return part
