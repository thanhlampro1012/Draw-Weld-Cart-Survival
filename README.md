# DRAW & WELD CART SURVIVAL — TỰ VẼ & ĐÓNG XE VƯỢT ĐỊA HÌNH TỬ THẦN (Update 3.1 — Global EN/VI Edition)

| Ảnh Bìa Experience (16:9) | Game Icon (1:1) |
| :---: | :---: |
| ![Draw & Weld Cart Survival Cover](assets/game_thumbnail.jpg) | <img src="assets/game_icon.jpg" alt="Draw & Weld Cart Survival Icon" width="240" /> |

Dự án Roblox Luau `--!strict` hoàn chỉnh kết hợp hai nhánh tăng trưởng mạnh: **Drawing / Vẽ Để Chơi** và **Sandbox Building / Đóng Xe Vật Lý 3D** (1–8 kỹ sư cùng xưởng).

## Kiến Trúc & Tính Năng Chính (Update 3.1 — Global EN/VI Edition)
- **Song Ngữ Quốc Tế Tự Động EN/VI (`Localization.luau`) & Tối Ưu Mobile Touch**: Tự động nhận diện `LocaleId` Roblox (`vi-*` -> Tiếng Việt, người chơi toàn cầu -> Tiếng Anh tự nhiên), tích hợp nút chuyển tức thì **`VI ↔ EN`** ngay góc `topBar` đồng bộ toàn bộ HUD, Bảng Vẽ, Shop, Banner Server, Biển 3D, Huy Hiệu Kỹ Sư & Bóng Ma Speedrun mà không cần tải lại phòng; nâng chuẩn chiều cao các phím cảm ứng trên di động (`brushBar 36px`, `driveSkillRow 30px`, nút phóng `44px`, tự co chữ `TextScaled` + `UITextSizeConstraint`).
- **Bảng Vẽ Xe 2D -> 3D (`12 x 7`, 9 Cọ Vẽ & Chi Tiết Xe 3D Đậm Chất Studio)**: `Khung Xe` (`Wood 45 HP / Iron 90 HP / Titanium 160 HP`, hỗ trợ **6 Sơn Khung Xe `PAINT_THEMES`** gồm `SolarGold` & `PlasmaEmerald` đồng bộ Bảng Vẽ & Hologram 3D), `Ghế Lái` (gắn **Khung Chống Lật `RollCage`** & cho phép dời vị trí ngay khi đầy mực), `Bánh Xe` (`HingeConstraint` tối đa 6, gắn **Mâm La-zăng & Nan Hoa quay theo lốp**, cảnh báo **`Cạ Gầm!`**, **`Trục Bánh Hẹp!`** & **`Lệch Đầu!/Lệch Đuôi!`**), `Lửa Nitro` (gắn **Nòng Đốt Neon** đổi màu theo 4 `FLAME_SKINS`), `Cánh Lượn`, `Khối Nam Châm` (gắn **Vòng Từ Tính**), `Khối Giáp Giảm Chấn` (gắn **Thanh Cản Gai Vàng**), `Khối Lò Xo Nhảy` (`SpringBlock = 8`, gắn **Vòng Lò Xo Tầng**, bật `[E]` / `R1`), và `Cục Tẩy`.
- **Tiện Ích Chế Tạo Pro, Console, UI Juice & Xã Hội**: **4 Mẫu F2P** (`Tân Thủ`, `Tên Lửa`, `Tàu Lượn`, **`Lò Xo — SpringHopper`**), **Chế Độ Siêu Khó `OVERDRIVE (x1.6 Vít)`** (sát thương `x1.65`, đèn pha & khung chống lật rực đỏ), **Air Combo `x1–x4`** ăn vòng/cổng bay liên tiếp (+25%/bậc + chuông tăng cao độ), **Gara 4 Khe** (mở khóa Khe 4 bằng 450 Vít hoặc VIP), **Bình Chọn `👍 Top`** cho Xe Quán Quân Phòng (`+15/+5 Vít`, hiển thị `♥` trên `ChampionPedestal`), **UI Juice (`TweenService` slide & pop + `UIGradient`)**, **Nút Lật Xe `[G]`/`L1`**, **Tay Cầm Console**, **Mời Bạn Bè (`👥`)**, **Sao Chép `Top Xe`**, **Nút Nhạc Nền `🎵` & Tắt Tiếng Toàn Cục `🔊/🔇`**, Dịch 4 Hướng, Lật `⇄`, Hoàn Tác 15 bước, Mã Chia Sẻ `DW1:...`, Hologram 3D.
- **Thung Lũng 5 Khu Địa Hình `1,000M` Chuẩn Front-Page (`ScenicProps` + `Sky` + `SunRays`)**:
  - Cổng Vòm Xưởng Đỉnh Đồi + 2 Tháp Đèn Pha + **5 Cổng Mốc Quần Xã Khổng Lồ (`200M..1,000M`)** có bảng `SurfaceGui` rực rỡ + **Vòm Cúp Hoàng Kim `1,000M`** + cảnh quan 5 Quần Xã 2 bên hẻm núi (đá sa thạch & cây thông Khu 1, trụ cầu treo & dây cáp Khu 2, thạch nhũ băng Khu 3, thác dung nham & vòm đá núi lửa Khu 4, hàng cột đèn chiến thắng Khu 5).
  1. `0M – 200M`: Dốc Phóng Đỉnh Đồi & 5 Gờ Giảm Tốc.
  2. `200M – 400M`: 3 Nhịp Cầu Gãy Vực Sâu (Đệm Tăng Tốc Neon `84 studs/s`, dốc phóng `19°`, 3 Vòng Hào Quang Trên Không `+18 Ốc Vít`).
  3. `400M – 600M`: Bãi Đá Hộc, 4 Trục Nghiền Xoay & **Đường Tắt Hẻm Núi Băng Giá (`IceShortcutDeck`)** kèm Đệm Tăng Tốc Băng (`94 studs/s`), hiệu ứng tia tinh thể băng trượt tốc độ cao (`IceSkidFX`), Tinh Thể Băng và 2 Cổng Kho Báu Băng (`+35` & `+45 Ốc Vít`).
  4. `600M – 800M`: 5 Dải Dung Nham Nóng Chảy, 2 Cổng Thưởng Làn Hẹp & **Tuyến Bay Dung Nham làn giữa (`ObsidianLaunchRamp` + 2 `AirBoostGates` đẩy tốc `114 studs/s`, hồi `+35%` Nitro & `+20 Ốc Vít`/cổng)**.
  5. `800M – 1,000M`: Đại Lộ Nước Rút & Đài Vinh Quang (`+250 Ốc Vít Vàng`).
