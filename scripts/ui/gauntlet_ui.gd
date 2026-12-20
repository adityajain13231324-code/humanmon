class_name GauntletUI
extends RefCounted
## The shared look of HUMANMON's menus: dark indigo plates with gold trim, cut gems in gold sockets,
## and the Gauntlet itself (six sockets = the six Humanmons you carry).
## Everything here draws onto any CanvasItem inside its _draw(), at 640x360.

const PLATE := Color("1d2136")
const PLATE_HI := Color("2b3150")
const PLATE_LO := Color("141727")
const GOLD := Color("e2b04a")
const GOLD_HI := Color("f8e09a")
const GOLD_LO := Color("8a5e1c")
const GOLD_INK := Color("3a2410")
const TEXT := Color("f4ecd8")
const TEXT_DIM := Color("a8a6b8")
const TEXT_DARK := Color("252234")
const SELECT_FILL := Color("34304e")
const SELECT_TEXT := Color("fff0bf")
const MENU_FADE := 0.15
const GOOD := Color("58d070")
const WARN := Color("f0c040")
const BAD := Color("f05a4a")
const XP := Color("58a8f0")

## The six command gems in battle (and their colours).
const CMD_COLORS := {
	"FIGHT": Color("e8483c"), "GUARD": Color("3c88e8"), "SPECIAL": Color("a050e0"),
	"TEAM": Color("3cb860"), "ITEMS": Color("f09430"), "YIELD": Color("c8ccd8"),
}


## Fades leave the actual controls in place, so their buttons work during opening.
static func menu_enter(menu: Control, main: Node) -> void:
	if bool((main.get("settings") as Dictionary).get("reduced_motion", false)):
		return
	menu.modulate.a = 0.0
	var opening := menu.create_tween()
	menu.set_meta("menu_open_tween", opening)
	opening.tween_property(menu, "modulate:a", 1.0, MENU_FADE)


## Let the next screen take input immediately while the old menu fades away.
static func menu_exit(menu: Control, main: Node) -> void:
	if bool((main.get("settings") as Dictionary).get("reduced_motion", false)):
		menu.hide()
		menu.get_parent().remove_child(menu)
		menu.queue_free()
		return
	if menu.has_meta("menu_open_tween"):
		var opening: Tween = menu.get_meta("menu_open_tween")
		if opening.is_valid():
			opening.kill()
	menu.process_mode = Node.PROCESS_MODE_DISABLED
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child: Control in menu.find_children("*", "Control", true, false):
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# A closing overlay no longer belongs to the old screen (or its input stack).
	var afterimage := Control.new()
	afterimage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	afterimage.z_index = 50
	main.add_child(afterimage)
	afterimage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.reparent(afterimage)
	var fade := afterimage.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade.tween_property(menu, "modulate:a", 0.0, MENU_FADE)
	fade.tween_callback(afterimage.queue_free)


static func font() -> Font:
	return ThemeDB.fallback_font


