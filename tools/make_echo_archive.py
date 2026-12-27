"""The Echo Archive (Chapter 6): the endless library above the Hopewell Library (44 x 36).

Six rooms in two rows. Bottom row: the West Wing (REVEAL), the Atrium (the stairs up from Hopewell, the door to the
Silent Stacks) and the East Wing (GLOW). Top row: the Floating Stacks (STEP), the Fallen Stacks (SMASH) and the Page
Storm wing (STILL). Each wing keeps one lost page of Ms. Reed's book behind the power it needs; five pages open the
Silent Stacks door (EchoScenes). Loose pages drift over the floor in the West Wing and the Fallen Stacks: the Archive's
"tall grass", where wild heroes hide.

    python tools/chapter6_kit.py
    python tools/make_echo_archive.py
"""
import chapter6_kit as kit6
from chapter5_maps import Canvas, T

W, H = 44, 36
RES = 'res://assets/overworld/kit/chapter6/props/'
PAGE_TEX = 'res://assets/overworld/kit/chapter3/props/lib_page.png'
POTION_TEX = 'res://assets/overworld/route1/pickup_small_potion_32x32.png'

ATRIUM = (15, 19, 14, 15)       # x, y, w, h
WEST = (2, 19, 12, 15)
EAST = (30, 19, 12, 15)
NW = (2, 2, 12, 13)
NORTH = (15, 2, 14, 11)
NE = (30, 2, 12, 13)
DOOR = (21, 22)                 # the Silent Stacks door's two columns
DOOR_ROW = 18
WARP_ROW = 14                   # the corridor behind the door ends in the warp up to the Stacks
VOID_ROW = 8                    # the starry gap across the Floating Stacks
STEP_GAP = [(6, VOID_ROW), (7, VOID_ROW)]
REVEAL_WALL = (5, 21)
SMASH_SHELF = (21, 5)
STORM = [(35, 6), (36, 6), (35, 7), (36, 7)]
GLOW_LAMP = (32, 20)
GLOW_OPENS = [(33, 22), (33, 23)]
PAGES = {'ea_page_reveal': (3, 21), 'ea_page_step': (4, 3), 'ea_page_smash': (21, 3), 'ea_page_still': (39, 3),
         'ea_page_glow': (40, 21)}


def rect_cells(r):
    x0, y0, w, h = r
    return [(x, y) for x in range(x0, x0 + w) for y in range(y0, y0 + h)]


