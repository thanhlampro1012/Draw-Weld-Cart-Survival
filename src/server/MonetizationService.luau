--!strict
-- Xử lý Cửa hàng Nâng cấp Kỹ sư bằng Ốc Vít Vàng + Thanh toán Robux an toàn cho Draw & Weld Cart Survival:
-- 1. Cooldown chống spam 0.35s mỗi người chơi.
-- 2. Đồng bộ trực tiếp số dư Ốc Vít Vàng & Bản vẽ đã lưu (SavedBlueprint) về Client khi vào game.
-- 3. Chặn mua nhầm Tên Lửa Đẩy Vọt khi chưa xuất xưởng hoặc khi đã sát vạch đích 1,000M.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local MonetizationConfig = require(Shared:WaitForChild("MonetizationConfig"))
local RemotesInit = require(Shared:WaitForChild("RemotesInit"))

local ServerFolder = script.Parent :: Instance
local DataManager = require(ServerFolder:WaitForChild("DataManager"))
local AnalyticsTracker = require(ServerFolder:WaitForChild("AnalyticsTracker"))
local CartBuilderService = require(ServerFolder:WaitForChild("CartBuilderService"))

local MonetizationService = {}

local lastShopReqClock: { [Player]: number } = {}
local lastGiftcodeClock: { [Player]: number } = {}

local function checkShopRateLimit(player: Player): boolean
	local now = os.clock()
	if lastShopReqClock[player] and (now - lastShopReqClock[player]) < 0.35 then
		return false
	end
	lastShopReqClock[player] = now
	return true
end

function MonetizationService.CleanupPlayer(player: Player)
	lastShopReqClock[player] = nil
	lastGiftcodeClock[player] = nil
end

function MonetizationService.SyncPerks(player: Player, includeSavedBlueprint: boolean?)
	local prof = DataManager.GetProfile(player)
	if not prof then
		return
	end
	CartBuilderService.RefreshEngineerBadge(player)

	local maxBlocks = DataManager.GetMaxBlocksForPlayer(
		player,
		GameConfig.BASE_MAX_BLOCKS,
		GameConfig.UPGRADED_MAX_BLOCKS,
		GameConfig.VIP_MAX_BLOCKS
	)
	local matKey = DataManager.GetMaterialTierForPlayer(player)
	local matSpec = GameConfig.MATERIALS[matKey] or GameConfig.MATERIALS.Wood
	local equippedPaint = DataManager.GetEquippedPaintTheme(player)
	local paintSpec = GameConfig.PAINT_THEMES[equippedPaint]
	local previewColor = if paintSpec and not paintSpec.UseMaterialColor then paintSpec.Color else matSpec.Color

	RemotesInit.GetEvent("PlayerPerksSync"):FireClient(player, {
		MaxBlocks = maxBlocks,
		MaterialName = matSpec.DisplayName,
		MaterialColor = previewColor,
		GoldBolts = prof.GoldBolts,
		BestMeters = math.floor(prof.BestMeters),
		BestFinishTimeSec = prof.BestFinishTimeSec,
		HasIron = prof.HasIronFrame,
		HasInk = prof.HasInkUpgrade,
		HasVIP = prof.HasTitaniumVIP,
		HasDoubleBolts = prof.HasDoubleBolts,
		HasMonsterWheels = prof.HasMonsterWheels,
		HasTurbo = prof.HasTurboNitro,
		HasExtraGarage = prof.HasExtraGarageSlot or prof.HasTitaniumVIP,
		UnlockedSlots = DataManager.GetUnlockedSlotCount(player),
		BestOverdriveMeters = math.floor(prof.BestOverdriveMeters),
		TotalLikesReceived = math.floor(prof.TotalLikesReceived),
		SavedBlueprint = if includeSavedBlueprint and #prof.SavedBlueprint >= 3 then prof.SavedBlueprint else nil,
		BlueprintSlots = DataManager.GetBlueprintSlotsCopy(player),
		OwnedFlameSkins = DataManager.GetOwnedFlameSkinsCopy(player),
		EquippedFlameSkin = DataManager.GetEquippedFlameSkin(player),
		OwnedPaintThemes = DataManager.GetOwnedPaintThemesCopy(player),
		EquippedPaintTheme = equippedPaint,
		DailyQuests = DataManager.GetDailyQuestSnapshot(player),
		LoginStreak = DataManager.GetLoginStreakSnapshot(player, GameConfig.LOGIN_STREAK_REWARDS),
		Achievements = DataManager.GetAchievementSnapshot(player),
		WeeklyChallenge = DataManager.GetWeeklyChallengeSnapshot(player),
		AssignedBayOrigin = CartBuilderService.GetBayOriginForPlayer(player),
	})
