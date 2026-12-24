extends SceneTree
## A bot plays HUMANMON from the very first screen to the end of Chapter 3, the way a player would:
## it walks every step on the real maps (no teleporting), finds doors and exits by itself, talks to people,
## fights every battle on the real battle screen, levels up on wild heroes when a boss is too strong,
## heals at Mom, Centers and Inns, and uses STEP across gaps when it has to.
##   "$G" --headless --path . -s res://tests/bot_playthrough.gd          (about 10-20 minutes)
##   BOT_FROM=chapter2.brake "$G" ...   start from the story saved when the bot last reached that Journal step
##                                       (each run keeps one in user://bot_checkpoints/, a quick way to retry a spot)
##
## The Journal (data/story/journal.json) decides what to do next, so the bot follows the same story the player
## sees. For each Journal step there is a short plan below (who to talk to, what to fight). How to get there is
## worked out live from the maps.
##
## Along the way it checks for the bugs players hit: a step that can't be finished (soft-lock), a door or exit
## that leads nowhere, a person you can't reach, a cutscene or dialogue that never ends, a battle that never
## ends, a crash. After every Journal step it also SAVES to a slot and LOADS it back, checks nothing was lost or
## doubled, and keeps playing from the loaded game.
## It passes when the Journal reaches the end of Chapter 3 with no failures.

const MAIN := preload("res://scenes/boot/main.tscn")
const MAP_PATH := "res://data/maps/%s.json"
const DIRS := ["up", "down", "left", "right"]
const MAX_STEP_TRIES := 6          # tries at one Journal step before calling it stuck
const BATTLE_FRAME_CAP := 60000
const SETTLE_FRAME_CAP := 9000
const CHECKPOINT_DIR := "user://bot_checkpoints/"

## The plan for each Journal step. Actions run in order until the Journal moves on.
##   ["talk", npc id, [maps to look on]]      walk up to them and press Z (answers YES to questions)
##   ["travel", map id]                       walk there
##   ["blot", map id]                         walk into an ink Blot
##   ["level", lead level, [grind maps]]     fight wild heroes until the team's lead is at least this level
##   ["heal"]                                 rest at the nearest Mom / Center / Inn / nurse
##   ["reveal", map id, cell]                 face the ink-fake wall and use REVEAL
##   ["step", map id, gap id]                 use STEP to cross that gap (needs the Space Stone)
const PLAN := {
	"wake": [["talk", "mom", ["hopewell_town", "house_1f"]]],
	"lab": [["talk", "hale", ["lab"]]],
	"first_win": [["blot", "hopewell_town"]],
	"goku": [["travel", "route1_fork"], ["walk_area", "route1_fork", 27]],
	"kogane": [["travel", "kogane_crossing"]],
	"spider": [["level", 9, ["route1", "route1_fork"]], ["heal"], ["talk", "kogane_spider_man", ["kogane_crossing"]]],
	"warden": [["level", 13, ["route1_fork", "route1"]], ["heal"], ["travel", "sable_ink_cave"], ["talk", "sable_ink_warden", ["sable_ink_cave"]]],
	"kratos": [["heal"], ["talk", "route1_kratos", ["route1"]]],
	"windline": [["level", 15, ["kogane_bamboo_grove", "route1_fork"]], ["heal"],
		["talk", "pagoda_guardian_1", ["pagoda_floor_1"]], ["talk", "pagoda_guardian_2", ["pagoda_floor_2"]],
		["talk", "pagoda_guardian_3", ["pagoda_floor_3"]], ["talk", "pagoda_guardian_4", ["pagoda_floor_4"]],
		["talk", "pagoda_guardian_5", ["pagoda_floor_5"]], ["talk", "pagoda_guardian_6", ["pagoda_roof"]]],
	"letter": [["talk", "windline_tetsu", ["windline_ridge"]]],
	"gear": [["level", 16, ["windline_ridge"]], ["heal"], ["talk", "cable_gear_blot", ["windline_cable_trail"]]],
	"brake": [["reveal", "windline_cable_trail", Vector2i(23, 7)], ["talk", "cable_pip", ["windline_cable_trail"]]],
	"cable": [["talk", "cable_winch", ["windline_cable_trail"]]],
	"ride": [["talk", "windline_tetsu", ["windline_ridge"]]],
	"pell": [["talk", "haven_pell", ["skystep_haven"]]],
	"rift": [["level", 20, ["skysteps", "windline_ridge"]], ["heal"], ["talk", "skysteps_rift_warden", ["skysteps"]]],
	"kenta": [["talk", "kogane_worker", ["kogane_crossing"]]],
	"bram": [["talk", "rail_bram", ["north_rail"]]],
	"span1": [["level", 21, ["north_rail"]], ["heal"], ["talk", "rail_plank_blot", ["north_rail"]]],
	"town": [["step", "north_rail", "hollow_gorge"], ["travel", "clockspire"]],   # the bridge and the cart are a side quest now
	"tamsin": [["talk", "cs_tamsin", ["clockspire_clockshop"]]],
	"dio": [["level", 22, ["north_rail"]], ["heal"], ["talk", "cs_dio", ["clockspire"]]],
	"warden@chapter3": [["level", 28, ["north_rail"]], ["heal"], ["travel", "stopped_tower_top"], ["talk", "tower_clock_warden", ["stopped_tower_top"]]],
	"jun_rematch": [["heal"], ["talk", "cs_jun", ["clockspire"]]],
}
## Ways between maps that aren't doors: talk to someone and say YES. [from map, person, to map, flag needed]
const RIDES := [["windline_ridge", "windline_tetsu", "skystep_haven", "ropeway_fixed"],
	["skystep_haven", "haven_attendant", "windline_ridge", ""]]
## Who heals, and where (talking to them heals the team).
const HEALERS := [["mom", "house_1f"], ["nurse", "center"], ["kogane_mio", "kogane_clinic"], ["kogane_bath_attendant", "kogane_bathhouse"],
	["haven_oona", "skystep_haven"], ["rail_mags", "north_rail"], ["cs_clementine", "clockspire"]]

