# Pocket Tactics v7.0.0

Game cờ nhân phẩm phong cách **Đấu Trường Chân Lý (TFT / TFT Mobile)** 19 mùa, chạy **100% offline**, hỗ trợ cảm ứng và tay cầm Android.

## Tải file APK mới nhất (v7.0.0)

Tải trực tiếp file [`releases/pocket-tactics-v7.0.0.apk`](https://github.com/lkingduy/pocket-tactics-apk/raw/main/releases/pocket-tactics-v7.0.0.apk) (phiên bản `v7.0.0`, `86.3 MiB` / `90.4 MB`).

> Mở link trên bằng trình duyệt điện thoại / máy chơi game Android → tải về → **Cài đặt đè lên bản cũ (hoặc cài mới)**.

## Thay đổi mới nhất (v7.0.0)

- **Chuẩn hóa 100% 569 Tộc/Hệ xuyên suốt 19 mùa TFT**: cơ chế dữ liệu hóa `TraitMechanicSpec` & `TraitMechanics` (6 mốc kích hoạt trong/ngoài giao tranh), kiểm chứng tự động đạt 0 `mechanicKey` mồ côi và 0 atom chưa đăng ký.
- **Nâng cấp trọn bộ 1.209 kỹ năng tướng 19 mùa**: hệ thống `AbilityEffectPipeline` đa hiệu ứng (chọn mục tiêu chuẩn xác, kéo/đẩy/ném, hút/cấp/hoàn năng lượng, hồi máu đồng đội, cộng dồn vĩnh viễn qua vòng, biến hình, phân thân, hồi sinh, 24 kỹ năng đặc trưng, giữ nguyên quyền năng 3★ tướng 4–5 tiền; sửa lỗi tướng đánh xa/kéo nhảy như Sát Thủ đầu trận, sửa lỗi 36 tướng `shieldBuff`/`healTeam` tự nhắm bản thân và phân loại chuẩn chỉ số cộng dồn vĩnh viễn).
- **Đồng bộ chỉ số & hiển thị rõ chỉ số cộng từ trang bị**: thống nhất `UnitStatCalculator` giữa `CombatEngine` và bảng chi tiết tướng; hiển thị dạng `Tổng (+Trang bị)` màu xanh ngọc (`#34D399`) với chữ số đều nhau (`tabularFigures`), đầy đủ chỉ số mở rộng (CM, STCM, HM, KĐST, Giảm ST) và cập nhật tức thì khi ghép/tháo đồ.
- **Chế độ Xếp Hạng riêng từng mùa (8 bậc Đồng → Thách Đấu) thay thế chọn Độ khó Bot**: 19 mùa xếp hạng độc lập khởi đầu **Đồng V · 0 LP** (6 bậc chia hạng V–I + bậc **Đại Cao Thủ** & **Thách Đấu**), công thức cộng/trừ LP & khiên chống rớt chuẩn TFT, AI leo trình công bằng (chỉ số tướng và tỷ lệ cửa hàng người chơi luôn 100% chuẩn TFT, không debuff người chơi) và tự động migrate bản lưu cũ.
- **Lịch sử đấu chuẩn TFT (20 trận/mùa) & màn tổng kết hạng sau trận**: lưu ngoại tuyến theo từng mùa (`SharedPreferences`), thanh LP hoạt ảnh kèm huy hiệu thăng hạng/khiên bảo vệ khi kết thúc trận và màn `Lịch sử` xem chi tiết 8 người chơi, đội hình, tộc/hệ và bảng sát thương.

