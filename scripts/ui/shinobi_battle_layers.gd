extends Node
## Stage order copied from the Studio: target-back, sprites, target-front,
## stage foreground, then the existing battle HUD. No roster or rule changes.

const Studio := preload("res://scripts/ui/shinobi_move_catalog.gd")
const LAYERS := ["fx_behind", "fx_front", "fx_fg"]
const ORIGIN := Vector2(64, 120)
const STAGE := Vector2(640, 360)

var _actors: Array
var _pieces: Dictionary
var _last_side := -1
var _audio_sink: Callable
var _last_cue_frame := -1
var _camera := Vector2.ZERO


func bind_to(battle: Control, actors: Array, hud: Control, audio_sink: Callable) -> void:
	_actors = actors
	_audio_sink = audio_sink
	process_priority = 10 # after sprite timing
	battle.add_child(self)
	for name in LAYERS:
		var piece := TextureRect.new()
		piece.name = name
		piece.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		piece.stretch_mode = TextureRect.STRETCH_SCALE
		piece.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
		battle.add_child(piece)
		# Adjust only the sibling drawing order, never the HUD's Z or input.
		if name == "fx_behind":
			var first: Control = _actors[0]["root"]
			var second: Control = _actors[1]["root"]
			battle.move_child(piece, mini(first.get_index(), second.get_index()))
		else:
			battle.move_child(piece, hud.get_index())
		piece.hide()
		_pieces[name] = piece
	for side in _actors.size():
		var tex: FighterSprite = _actors[side]["tex"]
		tex.authored_attack_changed.connect(_authored_changed)
	set_process(false)


func _authored_changed(_active: bool) -> void:
	_sync()


func _process(_delta: float) -> void:
	_sync()


func camera_offset() -> Vector2:
	return _camera


func _sync() -> void:
	for side in _actors.size():
		var fighter: FighterSprite = _actors[side]["tex"]
		var clip := fighter.authored_studio_clip()
		if not clip.is_empty() and fighter.is_visible_in_tree():
			_render(side, fighter, clip)
			set_process(true)
			return
	if _last_side >= 0:
		for record in _actors:
			(record["tex"] as FighterSprite).set_studio_offset(Vector2.ZERO)
		_last_side = -1
		_last_cue_frame = -1
		_camera = Vector2.ZERO
		for piece: TextureRect in _pieces.values():
			piece.hide()
			piece.texture = null
	set_process(false)


func _ground(sp: Dictionary) -> Vector2:
	var holder: Control = sp["root"]
	var sprite: FighterSprite = sp["tex"]
	if sprite.has_sheet():
		return holder.position + sprite.position - sprite.studio_offset() + ORIGIN * (sprite.size.y / 128.0)
	return holder.position + Vector2(float(sp["size"]) * 0.5, float(sp["size"]) - 8.0)


func _render(side: int, actor: FighterSprite, clip: Dictionary) -> void:
	var i := actor.frame
	if _last_side != side or i < _last_cue_frame:
		_last_cue_frame = -1
	_last_side = side
	for record: Dictionary in clip["audio_cues"]:
		var at := int(record["frame"])
		if at > _last_cue_frame and at <= i and _audio_sink.is_valid():
			var cue := _sound_name(str(record["cue"]))
			if not cue.is_empty():
				_audio_sink.call(cue)
	_last_cue_frame = i
	var recipient: FighterSprite = _actors[1 - side]["tex"]
	var from := _ground(_actors[side])
	var to := _ground(_actors[1 - side])
	var world_scale := maxf(1.0, get_viewport().get_stretch_transform().get_scale().x) if is_inside_tree() else 1.0
	var actor_scale := actor.size.y / 128.0
	var target_scale := recipient.size.y / 128.0 if recipient.has_sheet() else float(_actors[1 - side]["size"]) / 128.0
	var dir := -1.0 if side == 1 else 1.0
	var facing := Vector2(dir, 1.0)
	var move_offset := Studio.pair(clip["actor_offsets"][i]) * facing * actor_scale
	var drift := float(clip["actor_lerp_to_target"][i]) * (to.x - from.x - 36.0 * dir * actor_scale)
	var target_offset := Studio.pair(clip["target_offsets"][i]) * facing * target_scale
	var reduced := actor.still_idle
	var attacker_shift := Vector2.ZERO if reduced else move_offset + Vector2(drift, 0)
	var defender_shift := Vector2.ZERO if reduced else target_offset
	actor.set_studio_offset(_snap(attacker_shift, world_scale))
	recipient.set_studio_offset(_snap(defender_shift, world_scale))
	_camera = Vector2.ZERO
	var shake: Dictionary = clip["camera_shake"]
	if not reduced and int(shake["frame"]) == i:
		var oomph := float(shake["intensity_px"])
		_camera = Vector2(oomph * dir, roundf(oomph * 0.5))
	for name in LAYERS:
		var piece: TextureRect = _pieces[name]
		if name == "fx_fg" and reduced:
			piece.hide()
			continue
		var layer: Dictionary = clip["layers"][name]
		var atlas := piece.texture as AtlasTexture
		if atlas == null:
			atlas = AtlasTexture.new()
			piece.texture = atlas
		atlas.atlas = layer["texture"]
		atlas.region = Studio.region(layer, i)
		piece.flip_h = side == 1
		if name == "fx_fg":
			piece.position = Vector2.ZERO
			piece.size = STAGE
		else:
			var pivot := Studio.pair(layer["pivot"])
			var cell := atlas.region.size
			if side == 1:
				pivot.x = cell.x - pivot.x
			piece.position = _snap(to + recipient.studio_offset() - pivot * target_scale, world_scale)
			piece.size = cell * target_scale
		piece.show()


static func _sound_name(cue: String) -> String:
	if cue == "sfx_silence_lock":
		return ""
	if "wind" in cue or "shuriken" in cue or "raijin" in cue:
		return "shinobi_wind_hit" if "hit" in cue else "shinobi_wind"
	if "slam" in cue or "hit" in cue or "crush" in cue or "pierce" in cue:
		return "shinobi_impact"
	return "shinobi_cast"


func _snap(p: Vector2, world_scale: float) -> Vector2:
	return (p * world_scale).round() / world_scale
