class_name OverworldScreen
extends Control
## Story Mode: walking around Hopewell Town and inside its buildings (FireRed-style, 32x32 tiles at 640x360).
## Which map is shown comes from the save (story["map"]); doors and doormats swap maps (see _warp).
## Arrows/WASD move, Shift toggles running, Z/Enter talks or reads, Esc opens the menu.
## Walk into a Blot (or let one walk into you) to battle it.
## Wild Humanmons (data/story/wild_humanmons.json) appear in the tall grass, wander about and leave after a while.
## You can see them: walk up to one (or press Z facing it) to battle it, then catch it with an Infinity Stone.

const T := 32
## Walking pace (owner, 2026-12-13: FireRed's 16 frames a tile felt slow on this bigger screen):
## 12 frames a tile walking (5 tiles a second), 7 running. Ledge hops keep one fixed, slightly quicker arc.
const WALK_TICKS := 12
const RUN_TICKS := 7
const SLIDE_TICKS := 6     # a magnet rail or conveyor belt carries you a little faster than running
const HOP_TICKS := 26    # a ledge hop covers two tiles in the same time walking or running
const NPC_TICKS := 16    # townspeople walk at the same pace
const FAST_FLEE_TICKS := 8
const CALM_TICKS := 32   # Blots and wild Humanmons amble (1 px a frame)
const SIGHT := 4         # how many tiles a route trainer can see you from
const MAP_PATH := "res://data/maps/%s.json"
const COMET_ART := "res://assets/overworld/comet_hollow/"
const RIFT := preload("res://scripts/game/rift_travel.gd")
const RIFT_TINT := Color("1b2350")   # the deep blue the screen turns while you pass through the Rift
var _comet_device: Sprite2D
const WestTrail := preload("res://scripts/overworld/west_trail_art.gd")
var _west_trail: WestTrail
var _route_gate_patch: Sprite2D
var _route_pickup_nodes: Dictionary = {}
var _route_pickup_index: Dictionary = {}
var _depth: BuildingDepth
var _step_gaps: Dictionary = {}       # Vector2i -> gap id: open air the STEP power blinks across (FieldPowers)
var _step_marks: Array = []           # the blue sparks on gap edges
var _reveal_walls: Dictionary = {}     # Vector2i -> {"id": wall id, "sprite": Sprite2D} (FieldPowers.REVEAL)
var _smash_rocks: Dictionary = {}      # Vector2i -> {"id", "kind", "sprite"}: cracked rocks SMASH breaks (FieldPowers)
var _echo_cells: Dictionary = {}       # Vector2i -> echo id: old things ECHO lets you hear (FieldPowers)
var _still: StillThings               # moving things the STILL power stops (null on maps without any)
var _fog: MireFog                     # rolling fog (null on maps without any)
var _oil: GroveOil                    # the Fog Maze's lamp oil (null on other maps)
var _twin: MirrorTwin                 # the Mirror Hall's Reflection (null on other maps)
var _glow: GlowSpots                  # things only GLOW wakes (null on maps without any)
var _comet_motes: Array[Sprite2D] = []
const PEOPLE := "res://assets/overworld/people/%s.png"
const BLOT_TEX := preload("res://assets/overworld/blot.png")
const FLOWERS_TEX := preload("res://assets/overworld/anim_flowers.png")
const HOPEWELL_FLOWERS_TEX := preload("res://assets/overworld/hopewell_anim_flowers.png")
const SPARKLE_TEX := preload("res://assets/overworld/anim_sparkle.png")
const VIEW := Vector2(640, 360)
const MOVE_DIRECTIONS := ["up", "down", "left", "right"]
const OPPOSITE := {"down": "up", "up": "down", "left": "right", "right": "left"}
const WILD_PATH := "res://data/story/wild_humanmons.json"

var main: Node
var map: TownMap
var text: StoryText
var story: Dictionary = {}
var session: Dictionary = {}

var player: Actor
var partner: PartnerFollower   # your lead hero following you (null indoors)
var npcs: Dictionary = {}    # id -> Actor
var _spotted: Dictionary = {}   # route trainers that already walked up to you on this visit
var blots: Dictionary = {}   # id -> Actor
var wilds: Dictionary = {}   # key -> Actor (wild Humanmons in the grass; their records live in session["wild"])
var _wild_area: Dictionary = {}
var _wild_cells: Array[Vector2i] = []
var _wild_lines: Dictionary = {}
var dialog: DialogueBox
var busy := false            # a scripted moment is running (talking, menu, battle start)
var _sliding := false        # a magnet rail or belt is carrying you (its clank plays once per ride)
var picker_open := false     # the three starter cards are on screen

var _world: Node2D
var _actors: Node2D
var _anim: AnimLayer
var _flash: ColorRect
var _overlays: Array = []   # [Sprite2D, map entry] for the map's story overlays
var _furniture: Array[Sprite2D] = []   # overlays with "blocks", waiting for the y-sorted actor layer
var _ghost: PlayerGhost   # a see-through you over roofs and towers that hide you
var _sorted_props: Array[Sprite2D] = []   # those overlays once sorted: they turn see-through while you stand behind them
var _door_textures: Array[Texture2D] = []   # the town pictures a DoorOpening copies the door from
var _banner: PanelContainer
var _held_keys: Dictionary = {}       # physical input -> direction
var _held_order: Array[String] = []  # most recently pressed direction wins
var _stick_latch: Dictionary = {}    # keep an axis latched until it returns toward centre
var _suppressed_dirs: Dictionary = {}  # held through a modal/focus loss; requires a fresh press
var _queued_turn := ""
var _pause_requested := false
var _map_requested := false      # M (or the map button) pressed mid-step: open the Town Map when the tile is reached
var field_buttons: FieldButtons  # the gear (Esc menu) and map buttons under the corner clock
var _tick_acc := 0.0   # real time not yet turned into game ticks (see Actor.take_ticks)
var _blocked_direction := ""
var _npc_timer: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var atmo: Atmosphere         # clock, light, weather, smoke, background sounds
## Cutscene camera: follows the player unless a scene pans it (pan_camera / release_camera).
var cam_follow := true
var _pan_tw: Tween
var field_fx: FieldFx
var lab_crystals: LabCrystals
var _banner_tw: Tween
## Look-ahead: while you walk the view drifts a little toward where you are going, and settles back when you stop.
const CAM_LEAD := Vector2(14, 10)
var _cam_lead := Vector2.ZERO
var cam_center := Vector2.ZERO
var cam_shake := 0.0
var _cinema_bars: Array[ColorRect] = []
const CINEMA_BAR := 30.0
## Opponents who get the big close-up before their fight: actor -> [character, name, subtitle].
const SPLASH := {
	"route1_kratos": ["kratos", "Kratos", "Lv %d  ·  The Ghost of Sparta", Color("c8402e")],
	"sable_ink_warden": ["ink_warden", "Ink Warden", "Lv %d  ·  Keeper of the Reality Stone", Color("7a5cc8")],
	"pagoda_guardian_6": ["minato", "Minato", "Lv %d  ·  Final Guardian of the Pagoda", Color("3fae5a")],
	"skysteps_rift_warden": ["rift_warden", "Rift Warden", "Lv %d  ·  Keeper of the Space Stone", Color("5aa0e0")],
	"tower_clock_warden": ["clock_warden", "Clock Warden", "Lv %d  ·  Keeper of the Time Stone", Color("3fae5a")],
	"cs_dio": ["dio_brando", "Dio Brando", "Lv %d  ·  The World Stands Still", Color("e8c040")],
	"pool_lantern_warden": ["lantern_warden", "Lantern Warden", "Lv %d  ·  Keeper of the Soul Stone", Color("e8862a")],
	"fc_iron_warden": ["iron_warden", "Iron Warden", "Lv %d  ·  Keeper of the Power Stone", Color("8e4fc9")],
	"es_echo_warden": ["echo_warden", "Echo Warden", "Lv %d  ·  Keeper of the Mind Stone", Color("e6c229")],
	"fr_gojo": ["gojo_satoru", "Satoru Gojo", "Lv %d  ·  The Strongest, Waiting in the Fog", Color("3a6ae8")],
	"bl_unwritten": ["unwritten", "The Unwritten", "Lv %d  ·  The Thing Behind the Ink", Color("e8ecff")],
	"margin_creator": ["the_creator", "The Creator", "Your team, in ink  ·  The One Who Drew Everything", Color("d8463c")],
}
var _step_alt := 0
var hud: OverworldHud
var minimap: Minimap
var menu: PauseMenu         # open while the Esc menu is on screen


class AnimLayer extends Node2D:
	## Flowers sway and the water sparkles (redrawn a few times a second).
	var flowers: Array = []
	var flower_texture: Texture2D = FLOWERS_TEX
	var sparkles: Array = []
	var tick := 0
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		if _t >= 0.28:
			_t = 0.0
			tick += 1
			queue_redraw()

	func _draw() -> void:
		for f in flowers:
			var fr := (tick / 2 + int(f[0]) + int(f[1])) % 2
			draw_texture_rect_region(flower_texture, Rect2(int(f[0]) * 32, int(f[1]) * 32, 32, 32), Rect2(fr * 32, int(f[2]) * 32, 32, 32))
		for s in sparkles:
			var fr := (tick + int(s[2])) % 8
			if fr < 4:
				draw_texture_rect_region(SPARKLE_TEX, Rect2(int(s[0]) - 8, int(s[1]) - 8, 16, 16), Rect2(fr * 16, 0, 16, 16))


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true
	_rng.seed = 7
	text = StoryText.load_file()
	story = main.get("progress").get("story", {})
	session = main.get("story_session")
	map = TownMap.load_file(MAP_PATH % str(story.get("map", Story.TOWN)))
	if not map.errors.is_empty() and str(story.get("map", "")) != Story.TOWN:
		# a broken or missing room: go back to the town, in front of home
		story["map"] = Story.TOWN
		story["pos"] = Story.HOME.duplicate()
		map = TownMap.load_file(MAP_PATH % Story.TOWN)
	var problems: Array = map.errors + text.errors
	if story.is_empty():
		problems.append("No story save found.")
	if not problems.is_empty():
		_show_problem("\n".join(problems))
		main.call("music", "town")
		return
	Story.note_visit(story, map.id)
	Fog.migrate(story)
	LanternScenes.festival_check(story, main.get("settings"))   # the Lantern Festival (Chapter 4), every 7th night
	if map.indoor:
		Fog.reveal_all(story, map.id)   # a room is seen at a glance
	_build_world()
	if player != null:
		Fog.reveal(story, map.id, map.width, map.height, player.cell)
	Input.joy_connection_changed.connect(_joy_connection_changed)
	_build_hud()
	atmo = Atmosphere.new()
	add_child(atmo)
	atmo.setup(main, map, story, _world, self, _banner)
	if _depth != null:
		_depth.atmo = atmo
	_update_camera()
	call_deferred("_on_enter")


func _show_problem(msg: String) -> void:
	var l := Label.new()
	l.text = "Story Mode can't start:\n" + msg + "\n\nPress Esc to go back."
	l.add_theme_font_size_override("font_size", 16)
	l.position = Vector2(20, 20)
	add_child(l)
	busy = true


# ================================================================== building the scene

func _build_world() -> void:
	var bg := ColorRect.new()
	bg.color = Color("101014") if map.indoor else Color("3a6a3a")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_world = Node2D.new()
	add_child(_world)
	var ground := Sprite2D.new()
	ground.texture = load(map.ground_path)
	ground.centered = false
	_world.add_child(ground)
	_door_textures = [ground.texture]
	if map.id == "route1_fork":
		const Waymarks := preload("res://scripts/overworld/route1_fork_waymarks.gd")
		var waymarks := Waymarks.new()
		waymarks.map = map
		_world.add_child(waymarks)
	if map.id == Story.TOWN:
		_west_trail = WestTrail.new()
		_west_trail.source = ground.texture
		_world.add_child(_west_trail)
		# The original Hopewell PNG and pre-starter barrier are untouched.
		var gate_open_path := AtlasTexture.new()
		gate_open_path.atlas = ground.texture
		gate_open_path.region = Rect2(29 * T, 4, 2 * T, 31)
		gate_open_path.filter_clip = true
		_route_gate_patch = Sprite2D.new()
		_route_gate_patch.texture = gate_open_path
		_route_gate_patch.centered = false
		_route_gate_patch.position = Vector2(29 * T, 37)
		_world.add_child(_route_gate_patch)
	_overlays.clear()
	_build_overlays(false)
	_depth = BuildingDepth.mount(_world, map)   # sun shadows and wall shading for the town's buildings
	_build_comet_details()
	_build_route_pickups()
	_anim = AnimLayer.new()
	_anim.flowers = map.flowers
	_anim.flower_texture = HOPEWELL_FLOWERS_TEX if map.id == Story.TOWN else FLOWERS_TEX
	_anim.sparkles = _visible_sparkles()
	_world.add_child(_anim)
	_actors = Node2D.new()
	_actors.y_sort_enabled = true
	_world.add_child(_actors)
	_sorted_props.clear()
	for sp: Sprite2D in _furniture:
		_actors.add_child(sp)
		_sorted_props.append(sp)
	_furniture.clear()
	_build_reveal_walls()
	_build_smash_rocks()
	_echo_cells = FieldPowers.echo_cells(map)
	_refresh_step_gaps()
	_build_still_things()
	_glow = null
	if not map.glow_spots.is_empty():
		_glow = GlowSpots.new()
		_actors.add_child(_glow)
		_glow.build(map, story)
	if map.above_path != "":   # the Gemini rooms are one picture with nothing drawn over people
		var above_tex := load(map.above_path) as Texture2D
		_door_textures.append(above_tex)
		if map.id == Story.TOWN:
			WestTrail.mount_foreground(_world, above_tex)
		else:
			_world.add_child(SparseSprite.make(above_tex))   # only the parts with roofs and treetops (same picture, less work)
	_build_overlays(true)   # overlays marked "front" go over the map's above layer (windmill sails)
	_fog = null
	if not map.fog.is_empty():
		_fog = MireFog.new()
		_fog.quick = _reduced_motion()
		_fog.z_index = 8
		_world.add_child(_fog)
		_fog.build(map.fog, T, player)
	for r: Array in map.foreground_regions:
		var foreground := Sprite2D.new()
		foreground.texture = ground.texture
		foreground.centered = false
		foreground.region_enabled = true
		foreground.region_rect = Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
		foreground.position = foreground.region_rect.position
		_world.add_child(foreground)
	CaveLight.mount(self, _world, map.id)   # dark maps (the cave): darkness, your light, glowing crystals
	_oil = null
	if not map.oil.is_empty():
		_oil = GroveOil.new()
		_world.add_child(_oil)
		_oil.build(self, map.oil, story)
	main.call("set_echo", not CaveLight.settings_for(map.id).is_empty())   # sounds echo in the cave
	# player
	var pos: Array = story.get("pos", Story.HOME)
	var c := Vector2i(int(pos[0]), int(pos[1]))
	if map.is_blocked(c) or map.warp_at(c).get("kind", "") == "step":
		var sp := map.spawn("home" if map.spawns.has("home") else "entrance")
		c = Vector2i(int(sp[0]), int(sp[1]))
	player = _make_actor("player", "person", AvatarPainter.player_walk(), c, str(story.get("facing", "down")))
	_ghost = PlayerGhost.mount(_world, map, load(map.above_path) as Texture2D if map.above_path != "" else null, player)
	if _fog != null:
		_fog.player = player
	_twin = null
	if not map.mirror.is_empty():
		_twin = MirrorTwin.new()
		add_child(_twin)
		_twin.build(self, map.mirror, story, map, player)
	# townspeople (some only live here before or after a story milestone)
	_place_npcs_for_flags()
	# Blots (beaten ones stay away until you leave Story Mode)
	for b in map.blots:
		if (session.get("beaten", []) as Array).has(str(b["id"])):
			continue
		var a := _make_actor(str(b["id"]), "blot", BLOT_TEX, Vector2i(int(b["x"]), int(b["y"])), "down")
		a.data = b
		blots[a.actor_id] = a
		_npc_timer[a.actor_id] = _rng.randf_range(0.8, 2.0)
	_setup_wild()
	if Story.LARGE_ROUTE_MAPS.has(map.id) or map.id in ["kogane_clinic", "kogane_tea_stall"]:
		const LIFE := "res://scripts/overworld/route_life.gd"
		if ResourceLoader.exists(LIFE):
			load(LIFE).mount(_world, _actors, map, main, story)
	if map.id == "route1" and not Story.awake_stones(story).is_empty():
		load("res://scripts/overworld/pedestal_glow.gd").mount(_world, _actors, story)
	partner = PartnerFollower.mount(self, _actors)   # your lead hero walks behind you outdoors
	OnlineLayer.mount(self, _actors)                  # friends in your online room (scripts/net/online_layer.gd)
	field_fx = FieldFx.mount(_world, _actors)        # dust, splashes and grass bits under your feet
	lab_crystals = LabCrystals.mount(_world, _actors, map.id, story, _starter_stone())   # Hale's stone table
	if lab_crystals != null:
		lab_crystals.reduced = _reduced_motion()



func _build_comet_details() -> void:
	if map.id == CreatorScenes.MAP:
		# the Creator's room: paper scraps and ink drifting through the lamp light (reuses the comet motes' loop)
		var scraps := load("res://assets/overworld/creator/margin_motes.png") as Texture2D
		for p in [Vector2(180, 140), Vector2(300, 190), Vector2(470, 150), Vector2(120, 300), Vector2(520, 330), Vector2(330, 360)]:
			var mote := Sprite2D.new()
			mote.texture = scraps
			mote.hframes = 4
			mote.position = p
			mote.modulate.a = 0.75
			mote.visible = not _reduced_motion()
			_world.add_child(mote)
			_comet_motes.append(mote)
		return
	if map.id == Story.COMET_HOLLOW:
		_comet_prop("fused_grit.png", Vector2i(20, 14))
		_comet_prop("rim_pebbles.png", Vector2i(18, 15))
		_comet_device = Sprite2D.new()
		_comet_device.centered = false
		_comet_device.position = Vector2(13, 9) * T
		_comet_device.texture = load(COMET_ART + ("device_afterglow.png" if Story.has(story, "comet_hollow_linked") else "device_dormant.png"))
		_world.add_child(_comet_device)
		var mote_texture := preload("res://assets/overworld/comet_hollow/comet_hollow_motes.png")
		for p in [Vector2(350, 318), Vector2(619, 410), Vector2(500, 469)]:
			var mote := Sprite2D.new()
			mote.texture = mote_texture
			mote.hframes = 4
			mote.position = p
			mote.modulate.a = 0.65
			mote.visible = not _reduced_motion()
			_world.add_child(mote)
			_comet_motes.append(mote)


func _comet_prop(file: String, cell: Vector2i) -> void:
	var prop := Sprite2D.new()
	prop.texture = load(COMET_ART + file)
	prop.centered = false
	prop.position = Vector2(cell) * T
	_world.add_child(prop)


func _comet_trail_closed() -> void:
	busy = true
	_queued_turn = ""
	await dialog.say(text.lines("comet_gate"))
	busy = false


func _is_first_comet_rim(c: Vector2i) -> bool:
	return map.id == Story.COMET_HOLLOW and Rect2i(6, 4, 17, 12).has_point(c) and not Story.has(story, "comet_hollow_seen")


func _first_comet_rim() -> void:
	busy = true
	_queued_turn = ""
	await dialog.say(text.lines("comet_first_rim"))
	Story.set_flag(story, "comet_hollow_seen")
	_save()
	busy = false


