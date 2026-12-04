class_name FighterSprite
extends TextureRect
## Plays one fighter's animations from an Arcade Sprite Studio sheet
## 6 columns x 4 rows, character facing right. Two sizes work:
##   384x256 (64x64 frames)   and   768x512 (128x128 frames, the detailed ChatGPT models).
## Callers can pick their layout; battles snap each native texel to a whole screen-pixel multiple.
##   row 0 idle   - loops forever
##   row 1 attack - plays once, then back to idle
##   row 2 hurt   - plays once (frame 0 is the white hit-flash), then back to idle
##   row 3 defeat - plays once and stays on the last frame (knocked out)

signal finished(anim: String)
signal authored_attack_changed(active: bool)

const MoveStrips := preload("res://scripts/ui/move_strip_catalog.gd")
const PoseRepair := preload("res://scripts/ui/move_pose_repair.gd")
const FRAME := Vector2i(64, 64)        # size on screen
const COLS := 6
const ROWS := 4
const SHEET_SIZE := Vector2i(FRAME.x * COLS, FRAME.y * ROWS)
const SHEET_SIZE_HD := SHEET_SIZE * 2
const ANIMS := {
	"idle": {"row": 0, "fps": 8.0, "loop": true},
	"attack": {"row": 1, "fps": 10.0, "loop": false},
	"hurt": {"row": 2, "fps": 10.0, "loop": false},
	"defeat": {"row": 3, "fps": 7.0, "loop": false},
}

var anim := "idle"
var frame := 0
## Every animation started, in order (the UI smoke test reads this).
var history: Array[String] = []
## When true the idle loop stays on its first frame (reduced motion setting).
var still_idle := false

var _atlas := AtlasTexture.new()
var _frame_px := FRAME           # size of one frame inside the sheet
var _time := 0.0
var _done := false
var _playback_rate := 1.0
var _move_atlas := AtlasTexture.new()
var _move_count := 0
var _move_repair: ShaderMaterial
var _previous_material: Material
var _move_frame_size := MoveStrips.FRAME
var _move_columns := MoveStrips.COLUMNS
var _move_contact_frame := 0
var _move_duration := 0.0
var _move_base_size := Vector2.ZERO
var _move_base_position := Vector2.ZERO


func _init() -> void:
	size = Vector2(FRAME)
	custom_minimum_size = Vector2(FRAME)
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture = _atlas


## Returns "" if the sheet is usable, otherwise a plain-language reason.
static func check_sheet(tex: Texture2D) -> String:
	if tex == null:
		return "no image"
	if Vector2i(tex.get_size()) != SHEET_SIZE and Vector2i(tex.get_size()) != SHEET_SIZE_HD:
		return "sheet must be %dx%d or %dx%d (is %dx%d)" % [SHEET_SIZE.x, SHEET_SIZE.y, SHEET_SIZE_HD.x, SHEET_SIZE_HD.y, tex.get_width(), tex.get_height()]
	return ""


func set_sheet(tex: Texture2D) -> void:
	_stop_move()
	_atlas.atlas = tex
	if tex != null:
		_frame_px = Vector2i(tex.get_width() / COLS, tex.get_height() / ROWS)
	history.clear()
	play("idle")


func has_sheet() -> bool:
	return _atlas.atlas != null


func play(anim_name: String, rate := 1.0) -> void:
	if not ANIMS.has(anim_name):
		push_warning("FighterSprite: unknown animation '%s'" % anim_name)
		return
	_stop_move()
	_playback_rate = 1.0 if anim_name == "idle" else maxf(rate, 0.01)
	anim = anim_name
	frame = 0
	_time = 0.0
	_done = false
	history.append(anim_name)
	_show_frame()


## Plays a dedicated move strip while keeping the generic idle/hurt sheet.
## Contact stays in sync with BattleScreen's normal impact; recovery keeps more
## frames for longer moves. Returns false without changing state on a miss.
func play_move(character_id: String, move_id: String, transformed: bool, rate := 1.0) -> bool:
	if not has_sheet() or still_idle:
		return false
	var clip: Dictionary = MoveStrips.find(character_id, move_id, transformed)
	if clip.is_empty():
		return false
	_stop_move()
	_move_atlas.atlas = clip["texture"]
	_move_repair = PoseRepair.make_material(character_id, move_id, transformed)
	if _move_repair != null:
		_previous_material = material
		material = _move_repair
	_playback_rate = maxf(rate, 0.01)
	_move_count = clip["count"]
	_move_frame_size = clip["frame_size"]
	_move_columns = clip["columns"]
	_move_contact_frame = clip["contact"]
	_move_duration = MoveStrips.CONTACT_SEC + clampf(float(_move_count - _move_contact_frame) / 25.0, 0.28, 0.72)
	_move_base_size = size
	_move_base_position = position
	_fit_move()
	texture = _move_atlas
	anim = "attack"
	frame = 0
	_time = 0.0
	_done = false
	history.append(anim)
	_show_frame()
	authored_attack_changed.emit(true)
	return true


