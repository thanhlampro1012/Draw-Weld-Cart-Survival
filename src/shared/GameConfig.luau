--!strict
-- Cấu hình trung tâm cho Draw & Weld Cart Survival (Tự Vẽ & Đóng Xe Vượt Địa Hình Tử Thần)
-- Phiên bản v2.3 Cross-Audited Hardened (Kết hợp sóng Drawing 3.0x + Sandbox Building 2.6x trên Roblox 2026)

local GameConfig = {}

GameConfig.UPDATE_VERSION_TITLE = "Update 3.1 - Global EN/VI, Cảnh Quan 5 Khu, Overdrive x1.6 & Combo Bay"

-- 1. Kích thước Bảng Vẽ Thiết Kế Xe 2D -> 3D (12 cột chiều dài x 7 hàng chiều cao)
GameConfig.GRID_COLS = 12
GameConfig.GRID_ROWS = 7
GameConfig.CELL_SIZE_STUDS = 1.8
GameConfig.CART_WIDTH_STUDS = 4.6

GameConfig.BASE_MAX_BLOCKS = 18
GameConfig.UPGRADED_MAX_BLOCKS = 24
GameConfig.VIP_MAX_BLOCKS = 36
GameConfig.MAX_WHEELS = 6
GameConfig.MAX_THRUSTERS = 4
GameConfig.MAX_GLIDER_WINGS = 4
GameConfig.MAX_MAGNET_BLOCKS = 2
GameConfig.MAX_BUMPER_BLOCKS = 4
GameConfig.MAX_SPRING_BLOCKS = 2
GameConfig.MAX_RAW_PAYLOAD_ENTRIES = 96 -- Chặn DoS mảng khổng lồ từ Client!
GameConfig.BASE_BLUEPRINT_SLOT_COUNT = 3
GameConfig.BLUEPRINT_SLOT_COUNT = 4
GameConfig.BLUEPRINT_SLOT_SAVE_COOLDOWN_SEC = 1.0

-- Mã loại ô trên Bảng Vẽ 2D
GameConfig.CELL_TYPES = {
	Empty = 0,
	Frame = 1,
	Seat = 2,
	Wheel = 3,
	Thruster = 4,
	GliderWing = 5,
	MagnetBlock = 6,
	BumperBlock = 7,
	SpringBlock = 8,
}

-- 2. Đường Đua Thung Lũng Vật Lý 1,000M (3 studs = 1.0 Mét; Tổng chiều dài = 3,000 studs dọc trục -Z)
GameConfig.TRACK_START_Z = 10.0
GameConfig.STUDS_PER_METER = 3.0
GameConfig.TARGET_DISTANCE_M = 1000
GameConfig.VOID_FALL_Y = -85
GameConfig.MAX_LEGAL_STUDS_PER_SEC = 235 -- Giới hạn vận tốc hợp lệ trên Server chống hack dịch chuyển tức thời!
GameConfig.SKY_RING_REWARD_BOLTS = 18
GameConfig.SKY_RING_PICKUP_RADIUS = 9.5
GameConfig.AIR_BOOST_GATE_REWARD_BOLTS = 20
GameConfig.AIR_BOOST_GATE_RADIUS = 10.5
GameConfig.FLIP_COOLDOWN_SEC = 5.0
GameConfig.LEADERBOARD_REFRESH_SEC = 5.0
GameConfig.GLOBAL_LEADERBOARD_REFRESH_SEC = 60.0
GameConfig.GLOBAL_BOARD_CYCLE_SEC = 15.0

-- 3. Vật Liệu Khung Xe (Tăng máu chịu va đập cho từng khối WeldConstraint)
export type MaterialTierSpec = {
	Id: string,
	DisplayName: string,
	BlockHealth: number,
	Color: Color3,
	Material: Enum.Material,
}

GameConfig.MATERIALS = {
	Wood = {
		Id = "Wood",
		DisplayName = "Khung Gỗ Thông (45 HP/Khối)",
		BlockHealth = 45,
		Color = Color3.fromRGB(178, 128, 76),
		Material = Enum.Material.WoodPlanks,
	},
	Iron = {
		Id = "Iron",
		DisplayName = "Khung Thép Gia Cường (90 HP/Khối)",
		BlockHealth = 90,
		Color = Color3.fromRGB(130, 142, 158),
		Material = Enum.Material.Metal,
	},
	Titanium = {
		Id = "Titanium",
		DisplayName = "Khung Titan Hoàng Kim VIP (160 HP/Khối)",
		BlockHealth = 160,
		Color = Color3.fromRGB(245, 195, 55),
		Material = Enum.Material.DiamondPlate,
	},
} :: { [string]: MaterialTierSpec }

