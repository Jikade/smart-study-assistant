# Danh sách toàn bộ giao diện — Smart Study Assistant

Quét tự động từ mã nguồn (repo Jikade/smart-study-assistant, 12/12/2026).
Đánh dấu `[x]` khi đã làm lại xong từng mục.

**Tổng: Web 16 trang + 18 modal · Mobile 28 màn hình + 11 hộp thoại**

---

## A. WEB (`frontend/`)

### A1. Khung dùng chung — làm trước tiên (ảnh hưởng mọi trang)
- [ ] Màn hình loading khi mở web (`index.html` → `#page-loader`)
- [ ] Nền ambient (orb + grain) + nền chim bay Vanta (`index.html`, `vanta-birds.js`)
- [ ] Layout chính: sidebar 12 mục + topbar (trạng thái backend, chuông thông báo) — `views.js → shell()`
- [ ] Toast thông báo, khung modal chung, nút, badge, empty state, skeleton — `ui.js`

### A2. Trang (16)
| # | Trang | Route | Hàm trong `views.js` |
|---|---|---|---|
| [ ] 1 | Landing (khi chưa đăng nhập) | — | `landing()` |
| [ ] 2 | Tổng quan / Dashboard | `#/` | `dashboard()` |
| [ ] 3 | Môn học | `#/subjects` | `subjectsView()` |
| [ ] 4 | Tài liệu | `#/documents` | `documentsView()` |
| [ ] 5 | AI Chat | `#/chat` | `chatView()` (+ `openConversation()` mở hội thoại trong trang) |
| [ ] 6 | Quiz | `#/quizzes` | `quizzesView()` |
| [ ] 7 | Flashcards | `#/flashcards` | `flashcardsView()` |
| [ ] 8 | Kế hoạch học | `#/study-plans` | `studyPlansView()` |
| [ ] 9 | Phân tích | `#/analytics` | `analyticsView()` |
| [ ] 10 | Cộng đồng | `#/community` | `communityView()` |
| [ ] 11 | Xuất file | `#/exports` | `exportsView()` |
| [ ] 12 | Thông báo | `#/notifications` | `notificationsView()` |
| [ ] 13 | Hồ sơ | `#/profile` | `profileView()` |
| [ ] 14 | Developer (bản đồ endpoint, không có trong sidebar) | `#/developer` | `developerView()` |
| [ ] 15 | Trang 404 "Không tìm thấy trang" | route sai | trong `renderRoute()` |
| [ ] 16 | Trang lỗi "Không thể tải trang" | khi lỗi | `app.js → render()` |

### A3. Modal / popup (18)
| # | Modal | Mở từ | Vị trí code |
|---|---|---|---|
| [ ] 1 | Đăng nhập / Đăng ký | Landing | `views.js → authModal()` |
| [ ] 2 | Tạo / Chỉnh sửa môn học | Môn học | `createSubjectModal()` |
| [ ] 3 | Upload tài liệu | Tài liệu | `uploadModal()` |
| [ ] 4 | Chi tiết tài liệu (đoạn trích…) | Tài liệu | `openDocument()` |
| [ ] 5 | Cuộc trò chuyện mới | AI Chat | `conversationModal()` |
| [ ] 6 | Tạo quiz (AI, chọn chế độ) | Quiz | `generateQuizModal()` |
| [ ] 7 | Tạo quiz thủ công | Quiz | `app.js` (~dòng 516) |
| [ ] 8 | Chi tiết quiz | Quiz | `openQuiz()` |
| [ ] 9 | Làm quiz | Quiz | `startQuiz()` |
| [ ] 10 | Kết quả quiz | sau khi nộp | `app.js` (~dòng 763) |
| [ ] 11 | Lỗi "Không tạo được quiz" | khi tạo lỗi | `app.js` (~dòng 631) |
| [ ] 12 | Tạo flashcard bằng AI | Flashcards | `generateDeckModal()` |
| [ ] 13 | Chi tiết bộ thẻ | Flashcards | `openDeck()` |
| [ ] 14 | Ôn flashcard (lật thẻ, chấm 0–3) | Flashcards | `reviewDue()` |
| [ ] 15 | Tạo kế hoạch học | Kế hoạch | `generatePlanModal()` |
| [ ] 16 | Chi tiết kế hoạch | Kế hoạch | `openPlan()` |
| [ ] 17 | Chia sẻ tài nguyên lên cộng đồng | Cộng đồng | `publishCommunityModal()` |
| [ ] 18 | Tạo export (PDF/DOCX) | Xuất file | `exportModal()` |

Ngoài ra có 2 hộp `confirm()` mặc định của trình duyệt ("Xóa môn học này?", "Xóa tài liệu này?") trong `app.js` — nên thay bằng modal tự thiết kế cho đồng bộ.

---

