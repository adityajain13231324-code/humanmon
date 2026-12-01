extends Control
## The battle screen, FireRed-style: enemy at the top, your Humanmon at the bottom, a text box below.
## Every message waits for Z / Enter (or a click), so you always see what just happened.
## This screen never decides anything: it asks BattleEngine and replays the messages it gets back.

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
var _waiting := false
var _wait_frame := 0
var _busy := false
signal advance

# nodes
var _info: Array = []          # [player box dict, enemy box dict]
var _sprite: Array = []        # [player sprite dict, enemy sprite dict]
var _text_panel: Panel
var _msg: Label
var _arrow: Label
var _menu_area: Control
var _side_info: RichTextLabel
var _overlay: Control
var _overlay_kind := ""
var _log_rich: RichTextLabel
var _last_focus: Control
var _bar_tween: Array = [null, null]
var _fade_tween: Array = [null, null]   # knock-out fade per side (stopped when someone new comes out)
var _hint: Label

const ENEMY_SPRITE_POS := Vector2(214, 2)
const PLAYER_SPRITE_POS := Vector2(42, 52)


func _ready() -> void:
	content = main.get("content")
	_build()
	var r := BattleEngine.create_battle(content, party_ids, encounter_id, options)
	if r["state"] == null:
		_msg.text = "Can't start this battle:\n" + "\n".join((r["errors"] as Array).map(func(e): return str(e)))
		_menu_area.visible = true
		var b := _button("Back to Town" if story else "Back to Arena", Vector2(220, 30), Vector2(90, 18), func(): _leave(true))
		_menu_area.add_child(b)
		b.grab_focus()
		return
	state = r["state"]
	_sync_display()
	await _play(r["events"])
	_after_events()


# ================================================================== building

func _build() -> void:
	# ground platforms (simple ovals like FireRed)
	_add_platform(Vector2(196, 52), Vector2(100, 18))
	_add_platform(Vector2(22, 104), Vector2(108, 18))
	_sprite = [_make_sprite(PLAYER_SPRITE_POS), _make_sprite(ENEMY_SPRITE_POS)]
	_info = [_make_info(Vector2(180, 76), true), _make_info(Vector2(6, 6), false)]
	_text_panel = Panel.new()
	_text_panel.position = Vector2(2, 122)
	_text_panel.size = Vector2(316, 56)
	_text_panel.add_theme_stylebox_override("panel", UIKit.box(UIKit.PAPER, UIKit.INK, 2, 4, 2))
	_text_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_text_panel.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and _waiting:
			_do_advance())
	add_child(_text_panel)
	_msg = UIKit.label("", 8)
	_msg.position = Vector2(8, 5)
	_msg.size = Vector2(300, 46)
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_panel.add_child(_msg)
	_arrow = UIKit.label("v", 8, UIKit.BAD)
	_arrow.position = Vector2(302, 42)
	_arrow.visible = false
	_text_panel.add_child(_arrow)
	_menu_area = Control.new()
	_menu_area.position = Vector2.ZERO
	_menu_area.size = _text_panel.size
	_text_panel.add_child(_menu_area)
	_side_info = UIKit.rich(7)
	_side_info.position = Vector2(214, 4)
	_side_info.size = Vector2(98, 48)
	_side_info.visible = false
	_text_panel.add_child(_side_info)
	_hint = UIKit.label("", 6, UIKit.MUTED)
	_hint.position = Vector2(150, 113)
	_hint.size = Vector2(166, 8)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_hint)
	_set_hint(false)


func _add_platform(pos: Vector2, sz: Vector2) -> void:
	var p := Panel.new()
	p.position = pos
	p.size = sz
	var sb := UIKit.box(UIKit.BG_DARK, UIKit.BG_DARK.darkened(0.15), 1)
	sb.set_corner_radius_all(int(sz.y / 2))
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(p)


