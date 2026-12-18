# AGENTS.md — QUY TẮC KIẾN TRÚC & AI AGENT CHO ANTIGRAVITY IDE (GAME 08: DRAW & WELD CART SURVIVAL)

Tệp này cung cấp ngữ cảnh chuẩn xác cho các AI Agent trong **Antigravity IDE (Anti IDE)** khi phát triển dự án **Tự Vẽ & Đóng Xe Vượt Địa Hình Tử Thần (`Draw & Weld Cart Survival` — Update 2.7)**.

## 1. Kiến Trúc Rojo & Luau Strict Mode
- Mọi tệp trong `src/` bật `--!strict` (khai báo trong `.luaurc`).
- Ánh xạ `default.project.json` (11 module Luau, 17 `RemoteEvents` trong `RemotesInit`):
  - `src/shared/` -> `ReplicatedStorage.Shared` (`GameConfig`, `MonetizationConfig`, `RemotesInit`)
  - `src/server/` -> `ServerScriptService.Server` (`Main.server`, `CanyonTrackBuilder`, `CartBuilderService`, `DataManager`, `MonetizationService`, `AnalyticsTracker`)
  - `src/client/` -> `StarterPlayer.StarterPlayerScripts.Client` (`CartDesignerHUD.client`, `SpeedWindFX.client`)

## 2. Hợp Đồng Tên Instance 3D & Lưới Bản Vẽ (`3D & Blueprint Contract`)
- `Workspace.CanyonWorld` (`Folder`):
  - `WorkshopBays` (chứa `WorkshopPlateau`, `EngineerSpawn`, `LaunchBay_1..8`, Bệ Trưng Bày Xe Quán Quân Phòng 3D `ChampionPedestal` + `ChampionCartReplica`, bảng Top 5 Phòng `WorkshopLeaderboardBoard` kèm Speedrun & bảng Top 10 Toàn Cầu `GlobalLeaderboardBoard` luân phiên 15s giữa Xa Nhất M và Speedrun `1,000M`).
  - `TrackSections` (chứa mặt đường 5 Khu từ `Z = +10` xuống `Z = -3040` tương đương `1,000M` và Đường Tắt Hẻm Núi Băng Giá `IceShortcutDeck` tại Khu 3).
  - `TrackHazards` (chứa Đá Hộc, Trục Nghiền có Attribute `IsSpinner = true`, Dải Dung Nham và Tinh Thể Băng có Attribute `HazardDamage`).
  - `BoostStrips` (đệm tăng tốc Khu 2, Khu 3 & Khu 4 Obsidian), `SkyBoltRings` (3 vòng Khu 2, 2 cổng làn hẹp Khu 4, 2 Cổng Kho Báu Băng Giá Khu 3) và `AirBoostGates` (2 Cổng Đẩy Không Trung Khu 4 hồi `+35%` Nitro & `+20 Vít`).
- Lưới bản vẽ 2D (`12 x 7`, 8 loại cọ: `Frame = 1`, `Seat = 2`, `Wheel = 3`, `Thruster = 4`, `GliderWing = 5`, `MagnetBlock = 6`, `BumperBlock = 7`, `Empty = 0`) hỗ trợ 3 mẫu F2P (`StarterBuggy`, `RocketTank` gắn giáp mũi, `SkyGlider`), Dịch Khung 4 hướng (`◀ ▶ ▲ ▼`), Lật Ngược Đầu/Đuôi (`⇄`), Hoàn Tác 15 bước, Gara 3 Khe (`BlueprintSlots 1..3`), Sao Chép Xe Top Phòng (`CopyRoomTopRequest`), Mã Chia Sẻ (`DW1:...`), Hologram xem trước 3D cục bộ (`LocalBlueprintHologram`) tại `LaunchBay`, Cờ Kỷ Lục Cá Nhân 3D cục bộ (`PersonalBestMarker`), Đồng hồ Speedrun `1,000M` (`BestFinishTimeSec`), Thẻ Tổng Kết Chuyến Đi (`RunSummaryCard`) & 6 Thành Tựu Trọn Đời (`Achievements`); mọi payload gửi lên Server đi qua lọc chống DoS (`MAX_RAW_PAYLOAD_ENTRIES = 96`, lọc `NaN`, kiểm tra hạn mức `18 / 24 / 36` khối, tối đa `6` Bánh, `4` Nitro, `4` Cánh Lượn, `2` Nam Châm, `4` Giáp Giảm Chấn).
- Xe người chơi và nhân vật ngồi ghế lái thuộc nhóm va chạm `PhysicsService` `"PlayerCarts"` (không va chạm giữa các xe nhau, giữ va chạm 100% với `"Default"`), hỗ trợ **Hút Gió Đua Nhóm (`Slipstream Drafting`)** đẩy tốc & sạc Nitro `x1.4` khi bám đuôi `8..38 studs` sau xe đang lái khác, **Đèn Pha Trước (`FrontHeadlight`) & Bụi Bánh Xe 5 Quần Xã (`WheelDustFX`)**, **Xe Bóng Ma Speedrun cục bộ (`PersonalBestGhost`)** và 4 **Sơn Khung Xe (`PAINT_THEMES`)** đồng bộ Hologram 3D + Damage Visuals. Gán `SetNetworkOwner` theo sự kiện `Occupant` kết hợp Anti-Speedhack Server (`MAX_LEGAL_STUDS_PER_SEC = 235`) và lưu bất đồng bộ `RequestSavePlayer` không chặn `Heartbeat`.

## 3. Quy Tắc Kiểm Định Trước Khi Bàn Giao
- Mọi thay đổi phải giữ `--!strict`, không tạo chuỗi thuộc tính `nil`, chạy 1 lệnh `python tools/build_release.py` để đồng bộ `sourcemap.json`, `.rbxlx`/`.rbxmx` và vượt qua cả `verify_project.py` (`[VERIFY PASSED]`), `selftest_game.py` (`[SELFTEST PASSED]`) lẫn `selene src` (`0 errors, 0 warnings`). Khi chuyển phát hành `LIVE`, dùng `python tools/switch_live.py --vip ... --double ... --wheels ... --repair ... --warp ... --bolts ...`.
