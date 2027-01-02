--!strict
-- Chính sách tính và ghi nhận biên lai Bolts thuần cho Draw & Weld Cart Survival (dùng chung cho server và test Lune).

local BoltsReceiptPolicy = {}

export type Decision = "PurchaseGranted" | "NotProcessedYet"

export type BoltsLedger = {
	bolts: number,
	reserved: number,
	hasDoubleBolts: boolean,
	receipts: { [string]: boolean },
}

-- Gói mua IAP / Giftcode không bao giờ nhân đôi hay cộng FriendBonus; chỉ thưởng gameplay mới nhân 2 & +FriendBonus (tối đa +30%).
function BoltsReceiptPolicy.computeGrant(
	baseAmount: number,
	hasDoubleBolts: boolean,
	skipMultiplier: boolean,
	friendBonusRatio: number?
): number
	if baseAmount ~= baseAmount or baseAmount <= 0 or baseAmount >= math.huge then
		return 0
	end
	local mult = if (not skipMultiplier and hasDoubleBolts) then 2 else 1
	local baseGranted = math.floor(baseAmount * mult)
	if not skipMultiplier and friendBonusRatio and friendBonusRatio == friendBonusRatio and friendBonusRatio > 0 then
		local clampedBonus = math.min(0.30, friendBonusRatio)
		return math.floor(baseGranted * (1 + clampedBonus) + 0.5)
	end
	return baseGranted
end

-- Tách Bolts đang chờ xác nhận lưu khỏi số dư có thể tiêu để chế xe.
function BoltsReceiptPolicy.availableBolts(totalBolts: number, reservedBolts: number): number
	local safeTotal = if totalBolts == totalBolts then math.max(0, math.floor(totalBolts)) else 0
	local safeReserved = if reservedBolts == reservedBolts then math.max(0, math.floor(reservedBolts)) else 0
	return math.max(0, safeTotal - safeReserved)
end

-- Khóa số dư chờ xác nhận -> lưu bền vững trước -> chỉ nhả cho UI/chi tiêu sau khi lưu thành công.
function BoltsReceiptPolicy.processBoltsGrant(
	ledger: BoltsLedger,
	purchaseId: string,
	baseAmount: number,
	saveFn: () -> boolean
): (Decision, number)
	if purchaseId == "" then
		return "NotProcessedYet", 0
	end
	if ledger.receipts[purchaseId] == true then
		return (if saveFn() then "PurchaseGranted" else "NotProcessedYet"), 0
	end
	local granted = BoltsReceiptPolicy.computeGrant(baseAmount, ledger.hasDoubleBolts, true)
	if granted <= 0 then
		return "NotProcessedYet", 0
	end
	ledger.reserved += granted
	ledger.bolts += granted
	ledger.receipts[purchaseId] = true
	if saveFn() then
		ledger.reserved = math.max(0, ledger.reserved - granted)
		return "PurchaseGranted", granted
	end
	ledger.bolts = math.max(0, ledger.bolts - granted)
	ledger.receipts[purchaseId] = nil
	ledger.reserved = math.max(0, ledger.reserved - granted)
	return "NotProcessedYet", 0
end

function BoltsReceiptPolicy.spend(ledger: BoltsLedger, cost: number): boolean
	if cost ~= cost or cost <= 0 or cost >= math.huge then
		return false
	end
	if BoltsReceiptPolicy.availableBolts(ledger.bolts, ledger.reserved) < cost then
		return false
	end
	ledger.bolts -= math.floor(cost)
	return true
end

return BoltsReceiptPolicy