## A dark plate with a gold frame, rivets in the corners and a soft top light.
static func plate(ci: CanvasItem, r: Rect2, a := 1.0, glow := 0.0, rivets := true) -> void:
	if a <= 0.0:
		return
	var outer := r.grow(-1)
	var inner := r.grow(-3)
	var body := r.grow(-4)
	if a >= 1.0:
		# Fully opaque: paint only the parts of each layer that stay visible (the drop shadow outside the plate,
		# the gold rings around the body), so each pixel is painted once. Same picture, less work per frame.
		var shadow := Rect2(r.position + Vector2(3, 5), r.size)
		ci.draw_rect(Rect2(r.end.x, shadow.position.y, shadow.end.x - r.end.x, shadow.size.y), Color(0, 0, 0, 0.35))
		ci.draw_rect(Rect2(shadow.position.x, r.end.y, r.end.x - shadow.position.x, shadow.end.y - r.end.y), Color(0, 0, 0, 0.35))
		_ring(ci, r, outer, GOLD_INK)
		_ring(ci, outer, inner, GOLD_LO)
		ci.draw_rect(Rect2(outer.position, Vector2(outer.size.x, 1)), GOLD_HI)
		ci.draw_rect(Rect2(outer.position, Vector2(1, outer.size.y)), GOLD)
		_ring(ci, inner, body, GOLD_INK)
	else:
		ci.draw_rect(Rect2(r.position + Vector2(3, 5), r.size), Color(0, 0, 0, 0.35 * a))
		ci.draw_rect(r, Color(GOLD_INK, a))
		ci.draw_rect(outer, Color(GOLD_LO, a))
		ci.draw_rect(Rect2(outer.position, Vector2(outer.size.x, 1)), Color(GOLD_HI, a))
		ci.draw_rect(Rect2(outer.position, Vector2(1, outer.size.y)), Color(GOLD, a))
		ci.draw_rect(inner, Color(GOLD_INK, a))
	ci.draw_rect(body, Color(PLATE, a))
	# a gentle top light and a darker bottom
	ci.draw_rect(Rect2(body.position, Vector2(body.size.x, body.size.y * 0.45)), Color(PLATE_HI, 0.55 * a))
	ci.draw_rect(Rect2(body.position + Vector2(0, body.size.y - 3), Vector2(body.size.x, 3)), Color(PLATE_LO, a))
	ci.draw_rect(Rect2(body.position, Vector2(body.size.x, 1)), Color(1, 1, 1, 0.10 * a))
	if glow > 0.0:
		ci.draw_rect(r.grow(1), Color(GOLD_HI, 0.55 * glow * a), false, 2.0)
	if rivets and r.size.x > 40 and r.size.y > 30:
		var b := ShapeBatch.new()   # the 12 rivet circles in one draw call
		for p in [r.position + Vector2(8, 8), Vector2(r.end.x - 8, r.position.y + 8), Vector2(r.position.x + 8, r.end.y - 8), r.end - Vector2(8, 8)]:
			b.circle(p, 2.6, Color(GOLD_INK, a))
			b.circle(p, 2.0, Color(GOLD, a))
			b.circle(p + Vector2(-0.6, -0.6), 0.9, Color(GOLD_HI, a))
		b.flush(ci)


## The band between two rectangles (`outer` minus `inner`), as four non-overlapping strips.
static func _ring(ci: CanvasItem, outer: Rect2, inner: Rect2, col: Color) -> void:
	ci.draw_rect(Rect2(outer.position, Vector2(outer.size.x, inner.position.y - outer.position.y)), col)
	ci.draw_rect(Rect2(outer.position.x, inner.end.y, outer.size.x, outer.end.y - inner.end.y), col)
	ci.draw_rect(Rect2(outer.position.x, inner.position.y, inner.position.x - outer.position.x, inner.size.y), col)
	ci.draw_rect(Rect2(inner.end.x, inner.position.y, outer.end.x - inner.end.x, inner.size.y), col)


## Shared focus frame. The small moving chevron stays in the top-left gutter.
static func selection(ci: CanvasItem, r: Rect2, a := 1.0, t := 0.0, arrow := true) -> void:
	var k := 0.5 + 0.5 * sin(t * 5.0)
	ci.draw_rect(r, Color(GOLD.lerp(GOLD_HI, k), a), false, 2.0)
	if arrow:
		var p := (r.position + Vector2(3 + roundf(k), 3)).round()
		ci.draw_colored_polygon(PackedVector2Array([p, p + Vector2(4, 2), p + Vector2(0, 4)]), Color(SELECT_TEXT, a))


static func choice_text(selected: bool) -> Color:
	return SELECT_TEXT if selected else TEXT


## A dark card for lists and details inside a plate.
static func card(ci: CanvasItem, r: Rect2, sel := false, a := 1.0, t := 0.0, arrow := true) -> void:
	ci.draw_rect(Rect2(r.position + Vector2(2, 3), r.size), Color(0, 0, 0, 0.25 * a))
	var bg := SELECT_FILL if sel else Color("2a2f4a")
	ci.draw_rect(r, Color(bg, a))
	ci.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Color(1, 1, 1, 0.12 * a))
	if sel:
		selection(ci, r, a, t, arrow)
	else:
		ci.draw_rect(r, Color(Color("4a5070"), a), false, 1.0)