func _make_sprite(pos: Vector2) -> Dictionary:
	var root := Control.new()
	root.position = pos
	root.size = Vector2(64, 64)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var box := Panel.new()
	box.size = Vector2(56, 56)
	box.position = Vector2(4, 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	var initials := UIKit.label("", 16)
	initials.size = Vector2(56, 34)
	initials.position = Vector2(0, 4)
	initials.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(initials)
	var small := UIKit.label("", 6)
	small.size = Vector2(56, 10)
	small.position = Vector2(0, 40)
	small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(small)
	var tex := FighterSprite.new()
	tex.visible = false
	root.add_child(tex)
	return {"root": root, "box": box, "initials": initials, "small": small, "tex": tex, "home": pos, "uid": ""}


func _make_info(pos: Vector2, player: bool) -> Dictionary:
	var p := Panel.new()
	p.position = pos
	p.size = Vector2(134, 40) if player else Vector2(128, 36)
	p.add_theme_stylebox_override("panel", UIKit.box(UIKit.PAPER, UIKit.INK, 2, 3, 2))
	add_child(p)
	var nm := UIKit.label("", 8)
	nm.position = Vector2(5, 1)
	nm.size = Vector2(88, 11)
	nm.clip_text = true
	p.add_child(nm)
	var tag := PanelContainer.new()
	tag.position = Vector2(p.size.x - 34, 3)
	tag.custom_minimum_size = Vector2(30, 9)
	var tl := UIKit.label("", 6)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_child(tl)
	p.add_child(tag)
	var hpl := UIKit.label("HP", 6, UIKit.WARN.darkened(0.3))
	hpl.position = Vector2(5, 13)
	p.add_child(hpl)
	var bar_bg := ColorRect.new()
	bar_bg.position = Vector2(18, 16)
	bar_bg.size = Vector2(p.size.x - 26, 4)
	bar_bg.color = Color("d0d4d0")
	p.add_child(bar_bg)
	var bar := ColorRect.new()
	bar.position = bar_bg.position
	bar.size = bar_bg.size
	p.add_child(bar)
	var num := UIKit.label("", 7)
	num.position = Vector2(5, 21)
	p.add_child(num)
	var lv := UIKit.label("", 7)
	lv.position = Vector2(56, 21)
	p.add_child(lv)
	var dots := HBoxContainer.new()
	dots.position = Vector2(p.size.x - 50, 24)
	dots.add_theme_constant_override("separation", 1)
	p.add_child(dots)
	return {"panel": p, "name": nm, "tag": tag, "tag_label": tl, "bar": bar, "bar_w": bar_bg.size.x, "num": num, "dots": dots, "level": lv}


# ================================================================== drawing

func _sync_display() -> void:
	for side in 2:
		_disp_uid[side] = state.fighter(side).uid
		for f in state.teams[side]:
			_disp_hp[(f as Fighter).uid] = (f as Fighter).hp
	_draw_all()


func _draw_all() -> void:
	for side in 2:
		_draw_side(side)


func _set_hint(back: bool) -> void:
	_hint.text = ("Esc: back    " if back else "") + "Tab: Stone chart    L: messages"


func _draw_side(side: int) -> void:
	var f := state.get_by_uid(str(_disp_uid[side]))
	if f == null:
		return
	if _bar_tween[side] != null and (_bar_tween[side] as Tween).is_valid():
		(_bar_tween[side] as Tween).kill()
	var hp := int(_disp_hp.get(f.uid, f.hp))
	var ui: Dictionary = _info[side]
	(ui["name"] as Label).text = f.def.name
	(ui["tag"] as PanelContainer).add_theme_stylebox_override("panel", UIKit.box(Stones.color(f.def.stone), UIKit.INK, 1, 1, 0))
	var tl: Label = ui["tag_label"]
	tl.text = Stones.code(f.def.stone)
	tl.add_theme_color_override("font_color", UIKit.INK if UIKit.DARK_TEXT_STONES.has(f.def.stone) else Color.WHITE)
	(ui["level"] as Label).text = "Lv%d" % f.level
	_set_bar(side, hp, f.max_hp)
	var dots: HBoxContainer = ui["dots"]
	for ch in dots.get_children():
		dots.remove_child(ch)
		ch.queue_free()
	for t in state.teams[side]:
		var tf: Fighter = t
		var r := ColorRect.new()
		r.custom_minimum_size = Vector2(5, 5)
		r.color = Color("48b860") if int(_disp_hp.get(tf.uid, tf.hp)) > 0 else Color("b0b4b0")
		dots.add_child(r)
	var sp: Dictionary = _sprite[side]
	if str(sp["uid"]) != _look_key(f):
		if str(sp["uid"]).get_slice("|", 0) != f.uid:
			_stop_fade(side)
		sp["uid"] = _look_key(f)
		_set_sprite_look(sp, f)
	(sp["root"] as Control).modulate = Color(1, 1, 1, 1) if hp > 0 else Color(1, 1, 1, 0)


func _set_bar(side: int, hp: int, maxhp: int) -> void:
	var ui: Dictionary = _info[side]
	var bar: ColorRect = ui["bar"]
	bar.size.x = float(ui["bar_w"]) * clampf(float(hp) / float(maxhp), 0.0, 1.0)
	bar.color = UIKit.hp_color(hp, maxhp)
	(ui["num"] as Label).text = "%d / %d" % [hp, maxhp]


## Which picture a fighter should have right now (changes when it transforms).
func _look_key(f: Fighter) -> String:
	return "%s|%s" % [f.uid, "T" if f.transformed else "N"]


func _set_sprite_look(sp: Dictionary, f: Fighter) -> void:
	var tex: FighterSprite = sp["tex"]
	var box: Panel = sp["box"]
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
			tex.visible = true
			box.visible = false
			return
		push_warning("%s: %s" % [path, problem])
	tex.set_sheet(null)
	tex.visible = false
	tex.visible = false
	box.visible = true
	var sb := UIKit.box(Stones.color(f.def.stone).lightened(0.25), Color("e0a020") if f.transformed else UIKit.INK, 3 if f.transformed else 1)
	sb.set_corner_radius_all(10 if f.def.kind == "humanmon" else 24)
	box.add_theme_stylebox_override("panel", sb)
	var words := f.def.name.replace("The ", "").split(" ")
	var ini := ""
	for w in words:
		if w != "":
			ini += w.substr(0, 1)
	(sp["initials"] as Label).text = ini.substr(0, 2)
	(sp["small"] as Label).text = "(transformed)" if f.transformed else "(no art yet)"


# ================================================================== messages + playback

func _play(events: Array) -> void:
	_busy = true
	_clear_menu()
	# Damage events whose hit is shown early, during the attack animation: index -> already shown?
	var early: Dictionary = {}
	for i in events.size():
		var e: Dictionary = events[i]
		var t := str(e["type"])
		match t:
			"send_out", "switch":
				var side := int(e["side"])
				_disp_uid[side] = str(e["uid"])
				_draw_side(side)
				_pop_in(side)
				_sfx("send_out")
			"move":
				var side := int(e["side"])
				_sfx("attack")
				if MOVE_SFX.has(str(e.get("move", ""))):
					_sfx(MOVE_SFX[str(e["move"])])
				_lunge(side)
				_anim(side, "attack")
				# Like FireRed: the target gets hit while "X used Y!" is on screen.
				var di := _damage_for_move(events, i)
				if di >= 0:
					early[di] = false
					if _reduced():
						_apply_damage(events[di], early, di)
					else:
						get_tree().create_timer(HIT_DELAY).timeout.connect(_apply_damage.bind(events[di], early, di))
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
				_show_transform(e)
			"heal":
				_sfx("heal")
				_show_heal(e)
			"restore":
				_sfx("heal")
			"dodged":
				_sfx("dodge")
				_hop(int(e["side"]))
			"counter":
				var by := int(e["by_side"])
				_lunge(by)
				_anim(by, "attack")
				_apply_damage(e, {}, -1)
			"charge":
				_sfx("charge")
			"ko":
				_sfx("faint")
				_faint(int(e["side"]))
			"victory":
				_music_stop()
				_sfx("victory")
			"defeat":
				_music_stop()
				_sfx("defeat")
		var txt := str(e.get("text", ""))
		if txt != "":
			log_lines.append(txt)
			await _say(txt)
	_busy = false


## Signature sounds for some moves (played on top of the attack whoosh). See main.SFX_PACK.
const MOVE_SFX := {"laser": "laser", "mega_beam": "laser", "web_shot": "web_shot", "web_storm": "web_shot",
	"widows_bite": "widows_bite", "sting_shot": "widows_bite"}


## Seconds after an attack starts until the hit lands (the attack sheet's release frame is frame 3 of 6 at 10 fps).
const HIT_DELAY := 0.3


## The damage event caused by the move event at `move_index`, or -1.
func _damage_for_move(events: Array, move_index: int) -> int:
	for j in range(move_index + 1, events.size()):
		var t := str(events[j]["type"])
		if t == "damage":
			return j
		if t in ["move", "charge", "switch", "send_out", "guard", "dodged"]:
			return -1
	return -1


## Shows one damage event (HP bar drain + hurt animation) exactly once.
func _apply_damage(e: Dictionary, early: Dictionary, idx: int) -> void:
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
	match str(e.get("effect", "")):
		Stones.SUPER:
			_sfx("hit_super")
		Stones.WEAK:
			_sfx("hit_weak")
		_:
			_sfx("hit")
	_anim(side, "hurt")
	_hit(side, from, int(e["hp_after"]))


func _sfx(sound_name: String) -> void:
	if main != null and main.has_method("sfx"):
		main.call("sfx", sound_name)


func _anim(side: int, anim_name: String) -> void:
	var tex: FighterSprite = _sprite[side]["tex"]
	if tex.visible and tex.has_sheet():
		tex.play(anim_name)


func _has_sheet(side: int) -> bool:
	var tex: FighterSprite = _sprite[side]["tex"]
	return tex.visible and tex.has_sheet()


## Transform: a white flash, the new look (transform sheet), and the HP cost drains from the bar.
func _show_transform(e: Dictionary) -> void:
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
		return
	var tw := create_tween()
	tw.tween_property(root, "modulate", Color(3, 3, 3, 1), 0.15)
	tw.tween_callback(func():
		sp["uid"] = _look_key(f)
		_set_sprite_look(sp, f))
	tw.tween_property(root, "modulate", Color(1, 1, 1, 1), 0.35)
	if _bar_tween[side] != null and (_bar_tween[side] as Tween).is_valid():
		(_bar_tween[side] as Tween).kill()
	var bt := create_tween()
	bt.tween_method(func(v: float): _set_bar(side, int(round(v)), f.max_hp), float(from), float(e["hp_after"]), 0.5)
	_bar_tween[side] = bt


## Potion / Revive: the HP bar fills up (only if that Humanmon is the one on screen).
func _show_heal(e: Dictionary) -> void:
	var side := int(e["side"])
	var uid := str(e["uid"])
	var from := int(_disp_hp.get(uid, 0))
	_disp_hp[uid] = int(e["hp_after"])
	if uid != str(_disp_uid[side]):
		_draw_side(side)   # refresh the team dots (a revived Humanmon turns green again)
		return
	var f := state.get_by_uid(uid)
	if _reduced():
		_set_bar(side, int(e["hp_after"]), f.max_hp)
		return
	if _bar_tween[side] != null and (_bar_tween[side] as Tween).is_valid():
		(_bar_tween[side] as Tween).kill()
	var bt := create_tween()
	bt.tween_method(func(v: float): _set_bar(side, int(round(v)), f.max_hp), float(from), float(e["hp_after"]), 0.5)
	_bar_tween[side] = bt


## Dodge: a quick jump out of the way.
func _hop(side: int) -> void:
	if _reduced():
		return
	var root: Control = _sprite[side]["root"]
	var home: Vector2 = _sprite[side]["home"]
	var tw := create_tween()
	tw.tween_property(root, "position", home + Vector2(-10 if side == 0 else 10, -10), 0.1)
	tw.tween_property(root, "position", home, 0.15)


func _guard_flash(side: int) -> void:
	if _reduced():
		return
	var root: Control = _sprite[side]["root"]
	var tw := create_tween()
	tw.tween_property(root, "modulate:r", 0.55, 0.12)
	tw.parallel().tween_property(root, "modulate:g", 0.8, 0.12)
	tw.tween_property(root, "modulate:r", 1.0, 0.25)
	tw.parallel().tween_property(root, "modulate:g", 1.0, 0.25)


func _say(txt: String) -> void:
	mode = "message"
	_set_hint(false)
	_side_info.visible = false
	_msg.text = txt
	_msg.size.x = 290
	_arrow.visible = true
	_waiting = true
	_wait_frame = Engine.get_process_frames()
	await advance
	_arrow.visible = false


func _do_advance() -> void:
	if not _waiting or Engine.get_process_frames() == _wait_frame:
		return
	_waiting = false
	advance.emit()


func _reduced() -> bool:
	return bool((main.get("settings") as Dictionary).get("reduced_motion", false))


func _lunge(side: int) -> void:
	if _reduced():
		return
	var root: Control = _sprite[side]["root"]
	var home: Vector2 = _sprite[side]["home"]
	var dir := Vector2(8, -4) if side == 0 else Vector2(-8, 4)
	var tw := create_tween()
	tw.tween_property(root, "position", home + dir, 0.08)
	tw.tween_property(root, "position", home, 0.12)


func _hit(side: int, from: int, to: int) -> void:
	var f := state.get_by_uid(str(_disp_uid[side]))
	var maxhp := f.max_hp if f != null else 1
	var root: Control = _sprite[side]["root"]
	if _reduced():
		_set_bar(side, to, maxhp)
		return
	if _bar_tween[side] != null and (_bar_tween[side] as Tween).is_valid():
		(_bar_tween[side] as Tween).kill()
	var tw := create_tween()
	tw.tween_method(func(v: float): _set_bar(side, int(round(v)), maxhp), float(from), float(to), 0.5)
	_bar_tween[side] = tw
	if _has_sheet(side):
		return
	var blink := create_tween()
	for i in 3:
		blink.tween_property(root, "modulate:a", 0.2, 0.06)
		blink.tween_property(root, "modulate:a", 1.0, 0.06)


func _faint(side: int) -> void:
	var root: Control = _sprite[side]["root"]
	var home: Vector2 = _sprite[side]["home"]
	if _has_sheet(side):
		# Play the knock-out animation, hold the last pose for a moment, then fade away.
		_anim(side, "defeat")
		_stop_fade(side)
		var ft := create_tween()
		_fade_tween[side] = ft
		ft.tween_interval(FighterSprite.duration("defeat") + 0.4)
		ft.tween_property(root, "modulate:a", 0.0, 0.3)
		return
	if _reduced():
		root.modulate.a = 0.0
		return
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(root, "position", home + Vector2(0, 20), 0.35)
	tw.tween_property(root, "modulate:a", 0.0, 0.35)


func _stop_fade(side: int) -> void:
	if _fade_tween[side] != null and (_fade_tween[side] as Tween).is_valid():
		(_fade_tween[side] as Tween).kill()
	_fade_tween[side] = null


func _pop_in(side: int) -> void:
	_stop_fade(side)
	var root: Control = _sprite[side]["root"]
	root.position = _sprite[side]["home"]
	if _reduced():
		root.modulate.a = 1.0
		return
	root.modulate.a = 0.0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.25)


