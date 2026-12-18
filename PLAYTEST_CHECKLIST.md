# CHECKLIST PLAYTEST & XUẤT BẢN ROBLOX STUDIO (DRAW & WELD CART SURVIVAL — Update 2.7)

Danh sách kiểm thử thực chiến trong **10 phút** với **`Draw_Weld_Cart_Survival_MVP.rbxlx`** trước khi bấm xuất bản `LIVE` trên Roblox Creator Hub.

## 1. Kiểm Thử Chế Tạo & Giao Diện (PC + Giả Lập Mobile `Device Emulator`)
- [ ] Mở **`Draw_Weld_Cart_Survival_MVP.rbxlx`**, nhấn **`Play (F5)`** và xác nhận **0 lỗi đỏ** trong cửa sổ `Output`.
- [ ] Vẽ xe bằng chuột / vuốt 1 ngón trên **Device Emulator (iPhone / Android)**: kiểm tra tiếng vẽ êm tai, nút `🔊/🔇` tắt/bật âm, nút `?` mở Mẹo Chế Tạo, Hologram 3D hiện ngay trên `LaunchBay`.
- [ ] Thử các công cụ Pro: `Tân Thủ`, `Tên Lửa` (2 giáp mũi `◆`, thử dời `GHẾ` khi đang đầy `18/18` khối), `Tàu Lượn` (`▲` + `Ω`), dịch khung `◀ ▶ ▲ ▼`, lật `⇄`, `Hoàn Tác (Ctrl+Z)`, nút **`👻` Bật/Tắt Xe Bóng Ma**, vẽ thử khung thấp hơn bánh (`⚠ Cạ Gầm!`), 2 bánh sát cột (`⚠ Trục Bánh Hẹp!`), hoặc dồn khối về 1 đầu (`⚠ Lệch Đầu! / Lệch Đuôi!`).
- [ ] Lưu vào `Khe 1..3`, bấm `Xuất` -> dán lại bấm `Nhập` mã `DW1:...`, xác nhận không bị kẹt phím khi đóng modal.

## 2. Kiểm Thử Vật Lý 5 Khu Địa Hình (`0M -> 1,000M`)
- [ ] **0M–200M (Khu 1)**: Xe lao dốc phóng mượt, không cạ gầm, đồng hồ tốc độ đổi màu (`Speedometer Glow`).
- [ ] **200M–400M (Khu 2)**: Đạp Đệm Tăng Tốc Neon (`BoostWaveFX` + lóe sáng động), xe F2P qua khe vực mượt, giữ `[F]` Nitro bay ăn 3 `SkyBoltRings` (`+18 Vít`).
- [ ] **400M–600M (Khu 3)**:
  - Đi đường chính: kiểm tra khối trúng đá/trục đổi màu cháy sẫm -> `< 50%` HP bốc khói mỏng -> vỡ tung tia lửa không kẹt dưới bánh xe.
  - Rẽ sát **lề phải** lên **Đường Tắt Băng Giá**: kiểm tra tia băng `IceSkidFX` bắn sát bánh xe và ăn 2 Cổng Kho Báu Băng (`+35` & `+45 Vít`).
- [ ] **600M–800M (Khu 4)** & **800M–1,000M (Khu 5)**: Kiểm tra **Đèn Pha Trước** & **Bụi/Tàn Lửa Bánh Xe 5 Khu (`WheelDustFX`)**, phi lên **Dốc Obsidian làn giữa** xuyên **2 `AirBoostGates`** (`+35% Nitro`, `+20 Vít`/cổng), vượt **Cờ Kỷ Lục Cá Nhân 3D**, cán đích `1,000M` (pháo hoa 3D, cập nhật `BestFinishTimeSec` & Huy Hiệu `[⚡XX.Xs]`), sau đó phóng lượt tiếp theo để thấy **Xe Bóng Ma Speedrun (`PersonalBestGhost`)** chạy song song!
- [ ] Thử bấm **`[Space]` nhảy khỏi xe** & **Reset Character**: xác nhận xe lập tức ngắt ga/Nitro và tự thu hồi trả Ốc Vít khi hồi sinh tại Xưởng.

## 3. Kiểm Thử Kinh Tế, Multiplayer (2-Player Local Server) & Chuyển `LIVE`
- [ ] Mở **`NÂNG CẤP`**: nhận Điểm Danh 7 Ngày, nhập Giftcode `TURBO25` (`+100 Vít`) & `DRAW1000` (`+120 Vít`), mua Khung Thép / Màu Lửa Nitro / **Sơn Khung Xe (`PAINT_THEMES`)** và xác nhận màu khung + Hologram đổi tức thì.
- [ ] Chạy **Test -> 2 Players Local Server**: 2 xe cùng phóng xuống dốc **không đâm kẹt nhau** (`PlayerCarts`), bám đuôi `8..38 studs` để kích **Hút Gió (`HÚT GIÓ!`, tia gió `SlipstreamFX` & FOV tăng nhẹ)**, kiểm tra **Bệ Trưng Bày Xe Quán Quân 3D (`ChampionPedestal`)** dựng đúng xe & màu sơn của Top 1 phòng, thử nút `Top Xe` sao chép bản vẽ của người chơi kia, kiểm tra Bảng Top 5 Phòng & Bảng Toàn Cầu luân phiên 15s.
- [ ] Khi đã tạo đủ 3 Gamepasses & 3 Developer Products trên Roblox Creator Hub, chạy 1 lệnh chuyển `LIVE`:
  ```powershell
  python tools/switch_live.py --vip <ID> --double <ID> --wheels <ID> --repair <ID> --warp <ID> --bolts <ID>
  ```
- [ ] Xác nhận đầu ra có `[INFO] Monetization Mode: LIVE_READY (configured IDs: 6/6)` và `[RELEASE BUILD PASSED]`, rồi `Publish to Roblox` & bật `Enable Studio Access to API Services` nếu cần test DataStore.