-- 4. Vật lý Động cơ Bánh Xe, Đệm Tăng Tốc Cầu Gãy & Tên Lửa Đẩy Nitro [F]
GameConfig.VEHICLE = {
	WheelAngularSpeed = 46, -- v = 46 * 1.575 = 72.45 studs/s (vượt mượt dốc 18 độ qua khe vực 18 studs!)
	MonsterWheelAngularSpeed = 55,
	WheelMotorTorque = 48000,
	SteerLateralForcePerMass = 52,
	MaxSteerSpeedX = 24,
	RampBoostStripTargetSpeed = 84, -- Đệm tăng tốc trước dốc Khu 2 giúp xe F2P phóng vọt qua cầu gãy cực đã!
	NitroForcePerThruster = 9800,
	TurboForceMultiplier = 1.35,
	MaxNitroFuel = 100,
	NitroBurnPerSec = 28,
	NitroRechargePerSec = 12,
	HazardBlockCooldownSec = 0.45, -- Hồi chiêu va chạm mỗi khối 0.45s để Khung Thép (3 phát) & Titan (5 phát) phát huy đúng giá trị!
	GliderMinForwardSpeed = 35,
	GliderMinFallVelY = -2,
	GliderLiftPerWingRatio = 0.1125, -- 4 cánh đạt trần 45% trọng lực, giảm rơi tự do mượt mà!
	GliderMaxLiftRatio = 0.45,
	GliderMaxAltitudeY = 65, -- Trần độ cao khí động học ngăn bay lơ lửng vô tận!
	MagnetExtraRadiusPerBlock = 6.0, -- Mỗi Khối Nam Châm tăng thêm +6 studs bán kính hút vòng thưởng trên không & Đường Tắt Băng Giá!
	MagnetBonusBoltsPerBlock = 4, -- Thưởng thêm +4 Ốc Vít gốc cho mỗi Khối Nam Châm nguyên vẹn khi hút vòng!
	BumperHpMultiplier = 2.2, -- Khối Giáp Giảm Chấn chịu máu gấp 2.2 lần khung thường!
	BumperDamageReduction = 0.55, -- Giảm 55% sát thương khi va Đá Hộc / Trục Nghiền / Dung Nham!
	SlipstreamMinBehindStuds = 8.0, -- Khoảng cách tối thiểu phía sau xe dẫn đầu để bắt luồng Hút Gió đua nhóm
	SlipstreamMaxBehindStuds = 38.0, -- Khoảng cách tối đa bắt luồng Hút Gió
	SlipstreamMaxLateralStuds = 9.0, -- Độ lệch làn X tối đa để duy trì Hút Gió
	SlipstreamMinSpeed = 32.0, -- Tốc độ tiến tối thiểu của cả hai xe để kích hoạt Hút Gió
	SlipstreamBoostAccel = 18.0, -- Gia tốc đẩy tiến theo khối lượng khi Hút Gió (mượt, không gây vọt hack!)
	SlipstreamMaxSpeedZ = 148.0, -- Trần tốc độ Hút Gió an toàn dưới ngưỡng chống hack
	SlipstreamNitroRechargeMult = 1.4, -- Sạc lại bình Nitro nhanh hơn 40% khi đang bám đuôi Hút Gió!
	AirGateForwardSpeed = 114.0, -- Tốc độ đẩy bay qua Khe Dung Nham khi xuyên Cổng Đẩy Không Trung Khu 4!
	AirGateUpwardVelocity = 34.0, -- Lực nâng nhẹ giúp xe giữ nhịp bay tới Cổng Bay kế tiếp
	AirGateNitroRefill = 35, -- Hồi ngay +35% bình Nitro khi bay xuyên Cổng Đẩy Không Trung!
	FlipLiftStuds = 4.2, -- Độ cao nâng nhẹ khi dựng thẳng xe (giữ nguyên X/Z tuyệt đối chống gian lận!)
	FlipMaxForwardSpeed = 48.0, -- Giới hạn tốc độ dọc khi lật xe để không phóng xuyên tường
	SpringJumpCooldownSec = 3.2, -- Hồi chiêu mỗi cú bật nhảy bằng Khối Lò Xo Nhảy [E]
	SpringBaseUpVelocity = 38.0, -- Vận tốc bật dọc cơ bản khi kích hoạt Lò Xo
	SpringExtraUpPerBlock = 10.0, -- Cộng thêm lực bật cho mỗi Khối Lò Xo còn nguyên (max 2 khối -> trần 58 studs/s!)
	SpringForwardBoost = 12.0, -- Đẩy tiến nhẹ khi bật nhảy giúp vượt mượt khe vực & Đá Hộc
	SpringMaxSpeedZ = 155.0, -- Trần tốc độ ngang an toàn sau khi bật Lò Xo (dưới ngưỡng Anti-Speedhack)
}

