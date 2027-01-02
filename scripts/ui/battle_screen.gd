extends Control
## The battle screen at full 640x360, in the Gauntlet style: Astra's painted seaside behind, the enemy at
## the top right, your Humanmon at the bottom left, gold-trimmed info cards, and a bottom plate where the
## six commands are gems set into a gauntlet plate.
## At 2x and faster, routine attacks advance after their animation. Key messages wait for input.
## This screen never decides anything: it asks BattleEngine and replays the messages it gets back.
##
## How it's built: the menus are real (invisible) Buttons, so keyboard focus, mouse and the smoke test
## work as before. Everything you see is drawn by the HUD layer from those buttons' text and metadata.

var main: Node
var party_ids: Array = []
var encounter_id := ""
## {"specials": [...], "bag": {...}} - see BattleEngine.create_battle.
var options: Dictionary = {}
## Story Mode battle: one "Continue" button at the end, and yielding means running away.
var story := false

var content: ContentDB
var state: BattleState
## message | main | fight | guard | special | items | item_target | item_move | team | replace | end | confirm_quit
var mode := "message"
var log_lines: Array[String] = []

# What is drawn right now (lags behind `state` while messages play).
var _disp_hp: Dictionary = {}
var _disp_uid: Array = ["", ""]

var _xp_done := false
var _xp_show := -1.0              # while the XP bar animates after a win: its fill (0..1); -1 = read the save
var _stat_box: Dictionary = {}    # FireRed level-up box: {name, before, after, page 1 = gains / 2 = totals}
var _waiting := false
var _wait_frame := 0
var _auto_advance_left := -1.0
## Event types whose line advances by itself at 2x and faster (see _play).
const ROUTINE_EVENTS := ["move", "damage", "effect", "miss", "ko", "send_out", "stat", "victory"]
var _busy := false
## A friend battle (options["versus"], scripts/net/versus_link.gd): the friend picks for the other side over the room.
var _link: VersusLink
var _typing := false
## Local FX rate relative to the previous 1x (the new 2x). The setting labels
## describe relative speed against the new slower baseline, not engine time.
const COMBAT_SPEED_SCALE := {"1x": 0.5, "2x": 1.0, "3x": 1.5, "4x": 2.0}
var _knock_tween: Array = [null, null]
var _ult_hit_pending := false
# Double battles (scripts/battle/double_battle.gd): two sprites per side. _sprite[side] is the one being shown or
# acting right now; _slot_sp holds both, by place, and _slot_uid who stands in each place on screen.
var _slot_sp: Array = [[], []]
var _slot_uid: Array = [["", ""], ["", ""]]
var _dbl_slot := 0                 # which of your two heroes is choosing
var _dbl_actions: Array = [{}, {}]   # the next damage is an ultimate landing: a big shake, a longer freeze
var _combat_speed: float = COMBAT_SPEED_SCALE[SaveGame.DEFAULT_BATTLE_SPEED]
var _attack_side := -1
var _attack_started_usec := 0
var _attack_elapsed := 0.0
var _attack_contact_time := 0.0
var _attack_finish_time := 0.0
var _attack_impact := Callable()
var _advance_after_attack := false
signal advance
## A choice in the move-learning prompts (Pokemon's "forget a move"): the index of the button pressed, or -1.
signal _learn_answer(value: int)

# nodes
var _info: Array = []          # [player card dict, enemy card dict]
var _sprite: Array = []        # [player sprite dict, enemy sprite dict]
var _hud: Control              # draws cards, the bottom plate, the menus, overlays and effects
const ShinobiStudio := preload("res://scripts/ui/shinobi_move_catalog.gd")
const ShinobiLayers := preload("res://scripts/ui/shinobi_battle_layers.gd")
var _shinobi_fx: ShinobiLayers
var _msg: Label
var _menu_area: Control
var _side_info: RichTextLabel
var _overlay: Control
var _overlay_kind := ""
var _scan: Dictionary = {}
var _shown_stages: Dictionary = {}
var _shown_stone: Dictionary = {}   # uid -> the Stone a shifting boss shows right now (the Unwritten)
var _shown_ultimate: Dictionary = {}
var _assist: Dictionary = {}
var _log_rich: RichTextLabel
var _last_focus: Control
var _bar_tween: Array = [null, null]
var _fade_tween: Array = [null, null]   # knock-out fade per side (stopped when someone new comes out)
var _type_tween: Tween

# look
var _t := 0.0
var _intro := 0.0
var _intro_fx: BattleIntro     # Story opening: the trainer, the player's gauntlet, heroes coming out of their Stone
var _cursor := Rect2()                 # the gold highlight glides to the focused button
var _menu_born := -10.0                # when the current menu opened: its cards slide up into place
var _move_head: Dictionary = {}        # move menus: the info header chips {stone, power, heal, bonus, uses}
var _learn_card: Dictionary = {}       # Forget which move?: the focused move, shown big on the right {m, special, new}
const MOVE_MODES := ["fight", "transform_fight", "batmobile", "jutsu", "arts", "item_move"]
const HEAD_H := 18.0                   # move menus: the chip row above the description
var _team_prompt := ""
var _popups: Array = []                # floating damage numbers: {text, pos, t, col}
var _flash := 0.0
var _ult_bg: Texture2D        # an ULTIMATE swaps the scene for a burst in the move's Stone colour
var _ult_a := 0.0
var _shake := 0.0
var _bg: Texture2D
var _gem_tw: Tween
var _gem: CatchGem                     # the Infinity Stone while it's being thrown
var _sparks: Array = []                # {pos, vel, t, life, col, size}
## Staged attacks (see AttackStaging): travelling shots, cast rings, and the move being staged.
var _shots: Array = []                 # {from, to, t, dur, col, kind, big, hold, lob}
var _casts: Array = []                 # {at, t, dur, col}
var _stage_move := ""
var _stage_ultimate := false
var _stage_target_uid := ""
var _staged_contact := -1.0
var _stage_tween: Array = [null, null]
var _stage_fx: Dictionary = {}         # what the staged hit looks like where it lands
var _rings: Array = []                 # {at, t, dur, col, r0, r1, w, squash}
var _slashes: Array = []               # {a, b, t, dur, col}
var _mfx: Array = []                   # MoveChoreo effects: new moves' staging and Transform power-ups
var _wild_lines: Dictionary = {}
var _opponent_caught := false
var _opponent_fled := false
var _opponent_beaten := false   # the last enemy fell and the battle is won: its HP box goes away (_hide_beaten_card)
## Ticks (ms) until the end screen's buttons accept presses, so mashing through the XP lines can't skip "YOU WON!" / "CAUGHT!".
var _end_lock_until := 0
const END_LOCK_MS := 250

var _item_return_focus := ""
## ITEMS opens the bag, with the same pockets as the Esc menu's BAG: 0 SUPPLIES, 1 STONES, 2 KEY ITEMS.
const BAG_POCKETS := ["SUPPLIES", "STONES", "KEY ITEMS"]
const BAG_PANEL := Rect2(14, 10, 612, 248)
var _bag_pocket := -1          # -1: not chosen yet this battle (STONES first in a wild battle)
var _bag_open := false
var _item_refill_id := ""

const BG_PATH := "res://assets/battle/backgrounds/hopewell_background.png"
const STORM_BG := "ropeway_storm"   # Valgrim's lesson: the storm around the ropeway (the background rocks)
const STORM_POSES := "res://assets/battle/sheets/valgrim_poses.png"
const NEON_ARENA := "res://assets/battle/backgrounds/neon_arena_background.png"
# Face to face, like a fighting game: both health cards along the top, both fighters on one ground line.
const ENEMY_SIZE := 176.0
const PLAYER_SIZE := 176.0
const PLAYER_CARD := Rect2(10, 8, 214, 58)
const ENEMY_CARD := Rect2(416, 8, 214, 46)
## Where the fighters stand. Set in _ready: the Neon theme stands them higher to make room for its command ring.
var _ground_y := 278.0
var _enemy_home := Vector2(404, 0)
var _player_home := Vector2(60, 0)
## Which painted background to use: "<name>" -> assets/battle/backgrounds/<name>_background.png (main.gd picks it).
var background := ""
## Fight-menu look (OPTIONS -> Battle look): "classic" gold gauntlet, or "neon" (dark glass + a ring of commands).
var _neon := false
var _msg_neon := false
const WILD_PATH := "res://data/story/wild_humanmons.json"
## Infinity Stones in the order the menu shows them (the Stone wheel).
const STONE_ORDER := ["soul", "time", "mind", "space", "power", "reality"]
const PLATE := Rect2(8, 286, 624, 68)
const RIGHT := Rect2(378, 291, 248, 58)    # the gem plate / info area inside the bottom plate
const MSG_RECT := Rect2(24, 293, 340, 56)
# Neon theme
const RING_C := Vector2(320, 288)          # centre of the command ring
const RING_R := Vector2(98, 44)
const PROMPT_RECT := Rect2(229, 17, 182, 42)
const NEON_BG := Color(0.035, 0.04, 0.10, 0.84)
const NEON_TEXT := Color("e6ecff")
const NEON_DIM := Color("8a94b8")
const NEON_CYAN := Color("3ad8f0")
const NEON_PINK := Color("e04cf0")


## The Infinity Stone flying out of the gauntlet (drawn around its own position).
class CatchGem extends Control:
	var col := Color.WHITE
	var glow := 0.0
	var radius := 13.0
	var t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		var g := glow + 0.15 * sin(t * 8.0)
		for i in 4:
			draw_circle(Vector2.ZERO, radius * (1.6 + i * 0.7) * (0.7 + g), Color(col, 0.10 * (1.0 - i * 0.2) * (0.4 + g)))
		GauntletUI.gem(self, Vector2.ZERO, radius, col, 1.0, t)


class DrawLayer extends Control:
	var fn: Callable

	func _draw() -> void:
		fn.call(self)


func _ready() -> void:
	content = main.get("content")
	var bgp := "res://assets/battle/backgrounds/%s_background.png" % background
	if background != "" and ResourceLoader.exists(bgp):
		_bg = load(bgp)
	elif ResourceLoader.exists(BG_PATH):
		_bg = load(BG_PATH)
	var set_d: Variant = main.get("settings") if main != null else null
	var default_speed := SaveGame.DEFAULT_BATTLE_SPEED
	var speed_label := str(set_d.get("battle_speed", default_speed)) if set_d is Dictionary else default_speed
	_combat_speed = float(COMBAT_SPEED_SCALE.get(speed_label, COMBAT_SPEED_SCALE[default_speed]))
	_neon = typeof(set_d) == TYPE_DICTIONARY and str((set_d as Dictionary).get("battle_theme", "classic")) == "neon"
	_ground_y = 250.0 if _neon else 278.0   # Neon: low enough that heads clear the HP cards
	# the Neon Ring look always fights in the owner's Gemini neon arena
	if _neon and ResourceLoader.exists(NEON_ARENA):
		_bg = load(NEON_ARENA)
	_player_home = Vector2(52 if _neon else 60, _ground_y - PLAYER_SIZE + 2)
	_enemy_home = Vector2(412 if _neon else 404, _ground_y - ENEMY_SIZE + 2)
	_build()
	get_viewport().size_changed.connect(_fit_fighter_slots)
	if options.get("versus") is VersusLink:
		_link = options["versus"]
		state = _link.local
		_sync_display()
		_play_intro()
		await _play(_link.opening())
		_after_events()
		return
	var r := BattleEngine.create_battle(content, party_ids, encounter_id, options)
	if r["state"] == null:
		_msg.text = "Can't start this battle:\n" + "\n".join((r["errors"] as Array).map(func(e): return str(e)))
		var b := _button("Back to Town" if story else "Back to Arena", Vector2(RIGHT.position.x, RIGHT.position.y + 14), Vector2(RIGHT.size.x, 30), func(): _leave(true))
		_menu_area.add_child(b)
		b.grab_focus()
		return
	state = r["state"]
	if state.double:
		_setup_double()
	_sync_display()
	var opening: Array = r["events"]
	if _setup_intro():
		opening.push_front({"type": "trainer_intro", "text": "%s would like to battle!" % state.trainer_name})
	_play_intro()
	await _play(opening)
	_after_events()


# ================================================================== building

var _warden_charge := false
var _creator_mem := {}   # the hidden Creator boss: which of his lines this battle has used (CreatorVoice)
var _warden_ring: Texture2D
var _warden_glyph: Texture2D

func _build() -> void:
	if background == "sable_ink_cave":
		const RING := "res://assets/battle/route1/ink_warden_charge_rings.png"
		const GLYPH := "res://assets/battle/route1/ink_warden_charge_glyph.png"
		if ResourceLoader.exists(RING):
			_warden_ring = load(RING)
		if ResourceLoader.exists(GLYPH):
			_warden_glyph = load(GLYPH)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_sprite = [_make_sprite(_player_home, PLAYER_SIZE), _make_sprite(_enemy_home, ENEMY_SIZE)]
	for side in _sprite.size():
		var tex: FighterSprite = _sprite[side]["tex"]
		tex.authored_attack_changed.connect(_order_fighters.bind(side))
	_hud = DrawLayer.new()
	_hud.fn = _draw_hud
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud)
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shinobi_fx = ShinobiLayers.new()
	_shinobi_fx.bind_to(self, _sprite, _hud, _sfx)
	_info = [_make_info(PLAYER_CARD, true), _make_info(ENEMY_CARD, false)]
	_msg = _label("", 16, GauntletUI.TEXT)
	_msg.position = MSG_RECT.position
	_msg.size = MSG_RECT.size
	_msg.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.add_theme_constant_override("line_spacing", 3)
	_hud.add_child(_msg)
	_side_info = RichTextLabel.new()
	_side_info.bbcode_enabled = true
	_side_info.fit_content = false
	_side_info.scroll_active = false
	_side_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_side_info.add_theme_font_size_override("normal_font_size", 12)
	_side_info.add_theme_font_override("bold_font", GauntletUI.font())
	_side_info.add_theme_font_size_override("bold_font_size", 13)
	_side_info.add_theme_constant_override("line_separation", -1)
	_side_info.add_theme_color_override("default_color", NEON_TEXT if _neon else GauntletUI.TEXT)
	_side_info.position = RIGHT.position + Vector2(10, 3)
	_side_info.size = RIGHT.size - Vector2(20, 5)
	_side_info.visible = false
	_hud.add_child(_side_info)
	_menu_area = Control.new()
	_menu_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_menu_area)
	_menu_area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Only an intentional left-click on the battlefield advances dialogue.
	gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and _waiting:
			_do_advance())


func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _make_sprite(pos: Vector2, sz: float) -> Dictionary:
	var root := Control.new()
	root.position = pos
	root.size = Vector2(sz, sz)
	root.pivot_offset = Vector2(sz * 0.5, sz * 0.6)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var tex := FighterSprite.new()
	tex.size = Vector2(sz, sz)
	tex.visible = false
	root.add_child(tex)
	# a stand-in when there's no art yet: a big gem with initials
	var initials := _label("", 28, GauntletUI.TEXT)
	initials.size = Vector2(sz, sz * 0.6)
	initials.position = Vector2(0, sz * 0.25)
	initials.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	initials.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	root.add_child(initials)
	return {"root": root, "tex": tex, "initials": initials, "home": pos, "size": sz, "uid": "", "stone": "", "fallback": false}


## Only swap the two fighter siblings; the HUD and its damage/menus still draw above both.
## A hit on the defender must not hide the attacker's authored impact or recovery.
func _order_fighters(active: bool, side: int) -> void:
	_fit_fighter_slot(_sprite[side])
	var front := side if active else 1 - side
	if not active and not (_sprite[front]["tex"] as FighterSprite).is_authored_attack():
		front = 1
	var top: Control = _sprite[front]["root"]
	var bottom: Control = _sprite[1 - front]["root"]
	if top.get_index() < bottom.get_index():
		move_child(top, bottom.get_index())


func _fit_fighter_slots() -> void:
	for sp in _sprite:
		_fit_fighter_slot(sp)


func _fit_fighter_slot(sp: Dictionary) -> void:
	if not sp.has("size") or not is_inside_tree():
		return
	var tex: FighterSprite = sp["tex"]
	if tex.has_sheet():
		tex.fit_battle_slot(Vector2.ONE * float(sp["size"]), _canvas_scale())


func _canvas_scale() -> float:
	return maxf(1.0, get_viewport().get_stretch_transform().get_scale().x)


func _make_info(r: Rect2, player: bool) -> Dictionary:
	var node := Control.new()
	node.position = r.position
	node.size = r.size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(node)
	var nm := _label("", 14, NEON_TEXT if _neon else GauntletUI.TEXT)
	nm.position = Vector2(26, 2)
	nm.size = Vector2(r.size.x - 84, 18)
	nm.clip_text = true
	node.add_child(nm)
	var lv := _label("", 12, NEON_CYAN if _neon else GauntletUI.GOLD_HI)
	lv.position = Vector2(r.size.x - 58, 3)
	lv.size = Vector2(46, 18)
	lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	node.add_child(lv)
	var num := _label("", 11, NEON_TEXT if _neon else GauntletUI.TEXT)
	num.position = Vector2(r.size.x - 104, 33)
	num.size = Vector2(92, 16)
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	num.visible = player
	node.add_child(num)
	return {"node": node, "rect": r, "player": player, "name": nm, "level": lv, "num": num, "k": 1.0, "ghost": 1.0, "ghost_wait": 0.0, "stone": "", "status": ""}


## Status badges on the HP card (replacing the old " BRN" / " STN" after the name).
const STATUS_BADGE := {"burn": ["BRN", Color("ff8a3d")], "stun": ["STN", Color("ffd84a")], "sleep": ["SLP", Color("a0b9d4")]}
const BADGE_W := 30.0