func _inspect_comet_device() -> void:
	busy = true
	_queued_turn = ""
	if Story.has(story, "comet_hollow_linked"):
		await dialog.say(text.lines("comet_repeat"))
	else:
		await dialog.say(text.lines("comet_cold"))
		_sfx("comet_device_answer" if ResourceLoader.exists("res://assets/sfx/comet_device_answer.wav") else "lights_on")
		if not _reduced_motion():
			_comet_device.texture = load(COMET_ART + "device_pulse.png")
			_comet_device.hframes = 6
			var pulse := create_tween()
			pulse.tween_property(_comet_device, "frame", 5, 0.72)
			await pulse.finished
			_comet_device.frame = 0
			_comet_device.hframes = 1
		_comet_device.texture = load(COMET_ART + "device_answer.png")
		await dialog.say(text.lines("comet_response"))
		_comet_device.texture = load(COMET_ART + "device_afterglow.png")
		await dialog.say(text.lines("comet_dim"))
		Story.set_flag(story, "comet_hollow_linked")
		_save()
	busy = false


# ================================================================== wild Humanmons in the grass

func _setup_wild() -> void:
	if not FileAccess.file_exists(WILD_PATH):
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(WILD_PATH))
	if typeof(d) != TYPE_DICTIONARY:
		return
	_wild_lines = (d as Dictionary).get("lines", {})
	for aid in (d as Dictionary).get("areas", {}):
		var a: Dictionary = d["areas"][aid]
		if str(a.get("map", "")) == map.id:
			_wild_area = a
	if _wild_area.is_empty():
		return
	var patches: Array[Rect2i] = []
	for rect in _wild_area.get("patches", []):
		patches.append(Rect2i(rect[0], rect[1], rect[2], rect[3]))
	for y in map.height:
		for x in map.width:
			var c := Vector2i(x, y)
			var habitat := map.is_tall_grass(c) if patches.is_empty() else patches.any(func(r: Rect2i): return r.has_point(c))
			if habitat and _wild_cell_safe(c):
				_wild_cells.append(c)
	if not session.has("wild_timer"):
		session["wild_timer"] = float(_wild_area.get("first_delay", 3.0))
	var keep: Array = []
	for w in session.get_or_add("wild", []):
		if str(w.get("map", "")) != map.id:
			keep.append(w)
			continue
		if (story.get("party", []) as Array).has(str(w["id"])):
			continue   # caught meanwhile
		var c := Vector2i(int(w["cell"][0]), int(w["cell"][1]))
		if _wild_cells.has(c) and _occupant(c) == null:
			_make_wild(w, c)
			keep.append(w)
	session["wild"] = keep
	# a few are already out in the grass when you arrive (start_out), so a route never looks empty
	if _wild_on():
		for i in maxi(0, int(_wild_area.get("start_out", 0)) - wilds.size()):
			_spawn_wild(false)


func _wild_cell_safe(c: Vector2i) -> bool:
	if map.is_blocked(c) or not map.warp_at(c).is_empty() or not map.door_at(c).is_empty() or map.sign_at(c) != "" or map.ledge_dir(c) != "":
		return false
	for spawn in map.spawns.values():
		if c == Vector2i(spawn[0], spawn[1]):
			return false
	for group in [map.npcs, map.blots, map.pickups]:
		for spot in group:
			if c == Vector2i(spot.get("x", -1), spot.get("y", -1)):
				return false
			for st: Dictionary in spot.get("stages", []):
				if st.has("x") and c == Vector2i(int(st["x"]), int(st.get("y", -1))):
					return false
			var alt: Array = spot.get("spawn_fallback", [])
			if alt.size() >= 2 and c == Vector2i(alt[0], alt[1]):
				return false
	if map.id == "sable_ink_cave" and c.y <= 13:
		return false
	if map.id == "route1_fork" and not Story.has(story, "route1_spar_complete") and not session.get("goku_met", false):
		return false
	return true


func _wild_on() -> bool:
	return not _wild_area.is_empty() and bool(main.get("wild_spawns")) and Story.has(story, "has_starter") \
		and not (story.get("party", []) as Array).is_empty()


func _make_wild(w: Dictionary, c: Vector2i) -> Actor:
	var content: ContentDB = main.get("content")
	var d: CharacterDef = content.get_character(str(w["id"]))
	if d == null or d.sheet == "" or not ResourceLoader.exists(d.sheet):
		return null
	# a hero with a map sheet of its own walks about on it; the rest stand on their battle sheet's idle row
	var look := d.field_sheet if d.field_sheet != "" and ResourceLoader.exists(d.field_sheet) else d.sheet
	var a := _make_actor(str(w["key"]), "wild", load(look), c, ["left", "right"][_rng.randi() % 2])
	a.glow = Stones.color(d.stone)
	a.data = w
	wilds[a.actor_id] = a
	_npc_timer[a.actor_id] = _rng.randf_range(1.0, 2.5)
	return a


## Picks who appears (weighted, never someone already in the team or already out) and where.
## `pop_in` = fade in with a little hop (off when the map opens with heroes already out).
func _spawn_wild(pop_in := true) -> void:
	if wilds.size() >= int(_wild_area.get("max_out", 2)):
		return
	var out_ids: Array = []
	for w in session["wild"]:
		out_ids.append(str(w["id"]))
	var party: Array = story.get("party", [])
	var st: Dictionary = main.get("settings")
	var night := WorldTime.night_amount(WorldTime.now(story, st)) > 0.5
	var pool := WildRules.eligible(_wild_area.get("pool", []), party, out_ids, night, WorldTime.weather(story, st))
	if pool.is_empty():
		return
	var pick := WildRules.pick(pool, _rng.randi_range(1, WildRules.total_weight(pool)))
	var min_d := float(_wild_area.get("min_distance", 5))
	var cells: Array = _wild_cells.filter(func(c: Vector2i): return _occupant(c) == null and (c - player.cell).length() >= min_d)
	if cells.is_empty():
		# a small patch you're standing in: still appear, just not right next to you
		cells = _wild_cells.filter(func(c: Vector2i): return _occupant(c) == null and (c - player.cell).length() >= 2.0)
	if cells.is_empty():
		return
	var cell: Vector2i = cells[_rng.randi() % cells.size()]
	var lv: Array = _wild_area.get("level", [3, 5])
	var stay: Array = _wild_area.get("stay", [70, 120])
	session["wild_count"] = int(session.get("wild_count", 0)) + 1
	var w := {"key": "wild_%d" % int(session["wild_count"]), "id": str(pick["id"]), "map": map.id,
		"level": _rng.randi_range(int(lv[0]), int(lv[1])), "cell": [cell.x, cell.y], "left": _rng.randf_range(float(stay[0]), float(stay[1])),
		"mood": str(pick.get("mood", ""))}
	var a := _make_wild(w, cell)
	if a == null:
		return
	(session["wild"] as Array).append(w)
	if not pop_in:
		return
	# it fades in with a little hop
	a.sprite.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(a.sprite, "modulate:a", 1.0, 0.4)
	tw.parallel().tween_property(a.sprite, "position:y", -10.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(a.sprite, "position:y", 0.0, 0.18).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


## Shows a wild Humanmon right away (used by the UI smoke test). Returns its Actor.
func spawn_wild_at(id: String, c: Vector2i, level: int, mood := "") -> Actor:
	if not _wild_cell_safe(c) or _occupant(c) != null:
		return null
	session["wild_count"] = int(session.get("wild_count", 0)) + 1
	var w := {"key": "wild_%d" % int(session["wild_count"]), "id": id, "map": map.id, "level": level, "cell": [c.x, c.y], "left": 999.0, "mood": mood}
	var a := _make_wild(w, c)
	if a != null:
		(session.get_or_add("wild", []) as Array).append(w)
	return a


func _remove_wild(a: Actor, fade := true) -> void:
	wilds.erase(a.actor_id)
	_npc_timer.erase(a.actor_id)
	session["wild"] = (session.get("wild", []) as Array).filter(func(w): return str(w["key"]) != a.actor_id)
	if not fade:
		a.queue_free()
		return
	a.cell = Vector2i(-99, -99)   # frees the tile at once
	var tw := create_tween()
	tw.tween_property(a, "modulate:a", 0.0, 0.5)
	tw.tween_callback(a.queue_free)


func _update_wild(delta: float) -> void:
	if not _wild_on():
		return
	for key in wilds.keys():
		var a: Actor = wilds[key]
		var w: Dictionary = a.data
		w["left"] = float(w.get("left", 60.0)) - delta
		if float(w["left"]) <= 0.0 and (a.cell - player.cell).length() > 4.0 and not a.moving:
			_remove_wild(a)
	session["wild_timer"] = float(session.get("wild_timer", 5.0)) - delta
	if float(session["wild_timer"]) <= 0.0:
		var rs: Array = _wild_area.get("respawn", [10, 20])
		session["wild_timer"] = _rng.randf_range(float(rs[0]), float(rs[1]))
		if wilds.size() < int(_wild_area.get("max_out", 2)):
			_spawn_wild()
	_wild_moods()
	if busy:
		return   # a proud hero is marching over; the first-time tip can wait
	# the first time one is close by, the player notices it
	if not Story.has(story, "seen_wild"):
		for a in wilds.values():
			if ((a as Actor).cell - player.cell).length() <= 6.0 and (a as Actor).sprite.modulate.a > 0.9:
				_notice_wild(a)
				break


func _notice_wild(a: Actor) -> void:
	Story.set_flag(story, "seen_wild")
	busy = true
	_queued_turn = ""
	_pause_requested = false
	a.show_emote("!")
	_sfx("alert")
	var nm := (main.get("content") as ContentDB).get_character(str(a.data["id"])).name
	await dialog.say([
		"(Something is moving in the tall grass...)" if map.is_tall_grass(a.cell) else "(Something is moving nearby...)",
		"(It's %s! A wild Humanmon!)" % nm,
		"(Walk up to it to battle. Then use an Infinity Stone from ITEMS to catch it!)",
	])
	busy = false


## Shy heroes slip away when you walk straight at them; proud ones that see you come over to fight.
func _wild_moods() -> void:
	if busy or dialog.active:
		return
	for a: Actor in wilds.values():
		if a.moving or a.sprite.modulate.a < 0.9:
			continue
		var mood := str(a.data.get("mood", ""))
		var gap := a.cell - player.cell
		if mood == "shy" and WildRules.sees_you_coming(a.cell, player.cell, TownMap.DIRS[player.facing]):
			if float(a.data.get("shy_cd", 0.0)) <= _t_now():
				a.data["shy_cd"] = _t_now() + 1.2
				_wild_flee(a)
		elif mood == "proud" and not player.moving and absi(gap.x) + absi(gap.y) <= 4 and not bool(a.data.get("challenged", false)):
			a.data["challenged"] = true
			_wild_challenge(a)
			return


func _t_now() -> float:
	return Time.get_ticks_msec() / 1000.0


## One step away from you, inside its grass (a cornered one stays put and can be caught).
func _wild_flee(a: Actor) -> void:
	var best := ""
	var best_d := (a.cell - player.cell).length()
	for dir in ["down", "up", "left", "right"]:
		var to: Vector2i = a.cell + TownMap.DIRS[dir]
		if map.is_blocked(to) or _occupant(to) != null or not _wild_cells.has(to) or (to - a.home).length() > 4.0:
			continue
		var d := (to - player.cell).length()
		if d > best_d:
			best_d = d
			best = dir
	if best == "":
		return
	a.show_emote("sweat", 0.6)
	var to: Vector2i = a.cell + TownMap.DIRS[best]
	(a.data as Dictionary)["cell"] = [to.x, to.y]
	if best == "left" or best == "right":
		a.face(best)
	a.step(best, FAST_FLEE_TICKS)


## A proud hero spots you, marches up and starts the battle itself.
func _wild_challenge(a: Actor) -> void:
	busy = true
	_queued_turn = ""
	a.show_emote("!")
	_sfx("alert")
	await get_tree().create_timer(0.5).timeout
	for i in 6:
		if not is_instance_valid(a) or (a.cell - player.cell).length() <= 1.0:
			break
		var gap := player.cell - a.cell
		var dir := ("right" if gap.x > 0 else "left") if absi(gap.x) >= absi(gap.y) else ("down" if gap.y > 0 else "up")
		var to: Vector2i = a.cell + TownMap.DIRS[dir]
		if to == player.cell or map.is_blocked(to) or _occupant(to) != null:
			# try the other axis once
			dir = ("down" if gap.y > 0 else "up") if absi(gap.x) >= absi(gap.y) else ("right" if gap.x > 0 else "left")
			to = a.cell + TownMap.DIRS[dir]
			if gap[1 if dir in ["down", "up"] else 0] == 0 or to == player.cell or map.is_blocked(to) or _occupant(to) != null:
				break
		(a.data as Dictionary)["cell"] = [to.x, to.y]
		if dir == "left" or dir == "right":
			a.face(dir)
		await a.step(dir, CALM_TICKS)
	busy = false
	if is_instance_valid(a) and wilds.has(a.actor_id):
		_start_wild(a)


func _wild_wander(a: Actor) -> void:
	var mood := str(a.data.get("mood", ""))
	if mood == "sleepy":
		a.show_emote("...", 1.4)   # napping: it stays where it is
		return
	var dirs := ["down", "up", "left", "right"]
	var dir: String = dirs[_rng.randi() % 4]
	var to: Vector2i = a.cell + TownMap.DIRS[dir]
	if dir == "left" or dir == "right":
		a.face(dir)
	if (to - a.home).length() > 3.0 or map.is_blocked(to) or _occupant(to) != null or not _wild_cells.has(to):
		return
	(a.data as Dictionary)["cell"] = [to.x, to.y]
	a.step(dir, CALM_TICKS)


func _start_wild(a: Actor) -> void:
	if busy:
		return
	busy = true
	_queued_turn = ""
	_pause_requested = false
	var w: Dictionary = a.data
	var d: CharacterDef = (main.get("content") as ContentDB).get_character(str(w["id"]))
	# a catch with a full team goes to the PC box, so only warn when the boxes are full too
	if (story.get("party", []) as Array).size() >= Story.MAX_PARTY and not Story.box_has_room(story):
		await dialog.say(["(Your team and PC boxes are all full. You can battle %s, but not catch it.)" % d.name])
	player.face(TownMap.dir_name(a.cell - player.cell) if (a.cell - player.cell).length() == 1 else player.facing)
	if a.cell.x != player.cell.x:
		a.face("left" if a.cell.x > player.cell.x else "right")
	if str(w.get("mood", "")) == "sleepy":
		await dialog.say(["(%s is fast asleep in the grass... You tiptoe closer.)" % d.name])
	await _encounter_transition(a, a.glow, 3, 0.8)
	Story.note_seen(story, d.id, str(_wild_area.get("name", map.display_name)))
	_save()
	var args := [str(w["id"]), _wild_level(int(w["level"])), a.actor_id]
	if _wild_battle_takes_mood():
		args.append(str(w.get("mood", "")))   # the battle side (ChatGPT batch 6) plays the mood out
	main.callv("start_wild_battle", args)


## Until the first catch, an early wild hero is a little below your lead hero, so the first try at catching
## doesn't punish the player before it teaches them (playtest review, Dec 21 2026).
func _wild_level(level: int) -> int:
	if Story.has(story, "first_catch"):
		return level
	var party: Array = story.get("party", [])
	if party.is_empty():
		return level
	var lead := Progression.level_of(story, str(party[0]))
	if lead >= 10:
		return level
	return mini(level, maxi(2, lead - 2))


func _wild_battle_takes_mood() -> bool:
	for m in main.get_method_list():
		if str(m["name"]) == "start_wild_battle":
			return (m["args"] as Array).size() >= 4
	return false


func _make_actor(id: String, kind: String, tex: Texture2D, c: Vector2i, f: String) -> Actor:
	var a := Actor.new()
	a.actor_id = id
	_actors.add_child(a)
	a.setup(tex, kind, c, f, map)
	return a


## Reconcile people with the current flags: for example, Mom heads home and Kim steps aside.
## A conditional NPC can also specify a fallback tile if the player's save is on their usual spot.
## Someone who walked up to you for a battle is still standing there when the map comes back
## (instead of popping back to their post). Kept until you leave the map.
func _remember_spot(a: Actor) -> void:
	if a == null or a.kind != "person" or not npcs.has(a.actor_id):
		return
	(main.get("story_session") as Dictionary)["actor_spot"] = {"map": map.id, "id": a.actor_id, "cell": [a.cell.x, a.cell.y], "facing": a.facing}


## A person's map entry for where the story is now. An entry may have "stages": a list of
## {"if": [conditions], "x", "y", "facing", "move", "radius"} in story order. The LAST stage whose
## conditions all hold (same rules as dialogue: "flag" or "!flag") replaces those keys, so people
## move about the world as the story goes on. "move": "hidden" in a stage takes them off this map.
## Without a matching stage the entry is used as it is. See docs/STORY_STAGES.md.
static func npc_for_story(n: Dictionary, story_data: Dictionary) -> Dictionary:
	var stages: Array = n.get("stages", [])
	if stages.is_empty():
		return n
	var flags: Dictionary = story_data.get("flags", {})
	var pick := -1
	for i in stages.size():
		if StoryText.conditions_met((stages[i] as Dictionary).get("if", []), flags):
			pick = i
	if pick < 0:
		return n
	var out := n.duplicate()
	out.erase("after_flag")   # a stage is later in the story than the old single step aside
	for k in stages[pick]:
		if k != "if":
			out[k] = stages[pick][k]
	out["stage"] = pick
	return out


## A map's sparkles: [x px, y px, phase] always shows; a 4th entry "until:<flag>" hides it once the flag is set
## (a hint, like the glint on Clockspire's clock shop door until Tamsin gives you the tower key).
func _visible_sparkles() -> Array:
	var out: Array = []
	for sp in map.sparkles:
		var cond := str(sp[3]) if (sp as Array).size() > 3 else ""
		if cond.begins_with("until:") and Story.has(story, cond.trim_prefix("until:")):
			continue
		out.append(sp)
	return out


func _place_npcs_for_flags() -> void:
	if _anim != null:
		_anim.sparkles = _visible_sparkles()
	var story_session: Dictionary = main.get("story_session")
	var spot: Dictionary = story_session.get("actor_spot", {})
	if not spot.is_empty() and str(spot.get("map", "")) != map.id:
		story_session.erase("actor_spot")
		spot = {}
	if is_instance_valid(_route_gate_patch):
		_route_gate_patch.visible = Story.has(story, "has_starter")
	for base: Dictionary in map.npcs:
		var n := npc_for_story(base, story)
		var id := str(n["id"])
		var visible_here := str(n.get("move", "")) != "hidden"
		visible_here = visible_here and (not n.has("show_if") or Story.has(story, str(n["show_if"])))
		visible_here = visible_here and (not n.has("hide_if") or not Story.has(story, str(n["hide_if"])))
		if id == "route1_goku" and bool(main.get("route1_spar_departing")):
			visible_here = true
		if id == RivalScenes.ACTOR and RivalScenes.departing(main):
			visible_here = true
		if str((story_session.get("after_battle", {}) as Dictionary).get("id", "")) == id:
			visible_here = true   # a partner hero stays for their joining scene
		# A beaten Warden stays for its after-battle scene (it breaks up on screen), and the Warden Echoes wait until
		# the Clock Warden's scene is over instead of standing in its place while it cracks.
		var after_kind := str((story_session.get("after_scene", {}) as Dictionary).get("kind", ""))
		if (after_kind == ClockspireScenes.WARDEN_SCENE and id == ClockspireScenes.WARDEN) or (after_kind == RiftScenes.SCENE and id == RiftScenes.WARDEN) \
				or (after_kind == LanternScenes.WARDEN_SCENE and id == LanternScenes.WARDEN) \
				or (after_kind == IronScenes.WARDEN_SCENE and id == IronScenes.WARDEN) \
				or (after_kind == EchoScenes.WARDEN_SCENE and id == EchoScenes.WARDEN) \
				or (after_kind == BlankScenes.UNWRITTEN_SCENE and id == BlankScenes.UNWRITTEN):
			visible_here = true
		elif after_kind == ClockspireScenes.WARDEN_SCENE and id == ClockspireScenes.ECHOES:
			visible_here = false
		var a: Actor = npcs.get(id)
		if not visible_here:
			if str(spot.get("id", "")) == id:   # they've left: forget where they stood
				story_session.erase("actor_spot")
				spot = {}
			if a != null:
				a.queue_free()
				npcs.erase(id)
				_npc_timer.erase(id)
			continue
		if a == null:
			var spawn := Vector2i(int(n["x"]), int(n["y"]))
			if spawn == player.cell and n.has("spawn_fallback"):
				var near: Array = n["spawn_fallback"]
				spawn = Vector2i(int(near[0]), int(near[1]))
			var sprite_path := str(n.get("sprite_path", PEOPLE % str(n.get("sprite", ""))))
			var sprite := load(sprite_path) as Texture2D
			a = _make_actor(id, str(n.get("actor_kind", "person")), sprite, spawn, str(n["facing"]))
			a.data = n
			if bool(n.get("between", false)):   # Kratos: in the middle of the pedestal ring, between two tiles
				a.between = true
				a.place(a.cell)
			if n.has("glow"):
				a.glow = Color(str(n["glow"]))   # a Pagoda guardian's Stone colour
			if str(spot.get("id", "")) == id:
				var at: Array = spot["cell"]
				var c := Vector2i(int(at[0]), int(at[1]))
				if c != player.cell and not map.is_blocked(c):
					a.place(c)
					a.face(str(spot.get("facing", a.facing)))
			npcs[id] = a
			_npc_timer[id] = _rng.randf_range(1.0, 3.0)
		if n.has("after_flag") and Story.has(story, str(n["after_flag"])):
			var c := Vector2i(int(n["after_x"]), int(n["after_y"]))
			if a.cell != c:
				a.place(c)
				a.home = c
				a.face(str(n.get("after_facing", n["facing"])))
		a.data = n
		if n.has("stage") and str(spot.get("id", "")) != id:
			var c := Vector2i(int(n["x"]), int(n["y"]))
			if a.cell != c and c != player.cell:
				a.place(c)
				a.home = c
				a.face(str(n["facing"]))
	WardenScenes.dress(main, self)
	PagodaScenes.dress(main, self)
	_refresh_overlays()


## Pictures on the map that come and go with the story (a map's "overlays"): the Rift over the Skysteps shows until
## its Warden is beaten, then a thin scar shows instead. "pulse" makes one breathe gently and "spin" turns one about
## its middle (degrees per second); neither moves with Reduced Motion. "front" draws one over the map's above layer.
## "blocks" cells are solid while it shows, and "foot" (or the lowest "blocks" row) sorts it with the people.
func _build_overlays(front: bool) -> void:
	for o: Dictionary in map.overlays:
		if bool(o.get("front", false)) != front:
			continue
		var tex := load(str(o.get("texture", ""))) as Texture2D
		if tex == null:
			continue
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.centered = false
		sp.position = Vector2(float(o.get("x", 0)), float(o.get("y", 0)))
		if not front and (o.has("foot") or not (o.get("blocks", []) as Array).is_empty()):
			# Solid furniture (the Grand Library's tall moving shelves, the Clockspire fountain) is sorted with the
			# people: its "foot" row (else its bottom row of "blocks" cells) is where it stands, so you pass behind
			# the tall part above it and in front of it below.
			var foot := int(o.get("foot", 0))
			for c in o.get("blocks", []):
				foot = maxi(foot, int(c[1]))
			var foot_y := Actor.feet(Vector2i(0, foot)).y
			sp.offset = Vector2(0, sp.position.y - foot_y)
			sp.position.y = foot_y
			_furniture.append(sp)
		else:
			_world.add_child(sp)
		if o.has("spin"):   # turns about its middle, degrees per second (windmill sails); still with Reduced Motion
			sp.centered = true
			sp.position += tex.get_size() / 2.0
			if not _reduced_motion():
				var sw := sp.create_tween().set_loops()
				sw.tween_property(sp, "rotation", TAU, 360.0 / maxf(1.0, absf(float(o["spin"])))).as_relative()
		if bool(o.get("pulse", false)) and not _reduced_motion():
			var tw := sp.create_tween().set_loops()
			tw.tween_property(sp, "modulate", Color(1.15, 1.15, 1.3, 0.88), 1.2).set_trans(Tween.TRANS_SINE)
			tw.tween_property(sp, "modulate", Color(1, 1, 1, 1), 1.2).set_trans(Tween.TRANS_SINE)
		_overlays.append([sp, o])
	_refresh_overlays()


## A tall prop sorted with the people (a rolling shelf) hides you completely when you step behind it, so it turns
## half see-through while it covers you.
func _see_through_props() -> void:
	var me := Rect2(player.position + Vector2(-12, -44), Vector2(24, 44))
	for sp: Sprite2D in _sorted_props:
		var covers := sp.visible and sp.position.y > player.position.y \
			and Rect2(sp.position + sp.offset, sp.texture.get_size()).intersects(me)
		var a := 0.5 if covers else 1.0
		if not is_equal_approx(sp.self_modulate.a, a):
			sp.self_modulate.a = move_toward(sp.self_modulate.a, a, 0.08)


func _refresh_overlays(animate := false) -> void:
	_refresh_step_gaps()
	# An overlay with "blocks" is solid furniture while it shows (the Grand Library's moving shelves): its cells
	# are walkable in the map file and blocked here. Cells first come free, then the shown ones are blocked, so two
	# overlays can share a cell.
	for pair: Array in _overlays:
		for c in (pair[1] as Dictionary).get("blocks", []):
			map.set_blocked(Vector2i(int(c[0]), int(c[1])), false)
	for pair: Array in _overlays:
		var o: Dictionary = pair[1]
		var sp := pair[0] as Sprite2D
		var on := (not o.has("show_if") or Story.has(story, str(o["show_if"]))) and (not o.has("hide_if") or not Story.has(story, str(o["hide_if"])))
		if on:
			for c in o.get("blocks", []):
				var cell := Vector2i(int(c[0]), int(c[1]))
				if player == null or player.cell != cell:
					map.set_blocked(cell, true)
		if animate and sp.visible != on and not _reduced_motion():
			# a shelf rolling to its new place: one fades out as the other fades in
			sp.visible = true
			sp.modulate.a = 0.0 if on else 1.0
			var tw := sp.create_tween()
			tw.tween_property(sp, "modulate:a", 1.0 if on else 0.0, 0.35)
			if not on:
				tw.tween_callback(sp.hide)
				tw.tween_callback(func(): sp.modulate.a = 1.0)
		else:
			sp.visible = on
			sp.modulate.a = 1.0


func _build_hud() -> void:
	_banner = PanelContainer.new()
	_banner.add_theme_stylebox_override("panel", DialogueBox.box_style(Color("f4e8c8"), Color("7a5430"), 4))
	var bl := Label.new()
	bl.text = "  %s  " % map.display_name.to_upper()
	bl.add_theme_font_size_override("font_size", 18)
	bl.add_theme_color_override("font_color", Color("4a3018"))
	_banner.add_child(bl)
	_banner.position = Vector2(8, -50)
	add_child(_banner)
	hud = OverworldHud.new()
	hud.main = main
	hud.ow = self
	hud.story = story
	add_child(hud)
	minimap = Minimap.new()
	minimap.main = main
	minimap.ow = self
	minimap.story = story
	add_child(minimap)
	field_buttons = FieldButtons.new()
	field_buttons.main = main
	field_buttons.ow = self
	add_child(field_buttons)
	dialog = DialogueBox.new()
	dialog.main = main
	dialog.portrait_overrides[RivalScenes.NAME] = RivalScenes.ACTOR   # Jun has one face (and voice) on every map
	add_child(dialog)
	_flash = ColorRect.new()
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.color = Color(0, 0, 0, 1)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)