-- 4b. Chế độ Siêu Khó Overdrive (x1.6 Vít), Combo Bay Không Trung (x1->x4) & Bình Chọn Quán Quân
GameConfig.OVERDRIVE = {
	DamageMultiplier = 1.65,
	NitroBurnMultiplier = 1.15,
	RewardMultiplier = 1.6,
}

GameConfig.AIR_COMBO = {
	MaxMultiplierCount = 4,
	BonusPerStep = 0.25,
	MinPitch = 1.35,
	PitchStep = 0.2,
}

GameConfig.CHAMPION_VOTE = {
	CooldownSec = 3.0,
	AuthorRewardBolts = 15,
	VoterRewardBolts = 5,
}

-- 5. Năm Quần Xã Địa Hình Tử Thần (0M -> 1,000M)
GameConfig.BIOMES = {
	{ StartM = 0, EndM = 200, Title = "Khu 1: Dốc Phóng Thung Lũng (0-200M)" },
	{ StartM = 200, EndM = 400, Title = "Khu 2: Cầu Gãy Vực Sâu - Đệm Phóng & Nitro [F]!" },
	{ StartM = 400, EndM = 600, Title = "Khu 3: Trục Nghiền Đá Vỡ Khung Xe" },
	{ StartM = 600, EndM = 800, Title = "Khu 4: Khe Dung Nham Nóng Chảy" },
	{ StartM = 800, EndM = 1000, Title = "Khu 5: Nước Rút Đài Vinh Quang 1000M" },
}

GameConfig.STARTING_BOLTS = 65

-- 6. Ba Mẫu Bản Vẽ Có Sẵn (Tất cả đạt chuẩn F2P <= 18 khối để Tân Thủ bấm 1 chạm Phóng Xe Ngay!)
GameConfig.PRESET_BLUEPRINTS = {
	StarterBuggy = {
		{ 3, 2, 3 }, { 9, 2, 3 },
		{ 3, 3, 1 }, { 4, 3, 1 }, { 5, 3, 1 }, { 6, 3, 1 }, { 7, 3, 1 }, { 8, 3, 1 }, { 9, 3, 1 }, { 10, 3, 1 },
		{ 3, 4, 1 }, { 6, 4, 2 }, { 9, 4, 1 },
		{ 10, 4, 4 },
	},
	RocketTank = {
		{ 2, 2, 3 }, { 6, 2, 3 }, { 10, 2, 3 },
		{ 2, 3, 1 }, { 3, 3, 1 }, { 4, 3, 1 }, { 5, 3, 1 }, { 6, 3, 1 }, { 7, 3, 1 }, { 8, 3, 1 }, { 9, 3, 1 }, { 10, 3, 1 },
		{ 2, 4, 7 }, { 3, 4, 7 }, { 6, 4, 2 }, { 9, 4, 1 },
		{ 10, 4, 4 }, { 10, 5, 4 },
	},
	SkyGlider = {
		{ 3, 2, 3 }, { 9, 2, 3 },
		{ 3, 3, 1 }, { 4, 3, 1 }, { 5, 3, 1 }, { 6, 3, 1 }, { 7, 3, 1 }, { 8, 3, 1 }, { 9, 3, 1 }, { 10, 3, 1 },
		{ 3, 4, 1 }, { 5, 4, 5 }, { 6, 4, 2 }, { 7, 4, 5 }, { 6, 5, 6 },
		{ 10, 4, 4 }, { 10, 5, 4 },
	},
	-- Mẫu F2P Lò Xo Bật Nhảy (17 khối, cân bằng CoM 0.42 cols, 2 Lò Xo + 2 Cánh Lượn + Giáp Mũi!)
	SpringHopper = {
		{ 3, 2, 3 }, { 6, 2, 3 }, { 9, 2, 3 },
		{ 4, 2, 1 }, { 5, 2, 1 }, { 7, 2, 1 }, { 8, 2, 1 },
		{ 2, 3, 7 }, { 3, 3, 1 }, { 4, 3, 8 }, { 6, 3, 2 }, { 8, 3, 8 }, { 9, 3, 1 }, { 10, 3, 4 },
		{ 5, 4, 5 }, { 7, 4, 5 }, { 10, 4, 4 },
	},
} :: { [string]: { { number } } }

-- 7. Cửa Hàng Nâng Cấp Vĩnh Viễn Bằng Ốc Vít Vàng (F2P Progression Loop)
export type ShopUpgradeSpec = {
	Id: string,
	DisplayName: string,
	CostBolts: number,
	Description: string,
}

