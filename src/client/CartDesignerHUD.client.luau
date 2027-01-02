--!strict
-- Giao diện Bảng Vẽ Đóng Xe 2D -> 3D (12x7) v2.3 Cross-Audited Hardened:
-- 1. Hỗ trợ Vuốt Liên Tục 1 Ngón Tay trên Mobile (iOS/Android) qua toạ độ thực AbsolutePosition/AbsoluteSize (bất chấp UIScale!).
-- 2. Chống kẹt nút GIỮ NITRO [F] khi ngón tay trượt ra ngoài nút cảm ứng hoặc mất tiêu điểm cửa sổ!
-- 3. Cụm 4 nút dưới thu gọn 392px để dành trọn khoảng trống 2 góc dưới cho cụm phím Lái Xe VehicleSeat mặc định của Roblox Mobile!
-- 4. Tự khôi phục Bản vẽ xe tự chế gần nhất của người chơi từ DataStore (SavedBlueprint) & hiển thị trực tiếp số dư Ốc Vít Vàng.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Localization = require(Shared:WaitForChild("Localization"))
local RemotesInit = require(Shared:WaitForChild("RemotesInit"))
local HudLayout = require(script.Parent:WaitForChild("HudLayout"))
local WaypointController = require(script.Parent:WaitForChild("WaypointController"))

local currentLang: Localization.LangCode = Localization.GetClientLang(localPlayer)
localPlayer:SetAttribute("PreferredLang", currentLang)
local function tr(viText: string, enText: string): string
	return if currentLang == "vi" then viText else enText
end

local gui = Instance.new("ScreenGui")
gui.Name = "DrawWeldCartHUD"
gui.ResetOnSpawn = false
gui.Parent = playerGui

local uiScale = Instance.new("UIScale")
uiScale.Parent = gui

local settingsModalRef: Frame? = nil
local titleCardRef: Frame? = nil
local bottomRowRef: Frame? = nil
local driveSkillRowRef: Frame? = nil
local topBarRef: Frame? = nil
local settingsBtnRef: TextButton? = nil
local langToggleBtnRef: TextButton? = nil
local progressTrackRef: Frame? = nil
local flipBtnRef: TextButton? = nil
local springBtnRef: TextButton? = nil
local minTapConstraints: { UISizeConstraint } = {}

local function refreshResponsiveScale()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local vp = cam.ViewportSize
	local minRatio = math.min(vp.X / 920, vp.Y / 530)
	uiScale.Scale = math.clamp(minRatio, 0.68, 1.05)

	local layout = HudLayout.compute(vp.X / uiScale.Scale, vp.Y / uiScale.Scale, UserInputService.TouchEnabled, 0, uiScale.Scale)
	if topBarRef then
		topBarRef.Size = UDim2.fromOffset(layout.topBar.w, layout.topBar.h)
	end
	if settingsBtnRef then
		settingsBtnRef.Size = UDim2.fromOffset(layout.minTap, layout.minTap)
		settingsBtnRef.Position = UDim2.new(1, -6, 0, 8)
	end
	if langToggleBtnRef then
		langToggleBtnRef.Size = UDim2.fromOffset(layout.minTap, layout.minTap)
		langToggleBtnRef.Position = UDim2.new(1, -(6 + layout.minTap + 6), 0, 8)
	end
	if progressTrackRef then
		progressTrackRef.Position = UDim2.fromOffset(10, layout.topBar.h - 14)
		progressTrackRef.Size = UDim2.fromOffset(math.max(120, layout.topBar.w - 20), 8)
	end
	if settingsModalRef then
		settingsModalRef.Size = UDim2.fromOffset(layout.settingsModal.w, layout.settingsModal.h)
	end
	if titleCardRef then
		titleCardRef.Size = UDim2.fromOffset(layout.titleCard.w, layout.titleCard.h)
	end
	if bottomRowRef then
		bottomRowRef.Size = UDim2.fromOffset(layout.bottomRow.w, layout.bottomRow.h)
	end
	if driveSkillRowRef then
		driveSkillRowRef.Size = UDim2.fromOffset(layout.driveSkillRow.w, layout.driveSkillRow.h)
		driveSkillRowRef.Position = UDim2.new(0.5, 0, 1, -(14 + layout.bottomRow.h + 8))
	end
	if flipBtnRef then
		flipBtnRef.Size = UDim2.fromOffset(128, layout.driveSkillRow.h)
	end
	if springBtnRef then
		springBtnRef.Size = UDim2.fromOffset(128, layout.driveSkillRow.h)
	end
	for _, cstr in ipairs(minTapConstraints) do
		cstr.MinSize = Vector2.new(layout.minTap, layout.minTap)
	end
end

local cameraConn: RBXScriptConnection? = nil
local function bindCameraViewport()
	if cameraConn then
		cameraConn:Disconnect()
		cameraConn = nil
	end
	local cam = Workspace.CurrentCamera
	if cam then
		refreshResponsiveScale()
		cameraConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(refreshResponsiveScale)
	end
end
Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCameraViewport)
bindCameraViewport()

local function addCorner(obj: GuiObject, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = obj
end

local function addGlossGradient(obj: GuiObject, topCol: Color3, botCol: Color3): UIGradient
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new(topCol, botCol)
	g.Parent = obj
	return g
end

-- Hệ thống Âm Thanh Phản Hồi UI/Xưởng, Nhạc Nền Động & Tắt Tiếng Toàn Cục qua SoundService:PlayLocalSound!
local uiSfxMuted = false
local musicMuted = false
local bgmVolumeScale = 1.0
local sfxVolumeScale = 1.0
local reduceMotion = false
local graphicsQuality = 2
local lastLocalGraphicsChangeClock = 0
localPlayer:SetAttribute("AudioMuted", false)
localPlayer:SetAttribute("MusicMuted", false)
localPlayer:SetAttribute("BgmVolumeScale", bgmVolumeScale)
localPlayer:SetAttribute("SfxVolumeScale", sfxVolumeScale)
localPlayer:SetAttribute("ReduceMotion", reduceMotion)
localPlayer:SetAttribute("GraphicsQuality", graphicsQuality)
local lastSfxClock: { [string]: number } = {}
local uiSfxMap: { [string]: Sound } = {}
local uiSfxBaseVol: { [string]: number } = {}
local uiSfxDefaultSpeed: { [string]: number } = {}
do
	local sfxFolder = Instance.new("Folder")
	sfxFolder.Name = "WorkshopUiSfx"
	sfxFolder.Parent = SoundService
	local defs = {
		{ Key = "Paint", Id = GameConfig.SOUNDS.UiPaint, Vol = 0.22, Speed = 1.8 },
		{ Key = "Erase", Id = GameConfig.SOUNDS.UiErase, Vol = 0.18, Speed = 1.6 },
		{ Key = "Click", Id = GameConfig.SOUNDS.UiClick, Vol = 0.2, Speed = 2.15 },
		{ Key = "Reward", Id = GameConfig.SOUNDS.UiReward, Vol = 0.42, Speed = 1.35 },
	}
	for _, d in ipairs(defs) do
		local s = Instance.new("Sound")
		s.Name = "Sfx_" .. d.Key
		s.SoundId = d.Id
		s.Volume = d.Vol
		s.PlaybackSpeed = d.Speed
		s.Parent = sfxFolder
		uiSfxMap[d.Key] = s
		uiSfxBaseVol[d.Key] = d.Vol
		uiSfxDefaultSpeed[d.Key] = d.Speed
	end
end

local function playUiSfx(kind: string, pitchOverride: number?)
	if uiSfxMuted or sfxVolumeScale <= 0 then
		return
	end
	local snd = uiSfxMap[kind]
	if not snd then
		return
	end
	local now = os.clock()
	local minGap = if kind == "Reward" then 0.25 else 0.045
	if lastSfxClock[kind] and (now - lastSfxClock[kind]) < minGap then
		return
	end
	lastSfxClock[kind] = now
	snd.Volume = (uiSfxBaseVol[kind] or 0.2) * sfxVolumeScale
	snd.PlaybackSpeed = pitchOverride or uiSfxDefaultSpeed[kind] or 1.0
	SoundService:PlayLocalSound(snd)
end

-- 1. Thanh Đồng Hồ Đua Xe 1,000M Cạnh Trên + Thanh Tiến Độ 5 Khu Địa Hình
local topBar = Instance.new("Frame")
topBarRef = topBar
topBar.AnchorPoint = Vector2.new(0.5, 0)
topBar.Position = UDim2.new(0.5, 0, 0, 6)
topBar.Size = UDim2.fromOffset(498, 78)
topBar.BackgroundColor3 = Color3.fromRGB(18, 22, 30)
topBar.BackgroundTransparency = 0.14
topBar.Parent = gui
addCorner(topBar, 12)

local topStroke = Instance.new("UIStroke")
topStroke.Color = Color3.fromRGB(75, 185, 245)
topStroke.Thickness = 1.5
topStroke.Parent = topBar

local distHeader = Instance.new("TextLabel")
distHeader.Position = UDim2.fromOffset(12, 4)
distHeader.Size = UDim2.new(1, -112, 0, 22)
distHeader.BackgroundTransparency = 1
distHeader.Font = Enum.Font.GothamBold
distHeader.TextScaled = true
distHeader.TextColor3 = Color3.fromRGB(255, 225, 105)
distHeader.Text = tr("QUÃNG ĐƯỜNG: 0 / 1000M  |  Xưởng Đóng Xe", "DISTANCE: 0 / 1000M  |  Workshop")
distHeader.Parent = topBar

local settingsBtn = Instance.new("TextButton")
settingsBtn.Name = "SettingsButton"
settingsBtn.AnchorPoint = Vector2.new(1, 0)
settingsBtn.Position = UDim2.new(1, -6, 0, 10)
settingsBtn.Size = UDim2.fromOffset(44, 44)
settingsBtn.BackgroundColor3 = Color3.fromRGB(62, 78, 108)
settingsBtn.Font = Enum.Font.GothamBlack
settingsBtn.TextSize = 18
settingsBtn.TextColor3 = Color3.fromRGB(238, 248, 255)
settingsBtn.Text = "⚙"
settingsBtn.Parent = topBar
addCorner(settingsBtn, 8)
local settingsSizeCstr = Instance.new("UISizeConstraint")
settingsSizeCstr.MinSize = Vector2.new(44, 44)
settingsSizeCstr.Parent = settingsBtn
table.insert(minTapConstraints, settingsSizeCstr)
settingsBtnRef = settingsBtn

local distHeaderConstraint = Instance.new("UITextSizeConstraint")
distHeaderConstraint.MinTextSize = 9
distHeaderConstraint.MaxTextSize = 14
distHeaderConstraint.Parent = distHeader

local speedAndBlocksLbl = Instance.new("TextLabel")
speedAndBlocksLbl.Position = UDim2.fromOffset(10, 30)
speedAndBlocksLbl.Size = UDim2.fromOffset(146, 28)
speedAndBlocksLbl.BackgroundColor3 = Color3.fromRGB(30, 36, 48)
speedAndBlocksLbl.Font = Enum.Font.GothamBold
speedAndBlocksLbl.TextScaled = true
speedAndBlocksLbl.TextColor3 = Color3.fromRGB(185, 230, 255)
speedAndBlocksLbl.Text = tr("TỐC ĐỘ: 0  |  KHỐI: 0", "SPEED: 0  |  BLK: 0")
speedAndBlocksLbl.Parent = topBar
addCorner(speedAndBlocksLbl, 7)

local speedLblCstr = Instance.new("UITextSizeConstraint")
speedLblCstr.MinTextSize = 9
speedLblCstr.MaxTextSize = 12
speedLblCstr.Parent = speedAndBlocksLbl

local nitroLbl = Instance.new("TextLabel")
nitroLbl.Position = UDim2.fromOffset(160, 30)
nitroLbl.Size = UDim2.fromOffset(118, 28)
nitroLbl.BackgroundColor3 = Color3.fromRGB(38, 28, 24)
nitroLbl.Font = Enum.Font.GothamBold
nitroLbl.TextScaled = true
nitroLbl.TextColor3 = Color3.fromRGB(255, 165, 65)
nitroLbl.Text = "NITRO: 100%"
nitroLbl.Parent = topBar
addCorner(nitroLbl, 7)

local nitroLblConstraint = Instance.new("UITextSizeConstraint")
nitroLblConstraint.MinTextSize = 9
nitroLblConstraint.MaxTextSize = 12
nitroLblConstraint.Parent = nitroLbl

local boltsHudLbl = Instance.new("TextLabel")
boltsHudLbl.Position = UDim2.fromOffset(282, 30)
boltsHudLbl.Size = UDim2.fromOffset(108, 28)
boltsHudLbl.BackgroundColor3 = Color3.fromRGB(44, 38, 22)
boltsHudLbl.Font = Enum.Font.GothamBold
boltsHudLbl.TextScaled = true
boltsHudLbl.TextColor3 = Color3.fromRGB(255, 215, 75)
boltsHudLbl.Text = tr("ỐC VÍT: ...", "BOLTS: ...")
boltsHudLbl.Parent = topBar
addCorner(boltsHudLbl, 7)

local boltsHudCstr = Instance.new("UITextSizeConstraint")
boltsHudCstr.MinTextSize = 9
boltsHudCstr.MaxTextSize = 12
boltsHudCstr.Parent = boltsHudLbl

local langToggleBtn = Instance.new("TextButton")
langToggleBtn.Name = "LanguageToggleButton"
langToggleBtn.AnchorPoint = Vector2.new(1, 0)
langToggleBtn.Position = UDim2.new(1, -56, 0, 10)
langToggleBtn.Size = UDim2.fromOffset(44, 44)
langToggleBtn.BackgroundColor3 = Color3.fromRGB(52, 88, 132)
langToggleBtn.Font = Enum.Font.GothamBlack
langToggleBtn.TextSize = 13
langToggleBtn.TextColor3 = Color3.fromRGB(235, 248, 255)
langToggleBtn.Text = string.upper(currentLang)
langToggleBtn.Parent = topBar
addCorner(langToggleBtn, 8)
local langSizeCstr = Instance.new("UISizeConstraint")
langSizeCstr.MinSize = Vector2.new(44, 44)
langSizeCstr.Parent = langToggleBtn
table.insert(minTapConstraints, langSizeCstr)
langToggleBtnRef = langToggleBtn

-- Thanh Tiến Độ 5 Khu Địa Hình (0M -> 1,000M)
local progressTrack = Instance.new("Frame")
progressTrackRef = progressTrack
progressTrack.Name = "BiomeProgressTrack"
progressTrack.Position = UDim2.fromOffset(10, 64)
progressTrack.Size = UDim2.fromOffset(478, 8)
progressTrack.BackgroundColor3 = Color3.fromRGB(26, 30, 42)
progressTrack.BorderSizePixel = 0
progressTrack.Parent = topBar
addCorner(progressTrack, 4)

local biomeSegmentColors = {
	Color3.fromRGB(95, 115, 140),
	Color3.fromRGB(225, 125, 45),
	Color3.fromRGB(90, 200, 240),
	Color3.fromRGB(225, 70, 45),
	Color3.fromRGB(65, 210, 115),
}
for segIdx, segCol in ipairs(biomeSegmentColors) do
	local seg = Instance.new("Frame")
	seg.Position = UDim2.fromScale((segIdx - 1) * 0.2, 0)
	seg.Size = UDim2.new(0.2, -1, 1, 0)
	seg.BackgroundColor3 = segCol
	seg.BackgroundTransparency = 0.55
	seg.BorderSizePixel = 0
	seg.Parent = progressTrack
end

local progressFill = Instance.new("Frame")
progressFill.Name = "ProgressFill"
progressFill.Size = UDim2.fromScale(0, 1)
progressFill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
progressFill.BackgroundTransparency = 0.14
progressFill.BorderSizePixel = 0
progressFill.ZIndex = 2
progressFill.Parent = progressTrack
addCorner(progressFill, 4)
addGlossGradient(progressFill, Color3.fromRGB(255, 240, 115), Color3.fromRGB(255, 165, 45))

local cartDot = Instance.new("Frame")
cartDot.Name = "CartProgressDot"
cartDot.AnchorPoint = Vector2.new(0.5, 0.5)
cartDot.Position = UDim2.fromScale(0, 0.5)
cartDot.Size = UDim2.fromOffset(10, 10)
cartDot.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
cartDot.ZIndex = 3
cartDot.Parent = progressTrack
addCorner(cartDot, 5)

local pbTick = Instance.new("Frame")
pbTick.Name = "PersonalBestTick"
pbTick.AnchorPoint = Vector2.new(0.5, 0.5)
pbTick.Position = UDim2.fromScale(0, 0.5)
pbTick.Size = UDim2.fromOffset(3, 12)
pbTick.BackgroundColor3 = Color3.fromRGB(255, 220, 65)
pbTick.BorderSizePixel = 0
pbTick.Visible = false
pbTick.ZIndex = 4
pbTick.Parent = progressTrack
addCorner(pbTick, 1)

-- 2. Banner Thông Báo Kỷ Lục & Thu Hoạch Ốc Vít Vàng
local bannerLbl = Instance.new("TextLabel")
bannerLbl.AnchorPoint = Vector2.new(0.5, 0)
bannerLbl.Position = UDim2.new(0.5, 0, 0, 86)
bannerLbl.Size = UDim2.fromOffset(515, 36)
bannerLbl.BackgroundColor3 = Color3.fromRGB(22, 24, 34)
bannerLbl.BackgroundTransparency = 0.2
bannerLbl.Font = Enum.Font.GothamBold
bannerLbl.TextSize = 13
bannerLbl.TextWrapped = true
bannerLbl.TextColor3 = Color3.fromRGB(255, 230, 125)
bannerLbl.Text = tr(
	string.format("[%s] Nhập mã GLOBAL31 (+120 Vít) & FRONT30 (+150 Vít), bật OVERDRIVE x1.6!", Localization.GetUpdateTitle("vi")),
	string.format("[%s] Redeem GLOBAL31 (+120 Bolts) & FRONT30 (+150 Bolts), try OVERDRIVE x1.6!", Localization.GetUpdateTitle("en"))
)
bannerLbl.ZIndex = 25
bannerLbl.Parent = gui
addCorner(bannerLbl, 8)

local bannerSlideTweenInfo = TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local alertSeq = 0
local function showBanner(msg: string, col: Color3?)
	alertSeq += 1
	local cur = alertSeq
	bannerLbl.Visible = true
	bannerLbl.Text = msg
	bannerLbl.TextColor3 = col or Color3.fromRGB(255, 230, 125)
	bannerLbl.Position = UDim2.new(0.5, 0, 0, 72)
	TweenService:Create(bannerLbl, bannerSlideTweenInfo, { Position = UDim2.new(0.5, 0, 0, 86) }):Play()
	task.delay(5.5, function()
		if alertSeq == cur then
			bannerLbl.Visible = false
		end
	end)
end

-- 2b. Thẻ Tổng Kết Chuyến Đi (RunSummaryCard — Đặt bên trái dưới Menu tránh đè PlayerList/leaderstats & drawBoard!)
local summaryCard = Instance.new("Frame")
summaryCard.Name = "RunSummaryCard"
summaryCard.AnchorPoint = Vector2.new(0, 0)
summaryCard.Position = UDim2.new(0, 10, 0, 92)
summaryCard.Size = UDim2.fromOffset(210, 182)
summaryCard.BackgroundColor3 = Color3.fromRGB(16, 22, 32)
summaryCard.BackgroundTransparency = 0.08
summaryCard.Visible = false
summaryCard.ZIndex = 18
summaryCard.Parent = gui
addCorner(summaryCard, 11)

local summaryStroke = Instance.new("UIStroke")
summaryStroke.Color = Color3.fromRGB(255, 215, 75)
summaryStroke.Thickness = 1.6
summaryStroke.Parent = summaryCard

local summaryHeader = Instance.new("TextLabel")
summaryHeader.Position = UDim2.fromOffset(10, 4)
summaryHeader.Size = UDim2.new(1, -38, 0, 24)
summaryHeader.BackgroundTransparency = 1
summaryHeader.Font = Enum.Font.GothamBlack
summaryHeader.TextScaled = true
summaryHeader.TextXAlignment = Enum.TextXAlignment.Left
summaryHeader.TextColor3 = Color3.fromRGB(255, 225, 85)
summaryHeader.Text = tr("TỔNG KẾT CHUYẾN ĐI", "RUN SUMMARY")
summaryHeader.ZIndex = 19
summaryHeader.Parent = summaryCard

local summaryHeaderC = Instance.new("UITextSizeConstraint")
summaryHeaderC.MinTextSize = 9
summaryHeaderC.MaxTextSize = 13
summaryHeaderC.Parent = summaryHeader

local closeSummaryBtn = Instance.new("TextButton")
closeSummaryBtn.AnchorPoint = Vector2.new(1, 0)
closeSummaryBtn.Position = UDim2.new(1, -6, 0, 5)
closeSummaryBtn.Size = UDim2.fromOffset(22, 20)
closeSummaryBtn.BackgroundColor3 = Color3.fromRGB(165, 55, 55)
closeSummaryBtn.Font = Enum.Font.GothamBold
closeSummaryBtn.TextSize = 11
closeSummaryBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
closeSummaryBtn.Text = "X"
closeSummaryBtn.ZIndex = 19
closeSummaryBtn.Parent = summaryCard
addCorner(closeSummaryBtn, 5)
closeSummaryBtn.Activated:Connect(function()
	summaryCard.Visible = false
end)

local summaryLines: { TextLabel } = {}
for idx = 1, 5 do
	local line = Instance.new("TextLabel")
	line.Name = "SummaryLine_" .. tostring(idx)
	line.Position = UDim2.fromOffset(10, 30 + (idx - 1) * 23)
	line.Size = UDim2.new(1, -20, 0, 21)
	line.BackgroundTransparency = 1
	line.Font = Enum.Font.GothamBold
	line.TextScaled = true
	line.TextXAlignment = Enum.TextXAlignment.Left
	line.TextColor3 = Color3.fromRGB(220, 236, 250)
	line.Text = ""
	line.ZIndex = 19
	line.Parent = summaryCard

	local cstr = Instance.new("UITextSizeConstraint")
	cstr.MinTextSize = 8
	cstr.MaxTextSize = 11
	cstr.Parent = line

	summaryLines[idx] = line
end

local lastInvitePromptClock = 0
local function promptInviteFriends()
	local now = os.clock()
	if (now - lastInvitePromptClock) < 1.5 then
		return
	end
	lastInvitePromptClock = now
	playUiSfx("Click", 2.05)
	task.spawn(function()
		local okCan, canInvite = pcall(function()
			return SocialService:CanSendGameInviteAsync(localPlayer)
		end)
		if okCan and canInvite then
			local okPrompt = pcall(function()
				SocialService:PromptGameInvite(localPlayer)
			end)
			if not okPrompt then
				showBanner(tr("Không thể mở bảng mời bạn bè lúc này!", "Could not open friend invite prompt right now!"), Color3.fromRGB(255, 185, 95))
			end
		else
			showBanner(tr("Tính năng Mời Bạn Bè khả dụng khi chơi trực tuyến trên Roblox!", "Friend Invites are available when playing live on Roblox!"), Color3.fromRGB(130, 220, 255))
		end
	end)
end

local inviteSummaryBtn = Instance.new("TextButton")
inviteSummaryBtn.Name = "InviteFriendsSummaryButton"
inviteSummaryBtn.Position = UDim2.fromOffset(10, 150)
inviteSummaryBtn.Size = UDim2.new(1, -20, 0, 24)
inviteSummaryBtn.BackgroundColor3 = Color3.fromRGB(40, 145, 110)
inviteSummaryBtn.Font = Enum.Font.GothamBold
inviteSummaryBtn.TextScaled = true
inviteSummaryBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
inviteSummaryBtn.Text = tr("👥 MỜI BẠN CÙNG ĐUA HÚT GIÓ", "👥 INVITE FRIENDS TO RACE")
inviteSummaryBtn.ZIndex = 19
inviteSummaryBtn.Parent = summaryCard
addCorner(inviteSummaryBtn, 6)
local invSumCstr = Instance.new("UITextSizeConstraint")
invSumCstr.MinTextSize = 8
invSumCstr.MaxTextSize = 11
invSumCstr.Parent = inviteSummaryBtn
inviteSummaryBtn.Activated:Connect(promptInviteFriends)

local summarySeq = 0
local lastSummaryData: { [string]: unknown }? = nil
local function showRunSummary(data: { [string]: unknown }, silentRefresh: boolean?)
	lastSummaryData = data
	if not silentRefresh then
		summarySeq += 1
	end
	local cur = summarySeq
	local meters = math.floor(tonumber(data.Meters) or 0)
	local bestM = math.floor(tonumber(data.BestMeters) or meters)
	local isNewRec = (data.IsNewRecord == true)
	local bolts = math.floor(tonumber(data.BoltsEarned) or 0)
	local rings = math.floor(tonumber(data.RingsCollected) or 0)
	local intact = math.floor(tonumber(data.BlocksIntact) or 0)
	local initBlocks = math.max(0, math.floor(tonumber(data.InitialBlocks) or 0))
	local elapsed = tonumber(data.ElapsedSec) or 0
	local finished = (data.Finished1000M == true)
	local bestTime = tonumber(data.BestFinishTimeSec) or 0
	local isNewSpeedrun = (data.IsNewSpeedrunRecord == true)
	local usedWarp = (data.UsedRocketWarp == true)
	local isOverdrive = (data.IsOverdrive == true)
	local maxAirCombo = math.floor(tonumber(data.MaxAirCombo) or 0)

	if finished then
		summaryHeader.Text = if isOverdrive then "OVERDRIVE 1,000M!!" else tr("CHINH PHỤC 1,000M!", "CONQUERED 1,000M!")
		summaryHeader.TextColor3 = if isOverdrive then Color3.fromRGB(255, 130, 75) else Color3.fromRGB(95, 250, 155)
		summaryStroke.Color = if isOverdrive then Color3.fromRGB(255, 95, 55) else Color3.fromRGB(85, 245, 145)
	elseif isNewRec then
		summaryHeader.Text = if isOverdrive then tr("KỶ LỤC OVERDRIVE!", "OVERDRIVE RECORD!") else tr("KỶ LỤC CÁ NHÂN MỚI!", "NEW PERSONAL BEST!")
		summaryHeader.TextColor3 = Color3.fromRGB(255, 225, 75)
		summaryStroke.Color = Color3.fromRGB(255, 215, 65)
	elseif isOverdrive then
		summaryHeader.Text = tr("TỔNG KẾT OVERDRIVE x1.6", "OVERDRIVE x1.6 SUMMARY")
		summaryHeader.TextColor3 = Color3.fromRGB(255, 145, 85)
		summaryStroke.Color = Color3.fromRGB(255, 105, 60)
	else
		summaryHeader.Text = tr("TỔNG KẾT CHUYẾN ĐI", "RUN SUMMARY")
		summaryHeader.TextColor3 = Color3.fromRGB(130, 225, 255)
		summaryStroke.Color = Color3.fromRGB(85, 185, 245)
	end

	local recTag = if isNewRec then tr(" [MỚI!]", " [NEW!]") else ""
	summaryLines[1].Text = string.format("%s: %dM%s", tr("Quãng đường", "Distance"), meters, recTag)
	summaryLines[1].TextColor3 = if isNewRec then Color3.fromRGB(255, 230, 105) else Color3.fromRGB(225, 240, 255)

	local timeSuffix = if isNewSpeedrun
		then tr(" [SPEEDRUN MỚI!]", " [NEW PB!]")
		elseif finished and usedWarp then " (Warp)"
		else ""
	summaryLines[2].Text = string.format("%s: %.2fs%s", tr("Thời gian", "Time"), elapsed, timeSuffix)
	summaryLines[2].TextColor3 = if isNewSpeedrun then Color3.fromRGB(115, 255, 175) else Color3.fromRGB(185, 225, 250)

	local comboStr = if maxAirCombo >= 2 then string.format(" (Combo x%d)", maxAirCombo) else ""
	if initBlocks > 0 then
		summaryLines[3].Text = string.format("%s: %d%s | %s: %d/%d", tr("Vòng", "Rings"), rings, comboStr, tr("Khối", "Blocks"), intact, initBlocks)
	else
		summaryLines[3].Text = string.format("%s: %d%s | %s", tr("Vòng", "Rings"), rings, comboStr, tr("Siêu Nhẹ", "Ultralight"))
	end
	summaryLines[3].TextColor3 = Color3.fromRGB(190, 220, 245)

	summaryLines[4].Text = string.format("%s: +%d %s", tr("Thu hoạch lượt này", "Bolts Earned"), bolts, tr("Vít", "Bolts"))
	summaryLines[4].TextColor3 = Color3.fromRGB(255, 215, 75)

	if bestTime > 0 then
		summaryLines[5].Text = string.format("%s: %.2fs | %s: %dM", tr("Kỷ lục 1000M", "1000M PB"), bestTime, tr("Xa", "Best"), bestM)
	else
		summaryLines[5].Text = string.format("%s: %d / %dM", tr("Kỷ lục xa nhất", "Best Distance"), bestM, GameConfig.TARGET_DISTANCE_M)
	end
	summaryLines[5].TextColor3 = Color3.fromRGB(150, 205, 235)

	if not silentRefresh then
		if finished or isNewRec or isNewSpeedrun then
			playUiSfx("Reward", 1.38)
		end
		summaryCard.Position = UDim2.new(0, -220, 0, 92)
		summaryCard.Visible = true
		TweenService:Create(summaryCard, TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.new(0, 10, 0, 92),
		}):Play()
		task.delay(7.5, function()
			if summarySeq == cur then
				summaryCard.Visible = false
			end
		end)
	end
