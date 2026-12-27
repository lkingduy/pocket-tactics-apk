# Pocket Tactics v6.4.0

Game cờ nhân phẩm phong cách **Đấu Trường Chân Lý (TFT / TFT Mobile)** 19 mùa, chạy **100% offline**, hỗ trợ cảm ứng và tay cầm Android.

## Tải file APK mới nhất (v6.4.0)

Tải trực tiếp file [`releases/pocket-tactics-v6.4.0.apk`](https://github.com/lkingduy/pocket-tactics-apk/raw/main/releases/pocket-tactics-v6.4.0.apk) (phiên bản `v6.4.0`, `85.5 MiB` / `89.7 MB`).

> Mở link trên bằng trình duyệt điện thoại / máy chơi game Android → tải về → **Cài đặt đè lên bản cũ (hoặc cài mới)**.

## Thay đổi mới nhất (v6.4.0)

- **Nâng cấp toàn diện sức mạnh & hiệu ứng tướng 3★ (nhất là tướng 4–5+ tiền)**: chuẩn hóa công thức nhân chỉ số máu/AD/kỹ năng/khiên/khống chế/tầm đánh/mục tiêu theo giá tiền (`CombatEngine.star*`). Sửa chuẩn **Lee Sin Mùa 4 (5 tiền) 3★** đá văng ngay mục tiêu khỏi sàn đấu + sóng xung kích choáng 2 ô (kẻ địch đứng ở rìa cũng bị đá văng). Sửa lỗi xoay chiêu `spinWhirlwind` không tăng theo cấp sao & lỗi nhân đôi khiên; bổ sung miễn khống chế & mana khởi đầu cho tướng 4–5 tiền 3★ (`4g`: miễn CC `3s`, `5g+`: miễn CC `8s`, khởi đầu `65%` mana) cùng nhãn **★3 Tối Thượng** trong bảng chi tiết tướng.
- **Nâng cấp bàn cờ 3D sắc nét chuẩn Full HD (`1920×1080`) cho cả 19 mùa**: chuyển toàn bộ 19 sân đấu TFT chính thức sang ảnh WebP `1920×1080` siêu nét (loại bỏ làm mờ viền hai bên), nâng lọc hiển thị lên `FilterQuality.high`, bổ sung khung viền kiến trúc 3D và cạnh ô lục giác khắc nổi sắc nét theo độ phân giải gốc màn hình (đồng thời giảm dung lượng APK từ `95.0 MB` xuống `89.7 MB`).
- **Giảm mạnh hiệu ứng rung màn hình khi giao tranh**: bỏ rung ở các đòn đánh thường (`heavySlam` / `brawlerPunch`), chí mạng thường và hạ gục tướng thường; giảm mạnh biên độ và tăng tốc độ tắt rung (`shakeTrauma` tối đa `0.50`, biên độ dịch chuyển giảm ~87%), chỉ giữ rung cực nhẹ khi tung chiêu cuối lớn.
- **Tăng tỷ lệ lên 3★ cho các tướng 3 tiền trở lên ở độ khó Ác Mộng & Huyền Thoại**: AI ưu tiên chọn và gom bài 3–5 tiền 3★ khả thi theo bể tướng thật, tối ưu nhịp giữ cấp/roll tiền, giữ Máy Nhân Bản để hoàn tất tướng 3★ giá cao và tăng tỷ lệ rơi Máy Nhân Bản ở vòng PvE từ Stage 4+.
