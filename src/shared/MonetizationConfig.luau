--!strict
-- Cấu hình Gamepass & Developer Products cho Draw & Weld Cart Survival (Tự Vẽ & Đóng Xe Vượt Địa Hình Tử Thần)

local MonetizationConfig = {}

MonetizationConfig.DEV_FREE_TEST_IN_STUDIO = true

export type GamepassSpec = {
	Id: number,
	DisplayName: string,
	PriceRobux: number,
	Description: string,
}

export type ProductSpec = {
	Id: number,
	DisplayName: string,
	PriceRobux: number,
	RewardAction: string,
}

MonetizationConfig.GAMEPASSES = {
	TitaniumBlueprintVIP = {
		Id = 0,
		DisplayName = "Bản Vẽ Titan VIP (Khung 160 HP + 36 Khối Vẽ)",
		PriceRobux = 149,
		Description = "Mở Khung Titan Vàng siêu cứng, vẽ tới 36 Khối & Bảng Tên Kỹ Sư Vàng [VIP]",
	},
	DoubleBoltsPass = {
		Id = 0,
		DisplayName = "Nhân Đôi Ốc Vít Vàng (x2 Mọi Lần Phóng)",
		PriceRobux = 129,
		Description = "Nhận gấp đôi Ốc Vít Vàng thu hoạch sau mỗi chuyến phóng xe",
	},
	MonsterWheelsPass = {
		Id = 0,
		DisplayName = "Bánh Xe Địa Hình Khổng Lồ (+Tốc Độ & Vượt Đá)",
		PriceRobux = 99,
		Description = "Bánh xe bạn vẽ tự nâng cấp lên lốp Monster lớn bám dốc cực khỏe",
	},
} :: { [string]: GamepassSpec }

MonetizationConfig.PRODUCTS = {
	MidRunFullRepairNitro = {
		Id = 0,
		DisplayName = "Nạp Đầy 100% Nitro & Hàn Lại Khối Xe Đang Chạy",
		PriceRobux = 29,
		RewardAction = "RefillNitroAndHealBlocks",
	},
	SuperRocketWarp = {
		Id = 0,
		DisplayName = "Tên Lửa Đẩy Vọt Qua Vực (+150M Phía Trước)",
		PriceRobux = 39,
		RewardAction = "RocketBoostForward",
	},
	BoltPack300 = {
		Id = 0,
		DisplayName = "Túi +300 Ốc Vít Vàng Chế Tạo",
		PriceRobux = 89,
		RewardAction = "Grant300Bolts",
	},
} :: { [string]: ProductSpec }

return MonetizationConfig
