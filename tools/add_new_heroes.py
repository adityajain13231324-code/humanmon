"""Puts the 14 new heroes and villains into Story mode (rerunnable).

Their battle sheets, ultimate clips, stats and moves were made in a separate session from the owner's Gemini art
(/mnt/project-files/humanmon-new-heroes/, see its INTEGRATION.md) and copied to:
  assets/battle/sheets/<id>.png, assets/battle/move_strips/<id>_classic_<ultimate>.png,
  data/characters/new_heroes.json, data/moves/new_heroes_moves.json

This script adds them to the world:
  - wild heroes in the long grass of the areas that suit them (uncommon or rare, so the old ones still lead),
  - what each one says when it appears, breaks free, is caught or runs (data/story/wild_humanmons.json),
  - Professor Hale's notes on each (data/story/codex.json),
  - Collector Viktor, a trainer in Clockspire after the clocks start again, whose team is the three villains
    (Kazuya, Wesker and Sukuna) in a double battle (data/encounters/encounters.json, data/maps/clockspire.json).

    python tools/add_new_heroes.py
"""
from add_chapter3_data import load, save, upsert

# area -> [(hero, weight, mood or None)]
WILD = {
    # Hopewell and Route 1's Windbreak Trail keep the owner's original cast, so the new heroes start at the Fork.
    "route1_fork": [("ryu", 8, None), ("levi_ackerman", 6, "shy"), ("luffy", 8, None), ("tanjiro", 4, "shy")],
    "windline_ridge": [("saitama", 3, None)],
    "kogane_bamboo_grove": [("kazuya", 6, "proud"), ("sung_jinwoo", 6, "shy")],
    "skysteps": [("wonder_woman", 8, None), ("cloud_strife", 6, None), ("geralt", 6, None)],
    "north_rail": [("master_chief", 8, None), ("dante", 8, "proud")],
    "clockspire": [("wesker", 5, None), ("sukuna", 4, "proud")],
}