end

function MonetizationService.GrantGamepass(player: Player, passKey: string, silentIfAlreadyOwned: boolean?)
	local prof = DataManager.GetProfile(player)
	if not prof then
		return
	end

	local alreadyOwned = false
	if passKey == "TitaniumBlueprintVIP" then
		alreadyOwned = prof.HasTitaniumVIP
		prof.HasTitaniumVIP = true
	elseif passKey == "DoubleBoltsPass" then
		alreadyOwned = prof.HasDoubleBolts
		prof.HasDoubleBolts = true
	elseif passKey == "MonsterWheelsPass" then
		alreadyOwned = prof.HasMonsterWheels
		prof.HasMonsterWheels = true
	else
		return
	end

	MonetizationService.SyncPerks(player, false)
	if alreadyOwned and silentIfAlreadyOwned then
		return
	end
	local passInfo = MonetizationConfig.GAMEPASSES[passKey]
	local displayLabel = if passInfo then passInfo.DisplayName else passKey
	RemotesInit.GetEvent("GameBannerAlert"):FireClient(
		player,
		"Đã kích hoạt bản quyền Kỹ Sư VIP: " .. displayLabel,
		Color3.fromRGB(95, 240, 145)
	)
end

function MonetizationService.CheckOwnedPasses(player: Player)
	for passKey, info in pairs(MonetizationConfig.GAMEPASSES) do
		if info.Id > 0 then
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, info.Id)
			end)
			if ok and owns then
				MonetizationService.GrantGamepass(player, passKey, true)
			end
		end
	end
end

function MonetizationService.ExecuteProductReward(player: Player, rewardAction: string): boolean
	if rewardAction == "Grant300Bolts" then
		local granted = DataManager.AddBolts(player, 300)
		local prof = DataManager.GetProfile(player)
		if granted > 0 and prof then
			AnalyticsTracker.LogBoltsSource(player, granted, prof.GoldBolts, "IAP", "BoltPack300")
		end
		MonetizationService.SyncPerks(player, false)
		RemotesInit.GetEvent("GameBannerAlert"):FireClient(
			player,
			"Đã cộng +300 Ốc Vít Vàng vào kho chế tạo!",
			Color3.fromRGB(255, 215, 70)
		)
		return true
	elseif rewardAction == "RefillNitroAndHealBlocks" then
		if CartBuilderService.RefillAndHealActiveCart(player) then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Đã nạp đầy 100% Bình Nitro & Hàn cứng lại toàn bộ khối xe đang chạy!",
				Color3.fromRGB(95, 245, 255)
			)
			return true
		else
			-- Dự phòng nếu xe vừa vỡ đúng tích tắc thanh toán: hoàn bù +180 Ốc Vít Vàng để không mất quyền lợi!
			local granted = DataManager.AddBolts(player, 180)
			local prof = DataManager.GetProfile(player)
			if granted > 0 and prof then
				AnalyticsTracker.LogBoltsSource(player, granted, prof.GoldBolts, "IAP", "RefillNitroFallback")
			end
			MonetizationService.SyncPerks(player, false)
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				string.format("Xe vừa về xưởng nên gói Hàn Xe được quy đổi thành +%d Ốc Vít Vàng!", granted),
				Color3.fromRGB(255, 215, 75)
			)
			return true
		end
	elseif rewardAction == "RocketBoostForward" then
		if CartBuilderService.RocketWarpForward(player) then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"TÊN LỬA ĐẨY SIÊU TỐC! Bay vọt +150M qua khu vực nguy hiểm!",
				Color3.fromRGB(255, 165, 55)
			)
			return true
		else
			local granted = DataManager.AddBolts(player, 220)
			local prof = DataManager.GetProfile(player)
			if granted > 0 and prof then
				AnalyticsTracker.LogBoltsSource(player, granted, prof.GoldBolts, "IAP", "RocketBoostFallback")
			end
			MonetizationService.SyncPerks(player, false)
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				string.format("Xe đã rời đường đua nên Tên Lửa Đẩy được quy đổi thành +%d Ốc Vít Vàng!", granted),
				Color3.fromRGB(255, 215, 75)
			)
			return true
		end
	end
	return false