var main: Control
var content: ContentDB
var file := "user://bot_playthrough_%d.json" % Time.get_ticks_usec()
var failures: Array[String] = []
var notes: Array[String] = []
var checks := 0
var maps: Dictionary = {}            # id -> TownMap (static, from the files)
var battles: Array = []              # {encounter, result, turns, map, step}
var log_lines: Array[String] = []
var step_id := ""
var started_ms := 0
var frames := 0
var stats := {"steps_walked": 0, "warps": 0, "talks": 0, "saves": 0, "loads": 0, "heals": 0, "steps_used": 0}
var _rng := RandomNumberGenerator.new()


func _initialize() -> void:
	run.call_deferred()


func fail(what: String) -> void:
	failures.append("[%s] %s" % [step_id, what])
	printerr("FAIL [%s] %s" % [step_id, what])


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fail(what)


func say(line: String) -> void:
	var t := "%6.1fs  %s" % [(Time.get_ticks_msec() - started_ms) / 1000.0, line]
	log_lines.append(t)
	print(t)


func story() -> Dictionary:
	return (main.get("progress") as Dictionary).get("story", {})


func flags() -> Dictionary:
	return story().get("flags", {})


func field() -> OverworldScreen:
	var c: Variant = main.get("current")
	if c == null or not is_instance_valid(c):
		return null
	return c as OverworldScreen


func static_map(id: String) -> TownMap:
	if not maps.has(id):
		maps[id] = TownMap.load_file(MAP_PATH % id)
	return maps[id]


func wait(n := 1) -> void:
	for i in n:
		frames += 1
		await process_frame


# ======================================================================= run

func run() -> void:
	AudioServer.set_bus_mute(0, true)
	_rng.seed = 2026
	started_ms = Time.get_ticks_msec()
	main = MAIN.instantiate()
	main.set("save_path", file)
	root.add_child(main)
	await wait(2)
	content = main.get("content")
	var settings: Dictionary = main.get("settings")
	settings["text_speed"] = "instant"
	settings["music"] = false
	settings["sound"] = false
	settings["reduced_motion"] = true
	settings["run_style"] = "toggle"
	settings["battle_speed"] = "4x"
	main.set("wild_spawns", true)
	Engine.time_scale = 4.0
	var from := OS.get_environment("BOT_FROM")
	if from != "" and FileAccess.file_exists(CHECKPOINT_DIR + from + ".json"):
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(CHECKPOINT_DIR + from + ".json"))
		(main.get("progress") as Dictionary)["story"] = Story.clean(saved, content)
		main.call("show_overworld")
		say("starting from the checkpoint saved at %s" % from)
		await settle()
	else:
		await play_intro()
	var stuck_at := ""
	var tries := 0
	var guard := 0
	while guard < 400:
		guard += 1
		var step := Journal.next_step(story())
		var ch := str(Journal.chapter(story()).get("id", ""))
		if step.is_empty():
			fail("the Journal has no current step")
			break
		# Chapter 3's last step ("next") now leads on into Chapter 4, so it is the bot's end even though it isn't an end step
		if bool(step.get("end", false)) or (ch == "chapter3" and str(step.get("id", "")) == "next"):
			step_id = str(step.get("id", ""))
			say("REACHED THE END STEP '%s' of %s: %s" % [step_id, ch, str(step.get("goal", ""))])
			break
		var sid := str(step["id"])
		step_id = "%s.%s" % [ch, sid]
		if step_id != stuck_at:
			if stuck_at != "":
				await checkpoint(stuck_at)
			keep_checkpoint(step_id)
			stuck_at = step_id
			tries = 0
			say("== %s: %s   (team %s)" % [step_id, str(step.get("goal", "")), team_text()])
		tries += 1
		if tries > MAX_STEP_TRIES:
			fail("stuck: the Journal step never finished after %d tries (soft-lock?)" % MAX_STEP_TRIES)
			break
		var plan: Array = PLAN.get(sid + "@" + ch, PLAN.get(sid, []))
		if plan.is_empty():
			fail("the bot has no plan for this step")
			break
		for action: Array in plan:
			if str(Journal.next_step(story()).get("id", "")) != sid:
				break
			await do_action(action)
			if not failures.is_empty() and failures.size() > 12:
				break
		if failures.size() > 12:
			break
	await finish()


func team_text() -> String:
	var out: Array[String] = []
	var s := story()
	for id in s.get("party", []):
		out.append("%s %d" % [id, Progression.level_of(s, str(id))])
	return ", ".join(out)


func lead_level() -> int:
	var best := 0
	for id in story().get("party", []):
		best = maxi(best, Progression.level_of(story(), str(id)))
	return best


func finish() -> void:
	Engine.time_scale = 1.0
	var mins := (Time.get_ticks_msec() - started_ms) / 60000.0
	print("")
	print("BOT PLAYTHROUGH SUMMARY")
	print("  time %.1f min, %d frames, final step %s, team: %s" % [mins, frames, step_id, team_text()])
	var won := battles.filter(func(b: Dictionary) -> bool: return b["result"] == "victory").size()
	var lost := battles.filter(func(b: Dictionary) -> bool: return b["result"] == "defeat").size()
	print("  battles %d (won %d, lost %d), tiles walked %d, doors/exits %d, talks %d, heals %d, STEPs %d, save+load %d" % [
		battles.size(), won, lost, stats["steps_walked"], stats["warps"], stats["talks"], stats["heals"], stats["steps_used"], stats["loads"]])
	var story_fights := battles.filter(func(b: Dictionary) -> bool: return b["encounter"] != "wild")
	var all_ults := 0
	for b: Dictionary in battles:
		all_ults += int(b["ults"])
	print("  ULTIMATEs used in all battles: %d" % all_ults)
	print("  moves swapped at the forget-a-move prompt: %d" % learned)
	for id in story().get("party", []):
		var known: Array = Progression.moveset_of(story(), main.get("content"), str(id))
		check(known.size() <= Progression.MOVE_SLOTS, "%s knows at most %d moves" % [id, Progression.MOVE_SLOTS])
		print("    %s: %s" % [id, ", ".join(known)])
	print("  story battles (encounter, result, turns, team lead level):")
	for b: Dictionary in story_fights:
		print("    %-28s %-8s %3d turns  lead Lv%d  %d ULTIMATEs  (%s)" % [b["encounter"], b["result"], b["turns"], b["lead"], b["ults"], b["step"]])
	for n in notes:
		print("  note: " + n)
	main.queue_free()
	await wait(2)
	for slot in ["", ".bak", ".story-slot-1.json", ".story-slot-1.json.bak", ".story-previous.json", ".story-previous.json.bak"]:
		var p: String = file + slot
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	var reached := step_id.ends_with("next") or step_id == "next"
	check(reached, "the bot reached the end of Chapter 3")
	print("BOT PLAYTHROUGH: %d checks, %d failures" % [checks, failures.size()])
	for f in failures:
		print("  " + f)
	quit(1 if not failures.is_empty() else 0)


