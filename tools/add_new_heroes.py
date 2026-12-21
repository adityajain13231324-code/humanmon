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
    "clockspire": [("wesker", 5, None), ("sukuna", 4, "proud"), ("harley_quinn", 5, None), ("vergil", 3, "proud"),
                   ("akuma", 2, "proud")],
    # Home areas. Hopewell keeps the owner's original cast; tools/spread_wild_heroes.py then adds every new hero as a
    # visitor to the other grass areas (Route 1 included, owner 2026-12-21), so run that one after this one.
    "route1_fork": [("ryu", 8, None), ("levi_ackerman", 6, "shy"), ("luffy", 8, None), ("tanjiro", 4, "shy"),
                    ("gon", 6, None), ("killua", 4, "shy")],
    "sable_ink_cave": [("scorpion", 5, "proud"), ("sub_zero", 5, None)],
    "windline_ridge": [("saitama", 3, None), ("deku", 6, None), ("chun_li", 5, None), ("all_might", 2, "proud")],
    "kogane_bamboo_grove": [("kazuya", 6, "proud"), ("sung_jinwoo", 6, "shy"), ("heihachi", 4, "proud"), ("raiden", 5, None)],
    "skysteps": [("wonder_woman", 8, None), ("cloud_strife", 6, None), ("geralt", 6, None), ("asta", 6, None),
                 ("green_lantern", 5, None), ("lara_croft", 6, "shy")],
    "north_rail": [("master_chief", 8, None), ("dante", 8, "proud"), ("bane", 4, "proud"), ("jotaro", 5, None),
                   ("black_adam", 3, "proud"), ("lex_luthor", 3, "proud"), ("shao_kahn", 2, "proud")],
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
                     "flee": ["Wonder Woman leapt into the air and was gone on the wind."]},
    "sukuna": {"appear": ["Sukuna: Hm. A brat with a shiny rock. Entertain me before I get bored."],
               "escape": ["Sukuna: That cage? Cute. Try one with teeth."],
               "caught": ["Sukuna: ...I'll go with you. For now. Don't forget who let you win.", "Sukuna: Interesting. Fine. Amuse me."],
               "flee": ["Sukuna laughed and dissolved into thin air like smoke."]},
    "levi_ackerman": {"appear": ["Levi: Tch. Filthy grass. Let's make this quick and clean."],
                      "escape": ["Levi: Too slow. Clean your form and try again."],
                      "caught": ["Levi: Fine. But your bag is a mess. We're fixing that.", "Levi: Don't waste my time and I won't waste yours."],
                      "flee": ["Levi was a blur of blades and wire, and then nothing."]},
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
                "flee": ["Tanjiro bowed politely and hurried off down the path."]},
    "sung_jinwoo": {"appear": ["Sung Jinwoo: ...You're at a higher level than I expected. Good."],
                    "escape": ["Sung Jinwoo: Not enough. Level up and come back."],
                    "caught": ["Sung Jinwoo: Fine. I'll keep getting stronger with you.", "Sung Jinwoo: ...Arise. Let's go."],
                    "flee": ["Sung Jinwoo stepped into a shadow and wasn't there anymore."]},
    "cloud_strife": {"appear": ["Cloud: ...Not interested. Unless you're looking for a fight."],
                     "escape": ["Cloud: ...Not happening."],
                     "caught": ["Cloud: ...Fine. I'll stick around.", "Cloud: Let's mosey."],
                     "flee": ["Cloud shouldered his sword and walked off without looking back."]},
    "ryu": {"appear": ["Ryu: The answer lies in the heart of battle. Show me yours."],
            "escape": ["Ryu: A good try. Train, and meet me again."],
            "caught": ["Ryu: I'll walk this road with you for a while.", "Ryu: There is always a stronger opponent. Let's find them together."],
            "flee": ["Ryu tightened his headband and walked on down the road."]},
    "dante": {"appear": ["Dante: Well, well. A party out here? Count me in."],
              "escape": ["Dante: Nice try, kid. Gotta be more stylish than that."],
              "caught": ["Dante: Okay, you got me. Just keep the pizza coming.", "Dante: Fine. This should be a blast."],
              "flee": ["Dante flipped backwards out of sight, laughing."]},
    "wesker": {"appear": ["Wesker: How predictable. You came straight to me."],
               "escape": ["Wesker: Seven seconds. That's all you had. Disappointing."],
               "caught": ["Wesker: Interesting. I'll observe you... from the inside.", "Wesker: Very well. For now."],
               "flee": ["Wesker was simply gone. There wasn't even a blur."]},
    "kazuya": {"appear": ["Kazuya: You dare stand in my way? Then fall."],
               "escape": ["Kazuya: Pathetic. Power is everything, and you have too little."],
               "caught": ["Kazuya: Hmph. Use my power, then. Don't waste it.", "Kazuya: I'll go. Prove you're worth it."],
               "flee": ["Kazuya turned his back and walked into the shadows without a sound."]},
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


