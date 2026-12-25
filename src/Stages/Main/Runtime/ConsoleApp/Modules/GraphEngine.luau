--[[
  interactive cubic bezier curve editor with draggable tangent handles and a fast
  128-sample lookup table , powers both custom effect waveforms and smooth broadcast
  camera transitions so curves feel silky instead of chunky
]]
local graphEngine = {}

local common = nil
local userInput = game:GetService('UserInputService')
local runService = game:GetService('RunService')

function graphEngine.init(commonMod)
	common = commonMod
end

graphEngine.presets = {
	{
		name = 'Easy Ease',
		interp = 'bezier',
		points = {
			{x = 0, y = 0, outX = 0.42, outY = 0},
			{x = 1, y = 1, inX = -0.42, inY = 0},
		},
	},
	{
		name = 'Drop Snap',
		interp = 'bezier',
		points = {
			{x = 0, y = 0, outX = 0.03, outY = 0.45},
			{x = 0.12, y = 1, inX = -0.05, inY = 0, outX = 0.12, outY = 0},
			{x = 0.45, y = 0.22, inX = -0.14, inY = 0.15, outX = 0.18, outY = -0.12},
			{x = 1, y = 0, inX = -0.25, inY = 0},
		},
	},
	{
		name = 'Double Pulse',
		interp = 'bezier',
		points = {
			{x = 0, y = 0, outX = 0.06, outY = 0},
			{x = 0.20, y = 1, inX = -0.07, inY = 0, outX = 0.07, outY = 0},
			{x = 0.40, y = 0.08, inX = -0.06, inY = 0, outX = 0.06, outY = 0},
			{x = 0.60, y = 1, inX = -0.07, inY = 0, outX = 0.07, outY = 0},
			{x = 0.82, y = 0, inX = -0.08, inY = 0, outX = 0.06, outY = 0},
			{x = 1, y = 0, inX = -0.06, inY = 0},
		},
	},
	{
		name = 'Expo Rise',
		interp = 'bezier',
		points = {
			{x = 0, y = 0, outX = 0.72, outY = 0},
			{x = 1, y = 1, inX = -0.14, inY = 0},
		},
	},
	{
		name = 'Staircase',
		interp = 'step',
		points = {
			{x = 0, y = 0},
			{x = 0.25, y = 0.33},
			{x = 0.5, y = 0.66},
			{x = 0.75, y = 1},
			{x = 1, y = 1},
		},
	},
	{
		name = 'Bell Swell',
		interp = 'bezier',
		points = {
			{x = 0, y = 0, outX = 0.22, outY = 0},
			{x = 0.5, y = 1, inX = -0.22, inY = 0, outX = 0.22, outY = 0},
			{x = 1, y = 0, inX = -0.22, inY = 0},
		},
	},
}

local function normalizePoint(p)
	local out = {
		x = math.clamp(tonumber(p.x) or 0, 0, 1),
		y = math.clamp(tonumber(p.y) or 0, 0, 1),
	}
	if p.inX ~= nil then out.inX = math.clamp(tonumber(p.inX) or -0.12, -0.8, 0) end
	if p.inY ~= nil then out.inY = math.clamp(tonumber(p.inY) or 0, -1, 1) end
	if p.outX ~= nil then out.outX = math.clamp(tonumber(p.outX) or 0.12, 0, 0.8) end
	if p.outY ~= nil then out.outY = math.clamp(tonumber(p.outY) or 0, -1, 1) end
	return out
end

local function ensureTangents(pts)
	local n = #pts
	for i = 1, n do
		local p = pts[i]
		local prevP = pts[i - 1]
		local nextP = pts[i + 1]
		if prevP and (p.inX == nil or p.inY == nil) then
			local dx = math.max(0.02, p.x - prevP.x)
			p.inX = -dx * 0.35
			p.inY = 0
		end
		if nextP and (p.outX == nil or p.outY == nil) then
			local dx = math.max(0.02, nextP.x - p.x)
			p.outX = dx * 0.35
			p.outY = 0
		end
	end
	return pts