# ================================================================== after a turn

func _after_events() -> void:
	_sync_display()
	if state.result == "victory" and not _xp_done and main != null and main.has_method("award_xp"):
		_xp_done = true
		_busy = true
		var msgs: Array = main.call("award_xp", state, party_ids)
		for m in msgs:
			var txt := str(m)
			if txt.contains("grew to level"):
				_sfx("level_up")
			log_lines.append(txt)
			await _say(txt)
		_busy = false
	if state.result != "":
		_show_end()
	elif state.phase == "replace":
		_show_team(true)
	else:
		_show_main()


func _clear_menu() -> void:
	for ch in _menu_area.get_children():
		_menu_area.remove_child(ch)
		ch.queue_free()
	_side_info.visible = false
	_side_info.position = Vector2(214, 4)
	_side_info.size = Vector2(98, 48)


func _button(text: String, pos: Vector2, sz: Vector2, cb: Callable, enabled: bool = true) -> Button:
	var b := UIKit.button(text, 8)
	b.position = pos
	b.custom_minimum_size = sz
	# Size must be set after the button joins the screen (before that the default theme makes it taller).
	b.ready.connect(func(): b.size = sz)
	b.disabled = not enabled
	b.pressed.connect(func():
		if _busy or _waiting:
			return
		cb.call())
	b.focus_entered.connect(func(): _last_focus = b)
	return b