GameConfig.UPGRADES = {
	IronFrameUpgrade = {
		Id = "IronFrameUpgrade",
		DisplayName = "Mở Khóa Khung Thép Gia Cường (90 HP/Khối)",
		CostBolts = 160,
		Description = "Tăng gấp đôi độ bền chịu va đập cho toàn bộ khối khung xe bạn vẽ.",
	},
	InkQuotaUpgrade = {
		Id = "InkQuotaUpgrade",
		DisplayName = "Bình Mực Thiết Kế Lớn (Tối Đa 24 Khối Vẽ)",
		CostBolts = 200,
		Description = "Cho phép vẽ xe dài hơn, bọc nhiều lớp giáp bảo vệ ghế lái hơn.",
	},
	TurboNitroUpgrade = {
		Id = "TurboNitroUpgrade",
		DisplayName = "Động Cơ Phản Lực Cấp 2 (+35% Lực Đẩy Nitro)",
		CostBolts = 250,
		Description = "Bay qua vực cầu gãy và hồ dung nham dễ dàng hơn hẳn.",
	},
	ExtraGarageSlotUpgrade = {
		Id = "ExtraGarageSlotUpgrade",
		DisplayName = "Mở Rộng Gara Khe 4 (Lưu Thêm Bản Vẽ Thứ 4)",
		CostBolts = 450,
		Description = "Mở khóa Khe 4 trong Gara Cá Nhân để lưu thêm mẫu xe chuyên biệt.",
	},
} :: { [string]: ShopUpgradeSpec }

-- 8. Màu Lửa Phản Lực Nitro mở khóa bằng Ốc Vít Vàng (F2P Long-term Sink)
export type FlameSkinSpec = {
	Id: string,
	DisplayName: string,
	CostBolts: number,
	ColorStart: Color3,
	ColorEnd: Color3,
}

GameConfig.FLAME_SKINS = {
	ClassicOrange = {
		Id = "ClassicOrange",
		DisplayName = "Lửa Cam Cổ Điển",
		CostBolts = 0,
		ColorStart = Color3.fromRGB(255, 200, 50),
		ColorEnd = Color3.fromRGB(255, 65, 20),
	},
	PlasmaBlue = {
		Id = "PlasmaBlue",
		DisplayName = "Lửa Xanh Điện Tử",
		CostBolts = 180,
		ColorStart = Color3.fromRGB(165, 245, 255),
		ColorEnd = Color3.fromRGB(35, 135, 255),
	},
	VoidPurple = {
		Id = "VoidPurple",
		DisplayName = "Lửa Tím Không Gian",
		CostBolts = 340,
		ColorStart = Color3.fromRGB(235, 150, 255),
		ColorEnd = Color3.fromRGB(115, 35, 235),
	},
	EmeraldJet = {
		Id = "EmeraldJet",
		DisplayName = "Lửa Lục Bảo",
		CostBolts = 520,
		ColorStart = Color3.fromRGB(165, 255, 195),
		ColorEnd = Color3.fromRGB(20, 215, 95),
	},
} :: { [string]: FlameSkinSpec }

-- 8b. Sơn Khung Xe Tự Chế mở khóa bằng Ốc Vít Vàng (Giữ nguyên HP & Vật liệu Gỗ/Thép/Titan, đồng bộ Hologram 3D!)
export type PaintThemeSpec = {
	Id: string,
	DisplayName: string,
	CostBolts: number,
	UseMaterialColor: boolean,
	Color: Color3,
}

GameConfig.PAINT_THEMES = {
	DefaultMaterial = {
		Id = "DefaultMaterial",
		DisplayName = "Màu Vật Liệu Gốc",
		CostBolts = 0,
		UseMaterialColor = true,
		Color = Color3.fromRGB(178, 128, 76),
	},
	CyberCyan = {
		Id = "CyberCyan",
		DisplayName = "Sơn Xanh Cyber",
		CostBolts = 220,
		UseMaterialColor = false,
		Color = Color3.fromRGB(45, 205, 235),
	},
	CrimsonRacer = {
		Id = "CrimsonRacer",
		DisplayName = "Sơn Đỏ Đua F1",
		CostBolts = 380,
		UseMaterialColor = false,
		Color = Color3.fromRGB(215, 48, 52),
	},
	ObsidianNeon = {
		Id = "ObsidianNeon",
		DisplayName = "Sơn Đen Carbon Neon",
		CostBolts = 620,
		UseMaterialColor = false,
		Color = Color3.fromRGB(40, 48, 68),
	},
	SolarGold = {
		Id = "SolarGold",
		DisplayName = "Sơn Hoàng Kim Mặt Trời",
		CostBolts = 850,
		UseMaterialColor = false,
		Color = Color3.fromRGB(255, 198, 42),
	},
	PlasmaEmerald = {
		Id = "PlasmaEmerald",
		DisplayName = "Sơn Lục Bảo Plasma",
		CostBolts = 980,
		UseMaterialColor = false,
		Color = Color3.fromRGB(38, 225, 145),
	},
} :: { [string]: PaintThemeSpec }

