"""Clean white/light fringe pixels off hero sprite edges (Dec 20 2026).
Removes leftover light background pixels around Gemini sprites and gives the body a dark
self-coloured outline. Effects (beams, webs, glow, hit flash, particles) are left alone.
Usage: python tools/clean_sprite_edges.py   (works in place on assets/battle)"""
import numpy as np
from PIL import Image

def lum(c): return (c[...,0]*299+c[...,1]*587+c[...,2]*114)/1000.0
def sat(c): return c[...,:3].max(-1)-c[...,:3].min(-1)

def shifts(m, fill):
    p=np.pad(m,1,constant_values=fill)
    H,W=m.shape
    return [p[1+dy:1+dy+H,1+dx:1+dx+W] for dy in (-1,0,1) for dx in (-1,0,1) if dy or dx]

def detect(a, passes=2, min_lum=170, max_sat=70, gap=55, specks=True):
    """a: HxWx4 int. returns mask of light fringe pixels."""
    a=a.astype(np.int32)
    op=a[...,3]>=128
    L=lum(a); S=sat(a)
    fr=np.zeros(op.shape,bool)
    for _ in range(passes):
        cur=op&~fr
        tn=np.zeros(op.shape,bool)
        for s in shifts(cur,False): tn|=~s
        edge=cur&tn
        # interior-ish neighbours: opaque, not fringe; take min / mean lum of 8-neighbours that are body
        Lp=np.pad(np.where(cur,L,np.nan),2,constant_values=np.nan)
        H,W=op.shape
        neigh=[Lp[2+dy:2+dy+H,2+dx:2+dx+W] for dy in range(-2,3) for dx in range(-2,3) if dy or dx]
        st=np.stack(neigh)
        with np.errstate(all='ignore'):
            med=np.nanmedian(st,0)
            mn=np.nanmin(st,0)
        cnt=np.sum(~np.isnan(st),0)
        cand=edge&(L>=min_lum)&(S<=max_sat)&((L-np.nan_to_num(med,nan=0))>=gap)&(np.nan_to_num(mn,nan=255)<110)
        # isolated light specks with almost no body around
        bodyish=(cur&(L<min_lum)).astype(np.int32)
        nb_body=sum(sh.astype(np.int32) for sh in shifts(bodyish.astype(bool),False))
        speck=edge&(L>=min_lum)&(S<=max_sat)&(cnt<=3)&(nb_body>=1)&specks
        new=(cand|speck)&~fr
        if not new.any(): break
        fr|=new
    return fr

def outline(a, keep, dark=0.38, only_light=70):
    """darken the outer ring of `keep` (opaque body) pixels: self-coloured dark outline."""
    a=a.copy()
    tn=np.zeros(keep.shape,bool)
    for i,s in enumerate(shifts(keep,False)):
        if i in (1,3,4,6): tn|=~s   # 4-neighbours
    ring=keep&tn
    L=lum(a)
    todo=ring&(L>only_light)
    rgb=a[...,:3].astype(np.float32)
    a[...,:3]=np.where(todo[...,None],(rgb*dark).round().astype(np.int32),a[...,:3])
    return a,todo

def fix(img, do_outline=True, **kw):
    a=np.array(img.convert('RGBA')).astype(np.int32)
    fr=detect(a,**kw)
    a[...,3]=np.where(fr,0,a[...,3])
    keep=a[...,3]>=128
    n_out=0
    if do_outline:
        a,todo=outline(a,keep); n_out=int(todo.sum())
    return Image.fromarray(a.clip(0,255).astype(np.uint8),'RGBA'), int(fr.sum()), n_out

def preview(img, s=3, bg=(40,40,60)):
    b=Image.new('RGBA',img.size,bg+(255,)); b.alpha_composite(img.convert('RGBA'))
    return b.resize((img.width*s,img.height*s),Image.NEAREST)

def highlight(img, mask, s=3):
    a=np.array(preview(img,1))
    a[mask]=[255,0,0,255]
    im=Image.fromarray(a)
    return im.resize((img.width*s,img.height*s),Image.NEAREST)

