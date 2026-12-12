/* Cảnh 3D bàn học ở đầu trang Landing và vân gỗ cho các mặt bàn bên dưới.
   Chuyển từ redesign-preview.html. three.js chỉ tải khi vào Landing; importmap nằm trong index.html.
   startLanding() trả về hàm dừng: gỡ listener, ngừng vẽ, giải phóng bộ nhớ GPU. */

const motionQuery = matchMedia('(prefers-reduced-motion: reduce)');

export function startLanding(landing){
  const ctl = new AbortController(), {signal} = ctl;
  const c = document.createElement('canvas'); c.width = 2048; c.height = 512; paintWood(c.getContext('2d'), c.width, c.height);
  c.toBlob(blob => {
    if (signal.aborted || !blob) return;
    const url = URL.createObjectURL(blob); landing.style.setProperty('--wood-grain', `url(${url})`);
    signal.addEventListener('abort', () => URL.revokeObjectURL(url));
  });
  startHero(landing.querySelector('.hero'), signal);
  return () => ctl.abort();
}

// Bốn tấm ván gỗ sồi sáng, seed cố định nên lần nào cũng ra cùng một mặt bàn
function paintWood(g, w, h){
  const ph = h/4; let seed = 7; const rnd = () => (seed = seed*16807 % 2147483647) / 2147483647;
  for (let p=0;p<4;p++){
    g.fillStyle = ['#DDB98A','#D6AF7E','#E1BF92','#D9B484'][p]; g.fillRect(0,p*ph,w,ph);
    for (let i=0;i<46;i++){ const y=p*ph+rnd()*ph, a=rnd()*5; g.strokeStyle=`rgba(140,88,44,${.05+rnd()*.13})`; g.lineWidth=.6+rnd()*1.8; g.beginPath(); g.moveTo(0,y); g.bezierCurveTo(w*.3,y+a,w*.6,y-a,w,y); g.stroke(); }
    g.fillStyle='rgba(110,66,32,.4)'; g.fillRect(0,p*ph,w,2);
  }
}

function hasWebGL(){
  const gl = document.createElement('canvas').getContext('webgl2');
  gl?.getExtension('WEBGL_lose_context')?.loseContext();
  return Boolean(gl);
}

async function startHero(hero, signal){
  // Không dựng 3D thì tranh tĩnh .hero-fallback vẫn ở nguyên đó
  if (new URLSearchParams(location.search).has('no3d') || !hasWebGL()) return;
  let renderer, scene;
  const release = () => {
    if (!renderer) return;
    scene?.traverse(o => {
      o.geometry?.dispose();
      if (o.material){ for (const v of Object.values(o.material)) if (v?.isTexture) v.dispose(); o.material.dispose(); }
      if (o.isLight) o.dispose();
    });
    renderer.domElement.remove(); renderer.dispose(); renderer.forceContextLoss(); renderer = scene = null;
  };
  try {
    const [THREE, {RoundedBoxGeometry}] = await Promise.all([import('three'), import('three/addons/geometries/RoundedBoxGeometry.js')]);
    // Chữ trên sách và thẻ vẽ bằng canvas nên phải chờ font
    await Promise.race([Promise.all([document.fonts.load('700 40px "Bricolage Grotesque"','ỗữặ'), document.fonts.load('500 24px "Be Vietnam Pro"','ỗữặ')]), new Promise(r => setTimeout(r,2500))]);
    if (signal.aborted) return;   // đã rời trang trong lúc tải

    renderer = new THREE.WebGLRenderer({antialias:true, alpha:true, powerPreference:'low-power'});
    renderer.setPixelRatio(Math.min(devicePixelRatio, 1.75));
    renderer.shadowMap.enabled = true; renderer.shadowMap.type = THREE.PCFSoftShadowMap;
    scene = new THREE.Scene();
    buildDesk(THREE, RoundedBoxGeometry, renderer, scene, hero, signal);
    hero.classList.add('ready');
    signal.addEventListener('abort', release);
  } catch (err) {
    console.warn('Không dựng được cảnh 3D, dùng tranh tĩnh.', err);
    hero.classList.remove('ready'); release();
  }
}

