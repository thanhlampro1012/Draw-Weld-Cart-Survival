# BỘ MASTER PROMPTS 5 PHA — GAME 08: TỰ VẼ & ĐÓNG XE VƯỢT ĐỊA HÌNH (ANTI IDE)

Lưu tệp này ở thư mục gốc `Game_08_Draw_Weld_Cart_Survival/` và yêu cầu Agent trong **Anti IDE** thực thi **từng Prompt một**.

## Pha 0 — Kiểm Định Khởi Động & Kết Nối Rojo
```text
Đọc `AGENTS.md`, `README.md`, `GDD_CHI_TIET_TU_VE_XE_VUOT_DIA_HINH.md` và `src/shared/GameConfig.luau`. Chạy `python tools/verify_project.py` xác nhận toàn bộ module `--!strict`, `sourcemap.json` và file `.rbxlx` đạt `[VERIFY PASSED]`, sau đó tóm tắt cơ chế biến lưới 2D thành xe 3D trong `CartBuilderService.luau`. Không sửa code ở bước này.
```

## Pha 1 — Lưu 3 Khe Bản Vẽ Yêu Thích (`Saved Blueprints`) Vào DataStore
```text
Đọc `AGENTS.md`, `src/shared/RemotesInit.luau`, `src/server/DataManager.luau` và `src/client/CartDesignerHUD.client.luau`.
1. Cho phép người chơi bấm Lưu và Tải lại tối đa 3 Bản Vẽ Xe cá nhân (`SavedSlot_1..3`) lưu bền vững vào `EngineerProfile` trong `DataStore`, để ngày hôm sau quay lại (`D1-D28 Retention`) chiếc xe tâm đắc của họ vẫn còn nguyên!
2. Kiểm tra nghiêm ngặt kích thước dữ liệu bản vẽ trên Server trước khi lưu, giữ chuẩn `--!strict` và chạy `python tools/verify_project.py` đạt `[VERIFY PASSED]`.
```

## Pha 2 — Bổ Sung Khối Lò Xo Giảm Xóc, Cánh Lượn Bay Xa & Hiệu Ứng Tia Lửa Vỡ Xe
```text
Đọc `AGENTS.md`, `src/shared/GameConfig.luau`, `src/server/CartBuilderService.luau` và `src/client/CartDesignerHUD.client.luau`.
1. Thêm loại cọ thứ 6 trên Bảng Vẽ: `Cánh Lượn (Glider Wing)` tạo lực nâng nhẹ (`VectorForce` hướng lên tỉ lệ với tốc độ tiến) giúp người chơi vẽ máy bay lai xe vượt qua các hố vực cực rộng!
2. Thêm hiệu ứng `ParticleEmitter` tia lửa tóe ra tại vị trí khối khung xe vừa bị Trục Nghiền hoặc Dung Nham đập gãy.
3. Chạy `python tools/verify_project.py` đạt `[VERIFY PASSED]`.
```

## Pha 3 — Bảng Xếp Hạng Kỷ Lục Đua Xa Nhất Toàn Server & Hệ Thống Giftcode
```text
Đọc `AGENTS.md`, `src/shared/RemotesInit.luau`, `src/server/DataManager.luau`, `src/server/CanyonTrackBuilder.luau` và `src/client/CartDesignerHUD.client.luau`.
1. Dựng một Bảng Điện Tử Vinh Danh 3D (`SurfaceGui`) lớn ngay giữa `WorkshopPlateau` hiển thị Top 5 Kỹ Sư đạt kỷ lục Mét cao nhất trong phòng theo thời gian thực.
2. Thêm ô nhập Giftcode trong Shop (`"DRAW1000"` tặng `+120 Ốc Vít Vàng`, `"TITANCART"` tặng `+80 Ốc Vít Vàng`), lưu `RedeemedCodes` chống nhập trùng vào `DataStore`.
3. Chạy `python tools/verify_project.py` đạt `[VERIFY PASSED]`.
```

## Pha 4 & 5 — Tích Hợp Analytics 28 Ngày & Chuyển Sang ID Robux Thật (`LIVE`)
```text
Đọc `src/server/Main.server.luau`, `src/shared/MonetizationConfig.luau`, `src/server/MonetizationService.luau` và `src/server/DataManager.luau`.
1. Tích hợp `AnalyticsService` bọc trong `pcall` theo dõi 4 bước Onboarding Funnel (`OpenedCanvas` -> `FirstCartLaunch` -> `Passed200MGap` -> `FirstWorkshopUpgrade`) và dòng chảy `Ốc Vít Vàng`.
2. Rà soát bảo mật chống spam `SpawnDrawnCartRequest` và chạy `python tools/verify_project.py` đạt `[VERIFY PASSED]`.
```
