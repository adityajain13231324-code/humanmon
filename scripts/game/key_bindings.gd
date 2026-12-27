class_name KeyBindings
extends RefCounted
## The keys and controller buttons for each action, and the player's own choices from OPTIONS > CONTROLS > Change keys
## (owner, 2026-12-20: "tell them spacebar to talk and interact, and have a controls tab ... for custom").
##
## Each action has:
##   fixed - keys that always work and can't be changed (Enter confirms, Esc goes back, the arrow keys move), so a
##           player can never lock themselves out of the menus
##   keys  - the changeable keys; the first one is the key the game names in its hints ("Space: talk")
##   pad   - the changeable controller buttons
## The player's choices live in settings["keys"] = {action: [physical keycodes]} and settings["pad"] = {action:
## [button indexes]}; an action that isn't there uses its defaults. apply() rebuilds the InputMap from them. The
## defaults below match project.godot, so a game without choices plays exactly as before.

const ACTIONS := [
	["ui_accept", "Talk / OK"],
	["ui_cancel", "Back"],
	["field_menu", "Menu"],
	["field_run", "Run"],
	["field_map", "Town Map"],
	["ui_up", "Up"],
	["ui_down", "Down"],
	["ui_left", "Left"],
	["ui_right", "Right"],
	["toggle_log", "Battle log"],
	["matchup_ref", "Stone chart"],
]

const DEFAULTS := {
	"ui_accept": {"fixed": [KEY_ENTER, KEY_KP_ENTER], "keys": [KEY_SPACE, KEY_Z], "pad": [JOY_BUTTON_A]},
	"ui_cancel": {"fixed": [KEY_ESCAPE], "keys": [KEY_X], "pad": [JOY_BUTTON_B]},
	"field_menu": {"fixed": [KEY_ESCAPE], "keys": [], "pad": [JOY_BUTTON_START]},
	"field_run": {"fixed": [], "keys": [KEY_SHIFT], "pad": [JOY_BUTTON_X]},
	"field_map": {"fixed": [], "keys": [KEY_M], "pad": [JOY_BUTTON_BACK]},
	"ui_up": {"fixed": [KEY_UP], "keys": [KEY_W], "pad": [JOY_BUTTON_DPAD_UP]},
	"ui_down": {"fixed": [KEY_DOWN], "keys": [KEY_S], "pad": [JOY_BUTTON_DPAD_DOWN]},
	"ui_left": {"fixed": [KEY_LEFT], "keys": [KEY_A], "pad": [JOY_BUTTON_DPAD_LEFT]},
	"ui_right": {"fixed": [KEY_RIGHT], "keys": [KEY_D], "pad": [JOY_BUTTON_DPAD_RIGHT]},
	"toggle_log": {"fixed": [], "keys": [KEY_L], "pad": [JOY_BUTTON_RIGHT_SHOULDER]},
	"matchup_ref": {"fixed": [], "keys": [KEY_TAB], "pad": [JOY_BUTTON_LEFT_SHOULDER]},
}

## Keys that can never be given to an action (the screen keys and the menu keys).
const RESERVED := [KEY_F11, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_META, KEY_CAPSLOCK]

const PAD_NAMES := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y", JOY_BUTTON_BACK: "Back",
	JOY_BUTTON_START: "Start", JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3", JOY_BUTTON_DPAD_UP: "D-pad Up",
	JOY_BUTTON_DPAD_DOWN: "D-pad Down", JOY_BUTTON_DPAD_LEFT: "D-pad Left", JOY_BUTTON_DPAD_RIGHT: "D-pad Right",
	JOY_BUTTON_GUIDE: "Home",
}

## The settings in use (main.settings), so the key hints anywhere in the game can name the player's own keys.
static var _settings: Dictionary = {}


static func label_of(action: String) -> String:
	for a: Array in ACTIONS:
		if a[0] == action:
			return str(a[1])
	return action


static func keys(settings: Dictionary, action: String) -> Array:
	var mine: Variant = (settings.get("keys", {}) as Dictionary).get(action) if typeof(settings.get("keys")) == TYPE_DICTIONARY else null
	return (mine as Array).duplicate() if mine is Array else (DEFAULTS[action]["keys"] as Array).duplicate()