## Size by whole on-screen source-pixel multiples without resizing the stage slot.
## Keep the platform center and foot line fixed, including during a live resize.
func fit_battle_slot(slot: Vector2, canvas_scale: float) -> void:
	var native_edge := float(_frame_px.x)
	if _move_count > 0:
		native_edge = float(_move_frame_size.y)
	var steps := maxi(1, roundi(slot.x * canvas_scale / native_edge))
	var edge := native_edge * steps / canvas_scale
	var foot := Vector2(roundf((slot.x - edge) * 0.5 * canvas_scale), roundf((slot.y - edge) * canvas_scale)) / canvas_scale
	var rect_size := Vector2(edge, edge)
	if _move_count > 0:
		_move_base_size = rect_size
		_move_base_position = foot
		_fit_move()
	else:
		size = rect_size
		position = foot


func _fit_move() -> void:
	var extended_width := _move_base_size.x * (float(_move_frame_size.x) / float(_move_frame_size.y) - 1.0)
	size = Vector2(_move_base_size.x + extended_width, _move_base_size.y)
	position = _move_base_position - Vector2(extended_width if flip_h else 0.0, 0.0)


func _stop_move() -> void:
	if _move_count == 0:
		return
	texture = _atlas
	if _move_repair != null:
		material = _previous_material
		_previous_material = null
		_move_repair = null
	_move_atlas.atlas = null
	_move_count = 0
	size = _move_base_size
	position = _move_base_position
	authored_attack_changed.emit(false)


func is_authored_attack() -> bool:
	return _move_count > 0


## How long the current attack takes to play once at its selected rate.
func attack_seconds() -> float:
	return (_move_duration if _move_count > 0 else duration("attack")) / _playback_rate


func _advance_move(delta: float) -> void:
	_time += delta * _playback_rate
	if _time >= _move_duration:
		_stop_move()
		anim = "idle"
		frame = 0
		_playback_rate = 1.0
		_time = 0.0
		_show_frame()
		finished.emit("attack")
		return
	if _time < MoveStrips.CONTACT_SEC:
		frame = mini(_move_contact_frame, int(_time / MoveStrips.CONTACT_SEC * float(_move_contact_frame)))
	else:
		var recovery := (_time - MoveStrips.CONTACT_SEC) / (_move_duration - MoveStrips.CONTACT_SEC)
		frame = mini(_move_count - 1, _move_contact_frame + int(recovery * float(_move_count - _move_contact_frame)))
	_show_frame()

## Seconds an animation takes to play once.
static func duration(anim_name: String) -> float:
	return COLS / float(ANIMS[anim_name]["fps"])


func _process(delta: float) -> void:
	if not visible or _atlas.atlas == null or _done:
		return
	if _move_count > 0:
		_advance_move(delta)
		return
	if anim == "idle" and still_idle:
		return
	var a: Dictionary = ANIMS[anim]
	_time += delta * _playback_rate
	var step := 1.0 / float(a["fps"])
	while _time >= step and not _done:
		_time -= step
		frame += 1
		if frame >= COLS:
			if bool(a["loop"]):
				frame = 0
			elif anim == "defeat":
				frame = COLS - 1
				_done = true
				finished.emit(anim)
			else:
				var ended := anim
				anim = "idle"
				frame = 0
				_time = 0.0
				_playback_rate = 1.0
				_show_frame()
				finished.emit(ended)
				return
		_show_frame()


func _show_frame() -> void:
	if _move_count > 0:
		var col := frame % _move_columns
		@warning_ignore("integer_division")
		var row_idx := frame / _move_columns
		_move_atlas.region = Rect2(Vector2(col * _move_frame_size.x, row_idx * _move_frame_size.y), Vector2(_move_frame_size))
		if _move_repair != null:
			PoseRepair.update_frame(_move_repair, frame, _move_atlas.region.position)
		return
	var row := int(ANIMS[anim]["row"])
	_atlas.region = Rect2(Vector2(frame * _frame_px.x, row * _frame_px.y), Vector2(_frame_px))
