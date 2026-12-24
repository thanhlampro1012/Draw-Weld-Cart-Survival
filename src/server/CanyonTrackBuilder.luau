--!strict
-- Tự động dựng 8 Xưởng Đóng Xe Cá Nhân trên Đỉnh Thung Lũng & Đường Đua Địa Hình 1,000M (v2.3 Cross-Audited):
-- Đã hiệu chuẩn chính xác phương trình đạn đạo Khu 2 (Cầu dài 178 studs + Đệm Tăng Tốc Cam + Dốc Phóng 18° qua khe vực 18 studs)
-- giúp xe F2P có bánh lốp phóng vượt mượt ở tốc độ tối đa, còn bấm Nitro [F] sẽ bay vọt ngoạn mục!

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))

local CanyonTrackBuilder = {}

export type LeaderboardRowEntry = {
	DisplayName: string,
	BestMeters: number,
	BestFinishTimeSec: number,
	TotalLaunches: number,
	IsVIP: boolean,
}

export type GlobalLeaderboardRowEntry = {
	DisplayName: string,
	BestMeters: number,
}

export type GlobalSpeedrunRowEntry = {
	DisplayName: string,
	BestFinishTimeSec: number,
}

export type ChampionShowcaseInfo = {
	DisplayName: string,
	BestMeters: number,
	BestFinishTimeSec: number,
	IsVIP: boolean,
	MaterialColor: Color3,
	MaterialEnum: Enum.Material,
	HasMonsterWheels: boolean,
	Blueprint: { { number } },
	LikesCount: number?,
	Digest: string,
}

local lastChampionShowcaseDigest = ""

type PartProps = {
	Name: string?,
	Anchored: boolean?,
	CanCollide: boolean?,
	Material: Enum.Material?,
	Color: Color3?,
	Size: Vector3?,
	CFrame: CFrame?,
	Position: Vector3?,
	Transparency: number?,
	Parent: Instance?,
}

local function makePart(props: PartProps): Part
	local p = Instance.new("Part")
	p.Anchored = if props.Anchored ~= nil then props.Anchored else true
	p.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = props.Material or Enum.Material.SmoothPlastic
	p.Color = props.Color or Color3.fromRGB(165, 170, 175)
	p.Size = props.Size or Vector3.new(4, 1, 4)
	if props.CFrame then
		p.CFrame = props.CFrame
	elseif props.Position then
		p.Position = props.Position
	end
	if props.Transparency then
		p.Transparency = props.Transparency
	end
	p.Name = props.Name or "Part"
	p.Parent = props.Parent
	return p
end

local function attachMilestoneSign(parent: Instance, text: string, bg: Color3)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(260, 60)
	gui.StudsOffset = Vector3.new(0, 6.0, 0)
	gui.MaxDistance = 260
	gui.Parent = parent

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = bg
	lbl.BackgroundTransparency = 0.15
	lbl.Font = Enum.Font.GothamBold
	lbl.TextScaled = true
	lbl.TextColor3 = Color3.fromRGB(255, 245, 210)
	lbl.Text = text
	lbl.Parent = gui
end

local function buildSkyBoltRing(
	parent: Folder,
	ringId: string,
	centerPos: Vector3,
	labelText: string,
	rewardBolts: number?,
	pickupRadius: number?,
	ringColor: Color3?
)
	local finalReward = rewardBolts or GameConfig.SKY_RING_REWARD_BOLTS
	local finalRadius = pickupRadius or GameConfig.SKY_RING_PICKUP_RADIUS
	local finalColor = ringColor or Color3.fromRGB(255, 215, 55)

	local core = Instance.new("Part")
	core.Name = ringId
	core.Size = Vector3.new(1, 1, 1)
	core.CFrame = CFrame.new(centerPos)
	core.Anchored = true
	core.CanCollide = false
	core.CanQuery = false
	core.CanTouch = false
	core.Transparency = 1
	core:SetAttribute("RingId", ringId)
	core:SetAttribute("RingRewardBolts", finalReward)
	core:SetAttribute("RingRadius", finalRadius)
	core.Parent = parent

	-- Dựng vòng hào quang 8 cạnh ánh sáng Neon mở rỗng giữa để xe bay xuyên qua
	local ringRadius = 5.8
	local segCount = 8
	for idx = 0, segCount - 1 do
		local theta = idx * (math.pi * 2 / segCount)
		local segPos = centerPos + Vector3.new(math.cos(theta) * ringRadius, math.sin(theta) * ringRadius, 0)
		local segPart = makePart({
			Name = "RingSeg_" .. tostring(idx + 1),
			Size = Vector3.new(4.8, 0.75, 0.75),
			CFrame = CFrame.new(segPos) * CFrame.Angles(0, 0, theta + math.pi * 0.5),
			Color = finalColor,
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = core,
		})
		segPart.CanQuery = false
		segPart.CanTouch = false
	end

	local glow = Instance.new("PointLight")
	glow.Color = finalColor
	glow.Brightness = 1.6
	glow.Range = 24
	glow.Parent = core

	local tagGui = Instance.new("BillboardGui")
	tagGui.Size = UDim2.fromOffset(164, 36)
	tagGui.StudsOffset = Vector3.new(0, ringRadius + 1.8, 0)
	tagGui.MaxDistance = 240
	tagGui.Parent = core

	local tagLbl = Instance.new("TextLabel")
	tagLbl.Size = UDim2.fromScale(1, 1)
	tagLbl.BackgroundColor3 = Color3.fromRGB(24, 30, 44)
	tagLbl.BackgroundTransparency = 0.18
	tagLbl.Font = Enum.Font.GothamBold
	tagLbl.TextScaled = true
	tagLbl.TextColor3 = finalColor
	tagLbl.Text = labelText
	tagLbl.Parent = tagGui
end

local function populateSkyBoltRings(world: Folder)
	if world:FindFirstChild("SkyBoltRings") then
		return
	end
	local ringsFolder = Instance.new("Folder")
	ringsFolder.Name = "SkyBoltRings"
	ringsFolder.Parent = world

	-- 3 Vòng Hào Quang Trên Không ở độ cao Y = 9.5 ngay phía trên 3 khe vực Cầu Gãy Khu 2
	for seg = 0, 2 do
		local zStart = -600 - seg * 200
		local zGapCenter = zStart - 191
		buildSkyBoltRing(
			ringsFolder,
			"SkyBoltRing_Bridge_" .. tostring(seg + 1),
			Vector3.new(0, 9.5, zGapCenter),
			string.format("+%d ỐC VÍT!", GameConfig.SKY_RING_REWARD_BOLTS)
		)
	end

	-- 2 Cổng Thưởng tại làn hẹp nguy hiểm xen giữa các bãi Dung Nham Khu 4 (Phải ở Lava 2, Trái ở Lava 5)
	buildSkyBoltRing(
		ringsFolder,
		"SkyBoltRing_Lava_1",
		Vector3.new(18, 6.2, -1968),
		string.format("LÀN HIỂM +%d VÍT!", GameConfig.SKY_RING_REWARD_BOLTS)
	)
	buildSkyBoltRing(
		ringsFolder,
		"SkyBoltRing_Lava_2",
		Vector3.new(-18, 6.2, -2292),
		string.format("LÀN HIỂM +%d VÍT!", GameConfig.SKY_RING_REWARD_BOLTS)
	)
end

