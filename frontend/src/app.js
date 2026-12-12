import { api } from "./api.js";
import { state, saveAuth, saveUi, logoutLocal, isAuthed } from "./state.js";
import {
  toast,
  setBusy,
  closeModal,
  confirmModal,
  modal,
  skeletonCards,
  esc,
  icon,
} from "./ui.js";
import {
  renderRoute,
  hydrateVisuals,
  authModal,
  createSubjectModal,
  uploadModal,
  conversationModal,
  generateQuizModal,
  generateDeckModal,
  generatePlanModal,
  publishCommunityModal,
  exportModal,
  openDocument,
  docErrorText,
  openConversation,
  rememberCitations,
  messageHtml,
  pendingHtml,
  failedHtml,
  openQuiz,
  startQuiz,
  openDeck,
  reviewDue,
  openPlan,
} from "./views.js";
import { startLanding } from "./landing-scene.js";
import { startDashboard } from "./dashboard-scene.js";

const app = document.getElementById("app");
let renderId = 0;
let shownRoute = null;
let stopScene = null; // hàm dừng cảnh 3D của trang đang mở (Landing hoặc Tổng quan)
let onLanding = false;
let planChanged = false; // vừa đổi trạng thái nhiệm vụ trong hộp kế hoạch

function currentRoute() {
  return location.hash.replace(/^#/, "") || "/";
}

// Phải khớp mốc 1080px của sidebar trong styles.css
const SIDEBAR_OVERLAY_QUERY = "(max-width: 1080px)";
function usesOverlaySidebar() {
  return window.matchMedia(SIDEBAR_OVERLAY_QUERY).matches;
}
function setSidebarDrawer(open) {
  saveUi({ sidebarOpen: open });
  document.querySelector(".sidebar")?.classList.toggle("open", open);
  document.querySelector(".mobile-scrim")?.classList.toggle("show", open);
  document.body.classList.toggle(
    "sidebar-drawer-open",
    open && usesOverlaySidebar(),
  );
  document
    .querySelector("[data-sidebar-toggle]")
    ?.setAttribute("aria-expanded", String(open));
  if (open) document.querySelector("[data-sidebar-collapse]")?.focus();
}
function closeSidebarDrawer() {
  setSidebarDrawer(false);
  document.querySelector("[data-sidebar-toggle]")?.focus();
}
function setSidebarCollapsed(collapsed) {
  saveUi({ sidebarCollapsed: collapsed, sidebarOpen: false });
  document
    .querySelector(".app-shell")
    ?.classList.toggle("sidebar-collapsed", collapsed);
  document.querySelector(".sidebar")?.classList.remove("open");
  document.querySelector(".mobile-scrim")?.classList.remove("show");
  const label = collapsed ? "Mở rộng thanh bên" : "Thu gọn thanh bên";
  const btn = document.querySelector("[data-sidebar-collapse]");
  btn?.setAttribute("aria-label", label);
  btn?.setAttribute("title", label);
}

async function render() {
  const id = ++renderId;
  const route = currentRoute();
  app.classList.add("is-changing");
  // Chuyển trang mà dữ liệu về chậm thì hiện khung xương thay cho trang cũ
  const waiting = setTimeout(() => {
    const content = document.querySelector(".app-shell .content");
    if (id !== renderId || !content || route === shownRoute) return;
    leaveScene();
    content.className = "content";
    content.innerHTML = skeletonCards(6);
    app.classList.remove("is-changing");
  }, 250);
  try {
    const result = await renderRoute(route);
    if (id !== renderId) return;
    const previous = shownRoute;
    const wasLanding = onLanding;
    leaveScene();
    shownRoute = route;
    app.innerHTML = result.html;
    const landingEl = app.querySelector(".landing");
    onLanding = Boolean(landingEl);
    if (landingEl) stopScene = startLanding(landingEl);
    else if (result.scene)
      stopScene = startDashboard(app.querySelector(".dash"), result.scene);
    // Sang trang khác thì về đầu trang; tải lại chính trang đó thì giữ chỗ đang xem
    if (previous !== null && (previous !== route || wasLanding !== onLanding))
      window.scrollTo({ top: 0, behavior: "instant" });
    if (landingEl) scrollToSection(route);
    bindEvents();
    hydrateVisuals();
    requestAnimationFrame(() => app.classList.remove("is-changing"));
    if (isAuthed()) updateTopbarStatus();
  } catch (e) {
    console.error(e);
    leaveScene();
    onLanding = false;
    app.innerHTML = `<main class="fatal"><h1>Không thể tải trang</h1><p>${esc(e.message)}</p><button class="btn btn-primary" onclick="location.reload()">Thử lại</button></main>`;
    toast(e.message || "Có lỗi xảy ra", "danger");
  } finally {
    clearTimeout(waiting);
  }
}

// Dừng cảnh 3D và trả bộ nhớ GPU trước khi phần tử chứa nó bị thay
function leaveScene() {
  stopScene?.();
  stopScene = null;
}

function scrollToSection(route) {
  if (!route.startsWith("/")) document.getElementById(route)?.scrollIntoView();
}

async function updateTopbarStatus() {
  const el = document.querySelector("[data-health-text]");
  const dot = document.querySelector(".pulse-dot");
  if (!el) return;
  try {
    const h = await api.health();
    el.textContent = h.status === "ok" ? "Đã kết nối" : "Máy chủ đang gặp sự cố";
    el.title = `Backend ${h.status}, DB ${h.database || "n/a"}`;
    dot?.classList.toggle("bad", h.status !== "ok");
  } catch {
    el.textContent = "Không kết nối được máy chủ";
    dot?.classList.add("bad");
  }
  try {
    const n = await api.notifications(true);
    document
      .querySelector("[data-notif-dot]")
      ?.classList.toggle("show", n.length > 0);
  } catch {}
}

function bindEvents() {
  const on = (sel, event, fn) =>
    document
      .querySelectorAll(sel)
      .forEach((el) => el.addEventListener(event, fn));
  on("[data-sidebar-toggle]", "click", () =>
    setSidebarDrawer(
      !document.querySelector(".sidebar")?.classList.contains("open"),
    ),
  );
  on("[data-sidebar-close]", "click", () => setSidebarDrawer(false));
  on("[data-sidebar-collapse]", "click", () => {
    // Trong ngăn kéo, nút này dùng để đóng
    if (usesOverlaySidebar()) return closeSidebarDrawer();
    setSidebarCollapsed(
      !document
        .querySelector(".app-shell")
        ?.classList.contains("sidebar-collapsed"),
    );
  });
  on(".sidebar .nav-link", "click", () => {
    if (usesOverlaySidebar()) setSidebarDrawer(false);
  });
  on(
    "[data-go-notifications]",
    "click",
    () => (location.hash = "#/notifications"),
  );
  on("[data-logout]", "click", logout);
  on("[data-open-login]", "click", () => {
    authModal("login");
    bindModalEvents();
  });
  on("[data-open-register]", "click", () => {
    authModal("register");
    bindModalEvents();
  });

  on("[data-create-subject]", "click", () =>
    createSubjectModal().then(bindModalEvents),
  );
  on("[data-edit-subject]", "click", (e) => {
    try {
      createSubjectModal(JSON.parse(e.currentTarget.dataset.editSubject)).then(
        bindModalEvents,
      );
    } catch {}
  });
  on("[data-delete-subject]", "click", deleteSubject);
  on("[data-open-subject]", "click", (e) => {
    saveUi({ selectedSubjectId: Number(e.currentTarget.dataset.openSubject) });
    location.hash = "#/analytics";
  });

  on("[data-upload-document],[data-quick-upload]", "click", () =>
    uploadModal()
      .then(bindModalEvents)
      .catch((err) => toast(serverMessage(err), "danger")),
  );
  on("[data-doc-id]", "click", (e) =>
    openDocument(Number(e.currentTarget.dataset.docId))
      .then(bindModalEvents)
      .catch((err) => toast(serverMessage(err), "danger")),
  );
  on("[data-process-doc]", "click", processDoc);
  on("[data-delete-doc]", "click", deleteDoc);

  on("[data-new-conversation]", "click", () =>
    conversationModal()
      .then(bindModalEvents)
      .catch((err) => toast(serverMessage(err), "danger")),
  );
  on("[data-conversation]", "click", (e) =>
    showConversation(Number(e.currentTarget.dataset.conversation)),
  );

  on("[data-generate-quiz]", "click", () =>
    generateQuizModal().then(bindModalEvents),
  );
  on("[data-create-quiz]", "click", openManualQuizModal);
  on("[data-quiz-id]", "click", (e) =>
    openQuiz(Number(e.currentTarget.dataset.quizId))
      .then(bindModalEvents)
      .catch((err) => toast(err.message, "danger")),
  );
  on("[data-publish-quiz]", "click", publishQuiz);

  on("[data-generate-deck]", "click", () =>
    generateDeckModal().then(bindModalEvents),
  );
  on("[data-deck-id]", "click", (e) =>
    openDeck(Number(e.currentTarget.dataset.deckId))
      .then(bindModalEvents)
      .catch((err) => toast(err.message, "danger")),
  );
  on("[data-review-due]", "click", () =>
    reviewDue().catch((err) => toast(err.message, "danger")),
  );

  on("[data-generate-plan]", "click", () =>
    generatePlanModal().then(bindModalEvents),
  );
  on("[data-plan-id]", "click", (e) =>
    openPlan(Number(e.currentTarget.dataset.planId), { onClose: planClosed })
      .then(bindModalEvents)
      .catch((err) => toast(err.message, "danger")),
  );
  on("[data-analytics-subject]", "change", (e) => {
    saveUi({ selectedSubjectId: Number(e.target.value) });
    render();
  });

  on("[data-publish-community]", "click", () =>
    publishCommunityModal().then(bindModalEvents),
  );
  on("[data-like-post]", "click", communityLike);
  on("[data-save-post]", "click", communitySave);
  on("[data-fork-post]", "click", communityFork);
  on("[data-create-export]", "click", () =>
    exportModal().then(bindModalEvents),
  );
  on("[data-download-export]", "click", downloadExport);
  on("[data-read-notif]", "click", markRead);

  const profile = document.getElementById("profile-form");
  if (profile) profile.addEventListener("submit", saveProfile);
}

function bindModalEvents() {
  const auth = document.getElementById("auth-form");
  if (auth) {
    auth.addEventListener("submit", submitAuth);
    auth.addEventListener("input", (e) => {
      fieldError(auth, e.target.name, "");
      formError(auth, "");
    });
  }
  document
    .querySelector("[data-toggle-password]")
    ?.addEventListener("click", (e) => {
      const input = document.getElementById("auth-password");
      const show = input.type === "password";
      input.type = show ? "text" : "password";
      e.currentTarget.textContent = show ? "Ẩn" : "Hiện";
      e.currentTarget.setAttribute(
        "aria-label",
        show ? "Ẩn mật khẩu" : "Hiện mật khẩu",
      );
    });
  document
    .querySelector("[data-switch-register]")
    ?.addEventListener("click", (e) => {
      e.preventDefault();
      switchAuth("register");
    });
  document
    .querySelector("[data-switch-login]")
    ?.addEventListener("click", (e) => {
      e.preventDefault();
      switchAuth("login");
    });
  document
    .getElementById("subject-form")
    ?.addEventListener("submit", submitSubject);
  for (const [id, field] of [
    ["subject-form", "name"],
    ["upload-form", "file"],
  ]) {
    const form = document.getElementById(id);
    form?.addEventListener("input", () => {
      fieldError(form, field, "");
      formError(form, "");
    });
  }
  document
    .getElementById("upload-form")
    ?.addEventListener("submit", submitUpload);
  document
    .getElementById("conversation-form")
    ?.addEventListener("submit", submitConversation);
  document
    .getElementById("generate-quiz-form")
    ?.addEventListener("submit", submitGenerateQuiz);
  document
    .getElementById("manual-quiz-form")
    ?.addEventListener("submit", submitManualQuiz);
  document
    .getElementById("generate-deck-form")
    ?.addEventListener("submit", submitGenerateDeck);
  document
    .getElementById("generate-plan-form")
    ?.addEventListener("submit", submitGeneratePlan);
  document
    .getElementById("community-form")
    ?.addEventListener("submit", submitCommunity);
  document
    .getElementById("export-form")
    ?.addEventListener("submit", submitExport);
  document
    .getElementById("attempt-form")
    ?.addEventListener("submit", submitAttempt);
  // Chỉ gắn nút trong hộp thoại: nút cùng tên ở bảng đã được bindEvents gắn, gắn nữa sẽ gửi hai lần
  document
    .querySelectorAll("#modal-root [data-process-doc]")
    .forEach((x) => x.addEventListener("click", processDoc));
  document
    .querySelectorAll("[data-embed-doc]")
    .forEach((x) => x.addEventListener("click", embedDoc));
  document.querySelectorAll("[data-start-quiz]").forEach((x) =>
    x.addEventListener("click", (e) =>
      startQuiz(Number(e.currentTarget.dataset.startQuiz))
        .then(bindModalEvents)
        .catch((err) => toast(err.message, "danger")),
    ),
  );
  document
    .querySelectorAll("[data-publish-quiz]")
    .forEach((x) => x.addEventListener("click", publishQuiz));
  document
    .querySelectorAll(".task-status")
    .forEach((x) => x.addEventListener("change", updateTask));
  const type = document.querySelector("[data-resource-type]");
  if (type)
    type.addEventListener("change", () => {
      const deck = type.value === "FLASHCARD_DECK";
      document
        .querySelector("[data-quiz-select]")
        ?.closest("label")
        ?.classList.toggle("hidden", deck);
      document
        .querySelector("[data-deck-label]")
        ?.classList.toggle("hidden", !deck);
    });
}

// Đổi giữa đăng nhập và đăng ký, giữ lại email đã gõ
function switchAuth(mode) {
  const email = document.querySelector("#auth-form [name=email]")?.value || "";
  authModal(mode, { email });
  bindModalEvents();
}

// Dòng báo lỗi của ô có id <tên form>-<tên ô>-msg, ví dụ auth-email-msg
function fieldError(form, name, message) {
  const input = form.elements[name];
  const msg = document.getElementById(
    `${form.id.replace("-form", "")}-${name}-msg`,
  );
  if (!input || !msg) return;
  if (message) input.setAttribute("aria-invalid", "true");
  else input.removeAttribute("aria-invalid");
  msg.classList.toggle("field-error", Boolean(message));
  msg.innerHTML = message
    ? `${icon("alert")}${esc(message)}`
    : esc(msg.dataset.hint);
}

function formError(form, message) {
  const box = form.querySelector("[data-form-error]");
  box.hidden = !message;
  box.innerHTML = message ? `${icon("alert")}<span>${esc(message)}</span>` : "";
}

const AUTH_MESSAGES = {
  full_name: "Họ và tên cần ít nhất 2 ký tự",
  email: "Email chưa đúng, ví dụ đúng: ten@truong.edu.vn",
  password: "Mật khẩu cần ít nhất 8 ký tự",
};

// Trả về { tên ô: lỗi }; rỗng nghĩa là gửi được
function checkAuth(mode, values) {
  const errors = {};
  if (mode === "register" && values.full_name.length < 2)
    errors.full_name = values.full_name
      ? AUTH_MESSAGES.full_name
      : "Nhập họ và tên của bạn";
  if (!values.email) errors.email = "Nhập email của bạn";
  else if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(values.email))
    errors.email = AUTH_MESSAGES.email;
  if (!values.password) errors.password = "Nhập mật khẩu";
  else if (mode === "register" && values.password.length < 8)
    errors.password = AUTH_MESSAGES.password;
  return errors;
}