end

function MonetizationService.Init()
	-- 1. Nâng cấp F2P bằng Ốc Vít Vàng
	RemotesInit.GetEvent("BuyUpgradeRequest").OnServerEvent:Connect(function(player: Player, upgId: any)
		if typeof(upgId) ~= "string" or #upgId == 0 or #upgId > 64 or not checkShopRateLimit(player) then
			return
		end
		local spec = GameConfig.UPGRADES[upgId]
		local prof = DataManager.GetProfile(player)
		if not spec or not prof then
			return
		end

		if (upgId == "IronFrameUpgrade" and (prof.HasIronFrame or prof.HasTitaniumVIP))
			or (upgId == "InkQuotaUpgrade" and (prof.HasInkUpgrade or prof.HasTitaniumVIP))
			or (upgId == "TurboNitroUpgrade" and prof.HasTurboNitro)
			or (upgId == "ExtraGarageSlotUpgrade" and (prof.HasExtraGarageSlot or prof.HasTitaniumVIP))
		then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Bạn đã mở khóa công nghệ chế tạo này (hoặc bản cao hơn) rồi!",
				Color3.fromRGB(115, 225, 255)
			)
			return
		end

		if not DataManager.SpendBolts(player, spec.CostBolts) then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				string.format("Chưa đủ Ốc Vít Vàng! Cần %d Ốc Vít (Hiện có: %d).", spec.CostBolts, prof.GoldBolts),
				Color3.fromRGB(255, 95, 85)
			)
			return
		end

		if upgId == "IronFrameUpgrade" then
			prof.HasIronFrame = true
		elseif upgId == "InkQuotaUpgrade" then
			prof.HasInkUpgrade = true
		elseif upgId == "TurboNitroUpgrade" then
			prof.HasTurboNitro = true
		elseif upgId == "ExtraGarageSlotUpgrade" then
			prof.HasExtraGarageSlot = true
		end

		AnalyticsTracker.LogBoltsSink(player, spec.CostBolts, prof.GoldBolts, "Shop", upgId)
		AnalyticsTracker.LogOnboardingStep(player, 4, "BoughtFirstWorkshopUpgrade")
		MonetizationService.SyncPerks(player, false)
		DataManager.SavePlayer(player)
		RemotesInit.GetEvent("GameBannerAlert"):FireClient(
			player,
			"Đã nâng cấp Xưởng Đóng Xe: " .. spec.DisplayName,
			Color3.fromRGB(95, 240, 145)
		)
	end)

	-- 1b. Mở khóa bằng Ốc Vít Vàng hoặc Trang bị Màu Lửa Phản Lực Nitro (FLAME_SKINS)
	RemotesInit.GetEvent("FlameSkinRequest").OnServerEvent:Connect(function(player: Player, skinId: any)
		if typeof(skinId) ~= "string" or #skinId == 0 or #skinId > 64 or not checkShopRateLimit(player) then
			return
		end
		local spec = GameConfig.FLAME_SKINS[skinId]
		local prof = DataManager.GetProfile(player)
		if not spec or not prof then
			return
		end

		if DataManager.HasFlameSkin(player, skinId) then
			if DataManager.GetEquippedFlameSkin(player) == skinId then
				RemotesInit.GetEvent("GameBannerAlert"):FireClient(
					player,
					"Xe của bạn đang sử dụng màu lửa [" .. spec.DisplayName .. "] rồi!",
					Color3.fromRGB(130, 225, 255)
				)
				return
			end
			DataManager.EquipFlameSkin(player, skinId)
			CartBuilderService.RefreshActiveCartFlameSkin(player)
			DataManager.RequestSavePlayer(player)
			MonetizationService.SyncPerks(player, false)
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Đã trang bị màu lửa Nitro: " .. spec.DisplayName .. "!",
				Color3.fromRGB(115, 235, 255)
			)
			return
		end

		if spec.CostBolts > 0 and not DataManager.SpendBolts(player, spec.CostBolts) then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				string.format("Chưa đủ Ốc Vít Vàng mở khóa [%s]! Cần %d Ốc Vít (Hiện có: %d).", spec.DisplayName, spec.CostBolts, prof.GoldBolts),
				Color3.fromRGB(255, 95, 85)
			)
			return
		end

		DataManager.UnlockAndEquipFlameSkin(player, skinId)
		if spec.CostBolts > 0 then
			AnalyticsTracker.LogBoltsSink(player, spec.CostBolts, prof.GoldBolts, "Shop", "FlameSkin_" .. skinId)
		end
		CartBuilderService.RefreshActiveCartFlameSkin(player)
		DataManager.SavePlayer(player)
		MonetizationService.SyncPerks(player, false)
		RemotesInit.GetEvent("GameBannerAlert"):FireClient(
			player,
			"Đã mở khóa & trang bị màu lửa Nitro: " .. spec.DisplayName .. "!",
			Color3.fromRGB(95, 240, 145)
		)
	end)

	-- 1b2. Mở khóa bằng Ốc Vít Vàng hoặc Trang bị Sơn Khung Xe (PAINT_THEMES)
	RemotesInit.GetEvent("PaintThemeRequest").OnServerEvent:Connect(function(player: Player, themeId: any)
		if typeof(themeId) ~= "string" or #themeId == 0 or #themeId > 64 or not checkShopRateLimit(player) then
			return
		end
		local spec = GameConfig.PAINT_THEMES[themeId]
		local prof = DataManager.GetProfile(player)
		if not spec or not prof then
			return
		end

		if DataManager.HasPaintTheme(player, themeId) then
			if DataManager.GetEquippedPaintTheme(player) == themeId then
				RemotesInit.GetEvent("GameBannerAlert"):FireClient(
					player,
					"Khung xe của bạn đang dùng [" .. spec.DisplayName .. "] rồi!",
					Color3.fromRGB(130, 225, 255)
				)
				return
			end
			DataManager.EquipPaintTheme(player, themeId)
			CartBuilderService.RefreshActiveCartPaintTheme(player)
			DataManager.RequestSavePlayer(player)
			MonetizationService.SyncPerks(player, false)
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Đã đổi sơn khung xe: " .. spec.DisplayName .. "!",
				Color3.fromRGB(115, 235, 255)
			)
			return
		end

		if spec.CostBolts > 0 and not DataManager.SpendBolts(player, spec.CostBolts) then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				string.format("Chưa đủ Ốc Vít Vàng mở khóa [%s]! Cần %d Ốc Vít (Hiện có: %d).", spec.DisplayName, spec.CostBolts, prof.GoldBolts),
				Color3.fromRGB(255, 95, 85)
			)
			return
		end

		DataManager.UnlockAndEquipPaintTheme(player, themeId)
		if spec.CostBolts > 0 then
			AnalyticsTracker.LogBoltsSink(player, spec.CostBolts, prof.GoldBolts, "Shop", "PaintTheme_" .. themeId)
		end
		CartBuilderService.RefreshActiveCartPaintTheme(player)
		DataManager.SavePlayer(player)
		MonetizationService.SyncPerks(player, false)
		RemotesInit.GetEvent("GameBannerAlert"):FireClient(
			player,
			"Đã mở khóa & sơn khung xe: " .. spec.DisplayName .. "!",
			Color3.fromRGB(95, 240, 145)
		)
	end)

	-- 1c. Xác thực Giftcode trên Server (Mỗi tài khoản nhập 1 lần, lưu RedeemedCodes vào DataStore)
	RemotesInit.GetEvent("RedeemGiftcodeRequest").OnServerEvent:Connect(function(player: Player, rawCode: any)
		local now = os.clock()
		if lastGiftcodeClock[player] and (now - lastGiftcodeClock[player]) < 1.0 then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Vui lòng đợi 1 giây trước khi nhập mã Giftcode tiếp theo!",
				Color3.fromRGB(255, 195, 90)
			)
			return
		end
		if typeof(rawCode) ~= "string" or #rawCode == 0 or #rawCode > 32 then
			return
		end
		local prof = DataManager.GetProfile(player)
		if not prof then
			return
		end

		lastGiftcodeClock[player] = now
		local trimmed = string.match(rawCode, "^%s*(.-)%s*$") or ""
		local code = string.upper(trimmed)
		local spec = GameConfig.GIFTCODES[code]
		if not spec then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Mã Giftcode không tồn tại hoặc đã hết hạn!",
				Color3.fromRGB(255, 100, 90)
			)
			return
		end

		if DataManager.HasRedeemedCode(player, code) then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				string.format("Tài khoản của bạn đã nhận mã [%s] trước đó rồi!", code),
				Color3.fromRGB(255, 200, 95)
			)
			return
		end

		DataManager.MarkCodeRedeemed(player, code)
		local granted = DataManager.AddBolts(player, spec.RewardBolts, true)
		if granted > 0 then
			AnalyticsTracker.LogBoltsSource(player, granted, prof.GoldBolts, "TimedReward", "Giftcode_" .. code)
		end
		DataManager.SavePlayer(player)
		MonetizationService.SyncPerks(player, false)
		RemotesInit.GetEvent("GameBannerAlert"):FireClient(
			player,
			string.format("Nhập mã [%s] thành công! Nhận ngay +%d Ốc Vít Vàng!", code, granted),
			Color3.fromRGB(95, 245, 145)
		)
	end)

	-- 1d. Nhận thưởng Nhiệm Vụ Ngày (Daily Quests)
	RemotesInit.GetEvent("ClaimDailyQuestRequest").OnServerEvent:Connect(function(player: Player, questId: any)
		if typeof(questId) ~= "string" or #questId == 0 or #questId > 64 or not checkShopRateLimit(player) then
			return
		end
		local spec = GameConfig.DAILY_QUESTS[questId]
		local prof = DataManager.GetProfile(player)
		if not spec or not prof then
			return
		end
		if not DataManager.ClaimDailyQuest(player, questId, spec.Target) then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Nhiệm vụ ngày này chưa hoàn thành hoặc bạn đã nhận thưởng hôm nay rồi!",
				Color3.fromRGB(255, 195, 95)
			)
			return
		end

		local granted = DataManager.AddBolts(player, spec.RewardBolts, true)
		if granted > 0 then
			AnalyticsTracker.LogBoltsSource(player, granted, prof.GoldBolts, "TimedReward", "DailyQuest_" .. questId)
		end
		DataManager.SavePlayer(player)
		MonetizationService.SyncPerks(player, false)
		RemotesInit.GetEvent("GameBannerAlert"):FireClient(
			player,
			string.format("Nhận thưởng Nhiệm Vụ Ngày [%s]: +%d Ốc Vít Vàng!", spec.Title, granted),
			Color3.fromRGB(95, 245, 145)
		)
	end)

	-- 1e. Nhận thưởng Chuỗi Điểm Danh 7 Ngày (7-Day Login Streak)
	RemotesInit.GetEvent("ClaimLoginStreakRequest").OnServerEvent:Connect(function(player: Player)
		if not checkShopRateLimit(player) then
			return
		end
		local prof = DataManager.GetProfile(player)
		if not prof then
			return
		end
		local claimedOk, rewardBolts, newStreak, rewardDay = DataManager.ClaimLoginStreak(player, GameConfig.LOGIN_STREAK_REWARDS)
		if not claimedOk then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Bạn đã điểm danh nhận quà hôm nay rồi! Quay lại vào ngày mai để giữ chuỗi nhé!",
				Color3.fromRGB(255, 200, 95)
			)
			return
		end

		local granted = DataManager.AddBolts(player, rewardBolts, true)
		if granted > 0 then
			AnalyticsTracker.LogBoltsSource(
				player,
				granted,
				prof.GoldBolts,
				"TimedReward",
				"LoginStreak_Day" .. tostring(rewardDay)
			)
		end
		DataManager.SavePlayer(player)
		MonetizationService.SyncPerks(player, false)
		RemotesInit.GetEvent("GameBannerAlert"):FireClient(
			player,
			string.format("ĐIỂM DANH NGÀY %d (Chuỗi %d ngày)! Nhận ngay +%d Ốc Vít Vàng!", rewardDay, newStreak, granted),
			Color3.fromRGB(255, 225, 75)
		)
	end)

	-- 1f. Nhận thưởng Thành Tựu Trọn Đời Kỹ Sư (Achievements — 1 lần/tài khoản)
	RemotesInit.GetEvent("ClaimAchievementRequest").OnServerEvent:Connect(function(player: Player, achId: any)
		if typeof(achId) ~= "string" or #achId == 0 or #achId > 64 or not checkShopRateLimit(player) then
			return
		end
		local spec = GameConfig.ACHIEVEMENTS[achId]
		local prof = DataManager.GetProfile(player)
		if not spec or not prof then
			return
		end
		if not DataManager.ClaimAchievement(player, achId) then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Thành tựu này chưa đạt điều kiện hoặc bạn đã nhận thưởng trước đó rồi!",
				Color3.fromRGB(255, 195, 95)
			)
			return
		end

		local granted = DataManager.AddBolts(player, spec.RewardBolts, true)
		if granted > 0 then
			AnalyticsTracker.LogBoltsSource(player, granted, prof.GoldBolts, "TimedReward", "Achievement_" .. achId)
		end
		DataManager.SavePlayer(player)
		MonetizationService.SyncPerks(player, false)
		RemotesInit.GetEvent("GameBannerAlert"):FireClient(
			player,
			string.format("NHẬN THÀNH TỰU [%s]: +%d Ốc Vít Vàng!", spec.Title, granted),
			Color3.fromRGB(255, 225, 75)
		)
	end)

	-- 1g. Nhận thưởng Thử Thách Tuần UTC tự động (1 lần/tuần UTC)
	RemotesInit.GetEvent("ClaimWeeklyChallengeRequest").OnServerEvent:Connect(function(player: Player)
		if not checkShopRateLimit(player) then
			return
		end
		local prof = DataManager.GetProfile(player)
		if not prof then
			return
		end
		local wSnap = DataManager.GetWeeklyChallengeSnapshot(player)
		local spec = GameConfig.GetActiveWeeklyChallenge(wSnap.WeekKey)
		if not DataManager.ClaimWeeklyChallenge(player, spec.Target) then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(
				player,
				"Thử Thách Tuần này chưa hoàn thành hoặc bạn đã nhận thưởng tuần này rồi!",
				Color3.fromRGB(255, 195, 95)
			)
			return
		end
		local granted = DataManager.AddBolts(player, spec.RewardBolts, true)
		if granted > 0 then
			AnalyticsTracker.LogBoltsSource(player, granted, prof.GoldBolts, "TimedReward", "Weekly_" .. spec.Id)
		end
		DataManager.SavePlayer(player)
		MonetizationService.SyncPerks(player, false)
		RemotesInit.GetEvent("GameBannerAlert"):FireClient(
			player,
			string.format("THỬ THÁCH TUẦN HOÀN TẤT [%s]! Nhận ngay +%d Ốc Vít Vàng!", spec.Title, granted),
			Color3.fromRGB(115, 245, 255)
		)
	end)

	-- 2. Thanh toán Gamepass & Developer Products (Có chống mua nhầm khi chưa phóng xe hoặc sát đích!)
	RemotesInit.GetEvent("ShopPurchaseRequest").OnServerEvent:Connect(function(player: Player, kind: any, key: any)
		if typeof(kind) ~= "string" or typeof(key) ~= "string" or #kind == 0 or #kind > 32 or #key == 0 or #key > 64 or not checkShopRateLimit(player) then
			return
		end
		local prof = DataManager.GetProfile(player)
		if not prof then
			return
		end
		local studioFree = MonetizationConfig.DEV_FREE_TEST_IN_STUDIO and RunService:IsStudio()

		if kind == "Gamepass" then
			local info = MonetizationConfig.GAMEPASSES[key]
			if not info then
				return
			end
			if (key == "TitaniumBlueprintVIP" and prof.HasTitaniumVIP)
				or (key == "DoubleBoltsPass" and prof.HasDoubleBolts)
				or (key == "MonsterWheelsPass" and prof.HasMonsterWheels)
			then
				RemotesInit.GetEvent("GameBannerAlert"):FireClient(
					player,
					"Bạn đã sở hữu gói Kỹ Sư VIP này rồi!",
					Color3.fromRGB(115, 225, 255)
				)
				return
			end
			if studioFree then
				MonetizationService.GrantGamepass(player, key)
			elseif info.Id <= 0 then
				RemotesInit.GetEvent("GameBannerAlert"):FireClient(
					player,
					"Gói VIP này đang chờ cập nhật ID trên Roblox Creator Hub!",
					Color3.fromRGB(255, 200, 95)
				)
			else
				MarketplaceService:PromptGamePassPurchase(player, info.Id)
			end
		elseif kind == "Product" then
			local info = MonetizationConfig.PRODUCTS[key]
			if not info then
				return
			end
			if (key == "MidRunFullRepairNitro" or key == "SuperRocketWarp") and not CartBuilderService.GetActiveCart(player) then
				RemotesInit.GetEvent("GameBannerAlert"):FireClient(
					player,
					"Hãy bấm [PHÓNG XE] ra đường đua trước khi kích hoạt trợ lực trên đường!",
					Color3.fromRGB(255, 205, 90)
				)
				return
			end
			if key == "SuperRocketWarp" and not CartBuilderService.CanUseRocketWarp(player) then
				RemotesInit.GetEvent("GameBannerAlert"):FireClient(
					player,
					"Xe của bạn đã ở ngay trước cổng đích 1000M rồi, không cần tốn Tên Lửa Đẩy nữa!",
					Color3.fromRGB(255, 205, 90)
				)
				return
			end
			if studioFree then
				MonetizationService.ExecuteProductReward(player, info.RewardAction)
			elseif info.Id <= 0 then
				RemotesInit.GetEvent("GameBannerAlert"):FireClient(
					player,
					"Gói sản phẩm này đang chờ cập nhật ID trên Roblox Creator Hub!",
					Color3.fromRGB(255, 200, 95)
				)
			else
				MarketplaceService:PromptProductPurchase(player, info.Id)
			end
		end
	end)

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if not purchased then
			return
		end
		for passKey, info in pairs(MonetizationConfig.GAMEPASSES) do
			if info.Id > 0 and info.Id == passId then
				MonetizationService.GrantGamepass(player, passKey)
				DataManager.SavePlayer(player)
			end
		end
	end)

	MarketplaceService.ProcessReceipt = function(receipt)
		local buyer = Players:GetPlayerByUserId(receipt.PlayerId)
		local prof = if buyer then DataManager.GetProfile(buyer) else nil
		if not buyer or not prof or not prof.LoadedFromStore then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end

		local pId = tostring(receipt.PurchaseId)
		if DataManager.HasProcessedReceipt(buyer, pId) then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end

		local matchedAction: string? = nil
		for _, info in pairs(MonetizationConfig.PRODUCTS) do
			if info.Id > 0 and info.Id == receipt.ProductId then
				matchedAction = info.RewardAction
				break
			end
		end

		if not matchedAction then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end

		if MonetizationService.ExecuteProductReward(buyer, matchedAction) then
			DataManager.MarkReceiptProcessed(buyer, pId)
			local savedOk = DataManager.SavePlayer(buyer)
			if not savedOk then
				warn("[MonetizationService] Luu bien lai cham cho " .. buyer.Name .. ", len lich thu luu lai.")
				DataManager.RequestSavePlayer(buyer)
			end
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
end

return MonetizationService
