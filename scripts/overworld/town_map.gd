class_name TownMap
extends RefCounted
## One overworld map, loaded from data/maps/<id>.json (made by tools/make_town.py).
## Pure data + rules (blocked cells, doors, signs, paths). No drawing here.

const DIRS := {"down": Vector2i(0, 1), "up": Vector2i(0, -1), "left": Vector2i(-1, 0), "right": Vector2i(1, 0)}

var id := ""
var display_name := ""
var width := 0
var height := 0
var tile := 32
var ground_path := ""
var above_path := ""
var foreground_regions: Array = []   # [x, y, width, height] copied from the ground above actors
var blocked := PackedByteArray()
var terrain: Array = []
var buildings: Array = []
var signs: Array = []
var npcs: Array = []
var blots: Array = []
var spawns: Dictionary = {}
var flowers: Array = []
var sparkles: Array = []
var warps: Array = []        # {x, y, kind: "door" (walk up into it) or "step" (walk onto it), to: map id, spawn}
var pickups: Array = []     # optional one-time world items; flags live in Story
var reveal_walls: Array = []   # ink-fake walls for the REVEAL field power (see FieldPowers)
var step_gaps: Array = []      # gaps the STEP field power blinks across: {id, cells: [[x, y]...], bridged_if}
var still_things: Array = []   # moving things the STILL field power stops (see StillThings)
var smash_rocks: Array = []    # cracked boulders and junk walls the SMASH field power breaks (see FieldPowers)
var echo_spots: Array = []     # old things ECHO lets you hear (see FieldPowers)
## Magnet rails and conveyor belts (Chapter 5): {Vector2i cell: direction}. Stepping onto one carries you along
## until the next cell is blocked or not a slide. "slides": [{"dir": "left", "cells": [[x, y], ...], "off_if": flag}].
var slides: Dictionary = {}
var slides_off_if: Dictionary = {}   # Vector2i -> flag that stops that slide ("" = always on)
var fog: Dictionary = {}       # rolling fog over part of the map (see MireFog)
var oil: Dictionary = {}       # the Fog Maze's lamp oil and lanterns (see GroveOil)
var mirror: Dictionary = {}    # the Mirror Hall's Reflection and plates (see MirrorTwin)
var glow_spots: Array = []     # things only GLOW wakes (see GlowSpots)
var music_festival := ""       # the song on Lantern Festival nights (LanternScenes.FESTIVAL_FLAG)
var overlays: Array = []       # pictures shown or hidden by story flags: {texture, x, y, show_if, hide_if, pulse, spin}
var music := ""
var music_fallback := ""   # played when the map's own song file isn't in assets/music yet
## {"flag": ..., "music": ...}: once that story flag is set, this song plays here instead (Clockspire after it wakes).
var music_after := {}
## The footstep on plain "." ground when the map is not grass (sand, path, wood); "" = grass.
var floor_sound := ""
var ambience := ""
var grass_front := ""          # optional per-map "grass in front of your legs" picture (default: assets/overworld/grass_front.png)
var indoor := false
## A big place under a roof (the Dead Foundry, the Echo Archive): no sky, weather or day and night, like a room,
## but the camera, the minimap and the fog of war work as they do outside.
var covered := false
## Under a roof (indoor or covered): the light's colour, e.g. "#c8b0a8" for a dim, hot foundry. "" = plain lamplight.
var tint := ""
## Drifting specks over the floor of a covered place: "embers" (rising sparks) or "pages" (falling paper). "" = none.
var motes := ""
var baked_depth := false        # true: the buildings' shading and shadows are already in the ground picture (Gemini towns)
var lights_path := ""          # night light map (added on top at night), made by tools/make_town.py
var smoke: Array = []         # [x, y] pixel spots of chimney tops
var errors: Array[String] = []

var _door_index: Dictionary = {}   # Vector2i -> building dict
var _sign_index: Dictionary = {}   # Vector2i -> sign id
var _warp_index: Dictionary = {}   # Vector2i -> warp dict
var _counters: Dictionary = {}     # Vector2i -> true (you can talk across these)
var _horizontal_rails: Dictionary = {}   # Upper tile of a railing on the edge between two rows
var _ledges: Dictionary = {}       # Vector2i -> direction you may hop over it ("down" = FireRed south ledge)