-- Update 1.1: Đường Tắt Mạo Hiểm Hẻm Núi Băng Giá trên cao tại Khu 3 (Băng trơn tốc độ cao + 2 Cổng Kho Báu +80 Ốc Vít!)
local function populateIceCanyonShortcut(world: Folder)
	local trackFolder = world:FindFirstChild("TrackSections") :: Folder?
	local hazardsFolder = world:FindFirstChild("TrackHazards") :: Folder?
	local boostsFolder = world:FindFirstChild("BoostStrips") :: Folder?
	local ringsFolder = world:FindFirstChild("SkyBoltRings") :: Folder?
	if not trackFolder or not hazardsFolder or not boostsFolder or not ringsFolder then
		return
	end
	if trackFolder:FindFirstChild("IceShortcutDeck") then
		return
	end

	local icePhysics = PhysicalProperties.new(0.7, 0.08, 0.05, 100, 1)

	-- Dốc leo băng bên lề phải đầu Khu 3 (Z: -1218 -> -1258, nâng khít từ Y=0.0 lên Y=10.0)
	local entryRamp = makePart({
		Name = "IceShortcutEntryRamp",
		Size = Vector3.new(13, 1.8, 42),
		CFrame = CFrame.new(19.5, 4.15, -1238) * CFrame.Angles(math.rad(13.8), 0, 0),
		Color = Color3.fromRGB(145, 228, 255),
		Material = Enum.Material.Ice,
		Parent = trackFolder,
	})
	entryRamp.CustomPhysicalProperties = icePhysics

	local entrySign = makePart({
		Name = "IceShortcutBannerArch",
		Size = Vector3.new(14, 1.2, 1.2),
		Position = Vector3.new(19.5, 12.2, -1220),
		Color = Color3.fromRGB(115, 235, 255),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = trackFolder,
	})
	attachMilestoneSign(entrySign, "ICE SHORTCUT / ĐƯỜNG TẮT BĂNG (+80 BOLTS!)", Color3.fromRGB(22, 85, 130))

	-- Mặt cầu băng trơn hẹp trên cao (Z: -1258 -> -1690, rộng 12 studs, Y = 10.0 vượt hoàn toàn trên Trục Nghiền!)
	local iceDeck = makePart({
		Name = "IceShortcutDeck",
		Size = Vector3.new(12, 1.8, 432),
		Position = Vector3.new(19.5, 9.1, -1474),
		Color = Color3.fromRGB(165, 238, 255),
		Material = Enum.Material.Ice,
		Parent = trackFolder,
	})
	iceDeck.CustomPhysicalProperties = icePhysics

	-- Lan can băng ngoài sát vách hẻm núi (giữ lề trong mở tạo thử thách không trượt rơi xuống bãi đá!)
	makePart({
		Name = "IceShortcutOuterRail",
		Size = Vector3.new(1.2, 2.2, 432),
		Position = Vector3.new(25.8, 11.0, -1474),
		Color = Color3.fromRGB(120, 225, 255),
		Material = Enum.Material.Neon,
		Transparency = 0.25,
		Parent = trackFolder,
	})

	-- Đệm Tăng Tốc Băng Giá 94 studs/s trên mặt cầu băng
	local iceBoost = makePart({
		Name = "IceShortcutBoost",
		Size = Vector3.new(11, 0.25, 28),
		Position = Vector3.new(19.5, 10.12, -1318),
		Color = Color3.fromRGB(120, 245, 255),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = boostsFolder,
	})
	iceBoost:SetAttribute("BoostTargetSpeed", 94)

	-- 2 Trụ Tinh Thể Băng chướng ngại cần lách khéo trên cầu băng
	local iceHazardPositions = {
		Vector3.new(16.2, 12.2, -1495),
		Vector3.new(22.6, 12.2, -1580),
	}
	for idx, hPos in ipairs(iceHazardPositions) do
		local crystal = makePart({
			Name = "IceCrystalHazard_" .. tostring(idx),
			Size = Vector3.new(4.2, 4.4, 4.2),
			CFrame = CFrame.new(hPos) * CFrame.Angles(0, math.rad(45), 0),
			Color = Color3.fromRGB(115, 220, 255),
			Material = Enum.Material.Glass,
			Transparency = 0.2,
			Parent = hazardsFolder,
		})
		crystal:SetAttribute("HazardDamage", 28)
	end

	-- Dốc đáp băng cuối Khu 3 hạ khít từ Y=10.0 xuống Y=0.0 tiến vào Khu 4
	local exitRamp = makePart({
		Name = "IceShortcutExitRamp",
		Size = Vector3.new(12, 1.8, 42),
		CFrame = CFrame.new(19.5, 4.15, -1710) * CFrame.Angles(math.rad(-13.8), 0, 0),
		Color = Color3.fromRGB(145, 228, 255),
		Material = Enum.Material.Ice,
		Parent = trackFolder,
	})
	exitRamp.CustomPhysicalProperties = icePhysics

	-- 2 Cổng Kho Báu Băng Giá thưởng lớn (+35 & +45 Ốc Vít Vàng, bán kính gốc 8.5 - Khối Nam Châm hút cực đã!)
	buildSkyBoltRing(
		ringsFolder,
		"SkyBoltRing_IceVault_1",
		Vector3.new(19.5, 13.5, -1425),
		"KHO BÁU BĂNG +35 VÍT!",
		35,
		8.5,
		Color3.fromRGB(115, 240, 255)
	)
	buildSkyBoltRing(
		ringsFolder,
		"SkyBoltRing_IceVault_2",
		Vector3.new(19.5, 13.5, -1625),
		"KHO BÁU BĂNG +45 VÍT!",
		45,
		8.5,
		Color3.fromRGB(165, 255, 240)
	)
end

-- Update 2.6: Đường Bay Dung Nham & 2 Cổng Đẩy Không Trung Khu 4 (Giữa làn X=0, chừa rộng 2 làn lách hai bên!)
local function populateAirBoostGates(world: Folder)
	local trackFolder = world:FindFirstChild("TrackSections") :: Folder?
	local boostsFolder = world:FindFirstChild("BoostStrips") :: Folder?
	if not trackFolder or not boostsFolder then
		return
	end
	if world:FindFirstChild("AirBoostGates") then
		return
	end

	local gatesFolder = Instance.new("Folder")
	gatesFolder.Name = "AirBoostGates"
	gatesFolder.Parent = world

	-- Đệm Tăng Tốc Obsidian 92 studs/s dẫn vào Dốc Phóng Dung Nham (giữa Lava 2 tại -1968 và Lava 3 tại -2076)
	if not boostsFolder:FindFirstChild("ObsidianBoostStrip") then
		local obsBoost = makePart({
			Name = "ObsidianBoostStrip",
			Size = Vector3.new(16, 0.25, 22),
			Position = Vector3.new(0, 0.08, -1998),
			Color = Color3.fromRGB(70, 255, 195),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = boostsFolder,
		})
		obsBoost:SetAttribute("BoostTargetSpeed", 92)
	end

	-- Dốc Phóng Obsidian 20° ở làn giữa (rộng 18/54 studs -> 2 làn lách trái/phải vẫn trống 18 studs!), mép sau khít Y=0.0
	if not trackFolder:FindFirstChild("ObsidianLaunchRamp") then
		makePart({
			Name = "ObsidianLaunchRamp",
			Size = Vector3.new(18, 1.8, 22),
			CFrame = CFrame.new(0, 2.92, -2032) * CFrame.Angles(math.rad(20), 0, 0),
			Color = Color3.fromRGB(255, 125, 45),
			Material = Enum.Material.Neon,
			Parent = trackFolder,
		})
	end

	-- 2 Cổng Đẩy Không Trung Khu 4: xuyên qua nhận đẩy tốc 114 studs/s + hồi +35% Nitro + thưởng +20 Ốc Vít!
	local gateDefs = {
		{ Id = "AirBoostGate_Lava_1", Pos = Vector3.new(0, 9.2, -2062), Label = "CỔNG BAY +35% NITRO & +20 VÍT!" },
		{ Id = "AirBoostGate_Lava_2", Pos = Vector3.new(0, 10.0, -2172), Label = "CỔNG BAY +35% NITRO & +20 VÍT!" },
	}
	for _, gDef in ipairs(gateDefs) do
		local core = Instance.new("Part")
		core.Name = gDef.Id
		core.Size = Vector3.new(1, 1, 1)
		core.CFrame = CFrame.new(gDef.Pos)
		core.Anchored = true
		core.CanCollide = false
		core.CanQuery = false
		core.CanTouch = false
		core.Transparency = 1
		core:SetAttribute("GateId", gDef.Id)
		core:SetAttribute("GateRewardBolts", GameConfig.AIR_BOOST_GATE_REWARD_BOLTS)
		core:SetAttribute("GateRadius", GameConfig.AIR_BOOST_GATE_RADIUS)
		core.Parent = gatesFolder

		local ringR = 6.2
		local col = Color3.fromRGB(70, 255, 195)
		for segIdx = 0, 7 do
			local theta = segIdx * (math.pi * 2 / 8)
			local segPos = gDef.Pos + Vector3.new(math.cos(theta) * ringR, math.sin(theta) * ringR, 0)
			local segPart = makePart({
				Name = "GateSeg_" .. tostring(segIdx + 1),
				Size = Vector3.new(5.1, 0.78, 0.78),
				CFrame = CFrame.new(segPos) * CFrame.Angles(0, 0, theta + math.pi * 0.5),
				Color = col,
				Material = Enum.Material.Neon,
				CanCollide = false,
				Parent = core,
			})
			segPart.CanQuery = false
			segPart.CanTouch = false
		end

		local glow = Instance.new("PointLight")
		glow.Color = col
		glow.Brightness = 1.8
		glow.Range = 28
		glow.Parent = core

		local tagGui = Instance.new("BillboardGui")
		tagGui.Size = UDim2.fromOffset(210, 36)
		tagGui.StudsOffset = Vector3.new(0, ringR + 1.9, 0)
		tagGui.MaxDistance = 260
		tagGui.Parent = core

		local tagLbl = Instance.new("TextLabel")
		tagLbl.Size = UDim2.fromScale(1, 1)
		tagLbl.BackgroundColor3 = Color3.fromRGB(16, 36, 40)
		tagLbl.BackgroundTransparency = 0.16
		tagLbl.Font = Enum.Font.GothamBlack
		tagLbl.TextScaled = true
		tagLbl.TextColor3 = col
		tagLbl.Text = gDef.Label
		tagLbl.Parent = tagGui
	end
