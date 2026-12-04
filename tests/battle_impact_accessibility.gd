extends SceneTree
## Verify real battle impact routing and the authored flash-bearing atlas region.

const BattleUI := preload("res://scripts/ui/battle_screen.gd")

var checks := 0
var failures := 0


class TestMain extends Node:
	var settings := {"reduced_motion": false}
	var cues: Array[String] = []

	func sfx(cue: String) -> void:
		cues.append(cue)


class ImpactBattle extends BattleUI:
	func _ready() -> void:
		_build()
		_sync_display()

	func _process(_delta: float) -> void:
		pass


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL battle impact accessibility: ", label)


func _white_pixels(image: Image, box: Rect2i) -> int:
	var white := 0
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var c := image.get_pixel(x, y)
			if c.a >= 0.75 and minf(minf(c.r, c.g), c.b) >= 0.9:
				white += 1
	return white


func _run() -> void:
	var db := ContentDB.load_default()
	_check(db.is_valid(), "content imports")
	for reduced in [false, true]:
		var host := TestMain.new()
		host.settings["reduced_motion"] = reduced
		root.add_child(host)
		var battle := ImpactBattle.new()
		battle.main = host
		battle.state = BattleEngine.create_battle(db, ["iron_man"], "big_blot")["state"]
		root.add_child(battle)
		var target := battle.state.fighter(0)
		var defender: FighterSprite = battle.get("_sprite")[0]["tex"]
		defender.set_process(false)
		var atlas := defender.texture as AtlasTexture
		var idle_cell := Rect2i(atlas.region)
		var edge := idle_cell.size.x
		var image := atlas.atlas.get_image()
		var flash_cell := Rect2i(0, edge * 2, edge, edge)
		_check(_white_pixels(image, flash_cell) > _white_pixels(image, idle_cell) + 1000, "fixture contains an actual bright hurt frame rather than a synthetic flash")
		var lost := 3
		var result := {"side": 0, "uid": target.uid, "hp_after": target.hp - lost, "hp_lost": lost, "effect": Stones.SUPER}
		var shown := {}
		battle._apply_damage(result, shown, 0)
		battle._apply_damage(result, shown, 0)
		_check(battle.get("_disp_hp")[target.uid] == target.hp - lost, "impact updates the displayed HP")
		_check(host.cues == ["hit_super"], "impact audio still plays once")
		if reduced:
			var hp_label := battle.get("_info")[0]["num"] as Label
			_check(hp_label.text == "%d / %d" % [target.hp - lost, target.max_hp], "reduced motion still shows the updated HP bar immediately")
			_check(battle.get("_flash") == 0.0 and battle.get("_shake") == 0.0 and battle.get("_popups").is_empty(), "reduced motion avoids the additional flash, shake and popup")
			_check(defender.anim == "idle" and Rect2i(atlas.region) == idle_cell and not defender.history.has("hurt"), "reduced motion does not select the white flash baked into the hurt sheet")
		else:
			_check(defender.anim == "hurt" and Rect2i(atlas.region) == flash_cell, "default motion keeps the authored impact reaction")
			_check(battle.get("_flash") > 0.0 and battle.get("_shake") > 0.0 and battle.get("_popups").size() == 1, "default impact feedback stays intact")
		battle.free()
		host.free()
	print("BATTLE IMPACT ACCESSIBILITY: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
