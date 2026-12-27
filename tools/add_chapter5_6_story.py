"""Adds Chapter 5's and Chapter 6's Journal steps and Town Map places. Safe to run again: the chapters and places with
the same ids are replaced. Chapter 6's entries only go in once its maps exist.

    python tools/add_chapter5_6_story.py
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


def has_map(m):
    return os.path.exists(os.path.join(ROOT, 'data', 'maps', m + '.json'))


def step(id_, goal, log, where, cell, show, done, end=False, marker_map=None):
    s = {'id': id_, 'goal': goal, 'log': log, 'where': where, 'marker': {'map': marker_map or where, 'cell': list(cell)}}
    if show:
        s['show'] = show
    if end:
        s['end'] = True
    else:
        s['done'] = done
    return s


CH5_NEXT_END = step('next', "A book fell out of your bag in Ironmouth: Ms. Reed's missing book. Take it home to the Hopewell Library. "
                    "(Chapter 6 is coming.)", '', 'hopewell_town', (40, 20), ['foundry_cooled'], [], end=True)

CHAPTER5 = {
    'id': 'chapter5', 'title': 'Chapter 5: Iron and Sparks',
    'summary': 'Up the river to Ironmouth, a town of builders whose foundry lit itself the night the star fell. People there are '
               'forgetting heroes\' names halfway through a sentence.',
    'steps': [
        step('upriver', 'Ask Marisol at the Lanternwick pier to row you up the river.', 'Marisol rowed you north to Scrap Canyon.',
             'lanternwick', (43, 24), ['lw_relit'], ['visited:scrap_canyon']),
        step('canyon', 'Climb Scrap Canyon to Ironmouth. Only the magnet plates that point north carry you across the field.',
             'Crossed the magnet field and reached Ironmouth.', 'scrap_canyon', (29, 22), ['visited:scrap_canyon'], ['visited:ironmouth']),
        step('dagny', 'Find Foreman Dagny in the Yard Office.', 'Dagny won\'t open the foundry for a hero. Not yet.',
             'ironmouth', (39, 17), ['visited:ironmouth'], ['im_dagny_met|im_gate_open']),
        step('hulk', "Ride Big Lou's crane over the crate wall and calm whatever is smashing the scrapyard.",
             'Hulk calmed down, and joined you.', 'ironmouth', (26, 14), ['im_dagny_met'], ['hulk_trusted']),
        step('key', 'Go back to Dagny in the Yard Office.', 'Dagny gave you the foundry key.', 'ironmouth', (39, 17),
             ['hulk_trusted'], ['im_gate_open']),
        step('foundry', 'Go into the Dead Foundry. Ride the north belts, hold the press with STILL, and STEP over the molten ink.',
             'Fought your way up through the Dead Foundry.', 'dead_foundry', (18, 10), ['im_gate_open'],
             ['visited:foundry_crucible|iron_warden_defeated']),
        step('warden', 'Face the Iron Warden at the crucible. Crack its plates with a Power hero, and GUARD the pour.',
             'Beat the Iron Warden. The Power Stone woke up.', 'dead_foundry', (12, 7), ['visited:foundry_crucible'],
             ['iron_warden_defeated'], marker_map='foundry_crucible'),
        step('cooled', 'Go back to Ironmouth.', 'The furnace went quiet, and Ironmouth remembered.', 'ironmouth', (23, 20),
             ['iron_warden_defeated'], ['foundry_cooled']),
        CH5_NEXT_END,
    ],
}

PLACES5 = [
    {'id': 'scrap_canyon', 'name': 'Scrap Canyon', 'kind': 'route', 'world': [300, 432], 'rect': [276, 408, 52, 52],
     'links': ['ironmouth'], 'locked': 'lw_relit',
     'blurb': 'A canyon full of crashed starship pieces and sleeping robots. Magnet plates pull at your boots.',
     'spots': ['River landing', 'Magnet field', 'Robot graveyard'], 'rift_spawn': 'from_ferry'},
    {'id': 'ironmouth', 'name': 'Ironmouth', 'kind': 'town', 'world': [262, 344], 'rect': [230, 316, 64, 56],
     'links': ['dead_foundry'], 'locked': 'im_arrival_seen',
     'blurb': 'Rail yards and scrap towers, cranes over everything, sparks at night. Everyone builds something.',
     'spots': ['Ironmouth Center', 'Ironmouth Mart', "Sprocket's Garage", 'Yard Office', "Big Lou's crane", 'The scrapyard'],
     'rift_spawn': 'from_canyon'},
    {'id': 'dead_foundry', 'name': 'Dead Foundry', 'kind': 'dungeon', 'world': [262, 284], 'rect': [240, 264, 44, 40],
     'links': [], 'locked': 'im_gate_open',
     'blurb': 'A foundry that lit itself the night the star fell. Ink pours out of it like molten iron.',
     'spots': ['The belt hall', 'The stamping press', 'The crucible'], 'rift_spawn': 'entrance'},
]


def main():
    j = load('data/story/journal.json')
    chapters = [c for c in j['chapters'] if c['id'] not in ('chapter5', 'chapter6')]
    for c in chapters:
        if c['id'] == 'chapter4':
            c['steps'] = [s for s in c['steps'] if s['id'] != 'next']
    chapters.append(CHAPTER5)
    j['chapters'] = chapters
    dump('data/story/journal.json', j)
    w = load('data/story/world_map.json')
    ids = {p['id'] for p in PLACES5}
    w['places'] = [p for p in w['places'] if p['id'] not in ids] + PLACES5
    for p in w['places']:
        if p['id'] == 'lanternwick' and 'scrap_canyon' not in p['links']:
            p['links'].append('scrap_canyon')
    dump('data/story/world_map.json', w)
    print('journal: %d chapters; town map: %d places' % (len(j['chapters']), len(w['places'])))


if __name__ == '__main__':
    main()