# ======================================================================= intro

func play_intro() -> void:
	main.call("show_story_intro")
	for i in 20000:
		await wait()
		var cur_v: Variant = main.get("current")
		if cur_v == null or not is_instance_valid(cur_v):
			continue
		var cur: Node = cur_v
		if cur is OverworldScreen:
			say("intro finished: now on %s" % (cur as OverworldScreen).map.id)
			await settle()
			return
		var edit: Variant = cur.get("_name_edit")
		var panel: Variant = cur.get("_name_panel")
		if edit != null and is_instance_valid(edit) and panel != null and is_instance_valid(panel) and (panel as Control).visible:
			(edit as LineEdit).text = "Bot"
			cur.call("_on_name", "Bot")
			continue
		var d_v: Variant = cur.get("dialog")
		var d: Node = d_v if d_v != null and is_instance_valid(d_v) else null
		if d != null and bool(d.get("active")):
			if bool(d.get("_choosing")):
				d.emit_signal("_picked", 0)
			else:
				d.emit_signal("_next")
		elif i % 20 == 0:
			await key(KEY_Z)
	fail("the intro never reached the map; starting the story directly")
	main.call("begin_story", "Bot")
	await settle()


func key(code: int) -> void:
	for pressed in [true, false]:
		var k := InputEventKey.new()
		k.keycode = code
		k.physical_keycode = code
		k.pressed = pressed
		Input.parse_input_event(k)
		await wait()


# ======================================================================= settle: dialogue, menus, battles

func is_battle(c: Node) -> bool:
	return c != null and c.has_method("_do_advance") and c.has_method("_do_action")


func overlay_of(w: Control) -> Node:
	for ch in w.get_children():
		if (ch.has_signal("finished") or ch.has_signal("dismissed")) and ch.is_inside_tree() and not ch.is_queued_for_deletion():
			return ch
	return null


## Runs whatever is happening until the player can walk again. Questions are answered `answer` (0 = YES / first).
## Returns the field, or null if the game never settled.
func settle(answer := 0) -> OverworldScreen:
	var quiet := 0
	var esc := 0
	for i in SETTLE_FRAME_CAP:
		var cur_v: Variant = main.get("current")
		if cur_v == null or not is_instance_valid(cur_v):
			await wait()
			continue
		var cur: Node = cur_v
		if is_battle(cur):
			await play_battle(cur)
			quiet = 0
			continue
		var w := cur as OverworldScreen
		if w == null:
			await wait()
			continue
		w.session["run_mode"] = true
		var ov := overlay_of(w)
		if ov is RopewayRide:
			ov = null      # a ride is a cutscene, not a menu: let it play and answer its lines below
		if ov != null and not w.dialog.active:
			esc += 1
			if esc % 10 == 0:
				await key(KEY_ESCAPE)
			if esc > 400:
				fail("a menu or screen on %s would not close with Esc (%s)" % [w.map.id, ov.name])
				if ov.has_method("_close"):
					ov.call("_close", "") if ov is PauseMenu else ov.call("_close")
				esc = 0
			await wait()
			continue
		esc = 0
		if w.picker_open:
			await key(KEY_Z)          # Professor Hale's three cards: the first one
			continue
		if w.dialog != null and bool(w.dialog.get("_choosing")):
			var n: int = (w.dialog.get("_choice_texts") as Array).size()
			w.dialog.emit_signal("_picked", clampi(answer, 0, maxi(0, n - 1)))
			quiet = 0
		elif w.dialog != null and w.dialog.active:
			w.dialog.emit_signal("_next")
			quiet = 0
		elif not w.busy:
			quiet += 1
			if quiet >= 3 and not w.player.moving:
				return w
		await wait()
	var w2 := field()
	fail("the game never settled back to walking (stuck %s on %s)" % ["in a scene" if w2 != null and w2.busy else "on another screen",
		w2.map.id if w2 != null else str(main.get("current"))])
	return field()


