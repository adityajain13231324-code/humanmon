"""Game-feel sounds drawn from oscillators and noise (original, no outside material):

  catch_sting   the short victory jingle when a hero is caught in a Stone (a rising four-note arpeggio and a chime)
  heavy_hit     a deep thump under super-effective, critical and ultimate hits

    python tools/make_sfx_feel.py      # writes assets/sfx/catch_sting.wav and heavy_hit.wav if they're missing
"""
from make_sfx3 import Clip


def render():
    c = Clip(1.15)
    for i, (at, hz) in enumerate([(0.0, 784), (0.09, 988), (0.18, 1175), (0.27, 1568)]):
        c.tone(at, 0.16 if i < 3 else 0.7, hz, hz * 1.002, 0.55, ring=0.35, decay=2.5 if i < 3 else 1.6)
        c.tone(at, 0.12, hz / 2, hz / 2, 0.25, decay=4)
    c.tone(0.27, 0.8, 2349, 2360, 0.22, ring=0.6, decay=2.2, vibrato=0.004)
    c.tone(0.36, 0.7, 3136, 3150, 0.12, ring=0.5, decay=2.6)
    c.write('catch_sting', 0.34)
    c = Clip(0.3)
    c.tone(0, 0.28, 140, 42, 1.0, noise=0.25, decay=3.2)
    c.tone(0, 0.05, 900, 200, 0.5, noise=0.8, decay=6)
    c.write('heavy_hit', 0.42)


if __name__ == '__main__':
    render()
    print('done')
