--!strict
-- Quản lý DataStoreService an toàn (Hardened) cho Draw & Weld Cart Survival:
-- Lưu Ốc Vít Vàng, Kỷ lục Mét, Vật liệu Khung xe, Giới hạn Khối vẽ, Bản vẽ xe tự chế gần nhất (SavedBlueprint - Tăng mạnh D1-D28 Retention!)
-- & Biên lai ProcessReceipt Idempotent.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BoltsReceiptPolicy = require(Shared:WaitForChild("BoltsReceiptPolicy"))
local GameConfig = require(Shared:WaitForChild("GameConfig"))

local DataManager = {}

local IS_STUDIO = RunService:IsStudio()
local DATASTORE_NAME = "DrawWeldCart_Data_v1"
local GLOBAL_BEST_DATASTORE_NAME = "DrawWeldCart_GlobalBestM_v1"
local GLOBAL_SPEEDRUN_DATASTORE_NAME = "DrawWeldCart_GlobalSpeedrun_v1"
local EFFECTIVE_DATASTORE_NAME = if IS_STUDIO then DATASTORE_NAME .. "_STUDIO" else DATASTORE_NAME
local EFFECTIVE_GLOBAL_BEST_NAME = if IS_STUDIO then GLOBAL_BEST_DATASTORE_NAME .. "_STUDIO" else GLOBAL_BEST_DATASTORE_NAME
local EFFECTIVE_GLOBAL_SPEEDRUN_NAME = if IS_STUDIO then GLOBAL_SPEEDRUN_DATASTORE_NAME .. "_STUDIO" else GLOBAL_SPEEDRUN_DATASTORE_NAME
local DATA_SCHEMA_VERSION = 2
local SESSION_LOCK_TTL_SEC = 300
local CURRENT_JOB_ID = if #game.JobId > 0 then game.JobId else HttpService:GenerateGUID(false)
local MAX_SAVED_RECEIPTS = 50
local BASE_BLUEPRINT_SLOT_COUNT = 3
local BLUEPRINT_SLOT_COUNT = 4
local MAX_STORED_BLUEPRINT_BLOCKS = 40
local MAX_RAW_BLUEPRINT_INSPECT = 96
local MIN_DATASTORE_FLUSH_INTERVAL = 6.0
local MIN_GLOBAL_SUBMIT_INTERVAL = 30.0
local MAX_USERNAME_CACHE_SIZE = 200
local MAX_REDEEMED_CODES = 50
local MAX_ONBOARDING_STEPS = 16
local VALID_FLAME_SKINS: { [string]: boolean } = {
	ClassicOrange = true,
	PlasmaBlue = true,
	VoidPurple = true,
	EmeraldJet = true,
}
local VALID_PAINT_THEMES: { [string]: boolean } = {
	DefaultMaterial = true,
	CyberCyan = true,
	CrimsonRacer = true,
	ObsidianNeon = true,
	SolarGold = true,
	PlasmaEmerald = true,
}
local VALID_DAILY_QUESTS: { [string]: boolean } = {
	LaunchCarts3 = true,
	CollectRings2 = true,
	Reach400M = true,
}
local VALID_ACHIEVEMENTS: { [string]: boolean } = {
	FirstFinish1000M = true,
	SpeedrunUnder40s = true,
	RingCollector10 = true,
	VeteranLauncher15 = true,
	FullGarage3Slots = true,
	FlameCollector2 = true,
	OverdriveSurvivor = true,
	PopularBuilder = true,
}

local function getCurrentUtcDayKey(): number
	return math.floor(os.time() / 86400)
end

local function getCurrentUtcWeekKey(): number
	return math.floor(os.time() / (7 * 86400))
end

local store: GlobalDataStore? = nil
local globalBestStore: OrderedDataStore? = nil
local globalSpeedrunStore: OrderedDataStore? = nil
pcall(function()
	store = DataStoreService:GetDataStore(EFFECTIVE_DATASTORE_NAME)
end)
pcall(function()
	globalBestStore = DataStoreService:GetOrderedDataStore(EFFECTIVE_GLOBAL_BEST_NAME)
end)
pcall(function()
	globalSpeedrunStore = DataStoreService:GetOrderedDataStore(EFFECTIVE_GLOBAL_SPEEDRUN_NAME)
end)

export type GlobalLeaderboardEntry = {
	UserId: number,
	DisplayName: string,
	BestMeters: number,
}

export type GlobalSpeedrunEntry = {
	UserId: number,
	DisplayName: string,
	BestFinishTimeSec: number,
}

export type SessionLock = {
	jobId: string,
	lockedAt: number,
}

export type EngineerProfile = {
	SessionLock: SessionLock?,
	GoldBolts: number,
	BestMeters: number,
	BestFinishTimeSec: number,
	TotalLaunches: number,
	TotalRingsCollected: number,
	BestOverdriveMeters: number,
	TotalLikesReceived: number,
	HasIronFrame: boolean,
	HasInkUpgrade: boolean,
	HasTurboNitro: boolean,
	HasExtraGarageSlot: boolean,
	HasTitaniumVIP: boolean,
	HasDoubleBolts: boolean,
	HasMonsterWheels: boolean,
	SavedBlueprint: { { number } },
	BlueprintSlots: { [number]: { { number } } },
	OwnedFlameSkins: { [string]: boolean },
	EquippedFlameSkin: string,
	OwnedPaintThemes: { [string]: boolean },
	EquippedPaintTheme: string,
	RedeemedCodes: { [string]: boolean },
	LoggedOnboardingSteps: { [string]: boolean },
	DailyQuestDayKey: number,
	DailyQuestProgress: { [string]: number },
	DailyQuestClaimed: { [string]: boolean },
	LoginStreakCount: number,
	LastLoginClaimDayKey: number,
	ClaimedAchievements: { [string]: boolean },
	WeeklyChallengeWeekKey: number,
	WeeklyChallengeProgress: number,
	WeeklyChallengeClaimed: boolean,
	GraphicsQuality: number,
	ProcessedReceipts: { string },
	LoadedFromStore: boolean,
}

local profiles: { [Player]: EngineerProfile } = {}
local friendCountCache: { [Player]: number } = {}
local loadingPlayers: { [Player]: boolean } = {}
local lockOwned: { [Player]: boolean } = {}
local savingLocks: { [Player]: boolean } = {}
local pendingSaveFlags: { [Player]: boolean } = {}
local pendingReleaseFlags: { [Player]: boolean } = {}
local lastSaveSuccess: { [Player]: boolean } = {}
local closingPlayers: { [Player]: boolean } = {}
local reservedBolts: { [Player]: number } = {}
local removedReceipts: { [Player]: { [string]: boolean } } = {}
local activeSaves = 0
local lastFlushClock: { [Player]: number } = {}
local pendingSaveScheduled: { [Player]: boolean } = {}
local lastGlobalSubmitClock: { [Player]: number } = {}
local lastGlobalSubmittedMeters: { [Player]: number } = {}
local pendingGlobalSubmit: { [Player]: boolean } = {}
local lastGlobalSpeedrunClock: { [Player]: number } = {}
local lastGlobalSpeedrunCenti: { [Player]: number } = {}
local pendingGlobalSpeedrun: { [Player]: boolean } = {}
local userNameCache: { [number]: string } = {}
local userNameCacheCount = 0

local function createEmptyBlueprintSlots(): { [number]: { { number } } }
	local slots: { [number]: { { number } } } = {}
	for slotIdx = 1, BLUEPRINT_SLOT_COUNT do
		slots[slotIdx] = {}
	end
	return slots
end

local function createDefaultProfile(loadedOk: boolean): EngineerProfile
	return {
		SessionLock = nil,
		GoldBolts = 65,
		BestMeters = 0,
		BestFinishTimeSec = 0,
		TotalLaunches = 0,
		TotalRingsCollected = 0,
		BestOverdriveMeters = 0,
		TotalLikesReceived = 0,
		HasIronFrame = false,
		HasInkUpgrade = false,
		HasTurboNitro = false,
		HasExtraGarageSlot = false,
		HasTitaniumVIP = false,
		HasDoubleBolts = false,
		HasMonsterWheels = false,
		SavedBlueprint = {},
		BlueprintSlots = createEmptyBlueprintSlots(),
		OwnedFlameSkins = { ClassicOrange = true },
		EquippedFlameSkin = "ClassicOrange",
		OwnedPaintThemes = { DefaultMaterial = true },
		EquippedPaintTheme = "DefaultMaterial",
		RedeemedCodes = {},
		LoggedOnboardingSteps = {},
		DailyQuestDayKey = getCurrentUtcDayKey(),
		DailyQuestProgress = {},
		DailyQuestClaimed = {},
		LoginStreakCount = 0,
		LastLoginClaimDayKey = 0,
		ClaimedAchievements = {},
		WeeklyChallengeWeekKey = getCurrentUtcWeekKey(),
		WeeklyChallengeProgress = 0,
		WeeklyChallengeClaimed = false,
		GraphicsQuality = 2,
		ProcessedReceipts = {},
		LoadedFromStore = loadedOk,
	}