## A ribbon header: gold band with dark text.
static func ribbon(ci: CanvasItem, r: Rect2, text: String, size := 15, a := 1.0) -> void:
	var pts := PackedVector2Array([r.position + Vector2(10, 0), Vector2(r.end.x - 10, r.position.y), Vector2(r.end.x, r.position.y + r.size.y * 0.5),
		Vector2(r.end.x - 10, r.end.y), Vector2(r.position.x + 10, r.end.y), r.position + Vector2(0, r.size.y * 0.5)])
	ci.draw_colored_polygon(pts, Color(GOLD_INK, a))
	var inner := PackedVector2Array()
	var c := r.get_center()
	for p in pts:
		inner.append(c + (p - c) * Vector2((r.size.x - 4) / r.size.x, (r.size.y - 4) / r.size.y))
	ci.draw_colored_polygon(inner, Color(GOLD, a))
	ci.draw_rect(Rect2(r.position + Vector2(10, 2), Vector2(r.size.x - 20, 2)), Color(GOLD_HI, a))
	ci.draw_string(font(), Vector2(r.position.x, r.position.y + r.size.y * 0.5 + size * 0.36), text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, size, Color(GOLD_INK, a))


## Text with a dark drop shadow (reads on any background).
static func text(ci: CanvasItem, p: Vector2, s: String, size := 14, col := TEXT, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, a := 1.0) -> void:
	ci.draw_string(font(), p + Vector2(1, 1), s, align, width, size, Color(0, 0, 0, 0.55 * a * col.a))
	ci.draw_string(font(), p, s, align, width, size, Color(col, col.a * a))


## A cut gem (hexagon with facets). `lit` 0..1 adds a glow halo and a moving sparkle.
static func gem(ci: CanvasItem, c: Vector2, r: float, col: Color, lit := 0.0, t := 0.0, a := 1.0, empty := false) -> void:
	var b := ShapeBatch.new()   # the whole gem in one draw call (was up to 16)
	if empty:
		b.circle(c, r * 0.95, Color(PLATE_LO, a))
		b.circle(c + Vector2(0, r * 0.15), r * 0.75, Color(0, 0, 0, 0.4 * a))
		b.flush(ci)
		return
	if lit > 0.0:
		for i in 3:
			b.circle(c, r * (1.5 + i * 0.35), Color(col.lightened(0.2), 0.10 * lit * a))
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in 6:
		var ang := TAU * i / 6.0 - PI / 2.0
		outer.append(c + Vector2(cos(ang), sin(ang)) * r)
		inner.append(c + Vector2(cos(ang), sin(ang)) * r * 0.55 + Vector2(0, -r * 0.05))
	b.polygon(outer, Color(col.darkened(0.35), a))
	# facets: the top-left half is lighter
	for i in 6:
		var shade: float = [0.25, 0.05, -0.15, -0.25, -0.05, 0.15][i]
		var fc := col.lightened(shade) if shade > 0 else col.darkened(-shade)
		b.polygon(PackedVector2Array([outer[i], outer[(i + 1) % 6], inner[(i + 1) % 6], inner[i]]), Color(fc, a))
	b.polygon(inner, Color(col.lightened(0.18), a))
	b.polygon(PackedVector2Array([inner[5], inner[0], inner[1], c]), Color(col.lightened(0.45), a))
	b.circle(c + Vector2(-r * 0.25, -r * 0.3), r * 0.14, Color(1, 1, 1, 0.85 * a))
	if lit > 0.0:
		var k := fmod(t * 0.8, 1.0)
		var sp := c + Vector2(-r * 0.5 + r * k, -r * 0.45 + r * 0.9 * k)
		var s := r * 0.32 * sin(k * PI) * lit
		b.line(sp - Vector2(s, 0), sp + Vector2(s, 0), Color(1, 1, 1, a), 1.5)
		b.line(sp - Vector2(0, s), sp + Vector2(0, s), Color(1, 1, 1, a), 1.5)
	b.flush(ci)


## A gold ring setting for a gem.
static func socket(ci: CanvasItem, c: Vector2, r: float, a := 1.0) -> void:
	var b := ShapeBatch.new()   # the whole ring in one draw call (was 12)
	b.circle(c + Vector2(0, 2), r + 4, Color(0, 0, 0, 0.35 * a))
	b.circle(c, r + 4, Color(GOLD_INK, a))
	b.circle(c, r + 3, Color(GOLD_LO, a))
	b.arc(c, r + 2, PI * 1.05, PI * 1.95, 16, Color(GOLD_HI, a), 1.5)
	b.arc(c, r + 2, PI * 0.05, PI * 0.95, 16, Color(GOLD, a), 1.5)
	b.circle(c, r + 0.5, Color(GOLD_INK, a))
	for i in 6:
		var ang := TAU * i / 6.0 - PI / 2.0
		b.circle(c + Vector2(cos(ang), sin(ang)) * (r + 1), 1.6, Color(GOLD_HI, a))
	b.flush(ci)


