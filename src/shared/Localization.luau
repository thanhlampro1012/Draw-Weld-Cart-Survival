--!strict
-- Hệ thống Song Ngữ Tự Động EN / VI cho Draw & Weld Cart Survival (Update 3.1 - Global Edition):
-- Tự nhận diện LocaleId (vi-* -> Tiếng Việt, quốc tế -> Tiếng Anh), cho phép đổi tức thì VI <-> EN 1 chạm!

local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")

export type LangCode = "vi" | "en"

local Localization = {}

local BIOME_TITLES: { { vi: string, en: string } } = {
	{ vi = "Khu 1: Dốc Phóng Thung Lũng (0-200M)", en = "Zone 1: Valley Launch Slope (0-200M)" },
	{ vi = "Khu 2: Cầu Gãy Vực Sâu - Đệm Phóng & Nitro [F]!", en = "Zone 2: Broken Bridges - Boost & Nitro [F]!" },
	{ vi = "Khu 3: Trục Nghiền Đá Vỡ Khung Xe", en = "Zone 3: Rock Crushers & Ice Shortcut" },
	{ vi = "Khu 4: Khe Dung Nham Nóng Chảy", en = "Zone 4: Molten Lava Canyon & Air Gates" },
	{ vi = "Khu 5: Nước Rút Đài Vinh Quang 1000M", en = "Zone 5: Victory Podium Sprint (1000M)" },
}

local UPGRADE_NAMES: { [string]: { vi: string, en: string } } = {
	IronFrameUpgrade = {
		vi = "Khung Thép Gia Cường (90 HP/Khối)",
		en = "Reinforced Steel Frame (90 HP/Block)",
	},
	InkQuotaUpgrade = {
		vi = "Bình Mực Thiết Kế Lớn (24 Khối Vẽ)",
		en = "Large Blueprint Ink Tank (24 Blocks)",
	},
	TurboNitroUpgrade = {
		vi = "Động Cơ Phản Lực Cấp 2 (+35% Nitro)",
		en = "Tier-2 Turbo Thrusters (+35% Nitro)",
	},
	ExtraGarageSlotUpgrade = {
		vi = "Mở Rộng Gara Khe 4 (Lưu Thêm Bản Vẽ)",
		en = "Unlock Garage Slot 4 (Extra Blueprint)",
	},
}

local FLAME_SKIN_NAMES: { [string]: { vi: string, en: string } } = {
	ClassicOrange = { vi = "Lửa Cam Cổ Điển", en = "Classic Orange" },
	PlasmaBlue = { vi = "Lửa Xanh Điện Tử", en = "Plasma Blue" },
	VoidPurple = { vi = "Lửa Tím Không Gian", en = "Void Purple" },
	EmeraldJet = { vi = "Lửa Lục Bảo", en = "Emerald Jet" },
}

local PAINT_THEME_NAMES: { [string]: { vi: string, en: string } } = {
	DefaultMaterial = { vi = "Màu Vật Liệu Gốc", en = "Default Material" },
	CyberCyan = { vi = "Sơn Xanh Cyber", en = "Cyber Cyan" },
	CrimsonRacer = { vi = "Sơn Đỏ Đua F1", en = "Crimson Racer" },
	ObsidianNeon = { vi = "Sơn Đen Carbon Neon", en = "Obsidian Carbon" },
	SolarGold = { vi = "Sơn Hoàng Kim Mặt Trời", en = "Solar Gold" },
	PlasmaEmerald = { vi = "Sơn Lục Bảo Plasma", en = "Plasma Emerald" },
}

local DAILY_QUEST_TITLES: { [string]: { vi: string, en: string } } = {
	LaunchCarts3 = {
		vi = "Phóng Xe 3 Lượt Xuống Thung Lũng",
		en = "Launch 3 Custom Carts Down the Canyon",
	},
	CollectRings2 = {
		vi = "Ăn 2 Vòng Hào Quang / Kho Báu Băng",
		en = "Collect 2 Sky Rings / Glacial Vaults",
	},
	Reach400M = {
		vi = "Chạm Mốc 400M Vượt Qua Cầu Gãy",
		en = "Reach 400M Across the Broken Bridges",
	},
}

local ACHIEVEMENT_TITLES: { [string]: { vi: string, en: string } } = {
	FirstFinish1000M = {
		vi = "Chinh Phục Đài Vinh Quang 1,000M",
		en = "Conquer the 1,000M Victory Podium",
	},
	SpeedrunUnder40s = {
		vi = "Tay Đua Siêu Thanh (Về Đích <= 40s)",
		en = "Supersonic Speedrunner (Finish <= 40s)",
	},
	RingCollector10 = {
		vi = "Thợ Săn 10 Vòng Hào Quang / Băng",
		en = "Collect 10 Sky Rings / Ice Vaults",
	},
	VeteranLauncher15 = {
		vi = "Kỹ Sư Kỳ Cựu (15 Lượt Phóng Xe)",
		en = "Veteran Engineer (15 Cart Launches)",
	},
	FullGarage3Slots = {
		vi = "Chủ Nhân Gara Đủ 3 Bản Vẽ",
		en = "Garage Collector (Save 3 Blueprints)",
	},
	FlameCollector2 = {
		vi = "Sưu Tầm Màu Lửa Phản Lực Nitro",
		en = "Nitro Flame Skin Collector (2+ Skins)",
	},
	OverdriveSurvivor = {
		vi = "Chiến Binh OVERDRIVE (Chạm 500M Siêu Khó)",
		en = "OVERDRIVE Survivor (Reach 500M Hardcore)",
	},
	PopularBuilder = {
		vi = "Nhà Thiết Kế Được Yêu Thích (3 Lượt 👍)",
		en = "Popular Cart Designer (3 👍 Likes)",
	},
}

