extends SceneTree
## Chapter 1 "Six Stones" rules: money, heroes who join by trust, the PC box, Stones waking, Mart prices.
## Pure data checks (no screens). docs/CHAPTER1_SIX_STONES.md
var failures := 0
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", message)


func _run() -> void:
	var content := ContentDB.new()
	content.load_files(ContentDB.DEFAULT_FILES)
	_check(content.is_valid(), "Content loads")

	# --- money
	var story := Story.new_story("Stones QA")
	_check(Story.money(story) == Story.START_MONEY, "A new story starts with G300")
	_check(not Story.spend(story, 301) and Story.money(story) == 300, "Can't spend more than you have")
	_check(Story.spend(story, 120) and Story.money(story) == 180, "Spending takes the price")
	Story.add_money(story, Story.MAX_MONEY * 2)
	_check(Story.money(story) == Story.MAX_MONEY, "Money is capped")
	_check(Story.clean({"name": "Old"}, content)["money"] == Story.START_MONEY, "Saves from before money get the starting G300")
	_check(Story.clean({"money": -50}, content)["money"] == 0 and Story.clean({"money": "lots"}, content)["money"] == Story.START_MONEY, "Bad money values are cleaned")

	# --- heroes who join by trust
	story = Story.new_story("Stones QA")
	Story.give_starter(story, "iron_man")
	_check(Story.recruit(story, "spider_man", 10) == "party", "Spider-Man joins the team")
	_check(Progression.level_of(story, "spider_man") == 10 and (story["caught"] as Array).has("spider_man"), "He joins at the promised level and counts as linked")
	_check(Story.recruit(story, "spider_man", 10) == "", "Nobody joins twice")
	_check(Story.recruit(story, "kratos", 20) == "party" and Progression.level_of(story, "kratos") == 20, "Kratos joins at Lv 20 (he fought at Lv 30)")
	for id in ["thor", "batman", "flash", "black_widow"]:
		if (story["party"] as Array).size() < Story.MAX_PARTY:
			Story.add_caught(story, id, 5, 10)
	_check((story["party"] as Array).size() == Story.MAX_PARTY, "Team is full")
	_check(Story.recruit(story, "deadpool", 8) == "box" and (story["box"] as Array).has("deadpool"), "A seventh hero goes to the PC box")

	# --- PC box swaps
	_check(Story.box_swap(story, "thor", "deadpool"), "Swap a team member with the box")
	_check((story["party"] as Array).has("deadpool") and (story["box"] as Array).has("thor") and not (story["box"] as Array).has("deadpool"), "Swap moved both")
	_check(not Story.box_swap(story, "", "thor"), "Can't withdraw into a full team")
	_check(Story.box_swap(story, "flash", ""), "Deposit into the box")
	_check(Story.box_swap(story, "", "thor"), "Withdraw when there is room")
	var solo := Story.new_story("Solo")
	Story.give_starter(solo, "iron_man")
	_check(not Story.box_swap(solo, "iron_man", ""), "The last partner always stays with you")
	var saved := Story.clean(story, content)
	_check(saved["box"] == story["box"] and saved["party"] == story["party"], "Team and box survive a save clean")
	_check(Story.clean({"box": ["nobody", 5]}, content)["box"] == [], "Unknown box entries are dropped")

	# --- Stones wake when Wardens fall
	var s2 := Story.new_story("Wardens")
	_check(Story.awake_stones(s2).is_empty(), "Stones start dim")
	_check(Story.awaken_for_flag(s2, "route1_mara_won") == "", "An ordinary win wakes nothing")
	_check(Story.awaken_for_flag(s2, "sable_ink_warden_defeated") == "reality", "The Ink Warden wakes the Reality Stone")
	_check(Story.has(s2, "stone_awake_any") and Story.awake_stones(s2) == ["reality"], "Kratos's flag is set once any Stone wakes")
	_check(Story.awaken_for_flag(s2, "sable_ink_warden_defeated") == "", "A Stone only wakes once")
	var legacy := Story.clean({"flags": {"sable_ink_warden_defeated": true}}, content)
	_check(Story.stone_awake(legacy, "reality"), "Old saves that beat the Warden get the Reality Stone awake")

	# --- the maps put the heroes where the chapter says
	var kogane := TownMap.load_file("res://data/maps/kogane_crossing.json")
	var spidey := {}
	for n in kogane.npcs:
		if str(n["id"]) == "kogane_spider_man":
			spidey = n
	_check(str(spidey.get("event", "")) == "trust_battle" and str(spidey.get("victory_flag", "")) == "spider_man_trusted" and int(spidey.get("join_level", 0)) == 10, "Spider-Man waits on the shrine court")
	var route1 := TownMap.load_file("res://data/maps/route1.json")
	var kratos := {}
	for n in route1.npcs:
		if str(n["id"]) == "route1_kratos":
			kratos = n
	_check(int(kratos.get("level", 0)) == 30 and int(kratos.get("join_level", 0)) == 20 and str(kratos.get("event_if", "")) == "stone_awake_any" and not kratos.has("show_if"), "Kratos: always at the pedestals at Lv 30, joins at Lv 20, his test opens only after a Stone wakes")
	_check(content.encounters.has("trust_spider_man") and content.encounters.has("pedestal_kratos") and content.encounters.has("kogane_kaito"), "Chapter encounters exist")
	var wild: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/wild_humanmons.json"))
	var in_grass := false
	for area in wild["areas"].values():
		for c in area["pool"]:
			in_grass = in_grass or str(c["id"]) in ["spider_man", "kratos"]
	_check(not in_grass, "Trust heroes never appear in the grass")
	_check(Story.MAPS.has("kogane_mart") and TownMap.load_file("res://data/maps/kogane_mart.json").errors.is_empty(), "Kogane Mart map loads")

	# --- Mart prices
	var shops := ShopScreen.load_shops()
	_check(shops.has("hopewell") and shops.has("kogane"), "Both Marts have stock")
	for sid in shops:
		for g in shops[sid]["stock"]:
			_check(content.items.has(str(g["id"])) and int(g["price"]) > 0, "%s sells a real item at a real price (%s)" % [sid, g["id"]])
	_check(ShopScreen.sell_price("small_potion") == ShopScreen.price_of("small_potion") / 2, "Selling pays half")
	_check(ShopScreen.price_of("nothing") == 0, "Unknown items have no price")

	print("SIX STONES: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