## An HP / XP bar: dark well, a pale "ghost" that trails behind after damage, the coloured fill and a shine.
static func bar(ci: CanvasItem, r: Rect2, k: float, ghost := -1.0, fill := Color.TRANSPARENT, a := 1.0) -> void:
	k = clampf(k, 0.0, 1.0)
	if fill == Color.TRANSPARENT:
		fill = GOOD if k > 0.5 else (WARN if k > 0.2 else BAD)
	ci.draw_rect(r.grow(1), Color(GOLD_INK, a))
	ci.draw_rect(r, Color(PLATE_LO, a))
	var inner := r.grow(-1)
	if ghost > k:
		ci.draw_rect(Rect2(inner.position, Vector2(inner.size.x * clampf(ghost, 0.0, 1.0), inner.size.y)), Color(1, 0.95, 0.85, 0.85 * a))
	var w := inner.size.x * k
	if w > 0.0:
		ci.draw_rect(Rect2(inner.position, Vector2(w, inner.size.y)), Color(fill, a))
		ci.draw_rect(Rect2(inner.position, Vector2(w, maxf(1.0, inner.size.y * 0.35))), Color(1, 1, 1, 0.35 * a))
		ci.draw_rect(Rect2(inner.position + Vector2(0, inner.size.y - 1), Vector2(w, 1)), Color(fill.darkened(0.35), a))


## A small stone badge: a gem with the Stone's name next to it.
static func stone_badge(ci: CanvasItem, p: Vector2, stone: String, a := 1.0, size := 11) -> void:
	gem(ci, p + Vector2(6, 0), 6.0, Stones.color(stone), 0.0, 0.0, a)
	text(ci, p + Vector2(15, size * 0.38), Stones.display_name(stone).to_upper(), size, Stones.color(stone).lightened(0.35), HORIZONTAL_ALIGNMENT_LEFT, -1, a)


## Little item icons (drawn, no image files): potion bottles, an ether vial, a revive shard.
## Astra's pixel icons (assets/ui/icons/); the drawn ones below are the fallback.
const ICON_FILES := {"heal": "item_small_potion", "big_heal": "item_big_potion", "restore_uses": "item_ether",
	"revive": "item_revive_shard", "gauntlet": "item_gauntlet"}
static var _icons: Dictionary = {}


## The icon picture for an item kind ("heal", "big_heal", "restore_uses", "revive", "gauntlet") or "stone_<id>", or null.
static func icon_texture(kind: String) -> Texture2D:
	if not _icons.has(kind):
		var file := str(ICON_FILES.get(kind, kind))
		var path := "res://assets/ui/icons/%s.png" % file
		_icons[kind] = load(path) if ResourceLoader.exists(path) else null
	return _icons[kind]


static func item_icon(ci: CanvasItem, c: Vector2, kind: String, s := 1.0, a := 1.0) -> void:
	var tex := icon_texture(kind)
	if tex != null:
		var sz := Vector2(tex.get_size()) * maxf(1.0, roundf(s * 26.0 / tex.get_size().y))
		ci.draw_texture_rect(tex, Rect2((c - sz * 0.5).round(), sz), false, Color(1, 1, 1, a))
		return
	match kind:
		"heal", "big_heal":
			var col := Color("e8506a") if kind == "heal" else Color("f08a30")
			ci.draw_rect(Rect2(c + Vector2(-3, -12) * s, Vector2(6, 5) * s), Color("d8d0c0", a))
			ci.draw_rect(Rect2(c + Vector2(-4, -13) * s, Vector2(8, 2) * s), Color("8a6a4a", a))
			ci.draw_circle(c + Vector2(0, 2) * s, 9 * s, Color(GOLD_INK, a))
			ci.draw_circle(c + Vector2(0, 2) * s, 8 * s, Color("e8f4fa", a))
			ci.draw_circle(c + Vector2(0, 4) * s, 6.5 * s, Color(col, a))
			ci.draw_circle(c + Vector2(-3, -1) * s, 2 * s, Color(1, 1, 1, 0.8 * a))
		"restore_uses":
			ci.draw_rect(Rect2(c + Vector2(-4, -12) * s, Vector2(8, 22) * s), Color(GOLD_INK, a))
			ci.draw_rect(Rect2(c + Vector2(-3, -11) * s, Vector2(6, 20) * s), Color("e8f4fa", a))
			ci.draw_rect(Rect2(c + Vector2(-3, -3) * s, Vector2(6, 12) * s), Color("58a8f0", a))
			ci.draw_rect(Rect2(c + Vector2(-5, -14) * s, Vector2(10, 3) * s), Color("6a5a8a", a))
			ci.draw_rect(Rect2(c + Vector2(-2, -1) * s, Vector2(1.5, 8) * s), Color(1, 1, 1, 0.7 * a))
		"revive":
			var pts := PackedVector2Array([c + Vector2(0, -13) * s, c + Vector2(8, -2) * s, c + Vector2(3, 12) * s, c + Vector2(-5, 9) * s, c + Vector2(-8, -3) * s])
			ci.draw_colored_polygon(pts, Color(GOLD_INK, a))
			var inner := PackedVector2Array()
			for p in pts:
				inner.append(c + (p - c) * 0.82)
			ci.draw_colored_polygon(inner, Color("f0d050", a))
			ci.draw_colored_polygon(PackedVector2Array([inner[0], inner[1], c]), Color("fff4b0", a))
		_:
			ci.draw_circle(c, 8 * s, Color("a0a8b8", a))