## Plays a battle on the real battle screen: ULTIMATE when the meter is full, a potion when the hero out is low,
## otherwise the move that hurts most. Wild heroes are fought (not caught).
func play_battle(b: Control) -> void:
	Engine.time_scale = 10.0
	var result := ""
	var turns := 0
	var enc := ""
	var lead := lead_level()
	var map_id := str(story().get("map", ""))
	var ults := 0
	for i in BATTLE_FRAME_CAP:
		if not is_instance_valid(b) or main.get("current") != b:
			break
		var st: BattleState = b.get("state")
		if st != null:
			enc = st.encounter_id if st.wild == "" else "wild"
			if st.result != "":
				result = st.result
		var mode := str(b.get("mode"))
		var idle := not bool(b.get("_busy"))
		if mode == "main" and idle and st != null and st.result == "":
			turns += 1
			var act := choose_action(st, turns)
			if str(act.get("kind", "")) == "ultimate":
				ults += 1
			b.call("_do_action", act)
		elif mode == "replace" and idle and st != null:
			for o: Dictionary in BattleEngine.team_options(st):
				if bool(o.get("enabled", false)):
					b.call("_do_replace", int(o["index"]))
					break
		elif mode == "learn_pick":
			learn_pick(b)
		elif mode == "end":
			if Time.get_ticks_msec() >= int(b.get("_end_lock_until")):
				b.call("_leave", false)
		else:
			b.call("_do_advance")
		await wait()
	Engine.time_scale = 4.0
	if is_instance_valid(b) and main.get("current") == b:
		var st2: BattleState = b.get("state")
		fail("a battle (%s on %s) never ended: mode %s, busy %s, %d turns played, engine turn %d, phase %s, result '%s', double %s, my side %s, theirs %s" % [
			enc, map_id, str(b.get("mode")), str(b.get("_busy")), turns, st2.turn if st2 else -1, st2.phase if st2 else "?",
			st2.result if st2 else "?", str(st2.double) if st2 else "?", hp_list(st2, 0), hp_list(st2, 1)])
		return
	if turns > 120:
		fail("a battle (%s) took %d turns" % [enc, turns])
	battles.append({"encounter": enc, "result": result, "turns": turns, "map": map_id, "step": step_id, "lead": lead, "ults": ults})
	if enc != "wild":
		say("   battle %s: %s in %d turns (lead Lv%d)" % [enc, result, turns, lead])


## A hero that knows 4 moves wants a new one: forget the weakest FIGHT move if the new one hits harder, else keep the four.
var learned := 0
func learn_pick(b: Control) -> void:
	var content: ContentDB = main.get("content")
	var area: Control = b.get("_menu_area")
	var buttons: Array = area.get_children().filter(func(c: Node) -> bool: return c is Button and c.has_meta("move_id"))
	if buttons.is_empty():
		return
	var new_button: Button = buttons.back()
	var new_power := content.get_move(str(new_button.get_meta("move_id"))).power
	var weakest: Button = null
	for i in buttons.size() - 1:
		var bt: Button = buttons[i]
		var m := content.get_move(str(bt.get_meta("move_id")))
		if m.pp > 1 and (weakest == null or m.power < content.get_move(str(weakest.get_meta("move_id"))).power):
			weakest = bt
	var pick := new_button
	var new_id := str(new_button.get_meta("move_id"))
	var specials_known := buttons.slice(0, buttons.size() - 1).filter(func(bt: Button) -> bool: return content.get_move(str(bt.get_meta("move_id"))).pp == 1).size()
	if content.get_move(new_id).pp == 1 and specials_known >= 1:
		weakest = null   # one 1 PP SPECIAL MOVE is enough: keep three FIGHT moves with PP to spend
	if weakest != null and content.get_move(str(weakest.get_meta("move_id"))).power < new_power:
		pick = weakest
		learned += 1
	pick.pressed.emit()


func hp_list(st: BattleState, side: int) -> String:
	if st == null:
		return "?"
	var out: Array[String] = []
	for f: Fighter in st.teams[side]:
		out.append("%s %d/%d" % [f.def.id, f.hp, f.max_hp])
	return ", ".join(out)


func choose_action(st: BattleState, turns: int) -> Dictionary:
	var a := choose_action_1v1(st, turns)
	if st.double and str(a.get("kind", "")) in ["move", "special_move", "ultimate"] and not a.has("target"):
		# a double battle asks which foe: the one with the least HP left
		var best := -1
		var best_hp := 1 << 30
		for slot in DoubleBattle.live_slots(st, 1):
			var foe := DoubleBattle.in_slot(st, 1, int(slot))
			if foe != null and foe.hp < best_hp:
				best_hp = foe.hp
				best = int(slot)
		if best >= 0:
			a["target"] = best
	return a


func choose_action_1v1(st: BattleState, turns: int) -> Dictionary:
	var f := st.fighter(0)
	if turns > 140:
		return {"kind": "move", "move": MoveDef.WILD_SWING} if f.out_of_moves() else BattleEngine.auto_action(st)
	if f.hp * 10 < f.max_hp * 3 and not st.double:
		for iid in ["big_potion", "small_potion"]:
			var a := {"kind": "item", "item": iid, "target": f.index}
			if BattleEngine.check_action(st, a) == "":
				return a
	if not st.double and BattleEngine.check_action(st, {"kind": "ultimate"}) == "":
		return {"kind": "ultimate"}
	var auto := BattleEngine.auto_action(st)
	if BattleEngine.check_action(st, auto) != "":
		if f.out_of_moves():
			return {"kind": "move", "move": MoveDef.WILD_SWING}
		for mid in f.moves:
			if BattleEngine.check_action(st, {"kind": "move", "move": mid}) == "":
				return {"kind": "move", "move": mid}
		return {"kind": "guard", "style": "block"}
	return auto


# ======================================================================= actions

func do_action(a: Array) -> void:
	var w := await settle()
	if w == null:
		return
	match str(a[0]):
		"talk":
			await talk(str(a[1]), a[2])
		"travel":
			await travel(str(a[1]))
		"blot":
			await fight_blot(str(a[1]))
		"level":
			await grind(int(a[1]), a[2])
		"heal":
			await heal()
		"reveal":
			await reveal(str(a[1]), a[2])
		"step":
			await use_step(str(a[1]), str(a[2]))
		"walk_area":
			await walk_area(str(a[1]), int(a[2]))
		_:
			fail("unknown plan action %s" % str(a))


