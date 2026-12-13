# Smart Study Assistant — Tổng quan hệ thống

> Tài liệu tổng hợp để làm việc với dự án (có thể đổi tên thành `CLAUDE.md` ở thư mục gốc để Claude Code tự đọc).
> Nhiệm vụ hiện tại: **làm lại toàn bộ giao diện web (`frontend/`) và mobile (`mobile_flutter/`)**, KHÔNG đụng backend, database, thuật toán AI.

## 1. Dự án là gì

Ứng dụng hỗ trợ học tập bằng AI cho sinh viên (giao diện tiếng Việt). Người dùng tải tài liệu (PDF/DOCX/TXT/MD), hệ thống tách đoạn + tạo embedding, rồi từ đó:

- **AI Chat (RAG)**: hỏi đáp dựa trên tài liệu, có trích dẫn nguồn.
- **Quiz**: AI sinh câu hỏi trắc nghiệm (engine V5, V4, theo chủ đề yếu, thích ứng, đến hạn), làm bài, chấm điểm, giải thích.
- **Flashcards**: sinh bộ thẻ, ôn tập lặp lại ngắt quãng (đánh giá 0–3).
- **Kế hoạch học (Study plans)**: tạo lịch học theo môn và ngày, đánh dấu hoàn thành.
- **Phân tích**: mức nắm vững, chủ đề yếu, đề xuất, lịch ôn 7 ngày.
- **Gamification**: XP, streak, huy hiệu.
- **Cộng đồng**: chia sẻ quiz/bộ thẻ, thích, lưu, sao chép.
- **Xuất file** PDF/DOCX, **Thông báo**, **Hồ sơ**.

## 2. Kiến trúc tổng thể (monorepo)

```
smart-study-assistant/
├── backend/          FastAPI + PostgreSQL (pgvector) + Ollama  → KHÔNG SỬA
├── frontend/         Web: HTML + CSS + JavaScript thuần (ES modules, không framework, không build)
├── mobile_flutter/   App Flutter (Android, chạy được cả Chrome)
└── docker-compose.yml  db + ollama + backend + frontend
```

Luồng: `Web / Mobile  ──HTTP JSON + JWT──▶  FastAPI /api/v1  ──▶  PostgreSQL + pgvector`, và backend gọi `Ollama` (model `qwen3-quiz` dựa trên qwen3:8b để chat/sinh quiz, `embeddinggemma` để embedding). Có OCR tiếng Việt (tesseract) cho PDF scan.

Cả web và mobile chỉ là **lớp giao diện gọi API** — mọi logic nghiệp vụ nằm ở backend. Vì vậy đổi giao diện an toàn miễn là giữ nguyên lời gọi API.

## 3. Backend (chỉ để tham khảo)

- Python, FastAPI 0.141, SQLAlchemy 2, Alembic, Pydantic 2, PyJWT, argon2.
- Entry: `backend/app/main.py`, router gộp ở `app/api/v1/router.py`, prefix `/api/v1`.
- Routers: `auth, users, subjects, documents, chat, quizzes, flashcards, study_plans, analytics, gamification, community, exports, notifications, health` (~40 endpoint). Danh sách đầy đủ: `frontend/src/api.js` → `ENDPOINT_CATALOG`, và `frontend/ENDPOINT_COVERAGE.md`.
- Swagger khi chạy: `http://127.0.0.1:8000/docs`.
- ~45 bảng DB (`app/db/models.py`): users, subjects, documents, document_chunks, chunk_embeddings, conversations, messages, message_citations, quizzes, questions, quiz_attempts, flashcard_decks, flashcards, study_plans, study_tasks, topic_mastery, user_gamification, badges, community_posts, export_jobs, notifications…
- `quiz_service.py` rất lớn (~18.000 dòng) — không cần đọc khi làm UI.

### Chạy backend nhanh nhất
```bash
docker compose up -d        # tại thư mục gốc; lần đầu sẽ tải model Ollama (~5GB+)
```
Web chạy ở `http://localhost:5173`, API ở `http://localhost:8000`.
Hoặc chạy tay: xem `backend/README.md` (cần PostgreSQL + pgvector, `.env` từ `.env.example`, `uvicorn app.main:app --reload --port 8000`).