end

local function sanitizeFlameSkinsFromStore(rawOwned: unknown, rawEquipped: unknown): ({ [string]: boolean }, string)
	local owned: { [string]: boolean } = { ClassicOrange = true }
	if type(rawOwned) == "table" then
		for k, v in pairs(rawOwned :: { [unknown]: unknown }) do
			if type(k) == "string" and v == true and VALID_FLAME_SKINS[k] then
				owned[k] = true
			end
		end
	end
	local equipped = "ClassicOrange"
	if type(rawEquipped) == "string" and VALID_FLAME_SKINS[rawEquipped] and owned[rawEquipped] then
		equipped = rawEquipped
	end
	return owned, equipped
end

local function sanitizePaintThemesFromStore(rawOwned: unknown, rawEquipped: unknown): ({ [string]: boolean }, string)
	local owned: { [string]: boolean } = { DefaultMaterial = true }
	if type(rawOwned) == "table" then
		for k, v in pairs(rawOwned :: { [unknown]: unknown }) do
			if type(k) == "string" and v == true and VALID_PAINT_THEMES[k] then
				owned[k] = true
			end
		end
	end
	local equipped = "DefaultMaterial"
	if type(rawEquipped) == "string" and VALID_PAINT_THEMES[rawEquipped] and owned[rawEquipped] then
		equipped = rawEquipped
	end
	return owned, equipped
end

local function sanitizeRedeemedCodesFromStore(rawCodes: unknown): { [string]: boolean }
	local out: { [string]: boolean } = {}
	if type(rawCodes) ~= "table" then
		return out
	end
	local count = 0
	for k, v in pairs(rawCodes :: { [unknown]: unknown }) do
		if count >= MAX_REDEEMED_CODES then
			break
		end
		if type(k) == "string" and #k > 0 and #k <= 32 and v == true then
			out[string.upper(k)] = true
			count += 1
		end
	end
	return out
end

local function sanitizeOnboardingStepsFromStore(rawSteps: unknown): { [string]: boolean }
	local out: { [string]: boolean } = {}
	if type(rawSteps) ~= "table" then
		return out
	end
	local count = 0
	for k, v in pairs(rawSteps :: { [unknown]: unknown }) do
		if count >= MAX_ONBOARDING_STEPS then
			break
		end
		if type(k) == "string" and #k > 0 and #k <= 48 and v == true then
			out[k] = true
			count += 1
		end
	end
	return out
end

local function sanitizeClaimedAchievementsFromStore(rawAch: unknown): { [string]: boolean }
	local out: { [string]: boolean } = {}
	if type(rawAch) ~= "table" then
		return out
	end
	for k, v in pairs(rawAch :: { [unknown]: unknown }) do
		if type(k) == "string" and VALID_ACHIEVEMENTS[k] and v == true then
			out[k] = true
		end
	end
	return out
end

local function sanitizeDailyQuestStateFromStore(
	rawDayKey: unknown,
	rawProgress: unknown,
	rawClaimed: unknown
): (number, { [string]: number }, { [string]: boolean })
	local today = getCurrentUtcDayKey()
	local dayNum = tonumber(rawDayKey)
	if not dayNum or dayNum ~= dayNum or math.floor(dayNum) ~= today then
		return today, {}, {}
	end
	local cleanProgress: { [string]: number } = {}
	if type(rawProgress) == "table" then
		for k, v in pairs(rawProgress :: { [unknown]: unknown }) do
			if type(k) == "string" and VALID_DAILY_QUESTS[k] then
				local n = tonumber(v)
				if n and n == n and n >= 0 and n < math.huge then
					cleanProgress[k] = math.min(10000, math.floor(n))
				end
			end
		end
	end
	local cleanClaimed: { [string]: boolean } = {}
	if type(rawClaimed) == "table" then
		for k, v in pairs(rawClaimed :: { [unknown]: unknown }) do
			if type(k) == "string" and VALID_DAILY_QUESTS[k] and v == true then
				cleanClaimed[k] = true
			end
		end
	end
	return today, cleanProgress, cleanClaimed
end

local function ensureDailyQuestDayCurrent(prof: EngineerProfile)
	local today = getCurrentUtcDayKey()
	if prof.DailyQuestDayKey ~= today then
		prof.DailyQuestDayKey = today
		prof.DailyQuestProgress = {}
		prof.DailyQuestClaimed = {}
	end
end

local function sanitizeWeeklyChallengeFromStore(rawWeekKey: unknown, rawProgress: unknown, rawClaimed: unknown): (number, number, boolean)
	local thisWeek = getCurrentUtcWeekKey()
	local wNum = tonumber(rawWeekKey)
	if not wNum or wNum ~= wNum or math.floor(wNum) ~= thisWeek then
		return thisWeek, 0, false
	end
	local pNum = tonumber(rawProgress)
	local cleanProg = if pNum and pNum == pNum and pNum >= 0 and pNum < math.huge
		then math.min(10000, math.floor(pNum))
		else 0
	return thisWeek, cleanProg, (rawClaimed == true)
end

local function ensureWeeklyChallengeCurrent(prof: EngineerProfile)
	local thisWeek = getCurrentUtcWeekKey()
	if prof.WeeklyChallengeWeekKey ~= thisWeek then
		prof.WeeklyChallengeWeekKey = thisWeek
		prof.WeeklyChallengeProgress = 0
		prof.WeeklyChallengeClaimed = false
	end
end

