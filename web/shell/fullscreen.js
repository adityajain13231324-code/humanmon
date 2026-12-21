(() => {
  'use strict';
  const doc = document, screen = doc.documentElement, canvas = doc.getElementById('canvas');
  const request = screen.requestFullscreen || screen.webkitRequestFullscreen;
  const exit = doc.exitFullscreen || doc.webkitExitFullscreen;
  const supported = Boolean(request && exit && (doc.fullscreenEnabled !== false || doc.webkitFullscreenEnabled));
  const fullscreen = () => Boolean(doc.fullscreenElement || doc.webkitFullscreenElement);
  const quick=doc.createElement('button');
  quick.type='button';
  quick.className='hm-quick-fullscreen';
  quick.hidden=true;
  quick.setAttribute('data-hm-fullscreen','toggle');
  const toast=doc.createElement('div');
  toast.className='hm-fullscreen-toast';
  toast.setAttribute('role','status');
  toast.hidden=true;
  let hideTimer;
  function showHint(message) {
    toast.textContent=message;toast.hidden=false;clearTimeout(hideTimer);
    hideTimer=setTimeout(()=>{toast.hidden=true;},3800);
  }
  function refresh() {
    quick.textContent=fullscreen()?'↙ Exit full screen':'⛶ Full screen';
    quick.setAttribute('aria-label',fullscreen()?'Exit full screen':'Full screen');
    quick.setAttribute('aria-pressed',String(fullscreen()));
  }
  async function toggle() {
    try { if(fullscreen())await exit.call(doc);else await request.call(screen); }
    catch (error) { console.warn('Fullscreen request did not succeed:',error.name,error.message); showHint('Full screen is blocked here. Try F11 on desktop or turn your device sideways.'); }
    finally {refresh();canvas.focus({preventScroll:true});}
  }
  quick.addEventListener('click',toggle);
  doc.addEventListener('fullscreenchange',refresh);
  doc.addEventListener('webkitfullscreenchange',refresh);
  const credits=doc.createElement('a');
  credits.className='hm-credits-link';
  credits.href='credits.html';
  credits.target='_blank';
  credits.rel='noopener';
  credits.textContent='Credits';
  credits.setAttribute('aria-label','Credits, licenses and fan-project disclaimer (opens in a new tab)');
  const corner=doc.createElement('div');
  corner.className='hm-corner';
  // Keep these page buttons off the game's own HUD (playtest review, Dec 21 2026): beside the game when there is
  // room at the side, above it when there is room at the top, otherwise folded into one small button.
  const more=doc.createElement('button');
  more.type='button';
  more.className='hm-corner-more';
  more.textContent='⋯';
  more.setAttribute('aria-label','Credits and full screen');
  more.setAttribute('aria-expanded','false');
  const items=doc.createElement('div');
  items.className='hm-corner-items';
  items.append(credits,quick);
  corner.append(more,items);
  doc.body.append(corner,toast);
  let foldTimer;
  function fold(open){
    corner.classList.toggle('hm-corner-open',open);
    more.setAttribute('aria-expanded',String(open));
    clearTimeout(foldTimer);
    if(open)foldTimer=setTimeout(()=>fold(false),6000);
  }
  more.addEventListener('click',()=>fold(!corner.classList.contains('hm-corner-open')));
  canvas.addEventListener('pointerdown',()=>fold(false));
  function gameRect(){
    const w=window.innerWidth,h=window.innerHeight;
    if(screen.classList.contains('hm-touch')){
      const st=getComputedStyle(screen);
      const num=(name,fallback)=>{const v=parseFloat(st.getPropertyValue(name));return Number.isFinite(v)?v:fallback;};
      return {left:num('--game-left',0),top:num('--game-top',0),width:num('--game-width',w),height:num('--game-height',w*9/16)};
    }
    // Godot draws 640x360 at a whole-number scale in the middle of the canvas (stretch mode "integer").
    const dpr=window.devicePixelRatio||1;
    let s=Math.min(w*dpr/640,h*dpr/360);
    if(s>=1)s=Math.floor(s);
    const gw=640*s/dpr,gh=360*s/dpr;
    return {left:(w-gw)/2,top:(h-gh)/2,width:gw,height:gh};
  }
  function place(){
    const r=gameRect();
    const side=window.innerWidth-(r.left+r.width);
    const mode=side>=60?'side':(r.top>=48?'top':'fold');
    corner.dataset.place=mode;
    corner.style.top=mode==='top'?Math.max(4,Math.floor((r.top-40)/2))+'px':'';
    corner.style.right=mode==='side'?Math.max(6,Math.floor((side-44)/2))+'px':'';
    if(mode!=='fold')fold(false);
  }
  window.addEventListener('resize',place);
  doc.addEventListener('fullscreenchange',place);
  setTimeout(place,0);
  setTimeout(place,1500);
  place();
  refresh();
  const storageKey='humanmon-fullscreen-start-v1';
  let started=false;
  try {started=sessionStorage.getItem(storageKey)==='1';} catch {}
  function activate() {
    if(supported)quick.hidden=false;
    if(started||!supported)return;
    const gate=doc.createElement('dialog');
    gate.className='hm-start-gate';
    gate.setAttribute('aria-labelledby','hm-launch-heading');
    gate.innerHTML='<div class="hm-start-kicker">HUMANMON · BROWSER PLAYTEST</div><h1 id="hm-launch-heading">Ready to play?</h1><p>Full screen keeps the game and touch controls in view.</p><p class="hm-start-note">A free, unofficial fan project. No money is made from it, and it is not affiliated with the owners of these characters. <a href="credits.html" target="_blank" rel="noopener">Credits &amp; licenses</a></p><button type="button" class="hm-start-primary" data-hm-fullscreen="start" autofocus>Play full screen</button><button type="button" class="hm-start-secondary" data-hm-fullscreen="window">Play in window</button>';
    const play=(useFullscreen)=>{
      started=true;
      try {sessionStorage.setItem(storageKey,'1');} catch {}
      const goingFull=useFullscreen && !fullscreen();
      if(goingFull)toggle();
      gate.close();gate.remove();
      if(!goingFull)canvas.focus({preventScroll:true});
    };
    gate.querySelector('.hm-start-primary').addEventListener('click',()=>play(true));
    gate.querySelector('.hm-start-secondary').addEventListener('click',()=>play(false));
    gate.addEventListener('cancel',e=>{e.preventDefault();play(false);});
    doc.body.append(gate);
    if(typeof gate.showModal==='function')gate.showModal();else {gate.remove();started=true;}
  }
  if(!doc.getElementById('status'))activate();
  else {
    const watch=new MutationObserver(()=>{if(!doc.getElementById('status')){watch.disconnect();activate();}});
    watch.observe(doc.body,{childList:true});
  }
})();
