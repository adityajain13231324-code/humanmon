class_name OverworldHud
extends Control
## The small corner display while walking in Story Mode: the time, the day, a weather icon and your
## partner's HP, plus a run-mode badge while active. Hidden during conversations and menus.

const BOX := Rect2(538, 6, 96, 28)   # a small glass chip in the top-right corner (was 140x46)
const GLASS := Color(0.07, 0.08, 0.13)
const INK := Color(0.96, 0.95, 0.90)
const INK_DIM := Color(0.70, 0.72, 0.80)

var main: Node
var ow: Node
var story: Dictionary
var _font: Font
var _t := 0.0
var _alpha := 0.0
var _still_for := 1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font


func _process(delta: float) -> void:
	_t += delta
	var st: Dictionary = main.get("settings")
	var show := bool(st.get("hud", true)) and not bool(ow.get("busy")) and not (ow.get("dialog") as DialogueBox).active
	var player := ow.get("player") as Actor
	_still_for = 0.0 if player != null and player.moving else minf(1.0, _still_for + delta)
	var target := (1.0 if _still_for >= 1.0 else 0.35) if show else 0.0
	_alpha = target if bool(st.get("reduced_motion", false)) else move_toward(_alpha, target, delta * 5.0)
	if _alpha > 0.01 or _drawn_shown:   # hidden: draw the empty chip once, then rest
		queue_redraw()


var _drawn_shown := false


func _draw() -> void:
	_drawn_shown = _alpha > 0.01
	if _alpha <= 0.01:
		return
	var a := _alpha
	var st: Dictionary = main.get("settings")
	var minute := WorldTime.now(story, st)
	var w := WorldTime.weather(story, st)
	var party: Array = story.get("party", [])
	var r := BOX
	var glass := StyleBoxFlat.new()
	glass.bg_color = Color(GLASS, 0.74 * a)
	glass.set_corner_radius_all(6)
	glass.border_color = Color(1, 1, 1, 0.10 * a)
	glass.set_border_width_all(1)
	draw_style_box(glass, r)
	var dark := WorldTime.night_amount(minute) > 0.5
	var map: TownMap = ow.get("map")
	var inside := map != null and (map.indoor or map.covered)
	if inside:
		# no sky indoors: a small lantern instead of the weather
		var lc := r.position + Vector2(14, 14)
		draw_rect(Rect2(lc + Vector2(-3, -5), Vector2(6, 9)), Color(1.0, 0.8, 0.45, a))
		draw_rect(Rect2(lc + Vector2(-4, -7), Vector2(8, 2)), Color(INK_DIM, a))
		draw_rect(Rect2(lc + Vector2(-4, 4), Vector2(8, 2)), Color(INK_DIM, a))
		draw_circle(lc, 7.0, Color(1.0, 0.75, 0.3, 0.18 * a))
	else:
		draw_set_transform(r.position + Vector2(14, 14), 0.0, Vector2(0.62, 0.62))
		weather_icon(self, Vector2.ZERO, w, _t, a, dark, Color(GLASS, 0.0))
		draw_set_transform(Vector2.ZERO)
	var f := _font
	var place := ("Cave" if map.id == "sable_ink_cave" else "Indoors") if inside else WorldTime.weather_name(w, dark)
	draw_string(f, r.position + Vector2(27, 13), WorldTime.clock_text(minute), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(INK, a))
	draw_string(f, r.position + Vector2(27, 24), "Day %d  %s" % [WorldTime.day(story), place], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(INK_DIM, a))
	if bool(ow.call("_running")):
		# running: two small gold chevrons on the chip's right edge instead of a separate badge
		var c := Vector2(r.end.x - 9, r.position.y + 10)
		for i in 2:
			var x := c.x - 4.0 + i * 4.0
			draw_polyline(PackedVector2Array([Vector2(x - 2, c.y - 3), Vector2(x + 1, c.y), Vector2(x - 2, c.y + 3)]), Color(GauntletUI.GOLD_HI, a * (0.6 + 0.4 * i)), 1.5)
	if party.is_empty():
		return
	var content: ContentDB = main.get("content")
	var id := str(party[0])
	var d: CharacterDef = content.characters[id]
	var lv := Progression.level_of(story, id)
	var max_hp := Progression.hp_at(d.hp, lv)
	var hp := clampi(int((story.get("hp", {}) as Dictionary).get(id, max_hp)), 0, max_hp)
	var k := float(hp) / float(maxi(1, max_hp))
	# the lead hero's HP: a thin bar tucked under the chip with a tiny Stone dot
	var y := r.end.y + 4
	draw_circle(Vector2(r.position.x + 5, y + 1.5), 2.5, Color(Stones.color(d.stone), a))
	var bar := Rect2(r.position.x + 11, y, r.size.x - 11, 3)
	draw_rect(bar, Color(GLASS, 0.55 * a))
	var fill := Color("58d070") if k > 0.5 else (Color("f0c040") if k > 0.2 else Color("f05a4a"))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, bar.size.y)), Color(fill, 0.9 * a))


