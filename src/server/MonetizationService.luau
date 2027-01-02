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
local Localization = require(Shared:WaitForChild("Localization"))
local MonetizationConfig = require(Shared:WaitForChild("MonetizationConfig"))
local RemotesInit = require(Shared:WaitForChild("RemotesInit"))

local DataManager = require(script.Parent:WaitForChild("DataManager"))
local AnalyticsTracker = require(script.Parent:WaitForChild("AnalyticsTracker"))
local CartBuilderService = require(script.Parent:WaitForChild("CartBuilderService"))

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
		GoldBolts = DataManager.GetAvailableBolts(player),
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
		GraphicsQuality = DataManager.GetGraphicsQuality(player),
		FriendCount = DataManager.GetFriendCount(player),
		FriendBonusPct = math.floor(DataManager.GetFriendBonusRatio(player) * 100 + 0.5),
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
	local bannerRemote = RemotesInit.GetEvent("GameBannerAlert")
	local lang = Localization.GetPlayerLang(player)
	local labelVi = Localization.GetGamepassName(passKey, "vi")
	local labelEn = Localization.GetGamepassName(passKey, "en")
	bannerRemote:FireClient(
		player,
		Localization.Pick(lang, "Đã kích hoạt bản quyền Kỹ Sư VIP: " .. labelVi, "Activated VIP Pass: " .. labelEn),
		Color3.fromRGB(95, 240, 145)
	)
end

function MonetizationService.CheckOwnedPasses(player: Player)
	for passKey, info in pairs(MonetizationConfig.GAMEPASSES) do
		if player.Parent ~= Players then
			return
		end
		if info.Id > 0 then
			local owns = false
			for attempt = 1, 3 do
				local ok, res = pcall(function()
					return MarketplaceService:UserOwnsGamePassAsync(player.UserId, info.Id)
				end)
				if ok then
					owns = res == true
					break
				end
				if attempt < 3 then
					task.wait(0.5 * attempt)
				end
			end
			if owns and player.Parent == Players then
				MonetizationService.GrantGamepass(player, passKey, true)
			end
		end
	end
end

function MonetizationService.ExecuteProductReward(player: Player, rewardAction: string): boolean
	local bannerRemote = RemotesInit.GetEvent("GameBannerAlert")
	if rewardAction == "Grant300Bolts" then
		local granted = DataManager.AddBolts(player, 300, true)
		local prof = DataManager.GetProfile(player)
		if granted > 0 and prof then
			AnalyticsTracker.LogBoltsSource(player, granted, prof.GoldBolts, "IAP", "BoltPack300")
		end
		MonetizationService.SyncPerks(player, false)
		Localization.SendBanner(
			bannerRemote,
			player,
			string.format("Đã cộng +%d Ốc Vít Vàng vào kho chế tạo!", granted),
			string.format("Added +%d Gold Bolts to your workshop!", granted),
			Color3.fromRGB(255, 215, 70)
		)
		return true
	elseif rewardAction == "RefillNitroAndHealBlocks" then
		if CartBuilderService.RefillAndHealActiveCart(player) then
			Localization.SendBanner(
				bannerRemote,
				player,
				"Đã nạp đầy 100% Bình Nitro & Hàn cứng lại toàn bộ khối xe đang chạy!",
				"Refilled 100% Nitro & fully repaired all cart blocks!",
				Color3.fromRGB(95, 245, 255)
			)
			return true
		else
			local granted = DataManager.AddBolts(player, 180, true)
			local prof = DataManager.GetProfile(player)
			if granted > 0 and prof then
				AnalyticsTracker.LogBoltsSource(player, granted, prof.GoldBolts, "IAP", "RefillNitroFallback")
			end
			MonetizationService.SyncPerks(player, false)
			Localization.SendBanner(
				bannerRemote,
				player,
				string.format("Xe vừa về xưởng nên gói Hàn Xe được quy đổi thành +%d Ốc Vít Vàng!", granted),
				string.format("Cart returned to workshop — Repair Pack converted into +%d Gold Bolts!", granted),
				Color3.fromRGB(255, 215, 75)
			)
			return true
		end
	elseif rewardAction == "RocketBoostForward" then
		if CartBuilderService.RocketWarpForward(player) then
			Localization.SendBanner(
				bannerRemote,
				player,
				"TÊN LỬA ĐẨY SIÊU TỐC! Bay vọt +150M qua khu vực nguy hiểm!",
				"SUPER ROCKET WARP! Blasted +150M past the danger zone!",
				Color3.fromRGB(255, 165, 55)
			)
			return true
		else
			local granted = DataManager.AddBolts(player, 220, true)
			local prof = DataManager.GetProfile(player)
			if granted > 0 and prof then
				AnalyticsTracker.LogBoltsSource(player, granted, prof.GoldBolts, "IAP", "RocketBoostFallback")
			end
			MonetizationService.SyncPerks(player, false)
			Localization.SendBanner(
				bannerRemote,
				player,
				string.format("Xe đã rời đường đua nên Tên Lửa Đẩy được quy đổi thành +%d Ốc Vít Vàng!", granted),
				string.format("Cart left the track — Rocket Warp converted into +%d Gold Bolts!", granted),
				Color3.fromRGB(255, 215, 75)
			)
			return true
		end
	end
	return false
