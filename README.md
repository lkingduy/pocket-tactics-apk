# Pocket Tactics v7.8.0

Game cờ nhân phẩm phong cách **Đấu Trường Chân Lý (TFT / TFT Mobile)** 19 mùa, chạy **100% offline**, hỗ trợ cảm ứng và tay cầm Android.

## Tải file APK mới nhất (v7.8.0)

Tải trực tiếp file [`releases/pocket-tactics-v7.8.0.apk`](https://github.com/lkingduy/pocket-tactics-apk/raw/main/releases/pocket-tactics-v7.8.0.apk) (phiên bản `v7.8.0`, `87.9 MiB` / `92.1 MB`).

> Mở link trên bằng trình duyệt điện thoại / máy chơi game Android → tải về → **Cài đặt đè lên bản cũ (hoặc cài mới)**.

## Thay đổi mới nhất (v7.8.0)

- **Rà soát & hoàn thiện công thức Xẻng Vàng + Chảo Vàng trên cả 19 mùa**: chuẩn hóa đủ **16 ấn độc lập không trùng lặp mỗi mùa** (8 Xẻng + 8 Chảo, loại bỏ hoàn toàn tộc đơn 1 tướng), đặt lại công thức **Mùa 4.5** chính xác (`Xẻng + Gậy = Ấn Long Tộc`, `Kiếm = Chiến Thần`, `Cung = Song Đấu`, `Nước Mắt = Pháp Sư`, `Giáp = Tiên Phong`, `Áo Choàng = Thần Rừng`, `Đai = Chiến Tướng`, `Găng = Sát Thủ`, cùng 8 ấn Chảo Vàng riêng biệt). Bổ sung cơ chế **ấn không ghép được (`emblem_trait_*`)** qua **Sách Chọn Ấn**, vẫn được tính đầy đủ vào mốc tộc/hệ trong giao tranh.
- **Mở rộng trọn bộ kho trang bị, vật phẩm tiêu thụ & 43 icon mới (tổng 185 trang bị)**:
  - **36/36 Đồ Ánh Sáng** (+18 món mới), **22 Tạo Tác Ornn** (+8 món mới gồm Đại Bác Liên Thanh, Đao Tím, Kiếm Tai Ương, Xương Cá, Đá Hắc Ám, Mề Đay Nội Lực, Băng Giáp Vĩnh Cửu, Tuyệt Vọng Vô Tận), **12 Đồ Hỗ Trợ** (+4 món mới).
  - Bổ sung trọn bộ trang bị theo mùa: **9/9 Kim Long** (Mùa 7.5), **7/7 Công Nghệ Ngoại Lai** (Mùa 14) và **6/6 Hóa Kỹ Zaun** (Mùa 9.5).
  - Thêm 3 vật phẩm tiêu thụ mới: **Máy Nhân Bản Cỡ Nhỏ** (sao chép tướng 1–3 vàng), **Sách Chọn Ấn** (mở kho chọn 1 trong 4 ấn) và **Nâng Cấp Tuyệt Tác** (nâng 1 trang bị lớn cơ bản thành đúng phiên bản Ánh Sáng tương ứng).
  - Vẽ mới **43 icon 64×64 độc nhất** (`0` trùng lặp) và sửa **Búa Rèn** giữ nguyên bậc đồ (Ánh Sáng → Ánh Sáng, Tạo Tác → Tạo Tác, Hỗ Trợ → Hỗ Trợ, Ấn → Ấn, Mùa → Mùa).
- **Cân bằng Mùa 4.5 & toàn bộ 19 mùa**:
  - Sửa lỗi double-dip chỉ số Long Tộc và chuyển về đúng cơ chế **Chúc Phúc Long Tộc** (chỉ **1 / 3 / 6** đồng minh Long Tộc được ban Hồn Rồng tăng tốc đánh, SMPT & Lửa Rồng, và tự động truyền chúc phúc cho đồng minh gần nhất khi bị hạ gục).
  - Xóa double-dip phẳng trên Song Đấu / Thiện Xạ / Thần Thánh / Đại Sư / Long Tộc; sửa kỹ năng & chỉ số **Tristana** (chuyển về `empowerBuff`), **Katarina** (650 HP, 45/90 năng lượng), **Garen**, **Nidalee** (ném lao tầm xa theo khoảng cách), **Olaf**, **Kayle**, **Sivir**; khắc phục **12 tộc/hệ bị tụt chỉ số** ở mốc cao trên 19 mùa (bao gồm Thợ Săn Mùa 18, Tiên Phong, Hộ Vệ, Bí Ẩn...) và hồi phục chỉ số cho Chiến Tướng / Tiên Phong / Sát Thủ / Nhẫn Giả.
- **Sửa lỗi choáng quá nhiều & tối ưu nhịp độ giao tranh**:
  - Sửa lỗi `knockupSlam` tự hất tung trên **23 tướng không có CC** và cắt giảm CC quá tay trên **86 tướng 1–3 vàng**.
  - Sửa `spinWhirlwind` chỉ làm choáng **1 lần mỗi lần tung chiêu**, thêm **0.55 giây miễn khống chế** sau khi hết choáng và trần choáng đơn tối đa **3.0 giây** (giảm `starCcMult` 3★ tránh choáng dây chuyền).
  - Bỏ làm chậm trùng lặp của **Đại Sư**, sửa lỗi Sát Thủ kẹt nhảy khi ô đối diện bị chiếm, tối ưu nhịp đánh/di chuyển/khóa năng lượng/hit-stop, và bật chế độ mô phỏng nền **`headless`** cho toàn bộ các trận AI nền để hết cảm giác khựng/chậm.
- **Nâng cấp AI Bot xếp vị trí thông minh theo bậc rank (Vàng → Thách Đấu)**: tự động né góc chủ lực đối phương, kê tanker bọc lót chống Sát Thủ (Vàng+), đặt mồi góc chống Kéo và tản đội hình tránh AoE (Bạch Kim+), và chủ động xếp Tank/Sát Thủ/Áo Choàng Tĩnh Lặng/Phong Kiếm đối đầu trực diện chủ lực đối thủ (Kim Cương+). Đồng thời AI Bot biết sử dụng thông minh **Máy Nhân Bản Cỡ Nhỏ**, **Sách Chọn Ấn** và **Nâng Cấp Tuyệt Tác** mà không làm nghẽn hàng chờ.