end

local function populateWorkshopLeaderboard(world: Folder)
	local workshopFolder = world:FindFirstChild("WorkshopBays") :: Folder?
	if not workshopFolder then
		return
	end

	-- 1. Bảng Top 5 Phòng Hiện Tại (Mép sau trái X = -13.5, Z = 72, mặt Front quay về EngineerSpawn)
	if not workshopFolder:FindFirstChild("WorkshopLeaderboardBoard") then
		for _, offsetX in ipairs({ -22.5, -4.5 }) do
			makePart({
				Name = "LeaderboardPillar_" .. tostring(offsetX),
				Size = Vector3.new(1.3, 5.5, 1.3),
				Position = Vector3.new(offsetX, 20.5, 72.0),
				Color = Color3.fromRGB(58, 66, 80),
				Material = Enum.Material.Metal,
				Parent = workshopFolder,
			})
		end

		local board = makePart({
			Name = "WorkshopLeaderboardBoard",
			Size = Vector3.new(24.5, 12.5, 1.2),
			Position = Vector3.new(-13.5, 27.8, 72.0),
			Color = Color3.fromRGB(20, 25, 36),
			Material = Enum.Material.Metal,
			Parent = workshopFolder,
		})

		local sGui = Instance.new("SurfaceGui")
		sGui.Name = "LeaderboardSurfaceGui"
		sGui.Face = Enum.NormalId.Front
		sGui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		sGui.CanvasSize = Vector2.new(900, 440)
		sGui.LightInfluence = 0.1
		sGui.Parent = board

		local bg = Instance.new("Frame")
		bg.Name = "BoardFrame"
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = Color3.fromRGB(14, 18, 28)
		bg.BorderSizePixel = 0
		bg.Parent = sGui

		local header = Instance.new("TextLabel")
		header.Name = "HeaderLabel"
		header.Position = UDim2.fromOffset(16, 12)
		header.Size = UDim2.new(1, -32, 0, 56)
		header.BackgroundColor3 = Color3.fromRGB(32, 44, 68)
		header.Font = Enum.Font.GothamBlack
		header.TextSize = 28
		header.TextColor3 = Color3.fromRGB(255, 220, 75)
		header.Text = "VINH DANH KỸ SƯ — TOP 5 PHÒNG"
		header.Parent = bg

		local colHeader = Instance.new("TextLabel")
		colHeader.Name = "ColumnsLabel"
		colHeader.Position = UDim2.fromOffset(22, 76)
		colHeader.Size = UDim2.new(1, -44, 0, 34)
		colHeader.BackgroundTransparency = 1
		colHeader.Font = Enum.Font.GothamBold
		colHeader.TextSize = 19
		colHeader.TextXAlignment = Enum.TextXAlignment.Left
		colHeader.TextColor3 = Color3.fromRGB(145, 210, 255)
		colHeader.Text = "HẠNG | KỸ SƯ CHẾ TẠO XE     | KỶ LỤC | SPEEDRUN | LƯỢT"
		colHeader.Parent = bg

		local rankColors = {
			Color3.fromRGB(255, 220, 75),
			Color3.fromRGB(215, 225, 240),
			Color3.fromRGB(235, 165, 95),
			Color3.fromRGB(165, 220, 255),
			Color3.fromRGB(165, 220, 255),
		}

		for rank = 1, 5 do
			local rowLbl = Instance.new("TextLabel")
			rowLbl.Name = "Row_" .. tostring(rank)
			rowLbl.Position = UDim2.fromOffset(18, 114 + (rank - 1) * 60)
			rowLbl.Size = UDim2.new(1, -36, 0, 52)
			rowLbl.BackgroundColor3 = if rank % 2 == 1 then Color3.fromRGB(22, 28, 42) else Color3.fromRGB(27, 34, 50)
			rowLbl.Font = Enum.Font.GothamBold
			rowLbl.TextSize = 20
			rowLbl.TextXAlignment = Enum.TextXAlignment.Left
			rowLbl.TextTruncate = Enum.TextTruncate.AtEnd
			rowLbl.TextColor3 = rankColors[rank]
			rowLbl.Text = string.format("  #%d   |   Đang chờ Kỹ Sư phóng xe...", rank)
			rowLbl.Parent = bg
		end
	end

	-- 2. Bảng Top 10 Kỹ Sư Toàn Cầu (Mép sau phải X = +13.5, Z = 72, OrderedDataStore cập nhật mỗi 60s)
	if not workshopFolder:FindFirstChild("GlobalLeaderboardBoard") then
		for _, offsetX in ipairs({ 4.5, 22.5 }) do
			makePart({
				Name = "GlobalPillar_" .. tostring(offsetX),
				Size = Vector3.new(1.3, 5.5, 1.3),
				Position = Vector3.new(offsetX, 20.5, 72.0),
				Color = Color3.fromRGB(58, 72, 92),
				Material = Enum.Material.Metal,
				Parent = workshopFolder,
			})
		end

		local gBoard = makePart({
			Name = "GlobalLeaderboardBoard",
			Size = Vector3.new(24.5, 12.5, 1.2),
			Position = Vector3.new(13.5, 27.8, 72.0),
			Color = Color3.fromRGB(18, 26, 40),
			Material = Enum.Material.Metal,
			Parent = workshopFolder,
		})

		local gGui = Instance.new("SurfaceGui")
		gGui.Name = "GlobalSurfaceGui"
		gGui.Face = Enum.NormalId.Front
		gGui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		gGui.CanvasSize = Vector2.new(900, 440)
		gGui.LightInfluence = 0.1
		gGui.Parent = gBoard

		local gBg = Instance.new("Frame")
		gBg.Name = "GlobalBoardFrame"
		gBg.Size = UDim2.fromScale(1, 1)
		gBg.BackgroundColor3 = Color3.fromRGB(12, 20, 32)
		gBg.BorderSizePixel = 0
		gBg.Parent = gGui

		local gHeader = Instance.new("TextLabel")
		gHeader.Name = "GlobalHeaderLabel"
		gHeader.Position = UDim2.fromOffset(16, 12)
		gHeader.Size = UDim2.new(1, -32, 0, 52)
		gHeader.BackgroundColor3 = Color3.fromRGB(26, 62, 94)
		gHeader.Font = Enum.Font.GothamBlack
		gHeader.TextSize = 27
		gHeader.TextColor3 = Color3.fromRGB(125, 240, 255)
		gHeader.Text = "BẢNG VÀNG TOÀN CẦU — TOP 10 KỸ SƯ (M)"
		gHeader.Parent = gBg

		for rank = 1, 10 do
			local colIdx = if rank <= 5 then 0 else 1
			local rowInCol = ((rank - 1) % 5)
			local gRow = Instance.new("TextLabel")
			gRow.Name = "GlobalRow_" .. tostring(rank)
			gRow.Position = UDim2.fromOffset(18 + colIdx * 436, 74 + rowInCol * 70)
			gRow.Size = UDim2.fromOffset(424, 62)
			gRow.BackgroundColor3 = if rowInCol % 2 == 0 then Color3.fromRGB(20, 30, 46) else Color3.fromRGB(24, 36, 54)
			gRow.Font = Enum.Font.GothamBold
			gRow.TextSize = 20
			gRow.TextXAlignment = Enum.TextXAlignment.Left
			gRow.TextTruncate = Enum.TextTruncate.AtEnd
			gRow.TextColor3 = if rank == 1
				then Color3.fromRGB(255, 225, 75)
				elseif rank <= 3 then Color3.fromRGB(155, 235, 255)
				else Color3.fromRGB(210, 228, 245)
			gRow.Text = string.format(" #%d  (Đang đồng bộ...)", rank)
			gRow.Parent = gBg
		end
	end
