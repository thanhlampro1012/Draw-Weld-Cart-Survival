--!strict
-- Hiệu ứng rung tốc độ cao, rung chấn va đập, FOV động, Bóng Ma Kỷ Lục Speedrun cục bộ & chuyển đổi môi trường 5 Quần Xã mượt mà trên Client!

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local RemotesInit = require(Shared:WaitForChild("RemotesInit"))

type GhostSample = {
	T: number,
	Pos: Vector3,
}

local currentSpeed = 0
local prevSpeed = 0
local currentMeters = 0
local lastBlocksIntact = 0
local impactShakeUntil = 0
local boostFlashUntil = 0
local finishFlashUntil = 0
local triggeredFinishFlash = false
local isDrafting = false
local hasActiveCart = false
local activeEventId: string? = nil
local cachedAtmo: Atmosphere? = Lighting:FindFirstChildOfClass("Atmosphere")

-- Hệ thống Bóng Ma Kỷ Lục Speedrun 100% cục bộ (0 độ trễ mạng, 0 tạo mới Instance trong RenderStepped!)
local MAX_GHOST_SAMPLES = 600
local GHOST_SAMPLE_INTERVAL = 0.25
local myCartModelName = "PlayerCart_" .. tostring(localPlayer.UserId)
local cachedMyCartSeat: BasePart? = nil
local runStartClock = 0
local lastSampleClock = 0
local currentRunSamples: { GhostSample } = {}
local bestGhostSamples: { GhostSample } = {}
local bestGhostFinishSec = 0
local ghostSampleCursor = 1
local ghostCurrentZ = GameConfig.TRACK_START_Z
local prevElapsedSnap = 0

local ghostModel = Instance.new("Model")
ghostModel.Name = "PersonalBestGhost"

local ghostBody = Instance.new("Part")
ghostBody.Name = "GhostBody"
ghostBody.Size = Vector3.new(4.4, 1.8, 7.6)
ghostBody.Color = Color3.fromRGB(95, 240, 255)
ghostBody.Material = Enum.Material.ForceField
ghostBody.Transparency = 0.56
ghostBody.Anchored = true
ghostBody.CanCollide = false
ghostBody.CanQuery = false
ghostBody.CanTouch = false
ghostBody.CastShadow = false
ghostBody.CFrame = CFrame.new(0, 22, GameConfig.TRACK_START_Z)
ghostBody.Parent = ghostModel
ghostModel.PrimaryPart = ghostBody

local ghostWheelOffsets = {
	Vector3.new(-2.6, -0.7, -2.5),
	Vector3.new(2.6, -0.7, -2.5),
	Vector3.new(-2.6, -0.7, 2.5),
	Vector3.new(2.6, -0.7, 2.5),
}
for wIdx, wOff in ipairs(ghostWheelOffsets) do
	local gw = Instance.new("Part")
	gw.Name = "GhostWheel_" .. tostring(wIdx)
	gw.Shape = Enum.PartType.Cylinder
	gw.Size = Vector3.new(0.85, 2.6, 2.6)
	gw.Color = Color3.fromRGB(115, 255, 195)
	gw.Material = Enum.Material.ForceField
	gw.Transparency = 0.45
	gw.Anchored = true
	gw.CanCollide = false
	gw.CanQuery = false
	gw.CanTouch = false
	gw.CastShadow = false
	gw.CFrame = ghostBody.CFrame * CFrame.new(wOff)
	gw.Parent = ghostModel
end

local ghostBb = Instance.new("BillboardGui")
ghostBb.Name = "GhostTagGui"
ghostBb.Size = UDim2.fromOffset(190, 38)
ghostBb.StudsOffset = Vector3.new(0, 3.6, 0)
ghostBb.MaxDistance = 260
ghostBb.Parent = ghostBody

local ghostTagLbl = Instance.new("TextLabel")
ghostTagLbl.Size = UDim2.fromScale(1, 1)
ghostTagLbl.BackgroundColor3 = Color3.fromRGB(14, 24, 38)
ghostTagLbl.BackgroundTransparency = 0.22
ghostTagLbl.Font = Enum.Font.GothamBold
ghostTagLbl.TextScaled = true
ghostTagLbl.TextColor3 = Color3.fromRGB(130, 245, 255)
ghostTagLbl.Text = "BÓNG MA KỶ LỤC"
ghostTagLbl.Parent = ghostBb

local function makeSafeGhostCFrame(pos: Vector3, dir: Vector3): CFrame
	local horiz = math.sqrt(dir.X * dir.X + dir.Z * dir.Z)
	if horiz > 0.15 then
		local clampedY = math.clamp(dir.Y, -horiz * 0.65, horiz * 0.65)
		return CFrame.lookAt(pos, pos + Vector3.new(dir.X, clampedY, dir.Z))
	end
	return CFrame.new(pos)