// Đổi lỗi của máy chủ (tiếng Anh) thành lỗi từng ô hoặc lỗi chung bằng tiếng Việt
function serverAuthErrors(err) {
  if (err.status === 409)
    return {
      fields: {
        email: "Email này đã có tài khoản. Hãy đăng nhập hoặc dùng email khác.",
      },
    };
  if (err.status === 422 && Array.isArray(err.data?.detail)) {
    const names = err.data.detail.map((d) => d?.loc?.at(-1));
    const fields = Object.fromEntries(
      names.filter((n) => AUTH_MESSAGES[n]).map((n) => [n, AUTH_MESSAGES[n]]),
    );
    if (Object.keys(fields).length) return { fields };
  }
  if (err.status === 401)
    return { form: "Email hoặc mật khẩu không đúng. Kiểm tra lại rồi thử lần nữa." };
  if (err.status === 403)
    return { form: "Tài khoản này đang bị khóa hoặc chưa được kích hoạt." };
  if (!err.status)
    return { form: "Không kết nối được máy chủ. Kiểm tra mạng rồi thử lại." };
  return { form: "Máy chủ đang gặp sự cố. Thử lại sau ít phút." };
}

function showAuthErrors(form, { fields = {}, form: message = "" }) {
  for (const name of Object.keys(AUTH_MESSAGES))
    fieldError(form, name, fields[name] || "");
  formError(form, message);
  form.querySelector('[aria-invalid="true"]')?.focus();
}

