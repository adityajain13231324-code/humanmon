"""Adds Chapter 5's and Chapter 6's battle data to the content files: the two Wardens and their moves, every trainer
and boss encounter, the Ironmouth Mart, and the wild hero areas. Safe to run again: entries with the same ids are
replaced, nothing else changes.

    python tools/add_chapter5_6_data.py
"""
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def load(rel):
    return json.load(open(os.path.join(ROOT, rel), encoding='utf-8'))


def dump(rel, data):
    with open(os.path.join(ROOT, rel), 'w', encoding='utf-8') as f:
        json.dump(data, f, indent=1, ensure_ascii=False)
        f.write('\n')


def upsert(lst, items):
    ids = {i['id'] for i in items}
    out = [x for x in lst if x.get('id') not in ids]
    return out + items


MOVES = [
    {'id': 'iron_fist', 'name': 'Iron Fist', 'stone': 'power', 'power': 60, 'pp': 30,
     'description': "The Iron Warden's riveted gauntlet comes down like a falling girder."},
    {'id': 'slag_spit', 'name': 'Slag Spit', 'stone': 'reality', 'power': 45, 'pp': 30, 'effect': {'status': 'burn', 'chance': 20},
     'description': 'A spatter of molten ink from the gaps in its armour. It can burn.'},
    {'id': 'crucible_pour', 'name': 'Molten Pour', 'stone': 'power', 'power': 105, 'pp': 30,
     'description': 'The Iron Warden tips the crucible and a wave of molten ink rolls across the platform. It winds up the turn before: GUARD.'},
    {'id': 'page_cut', 'name': 'Page Cut', 'stone': 'mind', 'power': 55, 'pp': 30,
     'description': 'A blank page, edge-on, fast as a knife.'},
    {'id': 'blank_stare', 'name': 'Blank Stare', 'stone': 'mind', 'power': 40, 'pp': 30,
     'effect': {'stat': 'atk', 'stages': -1, 'target': 'foe', 'chance': 30}, 'description': 'Its face is smooth and empty. Looking at it makes you forget what you were about to do.'},
    {'id': 'silence', 'name': 'Silence', 'stone': 'mind', 'power': 105, 'pp': 30,
     'description': "The Echo Warden closes its hand and every sound in the room goes out at once. It winds up the turn before: GUARD."},
]

ENEMIES = [
    {'id': 'iron_warden', 'sheet': 'res://assets/battle/sheets/iron_warden.png', 'name': 'Iron Warden', 'kind': 'boss',
     'stone': 'power', 'hp': 280, 'atk': 14, 'def': 15, 'spd': 9, 'moves': ['bump', 'iron_fist', 'slag_spit'],
     'charge_move': 'crucible_pour', 'charge_every': 4, 'charge_every_hurt': 3, 'plates': 3,
     'description': "Boss of the Dead Foundry: ink that copied armour. Three plates halve every hit until a Power hero or a "
                    "super-effective hit cracks them off. Every 4th turn it pours the crucible (GUARD that turn); once it's "
                    "red-hot, every 3rd turn."},
    {'id': 'echo_warden', 'sheet': 'res://assets/battle/sheets/echo_warden.png', 'name': 'Echo Warden', 'kind': 'boss',
     'stone': 'mind', 'hp': 270, 'atk': 14, 'def': 13, 'spd': 12, 'moves': ['bump', 'page_cut', 'blank_stare'],
     'charge_move': 'silence', 'charge_every': 5, 'echo': True,
     'description': "Boss of the Silent Stacks: ink that copied you. It throws back the move your hero used last turn, and a "
                    "move used twice in a row only does half to it. Every 5th turn it brings the Silence (GUARD that turn)."},
]

