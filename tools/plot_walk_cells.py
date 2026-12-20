"""Keeps the town walk grids in step with the building pictures.

    python tools/plot_walk_cells.py           (lists blocked cells where no building is drawn; exit 1 if any)
    python tools/plot_walk_cells.py --fix     (makes those cells walkable in the map files)

Each building in Hopewell and Kogane Crossing stands on a square plot, and the town makers used to block the whole
square. The Gemini pictures are shorter or narrower than their plots (Kogane's low roofs leave two or three rows of
plain grass above a house), so you bumped into empty grass far from the house. A plot cell counts as empty when
the picture covers at most 10% of it and you can reach it from outside the plot (tools/gemini_buildings.empty_cells).
The makers (make_town.py, make_kogane_art.py) leave those cells walkable too, so a rebuild keeps the fix.
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
os.chdir(HERE)            # the makers read their pictures relative to tools/


def towns():
    import make_kogane_art as mk
    import make_town as mt
    kog = [(b[0], b[1], b[2], b[3], b[4]) for b in mk.BUILDINGS if b[0] in mk.FITTED]
    hw_map = json.load(open(os.path.join(ROOT, 'data/maps/hopewell_town.json'), encoding='utf-8'))
    hw = [(b['id'], b['x'], b['y'], b['w'], b['h']) for b in hw_map['buildings'] if b['id'] in mt.FITTED]
    return [('kogane_crossing', kog, mk.FITTED), ('hopewell_town', hw, mt.FITTED)]


def write_rows(path, old_rows, new_rows):
    """Changes only the walk grid's rows in the map file, keeping the rest of its hand-made layout."""
    text = open(path, encoding='utf-8').read()
    start = text.index('"blocked": [')
    end = text.index(']', start)
    parts = text[start:end].split('"')       # '"blocked": [\n  ', row 0, ',\n  ', row 1, ...
    rows = parts[3::2]
    assert rows == old_rows, path
    parts[3::2] = new_rows
    text = text[:start] + '"'.join(parts) + text[end:]
    assert json.loads(text)['blocked'] == new_rows
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        f.write(text)


def walls(fix=False):
    found = []
    for mid, plots, fitted in towns():
        path = os.path.join(ROOT, 'data/maps/%s.json' % mid)
        m = json.load(open(path, encoding='utf-8'))
        grid = [list(r) for r in m['blocked']]
        taken = {(int(c[0]), int(c[1])) for s in m.get('signs', []) for c in s['cells']}
        taken |= {(int(w['x']), int(w['y'])) for w in m.get('warps', [])}
        for bid, bx, by, bw, bh in plots:
            for c, r in fitted[bid].empty_cells:
                x, y = bx + c, by + r
                if grid[y][x] == '#' and (x, y) not in taken:
                    found.append((mid, bid, x, y))
                    grid[y][x] = '.'
        if fix:
            write_rows(path, m['blocked'], [''.join(r) for r in grid])
    return found


if __name__ == '__main__':
    fix = '--fix' in sys.argv
    out = walls(fix)
    for mid, bid, x, y in out:
        print('%s: %s at %d,%d is blocked but nothing is drawn there%s' % (mid, bid, x, y, ' (now walkable)' if fix else ''))
    print('%d invisible wall cell(s)%s' % (len(out), ' fixed' if fix else ''))
    sys.exit(1 if out and not fix else 0)