def build():
    c = Canvas('echo_archive', 'Echo Archive', W, H, art='chapter6', base='shelfwall*', kitmod=kit6)
    for r in (ATRIUM, WEST, EAST, NW, NORTH, NE):
        c.fill(r, 'marble*', walk=True)
    # the red runner from the stairs to the door, and the stairs' corridor
    c.fill([(x, y) for x in DOOR for y in range(ATRIUM[1], H)], 'carpet*', walk=True)
    c.fill([(x, y) for x in DOOR for y in range(WARP_ROW, DOOR_ROW + 1)], 'carpet*', walk=True)
    # doors between the rooms
    c.fill([(14, y) for y in (25, 26)], 'marble*', walk=True)          # Atrium <-> West Wing
    c.fill([(29, y) for y in (25, 26)], 'marble*', walk=True)          # Atrium <-> East Wing
    c.fill([(x, y) for x in (7, 8) for y in range(15, 19)], 'wood*', walk=True)      # West Wing -> Floating Stacks
    c.fill([(x, y) for x in (30, 31) for y in range(15, 19)], 'wood*', walk=True)    # East Wing -> Page Storm wing
    c.fill([(14, y) for y in (11, 12)], 'wood*', walk=True)            # Floating Stacks (south side) -> Fallen Stacks
    c.fill([(29, y) for y in (9, 10)], 'wood*', walk=True)             # Fallen Stacks -> Page Storm wing (south side)
    # REVEAL: a nook in the West Wing's north-west corner, behind one ink-fake shelf
    c.fill([(x, y) for x in range(2, 6) for y in range(19, 24)], 'shelfwall*', walk=False)
    c.fill([(x, y) for x in range(2, 5) for y in range(20, 23)], 'wood*', walk=True)
    c.fill([REVEAL_WALL], 'marble*', walk=True)                        # walkable in the file; the overworld blocks it
    # STEP: the Floating Stacks are split by a starry gap; only the plank-wide stretch can be crossed
    c.fill([(x, VOID_ROW) for x in range(NW[0], NW[0] + NW[2])], 'void*', walk=False)
    c.fill([(x, VOID_ROW - 1) for x in range(NW[0], NW[0] + NW[2]) if x not in (6, 7)], 'void*', walk=False)
    c.fill([(x, VOID_ROW + 1) for x in range(NW[0], NW[0] + NW[2]) if x not in (6, 7)], 'void*', walk=False)
    # SMASH: a fallen bookcase blocks the Fallen Stacks' reading alcove
    c.fill([(x, y) for x in range(19, 25) for y in range(2, 6)], 'shelfwall*', walk=False)
    c.fill([(x, y) for x in range(20, 24) for y in range(2, 5)], 'wood*', walk=True)
    c.fill([SMASH_SHELF], 'wood*', walk=True)
    # STILL: the Page Storm wing's north room is cut off but for one passage, where the pages whirl
    c.fill([(x, y) for x in range(NE[0], NE[0] + NE[2]) for y in (6, 7)], 'shelfwall*', walk=False)
    c.fill(STORM, 'wood*', walk=True)
    # GLOW: the dark reading room in the East Wing's north-east
    c.fill([(x, y) for x in range(33, 42) for y in range(19, 25)], 'shelfwall*', walk=False)
    c.fill([(x, y) for x in range(34, 42) for y in range(20, 24)], 'dark*', walk=True)
    c.fill(GLOW_OPENS, 'dark*', walk=False)                            # blocked in the file; GLOW frees them
    c.fill([GLOW_LAMP], 'marble*', walk=False)
    # loose pages (wild heroes)
    for r in ((6, 27, 7, 6), (16, 7, 3, 5), (25, 7, 3, 5)):
        for (x, y) in rect_cells(r):
            if (x, y) in c.walk:
                c.fill([(x, y)], 'pages*', terrain=',')
    # props: shelves standing in the rooms, lecterns with the wing plaques, lamps, desks
    for (x, y, k) in ((17, 27, 'a'), (25, 27, 'b'), (17, 31, 'c'), (25, 31, 'a')):
        c.prop('tall_shelf_' + k, (x + 1) * T, (y + 1) * T, y * T - 32, cells=[(x, y), (x + 1, y)])
    for (x, y, k) in ((4, 30, 'b'), (31, 30, 'c'), (38, 30, 'a'), (10, 11, 'a'), (3, 12, 'c'), (32, 11, 'b'), (39, 11, 'c')):
        c.prop('tall_shelf_' + k, (x + 1) * T, (y + 1) * T, y * T - 32, cells=[(x, y), (x + 1, y)])
    for (x, y) in ((9, 4), (3, 6)):
        c.prop('float_shelf_a' if x > 5 else 'float_shelf_b', (x + 1) * T, (y + 1) * T + 16, y * T - 16, cells=[(x, y), (x + 1, y)])
    for (x, y) in ((16, 20), (27, 20)):
        c.prop('reading_lamp_lit', x * T + 16, (y + 1) * T, y * T - 16, cells=[(x, y)])
    c.prop('reading_desk', 39 * T, 33 * T, 32 * T, cells=[(38, 32), (39, 32)])
    c.prop('reading_desk', 6 * T, 3 * T + 16, 2 * T, cells=[(5, 2), (6, 2)])
    c.prop('globe', 27 * T + 16, 33 * T, 32 * T, cells=[(27, 32)])
    c.prop('book_pile_a', 16 * T + 16, 33 * T, cells=[(16, 32)])
    c.prop('book_pile_b', 40 * T + 16, 14 * T, cells=[(40, 13)])
    for (x, y) in ((18, 21), (12, 24), (12, 13), (17, 11), (33, 13), (31, 24)):
        c.prop('lectern', x * T + 16, (y + 1) * T, y * T, cells=[(x, y)])
    return c