## 4. Web frontend (`frontend/`)

**Công nghệ:** HTML/CSS/JS thuần, không React/Vue, không bundler. Chạy bằng `python -m http.server 5173` (hoặc `npm run dev`). Docker dùng nginx.

| File | Vai trò | Kích thước |
|---|---|---|
| `index.html` | Khung trang: loader, nền "ambient" (orb + grain), nền Vanta Birds (three.js), `#toast-root`, `#modal-root`, `#app` | 56 dòng |
| `config.js` | `API_BASE_URL` (mặc định `http://127.0.0.1:8000/api/v1`, có thể ghi đè qua localStorage `ssa_api_base`) | |
| `src/app.js` | Điều phối: router theo hash (`#/quizzes`…), render, gắn sự kiện (bindEvents), sidebar thu gọn/drawer, kiểm tra health, đếm thông báo | ~35 KB |
| `src/views.js` | **Toàn bộ giao diện các trang**, viết dưới dạng chuỗi HTML template (`` `<div class="...">` ``). Có `renderRoute()`, `shell()`, `landing()`, `dashboard()`, `subjectsView()`… và các modal | ~49 KB |
| `src/ui.js` | Thành phần dùng chung: bộ icon SVG, `button`, `badge`, `toast`, `modal`, `emptyState`, `skeletonCards`, hiệu ứng `revealElements`, `initTilt` | ~6 KB |
| `src/api.js` | Client gọi API, tự refresh token, `ENDPOINT_CATALOG` | ~12 KB |
| `src/state.js` | State + localStorage (`ssa_auth`, `ssa_ui`) | nhỏ |
| `src/styles.css` | **Toàn bộ CSS** (~3.900 dòng, 11 media query) | ~70 KB |
| `src/vanta-birds.js` | Hiệu ứng nền chim bay | nhỏ |
| `src/views_before_frontend_learning_reliability_v1.js` | Bản backup cũ, không được import — có thể bỏ qua | |
| `scripts/*.py` | Các script test/patch frontend (kiểm tra chuỗi trong file) — đổi UI có thể làm vài test này fail | |

**Các route (trang):** `/` Tổng quan · `/subjects` Môn học · `/documents` Tài liệu · `/chat` AI Chat · `/quizzes` Quiz · `/flashcards` · `/study-plans` Kế hoạch · `/analytics` Phân tích · `/community` Cộng đồng · `/exports` Xuất file · `/notifications` · `/profile` · `/developer` (bản đồ endpoint). Chưa đăng nhập → trang `landing()`.

**Giao diện hiện tại (design tokens trong `:root` của styles.css):**
- Nền giấy kem `--paper #f5f0e8`, `--paper-2 #fffaf2`, chữ `--ink #161616`, `--muted #6f6c68`
- Màu nhấn pastel: `--lime #b9ff63`, `--peach #ffc7a8`, `--lav #cdbdff`, `--sky #a9e7ff`, `--rose #ff9db4`
- Bo góc lớn `--radius 28px` / `--radius-sm 18px`, sidebar 258px
- Font: **Be Vietnam Pro** (tiêu đề) + **DM Sans** (nội dung), từ Google Fonts
- Chỉ có giao diện sáng (không có dark mode thật trên web)

**Cách đổi giao diện web:** đổi token trong `:root` + viết lại `styles.css`; đổi cấu trúc HTML trong `views.js`/`ui.js`. Lưu ý **giữ nguyên các thuộc tính `data-*`, `id`, `name` của form và class mà `app.js` dùng để gắn sự kiện** (ví dụ `.sidebar`, `.mobile-scrim`, `.app-shell`, `[data-health-text]`, `.pulse-dot`…) — nếu đổi phải sửa cả `app.js`.

## 5. Mobile (`mobile_flutter/`)

**Công nghệ:** Flutter (Dart ≥3.5, template Flutter 3.35.4), Material 3. Package: `http`, `flutter_secure_storage`, `shared_preferences`, `file_picker`. Android: Gradle 8.12, AGP 8.9.1, Kotlin 2.1.0, **JDK 17**.

