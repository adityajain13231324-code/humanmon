class_name FieldPowers
extends RefCounted
## Field powers: each awakened Stone lets the gauntlet change the map (LORE_AND_OVERHAUL_PLAN.txt 1.4).
## REVEAL: the Reality Stone (awake after the Ink Warden) melts "ink-fake" walls.
## STEP: the Space Stone (awake after the Rift Warden) blinks you across a short gap (see the end of this file).
##
## A map lists its fake walls in "reveal_walls": [{"id": "...", "x": 0, "y": 0}]. The cell is walkable
## in the map file; the overworld blocks it while the wall stands and draws WALL_TEXTURE on it.
## Melting one sets the story flag "revealed_<id>" for good.

const REVEAL_STONE := "reality"
const WALL_TEXTURE := "res://assets/overworld/field/reveal_wall.png"
const FLAG_PREFIX := "revealed_"
const INK := Color("2a2350")
const SHINE := Color("9a7cff")

## Said once, right after the Ink Warden wakes the Reality Stone.
const REVEAL_LEARNED := [
	"The Reality Stone pulses against your wrist. Walls with a faint violet shimmer suddenly look... wrong.",
	"Your gauntlet learned REVEAL! Face a shimmering wall and press {talk} to melt the ink away.",
]


static func can_reveal(story: Dictionary) -> bool:
	return Story.awake_stones(story).has(REVEAL_STONE)


static func flag(wall_id: String) -> String:
	return FLAG_PREFIX + wall_id


static func is_revealed(story: Dictionary, wall_id: String) -> bool:
	return Story.has(story, flag(wall_id))


## The walls still standing on a map: {Vector2i cell: wall id}.
static func standing(map: TownMap, story: Dictionary) -> Dictionary:
	var out := {}
	for w: Dictionary in map.reveal_walls:
		var id := str(w.get("id", ""))
		var c := Vector2i(int(w.get("x", -1)), int(w.get("y", -1)))
		if id != "" and map.in_bounds(c) and not is_revealed(story, id):
			out[c] = id
	return out


static func revealed_count(story: Dictionary) -> int:
	var n := 0
	for f in (story.get("flags", {}) as Dictionary):
		if str(f).begins_with(FLAG_PREFIX) and Story.has(story, str(f)):
			n += 1
	return n