## Where the six sockets sit on the Gauntlet drawn by `gauntlet()` (centre of the back of the hand, scale 1 = ~180px tall).
## Order: 0 = the big centre stone, 1..4 = the knuckles left to right, 5 = the thumb.
static func gauntlet_sockets(c: Vector2, s := 1.0) -> Array:
	if _hand_tex(s) != null:
		var k := _hand_k(s)
		var tl := c + Vector2(0, 18) * s - HAND_SOCKETS[0] * k
		var out := []
		for p in HAND_SOCKETS:
			out.append(tl + p * k)
		return out
	return [c + Vector2(0, 18) * s, c + Vector2(-33, -30) * s, c + Vector2(-11, -38) * s, c + Vector2(11, -38) * s,
		c + Vector2(33, -30) * s, c + Vector2(-56, 16) * s]


## The owner's Gemini gauntlet picture (240x320, pre-shrunk by tools/use_gemini_art.py into assets/ui/gauntlet/).
## Hole centres in that picture: 0 = big centre stone, 1..4 = knuckles left to right, 5 = the thumb.
const HAND_SOCKETS := [Vector2(138, 175), Vector2(95, 129), Vector2(127, 123), Vector2(160, 127), Vector2(190, 136), Vector2(52, 177)]
const HAND_HEIGHTS := [294, 263, 85]
const HAND_RIM := Color("07082a")
const HAND_NEIGHBORS := [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0),
	Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]
static var _hands: Dictionary = {}


## How much the 240x320 picture is scaled for gauntlet scale s (s = 1 is about 200 px tall, like the drawn one).
static func _hand_k(s: float) -> float:
	return 200.0 * s / 316.0


## The pre-shrunk picture closest to scale s (or null when the art isn't there: then the hand is drawn).
static func _hand_tex(s: float) -> Texture2D:
	var want := 320.0 * _hand_k(s)
	var best := 0
	for h in HAND_HEIGHTS:
		if best == 0 or absf(h - want) < absf(best - want):
			best = h
	if not _hands.has(best):
		var path := "res://assets/ui/gauntlet/hand_%d.png" % best
		var art := load(path) as Texture2D if ResourceLoader.exists(path) else null
		_hands[best] = _clean_hand_rim(art) if art != null else null
	return _hands[best]


## A few opaque blue-gray pixels from the cutout interrupt the dark outer rim.
## Paint only those that touch transparency, preserving the gold and the socket art.
static func _clean_hand_rim(art: Texture2D) -> Texture2D:
	var image := art.get_image()
	if image == null or image.is_empty():
		return art
	if image.is_compressed() and image.decompress() != OK:
		return art
	var bounds := Rect2i(Vector2i.ZERO, image.get_size())
	for y in bounds.size.y:
		for x in bounds.size.x:
			var color := image.get_pixel(x, y)
			if color.a == 0.0 or minf(color.r, color.g) < 0.09 or color.b < color.r or color.r > color.g + 0.035:
				continue
			var p := Vector2i(x, y)
			for step: Vector2i in HAND_NEIGHBORS:
				var near := p + step
				if not bounds.has_point(near) or image.get_pixelv(near).a == 0.0:
					image.set_pixelv(p, Color(HAND_RIM, color.a))
					break
	return ImageTexture.create_from_image(image)