end

function MonetizationService.Init()
	local bannerRemote = RemotesInit.GetEvent("GameBannerAlert")
	-- 1. Nâng cấp F2P bằng Ốc Vít Vàng
	RemotesInit.GetEvent("BuyUpgradeRequest").OnServerEvent:Connect(function(player: Player, upgId: unknown)
		if typeof(upgId) ~= "string" or #upgId == 0 or #upgId > 64 or not checkShopRateLimit(player) then
			return
		end
		local spec = GameConfig.UPGRADES[upgId]
		local prof = DataManager.GetProfile(player)
		if not spec or not prof or not DataManager.IsReady(player) then
			return
		end

		if (upgId == "IronFrameUpgrade" and (prof.HasIronFrame or prof.HasTitaniumVIP))
			or (upgId == "InkQuotaUpgrade" and (prof.HasInkUpgrade or prof.HasTitaniumVIP))
			or (upgId == "TurboNitroUpgrade" and prof.HasTurboNitro)
			or (upgId == "ExtraGarageSlotUpgrade" and (prof.HasExtraGarageSlot or prof.HasTitaniumVIP))
		then
			Localization.SendBanner(
				bannerRemote,
				player,
				"Bạn đã mở khóa công nghệ chế tạo này (hoặc bản cao hơn) rồi!",
				"You already unlocked this workshop upgrade (or a higher tier)!",
				Color3.fromRGB(115, 225, 255)
			)
			return
		end

		if not DataManager.SpendBolts(player, spec.CostBolts) then
			local avail = DataManager.GetAvailableBolts(player)
			Localization.SendBanner(
				bannerRemote,
				player,
				string.format("Chưa đủ Ốc Vít Vàng! Cần %d Ốc Vít (Hiện có: %d).", spec.CostBolts, avail),
				string.format("Not enough Gold Bolts! Need %d Bolts (Current: %d).", spec.CostBolts, avail),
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
		Localization.SendBanner(
			bannerRemote,
			player,
			"Đã nâng cấp Xưởng Đóng Xe: " .. Localization.GetUpgradeName(upgId, "vi"),
			"Workshop Upgraded: " .. Localization.GetUpgradeName(upgId, "en"),
			Color3.fromRGB(95, 240, 145)
		)
	end)

	-- 1b. Mở khóa bằng Ốc Vít Vàng hoặc Trang bị Màu Lửa Phản Lực Nitro (FLAME_SKINS)
	RemotesInit.GetEvent("FlameSkinRequest").OnServerEvent:Connect(function(player: Player, skinId: unknown)
		if typeof(skinId) ~= "string" or #skinId == 0 or #skinId > 64 or not checkShopRateLimit(player) then
			return
		end
		local spec = GameConfig.FLAME_SKINS[skinId]
		local prof = DataManager.GetProfile(player)
		if not spec or not prof or not DataManager.IsReady(player) then
			return
		end

		if DataManager.HasFlameSkin(player, skinId) then
			if DataManager.GetEquippedFlameSkin(player) == skinId then
				Localization.SendBanner(
					bannerRemote,
					player,
					"Xe của bạn đang sử dụng màu lửa [" .. Localization.GetFlameSkinName(skinId, "vi") .. "] rồi!",
					"Your cart already has [" .. Localization.GetFlameSkinName(skinId, "en") .. "] equipped!",
					Color3.fromRGB(130, 225, 255)
				)
				return
			end
			DataManager.EquipFlameSkin(player, skinId)
			CartBuilderService.RefreshActiveCartFlameSkin(player)
			DataManager.RequestSavePlayer(player)
			MonetizationService.SyncPerks(player, false)
			Localization.SendBanner(
				bannerRemote,
				player,
				"Đã trang bị màu lửa Nitro: " .. Localization.GetFlameSkinName(skinId, "vi") .. "!",
				"Equipped Nitro Flame: " .. Localization.GetFlameSkinName(skinId, "en") .. "!",
				Color3.fromRGB(115, 235, 255)
			)
			return
		end

		if spec.CostBolts > 0 and not DataManager.SpendBolts(player, spec.CostBolts) then
			Localization.SendBanner(
				bannerRemote,
				player,
				string.format("Chưa đủ Ốc Vít Vàng mở khóa [%s]! Cần %d Ốc Vít (Hiện có: %d).", Localization.GetFlameSkinName(skinId, "vi"), spec.CostBolts, prof.GoldBolts),
				string.format("Not enough Bolts for [%s]! Need %d (Have: %d).", Localization.GetFlameSkinName(skinId, "en"), spec.CostBolts, prof.GoldBolts),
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
		Localization.SendBanner(
			bannerRemote,
			player,
			"Đã mở khóa & trang bị màu lửa Nitro: " .. Localization.GetFlameSkinName(skinId, "vi") .. "!",
			"Unlocked & Equipped Nitro Flame: " .. Localization.GetFlameSkinName(skinId, "en") .. "!",
			Color3.fromRGB(95, 240, 145)
		)
	end)

	-- 1b2. Mở khóa bằng Ốc Vít Vàng hoặc Trang bị Sơn Khung Xe (PAINT_THEMES)
	RemotesInit.GetEvent("PaintThemeRequest").OnServerEvent:Connect(function(player: Player, themeId: unknown)
		if typeof(themeId) ~= "string" or #themeId == 0 or #themeId > 64 or not checkShopRateLimit(player) then
			return
		end
		local spec = GameConfig.PAINT_THEMES[themeId]
		local prof = DataManager.GetProfile(player)
		if not spec or not prof or not DataManager.IsReady(player) then
			return
		end

		if DataManager.HasPaintTheme(player, themeId) then
			if DataManager.GetEquippedPaintTheme(player) == themeId then
				Localization.SendBanner(
					bannerRemote,
					player,
					"Khung xe của bạn đang dùng [" .. Localization.GetPaintThemeName(themeId, "vi") .. "] rồi!",
					"Your chassis already uses [" .. Localization.GetPaintThemeName(themeId, "en") .. "]!",
					Color3.fromRGB(130, 225, 255)
				)
				return
			end
			DataManager.EquipPaintTheme(player, themeId)
			CartBuilderService.RefreshActiveCartPaintTheme(player)
			DataManager.RequestSavePlayer(player)
			MonetizationService.SyncPerks(player, false)
			Localization.SendBanner(
				bannerRemote,
				player,
				"Đã đổi sơn khung xe: " .. Localization.GetPaintThemeName(themeId, "vi") .. "!",
				"Equipped Chassis Paint: " .. Localization.GetPaintThemeName(themeId, "en") .. "!",
				Color3.fromRGB(115, 235, 255)
			)
			return
		end

		if spec.CostBolts > 0 and not DataManager.SpendBolts(player, spec.CostBolts) then
			Localization.SendBanner(
				bannerRemote,
				player,
				string.format("Chưa đủ Ốc Vít Vàng mở khóa [%s]! Cần %d Ốc Vít (Hiện có: %d).", Localization.GetPaintThemeName(themeId, "vi"), spec.CostBolts, prof.GoldBolts),
				string.format("Not enough Bolts for [%s]! Need %d (Have: %d).", Localization.GetPaintThemeName(themeId, "en"), spec.CostBolts, prof.GoldBolts),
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
		Localization.SendBanner(
			bannerRemote,
			player,
			"Đã mở khóa & sơn khung xe: " .. Localization.GetPaintThemeName(themeId, "vi") .. "!",
			"Unlocked & Equipped Paint: " .. Localization.GetPaintThemeName(themeId, "en") .. "!",
			Color3.fromRGB(95, 240, 145)
		)
	end)

	-- 1c. Xác thực Giftcode trên Server (Mỗi tài khoản nhập 1 lần, lưu RedeemedCodes vào DataStore)
	RemotesInit.GetEvent("RedeemGiftcodeRequest").OnServerEvent:Connect(function(player: Player, rawCode: unknown)
		local now = os.clock()
		if lastGiftcodeClock[player] and (now - lastGiftcodeClock[player]) < 1.0 then
			Localization.SendBanner(
				bannerRemote,
				player,
				"Vui lòng đợi 1 giây trước khi nhập mã Giftcode tiếp theo!",
				"Please wait 1 second before redeeming another code!",
				Color3.fromRGB(255, 195, 90)
			)
			return
		end
		if typeof(rawCode) ~= "string" or #rawCode == 0 or #rawCode > 32 then
			return
		end
		local prof = DataManager.GetProfile(player)
		if not prof or not DataManager.IsReady(player) then
			return
		end

		lastGiftcodeClock[player] = now
		local trimmed = string.match(rawCode, "^%s*(.-)%s*$") or ""
		local code = string.upper(trimmed)
		local spec = GameConfig.GIFTCODES[code]
		if not spec then
			Localization.SendBanner(
				bannerRemote,
				player,
				"Mã Giftcode không tồn tại hoặc đã hết hạn!",
				"Invalid or expired Giftcode!",
				Color3.fromRGB(255, 100, 90)
			)
			return
		end

		if DataManager.HasRedeemedCode(player, code) then
			Localization.SendBanner(
				bannerRemote,
				player,
				string.format("Tài khoản của bạn đã nhận mã [%s] trước đó rồi!", code),
				string.format("You have already redeemed code [%s]!", code),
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
		Localization.SendBanner(
			bannerRemote,
			player,
			string.format("Nhập mã [%s] thành công! Nhận ngay +%d Ốc Vít Vàng!", code, granted),
			string.format("Redeemed [%s]! Claimed +%d Gold Bolts!", code, granted),
			Color3.fromRGB(95, 245, 145)
		)
	end)

	-- 1d. Nhận thưởng Nhiệm Vụ Ngày (Daily Quests)
	RemotesInit.GetEvent("ClaimDailyQuestRequest").OnServerEvent:Connect(function(player: Player, questId: unknown)
		if typeof(questId) ~= "string" or #questId == 0 or #questId > 64 or not checkShopRateLimit(player) then
			return
		end
		local spec = GameConfig.DAILY_QUESTS[questId]
		local prof = DataManager.GetProfile(player)
		if not spec or not prof or not DataManager.IsReady(player) then
			return
		end
		if not DataManager.ClaimDailyQuest(player, questId, spec.Target) then
			Localization.SendBanner(
				bannerRemote,
				player,
				"Nhiệm vụ ngày này chưa hoàn thành hoặc bạn đã nhận thưởng hôm nay rồi!",
				"Daily Quest not finished yet or already claimed today!",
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
		Localization.SendBanner(
			bannerRemote,
			player,
			string.format("Nhận thưởng Nhiệm Vụ Ngày [%s]: +%d Ốc Vít Vàng!", Localization.GetDailyQuestTitle(questId, "vi"), granted),
			string.format("Claimed Daily Quest [%s]: +%d Gold Bolts!", Localization.GetDailyQuestTitle(questId, "en"), granted),
			Color3.fromRGB(95, 245, 145)
		)
	end)

	-- 1e. Nhận thưởng Chuỗi Điểm Danh 7 Ngày (7-Day Login Streak)
	RemotesInit.GetEvent("ClaimLoginStreakRequest").OnServerEvent:Connect(function(player: Player)
		if not checkShopRateLimit(player) then
			return
		end
		local prof = DataManager.GetProfile(player)
		if not prof or not DataManager.IsReady(player) then
			return
		end
		local claimedOk, rewardBolts, newStreak, rewardDay = DataManager.ClaimLoginStreak(player, GameConfig.LOGIN_STREAK_REWARDS)
		if not claimedOk then
			Localization.SendBanner(
				bannerRemote,
				player,
				"Bạn đã điểm danh nhận quà hôm nay rồi! Quay lại vào ngày mai để giữ chuỗi nhé!",
				"Already claimed today's Login Streak! Come back tomorrow to keep your streak!",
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
		Localization.SendBanner(
			bannerRemote,
			player,
			string.format("ĐIỂM DANH NGÀY %d (Chuỗi %d ngày)! Nhận ngay +%d Ốc Vít Vàng!", rewardDay, newStreak, granted),
			string.format("DAY %d LOGIN REWARD (%d-day streak)! Claimed +%d Gold Bolts!", rewardDay, newStreak, granted),
			Color3.fromRGB(255, 225, 75)
		)
	end)

	-- 1f. Nhận thưởng Thành Tựu Trọn Đời Kỹ Sư (Achievements — 1 lần/tài khoản)
	RemotesInit.GetEvent("ClaimAchievementRequest").OnServerEvent:Connect(function(player: Player, achId: unknown)
		if typeof(achId) ~= "string" or #achId == 0 or #achId > 64 or not checkShopRateLimit(player) then
			return
		end
		local spec = GameConfig.ACHIEVEMENTS[achId]
		local prof = DataManager.GetProfile(player)
		if not spec or not prof or not DataManager.IsReady(player) then
			return
		end
		if not DataManager.ClaimAchievement(player, achId) then
			Localization.SendBanner(
				bannerRemote,
				player,
				"Thành tựu này chưa đạt điều kiện hoặc bạn đã nhận thưởng trước đó rồi!",
				"Achievement not unlocked yet or already claimed!",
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
		Localization.SendBanner(
			bannerRemote,
			player,
			string.format("NHẬN THÀNH TỰU [%s]: +%d Ốc Vít Vàng!", Localization.GetAchievementTitle(achId, "vi"), granted),
			string.format("ACHIEVEMENT CLAIMED [%s]: +%d Gold Bolts!", Localization.GetAchievementTitle(achId, "en"), granted),
			Color3.fromRGB(255, 225, 75)
		)
	end)

	-- 1g. Nhận thưởng Thử Thách Tuần UTC tự động (1 lần/tuần UTC)
	RemotesInit.GetEvent("ClaimWeeklyChallengeRequest").OnServerEvent:Connect(function(player: Player)
		if not checkShopRateLimit(player) then
			return
		end
		local prof = DataManager.GetProfile(player)
		if not prof or not DataManager.IsReady(player) then
			return
		end
		local wSnap = DataManager.GetWeeklyChallengeSnapshot(player)
		local spec = GameConfig.GetActiveWeeklyChallenge(wSnap.WeekKey)
		if not DataManager.ClaimWeeklyChallenge(player, spec.Target) then
			Localization.SendBanner(
				bannerRemote,
				player,
				"Thử Thách Tuần này chưa hoàn thành hoặc bạn đã nhận thưởng tuần này rồi!",
				"Weekly Challenge not finished yet or already claimed this week!",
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
		Localization.SendBanner(
			bannerRemote,
			player,
			string.format("THỬ THÁCH TUẦN HOÀN TẤT [%s]! Nhận ngay +%d Ốc Vít Vàng!", Localization.GetWeeklyTitle(spec.Id, "vi"), granted),
			string.format("WEEKLY CHALLENGE COMPLETE [%s]! Claimed +%d Gold Bolts!", Localization.GetWeeklyTitle(spec.Id, "en"), granted),
			Color3.fromRGB(115, 245, 255)
		)
	end)

	-- 2. Thanh toán Gamepass & Developer Products (Có chống mua nhầm khi chưa phóng xe hoặc sát đích!)
	RemotesInit.GetEvent("ShopPurchaseRequest").OnServerEvent:Connect(function(player: Player, kind: unknown, key: unknown)
		if typeof(kind) ~= "string" or typeof(key) ~= "string" or #kind == 0 or #kind > 32 or #key == 0 or #key > 64 or not checkShopRateLimit(player) then
			return
		end
		local prof = DataManager.GetProfile(player)
		if not prof or not DataManager.IsReady(player) then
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
				Localization.SendBanner(
					bannerRemote,
					player,
					"Bạn đã sở hữu gói Kỹ Sư VIP này rồi!",
					"You already own this Gamepass!",
					Color3.fromRGB(115, 225, 255)
				)
				return
			end
			if studioFree then
				MonetizationService.GrantGamepass(player, key)
			elseif info.Id <= 0 then
				Localization.SendBanner(
					bannerRemote,
					player,
					"Gói VIP này đang chờ cập nhật ID trên Roblox Creator Hub!",
					"This Gamepass is waiting for Creator Hub ID setup!",
					Color3.fromRGB(255, 200, 95)
				)
			else
				local okPrompt, promptErr = pcall(function()
					MarketplaceService:PromptGamePassPurchase(player, info.Id)
				end)
				if not okPrompt then
					warn("[MonetizationService] PromptGamePassPurchase failed:", promptErr)
				end
			end
		elseif kind == "Product" then
			local info = MonetizationConfig.PRODUCTS[key]
			if not info then
				return
			end
			if (key == "MidRunFullRepairNitro" or key == "SuperRocketWarp") and not CartBuilderService.GetActiveCart(player) then
				Localization.SendBanner(
					bannerRemote,
					player,
					"Hãy bấm [PHÓNG XE] ra đường đua trước khi kích hoạt trợ lực trên đường!",
					"Launch your cart onto the track first to use mid-run boosts!",
					Color3.fromRGB(255, 205, 90)
				)
				return
			end
			if key == "SuperRocketWarp" and not CartBuilderService.CanUseRocketWarp(player) then
				Localization.SendBanner(
					bannerRemote,
					player,
					"Xe của bạn đã ở ngay trước cổng đích 1000M rồi, không cần tốn Tên Lửa Đẩy nữa!",
					"You are already right at the 1000M Finish Line — no Rocket Warp needed!",
					Color3.fromRGB(255, 205, 90)
				)
				return
			end
			if studioFree then
				MonetizationService.ExecuteProductReward(player, info.RewardAction)
			elseif info.Id <= 0 then
				Localization.SendBanner(
					bannerRemote,
					player,
					"Gói sản phẩm này đang chờ cập nhật ID trên Roblox Creator Hub!",
					"This Developer Product is waiting for Creator Hub ID setup!",
					Color3.fromRGB(255, 200, 95)
				)
			else
				local okPrompt, promptErr = pcall(function()
					MarketplaceService:PromptProductPurchase(player, info.Id)
				end)
				if not okPrompt then
					warn("[MonetizationService] PromptProductPurchase failed:", promptErr)
				end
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

	local receiptBusy: { [number]: boolean } = {}
	MarketplaceService.ProcessReceipt = function(receipt)
		local buyerId = receipt.PlayerId
		if receiptBusy[buyerId] then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		receiptBusy[buyerId] = true

		local okCall, res = pcall(function(): Enum.ProductPurchaseDecision
			local buyer = Players:GetPlayerByUserId(buyerId)
			if buyer and DataManager.IsLoading(buyer) then
				local waitDeadline = os.clock() + 5.0
				while DataManager.IsLoading(buyer) and buyer.Parent == Players and os.clock() < waitDeadline do
					task.wait(0.1)
				end
			end
			local prof = if buyer then DataManager.GetProfile(buyer) else nil
			if not buyer or buyer.Parent ~= Players or not prof or not prof.LoadedFromStore or not DataManager.IsReady(buyer) then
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

			local actionName = matchedAction
			local function grantPersistentBolts(amount: number, sourceKey: string, viFmt: string, enFmt: string): Enum.ProductPurchaseDecision
				DataManager.ReserveBolts(buyer, amount)
				local granted = DataManager.AddBolts(buyer, amount, true)
				DataManager.MarkReceiptProcessed(buyer, pId)
				local okSave, savedOk = pcall(function()
					return DataManager.SavePlayer(buyer)
				end)
				if not okSave or not savedOk then
					DataManager.RevokeUnconfirmedBolts(buyer, granted)
					DataManager.UnmarkReceiptProcessed(buyer, pId)
					DataManager.ReleaseReservedBolts(buyer, amount)
					MonetizationService.SyncPerks(buyer, false)
					return Enum.ProductPurchaseDecision.NotProcessedYet
				end
				DataManager.ReleaseReservedBolts(buyer, amount)
				if granted > 0 then
					AnalyticsTracker.LogBoltsSource(buyer, granted, prof.GoldBolts, "IAP", sourceKey)
				end
				MonetizationService.SyncPerks(buyer, false)
				Localization.SendBanner(
					bannerRemote,
					buyer,
					string.format(viFmt, granted),
					string.format(enFmt, granted),
					Color3.fromRGB(255, 215, 70)
				)
				return Enum.ProductPurchaseDecision.PurchaseGranted
			end

			-- Gói Bolts bền vững (hoặc nhánh quy đổi Bolts khi xe đã rời đường đua): khóa số dư -> lưu DataStore -> chỉ nhả sau khi lưu xong.
			if actionName == "Grant300Bolts" then
				return grantPersistentBolts(
					300,
					"BoltPack300",
					"Đã cộng +%d Ốc Vít Vàng vào kho chế tạo!",
					"Added +%d Gold Bolts to your workshop!"
				)
			elseif actionName == "RefillNitroAndHealBlocks" and not CartBuilderService.GetActiveCart(buyer) then
				return grantPersistentBolts(
					180,
					"RefillNitroFallback",
					"Xe vừa về xưởng nên gói Hàn Xe được quy đổi thành +%d Ốc Vít Vàng!",
					"Cart returned to workshop — Repair Pack converted into +%d Gold Bolts!"
				)
			elseif actionName == "RocketBoostForward" and (not CartBuilderService.GetActiveCart(buyer) or not CartBuilderService.CanUseRocketWarp(buyer)) then
				return grantPersistentBolts(
					220,
					"RocketBoostFallback",
					"Xe đã rời đường đua nên Tên Lửa Đẩy được quy đổi thành +%d Ốc Vít Vàng!",
					"Cart left the track — Rocket Warp converted into +%d Gold Bolts!"
				)
			end

			-- Hiệu ứng tức thời trên đường đua: ghi bền vững biên lai TRƯỚC; nếu thất bại gỡ thật pId trên DataStore qua removedReceipts.
			DataManager.MarkReceiptProcessed(buyer, pId)
			if not DataManager.SavePlayer(buyer) then
				DataManager.UnmarkReceiptProcessed(buyer, pId)
				return Enum.ProductPurchaseDecision.NotProcessedYet
			end

			local boltsBefore = prof.GoldBolts
			local execOk, granted = pcall(function()
				return MonetizationService.ExecuteProductReward(buyer, actionName)
			end)
			if not execOk or not granted then
				if not execOk then
					warn("[MonetizationService] Loi ProcessReceipt (" .. actionName .. "): " .. tostring(granted))
				end
				DataManager.UnmarkReceiptProcessed(buyer, pId)
				local okUndo, undone = pcall(function()
					return DataManager.SavePlayer(buyer)
				end)
				if not okUndo or not undone then
					DataManager.RequestSavePlayer(buyer)
				end
				return Enum.ProductPurchaseDecision.NotProcessedYet
			end
			local fallbackDelta = math.max(0, prof.GoldBolts - boltsBefore)
			if fallbackDelta > 0 then
				DataManager.ReserveBolts(buyer, fallbackDelta)
				MonetizationService.SyncPerks(buyer, false)
				local okFb, savedFb = pcall(function()
					return DataManager.SavePlayer(buyer)
				end)
				if not okFb or not savedFb then
					DataManager.RequestSavePlayer(buyer)
				end
				DataManager.ReleaseReservedBolts(buyer, fallbackDelta)
				MonetizationService.SyncPerks(buyer, false)
			end
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end)

		receiptBusy[buyerId] = nil
		if not okCall or typeof(res) ~= "EnumItem" then
			warn("[MonetizationService] Loi ngoai le ProcessReceipt: " .. tostring(res))
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		return res :: Enum.ProductPurchaseDecision
	end
end

return MonetizationService
