class_name FighterSprite
extends TextureRect
## Plays one fighter's animations from an Arcade Sprite Studio sheet
## 6 columns x 4 rows, character facing right. Two sizes work:
##   384x256 (64x64 frames)   and   768x512 (128x128 frames, the detailed ChatGPT models).
## The sprite is always shown 64x64 on the 320x180 screens (128 real pixels at 2x), so 128 frames are pixel-perfect.
##   row 0 idle   - loops forever
##   row 1 attack - plays once, then back to idle
##   row 2 hurt   - plays once (frame 0 is the white hit-flash), then back to idle
##   row 3 defeat - plays once and stays on the last frame (knocked out)

signal finished(anim: String)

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
	_atlas.atlas = tex
	if tex != null:
		_frame_px = Vector2i(tex.get_width() / COLS, tex.get_height() / ROWS)
	history.clear()
	play("idle")


func has_sheet() -> bool:
	return _atlas.atlas != null


func play(anim_name: String) -> void:
	if not ANIMS.has(anim_name):
		push_warning("FighterSprite: unknown animation '%s'" % anim_name)
		return
	anim = anim_name
	frame = 0
	_time = 0.0
	_done = false
	history.append(anim_name)
	_show_frame()


## Seconds an animation takes to play once.
static func duration(anim_name: String) -> float:
	return COLS / float(ANIMS[anim_name]["fps"])


func _process(delta: float) -> void:
	if not visible or _atlas.atlas == null or _done:
		return
	if anim == "idle" and still_idle:
		return
	var a: Dictionary = ANIMS[anim]
	_time += delta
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
				finished.emit(ended)
		_show_frame()


func _show_frame() -> void:
	var row := int(ANIMS[anim]["row"])
	_atlas.region = Rect2(Vector2(frame * _frame_px.x, row * _frame_px.y), Vector2(_frame_px))
