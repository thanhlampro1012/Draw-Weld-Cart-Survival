# DRAW & WELD CART SURVIVAL — TỰ VẼ & ĐÓNG XE VƯỢT ĐỊA HÌNH TỬ THẦN (Update 2.7)

![Draw & Weld Cart Survival Cover](assets/game_thumbnail.jpg)

Dự án Roblox Luau `--!strict` hoàn chỉnh kết hợp hai nhánh tăng trưởng mạnh: **Drawing / Vẽ Để Chơi** và **Sandbox Building / Đóng Xe Vật Lý 3D** (1–8 kỹ sư cùng xưởng).

## Kiến Trúc & Tính Năng Chính (Update 2.7)
- **Bảng Vẽ Xe 2D -> 3D (`12 x 7`, 8 Cọ Vẽ)**: `Khung Xe` (`Wood 45 HP / Iron 90 HP / Titanium 160 HP`, hỗ trợ **4 Sơn Khung Xe `PAINT_THEMES`** mở khóa bằng Ốc Vít Vàng đồng bộ trực tiếp lên Bảng Vẽ & Hologram 3D), `Ghế Lái` (cho phép dời vị trí ngay cả khi đầy mực), `Bánh Xe` (`HingeConstraint`, tối đa 6, tự cảnh báo **`Cạ Gầm!`**, **`Trục Bánh Hẹp!`** & **Cân Bằng Trọng Tâm `Lệch Đầu! / Lệch Đuôi!`**), `Lửa Nitro` (tối đa 4, hỗ trợ 4 màu lửa `FLAME_SKINS`), `Cánh Lượn Khí Động Học` (tối đa 4, giảm rơi tối đa 45% có trần độ cao), `Khối Nam Châm` (tối đa 2, tăng `+6 studs` bán kính hút & `+4 Ốc Vít` gốc mỗi vòng), **`Khối Giáp Giảm Chấn` (`BumperBlock = 7`, tối đa 4, máu `2.2x` & giảm `55%` sát thương va đập)**, và `Cục Tẩy`. Mọi khối vỡ đều hiển thị **trạng thái hư hỏng theo % HP** (cháy sẫm + khói mỏng khi `< 50%` HP, hồi phục nguyên bản + tia hàn xanh ngọc khi kích hoạt Hàn Xe).
- **Tiện Ích Chế Tạo Pro & Xã Hội**: 3 mẫu F2P có sẵn (`Tân Thủ`, `Tên Lửa` có giáp mũi, `Tàu Lượn` có Cánh + Nam Châm), **Nút `Top Xe` Sao Chép Bản Vẽ Kỹ Sư Top 1 Phòng** (tự kẹp theo hạn mức khối & giữ trọn linh kiện cốt lõi), **Bệ Trưng Bày Xe Quán Quân Phòng 3D (`ChampionPedestal`)** ngay tại Xưởng Đỉnh Đồi, **Nút Bật/Tắt Xe Bóng Ma (`👻`)**, **Cửa sổ Mẹo Chế Tạo 1 Chạm (`?`)**, Vuốt vẽ cảm ứng 1 ngón tay Mobile, **Âm Thanh Phản Hồi Xưởng** (`🔊/🔇`), **Dịch Khung 4 Hướng (`◀ ▶ ▲ ▼`)**, **Lật Ngược Đầu/Đuôi (`⇄`)**, **Hoàn Tác 15 bước** (`Ctrl+Z`), **Gara 3 Khe** (`BlueprintSlots 1..3`), **Mã Chia Sẻ (`DW1:...`)**, và **Hologram 3D** tại `LaunchBay`.
- **Thung Lũng 5 Khu Địa Hình `1,000M` (`3,000 Studs`)**:
  1. `0M – 200M`: Dốc Phóng Đỉnh Đồi & 5 Gờ Giảm Tốc.
  2. `200M – 400M`: 3 Nhịp Cầu Gãy Vực Sâu (Đệm Tăng Tốc Neon `84 studs/s`, dốc phóng `19°`, 3 Vòng Hào Quang Trên Không `+18 Ốc Vít`).
  3. `400M – 600M`: Bãi Đá Hộc, 4 Trục Nghiền Xoay & **Đường Tắt Hẻm Núi Băng Giá (`IceShortcutDeck`)** kèm Đệm Tăng Tốc Băng (`94 studs/s`), hiệu ứng tia tinh thể băng trượt tốc độ cao (`IceSkidFX`), Tinh Thể Băng và 2 Cổng Kho Báu Băng (`+35` & `+45 Ốc Vít`).
  4. `600M – 800M`: 5 Dải Dung Nham Nóng Chảy, 2 Cổng Thưởng Làn Hẹp & **Tuyến Bay Dung Nham làn giữa (`ObsidianLaunchRamp` + 2 `AirBoostGates` đẩy tốc `114 studs/s`, hồi `+35%` Nitro & `+20 Ốc Vít`/cổng)**.
  5. `800M – 1,000M`: Đại Lộ Nước Rút & Đài Vinh Quang (`+250 Ốc Vít Vàng`).
