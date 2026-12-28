--!strict
-- src/client/HudLayout.luau
-- Pure HUD layout calculator for Draw & Weld Cart Survival (no Roblox globals; tested in Lune).

export type Rect = { x: number, y: number, w: number, h: number }

export type Layout = {
	compact: boolean,
	topBar: Rect,
	topActionButtons: { Rect },
	driveSkillRow: Rect,
	bottomRow: Rect,
	drawBoard: Rect,
	shopModal: Rect,
	settingsModal: Rect,
	titleCard: Rect,
	minTap: number,
}

local HudLayout = {}

local MARGIN = 8
HudLayout.MIN_TAP = 44

local function rect(x: number, y: number, w: number, h: number): Rect
	return {
		x = math.floor(x + 0.5),
		y = math.floor(y + 0.5),
		w = math.floor(w + 0.5),
		h = math.floor(h + 0.5),
	}
end

local function centerModal(vw: number, vh: number, insetTop: number, maxW: number, maxH: number): Rect
	local minY = insetTop + 4
	local availH = math.max(180, vh - minY - 8)
	local w = math.min(vw - 16, maxW)
	local h = math.min(availH, maxH)
	local y = minY + math.floor((availH - h) / 2)
	return rect((vw - w) / 2, y, w, h)
end

function HudLayout.overlaps(a: Rect, b: Rect): boolean
	return a.x < b.x + b.w and a.x + a.w > b.x and a.y < b.y + b.h and a.y + a.h > b.y
end

function HudLayout.compute(vw: number, vh: number, _touch: boolean, insetTop: number, uiScaleVal: number?): Layout
	local scale = math.clamp(if uiScaleVal and uiScaleVal > 0 then uiScaleVal else 1.0, 0.5, 2.0)
	local minTap = math.max(HudLayout.MIN_TAP, math.ceil(HudLayout.MIN_TAP / scale))
	local rowTap = math.max(48, math.ceil(48 / scale))
	local compact = vw < 520
	local topY = insetTop + 6
	local barW = math.min(vw - MARGIN * 2, 498)
	local barH = math.max(78, minTap + 34)
	local topBar = rect((vw - barW) / 2, topY, barW, barH)

	local gap = 6
	local topActionButtons: { Rect } = {
		rect(barW - minTap * 2 - gap * 2, 4, minTap, minTap),
		rect(barW - minTap - gap, 4, minTap, minTap),
	}

	local botW = math.min(vw - MARGIN * 2, 392)
	local botH = rowTap
	local bottomRow = rect((vw - botW) / 2, vh - botH - MARGIN, botW, botH)

	local skillW = math.min(vw - MARGIN * 2, 268)
	local skillH = rowTap
	local driveSkillRow = rect((vw - skillW) / 2, bottomRow.y - skillH - 6, skillW, skillH)

	local drawBoard = centerModal(vw, vh, insetTop, 470, 386)
	local shopModal = centerModal(vw, vh, insetTop, 435, 342)
	local settingsModal = centerModal(vw, vh, insetTop, 420, 286)
	local titleCard = centerModal(vw, vh, insetTop, 430, 264)

	return {
		compact = compact,
		topBar = topBar,
		topActionButtons = topActionButtons,
		driveSkillRow = driveSkillRow,
		bottomRow = bottomRow,
		drawBoard = drawBoard,
		shopModal = shopModal,
		settingsModal = settingsModal,
		titleCard = titleCard,
		minTap = minTap,
	}
end

return HudLayout
