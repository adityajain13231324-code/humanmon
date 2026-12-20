class_name PartnerFollower
extends Node2D
## Your lead hero (team slot 1) walks one tile behind you on outdoor maps, on the exact path you walked.
## It is drawn with its small hero icon (assets/ui/hero_icons, two bounce frames), a soft shadow, and the grass
## in front of its legs in tall grass, and it is y-sorted with everyone else. It never blocks anything: it is not
## a map occupant, so doors, people and warps ignore it.
## Hidden indoors, during the Goku spar, while you step through a door, while someone else stands where it would be,
## when the story sets the flag "partner_hidden", and when OPTIONS -> CONTROLS -> "Partner follows" is off. It stays
## with you in other story scenes (like Jun walking up), the way a follower does.
## Face it and press Z for a short line from data/story/partner_lines.json.
## Moods: a flex when it comes back from a battle with more XP, a trophy after a level up, and now and then while you
## stand still a small bubble (a worried drop when its HP is low, a moon at night, "..." in the rain, otherwise a
## note, a smile, a heart or a sparkle).
## Hooks in overworld_screen.gd: PartnerFollower.mount() in _build_world, and partner_line() in _interact.

const LINES_PATH := "res://data/story/partner_lines.json"
const GAP := 32.0              # how far behind you it walks (pixels of path)
const GRASS_FRONT := preload("res://assets/overworld/grass_front.png")
const SIZE := 40               # the hero icon frame (HeroIcon.SIZE)

var ow: Node                   # the OverworldScreen
var hero_id := ""
var cell := Vector2i(-99, -99)
var facing := "down"
var shown := 0.0               # 0 hidden .. 1 visible (fades)
var _path: Array[Vector2] = [] # where you walked, oldest first
var _last := Vector2.INF
var _t := 0.0
var _moving := false
var _grass: Sprite2D
var _bubble: Sprite2D
var _idle := 0.0
var _rng := RandomNumberGenerator.new()
const IDLE_MOOD := 9.0          # seconds standing still before a mood bubble
## The lead's level and XP the last time a map was shown, so coming back from a battle can show how it went.
static var _last_growth := {}


## Adds the follower to the map's y-sorted actor layer. Returns null where it never appears (indoors).
static func mount(screen: Node, actors: Node2D) -> PartnerFollower:
	var map: TownMap = screen.get("map")
	if map == null or map.indoor:
		return null
	var p := PartnerFollower.new()
	p.ow = screen
	p.name = "Partner"
	actors.add_child(p)
	p._start()
	return p


func _start() -> void:
	_grass = Sprite2D.new()
	_grass.texture = GRASS_FRONT
	var map: TownMap = ow.get("map")
	if map.grass_front != "" and ResourceLoader.exists(map.grass_front, "Texture2D"):
		_grass.texture = load(map.grass_front)
	_grass.centered = false
	_grass.position = Vector2(-16, -30)
	_grass.visible = false
	add_child(_grass)
	_restart()
	_check_growth()


## Starts again right behind you (after a jump such as a warp or a cutscene putting you somewhere new).
func _restart() -> void:
	var player: Actor = ow.get("player")
	if player == null:
		return
	var map: TownMap = ow.get("map")
	_path.clear()
	var behind: Vector2i = player.cell - TownMap.DIRS.get(player.facing, Vector2i.DOWN)
	if map != null and not map.is_blocked(behind) and map.warp_at(behind).is_empty():
		_path.append(Actor.feet(behind))
	_path.append(player.position)
	_last = player.position
	facing = player.facing
	_place()


## Who leads the team right now ("" for nobody).
func lead_id() -> String:
	var story: Dictionary = ow.get("story")
	var party: Array = story.get("party", [])
	return str(party[0]) if not party.is_empty() else ""


## Whether it should be on screen now.
func wanted() -> bool:
	var story: Dictionary = ow.get("story")
	var settings: Dictionary = ow.get("main").get("settings")
	var player: Actor = ow.get("player")
	var map: TownMap = ow.get("map")
	var session: Dictionary = ow.get("session")
	return lead_id() != "" and bool(settings.get("partner", false)) and map != null and not map.indoor \
		and not Story.has(story, "partner_hidden") and not crowded() \
		and not bool(session.get("goku_scene_running", false)) and not bool(session.get("partner_in_scene", false)) \
		and player != null and player.visible \
		and player.modulate.a > 0.6 and _path_length() >= GAP - 0.5


func _process(delta: float) -> void:
	_t += delta
	var player: Actor = ow.get("player")
	if player == null:
		return
	hero_id = lead_id()
	if _last != Vector2.INF and player.position.distance_to(_last) > 40.0:
		_restart()           # you were moved (a warp, a cutscene): start again behind you
	elif player.position != _last:
		_path.append(player.position)
		_last = player.position
		_trim()
	var before := position
	_place()
	var d := position - before
	_moving = d.length() > 0.01
	if _moving:
		if absf(d.x) > absf(d.y):
			facing = "right" if d.x > 0 else "left"
		else:
			facing = "down" if d.y > 0 else "up"
	var target := 1.0 if wanted() else 0.0
	var reduced := bool((ow.get("main").get("settings") as Dictionary).get("reduced_motion", false))
	shown = target if reduced else move_toward(shown, target, delta * 5.0)
	visible = shown > 0.0
	var map: TownMap = ow.get("map")
	_grass.visible = map != null and map.is_tall_grass(cell)
	_update_mood(delta, player)
	queue_redraw()