end

-- Update 2.7: Bệ Trưng Bày Xe Quán Quân Phòng 3D (X = +19.5, Z = 61.5 — thoáng rộng 4 mặt cạnh EngineerSpawn!)
local function populateChampionShowcase(world: Folder)
	local workshopFolder = world:FindFirstChild("WorkshopBays") :: Folder?
	if not workshopFolder or workshopFolder:FindFirstChild("ChampionPedestal") then
		return
	end

	local ped = makePart({
		Name = "ChampionPedestal",
		Size = Vector3.new(10.4, 1.4, 10.4),
		Position = Vector3.new(19.5, 18.7, 61.5),
		Color = Color3.fromRGB(36, 44, 62),
		Material = Enum.Material.Metal,
		Parent = workshopFolder,
	})

	local pedRing = makePart({
		Name = "ChampionPedestalRing",
		Size = Vector3.new(10.8, 0.25, 10.8),
		Position = Vector3.new(19.5, 19.45, 61.5),
		Color = Color3.fromRGB(255, 210, 65),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = workshopFolder,
	})
	pedRing.CanQuery = false
	pedRing.CanTouch = false

	local spot = Instance.new("PointLight")
	spot.Color = Color3.fromRGB(255, 225, 125)
	spot.Brightness = 1.4
	spot.Range = 20
	spot.Parent = ped

	local signGui = Instance.new("BillboardGui")
	signGui.Name = "ChampionSignGui"
	signGui.Size = UDim2.fromOffset(240, 46)
	signGui.StudsOffset = Vector3.new(0, 7.6, 0)
	signGui.MaxDistance = 120
	signGui.Parent = ped

	local signLbl = Instance.new("TextLabel")
	signLbl.Name = "ChampionSignLabel"
	signLbl.Size = UDim2.fromScale(1, 1)
	signLbl.BackgroundColor3 = Color3.fromRGB(20, 26, 40)
	signLbl.BackgroundTransparency = 0.16
	signLbl.Font = Enum.Font.GothamBlack
	signLbl.TextScaled = true
	signLbl.TextColor3 = Color3.fromRGB(255, 225, 85)
	signLbl.Text = "XE QUÁN QUÂN PHÒNG\nĐang chờ kỷ lục đầu tiên..."
	signLbl.Parent = signGui
end

function CanyonTrackBuilder.UpdateChampionShowcase(info: ChampionShowcaseInfo?)
	local world = Workspace:FindFirstChild("CanyonWorld") :: Folder?
	local workshopFolder = if world then world:FindFirstChild("WorkshopBays") else nil
	local ped = if workshopFolder then workshopFolder:FindFirstChild("ChampionPedestal") else nil
	if not workshopFolder or not ped then
		return
	end

	local nextDigest = if info then info.Digest else "__EMPTY__"
	if nextDigest == lastChampionShowcaseDigest then
		return
	end
	lastChampionShowcaseDigest = nextDigest

	local oldReplica = workshopFolder:FindFirstChild("ChampionCartReplica")
	if oldReplica then
		oldReplica:Destroy()
	end

	local signGui = ped:FindFirstChild("ChampionSignGui")
	local signLbl = if signGui then signGui:FindFirstChild("ChampionSignLabel") :: TextLabel? else nil

	if not info or #info.Blueprint < 3 then
		if signLbl then
			signLbl.Text = "ROOM CHAMPION / QUÁN QUÂN PHÒNG\nWaiting for first record..."
			signLbl.TextColor3 = Color3.fromRGB(255, 225, 85)
		end
		return
	end

	if signLbl then
		local vipPrefix = if info.IsVIP then "[VIP] " else ""
		local spdSuffix = if info.BestFinishTimeSec > 0 then string.format(" | ⚡%.1fs", info.BestFinishTimeSec) else ""
		local likesVal = math.floor(info.LikesCount or 0)
		local likeSuffix = if likesVal > 0 then string.format(" | ♥%d", likesVal) else ""
		signLbl.Text = string.format("CHAMPION: %s%s\n%dM%s%s", vipPrefix, info.DisplayName, math.floor(info.BestMeters), spdSuffix, likeSuffix)
		signLbl.TextColor3 = if info.IsVIP then Color3.fromRGB(255, 225, 75) else Color3.fromRGB(130, 240, 255)
	end

	local replica = Instance.new("Model")
	replica.Name = "ChampionCartReplica"

	local minCol, maxCol, minRow = GameConfig.GRID_COLS, 1, GameConfig.GRID_ROWS
	for _, cell in ipairs(info.Blueprint) do
		if type(cell) == "table" and #cell >= 3 then
			local c, r = cell[1], cell[2]
			if c < minCol then
				minCol = c
			end
			if c > maxCol then
				maxCol = c
			end
			if r < minRow then
				minRow = r
			end
		end
	end
	local midCol = (minCol + maxCol) * 0.5
	local scale = 0.48
	local cellS = GameConfig.CELL_SIZE_STUDS * scale
	local width = GameConfig.CART_WIDTH_STUDS * scale
	-- Đặt độ cao chuẩn theo cỡ bánh (không cạ vòng vàng bệ trưng bày) & xoay +55° hướng góc 3/4 đẹp nhất về EngineerSpawn!
	local baseY = if info.HasMonsterWheels then 20.85 else 20.55
	local baseCF = CFrame.new(19.5, baseY, 61.5) * CFrame.Angles(0, math.rad(55), 0)

	local function addReplicaPart(name: string, size: Vector3, localCF: CFrame, col: Color3, mat: Enum.Material, shape: Enum.PartType?)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = baseCF * localCF
		if shape then
			p.Shape = shape
		end
		p.Color = col
		p.Material = mat
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Parent = replica
	end

	for _, cell in ipairs(info.Blueprint) do
		if type(cell) == "table" and #cell >= 3 then
			local c, r, t = cell[1], cell[2], cell[3]
			local lPos = Vector3.new(0, (r - minRow) * cellS, (c - midCol) * cellS)
			if t == GameConfig.CELL_TYPES.Frame then
				addReplicaPart("RepFrame", Vector3.new(width, cellS, cellS), CFrame.new(lPos), info.MaterialColor, info.MaterialEnum, nil)
			elseif t == GameConfig.CELL_TYPES.Seat then
				addReplicaPart("RepSeat", Vector3.new(width * 0.75, cellS, cellS * 1.1), CFrame.new(lPos), Color3.fromRGB(58, 130, 215), Enum.Material.SmoothPlastic, nil)
			elseif t == GameConfig.CELL_TYPES.Thruster then
				addReplicaPart("RepThruster", Vector3.new(width * 0.65, cellS * 0.85, cellS * 1.15), CFrame.new(lPos), Color3.fromRGB(220, 60, 40), Enum.Material.Metal, nil)
			elseif t == GameConfig.CELL_TYPES.MagnetBlock then
				addReplicaPart("RepMagnet", Vector3.new(width * 0.72, cellS * 0.92, cellS * 0.92), CFrame.new(lPos), Color3.fromRGB(205, 65, 225), Enum.Material.Neon, nil)
			elseif t == GameConfig.CELL_TYPES.BumperBlock then
				addReplicaPart("RepBumper", Vector3.new(width, cellS * 1.04, cellS * 1.06), CFrame.new(lPos), Color3.fromRGB(225, 135, 45), Enum.Material.DiamondPlate, nil)
			elseif t == GameConfig.CELL_TYPES.SpringBlock then
				addReplicaPart("RepSpring", Vector3.new(width * 0.72, cellS * 0.94, cellS * 0.94), CFrame.new(lPos), Color3.fromRGB(165, 245, 75), Enum.Material.Neon, nil)
			elseif t == GameConfig.CELL_TYPES.GliderWing then
				local wingSpan = 4.2 * scale
				for _, side in ipairs({ -1, 1 }) do
					local wOff = Vector3.new(side * (width * 0.5 + wingSpan * 0.45), 0.15 * scale, 0)
					addReplicaPart(
						"RepWing",
						Vector3.new(wingSpan, 0.24 * scale, cellS * 0.95),
						CFrame.new(lPos + wOff) * CFrame.Angles(0, 0, side * math.rad(7)),
						Color3.fromRGB(95, 205, 255),
						Enum.Material.SmoothPlastic,
						nil
					)
				end
			elseif t == GameConfig.CELL_TYPES.Wheel then
				local wheelDia = if info.HasMonsterWheels then (cellS * 2.35) else (cellS * 1.75)
				local wheelThick = (if info.HasMonsterWheels then 1.35 else 0.95) * scale
				for _, side in ipairs({ -1, 1 }) do
					local aOff = Vector3.new(side * (width * 0.5 + wheelThick * 0.55), -0.35 * scale, 0)
					addReplicaPart(
						"RepWheel",
						Vector3.new(wheelThick, wheelDia, wheelDia),
						CFrame.new(lPos + aOff),
						Color3.fromRGB(42, 46, 54),
						Enum.Material.SmoothPlastic,
						Enum.PartType.Cylinder
					)
				end
			end
		end
	end

	replica.Parent = workshopFolder
