# CHECKLIST PLAYTEST & XUẤT BẢN ROBLOX STUDIO (DRAW & WELD CART SURVIVAL — Update 3.1 Global EN/VI Edition)

Danh sách kiểm thử thực chiến trong **10 phút** với **`Draw_Weld_Cart_Survival_MVP.rbxlx`** trước khi bấm xuất bản `LIVE` trên Roblox Creator Hub.

## 1. Kiểm Thử Chế Tạo & Giao Diện (PC + Giả Lập Mobile `Device Emulator`)
- [ ] Mở **`Draw_Weld_Cart_Survival_MVP.rbxlx`**, nhấn **`Play (F5)`** và xác nhận **0 lỗi đỏ** trong cửa sổ `Output`.
- [ ] Bấm nút **`VI / EN`** góc phải thanh trên cùng: xác nhận toàn bộ HUD, Bảng Vẽ, Mẹo nhanh `?`, Gara, Cửa hàng Nâng Cấp, Cờ Kỷ Lục, Bóng Ma Speedrun, Huy Hiệu trên đầu & Banner thông báo từ Server chuyển mượt giữa Tiếng Việt và Tiếng Anh mà không cần tải lại phòng.
- [ ] Vẽ xe bằng chuột / vuốt 1 ngón trên **Device Emulator (iPhone / Android)**: kiểm tra chiều cao nút cảm ứng mới (`brushBar 36px`, `driveSkillRow 30px`, hàng phóng `44px`, không chồng chữ hay đè phím lái Mobile), 9 cọ vẽ (gồm `8. LòXo ⬆`), **4 mẫu F2P (`Tân Thủ`, `Tên Lửa`, `Tàu Lượn`, `Lò Xo`)**, nút **`🎵` tắt/bật riêng Nhạc Nền Động**, nút **`🔊/🔇` tắt/bật toàn bộ âm thanh**, nút `👥` Mời Bạn Bè, nút `👍Top` Bình Chọn Quán Quân, nút **`🔥 OD x1.6`** bật/tắt Overdrive và Hologram 3D trên `LaunchBay`.
- [ ] Kiểm tra **Cảnh Quan 3D & Chi Tiết Xe**: Cổng Vòm Xưởng + 2 Tháp Đèn Pha + ánh nắng `SunRays`, Mâm La-zăng + Nan Hoa quay theo lốp, Nòng đốt Nitro đổi màu theo Flame Skin, Cản gai vàng trên Giáp mũi, Khung chống lật ghế lái (đỏ rực khi bật Overdrive!).
- [ ] Lưu vào `Khe 1..3`, kiểm tra `Khe 4 🔒` mở khóa sau khi mua `Mở Rộng Gara Khe 4` (450 Vít) hoặc VIP, kiểm tra xuất/nhập mã `DW1:...`, bấm `[R]` / `[B]` khi Thẻ Tổng Kết đang mở để xác nhận Thẻ Tổng Kết trượt/ẩn mượt và không kẹt focus ô nhập.

## 2. Kiểm Thử Vật Lý 5 Khu Địa Hình (`0M -> 1,000M`), Overdrive & Air Combo
- [ ] **0M–200M (Khu 1)**: Xe lao dốc qua vách đá & cây thông, nghe **Nhạc Nền Động + Động Cơ/Gió DSP** biến thiên mượt theo tốc độ; thử **`[E]` / `R1` Lò Xo Nhảy** (cooldown 3.2s) và **`[G]` / `L1` Lật Xe Nhanh** (cooldown 5s, bị chặn khi rơi vực `Y < -1.5`).
- [ ] **200M–400M (Khu 2)**: Lao qua Cổng Mốc `200M` (`SurfaceGui` không chồng chữ), trụ cầu treo & dây cáp, ăn liên tiếp 3 `SkyBoltRings` để kích **Air Combo `x2 -> x3`** (chuông cao dần + thưởng tăng `+25%`/bậc!).
- [ ] **400M–600M (Khu 3)**:
  - Đi đường chính: kiểm tra khối trúng đá/trục đổi màu cháy sẫm -> `< 50%` HP bốc khói mỏng -> vỡ tung tia lửa không kẹt dưới bánh xe.
  - Rẽ sát **lề phải** lên **Đường Tắt Băng Giá**: kiểm tra tia băng `IceSkidFX` bắn sát bánh xe và ăn 2 Cổng Kho Báu Băng (`+35` & `+45 Vít`).
