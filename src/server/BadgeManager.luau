--!strict
-- Quản lý trao 5 Huy Hiệu Roblox (BadgeService) an toàn cho Draw & Weld Cart Survival:
-- Bọc pcall hoàn toàn, tự bỏ qua êm khi Id <= 0 hoặc trong Studio, chống gọi trùng trong phiên theo [Player].

local BadgeService = game:GetService("BadgeService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Localization = require(Shared:WaitForChild("Localization"))
local RemotesInit = require(Shared:WaitForChild("RemotesInit"))

local BadgeManager = {}

local awardedBadgesSession: { [Player]: { [string]: boolean } } = {}

function BadgeManager.AwardBadge(player: Player, badgeKey: string)
	if player.Parent ~= Players then
		return
	end
	local badge = GameConfig.BADGES[badgeKey]
	if not badge then
		return
	end

	local sessionSet = awardedBadgesSession[player]
	if not sessionSet then
		sessionSet = {}
		awardedBadgesSession[player] = sessionSet
	end
	if sessionSet[badgeKey] then
		return
	end
	sessionSet[badgeKey] = true

	if badge.Id <= 0 or RunService:IsStudio() then
		return
	end

	local badgeId = badge.Id
	local badgeNameVi = badge.Name
	local badgeNameEn = badge.NameEn
	task.spawn(function()
		local okHas, alreadyHas = pcall(function()
			return BadgeService:UserHasBadgeAsync(player.UserId, badgeId)
		end)
		if okHas and alreadyHas then
			return
		end
		local okAward = pcall(function()
			BadgeService:AwardBadgeAsync(player.UserId, badgeId)
		end)
		if okAward and player.Parent == Players then
			Localization.SendBanner(
				RemotesInit.GetEvent("GameBannerAlert"),
				player,
				"ĐẠT HUY HIỆU ROBLOX: " .. badgeNameVi .. "!",
				"ROBLOX BADGE EARNED: " .. badgeNameEn .. "!",
				Color3.fromRGB(255, 225, 95)
			)
		end
	end)
end

function BadgeManager.CleanupPlayer(player: Player)
	awardedBadgesSession[player] = nil
end

return BadgeManager
