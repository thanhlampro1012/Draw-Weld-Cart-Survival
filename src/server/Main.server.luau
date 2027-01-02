--!strict
-- Điểm khởi chạy trung tâm trên Server cho Draw & Weld Cart Survival (Tự Vẽ & Đóng Xe Vượt Địa Hình Tử Thần)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Localization = require(Shared:WaitForChild("Localization"))
local RemotesInit = require(Shared:WaitForChild("RemotesInit"))

local CanyonTrackBuilder = require(script.Parent:WaitForChild("CanyonTrackBuilder"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))
local AnalyticsTracker = require(script.Parent:WaitForChild("AnalyticsTracker"))
local BadgeManager = require(script.Parent:WaitForChild("BadgeManager"))
local CartBuilderService = require(script.Parent:WaitForChild("CartBuilderService"))
local MonetizationService = require(script.Parent:WaitForChild("MonetizationService"))

-- 1. Dựng Thung Lũng 1,000M & Khởi tạo toàn bộ dịch vụ
RemotesInit.GetFolder()
CanyonTrackBuilder.BuildWorld()
DataManager.Init()
MonetizationService.Init()

-- 2. Lắng nghe yêu cầu Đóng Xe từ Bảng Vẽ 2D, Gara 3 Khe Bản Vẽ & Điều khiển Nitro / Thu hồi xe
local lastSlotSaveClock: { [Player]: number } = {}
local lastCopyTopClock: { [Player]: number } = {}
local lastLangSwitchClock: { [Player]: number } = {}
local lastGraphicsSwitchClock: { [Player]: number } = {}
local friendPairCache: { [Player]: { [number]: boolean } } = {}

