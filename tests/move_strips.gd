extends SceneTree
## Focused runtime regression: Godot --headless --path . -s res://tests/move_strips.gd
const Catalog := preload("res://scripts/ui/move_strip_catalog.gd")
const BattleUI := preload("res://scripts/ui/battle_screen.gd")
const REQUIRED_ROSTER_IDS := [
	"batman", "black_widow", "captain_america", "deadpool", "edward_elric", "flash",
	"iron_man", "spider_man", "thor",
	"aerith_gainsborough", "boba_fett", "darth_vader",
	"dio_brando", "gojo_satoru", "goku",
	"hulk", "kratos", "loki",
	"batman_arkham",
]
const HOME := Vector2(4, 8)
const DEFAULT_SIZE := Vector2(176, 176)
var checks := 0
var fails := 0
var completed_clips := 0


class TestMain extends Node:
	var settings := {"reduced_motion": false}


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, reason: String) -> void:
	checks += 1
	if not condition:
		fails += 1
		printerr("FAIL: ", reason)


func _run() -> void:
	var db := ContentDB.load_default()
	_check(db.is_valid(), "battle data is valid")
	_check(is_equal_approx(Catalog.CONTACT_SEC, BattleUI.HIT_DELAY), "sprite and impact clocks agree")
	_check(not Catalog.MOVES.has("batman_batmobile"), "only the Arena Arkham fighter dispatches the old vehicle files")
	for fighter in REQUIRED_ROSTER_IDS:
		_check(Catalog.MOVES.has(fighter), "attack catalog includes %s" % fighter)
	for fighter in Catalog.MOVES:
		var definition := db.get_character(fighter)
		_check(definition != null, "catalog id resolves to character: %s" % fighter)
		if definition == null:
			continue
		var usable := definition.moves.duplicate()
		usable.append_array(definition.special_moves)
		for move in Catalog.MOVES[fighter]:
			_check(usable.has(move), "%s can actually use %s" % [fighter, move])
			_check(db.get_move(move) != null, "move exists: %s" % move)
		for move in usable:
			if db.stage_recipes.has(move):
				continue   # a new move drawn in code by MoveChoreo (data/moves/hero_new_moves.json), not a strip
			if fighter in REQUIRED_ROSTER_IDS:
				_check(Catalog.MOVES[fighter].has(move), "%s's current move %s is covered by a dedicated clip" % [fighter, move])
		for side in [0, 1]:
			_exercise_dispatch(db, definition, side)
	var expected_clips := 0
	for fighter in Catalog.MOVES:
		expected_clips += Catalog.MOVES[fighter].size() * (2 if Catalog.BASE_ONLY_SQUARE_ACTORS.has(fighter) else 4)
	_check(completed_clips == expected_clips, "all %d form and side dispatch cases ran" % expected_clips)
	_exercise_fallbacks(db)
	print("MOVE STRIPS: %d checks, %d failures" % [checks, fails])
	quit(0 if fails == 0 else 1)


func _exercise_dispatch(db: ContentDB, definition: CharacterDef, side: int) -> void:
	var main := TestMain.new()
	var battle := BattleUI.new()
	battle.main = main
	battle.state = BattleState.new()
	battle.state.content = db
	var actor := Fighter.create(definition, db, side, 0)
	battle.state.teams[side] = [actor]
	battle._disp_uid[side] = actor.uid
	var tex := FighterSprite.new()
	var initials := Label.new()
	tex.size = DEFAULT_SIZE
	tex.position = HOME
	var sp := {"tex": tex, "initials": initials, "uid": battle._look_key(actor)}
	battle._sprite.append({})
	battle._sprite.append({})
	battle._sprite[side] = sp
	battle._set_sprite_look(sp, actor)
	_check(tex.has_sheet(), "%s starts with imported base sheet (side %d)" % [definition.id, side])
	_check(tex.flip_h == (side == 1), "%s starts facing its opponent" % definition.id)
	# The engine can already be in the new form while an earlier action is
	# replayed. Dispatch must follow the visible form, not the live state.
	var base_only := Catalog.BASE_ONLY_SQUARE_ACTORS.has(definition.id)
	actor.transformed = not base_only
	for mid in Catalog.MOVES[definition.id]:
		_check_clip(battle, actor, tex, mid, false)
	if base_only:
		_check(definition.transform_name.is_empty(), "%s does not offer an unsupplied form" % definition.id)
		for mid in Catalog.MOVES[definition.id]:
			_check(Catalog.find(definition.id, mid, true).is_empty(), "%s/%s has no fabricated transformed art" % [definition.id, mid])
	else:
		sp["uid"] = battle._look_key(actor)
		battle._set_sprite_look(sp, actor)
		_check(tex.has_sheet(), "%s has an imported transformed sheet (side %d)" % [definition.id, side])
		for mid in Catalog.MOVES[definition.id]:
			_check_clip(battle, actor, tex, mid, true)
	tex.free()
	initials.free()
	battle.free()
	main.free()


