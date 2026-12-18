--!strict
-- Quản lý khởi tạo và truy xuất RemoteEvent cho Draw & Weld Cart Survival (Tự Vẽ & Đóng Xe Vượt Địa Hình Tử Thần)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RemotesInit = {}

local REMOTE_NAMES = {
	"SpawnDrawnCartRequest", -- Client -> Server: Gửi bản vẽ 2D (danh sách ô [Col, Row, Type]) để dựng & hàn xe 3D
	"CartControlEvent", -- Client -> Server: Bật/nhả lửa Nitro [F] hoặc Thu hồi xe về Xưởng nhận thưởng [R]
	"CartTelemetryUpdate", -- Server -> Client: Đồng bộ Mét đi được, Nitro %, Số khối còn nguyên vẹn, Khu vực
	"BuyUpgradeRequest", -- Client -> Server: Dùng Ốc Vít Vàng mở khóa Khung Thép / Bình Mực / Turbo
	"ShopPurchaseRequest", -- Client -> Server: Mua Gamepass / Developer Product Robux
	"PlayerPerksSync", -- Server -> Client: Đồng bộ giới hạn Khối Vẽ (18/24/36), Vật liệu, Gara 3 Khe & Quyền lợi VIP
	"GameBannerAlert", -- Server -> Client: Thông báo kỷ lục mới, rơi khối xe, nhận Ốc Vít Vàng
	"BlueprintSlotRequest", -- Client -> Server: Lưu bản vẽ 2D vào Gara 3 Khe Bản Vẽ Cá Nhân (Khe 1..3, hồi chiêu 1.0s)
	"FlameSkinRequest", -- Client -> Server: Mở khóa bằng Ốc Vít Vàng hoặc trang bị màu lửa NitroFlame
	"RedeemGiftcodeRequest", -- Client -> Server: Nhập mã Giftcode nhận thưởng Ốc Vít Vàng (1 lần/tài khoản)
	"ClaimDailyQuestRequest", -- Client -> Server: Nhận thưởng Ốc Vít Vàng khi hoàn thành Nhiệm Vụ Ngày
	"ClaimLoginStreakRequest", -- Client -> Server: Nhận thưởng Chuỗi Điểm Danh 7 Ngày (1 lần/ngày UTC)
	"RunSummaryEvent", -- Server -> Client: Gửi thẻ tổng kết chuyến đi (Quãng đường, Vòng thưởng, Speedrun 1000M, Tổng Ốc Vít)
	"ClaimAchievementRequest", -- Client -> Server: Nhận thưởng Ốc Vít Vàng khi đạt mốc Thành Tựu Kỹ Sư trọn đời
	"CopyRoomTopRequest", -- Client <-> Server: Yêu cầu & nhận mã bản vẽ DW1 của Kỹ Sư Top 1 phòng hiện tại (kẹp theo hạn mức khối)
	"ClaimWeeklyChallengeRequest", -- Client -> Server: Nhận thưởng +200 Ốc Vít khi hoàn thành Thử Thách Tuần UTC
	"PaintThemeRequest", -- Client -> Server: Mở khóa bằng Ốc Vít Vàng hoặc trang bị Sơn Khung Xe (PAINT_THEMES)
	"VoteChampionCartRequest", -- Client -> Server: Bình chọn 👍 cho Xe Quán Quân Phòng hiện tại (+15 Vít chủ xe, +5 Vít người vote)
}

function RemotesInit.GetFolder(): Folder
	local folder = ReplicatedStorage:FindFirstChild("Remotes") :: Folder?
	if not folder then
		if RunService:IsServer() then
			local created = Instance.new("Folder")
			created.Name = "Remotes"
			created.Parent = ReplicatedStorage
			folder = created
		else
			folder = ReplicatedStorage:WaitForChild("Remotes") :: Folder
		end
	end

	if RunService:IsServer() and folder then
		for _, remoteName in ipairs(REMOTE_NAMES) do
			if not folder:FindFirstChild(remoteName) then
				local remote = Instance.new("RemoteEvent")
				remote.Name = remoteName
				remote.Parent = folder
			end
		end
	end

	return folder :: Folder
end

function RemotesInit.GetEvent(name: string): RemoteEvent
	local folder = RemotesInit.GetFolder()
	if RunService:IsServer() then
		local existing = folder:FindFirstChild(name) :: RemoteEvent?
		if existing then
			return existing
		end
		local created = Instance.new("RemoteEvent")
		created.Name = name
		created.Parent = folder
		return created
	else
		return folder:WaitForChild(name) :: RemoteEvent
	end
end

return RemotesInit