function buildDesk(THREE, RoundedBoxGeometry, renderer, scene, hero, signal){
  const art = hero.querySelector('.hero-art'), app = document.getElementById('app');
  const canvas = renderer.domElement; art.append(canvas);
  const camera = new THREE.PerspectiveCamera(30, 1, .1, 60);
  const root = new THREE.Group(); scene.add(root);
  const mat = (color, o={}) => new THREE.MeshStandardMaterial({color, roughness:.78, ...o});
  const add = (geo, m, pos=[0,0,0], parent=root) => { const o = new THREE.Mesh(geo, m); o.position.set(...pos); o.castShadow = o.receiveShadow = true; parent.add(o); return o; };
  const paint = (w, h, draw) => { const c = document.createElement('canvas'); c.width=w; c.height=h; draw(c.getContext('2d'), w, h); const t = new THREE.CanvasTexture(c); t.colorSpace = THREE.SRGBColorSpace; t.anisotropy = 8; return t; };
  const wrap = (g, text, x, y, max, lh) => { let line=''; for (const w of text.split(' ')){ if (line && g.measureText(line+w).width > max){ g.fillText(line.trim(),x,y); y+=lh; line=''; } line += w+' '; } g.fillText(line.trim(),x,y); return y+lh; };
  let seed = 7; const rnd = () => (seed = seed*16807 % 2147483647) / 2147483647;

  /* Mặt bàn gỗ sồi sáng */
  const wood = paint(2048, 512, paintWood);
  const desk = new THREE.Mesh(new RoundedBoxGeometry(34,3,6.6,3,.09), mat('#ffffff',{map:wood, roughness:.62}));
  desk.position.set(0,-1.5,-.1); desk.receiveShadow = true; scene.add(desk);

  /* Chồng sách, gáy quay về phía người xem */
  const stack = new THREE.Group(); stack.position.set(2.35,0,-.95); root.add(stack);
  const pageMat = mat('#F3E6CD');
  let top = 0;
  [['Cơ sở dữ liệu','#3F6145',2.5,.4,.03],['Giải tích 1','#BC5830',2.25,.36,-.07],['Mạng máy tính','#DCA23A',2.4,.3,.05],['Triết học','#8E3B2C',2.0,.28,-.12]].forEach(([name,color,w,h,r]) => {
    const b = new THREE.Group(), d = 1.6, cover = mat(color,{roughness:.7}); b.position.y = top; b.rotation.y = r; stack.add(b);
    add(new RoundedBoxGeometry(w,.05,d,2,.02), cover, [0,.025,0], b);
    add(new RoundedBoxGeometry(w,.05,d,2,.02), cover, [0,h-.025,0], b);
    add(new THREE.BoxGeometry(w-.1,h-.1,d-.14), pageMat, [0,h/2,-.03], b);
    add(new RoundedBoxGeometry(w,h,.09,3,.04), cover, [0,h/2,d/2], b);
    const label = paint(1024, Math.round(1024*h/w), (g,W,H) => {
      g.fillStyle=color; g.fillRect(0,0,W,H); g.fillStyle='rgba(255,238,205,.75)'; [50,66,W-54,W-70].forEach(x=>g.fillRect(x,0,5,H));
      g.fillStyle='#FFF3DC'; g.font=`700 ${H*.5}px "Bricolage Grotesque"`; g.textAlign='center'; g.textBaseline='middle'; g.fillText(name,W/2,H*.53); });
    const s = add(new THREE.PlaneGeometry(w-.1,h-.06), mat('#fff',{map:label}), [0,h/2,d/2+.047], b); s.castShadow = false;
    top += h;
  });

  /* Sách mở: trang giữa lật theo vị trí chuột */
  const book = new THREE.Group(); book.position.set(-.75,0,.95); book.rotation.y = .16; root.add(book);
  const PW = 1.45, PD = 1.95;
  add(new RoundedBoxGeometry(PW*2+.16,.05,PD+.14,2,.02), mat('#A54A25'), [0,.025,0], book);
  const pageTex = (title, lines, mark) => paint(640, 860, (g,w,h) => {
    g.fillStyle='#FAF1DF'; g.fillRect(0,0,w,h); g.fillStyle='#8B3C1C'; g.font='700 42px "Bricolage Grotesque"'; g.fillText(title,60,100);
    g.font='500 25px "Be Vietnam Pro"'; let y=165;
    lines.forEach((t,i) => { if (i===mark){ g.fillStyle='#F5CF78'; g.fillRect(50,y-30,w-100,118); } g.fillStyle='#4A3D33'; y = wrap(g,t,60,y,w-125,40)+22; }); });
  const L = pageTex('Chương 3: Quang hợp',['Thực vật dùng ánh sáng để tạo ra chất hữu cơ từ nước và khí carbonic.','Quang hợp diễn ra ở lục lạp, nơi chứa diệp lục hấp thụ ánh sáng.','Pha sáng tạo ra ATP và NADPH cho pha tối.','Pha tối cố định CO₂ để tạo thành đường.'],1);
  const R = pageTex('Pha sáng và pha tối',['Pha sáng diễn ra ở màng thylakoid và cần ánh sáng trực tiếp.','Nước bị phân ly, giải phóng khí oxy ra môi trường.','Chu trình Calvin diễn ra ở chất nền stroma, dùng ATP và NADPH vừa tạo.'],2);
  const M = pageTex('Câu hỏi ôn tập',['Vì sao lá cây có màu xanh?','Khí oxy sinh ra từ phân tử nào?','So sánh vai trò của ATP và NADPH trong pha tối.','Điều gì xảy ra khi thiếu ánh sáng?'],-1);
  const half = (side, map) => {
    const g = new THREE.PlaneGeometry(PW,PD,22,1); g.rotateX(-Math.PI/2); const p = g.attributes.position;
    for (let i=0;i<p.count;i++){ const x=p.getX(i)+PW/2, u = THREE.MathUtils.clamp(side>0 ? x/PW : 1-x/PW, 0, 1); p.setX(i, side*u*PW); p.setY(i, .07+.19*Math.sin(Math.PI*Math.pow(u,.55))*(1-.3*u)+.02*(1-u)); }
    g.computeVertexNormals(); add(g, mat('#fff',{map,roughness:.95,side:THREE.DoubleSide}), [0,0,0], book);
    const edge = new THREE.PlaneGeometry(PW,1,22,1), e = edge.attributes.position;   // mép giấy phía người đọc
    for (let i=0;i<=22;i++){ const x=p.getX(i+23); e.setXYZ(i,x,p.getY(i+23),PD/2); e.setXYZ(i+23,x,.05,PD/2); }
    edge.computeVertexNormals(); add(edge, mat('#E6D3B1',{side:THREE.DoubleSide}), [0,0,0], book);
  };
  half(-1,L); half(1,R);
  const SEG = 22, leafGeo = new THREE.PlaneGeometry(PW,PD,SEG,1); leafGeo.rotateX(-Math.PI/2);
  const LB = L.clone(); LB.wrapS = THREE.RepeatWrapping; LB.repeat.x = -1; LB.needsUpdate = true;
  add(leafGeo, mat('#fff',{map:M,roughness:.95}), [0,0,0], book);
  add(leafGeo, mat('#fff',{map:LB,roughness:.95,side:THREE.BackSide}), [0,0,0], book).castShadow = false;
  function bendLeaf(theta){
    const p = leafGeo.attributes.position; let x=0, y=.1;
    for (let i=0;i<=SEG;i++){
      if (i){ const a = theta + .95*Math.cos(theta)*(.5-i/SEG); x += Math.cos(a)*PW/SEG; y += Math.sin(a)*PW/SEG; }
      p.setX(i,x); p.setY(i,y); p.setX(i+SEG+1,x); p.setY(i+SEG+1,y);
    }
    p.needsUpdate = true; leafGeo.computeVertexNormals(); leafGeo.computeBoundingSphere();
  }

  /* Cốc bút */
  const cup = new THREE.Group(); cup.position.set(-2.75,0,-1.35); root.add(cup);
  add(new THREE.CylinderGeometry(.36,.31,.86,32,1,true), mat('#6F9173',{side:THREE.DoubleSide,roughness:.5}), [0,.43,0], cup);
  add(new THREE.CylinderGeometry(.3,.3,.04,24), mat('#59785C'), [0,.03,0], cup);
  [['#C8643B',-.12,.16,.05],['#E3A93C',.1,-.2,.02],['#8E3B2C',.02,-.02,-.2]].forEach(([c,x,rz,rx]) => {
    const p = new THREE.Group(); p.position.set(x,.1,0); p.rotation.set(rx,0,rz); cup.add(p);
    add(new THREE.CylinderGeometry(.052,.052,1.25,6), mat(c), [0,.62,0], p); add(new THREE.ConeGeometry(.052,.16,6), mat('#EBCB9B'), [0,1.325,0], p); add(new THREE.ConeGeometry(.02,.06,6), mat('#3A2E26'), [0,1.38,0], p); });

  /* Đèn bàn: chụp đèn luôn hướng về điểm chuột */
  const brass = mat('#B98339',{metalness:.45,roughness:.38}), shadeMat = mat('#B4532B',{roughness:.42,side:THREE.DoubleSide});
  const lampX = 3.95, lampZ = -1.5;
  add(new THREE.CylinderGeometry(.5,.56,.11,40), shadeMat, [lampX,.055,lampZ]);
  const rod = (a,b) => { const A=new THREE.Vector3(...a), B=new THREE.Vector3(...b), m=add(new THREE.CylinderGeometry(.045,.045,A.distanceTo(B),14), brass, A.clone().add(B).multiplyScalar(.5).toArray()); m.quaternion.setFromUnitVectors(new THREE.Vector3(0,1,0), B.sub(A).normalize()); };
  const elbow = [lampX+.42,2.0,lampZ-.1], headAt = [2.55,3.4,-1.0];
  rod([lampX,.1,lampZ],elbow); rod(elbow,headAt);
  add(new THREE.SphereGeometry(.1,20,14), brass, elbow); add(new THREE.SphereGeometry(.1,20,14), brass, headAt);
  const head = new THREE.Group(); head.position.set(...headAt); root.add(head);
  add(new THREE.CylinderGeometry(.15,.5,.62,40,1,true), shadeMat, [0,-.3,0], head);
  add(new THREE.CylinderGeometry(.15,.15,.12,28), shadeMat, [0,.04,0], head);
  const bulb = add(new THREE.SphereGeometry(.19,24,16), new THREE.MeshBasicMaterial({color:'#FFE9AE'}), [0,-.43,0], head); bulb.castShadow = false;
  const spot = new THREE.SpotLight('#FFD294', 62, 16, .66, .9, 1.6);
  spot.position.set(0,-.3,0); spot.castShadow = true; spot.shadow.mapSize.set(1024,1024); spot.shadow.bias = -.0006; spot.shadow.normalBias = .02; spot.shadow.radius = 5; spot.shadow.camera.near = .6;
  head.add(spot); root.add(spot.target);

  scene.add(new THREE.HemisphereLight('#FFF6E6','#D8A874',2.1));
  const day = new THREE.DirectionalLight('#FFF0DA',1.25); day.position.set(-5,6,7); scene.add(day);

  /* Thẻ học lơ lửng, bấm để lật */
  const CW = 1.5, CH = 1, shape = new THREE.Shape(), r=.1, X=CW/2, Y=CH/2;
  shape.moveTo(-X+r,-Y); shape.lineTo(X-r,-Y); shape.quadraticCurveTo(X,-Y,X,-Y+r); shape.lineTo(X,Y-r); shape.quadraticCurveTo(X,Y,X-r,Y); shape.lineTo(-X+r,Y); shape.quadraticCurveTo(-X,Y,-X,Y-r); shape.lineTo(-X,-Y+r); shape.quadraticCurveTo(-X,-Y,-X+r,-Y);
  const faceGeo = new THREE.ShapeGeometry(shape,8), uv = faceGeo.attributes.uv; for (let i=0;i<uv.count;i++) uv.setXY(i,uv.getX(i)/CW+.5,uv.getY(i)/CH+.5);
  const bodyGeo = new THREE.ExtrudeGeometry(shape,{depth:.035,bevelEnabled:false,curveSegments:8}); bodyGeo.translate(0,0,-.0175);
  const faceTex = (text,bg,fg,size) => paint(768,512,(g,w,h) => { g.fillStyle=bg; g.fillRect(0,0,w,h); g.fillStyle=fg; g.font=`700 ${size}px "Bricolage Grotesque"`; g.textAlign='center'; g.textBaseline='middle';
    const lines=text.split('\n'), lh=size*1.35; lines.forEach((t,i)=>g.fillText(t,w/2,h/2+(i-(lines.length-1)/2)*lh)); });
  const cards = [
    ['Quang hợp\nở đâu?','Lục lạp','#FBF4E6','#2B2420','#3F6145',[-2.1,2.55,-.5],.1],
    ['∫ x·eˣ dx','(x − 1)·eˣ + C','#F6D283','#3D2B0A','#A54A25',[-.25,3.2,-1.15],-.06],
    ['Tầng 3 của\nmô hình OSI?','Tầng mạng','#E0EAD9','#25382A','#8E3B2C',[.85,2.1,-.35],-.1]
  ].map(([q,a,bg,fg,back,pos,rz],i) => {
    const g = new THREE.Group(); g.position.set(...pos); g.rotation.z = rz; root.add(g);
    add(bodyGeo, mat('#E2D0B4'), [0,0,0], g);
    g.children[0].castShadow = false;
    const lit = map => mat('#fff',{map, roughness:.85, emissive:'#fff', emissiveMap:map, emissiveIntensity:.3});
    const f = add(faceGeo, lit(faceTex(q,bg,fg,104)), [0,0,.019], g), b = add(faceGeo, lit(faceTex(a,back,'#FFF5E2',100)), [0,0,-.019], g); b.rotation.y = Math.PI; f.castShadow = b.castShadow = false;
    return {g, pos, rz, phase:i*2.1, flip:0, flipTo:0, lift:0};
  });

  /* Tương tác */
  const aim = {x:-.1,y:-.2}, now = {x:-.1,y:-.2}; let hover = null, inside = false;
  const ray = new THREE.Raycaster(), ndc = new THREE.Vector2(9,9);
  const track = e => { const b = canvas.getBoundingClientRect(); ndc.set((e.clientX-b.left)/b.width*2-1, -((e.clientY-b.top)/b.height*2-1)); };
  hero.addEventListener('pointermove', e => { track(e); inside = e.target === canvas; if (!motionQuery.matches){ aim.x = THREE.MathUtils.clamp(ndc.x,-1,1); aim.y = THREE.MathUtils.clamp(ndc.y,-1,1); } }, {passive:true, signal});
  hero.addEventListener('pointerleave', () => { aim.x=-.1; aim.y=-.2; inside = false; }, {signal});
  const pick = () => { ray.setFromCamera(ndc,camera); const hit = ray.intersectObjects(cards.map(c=>c.g),true)[0]; return hit && cards.find(c => c.g === hit.object.parent); };
  canvas.addEventListener('click', e => { track(e); const c = pick(); if (c){ c.flipTo += Math.PI; if (motionQuery.matches){ c.flip = c.flipTo; frame(0); } } }, {signal});

  const LOOK = 1.95; let wide = true, camZ = 12, shift = 3;
  function resize(){
    const w = art.clientWidth, h = art.clientHeight; if (!w || !h) return;
    renderer.setSize(w,h,false); camera.aspect = w/h; wide = innerWidth > 860;
    const t = Math.tan(THREE.MathUtils.degToRad(15));
    // đủ xa để cả cụm vật thể lọt khung: ~57% bề ngang trên desktop, cả khung trên điện thoại
    camZ = wide ? Math.max(12.2, 7.7/(.57*2*t*camera.aspect)) : Math.max(10.5, 8.3/(2*t*camera.aspect));
    shift = wide ? t*camZ*camera.aspect*.41 : -.45;
    camera.clearViewOffset(); camera.position.set(0,3.35,camZ); camera.lookAt(0,LOOK,0); camera.updateProjectionMatrix(); camera.updateMatrixWorld();
    const edgeY = (1-new THREE.Vector3(0,-.5,3.2).project(camera).y)/2*h;        // mép dưới mặt bàn, tính bằng px
    camera.setViewOffset(w,h,0,edgeY-h+(wide?-14:26),w,h);
    if (motionQuery.matches) frame(0);
  }
  const down = new THREE.Vector3(0,-1,0), dir = new THREE.Vector3(); let time = 0;
  function frame(dt){
    const still = motionQuery.matches, k = still ? 1 : 1-Math.exp(-dt*4.5);   // quán tính không phụ thuộc tốc độ khung hình
    if (!still) time += dt;
    now.x += (aim.x-now.x)*k; now.y += (aim.y-now.y)*k;
    const lx = wide ? now.x*1.6-.75 : now.x;                                    // gốc -0.75 là giữa cụm vật thể
    camera.position.set(now.x*.55, 3.35+now.y*.3, camZ); camera.lookAt(0, LOOK, 0);
    root.position.x = shift; root.rotation.y = -now.x*.07;
    spot.target.position.set(THREE.MathUtils.clamp(lx*2.6,-3.4,2.2), .1, THREE.MathUtils.clamp(.5-now.y*1.6,-1,1.9));
    dir.copy(spot.target.position).sub(head.position).normalize(); head.quaternion.setFromUnitVectors(down,dir);
    // đèn là con của chụp nên vị trí tự đi theo; target nằm trong root
    bendLeaf(THREE.MathUtils.clamp(Math.PI/2 - now.x*1.15 + (still?0:Math.sin(time*.9)*.04), .42, Math.PI-.42));
    hero.style.setProperty('--glow-x', `${70+now.x*9}%`);
    if (!still){ const h = inside ? pick() : null; if (h !== hover){ hover = h; canvas.style.cursor = h ? 'pointer' : ''; } }
    cards.forEach(c => {
      c.flip += (c.flipTo-c.flip)*(still?1:1-Math.exp(-dt*6)); c.lift += ((c===hover?1:0)-c.lift)*k;
      const bob = still ? 0 : Math.sin(time*.9+c.phase)*.06, depth = 1+c.phase*.16;
      c.g.position.set(c.pos[0]+now.x*.14*depth, c.pos[1]+bob+now.y*.09*depth+c.lift*.08, c.pos[2]+c.lift*.35);
      c.g.rotation.set(-now.y*.22, c.flip+now.x*.34, c.rz*(1-c.lift));
    });
    renderer.render(scene,camera);
  }

  /* Chỉ vẽ khi nhìn thấy; tự hạ chất lượng nếu máy đuối */
  let raf = 0, last = 0, seen = false, slow = 0, count = 0, quality = 0;
  function tick(t){
    raf = requestAnimationFrame(tick); const gap = (t-last)/1000; last = t; frame(Math.min(gap,.05));
    if (quality < 2 && gap < .5 && ++count > 30){ slow += gap > .026; if (count === 120){ if (slow > 45){ quality++; if (quality === 1) renderer.setPixelRatio(1); else { renderer.shadowMap.autoUpdate = false; } resize(); } slow = 0; count = 0; } }
  }
  const covered = () => app.inert;   // hộp thoại đang che trang thì không cần vẽ
  function sync(){ const run = seen && !covered() && !document.hidden && !motionQuery.matches; if (run && !raf){ last = performance.now(); raf = requestAnimationFrame(tick); } if (!run && raf){ cancelAnimationFrame(raf); raf = 0; } }
  const sized = new ResizeObserver(resize); sized.observe(art);
  const visible = new IntersectionObserver(([e]) => { seen = e.isIntersecting; sync(); }); visible.observe(hero);
  const dialog = new MutationObserver(sync); dialog.observe(app, {attributeFilter:['inert']});
  signal.addEventListener('abort', () => { cancelAnimationFrame(raf); raf = 0; sized.disconnect(); visible.disconnect(); dialog.disconnect(); });
  document.addEventListener('visibilitychange', sync, {signal});
  motionQuery.addEventListener('change', () => { aim.x=-.1; aim.y=-.2; sync(); frame(0); }, {signal});
  canvas.addEventListener('webglcontextlost', () => { hero.classList.remove('ready'); seen = false; sync(); }, {signal});

  resize(); frame(0);
}