## The Gauntlet with six sockets. `stones`: six colours (Color.TRANSPARENT = an empty socket). `sel`: the socket to highlight.
static func gauntlet(ci: CanvasItem, c: Vector2, s: float, stones: Array, sel := -1, t := 0.0, a := 1.0) -> void:
	var tex := _hand_tex(s)
	if tex == null:
		_gauntlet_drawn(ci, c, s, stones, sel, t, a)
		return
	var k := _hand_k(s)
	for i in 4:
		ci.draw_circle(c + Vector2(0, -10) * s, (110 - i * 18) * s, Color(GOLD_HI, 0.035 * a))
	var tl := c + Vector2(0, 18) * s - HAND_SOCKETS[0] * k
	ci.draw_texture_rect(tex, Rect2(tl.round(), (Vector2(240, 320) * k).round()), false, Color(1, 1, 1, a))
	var pos := gauntlet_sockets(c, s)
	for i in 6:
		var rad := (17.0 if i == 0 else 8.0) * k
		var col: Color = stones[i] if i < stones.size() else Color.TRANSPARENT
		var lit := 0.6 + 0.4 * sin(t * 4.0) if i == sel else 0.0
		if col.a <= 0.0:
			gem(ci, pos[i], rad, Color.WHITE, 0.0, t, a, true)
		else:
			gem(ci, pos[i], rad, col, maxf(lit, 0.25), t + i * 0.37, a)
		if i == sel:
			ci.draw_arc(pos[i], rad + 7 * s, 0, TAU, 24, Color(GOLD_HI, (0.5 + 0.5 * sin(t * 5.0)) * a), 2.0)


## The older gauntlet drawn with shapes (used only if the picture is missing).
static func _gauntlet_drawn(ci: CanvasItem, c: Vector2, s: float, stones: Array, sel := -1, t := 0.0, a := 1.0) -> void:
	var g_ink := Color(GOLD_INK, a)
	var g := Color(GOLD, a)
	var g_hi := Color(GOLD_HI, a)
	var g_lo := Color(GOLD_LO, a)
	# soft aura behind
	for i in 4:
		ci.draw_circle(c + Vector2(0, -10) * s, (110 - i * 18) * s, Color(GOLD_HI, 0.035 * a))
	# cuff
	var cuff := PackedVector2Array([c + Vector2(-46, 52) * s, c + Vector2(46, 52) * s, c + Vector2(54, 104) * s, c + Vector2(-54, 104) * s])
	_poly_outlined(ci, cuff, g_lo, g_ink, s)
	for k in 3:
		var y := (64 + k * 13) * s
		ci.draw_line(c + Vector2(-48 - k * 2, y / s) * s, c + Vector2(48 + k * 2, y / s) * s, g_ink, 1.5 * s)
		ci.draw_line(c + Vector2(-47 - k * 2, y / s + 2) * s, c + Vector2(47 + k * 2, y / s + 2) * s, Color(GOLD, 0.6 * a), 1.0 * s)
	# fingers (behind the hand)
	var fx := [-33.0, -11.0, 11.0, 33.0]
	var ftop := [-82.0, -96.0, -92.0, -74.0]
	for i in 4:
		var x: float = fx[i]
		var r := Rect2(c + Vector2(x - 9, ftop[i]) * s, Vector2(18, -ftop[i] - 26) * s)
		_capsule(ci, r, g, g_ink, s)
		ci.draw_rect(Rect2(r.position + Vector2(3, 4) * s, Vector2(4, r.size.y / s - 10) * s), Color(GOLD_HI, 0.55 * a))
		for k in 2:
			var yy := r.position.y + r.size.y * (0.33 + k * 0.3)
			ci.draw_line(Vector2(r.position.x + 2 * s, yy), Vector2(r.end.x - 2 * s, yy), g_ink, 1.2 * s)
	# thumb
	var thumb := PackedVector2Array([c + Vector2(-44, 0) * s, c + Vector2(-74, -6) * s, c + Vector2(-84, 22) * s, c + Vector2(-58, 40) * s, c + Vector2(-40, 30) * s])
	_poly_outlined(ci, thumb, g, g_ink, s)
	# back of the hand
	var hand := PackedVector2Array([c + Vector2(-46, -40) * s, c + Vector2(46, -40) * s, c + Vector2(52, -10) * s, c + Vector2(48, 54) * s,
		c + Vector2(-48, 54) * s, c + Vector2(-52, -10) * s])
	_poly_outlined(ci, hand, g, g_ink, s)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-44, -38) * s, c + Vector2(44, -38) * s, c + Vector2(40, -26) * s, c + Vector2(-40, -26) * s]), g_hi)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-46, 40) * s, c + Vector2(46, 40) * s, c + Vector2(48, 54) * s, c + Vector2(-48, 54) * s]), g_lo)
	# engraved lines running to the knuckles
	for i in 4:
		ci.draw_line(c + Vector2(fx[i] * 0.55, 2) * s, c + Vector2(fx[i], -24) * s, Color(GOLD_LO, 0.8 * a), 1.2 * s)
	# sockets
	var pos := gauntlet_sockets(c, s)
	for i in 6:
		var big := i == 0
		var rad := (13.0 if big else 8.0) * s
		socket(ci, pos[i], rad, a)
		var col: Color = stones[i] if i < stones.size() else Color.TRANSPARENT
		var lit := 0.0
		if i == sel:
			lit = 0.6 + 0.4 * sin(t * 4.0)
		if col.a <= 0.0:
			gem(ci, pos[i], rad, Color.WHITE, 0.0, t, a, true)
			if i == sel:
				ci.draw_arc(pos[i], rad + 7 * s, 0, TAU, 24, Color(GOLD_HI, (0.5 + 0.5 * sin(t * 5.0)) * a), 2.0)
		else:
			gem(ci, pos[i], rad, col, maxf(lit, 0.25), t + i * 0.37, a)
			if i == sel:
				ci.draw_arc(pos[i], rad + 7 * s, 0, TAU, 24, Color(GOLD_HI, (0.5 + 0.5 * sin(t * 5.0)) * a), 2.0)