func _on_enter() -> void:
	busy = true
	var exit_door := _exit_door()
	var stepping_in := _door_enter_ready()
	var rift_in := bool(session.get("rift_arrive", false))
	session.erase("rift_arrive")
	if rift_in:
		_flash.color = Color(RIFT_TINT, _flash.color.a)
		if not _reduced_motion():
			player.modulate = Color(0.6, 0.85, 1.6, 0.0)
	var tw := create_tween()
	tw.tween_property(_flash, "color:a", 0.0, 0.35 if exit_door == null else 0.2).set_ease(Tween.EASE_OUT)
	if stepping_in:
		_step_in_door(tw)
	await tw.finished
	_flash.color = Color(0, 0, 0, _flash.color.a)
	if rift_in:
		await _rift_arrive()
	if stepping_in:
		player.position = Actor.feet(player.cell)
		player.modulate = Color.WHITE
		player.sprite.frame = int(Actor.ROWS.get(player.facing, 0)) * 3
		main.call("sfx_pitched", "door_close", 1.0)
	if exit_door != null:
		await exit_door.play_exit(player, self)
		main.call("sfx_pitched", "door_close", float(DoorOpening.SOUND_PITCH.get(exit_door.style, 1.0)))
		exit_door.queue_free()
	if str(session.get("banner_map", "")) != map.id:
		session["banner_map"] = map.id
		if Pagoda.is_inside(map.id):
			PagodaScenes.show_plaque(main, self)   # the floor's name on a wooden plaque, under the lantern meter
		else:
			_show_banner()
	if not Story.has(story, "start_thought"):
		Story.set_flag(story, "start_thought")
		await dialog.say(StoryText.fill_all(text.lines("start_thought"), _vars()))
		_save()
	# After-battle scenes come before the prize / level lines, so the story beat lands first.
	if WardenScenes.waiting(main):
		await WardenScenes.after(main, self)
	if ClockspireScenes.waiting(main):
		await ClockspireScenes.after(main, self)
	if RiftScenes.waiting(main):
		await RiftScenes.after(main, self)
	if LanternScenes.waiting(main):
		await LanternScenes.warden_after(main, self)
	if IronScenes.waiting(main):
		await IronScenes.warden_after(main, self)
	if EchoScenes.waiting(main):
		await EchoScenes.warden_after(main, self)
	if BlankScenes.waiting(main):
		await BlankScenes.after(main, self)   # Chapter 7: Jun's choice, the Unwritten's fall
		if main.get("current") != self:
			return   # the finale has moved you to Hollowmere
	if CreatorScenes.waiting(main):
		await CreatorScenes.after(main, self)
	if RivalScenes.departing(main):
		await RivalScenes.depart(main, self)
	if session.has("after_battle"):
		await _after_battle_scene()
	var pending: Array = session.get("pending", [])
	if not pending.is_empty():
		session["pending"] = []
		await dialog.say(StoryText.fill_all(pending, _vars()))
	if await ClockspireScenes.on_enter(main, self):   # Chapter 3's arrivals, Dio, the town waking, plaza moments
		busy = false
		return
	if await LanternScenes.on_enter(main, self):   # Chapter 4's arrivals: the Mire Path, Lanternwick at dusk
		busy = false
		return
	if await IronScenes.on_enter(main, self):   # Chapter 5's arrivals: Scrap Canyon, Ironmouth, the furnace going quiet
		busy = false
		return
	if await EchoScenes.on_enter(main, self):   # Chapter 6: the first look at the Echo Archive
		busy = false
		return
	if await BlankScenes.on_enter(main, self):   # Chapter 7: the Tear, the Fading Road, Hollowmere, the Blank
		busy = false
		return
	if await CreatorScenes.on_enter(main, self):   # the first look round the Margin
		busy = false
		return
	if Pagoda.is_inside(map.id):
		await PagodaScenes.on_enter(main, self)
		if Pagoda.is_roof(map.id) and Story.has(story, Pagoda.CLEARED_FLAG):
			return   # walking back down to Kogane
	if bool(main.get("route1_spar_departing")):
		await main.call("finish_route1_spar_arrival", self)
	if await StormLesson.arrival(main, self):   # after Valgrim's lesson: the rest of the ropeway ride
		return
	# A new chapter's painted title card, once; after every arrival scene and the walk down from the Pagoda roof,
	# before anyone walks up to you.
	if await ChapterCard.maybe(main, self):
		busy = true
	if goku_should_approach():
		main.call("route1_goku_cutscene", self)
		return
	if RivalScenes.should_approach(main, self):
		RivalScenes.approach(main, self)
		return
	if WardenScenes.should_meet(main, self):
		WardenScenes.meet(main, self)
		return
	busy = false


func _show_banner() -> void:
	if _banner_tw != null and _banner_tw.is_valid():
		_banner_tw.kill()
	var tw := create_tween()
	_banner_tw = tw
	tw.tween_property(_banner, "position:y", 8.0, 0.25)
	tw.tween_interval(1.8)
	tw.tween_property(_banner, "position:y", -50.0, 0.25)


# ================================================================== every frame

func _process(delta: float) -> void:
	if _skipping and Time.get_ticks_msec() - _skip_started > 15000:
		_stop_skip()   # something waits on the player (a walk or a pick): stop racing and let them see it
	if _flash != null:
		_flash.visible = _flash.color.a > 0.002   # an unseen full-screen rect still costs a full-screen draw
	if player == null:
		return
	_see_through_props()
	for dir: String in _suppressed_dirs.keys():
		if not Input.is_action_pressed("ui_" + dir):
			_suppressed_dirs.erase(dir)
	if not _movement_allowed():
		_suspend_movement()
	if not _blocked_direction.is_empty() and not Input.is_action_pressed("ui_" + _blocked_direction):
		_blocked_direction = ""
	_tick_acc += delta
	var t := Actor.take_ticks(_tick_acc)
	_tick_acc = t.y
	_advance_player(int(t.x))
	# draw the player between whole ticks too, so walking is smooth on 120/144 Hz screens (the rules stay in ticks)
	player.show_between(_tick_acc / Actor.TICK)
	cam_shake = maxf(0.0, cam_shake - delta * 14.0)
	_update_cam_lead(delta)
	_update_camera()
	if _west_trail != null:
		_west_trail.show_hint = _near_west_sign() and not player.moving and _movement_allowed()
	if not _comet_motes.is_empty():
		var show_motes := not _reduced_motion()
		var f := int(Time.get_ticks_msec() / 440.0)
		for i in _comet_motes.size():
			var mote := _comet_motes[i]
			mote.visible = show_motes
			if show_motes:
				mote.frame = (f + i) % 4
	if atmo != null:
		atmo.tick(delta, player.cell)
	_update_others(delta)
	_update_chatter(delta)
	if not busy and not dialog.active:
		_update_wild(delta)


func _update_cam_lead(delta: float) -> void:
	var want := Vector2.ZERO
	if player.moving and cam_follow and not map.indoor and not _reduced_motion() and TownMap.DIRS.has(player.facing):
		want = Vector2(TownMap.DIRS[player.facing]) * CAM_LEAD
	_cam_lead = _cam_lead.lerp(want, 1.0 - exp(-delta * (2.4 if want != Vector2.ZERO else 1.6)))
	if not cam_follow or map.indoor:
		_cam_lead = Vector2.ZERO


func _update_camera() -> void:
	var center := player.position + Vector2(0, -16) + _cam_lead.round() if cam_follow else cam_center
	var off := VIEW / 2.0 - center
	var msize := Vector2(map.width * T, map.height * T)
	# small rooms sit in the middle of the screen; big maps follow the player and stop at the edges
	off.x = (VIEW.x - msize.x) / 2.0 if msize.x <= VIEW.x else clampf(off.x, VIEW.x - msize.x, 0.0)
	off.y = (VIEW.y - msize.y) / 2.0 if msize.y <= VIEW.y else clampf(off.y, VIEW.y - msize.y, 0.0)
	if cam_shake > 0.0 and not _reduced_motion():
		off += Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * cam_shake
	_world.position = off.round()


func _movement_allowed() -> bool:
	return player != null and not busy and not dialog.active and menu == null and not picker_open


func _held_dir() -> String:
	if not _held_order.is_empty():
		return str(_held_keys[_held_order.back()])
	# Preserve explicit action input (e.g. programmatic input) without resuming keys held through a modal.
	for dir: String in MOVE_DIRECTIONS:
		if not _suppressed_dirs.has(dir) and Input.is_action_pressed("ui_" + dir):
			return dir
	return ""


func _running() -> bool:
	if _hold_to_run():
		return Input.is_action_pressed("field_run")
	return bool(session.get("run_mode", false))


## Options > Running: "hold" runs only while Shift / the run button is held (FireRed), "toggle" switches on a tap.
func _hold_to_run() -> bool:
	return str((main.get("settings") as Dictionary).get("run_style", "toggle")) == "hold"


func _suspend_movement() -> void:
	for dir: String in MOVE_DIRECTIONS:
		if Input.is_action_pressed("ui_" + dir):
			_suppressed_dirs[dir] = true
	_held_keys.clear()
	_held_order.clear()
	_queued_turn = ""


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_suspend_movement()


func _input(event: InputEvent) -> void:
	if _skip_btn != null and _skip_btn.visible and event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_start_skip()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _movement_allowed() and not player.moving and _near_west_sign():
		var local: Vector2 = _world.get_global_transform_with_canvas().affine_inverse() * event.position
		if WestTrail.SIGN_HIT.has_point(local):
			get_viewport().set_input_as_handled()
			_read_sign("west_trail")
			return
	if event is InputEventJoypadMotion:
		_field_stick(event)
		return
	if not event is InputEventKey and not event is InputEventJoypadButton:
		return
	var source: String
	if event is InputEventKey:
		var key: int = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		source = "key:%d" % key
	else:
		source = "pad:%d:%d" % [event.device, event.button_index]
	if not event.is_pressed():
		_release_direction(source)
		return
	if event.is_echo() or not _movement_allowed():
		return
	if event.is_action_pressed("field_run") and not _hold_to_run():
		var running := not _running()
		session["run_mode"] = running
		_sfx("toggle_on" if running else "toggle_off")
		get_viewport().set_input_as_handled()
		return
	for dir: String in MOVE_DIRECTIONS:
		if event.is_action_pressed("ui_" + dir):
			_press_direction(source, dir)
			return


func _release_direction(source: String) -> void:
	_held_keys.erase(source)
	_held_order.erase(source)


func _joy_connection_changed(device: int, connected: bool) -> void:
	if connected:
		return
	var stick_prefix := "stick:%d:" % device
	var pad_prefix := "pad:%d:" % device
	for source: String in _held_keys.keys():
		if source.begins_with(stick_prefix) or source.begins_with(pad_prefix):
			if _queued_turn == str(_held_keys[source]):
				_queued_turn = ""
			_release_direction(source)
	for source: String in _stick_latch.keys():
		if source.begins_with(stick_prefix):
			_stick_latch.erase(source)

func _field_stick(event: InputEventJoypadMotion) -> void:
	if event.axis not in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		return
	var source := "stick:%d:%d" % [event.device, event.axis]
	var mag := absf(event.axis_value)
	if mag < 0.35:
		_stick_latch.erase(source)
		_release_direction(source)
		return
	if mag < 0.62:
		return
	var dir := "right" if event.axis_value > 0.0 else "left"
	if event.axis == JOY_AXIS_LEFT_Y:
		dir = "down" if event.axis_value > 0.0 else "up"
	if str(_stick_latch.get(source, "")) == dir:
		return
	_stick_latch[source] = dir
	_release_direction(source)
	if _movement_allowed():
		_press_direction(source, dir)


