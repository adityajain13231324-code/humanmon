"""No see-through pixels in any map's ground picture (2027-01-02).

A see-through strip in a ground picture shows whatever is behind the map in the game (it showed as thin green bands
under props, walls and bridges). tools/fill_ground_holes.py mends them; this check fails if a map maker makes new ones.

    python3 tests/ground_holes_test.py
"""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'tools'))
import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402

import fill_ground_holes as fgh  # noqa: E402

fails = 0
checks = 0
for mid, path in fgh.ground_pictures():
    if not os.path.exists(path):
        continue
    checks += 1
    n = int((np.array(Image.open(path).convert('RGBA'))[..., 3] < 255).sum())
    if n:
        fails += 1
        print('FAIL %s: %d see-through pixels in the ground picture (run tools/fill_ground_holes.py)' % (mid, n))
print('GROUND HOLES: %d checks, %d failures' % (checks, fails))
sys.exit(1 if fails else 0)
