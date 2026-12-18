--!strict
-- Theo dõi Phễu Tân Thủ 4 bước (LogOnboardingFunnelStepEvent) & Dòng Chảy Kinh Tế Ốc Vít Vàng (LogEconomyEvent)
-- Bọc an toàn hoàn toàn trong pcall và tự bỏ qua êm ái khi chạy thử trong Roblox Studio!

local RunService = game:GetService("RunService")

local ServerFolder = script.Parent :: Instance
local DataManager = require(ServerFolder:WaitForChild("DataManager"))

local AnalyticsTracker = {}

local CURRENCY_NAME = "GoldBolts"
local analyticsService: AnalyticsService? = nil
pcall(function()
	analyticsService = game:GetService("AnalyticsService")
end)

local sessionLoggedSteps: { [Player]: { [number]: boolean } } = {}

local function isAnalyticsEnabled(): boolean
	return (not RunService:IsStudio()) and (analyticsService ~= nil)
end

function AnalyticsTracker.LogOnboardingStep(player: Player, stepNumber: number, stepName: string)
	if stepNumber < 1 or stepNumber > 100 or math.floor(stepNumber) ~= stepNumber or #stepName == 0 then
		return
	end
	if not isAnalyticsEnabled() then
		return
	end

	local perPlayer = sessionLoggedSteps[player]
	if perPlayer and perPlayer[stepNumber] then
		return
	end
	if DataManager.HasLoggedOnboardingStep(player, stepName) then
		if not perPlayer then
			perPlayer = {}
			sessionLoggedSteps[player] = perPlayer
		end
		perPlayer[stepNumber] = true
		return
	end

	if not perPlayer then
		perPlayer = {}
		sessionLoggedSteps[player] = perPlayer
	end
	perPlayer[stepNumber] = true
	DataManager.MarkOnboardingStepLogged(player, stepName)

	local svc = analyticsService
	if svc then
		pcall(function()
			svc:LogOnboardingFunnelStepEvent(player, stepNumber, stepName)
		end)
	end
end

function AnalyticsTracker.LogBoltsSource(
	player: Player,
	amount: number,
	endingBalance: number,
	transactionType: string,
	itemSku: string?
)
	if not isAnalyticsEnabled() then
		return
	end
	if amount ~= amount or amount <= 0 or amount >= math.huge then
		return
	end
	if endingBalance ~= endingBalance or endingBalance < 0 or endingBalance >= math.huge then
		return
	end

	local svc = analyticsService
	if svc then
		pcall(function()
			svc:LogEconomyEvent(
				player,
				Enum.AnalyticsEconomyFlowType.Source,
				CURRENCY_NAME,
				math.floor(amount),
				math.floor(endingBalance),
				transactionType,
				itemSku
			)
		end)
	end
end

function AnalyticsTracker.LogBoltsSink(
	player: Player,
	amount: number,
	endingBalance: number,
	transactionType: string,
	itemSku: string?
)
	if not isAnalyticsEnabled() then
		return
	end
	if amount ~= amount or amount <= 0 or amount >= math.huge then
		return
	end
	if endingBalance ~= endingBalance or endingBalance < 0 or endingBalance >= math.huge then
		return
	end

	local svc = analyticsService
	if svc then
		pcall(function()
			svc:LogEconomyEvent(
				player,
				Enum.AnalyticsEconomyFlowType.Sink,
				CURRENCY_NAME,
				math.floor(amount),
				math.floor(endingBalance),
				transactionType,
				itemSku
			)
		end)
	end
end

function AnalyticsTracker.CleanupPlayer(player: Player)
	sessionLoggedSteps[player] = nil
end

return AnalyticsTracker
