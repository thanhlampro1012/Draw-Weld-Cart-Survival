--!strict
-- Điểm khởi chạy trung tâm trên Server cho Game 08: Tự Vẽ & Đóng Xe Vượt Địa Hình Tử Thần (v2.3 Cross-Audited)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local RemotesInit = require(Shared:WaitForChild("RemotesInit"))

local ServerFolder = script.Parent :: Instance
local CanyonTrackBuilder = require(ServerFolder:WaitForChild("CanyonTrackBuilder"))
local DataManager = require(ServerFolder:WaitForChild("DataManager"))
local AnalyticsTracker = require(ServerFolder:WaitForChild("AnalyticsTracker"))
local CartBuilderService = require(ServerFolder:WaitForChild("CartBuilderService"))
local MonetizationService = require(ServerFolder:WaitForChild("MonetizationService"))

-- 1. Dựng Thung Lũng 1,000M & Khởi tạo toàn bộ dịch vụ
RemotesInit.GetFolder()
CanyonTrackBuilder.BuildWorld()
DataManager.Init()
MonetizationService.Init()

-- 2. Lắng nghe yêu cầu Đóng Xe từ Bảng Vẽ 2D, Gara 3 Khe Bản Vẽ & Điều khiển Nitro / Thu hồi xe
local lastSlotSaveClock: { [Player]: number } = {}
local lastCopyTopClock: { [Player]: number } = {}