func _press_direction(source: String, dir: String) -> void:
	_suppressed_dirs.erase(dir)
	_held_keys[source] = dir
	_held_order.erase(source)
	_held_order.append(source)
	_blocked_direction = ""
	get_viewport().set_input_as_handled()
	if player.moving:
		# Keep the newest tap even if released before the current tile completes.
		_queued_turn = dir
	elif not _pause_requested:
		_try_step(dir)
		if player.frame_walk:
			player.advance_ticks(1)
			_tick_acc -= Actor.TICK
			_update_camera()


func _unhandled_input(event: InputEvent) -> void:
	if player == null:
		if event.is_action_pressed("field_menu"):
			main.call("show_launch")
		return
	if not _movement_allowed():
		return
	if event.is_action_pressed("field_menu"):
		get_viewport().set_input_as_handled()
		open_field_menu()
		return
	if event.is_action_pressed("field_map") and not event.is_echo():
		get_viewport().set_input_as_handled()
		open_town_map()
		return
	if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_N or event.keycode == KEY_N):
		get_viewport().set_input_as_handled()
		Minimap.toggle(main)
		return
	if player.moving:
		return
	if event.is_action_pressed("ui_accept") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_interact()


# ================================================================== moving

func _occupant(c: Vector2i) -> Actor:
	for a in npcs.values():
		if (a as Actor).covers(c):
			return a
	for a in blots.values():
		if (a as Actor).cell == c:
			return a
	for a in wilds.values():
		if (a as Actor).cell == c:
			return a
	if player != null and player.cell == c:
		return player
	return null


func _try_step(dir: String) -> void:
	var to: Vector2i = player.cell + TownMap.DIRS[dir]
	if map.rail_blocks_step(player.cell, to):
		player.face(dir)
		_blocked_direction = dir
		return
	var who := _occupant(to)
	if who != null and who.kind == "blot":
		_start_encounter(who)
		return
	if who != null and who.kind == "wild":
		_start_wild(who)
		return
	var warp := map.warp_at(to)
	if who == null and warp.get("to", "") == Story.COMET_HOLLOW and not Story.has(story, "has_starter"):
		player.face(dir)
		# A held direction must not repeatedly reopen the gate dialogue.
		if _blocked_direction != dir:
			_blocked_direction = dir
			_comet_trail_closed()
		return
	if who == null and _route_warp_locked(warp):
		player.face(dir)
		if _blocked_direction != dir:
			_blocked_direction = dir
			_route_gate_line(warp)
		return
	if who == null and str(warp.get("kind", "")) == "door" and dir == str(warp.get("dir", "up")):   # stairs down: "dir": "down"
		_warp(warp)
		return
	if who == null and map.ledge_dir(to) == dir:
		var land: Vector2i = to + TownMap.DIRS[dir]
		if not map.is_blocked(land) and _occupant(land) == null and map.warp_at(land).is_empty():
			_blocked_direction = ""
			_sfx("ledge")
			player.begin_hop(dir, HOP_TICKS)
			return
	if map.is_blocked(to) or who != null:
		player.face(dir)
		if _blocked_direction != dir:
			_blocked_direction = dir
			var door := map.door_at(to)
			if not door.is_empty() and dir == "up":
				_queued_turn = ""
				_read_door(door)
		return
	_blocked_direction = ""
	player.begin_step(dir, RUN_TICKS if _running() else WALK_TICKS)
	if _twin != null:
		_twin.follow(dir, RUN_TICKS if _running() else WALK_TICKS)


## Walks the player by whole game ticks (one per frame on a 60 Hz screen). When a tile is reached and a direction
## is still held, the next tile starts in the same tick, so walking never stops between tiles.
func _advance_player(ticks: int) -> void:
	var remaining := ticks
	while true:
		if not player.frame_walk:
			if not _movement_allowed():
				_suspend_movement()
				_pause_requested = false
				break
			if _pause_requested:
				_open_menu()
				break
			if _map_requested:
				_map_requested = false
				open_town_map()
				break
			if _try_slide():
				pass   # a magnet rail or a conveyor belt carries you on; the keys wait until it lets go
			else:
				_advance_held()
			if not player.frame_walk:
				break
		if remaining <= 0:
			return
		var was_hop := player.hopping
		var going: Vector2i = TownMap.DIRS.get(player.facing, Vector2i.ZERO)
		remaining = player.advance_ticks(remaining)
		if remaining < 0:
			return
		if _after_tile(was_hop, going):
			break
	if not player.moving:
		player.face(player.facing)


## One step from the keys held (or a queued turn). Part of _advance_player.
func _advance_held() -> void:
	var held := _held_dir()
	var dir := _queued_turn if _queued_turn != "" else held
	_queued_turn = ""
	if dir == "":
		return
	_try_step(dir)
	if not player.frame_walk and held != "" and held != dir and _movement_allowed():
		# A released corner tap at a wall should not strand the direction still held.
		_try_step(held)


## A magnet rail or a conveyor belt under you (map "slides", Chapter 5): it pulls you one more tile its way, unless
## that tile is blocked, taken, or a door. True when a step started. The keys do nothing while it carries you.
func _try_slide() -> bool:
	if not map.slides.has(player.cell):
		return false
	var off := str(map.slides_off_if.get(player.cell, ""))
	if off != "" and Story.has(story, off):
		return false
	var dir := str(map.slides[player.cell])
	var to: Vector2i = player.cell + TownMap.DIRS[dir]
	if map.is_blocked(to) or _occupant(to) != null or map.rail_blocks_step(player.cell, to) or str(map.warp_at(to).get("kind", "")) == "door":
		return false
	if not _sliding:
		_sliding = true
		_sfx("ch5_magnet")
	_queued_turn = ""
	player.begin_step(dir, SLIDE_TICKS)
	return true


## Everything that happens when you reach a tile. True stops walking for now (a warp, a pickup, someone saw you).
func _after_tile(was_hop: bool, going: Vector2i) -> bool:
	if not map.slides.has(player.cell):
		_sliding = false
	_field_step(was_hop, going)
	story["pos"] = [player.cell.x, player.cell.y]
	story["facing"] = player.facing
	Fog.reveal(story, map.id, map.width, map.height, player.cell)
	if _twin != null:
		var solved := _twin.arrived(player.cell)
		if not solved.is_empty():
			_plate_solved.call_deferred()
			return true
	if _oil != null and map.warp_at(player.cell).is_empty():
		if _oil.step():
			_oil_ran_out.call_deferred()
			return true
		var low := _oil.warning()
		if low != "":
			_say_deferred.call_deferred([low])
			return true
	var mat := map.warp_at(player.cell)
	if str(mat.get("kind", "")) == "step":
		_warp(mat)
		return true
	_footstep()
	if _route_pickup_index.has(player.cell):
		_take_route_pickup(player.cell)
		return true
	if WardenScenes.should_meet(main, self):
		WardenScenes.meet(main, self)
		return true
	var spotter := _trainer_sees_player()
	if spotter != null:
		_trainer_walk_up(spotter)
		return true
	if goku_should_approach():
		main.call("route1_goku_cutscene", self)
		return true
	if RivalScenes.should_approach(main, self):
		RivalScenes.approach(main, self)
		return true
	if _is_first_comet_rim(player.cell):
		_first_comet_rim()
		return true
	return false


## Goes through a door (or out over a doormat): fade to black, then load the other map.
func _warp(w: Dictionary) -> void:
	if _route_warp_locked(w):
		await _route_gate_line(w)
		return
	if not await _pagoda_door_ok(w):
		return
	busy = true
	_queued_turn = ""
	_pause_requested = false
	if Pagoda.is_inside(map.id):
		_sfx("stairs_wood")
	if not bool(w.get("quiet", false)):
		# each kind of door sounds a little different: wood swings, heavy double doors, light paper slides, cloth
		var st := str(DoorOpening.frame_at(map.id, Vector2i(int(w.get("x", -1)), int(w.get("y", -1)))).get("style", "swing"))
		main.call("sfx_pitched", "door", float(DoorOpening.SOUND_PITCH.get(st, 1.0)))
	var target := TownMap.load_file(MAP_PATH % str(w.get("to", "")))
	if not target.errors.is_empty():
		await dialog.say(["(This door won't open.)"])
		busy = false
		return
	var sp := target.spawn(str(w.get("spawn", "")))
	var door_cell := Vector2i(int(w.get("x", -1)), int(w.get("y", -1)))
	var frame := DoorOpening.frame_at(map.id, door_cell)
	# only when you are standing at the door (a scripted warp from elsewhere just fades)
	if not frame.is_empty() and not _reduced_motion() and player.cell == door_cell + Vector2i.DOWN:
		# the door opens onto a dark room and you step into it
		var door := DoorOpening.make(frame, _door_textures)
		_world.add_child(door)
		player.face("up")
		await door.play_enter(player, self)
	session["door_exit"] = map.indoor and not target.indoor   # coming back out: step out of the doorway outside
	# going in: step in over the threshold on the other side (see _step_in_door)
	session["door_enter"] = target.indoor and not map.indoor and str(w.get("kind", "")) != "" and not bool(w.get("quiet", false))
	var tw := create_tween()
	if map.indoor and not target.indoor and not _reduced_motion() and str(w.get("kind", "")) == "step":
		# leaving a room: keep walking out through the doorway into the daylight as the screen fades
		tw.set_parallel(true)
		tw.tween_property(player, "position:y", player.position.y + 14.0, 0.22)
		tw.tween_property(player, "modulate:a", 0.0, 0.2)
		tw.tween_property(_flash, "color:a", 1.0, 0.22).set_ease(Tween.EASE_IN)
	else:
		tw.tween_property(_flash, "color:a", 1.0, 0.18).set_ease(Tween.EASE_IN)
	await tw.finished
	if not Journal.place(map.id).is_empty():
		story["last_outdoor"] = [map.id, player.cell.x, player.cell.y]   # where the world map shows you while inside
	story["map"] = target.id
	Story.note_visit(story, target.id)
	story["pos"] = [int(sp[0]), int(sp[1])]
	story["facing"] = str(sp[2])
	main.call("save_now")
	main.call("show_overworld")


## The Pagoda's doors and stairs (scripts/game/pagoda.gd). Going in asks first, because a climb is finished in one
## go; going out mid-climb asks too, because the climb starts again. Returns false to stay where you are.
func _pagoda_door_ok(w: Dictionary) -> bool:
	var to := str(w.get("to", ""))
	var ask := ""
	if Pagoda.is_inside(to) and not Pagoda.is_inside(map.id):
		if Story.has(story, Pagoda.CLEARED_FLAG):
			busy = true
			_suspend_movement()
			await dialog.say(["The Pagoda doors are shut. A paper charm reads: \"The roof has been reached.\""])
			busy = false
			return false
		ask = Pagoda.enter_ask(story)
	elif Pagoda.is_inside(map.id) and not Pagoda.is_inside(to) and not bool(w.get("pagoda_done", false)):
		ask = Pagoda.leave_ask(story)
	if ask == "":
		return true
	busy = true
	_suspend_movement()
	_queued_turn = ""
	if not Pagoda.is_inside(map.id):   # entering: a team that can't reach the roof hears why first (it may still climb)
		var warn := Pagoda.team_warning_lines(Pagoda.team_warnings(story, main.get("content")))
		if not warn.is_empty():
			await dialog.say(warn)
	var yes: int = await dialog.choose(["YES", "NO"], 1, ask)
	if yes != 0:
		busy = false
		return false
	Pagoda.reset(story)   # a new climb, or the end of this one
	if not Pagoda.is_inside(map.id):
		_save()   # saved outside the door: a reload during the climb starts here
	return true


## Just came in through a door: true when the player should be seen stepping in over the threshold (they stand on
## the doormat and the cell below is the doorway).
func _door_enter_ready() -> bool:
	if not bool(session.get("door_enter", false)):
		return false
	session["door_enter"] = false
	if player == null or not map.indoor or _reduced_motion():
		return false
	if map.warp_at(player.cell + Vector2i.DOWN).is_empty():
		return false
	player.face("up")
	player.position = Actor.feet(player.cell) + Vector2(0, 22)
	player.modulate = Color(0.35, 0.33, 0.38, 0.0)
	return true


