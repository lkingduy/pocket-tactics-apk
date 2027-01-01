# Pocket Tactics v7.9.0

Game cờ nhân phẩm phong cách **Đấu Trường Chân Lý (TFT / TFT Mobile)** 19 mùa, chạy **100% offline**, hỗ trợ cảm ứng và tay cầm Android.

## Tải file APK mới nhất (v7.9.0)

Tải trực tiếp file [`releases/pocket-tactics-v7.9.0.apk`](https://github.com/lkingduy/pocket-tactics-apk/raw/main/releases/pocket-tactics-v7.9.0.apk) (phiên bản `v7.9.0`, `88.1 MiB` / `92.4 MB`).

> Mở link trên bằng trình duyệt điện thoại / máy chơi game Android → tải về → **Cài đặt đè lên bản cũ (hoặc cài mới)**.

## Thay đổi mới nhất (v7.9.0)

- **Sửa toàn diện hiệu ứng 1.210 tướng trên cả 19 mùa**:
  - **Duyệt & sửa triệt để Mùa 4.5**: **Nasus** (`Lão Hóa`) chuyển về `singleNuke` + `dotDamage` gây sát thương phép theo thời gian trong 5s kèm **Tê Tái** lên kẻ địch nhiều Máu nhất (**không còn tự tạo khiên ảo**); **Annie** (`Khiên Lửa`) tạo khiên thật; **Janna** (`Mắt Bão`) tạo khiên & tăng SMCK cho đồng minh; **Braum** & **Tahm Kench** nhận **Giảm Sát Thương (`damageReductionBuff`)** đúng bản chất (không còn khiên giả/tốc đánh giả); **Lulu** (`Khổng Lồ Hóa`) tăng Máu tối đa đồng minh & hất tung; **Fiora** (`Phản Đòn`) miễn nhiễm sát thương/CC + làm choáng; **Vladimir** (`Truyền Máu`) hồi máu đồng minh; **Twisted Fate** (`Phi Bài`) `lineShot`; **Zilean** (`Đảo Ngược Số Phận`) ban hồi sinh cho đồng minh; **Brand** & **Wukong** khôi phục CC; **Aatrox** kéo kẻ địch xa nhất; **Morgana** DoT + giảm Kháng phép + hồi máu; **Olaf** miễn khống chế; **Nidalee** ném lao tầm xa (gỡ bỏ `nidalee_cougar_form` sai mùa); **Yone** `lineShot` + Phân Tách/Cào Xé; **Sivir** tăng tốc đánh đồng minh; khôi phục đầy đủ `customHandlerKey` cho **Lee Sin**, **Sett**, **Veigar**, **Azir**, **Elise**, **Pyke**, **Zed**.
  - Khôi phục toàn bộ `effects[]` & `customHandlerKey` bị mất ở các mùa `.5` (**Mùa 3.5 → 9.5**) từ lịch sử chuẩn; loại bỏ toàn bộ `shieldBuff` giả, `shieldPower` ảo, `dashStrike`/`spinWhirlwind` trên tướng tầm xa, sai lệch vật lý/phép (`isMagic`), thiếu CC/hồi máu/lá chắn và mô tả vỡ placeholder trên cả 19 mùa.
- **Mở rộng 8 cơ chế kỹ năng lõi & hoàn thiện 185 trang bị**:
  - Thêm 8 `AbilityEffectType` mới trong engine: `dotDamage`, `damageReductionBuff`, `allyShield`, `allyMaxHpBuff`, `ccImmune`, `invulnerableParry`, `allyRevive`, `allyBuffStats`.
  - Hoàn thiện **scaling nội tại Ánh Sáng cho 16 món `rad_*` còn thiếu** (`rad_giantslayer`, `rad_gunblade`, `rad_edge_of_night`, `rad_steraks_gage`, `rad_statikk_shiv`, `rad_ionic_spark`, `rad_protectors_vow`, `rad_adaptive_helm`, `rad_hand_of_justice`, `rad_steadfast_heart`, `rad_evenshroud`, `rad_quicksilver`, `rad_guardbreaker`, `rad_red_buff`, `rad_morellonomicon`, `rad_last_whisper`) — toàn bộ 36/36 trang bị Ánh Sáng giờ đều có nội tại vượt trội rõ rệt so với bản thường.
  - Sửa & đồng bộ mô tả chỉ số cho `sup_locket` (+20 Giáp/Kháng phép) và `rad_edge_of_night` (tách rõ +20% TĐ cơ bản và +35% TĐ nội tại).
- **Đồng bộ 569 tộc/hệ trên 19 mùa**:
  - Đồng bộ **183 mốc chỉ số `label` ↔ `bonus`** bị lệch (bao gồm Chiến Tướng, Nhẫn Giả, Thần Rừng, Song Đấu, Tiên Phong, Chiến Binh Mùa 5.5...).
  - Điền đầy đủ toàn bộ **43+ mô tả tộc/hệ bị mất số / lỗi placeholder** (`None`, `%`, `trong giây`, `...`), kiểm tra lại các tộc `s5:skirmisher`, `s8:admin`, `s8:ox_force`, `s8:mascot`, `s8:prankster`, `s8:duelist`, `s13:sniper`, `s14:nitro`, `s9:bruiser`.
- **Nâng cấp Bảng Ghép Trang Bị 3 tab & hiển thị Công thức Ấn trong Chi tiết Tộc/Hệ**:
  - Sửa nhãn mùa thành đúng **`Mùa 3.5`–`Mùa 9.5`** trong Bảng Ghép Trang Bị.
  - Thêm 3 tab tra cứu rõ ràng: **`Ghép 10×10`** (nổi bật nút **Xẻng** & **Chảo** bằng viền vàng/cam), **`Ấn Mùa Này`** (hiển thị trọn bộ 8 Ấn Xẻng + 8 Ấn Chảo kèm biểu tượng tộc/hệ + danh sách ấn **Sách Chọn Ấn**), và **`Đồ Đặc Biệt`** (36 Ánh Sáng, 22 Tạo Tác Ornn, 12 Hỗ Trợ, Đồ theo mùa, 6 Vật phẩm tiêu thụ).
  - Trong popup **Chi tiết Tộc/Hệ**, hiển thị trực tiếp **công thức ghép Ấn** (VD: **Ấn Long Tộc = Xẻng Vàng + Gậy Quá Khổ**) hoặc badge nhận qua **Sách Chọn Ấn**.
- **Hệ thống chống sai lệch vĩnh viễn (Single Source of Truth + CI Parity Guard)**:
  - Lưu khóa toàn bộ override chuẩn tại `tools/data/emblem_recipes.json`, `tools/data/champion_overrides.json`, và `tools/data/trait_overrides.json`.
  - Hợp nhất pipeline kiểm định duy nhất [`tools/build_and_verify_sets.py`](tools/build_and_verify_sets.py) (loại bỏ hoàn toàn fallback đoán mò theo archetype).
  - Bổ sung bộ test chốt chặn [`test/tft_parity_guard_test.dart`](test/tft_parity_guard_test.dart) và GitHub Actions CI [`.github/workflows/parity_ci.yml`](.github/workflows/parity_ci.yml) tự động chạy kiểm tra dữ liệu + `flutter analyze` + `flutter test` ở mỗi lần cập nhật.

### Bảng nhanh Ấn Xẻng Vàng & Chảo Vàng — Mùa 4.5 (Định Mệnh: Lễ Hội Quái Thú)

| Mảnh ghép | Xẻng Vàng + Mảnh | Chảo Vàng + Mảnh |
| :--- | :--- | :--- |
| Kiếm B.F | Ấn Thánh Thần (`divine`) | Ấn Đồ Tể (`slayer`) |
| Cung Gỗ | Ấn Song Đấu (`duelist`) | Ấn Thiện Xạ (`sharpshooter`) |
| **Gậy Quá Khổ** | **Ấn Long Tộc (`dragonsoul`)** | Ấn Linh Hồn (`spirit`) |
| Nước Mắt | Ấn Pháp Sư (`mage`) | Ấn Khai Sáng (`enlightened`) |
| Giáp Lưới | Ấn Tiên Phong (`vanguard`) | Ấn Đấu Sĩ (`brawler`) |
| Áo Choàng Bạc | Ấn Thần Rừng (`elderwood`) | Ấn Bí Ẩn (`mystic`) |
| Đai Khổng Lồ | Ấn Chiến Tướng (`warlord`) | Ấn Cuồng Giáo (`cultist`) |
| Găng Đấu Tập | Ấn Sát Thủ (`assassin`) | Ấn Đao Phủ (`executioner`) |

> Ngoài ra: **Xẻng + Xẻng = Vương Miện Chiến Thuật**, **Xẻng + Chảo = Áo Choàng Chiến Thuật**, **Chảo + Chảo = Khiên Chiến Thuật**.

## Lịch sử phiên bản trước (v7.8.0)

- Chuẩn hóa 16 ấn độc lập/mùa trên 19 mùa (bao gồm `Xẻng + Gậy = Ấn Long Tộc` ở Mùa 4.5), mở rộng 185 trang bị (36 Ánh Sáng, 22 Tạo Tác, 12 Hỗ Trợ, Kim Long / Ngoại Lai / Hóa Kỹ Zaun), 3 vật phẩm tiêu thụ mới (**Máy Nhân Bản Cỡ Nhỏ**, **Sách Chọn Ấn**, **Nâng Cấp Tuyệt Tác**), cân bằng CC & AI Bot xếp vị trí theo bậc rank (Vàng → Thách Đấu).