end

function CanyonTrackBuilder.UpdateGlobalLeaderboard(entries: { GlobalLeaderboardRowEntry })
	local world = Workspace:FindFirstChild("CanyonWorld") :: Folder?
	local workshopFolder = if world then world:FindFirstChild("WorkshopBays") else nil
	local gBoard = if workshopFolder then workshopFolder:FindFirstChild("GlobalLeaderboardBoard") else nil
	local gGui = if gBoard then gBoard:FindFirstChild("GlobalSurfaceGui") else nil
	local gBg = if gGui then gGui:FindFirstChild("GlobalBoardFrame") else nil
	if not gBg then
		return
	end

	local gHeader = gBg:FindFirstChild("GlobalHeaderLabel") :: TextLabel?
	if gHeader then
		gHeader.BackgroundColor3 = Color3.fromRGB(26, 62, 94)
		gHeader.TextColor3 = Color3.fromRGB(125, 240, 255)
		gHeader.Text = "GLOBAL TOP 10 — BEST DISTANCE (M) / XA NHẤT"
	end

	for rank = 1, 10 do
		local gRow = gBg:FindFirstChild("GlobalRow_" .. tostring(rank)) :: TextLabel?
		if gRow then
			local item = entries[rank]
			if item then
				local name = item.DisplayName
				if #name > 14 then
					name = string.sub(name, 1, 13) .. "."
				end
				gRow.Text = string.format(" #%d  %-14s | %4d M", rank, name, math.floor(item.BestMeters))
			else
				gRow.Text = string.format(" #%d  ---", rank)
			end
		end
	end
end

function CanyonTrackBuilder.UpdateGlobalSpeedrunLeaderboard(entries: { GlobalSpeedrunRowEntry })
	local world = Workspace:FindFirstChild("CanyonWorld") :: Folder?
	local workshopFolder = if world then world:FindFirstChild("WorkshopBays") else nil
	local gBoard = if workshopFolder then workshopFolder:FindFirstChild("GlobalLeaderboardBoard") else nil
	local gGui = if gBoard then gBoard:FindFirstChild("GlobalSurfaceGui") else nil
	local gBg = if gGui then gGui:FindFirstChild("GlobalBoardFrame") else nil
	if not gBg then
		return
	end

	local gHeader = gBg:FindFirstChild("GlobalHeaderLabel") :: TextLabel?
	if gHeader then
		gHeader.BackgroundColor3 = Color3.fromRGB(76, 38, 112)
		gHeader.TextColor3 = Color3.fromRGB(255, 225, 95)
		gHeader.Text = "GLOBAL TOP 10 — SPEEDRUN 1,000M"
	end

	for rank = 1, 10 do
		local gRow = gBg:FindFirstChild("GlobalRow_" .. tostring(rank)) :: TextLabel?
		if gRow then
			local item = entries[rank]
			if item then
				local name = item.DisplayName
				if #name > 13 then
					name = string.sub(name, 1, 12) .. "."
				end
				gRow.Text = string.format(" #%d  %-13s | %6.2fs", rank, name, item.BestFinishTimeSec)
			else
				gRow.Text = string.format(" #%d  ---", rank)
			end
		end
	end
end

function CanyonTrackBuilder.UpdateWorkshopLeaderboard(entries: { LeaderboardRowEntry })
	local world = Workspace:FindFirstChild("CanyonWorld") :: Folder?
	local workshopFolder = if world then world:FindFirstChild("WorkshopBays") else nil
	local board = if workshopFolder then workshopFolder:FindFirstChild("WorkshopLeaderboardBoard") else nil
	local sGui = if board then board:FindFirstChild("LeaderboardSurfaceGui") else nil
	local bg = if sGui then sGui:FindFirstChild("BoardFrame") else nil
	if not bg then
		return
	end

	local colHeader = bg:FindFirstChild("ColumnsLabel") :: TextLabel?
	if colHeader then
		colHeader.Text = "RANK | ENGINEER / KỸ SƯ     | BEST M | SPEED  | RUNS"
	end

	for rank = 1, 5 do
		local rowLbl = bg:FindFirstChild("Row_" .. tostring(rank)) :: TextLabel?
		if rowLbl then
			rowLbl.TextSize = 20
			local item = entries[rank]
			if item then
				local vipTag = if item.IsVIP then "[VIP] " else ""
				local displayName = vipTag .. item.DisplayName
				if #displayName > 16 then
					displayName = string.sub(displayName, 1, 15) .. "."
				end
				local speedText = if item.BestFinishTimeSec > 0
					then string.format("%.1fs", item.BestFinishTimeSec)
					else "--"
				rowLbl.Text = string.format(
					"  #%d | %-16s | %4dM | %-6s | %d",
					rank,
					displayName,
					math.floor(item.BestMeters),
					speedText,
					math.floor(item.TotalLaunches)
				)
			else
				rowLbl.Text = string.format("  #%d   |   (Chưa có kỷ lục)", rank)
			end
		end
	end
end

function CanyonTrackBuilder.SetupLighting()
	Lighting.ClockTime = 14.2
	Lighting.Brightness = 2.45
	Lighting.Ambient = Color3.fromRGB(98, 114, 134)
	Lighting.OutdoorAmbient = Color3.fromRGB(132, 148, 168)
	Lighting.ColorShift_Top = Color3.fromRGB(255, 246, 228)
	Lighting.EnvironmentDiffuseScale = 0.65
	Lighting.EnvironmentSpecularScale = 0.85
	Lighting.GlobalShadows = true

	local atmo = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmo.Density = 0.22
	atmo.Offset = 0.2
	atmo.Glare = 0.35
	atmo.Haze = 1.6
	atmo.Color = Color3.fromRGB(190, 225, 255)
	atmo.Decay = Color3.fromRGB(130, 165, 210)
	atmo.Parent = Lighting

	local sky = Lighting:FindFirstChild("CanyonSky") :: Sky?
	if not sky then
		sky = Instance.new("Sky")
		if sky then
			sky.Name = "CanyonSky"
			sky.SunAngularSize = 18
			sky.StarCount = 1200
			sky.Parent = Lighting
		end
	end

	local sunRays = Lighting:FindFirstChild("CanyonSunRays") :: SunRaysEffect?
	if not sunRays then
		sunRays = Instance.new("SunRaysEffect")
		if sunRays then
			sunRays.Name = "CanyonSunRays"
			sunRays.Intensity = 0.08
			sunRays.Spread = 0.65
			sunRays.Parent = Lighting
		end
	end
end

local function makeScenicPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	col: Color3,
	mat: Enum.Material,
	transparency: number?,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	if shape then
		p.Shape = shape
	end
	p.Color = col
	p.Material = mat
	if transparency then
		p.Transparency = transparency
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function attachArchSign(beam: Part, title: string, accent: Color3)
	local sGui = Instance.new("SurfaceGui")
	sGui.Name = "ArchBannerGui"
	sGui.Face = Enum.NormalId.Back
	sGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sGui.PixelsPerStud = 24
	sGui.LightInfluence = 0.15
	sGui.Parent = beam

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(14, 20, 32)
	bg.BackgroundTransparency = 0.12
	bg.BorderSizePixel = 0
	bg.Parent = sGui

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -16, 1, -8)
	lbl.Position = UDim2.fromOffset(8, 4)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextScaled = true
	lbl.TextColor3 = accent
	lbl.Text = title
	lbl.Parent = bg