## Steps the player up out of the doorway onto the mat while the screen fades in: walk frames, out of the shade.
func _step_in_door(tw: Tween) -> void:
	tw.set_parallel(true)
	tw.tween_property(player, "position", Actor.feet(player.cell), 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(player, "modulate", Color.WHITE, 0.26)
	var row := int(Actor.ROWS.get("up", 0))
	for i in 3:
		get_tree().create_timer(0.1 * i).timeout.connect(func() -> void:
			if is_instance_valid(player) and not player.moving:
				player.sprite.frame = row * 3 + (1 + i % 2))


## Just came out of a building: the door the player stands in front of, ready to play its closing, or null.
func _exit_door() -> DoorOpening:
	if not bool(session.get("door_exit", false)):
		return null
	session["door_exit"] = false
	if player == null or map.indoor or _reduced_motion():
		return null
	var frame := DoorOpening.frame_at(map.id, player.cell + Vector2i.UP)
	if frame.is_empty():
		return null
	var door := DoorOpening.make(frame, _door_textures)
	door.k = 1.0
	_world.add_child(door)
	player.modulate = door._gone()   # hidden in the doorway until play_exit walks them out
	return door


func _update_others(delta: float) -> void:
	if busy or dialog.active:
		return
	for id in _npc_timer.keys():
		_npc_timer[id] = float(_npc_timer[id]) - delta
		if float(_npc_timer[id]) > 0.0:
			continue
		var a: Actor = npcs.get(id, blots.get(id, wilds.get(id)))
		if a == null or a.moving:
			continue
		if a.kind == "wild":
			_npc_timer[id] = _rng.randf_range(1.2, 3.0)
			_wild_wander(a)
		elif a.kind == "blot":
			_npc_timer[id] = _rng.randf_range(1.0, 2.4)
			_blot_wander(a)
		else:
			var move := str(a.data.get("move", "still"))
			_npc_timer[id] = _rng.randf_range(1.6, 3.6)
			if move == "look":
				a.face(["down", "up", "left", "right"][_rng.randi() % 4])
			elif move == "wander":
				_wander(a, int(a.data.get("radius", 2)), false)


## Townspeople have little moods now and then: a note, an idea, a heart, "..." at night, a sweat drop in the rain.
## Only plain townsfolk (no battle, shop, story event or hero), only within a few tiles but not right next to you,
## and with their own random numbers so nothing else changes. Looks only.
const CHATTER_RANGE := 6
var _chatter_t := 5.0
var _chatter_rng := RandomNumberGenerator.new()


func _update_chatter(delta: float) -> void:
	if busy or dialog.active or map == null:
		return
	_chatter_t -= delta
	if _chatter_t > 0.0:
		return
	_chatter_t = _chatter_rng.randf_range(7.0, 14.0)
	var pool: Array[Actor] = []
	for a: Actor in npcs.values():
		if chatty(a):
			var d := a.cell - player.cell
			var far := absi(d.x) + absi(d.y)
			if far >= 2 and far <= CHATTER_RANGE:
				pool.append(a)
	if pool.is_empty():
		return
	var who := pool[_chatter_rng.randi() % pool.size()]
	who.show_emote(chatter_mood(), 1.1)


## Plain townsfolk only.
func chatty(a: Actor) -> bool:
	if a == null or a.kind != "person" or not a.visible or a.moving:
		return false
	for k in ["event", "encounter", "hero", "shop", "show_if", "event_if", "after_scene"]:
		if a.data.has(k):
			return false
	return true


func chatter_mood() -> String:
	var settings: Dictionary = main.get("settings")
	if not map.indoor and not map.covered and WorldTime.weather(story, settings) in ["rain", "storm"]:
		return "sweat"
	if not map.indoor and not map.covered and WorldTime.night_amount(WorldTime.now(story, settings)) > 0.5:
		return "dots"
	return ["music", "music", "idea", "heart", "dots"][_chatter_rng.randi() % 5]


func _wander(a: Actor, radius: int, grass_only: bool) -> void:
	var dirs := ["down", "up", "left", "right"]
	var dir: String = dirs[_rng.randi() % 4]
	var to: Vector2i = a.cell + TownMap.DIRS[dir]
	if (to - a.home).length() > radius or map.is_blocked(to) or _occupant(to) != null:
		a.face(dir)
		return
	if grass_only and not map.is_tall_grass(to):
		return
	a.step(dir, NPC_TICKS)


func _blot_wander(a: Actor) -> void:
	var dirs := ["down", "up", "left", "right"]
	var dir: String = dirs[_rng.randi() % 4]
	var to: Vector2i = a.cell + TownMap.DIRS[dir]
	if to == player.cell and not player.moving:
		_start_encounter(a)   # the Blot bumps into you
		return
	if (to - a.home).length() > 2.0 or map.is_blocked(to) or _occupant(to) != null or not map.is_tall_grass(to):
		return
	a.step(dir, CALM_TICKS)


# ================================================================== talking, signs, doors

func _near_west_sign() -> bool:
	if map.id != Story.TOWN:
		return false
	var gap := (player.cell - WestTrail.SIGN_CELL).abs()
	return gap.x + gap.y == 1


func _interact() -> void:
	var front: Vector2i = player.cell + TownMap.DIRS[player.facing]
	if map.id == Story.COMET_HOLLOW and Rect2i(13, 9, 4, 3).has_point(front):
		_inspect_comet_device()
		return
	var who := _occupant(front)
	if who == null and map.is_counter(front):
		var d: Vector2i = TownMap.DIRS[player.facing]
		who = _occupant(front + d)   # talk across the counter
		if who == null and map.is_counter(front + d):
			who = _occupant(front + d * 2)   # a deep counter (the Mart's is two tiles)
	if who == null and partner != null and partner.is_at(front):
		var said := partner.talk(player.cell, WorldTime.night_amount(WorldTime.now(story, main.get("settings"))) > 0.5)
		if not said.is_empty():
			busy = true
			await dialog.say(said)
			busy = false
	elif who == null and _route_pickup_index.has(front) and (_still == null or _still.at(front) == "" or _still.is_frozen(_still.at(front))):   # an item under a STILL thing waits for STILL
		await _take_route_pickup(front)
	elif who == null and _reveal_walls.has(front):
		await _try_reveal(front)
	elif who == null and _smash_rocks.has(front):
		await _try_smash(front)
	elif who == null and _echo_cells.has(front) and _echo_speaks(str(_echo_cells[front])):
		await _try_echo(str(_echo_cells[front]))
	elif who == null and _step_gaps.has(front):
		await _step_power(front)
	elif who == null and _still != null and _still.at(front) != "" and not _still.is_frozen(_still.at(front)):
		await _still_power(_still.at(front))
	elif who == null and _glow != null and _glow.at(front) != "":
		await _glow_power(_glow.at(front))
	elif who == null and _twin != null and _twin.is_glass(front):
		await _mirror_glass()
	elif who == null and _oil != null and _oil.is_lamp(front):
		busy = true
		_suspend_movement()
		_sfx("lantern_light")
		await dialog.say(_oil.use(front))
		_save()
		busy = false
	elif who == null and str(map.warp_at(front).get("kind", "")) == "door" and player.facing == str(map.warp_at(front).get("dir", "up")):
		_warp(map.warp_at(front))
	elif who != null and who.kind == "blot":
		_start_encounter(who)
	elif who != null and who.kind == "wild":
		_start_wild(who)
	elif who != null:
		_talk(who)
	elif map.sign_at(front) != "":
		_read_sign(map.sign_at(front))
	elif not map.door_at(front).is_empty():
		_read_door(map.door_at(front))
	elif _route_pickup_index.has(player.cell):
		await _take_route_pickup(player.cell)
	elif _near_west_sign():
		_read_sign("west_trail")
	elif map.is_water(front):
		busy = true
		await dialog.say([str(text.section("world").get("water", ""))])
		busy = false


## The story flags a talk entry checks, plus a few worked out from your team: "team_has_<stone>" when a hero tied
## to that Stone is in your team and "team_has_<hero id>" for each hero (the North Rail cart wants a Time hero).
func _talk_flags() -> Dictionary:
	var f: Dictionary = (story.get("flags", {}) as Dictionary).duplicate()
	var db: ContentDB = main.get("content")
	for id in story.get("party", []):
		f["team_has_" + str(id)] = true
		var c: CharacterDef = db.get_character(str(id)) if db != null else null
		if c != null:
			f["team_has_" + c.stone] = true
	return f


func _vars(hero_id := "") -> Dictionary:
	var id := hero_id if hero_id != "" else str(story.get("starter", ""))
	var v := {"name": str(story.get("name", Story.DEFAULT_NAME)), "hero": "your hero", "stone": "",
		"run": ("Hold %s: run" if _hold_to_run() else "%s: run / walk") % KeyBindings.hint("field_run"),
		"talk": KeyBindings.hint("ui_accept"), "back": KeyBindings.hint("ui_cancel")}
	var content: ContentDB = main.get("content")
	if id != "" and content.characters.has(id):
		var d: CharacterDef = content.characters[id]
		v["hero"] = d.name
		v["stone"] = Stones.display_name(d.stone)
	return v


## FireRed trainers: step into the line a route trainer is facing (up to SIGHT tiles, nothing in between) and they
## notice you with a "!" and walk up to talk. Saying NOT YET sends them back to their spot for the rest of this visit.
func _trainer_sees_player() -> Actor:
	if (story.get("party", []) as Array).is_empty():
		return null
	for a: Actor in npcs.values():
		if str(a.data.get("event", "")) != "route_battle" or a.moving or _spotted.has(a.actor_id):
			continue
		if Story.has(story, str(a.data.get("victory_flag", a.data.get("flag", a.actor_id + "_won")))):
			continue
		var ahead: Vector2i = TownMap.DIRS[a.facing]
		for i in range(1, int(a.data.get("sight", SIGHT)) + 1):
			var c: Vector2i = a.cell + ahead * i
			if c == player.cell:
				return a
			if map.is_blocked(c) or _occupant(c) != null:
				break
	return null


func _trainer_walk_up(a: Actor) -> void:
	busy = true
	_queued_turn = ""
	_pause_requested = false
	_suspend_movement()
	_spotted[a.actor_id] = true
	var dir := a.facing
	a.show_emote("!")
	_sfx("alert")
	await get_tree().create_timer(0.7).timeout
	var walked := 0
	while a.cell + TownMap.DIRS[dir] != player.cell:
		await a.step(dir, NPC_TICKS)
		walked += 1
	player.face(OPPOSITE[dir])
	await _talk(a)
	if busy:
		return    # YES: the battle is starting
	busy = true
	for i in walked:
		await a.step(OPPOSITE[dir], NPC_TICKS)
	a.face(dir)
	busy = false


func _talk(a: Actor) -> void:
	busy = true
	_queued_turn = ""
	if a.actor_id == CreatorScenes.ACTOR:
		await CreatorScenes.meet(main, self, a)   # the hidden Creator turns round in his own time
		return
	a.face(OPPOSITE[player.facing])
	if a.actor_id == "route1_goku" and not Story.has(story, "route1_spar_complete"):
		if await main.call("route1_goku_cutscene", self):
			return
		busy = false
		return
	if a.actor_id == RivalScenes.ACTOR and not Story.has(story, RivalScenes.DONE_FLAG):
		if await RivalScenes.approach(main, self):
			return
	if a.actor_id == WardenScenes.ACTOR and not Story.has(story, WardenScenes.FLAG) and not bool(session.get("warden_met", false)):
		await WardenScenes.meet(main, self, true)
		return
	var entry := text.pick_talk(a.actor_id, _talk_flags())
	if str(entry.get("event", "")) == "anchor_lift":
		await AnchorLift.play(main, self, entry)   # Kratos lifts the ropeway cable (its own lines, in film bars)
	elif str(entry.get("event", "")) == "storybook":
		await Storybook.play(main, self, entry)   # Ms. Reed reads the finished legend: an open book with ink pictures
	else:
		await dialog.say(StoryText.fill_all(entry.get("lines", []), _vars()), text.npc_name(a.actor_id))
	if entry.has("leave"):
		# Someone whose part is over (Jun moving on) walks away and is gone; the entry's "set" flag hides them for good.
		var to: Array = entry["leave"]
		await walk_off(a, Vector2i(int(to[0]), int(to[1])))
	var event_ready := not a.data.has("event_if") or Story.has(story, str(a.data["event_if"]))   # Kratos: a Stone must be awake
	if event_ready and str(a.data.get("event", "")) in ["route_battle", "route_boss", "trust_battle", "pagoda_battle"]:
		var trust := str(a.data.get("event", "")) == "trust_battle"
		var guardian := str(a.data.get("event", "")) == "pagoda_battle"
		var flag := str(a.data.get("victory_flag", a.data.get("flag", a.actor_id + "_won")))
		var party: Array = story.get("party", [])
		if not party.is_empty() and not Story.has(story, flag):
			var boss := str(a.data.get("encounter", "")) == "boss"
			# Trainers (and anyone marked "forced", like Minato on the Pagoda roof) battle at once, no YES/NOT YET
			# (owner, 2026-12-20: "dont say 'try a friendly match', force the battle").
			var forced := bool(a.data.get("forced", false)) or (str(a.data.get("event", "")) == "route_battle" and not boss)
			var choice := 0
			if not forced:
				var offer := "Face the guardian?" if guardian else "Enter the ring?" if boss else "Accept the test?"
				choice = await dialog.choose(["YES", "NOT YET"], 1, offer, text.npc_name(a.actor_id))
			if choice == 0:
				# Relaunching during a trial should resume at its approach,
				# without saving victory, healing or any battle-only inventory.
				if not _save().is_empty():
					await dialog.say(["The challenge could not be saved. Try again when saving is available."])
					a.face(str(a.data.get("facing", "down")))
					busy = false
					return
				await begin_route_trial(a)
				return
		elif not party.is_empty() and DojoSpar.is_student(a.actor_id) and await _dojo_rematch(a):
			return
	for f in entry.get("set", []):
		Story.set_flag(story, str(f))
	if not (entry.get("set", []) as Array).is_empty():
		LanternScenes.after_flags(story)   # Chapter 4: all three lost lights found
		_place_npcs_for_flags()   # a talk that moves the story shows it at once (Kenta's posts, Sumi's bridge, the cart)
		if (entry.get("set", []) as Array).has("rail_span3_fixed"):
			_sfx("ch3_cart_roll")
	match str(entry.get("event", "")):
		"choose_starter":
			await _choose_starter(a)
		"nurse_heal":
			await _nurse_heal(a)
		"inn_rest":
			await _inn_rest(a, entry)
		"ropeway_ride":
			if await _ropeway_ride(a, entry):
				return
		"ferry":
			if await _ferry_ride(a, entry):
				return
		"heal":
			# Mom's rest, or a place's own (the Kogane bathhouse soak says its own "heal_lines").
			if entry.has("heal_lines") and not _reduced_motion():
				var steam := create_tween()
				steam.tween_property(_flash, "color", Color(1, 1, 1, 0.45), 0.35)
				steam.tween_property(_flash, "color", Color(1, 1, 1, 0.0), 0.5)
				await steam.finished
			_heal_team()
			await dialog.say(StoryText.fill_all(entry.get("heal_lines", text.section("events").get("home_heal", [])), _vars()))
		"give":
			var bag: Dictionary = story.get_or_add("bag", {})
			var gift: Dictionary = entry.get("items", {})
			for k in gift:
				var before := int(bag.get(str(k), 0))
				bag[str(k)] = mini(before + int(gift[k]), 99)
				main.call("item_toast", str(k), int(bag[str(k)]) - before)
			if not bool(main.call("jingle", "item_jingle")):
				_sfx("item_get")
	if str(a.data.get("event", "")) == "shop":
		await _open_overlay(ShopScreen.new(), {"shop_id": str(a.data.get("shop", "hopewell"))})
		await dialog.say(["Please come again!"], text.npc_name(a.actor_id))
	if is_instance_valid(a) and a.visible and str(a.data.get("move", "still")) == "still":
		a.face(str(a.data.get("after_facing", a.data["facing"])) if a.data.has("after_flag") and Story.has(story, str(a.data["after_flag"])) else str(a.data["facing"]))
	_save()
	busy = false


## The Windline Ropeway (Chapter 2): asks, plays the ride (scripts/story/ropeway_ride.gd) and arrives at the other
## station. The talk entry gives "to", "spawn", "up" (true going up to Skystep Haven) and the question "ask".
## True when you rode (the map has changed); false when you said not yet.
func _ropeway_ride(a: Actor, entry: Dictionary) -> bool:
	var choice := await dialog.choose(["YES", "NOT YET"], 1, str(entry.get("ask", "Ride the ropeway?")), text.npc_name(a.actor_id))
	if choice != 0:
		return false
	_suspend_movement()
	if hud != null:
		hud.visible = false
	if StormLesson.should_ambush(main, entry):
		story["pos"] = [player.cell.x, player.cell.y]
		story["facing"] = player.facing
		await StormLesson.ride_up(main, self, entry)   # the storm, Valgrim, then his battle
		return true
	var ride := RopewayRide.new()
	ride.up = bool(entry.get("up", true))
	ride.quick = _reduced_motion()
	ride.main = main
	ride.player_tex = player.sprite.texture
	ride.dusk = WorldTime.night_amount(WorldTime.now(story, main.get("settings"))) > 0.3
	if bool(main.call("has_music", "ropeway_ride")):   # the owner's ride cue, if it's in; the map's song comes back on arrival
		main.call("music", "ropeway_ride", 0.6)
	add_child(ride)
	move_child(ride, -1)
	await ride.finished
	_flash.color.a = 1.0
	ride.queue_free()
	Story.set_flag(story, "rode_ropeway")
	await _warp({"to": str(entry.get("to", "")), "spawn": str(entry.get("spawn", "entrance")), "quiet": true})
	return true


## Marisol's ferry (Chapter 4): asks, rows you across in the dark and lands you on the other side. The talk entry
## gives "to", "spawn", the question "ask" and the lines said on the way ("ride"). True when you went.
func _ferry_ride(a: Actor, entry: Dictionary) -> bool:
	var choice := await dialog.choose(["YES", "NOT YET"], 0, str(entry.get("ask", "Row across?")), text.npc_name(a.actor_id))
	if choice != 0:
		return false
	_suspend_movement()
	_sfx(str(entry.get("sound", "splash")))   # Big Lou's crane (Chapter 5) clanks instead
	if not _reduced_motion():
		var dark := create_tween()
		dark.tween_property(_flash, "color", Color(0.04, 0.06, 0.12, 1.0), 0.6)
		await dark.finished
	else:
		_flash.color = Color(0.04, 0.06, 0.12, 1.0)
	var ride: Array = entry.get("ride", [])
	if not ride.is_empty():
		await dialog.say(StoryText.fill_all(ride, _vars()))
	Story.set_flag(story, "rode_ferry")
	await _warp({"to": str(entry.get("to", "")), "spawn": str(entry.get("spawn", "entrance")), "quiet": true})
	return true


## After you beat someone on the map: they turn to you and say their piece (their "after_battle" lines,
## or their usual line for after you've won). A partner hero (trust test) then turns into a light in their
## Stone's colour and flies into your gauntlet, and "X joined your team" is said.
func _after_battle_scene() -> void:
	var info: Dictionary = session.get("after_battle", {})
	session.erase("after_battle")
	var a: Actor = npcs.get(str(info.get("id", "")))
	var joined: Array = info.get("joined", [])
	var hero := str(info.get("hero", ""))
	if a == null or not a.kind in ["person", "hero"]:
		if not joined.is_empty():
			await dialog.say(joined)
		return
	busy = true
	var d := a.cell - player.cell
	if absi(d.x) + absi(d.y) == 1:
		a.face(TownMap.dir_name(-d))
		player.face(TownMap.dir_name(d))
	var entry: Dictionary = text.section("npcs").get(a.actor_id, {})
	var lines: Array = entry.get("after_battle", [])
	if lines.is_empty():
		lines = text.pick_talk(a.actor_id, _talk_flags()).get("lines", [])
	if hero != "":
		await cinema_bars(true)
		await pan_camera((a.position + player.position) / 2.0 + Vector2(0, -16), 0.5)
		a.show_emote("star", 0.8)
		await get_tree().create_timer(0.5).timeout
	if not lines.is_empty():
		await dialog.say(StoryText.fill_all(lines, _vars()), text.npc_name(a.actor_id))
	if hero == "" and a.data.has("leaves") and not Story.has(story, str((a.data["leaves"] as Dictionary).get("flag", ""))):
		# A rival who has said their piece walks off (Jun in Clockspire), and the "flag" keeps them gone.
		var leaves: Dictionary = a.data["leaves"]
		var to: Array = leaves.get("to", [a.cell.x, a.cell.y + 4])
		await walk_off(a, Vector2i(int(to[0]), int(to[1])))
		Story.set_flag(story, str(leaves.get("flag", a.actor_id + "_left")))
		_place_npcs_for_flags()
	elif hero == "" and a.data.has("hide_if") and Story.has(story, str(a.data["hide_if"])):
		# an ink creature you beat (the Cable Trail's gear blob) bursts into flakes and is gone
		_sfx("charge")
		FieldPowers.melt_flakes(_world, a.position, _reduced_motion())
		if not _reduced_motion():
			var pop := a.create_tween().set_parallel()
			pop.tween_property(a, "modulate", Color(0.6, 0.45, 1.0, 0.0), 0.5)
			pop.tween_property(a, "scale", Vector2(1.3, 0.5), 0.5).set_trans(Tween.TRANS_SINE)
			await pop.finished
		_place_npcs_for_flags()
	if hero != "":
		var def: CharacterDef = (main.get("content") as ContentDB).get_character(hero)
		var tint: Color = Stones.COLORS.get(def.stone if def != null else "", GauntletUI.GOLD)
		_sfx("charge")
		if not _reduced_motion():
			var fade := a.create_tween().set_parallel()
			fade.tween_property(a, "modulate", Color(tint.r * 2.0, tint.g * 2.0, tint.b * 2.0, 0.0), 0.6)
			fade.tween_property(a, "scale", Vector2(0.6, 1.3), 0.6).set_trans(Tween.TRANS_SINE)
			await fade.finished
		a.hide()
		await WardenScenes.stone_light(main, self, a.position + Vector2(0, -20), player, _reduced_motion(), tint)
		screen_flash(0.5, 0.4)
		if not bool(main.call("jingle", "partner_jingle")):
			_sfx("item_get")
	if not joined.is_empty():
		await dialog.say(joined)
	if hero != "":
		_place_npcs_for_flags()
		await cinema_bars(false)
		await release_camera(0.4)
	_save()


## A Kogane Dojo student you've beaten once: a daily spar for a fee (scripts/game/dojo_spar.gd). Says why not
## when they've already sparred today or you can't pay. True when the battle has started.
func _dojo_rematch(a: Actor) -> bool:
	var st: Dictionary = main.get("settings")
	var who := text.npc_name(a.actor_id)
	var spar: Dictionary = (text.section("npcs").get(a.actor_id, {}) as Dictionary).get("spar", {})
	if not DojoSpar.ready(story, st, a.actor_id):
		await dialog.say(StoryText.fill_all(spar.get("done_today", []), _vars()), who)
		return false
	var lv := DojoSpar.level(story, a.actor_id)
	var offer := "Spar again? Entry %s, winner gets %s. (Lv %d)" % [Story.money_text(DojoSpar.FEE), Story.money_text(DojoSpar.PURSE), lv]
	if await dialog.choose(["YES", "NOT YET"], 1, offer, who) != 0:
		return false
	if not DojoSpar.pay(story, st, a.actor_id):
		await dialog.say(StoryText.fill_all(spar.get("no_money", []), _vars()) + [
			"(The entry is %s. You have %s.)" % [Story.money_text(DojoSpar.FEE), Story.money_text(Story.money(story))]], who)
		return false
	_sfx("item_get")
	if not _save().is_empty():   # as for a first match: the battle starts from a saved approach
		Story.add_money(story, DojoSpar.FEE)
		(story.get("dojo_spar", {}) as Dictionary).erase(a.actor_id)
		await dialog.say(["The challenge could not be saved. Try again when saving is available."])
		return false
	await begin_route_trial(a, {"level": lv, "prize": DojoSpar.PURSE, "flag": ""})
	return true


## Starts a map person's battle (trainer, boss or trust test) after they've said YES: the boss card for
## the big ones, the flash, then the battle. The caller has already saved. `again` (a dojo rematch) can set
## the "level", "prize" and win "flag" instead of the map's.
func begin_route_trial(a: Actor, again := {}) -> void:
	_suspend_movement()
	var trust := str(a.data.get("event", "")) == "trust_battle"
	var flag := str(a.data.get("victory_flag", a.data.get("flag", a.actor_id + "_won")))
	var boss := str(a.data.get("encounter", "")) == "boss"
	if SPLASH.has(a.actor_id):
		var sp: Array = SPLASH[a.actor_id]
		var bars_were := _cinema_bars_on()
		if not bars_were:
			await cinema_bars(true)
		var sub := str(sp[2])
		await boss_splash(str(sp[0]), str(sp[1]), sub % int(a.data.get("level", 6)) if sub.contains("%d") else sub, sp[3])
		if not bars_were:
			cinema_bars(false)
	var guardian := str(a.data.get("event", "")) == "pagoda_battle"
	_sfx("pagoda_gong" if guardian else "route_trainer_notice")   # a guardian is announced by the Pagoda's gong
	await _encounter_transition(a, Color("78708e"), 0, 0.0, false)   # they've already noticed you
	var trial := {
		"flag": flag,
		"boss": boss,
		"after_scene": str(a.data.get("after_scene", "")),
		"recruit": {"id": str(a.data.get("hero", "")), "level": int(a.data.get("join_level", a.data.get("level", 6)))} if trust or (guardian and a.data.has("hero")) else {},
		"prize": int(a.data.get("prize", 0 if trust else 12 * int(a.data.get("level", 6)) * (2 if boss else 1))),
		"background": str(a.data["background"]) if a.data.has("background") else "sable_ink_cave" if boss else ("route1_stream_bridge" if a.actor_id == "route1_kenji" else "route1_shaded"),
	}
	if a.data.has("music"):
		trial["music"] = str(a.data["music"])   # a Warden's map entry can ask for the boss music
		trial["music_fallback"] = str(a.data.get("music_fallback", ""))
	if guardian:
		# A Pagoda guardian (scripts/game/pagoda.gd): which floor, the Pagoda's own background and music.
		var fi := Pagoda.floor_index(map.id)
		trial["guardian"] = true
		trial["pagoda_floor"] = fi
		trial["background"] = Pagoda.background(fi)
		trial["music"] = "pagoda_final_battle" if Pagoda.is_roof(map.id) else "pagoda_guardian_battle"
		if a.data.has("items"):
			trial["items"] = a.data["items"]
	for k in ["prize", "flag"]:
		if again.has(k):
			trial[k] = again[k]
	main.call("start_story_battle", str(a.data["encounter"]), int(again.get("level", a.data.get("level", 6))), a.actor_id, trial)


func _cinema_bars_on() -> bool:
	return not _cinema_bars.is_empty() and (_cinema_bars[0] as ColorRect).position.y > -CINEMA_BAR + 1


func _read_sign(id: String) -> void:
	busy = true
	_queued_turn = ""
	_sfx("menu_select")
	if GrandLibrary.handles(id):
		await GrandLibrary.use(id, main, self)
		busy = false
		return
	if CreatorScenes.handles(id, main):
		await CreatorScenes.use(id, main, self)   # the console that turns itself on (the hidden Creator)
		busy = false
		return
	var lines: Array = text.section("signs").get(id, ["..."])
	var changing := ClockspireScenes.sign_lines(id, main, self)   # Clockspire's clocks and fountain change with the story
	if not changing.is_empty():
		lines = changing
	if id == "haven_bell":
		_sfx("ch2_wind_bell")   # the owner's bell sound, if it's in
	if id == "west_trail" and not Story.has(story, "has_starter"):
		lines = ["West Trail: " + str(text.lines("comet_gate")[0])]
	if id == "route1_pedestals":
		var awake := Story.awake_stones(story)
		if not awake.is_empty():
			var names := ", ".join(awake.map(func(st): return str(st).capitalize()))
			lines = ["Six stone pedestals stand in a ring, each holding a coloured stone.",
				"The %s gem%s glow%s. The grooves between the pedestals hum faintly. (%d/6 awakened)" % [names, "s" if awake.size() > 1 else "", "" if awake.size() > 1 else "s", awake.size()]]
	if id == "route_sign":
		lines = ["ROUTE 1: WINDBREAK TRAIL", "Follow the dirt trail north around the cliffs.", "Three paths meet beyond the north stairs."] if Story.has(story, "has_starter") else ["ROUTE 1: WINDBREAK TRAIL", "Meet Professor Hale for a partner first."]
	await dialog.say(StoryText.fill_all(lines, _vars()))
	const LIFE := "res://scripts/overworld/route_life.gd"
	if id == "windline_overlook" and ResourceLoader.exists(LIFE):
		await load(LIFE).show_vista(self).dismissed
	busy = false


func _read_door(b: Dictionary) -> void:
	busy = true
	_queued_turn = ""
	await dialog.say(StoryText.fill_all(text.section("doors").get(str(b["id"]), ["It's locked."]), _vars()))
	busy = false


# ================================================================== route objects

func _route_warp_locked(w: Dictionary) -> bool:
	var flag := str(w.get("require_flag", ""))
	return flag != "" and not Story.has(story, flag)


func _route_gate_line(w: Dictionary) -> void:
	busy = true
	_suspend_movement()
	await dialog.say([str(w.get("blocked_line", "Not this way yet."))])
	busy = false


## STEP gaps (the Space Stone): open air is blocked, bridged gaps are walkable again. Called whenever flags change.
func _refresh_step_gaps() -> void:
	if map == null or map.step_gaps.is_empty():
		return
	for c: Vector2i in _step_gaps:
		map.set_blocked(c, false)
	_step_gaps = FieldPowers.open_gaps(map, story)
	for c: Vector2i in _step_gaps:
		map.set_blocked(c, true)
	for m in _step_marks:
		if is_instance_valid(m):
			m.queue_free()
	_step_marks.clear()
	if _world == null or not FieldPowers.can_step(story):
		return
	var tex := load(FieldPowers.STEP_MARK) as Texture2D
	if tex == null:
		return
	for c: Vector2i in _step_gaps:
		# a mark on every solid cell next to the gap, so you can see where a STEP starts
		for d: Vector2i in TownMap.DIRS.values():
			var edge: Vector2i = c + d
			if _step_gaps.has(edge) or map.is_blocked(edge) or not map.in_bounds(edge):
				continue
			var mark := Sprite2D.new()
			mark.texture = tex
			mark.position = Vector2(edge * T) + Vector2(T * 0.5, T * 0.5) + Vector2(d) * 12.0
			mark.z_index = 1
			_world.add_child(mark)
			_step_marks.append(mark)
			if not _reduced_motion():
				var tw := mark.create_tween().set_loops()
				tw.tween_property(mark, "modulate:a", 0.35, 0.9).set_trans(Tween.TRANS_SINE)
				tw.tween_property(mark, "modulate:a", 1.0, 0.9).set_trans(Tween.TRANS_SINE)


## Facing a gap: a hint until the Space Stone is awake, then a YES/NO to blink across it.
func _step_power(cell: Vector2i) -> void:
	busy = true
	_suspend_movement()
	var dir: Vector2i = TownMap.DIRS[player.facing]
	if not FieldPowers.can_step(story):
		await dialog.say(["The ground just stops. Far below, wind whistles through the gap.", "It's too wide to jump. If only you could just... be on the other side."])
		busy = false
		return
	var land := FieldPowers.landing(map, _step_gaps, player.cell, dir)
	if land.x < 0 or _occupant(land) != null:
		await dialog.say(["Blue sparks flicker at the edge, but there's nowhere safe to land on the other side."])
		busy = false
		return
	var choice := await dialog.choose(["YES", "NO"], 0, "Use STEP?")
	if choice != 0:
		busy = false
		return
	_sfx("charge")
	var quick := _reduced_motion()
	if not quick and field_fx != null:
		field_fx.puff("blink", Actor.feet(player.cell), dir)   # blue sparks where you vanish
	if not quick:
		var out := player.create_tween()
		out.tween_property(player, "modulate", Color(0.6, 0.85, 1.6, 0.0), 0.18)
		await out.finished
	player.place(land)
	if partner != null:
		partner.call("_restart")   # the partner blinks over with you
	_sfx("ch3_step_blink")   # the owner's sound, if it's in (assets/sfx/chapter3/)
	if not quick and field_fx != null:
		field_fx.puff("blink", Actor.feet(land), dir)   # and where you land
	screen_flash(0.25, 0.2)
	if not quick:
		var back := player.create_tween()
		back.tween_property(player, "modulate", Color.WHITE, 0.22)
		await back.finished
	else:
		player.modulate = Color.WHITE
	Story.set_flag(story, "used_step")
	busy = false


## The Mirror Hall (MirrorTwin): you and your Reflection stand on a pair of plates. Glass slides open.
func _plate_solved() -> void:
	busy = true
	_suspend_movement()
	_sfx("ch4_plate")
	_sfx("door")
	screen_flash(0.18, 0.2)
	_refresh_overlays(true)
	_save()
	await dialog.say(["Click. Both plates sink at once... and somewhere north, a pane of glass slides away."])
	busy = false


## Facing the wall of glass: hold your Reflection still (STILL), or bring it back across from you (MATCH).
func _mirror_glass() -> void:
	busy = true
	_suspend_movement()
	var opts: Array = ["STILL", "MATCH", "LEAVE"] if StillThings.can_still(story) else ["MATCH", "LEAVE"]
	var pick := await dialog.choose(opts, opts.size() - 1, "Your Reflection looks back at you through the glass.")
	match opts[pick] if pick >= 0 and pick < opts.size() else "LEAVE":
		"STILL":
			if not Story.has(story, StillThings.FLAG_LEARNED):
				Story.set_flag(story, StillThings.FLAG_LEARNED)
			_sfx("charge")
			_twin.freeze()
			screen_flash(0.22, 0.25)
			_sfx("ch4_still")
			Story.set_flag(story, "used_still")
		"MATCH":
			if _twin.match_you(player.cell):
				_sfx("menu_move")
			else:
				await dialog.say(["Your Reflection can't stand across from you here."])
	busy = false


## A GLOW spot: cold before the Soul Stone wakes; with GLOW, a YES lights it for good.
func _glow_power(id: String) -> void:
	busy = true
	_suspend_movement()
	var d := _glow.data(id)
	if _glow.is_lit(id):
		await dialog.say(d.get("done", ["It glows softly."]))
	elif not Story.has(story, LanternScenes.FLAG_GLOW):
		await dialog.say(d.get("cold", ["Something here is waiting for a light."]))
	else:
		await dialog.say(d.get("cold", []))
		var choice := await dialog.choose(["YES", "NO"], 1, str(d.get("ask", "Use GLOW?")))
		if choice == 0:
			_sfx("charge")
			screen_flash(0.25, 0.3)
			_sfx("ch4_glow")
			var lines := _glow.light(id)
			var db: ContentDB = main.get("content")
			var gifts: Dictionary = d.get("give", {})
			for k in gifts:
				var item := db.get_item(str(k)) if db != null else null
				if item != null:
					lines.append("You found %s x%d!" % [item.name, int(gifts[k])])
			_save()
			await dialog.say(lines)
	busy = false


## The Fog Maze (GroveOil): your lamp ran dry. You feel your way back to the last lantern you lit.
func _oil_ran_out() -> void:
	if _oil == null or busy:
		return
	busy = true
	_suspend_movement()
	await dialog.say(["Your lamp gutters... and goes out. In the pitch dark, you feel your way back along the trees..."])
	if not _reduced_motion():
		var dark := create_tween()
		dark.tween_property(_flash, "color", Color(0, 0, 0, 1.0), 0.5)
		await dark.finished
	player.place(_oil.last)
	player.face("down")
	if partner != null:
		partner.call("_restart")
	_oil.refill()
	story["pos"] = [player.cell.x, player.cell.y]
	_update_camera()
	if not _reduced_motion():
		var back := create_tween()
		back.tween_property(_flash, "color", Color(0, 0, 0, 0.0), 0.5)
		await back.finished
	else:
		_flash.color = Color(0, 0, 0, 0)
	await dialog.say(["...back at the last lantern. You fill your lamp from it."])
	busy = false


func _say_deferred(lines: Array) -> void:
	if busy:
		return
	busy = true
	_suspend_movement()
	await dialog.say(lines)
	busy = false


## STILL things (the Time Stone, Chapter 4): logs rolling in fast water and the like. See StillThings.
func _build_still_things() -> void:
	_still = null
	if map.still_things.is_empty():
		return
	_still = StillThings.new()
	_still.quick = _reduced_motion()
	_still.occupied = func(c: Vector2i) -> bool:
		return (player != null and player.cell == c) or (partner != null and partner.is_at(c)) or _occupant(c) != null
	_still.find_pausable = func(n: String) -> Array:
		var out: Array = []
		for pair: Array in _overlays:   # an overlay, by its texture (windmill sails)
			var sp := pair[0] as Sprite2D
			if sp != null and sp.texture != null and sp.texture.resource_path == n:
				out.append(sp)
		var node := _world.find_child(n, true, false)   # a node by name (a route_life detail: the water wheel)
		if node != null:
			out.append(node)
		return out
	_still.build(map, story)
	_actors.add_child(_still)


## Facing a moving thing: what it is until the Time Stone is awake, then a YES/NO to stop it.
func _still_power(id: String) -> void:
	busy = true
	_suspend_movement()
	if not StillThings.can_still(story):
		await dialog.say([_still.look(id), "It never stops moving. If only time would hold still for a moment..."])
		busy = false
		return
	if not Story.has(story, StillThings.FLAG_LEARNED):
		Story.set_flag(story, StillThings.FLAG_LEARNED)
		await dialog.say(StillThings.LEARNED)
	var choice := await dialog.choose(["YES", "NO"], 0, "Use STILL?")
	if choice != 0:
		busy = false
		return
	_sfx("charge")
	_still.freeze(id)
	screen_flash(0.22, 0.25)
	_sfx("ch4_still")   # the owner's STILL sound, if it's in (assets/sfx/chapter4/)
	Story.set_flag(story, "used_still")
	busy = false


## RIFT travel (scripts/game/rift_travel.gd): the Town Map calls this when you pick a place you've been to, once the
## Rift Warden is beaten. You blink out in blue sparks, the screen washes deep blue, and you land on that place's
## "rift_spawn" (the next screen's _on_enter plays the landing). Returns false, changing nothing, if the trip
## isn't allowed from here.
func rift_travel(place_id: String) -> bool:
	if player == null or not RIFT.can_go(story, map.id, place_id):
		return false
	busy = true
	_suspend_movement()
	_queued_turn = ""
	_pause_requested = false
	if menu != null:
		menu.visible = false   # the Esc menu (and the Journal / Town Map on top of it) steps aside for the trip
	_sfx("charge")
	if not _reduced_motion():
		if field_fx != null:
			field_fx.puff("blink", Actor.feet(player.cell), TownMap.DIRS.get(player.facing, Vector2i.DOWN))
		var out := create_tween()
		out.set_parallel(true)
		out.tween_property(player, "modulate", Color(0.6, 0.85, 1.6, 0.0), 0.22)
		if partner != null:
			out.tween_property(partner, "modulate:a", 0.0, 0.22)
		_flash.color = Color(RIFT_TINT, 0.0)
		out.tween_property(_flash, "color:a", 1.0, 0.32).set_ease(Tween.EASE_IN).set_delay(0.1)
		await out.finished
	else:
		_flash.color = Color(RIFT_TINT, 1.0)
	if not RIFT.apply(story, map.id, place_id):
		_flash.color = Color(0, 0, 0, 0)   # can't happen (checked above), but never leave the screen covered
		player.modulate = Color.WHITE
		busy = false
		return false
	session["door_exit"] = false
	session["door_enter"] = false
	session["rift_arrive"] = true
	main.call("save_now")
	main.call("show_overworld")
	return true


## The landing half of a RIFT trip: sparks where you appear, and you fade in out of the blue.
func _rift_arrive() -> void:
	_sfx("ch3_step_blink")   # the owner's STEP sound, if it's in (assets/sfx/chapter3/)
	if _reduced_motion():
		player.modulate = Color.WHITE
		return
	if field_fx != null:
		field_fx.puff("blink", Actor.feet(player.cell), TownMap.DIRS.get(player.facing, Vector2i.DOWN))
	screen_flash(0.25, 0.2)
	var back := player.create_tween()
	back.tween_property(player, "modulate", Color.WHITE, 0.25)
	await back.finished
	if partner != null:
		partner.call("_restart")


## Ink-fake walls (REVEAL): block their cell and stand a mossy wall on it until they're melted.
func _build_reveal_walls() -> void:
	var walls := FieldPowers.standing(map, story)
	if walls.is_empty():
		return
	var tex := load(FieldPowers.WALL_TEXTURE) as Texture2D
	for c: Vector2i in walls:
		map.set_blocked(c, true)
		var wall := Sprite2D.new()
		wall.texture = tex
		wall.offset = Vector2(0, -22)
		wall.position = Actor.feet(c)
		_actors.add_child(wall)
		if not _reduced_motion():   # a slow violet breath so it reads as "not quite real"
			var tw := wall.create_tween().set_loops()
			tw.tween_property(wall, "modulate", Color(1.12, 1.0, 1.25), 1.4).set_trans(Tween.TRANS_SINE)
			tw.tween_property(wall, "modulate", Color.WHITE, 1.4).set_trans(Tween.TRANS_SINE)
		_reveal_walls[c] = {"id": walls[c], "sprite": wall}


## Facing a fake wall: a hint until the Reality Stone is awake, then a YES/NO to melt it.
func _try_reveal(cell: Vector2i) -> void:
	busy = true
	_suspend_movement()
	var wall: Dictionary = _reveal_walls[cell]
	if not FieldPowers.can_reveal(story):
		await dialog.say(["A mossy stone wall. Faint violet light flickers along its cracks...", "It doesn't look quite real."])
		busy = false
		return
	await dialog.say(["The wall's edges shimmer violet. The Reality Stone on your gauntlet pulses."])
	var choice := await dialog.choose(["YES", "NO"], 1, "Use REVEAL?")
	if choice != 0:
		busy = false
		return
	Story.set_flag(story, FieldPowers.flag(str(wall["id"])))
	if _save() != "":
		Story.set_flag(story, FieldPowers.flag(str(wall["id"])), false)
		await dialog.say(["Could not save. The wall is still here."])
		busy = false
		return
	_sfx("charge")
	screen_flash(0.35, 0.3)
	var sprite: Sprite2D = wall["sprite"]
	FieldPowers.melt_flakes(_world, Actor.feet(cell), _reduced_motion())
	if is_instance_valid(sprite):
		if _reduced_motion():
			sprite.queue_free()
		else:
			var tw := sprite.create_tween().set_parallel()
			tw.tween_property(sprite, "modulate", Color(0.6, 0.45, 1.0, 0.0), 0.6)
			tw.tween_property(sprite, "scale", Vector2(1.1, 0.6), 0.6).set_trans(Tween.TRANS_SINE)
			await tw.finished
			sprite.queue_free()
	map.set_blocked(cell, false)
	_reveal_walls.erase(cell)
	_place_npcs_for_flags()   # whoever the wall hid (Pip in the windmill) is there now, not only after a reload
	await dialog.say(["The ink-fake wall melted away! A hidden path lies beyond it."])
	busy = false


## Cracked rocks and junk walls (SMASH): block their cell and stand the rock on it until it is smashed.
func _build_smash_rocks() -> void:
	var rocks := FieldPowers.standing_rocks(map, story)
	for c: Vector2i in rocks:
		var info: Dictionary = rocks[c]
		map.set_blocked(c, true)
		var spr := Sprite2D.new()
		var path := str(FieldPowers.SMASH_TEXTURES.get(str(info["kind"]), FieldPowers.SMASH_TEXTURES["rock"]))
		if ResourceLoader.exists(path):
			spr.texture = load(path) as Texture2D
		spr.offset = Vector2(0, -18)
		spr.position = Actor.feet(c)
		_actors.add_child(spr)
		_smash_rocks[c] = {"id": str(info["id"]), "kind": str(info["kind"]), "sprite": spr}


## Facing a cracked rock: a hint until the Power Stone is awake, then a YES/NO to break it.
func _try_smash(cell: Vector2i) -> void:
	busy = true
	_suspend_movement()
	var rock: Dictionary = _smash_rocks[cell]
	var junk := str(rock["kind"]) == "junk"
	if not FieldPowers.can_smash(story):
		await dialog.say(["A wall of welded junk. Something heavy could knock it down..."] if junk
			else ["A big boulder, split by a deep crack.", "A really strong hit might break it."])
		busy = false
		return
	await dialog.say(["The Power Stone on your gauntlet throbs purple. The %s looks weak right along that crack." % ("junk" if junk else "rock")])
	var choice := await dialog.choose(["YES", "NO"], 1, "Use SMASH?")
	if choice != 0:
		busy = false
		return
	Story.set_flag(story, FieldPowers.smash_flag(str(rock["id"])))
	if _save() != "":
		Story.set_flag(story, FieldPowers.smash_flag(str(rock["id"])), false)
		await dialog.say(["Could not save. The rock is still here."])
		busy = false
		return
	_sfx("ch5_smash")
	cam_shake = 6.0 if not _reduced_motion() else 0.0
	screen_flash(0.3, 0.25)
	var sprite: Sprite2D = rock["sprite"]
	FieldPowers.smash_chips(_world, Actor.feet(cell), _reduced_motion(), str(rock["kind"]))
	if is_instance_valid(sprite):
		if _reduced_motion():
			sprite.queue_free()
		else:
			var tw := sprite.create_tween().set_parallel()
			tw.tween_property(sprite, "modulate:a", 0.0, 0.35)
			tw.tween_property(sprite, "scale", Vector2(1.25, 0.4), 0.35).set_trans(Tween.TRANS_QUAD)
			await tw.finished
			sprite.queue_free()
	map.set_blocked(cell, false)
	_smash_rocks.erase(cell)
	_place_npcs_for_flags()
	_refresh_overlays(true)
	await dialog.say(["SMASH! The %s broke apart!" % ("junk wall" if junk else "rock")])
	busy = false


## An old thing that remembers has something to say: its ECHO, or (before ECHO) its "look" lines. When it has
## nothing, the cell's sign speaks instead.
func _echo_speaks(id: String) -> bool:
	var entry: Dictionary = text.section("echoes").get(id, {})
	if entry.is_empty():
		return false
	return FieldPowers.can_echo(story) or not (entry.get("look", []) as Array).is_empty()


## Facing an old thing that remembers (ECHO). Before ECHO, its "look" lines.
func _try_echo(id: String) -> void:
	var entry: Dictionary = text.section("echoes").get(id, {})
	if not FieldPowers.can_echo(story):
		var look: Array = entry.get("look", [])
		busy = true
		_suspend_movement()
		await dialog.say(StoryText.fill_all(look, _vars()))
		busy = false
		return
	busy = true
	_suspend_movement()
	var first := not Story.has(story, FieldPowers.echo_flag(id))
	var choice := await dialog.choose(["YES", "NO"], 1, "Use ECHO?")
	if choice != 0:
		busy = false
		return
	_sfx("ch6_echo")
	var ghost: Actor = null
	if not _reduced_motion():
		var tint := create_tween()
		tint.tween_property(_flash, "color", Color(FieldPowers.ECHO_GOLD, 0.35), 0.4)
		tint.tween_property(_flash, "color", Color(FieldPowers.ECHO_GOLD, 0.0), 0.6)
		var spot := player.cell
		for c: Vector2i in _echo_cells:
			if str(_echo_cells[c]) == id:
				spot = c
				break
		ghost = await _echo_ghost(spot)
	await dialog.say(StoryText.fill_all(entry.get("lines", []), _vars()))
	if ghost != null and is_instance_valid(ghost):
		var gone := create_tween()
		gone.tween_property(ghost, "modulate:a", 0.0, 0.6)
		gone.tween_property(ghost, "position:y", ghost.position.y - 10.0, 0.6)
		gone.tween_callback(ghost.queue_free)
	if first:
		Story.set_flag(story, FieldPowers.echo_flag(id))
		for f in entry.get("set", []):
			Story.set_flag(story, str(f))
		var gift: Dictionary = entry.get("items", {})
		if not gift.is_empty():
			var bag: Dictionary = story.get_or_add("bag", {})
			for k in gift:
				var before := int(bag.get(str(k), 0))
				bag[str(k)] = mini(before + int(gift[k]), 99)
				main.call("item_toast", str(k), int(bag[str(k)]) - before)
			if not bool(main.call("jingle", "item_jingle")):
				_sfx("item_get")
		_place_npcs_for_flags()
		_save()
	busy = false


## ECHO's memory: a golden see-through figure (the First Hand, drawn with your own sprite, because the old thing
## remembers someone with a gauntlet like yours) fades in beside the old thing and kneels to it while its lines play,
## with a ring of gold rippling out from it. Returns the figure (the caller fades it away after the lines).
func _echo_ghost(spot: Vector2i) -> Actor:
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var at := Vector2i(-999, -999)
	for d: Vector2i in dirs:
		var c: Vector2i = spot + d
		if c != player.cell and not map.is_blocked(c) and _occupant(c) == null:
			at = c
			break
	var ring := Line2D.new()
	ring.width = 2.0
	ring.default_color = Color(FieldPowers.ECHO_GOLD, 0.9)
	for i in 33:
		ring.add_point(Vector2.from_angle(TAU * i / 32.0) * Vector2(1.0, 0.5) * 6.0)
	ring.position = Actor.feet(spot) + Vector2(0, -4)
	_world.add_child(ring)
	var rt := create_tween().set_parallel()
	rt.tween_property(ring, "scale", Vector2(7, 7), 1.1).set_ease(Tween.EASE_OUT)
	rt.tween_property(ring, "modulate:a", 0.0, 1.1)
	rt.chain().tween_callback(ring.queue_free)
	if at.x == -999:
		await get_tree().create_timer(0.4).timeout
		return null
	var ghost := Actor.new()
	_world.add_child(ghost)
	var dv: Vector2i = spot - at
	var f := "down"
	if dv.x > 0: f = "right"
	elif dv.x < 0: f = "left"
	elif dv.y < 0: f = "up"
	ghost.setup(player.sprite.texture, "person", at, f, map)
	var halo := Sprite2D.new()   # a soft gold light under the figure, added on top of the ground
	var grad := GradientTexture2D.new()
	grad.fill = GradientTexture2D.FILL_RADIAL
	grad.fill_from = Vector2(0.5, 0.5)
	grad.fill_to = Vector2(0.5, 0.0)
	grad.gradient = Gradient.new()
	grad.gradient.set_color(0, Color(1.0, 0.85, 0.4, 0.75))
	grad.gradient.set_color(1, Color(1.0, 0.85, 0.4, 0.0))
	grad.width = 64
	grad.height = 64
	halo.texture = grad
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	halo.material = add
	halo.position = Vector2(0, -20)
	halo.scale = Vector2(0.9, 1.3)
	halo.show_behind_parent = true
	ghost.add_child(halo)
	ghost.modulate = Color(1.7, 1.4, 0.65, 0.0)   # over-bright gold: a figure made of light
	var gt := create_tween()
	gt.tween_property(ghost, "modulate:a", 0.75, 0.7)
	await gt.finished
	return ghost


func _build_route_pickups() -> void:
	for item: Dictionary in map.pickups:
		var id := str(item.get("id", ""))
		var c := Vector2i(int(item.get("x", -1)), int(item.get("y", -1)))
		if id == "" or not map.in_bounds(c) or Story.has(story, "pickup_" + id):
			continue
		_route_pickup_index[c] = item
		var path := str(item.get("texture", ""))
		if path == "" or not ResourceLoader.exists(path, "Texture2D"):
			continue
		var icon := Sprite2D.new()
		icon.texture = load(path) as Texture2D
		icon.position = Vector2(c * T) + Vector2(16, 19)
		_world.add_child(icon)
		_route_pickup_nodes[c] = icon


func _take_route_pickup(cell: Vector2i) -> void:
	if not _route_pickup_index.has(cell):
		return
	var item: Dictionary = _route_pickup_index[cell]
	var id := str(item.get("id", ""))
	var key := str(item.get("item", ""))
	var db: ContentDB = main.get("content")
	if bool(item.get("key", false)):
		await _take_key_pickup(cell, item)
		return
	var def := db.get_item(key)
	if def == null or id == "" or Story.has(story, "pickup_" + id):
		return
	busy = true
	_suspend_movement()
	var bag: Dictionary = story.get_or_add("bag", {})
	var count := int(bag.get(key, 0))
	if count >= 99:
		await dialog.say(["No room for another %s." % def.name])
		busy = false
		return
	bag[key] = count + 1
	Story.set_flag(story, "pickup_" + id)
	if _save() != "":
		if count == 0:
			bag.erase(key)
		else:
			bag[key] = count
		Story.set_flag(story, "pickup_" + id, false)
		await dialog.say(["Could not save the pickup. It is still here."])
	else:
		var icon: Sprite2D = _route_pickup_nodes.get(cell)
		if is_instance_valid(icon):
			icon.queue_free()
		_route_pickup_nodes.erase(cell)
		_route_pickup_index.erase(cell)
		_sfx("route_pickup")
		main.call("item_toast", key, 1)
		var lines: Array = item.get("lines", [])
		if not lines.is_empty():
			await dialog.say(StoryText.fill_all(lines, _vars()))
	busy = false


## A story pickup ("key": true), like a lost page of the Grand Library's Chronicle: no bag item, only the
## flag "pickup_<id>" and its lines.
func _take_key_pickup(cell: Vector2i, item: Dictionary) -> void:
	var id := str(item.get("id", ""))
	if id == "" or Story.has(story, "pickup_" + id):
		return
	busy = true
	_suspend_movement()
	Story.set_flag(story, "pickup_" + id)
	if _save() != "":
		Story.set_flag(story, "pickup_" + id, false)
		await dialog.say(["Could not save. It is still here."])
		busy = false
		return
	var icon: Sprite2D = _route_pickup_nodes.get(cell)
	if is_instance_valid(icon):
		icon.queue_free()
	_route_pickup_nodes.erase(cell)
	_route_pickup_index.erase(cell)
	if not bool(main.call("jingle", "item_jingle")):
		_sfx("item_get")
	var lines: Array = item.get("lines", [])
	if not lines.is_empty():
		await dialog.say(StoryText.fill_all(lines, _vars()))
	if await EchoScenes.after_pickup(main, self):   # Chapter 6: the fifth lost page opens the Silent Stacks door
		_place_npcs_for_flags()
	busy = false


# ================================================================== healing

## Your team is back to full HP (HP is otherwise carried from battle to battle).
func _heal_team() -> void:
	Story.clear_party_hp(story)
	_sfx("heal")


## The Kogane Inn: by day you sleep until night, at night until morning (WorldTime.rest), and the team is
## healed. On the PC clock or always-noon the clock can't move, so it's just a rest. The talk entry's
## "rest_lines" has what is said after waking up ("night", "morning" or "rest"), "decline_lines" for NO.
func _inn_rest(keeper: Actor, entry: Dictionary) -> void:
	var st: Dictionary = main.get("settings")
	var who := text.npc_name(keeper.actor_id)
	var want := WorldTime.rest_target(WorldTime.now(story, st))
	var offer := "Rest for a while?"
	if WorldTime.mode(st) == "game":
		offer = "Rest until morning?" if want == "morning" else "Rest until nightfall?"
	if await dialog.choose(["YES", "NO"], 1, offer, who) != 0:
		await dialog.say(StoryText.fill_all(entry.get("decline_lines", []), _vars()), who)
		return
	var quick := _reduced_motion()
	if not quick:
		var dark := create_tween()
		dark.tween_property(_flash, "color", Color(0, 0, 0, 1), 0.5)
		await dark.finished
	var slept := WorldTime.rest(story, st)
	_heal_team()
	if not quick:
		await get_tree().create_timer(0.7).timeout
		var light := create_tween()
		light.tween_property(_flash, "color", Color(0, 0, 0, 0), 0.6)
		await light.finished
	var said: Dictionary = entry.get("rest_lines", {})
	await dialog.say(StoryText.fill_all(said.get(slept if slept != "" else "rest", []), _vars()))


## The Humanmon Center nurse: asks, turns to the machine, heals, bows.
func _nurse_heal(nurse: Actor) -> void:
	var ev: Dictionary = text.section("events").get("nurse_heal", {})
	var who := text.npc_name(nurse.actor_id)
	var yes: int = await dialog.choose(["YES", "NO"], 1, StoryText.fill(str(ev.get("prompt", "Shall I heal your team?")), _vars()), who)
	if yes != 0:
		await dialog.say(StoryText.fill_all(ev.get("declined", []), _vars()), who)
		return
	await dialog.say(StoryText.fill_all(ev.get("start", []), _vars()), who)
	nurse.face("right")
	await get_tree().create_timer(0.35).timeout
	_heal_team()
	if not _reduced_motion():
		for i in 3:
			_flash.color = Color(1, 0.85, 0.9, 0.35)
			await get_tree().create_timer(0.12).timeout
			_flash.color = Color(1, 1, 1, 0.0)
			await get_tree().create_timer(0.18).timeout
	nurse.face("down")
	await dialog.say(StoryText.fill_all(ev.get("done", []), _vars()), who)
	await _offer_pc_box(who)


## After healing, the Center offers its PC box when there is anyone to move around, and its Move Reminder when a
## hero in the team has a move it learned and no longer knows (a hero carries 4, Progression.MOVE_SLOTS).
func _offer_pc_box(who: String) -> void:
	var options: Array = []
	if (story.get("party", []) as Array).size() > 1 or not (story.get("box", []) as Array).is_empty():
		options.append("PC BOX")
	if _can_remember_moves():
		options.append("MOVES")
	if options.is_empty():
		return
	options.append("NO THANKS")
	var ask := "Would you like to use the PC box?"
	if options.has("MOVES"):
		ask = "Would you like the PC box, or the Move Reminder for a move your team has forgotten?" if options.has("PC BOX") else "Would you like the Move Reminder? It brings back a move a hero has forgotten."
	var pick: int = await dialog.choose(options, options.size() - 1, ask, who)
	match str(options[pick]) if pick >= 0 and pick < options.size() else "":
		"PC BOX":
			await _open_overlay(PcBoxScreen.new(), {})
		"MOVES":
			await _open_overlay(MoveReminderScreen.new(), {})


func _can_remember_moves() -> bool:
	var content: ContentDB = main.get("content")
	for id in story.get("party", []):
		if content.characters.has(str(id)) and not Progression.forgotten_moves(story, content, str(id)).is_empty():
			return true
	return false


## Opens a full-screen menu (shop, PC box) over the field and waits for it to close.
func _open_overlay(screen: Control, props: Dictionary) -> void:
	screen.set("main", main)
	screen.set("story", story)
	for k in props:
		screen.set(k, props[k])
	_sfx("menu_open")
	add_child(screen)
	move_child(screen, _flash.get_index())
	await screen.finished
	_save()


# ================================================================== the starter

func _choose_starter(hale: Actor) -> void:
	var ev: Dictionary = text.section("events").get("choose_starter", {})
	var content: ContentDB = main.get("content")
	var pick := ""
	while true:
		pick = await _starter_picker(StoryText.fill(str(ev.get("prompt", "Which hero?")), _vars()))
		if pick == "":
			await dialog.say(["Take your time. Talk to me when you're ready."], text.npc_name("hale"))
			return
		var yes: int = await dialog.choose(["YES", "NO"], 1, StoryText.fill(str(ev.get("confirm", "")), _vars(pick)), text.npc_name("hale"), Vector2(-1, -1), true)
		if yes == 0:
			break
	Story.give_starter(story, pick)
	_save()
	if lab_crystals != null:
		lab_crystals.refresh(_starter_stone())   # its crystal on the table goes dark: the light is in your gauntlet
	await _starter_reveal(pick, StoryText.fill_all(ev.get("appear", []), _vars(pick)))
	await dialog.say(StoryText.fill_all(ev.get("after", []), _vars(pick)), text.npc_name("hale"))
	_place_npcs_for_flags()
	_save()


## Three cards (Mind, Soul, Power). Returns the chosen id, or "" if cancelled.
func _starter_picker(prompt: String) -> String:
	var content: ContentDB = main.get("content")
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var shade_r := ColorRect.new()
	shade_r.color = Color(0, 0, 0, 0.35)
	shade_r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(shade_r)
	var cards: Array = []
	for i in Story.STARTERS.size():
		var id: String = Story.STARTERS[i]
		var d: CharacterDef = content.characters[id]
		var card := Panel.new()
		card.position = Vector2(34 + i * 194, 20)   # leaves room for the key hint above the talk box
		card.size = Vector2(184, 214)
		root.add_child(card)
		var head := ColorRect.new()
		head.color = Stones.color(d.stone)
		head.position = Vector2(6, 6)
		head.size = Vector2(172, 26)
		card.add_child(head)
		var stone_l := Label.new()
		stone_l.text = "%s STONE" % Stones.display_name(d.stone).to_upper()
		stone_l.add_theme_font_size_override("font_size", 15)
		stone_l.add_theme_color_override("font_color", Color("202028") if UIKit.DARK_TEXT_STONES.has(d.stone) else Color.WHITE)
		stone_l.position = Vector2(10, 9)
		card.add_child(stone_l)
		if d.sheet != "" and ResourceLoader.exists(d.sheet):
			var fs := FighterSprite.new()
			fs.set_sheet(load(d.sheet))
			fs.position = Vector2(28, 30)
			fs.size = Vector2(128, 128)
			fs.custom_minimum_size = Vector2(128, 128)
			fs.stretch_mode = TextureRect.STRETCH_SCALE
			card.add_child(fs)
			fs.play("idle")
		else:
			var orb := Panel.new()
			var st := StyleBoxFlat.new()
			st.bg_color = Stones.color(d.stone).lightened(0.25)
			st.border_color = Stones.color(d.stone).darkened(0.4)
			st.set_border_width_all(3)
			st.set_corner_radius_all(50)
			orb.add_theme_stylebox_override("panel", st)
			orb.position = Vector2(42, 46)
			orb.size = Vector2(100, 100)
			card.add_child(orb)
			var ini := Label.new()
			var initials := ""
			for w in d.name.split(" "):
				initials += w.substr(0, 1)
			ini.text = initials
			ini.add_theme_font_size_override("font_size", 34)
			ini.add_theme_color_override("font_color", Color("202028"))
			ini.position = Vector2(0, 24)
			ini.size = Vector2(100, 50)
			ini.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			orb.add_child(ini)
		var nm := Label.new()
		nm.text = d.name
		nm.add_theme_font_size_override("font_size", 18)
		nm.add_theme_color_override("font_color", GauntletUI.GOLD_HI)
		nm.position = Vector2(0, 158)
		nm.size = Vector2(184, 24)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(nm)
		var ds := Label.new()
		ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # before the text (else it keeps a one-line width)
		ds.add_theme_font_size_override("font_size", 11)
		ds.add_theme_color_override("font_color", GauntletUI.TEXT_DIM)
		ds.text = d.description
		ds.position = Vector2(6, 182)
		ds.size = Vector2(172, 28)
		ds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(ds)
		cards.append(card)
	var hint := Label.new()
	hint.text = "Left/Right: look    %s: choose    %s: not yet" % [KeyBindings.hint("ui_accept"), KeyBindings.hint("ui_cancel")]
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color.WHITE)
	hint.add_theme_color_override("font_outline_color", Color("202028"))
	hint.add_theme_constant_override("outline_size", 4)
	hint.position = Vector2(0, 238)
	hint.size = Vector2(640, 20)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	root.add_child(hint)
	dialog.active = true
	dialog.visible = true
	var prompt_box := Panel.new()
	prompt_box.add_theme_stylebox_override("panel", DialogueBox.gold_style())
	prompt_box.position = DialogueBox.BOX_RECT.position
	prompt_box.size = DialogueBox.BOX_RECT.size
	root.add_child(prompt_box)
	var pl := Label.new()
	pl.text = prompt
	pl.add_theme_font_size_override("font_size", 18)
	pl.add_theme_color_override("font_color", GauntletUI.TEXT)
	pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pl.position = Vector2(18, 12)
	pl.size = prompt_box.size - Vector2(36, 24)
	prompt_box.add_child(pl)
	# What each starter plays like (signature move, style, one matchup) shows in the box for the card in focus,
	# so the first choice is about how you'll fight, not only the costume (playtest review, Dec 21 2026).
	var card_info: Dictionary = {}
	var info_v: Variant = text.section("events").get("choose_starter", {}).get("cards", {})
	if info_v is Dictionary:
		card_info = info_v
	var index := 0
	var result := ""
	picker_open = true
	var start_frame := Engine.get_process_frames()
	var last_index := -1
	var normal_style := DialogueBox.gold_style()
	var highlighted_style := DialogueBox.gold_style(true)
	while true:
		if index != last_index:
			for i in cards.size():
				(cards[i] as Panel).add_theme_stylebox_override("panel", highlighted_style if i == index else normal_style)
			last_index = index
			var about := str(card_info.get(Story.STARTERS[index], ""))
			if about != "":
				pl.text = "%s: %s" % [(content.characters[Story.STARTERS[index]] as CharacterDef).name, about]
				pl.add_theme_font_size_override("font_size", 13)
		await get_tree().process_frame
		if Engine.get_process_frames() - start_frame < 3:
			continue
		if Input.is_action_just_pressed("ui_left"):
			index = (index + 2) % 3
			_sfx("menu_move")
		elif Input.is_action_just_pressed("ui_right"):
			index = (index + 1) % 3
			_sfx("menu_move")
		elif Input.is_action_just_pressed("ui_accept"):
			_sfx("menu_select")
			result = Story.STARTERS[index]
			break
		elif Input.is_action_just_pressed("ui_cancel"):
			result = ""
			break
	picker_open = false
	dialog.active = false
	dialog.visible = false
	root.queue_free()
	await get_tree().process_frame
	return result


