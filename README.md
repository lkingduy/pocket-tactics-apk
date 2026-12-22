# Pocket Tactics (Offline Pixel Auto-Battler)

Game cờ nhân phẩm (phong cách TFT) đồ họa **Pixel Art**, chạy **100% offline**, tối ưu riêng cho màn hình ngang 4.7" và tay cầm vật lý trên **Retroid Pocket 4 Pro**.

## Tải file APK
Tải trực tiếp file [`releases/pocket-tactics-v1.0.0.apk`](https://github.com/lkingduy/pocket-tactics/raw/main/releases/pocket-tactics-v1.0.0.apk) (phiên bản `v1.0.0`, ~48 MB).

> Trên trình duyệt của Retroid Pocket 4 Pro, mở link trên (sau khi đăng nhập GitHub nếu repo đang ở chế độ Private) → file sẽ tự tải về → chạm mở file → cho phép *Cài đặt ứng dụng không rõ nguồn gốc* → **Cài đặt**.

## 5 Mùa giải có sẵn (~101 KB JSON)
1. **Mùa 1: Nguyên Bản** (`classic`) — Ghép đội hình và quản lý kinh tế thuần chiến thuật.
2. **Mùa 4: Định Mệnh** (`chosen`) — **Tinh Anh (Chosen)** 2★ trong shop, +1 mốc Tộc/Hệ.
3. **Mùa 6: Công Nghệ** (`augments`) — **Lõi Công Nghệ** Bạc / Vàng / Kim Cương ở 2-1, 3-2, 4-2.
4. **Mùa 7: Vùng Đất Rồng** (`dragons`) — **Long Thần** chiếm 2 ô, +3 mốc Tộc.
5. **Mùa 10: Siêu Sao** (`headliner`) — **Siêu Sao (Headliner)** sân khấu âm nhạc.

Bạn có thể dán thêm bất kỳ gói mùa JSON tùy chỉnh nào ngay trong màn hình **Chọn Mùa → `+ Thêm Mùa (JSON)`** mà không cần build lại APK.

## Điều khiển trên Retroid Pocket 4 Pro
- **Cảm ứng**: Kéo-thả hoặc chạm chọn tướng trên bàn cờ, hàng chờ, shop, túi đồ.
- **Tay cầm vật lý**:
  - `D-Pad`: Di chuyển con trỏ
  - `A`: Chọn / Đặt / Mua / Gắn đồ
  - `B`: Hủy chọn / Quay lại
  - `X`: Đổi cửa hàng (2g)
  - `Y`: Xem chi tiết / Bán tướng
  - `L1`: Mua XP (4g)
  - `R1`: Chuyển khu vực điều khiển (hoặc tua nhanh `1x/2x` khi giao tranh)
  - `Select`: Bắt đầu giao tranh ngay (`CHIẾN!`)
  - `Start`: Tạm dừng / Lưu trận offline / Bảng ghép 36 công thức trang bị

## Tự build lại APK (tùy chọn)
```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```
