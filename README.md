# Pocket Tactics v8.1.0

Game cờ nhân phẩm phong cách **Đấu Trường Chân Lý (TFT / TFT Mobile)** 19 mùa, chạy **100% offline**, hỗ trợ cảm ứng và tay cầm Android.

## Tải file APK mới nhất (v8.1.0)

Tải trực tiếp file [`releases/pocket-tactics-v8.1.0.apk`](https://github.com/lkingduy/pocket-tactics-apk/raw/main/releases/pocket-tactics-v8.1.0.apk) (phiên bản `v8.1.0`, đang build tự động trên CI).

> Mở link trên bằng trình duyệt điện thoại / máy chơi game Android → tải về → **Cài đặt đè lên bản cũ (hoặc cài mới)**. *(Nếu bản APK được ký bằng khóa khác máy trước, vui lòng gỡ bản cũ trước khi cài đặt mới.)*

## Thay đổi mới nhất (v8.1.0 — Đồng bộ Sát Thương Mô Tả ↔ 1/2/3★ & Làm Tròn Số Tự Nhiên)

- **Đồng bộ nguồn sự thật duy nhất (SSOT) cho sát thương `1★ / 2★ / 3★`**:
  - Giữ nguyên sát thương thực chiến mạnh chuẩn TFT cho tướng 4–5 tiền ở mốc `3★` (ví dụ Yasuo Mùa 1: `350 / 543 / 3675`, Draven Mùa 1: `455 / 683 / 2093`), ghi thẳng giá trị chuẩn vào `starScaling` trên cả 19 mùa và bỏ ghi đè ngầm ở `3★` trong [`AbilityDefinition.effectivePowerForStar`](lib/models/set_definition.dart).
  - Đồng bộ toàn bộ cụm sát thương (và hồi máu) khớp 100% với `starScaling` trong mô tả kỹ năng (bao gồm cả các tướng lặp lại nhiều cụm sát thương trong mô tả).
  - Tách bạch `starScaling` sát thương và `shieldPower` cho 9 tướng vừa tạo khiên vừa gây sát thương (`s5_udyr`, `s6_morgana`, `s7_seraphine`, `s11_chogath`, `s11_ornn`, `s11_udyr`, `s11_yasuo`, `s16_sylas`, `s17_urgot`); sửa các tỉ lệ thiếu `%` và mô tả lệch số (`s4_irelia`, `s9_milio`, `s4_olaf`, `s9_quinn`, `s7_bard`, `s9_nilah`, `s11_yasuo`, `s10_viego`, `s13_urgot`, v.v.).
- **Làm tròn số tự nhiên cho sát thương, lá chắn & hồi máu**:
  - Làm tròn toàn bộ `starScaling`, `power`, `shieldPower` và mọi số sát thương/lá chắn/hồi máu thập phân trong mô tả trên cả 19 mùa bằng `ROUND_HALF_UP` khớp 100% với `.round()` của Dart (giữ nguyên số thập phân hợp lệ của thời gian `s`/`giây` như `1.25s`, `1.5/2.5 giây` và tốc độ đánh).
- **Cải thiện thẻ chi tiết tướng ([`champion_card.dart`](lib/widgets/game/champion_card.dart))**:
  - Giữ nguyên phần mô tả ở giá trị gốc; khi tướng có trang bị hoặc tộc/hệ thay đổi SMPT/SMCK, hiển thị rõ phần cộng/trừ thêm `(+X)` / `(-X)` ngay trong từng ô `★ / ★★ / ★★★` (cả hàng Sát thương/Hồi máu lẫn Tạo khiên).
  - Ẩn hàng `Sát thương (...)` ảo đối với các kỹ năng không gây sát thương (`dealsDamage == false`).
- **Chốt chặn kiểm định tự động (CI Parity Guard & Tests)**:
  - Bổ sung script chuẩn hóa [`tools/sync_damage_and_rounding_v81.py`](tools/sync_damage_and_rounding_v81.py), siết kiểm tra số nguyên & khớp cụm sát thương trong [`tools/build_and_verify_sets.py`](tools/build_and_verify_sets.py) (`--check` = **0 violations** trên 19 mùa / 1.210 tướng), đồng bộ [`tools/data/champion_overrides.json`](tools/data/champion_overrides.json), và thêm bộ test [`test/damage_parity_and_rounding_test.dart`](test/damage_parity_and_rounding_test.dart).

## Lịch sử phiên bản trước (v8.0.0 — SSOT Parity Overhaul Giai đoạn 1–5)

- **Giai đoạn 1 — Nền tảng Single Source of Truth (SSOT)**:
  - Bổ sung `signatureKey`, `dealsDamage`, `castMode` trên `AbilityDefinition`; ngắt hoàn toàn việc chiếm quyền `SignatureSkill` theo tên xuyên mùa (`s1/s3/s4/s14_zed` không còn clone sai; chỉ `s2_zed` / `s10_zed` / `s17_zed` đúng gốc).
  - Gỡ bỏ toàn bộ thưởng ẩn / khiên ảo 3★ (`isHigh3`/`is5g3`/`star3*`/`star3CcImmune`); đảm bảo `s4_samira` **không bao giờ tự tạo khiên ảo từ kỹ năng**.
  - Nối `TraitMechanicSpec.tierParams` trực tiếp vào `TraitMechanics.applySpawnStats` & `applyBoardStart`; chặn cộng trùng chỉ số (`brawler`) & rò khiên xuyên mùa (`vanguard` Mùa 4.5, `keeper` không double-shield).
- **Giai đoạn 2 — Chuẩn hóa 100 Lõi, 21 Cổng, 304 Ấn & 185 Trang bị**:
  - Chuyển toàn bộ **100 Lõi Công Nghệ** sang dữ liệu khai báo trên `AugmentDefinition` (xóa sạch nhánh `aug.id ==` trong `GameController`); sửa chọn mục tiêu kép cho Lõi Anh Hùng (dual carry + tank) đồng bộ UI == Combat == GameController.
  - Sửa 4 lỗi Cổng Dịch Chuyển (`item_portal` cấp 2 mảnh, `reg_bandle` hoạt động đúng với `pris_new_recruit`, `reg_void` +5 XP/vòng, thưởng sau vòng đi chợ).
  - Giữ đủ **304 Ấn ghép** (8 Xẻng + 8 Chảo × 19 mùa), chặn gắn/ghép trùng ấn tộc/hệ sẵn có và chặn cộng trùng synergy từ bản sao tướng.
  - Chỉnh **52 mô tả/chỉ số & 10 `passiveKey`** sai lệch trong `seasonal_items_data.dart`; khoanh vùng `%HP` của `bramble`/`dclaw`; nối đủ **7 nội tại tạo tác/đặc biệt còn thiếu** (`obsidian_cleaver`, `wits_end`, `lich_bane`, `blighting_jewel`, `innervating_locket`, `eternal_winter`, `unending_despair` + `unstable_chemtech`, `hullcrusher`, `horizon_focus`, `prowlers_claw`, `shadow_gargoyle`, `moonstone`).
- **Giai đoạn 3 — Chuẩn hóa Mùa 4.5 (58 tướng & 27 tộc/hệ)**:
  - Triển khai handler chuẩn **`samira_inferno_trigger`** cho **Samira** (lướt, Không Thể Cản Phá + **100% né đòn** trong 2s, xả đạn vật lý vào 3/3/9 mục tiêu — **0 khiên ảo từ chiêu**).
  - Nâng cấp **Liều Lĩnh (`daredevil`)**, **Song Đấu (`duelist`)**, và **Đại Sư (`adept`)** chạy thẳng từ `mechanicSpec.tierParams` (gỡ bỏ đoạn `adept` cũ ghi đè `3.0s` trong `CombatEngine` để đúng `2.0 / 3.5 / 6.0s`).
  - Thêm cơ chế **Giải Giới (`CcType.disarm`)** thật trong combat & hiển thị trên thẻ tướng (`s4_irelia`, `s4_rakan`, `s3_graves`, `s6_quinn`, `s7_qiyana`, `s7_rakan`, `s8_camille`, `s9_kassadin`).
  - Khôi phục đầy đủ `SignatureSkill.leeSinKick` và `SignatureSkill.veigarDarkStar` không bị `customHandlerKey` dự phòng che khuất.
- **Giai đoạn 4 — Chuẩn hóa 18 mùa còn lại (1.152 tướng & 542 tộc/hệ)**:
  - Sửa sạch **93/93 mô tả tộc/hệ vỡ/placeholder** (xóa sạch `%` rỗng, từ lặp `Tốc đánh Tốc Độ Đánh`, `Mốc (N) kích hoạt hiệu ứng`, `null`) trên các mùa 3, 4.5, 5.5, 6.5, 7.5, 8.5, 9.5, 10, 11, 12, 13, 15, 16, 17.
  - Sửa sạch **18/18 placeholder `(MáuSMPT)` / `(MáuSMCK)`** trên mô tả tướng (Mùa 9, 11, 12, 14, 15, 16, 17) và bổ sung các hiệu ứng thiếu (`pull` cho `s6_zac`/`s9_nautilus`, `selfHeal` cho `s14_drmundo`/`s14_gragas`/`s14_zac`/`s15_garen`/`s15_kennen`/`s15_swain`/`s16_illaoi`/`s16_garen`/`s16_drmundo`/`s17_gragas`/`s19_ekko`, bỏ cờ giả `sunder`/`shred` trên `s8_sivir`/`s8_gnar`, gỡ trùng `s17_reksai`).
- **Giai đoạn 5 — Khóa CI Parity Guard & Kiểm thử tự động 19 mùa**:
  - Siết chặt [`tools/build_and_verify_sets.py`](tools/build_and_verify_sets.py) (`--check` = **0 violations** trên 19 mùa, 569 tộc/hệ, 1.210 tướng, 185 trang bị, 100 lõi, 21 cổng), bổ sung [`tools/audit_parity_matrix.py`](tools/audit_parity_matrix.py) vào [`.github/workflows/parity_ci.yml`](.github/workflows/parity_ci.yml) và thêm workflow [`.github/workflows/build_release_apk.yml`](.github/workflows/build_release_apk.yml).
  - Bổ sung 2 bộ test mới [`test/parity_phase1_phase2_ssot_test.dart`](test/parity_phase1_phase2_ssot_test.dart) và [`test/parity_phase3_to_5_all19_test.dart`](test/parity_phase3_to_5_all19_test.dart) (gồm smoke-test giao tranh 4v4 sống trên **cả 19 mùa**). Tổng cộng **280/280 test PASS**, `flutter analyze` **0 issues**.

## Lịch sử phiên bản trước (v7.9.0)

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
