extends SceneTree
## Hold Z to speed through dialogue: a held key reads a conversation much faster, a tap works as before,
## and a choice still waits for a fresh press. Clock-based (real seconds), normal text speed.
## Run: "$G" --headless --path . -s res://tests/dialogue_hold_test.gd
const LINES := [
	"Mom: Morning, sleepyhead! Breakfast is on the table, and it's getting cold.",
	"Mom: Professor Hale called twice already. Something about a signal last night.",
	"Mom: He sounded excited. You know how he gets when the lab machines beep.",
	"Mom: Take a jacket. The wind off Route 1 is sharp this time of year.",
	"Mom: And be home before dark, or I'm sending the neighbours to find you!",
]
## A quick reader taps this long after a line finishes typing.
const TAP_DELAY := 0.4

var checks := 0
var failures := 0
var box: DialogueBox
var _done := false
var _picked := -1
var _choose_done := false


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", why)


func now() -> float:
	return Time.get_ticks_msec() / 1000.0


func key(down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_Z
	e.physical_keycode = KEY_Z
	e.pressed = down
	Input.parse_input_event(e)
	if down:
		Input.action_press("ui_accept")
	else:
		Input.action_release("ui_accept")


func _say_all() -> void:
	_done = false
	await box.say(LINES)
	_done = true


func _choose() -> void:
	_choose_done = false
	_picked = await box.choose(["YES", "NO"], 1, "Ready to go?")
	_choose_done = true


func _run() -> void:
	box = DialogueBox.new()
	root.add_child(box)
	await process_frame
	# 1. A quick reader: tap TAP_DELAY seconds after each line finishes.
	_say_all()
	var start := now()
	var taps := 0
	while not _done and now() - start < 30.0:
		await process_frame
		if not bool(box.get("_typing")) and not _done:
			var finished := now()
			while now() - finished < TAP_DELAY:
				await process_frame
			key(true)
			await process_frame
			await process_frame
			key(false)
			taps += 1
	var tapped := now() - start
	check(_done and taps == LINES.size(), "tapping reads one line per tap (%d taps)" % taps)
	await process_frame
	# 2. Holding Z the whole time.
	_say_all()
	start = now()
	key(true)
	while not _done and now() - start < 30.0:
		await process_frame
	var held := now() - start
	key(false)
	check(_done, "holding Z finishes the conversation by itself")
	check(held < tapped * 0.4, "holding reads 5 lines in under 40%% of a quick reader's time (%.2f s vs %.2f s)" % [held, tapped])
	print("tap-reading %.2f s, holding %.2f s (%.0f%%)" % [tapped, held, 100.0 * held / tapped])
	await process_frame
	# 3. A single tap still only finishes the line, it does not jump ahead.
	_say_all()
	await process_frame
	await process_frame
	key(true)
	await process_frame
	key(false)
	var t0 := now()
	while now() - t0 < 0.6:
		await process_frame
	check(not _done and not bool(box.get("_typing")) and box.get("_label").text.begins_with("Morning"), "a tap finishes the first line and waits")
	box.abort()
	while box.active:
		await process_frame
	# 4. A choice never gets picked by a held key.
	key(true)   # pressed (and held) before the choice appears, as when holding through the last line
	await process_frame
	await process_frame
	_choose()
	t0 = now()
	while now() - t0 < 1.2:
		await process_frame
	check(not _choose_done, "a held key does not pick a YES/NO choice")
	key(false)
	await process_frame
	key(true)
	await process_frame
	key(false)
	await process_frame
	check(_choose_done and _picked == 0, "a fresh press picks the choice")
	print("DIALOGUE HOLD: %d checks, %d failures" % [checks, failures])
	box.queue_free()
	quit(1 if failures > 0 else 0)