async function submitAuth(e) {
  e.preventDefault();
  const form = e.currentTarget;
  const btn = form.querySelector('[type="submit"]');
  if (btn.disabled) return;
  const mode = form.dataset.mode;
  const fd = new FormData(form);
  const values = {
    email: fd.get("email").trim(),
    password: fd.get("password"),
    full_name: (fd.get("full_name") || "").trim(),
  };
  const fields = checkAuth(mode, values);
  showAuthErrors(form, { fields });
  if (Object.keys(fields).length) return;
  const register = mode === "register";
  setBusy(btn, true, register ? "Đang tạo tài khoản…" : "Đang đăng nhập…");
  try {
    const { email, password, full_name } = values;
    const pair = register
      ? await api.register({ email, password, full_name })
      : await api.login({ email, password });
    saveAuth(pair);
    closeModal();
    toast(register ? "Đã tạo tài khoản" : "Đăng nhập thành công", "success");
    if (currentRoute() === "/") await render();
    else location.hash = "#/"; // hashchange sẽ gọi render()
  } catch (err) {
    setBusy(btn, false);
    showAuthErrors(form, serverAuthErrors(err));
  }
}

async function logout() {
  try {
    if (state.auth?.refresh_token) await api.logout(state.auth.refresh_token);
  } catch {}
  logoutLocal();
  location.hash = "#/";
  render();
}

// Lỗi chung cho các thao tác với máy chủ; known là câu riêng cho từng mã lỗi
function serverMessage(err, known = {}) {
  if (known[err.status]) return known[err.status];
  if (!err.status) return "Không kết nối được máy chủ. Kiểm tra mạng rồi thử lại.";
  if (err.status >= 500) return "Máy chủ đang gặp sự cố. Thử lại sau ít phút.";
  return "Chưa thực hiện được. Thử lại sau ít phút.";
}
const docMessage = (err) =>
  err.status === 404
    ? "Tài liệu này không còn nữa. Tải lại trang để cập nhật danh sách."
    : err.status && err.status < 500
      ? docErrorText(err.message)
      : serverMessage(err);