static func _poly_outlined(ci: CanvasItem, pts: PackedVector2Array, fill: Color, ink: Color, s: float) -> void:
	ci.draw_colored_polygon(pts, fill)
	var closed := pts.duplicate()
	closed.append(pts[0])
	ci.draw_polyline(closed, ink, 2.0 * s)


static func _capsule(ci: CanvasItem, r: Rect2, fill: Color, ink: Color, s: float) -> void:
	var rad := r.size.x * 0.5
	ci.draw_circle(Vector2(r.get_center().x, r.position.y + rad), rad + 1.5 * s, ink)
	ci.draw_rect(Rect2(r.position - Vector2(1.5 * s, -rad), Vector2(r.size.x + 3 * s, r.size.y - rad)), ink)
	ci.draw_circle(Vector2(r.get_center().x, r.position.y + rad), rad, fill)
	ci.draw_rect(Rect2(r.position + Vector2(0, rad), Vector2(r.size.x, r.size.y - rad)), fill)


## A thin animated light sweep across a rect (call every frame with the running time).
static func sweep(ci: CanvasItem, r: Rect2, t: float, period := 4.0, a := 1.0) -> void:
	var k := fmod(t, period) / period
	if k > 0.35:
		return
	var x := r.position.x + (r.size.x + 80) * (k / 0.35) - 40
	var pts := PackedVector2Array([Vector2(x, r.position.y), Vector2(x + 24, r.position.y), Vector2(x + 4, r.end.y), Vector2(x - 20, r.end.y)])
	for i in pts.size():
		pts[i].x = clampf(pts[i].x, r.position.x, r.end.x)
	ci.draw_colored_polygon(pts, Color(1, 1, 1, 0.07 * a))


## A full-screen backdrop for menus: dark blue with drifting gold motes.
static func backdrop(ci: CanvasItem, t: float, a := 1.0) -> void:
	ci.draw_rect(Rect2(0, 0, 640, 360), Color(0.03, 0.035, 0.08, 0.78 * a))
	for i in 26:
		var sd := float(i) * 12.9898
		var x := fmod(absf(sin(sd) * 43758.5453) * 640.0 + t * (6 + i % 5), 660.0) - 10.0
		var y := fmod(absf(sin(sd * 1.7) * 23421.631) * 360.0 - t * (8 + i % 7) + 400.0, 380.0) - 10.0
		var tw := 0.5 + 0.5 * sin(t * 2.0 + i)
		ci.draw_circle(Vector2(x, y), 1.0 + (i % 3) * 0.6, Color(GOLD_HI, 0.25 * tw * a))
