"""Create missing Round 3 UI sounds and Route 1 dialogue cues from oscillators and noise."""
from pathlib import Path
import wave

import numpy as np

RATE = 22050
OUT = Path(__file__).resolve().parents[1] / "assets" / "sfx"


class Clip:
    def __init__(self, seconds):
        self.audio = np.zeros(round(seconds * RATE))
        self.rng = np.random.default_rng(36)

    def tone(self, at, duration, start, end, gain, *, ring=0, decay=2, noise=0, vibrato=0):
        i = round(at * RATE)
        n = min(round(duration * RATE), len(self.audio)-i)
        u = np.linspace(0, 1, n)
        time = u * duration
        hz = start * (end/start)**u * (1 + vibrato*np.sin(2*np.pi*6*time))
        phase = 2*np.pi*np.cumsum(hz)/RATE
        sound = np.sin(phase) + ring*np.sin(phase*2.73)*np.exp(-4*u)
        if noise:
            grit = np.convolve(self.rng.uniform(-1,1,n), np.ones(5)/5, 'same')
            sound = (1-noise)*sound + noise*grit*2
        envelope = np.minimum(1,time/.003) * np.minimum(1,(1-u)*duration/.012)
        self.audio[i:i+n] += sound*gain*envelope*np.exp(-decay*u)

    def write(self, filename, peak):
        path = OUT / (filename + ".wav")
        if path.exists():
            return
        path.parent.mkdir(parents=True, exist_ok=True)
        pcm = np.rint(self.audio * (32767*peak/np.max(abs(self.audio)))).astype('<i2')
        with path.open('xb') as output, wave.open(output, 'wb') as wav:
            wav.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
            wav.writeframes(pcm.tobytes())


def render():
    c = Clip(.22)
    c.tone(0,.032,1340,420,.8,noise=.5)
    c.tone(.012,.208,1980,1968,.6,ring=.48)
    c.write('stone_socket',.32)
    c = Clip(.36)
    for at, pitch in [(0,870),(.15,1340)]:
        c.tone(at,.03,pitch,380,.6,noise=.45)
        c.tone(at+.012,.195,pitch,pitch*1.01,.8,ring=.45)
    c.write('stone_swap',.29)
    c = Clip(.43)
    c.tone(0,.27,650,1820,.46,noise=.23,ring=.7)
    c.tone(.025,.405,164,196,1,ring=.17)
    c.write('gauntlet_open',.3)
    c = Clip(.11)
    c.tone(0,.09,450,180,.7,noise=.98)
    c.tone(.073,.037,770,520,.55)
    c.write('pocket_switch',.24)
    c = Clip(.85)
    c.tone(0,.62,810,1830,.35,decay=.85)
    for i,hz in enumerate([1175,1480,1760,2349]):
        c.tone(.1+i*.145,.31,hz,hz*1.005,.4,ring=.32)
    c.write('title_star',.2)
    c = Clip(.69)
    for i,hz in enumerate([392,494,587,784]):
        c.tone(i*.023,.58,hz,hz,.43,ring=.15)
    c.tone(.21,.48,1568,1573,.19,ring=.55)
    c.write('title_start',.38)
    c = Clip(.19)
    c.tone(0,.083,554,554,.8)
    c.tone(.081,.109,659,659,.8)
    c.write('confirm_box',.23)
    c = Clip(.49)
    c.tone(0,.37,270,1180,.8,decay=.4)
    c.tone(.32,.17,1175,1182,.8,ring=.28)
    c.write('xp_full',.3)
    c = Clip(.25)
    for i in range(4):
        c.tone(i*.0625,.027,570,440,1 if i%2==0 else .69,noise=.18)
    c.write('hp_drain',.14)
    c = Clip(.2)
    c.tone(0,.07,2480,980,.8,noise=.87)
    c.tone(.017,.18,1670,650,.55,ring=.64)
    c.write('crit_flash',.34)
    voices = {
        'hiker': [(0,.12,175,212),(.12,.16,206,251)],
        'bug_kid': [(0,.068,580,770),(.075,.065,698,825),(.154,.126,730,935)],
        'twins': [(0,.112,540,660),(.055,.11,690,785),(.142,.095,615,682),(.178,.102,775,815)],
        'old_lady': [(0,.127,360,380),(.125,.155,405,362)],
        'spider_man': [(0,.09,354,445),(.097,.061,510,487),(.171,.109,440,554)],
    }
    for name, notes in voices.items():
        c = Clip(.28)
        for at,duration,start,end in notes:
            c.tone(at,duration,start,end,1,ring=.1,decay=1.2,
                   vibrato=.028 if name=='old_lady' else .004)
        c.write('dialogue/'+name,.23)


if __name__ == '__main__':
    render()
