"""Hair, hats and other head pieces for the Custom Hero, drawn in "head units".

Every function draws on an H (a Pen seen through a scale and an origin), so the same shape is used
for the 32x48 map sprite (k = 1), the 64x64 portrait (k ~ 1.8) and the big back view in the battle
intro (k ~ 1.6). Units: the head is 18 wide facing down/up and 16 wide from the side, the top of the
hair is y = 0 and the chin about y = 20 (same numbers as tools/make_people.py).
view is 'down', 'up' or 'left' (right is drawn by mirroring left).
"""

HL = ('hair2', 1.0)     # highlight / dye streak
HD = ('hair', 0.78)     # hair in shadow
HC = 'hair'


class H:
    def __init__(self, pen, x, y, k=1.0, ky=None):
        self.p, self.x, self.y, self.k = pen, x, y, k
        self.ky = k if ky is None else ky

    def X(self, v):
        return int(round(self.x + v * self.k))

    def Y(self, v):
        return int(round(self.y + v * self.ky))

    def S(self, v):
        return max(1, int(round(v * self.k)))

    def SY(self, v):
        return max(1, int(round(v * self.ky)))

    def rect(self, x, y, w, h, spec):
        self.p.rect(self.X(x), self.Y(y), self.S(w), self.SY(h), spec)

    def ell(self, x, y, w, h, spec):
        self.p.ellipse(self.X(x), self.Y(y), self.S(w), self.SY(h), spec)

    def poly(self, pts, spec):
        self.p.poly([(self.X(a), self.Y(b)) for a, b in pts], spec)

    def dot(self, x, y, spec):
        self.p.rect(self.X(x), self.Y(y), self.S(1), self.SY(1), spec)

    def line(self, pts, spec, w=1):
        self.p.line([(self.X(a), self.Y(b)) for a, b in pts], spec, width=self.S(w))


def W(view):
    return 16 if view == 'left' else 18


# ------------------------------------------------------------------ base hair shapes

def _cap_down(h, hw, bangs=True, locks=9):
    h.ell(0, 0, hw, 13, HC)
    if locks:
        h.rect(0, 6, 3, locks, HC)
        h.rect(hw - 3, 6, 3, locks, HC)
    if bangs:
        for bx in range(3, hw - 3, 3):
            h.poly([(bx, 10), (bx + 3, 10), (bx + 1, 13)], HC)
    h.rect(3, 2, hw - 9, 2, HL)
    h.rect(hw - 4, 5, 2, 5, HD)


def _cap_up(h, hw, tall=17):
    h.ell(0, 0, hw, tall, HC)
    h.rect(3, 3, hw - 8, 2, HL)


def _cap_left(h, hw, back=11):
    h.ell(1, 0, hw, 13, HC)
    h.rect(7, 5, hw - 7, back, HC)
    h.rect(2, 7, 3, 4, HC)
    h.rect(5, 2, 6, 2, HL)
    h.rect(hw - 2, 5, 2, 9, HD)


def hair_spiky(h, view):
    hw = W(view)
    if view == 'up':
        _cap_up(h, hw)
        for sx in range(1, hw - 1, 4):
            h.poly([(sx, 3), (sx + 2, -2), (sx + 4, 3)], HC)
    elif view == 'down':
        _cap_down(h, hw)
        for sx in range(0, hw - 2, 4):
            h.poly([(sx, 4), (sx + 2, -2), (sx + 5, 4)], HC)
        h.poly([(-1, 8), (2, 5), (2, 10)], HC)
        h.poly([(hw, 8), (hw - 3, 5), (hw - 3, 10)], HC)
    else:
        _cap_left(h, hw)
        for sx in range(2, hw, 4):
            h.poly([(sx, 4), (sx + 3, -2), (sx + 5, 4)], HC)
        h.poly([(hw - 1, 6), (hw + 3, 4), (hw - 1, 11)], HC)


def hair_short(h, view):
    hw = W(view)
    if view == 'up':
        _cap_up(h, hw, 16)
    elif view == 'down':
        _cap_down(h, hw, locks=7)
    else:
        _cap_left(h, hw, 9)


def hair_buzz(h, view):
    hw = W(view)
    sh = ('hair', 0.9)
    if view == 'up':
        h.ell(1, 1, hw - 2, 14, sh)
        h.rect(4, 3, hw - 9, 1, HL)
    elif view == 'down':
        h.ell(1, 1, hw - 2, 10, sh)
        h.rect(1, 6, 2, 4, sh)
        h.rect(hw - 3, 6, 2, 4, sh)
        h.rect(4, 2, hw - 10, 1, HL)
    else:
        h.ell(2, 1, hw - 2, 10, sh)
        h.rect(8, 5, hw - 8, 7, sh)
        h.rect(5, 2, 5, 1, HL)