## Shows (or hides) the status badge; the name gets narrower so a long name never runs under it.
func _set_status(side: int, status: String) -> void:
	var ui: Dictionary = _info[side]
	ui["status"] = status if STATUS_BADGE.has(status) else ""
	var w: float = (ui["rect"] as Rect2).size.x - 84.0
	var nm: Label = ui["name"]
	nm.size.x = w - (BADGE_W + 4.0 if ui["status"] != "" else 0.0)
	# Long names get a smaller font rather than being cut off (down to 10 px; past that they clip).
	var font := nm.get_theme_font("font")
	var px := 14
	while px > 10 and font != null and font.get_string_size(nm.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > nm.size.x:
		px -= 1
	nm.add_theme_font_size_override("font_size", px)


## Where the badge sits on a card: just left of the level.
func _badge_rect(side: int) -> Rect2:
	var r: Rect2 = _info[side]["rect"]
	return Rect2(r.size.x - 58.0 - BADGE_W + 8.0, 5.0, BADGE_W, 14.0)


# ================================================================== state -> display

func _sync_display() -> void:
	if state.double:
		_sync_double()
		return
	for side in 2:
		_disp_uid[side] = state.fighter(side).uid
		for f in state.teams[side]:
			_disp_hp[(f as Fighter).uid] = (f as Fighter).hp
	_draw_all()


# ================================================================== double battles

const DOUBLE_SIZE := 150.0


## Two places a side: the front hero a little forward and lower, the second one behind it.
func _setup_double() -> void:
	var front := [Vector2(_player_home.x + 62, _ground_y - DOUBLE_SIZE + 10), Vector2(_enemy_home.x - 30, _ground_y - DOUBLE_SIZE + 8)]
	var back := [Vector2(_player_home.x - 58, _ground_y - DOUBLE_SIZE - 18), Vector2(_enemy_home.x + 96, _ground_y - DOUBLE_SIZE - 20)]
	for side in 2:
		var sp: Dictionary = _sprite[side]
		_resize_sprite(sp, front[side], DOUBLE_SIZE)
		var second := _make_sprite(back[side], DOUBLE_SIZE)
		move_child(second["root"], 0)   # behind the front hero
		(second["tex"] as FighterSprite).authored_attack_changed.connect(_order_fighters.bind(side))
		_slot_sp[side] = [sp, second]


func _resize_sprite(sp: Dictionary, pos: Vector2, sz: float) -> void:
	var root: Control = sp["root"]
	root.position = pos
	root.size = Vector2(sz, sz)
	root.pivot_offset = Vector2(sz * 0.5, sz * 0.6)
	(sp["tex"] as FighterSprite).size = Vector2(sz, sz)
	(sp["initials"] as Label).size = Vector2(sz, sz * 0.6)
	(sp["initials"] as Label).position = Vector2(0, sz * 0.25)
	sp["home"] = pos
	sp["size"] = sz
	_fit_fighter_slot(sp)


## Shows who stands in each place, then looks at the first of your heroes still standing.
func _sync_double() -> void:
	for side in 2:
		for f in state.teams[side]:
			_disp_hp[(f as Fighter).uid] = (f as Fighter).hp
		for slot in 2:
			var f := DoubleBattle.in_slot(state, side, slot)
			if f == null:
				continue
			_slot_uid[side][slot] = f.uid
			_sprite[side] = _slot_sp[side][slot]
			_disp_uid[side] = f.uid
			_draw_side(side)
	for side in 2:
		var live := DoubleBattle.live_slots(state, side)
		_show_slot(side, int(live[0]) if not live.is_empty() else 0)


## Points the card and the acting sprite at the hero in place `slot`.
func _show_slot(side: int, slot: int) -> void:
	if (_slot_sp[side] as Array).size() < 2:
		return
	_sprite[side] = _slot_sp[side][slot]
	if str(_slot_uid[side][slot]) != "":
		_disp_uid[side] = str(_slot_uid[side][slot])
		_draw_side(side)


## Before an event about a hero: show that hero's sprite and card (a send-out also fills its place).
func _double_focus(e: Dictionary) -> void:
	if not e.has("side") or not e.has("uid"):
		return
	var side := int(e["side"])
	var uid := str(e["uid"])
	if e.has("slot") and str(e.get("type", "")) in ["send_out", "switch"]:
		var slot := int(e["slot"])
		_slot_uid[side][slot] = uid
		_sprite[side] = _slot_sp[side][slot]
		return
	var slot := (_slot_uid[side] as Array).find(uid)
	if slot >= 0:
		_show_slot(side, slot)


## Your heroes pick one after the other; an attack then asks which foe it hits.
func _double_choose(action: Dictionary) -> void:
	if str(action.get("kind", "")) == "rewind":
		await _do_rewind()   # winds the whole field back: no second hero to wait for
		return
	var err := DoubleBattle.check_action(state, _dbl_slot, action)
	if err != "":
		await _say(err)
		_show_main()
		return
	var kind := str(action.get("kind", ""))
	var foes := DoubleBattle.live_slots(state, 1)
	if kind in ["move", "special_move", "art", "ultimate"] and not action.has("target"):
		if foes.size() > 1:
			_show_targets(action)
			return
		action["target"] = int(foes[0]) if not foes.is_empty() else 0
	_dbl_actions[_dbl_slot] = action
	for slot in DoubleBattle.live_slots(state, 0):
		if slot > _dbl_slot:
			_dbl_slot = slot
			_double_ready_slot()
			_show_main()
			return
	_busy = true
	var ev := DoubleBattle.take_turn(state, _dbl_actions)
	await _play(ev)
	_after_events()


## The hero whose turn it is to choose: the card, the sprite and the menus point at them.
func _double_ready_slot() -> void:
	var me := DoubleBattle.in_slot(state, 0, _dbl_slot)
	if me != null:
		state.active[0] = me.index
	_show_slot(0, _dbl_slot)


func _double_new_turn() -> void:
	_dbl_actions = [{}, {}]
	var live := DoubleBattle.live_slots(state, 0)
	_dbl_slot = int(live[0]) if not live.is_empty() else 0
	_double_ready_slot()


func _show_targets(action: Dictionary) -> void:
	mode = "target"
	_clear_menu()
	_msg.visible_ratio = 1.0
	_msg.text = ""
	_side_info.visible = true
	_side_info.text = "[b]Which foe will %s hit?[/b]" % state.fighter(0).def.name
	var buttons: Array = []
	var i := 0
	for slot in DoubleBattle.live_slots(state, 1):
		var foe := DoubleBattle.in_slot(state, 1, slot)
		var a := action.duplicate()
		a["target"] = slot
		var b := _button(foe.def.name, _slot(i).position, _slot(i).size, _double_choose.bind(a), true, "card",
			Stones.color(foe.def.stone), "Lv%d" % foe.level)
		b.focus_entered.connect(_show_slot.bind(1, slot))
		_menu_area.add_child(b)
		buttons.append(b)
		i += 1
	_grid(buttons, 2)
	_add_menu_back(buttons, 2)
	_focus_first(buttons)


## Back from the second hero's menu: the first hero chooses again.
func _double_back() -> bool:
	var live := DoubleBattle.live_slots(state, 0)
	if live.is_empty() or _dbl_slot == int(live[0]):
		return false
	_dbl_slot = int(live[0])
	_dbl_actions = [{}, {}]
	_double_ready_slot()
	_show_main()
	return true


## The small card for the other hero out on each side (name, level and HP), under the big one.
func _draw_double_cards(ci: CanvasItem) -> void:
	for side in 2:
		var shown := str(_disp_uid[side])
		var other := ""
		for uid in _slot_uid[side]:
			if str(uid) != "" and str(uid) != shown:
				other = str(uid)
		var f := state.get_by_uid(other)
		if f == null or (_slot_uid[side] as Array).find(other) < 0 or DoubleBattle.slot_of(state, f) < 0:
			continue
		var card: Rect2 = PLAYER_CARD if side == 0 else ENEMY_CARD
		var r := Rect2(card.position.x + 10, card.end.y + 4, card.size.x - 20, 22)
		if _neon:
			_neon_box(ci, r, Color(Stones.color(f.def.stone), 0.7), 8, 0.2)
		else:
			GauntletUI.plate(ci, r)
		var hp := int(_disp_hp.get(f.uid, f.hp))
		GauntletUI.text(ci, r.position + Vector2(8, 15), f.def.name, 10, NEON_TEXT if _neon else GauntletUI.TEXT)
		GauntletUI.text(ci, r.position + Vector2(r.size.x - 34, 15), "Lv%d" % f.level, 9, NEON_DIM if _neon else GauntletUI.GOLD)
		var bar := Rect2(r.position + Vector2(96, 8), Vector2(r.size.x - 136, 5))
		var k := clampf(float(hp) / float(maxi(1, f.max_hp)), 0.0, 1.0)
		if _neon:
			_neon_bar(ci, bar, k, k)
		else:
			GauntletUI.bar(ci, bar, k, k)


func _draw_all() -> void:
	for side in 2:
		_draw_side(side)


func _draw_side(side: int) -> void:
	var f := state.get_by_uid(str(_disp_uid[side]))
	if f == null:
		return
	if _bar_tween[side] != null and (_bar_tween[side] as Tween).is_valid():
		(_bar_tween[side] as Tween).kill()
	var hp := int(_disp_hp.get(f.uid, f.hp))
	var ui: Dictionary = _info[side]
	(ui["name"] as Label).text = f.def.name
	_set_status(side, f.status)
	(ui["level"] as Label).text = "Lv%d" % f.level
	ui["stone"] = _stone_shown(f)
	_set_bar(side, hp, f.max_hp)
	ui["ghost"] = ui["k"]
	var sp: Dictionary = _sprite[side]
	if str(sp["uid"]) != _look_key(f):
		if str(sp["uid"]).get_slice("|", 0) != f.uid:
			_stop_fade(side)
		sp["uid"] = _look_key(f)
		_set_sprite_look(sp, f)
	(sp["root"] as Control).modulate = Color(1, 1, 1, 1) if hp > 0 else Color(1, 1, 1, 0)


func _set_bar(side: int, hp: int, maxhp: int) -> void:
	var ui: Dictionary = _info[side]
	var k := clampf(float(hp) / float(maxi(1, maxhp)), 0.0, 1.0)
	if k < float(ui["k"]):
		ui["ghost_wait"] = 0.35
		ui["ghost"] = maxf(float(ui["ghost"]), float(ui["k"]))
	else:
		ui["ghost"] = k
	ui["k"] = k
	(ui["num"] as Label).text = "%d / %d" % [hp, maxhp]


## Browser build: the file with other heroes' sheets and the later battle backgrounds has arrived
## (Main.world_pack_arrived). Fighters drawn as initials get their sheets, and the background is picked again.
func web_pack_arrived() -> void:
	if state == null:
		return
	var bgp := "res://assets/battle/backgrounds/%s_background.png" % background
	if background != "" and ResourceLoader.exists(bgp) and not _neon:
		_bg = load(bgp)
	var sprites: Array = (_slot_sp[0] + _slot_sp[1]) if state.double else _sprite
	for sp: Dictionary in sprites:
		if not bool(sp.get("fallback", false)):
			continue
		var f := state.get_by_uid(str(sp.get("uid", "")).get_slice("|", 0))
		if f != null:
			_set_sprite_look(sp, f)
	queue_redraw()


## The Stone shown for a fighter: a shifting boss (the Unwritten) shows the one its last played phase wrote.
func _stone_shown(f: Fighter) -> String:
	if f.def.shifts.is_empty():
		return f.def.stone
	return str(_shown_stone.get(f.uid, f.def.shifts[0]))


## Which picture a fighter should have right now (changes when it transforms).
func _look_key(f: Fighter) -> String:
	return "%s|%s" % [f.uid, "T" if f.transformed else "N"]


func _set_sprite_look(sp: Dictionary, f: Fighter) -> void:
	var tex: FighterSprite = sp["tex"]
	var ini: Label = sp["initials"]
	sp["stone"] = _stone_shown(f)
	var path := f.def.sheet
	if f.transformed and f.def.sheet_transform != "":
		path = f.def.sheet_transform
	if path != "" and ResourceLoader.exists(path):
		var sheet: Texture2D = load(path)
		var problem := FighterSprite.check_sheet(sheet)
		if problem == "":
			tex.still_idle = _reduced()
			tex.set_sheet(sheet)
			tex.flip_h = f.side == 1   # sheets face right; the enemy faces left
			tex.self_modulate = LanternReflection.TINT if f.glass else Color.WHITE
			_fit_fighter_slot(sp)
			tex.visible = true
			ini.visible = false
			sp["fallback"] = false
			return
		push_warning("%s: %s" % [path, problem])
	tex.set_sheet(null)
	tex.visible = false
	ini.visible = true
	sp["fallback"] = true
	var words := f.def.name.replace("The ", "").split(" ")
	var s := ""
	for w in words:
		if w != "":
			s += w.substr(0, 1)
	ini.text = s.substr(0, 2)


# ================================================================== messages + playback

func _play(events: Array) -> void:
	_busy = true
	_clear_menu()
	# Damage events whose hit is shown early, during the attack animation: index -> already shown?
	var early: Dictionary = {}
	var merged_through := -1
	for i in events.size():
		var e: Dictionary = events[i]
		var t := str(e["type"])
		if state.double:
			_double_focus(e)
		# At 2x and faster the routine lines (attacks, hits, knock-outs, send-outs, the win) go by on their own and
		# stay in the battle log; choices, catches, boss lines and new moves still wait (playtest review, Dec 21 2026).
		var automatic_move := t in ROUTINE_EVENTS and _combat_speed >= 1.0 and not (t == "send_out" and state.guardian)
		var transform_tween: Tween
		match t:
			"send_out", "switch":
				if t == "switch":
					_shown_stages.erase(str(e["out"]))
				var side := int(e["side"])
				if _intro_fx != null:
					await _intro_fx.before_send_out(side)
				_disp_uid[side] = str(e["uid"])
				_draw_side(side)
				var who := state.get_by_uid(str(e["uid"]))
				# your hero, and a trainer's hero, step out of a Stone's light; wild ones and Blots just appear
				if _intro_fx != null and (side == 0 or (_intro_fx.trainer_tex != null and who != null and who.def.kind == "humanmon")):
					_emerge(side)
				else:
					_pop_in(side)
				if side == 1 and who != null and who.def.kind != "humanmon":
					_sfx("blot_appear")
				else:
					_sfx("send_out")
			"teamup_partner":
				await _show_assist(state.get_by_uid(str(e["uid"])))
			"teamup_done":
				await _hide_assist()
			"move":
				if int(e["side"]) == 1 and StormGodFX.TIMING.has(str(e.get("move", "")).trim_prefix("valgrim_")) and str(e.get("move", "")).begins_with("valgrim_"):
					await _storm_super(str(e["move"]), events, i, early)
				elif BattleEngine.is_art(str(e.get("move", ""))) and state.content.art_recipes.has(str(e.get("move", ""))):
					await _art_super(str(e["move"]), int(e["side"]), events, i, early, str(e.get("uid", "")))
				else:
					var side := int(e["side"])
					if side == 1:
						_warden_charge = false
					var mid := str(e.get("move", ""))
					var stage_di := _damage_for_move(events, i)
					_stage_move = mid
					_stage_ultimate = bool(e.get("ultimate", false))
					_stage_target_uid = str(events[stage_di].get("uid", "")) if stage_di >= 0 else ""
					_staged_contact = -1.0
					_stage_fx = {}
					var attack_time := _play_move_animation(side, str(e.get("uid", "")), mid)
					if stage_di >= 0 and not _stage_fx.is_empty():
						(events[stage_di] as Dictionary)["_stage_fx"] = _stage_fx
						# a spread move's second hit lands with the same look
						for j in range(stage_di + 1, events.size()):
							var later: Dictionary = events[j]
							if str(later["type"]) == "move":
								break
							if str(later["type"]) == "damage" and bool(later.get("spread", false)):
								later["_stage_fx"] = _stage_fx
					var styled_attack: FighterSprite = _move_sprite(side)["tex"]
					var studio_contact := styled_attack.authored_studio_contact_seconds()
					if bool(e.get("ultimate", false)):
						_sfx("charge")
						_ultimate_backdrop(mid)
						_ult_hit_pending = true
						if not _reduced():
							_flash = 0.42
							_shake = maxf(_shake, 4.0)   # the ground rumbles as it charges
					elif studio_contact < 0.0:
						_sfx(str(MOVE_SFX.get(mid, "attack")))
					var impact := Callable()
					# Like FireRed: the target gets hit while "X used Y!" is on screen.
					var di := _damage_for_move(events, i)
					if di >= 0:
						(events[di] as Dictionary)["_move"] = mid
						(events[di] as Dictionary)["_authored_fx"] = styled_attack.is_authored_attack()
						(events[di] as Dictionary)["_studio_fx"] = studio_contact >= 0.0
						early[di] = false
						var result := ""
						if automatic_move:
							merged_through = di
							result = str(events[di]["text"])
							if di > i + 1 and events[di - 1]["type"] == "effect":
								result += "\n" + str(events[di - 1]["text"])
						impact = _apply_damage.bind(events[di], early, di, result)
					_pace_attack(side, attack_time, impact, studio_contact)
			"status":
				var side := int(e["side"])
				_set_status(side, str(e["status"]))
				if str(e["status"]) == "stun":
					_sfx("stun")
				elif str(e["status"]) == "sleep":
					_sfx("stun")
			"wake":
				_set_status(int(e["side"]), "")
			"ultimate_meter":
				_shown_ultimate[str(e["uid"])] = int(e["value"])
			"phase":
				if e.has("sfx"):
					_sfx(str(e["sfx"]))   # an armour plate cracking, a boss throwing your move back
				if e.has("shift"):   # the Unwritten rewrites itself in another Stone: the pill and the glow follow
					_shown_stone[str(e["uid"])] = str(e["shift"])
					(_info[int(e["side"])] as Dictionary)["stone"] = str(e["shift"])
					(_sprite[int(e["side"])] as Dictionary)["stone"] = str(e["shift"])
					queue_redraw()
				if not _reduced():
					var fighter_sprite: FighterSprite = _sprite[int(e["side"])]["tex"]
					var base := fighter_sprite.modulate
					fighter_sprite.modulate = base * Color("665477")
					var pulse := _battle_tween()
					pulse.tween_property(fighter_sprite, "modulate", base, 0.28)
			"stat":
				var stats: Dictionary = _shown_stages.get_or_add(str(e["uid"]), {})
				stats[str(e["stat"])] = int(e["stage"])
			"burn":
				e["_sound"] = "hit_weak"
				_apply_damage(e, {}, -1)
			"miss":
				_sfx("miss")
			"damage":
				if early.has(i):
					_apply_damage(e, early, i)   # does nothing if already shown
				else:
					_apply_damage(e, {}, -1)
			"guard":
				_sfx("guard")
				_guard_flash(int(e["side"]))
			"transform":
				_sfx("transform")
				transform_tween = _show_transform(e)
			"lesson":
				# Jun's shard flares; the gauntlet answers (the Transform lesson, BattleEngine._transform_lesson_intro)
				_sfx("charge")
				if not _reduced():
					_flash = maxf(_flash, 0.5)
					var gsp: Dictionary = _sprite[0]
					MoveChoreo.transform_gather(self, _sp_center(gsp), float(gsp["size"]), {"c1": "ffd36a", "c2": "ffffff"}, 0.8)
					_burst(_sp_center(_sprite[1]), Color("cfd6e6"), 14, 160.0)
			"heal":
				_sfx("heal")
				_show_heal(e)
			"restore":
				_sfx("heal")
			"cure":
				_sfx("heal")
				if str(e["uid"]) == str(_disp_uid[int(e["side"])]):
					_set_status(int(e["side"]), "")
			"dodged":
				_sfx("dodge")
				_hop(int(e["side"]))
			"counter":
				var by := int(e["by_side"])
				var counter_time := _generic_attack(by)
				_pace_attack(by, counter_time, _apply_damage.bind(e, {}, -1))
			"charge":
				if background == "sable_ink_cave" and int(e.get("side", -1)) == 1:
					_warden_charge = true
					_sfx("sable_charge_warning")
				else:
					_sfx("charge")
			"ko":
				_shown_stages.erase(str(e["uid"]))
				if int(e.get("side", -1)) == 1:
					_warden_charge = false
				await _ko_hit_stop(int(e["side"]))
				_sfx("faint")
				_faint(int(e["side"]))
				_hide_beaten_card(int(e["side"]))
			"catch_throw":
				_catch_throw(e)
			"catch_pull":
				_catch_pull(e)
			"catch_deflect":
				var rebound := _catch_deflect(e)
				if rebound != null:
					await rebound.finished
			"catch_shake":
				_catch_shake()
			"caught":
				_opponent_caught = true
				(_sprite[1]["root"] as Control).hide()
				(_info[1]["node"] as Control).hide()
				_popups.clear()
				_music_stop()
				_catch_done(e)
			"escaped":
				_catch_break(e)
			"wild_fled":
				_show_wild_departure()
			"rewind_time":
				await _rewind_time(e)
			"victory":
				_shown_stages.clear()
				_shown_ultimate.clear()
				_popups.clear()
				_music_stop()
				_sfx("victory")
			"defeat":
				_shown_stages.clear()
				_shown_ultimate.clear()
				_music_stop()
				_sfx("defeat")
		var txt := str(e.get("text", ""))
		if txt != "":
			log_lines.append(txt)
			if i > merged_through or t not in ["effect", "damage"]:
				await _say(txt, automatic_move)
		# the hidden Creator boss speaks (his recording if it's in; his words always show)
		var creator_cue := CreatorVoice.battle_cue(state, e, _creator_mem)
		if creator_cue != "":
			await _creator_line(creator_cue)
		# Valgrim's last word when your team falls in his lesson (his recording if it's in)
		if t == "defeat" and state.encounter_id == BattleEngine.STORM_LESSON:
			ValgrimVoice.play(main, "valgrim_win")
			var vq := "VALGRIM: \"%s\"" % ValgrimVoice.text("valgrim_win")
			log_lines.append(vq)
			await _say(vq)
		# Quick text advance must not leave a pending sprite swap that can
		# reset the next attack to idle or change its form mid-animation.
		if transform_tween != null and transform_tween.is_running():
			await transform_tween.finished
		# a wild Humanmon has something to say when it appears, breaks free or is caught
		var quote := ""
		if t == "send_out" and bool(e.get("wild", false)):
			quote = _wild_line(state.wild, "appear")
		elif t == "escaped" or t == "caught":
			quote = _wild_line(str(e.get("id", "")), "escape" if t == "escaped" else "caught")
		if quote != "":
			log_lines.append(quote)
			await _say(quote)
		if t == "caught":
			var joined := "%s joined your gauntlet!" % state.fighter(1).def.name
			log_lines.append(joined)
			await _say(joined)
	_busy = false


## One of the Creator's lines: his voice (when the recording is in) and his words in the message box.
func _creator_line(id: String) -> void:
	var words := CreatorVoice.text(id)
	if words == "":
		return
	CreatorVoice.play(main, id)
	var speaker := "CREATOR"
	if CreatorVoice.form(id) == "unmasked":
		for f: Fighter in state.teams[1]:
			if f.def.id == CreatorVoice.UNMASKED:
				speaker = f.def.name.to_upper()   # his void form has your name
	var line := "%s: \"%s\"" % [speaker, words]
	log_lines.append(line)
	await _say(line)


# ================================================================== catching (Infinity Stones)

func _wild_line(id: String, kind: String) -> String:
	if _wild_lines.is_empty() and FileAccess.file_exists(WILD_PATH):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(WILD_PATH))
		if typeof(d) == TYPE_DICTIONARY:
			_wild_lines = (d as Dictionary).get("lines", {})
	var arr: Array = (_wild_lines.get(id, {}) as Dictionary).get(kind, [])
	if arr.is_empty():
		return ""
	# their voice chirp (assets/sfx/dialogue/<id>.wav, e.g. Astra's spider_man.wav) when they speak
	if kind != "flee" and main != null and main.has_method("voice"):
		main.call("voice", id)
	return str(arr[randi() % arr.size()])


func _sprite_center(side: int) -> Vector2:
	var sp: Dictionary = _sprite[side]
	return (sp["home"] as Vector2) + Vector2(float(sp["size"]) * 0.5, float(sp["size"]) * 0.55)


func _burst(at: Vector2, col: Color, n: int, speed: float) -> void:
	if _reduced():
		return
	if _low_effects():
		n = maxi(3, int(n * 0.5))   # Low effects: half the sparks
	for i in n:
		var ang := TAU * float(i) / float(n) + randf_range(-0.2, 0.2)
		_sparks.append({"pos": at, "vel": Vector2.from_angle(ang) * speed * randf_range(0.6, 1.2), "t": 0.0,
			"life": randf_range(0.5, 0.9), "col": col.lerp(Color.WHITE, randf_range(0.0, 0.5)), "size": randf_range(3.0, 6.0)})


## The gauntlet flares and the Stone arcs across to the wild Humanmon.
## Jumps the running Stone animation to its end (the player may skip the text faster than it plays).
func _finish_gem_tw() -> void:
	if _gem_tw != null and _gem_tw.is_valid():
		_gem_tw.custom_step(10.0)
		_gem_tw.kill()
	_gem_tw = null


func _catch_throw(e: Dictionary) -> void:
	var col := Stones.color(str(e["stone"]))
	_finish_gem_tw()
	_sfx("charge")
	if _gem != null and is_instance_valid(_gem):
		_gem.queue_free()
	_gem = CatchGem.new()
	_gem.col = col
	add_child(_gem)
	move_child(_gem, _hud.get_index())
	var from := _sprite_center(0) + Vector2(30, -20)
	var to := _sprite_center(1) + Vector2(0, -10)
	_gem.position = from
	_burst(from, col, 10, 90.0)
	if _reduced():
		_gem.position = to
		return
	_gem.scale = Vector2(0.4, 0.4)
	var tw := _battle_tween().set_parallel(true)
	_gem_tw = tw
	tw.tween_method(func(k: float):
		if is_instance_valid(_gem):
			_gem.position = from.lerp(to, k) + Vector2(0, -90.0 * sin(k * PI))
			_gem.rotation = k * TAU * 1.5, 0.0, 1.0, 0.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(_gem, "scale", Vector2.ONE, 0.3)


## The sparring partner stays in place and deflects the Stone into the player's gauntlet.
func _catch_deflect(e: Dictionary) -> Tween:
	_finish_gem_tw()
	_sfx("route1_stone_deflect")
	if not is_instance_valid(_gem):
		return null
	if _reduced():
		_gem.queue_free()
		_gem = null
		return null
	var col := Stones.color(str(e["stone"]))
	var from := _gem.position
	var to := _sprite_center(0) + Vector2(30, -20)
	_burst(from, col.lightened(0.35), 6, 60.0)
	var fx := Sprite2D.new()
	fx.texture = preload("res://assets/route1/goku/vfx_stone_bounce_32x32_6f.png")
	fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fx.hframes = 6
	fx.position = from
	add_child(fx)
	move_child(fx, _hud.get_index())
	var tw := _battle_tween().set_parallel(true)
	_gem_tw = tw
	var gem := _gem
	tw.tween_method(func(k: float):
		gem.position = from.lerp(to, k) + Vector2(0, -48.0 * sin(k * PI))
		gem.rotation = -k * TAU * 1.25, 0.0, 1.0, 0.34)
	tw.tween_property(gem, "scale", Vector2(0.45, 0.45), 0.33)
	tw.tween_property(fx, "frame", 5, 0.25)
	tw.chain().tween_callback(func():
		gem.queue_free()
		fx.queue_free()
		_gem = null)
	return tw


## The Humanmon turns into light and is pulled inside; the Stone drops to the ground.
func _catch_pull(e: Dictionary) -> void:
	var col := Stones.color(str(e["stone"]))
	var root: Control = _sprite[1]["root"]
	_finish_gem_tw()
	_sfx("transform")
	if not _reduced():
		_flash = 0.45
	if _gem == null or not is_instance_valid(_gem):
		return
	_gem.rotation = 0.0
	_gem.position = _sprite_center(1) + Vector2(0, -10)
	if _reduced():
		root.modulate.a = 0.0
		_gem.position = Vector2(_sprite_center(1).x, _ground_y - 14)
		return
	var tw := _battle_tween()
	_gem_tw = tw
	tw.tween_property(_gem, "glow", 1.2, 0.15)
	tw.parallel().tween_property(root, "modulate", Color(col.r * 2.5, col.g * 2.5, col.b * 2.5, 1.0), 0.15)
	tw.tween_property(root, "scale", Vector2(0.05, 0.05), 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(root, "modulate:a", 0.0, 0.35)
	tw.tween_callback(func(): if _gem != null and is_instance_valid(_gem): _burst(_gem.position, col, 14, 70.0))
	tw.tween_property(_gem, "glow", 0.2, 0.2)
	tw.tween_property(_gem, "position:y", _ground_y - 14, 0.28).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): _sfx("bump"))


## One wobble on the ground (the light inside pushes against the Stone).
func _catch_shake() -> void:
	_finish_gem_tw()
	_sfx("bump")
	if _gem == null or not is_instance_valid(_gem) or _reduced():
		return
	var tw := _battle_tween()
	_gem_tw = tw
	tw.tween_property(_gem, "rotation", -0.45, 0.08)
	tw.parallel().tween_property(_gem, "glow", 0.9, 0.08)
	tw.tween_property(_gem, "rotation", 0.45, 0.14)
	tw.tween_property(_gem, "rotation", 0.0, 0.08)
	tw.parallel().tween_property(_gem, "glow", 0.2, 0.2)