LINES = {
    "luffy": {"appear": ["Luffy: Hey! You look strong. Wanna fight? Then let's eat!", "Luffy: Is there meat around here? No? Then fight me!"],
              "escape": ["Luffy: Shishi! That tickled. I stretch, remember?"],
              "caught": ["Luffy: Okay, I'll come! But you're buying the food.", "Luffy: Your crew looks fun. I'm in!"],
              "flee": ["Luffy stretched an arm to a far branch and pinged away."]},
    "saitama": {"appear": ["Saitama: Oh. Hi. Is this going to take long? There's a sale on cabbage."],
                "escape": ["Saitama: Huh. That almost worked. Almost."],
                "caught": ["Saitama: Fine. Maybe you'll find me a real fight.", "Saitama: Sure. I was bored anyway."],
                "flee": ["Saitama remembered the cabbage sale and walked off."]},
    "wonder_woman": {"appear": ["Wonder Woman: Stand where you are. Show me your heart, not just your fists."],
                     "escape": ["Wonder Woman: A bracer turns that light aside. Try again, honestly."],
                     "caught": ["Wonder Woman: You fight with purpose. I'll stand with you.", "Wonder Woman: Very well. Lead, and I'll guard."],
                     "flee": ["Wonder Woman leapt from the cliff edge and was gone on the wind."]},
    "sukuna": {"appear": ["Sukuna: Hm. A brat with a shiny rock. Entertain me before I get bored."],
               "escape": ["Sukuna: That cage? Cute. Try one with teeth."],
               "caught": ["Sukuna: ...I'll go with you. For now. Don't forget who let you win.", "Sukuna: Interesting. Fine. Amuse me."],
               "flee": ["Sukuna laughed and dissolved into the crowd like smoke."]},
    "levi_ackerman": {"appear": ["Levi: Tch. Filthy grass. Let's make this quick and clean."],
                      "escape": ["Levi: Too slow. Clean your form and try again."],
                      "caught": ["Levi: Fine. But your bag is a mess. We're fixing that.", "Levi: Don't waste my time and I won't waste yours."],
                      "flee": ["Levi was a blur between the trees, and then nothing."]},
    "geralt": {"appear": ["Geralt: Hm. Wind's wrong today. You. You're the trouble, then?"],
               "escape": ["Geralt: Hm. Seen stronger spells on a tavern wall."],
               "caught": ["Geralt: Fine. Pay's terrible, I'll bet. Let's go.", "Geralt: Hm. You'll do."],
               "flee": ["Geralt walked off into the mist without a word."]},
    "master_chief": {"appear": ["Master Chief: Contact. Hold position. Let's see what you've got."],
                     "escape": ["Master Chief: Shields held. Try another approach."],
                     "caught": ["Master Chief: Understood. I'll follow your lead.", "Master Chief: Ready when you are."],
                     "flee": ["Master Chief dropped off the embankment and was out of sight."]},
    "tanjiro": {"appear": ["Tanjiro: Oh! Sorry, I smelled something strong here. Was it you? Then let's spar!"],
                "escape": ["Tanjiro: I won't give up that easily! Breathe... and again!"],
                "caught": ["Tanjiro: You smell kind. I'll come with you.", "Tanjiro: Thank you! I'll do my very best!"],
                "flee": ["Tanjiro bowed politely and hurried off down the meadow."]},
    "sung_jinwoo": {"appear": ["Sung Jinwoo: ...You're at a higher level than I expected. Good."],
                    "escape": ["Sung Jinwoo: Not enough. Level up and come back."],
                    "caught": ["Sung Jinwoo: Fine. I'll keep getting stronger with you.", "Sung Jinwoo: ...Arise. Let's go."],
                    "flee": ["Sung Jinwoo stepped into a shadow and wasn't there anymore."]},
    "cloud_strife": {"appear": ["Cloud: ...Not interested. Unless you're looking for a fight."],
                     "escape": ["Cloud: ...Not happening."],
                     "caught": ["Cloud: ...Fine. I'll stick around.", "Cloud: Let's mosey."],
                     "flee": ["Cloud shouldered his sword and walked off along the cloud bridge."]},
    "ryu": {"appear": ["Ryu: The answer lies in the heart of battle. Show me yours."],
            "escape": ["Ryu: A good try. Train, and meet me again."],
            "caught": ["Ryu: I'll walk this road with you for a while.", "Ryu: There is always a stronger opponent. Let's find them together."],
            "flee": ["Ryu tightened his headband and walked on down the road."]},
    "dante": {"appear": ["Dante: Well, well. Party on the rails? Count me in."],
              "escape": ["Dante: Nice try, kid. Gotta be more stylish than that."],
              "caught": ["Dante: Okay, you got me. Just keep the pizza coming.", "Dante: Fine. This should be a blast."],
              "flee": ["Dante flipped backwards off the rail cart, laughing."]},
    "wesker": {"appear": ["Wesker: How predictable. You came straight to me."],
               "escape": ["Wesker: Seven seconds. That's all you had. Disappointing."],
               "caught": ["Wesker: Interesting. I'll observe you... from the inside.", "Wesker: Very well. For now."],
               "flee": ["Wesker was simply gone. There wasn't even a blur."]},
    "kazuya": {"appear": ["Kazuya: You dare stand in my way? Then fall."],
               "escape": ["Kazuya: Pathetic. Power is everything, and you have too little."],
               "caught": ["Kazuya: Hmph. Use my power, then. Don't waste it.", "Kazuya: I'll go. Prove you're worth it."],
               "flee": ["Kazuya turned his back and walked into the bamboo without a sound."]},
}