def hair_messy(h, view):
    hw = W(view)
    if view == 'up':
        _cap_up(h, hw)
        for sx, top in ((0, 1), (4, -2), (8, 0), (12, -2), (15, 2)):
            h.poly([(sx, 4), (sx + 2, top), (sx + 4, 4)], HC)
        h.poly([(-1, 10), (1, 7), (2, 13)], HC)
        h.poly([(hw + 1, 10), (hw - 1, 7), (hw - 2, 13)], HC)
    elif view == 'down':
        _cap_down(h, hw, bangs=False)
        for bx, d in ((2, 13), (5, 11), (8, 14), (11, 11), (13, 13)):
            h.poly([(bx, 9), (bx + 4, 9), (bx + 1, d)], HC)
        for sx, top in ((0, 1), (4, -2), (8, 0), (12, -2), (15, 2)):
            h.poly([(sx, 4), (sx + 2, top), (sx + 4, 4)], HC)
        h.poly([(-2, 11), (1, 6), (2, 13)], HC)
        h.poly([(hw + 2, 11), (hw - 1, 6), (hw - 2, 13)], HC)
    else:
        _cap_left(h, hw)
        for sx, top in ((1, 0), (5, -2), (9, -1), (13, 1)):
            h.poly([(sx, 4), (sx + 2, top), (sx + 4, 4)], HC)
        h.poly([(hw - 1, 6), (hw + 3, 9), (hw - 1, 13)], HC)
        h.poly([(1, 7), (-1, 12), (4, 10)], HC)


def hair_long(h, view):
    hw = W(view)
    if view == 'up':
        _cap_up(h, hw, 19)
        h.rect(1, 12, hw - 2, 14, HC)
        h.rect(hw - 4, 12, 2, 14, HD)
        h.rect(4, 14, 1, 10, HL)
    elif view == 'down':
        _cap_down(h, hw, locks=0)
        h.rect(0, 6, 3, 19, HC)
        h.rect(hw - 3, 6, 3, 19, HC)
        h.rect(hw - 2, 10, 1, 14, HD)
    else:
        _cap_left(h, hw, 21)
        h.rect(9, 16, hw - 9, 10, HC)
        h.rect(hw - 2, 14, 2, 12, HD)