- **Tương Tác Đường Đua & Giữ Chân Dài Hạn (D1–D28 Retention)**:
  - **Cờ Kỷ Lục Cá Nhân 3D (`PersonalBestMarker`)** + **Xe Bóng Ma Speedrun cục bộ (`PersonalBestGhost`)** ghi lại chính xác quỹ đạo phá đảo `1,000M` nhanh nhất (kèm chênh lệch `+XM/-XM`) + **Đồng Hồ Speedrun `1,000M` (`BestFinishTimeSec`)** & **Thẻ Tổng Kết Chuyến Đi (`RunSummaryCard`)**.
  - **Sự Kiện Đường Đua Toàn Phòng** luân phiên 30s mỗi 90s (`DoubleSkyRings`, `TailwindBoost`, `OverchargeNitro`).
  - **Môi Trường & Khí Quyển 5 Quần Xã** chuyển đổi mượt mà + **Đèn Pha Trước (`FrontHeadlight`) & Bụi/Tàn Lửa Bánh Xe 5 Quần Xã (`WheelDustFX`)** + rung chấn khi vỡ khối xe + **Hiệu Ứng Ánh Sáng Tăng Tốc / Cán Đích `1,000M`** (`SpeedWindFX.client.luau`), sóng tia sáng `BoostWaveFX` trên Đệm Tăng Tốc, **Huy Hiệu Speedrun 3D `[⚡XX.Xs]`** trên đầu nhân vật, **Speedometer Glow** đổi màu theo tốc độ, cảnh báo Nitro thấp và **4 Cảnh Báo Địa Hình Sắp Tới** (`200M / 400M / 600M / 800M`).
  - **Bảng Top 5 Phòng (kèm cột Speedrun `1,000M`)** + **Bảng Vàng Toàn Cầu Top 10** (`OrderedDataStore` luân phiên 15s giữa **Top 10 Xa Nhất M** & **Top 10 Speedrun `1,000M`**), **Pháo Hoa 3D ăn mừng `1,000M`**, **Hút Gió Đua Nhóm (`Slipstream Drafting`)** đẩy tốc & sạc Nitro `x1.4` khi bám đuôi `8..38 studs` sau xe đối thủ, **Thử Thách Tuần Tự Động UTC** (`+200 Ốc Vít`), **6 Thành Tựu Trọn Đời**, **Nhiệm Vụ Ngày UTC**, **Chuỗi Điểm Danh 7 Ngày** (`35..220 Ốc Vít`), **Giftcode** (`DRAW1000`, `TITANCART`, `ICE100`, `TURBO25`), và phễu đo lường `AnalyticsService`.
- **Bảo Mật & Vật Lý Server-Authoritative**: Nhóm va chạm `PhysicsService` `"PlayerCarts"` (xe không đâm kẹt nhau nhưng vẫn va chạm 100% với đường và chướng ngại vật), `SetNetworkOwner` theo sự kiện `Occupant`, Anti-Speedhack `235 studs/s`, lưu bất đồng bộ không chặn `Heartbeat`, lọc chống DoS (`MAX_RAW_PAYLOAD_ENTRIES = 96`) & hồi chiêu va đập `0.45s/khối`.

## Cách Mở, Build & Chơi Thử
1. Mở thư mục **`Game_08_Draw_Weld_Cart_Survival`** trong **Antigravity IDE**.
2. Chạy lệnh build & kiểm định 1 chạm trong Terminal:
   ```powershell
   python tools/build_release.py
   ```
   *(Tự động chạy `rojo sourcemap`, build `Draw_Weld_Cart_Survival_MVP.rbxlx`, tạo lại `Draw_Weld_Cart_Survival_Package.rbxmx`, chạy `tools/verify_project.py`, `tools/selftest_game.py` và `selene src`.)*
3. Mở **`Draw_Weld_Cart_Survival_MVP.rbxlx`** trong **Roblox Studio** (hoặc kết nối `rojo serve default.project.json`) và nhấn **`Play (F5)`**:
   - Bấm **`PHÓNG XE NGAY!`** hoặc tự vẽ xe trên bảng `12 x 7` (phím `[B]` mở/đóng bảng vẽ, `[Ctrl+Z]` hoàn tác).
   - Lái bằng `W/A/S/D`, giữ **`[F]`** đốt Nitro, bấm **`[R]`** về xưởng thu hoạch **Ốc Vít Vàng** và nâng cấp tại **`NÂNG CẤP`**.
4. Làm theo danh sách kiểm thử 10 phút trong **`PLAYTEST_CHECKLIST.md`**, sau đó khi sẵn sàng phát hành **`LIVE`**, chạy đúng 1 lệnh (thay bằng 6 ID thật từ Roblox Creator Hub):
   ```powershell
   python tools/switch_live.py --vip <ID> --double <ID> --wheels <ID> --repair <ID> --warp <ID> --bolts <ID>
   ```
   *(Hỗ trợ `--dry-run` để kiểm tra trước và `--revert-studio` để quay lại chế độ test Studio.)*