end

local function evaluateGhostPose(elapsedSec: number): CFrame?
	if #bestGhostSamples >= 2 then
		local total = #bestGhostSamples
		if elapsedSec <= bestGhostSamples[1].T then
			local p0 = bestGhostSamples[1].Pos
			local p1 = bestGhostSamples[2].Pos
			return makeSafeGhostCFrame(p0, p1 - p0)
		end
		if elapsedSec >= bestGhostSamples[total].T then
			local lastPos = bestGhostSamples[total].Pos
			local prevPos = bestGhostSamples[total - 1].Pos
			return makeSafeGhostCFrame(lastPos, lastPos - prevPos)
		end
		if ghostSampleCursor < 1 or ghostSampleCursor >= total or bestGhostSamples[ghostSampleCursor].T > elapsedSec then
			ghostSampleCursor = 1
		end
		while ghostSampleCursor < total - 1 and bestGhostSamples[ghostSampleCursor + 1].T < elapsedSec do
			ghostSampleCursor += 1
		end
		local sA = bestGhostSamples[ghostSampleCursor]
		local sB = bestGhostSamples[ghostSampleCursor + 1]
		local span = math.max(0.001, sB.T - sA.T)
		local alpha = math.clamp((elapsedSec - sA.T) / span, 0, 1)
		local pos = sA.Pos:Lerp(sB.Pos, alpha)
		return makeSafeGhostCFrame(pos, sB.Pos - sA.Pos)
	elseif bestGhostFinishSec >= 5 then
		local frac = math.clamp(elapsedSec / bestGhostFinishSec, 0, 1)
		local z = GameConfig.TRACK_START_Z - frac * (GameConfig.TARGET_DISTANCE_M * GameConfig.STUDS_PER_METER)
		local roadY = if z > -120.7 then math.clamp((z + 120.7) / 125.7 * 18.0, 0, 18.0) else 0.0
		return CFrame.new(0, roadY + 3.2, z)
	end
	return nil
end

local speedBloom = Lighting:FindFirstChild("SpeedBloomFX") :: BloomEffect?
if not speedBloom then
	local b = Instance.new("BloomEffect")
	b.Name = "SpeedBloomFX"
	b.Intensity = 0.08
	b.Size = 18
	b.Threshold = 1.15
	b.Parent = Lighting
	speedBloom = b
end

local boostColorFx = Lighting:FindFirstChild("SpeedBoostColorFX") :: ColorCorrectionEffect?
if not boostColorFx then
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "SpeedBoostColorFX"
	cc.Brightness = 0
	cc.Saturation = 0
	cc.Parent = Lighting
	boostColorFx = cc
end

local BIOME_ATMOSPHERES = {
	{ MaxM = 200, AtmoColor = Color3.fromRGB(190, 220, 250), Ambient = Color3.fromRGB(125, 138, 155), Density = 0.22 },
	{ MaxM = 400, AtmoColor = Color3.fromRGB(245, 200, 155), Ambient = Color3.fromRGB(145, 128, 112), Density = 0.26 },
	{ MaxM = 600, AtmoColor = Color3.fromRGB(155, 225, 255), Ambient = Color3.fromRGB(115, 145, 165), Density = 0.30 },
	{ MaxM = 800, AtmoColor = Color3.fromRGB(255, 130, 85), Ambient = Color3.fromRGB(150, 95, 82), Density = 0.35 },
	{ MaxM = 1000, AtmoColor = Color3.fromRGB(195, 250, 215), Ambient = Color3.fromRGB(130, 158, 140), Density = 0.20 },
}

RemotesInit.GetEvent("PlayerPerksSync").OnClientEvent:Connect(function(perks: { [string]: any })
	if type(perks) ~= "table" then
		return
	end
	local savedBestTime = tonumber(perks.BestFinishTimeSec)
	if savedBestTime and savedBestTime >= 5 then
		if bestGhostFinishSec <= 0 or savedBestTime < bestGhostFinishSec then
			bestGhostFinishSec = savedBestTime
		end
	end
end)

RemotesInit.GetEvent("RunSummaryEvent").OnClientEvent:Connect(function(summary: { [string]: any })
	if type(summary) ~= "table" then
		return
	end
	if summary.Finished1000M == true and summary.UsedRocketWarp ~= true then
		local elapsed = tonumber(summary.ElapsedSec) or 0
		local isNewSpd = (summary.IsNewSpeedrunRecord == true)
		local matchesFastPace = (bestGhostFinishSec <= 0) or (elapsed <= bestGhostFinishSec + 1.5)
		if elapsed >= 5 and #currentRunSamples >= 8 and (isNewSpd or (#bestGhostSamples == 0 and matchesFastPace)) then
			local copied: { GhostSample } = {}
			for idx, sample in ipairs(currentRunSamples) do
				copied[idx] = { T = sample.T, Pos = sample.Pos }
			end
			bestGhostSamples = copied
			local bestT = tonumber(summary.BestFinishTimeSec)
			bestGhostFinishSec = if bestT and bestT >= 5 then bestT else elapsed
		end
	end
end)

