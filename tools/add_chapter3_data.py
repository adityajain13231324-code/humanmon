"""Chapter 3 (the North Rail, Clockspire and the Stopped Tower): adds its battle and story data.

Safe to run again: every entry is replaced by id, nothing is added twice.

  data/characters/enemies.json      the Clock Warden (boss, Time Stone)
  data/moves/moves.json             its moves
  data/encounters/encounters.json   the Chapter 3 trainers, the Plank-Eater Blot, Dio's trust test, Jun's second
                                    battle and the Clock Warden
  data/story/wild_humanmons.json    wild heroes on the North Rail and in the Clock Garden, and what the new ones say
  data/story/shops.json             Gus's stall in Clockspire
  data/story/world_map.json         the North Rail and Clockspire on the Town Map
  data/story/journal.json           Chapter 2 and Chapter 3 in the Journal, and the Chapter 3 side quests
  data/story/codex.json             the Codex page for Dio Brando and the new wild heroes

Run: python tools/add_chapter3_data.py
"""
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def path(*p):
    return os.path.join(ROOT, *p)


def load(p):
    with open(path(*p), encoding='utf-8') as f:
        return json.load(f)


def save(p, d):
    with open(path(*p), 'w', encoding='utf-8', newline='\n') as f:
        json.dump(d, f, indent=1, ensure_ascii=False)
        f.write('\n')


def upsert(lst, entry, key='id'):
    for i, e in enumerate(lst):
        if e.get(key) == entry[key]:
            lst[i] = entry
            return
    lst.append(entry)


# ------------------------------------------------------------------ battles

CLOCK_WARDEN = {
    "id": "clock_warden", "sheet": "res://assets/battle/sheets/clock_warden.png", "name": "Clock Warden",
    "kind": "boss", "stone": "time", "hp": 270, "atk": 13, "def": 14, "spd": 10,
    "moves": ["bump", "hour_hand", "tick_lash"],
    "description": "Boss of the Stopped Tower. Every 4th turn it tolls midnight (GUARD that turn), and every 5th turn "
                   "its hands spin backwards and undo the damage you just did. Hit hard on the turns in between.",
    "charge_move": "midnight_toll", "charge_every": 4, "rewind_every": 5,
}

MOVES = [
    {"id": "hour_hand", "name": "Hour Hand", "stone": "time", "power": 55, "pp": 30,
     "description": "A brass clock hand the size of a door swings down like a sword."},
    {"id": "tick_lash", "name": "Tick Lash", "stone": "time", "power": 45, "pp": 30,
     "description": "Ink whips out in quick, even beats. Tick. Tick. Tick."},
    {"id": "midnight_toll", "name": "Midnight", "stone": "time", "power": 100, "pp": 30,
     "description": "The Clock Warden's huge attack. Twelve strokes of a bell you feel in your teeth. "
                    "It winds up the turn before."},
]