func _grid(buttons: Array, cols: int) -> void:
	# keyboard neighbours for a simple grid
	for i in buttons.size():
		var b: Button = buttons[i]
		if i % cols > 0:
			b.focus_neighbor_left = b.get_path_to(buttons[i - 1])
		if i % cols < cols - 1 and i + 1 < buttons.size():
			b.focus_neighbor_right = b.get_path_to(buttons[i + 1])
		if i - cols >= 0:
			b.focus_neighbor_top = b.get_path_to(buttons[i - cols])
		if i + cols < buttons.size():
			b.focus_neighbor_bottom = b.get_path_to(buttons[i + cols])


func _show_main() -> void:
	mode = "main"
	_clear_menu()
	_set_hint(false)
	_arrow.visible = false
	_msg.text = "What will %s do?" % state.fighter(0).def.name
	_msg.size.x = 112
	# Six buttons (ideas.txt): FIGHT GUARD SPECIAL / TEAM ITEMS YIELD
	var items := [
		["FIGHT", func(): _show_fight(), true],
		["GUARD", func(): _show_guard(), true],
		["SPECIAL", func(): _show_special(), true],
		["TEAM", func(): _show_team(false), true],
		["ITEMS", func(): _show_items(), true],
		["YIELD", func(): _show_confirm_quit(), true],
	]
	var buttons: Array = []
	for i in items.size():
		var b := _button(str(items[i][0]), Vector2(122 + (i % 3) * 63, 6 + (i / 3) * 23), Vector2(61, 20), items[i][1], bool(items[i][2]))
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		_menu_area.add_child(b)
		buttons.append(b)
	_grid(buttons, 3)
	(buttons[0] as Button).grab_focus()