SIGNS = [
    {'id': 'ea_plaque', 'cells': [[18, 21]]},
    {'id': 'ea_sign_west', 'cells': [[12, 24]]},
    {'id': 'ea_sign_floating', 'cells': [[12, 13]]},
    {'id': 'ea_sign_fallen', 'cells': [[17, 11]]},
    {'id': 'ea_sign_storm', 'cells': [[33, 13]]},
    {'id': 'ea_sign_east', 'cells': [[31, 24]]},
    {'id': 'ea_globe', 'cells': [[27, 32]]},
]

PAGE_LINES = {
    'ea_page_reveal': ["You found a lost page of LEGEND OF THE SIX STONES!",
                       "'...the First Hand was not a king or a soldier. Only someone who would not let the story end...'"],
    'ea_page_step': ["You found a lost page of LEGEND OF THE SIX STONES!",
                     "'...six Stones fell with the star, and the First Hand carried them on one hand, across the whole land...'"],
    'ea_page_smash': ["You found a lost page of LEGEND OF THE SIX STONES!",
                      "'...the Blank came in the night. It does not burn or break. It makes the story never have been told...'"],
    'ea_page_still': ["You found a lost page of LEGEND OF THE SIX STONES!",
                      "'...so the First Hand set the Stones to sleep in six places, with a guard of ink at each, and built a ring of stones to wait...'"],
    'ea_page_glow': ["You found a lost page of LEGEND OF THE SIX STONES!",
                     "'...when the next hand comes, the Stones will wake one by one. Whoever carries them should keep a story worth remembering.'"],
}