- **Tương Tác Đường Đua & Giữ Chân Dài Hạn (D1–D28 Retention)**:
  - **Cờ Kỷ Lục Cá Nhân 3D (`PersonalBestMarker`)** + **Xe Bóng Ma Speedrun cục bộ (`PersonalBestGhost`)** ghi lại chính xác quỹ đạo phá đảo `1,000M` nhanh nhất (kèm chênh lệch `+XM/-XM`) + **Đồng Hồ Speedrun `1,000M` (`BestFinishTimeSec`)** & **Thẻ Tổng Kết Chuyến Đi (`RunSummaryCard`)**.
  - **Sự Kiện Đường Đua Toàn Phòng** luân phiên 30s mỗi 90s (`DoubleSkyRings`, `TailwindBoost`, `OverchargeNitro`) & **Đua Nước Rút Phòng (`Room Sprint`)** định kỳ đếm ngược 15s -> đua 45s kêu gọi cả phòng xuất phát cùng lúc kích **Hút Gió** và tranh thưởng `+50 Ốc Vít Vàng` Top 1 (công bằng, không tính lượt dùng `SuperRocketWarp`).
  - **Âm Thanh Động Cơ & Gió Rít DSP (`EqualizerSoundEffect`) + Nhạc Nền Động (`LocalWorkshopBgm`)** biến thiên mượt theo tốc độ/sự kiện (tắt riêng bằng `🎵` hoặc tắt sạch bằng `🔇`) + **Môi Trường & Khí Quyển 5 Quần Xã** chuyển đổi mượt mà + **Đèn Pha Trước (`FrontHeadlight`) & Bụi/Tàn Lửa Bánh Xe 5 Quần Xã (`WheelDustFX`)** + rung chấn khi vỡ khối xe + **Hiệu Ứng Ánh Sáng Tăng Tốc / Cán Đích `1,000M`** (`SpeedWindFX.client.luau`), sóng tia sáng `BoostWaveFX` trên Đệm Tăng Tốc, **Huy Hiệu Speedrun 3D `[⚡XX.Xs]`** trên đầu nhân vật, **Speedometer Glow** đổi màu theo tốc độ, cảnh báo Nitro thấp và **4 Cảnh Báo Địa Hình Sắp Tới** (`200M / 400M / 600M / 800M`).
  - **Bảng Top 5 Phòng (kèm cột Speedrun `1,000M`)** + **Bảng Vàng Toàn Cầu Top 10** (`OrderedDataStore` luân phiên 15s giữa **Top 10 Xa Nhất M** & **Top 10 Speedrun `1,000M`**), **Pháo Hoa 3D ăn mừng `1,000M`**, **Hút Gió Đua Nhóm (`Slipstream Drafting`)**, **Thử Thách Tuần Tự Động UTC** (`+200 Ốc Vít`), **8 Thành Tựu Trọn Đời** (gồm `OverdriveSurvivor` & `PopularBuilder`), **Nhiệm Vụ Ngày UTC**, **Chuỗi Điểm Danh 7 Ngày** (`35..220 Ốc Vít`), **7 Giftcode** (`DRAW1000`, `TITANCART`, `ICE100`, `TURBO25`, `SPRING28`, `FRONT30`, `GLOBAL31`), và phễu đo lường `AnalyticsService`.