func _show_fight() -> void:
	mode = "fight"
	_clear_menu()
	_set_hint(true)
	_msg.text = ""
	_side_info.visible = true
	var buttons: Array = []
	var opts := BattleEngine.move_options(state)
	for i in opts.size():
		var o: Dictionary = opts[i]
		var m: MoveDef = o["move"]
		var b := _button(m.name, Vector2(6 + (i % 2) * 103, 6 + (i / 2) * 23), Vector2(101, 20), _do_action.bind({"kind": "move", "move": m.id}), bool(o["enabled"]))
		b.focus_entered.connect(_show_move_info.bind(m, int(o["pp"])))
		b.mouse_entered.connect(_show_move_info.bind(m, int(o["pp"])))
		_menu_area.add_child(b)
		buttons.append(b)
	_grid(buttons, 2)
	var first: Button = null
	for b in buttons:
		if not (b as Button).disabled:
			first = b
			break
	if first == null:
		first = buttons[0]
	first.grab_focus()


## Owner rule (ideas.txt): the effect of a move on the enemy is NOT shown before you pick it.
## Like FireRed, you only see the Stone and uses here; "It's super effective!" appears after the hit.
func _show_move_info(m: MoveDef, pp: int) -> void:
	var me := state.fighter(0)
	var t := "%s  " % UIKit.stone_bb(m.stone)
	t += "Uses %d/%d\n" % [pp, m.pp] if pp >= 0 else "Never runs out\n"
	t += "Power %d" % m.power
	if m.stone == me.def.stone:
		t += "  [color=#2e9d4a]+bonus[/color]"
	_side_info.text = t


