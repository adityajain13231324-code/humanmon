extends SceneTree
## Real atlas/canvas layering checks. Windowed runs also sample painted pixels.
const BattleUI := preload("res://scripts/ui/battle_screen.gd")
const Catalog := preload("res://scripts/ui/move_strip_catalog.gd")
const PLAYER_ART := "res://assets/battle/sheets/kratos.png"
const ENEMY_ART := "res://assets/battle/sheets/batman.png"
const MARKER := Color(1.0, 0.0, 1.0, 1.0)
const STAGE := Vector2(176, 176)
const STRIKE := "blades_of_chaos_cyclone"

var _checks := 0
var _fails := 0


class RenderHarness extends BattleUI:
	func _ready() -> void:
		_build()
	func _process(_delta: float) -> void:
		pass
	func _draw() -> void:
		pass
	func _draw_hud(_ci: Control) -> void:
		pass


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	_checks += 1
	if not ok:
		_fails += 1
		printerr("FAIL battle layers: ", msg)


func _front(battle: Control, side: int, msg: String) -> void:
	var actors: Array = battle.get("_sprite")
	var hud: Control = battle.get("_hud")
	var atop: Control = actors[side]["root"]
	var under: Control = actors[1 - side]["root"]
	_check(atop.get_index() > under.get_index(), msg)
	_check(hud.get_index() > atop.get_index(), "HUD still draws above first and second fighter")


func _run() -> void:
	var renders := DisplayServer.get_name() != "headless"
	if renders:
		root.unfocusable = true
	var world := SubViewport.new()
	world.size = Vector2i(640, 360)
	world.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(world)
	var battle := RenderHarness.new()
	world.add_child(battle)
	var actors: Array = battle.get("_sprite")
	var player: FighterSprite = actors[0]["tex"]
	var enemy: FighterSprite = actors[1]["tex"]
	player.visible = true
	enemy.visible = true
	player.set_process(false)
	enemy.set_process(false)
	player.set_sheet(load(PLAYER_ART))
	enemy.set_sheet(load(ENEMY_ART))
	enemy.flip_h = true
	_front(battle, 1, "default stacking puts enemy second")
	for side in [0, 1]:
		var active: FighterSprite = actors[side]["tex"]
		var passive: FighterSprite = actors[1 - side]["tex"]
		for pitch in [1.0, 2.0, 3.0, 4.0]:
			active.fit_battle_slot(STAGE, pitch)
			var base := active.position
			var edge := active.size.x
			var expect := 128.0 * maxf(1.0, roundf(STAGE.x * pitch / 128.0))
			_check(is_equal_approx(edge * pitch, expect), "each source pixel has a whole pitch at %.0fx" % pitch)
			_check(is_equal_approx(base.y + edge, STAGE.y), "fighter foot alignment stays on platform")
			_check(is_equal_approx(base.x * pitch, roundf(base.x * pitch)), "fighter center is pixel-aligned")
			_check(active.play_move("kratos", STRIKE, false), "wide clip starts for both directions")
			_front(battle, side, "authored side %d rises above defender" % side)
			# The battle's order callback fits to the actual viewport; here we exercise additional scales directly.
			active.fit_battle_slot(STAGE, pitch)
			_check(is_equal_approx(active.size.x, edge * 3.0), "authored wide art keeps its three native cells")
			var actor_cell_edge := active.position.x + (edge * 2.0 if side == 1 else 0.0)
			_check(is_equal_approx(actor_cell_edge, base.x), "actor cell remains anchored when mirrored")
			passive.play("hurt")
			_front(battle, side, "defender hurt does not cover the authored impact")
			active._process(active.attack_seconds() + 0.001)
			_front(battle, 1, "recovery resets default after playback")
		for interrupt in ["hurt", "defeat", "replacement", "generic"]:
			_check(active.play_move("kratos", STRIKE, false), "fixture starts interruption test")
			match interrupt:
				"replacement": active.set_sheet(load(PLAYER_ART if side == 0 else ENEMY_ART))
				"generic": active.play("attack")
				_: active.play(interrupt)
			_front(battle, 1, "%s restores default after interruption" % interrupt)
			_check(not active.is_authored_attack(), "%s clears the authored atlas" % interrupt)
	if renders:
		await _check_painted_overlap(battle, world)
	world.queue_free()
	await process_frame
	print("BATTLE RENDER LAYERS: %d checks, %d failures" % [_checks, _fails])
	quit(0 if _fails == 0 else 1)


func _check_painted_overlap(battle: Control, world: SubViewport) -> void:
	var actors: Array = battle.get("_sprite")
	var marker_image := Image.create_empty(768, 512, false, Image.FORMAT_RGBA8)
	marker_image.fill(MARKER)
	var marker := ImageTexture.create_from_image(marker_image)
	for side in [0, 1]:
		var source: FighterSprite = actors[side]["tex"]
		var recipient: FighterSprite = actors[1 - side]["tex"]
		var source_root: Control = actors[side]["root"]
		var recipient_root: Control = actors[1 - side]["root"]
		source_root.position = Vector2(70 if side == 0 else 340, 30)
		recipient_root.position = Vector2(231 if side == 0 else 179, 30)
		source.set_sheet(load(PLAYER_ART))
		source.fit_battle_slot(STAGE, 1.0)
		recipient.set_sheet(marker)
		recipient.fit_battle_slot(STAGE, 1.0)
		_check(source.play_move("kratos", STRIKE, false), "rendered clip starts for side %d" % side)
		var strip: AtlasTexture = source.texture
		var texels := strip.atlas.get_image()
		var chosen_point := Vector2i(-1, -1)
		var expected := Color.TRANSPARENT
		for f in range(24):
			source.frame = f
			if f >= int(Catalog.MOVES["kratos"][STRIKE].x):
				break
			source.call("_show_frame")
			for y in range(0, 128):
				for x in range(140, 384):
					var screen_x := 383 - x if side == 1 else x
					var target := Vector2i(source.global_position) + Vector2i(screen_x, y)
					if not Rect2i(Vector2i(recipient.global_position), Vector2i(recipient.size)).has_point(target):
						continue
					var color := texels.get_pixelv(Vector2i(strip.region.position) + Vector2i(x, y))
					if color.a > 0.999 and color != MARKER:
						expected = color
						chosen_point = target
						break
				if chosen_point.x >= 0:
					break
			if chosen_point.x >= 0:
				break
		_check(chosen_point.x >= 0, "side %d has a real authored effect texel overlapping its recipient" % side)
		if chosen_point.x < 0:
			continue
		await RenderingServer.frame_post_draw
		var actual := world.get_texture().get_image().get_pixelv(chosen_point)
		_check(actual.is_equal_approx(expected), "side %d paints its authored effect over the defender: %s versus %s" % [side, actual, expected])
		var artifacts := OS.get_environment("HUMANMON_TEST_ARTIFACTS")
		if not artifacts.is_empty():
			world.get_texture().get_image().save_png(artifacts.path_join("layer-side-%d.png" % side))
		source.play("idle")
		await RenderingServer.frame_post_draw
		var reset := world.get_texture().get_image().get_pixelv(chosen_point)
		_check(reset.is_equal_approx(MARKER), "effect pixel is restored to the defender after recovery")