async function submitSubject(e) {
  e.preventDefault();
  const form = e.currentTarget;
  const btn = e.submitter;
  const fd = new FormData(form);
  const payload = {
    name: fd.get("name").trim(),
    description: fd.get("description").trim() || null,
    color_hex: fd.get("color_hex") || null,
  };
  if (!payload.name) {
    fieldError(form, "name", "Nhập tên môn học");
    form.elements.name.focus();
    return;
  }
  setBusy(btn, true, "Đang lưu…");
  try {
    const id = form.dataset.id;
    if (id) await api.updateSubject(id, payload);
    else await api.createSubject(payload);
    closeModal();
    toast(id ? "Đã lưu thay đổi" : `Đã tạo môn ${payload.name}`, "success");
    render();
  } catch (err) {
    setBusy(btn, false);
    if (err.status === 409) {
      fieldError(form, "name", "Bạn đã có môn học tên này. Hãy đặt tên khác.");
      form.elements.name.focus();
    } else
      formError(
        form,
        serverMessage(err, {
          404: "Môn học này không còn nữa. Tải lại trang để cập nhật danh sách.",
          422: "Tên hoặc màu bìa chưa hợp lệ. Tên dài tối đa 150 ký tự.",
        }),
      );
  }
}
async function deleteSubject(e) {
  const id = Number(e.currentTarget.dataset.deleteSubject);
  const name = e.currentTarget
    .closest(".subject-card")
    ?.querySelector("h3")?.textContent;
  const ok = await confirmModal({
    title: name ? `Xóa môn ${name}?` : "Xóa môn học này?",
    text: "Tài liệu, quiz, bộ thẻ, hội thoại và kế hoạch của môn vẫn được giữ, nhưng không còn gắn với môn này. Dữ liệu mức nắm vững và tiến độ của môn sẽ bị xóa. Không thể hoàn tác.",
    confirmLabel: "Xóa môn học",
  });
  if (!ok) return;
  try {
    await api.deleteSubject(id);
    toast("Đã xóa môn học", "success");
    render();
  } catch (err) {
    toast(
      serverMessage(err, { 404: "Môn học này đã được xóa trước đó." }),
      "danger",
    );
    if (err.status === 404) render();
  }
}
async function submitUpload(e) {
  e.preventDefault();
  const form = e.currentTarget;
  const btn = e.submitter;
  const fd = new FormData(form);
  const file = fd.get("file");
  if (!file?.name) {
    fieldError(form, "file", "Chọn một tệp để tải lên");
    form.elements.file.focus();
    return;
  }
  const processNow = fd.get("process_now") === "on";
  setBusy(btn, true, processNow ? "Đang tải lên và xử lý…" : "Đang tải lên…");
  try {
    const doc = await api.uploadDocument({
      file,
      subject_id: fd.get("subject_id") || null,
      process_now: processNow,
    });
    closeModal();
    toast(`Đã tải lên ${doc.original_name}`, "success");
    render();
  } catch (err) {
    // Tệp đã được lưu, chỉ bước xử lý bị lỗi: đóng form để không tải lên lần hai
    if (err.status === 422 && /processing failed/i.test(err.message)) {
      closeModal();
      toast(
        `Đã lưu ${file.name} nhưng chưa xử lý được. ${docErrorText(err.message)}`,
        "warning",
        8000,
      );
      render();
      return;
    }
    setBusy(btn, false);
    if ([400, 413].includes(err.status)) fieldError(form, "file", docMessage(err));
    else formError(form, docMessage(err));
  }
}

// Xử lý có thể mất vài phút. Nếu trong lúc chờ người dùng đã đóng hộp thoại
// hoặc sang trang khác thì không đóng hay vẽ lại thứ họ đang xem.
async function runDocAction(btn, id, busyLabel, action) {
  const route = currentRoute();
  const inModal = Boolean(btn.closest("#modal-root"));
  setBusy(btn, true, busyLabel);
  try {
    toast(await action(), "success");
    if (inModal && btn.isConnected) closeModal();
  } catch (err) {
    const message = docMessage(err);
    setBusy(btn, false);
    if (inModal && btn.isConnected) {
      // Mở lại chi tiết để thấy trạng thái mới, kèm lý do ngay trong hộp thoại
      await openDocument(id)
        .then(bindModalEvents)
        .catch(() => {});
      const box = document.querySelector("#modal-root .modal-doc");
      const shown = box?.querySelector(".form-error:not([hidden])");
      if (box && shown?.textContent !== message) formError(box, message);
    } else toast(message, "danger", 6000);
  }
  // Xử lý hỏng cũng làm đổi trạng thái tài liệu nên vẫn phải tải lại danh sách
  if (currentRoute() === route) render();
}
function processDoc(e) {
  const id = Number(e.currentTarget.dataset.processDoc);
  return runDocAction(e.currentTarget, id, "Đang xử lý…", async () => {
    const r = await api.processDocument(id);
    return `Đã xử lý xong, có ${r.chunks_created} đoạn trích`;
  });
}
function embedDoc(e) {
  const id = Number(e.currentTarget.dataset.embedDoc);
  return runDocAction(e.currentTarget, id, "Đang tạo chỉ mục…", async () => {
    const r = await api.embedDocument(id, false);
    return r.embeddings_created
      ? `Đã tạo chỉ mục cho ${r.embeddings_created} đoạn trích`
      : "Chỉ mục đã đầy đủ, không cần tạo thêm";
  });
}
async function deleteDoc(e) {
  const id = Number(e.currentTarget.dataset.deleteDoc);
  const name = e.currentTarget
    .closest("tr")
    ?.querySelector(".doc-name strong")?.textContent;
  const ok = await confirmModal({
    title: name ? `Xóa ${name}?` : "Xóa tài liệu này?",
    text: "Tệp và các đoạn trích sẽ bị xóa khỏi thư viện của bạn. Không thể hoàn tác.",
    confirmLabel: "Xóa tài liệu",
  });
  if (!ok) return;
  try {
    await api.deleteDocument(id);
    toast("Đã xóa tài liệu", "success");
    render();
  } catch (err) {
    toast(docMessage(err), "danger");
    if (err.status === 404) render();
  }
}

