"""The Silent Stacks (Chapter 6): the Echo Warden's room behind the Archive's white door (22 x 18).

A round room where every book is blank and white, pale light from a skylight, a lectern in the middle. The Echo
Warden waits by the lectern. Once it is beaten the hooded writer's last sketch shows on the lectern: a blank page
with one line across it (the finale).

    python tools/chapter6_kit.py
    python tools/make_echo_stacks.py
"""
import chapter6_kit as kit6
from chapter5_maps import Canvas, T

W, H = 22, 18
ENTRY = (10, 11)
CENTRE, RAD = (11.0, 8.6), (8.8, 7.0)
RES = 'res://assets/overworld/kit/chapter6/props/'


def in_room(x, y):
    dx, dy = (x + 0.5 - CENTRE[0]) / RAD[0], (y + 0.5 - CENTRE[1]) / RAD[1]
    return dx * dx + dy * dy <= 1.0


def build():
    c = Canvas('echo_stacks', 'Silent Stacks', W, H, art='chapter6', base='blankwall*', kitmod=kit6)
    for y in range(H):
        for x in range(W):
            if in_room(x, y):
                c.fill([(x, y)], 'stackfloor*', walk=True)
    c.fill([(x, y) for x in ENTRY for y in range(H - 3, H)], 'stackfloor*', walk=True)
    for (x, y, k) in ((3, 6, 'a'), (17, 6, 'b'), (4, 11, 'b'), (16, 11, 'a')):
        c.prop('blank_shelf_' + k, (x + 1) * T, (y + 1) * T, y * T - 32, cells=[(x, y), (x + 1, y)])
    c.prop('lectern', 11 * T + 16, 5 * T, 4 * T, cells=[(11, 4)])
    c.prop('skylight_glow', 11 * T + 16, 10 * T, None, shadow=False)
    return c


def main():
    c = build()
    r = c.reachable((10, 16))
    assert (12, 6) in r and (11, 5) in r
    c.finish({
        'music': 'echo_archive', 'music_fallback': 'grand_library', 'ambience': 'library', 'covered': True, 'tint': '#e6ecff', 'motes': 'pages', 'floor_sound': 'path',
        'warps': [{'x': x, 'y': H - 1, 'kind': 'step', 'to': 'echo_archive', 'spawn': 'from_stacks', 'quiet': True} for x in ENTRY],
        'spawns': {'entrance': [10, 16, 'up']},
        'signs': [{'id': 'es_lectern', 'cells': [[11, 4]]}],
        'overlays': [{'texture': RES + 'ink_sketch_page.png', 'x': 11 * T - 8, 'y': 3 * T + 6, 'show_if': 'echo_warden_defeated'}],
        'npcs': [{'id': 'es_echo_warden', 'sprite_path': 'res://assets/battle/sheets/echo_warden.png', 'actor_kind': 'hero',
                  'x': 11, 'y': 6, 'facing': 'down', 'move': 'still', 'event': 'route_battle', 'encounter': 'echo_warden',
                  'level': 48, 'flag': 'echo_warden_defeated', 'hide_if': 'echo_warden_defeated', 'background': 'echo_stacks',
                  'music': 'echo_warden_battle', 'music_fallback': 'boss', 'after_scene': 'echo_warden'}],
    })
    print('silent stacks: %d walkable' % len(c.walk))


if __name__ == '__main__':
    main()
