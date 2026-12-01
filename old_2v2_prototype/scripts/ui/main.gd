extends Control
## Boot scene + screen router. Owns the loaded content and session settings.
## Screens: launch (built here), arena (scenes/arena), battle (scenes/battle).

const ARENA_SCENE := preload("res://scenes/arena/arena.tscn")
const BATTLE_SCENE := preload("res://scenes/battle/battle.tscn")

var content: ContentDB
var settings := {"reduced_motion": false}
## Remembered arena choices so "Back to Arena" keeps the setup.
var arena_choice := {
	"party": ["iron_man", "captain_america", "thor", "spider_man", "edward_elric", "flash"],
	"encounter": "blot_pair",
	"powers": ["mend", "haste"],
}
var current: Control
var _help: Control
var _last_focus: Control
var _help_rich: RichTextLabel


func _ready() -> void:
	theme = UIKit.make_theme()
	var bg := ColorRect.new()
	bg.color = UIKit.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	content = ContentDB.load_default()
	if not content.is_valid():
		show_errors(content.errors)
		return
	show_launch()


func _set_screen(c: Control) -> void:
	if current != null and is_instance_valid(current):
		current.queue_free()
	current = c
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(c)


func show_errors(errors: Array) -> void:
	var root := Control.new()
	var p := PanelContainer.new()
	p.position = Vector2(8, 8)
	p.size = Vector2(304, 164)
	root.add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	v.add_child(UIKit.label("CONTENT ERRORS - the game will not guess missing data:", 8, UIKit.BAD))
	var r := UIKit.rich(7)
	r.custom_minimum_size = Vector2(296, 130)
	r.scroll_active = true
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	r.text = "\n".join(errors.map(func(e): return "- " + str(e)))
	v.add_child(r)
	var q := UIKit.button("Quit")
	q.pressed.connect(func(): get_tree().quit())
	v.add_child(q)
	_set_screen(root)
	q.grab_focus()
	for e in errors:
		push_error(str(e))