end

-- 3. BẢNG VẼ THIẾT KẾ XE 2D (12 Cột x 7 Hàng) + Gara 3 Khe + Mã Chia Sẻ Bản Vẽ
local drawBoard = Instance.new("Frame")
drawBoard.Name = "BlueprintCanvasModal"
drawBoard.AnchorPoint = Vector2.new(0.5, 0.5)
drawBoard.Position = UDim2.new(0.5, 0, 0.52, 0)
drawBoard.Size = UDim2.fromOffset(470, 386)
drawBoard.BackgroundColor3 = Color3.fromRGB(16, 20, 28)
drawBoard.Visible = true
drawBoard.Parent = gui
addCorner(drawBoard, 14)

local boardStroke = Instance.new("UIStroke")
boardStroke.Color = Color3.fromRGB(85, 195, 255)
boardStroke.Thickness = 1.8
boardStroke.Parent = drawBoard

local boardTitle = Instance.new("TextLabel")
boardTitle.Position = UDim2.fromOffset(12, 3)
boardTitle.Size = UDim2.new(1, -188, 0, 24)
boardTitle.BackgroundTransparency = 1
boardTitle.Font = Enum.Font.GothamBold
boardTitle.TextScaled = true
boardTitle.TextXAlignment = Enum.TextXAlignment.Left
boardTitle.TextTruncate = Enum.TextTruncate.AtEnd
boardTitle.TextColor3 = Color3.fromRGB(130, 225, 255)
boardTitle.Text = tr("Mực 0/18 | ●0 🔥0 ▲0 Ω0 ◆0 ⬆0", "Ink 0/18 | ●0 🔥0 ▲0 Ω0 ◆0 ⬆0")
boardTitle.Parent = drawBoard

local boardTitleConstraint = Instance.new("UITextSizeConstraint")
boardTitleConstraint.MinTextSize = 8
boardTitleConstraint.MaxTextSize = 11
boardTitleConstraint.Parent = boardTitle

-- Cửa sổ Mẹo Thiết Kế 1 Chạm (?) cho Tân Thủ hiểu ngay 6 linh kiện & Đường Tắt Băng Giá 400M!
local guideModal = Instance.new("Frame")
guideModal.Name = "QuickTipsModal"
guideModal.AnchorPoint = Vector2.new(0.5, 0.5)
guideModal.Position = UDim2.new(0.5, 0, 0.52, 0)
guideModal.Size = UDim2.fromOffset(424, 286)
guideModal.BackgroundColor3 = Color3.fromRGB(14, 20, 32)
guideModal.Visible = false
guideModal.ZIndex = 22
guideModal.Parent = gui
addCorner(guideModal, 13)

local guideStroke = Instance.new("UIStroke")
guideStroke.Color = Color3.fromRGB(115, 225, 255)
guideStroke.Thickness = 1.6
guideStroke.Parent = guideModal

local guideTitle = Instance.new("TextLabel")
guideTitle.Position = UDim2.fromOffset(14, 6)
guideTitle.Size = UDim2.new(1, -54, 0, 26)
guideTitle.BackgroundTransparency = 1
guideTitle.Font = Enum.Font.GothamBlack
guideTitle.TextSize = 14
guideTitle.TextXAlignment = Enum.TextXAlignment.Left
guideTitle.TextColor3 = Color3.fromRGB(130, 235, 255)
guideTitle.Text = tr("MẸO CHẾ TẠO XE & BÍ KÍP 1,000M", "CART BUILDING & 1,000M TIPS")
guideTitle.ZIndex = 23
guideTitle.Parent = guideModal

local closeGuideBtn = Instance.new("TextButton")
closeGuideBtn.AnchorPoint = Vector2.new(1, 0)
closeGuideBtn.Position = UDim2.new(1, -8, 0, 6)
closeGuideBtn.Size = UDim2.fromOffset(26, 24)
closeGuideBtn.BackgroundColor3 = Color3.fromRGB(185, 55, 55)
closeGuideBtn.Font = Enum.Font.GothamBold
closeGuideBtn.TextSize = 12
closeGuideBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
closeGuideBtn.Text = "X"
closeGuideBtn.ZIndex = 23
closeGuideBtn.Parent = guideModal
addCorner(closeGuideBtn, 6)
closeGuideBtn.Activated:Connect(function()
	playUiSfx("Click", 1.9)
	guideModal.Visible = false
end)

local guideLinePairs = {
	{
		vi = "• HƯỚNG XE: Cột TRÁI = Đầu xe, Cột PHẢI = Đuôi xe (bấm ⇄ để lật nhanh, ◀▶▲▼ để dịch khung).",
		en = "• DIRECTION: LEFT = Front nose, RIGHT = Rear tail (use ⇄ to flip, ◀▶▲▼ to shift grid).",
	},
	{
		vi = "• LINH KIỆN CHÍNH: ■ Khung (giáp) | GHẾ (lái) | ● Bánh (tối đa 6) | 🔥 Nitro (bay vực, tối đa 4).",
		en = "• CORE PARTS: ■ Frame (armor) | SEAT (driver) | ● Wheels (max 6) | 🔥 Nitro (boost, max 4).",
	},
	{
		vi = "• KHỐI ĐẶC BIỆT: ▲ Cánh (max 4) | Ω Nam Châm (max 2) | ◆ Giáp (max 4, -55% dmg) | ⬆ Lò Xo (max 2, [E]/R1)!",
		en = "• SPECIALS: ▲ Glider (max 4) | Ω Magnet (max 2) | ◆ Bumper (max 4, -55% dmg) | ⬆ Spring (max 2, [E]/R1)!",
	},
	{
		vi = "• ĐƯỜNG TẮT & CỔNG BAY: Rẽ PHẢI ở 400M leo Cầu Băng (+80 Vít); phi Dốc Giữa ở 600M xuyên 2 Cổng Bay (+35% Nitro)!",
		en = "• SHORTCUT & AIR GATES: Keep RIGHT at 400M for Ice Shortcut (+80 Bolts); hit 600M center ramp for 2 Air Gates!",
	},
	{
		vi = "• ĐUA PHÒNG & OVERDRIVE: Bật 🔥 OD x1.6 (sát thương x1.65, thưởng x1.6 Vít!), ăn vòng kích Combo x4 & tặng 👍 Xe Top!",
		en = "• RACING & OVERDRIVE: Toggle 🔥 OD x1.6 (1.65x dmg, 1.6x Bolts!), chain Rings for Combo x4 & 👍 Like Top Cart!",
	},
	{
		vi = "• PHÍM TẮT PC & TAY CẦM: [B]/D-Pad Lên Vẽ | [F]/X Nitro | [E]/R1 Lò Xo | [G]/L1 Lật Xe | [R]/Y Về Xưởng | 🎵/🔊.",
		en = "• CONTROLS (PC/PAD): [B]/DPad-Up Draw | [F]/X Nitro | [E]/R1 Spring | [G]/L1 Flip | [R]/Y Workshop | 🎵/🔊.",
	},
}
local guideLabelRefs: { TextLabel } = {}
for idx, pair in ipairs(guideLinePairs) do
	local tl = Instance.new("TextLabel")
	tl.Position = UDim2.fromOffset(14, 38 + (idx - 1) * 40)
	tl.Size = UDim2.new(1, -28, 0, 36)
	tl.BackgroundColor3 = Color3.fromRGB(22, 30, 46)
	tl.Font = Enum.Font.GothamBold
	tl.TextSize = 11
	tl.TextWrapped = true
	tl.TextXAlignment = Enum.TextXAlignment.Left
	tl.TextColor3 = Color3.fromRGB(225, 240, 255)
	tl.Text = " " .. tr(pair.vi, pair.en)
	tl.ZIndex = 23
	tl.Parent = guideModal
	addCorner(tl, 7)
	guideLabelRefs[idx] = tl
end

local inviteHeaderBtn = Instance.new("TextButton")
inviteHeaderBtn.Name = "InviteFriendsHeaderButton"
inviteHeaderBtn.AnchorPoint = Vector2.new(1, 0)
inviteHeaderBtn.Position = UDim2.new(1, -148, 0, 4)
inviteHeaderBtn.Size = UDim2.fromOffset(24, 22)
inviteHeaderBtn.BackgroundColor3 = Color3.fromRGB(38, 138, 102)
inviteHeaderBtn.Font = Enum.Font.GothamBold
inviteHeaderBtn.TextSize = 11
inviteHeaderBtn.TextColor3 = Color3.fromRGB(240, 255, 248)
inviteHeaderBtn.Text = "👥"
inviteHeaderBtn.Parent = drawBoard
addCorner(inviteHeaderBtn, 6)
inviteHeaderBtn.Activated:Connect(promptInviteFriends)

local ghostHidden = false
local toggleGhostBtn = Instance.new("TextButton")
toggleGhostBtn.Name = "ToggleGhostButton"
toggleGhostBtn.AnchorPoint = Vector2.new(1, 0)
toggleGhostBtn.Position = UDim2.new(1, -120, 0, 4)
toggleGhostBtn.Size = UDim2.fromOffset(24, 22)
toggleGhostBtn.BackgroundColor3 = Color3.fromRGB(48, 128, 148)
toggleGhostBtn.Font = Enum.Font.GothamBold
toggleGhostBtn.TextSize = 11
toggleGhostBtn.TextColor3 = Color3.fromRGB(235, 250, 255)
toggleGhostBtn.Text = "👻"
toggleGhostBtn.Parent = drawBoard
addCorner(toggleGhostBtn, 6)
toggleGhostBtn.Activated:Connect(function()
	ghostHidden = not ghostHidden
	localPlayer:SetAttribute("HidePersonalGhost", ghostHidden)
	toggleGhostBtn.BackgroundColor3 = if ghostHidden then Color3.fromRGB(78, 72, 88) else Color3.fromRGB(48, 128, 148)
	toggleGhostBtn.TextTransparency = if ghostHidden then 0.45 else 0
	playUiSfx("Click", if ghostHidden then 1.85 else 2.25)
	showBanner(
		if ghostHidden
			then tr("Đã TẮT hiển thị Xe Bóng Ma Kỷ Lục (vẫn ghi kỷ lục ngầm)!", "Hid Personal Best Ghost (still recording new PBs!)")
			else tr("Đã BẬT hiển thị Xe Bóng Ma Kỷ Lục Speedrun!", "Personal Best Speedrun Ghost ENABLED!"),
		Color3.fromRGB(130, 235, 255)
	)
end)

local guideToggleBtn = Instance.new("TextButton")
guideToggleBtn.Name = "ToggleQuickTipsButton"
guideToggleBtn.AnchorPoint = Vector2.new(1, 0)
guideToggleBtn.Position = UDim2.new(1, -94, 0, 4)
guideToggleBtn.Size = UDim2.fromOffset(22, 22)
guideToggleBtn.BackgroundColor3 = Color3.fromRGB(48, 118, 178)
guideToggleBtn.Font = Enum.Font.GothamBlack
guideToggleBtn.TextSize = 12
guideToggleBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
guideToggleBtn.Text = "?"
guideToggleBtn.Parent = drawBoard
addCorner(guideToggleBtn, 6)
guideToggleBtn.Activated:Connect(function()
	playUiSfx("Click", 2.2)
	local nextVisible = not guideModal.Visible
	guideModal.Visible = nextVisible
	if nextVisible and settingsModalRef then
		settingsModalRef.Visible = false
	end
end)

local toggleMusicBtn = Instance.new("TextButton")
toggleMusicBtn.Name = "ToggleBgmButton"
toggleMusicBtn.AnchorPoint = Vector2.new(1, 0)
toggleMusicBtn.Position = UDim2.new(1, -66, 0, 4)
toggleMusicBtn.Size = UDim2.fromOffset(24, 22)
toggleMusicBtn.BackgroundColor3 = Color3.fromRGB(58, 92, 142)
toggleMusicBtn.Font = Enum.Font.GothamBold
toggleMusicBtn.TextSize = 11
toggleMusicBtn.TextColor3 = Color3.fromRGB(235, 248, 255)
toggleMusicBtn.Text = "🎵"
toggleMusicBtn.Parent = drawBoard
addCorner(toggleMusicBtn, 6)
toggleMusicBtn.Activated:Connect(function()
	musicMuted = not musicMuted
	localPlayer:SetAttribute("MusicMuted", musicMuted)
	toggleMusicBtn.BackgroundColor3 = if musicMuted then Color3.fromRGB(84, 62, 68) else Color3.fromRGB(58, 92, 142)
	toggleMusicBtn.TextTransparency = if musicMuted then 0.45 else 0
	playUiSfx("Click", if musicMuted then 1.8 else 2.25)
	showBanner(
		if musicMuted
			then tr("Đã TẮT Nhạc Nền Động (vẫn giữ nguyên âm thanh động cơ & UI)!", "Muted Background Music (engine & UI SFX stay ON!)")
			else tr("Đã BẬT Nhạc Nền Động!", "Dynamic Background Music ENABLED!"),
		Color3.fromRGB(130, 235, 255)
	)
end)

local muteSfxBtn = Instance.new("TextButton")
muteSfxBtn.Name = "ToggleUiSfxButton"
muteSfxBtn.AnchorPoint = Vector2.new(1, 0)
muteSfxBtn.Position = UDim2.new(1, -38, 0, 4)
muteSfxBtn.Size = UDim2.fromOffset(24, 22)
muteSfxBtn.BackgroundColor3 = Color3.fromRGB(45, 72, 108)
muteSfxBtn.Font = Enum.Font.GothamBold
muteSfxBtn.TextSize = 11
muteSfxBtn.TextColor3 = Color3.fromRGB(230, 245, 255)
muteSfxBtn.Text = "🔊"
muteSfxBtn.Parent = drawBoard
addCorner(muteSfxBtn, 6)
muteSfxBtn.Activated:Connect(function()
	uiSfxMuted = not uiSfxMuted
	localPlayer:SetAttribute("AudioMuted", uiSfxMuted)
	muteSfxBtn.Text = if uiSfxMuted then "🔇" else "🔊"
	muteSfxBtn.BackgroundColor3 = if uiSfxMuted then Color3.fromRGB(95, 55, 58) else Color3.fromRGB(45, 72, 108)
	if not uiSfxMuted then
		playUiSfx("Click", 2.15)
	end
end)

local closeBoardBtn = Instance.new("TextButton")
closeBoardBtn.AnchorPoint = Vector2.new(1, 0)
closeBoardBtn.Position = UDim2.new(1, -8, 0, 4)
closeBoardBtn.Size = UDim2.fromOffset(26, 22)
closeBoardBtn.BackgroundColor3 = Color3.fromRGB(185, 55, 55)
closeBoardBtn.Font = Enum.Font.GothamBold
closeBoardBtn.TextSize = 13
closeBoardBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
closeBoardBtn.Text = "X"
closeBoardBtn.Parent = drawBoard
addCorner(closeBoardBtn, 6)
closeBoardBtn.Activated:Connect(function()
	drawBoard.Visible = false
end)

local gridState: { { number } } = {}
local cellButtons: { { TextButton } } = {}
for c = 1, GameConfig.GRID_COLS do
	gridState[c] = {}
	cellButtons[c] = {}
	for r = 1, GameConfig.GRID_ROWS do
		gridState[c][r] = GameConfig.CELL_TYPES.Empty
	end
end

local currentBrush = GameConfig.CELL_TYPES.Frame
local maxBlockQuota = GameConfig.BASE_MAX_BLOCKS
local framePreviewColor = GameConfig.MATERIALS.Wood.Color
local assignedBayOrigin = Vector3.new(-18.0, 21.5, 18.0)
local hasMonsterWheels = false
local hasActiveCart = false
local personalBestMeters = 0
local bestFinishTimeSec = 0
local lastTelemetryMeters = 0
local lastTelemetryElapsed = 0
local shownRunHints: { [string]: boolean } = {}
local renderedPbMeters = -1
local pbBeatVisualActive = false
local hologramModel: Model? = nil
local personalBestModel: Model? = nil
local personalBestParts: { Part } = {}
local personalBestLabel: TextLabel? = nil
local resetLocalNitroState: ((boolean) -> ())? = nil
local isPointerDown = false
local userEditedCanvasBeforeSync = false
local initialBlueprintSynced = false
local selectedSlot = 1
local lastClientSlotSaveClock = 0
local savedSlots: { [number]: { { number } } } = {}
for slotIdx = 1, GameConfig.BLUEPRINT_SLOT_COUNT do
	savedSlots[slotIdx] = {}
end

local function clearBlueprintHologram()
	if hologramModel then
		hologramModel:Destroy()
		hologramModel = nil
	end
end

local function clearPersonalBestMarker()
	if personalBestModel then
		personalBestModel:Destroy()
		personalBestModel = nil
	end
	table.clear(personalBestParts)
	personalBestLabel = nil
	renderedPbMeters = -1
	pbBeatVisualActive = false
end

local function isOverBridgeGapZ(z: number): boolean
	return (z < -777 and z > -801) or (z < -977 and z > -1001) or (z < -1177 and z > -1201)
end

local function setPersonalBestMarkerBeaten(beaten: boolean)
	if pbBeatVisualActive == beaten then
		return
	end
	pbBeatVisualActive = beaten
	local col = if beaten then Color3.fromRGB(90, 250, 155) else Color3.fromRGB(255, 215, 65)
	for _, p in ipairs(personalBestParts) do
		if p.Parent then
			p.Color = col
		end
	end
	if personalBestLabel and personalBestLabel.Parent then
		personalBestLabel.Text = if beaten
			then tr(string.format("ĐÃ PHÁ KỶ LỤC CÁ NHÂN (%dM)!", personalBestMeters), string.format("NEW PERSONAL BEST (%dM)!", personalBestMeters))
			else tr(string.format("CỜ KỶ LỤC CỦA BẠN: %dM", personalBestMeters), string.format("YOUR RECORD FLAG: %dM", personalBestMeters))
		personalBestLabel.TextColor3 = if beaten then Color3.fromRGB(165, 255, 200) else Color3.fromRGB(255, 240, 165)
	end
	pbTick.BackgroundColor3 = col
end

-- Dựng Cờ Kỷ Lục Cá Nhân 3D cục bộ (0 độ trễ mạng, không va chạm) dọc đường đua tại đúng mét kỷ lục của riêng bạn!
local function refreshPersonalBestMarker(bestM: number)
	personalBestMeters = math.max(0, math.floor(bestM))
	if personalBestMeters >= 15 then
		pbTick.Visible = true
		pbTick.Position = UDim2.fromScale(math.clamp(personalBestMeters / GameConfig.TARGET_DISTANCE_M, 0, 1), 0.5)
		pbTick.BackgroundColor3 = if personalBestMeters >= GameConfig.TARGET_DISTANCE_M
			then Color3.fromRGB(90, 250, 155)
			else Color3.fromRGB(255, 220, 65)
	else
		pbTick.Visible = false
	end

	if personalBestMeters < 15 or personalBestMeters >= 995 then
		clearPersonalBestMarker()
		return
	end
	if renderedPbMeters == personalBestMeters and personalBestModel and personalBestModel.Parent then
		return
	end

	clearPersonalBestMarker()
	renderedPbMeters = personalBestMeters

	local markerZ = GameConfig.TRACK_START_Z - personalBestMeters * GameConfig.STUDS_PER_METER
	local roadY = if markerZ > -120.7 then math.clamp((markerZ + 120.7) / 125.7 * 18.0, 0, 18.0) else 0.0
	local goldCol = Color3.fromRGB(255, 215, 65)

	local model = Instance.new("Model")
	model.Name = "PersonalBestMarker"

	local function makeMarkerPart(name: string, size: Vector3, pos: Vector3, transparency: number): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Position = pos
		p.Color = goldCol
		p.Material = Enum.Material.Neon
		p.Transparency = transparency
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = model
		table.insert(personalBestParts, p)
		return p
	end

	for _, side in ipairs({ -1, 1 }) do
		makeMarkerPart(
			if side < 0 then "PBPillar_L" else "PBPillar_R",
			Vector3.new(0.85, 13.0, 0.85),
			Vector3.new(side * 25.8, roadY + 6.5, markerZ),
			0.18
		)
	end

	local topBeam = makeMarkerPart(
		"PBTopBeam",
		Vector3.new(52.4, 0.75, 0.75),
		Vector3.new(0, roadY + 12.6, markerZ),
		0.22
	)

	if not isOverBridgeGapZ(markerZ) then
		makeMarkerPart(
			"PBTrackLine",
			Vector3.new(51.0, 0.14, 0.6),
			Vector3.new(0, roadY + 0.12, markerZ),
			0.35
		)
	end

	local bb = Instance.new("BillboardGui")
	bb.Name = "PBLabelGui"
	bb.Size = UDim2.fromOffset(230, 42)
	bb.StudsOffset = Vector3.new(0, 3.2, 0)
	bb.MaxDistance = 280
	bb.AlwaysOnTop = false
	bb.Parent = topBeam

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundColor3 = Color3.fromRGB(22, 26, 38)
	lbl.BackgroundTransparency = 0.2
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextScaled = true
	lbl.TextColor3 = Color3.fromRGB(255, 240, 165)
	lbl.Text = tr(
		string.format("CỜ KỶ LỤC CỦA BẠN: %dM", personalBestMeters),
		string.format("YOUR RECORD FLAG: %dM", personalBestMeters)
	)
	lbl.Parent = bb
	addCorner(lbl, 8)
	personalBestLabel = lbl

	model.Parent = Workspace
	personalBestModel = model
