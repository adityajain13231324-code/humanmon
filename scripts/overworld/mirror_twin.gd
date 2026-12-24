class_name MirrorTwin
extends Node
## The Mirror Hall (Chapter 4): your Reflection walks the far side of a wall of glass as a mirror would. Up is up, but
## left is right: it stands at x' = sum_x - x. A wall on its side holds it back while you walk on, which is how the
## two of you get out of step. Plates come in pairs (yours, its); standing on both at once sets the plate's flag
## (the map's overlays open the gate). Facing the glass: STILL holds it where it is for a few seconds, MATCH puts it
## back across from you. Stepping into a gateway (the map's "sync" cells) matches it too, so you can't get stuck.
## Built by OverworldScreen when the map has a "mirror" field (tools/make_mirror_hall.py).

const FREEZE := 6.0
const TINT := Color(0.62, 0.8, 1.35, 0.72)
const FROZEN_TINT := Color(0.6, 1.1, 0.75, 0.82)

var ow: Node
var story: Dictionary
var map: TownMap
var actor: Actor
var sum_x := 29
var glass: Array = []
var plates: Array = []
var sync: Dictionary = {}       # Vector2i -> true
var frozen := 0.0


func build(screen: Node, cfg: Dictionary, st: Dictionary, m: TownMap, player: Actor) -> void:
	ow = screen
	story = st
	map = m
	sum_x = int(cfg.get("sum_x", 29))
	glass.clear()
	for x in cfg.get("glass", []):
		glass.append(int(x))   # JSON numbers come in as floats
	plates = cfg.get("plates", [])
	for c in cfg.get("sync", []):
		sync[Vector2i(int(c[0]), int(c[1]))] = true
	var at := mirror_of(player.cell)
	if map.is_blocked(at):
		var s: Array = cfg.get("start", [at.x, at.y])
		at = Vector2i(int(s[0]), int(s[1]))
	actor = ow.call("_make_actor", "mirror_twin", "person", player.sprite.texture, at, player.facing) as Actor
	actor.face(mirror_dir(player.facing))
	actor.modulate = TINT


func mirror_of(c: Vector2i) -> Vector2i:
	return Vector2i(sum_x - c.x, c.y)


static func mirror_dir(d: String) -> String:
	return {"left": "right", "right": "left"}.get(d, d)


func is_glass(c: Vector2i) -> bool:
	return glass.has(c.x)


## You started a step: the Reflection takes the mirrored one if it can (a wall on its side holds it back).
func follow(dir: String, ticks: int) -> void:
	if actor == null or frozen > 0.0:
		return
	var md := mirror_dir(dir)
	var to: Vector2i = actor.cell + TownMap.DIRS[md]
	if actor.frame_walk or map.is_blocked(to) or is_glass(to) or to.x <= sum_x / 2:
		actor.face(md)
		return
	actor.step(md, ticks)


## You reached a tile. Matches the Reflection in gateways; returns the plate just solved ({} if none).
func arrived(you: Vector2i) -> Dictionary:
	if actor == null:
		return {}
	if sync.has(you) and frozen <= 0.0:
		match_you(you)
	for p: Dictionary in plates:
		var flag := str(p.get("flag", ""))
		if flag == "" or Story.has(story, flag):
			continue
		var a: Array = p.get("you", [0, 0])
		var b: Array = p.get("twin", [0, 0])
		if you == Vector2i(int(a[0]), int(a[1])) and actor.cell == Vector2i(int(b[0]), int(b[1])):
			Story.set_flag(story, flag)
			return p
	return {}


## Puts the Reflection back across from you (if that tile is free). Returns false if it can't stand there.
func match_you(you: Vector2i) -> bool:
	var at := mirror_of(you)
	if map.is_blocked(at):
		return false
	actor.place(at)
	return true


func freeze() -> void:
	frozen = FREEZE
	actor.modulate = FROZEN_TINT


func _process(delta: float) -> void:
	if frozen <= 0.0 or actor == null:
		return
	frozen -= delta
	if frozen <= 2.0:
		actor.modulate = FROZEN_TINT if int(frozen * 8.0) % 2 == 0 else TINT
	if frozen <= 0.0:
		frozen = 0.0
		actor.modulate = TINT