ENCOUNTERS = [
    # Chapter 5
    {'id': 'sc_nia', 'trainer': 'Nia', 'name': 'Welder Nia', 'enemies': ['master_chief', 'heihachi', 'cloud_strife'],
     'description': 'Nia welds starship plating into fences, and fences into anything else.', 'story_only': True},
    {'id': 'sc_duke', 'trainer': 'Duke', 'name': 'Scrapper Duke', 'enemies': ['bane', 'kazuya'],
     'description': 'Duke sells scrap by the pound and battles by the minute.', 'story_only': True},
    {'id': 'sc_rivet_twins', 'trainer': 'Rivet Twins', 'name': 'Rivet Twins Bo and Bea', 'double': True,
     'enemies': ['luffy', 'gon', 'rock_lee', 'cloud_strife'],
     'description': 'Twins who rivet in rhythm and battle the same way.', 'story_only': True},
    {'id': 'trust_hulk', 'trust': True, 'name': 'Hulk\u2019s Trust Test', 'enemies': ['hulk'],
     'description': "Hulk smashes the scrapyard because the world breaks too easily. Win, and he joins.", 'story_only': True},
    {'id': 'im_jun', 'trainer': 'Jun', 'name': 'Rival Jun', 'enemies': ['edward_elric', 'spider_man', 'flash', 'batman'],
     'description': "Jun's fifth battle, at the Dead Foundry's gate. His heroes look greyer every time.", 'story_only': True},
    {'id': 'df_smelter_blots', 'name': 'Smelter Blots', 'double': True, 'enemies': ['scrawl_blot', 'smudge_blot'],
     'description': 'Two ink Blots that dripped out of the dead furnace, still warm.', 'story_only': True},
    {'id': 'df_valdis', 'trainer': 'Valdis', 'name': 'Scrap Knight Valdis', 'enemies': ['master_chief', 'shao_kahn', 'black_adam'],
     'description': 'Valdis wears a suit of armour he welded himself, and guards the foundry because nobody asked him not to.',
     'story_only': True},
    {'id': 'iron_warden', 'name': 'BOSS: Iron Warden', 'enemies': ['iron_warden'],
     'phases': [{'at_hp': 50, 'text': "The Iron Warden's armour glows red-hot! It moves faster, and the crucible tilts again!",
                 'effect': {'stat': 'spd', 'stages': 1, 'target': 'self'}}],
     'description': "The Dead Foundry's Warden, guardian of the Power Stone. Crack its plates with a Power hero, and GUARD when it "
                    "tips the crucible.", 'story_only': True},
    # Chapter 6
    {'id': 'ea_penn', 'trainer': 'Penn', 'name': 'Archivist Penn', 'enemies': ['lara_croft', 'geralt', 'sung_jinwoo'],
     'description': 'Penn has catalogued the Archive for sixty years and has read none of it. "Too busy filing."', 'story_only': True},
    {'id': 'ea_twin_readers', 'trainer': 'Twin Readers', 'name': 'Twin Readers Ida and Ode', 'double': True,
     'enemies': ['harley_quinn', 'kakashi', 'green_lantern', 'lara_croft'],
     'description': 'Two readers who always want the same book.', 'story_only': True},
    {'id': 'ea_jun', 'trainer': 'Jun', 'name': 'Rival Jun', 'enemies': ['edward_elric', 'spider_man', 'flash', 'batman'],
     'description': "Jun's sixth battle, in the Archive's Atrium. His crystal is talking now.", 'story_only': True},
    {'id': 'trust_joker', 'trust': True, 'name': 'The Joker\u2019s Chaos Battle', 'enemies': ['joker'],
     'description': 'The Joker has been "improving" Vic\'s comics in the back room. Beat him and he tags along to see how it ends.',
     'story_only': True},
    {'id': 'echo_warden', 'name': 'BOSS: Echo Warden', 'enemies': ['echo_warden'],
     'phases': [{'at_hp': 50, 'text': 'The Echo Warden turns to its last page! It moves faster!',
                 'effect': {'stat': 'spd', 'stages': 1, 'target': 'self'}}],
     'description': "The Silent Stacks' Warden, guardian of the Mind Stone. It throws your last move back at you: mix your moves up, "
                    "and GUARD the Silence.", 'story_only': True},
]

SHOPS = {
    'ironmouth': {'name': "OTTO'S YARD MART", 'stock': [
        {'id': 'small_potion', 'price': 100}, {'id': 'big_potion', 'price': 350}, {'id': 'ether', 'price': 300},
        {'id': 'revive_shard', 'price': 600}, {'id': 'burn_balm', 'price': 150}, {'id': 'power_tonic', 'price': 250},
        {'id': 'guard_tonic', 'price': 250}]},
}