## A tiny drawn weather picture (sun, cloud, rain, storm) centred on `c`.
static func weather_icon(ci: CanvasItem, c: Vector2, w: String, t: float, a := 1.0, night := false, bite := Color(0.97, 0.97, 0.95)) -> void:
	if night and (w == "clear" or w == "cloudy"):
		# a crescent moon (a pale disc with a bite taken out in the box colour) and two little stars
		var moon_c := c + (Vector2(4, -4) if w == "cloudy" else Vector2.ZERO)
		var r := 5.5 if w == "cloudy" else 8.0
		if bite.a > 0.0:
			ci.draw_circle(moon_c, r, Color(0.98, 0.93, 0.7, a))
			ci.draw_circle(moon_c + Vector2(r * 0.45, -r * 0.3), r * 0.8, Color(bite, a))
		else:
			# on the see-through chip there is no box colour to "bite" with: draw the crescent as a thick arc
			ci.draw_arc(moon_c, r * 0.68, 2.55 - 1.75, 2.55 + 1.75, 16, Color(0.98, 0.93, 0.7, a), r * 0.62, true)
		if w == "clear":
			var tw := 0.6 + 0.4 * sin(t * 3.0)
			ci.draw_circle(c + Vector2(10, 7), 1.3, Color(0.95, 0.8, 0.3, a * tw))
			ci.draw_circle(c + Vector2(-9, -8), 1.0, Color(0.95, 0.8, 0.3, a * (1.4 - tw)))
			return
	match w:
		"clear":
			for i in 8:
				var ang := TAU * i / 8.0 + t * 0.4
				ci.draw_line(c + Vector2(cos(ang), sin(ang)) * 10.0, c + Vector2(cos(ang), sin(ang)) * 13.0, Color(0.95, 0.7, 0.15, a), 2.0)
			ci.draw_circle(c, 7.5, Color(1.0, 0.8, 0.2, a))
			ci.draw_circle(c + Vector2(-2, -2), 3, Color(1, 0.95, 0.7, a))
		_:
			var cloud := Color(0.62, 0.66, 0.74, a) if w != "cloudy" else Color(0.86, 0.88, 0.92, a)
			if w == "cloudy" and not night:
				ci.draw_circle(c + Vector2(6, -6), 6, Color(1.0, 0.8, 0.2, a))
			ci.draw_circle(c + Vector2(-5, 1), 6, cloud)
			ci.draw_circle(c + Vector2(2, -3), 7.5, cloud)
			ci.draw_circle(c + Vector2(8, 2), 5, cloud)
			ci.draw_rect(Rect2(c + Vector2(-11, 1), Vector2(24, 6)), cloud)
			if w == "rain" or w == "storm":
				for i in 3:
					var x := -6.0 + i * 6.0
					var off := fmod(t * 14.0 + i * 4.0, 6.0)
					ci.draw_line(c + Vector2(x, 9 + off), c + Vector2(x - 1.5, 12 + off), Color(0.45, 0.65, 0.95, a), 1.5)
			if w == "storm":
				var bolt := PackedVector2Array([c + Vector2(2, 4), c + Vector2(-2, 11), c + Vector2(1, 11), c + Vector2(-2, 17), c + Vector2(5, 8), c + Vector2(2, 8), c + Vector2(4, 4)])
				ci.draw_colored_polygon(bolt, Color(1.0, 0.9, 0.2, a))
