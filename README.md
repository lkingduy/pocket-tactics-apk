# Pocket Tactics v7.4.0

Game cờ nhân phẩm phong cách **Đấu Trường Chân Lý (TFT / TFT Mobile)** 19 mùa, chạy **100% offline**, hỗ trợ cảm ứng và tay cầm Android.

## Tải file APK mới nhất (v7.4.0)

Tải trực tiếp file [`releases/pocket-tactics-v7.4.0.apk`](https://github.com/lkingduy/pocket-tactics-apk/raw/main/releases/pocket-tactics-v7.4.0.apk) (phiên bản `v7.4.0`, `86.9 MiB` / `91.2 MB`).

> Mở link trên bằng trình duyệt điện thoại / máy chơi game Android → tải về → **Cài đặt đè lên bản cũ (hoặc cài mới)**.

## Thay đổi mới nhất (v7.4.0)

- **Nâng cấp trang bị AI chuẩn 5 vai trò (chấm dứt tình trạng tướng phép cầm đồ AD)**: tách bạch rõ `rangedAd`, `meleeAd`, `meleeAp`, `apCarry`, `tank`; từ chối trang bị sai hệ (`deathblade`/`infinity_edge`/`last_whisper`/`runaans`/`steraks_gage` không gán cho AP, `rabadons`/`archangels`/`blue_buff`/`jeweled_gauntlet` không gán cho AD), cân bằng chỉ số chống trùng lặp (`IE + JG`, `BB + Shojin`, đồ giảm hồi/phá giáp/phá kháng phép trùng), tối ưu ghép đồ toàn cục trên toàn bàn (bao gồm Tạo Tác/Ánh Sáng/Hắc Ám/Hỗ Trợ/Ấn), tự giữ mảnh không khớp khi đang khoẻ đầu-giữa trận, và dùng Nam Châm Gỡ Đồ / Búa Rèn thông minh.
- **Tối ưu tộc/hệ sâu hơn**: `_pickCoreTraits` tính thêm Ấn đang mặc trên bàn, Lõi tộc/hệ, hướng đồ AD/AP và ưu tiên cặp công-thủ cân bằng; `_scoreBoard` chấm theo bậc kích hoạt + trần tộc/hệ + khoảng cách 1 tướng tới mốc kế tiếp của tộc đang kích + phạt bản sao trùng dư thừa, kèm tìm kiếm đổi 2 ô (`2-swap`) mở rộng trên Cao Thủ/Đại Cao Thủ/Thách Đấu; cửa hàng ưu tiên mua tướng mở mốc và tránh phá tộc đơn (`exactCounts` như Ninja 1).
- **Tư duy lên 3★ chủ lực, xoay bài, chọn Lõi & đi chợ thông minh**: chỉ tập trung 1 chủ lực 3★ chính (tối đa 2 ở bài reroll hoặc khi đã có ≥5 bản) dựa trên đồ đang cầm, bể tướng còn lại, cấp độ cửa hàng và tình trạng bị tranh bài (bỏ hẳn thói quen gom bừa tướng 2★ không phải mục tiêu); tự xoay bài đẩy cấp ở 4-2 nếu bài reroll bị kẹt; giữ lợi tức chặt hoặc xả tiền (all-in) khi lên 7+ bản; nâng cấp chọn Lõi (chấm điểm `combatBonus` thực tế, ưu tiên Lõi anh hùng đang sở hữu, Duplicator khi đang roll 3★, hồi phục/combat khi thấp máu), chọn Lò Rèn và Đi Chợ (`CarouselEngine`) ưu tiên mảnh ghép đủ BIS, Vương Miện/Xẻng/Chảo hoặc tướng gộp sao.
- **Tăng vàng ngoài lợi tức cho bot thêm `+2g/vòng` ở toàn bộ 32 bậc độ khó**: giữ nguyên công bằng về chỉ số tướng, tỷ lệ shop, bể tướng chung và sức mạnh quái PvE; riêng `goldStipendPerRound` tăng từ `0..5` lên `2..7` (Đồng `2`, Bạc `3`, Vàng `3`, Bạch Kim `4`, Kim Cương `4`, Cao Thủ `5`, Đại Cao Thủ `6`, Thách Đấu `7`).