local function sanitizeSavedBlueprintFromStore(raw: unknown): { { number } }
	local out: { { number } } = {}
	if type(raw) ~= "table" then
		return out
	end
	local rawList = raw :: { unknown }
	local occupied: { [string]: boolean } = {}
	local inspectLimit = math.min(#rawList, MAX_RAW_BLUEPRINT_INSPECT)
	for i = 1, inspectLimit do
		if #out >= MAX_STORED_BLUEPRINT_BLOCKS then
			break
		end
		local entry = rawList[i]
		if type(entry) == "table" then
			local cell = entry :: { unknown }
			if #cell >= 3 then
				local c = tonumber(cell[1])
				local r = tonumber(cell[2])
				local t = tonumber(cell[3])
				if c and r and t and c == c and r == r and t == t then
					local ci, ri, ti = math.floor(c), math.floor(r), math.floor(t)
					local key = tostring(ci) .. "_" .. tostring(ri)
					if ci >= 1 and ci <= 12 and ri >= 1 and ri <= 7 and ti >= 1 and ti <= 8 and not occupied[key] then
						occupied[key] = true
						table.insert(out, { ci, ri, ti })
					end
				end
			end
		end
	end
	return out
end

local function sanitizeBlueprintSlotsFromStore(rawSlots: unknown, legacySavedBlueprint: { { number } }): { [number]: { { number } } }
	local slots = createEmptyBlueprintSlots()
	if type(rawSlots) == "table" then
		local slotsMap = rawSlots :: { [unknown]: unknown }
		for slotIdx = 1, BLUEPRINT_SLOT_COUNT do
			local rawSlot = slotsMap[slotIdx]
			if rawSlot == nil then
				rawSlot = slotsMap[tostring(slotIdx)]
			end
			slots[slotIdx] = sanitizeSavedBlueprintFromStore(rawSlot)
		end
	end
	-- Tương thích ngược 100%: người chơi cũ đã có SavedBlueprint -> tự động nạp vào Khe 1 mặc định
	if #slots[1] < 3 and #legacySavedBlueprint >= 3 then
		slots[1] = sanitizeSavedBlueprintFromStore(legacySavedBlueprint)
	end
	return slots
end

local function refreshLeaderstats(player: Player, prof: EngineerProfile)
	local ls = player:FindFirstChild("leaderstats") :: Folder?
	if not ls then
		local f = Instance.new("Folder")
		f.Name = "leaderstats"
		f.Parent = player
		ls = f
	end
	if ls then
		local bestM = ls:FindFirstChild("Ky Luc M") :: IntValue?
		if not bestM then
			local c = Instance.new("IntValue")
			c.Name = "Ky Luc M"
			c.Parent = ls
			bestM = c
		end
		if bestM then
			bestM.Value = math.floor(prof.BestMeters)
		end

		local bolts = ls:FindFirstChild("Oc Vit Vang") :: IntValue?
		if not bolts then
			local c = Instance.new("IntValue")
			c.Name = "Oc Vit Vang"
			c.Parent = ls
			bolts = c
		end
		if bolts then
			bolts.Value = BoltsReceiptPolicy.availableBolts(prof.GoldBolts, reservedBolts[player] or 0)
		end
	end
end

function DataManager.LoadPlayer(player: Player): EngineerProfile?
	local prof = createDefaultProfile(store == nil)
	local key = "Engineer_" .. tostring(player.UserId)
	loadingPlayers[player] = true
	lockOwned[player] = false

	if store then
		local storeRef: GlobalDataStore = store
		for _ = 1, 3 do
			local rawLoaded: unknown = nil
			local lockBusy = false
			local ok = pcall(function()
				storeRef:UpdateAsync(key, function(oldRaw: unknown): unknown
					rawLoaded = nil
					lockBusy = false
					local nowSec = os.time()
					local nextData: { [string]: unknown } = {}
					if type(oldRaw) == "table" then
						local oldTbl = oldRaw :: { [string]: unknown }
						local oldLock = oldTbl.SessionLock
						if type(oldLock) == "table" then
							local lockTbl = oldLock :: { jobId: unknown, lockedAt: unknown }
							local lockJob = if type(lockTbl.jobId) == "string" then lockTbl.jobId else ""
							local lockedAt = if type(lockTbl.lockedAt) == "number" then lockTbl.lockedAt else 0
							if lockJob ~= "" and lockJob ~= CURRENT_JOB_ID and (nowSec - lockedAt) < SESSION_LOCK_TTL_SEC then
								lockBusy = true
								return nil
							end
						end
						nextData = table.clone(oldTbl)
						rawLoaded = oldRaw
					end
					nextData.SchemaVersion = DATA_SCHEMA_VERSION
					nextData.SessionLock = { jobId = CURRENT_JOB_ID, lockedAt = nowSec }
					return nextData
				end)
			end)
			if ok and not lockBusy then
				prof.LoadedFromStore = true
				lockOwned[player] = true
				prof.SessionLock = { jobId = CURRENT_JOB_ID, lockedAt = os.time() }
				if type(rawLoaded) == "table" then
					local saved = rawLoaded :: { [string]: unknown }
					local savedBolts = tonumber(saved.GoldBolts)
					if savedBolts and savedBolts == savedBolts and savedBolts >= 0 and savedBolts < math.huge then
						prof.GoldBolts = math.floor(savedBolts)
					end
					local savedBest = tonumber(saved.BestMeters)
					if savedBest and savedBest == savedBest and savedBest >= 0 and savedBest < math.huge then
						prof.BestMeters = math.floor(savedBest)
					end
					local savedFinishTime = tonumber(saved.BestFinishTimeSec)
					if savedFinishTime and savedFinishTime == savedFinishTime and savedFinishTime >= 5 and savedFinishTime <= 3600 then
						prof.BestFinishTimeSec = math.floor(savedFinishTime * 100 + 0.5) / 100
					end
					local savedLaunches = tonumber(saved.TotalLaunches)
					if savedLaunches and savedLaunches == savedLaunches and savedLaunches >= 0 and savedLaunches < math.huge then
						prof.TotalLaunches = math.floor(savedLaunches)
					end
					local savedRings = tonumber(saved.TotalRingsCollected)
					if savedRings and savedRings == savedRings and savedRings >= 0 and savedRings <= 1000000 then
						prof.TotalRingsCollected = math.floor(savedRings)
					end
					local savedOdM = tonumber(saved.BestOverdriveMeters)
					if savedOdM and savedOdM == savedOdM and savedOdM >= 0 and savedOdM <= 1000 then
						prof.BestOverdriveMeters = math.floor(savedOdM)
					end
					local savedLikes = tonumber(saved.TotalLikesReceived)
					if savedLikes and savedLikes == savedLikes and savedLikes >= 0 and savedLikes <= 1000000 then
						prof.TotalLikesReceived = math.floor(savedLikes)
					end
					if saved.HasIronFrame == true then
						prof.HasIronFrame = true
					end
					if saved.HasInkUpgrade == true then
						prof.HasInkUpgrade = true
					end
					if saved.HasTurboNitro == true then
						prof.HasTurboNitro = true
					end
					if saved.HasExtraGarageSlot == true then
						prof.HasExtraGarageSlot = true
					end
					if saved.HasTitaniumVIP == true then
						prof.HasTitaniumVIP = true
					end
					if saved.HasDoubleBolts == true then
						prof.HasDoubleBolts = true
					end
					if saved.HasMonsterWheels == true then
						prof.HasMonsterWheels = true
					end
					prof.SavedBlueprint = sanitizeSavedBlueprintFromStore(saved.SavedBlueprint)
					prof.BlueprintSlots = sanitizeBlueprintSlotsFromStore(saved.BlueprintSlots, prof.SavedBlueprint)
					local cleanOwned, cleanEquipped = sanitizeFlameSkinsFromStore(saved.OwnedFlameSkins, saved.EquippedFlameSkin)
					prof.OwnedFlameSkins = cleanOwned
					prof.EquippedFlameSkin = cleanEquipped
					local cleanPaintOwned, cleanPaintEquipped = sanitizePaintThemesFromStore(saved.OwnedPaintThemes, saved.EquippedPaintTheme)
					prof.OwnedPaintThemes = cleanPaintOwned
					prof.EquippedPaintTheme = cleanPaintEquipped
					prof.RedeemedCodes = sanitizeRedeemedCodesFromStore(saved.RedeemedCodes)
					prof.LoggedOnboardingSteps = sanitizeOnboardingStepsFromStore(saved.LoggedOnboardingSteps)
					local dKey, dProg, dClaimed = sanitizeDailyQuestStateFromStore(
						saved.DailyQuestDayKey,
						saved.DailyQuestProgress,
						saved.DailyQuestClaimed
					)
					prof.DailyQuestDayKey = dKey
					prof.DailyQuestProgress = dProg
					prof.DailyQuestClaimed = dClaimed
					local savedStreak = tonumber(saved.LoginStreakCount)
					if savedStreak and savedStreak == savedStreak and savedStreak >= 0 and savedStreak < 10000 then
						prof.LoginStreakCount = math.floor(savedStreak)
					end
					local savedLastLogin = tonumber(saved.LastLoginClaimDayKey)
					if savedLastLogin and savedLastLogin == savedLastLogin and savedLastLogin >= 0 and savedLastLogin < math.huge then
						prof.LastLoginClaimDayKey = math.floor(savedLastLogin)
					end
					prof.ClaimedAchievements = sanitizeClaimedAchievementsFromStore(saved.ClaimedAchievements)
					local wKey, wProg, wClaimed = sanitizeWeeklyChallengeFromStore(
						saved.WeeklyChallengeWeekKey,
						saved.WeeklyChallengeProgress,
						saved.WeeklyChallengeClaimed
					)
					prof.WeeklyChallengeWeekKey = wKey
					prof.WeeklyChallengeProgress = wProg
					prof.WeeklyChallengeClaimed = wClaimed
					local savedGfx = tonumber(saved.GraphicsQuality)
					if savedGfx and savedGfx == savedGfx and savedGfx >= 1 and savedGfx <= 3 then
						prof.GraphicsQuality = math.clamp(math.floor(savedGfx), 1, 3)
					end
					if type(saved.ProcessedReceipts) == "table" then
						local savedReceipts = saved.ProcessedReceipts :: { unknown }
						for i = 1, math.min(#savedReceipts, MAX_SAVED_RECEIPTS) do
							local rId = savedReceipts[i]
							if type(rId) == "string" then
								table.insert(prof.ProcessedReceipts, rId)
							end
						end
					end
				end
				break
			end
			task.wait(0.4)
		end
	end

	loadingPlayers[player] = nil

	if player.Parent ~= Players then
		if lockOwned[player] and store then
			local storeRef = store :: GlobalDataStore
			activeSaves += 1
			task.spawn(function()
				pcall(function()
					storeRef:UpdateAsync(key, function(oldRaw: unknown): unknown
						if type(oldRaw) ~= "table" then
							return nil
						end
						local oldTbl = oldRaw :: { [string]: unknown }
						local oldLock = oldTbl.SessionLock
						if type(oldLock) == "table" then
							local lockTbl = oldLock :: { jobId: unknown, lockedAt: unknown }
							if lockTbl.jobId == CURRENT_JOB_ID then
								local nextTbl = table.clone(oldTbl)
								nextTbl.SessionLock = nil
								return nextTbl
							end
						end
						return nil
					end)
				end)
				activeSaves = math.max(0, activeSaves - 1)
			end)
		end
		lockOwned[player] = nil
		return nil
	end

	profiles[player] = prof
	refreshLeaderstats(player, prof)
	if prof.BestMeters >= 10 then
		DataManager.SubmitGlobalBestMeters(player, prof.BestMeters)
	end
	if prof.BestFinishTimeSec >= 5 then
		DataManager.SubmitGlobalSpeedrunTime(player, prof.BestFinishTimeSec)
	end
	return prof
end

function DataManager.IsLoading(player: Player): boolean
	return loadingPlayers[player] == true
end

function DataManager.IsReady(player: Player): boolean
	return profiles[player] ~= nil and (lockOwned[player] == true or IS_STUDIO)
end

function DataManager.SavePlayer(player: Player, releaseLock: boolean?): boolean
	local prof = profiles[player]
	if not prof or not store then
		return true
	end
	if not prof.LoadedFromStore or not lockOwned[player] then
		warn("[DataManager] Bo qua UpdateAsync cho " .. player.Name .. " vi chua giu SessionLock.")
		return false
	end

	-- Tuần tự hóa lệnh ghi DataStore theo từng người chơi để RequestSavePlayer không bao giờ race với ProcessReceipt/CleanupPlayer
	if savingLocks[player] then
		pendingSaveFlags[player] = true
		if releaseLock == true then
			pendingReleaseFlags[player] = true
		end
		local waitUntil = os.clock() + (if releaseLock == true then 18.0 else 5.0)
		while savingLocks[player] and os.clock() < waitUntil do
			task.wait(0.05)
		end
		return lastSaveSuccess[player] == true
	end

	savingLocks[player] = true
	pendingSaveFlags[player] = nil
	pendingReleaseFlags[player] = nil
	lastSaveSuccess[player] = false
	activeSaves += 1

	local storeRef = store :: GlobalDataStore
	local key = "Engineer_" .. tostring(player.UserId)
	local finalOk = false

	repeat
		local shouldRelease = (releaseLock == true) or (pendingReleaseFlags[player] == true)
		pendingSaveFlags[player] = nil
		pendingReleaseFlags[player] = nil
		local curProf = profiles[player]
		if not curProf then
			break
		end

		local cleanSaved = sanitizeSavedBlueprintFromStore(curProf.SavedBlueprint)
		local cleanSlots = sanitizeBlueprintSlotsFromStore(curProf.BlueprintSlots, cleanSaved)
		local cleanOwned, cleanEquipped = sanitizeFlameSkinsFromStore(curProf.OwnedFlameSkins, curProf.EquippedFlameSkin)
		local cleanPaintOwned, cleanPaintEquipped = sanitizePaintThemesFromStore(curProf.OwnedPaintThemes, curProf.EquippedPaintTheme)
		local cleanCodes = sanitizeRedeemedCodesFromStore(curProf.RedeemedCodes)
		local cleanOnboarding = sanitizeOnboardingStepsFromStore(curProf.LoggedOnboardingSteps)
		local cleanClaimedAch = sanitizeClaimedAchievementsFromStore(curProf.ClaimedAchievements)
		local cleanDayKey, cleanQuestProg, cleanQuestClaimed = sanitizeDailyQuestStateFromStore(
			curProf.DailyQuestDayKey,
			curProf.DailyQuestProgress,
			curProf.DailyQuestClaimed
		)
		local cleanWeekKey, cleanWeekProg, cleanWeekClaimed = sanitizeWeeklyChallengeFromStore(
			curProf.WeeklyChallengeWeekKey,
			curProf.WeeklyChallengeProgress,
			curProf.WeeklyChallengeClaimed
		)
		curProf.SavedBlueprint = cleanSaved
		curProf.BlueprintSlots = cleanSlots
		curProf.OwnedFlameSkins = cleanOwned
		curProf.EquippedFlameSkin = cleanEquipped
		curProf.OwnedPaintThemes = cleanPaintOwned
		curProf.EquippedPaintTheme = cleanPaintEquipped
		curProf.RedeemedCodes = cleanCodes
		curProf.LoggedOnboardingSteps = cleanOnboarding
		curProf.ClaimedAchievements = cleanClaimedAch
		curProf.DailyQuestDayKey = cleanDayKey
		curProf.DailyQuestProgress = cleanQuestProg
		curProf.DailyQuestClaimed = cleanQuestClaimed
		curProf.WeeklyChallengeWeekKey = cleanWeekKey
		curProf.WeeklyChallengeProgress = cleanWeekProg
		curProf.WeeklyChallengeClaimed = cleanWeekClaimed

		local payload: { [string]: unknown } = {
			SchemaVersion = DATA_SCHEMA_VERSION,
			SessionLock = if shouldRelease then nil else { jobId = CURRENT_JOB_ID, lockedAt = os.time() },
			GoldBolts = curProf.GoldBolts,
			BestMeters = curProf.BestMeters,
			BestFinishTimeSec = curProf.BestFinishTimeSec,
			TotalLaunches = curProf.TotalLaunches,
			TotalRingsCollected = math.min(1000000, math.max(0, math.floor(curProf.TotalRingsCollected))),
			BestOverdriveMeters = math.min(1000, math.max(0, math.floor(curProf.BestOverdriveMeters))),
			TotalLikesReceived = math.min(1000000, math.max(0, math.floor(curProf.TotalLikesReceived))),
			HasIronFrame = curProf.HasIronFrame,
			HasInkUpgrade = curProf.HasInkUpgrade,
			HasTurboNitro = curProf.HasTurboNitro,
			HasExtraGarageSlot = curProf.HasExtraGarageSlot,
			HasTitaniumVIP = curProf.HasTitaniumVIP,
			HasDoubleBolts = curProf.HasDoubleBolts,
			HasMonsterWheels = curProf.HasMonsterWheels,
			SavedBlueprint = cleanSaved,
			BlueprintSlots = cleanSlots,
			OwnedFlameSkins = cleanOwned,
			EquippedFlameSkin = cleanEquipped,
			OwnedPaintThemes = cleanPaintOwned,
			EquippedPaintTheme = cleanPaintEquipped,
			RedeemedCodes = cleanCodes,
			LoggedOnboardingSteps = cleanOnboarding,
			ClaimedAchievements = cleanClaimedAch,
			DailyQuestDayKey = cleanDayKey,
			DailyQuestProgress = cleanQuestProg,
			DailyQuestClaimed = cleanQuestClaimed,
			WeeklyChallengeWeekKey = cleanWeekKey,
			WeeklyChallengeProgress = cleanWeekProg,
			WeeklyChallengeClaimed = cleanWeekClaimed,
			GraphicsQuality = math.clamp(math.floor(curProf.GraphicsQuality), 1, 3),
			LoginStreakCount = math.max(0, math.floor(curProf.LoginStreakCount)),
			LastLoginClaimDayKey = math.max(0, math.floor(curProf.LastLoginClaimDayKey)),
			ProcessedReceipts = table.clone(curProf.ProcessedReceipts),
		}

		finalOk = false
		local lockStolen = false
		for _ = 1, 3 do
			local ok = pcall(function()
				storeRef:UpdateAsync(key, function(oldRaw: unknown): unknown
					lockStolen = false
					local nowSec = os.time()
					local merged = table.clone(payload)
					if type(oldRaw) == "table" then
						local oldData = oldRaw :: { [string]: unknown }
						local oldLock = oldData.SessionLock
						if type(oldLock) == "table" then
							local lockTbl = oldLock :: { jobId: unknown, lockedAt: unknown }
							local lockJob = if type(lockTbl.jobId) == "string" then lockTbl.jobId else ""
							local lockedAt = if type(lockTbl.lockedAt) == "number" then lockTbl.lockedAt else 0
							if lockJob ~= "" and lockJob ~= CURRENT_JOB_ID and (nowSec - lockedAt) < SESSION_LOCK_TTL_SEC then
								lockStolen = true
								return nil
							end
						end

						merged.BestMeters = math.max(curProf.BestMeters, math.max(0, math.floor(tonumber(oldData.BestMeters) or 0)))
						merged.TotalLaunches = math.max(curProf.TotalLaunches, math.max(0, math.floor(tonumber(oldData.TotalLaunches) or 0)))
						merged.TotalRingsCollected = math.min(
							1000000,
							math.max(math.floor(curProf.TotalRingsCollected), math.max(0, math.floor(tonumber(oldData.TotalRingsCollected) or 0)))
						)
						merged.BestOverdriveMeters = math.min(
							1000,
							math.max(math.floor(curProf.BestOverdriveMeters), math.max(0, math.floor(tonumber(oldData.BestOverdriveMeters) or 0)))
						)
						merged.TotalLikesReceived = math.min(
							1000000,
							math.max(math.floor(curProf.TotalLikesReceived), math.max(0, math.floor(tonumber(oldData.TotalLikesReceived) or 0)))
						)
						local oldFinish = tonumber(oldData.BestFinishTimeSec)
						if oldFinish and oldFinish >= 5 and oldFinish <= 3600 then
							local roundedOld = math.floor(oldFinish * 100 + 0.5) / 100
							if curProf.BestFinishTimeSec <= 0 or roundedOld < curProf.BestFinishTimeSec then
								merged.BestFinishTimeSec = roundedOld
							end
						end

						merged.HasIronFrame = curProf.HasIronFrame or (oldData.HasIronFrame == true)
						merged.HasInkUpgrade = curProf.HasInkUpgrade or (oldData.HasInkUpgrade == true)
						merged.HasTurboNitro = curProf.HasTurboNitro or (oldData.HasTurboNitro == true)
						merged.HasExtraGarageSlot = curProf.HasExtraGarageSlot or (oldData.HasExtraGarageSlot == true)
						merged.HasTitaniumVIP = curProf.HasTitaniumVIP or (oldData.HasTitaniumVIP == true)
						merged.HasDoubleBolts = curProf.HasDoubleBolts or (oldData.HasDoubleBolts == true)
						merged.HasMonsterWheels = curProf.HasMonsterWheels or (oldData.HasMonsterWheels == true)

						local mergedFlames = table.clone(cleanOwned)
						if type(oldData.OwnedFlameSkins) == "table" then
							for k, v in pairs(oldData.OwnedFlameSkins :: { [unknown]: unknown }) do
								if type(k) == "string" and v == true and VALID_FLAME_SKINS[k] then
									mergedFlames[k] = true
								end
							end
						end
						merged.OwnedFlameSkins = mergedFlames

						local mergedPaints = table.clone(cleanPaintOwned)
						if type(oldData.OwnedPaintThemes) == "table" then
							for k, v in pairs(oldData.OwnedPaintThemes :: { [unknown]: unknown }) do
								if type(k) == "string" and v == true and VALID_PAINT_THEMES[k] then
									mergedPaints[k] = true
								end
							end
						end
						merged.OwnedPaintThemes = mergedPaints

						local mergedCodes = table.clone(cleanCodes)
						if type(oldData.RedeemedCodes) == "table" then
							for k, v in pairs(oldData.RedeemedCodes :: { [unknown]: unknown }) do
								if type(k) == "string" and #k > 0 and #k <= 32 and v == true then
									mergedCodes[string.upper(k)] = true
								end
							end
						end
						merged.RedeemedCodes = mergedCodes

						local mergedSteps = table.clone(cleanOnboarding)
						if type(oldData.LoggedOnboardingSteps) == "table" then
							for k, v in pairs(oldData.LoggedOnboardingSteps :: { [unknown]: unknown }) do
								if type(k) == "string" and #k > 0 and #k <= 48 and v == true then
									mergedSteps[k] = true
								end
							end
						end
						merged.LoggedOnboardingSteps = mergedSteps

						local mergedAchs = table.clone(cleanClaimedAch)
						if type(oldData.ClaimedAchievements) == "table" then
							for k, v in pairs(oldData.ClaimedAchievements :: { [unknown]: unknown }) do
								if type(k) == "string" and VALID_ACHIEVEMENTS[k] and v == true then
									mergedAchs[k] = true
								end
							end
						end
						merged.ClaimedAchievements = mergedAchs

						local removedSet = removedReceipts[player]
						if type(oldData.ProcessedReceipts) == "table" then
							local combined: { string } = {}
							local seen: { [string]: boolean } = {}
							for _, rId in ipairs(oldData.ProcessedReceipts :: { unknown }) do
								if type(rId) == "string" and not seen[rId] and not (removedSet and removedSet[rId]) then
									seen[rId] = true
									table.insert(combined, rId)
								end
							end
							for _, rId in ipairs(curProf.ProcessedReceipts) do
								if not seen[rId] and not (removedSet and removedSet[rId]) then
									seen[rId] = true
									table.insert(combined, rId)
								end
							end
							while #combined > MAX_SAVED_RECEIPTS do
								table.remove(combined, 1)
							end
							merged.ProcessedReceipts = combined
						end
					end
					merged.SchemaVersion = DATA_SCHEMA_VERSION
					merged.SessionLock = if shouldRelease then nil else { jobId = CURRENT_JOB_ID, lockedAt = nowSec }
					return merged
				end)
			end)
			if lockStolen then
				lockOwned[player] = false
				finalOk = false
				break
			end
			if ok then
				finalOk = true
				removedReceipts[player] = nil
				if shouldRelease then
					lockOwned[player] = false
					curProf.SessionLock = nil
				end
				lastFlushClock[player] = os.clock()
				break
			end
			task.wait(0.4)
		end
		lastSaveSuccess[player] = finalOk
		if shouldRelease or lockStolen then
			break
		end
	until not pendingSaveFlags[player] and not pendingReleaseFlags[player]

	activeSaves = math.max(0, activeSaves - 1)
	savingLocks[player] = nil
	pendingSaveFlags[player] = nil
	pendingReleaseFlags[player] = nil
	if closingPlayers[player] then
		profiles[player] = nil
		loadingPlayers[player] = nil
		lockOwned[player] = nil
		lastSaveSuccess[player] = nil
		closingPlayers[player] = nil
	end
	return finalOk
end

function DataManager.RequestSavePlayer(player: Player)
	if not profiles[player] then
		return
	end
	local now = os.clock()
	local last = lastFlushClock[player] or 0
	if (now - last) >= MIN_DATASTORE_FLUSH_INTERVAL then
		lastFlushClock[player] = now
		task.spawn(DataManager.SavePlayer, player, false)
		return
	end
	if pendingSaveScheduled[player] then
		return
	end
	pendingSaveScheduled[player] = true
	local waitSec = math.max(0.5, MIN_DATASTORE_FLUSH_INTERVAL - (now - last))
	task.delay(waitSec, function()
		pendingSaveScheduled[player] = nil
		if profiles[player] then
			lastFlushClock[player] = os.clock()
			DataManager.SavePlayer(player, false)
		end
	end)
end

function DataManager.GetProfile(player: Player): EngineerProfile?
	return profiles[player]
end

function DataManager.UpdateSavedBlueprint(player: Player, cleanCells: { { number } })
	local prof = profiles[player]
	if not prof then
		return
	end
	local sanitized = sanitizeSavedBlueprintFromStore(cleanCells)
	if #sanitized < 3 then
		return
	end
	prof.SavedBlueprint = sanitized
	if #prof.BlueprintSlots[1] < 3 then
		prof.BlueprintSlots[1] = sanitizeSavedBlueprintFromStore(sanitized)
	end
end

function DataManager.GetUnlockedSlotCount(player: Player): number
	local prof = profiles[player]
	if prof and (prof.HasExtraGarageSlot or prof.HasTitaniumVIP) then
		return BLUEPRINT_SLOT_COUNT
	end
	return BASE_BLUEPRINT_SLOT_COUNT
end

function DataManager.SaveBlueprintSlot(player: Player, slotIndex: number, rawCells: unknown): (boolean, { { number } }?)
	local prof = profiles[player]
	local maxUnlocked = DataManager.GetUnlockedSlotCount(player)
	if not prof or slotIndex < 1 or slotIndex > maxUnlocked or math.floor(slotIndex) ~= slotIndex then
		return false, nil
	end
	local sanitized = sanitizeSavedBlueprintFromStore(rawCells)
	if #sanitized < 3 then
		return false, nil
	end
	prof.BlueprintSlots[slotIndex] = sanitized
	prof.SavedBlueprint = sanitizeSavedBlueprintFromStore(sanitized)
	return true, sanitized
end

function DataManager.GetBlueprintSlotsCopy(player: Player): { [number]: { { number } } }
	local prof = profiles[player]
	if not prof then
		return createEmptyBlueprintSlots()
	end
	return sanitizeBlueprintSlotsFromStore(prof.BlueprintSlots, prof.SavedBlueprint)
end

function DataManager.GetMaxBlocksForPlayer(player: Player, baseQuota: number, upgQuota: number, vipQuota: number): number
	local prof = profiles[player]
	if not prof then
		return baseQuota
	end
	if prof.HasTitaniumVIP then
		return vipQuota
	elseif prof.HasInkUpgrade then
		return upgQuota
	end
	return baseQuota
end

function DataManager.GetMaterialTierForPlayer(player: Player): string
	local prof = profiles[player]
	if prof then
		if prof.HasTitaniumVIP then
			return "Titanium"
		elseif prof.HasIronFrame then
			return "Iron"
		end
	end
	return "Wood"
end

function DataManager.GetGraphicsQuality(player: Player): number
	local prof = profiles[player]
	if not prof then
		return 2
	end
	return math.clamp(math.floor(prof.GraphicsQuality), 1, 3)
end

function DataManager.SetGraphicsQuality(player: Player, quality: number): boolean
	local prof = profiles[player]
	if not prof or quality ~= quality or math.abs(quality) >= math.huge then
		return false
	end
	local clamped = math.clamp(math.floor(quality), 1, 3)
	if prof.GraphicsQuality == clamped then
		return false
	end
	prof.GraphicsQuality = clamped
	return true
end

function DataManager.SetFriendCount(player: Player, friendCount: number): boolean
	local clamped = math.max(0, math.floor(friendCount))
	local prev = friendCountCache[player] or 0
	if prev == clamped then
		return false
	end
	friendCountCache[player] = clamped
	return true
end

function DataManager.GetFriendCount(player: Player): number
	return friendCountCache[player] or 0
end

function DataManager.GetFriendBonusRatio(player: Player): number
	local count = friendCountCache[player] or 0
	if count <= 0 then
		return 0
	end
	return math.min(GameConfig.FRIEND_BONUS.MaxBonus, count * GameConfig.FRIEND_BONUS.BonusPerFriend)
end

function DataManager.AddBolts(player: Player, baseAmount: number, skipMultiplier: boolean?): number
	local prof = profiles[player]
	if not prof then
		return 0
	end
	local friendRatio = if skipMultiplier == true then 0 else DataManager.GetFriendBonusRatio(player)
	local granted = BoltsReceiptPolicy.computeGrant(baseAmount, prof.HasDoubleBolts, skipMultiplier == true, friendRatio)
	if granted <= 0 then
		return 0
	end
	prof.GoldBolts += granted
	refreshLeaderstats(player, prof)
	return granted
end

function DataManager.ReserveBolts(player: Player, amount: number)
	if amount <= 0 then
		return
	end
	reservedBolts[player] = (reservedBolts[player] or 0) + math.floor(amount)
	local prof = profiles[player]
	if prof then
		refreshLeaderstats(player, prof)
	end
end

function DataManager.ReleaseReservedBolts(player: Player, amount: number)
	if amount <= 0 then
		return
	end
	local nextVal = (reservedBolts[player] or 0) - math.floor(amount)
	if nextVal <= 0 then
		reservedBolts[player] = nil
	else
		reservedBolts[player] = nextVal
	end
	local prof = profiles[player]
	if prof then
		refreshLeaderstats(player, prof)
	end
end

function DataManager.GetAvailableBolts(player: Player): number
	local prof = profiles[player]
	if not prof then
		return 0
	end
	return BoltsReceiptPolicy.availableBolts(prof.GoldBolts, reservedBolts[player] or 0)
end

function DataManager.RevokeUnconfirmedBolts(player: Player, amount: number)
	local prof = profiles[player]
	if not prof or amount <= 0 then
		return
	end
	prof.GoldBolts = math.max(0, prof.GoldBolts - math.floor(amount))
	refreshLeaderstats(player, prof)
end

function DataManager.HasFlameSkin(player: Player, skinId: string): boolean
	local prof = profiles[player]
	if not prof or not VALID_FLAME_SKINS[skinId] then
		return false
	end
	return prof.OwnedFlameSkins[skinId] == true
end

function DataManager.UnlockAndEquipFlameSkin(player: Player, skinId: string): boolean
	local prof = profiles[player]
	if not prof or not VALID_FLAME_SKINS[skinId] then
		return false
	end
	prof.OwnedFlameSkins[skinId] = true
	prof.EquippedFlameSkin = skinId
	return true
end

function DataManager.EquipFlameSkin(player: Player, skinId: string): boolean
	local prof = profiles[player]
	if not prof or not VALID_FLAME_SKINS[skinId] or prof.OwnedFlameSkins[skinId] ~= true then
		return false
	end
	prof.EquippedFlameSkin = skinId
	return true
end

function DataManager.GetEquippedFlameSkin(player: Player): string
	local prof = profiles[player]
	if not prof or not VALID_FLAME_SKINS[prof.EquippedFlameSkin] then
		return "ClassicOrange"
	end
	return prof.EquippedFlameSkin
end

function DataManager.GetOwnedFlameSkinsCopy(player: Player): { [string]: boolean }
	local prof = profiles[player]
	local copy: { [string]: boolean } = { ClassicOrange = true }
	if prof then
		for k, v in pairs(prof.OwnedFlameSkins) do
			if v == true and VALID_FLAME_SKINS[k] then
				copy[k] = true
			end
		end
	end
	return copy
end

function DataManager.HasPaintTheme(player: Player, themeId: string): boolean
	local prof = profiles[player]
	if not prof or not VALID_PAINT_THEMES[themeId] then
		return false
	end
	return prof.OwnedPaintThemes[themeId] == true
end

function DataManager.UnlockAndEquipPaintTheme(player: Player, themeId: string): boolean
	local prof = profiles[player]
	if not prof or not VALID_PAINT_THEMES[themeId] then
		return false
	end
	prof.OwnedPaintThemes[themeId] = true
	prof.EquippedPaintTheme = themeId
	return true
end

function DataManager.EquipPaintTheme(player: Player, themeId: string): boolean
	local prof = profiles[player]
	if not prof or not VALID_PAINT_THEMES[themeId] or prof.OwnedPaintThemes[themeId] ~= true then
		return false
	end
	prof.EquippedPaintTheme = themeId
	return true
end

function DataManager.GetEquippedPaintTheme(player: Player): string
	local prof = profiles[player]
	if not prof or not VALID_PAINT_THEMES[prof.EquippedPaintTheme] then
		return "DefaultMaterial"
	end
	return prof.EquippedPaintTheme
end

function DataManager.GetOwnedPaintThemesCopy(player: Player): { [string]: boolean }
	local prof = profiles[player]
	local copy: { [string]: boolean } = { DefaultMaterial = true }
	if prof then
		for k, v in pairs(prof.OwnedPaintThemes) do
			if v == true and VALID_PAINT_THEMES[k] then
				copy[k] = true
			end
		end
	end
	return copy
end

function DataManager.HasRedeemedCode(player: Player, code: string): boolean
	local prof = profiles[player]
	if not prof then
		return false
	end
	return prof.RedeemedCodes[string.upper(code)] == true
end

function DataManager.MarkCodeRedeemed(player: Player, code: string): boolean
	local prof = profiles[player]
	if not prof then
		return false
	end
	local key = string.upper(code)
	if #key == 0 or #key > 32 or prof.RedeemedCodes[key] == true then
		return false
	end
	prof.RedeemedCodes[key] = true
	return true
end

function DataManager.HasLoggedOnboardingStep(player: Player, stepName: string): boolean
	local prof = profiles[player]
	if not prof then
		return false
	end
	return prof.LoggedOnboardingSteps[stepName] == true
end

function DataManager.MarkOnboardingStepLogged(player: Player, stepName: string)
	local prof = profiles[player]
	if not prof or #stepName == 0 or #stepName > 48 then
		return
	end
	prof.LoggedOnboardingSteps[stepName] = true
end

function DataManager.AdvanceDailyQuest(player: Player, questId: string, amount: number, target: number, isMaxMode: boolean?): boolean
	local prof = profiles[player]
	if not prof or not VALID_DAILY_QUESTS[questId] or amount ~= amount or amount <= 0 or amount >= math.huge then
		return false
	end
	ensureDailyQuestDayCurrent(prof)
	if prof.DailyQuestClaimed[questId] == true then
		return false
	end
	local prev = prof.DailyQuestProgress[questId] or 0
	local nextVal = if isMaxMode then math.max(prev, math.floor(amount)) else (prev + math.floor(amount))
	nextVal = math.min(10000, nextVal)
	prof.DailyQuestProgress[questId] = nextVal
	return (prev < target) and (nextVal >= target)
end

function DataManager.ClaimDailyQuest(player: Player, questId: string, target: number): boolean
	local prof = profiles[player]
	if not prof or not VALID_DAILY_QUESTS[questId] then
		return false
	end
	ensureDailyQuestDayCurrent(prof)
	if prof.DailyQuestClaimed[questId] == true then
		return false
	end
	local progress = prof.DailyQuestProgress[questId] or 0
	if progress < target then
		return false
	end
	prof.DailyQuestClaimed[questId] = true
	return true
end

function DataManager.GetDailyQuestSnapshot(player: Player): { DayKey: number, Progress: { [string]: number }, Claimed: { [string]: boolean } }
	local prof = profiles[player]
	if not prof then
		return { DayKey = getCurrentUtcDayKey(), Progress = {}, Claimed = {} }
	end
	ensureDailyQuestDayCurrent(prof)
	local progCopy: { [string]: number } = {}
	local claimCopy: { [string]: boolean } = {}
	for k, v in pairs(prof.DailyQuestProgress) do
		if VALID_DAILY_QUESTS[k] then
			progCopy[k] = v
		end
	end
	for k, v in pairs(prof.DailyQuestClaimed) do
		if VALID_DAILY_QUESTS[k] and v == true then
			claimCopy[k] = true
		end
	end
	return {
		DayKey = prof.DailyQuestDayKey,
		Progress = progCopy,
		Claimed = claimCopy,
	}
end

function DataManager.SpendBolts(player: Player, cost: number): boolean
	local prof = profiles[player]
	if not prof or cost ~= cost or cost <= 0 or cost >= math.huge or DataManager.GetAvailableBolts(player) < cost then
		return false
	end
	prof.GoldBolts -= cost
	refreshLeaderstats(player, prof)
	return true
end

function DataManager.RecordRunDistance(player: Player, meters: number, skipLaunchCount: boolean?): boolean
	local prof = profiles[player]
	if not prof or meters ~= meters or meters < 0 or meters >= math.huge then
		return false
	end
	if not skipLaunchCount then
		prof.TotalLaunches += 1
	end
	if meters > prof.BestMeters then
		prof.BestMeters = meters
		refreshLeaderstats(player, prof)
		DataManager.SubmitGlobalBestMeters(player, meters)
		return true
	end
	return false
end

function DataManager.RecordFinishTime(player: Player, elapsedSec: number): boolean
	local prof = profiles[player]
	if not prof or elapsedSec ~= elapsedSec or elapsedSec < 5 or elapsedSec > 3600 then
		return false
	end
	local rounded = math.floor(elapsedSec * 100 + 0.5) / 100
	if prof.BestFinishTimeSec <= 0 or rounded < prof.BestFinishTimeSec then
		prof.BestFinishTimeSec = rounded
		DataManager.SubmitGlobalSpeedrunTime(player, rounded)
		return true
	end
	return false
end

function DataManager.IncrementTotalRings(player: Player): number
	local prof = profiles[player]
	if not prof then
		return 0
	end
	prof.TotalRingsCollected = math.min(1000000, math.floor(prof.TotalRingsCollected) + 1)
	return prof.TotalRingsCollected
end

function DataManager.RecordOverdriveMeters(player: Player, meters: number): boolean
	local prof = profiles[player]
	if not prof or meters ~= meters or meters <= 0 or meters >= math.huge then
		return false
	end
	local floored = math.min(1000, math.floor(meters))
	if floored > prof.BestOverdriveMeters then
		prof.BestOverdriveMeters = floored
		return true
	end
	return false
end

function DataManager.AddLikeReceived(player: Player): number
	local prof = profiles[player]
	if not prof then
		return 0
	end
	prof.TotalLikesReceived = math.min(1000000, math.floor(prof.TotalLikesReceived) + 1)
	return prof.TotalLikesReceived
end

function DataManager.GetAchievementSnapshot(
	player: Player
): { Progress: { [string]: number }, Ready: { [string]: boolean }, Claimed: { [string]: boolean } }
	local prof = profiles[player]
	local progress: { [string]: number } = {}
	local ready: { [string]: boolean } = {}
	local claimed: { [string]: boolean } = {}
	if not prof then
		return { Progress = progress, Ready = ready, Claimed = claimed }
	end

	local filledSlots = 0
	for slotIdx = 1, BLUEPRINT_SLOT_COUNT do
		local slotCells = prof.BlueprintSlots[slotIdx]
		if type(slotCells) == "table" and #slotCells >= 3 then
			filledSlots += 1
		end
	end
	local ownedSkinsCount = 0
	for k, v in pairs(prof.OwnedFlameSkins) do
		if v == true and VALID_FLAME_SKINS[k] then
			ownedSkinsCount += 1
		end
	end
	ownedSkinsCount = math.max(1, ownedSkinsCount)

	progress.FirstFinish1000M = math.min(1000, math.floor(prof.BestMeters))
	ready.FirstFinish1000M = (prof.BestMeters >= 1000)

	local beat40 = (prof.BestFinishTimeSec > 0 and prof.BestFinishTimeSec <= 40)
	progress.SpeedrunUnder40s = if beat40 then 1 else 0
	ready.SpeedrunUnder40s = beat40

	progress.RingCollector10 = math.min(10, math.floor(prof.TotalRingsCollected))
	ready.RingCollector10 = (prof.TotalRingsCollected >= 10)

	progress.VeteranLauncher15 = math.min(15, math.floor(prof.TotalLaunches))
	ready.VeteranLauncher15 = (prof.TotalLaunches >= 15)

	progress.FullGarage3Slots = math.min(3, filledSlots)
	ready.FullGarage3Slots = (filledSlots >= 3)

	progress.FlameCollector2 = math.min(2, ownedSkinsCount)
	ready.FlameCollector2 = (ownedSkinsCount >= 2)

	progress.OverdriveSurvivor = math.min(500, math.floor(prof.BestOverdriveMeters))
	ready.OverdriveSurvivor = (prof.BestOverdriveMeters >= 500)

	progress.PopularBuilder = math.min(3, math.floor(prof.TotalLikesReceived))
	ready.PopularBuilder = (prof.TotalLikesReceived >= 3)

	for achId in pairs(VALID_ACHIEVEMENTS) do
		if prof.ClaimedAchievements[achId] == true then
			claimed[achId] = true
		end
	end
	return { Progress = progress, Ready = ready, Claimed = claimed }
end

function DataManager.ClaimAchievement(player: Player, achId: string): boolean
	local prof = profiles[player]
	if not prof or not VALID_ACHIEVEMENTS[achId] then
		return false
	end
	if prof.ClaimedAchievements[achId] == true then
		return false
	end
	local snap = DataManager.GetAchievementSnapshot(player)
	if snap.Ready[achId] ~= true then
		return false
	end
	prof.ClaimedAchievements[achId] = true
	return true
end

function DataManager.AdvanceWeeklyChallenge(player: Player, value: number, target: number): boolean
	local prof = profiles[player]
	if not prof or value ~= value or value <= 0 or value >= math.huge then
		return false
	end
	ensureWeeklyChallengeCurrent(prof)
	if prof.WeeklyChallengeClaimed then
		return false
	end
	local prev = prof.WeeklyChallengeProgress
	local nextVal = math.min(10000, math.max(prev, math.floor(value)))
	prof.WeeklyChallengeProgress = nextVal
	return (prev < target) and (nextVal >= target)
end

function DataManager.ClaimWeeklyChallenge(player: Player, target: number): boolean
	local prof = profiles[player]
	if not prof then
		return false
	end
	ensureWeeklyChallengeCurrent(prof)
	if prof.WeeklyChallengeClaimed or prof.WeeklyChallengeProgress < target then
		return false
	end
	prof.WeeklyChallengeClaimed = true
	return true
end

function DataManager.GetWeeklyChallengeSnapshot(player: Player): { WeekKey: number, Progress: number, Claimed: boolean }
	local prof = profiles[player]
	if not prof then
		return { WeekKey = getCurrentUtcWeekKey(), Progress = 0, Claimed = false }
	end
	ensureWeeklyChallengeCurrent(prof)
	return {
		WeekKey = prof.WeeklyChallengeWeekKey,
		Progress = prof.WeeklyChallengeProgress,
		Claimed = prof.WeeklyChallengeClaimed,
	}
end

function DataManager.GetLoginStreakSnapshot(
	player: Player,
	rewardsTable: { number }
): { CurrentStreak: number, NextRewardDay: number, CanClaimToday: boolean, NextRewardBolts: number }
	local prof = profiles[player]
	local rewardCount = math.max(1, #rewardsTable)
	local today = getCurrentUtcDayKey()
	if not prof then
		return {
			CurrentStreak = 0,
			NextRewardDay = 1,
			CanClaimToday = false,
			NextRewardBolts = rewardsTable[1] or 35,
		}
	end
	local streak = math.max(0, math.floor(prof.LoginStreakCount))
	local lastDay = math.floor(prof.LastLoginClaimDayKey)
	if lastDay == today then
		local tomorrowDay = (streak % rewardCount) + 1
		return {
			CurrentStreak = streak,
			NextRewardDay = tomorrowDay,
			CanClaimToday = false,
			NextRewardBolts = rewardsTable[tomorrowDay] or rewardsTable[1] or 35,
		}
	end
	local nextDay = if lastDay == (today - 1) then ((streak % rewardCount) + 1) else 1
	local displayStreak = if lastDay == (today - 1) then streak else 0
	return {
		CurrentStreak = displayStreak,
		NextRewardDay = nextDay,
		CanClaimToday = true,
		NextRewardBolts = rewardsTable[nextDay] or rewardsTable[1] or 35,
	}
end

function DataManager.ClaimLoginStreak(player: Player, rewardsTable: { number }): (boolean, number, number, number)
	local prof = profiles[player]
	if not prof or #rewardsTable == 0 then
		return false, 0, 0, 1
	end
	local today = getCurrentUtcDayKey()
	local lastDay = math.floor(prof.LastLoginClaimDayKey)
	if lastDay == today then
		return false, 0, prof.LoginStreakCount, 1
	end
	local newStreak = if lastDay == (today - 1) then (math.floor(prof.LoginStreakCount) + 1) else 1
	local rewardDay = ((newStreak - 1) % #rewardsTable) + 1
	local rewardBolts = rewardsTable[rewardDay] or rewardsTable[1] or 35
	prof.LoginStreakCount = newStreak
	prof.LastLoginClaimDayKey = today
	return true, rewardBolts, newStreak, rewardDay
end

function DataManager.SubmitGlobalBestMeters(player: Player, meters: number, forceImmediate: boolean?)
	local gStore = globalBestStore
	if not gStore or not DataManager.IsReady(player) or meters ~= meters or meters < 10 or meters >= math.huge then
		return
	end
	local floored = math.floor(meters)
	local prevVal = lastGlobalSubmittedMeters[player] or 0
	if floored <= prevVal then
		return
	end
	local now = os.clock()
	local lastClock = lastGlobalSubmitClock[player] or 0
	if not forceImmediate and (now - lastClock) < MIN_GLOBAL_SUBMIT_INTERVAL then
		if not pendingGlobalSubmit[player] then
			pendingGlobalSubmit[player] = true
			local waitSec = math.max(0.5, MIN_GLOBAL_SUBMIT_INTERVAL - (now - lastClock) + 0.15)
			task.delay(waitSec, function()
				pendingGlobalSubmit[player] = nil
				local latestProf = profiles[player]
				if latestProf and latestProf.BestMeters >= 10 then
					DataManager.SubmitGlobalBestMeters(player, latestProf.BestMeters, false)
				end
			end)
		end
		return
	end
	lastGlobalSubmitClock[player] = now
	lastGlobalSubmittedMeters[player] = floored
	local key = tostring(player.UserId)
	task.spawn(function()
		local ok = pcall(function()
			gStore:UpdateAsync(key, function(oldVal: number?): (number, { number }?, {}?)
				local prevNum = if type(oldVal) == "number" then oldVal else 0
				return math.max(prevNum, floored), nil, nil
			end)
		end)
		if not ok and lastGlobalSubmittedMeters[player] == floored then
			lastGlobalSubmittedMeters[player] = prevVal
		end
	end)
end

-- Lưu thời gian Speedrun 1,000M dưới dạng centi-giây (số nguyên dương 500..360000) để OrderedDataStore xếp hạng chính xác!
function DataManager.SubmitGlobalSpeedrunTime(player: Player, elapsedSec: number, forceImmediate: boolean?)
	local sStore = globalSpeedrunStore
	if not sStore or not DataManager.IsReady(player) or elapsedSec ~= elapsedSec or elapsedSec < 5 or elapsedSec > 3600 then
		return
	end
	local centi = math.clamp(math.floor(elapsedSec * 100 + 0.5), 500, 360000)
	local prevBestCenti = lastGlobalSpeedrunCenti[player]
	if prevBestCenti and centi >= prevBestCenti then
		return
	end
	local now = os.clock()
	local lastClock = lastGlobalSpeedrunClock[player] or 0
	if not forceImmediate and (now - lastClock) < MIN_GLOBAL_SUBMIT_INTERVAL then
		if not pendingGlobalSpeedrun[player] then
			pendingGlobalSpeedrun[player] = true
			local waitSec = math.max(0.5, MIN_GLOBAL_SUBMIT_INTERVAL - (now - lastClock) + 0.15)
			task.delay(waitSec, function()
				pendingGlobalSpeedrun[player] = nil
				local latestProf = profiles[player]
				if latestProf and latestProf.BestFinishTimeSec >= 5 then
					DataManager.SubmitGlobalSpeedrunTime(player, latestProf.BestFinishTimeSec, false)
				end
			end)
		end
		return
	end
	lastGlobalSpeedrunClock[player] = now
	lastGlobalSpeedrunCenti[player] = centi
	local key = tostring(player.UserId)
	task.spawn(function()
		local ok = pcall(function()
			sStore:UpdateAsync(key, function(oldVal: number?): (number, { number }?, {}?)
				if type(oldVal) == "number" and oldVal >= 500 and oldVal < centi then
					return oldVal, nil, nil
				end
				return centi, nil, nil
			end)
		end)
		if not ok and lastGlobalSpeedrunCenti[player] == centi then
			lastGlobalSpeedrunCenti[player] = prevBestCenti
		end
	end)
end

local function resolveUserNameCached(userId: number): string
	local online = Players:GetPlayerByUserId(userId)
	if online then
		if userNameCache[userId] ~= nil then
			userNameCache[userId] = online.DisplayName
		elseif userNameCacheCount < MAX_USERNAME_CACHE_SIZE then
			userNameCache[userId] = online.DisplayName
			userNameCacheCount += 1
		end
		return online.DisplayName
	end
	local cached = userNameCache[userId]
	if cached then
		return cached
	end
	local ok, fetched = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	local finalName = if ok and type(fetched) == "string" and #fetched > 0 then fetched else ("Kỹ Sư #" .. tostring(userId))
	if userNameCacheCount < MAX_USERNAME_CACHE_SIZE then
		userNameCache[userId] = finalName
		userNameCacheCount += 1
	end
	return finalName
end

function DataManager.FetchGlobalTopEntries(limit: number): { GlobalLeaderboardEntry }
	local out: { GlobalLeaderboardEntry } = {}
	local gStore = globalBestStore
	if not gStore then
		return out
	end
	local cap = math.clamp(math.floor(limit), 1, 10)
	local ok, pages = pcall(function()
		return gStore:GetSortedAsync(false, cap)
	end)
	if not ok or not pages then
		return out
	end
	local okPage, items = pcall(function()
		return pages:GetCurrentPage()
	end)
	if not okPage or type(items) ~= "table" then
		return out
	end
	for _, entry in ipairs(items) do
		local uid = tonumber(entry.key)
		local bestM = tonumber(entry.value)
		if uid and bestM and bestM == bestM and bestM > 0 then
			table.insert(out, {
				UserId = math.floor(uid),
				DisplayName = resolveUserNameCached(math.floor(uid)),
				BestMeters = math.floor(bestM),
			})
		end
	end
	return out
end

function DataManager.FetchGlobalSpeedrunEntries(limit: number): { GlobalSpeedrunEntry }
	local out: { GlobalSpeedrunEntry } = {}
	local sStore = globalSpeedrunStore
	if not sStore then
		return out
	end
	local cap = math.clamp(math.floor(limit), 1, 10)
	local ok, pages = pcall(function()
		return sStore:GetSortedAsync(true, cap, 500, 360000)
	end)
	if not ok or not pages then
		return out
	end
	local okPage, items = pcall(function()
		return pages:GetCurrentPage()
	end)
	if not okPage or type(items) ~= "table" then
		return out
	end
	for _, entry in ipairs(items) do
		local uid = tonumber(entry.key)
		local centi = tonumber(entry.value)
		if uid and centi and centi == centi and centi >= 500 and centi <= 360000 then
			table.insert(out, {
				UserId = math.floor(uid),
				DisplayName = resolveUserNameCached(math.floor(uid)),
				BestFinishTimeSec = centi / 100,
			})
		end
	end
	return out
end

function DataManager.HasProcessedReceipt(player: Player, purchaseId: string): boolean
	local prof = profiles[player]
	if not prof then
		return false
	end
	return table.find(prof.ProcessedReceipts, purchaseId) ~= nil
end

function DataManager.MarkReceiptProcessed(player: Player, purchaseId: string)
	local prof = profiles[player]
	if not prof then
		return
	end
	if removedReceipts[player] then
		removedReceipts[player][purchaseId] = nil
	end
	if not table.find(prof.ProcessedReceipts, purchaseId) then
		table.insert(prof.ProcessedReceipts, purchaseId)
		while #prof.ProcessedReceipts > MAX_SAVED_RECEIPTS do
			table.remove(prof.ProcessedReceipts, 1)
		end
	end
end

function DataManager.UnmarkReceiptProcessed(player: Player, purchaseId: string)
	local prof = profiles[player]
	if not prof then
		return
	end
	local idx = table.find(prof.ProcessedReceipts, purchaseId)
	if idx then
		table.remove(prof.ProcessedReceipts, idx)
	end
	local rMap = removedReceipts[player]
	if not rMap then
		rMap = {}
		removedReceipts[player] = rMap
	end
	rMap[purchaseId] = true
end

function DataManager.CleanupPlayer(player: Player)
	closingPlayers[player] = true
	reservedBolts[player] = nil
	removedReceipts[player] = nil
	friendCountCache[player] = nil
	local prof = profiles[player]
	if prof and prof.BestMeters >= 10 then
		DataManager.SubmitGlobalBestMeters(player, prof.BestMeters, true)
	end
	if prof and prof.BestFinishTimeSec >= 5 then
		DataManager.SubmitGlobalSpeedrunTime(player, prof.BestFinishTimeSec, true)
	end
	DataManager.SavePlayer(player, true)
	if not savingLocks[player] then
		profiles[player] = nil
		loadingPlayers[player] = nil
		lockOwned[player] = nil
		savingLocks[player] = nil
		pendingSaveFlags[player] = nil
		pendingReleaseFlags[player] = nil
		lastSaveSuccess[player] = nil
		closingPlayers[player] = nil
	end
	lastFlushClock[player] = nil
	pendingSaveScheduled[player] = nil
	lastGlobalSubmitClock[player] = nil
	lastGlobalSubmittedMeters[player] = nil
	pendingGlobalSubmit[player] = nil
	lastGlobalSpeedrunClock[player] = nil
	lastGlobalSpeedrunCenti[player] = nil
	pendingGlobalSpeedrun[player] = nil
end

function DataManager.Init()
	task.spawn(function()
		while true do
			task.wait(120)
			for _, plr in ipairs(Players:GetPlayers()) do
				task.spawn(DataManager.SavePlayer, plr, false)
			end
		end
	end)

	game:BindToClose(function()
		local targets: { Player } = {}
		local seenIds: { [number]: boolean } = {}
		for _, plr in ipairs(Players:GetPlayers()) do
			seenIds[plr.UserId] = true
			table.insert(targets, plr)
		end
		for plr in pairs(profiles) do
			if not seenIds[plr.UserId] then
				seenIds[plr.UserId] = true
				table.insert(targets, plr)
			end
		end
		local remaining = #targets
		for _, plr in ipairs(targets) do
			task.spawn(function()
				local prof = profiles[plr]
				if prof then
					if prof.BestMeters >= 10 then
						DataManager.SubmitGlobalBestMeters(plr, prof.BestMeters, true)
					end
					if prof.BestFinishTimeSec >= 5 then
						DataManager.SubmitGlobalSpeedrunTime(plr, prof.BestFinishTimeSec, true)
					end
				end
				DataManager.SavePlayer(plr, true)
				remaining -= 1
			end)
		end
		local deadline = os.clock() + (if RunService:IsStudio() then 1.5 else 10.0)
		while (remaining > 0 or activeSaves > 0) and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return DataManager
