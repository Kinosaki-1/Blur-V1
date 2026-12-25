--[[
  dedicated pickers and mini-builders for custom draw gobos, decal gobos, pyro/firework
  configuration (including Omega settings), and quick slot selection popups
]]
local userInput = game:GetService('UserInputService')

local pickers = {}
local shared, common, fixtureEngine

function pickers.init(sharedMod, commonMod, fxEng)
	shared = sharedMod
	common = commonMod
	fixtureEngine = fxEng
end

local function makeCorner(p, r)
	local c = Instance.new('UICorner')
	c.CornerRadius = UDim.new(0, r or 12)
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

function pickers.openShapeDrawer(modalHost, opts)
	opts = opts or {}
	local maxPoints = tonumber(opts.maxPoints) or 120
	local pts = {}
	if type(opts.initialPoints) == 'table' then
		for _, p in ipairs(opts.initialPoints) do
			if type(p) == 'table' and p[1] and p[2] then
				table.insert(pts, {math.clamp(tonumber(p[1]) or 0.5, 0.02, 0.98), math.clamp(tonumber(p[2]) or 0.5, 0.02, 0.98)})
			end
		end
	end
	local strokeHistory = {}
	local drawing = false
	local stopDrag = nil
	local endConn = nil

	local function buildStamp(kind)
		local out = {}
		if kind == 'circle' then
			local n = 28
			for i = 0, n - 1 do
				local a = (i / n) * math.pi * 2
				table.insert(out, {0.5 + math.cos(a) * 0.36, 0.5 + math.sin(a) * 0.36})
			end
		elseif kind == 'oval' then
			local n = 28
			for i = 0, n - 1 do
				local a = (i / n) * math.pi * 2
				table.insert(out, {0.5 + math.cos(a) * 0.40, 0.5 + math.sin(a) * 0.24})
			end
		elseif kind == 'square' then
			local per = 7
			for i = 0, per - 1 do local t = i / per; table.insert(out, {0.16 + t * 0.68, 0.16}) end
			for i = 0, per - 1 do local t = i / per; table.insert(out, {0.84, 0.16 + t * 0.68}) end
			for i = 0, per - 1 do local t = i / per; table.insert(out, {0.84 - t * 0.68, 0.84}) end
			for i = 0, per - 1 do local t = i / per; table.insert(out, {0.16, 0.84 - t * 0.68}) end
		elseif kind == 'star' then
			local n = 30
			for i = 0, n - 1 do
				local a = (i / n) * math.pi * 2 - math.pi * 0.5
				local r = (i % 3 == 0) and 0.40 or 0.19
				table.insert(out, {0.5 + math.cos(a) * r, 0.5 + math.sin(a) * r})
			end
		elseif kind == 'heart' then
			local n = 32
			for i = 0, n - 1 do
				local a = (i / n) * math.pi * 2
				local hx = 16 * (math.sin(a) ^ 3) / 16
				local hy = -(13 * math.cos(a) - 5 * math.cos(2 * a) - 2 * math.cos(3 * a) - math.cos(4 * a)) / 16
				table.insert(out, {0.5 + hx * 0.38, 0.48 + hy * 0.38})
			end
		elseif kind == 'triangle' then
			local v = {{0.5, 0.14}, {0.85, 0.82}, {0.15, 0.82}}
			for s = 1, 3 do
				local a, b = v[s], v[(s % 3) + 1]
				for k = 0, 7 do
					local t = k / 8
					table.insert(out, {a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t})
				end
			end
		elseif kind == 'spiral' then
			local n = 36
			for i = 0, n - 1 do
				local t = i / (n - 1)
				local a = t * math.pi * 5
				local r = 0.06 + t * 0.36
				table.insert(out, {0.5 + math.cos(a) * r, 0.5 + math.sin(a) * r})
			end
		elseif kind == 'grid' then
			for r = 0, 2 do
				for c = 0, 2 do
					table.insert(out, {0.22 + c * 0.28, 0.22 + r * 0.28})
				end
			end
		end
		return out
	end

	local modal = modalHost:openCustom({
		title = opts.title or 'custom shape drawer',
		subtitle = opts.subtitle or 'draw freely on the pad or tap a pre-made shape',
		width = 980,
		height = 670,
		helpKey = opts.helpKey or 'gobos',
		onClose = function()
			drawing = false
			if stopDrag then stopDrag(); stopDrag = nil end
			if endConn then endConn:Disconnect(); endConn = nil end
		end,
		actions = {
			{kind = 'close'},
			{
				kind = 'accept',
				tooltip = opts.acceptTooltip or 'save shape',
				onClick = function()
					if #pts < 2 then
						modalHost:openAlert('empty canvas', 'draw a shape or pick a stamp first')
						return
					end
					drawing = false
					if stopDrag then stopDrag(); stopDrag = nil end
					if endConn then endConn:Disconnect(); endConn = nil end
					local copy = common.deepCopy(pts)
					modalHost:closeTop()
					if opts.onAccept then opts.onAccept(copy) end
				end,
			},
		},
	})

	local body = modal.body

	local pad = Instance.new('Frame')
	pad.Name = 'drawPad'
	pad.Position = UDim2.fromOffset(0, 0)
	pad.Size = UDim2.fromOffset(512, 512)
	pad.BackgroundColor3 = common.color.black
	pad.ClipsDescendants = true
	pad.ZIndex = 5
	pad.Parent = body
	makeCorner(pad, 14)
	makeStroke(pad, common.color.stroke, 2, 0.15)

	local chH = Instance.new('Frame')
	chH.Position = UDim2.new(0, 0, 0.5, 0)
	chH.Size = UDim2.new(1, 0, 0, 1)
	chH.BackgroundColor3 = Color3.fromRGB(38, 42, 52)
	chH.BorderSizePixel = 0
	chH.ZIndex = 5
	chH.Parent = pad

	local chV = Instance.new('Frame')
	chV.Position = UDim2.new(0.5, 0, 0, 0)
	chV.Size = UDim2.new(0, 1, 1, 0)
	chV.BackgroundColor3 = Color3.fromRGB(38, 42, 52)
	chV.BorderSizePixel = 0
	chV.ZIndex = 5
	chV.Parent = pad

	local guideRing = Instance.new('Frame')
	guideRing.AnchorPoint = Vector2.new(0.5, 0.5)
	guideRing.Position = UDim2.fromScale(0.5, 0.5)
	guideRing.Size = UDim2.fromScale(0.76, 0.76)
	guideRing.BackgroundTransparency = 1
	guideRing.ZIndex = 5
	guideRing.Parent = pad
	makeCorner(guideRing, 999)
	makeStroke(guideRing, Color3.fromRGB(38, 42, 52), 1.5, 0.4)

	local dotsLayer = Instance.new('Frame')
	dotsLayer.Size = UDim2.fromScale(1, 1)
	dotsLayer.BackgroundTransparency = 1
	dotsLayer.ZIndex = 7
	dotsLayer.Parent = pad

	local countLbl = Instance.new('TextLabel')
	countLbl.Position = UDim2.fromOffset(12, 10)
	countLbl.Size = UDim2.fromOffset(260, 20)
	countLbl.BackgroundTransparency = 1
	countLbl.FontFace = common.font.mono
	countLbl.TextColor3 = common.color.textDim
	countLbl.TextSize = 13
	countLbl.TextXAlignment = Enum.TextXAlignment.Left
	countLbl.ZIndex = 8
	countLbl.Parent = pad

	local hitBtn = Instance.new('TextButton')
	hitBtn.Size = UDim2.fromScale(1, 1)
	hitBtn.BackgroundTransparency = 1
	hitBtn.Text = ''
	hitBtn.AutoButtonColor = false
	hitBtn.ZIndex = 9
	hitBtn.Parent = pad

	local dotColor = opts.dotColor or common.color.accent

	local function renderDots()
		dotsLayer:ClearAllChildren()
		countLbl.Text = string.format('Points: %d / %d', #pts, maxPoints)
		for _, pt in ipairs(pts) do
			local d = Instance.new('Frame')
			d.AnchorPoint = Vector2.new(0.5, 0.5)
			d.Position = UDim2.fromScale(pt[1], pt[2])
			d.Size = UDim2.fromOffset(10, 10)
			d.BackgroundColor3 = dotColor
			d.BorderSizePixel = 0
			d.ZIndex = 7
			d.Parent = dotsLayer
			makeCorner(d, 5)
		end
	end
	renderDots()

	local function addPointAt(px, py)
		local absPos = pad.AbsolutePosition
		local absSize = pad.AbsoluteSize
		if absSize.X <= 10 or absSize.Y <= 10 then return end
		local rx = (px - absPos.X) / absSize.X
		local ry = (py - absPos.Y) / absSize.Y
		if rx < -0.02 or rx > 1.02 or ry < -0.02 or ry > 1.02 then return end
		local nx = math.clamp(rx, 0.02, 0.98)
		local ny = math.clamp(ry, 0.02, 0.98)
		local last = pts[#pts]
		if (not last or ((nx - last[1]) ^ 2 + (ny - last[2]) ^ 2) >= 0.0012) and #pts < maxPoints then
			table.insert(pts, {nx, ny})
			renderDots()
		end
	end

	hitBtn.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			table.insert(strokeHistory, #pts)
			drawing = true
			addPointAt(inp.Position.X, inp.Position.Y)
			if stopDrag then stopDrag() end
			stopDrag = common.startDragTracking(pad, function(x, y)
				if drawing then addPointAt(x, y) end
			end)
		end
	end)

	endConn = userInput.InputEnded:Connect(function(inp)
		if drawing and (inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch) then
			drawing = false
			if stopDrag then stopDrag(); stopDrag = nil end
		end
	end)

	local rightPanel = Instance.new('Frame')
	rightPanel.Position = UDim2.fromOffset(528, 0)
	rightPanel.Size = UDim2.new(1, -528, 0, 512)
	rightPanel.BackgroundColor3 = common.color.tile
	rightPanel.ZIndex = 5
	rightPanel.Parent = body
	makeCorner(rightPanel, 14)
	makeStroke(rightPanel, common.color.stroke, 1.5, 0.2)

	local rTitle = Instance.new('TextLabel')
	rTitle.Position = UDim2.fromOffset(18, 14)
	rTitle.Size = UDim2.new(1, -36, 0, 26)
	rTitle.BackgroundTransparency = 1
	rTitle.FontFace = common.font.bold
	rTitle.Text = 'Pre-Made Shapes'
	rTitle.TextColor3 = common.color.white
	rTitle.TextSize = 20
	rTitle.TextXAlignment = Enum.TextXAlignment.Left
	rTitle.ZIndex = 6
	rTitle.Parent = rightPanel

	local stampGrid = Instance.new('Frame')
	stampGrid.Position = UDim2.fromOffset(16, 52)
	stampGrid.Size = UDim2.new(1, -32, 0, 290)
	stampGrid.BackgroundTransparency = 1
	stampGrid.ZIndex = 6
	stampGrid.Parent = rightPanel
	local sgLayout = Instance.new('UIGridLayout')
	sgLayout.CellSize = UDim2.fromOffset(176, 56)
	sgLayout.CellPadding = UDim2.fromOffset(12, 12)
	sgLayout.SortOrder = Enum.SortOrder.LayoutOrder
	sgLayout.Parent = stampGrid

	local stamps = {
		{id = 'circle', label = 'Circle'},
		{id = 'oval', label = 'Oval'},
		{id = 'square', label = 'Square'},
		{id = 'triangle', label = 'Triangle'},
		{id = 'star', label = 'Star'},
		{id = 'heart', label = 'Heart'},
		{id = 'spiral', label = 'Spiral'},
		{id = 'grid', label = 'Grid 3x3'},
	}
	for i, st in ipairs(stamps) do
		local b = Instance.new('TextButton')
		b.LayoutOrder = i
		b.BackgroundColor3 = common.color.black
		b.AutoButtonColor = false
		b.FontFace = common.font.semiBold
		b.Text = st.label
		b.TextColor3 = common.color.white
		b.TextSize = 18
		b.ZIndex = 7
		b.Parent = stampGrid
		makeCorner(b, 12)
		makeStroke(b, common.color.stroke, 1.5, 0.25)
		b.MouseButton1Click:Connect(function()
			table.insert(strokeHistory, #pts)
			pts = buildStamp(st.id)
			renderDots()
		end)
	end

	local function makeUtilBtn(txt, x, y, w, bg, fg, fn)
		local b = Instance.new('TextButton')
		b.Position = UDim2.fromOffset(x, y)
		b.Size = UDim2.fromOffset(w, 48)
		b.BackgroundColor3 = bg
		b.AutoButtonColor = false
		b.FontFace = common.font.bold
		b.Text = txt
		b.TextColor3 = fg
		b.TextSize = 17
		b.ZIndex = 7
		b.Parent = rightPanel
		makeCorner(b, 12)
		makeStroke(b, common.color.stroke, 1.5, 0.2)
		b.MouseButton1Click:Connect(fn)
		return b
	end

	makeUtilBtn('Undo Stroke', 16, 374, 176, common.color.black, common.color.textSoft, function()
		local prevCount = table.remove(strokeHistory)
		if prevCount ~= nil then
			while #pts > prevCount do table.remove(pts) end
			renderDots()
		end
	end)
	makeUtilBtn('Clear Pad', 204, 374, 176, Color3.fromRGB(145, 34, 42), common.color.white, function()
		table.insert(strokeHistory, #pts)
		table.clear(pts)
		renderDots()
	end)

	local tipLbl = Instance.new('TextLabel')
	tipLbl.Position = UDim2.fromOffset(18, 438)
	tipLbl.Size = UDim2.new(1, -36, 0, 56)
	tipLbl.BackgroundTransparency = 1
	tipLbl.FontFace = common.font.regular
	tipLbl.Text = 'Tip: Tap any pre-made shape above or drag directly on the pad. Click the green checkmark to save.'
	tipLbl.TextColor3 = common.color.textDim
	tipLbl.TextSize = 15
	tipLbl.TextWrapped = true
	tipLbl.TextXAlignment = Enum.TextXAlignment.Left
	tipLbl.ZIndex = 6
	tipLbl.Parent = rightPanel
end

local function captureSelectedModelNames(fixtureKind)
	local out, seen = {}, {}
	if shared.selections and #shared.selections > 0 and fixtureEngine then
		local resolved = fixtureEngine.resolveSelections(shared.selections, false)
		for _, u in ipairs(resolved) do
			local uCat = (u.modDef and u.modDef.category) or (fixtureEngine.getFixtureCategory and fixtureEngine.getFixtureCategory(u.fixture)) or 'main'
			if (u.fixture == fixtureKind or uCat == fixtureKind) and u.model then
				local key = u.groupKey or u.model.Name
				if not seen[key] then
					seen[key] = true
					table.insert(out, key)
				end
			end
		end
	end
	return out
end

function pickers.openPyroSlotPicker(modalHost, existingSlot, onSave)
	local pyroCatMod = shared.blurRoot and shared.blurRoot:FindFirstChild('Core') and shared.blurRoot.Core:FindFirstChild('PyroCatalog')
	local pyroCat = pyroCatMod and require(pyroCatMod) or nil
	local presets = pyroCat and pyroCat.pyroPresets or {}

	local curSelTargets = captureSelectedModelNames('pyro')
	local draft = {
		name = existingSlot and existingSlot.name or '',
		presetId = existingSlot and existingSlot.presetId or (presets[1] and presets[1].id or 'cold_spark'),
		mode = existingSlot and existingSlot.mode or 'on',
		height = existingSlot and tonumber(existingSlot.height) or 1.0,
		duration = existingSlot and tonumber(existingSlot.duration) or 1.0,
		color = existingSlot and existingSlot.color and common.deepCopy(existingSlot.color) or nil,
		targets = existingSlot and existingSlot.targets and common.deepCopy(existingSlot.targets) or (#curSelTargets > 0 and curSelTargets or nil),
	}

	local activeCat = 'All'
	local cats = {'All', 'Flames', 'Cryo & Atmosphere', 'Sparks & Confetti', 'Mines & Comets'}
	local savedPyroScrollY = 0

	local function openSelf(noAnim)
		local modal = modalHost:openCustom({
			title = existingSlot and 'edit pyro slot' or 'new pyro slot',
			subtitle = 'choose trigger mode, effect type & target pyro units',
			width = 980,
			height = 680,
			noAnim = noAnim,
			helpKey = 'pyro',
			actions = {
				{kind = 'close'},
				{
					kind = 'accept',
					tooltip = 'save pyro slot',
					onClick = function()
						local pr = pyroCat and pyroCat.getPyroById(draft.presetId) or nil
						local modeTag = draft.mode:upper()
						local autoName = pr and (`{pr.name} ({modeTag})`) or (`Pyro ({modeTag})`)
						local finalName = (#draft.name:gsub('%s+', '') > 0) and draft.name or autoName
						modalHost:closeTop()
						if onSave then
							onSave(finalName, {
								name = finalName,
								presetId = draft.presetId,
								mode = draft.mode,
								height = draft.height,
								duration = draft.duration,
								color = draft.color,
								targets = draft.targets,
							})
						end
					end,
				},
			},
		})
		local body = modal.body

		local topBar = Instance.new('Frame')
		topBar.Size = UDim2.new(1, 0, 0, 56)
		topBar.BackgroundColor3 = common.color.tile
		topBar.ZIndex = 5
		topBar.Parent = body
		makeCorner(topBar, 12)
		makeStroke(topBar, common.color.stroke, 1.5, 0.2)

		local modes = {
			{id = 'on', label = 'ON'},
			{id = 'hold', label = 'HOLD'},
			{id = 'rand', label = 'RANDOM'},
			{id = 'pulse', label = 'PULSE'},
		}
		for i, m in ipairs(modes) do
			local active = (draft.mode == m.id)
			local mb = Instance.new('TextButton')
			mb.Position = UDim2.fromOffset(10 + (i - 1) * 116, 10)
			mb.Size = UDim2.fromOffset(108, 36)
			mb.BackgroundColor3 = active and common.color.accent or common.color.black
			mb.AutoButtonColor = false
			mb.FontFace = common.font.bold
			mb.Text = m.label
			mb.TextColor3 = active and common.color.black or common.color.white
			mb.TextSize = 14
			mb.ZIndex = 6
			mb.Parent = topBar
			makeCorner(mb, 9)
			mb.MouseButton1Click:Connect(function()
				draft.mode = m.id
				modalHost:closeTop(true)
				openSelf(true)
			end)
		end

		local function makeTopBtn(txt, x, w, bg, fg, fn)
			local b = Instance.new('TextButton')
			b.Position = UDim2.fromOffset(x, 10)
			b.Size = UDim2.fromOffset(w, 36)
			b.BackgroundColor3 = bg
			b.AutoButtonColor = false
			b.FontFace = common.font.semiBold
			b.Text = txt
			b.TextColor3 = fg
			b.TextSize = 14
			b.ZIndex = 6
			b.Parent = topBar
			makeCorner(b, 9)
			makeStroke(b, common.color.stroke, 1.5, 0.25)
			b.MouseButton1Click:Connect(fn)
		end

		makeTopBtn(string.format('Power: %.1fx', draft.height), 482, 118, common.color.black, common.color.white, function()
			draft.height = (draft.height >= 2.25) and 0.5 or (draft.height + 0.25)
			modalHost:closeTop(true); openSelf(true)
		end)
		makeTopBtn(draft.color and 'Tint: Custom' or 'Tint: Natural', 608, 126, draft.color and Color3.fromRGB(draft.color[1], draft.color[2], draft.color[3]) or common.color.black, draft.color and common.color.black or common.color.white, function()
			if draft.color then
				draft.color = nil
				modalHost:closeTop(true); openSelf(true)
			else
				modalHost:openColorPicker('pyro tint color', {55, 90, 100}, function(hsv)
					local c = common.hsvToColor3(hsv)
					draft.color = {math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255)}
					modalHost:closeTop(true); openSelf(true)
				end)
			end
		end)
		local targetTxt = 'Target: Auto'
		if draft.targets and #draft.targets > 0 then
			targetTxt = (#draft.targets == 1) and (`Target: {draft.targets[1]}`) or (`Units: {#draft.targets} Locked`)
		end
		makeTopBtn(targetTxt, 742, 174, common.color.black, common.color.accent, function()
			local menuItems = {
				{
					label = 'Auto (Match / Live Sel)',
					onClick = function()
						draft.targets = nil
						modalHost:closeTop(true); openSelf(true)
					end,
				},
			}
			local curSel = captureSelectedModelNames('pyro')
			if #curSel > 0 then
				table.insert(menuItems, {
					label = `Lock Current Selection ({#curSel})`,
					onClick = function()
						draft.targets = curSel
						modalHost:closeTop(true); openSelf(true)
					end,
				})
			end
			local pGroups = (fixtureEngine and fixtureEngine.getPyroGroups) and fixtureEngine.getPyroGroups() or {}
			for _, gInfo in ipairs(pGroups) do
				table.insert(menuItems, {
					label = `Group: {gInfo.name} ({gInfo.count})`,
					onClick = function()
						draft.targets = {gInfo.name}
						modalHost:closeTop(true); openSelf(true)
					end,
				})
			end
			modalHost:openMenu('target pyro units', nil, menuItems)
		end)

		local catBar = Instance.new('Frame')
		catBar.Position = UDim2.fromOffset(0, 62)
		catBar.Size = UDim2.new(1, 0, 0, 36)
		catBar.BackgroundTransparency = 1
		catBar.ZIndex = 5
		catBar.Parent = body
		local catLayout = Instance.new('UIListLayout')
		catLayout.FillDirection = Enum.FillDirection.Horizontal
		catLayout.Padding = UDim.new(0, 8)
		catLayout.SortOrder = Enum.SortOrder.LayoutOrder
		catLayout.Parent = catBar
		for cIdx, cName in ipairs(cats) do
			local on = (activeCat == cName)
			local cb = Instance.new('TextButton')
			cb.LayoutOrder = cIdx
			cb.Size = UDim2.fromOffset(cName == 'All' and 74 or 168, 34)
			cb.BackgroundColor3 = on and common.color.white or common.color.tile
			cb.AutoButtonColor = false
			cb.FontFace = common.font.semiBold
			cb.Text = cName
			cb.TextColor3 = on and common.color.black or common.color.textDim
			cb.TextSize = 14
			cb.ZIndex = 6
			cb.Parent = catBar
			makeCorner(cb, 9)
			cb.MouseButton1Click:Connect(function()
				activeCat = cName
				savedPyroScrollY = 0
				modalHost:closeTop(true)
				openSelf(true)
			end)
		end

		local scroll = Instance.new('ScrollingFrame')
		scroll.Position = UDim2.fromOffset(0, 106)
		scroll.Size = UDim2.new(1, 0, 1, -106)
		scroll.BackgroundTransparency = 1
		scroll.BorderSizePixel = 0
		scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		scroll.CanvasSize = UDim2.fromOffset(0, 0)
		scroll.ScrollBarThickness = 6
		scroll.ScrollBarImageColor3 = common.color.scroll
		scroll.ZIndex = 5
		scroll.Parent = body
		scroll:GetPropertyChangedSignal('CanvasPosition'):Connect(function()
			savedPyroScrollY = scroll.CanvasPosition.Y
		end)
		if savedPyroScrollY > 0 then
			local targetY = savedPyroScrollY
			task.defer(function()
				if scroll and scroll.Parent then
					scroll.CanvasPosition = Vector2.new(0, targetY)
				end
			end)
		end

		local grid = Instance.new('UIGridLayout')
		grid.CellSize = UDim2.fromOffset(298, 118)
		grid.CellPadding = UDim2.fromOffset(14, 14)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = scroll

		for i, pr in ipairs(presets) do
			if activeCat == 'All' or pr.category == activeCat then
			local selected = (draft.presetId == pr.id)
			local card = Instance.new('TextButton')
			card.LayoutOrder = i
			card.BackgroundColor3 = selected and common.color.tileHover or common.color.tile
			card.AutoButtonColor = false
			card.Text = ''
			card.ZIndex = 6
			card.Parent = scroll
			makeCorner(card, 14)
			makeStroke(card, selected and common.color.accent or common.color.stroke, selected and 2.5 or 1.5, selected and 0 or 0.25)

			local lc = pr.lightColor or {255, 160, 60}
			local strip = Instance.new('Frame')
			strip.Position = UDim2.fromOffset(12, 14)
			strip.Size = UDim2.fromOffset(6, 90)
			strip.BackgroundColor3 = Color3.fromRGB(lc[1], lc[2], lc[3])
			strip.BorderSizePixel = 0
			strip.ZIndex = 7
			strip.Parent = card
			makeCorner(strip, 3)

			local title = Instance.new('TextLabel')
			title.Position = UDim2.fromOffset(28, 16)
			title.Size = UDim2.new(1, -38, 0, 30)
			title.BackgroundTransparency = 1
			title.FontFace = common.font.bold
			title.Text = pr.name
			title.TextColor3 = common.color.white
			title.TextSize = 20
			title.TextXAlignment = Enum.TextXAlignment.Left
			title.ZIndex = 7
			title.Parent = card

			local sub = Instance.new('TextLabel')
			sub.Position = UDim2.fromOffset(28, 48)
			sub.Size = UDim2.new(1, -38, 0, 24)
			sub.BackgroundTransparency = 1
			sub.FontFace = common.font.regular
			sub.Text = `{pr.category or 'FX'}  •  {pr.tintable and 'Tintable' or 'Natural'}`
			sub.TextColor3 = common.color.textDim
			sub.TextSize = 15
			sub.TextXAlignment = Enum.TextXAlignment.Left
			sub.ZIndex = 7
			sub.Parent = card

			local testBtn = Instance.new('TextButton')
			testBtn.Position = UDim2.fromOffset(28, 78)
			testBtn.Size = UDim2.fromOffset(110, 28)
			testBtn.BackgroundColor3 = common.color.black
			testBtn.AutoButtonColor = false
			testBtn.FontFace = common.font.semiBold
			testBtn.Text = 'Test Pulse'
			testBtn.TextColor3 = common.color.accent
			testBtn.TextSize = 13
			testBtn.ZIndex = 8
			testBtn.Parent = card
			makeCorner(testBtn, 8)
			testBtn.MouseButton1Click:Connect(function()
				shared.sendAddonAction('pyro', {
					op = 'pulse',
					channelKey = 'preview_' .. pr.id,
					presetId = pr.id,
					duration = 1.0,
					height = draft.height,
					color = draft.color,
					targets = draft.targets,
				})
			end)

			card.MouseButton1Click:Connect(function()
				draft.presetId = pr.id
				modalHost:closeTop(true)
				openSelf(true)
			end)
			end
		end
	end

	openSelf(false)
end

function pickers.openFireworkSlotPicker(modalHost, existingSlot, onSave)
	local pyroCatMod = shared.blurRoot and shared.blurRoot:FindFirstChild('Core') and shared.blurRoot.Core:FindFirstChild('PyroCatalog')
	local pyroCat = pyroCatMod and require(pyroCatMod) or nil
	local presets = pyroCat and pyroCat.fireworkPresets or {}
	local omegaEffects = (pyroCat and pyroCat.getOmegaEffects) and pyroCat.getOmegaEffects(shared.blurRoot) or {}
	local activeFilter = (existingSlot and existingSlot.engine == 'omega') and (tostring(existingSlot.omegaEffect or ''):match('^([^/]+)/') or 'Aerial') or 'Blur'
	local savedFwScrollY = 0

	local curSelTargets = captureSelectedModelNames('fireworks')
	local def = presets[1] or {id = 'gold_willow', name = 'Gold Willow', shape = 'sphere', altitude = 85, speed = 78, spread = 48, stars = 44, gravity = 32, life = 2.4, color = {255, 210, 90}, color2 = {255, 130, 40}}
	local draft = {
		name = existingSlot and existingSlot.name or '',
		engine = existingSlot and existingSlot.engine or 'blur',
		omegaEffect = existingSlot and existingSlot.omegaEffect or nil,
		omegaFrom = existingSlot and existingSlot.omegaFrom or '1',
		omegaTo = existingSlot and existingSlot.omegaTo or '6',
		omegaCount = existingSlot and tonumber(existingSlot.omegaCount) or 6,
		omegaInterval = existingSlot and tonumber(existingSlot.omegaInterval) or 0.12,
		omegaStartRot = existingSlot and tonumber(existingSlot.omegaStartRot) or -25,
		omegaEndRot = existingSlot and tonumber(existingSlot.omegaEndRot) or 25,
		omegaSequence = existingSlot and tonumber(existingSlot.omegaSequence) or 0,
		presetId = existingSlot and existingSlot.presetId or def.id,
		shape = existingSlot and existingSlot.shape or def.shape,
		altitude = existingSlot and tonumber(existingSlot.altitude) or def.altitude,
		speed = existingSlot and tonumber(existingSlot.speed) or def.speed,
		spread = existingSlot and tonumber(existingSlot.spread) or def.spread,
		stars = existingSlot and tonumber(existingSlot.stars) or def.stars,
		gravity = existingSlot and tonumber(existingSlot.gravity) or def.gravity,
		life = existingSlot and tonumber(existingSlot.life) or def.life,
		color = existingSlot and existingSlot.color and common.deepCopy(existingSlot.color) or common.deepCopy(def.color),
		color2 = existingSlot and existingSlot.color2 and common.deepCopy(existingSlot.color2) or common.deepCopy(def.color2),
		rainbow = existingSlot and existingSlot.rainbow == true or false,
		crackle = existingSlot and existingSlot.crackle == true or false,
		customPoints = existingSlot and existingSlot.customPoints and common.deepCopy(existingSlot.customPoints) or nil,
		targets = existingSlot and existingSlot.targets and common.deepCopy(existingSlot.targets) or (#curSelTargets > 0 and curSelTargets or nil),
	}

	local function openSelf(noAnim)
		local modal = modalHost:openCustom({
			title = existingSlot and 'edit firework slot' or 'new firework slot',
			subtitle = 'pick a shell preset, customize physics, or draw a custom shape',
			width = 1040,
			height = 710,
			noAnim = noAnim,
			helpKey = 'pyro',
			actions = {
				{kind = 'close'},
				{
					kind = 'play',
					tooltip = 'test launch',
					onClick = function()
						shared.sendAddonAction('firework', {
							engine = draft.engine,
							omegaEffect = draft.omegaEffect,
							omegaFrom = draft.omegaFrom,
							omegaTo = draft.omegaTo,
							omegaCount = draft.omegaCount,
							omegaInterval = draft.omegaInterval,
							omegaStartRot = draft.omegaStartRot,
							omegaEndRot = draft.omegaEndRot,
							omegaSequence = draft.omegaSequence,
							presetId = draft.presetId,
							shape = draft.shape,
							altitude = draft.altitude,
							speed = draft.speed,
							spread = draft.spread,
							stars = draft.stars,
							gravity = draft.gravity,
							life = draft.life,
							color = draft.color,
							color2 = draft.color2,
							rainbow = draft.rainbow,
							crackle = draft.crackle,
							customPoints = draft.customPoints,
							targets = draft.targets,
						})
					end,
				},
				{
					kind = 'accept',
					tooltip = 'save firework slot',
					onClick = function()
						local finalName = (#draft.name:gsub('%s+', '') > 0) and draft.name or (draft.customPoints and 'Custom Shell' or (draft.shape:sub(1, 1):upper() .. draft.shape:sub(2) .. ' Shell'))
						modalHost:closeTop()
						if onSave then onSave(finalName, common.deepCopy(draft)) end
					end,
				},
			},
		})
		local body = modal.body

		local filterTabs = {
			{id = 'Blur', label = 'Blur Shells'},
			{id = 'Aerial', label = 'Omega Aerial'},
			{id = 'Comet', label = 'Omega Comet'},
			{id = 'Mine', label = 'Omega Mine'},
		}
		for fi, ft in ipairs(filterTabs) do
			local isAct = (activeFilter == ft.id)
			local fb = Instance.new('TextButton')
			fb.Position = UDim2.fromOffset((fi - 1) * 144, 0)
			fb.Size = UDim2.fromOffset(138, 30)
			fb.BackgroundColor3 = isAct and common.color.tileHover or common.color.tile
			fb.AutoButtonColor = false
			fb.FontFace = common.font.semiBold
			fb.Text = ft.label
			fb.TextColor3 = isAct and common.color.white or common.color.textDim
			fb.TextSize = 13
			fb.ZIndex = 7
			fb.Parent = body
			makeCorner(fb, 8)
			makeStroke(fb, isAct and common.color.white or common.color.stroke, 1.5, isAct and 0 or 0.35)
			fb.MouseButton1Click:Connect(function()
				activeFilter = ft.id
				savedFwScrollY = 0
				modalHost:closeTop(true); openSelf(true)
			end)
		end

		local leftScroll = Instance.new('ScrollingFrame')
		leftScroll.Position = UDim2.fromOffset(0, 38)
		leftScroll.Size = UDim2.fromOffset(580, 522)
		leftScroll.BackgroundTransparency = 1
		leftScroll.BorderSizePixel = 0
		leftScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		leftScroll.CanvasSize = UDim2.fromOffset(0, 0)
		leftScroll.ScrollBarThickness = 5
		leftScroll.ScrollBarImageColor3 = common.color.scroll
		leftScroll.ZIndex = 5
		leftScroll.Parent = body
		leftScroll:GetPropertyChangedSignal('CanvasPosition'):Connect(function()
			savedFwScrollY = leftScroll.CanvasPosition.Y
		end)
		if savedFwScrollY > 0 then
			local targetY = savedFwScrollY
			task.defer(function()
				if leftScroll and leftScroll.Parent then
					leftScroll.CanvasPosition = Vector2.new(0, targetY)
				end
			end)
		end

		local grid = Instance.new('UIGridLayout')
		grid.CellSize = UDim2.fromOffset(182, 102)
		grid.CellPadding = UDim2.fromOffset(10, 10)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = leftScroll

		if activeFilter == 'Blur' then
			for i, fw in ipairs(presets) do
				local selected = (draft.engine ~= 'omega' and draft.customPoints == nil and draft.presetId == fw.id)
				local card = Instance.new('TextButton')
				card.LayoutOrder = i
				card.BackgroundColor3 = selected and common.color.tileHover or common.color.tile
				card.AutoButtonColor = false
				card.Text = ''
				card.ZIndex = 6
				card.Parent = leftScroll
				makeCorner(card, 12)
				makeStroke(card, selected and common.color.accent or common.color.stroke, selected and 2.5 or 1.5, selected and 0 or 0.25)

				local dot = Instance.new('Frame')
				dot.Position = UDim2.fromOffset(12, 12)
				dot.Size = UDim2.fromOffset(14, 14)
				dot.BackgroundColor3 = Color3.fromRGB(fw.color[1], fw.color[2], fw.color[3])
				dot.BorderSizePixel = 0
				dot.ZIndex = 7
				dot.Parent = card
				makeCorner(dot, 7)

				local lbl = Instance.new('TextLabel')
				lbl.Position = UDim2.fromOffset(32, 10)
				lbl.Size = UDim2.new(1, -40, 0, 44)
				lbl.BackgroundTransparency = 1
				lbl.FontFace = common.font.bold
				lbl.Text = fw.name
				lbl.TextColor3 = common.color.white
				lbl.TextSize = 15
				lbl.TextWrapped = true
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextYAlignment = Enum.TextYAlignment.Top
				lbl.ZIndex = 7
				lbl.Parent = card

				local sub = Instance.new('TextLabel')
				sub.Position = UDim2.fromOffset(12, 68)
				sub.Size = UDim2.new(1, -24, 0, 22)
				sub.BackgroundTransparency = 1
				sub.FontFace = common.font.mono
				sub.Text = `{fw.shape} • {fw.altitude}m`
				sub.TextColor3 = common.color.textDim
				sub.TextSize = 12
				sub.TextXAlignment = Enum.TextXAlignment.Left
				sub.ZIndex = 7
				sub.Parent = card

				card.MouseButton1Click:Connect(function()
					draft.engine = 'blur'
					draft.omegaEffect = nil
					draft.presetId = fw.id
					draft.name = fw.name
					draft.shape = fw.shape
					draft.altitude = fw.altitude
					draft.speed = fw.speed
					draft.spread = fw.spread
					draft.stars = fw.stars
					draft.gravity = fw.gravity
					draft.life = fw.life
					draft.color = common.deepCopy(fw.color)
					draft.color2 = common.deepCopy(fw.color2)
					draft.rainbow = fw.rainbow == true
					draft.crackle = fw.crackle == true
					draft.customPoints = nil
					modalHost:closeTop(true); openSelf(true)
				end)
			end
		else
			local idx = 0
			for _, oe in ipairs(omegaEffects) do
				if oe.category == activeFilter then
					idx += 1
					local selected = (draft.engine == 'omega' and draft.omegaEffect == oe.id)
					local card = Instance.new('TextButton')
					card.LayoutOrder = idx
					card.BackgroundColor3 = selected and common.color.tileHover or common.color.tile
					card.AutoButtonColor = false
					card.Text = ''
					card.ZIndex = 6
					card.Parent = leftScroll
					makeCorner(card, 12)
					makeStroke(card, selected and common.color.white or common.color.stroke, selected and 2.5 or 1.5, selected and 0 or 0.25)

					local lbl = Instance.new('TextLabel')
					lbl.Position = UDim2.fromOffset(12, 10)
					lbl.Size = UDim2.new(1, -24, 0, 54)
					lbl.BackgroundTransparency = 1
					lbl.FontFace = common.font.bold
					lbl.Text = oe.name
					lbl.TextColor3 = common.color.white
					lbl.TextSize = 14
					lbl.TextWrapped = true
					lbl.TextXAlignment = Enum.TextXAlignment.Left
					lbl.TextYAlignment = Enum.TextYAlignment.Top
					lbl.ZIndex = 7
					lbl.Parent = card

					local sub = Instance.new('TextLabel')
					sub.Position = UDim2.fromOffset(12, 70)
					sub.Size = UDim2.new(1, -24, 0, 20)
					sub.BackgroundTransparency = 1
					sub.FontFace = common.font.mono
					sub.Text = 'Omega ' .. oe.category
					sub.TextColor3 = common.color.textDim
					sub.TextSize = 11
					sub.TextXAlignment = Enum.TextXAlignment.Left
					sub.ZIndex = 7
					sub.Parent = card

					card.MouseButton1Click:Connect(function()
						draft.engine = 'omega'
						draft.omegaEffect = oe.id
						draft.name = oe.name
						draft.customPoints = nil
						modalHost:closeTop(true); openSelf(true)
					end)
				end
			end
		end

		if activeFilter == 'Blur' then
			local drawCard = Instance.new('TextButton')
			drawCard.LayoutOrder = #presets + 1
			drawCard.BackgroundColor3 = draft.customPoints and Color3.fromRGB(36, 56, 46) or common.color.black
			drawCard.AutoButtonColor = false
			drawCard.FontFace = common.font.bold
			drawCard.Text = draft.customPoints and (`Edit Drawn ({#draft.customPoints} pts)`) or '+ Custom Draw'
			drawCard.TextColor3 = common.color.accent
			drawCard.TextSize = 17
			drawCard.TextWrapped = true
			drawCard.ZIndex = 6
			drawCard.Parent = leftScroll
			makeCorner(drawCard, 12)
			makeStroke(drawCard, common.color.accent, 2, 0.2)
			drawCard.MouseButton1Click:Connect(function()
				pickers.openShapeDrawer(modalHost, {
					title = 'draw custom firework shape',
					subtitle = 'draw any path or stamp a shape - bursts in 3D over the stage',
					initialPoints = draft.customPoints,
					dotColor = Color3.fromRGB(draft.color[1], draft.color[2], draft.color[3]),
					onAccept = function(drawnPts)
						draft.engine = 'blur'
						draft.omegaEffect = nil
						draft.customPoints = drawnPts
						draft.shape = 'custom'
						if #draft.name == 0 then draft.name = 'Custom Firework' end
						modalHost:closeTop(true); openSelf(true)
					end,
				})
			end)
		end

		local rightBox = Instance.new('Frame')
		rightBox.Position = UDim2.fromOffset(596, 0)
		rightBox.Size = UDim2.new(1, -596, 0, 560)
		rightBox.BackgroundColor3 = common.color.tile
		rightBox.ZIndex = 5
		rightBox.Parent = body
		makeCorner(rightBox, 14)
		makeStroke(rightBox, common.color.stroke, 1.5, 0.2)

		local rScroll = Instance.new('ScrollingFrame')
		rScroll.Position = UDim2.fromOffset(12, 12)
		rScroll.Size = UDim2.new(1, -24, 1, -24)
		rScroll.BackgroundTransparency = 1
		rScroll.BorderSizePixel = 0
		rScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		rScroll.CanvasSize = UDim2.fromOffset(0, 0)
		rScroll.ScrollBarThickness = 4
		rScroll.ZIndex = 6
		rScroll.Parent = rightBox
		local rl = Instance.new('UIListLayout')
		rl.Padding = UDim.new(0, 8)
		rl.SortOrder = Enum.SortOrder.LayoutOrder
		rl.Parent = rScroll

		local function addParamRow(order, label, valText, fn)
			local row = Instance.new('TextButton')
			row.LayoutOrder = order
			row.Size = UDim2.new(1, -6, 0, 44)
			row.BackgroundColor3 = common.color.black
			row.AutoButtonColor = false
			row.Text = ''
			row.ZIndex = 7
			row.Parent = rScroll
			makeCorner(row, 10)
			makeStroke(row, common.color.strokeDim, 1, 0.3)

			local l = Instance.new('TextLabel')
			l.Position = UDim2.fromOffset(14, 0)
			l.Size = UDim2.new(0.55, -14, 1, 0)
			l.BackgroundTransparency = 1
			l.FontFace = common.font.semiBold
			l.Text = label
			l.TextColor3 = common.color.textDim
			l.TextSize = 15
			l.TextXAlignment = Enum.TextXAlignment.Left
			l.ZIndex = 8
			l.Parent = row

			local v = Instance.new('TextLabel')
			v.Position = UDim2.new(0.55, 0, 0, 0)
			v.Size = UDim2.new(0.45, -14, 1, 0)
			v.BackgroundTransparency = 1
			v.FontFace = common.font.bold
			v.Text = tostring(valText)
			v.TextColor3 = common.color.white
			v.TextSize = 15
			v.TextXAlignment = Enum.TextXAlignment.Right
			v.ZIndex = 8
			v.Parent = row

			row.MouseButton1Click:Connect(fn)
		end

		local shapes = {'sphere', 'ring', 'double_ring', 'heart', 'star', 'spiral', 'palm', 'circle', 'oval', 'square', 'triangle'}
		addParamRow(1, 'Name', (#draft.name > 0) and draft.name or 'Auto', function()
			modalHost:openTextInput({title = 'firework name', initial = draft.name, onAccept = function(t) draft.name = t; modalHost:closeTop(true); openSelf(true) end})
		end)

		local rig = shared.rig or (shared.kitFolder and shared.kitFolder:FindFirstChild('Rig'))
		local fwFolder = rig and rig:FindFirstChild('fireworks')
		local maxPads = math.max(1, fwFolder and #fwFolder:GetChildren() or 6)
		local seqDefs = (pyroCat and pyroCat.omegaSequences) or {
			{id = 0, name = 'Left to Right'},
			{id = 1, name = 'Right to Left'},
			{id = 2, name = 'Outwards In'},
			{id = 3, name = 'Shifted Out-In'},
			{id = 4, name = 'Center Out'},
			{id = 5, name = 'Shifted Center-Out'},
			{id = 6, name = 'Odd First'},
			{id = 7, name = 'Even First'},
			{id = 8, name = 'Random'},
		}
		local seqName = 'Left to Right'
		local seqNames = {}
		for _, sd in ipairs(seqDefs) do
			table.insert(seqNames, sd.name)
			if sd.id == (tonumber(draft.omegaSequence) or 0) then seqName = sd.name end
		end

		local function addOmegaLaunchRows(startOrd)
			addParamRow(startOrd, 'From Pad', `Pad {draft.omegaFrom or '1'}`, function()
				modalHost:openSlider({
					title = 'from launcher pad', min = 1, max = maxPads, initial = tonumber(draft.omegaFrom) or 1, integer = true,
					onAccept = function(v) draft.omegaFrom = tostring(math.clamp(math.round(v), 1, maxPads)); modalHost:closeTop(true); openSelf(true) end,
				})
			end)
			addParamRow(startOrd + 1, 'To Pad', `Pad {draft.omegaTo or tostring(maxPads)}`, function()
				modalHost:openSlider({
					title = 'to launcher pad', min = 1, max = maxPads, initial = tonumber(draft.omegaTo) or maxPads, integer = true,
					onAccept = function(v) draft.omegaTo = tostring(math.clamp(math.round(v), 1, maxPads)); modalHost:closeTop(true); openSelf(true) end,
				})
			end)
			addParamRow(startOrd + 2, 'Sequence Mode', seqName, function()
				modalHost:openGridPicker({
					title = 'sequence mode', items = seqNames, selected = seqName, cols = 3, fillRows = 3, confirm = true,
					onSelect = function(picked)
						for _, sd in ipairs(seqDefs) do
							if sd.name == picked then draft.omegaSequence = sd.id; break end
						end
						modalHost:closeTop(true); openSelf(true)
					end,
				})
			end)
			addParamRow(startOrd + 3, 'Shell Count', `{draft.omegaCount or 6} shells`, function()
				modalHost:openSlider({
					title = 'shell count', min = 1, max = 60, initial = tonumber(draft.omegaCount) or 6, integer = true,
					onAccept = function(v) draft.omegaCount = math.clamp(math.round(v), 1, 60); modalHost:closeTop(true); openSelf(true) end,
				})
			end)
			addParamRow(startOrd + 4, 'Shot Interval', string.format('%.2fs', tonumber(draft.omegaInterval) or 0.12), function()
				modalHost:openSlider({
					title = 'shot interval (seconds)', min = 0, max = 2, initial = tonumber(draft.omegaInterval) or 0.12, integer = false,
					format = function(v) return string.format('%.2fs', v) end,
					onAccept = function(v) draft.omegaInterval = math.clamp(v, 0, 2); modalHost:closeTop(true); openSelf(true) end,
				})
			end)
			addParamRow(startOrd + 5, 'Start Fan Angle', `{math.round(tonumber(draft.omegaStartRot) or -25)}°`, function()
				modalHost:openSlider({
					title = 'start fan angle (deg)', min = -60, max = 60, initial = tonumber(draft.omegaStartRot) or -25, integer = true,
					onAccept = function(v) draft.omegaStartRot = math.clamp(math.round(v), -60, 60); modalHost:closeTop(true); openSelf(true) end,
				})
			end)
			addParamRow(startOrd + 6, 'End Fan Angle', `{math.round(tonumber(draft.omegaEndRot) or 25)}°`, function()
				modalHost:openSlider({
					title = 'end fan angle (deg)', min = -60, max = 60, initial = tonumber(draft.omegaEndRot) or 25, integer = true,
					onAccept = function(v) draft.omegaEndRot = math.clamp(math.round(v), -60, 60); modalHost:closeTop(true); openSelf(true) end,
				})
			end)
		end

		if draft.engine == 'omega' then
			addParamRow(2, 'Omega Effect', tostring(draft.omegaEffect or 'Select on left'), function() end)
			addOmegaLaunchRows(3)
		else
			addParamRow(2, 'Burst Shape', draft.customPoints and (`Custom ({#draft.customPoints} pts)`) or draft.shape, function()
				modalHost:openGridPicker({
					title = 'burst shape', items = shapes, selected = draft.shape, cols = 3, fillRows = 4, confirm = true,
					onSelect = function(s) draft.shape = s; draft.customPoints = nil; modalHost:closeTop(true); openSelf(true) end,
				})
			end)
			addParamRow(3, 'Launch Altitude', `{draft.altitude} studs`, function()
				modalHost:openSlider({title = 'launch altitude', min = 25, max = 180, initial = draft.altitude, integer = true, onAccept = function(v) draft.altitude = v; modalHost:closeTop(true); openSelf(true) end})
			end)
			addParamRow(4, 'Burst Spread', `{draft.spread}`, function()
				modalHost:openSlider({title = 'burst spread', min = 15, max = 100, initial = draft.spread, integer = true, onAccept = function(v) draft.spread = v; modalHost:closeTop(true); openSelf(true) end})
			end)
			addParamRow(5, 'Star Density', `{draft.stars} stars`, function()
				modalHost:openSlider({title = 'star count', min = 12, max = 90, initial = draft.stars, integer = true, onAccept = function(v) draft.stars = v; modalHost:closeTop(true); openSelf(true) end})
			end)
			addParamRow(6, 'Gravity / Droop', `{draft.gravity}`, function()
				modalHost:openSlider({title = 'gravity / droop', min = 2, max = 65, initial = draft.gravity, integer = true, onAccept = function(v) draft.gravity = v; modalHost:closeTop(true); openSelf(true) end})
			end)
			addParamRow(7, 'Primary Color', `RGB({draft.color[1]},{draft.color[2]},{draft.color[3]})`, function()
				modalHost:openColorPicker('primary star color', common.color3ToHsv100(Color3.fromRGB(draft.color[1], draft.color[2], draft.color[3])), function(hsv)
					local c = common.hsvToColor3(hsv)
					draft.color = {math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255)}
					modalHost:closeTop(true); openSelf(true)
				end)
			end)
			addParamRow(8, 'Secondary Color', `RGB({draft.color2[1]},{draft.color2[2]},{draft.color2[3]})`, function()
				modalHost:openColorPicker('secondary star color', common.color3ToHsv100(Color3.fromRGB(draft.color2[1], draft.color2[2], draft.color2[3])), function(hsv)
					local c = common.hsvToColor3(hsv)
					draft.color2 = {math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255)}
					modalHost:closeTop(true); openSelf(true)
				end)
			end)
			addParamRow(9, 'Rainbow Mode', draft.rainbow and 'ON' or 'OFF', function()
				draft.rainbow = not draft.rainbow; modalHost:closeTop(true); openSelf(true)
			end)
			addParamRow(10, 'End Crackle', draft.crackle and 'ON' or 'OFF', function()
				draft.crackle = not draft.crackle; modalHost:closeTop(true); openSelf(true)
			end)

			addOmegaLaunchRows(11)
			addParamRow(18, 'Target Mortars', (draft.targets and #draft.targets > 0) and (`{#draft.targets} Locked`) or 'Use Pads (From..To)', function()
				if draft.targets and #draft.targets > 0 then
					draft.targets = nil
				else
					local s = captureSelectedModelNames('fireworks')
					draft.targets = (#s > 0) and s or nil
				end
				modalHost:closeTop(true); openSelf(true)
			end)
		end
	end

	openSelf(false)
end

function pickers.openGoboSlotPicker(modalHost, existingSlot, onSave)
	local items = {}
	local maxG = (common.goboPresets and #common.goboPresets) or 15
	for g = 0, maxG do
		local gp = common.goboPresets and common.goboPresets[g]
		table.insert(items, {
			kind = 'ring',
			gobo = g,
			name = (gp and gp.name) or (g == 0 and 'Open' or `Gobo {g}`),
			rings = gp and gp.rings or nil,
		})
	end

	local builtInDecals = {
		{name = 'Gobo Decal 1',  decalId = 'rbxassetid://6622219619'},
		{name = 'Gobo Decal 2',  decalId = 'rbxassetid://18701489633'},
		{name = 'Gobo Decal 3',  decalId = 'rbxassetid://18627855624'},
		{name = 'Gobo Decal 4',  decalId = 'rbxassetid://18730066851'},
		{name = 'Gobo Decal 5',  decalId = 'rbxassetid://18584047501'},
		{name = 'Gobo Decal 6',  decalId = 'rbxassetid://18701530313'},
		{name = 'Gobo Decal 7',  decalId = 'rbxassetid://2701597232'},
		{name = 'Gobo Decal 8',  decalId = 'rbxassetid://3303690758'},
		{name = 'Gobo Decal 9',  decalId = 'rbxassetid://3282418544'},
		{name = 'Gobo Decal 10', decalId = 'rbxassetid://512292196'},
		{name = 'Gobo Decal 11', decalId = 'rbxassetid://1558668664'},
		{name = 'Gobo Decal 12', decalId = 'rbxassetid://1558669980'},
		{name = 'Gobo Decal 13', decalId = 'rbxassetid://2781462608'},
		{name = 'Gobo Decal 14', decalId = 'rbxassetid://512234201'},
		{name = 'Gobo Decal 15', decalId = 'rbxassetid://917186750'},
		{name = 'Gobo Decal 16', decalId = 'rbxassetid://438556212'},
		{name = 'Gobo Decal 17', decalId = 'rbxassetid://1558669227'},
		{name = 'Gobo Decal 18', decalId = 'rbxassetid://512294861'},
		{name = 'Gobo Decal 19', decalId = 'rbxassetid://535378732'},
		{name = 'Gobo Gradient', decalId = 'rbxassetid://908770358'},
	}
	for _, d in ipairs(builtInDecals) do
		table.insert(items, {kind = 'decal', name = d.name, decalId = d.decalId, gobo = 1})
	end

	local modal = modalHost:openCustom({
		title = existingSlot and 'edit gobo slot' or 'choose gobo',
		subtitle = 'pick a geometric pattern, decal gobo, or tap + to add decal / custom draw',
		width = 980,
		height = 680,
		helpKey = 'gobos',
	})

	local scroll = Instance.new('ScrollingFrame')
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = common.color.scroll
	scroll.ZIndex = 5
	scroll.Parent = modal.body

	local grid = Instance.new('UIGridLayout')
	grid.CellSize = UDim2.fromOffset(172, 134)
	grid.CellPadding = UDim2.fromOffset(14, 14)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = scroll

	for i, it in ipairs(items) do
		local card = Instance.new('TextButton')
		card.LayoutOrder = i
		card.BackgroundColor3 = common.color.tile
		card.AutoButtonColor = false
		card.Text = ''
		card.ZIndex = 6
		card.Parent = scroll
		makeCorner(card, 14)
		makeStroke(card, common.color.stroke, 1.5, 0.25)

		local preview = Instance.new('Frame')
		preview.AnchorPoint = Vector2.new(0.5, 0)
		preview.Position = UDim2.new(0.5, 0, 0, 12)
		preview.Size = UDim2.fromOffset(74, 74)
		preview.BackgroundColor3 = common.color.black
		preview.BorderSizePixel = 0
		preview.ZIndex = 7
		preview.Parent = card
		makeCorner(preview, 37)
		makeStroke(preview, common.color.strokeDim, 1, 0.3)

		if it.kind == 'decal' then
			local img = Instance.new('ImageLabel')
			img.AnchorPoint = Vector2.new(0.5, 0.5)
			img.Position = UDim2.fromScale(0.5, 0.5)
			img.Size = UDim2.fromScale(0.82, 0.82)
			img.BackgroundTransparency = 1
			img.Image = it.decalId
			img.ScaleType = Enum.ScaleType.Fit
			img.ZIndex = 8
			img.Parent = preview
		elseif it.gobo == 0 then
			local openCircle = Instance.new('Frame')
			openCircle.AnchorPoint = Vector2.new(0.5, 0.5)
			openCircle.Position = UDim2.fromScale(0.5, 0.5)
			openCircle.Size = UDim2.fromScale(0.72, 0.72)
			openCircle.BackgroundColor3 = common.color.white
			openCircle.BorderSizePixel = 0
			openCircle.ZIndex = 8
			openCircle.Parent = preview
			makeCorner(openCircle, 999)
		elseif it.rings then
			for _, ring in ipairs(it.rings) do
				local cnt, rad = ring[1], ring[2]
				for k = 0, cnt - 1 do
					local ang = (k / cnt) * math.pi * 2
					local d = Instance.new('Frame')
					d.AnchorPoint = Vector2.new(0.5, 0.5)
					d.Position = UDim2.fromScale(0.5 + math.cos(ang) * rad * 0.42, 0.5 + math.sin(ang) * rad * 0.42)
					d.Size = UDim2.fromOffset(7, 7)
					d.BackgroundColor3 = common.color.white
					d.BorderSizePixel = 0
					d.ZIndex = 8
					d.Parent = preview
					makeCorner(d, 4)
				end
			end
		end

		local lbl = Instance.new('TextLabel')
		lbl.Position = UDim2.fromOffset(8, 92)
		lbl.Size = UDim2.new(1, -16, 0, 34)
		lbl.BackgroundTransparency = 1
		lbl.FontFace = common.font.semiBold
		lbl.Text = it.name
		lbl.TextColor3 = common.color.white
		lbl.TextSize = 15
		lbl.TextWrapped = true
		lbl.ZIndex = 7
		lbl.Parent = card

		card.MouseButton1Click:Connect(function()
			modalHost:closeTop()
			if onSave then
				if it.kind == 'decal' then
					onSave(it.name, {name = it.name, gobo = 1, decalId = it.decalId, spin = existingSlot and existingSlot.spin or 0})
				else
					onSave(it.name, {name = it.name, gobo = it.gobo, spin = existingSlot and existingSlot.spin or 0})
				end
			end
		end)
	end

	local addCard = Instance.new('TextButton')
	addCard.LayoutOrder = #items + 1
	addCard.BackgroundColor3 = common.color.black
	addCard.AutoButtonColor = false
	addCard.Text = ''
	addCard.ZIndex = 6
	addCard.Parent = scroll
	makeCorner(addCard, 14)
	makeStroke(addCard, common.color.accent, 2, 0.15)

	local plusLbl = Instance.new('TextLabel')
	plusLbl.Position = UDim2.fromOffset(0, 14)
	plusLbl.Size = UDim2.new(1, 0, 0, 64)
	plusLbl.BackgroundTransparency = 1
	plusLbl.FontFace = common.font.bold
	plusLbl.Text = '+'
	plusLbl.TextColor3 = common.color.accent
	plusLbl.TextSize = 48
	plusLbl.ZIndex = 7
	plusLbl.Parent = addCard

	local addSub = Instance.new('TextLabel')
	addSub.Position = UDim2.fromOffset(8, 86)
	addSub.Size = UDim2.new(1, -16, 0, 38)
	addSub.BackgroundTransparency = 1
	addSub.FontFace = common.font.semiBold
	addSub.Text = 'Decal / Draw'
	addSub.TextColor3 = common.color.white
	addSub.TextSize = 15
	addSub.ZIndex = 7
	addSub.Parent = addCard

	addCard.MouseButton1Click:Connect(function()
		modalHost:closeTop()
		modalHost:openMenu('add custom gobo', 'choose how to create your gobo', {
			{
				label = 'add decal gobo',
				onClick = function()
					modalHost:openTextInput({
						title = 'decal gobo asset id',
						subtitle = 'enter roblox image / decal id (numbers or rbxassetid://...)',
						initial = existingSlot and existingSlot.decalId or '',
						validate = function(txt)
							if #txt:gsub('%s+', '') == 0 then return false, 'invalid id', 'enter an asset id' end
							return true
						end,
						onAccept = function(rawId)
							local cleanId = rawId:gsub('%s+', '')
							if tonumber(cleanId) then cleanId = 'rbxassetid://' .. cleanId end
							modalHost:openTextInput({
								title = 'name your decal gobo',
								subtitle = 'input a name for the pool tile',
								initial = existingSlot and existingSlot.name or 'Decal Gobo',
								onAccept = function(nm)
									local finalName = (#nm:gsub('%s+', '') > 0) and nm or 'Decal Gobo'
									if onSave then
										onSave(finalName, {name = finalName, gobo = 1, decalId = cleanId, spin = existingSlot and existingSlot.spin or 0})
									end
								end,
							})
						end,
					})
				end,
			},
			{
				label = 'custom draw gobo',
				onClick = function()
					pickers.openShapeDrawer(modalHost, {
						title = 'custom draw gobo',
						subtitle = 'draw any pattern or pick a shape - projects on stage with open gobo beam',
						initialPoints = existingSlot and existingSlot.customPoints or nil,
						maxPoints = 64,
						dotColor = common.color.white,
						onAccept = function(drawnPts)
							modalHost:openTextInput({
								title = 'name your custom gobo',
								subtitle = 'input a name for the pool tile',
								initial = existingSlot and existingSlot.name or 'Drawn Gobo',
								onAccept = function(nm)
									local finalName = (#nm:gsub('%s+', '') > 0) and nm or 'Drawn Gobo'
									if onSave then
										onSave(finalName, {name = finalName, gobo = 1, customPoints = drawnPts, spin = existingSlot and existingSlot.spin or 0})
									end
								end,
							})
						end,
					})
				end,
			},
		})
	end)
end

return pickers