## Walks next to someone and talks. Tries each listed map until they're there.
func talk(npc_id: String, where: Array) -> void:
	var step_at_start := str(Journal.next_step(story()).get("id", ""))
	var w := field()
	var tries_maps: Array = where.duplicate()
	if w != null and w.npcs.has(npc_id):
		tries_maps.push_front(w.map.id)
	for map_id in tries_maps:
		if not await travel(str(map_id)):
			continue
		for attempt in 6:
			w = field()
			if w == null or w.map.id != str(map_id) or not w.npcs.has(npc_id):
				break
			var a: Actor = w.npcs[npc_id]
			var goals := stand_spots(w, a)
			if goals.is_empty():
				fail("nowhere to stand next to %s on %s" % [npc_id, map_id])
				return
			var r := await walk_to(goals.keys())
			if r == "interrupted":
				continue
			if r != "arrived":
				await wait(20)
				continue
			w = field()
			if w == null or not w.npcs.has(npc_id):
				continue
			var facing := str(goals.get(w.player.cell, ""))
			if facing == "":
				continue
			w.player.face(facing)
			await wait()
			stats["talks"] += 1
			await key(KEY_Z)
			await wait(2)
			await settle()
			return
	if str(Journal.next_step(story()).get("id", "")) != step_at_start:
		return    # a battle or scene on the way finished the step (they've gone, their job is done)
	# not a failure by itself: a wild hero or a scene can get in the way, and the step is tried again. A step that
	# never finishes is the failure (see run).
	notes.append("[%s] one try could not find or reach %s (looked on %s)" % [step_id, npc_id, str(where)])


## Cells to stand on to talk to `a`: next to them, or across a counter. -> {cell: facing}
func stand_spots(w: OverworldScreen, a: Actor) -> Dictionary:
	var out := {}
	for d: String in DIRS:
		var dv: Vector2i = TownMap.DIRS[d]
		for k in [1, 2, 3]:
			var c: Vector2i = a.cell + dv * k
			if not w.map.in_bounds(c) or w.map.is_blocked(c) or not w.map.warp_at(c).is_empty():
				continue
			var across := true
			for j in range(1, k):
				if not w.map.is_counter(a.cell + dv * j):
					across = false
			if not across:
				continue
			var who: Actor = w.call("_occupant", c)
			if who != null and who != w.player:
				continue
			out[c] = TownMap.dir_name(-dv)
			break
	return out


func fight_blot(map_id: String) -> void:
	if not await travel(map_id):
		return
	for attempt in 8:
		var w := field()
		if w == null or w.blots.is_empty():
			fail("no Blot to fight on %s" % map_id)
			return
		var best: Actor = null
		var best_d := 99999
		for b: Actor in w.blots.values():
			var d := absi(b.cell.x - w.player.cell.x) + absi(b.cell.y - w.player.cell.y)
			if d < best_d:
				best_d = d
				best = b
		var goals := {}
		for d: String in DIRS:
			var c: Vector2i = best.cell + TownMap.DIRS[d]
			if not w.map.is_blocked(c) and w.map.warp_at(c).is_empty():
				goals[c] = TownMap.dir_name(-TownMap.DIRS[d])
		var r := await walk_to(goals.keys())
		if r == "interrupted":
			return            # bumped into it (or something else happened): the Journal decides
		w = field()
		if r == "arrived" and w != null and w.blots.values().has(best):
			var dir: String = goals.get(w.player.cell, "")
			if dir != "" and w.player.cell + TownMap.DIRS[dir] == best.cell:
				await step_dir(dir)
				await settle()
				return
		await wait(10)


## Fights wild heroes in tall grass until the strongest hero in the team reaches `target`.
func grind(target: int, where: Array) -> void:
	if lead_level() >= target:
		return
	say("   leveling up: lead Lv%d, want Lv%d (grass on %s)" % [lead_level(), target, str(where)])
	var fights_before := battles.size()
	for map_id in where:
		if not await travel(str(map_id)):
			continue
		var losses := 0
		for round in 400:
			if lead_level() >= target:
				say("   leveled up to Lv%d after %d wild fights" % [lead_level(), battles.size() - fights_before])
				return
			var w := field()
			if w == null:
				return
			if w.map.id != str(map_id):       # lost a fight and woke up at home, or a scene moved us
				losses += 1
				if losses > 4:
					break
				await heal()
				if not await travel(str(map_id)):
					break
				continue
			if team_hp_fraction() < 0.35:
				await heal()
				if not await travel(str(map_id)):
					break
				continue
			var grass := grass_cells(w)
			if grass.is_empty():
				notes.append("%s has no tall grass to level up in" % map_id)
				break
			# walk to a random grass cell some distance away; wild heroes notice and challenge on the way
			var goal: Vector2i = grass[_rng.randi_range(0, grass.size() - 1)]
			await walk_to([goal], 400)
			await settle()
	notes.append("leveling stopped at Lv%d (wanted %d) before %s" % [lead_level(), target, step_id])


func grass_cells(w: OverworldScreen) -> Array:
	var out: Array = []
	var reach := reachable(w)
	for c: Vector2i in reach:
		if w.map.is_tall_grass(c):
			out.append(c)
	return out


func team_hp_fraction() -> float:
	var s := story()
	var hp: Dictionary = s.get("hp", {})
	var have := 0
	var most := 0
	for id in s.get("party", []):
		var full := Progression.hp_at(content.get_character(str(id)).hp, Progression.level_of(s, str(id)))
		most += full
		have += int(hp.get(id, full))
	return float(have) / maxf(1.0, float(most))


func heal() -> void:
	if team_hp_fraction() >= 0.999 and not story().has("pp_low"):
		return
	var w := field()
	if w == null:
		return
	var best: Array = []
	var best_len := 999
	for h: Array in HEALERS:
		var path := map_path(w.map.id, str(h[1]))
		if not path.is_empty() and path.size() < best_len:
			best_len = path.size()
			best = h
	if best.is_empty():
		fail("no healer can be reached from %s" % w.map.id)
		return
	var before := team_hp_fraction()
	await talk(str(best[0]), [best[1]])
	stats["heals"] += 1
	if team_hp_fraction() < 0.999:
		notes.append("talking to %s on %s did not heal the team fully (%.0f%% -> %.0f%%)" % [best[0], best[1], before * 100, team_hp_fraction() * 100])