- [ ] **600M–800M (Khu 4)** & **800M–1,000M (Khu 5)**: Kiểm tra **Đèn Pha Trước** & **Bụi/Tàn Lửa Bánh Xe 5 Khu (`WheelDustFX`)**, phi lên **Dốc Obsidian làn giữa** xuyên **2 `AirBoostGates`** (`+35% Nitro`, `+20 Vít`/cổng), vượt **Cờ Kỷ Lục Cá Nhân 3D**, cán đích `1,000M` (pháo hoa 3D, cập nhật `BestFinishTimeSec` & Huy Hiệu `[⚡XX.Xs]`), sau đó phóng lượt tiếp theo để thấy **Xe Bóng Ma Speedrun (`PersonalBestGhost`)** chạy song song!
- [ ] Thử bấm **`[Space]` nhảy khỏi xe** & **Reset Character**: xác nhận xe lập tức ngắt ga/Nitro và tự thu hồi trả Ốc Vít khi hồi sinh tại Xưởng.

## 3. Kiểm Thử Kinh Tế, Multiplayer (2-Player Local Server) & Chuyển `LIVE`
- [ ] Mở **`NÂNG CẤP`**: nhận Điểm Danh 7 Ngày, nhập Giftcode `GLOBAL31` (`+120 Vít`), `FRONT30` (`+150 Vít`), `SPRING28` (`+110 Vít`) & `DRAW1000` (`+120 Vít`), mua `Mở Rộng Gara Khe 4` / `Sơn Hoàng Kim Mặt Trời` / `Sơn Lục Bảo Plasma`, bật **`🔥 OD x1.6`** chạy vượt `500M` xác nhận thưởng `x1.6` & mở Thành Tựu `OverdriveSurvivor`.
- [ ] Chạy **Test -> 2 Players Local Server**: 2 xe cùng phóng xuống dốc **không đâm kẹt nhau** (`PlayerCarts`), bấm **`👍Top`** tặng lượt thích cho Quán Quân (xác nhận chủ xe nhận `+15 Vít`, người vote nhận `+5 Vít`, bảng `ChampionPedestal` hiện `♥1`), đợi **Đua Nước Rút Phòng (`Room Sprint`)** đếm ngược `15s` -> xuất phát cùng lúc kích **Hút Gió** -> xác nhận Top 1 nhận `+50 Vít`, kiểm tra Vòm Cúp Hoàng Kim đứng thẳng tại `1,000M` & Bảng Toàn Cầu luân phiên 15s.
- [ ] Tải lên Roblox Creator Hub bộ ảnh trang Experience có sẵn: **Game Icon 1:1** (`assets/game_icon.jpg`) và **Ảnh Bìa 16:9** (`assets/game_thumbnail.jpg`).
- [ ] Khi đã tạo đủ 3 Gamepasses & 3 Developer Products trên Roblox Creator Hub, chạy 1 lệnh chuyển `LIVE`:
  ```powershell
  python tools/switch_live.py --vip <ID> --double <ID> --wheels <ID> --repair <ID> --warp <ID> --bolts <ID>
  ```
- [ ] Xác nhận đầu ra có `[INFO] Monetization Mode: LIVE_READY (configured IDs: 6/6)` và `[RELEASE BUILD PASSED]`, rồi `Publish to Roblox` & bật `Enable Studio Access to API Services` nếu cần test DataStore.
