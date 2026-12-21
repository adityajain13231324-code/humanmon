class_name Trade
extends RefCounted
## Trading heroes with a friend online (scripts/net/trade_screen.gd runs the screen; this is the save side).
##
## One hero for one hero. The hero you get takes the exact spot of the hero you give (the same team slot, or the
## same PC box slot), so your team never shrinks, never overflows and is never empty. The hero arrives with its
## level, XP and four moves, at full HP.
## A save keeps one of each hero. Getting a hero you already have still works (owner, Dec 21 2026: "still be able to
## trade"): the two join into one. The stronger copy's level, XP and moves stay, it heals, and it keeps its own spot.
## If the hero you gave was in your team and your copy was in the PC, your copy moves up into that team slot. If
## both were in the team, the team gets one smaller (never empty: your copy is still in it).


## Every hero you have (team first, then the PC).
static func owned(story: Dictionary) -> Array:
	var out: Array = []
	for id in story.get("party", []):
		out.append(str(id))
	for id in story.get("box", []):
		if not out.has(str(id)):
			out.append(str(id))
	return out


## What you could give: [{"id", "where" ("team"/"PC"), "level", "ok", "reason", "they_have"}]. Every hero can be
## offered; "they_have" only says the friend already has one (theirs and yours then join into one).
static func offer_list(story: Dictionary, friend_owned: Array) -> Array:
	var out: Array = []
	var party: Array = story.get("party", [])
	for id in owned(story):
		out.append({"id": id, "where": "team" if party.has(id) else "PC", "level": Progression.level_of(story, id),
			"ok": true, "reason": "", "they_have": friend_owned.has(id)})
	return out


## Would getting this hero join a copy you already have? (Not when it's the same hero you give.)
static func joins_copy(story: Dictionary, give_id: String, get_id: String) -> bool:
	return get_id != give_id and owned(story).has(get_id)


## The hero as it travels to the friend: level, XP and its four moves.
static func record(story: Dictionary, content: ContentDB, id: String) -> Dictionary:
	var rec: Dictionary = (story.get("humanmons", {}) as Dictionary).get(id, {})
	var out := {"id": id, "lv": Progression.level_of(story, id), "xp": int(rec.get("xp", 0))}
	if content != null and content.characters.has(id):
		out["mv"] = Array(Progression.moveset_of(story, content, id))
	return out


## A record from the network, checked. {} if it isn't a real, tradeable hero.
static func clean_record(content: ContentDB, rec: Variant) -> Dictionary:
	if typeof(rec) != TYPE_DICTIONARY:
		return {}
	var id := str((rec as Dictionary).get("id", ""))
	if not content.characters.has(id):
		return {}
	var d := content.get_character(id)
	if d.kind != "humanmon" or d.preview_only:
		return {}
	var entry := Story.clean_progress_entry({"level": (rec as Dictionary).get("lv", 1), "xp": (rec as Dictionary).get("xp", 0), "moves": (rec as Dictionary).get("mv", [])})
	return {"id": id, "lv": int(entry["level"]), "xp": int(entry["xp"]), "mv": entry.get("moves", [])}


## "" if this trade can happen in this save, otherwise why not.
static func problem(story: Dictionary, give_id: String, get_rec: Dictionary) -> String:
	if not owned(story).has(give_id):
		return "You don't have that hero any more."
	var get_id := str(get_rec.get("id", ""))
	if get_id == "":
		return "Pick a hero first."
	return ""


## Swaps the heroes in this save. Returns "" when done, or the problem (and then nothing changed).
static func apply(story: Dictionary, give_id: String, get_rec: Dictionary) -> String:
	var why := problem(story, give_id, get_rec)
	if why != "":
		return why
	var get_id := str(get_rec["id"])
	if joins_copy(story, give_id, get_id):
		return _join(story, give_id, get_rec)
	var party: Array = story.get_or_add("party", [])
	var i := party.find(give_id)
	if i >= 0:
		party[i] = get_id
	else:
		var pages := Story.box_layout(story)
		var at := Story.box_address(pages, give_id)
		if at.x < 0:
			return "You don't have that hero any more."
		pages[at.x][at.y] = get_id
		Story.sync_box(story, pages)
	var heroes: Dictionary = story.get_or_add("humanmons", {})
	heroes.erase(give_id)
	var rec := {"level": clampi(int(get_rec.get("lv", 1)), 1, Progression.MAX_LEVEL), "xp": maxi(0, int(get_rec.get("xp", 0)))}
	if get_rec.get("mv") is Array and not (get_rec["mv"] as Array).is_empty():
		rec["moves"] = (get_rec["mv"] as Array).duplicate()
	heroes[get_id] = rec
	(story.get_or_add("hp", {}) as Dictionary).erase(give_id)
	(story.get_or_add("hp", {}) as Dictionary).erase(get_id)   # arrives at full HP
	Story.clear_pp(story, [give_id, get_id])
	var caught: Array = story.get_or_add("caught", [])
	if not caught.has(get_id):
		caught.append(get_id)
	Story.note_seen(story, get_id)
	return ""


## You get a hero you already have: the hero you give leaves, and the two copies of the one you get join into one.
static func _join(story: Dictionary, give_id: String, get_rec: Dictionary) -> String:
	var get_id := str(get_rec["id"])
	var party: Array = story.get_or_add("party", [])
	var pages := Story.box_layout(story)
	var gi := party.find(give_id)
	if gi >= 0:
		if party.has(get_id):
			party.remove_at(gi)   # both in the team: the team keeps your copy (never empty, it is still there)
		else:
			var at := Story.box_address(pages, get_id)   # your copy was in the PC: it moves up into the team slot
			if at.x >= 0:
				pages[at.x][at.y] = ""
			party[gi] = get_id
	else:
		var at := Story.box_address(pages, give_id)
		if at.x < 0:
			return "You don't have that hero any more."
		pages[at.x][at.y] = ""
	Story.sync_box(story, pages)
	var heroes: Dictionary = story.get_or_add("humanmons", {})
	heroes.erase(give_id)
	var mine: Dictionary = heroes.get(get_id, {})
	var lv := clampi(int(get_rec.get("lv", 1)), 1, Progression.MAX_LEVEL)
	var xp := maxi(0, int(get_rec.get("xp", 0)))
	var my_lv := int(mine.get("level", 1))
	if lv > my_lv or (lv == my_lv and xp > int(mine.get("xp", 0))):
		var rec := {"level": lv, "xp": xp}
		if get_rec.get("mv") is Array and not (get_rec["mv"] as Array).is_empty():
			rec["moves"] = (get_rec["mv"] as Array).duplicate()
		heroes[get_id] = rec
	(story.get_or_add("hp", {}) as Dictionary).erase(give_id)
	(story.get_or_add("hp", {}) as Dictionary).erase(get_id)   # the joined hero is healed
	Story.clear_pp(story, [give_id, get_id])
	var caught: Array = story.get_or_add("caught", [])
	if not caught.has(get_id):
		caught.append(get_id)
	Story.note_seen(story, get_id)
	return ""