-- 9. Mã Giftcode Quà Tặng (Mỗi tài khoản nhập 1 lần)
export type GiftcodeSpec = {
	Code: string,
	RewardBolts: number,
	Description: string,
}

GameConfig.GIFTCODES = {
	DRAW1000 = {
		Code = "DRAW1000",
		RewardBolts = 120,
		Description = "Quà Chinh Phục Thung Lũng 1000M",
	},
	TITANCART = {
		Code = "TITANCART",
		RewardBolts = 90,
		Description = "Quà Kỹ Sư Chế Tạo Xe Titan",
	},
	ICE100 = {
		Code = "ICE100",
		RewardBolts = 100,
		Description = "Quà Update 1.1 - Khối Nam Châm Hút Vít & Hẻm Núi Băng Giá",
	},
	TURBO25 = {
		Code = "TURBO25",
		RewardBolts = 100,
		Description = "Quà Update 2.5 - Hút Gió Đua Nhóm & Sơn Khung Xe",
	},
	SPRING28 = {
		Code = "SPRING28",
		RewardBolts = 110,
		Description = "Quà Update 2.8 - Khối Lò Xo Nhảy, Đua Nước Rút Phòng & Lật Xe",
	},
	FRONT30 = {
		Code = "FRONT30",
		RewardBolts = 150,
		Description = "Quà Update 3.0 - Front-Page Edition: Cảnh Quan 5 Khu, Overdrive x1.6 & Air Combo",
	},
	GLOBAL31 = {
		Code = "GLOBAL31",
		RewardBolts = 120,
		Description = "Global EN/VI Edition Launch Gift (+120 Gold Bolts)",
	},
} :: { [string]: GiftcodeSpec }

-- 10. Nhiệm Vụ Ngày Quay Vòng Theo Ngày UTC (Tăng D1-D28 Retention)
export type DailyQuestSpec = {
	Id: string,
	Title: string,
	Target: number,
	RewardBolts: number,
	IsMaxMode: boolean,
}

GameConfig.DAILY_QUESTS = {
	LaunchCarts3 = {
		Id = "LaunchCarts3",
		Title = "Phóng Xe 3 Lượt Xuống Thung Lũng",
		Target = 3,
		RewardBolts = 60,
		IsMaxMode = false,
	},
	CollectRings2 = {
		Id = "CollectRings2",
		Title = "Ăn 2 Vòng Hào Quang / Kho Báu Băng",
		Target = 2,
		RewardBolts = 85,
		IsMaxMode = false,
	},
	Reach400M = {
		Id = "Reach400M",
		Title = "Chạm Mốc 400M Vượt Qua Cầu Gãy",
		Target = 400,
		RewardBolts = 110,
		IsMaxMode = true,
	},
} :: { [string]: DailyQuestSpec }

GameConfig.DAILY_QUEST_ORDER = { "LaunchCarts3", "CollectRings2", "Reach400M" }

-- 10b. Chuỗi Điểm Danh 7 Ngày (Thưởng tăng dần Ốc Vít Vàng, xoay vòng bền vững sau Ngày 7)
GameConfig.LOGIN_STREAK_REWARDS = { 35, 50, 70, 95, 125, 160, 220 }

-- 10b2. Thành Tựu Trọn Đời Kỹ Sư (Achievements — Nhận thưởng 1 lần/tài khoản, tương thích ngược hồ sơ cũ!)
export type AchievementSpec = {
	Id: string,
	Title: string,
	Target: number,
	RewardBolts: number,
	UnitLabel: string,
}

