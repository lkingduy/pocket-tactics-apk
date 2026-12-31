# Pocket Tactics v7.6.0

Game cờ nhân phẩm phong cách **Đấu Trường Chân Lý (TFT / TFT Mobile)** 19 mùa, chạy **100% offline**, hỗ trợ cảm ứng và tay cầm Android.

## Tải file APK mới nhất (v7.6.0)

Tải trực tiếp file [`releases/pocket-tactics-v7.6.0.apk`](https://github.com/lkingduy/pocket-tactics-apk/raw/main/releases/pocket-tactics-v7.6.0.apk) (phiên bản `v7.6.0`, `87.1 MiB` / `91.3 MB`).

> Mở link trên bằng trình duyệt điện thoại / máy chơi game Android → tải về → **Cài đặt đè lên bản cũ (hoặc cài mới)**.

## Thay đổi mới nhất (v7.6.0)

- **Dồn đồ 3/3 toàn bàn cho tất cả các rank (Đồng V → Thách Đấu)**: tái phân phối toàn bộ trang bị (cả đồ trên bàn, hàng chờ, mảnh lẻ và đồ hoàn chỉnh) để dồn đủ **3/3 BIS** cho Carry chính và Tank chính trước khi chia sang Carry/Tank phụ, chấm dứt tình trạng rải 1–2 món lên 6–7 tướng. Đồng thời sửa lỗi danh sách `itemIds` bất biến khi tháo đồ ở một số trường hợp.
- **Chuẩn hóa phân loại 6 vai trò tướng (19 mùa)**: bổ sung vai trò `hybridAs` cho xạ thủ có kỹ năng phép (như `Jinx`, `Tristana`, `Ashe`, `Lucian`...) để lắp chuẩn đồ Tốc đánh/Đa dụng (`Guinsoo`, `Diệt Khổng Lồ`, `Bùa Đỏ`...) thay vì Mũ Phù Thủy/Bùa Xanh; mở rộng 4 tập tộc/hệ cho đủ 19 mùa và nhận diện tank theo kỹ năng (`Braum`, `Blitzcrank`, `Shen`, `Gnar`...); sửa lỗi chặn nhầm `Huyết Kiếm`/`Quyền Năng` trên đấu sĩ phép (`meleeAp`); cân lại ưu tiên cầm đồ để tướng 4–5 vàng 2★ không bị tướng 1 vàng 3★ hay 1★ phụ cướp đồ.
- **Bộ giải ghép mảnh đồ toàn cục, Ấn/Vương Miện & Búa Rèn**: thay vòng lặp tham lam bằng bộ giải đa cặp **bounded DFS** mô phỏng chính xác số ô trống trên từng tướng và tránh trùng hiệu ứng (`IE + JG`, `2x Sunfire`, `Blue + Shojin`...); giữ Vương Miện Chiến Thuật & Ấn ưu tiên gắn lên tướng phụ thay vì chiếm ô sát thương của Carry chính; kích hoạt lại Búa Rèn (`ShopManager.reforgeBagItem`) để rèn lại đồ hoàn chỉnh/Ấn thừa sai bài trong túi.
- **Tối ưu Tộc/Hệ chống "lẩu thập cẩm" trên mọi rank**: vá bug `activeTraitIds` (trước đây tính cả tộc chưa kích hoạt), mở định hướng cặp 2 tộc/hệ lõi cho cả rank Đồng/Bạc, thêm **Ma trận Liên kết Tộc/Hệ** (ưu tiên tướng cầu nối + tuyến đầu + carry cuối trận), nâng điểm mốc Bạc/Vàng/Kim Cương, phạt tướng mồ côi (0 tộc kích hoạt) và mốc thừa, đồng thời mở tìm kiếm 2-swap cho mọi rank.
- **Vòng Đi Chợ (Carousel), Kho Vũ Khí (Armory) & Lõi Nâng Cấp**: truyền `playersById` vào `CarouselEngine` và chia slot còn lại theo thứ tự **thấp máu chọn trước** bằng điểm `BotAI.scoreCarouselSlot` thay vì ngẫu nhiên; mở chọn Armory thông minh cho cả rank Đồng và tự động xếp sân/lắp đồ ngay sau khi nhận Lõi/Armory (`BotAI.refreshBoardAndItems`). Giữ nguyên công bằng **0% buff chỉ số combat/PvE, 0 free reroll, roll boost <= 10%**.