ENCOUNTERS = [
    {"id": "rail_plank_blot", "name": "The Plank-Eater Blot", "double": True,
     "enemies": ["scrawl_blot", "scrawl_blot"],
     "description": "Two ink Blots chewing the fresh planks of the North Rail's first span.", "story_only": True},
    {"id": "rail_rosa", "trainer": "Rosa", "name": "Jogger Rosa",
     "enemies": ["black_widow", "flash"],
     "description": "Rosa runs the rail line every morning, sleepers and all.", "story_only": True},
    {"id": "rail_otto", "trainer": "Otto", "name": "Signalman Otto",
     "enemies": ["boba_fett", "deadpool"],
     "description": "Otto has kept the north signal box for forty years and wants to see if you're worth a green light.",
     "story_only": True},
    {"id": "tower_florian", "trainer": "Florian", "name": "Bellringer Florian",
     "enemies": ["edward_elric", "boba_fett", "loki"],
     "description": "Florian rang the tower bells until the clock stopped. He's been stuck on the same stroke since.",
     "story_only": True},
    {"id": "tower_tock_blots", "name": "Tick and Tock Blots", "double": True,
     "enemies": ["scrawl_blot", "scrawl_blot", "scrawl_blot"],
     "description": "Ink Blots ticking in step with the dead pendulum.", "story_only": True},
    {"id": "trust_dio_brando", "trust": True, "name": "Dio Brando's Trust Test",
     "enemies": ["dio_brando"],
     "description": "Dio guards the Stopped Tower's door and won't step aside for anyone he hasn't measured himself. "
                    "Win and he joins the party.", "story_only": True},
    {"id": "clockspire_jun", "trainer": "Jun", "name": "Rival Jun",
     "enemies": ["edward_elric", "spider_man", "flash"],
     "description": "Jun's second battle, in the Clockspire plaza after the clocks start again.", "story_only": True},
    {"id": "oq_twins", "trainer": "Nell and Nate", "name": "Lamplighter Twins Nell and Nate", "double": True,
     "enemies": ["flash", "black_widow", "boba_fett", "loki"],
     "description": "The lamplighter's grandchildren. They do everything together, battles included: a double battle.",
     "story_only": True},
    {"id": "warden_echoes", "name": "BOSS: The Warden Echoes", "double": True,
     "enemies": ["ink_warden", "rift_warden"],
     "phases": [
         {"at_hp": 50, "text": "The echo flickers, then burns brighter. It isn't fading yet!",
          "effect": {"stat": "atk", "stages": 1, "target": "self"}},
     ],
     "description": "An optional fight in the Clock Room after the Warden falls: the ink remembers the Ink Warden and "
                    "the Rift Warden and sends both at once. A double battle. GUARD when they gather power.",
     "story_only": True},
    {"id": "clock_warden", "name": "BOSS: Clock Warden", "enemies": ["clock_warden"],
     "phases": [
         {"at_hp": 50, "text": "The Warden's pendulum swings faster! Its ticking doubles!",
          "effect": {"stat": "spd", "stages": 1, "target": "self"}},
         {"at_hp": 25, "text": "Cracks run across the Warden's face. Its hands sharpen into blades!",
          "effect": {"stat": "atk", "stages": 1, "target": "self"}},
     ],
     "description": "The Stopped Tower's Warden, guardian of the Time Stone. GUARD when it winds up, and don't waste "
                    "big hits the turn before its hands spin backwards.", "story_only": True},
]

# ------------------------------------------------------------------ wild heroes

WILD = {
    "north_rail": {"map": "north_rail", "name": "North Rail", "max_out": 2, "first_delay": 4, "respawn": [12, 24],
                   "stay": [70, 120], "level": [18, 21], "min_distance": 5,
                   "patches": [[4, 15, 5, 4], [25, 19, 6, 4], [5, 21, 4, 3]],
                   "pool": [{"id": "black_widow", "weight": 30, "mood": "shy"},
                            {"id": "flash", "weight": 26},
                            {"id": "hulk", "weight": 24, "mood": "proud"},
                            {"id": "deadpool", "weight": 17},
                            {"id": "darth_vader", "weight": 3, "when": "night"}]},
    "clockspire": {"map": "clockspire", "name": "Clock Garden", "max_out": 2, "first_delay": 5, "respawn": [14, 26],
                   "stay": [70, 120], "level": [20, 23], "min_distance": 5,
                   "patches": [[3, 29, 6, 3]],
                   "pool": [{"id": "aerith_gainsborough", "weight": 40, "mood": "shy"},
                            {"id": "black_widow", "weight": 26},
                            {"id": "loki", "weight": 31, "mood": "shy"},
                            {"id": "goku", "weight": 3, "mood": "proud"}]},
}

WILD_LINES = {
    "hulk": {"appear": ["Hulk: HULK SMASH PUNY TRAIN!", "Hulk: Hulk was here first. Hulk likes rocks."],
             "escape": ["Hulk: HA! Little stone not hold Hulk!", "Hulk: Hulk stronger than shiny rock!"],
             "caught": ["Hulk: ...Fine. Hulk come. But Hulk sits by window.", "Hulk: You strong. Hulk respects strong."],
             "flee": ["Hulk leapt clean over the signal box and was gone."]},
    "aerith_gainsborough": {
        "appear": ["Aerith: Oh! Hi! Sorry, I was talking to the flowers. They're the only things in town still growing.",
                   "Aerith: You can feel it too, right? Everything here is waiting for the next second."],
        "escape": ["Aerith: Not yet! I'm not done with this flowerbed.", "Aerith: Nice try. Let's keep going!"],
        "caught": ["Aerith: Okay. I'll come with you. Somebody has to keep you out of trouble.",
                   "Aerith: Let's go see what's past the tower. Together."],
        "flee": ["Aerith waved and slipped away between the hedges."]},
    "darth_vader": {"appear": ["Darth Vader: (slow, heavy breathing)", "Darth Vader: You have wandered far from your town, child."],
                    "escape": ["Darth Vader: Your lack of faith in that stone is well placed.", "Darth Vader: Impressive. Most impressive. But not enough."],
                    "caught": ["Darth Vader: ...Very well. I will see where this path leads.", "Darth Vader: You are stronger than you look."],
                    "flee": ["Darth Vader turned without a word and walked into the dark."]},
    "goku": {"appear": ["Goku: Hey! You look strong! Wanna spar? Just a little bit?", "Goku: Ooh, this town has the best bread. Fight first, then bread!"],
             "escape": ["Goku: Whoa! Almost got me there!", "Goku: Ha ha! Again, again!"],
             "caught": ["Goku: Alright! Let's train together!", "Goku: You really are strong. I'm in!"],
             "flee": ["Goku shot up into the sky, laughing."]},
}

