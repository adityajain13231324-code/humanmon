(() => {
  'use strict';
  const params = new URLSearchParams(location.search);
  const coarse = matchMedia('(pointer: coarse)').matches;
  if (params.get('touch') === '0' || (!coarse && params.get('touch') !== '1')) return;
  const canvas = document.getElementById('canvas');
  const html = document.documentElement;
  canvas.width = 640; canvas.height = 360;
  const dock = document.createElement('div');
  dock.id = 'hm-touch';
  dock.innerHTML = '<div class="hm-brand">HUMANMON · Rotate for a larger view</div>';
  const keys = {up:['ArrowUp','ArrowUp',38],down:['ArrowDown','ArrowDown',40],left:['ArrowLeft','ArrowLeft',37],right:['ArrowRight','ArrowRight',39],confirm:['Enter','Enter',13],back:['x','KeyX',88],menu:['Escape','Escape',27],run:['Shift','ShiftLeft',16]};
  const pointers = new Map();
  const held = new Map();
  function emit(id, pressed) {
    const [key, code, vk] = keys[id];
    canvas.dispatchEvent(new KeyboardEvent(pressed ? 'keydown' : 'keyup', {
      key, code, keyCode:vk, which:vk, bubbles:true, cancelable:true, shiftKey:held.has('run'), location:id==='run'?1:0
    }));
  }
  function release(pointerId) {
    const btn=pointers.get(pointerId);
    if (!btn) return;
    pointers.delete(pointerId);
    const id=btn.dataset.control;
    const count=held.get(id)-1;
    if (count) held.set(id,count);
    else {held.delete(id);btn.removeAttribute('data-held');emit(id,false);}
  }
  function releaseAll() { for (const id of Array.from(pointers.keys())) release(id); }
  function addPad(side, controls) {
    const group=document.createElement('div');
    group.className='hm-pad hm-pad-'+side;
    group.setAttribute('role','group');
    group.setAttribute('aria-label',side==='left'?'Directional pad':'Game actions');
    for(const [id,label,accessible] of controls) {
      const btn=document.createElement('button');
      btn.type='button';
      btn.className='hm-'+id;
      btn.dataset.control=id;
      btn.textContent=label;
      btn.setAttribute('aria-label',accessible);
      btn.addEventListener('pointerdown',event=>{
        if(event.button!==0 || pointers.has(event.pointerId))return;
        event.preventDefault();
        canvas.focus({preventScroll:true});
        btn.setPointerCapture(event.pointerId);
        pointers.set(event.pointerId,btn);
        const n=held.get(id)||0;
        held.set(id,n+1);
        btn.setAttribute('data-held','');
        if(!n)emit(id,true);
      });
      for(const name of ['pointerup','pointercancel','lostpointercapture'])btn.addEventListener(name,e=>release(e.pointerId));
      btn.addEventListener('click',event=>{
        if(event.detail!==0 || held.has(id))return;
        canvas.focus({preventScroll:true});emit(id,true);setTimeout(()=>emit(id,false),55);
      });
      group.append(btn);
    }
    dock.append(group);
  }
  addPad('left',[['up','▲','Move up'],['left','◀','Move left'],['right','▶','Move right'],['down','▼','Move down']]);
  addPad('right',[['run','Run','Run or toggle run'],['menu','Menu','Pause menu or skip'],['back','Back','Back or cancel'],['confirm','OK','Confirm or interact']]);

  html.classList.add('hm-touch');
  document.body.append(dock);
  function resize() {
    const w=window.innerWidth,h=window.innerHeight;
    const landscape=w>h;
    const left=dock.querySelector('.hm-pad-left');
    const right=dock.querySelector('.hm-pad-right');
    const rails=landscape?Math.ceil(Math.max(left.getBoundingClientRect().right,w-right.getBoundingClientRect().left))+8:4;
    const maxW=Math.max(120,w-2*rails);
    const maxH=Math.max(100,h-(landscape?8:left.offsetHeight+52));
    const width=Math.floor(Math.min(maxW,maxH*16/9));
    const height=Math.floor(width*9/16);
    const top=landscape?Math.floor((h-height)/2):Math.max(26,Math.floor((maxH-height)/2));
    html.style.setProperty('--game-top',top+'px');
    html.style.setProperty('--game-left',Math.floor((w-width)/2)+'px');
    html.style.setProperty('--game-width',width+'px');
    html.style.setProperty('--game-height',height+'px');
  }
  // Phones held upright show the game very small (playtest review, Dec 21 2026). Say so plainly, once a visit,
  // with a way to keep playing upright; turning the phone sideways closes it by itself.
  const turn=document.createElement('div');
  turn.className='hm-turn';
  turn.setAttribute('role','dialog');
  turn.setAttribute('aria-label','Turn your phone sideways');
  turn.innerHTML='<div class="hm-turn-card"><div class="hm-turn-icon" aria-hidden="true">📱↻</div><h2>Turn your phone sideways</h2><p>HUMANMON is made for a wide screen. Sideways, the game is bigger and the buttons sit beside it.</p><button type="button">Play upright anyway</button></div>';
  document.body.append(turn);
  let upright=false;
  try {upright=sessionStorage.getItem('humanmon-upright-ok')==='1';} catch {}
  turn.querySelector('button').addEventListener('click',()=>{
    upright=true;
    try {sessionStorage.setItem('humanmon-upright-ok','1');} catch {}
    showTurn();canvas.focus({preventScroll:true});
  });
  function showTurn(){ turn.hidden=upright || window.innerWidth>=window.innerHeight; }
  window.addEventListener('resize',()=>{releaseAll();resize();showTurn();});
  showTurn();
  window.addEventListener('blur',releaseAll);
  document.addEventListener('visibilitychange',()=>{if(document.hidden)releaseAll();});
  document.addEventListener('contextmenu',e=>{if(dock.contains(e.target)) e.preventDefault();});
  resize();
})();
