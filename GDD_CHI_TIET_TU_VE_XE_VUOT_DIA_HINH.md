# GAME DESIGN DOCUMENT (GDD — Update 3.1 — Global EN/VI Edition): TỰ VẼ & ĐÓNG XE VƯỢT ĐỊA HÌNH TỬ THẦN (*DRAW & WELD CART SURVIVAL*)

## 1. Vòng Lặp Cốt Lõi & Thuật Toán Giữ Chân (`D1–D28 Retention` & Moments)
- **Thể loại:** Vẽ thiết kế 2D biến thành xe vật lý 3D vượt địa hình phá hủy (*2D-to-3D Draw & Destructible Vehicle Survival*, 1–8 người chơi cùng xưởng).
- **Vòng lặp gây nghiện (`Build -> Launch -> Break/Glide -> Harvest -> Upgrade`):**
  1. **Mục tiêu trực quan ngay trước mắt:** **Cờ Kỷ Lục Cá Nhân 3D (`PersonalBestMarker`)** dựng ngay tại mét xa nhất của chính bạn trên đường đua, kết hợp **Đồng Hồ Speedrun `1,000M` (`BestFinishTimeSec`)** và **Thẻ Tổng Kết Chuyến Đi (`RunSummaryCard`)** tạo động lực tối ưu xe ngay cả sau khi đã phá đảo `1,000M`.
  2. **Tự do sáng tạo dễ tạo clip viral (`Roblox Moments`):** Xe lai máy bay gắn `Cánh Lượn`, xe hút kho báu gắn `Khối Nam Châm`, tia lửa hàn vỡ khối sống động khi va Trục Nghiền & Dung Nham, lưu sẵn **3 Khe Gara** và chia sẻ nhanh bằng **Mã Bản Vẽ `DW1:...`**.
  3. **Động lực quay lại mỗi ngày & hàng tuần:** **Chế Độ Siêu Khó `OVERDRIVE (x1.6 Vít)`**, **Air Combo `x1–x4`**, **Chuỗi Điểm Danh 7 Ngày** (`35 -> 220 Ốc Vít`), **3 Nhiệm Vụ Ngày UTC**, **Thử Thách Tuần Tự Động UTC** (`+200 Ốc Vít`), **8 Thành Tựu Trọn Đời Kỹ Sư**, **Đua Nước Rút Phòng (`Room Sprint`, +50 Vít Top 1)**, **Bình Chọn `👍` Xe Quán Quân Phòng (+15/+5 Vít)**, **Nút Mời Bạn Bè (`PromptGameInvite`)**, **Pháo Hoa 3D ăn mừng `1,000M`**, **Âm Thanh DSP + Nhạc Nền Động (`🎵` & `🔊/🔇`)**, **Sự Kiện Đường Đua Toàn Phòng** mỗi 90 giây, và **Bảng Top 5 Phòng + Bệ Trưng Bày Quán Quân 3D (`♥`) + Bảng Vàng Toàn Cầu Top 10** tại Xưởng Đỉnh Đồi.

## 2. Cơ Chế Chuyển Đổi Bản Vẽ `12 x 7` Sang Xe Vật Lý 3D (`CartBuilderService`)
- **9 Công cụ cọ trực quan (hỗ trợ Hoàn Tác 15 bước, Dịch 4 Hướng, Lật Đầu/Đuôi, Sao Chép Xe Top Phòng, Cảnh Báo Cân Bằng Trọng Tâm `CoM` & Hologram 3D tại `LaunchBay`):**
  1. `Khung Xe (Frame = 1)`: `45 HP` (Gỗ) / `90 HP` (Thép) / `160 HP` (Titan VIP) mỗi khối; vỡ tung kèm tia lửa khi `hp <= 0`.
  2. `Ghế Lái (Seat = 2)`: Tối đa 1 ghế (`VehicleSeat`), gắn `StructuralSpine` động (`CanCollide = false, Massless = true`) & ổn định 3 trục `AlignOrientation (AllAxes)`.
  3. `Bánh Xe (Wheel = 3)`: Hình trụ gắn mô-tơ `HingeConstraint` thật (tối đa 6 cặp bánh).
  4. `Lửa Nitro (Thruster = 4)`: Tối đa 4 ống phóng lực đẩy `VectorForce` + 4 tùy chọn màu lửa `FLAME_SKINS`.
  5. `Cánh Lượn (GliderWing = 5)`: Tối đa 4 cặp cánh khí động học, giảm tốc độ rơi tối đa `45%` (lên `54%` khi có sự kiện `TailwindBoost`), có trần độ cao `Y = 65`.
  6. `Khối Nam Châm (MagnetBlock = 6)`: Tối đa 2 khối, mỗi khối nguyên vẹn cộng `+6 studs` bán kính hút vòng thưởng & `+4 Ốc Vít` gốc.
  7. `Khối Giáp Giảm Chấn (BumperBlock = 7)`: Tối đa 4 khối, máu gấp `2.2x` khung thường (`99 / 198 / 352 HP`) & giảm `55%` sát thương va đập Đá Hộc / Trục Nghiền / Dung Nham, bắn tia lửa ánh kim khi đỡ đòn.
  8. `Khối Lò Xo Nhảy (SpringBlock = 8)`: Tối đa 2 khối, kích hoạt bằng `[E]` / `R1` / nút HUD (hồi chiêu `3.2s`, chỉ nạp trên mặt đường) tạo xung bật nhảy `48–58 studs/s` kèm đẩy tiến nhẹ né Đá Hộc, Trục Nghiền, khe vực & phối hợp bay xa cùng `Cánh Lượn`.
  9. `Cục Tẩy (Empty = 0)`.