GameConfig.ACHIEVEMENTS = {
	FirstFinish1000M = {
		Id = "FirstFinish1000M",
		Title = "Chinh Phục Đài Vinh Quang 1,000M",
		Target = 1000,
		RewardBolts = 150,
		UnitLabel = "M",
	},
	SpeedrunUnder40s = {
		Id = "SpeedrunUnder40s",
		Title = "Tay Đua Siêu Thanh (Về Đích <= 40s)",
		Target = 1,
		RewardBolts = 180,
		UnitLabel = "",
	},
	RingCollector10 = {
		Id = "RingCollector10",
		Title = "Thợ Săn 10 Vòng Hào Quang / Băng",
		Target = 10,
		RewardBolts = 120,
		UnitLabel = "",
	},
	VeteranLauncher15 = {
		Id = "VeteranLauncher15",
		Title = "Kỹ Sư Kỳ Cựu (15 Lượt Phóng Xe)",
		Target = 15,
		RewardBolts = 100,
		UnitLabel = "",
	},
	FullGarage3Slots = {
		Id = "FullGarage3Slots",
		Title = "Chủ Nhân Gara Đủ 3 Bản Vẽ",
		Target = 3,
		RewardBolts = 90,
		UnitLabel = "",
	},
	FlameCollector2 = {
		Id = "FlameCollector2",
		Title = "Sưu Tầm Màu Lửa Phản Lực Nitro",
		Target = 2,
		RewardBolts = 110,
		UnitLabel = "",
	},
	OverdriveSurvivor = {
		Id = "OverdriveSurvivor",
		Title = "Chiến Binh OVERDRIVE (Chạm 500M Siêu Khó)",
		Target = 500,
		RewardBolts = 150,
		UnitLabel = "M",
	},
	PopularBuilder = {
		Id = "PopularBuilder",
		Title = "Nhà Thiết Kế Được Yêu Thích (3 Lượt 👍)",
		Target = 3,
		RewardBolts = 120,
		UnitLabel = "",
	},
} :: { [string]: AchievementSpec }

GameConfig.ACHIEVEMENT_ORDER = {
	"FirstFinish1000M",
	"SpeedrunUnder40s",
	"RingCollector10",
	"VeteranLauncher15",
	"FullGarage3Slots",
	"FlameCollector2",
	"OverdriveSurvivor",
	"PopularBuilder",
}

-- 10b3. Thử Thách Tuần Tự Động Theo Tuần UTC (Xoay vòng 3 thử thách mỗi 7 ngày, không cần cập nhật tay!)
export type WeeklyChallengeSpec = {
	Id: string,
	Title: string,
	Target: number,
	RewardBolts: number,
	UnitLabel: string,
}

GameConfig.WEEKLY_CHALLENGES = {
	{
		Id = "CompactBuilder600M",
		Title = "Xe Siêu Gọn (<=14 Khối) Chạm 600M",
		Target = 600,
		RewardBolts = 200,
		UnitLabel = "M",
	},
	{
		Id = "RingHunter3InOneRun",
		Title = "Ăn 3 Vòng Thưởng Trong 1 Lượt Chạy",
		Target = 3,
		RewardBolts = 200,
		UnitLabel = "",
	},
	{
		Id = "NoWarpIronRun800M",
		Title = "Thuần Kỹ Năng (Không Warp) Đạt 800M",
		Target = 800,
		RewardBolts = 200,
		UnitLabel = "M",
	},
} :: { WeeklyChallengeSpec }

function GameConfig.GetActiveWeeklyChallenge(weekKey: number): WeeklyChallengeSpec
	local count = #GameConfig.WEEKLY_CHALLENGES
	local idx = (math.max(0, math.floor(weekKey)) % count) + 1
	return GameConfig.WEEKLY_CHALLENGES[idx]
end

-- 10c. Sự Kiện Đường Đua Toàn Phòng (Live Track Events — Luân phiên mỗi 90s, kéo dài 30s)
export type LiveTrackEventSpec = {
	Id: string,
	Title: string,
	BannerText: string,
	DurationSec: number,
	AccentColor: Color3,
}

GameConfig.LIVE_TRACK_EVENT_INTERVAL_SEC = 90
GameConfig.LIVE_TRACK_EVENTS = {
	DoubleSkyRings = {
		Id = "DoubleSkyRings",
		Title = "Mưa Ốc Vít x2 Vòng Hào Quang!",
		BannerText = "SỰ KIỆN TOÀN PHÒNG (30s): CƠN MƯA ỐC VÍT — x2 THƯỞNG MỌI VÒNG HÀO QUANG & KHO BÁU BĂNG!",
		DurationSec = 30,
		AccentColor = Color3.fromRGB(255, 225, 65),
	},
	TailwindBoost = {
		Id = "TailwindBoost",
		Title = "Gió Thuận +20% Cánh Lượn & Sạc Nitro x1.5!",
		BannerText = "SỰ KIỆN TOÀN PHÒNG (30s): GIÓ THUẬN HẺM NÚI — +20% LỰC NÂNG CÁNH LƯỢN & SẠC NITRO x1.5!",
		DurationSec = 30,
		AccentColor = Color3.fromRGB(105, 235, 255),
	},
	OverchargeNitro = {
		Id = "OverchargeNitro",
		Title = "Siêu Phản Lực +25% Lực Đẩy Nitro!",
		BannerText = "SỰ KIỆN TOÀN PHÒNG (30s): SIÊU PHẢN LỰC — +25% LỰC ĐẨY NITRO CHO TOÀN BỘ XE!",
		DurationSec = 30,
		AccentColor = Color3.fromRGB(255, 130, 55),
	},
} :: { [string]: LiveTrackEventSpec }
GameConfig.LIVE_TRACK_EVENT_ORDER = { "DoubleSkyRings", "TailwindBoost", "OverchargeNitro" }