## Ink flakes peeling off a melting wall and drifting up (purely visual; nothing when reduced motion is on).
static func melt_flakes(parent: Node2D, at: Vector2, quick: bool) -> void:
	if quick:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(at.x * 31 + at.y * 17)
	for i in 18:
		var flake := ColorRect.new()
		var s := rng.randi_range(2, 4)
		flake.size = Vector2(s, s)
		flake.color = SHINE if i % 3 == 0 else INK
		flake.position = at + Vector2(rng.randf_range(-14, 12), rng.randf_range(-40, -2))
		flake.z_index = 5
		parent.add_child(flake)
		var tw := flake.create_tween().set_parallel()
		var drift := Vector2(rng.randf_range(-18, 18), rng.randf_range(-46, -22))
		tw.tween_property(flake, "position", flake.position + drift, rng.randf_range(0.6, 1.0)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(flake, "modulate:a", 0.0, 0.5).set_delay(rng.randf_range(0.25, 0.5))
		tw.chain().tween_callback(flake.queue_free)


# ------------------------------------------------------------------ STEP (the Space Stone, Chapter 3)
## A map lists its gaps in "step_gaps": [{"id": "...", "cells": [[x, y], ...], "bridged_if": "flag"}]. The cells are
## walkable in the map file; the overworld blocks them (you can't walk on air) until "bridged_if" is set (someone
## laid planks over it). Facing a gap with the Space Stone awake, you can STEP: you blink to the first solid cell past
## it, at most MAX_STEP cells away. It works both ways and as often as you like.

const STEP_STONE := "space"
const MAX_STEP := 3
const STEP_MARK := "res://assets/overworld/field/step_mark.png"
const STEP_BLUE := Color("5aa0e0")

## Said once, right after the Rift Warden wakes the Space Stone.
const STEP_LEARNED := [
	"The Space Stone hums against your wrist. For a moment the gap in the floor of the stone ring looks... shorter.",
	"Your gauntlet learned STEP! Face a gap with blue sparks on its edge and press {talk} to blink across.",
	"The Rift opens for you too: on the TOWN MAP, pick a place you've been and choose RIFT TRAVEL to go straight there.",
]


static func can_step(story: Dictionary) -> bool:
	return Story.awake_stones(story).has(STEP_STONE)


## The gap cells that are still open air on a map: {Vector2i cell: gap id}.
static func open_gaps(map: TownMap, story: Dictionary) -> Dictionary:
	var out := {}
	for g: Dictionary in map.step_gaps:
		var bridged := str(g.get("bridged_if", ""))
		if bridged != "" and Story.has(story, bridged):
			continue
		for c: Array in g.get("cells", []):
			var cell := Vector2i(int(c[0]), int(c[1]))
			if map.in_bounds(cell):
				out[cell] = str(g.get("id", ""))
	return out


## Where a STEP from `from` facing `dir` lands: the first cell past the gap, or (-1, -1) if there's no safe landing.
static func landing(map: TownMap, gaps: Dictionary, from: Vector2i, dir: Vector2i) -> Vector2i:
	var c := from + dir
	if not gaps.has(c):
		return Vector2i(-1, -1)
	for _i in MAX_STEP:
		c += dir
		if gaps.has(c):
			continue
		if not map.in_bounds(c) or map.is_blocked(c):
			return Vector2i(-1, -1)
		return c
	return Vector2i(-1, -1)


## Said once, right after the Clock Warden wakes the Time Stone (Chapter 3). Its field power (STILL) comes later.
const TIME_WOKE := [
	"Somewhere above you, a gear the size of a cart wheel clunks forward one tooth. Then another. Then all of them.",
	"The Time Stone glows green against your wrist. For a heartbeat the dust in the air hangs perfectly still around you.",
]


# ------------------------------------------------------------------ SMASH (the Power Stone, Chapter 5)
## A map lists its cracked boulders and junk walls in "smash_rocks": [{"id": "...", "x": 0, "y": 0, "kind": "rock"}]
## ("rock" or "junk"). The cell is walkable in the map file; the overworld blocks it and draws the rock on it until
## it is smashed. Smashing sets "smashed_<id>" for good. SMASH works once the Iron Warden wakes the Power Stone.

const SMASH_STONE := "power"
const SMASH_PREFIX := "smashed_"
const SMASH_TEXTURES := {"rock": "res://assets/overworld/field/smash_rock.png", "junk": "res://assets/overworld/field/smash_junk.png",
	"books": "res://assets/overworld/field/smash_books.png", "blank": "res://assets/overworld/kit/chapter7/props/white_crystal.png"}
const SMASH_PURPLE := Color("a050e0")
const SMASH_LEARNED := [
	"The Power Stone throbs purple against your wrist. Your arm feels like it could move a mountain.",
	"Your gauntlet learned SMASH! Face a cracked rock or a junk wall and press {talk} to break it.",
]


static func can_smash(story: Dictionary) -> bool:
	return Story.awake_stones(story).has(SMASH_STONE)


static func smash_flag(id: String) -> String:
	return SMASH_PREFIX + id


## The rocks still standing on a map: {Vector2i cell: {"id", "kind"}}.
static func standing_rocks(map: TownMap, story: Dictionary) -> Dictionary:
	var out := {}
	for r: Dictionary in map.smash_rocks:
		var id := str(r.get("id", ""))
		var c := Vector2i(int(r.get("x", -1)), int(r.get("y", -1)))
		if id != "" and map.in_bounds(c) and not Story.has(story, smash_flag(id)):
			out[c] = {"id": id, "kind": str(r.get("kind", "rock"))}
	return out


## Rock chips flying out of a smashed boulder (purely visual; nothing when reduced motion is on).
static func smash_chips(parent: Node2D, at: Vector2, quick: bool, kind := "rock") -> void:
	if quick:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(at.x * 13 + at.y * 29)
	var cols := [Color("6e6a64"), Color("9a948a"), SMASH_PURPLE] if kind == "rock" else [Color("6a5a4a"), Color("b0763a"), Color("7a7a88")]
	for i in 16:
		var chip := ColorRect.new()
		var sz := rng.randi_range(3, 6)
		chip.size = Vector2(sz, sz)
		chip.color = cols[i % cols.size()]
		chip.position = at + Vector2(rng.randf_range(-8, 6), rng.randf_range(-26, -6))
		chip.z_index = 5
		parent.add_child(chip)
		var tw := chip.create_tween().set_parallel()
		var fly := Vector2(rng.randf_range(-34, 34), rng.randf_range(-30, 10))
		tw.tween_property(chip, "position", chip.position + fly, rng.randf_range(0.35, 0.6)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(chip, "modulate:a", 0.0, 0.4).set_delay(rng.randf_range(0.2, 0.4))
		tw.chain().tween_callback(chip.queue_free)


# ------------------------------------------------------------------ ECHO (the Mind Stone, Chapter 6)
## A map lists the old things that remember in "echo_spots": [{"id": "...", "cells": [[x, y], ...]}]. Their words are
## in the dialogue files' "echoes" section: {"<id>": {"look": [...], "lines": [...], "items": {...}, "set": [...]}}.
## Before ECHO, facing one says its "look" (or nothing, so a sign there still reads). With ECHO it plays "lines" and,
## the first time, gives "items" and sets "heard_<id>" plus anything in "set".

const ECHO_STONE := "mind"
const ECHO_PREFIX := "heard_"
const ECHO_GOLD := Color("f0c43a")
const ECHO_LEARNED := [
	"The Mind Stone glows gold against your wrist. Somewhere far off, very faintly, you hear the pages of a book turning.",
	"Your gauntlet learned ECHO! Face something old and press {talk} to hear what it remembers.",
]


static func can_echo(story: Dictionary) -> bool:
	return Story.awake_stones(story).has(ECHO_STONE)


static func echo_flag(id: String) -> String:
	return ECHO_PREFIX + id


## {Vector2i cell: echo id} for a map.
static func echo_cells(map: TownMap) -> Dictionary:
	var out := {}
	for e: Dictionary in map.echo_spots:
		for c: Array in e.get("cells", []):
			var cell := Vector2i(int(c[0]), int(c[1]))
			if map.in_bounds(cell):
				out[cell] = str(e.get("id", ""))
	return out


static func echoes_heard(story: Dictionary) -> int:
	var n := 0
	for f in (story.get("flags", {}) as Dictionary):
		if str(f).begins_with(ECHO_PREFIX) and Story.has(story, str(f)):
			n += 1
	return n