func _show_guard() -> void:
	mode = "guard"
	_clear_menu()
	_set_hint(true)
	_msg.text = ""
	_side_info.visible = true
	var buttons: Array = []
	var opts := BattleEngine.guard_options(state)
	for i in opts.size():
		var o: Dictionary = opts[i]
		var b := _button(_guard_label(o), Vector2(6 + (i % 2) * 103, 6 + (i / 2) * 23), Vector2(101, 20),
			_do_action.bind({"kind": "guard", "style": str(o["style"])}), bool(o["enabled"]))
		b.focus_entered.connect(_show_special_info.bind(o))
		b.mouse_entered.connect(_show_special_info.bind(o))
		_menu_area.add_child(b)
		buttons.append(b)
	_grid(buttons, 2)
	var first: Button = null
	for b in buttons:
		if not (b as Button).disabled:
			first = b
			break
	var shown: Dictionary = opts[buttons.find(first)] if first != null else opts[0]
	_show_special_info(shown)
	if first == null:
		_msg.text = "Can't guard right now."
		var back := _button("Back (Esc)", Vector2(232, 30), Vector2(76, 18), func(): _show_main())
		_menu_area.add_child(back)
		first = back
	first.grab_focus()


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


func _show_special() -> void:
	mode = "special"
	_clear_menu()
	_set_hint(true)
	_msg.text = ""
	_side_info.visible = true
	_side_info.size = Vector2(196, 48)
	_side_info.position = Vector2(114, 4)
	var buttons: Array = []
	var opts := BattleEngine.special_options(state)
	for i in opts.size():
		var o: Dictionary = opts[i]
		var b := _button(str(o["name"]), Vector2(6, 6 + i * 23), Vector2(101, 20), _do_action.bind({"kind": str(o["id"])}), bool(o["enabled"]))
		b.focus_entered.connect(_show_special_info.bind(o))
		b.mouse_entered.connect(_show_special_info.bind(o))
		_menu_area.add_child(b)
		buttons.append(b)
	_grid(buttons, 1)
	_show_special_info(opts[0])
	(buttons[0] as Button).grab_focus()


func _show_special_info(o: Dictionary) -> void:
	var t := str(o["info"])
	if str(o["reason"]) != "":
		t += "\n[color=#c8423a]%s[/color]" % o["reason"]
	_side_info.text = t


func _show_items() -> void:
	mode = "items"
	_clear_menu()
	_set_hint(true)
	var opts := BattleEngine.item_options(state)
	if opts.is_empty():
		_msg.text = "Your bag is empty."
		_msg.size.x = 200
		var back := _button("Back (Esc)", Vector2(232, 30), Vector2(76, 18), func(): _show_main())
		_menu_area.add_child(back)
		back.grab_focus()
		return
	_msg.text = ""
	_side_info.visible = true
	var buttons: Array = []
	for i in opts.size():
		var o: Dictionary = opts[i]
		var it: ItemDef = o["item"]
		var b := _button("%s x%d" % [it.name, int(o["count"])], Vector2(6 + (i % 2) * 103, 6 + (i / 2) * 23), Vector2(101, 20), _show_item_target.bind(it.id))
		b.add_theme_font_size_override("font_size", 7)
		b.focus_entered.connect(func(): _side_info.text = it.description)
		b.mouse_entered.connect(func(): _side_info.text = it.description)
		_menu_area.add_child(b)
		buttons.append(b)
	_grid(buttons, 2)
	(buttons[0] as Button).grab_focus()


func _show_item_target(item_id: String) -> void:
	var it := content.get_item(item_id)
	var opts := BattleEngine.item_targets(state, item_id)
	if it.kind == "restore_uses":
		var me := state.fighter(0)
		var o: Dictionary = opts[me.index]
		if not bool(o["enabled"]):
			await _say("Can't use %s on %s (%s)." % [it.name, me.def.name, o["reason"]])
			_show_items()
			return
		_show_item_move(item_id, me.index)
		return
	mode = "item_target"
	_team_panel("Use %s on who?" % it.name, opts, func(o: Dictionary): return _do_action.bind({"kind": "item", "item": item_id, "target": int(o["index"])}), func(): _show_items())


