# Release Checklist — Draw & Weld Cart Survival

Danh sách kiểm tra kỹ thuật, playtest Studio và chuẩn bị media DevOrbit trước khi publish public.
*(Xem thêm [PLAYTEST_CHECKLIST.md](PLAYTEST_CHECKLIST.md).)*

## 1. Kiểm tra tự động
- [x] `Python 3.13`, `Rojo 7.4.4`, `Selene 0.27.1`, `luau-lsp`.
- [x] Đồng bộ 3 lớp (`src/`, `Draw_Weld_Cart_Survival_MVP.rbxlx`, `Draw_Weld_Cart_Survival_Package.rbxmx`, `sourcemap.json`).
- [x] `python -X utf8 tools/build_release.py` đạt **`[RELEASE BUILD PASSED]`** (`0 : any`, `0 SetAsync`, `0` API deprecated, `Selene 0/0`, `Rojo OK`, **`luau-lsp` 0 lỗi**, **`selftest_game.py` PASS**).
- [x] CI `.github/workflows/ci.yml` tự cài Rokit `v1.2.0` + `luau-lsp` và chạy cả `verify_project.py` lẫn `selftest_game.py`.
- [x] `DataManager.luau` có `SessionLock` (TTL 300s), `IsLoading`, `IsReady`, `UpdateAsync` và lưu bền `ProcessedReceipts` (FIFO 50 ID); 2 `OrderedDataStore` (`GlobalBestM`, `GlobalSpeedrun`) dùng `UpdateAsync`.

## 2. Playtest Matrix (Roblox Studio / Private Server)
- [ ] **Bảng vẽ 2D (`12×7`) & 4 Preset:** `StarterBuggy`, `RocketTank`, `SkyGlider`, `SpringHopper`, dịch khung/lật xe/Undo 15 bước, Gara 4 khe & mã chia sẻ `DW1:...`, Hologram 3D tại `LaunchBay`.
- [ ] **5 Quần Xã 1,000M:** Cầu gãy Khu 2 (`JumpRamp`), Đường tắt băng giá Khu 3, Khe dung nham & 2 Cổng bay Khu 4 (`Air Combo`), Đài vinh quang `1,000M`.
- [ ] **Chế độ chơi & Social:** `OVERDRIVE x1.6`, Lò xo nhảy `[E]`, Lật xe `[G]`, Đua nước rút phòng (`Room Sprint`), Hút gió (`Slipstream`), Bóng ma kỷ lục (`PersonalBestGhost`), Bình chọn quán quân (`♥`), Song ngữ `EN/VI` & tay cầm Console.
- [ ] **Retention & Shop:** Điểm danh 7 ngày, Thử thách tuần, Nhiệm vụ ngày, 8 Thành tựu, Màu lửa Nitro, Sơn khung xe, Giftcode (`GLOBAL31`, `FRONT30`, `SPRING28`, `DRAW1000`).

### Device Emulator (bắt buộc kiểm cả **VI** và **EN**)
| Cỡ màn hình | Chế độ | Kiểm tra chính | VI | EN |
| :--- | :--- | :--- | :---: | :---: |
| `320×568` | Dọc · Touch | Khung vẽ `drawBoard` (`<=388px`), `brushBar`, nút Nitro/Lò xo/Lật xe | [ ] | [ ] |
| `390×844` | Dọc · Touch | Không vướng thumbstick/jump, đồng hồ Speedrun & thanh tiến trình rõ | [ ] | [ ] |
| `844×390` | Ngang · Touch | Roblox topbar inset không che `topBar` / nút `VI↔EN` / `RunSummaryCard` | [ ] | [ ] |
| `768×1024` | iPad | Thao tác vẽ mượt, quan sát rõ đường đua & Bảng xếp hạng 3D | [ ] | [ ] |
| `1920×1080` | PC | Kiểm tra phím tắt `[B]/[F]/[R]/[G]/[E]`, ánh sáng 5 quần xã & BGM/SFX | [ ] | [ ] |

## 3. Asset ID & DataStore trước khi Publish LIVE
Điền đủ **6 Asset ID** bằng công cụ 1 chạm [switch_live.py](tools/switch_live.py) (tự đổi `DEV_FREE_TEST_IN_STUDIO = false`, chuyển cả 3 DataStore sang `*_LIVE_v1`, rebuild và chạy kiểm định):

| Loại | Key | Cờ CLI | Giá | ID |
| :--- | :--- | :---: | :---: | :---: |
| GamePass | `TitaniumBlueprintVIP` | `--vip` | 149 R$ | `0` |
| GamePass | `DoubleBoltsPass` | `--double` | 129 R$ | `0` |
| GamePass | `MonsterWheelsPass` | `--wheels` | 99 R$ | `0` |
| DevProduct | `MidRunFullRepairNitro` | `--repair` | 29 R$ | `0` |
| DevProduct | `SuperRocketWarp` | `--warp` | 39 R$ | `0` |
| DevProduct | `BoltPack300` | `--bolts` | 89 R$ | `0` |

```powershell
python -X utf8 tools/switch_live.py --vip <ID> --double <ID> --wheels <ID> --repair <ID> --warp <ID> --bolts <ID>
python -X utf8 tools/verify_project.py --release
```

## 4. Ảnh thật & Clip cho Roblox / DevOrbit
- [ ] Đối chiếu Icon `512×512` và ảnh in-game thật (`16:9`) trong `assets/`.
- [ ] Quay 1 clip `10–15s` cảnh vẽ xe trên bảng 2D → phóng vượt vực / cổng bay Khu 4.
- [ ] Thay ảnh `D:\GITHUB\DevOrbit\media\covers\draw-weld-cart-survival.jpg`, sau đó chạy trong `D:\GITHUB\DevOrbit`:
```powershell
python scripts/media_variants.py; python scripts/media_variants.py --check
```
- [ ] Bật API Services trên bản thử riêng, test `SessionLock` & `ProcessReceipt`, mở Public sau khi PASS hết.
