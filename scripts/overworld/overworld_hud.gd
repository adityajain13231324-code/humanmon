class_name OverworldHud
extends Control
## The small corner display while walking in Story Mode: the time, the day, a weather icon and your
## partner's HP, plus a run-mode badge while active. Hidden during conversations and menus.

const BOX := Rect2(492, 8, 140, 46)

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
	queue_redraw()


func _draw() -> void:
	if _alpha <= 0.01:
		return
	var a := _alpha
	var st: Dictionary = main.get("settings")
	var minute := WorldTime.now(story, st)
	var w := WorldTime.weather(story, st)
	var party: Array = story.get("party", [])
	var h := BOX.size.y + (22.0 if not party.is_empty() else 0.0)
	var r := Rect2(BOX.position, Vector2(BOX.size.x, h))
	draw_rect(Rect2(r.position + Vector2(2, 3), r.size), Color(0, 0, 0, 0.25 * a))
	draw_rect(r, Color(0.97, 0.97, 0.95, 0.92 * a))
	draw_rect(r, Color(0.29, 0.35, 0.44, a), false, 2.0)
	var dark := WorldTime.night_amount(minute) > 0.5
	weather_icon(self, r.position + Vector2(22, 23), w, _t, a, dark)
	draw_string(_font, r.position + Vector2(42, 22), WorldTime.clock_text(minute), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.2, 0.2, 0.27, a))
	draw_string(_font, r.position + Vector2(42, 38), "Day %d  %s" % [int(story.get("day", 1)), WorldTime.weather_name(w, dark)], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.35, 0.38, 0.45, a))
	if bool(ow.call("_running")):
		var badge := Rect2(r.end.x - 74, r.end.y + 4, 74, 18)
		draw_rect(badge, Color(0.10, 0.14, 0.24, 0.90 * a))
		draw_rect(badge, Color(0.88, 0.70, 0.29, a), false, 1.0)
		draw_string(_font, badge.position + Vector2(0, 13), "RUN / Shift", HORIZONTAL_ALIGNMENT_CENTER, badge.size.x, 10, Color(1.0, 0.91, 0.64, a))
	if party.is_empty():
		return
	var content: ContentDB = main.get("content")
	var id := str(party[0])
	var d: CharacterDef = content.characters[id]
	var lv := Progression.level_of(story, id)
	var max_hp := Progression.hp_at(d.hp, lv)
	var hp := clampi(int((story.get("hp", {}) as Dictionary).get(id, max_hp)), 0, max_hp)
	var k := float(hp) / float(maxi(1, max_hp))
	var y := r.position.y + BOX.size.y
	draw_rect(Rect2(r.position.x + 8, y - 2, r.size.x - 16, 1), Color(0.7, 0.74, 0.8, a))
	draw_circle(Vector2(r.position.x + 14, y + 9), 4, Color(Stones.color(d.stone), a))
	var bar := Rect2(r.position.x + 24, y + 5, r.size.x - 34, 8)
	draw_rect(bar, Color(0.17, 0.2, 0.27, a))
	var fill := Color("48c060") if k > 0.5 else (Color("e0b030") if k > 0.2 else Color("e05040"))
	draw_rect(Rect2(bar.position + Vector2(1, 1), Vector2((bar.size.x - 2) * k, bar.size.y - 2)), Color(fill, a))


## A tiny drawn weather picture (sun, cloud, rain, storm) centred on `c`.
static func weather_icon(ci: CanvasItem, c: Vector2, w: String, t: float, a := 1.0, night := false) -> void:
	if night and (w == "clear" or w == "cloudy"):
		# a crescent moon (a pale disc with a bite taken out in the box colour) and two little stars
		var moon_c := c + (Vector2(4, -4) if w == "cloudy" else Vector2.ZERO)
		var r := 5.5 if w == "cloudy" else 8.0
		ci.draw_circle(moon_c, r, Color(0.98, 0.93, 0.7, a))
		ci.draw_circle(moon_c + Vector2(r * 0.45, -r * 0.3), r * 0.8, Color(0.97, 0.97, 0.95, a))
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
