class_name GrandLibrary
extends RefCounted
## The Clockspire Grand Library's puzzles (Chapter 3). The rooms are drawn by tools/make_grand_library.py.
##
## The Stacks' great clock has a crank. Each turn moves its hour on: 3, 6, 9, 12, then 3 again. The hour is kept as
## one story flag, library_hour_6 / _9 / _12 (none of them means 3). The Stacks' moving shelves are map overlays with
## "blocks" cells that show or hide on those flags, so turning the crank rolls them along their rails:
##   6   the west shelf rolls down and opens the west nook (a lost page)
##   9   the east shelf rolls down and opens the east nook (a lost page)
##   12  the low shelf in front of the red-spined books rolls back, so the red book can be reached
## Pulling the red book sets library_secret_open: a narrow bookcase swings in and shows the hidden reading room
## (the last page). Archivist Odile's talk takes the three pages back (library_pages_returned), which opens the
## stairs to the Observatory.

const HOURS := [3, 6, 9, 12]
const HOUR_FLAGS := {6: "library_hour_6", 9: "library_hour_9", 12: "library_hour_12"}
const SECRET_FLAG := "library_secret_open"
const RETURNED_FLAG := "library_pages_returned"
const PAGE_FLAGS := ["pickup_library_page_1", "pickup_library_page_2", "pickup_library_page_3"]
const STARTED_FLAG := "library_quest_started"

const TURN_LINES := {
	3: ["Clunk... clunk. The hands sweep round to three o'clock.", "With a long rumble, every shelf in the Stacks rolls back to where it started."],
	6: ["Clunk. The hands point to six o'clock.", "On the west side of the room, a tall shelf grinds down its brass rail."],
	9: ["Clunk. The hands point to nine o'clock.", "On the east side of the room, a tall shelf rolls away along its rail."],
	12: ["Clunk. Both hands point straight up: twelve o'clock.", "The low shelf in front of the red-spined books rolls back a step."],
}


static func handles(sign_id: String) -> bool:
	return sign_id in ["library_dial", "library_red_book"]


static func hour(story: Dictionary) -> int:
	for h in [6, 9, 12]:
		if Story.has(story, HOUR_FLAGS[h]):
			return h
	return 3


static func set_hour(story: Dictionary, h: int) -> void:
	for k in HOUR_FLAGS:
		Story.set_flag(story, HOUR_FLAGS[k], int(k) == h)


static func next_hour(h: int) -> int:
	var i := HOURS.find(h)
	return HOURS[(maxi(i, 0) + 1) % HOURS.size()]


static func pages_found(story: Dictionary) -> int:
	var n := 0
	for f in PAGE_FLAGS:
		if Story.has(story, f):
			n += 1
	return n


static func use(sign_id: String, main: Node, ow: Node) -> void:
	match sign_id:
		"library_dial":
			await _dial(main, ow)
		"library_red_book":
			await _red_book(main, ow)


static func _dial(main: Node, ow: Node) -> void:
	var story: Dictionary = ow.get("story")
	var dialog = ow.get("dialog")
	var h := hour(story)
	var prompt := "The great clock of the Stacks reads %d o'clock. A brass crank juts from its side." % h
	var choice: int = await dialog.choose(["TURN THE CRANK", "LEAVE IT"], 1, prompt, "")
	if choice != 0:
		return
	var nh := next_hour(h)
	set_hour(story, nh)
	main.call("sfx", "clock_chime")
	main.call("sfx", "shelf_roll")
	ow.call("_refresh_overlays", true)
	ow.call("_save")
	await dialog.say(TURN_LINES[nh])


static func _red_book(main: Node, ow: Node) -> void:
	var story: Dictionary = ow.get("story")
	var dialog = ow.get("dialog")
	if Story.has(story, SECRET_FLAG):
		await dialog.say(["The red book sits a little crooked now, as if it's pleased with itself."])
		return
	await dialog.say(["One red spine sticks out further than the rest. Its title is worn away, except for a tiny clock face."])
	var choice: int = await dialog.choose(["PULL IT", "LEAVE IT"], 1, "Pull the red book?", "")
	if choice != 0:
		return
	Story.set_flag(story, SECRET_FLAG)
	main.call("sfx", "stone_socket")
	main.call("sfx", "shelf_roll")
	ow.call("_refresh_overlays", true)
	ow.call("_save")
	await dialog.say(["Click. Something behind the wall gives way.",
		"Beside the stairs, a narrow bookcase swings inward. Candlelight flickers in the dark behind it."])
