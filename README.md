# Pocket Tactics v7.7.0

Game cờ nhân phẩm phong cách **Đấu Trường Chân Lý (TFT / TFT Mobile)** 19 mùa, chạy **100% offline**, hỗ trợ cảm ứng và tay cầm Android.

## Tải file APK mới nhất (v7.7.0)

Tải trực tiếp file [`releases/pocket-tactics-v7.7.0.apk`](https://github.com/lkingduy/pocket-tactics-apk/raw/main/releases/pocket-tactics-v7.7.0.apk) (phiên bản `v7.7.0`, `87.4 MiB` / `91.7 MB`).

> Mở link trên bằng trình duyệt điện thoại / máy chơi game Android → tải về → **Cài đặt đè lên bản cũ (hoặc cài mới)**.

## Thay đổi mới nhất (v7.7.0)

- **Nâng cấp trọn bộ 7 mùa giữa kỳ (`.5`) chính thức (Mùa 3.5 → 9.5)**: thay thế toàn bộ bản gốc X.0 của các mùa có mid-set bằng phiên bản `.5` đầy đủ chỉ số tướng, kỹ năng, tộc/hệ, cơ chế, trang bị, lõi nâng cấp và hiệu ứng (tổng cộng **1.210 tướng** và **569 tộc/hệ** trên cả 19 mùa; giữ nguyên Mùa 1, 2 và 10–19):
  - **Mùa 3.5: Vô Hạn Thiên Hà - Trở Về Các Vì Sao** (57 tướng, 24 tộc/hệ).
  - **Mùa 4.5: Định Mệnh - Lễ Hội Quái Thú** (58 tướng, 27 tộc/hệ): bổ sung **Neeko Truyền Thuyết** (`fabled`, `mystic` – *Pháo Hạt*), Ornn (rèn Tạo Tác mỗi 3 vòng PvP), Samira (`daredevil`), Swain (`syphoner`), Nautilus, Cho'Gath, tộc **Long Tộc** (`dragonsoul`), **Kho Tạo Tác** và **Lồng Đèn May Mắn** ở vòng 3-1.
  - **Mùa 5.5: Ngày Phán Quyết - Ánh Bình Minh** (57 tướng, 26 tộc/hệ): loại bỏ trang bị Hắc Ám, chuyển sang **Ánh Sáng & Phúc Lành** (`hasRadiantArmory: true`, `hasShadowArmory: false`, Phúc Lành Thần Linh khi máu ≤ 40) cùng Gwen (`inanimate`), Akshan, Lucian, Fiddlesticks, Vệ Binh (`sentinel_s5`) và Khải Hoàn (`victorious`).
  - **Mùa 6.5: Công Nghệ - Thành Phố Ngầm** (59 tướng, 27 tộc/hệ): cập nhật Hextech, Thanh Lịch (`debonair` VIP), Tiền Đạo (`striker`), Đầu Óc (`mastermind`) và giữ 3 Khổng Lồ 2 ô (Cho'Gath, Alistar, Galio).
  - **Mùa 7.5: Vùng Đất Rồng - Vùng Đất Vô Định** (59 tướng, 29 tộc/hệ): nâng cấp lên **12 Long Thần** 2 ô (+3 mốc tộc gốc, giá 6/7/8 vàng, mốc **Rồng 1–6** với Rồng 4 cộng **+1 ô đội hình**), thêm **Thủy Long** (`econ_lagoon` tích Đá Biển khi tung chiêu), Hắc Ám (`darkflight`), Nguyên Khối (`monolith_s7`), Thần Đồng (`prodigy_s7`).
  - **Mùa 8.5: Quái Vật Tấn Công!: Hỗn Loạn!!** (59 tướng, 28 tộc/hệ): bản 8.5 thuần với **Đội Vô Cực** (`infiniteam` triệu hồi phân thân qua cổng), **Lữ Khách Hư Không** (`riftwalker` triệu hồi Zac) và Ezreal Tối Thượng (`laserBeam`).
  - **Mùa 9.5: Runeterra Tái Hợp - Chân Trời Mới** (59 tướng, 28 tộc/hệ): thêm **Bilgewater** (`bilgewater_s9` bắn pháo định kỳ), **Ixtal** cùng Cổng khu vực **`reg_ixtal` (Ixtal: Rừng Nguyên Sinh)**, Chinh Phục (`vanquisher`) và Darkin 1/2 (`reaver_king`).
- **Tạo mới 3 mô hình rồng 3D có xương cho Mùa 7.5**: bổ sung ảnh chân dung HD (`192×192`), sprite (`192×192`) và sprite sheet chuyển động 4×4 (`768×768`) cho **Sohm** (96 xương), **Terra** (77 xương) và **Zippy** (52 xương). Cập nhật `art_manifest.json` đạt **1.210 / 1.210 tướng** (0 thiếu ảnh).
- **Lõi nâng cấp, AI Bot & Làm sạch dữ liệu 19 mùa**: thêm 4 lõi theo mùa (`s6_debonair_vip`, `s7_lagoon_seastone`, `s8_infiniteam_portal`, `s9_bilgewater_barrage`), cập nhật bảng vai trò/tộc hệ cho Bot AI ở cả 8 bậc rank, sửa bonus tốc đánh/HP bị rò rỉ hoặc double-dip (đặc biệt Mùa 4.5 Cultist, Exile, Duelist), sửa `s4_diana`/`s7_diana` về đúng khiên + cầu quỹ đạo, chuẩn hóa các kỹ năng `summonUnit`/`shieldBuff` và làm sạch mô tả tướng/tộc hệ (0 lỗi placeholder, 0 cắt cụt `...`, 0 rò rỉ tiếng Anh).