# the second wave of twenty
LINES.update({
    'gon': {"appear": ["Gon: Whoa, you've got heroes too? Let's see who's stronger!", 'Gon: I smelled you coming a mile off. Want to fight?'], "escape": ['Gon: Ha! Missed me!'], "caught": ["Gon: Okay! I'll come along. Where are we going next?"], "flee": ['Gon scrambled up a tree and swung away on a branch.']},
    'killua': {"appear": ["Killua: Huh. You don't look like much. Prove me wrong.", 'Killua: I was bored anyway.'], "escape": ['Killua: Too slow.'], "caught": ["Killua: Fine. But I'm only staying because it's interesting."], "flee": ['Killua vanished in a crackle of blue sparks.']},
    'deku': {"appear": ['Deku: A-a real trainer! Can I see your heroes? Then... can we fight?', "Deku: I've been taking notes on you. Let's test them!"], "escape": ['Deku: Full Cowl! I can still move!'], "caught": ["Deku: I'll do my best! Plus Ultra!"], "flee": ['Deku leapt off in a flash of green lightning.']},
    'all_might': {"appear": ['All Might: Fear not! Why? Because I am here!', 'All Might: HA HA HA! A worthy challenger!'], "escape": ['All Might: Is that all? Then I shall stand a little longer!'], "caught": ['All Might: Very well! Let us go beyond, together!'], "flee": ['All Might gave a thumbs-up and bounded away in a single leap.']},
    'asta': {"appear": ["Asta: I'm gonna be the strongest! Starting with you!", "Asta: I don't have magic, but I've got muscles!"], "escape": ["Asta: I'm not giving up! Not ever!"], "caught": ["Asta: Yes! A new squad! I won't let you down!"], "flee": ['Asta ran off yelling about training.']},
    'bane': {"appear": ["Bane: You've walked into the wrong patch of grass, little trainer.", "Bane: Let's see how long you last."], "escape": ['Bane: Pain only makes me stronger.'], "caught": ['Bane: Interesting. You may keep me... for now.'], "flee": ['Bane snapped a rusted chain and stalked off into the dark.']},
    'harley_quinn': {"appear": ["Harley Quinn: Ooh, a new friend! Let's play!", 'Harley Quinn: Hiya! Wanna see my mallet?'], "escape": ["Harley Quinn: Ha! Nice try, puddin'!"], "caught": ['Harley Quinn: Aw, you got me. I like you, kid.'], "flee": ['Harley Quinn cartwheeled away, laughing.']},
    'vergil': {"appear": ['Vergil: You are not worthy. Show me otherwise.', 'Vergil: Power. Show me yours.'], "escape": ['Vergil: Weak.'], "caught": ['Vergil: Very well. I will see where your strength leads.'], "flee": ['Vergil sheathed his blade, and was gone.']},
    'heihachi': {"appear": ['Heihachi: Ha! A young upstart! Let me teach you some manners!', 'Heihachi: The King of Iron Fist does not hold back!'], "escape": ["Heihachi: Hmph! You'll need more than that!"], "caught": ["Heihachi: You've earned my respect. A little."], "flee": ['Heihachi walked off, laughing like thunder.']},
    'scorpion': {"appear": ['Scorpion: Get over here!', 'Scorpion: You walk where the dead are restless.'], "escape": ['Scorpion: Flames cannot hold me.'], "caught": ['Scorpion: My vengeance can wait. I will follow you.'], "flee": ['Scorpion burst into flame and was gone.']},
    'green_lantern': {"appear": ["Green Lantern: In brightest day... hey, you've got a Stone glow on you. Let's test it.", "Green Lantern: The ring says you're brave. Show me."], "escape": ['Green Lantern: Light shield! Close one.'], "caught": ['Green Lantern: Okay. The ring says I should stick with you.'], "flee": ['Green Lantern shot into the sky in a streak of green light.']},
    'black_adam': {"appear": ["Black Adam: Kneel, or fight. I don't mind which.", 'Black Adam: You have my attention. That is rarely good.'], "escape": ["Black Adam: Lightning doesn't miss twice."], "caught": ['Black Adam: Hm. You are stronger than you look. I will come.'], "flee": ['Black Adam rose into the clouds with a crack of thunder.']},
    'lex_luthor': {"appear": ["Lex Luthor: Ah, the Stone-bearer. I've read about you.", 'Lex Luthor: Let me show you what real power costs.'], "escape": ['Lex Luthor: My suit was designed for exactly that.'], "caught": ['Lex Luthor: A clever trap. I respect clever.'], "flee": ["Lex Luthor's suit thrummed and lifted him away."]},
    'sub_zero': {"appear": ['Sub-Zero: The cold keeps me calm. Do not test it.', "Sub-Zero: You've stumbled into Lin Kuei business."], "escape": ['Sub-Zero: Ice Klone! You struck my shadow.'], "caught": ['Sub-Zero: You fight with honour. I will go with you.'], "flee": ['Sub-Zero slid away on a ramp of ice.']},
    'jotaro': {"appear": ['Jotaro: Yare yare. Another one.', 'Jotaro: You want a fight? Fine.'], "escape": ['Jotaro: Star Platinum caught that.'], "caught": ["Jotaro: ...Fine. Don't make it a hassle."], "flee": ['Jotaro tipped his cap and walked off.']},
    'raiden': {"appear": ['Raiden: The thunder told me you were coming.', 'Raiden: Show me the strength of your realm.'], "escape": ['Raiden: You will need more than that against a god.'], "caught": ['Raiden: Earthrealm needs champions. Lead on.'], "flee": ['Raiden became a bolt of lightning and was gone.']},
    'chun_li': {"appear": ["Chun-Li: I'm the strongest woman in the world. Want to try?", 'Chun-Li: Your stance is wide open. Let me show you.'], "escape": ['Chun-Li: Yatta! Not that easy!'], "caught": ["Chun-Li: Okay! Let's train together."], "flee": ['Chun-Li spun up into the air and away.']},
    'lara_croft': {"appear": ["Lara Croft: I came here for a tomb, but I'll take a fight.", 'Lara Croft: These steps hide something old. Who are you?'], "escape": ['Lara Croft: Rope arrow! Almost had me.'], "caught": ["Lara Croft: Fine. I've always wanted a team for the big digs."], "flee": ['Lara Croft fired a rope arrow and swung off into the mist.']},
    'shao_kahn': {"appear": ['Shao Kahn: You will kneel before the Emperor!', 'Shao Kahn: Your soul is mine!'], "escape": ['Shao Kahn: Pathetic!'], "caught": ['Shao Kahn: Hmph. You are worthy to serve me. For now.'], "flee": ['Shao Kahn laughed and strode off, dragging his hammer.']},
    'akuma': {"appear": ['Akuma: I seek the ultimate fight. Are you it?', 'Akuma: Show me your power. All of it.'], "escape": ['Akuma: Is that your strongest?'], "caught": ['Akuma: You have shown me something. I will watch you.'], "flee": ['Akuma flickered away in a red haze.']},
})
CODEX.update({
    'gon': "Found him fishing in the Fork's stream with his bare hands. Loves animals, hates being told no. POWER.",
    'killua': "Wouldn't stand still for the scan. Kept snacking. When he finally did, the machine buzzed. TIME, and very fast.",
    'deku': 'Took notes on ME while I took notes on him. Breaks his own records every week. SOUL.',
    'all_might': 'The scanner needed a bigger frame. He laughed for a full minute before he let me measure. REALITY.',
    'asta': 'No magic at all, and he cut straight through my test field. Very loud. SPACE.',
    'bane': 'Calm voice, enormous arms. Asked if the lab door was load-bearing. REALITY.',
    'harley_quinn': "Stole my good pen, gave back a rubber chicken. Swings a mallet like it's a dance. MIND.",
    'vergil': "Spoke three words to me: 'Show me power.' Then cut a falling leaf in half before it landed. SOUL.",
    'heihachi': 'Old, loud and stronger than anyone has a right to be. Challenged my coffee machine to a duel. SPACE.',
    'scorpion': 'Fire follows him around the cave. Never warms the air. TIME.',
    'green_lantern': 'Built a green chair out of light and sat in it for the scan. Will-power you can see. MIND.',
    'black_adam': 'Refused to be measured. The scanner measured anyway, and then smoked. POWER.',
    'lex_luthor': 'Offered to buy the lab. Then the town. His suit has a suit. SPACE.',
    'sub_zero': 'Froze my water glass solid by looking at it. Polite, though. TIME.',
    'jotaro': "Said 'yare yare' when I asked his name. A second figure stood behind him for the scan. REALITY.",
    'raiden': 'A god of thunder, very patient with my questions. The lab lights flickered the whole time. SOUL.',
    'chun_li': 'Kicked a falling cup back onto the table without spilling it. Kept a diary of my stance faults. SPACE.',
    'lara_croft': 'Found her mapping the Skysteps ruins with a pencil and a pickaxe. Knows more about the old builders than I do. MIND.',
    'shao_kahn': "Called my lab his 'new throne room'. I did not argue. POWER.",
    'akuma': 'The air goes red where he stands. Said he was looking for the ultimate fight. REALITY.',
})


def main():
    w = load(('data', 'story', 'wild_humanmons.json'))
    for area, adds in WILD.items():
        pool = w['areas'][area]['pool']
        for (hid, weight, mood) in adds:
            entry = {"id": hid, "weight": weight}
            if mood:
                entry["mood"] = mood
            upsert(pool, entry)
    for area in w['areas'].values():   # an earlier run put Tanjiro in Hopewell (Route 1 gets visitors from spread_wild_heroes.py)
        if area['map'] == 'hopewell_town':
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
