// SSA-FE-LR-V1
import { api, ENDPOINT_CATALOG } from './api.js';
import { state, saveAuth, saveUi, logoutLocal, isAuthed } from './state.js';
import { esc, fmtDate, fmtBytes, toast, modal, closeModal, button, badge, label, brand, emptyState, skeletonCards, setBusy, icon, revealElements, initTilt } from './ui.js';

const nav = [
  ['/', 'home', 'Tổng quan'], ['subjects','book','Môn học'], ['documents','file','Tài liệu'], ['chat','chat','AI Chat'],
  ['quizzes','quiz','Quiz'], ['flashcards','cards','Flashcards'], ['study-plans','plan','Kế hoạch'], ['analytics','chart','Phân tích'],
  ['community','globe','Cộng đồng'], ['exports','download','Xuất file'], ['notifications','bell','Thông báo'], ['profile','user','Hồ sơ']
];

function routeTo(path){ location.hash = `#${path.startsWith('/')?path:`/${path}`}`; }
function pageHeader(kicker,title,desc,actions=''){ return `<section class="page-heading reveal"><div>${kicker?`<span class="eyebrow">${esc(kicker)}</span>`:''}<h1>${title}</h1><p>${esc(desc)}</p></div>${actions?`<div class="heading-actions">${actions}</div>`:''}</section>`; }
function surface(inner, cls=''){ return `<div class="surface ${cls}">${inner}</div>`; }
function statusTone(status=''){ const s=String(status).toUpperCase(); if(['READY','ACTIVE','PUBLISHED','COMPLETED','STRONG','SUCCEEDED'].includes(s))return'success'; if(['FAILED','WEAK','REMOVED'].includes(s))return'danger'; if(['PROCESSING','RUNNING','DEVELOPING','IN_PROGRESS'].includes(s))return'warning'; return'neutral'; }
// Môn chưa chọn màu thì dùng màu đất nung. #b8ff5a là mặc định cũ mà form từng tự điền, nên cũng coi như chưa chọn.
const DEFAULT_SUBJECT_COLOR='#C8643B';
function subjectColor(s){ const c=String(s?.color_hex||''); return /^#[0-9a-f]{6}$/i.test(c)&&c.toLowerCase()!=='#b8ff5a'?c:DEFAULT_SUBJECT_COLOR; }
// Màu chữ trên nền màu môn học: nền sáng thì chữ nâu, nền đậm thì chữ kem
function inkOn(hex){ const [r,g,b]=[1,3,5].map(i=>{const x=parseInt(hex.slice(i,i+2),16)/255; return x<=.04045?x/12.92:((x+.055)/1.055)**2.4;}); return .2126*r+.7152*g+.0722*b>.36?'#3A2A1E':'#FFF3DC'; }
function selectedSubject(){ return Number(state.ui.selectedSubjectId) || null; }
async function getSubjects(){ const r=await api.listSubjects({limit:100,offset:0}); return r.items||[]; }
async function subjectSelect(name='subject_id', value=selectedSubject(), allowNone=true){ const subjects=await getSubjects(); return `<select name="${name}" class="input"><option value="">${allowNone?'Không gắn môn học':'Chọn môn học'}</option>${subjects.map(s=>`<option value="${s.id}" ${Number(value)===s.id?'selected':''}>${esc(s.name)}</option>`).join('')}</select>`; }
function formDataObject(form){ return Object.fromEntries(new FormData(form).entries()); }

function avatarMarkup(user, cls='avatar') {
  const name = String(user?.full_name || 'Sinh viên');
  const initial = esc((name[0] || 'S').toUpperCase());
  const rawUrl = String(user?.avatar_url || '').trim();
  if (!rawUrl) return `<div class="${cls}"><span>${initial}</span></div>`;
  const url = esc(rawUrl);
  return `<div class="${cls} has-image"><img src="${url}" alt="${esc(name)}" loading="lazy" referrerpolicy="no-referrer" onerror="this.parentElement.classList.remove('has-image');this.remove()"><span>${initial}</span></div>`;
}

// topAction: nút riêng của trang đặt trên thanh đầu trang; cls: class thêm cho .content
export function shell(content, route='/', {publicPage=false, topAction='', cls=''}={}){
  if(publicPage) return content;
  const user=state.auth?.user;
  const collapseLabel=state.ui.sidebarCollapsed?'Mở rộng thanh bên':'Thu gọn thanh bên';
  return `<div class="app-shell ${state.ui.sidebarCollapsed?'sidebar-collapsed':''}">
    <aside class="sidebar ${state.ui.sidebarOpen?'open':''}" id="sidebar" aria-label="Điều hướng chính">
      <div class="sidebar-header">${brand()}<button class="icon-btn" data-sidebar-collapse title="${collapseLabel}" aria-label="${collapseLabel}">${icon('menu')}</button></div>
      <nav class="sidebar-scroll">${nav.map(([path,ic,label])=>{const active=path==='/'?route==='/':route.startsWith('/'+path); return `<a href="#/${path==='/'?'':path}" title="${esc(label)}" class="nav-link ${active?'active':''}" ${active?'aria-current="page"':''}>${icon(ic)}<span class="nav-label">${label}</span></a>`;}).join('')}</nav>
      <div class="sidebar-user">${avatarMarkup(user,'avatar')}<div class="user-copy"><strong>${esc(user?.full_name||'Sinh viên')}</strong><small>${esc(user?.email||'')}</small></div><button class="icon-btn" data-logout title="Đăng xuất" aria-label="Đăng xuất">${icon('out')}</button></div>
    </aside>
    <div class="mobile-scrim ${state.ui.sidebarOpen?'show':''}" data-sidebar-close></div>
    <main class="main"><header class="topbar"><button class="icon-btn menu-btn" data-sidebar-toggle title="Mở menu" aria-label="Mở menu" aria-controls="sidebar" aria-expanded="${Boolean(state.ui.sidebarOpen)}">${icon('menu')}</button><div class="topbar-status"><span class="pulse-dot"></span><span data-health-text>Đang kết nối…</span></div><div class="topbar-actions">${topAction}<button class="icon-btn" data-go-notifications title="Thông báo" aria-label="Thông báo">${icon('bell')}<span class="notif-dot" data-notif-dot></span></button>${avatarMarkup(user,'mini-avatar')}</div></header><div class="content ${cls}">${content}</div></main>
  </div>`;
}

// Tranh tĩnh cùng bố cục với cảnh 3D: hiện trong lúc tải, khi không có WebGL hoặc mở bằng ?no3d
const HERO_ART=`<svg class="hero-fallback" viewBox="0 0 1440 800" preserveAspectRatio="xMaxYMax slice">
        <path d="M0 640h1440v160H0z" fill="#D9B07C"/><path d="M0 640h1440v8H0zM0 700h1440v2H0z" fill="#C4965F" opacity=".6"/>
        <path d="M1130 290 870 650h420z" fill="#FBD98B" opacity=".4"/>
        <g><rect x="1120" y="604" width="230" height="38" rx="5" fill="#3C5A40"/><rect x="1136" y="568" width="206" height="36" rx="5" fill="#C8643B"/><rect x="1124" y="536" width="214" height="32" rx="5" fill="#E3A93C"/></g>
        <path d="M860 634c60-34 120-28 150 0 30-28 90-34 150 0v18H860z" fill="#FBF3E2" stroke="#C8643B" stroke-width="5"/>
        <g fill="none" stroke="#8A5A36" stroke-width="10" stroke-linecap="round"><path d="M1240 536V400l-90-110"/></g><path d="m1090 320 50-62 56 44-58 60z" fill="#A54A25"/>
        <rect x="810" y="380" width="170" height="110" rx="12" fill="#FBF7F1" stroke="#DFD0BD" transform="rotate(-7 895 435)"/>
      </svg>`;

// Mỗi tính năng: [đồ vật minh họa trên bàn, tên, mô tả]
const LANDING_FEATURES=[
 [`<div class="paper desk-answer"><p class="q">Quang hợp diễn ra ở đâu?</p><p>Ở <mark>lục lạp</mark>, nơi chứa diệp lục hấp thụ ánh sáng.</p><p class="src">${icon('file')}Sinh học 11, trang 24</p></div>`,
  'Hỏi đáp có trích dẫn','Hỏi chỗ chưa hiểu và nhận câu trả lời lấy từ tài liệu của bạn, kèm nguồn để mở ra đối chiếu.'],
 [`<div class="paper desk-quiz"><p class="q">Pha tối diễn ra ở đâu?</p><ul><li>A. Màng thylakoid</li><li class="right">B. Chất nền stroma${icon('check')}</li><li>C. Ti thể</li></ul></div>`,
  'Quiz từ tài liệu','Tạo câu hỏi trắc nghiệm cho cả bài, cho phần hay sai hoặc phần đến hạn ôn. Làm xong có điểm và lời giải thích.'],
 [`<div class="desk-cards"><p class="back">Lục lạp</p><p class="front">Quang hợp diễn ra ở bào quan nào?</p></div>`,
  'Flashcard nhắc đúng lúc','Lật thẻ rồi tự chấm mức nhớ. Thẻ khó quay lại sớm, thẻ dễ lâu hơn mới gặp lại.'],
 [`<div class="desk-notes"><p>Thứ hai<b>Đọc chương 3</b>30 phút</p><p>Thứ ba<b>Làm quiz pha sáng</b>20 phút</p><p>Thứ tư<b>Ôn 12 thẻ</b>15 phút</p></div>`,
  'Kế hoạch và tiến độ','Nhập ngày thi và số phút học mỗi ngày để có lịch ôn. Trang Phân tích cho biết chủ đề nào còn yếu.'],
];
const LANDING_STEPS=[
 ['Tải tài liệu lên','Nhận PDF, Word và tệp văn bản. Bản scan tiếng Việt cũng đọc được.'],
 ['Hỏi chỗ chưa hiểu','Chọn tài liệu, đặt câu hỏi rồi xem lại nguồn của câu trả lời.'],
 ['Làm quiz, lật thẻ','Tạo câu hỏi và flashcard từ đúng phần đang học.'],
 ['Ôn theo lịch','Mỗi ngày mở ra là thấy việc cần làm và thẻ đến hạn.'],
];
const LANDING_TECH=[
 ['Đọc tài liệu','Tách chữ từ PDF và Word. Với bản scan, Tesseract nhận dạng chữ tiếng Việt.'],
 ['Tìm đúng đoạn','PostgreSQL và pgvector tìm những đoạn gần nghĩa nhất với câu hỏi.'],
 ['Soạn câu trả lời','Mô hình Qwen3 chạy bằng Ollama viết câu trả lời và câu hỏi quiz từ các đoạn đó.'],
 ['Xếp lịch ôn','Lặp lại ngắt quãng: ngày gặp lại của từng thẻ thay đổi theo mức nhớ bạn chấm.'],
 ['Học ở đâu cũng được','Trang web và ứng dụng Android dùng chung một tài khoản.'],
];

export function landing(){
 return `<div class="landing">
  <section class="hero" aria-labelledby="hero-title">
    <div class="hero-art" aria-hidden="true">${HERO_ART}</div>
    <header class="landing-nav">${brand()}<nav aria-label="Các phần của trang"><a href="#features">Tính năng</a><a href="#workflow">Quy trình</a><a href="#tech">Công nghệ</a></nav><div class="landing-actions">${button('Đăng nhập',{variant:'ghost',attrs:'data-open-login'})}${button('Bắt đầu học',{variant:'soft',attrs:'data-open-register'})}</div></header>
    <div class="hero-body"><div class="hero-copy">
      <h1 id="hero-title">Tải tài liệu lên, bắt đầu ôn ngay</h1>
      <p>Smart Study đọc giáo trình của bạn, trả lời câu hỏi kèm trích dẫn, soạn quiz và flashcard, rồi nhắc ôn đúng lúc bạn sắp quên.</p>
      <div class="hero-cta">${button('Bắt đầu học',{cls:'btn-lg',attrs:'data-open-register'})}<a class="btn btn-soft btn-lg" href="#workflow">Xem cách hoạt động</a></div>
    </div></div>
    <p class="hero-hint" aria-hidden="true">Di chuột để rọi đèn, bấm vào thẻ để lật</p>
  </section>
  <main>
  <section id="features" class="land-desk"><div class="land-wrap">
    <div class="land-head"><h2>Tính năng</h2><p>Bốn việc Smart Study làm từ chính tài liệu bạn tải lên.</p></div>
    <div class="feats">${LANDING_FEATURES.map(([art,title,text])=>`<article class="feat"><div class="feat-art" aria-hidden="true">${art}</div><div><h3>${title}</h3><p>${text}</p></div></article>`).join('')}</div>
    <p class="feats-more">Ngoài ra bạn có thể chia sẻ quiz và bộ thẻ với cộng đồng, xuất ra PDF hoặc Word để in, và giữ chuỗi ngày học.</p>
  </div></section>
  <section id="workflow" class="land-wrap land-section">
    <div class="land-head"><h2>Quy trình</h2><p>Từ lúc có tài liệu đến ngày thi.</p></div>
    <ol class="ruler-steps">${LANDING_STEPS.map(([title,text])=>`<li><h3>${title}</h3><p>${text}</p></li>`).join('')}</ol>
  </section>
  <section id="tech" class="land-wrap land-section land-tech">
    <div class="land-head"><h2>Công nghệ</h2><p>Những gì diễn ra phía sau khi bạn tải một tài liệu lên và đặt câu hỏi.</p></div>
    <dl class="paper tech-card">${LANDING_TECH.map(([name,text])=>`<div><dt>${name}</dt><dd>${text}</dd></div>`).join('')}</dl>
  </section>
  <section class="land-desk land-cta"><div class="paper pad"><h2>Thử với một tài liệu của bạn</h2><p>Tạo tài khoản bằng email, tải giáo trình lên và đặt câu hỏi đầu tiên.</p><div class="hero-cta">${button('Tạo tài khoản',{cls:'btn-lg',attrs:'data-open-register'})}</div></div></section>
  </main>
  <footer><div class="land-wrap">${brand()}<nav aria-label="Liên kết cuối trang"><a href="https://github.com/Jikade/smart-study-assistant-backend" target="_blank" rel="noopener">Mã nguồn trên GitHub</a></nav></div></footer>
 </div>`;
}

function authField(name,label,attrs,{hint='',after=''}={}){
 return `<div class="field"><label for="auth-${name}">${label}</label><div class="field-box"><input class="input" id="auth-${name}" name="${name}" required aria-describedby="auth-${name}-msg" ${attrs}>${after}</div><p class="field-msg" id="auth-${name}-msg" data-hint="${esc(hint)}">${esc(hint)}</p></div>`;
}

// Kiểm tra và báo lỗi từng ô nằm ở submitAuth() trong app.js, nên form tắt bong bóng lỗi của trình duyệt
export function authModal(mode='login',{email=''}={}){
 const isLogin=mode==='login';
 const root=modal({ title:isLogin?'Đăng nhập':'Tạo tài khoản', cls:'modal-auth', body:`<form id="auth-form" class="stack-form" data-mode="${mode}" novalidate>
   <p class="auth-lead">${isLogin?'Mở lại bàn học của bạn.':'Điền ba ô dưới đây là dùng được ngay.'}</p>
   <div class="form-error" data-form-error role="alert" hidden></div>
   ${isLogin?'':authField('full_name','Họ và tên','minlength="2" maxlength="150" autocomplete="name" placeholder="Nguyễn Văn A"')}
   ${authField('email','Email',`type="email" autocomplete="email" autocapitalize="none" spellcheck="false" placeholder="ten@truong.edu.vn" value="${esc(email)}"`)}
   ${authField('password','Mật khẩu',`type="password" maxlength="128" autocomplete="${isLogin?'current-password':'new-password'}" ${isLogin?'':'minlength="8"'}`,{hint:isLogin?'':'Ít nhất 8 ký tự',after:'<button type="button" class="peek" data-toggle-password aria-controls="auth-password" aria-label="Hiện mật khẩu">Hiện</button>'})}
   <button class="btn btn-primary btn-lg btn-block" type="submit">${isLogin?'Đăng nhập':'Tạo tài khoản'}</button>
   <p class="form-switch">${isLogin?'Chưa có tài khoản? <button type="button" data-switch-register>Đăng ký</button>':'Đã có tài khoản? <button type="button" data-switch-login>Đăng nhập</button>'}</p>
  </form>` });
 // Máy cảm ứng thì không tự focus, tránh bàn phím bật lên che hộp
 if(matchMedia('(pointer: fine)').matches) [...root.querySelectorAll('.input')].find(i=>!i.value)?.focus();
}

/* ── Tổng quan ──
   Giấy note và sách là nút thật; dashboard-scene.js vẽ bản 3D của chúng lên canvas chung trong .stage. */
const pad2=n=>String(n).padStart(2,'0');
export const isoDay=(d=new Date())=>`${d.getFullYear()}-${pad2(d.getMonth()+1)}-${pad2(d.getDate())}`;
const span=m=>[m>=60&&`${Math.floor(m/60)} giờ`,m%60&&`${m%60} phút`].filter(Boolean).join(' ')||'0 phút';
const cut=(v,max)=>{ if(v.length<=max) return v; const part=v.slice(0,max-1), sp=part.lastIndexOf(' '); return `${(sp>max*.6?part.slice(0,sp):part).trimEnd()}…`; };

// Mô tả nhiệm vụ STUDY: "Tài liệu: <tên file>", có thể kèm " · Ưu tiên <điểm>/100 · <lý do>" (study_plan_service.py).
const sourceLine=task=>/^\s*Tài liệu:\s*(\S.*?)(?:\s+·\s+(Ưu tiên \d+\/100 · .*?))?\s*$/.exec((task.description||'').normalize('NFC'));
/* Dòng đầu tờ note. STUDY: tên tài liệu trong mô tả "Tài liệu: <tên file>" (study_plan_service.py).
   REVIEW hoặc mô tả khác dạng: tên môn của kế hoạch, không có thì "Ôn tập tổng hợp". Không bao giờ trống. */
function taskSource(task,subjectName){
  const file=task.task_type==='STUDY'&&sourceLine(task)?.[1];
  if(file){
    let name=file.replace(/\.(pdf|docx|pptx|txt|md)$/i,'').replace(/_+/g,' ');
    if(!/\s/.test(name.trim())) name=name.replace(/-+/g,' ');
    name=name.replace(/\s+/g,' ').trim();
    if(/[\p{L}\p{N}]/u.test(name)) return {source:cut(name,38),tip:file};
  }
  return {source:cut(subjectName?.trim()||'Ôn tập tổng hợp',38),tip:''};
}
// Mục không có tên được backend đặt là "Section <số>". Chỉ đổi khi cả tiêu đề khớp đúng mẫu.
const taskTitle=v=>String(v??'').replace(/^(Học: )?Section (\d+)$/,'$1Phần $2');

// Chỉ gọi getStudyPlan một lần, cho kế hoạch ACTIVE mới nhất (backend đã xếp mới nhất trước).
// Không có kế hoạch hoặc gọi lỗi thì trả về mảng rỗng, trang vẫn hiện bình thường.
async function loadTodayTasks(plans,subjects){
  const active=plans.find(p=>p.status==='ACTIVE');
  if(!active) return [];
  try{
    const plan=await api.getStudyPlan(active.id), subjectName=subjects.find(s=>s.id===plan.subject_id)?.name, today=isoDay();
    return plan.tasks.filter(t=>t.task_date===today&&t.status!=='SKIPPED')
      .sort((a,b)=>(a.task_type==='REVIEW')-(b.task_type==='REVIEW'))      // REVIEW có sort_order 0 nên backend có thể trả về đầu tiên
      .sort((a,b)=>(a.status==='COMPLETED')-(b.status==='COMPLETED'))      // việc chưa xong đứng trước
      .map(t=>({planId:plan.id,title:taskTitle(t.title),min:Number(t.estimated_minutes)||0,done:t.status==='COMPLETED',doing:t.status==='IN_PROGRESS',...taskSource(t,subjectName)}))
      .map(t=>({...t,foot:t.done?'Đã xong':span(t.min)}));
  }catch(err){ console.warn('Không tải được kế hoạch học.',err); return []; }
}

const NOTE_PAPERS=['--note-honey','--note-cream','--note-sage','--note-peach'];
const BOOK_HEIGHTS=[232,214,240,206,224];
const tipAttr=t=>t.tip?`title="${esc(t.tip)}"`:'';

// Tranh tĩnh cùng bố cục với cảnh 3D: hiện trong lúc tải, khi không có WebGL hoặc mở bằng ?no3d
const stripArt=gami=>`<svg class="strip-art" viewBox="0 0 1200 280" preserveAspectRatio="xMaxYMax slice" aria-hidden="true">
  <path d="M-900 96h2100v160H-900z" fill="#DDB98A"/><path d="M-900 148h2100v2H-900zM-900 202h2100v2H-900z" fill="#B98A55" opacity=".5"/><path d="M-900 256h2100v24H-900z" fill="#B98A55"/>
  <ellipse cx="820" cy="186" rx="190" ry="54" fill="#FFE3A0" opacity=".6"/>
  <ellipse cx="872" cy="128" rx="40" ry="13" fill="#A54A25"/><path d="M872 124 912 52 812 24" fill="none" stroke="#9A6B34" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"/><path d="m800 12 28 8 6 46-62-18z" fill="#B4532B"/><ellipse cx="801" cy="57" rx="17" ry="8" fill="#FFE9AE" transform="rotate(16 801 57)"/>
  <path d="m946 92h104l8 100H938z" fill="#FBF4E6"/><path d="m946 92h104l2 24H944z" fill="#A54A25"/><g font-family="Bricolage Grotesque,sans-serif" font-weight="700" text-anchor="middle"><text x="998" y="160" font-size="42" fill="#2B2420">${gami.streak}</text><text x="998" y="180" font-size="13" fill="#65584D">ngày liên tiếp</text></g>
  <path d="M1120 150c-4-40 4-70-2-112" fill="none" stroke="#59785C" stroke-width="5"/><g fill="#5F8463"><path d="M1120 128c-34 2-44-14-46-26 22-2 40 6 46 26zM1120 112c30 0 42-14 44-26-22-2-38 6-44 26zM1120 88c-28 0-38-12-40-24 20-2 34 6 40 24zM1120 70c24 0 34-10 36-22-18-2-30 6-36 22zM1118 46c-14-8-14-24-6-34 12 8 14 22 6 34z"/></g><path d="M1082 146h76l-9 60h-58z" fill="#BC5830"/><text x="1120" y="184" font-family="Bricolage Grotesque,sans-serif" font-weight="700" font-size="15" text-anchor="middle" fill="#FFF3DC">Cấp ${gami.level}</text>
</svg>`;

// Tập giấy "Hôm nay học gì". Nút chính: chưa có tài liệu thì là Tải tài liệu lên, có rồi thì là Mở kế hoạch học.
function todayCard(tasks,docsTotal){
  const left=tasks.filter(t=>!t.done), next=left[0], others=tasks.filter(t=>t!==next), more=others.length-4;
  const [title,desc]=next?[esc(next.title),`<span ${tipAttr(next)}>${esc(next.source)}</span>, ${next.foot}${next.doing?', đang làm dở':''}`]
    :tasks.length?['Xong hết việc hôm nay','Bạn có thể xem trước nhiệm vụ của ngày mai trong kế hoạch.']
    :['Chưa có nhiệm vụ hôm nay',docsTotal?'Mở kế hoạch học để chia tài liệu thành việc từng ngày.':'Tải tài liệu đầu tiên lên để tạo quiz, bộ thẻ và kế hoạch học từ đó.'];
  const planBtn=cls=>tasks.length?`<button class="btn btn-lg ${cls}" data-plan-id="${tasks[0].planId}">Mở kế hoạch học</button>`:`<a class="btn btn-lg ${cls}" href="#/study-plans">Mở kế hoạch học</a>`;
  const row=(t)=>`<li><button class="${t.done?'done':''}" data-plan-id="${t.planId}" ${tipAttr(t)}>${icon(t.done?'check':'circle')}<b>${esc(t.title)}</b><small>${t.foot}</small></button></li>`;
  return `<section class="today ${tasks.length<4?'calm':''}" aria-labelledby="today-h">
    <div class="today-head"><h2 id="today-h">Hôm nay học gì</h2>${tasks.length?`<span>Xong ${tasks.length-left.length} trên ${tasks.length}</span>`:''}</div>
    <h3>${title}</h3><p>${desc}</p>
    <div class="today-cta">${docsTotal?planBtn('btn-primary'):`${button('Tải tài liệu lên',{iconName:'plus',cls:'btn-lg',attrs:'data-quick-upload'})}${planBtn('btn-ghost')}`}</div>
    ${others.length?`<ul class="agenda">${others.slice(0,4).map(row).join('')}${more>0?`<li><button data-plan-id="${tasks[0].planId}">${icon('plan')}<b>Xem thêm ${more} nhiệm vụ</b></button></li>`:''}</ul>`:''}
  </section>`;
}

// Mặt bàn "Tiếp tục học": tối đa hai tài liệu, một quiz, một bộ thẻ gần nhất
function continueItems(docs,quizzes,decks){
  const sheet=(d,i)=>{
    const ready=d.status==='READY', widths=ready?[100,94,97,62,100,90,97,100,88,46]:[100,86,95,58];
    return `<article class="obj sheet sheet-${i+1} ${ready?'':'is-raw'}"><span class="kind">Tệp ${esc((d.file_extension||'tài liệu').replace('.','').toUpperCase())}</span><h3 title="${esc(d.original_name)}">${esc(d.original_name).replace(/([_-])(?=.)/g,'$1<wbr>')}</h3>${badge(d.status,statusTone(d.status))}
      <div class="lines" aria-hidden="true">${widths.map((w,k)=>`<i ${ready&&(k===2||k===3)?'class="hl"':''} style="--w:${w}%"></i>`).join('')}</div><button class="btn btn-ghost" data-doc-id="${d.id}">Mở tài liệu</button></article>`;
  };
  const bubbles=[1,3,0,2,2,-1,-1,-1].map(a=>`<span>${[0,1,2,3].map(i=>`<i ${i===a?'class="on"':''}></i>`).join('')}</span>`).join('');
  return [
    ...docs.map(sheet),
    ...quizzes.map(q=>`<article class="obj obj-quiz"><span class="kind">Quiz</span><h3>${esc(q.title)}</h3><p>${q.question_count} câu, độ khó ${esc(label(q.difficulty).toLowerCase())}</p><div class="bubbles" aria-hidden="true">${bubbles}</div><button class="btn btn-ghost" data-quiz-id="${q.id}">Làm quiz</button></article>`),
    ...decks.map(d=>`<article class="obj obj-deck"><i aria-hidden="true"></i><i aria-hidden="true"></i><i aria-hidden="true"></i><span class="kind">Bộ thẻ</span><h3>${esc(d.title)}</h3><p>${esc(label(d.generation_mode))}, ${d.status==='ACTIVE'?'sẵn sàng ôn':esc(label(d.status).toLowerCase())}</p><button class="btn btn-ghost" data-deck-id="${d.id}">Ôn bộ thẻ</button></article>`),
  ].join('');
}

export async function dashboard(){
  const [subjectPage,docPage,quizList,deckList,plans,gam,notifs]=await Promise.all([
    api.listSubjects({limit:100,offset:0}).catch(()=>({items:[],total:0})), api.listDocuments({limit:5,offset:0}).catch(()=>({items:[],total:0})), api.listQuizzes({limit:5}).catch(()=>[]), api.listDecks(5).catch(()=>[]), api.listStudyPlans().catch(()=>[]), api.gamification().catch(()=>null), api.notifications(true).catch(()=>[])
  ]);
  const allSubjects=subjectPage.items||[], subjectTotal=subjectPage.total??allSubjects.length, docsTotal=docPage.total??0, unread=notifs.length;
  const tasks=await loadTodayTasks(plans,allSubjects);
  const subjects=allSubjects.slice(0,6).map(s=>{const color=subjectColor(s); return {id:s.id,name:s.name,description:s.description,color,ink:inkOn(color)};});
  const docs=(docPage.items||[]).slice(0,2), quizzes=quizList.slice(0,1), decks=deckList.slice(0,1), hasItems=docs.length+quizzes.length+decks.length>0;
  const xp=Number(gam?.xp_total)||0, level=gam?.level_no??1;
  // Khớp add_xp của backend: cấp n bắt đầu từ 100·(n−1)² XP
  const levelStart=100*(level-1)**2, levelSize=100*level**2-levelStart, gained=Math.max(0,Math.min(levelSize,xp-levelStart));
  const gami={streak:gam?.current_streak??0,longest:gam?.longest_streak??0,level,progress:gained/levelSize};

  // Trên bàn tối đa 4 tờ note; không có nhiệm vụ thì còn một tờ báo trạng thái
  const papers=(tasks.length?tasks.slice(0,4):[{title:'Chưa có nhiệm vụ hôm nay',source:'Kế hoạch học',foot:'Mở kế hoạch',tip:''}]).map((t,i)=>({...t,paper:tasks.length?NOTE_PAPERS[i]:'--note-cream'}));
  const left=tasks.filter(t=>!t.done);
  const summary=left.length?`Còn ${left.length} nhiệm vụ, khoảng ${span(left.reduce((s,t)=>s+t.min,0))}.`:tasks.length?'Đã xong hết nhiệm vụ hôm nay.':'Chưa có nhiệm vụ hôm nay.';
  const noteHtml=(t,i)=>{
    const attrs=`class="note ${t.done?'done':''}" data-i="${i}" style="--c:var(${t.paper})" ${tipAttr(t)}`, body=`<span><i>${esc(t.source)}</i><b>${esc(t.title)}</b>${t.foot}</span>`;
    return `<li>${t.planId?`<button ${attrs} data-plan-id="${t.planId}">${body}</button>`:`<a ${attrs} href="#/study-plans">${body}</a>`}</li>`;
  };
  const xpRows=(gam?.recent_xp||[]).slice(0,4).map(x=>`<li><b>${x.amount<0?'':'+'}${x.amount} XP</b><span>${esc(x.description||'Hoạt động học tập')}</span></li>`).join('');

  const html=`<i class="dash-light" aria-hidden="true"></i>
  <div class="stage">
    <section class="strip" aria-label="Bàn học hôm nay">
      ${stripArt(gami)}
      <div class="dash-wrap strip-head"><h1>Tổng quan</h1><p>${summary}${unread?` ${unread} thông báo chưa đọc.`:''}</p></div>
      <ul class="notes" aria-label="Giấy note nhiệm vụ hôm nay">${papers.map(noteHtml).join('')}</ul>
      <p class="sr-only">Chuỗi học ${gami.streak} ngày liên tiếp. Cấp ${gami.level}, ${xp} XP.</p>
    </section>
    <div class="dash-wrap dash-row">
      ${todayCard(tasks,docsTotal)}
      <section class="shelf" aria-labelledby="shelf-h">
        <div class="shelf-head"><h2 id="shelf-h">Môn học</h2>${subjects.length?'<a class="dash-link" href="#/subjects">Xem tất cả</a>':''}</div>
        <div class="books">${subjects.map((s,i)=>`<button class="book" data-i="${i}" data-open-subject="${s.id}" style="--c:${s.color};--ink-on:${s.ink};--h:${BOOK_HEIGHTS[i%5]}px" aria-label="${esc(s.name)}. ${esc(s.description||'Chưa có mô tả')}"><span>${esc(s.name)}</span></button>`).join('')}</div>
        <div class="shelf-note">${subjects.length?`<span>${subjectTotal>subjects.length?`${subjects.length} trên ${subjectTotal} môn.`:`${subjectTotal} môn đang học.`} Bấm vào gáy sách để mở.</span>`:'<b>Giá sách còn trống</b><span>Vào trang Môn học để tạo môn đầu tiên.</span>'}</div>
      </section>
    </div>
  </div>
  <div class="bench">
    <i class="dash-light" aria-hidden="true"></i>
    <div class="dash-wrap bench-grid ${hasItems?`docs-${docs.length}`:'is-empty'}">
      <div class="bench-head"><h2>Tiếp tục học</h2></div>
      ${hasItems?continueItems(docs,quizzes,decks):'<div class="obj blank"><h3>Bàn còn trống</h3><p>Tài liệu, quiz và bộ thẻ bạn đang học dở sẽ nằm ở đây.</p></div>'}
      <section class="ledger" aria-labelledby="xp-h"><h2 id="xp-h">Nhịp học</h2><strong>${xp.toLocaleString('vi-VN')} XP</strong><p>Cấp ${gami.level}, còn ${(levelSize-gained).toLocaleString('vi-VN')} XP nữa lên cấp ${gami.level+1}</p>
        <div class="xp-ruler" style="--p:${gami.progress*100}%" role="img" aria-label="${gained} trên ${levelSize} XP tới cấp tiếp theo"></div>
        <p>${gami.longest?`Chuỗi ${gami.streak} ngày, dài nhất ${gami.longest} ngày`:'Học hôm nay để bắt đầu chuỗi ngày đầu tiên'}</p>
        <ul class="entries">${xpRows||'<li>Chưa có điểm XP nào</li>'}</ul></section>
    </div>
  </div>`;
  // Chưa có tài liệu thì nút tải lên đã nằm trong khối chính, không lặp lại trên thanh đầu trang
  const topAction=docsTotal?'<button class="btn btn-soft top-upload" data-quick-upload aria-label="Tải tài liệu lên">'+icon('plus')+'<span>Tải tài liệu lên</span></button>':'';
  return {html,topAction,scene:{papers,subjects,gami}};
}

/* ── Môn học: mỗi môn là một cuốn vở bọc bìa, thông tin nằm trên nhãn vở ── */
export async function subjectsView(){
  const r=await api.listSubjects({limit:100,offset:0});
  const create=button('Tạo môn học',{iconName:'plus',attrs:'data-create-subject'});
  return `${pageHeader('','Môn học','Gom tài liệu, quiz và kế hoạch học theo từng môn.',create)}${r.items.length
    ?`<ul class="notebooks">${r.items.map(notebook).join('')}</ul>`
    :`<div class="paper-empty">${emptyState('Chưa có môn học nào','Tạo môn đầu tiên, sau đó gắn tài liệu và quiz vào môn đó.',create)}</div>`}`;
}

function notebook(s){
  return `<li class="reveal"><article class="subject-card" data-tilt style="--c:${subjectColor(s)}"><div class="book-label">
      ${s.is_archived?badge('ARCHIVED'):''}<h3 title="${esc(s.name)}">${esc(s.name)}</h3><p>${esc(s.description||'Chưa có mô tả.')}</p>
      <div class="card-actions"><button class="btn btn-soft btn-sm" data-open-subject="${s.id}" aria-label="Xem phân tích môn ${esc(s.name)}">Xem phân tích</button><button class="icon-btn" data-edit-subject='${esc(JSON.stringify(s))}' title="Sửa môn học" aria-label="Sửa môn ${esc(s.name)}">${icon('edit')}</button><button class="icon-btn danger" data-delete-subject="${s.id}" title="Xóa môn học" aria-label="Xóa môn ${esc(s.name)}">${icon('trash')}</button></div>
    </div></article></li>`;
}

/* ── Tài liệu: một tập hồ sơ, mỗi dòng là một tờ giấy; trên điện thoại mỗi dòng thành một thẻ ── */
const GENERIC_DOC_ERROR='Không xử lý được tài liệu này. Thử xử lý lại, nếu vẫn lỗi hãy tải lên một bản khác.';
const DOC_ERRORS=[
  [/no readable text/i,'Không đọc được chữ trong tệp. Hãy thử bản có chữ chọn được hoặc bản quét rõ nét hơn.'],
  [/ocr failed at pdf page (\d+)/i,m=>`Không nhận dạng được chữ ở trang ${m[1]}. Hãy thử bản quét rõ nét hơn.`],
  [/tesseract|\bocr\b/i,'Không nhận dạng được chữ trong bản quét. Hãy thử bản quét rõ nét hơn.'],
  [/unsupported (file type|extension)/i,'Chỉ nhận tệp PDF, DOCX, PPTX, TXT hoặc MD.'],
  [/exceeds (\d+) ?MB/i,m=>`Tệp lớn hơn ${m[1]} MB. Hãy tách nhỏ hoặc nén tệp rồi tải lại.`],
  [/encrypt|password/i,'Tệp đang đặt mật khẩu. Hãy gỡ mật khẩu rồi tải lên lại.'],
  [/must be ready/i,'Tài liệu cần được xử lý xong trước khi tạo chỉ mục.'],
  [/no chunks/i,'Tài liệu chưa có đoạn trích nào. Hãy bấm Xử lý trước.'],
  [/not configured/i,'Máy chủ chưa cài mô hình AI để tạo chỉ mục. Hãy báo người quản trị.'],
  [/timed? ?out/i,'Máy chủ AI phản hồi quá lâu. Thử lại sau ít phút.'],
  [/cannot connect|connection|ollama|embedding/i,'Máy chủ AI đang không phản hồi. Thử lại sau ít phút.'],
];
// Đổi lỗi kỹ thuật của máy chủ thành câu người học hiểu được. Câu đã là tiếng Việt thì giữ nguyên.
export function docErrorText(raw=''){
  const text=String(raw);
  for(const [pattern,message] of DOC_ERRORS){ const m=text.match(pattern); if(m) return typeof message==='string'?message:message(m); }
  return /[ăâđêôơưạảấầẩậắằẵặẹẻẽếềểễệỉịọỏốồổỗộớờởỡợụủứừửữựỳỵỷỹ]/i.test(text)?text:GENERIC_DOC_ERROR;
}
const isFailed=d=>String(d.status).toUpperCase()==='FAILED';
const docExt=d=>esc((d.file_extension||d.original_name?.split('.').pop()||'tệp').replace('.','').slice(0,4).toUpperCase());
// Cho phép xuống dòng sau gạch nối, để tên tệp dài không bị cắt giữa chữ
const softName=name=>esc(name).replace(/[_-]/g,'$&<wbr>');

export async function documentsView(){
  // Tên môn chỉ là thông tin phụ: không tải được thì danh sách tài liệu vẫn hiện
  const [r,subjects]=await Promise.all([api.listDocuments({limit:100,offset:0}),getSubjects().catch(()=>null)]);
  const upload=button('Tải tài liệu lên',{iconName:'plus',attrs:'data-upload-document'});
  const head=pageHeader('','Tài liệu','Tải giáo trình, bài giảng lên để hỏi đáp và tạo quiz, flashcard từ đó.',upload);
  if(!r.items.length) return `${head}<div class="paper-empty">${emptyState('Chưa có tài liệu nào','Tải lên một tệp PDF, DOCX, PPTX hoặc TXT để bắt đầu.')}</div>`;
  const byId=subjects&&new Map(subjects.map(s=>[s.id,s]));
  const failed=r.items.filter(isFailed).length;
  return `${head}<section class="folder reveal" aria-label="Danh sách tài liệu"><p class="folder-tab">${r.total??r.items.length} tài liệu${failed?`, ${failed} bị lỗi`:''}</p>
    <table class="doc-table" role="table"><thead role="rowgroup"><tr role="row"><th role="columnheader">Tên tài liệu</th><th role="columnheader">Trạng thái</th><th role="columnheader">Kích thước</th><th role="columnheader">Số trang</th><th role="columnheader">Cập nhật</th><th role="columnheader"><span class="sr-only">Thao tác</span></th></tr></thead><tbody role="rowgroup">${r.items.map(d=>docRow(d,byId)).join('')}</tbody></table></section>`;
}

// byId là null khi không tải được danh sách môn
function docRow(d,byId){
  const subject=byId?.get(d.subject_id);
  const noSubject=byId?'<small>Chưa gắn môn học</small>':'<small title="Không tải được danh sách môn"><span aria-hidden="true">—</span><span class="sr-only">Không tải được danh sách môn</span></small>';
  const name=esc(d.original_name), status=String(d.status).toUpperCase();
  // Tài liệu chưa dùng được thì nút xử lý có chữ, vì đó là việc cần làm tiếp
  const todo={UPLOADED:'Xử lý',FAILED:'Xử lý lại'}[status];
  const process=todo
    ?`<button class="btn btn-soft btn-sm" data-process-doc="${d.id}" aria-label="${todo} ${name}">${todo}</button>`
    :`<button class="icon-btn" title="Xử lý lại" aria-label="Xử lý lại ${name}" data-process-doc="${d.id}">${icon('refresh')}</button>`;
  return `<tr role="row"><td role="cell"><div class="doc-name"><span class="file-chip" aria-hidden="true">${docExt(d)}</span><div><strong title="${name}">${softName(d.original_name)}</strong>${subject?`<small><i style="--c:${subjectColor(subject)}"></i>${esc(subject.name)}</small>`:noSubject}${d.processing_error||isFailed(d)?`<p class="doc-error">${esc(docErrorText(d.processing_error))}</p>`:''}</div></div></td>
    <td role="cell">${badge(d.status,statusTone(d.status))}</td><td role="cell" data-label="Kích thước">${fmtBytes(d.file_size_bytes)}</td><td role="cell" data-label="Số trang"${d.page_count?'':' class="no-pages"'}>${d.page_count||'—'}</td><td role="cell" data-label="Cập nhật">${fmtDate(d.updated_at)}</td>
    <td role="cell"><div class="table-actions">${process}<button class="icon-btn" title="Xem chi tiết" aria-label="Xem chi tiết ${name}" data-doc-id="${d.id}">${icon('arrow')}</button><button class="icon-btn danger" data-delete-doc="${d.id}" title="Xóa tài liệu" aria-label="Xóa ${name}">${icon('trash')}</button></div></td></tr>`;
}

/* ── AI Chat: bên trái là các tờ ghi chú, bên phải là trang vở. Điện thoại chỉ hiện một trong hai (class is-open) ── */
const convoTitle=c=>c?.title?.trim()||'Cuộc trò chuyện chưa đặt tên';
let chatList=[]; // các hội thoại đang hiện, để openConversation lấy tên và môn

export async function chatView(){
  // Tên môn chỉ là thông tin phụ: không tải được thì danh sách hội thoại vẫn hiện
  const [convos,subjects]=await Promise.all([api.listConversations(50),getSubjects().catch(()=>[])]);
  const names=new Map(subjects.map(s=>[s.id,s.name]));
  chatList=convos.map(c=>({...c,subject:names.get(c.subject_id)||''}));
  const create=button('Cuộc trò chuyện mới',{iconName:'plus',attrs:'data-new-conversation'});
  const head=pageHeader('','AI Chat','Hỏi về bài học, AI trả lời từ tài liệu của bạn và ghi rõ nguồn.',create);
  if(!convos.length) return `${head}<div class="paper-empty">${emptyState('Chưa có cuộc trò chuyện nào','Tạo một cuộc trò chuyện, chọn tài liệu cần hỏi rồi đặt câu hỏi đầu tiên.')}</div>`;
  return `${head}<div class="chat-layout"><nav class="conversation-list" aria-label="Các cuộc trò chuyện">${chatList.map(c=>`<button class="conversation-item" data-conversation="${c.id}" style="--c:var(${NOTE_PAPERS[c.id%NOTE_PAPERS.length]})"><strong>${esc(convoTitle(c))}</strong>${c.subject?`<span>${esc(c.subject)}</span>`:''}<small>${fmtDate(c.updated_at,true)}</small></button>`).join('')}</nav><section class="chat-panel" id="chat-panel" aria-label="Nội dung trò chuyện">${emptyState('Chọn một cuộc trò chuyện','Bấm vào một tờ ghi chú bên trái để đọc lại hoặc hỏi tiếp.')}</section></div>`;
}

/* ── Quiz: mỗi quiz là một phiếu bài tập đục lỗ ── */
const quizTitles=new Map(); // startAttempt không trả tên quiz nên nhớ lại từ danh sách và trang chi tiết
const quizTime=q=>q.duration_minutes?`${q.duration_minutes} phút`:'Không giới hạn thời gian';

export async function quizzesView(){
  // Tên môn chỉ là thông tin phụ: không tải được thì danh sách quiz vẫn hiện
  const [items,subjects]=await Promise.all([api.listQuizzes({limit:100}),getSubjects().catch(()=>null)]);
  const names=subjects&&new Map(subjects.map(s=>[s.id,s.name]));
  const create=`<div class="button-cluster">${button('Tạo thủ công',{variant:'soft',attrs:'data-create-quiz'})}${button('Tạo quiz bằng AI',{iconName:'spark',attrs:'data-generate-quiz'})}</div>`;
  return `${pageHeader('','Quiz','Tự kiểm tra bằng câu hỏi trắc nghiệm soạn từ tài liệu của bạn.',create)}${items.length
    ?`<div class="quiz-sheets">${items.map(q=>quizCard(q,names)).join('')}</div>`
    :`<div class="paper-empty">${emptyState('Chưa có quiz nào','Để AI soạn từ tài liệu của bạn, hoặc tự nhập câu hỏi.')}</div>`}`;
}

function quizCard(q,names){
  quizTitles.set(q.id,q.title);
  const title=esc(q.title), name=names?.get(q.subject_id);
  const subject=!q.subject_id?'<span>Chưa gắn môn học</span>':name?`<span title="${esc(name)}">${esc(name)}</span>`:'<span title="Không tải được danh sách môn">—</span>';
  return `<article class="quiz-card reveal"><div class="quiz-top">${subject}${badge(q.status,statusTone(q.status))}</div>
    <h3 title="${title}">${title}</h3>${q.description?`<p>${esc(q.description)}</p>`:''}
    <dl class="quiz-facts"><div><dt>Số câu</dt><dd>${q.question_count}</dd></div><div><dt>Độ khó</dt><dd>${esc(label(q.difficulty))}</dd></div><div><dt>Thời gian</dt><dd>${q.duration_minutes?`${q.duration_minutes} phút`:'Không giới hạn'}</dd></div><div><dt>Cách tạo</dt><dd>${esc(label(q.generation_mode))}</dd></div></dl>
    <div class="card-actions">${button('Mở quiz',{variant:'soft',attrs:`data-quiz-id="${q.id}" aria-label="Mở quiz ${title}"`})}${q.status!=='PUBLISHED'?button('Xuất bản',{variant:'ghost',attrs:`data-publish-quiz="${q.id}" aria-label="Xuất bản quiz ${title}"`}):''}${deleteButton('quiz',q.id,'quiz',title)}</div></article>`;
}

export async function flashcardsView(){
  // SSA-FE-LR-V1: one auxiliary request must not make the whole page unusable.
  const [decksResult,dueResult]=await Promise.allSettled([
    api.listDecks(100),
    api.dueCards(100),
  ]);

  if(decksResult.status!=='fulfilled') throw decksResult.reason;

  const decks=decksResult.value||[];
  const due=dueResult.status==='fulfilled'?(dueResult.value||[]):[];
  const dueFailed=dueResult.status==='rejected';
  const dueWarning=dueFailed
    ? '<div class="error-box reveal">Chưa tải được lịch ôn thẻ đến hạn. Danh sách deck vẫn được hiển thị.</div>'
    : '';
  // Backend trả tối đa 100 thẻ đến hạn; đủ 100 thì số theo từng bộ có thể thiếu nên không hiện
  const dueOf=id=>due.length<100?due.filter(c=>c.deck_id===id).length:0;
    const canReview=due.length>0||dueFailed;

  return `${pageHeader(
    '',
    'Flashcards',
    'Ôn đúng lúc sắp quên để nhớ lâu hơn. Thẻ trả lời tốt sẽ lâu mới quay lại.',
    `<div class="button-cluster">${button('Tạo bộ thẻ bằng AI',{variant:canReview?'soft':'primary',iconName:'spark',attrs:'data-generate-deck'})}${button(dueFailed?'Ôn thẻ đến hạn':due.length?`Ôn ${due.length} thẻ đến hạn`:'Chưa có thẻ đến hạn',{variant:canReview?'primary':'soft',iconName:'cards',attrs:'data-review-due'})}</div>`
  )}${dueWarning}${decks.length
    ?`<div class="deck-shelf">${decks.map(x=>deckCard(x,dueOf(x.id))).join('')}</div>`
    :`<div class="paper-empty">${emptyState('Chưa có bộ thẻ nào','Để AI soạn thẻ hỏi đáp từ tài liệu của bạn, rồi ôn lại mỗi ngày vài phút.')}</div>`}`;
}

// title đã qua esc()
function deleteButton(kind,id,noun,title){
  return `<button type="button" class="icon-btn danger" data-delete-kind="${kind}" data-id="${id}" data-name="${title}" title="Xóa ${noun}" aria-label="Xóa ${noun} ${title}">${icon('trash')}</button>`;
}

// Ba thẻ <i> là xấp thẻ nằm dưới, chữ nằm trên thẻ trên cùng
function deckCard(x,due){
  const title=esc(x.title);
  return `<article class="deck-card reveal"><i aria-hidden="true"></i><i aria-hidden="true"></i><i aria-hidden="true"></i>
    <div class="deck-top"><span>${esc(label(x.generation_mode))}, ${esc(label(x.visibility).toLowerCase())}</span>${x.status==='ACTIVE'?'':badge(x.status,statusTone(x.status))}</div>
    <h3 title="${title}">${title}</h3><p>${esc(x.description||'Bộ thẻ hỏi đáp')}</p>
    <div class="card-actions">${button('Mở bộ thẻ',{variant:'ghost',attrs:`data-deck-id="${x.id}" aria-label="Mở bộ thẻ ${title}"`})}${due?`<b>${due} thẻ đến hạn</b>`:''}${deleteButton('deck',x.id,'bộ thẻ',title)}</div></article>`;
}

/* ── Kế hoạch: danh sách là các tờ lịch, chi tiết là sổ lịch học chia theo ngày ── */
// Ngày không kèm giờ phải đọc theo giờ máy, nếu không múi giờ âm sẽ lùi một ngày
const localDay=day=>new Date(`${day}T00:00`);
const daysBetween=(from,to)=>Math.round((localDay(to)-localDay(from))/864e5);
const dayText=day=>new Intl.DateTimeFormat('vi-VN',{day:'numeric',month:'numeric',year:'numeric'}).format(localDay(day));

export async function studyPlansView(){
  // Tên môn chỉ là thông tin phụ: không tải được thì danh sách vẫn hiện
  const [plans,subjects]=await Promise.all([api.listStudyPlans(),getSubjects().catch(()=>null)]);
  const names=subjects&&new Map(subjects.map(s=>[s.id,s.name]));
  const create=button('Tạo kế hoạch',{iconName:'plus',attrs:'data-generate-plan'});
  return `${pageHeader('','Kế hoạch học','Chia tài liệu thành việc nhỏ cho từng ngày, từ hôm nay tới ngày thi.',create)}${plans.length
    ?`<div class="plan-list">${plans.map(p=>planCard(p,names)).join('')}</div>`
    :`<div class="paper-empty">${emptyState('Chưa có kế hoạch nào','Chọn ngày thi và số phút học mỗi ngày, tài liệu sẽ được chia thành lịch học.')}</div>`}`;
}

const targetText=p=>p.target_score?`, mục tiêu ${Number(p.target_score).toLocaleString('vi-VN')}/10`:'';
function planCard(p,names){
  const title=esc(p.title), end=p.exam_date||p.start_date, today=isoDay(), name=names?.get(p.subject_id);
  const subject=!p.subject_id?'Mọi môn học':name?esc(name):'<span title="Không tải được danh sách môn">—</span>';
  const total=daysBetween(p.start_date,end)+1, at=daysBetween(p.start_date,today)+1, left=daysBetween(today,end);
  const when=at<1?`Bắt đầu sau ${1-at} ngày`:left<0?'Đã qua ngày thi':left===0?'Hôm nay là ngày thi':`Còn ${left} ngày tới ngày thi`;
  return `<article class="plan-row reveal"><div class="plan-date"><span>Tháng ${localDay(end).getMonth()+1}</span><b>${localDay(end).getDate()}</b><small>${p.exam_date?'Ngày thi':'Bắt đầu'}</small></div>
    <div class="plan-main"><div class="plan-top"><span>${subject}</span>${badge(p.status,statusTone(p.status))}</div><h3 title="${title}">${title}</h3>
      <p>${dayText(p.start_date)} đến ${dayText(end)}, ${p.daily_minutes} phút mỗi ngày${targetText(p)}</p>
      <div class="plan-bar" aria-hidden="true"><i style="width:${Math.max(0,Math.min(100,at/total*100))}%"></i></div><p class="plan-when">${when}</p>
      <div class="card-actions">${button('Mở kế hoạch',{variant:'soft',attrs:`data-plan-id="${p.id}" aria-label="Mở kế hoạch ${title}"`})}${deleteButton('plan',p.id,'kế hoạch',title)}</div></div></article>`;
}

export async function analyticsView(){
  const subjects=await getSubjects();
  const savedSid=selectedSubject();
  const sid=subjects.some(s=>Number(s.id)===Number(savedSid))
    ? Number(savedSid)
    : subjects[0]?.id;

  if(!sid) return `${pageHeader('','Phân tích','Xem phần nào đã vững, phần nào cần ôn, tính từ các câu quiz bạn đã trả lời.')}<div class="paper-empty">${emptyState(
    'Chưa có môn học nào',
    'Vào trang Môn học tạo một môn, tải tài liệu lên rồi làm quiz. Kết quả từng chủ đề sẽ hiện ở đây.'
  )}</div>`;

  saveUi({selectedSubjectId:sid});

  // SSA-FE-LR-V1: mastery is the primary dataset.  Optional analytics
  // panels degrade independently instead of crashing the whole route.
  const [masteryResult,weakResult,recsResult,planResult]=await Promise.allSettled([
    api.topicMastery(sid),
    api.weakTopics(sid),
    api.practiceRecommendations(sid),
    api.analyticsStudyPlan(sid,7),
  ]);

  if(masteryResult.status!=='fulfilled') throw masteryResult.reason;

  const mastery=masteryResult.value;
  const header=`${pageHeader('','Phân tích','Xem phần nào đã vững, phần nào cần ôn, tính từ các câu quiz bạn đã trả lời.',
    `<label class="subject-switch"><span>Môn học</span><select class="input" data-analytics-subject>${subjects.map(s=>`<option value="${s.id}" ${s.id===sid?'selected':''}>${esc(s.name)}</option>`).join('')}</select></label>`)}`;

  const done=mastery.quizzes_completed, total=done?`Đã làm ${done} lượt quiz của môn này, điểm trung bình ${percent(mastery.average_score||0)}.`:'';

  // Chủ đề lấy từ các phần của tài liệu READY, nên chưa có tài liệu thì chưa có gì để đo
  if(!mastery.topics.length) return `${header}${total?`<div class="no-scores reveal"><h2>Kết quả cả môn</h2><p>${total}</p></div>`:''}<div class="paper-empty">${emptyState(
    'Môn này chưa có chủ đề nào',
    'Chủ đề được lấy từ các phần trong tài liệu. Vào trang Tài liệu, tải tài liệu của môn lên và xử lý xong là có.'
  )}</div>`;

  // Phần phụ nào lỗi thì báo ngay tại chỗ của phần đó
  const failed=what=>`<div class="error-box">Chưa tải được ${what}. Tải lại trang để thử lại.</div>`;
  const started=mastery.topics.some(t=>t.attempts>0);
  return `${header}${total?`<div class="no-scores reveal"><h2>Kết quả cả môn</h2><p>${total}${started?'':' Các câu đã làm chưa gắn chủ đề nên sổ bên dưới còn trống. Khi tạo quiz thủ công, hãy chọn chủ đề để được ghi vào sổ.'}</p></div>`
    :`<div class="no-scores reveal"><h2>Chưa có điểm nào cho môn này</h2><p>Làm vài bài quiz của môn này để xem phân tích. Kết quả từng chủ đề sẽ được ghi vào sổ bên dưới.</p></div>`}
    <div class="analytics-grid"><section class="gradebook reveal" aria-labelledby="mastery-h"><h2 id="mastery-h">Sổ điểm theo chủ đề</h2>${masterySummary(mastery.summary)}
      <div class="mastery-list">${withMore(mastery.topics.map(masteryRow),10,'chủ đề')}</div></section>
    <div class="practice-side">${!started?'':weakResult.status==='fulfilled'?weakNote(weakResult.value.topics||[]):failed('danh sách chủ đề yếu')}
      ${recsResult.status==='fulfilled'?recommendNote(recsResult.value):failed('đề xuất luyện tập')}</div></div>
    <section class="week reveal" aria-labelledby="week-h"><h2 id="week-h">Lịch ôn 7 ngày</h2>${planResult.status==='fulfilled'?weekCalendar(planResult.value):failed('lịch ôn')}</section>`;
}

// Hiện trước vài mục, phần còn lại gập trong <details>
const withMore=(items,max,unit)=>items.slice(0,max).join('')+(items.length>max?`<details class="more"><summary>Xem thêm ${items.length-max} ${unit}</summary>${items.slice(max).join('')}</details>`:'');
const percent=n=>`${Number(n).toLocaleString('vi-VN',{maximumFractionDigits:1})}%`;

function masterySummary(s){
  const parts=[['strong',s.strong_topics,'Nắm vững'],['developing',s.developing_topics,'Đang tiến bộ'],['weak',s.weak_topics,'Cần ôn thêm'],['none',s.not_enough_data_topics,'Chưa đủ dữ liệu']];
  return `<div class="mastery-split" aria-hidden="true">${parts.filter(([,n])=>n).map(([key,n])=>`<i class="is-${key}" style="flex:${n}"></i>`).join('')}</div>
    <ul class="mastery-legend">${parts.map(([key,n,text])=>`<li class="is-${key}"><b>${n}</b> ${text}</li>`).join('')}</ul>`;
}

const KT_CONFIDENCE={LOW:'thấp',MEDIUM:'trung bình',HIGH:'cao'};
const ktLabel=t=>t.kt_probability==null?'':`<small>Dự đoán đúng câu tiếp theo ${Math.round(t.kt_probability*100)}%, độ tin cậy ${KT_CONFIDENCE[t.kt_confidence]}</small>`;

function masteryRow(t){
  const score=Math.max(0,Math.min(100,Number(t.mastery_score||0))), tone=statusTone(t.status);
  return `<div class="mastery-row"><div><strong>${esc(taskTitle(t.title))}</strong><small>${t.attempts?`Đúng ${t.correct_answers} trên ${t.attempts} lượt trả lời${t.last_practiced_at?`, gần nhất ${fmtDate(t.last_practiced_at)}`:''}`:'Chưa trả lời câu nào'}</small>${ktLabel(t)}</div>
    <b class="mastery-score">${t.attempts?percent(score):'<span title="Chưa có điểm">—</span>'}</b><div class="mastery-bar tone-${tone}" aria-hidden="true"><i style="width:${score}%"></i></div>${badge(t.status,tone)}</div>`;
}

function weakNote(topics){
  if(!topics.length) return '<section class="weak-note calm reveal"><h2>Không có chủ đề yếu</h2><p>Chưa có chủ đề nào dưới 60% sau ít nhất hai lượt trả lời.</p></section>';
  return `<section class="weak-note reveal"><h2>${topics.length} chủ đề yếu</h2><ul>${withMore(topics.map(x=>`<li><span>${esc(taskTitle(x.title))}</span><b>${percent(Math.max(0,Math.min(100,Number(x.mastery_score||0))))}</b></li>`),4,'chủ đề')}</ul></section>`;
}

// Backend viết lý do bằng tiếng Anh, nên dựng lại câu tiếng Việt từ trạng thái
const recommendReason=r=>({
  WEAK:'Dưới 60%, nên ôn phần này trước.',
  DEVELOPING:`Đang ở ${percent(Number(r.mastery_score||0))}, từ 80% là nắm vững.`,
  NOT_ENOUGH_DATA:r.attempts?`Mới trả lời ${r.attempts} lượt, cần thêm để chấm chính xác.`:'Chưa luyện lần nào.',
}[r.status]||'Nên luyện thêm phần này.');
// Chiến lược của backend: yếu trước, rồi đang tiến bộ, rồi chưa đủ dữ liệu. Giá trị lạ thì không ghi gì.
const strategyText=s=>/^WEAK(EST_FIRST| > DEVELOPING)/.test(s||'')?'Phần yếu nhất xếp trước, phần đã nắm vững được bỏ qua.':'';
const algorithmText=a=>a==='SSA-REC-WEEK-V1'?'Các phần được đề xuất chia đều trong tuần, phần cần ôn nhất xếp trước.':a==='SPACED_REPETITION_V1'?'Ôn lặp lại ngắt quãng: phần càng vững thì càng lâu mới phải ôn lại.':'';

function recommendNote(recs){
  const items=recs.recommendations||[], note=strategyText(recs.strategy);
  if(!items.length) return '<section class="recommend reveal"><h2>Đề xuất luyện tập</h2><p>Mọi chủ đề của môn này đều đã nắm vững.</p></section>';
  return `<section class="recommend reveal"><h2>Đề xuất luyện tập</h2>${note?`<p>${note}</p>`:''}<div class="recommend-list">${withMore(items.map(r=>`<div class="recommend-item"><b>${r.rank}</b><div><strong>${esc(taskTitle(r.title))}</strong><p>${recommendReason(r)}</p></div></div>`),5,'đề xuất')}</div></section>`;
}

function weekCalendar(plan){
  const days=plan.days||[], today=isoDay(), note=algorithmText(plan.algorithm);
  if(!days.some(x=>x.items.length)) return '<p class="muted">Tuần này chưa có phần nào cần ôn.</p>';
  const item=i=>`<li><strong>${esc(taskTitle(i.title))}</strong><small>${esc(label(i.due_status))}${i.interval_days>0?`, ôn lại mỗi ${i.interval_days>1?`${i.interval_days} `:''}ngày`:''}</small></li>`;
  return `${note?`<p>${note}</p>`:''}<ol class="timeline">${days.map(x=>`<li class="timeline-day ${x.date===today?'is-today':''}"><div class="timeline-date"><span>${x.date===today?'Hôm nay':new Intl.DateTimeFormat('vi-VN',{weekday:'long'}).format(localDay(x.date))}</span><b>${localDay(x.date).getDate()}</b></div>${x.items.length?`<ul>${withMore(x.items.map(item),3,'phần')}</ul>`:'<p class="muted">Không có phần cần ôn</p>'}</li>`).join('')}</ol>`;
}

/* ── Cộng đồng: mỗi bài là một tờ giấy ghim trên bảng ── */
// Nút Thích và Lưu: app.js dựng lại nội dung bằng hàm này sau mỗi lần bấm
export const reactionHtml=(kind,on,count)=>{
  const [iconName,off,done]=kind==='like'?['heart','Thích','Đã thích']:['bookmark','Lưu','Đã lưu'];
  return `${icon(iconName)}<span>${on?done:off}</span><b>${count}</b>`;
};

export async function communityView(){
  const posts=await api.communityPosts({limit:50,offset:0});
  const share=button('Chia sẻ quiz hoặc bộ thẻ',{iconName:'plus',attrs:'data-publish-community'});
  return `${pageHeader('','Cộng đồng','Quiz và bộ thẻ do các bạn học khác chia sẻ. Sao chép về để làm và sửa theo ý mình.',share)}${posts.length
    ?`<div class="pinboard"><div class="community-grid">${posts.map(communityCard).join('')}</div></div>`
    :`<div class="paper-empty">${emptyState('Bảng ghim còn trống','Hãy là người đầu tiên chia sẻ một quiz hoặc bộ thẻ.')}</div>`}`;
}

function communityCard(p){
  // API danh sách không trả resource_type, chỉ có quiz_id hoặc flashcard_deck_id
  const id=p.post_id??p.id, quiz=p.resource_type?p.resource_type==='QUIZ':p.quiz_id!=null, kind=quiz?'Quiz':'Bộ thẻ';
  const title=esc(p.title||`${kind} không có tiêu đề`), mine=p.owner_id!=null&&p.owner_id===state.auth?.user?.id;
  return `<article class="community-card ${quiz?'is-quiz':'is-deck'} reveal"><span class="community-kind">${icon(quiz?'quiz':'cards')}${kind}</span>
    <h3 title="${title}">${title}</h3>${p.description?`<p>${esc(p.description)}</p>`:''}
    <p class="community-by">${mine?'Bạn':esc(p.owner_name||'Thành viên Smart Study')} chia sẻ ngày ${fmtDate(p.published_at)}</p>
    <div class="community-actions"><button class="chip-btn" data-like-post="${id}" aria-pressed="${Boolean(p.liked_by_me)}">${reactionHtml('like',p.liked_by_me,Number(p.like_count||0))}</button><button class="chip-btn" data-save-post="${id}" aria-pressed="${Boolean(p.saved_by_me)}">${reactionHtml('save',p.saved_by_me,Number(p.save_count||0))}</button><button class="chip-btn dark" data-fork-post="${id}" title="Tạo một bản riêng của bạn" aria-label="Sao chép ${title}">${icon('copy')}<span>Sao chép</span></button>${mine?deleteButton('post',id,'bài chia sẻ',title):''}</div></article>`;
}

/* ── Xuất file: khay giấy bằng gỗ, mỗi bản xuất là một tờ trong khay ── */
const EXPORT_KINDS={QUIZ:'Quiz',FLASHCARD_DECK:'Bộ thẻ',STUDY_PLAN:'Kế hoạch học'};
const EXPORT_STATUS={PENDING:['Đang chờ','neutral','clock'],PROCESSING:['Đang tạo tệp','warning','clock'],COMPLETED:['Sẵn sàng tải','success','check'],FAILED:['Không tạo được','danger','alert']};
const EXPORT_ERRORS=[
  [/(quiz|deck|plan) not found/i,'Nội dung gốc không còn nữa nên không xuất được.'],
  [/font/i,'Máy chủ chưa cài phông chữ để tạo PDF. Hãy chọn DOCX, hoặc báo người quản trị.'],
];
// Câu lỗi đã là tiếng Việt thì giữ nguyên, lỗi kỹ thuật lạ thì thành câu chung
export function exportErrorText(raw=''){
  const text=String(raw||'');
  return EXPORT_ERRORS.find(([pattern])=>pattern.test(text))?.[1]
    ||(/[ăâđêôơưạảấầẩậắằẵặẹẻẽếềểễệỉịọỏốồổỗộớờởỡợụủứừửữựỳỵỷỹ]/i.test(text)?text:'Không tạo được tệp này. Hãy thử tạo lại, hoặc chọn định dạng khác.');
}

export async function exportsView(){
  // API chỉ trả loại và mã tài nguyên. Tên lấy từ ba danh sách; không tải được thì ghi loại và số.
  const names=new Map(), keep=type=>items=>(items||[]).forEach(x=>names.set(`${type}:${x.id}`,x.title));
  const [rows]=await Promise.all([api.listExports(),
    api.listQuizzes({limit:100}).then(keep('QUIZ')).catch(()=>{}), api.listDecks(100).then(keep('FLASHCARD_DECK')).catch(()=>{}), api.listStudyPlans().then(keep('STUDY_PLAN')).catch(()=>{})]);
  const head=pageHeader('','Xuất file','Lưu quiz, bộ thẻ hoặc kế hoạch học thành tệp PDF hay DOCX để in hoặc xem ngoại tuyến.',button('Tạo bản xuất',{iconName:'plus',attrs:'data-create-export'}));
  if(!rows.length) return `${head}<div class="paper-empty">${emptyState('Khay giấy còn trống','Tạo bản xuất đầu tiên, tệp sẽ nằm ở đây để bạn tải về bất cứ lúc nào.')}</div>`;
  const failed=rows.filter(isFailed).length;
  return `${head}<section class="tray reveal" aria-label="Các bản xuất"><ul class="tray-sheets">${rows.map(r=>exportSheet(r,names)).join('')}</ul><p class="tray-label">${rows.length} bản xuất${failed?`, ${failed} không tạo được`:''}</p></section>`;
}

function exportSheet(r,names){
  const kind=EXPORT_KINDS[r.resource_type]||'Tài nguyên', name=names.get(`${r.resource_type}:${r.resource_id}`);
  const title=esc(name||`${kind} số ${r.resource_id}`), format=esc(r.file_format);
  const [text,tone,ic]=EXPORT_STATUS[String(r.status).toUpperCase()]||[label(r.status),'neutral','circle'];
  const filename=esc(`${String(r.resource_type||'export').toLowerCase()}_${r.resource_id}.${String(r.file_format||'bin').toLowerCase()}`);
  return `<li class="tray-sheet"><span class="file-chip" aria-hidden="true">${format}</span>
    <div class="tray-main"><h3 title="${title}">${title}</h3><p>${name?`${kind}, tạo`:'Tạo'} lúc ${fmtDate(r.created_at,true)}</p>${isFailed(r)||r.error_message?`<p class="doc-error">${esc(exportErrorText(r.error_message))}</p>`:''}</div>
    ${badge(text,tone,ic)}
    ${r.file_url?`<button class="btn btn-soft" data-download-export="${r.id}" data-download-filename="${filename}" aria-label="Tải ${format} của ${title}">${icon('download')}<span>Tải ${format}</span></button>`:''}</li>`;
}

/* ── Thông báo: giấy nhắn xếp theo ngày. Chưa đọc là tờ màu mật ong, đã đọc thì nằm phẳng ── */
const NOTIF_ICONS=[[/BADGE|STREAK|XP|LEVEL/,'spark'],[/DOC/,'file'],[/QUIZ/,'quiz'],[/FLASH|CARD|REVIEW/,'cards'],[/PLAN|STUDY|REMIND/,'plan'],[/EXPORT/,'download'],[/COMMUNITY|POST/,'globe']];
function dayGroup(value){
  const ago=daysBetween(isoDay(new Date(value)),isoDay());
  return ago<=0?'Hôm nay':ago===1?'Hôm qua':ago<7?'7 ngày qua':'Trước đó';
}

export async function notificationsView(){
  const rows=await api.notifications(false), unread=rows.filter(n=>!n.is_read).length;
  const head=pageHeader('','Thông báo',unread?`Bạn có ${unread} thông báo chưa đọc.`:rows.length?'Bạn đã đọc hết thông báo.':'Tin về tài liệu, lịch ôn và tài khoản của bạn.');
  if(!rows.length) return `${head}<div class="paper-empty">${emptyState('Không có thông báo','Khi có sự kiện mới, chúng sẽ xuất hiện ở đây.')}</div>`;
  const groups=new Map();
  for(const n of rows){ const day=dayGroup(n.created_at); if(!groups.has(day)) groups.set(day,[]); groups.get(day).push(n); }
  return `${head}<div class="notif-days">${[...groups].map(([day,items])=>`<section class="notif-day"><h2>${day}</h2><ul class="notification-list">${items.map(n=>notifNote(n,day)).join('')}</ul></section>`).join('')}</div>`;
}

function notifNote(n,day){
  const title=esc(n.title), type=String(n.type||'').toUpperCase(), ic=NOTIF_ICONS.find(([p])=>p.test(type))?.[1]||'bell';
  const at=new Date(n.created_at), when=day==='Hôm nay'||day==='Hôm qua'?`${pad2(at.getHours())}:${pad2(at.getMinutes())}`:fmtDate(n.created_at,true);
  return `<li class="notification-row reveal ${n.is_read?'read':'unread'}">${icon(ic,'notif-icon')}
    <div><h3>${n.is_read?'':'<span class="sr-only">Chưa đọc: </span>'}${title}</h3>${n.message?`<p>${esc(n.message)}</p>`:''}<small title="${fmtDate(n.created_at,true)}">${when}</small></div>
    ${n.is_read?'':`<button class="btn btn-soft btn-sm" data-read-notif="${n.id}" aria-label="Đánh dấu đã đọc: ${title}">${icon('check')}<span>Đã đọc</span></button>`}</li>`;
}

/* ── Hồ sơ: thẻ sinh viên bên trái, form bên phải ── */
export async function profileView(){
  const user=await api.me();
  const field=(name,label,hint,attrs,value)=>`<div class="field"><label for="pf-${name}">${label}</label><input class="input" id="pf-${name}" name="${name}" value="${esc(value)}" aria-describedby="profile-${name}-msg" ${attrs}><p class="field-msg" id="profile-${name}-msg" data-hint="${hint}">${hint}</p></div>`;
  return `${pageHeader('','Hồ sơ','Tên và ảnh của bạn hiện ở thanh bên. Bài bạn chia sẻ với cộng đồng cũng ghi tên này.')}<form class="profile-form reveal" id="profile-form" novalidate>
    <div class="student-card"><p>Smart Study</p>${avatarMarkup(user,'profile-avatar-large')}<strong>${esc(user.full_name)}</strong><span>${softName(user.email)}</span></div>
    <div class="profile-fields stack-form">
      ${field('full_name','Họ và tên','','minlength="2" maxlength="150" autocomplete="name"',user.full_name)}
      <div class="field"><label for="pf-email">Email</label><input class="input" id="pf-email" value="${esc(user.email)}" aria-describedby="pf-email-note" disabled><p class="field-msg" id="pf-email-note">Email dùng để đăng nhập, không đổi được.</p></div>
      ${field('avatar_url','Liên kết ảnh đại diện','Dán địa chỉ của một ảnh trên mạng. Để trống thì hiện chữ cái đầu của tên.','inputmode="url" placeholder="https://..."',user.avatar_url||'')}
      <div class="two-col">${field('timezone','Múi giờ','Ví dụ: Asia/Ho_Chi_Minh','maxlength="64"',user.timezone||'UTC')}${field('locale','Ngôn ngữ và vùng','Ví dụ: vi-VN','maxlength="20"',user.locale||'vi-VN')}</div>
      <p class="form-error" data-form-error role="alert" hidden></p>
      ${button('Lưu thay đổi',{attrs:'type="submit"'})}</div></form>
    <section class="account-delete reveal"><h2>Xóa tài khoản</h2><p>Xóa vĩnh viễn tài khoản cùng mọi tài liệu, quiz, bộ thẻ, kế hoạch và lịch sử học của bạn.</p>${button('Xóa tài khoản',{variant:'danger',iconName:'trash',attrs:'data-delete-account'})}</section>`;
}

export function developerView(){ const groups=Object.groupBy?Object.groupBy(ENDPOINT_CATALOG,x=>x[3]):ENDPOINT_CATALOG.reduce((a,x)=>((a[x[3]]??=[]).push(x),a),{}); return `${pageHeader('','Developer',`${ENDPOINT_CATALOG.length} endpoint /api/v1 được API client frontend khai báo và có thể theo dõi từ đây.`)}<div class="endpoint-summary reveal"><strong>${ENDPOINT_CATALOG.length}</strong><span>endpoint mapped</span><code>${esc(api.baseUrl)}</code></div>${Object.entries(groups).map(([g,items])=>surface(`<div class="surface-head"><div><span class="eyebrow">Module</span><h3>${esc(g)}</h3></div><span>${items.length} routes</span></div><div class="endpoint-list">${items.map(([m,p,a])=>`<div><span class="method method-${m.toLowerCase()}">${m}</span><code>${esc(p)}</code>${a?badge('JWT','neutral'):'<span class="badge badge-success">Public</span>'}</div>`).join('')}</div>`,'reveal endpoint-group')).join('')}`; }

// Detail renderers
const DOC_NEXT={
  UPLOADED:'Tài liệu chưa được xử lý. Bấm Xử lý để AI đọc tệp và tách thành các đoạn trích.',
  PROCESSING:'AI đang đọc tệp. Việc này có thể mất vài phút, bạn cứ đóng hộp này và quay lại sau.',
};
export async function openDocument(id){
  const [doc,chunks]=await Promise.all([api.getDocument(id),api.documentChunks(id).catch(()=>null)]);
  const status=String(doc.status).toUpperCase(), ready=status==='READY';
  const notice=doc.processing_error||isFailed(doc)
    ?`<p class="form-error">${icon('alert')}<span>${esc(docErrorText(doc.processing_error))}</span></p>`
    :DOC_NEXT[status]?`<p class="doc-next">${DOC_NEXT[status]}</p>`:'';
  const excerpts=chunks===null?'<p class="muted">Không tải được đoạn trích. Đóng hộp này rồi mở lại để thử lần nữa.</p>'
    :chunks.length?`<div class="chunk-list">${chunks.map((c,i)=>`<article><div><b>Đoạn ${i+1}</b>${c.page_start?`<span>Trang ${c.page_start}${c.page_end&&c.page_end!==c.page_start?`–${c.page_end}`:''}</span>`:''}<span>${(c.char_count??c.content.length).toLocaleString('vi-VN')} ký tự</span></div><p>${esc(c.content)}</p></article>`).join('')}</div>`
    :'<p class="muted">Chưa có đoạn trích. Đoạn trích xuất hiện sau khi tài liệu được xử lý.</p>';
  const again=ready||isFailed(doc)?'Xử lý lại':'Xử lý';
  const root=modal({title:doc.original_name,wide:true,cls:'modal-doc',
    body:`<p class="form-error" data-form-error role="alert" hidden></p><div class="detail-meta">${badge(doc.status,statusTone(doc.status))}<span>${fmtBytes(doc.file_size_bytes)}</span>${doc.page_count?`<span>${doc.page_count} trang</span>`:''}<span>Cập nhật ${fmtDate(doc.updated_at,true)}</span></div>${notice}<h3>Đoạn trích${chunks?.length?` (${chunks.length})`:''}</h3>${excerpts}`,
    actions:`${ready?'<p class="doc-hint">Chỉ mục giúp AI Chat và quiz tìm đúng đoạn trong tài liệu.</p>':''}${button(again,{variant:ready?'soft':'primary',attrs:`data-process-doc="${id}"`})}${button('Tạo chỉ mục AI',{variant:ready?'primary':'soft',attrs:`data-embed-doc="${id}"${ready?'':' disabled title="Cần xử lý tài liệu trước"'}`})}`});
  root.querySelector('#modal-title').innerHTML=softName(doc.original_name);
}

// Nguồn của từng tin nhắn chỉ có mã tài liệu, nên nhớ lại tên tài liệu đã hỏi
const citationsByMessage=new Map(), docNames=new Map();
export async function rememberCitations(messageId,citations=[]){
  citationsByMessage.set(messageId,citations);
  const missing=[...new Set(citations.map(c=>c.document_id))].filter(id=>!docNames.has(id));
  await Promise.all(missing.map(id=>api.getDocument(id).then(d=>docNames.set(id,d.original_name)).catch(()=>{})));
}

// Gộp các đoạn cùng tài liệu vào một dòng; bấm vào tên tài liệu để đọc đoạn trích
function citationsHtml(citations=[]){
  if(!citations.length) return '';
  const byDoc=new Map();
  for(const c of citations) byDoc.set(c.document_id,[...(byDoc.get(c.document_id)||[]),c]);
  return `<div class="citation-list"><b>Nguồn</b>${[...byDoc].map(([id,list])=>`<details><summary>${icon('file')}<span>${softName(docNames.get(id)||'Tài liệu không lấy được tên')}</span><small>${list.length} đoạn</small></summary>${list.map(c=>`<blockquote><b>Đoạn ${c.rank_order}</b><p>${esc(c.excerpt)}${c.excerpt.length>=400?'…':''}</p></blockquote>`).join('')}</details>`).join('')}</div>`;
}

// AI hay trả lời bằng vài ký hiệu Markdown. Nội dung được esc() trước rồi mới đổi sang thẻ HTML.
function answerHtml(text){
  return esc(text)
    .replace(/\[SOURCE (\d+)\]/gi,'[Đoạn $1]')
    .replace(/^#{1,6} +(.+)$/gm,'<strong>$1</strong>')
    .replace(/\*\*(?=\S)(.+?)\*\*/g,'<strong>$1</strong>')
    .replace(/^( *)[*-] +/gm,'$1• ');
}

// Người học báo nội dung AI sai; app.js nghe sự kiện gửi của mọi form này
export const reportHtml=(type,id)=>`<details class="report-box"><summary>${icon('alert')}<span>Báo nội dung sai</span></summary><form data-report="${type}" data-report-id="${id}"><label>Nội dung sai ở đâu?<textarea class="input" name="reason" rows="2" maxlength="1000" required></textarea></label><button class="btn btn-soft btn-sm" type="submit">Gửi báo cáo</button></form></details>`;

export function messageHtml(m){
  const ai=String(m.role).toUpperCase()==='ASSISTANT';
  return `<div class="message ${ai?'assistant':'user'}"><div class="message-role">${ai?'Trợ lý AI':'Bạn'}</div><div class="bubble">${ai?answerHtml(m.content):esc(m.content)}</div>${ai?citationsHtml(citationsByMessage.get(m.id)):''}${m.created_at?`<small ${m.model_name?`title="Mô hình: ${esc(m.model_name)}"`:''}>${fmtDate(m.created_at,true)}</small>`:''}${ai&&m.id?reportHtml('MESSAGE',m.id):''}</div>`;
}
export const pendingHtml=()=>`<div class="message assistant pending"><div class="message-role">Trợ lý AI</div><div class="bubble"><span class="typing" aria-hidden="true"><i></i><i></i><i></i></span><span data-wait>Đang tìm trong tài liệu và soạn câu trả lời…</span> <span data-wait-time aria-hidden="true"></span></div></div>`;
export const failedHtml=message=>`<div class="message assistant failed"><div class="message-role">Trợ lý AI</div><div class="chat-error" role="alert">${icon('alert')}<p>${esc(message)}</p><button class="btn btn-soft btn-sm" type="button" data-chat-retry>Gửi lại câu hỏi</button></div></div>`;

const chatHead=id=>{
  const c=chatList.find(x=>x.id===id);
  return `<header class="chat-head"><button class="icon-btn" type="button" data-chat-back title="Về danh sách" aria-label="Về danh sách trò chuyện">${icon('arrow')}</button><div><h2>${esc(convoTitle(c))}</h2>${c?.subject?`<p>${esc(c.subject)}</p>`:''}</div>${deleteButton('conversation',id,'cuộc trò chuyện',esc(convoTitle(c)))}</header>`;
};

export async function openConversation(id){
  const panel=document.getElementById('chat-panel');
  if(!panel) return;
  panel.dataset.openId=id;
  panel.closest('.chat-layout').classList.add('is-open');
  document.querySelectorAll('[data-conversation]').forEach(b=>Number(b.dataset.conversation)===id?b.setAttribute('aria-current','true'):b.removeAttribute('aria-current'));
  panel.innerHTML=`${chatHead(id)}<div class="chat-loading" role="status" aria-label="Đang tải tin nhắn"><div class="skeleton line med"></div><div class="skeleton line"></div><div class="skeleton line lg"></div><div class="skeleton line med"></div></div>`;
  let body;
  try{
    // Câu hỏi và câu trả lời được lưu cùng một thời điểm, nên xếp theo id để không bị đảo thứ tự
    const msgs=(await api.messages(id)).sort((a,b)=>a.id-b.id);
    for(const m of msgs) await rememberCitations(m.id,m.citations); // lần lượt, để mỗi tên tài liệu chỉ hỏi một lần
    body=`<div class="chat-messages" data-chat-messages role="log" aria-label="Tin nhắn" tabindex="0">${msgs.map(messageHtml).join('')||`<div class="chat-empty">${emptyState('Đặt câu hỏi đầu tiên','Ví dụ: “Tóm tắt ý chính của chương 1” hoặc “Nguyên nhân của sự kiện này là gì?”')}</div>`}</div>
      <form class="chat-composer" data-chat-form="${id}"><textarea name="question" class="input" rows="1" required aria-label="Câu hỏi" placeholder="Hỏi về tài liệu của bạn"></textarea><button class="btn btn-primary" type="submit">Gửi</button><label class="top-k">Số đoạn AI đọc mỗi câu<input class="input" type="number" name="top_k" min="1" max="20" value="5"></label></form>`;
  }catch(err){
    console.warn('Không tải được tin nhắn.',err);
    body=`<div class="chat-load-error">${emptyState('Không tải được tin nhắn','Kiểm tra kết nối rồi thử lại. Nội dung trò chuyện của bạn vẫn được giữ.','<button class="btn btn-soft" type="button" data-chat-reload>Thử lại</button>')}</div>`;
  }
  if(!panel.isConnected||Number(panel.dataset.openId)!==id) return; // đã mở cuộc khác trong lúc chờ
  panel.innerHTML=chatHead(id)+body;
  revealElements(panel);
  panel.querySelector('[data-chat-messages]')?.scrollTo(0,999999);
}

export async function openQuiz(id){
  const quiz=await api.getQuiz(id), questions=quiz.questions||[];
  quizTitles.set(quiz.id,quiz.title);
  modal({title:quiz.title,wide:true,cls:'modal-quiz',
    body:`<div class="detail-meta">${badge(quiz.status,statusTone(quiz.status))}<span>${quiz.question_count} câu</span><span>Độ khó: ${esc(label(quiz.difficulty))}</span><span>${quizTime(quiz)}</span><span>${esc(label(quiz.generation_mode))}</span><span>Quyền xem: ${esc(label(quiz.visibility))}</span></div>
      ${quiz.description?`<p class="quiz-desc">${esc(quiz.description)}</p>`:''}
      ${questions.length?`<ol class="question-preview">${questions.map(q=>`<li><h3>${esc(q.question_text)}</h3><ul>${(q.options||[]).map(o=>`<li><b>${esc(o.option_key)}</b><span>${esc(o.option_text)}</span></li>`).join('')}</ul></li>`).join('')}</ol>`:'<p class="muted">Quiz này chưa có câu hỏi nên chưa làm được.</p>'}`,
    actions:`${quiz.status!=='PUBLISHED'?button('Xuất bản',{variant:'soft',attrs:`data-publish-quiz="${id}"`}):''}${button('Bắt đầu làm',{attrs:`data-start-quiz="${id}" ${questions.length?'':'disabled'}`})}`});
}

// Thanh hỏi lại nằm ngay trong hộp thoại, để không mất những gì đang nhập ở phía sau
const leaveBar=(text,stay,leave)=>`<div class="leave-bar" data-leave-bar role="alertdialog" aria-label="Xác nhận thoát" hidden><p>${esc(text)}</p><div><button type="button" class="btn btn-soft btn-sm" data-leave-stay>${esc(stay)}</button><button type="button" class="btn btn-danger btn-sm" data-leave-ok>${esc(leave)}</button></div></div>`;
function leaveGuard(isDirty){
  const bar=()=>document.querySelector('#modal-root [data-leave-bar]');
  const bind=root=>{
    root.querySelector('[data-leave-stay]').addEventListener('click',()=>{ bar().hidden=true; root.querySelector('.modal').focus(); });
    root.querySelector('[data-leave-ok]').addEventListener('click',closeModal);
  };
  const beforeClose=()=>{ if(!isDirty()) return true; bar().hidden=false; bar().querySelector('[data-leave-stay]').focus(); return false; };
  return {bind,beforeClose};
}

const clockText=s=>`${pad2(Math.floor(s/60))}:${pad2(s%60)}`;

/* ── Làm bài: cả đề nằm trong một form, mỗi lúc chỉ hiện một câu ── */
export async function startQuiz(id){
  const data=await api.startAttempt(id), total=data.questions.length;
  const guard=leaveGuard(()=>true);
  let timer=null;
  const root=modal({title:quizTitles.get(data.quiz_id)||'Làm quiz',wide:true,cls:'modal-exam',beforeClose:guard.beforeClose,onClose:()=>clearInterval(timer),
    body:`<form id="attempt-form" data-attempt-id="${data.attempt_id}" novalidate>
      <div class="attempt-head"><p><b data-answered>0</b> trên ${total} câu đã trả lời</p><p class="attempt-clock" data-clock>${data.duration_minutes?`${icon('clock')}<span>Còn <b>${clockText(data.duration_minutes*60)}</b></span>`:'Không giới hạn thời gian'}</p><div class="attempt-bar" aria-hidden="true"><i></i></div><span class="sr-only" role="status" data-clock-say></span></div>
      <nav class="attempt-nav" aria-label="Chọn câu">${data.questions.map((q,i)=>`<button type="button" data-goto="${i}" aria-label="Câu ${i+1}">${i+1}</button>`).join('')}</nav>
      <div class="attempt-questions">${data.questions.map((q,i)=>`<fieldset tabindex="-1" ${i?'hidden':''}><legend><small>Câu ${i+1} trên ${total}</small>${esc(q.question_text)}</legend>${q.options.map(o=>`<label class="quiz-option"><input type="radio" name="q_${q.id}" value="${o.id}"><b>${esc(o.option_key)}</b><span>${esc(o.option_text)}</span></label>`).join('')}</fieldset>`).join('')}</div>
      <p class="form-error" data-form-error role="alert" hidden></p>
      <div class="attempt-blank" data-blank-bar role="alert" hidden><p></p><div><button type="button" class="btn btn-soft btn-sm" data-goto-blank>Làm tiếp</button><button type="submit" class="btn btn-primary btn-sm" data-submit-anyway>Nộp luôn</button></div></div>
      ${leaveBar('Thoát bây giờ thì các câu đã chọn sẽ mất và bài không được chấm.','Làm tiếp','Thoát, bỏ bài này')}
      <div class="attempt-foot">${button('Câu trước',{variant:'soft',attrs:'type="button" data-step="-1"'})}${button('Câu tiếp',{variant:'soft',attrs:'type="button" data-step="1"'})}${button('Nộp bài',{attrs:'type="submit" data-submit-main'})}</div></form>`});
  guard.bind(root);

  const form=root.querySelector('#attempt-form'), sets=[...form.querySelectorAll('fieldset')], nav=[...form.querySelectorAll('[data-goto]')];
  const blankBar=form.querySelector('[data-blank-bar]'), isDone=f=>Boolean(f.querySelector(':checked'));
  let at=0;
  const sync=()=>{
    const done=sets.filter(isDone).length;
    form.querySelector('[data-answered]').textContent=done;
    form.querySelector('.attempt-bar i').style.width=`${total?done/total*100:0}%`;
    nav.forEach((b,i)=>{ const ok=isDone(sets[i]); b.classList.toggle('done',ok); b.setAttribute('aria-label',`Câu ${i+1}, ${ok?'đã trả lời':'chưa trả lời'}`); if(i===at) b.setAttribute('aria-current','true'); else b.removeAttribute('aria-current'); });
    form.querySelector('[data-step="-1"]').disabled=at===0;
    form.querySelector('[data-step="1"]').disabled=at>=total-1;
    // Còn câu để làm thì "Câu tiếp" là nút nổi, tới câu cuối hoặc làm đủ thì tới lượt "Nộp bài"
    const finish=at>=total-1||done===total;
    form.querySelector('[data-submit-main]').className=`btn btn-${finish?'primary':'ghost'}`;
    form.querySelector('[data-step="1"]').className=`btn btn-${finish?'soft':'primary'}`;
  };
  const go=i=>{ at=Math.max(0,Math.min(total-1,i)); sets.forEach((f,k)=>{f.hidden=k!==at;}); blankBar.hidden=true; sync(); sets[at]?.focus({preventScroll:true}); root.querySelector('.modal').scrollTo({top:0}); };
  nav.forEach((b,i)=>b.addEventListener('click',()=>go(i)));
  form.querySelectorAll('[data-step]').forEach(b=>b.addEventListener('click',()=>go(at+Number(b.dataset.step))));
  form.querySelector('[data-goto-blank]').addEventListener('click',()=>go(sets.findIndex(f=>!isDone(f))));
  form.addEventListener('change',()=>{ blankBar.hidden=true; sync(); });
  // Enter trên một đáp án chuyển sang câu tiếp, tránh lỡ tay nộp bài
  form.addEventListener('keydown',e=>{ if(e.key==='Enter'&&e.target.type==='radio'){ e.preventDefault(); e.target.checked=true; sync(); if(at<total-1) go(at+1); } });
  sync();

  if(data.duration_minutes){
    const end=Date.now()+data.duration_minutes*60000, clock=form.querySelector('[data-clock]'), say=form.querySelector('[data-clock-say]');
    let warned=false;
    timer=setInterval(()=>{
      const left=Math.max(0,Math.ceil((end-Date.now())/1000));
      clock.classList.toggle('low',left<=60);
      if(left<=60&&left>0&&!warned){ warned=true; say.textContent='Còn một phút'; }
      if(left) clock.querySelector('b').textContent=clockText(left);
      else{ clearInterval(timer); 
        clock.querySelector('span:last-child').textContent='Hết giờ'; say.textContent='Hết giờ, bài đang được nộp';
        sets.forEach(f=>{f.disabled=true;});
        form.dataset.timeUp='1';
        const submit=form.querySelector('[data-submit-main]');
        if(!submit.disabled) form.requestSubmit(submit);
      }
    },500);
  }
}

/* ── Bộ thẻ: .flip-inner xoay, hai mặt thẻ chồng lên nhau trong cùng ô lưới nên thẻ luôn cao đủ chữ ── */
export async function openDeck(id){
  const deck=await api.getDeck(id), cards=deck.cards||[];
  const root=modal({title:deck.title,wide:true,cls:'modal-deck',
    body:`<div class="detail-meta">${badge(deck.status,statusTone(deck.status))}<span>${cards.length} thẻ</span><span>${esc(label(deck.generation_mode))}</span><span>Quyền xem: ${esc(label(deck.visibility))}</span></div>
      ${cards.length?`<p class="deck-tip">Bấm vào thẻ để lật.</p><div class="flash-grid">${cards.map(c=>`<button type="button" class="flashcard-mini" aria-pressed="false"><span class="flip-inner"><span class="face face-front"><small>Mặt trước</small><strong>${esc(c.front_text)}</strong></span><span class="face face-back" aria-hidden="true"><small>Mặt sau</small><strong>${esc(c.back_text)}</strong>${c.hint?`<em>Gợi ý: ${esc(c.hint)}</em>`:''}</span></span></button>`).join('')}</div>`:'<p class="muted">Bộ thẻ này chưa có thẻ nào.</p>'}`});
  root.querySelectorAll('.flashcard-mini').forEach(b=>b.addEventListener('click',()=>{
    const on=b.classList.toggle('flipped');
    b.setAttribute('aria-pressed',on);
    b.querySelector('.face-front').setAttribute('aria-hidden',on);
    b.querySelector('.face-back').setAttribute('aria-hidden',!on);
  }));
}

// Thứ tự khớp rating 0–3 của backend
const RATINGS=[['Quên','Không nhớ ra'],['Khó','Nhớ ra chậm'],['Nhớ','Nhớ đúng'],['Dễ','Nhớ ngay']];

// onClose(n): n là số thẻ đã chấm, để trang cập nhật lại số thẻ đến hạn
export async function reviewDue({onClose}={}){
  const cards=await api.dueCards(100);
  if(!cards.length){ toast('Hôm nay không còn thẻ nào đến hạn.','success'); return; }
  let i=0, started=0;
  const tally=[0,0,0,0];
  const root=modal({title:'Ôn thẻ đến hạn',cls:'modal-review',onClose:()=>onClose?.(i),body:'<div data-review></div>'});
  const box=root.querySelector('[data-review]');
  const show=()=>{
    const c=cards[i];
    box.innerHTML=`<div class="review-progress"><p role="status">Thẻ <b>${i+1}</b> trên ${cards.length}</p><div class="attempt-bar" aria-hidden="true"><i style="width:${i/cards.length*100}%"></i></div></div>
      <div class="review-card" data-review-card><div class="flip-inner">
        <div class="face face-front review-front"><small>Câu hỏi</small><h3>${esc(c.front_text)}</h3>${c.hint?`<p>Gợi ý: ${esc(c.hint)}</p>`:''}<button type="button" class="btn btn-primary" data-reveal-answer>Hiện đáp án</button></div>
        <div class="face face-back review-back" inert><small>${esc(c.front_text)}</small><h3>${esc(c.back_text)}</h3><button type="button" class="btn" data-hide-answer>Xem lại câu hỏi</button></div></div></div>
      <div class="review-foot"><p class="review-hint">Thử tự trả lời trước khi lật thẻ.</p><div class="review-rate" role="group" aria-label="Bạn nhớ thẻ này thế nào?" tabindex="-1"><p>Bạn nhớ thẻ này thế nào?</p><div class="rating-grid">${RATINGS.map(([name,text],r)=>`<button type="button" class="rating r-${r}" data-rate="${r}" data-card="${c.id}"><b>${name}</b><small>${text}</small></button>`).join('')}</div>${reportHtml('FLASHCARD',c.id)}</div></div>`;
    started=performance.now();
    const card=box.querySelector('[data-review-card]'), rate=box.querySelector('.review-rate'), rates=[...box.querySelectorAll('[data-rate]')];
    const flip=on=>{
      card.classList.toggle('flipped',on);
      card.querySelector('.review-front').inert=on; card.querySelector('.review-back').inert=!on;
      if(!on) return card.querySelector('[data-reveal-answer]').focus();
      rate.classList.add('show'); // đã xem đáp án thì nút chấm ở lại, kể cả khi lật về câu hỏi
      rate.focus({preventScroll:true});
      rate.scrollIntoView({block:'nearest'});
    };
    card.querySelector('[data-reveal-answer]').addEventListener('click',()=>flip(true));
    card.querySelector('[data-hide-answer]').addEventListener('click',()=>flip(false));
    rates.forEach(b=>b.addEventListener('click',async()=>{
      rates.forEach(x=>{x.disabled=true;});
      try{
        await api.reviewCard(c.id,{rating:Number(b.dataset.rate),response_time_ms:Math.round(performance.now()-started)});
      }catch(err){
        rates.forEach(x=>{x.disabled=false;});
        toast(err.status?'Chưa lưu được lần chấm này. Thử lại sau ít phút.':'Không kết nối được máy chủ. Kiểm tra mạng rồi chấm lại.','danger');
        return;
      }
      i++; tally[b.dataset.rate]++;
      if(!box.isConnected) return onClose?.(i); // đã đóng hộp trong lúc lưu
      if(i<cards.length) return show();
      closeModal();
      toast(`Đã ôn xong ${cards.length} thẻ. ${RATINGS.map(([name],r)=>tally[r]&&`${name} ${tally[r]}`).filter(Boolean).join(', ')}.`,'success',6000);
    }));
    if(matchMedia('(pointer: fine)').matches) card.querySelector('[data-reveal-answer]').focus({preventScroll:true});
  };
  show();
}

const TASK_STATUSES=['PENDING','IN_PROGRESS','COMPLETED','SKIPPED'];

export async function openPlan(id,{onClose}={}){
  const [p,subjects]=await Promise.all([api.getStudyPlan(id),getSubjects().catch(()=>[])]);
  const subjectName=subjects.find(s=>s.id===p.subject_id)?.name, today=isoDay(), end=p.exam_date||p.start_date;
  const byDay=new Map();
  p.tasks.forEach(t=>byDay.set(t.task_date,[...(byDay.get(t.task_date)||[]),t]));
  if(p.tasks.length&&today>=p.start_date&&today<=end&&!byDay.has(today)) byDay.set(today,[]);
  const days=[...byDay].sort(([a],[b])=>a<b?-1:1), past=days.filter(([day])=>day<today), next=days.filter(([day])=>day>=today);
  const dayHtml=([day,tasks])=>`<section class="day ${day===today?'today-page':''}" data-day><header><h3>${day===today?'<em>Hôm nay</em>':''}${new Intl.DateTimeFormat('vi-VN',{weekday:'long',day:'numeric',month:'long'}).format(localDay(day))}</h3>${day===p.exam_date?'<span class="exam-flag">Ngày thi</span>':''}<small data-day-count></small></header>
    ${tasks.length?tasks.map(t=>taskRow(t,subjectName)).join(''):'<p class="muted">Hôm nay không có nhiệm vụ nào.</p>'}</section>`;
  const root=modal({title:p.title,wide:true,cls:'modal-plan',onClose,
    body:`<div class="detail-meta">${badge(p.status,statusTone(p.status))}<span>${dayText(p.start_date)} đến ${dayText(end)}</span><span>${p.daily_minutes} phút mỗi ngày${targetText(p)}</span></div>
      ${p.tasks.length?`<div class="plan-progress"><p role="status" data-plan-count></p><div class="attempt-bar" aria-hidden="true"><i></i></div></div>
      <div class="task-list">${past.length?`<details class="past-days" ${next.length?'':'open'}><summary data-past-count></summary>${past.map(dayHtml).join('')}</details>`:''}${next.map(dayHtml).join('')}</div>`:'<p class="muted">Kế hoạch này chưa có nhiệm vụ nào.</p>'}`});
  syncPlan(root);
}

// Control là nhóm nút chọn, vẫn giữ .task-status và data-task để app.js gắn sự kiện như với <select> cũ
function taskRow(t,subjectName){
  const {source,tip}=taskSource(t,subjectName), title=esc(taskTitle(t.title));
  const line=sourceLine(t), note=line?line[2]:t.description;
  return `<article class="task-row" data-status="${t.status}"><div class="task-main"><span class="task-source" ${tip?`title="${esc(tip)}"`:''}>${esc(source)}</span><h4>${title}</h4>${note?`<p>${esc(note)}</p>`:''}<small>${span(Number(t.estimated_minutes)||0)}</small></div>
    <fieldset class="task-state"><legend class="sr-only">Trạng thái: ${title}</legend>${TASK_STATUSES.map(s=>`<label class="is-${s.toLowerCase()}"><input type="radio" class="task-status" name="task_${t.id}" data-task="${t.id}" value="${s}" ${t.status===s?'checked':''}><span>${esc(label(s))}</span></label>`).join('')}</fieldset></article>`;
}

// Đếm lại số việc theo data-status của từng dòng; app.js gọi lại sau khi lưu trạng thái
export function syncPlan(root){
  const list=root.querySelector('.task-list');
  if(!list) return;
  // Việc bỏ qua không còn phải làm nên không tính là còn dở
  const count=el=>{ const rows=[...el.querySelectorAll('.task-row')].map(r=>r.dataset.status); return {all:rows.length,done:rows.filter(s=>s==='COMPLETED').length,left:rows.filter(s=>s==='PENDING'||s==='IN_PROGRESS').length}; };
  const total=count(list), past=list.querySelector('.past-days');
  root.querySelector('[data-plan-count]').innerHTML=`Đã xong <b>${total.done}</b> trên ${total.all} nhiệm vụ`;
  root.querySelector('.plan-progress i').style.width=`${total.done/total.all*100}%`;
  list.querySelectorAll('[data-day]').forEach(day=>{ const n=count(day); day.querySelector('[data-day-count]').textContent=!n.all?'':n.left?`Còn ${n.left} việc`:n.done?'Đã xong hết':'Đã bỏ qua'; });
  if(past){ const n=count(past); past.querySelector('[data-past-count]').textContent=`${past.querySelectorAll('[data-day]').length} ngày đã qua, ${n.left?`còn ${n.left} việc chưa xong`:'không còn việc nào'}`; }
}

// Form modal factories
const COVER_COLORS=[['#C8643B','Đất nung'],['#E3A93C','Mật ong'],['#78967A','Xô thơm'],['#3C5A40','Xanh rêu'],['#4F7183','Xanh khói'],['#8A5A73','Mận chín'],['#B84A3A','Đỏ gạch']];
export async function createSubjectModal(subject=null){
  const color=subjectColor(subject);
  const root=modal({title:subject?'Sửa môn học':'Tạo môn học',body:`<form id="subject-form" data-id="${subject?.id||''}" class="stack-form" novalidate>
    <div class="cover-preview" style="--c:${color}" aria-hidden="true"><b>${esc(subject?.name||'Tên môn học')}</b></div>
    <div class="field"><label for="subject-name">Tên môn học</label><input class="input" id="subject-name" name="name" required maxlength="150" placeholder="Ví dụ: Lịch sử Việt Nam" aria-describedby="subject-name-msg" value="${esc(subject?.name||'')}"><p class="field-msg" id="subject-name-msg" data-hint=""></p></div>
    <label>Mô tả<textarea class="input" name="description" rows="3" placeholder="Không bắt buộc">${esc(subject?.description||'')}</textarea></label>
    <div class="field"><label for="subject-color">Màu bìa</label><div class="cover-colors">${COVER_COLORS.map(([hex,label])=>`<button type="button" data-cover="${hex}" style="--c:${hex}" title="${label}" aria-label="Màu ${label}" aria-pressed="${hex===color.toUpperCase()}"></button>`).join('')}<input class="input color-input" id="subject-color" name="color_hex" type="color" value="${color}" title="Chọn màu khác"></div></div>
    <p class="form-error" data-form-error role="alert" hidden></p>
    <button class="btn btn-primary btn-block" type="submit">${subject?'Lưu thay đổi':'Tạo môn học'}</button></form>`});
  const form=root.querySelector('#subject-form'), preview=root.querySelector('.cover-preview'), {name,color_hex}=form.elements;
  const sync=()=>{
    preview.style.setProperty('--c',color_hex.value);
    preview.firstElementChild.textContent=name.value.trim()||'Tên môn học';
    root.querySelectorAll('[data-cover]').forEach(b=>b.setAttribute('aria-pressed',b.dataset.cover.toLowerCase()===color_hex.value.toLowerCase()));
  };
  form.addEventListener('input',sync);
  root.querySelectorAll('[data-cover]').forEach(b=>b.addEventListener('click',()=>{ color_hex.value=b.dataset.cover; sync(); }));
  name.focus();
}

export async function uploadModal(){
  const root=modal({title:'Tải tài liệu lên',body:`<form id="upload-form" class="stack-form" novalidate>
    <div class="field"><label class="drop" for="upload-file">${icon('file')}<b data-file-name>Chọn tệp hoặc kéo thả vào đây</b><small data-file-note>PDF, DOCX, PPTX, TXT hoặc MD</small><input id="upload-file" name="file" type="file" accept=".pdf,.docx,.pptx,.txt,.md" required aria-describedby="upload-file-msg"></label><p class="field-msg" id="upload-file-msg" data-hint=""></p></div>
    <label>Môn học${await subjectSelect()}</label>
    <label class="switch-row"><input type="checkbox" name="process_now" checked><span>Xử lý ngay sau khi tải lên</span></label>
    <p class="form-error" data-form-error role="alert" hidden></p>
    <button class="btn btn-primary btn-block" type="submit">Tải lên</button><div class="upload-progress" data-upload-progress><i></i></div></form>`});
  const input=root.querySelector('#upload-file');
  input.addEventListener('change',()=>{
    const file=input.files[0];
    root.querySelector('.drop').classList.toggle('has-file',Boolean(file));
    root.querySelector('[data-file-name]').textContent=file?.name||'Chọn tệp hoặc kéo thả vào đây';
    root.querySelector('[data-file-note]').textContent=file?`${fmtBytes(file.size)}. Bấm để chọn tệp khác`:'PDF, DOCX, PPTX, TXT hoặc MD';
  });
}
export async function conversationModal(){
  const [docs,subjectHtml]=await Promise.all([api.listDocuments({limit:100,offset:0}).then(r=>r.items,()=>null),subjectSelect()]);
  const picker=docs===null?'<p class="muted">Không tải được danh sách tài liệu. Bạn vẫn tạo được cuộc trò chuyện theo môn.</p>'
    :docs.length?`<div class="doc-pick">${docs.map(d=>`<label><input type="checkbox" name="document_ids" value="${d.id}"><span>${softName(d.original_name)}</span>${String(d.status).toUpperCase()==='READY'?'':badge(d.status,statusTone(d.status))}</label>`).join('')}</div>`
    :'<p class="muted">Bạn chưa có tài liệu nào. Hãy tải tài liệu lên trước để AI có nội dung trả lời.</p>';
  const root=modal({title:'Cuộc trò chuyện mới',body:`<form id="conversation-form" class="stack-form" novalidate>
    <label>Tên cuộc trò chuyện<input class="input" name="title" maxlength="300" placeholder="Ví dụ: Ôn tập chương 1"></label>
    <label>Môn học${subjectHtml}</label>
    <fieldset class="field"><legend>Tài liệu để hỏi</legend>${picker}<p class="field-msg" data-scope role="status"></p></fieldset>
    <p class="form-error" data-form-error role="alert" hidden></p>
    <button class="btn btn-primary btn-block" type="submit">Tạo cuộc trò chuyện</button></form>`});
  // Nói rõ AI sẽ tìm ở đâu, đúng theo cách backend chọn nguồn
  const form=root.querySelector('#conversation-form'), scope=root.querySelector('[data-scope]');
  const sync=()=>{
    const n=form.querySelectorAll('[name=document_ids]:checked').length, subject=form.elements.subject_id;
    scope.textContent=n?`AI chỉ tìm trong ${n} tài liệu đã chọn.`:subject.value?`Chưa chọn tài liệu: AI tìm trong mọi tài liệu của môn ${subject.selectedOptions[0].text}.`:'Chưa chọn tài liệu: AI tìm trong toàn bộ tài liệu của bạn.';
  };
  form.addEventListener('input',sync); sync();
}
// Danh sách tài liệu sẵn sàng để đánh dấu. Backend từ chối tài liệu không thuộc môn đã chọn,
// nên filterDocs chỉ bày tài liệu của môn đó. Trả về số tài liệu đang bày và số đã chọn.
const readyDocs=async()=>((await api.listDocuments({limit:100,offset:0})).items||[]).filter(d=>String(d.status||'').toUpperCase()==='READY');
const docPick=(docs,chosen=[])=>docs.length?`<div class="doc-pick">${docs.map(d=>`<label data-subject="${d.subject_id??''}"><input type="checkbox" name="document_ids" value="${d.id}" ${chosen.includes(d.id)?'checked':''}><span>${softName(d.original_name)}</span></label>`).join('')}</div>`:'';
function filterDocs(form,subject){
  const rows=[...form.querySelectorAll('.doc-pick label')];
  rows.forEach(row=>{ row.hidden=Boolean(subject)&&row.dataset.subject!==subject; if(row.hidden) row.querySelector('input').checked=false; });
  const shown=rows.filter(r=>!r.hidden).length;
  if(rows.length) rows[0].parentElement.hidden=!shown;
  return {shown,picked:rows.filter(r=>r.querySelector('input').checked).length};
}

const QUIZ_MODES=[
  ['v5','Bám sát tài liệu','Lấy câu hỏi thẳng từ nội dung tài liệu, tạo nhanh. Từ 1 đến 5 câu.','Nên dùng'],
  ['normal','AI tự soạn','AI đọc tài liệu rồi viết câu hỏi. Chậm hơn, tối đa 50 câu.'],
  ['weak','Chủ đề yếu','Tập trung vào phần bạn hay làm sai.'],
  ['adaptive','Thích ứng','Ưu tiên phần bạn chưa nắm vững qua các lần làm trước.'],
  ['due','Đến hạn ôn','Hỏi lại các phần đã tới lịch ôn hôm nay.'],
];
const optionList=(items,value)=>items.map(([v,text])=>`<option value="${v}" ${v===value?'selected':''}>${text}</option>`).join('');
const LEVELS=[['MEDIUM','Vừa'],['EASY','Dễ'],['HARD','Khó']], VISIBILITIES=[['PRIVATE','Riêng tư'],['UNLISTED','Ai có liên kết'],['PUBLIC','Công khai']];

// values: giá trị đã nhập lần trước, dùng khi mở lại form sau một lần tạo hỏng
// Chỉ ba kiểu này bắt buộc chọn môn, theo quiz_service.py ở backend
export const needsSubject=mode=>['weak','adaptive','due'].includes(mode);

export async function generateQuizModal(values={}){
  const x={mode:'v5',title:'Quiz ôn tập',subject_id:selectedSubject(),document_ids:[],question_count:5,difficulty:'MEDIUM',subject_family:'general',max_per_section:2,duration_minutes:15,visibility:'PRIVATE',...values};
  const [subjectHtml,ready]=await Promise.all([subjectSelect('subject_id',x.subject_id,false),readyDocs()]);
  const root=modal({title:'Tạo quiz bằng AI',cls:'modal-form',body:`<form id="generate-quiz-form" class="stack-form" novalidate>
    <fieldset class="field"><legend>Kiểu tạo</legend><div class="mode-pick">${QUIZ_MODES.map(([v,name,text,tag])=>`<label><input type="radio" name="mode" value="${v}" ${v===x.mode?'checked':''}><span><b>${name}${tag?` <em>${tag}</em>`:''}</b><small>${text}</small></span></label>`).join('')}</div></fieldset>
    <div class="field"><label for="gq-title">Tiêu đề</label><input class="input" id="gq-title" name="title" required maxlength="300" value="${esc(x.title)}"><p class="field-msg" id="generate-quiz-title-msg" data-hint=""></p></div>
    <div class="field"><label>Môn học <small data-subject-note></small>${subjectHtml}</label><p class="field-msg" id="generate-quiz-subject_id-msg" data-hint=""></p></div>
    <fieldset class="field"><legend>Tài liệu nguồn</legend>${docPick(ready,x.document_ids)}<p class="field-msg" data-scope role="status"></p><p class="field-msg" id="generate-quiz-document_ids-msg" data-hint=""></p></fieldset>
    <div class="two-col"><div class="field"><label for="gq-count">Số câu</label><input class="input" id="gq-count" type="number" name="question_count" min="1" max="5" value="${x.question_count}"><p class="field-msg" id="generate-quiz-question_count-msg" data-hint=""></p></div>
      <label>Độ khó<select class="input" name="difficulty">${optionList(LEVELS,x.difficulty)}</select></label></div>
    <div class="two-col"><div class="field"><label for="gq-time">Thời lượng (phút)</label><input class="input" id="gq-time" type="number" name="duration_minutes" min="1" value="${x.duration_minutes??''}" placeholder="Để trống là không giới hạn"><p class="field-msg" id="generate-quiz-duration_minutes-msg" data-hint=""></p></div>
      <label data-v5-only>Quyền xem<select class="input" name="visibility">${optionList(VISIBILITIES,x.visibility)}</select></label></div>
    <div class="two-col" data-v5-only><label>Nhóm môn<select class="input" name="subject_family">${optionList([['general','Chung'],['history','Lịch sử'],['economics','Kinh tế'],['biology','Sinh học'],['physics','Vật lý'],['geography','Địa lý']],x.subject_family)}</select></label>
      <div class="field"><label for="gq-section">Số câu tối đa mỗi phần</label><input class="input" id="gq-section" type="number" name="max_per_section" min="1" max="50" value="${x.max_per_section}"><p class="field-msg" id="generate-quiz-max_per_section-msg" data-hint=""></p></div></div>
    <p class="form-error" data-form-error role="alert" hidden></p>
    <button class="btn btn-primary btn-block" type="submit">Tạo quiz</button>
    <p class="doc-next" data-wait role="status" hidden></p></form>`});

  const form=root.querySelector('#generate-quiz-form'), e=form.elements, scope=form.querySelector('[data-scope]');
  const sync=()=>{
    const v5=e.mode.value==='v5', subject=e.subject_id.value;
    form.querySelectorAll('[data-v5-only]').forEach(el=>{el.hidden=!v5;});
    e.question_count.max=v5?5:50;
    const must=needsSubject(e.mode.value);
    form.querySelector('[data-subject-note]').textContent=must?'':'(không bắt buộc)';
    e.subject_id.options[0].textContent=must?'Chọn môn học':'Không gắn môn học';
    const {shown,picked:n}=filterDocs(form,subject);
    scope.textContent=!ready.length?'Bạn chưa có tài liệu nào sẵn sàng. Hãy tải lên và xử lý tài liệu trước.'
      :!shown?'Môn này chưa có tài liệu nào sẵn sàng.'
      :n?`Đã chọn ${n} tài liệu.`
      :v5?'Chọn ít nhất một tài liệu.'
      :e.mode.value==='normal'?`Chưa chọn tài liệu: AI dùng mọi tài liệu ${subject?'của môn này':'của bạn'}.`:'Không bắt buộc. AI tự tìm phần tài liệu phù hợp trong môn.';
  };
  form.addEventListener('input',sync); sync();
}

/* ── Tạo quiz thủ công: nhập từng câu, hoặc dán JSON. Hai cách cùng cho ra một mảng questions ── */
const EXAMPLE_QUESTIONS=JSON.stringify([{question_text:'Ví dụ: Khái niệm nào đúng?',difficulty:'MEDIUM',points:1,options:['A','B','C','D'].map((k,i)=>({option_key:k,option_text:`Đáp án ${k}`,is_correct:i===0,position:i+1}))}],null,2);
let questionUid=0;

function questionEditor(q={}){
  const id=++questionUid, options=Array.isArray(q.options)?q.options:[];
  return `<article class="q-edit" data-q="${id}"><div class="q-edit-head"><h3></h3><label>Độ khó<select class="input" data-f="difficulty">${optionList(LEVELS,q.difficulty||'MEDIUM')}</select></label><button type="button" class="icon-btn danger" data-remove-question title="Xóa câu này" aria-label="Xóa câu này">${icon('trash')}</button></div>
    <label>Nội dung câu hỏi<textarea class="input" rows="2" data-f="text">${esc(q.question_text||'')}</textarea></label>
    <fieldset class="field"><legend>Đáp án <small>(bấm vào chữ cái để chọn đáp án đúng)</small></legend>${['A','B','C','D'].map((k,i)=>{const o=options[i]||{}; return `<div class="q-option"><label title="Chọn ${k} là đáp án đúng"><input type="radio" name="correct_${id}" value="${i}" ${o.is_correct===true?'checked':''} aria-label="${k} là đáp án đúng"><b>${k}</b></label><input class="input" data-f="option" aria-label="Đáp án ${k}" value="${esc(o.option_text||'')}"></div>`;}).join('')}</fieldset>
    <label>Giải thích<textarea class="input" rows="2" data-f="explanation" placeholder="Không bắt buộc">${esc(q.explanation||'')}</textarea></label>
    <p class="field-msg field-error" data-q-error role="alert" hidden></p></article>`;
}

// Kiểm tra theo đúng điều kiện của backend. Trả về câu lỗi hoặc '' nếu hợp lệ.
function questionProblem(q){
  if(!q||typeof q!=='object'||Array.isArray(q)) return 'không đúng dạng một câu hỏi';
  const text=v=>typeof v==='string'&&v.trim(), options=q.options;
  if(!text(q.question_text)) return 'chưa có nội dung câu hỏi';
  if(!Array.isArray(options)||options.length!==4) return 'cần đúng 4 đáp án';
  const blank=options.filter(o=>!text(o?.option_text)).length;
  if(blank) return `còn ${blank} đáp án để trống`;
  if(new Set(options.map(o=>o.option_text.trim())).size!==4) return 'có hai đáp án giống nhau';
  if(new Set(options.map(o=>o.option_key)).size!==4||options.some(o=>!/^[ABCD]$/.test(o.option_key))) return 'bốn đáp án phải có option_key là A, B, C và D';
  if(options.some(o=>!Number.isInteger(o.position)||o.position<1||o.position>4)) return 'position của đáp án phải là số từ 1 đến 4';
  if(new Set(options.map(o=>o.position)).size!==4) return 'position của bốn đáp án phải khác nhau';
  if(options.filter(o=>o.is_correct===true).length!==1) return 'cần chọn đúng một đáp án đúng';
  if(q.difficulty!=null&&!['EASY','MEDIUM','HARD'].includes(q.difficulty)) return 'difficulty phải là EASY, MEDIUM hoặc HARD';
  if(q.points!=null&&!(Number(q.points)>0)) return 'points phải lớn hơn 0';
  return '';
}
function parseQuestions(text){
  let data;
  try{ data=JSON.parse(text); }catch{ throw new Error('JSON chưa đúng cú pháp. Kiểm tra dấu phẩy, dấu ngoặc và dấu nháy kép.'); }
  if(!Array.isArray(data)) throw new Error('JSON phải là một danh sách câu hỏi, nằm trong dấu [ ].');
  return data;
}

let readQuestions=()=>null;
// Trả về mảng questions để gửi đi, hoặc null nếu còn lỗi (lỗi đã hiện trong form)
export const readManualQuestions=()=>readQuestions();

export async function manualQuizModal(){
  const subjectHtml=await subjectSelect();
  let dirty=false;
  const guard=leaveGuard(()=>dirty);
  const root=modal({title:'Tạo quiz thủ công',wide:true,cls:'modal-manual',beforeClose:guard.beforeClose,body:`<form id="manual-quiz-form" class="stack-form" novalidate>
    <div class="field"><label for="mq-title">Tiêu đề</label><input class="input" id="mq-title" name="title" required maxlength="300" value="Quiz thủ công"><p class="field-msg" id="manual-quiz-title-msg" data-hint=""></p></div>
    <label>Môn học${subjectHtml}</label>
    <div class="field"><label for="mq-topic">Chủ đề</label><select class="input" id="mq-topic" name="section_id" aria-describedby="mq-topic-msg"></select><p class="field-msg" id="mq-topic-msg" role="status"></p></div>
    <div class="two-col"><label>Độ khó<select class="input" name="difficulty">${optionList([...LEVELS,['MIXED','Trộn']],'MEDIUM')}</select></label><label>Quyền xem<select class="input" name="visibility">${optionList(VISIBILITIES,'PRIVATE')}</select></label></div>
    <div class="q-mode" role="group" aria-label="Cách nhập câu hỏi"><button type="button" data-q-mode="form" aria-pressed="true">Nhập từng câu</button><button type="button" data-q-mode="json" aria-pressed="false">Nhập JSON (nâng cao)</button></div>
    <div data-q-form><div class="q-list"></div>${button('Thêm câu hỏi',{variant:'soft',iconName:'plus',attrs:'type="button" data-add-question'})}</div>
    <div class="field" data-q-json hidden><label for="mq-json">Danh sách câu hỏi dạng JSON</label><textarea class="input code-input" id="mq-json" name="questions" rows="14" spellcheck="false" aria-describedby="manual-quiz-questions-msg"></textarea><p class="field-msg" id="manual-quiz-questions-msg" data-hint="Mỗi câu cần đúng 4 đáp án A, B, C, D và một đáp án có is_correct là true.">Mỗi câu cần đúng 4 đáp án A, B, C, D và một đáp án có is_correct là true.</p></div>
    <p class="form-error" data-form-error role="alert" hidden></p>
    ${leaveBar('Đóng bây giờ thì các câu hỏi đã nhập sẽ mất.','Nhập tiếp','Đóng, bỏ câu hỏi')}
    <button class="btn btn-primary btn-block" type="submit">Tạo quiz</button></form>`});
  guard.bind(root);

  const form=root.querySelector('#manual-quiz-form'), list=form.querySelector('.q-list'), json=form.elements.questions;
  const raw=new Map(); // câu gốc khi nạp từ JSON, để giữ các trường form không có ô nhập
  const cards=()=>[...list.children];
  const number=()=>cards().forEach((c,i)=>{ c.querySelector('h3').textContent=`Câu ${i+1}`; c.querySelector('[data-remove-question]').hidden=cards().length<2; });
  const add=(q={difficulty:form.elements.difficulty.value==='MIXED'?'MEDIUM':form.elements.difficulty.value})=>{ list.insertAdjacentHTML('beforeend',questionEditor(q)); raw.set(list.lastElementChild.dataset.q,q); number(); return list.lastElementChild; };
  const read=card=>{
    const base=raw.get(card.dataset.q)||{}, f=n=>card.querySelector(`[data-f="${n}"]`).value.trim(), correct=card.querySelector('input[type=radio]:checked')?.value;
    const q={...base,question_text:f('text'),difficulty:f('difficulty'),points:base.points??1,options:[...card.querySelectorAll('[data-f="option"]')].map((el,i)=>({...base.options?.[i],option_key:'ABCD'[i],option_text:el.value.trim(),is_correct:String(i)===correct,position:i+1}))};
    if(f('explanation')) q.explanation=f('explanation'); else delete q.explanation;
    return q;
  };
  const isBlank=()=>cards().every(c=>[...c.querySelectorAll('[data-f]')].every(el=>el.dataset.f==='difficulty'||!el.value.trim())&&!c.querySelector(':checked:not(option)'));
  const jsonError=message=>{ const msg=form.querySelector('#manual-quiz-questions-msg'); msg.classList.toggle('field-error',Boolean(message)); msg.textContent=message||msg.dataset.hint; json.toggleAttribute('aria-invalid',false); if(message){ json.setAttribute('aria-invalid','true'); json.focus(); } };
  let mode='form';
  const show=next=>{
    mode=next;
    form.querySelector('[data-q-form]').hidden=mode!=='form';
    form.querySelector('[data-q-json]').hidden=mode!=='json';
    form.querySelectorAll('[data-q-mode]').forEach(b=>b.setAttribute('aria-pressed',b.dataset.qMode===mode));
  };
  // Đổi cách nhập thì mang theo những gì đã có
  form.querySelectorAll('[data-q-mode]').forEach(b=>b.addEventListener('click',()=>{
    if(b.dataset.qMode===mode) return;
    jsonError('');
    if(mode==='form'){ json.value=isBlank()?EXAMPLE_QUESTIONS:JSON.stringify(cards().map(read),null,2); return show('json'); }
    if(json.value.trim()&&json.value!==EXAMPLE_QUESTIONS){
      let data;
      try{ data=parseQuestions(json.value); }catch(err){ return jsonError(err.message); }
      const bad=data.findIndex(q=>!q||typeof q!=='object'||(Array.isArray(q.options)&&(q.options.length>4||q.options.some((o,i)=>o?.option_key&&o.option_key!=='ABCD'[i]))));
      if(bad>=0) return jsonError(`Câu ${bad+1} không đưa vào form được. Mỗi câu cần 4 đáp án xếp theo thứ tự A, B, C, D.`);
      list.innerHTML=''; raw.clear(); data.forEach(q=>add(q)); if(!data.length) add();
    }
    show('form');
  }));
  form.querySelector('[data-add-question]').addEventListener('click',()=>{ add().querySelector('[data-f="text"]').focus(); dirty=true; });
  list.addEventListener('click',e=>{ const b=e.target.closest('[data-remove-question]'); if(!b) return; const card=b.closest('[data-q]'), near=card.nextElementSibling||card.previousElementSibling; card.remove(); number(); near?.querySelector('[data-f="text"]').focus(); });
  form.addEventListener('input',e=>{
    dirty=true;
    const err=e.target.closest('[data-q]')?.querySelector('[data-q-error]'); if(err) err.hidden=true;
    if(e.target===json) jsonError('');
  });

  readQuestions=()=>{
    if(mode==='json'){
      let data;
      try{ data=parseQuestions(json.value); }catch(err){ jsonError(err.message); return null; }
      if(!data.length){ jsonError('Cần ít nhất một câu hỏi.'); return null; }
      const bad=data.findIndex(questionProblem);
      if(bad>=0){ jsonError(`Câu ${bad+1}: ${questionProblem(data[bad])}.`); return null; }
      return data;
    }
    const questions=cards().map(read);
    let first=null;
    cards().forEach((card,i)=>{
      const problem=questionProblem(questions[i]), msg=card.querySelector('[data-q-error]');
      msg.hidden=!problem;
      msg.innerHTML=problem?`${icon('alert')}<span>Câu ${i+1} ${esc(problem)}.</span>`:'';
      if(problem&&!first) first=card;
    });
    if(!first) return questions;
    first.scrollIntoView({block:'center'});
    ([...first.querySelectorAll('[data-f="text"],[data-f="option"]')].find(el=>!el.value.trim())||first.querySelector('input[type=radio]')).focus({preventScroll:true});
    return null;
  };
  const subject=form.elements.subject_id, topic=form.elements.section_id, topicMsg=form.querySelector('#mq-topic-msg');
  const loadTopics=async()=>{
    const sid=subject.value;
    topic.innerHTML='<option value="">Không gắn chủ đề</option>'; topic.disabled=true;
    topicMsg.textContent=sid?'Đang tải chủ đề…':'Chọn môn học để kết quả được tính vào trang Phân tích.';
    if(!sid) return;
    const topics=await api.topicMastery(sid).then(r=>r.topics.filter(t=>t.has_content),()=>null);
    if(subject.value!==sid) return; // đã đổi sang môn khác trong lúc tải
    topic.disabled=!topics?.length;
    topic.insertAdjacentHTML('beforeend',(topics||[]).map(t=>`<option value="${t.section_id}">${esc(taskTitle(t.title))}</option>`).join(''));
    topicMsg.textContent=!topics?'Chưa tải được chủ đề. Vẫn tạo được quiz, điểm chỉ tính cho cả môn.':topics.length?'Chọn chủ đề thì kết quả được ghi vào sổ điểm của chủ đề đó.':'Môn này chưa có chủ đề, điểm chỉ tính cho cả môn.';
  };
  subject.addEventListener('change',loadTopics); loadTopics();
  // Đổi độ khó của quiz thì các câu đang theo mức cũ đổi theo, câu đã chỉnh riêng giữ nguyên
  const level=form.elements.difficulty;
  let oldLevel=level.value;
  level.addEventListener('change',()=>{
    if(level.value!=='MIXED') list.querySelectorAll('[data-f="difficulty"]').forEach(el=>{ if(el.value===oldLevel) el.value=level.value; });
    oldLevel=level.value;
  });
  add();
}

export async function generateDeckModal(){
  const [subjectHtml,ready]=await Promise.all([subjectSelect(),readyDocs()]);
  const root=modal({title:'Tạo bộ thẻ bằng AI',cls:'modal-form',body:`<form id="generate-deck-form" class="stack-form" novalidate>
    <div class="field"><label for="gd-title">Tiêu đề</label><input class="input" id="gd-title" name="title" required maxlength="300" value="Flashcards ôn tập"><p class="field-msg" id="generate-deck-title-msg" data-hint=""></p></div>
    <label>Môn học${subjectHtml}</label>
    <fieldset class="field"><legend>Tài liệu nguồn</legend>${docPick(ready)}<p class="field-msg" data-scope role="status"></p></fieldset>
    <div class="field"><label for="gd-count">Số thẻ</label><input class="input" id="gd-count" type="number" name="card_count" min="1" max="100" value="20"><p class="field-msg" id="generate-deck-card_count-msg" data-hint="Từ 1 đến 100 thẻ. Càng nhiều thẻ, AI soạn càng lâu.">Từ 1 đến 100 thẻ. Càng nhiều thẻ, AI soạn càng lâu.</p></div>
    <p class="form-error" data-form-error role="alert" hidden></p>
    <button class="btn btn-primary btn-block" type="submit">Tạo bộ thẻ</button>
    <p class="doc-next" data-wait role="status" hidden></p></form>`});
  const form=root.querySelector('#generate-deck-form'), scope=form.querySelector('[data-scope]');
  const sync=()=>{
    const subject=form.elements.subject_id.value, {shown,picked}=filterDocs(form,subject);
    scope.textContent=!ready.length?'Bạn chưa có tài liệu nào sẵn sàng. Hãy tải lên và xử lý tài liệu trước.'
      :!shown?'Môn này chưa có tài liệu nào sẵn sàng.'
      :picked?`Đã chọn ${picked} tài liệu.`:`Chưa chọn tài liệu: AI dùng mọi tài liệu ${subject?'của môn này':'của bạn'}.`;
  };
  form.addEventListener('input',sync); sync();
}

export async function generatePlanModal(){
  const subjectHtml=await subjectSelect();
  const root=modal({title:'Tạo kế hoạch học',cls:'modal-form',body:`<form id="generate-plan-form" class="stack-form" novalidate>
    <div class="field"><label for="gp-title">Tiêu đề</label><input class="input" id="gp-title" name="title" required maxlength="300" value="Kế hoạch ôn thi"><p class="field-msg" id="generate-plan-title-msg" data-hint=""></p></div>
    <div class="field"><label>Môn học${subjectHtml}</label><p class="field-msg" data-scope role="status"></p></div>
    <div class="two-col"><div class="field"><label for="gp-start">Ngày bắt đầu</label><input class="input" id="gp-start" type="date" name="start_date" value="${isoDay()}" required><p class="field-msg" id="generate-plan-start_date-msg" data-hint=""></p></div>
      <div class="field"><label for="gp-exam">Ngày thi</label><input class="input" id="gp-exam" type="date" name="exam_date" value="${isoDay(new Date(Date.now()+14*864e5))}" required><p class="field-msg" id="generate-plan-exam_date-msg" data-hint=""></p></div></div>
    <div class="two-col"><div class="field"><label for="gp-minutes">Số phút học mỗi ngày</label><input class="input" id="gp-minutes" type="number" name="daily_minutes" min="1" max="720" value="60"><p class="field-msg" id="generate-plan-daily_minutes-msg" data-hint=""></p></div>
      <div class="field"><label for="gp-target">Mục tiêu điểm (thang 10)</label><input class="input" id="gp-target" type="number" name="target_score" min="1" max="10" step="0.5" placeholder="Không bắt buộc" aria-describedby="generate-plan-target_score-msg"><p class="field-msg" id="generate-plan-target_score-msg" data-hint="Chủ đề còn xa mục tiêu được xếp học trước.">Chủ đề còn xa mục tiêu được xếp học trước.</p></div></div>
    <p class="doc-next" data-sum role="status"></p>
    <p class="form-error" data-form-error role="alert" hidden></p>
    <button class="btn btn-primary btn-block" type="submit">Tạo kế hoạch</button></form>`});
  const form=root.querySelector('#generate-plan-form'), e=form.elements;
  const sync=()=>{
    form.querySelector('[data-scope]').textContent=e.subject_id.value?'Chia lịch cho mọi tài liệu đã sẵn sàng của môn này.':'Không gắn môn thì chia lịch cho mọi tài liệu đã sẵn sàng của bạn.';
    const n=e.start_date.value&&e.exam_date.value?daysBetween(e.start_date.value,e.exam_date.value)+1:0, min=Number(e.daily_minutes.value), sum=form.querySelector('[data-sum]');
    sum.hidden=!(n>0&&min>0);
    sum.textContent=`${n} ngày, mỗi ngày khoảng ${span(min)}.`;
  };
  form.addEventListener('input',sync); sync();
}
export async function publishCommunityModal(){
  const [quizzes,decks]=await Promise.all([api.listQuizzes({limit:100}),api.listDecks(100)]);
  const deckFirst=!quizzes.length&&decks.length>0;
  const options=items=>items.map(x=>`<option value="${x.id}">${esc(x.title)}</option>`).join('')||'<option value="">Chưa có gì để chia sẻ</option>';
  const root=modal({title:'Chia sẻ lên cộng đồng',cls:'modal-form',body:`<form id="community-form" class="stack-form" novalidate>
    <label>Loại<select class="input" name="resource_type" data-resource-type><option value="QUIZ">Quiz</option><option value="FLASHCARD_DECK" ${deckFirst?'selected':''}>Bộ thẻ</option></select></label>
    <label class="${deckFirst?'hidden':''}">Quiz<select class="input" name="quiz_id" data-quiz-select>${options(quizzes)}</select></label>
    <label class="${deckFirst?'':'hidden'}" data-deck-label>Bộ thẻ<select class="input" name="flashcard_deck_id">${options(decks)}</select></label>
    <label>Tiêu đề bài chia sẻ<input class="input" name="title" maxlength="300"></label>
    <label>Mô tả<textarea class="input" name="description" rows="3" placeholder="Không bắt buộc. Ví dụ: dùng cho bài giữa kỳ, chương 1 đến 3"></textarea></label>
    <p class="doc-next" data-share-note></p>
    <p class="form-error" data-form-error role="alert" hidden></p>
    <button class="btn btn-primary btn-block" type="submit">Chia sẻ</button></form>`});
  // Backend để trống tiêu đề nếu không nhập, nên điền sẵn tên của quiz hoặc bộ thẻ đang chọn
  const form=root.querySelector('#community-form'), e=form.elements;
  let typed=false;
  const sync=()=>{
    const deck=e.resource_type.value==='FLASHCARD_DECK', pick=deck?e.flashcard_deck_id:e.quiz_id;
    if(!typed) e.title.value=pick.value?pick.selectedOptions[0].text:'';
    form.querySelector('[data-share-note]').textContent=!pick.value?`Bạn chưa có ${deck?'bộ thẻ':'quiz'} nào. Hãy tạo trước rồi quay lại chia sẻ.`
      :deck?'Bộ thẻ sẽ chuyển sang công khai: ai cũng xem và sao chép được. Tài liệu gốc không được chia sẻ.'
      :'Quiz sẽ được xuất bản và chuyển sang công khai: ai cũng xem và sao chép được. Tài liệu gốc không được chia sẻ.';
    form.querySelector('[type=submit]').disabled=!pick.value;
  };
  e.title.addEventListener('input',()=>{ typed=e.title.value!==''; });
  form.addEventListener('change',sync); sync();
}
// Nội dung tệp theo đúng những gì backend ghi ra
const EXPORT_CONTENT={
  QUIZ:'Tệp gồm câu hỏi, các lựa chọn, lời giải thích. Đáp án đúng có dấu * ở cuối.',
  FLASHCARD_DECK:'Tệp gồm mặt trước và mặt sau của từng thẻ.',
  STUDY_PLAN:'Tệp gồm ngày, tên nhiệm vụ và số phút của từng việc.',
};
export async function exportModal(){
  const [quizzes,decks,plans]=await Promise.all([api.listQuizzes({limit:100}),api.listDecks(100),api.listStudyPlans()]);
  const groups=[['QUIZ',quizzes],['FLASHCARD_DECK',decks],['STUDY_PLAN',plans]].map(([type,items])=>(items||[]).map(x=>({type,id:x.id,title:x.title||EXPORT_KINDS[type]})));
  const any=groups.some(g=>g.length);
  // Tên trùng nhau thì thêm số để phân biệt
  const option=(r,_,all)=>`<option value="${esc(`${r.type}:${r.id}`)}">${esc(r.title)}${all.filter(x=>x.title===r.title).length>1?` (số ${r.id})`:''}</option>`;
  const options=any?groups.filter(g=>g.length).map(g=>`<optgroup label="${EXPORT_KINDS[g[0].type]}">${g.map(option).join('')}</optgroup>`).join(''):'<option value="" disabled selected>Chưa có gì để xuất</option>';
  const root=modal({title:'Tạo bản xuất',cls:'modal-form',body:`<form id="export-form" class="stack-form" novalidate>
    <div class="field"><label for="ex-resource">Nội dung cần xuất</label><select class="input" id="ex-resource" name="resource" required aria-describedby="ex-note">${options}</select><p class="field-msg" id="ex-note" role="status"></p></div>
    <fieldset class="field"><legend>Định dạng</legend><div class="mode-pick format-pick"><label><input type="radio" name="file_format" value="DOCX" checked><span><b>DOCX</b><small>Mở bằng Word, sửa lại được</small></span></label><label><input type="radio" name="file_format" value="PDF"><span><b>PDF</b><small>Hợp để in và gửi cho người khác</small></span></label></div></fieldset>
    <p class="form-error" data-form-error role="alert" hidden></p>
    <button class="btn btn-primary btn-block" type="submit" ${any?'':'disabled'}>Tạo tệp</button></form>`});
  const form=root.querySelector('#export-form');
  const sync=()=>{ form.querySelector('#ex-note').textContent=any?EXPORT_CONTENT[form.elements.resource.value.split(':')[0]]:'Hãy tạo một quiz, bộ thẻ hoặc kế hoạch học trước rồi quay lại đây.'; };
  form.addEventListener('change',sync); sync();
}

export async function renderRoute(route){
 const clean=route.replace(/^#?/,'')||'/';
 if(!isAuthed()) return {html:landing(),publicPage:true,route:'/'};
 let content, page={};
 switch(clean){
  case '/': page=await dashboard(); content=page.html; break; case '/subjects': content=await subjectsView(); break; case '/documents': content=await documentsView(); break; case '/chat': content=await chatView(); break; case '/quizzes': content=await quizzesView(); break; case '/flashcards': content=await flashcardsView(); break; case '/study-plans': content=await studyPlansView(); break; case '/analytics': content=await analyticsView(); break; case '/community': content=await communityView(); break; case '/exports': content=await exportsView(); break; case '/notifications': content=await notificationsView(); break; case '/profile': content=await profileView(); break; case '/developer': content=developerView(); break; default: content=`<div class="paper-empty">${emptyState('Không tìm thấy trang',`Không có trang nào ở địa chỉ ${clean}`,button('Về tổng quan',{attrs:'onclick="location.hash=\'#\/\'"'}))}</div>`;
 }
 return {html:shell(content,clean,{topAction:page.topAction,cls:page.scene?'dash':''}),route:clean,scene:page.scene};
}

export function hydrateVisuals(){ revealElements(); initTilt(); }