def write(c):
    return c.finish({
        'music': 'echo_archive', 'music_fallback': 'grand_library', 'ambience': 'library', 'covered': True, 'tint': '#fff6e6', 'motes': 'pages', 'floor_sound': 'wood',
        'warps': [{'x': x, 'y': H - 1, 'kind': 'step', 'to': 'library', 'spawn': 'from_archive', 'quiet': True} for x in DOOR] +
                 [{'x': x, 'y': WARP_ROW, 'kind': 'step', 'to': 'echo_stacks', 'spawn': 'entrance', 'quiet': True} for x in DOOR],
        'spawns': {'entrance': [21, 33, 'up'], 'from_stacks': [21, 16, 'down']},
        'signs': SIGNS,
        'overlays': [{'texture': RES + 'stacks_door_shut.png', 'x': DOOR[0] * T, 'y': (DOOR_ROW + 1) * T - 96,
                      'blocks': [[x, DOOR_ROW] for x in DOOR], 'hide_if': 'ea_door_open', 'front': True},
                     {'texture': RES + 'stacks_door_open.png', 'x': DOOR[0] * T, 'y': (DOOR_ROW + 1) * T - 96,
                      'show_if': 'ea_door_open'}],
        'reveal_walls': [{'id': 'ea_fake_shelf', 'x': REVEAL_WALL[0], 'y': REVEAL_WALL[1]}],
        'step_gaps': [{'id': 'ea_void', 'cells': [list(g) for g in STEP_GAP]}],
        'smash_rocks': [{'id': 'ea_fallen_shelf', 'x': SMASH_SHELF[0], 'y': SMASH_SHELF[1], 'kind': 'books'}],
        'still_things': [{'id': 'ea_page_storm', 'cells': [list(s) for s in STORM], 'texture': RES + 'page_storm.png', 'frames': 4,
                          'fps': 6, 'x': 35 * T, 'y': 6 * T, 'freeze': 5,
                          'look': 'A whirlwind of loose pages fills the passage. Every time one settles, another lifts.'}],
        'glow_spots': [{'id': 'ea_reading_lamp', 'cells': [list(GLOW_LAMP)], 'flag': 'ea_lamp_lit', 'x': GLOW_LAMP[0] * T + 16,
                        'y': (GLOW_LAMP[1] + 1) * T - 56, 'texture': RES + 'reading_lamp_cold.png', 'lit_texture': RES + 'reading_lamp_lit.png',
                        'opens': [list(o) for o in GLOW_OPENS],
                        'cold': ["A reading lamp with no bulb. Beyond it, a reading room so dark the shelves look like a wall."],
                        'ask': 'Light the reading lamp with GLOW?',
                        'lit': ["The Soul Stone's light fills the lamp. Gold light runs across the floor of the dark reading room,",
                                "and the dark steps back like a curtain."],
                        'done': ["The reading lamp glows gold. The dark reading room stays lit."]}],
        'pickups': [dict({'id': pid, 'x': p[0], 'y': p[1], 'key': True, 'texture': PAGE_TEX, 'lines': PAGE_LINES[pid]})
                    for pid, p in PAGES.items()] + [
            {'id': 'ea_ether', 'x': 40, 'y': 33, 'item': 'ether', 'texture': POTION_TEX,
             'lines': ['An Ether, tucked into a book about patience.']},
            {'id': 'ea_revive', 'x': 12, 'y': 3, 'item': 'revive_shard', 'texture': POTION_TEX,
             'lines': ['A Revive Shard on a floating shelf, used as a bookmark.']},
            {'id': 'ea_big_potion', 'x': 27, 'y': 10, 'item': 'big_potion', 'texture': POTION_TEX,
             'lines': ['A Big Potion under a pile of fallen atlases.']},
        ],
        'npcs': [
            {'id': 'ea_penn', 'sprite': 'librarian', 'x': 26, 'y': 23, 'facing': 'left', 'move': 'still', 'event': 'route_battle',
             'encounter': 'ea_penn', 'level': 41, 'flag': 'ea_penn_won', 'background': 'echo_archive', 'sight': 4},
            {'id': 'ea_twin_readers', 'sprite': 'student', 'x': 7, 'y': 12, 'facing': 'down', 'move': 'still', 'event': 'route_battle',
             'encounter': 'ea_twin_readers', 'level': 38, 'flag': 'ea_twin_readers_won', 'background': 'echo_archive', 'sight': 3},
            {'id': 'ea_reader', 'sprite': 'grandpa', 'x': 37, 'y': 27, 'facing': 'left', 'move': 'still'},
            {'id': 'ea_jun', 'sprite': 'rival_jun', 'x': 21, 'y': 20, 'facing': 'down', 'move': 'still', 'event': 'route_battle',
             'encounter': 'ea_jun', 'level': 39, 'flag': 'rival_jun_6_won', 'background': 'echo_archive', 'show_if': 'ea_door_open',
             'hide_if': 'ea_jun_left', 'leaves': {'to': [21, 34], 'flag': 'ea_jun_left'}},
        ],
    })


def check(c):
    walls = [REVEAL_WALL, SMASH_SHELF] + STEP_GAP + STORM
    start = (21, 33)
    r = c.reachable(start, extra_blocked=walls)
    for pid, p in PAGES.items():
        assert p not in r, '%s must need its power' % pid
    for cell in ((3, 30), (10, 13), (37, 27), (33, 12), (17, 12), (7, 13)):
        assert cell in r, '%s should be reachable on foot' % (cell,)
    c.walk |= set(STEP_GAP) | set(GLOW_OPENS)          # with STEP and GLOW the gap and the dark room's doorway are open
    full = c.reachable(start, extra_blocked=[])
    c.walk -= set(STEP_GAP) | set(GLOW_OPENS)
    for pid, p in PAGES.items():
        assert p in full, '%s is not reachable with every power' % pid
    print('echo archive: %d walkable, %d reachable on foot' % (len(c.walk), len(r)))


def main():
    c = build()
    check(c)
    write(c)


if __name__ == '__main__':
    main()
