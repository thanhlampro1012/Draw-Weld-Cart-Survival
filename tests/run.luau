--!strict
-- tests/run.luau - Pure HudLayout unit tests for Draw & Weld Cart Survival (run: lune run tests/run.luau)

local HudLayout = require("../src/client/HudLayout")
local BoltsReceiptPolicy = require("../src/shared/BoltsReceiptPolicy")

local passed = 0
local failed = 0
local failures: { string } = {}

local function test(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
	else
		failed += 1
		table.insert(failures, name .. " -> " .. tostring(err))
	end
end

local function expect(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local SIZES = {
	{ 320, 568 },
	{ 360, 740 },
	{ 392, 844 },
	{ 844, 390 },
	{ 740, 360 },
	{ 768, 1024 },
	{ 1024, 768 },
	{ 1366, 768 },
	{ 1920, 1080 },
}
local INSETS = { 0, 36, 58 }

local function inside(r: HudLayout.Rect, x0: number, y0: number, w: number, h: number): boolean
	return r.x >= x0 and r.y >= y0 and r.x + r.w <= w and r.y + r.h <= h
end

test("HudLayout: topBar, driveSkillRow and bottomRow fit viewport (9 sizes x touch x 3 insets)", function()
	for _, sz in ipairs(SIZES) do
		for _, touch in ipairs({ true, false }) do
			for _, inset in ipairs(INSETS) do
				local w, h = sz[1], sz[2]
				local L = HudLayout.compute(w, h, touch, inset)
				local tag = string.format("%dx%d touch=%s inset=%d", w, h, tostring(touch), inset)
				expect(L.topBar.y >= inset, tag .. " topBar overlaps Roblox topbar")
				expect(L.bottomRow.w <= 400, tag .. " bottomRow exceeds 400px mobile safe zone")
				expect(L.bottomRow.h >= 44 and L.bottomRow.h <= 48, tag .. " bottomRow touch height must be 44..48px")
				expect(L.driveSkillRow.h >= 44 and L.driveSkillRow.h <= 48, tag .. " driveSkillRow touch height must be 44..48px")
				expect(L.driveSkillRow.w <= w - 16, tag .. " driveSkillRow overflows viewport width")
				for _, r in ipairs({ L.topBar, L.driveSkillRow, L.bottomRow }) do
					expect(inside(r, 0, inset, w, h), tag .. string.format(" panel out (%d,%d,%d,%d)", r.x, r.y, r.w, r.h))
				end
			end
		end
	end
end)

test("HudLayout: topActionButtons has 2 rects >= 44px inside topBar and non-overlapping", function()
	for _, sz in ipairs(SIZES) do
		for _, touch in ipairs({ true, false }) do
			for _, inset in ipairs(INSETS) do
				local w, h = sz[1], sz[2]
				local L = HudLayout.compute(w, h, touch, inset)
				local tag = string.format("%dx%d touch=%s inset=%d", w, h, tostring(touch), inset)
				expect(#L.topActionButtons == 2, tag .. " must have exactly 2 topActionButtons")
				for i, b in ipairs(L.topActionButtons) do
					expect(b.w >= 44 and b.h >= 44, tag .. " button < 44px")
					expect(inside(b, 0, 0, L.topBar.w, L.topBar.h), tag .. " button outside topBar")
					for j = i + 1, #L.topActionButtons do
						expect(not HudLayout.overlaps(b, L.topActionButtons[j]), tag .. " buttons overlap")
					end
				end
			end
		end
	end
end)

test("HudLayout: topBar, driveSkillRow and bottomRow do not overlap", function()
	for _, sz in ipairs(SIZES) do
		for _, touch in ipairs({ true, false }) do
			for _, inset in ipairs(INSETS) do
				local w, h = sz[1], sz[2]
				local L = HudLayout.compute(w, h, touch, inset)
				local tag = string.format("%dx%d touch=%s inset=%d", w, h, tostring(touch), inset)
				local stack = { L.topBar, L.driveSkillRow, L.bottomRow }
				for i = 1, #stack do
					for j = i + 1, #stack do
						expect(not HudLayout.overlaps(stack[i], stack[j]), tag .. string.format(" stack[%d] overlaps stack[%d]", i, j))
					end
				end
			end
		end
	end
end)

test("HudLayout: all 4 modals fit inside [0..vw, insetTop..vh] with height >= 180 and drawBoard <= 388", function()
	for _, sz in ipairs(SIZES) do
		for _, touch in ipairs({ true, false }) do
			for _, inset in ipairs(INSETS) do
				local w, h = sz[1], sz[2]
				local L = HudLayout.compute(w, h, touch, inset)
				local tag = string.format("%dx%d touch=%s inset=%d", w, h, tostring(touch), inset)
				expect(L.drawBoard.h <= 388, tag .. " drawBoard height exceeds 388px")
				for _, m in ipairs({ L.drawBoard, L.shopModal, L.settingsModal, L.titleCard }) do
					expect(inside(m, 0, inset, w, h), tag .. string.format(" modal out (%d,%d,%d,%d)", m.x, m.y, m.w, m.h))
					expect(m.h >= 180, tag .. string.format(" modal too short (%d)", m.h))
				end
			end
		end
	end
end)

test("BoltsReceiptPolicy: DoubleBolts nhan doi gameplay nhung KHONG nhan doi goi mua IAP", function()
	expect(BoltsReceiptPolicy.computeGrant(100, true, false) == 200, "gameplay + DoubleBolts phai nhan 2")
	expect(BoltsReceiptPolicy.computeGrant(300, true, true) == 300, "goi IAP khong duoc nhan doi theo DoubleBolts")
	expect(BoltsReceiptPolicy.computeGrant(300, false, true) == 300, "goi IAP mac dinh dung 300")
end)

test("BoltsReceiptPolicy: FriendBonus (+10%/ban, toi da +30%) ap dung cho gameplay, KHONG ap dung cho IAP/giftcode", function()
	expect(BoltsReceiptPolicy.computeGrant(100, false, false, 0.10) == 110, "1 ban phai cong +10%")
	expect(BoltsReceiptPolicy.computeGrant(100, false, false, 0.20) == 120, "2 ban phai cong +20%")
	expect(BoltsReceiptPolicy.computeGrant(100, false, false, 0.30) == 130, "3 ban phai cong +30%")
	expect(BoltsReceiptPolicy.computeGrant(100, false, false, 0.60) == 130, "vuot 3 ban phai kep tran +30%")
	expect(BoltsReceiptPolicy.computeGrant(100, true, false, 0.30) == 260, "DoubleBolts + 3 ban phai dat 260")
	expect(BoltsReceiptPolicy.computeGrant(300, true, true, 0.30) == 300, "IAP/giftcode khong duoc cong FriendBonus")
	expect(BoltsReceiptPolicy.computeGrant(120, false, true, 0.30) == 120, "giftcode F2P khong duoc cong FriendBonus")
end)

test("BoltsReceiptPolicy: luu loi chan chi tieu so du cho xac nhan va rollback chinh xac", function()
	local ledger: BoltsReceiptPolicy.BoltsLedger = {
		bolts = 65,
		reserved = 0,
		hasDoubleBolts = true,
		receipts = {},
	}
	local spendAttemptDuringSave = true
	local decFail, grantedFail = BoltsReceiptPolicy.processBoltsGrant(ledger, "bolts_r1", 300, function()
		-- Thu chi 100 Bolts trong luc save chua xong: chi co 65 Bolts kha dung -> phai bi chan!
		spendAttemptDuringSave = BoltsReceiptPolicy.spend(ledger, 100)
		return false
	end)
	expect(decFail == "NotProcessedYet" and grantedFail == 0, "luu loi phai tra NotProcessedYet")
	expect(spendAttemptDuringSave == false, "khong duoc tieu Bolts chua xac nhan luu")
	expect(ledger.bolts == 65 and ledger.reserved == 0, "so du phai tro ve dung 65")
	expect(ledger.receipts["bolts_r1"] == nil, "receipt bi huy danh dau khi save loi")
end)

test("BoltsReceiptPolicy: so du cuoi = dau ky + goi mua - da chi, replay khong cong trung", function()
	local ledger: BoltsReceiptPolicy.BoltsLedger = {
		bolts = 65,
		reserved = 0,
		hasDoubleBolts = true,
		receipts = {},
	}
	local decOk, granted = BoltsReceiptPolicy.processBoltsGrant(ledger, "bolts_r2", 300, function()
		return true
	end)
	expect(decOk == "PurchaseGranted" and granted == 300, "cong dung 300 Bolts (khong nhan doi)")
	expect(BoltsReceiptPolicy.spend(ledger, 120) == true, "chi 120 Bolts sau khi xac nhan")
	-- Replay cung receipt bolts_r2
	local decReplay, grantedReplay = BoltsReceiptPolicy.processBoltsGrant(ledger, "bolts_r2", 300, function()
		return true
	end)
	expect(decReplay == "PurchaseGranted" and grantedReplay == 0, "replay khong cong lan 2")
	expect(ledger.bolts == 65 + 300 - 120, "so du cuoi phai bang dau ky + goi - da chi (245)")
end)

print(string.format("Luau tests: %d passed, %d failed", passed, failed))
for _, f in ipairs(failures) do
	print("  FAIL " .. f)
end
if failed > 0 then
	error(string.format("%d test(s) failed", failed))
end
