extends RefCounted
## These pose repairs are opt-in, scoped to specific base-form clips. The original
## atlas remains untouched; only fully transparent texels in verified regions may draw the donor.
const REPAIR_SHADER := preload("res://scripts/ui/move_pose_repair.gdshader")
const GOKU := preload("res://assets/battle/sheets/goku.png")
const KRATOS := preload("res://assets/battle/sheets/kratos.png")
const KRATOS_DATA := preload("res://scripts/ui/kratos_chaos_pose_mask.gd")

static var _kratos_mask: ImageTexture


static func make_material(character_id: String, move_id: String, transformed: bool) -> ShaderMaterial:
	if transformed:
		return null
	var is_goku := character_id == "goku" and move_id == "kamehameha"
	var is_kratos := character_id == "kratos" and move_id == "blades_of_chaos_cyclone"
	if not is_goku and not is_kratos:
		return null
	var repair := ShaderMaterial.new()
	repair.shader = REPAIR_SHADER
	repair.set_shader_parameter("cleaned_pose", GOKU if is_goku else KRATOS)
	repair.set_shader_parameter("max_channel", 0.21 if is_goku else 1.0)
	if is_kratos:
		if _kratos_mask == null:
			var image := Image.create_empty(1024, 384, false, Image.FORMAT_L8)
			for i in KRATOS_DATA.POSES.size():
				var f: Array = KRATOS_DATA.POSES[i]
				var start := _mask_origin(i) + Vector2i(f[1], f[2])
				for line: Array in f[3]:
					image.fill_rect(Rect2i(start.x + int(line[1]), start.y + int(line[0]), int(line[2]), 1), Color.WHITE)
			_kratos_mask = ImageTexture.create_from_image(image)
		repair.set_meta("exact_kratos", true)
		repair.set_shader_parameter("use_exact_mask", true)
		repair.set_shader_parameter("exact_mask", _kratos_mask)
	return repair


static func _mask_origin(frame: int) -> Vector2i:
	@warning_ignore("integer_division")
	return Vector2i((frame % 8) * 128, (frame / 8) * 128)


static func update_frame(repair: ShaderMaterial, frame: int, origin: Vector2) -> void:
	if repair.has_meta("exact_kratos"):
		var f: Array = KRATOS_DATA.POSES[frame]
		repair.set_shader_parameter("atlas_cell", origin)
		repair.set_shader_parameter("pose_origin", Vector2(f[0] * 128 - f[1], 128 - f[2]))
		repair.set_shader_parameter("mask_cell", Vector2(_mask_origin(frame)))
		repair.set_shader_parameter("repair_bounds", Vector4(0, 80, 128, 118))
		return
	var pose := 0
	var shift := Vector2(0, 1)
	var box := Vector4(42, 16, 92, 37)
	if frame >= 20:
		pose = 5
	elif frame >= 18:
		pose = 4
	elif frame >= 8:
		pose = 3
		shift = Vector2(6, 4)
		box = Vector4(38, 27, 87, 49)
	elif frame >= 6:
		pose = 2
		# The cyan charge overlaps the head; leave it exactly as authored.
		box = Vector4.ZERO
	elif frame >= 3:
		pose = 1
	repair.set_shader_parameter("atlas_cell", origin)
	repair.set_shader_parameter("pose_origin", Vector2(pose * 128, 128) - shift)
	repair.set_shader_parameter("repair_bounds", box)
