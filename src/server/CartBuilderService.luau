--!strict
-- Trái tim chế tạo 2D -> 3D của Draw & Weld Cart Survival (Hardened):
-- 1. Lọc chống DoS & NaN trên mảng bản vẽ (tối đa 96 phần tử thô), lưu tự động bản vẽ tự chế của người chơi vào DataManager.
-- 2. Thanh xương sống StructuralSpine tính động theo khung vẽ thật (CanCollide=false, Massless=true) để bánh xe vẽ ở mọi hàng đều chạm đất 100%!
-- 3. Cân bằng chống lật ngửa 3 trục (AlignType.AllAxes) mềm mại, gán NetworkOwner theo sự kiện Occupant (0ms độ trễ lái) kèm kiểm tra chống hack tốc độ trên Server!
-- 4. Hồi chiêu va chạm 0.45s cho từng khối xe và tắt va chạm mảnh vỡ rời để mảnh vỡ không bao giờ kẹt dưới bánh xe mình!

local Debris = game:GetService("Debris")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local PLAYER_CART_COLLISION_GROUP = "PlayerCarts"
pcall(function()
	if not PhysicsService:IsCollisionGroupRegistered(PLAYER_CART_COLLISION_GROUP) then
		PhysicsService:RegisterCollisionGroup(PLAYER_CART_COLLISION_GROUP)
	end
	PhysicsService:CollisionGroupSetCollidable(PLAYER_CART_COLLISION_GROUP, PLAYER_CART_COLLISION_GROUP, false)
	PhysicsService:CollisionGroupSetCollidable(PLAYER_CART_COLLISION_GROUP, "Default", true)
end)

local function applyCollisionGroupToModel(model: Model?, groupName: string)
	if not model or not model.Parent then
		return
	end
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			pcall(function()
				desc.CollisionGroup = groupName
			end)
		end
	end
end

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Localization = require(Shared:WaitForChild("Localization"))
local RemotesInit = require(Shared:WaitForChild("RemotesInit"))

local DataManager = require(script.Parent:WaitForChild("DataManager"))
local AnalyticsTracker = require(script.Parent:WaitForChild("AnalyticsTracker"))
local BadgeManager = require(script.Parent:WaitForChild("BadgeManager"))

local CartBuilderService = {}

local function hasAnyCartUpgrade(prof: DataManager.EngineerProfile?): boolean
	if not prof then
		return false
	end
	return prof.HasIronFrame
		or prof.HasInkUpgrade
		or prof.HasTurboNitro
		or prof.HasExtraGarageSlot
		or prof.HasTitaniumVIP
		or prof.HasMonsterWheels
end

export type ActiveCartState = {
	Owner: Player,
	Model: Model,
	Seat: VehicleSeat,
	WheelHinges: { HingeConstraint },
	ThrusterParts: { Part },
	GliderWingParts: { Part },
	MagnetParts: { Part },
	SpringParts: { Part },
	NitroForce: VectorForce,
	SteerForce: VectorForce,
	LiftForce: VectorForce,
	SlipstreamForce: VectorForce,
	IceSkidEmitter: ParticleEmitter?,
	WheelDustEmitter: ParticleEmitter?,
	LastDustBiomeIdx: number,
	SlipstreamEmitter: ParticleEmitter?,
	IsDrafting: boolean,
	NitroFuel: number,
	NitroActive: boolean,
	StartZ: number,
	LastValidatedPos: Vector3,
	WarpGraceUntil: number,
	LastFlipClock: number,
	LastSpringJumpClock: number,
	MaxMetersThisRun: number,
	PersonalBestAtLaunch: number,
	PassedPersonalBest: boolean,
	LaunchClock: number,
	FinishElapsedSec: number?,
	RingsCollectedCount: number,
	AirComboCount: number,
	IsOverdrive: boolean,
	ReportedOverdrive500: boolean,
	BoltsEarnedThisRun: number,
	UsedRocketWarp: boolean,
	IsNewDistanceRecord: boolean,
	IsNewSpeedrunRecord: boolean,
	TotalBlueprintCells: number,
	ReportedWeeklyVal: number,
	SeatHeightOffset: number,
	LastBoostFxClock: number,
	InitialBlocks: number,
	Finished1000M: boolean,
	Reported400MQuest: boolean,
	Reported500MBadge: boolean,
	BlockHazardHitClocks: { [string]: number },
	CollectedSkyRings: { [string]: boolean },
	TriggeredAirGates: { [string]: boolean },
	SeatedCharacter: Model?,
	OccupantConn: RBXScriptConnection?,
}

local activeCarts: { [Player]: ActiveCartState } = {}
local assignedBayIndex: { [Player]: number } = {}
local lastSpawnClock: { [Player]: number } = {}
local lastRecallClock: { [Player]: number } = {}
local lastNitroReqClock: { [Player]: number } = {}
local lastNitroAlertClock: { [Player]: number } = {}
local activeTrackEventId: string? = nil
local activeTrackEventEndsAt = 0

local BIOME_WHEEL_DUST_STYLES = {
	{ C1 = Color3.fromRGB(185, 178, 165), C2 = Color3.fromRGB(115, 112, 108), Glow = 0.0 },
	{ C1 = Color3.fromRGB(220, 175, 115), C2 = Color3.fromRGB(155, 115, 72), Glow = 0.0 },
	{ C1 = Color3.fromRGB(155, 160, 170), C2 = Color3.fromRGB(95, 98, 108), Glow = 0.0 },
	{ C1 = Color3.fromRGB(255, 155, 55), C2 = Color3.fromRGB(225, 65, 25), Glow = 0.8 },
	{ C1 = Color3.fromRGB(120, 255, 175), C2 = Color3.fromRGB(255, 225, 85), Glow = 0.6 },
}

local function getOrAssignBayPos(player: Player): Vector3
	local idx = assignedBayIndex[player]
	if not idx then
		local used: { [number]: boolean } = {}
		for _, b in pairs(assignedBayIndex) do
			used[b] = true
		end
		idx = 1
		for candidate = 1, 8 do
			if not used[candidate] then
				idx = candidate
				break
			end
		end
		assignedBayIndex[player] = idx
	end
	local slot = ((idx - 1) % 8) + 1
	local colIdx = ((slot - 1) % 4) + 1
	local rowIdx = math.floor((slot - 1) / 4)
	local bx = -18.0 + (colIdx - 1) * 12.0
	local bz = 18.0 + rowIdx * 24.0
	return Vector3.new(bx, 21.5, bz)
end

function CartBuilderService.RefreshEngineerBadge(player: Player)
	local prof = DataManager.GetProfile(player)
	local char = player.Character
	local head = if char then char:FindFirstChild("Head") else nil
	if not prof or not head or not head:IsA("BasePart") then
		return
	end

	local rankTitle = Localization.GetRankTitle(prof.BestMeters, Localization.GetPlayerLang(player))

	local gui = head:FindFirstChild("EngineerBadgeGui") :: BillboardGui?
	if not gui then
		local created = Instance.new("BillboardGui")
		created.Name = "EngineerBadgeGui"
		created.Size = UDim2.fromOffset(216, 40)
		created.StudsOffset = Vector3.new(0, 2.35, 0)
		created.MaxDistance = 65
		created.Parent = head
		gui = created
	else
		gui.Size = UDim2.fromOffset(216, 40)
	end
	if gui then
		local lbl = gui:FindFirstChild("BadgeLbl") :: TextLabel?
		if not lbl then
			local createdLbl = Instance.new("TextLabel")
			createdLbl.Name = "BadgeLbl"
			createdLbl.Size = UDim2.fromScale(1, 1)
			createdLbl.BackgroundColor3 = Color3.fromRGB(18, 22, 30)
			createdLbl.BackgroundTransparency = 0.25
			createdLbl.Font = Enum.Font.GothamBold
			createdLbl.TextScaled = true
			createdLbl.Parent = gui
			lbl = createdLbl
		end
		if lbl then
			local prefix = if prof.HasTitaniumVIP then "[VIP] " else ""
			local speedBadge = if prof.BestFinishTimeSec > 0
				then string.format(" [⚡%.1fs]", prof.BestFinishTimeSec)
				else ""
			lbl.Text = string.format("%s%s%s\n<%s>", prefix, player.DisplayName, speedBadge, rankTitle)
			if prof.HasTitaniumVIP then
				lbl.TextColor3 = Color3.fromRGB(255, 215, 65)
			elseif prof.BestFinishTimeSec > 0 and prof.BestFinishTimeSec <= 40 then
				lbl.TextColor3 = Color3.fromRGB(115, 255, 195)
			else
				lbl.TextColor3 = Color3.fromRGB(175, 230, 255)
			end
		end
	end
end

local function resolveFrameBaseColor(player: Player, matSpec: GameConfig.MaterialTierSpec): Color3
	local themeId = DataManager.GetEquippedPaintTheme(player)
	local themeSpec = GameConfig.PAINT_THEMES[themeId]
	if themeSpec and not themeSpec.UseMaterialColor then
		return themeSpec.Color
	end
	return matSpec.Color
end

local function computeWeeklyChallengeValue(
	weekId: string,
	meters: number,
	ringsCount: number,
	totalBlueprintCells: number,
	usedWarp: boolean
): number
	if weekId == "RingHunter3InOneRun" then
		return ringsCount
	end
	local validDistRun = (not usedWarp) and ((weekId == "CompactBuilder600M" and totalBlueprintCells <= 14) or (weekId == "NoWarpIronRun800M"))
	return if validDistRun then math.floor(meters) else 0
end

function CartBuilderService.DestroyCartOnly(player: Player)
	local st = activeCarts[player]
	if st then
		if st.OccupantConn then
			st.OccupantConn:Disconnect()
			st.OccupantConn = nil
		end
		if st.SeatedCharacter then
			applyCollisionGroupToModel(st.SeatedCharacter, "Default")
			st.SeatedCharacter = nil
		end
		if st.Model.Parent then
			st.Model:Destroy()
		end
		activeCarts[player] = nil
	end
end

function CartBuilderService.RecallAndRewardPlayer(player: Player, reasonPrefix: string?): boolean
	local now = os.clock()
	if reasonPrefix == "Thu hồi về Xưởng:" then
		if lastRecallClock[player] and (now - lastRecallClock[player]) < 0.8 then
			return false
		end
		lastRecallClock[player] = now
	end

	local st = activeCarts[player]
	local bayPos = getOrAssignBayPos(player)

	if st then
		local alreadyFinished1000M = st.Finished1000M
		local meters = if alreadyFinished1000M then GameConfig.TARGET_DISTANCE_M else math.floor(st.MaxMetersThisRun)
		local elapsedSec = st.FinishElapsedSec or math.max(0.1, os.clock() - st.LaunchClock)
		local ringsCount = st.RingsCollectedCount
		local maxAirCombo = st.AirComboCount
		local wasOverdrive = st.IsOverdrive
		local initialBlocks = st.InitialBlocks
		local totalBlueprintCells = st.TotalBlueprintCells
		local totalBoltsThisRun = st.BoltsEarnedThisRun
		local usedWarp = st.UsedRocketWarp
		local wasNewDistAtFinish = st.IsNewDistanceRecord
		local wasNewSpeedrun = st.IsNewSpeedrunRecord

		local blocksIntact = 0
		if st.Model.Parent then
			for _, child in ipairs(st.Model:GetChildren()) do
				if child:IsA("BasePart") and child:GetAttribute("IsBreakableBlock") == true then
					blocksIntact += 1
				end
			end
		end

		CartBuilderService.DestroyCartOnly(player)

		local isNewRecord = wasNewDistAtFinish
		if meters >= 8 then
			local baseBolts = math.max(3, math.floor(meters / 6)) + math.floor(meters / 200) * 20
			if wasOverdrive then
				baseBolts = math.floor(baseBolts * GameConfig.OVERDRIVE.RewardMultiplier + 0.5)
			end
			local granted = DataManager.AddBolts(player, baseBolts)
			totalBoltsThisRun += granted
			local profAfter = DataManager.GetProfile(player)
			if granted > 0 and profAfter then
				AnalyticsTracker.LogBoltsSource(player, granted, profAfter.GoldBolts, "Gameplay", if wasOverdrive then "OverdriveHarvest" else "RunHarvest")
			end
			if DataManager.RecordRunDistance(player, meters, alreadyFinished1000M) then
				isNewRecord = true
			end
			if wasOverdrive then
				DataManager.RecordOverdriveMeters(player, meters)
			end
			if meters >= 500 then
				BadgeManager.AwardBadge(player, "Reach500M")
			end
			-- Ghi nhận tiến độ Thử Thách Tuần UTC cuối lượt chạy
			local weekSpec = GameConfig.GetActiveWeeklyChallenge(math.floor(os.time() / (7 * 86400)))
			local weekVal = computeWeeklyChallengeValue(weekSpec.Id, meters, ringsCount, totalBlueprintCells, usedWarp)
			if weekVal > 0 then
				DataManager.AdvanceWeeklyChallenge(player, weekVal, weekSpec.Target)
			end
			CartBuilderService.RefreshEngineerBadge(player)
			DataManager.RequestSavePlayer(player)

			local recTagVi = if isNewRecord then " [KỶ LỤC MỚI!]" else ""
			local recTagEn = if isNewRecord then " [NEW RECORD!]" else ""
			local odTag = if wasOverdrive then " [OVERDRIVE x1.6]" else ""
			local prefixVi = if reasonPrefix then (reasonPrefix .. " ") else ""
			local prefixEn = if reasonPrefix == "Thu hồi về Xưởng:" then "Recalled to Workshop: "
				elseif reasonPrefix == "Hồi sinh tại Xưởng:" then "Respawned at Workshop: "
				elseif reasonPrefix == "Chinh phục 1000M:" then "Conquered 1,000M: "
				elseif reasonPrefix == "Thu hồi xe cũ:" then "Recalled previous cart: "
				elseif reasonPrefix == "Rơi xuống vực cầu gãy!" then "Fell into the abyss! "
				elseif reasonPrefix then "Run ended: "
				else ""
			Localization.SendBanner(
				RemotesInit.GetEvent("GameBannerAlert"),
				player,
				string.format("%sĐạt %dM%s%s! Thu hoạch +%d Ốc Vít Vàng! Vẽ cải tiến xe và phóng tiếp nào!", prefixVi, meters, odTag, recTagVi, granted),
				string.format("%sReached %dM%s%s! Earned +%d Gold Bolts! Upgrade your cart & launch again!", prefixEn, meters, odTag, recTagEn, granted),
				if wasOverdrive then Color3.fromRGB(255, 130, 85) else Color3.fromRGB(255, 220, 85)
			)
		end

		if meters >= 5 then
			local latestProf = DataManager.GetProfile(player)
			RemotesInit.GetEvent("RunSummaryEvent"):FireClient(player, {
				Meters = meters,
				BestMeters = if latestProf then math.floor(latestProf.BestMeters) else meters,
				IsNewRecord = isNewRecord,
				BoltsEarned = totalBoltsThisRun,
				RingsCollected = ringsCount,
				MaxAirCombo = maxAirCombo,
				IsOverdrive = wasOverdrive,
				BlocksIntact = blocksIntact,
				InitialBlocks = initialBlocks,
				ElapsedSec = math.floor(elapsedSec * 100 + 0.5) / 100,
				Finished1000M = alreadyFinished1000M,
				BestFinishTimeSec = if latestProf then latestProf.BestFinishTimeSec else 0,
				IsNewSpeedrunRecord = wasNewSpeedrun,
				UsedRocketWarp = usedWarp,
				Reason = if reasonPrefix then reasonPrefix else "Kết thúc lượt chạy",
			})
		end
	end

	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if hum then
		hum.Sit = false
	end
	if root then
		root.AssemblyLinearVelocity = Vector3.zero
		root.CFrame = CFrame.new(bayPos + Vector3.new(0, 1.5, 10))
	end
	return true