RemotesInit.GetEvent("CartTelemetryUpdate").OnClientEvent:Connect(function(snap: { [string]: any })
	local newSpeed = tonumber(snap.Speed) or 0
	local hasCart = (snap.HasActiveCart == true)
	local meters = tonumber(snap.Meters) or 0
	local elapsedSnap = tonumber(snap.ElapsedSec) or 0
	local now = os.clock()
	local startedNewRun = (hasCart and not hasActiveCart)
		or (hasCart and meters < 15 and currentMeters > 30)
		or (hasCart and prevElapsedSnap > 0.5 and (elapsedSnap + 0.35) < prevElapsedSnap)
	if startedNewRun then
		table.clear(currentRunSamples)
		runStartClock = now - elapsedSnap
		lastSampleClock = 0
		ghostSampleCursor = 1
		cachedMyCartSeat = nil
		triggeredFinishFlash = false
	end
	prevElapsedSnap = if hasCart then elapsedSnap else 0
	hasActiveCart = hasCart
	if hasCart and (newSpeed - prevSpeed) >= 22 and newSpeed >= 70 and (meters - currentMeters) >= 4 then
		boostFlashUntil = now + 0.36
	end
	if hasCart and not triggeredFinishFlash and meters >= 998 then
		triggeredFinishFlash = true
		finishFlashUntil = now + 1.2
		if cachedMyCartSeat and cachedMyCartSeat.Parent and #currentRunSamples < MAX_GHOST_SAMPLES then
			table.insert(currentRunSamples, { T = math.max(0, elapsedSnap), Pos = cachedMyCartSeat.Position })
		end
	end
	prevSpeed = if hasCart then newSpeed else 0
	currentSpeed = newSpeed
	currentMeters = if hasCart then meters else 0
	isDrafting = hasCart and (snap.IsDrafting == true)
	activeEventId = if type(snap.ActiveEventId) == "string" then snap.ActiveEventId else nil
	local blocks = tonumber(snap.BlocksIntact) or 0
	if hasCart then
		if meters > 5 and lastBlocksIntact > 0 and blocks < lastBlocksIntact then
			impactShakeUntil = now + 0.24
		end
		lastBlocksIntact = blocks
		if bestGhostFinishSec >= 5 then
			local ghostM = math.clamp((GameConfig.TRACK_START_Z - ghostCurrentZ) / GameConfig.STUDS_PER_METER, 0, GameConfig.TARGET_DISTANCE_M)
			local deltaM = math.floor(meters - ghostM)
			local deltaText = if deltaM >= 0 then string.format("+%dM DẪN TRƯỚC", deltaM) else string.format("%dM BÁM ĐUÔI", deltaM)
			ghostTagLbl.Text = string.format("BÓNG MA KỶ LỤC (%.1fs)\n%s", bestGhostFinishSec, deltaText)
			ghostTagLbl.TextColor3 = if deltaM >= 0 then Color3.fromRGB(115, 255, 175) else Color3.fromRGB(130, 240, 255)
		end
	else
		lastBlocksIntact = 0
		impactShakeUntil = 0
		boostFlashUntil = 0
		finishFlashUntil = 0
		triggeredFinishFlash = false
		cachedMyCartSeat = nil
		if ghostModel.Parent ~= nil then
			ghostModel.Parent = nil
		end
	end
end)