| File | Vai trò |
|---|---|
| `lib/main.dart` | Khởi động, chọn AuthScreen hoặc StudyShell theo trạng thái đăng nhập, áp theme sáng/tối |
| `lib/core/theme.dart` | **Toàn bộ màu, chữ, nút, input, thanh điều hướng** — có cả light và dark (`themeMode` lưu trong SharedPreferences) |
| `lib/core/api.dart` | HTTP, JWT/refresh, upload — không chứa giao diện |
| `lib/widgets/common.dart` | Widget dùng chung: `Reveal`, `Pressable`, `Floating`, `CountUp`, `Panel`, `Heading`, `EmptyState`, `AsyncView`, `ActionButton`, `ItemTile` |
| `lib/screens/shell.dart` | Khung chính: `StudyShell`, thanh điều hướng nổi `_FloatingNav`, `HomeScreen`, `ProfileScreen` |
| `lib/screens/auth.dart` | Đăng nhập / đăng ký / cấu hình URL máy chủ |
| `lib/screens/subjects.dart` | Môn học |
| `lib/screens/library.dart` | Tài liệu, xem tài liệu, chọn tài liệu |
| `lib/screens/learning.dart` | Quiz + Flashcard: tạo, làm bài, ôn tập |
| `lib/screens/chat.dart` | Danh sách hội thoại + màn hình chat |
| `lib/screens/plans.dart` | Kế hoạch học |
| `lib/screens/extras.dart` | Thông báo, Cộng đồng |
| `lib/screens/advanced.dart` | Phân tích, Xuất file, Sửa hồ sơ, Quiz/Bộ thẻ thủ công, Xem trước quiz V5 |
| `test/` | Test API, form, layout, flashcard |

**Giao diện hiện tại (theme.dart):** tông **xanh ngọc (teal)** `brand #0E9F94`, `brandDeep #0B5F66`, nhấn cam `accent #FF8A4C`, chữ `#0F2A2E`, nền `#F2F8F7`; dark mode nền `#0C181B`. Nút cao 52, bo góc 14–18. (README_VI ghi "tông tím–trắng" nhưng code hiện là teal — README đã cũ.)

→ **Web và mobile hiện KHÔNG cùng một ngôn ngữ thiết kế** (web: kem + pastel; mobile: teal + cam). Khi làm lại nên thống nhất một bộ design token chung cho cả hai.

**Code style lưu ý:** code Dart viết rất nén (nhiều widget trên một dòng). Có thể chạy `dart format lib` trước khi sửa cho dễ đọc.

**URL API của app:** emulator `http://10.0.2.2:8000/api/v1`, Chrome `http://127.0.0.1:8000/api/v1`, điện thoại thật nhập IP LAN trong màn hình cấu hình. Hoặc `flutter run --dart-define=API_BASE_URL=...`.

## 6. Thiết lập môi trường mobile (VS Code)

1. Cài Flutter SDK, thêm `flutter\bin` vào PATH, chạy `flutter doctor`.
2. Cài extension **Flutter** (kèm Dart) trong VS Code.
3. Mở thẳng thư mục `mobile_flutter` (thư mục có `pubspec.yaml`) hoặc dùng workspace gốc.
4. Trong `mobile_flutter`: `flutter pub get` → `flutter analyze` → `flutter test` (hoặc `setup_android.bat`).
5. Chạy: `flutter run -d chrome` (nhanh nhất để xem UI) hoặc chọn emulator Android.

## 7. Nguyên tắc khi làm lại giao diện

- Không sửa `backend/`, `frontend/src/api.js`, `mobile_flutter/lib/core/api.dart` (trừ khi thật cần).
- Giữ nguyên toàn bộ chức năng, tên trường form, payload API, luồng điều hướng.
- Web: bắt đầu từ token `:root` → layout `shell()`/sidebar → từng trang trong `views.js`.
- Mobile: bắt đầu từ `theme.dart` → `widgets/common.dart` → `shell.dart` → từng màn hình.
- Hỗ trợ tiếng Việt có dấu (font phải có glyph tiếng Việt; dự án từng phải fix line-height tiêu đề tiếng Việt).
- Làm trên nhánh git riêng, commit từng phần nhỏ để bạn cùng nhóm dễ review.
