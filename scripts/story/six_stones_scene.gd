class_name SixStonesScene
extends Node2D
## After the Echo Warden: all six Stones are awake, so they show themselves at once. Six dark sockets open in a
## ring round you; each lights in the order you won them, with the name of the place it woke (Sable Ink Cave, the
## Skysteps, Clockspire, the Lantern Marsh, the Dead Foundry, the Echo Archive), so the whole journey flashes by.
## Then the ring spins, closes in, and pours into your gauntlet with a flash and a shake. No words to read.

const ORDER := [
	["reality", "SABLE INK CAVE"], ["space", "THE SKYSTEPS"], ["time", "CLOCKSPIRE"],
	["soul", "THE LANTERN MARSH"], ["power", "THE DEAD FOUNDRY"], ["mind", "THE ECHO ARCHIVE"]]
const RADIUS := 56.0

var lit: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]   # 0..1 each socket's light
var spin := 0.0
var radius := RADIUS
var open := 0.0       # the ring of sockets appearing
var gather := 0.0     # 0..1 the ring closes in
var label := ""
var label_col := Color.WHITE
var label_a := 0.0
var _t := 0.0


static func play(main: Node, ow: Control, player: Actor, quick: bool) -> void:
	if quick:
		return
	var fx := SixStonesScene.new()
	fx.position = player.position + Vector2(0, -18)
	fx.z_index = 50
	(ow.get("_world") as Node).add_child(fx)
	await fx._run(main, ow)
	fx.queue_free()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _run(main: Node, ow: Control) -> void:
	var tw := create_tween()
	tw.tween_property(self, "open", 1.0, 0.6)
	await tw.finished
	for i in ORDER.size():
		label = str(ORDER[i][1])
		label_col = Stones.color(str(ORDER[i][0]))
		main.call("sfx", "stone_socket")
		var t2 := create_tween().set_parallel()
		t2.tween_property(self, "label_a", 1.0, 0.15)
		t2.tween_method(func(v: float): lit[i] = v, 0.0, 1.0, 0.25)
		await get_tree().create_timer(0.62).timeout
	var t3 := create_tween()
	t3.tween_property(self, "label_a", 0.0, 0.25)
	main.call("sfx", "charge")
	var t4 := create_tween().set_parallel()
	t4.tween_property(self, "spin", TAU * 2.0, 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t4.tween_property(self, "gather", 1.0, 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await t4.finished
	main.call("sfx", "story_boss")
	ow.set("cam_shake", 4.0)
	await ow.call("screen_flash", 0.9, 0.7)


func _draw() -> void:
	if open <= 0.0:
		return
	var r := radius * (1.0 - gather * 0.92)
	# a faint gold circle joining the sockets
	draw_arc(Vector2.ZERO, r, 0, TAU, 48, Color(0.95, 0.79, 0.3, 0.35 * open * (1.0 - gather)), 1.0)
	for i in ORDER.size():
		var ang := -PI * 0.5 + TAU * i / ORDER.size() + spin
		var p := Vector2.from_angle(ang) * r * Vector2(1.0, 0.62)
		var col := Stones.color(str(ORDER[i][0]))
		var l := lit[i]
		draw_circle(p, 7.0 * open, Color(0.05, 0.04, 0.08, 0.8 * open))
		draw_arc(p, 7.0 * open, 0, TAU, 16, Color(0.95, 0.79, 0.3, 0.8 * open), 1.0)
		if l > 0.0:
			var pulse := 0.85 + 0.15 * sin(_t * 6.0 + i)
			draw_circle(p, 15.0 * l, Color(col, 0.22 * l * pulse))
			draw_circle(p, 5.4 * l, Color(col.lightened(0.25), l))
			draw_circle(p + Vector2(-1, -1), 1.2 * l, Color(1, 1, 1, 0.9 * l))
	if gather > 0.6:
		var k := (gather - 0.6) / 0.4
		draw_circle(Vector2.ZERO, 6.0 + 18.0 * k, Color(1, 1, 1, 0.5 * k))
	if label_a > 0.0 and label != "":
		var font := ThemeDB.fallback_font
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var pos := Vector2(-w * 0.5, -radius * 0.62 - 18.0)
		draw_string_outline(font, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 3, Color(0, 0, 0, label_a))
		draw_string(font, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(label_col.lightened(0.3), label_a))