local WEEKLY_TITLES: { [string]: { vi: string, en: string } } = {
	CompactBuilder600M = {
		vi = "Xe Siêu Gọn (<=14 Khối) Chạm 600M",
		en = "Compact Cart (<=14 Blocks) Reach 600M",
	},
	RingHunter3InOneRun = {
		vi = "Săn 3 Vòng Thưởng Trong 1 Lượt Phóng",
		en = "Collect 3 Sky/Ice Rings in 1 Run",
	},
	NoWarpIronRun800M = {
		vi = "Thuần Kỹ Năng (Không Warp) Đạt 800M",
		en = "Pure Skill (No Warp) Reach 800M",
	},
}

local LIVE_EVENT_TEXTS: { [string]: { TitleVi: string, TitleEn: string, BannerVi: string, BannerEn: string } } = {
	DoubleSkyRings = {
		TitleVi = "Mưa Ốc Vít x2 Vòng Hào Quang!",
		TitleEn = "Bolt Rain: x2 All Sky & Ice Rings!",
		BannerVi = "SỰ KIỆN TOÀN PHÒNG (30s): CƠN MƯA ỐC VÍT — x2 THƯỞNG MỌI VÒNG HÀO QUANG & KHO BÁU BĂNG!",
		BannerEn = "SERVER EVENT (30s): BOLT RAIN — x2 REWARDS FROM ALL SKY RINGS & ICE VAULTS!",
	},
	TailwindBoost = {
		TitleVi = "Gió Thuận +20% Cánh Lượn & Sạc Nitro x1.5!",
		TitleEn = "Tailwind: +20% Glider Lift & x1.5 Nitro!",
		BannerVi = "SỰ KIỆN TOÀN PHÒNG (30s): GIÓ THUẬN HẺM NÚI — +20% LỰC NÂNG CÁNH LƯỢN & SẠC NITRO x1.5!",
		BannerEn = "SERVER EVENT (30s): CANYON TAILWIND — +20% GLIDER LIFT & x1.5 NITRO RECHARGE!",
	},
	OverchargeNitro = {
		TitleVi = "Siêu Phản Lực +25% Lực Đẩy Nitro!",
		TitleEn = "Overcharge: +25% Nitro Thrust!",
		BannerVi = "SỰ KIỆN TOÀN PHÒNG (30s): SIÊU PHẢN LỰC — +25% LỰC ĐẨY NITRO CHO TOÀN BỘ XE!",
		BannerEn = "SERVER EVENT (30s): NITRO OVERCHARGE — +25% NITRO THRUST FOR ALL CARTS!",
	},
}

local GAMEPASS_NAMES: { [string]: { vi: string, en: string } } = {
	TitaniumBlueprintVIP = {
		vi = "Bản Vẽ Titan VIP (Khung 160 HP + 36 Khối + Khe 4)",
		en = "Titanium VIP Blueprint (160 HP + 36 Blocks + Slot 4)",
	},
	DoubleBoltsPass = {
		vi = "Nhân Đôi Ốc Vít Vàng (x2 Mọi Lần Phóng)",
		en = "Double Gold Bolts (x2 Every Run)",
	},
	MonsterWheelsPass = {
		vi = "Bánh Xe Địa Hình Khổng Lồ (+Tốc Độ & Vượt Đá)",
		en = "Monster Off-Road Wheels (+Speed & Grip)",
	},
}

function Localization.NormalizeLocale(localeId: string?): LangCode
	if type(localeId) == "string" and #localeId >= 2 then
		local prefix = string.lower(string.sub(localeId, 1, 2))
		if prefix == "vi" then
			return "vi"
		end
	end
	return "en"
end

function Localization.GetPlayerLang(player: Player): LangCode
	local pref = player:GetAttribute("PreferredLang")
	if pref == "vi" or pref == "en" then
		return pref
	end
	local ok, loc = pcall(function()
		return player.LocaleId
	end)
	return Localization.NormalizeLocale(if ok and type(loc) == "string" then loc else nil)
end

function Localization.GetClientLang(localPlayer: Player): LangCode
	local pref = localPlayer:GetAttribute("PreferredLang")
	if pref == "vi" or pref == "en" then
		return pref
	end
	local okLoc, sysLoc = pcall(function()
		return LocalizationService.RobloxLocaleId
	end)
	if okLoc and type(sysLoc) == "string" and #sysLoc >= 2 then
		return Localization.NormalizeLocale(sysLoc)
	end
	return Localization.GetPlayerLang(localPlayer)
