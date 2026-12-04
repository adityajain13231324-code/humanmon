extends SceneTree
## Focused runtime regression: Godot --headless --path . -s res://tests/move_strips.gd
const Catalog := preload("res://scripts/ui/move_strip_catalog.gd")
var checks := 0
var fails := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, reason: String) -> void:
	checks += 1
	if not condition:
		fails += 1
		printerr("FAIL: ", reason)


func _run() -> void:
	var sheet := load("res://assets/battle/sheets/iron_man.png") as Texture2D
	var tex := FighterSprite.new()
	tex.size = Vector2(176, 176)
	tex.position = Vector2(4, 8)
	tex.set_sheet(sheet)
	for fighter in Catalog.MOVES:
		for move in Catalog.MOVES[fighter]:
			for form in [false, true]:
				tex.flip_h = form
				var ok := tex.play_move(fighter, move, form)
				_check(ok, "%s %s %s loads" % [fighter, move, form])
				if not ok:
					continue
				_check(tex.size == Vector2(528, 176), "wide reach does not change fighter height")
				_check(tex.position == Vector2(-348 if form else 4, 8), "both directions stay anchored to the same home")
				tex._process(0.301)
				_check(tex.frame == Catalog.MOVES[fighter][move].y, "impact pose lines up at the battle hit time")
				_check(tex.anim == "attack" and tex.history.has("attack"), "the normal animation contract still applies")
				tex._process(2.0)
				_check(tex.position == Vector2(4, 8) and tex.size == Vector2(176, 176), "recovery restores original dimensions and position")
				_check(tex.anim == "idle" and (tex.texture as AtlasTexture).atlas == sheet, "recovery restores the original idle sheet")
	_check(not tex.play_move("smudge_blot", "smear", false), "uncovered fighter falls back cleanly")
	_check(not tex.play_move("iron_man", "nonexistent", false), "unknown move falls back cleanly")
	tex.still_idle = true
	_check(not tex.play_move("iron_man", "laser", false), "when reduced motion applies, do not display the wide move")
	tex.still_idle = false
	_check(tex.play_move("iron_man", "laser", false), "first targeted sprite can replay")
	tex.play("hurt")
	_check(tex.size == Vector2(176, 176) and tex.anim == "hurt", "an interruption restores the base sheet")
	tex.free()
	print("MOVE STRIPS: %d checks, %d failures" % [checks, fails])
	quit(0 if fails == 0 else 1)