async function submitConversation(e) {
  e.preventDefault();
  const form = e.currentTarget;
  const btn = e.submitter;
  const fd = new FormData(form);
  setBusy(btn, true, "Đang tạo…");
  formError(form, "");
  try {
    const c = await api.createConversation({
      title: fd.get("title").trim() || null,
      subject_id: fd.get("subject_id") ? Number(fd.get("subject_id")) : null,
      document_ids: fd.getAll("document_ids").map(Number),
    });
    closeModal();
    toast("Đã tạo cuộc trò chuyện", "success");
    history.replaceState(null, "", "#/chat");
    await render();
    showConversation(c.id);
  } catch (err) {
    setBusy(btn, false);
    formError(
      form,
      serverMessage(err, {
        400: "Có tài liệu không còn dùng được. Đóng hộp này rồi mở lại để chọn lại.",
        404: "Môn học này không còn nữa. Đóng hộp này rồi mở lại để chọn lại.",
      }),
    );
  }
}

// Các câu hỏi đang chờ AI, theo id cuộc trò chuyện: { question, startedAt }.
// Nhờ vậy rời đi rồi quay lại vẫn thấy câu hỏi đang được trả lời.
const asking = new Map();

async function showConversation(id) {
  await openConversation(id);
  const panel = document.getElementById("chat-panel");
  if (!panel || Number(panel.dataset.openId) !== id) return;
  const form = panel.querySelector("[data-chat-form]");
  form?.addEventListener("submit", submitChat);
  panel
    .querySelector("[data-chat-reload]")
    ?.addEventListener("click", () => showConversation(id));
  const back = panel.querySelector("[data-chat-back]");
  back.addEventListener("click", () => {
    panel.closest(".chat-layout").classList.remove("is-open");
    document.querySelector(`[data-conversation="${id}"]`)?.focus();
  });
  if (form && asking.has(id)) showPending(id);
  // Điện thoại không tự bật bàn phím, chỉ đưa focus vào khung vừa mở
  if (matchMedia("(pointer: fine)").matches && form) form.question.focus();
  else back.focus();
}

const chatForm = (id) => document.querySelector(`[data-chat-form="${id}"]`);
const chatMessages = (id) =>
  chatForm(id)?.parentElement.querySelector("[data-chat-messages]");

function showPending(id) {
  const list = chatMessages(id);
  list.querySelector(".chat-empty")?.remove();
  list.insertAdjacentHTML(
    "beforeend",
    messageHtml({ role: "USER", content: asking.get(id).question }) +
      pendingHtml(),
  );
  list.scrollTo(0, 999999);
  setBusy(chatForm(id).querySelector("[type=submit]"), true, "Đang hỏi…");
  updateWait(id);
}

// AI chạy trên máy chủ có thể mất cả phút: đếm giây để người dùng biết trang không treo
function updateWait(id) {
  const pending = chatMessages(id)?.querySelector(".pending");
  if (!pending) return;
  const seconds = Math.floor((Date.now() - asking.get(id).startedAt) / 1000);
  if (seconds >= 5)
    pending.querySelector("[data-wait-time]").textContent = `${seconds} giây`;
  if (seconds === 20)
    pending.querySelector("[data-wait]").textContent =
      "AI vẫn đang soạn, câu dài có thể mất hơn một phút. Bạn có thể xem trang khác rồi quay lại.";
}

function submitChat(e) {
  e.preventDefault();
  const form = e.currentTarget;
  const id = Number(form.dataset.chatForm);
  const question = form.question.value.trim();
  if (!question || asking.has(id)) return;
  form.question.value = "";
  askQuestion(id, question, Number(form.top_k.value || 5));
}

async function askQuestion(id, question, topK) {
  asking.set(id, { question, startedAt: Date.now() });
  showPending(id);
  const timer = setInterval(() => updateWait(id), 1000);
  let html;
  let failed = false;
  try {
    const r = await api.ask(id, {
      question,
      input_mode: "TEXT",
      top_k: topK,
    });
    await rememberCitations(r.assistant_message_id, r.citations);
    html = messageHtml({
      id: r.assistant_message_id,
      role: "ASSISTANT",
      content: r.answer,
      model_name: r.model_name,
      created_at: new Date().toISOString(),
    });
  } catch (err) {
    failed = true;
    html = failedHtml(
      err.status === 404
        ? "Cuộc trò chuyện này không còn nữa. Tải lại trang để cập nhật danh sách."
        : err.status === 422
          ? "Câu hỏi chưa gửi được. Kiểm tra số đoạn AI đọc, từ 1 đến 20."
          : // AI quá giờ cũng về trình duyệt như lỗi mạng, nên không khẳng định là mất mạng
            "Chưa nhận được câu trả lời. Máy chủ AI có thể đang bận hoặc mất kết nối.",
    );
  }
  clearInterval(timer);
  asking.delete(id);

  const list = chatMessages(id);
  if (!list) {
    if (failed) toast("Một câu hỏi trong AI Chat chưa được trả lời", "danger");
    else toast("AI đã trả lời câu hỏi của bạn", "success");
    // Đang mở lại đúng cuộc này và chưa tải xong tin nhắn
    if (document.getElementById("chat-panel")?.dataset.openId === String(id))
      showConversation(id);
    return;
  }
  const pending = list.querySelector(".pending");
  const asked = pending.previousElementSibling;
  pending.insertAdjacentHTML("afterend", html);
  pending.remove();
  setBusy(chatForm(id).querySelector("[type=submit]"), false);
  if (failed) {
    const error = asked.nextElementSibling;
    error.querySelector("[data-chat-retry]").addEventListener("click", () => {
      if (asking.has(id)) return;
      asked.remove();
      error.remove();
      askQuestion(id, question, Number(chatForm(id).top_k.value || 5));
    });
  }
  // Đưa câu hỏi lên đầu khung để đọc câu trả lời từ dòng đầu
  list.scrollTo({ top: asked.offsetTop - 16, behavior: "smooth" });
}

