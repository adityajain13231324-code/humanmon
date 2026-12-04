extends SceneTree
## Deterministic frame stepping through all 40 moves, both orientations, four speeds.

const BattleUI := preload("res://scripts/ui/battle_screen.gd")
const Studio := preload("res://scripts/ui/shinobi_move_catalog.gd")
const Base := preload("res://assets/battle/sheets/iron_man.png")

var _checks := 0
var _failed := 0


class Harness extends BattleUI:
	var cues: Array[String] = []

	func _ready() -> void:
		_build()

	func _process(_delta: float) -> void:
		pass

	func _draw() -> void:
		pass

	func _draw_hud(_target: Control) -> void:
		pass

	func _sfx(cue: String) -> void:
		cues.append(cue)


func _initialize() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	_checks += 1
	if not value:
		_failed += 1
		printerr("FAIL shinobi studio: ", label)


func _run() -> void:
	var raw := JSON.parse_string(FileAccess.get_file_as_string(Studio.PATH)) as Dictionary
	var moves := raw["moves"] as Dictionary
	_check(moves.size() == 40, "all 40 authored records present")
	var rig := Harness.new()
	root.add_child(rig)
	var sprites: Array = rig.get("_sprite")
	for i in sprites.size():
		var tex: FighterSprite = sprites[i]["tex"]
		tex.set_sheet(Base)
		tex.fit_battle_slot(Vector2(176, 176), 1.0)
		tex.visible = true
		tex.flip_h = i == 1
		tex.set_process(false)
		(sprites[i]["root"] as Control).position = Vector2(52 if i == 0 else 412, 100)
	var stage: Node = rig.get("_shinobi_fx")
	var pieces: Dictionary = stage.get("_pieces")
	var receiver_hud: Control = rig.get("_hud")
	_check((pieces["fx_behind"] as Control).get_index() < (sprites[0]["root"] as Control).get_index(),
		"behind FX below the fighters")
	_check((pieces["fx_fg"] as Control).get_index() < receiver_hud.get_index(), "foreground below HUD")

	for id: String in moves:
		var spec: Dictionary = moves[id]
		var actor_id := str(spec["fighter_id"])
		_check(Studio.find("iron_man", id, false).is_empty(), id + " rejects wrong caster")
		_check(Studio.find(actor_id, id, true).is_empty(), id + " does not pretend to have a transformed clip")
		for side in [0, 1]:
			var source: FighterSprite = sprites[side]["tex"]
			var target: FighterSprite = sprites[1 - side]["tex"]
			for pace in [0.5, 1.0, 1.5, 2.0]:
				rig.cues.clear()
				var reduced: bool = is_equal_approx(pace, 1.5)
				source.still_idle = reduced
				source.fit_battle_slot(Vector2(176, 176), 1.0)
				var home := source.position
				var other_home := target.position
				_check(source.play_move(actor_id, id, false, 0.25, pace), id + " loads its dedicated actor")
				var mid := source.authored_studio_clip()
				_check(mid.get("move_id") == id, id + " exact subclip")
				if mid.is_empty():
					continue
				stage.set_process(false)
				var durations: Array = spec["frame_durations_ms_2x"] if pace == 2.0 else spec["frame_durations_ms_1x"]
				var divisor: float = 1000.0 if pace == 2.0 else pace * 1000.0
				var total := 0.0
				var hit := 0.0
				for i in durations.size():
					if i == int(spec["hit_frames"][0]):
						hit = total
					total += float(durations[i]) / divisor
				_check(is_equal_approx(source.attack_seconds(), total) and is_equal_approx(source.authored_studio_contact_seconds(), hit), id + " exact total and first hit")
				for i in durations.size():
					var label := "%s side=%d pace=%.1f cell=%d" % [id, side, pace, i]
					_check(source.frame == i, label + " stepped on the authored timing window")
					stage.call("_sync")
					stage.set_process(false)
					var body := source.texture as AtlasTexture
					var mapped_actor: Dictionary = mid["layers"]["actor"]
					_check(body.atlas == mapped_actor["texture"] and body.region == Studio.region(mapped_actor, i), label + " actor RGBA cell")
					for layer_name: String in ["fx_behind", "fx_front", "fx_fg"]:
						var piece: TextureRect = pieces[layer_name]
						var layer: Dictionary = mid["layers"][layer_name]
						if reduced and layer_name == "fx_fg":
							_check(not piece.visible, label + " suppresses large foreground under Reduced Motion")
							continue
						var image := piece.texture as AtlasTexture
						_check(piece.visible and (piece.flip_h == (side == 1)) and image != null and image.atlas == layer["texture"]
							and image.region == Studio.region(layer, i), label + " exact correctly-faced " + layer_name)
					if reduced:
						_check(source.studio_offset() == Vector2.ZERO and target.studio_offset() == Vector2.ZERO
							and stage.call("camera_offset") == Vector2.ZERO, label + " no reduced camera or offset motion")
					else:
						var dir := -1.0 if side == 1 else 1.0
						var expected_offset := Studio.pair(spec["target_offsets"][i]) * Vector2(dir, 1.0)
						_check(target.studio_offset() == expected_offset, label + " target-recoil sprite and FX share the same anchor")
					if i == int(spec["hit_frames"][0]):
						_check(not stage.call("camera_offset").is_zero_approx() or reduced
							or int(spec["camera_shake"]["frame"]) != i or float(spec["camera_shake"]["intensity_px"]) == 0.0, label + " original camera cue")
					source._process(float(durations[i]) / divisor + (0.000004 if i == 0 else 0.0))
				var cues_expected: Array[String] = []
				for cue: Dictionary in spec["audio_cues"]:
					var sound: String = stage.call("_sound_name", cue["cue"])
					if not sound.is_empty():
						cues_expected.append(sound)
				_check(rig.cues == cues_expected, id + " exactly-once audio and no extras")
				_check(source.anim == "idle" and source.authored_studio_clip().is_empty()
					and source.position == home and target.position == other_home, id + " returns both sprites intact")
				for name in pieces:
					var fx: TextureRect = pieces[name]
					_check(not fx.visible and fx.texture == null, id + " releases " + str(name))
	print("SHINOBI STUDIO FRAME MATRIX checks=%d failures=%d" % [_checks, _failed])
	quit(0 if _failed == 0 else 1)
