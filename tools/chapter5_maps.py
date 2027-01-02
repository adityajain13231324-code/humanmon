"""Shared helpers for the Chapter 5 and 6 map makers: a tile canvas that paints ground tiles, stands props, keeps the
walk grid and writes the map JSON. Every map maker builds one Canvas, fills it, and calls finish().

    canvas = Canvas('scrap_canyon', 'Scrap Canyon', 48, 40, art='chapter5')
    canvas.fill(rect, 'sand', walk=True)
    canvas.prop('hull_a', cx_px, bottom_px, cells=[...])
    canvas.finish(extra_json)

The JSON keeps hand edits to "npcs" (and music) if the file already exists, like the Chapter 4 makers.
"""
import json
import os
from collections import deque

from PIL import Image, ImageDraw, ImageFilter

import chapter5_kit as kit
from pixelart import hexc, new, rect, rng, shade_rect

ROOT = kit.ROOT
T = 32
DIRS = {'up': (0, -1), 'down': (0, 1), 'left': (-1, 0), 'right': (1, 0)}


def stand(img, above, pic, cx, bottom, above_from=None, shadow=True):
    x, y = int(cx - pic.width / 2), int(bottom - pic.height)
    if shadow:
        sh = new(img.width, img.height)
        ImageDraw.Draw(sh).ellipse([x + 4, bottom - 7, x + pic.width - 4, bottom + 5], fill=(8, 10, 16, 90))
        img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(3)))
    img.alpha_composite(pic, (x, y))
    if above is not None and above_from is not None and above_from > y:
        above.alpha_composite(pic.crop((0, 0, pic.width, int(above_from) - y)), (x, y))
    return x, y