def hair_ponytail(h, view):
    hw = W(view)
    if view == 'up':
        _cap_up(h, hw, 16)
        h.ell(hw // 2 - 3, 6, 6, 5, ('hair', 0.85))
        h.rect(hw // 2 - 2, 9, 4, 14, HC)
        h.rect(hw // 2 + 1, 9, 1, 14, HD)
        h.rect(hw // 2 - 2, 8, 4, 2, 'extra')
    elif view == 'down':
        _cap_down(h, hw, locks=7)
    else:
        _cap_left(h, hw, 9)
        h.rect(hw - 1, 5, 2, 3, 'extra')
        h.poly([(hw, 5), (hw + 5, 8), (hw + 6, 18), (hw + 2, 22), (hw + 1, 10)], HC)
        h.rect(hw + 3, 10, 1, 9, HD)


def hair_twintails(h, view):
    hw = W(view)
    if view == 'up':
        _cap_up(h, hw, 16)
        for x0 in (-4, hw):
            h.ell(x0, 6, 5, 18, HC)
            h.rect(x0 + 1, 6, 3, 2, 'extra')
    elif view == 'down':
        _cap_down(h, hw, locks=7)
        for x0 in (-4, hw - 1):
            h.ell(x0, 6, 5, 18, HC)
            h.rect(x0 + 1, 6, 3, 2, 'extra')
            h.rect(x0 + (3 if x0 > 0 else 1), 10, 1, 12, HD)
    else:
        _cap_left(h, hw, 9)
        h.ell(hw - 3, 6, 6, 18, HC)
        h.rect(hw - 2, 6, 4, 2, 'extra')
        h.rect(hw + 1, 10, 1, 12, HD)


def hair_bun(h, view):
    hw = W(view)
    if view == 'up':
        _cap_up(h, hw, 17)
        h.ell(5, -3, 8, 7, HC)
        h.rect(7, -2, 3, 1, HL)
    elif view == 'down':
        _cap_down(h, hw)
        h.ell(5, -4, 8, 7, HC)
        h.rect(7, -3, 3, 1, HL)
    else:
        _cap_left(h, hw)
        h.ell(10, -2, 8, 7, HC)


def hair_mohawk(h, view):
    hw = W(view)
    side = ('hair', 0.62)
    if view == 'up':
        h.ell(1, 2, hw - 2, 14, side)
        h.rect(hw // 2 - 3, -4, 6, 18, HC)
        h.rect(hw // 2 - 2, -4, 2, 16, HL)
    elif view == 'down':
        h.ell(1, 2, hw - 2, 9, side)
        h.rect(1, 6, 2, 4, side)
        h.rect(hw - 3, 6, 2, 4, side)
        h.poly([(hw // 2 - 3, 6), (hw // 2 - 3, -2), (hw // 2, -5), (hw // 2 + 3, -2), (hw // 2 + 3, 6)], HC)
        h.rect(hw // 2 - 1, -3, 2, 8, HL)
    else:
        h.ell(2, 2, hw - 2, 9, side)
        h.rect(8, 5, hw - 8, 6, side)
        for i, sx in enumerate(range(1, hw + 1, 3)):
            h.poly([(sx, 4), (sx + 2, -4 + (i % 2)), (sx + 4, 4)], HC)
        h.rect(2, 1, hw - 2, 3, HC)
        h.rect(4, 0, hw - 6, 1, HL)


def hair_afro(h, view):
    hw = W(view)
    if view == 'up':
        h.ell(-3, -4, hw + 6, 22, HC)
        h.ell(1, -2, hw - 4, 6, HL)
    elif view == 'down':
        h.ell(-3, -5, hw + 6, 17, HC)
        h.rect(-2, 4, 4, 9, HC)
        h.rect(hw - 2, 4, 4, 9, HC)
        h.ell(1, -3, hw - 6, 4, HL)
        for bx in range(2, hw - 2, 3):
            h.rect(bx, 9, 3, 2, HC)
    else:
        h.ell(-2, -5, hw + 6, 17, HC)
        h.rect(6, 4, hw - 2, 11, HC)
        h.ell(1, -3, hw - 6, 4, HL)


def hair_swoop(h, view):
    hw = W(view)
    if view == 'up':
        _cap_up(h, hw, 17)
    elif view == 'down':
        _cap_down(h, hw, bangs=False, locks=8)
        h.poly([(1, 4), (hw - 2, 4), (hw - 3, 9), (7, 13), (2, 15), (1, 9)], HC)
        h.poly([(3, 6), (hw - 4, 5), (6, 10)], HL)
    else:
        _cap_left(h, hw, 10)
        h.poly([(1, 4), (8, 3), (6, 10), (0, 14), (-1, 9)], HC)
        h.poly([(2, 5), (6, 4), (2, 10)], HL)


def hair_bald(h, view):
    hw = W(view)
    if view == 'down':
        h.rect(1, 5, 1, 1, ('skin', 1.25))
        h.rect(5, 3, 3, 1, ('skin', 1.2))
    elif view == 'up':
        h.rect(5, 3, 4, 1, ('skin', 1.2))


def hair_wild(h, view):
    hw = W(view)
    if view == 'up':
        _cap_up(h, hw, 19)
        for sx in range(-2, hw + 2, 4):
            h.poly([(sx, 6), (sx + 3, -4), (sx + 5, 6)], HC)
        for sy in (8, 13, 18):
            h.poly([(1, sy), (-4, sy + 4), (2, sy + 5)], HC)
            h.poly([(hw - 1, sy), (hw + 4, sy + 4), (hw - 2, sy + 5)], HC)
        h.rect(1, 12, hw - 2, 12, HC)
        h.poly([(1, 24), (4, 29), (7, 24), (10, 29), (13, 24), (16, 29), (hw - 1, 24)], HC)
        h.rect(4, 4, 2, 15, HL)
    elif view == 'down':
        _cap_down(h, hw, locks=0)
        for sx in range(-2, hw + 2, 4):
            h.poly([(sx, 5), (sx + 3, -4), (sx + 5, 5)], HC)
        for sy in (6, 11, 16):
            h.poly([(1, sy), (-4, sy + 4), (2, sy + 6)], HC)
            h.poly([(hw - 1, sy), (hw + 4, sy + 4), (hw - 2, sy + 6)], HC)
        h.rect(-1, 6, 3, 16, HC)
        h.rect(hw - 2, 6, 3, 16, HC)
        h.rect(1, 1, 2, 4, HL)
    else:
        _cap_left(h, hw, 18)
        for sx in range(0, hw + 2, 4):
            h.poly([(sx, 5), (sx + 3, -4), (sx + 5, 5)], HC)
        for sy in (5, 10, 15, 20):
            h.poly([(hw - 1, sy), (hw + 5, sy + 3), (hw - 1, sy + 6)], HC)
        h.rect(5, 1, 4, 2, HL)


def hair_braid(h, view):
    hw = W(view)
    if view == 'up':
        _cap_up(h, hw, 17)
        for i in range(5):
            h.ell(hw // 2 - 3 + (i % 2), 12 + i * 3, 6, 4, HC if i % 2 == 0 else HD)
        h.rect(hw // 2 - 2, 27, 4, 2, 'extra')
    elif view == 'down':
        _cap_down(h, hw, locks=8)
        for i in range(4):
            h.ell(hw - 4 + (i % 2), 13 + i * 3, 5, 4, HC if i % 2 == 0 else HD)
        h.rect(hw - 3, 25, 4, 2, 'extra')
    else:
        _cap_left(h, hw)
        for i in range(4):
            h.ell(hw - 4 + i, 13 + i * 3, 5, 4, HC if i % 2 == 0 else HD)
        h.rect(hw, 25, 4, 2, 'extra')


HAIR = {
    'spiky': ('Spiky', hair_spiky), 'short': ('Short', hair_short), 'messy': ('Messy', hair_messy),
    'swoop': ('Swept', hair_swoop), 'buzz': ('Buzz cut', hair_buzz), 'long': ('Long', hair_long),
    'ponytail': ('Ponytail', hair_ponytail), 'twintails': ('Twin tails', hair_twintails),
    'bun': ('Top bun', hair_bun), 'braid': ('Braid', hair_braid), 'mohawk': ('Mohawk', hair_mohawk),
    'afro': ('Big curls', hair_afro), 'wild': ('Wild mane', hair_wild), 'bald': ('Bald', hair_bald),
}


# ------------------------------------------------------------------ headwear

HAT = 'hat'
HATD = ('hat', 0.78)
HATL = ('hat', 1.2)


def hat_cap(h, view, back=False):
    hw = W(view)
    if view == 'down':
        h.ell(1, -2, hw - 2, 11, HAT)
        h.rect(1, 5, hw - 2, 2, HATD)
        if not back:
            h.rect(3, 7, hw - 6, 2, ('hat', 0.7))
        h.rect(hw // 2 - 1, -1, 2, 1, HATL)
    elif view == 'up':
        h.ell(1, -2, hw - 2, 11, HAT)
        h.rect(1, 5, hw - 2, 2, HATD)
        if back:
            h.rect(3, 7, hw - 6, 2, ('hat', 0.7))
        else:
            h.rect(hw // 2 - 3, 6, 6, 2, ('trim', 1.0))
    else:
        h.ell(2, -2, hw - 2, 11, HAT)
        h.rect(2, 5, hw - 2, 2, HATD)
        if back:
            h.rect(hw - 2, 6, 7, 2, ('hat', 0.75))
        else:
            h.rect(-3, 6, 8, 2, ('hat', 0.75))


def hat_backcap(h, view):
    hat_cap(h, view, back=True)


def hat_beanie(h, view):
    hw = W(view)
    x0 = 2 if view == 'left' else 1
    h.ell(x0, -3, hw - 2, 12, HAT)
    h.rect(x0, 5, hw - 2, 3, ('trim', 1.0))
    h.rect(x0, 5, hw - 2, 1, ('trim', 1.15))
    h.ell(x0 + hw // 2 - 3, -5, 4, 4, ('trim', 1.0))
    for sx in range(x0 + 2, x0 + hw - 3, 3):
        h.rect(sx, 0, 1, 4, HATD)


def hat_bucket(h, view):
    hw = W(view)
    x0 = 2 if view == 'left' else 1
    h.ell(x0, -2, hw - 2, 11, HAT)
    h.rect(x0 - 2, 6, hw + 2, 2, ('hat', 0.85))
    h.rect(x0, 4, hw - 2, 1, ('trim', 1.0))


def hat_headband(h, view):
    hw = W(view)
    x0 = 2 if view == 'left' else 1
    h.rect(x0, 7, hw - 2, 2, HAT)
    if view == 'up':
        h.poly([(hw // 2 - 1, 8), (hw // 2 - 4, 15), (hw // 2 - 1, 14)], HAT)
        h.poly([(hw // 2 + 1, 8), (hw // 2 + 4, 15), (hw // 2 + 1, 14)], HATD)
    elif view == 'left':
        h.poly([(hw - 1, 7), (hw + 5, 11), (hw + 3, 13), (hw - 1, 9)], HAT)
        h.poly([(hw - 1, 8), (hw + 3, 15), (hw + 1, 16)], HATD)


def hat_ninja(h, view):
    hw = W(view)
    x0 = 2 if view == 'left' else 1
    h.rect(x0, 6, hw - 2, 3, HAT)
    if view == 'down':
        h.rect(hw // 2 - 4, 6, 8, 3, '#b8c0d0')
        h.rect(hw // 2 - 4, 6, 8, 1, '#e8f0f8')
        h.rect(hw // 2 - 1, 7, 2, 1, '#5a6070')
    elif view == 'left':
        h.rect(x0, 6, 5, 3, '#b8c0d0')
        h.rect(x0, 6, 5, 1, '#e8f0f8')
        h.poly([(hw - 1, 6), (hw + 6, 12), (hw + 4, 14), (hw - 1, 9)], HAT)
    else:
        h.poly([(hw // 2 - 1, 7), (hw // 2 - 4, 16), (hw // 2 - 1, 15)], HAT)
        h.poly([(hw // 2 + 1, 7), (hw // 2 + 4, 16), (hw // 2 + 1, 15)], HATD)


def hat_bandana(h, view):
    hw = W(view)
    x0 = 2 if view == 'left' else 1
    h.ell(x0, -1, hw - 2, 10, HAT)
    h.rect(x0, 5, hw - 2, 3, HAT)
    for dx, dy in ((4, 1), (9, 3), (13, 0), (6, 5), (11, 6)):
        if dx < hw - 2:
            h.dot(x0 + dx, dy, ('trim', 1.0))
    if view == 'up':
        h.poly([(hw // 2, 7), (hw // 2 - 4, 13), (hw // 2 + 3, 12)], HAT)
    elif view == 'left':
        h.poly([(hw - 1, 5), (hw + 4, 9), (hw + 1, 12), (hw - 1, 8)], HAT)


def hat_crown(h, view):
    hw = W(view)
    x0 = 3 if view == 'left' else 2
    w = hw - 4
    h.rect(x0, 2, w, 4, HAT)
    for i in range(4):
        sx = x0 + i * (w - 2) // 3
        h.poly([(sx, 2), (sx + 1, -3), (sx + 2, 2)], HAT)
    h.rect(x0, 2, w, 1, HATL)
    if view == 'down':
        h.rect(x0 + w // 2 - 1, 3, 2, 2, ('trim', 1.0))
        h.dot(x0 + 2, 4, ('trim', 1.0))
        h.dot(x0 + w - 3, 4, ('trim', 1.0))


def hat_wizard(h, view):
    hw = W(view)
    x0 = 2 if view == 'left' else 1
    h.rect(x0 - 3, 6, hw + 4, 2, HAT)
    tip = (x0 + hw + 3, -10) if view != 'up' else (x0 + hw // 2 + 4, -10)
    h.poly([(x0 + 1, 6), (x0 + hw // 2, -6), tip, (x0 + hw - 2, 6)], HAT)
    h.rect(x0 + 1, 3, hw - 4, 2, ('trim', 1.0))
    if view == 'down':
        h.dot(x0 + hw // 2 - 1, -3, ('trim', 1.2))
        h.dot(x0 + 4, 0, ('trim', 1.2))


def hat_hood(h, view):
    hw = W(view)
    if view == 'down':
        h.ell(-2, -2, hw + 4, 22, HAT)
        h.ell(2, 5, hw - 4, 18, None)
        h.rect(-1, 10, 3, 12, HATD)
        h.rect(hw - 2, 10, 3, 12, HATD)
    elif view == 'up':
        h.ell(-2, -2, hw + 4, 23, HAT)
        h.rect(hw // 2 - 1, 1, 2, 18, HATD)
    else:
        h.ell(-1, -2, hw + 4, 22, HAT)
        h.ell(-2, 6, 9, 16, None)
        h.rect(hw - 1, 8, 3, 12, HATD)


HATS = {
    'none': ('None', None), 'cap': ('Cap', hat_cap), 'backcap': ('Cap, backwards', hat_backcap),
    'beanie': ('Beanie', hat_beanie), 'bucket': ('Bucket hat', hat_bucket), 'headband': ('Headband', hat_headband),
    'ninja': ('Ninja band', hat_ninja), 'bandana': ('Bandana', hat_bandana), 'hood': ('Hood up', hat_hood),
    'crown': ('Crown', hat_crown), 'wizard': ('Wizard hat', hat_wizard),
}
