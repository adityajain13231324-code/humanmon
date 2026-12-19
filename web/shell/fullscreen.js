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
  corner.append(credits,quick);
  doc.body.append(corner,toast);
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