## True while a person, Blot or wild hero stands where the partner would be (it steps out of the way).
func crowded() -> bool:
	for group in ["npcs", "blots", "wilds"]:
		var d: Variant = ow.get(group)
		if not d is Dictionary:
			continue
		for a: Variant in (d as Dictionary).values():
			if a is Actor and is_instance_valid(a) and (a as Actor).visible and (a as Actor).position.distance_to(position) < 24.0:
				return true
	return false


## The partner's own bubbles (Gemini pack 6, assets/ui/emotes/bond_*.png) used in place of the shared ones.
const BOND := {"heart": "bond_hearts", "star": "bond_trophy", "sweat": "bond_worry", "music": "bond_note_star",
		"moon": "bond_moon", "smile": "bond_smile", "flex": "bond_flex", "sparkle": "bond_sparkle"}


## A small bubble over the partner's head ("heart", "star", "sweat", "dots", "music", "moon", "smile", "flex",
## "sparkle"). Its own bond_ picture when there is one, else the shared one in assets/ui/emotes/.
func emote(kind: String, seconds := 1.2) -> void:
	var path := "res://assets/ui/emotes/%s.png" % str(BOND.get(kind, kind))
	if not ResourceLoader.exists(path):
		path = "res://assets/ui/emotes/%s.png" % kind
	if not ResourceLoader.exists(path) or shown < 0.5:
		return
	if _bubble != null and is_instance_valid(_bubble):
		_bubble.queue_free()
	var b := Sprite2D.new()
	b.texture = load(path)
	b.offset = Vector2(0, -12)
	# beside its head, not above it: it walks right behind you, so straight up would sit on top of you
	b.position = Vector2(-22 if facing == "right" else 22, -SIZE + 8)
	b.flip_h = facing != "right"
	b.z_index = 5
	b.scale = Vector2(0.3, 0.3)
	add_child(b)
	_bubble = b
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2(1.15, 1.15), 0.1)
	tw.tween_property(b, "scale", Vector2.ONE, 0.08)
	tw.tween_interval(seconds)
	tw.tween_property(b, "modulate:a", 0.0, 0.2)
	tw.tween_callback(b.queue_free)


## The lead's level and XP as one growing number (level first).
func growth() -> int:
	var story: Dictionary = ow.get("story")
	var rec: Dictionary = (story.get("humanmons", {}) as Dictionary).get(hero_id, {})
	return int(rec.get("level", 1)) * 1000000 + int(rec.get("xp", 0))


## On each new map: more XP than last time = a heart, a new level = a star.
func _check_growth() -> void:
	hero_id = lead_id()
	if hero_id == "":
		return
	var now := growth()
	var before := int(_last_growth.get(hero_id, now))
	_last_growth[hero_id] = now
	if now <= before:
		return
	var kind := "star" if now / 1000000 > before / 1000000 else "flex"   # a new level: a trophy; more XP: a flex
	var tw := create_tween()   # bound to the partner, so it simply stops if the map closes first
	tw.tween_interval(0.7)
	tw.tween_callback(emote.bind(kind, 1.4))


## Standing still for a while: a little bubble that says how the partner feels.
func _update_mood(delta: float, player: Actor) -> void:
	if player.moving or shown < 0.99 or bool(ow.get("busy")) or ow.get("dialog") != null and bool((ow.get("dialog") as Node).get("active")):
		_idle = 0.0
		return
	_idle += delta
	if _idle < IDLE_MOOD:
		return
	_idle = -_rng.randf_range(4.0, 10.0)   # the next one comes a good while later
	emote(mood(), 1.3)


## Which bubble fits now.
func mood() -> String:
	var story: Dictionary = ow.get("story")
	var main: Node = ow.get("main")
	var content: ContentDB = main.get("content")
	var def: CharacterDef = content.get_character(hero_id) if content != null else null
	if def != null:
		var max_hp := Progression.hp_at(def.hp, int(((story.get("humanmons", {}) as Dictionary).get(hero_id, {}) as Dictionary).get("level", 1)))
		var hp := int((story.get("hp", {}) as Dictionary).get(hero_id, max_hp))
		if hp * 4 <= max_hp:
			return "sweat"
	var settings: Dictionary = main.get("settings")
	if WorldTime.night_amount(WorldTime.now(story, settings)) > 0.5:
		return "moon"
	if WorldTime.weather(story, settings) in ["rain", "storm"]:
		return "dots"
	return ["music", "music", "smile", "smile", "heart", "sparkle"][_rng.randi() % 6]


func _path_length() -> float:
	var total := 0.0
	for i in range(1, _path.size()):
		total += _path[i].distance_to(_path[i - 1])
	return total