class Canvas:
    def __init__(self, map_id, name, w, h, art='chapter5', base='sand', base_walk=False, indoor=False, kitmod=None):
        self.id, self.name, self.w, self.h = map_id, name, w, h
        self.kit = kitmod or kit         # the art kit the tile and prop names come from (Chapter 6 passes its own)
        self.art = art
        self.indoor = indoor
        self.tiles = [[base] * w for _ in range(h)]
        self.walk = set()
        self.terrain = {}           # (x, y) -> ',' (tall grass) or other char
        self.props = []             # (sort_bottom, callable)
        self.data = {}
        if base_walk:
            self.walk = {(x, y) for x in range(w) for y in range(h)}
        self.ground = new(w * T, h * T)
        self.above = new(w * T, h * T)
        self.tile_cache = {}

    # ---------------------------------------------------------------- ground
    def fill(self, cells, tile, walk=None, terrain=None):
        """Sets every cell in `cells` (an iterable of (x, y), or a rect tuple (x, y, w, h)) to a tile name. A name ending
        in '*' picks a numbered variant per cell (sand_0..sand_3)."""
        if isinstance(cells, tuple) and len(cells) == 4 and all(isinstance(v, int) for v in cells):
            x0, y0, ww, hh = cells
            cells = [(x, y) for x in range(x0, x0 + ww) for y in range(y0, y0 + hh)]
        for (x, y) in cells:
            if not (0 <= x < self.w and 0 <= y < self.h):
                continue
            self.tiles[y][x] = tile
            if walk is True:
                self.walk.add((x, y))
            elif walk is False:
                self.walk.discard((x, y))
            if terrain is not None:
                self.terrain[(x, y)] = terrain

    def _tile_img(self, name, x, y):
        if name.endswith('*'):
            stem = name[:-1]
            n = 0
            while os.path.exists(os.path.join(self.kit.KIT, 'tiles', '%s_%d.png' % (stem, n))):
                n += 1
            name = '%s_%d' % (stem, rng('cv', self.id, x, y).randint(0, max(0, n - 1)))
        if name not in self.tile_cache:
            self.tile_cache[name] = self.kit.tile(name)
        return self.tile_cache[name]

    def paint_ground(self):
        for y in range(self.h):
            for x in range(self.w):
                self.ground.alpha_composite(self._tile_img(self.tiles[y][x], x, y), (x * T, y * T))
        # a soft dark edge where walkable ground meets a wall, so the walls read as higher
        d = ImageDraw.Draw(self.ground)
        for (x, y) in self.walk:
            if (x, y - 1) not in self.walk and y > 0:
                shade_rect(d, x * T, y * T, T, 4, (0, 0, 0, 70))

    # ---------------------------------------------------------------- props
    def prop(self, pic, cx, bottom, above_from=None, cells=(), shadow=True, front=False):
        """Stands a prop (a kit name or an Image) with its feet at (cx, bottom) in pixels; `cells` become blocked;
        everything above `above_from` (pixels) is drawn over the player too."""
        img = self.kit.prop(pic) if isinstance(pic, str) else pic
        for c in cells:
            self.walk.discard(tuple(c))
        self.props.append((bottom, img, cx, above_from, shadow))

    def paint_props(self):
        for (bottom, img, cx, above_from, shadow) in sorted(self.props, key=lambda p: p[0]):
            stand(self.ground, self.above, img, cx, bottom, above_from, shadow)

    # ---------------------------------------------------------------- checks
    def reachable(self, start, extra_blocked=(), slides=None):
        """Cells you can walk to from `start`, with magnet rails/belts pulling you along (slides: {cell: dir})."""
        slides = slides or {}
        blocked = set(extra_blocked)

        def free(c):
            return c in self.walk and c not in blocked

        def settle(c):
            seen = set()
            while c in slides and c not in seen:
                seen.add(c)
                dx, dy = DIRS[slides[c]]
                n = (c[0] + dx, c[1] + dy)
                if not free(n):
                    break
                c = n
            return c

        start = settle(start)
        out = {start}
        q = deque([start])
        while q:
            c = q.popleft()
            for dx, dy in DIRS.values():
                n = (c[0] + dx, c[1] + dy)
                if free(n):
                    n = settle(n)
                    if n not in out:
                        out.add(n)
                        q.append(n)
        return out

    # ---------------------------------------------------------------- write
    def finish(self, extra, keep=('music', 'music_fallback', 'ambience', 'music_after')):
        # a sign on open ground gets a wooden signpost (from the Chapter 2 kit) and blocks its cell, so you read it
        # by facing it, like every other sign in the game
        post = None
        for sg in extra.get('signs', []):
            cells = [tuple(c) for c in sg['cells']]
            if len(cells) == 1 and cells[0] in self.walk:
                if post is None:
                    post = Image.open(os.path.join(ROOT, 'assets', 'overworld', 'kit', 'chapter2', 'props', 'signpost.png')).convert('RGBA')
                x, y = cells[0]
                self.prop(post, x * T + 16, (y + 1) * T, above_from=y * T, cells=cells)
        self.paint_ground()
        self.paint_props()
        out = os.path.join(ROOT, 'assets', 'overworld', self.art)
        os.makedirs(out, exist_ok=True)
        self.ground.save(os.path.join(out, self.id + '_ground.png'), optimize=True)
        self.above.save(os.path.join(out, self.id + '_above.png'), optimize=True)
        prev = self.ground.copy()
        prev.alpha_composite(self.above)
        os.makedirs(os.path.join(ROOT, 'tools', 'preview'), exist_ok=True)
        prev.save(os.path.join(ROOT, 'tools', 'preview', self.id + '.png'))
        path = os.path.join(ROOT, 'data', 'maps', self.id + '.json')
        old = json.load(open(path, encoding='utf-8')) if os.path.exists(path) else {}
        res = 'res://assets/overworld/%s/' % self.art
        data = {
            'id': self.id, 'name': self.name, 'width': self.w, 'height': self.h, 'tile': T, 'indoor': self.indoor,
            'ground': res + self.id + '_ground.png', 'above': res + self.id + '_above.png',
            'blocked': [''.join('.' if (x, y) in self.walk else '#' for x in range(self.w)) for y in range(self.h)],
            'terrain': [''.join(self.terrain.get((x, y), '.') for x in range(self.w)) for y in range(self.h)],
        }
        data.update(extra)
        for k in keep:
            if k in old and k != 'npcs':
                data[k] = old[k]
        if 'npcs' in keep and old.get('npcs'):
            data['npcs'] = old['npcs']
        with open(path, 'w', encoding='utf-8') as f:
            json.dump(data, f, indent=1)
            f.write('\n')
        return data