func _show_item_move(item_id: String, target: int) -> void:
	mode = "item_move"
	_clear_menu()
	_set_hint(true)
	_msg.text = ""
	_side_info.visible = true
	_side_info.text = "Refill which move?"
	var f: Fighter = state.teams[0][target]
	var buttons: Array = []
	for i in f.moves.size():
		var m := content.get_move(f.moves[i])
		var left := int(f.pp[m.id])
		var b := _button("%s %d/%d" % [m.name, left, m.pp], Vector2(6 + (i % 2) * 103, 6 + (i / 2) * 23), Vector2(101, 20),
			_do_action.bind({"kind": "item", "item": item_id, "target": target, "move": m.id}), left < m.pp)
		b.add_theme_font_size_override("font_size", 7)
		_menu_area.add_child(b)
		buttons.append(b)
	_grid(buttons, 2)
	for b in buttons:
		if not (b as Button).disabled:
			(b as Button).grab_focus()
			break


## A big list of your team over the battle screen. `make_cb(option)` returns what pressing a name does.
func _team_panel(prompt: String, opts: Array, make_cb: Callable, on_back: Callable) -> void:
	_clear_menu()
	_msg.text = prompt
	_msg.size.x = 220
	var p := Panel.new()
	p.position = Vector2(-2, -118)
	p.size = Vector2(316, 116)
	p.add_theme_stylebox_override("panel", UIKit.box(UIKit.PAPER, UIKit.INK, 2, 3, 2))
	_menu_area.add_child(p)
	var title := UIKit.label("YOUR TEAM", 8)
	title.position = Vector2(6, 2)
	p.add_child(title)
	var buttons: Array = []
	for i in opts.size():
		var o: Dictionary = opts[i]
		var f: Fighter = o["fighter"]
		var txt := "%s  %s  HP %d/%d" % [f.def.name, Stones.code(f.def.stone), f.hp, f.max_hp]
		if str(o["reason"]) != "":
			txt += "  (%s)" % o["reason"]
		var b := _button(txt, Vector2(6 + (i % 2) * 153, 14 + (i / 2) * 22), Vector2(151, 20), make_cb.call(o), bool(o["enabled"]))
		b.add_theme_font_size_override("font_size", 7)
		p.add_child(b)
		buttons.append(b)
	_grid(buttons, 2)
	var first: Button = null
	for b in buttons:
		if not (b as Button).disabled:
			first = b
			break
	if on_back.is_valid():
		var back := _button("Back (Esc)", Vector2(232, 30), Vector2(76, 18), on_back)
		_menu_area.add_child(back)
		if first == null:
			first = back
	if first != null:
		first.grab_focus()


func _show_team(forced: bool) -> void:
	mode = "replace" if forced else "team"
	var prompt := "Who will you send out next?" if forced else "Switch to who? Switching uses your turn."
	var make_cb := func(o: Dictionary) -> Callable:
		if forced:
			return _do_replace.bind(int(o["index"]))
		return _do_action.bind({"kind": "switch", "to": int(o["index"])})
	_team_panel(prompt, BattleEngine.team_options(state), make_cb, Callable() if forced else func(): _show_main())


func _show_confirm_quit() -> void:
	mode = "confirm_quit"
	_clear_menu()
	_msg.text = "Run away from this battle?" if story else "Yield and go back to the arena?"
	_msg.size.x = 150
	var no := _button("NO, keep fighting", Vector2(164, 6), Vector2(146, 20), func(): _show_main())
	var yes := _button("YES, run away" if story else "YES, yield", Vector2(164, 29), Vector2(146, 20), func(): _leave(true))
	_menu_area.add_child(no)
	_menu_area.add_child(yes)
	_grid([no, yes], 1)
	no.grab_focus()


func _show_end() -> void:
	mode = "end"
	_clear_menu()
	_msg.text = {"victory": "YOU WON!", "defeat": "You lost this time.", "draw": "It's a draw."}.get(state.result, state.result)
	_msg.add_theme_color_override("font_color", UIKit.GOOD if state.result == "victory" else UIKit.BAD)
	_msg.size.x = 150
	if story:
		var cont := _button("Continue", Vector2(164, 17), Vector2(146, 20), func(): _leave(false))
		_menu_area.add_child(cont)
		_grid([cont], 1)
		cont.grab_focus()
		return
	var again := _button("Fight again", Vector2(164, 6), Vector2(146, 20), func(): main.call("start_battle", party_ids, encounter_id))
	var back := _button("Back to Arena", Vector2(164, 29), Vector2(146, 20), func(): main.call("show_arena"))
	_menu_area.add_child(again)
	_menu_area.add_child(back)
	_grid([again, back], 1)
	again.grab_focus()


