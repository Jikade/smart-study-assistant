import { api } from "./api.js";
import { state, saveAuth, saveUser, saveUi, logoutLocal, isAuthed } from "./state.js";
import {
  toast,
  setBusy,
  closeModal,
  confirmModal,
  requestCloseModal,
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
  needsSubject,
  manualQuizModal,
  readManualQuestions,
  generateDeckModal,
  generatePlanModal,
  publishCommunityModal,
  exportModal,
  exportErrorText,
  openDocument,
  docErrorText,
  openConversation,
  rememberCitations,
  isoDay,
  messageHtml,
  pendingHtml,
  failedHtml,
  openQuiz,
  startQuiz,
  openDeck,
  reviewDue,
  openPlan,
  syncPlan,
  reactionHtml,
  reportHtml,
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

  on("[data-delete-kind]", "click", deleteItem);
  on("[data-delete-account]", "click", deleteAccountModal);

  on("[data-new-conversation]", "click", () =>
    conversationModal()
      .then(bindModalEvents)
      .catch((err) => toast(serverMessage(err), "danger")),
  );
  on("[data-conversation]", "click", (e) =>
    showConversation(Number(e.currentTarget.dataset.conversation)),
  );

  on("[data-generate-quiz]", "click", () =>
    generateQuizModal()
      .then(bindModalEvents)
      .catch((err) => toast(serverMessage(err), "danger")),
  );
  on("[data-create-quiz]", "click", openManualQuizModal);
  on("[data-quiz-id]", "click", (e) =>
    openQuiz(Number(e.currentTarget.dataset.quizId))
      .then(bindModalEvents)
      .catch((err) => toast(err.message, "danger")),
  );
  on("[data-publish-quiz]", "click", publishQuiz);

  on("[data-generate-deck]", "click", () =>
    generateDeckModal()
      .then(bindModalEvents)
      .catch((err) => toast(serverMessage(err), "danger")),
  );
  on("[data-deck-id]", "click", (e) =>
    openDeck(Number(e.currentTarget.dataset.deckId))
      .then(bindModalEvents)
      .catch((err) =>
        toast(
          serverMessage(err, {
            404: "Bộ thẻ này không còn nữa. Tải lại trang để cập nhật danh sách.",
          }),
          "danger",
        ),
      ),
  );
  on("[data-review-due]", "click", () =>
    reviewDue({
      // Chấm thẻ xong thì số thẻ đến hạn trên trang đã cũ
      onClose: (done) => {
        if (done && currentRoute() === "/flashcards") render();
      },
    }).catch((err) => toast(serverMessage(err), "danger")),
  );

  on("[data-generate-plan]", "click", () =>
    generatePlanModal()
      .then(bindModalEvents)
      .catch((err) => toast(serverMessage(err), "danger")),
  );
  on("[data-plan-id]", "click", (e) =>
    openPlan(Number(e.currentTarget.dataset.planId), { onClose: planClosed })
      .then(bindModalEvents)
      .catch((err) =>
        toast(
          serverMessage(err, {
            404: "Kế hoạch này không còn nữa. Tải lại trang để cập nhật danh sách.",
          }),
          "danger",
        ),
      ),
  );
  on("[data-analytics-subject]", "change", (e) => {
    saveUi({ selectedSubjectId: Number(e.target.value) });
    render();
  });

  on("[data-publish-community]", "click", () =>
    publishCommunityModal()
      .then(bindModalEvents)
      .catch((err) => toast(serverMessage(err), "danger")),
  );
  on("[data-like-post]", "click", communityLike);
  on("[data-save-post]", "click", communitySave);
  on("[data-fork-post]", "click", communityFork);
  on("[data-create-export]", "click", () =>
    exportModal()
      .then(bindModalEvents)
      .catch((err) => toast(serverMessage(err), "danger")),
  );
  on("[data-download-export]", "click", downloadExport);
  on("[data-read-notif]", "click", markRead);

  const profile = document.getElementById("profile-form");
  if (profile) {
    profile.addEventListener("submit", saveProfile);
    profile.addEventListener("input", (e) => {
      fieldError(profile, e.target.name, "");
      formError(profile, "");
    });
  }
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
  for (const id of [
    "subject-form",
    "upload-form",
    "generate-quiz-form",
    "manual-quiz-form",
    "generate-deck-form",
    "generate-plan-form",
    "export-form",
  ]) {
    const form = document.getElementById(id);
    form?.addEventListener("input", (e) => {
      if (id !== "manual-quiz-form" || e.target.name === "title")
        fieldError(form, e.target.name, "");
      // Đổi kiểu tạo quiz thì điều kiện môn và tài liệu cũng đổi, bỏ lỗi của kiểu trước
      if (e.target.name === "mode")
        ["subject_id", "document_ids"].forEach((n) => fieldError(form, n, ""));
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
  // Chỉ gắn nút trong hộp thoại, như với [data-process-doc] ở trên
  document.querySelectorAll("#modal-root [data-start-quiz]").forEach((x) =>
    x.addEventListener("click", () => {
      setBusy(x, true, "Đang mở đề…");
      startQuiz(Number(x.dataset.startQuiz))
        .then(bindModalEvents)
        .catch((err) => {
          setBusy(x, false);
          toast(quizMessage(err), "danger");
        });
    }),
  );
  document
    .querySelectorAll("#modal-root [data-publish-quiz]")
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
  if (!msg) return;
  // Nhóm ô đánh dấu cùng tên trả về RadioNodeList, không có setAttribute
  if (message) input?.setAttribute?.("aria-invalid", "true");
  else input?.removeAttribute?.("aria-invalid");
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
  if (err.status === 429)
    return { form: "Bạn đã nhập sai quá nhiều lần. Đợi khoảng 15 phút rồi thử lại." };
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

const DELETABLE = {
  quiz: [
    api.deleteQuiz,
    "quiz",
    "Câu hỏi, các lần làm bài và bài chia sẻ của quiz này cũng bị xóa.",
  ],
  deck: [
    api.deleteDeck,
    "bộ thẻ",
    "Mọi thẻ, lịch ôn và bài chia sẻ của bộ này cũng bị xóa.",
  ],
  plan: [
    api.deleteStudyPlan,
    "kế hoạch",
    "Mọi nhiệm vụ của kế hoạch cũng bị xóa.",
  ],
  conversation: [
    api.deleteConversation,
    "cuộc trò chuyện",
    "Mọi câu hỏi và câu trả lời trong đó cũng bị xóa.",
  ],
  post: [
    api.deletePost,
    "bài chia sẻ",
    "Quiz hoặc bộ thẻ vẫn còn trong thư viện của bạn và chuyển về riêng tư. Bản người khác đã sao chép không bị ảnh hưởng.",
  ],
};
async function deleteItem(e) {
  const { deleteKind, id, name } = e.currentTarget.dataset;
  const [send, noun, effect] = DELETABLE[deleteKind];
  const ok = await confirmModal({
    title: `Xóa ${noun} ${name}?`,
    text: `${effect} Không thể hoàn tác.`,
    confirmLabel: `Xóa ${noun}`,
  });
  if (!ok) return;
  try {
    await send(Number(id));
    toast(`Đã xóa ${noun}`, "success");
    render();
  } catch (err) {
    toast(
      serverMessage(err, { 404: `Mục này đã được xóa trước đó.` }),
      "danger",
    );
    if (err.status === 404) render();
  }
}

function deleteAccountModal() {
  const root = modal({
    title: "Xóa tài khoản?",
    body: `<form class="stack-form" id="delete-account-form" novalidate><p class="modal-text">Mọi tài liệu, quiz, bộ thẻ, kế hoạch, cuộc trò chuyện và điểm của bạn sẽ bị xóa vĩnh viễn. Không thể hoàn tác.</p><div class="field"><label for="da-password">Nhập mật khẩu để xác nhận</label><input class="input" id="da-password" name="password" type="password" autocomplete="current-password" required></div><p class="form-error" data-form-error role="alert" hidden></p></form>`,
    actions:
      '<button type="button" class="btn btn-soft" data-account-keep><span>Giữ lại</span></button><button type="submit" form="delete-account-form" class="btn btn-danger"><span>Xóa tài khoản</span></button>',
  });
  root
    .querySelector("[data-account-keep]")
    .addEventListener("click", closeModal);
  const form = root.querySelector("form");
  form.password.focus();
  form.addEventListener("submit", async (e) => {
    e.preventDefault();
    const password = form.password.value;
    if (!password) return formError(form, "Nhập mật khẩu để xác nhận.");
    const btn = root.querySelector(".btn-danger");
    formError(form, "");
    setBusy(btn, true, "Đang xóa…");
    try {
      await api.deleteMe(password);
      logoutLocal();
      closeModal();
      toast("Đã xóa tài khoản", "success");
      location.hash = "#/";
    } catch (err) {
      setBusy(btn, false);
      formError(
        form,
        serverMessage(err, {
          403: "Mật khẩu chưa đúng.",
          429: "Nhập sai quá nhiều lần. Thử lại sau 15 phút.",
        }),
      );
    }
  });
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
  panel
    .querySelector("[data-delete-kind]")
    ?.addEventListener("click", deleteItem);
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
  return manualQuizModal()
    .then(bindModalEvents)
    .catch((err) => toast(serverMessage(err), "danger"));
}
const quizMessage = (err) =>
  serverMessage(err, {
    400: "Quiz này chưa được xuất bản nên chưa làm được.",
    404: "Quiz này không còn nữa. Tải lại trang để cập nhật danh sách.",
  });

async function submitManualQuiz(e) {
  e.preventDefault();
  const form = e.currentTarget;
  const btn = e.submitter;
  const fd = new FormData(form);
  const title = fd.get("title").trim();
  if (!title) {
    fieldError(form, "title", "Nhập tiêu đề quiz");
    form.elements.title.focus();
    return;
  }
  const questions = readManualQuestions();
  if (!questions) return;
  setBusy(btn, true, "Đang tạo quiz…");
  try {
    const payload = {
      title,
      difficulty: fd.get("difficulty"),
      visibility: fd.get("visibility"),
      subject_id: fd.get("subject_id") ? Number(fd.get("subject_id")) : null,
      section_id: fd.get("section_id") ? Number(fd.get("section_id")) : null,
      document_ids: [],
      questions,
    };
    await api.createQuiz(payload);
    closeModal();
    toast("Đã tạo quiz thủ công", "success");
    render();
  } catch (err) {
    setBusy(btn, false);
    formError(
      form,
      serverMessage(err, {
        400: "Chủ đề này không còn nữa. Hãy chọn chủ đề khác.",
        404: "Môn học này không còn nữa. Hãy chọn môn khác.",
        422: "Có câu hỏi chưa hợp lệ. Mỗi câu cần nội dung, 4 đáp án khác nhau và một đáp án đúng.",
      }),
    );
  }
}

// Kiểm tra trước khi gửi, theo đúng điều kiện của backend. Trả về true nếu gửi được.
function checkQuizForm(form, x) {
  const v5 = x.mode === "v5";
  const max = v5 ? 5 : 50;
  const whole = (n, min, top) => Number.isInteger(n) && n >= min && n <= top;
  const errors = {
    title: x.title ? "" : "Nhập tiêu đề quiz",
    subject_id:
      x.subject_id || !needsSubject(x.mode) ? "" : "Kiểu tạo này cần chọn môn học",
    document_ids: !v5
      ? ""
      : !x.document_ids.length
        ? "Chọn ít nhất một tài liệu đã sẵn sàng"
        : x.document_ids.length > 20
          ? "Chỉ chọn tối đa 20 tài liệu"
          : "",
    question_count: whole(x.question_count, 1, max)
      ? ""
      : `Nhập số câu từ 1 đến ${max}`,
    duration_minutes:
      x.duration_minutes === null || whole(x.duration_minutes, 1, Infinity)
        ? ""
        : "Nhập số phút từ 1 trở lên, hoặc để trống",
    max_per_section:
      !v5 || whole(x.max_per_section, 1, 50) ? "" : "Nhập số từ 1 đến 50",
  };
  return showFieldErrors(form, errors);
}

// AI có thể chạy vài phút: báo để người dùng biết trang không treo. Nhớ clearInterval khi xong.
function showWait(form, work) {
  const wait = form.querySelector("[data-wait]");
  const started = Date.now();
  return setInterval(() => {
    const seconds = Math.floor((Date.now() - started) / 1000);
    if (seconds < 4) return;
    wait.hidden = false;
    if (!wait.firstElementChild)
      wait.innerHTML = `AI đang đọc tài liệu và ${work}, có thể mất vài phút. Bạn cứ đóng hộp này, xong sẽ có thông báo. <span aria-hidden="true"></span>`;
    wait.querySelector("span").textContent = `Đã chạy ${seconds} giây.`;
  }, 1000);
}

async function submitGenerateQuiz(e) {
  e.preventDefault();
  const form = e.currentTarget;
  const btn = e.submitter;
  const fd = new FormData(form);
  const values = {
    mode: String(fd.get("mode") || "v5"),
    title: fd.get("title").trim(),
    subject_id: Number(fd.get("subject_id")) || null,
    document_ids: fd.getAll("document_ids").map(Number),
    question_count: Number(fd.get("question_count")),
    difficulty: String(fd.get("difficulty") || "MEDIUM"),
    duration_minutes: fd.get("duration_minutes")
      ? Number(fd.get("duration_minutes"))
      : null,
    visibility: String(fd.get("visibility") || "PRIVATE"),
    subject_family: String(fd.get("subject_family") || "general"),
    max_per_section: Number(fd.get("max_per_section") || 2),
  };
  if (!checkQuizForm(form, values)) return;

  const { mode, visibility, subject_family, max_per_section, ...common } = values;
  setBusy(btn, true, "Đang tạo quiz…");
  const timer = showWait(form, "soạn câu hỏi");

  try {
    if (mode === "v5") {
      const payload = { ...common, visibility, subject_family, max_per_section };
      await api.generateQuizV5(payload);
    } else {
      const fn =
        mode === "weak"
          ? api.generateWeakQuiz
          : mode === "adaptive"
            ? api.generateAdaptiveQuiz
            : mode === "due"
              ? api.generateDueQuiz
              : api.generateQuiz;
      await fn(common);
    }
    toast(`Đã tạo ${values.title}`, "success");
    if (form.isConnected) closeModal();
    if (currentRoute() === "/quizzes") render();
  } catch (err) {
    console.error("[SSA quiz generation failed]", {
      status: err?.status,
      message: err?.message,
      data: err?.data,
      values,
    });
    // Đã đóng form và làm việc khác thì chỉ báo nhanh, không mở hộp chen ngang
    if (form.isConnected) showQuizError(err, values);
    else toast(`Không tạo được ${values.title}. ${quizError(err, values).reason}`, "danger", 8000);
  } finally {
    clearInterval(timer);
  }
}

// Đổi lỗi tạo quiz thành lý do dễ hiểu và các cách khắc phục
function quizError(err, values) {
  const text = typeof err?.data?.detail === "string" ? err.data.detail : "";
  const info = err?.data?.detail;
  const other = "Đổi sang kiểu tạo khác, ví dụ Bám sát tài liệu.";
  const is = (pattern) => pattern.test(text);

  if (info?.code === "QUIZ_V5_INSUFFICIENT_VALIDATED_QUESTIONS") {
    const made = Number(info.generated) || 0;
    return {
      reason: made
        ? `Tài liệu đã chọn chỉ đủ cho ${made} câu đạt yêu cầu, bạn cần ${info.requested} câu. Quiz chỉ được lưu khi đủ số câu.`
        : "Tài liệu đã chọn không có đủ nội dung để đặt câu hỏi đạt yêu cầu.",
      tips: [
        made ? `Giảm số câu xuống ${made}.` : "Chọn tài liệu có nhiều khái niệm, sự kiện hoặc số liệu hơn.",
        "Chọn thêm tài liệu cùng môn.",
        "Tăng số câu tối đa mỗi phần nếu tài liệu ngắn.",
      ],
    };
  }
  if (is(/no weak topics/i))
    return {
      reason: "Chưa tìm thấy chủ đề yếu nào trong môn này.",
      tips: ["Làm thêm vài quiz của môn để hệ thống biết phần nào bạn hay sai.", other],
    };
  if (is(/no adaptive practice/i))
    return {
      reason: "Chưa có chủ đề nào cần luyện thêm, các phần đã đo đều đang nắm vững.",
      tips: ["Làm thêm quiz ở phần mới của môn.", other],
    };
  if (is(/no spaced-practice/i))
    return {
      reason: "Hôm nay môn này chưa có phần nào tới lịch ôn lại.",
      tips: ["Quay lại vào ngày khác, lịch ôn nằm ở trang Phân tích.", other],
    };
  if (is(/not accessible|do not belong/i))
    return {
      reason: "Có tài liệu không thuộc môn đã chọn hoặc không còn nữa.",
      tips: ["Chọn lại tài liệu trong đúng môn học.", "Vào trang Tài liệu để xem tài liệu đang gắn với môn nào."],
    };
  if (is(/ready|no active chunks|no suitable|source chunk|topic sections/i) && err.status < 500)
    return {
      reason: "Chưa có tài liệu nào sẵn sàng và đủ nội dung để soạn câu hỏi.",
      tips: ["Vào trang Tài liệu, bấm Xử lý cho tài liệu chưa sẵn sàng.", "Chọn một tài liệu khác có nhiều chữ hơn."],
    };
  if (is(/subject not found/i))
    return {
      reason: "Môn học đã chọn không còn nữa.",
      tips: ["Tải lại trang rồi chọn môn khác."],
    };
  if (err?.status === 503 || is(/not configured/i))
    return {
      reason: "Máy chủ chưa cài mô hình AI nên kiểu tạo này chưa dùng được.",
      tips: ["Dùng kiểu Bám sát tài liệu, kiểu này không cần mô hình AI.", "Báo người quản trị cài mô hình AI."],
    };
  if (err?.status === 502 || is(/preflight/i))
    return {
      reason: "AI chưa soạn được câu hỏi đạt yêu cầu từ tài liệu này, hoặc máy chủ AI đang quá tải.",
      tips: ["Thử lại sau ít phút.", values.question_count > 1 && "Giảm số câu.", "Chọn tài liệu khác có nội dung rõ ràng hơn.", values.mode !== "v5" && other],
    };
  if (!err?.status)
    return {
      reason: "Không nhận được phản hồi từ máy chủ. Mạng có thể bị ngắt, hoặc AI chạy quá lâu.",
      tips: ["Kiểm tra kết nối mạng.", "Tải lại trang Quiz xem quiz đã được tạo chưa trước khi thử lại.", values.question_count > 1 && "Giảm số câu để AI chạy nhanh hơn."],
    };
  if (err.status === 422)
    return {
      reason: "Có thông tin trong form chưa hợp lệ.",
      tips: [`Số câu phải từ 1 đến ${values.mode === "v5" ? 5 : 50}.`, "Kiểm tra lại tiêu đề và thời lượng."],
    };
  return {
    reason: "Máy chủ gặp sự cố khi tạo quiz.",
    tips: ["Thử lại sau ít phút.", other],
  };
}

function showQuizError(err, values) {
  const { reason, tips } = quizError(err, values);
  const root = modal({
    title: "Chưa tạo được quiz",
    body: `<div class="quiz-error-panel">${icon("alert")}<p>${esc(reason)}</p></div><h3 class="quiz-error-tips">Bạn có thể thử</h3><ul class="quiz-error-list">${tips
      .filter(Boolean)
      .map((t) => `<li>${esc(t)}</li>`)
      .join("")}</ul>`,
    actions: `<button class="btn btn-soft" data-modal-close>Đóng</button><button class="btn btn-primary" data-quiz-retry>Sửa và thử lại</button>`,
  });
  root.querySelector("[data-quiz-retry]").addEventListener("click", (e) => {
    setBusy(e.currentTarget, true, "Đang mở…");
    generateQuizModal(values)
      .then(bindModalEvents)
      .catch((error) => toast(serverMessage(error), "danger"));
  });
}

async function publishQuiz(e) {
  const btn = e.currentTarget;
  setBusy(btn, true, "Đang xuất bản…");
  try {
    await api.publishQuiz(Number(btn.dataset.publishQuiz));
    toast("Đã xuất bản quiz", "success");
    closeModal();
    render();
  } catch (err) {
    toast(
      serverMessage(err, {
        400: "Chưa xuất bản được. Quiz cần ít nhất một câu, mỗi câu đủ 4 đáp án và một đáp án đúng.",
        404: "Quiz này không còn nữa. Tải lại trang để cập nhật danh sách.",
      }),
      "danger",
      6000,
    );
    setBusy(btn, false);
  }
}

const points = (n) =>
  Number(n || 0).toLocaleString("vi-VN", { maximumFractionDigits: 2 });
const RESULT_STATUS = {
  CORRECT: ["correct", "Đúng", "success", "check"],
  WRONG: ["wrong", "Sai", "danger", "close"],
  UNANSWERED: ["unanswered", "Bỏ trống", "neutral", "circle"],
};
const resultStatus = (item) =>
  RESULT_STATUS[String(item.status).toUpperCase()] || RESULT_STATUS.UNANSWERED;

function quizResultQuestionHtml(item) {
  const [key, text, tone, iconName] = resultStatus(item);
  const answer = (cls, title, option) =>
    `<div class="result-answer ${cls}"><dt>${title}</dt><dd>${option ? `<b>${esc(option.option_key)}</b> ${esc(option.option_text)}` : "Không có"}</dd></div>`;
  return `<article class="result-question result-${key}" tabindex="-1">
    <div class="result-question-head"><span>Câu ${Number(item.question_order || 0)}</span><span class="badge badge-${tone}">${icon(iconName)}${text}</span><small>${points(item.points_awarded)}/${points(item.points_possible)} điểm</small></div>
    <h4>${esc(item.question_text || "")}</h4>
    <dl>${key === "wrong" ? answer("answer-wrong", "Bạn chọn", item.selected_option) : ""}${answer("answer-correct", key === "correct" ? "Bạn chọn, và đây là đáp án đúng" : "Đáp án đúng", item.correct_option)}</dl>
    ${item.explanation ? `<div class="result-explanation"><b>Giải thích</b><p>${esc(item.explanation)}</p></div>` : ""}
    ${reportHtml("QUESTION", Number(item.question_id))}
  </article>`;
}

function showQuizResult(result) {
  const percentage = Math.max(0, Math.min(100, Number(result.percentage || 0)));
  const answers = result.answers || [];
  const comment =
    percentage >= 80
      ? "Bạn nắm khá chắc phần này."
      : percentage >= 50
        ? "Phần lớn đã ổn. Xem lại các câu sai bên dưới."
        : "Phần này cần ôn thêm. Đọc giải thích từng câu rồi làm lại.";
  const count = (n, text, cls) =>
    `<li class="${cls}"><b>${Number(n || 0)}</b> ${text}</li>`;

  const root = modal({
    title: "Kết quả bài làm",
    wide: true,
    cls: "modal-result",
    body: `<div class="result-hero">
      <p class="result-mark"><strong>${points(result.score)}</strong><span>trên ${points(result.max_score)} điểm</span></p>
      <div><p class="result-percent">Đạt ${points(percentage)}%</p><p>${comment}</p>
        <ul class="result-counts">${count(result.correct_count, "câu đúng", "is-correct")}${count(result.wrong_count, "câu sai", "is-wrong")}${count(result.unanswered_count, "bỏ trống", "is-blank")}</ul></div>
    </div>
    <h3 class="result-review-title">Xem lại từng câu</h3>
    ${
      answers.length
        ? `<nav class="attempt-nav result-nav" aria-label="Tới câu">${answers.map((x, i) => `<button type="button" class="is-${resultStatus(x)[0]}" data-jump="${i}" aria-label="Câu ${i + 1}, ${resultStatus(x)[1].toLowerCase()}">${i + 1}</button>`).join("")}</nav><div class="result-review">${answers.map(quizResultQuestionHtml).join("")}</div>`
        : '<p class="muted">Chưa có dữ liệu chi tiết cho lần làm bài này.</p>'
    }`,
    actions:
      '<button class="btn btn-primary" data-modal-close>Hoàn tất</button>',
  });
  const items = root.querySelectorAll(".result-question");
  root.querySelectorAll("[data-jump]").forEach((b, i) =>
    b.addEventListener("click", () => {
      items[i].scrollIntoView({ behavior: "smooth", block: "start" });
      items[i].focus({ preventScroll: true });
    }),
  );
}

async function submitAttempt(e) {
  e.preventDefault();
  const form = e.currentTarget;
  const btn = e.submitter || form.querySelector("[data-submit-main]");
  const attemptId = Number(form.dataset.attemptId);

  const answers = [...form.querySelectorAll(".attempt-questions fieldset")].map((fs) => {
    const q = fs.querySelector("input[type=radio]");
    const checked = fs.querySelector("input[type=radio]:checked");
    return {
      question_id: Number(q.name.replace("q_", "")),
      selected_option_id: checked ? Number(checked.value) : null,
    };
  });

  const blank = answers.filter((x) => x.selected_option_id === null).length;
  const bar = form.querySelector("[data-blank-bar]");
  if (blank && !form.dataset.timeUp && !("submitAnyway" in btn.dataset)) {
    bar.querySelector("p").textContent = `Còn ${blank} câu chưa trả lời. Câu bỏ trống không được điểm.`;
    bar.hidden = false;
    bar.querySelector("[data-goto-blank]").focus();
    return;
  }

  formError(form, "");
  setBusy(btn, true, "Đang chấm…");
  try {
    await api.submitAttempt(attemptId, answers).catch((err) => {
      // 409: bài đã nộp ở lần bấm trước nhưng chưa lấy được kết quả, giờ chỉ cần lấy lại
      if (err.status !== 409) throw err;
    });
    const result = await api.attemptResult(attemptId);
    // Đã thoát hộp làm bài trong lúc chờ thì không bật kết quả lên trang khác
    if (form.isConnected) showQuizResult(result);
  } catch (err) {
    setBusy(btn, false);
    bar.hidden = true;
    formError(
      form,
      err.status === 410
        ? "Bài nộp trễ quá lâu nên không được chấm. Đóng bài này rồi mở quiz để làm lại."
        : `${serverMessage(err, { 404: "Không tìm thấy lượt làm bài này." })} Các câu bạn chọn vẫn còn, bấm Nộp bài để thử lại.`,
    );
  }
}

// Gắn lỗi vào từng ô, đưa con trỏ tới ô sai đầu tiên. Trả về true nếu không có lỗi.
function showFieldErrors(form, errors) {
  for (const [name, message] of Object.entries(errors))
    fieldError(form, name, message);
  const first = Object.keys(errors).find((name) => errors[name]);
  if (first) form.querySelector(`[name="${first}"]`)?.focus();
  return !first;
}
const inRange = (n, min, max) => Number.isInteger(n) && n >= min && n <= max;

function deckError(err, count) {
  const text = typeof err?.data?.detail === "string" ? err.data.detail : "";
  if (!err?.status)
    return "Không nhận được phản hồi từ máy chủ. Kiểm tra mạng, rồi tải lại trang xem bộ thẻ đã được tạo chưa trước khi thử lại.";
  if (err.status === 502) {
    const made = Number(/produced (\d+) usable/.exec(text)?.[1]);
    return made
      ? `AI mới soạn được ${made} trên ${count} thẻ nên bộ thẻ chưa được lưu. Giảm số thẻ xuống ${made} hoặc chọn thêm tài liệu.`
      : "AI chưa soạn được thẻ nào dùng được. Thử lại sau ít phút, hoặc chọn tài liệu khác có nội dung rõ ràng hơn.";
  }
  if (/no ready document/i.test(text))
    return "Chưa có tài liệu nào sẵn sàng để soạn thẻ. Vào trang Tài liệu, bấm Xử lý cho tài liệu của bạn trước.";
  return serverMessage(err, {
    403: "Có tài liệu không thuộc môn đã chọn hoặc không còn nữa. Hãy chọn lại tài liệu.",
    404: "Môn học này không còn nữa. Hãy chọn môn khác.",
    422: "Có thông tin trong form chưa hợp lệ. Kiểm tra lại tiêu đề và số thẻ.",
    503: "Máy chủ chưa cài mô hình AI nên chưa tạo được thẻ. Hãy báo người quản trị.",
  });
}

async function submitGenerateDeck(e) {
  e.preventDefault();
  const form = e.currentTarget;
  const btn = e.submitter;
  const fd = new FormData(form);
  const payload = {
    title: fd.get("title").trim(),
    subject_id: fd.get("subject_id") ? Number(fd.get("subject_id")) : null,
    document_ids: fd.getAll("document_ids").map(Number),
    card_count: Number(fd.get("card_count")),
  };
  const ok = showFieldErrors(form, {
    title: payload.title ? "" : "Nhập tiêu đề bộ thẻ",
    card_count: inRange(payload.card_count, 1, 100)
      ? ""
      : "Nhập số thẻ từ 1 đến 100",
  });
  if (!ok) return;

  formError(form, "");
  setBusy(btn, true, "AI đang soạn thẻ…");
  const timer = showWait(form, "soạn thẻ");
  try {
    await api.generateDeck(payload);
    toast(`Đã tạo ${payload.title}`, "success");
    if (form.isConnected) closeModal();
    if (currentRoute() === "/flashcards") render();
  } catch (err) {
    const message = deckError(err, payload.card_count);
    if (form.isConnected) {
      setBusy(btn, false);
      form.querySelector("[data-wait]").hidden = true;
      formError(form, message);
    } else
      toast(`Không tạo được ${payload.title}. ${message}`, "danger", 8000);
  } finally {
    clearInterval(timer);
  }
}

async function submitGeneratePlan(e) {
  e.preventDefault();
  const form = e.currentTarget;
  const btn = e.submitter;
  const fd = new FormData(form);
  const payload = {
    title: fd.get("title").trim(),
    subject_id: fd.get("subject_id") ? Number(fd.get("subject_id")) : null,
    start_date: fd.get("start_date"),
    exam_date: fd.get("exam_date"),
    daily_minutes: Number(fd.get("daily_minutes")),
    target_score: fd.get("target_score") ? Number(fd.get("target_score")) : null,
  };
  const ok = showFieldErrors(form, {
    title: payload.title ? "" : "Nhập tiêu đề kế hoạch",
    start_date: !payload.start_date
      ? "Chọn ngày bắt đầu"
      : payload.start_date < isoDay()
        ? "Chọn từ hôm nay trở đi"
        : "",
    exam_date: !payload.exam_date
      ? "Chọn ngày thi"
      : payload.exam_date < payload.start_date
        ? "Ngày thi phải từ ngày bắt đầu trở đi"
        : payload.exam_date > isoDay(new Date(Date.now() + 730 * 864e5))
          ? "Ngày thi không quá 2 năm kể từ hôm nay"
          : "",
    daily_minutes: inRange(payload.daily_minutes, 1, 720)
      ? ""
      : "Nhập số phút từ 1 đến 720",
    target_score:
      form.target_score.validity.badInput ||
      (payload.target_score !== null && !(payload.target_score >= 1 && payload.target_score <= 10))
        ? "Nhập điểm từ 1 đến 10, hoặc để trống"
        : "",
  });
  if (!ok) return;

  formError(form, "");
  setBusy(btn, true, "Đang chia lịch…");
  try {
    await api.generateStudyPlan(payload);
    toast("Đã tạo kế hoạch học", "success");
    if (form.isConnected) closeModal();
    if (currentRoute() === "/study-plans") render();
  } catch (err) {
    const message = serverMessage(err, {
      400: "Chưa có tài liệu nào sẵn sàng để chia lịch. Vào trang Tài liệu, bấm Xử lý cho tài liệu trước, hoặc chọn môn khác.",
      404: "Môn học này không còn nữa. Hãy chọn môn khác.",
      422: "Có thông tin chưa hợp lệ. Kiểm tra lại ngày và số phút.",
    });
    setBusy(btn, false);
    if (form.isConnected) formError(form, message);
    else toast(`Không tạo được ${payload.title}. ${message}`, "danger", 8000);
  }
}

// Lưu lần lượt theo từng nhiệm vụ, vì phím mũi tên có thể đổi liên tiếp nhiều trạng thái
const taskSaves = new Map();
function updateTask(e) {
  const input = e.target;
  const row = input.closest(".task-row");
  const id = Number(input.dataset.task);
  const save = async () => {
    if (!input.checked || row.dataset.status === input.value) return;
    try {
      await api.updateStudyTask(id, input.value);
      row.dataset.status = input.value;
      if (row.isConnected) {
        planChanged = true;
        syncPlan(document.getElementById("modal-root"));
      } else if (currentRoute() === "/") render(); // hộp đã đóng trước khi lưu xong
      toast("Đã cập nhật nhiệm vụ", "success", 2000);
    } catch (err) {
      // Trả control về trạng thái đang lưu trên máy chủ
      if (input.checked)
        row.querySelector(`[value="${row.dataset.status}"]`).checked = true;
      toast(
        serverMessage(err, { 404: "Nhiệm vụ này không còn nữa." }),
        "danger",
      );
    }
  };
  taskSaves.set(id, (taskSaves.get(id) || Promise.resolve()).then(save));
}

// Tổng quan có hiện trạng thái nhiệm vụ hôm nay, nên đóng hộp kế hoạch thì tải lại nếu vừa đổi
function planClosed() {
  if (planChanged && currentRoute() === "/") render();
  planChanged = false;
}

async function submitCommunity(e) {
  e.preventDefault();
  const form = e.currentTarget;
  const btn = e.submitter;
  const fd = new FormData(form);
  const deck = fd.get("resource_type") === "FLASHCARD_DECK";
  const payload = {
    quiz_id: deck ? null : Number(fd.get("quiz_id")),
    flashcard_deck_id: deck ? Number(fd.get("flashcard_deck_id")) : null,
    title: fd.get("title") || null,
    description: fd.get("description") || null,
  };
  formError(form, "");
  setBusy(btn, true, "Đang chia sẻ…");
  try {
    const post = await api.publishCommunity(payload);
    // Đã chia sẻ từ trước thì backend trả lại bài cũ, không đổi tiêu đề hay mô tả
    const shared = document.querySelector(`[data-like-post="${post.id}"]`);
    if (shared)
      toast("Mục này đã có trên bảng ghim từ trước, bài cũ được giữ nguyên.");
    else toast("Đã chia sẻ lên cộng đồng", "success");
    if (form.isConnected) closeModal();
    if (currentRoute() === "/community") render();
  } catch (err) {
    setBusy(btn, false);
    const message = serverMessage(err, {
      400: "Quiz này chưa có câu hỏi nên chưa chia sẻ được.",
      404: `${deck ? "Bộ thẻ" : "Quiz"} này không còn nữa. Hãy chọn mục khác.`,
      409: "Chưa chia sẻ được mục này. Thử lại sau ít phút.",
    });
    if (form.isConnected) formError(form, message);
    else toast(message, "danger");
  }
}

const postMessage = (err) =>
  serverMessage(err, {
    404: "Bài chia sẻ này không còn nữa. Tải lại trang để cập nhật.",
  });

// Khóa nút trong lúc gửi: mỗi lần gọi là bật hoặc tắt, bấm đúp sẽ thành không đổi gì
async function toggleReaction(btn, kind, send) {
  btn.disabled = true;
  try {
    const [on, count] = await send();
    btn.setAttribute("aria-pressed", on);
    btn.innerHTML = reactionHtml(kind, on, count);
  } catch (err) {
    toast(postMessage(err), "danger");
  }
  btn.disabled = false;
}
function communityLike(e) {
  const btn = e.currentTarget;
  return toggleReaction(btn, "like", async () => {
    const r = await api.likePost(Number(btn.dataset.likePost));
    return [r.liked, Number(r.like_count || 0)];
  });
}
function communitySave(e) {
  const btn = e.currentTarget;
  return toggleReaction(btn, "save", async () => {
    const r = await api.savePost(Number(btn.dataset.savePost));
    return [r.saved, Number(r.save_count || 0)];
  });
}
async function communityFork(e) {
  const btn = e.currentTarget;
  setBusy(btn, true, "Đang sao chép…");
  try {
    const r = await api.forkPost(Number(btn.dataset.forkPost));
    toast(
      r.resource_type === "QUIZ"
        ? "Đã sao chép. Bản của bạn nằm ở trang Quiz, dưới dạng bản nháp."
        : "Đã sao chép. Bản của bạn nằm ở trang Flashcards.",
      "success",
      6000,
    );
  } catch (err) {
    toast(postMessage(err), "danger");
  }
  setBusy(btn, false);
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
    toast(`Đã tải ${filename}`, "success");
  } catch (err) {
    toast(
      serverMessage(err, {
        404: "Tệp này không còn trên máy chủ. Hãy tạo lại bản xuất.",
        409: "Tệp chưa tạo xong. Chờ một lát rồi tải lại trang.",
      }),
      "danger",
      6000,
    );
  }
  setBusy(btn, false);
}
async function submitExport(e) {
  e.preventDefault();
  const form = e.currentTarget;
  const btn = e.submitter;
  const fd = new FormData(form);
  const [resource_type, rawId] = String(fd.get("resource") || "").split(":");
  const resource_id = Number(rawId);
  if (!resource_type || !resource_id) {
    formError(form, "Hãy chọn nội dung cần xuất.");
    return;
  }
  formError(form, "");
  setBusy(btn, true, "Đang tạo tệp…");
  try {
    await api.createExport({
      resource_type,
      resource_id,
      file_format: fd.get("file_format"),
    });
    if (form.isConnected) closeModal();
    toast("Đã tạo xong, tệp nằm trên cùng trong khay", "success");
    if (currentRoute() === "/exports") render();
  } catch (err) {
    const message =
      err.status === 422 ? exportErrorText(err.message) : serverMessage(err);
    setBusy(btn, false);
    if (form.isConnected) formError(form, message);
    else toast(message, "danger", 6000);
    // Tạo hỏng thì backend vẫn lưu một bản ghi lỗi
    if (err.status === 422 && currentRoute() === "/exports") render();
  }
}
async function markRead(e) {
  const btn = e.currentTarget;
  setBusy(btn, true, "Đang lưu…");
  try {
    await api.markNotificationRead(Number(btn.dataset.readNotif));
  } catch (err) {
    toast(
      serverMessage(err, { 404: "Thông báo này không còn nữa." }),
      "danger",
    );
    setBusy(btn, false);
    if (err.status !== 404) return;
  }
  if (currentRoute() === "/notifications") render();
  else updateTopbarStatus();
}
async function saveProfile(e) {
  e.preventDefault();
  const form = e.currentTarget;
  const btn = e.submitter;
  const fd = new FormData(form);
  const value = (name) => fd.get(name).trim();
  const full_name = value("full_name");
  const ok = showFieldErrors(form, {
    full_name: full_name.length < 2 ? AUTH_MESSAGES.full_name : "",
    avatar_url: /^(https?:\/\/.*)?$/.test(value("avatar_url"))
      ? ""
      : "Địa chỉ ảnh phải bắt đầu bằng http:// hoặc https://",
  });
  if (!ok) return;
  formError(form, "");
  setBusy(btn, true, "Đang lưu…");
  try {
    await api.updateMe({
      full_name,
      avatar_url: value("avatar_url") || null,
      timezone: value("timezone") || undefined,
      locale: value("locale") || undefined,
    });
    const user = await api.me();
    saveUser(user);
    toast("Đã lưu hồ sơ", "success");
    if (currentRoute() === "/profile") render();
  } catch (err) {
    setBusy(btn, false);
    const message = serverMessage(err, {
      422: "Có thông tin chưa hợp lệ. Múi giờ phải viết như Asia/Ho_Chi_Minh.",
    });
    if (form.isConnected) formError(form, message);
    else toast(`Chưa lưu được hồ sơ. ${message}`, "danger", 6000);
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

window.addEventListener("hashchange", (e) => {
  // Bấm Back khi hộp thoại đang mở: đóng hộp; đang làm bài dở thì ở lại trang và hỏi trước.
  if (!isAuthed()) closeModal();
  else if (!requestCloseModal()) return history.pushState(null, "", e.oldURL);
  // Trong Landing, #features, #workflow, #tech chỉ cuộn trang; dựng lại sẽ chạy lại cảnh 3D
  if (!onLanding || isAuthed()) return render();
  if (currentRoute().startsWith("/")) window.scrollTo({ top: 0 });
});
document.addEventListener("submit", async (e) => {
  const form = e.target;
  if (!form.matches("[data-report]")) return;
  e.preventDefault();
  const reason = form.reason.value.trim();
  if (!reason) return form.reason.focus();
  setBusy(e.submitter, true, "Đang gửi…");
  try {
    await api.reportContent({
      content_type: form.dataset.report,
      content_id: Number(form.dataset.reportId),
      reason,
    });
    form.closest("details").outerHTML = '<p class="report-done" role="status">Đã gửi báo cáo. Cảm ơn bạn.</p>';
  } catch (err) {
    setBusy(e.submitter, false);
    toast(serverMessage(err, { 404: "Nội dung này không còn nữa." }), "danger");
  }
});
window.addEventListener("ssa:auth-expired", () => {
  toast("Phiên đăng nhập đã hết hạn", "warning");
  location.hash = "#/";
  render();
});
window.addEventListener("keydown", (e) => {
  if (e.key !== "Escape") return;
  if (document.querySelector("#modal-root .modal")) requestCloseModal();
  else if (document.querySelector(".mobile-scrim.show")) closeSidebarDrawer();
});

async function bootstrap() {
  if (isAuthed()) {
    try {
      const user = await api.me();
      saveUser(user);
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