end

-- Xem trước Hologram 3D mờ trên đúng bệ phóng LaunchBay theo thời gian thực khi người chơi vẽ (0 độ trễ mạng!)
local function refreshBlueprintHologram()
	if not drawBoard.Visible or hasActiveCart then
		clearBlueprintHologram()
		return
	end
	clearBlueprintHologram()

	local model = Instance.new("Model")
	model.Name = "LocalBlueprintHologram"
	local cellS = GameConfig.CELL_SIZE_STUDS
	local width = GameConfig.CART_WIDTH_STUDS

	local function makeHoloPart(name: string, size: Vector3, cf: CFrame, col: Color3, shape: Enum.PartType?, transparency: number?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		if shape then
			p.Shape = shape
		end
		p.Color = col
		p.Material = Enum.Material.ForceField
		p.Transparency = transparency or 0.42
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = model
		return p
	end

	local partCount = 0
	for c = 1, GameConfig.GRID_COLS do
		for r = 1, GameConfig.GRID_ROWS do
			local val = gridState[c][r]
			if val ~= GameConfig.CELL_TYPES.Empty then
				partCount += 1
				local localZ = (c - 6.5) * cellS
				local localY = (r - 1) * cellS
				local wPos = assignedBayOrigin + Vector3.new(0, localY, localZ)

				if val == GameConfig.CELL_TYPES.Frame then
					makeHoloPart("HoloFrame", Vector3.new(width, cellS, cellS), CFrame.new(wPos), framePreviewColor, nil, 0.46)
				elseif val == GameConfig.CELL_TYPES.Seat then
					makeHoloPart("HoloSeat", Vector3.new(width * 0.75, cellS, cellS * 1.1), CFrame.new(wPos), Color3.fromRGB(70, 185, 255), nil, 0.35)
				elseif val == GameConfig.CELL_TYPES.Thruster then
					makeHoloPart("HoloThruster", Vector3.new(width * 0.65, cellS * 0.85, cellS * 1.15), CFrame.new(wPos), Color3.fromRGB(245, 80, 50), nil, 0.35)
				elseif val == GameConfig.CELL_TYPES.MagnetBlock then
					makeHoloPart("HoloMagnet", Vector3.new(width * 0.72, cellS * 0.92, cellS * 0.92), CFrame.new(wPos), Color3.fromRGB(220, 85, 245), nil, 0.32)
				elseif val == GameConfig.CELL_TYPES.BumperBlock then
					makeHoloPart("HoloBumper", Vector3.new(width, cellS * 1.04, cellS * 1.06), CFrame.new(wPos), Color3.fromRGB(245, 155, 55), nil, 0.34)
				elseif val == GameConfig.CELL_TYPES.SpringBlock then
					makeHoloPart("HoloSpring", Vector3.new(width * 0.72, cellS * 0.94, cellS * 0.94), CFrame.new(wPos), Color3.fromRGB(165, 245, 75), nil, 0.32)
				elseif val == GameConfig.CELL_TYPES.GliderWing then
					local wingSpan = 4.2
					for _, side in ipairs({ -1, 1 }) do
						local wingOffset = Vector3.new(side * (width * 0.5 + wingSpan * 0.45), 0.15, 0)
						makeHoloPart(
							"HoloWing",
							Vector3.new(wingSpan, 0.24, cellS * 0.95),
							CFrame.new(wPos + wingOffset) * CFrame.Angles(0, 0, side * math.rad(7)),
							Color3.fromRGB(95, 215, 255),
							nil,
							0.36
						)
					end
				elseif val == GameConfig.CELL_TYPES.Wheel then
					local wheelDia = if hasMonsterWheels then (cellS * 2.35) else (cellS * 1.75)
					local wheelThick = if hasMonsterWheels then 1.35 else 0.95
					for _, side in ipairs({ -1, 1 }) do
						local axleOffset = Vector3.new(side * (width * 0.5 + wheelThick * 0.55), -0.35, 0)
						makeHoloPart(
							"HoloWheel",
							Vector3.new(wheelThick, wheelDia, wheelDia),
							CFrame.new(wPos + axleOffset),
							Color3.fromRGB(65, 225, 130),
							Enum.PartType.Cylinder,
							0.38
						)
					end
				end
			end
		end
	end

	if partCount > 0 then
		model.Parent = Workspace
		hologramModel = model
	else
		model:Destroy()
	end
end

local function buildCurrentPayload(): { { number } }
	local payload: { { number } } = {}
	for c = 1, GameConfig.GRID_COLS do
		for r = 1, GameConfig.GRID_ROWS do
			if gridState[c][r] ~= GameConfig.CELL_TYPES.Empty then
				table.insert(payload, { c, r, gridState[c][r] })
			end
		end
	end
	return payload
end

-- Lịch sử Hoàn Tác (Undo tối đa 15 bước theo từng nét vẽ hoặc thao tác tải mẫu)
local MAX_UNDO_HISTORY = 15
local undoHistory: { { { number } } } = {}
local strokeSnapshotPending = false
local undoBtn: TextButton? = nil

local function updateUndoButtonLabel()
	if undoBtn then
		undoBtn.Text = if #undoHistory > 0
			then string.format("%s (%d)", tr("Hoàn Tác", "Undo"), #undoHistory)
			else tr("Hoàn Tác", "Undo")
		undoBtn.BackgroundColor3 = if #undoHistory > 0 then Color3.fromRGB(145, 105, 45) else Color3.fromRGB(70, 72, 82)
	end
end

local function pushUndoSnapshot()
	local snap = buildCurrentPayload()
	table.insert(undoHistory, snap)
	while #undoHistory > MAX_UNDO_HISTORY do
		table.remove(undoHistory, 1)
	end
	updateUndoButtonLabel()
end

local function countUsedCells(): number
	local total = 0
	for c = 1, GameConfig.GRID_COLS do
		for r = 1, GameConfig.GRID_ROWS do
			if gridState[c][r] ~= GameConfig.CELL_TYPES.Empty then
				total += 1
			end
		end
	end
	return total
end

local function refreshGridVisuals()
	local used = 0
	local seatCnt = 0
	local wheelCnt = 0
	local nitroCnt = 0
	local wingCnt = 0
	local magCnt = 0
	local bmpCnt = 0
	local sprCnt = 0
	local minWheelRow = GameConfig.GRID_ROWS + 1
	local minSolidRow = GameConfig.GRID_ROWS + 1
	local minWheelCol = GameConfig.GRID_COLS + 1
	local maxWheelCol = 0
	local weightedColSum = 0.0
	local totalWeight = 0.0
	for c = 1, GameConfig.GRID_COLS do
		for r = 1, GameConfig.GRID_ROWS do
			local btn = cellButtons[c][r]
			local val = gridState[c][r]
			if val ~= GameConfig.CELL_TYPES.Empty then
				used += 1
			end
			if val == GameConfig.CELL_TYPES.Empty then
				btn.BackgroundColor3 = Color3.fromRGB(28, 35, 48)
				btn.Text = ""
			elseif val == GameConfig.CELL_TYPES.Frame then
				if r < minSolidRow then
					minSolidRow = r
				end
				weightedColSum += c * 1.0
				totalWeight += 1.0
				btn.BackgroundColor3 = framePreviewColor
				btn.Text = "■"
			elseif val == GameConfig.CELL_TYPES.Seat then
				seatCnt += 1
				if r < minSolidRow then
					minSolidRow = r
				end
				weightedColSum += c * 1.2
				totalWeight += 1.2
				btn.BackgroundColor3 = Color3.fromRGB(65, 165, 245)
				btn.Text = tr("GHẾ", "SEAT")
			elseif val == GameConfig.CELL_TYPES.Wheel then
				wheelCnt += 1
				if r < minWheelRow then
					minWheelRow = r
				end
				if c < minWheelCol then
					minWheelCol = c
				end
				if c > maxWheelCol then
					maxWheelCol = c
				end
				weightedColSum += c * 0.8
				totalWeight += 0.8
				btn.BackgroundColor3 = Color3.fromRGB(45, 210, 120)
				btn.Text = "●"
			elseif val == GameConfig.CELL_TYPES.Thruster then
				nitroCnt += 1
				btn.BackgroundColor3 = Color3.fromRGB(235, 65, 45)
				btn.Text = "🔥"
			elseif val == GameConfig.CELL_TYPES.GliderWing then
				wingCnt += 1
				btn.BackgroundColor3 = Color3.fromRGB(85, 205, 255)
				btn.Text = "▲"
			elseif val == GameConfig.CELL_TYPES.MagnetBlock then
				magCnt += 1
				btn.BackgroundColor3 = Color3.fromRGB(205, 70, 225)
				btn.Text = "Ω"
			elseif val == GameConfig.CELL_TYPES.BumperBlock then
				bmpCnt += 1
				if r < minSolidRow then
					minSolidRow = r
				end
				weightedColSum += c * 1.4
				totalWeight += 1.4
				btn.BackgroundColor3 = Color3.fromRGB(225, 135, 45)
				btn.Text = "◆"
			elseif val == GameConfig.CELL_TYPES.SpringBlock then
				sprCnt += 1
				weightedColSum += c * 1.1
				totalWeight += 1.1
				btn.BackgroundColor3 = Color3.fromRGB(145, 225, 65)
				btn.Text = "⬆"
			end
		end
	end
	local warnLabel = ""
	if seatCnt == 0 then
		warnLabel = tr("Thiếu Ghế!", "Need Seat!")
	elseif wheelCnt == 0 then
		warnLabel = tr("Thiếu Bánh!", "Need Wheels!")
	elseif minSolidRow < minWheelRow then
		warnLabel = tr("Cạ Gầm!", "Ground Scrape!")
	elseif wheelCnt == 1 then
		warnLabel = tr("Nên >=2 Bánh!", "Use >=2 Wheels!")
	elseif wheelCnt >= 2 and (maxWheelCol - minWheelCol) < 3 then
		warnLabel = tr("Trục Bánh Hẹp!", "Narrow Axles!")
	elseif wheelCnt >= 2 and totalWeight > 0 then
		local comOffset = (weightedColSum / totalWeight) - ((minWheelCol + maxWheelCol) * 0.5)
		if comOffset < -1.8 then
			warnLabel = tr("Lệch Đầu!", "Nose Heavy!")
		elseif comOffset > 1.8 then
			warnLabel = tr("Lệch Đuôi!", "Tail Heavy!")
		end
	end
	if #warnLabel > 0 then
		boardTitle.Text = string.format(
			"⚠ %s | %s %d/%d | ●%d 🔥%d ▲%d Ω%d ◆%d ⬆%d",
			warnLabel,
			tr("Mực", "Ink"),
			used,
			maxBlockQuota,
			wheelCnt,
			nitroCnt,
			wingCnt,
			magCnt,
			bmpCnt,
			sprCnt
		)
		boardTitle.TextColor3 = Color3.fromRGB(255, 195, 95)
	else
		boardTitle.Text = string.format(
			"%s %d/%d | ●%d 🔥%d ▲%d Ω%d ◆%d ⬆%d",
			tr("Mực", "Ink"),
			used,
			maxBlockQuota,
			wheelCnt,
			nitroCnt,
			wingCnt,
			magCnt,
			bmpCnt,
			sprCnt
		)
		boardTitle.TextColor3 = Color3.fromRGB(130, 225, 255)
	end
	refreshBlueprintHologram()
end

local function paintCell(col: number, row: number)
	if col < 1 or col > GameConfig.GRID_COLS or row < 1 or row > GameConfig.GRID_ROWS then
		return
	end
	userEditedCanvasBeforeSync = true

	if currentBrush == GameConfig.CELL_TYPES.Empty then
		if gridState[col][row] ~= GameConfig.CELL_TYPES.Empty then
			if strokeSnapshotPending then
				strokeSnapshotPending = false
				pushUndoSnapshot()
			end
			gridState[col][row] = GameConfig.CELL_TYPES.Empty
			playUiSfx("Erase", 1.55 + row * 0.04)
			refreshGridVisuals()
		end
		return
	end

	if gridState[col][row] == currentBrush then
		return
	end

	local function countCellsOfType(targetType: number): number
		local total = 0
		for c = 1, GameConfig.GRID_COLS do
			for r = 1, GameConfig.GRID_ROWS do
				if gridState[c][r] == targetType then
					total += 1
				end
			end
		end
		return total
	end

	local movingExistingSeat = (currentBrush == GameConfig.CELL_TYPES.Seat) and (countCellsOfType(GameConfig.CELL_TYPES.Seat) > 0)
	if gridState[col][row] == GameConfig.CELL_TYPES.Empty and not movingExistingSeat and countUsedCells() >= maxBlockQuota then
		local nowQuota = os.clock()
		if not lastSfxClock.QuotaWarn or (nowQuota - lastSfxClock.QuotaWarn) >= 1.2 then
			lastSfxClock.QuotaWarn = nowQuota
			showBanner(
				tr(
					string.format("Đã đạt giới hạn %d khối vẽ! Tẩy bớt ô hoặc nâng cấp Bình Mực trong NÂNG CẤP!", maxBlockQuota),
					string.format("Block limit (%d) reached! Erase blocks or buy Ink Tank in UPGRADES!", maxBlockQuota)
				),
				Color3.fromRGB(255, 195, 90)
			)
		end
		return
	end

	if currentBrush == GameConfig.CELL_TYPES.Wheel and countCellsOfType(GameConfig.CELL_TYPES.Wheel) >= GameConfig.MAX_WHEELS then
		showBanner(tr(string.format("Tối đa %d Bánh Xe mỗi xe!", GameConfig.MAX_WHEELS), string.format("Max %d Wheels per cart!", GameConfig.MAX_WHEELS)), Color3.fromRGB(120, 235, 165))
		return
	end

	if currentBrush == GameConfig.CELL_TYPES.Thruster and countCellsOfType(GameConfig.CELL_TYPES.Thruster) >= GameConfig.MAX_THRUSTERS then
		showBanner(tr(string.format("Tối đa %d Ống Phóng Nitro mỗi xe!", GameConfig.MAX_THRUSTERS), string.format("Max %d Nitro Thrusters per cart!", GameConfig.MAX_THRUSTERS)), Color3.fromRGB(255, 145, 95))
		return
	end

	if currentBrush == GameConfig.CELL_TYPES.GliderWing and countCellsOfType(GameConfig.CELL_TYPES.GliderWing) >= GameConfig.MAX_GLIDER_WINGS then
		showBanner(
			tr(string.format("Tối đa %d Cánh Lượn Khí Động Học mỗi xe!", GameConfig.MAX_GLIDER_WINGS), string.format("Max %d Glider Wings per cart!", GameConfig.MAX_GLIDER_WINGS)),
			Color3.fromRGB(115, 225, 255)
		)
		return
	end

	if currentBrush == GameConfig.CELL_TYPES.MagnetBlock and countCellsOfType(GameConfig.CELL_TYPES.MagnetBlock) >= GameConfig.MAX_MAGNET_BLOCKS then
		showBanner(
			tr(string.format("Tối đa %d Khối Nam Châm Hút Vít mỗi xe!", GameConfig.MAX_MAGNET_BLOCKS), string.format("Max %d Magnet Blocks per cart!", GameConfig.MAX_MAGNET_BLOCKS)),
			Color3.fromRGB(235, 130, 255)
		)
		return
	end

	if currentBrush == GameConfig.CELL_TYPES.BumperBlock and countCellsOfType(GameConfig.CELL_TYPES.BumperBlock) >= GameConfig.MAX_BUMPER_BLOCKS then
		showBanner(
			tr(string.format("Tối đa %d Khối Giáp Giảm Chấn (◆) mỗi xe!", GameConfig.MAX_BUMPER_BLOCKS), string.format("Max %d Bumper Blocks (◆) per cart!", GameConfig.MAX_BUMPER_BLOCKS)),
			Color3.fromRGB(255, 180, 85)
		)
		return
	end

	if currentBrush == GameConfig.CELL_TYPES.SpringBlock and countCellsOfType(GameConfig.CELL_TYPES.SpringBlock) >= GameConfig.MAX_SPRING_BLOCKS then
		showBanner(
			tr(string.format("Tối đa %d Khối Lò Xo Nhảy (⬆) mỗi xe!", GameConfig.MAX_SPRING_BLOCKS), string.format("Max %d Spring Jump Blocks (⬆) per cart!", GameConfig.MAX_SPRING_BLOCKS)),
			Color3.fromRGB(175, 250, 95)
		)
		return
	end

	if strokeSnapshotPending then
		strokeSnapshotPending = false
		pushUndoSnapshot()
	end

	if currentBrush == GameConfig.CELL_TYPES.Seat then
		for c = 1, GameConfig.GRID_COLS do
			for r = 1, GameConfig.GRID_ROWS do
				if gridState[c][r] == GameConfig.CELL_TYPES.Seat then
					gridState[c][r] = GameConfig.CELL_TYPES.Empty
				end
			end
		end
	end

	gridState[col][row] = currentBrush
	playUiSfx("Paint", 1.55 + row * 0.06)
	refreshGridVisuals()
end

-- Thanh Gara 4 Khe Bản Vẽ Cá Nhân (Khe 1..3 + Khe 4 Mở Rộng | Lưu | Top Xe | 👍 Top)
local garageBar = Instance.new("Frame")
garageBar.Name = "GarageSlotsBar"
garageBar.Position = UDim2.fromOffset(15, 30)
garageBar.Size = UDim2.fromOffset(440, 28)
garageBar.BackgroundTransparency = 1
garageBar.Parent = drawBoard

local unlockedSlotCount = GameConfig.BASE_BLUEPRINT_SLOT_COUNT
local slotBtns: { [number]: TextButton } = {}
local saveSlotBtn = Instance.new("TextButton")
saveSlotBtn.Name = "SaveSlotButton"
saveSlotBtn.Position = UDim2.fromOffset(270, 0)
saveSlotBtn.Size = UDim2.fromOffset(64, 28)
saveSlotBtn.BackgroundColor3 = Color3.fromRGB(35, 145, 165)
saveSlotBtn.Font = Enum.Font.GothamBold
saveSlotBtn.TextSize = 10
saveSlotBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
saveSlotBtn.Text = tr("Lưu #1", "Save #1")
saveSlotBtn.Parent = garageBar
addCorner(saveSlotBtn, 6)

local lastCopyTopClientClock = 0
local copyTopBtn = Instance.new("TextButton")
copyTopBtn.Name = "CopyRoomTopButton"
copyTopBtn.Position = UDim2.fromOffset(338, 0)
copyTopBtn.Size = UDim2.fromOffset(54, 28)
copyTopBtn.BackgroundColor3 = Color3.fromRGB(185, 125, 30)
copyTopBtn.Font = Enum.Font.GothamBold
copyTopBtn.TextScaled = true
copyTopBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
copyTopBtn.Text = tr("Top Xe", "Copy Top")
copyTopBtn.Parent = garageBar
addCorner(copyTopBtn, 6)
local copyTopCstr = Instance.new("UITextSizeConstraint")
copyTopCstr.MinTextSize = 8
copyTopCstr.MaxTextSize = 10
copyTopCstr.Parent = copyTopBtn
copyTopBtn.Activated:Connect(function()
	local now = os.clock()
	if (now - lastCopyTopClientClock) < 1.5 then
		showBanner(tr("Đợi 1.5 giây trước khi sao chép xe Top tiếp theo nhé!", "Wait 1.5s before copying the Top cart again!"), Color3.fromRGB(255, 200, 95))
		return
	end
	lastCopyTopClientClock = now
	playUiSfx("Click", 2.2)
	RemotesInit.GetEvent("CopyRoomTopRequest"):FireServer()
end)

local lastVoteTopClientClock = 0
local voteTopBtn = Instance.new("TextButton")
voteTopBtn.Name = "VoteChampionButton"
voteTopBtn.Position = UDim2.fromOffset(396, 0)
voteTopBtn.Size = UDim2.fromOffset(44, 28)
voteTopBtn.BackgroundColor3 = Color3.fromRGB(195, 62, 118)
voteTopBtn.Font = Enum.Font.GothamBold
voteTopBtn.TextScaled = true
voteTopBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
voteTopBtn.Text = tr("👍Top", "👍Like")
voteTopBtn.Parent = garageBar
addCorner(voteTopBtn, 6)
local voteTopCstr = Instance.new("UITextSizeConstraint")
voteTopCstr.MinTextSize = 8
voteTopCstr.MaxTextSize = 10
voteTopCstr.Parent = voteTopBtn
voteTopBtn.Activated:Connect(function()
	local now = os.clock()
	if (now - lastVoteTopClientClock) < GameConfig.CHAMPION_VOTE.CooldownSec then
		showBanner(tr("Đợi vài giây trước khi bình chọn tiếp nhé!", "Wait a few seconds before liking again!"), Color3.fromRGB(255, 200, 95))
		return
	end
	lastVoteTopClientClock = now
	playUiSfx("Click", 2.3)
	RemotesInit.GetEvent("VoteChampionCartRequest"):FireServer()
end)

local function refreshGarageSlotButtons()
	for slotIdx = 1, GameConfig.BLUEPRINT_SLOT_COUNT do
		local btn = slotBtns[slotIdx]
		if btn then
			local locked = (slotIdx > unlockedSlotCount)
			local cells = savedSlots[slotIdx]
			local count = if cells then #cells else 0
			local isSelected = (slotIdx == selectedSlot) and not locked
			if locked then
				btn.Text = tr(string.format("Khe %d 🔒", slotIdx), string.format("Slot %d 🔒", slotIdx))
				btn.BackgroundColor3 = Color3.fromRGB(40, 34, 48)
				btn.TextColor3 = Color3.fromRGB(175, 165, 195)
			else
				btn.Text = if count >= 3
					then tr(string.format("Khe %d(%d)", slotIdx, count), string.format("Slot %d(%d)", slotIdx, count))
					else tr(string.format("Khe %d", slotIdx), string.format("Slot %d", slotIdx))
				btn.TextColor3 = Color3.fromRGB(235, 245, 255)
				if isSelected then
					btn.BackgroundColor3 = Color3.fromRGB(48, 108, 175)
				elseif count >= 3 then
					btn.BackgroundColor3 = Color3.fromRGB(34, 48, 68)
				else
					btn.BackgroundColor3 = Color3.fromRGB(26, 32, 44)
				end
			end
			local stroke = btn:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Thickness = if isSelected then 1.8 else 0
			end
		end
	end
	saveSlotBtn.Text = tr(string.format("Lưu #%d", selectedSlot), string.format("Save #%d", selectedSlot))
end

local gridContainer = Instance.new("Frame")
gridContainer.Position = UDim2.fromOffset(15, 62)
gridContainer.Size = UDim2.fromOffset(440, 188)
gridContainer.BackgroundColor3 = Color3.fromRGB(12, 16, 22)
gridContainer.Parent = drawBoard
addCorner(gridContainer, 8)

local cellW = 35
local cellH = 25
for c = 1, GameConfig.GRID_COLS do
	for r = 1, GameConfig.GRID_ROWS do
		local displayRowFromTop = GameConfig.GRID_ROWS - r
		local cellBtn = Instance.new("TextButton")
		cellBtn.Position = UDim2.fromOffset(6 + (c - 1) * (cellW + 1), 6 + displayRowFromTop * (cellH + 1))
		cellBtn.Size = UDim2.fromOffset(cellW, cellH)
		cellBtn.BackgroundColor3 = Color3.fromRGB(28, 35, 48)
		cellBtn.Font = Enum.Font.GothamBold
		cellBtn.TextSize = 10
		cellBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		cellBtn.Text = ""
		cellBtn.AutoButtonColor = false
		cellBtn.Parent = gridContainer
		addCorner(cellBtn, 4)

		cellBtn.InputBegan:Connect(function(inp: InputObject)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
				isPointerDown = true
				strokeSnapshotPending = true
				paintCell(c, r)
			end
		end)
		cellBtn.MouseEnter:Connect(function()
			if isPointerDown then
				paintCell(c, r)
			end
		end)

		cellButtons[c][r] = cellBtn
	end
end

-- Giải pháp Vuốt Vẽ Mượt Trên Mobile (Touch Drag Painting):
-- Tính trực tiếp ô (col, row) từ vị trí ngón tay so với AbsolutePosition & AbsoluteSize của gridContainer!
local function paintAtScreenPosition(screenPos: Vector3)
	if not drawBoard.Visible then
		return
	end
	local absPos = gridContainer.AbsolutePosition
	local absSize = gridContainer.AbsoluteSize
	if absSize.X <= 1 or absSize.Y <= 1 then
		return
	end
	local relX = (screenPos.X - absPos.X) / absSize.X
	local relY = (screenPos.Y - absPos.Y) / absSize.Y
	if relX < 0 or relX > 1 or relY < 0 or relY > 1 then
		return
	end
	local col = math.clamp(math.floor(relX * GameConfig.GRID_COLS) + 1, 1, GameConfig.GRID_COLS)
	local rowFromTop = math.clamp(math.floor(relY * GameConfig.GRID_ROWS), 0, GameConfig.GRID_ROWS - 1)
	local row = GameConfig.GRID_ROWS - rowFromTop
	paintCell(col, row)
end

UserInputService.InputChanged:Connect(function(inp: InputObject)
	if not isPointerDown or not drawBoard.Visible then
		return
	end
	if inp.UserInputType == Enum.UserInputType.Touch or inp.UserInputType == Enum.UserInputType.MouseMovement then
		paintAtScreenPosition(inp.Position)
	end
end)

-- Thanh chọn 9 Cọ Vẽ (cao 36px tối ưu ngón tay Mobile!)
local brushBar = Instance.new("Frame")
brushBar.Position = UDim2.fromOffset(15, 254)
brushBar.Size = UDim2.fromOffset(440, 36)
brushBar.BackgroundTransparency = 1
brushBar.Parent = drawBoard

local brushSpecs = {
	{ Type = GameConfig.CELL_TYPES.Frame, LabelVi = "1.Khung", LabelEn = "1.Frame", Color = Color3.fromRGB(165, 120, 70) },
	{ Type = GameConfig.CELL_TYPES.Seat, LabelVi = "2.Ghế", LabelEn = "2.Seat", Color = Color3.fromRGB(55, 145, 225) },
	{ Type = GameConfig.CELL_TYPES.Wheel, LabelVi = "3.Bánh", LabelEn = "3.Wheel", Color = Color3.fromRGB(45, 175, 100) },
	{ Type = GameConfig.CELL_TYPES.Thruster, LabelVi = "4.Nitro", LabelEn = "4.Nitro", Color = Color3.fromRGB(215, 60, 45) },
	{ Type = GameConfig.CELL_TYPES.GliderWing, LabelVi = "5.Cánh▲", LabelEn = "5.Wing▲", Color = Color3.fromRGB(70, 195, 255) },
	{ Type = GameConfig.CELL_TYPES.MagnetBlock, LabelVi = "6.HútΩ", LabelEn = "6.MagΩ", Color = Color3.fromRGB(185, 60, 210) },
	{ Type = GameConfig.CELL_TYPES.BumperBlock, LabelVi = "7.Giáp◆", LabelEn = "7.Bump◆", Color = Color3.fromRGB(220, 130, 40) },
	{ Type = GameConfig.CELL_TYPES.SpringBlock, LabelVi = "8.LòXo⬆", LabelEn = "8.Spr⬆", Color = Color3.fromRGB(120, 190, 42) },
	{ Type = GameConfig.CELL_TYPES.Empty, LabelVi = "9.Tẩy", LabelEn = "9.Erase", Color = Color3.fromRGB(90, 95, 110) },
}

local brushBtns: { TextButton } = {}
local brushSlotWidth = 1 / #brushSpecs
for idx, sp in ipairs(brushSpecs) do
	local b = Instance.new("TextButton")
	b.Position = UDim2.new((idx - 1) * brushSlotWidth, 2, 0, 0)
	b.Size = UDim2.new(brushSlotWidth, -4, 1, 0)
	b.BackgroundColor3 = sp.Color
	b.Font = Enum.Font.GothamBold
	b.TextScaled = true
	b.TextWrapped = true
	b.TextColor3 = Color3.fromRGB(255, 255, 255)
	b.Text = tr(sp.LabelVi, sp.LabelEn)
	b.Parent = brushBar
	addCorner(b, 7)

	local bConstraint = Instance.new("UITextSizeConstraint")
	bConstraint.MinTextSize = 7
	bConstraint.MaxTextSize = 9
	bConstraint.Parent = b

	local st = Instance.new("UIStroke")
	st.Color = Color3.fromRGB(255, 255, 255)
	st.Thickness = if idx == 1 then 2 else 0
	st.Parent = b

	b.Activated:Connect(function()
		currentBrush = sp.Type
		playUiSfx("Click", 2.0 + idx * 0.05)
		for _, otherBtn in ipairs(brushBtns) do
			local ost = otherBtn:FindFirstChildOfClass("UIStroke")
			if ost then
				ost.Thickness = if otherBtn == b then 2 else 0
			end
		end
	end)
	table.insert(brushBtns, b)
end

local function loadPresetIntoGrid(preset: { { number } }, markUserEdited: boolean, skipUndo: boolean?)
	if markUserEdited then
		userEditedCanvasBeforeSync = true
		if not skipUndo then
			pushUndoSnapshot()
		end
	end
	for c = 1, GameConfig.GRID_COLS do
		for r = 1, GameConfig.GRID_ROWS do
			gridState[c][r] = GameConfig.CELL_TYPES.Empty
		end
	end
	for _, item in ipairs(preset) do
		if #item >= 3 then
			local cc, rr, tt = item[1], item[2], item[3]
			if cc >= 1 and cc <= GameConfig.GRID_COLS and rr >= 1 and rr <= GameConfig.GRID_ROWS then
				gridState[cc][rr] = tt
			end
		end
	end
	refreshGridVisuals()
end

local function performUndo()
	if #undoHistory == 0 then
		showBanner(tr("Không còn bước nào để Hoàn Tác!", "Nothing left to Undo!"), Color3.fromRGB(255, 195, 95))
		return
	end
	local prev = table.remove(undoHistory) :: { { number } }
	updateUndoButtonLabel()
	playUiSfx("Click", 1.85)
	loadPresetIntoGrid(prev, true, true)
	showBanner(tr("Đã Hoàn Tác 1 bước vẽ!", "Undid last blueprint step!"), Color3.fromRGB(165, 225, 255))
end

loadPresetIntoGrid(GameConfig.PRESET_BLUEPRINTS.StarterBuggy, false)

for slotIdx = 1, GameConfig.BLUEPRINT_SLOT_COUNT do
	local slotBtn = Instance.new("TextButton")
	slotBtn.Name = "BlueprintSlotBtn_" .. tostring(slotIdx)
	slotBtn.Position = UDim2.fromOffset((slotIdx - 1) * 67, 0)
	slotBtn.Size = UDim2.fromOffset(64, 28)
	slotBtn.BackgroundColor3 = Color3.fromRGB(26, 32, 44)
	slotBtn.Font = Enum.Font.GothamBold
	slotBtn.TextScaled = true
	slotBtn.TextColor3 = Color3.fromRGB(235, 245, 255)
	slotBtn.Text = tr(string.format("Khe %d", slotIdx), string.format("Slot %d", slotIdx))
	slotBtn.Parent = garageBar
	addCorner(slotBtn, 6)

	local slotCstr = Instance.new("UITextSizeConstraint")
	slotCstr.MinTextSize = 8
	slotCstr.MaxTextSize = 10
	slotCstr.Parent = slotBtn

	local slotStroke = Instance.new("UIStroke")
	slotStroke.Color = Color3.fromRGB(115, 225, 255)
	slotStroke.Thickness = 0
	slotStroke.Parent = slotBtn

	slotBtn.Activated:Connect(function()
		if slotIdx > unlockedSlotCount then
			playUiSfx("Click", 1.65)
			showBanner(
				tr(
					string.format("Khe %d đang khóa! Mở NÂNG CẤP (450 Ốc Vít hoặc VIP) để mở rộng Gara Khe 4!", slotIdx),
					string.format("Slot %d is locked! Open UPGRADES (450 Bolts or VIP) to unlock Garage Slot 4!", slotIdx)
				),
				Color3.fromRGB(255, 195, 95)
			)
			return
		end
		selectedSlot = slotIdx
		playUiSfx("Click", 2.0 + slotIdx * 0.08)
		refreshGarageSlotButtons()
		local slotCells = savedSlots[slotIdx]
		if slotCells and #slotCells >= 3 then
			loadPresetIntoGrid(slotCells, true)
			showBanner(
				tr(
					string.format("Đã tải bản vẽ Khe %d (%d khối) từ Gara cá nhân!", slotIdx, #slotCells),
					string.format("Loaded Blueprint Slot %d (%d blocks) from your Garage!", slotIdx, #slotCells)
				),
				Color3.fromRGB(125, 225, 255)
			)
		else
			showBanner(
				tr(
					string.format("Khe %d đang trống — Vẽ xe hoặc bấm [Lưu #%d] để lưu thiết kế hiện tại!", slotIdx, slotIdx),
					string.format("Slot %d is empty — Draw a cart or tap [Save #%d] to save your build!", slotIdx, slotIdx)
				),
				Color3.fromRGB(255, 220, 120)
			)
		end
	end)

	slotBtns[slotIdx] = slotBtn
end

saveSlotBtn.Activated:Connect(function()
	local now = os.clock()
	if (now - lastClientSlotSaveClock) < GameConfig.BLUEPRINT_SLOT_SAVE_COOLDOWN_SEC then
		showBanner(tr("Đợi 1 giây trước khi bấm lưu khe tiếp theo nhé!", "Wait 1 second before saving again!"), Color3.fromRGB(255, 195, 90))
		return
	end
	local payload = buildCurrentPayload()
	if #payload < 3 then
		showBanner(
			tr(
				string.format("Cần vẽ tối thiểu 3 khối trước khi lưu vào Khe %d!", selectedSlot),
				string.format("Draw at least 3 blocks before saving into Slot %d!", selectedSlot)
			),
			Color3.fromRGB(255, 165, 85)
		)
		return
	end
	lastClientSlotSaveClock = now
	userEditedCanvasBeforeSync = true
	RemotesInit.GetEvent("BlueprintSlotRequest"):FireServer(selectedSlot, payload)
end)

refreshGarageSlotButtons()

-- Thanh Xuất / Nhập Mã Chia Sẻ (DW1:...), Dịch Khung 4 Hướng, Lật Đầu/Đuôi & Hoàn Tác 15 Bước
local shareBar = Instance.new("Frame")
shareBar.Name = "BlueprintShareBar"
shareBar.Position = UDim2.fromOffset(15, 294)
shareBar.Size = UDim2.fromOffset(440, 28)
shareBar.BackgroundTransparency = 1
shareBar.Parent = drawBoard

local shareCodeInput = Instance.new("TextBox")
shareCodeInput.Name = "ShareCodeTextBox"
shareCodeInput.Position = UDim2.fromOffset(0, 0)
shareCodeInput.Size = UDim2.fromOffset(128, 28)
shareCodeInput.BackgroundColor3 = Color3.fromRGB(24, 30, 44)
shareCodeInput.Font = Enum.Font.GothamBold
shareCodeInput.TextSize = 10
shareCodeInput.TextColor3 = Color3.fromRGB(220, 240, 255)
shareCodeInput.PlaceholderText = tr("Mã DW1:...", "Code DW1:...")
shareCodeInput.PlaceholderColor3 = Color3.fromRGB(130, 150, 175)
shareCodeInput.Text = ""
shareCodeInput.ClearTextOnFocus = false
shareCodeInput.Parent = shareBar
addCorner(shareCodeInput, 6)

local exportCodeBtn = Instance.new("TextButton")
exportCodeBtn.Name = "ExportShareCodeButton"
exportCodeBtn.Position = UDim2.fromOffset(131, 0)
exportCodeBtn.Size = UDim2.fromOffset(40, 28)
exportCodeBtn.BackgroundColor3 = Color3.fromRGB(55, 115, 175)
exportCodeBtn.Font = Enum.Font.GothamBold
exportCodeBtn.TextSize = 10
exportCodeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
exportCodeBtn.Text = tr("Xuất", "Code")
exportCodeBtn.Parent = shareBar
addCorner(exportCodeBtn, 6)

local importCodeBtn = Instance.new("TextButton")
importCodeBtn.Name = "ImportShareCodeButton"
importCodeBtn.Position = UDim2.fromOffset(174, 0)
importCodeBtn.Size = UDim2.fromOffset(40, 28)
importCodeBtn.BackgroundColor3 = Color3.fromRGB(45, 145, 115)
importCodeBtn.Font = Enum.Font.GothamBold
importCodeBtn.TextSize = 10
importCodeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
importCodeBtn.Text = tr("Nhập", "Load")
importCodeBtn.Parent = shareBar
addCorner(importCodeBtn, 6)

local function shiftBlueprint(dc: number, dr: number)
	local payload = buildCurrentPayload()
	if #payload == 0 then
		return
	end
	for _, cell in ipairs(payload) do
		local nc = cell[1] + dc
		local nr = cell[2] + dr
		if nc < 1 or nc > GameConfig.GRID_COLS or nr < 1 or nr > GameConfig.GRID_ROWS then
			showBanner(tr("Bản vẽ đã chạm mép khung lưới, không thể dịch thêm hướng này!", "Blueprint reached the grid edge — cannot shift further!"), Color3.fromRGB(255, 195, 90))
			return
		end
	end
	local shifted: { { number } } = {}
	for _, cell in ipairs(payload) do
		table.insert(shifted, { cell[1] + dc, cell[2] + dr, cell[3] })
	end
	playUiSfx("Click", 2.05)
	loadPresetIntoGrid(shifted, true)
end

local function flipBlueprintHorizontal()
	local payload = buildCurrentPayload()
	if #payload == 0 then
		return
	end
	local flipped: { { number } } = {}
	for _, cell in ipairs(payload) do
		local newCol = (GameConfig.GRID_COLS + 1) - cell[1]
		table.insert(flipped, { newCol, cell[2], cell[3] })
	end
	playUiSfx("Click", 2.2)
	loadPresetIntoGrid(flipped, true)
	showBanner(tr("Đã lật đầu/đuôi bản vẽ (Cột trái = Đầu xe, Cột phải = Đuôi xe)!", "Flipped blueprint front/back (Left = Front, Right = Rear)!"), Color3.fromRGB(165, 225, 255))
end

local shiftDefs = {
	{ Label = "◀", X = 218, Dc = -1, Dr = 0 },
	{ Label = "▶", X = 244, Dc = 1, Dr = 0 },
	{ Label = "▲", X = 270, Dc = 0, Dr = 1 },
	{ Label = "▼", X = 296, Dc = 0, Dr = -1 },
}
for _, sd in ipairs(shiftDefs) do
	local sb = Instance.new("TextButton")
	sb.Position = UDim2.fromOffset(sd.X, 0)
	sb.Size = UDim2.fromOffset(24, 28)
	sb.BackgroundColor3 = Color3.fromRGB(44, 58, 82)
	sb.Font = Enum.Font.GothamBold
	sb.TextSize = 10
	sb.TextColor3 = Color3.fromRGB(215, 235, 255)
	sb.Text = sd.Label
	sb.Parent = shareBar
	addCorner(sb, 6)
	sb.Activated:Connect(function()
		shiftBlueprint(sd.Dc, sd.Dr)
	end)
end

local flipBtn = Instance.new("TextButton")
flipBtn.Name = "FlipBlueprintButton"
flipBtn.Position = UDim2.fromOffset(322, 0)
flipBtn.Size = UDim2.fromOffset(26, 28)
flipBtn.BackgroundColor3 = Color3.fromRGB(82, 62, 138)
flipBtn.Font = Enum.Font.GothamBold
flipBtn.TextSize = 11
flipBtn.TextColor3 = Color3.fromRGB(235, 225, 255)
flipBtn.Text = "⇄"
flipBtn.Parent = shareBar
addCorner(flipBtn, 6)
flipBtn.Activated:Connect(flipBlueprintHorizontal)

local createdUndoBtn = Instance.new("TextButton")
createdUndoBtn.Name = "UndoBlueprintButton"
createdUndoBtn.Position = UDim2.fromOffset(352, 0)
createdUndoBtn.Size = UDim2.fromOffset(88, 28)
createdUndoBtn.BackgroundColor3 = Color3.fromRGB(70, 72, 82)
createdUndoBtn.Font = Enum.Font.GothamBold
createdUndoBtn.TextSize = 10
createdUndoBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
createdUndoBtn.Text = tr("Hoàn Tác", "Undo")
createdUndoBtn.Parent = shareBar
addCorner(createdUndoBtn, 6)
undoBtn = createdUndoBtn
createdUndoBtn.Activated:Connect(performUndo)
updateUndoButtonLabel()

exportCodeBtn.Activated:Connect(function()
	local payload = buildCurrentPayload()
	if #payload < 3 then
		showBanner(tr("Cần ít nhất 3 khối để xuất Mã Chia Sẻ Bản Vẽ!", "Draw at least 3 blocks to export a Share Code!"), Color3.fromRGB(255, 185, 95))
		return
	end
	local code = GameConfig.EncodeBlueprintCode(payload)
	playUiSfx("Click", 2.25)
	shareCodeInput.Text = code
	shareCodeInput:CaptureFocus()
	shareCodeInput.SelectionStart = 1
	shareCodeInput.CursorPosition = #code + 1
	showBanner(
		tr(
			"Đã tạo Mã Chia Sẻ Xe (" .. tostring(#payload) .. " khối)! Bấm Ctrl+C gửi bạn bè!",
			"Generated Share Code (" .. tostring(#payload) .. " blocks)! Copy (Ctrl+C) to share!"
		),
		Color3.fromRGB(125, 235, 255)
	)
end)

local function tryImportShareCode()
	local decoded, errMsg = GameConfig.DecodeBlueprintCode(shareCodeInput.Text, maxBlockQuota)
	if not decoded then
		showBanner(
			if currentLang == "vi" then (errMsg or "Mã chia sẻ xe không hợp lệ!") else "Invalid blueprint share code or exceeds your block limit!",
			Color3.fromRGB(255, 105, 95)
		)
		return
	end
	loadPresetIntoGrid(decoded, true)
	playUiSfx("Reward", 1.55)
	showBanner(
		tr(
			string.format("Đã nạp thiết kế từ Mã Chia Sẻ (%d khối)!", #decoded),
			string.format("Loaded cart blueprint from Share Code (%d blocks)!", #decoded)
		),
		Color3.fromRGB(115, 245, 165)
	)
end

importCodeBtn.Activated:Connect(tryImportShareCode)
shareCodeInput.FocusLost:Connect(function(enterPressed: boolean)
	if enterPressed and #shareCodeInput.Text > 0 then
		tryImportShareCode()
	end
end)

drawBoard:GetPropertyChangedSignal("Visible"):Connect(function()
	if not drawBoard.Visible then
		isPointerDown = false
		strokeSnapshotPending = false
		shareCodeInput:ReleaseFocus()
		guideModal.Visible = false
	end
	refreshBlueprintHologram()
end)

local presetBtnRefs: { { Btn: TextButton, Vi: string, En: string } } = {}
local function makePresetBtn(x: number, w: number, bg: Color3, labelVi: string, labelEn: string, presetKey: string)
	local b = Instance.new("TextButton")
	b.Position = UDim2.fromOffset(x, 328)
	b.Size = UDim2.fromOffset(w, 44)
	b.BackgroundColor3 = bg
	b.Font = Enum.Font.GothamBold
	b.TextScaled = true
	b.TextColor3 = Color3.fromRGB(255, 255, 255)
	b.Text = tr(labelVi, labelEn)
	b.Parent = drawBoard
	addCorner(b, 8)
	local c = Instance.new("UITextSizeConstraint")
	c.MinTextSize = 8
	c.MaxTextSize = 10
	c.Parent = b
	b.Activated:Connect(function()
		playUiSfx("Click", 2.05)
		local p = GameConfig.PRESET_BLUEPRINTS[presetKey]
		if p then
			loadPresetIntoGrid(p, true)
		end
	end)
	table.insert(presetBtnRefs, { Btn = b, Vi = labelVi, En = labelEn })
end

makePresetBtn(15, 50, Color3.fromRGB(55, 95, 145), "Tân Thủ", "Starter", "StarterBuggy")
makePresetBtn(68, 50, Color3.fromRGB(115, 65, 155), "Tên Lửa", "Rocket", "RocketTank")
makePresetBtn(121, 54, Color3.fromRGB(40, 128, 168), "Tàu Lượn", "Glider", "SkyGlider")
makePresetBtn(178, 48, Color3.fromRGB(92, 158, 42), "Lò Xo", "Hopper", "SpringHopper")

local clearBtn = Instance.new("TextButton")
clearBtn.Position = UDim2.fromOffset(229, 328)
clearBtn.Size = UDim2.fromOffset(38, 44)
clearBtn.BackgroundColor3 = Color3.fromRGB(140, 55, 55)
clearBtn.Font = Enum.Font.GothamBold
clearBtn.TextScaled = true
clearBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
clearBtn.Text = tr("Xóa", "Clear")
clearBtn.Parent = drawBoard
addCorner(clearBtn, 8)
local clearCstr = Instance.new("UITextSizeConstraint")
clearCstr.MinTextSize = 8
clearCstr.MaxTextSize = 10
clearCstr.Parent = clearBtn
clearBtn.Activated:Connect(function()
	playUiSfx("Erase", 1.45)
	loadPresetIntoGrid({}, true)
end)

local overdriveSelected = false
local overdriveToggleBtn = Instance.new("TextButton")
overdriveToggleBtn.Name = "OverdriveToggleButton"
overdriveToggleBtn.Position = UDim2.fromOffset(271, 328)
overdriveToggleBtn.Size = UDim2.fromOffset(68, 44)
overdriveToggleBtn.BackgroundColor3 = Color3.fromRGB(52, 46, 62)
overdriveToggleBtn.Font = Enum.Font.GothamBlack
overdriveToggleBtn.TextScaled = true
overdriveToggleBtn.TextColor3 = Color3.fromRGB(220, 195, 185)
overdriveToggleBtn.Text = tr("🔥OD x1.6\nTẮT", "🔥OD x1.6\nOFF")
overdriveToggleBtn.Parent = drawBoard
addCorner(overdriveToggleBtn, 8)

local odCstr = Instance.new("UITextSizeConstraint")
odCstr.MinTextSize = 8
odCstr.MaxTextSize = 10
odCstr.Parent = overdriveToggleBtn

local odStroke = Instance.new("UIStroke")
odStroke.Color = Color3.fromRGB(255, 105, 55)
odStroke.Thickness = 0
odStroke.Parent = overdriveToggleBtn

local launchBtn = Instance.new("TextButton")
launchBtn.Position = UDim2.fromOffset(343, 328)
launchBtn.Size = UDim2.fromOffset(112, 44)
launchBtn.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
launchBtn.Font = Enum.Font.GothamBlack
launchBtn.TextScaled = true
launchBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
launchBtn.Text = tr("PHÓNG XE!", "LAUNCH!")
launchBtn.Parent = drawBoard
addCorner(launchBtn, 8)

local launchCstr = Instance.new("UITextSizeConstraint")
launchCstr.MinTextSize = 10
launchCstr.MaxTextSize = 13
launchCstr.Parent = launchBtn

local launchGrad = addGlossGradient(launchBtn, Color3.fromRGB(65, 215, 105), Color3.fromRGB(32, 148, 68))

local function refreshOverdriveVisuals()
	if overdriveSelected then
		overdriveToggleBtn.BackgroundColor3 = Color3.fromRGB(195, 58, 38)
		overdriveToggleBtn.TextColor3 = Color3.fromRGB(255, 238, 195)
		overdriveToggleBtn.Text = tr("🔥OD x1.6\nBẬT!", "🔥OD x1.6\nON!")
		odStroke.Thickness = 1.8
		launchBtn.Text = tr("PHÓNG OD!", "LAUNCH OD!")
		launchGrad.Color = ColorSequence.new(Color3.fromRGB(255, 118, 52), Color3.fromRGB(195, 42, 32))
	else
		overdriveToggleBtn.BackgroundColor3 = Color3.fromRGB(52, 46, 62)
		overdriveToggleBtn.TextColor3 = Color3.fromRGB(220, 195, 185)
		overdriveToggleBtn.Text = tr("🔥OD x1.6\nTẮT", "🔥OD x1.6\nOFF")
		odStroke.Thickness = 0
		launchBtn.Text = tr("PHÓNG XE!", "LAUNCH!")
		launchGrad.Color = ColorSequence.new(Color3.fromRGB(65, 215, 105), Color3.fromRGB(32, 148, 68))
	end
end

overdriveToggleBtn.Activated:Connect(function()
	overdriveSelected = not overdriveSelected
	playUiSfx("Click", if overdriveSelected then 2.35 else 1.85)
	refreshOverdriveVisuals()
	if overdriveSelected then
		showBanner(
			tr(
				"ĐÃ BẬT OVERDRIVE x1.6! Sát thương x1.65 & toàn bộ Ốc Vít thu hoạch nhân x1.6!",
				"OVERDRIVE x1.6 ENABLED! 1.65x hazard damage & x1.6 ALL Gold Bolt rewards!"
			),
			Color3.fromRGB(255, 125, 75)
		)
	end
end)

launchBtn.Activated:Connect(function()
	local payload = buildCurrentPayload()
	shareCodeInput:ReleaseFocus()
	summaryCard.Visible = false
	guideModal.Visible = false
	table.clear(shownRunHints)
	setPersonalBestMarkerBeaten(false)
	if resetLocalNitroState then
		resetLocalNitroState(false)
	end
	drawBoard.Visible = false
	RemotesInit.GetEvent("SpawnDrawnCartRequest"):FireServer(payload, overdriveSelected)
end)

-- 4. Cụm 4 Nút Thao Tác Nhanh Gọn Giữa Dưới (Rộng 392px để nhường trọn 2 góc trái/phải cho Phím Lái Xe Mobile!)
local bottomRow = Instance.new("Frame")
bottomRow.AnchorPoint = Vector2.new(0.5, 1)
bottomRow.Position = UDim2.new(0.5, 0, 1, -14)
bottomRow.Size = UDim2.fromOffset(392, 48)
bottomRow.BackgroundTransparency = 1
bottomRow.Parent = gui
bottomRowRef = bottomRow

local function makeActionBtn(idx: number, text: string, bg: Color3): TextButton
	local b = Instance.new("TextButton")
	b.Position = UDim2.new((idx - 1) * 0.25, 3, 0, 0)
	b.Size = UDim2.new(0.25, -6, 1, 0)
	b.BackgroundColor3 = bg
	b.Font = Enum.Font.GothamBold
	b.TextScaled = true
	b.TextWrapped = true
	b.TextColor3 = Color3.fromRGB(255, 255, 255)
	b.Text = text
	b.Parent = bottomRow
	addCorner(b, 9)
	local szCstr = Instance.new("UISizeConstraint")
	szCstr.MinSize = Vector2.new(44, 44)
	szCstr.Parent = b
	table.insert(minTapConstraints, szCstr)
	local ac = Instance.new("UITextSizeConstraint")
	ac.MinTextSize = 8
	ac.MaxTextSize = 12
	ac.Parent = b
	return b
end

local btnOpenDraw = makeActionBtn(1, tr("BẢNG VẼ [B]", "DRAW [B]"), Color3.fromRGB(45, 130, 205))
local btnNitro = makeActionBtn(2, tr("GIỮ NITRO [F]", "HOLD NITRO [F]"), Color3.fromRGB(220, 85, 35))
local btnRecall = makeActionBtn(3, tr("VỀ XƯỞNG [R]", "WORKSHOP [R]"), Color3.fromRGB(50, 155, 95))
local btnShop = makeActionBtn(4, tr("NÂNG CẤP", "UPGRADES"), Color3.fromRGB(140, 65, 190))
addGlossGradient(btnNitro, Color3.fromRGB(255, 255, 255), Color3.fromRGB(205, 190, 185))

-- Dải nút kỹ năng gọn phía trên bottomRow (chỉ hiện khi đang lái xe, cao 48px chuẩn chạm Mobile >= 44px!)
local driveSkillRow = Instance.new("Frame")
driveSkillRow.Name = "DriveSkillRow"
driveSkillRow.AnchorPoint = Vector2.new(0.5, 1)
driveSkillRow.Position = UDim2.new(0.5, 0, 1, -70)
driveSkillRow.Size = UDim2.fromOffset(268, 48)
driveSkillRow.BackgroundTransparency = 1
driveSkillRow.Visible = false
driveSkillRow.Parent = gui
driveSkillRowRef = driveSkillRow

local btnFlipCart = Instance.new("TextButton")
btnFlipCart.Name = "FlipCartButton"
btnFlipCart.AnchorPoint = Vector2.new(0.5, 0)
btnFlipCart.Position = UDim2.new(0.5, 0, 0, 0)
btnFlipCart.Size = UDim2.fromOffset(128, 48)
btnFlipCart.BackgroundColor3 = Color3.fromRGB(36, 132, 168)
btnFlipCart.Font = Enum.Font.GothamBold
btnFlipCart.TextScaled = true
btnFlipCart.TextColor3 = Color3.fromRGB(240, 252, 255)
btnFlipCart.Text = tr("↻ LẬT XE [G]", "↻ FLIP [G]")
btnFlipCart.Parent = driveSkillRow
flipBtnRef = btnFlipCart
addCorner(btnFlipCart, 10)
local flipSizeCstr = Instance.new("UISizeConstraint")
flipSizeCstr.MinSize = Vector2.new(44, 44)
flipSizeCstr.Parent = btnFlipCart
table.insert(minTapConstraints, flipSizeCstr)
local flipCstr = Instance.new("UITextSizeConstraint")
flipCstr.MinTextSize = 10
flipCstr.MaxTextSize = 13
flipCstr.Parent = btnFlipCart

local btnSpringJump = Instance.new("TextButton")
btnSpringJump.Name = "SpringJumpButton"
btnSpringJump.AnchorPoint = Vector2.new(1, 0)
btnSpringJump.Position = UDim2.new(1, 0, 0, 0)
btnSpringJump.Size = UDim2.fromOffset(128, 48)
btnSpringJump.BackgroundColor3 = Color3.fromRGB(95, 185, 42)
btnSpringJump.Font = Enum.Font.GothamBold
btnSpringJump.TextScaled = true
btnSpringJump.TextColor3 = Color3.fromRGB(245, 255, 230)
btnSpringJump.Text = tr("⬆ LÒ XO [E]", "⬆ SPRING [E]")
btnSpringJump.Visible = false
btnSpringJump.Parent = driveSkillRow
springBtnRef = btnSpringJump
addCorner(btnSpringJump, 10)
local sprSizeCstr = Instance.new("UISizeConstraint")
sprSizeCstr.MinSize = Vector2.new(44, 44)
sprSizeCstr.Parent = btnSpringJump
table.insert(minTapConstraints, sprSizeCstr)
local sprCstr = Instance.new("UITextSizeConstraint")
sprCstr.MinTextSize = 10
sprCstr.MaxTextSize = 13
sprCstr.Parent = btnSpringJump

-- 5. Bảng Shop Nâng Cấp Ốc Vít Vàng, Màu Lửa Nitro, Giftcode & VIP Robux
local shopModal = Instance.new("Frame")
shopModal.AnchorPoint = Vector2.new(0.5, 0.5)
shopModal.Position = UDim2.fromScale(0.5, 0.51)
shopModal.Size = UDim2.fromOffset(435, 342)
shopModal.BackgroundColor3 = Color3.fromRGB(18, 22, 30)
shopModal.Visible = false
shopModal.Parent = gui
addCorner(shopModal, 14)

local shopStroke = Instance.new("UIStroke")
shopStroke.Color = Color3.fromRGB(245, 190, 65)
shopStroke.Thickness = 1.5
shopStroke.Parent = shopModal

local shopHeader = Instance.new("TextLabel")
shopHeader.Position = UDim2.fromOffset(14, 0)
shopHeader.Size = UDim2.new(1, -56, 0, 38)
shopHeader.BackgroundTransparency = 1
shopHeader.Font = Enum.Font.GothamBold
shopHeader.TextSize = 14
shopHeader.TextXAlignment = Enum.TextXAlignment.Left
shopHeader.TextColor3 = Color3.fromRGB(255, 220, 95)
shopHeader.Text = tr("XƯỞNG NÂNG CẤP  |  Kho: 65 Ốc Vít", "WORKSHOP UPGRADES  |  65 Bolts")
shopHeader.Parent = shopModal

local closeShopBtn = Instance.new("TextButton")
closeShopBtn.AnchorPoint = Vector2.new(1, 0)
closeShopBtn.Position = UDim2.new(1, -8, 0, 6)
closeShopBtn.Size = UDim2.fromOffset(30, 26)
closeShopBtn.BackgroundColor3 = Color3.fromRGB(185, 55, 55)
closeShopBtn.Font = Enum.Font.GothamBold
closeShopBtn.TextSize = 14
closeShopBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
closeShopBtn.Text = "X"
closeShopBtn.Parent = shopModal
addCorner(closeShopBtn, 7)
closeShopBtn.Activated:Connect(function()
	shopModal.Visible = false
end)

-- Thanh nhập Giftcode ngay đầu cửa sổ XƯỞNG NÂNG CẤP
local giftcodeBar = Instance.new("Frame")
giftcodeBar.Name = "GiftcodeBar"
giftcodeBar.Position = UDim2.fromOffset(12, 40)
giftcodeBar.Size = UDim2.new(1, -24, 0, 32)
giftcodeBar.BackgroundTransparency = 1
giftcodeBar.Parent = shopModal

local giftcodeInput = Instance.new("TextBox")
giftcodeInput.Name = "GiftcodeTextBox"
giftcodeInput.Position = UDim2.fromOffset(0, 0)
giftcodeInput.Size = UDim2.new(1, -102, 1, 0)
giftcodeInput.BackgroundColor3 = Color3.fromRGB(28, 34, 48)
giftcodeInput.Font = Enum.Font.GothamBold
giftcodeInput.TextSize = 12
giftcodeInput.TextColor3 = Color3.fromRGB(245, 250, 255)
giftcodeInput.PlaceholderText = tr("Nhập Giftcode (VD: GLOBAL31, FRONT30, DRAW1000)...", "Enter Code (e.g. GLOBAL31, FRONT30, DRAW1000)...")
giftcodeInput.PlaceholderColor3 = Color3.fromRGB(145, 160, 185)
giftcodeInput.Text = ""
giftcodeInput.ClearTextOnFocus = false
giftcodeInput.Parent = giftcodeBar
addCorner(giftcodeInput, 7)

local giftInputStroke = Instance.new("UIStroke")
giftInputStroke.Color = Color3.fromRGB(85, 165, 225)
giftInputStroke.Thickness = 1.2
giftInputStroke.Parent = giftcodeInput

local redeemCodeBtn = Instance.new("TextButton")
redeemCodeBtn.Name = "RedeemGiftcodeButton"
redeemCodeBtn.AnchorPoint = Vector2.new(1, 0)
redeemCodeBtn.Position = UDim2.new(1, 0, 0, 0)
redeemCodeBtn.Size = UDim2.fromOffset(96, 32)
redeemCodeBtn.BackgroundColor3 = Color3.fromRGB(45, 175, 95)
redeemCodeBtn.Font = Enum.Font.GothamBold
redeemCodeBtn.TextSize = 12
redeemCodeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
redeemCodeBtn.Text = tr("NHẬN MÃ", "REDEEM")
redeemCodeBtn.Parent = giftcodeBar
addCorner(redeemCodeBtn, 7)

local function submitGiftcode()
	local raw = string.match(giftcodeInput.Text, "^%s*(.-)%s*$") or ""
	if #raw == 0 then
		showBanner(tr("Hãy nhập mã Giftcode vào ô trước khi bấm NHẬN MÃ!", "Type a Giftcode first before tapping REDEEM!"), Color3.fromRGB(255, 200, 95))
		return
	end
	RemotesInit.GetEvent("RedeemGiftcodeRequest"):FireServer(raw)
	giftcodeInput.Text = ""
end

redeemCodeBtn.Activated:Connect(submitGiftcode)
giftcodeInput.FocusLost:Connect(function(enterPressed: boolean)
	if enterPressed then
		submitGiftcode()
	end
end)

shopModal:GetPropertyChangedSignal("Visible"):Connect(function()
	if not shopModal.Visible then
		giftcodeInput:ReleaseFocus()
	end
end)

local shopScroll = Instance.new("ScrollingFrame")
shopScroll.Position = UDim2.fromOffset(12, 78)
shopScroll.Size = UDim2.new(1, -24, 1, -88)
shopScroll.BackgroundTransparency = 1
shopScroll.BorderSizePixel = 0
shopScroll.ScrollBarThickness = 5
shopScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
shopScroll.CanvasSize = UDim2.fromOffset(0, 0)
shopScroll.Parent = shopModal

local shopList = Instance.new("UIListLayout")
shopList.Padding = UDim.new(0, 6)
shopList.SortOrder = Enum.SortOrder.LayoutOrder
shopList.Parent = shopScroll

local shopOrderSeq = 30
local function addShopRow(txt: string, bg: Color3, cb: () -> (), layoutOrder: number?): TextButton
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, -8, 0, 35)
	b.BackgroundColor3 = bg
	b.Font = Enum.Font.GothamBold
	b.TextSize = 12
	b.TextWrapped = true
	b.TextColor3 = Color3.fromRGB(255, 255, 255)
	b.Text = txt
	if layoutOrder then
		b.LayoutOrder = layoutOrder
	else
		shopOrderSeq += 1
		b.LayoutOrder = shopOrderSeq
	end
	b.Parent = shopScroll
	addCorner(b, 8)
	b.Activated:Connect(function()
		playUiSfx("Click", 2.1)
		cb()
	end)
	return b
end

local rowLoginStreak = addShopRow("[ĐIỂM DANH NGÀY 1/7] Nhận Ngay +35 Ốc Vít Vàng!", Color3.fromRGB(195, 135, 25), function()
	RemotesInit.GetEvent("ClaimLoginStreakRequest"):FireServer()
end, 12)

local rowWeeklyChallenge = addShopRow("[THỬ THÁCH TUẦN] Đang đồng bộ nhiệm vụ tuần...", Color3.fromRGB(38, 96, 138), function()
	RemotesInit.GetEvent("ClaimWeeklyChallengeRequest"):FireServer()
end, 14)

local questRowBtns: { [string]: TextButton } = {}
for idx, qId in ipairs(GameConfig.DAILY_QUEST_ORDER) do
	local qSpec = GameConfig.DAILY_QUESTS[qId]
	if qSpec then
		questRowBtns[qId] = addShopRow(
			string.format("[NV NGÀY 0/%d] %s (+%d Vít)", qSpec.Target, qSpec.Title, qSpec.RewardBolts),
			Color3.fromRGB(45, 78, 120),
			function()
				RemotesInit.GetEvent("ClaimDailyQuestRequest"):FireServer(qId)
			end,
			15 + idx
		)
	end
end

local achRowBtns: { [string]: TextButton } = {}
for idx, achId in ipairs(GameConfig.ACHIEVEMENT_ORDER) do
	local aSpec = GameConfig.ACHIEVEMENTS[achId]
	if aSpec then
		achRowBtns[achId] = addShopRow(
			string.format("[THÀNH TỰU 0/%d%s] %s (+%d Vít)", aSpec.Target, aSpec.UnitLabel, aSpec.Title, aSpec.RewardBolts),
			Color3.fromRGB(58, 66, 98),
			function()
				RemotesInit.GetEvent("ClaimAchievementRequest"):FireServer(achId)
			end,
			60 + idx
		)
	end
end

local rowIron = addShopRow("[ỐC VÍT: 160] Mở Khóa Khung Thép Gia Cường (90 HP/Khối)", Color3.fromRGB(70, 95, 125), function()
	RemotesInit.GetEvent("BuyUpgradeRequest"):FireServer("IronFrameUpgrade")
end)

local rowInk = addShopRow("[ỐC VÍT: 200] Bình Mực Thiết Kế Lớn (Vẽ Tới 24 Khối)", Color3.fromRGB(45, 120, 135), function()
	RemotesInit.GetEvent("BuyUpgradeRequest"):FireServer("InkQuotaUpgrade")
end)

local rowTurbo = addShopRow("[ỐC VÍT: 250] Động Cơ Phản Lực Cấp 2 (+35% Lực Nitro)", Color3.fromRGB(165, 80, 40), function()
	RemotesInit.GetEvent("BuyUpgradeRequest"):FireServer("TurboNitroUpgrade")
end)

local rowExtraGarage = addShopRow("[ỐC VÍT: 450] Mở Rộng Gara Khe 4 (Lưu Thêm Bản Vẽ Thứ 4)", Color3.fromRGB(52, 118, 165), function()
	RemotesInit.GetEvent("BuyUpgradeRequest"):FireServer("ExtraGarageSlotUpgrade")
end)

local shopPreviewCams: { { Cam: Camera, Dist: number, Height: number, Phase: number } } = {}

local function addShopPreviewRow(
	bg: Color3,
	buildModelFn: (WorldModel) -> (),
	phase: number,
	cb: () -> ()
): (TextButton, TextLabel)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(1, -8, 0, 46)
	b.BackgroundColor3 = bg
	b.Text = ""
	b.AutoButtonColor = true
	shopOrderSeq += 1
	b.LayoutOrder = shopOrderSeq
	b.Parent = shopScroll
	addCorner(b, 8)

	local vp = Instance.new("ViewportFrame")
	vp.Position = UDim2.fromOffset(5, 4)
	vp.Size = UDim2.fromOffset(44, 38)
	vp.BackgroundColor3 = Color3.fromRGB(16, 20, 30)
	vp.BorderSizePixel = 0
	vp.Ambient = Color3.fromRGB(185, 200, 225)
	vp.LightColor = Color3.fromRGB(255, 250, 240)
	vp.LightDirection = Vector3.new(-1, -1.2, -1)
	vp.Parent = b
	addCorner(vp, 6)

	local wm = Instance.new("WorldModel")
	wm.Parent = vp
	buildModelFn(wm)

	local cam = Instance.new("Camera")
	cam.FieldOfView = 42
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 1.35, 4.1), Vector3.zero)
	cam.Parent = vp
	vp.CurrentCamera = cam
	table.insert(shopPreviewCams, { Cam = cam, Dist = 4.1, Height = 1.35, Phase = phase })

	local lbl = Instance.new("TextLabel")
	lbl.Position = UDim2.fromOffset(55, 2)
	lbl.Size = UDim2.new(1, -63, 1, -4)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 12
	lbl.TextWrapped = true
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	lbl.Text = ""
	lbl.Parent = b

	b.Activated:Connect(function()
		playUiSfx("Click", 2.1)
		cb()
	end)
	return b, lbl
end

local function buildFlamePreview(wm: WorldModel, skinId: string)
	local spec = GameConfig.FLAME_SKINS[skinId] or GameConfig.FLAME_SKINS.ClassicOrange
	local nozzle = Instance.new("Part")
	nozzle.Shape = Enum.PartType.Cylinder
	nozzle.Size = Vector3.new(0.85, 0.9, 0.9)
	nozzle.Anchored = true
	nozzle.Material = Enum.Material.Metal
	nozzle.Color = Color3.fromRGB(58, 66, 82)
	nozzle.CFrame = CFrame.new(-0.75, 0, 0)
	nozzle.Parent = wm

	local core = Instance.new("Part")
	core.Shape = Enum.PartType.Ball
	core.Size = Vector3.new(1.05, 0.85, 0.85)
	core.Anchored = true
	core.Material = Enum.Material.Neon
	core.Color = spec.ColorStart
	core.CFrame = CFrame.new(0.05, 0, 0)
	core.Parent = wm

	local tail = Instance.new("Part")
	tail.Size = Vector3.new(1.15, 0.52, 0.52)
	tail.Anchored = true
	tail.Material = Enum.Material.Neon
	tail.Color = spec.ColorEnd
	tail.Transparency = 0.16
	tail.CFrame = CFrame.new(0.75, 0, 0) * CFrame.Angles(math.rad(15), 0, 0)
	tail.Parent = wm
end

local function buildPaintPreview(wm: WorldModel, themeId: string)
	local spec = GameConfig.PAINT_THEMES[themeId] or GameConfig.PAINT_THEMES.DefaultMaterial
	local chassis = Instance.new("Part")
	chassis.Size = Vector3.new(2.2, 0.65, 1.15)
	chassis.Anchored = true
	chassis.Material = if spec.UseMaterialColor then Enum.Material.WoodPlanks else Enum.Material.SmoothPlastic
	chassis.Color = spec.Color
	chassis.CFrame = CFrame.new(0, 0.05, 0)
	chassis.Parent = wm

	local seat = Instance.new("Part")
	seat.Size = Vector3.new(0.7, 0.65, 0.72)
	seat.Anchored = true
	seat.Material = Enum.Material.SmoothPlastic
	seat.Color = Color3.fromRGB(250, 204, 48)
	seat.CFrame = CFrame.new(-0.1, 0.68, 0)
	seat.Parent = wm

	for _, xOff in ipairs({ -0.78, 0.78 }) do
		local wheel = Instance.new("Part")
		wheel.Shape = Enum.PartType.Cylinder
		wheel.Size = Vector3.new(0.42, 0.85, 0.85)
		wheel.Anchored = true
		wheel.Material = Enum.Material.Rubber
		wheel.Color = Color3.fromRGB(34, 38, 46)
		wheel.CFrame = CFrame.new(xOff, -0.35, 0.58) * CFrame.Angles(0, math.rad(90), 0)
		wheel.Parent = wm
	end
end

local flameLabelMap: { [string]: TextLabel } = {}
local paintLabelMap: { [string]: TextLabel } = {}

local rowFlamePlasma, lblFlamePlasma = addShopPreviewRow(Color3.fromRGB(35, 120, 210), function(wm)
	buildFlamePreview(wm, "PlasmaBlue")
end, 0.4, function()
	RemotesInit.GetEvent("FlameSkinRequest"):FireServer("PlasmaBlue")
end)
flameLabelMap.PlasmaBlue = lblFlamePlasma

local rowFlameVoid, lblFlameVoid = addShopPreviewRow(Color3.fromRGB(115, 50, 195), function(wm)
	buildFlamePreview(wm, "VoidPurple")
end, 1.1, function()
	RemotesInit.GetEvent("FlameSkinRequest"):FireServer("VoidPurple")
end)
flameLabelMap.VoidPurple = lblFlameVoid

local rowFlameEmerald, lblFlameEmerald = addShopPreviewRow(Color3.fromRGB(30, 155, 85), function(wm)
	buildFlamePreview(wm, "EmeraldJet")
end, 1.8, function()
	RemotesInit.GetEvent("FlameSkinRequest"):FireServer("EmeraldJet")
end)
flameLabelMap.EmeraldJet = lblFlameEmerald

local rowFlameClassic, lblFlameClassic = addShopPreviewRow(Color3.fromRGB(185, 105, 35), function(wm)
	buildFlamePreview(wm, "ClassicOrange")
end, 2.5, function()
	RemotesInit.GetEvent("FlameSkinRequest"):FireServer("ClassicOrange")
end)
flameLabelMap.ClassicOrange = lblFlameClassic

local rowPaintCyber, lblPaintCyber = addShopPreviewRow(Color3.fromRGB(32, 138, 165), function(wm)
	buildPaintPreview(wm, "CyberCyan")
end, 0.6, function()
	RemotesInit.GetEvent("PaintThemeRequest"):FireServer("CyberCyan")
end)
paintLabelMap.CyberCyan = lblPaintCyber

local rowPaintCrimson, lblPaintCrimson = addShopPreviewRow(Color3.fromRGB(175, 42, 48), function(wm)
	buildPaintPreview(wm, "CrimsonRacer")
end, 1.3, function()
	RemotesInit.GetEvent("PaintThemeRequest"):FireServer("CrimsonRacer")
end)
paintLabelMap.CrimsonRacer = lblPaintCrimson

local rowPaintObsidian, lblPaintObsidian = addShopPreviewRow(Color3.fromRGB(42, 50, 74), function(wm)
	buildPaintPreview(wm, "ObsidianNeon")
end, 2.0, function()
	RemotesInit.GetEvent("PaintThemeRequest"):FireServer("ObsidianNeon")
end)
paintLabelMap.ObsidianNeon = lblPaintObsidian

local rowPaintSolar, lblPaintSolar = addShopPreviewRow(Color3.fromRGB(185, 138, 28), function(wm)
	buildPaintPreview(wm, "SolarGold")
end, 2.7, function()
	RemotesInit.GetEvent("PaintThemeRequest"):FireServer("SolarGold")
end)
paintLabelMap.SolarGold = lblPaintSolar

local rowPaintEmerald, lblPaintEmerald = addShopPreviewRow(Color3.fromRGB(28, 152, 98), function(wm)
	buildPaintPreview(wm, "PlasmaEmerald")
end, 3.4, function()
	RemotesInit.GetEvent("PaintThemeRequest"):FireServer("PlasmaEmerald")
end)
paintLabelMap.PlasmaEmerald = lblPaintEmerald

local rowPaintDefault, lblPaintDefault = addShopPreviewRow(Color3.fromRGB(122, 96, 66), function(wm)
	buildPaintPreview(wm, "DefaultMaterial")
end, 4.1, function()
	RemotesInit.GetEvent("PaintThemeRequest"):FireServer("DefaultMaterial")
end)
paintLabelMap.DefaultMaterial = lblPaintDefault

local rowWarpProd = addShopRow(
	tr("[ROBUX] Tên Lửa Đẩy Vọt +150M Qua Vực Đang Chạy", "[ROBUX] +150M Super Rocket Warp (Mid-Run Boost)"),
	Color3.fromRGB(205, 95, 35),
	function()
		RemotesInit.GetEvent("ShopPurchaseRequest"):FireServer("Product", "SuperRocketWarp")
	end
)

local rowRepairProd = addShopRow(
	tr("[ROBUX] Nạp Đầy 100% Nitro & Hàn Lại Khối Xe Đang Chạy", "[ROBUX] 100% Nitro Refill & Full Cart Repair"),
	Color3.fromRGB(45, 145, 165),
	function()
		RemotesInit.GetEvent("ShopPurchaseRequest"):FireServer("Product", "MidRunFullRepairNitro")
	end
)

local rowPackProd = addShopRow(
	tr("[ROBUX] Túi +300 Ốc Vít Vàng Chế Tạo", "[ROBUX] +300 Gold Bolts Crafting Pack"),
	Color3.fromRGB(185, 140, 30),
	function()
		RemotesInit.GetEvent("ShopPurchaseRequest"):FireServer("Product", "BoltPack300")
	end
)

local rowVIP = addShopRow("[VIP PASS] Bản Vẽ Titan Vàng (160 HP + 36 Khối + Tên Vàng)", Color3.fromRGB(195, 145, 25), function()
	RemotesInit.GetEvent("ShopPurchaseRequest"):FireServer("Gamepass", "TitaniumBlueprintVIP")
end)

local rowDouble = addShopRow("[PASS] Nhân Đôi Ốc Vít Vàng (x2 Mọi Lần Phóng Xe)", Color3.fromRGB(135, 60, 185), function()
	RemotesInit.GetEvent("ShopPurchaseRequest"):FireServer("Gamepass", "DoubleBoltsPass")
end)

local rowWheels = addShopRow("[PASS] Bánh Xe Địa Hình Khổng Lồ (Bám Dốc & Vượt Đá)", Color3.fromRGB(55, 140, 85), function()
	RemotesInit.GetEvent("ShopPurchaseRequest"):FireServer("Gamepass", "MonsterWheelsPass")
end)

-- 6. Quản lý trạng thái Giữ/Nhả Nitro chống kẹt tuyệt đối trên Cảm Ứng Mobile, Bàn Phím PC & Tay Cầm Console!
local ctrlRemote = RemotesInit.GetEvent("CartControlEvent")
local activeNitroPointer: InputObject? = nil
local isNitroKeyHeld = false
local isNitroGamepadHeld = false
local sentNitroState = false

local function updateNitroDesiredState()
	local wantNitro = (activeNitroPointer ~= nil) or isNitroKeyHeld or isNitroGamepadHeld
	if wantNitro ~= sentNitroState then
		sentNitroState = wantNitro
		btnNitro.BackgroundColor3 = if wantNitro then Color3.fromRGB(255, 145, 40) else Color3.fromRGB(220, 85, 35)
		ctrlRemote:FireServer("SetNitro", wantNitro)
	end
end

resetLocalNitroState = function(notifyServer: boolean)
	activeNitroPointer = nil
	isNitroKeyHeld = false
	isNitroGamepadHeld = false
	if notifyServer then
		updateNitroDesiredState()
	else
		sentNitroState = false
		btnNitro.BackgroundColor3 = Color3.fromRGB(220, 85, 35)
	end
end

local function toggleDrawBoardSafe()
	giftcodeInput:ReleaseFocus()
	summaryCard.Visible = false
	guideModal.Visible = false
	shopModal.Visible = false
	if settingsModalRef then
		settingsModalRef.Visible = false
	end
	drawBoard.Visible = not drawBoard.Visible
	if not drawBoard.Visible then
		shareCodeInput:ReleaseFocus()
	end
end

local function triggerRecallSafe()
	activeNitroPointer = nil
	isNitroKeyHeld = false
	isNitroGamepadHeld = false
	updateNitroDesiredState()
	ctrlRemote:FireServer("RecallToWorkshop")
	shareCodeInput:ReleaseFocus()
	giftcodeInput:ReleaseFocus()
	summaryCard.Visible = false
	shopModal.Visible = false
	guideModal.Visible = false
	if settingsModalRef then
		settingsModalRef.Visible = false
	end
	drawBoard.Visible = true
end

btnOpenDraw.Activated:Connect(toggleDrawBoardSafe)

btnShop.Activated:Connect(function()
	shareCodeInput:ReleaseFocus()
	summaryCard.Visible = false
	guideModal.Visible = false
	drawBoard.Visible = false
	if settingsModalRef then
		settingsModalRef.Visible = false
	end
	shopModal.Visible = not shopModal.Visible
	if not shopModal.Visible then
		giftcodeInput:ReleaseFocus()
	end
end)

btnRecall.Activated:Connect(triggerRecallSafe)

local lastFlipClientReq = 0
local function triggerFlipCartSafe()
	if not hasActiveCart then
		return
	end
	local now = os.clock()
	if (now - lastFlipClientReq) < 0.6 then
		return
	end
	lastFlipClientReq = now
	playUiSfx("Click", 1.75)
	ctrlRemote:FireServer("FlipCart")
end
btnFlipCart.Activated:Connect(triggerFlipCartSafe)

local lastSpringClientReq = 0
local hasSpringBlocksActive = false
local function triggerSpringJumpSafe()
	if not hasActiveCart then
		return
	end
	local now = os.clock()
	if (now - lastSpringClientReq) < 0.3 then
		return
	end
	lastSpringClientReq = now
	if hasSpringBlocksActive then
		playUiSfx("Click", 2.35)
	end
	ctrlRemote:FireServer("SpringJump")
end
btnSpringJump.Activated:Connect(triggerSpringJumpSafe)

btnNitro.InputBegan:Connect(function(inp: InputObject)
	if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
		activeNitroPointer = inp
		updateNitroDesiredState()
	end
end)

UserInputService.InputBegan:Connect(function(input: InputObject, gp: boolean)
	if gp then
		return
	end
	local ov = gui:FindFirstChild("TitleOverlay")
	if ov and ov:IsA("GuiObject") and ov.Visible then
		return
	end
	if input.KeyCode == Enum.KeyCode.B or input.KeyCode == Enum.KeyCode.DPadUp then
		toggleDrawBoardSafe()
	elseif input.KeyCode == Enum.KeyCode.F then
		isNitroKeyHeld = true
		updateNitroDesiredState()
	elseif input.KeyCode == Enum.KeyCode.ButtonX then
		isNitroGamepadHeld = true
		updateNitroDesiredState()
	elseif input.KeyCode == Enum.KeyCode.R or input.KeyCode == Enum.KeyCode.ButtonY then
		triggerRecallSafe()
	elseif (input.KeyCode == Enum.KeyCode.G or input.KeyCode == Enum.KeyCode.ButtonL1) and hasActiveCart then
		triggerFlipCartSafe()
	elseif (input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.ButtonR1) and hasActiveCart then
		triggerSpringJumpSafe()
	elseif input.KeyCode == Enum.KeyCode.Z and drawBoard.Visible then
		if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl) then
			performUndo()
		end
	end
end)

-- Nhả Nitro & Nhả Cọ Vẽ an toàn trên toàn màn hình (kể cả khi ngón tay đã trượt khỏi nút btnNitro!)
UserInputService.InputEnded:Connect(function(inp: InputObject)
	if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
		isPointerDown = false
		strokeSnapshotPending = false
	end
	if inp == activeNitroPointer then
		activeNitroPointer = nil
		updateNitroDesiredState()
	end
	if inp.KeyCode == Enum.KeyCode.F then
		isNitroKeyHeld = false
		updateNitroDesiredState()
	elseif inp.KeyCode == Enum.KeyCode.ButtonX then
		isNitroGamepadHeld = false
		updateNitroDesiredState()
	end
end)

UserInputService.WindowFocusReleased:Connect(function()
	isPointerDown = false
	strokeSnapshotPending = false
	activeNitroPointer = nil
	isNitroKeyHeld = false
	isNitroGamepadHeld = false
	updateNitroDesiredState()
end)

-- 7. Cập nhật dữ liệu từ Server & leaderstats + Đồng bộ Song Ngữ Live VI <-> EN
local lastKnownBolts: number? = nil
local lastPerksCache: { [string]: unknown }? = nil
local function syncBoltsLabel(val: number, silent: boolean?)
	if not silent and lastKnownBolts ~= nil and val > lastKnownBolts then
		if not hasActiveCart then
			playUiSfx("Reward", 1.35)
		end
		boltsHudLbl.BackgroundColor3 = Color3.fromRGB(145, 112, 32)
		TweenService:Create(boltsHudLbl, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			BackgroundColor3 = Color3.fromRGB(44, 38, 22),
		}):Play()
	end
	lastKnownBolts = val
	boltsHudLbl.Text = tr(string.format("ỐC VÍT: %d", val), string.format("BOLTS: %d", val))
	shopHeader.Text = tr(
		string.format("XƯỞNG NÂNG CẤP  |  Kho: %d Ốc Vít", val),
		string.format("WORKSHOP UPGRADES  |  %d Bolts", val)
	)
end

task.spawn(function()
	local ls = localPlayer:WaitForChild("leaderstats", 15)
	local boltsVal = if ls then ls:WaitForChild("Oc Vit Vang", 10) :: IntValue? else nil
	if boltsVal then
		syncBoltsLabel(boltsVal.Value)
		boltsVal.Changed:Connect(function(newVal: number)
			syncBoltsLabel(newVal)
		end)
	end
end)

local function applyShopLanguageAndPerks(perks: { [string]: unknown }?)
	local p: { [string]: unknown } = perks or {}
	local hasIron = (p.HasIron == true) or (p.HasVIP == true)
	local hasInk = (p.HasInk == true) or (p.HasVIP == true)
	local hasTurbo = (p.HasTurbo == true)
	local hasExtraGarage = (p.HasExtraGarage == true) or (p.HasVIP == true)
	local hasVIP = (p.HasVIP == true)
	local hasDouble = (p.HasDoubleBolts == true)
	local hasWheels = (p.HasMonsterWheels == true)

	local unlockedTag = tr("[ĐÃ MỞ KHÓA]", "[UNLOCKED]")
	local ownedTag = tr("[ĐÃ SỞ HỮU]", "[OWNED]")
	local boltTag = tr("ỐC VÍT", "BOLTS")

	rowIron.Text = if hasIron
		then string.format("%s %s", unlockedTag, Localization.GetUpgradeName("IronFrameUpgrade", currentLang))
		else string.format("[%s: %d] %s", boltTag, GameConfig.UPGRADES.IronFrameUpgrade.CostBolts, Localization.GetUpgradeName("IronFrameUpgrade", currentLang))
	rowInk.Text = if hasInk
		then string.format("%s %s", unlockedTag, Localization.GetUpgradeName("InkQuotaUpgrade", currentLang))
		else string.format("[%s: %d] %s", boltTag, GameConfig.UPGRADES.InkQuotaUpgrade.CostBolts, Localization.GetUpgradeName("InkQuotaUpgrade", currentLang))
	rowTurbo.Text = if hasTurbo
		then string.format("%s %s", unlockedTag, Localization.GetUpgradeName("TurboNitroUpgrade", currentLang))
		else string.format("[%s: %d] %s", boltTag, GameConfig.UPGRADES.TurboNitroUpgrade.CostBolts, Localization.GetUpgradeName("TurboNitroUpgrade", currentLang))
	rowExtraGarage.Text = if hasExtraGarage
		then string.format("%s %s", unlockedTag, Localization.GetUpgradeName("ExtraGarageSlotUpgrade", currentLang))
		else string.format("[%s: %d] %s", boltTag, GameConfig.UPGRADES.ExtraGarageSlotUpgrade.CostBolts, Localization.GetUpgradeName("ExtraGarageSlotUpgrade", currentLang))

	rowWarpProd.Text = tr("[ROBUX] Tên Lửa Đẩy Vọt +150M Qua Vực Đang Chạy", "[ROBUX] +150M Super Rocket Warp (Mid-Run Boost)")
	rowRepairProd.Text = tr("[ROBUX] Nạp Đầy 100% Nitro & Hàn Lại Khối Xe Đang Chạy", "[ROBUX] 100% Nitro Refill & Full Cart Repair")
	rowPackProd.Text = tr("[ROBUX] Túi +300 Ốc Vít Vàng Chế Tạo", "[ROBUX] +300 Gold Bolts Crafting Pack")

	rowVIP.Text = if hasVIP
		then string.format("%s %s", ownedTag, Localization.GetGamepassName("TitaniumBlueprintVIP", currentLang))
		else string.format("[VIP PASS] %s", Localization.GetGamepassName("TitaniumBlueprintVIP", currentLang))
	rowDouble.Text = if hasDouble
		then string.format("%s %s", ownedTag, Localization.GetGamepassName("DoubleBoltsPass", currentLang))
		else string.format("[PASS] %s", Localization.GetGamepassName("DoubleBoltsPass", currentLang))
	rowWheels.Text = if hasWheels
		then string.format("%s %s", ownedTag, Localization.GetGamepassName("MonsterWheelsPass", currentLang))
		else string.format("[PASS] %s", Localization.GetGamepassName("MonsterWheelsPass", currentLang))

	-- Đồng bộ trạng thái Màu Lửa Phản Lực Nitro (FLAME_SKINS)
	local ownedSkins: { [string]: unknown } = if type(p.OwnedFlameSkins) == "table"
		then (p.OwnedFlameSkins :: { [string]: unknown })
		else { ClassicOrange = true }
	local equippedSkin = if type(p.EquippedFlameSkin) == "string" then p.EquippedFlameSkin else "ClassicOrange"
	local flamePrefix = tr("Màu Lửa Nitro", "Nitro Flame")
	local function updateFlameRow(_btn: TextButton, skinId: string)
		local spec = GameConfig.FLAME_SKINS[skinId]
		local lbl = flameLabelMap[skinId]
		if not spec or not lbl then
			return
		end
		local localizedName = Localization.GetFlameSkinName(skinId, currentLang)
		if equippedSkin == skinId then
			lbl.Text = string.format("%s %s: %s", tr("[ĐANG DÙNG]", "[EQUIPPED]"), flamePrefix, localizedName)
		elseif ownedSkins[skinId] == true or spec.CostBolts == 0 then
			lbl.Text = string.format("%s %s: %s", tr("[TRANG BỊ]", "[EQUIP]"), flamePrefix, localizedName)
		else
			lbl.Text = string.format("[%s: %d] %s: %s", boltTag, spec.CostBolts, flamePrefix, localizedName)
		end
	end
	updateFlameRow(rowFlamePlasma, "PlasmaBlue")
	updateFlameRow(rowFlameVoid, "VoidPurple")
	updateFlameRow(rowFlameEmerald, "EmeraldJet")
	updateFlameRow(rowFlameClassic, "ClassicOrange")

	-- Đồng bộ trạng thái Sơn Khung Xe (PAINT_THEMES)
	local ownedPaints: { [string]: unknown } = if type(p.OwnedPaintThemes) == "table"
		then (p.OwnedPaintThemes :: { [string]: unknown })
		else { DefaultMaterial = true }
	local equippedPaint = if type(p.EquippedPaintTheme) == "string" then p.EquippedPaintTheme else "DefaultMaterial"
	local paintPrefix = tr("Sơn Khung Xe", "Cart Paint")
	local function updatePaintRow(_btn: TextButton, themeId: string)
		local spec = GameConfig.PAINT_THEMES[themeId]
		local lbl = paintLabelMap[themeId]
		if not spec or not lbl then
			return
		end
		local localizedName = Localization.GetPaintThemeName(themeId, currentLang)
		if equippedPaint == themeId then
			lbl.Text = string.format("%s %s: %s", tr("[ĐANG DÙNG]", "[EQUIPPED]"), paintPrefix, localizedName)
		elseif ownedPaints[themeId] == true or spec.CostBolts == 0 then
			lbl.Text = string.format("%s %s: %s", tr("[TRANG BỊ]", "[EQUIP]"), paintPrefix, localizedName)
		else
			lbl.Text = string.format("[%s: %d] %s: %s", boltTag, spec.CostBolts, paintPrefix, localizedName)
		end
	end
	updatePaintRow(rowPaintCyber, "CyberCyan")
	updatePaintRow(rowPaintCrimson, "CrimsonRacer")
	updatePaintRow(rowPaintObsidian, "ObsidianNeon")
	updatePaintRow(rowPaintSolar, "SolarGold")
	updatePaintRow(rowPaintEmerald, "PlasmaEmerald")
	updatePaintRow(rowPaintDefault, "DefaultMaterial")

	-- Đồng bộ Chuỗi Điểm Danh 7 Ngày + Thử Thách Tuần + Nhiệm Vụ Ngày + Thành Tựu
	local readyRewardCount = 0
	local unitBoltShort = tr("Vít", "Bolts")
	if type(p.LoginStreak) == "table" then
		local loginTbl = p.LoginStreak :: { [string]: unknown }
		local canClaim = (loginTbl.CanClaimToday == true)
		local curStreak = math.floor(tonumber(loginTbl.CurrentStreak) or 0)
		local nextDay = math.floor(tonumber(loginTbl.NextRewardDay) or 1)
		local nextBolts = math.floor(tonumber(loginTbl.NextRewardBolts) or 35)
		if canClaim then
			readyRewardCount += 1
			rowLoginStreak.LayoutOrder = 1
			rowLoginStreak.Text = tr(
				string.format("[ĐIỂM DANH NGÀY %d/7] Nhận Ngay +%d Ốc Vít Vàng!", nextDay, nextBolts),
				string.format("[DAILY LOGIN DAY %d/7] Claim +%d Gold Bolts!", nextDay, nextBolts)
			)
			rowLoginStreak.BackgroundColor3 = Color3.fromRGB(205, 140, 25)
		else
			rowLoginStreak.LayoutOrder = 80
			rowLoginStreak.Text = tr(
				string.format("[ĐÃ ĐIỂM DANH] Chuỗi %d Ngày — Ngày mai nhận +%d Vít!", curStreak, nextBolts),
				string.format("[CLAIMED] %d-Day Streak — Tomorrow +%d Bolts!", curStreak, nextBolts)
			)
			rowLoginStreak.BackgroundColor3 = Color3.fromRGB(40, 68, 56)
		end
	else
		rowLoginStreak.Text = tr("[ĐIỂM DANH NGÀY 1/7] Nhận Ngay +35 Ốc Vít Vàng!", "[DAILY LOGIN DAY 1/7] Claim +35 Gold Bolts!")
	end

	if type(p.WeeklyChallenge) == "table" then
		local weeklyTbl = p.WeeklyChallenge :: { [string]: unknown }
		local wKey = math.floor(tonumber(weeklyTbl.WeekKey) or 0)
		local wSpec = GameConfig.GetActiveWeeklyChallenge(wKey)
		local wTitle = Localization.GetWeeklyTitle(wSpec.Id, currentLang)
		local wProg = math.min(wSpec.Target, math.floor(tonumber(weeklyTbl.Progress) or 0))
		local wClaimed = (weeklyTbl.Claimed == true)
		if wClaimed then
			rowWeeklyChallenge.LayoutOrder = 81
			rowWeeklyChallenge.Text = tr(
				string.format("[ĐÃ NHẬN TUẦN NÀY] %s (+%d Vít)", wTitle, wSpec.RewardBolts),
				string.format("[WEEKLY CLAIMED] %s (+%d Bolts)", wTitle, wSpec.RewardBolts)
			)
			rowWeeklyChallenge.BackgroundColor3 = Color3.fromRGB(38, 62, 54)
		elseif wProg >= wSpec.Target then
			readyRewardCount += 1
			rowWeeklyChallenge.LayoutOrder = 2
			rowWeeklyChallenge.Text = tr(
				string.format("[NHẬN +%d VÍT!] THỬ THÁCH TUẦN: %s", wSpec.RewardBolts, wTitle),
				string.format("[CLAIM +%d BOLTS!] WEEKLY: %s", wSpec.RewardBolts, wTitle)
			)
			rowWeeklyChallenge.BackgroundColor3 = Color3.fromRGB(28, 165, 175)
		else
			rowWeeklyChallenge.LayoutOrder = 14
			rowWeeklyChallenge.Text = tr(
				string.format("[TUẦN %d/%d%s] %s (+%d Vít)", wProg, wSpec.Target, wSpec.UnitLabel, wTitle, wSpec.RewardBolts),
				string.format("[WEEKLY %d/%d%s] %s (+%d Bolts)", wProg, wSpec.Target, wSpec.UnitLabel, wTitle, wSpec.RewardBolts)
			)
			rowWeeklyChallenge.BackgroundColor3 = Color3.fromRGB(38, 96, 138)
		end
	else
		rowWeeklyChallenge.Text = tr("[THỬ THÁCH TUẦN] Đang đồng bộ nhiệm vụ tuần...", "[WEEKLY CHALLENGE] Syncing weekly goal...")
	end

	local dailyTbl: { [string]: unknown } = if type(p.DailyQuests) == "table" then (p.DailyQuests :: { [string]: unknown }) else {}
	local qProg: { [string]: unknown } = if type(dailyTbl.Progress) == "table" then (dailyTbl.Progress :: { [string]: unknown }) else {}
	local qClaimed: { [string]: unknown } = if type(dailyTbl.Claimed) == "table" then (dailyTbl.Claimed :: { [string]: unknown }) else {}
	for idx, qId in ipairs(GameConfig.DAILY_QUEST_ORDER) do
		local spec = GameConfig.DAILY_QUESTS[qId]
		local btn = questRowBtns[qId]
		if spec and btn then
			local qTitle = Localization.GetDailyQuestTitle(qId, currentLang)
			local curVal = math.min(spec.Target, math.floor(tonumber(qProg[qId]) or 0))
			local isClaimed = (qClaimed[qId] == true)
			if isClaimed then
				btn.LayoutOrder = 82 + idx
				btn.Text = string.format("%s %s (+%d %s)", tr("[ĐÃ NHẬN]", "[CLAIMED]"), qTitle, spec.RewardBolts, unitBoltShort)
				btn.BackgroundColor3 = Color3.fromRGB(38, 62, 52)
			elseif curVal >= spec.Target then
				readyRewardCount += 1
				btn.LayoutOrder = 2 + idx
				btn.Text = tr(
					string.format("[NHẬN +%d VÍT!] %s (%d/%d)", spec.RewardBolts, qTitle, curVal, spec.Target),
					string.format("[CLAIM +%d BOLTS!] %s (%d/%d)", spec.RewardBolts, qTitle, curVal, spec.Target)
				)
				btn.BackgroundColor3 = Color3.fromRGB(40, 165, 85)
			else
				btn.LayoutOrder = 15 + idx
				btn.Text = tr(
					string.format("[NV NGÀY %d/%d] %s (+%d Vít)", curVal, spec.Target, qTitle, spec.RewardBolts),
					string.format("[DAILY %d/%d] %s (+%d Bolts)", curVal, spec.Target, qTitle, spec.RewardBolts)
				)
				btn.BackgroundColor3 = Color3.fromRGB(45, 78, 120)
			end
		end
	end

	local achTbl: { [string]: unknown } = if type(p.Achievements) == "table" then (p.Achievements :: { [string]: unknown }) else {}
	local aProg: { [string]: unknown } = if type(achTbl.Progress) == "table" then (achTbl.Progress :: { [string]: unknown }) else {}
	local aReady: { [string]: unknown } = if type(achTbl.Ready) == "table" then (achTbl.Ready :: { [string]: unknown }) else {}
	local aClaimed: { [string]: unknown } = if type(achTbl.Claimed) == "table" then (achTbl.Claimed :: { [string]: unknown }) else {}
	for idx, achId in ipairs(GameConfig.ACHIEVEMENT_ORDER) do
		local spec = GameConfig.ACHIEVEMENTS[achId]
		local btn = achRowBtns[achId]
		if spec and btn then
			local aTitle = Localization.GetAchievementTitle(achId, currentLang)
			local curVal = math.min(spec.Target, math.floor(tonumber(aProg[achId]) or 0))
			local isReady = (aReady[achId] == true)
			local isClaimed = (aClaimed[achId] == true)
			if isClaimed then
				btn.LayoutOrder = 90 + idx
				btn.Text = string.format("%s %s (+%d %s)", tr("[HOÀN TẤT]", "[DONE]"), aTitle, spec.RewardBolts, unitBoltShort)
				btn.BackgroundColor3 = Color3.fromRGB(36, 56, 50)
			elseif isReady then
				readyRewardCount += 1
				btn.LayoutOrder = 5 + idx
				btn.Text = tr(
					string.format("[NHẬN +%d VÍT!] Thành Tựu: %s", spec.RewardBolts, aTitle),
					string.format("[CLAIM +%d BOLTS!] Achievement: %s", spec.RewardBolts, aTitle)
				)
				btn.BackgroundColor3 = Color3.fromRGB(195, 130, 25)
			else
				btn.LayoutOrder = 60 + idx
				btn.Text = tr(
					string.format("[THÀNH TỰU %d/%d%s] %s (+%d Vít)", curVal, spec.Target, spec.UnitLabel, aTitle, spec.RewardBolts),
					string.format("[ACH %d/%d%s] %s (+%d Bolts)", curVal, spec.Target, spec.UnitLabel, aTitle, spec.RewardBolts)
				)
				btn.BackgroundColor3 = Color3.fromRGB(58, 66, 98)
			end
		end
	end

	if readyRewardCount > 0 then
		btnShop.Text = tr(string.format("NÂNG CẤP (%d!)", readyRewardCount), string.format("UPGRADES (%d!)", readyRewardCount))
		btnShop.BackgroundColor3 = Color3.fromRGB(195, 110, 35)
	else
		btnShop.Text = tr("NÂNG CẤP", "UPGRADES")
		btnShop.BackgroundColor3 = Color3.fromRGB(140, 65, 190)
	end
end

-- 8. Cài Đặt & Trợ Năng (SettingsModal, ZIndex = 22) + Màn Hình Chào Song Ngữ (TitleOverlay, ZIndex = 40)
local settingsModal = Instance.new("Frame")
settingsModal.Name = "PlayerSettingsModal"
settingsModal.AnchorPoint = Vector2.new(0.5, 0.5)
settingsModal.Position = UDim2.new(0.5, 0, 0.52, 0)
settingsModal.Size = UDim2.fromOffset(420, 286)
settingsModal.BackgroundColor3 = Color3.fromRGB(16, 22, 34)
settingsModal.BackgroundTransparency = 0.04
settingsModal.Visible = false
settingsModal.ZIndex = 22
settingsModal.Parent = gui
settingsModalRef = settingsModal
addCorner(settingsModal, 14)

local setStroke = Instance.new("UIStroke")
setStroke.Color = Color3.fromRGB(115, 210, 255)
setStroke.Thickness = 1.8
setStroke.Parent = settingsModal

local setTitle = Instance.new("TextLabel")
setTitle.Position = UDim2.fromOffset(14, 0)
setTitle.Size = UDim2.new(1, -56, 0, 38)
setTitle.BackgroundTransparency = 1
setTitle.Font = Enum.Font.GothamBlack
setTitle.TextSize = 14
setTitle.TextXAlignment = Enum.TextXAlignment.Left
setTitle.TextColor3 = Color3.fromRGB(185, 232, 255)
setTitle.Text = tr("CÀI ĐẶT & TRỢ NĂNG", "SETTINGS & ACCESSIBILITY")
setTitle.ZIndex = 23
setTitle.Parent = settingsModal

local setCloseBtn = Instance.new("TextButton")
setCloseBtn.AnchorPoint = Vector2.new(1, 0)
setCloseBtn.Position = UDim2.new(1, -8, 0, 6)
setCloseBtn.Size = UDim2.fromOffset(30, 26)
setCloseBtn.BackgroundColor3 = Color3.fromRGB(185, 55, 55)
setCloseBtn.Font = Enum.Font.GothamBold
setCloseBtn.TextSize = 14
setCloseBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
setCloseBtn.Text = "X"
setCloseBtn.ZIndex = 23
setCloseBtn.Parent = settingsModal
addCorner(setCloseBtn, 7)
setCloseBtn.Activated:Connect(function()
	settingsModal.Visible = false
end)

local settingsScroll = Instance.new("ScrollingFrame")
settingsScroll.Name = "SettingsScroll"
settingsScroll.Position = UDim2.fromOffset(10, 42)
settingsScroll.Size = UDim2.new(1, -20, 1, -50)
settingsScroll.CanvasSize = UDim2.fromOffset(0, 238)
settingsScroll.ScrollBarThickness = 4
settingsScroll.BackgroundTransparency = 1
settingsScroll.BorderSizePixel = 0
settingsScroll.ZIndex = 23
settingsScroll.Parent = settingsModal

local function makeSettingsRow(rowIdx: number): Frame
	local f = Instance.new("Frame")
	f.Position = UDim2.fromOffset(2, (rowIdx - 1) * 48)
	f.Size = UDim2.new(1, -6, 0, 42)
	f.BackgroundColor3 = Color3.fromRGB(26, 34, 50)
	f.ZIndex = 23
	f.Parent = settingsScroll
	addCorner(f, 9)
	return f
end

local setBgmRow = makeSettingsRow(1)
local setBgmLbl = Instance.new("TextLabel")
setBgmLbl.Position = UDim2.fromOffset(12, 0)
setBgmLbl.Size = UDim2.new(0.46, 0, 1, 0)
setBgmLbl.BackgroundTransparency = 1
setBgmLbl.Font = Enum.Font.GothamBold
setBgmLbl.TextSize = 12
setBgmLbl.TextXAlignment = Enum.TextXAlignment.Left
setBgmLbl.TextColor3 = Color3.fromRGB(230, 240, 255)
setBgmLbl.Text = tr("Nhạc Nền (BGM)", "Music (BGM)")
setBgmLbl.ZIndex = 24
setBgmLbl.Parent = setBgmRow

local btnBgmDown = Instance.new("TextButton")
btnBgmDown.Position = UDim2.new(0.48, 0, 0.5, -16)
btnBgmDown.Size = UDim2.fromOffset(48, 32)
btnBgmDown.BackgroundColor3 = Color3.fromRGB(58, 72, 102)
btnBgmDown.Font = Enum.Font.GothamBlack
btnBgmDown.TextSize = 12
btnBgmDown.TextColor3 = Color3.fromRGB(255, 255, 255)
btnBgmDown.Text = "-25%"
btnBgmDown.ZIndex = 24
btnBgmDown.Parent = setBgmRow
addCorner(btnBgmDown, 7)

local setBgmVal = Instance.new("TextLabel")
setBgmVal.Position = UDim2.new(0.48, 52, 0, 0)
setBgmVal.Size = UDim2.new(0.52, -108, 1, 0)
setBgmVal.BackgroundTransparency = 1
setBgmVal.Font = Enum.Font.GothamBlack
setBgmVal.TextSize = 13
setBgmVal.TextColor3 = Color3.fromRGB(125, 235, 255)
setBgmVal.Text = "100%"
setBgmVal.ZIndex = 24
setBgmVal.Parent = setBgmRow

local btnBgmUp = Instance.new("TextButton")
btnBgmUp.AnchorPoint = Vector2.new(1, 0.5)
btnBgmUp.Position = UDim2.new(1, -8, 0.5, 0)
btnBgmUp.Size = UDim2.fromOffset(48, 32)
btnBgmUp.BackgroundColor3 = Color3.fromRGB(48, 118, 152)
btnBgmUp.Font = Enum.Font.GothamBlack
btnBgmUp.TextSize = 12
btnBgmUp.TextColor3 = Color3.fromRGB(255, 255, 255)
btnBgmUp.Text = "+25%"
btnBgmUp.ZIndex = 24
btnBgmUp.Parent = setBgmRow
addCorner(btnBgmUp, 7)

local setSfxRow = makeSettingsRow(2)
local setSfxLbl = Instance.new("TextLabel")
setSfxLbl.Position = UDim2.fromOffset(12, 0)
setSfxLbl.Size = UDim2.new(0.46, 0, 1, 0)
setSfxLbl.BackgroundTransparency = 1
setSfxLbl.Font = Enum.Font.GothamBold
setSfxLbl.TextSize = 12
setSfxLbl.TextXAlignment = Enum.TextXAlignment.Left
setSfxLbl.TextColor3 = Color3.fromRGB(230, 240, 255)
setSfxLbl.Text = tr("Hiệu Ứng (SFX)", "Effects (SFX)")
setSfxLbl.ZIndex = 24
setSfxLbl.Parent = setSfxRow

local btnSfxDown = Instance.new("TextButton")
btnSfxDown.Position = UDim2.new(0.48, 0, 0.5, -16)
btnSfxDown.Size = UDim2.fromOffset(48, 32)
btnSfxDown.BackgroundColor3 = Color3.fromRGB(58, 72, 102)
btnSfxDown.Font = Enum.Font.GothamBlack
btnSfxDown.TextSize = 12
btnSfxDown.TextColor3 = Color3.fromRGB(255, 255, 255)
btnSfxDown.Text = "-25%"
btnSfxDown.ZIndex = 24
btnSfxDown.Parent = setSfxRow
addCorner(btnSfxDown, 7)

local setSfxVal = Instance.new("TextLabel")
setSfxVal.Position = UDim2.new(0.48, 52, 0, 0)
setSfxVal.Size = UDim2.new(0.52, -108, 1, 0)
setSfxVal.BackgroundTransparency = 1
setSfxVal.Font = Enum.Font.GothamBlack
setSfxVal.TextSize = 13
setSfxVal.TextColor3 = Color3.fromRGB(125, 235, 255)
setSfxVal.Text = "100%"
setSfxVal.ZIndex = 24
setSfxVal.Parent = setSfxRow

local btnSfxUp = Instance.new("TextButton")
btnSfxUp.AnchorPoint = Vector2.new(1, 0.5)
btnSfxUp.Position = UDim2.new(1, -8, 0.5, 0)
btnSfxUp.Size = UDim2.fromOffset(48, 32)
btnSfxUp.BackgroundColor3 = Color3.fromRGB(48, 118, 152)
btnSfxUp.Font = Enum.Font.GothamBlack
btnSfxUp.TextSize = 12
btnSfxUp.TextColor3 = Color3.fromRGB(255, 255, 255)
btnSfxUp.Text = "+25%"
btnSfxUp.ZIndex = 24
btnSfxUp.Parent = setSfxRow
addCorner(btnSfxUp, 7)

local setGfxRow = makeSettingsRow(3)
local setGfxLbl = Instance.new("TextLabel")
setGfxLbl.Position = UDim2.fromOffset(12, 0)
setGfxLbl.Size = UDim2.new(0.32, -8, 1, 0)
setGfxLbl.BackgroundTransparency = 1
setGfxLbl.Font = Enum.Font.GothamBold
setGfxLbl.TextScaled = true
setGfxLbl.TextXAlignment = Enum.TextXAlignment.Left
setGfxLbl.TextColor3 = Color3.fromRGB(230, 240, 255)
setGfxLbl.Text = Localization.GetGraphicsRowLabel(currentLang)
setGfxLbl.ZIndex = 24
setGfxLbl.Parent = setGfxRow
local setGfxLblCap = Instance.new("UITextSizeConstraint")
setGfxLblCap.MinTextSize = 9
setGfxLblCap.MaxTextSize = 12
setGfxLblCap.Parent = setGfxLbl

local gfxBtnHolder = Instance.new("Frame")
gfxBtnHolder.Name = "GraphicsQualityButtons"
gfxBtnHolder.Position = UDim2.new(0.34, 0, 0.5, -15)
gfxBtnHolder.Size = UDim2.new(0.66, -8, 0, 30)
gfxBtnHolder.BackgroundTransparency = 1
gfxBtnHolder.ZIndex = 24
gfxBtnHolder.Parent = setGfxRow

local gfxQualityBtns: { TextButton } = {}
for qLevel = 1, 3 do
	local qBtn = Instance.new("TextButton")
	qBtn.Name = "GraphicsQualityBtn_" .. tostring(qLevel)
	qBtn.Position = UDim2.new((qLevel - 1) / 3, if qLevel == 1 then 0 elseif qLevel == 2 then 2 else 4, 0, 0)
	qBtn.Size = UDim2.new(1 / 3, -4, 1, 0)
	qBtn.BackgroundColor3 = Color3.fromRGB(54, 66, 92)
	qBtn.Font = Enum.Font.GothamBlack
	qBtn.TextScaled = true
	qBtn.TextColor3 = Color3.fromRGB(240, 248, 255)
	qBtn.Text = Localization.GetGraphicsQualityLabel(qLevel, currentLang)
	qBtn.ZIndex = 25
	qBtn.Parent = gfxBtnHolder
	addCorner(qBtn, 7)
	local qCap = Instance.new("UITextSizeConstraint")
	qCap.MinTextSize = 9
	qCap.MaxTextSize = 12
	qCap.Parent = qBtn
	gfxQualityBtns[qLevel] = qBtn
end

local setMotionRow = makeSettingsRow(4)
local setMotionLbl = Instance.new("TextLabel")
setMotionLbl.Position = UDim2.fromOffset(12, 0)
setMotionLbl.Size = UDim2.new(0.62, 0, 1, 0)
setMotionLbl.BackgroundTransparency = 1
setMotionLbl.Font = Enum.Font.GothamBold
setMotionLbl.TextSize = 12
setMotionLbl.TextXAlignment = Enum.TextXAlignment.Left
setMotionLbl.TextColor3 = Color3.fromRGB(230, 240, 255)
setMotionLbl.Text = tr("Giảm Chuyển Động (Rung/Xoay)", "Reduce Motion (Shake/Spin)")
setMotionLbl.ZIndex = 24
setMotionLbl.Parent = setMotionRow

local btnReduceMotion = Instance.new("TextButton")
btnReduceMotion.AnchorPoint = Vector2.new(1, 0.5)
btnReduceMotion.Position = UDim2.new(1, -8, 0.5, 0)
btnReduceMotion.Size = UDim2.fromOffset(92, 30)
btnReduceMotion.BackgroundColor3 = Color3.fromRGB(64, 76, 98)
btnReduceMotion.Font = Enum.Font.GothamBlack
btnReduceMotion.TextSize = 12
btnReduceMotion.TextColor3 = Color3.fromRGB(240, 248, 255)
btnReduceMotion.Text = tr("TẮT", "OFF")
btnReduceMotion.ZIndex = 24
btnReduceMotion.Parent = setMotionRow
addCorner(btnReduceMotion, 7)

local setQuickRow = makeSettingsRow(5)
local btnSetGhost = Instance.new("TextButton")
btnSetGhost.Position = UDim2.fromOffset(8, 5)
btnSetGhost.Size = UDim2.new(0.5, -12, 0, 32)
btnSetGhost.BackgroundColor3 = Color3.fromRGB(48, 128, 148)
btnSetGhost.Font = Enum.Font.GothamBlack
btnSetGhost.TextSize = 11
btnSetGhost.TextColor3 = Color3.fromRGB(240, 248, 255)
btnSetGhost.Text = ""
btnSetGhost.ZIndex = 24
btnSetGhost.Parent = setQuickRow
addCorner(btnSetGhost, 7)

local btnSetLang = Instance.new("TextButton")
btnSetLang.Position = UDim2.new(0.5, 4, 0, 5)
btnSetLang.Size = UDim2.new(0.5, -12, 0, 32)
btnSetLang.BackgroundColor3 = Color3.fromRGB(52, 88, 132)
btnSetLang.Font = Enum.Font.GothamBlack
btnSetLang.TextSize = 11
btnSetLang.TextColor3 = Color3.fromRGB(240, 248, 255)
btnSetLang.Text = ""
btnSetLang.ZIndex = 24
btnSetLang.Parent = setQuickRow
addCorner(btnSetLang, 7)

local function syncSettingsModalUi()
	setTitle.Text = tr("CÀI ĐẶT & TRỢ NĂNG", "SETTINGS & ACCESSIBILITY")
	setBgmLbl.Text = tr("Nhạc Nền (BGM)", "Music (BGM)")
	setSfxLbl.Text = tr("Hiệu Ứng (SFX)", "Effects (SFX)")
	setGfxLbl.Text = Localization.GetGraphicsRowLabel(currentLang)
	for qLevel = 1, 3 do
		local qBtn = gfxQualityBtns[qLevel]
		if qBtn then
			local isActive = (graphicsQuality == qLevel)
			qBtn.Text = Localization.GetGraphicsQualityLabel(qLevel, currentLang)
			qBtn.BackgroundColor3 = if isActive then Color3.fromRGB(42, 158, 96) else Color3.fromRGB(54, 66, 92)
			qBtn.TextColor3 = if isActive then Color3.fromRGB(255, 255, 255) else Color3.fromRGB(208, 222, 242)
		end
	end
	setMotionLbl.Text = tr("Giảm Chuyển Động (Rung/Xoay)", "Reduce Motion (Shake/Spin)")
	setBgmVal.Text = string.format("%d%%", math.floor(bgmVolumeScale * 100 + 0.5))
	setSfxVal.Text = string.format("%d%%", math.floor(sfxVolumeScale * 100 + 0.5))
	btnReduceMotion.Text = if reduceMotion then tr("BẬT", "ON") else tr("TẮT", "OFF")
	btnReduceMotion.BackgroundColor3 = if reduceMotion then Color3.fromRGB(42, 158, 96) else Color3.fromRGB(64, 76, 98)
	btnSetGhost.Text = if ghostHidden then tr("BÓNG MA: TẮT", "PB GHOST: OFF") else tr("BÓNG MA: BẬT", "PB GHOST: ON")
	btnSetGhost.BackgroundColor3 = if ghostHidden then Color3.fromRGB(78, 72, 88) else Color3.fromRGB(48, 128, 148)
	btnSetLang.Text = tr("NGÔN NGỮ: ", "LANG: ") .. (if currentLang == "vi" then "TIẾNG VIỆT" else "ENGLISH")
end

local function applyGraphicsQualityChoice(nextQuality: number)
	local clamped = math.clamp(math.floor(nextQuality), 1, 3)
	graphicsQuality = clamped
	lastLocalGraphicsChangeClock = os.clock()
	localPlayer:SetAttribute("GraphicsQuality", clamped)
	ctrlRemote:FireServer("SetGraphicsQuality", clamped)
	syncSettingsModalUi()
	playUiSfx("Click", 2.08)
end

for qLevel = 1, 3 do
	local qBtn = gfxQualityBtns[qLevel]
	if qBtn then
		qBtn.Activated:Connect(function()
			applyGraphicsQualityChoice(qLevel)
		end)
	end
end

local function applyBgmScale(nextScale: number)
	bgmVolumeScale = math.clamp(math.floor(nextScale * 100 + 0.5) / 100, 0, 1)
	localPlayer:SetAttribute("BgmVolumeScale", bgmVolumeScale)
	musicMuted = (bgmVolumeScale <= 0)
	localPlayer:SetAttribute("MusicMuted", musicMuted)
	toggleMusicBtn.BackgroundColor3 = if musicMuted then Color3.fromRGB(84, 62, 68) else Color3.fromRGB(58, 92, 142)
	toggleMusicBtn.TextTransparency = if musicMuted then 0.45 else 0
	syncSettingsModalUi()
end

local function applySfxScale(nextScale: number)
	sfxVolumeScale = math.clamp(math.floor(nextScale * 100 + 0.5) / 100, 0, 1)
	localPlayer:SetAttribute("SfxVolumeScale", sfxVolumeScale)
	uiSfxMuted = (sfxVolumeScale <= 0)
	localPlayer:SetAttribute("AudioMuted", uiSfxMuted)
	muteSfxBtn.Text = if uiSfxMuted then "🔇" else "🔊"
	muteSfxBtn.BackgroundColor3 = if uiSfxMuted then Color3.fromRGB(95, 55, 58) else Color3.fromRGB(45, 72, 108)
	syncSettingsModalUi()
	if sfxVolumeScale > 0 then
		playUiSfx("Click", 2.15)
	end
end

btnBgmDown.Activated:Connect(function()
	applyBgmScale(bgmVolumeScale - 0.25)
end)
btnBgmUp.Activated:Connect(function()
	applyBgmScale(bgmVolumeScale + 0.25)
end)
btnSfxDown.Activated:Connect(function()
	applySfxScale(sfxVolumeScale - 0.25)
end)
btnSfxUp.Activated:Connect(function()
	applySfxScale(sfxVolumeScale + 0.25)
end)
btnReduceMotion.Activated:Connect(function()
	reduceMotion = not reduceMotion
	localPlayer:SetAttribute("ReduceMotion", reduceMotion)
	syncSettingsModalUi()
	playUiSfx("Click", 2.05)
end)
btnSetGhost.Activated:Connect(function()
	ghostHidden = not ghostHidden
	localPlayer:SetAttribute("HidePersonalGhost", ghostHidden)
	toggleGhostBtn.BackgroundColor3 = if ghostHidden then Color3.fromRGB(78, 72, 88) else Color3.fromRGB(48, 128, 148)
	toggleGhostBtn.TextTransparency = if ghostHidden then 0.45 else 0
	syncSettingsModalUi()
	playUiSfx("Click", if ghostHidden then 1.85 else 2.25)
end)

settingsBtn.Activated:Connect(function()
	playUiSfx("Click", 2.1)
	local nextVisible = not settingsModal.Visible
	settingsModal.Visible = nextVisible
	if nextVisible then
		shareCodeInput:ReleaseFocus()
		giftcodeInput:ReleaseFocus()
		shopModal.Visible = false
		guideModal.Visible = false
		syncSettingsModalUi()
	end
end)

local titleReady = false
local titleOverlay = Instance.new("Frame")
titleOverlay.Name = "TitleOverlay"
titleOverlay.Size = UDim2.fromScale(1, 1)
titleOverlay.BackgroundColor3 = Color3.fromRGB(10, 14, 22)
titleOverlay.BackgroundTransparency = 0.12
titleOverlay.Active = true
titleOverlay.ZIndex = 40
titleOverlay.Parent = gui

local titleCard = Instance.new("Frame")
titleCard.Name = "TitleCard"
titleCard.AnchorPoint = Vector2.new(0.5, 0.5)
titleCard.Position = UDim2.fromScale(0.5, 0.5)
titleCard.Size = UDim2.fromOffset(430, 276)
titleCard.BackgroundColor3 = Color3.fromRGB(18, 24, 36)
titleCard.ZIndex = 41
titleCard.Parent = titleOverlay
titleCardRef = titleCard
addCorner(titleCard, 16)

local titleCardStroke = Instance.new("UIStroke")
titleCardStroke.Color = Color3.fromRGB(85, 195, 255)
titleCardStroke.Thickness = 2.4
titleCardStroke.Parent = titleCard

local titleLangBtn = Instance.new("TextButton")
titleLangBtn.Name = "TitleLangToggleBtn"
titleLangBtn.AnchorPoint = Vector2.new(1, 0)
titleLangBtn.Position = UDim2.new(1, -12, 0, 10)
titleLangBtn.Size = UDim2.fromOffset(64, 44)
titleLangBtn.BackgroundColor3 = Color3.fromRGB(52, 88, 132)
titleLangBtn.Font = Enum.Font.GothamBlack
titleLangBtn.TextSize = 11
titleLangBtn.TextColor3 = Color3.fromRGB(240, 248, 255)
titleLangBtn.Text = string.upper(currentLang)
titleLangBtn.ZIndex = 42
titleLangBtn.Parent = titleCard
addCorner(titleLangBtn, 7)

local titleHeading = Instance.new("TextLabel")
titleHeading.Position = UDim2.fromOffset(18, 56)
titleHeading.Size = UDim2.new(1, -36, 0, 44)
titleHeading.BackgroundTransparency = 1
titleHeading.Font = Enum.Font.GothamBlack
titleHeading.TextScaled = true
titleHeading.TextColor3 = Color3.fromRGB(255, 222, 88)
titleHeading.Text = "DRAW & WELD CART SURVIVAL"
titleHeading.ZIndex = 42
titleHeading.Parent = titleCard

local titleSub = Instance.new("TextLabel")
titleSub.Position = UDim2.fromOffset(22, 104)
titleSub.Size = UDim2.new(1, -44, 0, 46)
titleSub.BackgroundTransparency = 1
titleSub.Font = Enum.Font.GothamMedium
titleSub.TextScaled = true
titleSub.TextWrapped = true
titleSub.TextColor3 = Color3.fromRGB(210, 232, 252)
titleSub.Text = tr("Tự vẽ xe 2D -> 3D, vượt 5 quần xã & cán đích 1,000M!", "Draw your 2D -> 3D cart, survive 5 biomes & conquer 1,000M!")
titleSub.ZIndex = 42
titleSub.Parent = titleCard
local titleSubCap = Instance.new("UITextSizeConstraint")
titleSubCap.MinTextSize = 10
titleSubCap.MaxTextSize = 14
titleSubCap.Parent = titleSub

local titleStatus = Instance.new("TextLabel")
titleStatus.Position = UDim2.fromOffset(22, 156)
titleStatus.Size = UDim2.new(1, -44, 0, 24)
titleStatus.BackgroundTransparency = 1
titleStatus.Font = Enum.Font.GothamBold
titleStatus.TextScaled = true
titleStatus.TextColor3 = Color3.fromRGB(125, 232, 255)
titleStatus.Text = tr("Đang đồng bộ xưởng xe...", "Syncing workshop...")
titleStatus.ZIndex = 42
titleStatus.Parent = titleCard

local titlePlayBtn = Instance.new("TextButton")
titlePlayBtn.Name = "TitlePlayBtn"
titlePlayBtn.AnchorPoint = Vector2.new(0.5, 1)
titlePlayBtn.Position = UDim2.new(0.5, 0, 1, -22)
titlePlayBtn.Size = UDim2.new(1, -56, 0, 48)
titlePlayBtn.BackgroundColor3 = Color3.fromRGB(66, 80, 104)
titlePlayBtn.Font = Enum.Font.GothamBlack
titlePlayBtn.TextScaled = true
titlePlayBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
titlePlayBtn.Text = tr("ĐANG TẢI...", "LOADING...")
titlePlayBtn.ZIndex = 42
titlePlayBtn.Parent = titleCard
addCorner(titlePlayBtn, 12)
local titlePlayCap = Instance.new("UITextSizeConstraint")
titlePlayCap.MinTextSize = 13
titlePlayCap.MaxTextSize = 18
titlePlayCap.Parent = titlePlayBtn

local function syncTitleUi()
	titleLangBtn.Text = string.upper(currentLang)
	titleSub.Text = tr("Tự vẽ xe 2D -> 3D, vượt 5 quần xã & cán đích 1,000M!", "Draw your 2D -> 3D cart, survive 5 biomes & conquer 1,000M!")
	if titleReady then
		titleStatus.Text = tr("Sẵn sàng chế tạo!", "Ready to build!")
		titleStatus.TextColor3 = Color3.fromRGB(115, 250, 155)
		titlePlayBtn.Text = tr("CHƠI NGAY", "PLAY NOW")
		titlePlayBtn.BackgroundColor3 = Color3.fromRGB(40, 180, 102)
	else
		titleStatus.Text = tr("Đang đồng bộ xưởng xe...", "Syncing workshop...")
		titleStatus.TextColor3 = Color3.fromRGB(125, 232, 255)
		titlePlayBtn.Text = tr("ĐANG TẢI...", "LOADING...")
		titlePlayBtn.BackgroundColor3 = Color3.fromRGB(66, 80, 104)
	end
end

local function unlockTitleOverlay()
	if not titleReady then
		titleReady = true
		syncTitleUi()
	end
end

task.delay(5, unlockTitleOverlay)

titlePlayBtn.Activated:Connect(function()
	if not titleReady then
		return
	end
	titleOverlay.Visible = false
	playUiSfx("Click", 2.2)
	WaypointController.update(currentLang, hasActiveCart, false, reduceMotion)
end)

refreshResponsiveScale()
syncSettingsModalUi()
syncTitleUi()

local function refreshLanguageUI()
	langToggleBtn.Text = string.upper(currentLang)
	syncSettingsModalUi()
	syncTitleUi()
	guideTitle.Text = tr("MẸO CHẾ TẠO XE & BÍ KÍP 1,000M", "CART BUILDING & 1,000M TIPS")
	for idx, pair in ipairs(guideLinePairs) do
		local tl = guideLabelRefs[idx]
		if tl then
			tl.Text = " " .. tr(pair.vi, pair.en)
		end
	end
	inviteSummaryBtn.Text = tr("👥 MỜI BẠN CÙNG ĐUA HÚT GIÓ", "👥 INVITE FRIENDS TO RACE")
	if summaryCard.Visible and lastSummaryData then
		showRunSummary(lastSummaryData, true)
	else
		summaryHeader.Text = tr("TỔNG KẾT CHUYẾN ĐI", "RUN SUMMARY")
	end
	if personalBestLabel and personalBestLabel.Parent then
		personalBestLabel.Text = if pbBeatVisualActive
			then tr(string.format("ĐÃ PHÁ KỶ LỤC CÁ NHÂN (%dM)!", personalBestMeters), string.format("NEW PERSONAL BEST (%dM)!", personalBestMeters))
			else tr(string.format("CỜ KỶ LỤC CỦA BẠN: %dM", personalBestMeters), string.format("YOUR RECORD FLAG: %dM", personalBestMeters))
	end
	for idx, sp in ipairs(brushSpecs) do
		local btn = brushBtns[idx]
		if btn then
			btn.Text = tr(sp.LabelVi, sp.LabelEn)
		end
	end
	for _, ref in ipairs(presetBtnRefs) do
		ref.Btn.Text = tr(ref.Vi, ref.En)
	end
	clearBtn.Text = tr("Xóa", "Clear")
	refreshOverdriveVisuals()
	copyTopBtn.Text = tr("Top Xe", "Copy Top")
	voteTopBtn.Text = tr("👍Top", "👍Like")
	refreshGarageSlotButtons()
	shareCodeInput.PlaceholderText = tr("Mã DW1:...", "Code DW1:...")
	exportCodeBtn.Text = tr("Xuất", "Code")
	importCodeBtn.Text = tr("Nhập", "Load")
	updateUndoButtonLabel()
	refreshGridVisuals()

	btnOpenDraw.Text = tr("BẢNG VẼ [B]", "DRAW [B]")
	btnNitro.Text = tr("GIỮ NITRO [F]", "HOLD NITRO [F]")
	btnRecall.Text = tr("VỀ XƯỞNG [R]", "WORKSHOP [R]")
	btnFlipCart.Text = tr("↻ LẬT XE [G]", "↻ FLIP [G]")
	btnSpringJump.Text = tr("⬆ LÒ XO [E]", "⬆ SPRING [E]")

	giftcodeInput.PlaceholderText = tr("Nhập Giftcode (VD: GLOBAL31, FRONT30, DRAW1000)...", "Enter Code (e.g. GLOBAL31, FRONT30, DRAW1000)...")
	redeemCodeBtn.Text = tr("NHẬN MÃ", "REDEEM")
	syncBoltsLabel(lastKnownBolts or GameConfig.STARTING_BOLTS, true)
	applyShopLanguageAndPerks(lastPerksCache)
	if not hasActiveCart then
		distHeader.Text = tr("QUÃNG ĐƯỜNG: 0 / 1000M  |  Xưởng Đóng Xe", "DISTANCE: 0 / 1000M  |  Workshop")
		speedAndBlocksLbl.Text = tr("TỐC ĐỘ: 0  |  KHỐI: 0", "SPEED: 0  |  BLK: 0")
	end
	if alertSeq == 0 and bannerLbl.Visible then
		bannerLbl.Text = tr(
			string.format("[%s] Nhập mã GLOBAL31 (+120 Vít) & FRONT30 (+150 Vít), bật OVERDRIVE x1.6!", Localization.GetUpdateTitle("vi")),
			string.format("[%s] Redeem GLOBAL31 (+120 Bolts) & FRONT30 (+150 Bolts), try OVERDRIVE x1.6!", Localization.GetUpdateTitle("en"))
		)
	end
end

local function switchLanguage()
	currentLang = if currentLang == "vi" then "en" else "vi"
	localPlayer:SetAttribute("PreferredLang", currentLang)
	ctrlRemote:FireServer("SetLanguage", currentLang)
	playUiSfx("Click", 2.25)
	refreshLanguageUI()
	WaypointController.update(currentLang, hasActiveCart, titleOverlay.Visible, reduceMotion)
	showBanner(
		tr("Đã chuyển ngôn ngữ sang TIẾNG VIỆT (VI)!", "Language switched to ENGLISH (EN)!"),
		Color3.fromRGB(130, 235, 255)
	)
end

langToggleBtn.Activated:Connect(switchLanguage)
btnSetLang.Activated:Connect(switchLanguage)
titleLangBtn.Activated:Connect(switchLanguage)

applyShopLanguageAndPerks(nil)
task.defer(function()
	ctrlRemote:FireServer("SetLanguage", currentLang)
end)

RemotesInit.GetEvent("PlayerPerksSync").OnClientEvent:Connect(function(perks: { [string]: unknown })
	unlockTitleOverlay()
	lastPerksCache = perks
	maxBlockQuota = tonumber(perks.MaxBlocks) or GameConfig.BASE_MAX_BLOCKS
	if typeof(perks.MaterialColor) == "Color3" then
		framePreviewColor = perks.MaterialColor
	end
	if typeof(perks.GoldBolts) == "number" then
		syncBoltsLabel(math.floor(perks.GoldBolts))
	end
	if typeof(perks.BestMeters) == "number" then
		refreshPersonalBestMarker(math.floor(perks.BestMeters))
	end
	if typeof(perks.BestFinishTimeSec) == "number" then
		bestFinishTimeSec = math.max(0, perks.BestFinishTimeSec)
	end
	if typeof(perks.UnlockedSlots) == "number" then
		unlockedSlotCount = math.clamp(math.floor(perks.UnlockedSlots), GameConfig.BASE_BLUEPRINT_SLOT_COUNT, GameConfig.BLUEPRINT_SLOT_COUNT)
	end
	if perks.HasMonsterWheels == true then
		hasMonsterWheels = true
	end
	if typeof(perks.AssignedBayOrigin) == "Vector3" then
		assignedBayOrigin = perks.AssignedBayOrigin
	end
	if typeof(perks.GraphicsQuality) == "number" and (os.clock() - lastLocalGraphicsChangeClock) >= 1.0 then
		local syncedQ = math.clamp(math.floor(perks.GraphicsQuality), 1, 3)
		if syncedQ ~= graphicsQuality then
			graphicsQuality = syncedQ
			localPlayer:SetAttribute("GraphicsQuality", syncedQ)
			syncSettingsModalUi()
		end
	end

	applyShopLanguageAndPerks(perks)

	-- Đồng bộ Gara 4 Khe Bản Vẽ Cá Nhân từ Server
	if type(perks.BlueprintSlots) == "table" then
		local rawSlots = perks.BlueprintSlots :: { [unknown]: unknown }
		for slotIdx = 1, GameConfig.BLUEPRINT_SLOT_COUNT do
			local slotData = rawSlots[slotIdx]
			if slotData == nil then
				slotData = rawSlots[tostring(slotIdx)]
			end
			if type(slotData) == "table" then
				savedSlots[slotIdx] = (slotData :: unknown) :: { { number } }
			else
				savedSlots[slotIdx] = {}
			end
		end
	end
	if #savedSlots[1] < 3 and type(perks.SavedBlueprint) == "table" then
		local savedBp = (perks.SavedBlueprint :: unknown) :: { { number } }
		if #savedBp >= 3 then
			savedSlots[1] = savedBp
		end
	end
	refreshGarageSlotButtons()

	-- Tự khôi phục Bản vẽ ở Khe 1 (hoặc SavedBlueprint cũ) đúng 1 lần khi vào game nếu người chơi chưa vẽ đè lên bảng!
	if not initialBlueprintSynced then
		initialBlueprintSynced = true
		if not userEditedCanvasBeforeSync then
			if #savedSlots[1] >= 3 then
				loadPresetIntoGrid(savedSlots[1], false)
			elseif type(perks.SavedBlueprint) == "table" then
				local savedBp = (perks.SavedBlueprint :: unknown) :: { { number } }
				if #savedBp >= 3 then
					loadPresetIntoGrid(savedBp, false)
				else
					refreshGridVisuals()
				end
			else
				refreshGridVisuals()
			end
		else
			refreshGridVisuals()
		end
	else
		refreshGridVisuals()
	end
end)

RemotesInit.GetEvent("CartTelemetryUpdate").OnClientEvent:Connect(function(snap: { [string]: unknown })
	unlockTitleOverlay()
	local activeNow = (snap.HasActiveCart == true)
	local meters = tonumber(snap.Meters) or 0
	local elapsedNow = tonumber(snap.ElapsedSec) or 0
	if activeNow ~= hasActiveCart then
		hasActiveCart = activeNow
		driveSkillRow.Visible = activeNow
		table.clear(shownRunHints)
		if not activeNow and resetLocalNitroState then
			resetLocalNitroState(false)
		end
		if not activeNow then
			setPersonalBestMarkerBeaten(false)
		end
		refreshBlueprintHologram()
	elseif activeNow and ((meters < 15 and lastTelemetryMeters > 30) or (lastTelemetryElapsed > 0.5 and (elapsedNow + 0.35) < lastTelemetryElapsed)) then
		table.clear(shownRunHints)
		setPersonalBestMarkerBeaten(false)
	end
	lastTelemetryMeters = if activeNow then meters else 0
	lastTelemetryElapsed = if activeNow then elapsedNow else 0
	if activeNow then
		if personalBestMeters >= 15 and meters > personalBestMeters then
			setPersonalBestMarkerBeaten(true)
		end
		if meters >= 175 and meters < 196 and not shownRunHints.Zone2 then
			shownRunHints.Zone2 = true
			showBanner(
				tr(
					"SẮP VÀO CẦU GÃY 200M! Đạp qua Đệm Xanh & giữ [F] Nitro để bay ăn Vòng Vàng!",
					"200M BROKEN BRIDGES AHEAD! Hit Boost Pads & hold [F] Nitro for Sky Rings!"
				),
				Color3.fromRGB(255, 200, 95)
			)
		elseif meters >= 370 and meters < 392 and not shownRunHints.Zone3 then
			shownRunHints.Zone3 = true
			showBanner(
				tr(
					"SẮP TỚI 400M! Rẽ sát LỀ PHẢI leo Đường Tắt Băng Giá (+80 Vít) tránh Trục Nghiền!",
					"400M AHEAD! Hug the RIGHT lane for the Ice Shortcut (+80 Bolts) & skip Crushers!"
				),
				Color3.fromRGB(120, 240, 255)
			)
		elseif meters >= 575 and meters < 596 and not shownRunHints.Zone4 then
			shownRunHints.Zone4 = true
			showBanner(
				tr(
					"SẮP VÀO KHE DUNG NHAM 600M! Phi Dốc Giữa xuyên 2 Cổng Bay (+35% Nitro & +40 Vít) hoặc lách 2 bên!",
					"600M LAVA CANYON AHEAD! Hit center ramp for 2 Air Boost Gates (+35% Nitro & +40 Bolts)!"
				),
				Color3.fromRGB(255, 130, 90)
			)
		elseif meters >= 775 and meters < 796 and not shownRunHints.Zone5 then
			shownRunHints.Zone5 = true
			showBanner(
				tr(
					"CHẶNG CUỐI 800M -> 1,000M! Đốt hết Nitro nước rút về Đài Vinh Quang!",
					"FINAL SPRINT 800M -> 1,000M! Burn all Nitro to the Victory Podium!"
				),
				Color3.fromRGB(115, 250, 165)
			)
		end
	end
	local springsIntact = math.floor(tonumber(snap.SpringsIntact) or 0)
	local springReady = (snap.SpringReady == true)
	hasSpringBlocksActive = activeNow and (springsIntact > 0)
	if activeNow then
		if springsIntact > 0 then
			btnFlipCart.AnchorPoint = Vector2.new(0, 0)
			btnFlipCart.Position = UDim2.new(0, 0, 0, 0)
			btnSpringJump.Visible = true
			btnSpringJump.BackgroundColor3 = if springReady then Color3.fromRGB(95, 185, 42) else Color3.fromRGB(72, 92, 66)
			btnSpringJump.Text = if springReady then tr("⬆ LÒ XO [E]", "⬆ SPRING [E]") else tr("⬆ ĐANG NẠP...", "⬆ CHARGING...")
		else
			btnFlipCart.AnchorPoint = Vector2.new(0.5, 0)
			btnFlipCart.Position = UDim2.new(0.5, 0, 0, 0)
			btnSpringJump.Visible = false
		end
	else
		btnSpringJump.Visible = false
	end

	local targetM = math.max(1, tonumber(snap.TargetMeters) or GameConfig.TARGET_DISTANCE_M)
	local ratio = math.clamp(meters / targetM, 0, 1)
	local evTitle = if type(snap.ActiveEventTitle) == "string" then snap.ActiveEventTitle else nil
	local evSec = math.floor(tonumber(snap.ActiveEventSec) or 0)
	local sprintPhase = if type(snap.SprintPhase) == "string" then snap.SprintPhase else "Idle"
	local sprintSec = math.floor(tonumber(snap.SprintSec) or 0)
	local sprintLeaderName = if type(snap.SprintLeaderName) == "string" then snap.SprintLeaderName else nil
	local sprintLeaderM = math.floor(tonumber(snap.SprintLeaderM) or 0)

	if sprintPhase == "Active" and sprintSec > 0 then
		if sprintLeaderName and sprintLeaderM > 0 then
			distHeader.Text = tr(
				string.format("%d/%dM | [ĐUA PHÒNG %ds] Dẫn: %s (%dM)", meters, targetM, sprintSec, sprintLeaderName, sprintLeaderM),
				string.format("%d/%dM | [SPRINT %ds] Lead: %s (%dM)", meters, targetM, sprintSec, sprintLeaderName, sprintLeaderM)
			)
		else
			distHeader.Text = tr(
				string.format("%d/%dM | [ĐUA PHÒNG %ds] Phóng ngay giật +50 Vít!", meters, targetM, sprintSec),
				string.format("%d/%dM | [SPRINT %ds] Launch now for +50 Bolts!", meters, targetM, sprintSec)
			)
		end
		distHeader.TextColor3 = Color3.fromRGB(115, 255, 185)
	elseif sprintPhase == "Countdown" and sprintSec > 0 then
		if activeNow then
			distHeader.Text = tr(
				string.format("%d/%dM | [ĐUA PHÒNG -%ds] Sắp xuất phát (+50 Vít)!", meters, targetM, sprintSec),
				string.format("%d/%dM | [SPRINT -%ds] Starting soon (+50 Bolts)!", meters, targetM, sprintSec)
			)
		else
			distHeader.Text = tr(
				string.format("[ĐUA NƯỚC RÚT SAU %ds] Chuẩn bị xe tại Xưởng (+50 Vít Top 1!)", sprintSec),
				string.format("[ROOM SPRINT IN %ds] Prep your cart (+50 Bolts for #1!)", sprintSec)
			)
		end
		distHeader.TextColor3 = Color3.fromRGB(190, 255, 100)
	elseif evTitle and evSec > 0 then
		distHeader.Text = tr(
			string.format("%d/%dM | [SỰ KIỆN %ds] %s", meters, targetM, evSec, evTitle),
			string.format("%d/%dM | [EVENT %ds] %s", meters, targetM, evSec, evTitle)
		)
		distHeader.TextColor3 = Color3.fromRGB(115, 245, 255)
	else
		distHeader.Text = tr(
			string.format("QUÃNG ĐƯỜNG: %d / %dM  |  %s", meters, targetM, tostring(snap.BiomeTitle or "")),
			string.format("DISTANCE: %d / %dM  |  %s", meters, targetM, tostring(snap.BiomeTitle or ""))
		)
		distHeader.TextColor3 = Color3.fromRGB(255, 225, 105)
	end
	local speedVal = tonumber(snap.Speed) or 0
	local isDrafting = activeNow and (snap.IsDrafting == true)
	local isOverdriveNow = activeNow and (snap.IsOverdrive == true)
	local airComboNow = if activeNow then math.floor(tonumber(snap.AirCombo) or 0) else 0
	local blocksIntact = tonumber(snap.BlocksIntact) or 0
	local comboBadge = if airComboNow >= 2 then string.format(" x%d", airComboNow) else ""
	local blkLabel = tr("KHỐI", "BLK")
	if isDrafting then
		speedAndBlocksLbl.Text = string.format("%s %d%s | %s: %d", tr("HÚT GIÓ!", "DRAFT!"), speedVal, comboBadge, blkLabel, blocksIntact)
		speedAndBlocksLbl.TextColor3 = Color3.fromRGB(105, 248, 255)
	elseif isOverdriveNow then
		speedAndBlocksLbl.Text = string.format("🔥OD %d%s | %s: %d", speedVal, comboBadge, blkLabel, blocksIntact)
		speedAndBlocksLbl.TextColor3 = Color3.fromRGB(255, 125, 78)
	else
		speedAndBlocksLbl.Text = string.format("%s: %d%s | %s: %d", tr("TỐC ĐỘ", "SPEED"), speedVal, comboBadge, blkLabel, blocksIntact)
		if speedVal >= 125 then
			speedAndBlocksLbl.TextColor3 = Color3.fromRGB(255, 115, 75)
		elseif speedVal >= 85 then
			speedAndBlocksLbl.TextColor3 = Color3.fromRGB(255, 215, 85)
		elseif speedVal >= 45 then
			speedAndBlocksLbl.TextColor3 = Color3.fromRGB(115, 245, 190)
		else
			speedAndBlocksLbl.TextColor3 = Color3.fromRGB(185, 230, 255)
		end
	end
	local nitroPct = tonumber(snap.NitroPct) or 0
	local elapsedSec = tonumber(snap.ElapsedSec) or 0
	if activeNow then
		nitroLbl.Text = string.format("NITRO: %d%% | %.1fs", nitroPct, elapsedSec)
		nitroLbl.TextColor3 = if nitroPct < 20 then Color3.fromRGB(255, 95, 80) else Color3.fromRGB(255, 165, 65)
	elseif bestFinishTimeSec > 0 then
		nitroLbl.Text = string.format("SPEEDRUN: %.2fs", bestFinishTimeSec)
		nitroLbl.TextColor3 = Color3.fromRGB(130, 245, 195)
	else
		nitroLbl.Text = string.format("NITRO: %d%%", nitroPct)
		nitroLbl.TextColor3 = Color3.fromRGB(255, 165, 65)
	end
	progressFill.Size = UDim2.fromScale(ratio, 1)
	cartDot.Position = UDim2.fromScale(ratio, 0.5)
end)

RemotesInit.GetEvent("RunSummaryEvent").OnClientEvent:Connect(function(summary: { [string]: unknown })
	if type(summary) == "table" then
		showRunSummary(summary)
	end
end)

RemotesInit.GetEvent("CopyRoomTopRequest").OnClientEvent:Connect(function(ownerName: unknown, bestM: unknown, shareCode: unknown)
	if typeof(shareCode) ~= "string" then
		return
	end
	local decoded = GameConfig.DecodeBlueprintCode(shareCode, maxBlockQuota)
	if not decoded then
		return
	end
	shareCodeInput.Text = shareCode
	loadPresetIntoGrid(decoded, true)
	playUiSfx("Reward", 1.55)
	showBanner(
		tr(
			string.format(
				"Đã sao chép xe Top phòng [%s] (%dM, %d khối)! Chỉnh sửa thêm rồi phóng ngay!",
				tostring(ownerName or "Kỹ Sư"),
				math.floor(tonumber(bestM) or 0),
				#decoded
			),
			string.format(
				"Copied Room Top Cart [%s] (%dM, %d blocks)! Customize or launch now!",
				tostring(ownerName or "Engineer"),
				math.floor(tonumber(bestM) or 0),
				#decoded
			)
		),
		Color3.fromRGB(115, 245, 175)
	)
end)

RemotesInit.GetEvent("GameBannerAlert").OnClientEvent:Connect(function(msg: string, col: Color3?)
	showBanner(msg, col)
end)

local shopPreviewAngle = 0
RunService.RenderStepped:Connect(function(dt: number)
	if shopModal.Visible and not reduceMotion then
		shopPreviewAngle += math.min(dt, 0.05) * 1.15
		for _, entry in ipairs(shopPreviewCams) do
			if entry.Cam.Parent then
				local a = shopPreviewAngle + entry.Phase
				entry.Cam.CFrame = CFrame.lookAt(
					Vector3.new(math.sin(a) * entry.Dist, entry.Height, math.cos(a) * entry.Dist),
					Vector3.zero
				)
			end
		end
	end
end)

task.spawn(function()
	while gui.Parent do
		WaypointController.update(currentLang, hasActiveCart, titleOverlay.Visible, reduceMotion)
		task.wait(0.25)
	end
end)