end

-- Update 3.0: Cảnh quan 3D 5 Quần Xã, Cổng Vòm Xưởng & 5 Cổng Mốc Khổng Lồ (100% ngoài biên |X|>=29 hoặc trên cao Y>=19, 0 ảnh hưởng va chạm!)
local function populateScenicEnvironment(world: Folder)
	if world:FindFirstChild("ScenicProps") then
		return
	end
	local scenicFolder = Instance.new("Folder")
	scenicFolder.Name = "ScenicProps"
	scenicFolder.Parent = world

	-- A. Cổng Vòm Xuất Phát Xưởng Đỉnh Đồi (Z = +5.5) + 2 Tháp Đèn Pha + Vạch An Toàn
	for _, side in ipairs({ -1, 1 }) do
		makeScenicPart(
			scenicFolder,
			"WorkshopArchPillar",
			Vector3.new(3.6, 26, 4.2),
			CFrame.new(side * 29.5, 29, 5.5),
			Color3.fromRGB(54, 64, 82),
			Enum.Material.Metal,
			nil,
			nil
		)
		makeScenicPart(
			scenicFolder,
			"WorkshopArchGlow",
			Vector3.new(0.8, 22, 1.0),
			CFrame.new(side * 27.6, 29, 5.5),
			Color3.fromRGB(75, 225, 255),
			Enum.Material.Neon,
			nil,
			nil
		)
		-- Tháp đèn pha rọi xưởng tại Z = +42
		makeScenicPart(
			scenicFolder,
			"WorkshopLightTower",
			Vector3.new(2.2, 19, 2.2),
			CFrame.new(side * 29.2, 27.5, 42),
			Color3.fromRGB(62, 70, 84),
			Enum.Material.Metal,
			nil,
			nil
		)
		local lampHead = makeScenicPart(
			scenicFolder,
			"WorkshopLampHead",
			Vector3.new(3.2, 1.8, 5.4),
			CFrame.new(side * 27.8, 36.8, 42),
			Color3.fromRGB(255, 245, 205),
			Enum.Material.Neon,
			nil,
			nil
		)
		local ptLight = Instance.new("PointLight")
		ptLight.Color = Color3.fromRGB(255, 245, 220)
		ptLight.Brightness = 1.4
		ptLight.Range = 54
		ptLight.Parent = lampHead
	end
	local startBeam = makeScenicPart(
		scenicFolder,
		"WorkshopLaunchArchBeam",
		Vector3.new(63, 4.4, 4.4),
		CFrame.new(0, 41.2, 5.5),
		Color3.fromRGB(36, 46, 66),
		Enum.Material.Metal,
		nil,
		nil
	)
	attachArchSign(startBeam, "DRAW & WELD 1,000M — LAUNCH NOW! / PHÓNG NGAY!", Color3.fromRGB(110, 240, 255))

	-- Vạch sọc an toàn Vàng-Đen dọc mép dốc phóng Xưởng
	for stripe = -5, 5 do
		makeScenicPart(
			scenicFolder,
			"LaunchEdgeStripe",
			Vector3.new(4.2, 0.14, 1.8),
			CFrame.new(stripe * 4.8, 18.08, 6.2),
			if stripe % 2 == 0 then Color3.fromRGB(245, 195, 45) else Color3.fromRGB(32, 36, 44),
			Enum.Material.SmoothPlastic,
			nil,
			nil
		)
	end

	-- B. Khung Trụ Thép & Bảng SurfaceGui Rực Rỡ Cho 5 Cổng Mốc (200M / 400M / 600M / 800M / 1,000M)
	local gateSpecs = {
		{ M = 200, Title = "200M — BROKEN BRIDGES / CẦU GÃY VỰC SÂU (NITRO!)", Color = Color3.fromRGB(75, 230, 255) },
		{ M = 400, Title = "400M — CRUSHERS & ICE SHORTCUT (RIGHT!) / CẦU BĂNG", Color = Color3.fromRGB(175, 130, 255) },
		{ M = 600, Title = "600M — LAVA CANYON & AIR GATES / KHE DUNG NHAM", Color = Color3.fromRGB(255, 118, 52) },
		{ M = 800, Title = "800M — FINAL SPRINT / ĐẠI LỘ NƯỚC RÚT 1,000M!", Color = Color3.fromRGB(255, 220, 72) },
		{ M = 1000, Title = "★ 1,000M — VICTORY PODIUM / ĐÀI VINH QUANG! ★", Color = Color3.fromRGB(95, 255, 155) },
	}
	for _, g in ipairs(gateSpecs) do
		local gz = -g.M * GameConfig.STUDS_PER_METER
		for _, side in ipairs({ -1, 1 }) do
			makeScenicPart(
				scenicFolder,
				"MilestonePillar_" .. tostring(g.M),
				Vector3.new(3.4, 26, 3.8),
				CFrame.new(side * 29.4, 11, gz),
				Color3.fromRGB(48, 56, 72),
				Enum.Material.Metal,
				nil,
				nil
			)
			makeScenicPart(
				scenicFolder,
				"MilestoneGlow_" .. tostring(g.M),
				Vector3.new(0.85, 22, 1.0),
				CFrame.new(side * 27.6, 11, gz),
				g.Color,
				Enum.Material.Neon,
				nil,
				nil
			)
		end
		local signBeam = makeScenicPart(
			scenicFolder,
			"MilestoneSignBeam_" .. tostring(g.M),
			Vector3.new(58, 3.8, 2.2),
			CFrame.new(0, 20.6, gz),
			Color3.fromRGB(28, 36, 52),
			Enum.Material.Metal,
			nil,
			nil
		)
		attachArchSign(signBeam, g.Title, g.Color)
	end

	-- Vòm Cúp Hoàng Kim Khổng Lồ đứng thẳng (xoay Z 90° chuẩn trục Cylinder Roblox!) ngay sau Vạch Đích 1,000M (Z = -3026)
	makeScenicPart(
		scenicFolder,
		"VictoryTrophyBase",
		Vector3.new(18, 4, 10),
		CFrame.new(0, 20, -3026),
		Color3.fromRGB(42, 52, 68),
		Enum.Material.Metal,
		nil,
		nil
	)
	makeScenicPart(
		scenicFolder,
		"VictoryTrophyCup",
		Vector3.new(11, 8.5, 8.5),
		CFrame.new(0, 27.5, -3026) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(255, 212, 60),
		Enum.Material.Neon,
		nil,
		Enum.PartType.Cylinder
	)

	-- C. Cảnh Quan 2 Bên Hẻm Núi 5 Quần Xã (Tất cả nằm ngoài |X| >= 30.5 tạo chiều sâu tốc độ siêu mượt!)
	-- Khu 1 (0-200M): Vách đá sa thạch xếp tầng + Cụm cây thông + Cọc đèn dẫn đường
	for i = 1, 8 do
		local zPos = -65 - (i - 1) * 68
		for _, side in ipairs({ -1, 1 }) do
			local rockH = 26 + ((i * 7 + (if side > 0 then 5 else 0)) % 22)
			makeScenicPart(
				scenicFolder,
				"Zone1Mesa_" .. tostring(i),
				Vector3.new(16, rockH, 24),
				CFrame.new(side * 40, rockH * 0.5 - 4, zPos),
				Color3.fromRGB(168, 106, 70),
				Enum.Material.Sandstone,
				nil,
				nil
			)
			-- Cây thông 2 tầng trên đỉnh vách đá
			local treeY = rockH - 4
			makeScenicPart(
				scenicFolder,
				"Zone1PineTrunk",
				Vector3.new(2.2, 6, 2.2),
				CFrame.new(side * 37, treeY + 3, zPos),
				Color3.fromRGB(98, 66, 44),
				Enum.Material.Wood,
				nil,
				nil
			)
			makeScenicPart(
				scenicFolder,
				"Zone1PineCrown1",
				Vector3.new(9, 6.5, 9),
				CFrame.new(side * 37, treeY + 8, zPos),
				Color3.fromRGB(48, 128, 70),
				Enum.Material.Grass,
				nil,
				nil
			)
			makeScenicPart(
				scenicFolder,
				"Zone1PineCrown2",
				Vector3.new(6, 5.5, 6),
				CFrame.new(side * 37, treeY + 13.5, zPos),
				Color3.fromRGB(62, 152, 84),
				Enum.Material.Grass,
				nil,
				nil
			)
			-- Cọc đèn dẫn hướng trên tường hẻm núi
			makeScenicPart(
				scenicFolder,
				"Zone1GuideLight",
				Vector3.new(1.4, 3.2, 1.4),
				CFrame.new(side * 28.5, 21.6, zPos),
				Color3.fromRGB(255, 200, 75),
				Enum.Material.Neon,
				nil,
				nil
			)
		end
	end

	-- Khu 2 (200-400M): Trụ cầu treo khổng lồ cắm sâu xuống vực + dây cáp kim loại
	for i = 1, 6 do
		local zPos = -645 - (i - 1) * 95
		for _, side in ipairs({ -1, 1 }) do
			makeScenicPart(
				scenicFolder,
				"Zone2BridgeTower_" .. tostring(i),
				Vector3.new(4.2, 82, 4.6),
				CFrame.new(side * 31.2, -13, zPos),
				Color3.fromRGB(74, 86, 104),
				Enum.Material.Metal,
				nil,
				nil
			)
			makeScenicPart(
				scenicFolder,
				"Zone2TowerBeacon",
				Vector3.new(2.2, 2.2, 2.2),
				CFrame.new(side * 31.2, 29.2, zPos),
				Color3.fromRGB(85, 235, 255),
				Enum.Material.Neon,
				nil,
				nil
			)
			-- Cáp treo nghiêng từ đỉnh tháp cầu xuống mép cầu
			makeScenicPart(
				scenicFolder,
				"Zone2BridgeCable",
				Vector3.new(0.6, 0.6, 46),
				CFrame.new(side * 30.2, 14.5, zPos - 20) * CFrame.Angles(math.rad(-32), 0, 0),
				Color3.fromRGB(165, 185, 205),
				Enum.Material.Metal,
				nil,
				nil
			)
		end
	end

	-- Khu 3 (400-600M): Thạch nhũ băng khổng lồ bên phải (dẫn mắt Đường Tắt Băng) & trụ đá thép bên trái
	for i = 1, 7 do
		local zPos = -1245 - (i - 1) * 78
		local iceH = 22 + (i % 3) * 8
		makeScenicPart(
			scenicFolder,
			"Zone3IceSpire_" .. tostring(i),
			Vector3.new(6.5, iceH, 7.5),
			CFrame.new(35.5, iceH * 0.5 + 2, zPos) * CFrame.Angles(0, 0, math.rad(-14)),
			Color3.fromRGB(120, 235, 255),
			Enum.Material.Neon,
			0.18,
			nil
		)
		makeScenicPart(
			scenicFolder,
			"Zone3IceOuter_" .. tostring(i),
			Vector3.new(12, iceH + 10, 14),
			CFrame.new(44, iceH * 0.5, zPos + 12),
			Color3.fromRGB(185, 238, 255),
			Enum.Material.Ice,
			nil,
			nil
		)
		makeScenicPart(
			scenicFolder,
			"Zone3LeftCrag_" .. tostring(i),
			Vector3.new(14, 30 + (i % 4) * 6, 18),
			CFrame.new(-39, 12, zPos),
			Color3.fromRGB(78, 76, 88),
			Enum.Material.Slate,
			nil,
			nil
		)
	end

	-- Khu 4 (600-800M): Vách núi lửa Obsidian + Thác Dung Nham cam rực + 3 Vòm Đá Cao (Y = 38)
	for i = 1, 7 do
		local zPos = -1840 - (i - 1) * 82
		for _, side in ipairs({ -1, 1 }) do
			makeScenicPart(
				scenicFolder,
				"Zone4VolcanoCliff_" .. tostring(i),
				Vector3.new(16, 44, 24),
				CFrame.new(side * 41, 18, zPos),
				Color3.fromRGB(36, 30, 42),
				Enum.Material.Basalt,
				nil,
				nil
			)
			makeScenicPart(
				scenicFolder,
				"Zone4LavaFall_" .. tostring(i),
				Vector3.new(2.2, 34, 4.5),
				CFrame.new(side * 32.2, 14, zPos),
				Color3.fromRGB(255, 92, 24),
				Enum.Material.Neon,
				nil,
				nil
			)
		end
	end
	for _, archZ in ipairs({ -1920, -2110, -2300 }) do
		makeScenicPart(
			scenicFolder,
			"Zone4VolcanoArch",
			Vector3.new(66, 5.5, 11),
			CFrame.new(0, 38, archZ),
			Color3.fromRGB(44, 34, 48),
			Enum.Material.Basalt,
			nil,
			nil
		)
		makeScenicPart(
			scenicFolder,
			"Zone4ArchLavaVein",
			Vector3.new(52, 1.2, 1.8),
			CFrame.new(0, 35.1, archZ),
			Color3.fromRGB(255, 105, 30),
			Enum.Material.Neon,
			nil,
			nil
		)
	end

	-- Khu 5 (800-1,000M): Hàng cột đèn chiến thắng Vàng-Lục dẫn thẳng về Đài Vinh Quang!
	for i = 1, 7 do
		local zPos = -2465 - (i - 1) * 78
		for _, side in ipairs({ -1, 1 }) do
			makeScenicPart(
				scenicFolder,
				"Zone5VictoryPylon_" .. tostring(i),
				Vector3.new(2.6, 22, 2.6),
				CFrame.new(side * 30.8, 10, zPos),
				Color3.fromRGB(48, 62, 58),
				Enum.Material.Metal,
				nil,
				nil
			)
			makeScenicPart(
				scenicFolder,
				"Zone5VictoryLight_" .. tostring(i),
				Vector3.new(1.4, 12, 1.4),
				CFrame.new(side * 29.2, 14, zPos),
				if i % 2 == 0 then Color3.fromRGB(255, 220, 72) else Color3.fromRGB(90, 255, 150),
				Enum.Material.Neon,
				nil,
				nil
			)
		end
	end