end

local function emitFractureSparks(worldPos: Vector3, sparkCount: number?)
	local sparkAnchor = Instance.new("Part")
	sparkAnchor.Name = "FractureSparkFX"
	sparkAnchor.Size = Vector3.new(0.25, 0.25, 0.25)
	sparkAnchor.CFrame = CFrame.new(worldPos)
	sparkAnchor.Transparency = 1
	sparkAnchor.Anchored = true
	sparkAnchor.CanCollide = false
	sparkAnchor.CanQuery = false
	sparkAnchor.CanTouch = false
	sparkAnchor.Parent = Workspace

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "FractureSparks"
	emitter.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 120)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 165, 35)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 75, 20)),
	})
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(1, 0.05),
	})
	emitter.Lifetime = NumberRange.new(0.22, 0.48)
	emitter.Speed = NumberRange.new(14, 30)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Drag = 3.5
	emitter.LightEmission = 0.85
	emitter.Acceleration = Vector3.new(0, -38, 0)
	emitter.Enabled = false
	emitter.Parent = sparkAnchor

	emitter:Emit(sparkCount or 16)
	Debris:AddItem(sparkAnchor, 0.7)
end

-- Hiệu ứng hàn phục hồi xanh ngọc khi kích hoạt gói Hàn Khối Xe giữa đường!
local function emitRepairFlash(worldPos: Vector3)
	local anchor = Instance.new("Part")
	anchor.Name = "RepairFlashFX"
	anchor.Size = Vector3.new(0.4, 0.4, 0.4)
	anchor.CFrame = CFrame.new(worldPos)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Parent = Workspace

	local em = Instance.new("ParticleEmitter")
	em.Name = "RepairSparks"
	em.Color = ColorSequence.new(Color3.fromRGB(110, 255, 225), Color3.fromRGB(55, 195, 255))
	em.Size = NumberSequence.new(0.95, 0.1)
	em.Lifetime = NumberRange.new(0.35, 0.65)
	em.Speed = NumberRange.new(12, 24)
	em.SpreadAngle = Vector2.new(180, 180)
	em.LightEmission = 0.9
	em.Enabled = false
	em.Parent = anchor

	em:Emit(24)
	Debris:AddItem(anchor, 0.9)
end

-- Sóng tia sáng xanh Cyan khi xe đạp qua Đệm Tăng Tốc Neon (hồi chiêu 0.8s, tự dọn Debris sau 0.6s!)
local function emitBoostWave(worldPos: Vector3)
	local anchor = Instance.new("Part")
	anchor.Name = "BoostWaveFX"
	anchor.Size = Vector3.new(0.4, 0.4, 0.4)
	anchor.CFrame = CFrame.new(worldPos)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Parent = Workspace

	local em = Instance.new("ParticleEmitter")
	em.Name = "BoostSparks"
	em.Color = ColorSequence.new(Color3.fromRGB(150, 250, 255), Color3.fromRGB(45, 165, 255))
	em.Size = NumberSequence.new(0.85, 0.08)
	em.Lifetime = NumberRange.new(0.22, 0.42)
	em.Speed = NumberRange.new(16, 30)
	em.SpreadAngle = Vector2.new(85, 85)
	em.EmissionDirection = Enum.NormalId.Back
	em.LightEmission = 0.95
	em.Enabled = false
	em.Parent = anchor

	em:Emit(18)
	Debris:AddItem(anchor, 0.6)
end

-- Đổi màu hư hỏng theo % HP & bật khói mỏng khi khối còn < 50% HP (tự khôi phục nguyên bản khi hàn xe!)
local function updateBlockDamageVisual(part: BasePart, currentHp: number)
	local rawBase = part:GetAttribute("BaseColor")
	if typeof(rawBase) ~= "Color3" then
		return
	end
	local baseCol = rawBase :: Color3
	local maxHp = math.max(1, tonumber(part:GetAttribute("MaxBlockHP")) or 45)
	local ratio = math.clamp(currentHp / maxHp, 0, 1)
	local smoke = part:FindFirstChild("DamageSmoke") :: ParticleEmitter?

	if currentHp <= 0 then
		if smoke then
			smoke.Enabled = false
		end
		return
	end

	if ratio >= 0.99 then
		part.Color = baseCol
		if smoke then
			smoke.Enabled = false
		end
	elseif ratio >= 0.5 then
		part.Color = baseCol:Lerp(Color3.fromRGB(95, 55, 40), 0.35)
		if smoke then
			smoke.Enabled = false
		end
	else
		part.Color = baseCol:Lerp(Color3.fromRGB(195, 45, 30), 0.62)
		if not smoke then
			local newSmoke = Instance.new("ParticleEmitter")
			newSmoke.Name = "DamageSmoke"
			newSmoke.Color = ColorSequence.new(Color3.fromRGB(75, 72, 72), Color3.fromRGB(35, 35, 38))
			newSmoke.Transparency = NumberSequence.new(0.35, 1.0)
			newSmoke.Size = NumberSequence.new(0.45, 1.15)
			newSmoke.Lifetime = NumberRange.new(0.35, 0.65)
			newSmoke.Rate = 8
			newSmoke.Speed = NumberRange.new(2, 5)
			newSmoke.SpreadAngle = Vector2.new(35, 35)
			newSmoke.EmissionDirection = Enum.NormalId.Top
			newSmoke.Parent = part
			smoke = newSmoke
		end
		if smoke then
			smoke.Enabled = true
		end
	end
end

-- Pháo hoa 3D nhiều màu ăn mừng khi chinh phục Đài Vinh Quang 1,000M (tự dọn Debris sau 2.4s, 0 rò rỉ bộ nhớ!)
local function emitFinishFireworks(originPos: Vector3)
	local bursts = {
		{ Offset = Vector3.new(-10, 14, -6), C1 = Color3.fromRGB(255, 225, 65), C2 = Color3.fromRGB(255, 115, 35) },
		{ Offset = Vector3.new(0, 18, -10), C1 = Color3.fromRGB(95, 255, 175), C2 = Color3.fromRGB(70, 200, 255) },
		{ Offset = Vector3.new(10, 14, -6), C1 = Color3.fromRGB(245, 130, 255), C2 = Color3.fromRGB(255, 215, 95) },
	}
	for idx, b in ipairs(bursts) do
		task.delay((idx - 1) * 0.28, function()
			local anchor = Instance.new("Part")
			anchor.Name = "FinishFireworkFX_" .. tostring(idx)
			anchor.Size = Vector3.new(0.4, 0.4, 0.4)
			anchor.CFrame = CFrame.new(originPos + b.Offset)
			anchor.Transparency = 1
			anchor.Anchored = true
			anchor.CanCollide = false
			anchor.CanQuery = false
			anchor.CanTouch = false
			anchor.Parent = Workspace

			local fw = Instance.new("ParticleEmitter")
			fw.Name = "FireworkBurst"
			fw.Color = ColorSequence.new(b.C1, b.C2)
			fw.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.85),
				NumberSequenceKeypoint.new(0.7, 0.5),
				NumberSequenceKeypoint.new(1, 0.05),
			})
			fw.Lifetime = NumberRange.new(0.85, 1.45)
			fw.Speed = NumberRange.new(18, 38)
			fw.SpreadAngle = Vector2.new(180, 180)
			fw.Drag = 2.6
			fw.LightEmission = 1.0
			fw.Acceleration = Vector3.new(0, -24, 0)
			fw.Enabled = false
			fw.Parent = anchor

			local flash = Instance.new("PointLight")
			flash.Color = b.C1
			flash.Brightness = 2.6
			flash.Range = 36
			flash.Parent = anchor

			fw:Emit(32)
			Debris:AddItem(anchor, 2.4)
		end)
	end
end