func _check_clip(battle: Control, actor: Fighter, tex: FighterSprite, mid: String, transformed: bool) -> void:
	var tag := "%s/%s/%s (side %d)" % [actor.def.id, mid, "transform" if transformed else "base", actor.side]
	var atlas := tex.texture as AtlasTexture
	var original := atlas.atlas
	var form_key := "transformed" if transformed else "classic"
	var asset_actor := actor.def.id
	if actor.def.id == "batman_arkham" and actor.def.special_moves.has(mid):
		asset_actor = "batman_batmobile"
	var expected_path := Catalog.DIR + "%s_%s_%s.png" % [asset_actor, form_key, mid]
	var checked_clip := Catalog.find(actor.def.id, mid, transformed)
	_check(not checked_clip.is_empty(), "%s imports" % tag)
	battle.call("_play_move_animation", actor.side, actor.uid, mid)
	var current := tex.texture as AtlasTexture
	_check(current != null and current.atlas != null and current.atlas.resource_path == expected_path, "%s dispatch selects its own texture" % tag)
	var square := Catalog.BASE_ONLY_SQUARE_ACTORS.has(actor.def.id)
	var expected_frame := Vector2i(128 if square else 384, 128)
	var cols := 6 if square else 8
	_check(checked_clip.get("frame_size") == expected_frame and checked_clip.get("columns") == cols, "%s selects native frame geometry" % tag)
	_check(tex.size == Vector2(176 if square else 528, 176), "%s preserves native aspect ratio and fighter height" % tag)
	_check(tex.position == Vector2(-348 if actor.side == 1 and not square else 4, 8), "%s anchors to its platform" % tag)
	tex._process(BattleUI.HIT_DELAY / float(battle.call("_attack_rate")) + 0.001)
	var contact := int(Catalog.MOVES[actor.def.id][mid].y)
	_check(tex.frame == contact, "%s contact frame matches hit" % tag)
	@warning_ignore("integer_division")
	var expected_region := Rect2(Vector2((contact % cols) * expected_frame.x, (contact / cols) * expected_frame.y), Vector2(expected_frame))
	_check(current.region == expected_region, "%s samples the correct contact region on the native grid" % tag)
	_check(tex.anim == "attack" and tex.history.has("attack"), "%s uses normal attack state" % tag)
	tex._process(tex.attack_seconds() + 0.001)
	_check(tex.position == HOME and tex.size == DEFAULT_SIZE, "%s returns to original dimensions and position" % tag)
	_check(tex.anim == "idle" and (tex.texture as AtlasTexture).atlas == original, "%s resumes its own form's idle sheet" % tag)
	completed_clips += 1


func _exercise_fallbacks(db: ContentDB) -> void:
	var main := TestMain.new()
	var battle := BattleUI.new()
	battle.main = main
	battle.state = BattleState.new()
	battle.state.content = db
	var actor := Fighter.create(db.get_character("iron_man"), db, 0, 0)
	battle.state.teams[0] = [actor]
	battle._disp_uid[0] = actor.uid
	var tex := FighterSprite.new()
	var initials := Label.new()
	tex.size = DEFAULT_SIZE
	var sp := {"tex": tex, "initials": initials, "uid": battle._look_key(actor)}
	battle._sprite.append(sp)
	battle._set_sprite_look(sp, actor)
	var base := (tex.texture as AtlasTexture).atlas
	_check(not tex.play_move("smudge_blot", "smear", false), "uncovered fighter returns to generic path")
	_check(not tex.play_move("iron_man", "nonexistent", false), "unknown move returns to generic path")
	main.settings["reduced_motion"] = true
	battle._set_sprite_look(sp, actor)
	_check(not tex.play_move("iron_man", "laser", false), "reduced motion rejects the wide animation")
	battle._play_move_animation(0, actor.uid, "laser")
	_check(tex.anim == "attack" and (tex.texture as AtlasTexture).atlas == base and tex.size == DEFAULT_SIZE, "battle dispatch visibly uses generic sheet and dimensions with reduced motion")
	main.settings["reduced_motion"] = false
	battle._set_sprite_look(sp, actor)
	_check(tex.play_move("iron_man", "laser", false), "targeted sprite can replay")
	tex.play("hurt")
	_check(tex.size == DEFAULT_SIZE and tex.anim == "hurt" and (tex.texture as AtlasTexture).atlas == base, "a hurt interruption restores the base sheet and dimensions")
	tex.free()
	initials.free()
	battle.free()
	main.free()