SHOP = {"name": "GUS'S CLOCKSPIRE STALL", "stock": [
    {"id": "small_potion", "price": 100}, {"id": "big_potion", "price": 350}, {"id": "ether", "price": 300},
    {"id": "revive_shard", "price": 600}, {"id": "guard_tonic", "price": 200}, {"id": "swift_tonic", "price": 200},
    {"id": "wake_bell", "price": 150}]}

# ------------------------------------------------------------------ Town Map

PLACES = [
    {"id": "north_rail", "name": "North Rail", "kind": "route", "pos": [330, 148], "links": ["clockspire"],
     "locked": "north_rail_open",
     "blurb": "The washed-out rail line north of Kogane. Three broken spans: a creek, a gorge and a runaway cart.",
     "spots": ["Rail camp", "Hollow Gorge", "Signal box"]},
    {"id": "clockspire", "name": "Clockspire", "kind": "town", "pos": [366, 122], "links": [],
     "locked": "rail_span3_fixed",
     "blurb": "A clock town on the ridge. Every clock in it stopped at 4:17 on the night the star split.",
     "spots": ["The Stopped Tower", "Clock shop", "Bakery", "Humanmon nurse", "Clock Garden"]},
]

# ------------------------------------------------------------------ Journal

CHAPTER2 = {
    "id": "chapter2", "title": "Chapter 2: The Windline Ropeway",
    "summary": "Ink rode the wind down the Windline Ropeway and fouled its towers. Above it, the sky over the "
               "Skysteps has torn open.",
    "steps": [
        {"id": "letter", "goal": "Talk to Tetsu at the Windline Ropeway station.",
         "log": "Tetsu read you Old Pell's kite letter: gear first, brake second, cable last.",
         "where": "windline_ridge", "done": ["ropeway_quest_started|ropeway_fixed"]},
        {"id": "gear", "goal": "Follow the Cable Trail east. An ink blob sits on the Gearhouse doorstep.",
         "log": "Burst the blob on the Gearhouse and got the drive gear back.", "where": "windline_ridge",
         "show": ["ropeway_quest_started|ropeway_fixed"], "done": ["tower_gear_fixed|ropeway_fixed"]},
        {"id": "brake", "goal": "Use REVEAL on the hard ink at the windmill, then talk to Pip.",
         "log": "Freed Pip from the windmill. The brake is set.", "where": "windline_ridge",
         "show": ["tower_gear_fixed|ropeway_fixed"], "done": ["tower_windmill_fixed|ropeway_fixed"]},
        {"id": "cable", "goal": "Lift the cable back onto its wheel at the Anchor Cage.",
         "log": "Kratos lifted the cable back on at the Anchor Cage.", "where": "windline_ridge",
         "show": ["tower_windmill_fixed|ropeway_fixed"], "done": ["tower_anchor_fixed|ropeway_fixed"]},
        {"id": "ride", "goal": "Go back to the station and ride the ropeway up.",
         "log": "Rode the Windline Ropeway up to Skystep Haven.", "where": "skystep_haven",
         "show": ["tower_anchor_fixed|ropeway_fixed"], "done": ["visited:skystep_haven"]},
        {"id": "pell", "goal": "Find Old Pell in his workshop in Skystep Haven.",
         "log": "Pell told you about the Rift and opened the north bridge.", "where": "skystep_haven",
         "show": ["visited:skystep_haven"], "done": ["skysteps_open"]},
        {"id": "rift", "goal": "Climb the Skysteps to the stone ring and face the Rift Warden.",
         "log": "Beat the Rift Warden. The Space Stone woke up.", "where": "skysteps",
         "show": ["skysteps_open"], "done": ["rift_warden_defeated"]},
    ],
}