def box_count(m, r):
    """count of True in (2r+1)^2 window"""
    m=m.astype(np.int32)
    c=np.pad(m,r).cumsum(0).cumsum(1)
    c=np.pad(c,((1,0),(1,0)))
    H,W=m.shape; k=2*r+1
    return c[k:k+H,k:k+W]-c[0:H,k:k+W]-c[k:k+H,0:W]+c[0:H,0:W]

def dilate(m, r):
    return box_count(m,r)>0

def effect_mask(a, thin=True):
    L=lum(a); S=sat(a); al=a[...,3]
    op=al>=128
    semi=(al>0)&(al<250)
    bright=op&(L>=190)
    body=op&~bright&~((S>=100)&(L>=150))
    m=dilate(semi,2)
    if thin: m|=bright&(box_count(body,2)<=4)          # thin lines, sparkles, rings, balls
    m|=box_count(bright,2)>=10                 # big bright blobs
    m|=op&(S>=100)&(L>=150)                    # saturated glow (fire, ki, lightning)
    m|=op&(S>=55)&(L>=140)&((a[...,2]-a[...,0])>=50)   # icy / cyan / blue glow
    if thin: m|=op&(box_count(op,2)<=8)                 # dots and 1px lines are effects, not bodies
    return dilate(m,1)

def fix_effects(img, body=False):
    a=np.array(img.convert('RGBA')).astype(np.int32)
    eff=effect_mask(a, thin=not body)
    fr=detect(a,specks=body)&~eff
    a[...,3]=np.where(fr,0,a[...,3])
    keep=(a[...,3]>=128)
    b,todo=outline(a,keep)
    todo&=~eff
    todo&=box_count(keep,3)>=24              # leave tiny particles alone
    a[...,:3]=np.where(todo[...,None],b[...,:3],a[...,:3])
    return Image.fromarray(a.clip(0,255).astype(np.uint8),'RGBA'), int(fr.sum()), int(todo.sum())

def lightring(a):
    op=a[...,3]>=128; L=lum(a); S=sat(a)
    tn=np.zeros(op.shape,bool)
    for i,s in enumerate(shifts(op,False)):
        if i in (1,3,4,6): tn|=~s
    ring=op&tn
    # inner neighbour lum: mean of 4-neighbours that are opaque non-ring
    inner=op&~ring
    Lp=np.pad(np.where(inner,L,np.nan),1,constant_values=np.nan)
    H,W=op.shape
    st=np.stack([Lp[1+dy:1+dy+H,1+dx:1+dx+W] for dy in (-1,0,1) for dx in (-1,0,1) if dy or dx])
    m=np.nanmean(st,0)
    lr=ring&(L>=140)&(S<=90)&((L-np.nan_to_num(m,nan=0))>=35)
    return int(ring.sum()), int(lr.sum())

import sys,glob,os,json,warnings; warnings.filterwarnings('ignore')
root=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))+'/'
SKIP={'creator_unmasked','ink_warden','rift_warden','clock_warden','bulk_blot','scrawl_blot','smudge_blot','valgrim_poses','training_dummy'}
jobs=[]
for p in sorted(glob.glob(root+'assets/battle/sheets/**/*.png',recursive=True)):
    if os.path.basename(p)[:-4] in SKIP: continue
    jobs.append((p,True))
for p in sorted(glob.glob(root+'assets/battle/shinobi/*/actor.png')): jobs.append((p,True))
for p in sorted(glob.glob(root+'assets/battle/move_strips/*.png')): jobs.append((p,False))
log=[]
for p,body in jobs:
    im=Image.open(p).convert('RGBA'); a0=np.array(im).astype(np.int32)
    r0,l0=lightring(a0)
    if body and l0/max(r0,1)<0.005: continue   # already clean, leave as is
    out,f,o=fix_effects(im,body=body)
    a=np.array(out).astype(np.int32)
    a[a[...,3]==0]=0
    changed=int((a!=a0).any(-1).sum())
    if changed==0: continue
    r1,l1=lightring(a)
    Image.fromarray(a.astype(np.uint8),'RGBA').save(p,optimize=True)
    log.append(dict(file=p[len(root):],removed=f,darkened=o,light_edge_before=l0,light_edge_after=l1))
    print('%-75s removed %5d darkened %5d light edge %5d -> %5d'%(p[len(root):],f,o,l0,l1))
print(len(log),'files changed')