static func load_file(path: String) -> TownMap:
	var m := TownMap.new()
	if not FileAccess.file_exists(path):
		m.errors.append("Map file missing: %s" % path)
		return m
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		m.errors.append("Map file is not valid JSON: %s" % path)
		return m
	m._from(json.data)
	return m


func _from(d: Dictionary) -> void:
	id = str(d.get("id", ""))
	display_name = str(d.get("name", id))
	width = int(d.get("width", 0))
	height = int(d.get("height", 0))
	tile = int(d.get("tile", 32))
	ground_path = str(d.get("ground", ""))
	above_path = str(d.get("above", ""))
	foreground_regions = d.get("foreground_regions", [])
	terrain = d.get("terrain", [])
	buildings = d.get("buildings", [])
	signs = d.get("signs", [])
	npcs = d.get("npcs", [])
	blots = d.get("blots", [])
	spawns = d.get("spawns", {})
	flowers = d.get("flowers", [])
	sparkles = d.get("sparkles", [])
	warps = d.get("warps", [])
	pickups = d.get("pickups", [])
	reveal_walls = d.get("reveal_walls", [])
	overlays = d.get("overlays", [])
	step_gaps = d.get("step_gaps", [])
	still_things = d.get("still_things", [])
	smash_rocks = d.get("smash_rocks", [])
	echo_spots = d.get("echo_spots", [])
	fog = d.get("fog", {})
	oil = d.get("oil", {})
	mirror = d.get("mirror", {})
	glow_spots = d.get("glow_spots", [])
	music_festival = str(d.get("music_festival", ""))
	music = str(d.get("music", ""))
	music_fallback = str(d.get("music_fallback", ""))
	floor_sound = str(d.get("floor_sound", ""))
	music_after = d.get("music_after", {})
	ambience = str(d.get("ambience", ""))
	baked_depth = bool(d.get("baked_depth", false))
	grass_front = str(d.get("grass_front", ""))
	indoor = bool(d.get("indoor", false))
	covered = bool(d.get("covered", false))
	tint = str(d.get("tint", ""))
	motes = str(d.get("motes", ""))
	lights_path = str(d.get("lights", ""))
	smoke = d.get("smoke", [])
	var rows: Array = d.get("blocked", [])
	if width <= 0 or height <= 0 or rows.size() != height or terrain.size() != height:
		errors.append("Map %s: size doesn't match its rows." % id)
		return
	blocked.resize(width * height)
	for y in height:
		var row := str(rows[y])
		if row.length() != width or str(terrain[y]).length() != width:
			errors.append("Map %s: row %d has the wrong length." % [id, y])
			return
		for x in width:
			blocked[y * width + x] = 1 if row[x] == "#" else 0
	for b in buildings:
		for dc in b["doors"]:
			_door_index[Vector2i(int(dc[0]), int(dc[1]))] = b
	# Shut doors and blocked openings outside towns (a closed hut, a rockslide): walking up into one says its
	# "doors" text from the dialogue files, or "It's locked." Each is {"id", "cells": [[x, y], ...]}; the cells
	# must already be blocked in the walk grid.
	for l in d.get("locked_doors", []):
		for c in l["cells"]:
			var cell := Vector2i(int(c[0]), int(c[1]))
			_door_index[cell] = l
			if blocked[cell.y * width + cell.x] == 0:
				errors.append("Map %s: locked door %s at %s must be a blocked cell." % [id, l["id"], cell])
	for s in signs:
		for c in s["cells"]:
			_sign_index[Vector2i(int(c[0]), int(c[1]))] = str(s["id"])
	for w in warps:
		_warp_index[Vector2i(int(w["x"]), int(w["y"]))] = w
	for c in d.get("counters", []):
		_counters[Vector2i(int(c[0]), int(c[1]))] = true
	for rail: Dictionary in d.get("horizontal_rails", []):
		var row := int(rail["row"])
		for x in range(int(rail["from"]), int(rail["to"]) + 1):
			_horizontal_rails[Vector2i(x, row)] = true
	for sl: Dictionary in d.get("slides", []):
		var sdir := str(sl.get("dir", ""))
		if not DIRS.has(sdir):
			errors.append("Map %s: slide with unknown direction '%s'." % [id, sdir])
			continue
		for c in sl.get("cells", []):
			var v := Vector2i(int(c[0]), int(c[1]))
			if not in_bounds(v) or blocked[v.y * width + v.x] == 1:
				errors.append("Map %s: slide cell %s must be a walkable cell." % [id, str(v)])
				continue
			slides[v] = sdir
			slides_off_if[v] = str(sl.get("off_if", ""))
	# "ledges": [{"dir": "down", "row": 11, "from": 16, "to": 18}, ...] or {"dir": ..., "cells": [[x, y], ...]}
	for l in d.get("ledges", []):
		var dir := str(l.get("dir", ""))
		if not DIRS.has(dir):
			errors.append("Map %s: ledge with unknown direction '%s'." % [id, dir])
			continue
		var cells: Array = l.get("cells", [])
		if l.has("row"):
			for x in range(int(l["from"]), int(l["to"]) + 1):
				cells.append([x, int(l["row"])])
		for c in cells:
			var v := Vector2i(int(c[0]), int(c[1]))
			if not is_blocked(v):
				errors.append("Map %s: ledge %s must be a blocked cell (it is only crossed by hopping)." % [id, str(v)])
				continue
			_ledges[v] = dir


