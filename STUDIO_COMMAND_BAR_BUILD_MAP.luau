-- DÁN ĐOẠN LỆNH NÀY VÀO THANH "COMMAND BAR" TRONG ROBLOX STUDIO (CHẾ ĐỘ EDIT)
-- Mục đích: Bung toàn bộ 8 Xưởng Đóng Xe Đỉnh Đồi và Đường Đua Thung Lũng 1,000M (5 Khu Địa Hình)
-- ra cây Workspace để bạn chỉnh sửa thẩm mỹ 3D trước khi bấm Play!

local ServerScriptService = game:GetService("ServerScriptService")
local serverFolder = ServerScriptService:FindFirstChild("Server")
local builderModule = if serverFolder then serverFolder:FindFirstChild("CanyonTrackBuilder") else nil

if builderModule and builderModule:IsA("ModuleScript") then
	local freshClone = builderModule:Clone()
	freshClone.Parent = builderModule.Parent
	local ok, err = pcall(function()
		local CanyonTrackBuilder = require(freshClone) :: any
		CanyonTrackBuilder.BuildWorld()
	end)
	freshClone:Destroy()
	if ok then
		print("[CommandBar] Da bung thanh cong CanyonWorld 1000M ra Workspace!")
	else
		warn("[CommandBar] Loi khi bung map: " .. tostring(err))
	end
else
	warn("[CommandBar] Hay mo file Draw_Weld_Cart_Survival_MVP.rbxlx hoac ket noi Rojo truoc!")
end
