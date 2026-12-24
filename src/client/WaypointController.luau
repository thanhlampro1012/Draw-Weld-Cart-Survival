--!strict
-- src/client/WaypointController.luau
-- 3D distance-aware BillboardGui waypoints for Draw & Weld Cart Survival.
-- Uses anchored invisible proxy parts in Workspace so cleanup is trivial and zero per-frame allocations occur.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Localization = require(Shared:WaitForChild("Localization"))

local WaypointController = {}

local rampProxy: Part? = nil
local rampGui: BillboardGui? = nil
local rampLbl: TextLabel? = nil

local ringProxy: Part? = nil
local ringGui: BillboardGui? = nil
local ringLbl: TextLabel? = nil

local finishProxy: Part? = nil
local finishGui: BillboardGui? = nil
local finishLbl: TextLabel? = nil

local function makeProxyBeacon(proxyName: string, guiName: string, width: number, col: Color3): (Part, BillboardGui, TextLabel)
	local existing = Workspace:FindFirstChild(proxyName)
	if existing then
		existing:Destroy()
	end
	local proxy = Instance.new("Part")
	proxy.Name = proxyName
	proxy.Size = Vector3.new(0.2, 0.2, 0.2)
	proxy.Anchored = true
	proxy.CanCollide = false
	proxy.CanQuery = false
	proxy.CanTouch = false
	proxy.CastShadow = false
	proxy.Transparency = 1
	proxy.Position = Vector3.zero
	proxy.Parent = Workspace

	local bb = Instance.new("BillboardGui")
	bb.Name = guiName
	bb.Size = UDim2.new(0, width, 0, 28)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 2400
	bb.Enabled = false
	bb.Parent = proxy

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, 0, 1, 0)
	lbl.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
	lbl.BackgroundTransparency = 0.18
	lbl.TextColor3 = col
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.Text = ""
	lbl.Parent = bb

	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 6)
	c.Parent = lbl

	local s = Instance.new("UIStroke")
	s.Color = col
	s.Thickness = 1.5
	s.Parent = lbl

	local cap = Instance.new("UITextSizeConstraint")
	cap.MinTextSize = 9
	cap.MaxTextSize = 13
	cap.Parent = lbl

	return proxy, bb, lbl
end

local function ensureProxies()
	if not rampProxy or not rampProxy.Parent or not rampGui or not rampLbl then
		rampProxy, rampGui, rampLbl = makeProxyBeacon(
			"WaypointRampProxy",
			"WpLaunchRamp3D",
			156,
			Color3.fromRGB(95, 235, 255)
		)
	end
	if not ringProxy or not ringProxy.Parent or not ringGui or not ringLbl then
		ringProxy, ringGui, ringLbl = makeProxyBeacon(
			"WaypointRingProxy",
			"WpNextRing3D",
			168,
			Color3.fromRGB(255, 215, 75)
		)
	end
	if not finishProxy or not finishProxy.Parent or not finishGui or not finishLbl then
		finishProxy, finishGui, finishLbl = makeProxyBeacon(
			"WaypointFinishProxy",
			"WpFinish1000M3D",
			160,
			Color3.fromRGB(115, 250, 165)
		)
	end
end

local function getPlayerPos(): Vector3?
	local lp = Players.LocalPlayer
	local char = if lp then lp.Character else nil
	local hrp = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if hrp and hrp:IsA("BasePart") then
		return hrp.Position
	end
	return nil
end

local function setBeaconAppearance(lbl: TextLabel, text: string, color: Color3)
	lbl.Text = text
	lbl.TextColor3 = color
	local st = lbl:FindFirstChildOfClass("UIStroke")
	if st then
		st.Color = color
	end
end

local function findPartPos(obj: Instance?): Vector3?
	if not obj then
		return nil
	end
	if obj:IsA("BasePart") then
		return obj.Position
	end
	if obj:IsA("Model") then
		return obj:GetPivot().Position
	end
	return nil
end

local function findNearestUpcomingTarget(folder: Instance?, myPos: Vector3, isGate: boolean, bestPos: Vector3?, bestDist: number, bestIsGate: boolean): (Vector3?, number, boolean)
	if not folder then
		return bestPos, bestDist, bestIsGate
	end
	for _, child in ipairs(folder:GetChildren()) do
		local pos = findPartPos(child)
		if pos and pos.Z < myPos.Z + 12 then
			local dist = (pos - myPos).Magnitude
			if dist <= 450 and dist < bestDist then
				bestPos = pos
				bestDist = dist
				bestIsGate = isGate
			end
		end
	end
	return bestPos, bestDist, bestIsGate
