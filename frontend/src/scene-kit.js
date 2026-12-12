/* Phần dùng chung của hai cảnh 3D: landing-scene.js và dashboard-scene.js.
   three.js chỉ tải khi một trong hai trang cần tới; trình duyệt giữ lại module nên không tải lần hai. */

export const motionQuery = matchMedia('(prefers-reduced-motion: reduce)');

let webgl;
export function canUse3D(){
  if (new URLSearchParams(location.search).has('no3d')) return false;
  if (webgl === undefined){
    const gl = document.createElement('canvas').getContext('webgl2');
    webgl = Boolean(gl); gl?.getExtension('WEBGL_lose_context')?.loseContext();
  }
  return webgl;
}

// Tải three.js và font. Chữ trong cảnh vẽ bằng canvas nên phải có sẵn cả phần Latin lẫn phần dấu.
export async function loadThree(){
  const [THREE, {RoundedBoxGeometry}] = await Promise.all([import('three'), import('three/addons/geometries/RoundedBoxGeometry.js')]);
  const fonts = ['700 40px "Bricolage Grotesque"','500 24px "Be Vietnam Pro"','600 24px "Be Vietnam Pro"'];
  await Promise.race([Promise.all(fonts.map(f => document.fonts.load(f,'Aa 09 Đđ Ơơ Ưư ỗữặ'))), new Promise(r => setTimeout(r,3000))]);
  return {THREE, RoundedBoxGeometry};
}

export function createRenderer(THREE){
  const renderer = new THREE.WebGLRenderer({antialias:true, alpha:true, powerPreference:'low-power'});
  renderer.setPixelRatio(Math.min(devicePixelRatio, 1.75));
  renderer.shadowMap.enabled = true; renderer.shadowMap.type = THREE.PCFSoftShadowMap;
  return renderer;
}

// Trả lại bộ nhớ GPU của cả cảnh
export function releaseRenderer(renderer, scenes){
  for (const scene of scenes) scene.traverse(o => {
    o.geometry?.dispose();
    if (o.material){ for (const v of Object.values(o.material)) if (v?.isTexture) v.dispose(); o.material.dispose(); }
    if (o.isLight) o.dispose();
  });
  renderer.domElement.remove(); renderer.dispose(); renderer.forceContextLoss();
}

export function canvasTexture(THREE, canvas){
  const t = new THREE.CanvasTexture(canvas); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 8; return t;
}
export function paintTexture(THREE, w, h, draw){
  const c = document.createElement('canvas'); c.width = w; c.height = h; draw(c.getContext('2d'), w, h); return canvasTexture(THREE, c);
}

/* Theo dõi lúc nào nên vẽ: còn phần tử trong khung nhìn, tab đang mở, không có hộp thoại che trang.
   Mỗi lần một trong ba điều đó đổi thì gọi change(). */
export function watchStage(elements, signal, change, rootMargin='0px'){
  const app = document.getElementById('app'), seen = new Set();
  const visible = new IntersectionObserver(es => { for (const e of es) seen[e.isIntersecting ? 'add' : 'delete'](e.target); change(); }, {rootMargin});
  elements.forEach(el => visible.observe(el));
  const dialog = new MutationObserver(change); dialog.observe(app, {attributeFilter:['inert']});
  document.addEventListener('visibilitychange', change, {signal});
  const stop = () => { visible.disconnect(); dialog.disconnect(); seen.clear(); };
  signal.addEventListener('abort', stop);
  return {sees: el => seen.has(el), active: () => seen.size > 0 && !app.inert && !document.hidden, stop};
}

// Gọi mỗi khung hình với khoảng cách (giây) từ khung trước; máy đuối thì gọi lower(1) rồi lower(2)
export function paceGuard(lower){
  let slow = 0, count = 0, level = 0;
  return gap => {
    if (level >= 2 || gap >= .5 || ++count <= 30) return;
    slow += gap > .026;
    if (count === 120){ if (slow > 45) lower(++level); slow = count = 0; }
  };
}

// Bốn tấm ván gỗ sồi sáng, seed cố định nên lần nào cũng ra cùng một mặt bàn
export function paintWood(g, w, h){
  const ph = h/4; let seed = 7; const rnd = () => (seed = seed*16807 % 2147483647) / 2147483647;
  for (let p=0;p<4;p++){
    g.fillStyle = ['#DDB98A','#D6AF7E','#E1BF92','#D9B484'][p]; g.fillRect(0,p*ph,w,ph);
    for (let i=0;i<46;i++){ const y=p*ph+rnd()*ph, a=rnd()*5; g.strokeStyle=`rgba(140,88,44,${.05+rnd()*.13})`; g.lineWidth=.6+rnd()*1.8; g.beginPath(); g.moveTo(0,y); g.bezierCurveTo(w*.3,y+a,w*.6,y-a,w,y); g.stroke(); }
    g.fillStyle='rgba(110,66,32,.4)'; g.fillRect(0,p*ph,w,2);
  }
}

// Vân gỗ cho các mặt bàn bằng CSS: chỉ vẽ một ảnh cho cả phiên, mọi trang dùng chung qua --wood-grain
let grain;
export function applyWoodGrain(el, signal){
  grain ??= new Promise(resolve => {
    const c = document.createElement('canvas'); c.width = 2048; c.height = 512; paintWood(c.getContext('2d'), c.width, c.height);
    c.toBlob(blob => resolve(blob && URL.createObjectURL(blob)));
  });
  grain.then(url => { if (url && !signal.aborted) el.style.setProperty('--wood-grain', `url(${url})`); });
}
