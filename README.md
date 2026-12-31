# Pocket Tactics v7.5.0

Game cờ nhân phẩm phong cách **Đấu Trường Chân Lý (TFT / TFT Mobile)** 19 mùa, chạy **100% offline**, hỗ trợ cảm ứng và tay cầm Android.

## Tải file APK mới nhất (v7.5.0)

Tải trực tiếp file [`releases/pocket-tactics-v7.5.0.apk`](https://github.com/lkingduy/pocket-tactics-apk/raw/main/releases/pocket-tactics-v7.5.0.apk) (phiên bản `v7.5.0`, `87.0 MiB` / `91.2 MB`).

> Mở link trên bằng trình duyệt điện thoại / máy chơi game Android → tải về → **Cài đặt đè lên bản cũ (hoặc cài mới)**.

## Thay đổi mới nhất (v7.5.0)

- **Dọn hàng chờ thông minh & bán tướng thừa**: thêm hệ thống chấm điểm giữ/bán thống nhất (`_benchKeepPriority`) và bước dọn sau khi xếp sân (`_cleanupBenchAfterDeploy`); bán sạch bản sao dư `raw == 4` của tướng 2★ không phải mục tiêu 3★, tướng 2★ bị thay xuống hàng chờ và tướng 1★ lệch bài; chặn mua trùng tướng đã 3★ hoặc 2★ ngoài mục tiêu 3★; tự giải phóng 1 ô hàng chờ khi gặp tướng nâng cấp/gộp sao để chấm dứt tình trạng full 9/9 hàng chờ.
- **Tối ưu hoá lợi tức (Economy & Interest)**: bảo vệ mốc `10/20/30/40/50g` khi mua tướng (chỉ phá mốc cho tướng gộp sao, mục tiêu 3★, thiếu slot sân, Chosen hoặc carry/mốc lớn); chạy bán tướng thừa chốt lợi tức **cuối lượt** (từ Bạc+); hỗ trợ Lõi tăng trần lợi tức (`60–70g`); không mua 4 XP cuối lượt nếu làm tụt bậc lợi tức thừa.
- **Tối ưu hoá trang bị toàn cục & chuyển đồ**: gỡ bỏ giới hạn `cost <= 2` trên Vàng+ để chuyển đồ tự do từ bất kỳ holder cũ nào sang chủ lực 4–5 vàng / 3★ (ưu tiên +38 cho 3★); tháo đồ lệch hệ từ Bạc+ và dùng đúng `removerCount`/`reforgerCount`; thêm thuật toán nhìn trước **2 cặp mảnh** khi túi có 4–8 mảnh tránh để sót mảnh chết; chấm điểm riêng cho Găng Đạo Tặc (`thiefs_gloves`) và cộng thưởng mạnh cho Ấn khớp tộc cốt lõi / mốc Vàng–Kim Cương.
- **Tối ưu hoá tộc/hệ & lên tướng 3★**: ổn định `_pickCoreTraits` theo bàn đấu và độ sâu danh sách tướng mùa, hỗ trợ tộc phụ thứ 3 khi đang kích/sắp kích; tách bias đồ tạm khỏi bước xếp sân (`ignoreTransferableItems`) và chạy lặp 2-swap mở mốc tộc cao; mở khóa mục tiêu 3★ từ 2★ (`raw >= 3`) đúng cửa sổ cấp độ/bài, slow-roll ở 5+ bản, all-in ở 7+ bản (hoặc 6+ có Máy Nhân Bản) và hoàn tất 3★ ngay cả khi tướng nằm ở hàng chờ.
- **Tăng `+2g/vòng` cho bot & tăng tỉ lệ roll tướng cần thiết (tối đa 10%)**: `goldStipendPerRound` tăng `+2` trên toàn bộ 32 bậc độ khó (`4, 5, 5, 6, 6, 7, 8, 9` từ Đồng đến Thách Đấu); bổ sung `luckyChance + focusedChaseChance` tăng tỉ lệ roll tướng thuộc tộc chính / mục tiêu nâng sao cho bot **tối đa 10%** (`2.0% → 10.0%` theo rank, chặn cứng `<= 0.10` trong `ShopManager.rollShop` và chỉ áp dụng trong đúng bậc tiền & bể tướng còn lại). Giữ nguyên **100% shop người chơi**, **0% buff chỉ số combat**, **0% buff PvE** và **0 free reroll**.
