"""No invisible walls round buildings: checks the Hopewell and Kogane walk grids against the building pictures.

    python tests/walk_grid_test.py          (also run by tools/check_everything.py)

Each town building stands on a square plot, and the town makers used to block the whole square. Most pictures are
shorter or narrower than their plot (Kogane's low roofs leave two or three rows of grass above a house), so you were
stopped on empty grass far from the house (the owner's report, 20 Dec 2026: on the dirt road above Kogane's houses 5
and 6, the step down was blocked). A plot cell the picture leaves (almost) empty must be walkable
(tools/plot_walk_cells.py finds and fixes them). The test first runs the rule on a picture made short on purpose,
so a rule that stopped working fails loudly instead of passing everything.
"""
import json
import os
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
import gemini_buildings as gb      # noqa: E402
import plot_walk_cells             # noqa: E402

checks = 0
failures = 0


def check(ok, what):
    global checks, failures
    checks += 1
    if not ok:
        failures += 1
        print('FAIL:', what)


def self_test():
    # A 4x3-tile house picture on a 5x6 plot: the top three rows and the outer columns are empty grass.
    pic = Image.new('RGBA', (4 * 32, 3 * 32), (120, 60, 40, 255))
    empty = set(gb.empty_cells(pic, 5, 6))
    check({(c, r) for c in range(5) for r in range(3)} <= empty, 'the empty rows above a short picture count as empty')
    check(not any((c, r) in empty for c in range(1, 4) for r in range(3, 6)), 'cells the picture covers stay solid')
    # A closed courtyard inside a building is not reachable from outside, so it stays as it is.
    ring = np.full((3 * 32, 3 * 32, 4), 255, np.uint8)
    ring[32:64, 32:64, 3] = 0
    check((1, 1) not in gb.empty_cells(Image.fromarray(ring, 'RGBA'), 3, 3), 'an enclosed gap stays blocked')


def towns():
    found = plot_walk_cells.walls(fix=False)
    for mid, bid, x, y in found:
        check(False, '%s: the %s plot blocks %d,%d where nothing is drawn' % (mid, bid, x, y))
    check(not found, 'no invisible walls on building plots')
    kog = json.load(open(os.path.join(ROOT, 'data/maps/kogane_crossing.json'), encoding='utf-8'))
    # The owner's spot: the dirt road above houses 5 and 6. The grass row under the road is open, and the roofs stop you.
    check(kog['blocked'][15][5:10] == '.....', 'the grass row above Kogane house 5 is walkable (%s)' % kog['blocked'][15][5:10])
    check(kog['blocked'][15][11] == '.', 'the grass left of house 6 is walkable')
    check(kog['blocked'][17][6:9] == '###', 'house 5 itself still blocks')


if __name__ == '__main__':
    self_test()
    towns()
    print('WALK GRIDS: %d checks, %d failures' % (checks, failures))
    sys.exit(1 if failures else 0)
