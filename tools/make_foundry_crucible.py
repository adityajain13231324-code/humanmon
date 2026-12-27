"""The Foundry Crucible (Chapter 5): the Iron Warden's arena at the top of the Dead Foundry (22 x 18).

A round iron platform over a pit of molten ink, the giant tilted crucible pouring above it. The Iron Warden stands in
front of the crucible. Once it is beaten the hooded writer's next sketch shows on the crucible's lip: an open book
(Chapter 6).

    python tools/chapter5_kit.py
    python tools/make_foundry_crucible.py
"""
import chapter5_kit as kit
from chapter5_maps import Canvas, T

W, H = 22, 18
ENTRY = (10, 11)
CENTRE, RAD = (11.0, 9.0), (8.6, 6.8)
RES = 'res://assets/overworld/kit/chapter5/props/'


def on_platform(x, y):
    dx, dy = (x + 0.5 - CENTRE[0]) / RAD[0], (y + 0.5 - CENTRE[1]) / RAD[1]
    return dx * dx + dy * dy <= 1.0


def build():
    c = Canvas('foundry_crucible', 'Foundry Crucible', W, H, art='chapter5', base='molten*')
    for y in range(H):
        for x in range(W):
            if on_platform(x, y):
                c.fill([(x, y)], 'iron*', walk=True)
    c.fill([(x, y) for x in ENTRY for y in range(H - 3, H)], 'iron*', walk=True)
    c.fill((8, 0, 6, 3), 'brick*', walk=False)
    c.prop('crucible', 11 * T, 4 * T, 3 * T, cells=[(x, 3) for x in range(9, 13)], shadow=False)
    c.prop('chain_hook', 4 * T, 4 * T, None, shadow=False)
    c.prop('chain_hook', 18 * T, 4 * T, None, shadow=False)
    return c


def main():
    c = build()
    r = c.reachable((10, 16))
    assert (12, 5) in r
    c.finish({
        'music': 'dead_foundry', 'music_fallback': 'sable_ink_cave', 'ambience': 'cave', 'covered': True, 'tint': '#d8b0a0', 'motes': 'embers', 'floor_sound': 'path',
        'warps': [{'x': x, 'y': H - 1, 'kind': 'step', 'to': 'dead_foundry', 'spawn': 'from_crucible', 'quiet': True} for x in ENTRY],
        'spawns': {'entrance': [10, 16, 'up']},
        'signs': [{'id': 'fc_crucible', 'cells': [[9, 3], [10, 3]]}],
        'overlays': [{'texture': RES + 'ink_sketch_book.png', 'x': 11 * T - 32, 'y': 3 * T + 2, 'show_if': 'iron_warden_defeated'}],
        'npcs': [{'id': 'fc_iron_warden', 'sprite_path': 'res://assets/battle/sheets/iron_warden.png', 'actor_kind': 'hero',
                  'x': 12, 'y': 5, 'facing': 'down', 'move': 'still', 'event': 'route_battle', 'encounter': 'iron_warden',
                  'level': 44, 'flag': 'iron_warden_defeated', 'hide_if': 'iron_warden_defeated', 'background': 'foundry_crucible',
                  'music': 'iron_warden_battle', 'music_fallback': 'boss', 'after_scene': 'iron_warden'}],
    })
    print('foundry crucible: %d walkable' % len(c.walk))


if __name__ == '__main__':
    main()
