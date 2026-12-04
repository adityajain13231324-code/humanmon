"""Original HUMANMON interface, walking and combat sounds. Run with Python 3 and NumPy."""
from pathlib import Path
import wave
import numpy as np

RATE = 22050
OUT = Path(__file__).resolve().parents[1] / "assets" / "sfx"
TAU = 2 * np.pi


class Cue:
    def __init__(self, seconds):
        self.samples = np.zeros(round(seconds * RATE))
        self.rng = np.random.default_rng(137)

    def note(self, at, duration, start, end, level=1, *, noise=0, wobble=0, decay=3, overtone=.15):
        offset = round(at * RATE)
        n = min(round(duration * RATE), len(self.samples) - offset)
        t = np.arange(n) / RATE
        progress = np.linspace(0, 1, n)
        pitch = start * (end/start)**progress * (1 + wobble*np.sin(TAU*12*t))
        phase = TAU * np.cumsum(pitch) / RATE
        tone = np.sin(phase) + overtone * np.sin(3*phase)
        if noise:
            # Filter white noise around a band selected by the starting pitch.
            bins = np.fft.rfftfreq(n, 1/RATE)
            weight = np.exp(-((bins-start)/max(100, start*.8))**2)
            grain = np.fft.irfft(np.fft.rfft(self.rng.normal(size=n))*weight, n)
            tone = (1-noise)*tone + noise*grain/max(.01,grain.std())
        envelope = np.minimum(1,t/.003)*np.minimum(1,(1-progress)*duration/.012)
        self.samples[offset:offset+n] += level*tone*envelope*np.exp(-decay*progress)

    def write(self, name, peak):
        signal = self.samples
        pcm = np.rint(signal*(32767*peak/np.max(np.abs(signal)))).astype("<i2")
        with wave.open(str(OUT/(name+".wav")), "wb") as wav:
            wav.setparams((1,2,RATE,0,"NONE","not compressed"))
            wav.writeframes(pcm.tobytes())


def render(name, seconds, events, peak=.32):
    cue = Cue(seconds)
    for event in events:
        at, length, start, end, level, *options = event
        cue.note(at,length,start,end,level,**(options[0] if options else {}))
    cue.write(name, peak)


def generate_grass_steps():
    """Two dry turf steps made entirely from band-limited noise, not a pitched blip."""
    OUT.mkdir(parents=True, exist_ok=True)
    n = round(.092 * RATE)
    t = np.arange(n) / RATE
    hz = np.fft.rfftfreq(n, 1 / RATE)
    for variant, seed in enumerate((581, 904), 1):
        rng = np.random.default_rng(seed)

        def air(center, width):
            spectrum = np.fft.rfft(rng.normal(size=n))
            band = np.exp(-.5 * ((hz - center) / width) ** 2)
            noise = np.fft.irfft(spectrum * band, n)
            return noise / max(.01, noise.std())

        # Shoe compresses the turf, followed by a few dry blades scraping across it.
        foot = np.minimum(t / .006, 1) * np.exp(-t / .017)
        brush_at = .013 if variant == 1 else .018
        brush_t = np.maximum(t - brush_at, 0)
        brush = np.minimum(brush_t / .010, 1) * np.exp(-brush_t / .023)
        grains = np.zeros(n)
        for center in (.011, .019, .027, .037, .049, .062):
            center += rng.uniform(-.004, .004)
            width = rng.uniform(.0012, .0028)
            grains += rng.uniform(.18, .48) * np.exp(-.5 * ((t - center) / width) ** 2)
        turf = (.38 * air(460, 280) + .16 * air(175, 80)) * foot
        turf += (.32 * air(1350, 740) + .15 * air(2650, 1050)) * brush
        turf += .44 * air(2900 if variant == 1 else 2260, 1250) * grains
        turf *= np.clip((.090 - t) / .015, 0, 1)
        cue = Cue(.092)
        cue.samples = turf
        cue.write(f"step_grass_{variant}", .22)