func _starter_reveal(id: String, lines: Array) -> void:
	var content: ContentDB = main.get("content")
	var d: CharacterDef = content.characters[id]
	_sfx("transform")
	var glow := ColorRect.new()
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glow.color = Stones.color(d.stone)
	glow.color.a = 0.0
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow)
	move_child(glow, dialog.get_index())
	var tw := create_tween()
	tw.tween_property(glow, "color:a", 0.75, 0.25)
	tw.tween_property(glow, "color", Color(1, 1, 1, 0.9), 0.15)
	tw.tween_property(glow, "color", Color(Stones.color(d.stone), 0.35), 0.4)
	await tw.finished
	var pic: Control
	if d.sheet != "" and ResourceLoader.exists(d.sheet):
		var fs := FighterSprite.new()
		fs.set_sheet(load(d.sheet))
		fs.stretch_mode = TextureRect.STRETCH_SCALE
		fs.size = Vector2(192, 192)
		fs.custom_minimum_size = Vector2(192, 192)
		fs.play("idle")
		pic = fs
	else:
		var l := Label.new()
		l.text = d.name
		l.add_theme_font_size_override("font_size", 40)
		l.add_theme_color_override("font_color", Color.WHITE)
		l.add_theme_color_override("font_outline_color", Color("202028"))
		l.add_theme_constant_override("outline_size", 8)
		l.size = Vector2(640, 192)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pic = l
	pic.position = Vector2((640 - pic.size.x) / 2.0, 40)
	pic.pivot_offset = pic.size / 2.0
	pic.scale = Vector2(0.2, 0.2)
	add_child(pic)
	move_child(pic, dialog.get_index())
	var t2 := create_tween()
	t2.tween_property(pic, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_sfx("send_out")
	main.call("jingle", "partner_jingle")
	await dialog.say(lines)
	glow.queue_free()
	pic.queue_free()


# ================================================================== battles

func _start_encounter(blot: Actor) -> void:
	if busy:
		return
	busy = true
	_queued_turn = ""
	_pause_requested = false
	if (story.get("party", []) as Array).is_empty():
		await dialog.say(["A Blot! You have no partner to fight with... Better stay away!"])
		busy = false
		return
	player.face(TownMap.dir_name(blot.cell - player.cell) if (blot.cell - player.cell).length() == 1 else player.facing)
	await _encounter_transition(blot, Color.WHITE, 2, 0.9)
	story["pos"] = [player.cell.x, player.cell.y]
	story["facing"] = player.facing
	_save()
	main.call("start_story_battle", str(blot.data["encounter"]), int(blot.data["level"]), blot.actor_id)


func _reduced_motion() -> bool:
	return bool((main.get("settings") as Dictionary).get("reduced_motion", false))


## The Stone of the starter you chose ("" before Hale's lab).
func _starter_stone() -> String:
	var id := str(story.get("starter", ""))
	var content: ContentDB = main.get("content")
	if id == "" or content == null or not content.characters.has(id):
		return ""
	return str((content.characters[id] as CharacterDef).stone)


## The alert belongs to the bubble; the sting belongs to the actual transition.
func _encounter_transition(actor: Actor, tint: Color, count: int, opacity: float, show_notice := true) -> void:
	_remember_spot(actor)
	if show_notice:
		actor.show_emote("!")
		_sfx("alert")
		await get_tree().create_timer(0.7).timeout
	_sfx("encounter")
	if not _reduced_motion():
		for i in count:
			_flash.color = Color(tint, opacity)
			await get_tree().create_timer(0.07).timeout
			_flash.color = Color(0, 0, 0, 0)
			await get_tree().create_timer(0.07).timeout
	_flash.color = Color(0, 0, 0, 0)
	var fade := create_tween()
	fade.tween_property(_flash, "color:a", 1.0, 0.3)
	await fade.finished


# ================================================================== cutscene camera

## Goku walks up to you the first time you step into the Route 1 clearing (before the spar).
func goku_should_approach() -> bool:
	return map != null and map.id == "route1_fork" and player != null and npcs.has("route1_goku") 		and not Story.has(story, "route1_spar_complete") and not (story.get("party", []) as Array).is_empty() 		and player.cell.y <= 27 and not bool(session.get("goku_scene_running", false)) and not bool(session.get("goku_met", false))


## Smoothly moves the camera to look at `world_pos` (a point on the map, in pixels).
func pan_camera(world_pos: Vector2, seconds: float) -> void:
	if cam_follow:
		cam_center = player.position + Vector2(0, -16) + _cam_lead.round()
	cam_follow = false
	if _reduced_motion() or seconds <= 0.0:
		cam_center = world_pos
		return
	if _pan_tw != null and _pan_tw.is_valid():
		_pan_tw.kill()
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_pan_tw = tw
	tw.tween_property(self, "cam_center", world_pos, seconds)
	await tw.finished


## Pans back to the player and follows them again.
func release_camera(seconds: float) -> void:
	if not cam_follow:
		await pan_camera(player.position + Vector2(0, -16), seconds)
	cam_follow = true


# ------------------------------------------------------------------ skipping scenes you've seen
# A cutscene runs between its film bars. Its first spoken line names it; once you've watched it (in any save) a
# Skip button shows the next time it plays. Skipping still runs every step of the scene (so the story moves on the
# same way) but very fast, under a dark screen and with no sounds; a question in the middle stops the skip.
const SKIP_SPEED := 10.0
var _scene_on := false
var _scene_key := ""
var _skipping := false
var _skip_btn: Button
var _skip_shade: ColorRect
var _skip_started := 0


func _scene_mark(on: bool) -> void:
	if on and not _scene_on:
		_scene_on = true
		_scene_key = ""
		if dialog != null and not dialog.line_started.is_connected(_scene_line):
			dialog.line_started.connect(_scene_line)
			dialog.choice_started.connect(_stop_skip)
	elif not on and _scene_on:
		_scene_on = false
		if _scene_key != "":
			var seen: Array = (main.get("progress") as Dictionary).get("seen_scenes", [])
			if not seen.has(_scene_key):
				seen.append(_scene_key)
				(main.get("progress") as Dictionary)["seen_scenes"] = seen
		_stop_skip()
		if _skip_btn != null:
			_skip_btn.visible = false


func _scene_line(text: String) -> void:
	if not _scene_on or _scene_key != "":
		return
	_scene_key = (map.id + "|" + text).md5_text().substr(0, 16)
	var seen: Array = (main.get("progress") as Dictionary).get("seen_scenes", [])
	if seen.has(_scene_key) and not _skipping:
		_show_skip()


func _show_skip() -> void:
	if _skip_btn == null:
		_skip_btn = Button.new()
		_skip_btn.text = "Skip  (Esc)"
		_skip_btn.focus_mode = Control.FOCUS_NONE
		_skip_btn.add_theme_font_size_override("font_size", 12)
		_skip_btn.position = Vector2(VIEW.x - 96, 6)
		_skip_btn.size = Vector2(88, 22)
		_skip_btn.pressed.connect(_start_skip)
		add_child(_skip_btn)
	move_child(_skip_btn, -1)
	_skip_btn.visible = true


func _start_skip() -> void:
	if _skipping or not _scene_on:
		return
	_skipping = true
	_skip_started = Time.get_ticks_msec()
	if _skip_btn != null:
		_skip_btn.visible = false
	if _skip_shade == null:
		_skip_shade = ColorRect.new()
		_skip_shade.color = Color(0, 0, 0, 0.88)
		_skip_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_skip_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var l := Label.new()
		l.text = "Skipping..."
		l.position = Vector2(VIEW.x - 110, VIEW.y - 30)
		l.add_theme_font_size_override("font_size", 14)
		_skip_shade.add_child(l)
		add_child(_skip_shade)
	move_child(_skip_shade, -1)
	_skip_shade.visible = true
	dialog.fast_forward = true
	main.set("muted_for_skip", true)
	Engine.time_scale = SKIP_SPEED


func _stop_skip() -> void:
	if not _skipping:
		return
	_skipping = false
	Engine.time_scale = 1.0
	main.set("muted_for_skip", false)
	if dialog != null:
		dialog.fast_forward = false
	if _skip_shade != null:
		_skip_shade.visible = false


func _exit_tree() -> void:
	_stop_skip()


## Black film bars slide in from the top and bottom (or out again).
func cinema_bars(on: bool, seconds := 0.45) -> void:
	_scene_mark(on)
	if _cinema_bars.is_empty():
		for i in 2:
			var bar := ColorRect.new()
			bar.color = Color(0, 0, 0, 1)
			bar.size = Vector2(VIEW.x, CINEMA_BAR)
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			bar.position = Vector2(0, -CINEMA_BAR if i == 0 else VIEW.y)
			add_child(bar)
			_cinema_bars.append(bar)
	for bar in _cinema_bars:
		move_child(bar, -1)
	if on and _banner != null:
		if _banner_tw != null and _banner_tw.is_valid():
			_banner_tw.kill()   # its own slide-in would fight the slide-out and leave it half under the bar
		_banner_tw = create_tween()
		_banner_tw.tween_property(_banner, "position:y", -50.0, 0.2)
	if dialog != null:
		move_child(dialog, -1)
	var top := 0.0 if on else -CINEMA_BAR
	var bottom := VIEW.y - CINEMA_BAR if on else VIEW.y
	if _reduced_motion():
		_cinema_bars[0].position.y = top
		_cinema_bars[1].position.y = bottom
		return
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_cinema_bars[0], "position:y", top, seconds)
	tw.tween_property(_cinema_bars[1], "position:y", bottom, seconds)
	await tw.finished