- **5 Quần Xã Địa Hình (`0M -> 1,000M` | `3,000 Studs` | Chuyển đổi ánh sáng & khí quyển 5 Khu trên Client):**
  1. `0M – 200M`: Dốc Phóng Đỉnh Đồi & 5 Gờ Giảm Tốc.
  2. `200M – 400M`: 3 Nhịp Cầu Gãy Vực Sâu (Đệm Tăng Tốc Neon `84 studs/s`, dốc phóng `19°`, khe vực `18 studs`, 3 Vòng Hào Quang `+18 Ốc Vít`).
  3. `400M – 600M`: Bãi Đá Hộc, 4 Trục Nghiền Xoay & **Đường Tắt Hẻm Núi Băng Giá (`IceShortcutDeck`, ma sát thấp `0.08`, Đệm Băng `94 studs/s`, 2 Tinh Thể Băng, 2 Cổng Kho Báu `+35` & `+45 Ốc Vít`)**.
  4. `600M – 800M`: 5 Dải Dung Nham Nóng Chảy, 2 Cổng Thưởng Làn Hẹp (`+18 Ốc Vít`) & **Tuyến Bay Dung Nham làn giữa (`ObsidianLaunchRamp` + 2 `AirBoostGates` đẩy `114 studs/s`, hồi `+35%` Nitro & `+20 Ốc Vít`/cổng)**.
  5. `800M – 1,000M`: Đại Lộ Nước Rút & Đài Vinh Quang (`+250 Ốc Vít Vàng`).

## 3. Kinh Tế F2P (`Ốc Vít Vàng`), Giftcode & Monetization
- **Nâng cấp F2P bằng Ốc Vít Vàng:** `Khung Thép Gia Cường 90 HP` (`160`), `Bình Mực Lớn 24 Khối` (`200`), `Động Cơ Phản Lực Cấp 2 +35% Nitro` (`250`), `Mở Rộng Gara Khe 4` (`450`).
- **Màu Lửa Nitro F2P (`FLAME_SKINS`):** `ClassicOrange` (Miễn phí), `PlasmaBlue` (`180`), `VoidPurple` (`340`), `EmeraldJet` (`520`).
- **Sơn Khung Xe F2P (`PAINT_THEMES`):** `DefaultMaterial` (Miễn phí), `CyberCyan` (`220`), `CrimsonRacer` (`380`), `ObsidianNeon` (`620`), `SolarGold` (`850`), `PlasmaEmerald` (`980`) — giữ nguyên HP & vật liệu Gỗ/Thép/Titan, đồng bộ Hologram 3D & Damage Visuals.
- **Giftcode tích hợp sẵn (1 lần/tài khoản):** `DRAW1000` (`+120`), `TITANCART` (`+90`), `ICE100` (`+100`), `TURBO25` (`+100`), `SPRING28` (`+110`), `FRONT30` (`+150`), `GLOBAL31` (`+120`).
- **3 Gamepasses:** `TitaniumBlueprintVIP` (`160 HP + 36 Khối + Khe 4 + Tên Vàng`, `149 R$`), `DoubleBoltsPass` (`x2 Ốc Vít Vàng`, `129 R$`), `MonsterWheelsPass` (`Bánh Xe Địa Hình Khổng Lồ`, `99 R$`).
- **3 Developer Products:** `MidRunFullRepairNitro` (`29 R$`), `SuperRocketWarp +150M` (`39 R$`), `BoltPack300` (`89 R$`).

## 4. Kiến Trúc Kỹ Thuật & Kiểm Định Chất Lượng (Update 3.1)
- **12 Module Luau `--!strict` (gồm `Localization.luau` song ngữ tự động EN/VI + chuyển `VI ↔ EN` 1 chạm) & 18 `RemoteEvents`** ánh xạ chuẩn qua `default.project.json`, đồng bộ 1 chạm bằng `python tools/build_release.py` (`sourcemap.json`, `.rbxlx`, `.rbxmx`, `verify_project.py`, `selftest_game.py`, `selene src`) và chuyển phát hành `LIVE` 1 chạm bằng `python tools/switch_live.py`.
- **Chống phá đám, Đua Nhóm & Bảo Mật Server-Authoritative:** `PhysicsService` `"PlayerCarts"` (không va chạm giữa các xe) kết hợp **Đua Nước Rút Phòng (`Room Sprint`)**, **Lật Xe Nhanh `[G]/L1`** (`5s` cooldown, khóa X/Z & chống lật giữa vực), **Hút Gió Đua Nhóm (`Slipstream Drafting`)** đẩy tốc & sạc Nitro `x1.4` khi bám đuôi `8..38 studs`, hỗ trợ **Tay Cầm Console**, `SetNetworkOwner` theo sự kiện `Occupant`, Anti-Speedhack `235 studs/s` giữ làn `X/Y`, lưu DataStore bất đồng bộ không chặn `Heartbeat`, lọc chống DoS `MAX_RAW_PAYLOAD_ENTRIES = 96`, `ProcessReceipt` idempotent lưu trong `DataStore`, và đo phễu tân thủ 4 bước + dòng kinh tế qua `AnalyticsService`.