local function sanitizeSlotCellsForPlayer(player: Player, rawCells: any): { { number } }
	local out: { { number } } = {}
	if type(rawCells) ~= "table" then
		return out
	end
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

	local inspectCap = math.min(#rawCells, GameConfig.MAX_RAW_PAYLOAD_ENTRIES)
	for i = 1, inspectCap do
		if #out >= maxBlocks then
			break
		end
		local entry = rawCells[i]
		if type(entry) == "table" and #entry >= 3 then
			local rawC = tonumber(entry[1])
			local rawR = tonumber(entry[2])
			local rawT = tonumber(entry[3])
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
					elseif cType == GameConfig.CELL_TYPES.Frame then
						occupied[key] = true
						table.insert(out, { col, row, cType })
					end
				end
			end
		end
	end
	return out
end

RemotesInit.GetEvent("BlueprintSlotRequest").OnServerEvent:Connect(function(player: Player, slotIndex: any, rawCells: any)
	local now = os.clock()
	if lastSlotSaveClock[player] and (now - lastSlotSaveClock[player]) < GameConfig.BLUEPRINT_SLOT_SAVE_COOLDOWN_SEC then
		RemotesInit.GetEvent("GameBannerAlert"):FireClient(
			player,
			"Vui lòng đợi 1 giây trước khi lưu khe bản vẽ tiếp theo!",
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
	if not DataManager.GetProfile(player) then
		return
	end

	lastSlotSaveClock[player] = now
	local filtered = sanitizeSlotCellsForPlayer(player, rawCells)
	local savedOk, savedCells = DataManager.SaveBlueprintSlot(player, slotIdx, filtered)
	if not savedOk or not savedCells then
		RemotesInit.GetEvent("GameBannerAlert"):FireClient(
			player,
			string.format("Cần vẽ tối thiểu 3 khối hợp lệ trước khi lưu vào Khe %d!", slotIdx),
			Color3.fromRGB(255, 165, 85)
		)
		return
	end

	DataManager.RequestSavePlayer(player)
	MonetizationService.SyncPerks(player, false)
	RemotesInit.GetEvent("GameBannerAlert"):FireClient(
		player,
		string.format("Đã lưu bản vẽ (%d khối) vào Khe %d thành công!", #savedCells, slotIdx),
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
		RemotesInit.GetEvent("GameBannerAlert"):FireClient(
			player,
			"Hiện chưa có bản vẽ kỹ sư khác trong phòng để sao chép! Thử mẫu Tên Lửa / Tàu Lượn nhé!",
			Color3.fromRGB(255, 205, 95)
		)
		return
	end

	-- Sắp xếp ưu tiên nghiêm ngặt (Ghế -> Bánh -> Nitro -> Giáp -> Cánh -> Nam Châm -> Khung)
	-- đảm bảo người chơi F2P (18 khối) sao chép xe VIP (36 khối) KHÔNG BAO GIỜ bị rớt Ghế hoặc Bánh Xe!
	local copyTypePriority: { [number]: number } = {
		[GameConfig.CELL_TYPES.Seat] = 1,
		[GameConfig.CELL_TYPES.Wheel] = 2,
		[GameConfig.CELL_TYPES.Thruster] = 3,
		[GameConfig.CELL_TYPES.BumperBlock] = 4,
		[GameConfig.CELL_TYPES.GliderWing] = 5,
		[GameConfig.CELL_TYPES.MagnetBlock] = 6,
		[GameConfig.CELL_TYPES.Frame] = 7,
	}
	local prioritized: { { number } } = {}
	for _, cell in ipairs(bestBlueprint) do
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

RemotesInit.GetEvent("SpawnDrawnCartRequest").OnServerEvent:Connect(function(player: Player, blueprintCells: any)
	if blueprintCells ~= nil and type(blueprintCells) ~= "table" then
		return
	end
	if CartBuilderService.SpawnCartFromBlueprint(player, blueprintCells) then
		MonetizationService.SyncPerks(player, false)
	end
end)

RemotesInit.GetEvent("CartControlEvent").OnServerEvent:Connect(function(player: Player, cmd: any, flag: any)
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
	end
end)

-- 3. Quản lý vòng đời Kỹ sư vào / rời phòng
local charAddedConns: { [Player]: RBXScriptConnection } = {}
local lastProfileDigest: { [Player]: string } = {}

local function onPlayerAdded(player: Player)
	local prof = DataManager.LoadPlayer(player)
	if not prof then
		return
	end
	AnalyticsTracker.LogOnboardingStep(player, 1, "JoinedWorkshop")
	MonetizationService.CheckOwnedPasses(player)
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
				RemotesInit.GetEvent("GameBannerAlert"):FireClient(
					player,
					string.format(
						"[%s] Mở Nâng Cấp nhập mã TURBO25 (+100 Ốc Vít), sơn khung xe & bám đuôi Hút Gió đua nhóm!",
						GameConfig.UPDATE_VERSION_TITLE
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
	lastProfileDigest[player] = nil
	CartBuilderService.CleanupPlayer(player)
	MonetizationService.CleanupPlayer(player)
	AnalyticsTracker.CleanupPlayer(player)
	DataManager.CleanupPlayer(player)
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
	table.sort(ranked, function(x, y)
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
				local digest = string.format(
					"%d:%s:%d:%.2f:%s:%s:%s:%s",
					item.Player.UserId,
					item.Player.DisplayName,
					math.floor(prof.BestMeters),
					prof.BestFinishTimeSec,
					matKey,
					paintId,
					tostring(prof.HasMonsterWheels),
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
					Digest = digest,
				}
				break
			end
		end
	end
	CanyonTrackBuilder.UpdateChampionShowcase(champShowcase)
end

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
		table.sort(displayRows, function(a, b)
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
		table.sort(speedRows, function(a, b)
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
				RemotesInit.GetEvent("GameBannerAlert"):FireAllClients(evSpec.BannerText, evSpec.AccentColor)
			end
		end
	end
end)

-- 5. Vòng lặp vật lý xe & Đồng bộ đồng hồ Telemetry cá nhân 5Hz
local telemetryAcc = 0

RunService.Heartbeat:Connect(function(dt: number)
	CartBuilderService.StepAll(dt)

	telemetryAcc += dt
	if telemetryAcc >= 0.2 then
		telemetryAcc = 0
		local liveEvId, liveEvSec = CartBuilderService.GetActiveTrackEventInfo()
		local liveEvSpec = if liveEvId then GameConfig.LIVE_TRACK_EVENTS[liveEvId] else nil
		local liveEvTitle = if liveEvSpec then liveEvSpec.Title else nil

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
				"%d:%d:%d:%.2f:%d:%d:%d:%d:%d:%d:%d:%s:%d:%d:%d:%s:%s:%s",
				if prof then math.floor(prof.GoldBolts) else 0,
				if prof then math.floor(prof.TotalLaunches) else 0,
				if prof then math.floor(prof.BestMeters) else 0,
				if prof then prof.BestFinishTimeSec else 0,
				if prof then math.floor(prof.TotalRingsCollected) else 0,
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

			local st = CartBuilderService.GetActiveCart(plr)
			if st and st.Seat.Parent then
				local meters = math.floor(st.MaxMetersThisRun)
				local biomeName = GameConfig.BIOMES[1].Title
				for _, b in ipairs(GameConfig.BIOMES) do
					if meters >= b.StartM and meters <= b.EndM then
						biomeName = b.Title
						break
					end
				end

				local intact = 0
				for _, p in ipairs(st.Model:GetChildren()) do
					if p:IsA("BasePart") and p:GetAttribute("IsBreakableBlock") == true then
						intact += 1
					end
				end

				local elapsedSec = st.FinishElapsedSec or math.max(0, os.clock() - st.LaunchClock)
				RemotesInit.GetEvent("CartTelemetryUpdate"):FireClient(plr, {
					HasActiveCart = true,
					Meters = meters,
					TargetMeters = GameConfig.TARGET_DISTANCE_M,
					Speed = math.floor(st.Seat.AssemblyLinearVelocity.Magnitude),
					NitroPct = math.floor(st.NitroFuel),
					BlocksIntact = intact,
					ElapsedSec = math.floor(elapsedSec * 10) / 10,
					IsDrafting = st.IsDrafting,
					BiomeTitle = biomeName,
					ActiveEventId = liveEvId,
					ActiveEventTitle = liveEvTitle,
					ActiveEventSec = liveEvSec,
				})
			else
				RemotesInit.GetEvent("CartTelemetryUpdate"):FireClient(plr, {
					HasActiveCart = false,
					Meters = 0,
					TargetMeters = GameConfig.TARGET_DISTANCE_M,
					Speed = 0,
					NitroPct = 100,
					BlocksIntact = 0,
					ElapsedSec = 0,
					IsDrafting = false,
					BiomeTitle = "Xưởng Đóng Xe Đỉnh Đồi - Mở Bảng Vẽ [B] để chế tạo!",
					ActiveEventId = liveEvId,
					ActiveEventTitle = liveEvTitle,
					ActiveEventSec = liveEvSec,
				})
			end
		end
	end
end)

print(string.format("[DrawWeldCartSurvival - %s] Khoi tao thanh cong! Xuong ve xe 2D->3D va Thung lung 1000M san sang.", GameConfig.UPDATE_VERSION_TITLE))