## Caught: the Stone locks with a gold ring of stars, then flies back to your gauntlet.
func _catch_done(e: Dictionary) -> void:
	var col := Stones.color(str(e["stone"]))
	_finish_gem_tw()
	_sfx("catch_sting")
	if _gem == null or not is_instance_valid(_gem):
		return
	if _reduced():
		_gem.queue_free()
		return
	# the Stone clicks shut: a freeze, a ring of light, stars and a GOTCHA!
	_hit_stop(0.1)
	_burst(_gem.position, GauntletUI.GOLD_HI, 26, 170.0)
	_burst(_gem.position, col, 14, 90.0)
	_burst(_gem.position, Color.WHITE, 10, 220.0)
	_popups.append({"text": "GOTCHA!", "pos": _gem.position + Vector2(0, -30), "t": 0.0, "big": true})
	_shake = 5.0
	_flash = 0.45
	var g := _gem
	var tw := _battle_tween()
	tw.tween_property(g, "glow", 1.4, 0.2)
	tw.tween_interval(0.35)
	tw.tween_property(g, "position", _sprite_center(0) + Vector2(30, -20), 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(g, "scale", Vector2(0.3, 0.3), 0.45)
	tw.tween_callback(func():
		_burst(g.position, col, 8, 60.0)
		g.queue_free())


## Broke free: the Stone cracks into light and the Humanmon pops back out.
func _catch_break(e: Dictionary) -> void:
	var col := Stones.color(str(e["stone"]))
	_finish_gem_tw()
	_sfx("blot_appear")
	if _gem != null and is_instance_valid(_gem):
		_burst(_gem.position, col, 22, 160.0)
		_gem.queue_free()
	_gem = null
	_shake = 5.0 if not _reduced() else 0.0
	var root: Control = _sprite[1]["root"]
	root.scale = Vector2.ONE
	root.modulate = Color(1, 1, 1, 1)
	_pop_in(1)
	_anim(1, "attack")


## Signature sounds for some moves (played on top of the attack whoosh). See main.SFX_PACK and Astra's sounds.
const MOVE_SFX := {"laser": "laser", "mega_beam": "laser", "web_shot": "web_shot", "web_storm": "web_shot",
	"widows_bite": "widows_bite", "sting_shot": "widows_bite", "shield_throw": "shield_throw", "shield_bash": "shield_throw",
	"lightning": "lightning", "thunderstorm": "lightning", "hammer_throw": "lightning", "batarang": "batarang",
	"katana_slash": "katana_slash", "pistol_volley": "pistol_volley", "speed_blur": "speed_blur", "super_speed": "speed_blur",
	"bolt_jab": "speed_blur"}


## Seconds after an attack starts until the hit lands (the attack sheet's release frame is frame 3 of 6 at 10 fps).
const HIT_DELAY := 0.3


## The damage event caused by the move event at `move_index`, or -1.
func _damage_for_move(events: Array, move_index: int) -> int:
	for j in range(move_index + 1, events.size()):
		var t := str(events[j]["type"])
		if t == "damage":
			return j
		if t in ["move", "charge", "switch", "send_out", "guard", "dodged", "miss", "stunned"]:
			return -1
	return -1


## Shows one damage event (HP bar drain + hurt animation + a floating number) exactly once.
func _apply_damage(e: Dictionary, early: Dictionary, idx: int, result := "") -> void:
	if not is_inside_tree():
		return
	if idx >= 0:
		if bool(early.get(idx, false)):
			return
		early[idx] = true
	var side := int(e["side"])
	var uid := str(e["uid"])
	if uid != str(_disp_uid[side]):
		return
	var from := int(_disp_hp.get(uid, 0))
	_disp_hp[uid] = int(e["hp_after"])
	var big := false
	match str(e.get("effect", "")) if not e.has("_sound") else "_sound":
		"_sound":
			_sfx(str(e["_sound"]))
		Stones.SUPER:
			_sfx("hit_super")
			big = true
		Stones.WEAK:
			_sfx("hit_weak")
		_:
			_sfx("hit")
	var crit := bool(e.get("crit", false))
	if crit:
		big = true
	# The authored hurt row itself starts with a white hit-flash.
	if not _reduced():
		_anim(side, "hurt")
	_hit(side, int(e["hp_after"]))
	if not result.is_empty():
		_side_info.text = result
		_side_info.visible = true
	if not _reduced():
		if not bool(e.get("_studio_fx", false)):
			_shake = 7.0 if big else 4.0
			# Do not wash out a clip's own colored impact effects.
			_flash = (0.24 if bool(e.get("_authored_fx", false)) else 0.55) if big else 0.0
		var sp: Dictionary = _sprite[side]
		var ult := _ult_hit_pending
		_ult_hit_pending = false
		if ult:
			_shake = 13.0
			_flash = maxf(_flash, 0.5)
			_burst(_sprite_center(side), Color.WHITE, 16, 190.0)
		if big or ult:
			_hit_stop(0.12 if ult else 0.06)   # a tiny freeze on the hit so it lands with weight
		if ult:
			_sfx("heavy_hit")   # a deep thump under an ultimate (a normal hit keeps its one impact sound)
		if not bool(e.get("_studio_fx", false)):
			_knockback(side, big or ult)
		if not bool(e.get("_studio_fx", false)) and not bool(e.get("_authored_fx", false)):
			# a spray of sparks where the hit lands: gold when it's super effective, grey when it barely works
			var col := Color("ffd54a") if str(e.get("effect", "")) == Stones.SUPER else (Color("9aa0b4") if str(e.get("effect", "")) == Stones.WEAK else Color("ffb070"))
			_burst(_sprite_center(side), col, 12 if big else 7, 150.0 if big else 100.0)
		if e.has("_stage_fx"):
			_impact_fx(side, e["_stage_fx"], big or ult)
		var p: Vector2 = (sp["home"] as Vector2) + Vector2(float(sp["size"]) * 0.5, float(sp["size"]) * 0.2)
		if int(e.get("hp_lost", 1)) > 0 or from != int(e["hp_after"]):
			_popups.append({"text": "-%d" % int(e.get("hp_lost", maxi(0, from - int(e["hp_after"])))), "pos": p, "t": 0.0, "big": big or ult,
				"weak": str(e.get("effect", "")) == Stones.WEAK})
		if crit:
			_flash = maxf(_flash, 0.5)   # a crit always flashes, even over a clip's own effects
	if crit:
		_crit_popup(side)


## A small "CRITICAL!" next to the damage number. With Reduced Motion it stays still.
func _crit_popup(side: int) -> void:
	var sp: Dictionary = _sprite[side]
	var p: Vector2 = (sp["home"] as Vector2) + Vector2(float(sp["size"]) * 0.5, float(sp["size"]) * 0.2 - 24.0)
	_popups.append({"text": "CRITICAL!", "pos": p, "t": 0.0, "big": false, "crit": true, "still": _reduced()})


func _sfx(sound_name: String) -> void:
	if main != null and main.has_method("sfx"):
		main.call("sfx", sound_name)


func _attack_rate() -> float:
	# Preserve the established held-attack presentation relative to other FX.
	# At new 1x the authored contact is 1.2 seconds; at new 4x it is 0.3.
	return _combat_speed * 0.5


func _battle_tween() -> Tween:
	return create_tween().set_speed_scale(_combat_speed)


func _move_sprite(side: int) -> Dictionary:
	return _assist if side == 0 and not _assist.is_empty() else _sprite[side]


func _show_assist(f: Fighter) -> void:
	var home := _player_home + Vector2(132, 32)
	_assist = _make_sprite(home, 144.0)
	_assist["uid"] = _look_key(f)
	_set_sprite_look(_assist, f)
	var node: Control = _assist["root"]
	move_child(node, _hud.get_index())
	if not _reduced():
		node.position = home - Vector2(170, 0)
		var slide := _battle_tween()
		slide.tween_property(node, "position", home, 0.23).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		await slide.finished


func _hide_assist() -> void:
	if _assist.is_empty():
		return
	var node: Control = _assist["root"]
	if not _reduced():
		var slide := _battle_tween()
		slide.tween_property(node, "position", node.position - Vector2(170, 0), 0.21)
		await slide.finished
	node.queue_free()
	_assist = {}


func _play_move_animation(side: int, uid: String, move_id: String) -> float:
	var sp := _move_sprite(side)
	var tex: FighterSprite = sp["tex"]
	var f := state.get_by_uid(uid if uid != "" else str(_disp_uid[side]))
	var transformed := str(sp["uid"]).ends_with("|T")
	if f != null and tex.visible and tex.has_sheet():
		var play_authored := not _reduced() or ShinobiStudio.has_move(f.def.id, move_id, transformed)
		tex.reach = _strip_reach(side, sp) if state != null and state.double and sp != _assist else 1.0
		if play_authored and tex.play_move(f.def.id, move_id, transformed, _attack_rate(), _combat_speed):
			return tex.attack_seconds()
	if sp == _assist and tex.visible and tex.has_sheet():
		tex.play("attack", _attack_rate())
		return tex.attack_seconds()
	return _generic_attack(side)


## In a single battle a wide move strip's effect lands on the foe as drawn. Doubles stand the heroes
## smaller and at other places, so the effect half is stretched (or squeezed) about the hero's front
## edge until the point that lands on the foe in a single battle lands on this target instead
## (the middle of both foes for a move that hits them both).
func _strip_reach(side: int, sp: Dictionary) -> float:
	var foe := 1 - side
	var target := _stage_target(side)
	if target.is_empty():
		return 1.0
	var aim := _sp_center(target).x
	if DoubleBattle.is_spread(_stage_move) and foe < _slot_sp.size():
		var xs: Array = []
		for slot in DoubleBattle.live_slots(state, foe):
			if int(slot) < (_slot_sp[foe] as Array).size():
				xs.append(_sp_center(_slot_sp[foe][int(slot)]).x)
		if xs.size() == 2:
			aim = (float(xs[0]) + float(xs[1])) * 0.5
	var sz := float(sp["size"])
	var home: Vector2 = sp["home"]
	var front := home.x + sz if side == 0 else home.x
	# single battle: the foe's centre sits this far into the effect half, as a share of it
	var single_front := _player_home.x + PLAYER_SIZE
	var single_share := (_enemy_home.x + ENEMY_SIZE * 0.5 - single_front) / (PLAYER_SIZE * 2.0)
	var want := absf(aim - front) / maxf(single_share, 0.1)
	return clampf(want / (sz * 2.0), 0.6, 2.4)


func _generic_attack(side: int) -> float:
	if not _reduced() and _stage_move != "":
		var staged := _staged_attack(side)
		if staged >= 0.0:
			return staged
	_lunge(side)
	_anim(side, "attack")
	if _has_sheet(side):
		var tex: FighterSprite = _sprite[side]["tex"]
		return tex.attack_seconds()
	return 0.0 if _reduced() else 0.22 / _attack_rate()


## A move with no authored clip gets staged instead of a small lunge (AttackStaging):
## melee dashes across, strikes and comes home; ranged winds up and fires a shot that
## travels to the target; cast gathers power and drops it on the target; an ultimate
## does a longer version of either. Sets _staged_contact so the hit lands on contact.
## Returns -1 when the move should keep the plain lunge.
func _staged_attack(side: int) -> float:
	var md := state.content.get_move(_stage_move) if state != null and state.content != null else null
	if md == null:
		return -1.0
	var kind := AttackStaging.style(_stage_move, md.power)
	var att: Dictionary = _sprite[side]
	var tgt := _stage_target(side)
	if tgt.is_empty() or att.is_empty():
		return -1.0
	var col := Stones.color(md.stone).lerp(Color.WHITE, 0.15)
	var recipe: Dictionary = state.content.stage_recipes.get(_stage_move, {})
	if md.power > 0 and MoveChoreo.has_chor(recipe):
		# a move with its own choreography (data/moves/hero_new_moves.json, scripts/ui/move_choreo.gd)
		var played := MoveChoreo.play(self, side, att, tgt, recipe, col)
		_stage_fx = played["fx"]
		_staged_contact = float(played["contact"])
		return float(played["total"])
	if kind == "none":
		return -1.0
	match kind:
		"melee":
			return _stage_melee(side, att, tgt, col)
		"ranged":
			return _stage_ranged(side, att, tgt, col, AttackStaging.shot(_stage_move))
		"cast":
			return _stage_cast(side, att, tgt, col)
	return -1.0


## Which sprite the move is aimed at (in doubles, the foe named by the damage event).
func _stage_target(side: int) -> Dictionary:
	var foe := 1 - side
	if foe < 0 or foe >= _sprite.size():
		return {}
	if state != null and state.double and _stage_target_uid != "" and foe < _slot_uid.size():
		var slot := (_slot_uid[foe] as Array).find(_stage_target_uid)
		if slot >= 0 and slot < (_slot_sp[foe] as Array).size():
			return _slot_sp[foe][slot]
	return _sprite[foe]


func _sp_center(sp: Dictionary) -> Vector2:
	return (sp["root"] as Control).position + Vector2(float(sp["size"]) * 0.5, float(sp["size"]) * 0.55)


## What a staged hit leaves where it lands: slash marks for blades, a shock ring and dust for
## blunt blows, a burst ring for shots and beams, an inward-then-out ring for casts.
func _impact_fx(side: int, fx: Dictionary, big: bool) -> void:
	if _reduced():
		return
	var at := _sprite_center(side)
	var col: Color = fx.get("col", Color.WHITE)
	var feet := _feet(_sprite[side])
	match str(fx.get("kind", "")):
		"blade":
			var n := 3 if big else 2
			for i in n:
				var ang := randf_range(-0.9, -0.4) + float(i) * 1.2
				var off := Vector2.from_angle(ang) * (44.0 if big else 34.0)
				_slashes.append({"a": at - off, "b": at + off, "t": -0.04 * i, "dur": 0.34, "col": col})
			_rings.append({"at": at, "t": 0.0, "dur": 0.25, "col": Color.WHITE, "r0": 6.0, "r1": 34.0, "w": 2.0})
		"blunt", "wave":
			_rings.append({"at": at, "t": 0.0, "dur": 0.32, "col": col.lerp(Color.WHITE, 0.4), "r0": 10.0, "r1": 62.0 if big else 46.0, "w": 5.0})
			_rings.append({"at": feet, "t": 0.0, "dur": 0.4, "col": Color("d8cbb4"), "r0": 10.0, "r1": 70.0, "w": 3.0, "squash": 0.3})
			_burst(feet, Color("d8cbb4"), 8, 110.0)
			_shake = maxf(_shake, 5.0)
		"beam":
			_rings.append({"at": at, "t": 0.0, "dur": 0.36, "col": col, "r0": 16.0, "r1": 80.0 if big else 56.0, "w": 7.0})
			_burst(at, col, 14, 170.0)
			_flash = maxf(_flash, 0.25)
		"cast":
			_rings.append({"at": at, "t": 0.0, "dur": 0.3, "col": col, "r0": 70.0, "r1": 6.0, "w": 4.0})
			_rings.append({"at": at, "t": 0.0, "dur": 0.45, "col": col.lerp(Color.WHITE, 0.3), "r0": 6.0, "r1": 60.0, "w": 3.0})
		_:
			_rings.append({"at": at, "t": 0.0, "dur": 0.28, "col": col, "r0": 8.0, "r1": 50.0 if big else 38.0, "w": 4.0})
			_burst(at, col, 10, 140.0)


func _stop_stage(side: int) -> void:
	var rec = _stage_tween[side]
	if rec is Dictionary:
		var tw: Tween = rec["tw"]
		if tw != null and tw.is_valid():
			tw.kill()
		var root: Control = rec["root"]
		if is_instance_valid(root):
			root.position = rec["home"]
			root.scale = Vector2.ONE
			root.rotation = 0.0
			root.modulate.a = 1.0
	_stage_tween[side] = null


## Seconds of the sheet's attack swing at the current rate, and when its hit frame comes.
func _swing_times(att: Dictionary) -> Vector2:
	var r := _attack_rate()
	var tex: FighterSprite = att["tex"]
	if tex.visible and tex.has_sheet():
		var d := FighterSprite.duration("attack") / r
		return Vector2(d, d * 0.5)
	return Vector2(0.22 / r, 0.1 / r)


func _swing(att: Dictionary) -> void:
	var tex: FighterSprite = att["tex"]
	if tex.visible and tex.has_sheet():
		tex.play("attack", _attack_rate())


## Fading streaks left behind a dashing fighter.
func _dash_streak(att: Dictionary, col: Color) -> void:
	var c := _sp_center(att)
	for i in 2:
		_sparks.append({"pos": c + Vector2(randf_range(-18, 18), randf_range(-30, 30)), "vel": Vector2.ZERO, "t": 0.0,
			"life": 0.22, "col": col.lerp(Color.WHITE, 0.6), "size": randf_range(3.0, 5.0)})


func _stage_melee(side: int, att: Dictionary, tgt: Dictionary, col: Color) -> float:
	_stop_stage(side)
	var r := _attack_rate()
	var root: Control = att["root"]
	var home: Vector2 = att["home"]
	var ac := _sp_center(att)
	var tc := _sp_center(tgt)
	var dir := (tc - ac).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2(1, 0) if side == 0 else Vector2(-1, 0)
	var gap := float(tgt["size"]) * 0.34 + float(att["size"]) * 0.2
	var dest := home + (tc - dir * gap - ac)
	# Further back on screen reads smaller; coming forward reads bigger.
	var depth := clampf(lerpf(1.0, float(tgt["size"]) / maxf(float(att["size"]), 1.0), 0.6), 0.78, 1.22)
	var sw := _swing_times(att)
	var troot: Control = tgt["root"]
	if root.get_parent() == troot.get_parent() and root.get_index() < troot.get_index():
		move_child(root, troot.get_index())   # the attacker is drawn over the one it runs into
	var hits := 3 if _stage_ultimate else 1
	var wind := 0.11 if _stage_ultimate else 0.07
	var dash := 0.15
	var tw := create_tween().set_speed_scale(r)
	_stage_tween[side] = {"tw": tw, "root": root, "home": home}
	var motion := AttackStaging.motion(_stage_move)
	var start := home - dir * 12.0
	# anticipation: crouch back before going
	tw.tween_property(root, "position", start, wind).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(_burst.bind(_feet(att), Color("d8cbb4"), 6, 80.0))
	match motion:
		"blink":
			# vanish in a puff, reappear beside the target
			dash = 0.12
			tw.tween_property(root, "modulate:a", 0.0, 0.05)
			tw.tween_callback(func():
				_burst(_sp_center(att), col, 10, 120.0)
				_rings.append({"at": _sp_center(att), "t": 0.0, "dur": 0.25, "col": col, "r0": 8.0, "r1": 46.0, "w": 3.0, "squash": 1.0})
				root.position = dest
				root.scale = Vector2.ONE * depth)
			tw.tween_interval(0.02)
			tw.tween_property(root, "modulate:a", 1.0, 0.05)
			tw.tween_callback(func(): _burst(_sp_center(att), col, 10, 120.0))
		"leap":
			# an arc up and over, landing hard
			dash = 0.22
			tw.tween_method(func(k: float):
				root.position = start.lerp(dest, k) + Vector2(0, -sin(k * PI) * 70.0)
				root.scale = Vector2.ONE.lerp(Vector2.ONE * depth, k)
				_dash_streak(att, col), 0.0, 1.0, dash).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tw.tween_callback(func():
				_burst(_feet(att) + (dest - home), Color("d8cbb4"), 10, 120.0)
				_shake = maxf(_shake, 2.5))
		"spin":
			dash = 0.18
			tw.tween_method(func(k: float):
				root.position = start.lerp(dest, k)
				root.scale = Vector2.ONE.lerp(Vector2.ONE * depth, k)
				root.rotation = k * TAU * (1.0 if side == 0 else -1.0)
				_dash_streak(att, col), 0.0, 1.0, dash).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_callback(func(): root.rotation = 0.0)
		_:
			tw.tween_method(func(k: float):
				root.position = start.lerp(dest, k)
				root.scale = Vector2.ONE.lerp(Vector2.ONE * depth, k)
				_dash_streak(att, col), 0.0, 1.0, dash).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	var lead := (wind + dash) / r
	# An ultimate lands a flurry of quick blows before the final swing.
	for h in hits - 1:
		tw.tween_property(root, "position", dest + dir * 10.0, 0.045)
		tw.tween_callback(func():
			_burst(tc + Vector2(randf_range(-16, 16), randf_range(-20, 10)), col, 8, 150.0)
			_shake = maxf(_shake, 3.0)
			_sfx("attack"))
		tw.tween_property(root, "position", dest - dir * 6.0, 0.05)
		lead += 0.095 / r
	tw.tween_callback(_swing.bind(att))
	tw.tween_property(root, "position", dest + dir * 8.0, 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var hold := maxf(sw.y * r - 0.06, 0.0) + 0.12
	tw.tween_interval(hold)
	if motion == "blink":
		tw.tween_property(root, "modulate:a", 0.0, 0.05)
		tw.tween_callback(func():
			root.position = home
			root.scale = Vector2.ONE)
		tw.tween_property(root, "modulate:a", 1.0, 0.15)
	else:
		# hop back home (a small bounce reads as recovery)
		tw.tween_method(func(k: float):
			root.position = (dest + dir * 8.0).lerp(home, k) + Vector2(0, -sin(k * PI) * 16.0)
			root.scale = (Vector2.ONE * depth).lerp(Vector2.ONE, k), 0.0, 1.0, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func(): _stage_tween[side] = null)
	_stage_fx = {"kind": AttackStaging.impact(_stage_move, 1), "col": col}
	_staged_contact = lead + sw.y
	return maxf(lead + sw.x, lead + (0.06 + hold + 0.2) / r)


func _stage_ranged(side: int, att: Dictionary, tgt: Dictionary, col: Color, shape: String) -> float:
	_stop_stage(side)
	var r := _attack_rate()
	var root: Control = att["root"]
	var home: Vector2 = att["home"]
	var ac := _sp_center(att)
	var tc := _sp_center(tgt)
	var dir := (tc - ac).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2(1, 0) if side == 0 else Vector2(-1, 0)
	var sw := _swing_times(att)
	var charge := 0.0
	if _stage_ultimate:
		charge = 0.32
	var tw := create_tween().set_speed_scale(r)
	_stage_tween[side] = {"tw": tw, "root": root, "home": home}
	if charge > 0.0:
		# power gathers around the fighter before the big shot
		for j in 4:
			tw.tween_callback(_burst.bind(ac + Vector2(randf_range(-20, 20), randf_range(-30, 10)), col, 7, 60.0))
			tw.tween_interval(charge / 4.0)
	tw.tween_property(root, "position", home - dir * 9.0, 0.07).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(_swing.bind(att))
	var release := (charge + 0.07) / r + sw.y
	var travel := clampf(ac.distance_to(tc) / 900.0, 0.14, 0.3) / r
	if shape == "beam":
		travel *= 0.6
	var origin := ac + dir * float(att["size"]) * 0.28 + Vector2(0, -float(att["size"]) * 0.08)
	# power gathers in the hand while the swing winds up
	tw.tween_callback(func():
		_shots.append({"from": origin, "to": origin, "t": 0.0, "dur": sw.y, "col": col, "kind": "charge",
			"big": _stage_ultimate, "hold": 0.0}))
	tw.tween_interval(sw.y * r)
	tw.tween_callback(func():
		_shots.append({"from": origin, "to": tc, "t": 0.0, "dur": travel, "col": col, "kind": shape,
			"big": _stage_ultimate, "hold": 0.28 if shape == "beam" else 0.06,
			"lob": _stage_move.contains("boulder") or _stage_move.contains("grenade")})
		_burst(origin, col, 6, 90.0))
	# recoil as it fires, then settle home
	tw.tween_property(root, "position", home - dir * 16.0, 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(root, "position", home, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func(): _stage_tween[side] = null)
	_stage_fx = {"kind": shape, "col": col}
	_staged_contact = release + travel
	return maxf((charge + 0.07) / r + sw.x, release + travel + 0.1 / r)


func _stage_cast(side: int, att: Dictionary, tgt: Dictionary, col: Color) -> float:
	_stop_stage(side)
	var r := _attack_rate()
	var root: Control = att["root"]
	var home: Vector2 = att["home"]
	var ac := _sp_center(att)
	var tc := _sp_center(tgt)
	var sw := _swing_times(att)
	var gather := (0.4 if _stage_ultimate else 0.22)
	var tw := create_tween().set_speed_scale(r)
	_stage_tween[side] = {"tw": tw, "root": root, "home": home}
	tw.tween_callback(_swing.bind(att))
	tw.tween_property(root, "position", home + Vector2(0, -10), 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		_burst(ac, col, 10, 70.0)
		_casts.append({"at": tc, "t": 0.0, "dur": gather / r, "col": col}))
	tw.tween_interval(gather)
	tw.tween_property(root, "position", home, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func(): _stage_tween[side] = null)
	_stage_fx = {"kind": "cast", "col": col}
	_staged_contact = maxf((0.1 + gather) / r, sw.y)
	return maxf(sw.x, (0.1 + gather + 0.16) / r)


## The same battle-local sequence drives contact and recovery. A tap can still
## reveal the current line, but rapid taps queue only one advance and cannot
## bring the damage event forward or replace the attack sprite prematurely.
func _pace_attack(side: int, seconds: float, impact: Callable = Callable(), studio_contact := -1.0) -> void:
	var contact := 0.0
	if impact.is_valid():
		if studio_contact >= 0.0:
			contact = studio_contact
		elif _staged_contact >= 0.0:
			contact = _staged_contact
		elif not _reduced():
			contact = HIT_DELAY / _attack_rate()
	_staged_contact = -1.0
	var finish := maxf(seconds, contact)
	if finish <= 0.0 and not impact.is_valid():
		return
	_attack_side = side
	_advance_after_attack = false
	_attack_started_usec = Time.get_ticks_usec()
	_attack_elapsed = 0.0
	_attack_contact_time = contact
	_attack_finish_time = finish
	_attack_impact = impact


func _finish_attack_if_ready(delta: float) -> void:
	if _attack_side < 0:
		return
	var tex: FighterSprite = _move_sprite(_attack_side)["tex"]
	_attack_elapsed += delta
	if _attack_impact.is_valid():
		if _attack_elapsed < _attack_contact_time:
			return
		if _attack_contact_time > 0.0 and tex.visible and tex.has_sheet() and not tex.reached_attack_contact():
			return
		var impact := _attack_impact
		_attack_impact = Callable()
		impact.call()
	if _attack_elapsed < _attack_finish_time:
		return
	if tex.visible and tex.has_sheet() and tex.anim == "attack":
		# Tween time and sprite time can differ by a frame; let the sprite finish.
		return
	_attack_side = -1
	if _advance_after_attack and _overlay == null:
		_advance_after_attack = false
		_do_advance()


func _anim(side: int, anim_name: String) -> void:
	var tex: FighterSprite = _sprite[side]["tex"]
	if tex.visible and tex.has_sheet():
		tex.play(anim_name, _attack_rate() if anim_name == "attack" else _combat_speed)


func _has_sheet(side: int) -> bool:
	var tex: FighterSprite = _sprite[side]["tex"]
	return tex.visible and tex.has_sheet()


## Transform: a white flash, the new look (transform sheet), and the HP cost drains from the bar.
func _show_transform(e: Dictionary) -> Tween:
	var side := int(e["side"])
	var uid := str(e["uid"])
	var f := state.get_by_uid(uid)
	var from := int(_disp_hp.get(uid, 0))
	_disp_hp[uid] = int(e["hp_after"])
	var sp: Dictionary = _sprite[side]
	var root: Control = sp["root"]
	if _reduced():
		sp["uid"] = _look_key(f)
		_set_sprite_look(sp, f)
		_set_bar(side, int(e["hp_after"]), f.max_hp)
		return null
	var aura: Dictionary = state.content.transform_of(f.def.id).get("aura", {}) if f.transformed else {}
	var tw := _battle_tween()
	if not aura.is_empty():
		# The power-up: energy spirals in and the hero lifts and glows, then the form bursts out.
		var c1 := MoveChoreo.col(aura, "c1", Color.WHITE)
		var at := _sp_center(sp)
		var home: Vector2 = sp["home"]
		MoveChoreo.transform_gather(self, at, float(sp["size"]), aura, 0.55 / _combat_speed)
		_sfx("charge")
		tw.tween_property(root, "position", home + Vector2(0, -10), 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(root, "modulate", Color(1.0 + c1.r, 1.0 + c1.g, 1.0 + c1.b, 1), 0.5)
		tw.parallel().tween_method(func(_k: float): _shake = maxf(_shake, 1.5), 0.0, 1.0, 0.5)
	tw.tween_callback(func(): _flash = 0.8)
	tw.tween_property(root, "modulate", Color(3, 3, 3, 1), 0.15)
	tw.tween_callback(func():
		sp["uid"] = _look_key(f)
		_set_sprite_look(sp, f)
		if not aura.is_empty():
			MoveChoreo.transform_burst(self, _sp_center(sp), _feet(sp), float(sp["size"]), aura)
			_shake = maxf(_shake, 6.0)
			var title := str(e.get("title", ""))
			if title != "":
				_popups.append({"text": title, "pos": (sp["home"] as Vector2) + Vector2(float(sp["size"]) * 0.5, float(sp["size"]) * 0.3), "t": 0.0, "big": true, "w": 300}))
	tw.tween_property(root, "modulate", Color(1, 1, 1, 1), 0.35)
	if not aura.is_empty():
		tw.parallel().tween_property(root, "position", sp["home"], 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _bar_tween[side] != null and (_bar_tween[side] as Tween).is_valid():
		(_bar_tween[side] as Tween).kill()
	var bt := _battle_tween()
	bt.tween_method(func(v: float): _set_bar(side, int(round(v)), f.max_hp), float(from), float(e["hp_after"]), 0.5)
	_bar_tween[side] = bt
	return tw


## Potion / Revive: the HP bar fills up (only if that Humanmon is the one on screen).
func _show_heal(e: Dictionary) -> void:
	var side := int(e["side"])
	var uid := str(e["uid"])
	var from := int(_disp_hp.get(uid, 0))
	_disp_hp[uid] = int(e["hp_after"])
	if uid != str(_disp_uid[side]):
		_draw_side(side)
		return
	var f := state.get_by_uid(uid)
	if not _reduced():
		var sp: Dictionary = _sprite[side]
		_popups.append({"text": "+%d" % maxi(0, int(e["hp_after"]) - from), "pos": (sp["home"] as Vector2) + Vector2(float(sp["size"]) * 0.5, float(sp["size"]) * 0.2), "t": 0.0, "big": false, "heal": true})
		if bool(e.get("rewind", false)):
			# the Clock Warden winds time back: a green swirl and a shimmer as its wounds un-happen
			_burst(_sprite_center(side), Color("7cf0b0"), 16, 120.0)
			var root: Control = sp["root"]
			var gt := _battle_tween()
			gt.tween_property(root, "modulate", Color(0.7, 1.5, 1.0, root.modulate.a), 0.12)
			gt.tween_property(root, "modulate", Color(1, 1, 1, root.modulate.a), 0.35)
	if _reduced():
		_set_bar(side, int(e["hp_after"]), f.max_hp)
		return
	if _bar_tween[side] != null and (_bar_tween[side] as Tween).is_valid():
		(_bar_tween[side] as Tween).kill()
	var bt := _battle_tween()
	bt.tween_method(func(v: float): _set_bar(side, int(round(v)), f.max_hp), float(from), float(e["hp_after"]), 0.5)
	_bar_tween[side] = bt


## Dodge: a quick jump out of the way.
func _hop(side: int) -> void:
	if _reduced():
		return
	var root: Control = _sprite[side]["root"]
	var home: Vector2 = _sprite[side]["home"]
	var tw := _battle_tween()
	tw.tween_property(root, "position", home + Vector2(-26 if side == 0 else 26, -22), 0.1)
	tw.tween_property(root, "position", home, 0.15)


func _guard_flash(side: int) -> void:
	if _reduced():
		return
	var root: Control = _sprite[side]["root"]
	var tw := _battle_tween()
	tw.tween_property(root, "modulate:r", 0.55, 0.12)
	tw.parallel().tween_property(root, "modulate:g", 0.8, 0.12)
	tw.tween_property(root, "modulate:r", 1.0, 0.25)
	tw.parallel().tween_property(root, "modulate:g", 1.0, 0.25)


## Z finishes typing or advances. Routine moves can advance once their animation and text are ready.
func _say(txt: String, automatic := false) -> void:
	mode = "message"
	_side_info.visible = false
	_msg.text = txt
	_msg.size = MSG_RECT.size
	_waiting = true
	_auto_advance_left = 0.55 / _combat_speed if automatic else -1.0
	_advance_after_attack = false
	_wait_frame = Engine.get_process_frames()
	var cps := _chars_per_sec()
	if _type_tween != null and _type_tween.is_valid():
		_type_tween.kill()
	if cps > 5000.0 or _reduced():
		_msg.visible_ratio = 1.0
		_typing = false
	else:
		_msg.visible_ratio = 0.0
		_typing = true
		_type_tween = _battle_tween()
		_type_tween.tween_property(_msg, "visible_ratio", 1.0, maxf(0.05, txt.length() / cps))
		_type_tween.tween_callback(func(): _typing = false)
	await advance


func _chars_per_sec() -> float:
	var st: Dictionary = main.get("settings")
	return float({"slow": 45.0, "normal": 95.0, "fast": 200.0, "instant": 100000.0}.get(str(st.get("text_speed", "normal")), 95.0))


func _do_advance() -> void:
	if mode in ["learn_ask", "learn_pick"] and not _waiting:
		var fo := get_viewport().gui_get_focus_owner()
		if fo is Button and fo.get_parent() == _menu_area and not (fo as Button).disabled:
			(fo as Button).pressed.emit()
		return
	if not _waiting or Engine.get_process_frames() == _wait_frame:
		return
	if _typing:
		if _type_tween != null and _type_tween.is_valid():
			_type_tween.kill()
		_msg.visible_ratio = 1.0
		_typing = false
		return
	if _attack_side >= 0:
		_advance_after_attack = true
		return
	_advance_after_attack = false
	_waiting = false
	_auto_advance_left = -1.0
	advance.emit()


func _low_effects() -> bool:
	return main != null and bool((main.get("settings") as Dictionary).get("low_effects", false))


func _reduced() -> bool:
	return bool((main.get("settings") as Dictionary).get("reduced_motion", false))


func _lunge(side: int) -> void:
	if _reduced():
		return
	var root: Control = _sprite[side]["root"]
	var home: Vector2 = _sprite[side]["home"]
	var dir := Vector2(24, -4) if side == 0 else Vector2(-24, -4)
	var tw := create_tween().set_speed_scale(_attack_rate())
	# a quick wind-up (lean back), then the strike, then settle home
	tw.tween_property(root, "position", home - dir * 0.25, 0.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(root, "position", home + dir, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(root, "position", home, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


## The fighter who takes a hit is pushed back a little and springs home (further on a big hit).
## Off with Reduced Motion.
func _knockback(side: int, big: bool) -> void:
	if _reduced():
		return
	var root: Control = _sprite[side]["root"]
	var home: Vector2 = _sprite[side]["home"]
	var push := Vector2(-1.0 if side == 0 else 1.0, 0.0) * (14.0 if big else 7.0)
	if _knock_tween[side] != null and (_knock_tween[side] as Tween).is_valid():
		(_knock_tween[side] as Tween).kill()
	var tw := _battle_tween()
	_knock_tween[side] = tw
	tw.tween_property(root, "position", home + push, 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(root, "position", home, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _hit(side: int, to: int) -> void:
	var f := state.get_by_uid(str(_disp_uid[side]))
	var maxhp := f.max_hp if f != null else 1
	var root: Control = _sprite[side]["root"]
	if _bar_tween[side] != null and (_bar_tween[side] as Tween).is_valid():
		(_bar_tween[side] as Tween).kill()
	# HP, the floating number, and the impact cue start together. The ghost bar
	# still trails the new HP so the size of the hit is readable.
	_set_bar(side, to, maxhp)
	if _reduced() or _has_sheet(side):
		return
	var blink := _battle_tween()
	for i in 3:
		blink.tween_property(root, "modulate:a", 0.2, 0.06)
		blink.tween_property(root, "modulate:a", 1.0, 0.06)


## Seconds the action freezes when a knock-out lands (0.12 s at 2x = speed 1.0, scaled by battle speed like other waits).
const KO_HIT_STOP := 0.12


## A knock-out lands harder: everything freezes for a beat, then a strong shake.
## Reduced Motion keeps the beat but skips the shake and flash.
## Freezes both fighters' animation for a moment (hit-stop), so a big hit lands with weight. Off with Reduced Motion.
func _hit_stop(seconds: float) -> void:
	if _reduced():
		return
	var texs: Array = []
	for sd in [0, 1]:
		var t: FighterSprite = _sprite[sd]["tex"]
		if t != null and t.is_processing():
			t.set_process(false)
			texs.append(t)
	await get_tree().create_timer(seconds / maxf(_combat_speed, 0.25), true, false, true).timeout
	for t in texs:
		if is_instance_valid(t):
			t.set_process(true)


func _ko_hit_stop(side: int) -> void:
	var tex: FighterSprite = _sprite[side]["tex"]
	tex.set_process(false)
	await get_tree().create_timer(KO_HIT_STOP / maxf(_combat_speed, 0.25), true, false, true).timeout
	if is_instance_valid(tex):
		tex.set_process(true)
	if not _reduced():
		_shake = 11.0
		_flash = maxf(_flash, 0.3)


func _faint(side: int) -> void:
	if _knock_tween[side] != null and (_knock_tween[side] as Tween).is_valid():
		(_knock_tween[side] as Tween).kill()
	_stop_stage(side)
	var root: Control = _sprite[side]["root"]
	var home: Vector2 = _sprite[side]["home"]
	if _has_sheet(side):
		# Play the knock-out animation, hold the last pose for a moment, then fade away.
		_anim(side, "defeat")
		_stop_fade(side)
		var ft := _battle_tween()
		_fade_tween[side] = ft
		ft.tween_interval(FighterSprite.duration("defeat") + 0.4)
		ft.tween_property(root, "modulate:a", 0.0, 0.3)
		return
	if _reduced():
		root.modulate.a = 0.0
		return
	var tw := _battle_tween()
	tw.set_parallel(true)
	tw.tween_property(root, "position", home + Vector2(0, 30), 0.35)
	tw.tween_property(root, "modulate:a", 0.0, 0.35)


## Like FireRed: when the last enemy falls and the battle is won, its HP box slides away with it, so the level-up
## and new-move questions that follow aren't read under an empty red bar. Single battles only.
func _hide_beaten_card(side: int) -> void:
	if side != 1 or state == null or state.double or state.result != "victory":
		return
	if _reduced():
		_opponent_beaten = true
		return
	var tw := _battle_tween()
	tw.tween_interval(0.8)
	tw.tween_callback(func(): _opponent_beaten = true)


func _stop_fade(side: int) -> void:
	if _fade_tween[side] != null and (_fade_tween[side] as Tween).is_valid():
		(_fade_tween[side] as Tween).kill()
	_fade_tween[side] = null


func _pop_in(side: int) -> void:
	_stop_fade(side)
	var root: Control = _sprite[side]["root"]
	var home: Vector2 = _sprite[side]["home"]
	root.scale = Vector2.ONE
	root.modulate = Color(1, 1, 1, root.modulate.a)
	if _reduced():
		root.position = home
		root.modulate.a = 1.0
		return
	# drop in from a little above with a bounce, fading in
	root.position = home + Vector2(0, -26)
	root.modulate.a = 0.0
	var tw := _battle_tween().set_parallel(true)
	tw.tween_property(root, "position", home, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(root, "modulate:a", 1.0, 0.2)


## ULTIMATE: the scene fades into a burst of the move's Stone colour (assets/battle/ultimate/<stone>.png,
## Gemini pack 6) while the move plays, then fades back.
func _ultimate_backdrop(move_id: String) -> void:
	var move := content.get_move(move_id) if content.moves.has(move_id) else null
	var path := "res://assets/battle/ultimate/%s.png" % (move.stone if move != null else "")
	if move == null or not ResourceLoader.exists(path):
		return
	_ult_bg = load(path)
	if _reduced():
		return   # no flashing scene change with reduced motion
	var tw := _battle_tween()
	tw.tween_property(self, "_ult_a", 1.0, 0.25)
	tw.tween_interval(1.5)
	tw.tween_property(self, "_ult_a", 0.0, 0.45)


## Story battles open like FireRed: a trainer stands where their hero will appear, and the player (seen from
## behind) raises the gauntlet; every hero you send out steps out of a column of its Stone's light.
## Returns true when a trainer is shown (the caller adds "<Trainer> would like to battle!").
func _setup_intro() -> bool:
	if not story or state.training or _reduced():
		return false
	_intro_fx = BattleIntro.new()
	_intro_fx.setup(state.trainer_name, Vector2(_enemy_home.x + ENEMY_SIZE * 0.5, _ground_y),
		Vector2(18, PLATE.position.y - BattleIntro.FRAME + 12), _combat_speed)
	add_child(_intro_fx)
	move_child(_intro_fx, 0)                          # behind the fighters: the trainer and the light
	add_child(_intro_fx.front)
	move_child(_intro_fx.front, _hud.get_index())     # in front of the fighters: the player
	for layer: Control in [_intro_fx, _intro_fx.front]:
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	(_sprite[0]["root"] as Control).modulate.a = 0.0   # your hero waits inside its Stone
	if _intro_fx.trainer_tex != null:
		(_sprite[1]["root"] as Control).modulate.a = 0.0   # the trainer stands where their hero will be
		return true
	return false


## A hero steps out of a column of light in its Stone's colour (yours, or a trainer's).
func _emerge(side: int) -> void:
	_stop_fade(side)
	var root: Control = _sprite[side]["root"]
	var home: Vector2 = _sprite[side]["home"]
	var sz := float(_sprite[side]["size"])
	root.position = home
	_intro_fx.light(Vector2(home.x + sz * 0.5, _ground_y), Stones.color(str(_info[side]["stone"])))
	if side == 0:
		_intro_fx.player_leave()
	root.modulate = Color(1, 1, 1, 0)
	root.scale = Vector2(0.35, 0.35)
	var tw := _battle_tween()
	tw.tween_interval(0.22)
	tw.tween_property(root, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(root, "modulate:a", 1.0, 0.16)


## The battle opens: the cards and bottom plate slide in.
func _play_intro() -> void:
	if _intro_fx != null:
		_intro_fx.slide_in(0.55)
	if _reduced():
		_intro = 1.0
		return
	_intro = 0.0
	_battle_tween().tween_property(self, "_intro", 1.0, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


# ================================================================== after a turn

func _after_events() -> void:
	_sync_display()
	if not state.training and not state.versus and state.result in ["victory", "caught"] and not _xp_done and main != null and main.has_method("award_xp"):
		_xp_done = true
		_busy = true
		await _play_xp_events(main.call("award_xp_events", state, party_ids) if main.has_method("award_xp_events") else [])
		_busy = false
	if state.result != "":
		_show_end()
	elif state.phase == "wait" and _link != null:
		await _versus_wait()
	elif state.phase == "replace":
		_show_team(true)
	else:
		if state.double:
			_double_new_turn()
		_show_main()


func _clear_menu() -> void:
	_bag_open = false
	for ch in _menu_area.get_children():
		_menu_area.remove_child(ch)
		ch.queue_free()
	_side_info.visible = false
	_team_prompt = ""
	_cursor = Rect2()
	_menu_born = _t
	_move_head = {}
	_learn_card = {}
	_side_info.position = RIGHT.position + Vector2(10, 3)
	_side_info.size = RIGHT.size - Vector2(20, 5)
	for side in _info.size():
		(_info[side]["node"] as Control).visible = side == 0 or not (_opponent_caught or _opponent_fled or _opponent_beaten)


## An invisible button: it handles focus, the keyboard and the mouse; the HUD draws it from its metadata.
## style: "gem" (battle command), "card" (move / option), "slot" (team), "wide" (yes / no / continue).
func _button(text: String, pos: Vector2, sz: Vector2, cb: Callable, enabled: bool = true, style := "card", col := GauntletUI.GOLD, sub := "") -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 1)
	for st in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, Color(0, 0, 0, 0))
	b.position = pos
	b.custom_minimum_size = sz
	b.size = sz
	# Its text's minimum size reads the 1 px font only once it is in the tree; until then a long label
	# stretches it (Back grew to 84 x 31 over the info panel). Size it again once that is right.
	(func(): if is_instance_valid(b): b.size = sz).call_deferred()
	b.disabled = not enabled
	b.set_meta("style", style)
	b.set_meta("color", col)
	b.set_meta("sub", sub)
	b.pressed.connect(func():
		if _busy or _waiting:
			return
		cb.call())
	# Rebuilding the plate can put a new button under a stationary cursor.
	# Let deliberate pointer movement take focus from the keyboard.
	b.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseMotion and event.relative != Vector2.ZERO and not b.disabled:
			b.grab_focus())
	b.focus_entered.connect(func(): _last_focus = b)
	return b


func _grid(buttons: Array, cols: int) -> void:
	# Keep directional control inside the grid. Unavailable actions are still
	# drawn but cannot trap focus. Prefer straight neighbors, then a diagonal
	# when the desired row or column has no other usable action.
	for i in buttons.size():
		var b: Button = buttons[i]
		if b.disabled:
			continue
		b.focus_neighbor_left = _grid_neighbor(buttons, cols, i, Vector2i.LEFT)
		b.focus_neighbor_right = _grid_neighbor(buttons, cols, i, Vector2i.RIGHT)
		b.focus_neighbor_top = _grid_neighbor(buttons, cols, i, Vector2i.UP)
		b.focus_neighbor_bottom = _grid_neighbor(buttons, cols, i, Vector2i.DOWN)


func _grid_neighbor(buttons: Array, cols: int, index: int, direction: Vector2i) -> NodePath:
	var from := Vector2i(index % cols, index / cols)
	var source: Button = buttons[index]
	var best := NodePath(".")
	var best_score := 10000
	for i in buttons.size():
		var choice: Button = buttons[i]
		if choice.disabled:
			continue
		var delta := Vector2i(i % cols, i / cols) - from
		var forward := delta.x * direction.x + delta.y * direction.y
		if forward <= 0:
			continue
		var sideways := absi(delta.x * direction.y + delta.y * direction.x)
		var score := forward + sideways * buttons.size()
		if score < best_score:
			best_score = score
			best = source.get_path_to(choice)
	return best


func _focus_first(buttons: Array) -> Button:
	for b in buttons:
		if not (b as Button).disabled:
			(b as Button).grab_focus()
			return b
	return null


## Two-by-two option slots on the left of the bottom plate (moves, guard styles, items).
func _slot(i: int) -> Rect2:
	return Rect2(16 + (i % 2) * 178, 292 + (i / 2) * 29, 172, 27)


## Item slots: the normal 2x2, or three slimmer rows when there are more than four things.
func _item_slot(i: int, n: int) -> Rect2:
	if n <= 4:
		return _slot(i)
	return Rect2(16 + (i % 2) * 178, 290 + (i / 2) * 20, 172, 19)


## A Pagoda guardian can't be caught: the Stones stay on your wrist and the menu says why.
func _refuse_guardian_stone() -> void:
	_side_info.visible = true
	_side_info.text = "[color=#ff8a7a]%s[/color]" % Pagoda.NO_CATCH
	if main != null:
		main.call("sfx", "error")


## The six Infinity Stones (3 x 2). Used ones are dark until the next battle.
func _show_stones() -> void:
	_show_bag(1)


## What the Stone is best at, plus a rough idea of the odds right now (no exact numbers).
func _show_stone_info(st: String) -> void:
	var col := Stones.color(st).lightened(0.3).to_html(false)
	var t := "Best on [color=#%s]%s[/color] Humanmons.\n" % [col, Stones.display_name(st)]
	var problem := BattleEngine.catch_problem(state, st)
	if problem != "":
		t = "[color=#ff8a7a]%s[/color]" % problem
	elif BattleEngine.is_route1_spar(state):
		t = "Catch odds: [color=#ff8a7a]0%[/color]\nGoku is sparring. Your Stone comes back."
	else:
		var c := BattleEngine.catch_chance(state, st)
		var word := "Very low"
		var wc := "ff7a6a"
		if c >= 0.7:
			word = "Very good"
			wc = "7fe08f"
		elif c >= 0.45:
			word = "Good"
			wc = "b8e070"
		elif c >= 0.25:
			word = "Fair"
			wc = "f0c040"
		elif c >= 0.12:
			word = "Low"
			wc = "f09a50"
		t += "Catch odds: [color=#%s]%s[/color]" % [wc, word]
		if _is_matching_stone(st):
			t += "\n[color=#7fe08f]Matches its Stone: the best choice.[/color]"
		var target := state.fighter(1)
		if target != null and target.hp * 2 > target.max_hp:
			t += "\nWeaken it first for better odds."
	_side_info.text = t


## True when `st` is a wild hero's own Stone (the one that works best on it).
func _is_matching_stone(st: String) -> bool:
	if state == null or str(state.wild) == "" or BattleEngine.is_route1_spar(state):
		return false
	var target := state.fighter(1)
	return target != null and target.def != null and target.def.stone == st


func _back_slot() -> Rect2:
	return Rect2(RIGHT.end.x - 80, RIGHT.end.y - 26, 76, 24)


## Every cancellable submenu routes its visible Back button through the same input handler.
func _add_menu_back(buttons: Array = [], cols: int = 1) -> Button:
	var r := _back_slot()
	var chip := mode in MOVE_MODES
	if chip:
		r = Rect2(RIGHT.end.x - 64, RIGHT.position.y + 2, 60, 15)   # a small chip in the move panel's chip row
	elif mode == "special" and buttons.size() < 4:
		# Special uses only the left column. Set Back next to the options so the
		# description can use the whole right panel.
		r.position = Vector2(_slot(3).end.x - r.size.x, r.position.y)
	if _side_info.visible and not chip and (mode != "special" or buttons.size() >= 4):
		_side_info.size.x = r.position.x - _side_info.position.x - 6.0
	var back := _button("Back (Esc)", r.position, r.size, _cancel_menu, true, "chip" if chip else "wide")
	_menu_area.add_child(back)
	var last: Button = null
	var bottom_row := -1
	for i in buttons.size():
		var b: Button = buttons[i]
		if not b.disabled:
			last = b
			bottom_row = i / cols
	if last != null:
		# Preserve left/right option selection. Back is below the final enabled row.
		for i in range(bottom_row * cols, mini((bottom_row + 1) * cols, buttons.size())):
			var b: Button = buttons[i]
			if not b.disabled:
				b.focus_neighbor_bottom = b.get_path_to(back)
		back.focus_neighbor_left = back.get_path_to(last)
		back.focus_neighbor_top = back.get_path_to(last)
	return back


func _show_main() -> void:
	mode = "main"
	_clear_menu()
	_msg.visible_ratio = 1.0
	_msg.text = "What will %s do?" % state.fighter(0).def.name
	# Six gems (ideas.txt): FIGHT GUARD SPECIAL / TEAM ITEMS YIELD
	var names := ["FIGHT", "GUARD", "SPECIAL", "TEAM", "ITEMS", "YIELD"]
	var cbs := [func(): _show_fight(), func(): _show_guard(), func(): _show_special(), func(): _show_team(false), func(): _show_items(), _training_or_yield]
	if _neon:
		_show_ring(names, cbs)
		return
	_msg.size = MSG_RECT.size
	var buttons: Array = []
	for i in 6:
		var r := Rect2(RIGHT.position.x + (i % 3) * 83, RIGHT.position.y + (i / 3) * 29, 81, 28)
		var b := _button("PICKER" if state.training and names[i] == "YIELD" else names[i], r.position, r.size, cbs[i], true, "gem", GauntletUI.CMD_COLORS[names[i]])
		_menu_area.add_child(b)
		buttons.append(b)
	_grid(buttons, 3)
	(buttons[0] as Button).grab_focus()
	if _coaching_transform():
		(buttons[2] as Button).grab_focus()   # the Transform lesson points at SPECIAL
		_msg.text = "Your gauntlet is glowing! Open SPECIAL."


## Neon theme: the six commands sit on a ring between the fighters, clockwise from FIGHT at the top.
## Up/Down move along a side, Left/Right cross to the other side.
func _show_ring(names: Array, cbs: Array) -> void:
	var order := ["FIGHT", "GUARD", "ITEMS", "YIELD", "TEAM", "SPECIAL"]
	var buttons: Array = []
	for i in 6:
		var ang := -PI * 0.5 + TAU * i / 6.0
		var c := RING_C + Vector2(cos(ang) * RING_R.x, sin(ang) * RING_R.y)
		var nm: String = order[i]
		var b := _button("PICKER" if state.training and nm == "YIELD" else nm, c - Vector2(36, 11), Vector2(72, 22), cbs[names.find(nm)], true, "ring", GauntletUI.CMD_COLORS[nm])
		_menu_area.add_child(b)
		buttons.append(b)
	var left := [5, 5, 4, 4, 4, 5]
	var right := [1, 1, 2, 2, 2, 1]
	var up := [0, 0, 1, 0, 5, 0]
	var down := [3, 2, 3, 3, 3, 4]
	for i in 6:
		var b: Button = buttons[i]
		b.focus_neighbor_left = b.get_path_to(buttons[left[i]]) if left[i] != i else NodePath(".")
		b.focus_neighbor_right = b.get_path_to(buttons[right[i]]) if right[i] != i else NodePath(".")
		b.focus_neighbor_top = b.get_path_to(buttons[up[i]]) if up[i] != i else NodePath(".")
		b.focus_neighbor_bottom = b.get_path_to(buttons[down[i]]) if down[i] != i else NodePath(".")
	(buttons[0] as Button).grab_focus()


func _show_fight(with_transform := false) -> void:
	mode = "transform_fight" if with_transform else "fight"
	_clear_menu()
	_msg.text = ""
	_move_layout()
	var buttons: Array = []
	# TRANSFORM rides along with an attack: the form's moves are shown and the pick is sent with the transform
	var opts := BattleEngine.move_options(state, with_transform)
	for i in opts.size():
		var o: Dictionary = opts[i]
		var m: MoveDef = o["move"]
		var shown: MoveDef = o.get("as", m)   # a transformed form's powered-up version
		var pp := int(o["pp"])
		var r := _item_slot(i, opts.size())   # more than four moves: three slimmer rows
		var act := {"kind": "transform", "move": m.id} if with_transform else {"kind": "move", "move": m.id}
		var b := _button(shown.name, r.position, r.size, _do_action.bind(act), bool(o["enabled"]), "card",
			Stones.color(shown.stone), "UNL." if state.training else ("%d/%d" % [pp, m.pp] if pp >= 0 else "--"))
		b.tooltip_text = shown.full_name + "\n" + shown.description
		_uses_meta(b, pp, m.pp)
		b.focus_entered.connect(_show_move_info.bind(shown, pp, m.pp))
		_menu_area.add_child(b)
		buttons.append(b)
	_grid(buttons, 2)
	var back := _add_menu_back(buttons, 2)
	var first := _focus_first(buttons)
	if first == null:
		back.grab_focus()
	if with_transform:
		_msg.text = "Transform and strike! Pick %s's move." % _transform_form_name(state.fighter(0))


static func _transform_form_name(f: Fighter) -> String:
	return f.def.transform_name if f.def.transform_name != "" else f.def.name


## SPECIAL > TRANSFORM: outside training the form strikes the same turn, so pick its move first.
func _pick_transform() -> void:
	if _busy:
		return
	var err := BattleEngine.check_action(state, {"kind": "transform"})
	if err != "" or state.training or state.double:
		await _do_action({"kind": "transform"})
		return
	_show_fight(true)


## Owner rule (ideas.txt): the effect of a move on the enemy is NOT shown before you pick it.
## Like FireRed, you only see the Stone, power and uses here; "It's super effective!" appears after the hit.
## The panel is a row of chips (Stone, power, your own Stone's bonus) over one short description.
func _show_move_info(m: MoveDef, pp: int, max_pp := -1) -> void:
	var uses := "Unlimited" if state.training else ("%d/%d" % [pp, m.pp if max_pp < 0 else max_pp] if pp >= 0 else "Never runs out")
	_set_move_head(m, uses)
	var t := _short_line(m.description)
	if m.turn_trait == "brace":
		t = "Halves incoming damage. " + t
	elif m.turn_trait == "counter":
		t = "Counters incoming damage. " + t
	_side_info.text = _desc_bbcode(_short_line(t, 84 - m.full_name.length() if m.full_name != m.name else 84), m)


## Move menus: the description sits under the chip row, with Back as a small chip in the row's right end.
func _move_layout() -> void:
	_side_info.visible = true
	_side_info.position = RIGHT.position + Vector2(10, HEAD_H)
	_side_info.size = Vector2(RIGHT.size.x - 20, RIGHT.end.y - RIGHT.position.y - HEAD_H)


func _set_move_head(m: MoveDef, uses: String) -> void:
	var me := state.fighter(0)
	_move_head = {"stone": m.stone, "power": m.power, "heal": m.heal, "bonus": me != null and m.stone == me.def.stone, "uses": uses}


## One short line for the info panel: the first sentence, cut at a word if it is still long.
static func _short_line(s: String, most := 84) -> String:
	s = s.strip_edges()
	var dot := s.find(". ")
	if dot > 0 and dot + 1 <= most:
		s = s.substr(0, dot + 1)
	if s.length() <= most:
		return s
	var cut := s.substr(0, most - 3)
	var sp := cut.rfind(" ")
	return (cut.substr(0, sp) if sp > 20 else cut).rstrip(",;:") + "..."


## The description, after the move's full name when the card shows a shorter one.
func _desc_bbcode(s: String, m: MoveDef = null) -> String:
	var title := ""
	if m != null and m.full_name != "" and m.full_name != m.name:
		title = "[color=#%s]%s[/color]  " % [(NEON_CYAN if _neon else GauntletUI.GOLD_HI).to_html(false), m.full_name]
	return "[font_size=11]%s[color=#%s]%s[/color][/font_size]" % [title, (NEON_DIM if _neon else GauntletUI.TEXT_DIM).lightened(0.25).to_html(false), s]


## A move card shows its uses left as pips (or a thin bar for many uses) under the name.
func _uses_meta(b: Button, left: int, most: int) -> void:
	if left >= 0 and most > 0 and not state.training:
		b.set_meta("uses_k", clampf(float(left) / float(most), 0.0, 1.0))
		b.set_meta("uses_max", most)


func _show_guard() -> void:
	mode = "guard"
	_clear_menu()
	_msg.text = ""
	_side_info.visible = true
	var buttons: Array = []
	var opts := BattleEngine.guard_options(state)
	var cols := [Color("3c88e8"), Color("40c8d0"), Color("e8a040")]
	for i in opts.size():
		var o: Dictionary = opts[i]
		var b := _button(_guard_label(o), _slot(i).position, _slot(i).size, _do_action.bind({"kind": "guard", "style": str(o["style"])}), bool(o["enabled"]), "card", cols[i % 3])
		b.focus_entered.connect(_show_special_info.bind(o))
		_menu_area.add_child(b)
		buttons.append(b)
	_grid(buttons, 2)
	var back := _add_menu_back(buttons, 2)
	var first := _focus_first(buttons)
	_show_special_info(opts[buttons.find(first)] if first != null else opts[0])
	if first == null:
		back.grab_focus()


## A locked guard button says why, since the keyboard can't focus it: "DODGE  Lv8", "BLOCK  rest", "DODGE  too slow".
func _guard_label(o: Dictionary) -> String:
	var r := str(o["reason"])
	if r == "":
		return str(o["name"])
	if r.contains("unlocks at level"):
		return "%s  Lv%d" % [o["name"], Progression.guard_level(str(o["style"]))]
	if r.begins_with("Too slow"):
		return "%s  too slow" % o["name"]
	return "%s  rest" % o["name"]


func _show_special(focus_id: String = "") -> void:
	mode = "special"
	_clear_menu()
	_msg.text = ""
	_side_info.visible = true
	var buttons: Array = []
	var opts := BattleEngine.special_options(state)
	var columns := 2 if opts.size() > 2 else 1
	for i in opts.size():
		var o: Dictionary = opts[i]
		var id := str(o["id"])
		var cb := _do_action.bind({"kind": id})
		if id == "transform":
			cb = _pick_transform
		elif id == "batmobile":
			cb = _show_batmobile
		elif id == "jutsu":
			cb = _show_jutsu
		elif id == "scan":
			cb = _show_scan
		elif id == "teamup":
			cb = _show_teamup
		elif id == "arts":
			cb = _show_arts
		elif id == "rewind":
			cb = _do_rewind
		var r := _special_slot(i, opts.size(), columns)
		var b := _button(str(o["name"]), r.position, r.size, cb, bool(o["enabled"]), "card", Color("a050e0"))
		b.set_meta("special_id", id)
		if id in BattleEngine.SPECIALS or id == "arts":
			b.set_meta("special_icon", GauntletUI.icon_texture("special_" + id))
		b.focus_entered.connect(_show_special_info.bind(o))
		_menu_area.add_child(b)
		buttons.append(b)
	_grid(buttons, columns)
	var back := _add_menu_back(buttons, columns)
	var focused := false
	for b: Button in buttons:
		if not b.disabled and str(b.get_meta("special_id")) == focus_id:
			b.grab_focus()
			focused = true
			break
	if not focused and _focus_first(buttons) == null:
		back.grab_focus()
	# A locked first card (usually TRANSFORM) keeps its reason on show, so the
	# player learns why it is grey before the cursor moves anywhere.
	if not focused and not opts.is_empty() and not bool(opts[0]["enabled"]):
		_show_special_info(opts[0])


## SPECIAL can list up to 7 things (TRANSFORM, JUTSU, SPECIAL MOVES, SCAN, ULTIMATE, TEAM-UP, REWIND). The normal
## 2x2 cards fit four; with more, the rows get slimmer so every option stays on screen.
func _special_slot(i: int, n: int, columns: int) -> Rect2:
	if n <= 4:
		return _slot(i if columns == 2 else i * 2)
	if n <= 6:
		return Rect2(16 + (i % 2) * 178, 289 + (i / 2) * 21, 172, 20)
	return Rect2(16 + (i % 2) * 178, 288 + (i / 2) * 16, 172, 15)


func _show_teamup() -> void:
	mode = "teamup"
	_team_panel("Choose a TEAM-UP partner.", BattleEngine.teamup_options(state),
		func(option: Dictionary): return _do_action.bind({"kind": "teamup", "to": int(option["index"])}), true)


func _show_scan() -> void:
	var e: Dictionary = BattleEngine.scan(state)[0]
	if e["type"] != "scan":
		return
	_scan = e
	if story:
		Story.note_seen(main.get("progress")["story"], state.get_by_uid(e["uid"]).def.id)
	_show_main()
	_toggle_overlay("scan")
	var close := _button("Close", Vector2(495, 283), Vector2(100, 28), _close_overlay)
	_overlay.add_child(close)
	close.grab_focus()


func _show_batmobile() -> void:
	_show_extra_moves("batmobile")


func _show_jutsu() -> void:
	_show_extra_moves("jutsu")


func _show_extra_moves(group: String) -> void:
	mode = group
	_clear_menu()
	_msg.text = ""
	_move_layout()
	_side_info.text = "Deploy the Batmobile for one attack.\nBatman stays your fighter." if group == "batmobile" else "Signature jutsu. Uses separate PP."
	var buttons: Array = []
	var opts := BattleEngine.special_move_options(state)
	for i in opts.size():
		var o: Dictionary = opts[i]
		var m: MoveDef = o["move"]
		var r := _slot(i)
		var status := "UNL." if state.training else ("%d/%d PP" % [int(o["pp"]), m.pp] if bool(o["unlocked"]) else "Lv%d" % int(o["level"]))
		var b := _button(m.name, r.position, r.size, _do_action.bind({"kind": "special_move", "move": m.id}), bool(o["enabled"]), "card", Stones.color(m.stone), status)
		b.set_meta("move_id", m.id)
		if bool(o["unlocked"]):
			_uses_meta(b, int(o["pp"]), m.pp)
		b.tooltip_text = m.full_name + "\n" + m.description
		b.focus_entered.connect(_show_extra_move_info.bind(o))
		b.mouse_entered.connect(_show_extra_move_info.bind(o))
		_menu_area.add_child(b)
		buttons.append(b)
	_grid(buttons, 2)
	var back := _add_menu_back(buttons, 2)
	if _focus_first(buttons) == null:
		back.grab_focus()


## SPECIAL -> SPECIAL MOVES: the hero's deadly signature attacks, 1 use each (in Story, only healing refills them).
func _show_arts() -> void:
	mode = "arts"
	_clear_menu()
	_msg.text = ""
	_move_layout()
	_side_info.text = "Deadly signature attacks.\n" + ("1 use each. Healing your team gives it back." if state.pp_carries else "Each one works once per battle.")
	var buttons: Array = []
	var opts := BattleEngine.art_options(state)
	for i in opts.size():
		var o: Dictionary = opts[i]
		var m: MoveDef = o["move"]
		var r := _slot(i)
		var status := "UNL." if state.training else (("%d/%d PP" % [int(o["pp"]), m.pp]) if bool(o["unlocked"]) else "Lv%d" % int(o["level"]))
		var b := _button(m.name, r.position, r.size, _do_action.bind({"kind": "art", "move": m.id}), bool(o["enabled"]), "card", Stones.color(m.stone), status)
		b.set_meta("move_id", m.id)
		if bool(o["unlocked"]):
			_uses_meta(b, int(o["pp"]), m.pp)
		b.tooltip_text = m.full_name + "\n" + m.description
		b.focus_entered.connect(_show_art_info.bind(o))
		b.mouse_entered.connect(_show_art_info.bind(o))
		_menu_area.add_child(b)
		buttons.append(b)
	_grid(buttons, 2)
	var back := _add_menu_back(buttons, 2)
	if _focus_first(buttons) == null:
		back.grab_focus()


func _show_art_info(o: Dictionary) -> void:
	_show_extra_move_info(o)


## SPECIAL MOVES, JUTSU, the Batmobile: the same chip row and one short line as FIGHT (or why it is locked).
func _show_extra_move_info(o: Dictionary) -> void:
	var m: MoveDef = o["move"]
	_set_move_head(m, "Unlimited" if state.training else "%d/%d" % [int(o.get("pp", 0)), m.pp])
	if not str(o["reason"]).is_empty():
		_side_info.text = "[font_size=11][color=#ff8a7a]%s[/color][/font_size]" % _short_line(str(o["reason"]))
	else:
		_side_info.text = _desc_bbcode(_short_line(m.description, 84 - m.full_name.length() if m.full_name != m.name else 84), m)



func _show_special_info(o: Dictionary) -> void:
	var reason := str(o["reason"])
	var t := ""
	if reason != "":
		t = "[color=#ff8a7a]%s[/color]\n" % reason
	if str(o.get("id", "")) == "transform" and not state.training:
		var fighter := state.fighter(0)
		if reason == "" and fighter.def.transform_name != "":
			t += "Becomes %s.\n" % fighter.def.transform_name
		var cost := BattleEngine.transform_cost_now(state, fighter)
		t += ("Free this time. " if cost == 0 else "Costs %d HP. " % cost) + "ATK ×1.5%s." % BattleEngine.form_perk_text(state.content, fighter.def.id)
		if reason == "":
			t += "\nOnce per battle."
	else:
		t += str(o["info"])
	_side_info.text = t


func _show_items(focus_label: String = "") -> void:
	if state.training:
		mode = "items"
		_clear_menu()
		_msg.text = "No items needed in Training."
		_add_menu_back().grab_focus()
		return
	var pocket := _bag_pocket
	if focus_label == "Infinity Stones":
		pocket = 1
	elif focus_label != "":
		pocket = 0
	elif pocket < 0:
		pocket = 1 if _stones_shown() else 0
	_show_bag(pocket, focus_label)


## The Infinity Stones show in a wild battle, a spar and against a Pagoda guardian (to say why they can't catch).
func _stones_shown() -> bool:
	return (state.wild != "" or state.guardian or BattleEngine.is_route1_spar(state)) and not state.stones.is_empty()


## The bag (ITEMS): pocket tabs on top (Left / Right moves between them), the pocket's things below, what the one
## you're on does in the panel at the bottom right. Supplies open their target menu; a Stone is thrown at once.
func _show_bag(pocket: int, focus_label := "") -> void:
	_bag_pocket = clampi(pocket, 0, BAG_POCKETS.size() - 1)
	mode = "stones" if _bag_pocket == 1 else "items"
	_clear_menu()
	_bag_open = true
	for card in _info:
		(card["node"] as Control).hide()   # the bag covers the HP cards (like the team panel)
	_side_info.visible = true
	_msg.text = ""
	var tabs: Array = []
	for i in BAG_POCKETS.size():
		var tr := Rect2(BAG_PANEL.position.x + 46 + i * 182, 44, 170, 24)
		var t := _button(BAG_POCKETS[i], tr.position, tr.size, _show_bag.bind(i), true, "wide")
		t.set_meta("tab_on", i == _bag_pocket)
		t.set_meta("pocket", i)
		t.focus_entered.connect(func():
			if _bag_open and _bag_pocket != i:
				_show_bag.call_deferred(i, "#tab"))
		_menu_area.add_child(t)
		tabs.append(t)
	for i in tabs.size():
		var t: Button = tabs[i]
		t.focus_neighbor_left = t.get_path_to(tabs[i - 1]) if i > 0 else NodePath(".")
		t.focus_neighbor_right = t.get_path_to(tabs[i + 1]) if i < tabs.size() - 1 else NodePath(".")
		t.focus_neighbor_top = NodePath(".")
	var rows: Array = []
	match _bag_pocket:
		0:
			for o: Dictionary in BattleEngine.item_options(state):
				var it: ItemDef = o["item"]
				var b := _bag_row(rows.size(), "%s x%d" % [it.name, int(o["count"])], _show_item_target.bind(it.id), true, "card", GauntletUI.GOLD, "x%d" % int(o["count"]))
				var icon := it.kind
				if it.restore_all or it.kind in ["cure", "tonic"]:
					icon = "item_" + it.id
				elif it.kind == "heal":
					icon = "heal" if it.amount < 50 else "big_heal"
				b.set_meta("icon", icon)
				b.set_meta("label", it.name)
				b.focus_entered.connect(func(): _side_info.text = "[b]%s[/b]\n%s" % [it.name, it.description])
				rows.append(b)
			if rows.is_empty():
				_side_info.text = "Your Supplies pocket is empty.\nPotions and tonics you pick up go here."
		1:
			if state.stones.is_empty():
				_side_info.text = "No Stones yet. The gauntlet's Stones come with your first partner."
			for st: String in STONE_ORDER:
				if not state.stones.has(st):
					continue
				var used := state.stones_used.has(st)
				# The Stone that matches a wild hero's own Stone says so on its row (playtest review: show the best
				# choice where the choice is made, not only after the throw).
				var matching := _is_matching_stone(st)
				var b := _bag_row(rows.size(), Stones.display_name(st).to_upper(), _throw_stone.bind(st), not used, "stone", Stones.color(st), "used" if used else ("match" if matching else ""))
				b.set_meta("matching", matching)
				b.set_meta("stone", st)
				if state.awake_stones.has(st):
					var mark := Label.new()
					mark.text = "✦"
					mark.position = Vector2(b.size.x - 15, 0)
					mark.add_theme_font_size_override("font_size", 10)
					mark.add_theme_color_override("font_color", Stones.color(st).lightened(0.45))
					mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
					b.accessibility_name = "%s Stone, awake" % Stones.display_name(st)
					b.tooltip_text = "Awake Stone"
					b.add_child(mark)
				b.focus_entered.connect(_show_stone_info.bind(st))
				rows.append(b)
			if not rows.is_empty() and rows.all(func(b: Button) -> bool: return b.disabled):
				_side_info.text = "Every Stone has been used. They recharge after this battle."
		2:
			for key: Array in [["The Gauntlet", "A gold gauntlet with six sockets for the heroes who trust you."], ["Town Map", "See where you are and where the Journal's next step leads."]]:
				var b := _bag_row(rows.size(), str(key[0]), _key_item_note.bind(str(key[0]), str(key[1])), true, "card", GauntletUI.GOLD_HI, "Key")
				if key[0] == "Town Map":
					b.set_meta("icon", "item_town_map")
				b.focus_entered.connect(func(): _side_info.text = "[b]%s[/b]\n%s" % [key[0], key[1]])
				rows.append(b)
	for b: Button in rows:
		_menu_area.add_child(b)
	_grid(rows, 2)
	for i in rows.size():
		var b: Button = rows[i]
		if i < 2 and not b.disabled:
			b.focus_neighbor_top = b.get_path_to(tabs[_bag_pocket])
	var first: Button = _focus_first(rows) if not rows.is_empty() else null
	if first != null:
		(tabs[_bag_pocket] as Button).focus_neighbor_bottom = (tabs[_bag_pocket] as Button).get_path_to(first)
	var back := _add_menu_back(rows, 2)
	# Back lives inside the bag panel (bottom right, beside the key hint) instead of hanging off the corner of
	# the bottom plate, so the item's description gets the whole info box.
	back.position = Vector2(BAG_PANEL.end.x - back.size.x - 14, BAG_PANEL.end.y - back.size.y - 8)
	_side_info.size.x = RIGHT.size.x - 20
	if first == null:
		(tabs[_bag_pocket] as Button).focus_neighbor_bottom = (tabs[_bag_pocket] as Button).get_path_to(back)
	if focus_label == "#tab" or first == null:
		(tabs[_bag_pocket] as Button).grab_focus()
		if first == null and _side_info.text == "":
			_side_info.text = "Key items can't be used in battle." if _bag_pocket == 2 else ""
		return
	for b: Button in rows:
		if not b.disabled and (str(b.get_meta("label", b.text)) == focus_label or str(b.get_meta("stone", "")) == focus_label):
			b.grab_focus()
			return
	first.grab_focus()


## One row of the open pocket: two columns of up to six rows under the tabs.
func _bag_row(i: int, text: String, cb: Callable, enabled: bool, style: String, col: Color, sub: String) -> Button:
	var r := Rect2(BAG_PANEL.position.x + 30 + (i % 2) * 282, 82 + (i / 2) * 28, 270, 25)
	return _button(text, r.position, r.size, cb, enabled, style, col, sub)


## A Stone from the STONES pocket: thrown at once, or the reason it can't be (a guardian, a trainer's hero).
func _throw_stone(st: String) -> void:
	if state.guardian:
		_refuse_guardian_stone()
		return
	var problem := BattleEngine.catch_problem(state, st)
	if problem != "" and not BattleEngine.is_route1_spar(state):
		_side_info.text = "[color=#ff8a7a]%s[/color]" % problem
		if main != null:
			main.call("sfx", "error")
		return
	_do_action({"kind": "catch", "stone": st})


func _key_item_note(name: String, about: String) -> void:
	_side_info.text = "[b]%s[/b]\n%s\n[color=#ffcf88]Key items can't be used in battle.[/color]" % [name, about]
	if main != null:
		main.call("sfx", "error")


func _show_item_target(item_id: String) -> void:
	var it := content.get_item(item_id)
	var opts := BattleEngine.item_targets(state, item_id)
	_item_return_focus = it.name
	if it.kind == "heal" and not opts.any(func(o: Dictionary) -> bool: return bool(o["enabled"])):
		var all_full := opts.all(func(o: Dictionary) -> bool: return str(o["reason"]) == "HP is full")
		_side_info.text = "[color=#ffcf88]%s[/color]" % ("Everyone is already at full HP." if all_full else "No ally can use this Potion.")
		return
	if it.kind == "cure" and not opts.any(func(o: Dictionary) -> bool: return bool(o["enabled"])):
		_side_info.text = "[color=#ffcf88]No one on your team needs the %s.[/color]" % it.name
		return
	if it.kind == "restore_uses":
		var me := state.fighter(0)
		var o: Dictionary = opts[me.index]
		if not bool(o["enabled"]):
			await _say("Can't use %s on %s (%s)." % [it.name, me.def.name, o["reason"]])
			_show_items(_item_return_focus)
			return
		if me.special_moves.is_empty():
			_show_item_move(item_id, me.index)
		else:
			_show_item_move_type(item_id, me.index)
		return
	mode = "item_target"
	_team_panel("Use %s on who?" % it.name, opts, func(o: Dictionary): return _do_action.bind({"kind": "item", "item": item_id, "target": int(o["index"])}), true)


func _show_item_move_type(item_id: String, target: int) -> void:
	_item_refill_id = item_id
	mode = "item_move_type"
	_clear_menu()
	_msg.text = ""
	_side_info.visible = true
	_side_info.text = "Which type of move should Ether refill?"
	var f: Fighter = state.teams[0][target]
	var buttons: Array = []
	for i in 2:
		var deploy := i == 1
		var ids: Array[String] = f.special_moves if deploy else f.moves
		var available := ids.any(func(mid: String) -> bool: return BattleEngine.ether_can_refill(f, mid) and int(f.pp[mid]) < content.get_move(mid).pp)
		var r := _slot(i * 2)
		var label := ("BATMOBILE" if f.def.special_group == "batmobile" else "JUTSU") if deploy else "REGULAR MOVES"
		var b := _button(label, r.position, r.size, _show_item_move.bind(item_id, target, deploy), available)
		b.set_meta("refill_type", label)
		_menu_area.add_child(b)
		buttons.append(b)
	_grid(buttons, 1)
	var back := _add_menu_back(buttons)
	if _focus_first(buttons) == null:
		back.grab_focus()


func _show_item_move(item_id: String, target: int, deploy: bool = false) -> void:
	mode = "item_move"
	_clear_menu()
	_msg.text = ""
	_move_layout()
	_side_info.text = "Refill which move?"
	var f: Fighter = state.teams[0][target]
	var buttons: Array = []
	var ids: Array[String] = f.special_moves if deploy else f.moves
	for i in ids.size():
		var m := content.get_move(ids[i])
		var left := int(f.pp[m.id])
		var r := _slot(i)
		var b := _button(m.name, r.position, r.size,
			_do_action.bind({"kind": "item", "item": item_id, "target": target, "move": m.id}), left < m.pp and BattleEngine.ether_can_refill(f, m.id), "card", Stones.color(m.stone), "%d/%d" % [left, m.pp])
		b.set_meta("label", m.name)
		_uses_meta(b, left, m.pp)
		_menu_area.add_child(b)
		buttons.append(b)
	_grid(buttons, 2)
	var back := _add_menu_back(buttons, 2)
	if _focus_first(buttons) == null:
		back.grab_focus()


## Your team as six Gauntlet slots over the battle. `make_cb(option)` returns what pressing a slot does.
func _team_panel(prompt: String, opts: Array, make_cb: Callable, can_back: bool) -> void:
	_clear_menu()
	_msg.text = prompt
	_team_prompt = "YOUR GAUNTLET"
	for card in _info:
		(card["node"] as Control).hide()
	var buttons: Array = []
	for i in opts.size():
		var o: Dictionary = opts[i]
		var f: Fighter = o["fighter"]
		var r := Rect2(26 + (i % 2) * 298, 44 + (i / 2) * 70, 290, 62)
		var txt := "%s  %s  HP %d/%d" % [f.def.name, Stones.code(f.def.stone), f.hp, f.max_hp]
		if str(o["reason"]) != "":
			txt += "  (%s)" % o["reason"]
		var b := _button(txt, r.position, r.size, make_cb.call(o), bool(o["enabled"]), "slot", Stones.color(f.def.stone), str(o["reason"]))
		# The HUD draws the caption separately from the fixed Team grid.
		b.clip_text = true
		b.set_meta("fighter", f)
		_menu_area.add_child(b)
		b.size = r.size
		buttons.append(b)
	_grid(buttons, 2)
	var first := _focus_first(buttons)
	if can_back:
		var back := _add_menu_back(buttons, 2)
		if first == null:
			back.grab_focus()


func _show_team(forced: bool) -> void:
	mode = "replace" if forced else "team"
	var prompt := "Who will you send out next?" if forced else "Who will switch in?"
	var make_cb := func(o: Dictionary) -> Callable:
		if forced:
			return _do_replace.bind(int(o["index"]))
		return _do_action.bind({"kind": "switch", "to": int(o["index"])})
	_team_panel(prompt, BattleEngine.team_options(state), make_cb, not forced)
	if forced and BattleEngine.rewind_problem(state) == "":
		# your hero just went down: REWIND can still undo the turn that knocked them out
		var r := Rect2(RIGHT.end.x - 150, RIGHT.end.y - 26, 146, 24)
		var rw := _button("REWIND the last turn", r.position, r.size, _do_rewind, true, "wide")
		rw.set_meta("special_id", "rewind")
		_menu_area.add_child(rw)
		for c in _menu_area.get_children():
			if c is Button and c != rw and not (c as Button).disabled:
				(c as Button).focus_neighbor_bottom = rw.get_path()
				if rw.focus_neighbor_top == NodePath(""):
					rw.focus_neighbor_top = (c as Button).get_path()


func _training_or_yield() -> void:
	if BattleEngine.is_storm_lesson(state):
		_sfx("error")
		_msg.text = "Nowhere to run. The car is hanging in the sky!"
		return
	if state.training:
		_leave(false)
	else:
		_show_confirm_quit()


func _show_confirm_quit() -> void:
	mode = "confirm_quit"
	_clear_menu()
	var spar := BattleEngine.is_route1_spar(state)
	_msg.text = "End the spar for now?" if spar else ("Run away from this battle?" if story else "Yield and go back to the arena?")
	if _link != null:
		_msg.text = "Give up this battle? %s wins." % _link.friend_name()
	var no := _button("NO, keep fighting", RIGHT.position + Vector2(0, 1), Vector2(RIGHT.size.x, 27), _cancel_menu, true, "wide")
	var yes := _button("YES, stop sparring" if BattleEngine.is_route1_spar(state) else ("YES, run away" if story else "YES, yield"), RIGHT.position + Vector2(0, 31), Vector2(RIGHT.size.x, 27), func(): _leave(true), true, "wide")
	if _link != null:
		yes.text = "YES, give up"
	_menu_area.add_child(no)
	_menu_area.add_child(yes)
	_grid([no, yes], 1)
	no.grab_focus()


func _show_end() -> void:
	mode = "end"
	_clear_menu()
	_popups.clear()
	_msg.visible_ratio = 1.0
	_msg.text = {"victory": "YOU WON!", "defeat": "You lost this time.", "draw": "It's a draw.", "caught": "CAUGHT!", "wild_fled": "The wild Humanmon fled."}.get(state.result, state.result)
	if BattleEngine.is_route1_spar(state):
		_msg.text = "You won the spar!" if state.result == "victory" else "Spar complete."
	var spar := BattleEngine.is_route1_spar(state) or BattleEngine.is_storm_lesson(state)
	if BattleEngine.is_storm_lesson(state):
		_msg.text = "The storm has passed."
	_msg.add_theme_color_override("font_color", GauntletUI.GOLD_HI if spar or state.result == "caught" else (GauntletUI.GOOD if state.result == "victory" else GauntletUI.BAD))
	_msg.add_theme_font_size_override("font_size", 22)
	_end_lock_until = Time.get_ticks_msec() + END_LOCK_MS
	if _link != null:
		var home := _button("Back to your world", RIGHT.position + Vector2(0, 14), Vector2(RIGHT.size.x, 30), func(): if _end_ready(): _leave(false), true, "wide")
		_menu_area.add_child(home)
		home.grab_focus()
		return
	if story:
		var cont := _button("Continue", RIGHT.position + Vector2(0, 14), Vector2(RIGHT.size.x, 30), func(): if _end_ready(): _leave(false), true, "wide")
		_menu_area.add_child(cont)
		cont.grab_focus()
		return
	var again := _button("Fight again", RIGHT.position + Vector2(0, 1), Vector2(RIGHT.size.x, 27), func(): if _end_ready(): main.call("start_battle", party_ids, encounter_id), true, "wide")
	var back := _button("Back to Arena", RIGHT.position + Vector2(0, 31), Vector2(RIGHT.size.x, 27), func(): if _end_ready(): main.call("show_arena"), true, "wide")
	_menu_area.add_child(again)
	_menu_area.add_child(back)
	_grid([again, back], 1)
	again.grab_focus()


func _show_wild_departure() -> void:
	_opponent_fled = true
	(_sprite[1]["root"] as Control).hide()
	(_info[1]["node"] as Control).hide()
	_popups.clear()
	_music_stop()
	_sfx("run_away")


## False for a moment after the end screen appears (see _end_lock_until).
func _end_ready() -> bool:
	return Time.get_ticks_msec() >= _end_lock_until


func _music_stop() -> void:
	if main != null and main.has_method("music"):
		main.call("music", "")


## Leaves the battle: back to town in Story Mode, otherwise back to the arena.
func _leave(fled: bool) -> void:
	if _link != null:
		if fled and state.result == "":
			_busy = true
			_link.quit()   # giving up: the friend wins, and is told
			await _play(await _link.next_events())
			_busy = false
			_after_events()
			return
		main.call("versus_done", _link)
		return
	if bool(options.get("training", false)):
		main.call("show_training_picker")
		return
	if fled and not BattleEngine.is_route1_spar(state):
		_sfx("run_away")
	if story:
		main.call("story_battle_done", state, fled)
	else:
		main.call("show_arena")


# ================================================================== actions

func _do_action(action: Dictionary) -> void:
	if _busy:
		return
	if state.double:
		await _double_choose(action)
		return
	var err := BattleEngine.check_action(state, action)
	if err != "":
		await _say(err)
		_show_main()
		return
	_busy = true
	if _link != null:
		_link.submit(action)
		await _versus_wait()
		return
	var ev := BattleEngine.take_turn(state, action)
	await _play(ev)
	_after_events()


## A friend battle: wait for the friend's pick (if it isn't in yet), then play what both picks did.
func _versus_wait() -> void:
	_busy = true
	if not _link.has_events():
		_clear_menu()
		_msg.visible_ratio = 1.0
		_msg.text = "Waiting for %s..." % _link.friend_name()
	var ev: Array = await _link.next_events()
	await _play(ev)
	_after_events()


## REWIND: the field winds back to the start of the last turn (BattleEngine.use_rewind), then you choose again.
func _do_rewind() -> void:
	if _busy:
		return
	var err := BattleEngine.rewind_problem(state)
	if err != "":
		await _say(err)
		_show_main()
		return
	_busy = true
	var ev := BattleEngine.take_turn(state, {"kind": "rewind"})
	await _play(ev)
	_after_events()


func _do_replace(index: int) -> void:
	if _busy:
		return
	_busy = true
	if _link != null:
		if index < 0 or index >= state.teams[0].size() or not (state.teams[0][index] as Fighter).alive():
			_busy = false
			return
		_link.submit(index)
		await _versus_wait()
		return
	var ev := BattleEngine.choose_replacement(state, index)
	await _play(ev)
	_after_events()


# ================================================================== input + overlays

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("matchup_ref"):
		get_viewport().set_input_as_handled()
		_toggle_overlay("chart")
		return
	if event.is_action_pressed("toggle_log"):
		get_viewport().set_input_as_handled()
		_toggle_overlay("log")
		return
	if _overlay != null:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
			get_viewport().set_input_as_handled()
			_close_overlay()
		return
	if _waiting and (event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		_do_advance()
		return
	if event.is_action_pressed("ui_cancel") and _cancel_menu():
		get_viewport().set_input_as_handled()


func _cancel_menu() -> bool:
	if _busy or _waiting:
		return false
	match mode:
		"main":
			if state != null and state.double and _double_back():
				_sfx("menu_back")
				return true
			return false
		"fight", "team", "confirm_quit", "special", "items", "guard", "target":
			_sfx("menu_back")
			_show_main()
		"teamup":
			_sfx("menu_back")
			_show_special("teamup")
		"transform_fight":
			_sfx("menu_back")
			_show_special("transform")
		"batmobile", "jutsu", "arts":
			_sfx("menu_back")
			_show_special(mode)
		"item_move":
			_sfx("menu_back")
			var me := state.fighter(0)
			if me.special_moves.is_empty():
				_show_items(_item_return_focus)
			else:
				_show_item_move_type(_item_refill_id, me.index)
		"item_target", "item_move_type":
			_sfx("menu_back")
			_show_items(_item_return_focus)
		"stones":
			_sfx("menu_back")
			_show_main()
		"learn_ask", "learn_pick":
			_sfx("menu_back")
			_learn_answer.emit(-1)
		_:
			# A forced replacement or result screen cannot be bypassed.
			return false
	return true


func _input(event: InputEvent) -> void:
	if _overlay_kind == "log" and UIKit.scroll_rich(_log_rich, event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if _overlay != null:
			_close_overlay()
			get_viewport().set_input_as_handled()
		elif _cancel_menu():
			get_viewport().set_input_as_handled()


func _toggle_overlay(kind: String) -> void:
	if _overlay != null:
		var same := _overlay_kind == kind
		_close_overlay()
		if same:
			return
	_overlay_kind = kind
	var layer := DrawLayer.new()
	layer.fn = _draw_overlay
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_close_overlay())
	add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay = layer
	if is_instance_valid(_last_focus) and _last_focus.is_inside_tree():
		_last_focus.release_focus()
	if kind == "log":
		_log_rich = RichTextLabel.new()
		_log_rich.bbcode_enabled = false
		_log_rich.position = Vector2(46, 62)
		_log_rich.size = Vector2(548, 250)
		_log_rich.scroll_active = true
		_log_rich.scroll_following = true
		_log_rich.mouse_filter = Control.MOUSE_FILTER_STOP
		_log_rich.add_theme_font_size_override("normal_font_size", 14)
		_log_rich.add_theme_color_override("default_color", GauntletUI.TEXT)
		_log_rich.text = "\n".join(log_lines)
		layer.add_child(_log_rich)


func _close_overlay() -> void:
	var scanned := _overlay_kind == "scan"
	if _overlay != null:
		_overlay.queue_free()
	_overlay = null
	_overlay_kind = ""
	if scanned:
		_scan.clear()
		_show_main()
		return
	if _last_focus != null and is_instance_valid(_last_focus) and _last_focus.is_inside_tree():
		_last_focus.call_deferred("grab_focus")


# ================================================================== drawing

func _process(delta: float) -> void:
	_t += delta
	_finish_attack_if_ready(delta)
	if _auto_advance_left >= 0.0 and _overlay == null:
		_auto_advance_left = maxf(0.0, _auto_advance_left - delta)
		if _auto_advance_left == 0.0 and not _typing and _attack_side < 0:
			_do_advance()
	var fx_delta := delta * _combat_speed
	for side in _info.size():
		var ui: Dictionary = _info[side]
		if float(ui["ghost_wait"]) > 0.0:
			ui["ghost_wait"] = float(ui["ghost_wait"]) - fx_delta
		elif float(ui["ghost"]) > float(ui["k"]):
			ui["ghost"] = maxf(float(ui["k"]), float(ui["ghost"]) - fx_delta * 0.7)
		var r: Rect2 = ui["rect"]
		var off := (1.0 - _intro) * (-300.0 if ui["player"] else 300.0)
		(ui["node"] as Control).position = r.position + Vector2(off, 0)
		(ui["node"] as Control).visible = _team_prompt == "" and not _bag_open and _overlay == null and (side == 0 or not (_opponent_caught or _opponent_fled or _opponent_beaten))
	for p in _popups:
		p["t"] = float(p["t"]) + fx_delta
	_popups = _popups.filter(func(p): return float(p["t"]) < 1.1)
	for sp in _sparks:
		sp["t"] = float(sp["t"]) + fx_delta
		sp["vel"] = (sp["vel"] as Vector2) * maxf(0.0, 1.0 - fx_delta * 2.2) + Vector2(0, 60.0 * fx_delta)
		sp["pos"] = (sp["pos"] as Vector2) + (sp["vel"] as Vector2) * fx_delta
	_sparks = _sparks.filter(func(sp): return float(sp["t"]) < float(sp["life"]))
	for sh in _shots:
		sh["t"] = float(sh["t"]) + delta
	_shots = _shots.filter(func(sh): return float(sh["t"]) < float(sh["dur"]) + float(sh.get("hold", 0.15)))
	for rg in _rings:
		rg["t"] = float(rg["t"]) + fx_delta
	_rings = _rings.filter(func(rg): return float(rg["t"]) < float(rg["dur"]))
	for sl in _slashes:
		sl["t"] = float(sl["t"]) + fx_delta
	_slashes = _slashes.filter(func(sl): return float(sl["t"]) < float(sl["dur"]))
	for c in _casts:
		c["t"] = float(c["t"]) + delta
	_casts = _casts.filter(func(c): return float(c["t"]) < float(c["dur"]) + 0.2)
	for m in _mfx:
		m["t"] = float(m["t"]) + delta
	_mfx = _mfx.filter(func(m): return float(m["t"]) < MoveChoreo.life(m))
	_flash = maxf(0.0, _flash - fx_delta * 2.5)
	var camera_shift := _shinobi_fx.camera_offset() if _shinobi_fx != null else Vector2.ZERO
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - fx_delta * 30.0)
		var pixel_scale := _canvas_scale()
		camera_shift += (Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake * pixel_scale).round() / pixel_scale
	if position != camera_shift:
		position = camera_shift
	_side_info.modulate.a = _appear(1)
	# the gold cursor glides to the focused button
	var fo := get_viewport().gui_get_focus_owner()
	if fo is Button and fo.get_parent() == _menu_area:
		var target := Rect2(fo.position, fo.size)
		if _cursor.size == Vector2.ZERO or _reduced():
			_cursor = target
		else:
			var k := minf(1.0, delta * 20.0)
			_cursor = Rect2(_cursor.position.lerp(target.position, k), _cursor.size.lerp(target.size, k))
	var neon_main := _neon and mode == "main" and _team_prompt == ""
	if neon_main != _msg_neon:
		_msg_neon = neon_main
		if neon_main:
			_msg.add_theme_font_size_override("font_size", 12)
			_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_msg.size = Vector2(PROMPT_RECT.size.x - 8, PROMPT_RECT.size.y - 8)
		elif _msg.get_theme_font_size("font_size") == 12:
			_msg.add_theme_font_size_override("font_size", 16)
			_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			_msg.size = MSG_RECT.size
	if neon_main:
		_msg.position = PROMPT_RECT.position + Vector2(4, 4 - (1.0 - _intro) * 60.0)
	else:
		_msg.position = MSG_RECT.position + Vector2(0, (1.0 - _intro) * 120.0)
	queue_redraw()
	_hud.queue_redraw()
	if _overlay != null:
		_overlay.queue_redraw()


## Behind the sprites: the painted background and the two platforms.
func _draw() -> void:
	var off := -position
	if _bg != null and background == STORM_BG and not _reduced():
		# the ropeway car swings in the storm: the whole sky rocks gently behind the fighters
		draw_set_transform(off + Vector2(320, 180), sin(_t * 1.1) * 0.014 + sin(_t * 2.7) * 0.004, Vector2(1.07, 1.07))
		draw_texture_rect(_bg, Rect2(Vector2(-324, -184), Vector2(648, 368)), false)
		draw_set_transform(Vector2.ZERO)
		var fl := fposmod(_t, 7.3)
		if fl < 0.12 or (fl > 0.22 and fl < 0.3):
			draw_rect(Rect2(off, Vector2(640, 360)), Color(0.75, 0.9, 1.0, 0.12))   # far lightning behind the clouds
	elif _bg != null:
		draw_texture_rect(_bg, Rect2(off + Vector2(-4, -4), Vector2(648, 368)), false)
	else:
		draw_rect(Rect2(off, Vector2(640, 360)), Color("6a9ad0"))
	if _ult_a > 0.0 and _ult_bg != null:
		draw_texture_rect(_ult_bg, Rect2(off, Vector2(640, 360)), false, Color(1, 1, 1, _ult_a))
		draw_rect(Rect2(off, Vector2(640, 360)), Color(0.03, 0.02, 0.08, 0.22 * _ult_a))   # keeps the fighters readable
	if _neon:
		# night glass: the scene darkened, a navy glow from the bottom
		draw_shade(self, off, Color(0.02, 0.02, 0.09, 0.45), 200.0, 14.0, 8, Color(0.03, 0.02, 0.12, 0.07))
		if state != null and state.double:
			for side in 2:
				for sp: Dictionary in _slot_sp[side]:
					_neon_platform(_feet(sp), 66.0, Stones.color(str(sp["stone"])) if str(sp["stone"]) != "" else NEON_CYAN)
		else:
			_neon_platform(Vector2(_enemy_home.x + ENEMY_SIZE * 0.5, _ground_y - 4), 84.0, Stones.color(str(_info[1]["stone"])) if _info.size() > 1 else NEON_PINK)
			_neon_platform(Vector2(_player_home.x + PLAYER_SIZE * 0.5, _ground_y - 4), 84.0, Stones.color(str(_info[0]["stone"])) if _info.size() > 0 else NEON_CYAN)
	else:
		# soft vignette and a darker band behind the bottom plate
		draw_shade(self, off, Color(0.05, 0.04, 0.12, 0.10), 230.0, 8.0, 6, Color(0.04, 0.03, 0.10, 0.05))
		if state != null and state.double:
			for side in 2:
				for sp: Dictionary in _slot_sp[side]:
					_platform(_feet(sp), Vector2(80, 17))
		else:
			_platform(Vector2(_enemy_home.x + ENEMY_SIZE * 0.5, _ground_y - 4), Vector2(100, 21))
			_platform(Vector2(_player_home.x + PLAYER_SIZE * 0.5, _ground_y - 4), Vector2(100, 21))
	_draw_auras(self, "back")
	for sp: Dictionary in (_slot_sp[0] + _slot_sp[1] if state != null and state.double else _sprite):
		if bool(sp["fallback"]) and (sp["root"] as Control).modulate.a > 0.01:
			var c: Vector2 = (sp["root"] as Control).position + Vector2(float(sp["size"]) * 0.5, float(sp["size"]) * 0.55)
			GauntletUI.gem(self, c, float(sp["size"]) * 0.28, Stones.color(str(sp["stone"])), 0.6, _t, (sp["root"] as Control).modulate.a)


## The whole-screen tint (`tint`) with the darker band behind the bottom plate over it: `count` see-through
## strips that all reach the bottom, the first at `top`, each next one `step` lower. Painted as one layer of
## side-by-side strips whose colour is what the stacked strips over the tint give (1 - (1 - a)^k), so every
## pixel is blended once instead of up to count + 1 times.
static func draw_shade(ci: CanvasItem, off: Vector2, tint: Color, top: float, step: float, count: int, band: Color) -> void:
	ci.draw_rect(Rect2(off, Vector2(640, top)), tint)
	for k in range(1, count + 1):
		var y0 := top + (k - 1) * step
		var y1 := top + k * step if k < count else 360.0
		var ab := 1.0 - pow(1.0 - band.a, k)
		var a := 1.0 - (1.0 - tint.a) * (1.0 - ab)
		var rgb := (Color(band.r, band.g, band.b) * ab + Color(tint.r, tint.g, tint.b) * tint.a * (1.0 - ab)) / a
		ci.draw_rect(Rect2(off + Vector2(0, y0), Vector2(640, y1 - y0)), Color(rgb.r, rgb.g, rgb.b, a))


## Neon theme: a glowing ring on the ground in the fighter's Stone colour.
## Where a fighter's feet are (double battles draw a platform under each of the four).
func _feet(sp: Dictionary) -> Vector2:
	return (sp["home"] as Vector2) + Vector2(float(sp["size"]) * 0.5, float(sp["size"]) - 6.0)


func _neon_platform(c: Vector2, rx: float, col: Color) -> void:
	var b := ShapeBatch.new()   # one draw call for the whole ring
	b.set_transform(c, 0.0, Vector2(1.0, 0.22))
	b.circle(Vector2(0, 10), rx + 10, Color(0, 0, 0, 0.35))
	b.circle(Vector2.ZERO, rx, Color(col.darkened(0.7), 0.55))
	b.arc(Vector2.ZERO, rx + 6, 0, TAU, 64, Color(col, 0.22 + 0.08 * sin(_t * 2.0)), 8.0)
	b.arc(Vector2.ZERO, rx, 0, TAU, 64, Color(col.lightened(0.2), 0.9), 4.0)
	b.arc(Vector2.ZERO, rx * 0.62, 0, TAU, 48, Color(col, 0.3), 2.0)
	b.flush(self)


func _platform(c: Vector2, r: Vector2) -> void:
	var b := ShapeBatch.new()   # one draw call for the whole platform
	b.set_transform(c, 0.0, Vector2(1.0, r.y / r.x))
	b.circle(Vector2(0, 6), r.x + 4, Color(0, 0, 0, 0.28))
	b.circle(Vector2.ZERO, r.x, Color("7a6a58"))
	b.circle(Vector2(0, -3), r.x - 6, Color("a89478"))
	b.circle(Vector2(-r.x * 0.15, -8), r.x * 0.55, Color(1, 1, 1, 0.08))
	b.arc(Vector2.ZERO, r.x, 0, TAU, 48, Color("4a3e34"), 3.0)
	b.flush(self)


## In front of the sprites: the cards, the bottom plate, the menus, damage numbers and the flash.
func _draw_hud(ci: Control) -> void:
	if _warden_charge and _overlay == null and _team_prompt == "":
		var r := Rect2(450, 65, 154, 26)
		ci.draw_rect(r, Color("222037"))
		ci.draw_rect(r, Color("c695ed"), false, 1.0)
		var icon := Rect2(453, 68, 20, 20)
		if _reduced() and _warden_glyph != null:
			ci.draw_texture_rect(_warden_glyph, icon, false)
		elif _warden_ring != null:
			var frame := posmod(int(_t * 7.0), 6)
			ci.draw_texture_rect_region(_warden_ring, icon, Rect2(frame * 96, 0, 96, 96))
		else:
			ci.draw_arc(icon.get_center(), 7.0, 0.0, TAU, 14, Color("d5a5fa"), 1.0)
		GauntletUI.text(ci, Vector2(475, 82), "CHARGING: GUARD", 11, Color("f5dbff"))
	var drop := (1.0 - _intro) * 120.0
	for side in 2:
		_draw_card(ci, side)
	if state != null and state.double:
		_draw_double_cards(ci)
	if state != null and state.training:
		GauntletUI.ribbon(ci, Rect2(263, 8, 114, 22), "TRAINING", 11)
	var right := Rect2(RIGHT.position + Vector2(0, drop), RIGHT.size)
	var neon_main := _neon and mode == "main" and _team_prompt == ""
	if neon_main:
		_draw_ring(ci)
	elif _neon:
		var plate_n := Rect2(PLATE.position + Vector2(0, drop), PLATE.size)
		_neon_box(ci, plate_n, Color(NEON_CYAN, 0.55), 14, 0.22)
		if _side_info.visible:
			_neon_box(ci, right, Color(1, 1, 1, 0.10), 8, 0.0, Color(0, 0, 0, 0.28))
	else:
		# the bottom plate
		var plate := Rect2(PLATE.position + Vector2(0, drop), PLATE.size)
		GauntletUI.plate(ci, plate)
		GauntletUI.sweep(ci, plate.grow(-4), _t, 6.0)
		if _side_info.visible:
			_inset(ci, right)
		elif mode in ["main"]:
			_inset(ci, right.grow(2))
	# an arrow when a message is waiting
	if _waiting and not _typing and _auto_advance_left < 0.0:
		var ap := Vector2(MSG_RECT.end.x - 6, MSG_RECT.end.y - 8 + drop + 2.0 * sin(_t * 6.0))
		ci.draw_colored_polygon(PackedVector2Array([ap, ap + Vector2(-6, -7), ap + Vector2(6, -7)]), NEON_CYAN if _neon else GauntletUI.GOLD_HI)
	# the team panel (TEAM, picking a potion target, or choosing who goes next)
	if _team_prompt != "":
		var tp := Rect2(14, 10, 612, 248)
		if _neon:
			_neon_box(ci, tp, Color(NEON_CYAN, 0.7), 16, 0.3)
			GauntletUI.text(ci, Vector2(14, 33), _team_prompt, 14, NEON_CYAN, HORIZONTAL_ALIGNMENT_CENTER, 612)
		else:
			GauntletUI.plate(ci, tp)
			GauntletUI.ribbon(ci, Rect2(220, 14, 200, 24), _team_prompt, 14)
	if _bag_open:
		if _neon:
			_neon_box(ci, BAG_PANEL, Color(NEON_CYAN, 0.7), 16, 0.3)
			GauntletUI.text(ci, Vector2(14, 33), "BAG", 14, NEON_CYAN, HORIZONTAL_ALIGNMENT_CENTER, 612)
		else:
			GauntletUI.plate(ci, BAG_PANEL)
			GauntletUI.ribbon(ci, Rect2(260, 14, 120, 24), "BAG", 14)
		GauntletUI.text(ci, Vector2(BAG_PANEL.position.x, BAG_PANEL.end.y - 14), "Left / Right on the tabs: pocket     Esc: close the bag", 10, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, BAG_PANEL.size.x)
	# the buttons
	_draw_move_head(ci, right)
	var fo := get_viewport().gui_get_focus_owner()
	var n := 0
	for b in _menu_area.get_children():
		if b is Button:
			var k := _appear(n)
			n += 1
			if k < 1.0:
				ci.draw_set_transform(Vector2(0, (1.0 - k) * 7.0))
			_draw_button(ci, b as Button, b == fo)
			if k < 1.0:
				ci.draw_set_transform(Vector2.ZERO)
	_draw_learn_card(ci)
	_draw_coach_arrow(ci)
	_draw_stat_box(ci)
	# damage numbers
	for p in _popups:
		var k := float(p["t"])
		var a := clampf(1.6 - k * 1.6, 0.0, 1.0)
		var pos: Vector2 = p["pos"] as Vector2
		if not bool(p.get("still", false)):
			pos += Vector2(0, -34.0 * k - 10.0 * sin(minf(k * 6.0, PI)))
		var big := bool(p["big"])
		var col := Color("7fe08f") if bool(p.get("heal", false)) else (Color("ffd23a") if big else Color.WHITE)
		if bool(p.get("weak", false)):
			col = Color("b8bccc")
		var sz := 26 if big else 20
		if not bool(p.get("still", false)):
			sz = int(round(sz * (1.0 + 0.45 * clampf(1.0 - k * 7.0, 0.0, 1.0))))   # pops in big, then settles
		if bool(p.get("crit", false)):
			col = Color("ff7a3d")
			sz = 14
		var pw := float(p.get("w", 120))   # a form's title is wider than a number
		for o in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2)]:
			ci.draw_string(GauntletUI.font(), pos + o + Vector2(-pw * 0.5, 0), str(p["text"]), HORIZONTAL_ALIGNMENT_CENTER, pw, sz, Color(0.1, 0.05, 0.1, a))
		ci.draw_string(GauntletUI.font(), pos + Vector2(-pw * 0.5, 0), str(p["text"]), HORIZONTAL_ALIGNMENT_CENTER, pw, sz, Color(col, a))
	_draw_auras(ci, "front")
	for c in _casts:
		AttackStaging.draw_cast(ci, c)
	for m in _mfx:
		MoveChoreo.draw_fx(ci, m)
	for rg in _rings:
		AttackStaging.draw_ring(ci, rg)
	for sl in _slashes:
		AttackStaging.draw_slash(ci, sl)
	for sh in _shots:
		AttackStaging.draw_shot(ci, sh)
	for sp in _sparks:
		var a2 := clampf(1.0 - float(sp["t"]) / float(sp["life"]), 0.0, 1.0)
		var p2: Vector2 = sp["pos"]
		var z := float(sp["size"]) * (0.5 + a2 * 0.5)
		var c2: Color = sp["col"]
		ci.draw_line(p2 + Vector2(-z, 0), p2 + Vector2(z, 0), Color(c2, a2), 2.0)
		ci.draw_line(p2 + Vector2(0, -z), p2 + Vector2(0, z), Color(c2, a2), 2.0)
		ci.draw_circle(p2, z * 0.35, Color(1, 1, 1, a2))
	if _flash > 0.0:
		ci.draw_rect(Rect2(-position, Vector2(640, 360)), Color(1, 1, 1, _flash * 0.6))


func _inset(ci: CanvasItem, r: Rect2) -> void:
	ci.draw_rect(r, Color(0, 0, 0, 0.28))
	ci.draw_rect(r, Color(GauntletUI.GOLD_LO, 0.8), false, 1.0)


func _draw_card(ci: CanvasItem, side: int) -> void:
	var ui: Dictionary = _info[side]
	if not (ui["node"] as Control).visible or state == null:
		return
	var r := Rect2((ui["node"] as Control).position, (ui["rect"] as Rect2).size)
	var stone := str(ui["stone"])
	var scol := Stones.color(stone) if stone != "" else Color.GRAY
	if _neon:
		_neon_box(ci, r, Color(scol.lightened(0.2), 0.8), 12, 0.3)
	else:
		GauntletUI.plate(ci, r)
	GauntletUI.gem(ci, r.position + Vector2(15, 13), 7.0, scol, 0.3, _t)
	if str(ui.get("status", "")) != "":
		var info: Array = STATUS_BADGE[ui["status"]]
		var br := _badge_rect(side)
		br.position += r.position
		ci.draw_rect(br, Color(0.08, 0.05, 0.12, 0.95))
		ci.draw_rect(br.grow(-1.0), Color(info[1], 0.9))
		ci.draw_rect(br, Color(0.1, 0.06, 0.14), false, 1.0)
		GauntletUI.text(ci, br.position + Vector2(0, 11), str(info[0]), 9, Color("1c1f3a"), HORIZONTAL_ALIGNMENT_CENTER, br.size.x)
	var bar := Rect2(r.position + Vector2(28, 24), Vector2(r.size.x - 40, 7))
	GauntletUI.text(ci, r.position + Vector2(10, 31), "HP", 9, NEON_CYAN if _neon else GauntletUI.GOLD)
	if _neon:
		_neon_bar(ci, bar, float(ui["k"]), float(ui["ghost"]))
	else:
		GauntletUI.bar(ci, bar, float(ui["k"]), float(ui["ghost"]))
	var stats: Dictionary = _shown_stages.get(str(_disp_uid[side]), {})
	var badge_x := r.position.x + 84.0
	for stat in ["atk", "def", "spd"]:
		var stage := int(stats.get(stat, 0))
		if stage == 0:
			continue
		var tag := Rect2(badge_x, bar.end.y + 3.0, 22, 11)
		var color := GauntletUI.GOLD_HI if stage > 0 else Color("a0b9d4")
		_inset(ci, tag)
		GauntletUI.text(ci, tag.position + Vector2(0, 8), "%s%s" % [stat.to_upper(), "↑" if stage > 0 else "↓"], 7, color, HORIZONTAL_ALIGNMENT_CENTER, tag.size.x)
		badge_x += 24.0
	# the team: one small gem per Humanmon (dark when knocked out)
	var team: Array = state.teams[side]
	var gy: float = r.position.y + (r.size.y - 9.0 if side == 1 else 41.0)
	for i in team.size():
		var tf: Fighter = team[i]
		var gp := Vector2(r.position.x + 14 + i * 12, gy)
		var alive := int(_disp_hp.get(tf.uid, tf.hp)) > 0
		GauntletUI.gem(ci, gp, 4.0, Stones.color(tf.def.stone) if alive else Color("3a3a48"), 0.0, 0.0)
	if side == 1 and state.wild != "":
		GauntletUI.text(ci, Vector2(r.position.x, r.end.y - 4), "WILD", 10, Color("ff9a6a"), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 12)
	if side == 1 and state.training:
		GauntletUI.text(ci, Vector2(r.position.x, r.end.y - 4), "INFINITE HP", 9, NEON_CYAN if _neon else GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 12)
	if side == 0 and not state.training:
		var active := state.get_by_uid(str(_disp_uid[0]))
		if active != null and BattleEngine.ultimate_enabled(state, active):
			var meter := Rect2(bar.position.x, bar.end.y + 1, bar.size.x, 2)
			var filled := float(_shown_ultimate.get(active.uid, 0)) / BattleEngine.ULTIMATE_MAX
			ci.draw_rect(meter, GauntletUI.GOLD_INK)
			if filled > 0.0:
				ci.draw_rect(Rect2(meter.position, Vector2(meter.size.x * filled, meter.size.y)), GauntletUI.GOLD_HI)
		# XP bar along the bottom of your card
		var f := state.get_by_uid(str(_disp_uid[0]))
		if f != null:
			var xr := Rect2(r.position + Vector2(28, r.size.y - 8), Vector2(r.size.x - 40, 3))
			GauntletUI.text(ci, xr.position + Vector2(-18, 4), "XP", 7, GauntletUI.XP)
			GauntletUI.bar(ci, xr, _xp_k(f), -1.0, GauntletUI.XP)


func _xp_k(f: Fighter) -> float:
	if _xp_show >= 0.0:
		return _xp_show
	if main == null:
		return 0.0
	var prog: Dictionary = main.get("progress")
	var src: Dictionary = prog.get("story", {}) if story else prog
	var rec: Dictionary = (src.get("humanmons", {}) as Dictionary).get(f.def.id, {})
	var lv := Progression.level_of(src, f.def.id)
	if lv >= Progression.MAX_LEVEL:
		return 1.0
	return clampf(float(int(rec.get("xp", 0))) / float(maxi(1, Progression.xp_to_next(lv))), 0.0, 1.0)


func _draw_special_icon(ci: CanvasItem, b: Button, r: Rect2, dim: float) -> bool:
	var tex: Texture2D = b.get_meta("special_icon", null) if b.has_meta("special_icon") else null
	if tex == null:
		return false
	# slim rows (a long SPECIAL list) shrink the 24 px icon to fit
	var side := minf(float(tex.get_height()), r.size.y - 2.0)
	var pos := r.position + Vector2(8 + (tex.get_height() - side) * 0.5, (r.size.y - side) * 0.5)
	ci.draw_texture_rect(tex, Rect2(pos.round(), Vector2(side, side)), false, Color(1, 1, 1, dim))
	return true


func _draw_button(ci: CanvasItem, b: Button, focused: bool) -> void:
	if _neon:
		_draw_button_neon(ci, b, focused)
		return
	var r := Rect2(b.position, b.size)
	var style := str(b.get_meta("style", "card"))
	var col: Color = b.get_meta("color", GauntletUI.GOLD)
	var dim := 0.4 if b.disabled else 1.0
	var pulse := 0.5 + 0.5 * sin(_t * 5.0)
	match style:
		"gem":
			var c := r.position + Vector2(18, r.size.y * 0.5)
			if focused:
				_draw_cursor(ci, 0.18)
			GauntletUI.socket(ci, c, 10.0)
			GauntletUI.gem(ci, c + Vector2(0, -2.0 * pulse if focused else 0.0), 10.0, col, 1.0 if focused else 0.0, _t)
			GauntletUI.text(ci, r.position + Vector2(32, r.size.y * 0.5 + 5), b.text, 12, GauntletUI.GOLD_HI if focused else GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 34)
		"card":
			GauntletUI.card(ci, r, false, dim)
			ci.draw_rect(Rect2(r.position, Vector2(5, r.size.y)), Color(col, dim))
			if focused:
				_draw_cursor(ci, 0.12)
			var label := str(b.get_meta("label", b.text))
			var x := r.position.x + 12
			if _draw_special_icon(ci, b, r, dim):
				x += 24
			elif b.has_meta("icon"):
				GauntletUI.item_icon(ci, r.position + Vector2(20, r.size.y * 0.5 + 2), str(b.get_meta("icon")), 0.75, dim)
				x += 22
			else:
				GauntletUI.gem(ci, r.position + Vector2(18, r.size.y * 0.5), 6.0, col, 0.8 if focused else 0.0, _t, dim)
				x += 14
			GauntletUI.text(ci, Vector2(x, r.position.y + r.size.y * 0.5 + 5), label, 13, GauntletUI.GOLD_HI if focused else GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - (x - r.position.x) - (43 if str(b.get_meta("sub", "")) != "" else 6), dim)
			if not _draw_uses(ci, b, r, dim, col, false):
				var sub := str(b.get_meta("sub", ""))
				if sub != "":
					GauntletUI.text(ci, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 5), sub, 11, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 8, dim)
		"stone":
			GauntletUI.card(ci, r, false, dim)
			if focused:
				_draw_cursor(ci, 0.15)
			var gc := r.position + Vector2(17, r.size.y * 0.5)
			GauntletUI.socket(ci, gc, 9.0, dim)
			if b.disabled:
				GauntletUI.gem(ci, gc, 8.0, Color("3a3a48"), 0.0, 0.0, 1.0)
			else:
				GauntletUI.gem(ci, gc + Vector2(0, -1.5 * pulse if focused else 0.0), 8.0, col, 1.0 if focused else 0.3, _t)
			GauntletUI.text(ci, r.position + Vector2(31, r.size.y * 0.5 + 5), b.text, 12, GauntletUI.GOLD_HI if focused else GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 38, dim)
			var used := str(b.get_meta("sub", ""))
			if used == "match":
				GauntletUI.text(ci, r.position + Vector2(0, r.size.y * 0.5 + 4), "BEST MATCH", 9, Color("7fe08f"), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 8, 1.0)
			elif used != "":
				GauntletUI.text(ci, r.position + Vector2(0, r.size.y - 4), used, 9, Color("ff9a8a"), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 6, 1.0)
		"wide":
			GauntletUI.card(ci, r, bool(b.get_meta("tab_on", false)), 1.0)
			if focused:
				_draw_cursor(ci, 0.15)
			GauntletUI.text(ci, r.position + Vector2(0, r.size.y * 0.5 + 5), b.text, 14, GauntletUI.GOLD_HI if focused else GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		"chip":
			ci.draw_rect(r, Color(0.07, 0.06, 0.13, 0.9))
			ci.draw_rect(r, Color(GauntletUI.GOLD, 0.55 if not focused else 1.0), false, 1.0)
			if focused:
				_draw_cursor(ci, 0.1)
			GauntletUI.text(ci, r.position + Vector2(0, r.size.y * 0.5 + 4), b.text, 10, GauntletUI.GOLD_HI if focused else GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		"slot":
			var f: Fighter = b.get_meta("fighter")
			GauntletUI.card(ci, r, false, dim)
			if focused:
				_draw_cursor(ci, 0.12)
			var c := r.position + Vector2(28, r.size.y * 0.5)
			GauntletUI.socket(ci, c, 13.0, dim)
			GauntletUI.gem(ci, c, 13.0, col if f.hp > 0 else Color("3a3a48"), 1.0 if focused else 0.2, _t, dim)
			GauntletUI.text(ci, r.position + Vector2(52, 22), f.def.name, 14, GauntletUI.GOLD_HI if focused else GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, 150, dim)
			GauntletUI.text(ci, r.position + Vector2(52, 22), "Lv%d" % f.level, 12, GauntletUI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 64, dim)
			GauntletUI.bar(ci, Rect2(r.position + Vector2(52, 32), Vector2(150, 7)), float(f.hp) / float(maxi(1, f.max_hp)), -1.0, Color.TRANSPARENT, dim)
			GauntletUI.text(ci, r.position + Vector2(210, 40), "%d/%d" % [f.hp, f.max_hp], 11, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, dim)
			var why := str(b.get_meta("sub", ""))
			if why != "":
				GauntletUI.text(ci, r.position + Vector2(52, 55), why, 10, Color("ff9a8a"), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 60, 1.0)


# ================================================================== Neon theme drawing

## A rounded glass panel with a glowing edge.
func _neon_box(ci: CanvasItem, r: Rect2, border: Color, radius := 10, glow := 0.35, fill := NEON_BG, width := 1) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	if glow > 0.0:
		sb.shadow_color = Color(border.r, border.g, border.b, glow)
		sb.shadow_size = 6
	ci.draw_style_box(sb, r)


## A rounded HP bar: green, then yellow, then red; a pale ghost shows the HP just lost.
func _neon_bar(ci: CanvasItem, r: Rect2, k: float, ghost: float) -> void:
	_neon_box(ci, r, Color(1, 1, 1, 0.10), 3, 0.0, Color(0, 0, 0.05, 0.75))
	if ghost > k:
		_neon_box(ci, Rect2(r.position, Vector2(maxf(r.size.y, r.size.x * ghost), r.size.y)), Color(0, 0, 0, 0), 3, 0.0, Color(1, 1, 1, 0.45), 0)
	if k <= 0.0:
		return
	var col := Color("3ee0a0") if k > 0.5 else (Color("f0c040") if k > 0.2 else Color("ff5a6a"))
	var w := maxf(r.size.y, r.size.x * k)
	_neon_box(ci, Rect2(r.position, Vector2(w, r.size.y)), col, 3, 0.45, col, 0)
	ci.draw_line(r.position + Vector2(3, 2), r.position + Vector2(w - 3, 2), Color(1, 1, 1, 0.35), 1.0)


## The Neon command ring: a dashed orbit and a glowing core showing the picked command.
func _draw_ring(ci: CanvasItem) -> void:
	var drop := (1.0 - _intro) * 140.0
	var c := RING_C + Vector2(0, drop)
	var n := 48
	for i in n:
		if i % 2 == 1:
			continue
		var a0 := TAU * i / n + _t * 0.15
		var a1 := TAU * (i + 1) / n + _t * 0.15
		ci.draw_line(c + Vector2(cos(a0) * RING_R.x, sin(a0) * RING_R.y), c + Vector2(cos(a1) * RING_R.x, sin(a1) * RING_R.y), Color(NEON_PINK, 0.45), 1.5)
	var fo := get_viewport().gui_get_focus_owner()
	var col := NEON_CYAN
	if fo is Button and fo.get_parent() == _menu_area:
		col = fo.get_meta("color", NEON_CYAN)
	var pulse := 0.5 + 0.5 * sin(_t * 4.0)
	_neon_box(ci, Rect2(c - Vector2(20, 20), Vector2(40, 40)), col, 20, 0.35 + 0.25 * pulse, Color(0.03, 0.04, 0.10, 0.92), 2)
	GauntletUI.gem(ci, c, 9.0, col, pulse, _t)
	# the prompt pill at the top
	var pr := Rect2(PROMPT_RECT.position + Vector2(0, -(1.0 - _intro) * 60.0), PROMPT_RECT.size)
	_neon_box(ci, pr, Color(NEON_CYAN, 0.6), 12, 0.25)


func _draw_button_neon(ci: CanvasItem, b: Button, focused: bool) -> void:
	var r := Rect2(b.position, b.size)
	var style := str(b.get_meta("style", "card"))
	var col: Color = b.get_meta("color", NEON_CYAN)
	var dim := 0.4 if b.disabled else 1.0
	var pulse := 0.5 + 0.5 * sin(_t * 5.0)
	var txt := Color.WHITE if focused else NEON_TEXT
	if style == "ring":
		var rr := r.grow(2.0 + pulse) if focused else r
		var baseline := rr.position + Vector2(0, rr.size.y * 0.5 + 4)
		if focused:
			_neon_box(ci, rr, col.lightened(0.3), int(rr.size.y * 0.5), 0.55, col, 2)
			ci.draw_string(GauntletUI.font(), baseline, b.text, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x, 11, Color("050610"))
		else:
			_neon_box(ci, rr, Color(col, 0.7), int(rr.size.y * 0.5), 0.0, NEON_BG, 1)
			GauntletUI.text(ci, baseline, b.text, 11, col.lightened(0.35), HORIZONTAL_ALIGNMENT_CENTER, rr.size.x)
		return
	var radius := int(minf(10.0, r.size.y * 0.5))
	if focused:
		_neon_box(ci, r.grow(1), Color(col.lightened(0.25), dim), radius, 0.45, Color(0.07, 0.08, 0.18, 0.95), 2)
	else:
		_neon_box(ci, r, Color(col, 0.45 * dim), radius, 0.0, Color(0.04, 0.05, 0.12, 0.88), 1)
	match style:
		"card", "gem":
			var label := str(b.get_meta("label", b.text))
			var x := r.position.x + 10
			if _draw_special_icon(ci, b, r, dim):
				x += 26
			elif b.has_meta("icon"):
				GauntletUI.item_icon(ci, r.position + Vector2(18, r.size.y * 0.5 + 1), str(b.get_meta("icon")), 0.7, dim)
				x += 20
			else:
				GauntletUI.gem(ci, r.position + Vector2(16, r.size.y * 0.5), 5.0, col, 0.8 if focused else 0.0, _t, dim)
				x += 14
			GauntletUI.text(ci, Vector2(x, r.position.y + r.size.y * 0.5 + 4), label, 12, txt, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - (x - r.position.x) - (41 if str(b.get_meta("sub", "")) != "" else 6), dim)
			if not _draw_uses(ci, b, r, dim, col, true):
				var sub := str(b.get_meta("sub", ""))
				if sub != "":
					GauntletUI.text(ci, Vector2(r.position.x, r.position.y + r.size.y * 0.5 + 4), sub, 10, NEON_DIM, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 8, dim)
		"stone":
			var gc := r.position + Vector2(16, r.size.y * 0.5)
			if b.disabled:
				GauntletUI.gem(ci, gc, 8.0, Color("3a3a48"), 0.0, 0.0, 1.0)
			else:
				GauntletUI.gem(ci, gc + Vector2(0, -2.0 * pulse if focused else 0.0), 8.0, col, 1.0 if focused else 0.3, _t)
			GauntletUI.text(ci, r.position + Vector2(30, r.size.y * 0.5 + 4), b.text, 11, txt, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 34, dim)
			var used := str(b.get_meta("sub", ""))
			if used == "match":
				GauntletUI.text(ci, r.position + Vector2(0, r.size.y * 0.5 + 4), "BEST MATCH", 8, Color("7fe08f"), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 8, 1.0)
			elif used != "":
				GauntletUI.text(ci, r.position + Vector2(0, r.size.y - 3), used, 8, Color("ff9a8a"), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 6, 1.0)
		"wide":
			GauntletUI.text(ci, r.position + Vector2(0, r.size.y * 0.5 + 4), b.text, 13, txt, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		"chip":
			GauntletUI.text(ci, r.position + Vector2(0, r.size.y * 0.5 + 4), b.text, 10, txt if focused else NEON_DIM, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		"slot":
			var f: Fighter = b.get_meta("fighter")
			var c := r.position + Vector2(26, r.size.y * 0.5)
			GauntletUI.gem(ci, c, 12.0, col if f.hp > 0 else Color("3a3a48"), 1.0 if focused else 0.2, _t, dim)
			GauntletUI.text(ci, r.position + Vector2(50, 22), f.def.name, 14, txt, HORIZONTAL_ALIGNMENT_LEFT, 150, dim)
			GauntletUI.text(ci, r.position + Vector2(50, 22), "Lv%d" % f.level, 12, NEON_CYAN, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 62, dim)
			_neon_bar(ci, Rect2(r.position + Vector2(50, 32), Vector2(150, 7)), float(f.hp) / float(maxi(1, f.max_hp)), -1.0)
			GauntletUI.text(ci, r.position + Vector2(208, 40), "%d/%d" % [f.hp, f.max_hp], 11, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, dim)
			var why := str(b.get_meta("sub", ""))
			if why != "":
				GauntletUI.text(ci, r.position + Vector2(50, 55), why, 10, Color("ff9a8a"), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 58, 1.0)


## Uses left on a move card: the number over a row of pips (a thin bar when the move has many uses).
## Returns false when the card has no uses to show (the caller draws its plain label instead).
func _draw_uses(ci: CanvasItem, b: Button, r: Rect2, dim: float, col: Color, neon: bool) -> bool:
	if not b.has_meta("uses_k"):
		return false
	var k := float(b.get_meta("uses_k"))
	var most := int(b.get_meta("uses_max", 10))
	var low := k <= 0.25
	var num_col: Color = Color("ff9a8a") if low else (NEON_DIM if neon else GauntletUI.TEXT_DIM)
	var slim := r.size.y < 22.0
	var w := 34.0
	var x0 := r.end.x - w - 7.0
	var ny := r.position.y + (r.size.y * 0.5 + 4.0 if slim else 11.0)
	GauntletUI.text(ci, Vector2(x0, ny), str(b.get_meta("sub", "")), 10 if not slim else 9, num_col, HORIZONTAL_ALIGNMENT_RIGHT, w, dim)
	if slim:
		return true
	var y := r.position.y + 15.0
	var fill := (Color("ff7a6a") if low else col.lightened(0.25))
	if most <= 10:
		var gap := 1.0
		var pw := (w - gap * (most - 1)) / float(most)
		var lit := int(round(k * most))
		for i in most:
			var pr := Rect2(x0 + i * (pw + gap), y, pw, 4)
			ci.draw_rect(pr, Color(fill, dim) if i < lit else Color(0.02, 0.02, 0.06, 0.7 * dim))
	else:
		ci.draw_rect(Rect2(x0, y, w, 4), Color(0.02, 0.02, 0.06, 0.7 * dim))
		if k > 0.0:
			ci.draw_rect(Rect2(x0, y, maxf(2.0, w * k), 4), Color(fill, dim))
	return true


## The move panel's chip row: the Stone, the power (or how much it heals), and your own Stone's bonus.
## Never how well it works on the enemy (owner rule).
func _draw_move_head(ci: CanvasItem, right: Rect2) -> void:
	if _move_head.is_empty() or not _side_info.visible:
		return
	var a := _appear(0)
	var p := right.position + Vector2(8, 3)
	var x := _stone_pill(ci, p, str(_move_head["stone"]), a) + 7
	var heal := int(_move_head["heal"])
	var pw := ("HEALS %d%%" % heal) if heal > 0 else ("POWER %d" % int(_move_head["power"]))
	GauntletUI.text(ci, Vector2(x, p.y + 11), pw, 10, NEON_TEXT if _neon else GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_LEFT, -1, a)
	x += GauntletUI.font().get_string_size(pw, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 7
	if bool(_move_head["bonus"]):
		var bw := 38.0
		var br := Rect2(Vector2(x, p.y + 1), Vector2(bw, 12))
		ci.draw_rect(br, Color(0.1, 0.3, 0.16, 0.9 * a))
		GauntletUI.text(ci, br.position + Vector2(0, 9), "+BONUS", 8, Color("8af0a0"), HORIZONTAL_ALIGNMENT_CENTER, bw, a)


## A small Stone chip (gem and name on the Stone's colour). Returns where it ends on the right.
func _stone_pill(ci: CanvasItem, p: Vector2, st: String, a := 1.0) -> float:
	var sc := Stones.color(st)
	var sname := Stones.display_name(st).to_upper()
	var nw := GauntletUI.font().get_string_size(sname, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	var pill := Rect2(p, Vector2(nw + 22, 14))
	ci.draw_rect(pill, Color(sc.darkened(0.55), 0.95 * a))
	ci.draw_rect(pill, Color(sc.lightened(0.1), 0.9 * a), false, 1.0)
	GauntletUI.gem(ci, pill.position + Vector2(8, 7), 4.5, sc, 0.0, 0.0, a)
	GauntletUI.text(ci, pill.position + Vector2(15, 11), sname, 9, sc.lightened(0.5), HORIZONTAL_ALIGNMENT_LEFT, -1, a)
	return pill.end.x


## Forget which move?: the focused move as one big card on the empty right half of the panel.
func _draw_learn_card(ci: CanvasItem) -> void:
	if mode != "learn_pick" or _learn_card.is_empty():
		return
	var m: MoveDef = _learn_card["m"]
	var r := Rect2(370, 50, 238, 186)
	_inset(ci, r)
	var y := r.position.y + 10
	if bool(_learn_card["new"]):
		GauntletUI.text(ci, Vector2(r.position.x + 12, y + 9), "NEW MOVE", 10, Color("ffcf88"))
		y += 14
	GauntletUI.text(ci, Vector2(r.position.x + 12, y + 16), m.full_name if m.full_name != "" else m.name, 16, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 24)
	y += 26
	var x := _stone_pill(ci, Vector2(r.position.x + 12, y), m.stone) + 8
	GauntletUI.text(ci, Vector2(x, y + 11), ("HEALS %d%%" % m.heal) if m.heal > 0 else ("POWER %d" % m.power), 11, GauntletUI.GOLD_HI)
	y += 24
	GauntletUI.text(ci, Vector2(r.position.x + 12, y + 8), "%d USES" % m.pp, 9, GauntletUI.TEXT_DIM)
	var most := maxi(1, m.pp)
	var bx := r.position.x + 62
	var bw := r.size.x - 74
	if most <= 10:
		var pw := (bw - (most - 1)) / float(most)
		for i in most:
			ci.draw_rect(Rect2(bx + i * (pw + 1), y + 3, pw, 5), Stones.color(m.stone).lightened(0.25))
	else:
		ci.draw_rect(Rect2(bx, y + 3, bw, 5), Stones.color(m.stone).lightened(0.25))
	y += 18
	if bool(_learn_card["special"]):
		GauntletUI.text(ci, Vector2(r.position.x + 12, y + 9), "SPECIAL MOVE: 1 use until you heal" if state.pp_carries else "SPECIAL MOVE: once per battle", 10, GauntletUI.GOLD)
		y += 16
	var f := GauntletUI.font()
	f.draw_multiline_string(ci.get_canvas_item(), Vector2(r.position.x + 12, y + 10), m.description, HORIZONTAL_ALIGNMENT_LEFT,
		r.size.x - 24, 12, maxi(1, int((r.end.y - y - (22.0 if bool(_learn_card["new"]) else 6.0)) / 15.0)), GauntletUI.TEXT)
	if bool(_learn_card["new"]):
		GauntletUI.text(ci, Vector2(r.position.x, r.end.y - 8), "Pick it to keep the four you have.", 10, Color("ffcf88"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


## Menus open with a short rise (each card a beat after the one before); reduced motion skips it.
func _appear(i: int) -> float:
	if _reduced():
		return 1.0
	var k := clampf((_t - _menu_born - i * 0.025) / 0.16, 0.0, 1.0)
	return 1.0 - pow(1.0 - k, 3.0)


func _draw_cursor(ci: CanvasItem, fill: float) -> void:
	var r := _cursor
	if r.has_area():
		ci.draw_rect(r, Color(GauntletUI.SELECT_FILL, minf(1.0, 0.64 + fill)))
		GauntletUI.selection(ci, r, 1.0, 0.0 if _reduced() else _t)


func _draw_scan(ci: Control) -> void:
	var foe := state.get_by_uid(str(_scan.get("uid", "")))
	if foe == null:
		return
	GauntletUI.ribbon(ci, Rect2(200, 28, 240, 24), "SCAN", 14)
	var path := foe.def.sheet_transform if foe.transformed and foe.def.sheet_transform != "" else foe.def.sheet
	if path != "" and ResourceLoader.exists(path):
		var sheet := load(path) as Texture2D
		ci.draw_texture_rect_region(sheet, Rect2(58, 86, 128, 128),
			Rect2(Vector2.ZERO, sheet.get_size() / Vector2(6, 4)))
	GauntletUI.text(ci, Vector2(210, 82), "%s   Lv%d" % [foe.def.name, foe.level], 16, GauntletUI.TEXT)
	GauntletUI.gem(ci, Vector2(216, 102), 6, Stones.color(_stone_shown(foe)))
	GauntletUI.text(ci, Vector2(231, 106), Stones.display_name(_stone_shown(foe)), 13, GauntletUI.GOLD_HI)
	var moves := foe.moves + foe.special_moves
	for i in moves.size():
		var move := content.get_move(moves[i])
		var pos := Vector2(217 + (i / 4) * 186, 134 + (i % 4) * 24)
		GauntletUI.gem(ci, pos - Vector2(0, 4), 4, Stones.color(move.stone))
		GauntletUI.text(ci, pos + Vector2(12, 0), move.name, 13, GauntletUI.TEXT)
	GauntletUI.text(ci, Vector2(62, 249), "Weak to: " + ", ".join(_scan["weak_to"]), 13, GauntletUI.TEXT)
	GauntletUI.text(ci, Vector2(62, 273), "Strong against: " + ", ".join(_scan["strong_against"]), 13, GauntletUI.TEXT)
	GauntletUI.plate(ci, Rect2(495, 283, 100, 28))
	GauntletUI.text(ci, Vector2(495, 302), "Close [Esc]", 12, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_CENTER, 100)


func _draw_overlay(ci: Control) -> void:
	GauntletUI.backdrop(ci, _t)
	var r := Rect2(30, 22, 580, 312)
	GauntletUI.plate(ci, r)
	if _overlay_kind == "log":
		GauntletUI.ribbon(ci, Rect2(200, 28, 240, 24), "BATTLE MESSAGES", 14)
		GauntletUI.text(ci, Vector2(30, 326), "Up/Down: scroll    Esc or L: close", 11, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, 580)
		return
	if _overlay_kind == "scan":
		_draw_scan(ci)
		return
	GauntletUI.ribbon(ci, Rect2(200, 28, 240, 24), "STONE CHART", 14)
	GauntletUI.text(ci, Vector2(30, 70), "attacking Stone (left)  vs  defender (top)", 12, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, 580)
	var x0 := 130.0
	var y0 := 80.0
	var cw := 62.0
	var ch := 25.0
	for j in Stones.WHEEL.size():
		var d: String = Stones.WHEEL[j]
		GauntletUI.gem(ci, Vector2(x0 + cw * (j + 1) + cw * 0.5, y0 + 4), 5.0, Stones.color(d))
		GauntletUI.text(ci, Vector2(x0 + cw * (j + 1), y0 + 22), Stones.code(d), 11, Stones.color(d).lightened(0.3), HORIZONTAL_ALIGNMENT_CENTER, cw)
	for i in Stones.WHEEL.size():
		var a: String = Stones.WHEEL[i]
		var y := y0 + ch * (i + 1)
		GauntletUI.gem(ci, Vector2(x0 + 12, y + 13), 6.0, Stones.color(a))
		GauntletUI.text(ci, Vector2(x0 + 24, y + 18), Stones.display_name(a), 12, Stones.color(a).lightened(0.3))
		for j in Stones.WHEEL.size():
			var eff := Stones.effect(a, Stones.WHEEL[j])
			var cell := Rect2(x0 + cw * (j + 1) + 2, y + 2, cw - 4, ch - 4)
			var bg := Color("2f6a3c") if eff == Stones.SUPER else (Color("6a2f30") if eff == Stones.WEAK else Color("2a2f4a"))
			ci.draw_rect(cell, bg)
			ci.draw_rect(cell, Color(GauntletUI.GOLD_LO, 0.6), false, 1.0)
			GauntletUI.text(ci, cell.position + Vector2(0, 16), "x2" if eff == Stones.SUPER else ("x1/2" if eff == Stones.WEAK else "x1"), 12, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, cell.size.x)
	GauntletUI.text(ci, Vector2(30, 280), "Green x2 = super effective.   Red x1/2 = not very effective.", 12, GauntletUI.TEXT, HORIZONTAL_ALIGNMENT_CENTER, 580)
	GauntletUI.text(ci, Vector2(30, 298), "PLAIN moves are x1 on everyone. Same Stone as its user: x1.5 bonus.", 12, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, 580)
	GauntletUI.text(ci, Vector2(30, 326), "Esc or Tab: close", 11, GauntletUI.TEXT_DIM, HORIZONTAL_ALIGNMENT_CENTER, 580)


# ================================================================== XP, levels and new moves (FireRed style)

## Stages the XP events from Progression.give_xp_events: the XP bar on your card fills (with its sound), a level-up
## plays the level fanfare and opens the stat box (gains, then totals), and every new move or guard style gets the
## move fanfare and its own "X learned Y!" line. Every line also goes to the battle log.
func _play_xp_events(events: Array) -> void:
	var me := state.get_by_uid(str(_disp_uid[0]))
	var my_id := me.def.id if me != null else ""
	var gain: Dictionary = {}
	var my_levels := 0
	for e: Dictionary in events:
		if e["kind"] == "gain" and e["id"] == my_id:
			gain = e
		elif e["kind"] == "level" and e["id"] == my_id:
			my_levels += 1
	var done_levels := 0
	if not gain.is_empty():
		_xp_show = _xp_frac(int(gain["from_level"]), int(gain["from_xp"]))
	for e: Dictionary in events:
		var txt := str(e.get("text", ""))
		match str(e["kind"]):
			"gain":
				continue
			"xp":
				log_lines.append(txt)
				await _say(txt, _combat_speed >= 1.0)   # "Your team got 21 XP!" goes by on its own at 2x and faster
				if not gain.is_empty():
					await _fill_xp(1.0 if my_levels > 0 else _xp_frac(int(gain["to_level"]), int(gain["to_xp"])))
			"level":
				var mine: bool = e["id"] == my_id
				if not bool(main.call("jingle", "level_jingle")):
					_sfx("level_up")
				_grow_hp(str(e["id"]), int(e["level"]), e["before"], e["after"])
				if mine:
					(_info[0]["level"] as Label).text = "Lv%d" % int(e["level"])
					_xp_show = 0.0
					_sync_display()
				log_lines.append(txt)
				await _say(txt)
				await _show_stat_box(content.get_character(str(e["id"])).name, e["before"], e["after"])
				if mine:
					done_levels += 1
					await _fill_xp(1.0 if done_levels < my_levels else _xp_frac(int(gain["to_level"]), int(gain["to_xp"])))
			"learn":
				await _learn_move(e)
			_:
				if not bool(main.call("jingle", "move_jingle")):
					_sfx("level_up")
				log_lines.append(txt)
				await _say(txt)
	_xp_show = -1.0


## Pokemon's move learning (a "learn" event from Progression.give_xp_events): the hero already knows 4 moves, so
## it asks whether to forget one. YES opens the four moves (and the new one) to pick from; NO, or backing out, asks
## "Stop trying to teach it?". The answer is saved through main.teach_move. A forgotten move can come back at the
## Move Reminder in any Center.
func _learn_move(e: Dictionary) -> void:
	var id := str(e["id"])
	var d := content.get_character(id)
	var m := content.get_move(str(e["move"]))
	var what := ("the SPECIAL MOVE " if bool(e.get("special", false)) else "") + m.name
	log_lines.append(str(e["text"]))
	await _say(str(e["text"]))
	var was_busy := _busy
	while true:
		await _say("But %s can only know %d moves." % [d.name, Progression.MOVE_SLOTS])
		var forget := ""
		_busy = false
		if await _learn_choice("Forget a move to make room for %s?" % m.name, ["YES, forget a move", "NO, keep its moves"]) == 0:
			forget = await _learn_pick(id, m)
		_busy = was_busy
		if forget != "":
			var err := str(main.call("teach_move", id, m.id, forget)) if main != null and main.has_method("teach_move") else "There is no save to teach it in."
			if err == "":
				await _say("1, 2 and... Poof!")
				await _say("%s forgot %s." % [d.name, content.get_move(forget).name])
				if not bool(main.call("jingle", "move_jingle")):
					_sfx("level_up")
				var learned := "And... %s learned %s!" % [d.name, what]
				log_lines.append(learned)
				await _say(learned)
				return
			await _say(err)
		_busy = false
		var stop := await _learn_choice("Stop trying to teach %s %s?" % [d.name, m.name], ["YES, give it up", "NO, keep trying"]) == 0
		_busy = was_busy
		if stop:
			var gave_up := "%s did not learn %s." % [d.name, m.name]
			log_lines.append(gave_up)
			await _say(gave_up)
			return


## A YES / NO question in the bottom plate, like Run away. Returns the index of the answer (Esc picks the last).
func _learn_choice(question: String, answers: Array) -> int:
	mode = "learn_ask"
	_clear_menu()
	_msg.visible_ratio = 1.0
	_msg.text = question
	var buttons: Array = []
	for i in answers.size():
		var b := _button(str(answers[i]), RIGHT.position + Vector2(0, 1 + i * 30), Vector2(RIGHT.size.x, 27), func(): _learn_answer.emit(i), true, "wide")
		b.set_meta("answer", i)
		_menu_area.add_child(b)
		buttons.append(b)
	_grid(buttons, 1)
	(buttons[0] as Button).grab_focus()
	var v: int = await _learn_answer
	_clear_menu()
	return v if v >= 0 else answers.size() - 1


## Which move to forget: the four it knows, then the new one (picking that keeps the four). Returns the move to
## forget, or "" for keeping its moves (the new move, Back or Esc).
func _learn_pick(id: String, new_move: MoveDef) -> String:
	mode = "learn_pick"
	_clear_menu()
	var d := content.get_character(id)
	_team_prompt = "Forget which move?"
	for card in _info:
		(card["node"] as Control).hide()
	_side_info.visible = true
	_msg.visible_ratio = 1.0
	_msg.text = "%s wants %s. Pick the move to forget." % [d.name, new_move.name]
	var known: Array = main.call("moveset_of", id) if main != null and main.has_method("moveset_of") else []
	var ids: Array = known.duplicate()
	ids.append(new_move.id)
	var buttons: Array = []
	for i in ids.size():
		var mv := content.get_move(str(ids[i]))
		var is_new: bool = i == ids.size() - 1
		var special := Progression.is_special_move(d, content, mv.id)
		var sub := "SKIP" if is_new else ("SPECIAL" if special else "Pow %d" % mv.power)   # the new move's row keeps the four
		var r := Rect2(48, 50 + i * 38, 300, 33)
		var b := _button(mv.name, r.position, r.size, (func(): _learn_answer.emit(-2)) if is_new else _learn_answer.emit.bind(i), true, "card", Stones.color(mv.stone), sub)
		b.set_meta("move_id", mv.id)
		b.set_meta("label", ("Don't learn %s" % mv.name) if is_new else mv.name)
		b.focus_entered.connect(_show_learn_info.bind(mv, special, is_new))
		_menu_area.add_child(b)
		buttons.append(b)
	_grid(buttons, 1)
	(buttons[0] as Button).grab_focus()
	var v: int = await _learn_answer
	_clear_menu()
	return str(known[v]) if v >= 0 and v < known.size() else ""


func _show_learn_info(m: MoveDef, special: bool, is_new: bool) -> void:
	var sc := Stones.color(m.stone).lightened(0.3).to_html(false)
	var t := "[color=#%s][b]%s[/b][/color]  " % [sc, Stones.display_name(m.stone).to_upper()]
	t += "Heal %d%%" % m.heal if m.heal > 0 else "Power %d" % m.power
	t += "  ·  %d PP" % m.pp
	if special:
		t += "  ·  SPECIAL MOVE, 1 use until you heal" if state.pp_carries else "  ·  SPECIAL MOVE, once per battle"
	t += "\n" + m.description
	if is_new:
		t = "[color=#ffcf88]New move. Pick it to keep the four you have.[/color]\n" + t
	_side_info.text = t
	_learn_card = {"m": m, "special": special, "new": is_new}
	_side_info.visible = false   # the big card on the right shows all of it


## FireRed rule: a level-up raises max HP and current HP by the same amount (a knocked-out Humanmon stays out).
## Story Mode saves HP from the battle, so the new HP carries back to the field.
func _grow_hp(id: String, level: int, before: Dictionary, after: Dictionary) -> void:
	var gain := int(after["HP"]) - int(before["HP"])
	for f in state.teams[0]:
		var ff: Fighter = f
		if ff.def.id == id:
			ff.level = level
			ff.max_hp += gain
			if ff.hp > 0:
				ff.hp = mini(ff.max_hp, ff.hp + gain)


func _xp_frac(level: int, xp: int) -> float:
	if level >= Progression.MAX_LEVEL:
		return 1.0
	return clampf(float(xp) / float(maxi(1, Progression.xp_to_next(level))), 0.0, 1.0)


## The XP bar slides to `to` (a full bar takes about a second at normal battle speed).
func _fill_xp(to: float) -> void:
	if _xp_show < 0.0 or is_equal_approx(_xp_show, to):
		_xp_show = to
		return
	if _reduced() or _chars_per_sec() > 5000.0:
		_xp_show = to
		return
	_sfx("exp_fill")
	var tw := _battle_tween()
	tw.tween_property(self, "_xp_show", to, maxf(0.15, absf(to - _xp_show) * 0.9))
	await tw.finished


## The level-up box over the battlefield: first the gains (+2 HP ...), then the new totals, one press each.
func _show_stat_box(who: String, before: Dictionary, after: Dictionary) -> void:
	_stat_box = {"name": who, "before": before, "after": after, "page": 1}
	await _wait_press()
	_stat_box["page"] = 2
	await _wait_press()
	_stat_box = {}


## Waits for Z / Enter / a click with the current message still showing.
func _wait_press() -> void:
	mode = "message"
	_waiting = true
	_typing = false
	_auto_advance_left = -1.0
	_wait_frame = Engine.get_process_frames()
	await advance


func _draw_stat_box(ci: CanvasItem) -> void:
	if _stat_box.is_empty():
		return
	var r := Rect2(452, 150, 172, 124)
	if _neon:
		_neon_box(ci, r, Color(NEON_CYAN, 0.75), 10, 0.3, Color(0, 0, 0, 0.75))
	else:
		GauntletUI.plate(ci, r)
	var page := int(_stat_box["page"])
	GauntletUI.text(ci, r.position + Vector2(12, 20), str(_stat_box["name"]), 12, GauntletUI.GOLD_HI, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 24)
	var before: Dictionary = _stat_box["before"]
	var after: Dictionary = _stat_box["after"]
	var y := r.position.y + 44.0
	for k in ["HP", "ATK", "DEF", "SPD"]:
		var col := GauntletUI.TEXT
		var val := str(int(after[k]))
		if page == 1:
			var d := int(after[k]) - int(before[k])
			val = "+%d" % d
			col = GauntletUI.GOOD if d > 0 else GauntletUI.TEXT_DIM
		GauntletUI.text(ci, Vector2(r.position.x + 16, y), k, 12, NEON_CYAN if _neon else GauntletUI.GOLD)
		GauntletUI.text(ci, Vector2(r.position.x + 16, y), val, 12, col, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 32)
		y += 20.0


# ================================================================== Valgrim's supers (the ropeway storm lesson)

## One of Valgrim's moves: a long set piece (StormGodFX) instead of the usual attack. The hit lands at the
## climax of the set piece; the HP cards fade out while it plays and come back just before the hit.
## A hero's SPECIAL MOVE: the long cinematic from scripts/ui/special_art_fx.gd, then the hit lands at its impact.
## REWIND plays: the screen winds backwards, and at the turning point every card and sprite goes back to where the
## field was at the start of the last turn (HP bars wind back up, knocked-out heroes stand again).
func _rewind_time(e: Dictionary) -> void:
	_clear_menu()
	_msg.visible_ratio = 1.0
	_msg.text = ""
	var fx := RewindFX.new()
	fx.quick = _reduced()
	add_child(fx)
	fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sfx("time_rewind")
	fx.restore.connect(_rewind_display.bind(e))
	await fx.play()
	fx.queue_free()


func _rewind_display(e: Dictionary) -> void:
	var before: Dictionary = e.get("hp_before", {})
	_shown_stages.clear()
	_popups.clear()
	_warden_charge = background == "sable_ink_cave" and not state.double and state.fighter(1).charging
	for side in 2:
		for tw in [_bar_tween[side], _fade_tween[side], _knock_tween[side]]:
			if tw != null and (tw as Tween).is_valid():
				(tw as Tween).kill()
	if state.double:
		for side in 2:
			for sp: Dictionary in _slot_sp[side]:
				var root: Control = sp["root"]
				root.position = sp["home"]
				root.scale = Vector2.ONE
	else:
		for side in 2:
			var root: Control = _sprite[side]["root"]
			root.position = _sprite[side]["home"]
			root.scale = Vector2.ONE
			_anim(side, "idle")
	_sync_display()
	for side in 2:
		for f: Fighter in state.teams[side]:
			if not f.stages.is_empty():
				_shown_stages[f.uid] = f.stages.duplicate()
	if _reduced():
		return
	# the bars of the heroes on screen wind back from what they showed
	for side in 2:
		var f := state.get_by_uid(str(_disp_uid[side]))
		if f == null or not before.has(f.uid) or int(before[f.uid]) == f.hp:
			continue
		var from := float(before[f.uid])
		var bt := _battle_tween()
		bt.tween_method(func(v: float): _set_bar(side, int(round(v)), f.max_hp), from, float(f.hp), 0.6)
		_bar_tween[side] = bt
		_burst(_sprite_center(side), Color("7cf0d8"), 14, 110.0)


func _art_super(mid: String, side: int, events: Array, i: int, early: Dictionary, uid := "") -> void:
	var m := state.content.get_move(mid)
	var di := _damage_for_move(events, i)
	# the hero who really cast it (by the event's uid: by playback time fighter(side) can be someone else)
	var actor: Fighter = state.get_by_uid(uid) if uid != "" else null
	if actor == null:
		actor = state.fighter(side)
	var other := 1 - side
	var fx := SpecialArtFX.new()
	fx.art = state.content.art_recipes[mid]
	fx.title = m.full_name.to_upper()
	fx.hero_name = actor.def.name if actor != null else ""
	fx.quick = _reduced()
	fx.host = self
	fx.caster_side = side
	var tex: FighterSprite = _sprite[side]["tex"]
	if tex.has_sheet():
		fx.sheet = tex.sheet_texture()
	var w := size.x if size.x > 0.0 else 640.0
	var caster_feet := _feet(_sprite[side]) + Vector2(0, 6)
	var target_feet := _feet(_sprite[other]) + Vector2(0, 6)
	if side == 1:
		# an enemy's special: the effect is drawn mirrored, so give it mirrored places (caster on its left)
		caster_feet.x = w - caster_feet.x
		target_feet.x = w - target_feet.x
	fx.hero_feet = caster_feet
	fx.foe_feet = target_feet
	fx.hero_size = float(_sprite[side]["size"])
	add_child(fx)
	move_child(fx, 0)                      # behind the fighters
	fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fx.front)                    # over everything
	fx.front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if side == 1:
		for layer: Control in [fx, fx.front]:
			layer.pivot_offset = Vector2(w * 0.5, 0)
			layer.scale = Vector2(-1, 1)
	var hud_tw := _battle_tween()
	hud_tw.tween_property(_hud, "modulate:a", 0.0, 0.25)
	_clear_menu()
	_msg.visible_ratio = 1.0
	_msg.text = "%s unleashes %s!" % [fx.hero_name, m.full_name.to_upper()]
	if di >= 0:
		early[di] = false
		(events[di] as Dictionary)["_authored_fx"] = true
		_ult_hit_pending = true
	fx.impact.connect(func():
		var back := _battle_tween()
		back.tween_property(_hud, "modulate:a", 1.0, 0.2)
		if di >= 0:
			_apply_damage(events[di], early, di))
	await fx.play()
	_hud.modulate.a = 1.0
	(_sprite[side]["root"] as Control).modulate.a = 1.0
	fx.front.queue_free()
	fx.queue_free()


func _storm_super(mid: String, events: Array, i: int, early: Dictionary) -> void:
	var kind := mid.trim_prefix("valgrim_")
	var di := _damage_for_move(events, i)
	var fx := StormGodFX.new()
	fx.kind = kind
	fx.quick = _reduced()
	fx.host = self
	if ResourceLoader.exists(STORM_POSES):
		fx.poses = load(STORM_POSES)
	var foe := state.fighter(1)
	if foe != null and foe.def.sheet != "" and ResourceLoader.exists(foe.def.sheet):
		fx.model = load(foe.def.sheet)
	fx.foe_feet = _feet(_sprite[1]) + Vector2(0, 6)
	fx.hero_feet = _feet(_sprite[0]) + Vector2(0, 6)
	fx.foe_scale = ENEMY_SIZE / StormGodFX.CELL
	add_child(fx)
	move_child(fx, 0)                      # behind the fighters
	fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fx.front)                    # over everything
	fx.front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var hud_tw := _battle_tween()
	hud_tw.tween_property(_hud, "modulate:a", 0.0, 0.25)
	_clear_menu()
	_msg.visible_ratio = 1.0
	_msg.text = "%s unleashes %s!" % [foe.def.name if foe != null else "Valgrim", StormGodFX.TITLES.get(kind, kind).to_upper()]
	# his line for this super (the owner's recording when it's in; the words always show)
	var vline := str(ValgrimVoice.MOVE_LINES.get(mid, ""))
	if vline != "" and state.encounter_id == BattleEngine.STORM_LESSON:
		ValgrimVoice.play(main, vline)
		var quote := "VALGRIM: \"%s\"" % ValgrimVoice.text(vline)
		log_lines.append(quote)
		_msg.text = quote
	if kind == "storm_cleave":
		_anim(1, "attack")
	if di >= 0:
		early[di] = false
		(events[di] as Dictionary)["_authored_fx"] = true
		_ult_hit_pending = kind != "storm_cleave"
	fx.impact.connect(func():
		var back := _battle_tween()
		back.tween_property(_hud, "modulate:a", 1.0, 0.2)
		if di >= 0:
			_apply_damage(events[di], early, di))
	await fx.play()
	_hud.modulate.a = 1.0
	(_sprite[1]["root"] as Control).modulate.a = 1.0
	fx.front.queue_free()
	fx.queue_free()


## Transform forms keep an aura while they last (MoveChoreo.draw_aura): "back" behind the fighters,
## "front" over them.
func _draw_auras(ci: CanvasItem, layer: String) -> void:
	if state == null or _reduced():
		return
	for sp: Dictionary in (_slot_sp[0] + _slot_sp[1] if state.double else _sprite):
		var key := str(sp.get("uid", ""))
		if not key.ends_with("|T"):
			continue
		var root: Control = sp["root"]
		if not root.visible or root.modulate.a < 0.1:
			continue
		var f := state.get_by_uid(key.trim_suffix("|T"))
		if f == null or not f.transformed:
			continue
		var aura: Dictionary = state.content.transform_of(f.def.id).get("aura", {})
		if aura.is_empty():
			continue
		var size := float(sp["size"])
		var at := root.position + Vector2(size * 0.5, size * 0.55)
		var feet := root.position + Vector2(size * 0.5, size - 6.0)
		MoveChoreo.draw_aura(ci, aura, at, size, feet, _t, layer, _low_effects())


## The Transform lesson (Jun's first fight) is waiting for the player to transform.
func _coaching_transform() -> bool:
	return state != null and BattleEngine.transform_lesson_open(state) and BattleEngine.can_transform_now(state)


## A bouncing gold arrow over SPECIAL, then over TRANSFORM, while the lesson waits.
func _draw_coach_arrow(ci: CanvasItem) -> void:
	if not _coaching_transform() or not mode in ["main", "special"] or _busy:
		return
	for b in _menu_area.get_children():
		if not b is Button or not (b as Button).visible:
			continue
		var hit := (mode == "main" and (b as Button).text == "SPECIAL") or \
			(mode == "special" and b.has_meta("special_id") and str(b.get_meta("special_id")) == "transform")
		if not hit:
			continue
		var r := Rect2((b as Button).position + _menu_area.position, (b as Button).size)
		var bob := 0.0 if _reduced() else sin(_t * 6.0) * 3.0
		var tip := Vector2(r.get_center().x, r.position.y - 2.0 + bob)
		var arrow := PackedVector2Array([tip, tip + Vector2(-7, -9), tip + Vector2(-3, -9), tip + Vector2(-3, -16), tip + Vector2(3, -16), tip + Vector2(3, -9), tip + Vector2(7, -9)])
		ci.draw_colored_polygon(arrow, GauntletUI.GOLD_HI)
		ci.draw_polyline(arrow + PackedVector2Array([tip]), Color(0.15, 0.08, 0.02), 1.0)
		ci.draw_rect(r.grow(2.0), Color(GauntletUI.GOLD_HI, 0.5 + 0.4 * sin(_t * 6.0)), false, 2.0)
		return