CHAPTER3 = {
    "id": "chapter3", "title": "Chapter 3: The Stopped Clock",
    "summary": "Old Pell's friend Tamsin keeps the clocks in Clockspire, up the north rail. She hasn't written since "
               "the star split.",
    "steps": [
        {"id": "kenta", "goal": "Talk to Rail Worker Kenta at the north end of Kogane Crossing.",
         "log": "Kenta opened the north road. Foreman Bram's crew is stuck at the broken spans.",
         "where": "kogane_crossing", "show": ["rift_warden_defeated"], "done": ["north_rail_open"]},
        {"id": "bram", "goal": "Find Foreman Bram at the rail camp on the North Rail.",
         "log": "Bram asked for help with three broken spans.", "where": "north_rail",
         "show": ["north_rail_open"], "done": ["rail_quest_started|rail_span3_fixed"]},
        {"id": "span1", "goal": "Something is eating the new planks at the creek. Chase it off.",
         "log": "Beat the Plank-Eater Blot. The creek span is fixed.", "where": "north_rail",
         "show": ["rail_quest_started|rail_span1_fixed"], "done": ["rail_span1_fixed"]},
        {"id": "span2", "goal": "The gorge bridge is gone. Use STEP (Space Stone) to cross and tie Sumi's guide line.",
         "log": "Stepped across Hollow Gorge. Sumi's crew bridged it.", "where": "north_rail",
         "show": ["rail_span1_fixed"], "done": ["rail_span2_fixed"]},
        {"id": "span3", "goal": "A runaway cart blocks the last span. Help Pike move it.",
         "log": "Moved the runaway cart. The North Rail reaches Clockspire.", "where": "north_rail",
         "show": ["rail_span2_fixed"], "done": ["rail_span3_fixed"]},
        {"id": "town", "goal": "Walk up into Clockspire. Every clock there says 4:17.",
         "log": "Reached Clockspire, where the same minute keeps happening.", "where": "clockspire",
         "show": ["rail_span3_fixed"], "done": ["visited:clockspire"]},
        {"id": "tamsin", "goal": "Find Tamsin, Pell's friend. She keeps the clock shop.",
         "log": "Tamsin gave you the key to the Stopped Tower.", "where": "clockspire",
         "show": ["visited:clockspire"], "done": ["tower_key"]},
        {"id": "dio", "goal": "Someone is standing in front of the tower door. Earn his respect.",
         "log": "Dio Brando tested you at the tower door and joined your gauntlet.", "where": "clockspire",
         "show": ["tower_key"], "done": ["dio_trusted"]},
        {"id": "warden", "goal": "Climb the Stopped Tower to the Clock Room and face the Clock Warden.",
         "log": "Beat the Clock Warden. The Time Stone woke up and the clocks started again.",
         "where": "clockspire", "show": ["dio_trusted"], "done": ["clock_warden_defeated"]},
        {"id": "next", "goal": "Jun is waiting in the plaza. Something about a marsh to the west...",
         "log": "", "where": "clockspire", "show": ["clock_warden_defeated"], "end": True},
    ],
}

SIDE_QUESTS = [
    {"id": "clockspire_minute", "title": "The Same Minute", "show": ["visited:clockspire"],
     "steps": [{"goal": "Pippa, Verity and Lark keep living the same minute. Talk to each of them twice.",
                "where": "clockspire", "done": ["cs_pippa_loop", "cs_verity_loop", "cs_lark_loop"]}],
     "reward": "Something from Matteo's oven."},
    {"id": "ticker_bird", "title": "Ticker", "show": ["visited:clockspire"],
     "steps": [{"goal": "A little clockwork bird hops around Tamsin's shop. Wind it up three times.",
                "where": "clockspire", "done": ["ticker_3"]}],
     "reward": "A gift from Ticker."},
    {"id": "oq_hide_and_seek", "title": "Hide-and-Seek", "show": ["oq_hs_started"],
     "steps": [{"goal": "Kip's friends are hiding in the Old Quarter's Hedge Maze, in new places every visit. Find all three.",
                "where": "clockspire", "done": ["oq_found_1", "oq_found_2", "oq_found_3"]},
               {"goal": "Tell Kip you found everyone.", "where": "clockspire", "done": ["oq_hs_won"]}],
     "reward": "Kip's prize."},
    {"id": "tamsin_letter", "title": "A Letter a Year Late", "show": ["cs_letter_given"],
     "steps": [{"goal": "Take Tamsin's letter up to Old Pell in Skystep Haven.", "where": "skystep_haven",
                "done": ["pell_letter_read"]}],
     "reward": "Pell's lucky charms."},
    {"id": "hob_secret", "title": "Hob's Yard", "show": ["oq_arrival_seen"],
     "steps": [{"goal": "Someone lives across the fallen Tinker's Bridge in the Old Quarter. STEP over and say hello.",
                "where": "clockspire", "done": ["oq_hob_met"]},
               {"goal": "After the clocks start again, go back to Hob. He has something to tell Tamsin.",
                "where": "clockspire", "show": ["clock_warden_defeated"], "done": ["oq_hob_told"]}],
     "reward": "The truth about the night the clocks stopped."},
]