function openManualQuizModal() {
  modal({
    title: "Tạo quiz thủ công",
    body: `<form id="manual-quiz-form" class="stack-form"><label>Tiêu đề<input class="input" name="title" required value="Quiz thủ công"></label><label>Subject ID (tuỳ chọn)<input class="input" type="number" name="subject_id" min="1"></label><div class="two-col"><label>Độ khó<select class="input" name="difficulty"><option>MEDIUM</option><option>EASY</option><option>HARD</option><option>MIXED</option></select></label><label>Visibility<select class="input" name="visibility"><option>PRIVATE</option><option>UNLISTED</option><option>PUBLIC</option></select></label></div><label>Questions JSON<textarea class="input code-input" name="questions" rows="13">[\n  {\n    "question_text": "Ví dụ: Khái niệm nào đúng?",\n    "difficulty": "MEDIUM",\n    "points": 1,\n    "options": [\n      {"option_key":"A","option_text":"Đáp án A","is_correct":true,"position":1},\n      {"option_key":"B","option_text":"Đáp án B","is_correct":false,"position":2},\n      {"option_key":"C","option_text":"Đáp án C","is_correct":false,"position":3},\n      {"option_key":"D","option_text":"Đáp án D","is_correct":false,"position":4}\n    ]\n  }\n]</textarea></label><button class="btn btn-primary" type="submit">Tạo quiz</button></form>`,
  });
  bindModalEvents();
}
async function submitManualQuiz(e) {
  e.preventDefault();
  const btn = e.submitter;
  setBusy(btn, true);
  const fd = new FormData(e.currentTarget);
  try {
    const payload = {
      title: fd.get("title"),
      difficulty: fd.get("difficulty"),
      visibility: fd.get("visibility"),
      subject_id: fd.get("subject_id") ? Number(fd.get("subject_id")) : null,
      document_ids: [],
      questions: JSON.parse(fd.get("questions")),
    };
    await api.createQuiz(payload);
    closeModal();
    toast("Đã tạo quiz thủ công", "success");
    render();
  } catch (err) {
    toast(err.message, "danger");
    setBusy(btn, false);
  }
}
async function submitGenerateQuiz(e) {
  e.preventDefault();
  const btn = e.submitter;
  const form = e.currentTarget;
  setBusy(btn, true, "Đang tạo quiz…");

  const fd = new FormData(form);
  const mode = String(fd.get("mode") || "v5");
  const subjectId = fd.get("subject_id") ? Number(fd.get("subject_id")) : null;
  const documentIds = [
    ...form.querySelectorAll('select[name="document_ids"] option:checked'),
  ]
    .map((option) => Number(option.value))
    .filter(Number.isFinite);
  const questionCount = Number(fd.get("question_count") || 5);
  const difficulty = String(fd.get("difficulty") || "MEDIUM");
  const durationMinutes = fd.get("duration_minutes")
    ? Number(fd.get("duration_minutes"))
    : null;

  try {
    if (mode === "v5") {
      if (!subjectId) throw new Error("Quiz V5 cần chọn môn học.");
      if (!documentIds.length)
        throw new Error("Quiz V5 cần chọn ít nhất một tài liệu READY.");

      const payload = {
        title: fd.get("title"),
        subject_id: subjectId,
        document_ids: documentIds,
        question_count: Math.max(1, Math.min(5, questionCount)),
        difficulty,
        duration_minutes: durationMinutes,
        visibility: String(fd.get("visibility") || "PRIVATE"),
        subject_family: String(fd.get("subject_family") || "general"),
        max_per_section: Number(fd.get("max_per_section") || 2),
      };

      await api.generateQuizV5(payload);
      closeModal();
      toast("Quiz V5 deterministic đã được tạo", "success");
      render();
      return;
    }

    const payload = {
      title: fd.get("title"),
      subject_id: subjectId,
      document_ids: documentIds,
      question_count: questionCount,
      difficulty,
      duration_minutes: durationMinutes,
    };

    const fn =
      mode === "weak"
        ? api.generateWeakQuiz
        : mode === "adaptive"
          ? api.generateAdaptiveQuiz
          : mode === "due"
            ? api.generateDueQuiz
            : api.generateQuiz;

    await fn(payload);
    closeModal();
    toast("AI quiz đã được tạo", "success");
    render();
  } catch (err) {
    console.error("[SSA quiz generation failed]", {
      status: err?.status,
      message: err?.message,
      data: err?.data,
      mode,
      subjectId,
      documentIds,
    });

    const status = err?.status || "—";
    const detail = esc(err?.message || "Không có chi tiết lỗi từ backend");
    const hint =
      Number(err?.status) === 422
        ? "Quiz V5 chỉ lưu khi tạo đủ số câu hợp lệ từ tài liệu đã chọn. Hãy chọn tài liệu READY khác hoặc giảm số câu."
        : Number(err?.status) === 502
          ? "Backend đã nhận request nhưng pipeline AI/quality-gate không tạo được dữ liệu hợp lệ."
          : "Kiểm tra môn học, tài liệu nguồn và terminal backend để xác định nguyên nhân.";

    modal({
      title: "Không tạo được quiz",
      body: `<div class="quiz-error-panel"><div class="quiz-error-status"><span>HTTP</span><strong>${esc(status)}</strong></div><div><span class="eyebrow">Chi tiết backend</span><p class="quiz-error-detail">${detail}</p><p class="muted">${esc(hint)}</p></div></div>`,
      actions: `<button class="btn btn-primary" data-modal-close>Đóng</button>`,
    });
    toast(`Tạo quiz thất bại (HTTP ${status})`, "danger");
    setBusy(btn, false);
  }
}
async function publishQuiz(e) {
  const btn = e.currentTarget;
  setBusy(btn, true);
  try {
    await api.publishQuiz(Number(btn.dataset.publishQuiz));
    toast("Quiz đã publish", "success");
    closeModal();
    render();
  } catch (err) {
    toast(err.message, "danger");
    setBusy(btn, false);
  }
}
function quizResultQuestionHtml(item) {
  const status = String(item.status || "UNANSWERED").toUpperCase();

  const statusMeta =
    status === "CORRECT"
      ? {
          label: "Chính xác",
          short: "Đúng",
          icon: "✨",
          badgeClass: "result-status status-correct",
          cardClass: "result-question result-correct",
          selectedClass: "answer-correct",
        }
      : status === "WRONG"
        ? {
            label: "Cần xem lại",
            short: "Sai",
            icon: "💡",
            badgeClass: "result-status status-wrong",
            cardClass: "result-question result-wrong",
            selectedClass: "answer-selected-wrong",
          }
        : {
            label: "Chưa trả lời",
            short: "Bỏ trống",
            icon: "🕘",
            badgeClass: "result-status status-unanswered",
            cardClass: "result-question result-unanswered",
            selectedClass: "answer-unanswered",
          };

  const selected = item.selected_option;
  const correct = item.correct_option;

  const sameAnswer = Boolean(
    selected && correct && Number(selected.id) === Number(correct.id),
  );

  const selectedHtml = selected
    ? `<div class="result-answer ${statusMeta.selectedClass}">
        <span class="answer-label">Bạn chọn</span>
        <strong>${esc(selected.option_key)}. ${esc(selected.option_text)}</strong>
      </div>`
    : `<div class="result-answer answer-unanswered">
        <span class="answer-label">Bạn chọn</span>
        <strong>Chưa chọn đáp án</strong>
      </div>`;

  const correctHtml = sameAnswer
    ? ""
    : `<div class="result-answer answer-correct">
        <span class="answer-label">Đáp án đúng</span>
        <strong>${correct ? `${esc(correct.option_key)}. ${esc(correct.option_text)}` : "Không xác định"}</strong>
      </div>`;

  const explanation = item.explanation
    ? `<div class="result-explanation">
        <div class="explanation-head">
          <span class="explanation-icon">📘</span>
          <b>Giải thích</b>
        </div>
        <p>${esc(item.explanation)}</p>
      </div>`
    : "";

  return `<article class="${statusMeta.cardClass}">
    <div class="result-question-head">
      <div class="result-question-title-wrap">
        <span class="result-question-number">Câu ${Number(item.question_order || 0)}</span>
        <h4>${esc(item.question_text || "")}</h4>
      </div>
      <span class="${statusMeta.badgeClass}">
        <span class="status-icon" aria-hidden="true">${statusMeta.icon}</span>
        <span>${statusMeta.short}</span>
      </span>
    </div>

    <div class="result-answer-grid">
      ${selectedHtml}
      ${correctHtml}
    </div>

    ${explanation}

    <div class="result-question-foot">
      <small class="result-points">${Number(item.points_awarded || 0).toFixed(1)} / ${Number(item.points_possible || 0).toFixed(1)} điểm</small>
      <span class="result-tip">${statusMeta.label}</span>
    </div>
  </article>`;
}