CODEX = {
    "luffy": "Found him eating every rice cake at the Fork's stall, then offering to fight the stallholder for more. Stretches like a rubber band. POWER, and lots of it.",
    "saitama": "Says he's 'just a hero for fun'. Knocked out a test dummy with what he called a normal punch. I have stopped calling it normal. REALITY.",
    "wonder_woman": "Calm, kind, and terrifying with a shield. She asked about the Stones before she asked my name. SOUL.",
    "sukuna": "Do not leave him alone with the specimens. Or the tea. Or me. Still, he fights by rules, his own ones. MIND.",
    "levi_ackerman": "Cleaned my whole lab before he'd let me scan him. Fastest hero on record. TIME.",
    "geralt": "Doesn't say much. Grunts at the weather. Signs of fire and force in his hands. MIND, oddly.",
    "master_chief": "Never takes the helmet off. Holds the line better than any hero I've seen. SPACE.",
    "tanjiro": "Polite, determined, and can smell a Blot from a mile away. His breathing makes the air ripple. SOUL.",
    "sung_jinwoo": "Gets stronger every time I check his readings. His shadow moves when he doesn't. MIND.",
    "cloud_strife": "A sword the size of my workbench and the patience of a stone. Mostly. POWER.",
    "ryu": "Travels light and trains everywhere. His energy blasts leave clean, round scorch marks. REALITY.",
    "dante": "Arrived through a wall, ordered pizza, then fought a Blot one-handed. TIME, apparently.",
    "wesker": "Never blinks. Too fast to measure on my old meter. I bought a new meter. Still too fast. SPACE.",
    "kazuya": "Red lightning in his fists and no interest in conversation. POWER, and he wants you to know it.",
}

VIKTOR = {"id": "cs_viktor", "trainer": "Viktor", "name": "Collector Viktor", "double": True,
          "enemies": ["kazuya", "wesker", "sukuna"],
          "description": "A collector of dangerous heroes, in Clockspire for the clocks. His team is three villains, "
                         "and he battles two at a time.", "story_only": True}
VIKTOR_NPC = {"id": "cs_viktor", "sprite": "mayor", "x": 38, "y": 20, "facing": "left", "move": "look",
              "event": "route_battle", "encounter": "cs_viktor", "level": 26, "flag": "cs_viktor_won",
              "show_if": "clock_warden_defeated", "background": "clockspire"}
VIKTOR_LINES = {"name": "Collector Viktor", "talk": [
    {"if": ["cs_viktor_won"], "lines": [
        "My villains lost to your heroes. I'll write that down. It's going in the big book.",
        "If you meet the others like them in the wild, they're yours to catch. I'm told they don't like cages much."]},
    {"lines": [
        "Ah, a trainer. I collect the rare ones. The dangerous ones.",
        "Kazuya, Wesker, Sukuna. Villains, every one, and very good at it.",
        "Two of them at once against two of yours. Shall we?"]}],
    "after_battle": ["Remarkable. My collection has never lost two at a time before.",
                     "Take the win. I'll take notes."]}


def main():
    w = load(('data', 'story', 'wild_humanmons.json'))
    for area, adds in WILD.items():
        pool = w['areas'][area]['pool']
        for (hid, weight, mood) in adds:
            entry = {"id": hid, "weight": weight}
            if mood:
                entry["mood"] = mood
            upsert(pool, entry)
    for area in w['areas'].values():   # an earlier run put Tanjiro in Hopewell
        if area['map'] in ('hopewell_town', 'route1'):
            area['pool'] = [p for p in area['pool'] if p['id'] not in LINES]
    w['lines'].update(LINES)
    save(('data', 'story', 'wild_humanmons.json'), w)

    c = load(('data', 'story', 'codex.json'))
    c['entries'].update(CODEX)
    save(('data', 'story', 'codex.json'), c)

    enc = load(('data', 'encounters', 'encounters.json'))
    upsert(enc['encounters'], VIKTOR)
    save(('data', 'encounters', 'encounters.json'), enc)

    m = load(('data', 'maps', 'clockspire.json'))
    upsert(m['npcs'], VIKTOR_NPC)
    save(('data', 'maps', 'clockspire.json'), m)

    d = load(('data', 'story', 'chapter3_dialogue.json'))
    d['npcs']['cs_viktor'] = VIKTOR_LINES
    save(('data', 'story', 'chapter3_dialogue.json'), d)
    print('new heroes placed')


if __name__ == '__main__':
    main()