## A white flash over the whole field (the power-up and battle start).
func screen_flash(alpha: float, seconds: float) -> void:
	if _reduced_motion():
		return
	_flash.color = Color(1, 1, 1, alpha)
	var tw := create_tween()
	tw.tween_property(_flash, "color:a", 0.0, seconds)
	await tw.finished
	_flash.color = Color(0, 0, 0, 0)


## A dramatic close-up before a big fight: the field darkens, a gold band sweeps across, the
## opponent's full battle model slides in breathing (its idle animation), with a name card.
## Used for Goku's spar and Kratos at the pedestal (see SPLASH).
func boss_splash(char_id: String, title: String, subtitle: String, accent := GauntletUI.GOLD) -> void:
	var def: CharacterDef = (main.get("content") as ContentDB).get_character(char_id)
	if def == null or def.sheet == "" or not ResourceLoader.exists(def.sheet):
		return
	var quick := _reduced_motion()
	var hud_was := hud != null and hud.visible
	if hud != null:
		hud.visible = false
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	move_child(layer, -1)
	for bar in _cinema_bars:
		move_child(bar, -1)
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.02, 0.06, 0.0)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(shade)
	# A slanted gold band behind the fighter.
	var band := Polygon2D.new()
	band.polygon = PackedVector2Array([Vector2(0, 150), Vector2(VIEW.x, 92), Vector2(VIEW.x, 262), Vector2(0, 320)])
	band.color = Color(accent, 0.92)
	var inner := Polygon2D.new()
	inner.polygon = PackedVector2Array([Vector2(0, 160), Vector2(VIEW.x, 102), Vector2(VIEW.x, 252), Vector2(0, 310)])
	inner.color = Color(0.12, 0.08, 0.16, 0.96)
	band.add_child(inner)
	band.position.x = -VIEW.x
	layer.add_child(band)
	# Speed lines streaming across the band.
	var lines := Node2D.new()
	inner.add_child(lines)
	for i in 14:
		var ln := ColorRect.new()
		ln.color = Color(1, 0.9, 0.6, 0.18 + 0.05 * (i % 3))
		ln.size = Vector2(60 + 13 * (i % 5), 2)
		ln.position = Vector2(37 * i % int(VIEW.x), 130 + (i * 53) % 150)
		lines.add_child(ln)
	# The fighter, big. Sheets face right; the opponent faces the player (left).
	var fighter := FighterSprite.new()
	fighter.set_sheet(load(def.sheet) if ResourceLoader.exists(def.sheet) else null)   # the web build may still be fetching it
	fighter.flip_h = true
	fighter.still_idle = quick
	fighter.size = Vector2(256, 256)
	fighter.position = Vector2(VIEW.x + 40, 46)
	layer.add_child(fighter)
	var name_l := Label.new()
	name_l.text = title.to_upper()
	name_l.add_theme_font_size_override("font_size", 40)
	name_l.add_theme_color_override("font_color", accent.lightened(0.15))
	name_l.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.02))
	name_l.add_theme_constant_override("outline_size", 8)
	name_l.position = Vector2(-320, 176)
	layer.add_child(name_l)
	var sub_l := Label.new()
	sub_l.text = subtitle
	sub_l.add_theme_font_size_override("font_size", 16)
	sub_l.add_theme_color_override("font_color", Color(0.96, 0.92, 0.84))
	sub_l.add_theme_color_override("font_outline_color", Color(0.05, 0.03, 0.06))
	sub_l.add_theme_constant_override("outline_size", 5)
	sub_l.position = Vector2(-320, 228)
	layer.add_child(sub_l)
	_sfx("charge")
	if quick:
		shade.color.a = 0.72
		band.position.x = 0
		fighter.position.x = 356
		name_l.position.x = 40
		sub_l.position.x = 44
		await get_tree().create_timer(1.6).timeout
	else:
		var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(shade, "color:a", 0.72, 0.3)
		tw.tween_property(band, "position:x", 0.0, 0.32)
		tw.tween_property(fighter, "position:x", 356.0, 0.42).set_delay(0.12).set_trans(Tween.TRANS_BACK)
		tw.tween_property(name_l, "position:x", 40.0, 0.36).set_delay(0.3)
		tw.tween_property(sub_l, "position:x", 44.0, 0.36).set_delay(0.4)
		await tw.finished
		_sfx("crit_flash")
		_sfx("story_boss")   # the boom under the name (ElevenLabs, assets/sfx/story/boss.wav)
		cam_shake = 6.0
		screen_flash(0.5, 0.25)
		# Hold while the speed lines stream and the model slowly pushes in.
		var hold := create_tween().set_parallel()
		hold.tween_property(lines, "position:x", -260.0, 1.9)
		hold.tween_property(fighter, "scale", Vector2(1.06, 1.06), 1.9)
		hold.tween_property(fighter, "position", Vector2(348, 38), 1.9)
		await hold.finished
		var out := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		out.tween_property(layer, "modulate:a", 0.0, 0.3)
		await out.finished
	layer.queue_free()
	if hud != null:
		hud.visible = hud_was