func reveal(map_id: String, cell: Vector2i) -> void:
	if not await travel(map_id):
		return
	var w := field()
	var goals := {}
	for d: String in DIRS:
		var c: Vector2i = cell + TownMap.DIRS[d]
		if w.map.in_bounds(c) and not w.map.is_blocked(c):
			goals[c] = TownMap.dir_name(-TownMap.DIRS[d])
	if await go_to(goals.keys()) != "arrived":
		fail("could not reach the ink wall at %s on %s" % [cell, map_id])
		return
	w = field()
	w.player.face(goals[w.player.cell])
	await wait()
	await key(KEY_Z)
	await settle(0)
	w = field()
	var wall_id := ""
	for r: Dictionary in static_map(map_id).reveal_walls:
		if Vector2i(int(r["x"]), int(r["y"])) == cell:
			wall_id = str(r["id"])
	if wall_id != "" and not FieldPowers.is_revealed(story(), wall_id):
		var front: Vector2i = w.player.cell + TownMap.DIRS[w.player.facing]
		fail("REVEAL at %s on %s did nothing (player %s facing %s, front %s, can reveal %s, awake %s, partner there %s)" % [cell, map_id,
			w.player.cell, w.player.facing, front, FieldPowers.can_reveal(story()), str(Story.awake_stones(story())),
			w.partner != null and w.partner.is_at(front)])


## Uses STEP across a named gap: stand on its edge, face it, YES.
func use_step(map_id: String, gap_id: String) -> void:
	if not await travel(map_id):
		return
	var w := field()
	var gap_cells: Array = []
	for g: Dictionary in w.map.step_gaps:
		if str(g.get("id", "")) == gap_id:
			for c in g.get("cells", []):
				gap_cells.append(Vector2i(int(c[0]), int(c[1])))
	if gap_cells.is_empty():
		fail("gap %s is not on %s" % [gap_id, map_id])
		return
	var reach := reachable(w)
	var goals := {}
	for gc: Vector2i in gap_cells:
		for d: String in DIRS:
			var edge: Vector2i = gc - TownMap.DIRS[d]
			if reach.has(edge) and not gap_cells.has(edge):
				var land := FieldPowers.landing(w.map, w.get("_step_gaps"), edge, TownMap.DIRS[d])
				if land.x >= 0 and not reach.has(land):
					goals[edge] = d
	if goals.is_empty():
		fail("no edge of %s lets the bot STEP somewhere new on %s" % [gap_id, map_id])
		return
	if await go_to(goals.keys()) != "arrived":
		fail("could not reach the edge of %s" % gap_id)
		return
	w = field()
	var before := w.player.cell
	w.player.face(goals[w.player.cell])
	await wait()
	await key(KEY_Z)
	await settle(0)
	w = field()
	check(w != null and w.player.cell != before, "STEP across %s moved the player" % gap_id)
	stats["steps_used"] += 1


## Walks around the top part of a map (Goku waits at the fork for you to come close).
func walk_area(map_id: String, max_y: int) -> void:
	if not await travel(map_id):
		return
	for i in 6:
		var w := field()
		if w == null or w.map.id != map_id:
			return
		var spots: Array = reachable(w).keys().filter(func(c: Vector2i) -> bool: return c.y <= max_y)
		if spots.is_empty():
			fail("no walkable place on %s above row %d" % [map_id, max_y])
			return
		await walk_to([spots[_rng.randi_range(0, spots.size() - 1)]])
		await settle()
		if str(Journal.next_step(story()).get("id", "")) != step_id.get_slice(".", 1):
			return


# ======================================================================= getting around

## Every cell the player can reach on foot from where they stand (live map: people block, ledges one way).
func reachable(w: OverworldScreen, through_people := false) -> Dictionary:
	var seen := {w.player.cell: true}
	var todo: Array[Vector2i] = [w.player.cell]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d: String in DIRS:
			var n := next_cell(w, c, d, through_people)
			if n.x >= 0 and not seen.has(n):
				seen[n] = true
				if w.map.warp_at(n).is_empty():
					todo.append(n)
	return seen


## Where one press of `d` from `c` ends up (hopping ledges), or (-1, -1) if it is blocked.
func next_cell(w: OverworldScreen, c: Vector2i, d: String, through_people := false) -> Vector2i:
	var dv: Vector2i = TownMap.DIRS[d]
	var n := c + dv
	if not w.map.in_bounds(n) or w.map.rail_blocks_step(c, n):
		return Vector2i(-1, -1)
	if w.map.ledge_dir(n) == d:
		var land := n + dv
		if w.map.in_bounds(land) and not w.map.is_blocked(land):
			return land
		return Vector2i(-1, -1)
	if w.map.is_blocked(n):
		return Vector2i(-1, -1)
	if not through_people:
		var who: Actor = w.call("_occupant", n)
		if who != null and who != w.player:
			return Vector2i(-1, -1)
	return n


## Shortest path of directions from the player to any goal cell ([] if none, ["."] if already there).
func path_to(w: OverworldScreen, goals: Array, through_people := false) -> Array:
	var goal_set := {}
	for g in goals:
		goal_set[g] = true
	if goal_set.has(w.player.cell):
		return ["."]
	var prev := {w.player.cell: null}
	var q: Array[Vector2i] = [w.player.cell]
	var head := 0
	while head < q.size():
		var c: Vector2i = q[head]
		head += 1
		for d: String in DIRS:
			var n := next_cell(w, c, d, through_people)
			if n.x < 0 or prev.has(n):
				continue
			if not w.map.warp_at(n).is_empty() and not goal_set.has(n):
				continue      # don't walk over exits on the way
			prev[n] = [c, d]
			if goal_set.has(n):
				var out: Array = []
				var cur: Vector2i = n
				while prev[cur] != null:
					out.push_front(prev[cur][1])
					cur = prev[cur][0]
				return out
			q.append(n)
	return []