- **Bảo Mật & Vật Lý Server-Authoritative**: Nhóm va chạm `PhysicsService` `"PlayerCarts"` (xe không đâm kẹt nhau nhưng vẫn va chạm 100% với đường và chướng ngại vật), `SetNetworkOwner` theo sự kiện `Occupant`, Anti-Speedhack `235 studs/s`, lưu bất đồng bộ không chặn `Heartbeat`, lọc chống DoS (`MAX_RAW_PAYLOAD_ENTRIES = 96`) & hồi chiêu va đập `0.45s/khối`.

## Cách Mở, Build & Chơi Thử
1. Mở thư mục dự án **`Draw-Weld-Cart-Survival`** trong **Antigravity IDE**.
2. Chạy lệnh build & kiểm định 1 chạm trong Terminal:
   ```powershell
   python tools/build_release.py
   ```
   *(Tự động chạy `rojo sourcemap`, build `Draw_Weld_Cart_Survival_MVP.rbxlx`, tạo lại `Draw_Weld_Cart_Survival_Package.rbxmx`, chạy `tools/verify_project.py`, `tools/selftest_game.py` và `selene src`.)*
3. Mở **`Draw_Weld_Cart_Survival_MVP.rbxlx`** trong **Roblox Studio** (hoặc kết nối `rojo serve default.project.json`) và nhấn **`Play (F5)`**:
   - Bấm **`PHÓNG XE NGAY!`** hoặc tự vẽ xe trên bảng `12 x 7` (phím `[B]` mở/đóng bảng vẽ, `[Ctrl+Z]` hoàn tác).
   - Lái bằng `W/A/S/D`, giữ **`[F]`** đốt Nitro, bấm **`[E]`** bật Lò Xo Nhảy, **`[G]`** lật dựng xe, **`[R]`** về xưởng thu hoạch **Ốc Vít Vàng** và nâng cấp tại **`NÂNG CẤP`** (hỗ trợ đầy đủ Cảm Ứng Mobile & Tay Cầm Console).
4. Làm theo danh sách kiểm thử 10 phút trong **`PLAYTEST_CHECKLIST.md`**, sau đó khi sẵn sàng phát hành **`LIVE`**, chạy đúng 1 lệnh (thay bằng 6 ID thật từ Roblox Creator Hub):
   ```powershell
   python tools/switch_live.py --vip <ID> --double <ID> --wheels <ID> --repair <ID> --warp <ID> --bolts <ID>
   ```
   *(Hỗ trợ `--dry-run` để kiểm tra trước và `--revert-studio` để quay lại chế độ test Studio.)*