local function sanitizeBlueprint(player: Player, rawCells: unknown): { { number } }
	local maxBlocks = DataManager.GetMaxBlocksForPlayer(
		player,
		GameConfig.BASE_MAX_BLOCKS,
		GameConfig.UPGRADED_MAX_BLOCKS,
		GameConfig.VIP_MAX_BLOCKS
	)

	if type(rawCells) ~= "table" then
		return GameConfig.PRESET_BLUEPRINTS.StarterBuggy
	end
	local rawList = rawCells :: { unknown }
	if #rawList == 0 then
		return GameConfig.PRESET_BLUEPRINTS.StarterBuggy
	end

	local occupied: { [string]: boolean } = {}
	local clean: { { number } } = {}
	local seatFound = false
	local wheelCount = 0
	local thrusterCount = 0
	local gliderWingCount = 0
	local magnetCount = 0
	local bumperCount = 0
	local springCount = 0

	-- Chặn DoS: Chỉ duyệt tối đa MAX_RAW_PAYLOAD_ENTRIES (96) phần tử đầu tiên và lọc NaN nghiêm ngặt!
	local inspectCap = math.min(#rawList, GameConfig.MAX_RAW_PAYLOAD_ENTRIES)
	for i = 1, inspectCap do
		if #clean >= maxBlocks then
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
						if not seatFound then
							seatFound = true
							occupied[key] = true
							table.insert(clean, { col, row, cType })
						else
							occupied[key] = true
							table.insert(clean, { col, row, GameConfig.CELL_TYPES.Frame })
						end
					elseif cType == GameConfig.CELL_TYPES.Wheel then
						if wheelCount < GameConfig.MAX_WHEELS then
							wheelCount += 1
							occupied[key] = true
							table.insert(clean, { col, row, cType })
						end
					elseif cType == GameConfig.CELL_TYPES.Thruster then
						if thrusterCount < GameConfig.MAX_THRUSTERS then
							thrusterCount += 1
							occupied[key] = true
							table.insert(clean, { col, row, cType })
						end
					elseif cType == GameConfig.CELL_TYPES.GliderWing then
						if gliderWingCount < GameConfig.MAX_GLIDER_WINGS then
							gliderWingCount += 1
							occupied[key] = true
							table.insert(clean, { col, row, cType })
						end
					elseif cType == GameConfig.CELL_TYPES.MagnetBlock then
						if magnetCount < GameConfig.MAX_MAGNET_BLOCKS then
							magnetCount += 1
							occupied[key] = true
							table.insert(clean, { col, row, cType })
						end
					elseif cType == GameConfig.CELL_TYPES.BumperBlock then
						if bumperCount < GameConfig.MAX_BUMPER_BLOCKS then
							bumperCount += 1
							occupied[key] = true
							table.insert(clean, { col, row, cType })
						end
					elseif cType == GameConfig.CELL_TYPES.SpringBlock then
						if springCount < GameConfig.MAX_SPRING_BLOCKS then
							springCount += 1
							occupied[key] = true
							table.insert(clean, { col, row, cType })
						end
					elseif cType == GameConfig.CELL_TYPES.Frame then
						occupied[key] = true
						table.insert(clean, { col, row, cType })
					end
				end
			end
			end
		end
	end

	if #clean < 3 then
		return GameConfig.PRESET_BLUEPRINTS.StarterBuggy
	end
	if not seatFound then
		local placedSeat = false
		if not occupied["6_4"] then
			occupied["6_4"] = true
			table.insert(clean, { 6, 4, GameConfig.CELL_TYPES.Seat })
			placedSeat = true
		else
			for r = GameConfig.GRID_ROWS, 2, -1 do
				local k = "6_" .. tostring(r)
				if not occupied[k] then
					occupied[k] = true
					table.insert(clean, { 6, r, GameConfig.CELL_TYPES.Seat })
					placedSeat = true
					break
				end
			end
		end
		if not placedSeat then
			-- Nếu cả cột 6 đã kín, thay thế chính ô (6, 4) thành Ghế Lái để không bao giờ chồng đè 2 khối!
			for _, cell in ipairs(clean) do
				if cell[1] == 6 and cell[2] == 4 then
					cell[3] = GameConfig.CELL_TYPES.Seat
					placedSeat = true
					break
				end
			end
		end
		if not placedSeat then
			clean[1][3] = GameConfig.CELL_TYPES.Seat
		end
	end
	if wheelCount == 0 then
		for _, wc in ipairs({ 3, 9 }) do
			local placedWheel = false
			for _, wr in ipairs({ 2, 1 }) do
				local k = tostring(wc) .. "_" .. tostring(wr)
				if not occupied[k] then
					occupied[k] = true
					table.insert(clean, { wc, wr, GameConfig.CELL_TYPES.Wheel })
					placedWheel = true
					break
				end
			end
			if not placedWheel then
				for c = 1, GameConfig.GRID_COLS do
					local k = tostring(c) .. "_1"
					if not occupied[k] then
						occupied[k] = true
						table.insert(clean, { c, 1, GameConfig.CELL_TYPES.Wheel })
						break
					end
				end
			end
		end
	end

	return clean
end

function CartBuilderService.SpawnCartFromBlueprint(player: Player, rawCells: unknown, isOverdrive: boolean?): boolean
	local now = os.clock()
	if lastSpawnClock[player] and (now - lastSpawnClock[player]) < 1.1 then
		return false
	end
	if not DataManager.GetProfile(player) or not DataManager.IsReady(player) then
		return false
	end
	lastSpawnClock[player] = now
	local overdriveMode = (isOverdrive == true)

	if activeCarts[player] and activeCarts[player].MaxMetersThisRun >= 12 then
		CartBuilderService.RecallAndRewardPlayer(player, "Thu hồi xe cũ:")
	else
		CartBuilderService.DestroyCartOnly(player)
	end

	local cells = sanitizeBlueprint(player, rawCells)
	DataManager.UpdateSavedBlueprint(player, cells)

	local prof = DataManager.GetProfile(player)
	local matKey = DataManager.GetMaterialTierForPlayer(player)
	local matSpec = GameConfig.MATERIALS[matKey] or GameConfig.MATERIALS.Wood
	local frameColor = resolveFrameBaseColor(player, matSpec)
	local hasVIP = prof ~= nil and prof.HasTitaniumVIP
	local hasMonsterWheels = prof ~= nil and prof.HasMonsterWheels

	local bayOrigin = getOrAssignBayPos(player)
	local cellS = GameConfig.CELL_SIZE_STUDS
	local width = GameConfig.CART_WIDTH_STUDS

	local cartModel = Instance.new("Model")
	cartModel.Name = "PlayerCart_" .. tostring(player.UserId)
	cartModel.Parent = Workspace

	local seatCol, seatRow = 6, 4
	local minCol, maxCol = 12, 1
	local minChassisRow, maxChassisRow = 7, 1
	local minAnyRow = 7

	for _, cell in ipairs(cells) do
		local c, r, t = cell[1], cell[2], cell[3]
		if c < minCol then
			minCol = c
		end
		if c > maxCol then
			maxCol = c
		end
		if r < minAnyRow then
			minAnyRow = r
		end
		if t ~= GameConfig.CELL_TYPES.Wheel then
			if r < minChassisRow then
				minChassisRow = r
			end
			if r > maxChassisRow then
				maxChassisRow = r
			end
		end
		if t == GameConfig.CELL_TYPES.Seat then
			seatCol = c
			seatRow = r
		end
	end
	if minChassisRow > maxChassisRow then
		minChassisRow, maxChassisRow = seatRow, seatRow
	end
	local wheelRadiusApprox = if hasMonsterWheels then (cellS * 1.175) else (cellS * 0.875)
	local seatHeightOffset = math.max(1.2, (seatRow - minAnyRow) * cellS + wheelRadiusApprox + 0.35)

	local function cellToWorldPos(col: number, row: number): Vector3
		local localZ = (col - 6.5) * cellS
		local localY = (row - 1) * cellS
		return bayOrigin + Vector3.new(0, localY, localZ)
	end

	-- Update 3.0: Helper gắn chi tiết trang trí 3D nhẹ (Massless, CanCollide=false, Parent trực tiếp vào khối mẹ để văng/hủy cùng khối!)
	local function attachDecorPart(
		parentPart: BasePart,
		name: string,
		size: Vector3,
		localOffset: CFrame,
		col: Color3,
		mat: Enum.Material,
		shape: Enum.PartType?
	): Part
		local dp = Instance.new("Part")
		dp.Name = name
		dp.Size = size
		dp.CFrame = parentPart.CFrame * localOffset
		if shape then
			dp.Shape = shape
		end
		dp.Color = col
		dp.Material = mat
		dp.Anchored = false
		dp.CanCollide = false
		dp.CanQuery = false
		dp.CanTouch = false
		dp.Massless = true
		dp.TopSurface = Enum.SurfaceType.Smooth
		dp.BottomSurface = Enum.SurfaceType.Smooth
		dp.Parent = parentPart

		local dw = Instance.new("WeldConstraint")
		dw.Part0 = parentPart
		dw.Part1 = dp
		dw.Parent = dp
		return dp
	end

	local seatPos = cellToWorldPos(seatCol, seatRow)
	local driverSeat = Instance.new("VehicleSeat")
	driverSeat.Name = "DriverSeat"
	driverSeat.Size = Vector3.new(width * 0.75, cellS, cellS * 1.1)
	driverSeat.CFrame = CFrame.new(seatPos)
	driverSeat.Color = Color3.fromRGB(52, 58, 72)
	driverSeat.MaxSpeed = 135
	driverSeat.HeadsUpDisplay = false
	driverSeat.Anchored = false
	driverSeat.Parent = cartModel
	cartModel.PrimaryPart = driverSeat

	-- Khung chống lật RollCage gọn đẹp gắn phía sau ghế lái (không che mặt nhân vật)
	local rollColor = if overdriveMode
		then Color3.fromRGB(255, 72, 55)
		elseif hasVIP then Color3.fromRGB(255, 205, 65)
		else Color3.fromRGB(85, 195, 255)
	for _, side in ipairs({ -1, 1 }) do
		attachDecorPart(
			driverSeat,
			"RollCagePost",
			Vector3.new(0.24, 2.35, 0.24),
			CFrame.new(side * (width * 0.34), 1.55, cellS * 0.45),
			Color3.fromRGB(68, 76, 92),
			Enum.Material.Metal,
			nil
		)
	end
	attachDecorPart(
		driverSeat,
		"RollCageTopBar",
		Vector3.new(width * 0.72, 0.24, 0.28),
		CFrame.new(0, 2.7, cellS * 0.45),
		rollColor,
		Enum.Material.Neon,
		nil
	)

	-- Thanh xương sống StructuralSpine vô hình (CanCollide = false, Massless = true) ôm vừa khít chiều dài xe thật,
	-- đảm bảo bánh xe vẽ ở BẤT KỲ hàng nào (row 1..6) đều tiếp đất 100% không bị kênh gầm!
	local spanCols = math.max(2, maxCol - minCol + 1)
	local midCol = (minCol + maxCol) * 0.5
	local midRow = (minChassisRow + maxChassisRow) * 0.5
	local spine = Instance.new("Part")
	spine.Name = "StructuralSpine"
	spine.Size = Vector3.new(width * 0.5, 0.35, spanCols * cellS)
	spine.CFrame = CFrame.new(cellToWorldPos(midCol, midRow))
	spine.Transparency = 0.88
	spine.Color = frameColor
	spine.Material = matSpec.Material
	spine.Anchored = false
	spine.CanCollide = false
	spine.CanQuery = false
	spine.CanTouch = false
	spine.Massless = true
	spine.Parent = cartModel

	local spineWeld = Instance.new("WeldConstraint")
	spineWeld.Part0 = driverSeat
	spineWeld.Part1 = spine
	spineWeld.Parent = spine

	local buildSnd = Instance.new("Sound")
	buildSnd.Name = "WeldBuildSound"
	buildSnd.SoundId = GameConfig.SOUNDS.WeldBuild
	buildSnd.Volume = 0.75
	buildSnd.Parent = driverSeat
	buildSnd:Play()

	local snapSnd = Instance.new("Sound")
	snapSnd.Name = "BlockSnapSound"
	snapSnd.SoundId = GameConfig.SOUNDS.BlockSnap
	snapSnd.Volume = 0.75
	snapSnd.Parent = driverSeat

	local nitroSnd = Instance.new("Sound")
	nitroSnd.Name = "NitroSound"
	nitroSnd.SoundId = GameConfig.SOUNDS.NitroRoar
	nitroSnd.Volume = 0.55
	nitroSnd.Looped = true
	nitroSnd.Parent = driverSeat

	local ringChimeSnd = Instance.new("Sound")
	ringChimeSnd.Name = "RingChimeSound"
	ringChimeSnd.SoundId = GameConfig.SOUNDS.RingChime
	ringChimeSnd.Volume = 0.8
	ringChimeSnd.PlaybackSpeed = 1.55
	ringChimeSnd.Parent = driverSeat

	local springJumpSnd = Instance.new("Sound")
	springJumpSnd.Name = "SpringJumpSound"
	springJumpSnd.SoundId = GameConfig.SOUNDS.WeldBuild
	springJumpSnd.Volume = 0.72
	springJumpSnd.PlaybackSpeed = 1.65
	springJumpSnd.Parent = driverSeat

	local springEq = Instance.new("EqualizerSoundEffect")
	springEq.LowGain = 5
	springEq.MidGain = 2
	springEq.HighGain = 6
	springEq.Parent = springJumpSnd

	local rootAtt = Instance.new("Attachment")
	rootAtt.Name = "CenterAtt"
	rootAtt.Parent = driverSeat

	-- Hiệu ứng Tia Băng trượt tốc độ cao gắn đúng độ cao sát bánh xe khi lướt trên Cầu Băng Khu 3!
	local iceSkidAtt = Instance.new("Attachment")
	iceSkidAtt.Name = "IceSkidAtt"
	iceSkidAtt.Position = Vector3.new(0, -math.clamp(seatHeightOffset - 0.5, 1.0, 11.5), 0.8)
	iceSkidAtt.Parent = driverSeat

	local iceSkidFx = Instance.new("ParticleEmitter")
	iceSkidFx.Name = "IceSkidFX"
	iceSkidFx.Color = ColorSequence.new(Color3.fromRGB(220, 250, 255), Color3.fromRGB(105, 220, 255))
	iceSkidFx.Size = NumberSequence.new(0.55, 0.08)
	iceSkidFx.Lifetime = NumberRange.new(0.25, 0.45)
	iceSkidFx.Rate = 28
	iceSkidFx.Speed = NumberRange.new(10, 20)
	iceSkidFx.SpreadAngle = Vector2.new(35, 25)
	iceSkidFx.EmissionDirection = Enum.NormalId.Back
	iceSkidFx.LightEmission = 0.75
	iceSkidFx.Enabled = false
	iceSkidFx.Parent = iceSkidAtt

	-- Bụi & tia lửa bánh xe thích ứng theo 5 Quần Xã (Nhựa -> Cát gỗ -> Đá -> Tàn lửa Dung Nham -> Hoa giấy Đích!)
	local wheelDustFx = Instance.new("ParticleEmitter")
	wheelDustFx.Name = "WheelDustFX"
	wheelDustFx.Color = ColorSequence.new(BIOME_WHEEL_DUST_STYLES[1].C1, BIOME_WHEEL_DUST_STYLES[1].C2)
	wheelDustFx.Transparency = NumberSequence.new(0.35, 1.0)
	wheelDustFx.Size = NumberSequence.new(0.42, 0.95)
	wheelDustFx.Lifetime = NumberRange.new(0.22, 0.42)
	wheelDustFx.Rate = 18
	wheelDustFx.Speed = NumberRange.new(6, 14)
	wheelDustFx.SpreadAngle = Vector2.new(40, 25)
	wheelDustFx.EmissionDirection = Enum.NormalId.Back
	wheelDustFx.LightEmission = 0
	wheelDustFx.Enabled = false
	wheelDustFx.Parent = iceSkidAtt

	-- Đèn pha phía trước chiếu sáng Hẻm Dung Nham & bãi đá phía trước xe
	local headlight = Instance.new("SpotLight")
	headlight.Name = "FrontHeadlight"
	headlight.Face = Enum.NormalId.Front
	headlight.Color = if overdriveMode then Color3.fromRGB(255, 118, 72) else Color3.fromRGB(255, 246, 225)
	headlight.Brightness = if overdriveMode then 1.85 else 1.35
	headlight.Range = 42
	headlight.Angle = 58
	headlight.Parent = driverSeat

	local nitroVF = Instance.new("VectorForce")
	nitroVF.Name = "NitroVectorForce"
	nitroVF.Attachment0 = rootAtt
	nitroVF.RelativeTo = Enum.ActuatorRelativeTo.Attachment0
	nitroVF.Force = Vector3.zero
	nitroVF.Parent = driverSeat

	local steerVF = Instance.new("VectorForce")
	steerVF.Name = "SteerVectorForce"
	steerVF.Attachment0 = rootAtt
	steerVF.RelativeTo = Enum.ActuatorRelativeTo.World
	steerVF.Force = Vector3.zero
	steerVF.Parent = driverSeat

	local liftVF = Instance.new("VectorForce")
	liftVF.Name = "GliderLiftVectorForce"
	liftVF.Attachment0 = rootAtt
	liftVF.RelativeTo = Enum.ActuatorRelativeTo.World
	liftVF.Force = Vector3.zero
	liftVF.Parent = driverSeat

	local slipstreamVF = Instance.new("VectorForce")
	slipstreamVF.Name = "SlipstreamVectorForce"
	slipstreamVF.Attachment0 = rootAtt
	slipstreamVF.RelativeTo = Enum.ActuatorRelativeTo.World
	slipstreamVF.Force = Vector3.zero
	slipstreamVF.Parent = driverSeat

	local slipstreamAtt = Instance.new("Attachment")
	slipstreamAtt.Name = "SlipstreamAtt"
	slipstreamAtt.Position = Vector3.new(0, 0.4, -2.4)
	slipstreamAtt.Parent = driverSeat

	local slipstreamFx = Instance.new("ParticleEmitter")
	slipstreamFx.Name = "SlipstreamFX"
	slipstreamFx.Color = ColorSequence.new(Color3.fromRGB(220, 252, 255), Color3.fromRGB(70, 210, 255))
	slipstreamFx.Size = NumberSequence.new(0.45, 0.06)
	slipstreamFx.Lifetime = NumberRange.new(0.18, 0.34)
	slipstreamFx.Rate = 34
	slipstreamFx.Speed = NumberRange.new(18, 32)
	slipstreamFx.SpreadAngle = Vector2.new(20, 14)
	slipstreamFx.EmissionDirection = Enum.NormalId.Back
	slipstreamFx.LightEmission = 0.85
	slipstreamFx.Enabled = false
	slipstreamFx.Parent = slipstreamAtt

	-- Ổn định cân bằng 3 trục (AllAxes) mềm mại (Responsiveness = 13): chống lật ngửa bụng 180 độ khi bay qua dốc nhưng vẫn nhún theo mặt dốc tự nhiên!
	local alignOri = Instance.new("AlignOrientation")
	alignOri.Name = "RollAndPitchStabilizer"
	alignOri.Mode = Enum.OrientationAlignmentMode.OneAttachment
	alignOri.Attachment0 = rootAtt
	alignOri.AlignType = Enum.AlignType.AllAxes
	alignOri.MaxTorque = 135000
	alignOri.Responsiveness = 13
	alignOri.CFrame = CFrame.new()
	alignOri.Parent = driverSeat

	local wheelHinges: { HingeConstraint } = {}
	local thrusters: { Part } = {}
	local gliderWings: { Part } = {}
	local magnets: { Part } = {}
	local springs: { Part } = {}
	local blockCount = 0

	for _, cell in ipairs(cells) do
		local col, row, cType = cell[1], cell[2], cell[3]
		local wPos = cellToWorldPos(col, row)

		if cType == GameConfig.CELL_TYPES.Frame then
			blockCount += 1
			local blk = Instance.new("Part")
			blk.Name = "DrawnBlock_" .. tostring(blockCount)
			blk.Size = Vector3.new(width, cellS, cellS)
			blk.CFrame = CFrame.new(wPos)
			blk.Color = frameColor
			blk.Material = matSpec.Material
			blk.Anchored = false
			blk.CanCollide = true
			blk:SetAttribute("IsBreakableBlock", true)
			blk:SetAttribute("IsFrameBlock", true)
			blk:SetAttribute("BlockId", blockCount)
			blk:SetAttribute("BlockHP", matSpec.BlockHealth)
			blk:SetAttribute("MaxBlockHP", matSpec.BlockHealth)
			blk:SetAttribute("BaseColor", blk.Color)
			blk.Parent = cartModel

			local w = Instance.new("WeldConstraint")
			w.Part0 = driverSeat
			w.Part1 = blk
			w.Parent = blk
		elseif cType == GameConfig.CELL_TYPES.BumperBlock then
			blockCount += 1
			local bmp = Instance.new("Part")
			bmp.Name = "BumperBlock_" .. tostring(blockCount)
			bmp.Size = Vector3.new(width, cellS * 1.04, cellS * 1.06)
			bmp.CFrame = CFrame.new(wPos)
			bmp.Color = Color3.fromRGB(225, 135, 45)
			bmp.Material = Enum.Material.DiamondPlate
			bmp.CustomPhysicalProperties = PhysicalProperties.new(0.65, 0.45, 0.3, 1, 1)
			bmp.Anchored = false
			bmp.CanCollide = true
			local bmpHp = math.floor(matSpec.BlockHealth * GameConfig.VEHICLE.BumperHpMultiplier)
			bmp:SetAttribute("IsBreakableBlock", true)
			bmp:SetAttribute("IsBumperBlock", true)
			bmp:SetAttribute("BlockId", blockCount)
			bmp:SetAttribute("BlockHP", bmpHp)
			bmp:SetAttribute("MaxBlockHP", bmpHp)
			bmp:SetAttribute("BaseColor", bmp.Color)
			bmp.Parent = cartModel

			-- Thanh cản gai vàng kim phía mũi Khối Giáp Giảm Chấn (đồng bộ phong cách ảnh bìa!)
			attachDecorPart(
				bmp,
				"BumperBar",
				Vector3.new(width * 0.96, cellS * 0.42, 0.36),
				CFrame.new(0, 0, -(cellS * 0.54)),
				Color3.fromRGB(255, 200, 55),
				Enum.Material.Metal,
				nil
			)
			for _, spX in ipairs({ -1.35, 0, 1.35 }) do
				attachDecorPart(
					bmp,
					"BumperSpike",
					Vector3.new(0.32, 0.32, 0.46),
					CFrame.new(spX, 0, -(cellS * 0.72)),
					Color3.fromRGB(255, 225, 110),
					Enum.Material.Neon,
					nil
				)
			end

			local w = Instance.new("WeldConstraint")
			w.Part0 = driverSeat
			w.Part1 = bmp
			w.Parent = bmp
		elseif cType == GameConfig.CELL_TYPES.SpringBlock then
			blockCount += 1
			local spr = Instance.new("Part")
			spr.Name = "SpringBlock_" .. tostring(blockCount)
			spr.Size = Vector3.new(width * 0.72, cellS * 0.94, cellS * 0.94)
			spr.CFrame = CFrame.new(wPos)
			spr.Color = Color3.fromRGB(165, 245, 75)
			spr.Material = Enum.Material.Neon
			spr.Anchored = false
			spr.CanCollide = false
			spr.Massless = true
			spr:SetAttribute("IsBreakableBlock", true)
			spr:SetAttribute("IsSpringBlock", true)
			spr:SetAttribute("BlockId", blockCount)
			spr:SetAttribute("BlockHP", matSpec.BlockHealth)
			spr:SetAttribute("MaxBlockHP", matSpec.BlockHealth)
			spr:SetAttribute("BaseColor", spr.Color)
			spr.Parent = cartModel

			-- 2 vòng coil nén Neon xếp tầng trên Khối Lò Xo Nhảy
			for _, coilY in ipairs({ -0.45, 0.45 }) do
				attachDecorPart(
					spr,
					"SpringCoil",
					Vector3.new(width * 0.82, 0.24, cellS * 1.06),
					CFrame.new(0, coilY, 0),
					Color3.fromRGB(215, 255, 125),
					Enum.Material.Neon,
					nil
				)
			end

			local sprFx = Instance.new("ParticleEmitter")
			sprFx.Name = "SpringBurstFX"
			sprFx.Color = ColorSequence.new(Color3.fromRGB(220, 255, 130), Color3.fromRGB(85, 235, 95))
			sprFx.Size = NumberSequence.new(0.55, 0.08)
			sprFx.Lifetime = NumberRange.new(0.22, 0.42)
			sprFx.Speed = NumberRange.new(12, 24)
			sprFx.SpreadAngle = Vector2.new(45, 45)
			sprFx.EmissionDirection = Enum.NormalId.Bottom
			sprFx.LightEmission = 0.9
			sprFx.Enabled = false
			sprFx.Parent = spr

			local w = Instance.new("WeldConstraint")
			w.Part0 = driverSeat
			w.Part1 = spr
			w.Parent = spr
			table.insert(springs, spr)
		elseif cType == GameConfig.CELL_TYPES.Thruster then
			local thr = Instance.new("Part")
			thr.Name = "NitroThruster"
			thr.Size = Vector3.new(width * 0.65, cellS * 0.85, cellS * 1.15)
			thr.CFrame = CFrame.new(wPos)
			thr.Color = Color3.fromRGB(220, 60, 40)
			thr.Material = Enum.Material.Metal
			thr.Anchored = false
			thr.CanCollide = false
			thr.Massless = true
			thr.Parent = cartModel

			local equippedSkinId = DataManager.GetEquippedFlameSkin(player)
			local skinSpec = GameConfig.FLAME_SKINS[equippedSkinId] or GameConfig.FLAME_SKINS.ClassicOrange
			-- Nòng đốt phản lực Neon ở đuôi ống phóng (tự đổi màu khi đổi Flame Skin!)
			attachDecorPart(
				thr,
				"ThrusterNozzle",
				Vector3.new(cellS * 0.48, cellS * 0.72, cellS * 0.72),
				CFrame.new(0, 0, cellS * 0.65) * CFrame.Angles(0, math.rad(90), 0),
				skinSpec.ColorStart,
				Enum.Material.Neon,
				Enum.PartType.Cylinder
			)
			local flame = Instance.new("ParticleEmitter")
			flame.Name = "NitroFlame"
			flame.Color = ColorSequence.new(skinSpec.ColorStart, skinSpec.ColorEnd)
			flame.Size = NumberSequence.new(1.3, 0.2)
			flame.Lifetime = NumberRange.new(0.2, 0.35)
			flame.Rate = 55
			flame.Speed = NumberRange.new(22, 32)
			flame.EmissionDirection = Enum.NormalId.Back
			flame.Enabled = false
			flame.Parent = thr

			local w = Instance.new("WeldConstraint")
			w.Part0 = driverSeat
			w.Part1 = thr
			w.Parent = thr
			table.insert(thrusters, thr)
		elseif cType == GameConfig.CELL_TYPES.GliderWing then
			local wingSpan = 4.2
			for _, side in ipairs({ -1, 1 }) do
				blockCount += 1
				local wing = Instance.new("Part")
				wing.Name = if side < 0 then "GliderWing_L" else "GliderWing_R"
				wing.Size = Vector3.new(wingSpan, 0.24, cellS * 0.95)
				local wingOffset = Vector3.new(side * (width * 0.5 + wingSpan * 0.45), 0.15, 0)
				wing.CFrame = CFrame.new(wPos + wingOffset) * CFrame.Angles(0, 0, side * math.rad(7))
				wing.Color = Color3.fromRGB(95, 205, 255)
				wing.Material = Enum.Material.SmoothPlastic
				wing.Anchored = false
				wing.CanCollide = false
				wing.Massless = true
				wing:SetAttribute("IsBreakableBlock", true)
				wing:SetAttribute("IsGliderWing", true)
				wing:SetAttribute("BlockId", blockCount)
				wing:SetAttribute("BlockHP", matSpec.BlockHealth)
				wing:SetAttribute("MaxBlockHP", matSpec.BlockHealth)
				wing:SetAttribute("BaseColor", wing.Color)
				wing.Parent = cartModel

				local w = Instance.new("WeldConstraint")
				w.Part0 = driverSeat
				w.Part1 = wing
				w.Parent = wing
				table.insert(gliderWings, wing)
			end
		elseif cType == GameConfig.CELL_TYPES.MagnetBlock then
			blockCount += 1
			local mag = Instance.new("Part")
			mag.Name = "MagnetBlock_" .. tostring(blockCount)
			mag.Size = Vector3.new(width * 0.72, cellS * 0.92, cellS * 0.92)
			mag.CFrame = CFrame.new(wPos)
			mag.Color = Color3.fromRGB(205, 65, 225)
			mag.Material = Enum.Material.Neon
			mag.Anchored = false
			mag.CanCollide = false
			mag.Massless = true
			mag:SetAttribute("IsBreakableBlock", true)
			mag:SetAttribute("IsMagnetBlock", true)
			mag:SetAttribute("BlockId", blockCount)
			mag:SetAttribute("BlockHP", matSpec.BlockHealth)
			mag:SetAttribute("MaxBlockHP", matSpec.BlockHealth)
			mag:SetAttribute("BaseColor", mag.Color)
			mag.Parent = cartModel

			-- Vòng phát sóng từ tính Neon bao quanh Khối Nam Châm
			attachDecorPart(
				mag,
				"MagnetRing",
				Vector3.new(width * 0.84, 0.22, cellS * 1.08),
				CFrame.new(0, 0, 0),
				Color3.fromRGB(130, 235, 255),
				Enum.Material.Neon,
				nil
			)

			local pulse = Instance.new("ParticleEmitter")
			pulse.Name = "MagnetPulse"
			pulse.Color = ColorSequence.new(Color3.fromRGB(255, 160, 255), Color3.fromRGB(115, 230, 255))
			pulse.Size = NumberSequence.new(0.9, 0.1)
			pulse.Lifetime = NumberRange.new(0.25, 0.45)
			pulse.Speed = NumberRange.new(10, 22)
			pulse.SpreadAngle = Vector2.new(180, 180)
			pulse.LightEmission = 0.85
			pulse.Enabled = false
			pulse.Parent = mag

			local w = Instance.new("WeldConstraint")
			w.Part0 = driverSeat
			w.Part1 = mag
			w.Parent = mag
			table.insert(magnets, mag)
		elseif cType == GameConfig.CELL_TYPES.Wheel then
			local wheelDia = if hasMonsterWheels then (cellS * 2.35) else (cellS * 1.75)
			local wheelThickness = if hasMonsterWheels then 1.35 else 0.95
			for _, side in ipairs({ -1, 1 }) do
				local wheel = Instance.new("Part")
				wheel.Name = "CartWheel"
				wheel.Shape = Enum.PartType.Cylinder
				wheel.Size = Vector3.new(wheelThickness, wheelDia, wheelDia)
				local axleOffset = Vector3.new(side * (width * 0.5 + wheelThickness * 0.55), -0.35, 0)
				wheel.CFrame = CFrame.new(wPos + axleOffset)
				wheel.Color = if hasMonsterWheels then Color3.fromRGB(35, 35, 42) else Color3.fromRGB(48, 50, 58)
				wheel.Material = Enum.Material.SmoothPlastic
				wheel.CustomPhysicalProperties = PhysicalProperties.new(1.6, 1.4, 0.08, 100, 1)
				wheel.Anchored = false
				wheel.CanCollide = true
				wheel.Parent = cartModel

				-- Mâm La-Zăng & Thanh Nan Hoa quay tít theo lốp (Vàng Kim cho Monster Wheels, Bạc Sáng cho lốp chuẩn!)
				local rimColor = if hasMonsterWheels then Color3.fromRGB(255, 205, 65) else Color3.fromRGB(205, 220, 238)
				local rimDia = wheelDia * 0.52
				attachDecorPart(
					wheel,
					"WheelRim",
					Vector3.new(wheelThickness + 0.08, rimDia, rimDia),
					CFrame.new(0, 0, 0),
					rimColor,
					Enum.Material.Metal,
					Enum.PartType.Cylinder
				)
				attachDecorPart(
					wheel,
					"WheelSpoke",
					Vector3.new(wheelThickness + 0.14, rimDia * 0.24, rimDia * 0.92),
					CFrame.new(0, 0, 0),
					if hasMonsterWheels then Color3.fromRGB(255, 235, 130) else Color3.fromRGB(115, 215, 255),
					Enum.Material.Neon,
					nil
				)

				local attChassis = Instance.new("Attachment")
				attChassis.WorldPosition = wPos + axleOffset
				attChassis.Axis = Vector3.new(1, 0, 0)
				attChassis.Parent = driverSeat

				local attWheel = Instance.new("Attachment")
				attWheel.Position = Vector3.zero
				attWheel.Axis = Vector3.new(1, 0, 0)
				attWheel.Parent = wheel

				local hinge = Instance.new("HingeConstraint")
				hinge.Attachment0 = attChassis
				hinge.Attachment1 = attWheel
				hinge.ActuatorType = Enum.ActuatorType.Motor
				hinge.MotorMaxTorque = GameConfig.VEHICLE.WheelMotorTorque
				hinge.AngularVelocity = 0
				hinge.Parent = wheel

				table.insert(wheelHinges, hinge)
			end
		end
	end

	-- Gán toàn bộ bộ phận xe vào nhóm va chạm "PlayerCarts" (không đâm kẹt xe nhau, vẫn va chạm 100% với đường/đá/trục nghiền!)
	applyCollisionGroupToModel(cartModel, PLAYER_CART_COLLISION_GROUP)

	local record: ActiveCartState = {
		Owner = player,
		Model = cartModel,
		Seat = driverSeat,
		WheelHinges = wheelHinges,
		ThrusterParts = thrusters,
		GliderWingParts = gliderWings,
		MagnetParts = magnets,
		SpringParts = springs,
		NitroForce = nitroVF,
		SteerForce = steerVF,
		LiftForce = liftVF,
		SlipstreamForce = slipstreamVF,
		IceSkidEmitter = iceSkidFx,
		WheelDustEmitter = wheelDustFx,
		LastDustBiomeIdx = 1,
		SlipstreamEmitter = slipstreamFx,
		IsDrafting = false,
		NitroFuel = GameConfig.VEHICLE.MaxNitroFuel,
		NitroActive = false,
		StartZ = GameConfig.TRACK_START_Z,
		LastValidatedPos = driverSeat.Position,
		WarpGraceUntil = 0,
		LastFlipClock = 0,
		LastSpringJumpClock = 0,
		MaxMetersThisRun = 0,
		PersonalBestAtLaunch = if prof then math.floor(prof.BestMeters) else 0,
		PassedPersonalBest = false,
		LaunchClock = now,
		FinishElapsedSec = nil,
		RingsCollectedCount = 0,
		AirComboCount = 0,
		IsOverdrive = overdriveMode,
		ReportedOverdrive500 = false,
		BoltsEarnedThisRun = 0,
		UsedRocketWarp = false,
		IsNewDistanceRecord = false,
		IsNewSpeedrunRecord = false,
		TotalBlueprintCells = #cells,
		ReportedWeeklyVal = 0,
		SeatHeightOffset = seatHeightOffset,
		LastBoostFxClock = 0,
		InitialBlocks = blockCount,
		Finished1000M = false,
		Reported400MQuest = false,
		Reported500MBadge = false,
		BlockHazardHitClocks = {},
		CollectedSkyRings = {},
		TriggeredAirGates = {},
		SeatedCharacter = nil,
		OccupantConn = nil,
	}
	activeCarts[player] = record

	-- Gán Network Ownership & tách nhóm va chạm nhân vật đang ngồi lái theo sự kiện Occupant (không gọi lặp 60Hz!)
	local function syncSeatNetworkOwner()
		if not driverSeat.Parent then
			return
		end
		local occ = driverSeat.Occupant
		local occChar = if occ and occ.Parent and occ.Parent:IsA("Model") then (occ.Parent :: Model) else nil
		local occPlr = if occChar then Players:GetPlayerFromCharacter(occChar) else nil
		if record.SeatedCharacter and record.SeatedCharacter ~= occChar then
			applyCollisionGroupToModel(record.SeatedCharacter, "Default")
			record.SeatedCharacter = nil
		end
		pcall(function()
			if occPlr == player then
				driverSeat:SetNetworkOwner(player)
				if occChar then
					record.SeatedCharacter = occChar
					applyCollisionGroupToModel(occChar, PLAYER_CART_COLLISION_GROUP)
				end
			else
				driverSeat:SetNetworkOwner(nil)
			end
		end)
	end
	syncSeatNetworkOwner()
	record.OccupantConn = driverSeat:GetPropertyChangedSignal("Occupant"):Connect(syncSeatNetworkOwner)

	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
	if root and hum and hum.Health > 0 then
		root.CFrame = driverSeat.CFrame + Vector3.new(0, 2.2, 0)
		task.defer(function()
			if driverSeat.Parent and hum.Parent and hum.Health > 0 then
				driverSeat:Sit(hum)
			end
		end)
	end
	AnalyticsTracker.LogOnboardingStep(player, 2, "FirstCartLaunched")
	BadgeManager.AwardBadge(player, "FirstCartLaunch")
	if hasAnyCartUpgrade(prof) or #cells > GameConfig.BASE_MAX_BLOCKS then
		BadgeManager.AwardBadge(player, "MasterEngineer")
	end
	local launchQuest = GameConfig.DAILY_QUESTS.LaunchCarts3
	if launchQuest and DataManager.AdvanceDailyQuest(player, launchQuest.Id, 1, launchQuest.Target, false) then
		Localization.SendBanner(
			RemotesInit.GetEvent("GameBannerAlert"),
			player,
			string.format("HOÀN THÀNH NHIỆM VỤ NGÀY: [%s]! Mở Nâng Cấp nhận +%d Ốc Vít!", Localization.GetDailyQuestTitle(launchQuest.Id, "vi"), launchQuest.RewardBolts),
			string.format("DAILY QUEST COMPLETE: [%s]! Open UPGRADES for +%d Bolts!", Localization.GetDailyQuestTitle(launchQuest.Id, "en"), launchQuest.RewardBolts),
			Color3.fromRGB(115, 250, 165)
		)
	end
	if overdriveMode then
		Localization.SendBanner(
			RemotesInit.GetEvent("GameBannerAlert"),
			player,
			"CHẾ ĐỘ SIÊU KHÓ [OVERDRIVE x1.6 VÍT] ĐÃ KÍCH HOẠT! Sát thương x1.65 & toàn bộ Ốc Vít nhân x1.6!",
			"HARDCORE [OVERDRIVE x1.6 BOLTS] ACTIVATED! 1.65x hazard damage & 1.6x ALL Bolt rewards!",
			Color3.fromRGB(255, 105, 65)
		)
	end
	return true
end

function CartBuilderService.SetNitroState(player: Player, active: boolean)
	local now = os.clock()
	if lastNitroReqClock[player] and (now - lastNitroReqClock[player]) < 0.04 then
		return
	end
	lastNitroReqClock[player] = now

	local st = activeCarts[player]
	if not st or st.Finished1000M or st.NitroActive == active then
		return
	end
	if active and st.Seat.Occupant == nil then
		return
	end
	if active and #st.ThrusterParts == 0 then
		if not lastNitroAlertClock[player] or (now - lastNitroAlertClock[player]) >= 0.8 then
			lastNitroAlertClock[player] = now
			Localization.SendBanner(
				RemotesInit.GetEvent("GameBannerAlert"),
				player,
				"Xe này chưa gắn [Ống Phóng Nitro]! Mở Bảng Vẽ [B] chọn cọ Đỏ gắn thêm đuôi tên lửa nhé!",
				"No [Nitro Thruster] attached! Open Draw Board [B] and add red Nitro blocks!",
				Color3.fromRGB(255, 175, 80)
			)
		end
		return
	end
	st.NitroActive = active
end

function CartBuilderService.FlipActiveCart(player: Player): (boolean, string)
	local lang = Localization.GetPlayerLang(player)
	local st = activeCarts[player]
	if not st or not st.Seat.Parent then
		return false, Localization.Pick(lang, "Bạn chưa xuất xưởng xe nào để dựng thẳng!", "Launch a cart first before flipping!")
	end
	if st.Seat.Occupant == nil then
		return false, Localization.Pick(lang, "Hãy ngồi lên ghế lái để dùng nút Lật Xe [G]!", "Sit in the driver seat to use Flip Cart [G]!")
	end
	if st.Finished1000M then
		return false, Localization.Pick(lang, "Xe của bạn đã cán đích 1,000M rồi!", "Your cart already finished 1,000M!")
	end
	local now = os.clock()
	local remain = GameConfig.FLIP_COOLDOWN_SEC - (now - st.LastFlipClock)
	if remain > 0.05 then
		return false, Localization.Pick(
			lang,
			string.format("Lật Xe đang hồi chiêu! Thử lại sau %.1fs.", remain),
			string.format("Flip Cart on cooldown! Ready in %.1fs.", remain)
		)
	end
	local pos = st.Seat.Position
	local curVel = st.Seat.AssemblyLinearVelocity
	if pos.Y < -1.5 or pos.Z > (GameConfig.TRACK_START_Z + 65) then
		return false, Localization.Pick(lang, "Xe đã rơi khỏi mặt đường, không thể dựng thẳng!", "Cart already fell off the track — cannot flip!")
	end
	if pos.Y > 48 or math.abs(curVel.Y) > 14 then
		return false, Localization.Pick(lang, "Xe đang bay/rơi trên không, hãy đợi chạm đường rồi dựng thẳng!", "Cart is airborne — wait until grounded to flip!")
	end

	-- Giữ nguyên tuyệt đối X và Z, chỉ nâng nhẹ +4.2 studs & hướng thẳng -Z (chống lợi dụng nhảy vượt quãng đường!)
	local safePos = Vector3.new(pos.X, pos.Y + GameConfig.VEHICLE.FlipLiftStuds, pos.Z)
	st.LastFlipClock = now
	st.WarpGraceUntil = now + 0.65
	st.LastValidatedPos = safePos
	st.Model:PivotTo(CFrame.new(safePos))
	for _, desc in ipairs(st.Model:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.AssemblyAngularVelocity = Vector3.zero
		end
	end
	st.Seat.AssemblyLinearVelocity = Vector3.new(0, 4, math.clamp(curVel.Z, -GameConfig.VEHICLE.FlipMaxForwardSpeed, 0))
	local buildSnd = st.Seat:FindFirstChild("WeldBuildSound")
	if buildSnd and buildSnd:IsA("Sound") then
		buildSnd.PlaybackSpeed = 1.35
		buildSnd:Play()
	end
	return true, Localization.Pick(lang, "Đã dựng thẳng xe! (Hồi chiêu 5s)", "Cart flipped upright! (5s cooldown)")
end

function CartBuilderService.TriggerSpringJump(player: Player): (boolean, string)
	local lang = Localization.GetPlayerLang(player)
	local st = activeCarts[player]
	if not st or not st.Seat.Parent then
		return false, Localization.Pick(lang, "Bạn chưa xuất xưởng xe nào!", "Launch a cart first!")
	end
	if st.Seat.Occupant == nil then
		return false, Localization.Pick(lang, "Hãy ngồi lên ghế lái để kích hoạt Lò Xo Nhảy [E]!", "Sit in the driver seat to trigger Spring Jump [E]!")
	end
	if st.Finished1000M then
		return false, Localization.Pick(lang, "Xe của bạn đã cán đích 1,000M rồi!", "Your cart already finished 1,000M!")
	end

	local intactSprings = 0
	for _, spr in ipairs(st.SpringParts) do
		if spr.Parent == st.Model and spr:GetAttribute("IsBreakableBlock") == true then
			intactSprings += 1
		end
	end
	if intactSprings <= 0 then
		return false, Localization.Pick(
			lang,
			"Xe không có Khối Lò Xo Nhảy [⬆] còn nguyên! Vẽ thêm cọ 8 trong Bảng Vẽ [B]!",
			"No intact Spring Blocks [⬆]! Add Brush #8 in Draw Board [B]!"
		)
	end

	local now = os.clock()
	local remain = GameConfig.VEHICLE.SpringJumpCooldownSec - (now - st.LastSpringJumpClock)
	if remain > 0.05 then
		return false, Localization.Pick(
			lang,
			string.format("Lò Xo đang nạp nén! Thử lại sau %.1fs.", remain),
			string.format("Springs recharging! Ready in %.1fs.", remain)
		)
	end

	local pos = st.Seat.Position
	local curVel = st.Seat.AssemblyLinearVelocity
	if pos.Y < -1.5 or pos.Y > 44 or math.abs(curVel.Y) > 12 then
		return false, Localization.Pick(lang, "Chạm mặt đường để nạp lại Lò Xo Nhảy!", "Land on the track to recharge Spring Jump!")
	end

	local upVel = math.min(60, GameConfig.VEHICLE.SpringBaseUpVelocity + intactSprings * GameConfig.VEHICLE.SpringExtraUpPerBlock)
	local finalUp = math.min(62, math.max(curVel.Y, 0) * 0.2 + upVel)
	local nextZ = math.max(-GameConfig.VEHICLE.SpringMaxSpeedZ, math.min(curVel.Z, -20) - GameConfig.VEHICLE.SpringForwardBoost)

	st.LastSpringJumpClock = now
	st.WarpGraceUntil = math.max(st.WarpGraceUntil, now + 0.35)
	st.Seat.AssemblyLinearVelocity = Vector3.new(curVel.X * 0.85, finalUp, nextZ)

	local snd = st.Seat:FindFirstChild("SpringJumpSound")
	if snd and snd:IsA("Sound") then
		snd:Play()
	end
	for _, spr in ipairs(st.SpringParts) do
		if spr.Parent == st.Model and spr:GetAttribute("IsBreakableBlock") == true then
			local fx = spr:FindFirstChild("SpringBurstFX")
			if fx and fx:IsA("ParticleEmitter") then
				fx:Emit(14)
			end
		end
	end
	return true, ""
end

function CartBuilderService.CanUseRocketWarp(player: Player): boolean
	local st = activeCarts[player]
	if not st or not st.Seat.Parent or st.Finished1000M then
		return false
	end
	return st.MaxMetersThisRun < (GameConfig.TARGET_DISTANCE_M - 30)
end

function CartBuilderService.RefillAndHealActiveCart(player: Player): boolean
	local st = activeCarts[player]
	if not st or not st.Model.Parent or st.Finished1000M then
		return false
	end
	st.NitroFuel = GameConfig.VEHICLE.MaxNitroFuel
	local matKey = DataManager.GetMaterialTierForPlayer(player)
	local matSpec = GameConfig.MATERIALS[matKey] or GameConfig.MATERIALS.Wood
	for _, child in ipairs(st.Model:GetChildren()) do
		if child:IsA("BasePart") and child:GetAttribute("IsBreakableBlock") == true then
			local targetHp = if child:GetAttribute("IsBumperBlock") == true
				then math.floor(matSpec.BlockHealth * GameConfig.VEHICLE.BumperHpMultiplier)
				else matSpec.BlockHealth
			child:SetAttribute("BlockHP", targetHp)
			child:SetAttribute("MaxBlockHP", targetHp)
			updateBlockDamageVisual(child, targetHp)
		end
	end
	if st.Seat.Parent then
		emitRepairFlash(st.Seat.Position)
		local weldSnd = st.Seat:FindFirstChild("WeldBuildSound") :: Sound?
		if weldSnd then
			weldSnd.PlaybackSpeed = 1.0
			weldSnd:Play()
		end
	end
	return true
end

function CartBuilderService.RocketWarpForward(player: Player): boolean
	local st = activeCarts[player]
	if not st or not st.Seat.Parent or st.Finished1000M then
		return false
	end
	local curPos = st.Seat.Position
	local targetZ = math.max(-2980, curPos.Z - 150 * GameConfig.STUDS_PER_METER)
	-- Tránh thả xe đúng khe vực Cầu Gãy Khu 2 (-778..-800, -978..-1000, -1178..-1200): đẩy sang hẳn đầu nhịp cầu kế tiếp!
	if targetZ < -772 and targetZ > -806 then
		targetZ = -812
	elseif targetZ < -972 and targetZ > -1006 then
		targetZ = -1012
	elseif targetZ < -1172 and targetZ > -1206 then
		targetZ = -1212
	end
	local targetY = math.clamp(math.max(10, curPos.Y + 8), 10, 32)
	local targetPos = Vector3.new(0, targetY, targetZ)
	st.WarpGraceUntil = os.clock() + 1.5
	st.UsedRocketWarp = true
	st.LastValidatedPos = targetPos
	st.Model:PivotTo(CFrame.new(targetPos))
	st.Seat.AssemblyLinearVelocity = Vector3.new(0, 4, -85)
	return true
end

function CartBuilderService.GetActiveCart(player: Player): ActiveCartState?
	return activeCarts[player]
end

function CartBuilderService.GetBayOriginForPlayer(player: Player): Vector3
	return getOrAssignBayPos(player)
end

function CartBuilderService.SetActiveTrackEvent(eventId: string?, durationSec: number?)
	if eventId and durationSec and durationSec > 0 then
		activeTrackEventId = eventId
		activeTrackEventEndsAt = os.clock() + durationSec
	else
		activeTrackEventId = nil
		activeTrackEventEndsAt = 0
	end
end

function CartBuilderService.GetActiveTrackEventInfo(): (string?, number)
	if activeTrackEventId and os.clock() < activeTrackEventEndsAt then
		return activeTrackEventId, math.max(0, math.ceil(activeTrackEventEndsAt - os.clock()))
	end
	activeTrackEventId = nil
	activeTrackEventEndsAt = 0
	return nil, 0
end

function CartBuilderService.RefreshActiveCartFlameSkin(player: Player)
	local st = activeCarts[player]
	if not st or not st.Model.Parent then
		return
	end
	local skinId = DataManager.GetEquippedFlameSkin(player)
	local skinSpec = GameConfig.FLAME_SKINS[skinId] or GameConfig.FLAME_SKINS.ClassicOrange
	local seq = ColorSequence.new(skinSpec.ColorStart, skinSpec.ColorEnd)
	for _, thr in ipairs(st.ThrusterParts) do
		local em = thr:FindFirstChild("NitroFlame") :: ParticleEmitter?
		if em then
			em.Color = seq
		end
		local noz = thr:FindFirstChild("ThrusterNozzle") :: BasePart?
		if noz then
			noz.Color = skinSpec.ColorStart
		end
	end
end

function CartBuilderService.RefreshActiveCartPaintTheme(player: Player)
	local st = activeCarts[player]
	if not st or not st.Model.Parent then
		return
	end
	local matKey = DataManager.GetMaterialTierForPlayer(player)
	local matSpec = GameConfig.MATERIALS[matKey] or GameConfig.MATERIALS.Wood
	local frameColor = resolveFrameBaseColor(player, matSpec)
	local spine = st.Model:FindFirstChild("StructuralSpine") :: BasePart?
	if spine then
		spine.Color = frameColor
	end
	for _, child in ipairs(st.Model:GetChildren()) do
		if child:IsA("BasePart") and child:GetAttribute("IsFrameBlock") == true and child:GetAttribute("IsBreakableBlock") == true then
			child:SetAttribute("BaseColor", frameColor)
			local curHp = tonumber(child:GetAttribute("BlockHP")) or matSpec.BlockHealth
			updateBlockDamageVisual(child, curHp)
		end
	end
end

function CartBuilderService.StepAll(dt: number)
	local canyonWorld = Workspace:FindFirstChild("CanyonWorld") :: Folder?
	local hazardsFolder = if canyonWorld then canyonWorld:FindFirstChild("TrackHazards") else nil
	local boostsFolder = if canyonWorld then canyonWorld:FindFirstChild("BoostStrips") else nil
	local ringsFolder = if canyonWorld then canyonWorld:FindFirstChild("SkyBoltRings") else nil
	local airGatesFolder = if canyonWorld then canyonWorld:FindFirstChild("AirBoostGates") else nil
	local now = os.clock()
	local liveEventId = if activeTrackEventId and now < activeTrackEventEndsAt then activeTrackEventId else nil
	if activeTrackEventId and now >= activeTrackEventEndsAt then
		activeTrackEventId = nil
		activeTrackEventEndsAt = 0
	end

	if hazardsFolder then
		for _, hz in ipairs(hazardsFolder:GetChildren()) do
			if hz:IsA("BasePart") and hz:GetAttribute("IsSpinner") == true then
				hz.CFrame = CFrame.new(hz.Position) * CFrame.Angles(0, now * 2.8, 0)
			end
		end
	end

	for player, st in pairs(activeCarts) do
		if not st.Model.Parent or not st.Seat.Parent then
			CartBuilderService.DestroyCartOnly(player)
			continue
		end

		local seat = st.Seat
		local prof = DataManager.GetProfile(player)

		-- 1. Rơi xuống vực sâu dưới cầu gãy -> Tự động thu hồi trả thưởng Ốc Vít Vàng!
		if seat.Position.Y < GameConfig.VOID_FALL_Y then
			local fallReason = if st.Finished1000M then "Chinh phục 1000M:" else "Rơi xuống vực cầu gãy!"
			CartBuilderService.RecallAndRewardPlayer(player, fallReason)
			continue
		end

		-- 1b. Xe đã cán đích 1,000M: ngắt Nitro & phanh êm ăn mừng trên Đài Vinh Quang!
		if st.Finished1000M then
			st.NitroActive = false
			st.IsDrafting = false
			st.NitroForce.Force = Vector3.zero
			st.LiftForce.Force = Vector3.zero
			st.SteerForce.Force = Vector3.zero
			st.SlipstreamForce.Force = Vector3.zero
			for _, hinge in ipairs(st.WheelHinges) do
				if hinge.Parent then
					hinge.AngularVelocity = 0
				end
			end
			for _, thr in ipairs(st.ThrusterParts) do
				local em = thr:FindFirstChild("NitroFlame") :: ParticleEmitter?
				if em then
					em.Enabled = false
				end
			end
			local nSndFinish = seat:FindFirstChild("NitroSound") :: Sound?
			if nSndFinish and nSndFinish.IsPlaying then
				nSndFinish:Stop()
			end
			if st.IceSkidEmitter then
				st.IceSkidEmitter.Enabled = false
			end
			if st.WheelDustEmitter then
				st.WheelDustEmitter.Enabled = false
			end
			if st.SlipstreamEmitter then
				st.SlipstreamEmitter.Enabled = false
			end
			local finishVel = seat.AssemblyLinearVelocity
			local damp = math.clamp(1 - dt * 3.2, 0.72, 0.98)
			seat.AssemblyLinearVelocity = Vector3.new(finishVel.X * damp, finishVel.Y, finishVel.Z * damp)
			continue
		end

		-- 2. Kiểm tra chống hack dịch chuyển tức thời trên Server (Anti-Speedhack / Teleport Guard, giữ đúng làn X/Y!)
		local forwardAdvance = st.LastValidatedPos.Z - seat.Position.Z
		local maxAllowedStep = GameConfig.MAX_LEGAL_STUDS_PER_SEC * math.max(dt, 0.016) + 22
		if now > st.WarpGraceUntil and forwardAdvance > maxAllowedStep then
			-- Kéo xe gian lận lùi về đúng vị trí hợp lệ cuối cùng (không làm rơi khỏi cầu băng nếu giật mạng)!
			local safeX = math.clamp(st.LastValidatedPos.X, -23.5, 23.5)
			local safeY = math.max(3, st.LastValidatedPos.Y)
			st.Model:PivotTo(CFrame.new(safeX, safeY, st.LastValidatedPos.Z))
			seat.AssemblyLinearVelocity = Vector3.zero
			continue
		end
		st.LastValidatedPos = seat.Position

		-- 3. Điều khiển mô-tơ bánh xe tiến/lùi & lực lái ngang an toàn (ngắt ga/Nitro khi không có người ngồi lái!)
		local hasDriver = (seat.Occupant ~= nil)
		if not hasDriver then
			st.NitroActive = false
		end
		local throttle = seat.ThrottleFloat
		local steer = if hasDriver then seat.SteerFloat else 0
		local maxWheelSpd = if prof and prof.HasMonsterWheels
			then GameConfig.VEHICLE.MonsterWheelAngularSpeed
			else GameConfig.VEHICLE.WheelAngularSpeed

		local effectiveThrottle = if not hasDriver
			then 0
			elseif math.abs(throttle) > 0.05 then throttle
			elseif seat.Position.Z < 5 then 0.65
			else 0
		for _, hinge in ipairs(st.WheelHinges) do
			if hinge.Parent then
				hinge.AngularVelocity = -effectiveThrottle * maxWheelSpd
			end
		end

		local curVel = seat.AssemblyLinearVelocity
		if math.abs(steer) > 0.05 and curVel.Magnitude > 4 then
			local pushingIntoLeftWall = (seat.Position.X <= -24.5 and steer < 0)
			local pushingIntoRightWall = (seat.Position.X >= 24.5 and steer > 0)
			local overMaxLatSpeed = (steer > 0 and curVel.X >= GameConfig.VEHICLE.MaxSteerSpeedX)
				or (steer < 0 and curVel.X <= -GameConfig.VEHICLE.MaxSteerSpeedX)

			if not pushingIntoLeftWall and not pushingIntoRightWall and not overMaxLatSpeed then
				st.SteerForce.Force = Vector3.new(steer * seat.AssemblyMass * GameConfig.VEHICLE.SteerLateralForcePerMass, 0, 0)
			else
				st.SteerForce.Force = Vector3.zero
			end
		else
			st.SteerForce.Force = Vector3.new(-curVel.X * seat.AssemblyMass * 1.6, 0, 0)
		end

		-- 4. Đệm Tăng Tốc Neon (Cầu Gãy Khu 2 & Đường Tắt Hẻm Núi Băng Giá Khu 3, hỗ trợ cả xe đặt ghế hàng cao 5..7!)
		if boostsFolder then
			for _, pad in ipairs(boostsFolder:GetChildren()) do
				if pad:IsA("BasePart") then
					local dz = math.abs(seat.Position.Z - pad.Position.Z)
					local dx = math.abs(seat.Position.X - pad.Position.X)
					local relY = seat.Position.Y - pad.Position.Y
					if dz <= (pad.Size.Z * 0.5 + 2.5) and dx <= (pad.Size.X * 0.5 + 2.0) and relY >= -1.5 and relY <= 14.5 then
						local targetSpd = tonumber(pad:GetAttribute("BoostTargetSpeed")) or 84
						if -curVel.Z < targetSpd then
							local boostedVel = Vector3.new(curVel.X, math.max(curVel.Y, 2), -targetSpd)
							seat.AssemblyLinearVelocity = boostedVel
							curVel = boostedVel
						end
						if (now - st.LastBoostFxClock) >= 0.8 then
							st.LastBoostFxClock = now
							emitBoostWave(seat.Position)
						end
						break
					end
				end
			end
		end

		-- 4b. Hút Gió Đua Nhóm (Slipstream Drafting): bám đuôi 8..38 studs sau xe khác cùng lao dốc -> đẩy tiến mượt & sạc Nitro x1.4!
		local isDraftingNow = false
		if hasDriver and (-curVel.Z) >= GameConfig.VEHICLE.SlipstreamMinSpeed then
			local myPos = seat.Position
			for otherPlr, otherSt in pairs(activeCarts) do
				if otherPlr ~= player and not otherSt.Finished1000M and otherSt.Seat.Parent and otherSt.Seat.Occupant ~= nil then
					local otherPos = otherSt.Seat.Position
					local dzAhead = myPos.Z - otherPos.Z
					if dzAhead >= GameConfig.VEHICLE.SlipstreamMinBehindStuds
						and dzAhead <= GameConfig.VEHICLE.SlipstreamMaxBehindStuds
						and math.abs(myPos.X - otherPos.X) <= GameConfig.VEHICLE.SlipstreamMaxLateralStuds
						and math.abs(myPos.Y - otherPos.Y) <= 8.0
						and (-otherSt.Seat.AssemblyLinearVelocity.Z) >= GameConfig.VEHICLE.SlipstreamMinSpeed
					then
						isDraftingNow = true
						break
					end
				end
			end
		end
		st.IsDrafting = isDraftingNow
		if isDraftingNow and (-curVel.Z) < GameConfig.VEHICLE.SlipstreamMaxSpeedZ then
			st.SlipstreamForce.Force = Vector3.new(0, 0, -seat.AssemblyMass * GameConfig.VEHICLE.SlipstreamBoostAccel)
		else
			st.SlipstreamForce.Force = Vector3.zero
		end
		if st.SlipstreamEmitter and st.SlipstreamEmitter.Enabled ~= isDraftingNow then
			st.SlipstreamEmitter.Enabled = isDraftingNow
		end

		-- 5. Đốt hoặc Sạc lại nhiên liệu phản lực Nitro [F] (hỗ trợ Sự Kiện Toàn Phòng OverchargeNitro, TailwindBoost & Hút Gió!)
		local burningNitro = st.NitroActive and (#st.ThrusterParts > 0) and (st.NitroFuel > 1)
		if burningNitro then
			local odBurnMult = if st.IsOverdrive then GameConfig.OVERDRIVE.NitroBurnMultiplier else 1.0
			st.NitroFuel = math.max(0, st.NitroFuel - GameConfig.VEHICLE.NitroBurnPerSec * odBurnMult * dt)
			if st.NitroFuel <= 0 then
				st.NitroActive = false
			end
			local turboMult = if prof and prof.HasTurboNitro then GameConfig.VEHICLE.TurboForceMultiplier else 1.0
			local eventThrustMult = if liveEventId == "OverchargeNitro" then 1.25 else 1.0
			local totalThrust = #st.ThrusterParts * GameConfig.VEHICLE.NitroForcePerThruster * turboMult * eventThrustMult
			st.NitroForce.Force = Vector3.new(0, totalThrust * 0.14, -totalThrust)
		else
			local eventRechargeMult = if liveEventId == "TailwindBoost" then 1.5 else 1.0
			local draftRechargeMult = if isDraftingNow then GameConfig.VEHICLE.SlipstreamNitroRechargeMult else 1.0
			st.NitroFuel = math.min(
				GameConfig.VEHICLE.MaxNitroFuel,
				st.NitroFuel + GameConfig.VEHICLE.NitroRechargePerSec * eventRechargeMult * draftRechargeMult * dt
			)
			st.NitroForce.Force = Vector3.zero
		end

		for _, thr in ipairs(st.ThrusterParts) do
			local em = thr:FindFirstChild("NitroFlame") :: ParticleEmitter?
			if em then
				em.Enabled = burningNitro
			end
		end
		local nSnd = seat:FindFirstChild("NitroSound") :: Sound?
		if nSnd then
			if burningNitro and not nSnd.IsPlaying then
				nSnd:Play()
			elseif not burningNitro and nSnd.IsPlaying then
				nSnd:Stop()
			end
		end

		-- 5a. Tia tinh thể băng trên Cầu Băng Khu 3 & Bụi/Tàn Lửa Bánh Xe thích ứng 5 Quần Xã!
		local posNow = seat.Position
		local wheelGroundY = posNow.Y - st.SeatHeightOffset
		local onIceDeck = (posNow.X >= 12.0)
			and (posNow.Z <= -1215.0 and posNow.Z >= -1735.0)
			and (wheelGroundY >= 7.5 and wheelGroundY <= 13.5)
			and (curVel.Magnitude > 30.0)
		if st.IceSkidEmitter and st.IceSkidEmitter.Enabled ~= onIceDeck then
			st.IceSkidEmitter.Enabled = onIceDeck
		end
		if st.WheelDustEmitter then
			local roadApproxY = if posNow.Z > -120.7 then math.clamp((posNow.Z + 120.7) / 125.7 * 18.0, 0, 18.0) else 0.0
			local overBridgeGap = (posNow.Z < -778 and posNow.Z > -800)
				or (posNow.Z < -978 and posNow.Z > -1000)
				or (posNow.Z < -1178 and posNow.Z > -1200)
			local rollingOnRoad = (not onIceDeck)
				and (not overBridgeGap)
				and (posNow.Z < 5.0)
				and (curVel.Magnitude > 22.0)
				and (math.abs(curVel.Y) < 9.0)
				and (math.abs(wheelGroundY - roadApproxY) <= 3.6)
			if rollingOnRoad then
				local liveM = math.clamp((st.StartZ - posNow.Z) / GameConfig.STUDS_PER_METER, 0, GameConfig.TARGET_DISTANCE_M)
				local bIdx = math.clamp(math.floor(liveM / 200) + 1, 1, #BIOME_WHEEL_DUST_STYLES)
				if bIdx ~= st.LastDustBiomeIdx then
					st.LastDustBiomeIdx = bIdx
					local dStyle = BIOME_WHEEL_DUST_STYLES[bIdx]
					st.WheelDustEmitter.Color = ColorSequence.new(dStyle.C1, dStyle.C2)
					st.WheelDustEmitter.LightEmission = dStyle.Glow
				end
			end
			if st.WheelDustEmitter.Enabled ~= rollingOnRoad then
				st.WheelDustEmitter.Enabled = rollingOnRoad
			end
		end

		-- 5b. Lực nâng khí động học cho Cánh Lượn (GliderWing): giảm tốc độ rơi tự do tối đa 45% khi lượn tiến nhanh, có trần độ cao!
		local intactWingUnits = 0
		for _, wing in ipairs(st.GliderWingParts) do
			if wing.Parent == st.Model and wing:GetAttribute("IsBreakableBlock") == true then
				intactWingUnits += 0.5
			end
		end
		if intactWingUnits > 0
			and curVel.Y < GameConfig.VEHICLE.GliderMinFallVelY
			and (-curVel.Z) > GameConfig.VEHICLE.GliderMinForwardSpeed
			and seat.Position.Y < GameConfig.VEHICLE.GliderMaxAltitudeY
		then
			local speedFactor = math.clamp(((-curVel.Z) - GameConfig.VEHICLE.GliderMinForwardSpeed) / 40, 0.55, 1.0)
			local altFactor = math.clamp((GameConfig.VEHICLE.GliderMaxAltitudeY - seat.Position.Y) / 20, 0, 1)
			local eventLiftMult = if liveEventId == "TailwindBoost" then 1.2 else 1.0
			local liftCap = math.min(0.54, GameConfig.VEHICLE.GliderMaxLiftRatio * eventLiftMult)
			local liftRatio = math.clamp(
				intactWingUnits * GameConfig.VEHICLE.GliderLiftPerWingRatio * speedFactor * altFactor * eventLiftMult,
				0,
				liftCap
			)
			st.LiftForce.Force = Vector3.new(0, seat.AssemblyMass * Workspace.Gravity * liftRatio, 0)
		else
			st.LiftForce.Force = Vector3.zero
		end

		-- 6. Kiểm tra va đập Đá Hộc / Trục Nghiền / Dung Nham / Tinh Thể Băng (Bán kính động chống lọt rìa rộng!)
		if hazardsFolder then
			for idxHz, hz in ipairs(hazardsFolder:GetChildren()) do
				if hz:IsA("BasePart") then
					local maxReach = hz.Size.Magnitude * 0.5 + 14
					if (hz.Position - seat.Position).Magnitude <= maxReach then
						local dmg = tonumber(hz:GetAttribute("HazardDamage")) or 30
						for _, part in ipairs(st.Model:GetChildren()) do
							if part:IsA("BasePart") and part:GetAttribute("IsBreakableBlock") == true then
								local blkId = tostring(part:GetAttribute("BlockId") or part.Name)
								local cdKey = blkId .. "_" .. tostring(idxHz)
								local lastHit = st.BlockHazardHitClocks[cdKey] or 0

								if (now - lastHit) >= GameConfig.VEHICLE.HazardBlockCooldownSec then
									local localPos = hz.CFrame:PointToObjectSpace(part.Position)
									local half = hz.Size * 0.5 + part.Size * 0.5
									if math.abs(localPos.X) <= half.X and math.abs(localPos.Y) <= half.Y and math.abs(localPos.Z) <= half.Z then
										st.BlockHazardHitClocks[cdKey] = now
										local isBumper = (part:GetAttribute("IsBumperBlock") == true)
										local odDmgMult = if st.IsOverdrive then GameConfig.OVERDRIVE.DamageMultiplier else 1.0
										local rawDmg = dmg * odDmgMult
										local appliedDmg = if isBumper
											then math.max(1, math.floor(rawDmg * (1 - GameConfig.VEHICLE.BumperDamageReduction)))
											else math.max(1, math.floor(rawDmg))
										local hp = (tonumber(part:GetAttribute("BlockHP")) or 45) - appliedDmg
										if hp <= 0 then
											updateBlockDamageVisual(part, 0)
											emitFractureSparks(part.Position, 16)
											part:SetAttribute("IsBreakableBlock", false)
											part.CanCollide = false -- Không bao giờ chèn dưới bánh xe gây lật!
											for _, w in ipairs(part:GetChildren()) do
												if w:IsA("WeldConstraint") then
													w:Destroy()
												end
											end
											part.Parent = Workspace
											part.AssemblyLinearVelocity = Vector3.new(math.random(-26, 26), 30, math.random(12, 32))
											part.AssemblyAngularVelocity = Vector3.new(math.random(-9, 9), math.random(-9, 9), math.random(-9, 9))
											Debris:AddItem(part, 2.2)

											local snap = seat:FindFirstChild("BlockSnapSound") :: Sound?
											if snap then
												snap:Play()
											end
										else
											part:SetAttribute("BlockHP", hp)
											updateBlockDamageVisual(part, hp)
											if isBumper then
												emitFractureSparks(part.Position, 7)
											end
										end
									end
								end
							end
						end
					end
				end
			end
		end

		-- 6b. Kiểm tra bay xuyên / hút Vòng Hào Quang & Kho Báu Băng Giá (SkyBoltRings + Khối Nam Châm mở rộng bán kính!)
		if ringsFolder then
			local intactMagnets = 0
			for _, mag in ipairs(st.MagnetParts) do
				if mag.Parent == st.Model and mag:GetAttribute("IsBreakableBlock") == true then
					intactMagnets += 1
				end
			end
			local magnetExtraRadius = intactMagnets * GameConfig.VEHICLE.MagnetExtraRadiusPerBlock
			local magnetBonusBolts = intactMagnets * GameConfig.VEHICLE.MagnetBonusBoltsPerBlock

			for _, ringObj in ipairs(ringsFolder:GetChildren()) do
				if ringObj:IsA("BasePart") then
					local ringId = tostring(ringObj:GetAttribute("RingId") or ringObj.Name)
					if not st.CollectedSkyRings[ringId] then
						local baseRadius = tonumber(ringObj:GetAttribute("RingRadius")) or GameConfig.SKY_RING_PICKUP_RADIUS
						if (ringObj.Position - seat.Position).Magnitude <= (baseRadius + magnetExtraRadius) then
							st.CollectedSkyRings[ringId] = true
							st.AirComboCount = math.min(GameConfig.AIR_COMBO.MaxMultiplierCount, st.AirComboCount + 1)
							local comboMult = 1 + (st.AirComboCount - 1) * GameConfig.AIR_COMBO.BonusPerStep
							local odMult = if st.IsOverdrive then GameConfig.OVERDRIVE.RewardMultiplier else 1.0
							local baseReward = (tonumber(ringObj:GetAttribute("RingRewardBolts")) or GameConfig.SKY_RING_REWARD_BOLTS) + magnetBonusBolts
							if liveEventId == "DoubleSkyRings" then
								baseReward *= 2
							end
							baseReward = math.floor(baseReward * comboMult * odMult + 0.5)
							local granted = DataManager.AddBolts(player, baseReward)
							st.RingsCollectedCount += 1
							st.BoltsEarnedThisRun += granted
							local totalRingsNow = DataManager.IncrementTotalRings(player)
							if granted > 0 and prof then
								AnalyticsTracker.LogBoltsSource(player, granted, prof.GoldBolts, "Gameplay", ringId)
							end
							DataManager.RequestSavePlayer(player)

							for _, mag in ipairs(st.MagnetParts) do
								if mag.Parent == st.Model and mag:GetAttribute("IsBreakableBlock") == true then
									local pulse = mag:FindFirstChild("MagnetPulse") :: ParticleEmitter?
									if pulse then
										pulse:Emit(12)
									end
								end
							end

							local chime = seat:FindFirstChild("RingChimeSound") :: Sound?
							if chime then
								chime.PlaybackSpeed = GameConfig.AIR_COMBO.MinPitch + (st.AirComboCount - 1) * GameConfig.AIR_COMBO.PitchStep
								chime:Play()
							end

							local comboTag = if st.AirComboCount >= 2 then string.format(" [COMBO x%d!]", st.AirComboCount) else ""
							local magnetTagVi = if intactMagnets > 0 then " [NAM CHÂM!]" else ""
							local magnetTagEn = if intactMagnets > 0 then " [MAGNET!]" else ""
							local eventTagVi = if liveEventId == "DoubleSkyRings" then " [x2 SỰ KIỆN!]" else ""
							local eventTagEn = if liveEventId == "DoubleSkyRings" then " [x2 EVENT!]" else ""
							local odTag = if st.IsOverdrive then " [x1.6 OD!]" else ""
							local bannerRemote = RemotesInit.GetEvent("GameBannerAlert")
							Localization.SendBanner(
								bannerRemote,
								player,
								string.format("VÒNG THƯỞNG%s%s%s%s! Nhận ngay +%d Ốc Vít Vàng!", comboTag, magnetTagVi, eventTagVi, odTag, granted),
								string.format("SKY RING%s%s%s%s! Earned +%d Gold Bolts!", comboTag, magnetTagEn, eventTagEn, odTag, granted),
								if st.AirComboCount >= 3 then Color3.fromRGB(115, 255, 225) else Color3.fromRGB(255, 225, 65)
							)
							local ringQuest = GameConfig.DAILY_QUESTS.CollectRings2
							if ringQuest and DataManager.AdvanceDailyQuest(player, ringQuest.Id, 1, ringQuest.Target, false) then
								Localization.SendBanner(
									bannerRemote,
									player,
									string.format("HOÀN THÀNH NHIỆM VỤ NGÀY: [%s]! Mở Nâng Cấp nhận +%d Ốc Vít!", Localization.GetDailyQuestTitle(ringQuest.Id, "vi"), ringQuest.RewardBolts),
									string.format("DAILY QUEST COMPLETE: [%s]! Open UPGRADES for +%d Bolts!", Localization.GetDailyQuestTitle(ringQuest.Id, "en"), ringQuest.RewardBolts),
									Color3.fromRGB(115, 250, 165)
								)
							end
							if totalRingsNow == 10 then
								local ringAch = GameConfig.ACHIEVEMENTS.RingCollector10
								if ringAch then
									Localization.SendBanner(
										bannerRemote,
										player,
										string.format("ĐẠT THÀNH TỰU [%s]! Mở Nâng Cấp nhận +%d Ốc Vít!", Localization.GetAchievementTitle(ringAch.Id, "vi"), ringAch.RewardBolts),
										string.format("ACHIEVEMENT UNLOCKED [%s]! Open UPGRADES for +%d Bolts!", Localization.GetAchievementTitle(ringAch.Id, "en"), ringAch.RewardBolts),
										Color3.fromRGB(255, 225, 75)
									)
								end
							end
						end
					end
				end
			end
		end

		-- 6c. Cổng Đẩy Không Trung Khu 4 (AirBoostGates): xuyên cổng nhận đẩy bay qua dung nham + hồi +35% Nitro + +20 Ốc Vít!
		if airGatesFolder and hasDriver then
			local intactMagnetsGate = 0
			for _, mag in ipairs(st.MagnetParts) do
				if mag.Parent == st.Model and mag:GetAttribute("IsBreakableBlock") == true then
					intactMagnetsGate += 1
				end
			end
			local gateExtraRadius = intactMagnetsGate * (GameConfig.VEHICLE.MagnetExtraRadiusPerBlock * 0.5)
			for _, gateObj in ipairs(airGatesFolder:GetChildren()) do
				if gateObj:IsA("BasePart") then
					local gateId = tostring(gateObj:GetAttribute("GateId") or gateObj.Name)
					if not st.TriggeredAirGates[gateId] then
						local gateRadius = tonumber(gateObj:GetAttribute("GateRadius")) or GameConfig.AIR_BOOST_GATE_RADIUS
						if (gateObj.Position - seat.Position).Magnitude <= (gateRadius + gateExtraRadius) then
							st.TriggeredAirGates[gateId] = true
							st.AirComboCount = math.min(GameConfig.AIR_COMBO.MaxMultiplierCount, st.AirComboCount + 1)
							local comboMultGate = 1 + (st.AirComboCount - 1) * GameConfig.AIR_COMBO.BonusPerStep
							local odMultGate = if st.IsOverdrive then GameConfig.OVERDRIVE.RewardMultiplier else 1.0
							local boostedZ = -math.max(-curVel.Z, GameConfig.VEHICLE.AirGateForwardSpeed)
							local boostedY = math.max(curVel.Y, GameConfig.VEHICLE.AirGateUpwardVelocity)
							local airVel = Vector3.new(curVel.X, boostedY, boostedZ)
							seat.AssemblyLinearVelocity = airVel
							curVel = airVel
							st.NitroFuel = math.min(GameConfig.VEHICLE.MaxNitroFuel, st.NitroFuel + GameConfig.VEHICLE.AirGateNitroRefill)
							emitBoostWave(seat.Position)

							local baseGateBolts = tonumber(gateObj:GetAttribute("GateRewardBolts")) or GameConfig.AIR_BOOST_GATE_REWARD_BOLTS
							if liveEventId == "DoubleSkyRings" then
								baseGateBolts *= 2
							end
							baseGateBolts = math.floor(baseGateBolts * comboMultGate * odMultGate + 0.5)
							local granted = DataManager.AddBolts(player, baseGateBolts)
							st.BoltsEarnedThisRun += granted
							if granted > 0 and prof then
								AnalyticsTracker.LogBoltsSource(player, granted, prof.GoldBolts, "Gameplay", gateId)
							end
							DataManager.RequestSavePlayer(player)

							local chime = seat:FindFirstChild("RingChimeSound") :: Sound?
							if chime then
								chime.PlaybackSpeed = GameConfig.AIR_COMBO.MinPitch + (st.AirComboCount - 1) * GameConfig.AIR_COMBO.PitchStep
								chime:Play()
							end
							local comboGateTag = if st.AirComboCount >= 2 then string.format(" [COMBO x%d!]", st.AirComboCount) else ""
							Localization.SendBanner(
								RemotesInit.GetEvent("GameBannerAlert"),
								player,
								string.format("CỔNG BAY KHÔNG TRUNG%s! Đẩy siêu tốc, hồi +35%% Nitro & +%d Ốc Vít!", comboGateTag, granted),
								string.format("AIR BOOST GATE%s! Super boost, +35%% Nitro & +%d Gold Bolts!", comboGateTag, granted),
								Color3.fromRGB(95, 255, 205)
							)
						end
					end
				end
			end
		end

		-- 7. Cập nhật số Mét đi được, Phễu 200M, Thử Thách Tuần UTC & Cán đích 1,000M!
		local curMeters = math.clamp((st.StartZ - seat.Position.Z) / GameConfig.STUDS_PER_METER, 0, GameConfig.TARGET_DISTANCE_M)
		if curMeters > st.MaxMetersThisRun then
			st.MaxMetersThisRun = curMeters
		end
		local activeWeekly = GameConfig.GetActiveWeeklyChallenge(math.floor(os.time() / (7 * 86400)))
		local weeklyCandidate = computeWeeklyChallengeValue(
			activeWeekly.Id,
			curMeters,
			st.RingsCollectedCount,
			st.TotalBlueprintCells,
			st.UsedRocketWarp
		)
		local weeklyStep = if activeWeekly.Id == "RingHunter3InOneRun" then 1 else 25
		if weeklyCandidate > st.ReportedWeeklyVal and ((weeklyCandidate - st.ReportedWeeklyVal) >= weeklyStep or weeklyCandidate >= activeWeekly.Target) then
			st.ReportedWeeklyVal = weeklyCandidate
			if DataManager.AdvanceWeeklyChallenge(player, weeklyCandidate, activeWeekly.Target) then
				DataManager.RequestSavePlayer(player)
				Localization.SendBanner(
					RemotesInit.GetEvent("GameBannerAlert"),
					player,
					string.format("HOÀN THÀNH THỬ THÁCH TUẦN [%s]! Mở Nâng Cấp nhận +%d Ốc Vít!", Localization.GetWeeklyTitle(activeWeekly.Id, "vi"), activeWeekly.RewardBolts),
					string.format("WEEKLY CHALLENGE DONE [%s]! Open UPGRADES for +%d Bolts!", Localization.GetWeeklyTitle(activeWeekly.Id, "en"), activeWeekly.RewardBolts),
					Color3.fromRGB(115, 245, 255)
				)
			end
		end
		if not st.PassedPersonalBest and st.PersonalBestAtLaunch >= 25 and math.floor(curMeters) > st.PersonalBestAtLaunch then
			st.PassedPersonalBest = true
			local chime = seat:FindFirstChild("RingChimeSound") :: Sound?
			if chime then
				chime.PlaybackSpeed = 1.55
				chime:Play()
			end
			Localization.SendBanner(
				RemotesInit.GetEvent("GameBannerAlert"),
				player,
				string.format("PHÁ KỶ LỤC CÁ NHÂN! Vượt mốc cũ %dM! Giữ vững tay lái tiến về 1000M!", st.PersonalBestAtLaunch),
				string.format("NEW PERSONAL BEST! Passed %dM! Keep pushing to 1,000M!", st.PersonalBestAtLaunch),
				Color3.fromRGB(95, 250, 165)
			)
		end
		if curMeters >= 200 then
			AnalyticsTracker.LogOnboardingStep(player, 3, "ClearedFirst200M")
		end
		if not st.Reported400MQuest and curMeters >= 400 then
			st.Reported400MQuest = true
			local distQuest = GameConfig.DAILY_QUESTS.Reach400M
			if distQuest and DataManager.AdvanceDailyQuest(player, distQuest.Id, math.floor(curMeters), distQuest.Target, true) then
				DataManager.RequestSavePlayer(player)
				Localization.SendBanner(
					RemotesInit.GetEvent("GameBannerAlert"),
					player,
					string.format("HOÀN THÀNH NHIỆM VỤ NGÀY: [%s]! Mở Nâng Cấp nhận +%d Ốc Vít!", Localization.GetDailyQuestTitle(distQuest.Id, "vi"), distQuest.RewardBolts),
					string.format("DAILY QUEST COMPLETE: [%s]! Open UPGRADES for +%d Bolts!", Localization.GetDailyQuestTitle(distQuest.Id, "en"), distQuest.RewardBolts),
					Color3.fromRGB(115, 250, 165)
				)
			end
		end
		if not st.Reported500MBadge and curMeters >= 500 then
			st.Reported500MBadge = true
			BadgeManager.AwardBadge(player, "Reach500M")
		end
		if st.IsOverdrive and not st.ReportedOverdrive500 and curMeters >= 500 then
			st.ReportedOverdrive500 = true
			local prevOd = if prof then prof.BestOverdriveMeters else 0
			DataManager.RecordOverdriveMeters(player, curMeters)
			if prevOd < 500 then
				DataManager.RequestSavePlayer(player)
				local odAch = GameConfig.ACHIEVEMENTS.OverdriveSurvivor
				if odAch then
					Localization.SendBanner(
						RemotesInit.GetEvent("GameBannerAlert"),
						player,
						string.format("ĐẠT THÀNH TỰU [%s]! Mở Nâng Cấp nhận +%d Ốc Vít!", Localization.GetAchievementTitle(odAch.Id, "vi"), odAch.RewardBolts),
						string.format("ACHIEVEMENT UNLOCKED [%s]! Open UPGRADES for +%d Bolts!", Localization.GetAchievementTitle(odAch.Id, "en"), odAch.RewardBolts),
						Color3.fromRGB(255, 130, 75)
					)
				end
			end
		end

		if not st.Finished1000M and curMeters >= (GameConfig.TARGET_DISTANCE_M - 3) then
			st.Finished1000M = true
			st.MaxMetersThisRun = GameConfig.TARGET_DISTANCE_M
			local finishElapsed = math.max(1.0, os.clock() - st.LaunchClock)
			st.FinishElapsedSec = finishElapsed
			local fanfare = Instance.new("Sound")
			fanfare.Name = "FinishFanfareSound"
			fanfare.SoundId = GameConfig.SOUNDS.FinishFanfare
			fanfare.Volume = 0.9
			fanfare.Parent = seat
			fanfare:Play()
			Debris:AddItem(fanfare, 6)
			emitFinishFireworks(seat.Position)

			local jackpotBase = if st.IsOverdrive then math.floor(250 * GameConfig.OVERDRIVE.RewardMultiplier + 0.5) else 250
			local jackpot = DataManager.AddBolts(player, jackpotBase)
			st.BoltsEarnedThisRun += jackpot
			if jackpot > 0 and prof then
				AnalyticsTracker.LogBoltsSource(player, jackpot, prof.GoldBolts, "Gameplay", if st.IsOverdrive then "Finish1000MOverdrive" else "Finish1000MJackpot")
			end
			st.IsNewDistanceRecord = DataManager.RecordRunDistance(player, GameConfig.TARGET_DISTANCE_M)
			BadgeManager.AwardBadge(player, "Reach500M")
			BadgeManager.AwardBadge(player, "Reach1000M")
			if st.IsOverdrive then
				DataManager.RecordOverdriveMeters(player, GameConfig.TARGET_DISTANCE_M)
			end
			if not st.UsedRocketWarp then
				local prevBestFinish = if prof then prof.BestFinishTimeSec else 0
				st.IsNewSpeedrunRecord = DataManager.RecordFinishTime(player, finishElapsed)
				if (st.IsNewSpeedrunRecord and prevBestFinish > 0) or finishElapsed <= 40 then
					BadgeManager.AwardBadge(player, "SpeedDemon")
				end
			end
			CartBuilderService.RefreshEngineerBadge(player)
			DataManager.RequestSavePlayer(player)

			local timeTagVi = if st.UsedRocketWarp
				then string.format(" (%.1fs - Dùng Warp)", finishElapsed)
				elseif st.IsNewSpeedrunRecord then string.format(" [KỶ LỤC SPEEDRUN: %.2fs!]", finishElapsed)
				else string.format(" (%.2fs)", finishElapsed)
			local timeTagEn = if st.UsedRocketWarp
				then string.format(" (%.1fs - Warp)", finishElapsed)
				elseif st.IsNewSpeedrunRecord then string.format(" [NEW SPEEDRUN: %.2fs!]", finishElapsed)
				else string.format(" (%.2fs)", finishElapsed)
			Localization.BroadcastBanner(
				RemotesInit.GetEvent("GameBannerAlert"),
				string.format(
					"KỲ TÍCH! Xe tự vẽ của %s đã chinh phục ĐÀI VINH QUANG 1000M%s! (+%d Ốc Vít Vàng!)",
					player.DisplayName,
					timeTagVi,
					jackpot
				),
				string.format(
					"VICTORY! %s's custom cart conquered the 1,000M PODIUM%s! (+%d Gold Bolts!)",
					player.DisplayName,
					timeTagEn,
					jackpot
				),
				Color3.fromRGB(90, 250, 140)
			)
			task.delay(4.0, function()
				if activeCarts[player] == st then
					CartBuilderService.RecallAndRewardPlayer(player, "Chinh phục 1000M:")
				end
			end)
		end
	end
end

function CartBuilderService.CleanupPlayer(player: Player)
	CartBuilderService.DestroyCartOnly(player)
	assignedBayIndex[player] = nil
	lastSpawnClock[player] = nil
	lastRecallClock[player] = nil
	lastNitroReqClock[player] = nil
	lastNitroAlertClock[player] = nil
end

return CartBuilderService
