"""Chapter 7's data: the Unwritten and its moves, the chapter's battles, the Fading Road's wild heroes, the Journal's
Chapter 7, the three places on the Town Map, Prof. Hale's new lines, and the Tear in Comet Hollow. Safe to run again.

    python tools/add_chapter7_data.py

The Unwritten (docs/CHAPTER7.md): it starts written in Reality and rewrites itself in the next Stone at 84, 67, 50, 34
and 17% HP (so every hero on your team gets a turn to hit it where it's weak), drains your hero's colour every 3rd turn
(Attack -1; switching washes it off), and every 5th turn it gathers itself and ERASES (GUARD).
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


def upsert(items, new, key='id'):
    ids = {n[key] for n in new}
    return [i for i in items if i.get(key) not in ids] + new


UNWRITTEN = {
    'id': 'unwritten', 'sheet': 'res://assets/battle/sheets/unwritten.png', 'name': 'The Unwritten', 'kind': 'boss',
    'stone': 'reality', 'hp': 330, 'atk': 15, 'def': 14, 'spd': 12,
    'moves': ['margin_lash', 'unwrite', 'white_out'],
    'charge_move': 'erase', 'charge_every': 5, 'fade_every': 3,
    'shifts': ['reality', 'space', 'time', 'soul', 'power', 'mind'],
    'arrival': '%s turns towards you. The line across its face opens.',
    'description': 'Chapter 7\'s boss, the thing behind the ink. It writes itself in a new Stone at every sixth of its HP, '
                   'drains your hero\'s colour every 3rd turn (switch out to wash it off), and every 5th turn it ERASES '
                   '(GUARD that turn).',
}

MOVES = [
    {'id': 'margin_lash', 'name': 'Margin Lash', 'stone': 'neutral', 'power': 60, 'pp': 30,
     'description': 'A paper ribbon with ink-dipped claws, fast as a page turning.'},
    {'id': 'unwrite', 'name': 'Unwrite', 'stone': 'neutral', 'power': 45, 'pp': 30,
     'effect': {'stat': 'def', 'stages': -1, 'target': 'foe', 'chance': 40},
     'description': 'It draws a line through you, like a word it doesn\'t want. It can lower Defense.'},
    {'id': 'white_out', 'name': 'White Out', 'stone': 'neutral', 'power': 50, 'pp': 30,
     'effect': {'stat': 'spd', 'stages': -1, 'target': 'foe', 'chance': 30},
     'description': 'A wash of white over everything. It can lower Speed.'},
    {'id': 'erase', 'name': 'ERASE', 'stone': 'neutral', 'power': 125, 'pp': 30,
     'description': 'The Unwritten gathers itself and rubs a whole stretch of the world out. It winds up the turn before: GUARD.'},
]

SHIFT_LINES = [
    (84, 'space', 'The Unwritten rewrites itself! It\'s written in SPACE now.'),
    (67, 'time', 'The Unwritten rewrites itself! It\'s written in TIME now.'),
    (50, 'soul', 'The Unwritten rewrites itself! It\'s written in SOUL now.'),
    (34, 'power', 'The Unwritten rewrites itself! It\'s written in POWER now.'),
    (17, 'mind', 'The Unwritten rewrites itself! It\'s written in MIND now. Its last page!'),
]

ENCOUNTERS = [
    {'id': 'fr_vell', 'trainer': 'Vell', 'name': 'Cartographer Vell', 'enemies': ['master_chief', 'lara_croft', 'green_lantern'],
     'description': 'Vell draws the Fading Road every morning, because by night it has gone blank.', 'story_only': True},
    {'id': 'fr_sketch_twins', 'trainer': 'Sketch Twins', 'name': 'Sketch Twins Lin and Pip', 'double': True,
     'enemies': ['chun_li', 'killua', 'deku', 'asta'],
     'description': 'Two artists drawing everyone they meet into the story, so the Blank can\'t take them.', 'story_only': True},
    {'id': 'fr_walker', 'trainer': 'Walker', 'name': 'Lost Walker', 'enemies': ['cloud_strife', 'dante'],
     'description': 'Someone who walked in from the east and is trying very hard to remember why.', 'story_only': True},
    {'id': 'trust_gojo_satoru', 'trust': True, 'name': "Satoru Gojo's Trust Test", 'enemies': ['gojo_satoru'],
     'description': 'Gojo has been waiting in the fog for someone strong enough to walk into the Blank. Win and he joins.',
     'story_only': True},
    {'id': 'hm_jun', 'trainer': 'Jun', 'name': 'Rival Jun', 'enemies': ['edward_elric', 'spider_man', 'flash', 'batman', 'gaara', 'madara'],
     'description': 'Jun\'s seventh battle, under the Tear in Hollowmere. His crystal wants the Tear open.', 'story_only': True},
    {'id': 'unwritten', 'name': 'FINAL: The Unwritten', 'enemies': ['unwritten'],
     'phases': [{'at_hp': hp, 'text': text, 'shift': st} for hp, st, text in SHIFT_LINES],
     'description': 'The thing behind the ink, in the Blank. It changes Stone as it loses HP, drains your hero\'s colour, and ERASES every 5th turn.',
     'story_only': True},
]

WILD = {
    'map': 'fading_road', 'name': 'Fading Road', 'max_out': 3, 'first_delay': 1.5, 'respawn': [7, 12], 'stay': [90, 150],
    'level': [46, 49], 'min_distance': 3, 'patches': [[34, 18, 6, 5], [8, 18, 6, 4], [20, 20, 5, 5], [44, 20, 4, 4]],
    'start_out': 1,
    'pool': [{'id': 'all_might', 'weight': 20}, {'id': 'vergil', 'weight': 18}, {'id': 'black_adam', 'weight': 18},
             {'id': 'saitama', 'weight': 3, 'mood': 'sleepy'}, {'id': 'shao_kahn', 'weight': 16, 'mood': 'proud'},
             {'id': 'sukuna', 'weight': 6, 'when': 'night', 'mood': 'proud'}],
}


def step(id_, goal, log, where, cell, show, done, end=False, marker_map=None):
    s = {'id': id_, 'goal': goal, 'log': log, 'where': where, 'marker': {'map': marker_map or where, 'cell': list(cell)}}
    if show:
        s['show'] = show
    if end:
        s['end'] = True
    else:
        s['done'] = done
    return s


CHAPTER7 = {
    'id': 'chapter7', 'title': 'Chapter 7: The Blank',
    'summary': 'All six Stones are awake, and so is the Blank. Where the star fell, a Tear has opened, and on the other '
               'side the world is losing its colour.',
    'steps': [
        step('hollow', 'Meet Prof. Hale at Comet Hollow, west of town.', 'The notch on the brass device lit up white, and a Tear opened.',
             'comet_hollow', (14, 12), ['reed_book_read'], ['ch7_tear_open']),
        step('road', 'Go through the Tear and follow the Fading Road west. You\'ll need every power you have.',
             'Crossed the Fading Road.', 'fading_road', (1, 15), ['ch7_tear_open'], ['visited:hollowmere']),
        step('town', 'Explore Hollowmere, the town the Blank erased. ECHO might help it remember.',
             'Found Hollowmere, the First Hand\'s town.', 'hollowmere', (19, 14), ['visited:hollowmere'], ['rival_jun_7_won|jun_crystal_broken']),
        step('jun', 'Jun is waiting under the Tear at the top of town.', 'Jun broke his crystal. The way into the Blank is open.',
             'hollowmere', (19, 5), ['visited:hollowmere'], ['jun_crystal_broken']),
        step('blank', 'Step into the Blank and face the Unwritten. Switch heroes as it changes Stone, and GUARD when it gathers itself.',
             'Beat the Unwritten. Colour came back to Hollowmere.', 'hollowmere', (12, 6), ['jun_crystal_broken'], ['unwritten_defeated'],
             marker_map='the_blank'),
        step('home', 'Hollowmere remembers. Go home to Hopewell and tell everyone.', 'The story is yours now.', 'hopewell_town',
             (40, 20), ['unwritten_defeated'], ['ch7_home']),
        step('next', 'The Blank is shut. Every story you met is safe. (The end, for now.)', '', 'hopewell_town', (40, 20),
             ['ch7_home'], [], end=True),
    ],
}

PLACES = [
    {'id': 'fading_road', 'name': 'Fading Road', 'kind': 'route', 'world': [420, 556], 'rect': [382, 532, 76, 46], 'links': ['hollowmere'],
     'locked': 'ch7_tear_open', 'blurb': 'Through the Tear in Comet Hollow: a road that loses its colour the further west you go.',
     'spots': ['Field camp', 'Erased ravine', 'The Whiteout', 'Fog grove', 'Old milestone'], 'rift_spawn': 'entrance'},
    {'id': 'hollowmere', 'name': 'Hollowmere', 'kind': 'town', 'world': [300, 540], 'rect': [262, 510, 64, 52], 'links': [],
     'locked': 'ch7_tear_open', 'blurb': 'The First Hand\'s town, erased by the Blank long ago. Only a sketch is left.',
     'spots': ['The Lock', 'The First Hand\'s house', 'The Tear', 'The Blank'], 'rift_spawn': 'entrance'},
]

HALE_LAB = [
    {'if': ['reed_book_read', '!ch7_tear_open'], 'lines': [
        "You heard Ms. Reed's story too? Then you know. When all six wake, the Blank wakes.",
        "My instruments lit up at the crash site. Comet Hollow, west of town. Meet me there. Quickly."]},
    {'if': ['unwritten_defeated'], 'lines': [
        "[happy] You're home! I've written it all down. Every word. Nobody is forgetting this one.",
        "The Blank is shut, and Hollowmere is back on the map. My map, anyway. I drew it in myself."]},
]

MOM = [
    {'if': ['unwritten_defeated', '!ch7_home'], 'set': ['ch7_home'], 'event': 'heal', 'lines': [
        "[happy] There you are. The whole town's talking. Something about a white sky that turned blue again.",
        "I heard it on the radio before you walked in, of course. Come here. You're home."]},
    {'if': ['ch7_home'], 'event': 'heal', 'lines': [
        "[happy] Rest up. The story will still be there in the morning. You made sure of that."]},
]
REED = [
    {'if': ['unwritten_defeated'], 'set': ['ch7_home'], 'lines': [
        "[happy] I started a new book this morning. The first page was blank, and then it wasn't. It's about you.",
        "Don't worry. I left the last page empty. It isn't finished yet."]},
]

COMET_HALE = {'id': 'ch_hale', 'sprite': 'hale', 'x': 16, 'y': 12, 'facing': 'up', 'move': 'still', 'show_if': 'reed_book_read'}
COMET_WARPS = [{'x': x, 'y': 1, 'kind': 'step', 'to': 'fading_road', 'spawn': 'entrance', 'quiet': True, 'require_flag': 'ch7_tear_open',
                'blocked_line': 'Just rock and sky. For now.'} for x in (14, 15)]
COMET_TEAR = {'texture': 'res://assets/overworld/kit/chapter7/props/tear_small.png', 'x': 15 * 32 - 32, 'y': 2 * 32 + 8 - 96,
              'show_if': 'ch7_tear_open'}


def main():
    e = load('data/characters/enemies.json')
    e['characters'] = upsert(e['characters'], [UNWRITTEN])
    dump('data/characters/enemies.json', e)
    m = load('data/moves/moves.json')
    m['moves'] = upsert(m['moves'], MOVES)
    dump('data/moves/moves.json', m)
    enc = load('data/encounters/encounters.json')
    enc['encounters'] = upsert(enc['encounters'], ENCOUNTERS)
    dump('data/encounters/encounters.json', enc)
    w = load('data/story/wild_humanmons.json')
    w['areas']['fading_road'] = WILD
    dump('data/story/wild_humanmons.json', w)

    j = load('data/story/journal.json')
    chapters = [c for c in j['chapters'] if c['id'] != 'chapter7']
    for c in chapters:
        if c['id'] == 'chapter6':
            c['steps'] = [s for s in c['steps'] if s['id'] != 'next']
    chapters.append(CHAPTER7)
    j['chapters'] = chapters
    dump('data/story/journal.json', j)

    wm = load('data/story/world_map.json')
    wm['places'] = [p for p in wm['places'] if p['id'] not in ('fading_road', 'hollowmere')] + PLACES
    for p in wm['places']:
        if p['id'] == 'comet_hollow' and 'fading_road' not in p['links']:
            p['links'].append('fading_road')
    dump('data/story/world_map.json', wm)

    h = load('data/story/hopewell_dialogue.json')
    talk = [t for t in h['npcs']['hale']['talk'] if not t.get('ch7')]
    h['npcs']['hale']['talk'] = [dict(t, ch7=True) for t in HALE_LAB] + talk
    for who, entries in (('mom', MOM), ('librarian', REED)):
        talk = [t for t in h['npcs'][who]['talk'] if not t.get('ch7')]
        h['npcs'][who]['talk'] = [dict(t, ch7=True) for t in entries] + talk
    dump('data/story/hopewell_dialogue.json', h)

    ch = load('data/maps/comet_hollow.json')
    ch['npcs'] = [n for n in ch.get('npcs', []) if n['id'] != 'ch_hale'] + [COMET_HALE]
    ch['warps'] = [x for x in ch['warps'] if x.get('to') != 'fading_road'] + COMET_WARPS
    ch['spawns']['from_tear'] = [14, 3, 'down']
    ch['overlays'] = [o for o in ch.get('overlays', []) if 'tear_small' not in o['texture']] + [COMET_TEAR]
    dump('data/maps/comet_hollow.json', ch)

    amb = load('data/audio/place_ambience.json')
    amb['maps']['fading_road'] = {'day': 'fading_road_wind', 'db': -4}
    amb['maps']['hollowmere'] = {'day': 'fading_road_wind', 'db': -7,
                                 'after': {'flag': 'hollowmere_restored', 'day': 'hollowmere_restored', 'db': -6, 'night_db': -10}}
    amb['maps']['the_blank'] = {'day': 'blank_hum', 'db': -4}
    dump('data/audio/place_ambience.json', amb)
    print('chapter 7 data written')


if __name__ == '__main__':
    main()