## Walks to one of the goal cells. Returns "arrived", "interrupted" (a battle, a scene or a new map happened),
## or "blocked" (no way there).
func walk_to(goals: Array, max_steps := 1500) -> String:
	var w := field()
	if w == null:
		return "interrupted"
	var start_map := w.map.id
	var stuck := 0
	for i in max_steps:
		w = field()
		if w == null or w.map.id != start_map or w.busy or w.dialog.active or overlay_of(w) != null:
			return "interrupted"
		var path := path_to(w, goals)
		if path.is_empty():
			path = path_to(w, goals, true)     # someone is in the way: head that way and wait for them
			if path.is_empty():
				return "blocked"
		if path[0] == ".":
			return "arrived"
		var before := w.player.cell
		var moved := await step_dir(str(path[0]))
		if moved == "moved":
			stuck = 0
		elif moved == "interrupted":
			return "interrupted"
		else:
			stuck += 1
			if stuck > 40:
				return "blocked"
			await wait(6)
	return "blocked"


## walk_to, but a battle or a scene on the way doesn't count as failing: settle and try again (up to 6 times).
func go_to(goals: Array) -> String:
	for i in 6:
		var r := await walk_to(goals)
		if r != "interrupted":
			return r
		await settle()
	return "interrupted"


## One tile in direction d, pressed the way the keyboard does (a tap: press, then let go). -> "moved", "blocked"
## or "interrupted".
func step_dir(d: String) -> String:
	var w := field()
	var before := w.player.cell
	var start_map := w.map.id
	w.call("_press_direction", "bot", d)
	await wait()
	if is_instance_valid(w):
		w.call("_release_direction", "bot")
	var out := "blocked"
	for i in 120:
		var cur := field()
		if cur != w or cur == null or cur.map.id != start_map:
			out = "interrupted"
			break
		if w.busy or w.dialog.active:
			out = "interrupted"
			break
		if w.player.cell != before and not w.player.moving:
			out = "moved"
			stats["steps_walked"] += 1
			break
		if i > 6 and not w.player.moving and w.player.cell == before:
			break
		await wait()
	return out


## Map-to-map route from the files: exits that are open with the flags you have now. -> [map ids] or [].
func map_path(from: String, to: String) -> Array:
	if from == to:
		return [from]
	var prev := {from: ""}
	var q: Array = [from]
	var head := 0
	while head < q.size():
		var m: String = q[head]
		head += 1
		var exits: Array = []
		for wp: Dictionary in static_map(m).warps:
			if warp_open(wp):
				exits.append(str(wp.get("to", "")))
		for r: Array in RIDES:
			if str(r[0]) == m and (str(r[3]) == "" or Story.has(story(), str(r[3]))):
				exits.append(str(r[2]))
		for nxt: String in exits:
			if nxt == "" or prev.has(nxt):
				continue
			prev[nxt] = m
			if nxt == to:
				var out: Array = [to]
				var cur := to
				while prev[cur] != "":
					cur = prev[cur]
					out.push_front(cur)
				return out
			q.append(nxt)
	return []


func warp_open(wp: Dictionary) -> bool:
	var need := str(wp.get("require_flag", ""))
	if need != "" and not Story.has(story(), need):
		return false
	if str(wp.get("to", "")) == Story.COMET_HOLLOW and not Story.has(story(), "has_starter"):
		return false
	return true


## Walks map to map until on `to`. Returns true when there.
func travel(to: String) -> bool:
	if not Story.MAPS.has(to):
		fail("%s is not a Story map" % to)
		return false
	var bad_edges := {}
	var last_map := ""
	for hop in 40:
		var w := await settle()
		if w == null:
			return false
		if w.map.id == to:
			return true
		if last_map != "" and w.map.id != last_map:
			stats["warps"] += 1
		last_map = w.map.id
		var path := map_path(w.map.id, to)
		if path.size() < 2:
			fail("no open route from %s to %s with the current story flags" % [w.map.id, to])
			return false
		var nxt: String = path[1]
		var ride := false
		for r: Array in RIDES:
			if str(r[0]) == w.map.id and str(r[2]) == nxt and (str(r[3]) == "" or Story.has(story(), str(r[3]))):
				var by_door := w.map.warps.any(func(wp: Dictionary) -> bool: return str(wp.get("to", "")) == nxt and warp_open(wp))
				if not by_door:
					await talk(str(r[1]), [w.map.id])
					ride = true
		if ride:
			continue
		# exits on this map that lead to the next map, as cells to walk to (+ the direction to press for doors)
		var goals := {}
		for wp: Dictionary in w.map.warps:
			if str(wp.get("to", "")) != nxt or not warp_open(wp) or bad_edges.has("%s>%s@%d,%d" % [w.map.id, nxt, int(wp["x"]), int(wp["y"])]):
				continue
			var cell := Vector2i(int(wp["x"]), int(wp["y"]))
			if str(wp.get("kind", "")) == "door":
				var d := str(wp.get("dir", "up"))
				goals[cell - TownMap.DIRS[d]] = {"press": d, "warp": wp}
			else:
				goals[cell] = {"press": "", "warp": wp}
		if goals.is_empty():
			fail("%s has no open exit to %s" % [w.map.id, nxt])
			return false
		var from_map := w.map.id
		var r := await walk_to(goals.keys())
		if r == "blocked":
			# try a STEP across a gap if the Space Stone is awake and that opens the way
			if FieldPowers.can_step(story()) and await step_toward(goals.keys()):
				continue
			for g in goals:
				var wp: Dictionary = goals[g]["warp"]
				bad_edges["%s>%s@%d,%d" % [from_map, nxt, int(wp["x"]), int(wp["y"])]] = true
			var still := false
			for wp2: Dictionary in w.map.warps:
				if str(wp2.get("to", "")) == nxt and not bad_edges.has("%s>%s@%d,%d" % [from_map, nxt, int(wp2["x"]), int(wp2["y"])]):
					still = true
			if not still:
				fail("on %s the way to %s can't be reached on foot (player at %s)" % [from_map, nxt, field().player.cell if field() else Vector2i(-1, -1)])
				return false
			continue
		if r == "interrupted":
			continue
		w = field()
		if w == null or w.map.id != from_map:
			continue
		var g: Dictionary = goals.get(w.player.cell, {})
		if str(g.get("press", "")) != "":
			await step_dir(str(g["press"]))
			await wait(4)
		w = await settle()
		if w != null and w.map.id == from_map:
			# a step exit: walking onto it should have moved us. Was it a locked gate or a scene?
			await wait(10)
			w = field()
			if w != null and w.map.id == from_map and w.player.cell == (goals.keys()[0] if goals.size() == 1 else w.player.cell):
				notes.append("an exit on %s at %s to %s did not move the player at once" % [from_map, w.player.cell, nxt])
	fail("gave up walking from %s to %s" % [field().map.id if field() else "?", to])
	return false


