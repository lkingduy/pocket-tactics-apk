# Pocket Tactics v6.2.0 (Chảo Vàng Đầy Đủ, Sân Đấu 3D Chuẩn TFT & Hàng Chờ 3D Nâng Cao, Thanh Lõi Công Nghệ Không Đè Bàn Cờ / Item)

Game cờ nhân phẩm chuẩn **Đấu Trường Chân Lý (TFT / TFT Mobile)** với **sân đấu đảo nổi 3D phối cảnh pinhole thực sự**, **đầy đủ Chảo Vàng & đồ ghép trên cả 19 mùa**, đồ họa **HD/3D 192px mượt có cử động khớp xương 3D**, chạy **100% offline**, tối ưu cho cả cảm ứng và tay cầm vật lý trên **Retroid Pocket 4 Pro**.

## Tải file APK mới nhất (v6.2.0)
Tải trực tiếp file [`releases/pocket-tactics-v6.2.0.apk`](https://github.com/lkingduy/pocket-tactics-apk/raw/main/releases/pocket-tactics-v6.2.0.apk) (phiên bản `v6.2.0`, `79.9 MiB` / `83.8 MB`).

> Repo đang để **Public**, mở trực tiếp link trên bằng trình duyệt của điện thoại / Retroid Pocket 4 Pro → tải về → **Cài đặt đè lên bản cũ (hoặc cài mới)**.

## Điểm mới ở bản v6.2.0 (Chảo Vàng Đầy Đủ, Sân Đấu 3D Chuẩn TFT & Hàng Chờ 3D Nâng Cao, Thanh Lõi Công Nghệ Không Đè Bàn Cờ / Item)
- **Bổ sung đầy đủ Chảo Vàng (`frying_pan`) & 10 trang bị liên quan làm trang bị cốt lõi cho cả 19 mùa**:
  - Chuyển **`frying_pan`**, **Áo Choàng Chiến Thuật** (`tacticians_cape`: `Xẻng + Chảo`, `+1 ô đội hình`, `+100 Máu`, `+10% Tốc đánh`, rơi `+1 Vàng` mỗi 10s), **Khiên Chiến Thuật** (`tacticians_shield`: `Chảo + Chảo`, `+1 ô đội hình`, `+180 Khiên`, `+15 Giáp/Kháng phép`, đầu trận cả đội `+100 Khiên` & rơi `+1 Vàng` khi tướng cầm khiên bị hạ gục) và **8 Ấn Hệ từ Chảo** (`emblem_pan_*`) vào [`ItemsData.allItems`](lib/data/items_data.dart) (bỏ ràng buộc Mùa 12, giữ đúng **142/142 icon riêng biệt**, 0 trùng lặp với [`SeasonalItemsData`](lib/data/seasonal_items_data.dart)).
  - Sửa `iconKey` chuẩn từng file PNG riêng (`64×64` cho Chảo Vàng/Áo Choàng/Khiên, icon riêng cho toàn bộ 16 Ấn Xẻng & Chảo) và preload đầy đủ trong [`PixelAssetCache`](lib/services/pixel_asset_cache.dart).
  - Sửa ánh xạ Ấn Chảo tất định, không trùng lặp trong [`SetDefinition.emblemTraitFor`](lib/models/set_definition.dart) trên cả 19 mùa (thay `hashCode` bằng bảng ánh xạ ưu tiên Hệ chưa có Ấn Xẻng).
  - Cập nhật **Búa Rèn** ([`ShopManager.useReforger`](lib/engine/shop_manager.dart)): đổi chuẩn TFT **`Xẻng Vàng ⇄ Chảo Vàng`**, xoay vòng **`Vương Miện ⇄ Áo Choàng ⇄ Khiên Chiến Thuật`** và đổi giữa đủ **16 Ấn**.
  - Thêm rơi **Chảo Vàng / Áo Choàng / Khiên Chiến Thuật** vào **Hộp Vàng & Kim Cương PvE** ([`GameController._spawnPvELootOrbs`](lib/engine/game_controller.dart)), **Vòng Đi Chợ** ([`CarouselEngine`](lib/engine/carousel_engine.dart) + viền vàng nổi bật trong [`CarouselPainter`](lib/rendering/carousel_painter.dart)), **2 Lõi Công Nghệ Chảo Vàng chung** (`gold_frying_pan`, `pris_pan_spatula_duo` trong [`AugmentsData`](lib/data/augments_data.dart)), và **Easter Egg Bộ Ba Chiến Thuật (`+10g`)** trong [`CombatEngine`](lib/engine/combat_engine.dart).
  - Cập nhật **Bảng Ghép Trang Bị** ([`showItemRecipesDialog`](lib/widgets/pixel_widgets.dart)) hiển thị đủ **10 mảnh / 55 công thức** kèm nhãn **`Ấn Chảo` / `Ấn Xẻng`**, cập nhật [`ComponentRecipesPanel`](lib/widgets/game/item_shelf_drawer.dart) và dạy [`BotAI`](lib/engine/bot_ai.dart) ưu tiên ghép Ấn hoàn thiện mốc tộc/hệ.
- **Thiết kế lại Sân Đấu Đảo Nổi 3D thật chuẩn TFT & Hàng Chờ Tướng 3D nâng cao**:
  - Tạo engine chiếu phối cảnh pinhole 3D thực sự [`Arena3DCamera`](lib/rendering/arena_3d_projection.dart) (`project` & `unprojectGround` giao tia giải tích chính xác tuyệt đối với mặt đất `y = 0`) và tích hợp thẳng vào [`HexGrid`](lib/engine/hex_grid.dart) / `HexLayout`: toàn bộ **56 ô lục giác** chiếu đúng 6 đỉnh 3D khớp khít cạnh nhau, `hitTest` chính xác 56/56 ô trên `844×390`, `960×540` và `1280×720`.
  - Dọn sạch toàn bộ shape chồng chéo cũ trong [`BoardPainter`](lib/rendering/board_painter.dart) (bỏ lưới ô tràn màn hình, tường nhọn 2 bên, hình thoi dưới sàn, 4 cột pha lê chắn góc, bệ Lõi vẽ đè góc bàn, tường parapet cắt đáy và khối trụ cạnh hàng chờ); thay bằng **đảo đá bát giác nổi 3D điêu khắc** (`_paintArenaIsland3D`) nhiều tầng với ánh sáng định hướng, viền vàng cổ Hextech, họa tiết tâm sân tinh giản, **bệ xu lợi tức 3D** tách gọn hai bên rìa và ô hover nổi nâng khối thật trong không gian 3D.
  - Nâng **hàng chờ tướng 9 ô (`raised_bench_row`)** cao thoáng cách mép đáy **`26–34dp`** (trên `SafeArea`), chiều cao tăng lên **`50–58dp`**, tích hợp liền mạch trên **9 bục đá obsidian vát cạnh 3D** (`_paintBenchApron3D`) trong [`GameScreen`](lib/screens/game_screen.dart) với hình tướng lớn hơn (`37–42dp`), thanh sáng bậc tiền, sao nổi rõ và icon trang bị gọn đẹp.
- **Tách hoàn toàn hiển thị Lõi Công Nghệ — 0% đè lên bàn cờ, Kệ Đồ hay bất kỳ nút HUD nào**:
  - Bổ sung chế độ `embedded` và `miniHeader` trong [`TftAugmentBar`](lib/widgets/game/augment_bar.dart).
  - Gỡ bỏ hoàn toàn hai thanh Lõi trôi nổi trên bàn cờ trong [`GameScreen`](lib/screens/game_screen.dart): chuyển **`player_augment_bar`** (kèm banner Bùa/Tinh Linh mùa 12 & 18) vào vùng cố định riêng trong **`Column` của [`LeftTftRail`](lib/widgets/game/trait_rail.dart)** (phía trên danh sách Tộc/Hệ và lưới item Kệ Đồ), và chuyển **`enemy_augment_bar`** vào đỉnh cột HP phải `64dp` trong [`RightPlayerRail`](lib/widgets/game/right_player_rail.dart).
  - Đồng bộ lại vùng an toàn `_boardInsets` (`leftSafe: 112dp`, `rightSafe: 70dp`) và `_boardVerticalMetrics` trong [`GameScreen`](lib/screens/game_screen.dart) khớp tuyệt đối với rail trái/phải và hàng chờ 3D.
- **Kiểm thử tự động**: bổ sung [`test/v17_frying_pan_3d_arena_augments_test.dart`](test/v17_frying_pan_3d_arena_augments_test.dart) kiểm chứng Chảo Vàng/55 công thức/Reforger/Easter Egg, sai số chiếu ngược 3D `< 0.01`, `hitTest` 56 ô trên 3 độ phân giải, khoảng hở đáy hàng chờ `≥ 24dp`, và kiểm tra hình học **`overlaps == false`** giữa Lõi/Bàn cờ/Kệ Đồ/Nút Sát Thương; cập nhật `sets_and_items_test.dart` & `v5_items_and_combat_vfx_test.dart`. Đạt **`0` lỗi `flutter analyze`** và **`136/136` tests pass**.

## Điểm mới ở bản v6.1.0 (Sân Đấu 2.5D Toàn Màn Hình Chuẩn TFT Mobile, Nâng Hàng Chờ, 142 Icon Trang Bị Riêng Biệt, Hiển Thị Cộng Dồn Tộc/Hệ 19 Mùa, Thanh Lõi Công Nghệ & AI Thông Minh Hơn)
- **Thiết kế lại sân đấu giả 3D (2.5D) toàn màn hình chuẩn TFT Mobile & nâng cao hàng đựng tướng**:
  - Loại bỏ khung bo tròn/viền hộp và dải đen xung quanh; chuyển [`BoardPainter`](lib/rendering/board_painter.dart) sang **đấu trường toàn màn hình tràn viền** với sảnh kiến trúc 2.5D phối cảnh (lối đi lát gạch tỏa phối cảnh, tường đá sườn nổi có gân cột và viền ánh sáng neon theo mùa), thảm kim cương & huy hiệu trung tâm nhiều lớp (**không** còn vạch kẻ ngang chia sân), **4 bệ trụ đá góc với ngọn đuốc pha lê phát sáng**, và **đồng xu vàng lợi tức 3D lơ lửng** trên các hốc đá khoét góc dọc hai mép sân.
  - Tinh chỉnh phối cảnh [`HexGrid.computeLayout`](lib/engine/hex_grid.dart) (`tiltY: 0.64`, `farScale: 0.72`, `nearScale: 1.14`, hỗ trợ `topSafe`/`bottomSafe`) giúp toàn bộ 56 ô hex vừa vặn, chính xác khi kéo-thả & chạm.
  - Đưa **hàng đựng tướng 9 ô (`raised_bench_row`)** nổi trên máng đá 3D và **nâng cao thêm `14–20dp` khỏi đáy màn hình** (trên nền `SafeArea`) giúp tránh bấm nhầm thanh điều hướng/đáy màn hình trên điện thoại Android.
- **142/142 icon trang bị riêng biệt (0 trùng lặp) cho toàn bộ trang bị đặc biệt & Ấn**:
  - Bổ sung pipeline [`tools/generate_special_item_icons.py`](tools/generate_special_item_icons.py): tải **66 icon gốc Riot Data Dragon 14.24.1 & CommunityDragon** và thiết kế khung riêng theo từng nhóm (**18 Ánh Sáng**, **10 Hắc Ám**, **14 Tạo Tác Ornn**, **8 Hỗ Trợ**, **6 Kim Long**, **6 Hình Xăm Mặc Ảnh**, **6 Hóa Chủ**, **6 Exotech**, **Chảo Vàng**, **Áo Choàng/Khiên Chiến Thuật**).
  - Tự chế tạo **8 Ấn Xẻng Vàng** & **8 Ấn Chảo Vàng** khác nhau hoàn toàn (lồng đúng icon mảnh ghép + ngọc màu riêng).
  - Cập nhật [`PixelItemIcon`](lib/widgets/pixel_widgets.dart) và [`PixelAssetCache`](lib/services/pixel_asset_cache.dart) nạp trực tiếp `assets/items/<id>.png` mượt mà cho toàn bộ **142 trang bị** (đã xác minh **142/142 hash duy nhất, 0 trùng lặp**).
- **Rà soát toàn bộ tộc/hệ đặc biệt cộng dồn/thưởng trên 19 mùa & hiển thị trực tiếp trên UI**:
  - Bổ sung `38` `mechanicKey` còn thiếu trên Sets 5–19 qua [`tools/audit_special_traits_v61.py`](tools/audit_special_traits_v61.py) (`Suy Vong`, `Siêu Thú`, `Tình Nhân`, `8-Bit`, `Thần Rừng`, `Mặc Ảnh`, `Phàm Ăn`, `Thống Trị`, `Vua Phế Liệu`, `Exotech`, `Bá Chủ Mạng`, `Chiến Hạm`, `Thần Rèn`, `Ông Bụt`, `Giám Hộ`, `Ác Long`, `Cổ Thụ`, `Hoa Linh`, `Săn Thưởng`, `Cổ Phong`, `Indie`, `Hãng Đĩa`...).
  - Thêm lưu trữ bền vững `traitStacks`, `traitLastReward`, `traitRoundCounters` trong [`PlayerState`](lib/models/player_state.dart); mở rộng dữ liệu đo giao tranh trong [`CombatResult`](lib/models/combat_state.dart)/[`CombatEngine`](lib/engine/combat_engine.dart) (`kills`, `totalDamage`, `casts`, `totalDeaths`) và thực thi đúng cơ chế **cộng dồn vĩnh viễn / nổ hũ chuỗi thua / phát trang bị theo mốc / thưởng định kỳ** trong [`TraitMechanics`](lib/engine/trait_mechanics.dart) & [`GameController`](lib/engine/game_controller.dart).
  - **Hiển thị trực quan trên 3 vị trí**: huy hiệu mini trực tiếp trên thanh [`TraitRail`](lib/widgets/game/trait_rail.dart) (vd: `4 thua`, `+30HP`, `Lv2`), thẻ **"CỘNG DỒN & PHẦN THƯỞNG ĐẶC BIỆT"** có thanh tiến trình & phần thưởng gần nhất trong [`TraitDetailDialog`](lib/widgets/game/trait_detail_dialog.dart), và pill theo dõi nhanh nhấn được trên [`TopHud`](lib/widgets/game/top_hud.dart).
- **Thanh hiển thị Lõi Công Nghệ chuẩn TFT Mobile ([`TftAugmentBar`](lib/widgets/game/augment_bar.dart))**:
  - Hiển thị 3 ô **huy hiệu lục giác** (Bạc / Vàng / Kim Cương) luôn dễ thấy ở góc trái phía trên hàng chờ (và **Lõi đối thủ** góc phải trên trong lúc giao tranh); đồng bộ màu ngọc trên bệ Hexcore 3D trong [`BoardPainter`](lib/rendering/board_painter.dart).
  - Nhấn vào để mở hộp thoại **Xem chi tiết Lõi** (hiển thị đầy đủ tên, bậc & mô tả của mình và đối thủ); đồng thời thêm dòng **`Lõi đã chọn:`** ngay trong modal chọn Lõi ở 3-2 & 4-2.
- **Tăng độ khó cho TẤT CẢ 5 chế độ (thưởng vàng + AI Bot thông minh hơn)**:
  - Thêm **trợ cấp vàng mỗi vòng từ Stage 2+** (`Dễ +1g`, `Khó +2g`, `Rất Khó +3g`, `Ác Mộng +4g`, `Huyền Thoại +5g`), nâng thưởng vàng đầu Stage (`+2g` → `+8g`) & thưởng PvE (`+1g` → `+3g`) cho toàn bộ 5 chế độ trong [`BotAI`](lib/engine/bot_ai.dart) & [`GameController`](lib/engine/game_controller.dart) (giữ nguyên hệ số chỉ số ẩn `CombatEngine` cân bằng từ v5.5).
  - Nâng cấp trí tuệ Bot AI: **chọn Lõi đồng bộ theo tộc/hệ đang chơi & chất tướng AD/AP** (`pickBotAugment`), **Dễ** giữ lợi tức 10g & lọc 1 tộc chủ lực, **Khó** bật tối ưu đội hình 1-swap & roll/XP thông minh, **Rất Khó** bật scout & counter vị trí như Ác Mộng/Huyền Thoại, ưu tiên chuyển sang carry 4-5 vàng 2★ cuối trận & mua XP chạm mốc cấp ngay sau khi roll.
- **Kiểm thử tự động**: bổ sung [`test/v16_arena_items_traits_augments_ai_test.dart`](test/v16_arena_items_traits_augments_ai_test.dart); vượt qua **`127/127` unit/widget tests** và **`0` lỗi `flutter analyze`**.

## Điểm mới ở bản v6.0.0 (Đồ Hoạ HD/3D 192px Mượt & Cử Động Khớp Xương 3D, Rà Soát Chuẩn 100% Kỹ Năng & Tộc/Hệ 19 Mùa)
- **Nâng cấp toàn bộ hình ảnh tướng trên Card & Sàn đấu sang HD/3D mượt `192px`**:
  - Tạo mới **211/211 ảnh chân dung HD `192×192` WebP** (`assets/portraits/hd_*.webp`, `2.8 MB`) và **211/211 sprite HD/3D `192×192` WebP** (`assets/sprites/m3d_*.webp`, `2.1 MB`) phủ đầy đủ toàn bộ **1.209 tướng trên cả 19 mùa** (`assets/art_manifest.json`), bao gồm cả 18 đơn vị bổ sung (`brock`, `thex`, `elderdragon`, `brambleback`, `sentinel`, `krug`, `gromp`, `murkwolf`, `mamabeak`, `cinderling`, `pebbles`, `riftherald`, `scuttlecrab`, `tibbers`, `locke`, `tryndamere`, `yunara`, `zaahen`).
  - Loại bỏ hoàn toàn bước giảm màu pixel / viền đen thô và chuyển sang render mượt `FilterQuality.medium` trên [`PixelUnitIcon`](lib/widgets/pixel_widgets.dart), [`BoardPainter`](lib/rendering/board_painter.dart), [`CarouselPainter`](lib/rendering/carousel_painter.dart) và [`HomeScreen`](lib/screens/home_screen.dart). Dọn sạch 491 PNG portrait & 344 PNG sprite cũ (giữ lại 10 portrait dự phòng) giúp tổng APK chỉ `78.9 MiB` (`82.7 MB`).
- **Hệ thống cử động khớp xương 3D (`768×768` = `4×4` sprite sheet `192px`/frame)**:
  - Pipeline [`tools/render_3d_hd_animated.py`](tools/render_3d_hd_animated.py) tự tái tạo cây khung xương từ đồ thị trọng số `.skn` (Maximum Spanning Tree), gắn cứng các mảnh rời (`nearest_tree`), và chạy **WebGL2 Linear Blend Skinning** cho **211/211 tướng** (`assets/sheets/m3d_*.webp`, `21 MB`).
  - Mỗi tướng có **16 tư thế cử động khớp thực** chia 4 hàng: **`Idle`** (thở/nhún/đung đưa vũ khí-cánh-đuôi), **`Walk`** (bước chân đánh tay đối xứng), **`Attack`** (tách riêng cận chiến / đánh xa), **`Cast`** (tụ lực → tung chiêu tối thượng).
  - [`BoardPainter`](lib/rendering/board_painter.dart) và [`CarouselPainter`](lib/rendering/carousel_painter.dart) phát frame khớp xương trực tiếp theo trạng thái chiến đấu & đồng bộ luôn **bóng đổ mặt đất**. [`PixelAssetCache`](lib/services/pixel_asset_cache.dart) tự giải phóng sheet của mùa cũ khi đổi mùa để giữ RAM/GPU nhẹ mượt.
- **Rà soát & sửa triệt để toàn bộ 1.209 tướng và 569 tộc/hệ cả 19 mùa theo chuẩn TFT Mobile**:
  - Chạy bộ công cụ [`tools/audit_and_fix_all_19_sets_v6.py`](tools/audit_and_fix_all_19_sets_v6.py) đối chiếu 9 bản chụp chính thức CommunityDragon `vi_vn.json` (`12.22` → `latest`).
  - **Sửa dứt điểm lỗi Diana Mùa 4/7/17 triệu hồi Lính Cát**: chuyển toàn bộ `s4_diana`, `s7_diana`, `s17_diana` về `AbilityType.shieldBuff` (`summonId: null`), bổ sung kỹ năng đặc trưng [`SignatureSkill.dianaOrbs`](lib/data/champion_combat_profiles.dart) và xử lý trong [`CombatEngine`](lib/engine/combat_engine.dart) (tạo Lá Chắn + sát thương cầu ánh trăng diện rộng + VFX, **0** triệu hồi Lính Cát).
  - **Nâng cấp `shieldBuff` & `summonUnit`**: `shieldBuff` có `radius >= 1` gây sát thương diện rộng đúng bán kính; `summonUnit` không còn mặc định nhầm sang `'sand_soldier'` / `'Lính Cát'`.
  - **Sửa `152` kỹ năng sai phân loại `AbilityType`**: giữ đúng **36 tướng triệu hồi thật** (đều có `summonId` rõ ràng: `sand_soldier`, `turret`, `mech_bear`, `ghoul`, `jade_statue`); sửa `s8_ultimate_ezreal` (`lineLaser` → `laserBeam`), `s1_leona`, `s2_ivern` (*Hạt Hư Hỏng*), `s3_gangplank`/`s3_fizz`/`s3_xerath`/`s3_janna`, `s4_yuumi` (`healTeam`), `s6_tahm_kench`, `s11_bard`/`s12_bard`/`s14_yuumi`/`s15_yuumi`/`s16_ryze`/`s17_sona`/`s18_soraka` (gây sát thương thay vì hồi máu)...
  - **Làm sạch 100% văn bản 19 mùa**: dịch đủ **73 tướng bị sót tiếng Anh** (20 Mùa 1 + 53 Mùa 2), khôi phục **486 mô tả đầy đủ từ CDragon**, sửa **319 mô tả cắt cụt `...` / mất số**, gộp **196 cặp số lặp `X/X`**, dọn sạch **24 token `{{...}}`** & **5 ngoặc rỗng `(Tổng cộng: )`**.
  - **Chuẩn hoá tộc/hệ**: sửa **56 mô tả tộc/hệ** bị cắt cụt/lặp chữ, chuẩn tên Việt (`set_03_galaxies/sniper` → *Bắn Tỉa*, `set_10_remix/rapidfire` → *Liên Xạ*, `set_10_remix/edgelord` → *Thánh Ra Dẻ*) và sửa tộc/hệ tướng Mùa 18 (`s18_ivern` → `['greenfather']`, `s18_kennen` → `['inferno', 'executioner']`).
- **Kiểm thử tự động**: bổ sung [`test/v15_hd_3d_joints_and_19_sets_accuracy_test.dart`](test/v15_hd_3d_joints_and_19_sets_accuracy_test.dart), cập nhật `test/v6_tft_ux_and_sprites_test.dart` hỗ trợ đọc kích thước WebP (`VP8`/`VP8L`/`VP8X`); vượt qua **`117/117` unit/widget tests** và **`0` lỗi `flutter analyze`**.

## Điểm mới ở bản v5.5.0 (Hiển Thị Đủ Hiệu Ứng Trang Bị, Cân Bằng 19 Mùa Chuẩn TFT Mobile, Bot AI 3★ & Máu Linh Thú Chuẩn)
- **Hiển thị đầy đủ 100% hiệu ứng trang bị hoàn chỉnh trên mọi giao diện**:
  - Mở rộng mô tả đầy đủ chỉ số & nội tại cho toàn bộ **36 trang bị hoàn chỉnh**, **Vương Miện Chiến Thuật** và **85 trang bị mở rộng** ([`ItemsData`](lib/data/items_data.dart), [`seasonal_items_data.dart`](lib/data/seasonal_items_data.dart)), thay toàn bộ từ viết tắt (`TĐ`, `HM`, `CM`, `KP`, `ST`) bằng tiếng Việt rõ ràng; bổ sung `statPillsFor` và `fullEffectSummaryFor` (gồm cả pill `+1 ô đội hình` cho Vương Miện).
  - Bổ sung hộp thoại chi tiết [`showItemDetailDialog`](lib/widgets/pixel_widgets.dart), chuyển bảng công thức [`showItemRecipesDialog`](lib/widgets/pixel_widgets.dart) sang thẻ nhiều dòng không cắt chữ, gỡ giới hạn `maxLines: 1` trong ngăn kéo Kệ Đồ / [`ComponentRecipesPanel`](lib/widgets/game/item_shelf_drawer.dart), thẻ đồ đang mặc & gợi ý BIS trong [`champion_card.dart`](lib/widgets/game/champion_card.dart), và thêm icon + vùng cuộn mô tả đầy đủ trong [`seasonal_overlays.dart`](lib/widgets/game/seasonal_overlays.dart).
- **Quét & cân bằng lại cả 19 mùa (`569` tộc/hệ, `1.209` tướng) theo chuẩn TFT Mobile**:
  - Đối chiếu dữ liệu chính thức CommunityDragon `vi_vn` qua [`tools/sync_balance_tft_mobile.py`](tools/sync_balance_tft_mobile.py): sửa dứt điểm **Yasuo 1★ Song Đấu / Độc Hành Mùa 4** (loại bỏ cộng dồn tốc đánh tĩnh kép ở JSON, khiên Độc Hành chuẩn `50%` máu = `275`, không còn hất tung AoE từ `dashStrike`), chuẩn hóa Song Đấu/Độc Hành/Thiện Xạ/Thánh Thần/Đại Sư/Bí Ẩn/Khai Sáng/Nhẫn Giả và giới hạn các chỉ số lệch biên (tốc đánh, mana/CC, sát thương).
  - Loại bỏ khối cộng dồn chỉ số phẳng trùng lặp trong [`TraitMechanics`](lib/engine/trait_mechanics.dart) để JSON là nguồn sự thật duy nhất; khôi phục **`269` nhãn mốc `label`** bị lệch key, sửa `3` mốc rỗng, dọn `2` mô tả dư ngoặc (`set_11_inkborn/dryad`, `set_15_coliseum/rogue_captain`) và sửa `5` tướng phép bị gắn nhầm `isMagic: false` (`s1_ahri`, `s3_ahri`, `s12_ahri`, `s13_leblanc`, `s13_zyra`).
  - Chuẩn hóa combat engine ([`combat_engine.dart`](lib/engine/combat_engine.dart), [`combat_state.dart`](lib/models/combat_state.dart)): hệ số sao chuẩn TFT (Máu `1.0/1.80/3.24/5.40`, SMCK `1.0/1.50/2.25/3.40`), tách scale kỹ năng vật lý vs phép thuật, khóa mana `0.85s` sau tung chiêu, giới hạn hút máu `65%` & bỏ hồi máu từ sát thương thừa (overkill), Song Đấu tối đa 8 cộng dồn, Xạ Thủ theo chu kỳ `4s/3s`, Thánh Thần kích hoạt sau 6 đòn, Đại Sư làm chậm `50%` tốc đánh đầu trận.
- **Điều chỉnh sát thương Linh Thú chuẩn TFT Mobile**:
  - Cập nhật [`CombatEngine.calculateTacticianDamage`](lib/engine/combat_engine.dart#L164) theo công thức hiện đại: sát thương nền theo Stage (`0/2/6/7/10/12/17/22`) + `1` mỗi **tướng thật** còn sống (không cộng dồn vật triệu hồi / tượng Ngọc; tối thiểu `1` nếu chỉ còn vật triệu hồi). PvE giữ nguyên `survivors × 2`.
- **Nâng cấp Bot AI lên 3★, phối đồ/đội hình & giảm 10% buff độ khó cao**:
  - Giữ nguyên **tỉ lệ roll chuẩn TFT** công bằng cho người chơi; tăng tỉ lệ rơi **Máy Nhân Bản** công bằng cho cả người chơi lẫn bot ở Đền Rồng Kho Báu & quái PvE Stage 3/4/5+.
  - Nâng cấp [`BotAI`](lib/engine/bot_ai.dart): săn mục tiêu 3★ (bảo vệ khỏi bán nhầm, slow-roll giữ 50g / all-in từ 6 bản, dùng Máy Nhân Bản hoàn thiện 3★), phân loại **4 vai trò phối đồ** (AD tay dài / Đấu sĩ cận chiến / Pháp sư / Chống chịu, ưu tiên `Bùa Xanh` vs `Shojin` theo mana), gắn **Ấn không trùng hệ**, và tối ưu xếp bài **2-swap**.
  - **Giảm đúng `10%` buff chỉ số & tài nguyên Bot AI / PvE** ở độ khó **Ác Mộng** (`+6.3%` PvP, `+9.45%` PvE) và **Huyền Thoại** (`+12.6%` máu / `+11.34%` công PvP, `+18.9%` máu PvE).
- **Kiểm thử tự động**: thêm [`test/v14_items_balance_ai_tft_parity_test.dart`](test/v14_items_balance_ai_tft_parity_test.dart), cập nhật các test liên quan (`v3`, `v6`, `v7`, `v10`, `v12`); vượt qua **`113/113` unit/widget tests** và **`0` lỗi `flutter analyze`**.

## Điểm mới ở bản v5.4.0 (Hoàn Thiện UX Chuẩn TFT Mobile & Sân Đấu Mới)
- **Nút `CHIẾN!` bo tròn, đổi chỗ với `Đổi lại` & tăng kích thước cả 3 nút góc dưới**:
  - Chuyển [`TftCombatActionButton`](lib/widgets/game/tft_corner_controls.dart) (`CHIẾN!`) sang **hình tròn** đồng bộ với `Mua KN` và `Đổi lại`.
  - Hoán đổi vị trí: **`CHIẾN!`** ở góc dưới-phải, **`Đổi lại`** nằm gọn ngay phía trên (bấm `Đổi lại` khi Shop đang thu gọn sẽ tự mở Shop ngay).
  - Phóng to cả 3 nút góc (`Mua KN`, `Đổi lại`, `CHIẾN!`) lên **`66dp` / `76dp`** dễ bấm hơn trên màn hình ngang & tay cầm.
- **Xoá vòng tròn / đế trụ dưới chân Linh Thú và Tướng**:
  - Gỡ bỏ hoàn toàn đế trụ kim loại tròn và vòng viền tròn dưới chân **Linh Thú** lẫn **Tướng** trên cả bàn cờ chính ([`BoardPainter`](lib/rendering/board_painter.dart)) lẫn vòng Đi Chợ ([`CarouselPainter`](lib/rendering/carousel_painter.dart)).
  - Giữ lại bóng đổ mềm tự nhiên sát mặt sân (cùng hạt sao lấp lánh nhẹ cho tướng 3★/4★ và VFX chiêu thức/trang bị).
- **Tự động mở/đóng Shop theo nhịp trận đấu giống TFT Mobile**:
  - Tự động **mở danh sách thẻ tướng** khi vào pha chuẩn bị (`planning`) trước trận đấu và tự động **đóng gọn** ngay khi trận đấu bắt đầu (`combat`). Người chơi vẫn có thể chủ động mở/đóng thủ công bất kỳ lúc nào.
- **Gộp Kệ Đồ chung với thanh Tộc/Hệ bên trái (`LeftTftRail`)**:
  - Hợp nhất thành cụm **2 tab gọn (`TỘC/HỆ` | `KỆ ĐỒ`)** ở bên trái giống TFT Mobile, nổi phía trên Shop khi mở để thao tác lắp/ghép đồ nhanh, kéo-thả và xem công thức inline; giữ badge số lượng đồ & vật phẩm tiêu thụ.
  - Làm gọn thanh bên phải ([`RightPlayerRail`](lib/widgets/game/right_player_rail.dart)) chỉ còn nút **SÁT THƯƠNG** và cột Avatar HP.
- **Sửa lỗi Máu Linh Thú bị cắt chữ số (`10` thay vì `100`)**:
  - Mở rộng cột Avatar HP bên phải từ `50dp` → **`64dp`**, bọc chỉ số HP bằng `FittedBox` không xuống dòng và thêm thanh máu mảnh ngay dưới từng người chơi để luôn hiển thị trọn vẹn `100` / `125` HP.
- **Thiết kế lại bàn cờ giống TFT Mobile & bỏ đường gạch ngang giữa sân**:
  - Xoá hoàn toàn đường rãnh chia ngang `_paintBattleDivider` và viền đậm giữa hàng 3–4.
  - Chuyển khối bàn cờ chữ nhật/gạch nổi cứng nhắc sang **sân đấu bát giác bo góc hữu cơ** với hoa văn vòng tròn cổ ngữ chìm ở tâm, trụ pha lê góc thấp gọn và **56 ô lục giác phẳng mờ** tự hòa thành đấu trường mở liền mạch trong giao tranh.
- **Kiểm thử tự động**: mở rộng `test/v13_tft_mobile_ui_test.dart`, cập nhật `v7`/`v8` test; vượt qua **`104/104` unit/widget tests** và **`0` lỗi `flutter analyze`**.

## Điểm mới ở bản v5.3.0 (Giao Diện Chuẩn TFT Mobile & Tối Ưu Render 60 FPS)
- **Giao diện trong trận thiết kế lại giống hệt TFT Mobile gốc**:
  - **Bảng Shop nổi phía trên có thể thu gọn (`TftShopOverlay`)**: 5 thẻ tướng (`ChampionShopCard`) dùng bảng màu viền & bệ tên kim loại chuẩn TFT (Xám/Lục/Lam/Tím/Vàng), viền sáng vàng rực & sao vàng góc trên-trái khi đủ ghép (`★★`/`★★★`), danh sách tộc/hệ rõ nét, nút khóa shop (`btn_shop_lock`) và **viên tỉ lệ roll bán trong suốt** với 5 biểu tượng hình học màu theo bậc tiền ngay bên dưới.
  - **Thanh HUD trên siêu gọn (`TopHud`)**: tông màu Obsidian + Vàng cổ (`#C8AA6E`), tích hợp cụm **Zoom (`-`/`1×`/`+`)**, nhãn vòng đấu + dấu chấm lịch sử + **thanh tiến độ/thời gian màu xanh dương TFT**, nút **Vàng + Thu gọn/Mở Shop (`btn_toggle_shop`)**, số ô đội hình, tốc độ `1×`/`2×` và nút cài đặt tròn.
  - **Cột Tộc/Hệ lục giác kim loại (`TraitRail` & `TraitIcon`)**: gọn `104dp` nổi bên trái, huy hiệu lục giác phủ bóng kim loại theo bậc (`Kim Cương`/`Vàng`/`Bạc`/`Đồng`), hiển thị tên tộc/hệ và **tỉ lệ mốc `số_hiện_tại/mốc_tiếp`** rõ ràng ngay trên sân đấu.
  - **Cụm nút tròn 2 góc dưới (`tft_corner_controls.dart`)**:
    - Góc trái dưới: nút tròn **`Mua KN`** (`btn_buy_xp`) tích hợp vòng tiến độ **XP xanh dương** chạy quanh viền vàng và nhãn **`Lv.X`** phía trên.
    - Góc phải dưới: nút tròn **`Đổi lại`** (`btn_reroll_shop`) màu vàng đồng chuẩn TFT gốc, và nút **`CHIẾN!`** (`btn_start_combat`) nằm gọn phía trên có khoảng cách rõ ràng chống bấm nhầm.
  - **2 vùng bán tướng cong 2 góc dưới (`TftCurvedSellZone`)**: khi kéo tướng (từ bàn cờ hoặc hàng chờ), 2 góc phần tư cong **`🗑 +X vàng`** tự động hiện ra ở cả góc trái và góc phải để bán nhanh bằng một thao tác vuốt.
  - **Hàng chờ 9 ô gỗ/đồng ở chính giữa & Cột HP tinh gọn (`RightPlayerRail`)**: căn giữa bàn cờ chừa thoáng 2 góc cho nút tròn; cột HP `50dp` và 2 nút **Kệ Đồ / SÁT THƯƠNG** đồng bộ phong cách Obsidian/Vàng cổ (khi mở ngăn kéo sẽ đè lên Shop để thao tác mượt mà).
- **Tối ưu hiệu năng 60 FPS & bố cục không tràn khung**:
  - Chuyển hoạt ảnh `BoardPainter` và `CarouselPainter` sang **`ValueNotifier<double>`** truyền qua `super(repaint: animNotifier)` kết hợp **`RepaintBoundary`** riêng cho từng lớp HUD/bàn cờ/hàng chờ → loại bỏ hoàn toàn việc `setState` rebuild cả cây widget 60 lần/giây trong pha chuẩn bị (chỉ cập nhật bộ đếm giây tối đa 1 lần/giây).
  - Bỏ `BackdropFilter` nặng GPU; hỗ trợ bố cục đáp ứng mượt mà trên `844×390`, `960×540` và `1280×720`.
- **Kiểm thử tự động**: bổ sung `test/v13_tft_mobile_ui_test.dart`; vượt qua **`102/102` unit/widget tests** và **`0` lỗi `flutter analyze`**.

## Điểm mới ở bản v5.2.0 (Sửa Lỗi Nút Bấm, Sân 2.5D Full Bàn Cờ & Rà Soát Toàn Diện 19 Mùa)
- **Sửa lỗi dấu gạch ngang trắng trên đầu nút bấm**:
  - Loại bỏ hoàn toàn dải sáng mảnh `Positioned` (1.2–1.8px) chồng phía trên trong `Bevel25DSurface`, `PixelButton`, nút Shop (`_Tactile25DShopButton`), nút nổi `RightPlayerRail` và thẻ menu `HomeScreen`.
  - Ghim cố định hàng nút thao tác (**Tháo hết đồ**, **Nhân Bản**, **Búa Rèn**, **Gỡ Đồ**, **Bán**, **Đóng**) ở chân hộp thoại chi tiết tướng để luôn bấm được trên màn hình ngang `540px`.
- **Chỉ dùng 1 sân đấu 2.5D toàn bàn cờ & không mất hình tướng ở góc**:
  - Bỏ lớp nền ảnh 2D PNG cũ trong cả `BoardPainter` và `CarouselPainter`, thay bằng nền bầu trời → vực sâu 2.5D theo mùa đồng nhất (giữ nguyên `assets/arenas/carousel_arena.png` cho tương thích).
  - Bổ sung khoảng an toàn `leftSafe` / `rightSafe` cho `HexGrid.computeLayout` và `BoardPainter`, cân chỉnh đệm trên/dưới (`topPad = max(36, H × 0.16)`, `bottomPad = max(34, H × 0.145)`), thu gọn độ dày bệ đá, đẩy 4 trụ góc ra ngoài và dời nút Zoom lên góc trên-trái → **cả 4 tướng 3★ ở 4 góc `(0,0)`, `(0,6)`, `(7,0)`, `(7,6)` hiển thị trọn vẹn**, `hitTest` chính xác 56/56 ô trên mọi kích thước màn hình ngang.
- **Rà soát cực chi tiết cả 19 mùa (Tộc/Hệ, Tướng, Kỹ năng, Trang bị & Lõi công nghệ)**:
  - **19 mùa (`1.209` tướng, `569` tộc/hệ)**: đối chiếu với dữ liệu chính thức CommunityDragon & MetaTFT qua `tools/audit_and_sync_all_19_sets.py` — sửa tầm đánh (vd. `s16_teemo` `1 → 6`), mana (vd. `s16_seraphine` `0/20`), SMCK (vd. `s16_brock` `270 → 200`), khôi phục kỹ năng gốc (`s1_fiora` *Phản Đòn*, giữ nguyên tên gốc `s15_yone` *Tuyệt Kỹ Song Kiếm: Tâm Ảnh*), làm sạch toàn bộ mô tả lỗi ký tự (`@`, `<br>`, `%i:`, `{`, `}`, `\u00a0`, `(Tổng: )`) và 0 kỹ năng placeholder.
  - **Cơ chế tộc/hệ (195/195 `mechanicKey`, 0 thiếu)**: bổ sung đủ 47 `mechanicKey` chưa xử lý trong `TraitMechanics`, luật kích hoạt đúng `1` hoặc `4` cho **Sư Phụ (`mentor`) Mùa 15**, sửa lỗi thiếu `mechanicKey: "illbeats"` ở Mùa 10 (triệu hồi 2 Xúc Tu), sửa `exile` Mùa 1/4 chỉ cộng khiên (và +60% hút máu mốc 2 Mùa 4) khi **đứng một mình**, và `emperor` Mùa 4 triệu hồi 2 Lính Cát.
  - **Trang bị & Tạo Tác**: chuẩn hóa chỉ số 8 mảnh cơ bản & 8 Ấn Xẻng Vàng; thêm `StatBonus.startMana` cho Nước Mắt & toàn bộ đồ ghép từ Nước Mắt (*Bùa Xanh, Shojin, Dao Điện, Quyền Trượng, Lời Thề, Mũ Thích Nghi, Dây Chuyền, Bàn Tay Công Lý*); cập nhật hiệu ứng % máu cho *Giáp Máu Warmog / Ánh Sáng*, *Giáp Gai*, *Vuốt Rồng*; triển khai đủ nội tại *Tự thiêu Đồ Bóng Tối*, *Áo Choàng Quân Sư* (+1g/10s), *Khiên Quân Sư* (khiên đầu trận), *Kính Nhắm Ma Pháp*, *Chùy Bạch Ngân*, *Gương Lừa Gạt*, *Đồng Hồ Cát Zhonya*, *Giáp Đại Hãn*, *Bùa Thăng Hoa*, *Máy Thu Gom*, *Vọng Âm Luden*.
  - **Lõi Công Nghệ & Lõi Anh Hùng**: rà soát và chỉnh khớp 100% phần thưởng trong `GameController._applyAugment` với mô tả (`s7_astral_gift`, `s9_leg_tahm`, `s9_leg_tf`, `s9_leg_leesin`, `s11_ink_arsenal`, `s13_shimmer_empire`, `s16_quick_unlock` đổi sang nhận 1 lần `+10g & +4 lượt Đổi`, `s19_quest_kda/heartsteel` trả đúng Ấn hệ tương ứng...), sửa Lõi Anh Hùng đơn thể (`s8_hero_carry_blade`, `s8_hero_carry_spell`, `s8_hero_tank_titan`) chỉ buff đúng 1 tướng mạnh nhất/chống chịu nhất thay vì cả đội.
  - Sửa lỗi `hitStopTimer` giữ đứng `deathProgress` khi trận đấu kết thúc ở đòn chí mạng.
- **Kiểm tra debuff tỉ lệ roll tướng ở độ khó cao**:
  - **Không có debuff tỉ lệ roll tướng cho người chơi** ở bất kỳ độ khó nào (`ShopManager.shopOddsByLevel` và `rollShop` dùng chung duy nhất 1 bảng tỉ lệ không phụ thuộc `BotDifficulty`; đã thêm test tự động xác nhận).
- **Kiểm thử tự động**: bổ sung `test/v12_ui_board_and_full_audit_test.dart`; vượt qua **`98/98` unit/widget tests** và **`0` lỗi `flutter analyze`**.

## Điểm mới ở bản v5.1.0 (Full 2.5D Sân Đấu, Tướng/Quái, Linh Thú & UI • Sắp Xếp Tướng Tăng Dần Ở Màn Hình Chính)
- **Sân đấu Full 2.5D (`HexGrid` & `BoardPainter`)**:
  - **Phối cảnh sâu hơn & `hitTest` chính xác 56 ô**: nâng độ nghiêng phối cảnh (`tiltY = 0.68`, `farScale = 0.76`, `nearScale = 1.12`) kèm sương mù chân trời và ánh phản chiếu nền ấm dưới bệ sàn.
  - **Bệ sàn đấu nổi nhiều tầng 3D**: thêm tầng đá bậc thang phía dưới, 2 vách đá nghiêng trái/phải, vách trước dày `22px` đùn khối 3D với gờ vát cạnh, rãnh bóng, 7 trụ khắc nổi và ngọc rune phát sáng theo mùa.
  - **4 trụ cột góc 3D & chậu lửa động**: 2 trụ hậu cảnh phía sau lưới và 2 trụ tiền cảnh phía trước với đế vát cạnh, thân đá 2 sắc độ, khe rune phát sáng, chậu lửa nhiều lớp chuyển động và vùng sáng ấm trên sàn.
  - **Từng ô lục giác đùn khối 3 mặt vát cạnh**: độ dày tường ô phân tầng theo trạng thái (`hover` `10.5`, `spotlight` `9.2`, `player` `7.8`, `enemy` `6.4`), nhô lên khi hover/tiêu điểm, mặt trong khắc nổi kèm cạnh sáng trên-trái và viền tối dưới-phải.
  - **Rãnh chia giữa sân & vật phẩm sân đấu 3D**: rãnh ngăn đội lõm 3D có lõi năng lượng và nắp kim loại 2 đầu; chén lợi tức 3D và cầu rơi đồ nổi 2.5D kèm bóng elip, cột sáng và hạt lấp lánh xoay quanh.
- **Tướng, Quái PvE & Linh Thú 2.5D**:
  - **Tướng & Quái PvE**: bệ trụ kim loại 3D phân tầng theo bậc sao (`1★`/`2★`/`3★`/`4★`/Siêu Sao/Boss PvE), bóng đổ hình chiếu nghiêng trực tiếp từ sprite (`Matrix4.skewX`), lớp viền chiều sâu `2.5D` và ánh sáng viền trên-trái.
  - **Thanh chỉ số, huy chương & ô đồ 3D**: thanh máu/khiên/mana đặt trong khung 3D bóng mượt (giữ nguyên vạch chia `250/1000 HP` & bóng mờ `displayHp`), huy chương sao kim loại 3D và ô trang bị có khung viền nổi 3D.
  - **Linh Thú 2.5D**: vòng gợn sóng khi chạm & vòng đích đi bộ dạng elip phối cảnh, bệ hoàng gia 3D, bóng đổ hình chiếu, lớp chiều sâu và thanh máu/bảng tên 3D.
- **Vòng Đi Chợ 2.5D (`CarouselPainter`)**:
  - Bục xoay 2 tầng đá & đồng có răng xoay vát cạnh, viền phản sáng và bóng đổ sâu; lồng năng lượng hình trụ 2.5D cho tướng/Linh Thú bị khóa; bệ trụ 3D, bóng đổ hình chiếu cho mọi tướng/Linh Thú và nhãn **`★ BẠN Ở ĐÂY`** nổi 3D.
- **Toàn bộ nút bấm, thẻ tướng & giao diện 2.5D**:
  - Thống nhất ngôn ngữ thiết kế `PixelTheme.raised25D` / `recessed25D` và `Bevel25DSurface` trên toàn bộ game.
  - **Hiệu ứng nhấn lún vật lý**: áp dụng cho `PixelButton`, nút Shop (`Mua XP`, `Đổi Shop`, `CHIẾN!`), thẻ menu trang chủ và các nút điều khiển nổi.
  - **Đồng bộ toàn màn hình**: thẻ tướng Shop 2.5D (gờ viền đùn khối theo bậc hiếm, bóng kính phía trên, bệ tên nổi), thanh HUD trên, cột Tộc/Hệ lục giác 3D (`TraitIcon`/`TraitRail`), nút & ngăn kéo **Kệ Đồ / Sát Thương** (`RightPlayerRail`), khay Hàng Chờ, hộp thoại (`showChampionDetailDialog`, `showTraitDetailDialog`, `showItemRecipesDialog`, `showControlsDialog`) và toàn bộ overlay cơ chế mùa.
- **Sắp xếp tướng theo sao/bậc tăng dần ở màn hình chính**:
  - Tự động sắp xếp tướng từ thấp tới cao (`cost` tăng dần, cùng bậc xếp theo tên A→Z) tại cả **Màn Hình Chính** (`HomeScreen.sortedPreviewChampions`) và **Màn Chọn Mùa** (`SeasonSelectScreen.sortedChampionsAscending`) trên toàn bộ **19 mùa (`1.209` tướng)**.
  - Bổ sung vùng cuộn gọn cho danh sách tộc/hệ ở màn chọn mùa (khắc phục tràn khung với mùa có 47–48 tộc/hệ như Set 19) và nhấn vào thẻ tướng để mở ngay bảng chi tiết 2.5D.
- **Kiểm thử tự động**: bổ sung `test/v11_full_25d_and_sort_test.dart`; vượt qua **`87/87` unit/widget tests** và **`0` lỗi `flutter analyze`**.

## Điểm mới ở bản v5.0.0 (Đồ Hoạ & Hiệu Ứng 2.5D • Giảm 30% Buff Độ Khó Cao • Rà Soát 19 Mùa Tộc/Hệ & Tướng)
- **Giảm 30% buff cho độ khó Ác Mộng & Huyền Thoại (`buff_mới = buff_cũ × 0.70`)**:
  - **Chỉ số PvP & PvE**: giảm tương ứng máu/công/AP/tốc đánh/kháng của bot và quái PvE (*Ác Mộng*: `+7%` chỉ số PvP, `+10.5%` PvE; *Huyền Thoại*: `+14%` máu / `+12.6%` công PvP, `+21%` máu / `+19.6%` công PvE).
  - **Kinh tế & tài nguyên AI**: điều chỉnh giảm lượng vàng/XP/mảnh đồ/lượt roll miễn phí theo Stage, tỷ lệ Lucky Shop (`8.4%` Ác Mộng / `12.6%` Huyền Thoại), phần thưởng Đền Rồng Kho Báu và Máy Nhân Bản rơi từ PvE cho bot; cập nhật mô tả độ khó cho khớp số liệu mới.
- **Nâng cấp lớn về đồ hoạ & hiệu ứng theo phong cách 2.5D**:
  - **Lưới lục giác & sàn đấu 2.5D**: chiếu phối cảnh nghiêng (`HexLayout` mới với `tiltY = 0.74`, `farScale = 0.80`, `nearScale = 1.08`), `hitTest` elip chính xác cho toàn bộ 56 ô; dựng khối sàn đấu nổi 3D với vách đá phía trước, ô hex đùn khối vát cạnh, đường phân chia giữa sân phát sáng, tia sáng god-rays và hạt môi trường 2 lớp parallax.
  - **Tướng & thanh máu 2.5D**: bóng đổ định hướng 2 lớp kết hợp AO tiếp đất, bệ nâng 3D dưới chân tướng, tỉ lệ thu phóng theo chiều sâu `perspectiveScaleAt`, và thanh máu bóng mờ trắng/vàng trễ (`displayHp`) mượt khi nhận sát thương.
  - **Pipeline VFX 2 lớp & vật lý 3D**: tách lớp hiệu ứng mặt đất / trên không (vệt sáng sàn dưới `laserBeam`, cột ánh sáng thể tích trên ô tiêu điểm/hover), đạn bay quỹ đạo parabol có bóng dưới sàn và hạt vật lý nảy 3D khi chạm đất.
  - **Vòng Đi Chợ 2.5D**: bục xoay tròn đùn khối nhiều tầng có bóng đổ, vòng sáng, vạch nan hoa xoay, sắp xếp thứ tự vẽ theo chiều sâu Y, bệ tướng 3D và đèn rọi thể tích cho ô đang theo dõi.
- **Rà soát & sửa lỗi toàn bộ tộc/hệ và tướng trên cả 19 mùa (`1.209` tướng khớp `assets/art_manifest.json`)**:
  - **Sửa dữ liệu gốc 10 mùa**: chỉnh mana/chỉ số sai (*S16 Seraphine, S17 Gnar, S18 Caitlyn/Master Yi, S19 Locke*); bổ sung **`Ezreal Tối Thượng` (5g)** để kích hoạt mốc `parallel` (2) Mùa 8; sửa mốc/hệ và `mechanicKey` cho *S9 (deadeye, vanquisher, slayer), S11 (dragonlord, mythic, reaper), S12 (scholar), S13 (emissary, family), S15 (mentor), S16 (demacia, shurima, yordle), S17 (mecha, nova, timebreaker), S18 (s18_lunar, blossom)*.
  - **Sửa logic đếm & kích hoạt tộc/hệ**: hỗ trợ tộc `collab` động xuyên suốt UI & combat, đếm tổng sao `kda` Mùa 19 (lên tới 21+ sao), luật kích hoạt đúng 1 hoặc 4 tướng cho `emissary` Mùa 13.
  - **Sửa lỗi engine & bổ sung cơ chế thiếu**: sửa lệch ID (`ranger`, `skirmisher`, `duelist`, `sharpshooter`) qua `unitHasMechanic`; sửa lỗi `spirit`, đảo ngược `steel_invuln`, `pentakill`, `challenger`/`edgelord` và cân bằng `mage` double-cast; triển khai đầy đủ loạt tộc/hệ còn thiếu (*gunslinger, cannoneer, warrior, poison, whispers, star_guardian, protector, coven, starcaller + hồi máu Linh Thú PvP, demolitionist, dazzler, inferno, slayer, scalescorn, juggernaut, electric, thorn_reflect, predator, boss, divine, revenant, soulbound, light, dark_star, hellion*).
  - **Kiểm thử tự động**: bổ sung `test/v10_update_audit_test.dart`; vượt qua **`79/79` unit/widget tests** và **`0` lỗi `flutter analyze`**.

## Điểm mới ở bản v4.5.0 (Đồng Bộ Chính Xác Hệ Tộc, Hiệu Ứng & Tướng Cả 19 Mùa Theo Dữ Liệu Gốc TFT)
- **Đồng bộ 100% dữ liệu gốc Riot TFT trên cả 19 mùa (`569` tộc/hệ, `1.208` tướng)** bằng script `tools/sync_authentic_tft_sets.py` từ dữ liệu chính thức (MetaTFT / CommunityDragon / tftset.com):
  - **Loại bỏ hoàn toàn cách gán tộc/hệ bằng modulo giả** trước đây ở 14 mùa (Mùa 2, 3, 5, 8, 9, 11, 12, 13, 14, 15, 16, 17, 18, 19); toàn bộ tướng nay mang **đúng tộc/hệ gốc**, **đúng mốc kích hoạt (breakpoints)**, **đúng cờ `teamWide`** và **mô tả tiếng Việt sạch** (0 ký tự template `@`, `<br>`, `%i:`, 0 mô tả chung chung).
  - **Sửa lỗi ở 5 mùa thủ công**:
    - **Mùa 1**: đồng bộ lại mô tả, mốc & chỉ số cho *Quý Tộc* (mốc 3 cộng đúng `+50 Giáp/KP` & hồi `30 HP/đòn`, mốc 6 hồi `35 HP/đòn`), *Hộ Vệ*, *Yordle*, *Đế Chế*, *Hiệp Sĩ*, *Nhẫn Giả*, *Rồng*, *Hoang Dã 4* (cộng dồn cả đội). Giữ nguyên đủ 8 Ấn Xẻng Vàng chuẩn gốc (`emblem_glove` = *Ấn Yordle*).
    - **Mùa 2 (Nguyên Tố Trỗi Dậy)**: cập nhật đầy đủ 56 tướng & 27 tộc/hệ chuẩn Patch 10.5 (*Nguyệt Tộc, Linh Hồn, Rừng, Đất, Thế Thần Lux 7g ×2 nguyên tố*, Amumu, Lucian, Senna, Karma, Leona...).
    - **Mùa 5 (Ngày Phán Quyết)**: đồng bộ bản 5.0 chuẩn (58 tướng, 27 tộc/hệ gồm *Tiên Hắc Ám, Mộc Linh, Đồ Long, Thần Vương, Vĩnh Hằng, Tàn Nhẫn*).
    - **Mùa 6 (Công Nghệ)**: chuẩn hóa mốc 2/4/6/8 & đánh dấu đúng 3 tướng *Khổng Lồ* chiếm 2 ô (*Cho'Gath, Sion, Galio*).
    - **Mùa 7 (Vùng Đất Rồng)**: sửa **`Ornn` bổ sung hệ `Huyền Thoại` (`legend`)** giúp kích hoạt được mốc 3 (*Ornn + Anivia + Volibear*).
    - **Mùa 10 (Siêu Sao)**: xóa hệ rỗng `Đa Sắc` (`exhibitionist`), sửa **`Kayn` bổ sung tộc `Heartsteel`**, chuẩn hóa ID `K/DA` (`kda` + `mechanicKey: 'kda'`) và giữ nguyên đủ 8 Ấn Xẻng Vàng chuẩn gốc.
    - **Mùa 13 (Bước Vào Arcane)**: bổ sung 3 tướng **6 Vàng** chính thức (*Mel, Viktor, Warwick*) với tộc/hệ riêng.
    - **Mùa 16–19**: cập nhật đầy đủ **Mùa 16** (`100` tướng, `48` tộc/hệ, `20` tướng mở khóa, *Baron Nashor* 2 ô), **Mùa 17** (`63` tướng, `36` tộc/hệ, *Chiêm Tinh* chuẩn), **Mùa 18** (`65` tướng, `35` tộc/hệ *Enchanted Wilds* thật gồm 10 *Quái Rừng*), **Mùa 19 Prismatic Tour** (`94` tướng, `47` tộc/hệ, `28` mở khóa, 4 tướng **7 Vàng**, *Baron Nashor* 2 ô, *Boy Band, Beach Pop 2/4/6, Collab 3/5, Composer, Emo, R&B*).
  - **Loại bỏ unit không phải tướng shop** (trứng vàng, `Archive Of Augments`, `Hackerim`, các bản thể `Ryze` vùng đất trùng lặp, form biến hình trùng của Elise/Gnar/Nidalee/Shyvana).
- **Bổ sung 18 chân dung pixel & sprite mới** từ CommunityDragon / Data Dragon `16.24.1` (`assets/art_manifest.json` khớp 1:1 **`1.208/1.208`** tướng).
- **Cập nhật engine & icon**: bổ sung cơ chế tộc/hệ trong `TraitMechanics` (*Đất +1500 khiên*, *Rừng phân thân*, *Quái Rừng*, *Boy Band 2 phân thân*, *Emo*, *Composer*, *One Monster Band*, *Beach Pop*, *R&B*, *Collab*), nhảy hàng sau cho hệ *Vô Pháp (`rogue`)* trong `CombatEngine`, và mở rộng icon `TraitIcon` cho toàn bộ 19 mùa.

## Điểm mới ở bản v4.4.1 (Sửa Kệ Đồ Không Che Bàn Cờ)
- **Không còn mở rộng bảng ghép đồ che mất sân khi chạm mảnh đồ**: khi chạm, hover hoặc kéo một mảnh đồ trong **KỆ ĐỒ**, độ rộng kệ giữ nguyên `176px` để bàn cờ luôn thoáng, dễ chạm hoặc kéo-thả gán đồ cho tướng ngay lập tức.
- **Thẻ xem nhanh & nút Công thức ngay trong Kệ Đồ**: khi chọn mảnh đồ, phía dưới kệ hiện tên/chỉ số ngắn gọn kèm nút **Xem ghép (N)** / **Xem công thức** (và vẫn hỗ trợ **nhấn giữ** vào mảnh đồ).
- **Bảng Công Thức Ghép mở gọn ngay bên trong Kệ Đồ**: hiển thị đầy đủ các món có thể ghép, ưu tiên món ghép được ngay kèm nút **GHÉP** 1 chạm và nút quay lại `←` mà không tràn ra bàn cờ.

## Điểm mới ở bản v4.4.0 (4★, Rà Soát 19 Mùa Tộc/Hệ, Stack/VFX Đồ & Đại Tu UX)
- **Đổi chỗ thanh Shop chuẩn thao tác tay**: chuyển **Mua XP & Đổi Shop** sang bên **trái** (`Lv/XP + Mua XP + Đổi Shop`), đặt nút **CHIẾN!** + Vàng/Lợi tức/Khóa shop sang bên **phải**.
- **Bảng Thông Tin Tướng nâng cấp & Cơ chế lên 4★ thật**:
  - Hiển thị đầy đủ chỉ số, loại sát thương, CC/hiệu ứng và bảng sát thương kỹ năng chi tiết **1★ / 2★ / 3★**; hỗ trợ cơ chế ghép **3 tướng 3★ giống nhau → 4★** (bán trả đúng **27 bản sao**, hiệu ứng ánh kim cương xanh `★★★★`) và **chỉ hiện cột 4★ khi tướng thực sự đạt 4★**.
  - Cho phép chạm vào bất kỳ tướng còn sống nào của **cả đội mình lẫn đội đối phương (và quái PvE)** ngay trong combat để xem máu/khiên/mana/stack trang bị theo thời gian thực.
  - Gợi ý **3 trang bị chuẩn BIS** kèm công thức mảnh và đánh dấu mảnh đang có trong Kệ Đồ.
- **Hiển thị Stack Trang Bị & Hiệu Ứng Đồ Trực Tiếp Trên Tướng**:
  - Badge số stack nhỏ trực tiếp trên icon đồ dưới chân tướng và trong bảng chi tiết (*Quyền Năng Khổng Lồ* 0–25 kèm viền vàng + nổ `'MAX KHỔNG LỒ!'`, *Cuồng Đao Guinsoo*, *Quyền Trượng Thiên Thần*, *Thú Tượng Thạch Giáp*, *Thủy Ngân*, *Dao Điện Statikk*).
  - Hiệu ứng/aura trên thân tướng: vòng lửa & tia lửa *Áo Choàng Lửa*, hào quang 2 ô *Nỏ Sét* / *Giáp Vai Nguyệt Thần*, gai & sóng đỏ *Giáp Gai*, bong bóng miễn khống *Thủy Ngân*, vệt tốc đánh *Cuồng Đao*, khói tàng hình *Áo Choàng Bóng Tối*, vòng bùng nổ khi kích hoạt *Huyết Kiếm / Sterak / Lời Thề / Vương Miện*.
- **Thanh máu trên đầu tướng & Vạch chia dày chuẩn TFT**:
  - Dời thanh máu/khiên/mana **lên hoàn toàn phía trên đầu sprite**, không còn che mất tướng; vòng choáng nằm cao hơn dãy sao.
  - Hiển thị máu + khiên cạnh nhau theo `effectiveMax`, với **vạch chia dày chuẩn TFT** (mỗi `250 HP` vạch mảnh, mỗi `1000 HP` vạch đậm; tự động giãn `500/2000` khi máu > `12000`).
- **Xem trước công thức khi chạm/hover mảnh đồ trong Kệ Đồ**:
  - Hover hoặc chạm vào bất kỳ mảnh đồ nào để mở bảng **Công Thức Ghép** ngay bên cạnh, ưu tiên đưa món có thể ghép ngay lên đầu kèm viền vàng và nút **GHÉP** 1 chạm.
- **Vòng Đi Chợ chậm chuẩn TFT & Nổi bật Linh Thú người chơi**:
  - Làm chậm tốc độ xoay vòng (`0.28 rad/s`), kéo dài thời gian (`38s`), thêm độ trễ phản ứng của bot và hỗ trợ **khóa theo dõi ô tướng** khi chạm.
  - Đèn rọi vàng, vòng xung đôi dưới chân và nhãn **`★ BẠN Ở ĐÂY`** nhún nhảy để nhận ra ngay Linh Thú của mình.
- **Điều khiển Linh Thú nhặt đồ mượt, nhận mọi lần chạm**:
  - Bỏ `onDoubleTap` gây trễ ~300ms và nuốt tap liên tiếp; ưu tiên bắt chạm `LootOrb`, hỗ trợ **kéo 1 ngón lái mượt**, vòng gợn sóng xanh (`tapRipples`) tại điểm chạm và di chuyển có gia tốc/phanh mượt.
- **Tỷ lệ ra tướng & Bể tướng chuẩn TFT, AI công bằng hơn**:
  - Cập nhật bể tướng `{1: 30, 2: 25, 3: 18, 4: 12, 5: 10}`, tỷ lệ Lv.8 `[18, 25, 32, 22, 3]` và lấy mẫu có trọng số theo số bản còn lại trong bể.
  - Loại bỏ cơ chế `contestedIds` (bot cố tình ôm tướng chặn người chơi) và cân bằng lại lượt roll để người chơi dễ lên 3★ hơn ở độ khó cao.
- **Rà soát & chuẩn hóa Tộc/Hệ trên cả 19 mùa (443 tộc/hệ, 0 mô tả chung chung)**:
  - Tách riêng hiệu ứng theo đúng mùa cho các tộc/hệ trùng tên: *Bóng Ma S1* (nguyền 20% máu) vs *Cảnh Binh S6* (giam giữ), *Nguyên Tố S1* (triệu hồi Golem Đá Daisy) vs *Nhà Phát Minh S6*, *Yordle S1* (né tránh, bị *Hoang Dã 4* khắc chế) vs *Yordle S6* (lượt roll miễn phí) vs *Yordle S9* (4★), *Hư Không S1* (ST chuẩn) vs *Hư Không S9* (triệu hồi).
  - Bổ sung `TraitMechanics` đầy đủ cho *Hải Tặc, Người Máy (đầy mana), Độc Hành (chỉ khi đứng riêng), Hộ Vệ (cộng giáp lân cận), Cao Quý, Đế Chế, Kiếm Khách (liên kích), Hóa Hình (biến hình + máu), Rồng S1 (giảm 75% ST phép), Hiệp Sĩ, Pha Lê, Xạ Thủ, Pháo Đài (hết sau 10s), Thần Bão, Freljord, Shurima, Long Vương, Disco/Bảo Hộ, Chiến Binh, Bình Minh/Hắc Ám/Bò Ngưu/Thép*.
- **Nâng cấp hiệu ứng chiến đấu & hoạt ảnh**:
  - Bổ sung **micro hit-stop** khi chí mạng lớn/hạ gục tướng chủ lực, cột sáng trời `skyPillar` cho tướng 4–5g & 3★–4★, mảnh vỡ nguyên tố khi tướng bị hạ gục và tăng giới hạn hạt vật lý lên `360`.

## Điểm mới ở bản v4.3.0 (Nút Bấm Lớn, Sát Thương 2 Đội, AI Siêu Gắt & VFX Mới)
- **Nút Kệ Đồ & Sát Thương lớn hơn, dễ bấm + Bảng Sát Thương 2 đội**:
  - Mở rộng 2 nút nổi **Kệ Đồ** & **Sát Thương** lên `68×48`, tách khoảng cách rõ ràng cạnh thanh máu bên phải.
  - **Bảng Sát Thương (`224px`)** nay hiển thị **cả 2 đội (Đội mình + Đối phương)** kèm thanh tỉ số tổng sát thương, tab lọc (**Cả 2** / **Đội mình** / **Đối phương**) và nút chuyển đổi chỉ số (**ST** / **Chặn** / **Hồi**).
- **Nút Mua XP & Đổi Shop lớn hơn, ngăn cách chống bấm nhầm**:
  - Giữ cả **Mua XP** và **Đổi Shop** ở bên phải thanh Shop, phóng to chiều cao và vùng chạm (`>= 52px`), bổ sung **khoảng trống + vạch ngăn cách rõ ràng** giữa 2 nút.
- **Độ khó mới theo hướng "AI siêu gắt"**:
  - Đại tu toàn diện `BotAI`: tự chốt 2 tộc/hệ chủ lực, roll-down theo stage & khi máu thấp, tháo/chuyển đồ từ tướng tạm sang carry chính, ghép đồ BIS tối ưu toàn cục, tìm kiếm đội hình nhiều vòng và soi bàn khắc chế vị trí góc.
  - Tăng cường tài nguyên/chỉ số tăng dần cho bot và quái PvE ở các độ khó **Rất Khó / Ác Mộng / Huyền Thoại** để tạo thử thách thực sự.
- **Đại tu Animation & Hiệu ứng chiến đấu (VFX)**:
  - Lấy cảm hứng từ các game hành động/auto-battler nổi tiếng (*TFT, Hades, Dead Cells, Brawl Stars*) và tối ưu mượt **60 FPS** trên Android:
    - Hoạt ảnh đánh 3 pha (lấy đà → ra đòn → hồi chiêu), bóng mờ lướt, rung lắc giật lùi 2D khi trúng đòn.
    - Hệ thống hạt vật lý (tia lửa, khói bước chân, mảnh vỡ, sao chí mạng, vụ nổ linh hồn khi hạ gục), giới hạn tối đa `320` hạt đảm bảo ổn định.
    - Quỹ đạo đạn parabol có bóng dưới sàn và đuôi sao chổi, hiệu ứng cộng sáng (*additive glow*), tia laser/chém lưỡi liềm/sấm sét đa tầng, rung màn hình (*screen shake*), nháy sáng kỹ năng lớn và chữ sát thương bật nảy.

## Điểm mới ở bản v4.2.0 (Hợp nhất v4.1.1 + toàn bộ UX chuẩn TFT từ v3.4)
- **Khôi phục đầy đủ toàn bộ tính năng UX v3.4 lên nền tảng v4.1.1** (giữ nguyên **19 mùa TFT / 1.169 tướng**, AI **Ác Mộng & Huyền Thoại**, và **193/193 sprite 3D-pixel thật** trên bàn cờ):
  - **Búa Rèn, Máy Nhân Bản Tướng, Nam Châm Ma Thuật** là item thực thụ trong Kệ Đồ (kéo-thả trực tiếp lên tướng kèm tooltip preview `→ Nhân bản ...!`, `→ Rèn lại N đồ`, `→ Gỡ N đồ`; tự động migrate dữ liệu save cũ).
  - **Kéo-thả tướng mượt Bàn Cờ ↔ Hàng Chờ ↔ Vùng Bán** với bóng tướng nổi không bị cắt mép; **chạm/click vào tướng mở thẳng bảng thông tin chi tiết** (không phải bấm 2 lần).
  - **Tháo đồ miễn phí & Ghép đồ nhanh trong Kệ Đồ**: chạm vào từng món trong bảng chi tiết để tháo miễn phí (hoặc bấm **Tháo hết đồ**); kéo 2 mảnh đồ thả lên nhau ngay trong Kệ Đồ để ghép nhanh kèm banner preview công thức.
  - **Hiển thị rõ tên Tộc/Hệ ngoài bàn cờ**: mở rộng `TraitRail` lên `118px` hiện trực tiếp Icon + Tên Tộc/Hệ + mốc kích hoạt + số lượng tướng.
  - **Ghi rõ Tộc/Hệ khi ghép Xẻng Vàng** trên **cả 19 mùa** (`19 × 8` Ấn hệ hợp lệ kèm mô tả & `TraitIcon` trong Bảng ghép đồ).
  - **Hoạt ảnh Linh Thú bắn sát thương PvP**: lao người, vòng tụ năng lượng, tia sao chổi cong 6 đoạn kèm tia sáng, giật lùi, trừ máu theo nhịp và nảy số `-dmg`.

## Điểm mới ở bản v4.1.1 (Tinh chỉnh sprite 3D Pixel)
- Sửa 5 sprite tướng: **Diana, Draven** (bỏ vũ khí bay rời khỏi thân), **Kennen** (bỏ ám khí thừa), **Skarner, Smolder** (đổi góc camera để thấy trọn thân).

## Điểm mới ở bản v4.1 (193/193 Tướng 3D Pixel Thật & Đủ 193/193 Chân Dung Card)
- **Đồng bộ 100% hình ảnh tướng trên bàn cờ với card shop (1.169 lượt tướng / 19 mùa)**:
  - Render **193/193 sprite 3D Pixel thật (`64×64` → `128×128`, nền trong suốt, viền tối 1px, góc nghiêng 3/4 isometric)** trực tiếp từ model 3D Riot / CommunityDragon (`170` tướng LoL + `23` tướng độc quyền TFT), thay thế toàn bộ 133 sprite đổi màu/mẫu cũ (`v3_*`, `v4_*`).
  - Bổ sung đủ **60 chân dung card còn thiếu** (`37` từ Riot Data Dragon + `23` icon vuông chính thức của TFT) → **193/193 tướng khớp mặt thật**.
  - **APK gọn nhẹ hơn** (`58.7 MB`), giữ nguyên **60fps** và toàn bộ hiệu ứng đánh, cast chiêu, nháy mất máu, CC, VFX trong game.

## Điểm mới ở bản v4.0 (19 Mùa TFT • Ác Mộng & Huyền Thoại • Cơ Chế Độc Quyền)
- **2 chế độ khó mới (công bằng 100%)**: **Ác Mộng (`nightmare`)** & **Huyền Thoại (`legendary`)** — không cộng vàng/XP/chỉ số gian lận; nâng cấp tư duy kinh tế giữ lợi tức 50g, ghép đồ chuẩn BIS theo vai trò, local search tối ưu tộc/hệ + sao, soi bàn khắc chế vị trí góc & ưu tiên dùng cơ chế mùa thông minh.
- **Đầy đủ 19 mùa TFT (Mùa 1 → Mùa 19, 1.169 tướng)** kèm bộ lọc theo kỷ nguyên (`S1–5`, `S6–10`, `S11–15`, `S16–19`) và 14 sàn đấu pixel-art mới:
  - **Chuẩn lịch sử**: Mùa 1–5 **không có Lõi Nâng Cấp**; Mùa 6–19 có Lõi chung + Lõi độc quyền từng mùa.
  - **Mùa 2**: Ô Nguyên Tố (Hỏa/Đại Dương/Gió/Đất) + Lux 7g. **Mùa 3**: 10 Thiên Hà biến đổi luật trận.
  - **Mùa 5**: Kho Vũ Khí Ánh Sáng & Hắc Ám + Phúc Lành Thần Thánh (<40 HP).
  - **Mùa 8**: Lõi Anh Hùng (Chủ Lực/Hỗ Trợ) & Hiểm Họa. **Mùa 9**: 8 Huyền Thoại + 12 Cổng Vùng Đất Runeterra.
  - **Mùa 11**: 24 Kỳ Ngộ giữa trận + Hình Xăm Mặc Ảnh. **Mùa 12**: 28 Bùa (Charms) trong Shop + Chảo Vàng.
  - **Mùa 13**: Dị Thường 4-6 (xoay 1g) + Hóa Chủ + Kỳ Ngộ Mở Màn. **Mùa 14**: Biến Cố Hack (Shop 2★/Lucky/Trứng Hack/Lõi Hack) + Exotech.
  - **Mùa 15**: Bánh Power Snax & 24 Tuyệt Kỹ Thức Tỉnh Anime. **Mùa 16**: Mở Khóa 16 Tướng Huyền Thoại.
  - **Mùa 17**: Cõi Chư Thần (9 Vị Thần **thay thế Vòng Đi Chợ**) + Thần Ân 4-7. **Mùa 18**: 24 Tinh Linh Rừng (Wisps) trong Shop.
  - **Mùa 19 (Prismatic Tour)**: Mở Khóa 28 tướng (4 tướng **7 Vàng**: Baron Nashor, Sona, Smeech, Rakan) + Tộc Collab động + 5 Nhiệm Vụ Kim Cương.
- **Kho Trang Bị & Lõi mở rộng**: Chảo Vàng + Áo Choàng/Khiên Chiến Thuật + 8 Ấn Hệ, **18 Đồ Ánh Sáng**, **10 Đồ Hắc Ám**, **14 Tạo Tác Ornn**, **8 Đồ Hỗ Trợ** (Phong Kiếm hất tung 4s đầu trận), **24 trang bị độc quyền mùa** (Kim Long S7, Mặc Ảnh S11, Hóa Chủ S13, Exotech S14).

## Điểm mới ở bản v3.4 (Item tiêu hao chuẩn TFT, Sprite bàn cờ 291 tướng, Kéo-thả mượt & Tháo đồ miễn phí)
- **Búa Rèn, Máy Nhân Bản Tướng, Nam Châm Ma Thuật thành item thực thụ trong Kệ Đồ**: có icon pixel 32×32 TFT, viền màu phân biệt, kéo thả trực tiếp lên tướng trên bàn cờ/hàng chờ kèm tooltip preview (`→ Nhân bản ...!`, `→ Rèn lại N đồ`, `→ Gỡ N đồ`).
- **Đồng bộ hình ảnh 291/291 tướng trên bàn cờ & Carousel giống trên Card**: sinh token tròn pixel 96×96 (`assets/sprites/tft_<id>.png`) từ đúng ảnh chân dung gốc, viền kim loại bevel màu theo bậc tiền (1g–5g).
- **Kéo-thả tướng ra/vào bàn cờ chuẩn TFT & Click xem thông tin**: chạm/click vào tướng mở ngay bảng thông tin chi tiết; kéo-thả mượt **Bàn Cờ ↔ Hàng Chờ ↔ Vùng Bán** với bóng tướng nổi không bị cắt mép.
- **Tháo đồ miễn phí & Ghép đồ nhanh trong Kệ Đồ**: chạm vào từng trang bị trong bảng thông tin tướng để tháo miễn phí (hoặc bấm **Tháo hết đồ**); kéo 2 mảnh đồ thả lên nhau ngay trong Kệ Đồ để ghép nhanh kèm banner preview công thức.
- **Hiển thị rõ tên Tộc/Hệ ngoài bàn cờ**: mở rộng `TraitRail` lên `118px` hiển thị trực tiếp Icon + Tên Tộc/Hệ + các mốc kích hoạt + số lượng tướng.
- **Ghi rõ Tộc/Hệ khi ghép Xẻng Vàng**: bổ sung đầy đủ cả 8 Ấn cho cả 5 mùa và hiển thị rõ tên Ấn, mô tả tộc/hệ + `TraitIcon` trong Bảng ghép đồ.
- **Hoạt ảnh Linh Thú bắn sát thương PvP**: Linh Thú thắng lao người, tụ năng lượng và bắn tia sao chổi cong nhiều lớp sang Linh Thú đối phương; Linh Thú trúng đòn giật lùi, chớp đỏ, trừ máu theo nhịp và nảy số `-dmg`.

## Điểm mới ở bản v3.3 (Icon trang bị TFT 32×32 + Combat/Chiêu thức riêng từng tướng)
- **50/50 icon trang bị chuẩn TFT dạng pixel 32×32**: tải từ Riot Data Dragon `14.24.1`, lượng tử hóa màu sắc nét và đóng khung bevel pixel (viền vàng cho *Xẻng Vàng*, *Vương Miện Chiến Thuật*, *Ấn Tộc/Hệ*).
- **Hồ sơ chiến đấu riêng cho toàn bộ 291/291 tướng** trên cả 5 mùa: **12 kiểu đánh thường** (cận chiến & đánh xa khác biệt hoàn toàn), **9 động tác tung chiêu** (xoay 2.5D, nhảy bổ, tốc biến bóng mờ, lướt, giật nòng, tụ lực, gầm tạo khiên...), **12 bảng màu nguyên tố VFX**, **10 hình dáng đạn pixel**.
- **18 chiêu thức đặc trưng (Signature)** cho hơn 30 tướng biểu tượng (*Ahri, Blitzcrank, Thresh, Lee Sin, Yasuo, Yone, Darius, Lux, Caitlyn, Jhin, Jinx, Miss Fortune, Ashe, Twisted Fate, Brand, Ao Shin, Katarina, Zed, Akali, Ekko, Karthus, Veigar, Aurelion Sol, Daeja...*).
- **Đồng bộ thời điểm va chạm**: sát thương, hit-flash và hiệu ứng nổ kích hoạt đúng lúc đạn/thiên thạch/tia ngắm chạm mục tiêu; bàn cờ gọn sạch, chỉ hiện animation + VFX + số sát thương.

## Điểm mới ở bản v3.2 (Chân dung tướng chuẩn TFT pixel hóa)
- **282/291 tướng** đã có chân dung pixel hóa từ ảnh gốc chính thức (Riot Data Dragon), đúng nhận diện từng tướng thật trên thẻ Shop và popup chi tiết (giữ nguyên 4 tướng chibi mới Jinx, Ahri, Yasuo, Garen).
- 5 tướng riêng của Mùa 7 (*Daeja, Idas, Shi Oh Yu, Sy'fen, Ao Shin*) hiện vẫn dùng ảnh cũ.
- *Lưu ý*: Dự án fan phi thương mại; hình ảnh tham chiếu thuộc bản quyền Riot Games, không phải sản phẩm chính thức của Riot.

## Điểm mới ở bản v3.1 (Giao diện TFT + Zoom + Animation)
- **Bố cục mới giống TFT**: bàn cờ full-màn hình, thanh HUD mỏng, rail Tộc/Hệ bên trái, rail máu người chơi bên phải, nút Mua XP / Đổi Shop lớn dễ bấm.
- **Zoom / kéo bàn cờ**: chụm 2 ngón để zoom, kéo 2 ngón để di chuyển, nhấn đúp để reset. Tay cầm: `L2` zoom out, `R2` zoom in, `R3` reset.
- **Animation từng tướng**: đứng yên, đi, đánh, dùng chiêu, bị đánh, chết.
- **Bấm Tộc/Hệ → xem danh sách tướng** thuộc hệ đó (kể cả ở màn chọn Mùa), có mốc kích hoạt và tướng đang sở hữu.
- **24 icon pixel cho Tộc/Hệ Mùa 1** và thẻ tướng mới màu theo giá.
- **4 tướng pixel mới theo phong cách TFT**: Jinx, Ahri, Yasuo, Garen (các tướng còn lại sẽ được cập nhật dần).

## Điểm mới ở bản v3.0 (Nâng cấp chuẩn TFT Mobile)
- **Đúng số lượng tướng gốc TFT ở cả 5 mùa (291 Tướng)**:
  - **Mùa 1: Nguyên Bản**: 57 tướng, 24 tộc/hệ.
  - **Mùa 4: Định Mệnh**: 58 tướng, 26 tộc/hệ (Tinh Anh Chosen + Lồng Đèn May Mắn).
  - **Mùa 6: Công Nghệ**: 58 tướng, 27 tộc/hệ (Cổng Hextech + 24 Lõi Công Nghệ + Khổng Lồ 2 ô).
  - **Mùa 7: Vùng Đất Rồng**: 58 tướng, 28 tộc/hệ (7 Long Thần 8g/10g chiếm 2 ô, +3 Tộc + Đền Rồng Kho Báu).
  - **Mùa 10: Siêu Sao**: 60 tướng (gồm 2 Akali K/DA & True Damage), 30 tộc/hệ (Siêu Sao + Ô Sân Khấu + Heartsteel).
- **100% Chibi Pixel Toàn Thân**: 291/291 tướng đều có full-body chibi RGBA & chân dung pixel sắc nét, thêm sprite pixel riêng cho quái PvE (`Lính`, `Krug`, `Sói`, `Chim Biến Dị`, `Rồng Ngàn Tuổi`) và đơn vị triệu hồi (`Tượng Ngọc`, `Lính Cát`, `Ụ Súng`, `Gấu Máy`, `Ma Sương`, `Rồng Máy`).
- **6 Linh Thú (Tacticians) chọn trước trận**: *Pengu Hiệp Sĩ, Choncc, Ao Shin, Shisa, Dango, Poro* — tự do chạy trên bàn cờ để **nhặt Hộp Kho Báu (Xám/Xanh/Vàng/Kim Cương)**.
- **Mất máu Linh Thú chuẩn TFT**: Đúng công thức Stage + Số tướng sống sót, hiệu ứng **tia năng lượng bay theo đường cong** từ tướng thắng sang Linh Thú thua và trừ máu theo từng nhịp + hiệu ứng bị loại.
- **Vòng Đi Chợ xoay tròn tương tác cho TẤT CẢ các mùa** (`1-1`, `2-4`, `3-4`, `4-4`, `5-4`, `6-4`): 9 tướng kèm đồ xoay vòng, 8 Linh Thú trong lồng thả theo thứ tự **máu thấp ra trước**, tự điều khiển Linh Thú chạy vào lấy đồ!
- **36/36 nội tại Trang bị + Xẻng Vàng**: *Cuồng Đao Guinsoo, Quyền Năng Khổng Lồ (25 stack hóa to), Dao Điện Statikk, Cuồng Cung Runaan, Áo Choàng Bóng Tối (tàng hình rũ mục tiêu), Huyết Kiếm, Sterak, Lời Thề, Áo Choàng Lửa, Nỏ Sét, Giáp Gai, Vuốt Rồng, Thú Tượng, Chuộc Tội, Thủy Ngân, Găng Đạo Tặc (rút 2 đồ ngẫu nhiên), Vương Miện Chiến Thuật (+1 ô), 8 Ấn Tộc/Hệ theo mùa & Búa Rèn (Reforger)*.
- **Hệ thống Chiến đấu & Khống chế đầy đủ**: 16 kiểu kỹ năng, CC (`Choáng`, `Hất tung`, `Đóng băng`, `Làm chậm`, `Khiêu khích`, `Giảm Giáp/KP`, `Vết thương sâu`, `Thiêu đốt`), VFX pixel đa tầng (laser, thiên thạch, sét chuỗi, xoay kiếm, băng tinh, nứt đất, cột vàng nâng sao 2★/3★).
- **UI/UX chuẩn TFT Mobile**:
  - **Cấp độ tối đa Lv.10** + **Bảng tỉ lệ % ra tướng** ngay trên 5 thẻ Shop.
  - **Thanh Stage Tracker** (`1-1`..`1-4`, `X-1`..`X-7`) hiển thị Thắng/Thua/Đi Chợ/Quái.
  - **5 cục vàng lợi tức** phát sáng 2 bên sân đấu + **Kệ Đồ bên trái** hỗ trợ kéo-thả kèm **Preview món ghép ngay trên đầu tướng**.
  - **Kéo-thả tướng** mượt giữa Bàn cờ ↔ Hàng chờ, kéo xuống Shop để **Bán tướng ngay**.
  - **Tab Bảng Sát Thương** (Vật lý cam / Phép xanh dương / Chuẩn trắng) chuyển nhanh với bảng Xếp Hạng.
  - Mặc định tự bấm `CHIẾN!` (có tùy chọn bật hẹn giờ 30s trong Menu Tạm dừng).

## Điều khiển trên Retroid Pocket 4 Pro
- **Cảm ứng**: Kéo-thả hoặc chạm chọn tướng/trang bị, chạm sàn trống để điều khiển Linh Thú nhặt Hộp Kho Báu hoặc chạy Đi Chợ.
- **Tay cầm vật lý**: `D-Pad` di chuyển (và lái Linh Thú khi Đi Chợ) • `A` chọn/đặt/mua • `B` hủy • `X` đổi shop/rương/lõi • `Y` xem chi tiết/bán/nhân bản/gỡ đồ/rèn lại • `L1` mua XP • `R1` chuyển khu vực / tua tốc `1x/2x` • `Select` vào trận ngay • `Start` tạm dừng.
