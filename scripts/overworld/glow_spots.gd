class_name GlowSpots
extends Node2D
## GLOW spots (Chapter 4): things only the Soul Stone's light wakes. A map lists them in "glow_spots":
##   [{"id": "mh_spirit_lantern", "cells": [[x, y]], "flag": "mh_spirit_lit", "x": px, "y": py,
##     "texture": "res://...cold.png", "lit_texture": "res://...lit.png", "opens": [[x, y], ...],
##     "cold": ["What you see before GLOW."], "ask": "Use GLOW?", "lit": ["What happens."], "done": ["Afterwards."],
##     "give": {"item": count}}]
## The cells are blocked in the map file (a lantern, a carving). Facing one before GLOW: its "cold" lines. With GLOW,
## a YES lights it for good (its flag): the lit picture shows, "opens" cells come free (a spirit path over ink) and
## "give" items go in the bag. The overworld asks; this node keeps the pictures and the cells.

var map: TownMap
var story: Dictionary
var spots: Dictionary = {}     # id -> {data, sprite}
var _index: Dictionary = {}    # Vector2i -> id


func build(m: TownMap, st: Dictionary) -> void:
	map = m
	story = st
	y_sort_enabled = true
	for d: Dictionary in m.glow_spots:
		var id := str(d.get("id", ""))
		if id == "":
			continue
		for c: Array in d.get("cells", []):
			var cell := Vector2i(int(c[0]), int(c[1]))
			_index[cell] = id
			map.set_blocked(cell, true)
		# sorted with the walkers by the foot of its lowest cell, so trees and people stand in front or behind properly
		var foot := 0
		for c: Array in d.get("cells", []):
			foot = maxi(foot, (int(c[1]) + 1) * 32)
		var sp := Sprite2D.new()
		sp.centered = false
		sp.position = Vector2(float(d.get("x", 0)), float(foot))
		sp.offset = Vector2(0, float(d.get("y", 0)) - foot)
		if bool(d.get("front", false)):
			sp.z_index = 1   # over the map's above layer (treetops), under the fog
		add_child(sp)
		spots[id] = {"data": d, "sprite": sp}
		_show(id)


func at(cell: Vector2i) -> String:
	return str(_index.get(cell, ""))


func is_lit(id: String) -> bool:
	var d: Dictionary = spots.get(id, {}).get("data", {})
	return Story.has(story, str(d.get("flag", "glow_" + id)))


func data(id: String) -> Dictionary:
	return spots.get(id, {}).get("data", {})


## Lights a spot (sets its flag, opens its cells, gives its items). Returns the lines to say.
func light(id: String) -> Array:
	var d := data(id)
	if d.is_empty() or is_lit(id):
		return []
	Story.set_flag(story, str(d.get("flag", "glow_" + id)))
	var lines: Array = (d.get("lit", []) as Array).duplicate()
	var bag: Dictionary = story.get_or_add("bag", {})
	var gifts: Dictionary = d.get("give", {})
	for k in gifts:
		bag[str(k)] = mini(int(bag.get(str(k), 0)) + int(gifts[k]), 99)
	_show(id)
	return lines


func _show(id: String) -> void:
	var s: Dictionary = spots[id]
	var d: Dictionary = s["data"]
	var lit := is_lit(id)
	var path := str(d.get("lit_texture" if lit else "texture", ""))
	(s["sprite"] as Sprite2D).texture = load(path) as Texture2D if path != "" and ResourceLoader.exists(path) else null
	for c: Array in d.get("opens", []):
		map.set_blocked(Vector2i(int(c[0]), int(c[1])), not lit)