func _music_stop() -> void:
	if main != null and main.has_method("music"):
		main.call("music", "")


## Leaves the battle: back to town in Story Mode, otherwise back to the arena.
func _leave(fled: bool) -> void:
	if fled:
		_sfx("run_away")
	if story:
		main.call("story_battle_done", state, fled)
	else:
		main.call("show_arena")


# ================================================================== actions

func _do_action(action: Dictionary) -> void:
	if _busy:
		return
	var err := BattleEngine.check_action(state, action)
	if err != "":
		await _say(err)
		_show_main()
		return
	_busy = true
	var ev := BattleEngine.take_turn(state, action)
	await _play(ev)
	_after_events()


func _do_replace(index: int) -> void:
	if _busy:
		return
	_busy = true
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
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_close_overlay()
		return
	if _waiting and (event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel")):
		get_viewport().set_input_as_handled()
		_do_advance()
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		match mode:
			"fight", "team", "confirm_quit", "special", "items", "guard":
				_show_main()
			"item_target", "item_move":
				_show_items()


func _input(event: InputEvent) -> void:
	if _overlay_kind == "log" and UIKit.scroll_rich(_log_rich, event):
		get_viewport().set_input_as_handled()


func _toggle_overlay(kind: String) -> void:
	if _overlay != null:
		var same := _overlay_kind == kind
		_close_overlay()
		if same:
			return
	_overlay_kind = kind
	var p := PanelContainer.new()
	p.position = Vector2(6, 6)
	p.size = Vector2(308, 168)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay = p
	add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	if kind == "chart":
		_build_chart(v)
	else:
		v.add_child(UIKit.label("MESSAGES THIS BATTLE  (Up/Down to scroll)", 8))
		_log_rich = UIKit.rich(7)
		_log_rich.bbcode_enabled = false
		_log_rich.custom_minimum_size = Vector2(300, 134)
		_log_rich.scroll_active = true
		_log_rich.scroll_following = true
		_log_rich.mouse_filter = Control.MOUSE_FILTER_STOP
		_log_rich.text = "\n".join(log_lines)
		v.add_child(_log_rich)
	var close := UIKit.button("Close (Esc)", 8)
	close.custom_minimum_size = Vector2(80, 14)
	close.pressed.connect(_close_overlay)
	v.add_child(close)
	close.call_deferred("grab_focus")


func _build_chart(v: VBoxContainer) -> void:
	v.add_child(UIKit.label("STONE CHART: attacking Stone (left) vs defender (top)", 8))
	var g := GridContainer.new()
	g.columns = 7
	g.add_theme_constant_override("h_separation", 1)
	g.add_theme_constant_override("v_separation", 1)
	v.add_child(g)
	var corner := UIKit.label("", 6)
	corner.custom_minimum_size = Vector2(40, 13)
	g.add_child(corner)
	for d in Stones.WHEEL:
		var tag := UIKit.stone_tag(d, 7)
		tag.custom_minimum_size = Vector2(40, 13)
		g.add_child(tag)
	for a in Stones.WHEEL:
		var tag := UIKit.stone_tag(a, 7)
		tag.custom_minimum_size = Vector2(40, 13)
		g.add_child(tag)
		for d in Stones.WHEEL:
			var eff := Stones.effect(a, d)
			var cell := PanelContainer.new()
			var col := Color("bfe8bf") if eff == Stones.SUPER else (Color("f2c9c4") if eff == Stones.WEAK else UIKit.PAPER)
			cell.add_theme_stylebox_override("panel", UIKit.box(col, Color("b0b4b0"), 1, 1, 0))
			cell.custom_minimum_size = Vector2(40, 13)
			var l := UIKit.label("x2" if eff == Stones.SUPER else ("x1/2" if eff == Stones.WEAK else "x1"), 7)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cell.add_child(l)
			g.add_child(cell)
	v.add_child(UIKit.label("Green x2 = super effective.  Red x1/2 = not very effective.\nPLAIN moves (Punch, Kick...) are x1 on everyone.\nA move with the same Stone as its user gets a x1.5 bonus.", 7))


func _close_overlay() -> void:
	if _overlay != null:
		_overlay.queue_free()
	_overlay = null
	_overlay_kind = ""
	if _last_focus != null and is_instance_valid(_last_focus) and _last_focus.is_inside_tree():
		_last_focus.call_deferred("grab_focus")