end

function Localization.SetPlayerLang(player: Player, rawLang: unknown): LangCode?
	if rawLang == "vi" or rawLang == "en" then
		player:SetAttribute("PreferredLang", rawLang)
		return rawLang
	end
	return nil
end

function Localization.Pick(lang: LangCode, viText: string, enText: string): string
	return if lang == "vi" then viText else enText
end

function Localization.SendBanner(remote: RemoteEvent, player: Player, viMsg: string, enMsg: string, col: Color3?)
	local lang = Localization.GetPlayerLang(player)
	remote:FireClient(player, Localization.Pick(lang, viMsg, enMsg), col)
end

function Localization.BroadcastBanner(remote: RemoteEvent, viMsg: string, enMsg: string, col: Color3?)
	for _, plr in ipairs(Players:GetPlayers()) do
		local lang = Localization.GetPlayerLang(plr)
		remote:FireClient(plr, Localization.Pick(lang, viMsg, enMsg), col)
	end
end

function Localization.GetUpdateTitle(lang: LangCode): string
	return Localization.Pick(
		lang,
		"Update 3.1 - Bản Quốc Tế EN/VI, Cảnh Quan 5 Khu, Overdrive x1.6 & Combo Bay",
		"Update 3.1 - Global EN/VI, 5-Biome Scenery, Overdrive x1.6 & Air Combo"
	)
end

function Localization.GetBiomeTitle(index: number, lang: LangCode): string
	local item = BIOME_TITLES[index] or BIOME_TITLES[1]
	return if lang == "vi" then item.vi else item.en
end

function Localization.GetUpgradeName(upgId: string, lang: LangCode): string
	local item = UPGRADE_NAMES[upgId]
	if item then
		return if lang == "vi" then item.vi else item.en
	end
	return upgId
end

function Localization.GetFlameSkinName(skinId: string, lang: LangCode): string
	local item = FLAME_SKIN_NAMES[skinId]
	if item then
		return if lang == "vi" then item.vi else item.en
	end
	return skinId
end

function Localization.GetPaintThemeName(themeId: string, lang: LangCode): string
	local item = PAINT_THEME_NAMES[themeId]
	if item then
		return if lang == "vi" then item.vi else item.en
	end
	return themeId
end

function Localization.GetDailyQuestTitle(questId: string, lang: LangCode): string
	local item = DAILY_QUEST_TITLES[questId]
	if item then
		return if lang == "vi" then item.vi else item.en
	end
	return questId
end

function Localization.GetAchievementTitle(achId: string, lang: LangCode): string
	local item = ACHIEVEMENT_TITLES[achId]
	if item then
		return if lang == "vi" then item.vi else item.en
	end
	return achId
end

function Localization.GetWeeklyTitle(weeklyId: string, lang: LangCode): string
	local item = WEEKLY_TITLES[weeklyId]
	if item then
		return if lang == "vi" then item.vi else item.en
	end
	return weeklyId
end

function Localization.GetLiveEventTitle(evId: string, lang: LangCode): string?
	local item = LIVE_EVENT_TEXTS[evId]
	if not item then
		return nil
	end
	return if lang == "vi" then item.TitleVi else item.TitleEn
end

function Localization.GetLiveEventBanner(evId: string, lang: LangCode): string?
	local item = LIVE_EVENT_TEXTS[evId]
	if not item then
		return nil
	end
	return if lang == "vi" then item.BannerVi else item.BannerEn
end

function Localization.GetGamepassName(passKey: string, lang: LangCode): string
	local item = GAMEPASS_NAMES[passKey]
	if item then
		return if lang == "vi" then item.vi else item.en
	end
	return passKey
end

function Localization.GetRankTitle(bestMeters: number, lang: LangCode): string
	if bestMeters >= 1000 then
		return Localization.Pick(lang, "Kỹ Sư Huyền Thoại 1000M", "1000M Legendary Engineer")
	elseif bestMeters >= 600 then
		return Localization.Pick(lang, "Bậc Thầy Chế Tạo Xe", "Master Cart Builder")
	elseif bestMeters >= 250 then
		return Localization.Pick(lang, "Thợ Máy Thung Lũng", "Canyon Mechanic")
	end
	return Localization.Pick(lang, "Tân Binh Vẽ Xe", "Rookie Cart Builder")
end

local GRAPHICS_QUALITY_LABELS: { [number]: { vi: string, en: string } } = {
	[1] = { vi = "Thấp", en = "Low" },
	[2] = { vi = "Vừa", en = "Medium" },
	[3] = { vi = "Cao", en = "High" },
}

function Localization.GetGraphicsQualityLabel(level: number, lang: LangCode): string
	local clamped = math.clamp(math.floor(level), 1, 3)
	local item = GRAPHICS_QUALITY_LABELS[clamped] or GRAPHICS_QUALITY_LABELS[2]
	return if lang == "vi" then item.vi else item.en
end

function Localization.GetGraphicsRowLabel(lang: LangCode): string
	return Localization.Pick(lang, "Đồ Họa", "Graphics")
end

return Localization