static func pads(settings: Dictionary, action: String) -> Array:
	var mine: Variant = (settings.get("pad", {}) as Dictionary).get(action) if typeof(settings.get("pad")) == TYPE_DICTIONARY else null
	return (mine as Array).duplicate() if mine is Array else (DEFAULTS[action]["pad"] as Array).duplicate()


static func key_name(code: int) -> String:
	match code:
		KEY_SPACE: return "Space"
		KEY_ESCAPE: return "Esc"
		KEY_ENTER: return "Enter"
		KEY_KP_ENTER: return "Num Enter"
		KEY_UP: return "Up arrow"
		KEY_DOWN: return "Down arrow"
		KEY_LEFT: return "Left arrow"
		KEY_RIGHT: return "Right arrow"
	var shown := code
	# (the browser's display server can't map keyboard layouts and logs an error each time it is asked)
	if DisplayServer.get_name() != "headless" and not OS.has_feature("web"):
		var mapped := DisplayServer.keyboard_get_keycode_from_physical(code)
		if mapped != KEY_NONE:
			shown = mapped
	return OS.get_keycode_string(shown)


static func pad_name(button: int) -> String:
	return str(PAD_NAMES.get(button, "Button %d" % button))


## What the player is holding, so every hint names the right control: "keyboard", "touch" (the browser's on-screen
## buttons) or "pad" (the last button pressed was on a controller). Tests can set it directly.
static var device := ""

## The on-screen button names in the browser touch layout (web/shell/touch.js).
const TOUCH_NAMES := {"ui_accept": "OK", "ui_cancel": "Back", "field_menu": "Menu", "field_run": "Run",
	"ui_up": "Up", "ui_down": "Down", "ui_left": "Left", "ui_right": "Right", "field_map": "the map button"}


static func current_device() -> String:
	if device == "":
		device = "keyboard"
		if OS.has_feature("web") and Engine.has_singleton("JavaScriptBridge"):
			var js: Object = Engine.get_singleton("JavaScriptBridge")
			if bool(js.call("eval", "document.documentElement.classList.contains('hm-touch')", true)):
				device = "touch"
	return device


## main._input calls this: a controller button switches the hints to controller names, a real key press back to
## keys. The touch buttons send key presses, so touch stays touch.
static func note_event(event: InputEvent) -> void:
	var now := current_device()
	if event is InputEventJoypadButton and event.pressed and now != "pad":
		device = "pad"
	elif event is InputEventKey and event.pressed and now == "pad":
		device = "keyboard"


## The key the game names for an action in its hints: the player's first changeable key, else a fixed one.
## On touch it names the on-screen button, with a controller the controller button.
static func hint(action: String, settings: Variant = null) -> String:
	var s: Dictionary = settings if settings is Dictionary else _settings
	match current_device():
		"touch":
			if TOUCH_NAMES.has(action):
				return str(TOUCH_NAMES[action])
		"pad":
			var buttons := pads(s, action)
			if not buttons.is_empty():
				return pad_name(int(buttons[0]))
	var list := keys(s, action)
	if list.is_empty():
		list = DEFAULTS[action]["fixed"]
	return key_name(int(list[0])) if not list.is_empty() else "-"


## Puts the player's keys into a line: {talk} (confirm / talk), {back}, {run}, {menu}. Lines without them are unchanged.
static func fill(text: String, settings: Variant = null) -> String:
	if text.find("{") < 0:
		return text
	return text.replace("{talk}", hint("ui_accept", settings)).replace("{back}", hint("ui_cancel", settings)) \
		.replace("{run}", hint("field_run", settings)).replace("{menu}", hint("field_menu", settings))


## Every key and button of an action, for the Change keys screen: "Space / Z  ·  Enter" and "A".
static func describe(settings: Dictionary, action: String) -> String:
	var parts: Array = []
	for k in keys(settings, action):
		parts.append(key_name(int(k)))
	var fixed: Array = []
	for k in DEFAULTS[action]["fixed"]:
		if int(k) != KEY_KP_ENTER:
			fixed.append(key_name(int(k)))
	var out := " / ".join(parts)
	if not fixed.is_empty():
		out = (out + "  +  " if out != "" else "") + " / ".join(fixed)
	return out


static func describe_pad(settings: Dictionary, action: String) -> String:
	var parts: Array = []
	for b in pads(settings, action):
		parts.append(pad_name(int(b)))
	return " / ".join(parts) if not parts.is_empty() else "-"


