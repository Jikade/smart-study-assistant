/* Cảnh 3D của trang Tổng quan: dải bàn học và giá sách môn học, vẽ chung một canvas nằm dưới lớp nút HTML.
   Chuyển từ redesign-preview.html. Giấy note và sách luôn là nút thật trong HTML; khi 3D sẵn sàng
   (.stage.ready) chúng thành vùng bấm trong suốt đặt trùng lên vật thể.
   Chỉ vẽ khi có thứ đang chuyển động, đứng yên thì vòng lặp tự nghỉ.
   startDashboard() trả về hàm dừng: gỡ listener, ngừng vẽ, giải phóng bộ nhớ GPU. */

import { applyWoodGrain, canUse3D, canvasTexture, createRenderer, loadThree, motionQuery, paceGuard, paintTexture, paintWood, releaseRenderer, watchStage } from './scene-kit.js';

// data: {papers, subjects, gami} do dashboard() trong views.js chuẩn bị
export function startDashboard(dash, data){
  const ctl = new AbortController(), {signal} = ctl;
  const bench = dash.querySelector('.bench'), lights = [dash, bench].map(box => [box, box.querySelector(':scope > .dash-light')]);
  applyWoodGrain(bench, signal);

  // Ánh đèn loang theo chuột: chỉ dịch transform nên không phải vẽ lại trang
  dash.addEventListener('pointermove', e => {
    if (e.pointerType !== 'mouse' || motionQuery.matches) return;
    for (const [box, light] of lights){ const r = box.getBoundingClientRect(); light.style.setProperty('--gx', `${e.clientX-r.left}px`); light.style.setProperty('--gy', `${e.clientY-r.top}px`); }
  }, {passive:true, signal});

  // Rê chuột hoặc Tab tới sách: đổi dòng chú thích dưới giá
  const note = dash.querySelector('.shelf-note'), rest = [...note.childNodes];
  hoverIndex(dash.querySelector('.books'), signal, i => {
    if (i === null) return note.replaceChildren(...rest);
    const name = document.createElement('b'); name.textContent = data.subjects[i].name;
    const text = document.createElement('span'); text.textContent = data.subjects[i].description || 'Chưa có mô tả';
    note.replaceChildren(name, text);
  });

  startScene(dash, data, signal);
  return () => ctl.abort();
}

// Báo chỉ số data-i của nút đang được rê chuột hoặc focus, null khi rời ra
function hoverIndex(box, signal, fn){
  for (const [on,off] of [['pointerover','pointerout'],['focusin','focusout']]){
    box.addEventListener(on, e => { const b = e.target.closest('[data-i]'); if (b) fn(Number(b.dataset.i)); }, {signal});
    box.addEventListener(off, () => fn(null), {signal});
  }
}

async function startScene(dash, data, signal){
  if (!canUse3D()) return;   // tranh tĩnh .strip-art, giấy note và sách bằng HTML vẫn ở nguyên đó
  const stage = dash.querySelector('.stage');
  let renderer; const scenes = [];
  const release = () => { if (renderer) releaseRenderer(renderer, scenes); renderer = null; scenes.length = 0; };
  try {
    const {THREE, RoundedBoxGeometry} = await loadThree();
    if (signal.aborted) return;   // đã rời trang trong lúc tải
    renderer = createRenderer(THREE);
    buildScenes(THREE, RoundedBoxGeometry, renderer, scenes, dash, stage, data, signal);
    signal.addEventListener('abort', release);
  } catch (err) {
    console.warn('Không dựng được cảnh 3D, dùng tranh tĩnh.', err);
    showFlat(stage); release();
  }
}

// Trả giấy note và sách về dạng HTML thường
function showFlat(stage){
  stage.classList.remove('ready');
  stage.querySelectorAll('.note,.book').forEach(b => { b.style.left = b.style.top = b.style.width = b.style.height = ''; b.closest('li')?.removeAttribute('hidden'); });
}