end

local function sortPoints(pts)
	local clean = {}
	for _, p in ipairs(pts or {}) do
		if type(p) == 'table' then
			table.insert(clean, normalizePoint(p))
		end
	end
	if #clean < 2 then
		clean = {
			{x = 0, y = 0, outX = 0.25, outY = 0},
			{x = 0.5, y = 1, inX = -0.2, inY = 0, outX = 0.2, outY = 0},
			{x = 1, y = 0, inX = -0.25, inY = 0},
		}
	end
	table.sort(clean, function(a, b) return a.x < b.x end)
	clean[1].x = 0
	clean[#clean].x = 1
	return ensureTangents(clean)
end

local function evalCubicBezierSegment(a, b, t)
	local span = math.max(0.0001, b.x - a.x)
	local p0x, p0y = a.x, a.y
	local p3x, p3y = b.x, b.y
	local p1x = math.clamp(p0x + math.clamp(tonumber(a.outX) or (span * 0.35), 0, span), p0x, p3x)
	local p1y = math.clamp(p0y + (tonumber(a.outY) or 0), -0.35, 1.35)
	local p2x = math.clamp(p3x + math.clamp(tonumber(b.inX) or (-span * 0.35), -span, 0), p0x, p3x)
	local p2y = math.clamp(p3y + (tonumber(b.inY) or 0), -0.35, 1.35)

	local lo, hi = 0, 1
	local s = (t - p0x) / span
	for _ = 1, 14 do
		local mid = (lo + hi) * 0.5
		local mt = 1 - mid
		local bx = (mt * mt * mt) * p0x + 3 * (mt * mt) * mid * p1x + 3 * mt * (mid * mid) * p2x + (mid * mid * mid) * p3x
		if bx < t then
			lo = mid
		else
			hi = mid
		end
		s = mid
	end
	local ms = 1 - s
	local by = (ms * ms * ms) * p0y + 3 * (ms * ms) * s * p1y + 3 * ms * (s * s) * p2y + (s * s * s) * p3y
	return math.clamp(by, 0, 1)
end

local function sampleRaw(pts, interp, t)
	t = math.clamp(t, 0, 1)
	if t <= pts[1].x then return pts[1].y end
	if t >= pts[#pts].x then return pts[#pts].y end
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		if t >= a.x and t <= b.x then
			if interp == 'step' then
				return a.y
			end
			local span = math.max(0.0001, b.x - a.x)
			local u = math.clamp((t - a.x) / span, 0, 1)
			if interp == 'linear' then
				return a.y + (b.y - a.y) * u
			elseif interp == 'bezier' then
				return evalCubicBezierSegment(a, b, t)
			end

			local s = u * u * (3 - 2 * u)
			return a.y + (b.y - a.y) * s
		end
	end
	return pts[#pts].y
end

local LUT_STEPS = 128

function graphEngine.bakeLut(curve)
	local pts = sortPoints(curve and curve.points)
	local interp = (curve and curve.interp) or 'bezier'
	local lut = table.create(LUT_STEPS + 1)
	for i = 0, LUT_STEPS do
		lut[i + 1] = sampleRaw(pts, interp, i / LUT_STEPS)
	end
	return lut
end

function graphEngine.evaluate(curve, t)
	if type(curve) ~= 'table' then
		return 0.5 - 0.5 * math.cos(math.clamp(t or 0, 0, 1) * math.pi * 2)
	end
	local lut = curve._lut
	if not lut or #lut ~= (LUT_STEPS + 1) then
		lut = graphEngine.bakeLut(curve)
		curve._lut = lut
	end
	local u = math.clamp(tonumber(t) or 0, 0, 1) * LUT_STEPS
	local idx = math.floor(u)
	local frac = u - idx
	local a = lut[idx + 1] or 0
	local b = lut[math.min(LUT_STEPS + 1, idx + 2)] or a
	return a + (b - a) * frac
end

function graphEngine.openGraphEditor(modalHost, existingCurve, onAccept)
	local draft = {
		interp = (existingCurve and existingCurve.interp) or 'bezier',
		points = sortPoints(existingCurve and existingCurve.points or graphEngine.presets[1].points),
	}

	local function makeCorner(p, r)
		local c = Instance.new('UICorner')
		c.CornerRadius = UDim.new(0, r or 10)
		c.Parent = p
		return c
	end
	local function makeStroke(p, col, thick, trans)
		local s = Instance.new('UIStroke')
		s.Color = col or common.color.stroke
		s.Thickness = thick or 1.5
		s.Transparency = trans or 0.2
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		s.BorderStrokePosition = Enum.BorderStrokePosition.Inner
		s.Parent = p
		return s
	end

	local selectedIdx = 1
	local dragMode = nil
	local dragIdx = nil
	local snapGrid = false
	local stopDrag = nil
	local dragEndConn = nil
	local playConn = nil
	local playPhase = 0

	local modal = modalHost:openCustom({
		title = 'graph & curve editor',
		subtitle = 'drag nodes or Bezier handles  |  click grid to add keyframe  |  right-click node to delete',
		width = 920,
		height = 600,
		actions = {
			{kind = 'close'},
			{
				kind = 'accept',
				tooltip = 'save graph curve',
				onClick = function()
					local out = {
						interp = draft.interp,
						points = sortPoints(draft.points),
					}
					out._lut = graphEngine.bakeLut(out)
					modalHost:closeTop()
					if onAccept then onAccept(out) end
				end,
			},
		},
	})
	local body = modal.body

	local topBar = Instance.new('Frame')
	topBar.Size = UDim2.new(1, 0, 0, 38)
	topBar.BackgroundTransparency = 1
	topBar.ZIndex = 6
	topBar.Parent = body

	local topLayout = Instance.new('UIListLayout')
	topLayout.FillDirection = Enum.FillDirection.Horizontal
	topLayout.Padding = UDim.new(0, 8)
	topLayout.SortOrder = Enum.SortOrder.LayoutOrder
	topLayout.Parent = topBar

	local interpBtns = {}
	local snapBtn = nil
	local coordLbl = nil

	local GRAPH_X = 0
	local GRAPH_Y = 46
	local GRAPH_W = 868
	local GRAPH_H = 372
	local PAD_L = 52
	local PAD_R = 22
	local PAD_T = 18
	local PAD_B = 30
	local PLOT_W = GRAPH_W - PAD_L - PAD_R
	local PLOT_H = GRAPH_H - PAD_T - PAD_B

	local graphShell = Instance.new('Frame')
	graphShell.Position = UDim2.fromOffset(GRAPH_X, GRAPH_Y)
	graphShell.Size = UDim2.fromOffset(GRAPH_W, GRAPH_H)
	graphShell.BackgroundColor3 = Color3.fromRGB(11, 13, 18)
	graphShell.BorderSizePixel = 0
	graphShell.ClipsDescendants = true
	graphShell.ZIndex = 6
	graphShell.Parent = body
	makeCorner(graphShell, 14)
	makeStroke(graphShell, common.color.stroke, 1.5, 0.2)

	for i = 0, 4 do
		local pct = 100 - i * 25
		local yl = Instance.new('TextLabel')
		yl.AnchorPoint = Vector2.new(1, 0.5)
		yl.Position = UDim2.fromOffset(PAD_L - 8, PAD_T + (i / 4) * PLOT_H)
		yl.Size = UDim2.fromOffset(42, 16)
		yl.BackgroundTransparency = 1
		yl.FontFace = common.font.mono
		yl.Text = `{pct}%`
		yl.TextColor3 = common.color.textDim
		yl.TextSize = 11
		yl.TextXAlignment = Enum.TextXAlignment.Right
		yl.ZIndex = 8
		yl.Parent = graphShell
	end

	for i = 0, 4 do
		local deg = i * 90
		local xl = Instance.new('TextLabel')
		xl.AnchorPoint = Vector2.new(0.5, 0)
		xl.Position = UDim2.fromOffset(PAD_L + (i / 4) * PLOT_W, PAD_T + PLOT_H + 6)
		xl.Size = UDim2.fromOffset(44, 16)
		xl.BackgroundTransparency = 1
		xl.FontFace = common.font.mono
		xl.Text = `{deg}°`
		xl.TextColor3 = common.color.textDim
		xl.TextSize = 11
		xl.ZIndex = 8
		xl.Parent = graphShell
	end

	local plotArea = Instance.new('TextButton')
	plotArea.Name = 'PlotArea'
	plotArea.Position = UDim2.fromOffset(PAD_L, PAD_T)
	plotArea.Size = UDim2.fromOffset(PLOT_W, PLOT_H)
	plotArea.BackgroundColor3 = Color3.fromRGB(15, 18, 24)
	plotArea.BorderSizePixel = 0
	plotArea.Text = ''
	plotArea.AutoButtonColor = false
	plotArea.ClipsDescendants = false
	plotArea.ZIndex = 7
	plotArea.Parent = graphShell
	makeStroke(plotArea, Color3.fromRGB(48, 54, 68), 1, 0.15)

	for gx = 1, 19 do
		local isMajor = (gx % 5 == 0)
		local vl = Instance.new('Frame')
		vl.Position = UDim2.fromOffset(math.round((gx / 20) * PLOT_W), 0)
		vl.Size = UDim2.fromOffset(1, PLOT_H)
		vl.BackgroundColor3 = isMajor and Color3.fromRGB(72, 82, 102) or Color3.fromRGB(36, 42, 54)
		vl.BackgroundTransparency = isMajor and 0.35 or 0.55
		vl.BorderSizePixel = 0
		vl.ZIndex = 8
		vl.Parent = plotArea
	end
	for gy = 1, 9 do
		local isMajor = (gy % 2 == 0)
		local isMid = (gy == 5)
		local hl = Instance.new('Frame')
		hl.Position = UDim2.fromOffset(0, math.round((gy / 10) * PLOT_H))
		hl.Size = UDim2.fromOffset(PLOT_W, 1)
		hl.BackgroundColor3 = isMid and Color3.fromRGB(95, 110, 138) or (isMajor and Color3.fromRGB(64, 74, 92) or Color3.fromRGB(36, 42, 54))
		hl.BackgroundTransparency = isMid and 0.25 or (isMajor and 0.45 or 0.6)
		hl.BorderSizePixel = 0
		hl.ZIndex = 8
		hl.Parent = plotArea
	end

	local SEG_COUNT = 120
	local fillBars = table.create(SEG_COUNT)
	local curveSegs = table.create(SEG_COUNT)
	for i = 1, SEG_COUNT do
		local fb = Instance.new('Frame')
		fb.BorderSizePixel = 0
		fb.BackgroundColor3 = Color3.fromRGB(90, 175, 255)
		fb.BackgroundTransparency = 0.88
		fb.ZIndex = 9
		fb.Parent = plotArea
		fillBars[i] = fb

		local seg = Instance.new('Frame')
		seg.AnchorPoint = Vector2.new(0.5, 0.5)
		seg.BorderSizePixel = 0
		seg.BackgroundColor3 = Color3.fromRGB(245, 250, 255)
		seg.ZIndex = 11
		seg.Parent = plotArea
		curveSegs[i] = seg
	end

	local playLine = Instance.new('Frame')
	playLine.Size = UDim2.fromOffset(1, PLOT_H)
	playLine.BackgroundColor3 = Color3.fromRGB(110, 195, 255)
	playLine.BackgroundTransparency = 0.55
	playLine.BorderSizePixel = 0
	playLine.ZIndex = 10
	playLine.Parent = plotArea

	local playDot = Instance.new('Frame')
	playDot.AnchorPoint = Vector2.new(0.5, 0.5)
	playDot.Size = UDim2.fromOffset(10, 10)
	playDot.BackgroundColor3 = Color3.fromRGB(110, 195, 255)
	playDot.BorderSizePixel = 0
	playDot.ZIndex = 12
	playDot.Parent = plotArea
	makeCorner(playDot, 999)

	local function makeTangentVisual(col)
		local rod = Instance.new('Frame')
		rod.AnchorPoint = Vector2.new(0.5, 0.5)
		rod.BackgroundColor3 = col
		rod.BackgroundTransparency = 0.25
		rod.BorderSizePixel = 0
		rod.Visible = false
		rod.ZIndex = 13
		rod.Parent = plotArea

		local tip = Instance.new('TextButton')
		tip.AnchorPoint = Vector2.new(0.5, 0.5)
		tip.Size = UDim2.fromOffset(14, 14)
		tip.BackgroundColor3 = col
		tip.Text = ''
		tip.AutoButtonColor = false
		tip.Visible = false
		tip.ZIndex = 15
		tip.Parent = plotArea
		makeCorner(tip, 999)
		makeStroke(tip, Color3.fromRGB(10, 12, 16), 2, 0)
		return rod, tip
	end

	local inRod, inTip = makeTangentVisual(Color3.fromRGB(255, 205, 65))
	local outRod, outTip = makeTangentVisual(Color3.fromRGB(85, 210, 255))

	local MAX_NODES = 16
	local nodePool = table.create(MAX_NODES)
	for i = 1, MAX_NODES do
		local nb = Instance.new('TextButton')
		nb.Name = 'KeyNode_' .. tostring(i)
		nb.AnchorPoint = Vector2.new(0.5, 0.5)
		nb.Size = UDim2.fromOffset(16, 16)
		nb.BackgroundColor3 = common.color.white
		nb.Text = ''
		nb.AutoButtonColor = false
		nb.Visible = false
		nb.ZIndex = 16
		nb.Parent = plotArea
		makeCorner(nb, 999)
		local st = makeStroke(nb, Color3.fromRGB(10, 12, 16), 2, 0)
		nodePool[i] = {btn = nb, stroke = st}
	end

	local presetBar = Instance.new('Frame')
	presetBar.Position = UDim2.fromOffset(0, GRAPH_Y + GRAPH_H + 10)
	presetBar.Size = UDim2.new(1, 0, 0, 36)
	presetBar.BackgroundTransparency = 1
	presetBar.ZIndex = 6
	presetBar.Parent = body
	local pLayout = Instance.new('UIListLayout')
	pLayout.FillDirection = Enum.FillDirection.Horizontal
	pLayout.Padding = UDim.new(0, 8)
	pLayout.SortOrder = Enum.SortOrder.LayoutOrder
	pLayout.Parent = presetBar

	local function screenToPlot(sx, sy)
		local nx = math.clamp((sx - plotArea.AbsolutePosition.X) / math.max(1, plotArea.AbsoluteSize.X), 0, 1)
		local ny = 1 - math.clamp((sy - plotArea.AbsolutePosition.Y) / math.max(1, plotArea.AbsoluteSize.Y), 0, 1)
		if snapGrid then
			nx = math.round(nx * 20) / 20
			ny = math.round(ny * 10) / 10
		end
		return nx, ny
	end

	local function setRod(rod, x1, y1, x2, y2)
		local dx, dy = x2 - x1, y2 - y1
		local len = math.sqrt(dx * dx + dy * dy)
		rod.Position = UDim2.fromOffset((x1 + x2) * 0.5, (y1 + y2) * 0.5)
		rod.Size = UDim2.fromOffset(math.max(1, len), 2)
		rod.Rotation = math.deg(math.atan2(dy, dx))
	end

	local function refreshVisuals()
		draft._lut = nil

		for mode, btn in pairs(interpBtns) do
			local on = (draft.interp == mode)
			btn.BackgroundColor3 = on and common.color.white or common.color.tile
			btn.TextColor3 = on and common.color.black or common.color.textDim
		end
		if snapBtn then
			snapBtn.BackgroundColor3 = snapGrid and common.color.white or common.color.tile
			snapBtn.TextColor3 = snapGrid and common.color.black or common.color.textDim
		end

		local pts = draft.points
		local prevX, prevY = 0, (1 - sampleRaw(pts, draft.interp, 0)) * PLOT_H
		local barW = math.ceil(PLOT_W / SEG_COUNT) + 1
		for i = 1, SEG_COUNT do
			local t = i / SEG_COUNT
			local v = sampleRaw(pts, draft.interp, t)
			local px = t * PLOT_W
			local py = (1 - v) * PLOT_H

			local fb = fillBars[i]
			local fillH = math.max(0, PLOT_H - py)
			fb.Position = UDim2.fromOffset(math.floor(prevX), py)
			fb.Size = UDim2.fromOffset(barW, fillH)

			local dx, dy = px - prevX, py - prevY
			local len = math.sqrt(dx * dx + dy * dy)
			local seg = curveSegs[i]
			seg.Position = UDim2.fromOffset((prevX + px) * 0.5, (prevY + py) * 0.5)
			seg.Size = UDim2.fromOffset(math.max(1.5, len + 1.2), 2.5)
			seg.Rotation = math.deg(math.atan2(dy, dx))

			prevX, prevY = px, py
		end

		selectedIdx = math.clamp(selectedIdx or 1, 1, #pts)
		for i = 1, MAX_NODES do
			local slot = nodePool[i]
			local pt = pts[i]
			if pt then
				slot.btn.Visible = true
				slot.btn.Position = UDim2.fromOffset(pt.x * PLOT_W, (1 - pt.y) * PLOT_H)
				local isSel = (i == selectedIdx)
				local isDrag = (dragMode == 'node' and dragIdx == i)
				slot.btn.Size = UDim2.fromOffset(isSel and 18 or 14, isSel and 18 or 14)
				slot.btn.BackgroundColor3 = isDrag and Color3.fromRGB(110, 200, 255) or (isSel and common.color.white or Color3.fromRGB(190, 200, 218))
				slot.stroke.Color = isSel and Color3.fromRGB(95, 185, 255) or Color3.fromRGB(12, 14, 18)
			else
				slot.btn.Visible = false
			end
		end

		local selPt = pts[selectedIdx]
		if draft.interp == 'bezier' and selPt then
			local nx, ny = selPt.x * PLOT_W, (1 - selPt.y) * PLOT_H
			if selectedIdx > 1 then
				local hx = math.clamp(selPt.x + (selPt.inX or -0.12), 0, selPt.x) * PLOT_W
				local hy = (1 - math.clamp(selPt.y + (selPt.inY or 0), -0.15, 1.15)) * PLOT_H
				inRod.Visible = true
				inTip.Visible = true
				setRod(inRod, nx, ny, hx, hy)
				inTip.Position = UDim2.fromOffset(hx, hy)
			else
				inRod.Visible = false
				inTip.Visible = false
			end
			if selectedIdx < #pts then
				local hx = math.clamp(selPt.x + (selPt.outX or 0.12), selPt.x, 1) * PLOT_W
				local hy = (1 - math.clamp(selPt.y + (selPt.outY or 0), -0.15, 1.15)) * PLOT_H
				outRod.Visible = true
				outTip.Visible = true
				setRod(outRod, nx, ny, hx, hy)
				outTip.Position = UDim2.fromOffset(hx, hy)
			else
				outRod.Visible = false
				outTip.Visible = false
			end
		else
			inRod.Visible = false; inTip.Visible = false
			outRod.Visible = false; outTip.Visible = false
		end

		if coordLbl and selPt then
			coordLbl.Text = string.format('Key %d/%d  |  Phase: %d°  |  Val: %d%%', selectedIdx, #pts, math.round(selPt.x * 360), math.round(selPt.y * 100))
		end
	end

	for i = 1, MAX_NODES do
		local nb = nodePool[i].btn
		nb.InputBegan:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
				if not draft.points[i] then return end
				selectedIdx = i
				dragMode = 'node'
				dragIdx = i
				refreshVisuals()
				if stopDrag then stopDrag() end
				stopDrag = common.startDragTracking(plotArea, function(sx, sy)
					if dragMode ~= 'node' or not dragIdx or not draft.points[dragIdx] then return end
					local nx, ny = screenToPlot(sx, sy)
					local pts = draft.points
					if dragIdx == 1 then
						nx = 0
					elseif dragIdx == #pts then
						nx = 1
					else
						local minX = (pts[dragIdx - 1] and pts[dragIdx - 1].x or 0) + 0.015
						local maxX = (pts[dragIdx + 1] and pts[dragIdx + 1].x or 1) - 0.015
						nx = math.clamp(nx, minX, maxX)
					end
					pts[dragIdx].x = nx
					pts[dragIdx].y = ny
					refreshVisuals()
				end)
			end
		end)
		nb.MouseButton2Click:Connect(function()
			if #draft.points > 2 and i > 1 and i < #draft.points then
				table.remove(draft.points, i)
				selectedIdx = math.clamp(selectedIdx, 1, #draft.points)
				refreshVisuals()
			end
		end)
	end

	inTip.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			local pt = draft.points[selectedIdx]
			if not pt or selectedIdx <= 1 then return end
			dragMode = 'in'
			dragIdx = selectedIdx
			if stopDrag then stopDrag() end
			stopDrag = common.startDragTracking(plotArea, function(sx, sy)
				local cur = draft.points[dragIdx]
				local prevP = draft.points[dragIdx - 1]
				if dragMode ~= 'in' or not cur or not prevP then return end
				local nx, ny = screenToPlot(sx, sy)
				local maxSpan = math.max(0.01, cur.x - prevP.x)
				cur.inX = math.clamp(nx - cur.x, -maxSpan, 0)
				cur.inY = math.clamp(ny - cur.y, -1, 1)
				refreshVisuals()
			end)
		end
	end)

	outTip.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			local pt = draft.points[selectedIdx]
			if not pt or selectedIdx >= #draft.points then return end
			dragMode = 'out'
			dragIdx = selectedIdx
			if stopDrag then stopDrag() end
			stopDrag = common.startDragTracking(plotArea, function(sx, sy)
				local cur = draft.points[dragIdx]
				local nextP = draft.points[dragIdx + 1]
				if dragMode ~= 'out' or not cur or not nextP then return end
				local nx, ny = screenToPlot(sx, sy)
				local maxSpan = math.max(0.01, nextP.x - cur.x)
				cur.outX = math.clamp(nx - cur.x, 0, maxSpan)
				cur.outY = math.clamp(ny - cur.y, -1, 1)
				refreshVisuals()
			end)
		end
	end)

	for i, mode in ipairs({'bezier', 'smooth', 'linear', 'step'}) do
		local b = Instance.new('TextButton')
		b.LayoutOrder = i
		b.Size = UDim2.fromOffset(92, 34)
		b.BackgroundColor3 = common.color.tile
		b.AutoButtonColor = false
		b.FontFace = common.font.semiBold
		b.Text = mode:sub(1, 1):upper() .. mode:sub(2)
		b.TextSize = 13
		b.ZIndex = 7
		b.Parent = topBar
		makeCorner(b, 9)
		interpBtns[mode] = b
		b.MouseButton1Click:Connect(function()
			draft.interp = mode
			if mode == 'bezier' then ensureTangents(draft.points) end
			refreshVisuals()
		end)
	end

	snapBtn = Instance.new('TextButton')
	snapBtn.LayoutOrder = 10
	snapBtn.Size = UDim2.fromOffset(96, 34)
	snapBtn.BackgroundColor3 = common.color.tile
	snapBtn.AutoButtonColor = false
	snapBtn.FontFace = common.font.semiBold
	snapBtn.Text = 'Snap Grid'
	snapBtn.TextColor3 = common.color.textDim
	snapBtn.TextSize = 13
	snapBtn.ZIndex = 7
	snapBtn.Parent = topBar
	makeCorner(snapBtn, 9)
	snapBtn.MouseButton1Click:Connect(function()
		snapGrid = not snapGrid
		refreshVisuals()
	end)

	coordLbl = Instance.new('TextLabel')
	coordLbl.LayoutOrder = 20
	coordLbl.Size = UDim2.fromOffset(350, 34)
	coordLbl.BackgroundTransparency = 1
	coordLbl.FontFace = common.font.mono
	coordLbl.Text = ''
	coordLbl.TextColor3 = common.color.textSoft
	coordLbl.TextSize = 13
	coordLbl.TextXAlignment = Enum.TextXAlignment.Right
	coordLbl.ZIndex = 7
	coordLbl.Parent = topBar

	for i, pr in ipairs(graphEngine.presets) do
		local pb = Instance.new('TextButton')
		pb.LayoutOrder = i
		pb.Size = UDim2.fromOffset(136, 34)
		pb.BackgroundColor3 = common.color.tile
		pb.AutoButtonColor = false
		pb.FontFace = common.font.semiBold
		pb.Text = pr.name
		pb.TextColor3 = common.color.white
		pb.TextSize = 13
		pb.ZIndex = 7
		pb.Parent = presetBar
		makeCorner(pb, 9)
		makeStroke(pb, common.color.stroke, 1, 0.35)
		pb.MouseButton1Click:Connect(function()
			draft.interp = pr.interp
			draft.points = sortPoints(common.deepCopy(pr.points))
			selectedIdx = 1
			refreshVisuals()
		end)
	end

	plotArea.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			if dragMode then return end
			if #draft.points >= MAX_NODES then return end
			local nx, ny = screenToPlot(inp.Position.X, inp.Position.Y)
			nx = math.clamp(nx, 0.02, 0.98)
			local newPt = {x = nx, y = ny, inX = -0.1, inY = 0, outX = 0.1, outY = 0}
			table.insert(draft.points, newPt)
			draft.points = sortPoints(draft.points)
			for idx, p in ipairs(draft.points) do
				if math.abs(p.x - nx) < 0.001 and math.abs(p.y - ny) < 0.001 then
					selectedIdx = idx
					break
				end
			end
			refreshVisuals()
		end
	end)

	dragEndConn = userInput.InputEnded:Connect(function(inp)
		if dragMode and (inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch) then
			dragMode = nil
			dragIdx = nil
			if stopDrag then stopDrag(); stopDrag = nil end
			refreshVisuals()
		end
	end)

	playConn = runService.RenderStepped:Connect(function(dt)
		if not plotArea.Parent then return end
		playPhase = (playPhase + dt * 0.45) % 1
		local pv = sampleRaw(draft.points, draft.interp, playPhase)
		playLine.Position = UDim2.fromOffset(playPhase * PLOT_W, 0)
		playDot.Position = UDim2.fromOffset(playPhase * PLOT_W, (1 - pv) * PLOT_H)
	end)

	modal.cleanup = function()
		dragMode = nil
		dragIdx = nil
		if stopDrag then stopDrag(); stopDrag = nil end
		if dragEndConn then dragEndConn:Disconnect(); dragEndConn = nil end
		if playConn then playConn:Disconnect(); playConn = nil end
	end

	refreshVisuals()
end

return graphEngine