## Gives `code` to `action` (it replaces that action's changeable keys). A key another action uses moves over to
## this one when that action still has a key left; otherwise it isn't taken. Returns "" when done, or why not.
static func bind_key(settings: Dictionary, action: String, code: int) -> String:
	if RESERVED.has(code):
		return "%s always does its own job. Pick another key." % key_name(code)
	for a: Array in ACTIONS:
		var other: String = a[0]
		if other == action:
			continue
		if (DEFAULTS[other]["fixed"] as Array).has(code):
			return "%s is always %s. Pick another key." % [key_name(code), str(a[1])]
	var moved := ""
	for a: Array in ACTIONS:
		var other: String = a[0]
		if other == action:
			continue
		var theirs := keys(settings, other)
		if theirs.has(code):
			if theirs.size() == 1 and (DEFAULTS[other]["fixed"] as Array).is_empty():
				return "%s is the only key for %s. Change that one first." % [key_name(code), str(a[1])]
			theirs.erase(code)
			(settings.get_or_add("keys", {}) as Dictionary)[other] = theirs
			moved = str(a[1])
	(settings.get_or_add("keys", {}) as Dictionary)[action] = [code]
	_tidy(settings)
	return "" if moved == "" else "Moved %s from %s." % [key_name(code), moved]


## Gives controller button `button` to `action`, the same way as bind_key.
static func bind_pad(settings: Dictionary, action: String, button: int) -> String:
	var moved := ""
	for a: Array in ACTIONS:
		var other: String = a[0]
		if other == action:
			continue
		var theirs := pads(settings, other)
		if theirs.has(button):
			if theirs.size() == 1:
				return "%s is the only button for %s. Change that one first." % [pad_name(button), str(a[1])]
			theirs.erase(button)
			(settings.get_or_add("pad", {}) as Dictionary)[other] = theirs
			moved = str(a[1])
	(settings.get_or_add("pad", {}) as Dictionary)[action] = [button]
	_tidy(settings)
	return "" if moved == "" else "Moved %s from %s." % [pad_name(button), moved]


static func reset(settings: Dictionary) -> void:
	settings.erase("keys")
	settings.erase("pad")


static func is_default(settings: Dictionary) -> bool:
	return not settings.has("keys") and not settings.has("pad")


## Drops choices that are the same as the defaults, so a save only holds real changes.
static func _tidy(settings: Dictionary) -> void:
	for kind in ["keys", "pad"]:
		if typeof(settings.get(kind)) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = settings[kind]
		for action in d.keys():
			if d[action] == DEFAULTS[action][kind]:
				d.erase(action)
		if d.is_empty():
			settings.erase(kind)


## Cleans what a save file says (SaveGame): known actions, whole-number codes, a few per action.
static func clean(data: Variant, kind: String) -> Dictionary:
	var out := {}
	if typeof(data) != TYPE_DICTIONARY:
		return out
	for action in data:
		if not DEFAULTS.has(str(action)) or typeof(data[action]) != TYPE_ARRAY:
			continue
		var list: Array = []
		for v in data[action]:
			if (typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT) and int(v) > 0 and int(v) < 1 << 24 and not list.has(int(v)) and list.size() < 3:
				if kind == "keys" and RESERVED.has(int(v)):
					continue
				list.append(int(v))
		if not list.is_empty():
			out[str(action)] = list
	return out


## Rebuilds the InputMap for every action from the defaults and the player's choices. Stick and trigger events
## (joypad motion) stay as project.godot has them.
static func apply(settings: Dictionary) -> void:
	_settings = settings
	for a: Array in ACTIONS:
		var action: String = a[0]
		if not InputMap.has_action(action):
			continue
		for ev in InputMap.action_get_events(action):
			if ev is InputEventKey or ev is InputEventJoypadButton:
				InputMap.action_erase_event(action, ev)
		for code in (DEFAULTS[action]["fixed"] as Array) + keys(settings, action):
			var k := InputEventKey.new()
			k.physical_keycode = int(code)
			InputMap.action_add_event(action, k)
		for b in pads(settings, action):
			var j := InputEventJoypadButton.new()
			j.button_index = int(b)
			j.device = -1
			InputMap.action_add_event(action, j)