-- 10d. Sự Kiện Đua Nước Rút Phòng (Room Sprint — mời cả phòng phóng cùng lúc để tối ưu Hút Gió & tranh Top 1!)
GameConfig.ROOM_SPRINT = {
	InitialDelaySec = 45,
	IntervalSec = 150,
	CountdownSec = 15,
	DurationSec = 45,
	MinQualifyMeters = 250,
	WinnerRewardBolts = 50,
}

-- 11. Bộ Mã Hóa / Giải Mã Chia Sẻ Bản Vẽ 2D Nhanh (Định dạng ngắn gọn: DW1:323923...)
local COL_ENCODE_ALPHABET = "123456789ABC"

function GameConfig.EncodeBlueprintCode(cells: { { number } }): string
	local clean: { { number } } = {}
	local seen: { [string]: boolean } = {}
	for i = 1, math.min(#cells, 40) do
		local entry = cells[i]
		if type(entry) == "table" and #entry >= 3 then
			local c = math.floor(tonumber(entry[1]) or 0)
			local r = math.floor(tonumber(entry[2]) or 0)
			local t = math.floor(tonumber(entry[3]) or 0)
			local key = tostring(c) .. "_" .. tostring(r)
			if c >= 1 and c <= GameConfig.GRID_COLS and r >= 1 and r <= GameConfig.GRID_ROWS and t >= 1 and t <= 8 and not seen[key] then
				seen[key] = true
				table.insert(clean, { c, r, t })
			end
		end
	end
	table.sort(clean, function(a: { number }, b: { number }): boolean
		if a[1] ~= b[1] then
			return a[1] < b[1]
		end
		return a[2] < b[2]
	end)
	local tokens: { string } = {}
	for _, cell in ipairs(clean) do
		local cChar = string.sub(COL_ENCODE_ALPHABET, cell[1], cell[1])
		table.insert(tokens, cChar .. tostring(cell[2]) .. tostring(cell[3]))
	end
	return "DW1:" .. table.concat(tokens, "")
end

function GameConfig.DecodeBlueprintCode(rawCode: string, maxBlocks: number?): ({ { number } }?, string?)
	if typeof(rawCode) ~= "string" then
		return nil, "Mã bản vẽ không hợp lệ!"
	end
	if #rawCode > 256 then
		return nil, "Mã bản vẽ quá dài!"
	end
	local compact = string.upper((string.gsub(rawCode, "%s+", "")))
	if string.sub(compact, 1, 4) ~= "DW1:" then
		return nil, "Mã phải bắt đầu bằng DW1: (VD: DW1:323...)"
	end
	local body = string.sub(compact, 5)
	if #body < 9 or #body > 120 or (#body % 3) ~= 0 then
		return nil, "Độ dài mã bản vẽ không đúng chuẩn (3 đến 40 khối)!"
	end

	local quota = math.min(maxBlocks or GameConfig.VIP_MAX_BLOCKS, 40)
	local out: { { number } } = {}
	local occupied: { [string]: boolean } = {}
	local seatFound = false
	local wheelCount = 0
	local thrusterCount = 0
	local wingCount = 0
	local magnetCount = 0
	local bumperCount = 0
	local springCount = 0

	for idx = 1, #body, 3 do
		if #out >= quota then
			break
		end
		local cChar = string.sub(body, idx, idx)
		local rNum = tonumber(string.sub(body, idx + 1, idx + 1))
		local tNum = tonumber(string.sub(body, idx + 2, idx + 2))
		local col = string.find(COL_ENCODE_ALPHABET, cChar, 1, true)
		if not col or not rNum or not tNum then
			return nil, "Mã bản vẽ chứa ký tự bị hỏng!"
		end
		local row = math.floor(rNum)
		local cType = math.floor(tNum)
		if row < 1 or row > GameConfig.GRID_ROWS or cType < 1 or cType > 8 then
			return nil, "Mã bản vẽ chứa tọa độ hoặc loại khối không hợp lệ!"
		end
		local key = tostring(col) .. "_" .. tostring(row)
		if not occupied[key] then
			if cType == GameConfig.CELL_TYPES.Seat then
				occupied[key] = true
				if not seatFound then
					seatFound = true
					table.insert(out, { col, row, cType })
				else
					table.insert(out, { col, row, GameConfig.CELL_TYPES.Frame })
				end
			elseif cType == GameConfig.CELL_TYPES.Wheel then
				if wheelCount < GameConfig.MAX_WHEELS then
					wheelCount += 1
					occupied[key] = true
					table.insert(out, { col, row, cType })
				end
			elseif cType == GameConfig.CELL_TYPES.Thruster then
				if thrusterCount < GameConfig.MAX_THRUSTERS then
					thrusterCount += 1
					occupied[key] = true
					table.insert(out, { col, row, cType })
				end
			elseif cType == GameConfig.CELL_TYPES.GliderWing then
				if wingCount < GameConfig.MAX_GLIDER_WINGS then
					wingCount += 1
					occupied[key] = true
					table.insert(out, { col, row, cType })
				end
			elseif cType == GameConfig.CELL_TYPES.MagnetBlock then
				if magnetCount < GameConfig.MAX_MAGNET_BLOCKS then
					magnetCount += 1
					occupied[key] = true
					table.insert(out, { col, row, cType })
				end
			elseif cType == GameConfig.CELL_TYPES.BumperBlock then
				if bumperCount < GameConfig.MAX_BUMPER_BLOCKS then
					bumperCount += 1
					occupied[key] = true
					table.insert(out, { col, row, cType })
				end
			elseif cType == GameConfig.CELL_TYPES.SpringBlock then
				if springCount < GameConfig.MAX_SPRING_BLOCKS then
					springCount += 1
					occupied[key] = true
					table.insert(out, { col, row, cType })
				end
			elseif cType == GameConfig.CELL_TYPES.Frame then
				occupied[key] = true
				table.insert(out, { col, row, cType })
			end
		end
	end

	if #out < 3 then
		return nil, "Mã bản vẽ có ít hơn 3 khối hợp lệ!"
	end
	return out, nil
end

-- 12. Danh Hiệu Kỹ Sư Đóng Xe 3D Trên Đầu Nhân Vật
GameConfig.ENGINEER_RANKS = {
	{ MinBestM = 1000, Title = "Kỹ Sư Huyền Thoại 1000M" },
	{ MinBestM = 600, Title = "Bậc Thầy Chế Tạo Xe" },
	{ MinBestM = 250, Title = "Thợ Máy Thung Lũng" },
	{ MinBestM = 0, Title = "Tân Binh Vẽ Xe" },
}

-- 13. Âm Thanh 3D, Nhạc Nền Động & Phản Hồi UI Xưởng Chế Tạo
GameConfig.SOUNDS = {
	WeldBuild = "rbxassetid://9114488653",
	BlockSnap = "rbxassetid://9114487369",
	NitroRoar = "rbxassetid://9114223308",
	FinishFanfare = "rbxassetid://9119713951",
	RingChime = "rbxassetid://9119713951",
	UiPaint = "rbxassetid://9114488653",
	UiErase = "rbxassetid://9114487369",
	UiClick = "rbxassetid://9114488653",
	UiReward = "rbxassetid://9119713951",
	WorkshopBgm = "rbxassetid://1848354536",
}

-- 14. Hệ thống 5 Huy Hiệu Roblox (BadgeService - điền BadgeId thật từ Creator Hub sau)
export type BadgeSpec = {
	Id: number,
	Name: string,
	NameEn: string,
}

GameConfig.BADGES = {
	FirstCartLaunch = {
		Id = 0,
		Name = "Chuyến Phóng Xe Đầu Tiên",
		NameEn = "First Cart Launch",
	},
	Reach500M = {
		Id = 0,
		Name = "Vượt Mốc 500M Hẻm Núi",
		NameEn = "500M Canyon Survivor",
	},
	Reach1000M = {
		Id = 0,
		Name = "Chinh Phục Đài Vinh Quang 1,000M",
		NameEn = "1,000M Victory Conqueror",
	},
	MasterEngineer = {
		Id = 0,
		Name = "Kỹ Sư Chế Tạo Bậc Thầy",
		NameEn = "Master Cart Engineer",
	},
	SpeedDemon = {
		Id = 0,
		Name = "Ác Quỷ Tốc Độ Speedrun",
		NameEn = "Speedrun Demon",
	},
} :: { [string]: BadgeSpec }

-- 14b. Thưởng Chơi Cùng Bạn Bè (+10% / bạn cùng server, tối đa +30% Ốc Vít Vàng từ gameplay)
GameConfig.FRIEND_BONUS = {
	BonusPerFriend = 0.10,
	MaxBonus = 0.30,
	MaxFriendsCounted = 3,
}

return GameConfig