## B. MOBILE (`mobile_flutter/lib/`)

### B1. Thành phần dùng chung — làm trước tiên
- [ ] Theme sáng + tối (màu, chữ, nút, input, chip, snackbar) — `core/theme.dart`
- [ ] Widget chung: `Panel`, `Heading`, `ItemTile`, `ActionButton`, `EmptyState`, `AsyncView` (loading/lỗi), hiệu ứng `Reveal`/`Pressable`/`Floating`/`CountUp` — `widgets/common.dart`
- [ ] Thanh điều hướng nổi 5 tab — `screens/shell.dart → _FloatingNav`

### B2. Màn hình (28)
**Khởi động & đăng nhập**
- [ ] 1. Loading khi mở app — `main.dart`
- [ ] 2. Lỗi kết nối (`ConnectionError`) — `main.dart`
- [ ] 3. Đăng nhập / Đăng ký (`AuthScreen`) — `auth.dart`

**5 tab chính** (`StudyShell` — `shell.dart`)
- [ ] 4. Trang chủ (`HomeScreen`) — `shell.dart`
- [ ] 5. Tài liệu (`LibraryScreen`) — `library.dart`
- [ ] 6. Luyện tập (`LearningScreen`, có nút chuyển Quiz/Flashcard) — `learning.dart`
- [ ] 7. Lịch học (`PlansScreen`) — `plans.dart`
- [ ] 8. Cá nhân (`ProfileScreen`, có chọn giao diện sáng/tối) — `shell.dart`

**Môn học** — `subjects.dart`
- [ ] 9. Danh sách môn học (`SubjectsScreen`)
- [ ] 10. Chi tiết môn học (`SubjectDetail`)

**Tài liệu** — `library.dart`
- [ ] 11. Chi tiết tài liệu (`DocumentScreen`)
- [ ] 12. Chọn tài liệu nguồn (`DocumentPicker`)

**AI Chat** — `chat.dart`
- [ ] 13. Danh sách hội thoại "Trợ lý AI" (`ConversationsScreen`)
- [ ] 14. Màn hình chat (`ChatScreen`)

**Luyện tập** — `learning.dart`
- [ ] 15. Tạo quiz / bộ thẻ bằng AI (`GenerateScreen`)
- [ ] 16. Chi tiết quiz / bộ thẻ "Sẵn sàng luyện tập" (`LearningDetail`)
- [ ] 17. Làm quiz + kết quả (`QuizScreen`)
- [ ] 18. Ôn flashcard (`ReviewScreen`)

**Lịch học** — `plans.dart`
- [ ] 19. Kế hoạch mới (`CreatePlan`)
- [ ] 20. Chi tiết kế hoạch (`PlanDetail`)

**Khác** — `extras.dart`
- [ ] 21. Thông báo (`NotificationsScreen`)
- [ ] 22. Cộng đồng (`CommunityScreen`)

**Nâng cao** — `advanced.dart`
- [ ] 23. Phân tích học tập (`AnalyticsScreen`)
- [ ] 24. Xuất tệp — danh sách (`ExportsScreen`)
- [ ] 25. Tạo bản xuất PDF/DOCX (`CreateExportScreen`)
- [ ] 26. Chỉnh sửa hồ sơ (`EditProfileScreen`)
- [ ] 27. Tạo quiz thủ công (`ManualQuizScreen`)
- [ ] 28. Tạo bộ thẻ thủ công (`ManualDeckScreen`)
- [ ] (+) Xem trước quiz V5 (`QuizPreviewScreen`) — màn hình phụ, tính chung với #15/#27

### B3. Hộp thoại (11)
Dùng chung 2 mẫu trong `widgets/common.dart` → chỉ cần thiết kế lại 2 mẫu này là áp dụng cho tất cả:
- [ ] Mẫu nhập liệu `fieldsDialog`: Kết nối máy chủ · Môn học mới · Sửa môn học · Đặt tên cuộc trò chuyện (4)
- [ ] Mẫu xác nhận `confirm`: Đăng xuất · Xóa môn học · Nộp bài quiz · Rời bài làm · Công khai lên cộng đồng (5)
- [ ] Hộp thoại riêng trong Cộng đồng (`extras.dart`, AlertDialog) (1)
- [ ] Bộ chọn ngày (`showDatePicker`) trong Kế hoạch mới — chỉnh qua theme (1)

---

## Gợi ý thứ tự làm
1. Chốt bộ design token chung (màu, font, bo góc, khoảng cách) cho cả web và mobile.
2. Web: A1 → Landing + Đăng nhập → Dashboard → các trang còn lại → modal.
3. Mobile: B1 → Đăng nhập → 5 tab chính → màn hình con → hộp thoại.
4. Kiểm tra cả chế độ tối trên mobile (web hiện chưa có dark mode).