func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < width and c.y < height


## Static obstacles only (buildings, trees, water, fences, props). People and Blots are checked by the screen.
func is_blocked(c: Vector2i) -> bool:
	return not in_bounds(c) or blocked[c.y * width + c.x] == 1


## A horizontal railing blocks vertical steps in both directions while leaving both cells usable.
func rail_blocks_step(from: Vector2i, to: Vector2i) -> bool:
	return from.x == to.x and absi(from.y - to.y) == 1 and _horizontal_rails.has(Vector2i(from.x, mini(from.y, to.y)))


## Blocks or frees one cell while the map is on screen (a field-power wall). The map file is unchanged.
func set_blocked(c: Vector2i, on: bool) -> void:
	if in_bounds(c):
		blocked[c.y * width + c.x] = 1 if on else 0


func terrain_at(c: Vector2i) -> String:
	if not in_bounds(c):
		return ""
	return str(terrain[c.y])[c.x]


func is_tall_grass(c: Vector2i) -> bool:
	return terrain_at(c) == ","


func is_water(c: Vector2i) -> bool:
	return terrain_at(c) == "~"


func door_at(c: Vector2i) -> Dictionary:
	return _door_index.get(c, {})


func sign_at(c: Vector2i) -> String:
	return _sign_index.get(c, "")


func warp_at(c: Vector2i) -> Dictionary:
	return _warp_index.get(c, {})


func is_counter(c: Vector2i) -> bool:
	return _counters.has(c)


## The direction a ledge at c can be hopped in, or "" (FireRed ledges are one-way: from any other side they are a wall).
func ledge_dir(c: Vector2i) -> String:
	return str(_ledges.get(c, ""))


func spawn(name: String) -> Array:
	return spawns.get(name, [0, 0, "down"])


## Shortest walk from `from` to `to` (4 directions) avoiding static obstacles and `extra` cells.
## `to` itself may be blocked (e.g. a person you want to stand next to is handled by the caller).
## Returns the cells after `from`, or [] if there is no way.
func find_path(from: Vector2i, to: Vector2i, extra: Dictionary = {}) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if from == to:
		return out
	var prev := {from: from}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		if c == to:
			break
		for dname in ["up", "down", "left", "right"]:
			var n: Vector2i = c + DIRS[dname]
			if prev.has(n) or is_blocked(n) or rail_blocks_step(c, n) or extra.has(n):
				continue
			prev[n] = c
			queue.append(n)
	if not prev.has(to):
		return out
	var cur := to
	while cur != from:
		out.push_front(cur)
		cur = prev[cur]
	return out


static func dir_name(v: Vector2i) -> String:
	for k in DIRS:
		if DIRS[k] == v:
			return k
	return "down"
