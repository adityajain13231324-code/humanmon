class_name HeroCodex
extends RefCounted
## The Humandex's records: which Humanmons exist in Story Mode and where, how well you know each one,
## Professor Hale's field notes (data/story/codex.json) and his rewards for linking more of them.

const PATH := "res://data/story/codex.json"
const FIELD_PATH := "res://data/story/wild_humanmons.json"
## Heroes who join by trust rather than in the grass (docs/CHAPTER1_SIX_STONES.md), and Minato, who joins
## when you clear the Pagoda Trial (scripts/game/pagoda.gd).
const TRUST_HEROES := {"spider_man": "Kogane Shrine (trust test)", "kratos": "Route 1 Pedestals",
		"minato": "Kogane Pagoda (the roof)", "dio_brando": "Clockspire plaza (trust test)"}

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
		_data = parsed if parsed is Dictionary else {}
	return _data


## {"ids": [...in Humandex order], "where": {id: [place names]}}.
static func catalog(db: ContentDB) -> Dictionary:
	var ids: Array[String] = []
	var where := {}
	var add := func(id: String, spot: String) -> void:
		var spec := db.get_character(id)
		if spec == null or spec.kind != "humanmon":
			return
		if not ids.has(id):
			ids.append(id)
		var spots: Array = where.get_or_add(id, [])
		if not spots.has(spot):
			spots.append(spot)
	for id in Story.STARTERS:
		add.call(id, "Hale Lab (starter)")
	for id in TRUST_HEROES:
		add.call(id, str(TRUST_HEROES[id]))
	var field: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIELD_PATH)) if FileAccess.file_exists(FIELD_PATH) else null
	if field is Dictionary:
		# home areas first (they set the Humandex order), then the areas a hero only visits now and then
		for visitors in [false, true]:
			for area: Dictionary in field.get("areas", {}).values():
				for candidate: Dictionary in area.get("pool", []):
					if bool(candidate.get("visitor", false)) == visitors:
						add.call(str(candidate.get("id", "")), str(area.get("name", "Wild")) + when_text(str(candidate.get("when", ""))))
	return {"ids": ids, "where": where}


## " (night)" / " (rain)" after an area that only has this hero at night or in the rain.
static func when_text(when: String) -> String:
	return {"night": " (night)", "rain": " (rain)", "day": " (day)"}.get(when, "")


## Where you first saw a hero you haven't linked yet ("" if not recorded).
static func seen_near(story: Dictionary, id: String) -> String:
	if observed(story, id) != 1:
		return ""
	return str((story.get("seen_where", {}) as Dictionary).get(id, ""))


## 0 = never met, 1 = seen, 2 = linked (on your team or in the PC).
static func observed(story: Dictionary, id: String) -> int:
	if (story.get("party", []) as Array).has(id) or (story.get("caught", []) as Array).has(id) or (story.get("humanmons", {}) as Dictionary).has(id):
		return 2
	return 1 if (story.get("field_seen", []) as Array).has(id) else 0


static func linked_count(story: Dictionary, db: ContentDB) -> int:
	var n := 0
	for id: String in catalog(db)["ids"]:
		n += int(observed(story, id) == 2)
	return n


static func entry(id: String) -> String:
	return str((data().get("entries", {}) as Dictionary).get(id, ""))


static func _goal(reward: Dictionary, total: int) -> int:
	return total if str(reward.get("linked", "")) == "all" else int(reward.get("linked", 0))


## The next reward still to earn: {"goal": n, "items": {...}} or {} when all are sent.
static func next_reward(story: Dictionary, db: ContentDB) -> Dictionary:
	var total: int = (catalog(db)["ids"] as Array).size()
	for reward: Dictionary in data().get("rewards", []):
		if not Story.has(story, str(reward.get("flag", ""))):
			var out := reward.duplicate()
			out["goal"] = _goal(reward, total)
			return out
	return {}


## Sends every reward the player has earned: adds the items to the bag, sets the flag and returns Hale's notes.
static func claim_rewards(story: Dictionary, db: ContentDB) -> Array[String]:
	var notes: Array[String] = []
	var total: int = (catalog(db)["ids"] as Array).size()
	var linked := linked_count(story, db)
	for reward: Dictionary in data().get("rewards", []):
		var flag := str(reward.get("flag", ""))
		if flag == "" or Story.has(story, flag) or linked < _goal(reward, total):
			continue
		var bag: Dictionary = story.get_or_add("bag", {})
		var names: Array[String] = []
		for item_id in (reward.get("items", {}) as Dictionary):
			var item := db.get_item(str(item_id))
			if item == null:
				continue
			var n := int(reward["items"][item_id])
			bag[item_id] = mini(99, int(bag.get(item_id, 0)) + n)
			names.append("%s x%d" % [item.name, n])
		Story.set_flag(story, flag)
		notes.append("Prof. Hale: %s (%s)" % [str(reward.get("note", "")), ", ".join(names)])
	return notes