RunService.RenderStepped:Connect(function(dt: number)
	local now = os.clock()
	local boostPulse = if now < boostFlashUntil then math.clamp((boostFlashUntil - now) / 0.36, 0, 1) else 0
	local finishPulse = if now < finishFlashUntil then math.clamp((finishFlashUntil - now) / 1.2, 0, 1) else 0

	local cam = Workspace.CurrentCamera
	if cam then
		local eventFovBonus = if currentSpeed > 15 and (activeEventId == "OverchargeNitro" or activeEventId == "TailwindBoost") then 3 else 0
		local draftFovBonus = if isDrafting then 4.5 else 0
		local targetFov = math.clamp(70 + (currentSpeed / 115) * 22 + eventFovBonus + draftFovBonus + boostPulse * 4.5, 70, 98)
		cam.FieldOfView = cam.FieldOfView + (targetFov - cam.FieldOfView) * math.clamp(dt * 8.5, 0.04, 0.35)
	end

	-- Hiệu ứng ánh sáng động nhẹ khi bứt tốc BoostStrip / Hút Gió / Nitro mạnh & cán đích 1,000M (0 tạo mới Instance!)
	local blend = math.clamp(dt * 2.5, 0.02, 0.25)
	if speedBloom then
		local draftBloom = if isDrafting then 0.08 else 0
		local targetBloom = 0.08 + math.clamp((currentSpeed - 65) / 110, 0, 0.16) + draftBloom + boostPulse * 0.24 + finishPulse * 0.32
		speedBloom.Intensity = speedBloom.Intensity + (targetBloom - speedBloom.Intensity) * math.clamp(dt * 8, 0.05, 0.35)
	end
	if boostColorFx then
		local targetBright = boostPulse * 0.06 + finishPulse * 0.08
		local draftSat = if isDrafting then 0.06 else 0
		local targetSat = math.clamp((currentSpeed - 70) / 260, 0, 0.12) + draftSat + boostPulse * 0.14 + finishPulse * 0.22
		boostColorFx.Brightness = boostColorFx.Brightness + (targetBright - boostColorFx.Brightness) * math.clamp(dt * 8, 0.05, 0.35)
		boostColorFx.Saturation = boostColorFx.Saturation + (targetSat - boostColorFx.Saturation) * math.clamp(dt * 8, 0.05, 0.35)
	end

	-- Chuyển mượt bầu khí quyển & ánh sáng cục bộ theo 5 Khu Địa Hình (0M -> 1,000M)
	local targetSpec = BIOME_ATMOSPHERES[1]
	for _, spec in ipairs(BIOME_ATMOSPHERES) do
		if currentMeters <= spec.MaxM then
			targetSpec = spec
			break
		end
	end
	Lighting.OutdoorAmbient = Lighting.OutdoorAmbient:Lerp(targetSpec.Ambient, blend)
	if not cachedAtmo or cachedAtmo.Parent ~= Lighting then
		cachedAtmo = Lighting:FindFirstChildOfClass("Atmosphere")
	end
	if cachedAtmo then
		cachedAtmo.Color = cachedAtmo.Color:Lerp(targetSpec.AtmoColor, blend)
		cachedAtmo.Density = cachedAtmo.Density + (targetSpec.Density - cachedAtmo.Density) * blend
	end

	local char = localPlayer.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if hum then
		if now < impactShakeUntil then
			local remain = (impactShakeUntil - now) / 0.24
			local jolt = 0.22 * remain
			hum.CameraOffset = Vector3.new(math.sin(now * 85) * jolt, math.cos(now * 79) * jolt, 0)
		elseif hum.Sit and currentSpeed > 25 then
			local amp = math.clamp(currentSpeed / 130, 0.2, 1.0) * 0.06
			hum.CameraOffset = Vector3.new(math.sin(now * 31) * amp, math.cos(now * 37) * amp, 0)
		else
			hum.CameraOffset = hum.CameraOffset:Lerp(Vector3.zero, math.clamp(dt * 12, 0.08, 0.4))
		end
	end

	-- Ghi quỹ đạo lượt hiện tại (0.25s/mẫu) & cập nhật Bóng Ma Kỷ Lục Speedrun cục bộ (0 cấp phát Instance!)
	if hasActiveCart then
		local runElapsed = math.max(0, now - runStartClock)
		if not triggeredFinishFlash and #currentRunSamples < MAX_GHOST_SAMPLES and (now - lastSampleClock) >= GHOST_SAMPLE_INTERVAL then
			if not cachedMyCartSeat or cachedMyCartSeat.Parent == nil then
				local myCart = Workspace:FindFirstChild(myCartModelName)
				if myCart and myCart:IsA("Model") then
					cachedMyCartSeat = myCart.PrimaryPart
				end
			end
			if cachedMyCartSeat then
				lastSampleClock = now
				table.insert(currentRunSamples, { T = runElapsed, Pos = cachedMyCartSeat.Position })
			end
		end

		local hideGhost = (localPlayer:GetAttribute("HidePersonalGhost") == true)
		if not hideGhost and bestGhostFinishSec >= 5 then
			local gCf = evaluateGhostPose(runElapsed)
			if gCf then
				ghostCurrentZ = gCf.Position.Z
				if ghostModel.Parent ~= Workspace then
					ghostModel.Parent = Workspace
				end
				ghostModel:PivotTo(gCf)
			end
		elseif ghostModel.Parent ~= nil then
			ghostModel.Parent = nil
		end
	elseif ghostModel.Parent ~= nil then
		ghostModel.Parent = nil
	end
end)