function buildScenes(THREE, RoundedBoxGeometry, renderer, scenes, dash, stage, {papers, subjects, gami}, signal){
  const stripEl = stage.querySelector('.strip'), shelfEl = stage.querySelector('.books');
  const canvas = renderer.domElement; canvas.setAttribute('aria-hidden','true'); stage.prepend(canvas);

  const {clamp, degToRad} = THREE.MathUtils, V = (x,y,z) => new THREE.Vector3(x,y,z);
  const mat = (color, o={}) => new THREE.MeshStandardMaterial({color, roughness:.82, ...o});
  const add = (parent, geo, m, x=0, y=0, z=0) => { const o = new THREE.Mesh(geo, m); o.position.set(x,y,z); o.castShadow = o.receiveShadow = true; parent.add(o); return o; };
  const paint = (w, h, draw) => paintTexture(THREE, w, h, draw);
  const lines = (g, text, max) => text.split(' ').reduce((a,w) => { const t = a.at(-1) ? `${a.at(-1)} ${w}` : w; if (a.at(-1) && g.measureText(t).width > max) a.push(w); else a[a.length-1] = t; return a; }, ['']);
  const fitText = (g, text, max) => { if (g.measureText(text).width <= max) return text; while (text && g.measureText(`${text}…`).width > max) text = text.slice(0,-1); return `${text.trimEnd()}…`; };
  let seed = 11; const rnd = () => (seed = seed*16807 % 2147483647) / 2147483647;
  const speckle = (g,w,h,n,a) => { for (let i=0;i<n;i++){ g.fillStyle = rnd()>.5 ? `rgba(70,38,16,${rnd()*a})` : `rgba(255,244,220,${rnd()*a})`; g.fillRect(rnd()*w, rnd()*h, 1+rnd()*3, 1+rnd()*2); } };
  const boxGeo = (w,h,d,r=.03) => new RoundedBoxGeometry(w,h,d,3,r);
  const tokens = getComputedStyle(stage), token = name => tokens.getPropertyValue(name).trim();

  /* Ánh sáng và chất liệu lấy theo Landing */
  const wood = document.createElement('canvas'); wood.width = 2048; wood.height = 512; paintWood(wood.getContext('2d'), wood.width, wood.height);
  const woodMat = mat('#fff',{map:canvasTexture(THREE, wood), roughness:.62});
  const weave = paint(128,128,(g,w,h) => { g.fillStyle='#808080'; g.fillRect(0,0,w,h); for (let y=0;y<h;y+=2) for (let x=0;x<w;x+=2){ const v = 105+((x+y)/2%2)*34+rnd()*38|0; g.fillStyle=`rgb(${v},${v},${v})`; g.fillRect(x,y,2,2); } });
  weave.colorSpace = THREE.NoColorSpace; weave.wrapS = weave.wrapT = THREE.RepeatWrapping; weave.repeat.set(3,6);
  const pageMat = mat('#F3E6CD',{roughness:.95});
  function world(fov){
    const scene = new THREE.Scene(), camera = new THREE.PerspectiveCamera(fov, 1, 1, 80); scenes.push(scene);
    scene.add(new THREE.HemisphereLight('#FFF6E6','#D8A874',2.1));
    const day = new THREE.DirectionalLight('#FFF0DA',1.15); day.position.set(-5,6,7); scene.add(day);
    const spot = new THREE.SpotLight('#FFD294', 30, 22, .6, .9, 1.6);
    spot.castShadow = true; spot.shadow.mapSize.set(1024,1024); spot.shadow.bias = -.0006; spot.shadow.normalBias = .02; spot.shadow.radius = 5; spot.shadow.camera.near = .4;
    scene.add(spot.target);
    return {scene, camera, spot, rect:{x:0,y:0,w:0,h:0}};
  }

  /* ── Cảnh 1: dải bàn ── */
  const D = world(7), PITCH = degToRad(42);
  const desk = new THREE.Mesh(boxGeo(26,.7,2.95,.07), woodMat); desk.position.set(0,-.35,-.06); desk.receiveShadow = true; D.scene.add(desk);

  // Giấy note: cong nhẹ ở mép trước, chữ kéo dãn bù cho góc nhìn chéo
  const NW = 1.7, ND = 1.66;
  const noteGeo = new THREE.PlaneGeometry(NW,ND,12,16); noteGeo.rotateX(-Math.PI/2);
  { const p = noteGeo.attributes.position; for (let i=0;i<p.count;i++){ const u = p.getX(i)/NW+.5, v = p.getZ(i)/ND+.5; p.setY(i, .012+.13*Math.pow(v,4)+.1*Math.pow(v,3)*Math.pow(u,5)); } noteGeo.computeVertexNormals(); }
  const notes = papers.map((t,i) => {
    const g = new THREE.Group(); D.scene.add(g);
    const map = paint(680, 664, (c,w,h) => {
      c.fillStyle = token(t.paper); c.fillRect(0,0,w,h); speckle(c,w,h,1500,.07);
      const sh = c.createLinearGradient(0,0,0,90); sh.addColorStop(0,'rgba(96,56,24,.2)'); sh.addColorStop(1,'rgba(96,56,24,0)'); c.fillStyle = sh; c.fillRect(0,0,w,90);
      const K = 1.49*1.197; c.scale(1.197,K); w /= 1.197; c.textBaseline = 'alphabetic';
      c.fillStyle = '#5A4A3C'; c.font = '500 52px "Be Vietnam Pro"'; c.fillText(fitText(c,t.source,w-70), 40, 72);
      c.fillStyle = '#2B2420'; c.font = '700 67px "Bricolage Grotesque"'; let y = 148;
      const ls = lines(c, t.title, w-70); if (ls.length > 2) ls.splice(1, ls.length, ls.slice(1).join(' '));      // tối đa hai dòng
      for (const l of ls.map(v => fitText(c,v,w-70))){ c.fillText(l, 40, y); if (t.done){ c.fillStyle = '#3C5A40'; c.fillRect(34, y-23, c.measureText(l).width+12, 6); c.fillStyle = '#2B2420'; } y += 72; }
      c.font = '600 52px "Be Vietnam Pro"'; c.fillStyle = t.done ? '#2F4D34' : '#8B3C1C';
      c.fillText(t.foot, 40, h/K-34);
      if (t.done){ c.strokeStyle = '#3C5A40'; c.lineWidth = 11; c.lineCap = c.lineJoin = 'round'; c.beginPath(); c.moveTo(w-118,h/K-66); c.lineTo(w-90,h/K-38); c.lineTo(w-42,h/K-94); c.stroke(); }
    });
    add(g, noteGeo, mat('#fff',{map, roughness:.95, side:THREE.DoubleSide}));
    return {g, rot:[.05,-.035,.03,-.07][i%4], dz:[0,.07,-.05,.05][i%4], lift:0, el:stage.querySelector(`.note[data-i="${i}"]`)};
  });

  // Đèn bàn, chụp đèn hướng theo chuột
  const brass = mat('#B98339',{metalness:.45, roughness:.38}), shade = mat('#B4532B',{roughness:.42, side:THREE.DoubleSide});
  const lamp = new THREE.Group(); D.scene.add(lamp);
  add(lamp, new THREE.CylinderGeometry(.36,.4,.08,40), shade, 0,.04,0);
  const rod = (a,b) => { const m = add(lamp, new THREE.CylinderGeometry(.032,.032,a.distanceTo(b),12), brass); m.position.copy(a).add(b).multiplyScalar(.5); m.quaternion.setFromUnitVectors(V(0,1,0), b.clone().sub(a).normalize()); };
  const elbow = V(.42,1.2,-.05), tip = V(-.62,1.84,.35);
  rod(V(0,.06,0),elbow); rod(elbow,tip);
  add(lamp, new THREE.SphereGeometry(.07,18,12), brass, ...elbow.toArray()); add(lamp, new THREE.SphereGeometry(.07,18,12), brass, ...tip.toArray());
  const head = new THREE.Group(); head.position.copy(tip); lamp.add(head);
  add(head, new THREE.CylinderGeometry(.11,.36,.45,40,1,true), shade, 0,-.22,0); add(head, new THREE.CylinderGeometry(.11,.11,.09,24), shade, 0,.03,0);
  add(head, new THREE.SphereGeometry(.13,20,14), new THREE.MeshBasicMaterial({color:'#FFE9AE'}), 0,-.31,0).castShadow = false;
  D.spot.position.set(0,-.22,0); head.add(D.spot);

  // Lịch bàn: chuỗi học
  const cal = new THREE.Group(); cal.rotation.y = -.1; D.scene.add(cal);
  const CW = 1.36, CH = 1.28, board = new THREE.Group(); board.rotation.x = -.36; board.position.z = .3; cal.add(board);
  add(board, boxGeo(CW+.1,CH+.1,.05,.02), mat('#8E5F35',{roughness:.6}), 0,CH/2,-.03);
  const calMap = paint(600,580,(g,w,h) => {
    g.fillStyle = '#FBF4E6'; g.fillRect(0,0,w,h); speckle(g,w,h,1200,.05); g.fillStyle = '#A54A25'; g.fillRect(0,0,w,128);
    g.textAlign = 'center'; g.fillStyle = '#FFF3DC'; g.font = '700 66px "Bricolage Grotesque"'; g.fillText('Chuỗi học',w/2,92);
    g.fillStyle = '#2B2420'; g.font = '750 270px "Bricolage Grotesque"'; g.fillText(gami.streak,w/2,392);
    g.fillStyle = '#5A4A3C'; g.font = '600 66px "Be Vietnam Pro"'; g.fillText('ngày liên tiếp',w/2,510); });
  add(board, new THREE.PlaneGeometry(CW,CH), mat('#fff',{map:calMap, roughness:.95}), 0,CH/2,.003).castShadow = false;
  for (let i=0;i<7;i++) add(board, new THREE.TorusGeometry(.05,.012,8,16), brass, (i-3)*.16,CH+.01,-.01).rotation.y = Math.PI/2;
  const leg = add(cal, boxGeo(CW+.06,CH,.04,.02), mat('#8E5F35'), 0,CH*.46,-.36); leg.rotation.x = .36;

  // Cây nhỏ: số lá và chiều cao theo cấp, búp trên ngọn lớn theo XP của cấp hiện tại
  const plant = new THREE.Group(); D.scene.add(plant);
  const pot = [[.0,0],[.27,0],[.3,.04],[.37,.5],[.41,.5],[.42,.6],[.36,.6],[.35,.52],[0,.52]].map(p => new THREE.Vector2(...p));
  add(plant, new THREE.LatheGeometry(pot,40), mat('#B4532B',{roughness:.9, bumpMap:weave, bumpScale:.4}));
  add(plant, new THREE.CylinderGeometry(.35,.35,.02,28), mat('#4A3323',{roughness:1}), 0,.53,0);
  const tag = paint(512,210,(g,w,h) => { g.fillStyle = '#FBF1DC'; g.fillRect(0,0,w,h); g.fillStyle = '#2B2420'; g.font = '700 124px "Bricolage Grotesque"'; g.textAlign = 'center'; g.fillText(`Cấp ${gami.level}`,w/2,144,w-40); });
  add(plant, new THREE.CylinderGeometry(.372,.33,.31,30,1,true,-.85,1.7), mat('#fff',{map:tag, roughness:.95}), 0,.3,0).castShadow = false;
  plant.scale.setScalar(1.22); plant.rotation.y = -.24;
  const grow = clamp(gami.level,1,20), tall = .22+grow*.058, stemAt = t => V(Math.sin(t*2.6)*.09, .52+t*tall, Math.sin(t*4)*.04);
  add(plant, new THREE.TubeGeometry(new THREE.CatmullRomCurve3([0,.25,.5,.75,1].map(stemAt)),24,.022,8), mat('#5C7A52'));
  const leafGeo = new THREE.PlaneGeometry(1,1,6,12); leafGeo.rotateX(-Math.PI/2); leafGeo.translate(0,0,.5);
  { const p = leafGeo.attributes.position; for (let i=0;i<p.count;i++){ const u = p.getX(i)*2, v = p.getZ(i), wide = .31*Math.pow(Math.sin(Math.PI*Math.pow(v,.72)),.85)+.004; p.setX(i,u*wide); p.setY(i, .3*Math.sin(v*2.1)-.2*v*v+.08*Math.abs(u)*Math.sin(Math.PI*v)); } leafGeo.computeVertexNormals(); }
  const greens = ['#5F8757','#4C7350','#7D9D66'].map(c => mat(c,{roughness:.7, side:THREE.DoubleSide})), leaves = [];
  const leaf = (t, size, yaw, up, i) => { const m = add(plant, leafGeo, greens[i%3]); m.position.copy(stemAt(t)); m.rotation.order = 'YXZ'; m.rotation.set(-up,yaw,0); m.scale.setScalar(size); leaves.push({m, yaw, up}); };
  const count = 2+Math.round(grow*.72);
  for (let i=0;i<count;i++){ const t = .12+.8*i/Math.max(1,count-1); leaf(t, (.6-.26*t)*(.7+grow*.02), i*2.4+.9, .12+t*.5, i); }
  leaf(1, .12+.26*gami.progress, .6, 1.15, 2); leaf(1, .1+.2*gami.progress, 3.6, 1.2, 0);

  // Một cây bút chì để quên trên bàn
  const pencil = new THREE.Group(); D.scene.add(pencil);
  const lay = (geo, c, x) => { add(pencil, geo, mat(c), x,.05,0).rotation.z = -Math.PI/2; };
  lay(new THREE.CylinderGeometry(.045,.045,1,6),'#3F6145',0); lay(new THREE.ConeGeometry(.045,.14,6),'#EBCB9B',.57); lay(new THREE.ConeGeometry(.016,.05,6),'#3A2E26',.62); lay(new THREE.CylinderGeometry(.047,.047,.08,12),'#C8643B',-.53);

  /* ── Cảnh 2: giá sách ── */
  const S = world(8), rack = new THREE.Group(); S.scene.add(rack);
  S.spot.position.set(-.7,5.4,5.2); S.scene.add(S.spot);
  const BD = 1.35, sizes = [2.16,2.0,2.26,1.94,2.1], raw = subjects.map(s => s.name.length > 14 ? .84 : .7);
  const total = raw.reduce((a,b) => a+b, 0), fit = Math.min(1, 3.8/total), inner = Math.max(3.2, total*fit+subjects.length*.025+.34);
  const side = new THREE.Shape(); side.moveTo(-.8,0); side.lineTo(.72,0); side.lineTo(.72,.5); side.quadraticCurveTo(.68,.78,.4,.86); side.quadraticCurveTo(-.2,1.02,-.5,1.5); side.quadraticCurveTo(-.58,1.6,-.8,1.6);
  const sideGeo = new THREE.ExtrudeGeometry(side,{depth:.1, bevelEnabled:true, bevelSize:.02, bevelThickness:.02, bevelSegments:2, curveSegments:14}); sideGeo.rotateY(-Math.PI/2);
  { const p = sideGeo.attributes.position, uv = sideGeo.attributes.uv; for (let i=0;i<uv.count;i++) uv.setXY(i, p.getY(i)*.16, p.getZ(i)*.24+.3); }   // thớ gỗ chạy dọc tấm ván
  for (const x of [-inner/2, inner/2+.1]) add(rack, sideGeo, woodMat, x,-.02,0);
  add(rack, boxGeo(inner+.42,.14,1.62,.03), woodMat, 0,-.08,-.02);
  add(rack, boxGeo(inner,1.06,.06,.02), woodMat, 0,.42,-.78);
  let edge = -inner/2+.02;
  const books = subjects.map(({name, color, ink},i) => {
    const w = raw[i]*fit, h = sizes[i%5], last = i === subjects.length-1 && subjects.length > 1;
    const g = new THREE.Group(), body = new THREE.Group(); g.add(body); rack.add(g);
    g.position.set(edge+w/2, 0, 0); edge += w+.025;
    if (last){ g.position.x = edge; g.rotation.z = .1; body.position.x = -w/2; }      // cuốn cuối ngả vào hàng sách
    const cloth = mat(color,{roughness:.88, bumpMap:weave, bumpScale:.8});
    for (const s of [-1,1]) add(body, boxGeo(.045,h,BD,.015), cloth, s*(w/2-.0225),h/2,0);
    add(body, new THREE.BoxGeometry(w-.09,h-.1,BD-.08), pageMat, 0,h/2,-.03);
    // Gáy cong thật để ánh đèn chuyển dần qua mặt vải
    const geo = new THREE.PlaneGeometry(w,h,14,1), p = geo.attributes.position; for (let k=0;k<p.count;k++) p.setZ(k, .1*Math.sqrt(Math.max(0,1-Math.pow(p.getX(k)/(w/2),2)*.96)));
    geo.computeVertexNormals();
    const map = paint(Math.round(w*300), Math.round(h*300), (c,W,H) => {
      c.fillStyle = color; c.fillRect(0,0,W,H); speckle(c,W,H,5200,.12);
      c.globalAlpha = .82; c.fillStyle = ink; for (const y of [[52,7],[68,3],[H-58,7],[H-70,3]]) c.fillRect(0,y[0],W,y[1]);
      if (i%2) { c.fillRect(0,104,W,3); c.fillRect(0,H-107,W,3); }
      c.globalAlpha = 1; c.translate(W/2,H/2); c.rotate(Math.PI/2); c.textAlign = 'center'; c.textBaseline = 'middle';
      const words = name.split(' '), font = v => c.font = `700 ${v}px "Bricolage Grotesque"`, room = H-(i%2 ? 256 : 190); font(100);
      let ls = [name], px = Math.min(70, room/c.measureText(name).width*100);      // ưu tiên một dòng, dài quá mới chia hai dòng cân nhau
      if (px < 50 && words.length > 2){ ls = words.map((_,k) => [words.slice(0,k).join(' '),words.slice(k).join(' ')]).slice(1).sort((a,b) => Math.max(...a.map(t => t.length))-Math.max(...b.map(t => t.length)))[0]; px = Math.min(66, W*.33, ...ls.map(t => room/c.measureText(t).width*100)); }
      font(px); while (px > 34 && ls.some(t => c.measureText(t).width > room)) font(--px);      // font này cỡ nhỏ lại rộng hơn tỉ lệ nên phải đo lại
      font(px = Math.max(px, 34));      // nhỏ hơn nữa thì không đọc được, cắt bớt chữ
      ls.forEach((l,k) => c.fillText(fitText(c,l,room+16),0,(k-(ls.length-1)/2)*px*1.28+4)); });
    add(body, geo, mat('#fff',{map, roughness:.86, bumpMap:weave, bumpScale:.8}), 0,h/2,BD/2-.01);
    return {g, body, w, h, out:0, el:shelfEl.querySelector(`[data-i="${i}"]`)};
  });

  /* ── Bố cục: hai khung nhìn nằm đúng trên hai phần tử HTML ── */
  let lookY = .62, hoverNote = null, hoverBook = null, half = 6; const base = {d:0, s:0}, rest = V(0,0,.5);
  const place = (view, el, pts) => {           // đặt nút HTML trùng lên vật thể
    let x0=9,x1=-9,y0=9,y1=-9; for (const p of pts){ p.project(view.camera); x0=Math.min(x0,p.x); x1=Math.max(x1,p.x); y0=Math.min(y0,p.y); y1=Math.max(y1,p.y); }
    const {w,h} = view.rect; Object.assign(el.style, {left:`${(x0+1)/2*w-view.pad}px`, width:`${(x1-x0)/2*w}px`, top:`${(1-y1)/2*h}px`, height:`${(y1-y0)/2*h}px`});
  };
  function resize(){
    const w = stage.clientWidth, h = stage.clientHeight; if (!w || !h) return;
    renderer.setSize(w,h,false);
    const o = stage.getBoundingClientRect();
    for (const [v,el,pad] of [[D,stripEl,0],[S,shelfEl,16]]){ const r = el.getBoundingClientRect(); v.pad = pad; v.rect = {x:r.left-o.left-pad, y:o.bottom-r.bottom, w:r.width+pad*2, h:r.height}; v.camera.aspect = v.rect.w/v.rect.h; }
    const narrow = w < 600, H = D.rect.h/(narrow ? 72 : 85); lookY = (H/2-1.19)/Math.cos(PITCH);   // vật thể giữ nguyên cỡ, dải cao hơn thì thêm khoảng tường
    base.d = H/(2*Math.tan(degToRad(3.5))); half = H*D.camera.aspect/2;
    // chiều cao khung giá sách đủ chứa cả bề ngang lẫn sách nhô lên
    base.s = Math.max(2.95, (inner+.8)/S.camera.aspect)/(2*Math.tan(degToRad(4)));
    const R = half-(narrow ? .75 : Math.max(.85, half-6.6+.4));
    plant.position.set(R,0,-.35); cal.position.set(R-1.6,0,-.2); lamp.position.set(R-(narrow ? 2.6 : 3.2),0,-1.0);
    const L = -half+(narrow ? .3 : Math.max(.42, (half*2-13.6)/2+.42))+NW/2, room = R-(narrow ? 2.15 : 2.5)-L;
    const n = clamp(Math.floor((room-NW/2)/(NW+.16))+1, 1, notes.length), step = Math.min(NW+.36, n > 1 ? (room-NW/2)/(n-1) : 9);
    notes.forEach((q,i) => { q.el.parentNode.hidden = !(q.g.visible = i < n); q.g.position.set(q.x = L+i*step, 0, .5+q.dz); q.g.rotation.set(0,q.rot,0); });
    pencil.visible = !narrow; pencil.position.set(R-1.15,0,1.0); pencil.rotation.y = .16;
    rest.set(notes[0].x+(notes.length > 1 ? .5 : .1),0,.5);
    view(0,0);
    notes.forEach(q => q.g.visible && place(D, q.el, [-1,1].flatMap(a => [-1,1].map(b => { q.g.updateMatrixWorld(true); return V(a*NW/2,.02,b*ND/2).applyMatrix4(q.g.matrixWorld); }))));
    books.forEach(b => { b.g.updateMatrixWorld(true); place(S, b.el, [-1,1].flatMap(a => [0,b.h].map(y => V(a*b.w/2,y,BD/2).applyMatrix4(b.body.matrixWorld)))); });
    if (!document.hidden) frame(0);   // đổi cỡ canvas là mất hình, vẽ lại ngay cả khi hộp thoại đang che
    wake();
  }
  function view(mx,my){
    D.camera.position.set(mx*.5, lookY+Math.sin(PITCH)*base.d+my*.2, Math.cos(PITCH)*base.d); D.camera.lookAt(mx*.35,lookY,0);
    S.camera.position.set(-1.5+mx*1.6, 1.0+base.s*.2+my*.4, base.s*.98); S.camera.lookAt(0,1.06,0);
    for (const v of [D,S]){ v.camera.updateProjectionMatrix(); v.camera.updateMatrixWorld(); }
  }

  /* ── Tương tác ── */
  const aim = {x:0,y:0}, now = {x:0,y:0}, target = V(0,0,.5), goal = V(0,0,.5), ray = new THREE.Raycaster(), ndc = new THREE.Vector2(), plane = new THREE.Plane(V(0,1,0),0), down = V(0,-1,0), dir = V(0,0,0), at = V(0,0,0);
  let pointed = false, sx = 0;
  const calm = () => { aim.x = aim.y = sx = 0; pointed = false; wake(); };
  dash.addEventListener('pointermove', e => {
    if (motionQuery.matches || e.pointerType !== 'mouse' || !watch.active()) return;
    const r = stripEl.getBoundingClientRect(); ndc.set((e.clientX-r.left)/r.width*2-1, 1-(e.clientY-r.top)/r.height*2);
    aim.x = clamp(ndc.x,-1,1); aim.y = clamp(ndc.y,-1,1); pointed = true;
    ray.setFromCamera({x:aim.x, y:Math.min(aim.y,.3)}, D.camera); if (ray.ray.intersectPlane(plane,at)) goal.set(at.x,0,clamp(at.z,-.9,1));
    const q = shelfEl.getBoundingClientRect(); sx = clamp((e.clientX-q.left)/q.width*2-1,-1,1);
    wake();
  }, {passive:true, signal});
  dash.addEventListener('pointerleave', calm, {signal});
  hoverIndex(stage.querySelector('.notes'), signal, i => { hoverNote = i; wake(); });
  hoverIndex(shelfEl, signal, i => { hoverBook = i; wake(); });

  /* Trả về true khi còn vật đang chuyển động; đứng yên thì vòng lặp tự nghỉ */
  function frame(dt){
    const still = motionQuery.matches; let move = 0;
    const ease = (a,b,s) => { const d = b-a; move = Math.max(move,Math.abs(d)); return still ? b : a+d*(1-Math.exp(-dt*s)); };
    now.x = ease(now.x,aim.x,4.5); now.y = ease(now.y,aim.y,4.5);
    const g = pointed ? goal : rest; target.x = ease(target.x,g.x,6); target.z = ease(target.z,g.z,6);
    view(now.x,now.y);
    lamp.updateMatrixWorld(true); head.getWorldPosition(at); D.spot.target.position.copy(target);
    dir.copy(target).sub(at); const far = dir.length(); head.quaternion.setFromUnitVectors(down,dir.normalize());
    D.spot.intensity = 3.7*Math.pow(far,1.6)*Math.min(1,Math.pow(4/far,.7),Math.pow(far/4.2,.9));      // bù khoảng cách để note ở xa vẫn đủ sáng
    D.spot.angle = clamp(1.5/far,.24,.62);
    notes.forEach((q,i) => { q.lift = ease(q.lift, i===hoverNote?1:0, 10); q.g.position.y = q.lift*.16; q.g.rotation.set(q.lift*.2,q.rot*(1-q.lift),0); });
    leaves.forEach(l => { l.m.rotation.x = -l.up+(aim.x-now.x)*.16*Math.cos(l.yaw)+(aim.y-now.y)*.1; l.m.rotation.y = l.yaw+(aim.x-now.x)*.12; });   // lá rung theo gió tay
    S.spot.target.position.x = ease(S.spot.target.position.x, sx*1.5, 5); S.spot.target.position.y = .9;
    books.forEach((b,i) => { b.out = ease(b.out, i===hoverBook?1:0, 9); b.body.position.z = b.out*.5; b.body.position.y = b.out*.05; b.body.rotation.x = b.out*.09; });
    renderer.setScissorTest(true);
    for (const [v,el] of [[D,stripEl],[S,shelfEl]]) if (dt === 0 || watch.sees(el)){ const {x,y,w,h} = v.rect; renderer.setViewport(x,y,w,h); renderer.setScissor(x,y,w,h); renderer.render(v.scene,v.camera); }
    return move > .002;
  }

  let raf = 0, last = 0;
  const pace = paceGuard(level => { if (level === 1) renderer.setPixelRatio(1); else D.spot.shadow.autoUpdate = S.spot.shadow.autoUpdate = false; resize(); });
  function tick(t){
    raf = 0; const gap = (t-last)/1000; last = t;
    const busy = frame(clamp(gap,.001,.05)); pace(gap);
    if (busy && watch.active() && !raf) raf = requestAnimationFrame(tick);
  }
  function wake(){
    if (!watch.active()) return;
    if (motionQuery.matches) frame(0);
    else if (!raf){ last = performance.now(); raf = requestAnimationFrame(tick); }
  }
  const watch = watchStage([stripEl, shelfEl], signal, wake, '80px');
  const sized = new ResizeObserver(resize); sized.observe(stage);
  signal.addEventListener('abort', () => { cancelAnimationFrame(raf); raf = 0; sized.disconnect(); });
  motionQuery.addEventListener('change', calm, {signal});
  canvas.addEventListener('webglcontextlost', () => { watch.stop(); sized.disconnect(); showFlat(stage); }, {signal});

  stage.classList.add('ready'); target.copy(rest); resize(); target.copy(rest); frame(0);
}