def generate():
    OUT.mkdir(parents=True, exist_ok=True)
    generate_grass_steps()
    render("text_next",.064,[(0,.064,880,730,1)],.18)
    render("error",.18,[(0,.18,157,119,1,dict(wobble=.07,overtone=.45))],.27)
    render("save",.68,[(0,.17,660,660,1),(.15,.35,880,880,.85),(.29,.39,1760,1760,.25)])
    for name,a,b in [("toggle_on",520,880),("toggle_off",780,460)]:
        render(name,.085,[(0,.027,1200,600,.25),(.014,.071,a,b,1)],.24)
    render("slider_tick",.032,[(0,.032,710,570,1)],.15)
    for material, pitch, grit, resonance in [
        ("path",1460,.5,640),
        ("wood",440,.27,235),("sand",1180,.99,650)
    ]:
        for variant, scale in [(1,1),(2,.84)]:
            render(f"step_{material}_{variant}",.078,[
                (0,.056,pitch*scale,pitch*.6,.85,dict(noise=grit)),
                (.014 if variant==1 else .021,.055,resonance*scale,resonance*.75,.48,
                 dict(noise=grit*.85))],.19)
    render("door_close",.26,[(0,.15,175,80,1,dict(noise=.42)),(.09,.12,840,370,.4,dict(noise=.6))])
    render("item_get",.76,[(i*.115,.76-i*.115,f,f,1) for i,f in enumerate([440,554,740,880])])
    render("talk",.13,[(0,.13,445,890,1)],.25)
    render("lights_on",.52,[(0,.025,2250,700,1,dict(noise=.8)),(.014,.506,120,120,.38,dict(overtone=.55))],.23)
    render("clock_chime",2.2,[(a,d,f,f,l) for a,d,base in [(0,1.45,523),(.72,1.48,392)]
                              for f,l in [(base,1),(base*2.72,.24),(base*4.13,.1)]],.29)
    render("splash",.26,[(0,.14,1650,620,1,dict(noise=.87)),(.045,.17,420,760,.45),(.13,.13,680,970,.28)])
    # Element accents sit below the ordinary impact sound.
    elements = {
        "power":[(0,.21,142,48,1),(.003,.085,820,340,.75,dict(noise=.9))],
        "mind":[(0,.025,1750,630,.75),(.016,.19,950,1980,1)],
        "soul":[(0,.29,392,587,1),(.045,.25,784,1174,.52)],
        "time":[(0,.024,1730,780,1),(.051,.025,1940,970,.7),(.085,.16,2130,350,.95)],
        "space":[(0,.28,1150,290,1,dict(wobble=.27))],
        "reality":[(a,.039,f,f*.55,1,dict(overtone=.8,noise=.28)) for a,f in [(0,470),(.05,940),(.092,260),(.164,700)]],
        "neutral":[(0,.15,410,162,1,dict(noise=.56))],
    }
    for name,events in elements.items():
        render("hit_"+name,max(a+d for a,d,*_ in events),events,.23)
    render("laser",.61,[(0,.19,370,1150,.58,dict(decay=.1)),(.18,.43,1700,320,1,dict(overtone=.4))])
    render("lightning",.48,[(a,d,f,70,l,dict(noise=n)) for a,d,f,l,n in
           [(0,.085,3300,1,.97),(.05,.12,1230,.7,.92),(.085,.395,170,.75,.6)]])
    render("web_shot",.35,[(0,.07,430,1600,1),(.045,.30,1280,240,.8,dict(wobble=.13))])
    render("shield_throw",.72,[(i*.087,.11,f,f*.74,l,dict(noise=.37)) for i,(f,l) in
           enumerate([(510,1),(420,.8),(330,.6),(250,.39),(290,.48),(365,.6),(460,.8),(570,1)])])
    render("batarang",.41,[(i*.071,.115,1450-i*130,670-i*55,1-i*.12,dict(noise=.88)) for i in range(5)])
    render("katana_slash",.43,[(0,.105,2550,920,.7,dict(noise=.95)),(.035,.395,1810,1620,1),(.038,.27,2820,2530,.4)])
    render("pistol_volley",.46,[(i*.15,.16,620+i*65,180,1,dict(overtone=.45)) for i in range(3)])
    render("speed_blur",.38,[(0,.22,640,1750,.55,dict(noise=.42,decay=0)),(.19,.19,1700,260,1,dict(noise=.47))])
    render("low_hp",.5,[(.04,.135,493,493,1),(.214,.115,415,415,.68)],.19)
    render("xp_tick",.028,[(0,.028,1300,1650,1)],.15)
    render("run_away",.4,[(a,.07,f,f*.57,l,dict(noise=.62)) for a,f,l in
           [(0,570,1),(.112,500,.72),(.204,455,.48),(.282,410,.32),(.335,375,.21)]])
    render("blot_appear",.6,[(a,d,f,f*2.5,l,dict(wobble=.12)) for a,d,f,l in
           [(0,.19,77,.7),(.13,.12,125,.5),(.23,.17,91,.7),(.37,.23,165,1)]])


if __name__ == "__main__":
    import argparse

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--grass-only", action="store_true", help="regenerate only the two turf footsteps")
    if parser.parse_args().grass_only:
        generate_grass_steps()
    else:
        generate()