end

local function ensureFinishStopWall(world: Folder)
	local trackFolder = world:FindFirstChild("TrackSections") :: Folder?
	if not trackFolder or trackFolder:FindFirstChild("FinishStopWall") then
		return
	end
	makePart({
		Name = "FinishStopWall",
		Size = Vector3.new(54, 18, 4),
		Position = Vector3.new(0, 7.5, -3058),
		Color = Color3.fromRGB(70, 225, 130),
		Material = Enum.Material.Neon,
		Transparency = 0.2,
		Parent = trackFolder,
	})
end

function CanyonTrackBuilder.BuildWorld(): Folder
	CanyonTrackBuilder.SetupLighting()

	local existing = Workspace:FindFirstChild("CanyonWorld") :: Folder?
	if existing then
		populateSkyBoltRings(existing)
		populateIceCanyonShortcut(existing)
		populateAirBoostGates(existing)
		populateWorkshopLeaderboard(existing)
		populateChampionShowcase(existing)
		populateScenicEnvironment(existing)
		ensureFinishStopWall(existing)
		return existing
	end

	local world = Instance.new("Folder")
	world.Name = "CanyonWorld"
	world.Parent = Workspace

	local workshopFolder = Instance.new("Folder")
	workshopFolder.Name = "WorkshopBays"
	workshopFolder.Parent = world

	local trackFolder = Instance.new("Folder")
	trackFolder.Name = "TrackSections"
	trackFolder.Parent = world

	local hazardsFolder = Instance.new("Folder")
	hazardsFolder.Name = "TrackHazards"
	hazardsFolder.Parent = world

	local boostsFolder = Instance.new("Folder")
	boostsFolder.Name = "BoostStrips"
	boostsFolder.Parent = world

	-- 1. Sân Xưởng Đóng Xe Trên Đỉnh Đồi (Mặt trên Y = 18.0, Z từ +5 đến +75)
	makePart({
		Name = "WorkshopPlateau",
		Size = Vector3.new(54, 4, 70),
		Position = Vector3.new(0, 16, 40),
		Color = Color3.fromRGB(72, 82, 96),
		Material = Enum.Material.Concrete,
		Parent = workshopFolder,
	})

	local spawnLoc = Instance.new("SpawnLocation")
	spawnLoc.Name = "EngineerSpawn"
	spawnLoc.Anchored = true
	spawnLoc.Neutral = true
	spawnLoc.Size = Vector3.new(16, 1, 12)
	spawnLoc.Position = Vector3.new(0, 18.5, 64)
	spawnLoc.Color = Color3.fromRGB(65, 175, 235)
	spawnLoc.Material = Enum.Material.Neon
	spawnLoc.Transparency = 0.35
	spawnLoc.Parent = workshopFolder

	for bayIdx = 1, 8 do
		local colIdx = ((bayIdx - 1) % 4) + 1
		local rowIdx = math.floor((bayIdx - 1) / 4)
		local bx = -18.0 + (colIdx - 1) * 12.0
		local bz = 18.0 + rowIdx * 24.0
		local bayPad = makePart({
			Name = "LaunchBay_" .. tostring(bayIdx),
			Size = Vector3.new(8.8, 0.2, 16),
			Position = Vector3.new(bx, 18.1, bz),
			Color = Color3.fromRGB(235, 175, 45),
			Material = Enum.Material.DiamondPlate,
			Parent = workshopFolder,
		})
		bayPad:SetAttribute("BayIndex", bayIdx)
	end

	-- Tường chắn hai bên lòng đường đua chính (Rộng 54 studs: X từ -27 đến +27)
	for _, side in ipairs({ -1, 1 }) do
		makePart({
			Name = "CanyonSideWall",
			Size = Vector3.new(3, 24, 3060),
			Position = Vector3.new(side * 28.5, 8, -1490),
			Color = Color3.fromRGB(118, 86, 62),
			Material = Enum.Material.Sandstone,
			Parent = trackFolder,
		})
	end

	-- 2. KHU 1 (0M -> 200M | Z: +5 -> -600): Dốc Phóng Khớp Mượt Từ Y=18.0 Xuống Y=0.0
	makePart({
		Name = "MainLaunchRamp",
		Size = Vector3.new(54, 3, 128),
		CFrame = CFrame.new(0, 7.52, -57.7) * CFrame.Angles(math.rad(-8.19), 0, 0),
		Color = Color3.fromRGB(85, 90, 100),
		Material = Enum.Material.Asphalt,
		Parent = trackFolder,
	})

	makePart({
		Name = "Biome1_ValleyRoad",
		Size = Vector3.new(54, 3, 490),
		Position = Vector3.new(0, -1.5, -355),
		Color = Color3.fromRGB(78, 82, 90),
		Material = Enum.Material.Asphalt,
		Parent = trackFolder,
	})

	for bump = 1, 5 do
		makePart({
			Name = "SpeedBump_" .. tostring(bump),
			Size = Vector3.new(52, 1.1, 3.2),
			Position = Vector3.new(0, 0.3, -180 - bump * 75),
			Color = Color3.fromRGB(235, 175, 40),
			Material = Enum.Material.Concrete,
			Parent = trackFolder,
		})
	end

	-- 3. KHU 2 (200M -> 400M | Z: -600 -> -1200): 3 Cầu Gãy Vực Sâu (Khe vực 18 studs + Đệm Tăng Tốc Toàn Mặt Cầu + Dốc 19 độ!)
	for seg = 0, 2 do
		local zStart = -600 - seg * 200
		-- Mặt cầu dài 178 studs (từ zStart đến zStart - 178)
		makePart({
			Name = "Biome2_Deck_" .. tostring(seg),
			Size = Vector3.new(54, 3, 178),
			Position = Vector3.new(0, -1.5, zStart - 89),
			Color = Color3.fromRGB(128, 95, 65),
			Material = Enum.Material.WoodPlanks,
			Parent = trackFolder,
		})

		-- Đệm Tăng Tốc Neon phủ kín chiều ngang mặt cầu trước thềm dốc (Z từ zStart - 137 đến zStart - 161)
		local strip = makePart({
			Name = "RampBoostStrip_" .. tostring(seg),
			Size = Vector3.new(52, 0.25, 24),
			Position = Vector3.new(0, 0.08, zStart - 149),
			Color = Color3.fromRGB(85, 235, 255),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = boostsFolder,
		})
		strip:SetAttribute("BoostTargetSpeed", GameConfig.VEHICLE.RampBoostStripTargetSpeed)

		-- Mũi dốc phóng 19 độ dài 22 studs (Mép phóng tại zStart - 182, đáp sang zStart - 200 => Khe vực chuẩn 18 studs!)
		makePart({
			Name = "JumpRamp_" .. tostring(seg),
			Size = Vector3.new(54, 2.4, 22),
			CFrame = CFrame.new(0, 2.1, zStart - 171.5) * CFrame.Angles(math.rad(19), 0, 0),
			Color = Color3.fromRGB(235, 115, 35),
			Material = Enum.Material.Neon,
			Parent = trackFolder,
		})
	end

	-- 4. KHU 3 (400M -> 600M | Z: -1200 -> -1800): Bãi Đá Hộc & 4 Trục Nghiền Xoay Đập Khối Xe!
	makePart({
		Name = "Biome3_CrusherRoad",
		Size = Vector3.new(54, 3, 600),
		Position = Vector3.new(0, -1.5, -1500),
		Color = Color3.fromRGB(95, 92, 98),
		Material = Enum.Material.Slate,
		Parent = trackFolder,
	})

	for rIdx = 1, 10 do
		local rx = ((rIdx * 13) % 38) - 19
		local rz = -1240 - rIdx * 52
		local rock = makePart({
			Name = "BoulderHazard_" .. tostring(rIdx),
			Size = Vector3.new(6.5, 4.2, 5.5),
			Position = Vector3.new(rx, 2.0, rz),
			Color = Color3.fromRGB(115, 105, 98),
			Material = Enum.Material.Rock,
			Parent = hazardsFolder,
		})
		rock:SetAttribute("HazardDamage", 32)
	end

	for cIdx = 1, 4 do
		local cz = -1290 - (cIdx - 1) * 135
		local roller = makePart({
			Name = "CrusherBar_" .. tostring(cIdx),
			Size = Vector3.new(26, 3.2, 3.2),
			Position = Vector3.new(if cIdx % 2 == 0 then 11 else -11, 3.6, cz),
			Color = Color3.fromRGB(215, 50, 50),
			Material = Enum.Material.Metal,
			Parent = hazardsFolder,
		})
		roller:SetAttribute("IsSpinner", true)
		roller:SetAttribute("HazardDamage", 48)
	end

	-- 5. KHU 4 (600M -> 800M | Z: -1800 -> -2400): Khe Dung Nham Nóng Chảy
	makePart({
		Name = "Biome4_ObsidianRoad",
		Size = Vector3.new(54, 3, 600),
		Position = Vector3.new(0, -1.5, -2100),
		Color = Color3.fromRGB(48, 42, 52),
		Material = Enum.Material.Basalt,
		Parent = trackFolder,
	})

	for lIdx = 1, 5 do
		local lz = -1860 - (lIdx - 1) * 108
		local lava = makePart({
			Name = "LavaStrip_" .. tostring(lIdx),
			Size = Vector3.new(34, 0.7, 14),
			Position = Vector3.new(if lIdx % 2 == 0 then -8 else 8, 0.35, lz),
			Color = Color3.fromRGB(255, 85, 20),
			Material = Enum.Material.Neon,
			Parent = hazardsFolder,
		})
		lava:SetAttribute("HazardDamage", 55)
	end

	-- 6. KHU 5 (800M -> 1000M | Z: -2400 -> -3040): Đại Lộ Nước Rút & Cổng Đích 1,000M
	makePart({
		Name = "Biome5_FinalStretch",
		Size = Vector3.new(54, 3, 660),
		Position = Vector3.new(0, -1.5, -2730),
		Color = Color3.fromRGB(65, 110, 82),
		Material = Enum.Material.Asphalt,
		Parent = trackFolder,
	})

	for mIdx = 1, 5 do
		local meters = mIdx * 200
		local mz = -meters * GameConfig.STUDS_PER_METER
		local isGoal = (mIdx == 5)
		makePart({
			Name = "MilestoneArch_" .. tostring(meters),
			Size = Vector3.new(54, 2.2, 2.4),
			Position = Vector3.new(0, 16.5, mz),
			Color = if isGoal then Color3.fromRGB(85, 250, 130) else Color3.fromRGB(255, 205, 75),
			Material = Enum.Material.Neon,
			CanCollide = false,
			Parent = trackFolder,
		})
	end

	populateSkyBoltRings(world)
	populateIceCanyonShortcut(world)
	populateAirBoostGates(world)
	populateWorkshopLeaderboard(world)
	populateChampionShowcase(world)
	populateScenicEnvironment(world)
	ensureFinishStopWall(world)

	return world
end

return CanyonTrackBuilder