local function sanitizeSlotCellsForPlayer(player: Player, rawCells: unknown): { { number } }
	local out: { { number } } = {}
	if type(rawCells) ~= "table" then
		return out
	end
	local rawList = rawCells :: { unknown }
	local maxBlocks = DataManager.GetMaxBlocksForPlayer(
		player,
		GameConfig.BASE_MAX_BLOCKS,
		GameConfig.UPGRADED_MAX_BLOCKS,
		GameConfig.VIP_MAX_BLOCKS
	)
	local occupied: { [string]: boolean } = {}
	local seatFound = false
	local wheelCount = 0
	local thrusterCount = 0
	local gliderWingCount = 0
	local magnetCount = 0
	local bumperCount = 0
	local springCount = 0

	local inspectCap = math.min(#rawList, GameConfig.MAX_RAW_PAYLOAD_ENTRIES)
	for i = 1, inspectCap do
		if #out >= maxBlocks then
			break
		end
		local entry = rawList[i]
		if type(entry) == "table" then
			local cell = entry :: { unknown }
			if #cell >= 3 then
				local rawC = tonumber(cell[1])
				local rawR = tonumber(cell[2])
				local rawT = tonumber(cell[3])
			if rawC and rawR and rawT and rawC == rawC and rawR == rawR and rawT == rawT then
				local col = math.floor(rawC)
				local row = math.floor(rawR)
				local cType = math.floor(rawT)
				local key = tostring(col) .. "_" .. tostring(row)

				if col >= 1 and col <= GameConfig.GRID_COLS and row >= 1 and row <= GameConfig.GRID_ROWS and not occupied[key] then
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
						if gliderWingCount < GameConfig.MAX_GLIDER_WINGS then
							gliderWingCount += 1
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
			end
		end
	end
	return out
end

RemotesInit.GetEvent("BlueprintSlotRequest").OnServerEvent:Connect(function(player: Player, slotIndex: unknown, rawCells: unknown)
	local bannerRemote = RemotesInit.GetEvent("GameBannerAlert")
	local now = os.clock()
	if lastSlotSaveClock[player] and (now - lastSlotSaveClock[player]) < GameConfig.BLUEPRINT_SLOT_SAVE_COOLDOWN_SEC then
		Localization.SendBanner(
			bannerRemote,
			player,
			"Vui lòng đợi 1 giây trước khi lưu khe bản vẽ tiếp theo!",
			"Please wait 1 second before saving another garage slot!",
			Color3.fromRGB(255, 195, 90)
		)
		return
	end
	if typeof(slotIndex) ~= "number" or slotIndex ~= slotIndex or math.abs(slotIndex) >= math.huge then
		return
	end
	if type(rawCells) ~= "table" then
		return
	end
	local slotIdx = math.floor(slotIndex)
	if slotIdx < 1 or slotIdx > GameConfig.BLUEPRINT_SLOT_COUNT then
		return
	end
	local slotProf = DataManager.GetProfile(player)
	if not slotProf or not DataManager.IsReady(player) then
		return
	end
	local maxUnlocked = DataManager.GetUnlockedSlotCount(player)
	if slotIdx > maxUnlocked then
		Localization.SendBanner(
			bannerRemote,
			player,
			string.format("Khe %d đang khóa! Mở NÂNG CẤP để mở rộng Gara Khe 4 (hoặc sở hữu VIP)!", slotIdx),
			string.format("Slot %d is locked! Open UPGRADES to unlock Garage Slot 4 (or VIP Pass)!", slotIdx),
			Color3.fromRGB(255, 195, 95)
		)
		return
	end

	lastSlotSaveClock[player] = now
	local filtered = sanitizeSlotCellsForPlayer(player, rawCells)
	local savedOk, savedCells = DataManager.SaveBlueprintSlot(player, slotIdx, filtered)
	if not savedOk or not savedCells then
		Localization.SendBanner(
			bannerRemote,
			player,
			string.format("Cần vẽ tối thiểu 3 khối hợp lệ trước khi lưu vào Khe %d!", slotIdx),
			string.format("Draw at least 3 valid blocks before saving to Slot %d!", slotIdx),
			Color3.fromRGB(255, 165, 85)
		)
		return
	end

	local hasUpgradedBlueprint = slotProf.HasIronFrame
		or slotProf.HasInkUpgrade
		or slotProf.HasTurboNitro
		or slotProf.HasExtraGarageSlot
		or slotProf.HasTitaniumVIP
		or slotProf.HasMonsterWheels
		or (#savedCells > GameConfig.BASE_MAX_BLOCKS)
	if hasUpgradedBlueprint then
		BadgeManager.AwardBadge(player, "MasterEngineer")
	end

	DataManager.RequestSavePlayer(player)
	MonetizationService.SyncPerks(player, false)
	Localization.SendBanner(
		bannerRemote,
		player,
		string.format("Đã lưu bản vẽ (%d khối) vào Khe %d thành công!", #savedCells, slotIdx),
		string.format("Saved blueprint (%d blocks) to Slot %d!", #savedCells, slotIdx),
		Color3.fromRGB(95, 240, 145)
	)
end)

-- Sao chép bản vẽ DW1 của Kỹ Sư Top 1 phòng hiện tại (tự kẹp theo hạn mức khối của người yêu cầu!)
RemotesInit.GetEvent("CopyRoomTopRequest").OnServerEvent:Connect(function(player: Player)
	local now = os.clock()
	if lastCopyTopClock[player] and (now - lastCopyTopClock[player]) < 1.5 then
		return
	end
	if not DataManager.GetProfile(player) then
		return
	end
	lastCopyTopClock[player] = now

	local bestPlr: Player? = nil
	local bestMeters = -1
	local bestSpeedTime = math.huge
	local bestBlueprint: { { number } }? = nil
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player then
			local otherProf = DataManager.GetProfile(other)
			if otherProf and #otherProf.SavedBlueprint >= 3 then
				local candTime = if otherProf.BestFinishTimeSec > 0 then otherProf.BestFinishTimeSec else math.huge
				local isBetter = (otherProf.BestMeters > bestMeters)
					or (otherProf.BestMeters == bestMeters and candTime < bestSpeedTime)
				if isBetter then
					bestMeters = otherProf.BestMeters
					bestSpeedTime = candTime
					bestPlr = other
					bestBlueprint = otherProf.SavedBlueprint
				end
			end
		end
	end

	if not bestPlr or not bestBlueprint then
		Localization.SendBanner(
			RemotesInit.GetEvent("GameBannerAlert"),
			player,
			"Hiện chưa có bản vẽ kỹ sư khác trong phòng để sao chép! Thử mẫu Tên Lửa / Tàu Lượn nhé!",
			"No other engineer's blueprint in this server to copy yet! Try Rocket / Glider / Spring presets!",
			Color3.fromRGB(255, 205, 95)
		)
		return
	end

	-- Sắp xếp ưu tiên nghiêm ngặt (Ghế -> Bánh -> Nitro -> Giáp -> Lò Xo -> Cánh -> Nam Châm -> Khung)
	-- đảm bảo người chơi F2P (18 khối) sao chép xe VIP (36 khối) KHÔNG BAO GIỜ bị rớt Ghế hoặc Bánh Xe!
	local copyTypePriority: { [number]: number } = {
		[GameConfig.CELL_TYPES.Seat] = 1,
		[GameConfig.CELL_TYPES.Wheel] = 2,
		[GameConfig.CELL_TYPES.Thruster] = 3,
		[GameConfig.CELL_TYPES.BumperBlock] = 4,
		[GameConfig.CELL_TYPES.SpringBlock] = 5,
		[GameConfig.CELL_TYPES.GliderWing] = 6,
		[GameConfig.CELL_TYPES.MagnetBlock] = 7,
		[GameConfig.CELL_TYPES.Frame] = 8,
	}
	local prioritized: { { number } } = {}
	for _, cell in ipairs(bestBlueprint :: { { number } }) do
		if type(cell) == "table" and #cell >= 3 then
			table.insert(prioritized, cell)
		end
	end
	table.sort(prioritized, function(a, b)
		local pa = copyTypePriority[a[3]] or 99
		local pb = copyTypePriority[b[3]] or 99
		if pa ~= pb then
			return pa < pb
		end
		if a[1] ~= b[1] then
			return a[1] < b[1]
		end
		return a[2] < b[2]
	end)

	local clamped = sanitizeSlotCellsForPlayer(player, prioritized)
	if #clamped < 3 then
		return
	end
	local shareCode = GameConfig.EncodeBlueprintCode(clamped)
	RemotesInit.GetEvent("CopyRoomTopRequest"):FireClient(player, bestPlr.DisplayName, math.floor(bestMeters), shareCode)
end)

RemotesInit.GetEvent("SpawnDrawnCartRequest").OnServerEvent:Connect(function(player: Player, blueprintCells: unknown, overdriveFlag: unknown)
	if blueprintCells ~= nil and type(blueprintCells) ~= "table" then
		return
	end
	local isOverdrive = (overdriveFlag == true)
	if CartBuilderService.SpawnCartFromBlueprint(player, blueprintCells, isOverdrive) then
		MonetizationService.SyncPerks(player, false)
	end
end)

RemotesInit.GetEvent("CartControlEvent").OnServerEvent:Connect(function(player: Player, cmd: unknown, flag: unknown)
	if typeof(cmd) ~= "string" or #cmd == 0 or #cmd > 32 then
		return
	end
	if cmd == "SetNitro" then
		if typeof(flag) ~= "boolean" then
			return
		end
		CartBuilderService.SetNitroState(player, flag)
	elseif cmd == "RecallToWorkshop" then
		if CartBuilderService.RecallAndRewardPlayer(player, "Thu hồi về Xưởng:") then
			MonetizationService.SyncPerks(player, false)
		end
	elseif cmd == "FlipCart" then
		local ok, msg = CartBuilderService.FlipActiveCart(player)
		RemotesInit.GetEvent("GameBannerAlert"):FireClient(
			player,
			msg,
			if ok then Color3.fromRGB(115, 240, 255) else Color3.fromRGB(255, 185, 95)
		)
	elseif cmd == "SpringJump" then
		local ok, msg = CartBuilderService.TriggerSpringJump(player)
		if not ok and #msg > 0 then
			RemotesInit.GetEvent("GameBannerAlert"):FireClient(player, msg, Color3.fromRGB(255, 195, 95))
		end
	elseif cmd == "SetLanguage" then
		local now = os.clock()
		if lastLangSwitchClock[player] and (now - lastLangSwitchClock[player]) < 0.25 then
			return
		end
		local newLang = Localization.SetPlayerLang(player, flag)
		if newLang then
			lastLangSwitchClock[player] = now
			CartBuilderService.RefreshEngineerBadge(player)
			MonetizationService.SyncPerks(player, false)
		end
	elseif cmd == "SetGraphicsQuality" then
		local now = os.clock()
		if lastGraphicsSwitchClock[player] and (now - lastGraphicsSwitchClock[player]) < 0.25 then
			return
		end
		if typeof(flag) ~= "number" or flag ~= flag or math.abs(flag) >= math.huge then
			return
		end
		if not DataManager.GetProfile(player) or not DataManager.IsReady(player) then
			return
		end
		lastGraphicsSwitchClock[player] = now
		local clampedQ = math.clamp(math.floor(flag), 1, 3)
		if DataManager.SetGraphicsQuality(player, clampedQ) then
			DataManager.RequestSavePlayer(player)
			MonetizationService.SyncPerks(player, false)
		end
	end
end)

-- 3. Quản lý vòng đời Kỹ sư vào / rời phòng & Thưởng Chơi Cùng Bạn Bè (+10%/bạn, tối đa +30%)
local charAddedConns: { [Player]: RBXScriptConnection } = {}
local lastProfileDigest: { [Player]: string } = {}
local lastVoteChampClock: { [Player]: number } = {}
local votedChampionUsers: { [Player]: { [number]: boolean } } = {}

local function checkFriendsCached(plr: Player, other: Player): boolean
	if plr == other or plr.UserId <= 0 or other.UserId <= 0 then
		return false
	end
	local cache = friendPairCache[plr]
	if not cache then
		cache = {}
		friendPairCache[plr] = cache
	end
	local cached = cache[other.UserId]
	if cached ~= nil then
		return cached
	end
	local ok, isFriend = pcall(function()
		return plr:IsFriendsWithAsync(other.UserId)
	end)
	if ok then
		local val = (isFriend == true)
		if plr.Parent == Players and friendPairCache[plr] == cache then
			cache[other.UserId] = val
		end
		if other.Parent == Players then
			local otherCache = friendPairCache[other]
			if not otherCache then
				otherCache = {}
				friendPairCache[other] = otherCache
			end
			otherCache[plr.UserId] = val
		end
		return val
	end
	return false
end

local function refreshFriendBonusesForAll(notifyPlayer: Player?, excludedPlayer: Player?)
	task.spawn(function()
		local playersList = Players:GetPlayers()
		for _, plr in ipairs(playersList) do
			if plr ~= excludedPlayer and plr.Parent == Players then
				local friendCount = 0
				for _, other in ipairs(playersList) do
					if other ~= plr and other ~= excludedPlayer and other.Parent == Players and checkFriendsCached(plr, other) then
						friendCount += 1
					end
				end
				local changed = DataManager.SetFriendCount(plr, friendCount)
				if changed and DataManager.GetProfile(plr) then
					MonetizationService.SyncPerks(plr, false)
				end
				if notifyPlayer == plr and friendCount > 0 then
					local pct = math.min(
						math.floor(GameConfig.FRIEND_BONUS.MaxBonus * 100 + 0.5),
						math.floor(friendCount * GameConfig.FRIEND_BONUS.BonusPerFriend * 100 + 0.5)
					)
					local targetPlr = plr
					local countSnap = friendCount
					task.delay(5.5, function()
						if targetPlr.Parent == Players then
							Localization.SendBanner(
								RemotesInit.GetEvent("GameBannerAlert"),
								targetPlr,
								string.format(
									"THƯỞNG BẠN BÈ: Đang chơi cùng %d người bạn (+%d%% Ốc Vít Vàng mọi lượt chạy)!",
									countSnap,
									pct
								),
								string.format(
									"FRIEND BONUS: Playing with %d friend(s) (+%d%% Gold Bolts on gameplay)!",
									countSnap,
									pct
								),
								Color3.fromRGB(115, 240, 165)
							)
						end
					end)
				end
			end
		end
	end)
end

type SprintScoreEntry = {
	Meters: number,
	FinishSec: number,
}
local sprintPhase: string = "Idle"
local sprintPhaseEndsAt = 0
local sprintActiveStartedAt = 0
local sprintScores: { [Player]: SprintScoreEntry } = {}

local function onPlayerAdded(player: Player)
	local prof = DataManager.LoadPlayer(player)
	if not prof then
		return
	end
	AnalyticsTracker.LogOnboardingStep(player, 1, "JoinedWorkshop")
	MonetizationService.CheckOwnedPasses(player)
	refreshFriendBonusesForAll(player, nil)
	local sentInitialBlueprint = false

	local function onChar(char: Model)
		local humObj = char:WaitForChild("Humanoid", 5)
		if humObj and humObj:IsA("Humanoid") then
			task.wait(0.2)
			if player.Parent ~= Players then
				return
			end
			local includeBp = not sentInitialBlueprint
			sentInitialBlueprint = true
			if not includeBp and CartBuilderService.GetActiveCart(player) then
				CartBuilderService.RecallAndRewardPlayer(player, "Hồi sinh tại Xưởng:")
			end
			MonetizationService.SyncPerks(player, includeBp)
			if includeBp then
				Localization.SendBanner(
					RemotesInit.GetEvent("GameBannerAlert"),
					player,
					string.format(
						"[%s] Mở Nâng Cấp nhập mã GLOBAL31 (+120 Vít) & FRONT30 (+150 Vít), bật OVERDRIVE x1.6!",
						Localization.GetUpdateTitle("vi")
					),
					string.format(
						"[%s] Open UPGRADES & redeem GLOBAL31 (+120 Bolts) & FRONT30 (+150 Bolts), try OVERDRIVE x1.6!",
						Localization.GetUpdateTitle("en")
					),
					Color3.fromRGB(130, 235, 255)
				)
			end
		end
	end

	if charAddedConns[player] then
		charAddedConns[player]:Disconnect()
	end
	charAddedConns[player] = player.CharacterAdded:Connect(onChar)
	if player.Character then
		task.spawn(onChar, player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, existing in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, existing)
end

Players.PlayerRemoving:Connect(function(player)
	if charAddedConns[player] then
		charAddedConns[player]:Disconnect()
		charAddedConns[player] = nil
	end
	lastSlotSaveClock[player] = nil
	lastCopyTopClock[player] = nil
	lastLangSwitchClock[player] = nil
	lastGraphicsSwitchClock[player] = nil
	friendPairCache[player] = nil
	for _, cachedPeers in pairs(friendPairCache) do
		cachedPeers[player.UserId] = nil
	end
	lastProfileDigest[player] = nil
	lastVoteChampClock[player] = nil
	votedChampionUsers[player] = nil
	sprintScores[player] = nil
	BadgeManager.CleanupPlayer(player)
	CartBuilderService.CleanupPlayer(player)
	MonetizationService.CleanupPlayer(player)
	AnalyticsTracker.CleanupPlayer(player)
	DataManager.CleanupPlayer(player)
	task.defer(refreshFriendBonusesForAll, nil, player)
end)

-- 4. Cập nhật Bảng Điện Tử Vinh Danh Kỹ Sư Đỉnh Đồi (Top 5 phòng & Bệ Trưng Bày Quán Quân 3D mỗi 5 giây)
local function refreshWorkshopLeaderboard()
	type RankedEntry = {
		Player: Player,
		Row: CanyonTrackBuilder.LeaderboardRowEntry,
	}
	local ranked: { RankedEntry } = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		local prof = DataManager.GetProfile(plr)
		if prof then
			table.insert(ranked, {
				Player = plr,
				Row = {
					DisplayName = plr.DisplayName,
					BestMeters = prof.BestMeters,
					BestFinishTimeSec = prof.BestFinishTimeSec,
					TotalLaunches = prof.TotalLaunches,
					IsVIP = prof.HasTitaniumVIP,
				},
			})
		end
	end
	table.sort(ranked, function(x: RankedEntry, y: RankedEntry): boolean
		local a, b = x.Row, y.Row
		if a.BestMeters ~= b.BestMeters then
			return a.BestMeters > b.BestMeters
		end
		local aTime = if a.BestFinishTimeSec > 0 then a.BestFinishTimeSec else math.huge
		local bTime = if b.BestFinishTimeSec > 0 then b.BestFinishTimeSec else math.huge
		if aTime ~= bTime then
			return aTime < bTime
		end
		if a.TotalLaunches ~= b.TotalLaunches then
			return a.TotalLaunches > b.TotalLaunches
		end
		return a.DisplayName < b.DisplayName
	end)
	local top5: { CanyonTrackBuilder.LeaderboardRowEntry } = {}
	for i = 1, math.min(5, #ranked) do
		table.insert(top5, ranked[i].Row)
	end
	CanyonTrackBuilder.UpdateWorkshopLeaderboard(top5)

	-- Đồng bộ Bệ Trưng Bày Xe Quán Quân Phòng 3D (tự bỏ qua nếu chữ ký không đổi!)
	local champShowcase: CanyonTrackBuilder.ChampionShowcaseInfo? = nil
	for _, item in ipairs(ranked) do
		local prof = DataManager.GetProfile(item.Player)
		if prof then
			local bp = if #prof.SavedBlueprint >= 3
				then prof.SavedBlueprint
				elseif #prof.BlueprintSlots[1] >= 3 then prof.BlueprintSlots[1]
				elseif prof.BestMeters > 0 then GameConfig.PRESET_BLUEPRINTS.StarterBuggy
				else nil
			if bp and #bp >= 3 then
				local matKey = DataManager.GetMaterialTierForPlayer(item.Player)
				local matSpec = GameConfig.MATERIALS[matKey] or GameConfig.MATERIALS.Wood
				local paintId = DataManager.GetEquippedPaintTheme(item.Player)
				local paintSpec = GameConfig.PAINT_THEMES[paintId]
				local matCol = if paintSpec and not paintSpec.UseMaterialColor then paintSpec.Color else matSpec.Color
				local bpCode = GameConfig.EncodeBlueprintCode(bp)
				local likesVal = math.floor(prof.TotalLikesReceived)
				local digest = string.format(
					"%d:%s:%d:%.2f:%s:%s:%s:%d:%s",
					item.Player.UserId,
					item.Player.DisplayName,
					math.floor(prof.BestMeters),
					prof.BestFinishTimeSec,
					matKey,
					paintId,
					tostring(prof.HasMonsterWheels),
					likesVal,
					bpCode
				)
				champShowcase = {
					DisplayName = item.Player.DisplayName,
					BestMeters = prof.BestMeters,
					BestFinishTimeSec = prof.BestFinishTimeSec,
					IsVIP = prof.HasTitaniumVIP,
					MaterialColor = matCol,
					MaterialEnum = matSpec.Material,
					HasMonsterWheels = prof.HasMonsterWheels,
					Blueprint = bp,
					LikesCount = likesVal,
					Digest = digest,
				}
				break
			end
		end
	end
	CanyonTrackBuilder.UpdateChampionShowcase(champShowcase)
end

-- Bình chọn 👍 cho Xe Quán Quân Phòng (Thưởng +15 Vít chủ xe & +5 Vít người bình chọn, 1 lần/chủ xe mỗi phiên!)
RemotesInit.GetEvent("VoteChampionCartRequest").OnServerEvent:Connect(function(player: Player)
	local now = os.clock()
	if lastVoteChampClock[player] and (now - lastVoteChampClock[player]) < GameConfig.CHAMPION_VOTE.CooldownSec then
		return
	end
	local voterProf = DataManager.GetProfile(player)
	if not voterProf then
		return
	end
	lastVoteChampClock[player] = now

	local targetPlr: Player? = nil
	local bestM = -1
	local bestTime = math.huge
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player then
			local otherProf = DataManager.GetProfile(other)
			if otherProf and (#otherProf.SavedBlueprint >= 3 or otherProf.BestMeters > 0) then
				local candTime = if otherProf.BestFinishTimeSec > 0 then otherProf.BestFinishTimeSec else math.huge
				if otherProf.BestMeters > bestM or (otherProf.BestMeters == bestM and candTime < bestTime) then
					bestM = otherProf.BestMeters
					bestTime = candTime
					targetPlr = other
				end
			end
		end
	end

	if not targetPlr then
		Localization.SendBanner(
			RemotesInit.GetEvent("GameBannerAlert"),
			player,
			"Hiện chưa có Xe Quán Quân của người chơi khác trong phòng để bình chọn! Bấm 👥 mời bạn bè vào đua nhé!",
			"No other player's Champion Cart in this server to vote yet! Click 👥 to invite friends!",
			Color3.fromRGB(255, 205, 95)
		)
		return
	end

	local votedMap = votedChampionUsers[player]
	if not votedMap then
		votedMap = {}
		votedChampionUsers[player] = votedMap
	end
	if votedMap[targetPlr.UserId] then
		Localization.SendBanner(
			RemotesInit.GetEvent("GameBannerAlert"),
			player,
			string.format("Bạn đã tặng 👍 cho xe của %s trong phiên này rồi!", targetPlr.DisplayName),
			string.format("You already liked %s's cart this session!", targetPlr.DisplayName),
			Color3.fromRGB(130, 225, 255)
		)
		return
	end
	votedMap[targetPlr.UserId] = true

	local newLikes = DataManager.AddLikeReceived(targetPlr)
	local authorReward = DataManager.AddBolts(targetPlr, GameConfig.CHAMPION_VOTE.AuthorRewardBolts)
	local voterReward = DataManager.AddBolts(player, GameConfig.CHAMPION_VOTE.VoterRewardBolts)
	local targetProf = DataManager.GetProfile(targetPlr)
	if authorReward > 0 and targetProf then
		AnalyticsTracker.LogBoltsSource(targetPlr, authorReward, targetProf.GoldBolts, "Social", "ChampionVoteReceived")
	end
	if voterReward > 0 then
		AnalyticsTracker.LogBoltsSource(player, voterReward, voterProf.GoldBolts, "Social", "ChampionVoteGiven")
	end
	DataManager.RequestSavePlayer(targetPlr)
	DataManager.RequestSavePlayer(player)
	MonetizationService.SyncPerks(targetPlr, false)
	MonetizationService.SyncPerks(player, false)
	refreshWorkshopLeaderboard()

	local bannerRemote = RemotesInit.GetEvent("GameBannerAlert")
	Localization.SendBanner(
		bannerRemote,
		player,
		string.format("Đã tặng 👍 cho Xe Quán Quân của %s (♥%d)! Bạn nhận +%d Ốc Vít cảm ơn!", targetPlr.DisplayName, newLikes, voterReward),
		string.format("Liked %s's Champion Cart (♥%d)! You earned +%d Gold Bolts!", targetPlr.DisplayName, newLikes, voterReward),
		Color3.fromRGB(115, 250, 175)
	)
	Localization.SendBanner(
		bannerRemote,
		targetPlr,
		string.format("%s vừa tặng 👍 cho Xe Quán Quân của bạn (♥%d)! Nhận +%d Ốc Vít Vàng!", player.DisplayName, newLikes, authorReward),
		string.format("%s liked your Champion Cart (♥%d)! Earned +%d Gold Bolts!", player.DisplayName, newLikes, authorReward),
		Color3.fromRGB(255, 220, 85)
	)
	if newLikes == 3 then
		local popAch = GameConfig.ACHIEVEMENTS.PopularBuilder
		if popAch then
			Localization.SendBanner(
				bannerRemote,
				targetPlr,
				string.format("ĐẠT THÀNH TỰU [%s]! Mở Nâng Cấp nhận +%d Ốc Vít!", Localization.GetAchievementTitle(popAch.Id, "vi"), popAch.RewardBolts),
				string.format("ACHIEVEMENT UNLOCKED [%s]! Open UPGRADES for +%d Bolts!", Localization.GetAchievementTitle(popAch.Id, "en"), popAch.RewardBolts),
				Color3.fromRGB(255, 225, 75)
			)
		end
	end
end)

task.spawn(function()
	while true do
		refreshWorkshopLeaderboard()
		task.wait(GameConfig.LEADERBOARD_REFRESH_SEC)
	end
end)

-- 4b. Đồng bộ Bảng Vàng Toàn Cầu Top 10 (Luân phiên mỗi 15s giữa Top 10 Xa Nhất M & Top 10 Speedrun 1,000M!)
local cachedGlobalDistRows: { CanyonTrackBuilder.GlobalLeaderboardRowEntry } = {}
local cachedGlobalSpeedrunRows: { CanyonTrackBuilder.GlobalSpeedrunRowEntry } = {}
local showGlobalSpeedrunTab = false

local function renderGlobalLeaderboardTab()
	if showGlobalSpeedrunTab then
		CanyonTrackBuilder.UpdateGlobalSpeedrunLeaderboard(cachedGlobalSpeedrunRows)
	else
		CanyonTrackBuilder.UpdateGlobalLeaderboard(cachedGlobalDistRows)
	end
end

local function refreshGlobalLeaderboard()
	local globalEntries = DataManager.FetchGlobalTopEntries(10)
	local displayRows: { CanyonTrackBuilder.GlobalLeaderboardRowEntry } = {}
	for _, entry in ipairs(globalEntries) do
		table.insert(displayRows, {
			DisplayName = entry.DisplayName,
			BestMeters = entry.BestMeters,
		})
	end
	if #displayRows == 0 then
		for _, plr in ipairs(Players:GetPlayers()) do
			local prof = DataManager.GetProfile(plr)
			if prof and prof.BestMeters > 0 then
				table.insert(displayRows, {
					DisplayName = plr.DisplayName,
					BestMeters = prof.BestMeters,
				})
			end
		end
		table.sort(displayRows, function(a: CanyonTrackBuilder.GlobalLeaderboardRowEntry, b: CanyonTrackBuilder.GlobalLeaderboardRowEntry): boolean
			if a.BestMeters ~= b.BestMeters then
				return a.BestMeters > b.BestMeters
			end
			return a.DisplayName < b.DisplayName
		end)
	end
	cachedGlobalDistRows = displayRows

	local speedrunEntries = DataManager.FetchGlobalSpeedrunEntries(10)
	local speedRows: { CanyonTrackBuilder.GlobalSpeedrunRowEntry } = {}
	for _, entry in ipairs(speedrunEntries) do
		table.insert(speedRows, {
			DisplayName = entry.DisplayName,
			BestFinishTimeSec = entry.BestFinishTimeSec,
		})
	end
	if #speedRows == 0 then
		for _, plr in ipairs(Players:GetPlayers()) do
			local prof = DataManager.GetProfile(plr)
			if prof and prof.BestFinishTimeSec >= 5 then
				table.insert(speedRows, {
					DisplayName = plr.DisplayName,
					BestFinishTimeSec = prof.BestFinishTimeSec,
				})
			end
		end
		table.sort(speedRows, function(a: CanyonTrackBuilder.GlobalSpeedrunRowEntry, b: CanyonTrackBuilder.GlobalSpeedrunRowEntry): boolean
			if a.BestFinishTimeSec ~= b.BestFinishTimeSec then
				return a.BestFinishTimeSec < b.BestFinishTimeSec
			end
			return a.DisplayName < b.DisplayName
		end)
	end
	cachedGlobalSpeedrunRows = speedRows
	renderGlobalLeaderboardTab()
end

task.spawn(function()
	task.wait(2.0)
	while true do
		refreshGlobalLeaderboard()
		task.wait(GameConfig.GLOBAL_LEADERBOARD_REFRESH_SEC)
	end
end)

task.spawn(function()
	task.wait(2.0 + GameConfig.GLOBAL_BOARD_CYCLE_SEC)
	while true do
		showGlobalSpeedrunTab = not showGlobalSpeedrunTab
		renderGlobalLeaderboardTab()
		task.wait(GameConfig.GLOBAL_BOARD_CYCLE_SEC)
	end
end)

-- 4c. Sự Kiện Đường Đua Toàn Phòng (Live Track Events: kích hoạt 30s mỗi 90s khi phòng có người chơi)
task.spawn(function()
	local eventCursor = 0
	while true do
		task.wait(GameConfig.LIVE_TRACK_EVENT_INTERVAL_SEC)
		if #Players:GetPlayers() > 0 and #GameConfig.LIVE_TRACK_EVENT_ORDER > 0 then
			eventCursor = (eventCursor % #GameConfig.LIVE_TRACK_EVENT_ORDER) + 1
			local evId = GameConfig.LIVE_TRACK_EVENT_ORDER[eventCursor]
			local evSpec = GameConfig.LIVE_TRACK_EVENTS[evId]
			if evSpec then
				CartBuilderService.SetActiveTrackEvent(evSpec.Id, evSpec.DurationSec)
				Localization.BroadcastBanner(
					RemotesInit.GetEvent("GameBannerAlert"),
					Localization.GetLiveEventBanner(evSpec.Id, "vi") or evSpec.BannerText,
					Localization.GetLiveEventBanner(evSpec.Id, "en") or evSpec.BannerText,
					evSpec.AccentColor
				)
			end
		end
	end
end)

-- 4d. Sự Kiện Đua Nước Rút Phòng (Room Sprint: Đếm ngược 15s -> Đua 45s -> Trao +50 Ốc Vít Top 1!)
task.spawn(function()
	task.wait(GameConfig.ROOM_SPRINT.InitialDelaySec)
	while true do
		if #Players:GetPlayers() > 0 then
			sprintPhase = "Countdown"
			sprintPhaseEndsAt = os.clock() + GameConfig.ROOM_SPRINT.CountdownSec
			table.clear(sprintScores)
			local bannerRemote = RemotesInit.GetEvent("GameBannerAlert")
			Localization.BroadcastBanner(
				bannerRemote,
				string.format(
					"ĐUA NƯỚC RÚT PHÒNG sau %ds! Chuẩn bị xe tại Xưởng để phóng cùng lúc, Hút Gió & giật +%d Ốc Vít!",
					GameConfig.ROOM_SPRINT.CountdownSec,
					GameConfig.ROOM_SPRINT.WinnerRewardBolts
				),
				string.format(
					"ROOM SPRINT in %ds! Get ready at the Workshop to launch together, Slipstream & win +%d Bolts!",
					GameConfig.ROOM_SPRINT.CountdownSec,
					GameConfig.ROOM_SPRINT.WinnerRewardBolts
				),
				Color3.fromRGB(185, 255, 95)
			)
			task.wait(GameConfig.ROOM_SPRINT.CountdownSec)

			if #Players:GetPlayers() > 0 then
				sprintPhase = "Active"
				sprintActiveStartedAt = os.clock()
				sprintPhaseEndsAt = sprintActiveStartedAt + GameConfig.ROOM_SPRINT.DurationSec
				table.clear(sprintScores)
				Localization.BroadcastBanner(
					bannerRemote,
					string.format(
						"XUẤT PHÁT ĐUA NƯỚC RÚT (%ds)! Phóng xe ngay — Top 1 (>=%dM) nhận +%d Ốc Vít Vàng!",
						GameConfig.ROOM_SPRINT.DurationSec,
						GameConfig.ROOM_SPRINT.MinQualifyMeters,
						GameConfig.ROOM_SPRINT.WinnerRewardBolts
					),
					string.format(
						"ROOM SPRINT GO! (%ds) Launch NOW — #1 Distance (>=%dM) wins +%d Gold Bolts!",
						GameConfig.ROOM_SPRINT.DurationSec,
						GameConfig.ROOM_SPRINT.MinQualifyMeters,
						GameConfig.ROOM_SPRINT.WinnerRewardBolts
					),
					Color3.fromRGB(105, 255, 190)
				)
				task.wait(GameConfig.ROOM_SPRINT.DurationSec)

				local winner: Player? = nil
				local bestSprintM = -1
				local bestSprintTime = math.huge
				for plr, sc in pairs(sprintScores) do
					if plr.Parent == Players and sc.Meters >= GameConfig.ROOM_SPRINT.MinQualifyMeters then
						local isBetter = (sc.Meters > bestSprintM)
							or (sc.Meters == bestSprintM and sc.FinishSec < bestSprintTime)
						if isBetter then
							bestSprintM = sc.Meters
							bestSprintTime = sc.FinishSec
							winner = plr
						end
					end
				end

				if winner and winner.Parent == Players then
					local awarded = DataManager.AddBolts(winner, GameConfig.ROOM_SPRINT.WinnerRewardBolts)
					local wProf = DataManager.GetProfile(winner)
					if awarded > 0 and wProf then
						AnalyticsTracker.LogBoltsSource(winner, awarded, wProf.GoldBolts, "Gameplay", "RoomSprintWinner")
					end
					DataManager.RequestSavePlayer(winner)
					MonetizationService.SyncPerks(winner, false)
					local timeStr = if bestSprintTime < 9999 then string.format(" (%.1fs)", bestSprintTime) else ""
					Localization.BroadcastBanner(
						bannerRemote,
						string.format(
							"QUÁN QUÂN ĐUA NƯỚC RÚT: %s đạt %dM%s và giật +%d Ốc Vít Vàng!",
							winner.DisplayName,
							math.floor(bestSprintM),
							timeStr,
							awarded
						),
						string.format(
							"ROOM SPRINT WINNER: %s reached %dM%s and won +%d Gold Bolts!",
							winner.DisplayName,
							math.floor(bestSprintM),
							timeStr,
							awarded
						),
						Color3.fromRGB(255, 225, 75)
					)
				elseif #Players:GetPlayers() > 0 then
					Localization.BroadcastBanner(
						bannerRemote,
						string.format(
							"Chặng Đua Nước Rút kết thúc! Chưa kỹ sư nào chạm mốc %dM — chuẩn bị cho chặng tiếp theo!",
							GameConfig.ROOM_SPRINT.MinQualifyMeters
						),
						string.format(
							"Room Sprint ended! No racer reached %dM — gear up for the next heat!",
							GameConfig.ROOM_SPRINT.MinQualifyMeters
						),
						Color3.fromRGB(185, 220, 255)
					)
				end
			end

			sprintPhase = "Idle"
			sprintPhaseEndsAt = 0
			table.clear(sprintScores)
		end

		local restSec = math.max(
			15,
			GameConfig.ROOM_SPRINT.IntervalSec - GameConfig.ROOM_SPRINT.CountdownSec - GameConfig.ROOM_SPRINT.DurationSec
		)
		task.wait(restSec)
	end
end)

-- 5. Vòng lặp vật lý xe & Đồng bộ đồng hồ Telemetry cá nhân 5Hz
local telemetryAcc = 0

RunService.Heartbeat:Connect(function(dt: number)
	CartBuilderService.StepAll(dt)

	telemetryAcc += dt
	if telemetryAcc >= 0.2 then
		telemetryAcc = 0
		local nowTick = os.clock()
		local liveEvId, liveEvSec = CartBuilderService.GetActiveTrackEventInfo()

		local sprintSec = if sprintPhase ~= "Idle" then math.max(0, math.ceil(sprintPhaseEndsAt - nowTick)) else 0
		local sprintLeaderName: string? = nil
		local sprintLeaderM = 0
		if sprintPhase == "Active" then
			for _, pCheck in ipairs(Players:GetPlayers()) do
				local stCheck = CartBuilderService.GetActiveCart(pCheck)
				if stCheck and stCheck.Seat.Parent and not stCheck.UsedRocketWarp and stCheck.LaunchClock >= (sprintActiveStartedAt - 3.0) then
					local curM = math.floor(stCheck.MaxMetersThisRun)
					local curFin = stCheck.FinishElapsedSec or math.huge
					local prevSc = sprintScores[pCheck]
					if not prevSc then
						sprintScores[pCheck] = { Meters = curM, FinishSec = curFin }
					else
						if curM > prevSc.Meters then
							prevSc.Meters = curM
						end
						if curFin < prevSc.FinishSec then
							prevSc.FinishSec = curFin
						end
					end
				end
			end
			local leadFinish = math.huge
			for plrSc, sc in pairs(sprintScores) do
				if plrSc.Parent == Players and sc.Meters > 0 then
					local better = (sc.Meters > sprintLeaderM)
						or (sc.Meters == sprintLeaderM and sc.FinishSec < leadFinish)
					if better then
						sprintLeaderM = sc.Meters
						leadFinish = sc.FinishSec
						sprintLeaderName = plrSc.DisplayName
					end
				end
			end
		end

		for _, plr in ipairs(Players:GetPlayers()) do
			local prof = DataManager.GetProfile(plr)
			local qSnap = DataManager.GetDailyQuestSnapshot(plr)
			local achSnap = DataManager.GetAchievementSnapshot(plr)
			local wSnap = DataManager.GetWeeklyChallengeSnapshot(plr)
			local achReadyMask = 0
			local achClaimedMask = 0
			for idx, achId in ipairs(GameConfig.ACHIEVEMENT_ORDER) do
				local bit = math.floor(2 ^ (idx - 1))
				if achSnap.Ready[achId] == true then
					achReadyMask += bit
				end
				if achSnap.Claimed[achId] == true then
					achClaimedMask += bit
				end
			end
			local digest = string.format(
				"%d:%d:%d:%.2f:%d:%d:%d:%d:%d:%d:%d:%d:%d:%s:%d:%d:%d:%s:%s:%s",
				if prof then math.floor(prof.GoldBolts) else 0,
				if prof then math.floor(prof.TotalLaunches) else 0,
				if prof then math.floor(prof.BestMeters) else 0,
				if prof then prof.BestFinishTimeSec else 0,
				if prof then math.floor(prof.TotalRingsCollected) else 0,
				if prof then math.floor(prof.BestOverdriveMeters) else 0,
				if prof then math.floor(prof.TotalLikesReceived) else 0,
				achReadyMask,
				achClaimedMask,
				if prof then math.floor(prof.LastLoginClaimDayKey) else 0,
				qSnap.DayKey,
				wSnap.WeekKey,
				wSnap.Progress,
				tostring(wSnap.Claimed == true),
				qSnap.Progress.LaunchCarts3 or 0,
				qSnap.Progress.CollectRings2 or 0,
				qSnap.Progress.Reach400M or 0,
				tostring(qSnap.Claimed.LaunchCarts3 == true),
				tostring(qSnap.Claimed.CollectRings2 == true),
				tostring(qSnap.Claimed.Reach400M == true)
			)
			if lastProfileDigest[plr] ~= nil and lastProfileDigest[plr] ~= digest then
				MonetizationService.SyncPerks(plr, false)
			end
			lastProfileDigest[plr] = digest

			local plrLang = Localization.GetPlayerLang(plr)
			local liveEvTitleForPlr = if liveEvId then Localization.GetLiveEventTitle(liveEvId, plrLang) else nil
			local st = CartBuilderService.GetActiveCart(plr)
			if st and st.Seat.Parent then
				local meters = math.floor(st.MaxMetersThisRun)
				local biomeIdx = 1
				for idxB, b in ipairs(GameConfig.BIOMES) do
					if meters >= b.StartM and meters <= b.EndM then
						biomeIdx = idxB
						break
					end
				end
				local biomeName = Localization.GetBiomeTitle(biomeIdx, plrLang)

				local intact = 0
				for _, p in ipairs(st.Model:GetChildren()) do
					if p:IsA("BasePart") and p:GetAttribute("IsBreakableBlock") == true then
						intact += 1
					end
				end

				local springsIntact = 0
				for _, spr in ipairs(st.SpringParts) do
					if spr.Parent == st.Model and spr:GetAttribute("IsBreakableBlock") == true then
						springsIntact += 1
					end
				end
				local springReady = (springsIntact > 0) and ((nowTick - st.LastSpringJumpClock) >= GameConfig.VEHICLE.SpringJumpCooldownSec)

				local elapsedSec = st.FinishElapsedSec or math.max(0, nowTick - st.LaunchClock)
				RemotesInit.GetEvent("CartTelemetryUpdate"):FireClient(plr, {
					HasActiveCart = true,
					Meters = meters,
					TargetMeters = GameConfig.TARGET_DISTANCE_M,
					Speed = math.floor(st.Seat.AssemblyLinearVelocity.Magnitude),
					NitroPct = math.floor(st.NitroFuel),
					BlocksIntact = intact,
					SpringsIntact = springsIntact,
					SpringReady = springReady,
					ElapsedSec = math.floor(elapsedSec * 10) / 10,
					IsDrafting = st.IsDrafting,
					IsOverdrive = st.IsOverdrive,
					AirCombo = st.AirComboCount,
					BiomeTitle = biomeName,
					ActiveEventId = liveEvId,
					ActiveEventTitle = liveEvTitleForPlr,
					ActiveEventSec = liveEvSec,
					SprintPhase = sprintPhase,
					SprintSec = sprintSec,
					SprintLeaderName = sprintLeaderName,
					SprintLeaderM = sprintLeaderM,
				})
			else
				RemotesInit.GetEvent("CartTelemetryUpdate"):FireClient(plr, {
					HasActiveCart = false,
					Meters = 0,
					TargetMeters = GameConfig.TARGET_DISTANCE_M,
					Speed = 0,
					NitroPct = 100,
					BlocksIntact = 0,
					SpringsIntact = 0,
					SpringReady = false,
					ElapsedSec = 0,
					IsDrafting = false,
					IsOverdrive = false,
					AirCombo = 0,
					BiomeTitle = Localization.Pick(
						plrLang,
						"Xưởng Đóng Xe Đỉnh Đồi - Mở Bảng Vẽ [B] để chế tạo!",
						"Hilltop Workshop - Open Draw Board [B] to build!"
					),
					ActiveEventId = liveEvId,
					ActiveEventTitle = liveEvTitleForPlr,
					ActiveEventSec = liveEvSec,
					SprintPhase = sprintPhase,
					SprintSec = sprintSec,
					SprintLeaderName = sprintLeaderName,
					SprintLeaderM = sprintLeaderM,
				})
			end
		end
	end
end)

print(string.format("[DrawWeldCartSurvival - %s] Khoi tao thanh cong! Xuong ve xe 2D->3D va Thung lung 1000M san sang.", GameConfig.UPDATE_VERSION_TITLE))
