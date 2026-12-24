class_name StillThings
extends Node2D
## STILL: the Time Stone's field power (Chapter 4). Awake after the Clock Warden.
##
## A map lists its moving things in "still_things":
##   [{"id": "mire_log", "cells": [[x, y], ...], "texture": "res://...png", "frames": 4, "fps": 6,
##     "x": px, "y": py, "freeze": 6, "look": "A log rolls in the fast water.", "hide_if": "flag", "show_if": "flag",
##     "pauses": ["res://...sails.png", "wheel_46_8"]}]
## "pauses" names other moving pictures that stop with it: a map overlay (by its texture) or a node in the world (by
## its name, such as a route_life detail). The overworld finds them through `find_pausable`.
## The cells are walkable in the map file. While the thing moves (a log spinning in a channel, a swinging lantern,
## a turning wheel) the overworld blocks them. Facing one with the Time Stone awake, you can use STILL: it stops dead
## for "freeze" seconds and its cells can be walked. It only starts again once nobody stands on it, so it can
## never trap you. Nothing is saved: a frozen thing is moving again the next time the map loads.

const TIME_STONE := "time"
const FREEZE := 6.0
const FLAG_LEARNED := "still_learned"
const GREEN := Color("7cf0a0")

## Said the first time you face a moving thing with the Time Stone awake.
const LEARNED := [
	"The Time Stone hums green against your wrist. The thing in front of you seems to move a little... slower.",
	"Your gauntlet learned STILL! Face something that moves and press {talk} to stop it for a few seconds.",
]

var map: TownMap
var occupied: Callable   # func(cell: Vector2i) -> bool: someone (you, your partner, a person) stands there
var find_pausable: Callable   # func(name: String) -> Array: the nodes a thing's "pauses" entry names
var quick := false        # reduced motion: frames change more slowly
var things: Dictionary = {}   # id -> {cells: Array[Vector2i], sprite: Sprite2D, frames, fps, t, left, frozen}
var _index: Dictionary = {}   # Vector2i -> id


static func can_still(story: Dictionary) -> bool:
	return Story.awake_stones(story).has(TIME_STONE)


func build(m: TownMap, story: Dictionary) -> void:
	map = m
	for d: Dictionary in m.still_things:
		var id := str(d.get("id", ""))
		var hide := str(d.get("hide_if", ""))
		var show := str(d.get("show_if", ""))
		if id == "" or (hide != "" and Story.has(story, hide)) or (show != "" and not Story.has(story, show)):
			continue
		var cells: Array[Vector2i] = []
		for c: Array in d.get("cells", []):
			var cell := Vector2i(int(c[0]), int(c[1]))
			if m.in_bounds(cell):
				cells.append(cell)
				_index[cell] = id
		var sprite := Sprite2D.new()
		sprite.centered = false
		var path := str(d.get("texture", ""))
		var tex: Texture2D = null
		if path != "" and ResourceLoader.exists(path):
			tex = load(path) as Texture2D
		var frames := maxi(1, int(d.get("frames", 1)))
		sprite.texture = tex
		sprite.hframes = frames
		sprite.position = Vector2(float(d.get("x", 0)), float(d.get("y", 0)))
		sprite.z_index = int(d.get("z", 0))   # a thing hanging over people (the Gear Hall's pendulum) draws on top
		add_child(sprite)
		things[id] = {"cells": cells, "sprite": sprite, "frames": frames, "fps": maxf(0.5, float(d.get("fps", 6))),
			"t": 0.0, "left": 0.0, "frozen": false, "freeze": maxf(1.0, float(d.get("freeze", FREEZE))),
			"look": str(d.get("look", "Something here never stops moving.")), "pauses": d.get("pauses", [])}
		for c in cells:
			map.set_blocked(c, true)


func at(cell: Vector2i) -> String:
	return str(_index.get(cell, ""))


func look(id: String) -> String:
	return str(things.get(id, {}).get("look", ""))


func is_frozen(id: String) -> bool:
	return bool(things.get(id, {}).get("frozen", false))


## Stop a thing: its cells come free for its freeze time. Returns false if there's no such thing.
func freeze(id: String) -> bool:
	if not things.has(id):
		return false
	var th: Dictionary = things[id]
	th["frozen"] = true
	th["left"] = float(th["freeze"])
	var sp: Sprite2D = th["sprite"]
	sp.modulate = Color(0.75, 1.15, 0.85)
	for c: Vector2i in th["cells"]:
		map.set_blocked(c, false)
	_pause(th, true)
	return true


func _pause(th: Dictionary, stop: bool) -> void:
	if not find_pausable.is_valid():
		return
	for n in th.get("pauses", []):
		for node in find_pausable.call(str(n)):
			if node is Node and is_instance_valid(node):
				(node as Node).process_mode = Node.PROCESS_MODE_DISABLED if stop else Node.PROCESS_MODE_INHERIT
				if node is CanvasItem:
					(node as CanvasItem).modulate = Color(0.75, 1.15, 0.85) if stop else Color.WHITE


## Seconds left before a frozen thing would start again (0 when moving).
func time_left(id: String) -> float:
	return float(things.get(id, {}).get("left", 0.0))


func _thaw(th: Dictionary) -> void:
	th["frozen"] = false
	th["left"] = 0.0
	(th["sprite"] as Sprite2D).modulate = Color.WHITE
	for c: Vector2i in th["cells"]:
		map.set_blocked(c, true)
	_pause(th, false)


func tick(delta: float) -> void:
	for id: String in things:
		var th: Dictionary = things[id]
		var sp: Sprite2D = th["sprite"]
		if th["frozen"]:
			th["left"] = maxf(0.0, float(th["left"]) - delta)
			# the last two seconds: a green flicker, so you know it's about to move again
			var l := float(th["left"])
			if l < 2.0 and not quick:
				sp.modulate = Color(0.75, 1.15, 0.85) if int(l * 8.0) % 2 == 0 else Color.WHITE
			if l <= 0.0 and not _anyone_on(th):
				_thaw(th)
			continue
		th["t"] = float(th["t"]) + delta * (0.35 if quick else 1.0)
		sp.frame = int(float(th["t"]) * float(th["fps"])) % int(th["frames"])


func _anyone_on(th: Dictionary) -> bool:
	if not occupied.is_valid():
		return false
	for c: Vector2i in th["cells"]:
		if occupied.call(c):
			return true
	return false


func _process(delta: float) -> void:
	tick(delta)