CODEX = {
    "hulk": "Found sitting on a pile of rail sleepers north of Kogane, guarding them from nobody. Very loud, very "
            "strong and surprisingly gentle with the rail camp's kid. Prefers rocks to conversation.",
    "darth_vader": "Only seen on the North Rail after dark, walking the sleepers with slow, heavy breaths. Hale's "
                   "notes just say: 'Do not startle. Do not mention his helmet.'",
    "aerith_gainsborough": "Found in Clockspire's Clock Garden, the only person in town still tending something "
                           "that grows. Cheerful, stubborn and far tougher than she looks.",
    "goku": "Turned up in the Clock Garden asking where the bakery was, then asked for a fight. In that order. "
            "Hale's notes underline 'POWER' three times.",
    "dio_brando": "Found standing in front of the Stopped Tower's door like he owned it. He said he'd waited a "
                  "hundred years for a worthy opponent and could wait a few more minutes. He tested you anyway, "
                  "then joined because, in his words, the view from the top should be his.",
}


def main():
    e = load(('data', 'characters', 'enemies.json'))
    upsert(e['characters'], CLOCK_WARDEN)
    save(('data', 'characters', 'enemies.json'), e)

    m = load(('data', 'moves', 'moves.json'))
    for mv in MOVES:
        upsert(m['moves'], mv)
    save(('data', 'moves', 'moves.json'), m)

    enc = load(('data', 'encounters', 'encounters.json'))
    for x in ENCOUNTERS:
        upsert(enc['encounters'], x)
    save(('data', 'encounters', 'encounters.json'), enc)

    w = load(('data', 'story', 'wild_humanmons.json'))
    w['areas'].update(WILD)
    w['lines'].update(WILD_LINES)
    save(('data', 'story', 'wild_humanmons.json'), w)

    s = load(('data', 'story', 'shops.json'))
    s['shops']['clockspire'] = SHOP
    save(('data', 'story', 'shops.json'), s)

    wm = load(('data', 'story', 'world_map.json'))
    for p in PLACES:
        upsert(wm['places'], p)
    save(('data', 'story', 'world_map.json'), wm)

    # A later boss means every earlier step of its chapter is done, even on saves from before the Journal had them.
    for ch, boss in ((CHAPTER2, 'rift_warden_defeated'), (CHAPTER3, 'clock_warden_defeated')):
        for st in ch['steps']:
            if 'done' in st and boss not in st['done'][0]:
                st['done'] = [st['done'][0] + '|' + boss] + st['done'][1:]
    j = load(('data', 'story', 'journal.json'))
    for st in j['chapters'][0]['steps']:
        if st['id'] == 'windline':   # Chapter 1 used to end here; now the Pagoda hands over to Chapter 2
            st.pop('end', None)
            st['goal'] = 'Windline Ridge lies north of the fork. Clear the Pagoda in Kogane, then see the ropeway crew.'
            st['log'] = 'The Pagoda is cleared. The ropeway crew on Windline Ridge needs a hand.'
            st['done'] = ['pagoda_cleared']
    upsert(j['chapters'], CHAPTER2)
    upsert(j['chapters'], CHAPTER3)
    for q in SIDE_QUESTS:
        upsert(j['side_quests'], q)
    save(('data', 'story', 'journal.json'), j)

    c = load(('data', 'story', 'codex.json'))
    c['entries'].update(CODEX)
    save(('data', 'story', 'codex.json'), c)
    print('Chapter 3 data added')


if __name__ == '__main__':
    main()
