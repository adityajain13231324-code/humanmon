"""Place sounds: ElevenLabs Sound Effects takes (mp3, <name>__<take>.mp3 in a folder outside the repo) ->
assets/ambience/places/<name>.ogg. Picks the take in AMB_PICK, crossfades the last 80 ms into the start so the
loop has no click, and levels every loop to -28 LUFS (the game sets each place's loudness in
data/audio/place_ambience.json). Needs ffmpeg and numpy.
Usage: python tools/import_place_ambience.py <folder with the takes> [assets/ambience/places]
"""
import subprocess, numpy as np, os, json, sys
SR=44100
def load(fn):
    raw=subprocess.run(['ffmpeg','-v','error','-i',fn,'-f','f32le','-ac','1','-ar',str(SR),'-'],capture_output=True).stdout
    return np.frombuffer(raw,np.float32).copy()
def save_ogg(x, out, q=5):
    raw=np.clip(x,-1,1).astype(np.float32).tobytes()
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(SR),'-ac','1','-i','-','-c:a','libvorbis','-q:a',str(q),out],input=raw,check=True)
def lufs(fn):
    r=subprocess.run(['ffmpeg','-nostats','-i',fn,'-af','ebur128=framelog=quiet','-f','null','-'],capture_output=True,text=True).stderr
    for l in r.splitlines():
        if l.strip().startswith('I:'): return float(l.split()[1])
def gain_to(x, target):
    tmp='/tmp/_l.wav'
    subprocess.run(['ffmpeg','-v','error','-y','-f','f32le','-ar',str(SR),'-ac','1','-i','-',tmp],input=x.astype(np.float32).tobytes(),check=True)
    l=lufs(tmp); g=10**((target-l)/20); y=x*g
    pk=np.max(np.abs(y))
    if pk>0.89: y*=0.89/pk
    return y, l
AMB_PICK={"bamboo_grove":0,"clockshop_ticks":0,"clockspire_awake":0,"clockspire_frozen":1,"hopewell_town_day":1,"kogane_village_day":1,"library_hush":0,"north_rail_river":1,"pagoda_hall":0,"ropeway_wind":1}
src=sys.argv[1]; dst_a=sys.argv[2] if len(sys.argv)>2 else 'assets/ambience/places'
os.makedirs(dst_a,exist_ok=True)
report={}
for n,i in AMB_PICK.items():
    x=load(f'{src}/{n}__{i}.mp3')
    lead=int(np.argmax(np.abs(x)>1e-4))
    L=int(0.08*SR)
    t=np.linspace(0,1,L)
    y=x[:len(x)-L].copy()
    y[:L]=x[:L]*np.sqrt(t)+x[len(x)-L:]*np.sqrt(1-t)
    y,l0=gain_to(y,-28.0)
    save_ogg(y,f'{dst_a}/{n}.ogg')
    report[n]={'take':i,'lead_samples':lead,'src_lufs':round(l0,1),'dur':round(len(y)/SR,2)}
for k,v in report.items(): print(k,v)