## When the exits can't be reached: is there a STEP gap whose far side reaches them? Does the STEP and returns true.
func step_toward(goals: Array) -> bool:
	var w := field()
	var gaps: Dictionary = w.get("_step_gaps")
	if gaps == null or gaps.is_empty():
		return false
	var reach := reachable(w)
	for gc: Vector2i in gaps:
		for d: String in DIRS:
			var edge: Vector2i = gc - TownMap.DIRS[d]
			if not reach.has(edge) or gaps.has(edge):
				continue
			var land := FieldPowers.landing(w.map, gaps, edge, TownMap.DIRS[d])
			if land.x < 0 or reach.has(land):
				continue
			if await go_to([edge]) != "arrived":   # a trainer who spots you on the way (the Tock Blots) doesn't end it
				continue
			w = field()
			if w == null or w.player.cell != edge:
				continue
			w.player.face(d)
			await wait()
			await key(KEY_Z)
			await settle(0)
			stats["steps_used"] += 1
			return field() != null and field().player.cell == land
	return false


# ======================================================================= save + load checkpoint

## Keeps the story as it is at the start of a Journal step, so a run can start there (BOT_FROM).
func keep_checkpoint(id: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CHECKPOINT_DIR))
	var w := field()
	var s := story().duplicate(true)
	if w != null:
		s["map"] = w.map.id
		s["pos"] = [w.player.cell.x, w.player.cell.y]
	var f := FileAccess.open(CHECKPOINT_DIR + id + ".json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(s, " "))


## After each Journal step: save to slot 1, load it back, compare, and keep playing from the loaded game.
func checkpoint(done_step: String) -> void:
	var w := await settle()
	if w == null or not main.call("is_story_in_field"):
		return
	var before: Dictionary = story().duplicate(true)
	before["pos"] = [w.player.cell.x, w.player.cell.y]
	before["facing"] = w.player.facing
	var err := str(main.call("write_story_slot", 1))
	check(err == "", "saving to slot 1 after %s works (%s)" % [done_step, err])
	if err != "":
		return
	stats["saves"] += 1
	var entry := StorySlots.inspect_slot(file, 1, content)
	check(entry["status"] == "ready", "slot 1 reads back after %s (%s)" % [done_step, entry["status"]])
	err = str(main.call("load_story_slot", 1))
	check(err == "", "loading slot 1 after %s works (%s)" % [done_step, err])
	stats["loads"] += 1
	w = await settle()
	var after := story()
	var lost := compare_story(before, after)
	check(lost.is_empty(), "save + load after %s kept everything: %s" % [done_step, ", ".join(lost)])
	check(w != null and w.map.id == str(before["map"]) and w.player.cell == Vector2i(int(before["pos"][0]), int(before["pos"][1])),
		"after loading the player stands where they saved (%s %s -> %s %s)" % [before["map"], str(before["pos"]),
		w.map.id if w else "?", str(w.player.cell) if w else "?"])
	# the autosave file too
	var auto := SaveGame.load_file(file, content, StorySlots.valid_profile_payload.bind(content))
	var auto_story: Dictionary = (auto["progress"] as Dictionary).get("story", {})
	var auto_lost := compare_story(after, auto_story, true)
	check(auto_lost.is_empty(), "the autosave after %s matches the game: %s" % [done_step, ", ".join(auto_lost)])


## What changed between two stories, ignoring the clock and play time. -> ["what", ...]
func compare_story(a: Dictionary, b: Dictionary, ignore_place := false) -> Array[String]:
	var out: Array[String] = []
	var skip := ["play_seconds", "clock", "day", "pagoda_pp"]
	if ignore_place:
		skip.append_array(["pos", "facing", "map"])
	var keys := {}
	for k in a:
		keys[k] = true
	for k in b:
		keys[k] = true
	for k in keys:
		if skip.has(k):
			continue
		var va: Variant = a.get(k)
		var vb: Variant = b.get(k)
		if va == null and not ignore_place:
			continue     # a default the loader fills in (an empty box layout, box names) is not a loss
		if k == "flags":
			var fa: Dictionary = va if va is Dictionary else {}
			var fb: Dictionary = vb if vb is Dictionary else {}
			for f in fa:
				if bool(fa[f]) and not bool(fb.get(f, false)):
					out.append("flag %s lost" % f)
			for f in fb:
				if bool(fb[f]) and not bool(fa.get(f, false)):
					out.append("flag %s appeared" % f)
			continue
		if not same(va, vb):
			out.append("%s: %s -> %s" % [k, str(va).left(120), str(vb).left(120)])
	return out


func same(a: Variant, b: Variant) -> bool:
	if (typeof(a) in [TYPE_INT, TYPE_FLOAT]) and (typeof(b) in [TYPE_INT, TYPE_FLOAT]):
		return is_equal_approx(float(a), float(b))
	if a is Array and b is Array:
		if (a as Array).size() != (b as Array).size():
			return false
		for i in (a as Array).size():
			if not same(a[i], b[i]):
				return false
		return true
	if a is Dictionary and b is Dictionary:
		if (a as Dictionary).size() != (b as Dictionary).size():
			return false
		for k in a:
			if not (b as Dictionary).has(k) or not same(a[k], b[k]):
				return false
		return true
	if a == null and b is Dictionary and (b as Dictionary).is_empty():
		return true
	if b == null and a is Dictionary and (a as Dictionary).is_empty():
		return true
	return a == b