func show_launch() -> void:
	var root := Control.new()
	var title := UIKit.label("HUMANMON", 24, UIKit.INK)
	title.position = Vector2(0, 18)
	title.size = Vector2(320, 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(title)
	var sub := UIKit.label("Combat foundation  -  placeholder prototype", 8, UIKit.INK)
	sub.position = Vector2(0, 50)
	sub.size = Vector2(320, 12)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(sub)
	var v := VBoxContainer.new()
	v.position = Vector2(110, 72)
	v.size = Vector2(100, 80)
	v.add_theme_constant_override("separation", 3)
	root.add_child(v)
	var b_arena := UIKit.button("Test Arena")
	b_arena.pressed.connect(show_arena)
	var b_help := UIKit.button("Controls & Help")
	b_help.pressed.connect(func(): _last_focus = b_help; show_help())
	var b_motion := UIKit.button(_motion_text())
	b_motion.pressed.connect(func():
		settings["reduced_motion"] = not bool(settings["reduced_motion"])
		b_motion.text = _motion_text())
	var b_quit := UIKit.button("Quit")
	b_quit.pressed.connect(func(): get_tree().quit())
	for b in [b_arena, b_help, b_motion, b_quit]:
		(b as Button).custom_minimum_size = Vector2(100, 14)
		(b as Button).alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(b)
	var foot := UIKit.label("Arrows/WASD move  -  Enter/Z select  -  Esc/X back  -  Tab Stone chart", 6, UIKit.INK)
	foot.position = Vector2(0, 166)
	foot.size = Vector2(320, 10)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(foot)
	_set_screen(root)
	b_arena.grab_focus()


func _motion_text() -> String:
	return "Reduced motion: %s" % ("ON" if bool(settings["reduced_motion"]) else "OFF")


func show_help() -> void:
	if _help != null and is_instance_valid(_help):
		_help.queue_free()
	_help = PanelContainer.new()
	_help.position = Vector2(6, 6)
	_help.size = Vector2(308, 168)
	var v := VBoxContainer.new()
	_help.add_child(v)
	v.add_child(UIKit.label("CONTROLS & HOW A ROUND WORKS", 8))
	var r := UIKit.rich(7)
	r.custom_minimum_size = Vector2(300, 136)
	r.scroll_active = true
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	r.text = HELP_TEXT
	_help_rich = r
	v.add_child(r)
	var close := UIKit.button("Close (Esc)")
	close.pressed.connect(close_help)
	v.add_child(close)
	add_child(_help)
	close.grab_focus()


func close_help() -> void:
	if _help != null and is_instance_valid(_help):
		_help.queue_free()
	_help = null
	if _last_focus != null and is_instance_valid(_last_focus):
		_last_focus.grab_focus()


func _input(event: InputEvent) -> void:
	if _help != null and is_instance_valid(_help) and UIKit.scroll_rich(_help_rich, event):
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _help != null and is_instance_valid(_help) and event.is_action_pressed("ui_cancel"):
		close_help()
		get_viewport().set_input_as_handled()


func show_arena() -> void:
	var a: Control = ARENA_SCENE.instantiate()
	a.set("main", self)
	_set_screen(a)


func start_battle(party: Array, encounter_id: String, powers: Array) -> void:
	arena_choice["party"] = party.duplicate()
	arena_choice["encounter"] = encounter_id
	arena_choice["powers"] = powers.duplicate()
	var b: Control = BATTLE_SCENE.instantiate()
	b.set("main", self)
	b.set("party_ids", party.duplicate())
	b.set("encounter_id", encounter_id)
	b.set("powers", powers.duplicate())
	_set_screen(b)


const HELP_TEXT := """[b]Controls[/b]
Arrows / WASD: move between buttons.  Enter / Z: select.  Esc / X: back or cancel.
Tab: Stone matchup chart.  L: battle log (with optional debug details).  Mouse works too.
Click your Humanmon's box to change its planned action. Up/Down scroll this help and the battle log.

[b]Each round[/b]
1. Everyone (active and reserve) gains +1 Energy (max 5). Battles start at 1, so you plan round 1 with 2.
2. Enemy intents appear: move, Stone, target SLOT (L/R) and a forecast. Numbers marked * are forecasts if nothing changes.
3. Pick one action per active Humanmon, plus an optional Gauntlet Power. When both actions are chosen, the game runs the real rules on a copy and shows the exact planned outcome and turn order.
4. Confirm. Order: Gauntlet Power, switches, Guard, then Hasted ally, Quick moves, normal moves (faster first; Slowed act last in their group; ties: you, then left slot).
5. End of round: Burn, effects expire, free replacements.

[b]Actions[/b]  Moves cost Energy. Strike: Neutral 15 damage, free, +1 Energy. Guard: half damage this round, +1 Energy, not two rounds in a row. Switch: uses that Humanmon's action; the newcomer cannot act this round and takes any hit aimed at that slot.

[b]Stones[/b]  Soul > Time > Mind > Space > Power > Reality > Soul. Each Stone deals x1.5 to the next two and x0.75 to the previous two; x1.0 to itself and its opposite. Matching your own Stone adds x1.2 (Attunement).

[b]Gauntlet Charge[/b] (0-3): +1 for a STRONG hit (once per round), +1 when an ally is knocked out. Full Gauntlet (six different Stones in six stones) starts battles at 1. Mend (2): heal 30% + remove one debuff. Haste (1): an ally acts first.

[b]Statuses[/b]  EMP deal x1.25, WKN deal x0.75, FOR take x0.75, EXP take x1.25, SHD absorbs damage, TAU pulls single-target moves, SLW acts last, BRN loses 8% HP at round end, STG loses next action (a boss's is delayed). The number after a status is how many rounds it still lasts, counting this one (SHD shows the amount left).
"""
