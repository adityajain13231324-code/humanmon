extends Control
## Short field and menu notices on a single, input-transparent layer.

const DURATION := 1.5
const MOTION_TIME := 0.16

var message := ""
var _remain := 0.0
var _pending: Array[String] = []
var reduced_motion := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 100
	set_process(false)


func show_message(text: String, reduced: bool) -> void:
	if text.is_empty():
		return
	reduced_motion = reduced
	if _remain > 0.0:
		if text != message and not _pending.has(text):
			_pending.append(text)
		return
	_start(text)


func _start(text: String) -> void:
	message = text
	_remain = DURATION
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	_remain = maxf(0.0, _remain - delta)
	if _remain == 0.0:
		if _pending.is_empty():
			message = ""
			set_process(false)
		else:
			_start(_pending.pop_front())
	queue_redraw()


func _draw() -> void:
	if _remain <= 0.0:
		return
	var visibility := 1.0
	if not reduced_motion:
		visibility = minf(1.0, minf(DURATION - _remain, _remain) / MOTION_TIME)
	var y := roundf(10.0 - 45.0 * pow(1.0 - visibility, 2.0))
	var rect := Rect2(162, y, 316, 29)
	GauntletUI.plate(self, rect, 1.0, 0.0, false)
	GauntletUI.text(self, rect.position + Vector2(0, 19), message, 13, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)