## Keeps only the last bit of the path (enough to stand GAP behind you).
func _trim() -> void:
	var total := 0.0
	var i := _path.size() - 1
	while i > 0:
		total += _path[i].distance_to(_path[i - 1])
		if total > GAP * 2.0:
			_path = _path.slice(i - 1)
			return
		i -= 1


## Stands GAP pixels back along your path (or at its start, if you haven't walked that far yet).
func _place() -> void:
	var need := GAP
	var at := _path[0] if not _path.is_empty() else position
	var i := _path.size() - 1
	while i > 0:
		var seg := _path[i].distance_to(_path[i - 1])
		if seg >= need:
			at = _path[i].lerp(_path[i - 1], need / seg)
			break
		need -= seg
		i -= 1
	position = at.round()
	cell = Vector2i(roundi((position.x - 16.0) / 32.0), roundi((position.y - 30.0) / 32.0))


func _draw() -> void:
	if hero_id == "":
		return
	var a := shown
	# soft shadow under the feet
	for k in 3:
		draw_set_transform(Vector2(0, -1), 0.0, Vector2(1.0, 0.42))
		draw_circle(Vector2.ZERO, 11.0 - k * 3.0, Color(0, 0, 0, 0.13 * a))
	draw_set_transform(Vector2.ZERO)
	var bounced := false
	var lift := 0.0
	if _moving:
		bounced = int(_t / 0.13) % 2 == 1
		lift = 1.0 if bounced else 0.0
	else:
		bounced = int(_t / 0.6) % 2 == 1
	var tex := HeroIcon.texture(hero_id)
	var src := Rect2(SIZE if bounced else 0, 0, SIZE, SIZE)
	var flip := facing == "left"
	var dst := Rect2(Vector2(-SIZE / 2.0, -SIZE + 3.0 - lift), Vector2(SIZE, SIZE))
	if flip:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
	var shade := Color(0.86, 0.86, 0.9, a) if facing == "up" else Color(1, 1, 1, a)
	draw_texture_rect_region(tex, dst, src, shade)
	draw_set_transform(Vector2.ZERO)
	_grass.modulate.a = a


## True when the partner is on screen standing on `c` (the tile you are facing).
func is_at(c: Vector2i) -> bool:
	return shown > 0.5 and c == cell


## Turns toward you and returns a line to say (with the hero's name in front), or [] for none.
func talk(toward: Vector2i, night: bool) -> Array:
	var d := toward - cell
	if d != Vector2i.ZERO:
		if absi(d.x) > absi(d.y):
			facing = "right" if d.x > 0 else "left"
		else:
			facing = "down" if d.y > 0 else "up"
	var map: TownMap = ow.get("map")
	var line := pick_line(load_lines(), hero_id, map.id if map != null else "", night, randi())
	if line == "":
		return []
	emote("heart" if mood() != "sweat" else "sweat", 0.9)
	_idle = 0.0
	var content: ContentDB = ow.get("main").get("content")
	var def: CharacterDef = content.get_character(hero_id) if content != null else null
	return ["%s: %s" % [def.name if def != null else hero_id.capitalize(), line]]


static func load_lines() -> Dictionary:
	if not FileAccess.file_exists(LINES_PATH):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(LINES_PATH))
	return (d as Dictionary).get("lines", {}) if d is Dictionary else {}


## Picks a line: one for this map if the hero has any, else one for night (at night), else a general one.
## Heroes without their own lines use "_any". `roll` picks among the choices.
static func pick_line(lines: Dictionary, id: String, map_id: String, night: bool, roll: int) -> String:
	var mine: Dictionary = lines.get(id, lines.get("_any", {}))
	var pool: Array = []
	if mine.has(map_id):
		pool = mine[map_id]
	elif night and mine.has("night"):
		pool = mine["night"]
	else:
		pool = mine.get("any", [])
	if pool.is_empty():
		pool = (lines.get("_any", {}) as Dictionary).get("any", [])
	return str(pool[posmod(roll, pool.size())]) if not pool.is_empty() else ""


## Problems with partner_lines.json: unknown hero ids, unknown maps, empty or missing lines.
static func validate(lines: Dictionary, known_ids: Array, known_maps: Array) -> Array[String]:
	var errors: Array[String] = []
	if not lines.has("_any"):
		errors.append("partner lines: no \"_any\" lines for heroes without their own")
	for id: String in lines:
		if id != "_any" and not known_ids.has(id):
			errors.append("partner lines: unknown hero '%s'" % id)
		var mine: Variant = lines[id]
		if not mine is Dictionary or not (mine as Dictionary).has("any"):
			errors.append("partner lines: '%s' needs an \"any\" list" % id)
			continue
		for key: String in mine:
			if key != "any" and key != "night" and not known_maps.has(key):
				errors.append("partner lines: '%s' has lines for unknown place '%s'" % [id, key])
			var pool: Variant = mine[key]
			if not pool is Array or (pool as Array).is_empty():
				errors.append("partner lines: '%s' / '%s' is empty" % [id, key])
				continue
			for line: Variant in pool:
				if not line is String or str(line).strip_edges() == "":
					errors.append("partner lines: '%s' / '%s' has an empty line" % [id, key])
	return errors