## Walks `a` along a path to the cell next to the player, then both face each other.
func walk_up_to_player(a: Actor) -> void:
	var path := map.find_path(a.cell, player.cell)
	if path.size() > 1:
		path.resize(path.size() - 1)
		# In a scene the camera glides once, timed to the walk, to frame the two of you where they will stop
		# (instead of sliding, stopping while they still walk, and sliding again).
		var stop: Vector2i = path[path.size() - 1]
		var tiles := path.size() - (1 if path[0] == a.cell else 0)
		if not cam_follow and tiles > 0:
			pan_camera((Actor.feet(stop) + player.position) / 2.0 + Vector2(0, -16), maxf(0.3, tiles * NPC_TICKS * Actor.TICK))
		for c in path:
			if c == player.cell:
				break
			await a.step(TownMap.dir_name(c - a.cell), NPC_TICKS)
	var d := player.cell - a.cell
	if absi(d.x) + absi(d.y) == 1:
		a.face(TownMap.dir_name(d))
		player.face(OPPOSITE[TownMap.dir_name(d)])


## Someone walks away toward `to` (a few steps at most, never through you) and fades out over the last two steps,
## like Jun leaving the Route 1 fork. They stay hidden; the caller sets the flag that keeps them off the map.
func walk_off(a: Actor, to: Vector2i, max_steps := 6) -> void:
	if a == null or not is_instance_valid(a):
		return
	var route: Array[Vector2i] = []
	for c in map.find_path(a.cell, to):
		if c == a.cell:
			continue
		if c == player.cell or _occupant(c) != null or route.size() >= max_steps:
			break
		route.append(c)
	var quick := _reduced_motion()
	for i in route.size():
		if i == maxi(0, route.size() - 2) and not quick:
			var tw := a.create_tween()
			tw.tween_property(a, "modulate:a", 0.0, 16 * Actor.TICK * float(route.size() - i))
		await a.step(TownMap.dir_name(route[i] - a.cell), 16)
	if route.is_empty() and not quick:
		var fade := a.create_tween()
		fade.tween_property(a, "modulate:a", 0.0, 0.35)
		await fade.finished
	a.modulate.a = 0.0
	a.hide()


# ================================================================== the menu

## The Esc menu, from the key or the gear button (FieldButtons). Mid-step it opens when the tile is reached.
func open_field_menu() -> void:
	if not _movement_allowed():
		return
	if player.moving:
		_pause_requested = true
	else:
		_open_menu()


## The TOWN MAP has been handed over (Hale gives it with the starter), so M and the map button can open it.
func town_map_ready() -> bool:
	return Story.has(story, "has_starter")


## M (owner, Dec 21 2026: "pressing m should open map") or the map button: the TOWN MAP straight from the field.
func open_town_map() -> void:
	if not _movement_allowed():
		return
	if not town_map_ready():
		_sfx("error")
		return
	if player.moving:
		_map_requested = true
		return
	busy = true
	_suspend_movement()
	_map_requested = false
	var screen: Control = (load("res://scripts/overworld/world_map_screen.gd") as GDScript).new()
	screen.main = main
	screen.story = story
	add_child(screen)
	move_child(screen, _flash.get_index())
	await screen.closed
	if is_instance_valid(screen):
		screen.queue_free()
	busy = false


func _open_menu() -> void:
	busy = true
	_suspend_movement()
	_pause_requested = false
	menu = PauseMenu.new()
	menu.main = main
	menu.ow = self
	menu.story = story
	add_child(menu)
	move_child(menu, _flash.get_index())
	var result: String = await menu.finished
	menu = null
	if result == "title":
		main.call("show_launch")
		return
	busy = false


func _save() -> String:
	if player != null:
		story["pos"] = [player.cell.x, player.cell.y]
		story["facing"] = player.facing
	return str(main.call("save_now"))


## Ground effects for the tile you just reached: a puff on landing a hop, dust when running on dry ground, a splash
## in the rain, grass bits in tall grass. Looks only (FieldFx); reduced motion turns them off.
func _field_step(was_hop: bool, going: Vector2i) -> void:
	if field_fx == null or _reduced_motion() or map.indoor:
		return
	var at := player.position
	var wet := not map.indoor and not map.covered and WorldTime.weather(story, main.get("settings")) in ["rain", "storm"] \
		and not str(map.id).contains("cave")
	if map.is_tall_grass(player.cell):
		field_fx.puff("leaves", at, going)
	elif was_hop:
		field_fx.puff("land", at, going)
	elif wet:
		field_fx.puff("splash", at, going)
	elif _running() and map.terrain_at(player.cell) in [":", "=", "#"]:
		field_fx.puff("dust", at, going)


## A quiet footstep that matches the ground (grass, street, sand, wood), alternating two sounds.
func _footstep() -> void:
	var t := map.terrain_at(player.cell)
	var kind := "grass"
	if t == "." and map.floor_sound != "":
		kind = map.floor_sound   # a steel yard clanks, a library floor knocks, sand crunches
	match t:
		"=", "#":
			kind = "path"
		":":
			kind = "sand"
		"+", "i":
			kind = "wood"
	_step_alt = 1 - _step_alt
	_sfx("step_%s_%d" % [kind, _step_alt + 1])


func _sfx(n: String) -> void:
	main.call("sfx", n)