end

function WaypointController.cleanup()
	for _, p in ipairs({ rampProxy, ringProxy, finishProxy }) do
		if p and p.Parent then
			p:Destroy()
		end
	end
	rampProxy = nil
	rampGui = nil
	rampLbl = nil
	ringProxy = nil
	ringGui = nil
	ringLbl = nil
	finishProxy = nil
	finishGui = nil
	finishLbl = nil
end

function WaypointController.update(lang: Localization.LangCode, hasActiveCart: boolean, hidden: boolean, reduceMotion: boolean)
	ensureProxies()
	local rProxy = rampProxy
	local rGui = rampGui
	local rLbl = rampLbl
	local nProxy = ringProxy
	local nGui = ringGui
	local nLbl = ringLbl
	local fProxy = finishProxy
	local fGui = finishGui
	local fLbl = finishLbl
	if not (rProxy and rGui and rLbl and nProxy and nGui and nLbl and fProxy and fGui and fLbl) then
		return
	end
	if hidden then
		rGui.Enabled = false
		nGui.Enabled = false
		fGui.Enabled = false
		return
	end

	local world = Workspace:FindFirstChild("CanyonWorld")
	if not world then
		rGui.Enabled = false
		nGui.Enabled = false
		fGui.Enabled = false
		return
	end

	local bobY = if reduceMotion then 0 else math.sin(os.clock() * 3.0) * 0.5
	local myPos = getPlayerPos()

	if not hasActiveCart then
		nGui.Enabled = false
		fGui.Enabled = false
		local bays = world:FindFirstChild("WorkshopBays")
		local ramp = if bays then bays:FindFirstChild("MainLaunchRamp") else nil
		local rampPos = findPartPos(ramp)
		if rampPos then
			rProxy.Position = rampPos + Vector3.new(0, 7 + bobY, 0)
			local txt = Localization.Pick(lang, "DỐC PHÓNG XE", "LAUNCH RAMP")
			if myPos then
				txt ..= " · " .. tostring(math.floor((rampPos - myPos).Magnitude + 0.5)) .. "m"
			end
			setBeaconAppearance(rLbl, txt, Color3.fromRGB(95, 235, 255))
			rGui.Enabled = true
		else
			rGui.Enabled = false
		end
		return
	end

	rGui.Enabled = false

	-- Nearest upcoming SkyBoltRing or AirBoostGate
	if myPos then
		local bestPos: Vector3? = nil
		local bestDist = math.huge
		local bestIsGate = false
		bestPos, bestDist, bestIsGate = findNearestUpcomingTarget(world:FindFirstChild("SkyBoltRings"), myPos, false, bestPos, bestDist, bestIsGate)
		bestPos, bestDist, bestIsGate = findNearestUpcomingTarget(world:FindFirstChild("AirBoostGates"), myPos, true, bestPos, bestDist, bestIsGate)
		if bestPos then
			nProxy.Position = bestPos + Vector3.new(0, 6 + bobY, 0)
			local txt = if bestIsGate
				then Localization.Pick(lang, "CỔNG BAY +NITRO", "AIR GATE +NITRO")
				else Localization.Pick(lang, "VÒNG THƯỞNG", "SKY RING")
			txt ..= " · " .. tostring(math.floor(bestDist + 0.5)) .. "m"
			local col = if bestIsGate then Color3.fromRGB(255, 145, 55) else Color3.fromRGB(255, 215, 75)
			setBeaconAppearance(nLbl, txt, col)
			nGui.Enabled = true
		else
			nGui.Enabled = false
		end
	else
		nGui.Enabled = false
	end

	-- 1,000M Finish beacon
	local scenic = world:FindFirstChild("ScenicProps")
	local trophy = if scenic then scenic:FindFirstChild("VictoryTrophyCup") else nil
	local finishTarget: Instance? = trophy
	if not finishTarget then
		local sections = world:FindFirstChild("TrackSections")
		finishTarget = if sections then sections:FindFirstChild("FinishStopWall") else nil
	end
	local fPos = findPartPos(finishTarget)
	if fPos then
		fProxy.Position = fPos + Vector3.new(0, 12 + bobY, 0)
		local txt = Localization.Pick(lang, "ĐÍCH 1,000M", "1,000M FINISH")
		if myPos then
			txt ..= " · " .. tostring(math.floor((fPos - myPos).Magnitude + 0.5)) .. "m"
		end
		setBeaconAppearance(fLbl, txt, Color3.fromRGB(115, 250, 165))
		fGui.Enabled = true
	else
		fGui.Enabled = false
	end
end

return WaypointController