function showQuizResult(result) {
  const percentage = Math.max(0, Math.min(100, Number(result.percentage || 0)));

  const correctCount = Number(result.correct_count || 0);
  const wrongCount = Number(result.wrong_count || 0);
  const unansweredCount = Number(result.unanswered_count || 0);

  const detail = (result.answers || []).map(quizResultQuestionHtml).join("");

  const celebrationIcon =
    percentage >= 80 ? "🏆" : percentage >= 50 ? "🎯" : "🌱";

  const encouragement =
    percentage >= 80
      ? "Bạn làm rất tốt! Hãy tiếp tục giữ phong độ này."
      : percentage >= 50
        ? "Kết quả khá ổn. Xem lại các câu sai để tiến bộ nhanh hơn."
        : "Đừng lo, xem lại từng câu và thử lại là bạn sẽ tiến bộ rất nhanh.";

  modal({
    title: "Kết quả quiz",
    wide: true,
    body: `<div class="result-hero">
      <div class="result-hero-main">
        <div class="result-hero-icon" aria-hidden="true">${celebrationIcon}</div>
        <div class="result-hero-copy">
          <strong>${percentage.toFixed(1)}%</strong>
          <span>${Number(result.score || 0).toFixed(1)} / ${Number(result.max_score || 0).toFixed(1)} điểm</span>
          <p>${encouragement}</p>
        </div>
      </div>

      <div class="score-bar score-bar-large">
        <i style="width:${percentage}%"></i>
      </div>

      <div class="result-kpis">
        <div class="result-kpi kpi-correct">
          <span class="kpi-icon">✅</span>
          <div><b>${correctCount}</b><small>Câu đúng</small></div>
        </div>
        <div class="result-kpi kpi-wrong">
          <span class="kpi-icon">❌</span>
          <div><b>${wrongCount}</b><small>Câu sai</small></div>
        </div>
        <div class="result-kpi kpi-unanswered">
          <span class="kpi-icon">📝</span>
          <div><b>${unansweredCount}</b><small>Bỏ trống</small></div>
        </div>
      </div>
    </div>

    <div class="result-review">
      <div class="result-review-title">
        <div>
          <h3>Xem lại từng câu</h3>
          <p>Biết ngay câu nào đúng, câu nào sai và đáp án đúng để ôn lại nhanh hơn.</p>
        </div>
        <span>${(result.answers || []).length} câu</span>
      </div>
      ${detail || '<p class="muted">Chưa có dữ liệu chi tiết cho lần làm bài này.</p>'}
    </div>`,
    actions:
      '<button class="btn btn-primary" data-modal-close>Hoàn tất</button>',
  });
}

async function submitAttempt(e) {
  e.preventDefault();
  const btn = e.submitter;
  const form = e.currentTarget;
  const attemptId = Number(form.dataset.attemptId);
  setBusy(btn, true, "Đang chấm…");

  const answers = [...form.querySelectorAll("fieldset")].map((fs) => {
    const q = fs.querySelector("input[type=radio]");
    const checked = fs.querySelector("input[type=radio]:checked");
    return {
      question_id: Number(q.name.replace("q_", "")),
      selected_option_id: checked ? Number(checked.value) : null,
    };
  });

  try {
    await api.submitAttempt(attemptId, answers);
    const result = await api.attemptResult(attemptId);
    showQuizResult(result);
  } catch (err) {
    toast(err.message, "danger");
    setBusy(btn, false);
  }
}

async function submitGenerateDeck(e) {
  e.preventDefault();
  const btn = e.submitter;
  const form = e.currentTarget;
  setBusy(btn, true, "AI đang tạo thẻ…");
  const fd = new FormData(form);
  const documentIds = [
    ...form.querySelectorAll('select[name="document_ids"] option:checked'),
  ]
    .map((option) => Number(option.value))
    .filter(Number.isFinite);

  try {
    await api.generateDeck({
      title: fd.get("title"),
      subject_id: fd.get("subject_id") ? Number(fd.get("subject_id")) : null,
      document_ids: documentIds,
      card_count: Number(fd.get("card_count")),
    });
    closeModal();
    toast("Đã tạo flashcard deck", "success");
    render();
  } catch (err) {
    toast(err.message, "danger");
    setBusy(btn, false);
  }
}
async function submitGeneratePlan(e) {
  e.preventDefault();
  const btn = e.submitter;
  setBusy(btn, true);
  const fd = new FormData(e.currentTarget);
  try {
    await api.generateStudyPlan({
      title: fd.get("title"),
      subject_id: fd.get("subject_id") ? Number(fd.get("subject_id")) : null,
      start_date: fd.get("start_date"),
      exam_date: fd.get("exam_date"),
      daily_minutes: Number(fd.get("daily_minutes")),
    });
    closeModal();
    toast("Đã tạo kế hoạch học", "success");
    render();
  } catch (err) {
    toast(err.message, "danger");
    setBusy(btn, false);
  }
}
async function updateTask(e) {
  try {
    await api.updateStudyTask(Number(e.target.dataset.task), e.target.value);
    planChanged = true;
    toast("Đã cập nhật task", "success");
  } catch (err) {
    toast(err.message, "danger");
  }
}

