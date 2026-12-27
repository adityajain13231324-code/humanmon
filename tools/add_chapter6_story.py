"""Chapter 6's story data: the Journal's Chapter 6, the Echo Archive on the Town Map, Ms. Reed and Hopewell's new lines,
the library stairs up to the Archive, and ECHO spots in old places. Safe to run more than once.

    python tools/add_chapter6_story.py

Hopewell's people live in data/story/hopewell_dialogue.json, whose first matching talk entry wins, so their Chapter 6
lines are put in front of their old ones (each entry carries "ch6": true so a second run replaces rather than adds).
The library's stairs and the old maps' ECHO spots are added to those maps' JSON here, like the Chapter 4 STILL spots.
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


def step(id_, goal, log, where, cell, show, done, end=False, marker_map=None):
    s = {'id': id_, 'goal': goal, 'log': log, 'where': where, 'marker': {'map': marker_map or where, 'cell': list(cell)}}
    if show:
        s['show'] = show
    if end:
        s['end'] = True
    else:
        s['done'] = done
    return s


CHAPTER6 = {
    'id': 'chapter6', 'title': 'Chapter 6: The Echo Archive',
    'summary': 'Home to Hopewell with Ms. Reed\'s lost book. The town is forgetting whole stories, and the library\'s '
               'roped-off stairs lead somewhere much bigger than the library.',
    'steps': [
        step('home', "Take Ms. Reed's book home to the Hopewell Library.", 'Ms. Reed got her book back, half of it blank.',
             'hopewell_town', (6, 5), ['foundry_cooled'], ['reed_book_returned'], marker_map='library'),
        step('stairs', 'Climb the library stairs into the Echo Archive.', 'Climbed into the Echo Archive.',
             'hopewell_town', (12, 4), ['reed_book_returned'], ['visited:echo_archive'], marker_map='library'),
        step('pages', "Find the five lost pages in the Archive's wings. Each wing needs a different power.",
             'Found all five pages. The white door opened.', 'echo_archive', (21, 25), ['visited:echo_archive'], ['ea_door_open']),
        step('jun', 'Jun is waiting by the white door.', 'Beat Jun in the Archive. His crystal spoke, and he told it no.',
             'echo_archive', (21, 20), ['ea_door_open'], ['rival_jun_6_won|echo_warden_defeated']),
        step('warden', 'Face the Echo Warden in the Silent Stacks. Mix your moves up, and GUARD the Silence.',
             'Beat the Echo Warden. The Mind Stone woke up. All six are awake.', 'echo_archive', (11, 7),
             ['ea_door_open'], ['echo_warden_defeated'], marker_map='echo_stacks'),
        step('read', 'Take the finished book to Ms. Reed.', 'Ms. Reed read you the story of the First Hand.',
             'hopewell_town', (6, 5), ['echo_warden_defeated'], ['reed_book_read'], marker_map='library'),
        step('next', 'All six Stones are awake. Far away, where the star fell, something white is spreading. '
             '(The finale is coming.)', '', 'hopewell_town', (40, 20), ['reed_book_read'], [], end=True),
    ],
}

PLACE6 = {'id': 'echo_archive', 'name': 'Echo Archive', 'kind': 'dungeon', 'world': [235, 222], 'rect': [215, 204, 40, 36],
          'links': [], 'locked': 'reed_book_returned',
          'blurb': 'Up the Hopewell Library\'s stairs: every story ever told, shelved, and going on for miles.',
          'spots': ['The Atrium', 'West Wing', 'Floating Stacks', 'Fallen Stacks', 'Page Storm', 'East Wing', 'Silent Stacks'],
          'rift_spawn': 'entrance'}

# Hopewell's new lines, in front of the old ones
HOPEWELL = {
    'librarian': [
        {'if': ['echo_warden_defeated', '!reed_book_read'], 'set': ['reed_book_read'], 'event': 'storybook', 'lines': [
            "[happy] You're back! And the book... every page is full again. Sit down. I want to read it to you."],
         'pages': [
            {'art': 'star', 'text': "Six Stones fell with the star. The First Hand caught them, and carried them."},
            {'art': 'blank', 'text': "Then came the Blank: the thing that makes a story never have been told. Towns, songs and names went white."},
            {'art': 'ring', 'text': "The First Hand could not beat it. So the Stones were put to sleep, with ink to guard them, and a ring of stones to wait for the next hand."},
            {'art': 'wake', 'text': "When all six wake, the Blank will wake too."}],
         'after_lines': ["...That's the last page. Oh. Oh, dear."]},
        {'if': ['reed_book_read'], 'lines': [
            "I've read it three times. The First Hand never wrote their own name. I think they wanted the story to be about the next one.",
            "Whatever the Blank is, you won't face it alone. Hopewell will remember you. I'll make sure of it."]},
        {'if': ['reed_book_returned'], 'lines': [
            "The rope's down. Go carefully up there. The pages of my book are somewhere in that Archive.",
            "Five of them. I can feel it, the way you feel a missing tooth."]},
        {'if': ['reed_book_found'], 'set': ['reed_book_returned'], 'lines': [
            "[happy] That's... that's it! LEGEND OF THE SIX STONES! Where on earth did you find it?",
            "Ironmouth? Inside a furnace? Well. It's been on quite a trip.",
            "But look: half the pages are blank. Not torn out. Blank. As if the story is being forgotten.",
            "There's one place they might be. Come with me.",
            "(Ms. Reed unhooks the rope across the stairs.) The archive upstairs. It's been closed for years. Now I know why."]},
    ],
    'comics_owner': [
        {'if': ['reed_book_found', '!echo_warden_defeated'], 'lines': [
            "Whole issues are gone now. Not blank. GONE. The covers are still here, and inside... nothing, not even the staples.",
            "I keep a list of what's missing. Yesterday I forgot what was on the list."]},
        {'if': ['echo_warden_defeated'], 'lines': ["[happy] They're back! Every issue! The words just... came back. I'm never throwing out a comic again."]},
    ],
    'kid': [
        {'if': ['reed_book_found', '!echo_warden_defeated'], 'lines': ["My favourite hero is... the one with the... um. I KNOW it. I knew it this morning."]},
        {'if': ['echo_warden_defeated'], 'lines': ["I remembered! I remembered ALL of them! Want me to say them? It'll take an hour."]},
    ],
    'hale': [
        {'if': ['echo_warden_defeated'], 'lines': [
            "[happy] Six Stones awake! The gauntlet is glowing white. I've never seen anything like it.",
            "But my instruments picked up something at the crash site. Something white, and it's spreading. When you're ready, we'll go and look. Together."]},
        {'if': ['reed_book_found'], 'lines': [
            "I've been reading old town records all night. Every page I read, the next one is harder to remember.",
            "Ms. Reed's book might explain it. Take it to her, quickly."]},
    ],
}

LIBRARY_DOOR = {'x': 12, 'y': 3, 'kind': 'door', 'dir': 'up', 'to': 'echo_archive', 'spawn': 'entrance',
                'require_flag': 'reed_book_returned', 'blocked_line': "A rope hangs across the stairs. Only Ms. Reed can lift it."}

# old places that remember (ECHO), on cells that already have something to read
ECHO_SPOTS = {
    'route1': [{'id': 'echo_route1_pedestals', 'cells': [[5, 5], [7, 4], [8, 4], [10, 5]]}],
    'route1_fork': [{'id': 'echo_route1_fork_stones', 'cells': [[6, 20]]}],
    'kogane_shrine_hall': [{'id': 'echo_kogane_altar', 'cells': [[5, 4], [6, 4], [7, 4], [8, 4]]}],
    'pagoda_floor_1': [{'id': 'echo_pagoda_stones', 'cells': [[2, 5], [3, 5], [2, 6], [3, 6]]}],
    'comet_hollow': [{'id': 'echo_comet_grit', 'cells': [[20, 14]]}],
}


def main():
    j = load('data/story/journal.json')
    chapters = [c for c in j['chapters'] if c['id'] != 'chapter6']
    for c in chapters:
        if c['id'] == 'chapter5':
            c['steps'] = [s for s in c['steps'] if s['id'] != 'next']
    chapters.append(CHAPTER6)
    j['chapters'] = chapters
    dump('data/story/journal.json', j)

    w = load('data/story/world_map.json')
    w['places'] = [p for p in w['places'] if p['id'] != 'echo_archive'] + [PLACE6]
    for p in w['places']:
        if p['id'] == 'hopewell_town' and 'echo_archive' not in p['links']:
            p['links'].append('echo_archive')
    dump('data/story/world_map.json', w)

    h = load('data/story/hopewell_dialogue.json')
    for who, entries in HOPEWELL.items():
        talk = [t for t in h['npcs'][who]['talk'] if not t.get('ch6')]
        h['npcs'][who]['talk'] = [dict(e, ch6=True) for e in entries] + talk
    h['signs']['library_stairs'] = ['The stairs go up to the archive.', 'A rope hangs across them. Only Ms. Reed can lift it.']
    dump('data/story/hopewell_dialogue.json', h)

    lib = load('data/maps/library.json')
    lib['warps'] = [x for x in lib['warps'] if x.get('to') != 'echo_archive'] + [LIBRARY_DOOR]
    lib['spawns']['from_archive'] = [12, 4, 'down']
    for s in lib['signs']:
        if s['id'] == 'library_stairs':
            s['cells'] = [c for c in s['cells'] if c != [12, 3]]
    dump('data/maps/library.json', lib)

    for mid, spots in ECHO_SPOTS.items():
        # one line at the top of the file, so the rest of the hand-laid-out JSON stays exactly as it was
        path = os.path.join(ROOT, 'data', 'maps', mid + '.json')
        lines = open(path, encoding='utf-8').read().split('\n')
        lines = [ln for ln in lines if not ln.startswith(' "echo_spots": ')]
        assert lines[0] == '{', mid
        lines.insert(1, ' "echo_spots": %s,' % json.dumps(spots, ensure_ascii=False))
        text = '\n'.join(lines)
        json.loads(text)
        open(path, 'w', encoding='utf-8').write(text)
    print('journal: %d chapters; town map: %d places; echo spots on %d maps' % (len(j['chapters']), len(w['places']), len(ECHO_SPOTS)))


if __name__ == '__main__':
    main()