WILD = {
    'scrap_canyon': {
        'map': 'scrap_canyon', 'name': 'Scrap Canyon', 'max_out': 4, 'first_delay': 1.5, 'respawn': [6, 11], 'stay': [90, 150],
        'level': [33, 36], 'min_distance': 4, 'patches': [[5, 8, 10, 7], [30, 27, 10, 5]], 'start_out': 2,
        'pool': [{'id': 'master_chief', 'weight': 26}, {'id': 'bane', 'weight': 22, 'mood': 'proud'},
                 {'id': 'cloud_strife', 'weight': 18}, {'id': 'kazuya', 'weight': 14}, {'id': 'heihachi', 'weight': 12, 'mood': 'proud'},
                 {'id': 'shao_kahn', 'weight': 9, 'when': 'night', 'mood': 'proud'}, {'id': 'black_adam', 'weight': 3}]},
    'dead_foundry': {
        'map': 'dead_foundry', 'name': 'Dead Foundry', 'max_out': 3, 'first_delay': 1.5, 'respawn': [7, 12], 'stay': [90, 150],
        'level': [35, 38], 'min_distance': 3, 'patches': [[5, 25, 8, 5], [27, 25, 8, 5]], 'start_out': 1,
        'pool': [{'id': 'scorpion', 'weight': 30, 'mood': 'proud'}, {'id': 'wesker', 'weight': 24}, {'id': 'kazuya', 'weight': 18},
                 {'id': 'akuma', 'weight': 3, 'when': 'night', 'mood': 'proud'}]},
    'echo_archive': {
        'map': 'echo_archive', 'name': 'Echo Archive', 'max_out': 3, 'first_delay': 1.5, 'respawn': [7, 12], 'stay': [90, 150],
        'level': [40, 43], 'min_distance': 3, 'patches': [[6, 27, 7, 6], [16, 7, 3, 5], [25, 7, 3, 5]], 'start_out': 1,
        'pool': [{'id': 'lex_luthor', 'weight': 26}, {'id': 'lara_croft', 'weight': 22}, {'id': 'geralt', 'weight': 18},
                 {'id': 'sung_jinwoo', 'weight': 14}, {'id': 'harley_quinn', 'weight': 12, 'mood': 'proud'},
                 {'id': 'sukuna', 'weight': 3, 'when': 'night', 'mood': 'proud'}]},
}


# Professor Hale's field notes for wild heroes met for the first time in Chapters 5 and 6 (none yet: every wild hero
# here already has notes; the Shinobi stay in the Bamboo Grove)
CODEX = {}

LINES = {}


def main():
    m = load('data/moves/moves.json')
    m['moves'] = upsert(m['moves'], MOVES)
    dump('data/moves/moves.json', m)
    e = load('data/characters/enemies.json')
    e['characters'] = upsert(e['characters'], ENEMIES)
    dump('data/characters/enemies.json', e)
    enc = load('data/encounters/encounters.json')
    enc['encounters'] = upsert(enc['encounters'], ENCOUNTERS)
    dump('data/encounters/encounters.json', enc)
    s = load('data/story/shops.json')
    s['shops'].update(SHOPS)
    dump('data/story/shops.json', s)
    w = load('data/story/wild_humanmons.json')
    for k, v in WILD.items():   # an area only once its map exists (Chapter 6's comes later)
        if os.path.exists(os.path.join(ROOT, 'data', 'maps', v['map'] + '.json')):
            w['areas'][k] = v
        else:
            w['areas'].pop(k, None)
    for k, v in LINES.items():
        w['lines'].setdefault(k, v)
    dump('data/story/wild_humanmons.json', w)
    c = load('data/story/codex.json')
    for k, v in CODEX.items():
        c['entries'].setdefault(k, v)
    dump('data/story/codex.json', c)
    missing = [p['id'] for a in WILD.values() for p in a['pool'] if p['id'] not in w['lines']]
    print('chapter 5 and 6 data added; wild heroes without lines:', missing)


if __name__ == '__main__':
    main()