// Tổng quan có hiện trạng thái nhiệm vụ hôm nay, nên đóng hộp kế hoạch thì tải lại nếu vừa đổi
function planClosed() {
  if (planChanged && currentRoute() === "/") render();
  planChanged = false;
}

async function submitCommunity(e) {
  e.preventDefault();
  const btn = e.submitter;
  setBusy(btn, true);
  const fd = new FormData(e.currentTarget);
  const deck = fd.get("resource_type") === "FLASHCARD_DECK";
  const payload = {
    quiz_id: deck ? null : Number(fd.get("quiz_id")),
    flashcard_deck_id: deck ? Number(fd.get("flashcard_deck_id")) : null,
    title: fd.get("title") || null,
    description: fd.get("description") || null,
  };
  try {
    await api.publishCommunity(payload);
    closeModal();
    toast("Đã chia sẻ lên cộng đồng", "success");
    render();
  } catch (err) {
    toast(err.message, "danger");
    setBusy(btn, false);
  }
}
async function communityLike(e) {
  const btn = e.currentTarget;
  try {
    const r = await api.likePost(Number(btn.dataset.likePost));
    btn.textContent = `${r.liked ? "♥ Liked" : "♡ Like"} · ${Number(r.like_count || 0)}`;
  } catch (err) {
    toast(err.message, "danger");
  }
}
async function communitySave(e) {
  const btn = e.currentTarget;
  try {
    const r = await api.savePost(Number(btn.dataset.savePost));
    btn.textContent = `${r.saved ? "▣ Saved" : "⌑ Save"} · ${Number(r.save_count || 0)}`;
  } catch (err) {
    toast(err.message, "danger");
  }
}
async function communityFork(e) {
  const btn = e.currentTarget;
  setBusy(btn, true);
  try {
    const r = await api.forkPost(Number(btn.dataset.forkPost));
    toast(`Đã fork ${r.resource_type} #${r.resource_id}`, "success");
    setBusy(btn, false);
  } catch (err) {
    toast(err.message, "danger");
    setBusy(btn, false);
  }
}
async function downloadExport(e) {
  const btn = e.currentTarget;
  const id = Number(btn.dataset.downloadExport);
  const filename = btn.dataset.downloadFilename || `export_${id}`;
  setBusy(btn, true, "Đang tải…");
  try {
    const blob = await api.downloadExport(id);
    const url = URL.createObjectURL(blob);
    const link = document.createElement("a");
    link.href = url;
    link.download = filename;
    document.body.appendChild(link);
    link.click();
    link.remove();
    setTimeout(() => URL.revokeObjectURL(url), 1000);
    setBusy(btn, false);
  } catch (err) {
    toast(err.message, "danger");
    setBusy(btn, false);
  }
}
async function submitExport(e) {
  e.preventDefault();
  const btn = e.submitter;
  setBusy(btn, true, "Đang xuất…");
  const fd = new FormData(e.currentTarget);
  const [resource_type, rawId] = String(fd.get("resource") || "").split(":");
  const resource_id = Number(rawId);
  if (!resource_type || !resource_id) {
    toast("Hãy chọn tài nguyên cần xuất", "danger");
    setBusy(btn, false);
    return;
  }
  try {
    await api.createExport({
      resource_type,
      resource_id,
      file_format: fd.get("file_format"),
    });
    closeModal();
    toast("Export đã được tạo", "success");
    render();
  } catch (err) {
    toast(err.message, "danger");
    setBusy(btn, false);
  }
}
async function markRead(e) {
  try {
    await api.markNotificationRead(Number(e.currentTarget.dataset.readNotif));
    render();
  } catch (err) {
    toast(err.message, "danger");
  }
}
async function saveProfile(e) {
  e.preventDefault();
  const btn = e.submitter;
  setBusy(btn, true);
  const fd = new FormData(e.currentTarget);
  try {
    await api.updateMe({
      full_name: fd.get("full_name") || undefined,
      avatar_url: fd.get("avatar_url") || null,
      timezone: fd.get("timezone") || undefined,
      locale: fd.get("locale") || undefined,
    });
    const user = await api.me();
    saveAuth({ ...state.auth, user });
    toast("Đã lưu hồ sơ và cập nhật avatar", "success");
    render();
  } catch (err) {
    toast(err.message, "danger");
    setBusy(btn, false);
  }
}

let sidebarResizeTimer;
window.addEventListener("resize", () => {
  clearTimeout(sidebarResizeTimer);
  sidebarResizeTimer = setTimeout(() => {
    if (!usesOverlaySidebar()) {
      setSidebarDrawer(false);
      document.body.classList.remove("sidebar-drawer-open");
    }
  }, 120);
});

window.addEventListener("hashchange", () => {
  // Trong Landing, #features, #workflow, #tech chỉ cuộn trang; dựng lại sẽ chạy lại cảnh 3D
  if (!onLanding || isAuthed()) return render();
  if (currentRoute().startsWith("/")) window.scrollTo({ top: 0 });
});
window.addEventListener("ssa:auth-expired", () => {
  toast("Phiên đăng nhập đã hết hạn", "warning");
  location.hash = "#/";
  render();
});
window.addEventListener("keydown", (e) => {
  if (e.key !== "Escape") return;
  if (document.querySelector("#modal-root .modal")) closeModal();
  else if (document.querySelector(".mobile-scrim.show")) closeSidebarDrawer();
});

async function bootstrap() {
  if (isAuthed()) {
    try {
      const user = await api.me();
      saveAuth({ ...state.auth, user });
    } catch (err) {
      if (err.status === 401) logoutLocal();
    }
  }
  await render();
  setTimeout(
    () => document.getElementById("page-loader")?.classList.add("hidden"),
    350,
  );
}
bootstrap();
