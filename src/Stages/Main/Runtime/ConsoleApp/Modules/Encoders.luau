--[[
  the bottom encoder drawer ! lets you drag attribute wheels (Intensity, Optics, Position,
  Dynamics), run Blurtricks (Highlight, Shuffle, Circular, Odd/Even, Groups/Blocks/Wings,
  Align fanning), Delay/Fade sweeps, Stomp, Park, and Oops rollback
]]
local userInput = game:GetService('UserInputService')

local encoders = {}

local shared = nil
local common = nil
local fixtureEngine = nil

function encoders.init(sharedMod, commonMod, fixMod)
	shared = sharedMod
	common = commonMod
	fixtureEngine = fixMod
end

local function lt(s)
	return (shared and shared.locale and shared.locale.t) and shared.locale.t(s) or s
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
	s.Transparency = trans or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	s.Parent = p
	return s
end

function encoders.mount(board, panelState)
	local obj = {}

	local function isEncOpen()
		if (shared.displayMode or 'extend') == 'extend' and panelState then
			return panelState.encoderOpen == true
		end
		return shared.encoderOpen == true
	end

	local function closeEncoder()
		if (shared.displayMode or 'extend') == 'extend' and panelState then
			panelState.encoderOpen = false
			if panelState.refresh then
				panelState.refresh()
			else
				obj.refresh()
			end
		else
			shared.encoderOpen = false
			shared.emit('encoderToggled')
		end
	end

	local function getEncTab()
		if (shared.displayMode or 'extend') == 'extend' and panelState then
			return panelState.encoderTab or 'attributes'
		end
		return shared.encoderTab or 'attributes'
	end

	local function setEncTab(t)
		if (shared.displayMode or 'extend') == 'extend' and panelState then
			panelState.encoderTab = t
			obj.refresh()
		else
			shared.encoderTab = t
			shared.emit('encoderStateChanged')
		end
	end

	local localeLabels = {}
	local function registerLocaleLabel(lbl, key)
		lbl.Text = lt(key)
		table.insert(localeLabels, {label = lbl, key = key})
	end
	function obj.applyLocale()
		for _, e in localeLabels do
			e.label.Text = lt(e.key)
		end
		if obj.refresh then
			obj.refresh()
		end
	end

	local flatPages = {}
	for _, cat in (common.attributeCategories or {}) do
		local attrs = cat.attrs or {}
		local total = math.max(1, math.ceil(#attrs / 4))
		for p = 1, total do
			local sliceAttrs = {}
			local sIdx = (p - 1) * 4
			for k = 1, 4 do
				local a = attrs[sIdx + k]
				if a then table.insert(sliceAttrs, a) end
			end
			table.insert(flatPages, {
				catName = cat.name,
				pageInCat = p,
				catPages = total,
				attrs = sliceAttrs,
			})
		end
	end
	if #flatPages == 0 then
		table.insert(flatPages, {
			catName = 'intensity',
			pageInCat = 1,
			catPages = 1,
			attrs = {'dim', 'shutter', 'hue', 'saturation'},
		})
	end
	local curFlatPage = 1
	local precisionMode = 'coarse'

	local function getAttrBounds(attr)
		if attr == 'pan' then return -270, 270 end
		if attr == 'tilt' then return -125, 125 end
		if attr == 'spin' then return -360, 360 end
		if attr == 'gobo spin' or attr == 'pitch' then return -100, 100 end
		if attr == 'gobo' then
			return 0, (common.goboPresets and #common.goboPresets) or 15
		end
		if attr == 'iris' then return 5, 100 end
		if attr == 'height' then
			if fixtureEngine and fixtureEngine.getAttrRange then
				local _, hi = fixtureEngine.getAttrRange('hoist', 'main', 'height')
				return 0, hi or 50
			end
			return 0, 50
		end
		if attr == 'length' then return 1, 200 end
		if attr == 'width' then return -100, 100 end
		if type(attr) == 'string' and attr:find('speed', 1, true) then return -100, 100 end
		return 0, 100
	end

	local function getUnitSuffix(attr)
		if attr == 'pan' or attr == 'tilt' or attr == 'spin' then return '°' end
		if attr == 'height' then return 'm' end
		if attr == 'wheel' or attr == 'gobo' or attr == 'gobo spin' or attr == 'pitch' or attr == 'hue' or attr == 'length' then return '' end
		return '%'
	end

	local function getNudgeStep(attr)
		if attr == 'gobo' then return 1 end
		if precisionMode == 'fine' then
			return (attr == 'height') and 0.25 or 1
		end
		return (attr == 'height') and 1 or ((attr == 'pan' or attr == 'tilt' or attr == 'spin') and 10 or 5)
	end

	local function formatAttrVal(attr, val)
		if val == nil then return '--' end
		if attr == 'gobo' and common.goboPresets then
			local gi = math.round(val)
			if common.goboPresets[gi] then
				return `{gi}: {common.goboPresets[gi].name}`
			end
		end
		local fmt = common.formatNumber and common.formatNumber(val) or tostring(math.round(val))
		return fmt .. getUnitSuffix(attr)
	end

	local backdrop = Instance.new('TextButton')
	backdrop.Name = 'encoderBackdrop'
	backdrop.Position = UDim2.fromOffset(0, 0)
	backdrop.Size = UDim2.fromOffset(1600, 1000)
	backdrop.BackgroundColor3 = common.color.black
	backdrop.BackgroundTransparency = 0.32
	backdrop.Text = ''
	backdrop.AutoButtonColor = false
	backdrop.Active = true
	backdrop.Visible = false
	backdrop.ZIndex = 44
	backdrop.Parent = board
	backdrop.MouseButton1Click:Connect(closeEncoder)
	backdrop.MouseButton2Click:Connect(closeEncoder)

	local drawer = Instance.new('Frame')
	drawer.Name = 'encoderDrawer'
	drawer.Position = UDim2.fromOffset(14, 720)
	drawer.Size = UDim2.fromOffset(1572, 266)
	drawer.BackgroundColor3 = common.color.bar
	drawer.BorderSizePixel = 0
	drawer.Visible = false
	drawer.Active = true
	drawer.ZIndex = 45
	drawer.Parent = board
	makeCorner(drawer, 20)
	makeStroke(drawer, common.color.stroke, 2, 0.2)

	local drawerShield = Instance.new('TextButton')
	drawerShield.Name = 'drawerShield'
	drawerShield.Size = UDim2.fromScale(1, 1)
	drawerShield.BackgroundTransparency = 1
	drawerShield.Text = ''
	drawerShield.AutoButtonColor = false
	drawerShield.Active = true
	drawerShield.ZIndex = 45
	drawerShield.Parent = drawer

	local noSelBubble = Instance.new('Frame')
	noSelBubble.Name = 'noSelectionWarning'
	noSelBubble.AnchorPoint = Vector2.new(0.5, 1)
	noSelBubble.Position = UDim2.new(0.5, 0, 0, -10)
	noSelBubble.Size = UDim2.fromOffset(470, 38)
	noSelBubble.BackgroundColor3 = Color3.fromRGB(36, 28, 12)
	noSelBubble.BorderSizePixel = 0
	noSelBubble.Visible = false
	noSelBubble.ZIndex = 55
	noSelBubble.Parent = drawer
	makeCorner(noSelBubble, 999)
	makeStroke(noSelBubble, common.color.white, 1.8, 0.1)

	local noSelLbl = Instance.new('TextLabel')
	noSelLbl.Size = UDim2.fromScale(1, 1)
	noSelLbl.BackgroundTransparency = 1
	noSelLbl.FontFace = common.font.semiBold
	noSelLbl.Text = 'No group or fixtures selected - select a Group or Fixtures first'
	noSelLbl.TextColor3 = common.color.textSoft
	noSelLbl.TextSize = 15
	noSelLbl.ZIndex = 56
	noSelLbl.Parent = noSelBubble

	local sweepBar = Instance.new('Frame')
	sweepBar.Name = 'sweepTargetBar'
	sweepBar.AnchorPoint = Vector2.new(0, 1)
	sweepBar.Position = UDim2.new(0, 14, 0, -10)
	sweepBar.Size = UDim2.fromOffset(370, 38)
	sweepBar.BackgroundColor3 = common.color.bar
	sweepBar.BorderSizePixel = 0
	sweepBar.Visible = false
	sweepBar.ZIndex = 55
	sweepBar.Parent = drawer
	makeCorner(sweepBar, 999)
	makeStroke(sweepBar, common.color.stroke, 1.5, 0.15)

	local sweepBarLbl = Instance.new('TextLabel')
	sweepBarLbl.Position = UDim2.fromOffset(14, 0)
	sweepBarLbl.Size = UDim2.fromOffset(54, 38)
	sweepBarLbl.BackgroundTransparency = 1
	sweepBarLbl.FontFace = common.font.semiBold
	sweepBarLbl.Text = 'Target:'
	sweepBarLbl.TextColor3 = common.color.textDim
	sweepBarLbl.TextSize = 13
	sweepBarLbl.TextXAlignment = Enum.TextXAlignment.Left
	sweepBarLbl.ZIndex = 56
	sweepBarLbl.Parent = sweepBar

	local sweepTargetBtns = {}
	local function makeSweepBarBtn(mode, text, px, pw, showDot)
		local b = Instance.new('TextButton')
		b.Position = UDim2.fromOffset(px, 5)
		b.Size = UDim2.fromOffset(pw, 28)
		b.BackgroundColor3 = common.color.tile
		b.Text = ''
		b.AutoButtonColor = false
		b.BorderSizePixel = 0
		b.ZIndex = 56
		b.Parent = sweepBar
		makeCorner(b, 999)
		local st = makeStroke(b, common.color.stroke, 1.2, 0.45)

		local dot = nil
		if showDot then
			dot = Instance.new('Frame')
			dot.Position = UDim2.fromOffset(9, 9)
			dot.Size = UDim2.fromOffset(10, 10)
			dot.BorderSizePixel = 0
			dot.ZIndex = 57
			dot.Parent = b
			makeCorner(dot, 999)
		end

		local lbl = Instance.new('TextLabel')
		lbl.Position = UDim2.fromOffset(showDot and 22 or 0, 0)
		lbl.Size = UDim2.new(1, showDot and -26 or 0, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.FontFace = common.font.semiBold
		lbl.Text = text
		lbl.TextColor3 = common.color.textDim
		lbl.TextSize = 13
		lbl.ZIndex = 57
		lbl.Parent = b

		b.MouseButton1Click:Connect(function()
			if shared.setSweepTarget then
				shared.setSweepTarget((shared.sweepTarget == mode and mode ~= 'live') and 'live' or mode)
			end
		end)
		sweepTargetBtns[mode] = {btn = b, lbl = lbl, stroke = st, dot = dot}
	end
	makeSweepBarBtn('live', 'Live', 70, 74, false)
	makeSweepBarBtn('L', 'Sweep L', 150, 102, true)
	makeSweepBarBtn('H', 'Sweep H', 258, 102, true)

	local leftStack = Instance.new('Frame')
	leftStack.Position = UDim2.fromOffset(16, 18)
	leftStack.Size = UDim2.fromOffset(152, 230)
	leftStack.BackgroundTransparency = 1
	leftStack.ZIndex = 46
	leftStack.Parent = drawer

	local pagePillBtn = Instance.new('TextButton')
	pagePillBtn.Position = UDim2.fromOffset(0, 0)
	pagePillBtn.Size = UDim2.fromOffset(152, 70)
	pagePillBtn.BackgroundColor3 = common.color.tile
	pagePillBtn.AutoButtonColor = false
	pagePillBtn.FontFace = common.font.semiBold
	pagePillBtn.Text = 'Intensity\n(1/6)'
	pagePillBtn.TextColor3 = common.color.white
	pagePillBtn.TextSize = 18
	pagePillBtn.TextWrapped = true
	pagePillBtn.ZIndex = 47
	pagePillBtn.Parent = leftStack
	makeCorner(pagePillBtn, 14)
	makeStroke(pagePillBtn, common.color.stroke, 1.5, 0.2)

	local pageHintLbl = Instance.new('TextLabel')
	pageHintLbl.AnchorPoint = Vector2.new(0.5, 1)
	pageHintLbl.Position = UDim2.new(0.5, 0, 1, -4)
	pageHintLbl.Size = UDim2.new(1, -8, 0, 14)
	pageHintLbl.BackgroundTransparency = 1
	pageHintLbl.FontFace = common.font.regular
	pageHintLbl.Text = 'L: Next · R: Back'
	pageHintLbl.TextColor3 = common.color.textMuted
	pageHintLbl.TextSize = 11
	pageHintLbl.ZIndex = 48
	pageHintLbl.Parent = pagePillBtn

	local precBtn = Instance.new('TextButton')
	precBtn.Position = UDim2.fromOffset(0, 74)
	precBtn.Size = UDim2.fromOffset(152, 34)
	precBtn.BackgroundColor3 = common.color.tile
	precBtn.AutoButtonColor = false
	precBtn.FontFace = common.font.semiBold
	precBtn.Text = 'Coarse (1x)'
	precBtn.TextColor3 = common.color.white
	precBtn.TextSize = 14
	precBtn.ZIndex = 47
	precBtn.Parent = leftStack
	makeCorner(precBtn, 10)
	local precStroke = makeStroke(precBtn, common.color.stroke, 1.5, 0.2)
	precBtn.MouseButton1Click:Connect(function()
		precisionMode = (precisionMode == 'coarse') and 'fine' or 'coarse'
		obj.refresh()
	end)

	local tricksTabBtn = Instance.new('TextButton')
	tricksTabBtn.Position = UDim2.fromOffset(0, 113)
	tricksTabBtn.Size = UDim2.fromOffset(152, 34)
	tricksTabBtn.BackgroundColor3 = common.color.tile
	tricksTabBtn.AutoButtonColor = false
	tricksTabBtn.FontFace = common.font.semiBold
	tricksTabBtn.TextColor3 = common.color.textDim
	tricksTabBtn.TextSize = 15
	tricksTabBtn.ZIndex = 47
	tricksTabBtn.Parent = leftStack
	makeCorner(tricksTabBtn, 10)
	local tricksTabStroke = makeStroke(tricksTabBtn, common.color.stroke, 1.5, 0.2)
	registerLocaleLabel(tricksTabBtn, 'tricks')

	local stompBtn = Instance.new('TextButton')
	stompBtn.Position = UDim2.fromOffset(0, 152)
	stompBtn.Size = UDim2.fromOffset(73, 34)
	stompBtn.BackgroundColor3 = common.color.tile
	stompBtn.AutoButtonColor = false
	stompBtn.FontFace = common.font.bold
	stompBtn.Text = 'Stomp'
	stompBtn.TextColor3 = common.color.white
	stompBtn.TextSize = 13
	stompBtn.ZIndex = 47
	stompBtn.Parent = leftStack
	makeCorner(stompBtn, 10)
	local stompStroke = makeStroke(stompBtn, common.color.stroke, 1.5, 0.25)

	local parkBtn = Instance.new('TextButton')
	parkBtn.Position = UDim2.fromOffset(79, 152)
	parkBtn.Size = UDim2.fromOffset(73, 34)
	parkBtn.BackgroundColor3 = common.color.tile
	parkBtn.AutoButtonColor = false
	parkBtn.FontFace = common.font.bold
	parkBtn.Text = 'Park'
	parkBtn.TextColor3 = common.color.white
	parkBtn.TextSize = 13
	parkBtn.ZIndex = 47
	parkBtn.Parent = leftStack
	makeCorner(parkBtn, 10)
	local parkStroke = makeStroke(parkBtn, common.color.stroke, 1.5, 0.25)

	local function refreshStompParkBtns()
		local isStomped = fixtureEngine and fixtureEngine.isAnyStomped and fixtureEngine.isAnyStomped(shared.selections) or false
		stompBtn.BackgroundColor3 = isStomped and Color3.fromRGB(165, 55, 195) or common.color.tile
		stompStroke.Color = isStomped and Color3.fromRGB(235, 130, 255) or common.color.stroke
		local isParked = fixtureEngine and fixtureEngine.isAnyParked and fixtureEngine.isAnyParked(shared.selections) or false
		parkBtn.BackgroundColor3 = isParked and Color3.fromRGB(195, 128, 22) or common.color.tile
		parkStroke.Color = isParked and Color3.fromRGB(255, 200, 75) or common.color.stroke
	end
	stompBtn.MouseButton1Click:Connect(function()
		if not fixtureEngine then return end
		if fixtureEngine.isAnyStomped and fixtureEngine.isAnyStomped(shared.selections) then
			fixtureEngine.clearStomp(shared.selections, nil)
		else
			fixtureEngine.stompSelections(shared.selections, nil)
		end
		refreshStompParkBtns()
	end)
	stompBtn.MouseButton2Click:Connect(function()
		if not fixtureEngine or not shared.modalHost then return end
		local curAttr = shared.selectedAttr or 'dim'
		shared.modalHost:openMenu('stomp effects', 'stop running effects on selected fixtures without shifting phase', {
			{label = `stomp current attr ({curAttr})`, onClick = function() fixtureEngine.stompSelections(shared.selections, curAttr); refreshStompParkBtns() end},
			{label = 'stomp all effects on selected', onClick = function() fixtureEngine.stompSelections(shared.selections, nil); refreshStompParkBtns() end},
			{label = 'unstomp selected fixtures', onClick = function() fixtureEngine.clearStomp(shared.selections, nil); refreshStompParkBtns() end},
			{label = 'unstomp entire rig', onClick = function() fixtureEngine.clearStomp(nil, nil); refreshStompParkBtns() end},
		})
	end)
	parkBtn.MouseButton1Click:Connect(function()
		if not fixtureEngine then return end
		if fixtureEngine.isAnyParked and fixtureEngine.isAnyParked(shared.selections) then
			fixtureEngine.unparkSelections(shared.selections, nil)
		else
			fixtureEngine.parkSelections(shared.selections, nil)
		end
		refreshStompParkBtns()
	end)
	parkBtn.MouseButton2Click:Connect(function()
		if not fixtureEngine or not shared.modalHost then return end
		shared.modalHost:openMenu('park / hard-lock', 'locked attributes resist blackout, clear, playbacks, steps & effects', {
			{label = 'park selected at live values', onClick = function() fixtureEngine.parkSelections(shared.selections, nil); refreshStompParkBtns() end},
			{label = 'unpark selected fixtures', onClick = function() fixtureEngine.unparkSelections(shared.selections, nil); refreshStompParkBtns() end},
			{label = 'unpark entire rig', danger = true, onClick = function() fixtureEngine.unparkSelections(nil, nil); refreshStompParkBtns() end},
		})
	end)
	shared.on('selectionsChanged', refreshStompParkBtns)
	shared.on('encoderStateChanged', refreshStompParkBtns)
	shared.on('parkChanged', refreshStompParkBtns)
	shared.on('attrChanged', refreshStompParkBtns)

	local clearProgBtn = Instance.new('TextButton')
	clearProgBtn.Position = UDim2.fromOffset(0, 192)
	clearProgBtn.Size = UDim2.fromOffset(152, 37)
	clearProgBtn.BackgroundColor3 = common.color.black
	clearProgBtn.AutoButtonColor = false
	clearProgBtn.FontFace = common.font.semiBold
	clearProgBtn.Text = 'Clear All'
	clearProgBtn.TextColor3 = common.color.red
	clearProgBtn.TextSize = 15
	clearProgBtn.ZIndex = 47
	clearProgBtn.Parent = leftStack
	makeCorner(clearProgBtn, 10)
	makeStroke(clearProgBtn, common.color.red, 1.5, 0.45)
	registerLocaleLabel(clearProgBtn, 'clear all')
	clearProgBtn.MouseButton1Click:Connect(function()
		if fixtureEngine.clearAllOverrides then
			fixtureEngine.clearAllOverrides(true)
		else
			shared.clearSelections()
		end
		refreshStompParkBtns()
		obj.refresh()
	end)

	local attrPane = Instance.new('Frame')
	attrPane.Name = 'attrPane'
	attrPane.Position = UDim2.fromOffset(184, 18)
	attrPane.Size = UDim2.fromOffset(1186, 230)
	attrPane.BackgroundTransparency = 1
	attrPane.ZIndex = 46
	attrPane.Parent = drawer

	local function hasActiveTrick()
		local tr = shared and shared.tricks
		if not tr then return false end
		return (tr.align and tr.align ~= 'none')
			or tr.single ~= nil
			or tr.selGroups ~= nil
			or tr.selBlocks ~= nil
			or tr.selWings ~= nil
			or tr.shuffle == true
			or (tr.circular or 0) ~= 0
	end

	local encoderSlots = {}
	local activeDragSlot = nil
	local activeDragStop = nil
	local dragIsRelative = false
	local dragLastX = nil
	local dragGoboAccum = 0
	local lastDraggedVal = nil

	local SWEEP_COLOR_ATTRS = {red = true, green = true, blue = true, hue = true, saturation = true}
	local cachedSweepHue = {L = 0, H = 0}
	local function isSweepEditingAttr(attr)
		return shared.getSweepColor ~= nil
			and (shared.sweepTarget == 'L' or shared.sweepTarget == 'H')
			and SWEEP_COLOR_ATTRS[attr] == true
	end
	local function getSweepAttrVal(attr)
		local target = (shared.sweepTarget == 'H') and 'H' or 'L'
		local rgb = shared.getSweepColor(target)
		if attr == 'red' then return (rgb[1] / 255) * 100 end
		if attr == 'green' then return (rgb[2] / 255) * 100 end
		if attr == 'blue' then return (rgb[3] / 255) * 100 end
		local h, s = Color3.fromRGB(rgb[1], rgb[2], rgb[3]):ToHSV()
		if s <= 0.002 then
			h = cachedSweepHue[target] or h
		else
			cachedSweepHue[target] = h
		end
		if attr == 'hue' then return h * 100 end
		if attr == 'saturation' then return s * 100 end
		return 0
	end
	local function setSweepAttrVal(attr, val, mode)
		if not shared.setSweepColor then return end
		local target = (shared.sweepTarget == 'H') and 'H' or 'L'
		local rgb = shared.getSweepColor(target)
		local newVal
		if mode == 'encoder' then
			newVal = math.clamp(getSweepAttrVal(attr) + (tonumber(val) or 0), 0, 100)
		elseif mode == 'preset' then
			if val == 'high' then
				newVal = 100
			elseif val == 'low' then
				newVal = 0
			else
				newVal = (attr == 'saturation' or attr == 'hue') and 0 or 100
			end
		else
			newVal = math.clamp(tonumber(val) or 0, 0, 100)
		end
		local r, g, b = rgb[1], rgb[2], rgb[3]
		if attr == 'red' then
			r = math.clamp(math.round((newVal / 100) * 255), 0, 255)
		elseif attr == 'green' then
			g = math.clamp(math.round((newVal / 100) * 255), 0, 255)
		elseif attr == 'blue' then
			b = math.clamp(math.round((newVal / 100) * 255), 0, 255)
		else
			local h, s, v = Color3.fromRGB(r, g, b):ToHSV()
			if s <= 0.002 then h = cachedSweepHue[target] or h end
			if attr == 'hue' then
				h = math.clamp(newVal / 100, 0, 1)
				cachedSweepHue[target] = h
				if v <= 0.002 then v = 1 end
			elseif attr == 'saturation' then
				s = math.clamp(newVal / 100, 0, 1)
				if v <= 0.002 then v = 1 end
			end
			local c = Color3.fromHSV(h, s, v)
			r = math.clamp(math.round(c.R * 255), 0, 255)
			g = math.clamp(math.round(c.G * 255), 0, 255)
			b = math.clamp(math.round(c.B * 255), 0, 255)
		end
		shared.setSweepColor(target, {r, g, b}, true)
	end

	local function pushFixtureUndo(label)
		if #shared.selections > 0 and shared.pushUndo and fixtureEngine.captureAllBaseSnapshot then
			shared.pushUndo({
				kind = 'fixtures',
				label = label,
				data = fixtureEngine.captureAllBaseSnapshot(),
			})
		end
	end

	for slotIdx = 1, 4 do
		local cardW = 286
		local cardGap = 14
		local card = Instance.new('Frame')
		card.Name = `enc_{slotIdx}`
		card.Position = UDim2.fromOffset((slotIdx - 1) * (cardW + cardGap), 0)
		card.Size = UDim2.fromOffset(cardW, 230)
		card.BackgroundColor3 = common.color.tile
		card.BorderSizePixel = 0
		card.ZIndex = 46
		card.Parent = attrPane
		makeCorner(card, 16)
		local cardStroke = makeStroke(card, common.color.stroke, 1.5, 0.2)

		local titleLbl = Instance.new('TextLabel')
		titleLbl.Position = UDim2.fromOffset(14, 10)
		titleLbl.Size = UDim2.new(1, -28, 0, 26)
		titleLbl.BackgroundTransparency = 1
		titleLbl.FontFace = common.font.bold
		titleLbl.Text = ''
		titleLbl.TextColor3 = common.color.white
		titleLbl.TextSize = 20
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.ZIndex = 47
		titleLbl.Parent = card

		local valBtn = Instance.new('TextButton')
		valBtn.Position = UDim2.fromOffset(14, 40)
		valBtn.Size = UDim2.new(1, -28, 0, 42)
		valBtn.BackgroundColor3 = common.color.black
		valBtn.AutoButtonColor = false
		valBtn.FontFace = common.font.monoBold
		valBtn.Text = '--'
		valBtn.TextColor3 = common.color.white
		valBtn.TextSize = 21
		valBtn.ZIndex = 47
		valBtn.Parent = card
		makeCorner(valBtn, 10)
		makeStroke(valBtn, common.color.strokeDim, 1.5, 0.25)

		local sliderTrack = Instance.new('TextButton')
		sliderTrack.Name = 'sliderTrack'
		sliderTrack.Position = UDim2.fromOffset(14, 92)
		sliderTrack.Size = UDim2.new(1, -28, 0, 72)
		sliderTrack.BackgroundColor3 = common.color.black
		sliderTrack.AutoButtonColor = false
		sliderTrack.Text = ''
		sliderTrack.ClipsDescendants = true
		sliderTrack.ZIndex = 47
		sliderTrack.Parent = card
		makeCorner(sliderTrack, 12)
		local sliderStroke = makeStroke(sliderTrack, common.color.strokeDim, 1.5, 0.25)

		local sliderFill = Instance.new('Frame')
		sliderFill.Size = UDim2.fromScale(0, 1)
		sliderFill.BackgroundColor3 = common.color.white
		sliderFill.BackgroundTransparency = 0.78
		sliderFill.BorderSizePixel = 0
		sliderFill.ZIndex = 48
		sliderFill.Parent = sliderTrack
		makeCorner(sliderFill, 12)

		for tIdx = 1, 9 do
			local tick = Instance.new('Frame')
			tick.AnchorPoint = Vector2.new(0.5, 0.5)
			tick.Position = UDim2.fromScale(tIdx / 10, 0.5)
			tick.Size = UDim2.fromOffset(2, (tIdx % 2 == 0) and 28 or 16)
			tick.BackgroundColor3 = common.color.textMuted
			tick.BackgroundTransparency = 0.45
			tick.BorderSizePixel = 0
			tick.ZIndex = 48
			tick.Parent = sliderTrack
			makeCorner(tick, 1)
		end

		local sliderThumb = Instance.new('Frame')
		sliderThumb.AnchorPoint = Vector2.new(0.5, 0.5)
		sliderThumb.Position = UDim2.fromScale(0, 0.5)
		sliderThumb.Size = UDim2.fromOffset(8, 44)
		sliderThumb.BackgroundColor3 = common.color.white
		sliderThumb.BorderSizePixel = 0
		sliderThumb.ZIndex = 49
		sliderThumb.Parent = sliderTrack
		makeCorner(sliderThumb, 4)

		local minusBtn = Instance.new('TextButton')
		minusBtn.Position = UDim2.fromOffset(14, 176)
		minusBtn.Size = UDim2.fromOffset(72, 42)
		minusBtn.BackgroundColor3 = common.color.black
		minusBtn.AutoButtonColor = false
		minusBtn.FontFace = common.font.bold
		minusBtn.Text = '-'
		minusBtn.TextColor3 = common.color.textDim
		minusBtn.TextSize = 22
		minusBtn.ZIndex = 47
		minusBtn.Parent = card
		makeCorner(minusBtn, 10)

		local defBtn = Instance.new('TextButton')
		defBtn.Position = UDim2.fromOffset(92, 176)
		defBtn.Size = UDim2.fromOffset(102, 42)
		defBtn.BackgroundColor3 = common.color.black
		defBtn.AutoButtonColor = false
		defBtn.FontFace = common.font.semiBold
		defBtn.Text = 'Def'
		defBtn.TextColor3 = common.color.textDim
		defBtn.TextSize = 16
		defBtn.ZIndex = 47
		defBtn.Parent = card
		makeCorner(defBtn, 10)

		local plusBtn = Instance.new('TextButton')
		plusBtn.Position = UDim2.fromOffset(200, 176)
		plusBtn.Size = UDim2.fromOffset(72, 42)
		plusBtn.BackgroundColor3 = common.color.black
		plusBtn.AutoButtonColor = false
		plusBtn.FontFace = common.font.bold
		plusBtn.Text = '+'
		plusBtn.TextColor3 = common.color.textDim
		plusBtn.TextSize = 22
		plusBtn.ZIndex = 47
		plusBtn.Parent = card
		makeCorner(plusBtn, 10)

		local slotState = {
			card = card,
			stroke = cardStroke,
			title = titleLbl,
			valBtn = valBtn,
			sliderTrack = sliderTrack,
			sliderStroke = sliderStroke,
			sliderFill = sliderFill,
			sliderThumb = sliderThumb,
			minusBtn = minusBtn,
			defBtn = defBtn,
			plusBtn = plusBtn,
			attr = nil,
			supported = false,
		}

		local function refreshSlotVisualOnly(slot, attrName)
			local avg = isSweepEditingAttr(attrName) and getSweepAttrVal(attrName) or fixtureEngine.getSelectionAvgAttr(shared.selections, attrName)
			slot.valBtn.Text = formatAttrVal(attrName, avg)
			slot.valBtn.TextColor3 = common.color.white
			local lo, hi = getAttrBounds(attrName)
			local frac = (avg ~= nil and math.abs(hi - lo) > 0.001) and math.clamp((avg - lo) / (hi - lo), 0, 1) or 0
			slot.sliderFill.Size = UDim2.fromScale(frac, 1)
			slot.sliderThumb.Position = UDim2.fromScale(frac, 0.5)
			slot.sliderThumb.Visible = avg ~= nil
		end

		local function applySliderAtX(screenX, isMove)
			local attr = slotState.attr
			if not attr or not slotState.supported then return end
			local left = sliderTrack.AbsolutePosition.X
			local width = math.max(1, sliderTrack.AbsoluteSize.X)
			local lo, hi = getAttrBounds(attr)
			local sweepMode = isSweepEditingAttr(attr)

			if dragIsRelative then
				if not isMove or not dragLastX then
					dragLastX = screenX
					return
				end
				local dx = screenX - dragLastX
				dragLastX = screenX
				if math.abs(dx) < 0.25 then return end
				local mult = (precisionMode == 'fine') and 0.2 or 1
				local delta = (dx / width) * (hi - lo) * mult
				if attr == 'gobo' then
					dragGoboAccum += delta
					if math.abs(dragGoboAccum) < 1 then return end
					delta = math.sign(dragGoboAccum) * math.floor(math.abs(dragGoboAccum))
					dragGoboAccum -= delta
				end
				if sweepMode then
					setSweepAttrVal(attr, delta, 'encoder')
				else
					fixtureEngine.setAttrOnSelections(shared.selections, attr, delta, 'encoder', true)
				end
				refreshSlotVisualOnly(slotState, attr)
				return
			end

			local frac = math.clamp((screenX - left) / width, 0, 1)
			local val = lo + (hi - lo) * frac
			if attr == 'gobo' then
				val = math.round(val)
				if hi > lo then
					frac = math.clamp((val - lo) / (hi - lo), 0, 1)
				end
			end
			sliderFill.Size = UDim2.fromScale(frac, 1)
			sliderThumb.Position = UDim2.fromScale(frac, 0.5)
			sliderThumb.Visible = true
			valBtn.Text = formatAttrVal(attr, val)
			valBtn.TextColor3 = common.color.white

			if isMove and lastDraggedVal == val then
				return
			end
			lastDraggedVal = val
			if sweepMode then
				setSweepAttrVal(attr, val, 'slider')
			else
				fixtureEngine.setAttrOnSelections(shared.selections, attr, val, 'slider', true)
			end
		end

		local function nudgeAttr(stepSign)
			local attr = slotState.attr
			if not attr or not slotState.supported then return end
			shared.selectedAttr = attr
			if isSweepEditingAttr(attr) then
				setSweepAttrVal(attr, stepSign * getNudgeStep(attr), 'encoder')
			else
				pushFixtureUndo('nudge ' .. attr)
				fixtureEngine.setAttrOnSelections(shared.selections, attr, stepSign * getNudgeStep(attr), 'encoder', true)
			end
			obj.refresh()
		end

		valBtn.MouseButton1Click:Connect(function()
			local attr = slotState.attr
			if not attr or not slotState.supported then return end
			shared.selectedAttr = attr
			local modalHost = panelState and panelState.modalHost
			if modalHost and modalHost.openTextInput then
				local sweepMode = isSweepEditingAttr(attr)
				local avg = sweepMode and getSweepAttrVal(attr) or fixtureEngine.getSelectionAvgAttr(shared.selections, attr)
				modalHost:openTextInput({
					title = `set {lt(attr)}`,
					subtitle = 'enter exact numeric value',
					initial = avg ~= nil and (common.formatNumber and common.formatNumber(avg) or tostring(math.round(avg))) or '',
					validate = function(txt)
						if tonumber(txt) == nil then
							return false, 'invalid value', 'enter a number'
						end
						return true
					end,
					onAccept = function(txt)
						local n = tonumber(txt)
						if n then
							if isSweepEditingAttr(attr) then
								setSweepAttrVal(attr, n, 'slider')
							else
								pushFixtureUndo('set ' .. attr)
								fixtureEngine.setAttrOnSelections(shared.selections, attr, n, 'slider', true)
							end
							obj.refresh()
						end
					end,
				})
			end
		end)

		minusBtn.MouseButton1Click:Connect(function()
			nudgeAttr(-1)
		end)

		plusBtn.MouseButton1Click:Connect(function()
			nudgeAttr(1)
		end)

		defBtn.MouseButton1Click:Connect(function()
			local attr = slotState.attr
			if not attr or not slotState.supported then return end
			shared.selectedAttr = attr
			if isSweepEditingAttr(attr) then
				setSweepAttrVal(attr, 'default', 'preset')
			else
				pushFixtureUndo('default ' .. attr)
				fixtureEngine.setAttrOnSelections(shared.selections, attr, 'default', 'preset', true)
			end
			obj.refresh()
		end)

		sliderTrack.MouseWheelForward:Connect(function()
			nudgeAttr(1)
		end)
		sliderTrack.MouseWheelBackward:Connect(function()
			nudgeAttr(-1)
		end)

		sliderTrack.InputBegan:Connect(function(inp)
			local attr = slotState.attr
			if not attr or not slotState.supported then return end
			if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
				shared.selectedAttr = attr
				if not isSweepEditingAttr(attr) then
					pushFixtureUndo('slider ' .. attr)
				end
				activeDragSlot = slotState
				lastDraggedVal = nil
				dragGoboAccum = 0
				dragIsRelative = (precisionMode == 'fine') or hasActiveTrick()
				dragLastX = inp.Position.X
				sliderStroke.Color = common.color.white
				for _, s in encoderSlots do
					s.stroke.Color = (s == slotState) and common.color.white or common.color.stroke
					s.stroke.Transparency = (s == slotState) and 0 or (s.supported and 0.2 or 0.55)
				end

				if not dragIsRelative then
					applySliderAtX(inp.Position.X, false)
				end

				if activeDragStop then activeDragStop() end
				activeDragStop = common.startDragTracking(sliderTrack, function(x)
					if activeDragSlot == slotState then
						applySliderAtX(x, true)
					end
				end)
			end
		end)

		encoderSlots[slotIdx] = slotState
	end

	userInput.InputEnded:Connect(function(inp)
		if activeDragSlot and (inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch) then
			local finishedSlot = activeDragSlot
			finishedSlot.sliderStroke.Color = common.color.strokeDim
			activeDragSlot = nil
			dragIsRelative = false
			dragLastX = nil
			dragGoboAccum = 0
			lastDraggedVal = nil
			if activeDragStop then
				activeDragStop()
				activeDragStop = nil
			end
			obj.refresh()
		end
	end)

	local tricksPane = Instance.new('Frame')
	tricksPane.Name = 'tricksPane'
	tricksPane.Position = UDim2.fromOffset(184, 18)
	tricksPane.Size = UDim2.fromOffset(1186, 230)
	tricksPane.BackgroundTransparency = 1
	tricksPane.Visible = false
	tricksPane.ZIndex = 46
	tricksPane.Parent = drawer

	local function makeCard(x, w, titleText, resetFn)
		local card = Instance.new('Frame')
		card.Position = UDim2.fromOffset(x, 0)
		card.Size = UDim2.fromOffset(w, 230)
		card.BackgroundColor3 = common.color.tile
		card.BorderSizePixel = 0
		card.ZIndex = 47
		card.Parent = tricksPane
		makeCorner(card, 14)
		makeStroke(card, common.color.strokeDim, 1.5, 0.28)

		local hdr = Instance.new('TextLabel')
		hdr.Position = UDim2.fromOffset(14, 10)
		hdr.Size = UDim2.fromOffset(w - 92, 22)
		hdr.BackgroundTransparency = 1
		hdr.FontFace = common.font.bold
		hdr.Text = titleText
		hdr.TextColor3 = common.color.textDim
		hdr.TextSize = 13
		hdr.TextXAlignment = Enum.TextXAlignment.Left
		hdr.ZIndex = 48
		hdr.Parent = card

		if resetFn then
			local resetBtn = Instance.new('TextButton')
			resetBtn.AnchorPoint = Vector2.new(1, 0)
			resetBtn.Position = UDim2.new(1, -12, 0, 8)
			resetBtn.Size = UDim2.fromOffset(66, 26)
			resetBtn.BackgroundColor3 = common.color.black
			resetBtn.AutoButtonColor = false
			resetBtn.FontFace = common.font.semiBold
			resetBtn.Text = lt('reset')
			resetBtn.TextColor3 = common.color.textDim
			resetBtn.TextSize = 13
			resetBtn.ZIndex = 48
			resetBtn.Parent = card
			makeCorner(resetBtn, 8)
			makeStroke(resetBtn, common.color.strokeDim, 1, 0.35)
			registerLocaleLabel(resetBtn, 'reset')
			resetBtn.MouseButton1Click:Connect(resetFn)
		end

		return card
	end

	local matrixCard = makeCard(0, 292, 'FIXTURE MATRIX', nil)

	local activeBadge = Instance.new('Frame')
	activeBadge.AnchorPoint = Vector2.new(1, 0)
	activeBadge.Position = UDim2.new(1, -12, 0, 8)
	activeBadge.Size = UDim2.fromOffset(118, 26)
	activeBadge.BackgroundColor3 = common.color.black
	activeBadge.BorderSizePixel = 0
	activeBadge.ZIndex = 48
	activeBadge.Parent = matrixCard
	makeCorner(activeBadge, 8)
	local activeBadgeStroke = makeStroke(activeBadge, common.color.strokeDim, 1, 0.3)

	local activeBadgeLbl = Instance.new('TextLabel')
	activeBadgeLbl.Size = UDim2.fromScale(1, 1)
	activeBadgeLbl.BackgroundTransparency = 1
	activeBadgeLbl.FontFace = common.font.monoBold
	activeBadgeLbl.Text = '0 / 0'
	activeBadgeLbl.TextColor3 = common.color.textDim
	activeBadgeLbl.TextSize = 12
	activeBadgeLbl.ZIndex = 49
	activeBadgeLbl.Parent = activeBadge

	local matrixBox = Instance.new('Frame')
	matrixBox.Position = UDim2.fromOffset(12, 42)
	matrixBox.Size = UDim2.fromOffset(268, 52)
	matrixBox.BackgroundColor3 = common.color.black
	matrixBox.BorderSizePixel = 0
	matrixBox.ZIndex = 48
	matrixBox.Parent = matrixCard
	makeCorner(matrixBox, 10)
	makeStroke(matrixBox, common.color.strokeDim, 1, 0.35)

	local matrixDots = {}
	for dIdx = 1, 24 do
		local col = (dIdx - 1) % 12
		local row = math.floor((dIdx - 1) / 12)
		local dot = Instance.new('Frame')
		dot.Position = UDim2.fromOffset(12 + col * 21, 9 + row * 20)
		dot.Size = UDim2.fromOffset(14, 14)
		dot.BackgroundColor3 = common.color.tileHover
		dot.BorderSizePixel = 0
		dot.ZIndex = 49
		dot.Parent = matrixBox
		makeCorner(dot, 999)
		matrixDots[dIdx] = dot
	end

	local function makeMatrixBtn(label, x, y, w, isCirc)
		local f = Instance.new('Frame')
		f.Position = UDim2.fromOffset(x, y)
		f.Size = UDim2.fromOffset(w, 52)
		f.BackgroundColor3 = common.color.black
		f.BorderSizePixel = 0
		f.ZIndex = 48
		f.Parent = matrixCard
		makeCorner(f, 10)
		local st = makeStroke(f, common.color.strokeDim, 1.5, 0.35)

		local bar = Instance.new('Frame')
		bar.AnchorPoint = Vector2.new(0.5, 1)
		bar.Position = UDim2.new(0.5, 0, 1, -4)
		bar.Size = UDim2.fromOffset(math.floor(w * 0.45), 3)
		bar.BackgroundColor3 = common.color.red
		bar.BorderSizePixel = 0
		bar.ZIndex = 49
		bar.Parent = f
		makeCorner(bar, 999)

		if isCirc then
			local lBtn = Instance.new('TextButton')
			lBtn.Size = UDim2.fromOffset(56, 46)
			lBtn.BackgroundTransparency = 1
			lBtn.FontFace = common.font.bold
			lBtn.Text = '<'
			lBtn.TextColor3 = common.color.textDim
			lBtn.TextSize = 20
			lBtn.ZIndex = 49
			lBtn.Parent = f

			local mLbl = Instance.new('TextLabel')
			mLbl.Position = UDim2.fromOffset(56, 0)
			mLbl.Size = UDim2.fromOffset(w - 112, 44)
			mLbl.BackgroundTransparency = 1
			mLbl.FontFace = common.font.semiBold
			mLbl.Text = lt('circular')
			mLbl.TextColor3 = common.color.text
			mLbl.TextSize = 15
			mLbl.ZIndex = 49
			mLbl.Parent = f

			local rBtn = Instance.new('TextButton')
			rBtn.AnchorPoint = Vector2.new(1, 0)
			rBtn.Position = UDim2.fromScale(1, 0)
			rBtn.Size = UDim2.fromOffset(56, 46)
			rBtn.BackgroundTransparency = 1
			rBtn.FontFace = common.font.bold
			rBtn.Text = '>'
			rBtn.TextColor3 = common.color.textDim
			rBtn.TextSize = 20
			rBtn.ZIndex = 49
			rBtn.Parent = f

			lBtn.MouseButton1Click:Connect(function()
				shared.tricks.circular = (shared.tricks.circular or 0) - 1
				fixtureEngine.refreshSelectionHighlight()
				shared.emit('encoderStateChanged')
			end)
			rBtn.MouseButton1Click:Connect(function()
				shared.tricks.circular = (shared.tricks.circular or 0) + 1
				fixtureEngine.refreshSelectionHighlight()
				shared.emit('encoderStateChanged')
			end)
			return {frame = f, stroke = st, label = mLbl, bar = bar}
		else
			local b = Instance.new('TextButton')
			b.Size = UDim2.fromScale(1, 1)
			b.BackgroundTransparency = 1
			b.FontFace = common.font.semiBold
			b.Text = lt(label)
			b.TextColor3 = common.color.text
			b.TextSize = 15
			b.ZIndex = 49
			b.Parent = f
			registerLocaleLabel(b, label)
			return {frame = f, stroke = st, button = b, bar = bar}
		end
	end

	local hlToggle = makeMatrixBtn('highlight', 12, 104, 129, false)
	local shufToggle = makeMatrixBtn('shuffle', 151, 104, 129, false)
	local circToggle = makeMatrixBtn('circular', 12, 166, 268, true)

	hlToggle.button.MouseButton1Click:Connect(function()
		shared.tricks.highlight = not shared.tricks.highlight
		fixtureEngine.refreshSelectionHighlight()
		shared.emit('encoderStateChanged')
	end)
	shufToggle.button.MouseButton1Click:Connect(function()
		shared.tricks.shuffle = not shared.tricks.shuffle
		fixtureEngine.refreshSelectionHighlight()
		shared.emit('encoderStateChanged')
	end)

	local function makeCompactStepper(parentCard, title, x, y, w, h, onStep)
		local f = Instance.new('Frame')
		f.Position = UDim2.fromOffset(x, y)
		f.Size = UDim2.fromOffset(w, h)
		f.BackgroundColor3 = common.color.black
		f.BorderSizePixel = 0
		f.ZIndex = 48
		f.Parent = parentCard
		makeCorner(f, 10)
		local fStroke = makeStroke(f, common.color.strokeDim, 1.5, 0.35)

		local tLbl = Instance.new('TextLabel')
		tLbl.Position = UDim2.fromOffset(0, 5)
		tLbl.Size = UDim2.fromOffset(w, 20)
		tLbl.BackgroundTransparency = 1
		tLbl.FontFace = common.font.semiBold
		tLbl.Text = lt(title)
		tLbl.TextColor3 = common.color.textDim
		tLbl.TextSize = 13
		tLbl.ZIndex = 49
		tLbl.Parent = f
		registerLocaleLabel(tLbl, title)

		local minus = Instance.new('TextButton')
		minus.Position = UDim2.fromOffset(4, h - 38)
		minus.Size = UDim2.fromOffset(34, 34)
		minus.BackgroundTransparency = 1
		minus.FontFace = common.font.bold
		minus.Text = '-'
		minus.TextColor3 = common.color.textDim
		minus.TextSize = 20
		minus.ZIndex = 49
		minus.Parent = f

		local valLbl = Instance.new('TextLabel')
		valLbl.Position = UDim2.fromOffset(36, h - 38)
		valLbl.Size = UDim2.fromOffset(w - 72, 34)
		valLbl.BackgroundTransparency = 1
		valLbl.FontFace = common.font.monoBold
		valLbl.Text = lt('none')
		valLbl.TextColor3 = common.color.textDim
		valLbl.TextSize = 16
		valLbl.ZIndex = 49
		valLbl.Parent = f

		local plus = Instance.new('TextButton')
		plus.AnchorPoint = Vector2.new(1, 0)
		plus.Position = UDim2.new(1, -4, 0, h - 38)
		plus.Size = UDim2.fromOffset(34, 34)
		plus.BackgroundTransparency = 1
		plus.FontFace = common.font.bold
		plus.Text = '+'
		plus.TextColor3 = common.color.textDim
		plus.TextSize = 20
		plus.ZIndex = 49
		plus.Parent = f

		minus.MouseButton1Click:Connect(function() onStep(-1) end)
		plus.MouseButton1Click:Connect(function() onStep(1) end)
		return {frame = f, stroke = fStroke, val = valLbl, minus = minus, plus = plus}
	end

	local function stepOptInt(cur, delta, minV, maxV)
		if cur == nil then return delta > 0 and minV or nil end
		local nextV = cur + delta
		if nextV < minV then return nil end
		return math.min(nextV, maxV or 32)
	end

	local function stepWings(cur, delta)
		local v = (cur or 0) + delta
		if v == 0 then return nil end
		return math.clamp(v, -8, 8)
	end

	local steppers = {}

	local selCard = makeCard(306, 388, 'SELECTION SLICING', function()
		shared.tricks.single = nil
		shared.tricks.selGroups = nil
		shared.tricks.selBlocks = nil
		shared.tricks.selWings = nil
		shared.tricks.shuffle = false
		shared.tricks.circular = 0
		fixtureEngine.refreshSelectionHighlight()
		shared.emit('encoderStateChanged')
	end)

	local quickPresets = {
		{key = 'odd', label = 'Odd', fn = function()
			if shared.tricks.selGroups == 2 and shared.tricks.single == 1 then
				shared.tricks.selGroups = nil; shared.tricks.single = nil
			else
				shared.tricks.selGroups = 2; shared.tricks.single = 1
			end
		end},
		{key = 'even', label = 'Even', fn = function()
			if shared.tricks.selGroups == 2 and shared.tricks.single == 2 then
				shared.tricks.selGroups = nil; shared.tricks.single = nil
			else
				shared.tricks.selGroups = 2; shared.tricks.single = 2
			end
		end},
		{key = 'wings2', label = 'Wings 2', fn = function()
			if shared.tricks.selWings == 2 and shared.tricks.alignWings == 2 then
				shared.tricks.selWings = nil; shared.tricks.alignWings = nil
			else
				shared.tricks.selWings = 2; shared.tricks.alignWings = 2
			end
		end},
		{key = 'step1', label = '1-by-1', fn = function()
			if shared.tricks.single ~= nil and shared.tricks.selGroups == nil then
				shared.tricks.single = nil
			else
				shared.tricks.selGroups = nil; shared.tricks.selBlocks = nil; shared.tricks.single = 1
			end
		end},
	}

	local quickBtns = {}
	for qIdx, qp in quickPresets do
		local qb = Instance.new('TextButton')
		qb.Position = UDim2.fromOffset(12 + (qIdx - 1) * 92, 42)
		qb.Size = UDim2.fromOffset(86, 34)
		qb.BackgroundColor3 = common.color.black
		qb.AutoButtonColor = false
		qb.FontFace = common.font.semiBold
		qb.Text = qp.label
		qb.TextColor3 = common.color.textDim
		qb.TextSize = 13
		qb.ZIndex = 48
		qb.Parent = selCard
		makeCorner(qb, 9)
		local qs = makeStroke(qb, common.color.strokeDim, 1.5, 0.35)
		qb.MouseButton1Click:Connect(function()
			qp.fn()
			fixtureEngine.refreshSelectionHighlight()
			shared.emit('encoderStateChanged')
		end)
		quickBtns[qp.key] = {btn = qb, stroke = qs}
	end

	steppers.single = makeCompactStepper(selCard, 'single', 12, 86, 177, 62, function(d)
		shared.tricks.single = stepOptInt(shared.tricks.single, d, 1, 64)
		fixtureEngine.refreshSelectionHighlight()
		shared.emit('encoderStateChanged')
	end)
	steppers.selGroups = makeCompactStepper(selCard, 'groups', 199, 86, 177, 62, function(d)
		shared.tricks.selGroups = stepOptInt(shared.tricks.selGroups, d, 2, 32)
		fixtureEngine.refreshSelectionHighlight()
		shared.emit('encoderStateChanged')
	end)
	steppers.selBlocks = makeCompactStepper(selCard, 'blocks', 12, 156, 177, 62, function(d)
		shared.tricks.selBlocks = stepOptInt(shared.tricks.selBlocks, d, 2, 32)
		fixtureEngine.refreshSelectionHighlight()
		shared.emit('encoderStateChanged')
	end)
	steppers.selWings = makeCompactStepper(selCard, 'wings', 199, 156, 177, 62, function(d)
		shared.tricks.selWings = stepWings(shared.tricks.selWings, d)
		fixtureEngine.refreshSelectionHighlight()
		shared.emit('encoderStateChanged')
	end)

	local alignCard = makeCard(706, 310, 'ALIGN & FANNING', function()
		shared.tricks.align = 'none'
		shared.tricks.alignGroups = nil
		shared.tricks.alignBlocks = nil
		shared.tricks.alignWings = nil
		shared.emit('encoderStateChanged')
	end)

	local alignModeBtns = {}
	local alignList = common.alignModes or {'none', '<', '>', '><', '<>', '-><', '-<>'}
	for aIdx, am in alignList do
		local ab = Instance.new('TextButton')
		ab.Position = UDim2.fromOffset(10 + (aIdx - 1) * 42, 42)
		ab.Size = UDim2.fromOffset(38, 52)
		ab.BackgroundColor3 = common.color.black
		ab.AutoButtonColor = false
		ab.FontFace = common.font.monoBold
		ab.Text = am == 'none' and 'Off' or am
		ab.TextColor3 = common.color.textDim
		ab.TextSize = am == 'none' and 11 or 14
		ab.ZIndex = 48
		ab.Parent = alignCard
		makeCorner(ab, 8)
		local as = makeStroke(ab, common.color.strokeDim, 1.5, 0.35)
		ab.MouseButton1Click:Connect(function()
			shared.tricks.align = am
			shared.emit('encoderStateChanged')
		end)
		alignModeBtns[am] = {btn = ab, stroke = as}
	end

	steppers.alignGroups = makeCompactStepper(alignCard, 'groups', 10, 114, 94, 96, function(d)
		shared.tricks.alignGroups = stepOptInt(shared.tricks.alignGroups, d, 2, 32)
		shared.emit('encoderStateChanged')
	end)
	steppers.alignBlocks = makeCompactStepper(alignCard, 'blocks', 108, 114, 94, 96, function(d)
		shared.tricks.alignBlocks = stepOptInt(shared.tricks.alignBlocks, d, 2, 32)
		shared.emit('encoderStateChanged')
	end)
	steppers.alignWings = makeCompactStepper(alignCard, 'wings', 206, 114, 94, 96, function(d)
		shared.tricks.alignWings = stepWings(shared.tricks.alignWings, d)
		shared.emit('encoderStateChanged')
	end)

	local sweepCard = makeCard(1024, 164, 'ALIGN SWEEP', function()
		shared.sweepTiming = {delayFrom = 0, delayTo = 0, fadeFrom = 0, fadeTo = 0, mode = 'align'}
		shared.emit('encoderStateChanged')
	end)
	local sweepSymModes = {'align', '>', '<', '<>', '><'}
	local sweepSymLabels = {align = 'Align', ['>'] = '>', ['<'] = '<', ['<>'] = '<>', ['><'] = '><', left = '>', right = '<', ['center-out'] = '<>', ['edges-in'] = '><'}
	local symBtn = Instance.new('TextButton')
	symBtn.Position = UDim2.fromOffset(8, 44)
	symBtn.Size = UDim2.fromOffset(148, 34)
	symBtn.BackgroundColor3 = common.color.tile
	symBtn.AutoButtonColor = false
	symBtn.FontFace = common.font.bold
	symBtn.Text = 'Dir: Align'
	symBtn.TextColor3 = common.color.white
	symBtn.TextSize = 13
	symBtn.ZIndex = 48
	symBtn.Parent = sweepCard
	makeCorner(symBtn, 8)
	local symStroke = makeStroke(symBtn, common.color.strokeDim, 1.5)
	symBtn.MouseButton1Click:Connect(function()
		shared.sweepTiming = shared.sweepTiming or {delayFrom = 0, delayTo = 0, fadeFrom = 0, fadeTo = 0, mode = 'left'}
		local idx = table.find(sweepSymModes, shared.sweepTiming.mode or 'left') or 1
		shared.sweepTiming.mode = sweepSymModes[(idx % #sweepSymModes) + 1]
		shared.emit('encoderStateChanged')
	end)

	steppers.sweepDelay = makeCompactStepper(sweepCard, 'delay (s)', 8, 86, 148, 58, function(d)
		shared.sweepTiming = shared.sweepTiming or {delayFrom = 0, delayTo = 0, fadeFrom = 0, fadeTo = 0, mode = 'left'}
		shared.sweepTiming.delayTo = math.clamp(math.round(((shared.sweepTiming.delayTo or 0) + d * 0.2) * 10) / 10, 0, 5)
		shared.emit('encoderStateChanged')
	end)
	steppers.sweepFade = makeCompactStepper(sweepCard, 'fade (s)', 8, 150, 148, 58, function(d)
		shared.sweepTiming = shared.sweepTiming or {delayFrom = 0, delayTo = 0, fadeFrom = 0, fadeTo = 0, mode = 'left'}
		shared.sweepTiming.fadeTo = math.clamp(math.round(((shared.sweepTiming.fadeTo or 0) + d * 0.2) * 10) / 10, 0, 5)
		shared.emit('encoderStateChanged')
	end)

	local presetStack = Instance.new('Frame')
	presetStack.Name = 'presetStack'
	presetStack.Position = UDim2.fromOffset(1388, 18)
	presetStack.Size = UDim2.fromOffset(168, 230)
	presetStack.BackgroundTransparency = 1
	presetStack.ZIndex = 46
	presetStack.Parent = drawer

	local function makePresetBtn(name, yPos, isDefault)
		local b = Instance.new('TextButton')
		b.Name = name
		b.Position = UDim2.fromOffset(0, yPos)
		b.Size = UDim2.fromOffset(168, 48)
		b.BackgroundColor3 = isDefault and common.color.black or common.color.tile
		b.AutoButtonColor = false
		b.FontFace = common.font.regular
		b.TextColor3 = common.color.text
		b.TextSize = 22
		b.ZIndex = 47
		b.Parent = presetStack
		makeCorner(b, 12)
		registerLocaleLabel(b, name)
		b.MouseButton1Click:Connect(function()
			local targetAttr = shared.selectedAttr or 'dim'
			if isSweepEditingAttr(targetAttr) then
				setSweepAttrVal(targetAttr, name, 'preset')
			else
				pushFixtureUndo('preset ' .. name)
				fixtureEngine.setAttrOnSelections(shared.selections, targetAttr, name, 'preset', true)
			end
			obj.refresh()
		end)
		return b
	end

	makePresetBtn('high', 0, false)
	makePresetBtn('low', 56, false)
	local defBtn = makePresetBtn('default', 112, true)

	local locateBtn = Instance.new('TextButton')
	locateBtn.Name = 'locate'
	locateBtn.Position = UDim2.fromOffset(0, 168)
	locateBtn.Size = UDim2.fromOffset(80, 52)
	locateBtn.BackgroundColor3 = common.color.tile
	locateBtn.AutoButtonColor = false
	locateBtn.FontFace = common.font.bold
	locateBtn.TextColor3 = common.color.white
	locateBtn.TextSize = 18
	locateBtn.ZIndex = 47
	locateBtn.Parent = presetStack
	makeCorner(locateBtn, 12)
	registerLocaleLabel(locateBtn, 'locate')
	locateBtn.MouseButton1Click:Connect(function()
		if fixtureEngine.locateSelections then
			fixtureEngine.locateSelections(shared.selections, true)
			obj.refresh()
		end
	end)

	local oopsBtn = Instance.new('TextButton')
	oopsBtn.Name = 'oops'
	oopsBtn.Position = UDim2.fromOffset(88, 168)
	oopsBtn.Size = UDim2.fromOffset(80, 52)
	oopsBtn.BackgroundColor3 = common.color.tile
	oopsBtn.AutoButtonColor = false
	oopsBtn.FontFace = common.font.bold
	oopsBtn.TextColor3 = common.color.textDim
	oopsBtn.TextSize = 18
	oopsBtn.ZIndex = 47
	oopsBtn.Parent = presetStack
	makeCorner(oopsBtn, 12)
	registerLocaleLabel(oopsBtn, 'oops')
	oopsBtn.MouseButton1Click:Connect(function()
		if shared.undo then
			shared.undo(function(snap)
				if fixtureEngine.applyBaseSnapshot then
					fixtureEngine.applyBaseSnapshot(snap, true)
					obj.refresh()
				end
			end)
		end
	end)

	pagePillBtn.MouseButton1Click:Connect(function()
		if getEncTab() == 'tricks' then
			setEncTab('attributes')
		else
			curFlatPage = (curFlatPage % #flatPages) + 1
			obj.refresh()
		end
	end)
	pagePillBtn.MouseButton2Click:Connect(function()
		if getEncTab() == 'tricks' then
			setEncTab('attributes')
		else
			curFlatPage = ((curFlatPage - 2) % #flatPages) + 1
			obj.refresh()
		end
	end)

	tricksTabBtn.MouseButton1Click:Connect(function()
		setEncTab(getEncTab() == 'tricks' and 'attributes' or 'tricks')
	end)

	function obj.refresh()
		local isOpen = isEncOpen()
		if not isOpen and activeDragSlot then
			activeDragSlot.sliderStroke.Color = common.color.strokeDim
			activeDragSlot = nil
			dragIsRelative = false
			dragLastX = nil
			dragGoboAccum = 0
			lastDraggedVal = nil
			if activeDragStop then
				activeDragStop()
				activeDragStop = nil
			end
		end
		drawer.Visible = isOpen
		backdrop.Visible = isOpen
		local onAttrs = getEncTab() ~= 'tricks'
		attrPane.Visible = onAttrs
		tricksPane.Visible = not onAttrs

		tricksTabBtn.BackgroundColor3 = (not onAttrs) and common.color.tileHover or common.color.tile
		tricksTabBtn.TextColor3 = (not onAttrs) and common.color.white or common.color.textDim
		tricksTabStroke.Color = (not onAttrs) and common.color.white or common.color.stroke

		precBtn.Text = (precisionMode == 'fine') and 'Fine (0.2x)' or 'Coarse (1x)'
		precStroke.Color = (precisionMode == 'fine') and common.color.yellow or common.color.stroke

		local pg = flatPages[curFlatPage] or flatPages[1]
		pagePillBtn.Text = `{common.theme.titleCase(lt(pg.catName))}\n({curFlatPage}/{#flatPages})`

		local pageHasColor = false
		for _, a in (pg.attrs or {}) do
			if SWEEP_COLOR_ATTRS[a] then
				pageHasColor = true
				break
			end
		end
		sweepBar.Visible = isOpen and onAttrs and pageHasColor
		if sweepBar.Visible then
			local curT = shared.sweepTarget or 'live'
			for m, info in sweepTargetBtns do
				local on = (curT == m)
				info.btn.BackgroundColor3 = on and common.color.tileHover or common.color.tile
				info.lbl.TextColor3 = on and common.color.white or common.color.textDim
				info.stroke.Color = on and common.color.white or common.color.stroke
				info.stroke.Transparency = on and 0 or 0.45
				if info.dot and shared.getSweepColor then
					local c = shared.getSweepColor(m)
					info.dot.BackgroundColor3 = Color3.fromRGB(c[1] or 255, c[2] or 255, c[3] or 255)
				end
			end
		end

		local supported = fixtureEngine.getSupportedAttributes(shared.selections)
		local hasSelection = #shared.selections > 0
		noSelBubble.Visible = isOpen and (not hasSelection) and not (pageHasColor and (shared.sweepTarget == 'L' or shared.sweepTarget == 'H'))
		for slotIdx = 1, 4 do
			local slot = encoderSlots[slotIdx]
			local attrName = pg.attrs[slotIdx]
			slot.attr = attrName
			if not attrName then
				slot.card.Visible = false
			else
				slot.card.Visible = true
				local sweepMode = isSweepEditingAttr(attrName)
				local isSup = sweepMode or (not hasSelection) or (supported[attrName] == true)
				slot.supported = isSup
				local isSel = (shared.selectedAttr == attrName)
				slot.title.Text = common.theme.titleCase(lt(attrName))
				slot.title.TextColor3 = isSel and common.color.white or (isSup and common.color.text or common.color.textMuted)
				slot.stroke.Color = isSel and common.color.white or common.color.stroke
				slot.stroke.Transparency = isSel and 0 or (isSup and 0.2 or 0.55)
				if sweepMode or (isSup and hasSelection) then
					local avg = sweepMode and getSweepAttrVal(attrName) or fixtureEngine.getSelectionAvgAttr(shared.selections, attrName)
					slot.valBtn.Text = formatAttrVal(attrName, avg)
					slot.valBtn.TextColor3 = common.color.white
					local lo, hi = getAttrBounds(attrName)
					local frac = (avg ~= nil and math.abs(hi - lo) > 0.001) and math.clamp((avg - lo) / (hi - lo), 0, 1) or 0
					slot.sliderFill.Size = UDim2.fromScale(frac, 1)
					slot.sliderThumb.Position = UDim2.fromScale(frac, 0.5)
					slot.sliderThumb.Visible = true
				else
					slot.valBtn.Text = isSup and '--' or 'N/A'
					slot.valBtn.TextColor3 = common.color.textMuted
					slot.sliderFill.Size = UDim2.fromScale(0, 1)
					slot.sliderThumb.Visible = false
				end
			end
		end

		defBtn.Visible = (shared.selectedAttr ~= 'hue')
		local canUndo = shared.undoStack and #shared.undoStack > 0
		oopsBtn.TextColor3 = canUndo and common.color.white or common.color.textDim
		oopsBtn.BackgroundColor3 = canUndo and common.color.cardSetBot or common.color.tile

		local locFn = shared.locale and shared.locale.t or function(s) return s end
		local tr = shared.tricks
		local rawList = fixtureEngine.resolveSelections(shared.selections, false)
		local trickList = fixtureEngine.resolveSelections(shared.selections, true)
		local rawUnits, trickUnits = #rawList, #trickList

		activeBadgeLbl.Text = rawUnits > 0 and `{trickUnits} / {rawUnits} active` or 'no selection'
		local isSliced = rawUnits > 0 and trickUnits ~= rawUnits
		activeBadgeLbl.TextColor3 = isSliced and common.color.yellow or (rawUnits > 0 and common.color.white or common.color.textMuted)
		activeBadgeStroke.Color = isSliced and common.color.yellow or common.color.strokeDim

		local activeSet = {}
		for _, u in trickList do activeSet[u] = true end
		for dIdx = 1, 24 do
			local dot = matrixDots[dIdx]
			if dIdx <= rawUnits then
				local u = rawList[dIdx]
				if activeSet[u] then
					dot.BackgroundColor3 = tr.highlight and common.color.yellow or common.color.green
				else
					dot.BackgroundColor3 = Color3.fromRGB(55, 55, 62)
				end
			else
				dot.BackgroundColor3 = Color3.fromRGB(28, 28, 32)
			end
		end

		hlToggle.button.TextColor3 = tr.highlight and common.color.yellow or common.color.text
		hlToggle.bar.BackgroundColor3 = tr.highlight and common.color.yellow or common.color.red
		hlToggle.stroke.Color = tr.highlight and common.color.yellow or common.color.strokeDim
		shufToggle.bar.BackgroundColor3 = tr.shuffle and common.color.green or common.color.red
		shufToggle.stroke.Color = tr.shuffle and common.color.green or common.color.strokeDim
		local circOn = (tr.circular or 0) ~= 0
		circToggle.bar.BackgroundColor3 = circOn and common.color.green or common.color.red
		circToggle.stroke.Color = circOn and common.color.green or common.color.strokeDim
		circToggle.label.Text = circOn and `{locFn('circular')} ({tr.circular})` or locFn('circular')

		local function setQuickState(k, on)
			local q = quickBtns[k]
			if not q then return end
			q.btn.BackgroundColor3 = on and common.color.cardSetBot or common.color.black
			q.btn.TextColor3 = on and common.color.white or common.color.textDim
			q.stroke.Color = on and common.color.white or common.color.strokeDim
		end
		setQuickState('odd', tr.selGroups == 2 and tr.single == 1)
		setQuickState('even', tr.selGroups == 2 and tr.single == 2)
		setQuickState('wings2', tr.selWings == 2)
		setQuickState('step1', tr.single ~= nil and tr.selGroups == nil)

		local curAlign = tr.align or 'none'
		for am, objA in alignModeBtns do
			local on = (curAlign == am)
			objA.btn.BackgroundColor3 = on and (am == 'none' and common.color.tileHover or common.color.cardSetBot) or common.color.black
			objA.btn.TextColor3 = on and common.color.white or common.color.textDim
			objA.stroke.Color = on and common.color.white or common.color.strokeDim
		end

		local function styleStepper(st, v)
			local active = v ~= nil and v ~= 'none'
			st.val.Text = active and locFn(tostring(v)) or locFn('none')
			st.val.TextColor3 = active and common.color.white or common.color.textDim
			st.frame.BackgroundColor3 = active and common.color.cardSetBot or common.color.black
			st.stroke.Color = active and common.color.white or common.color.strokeDim
			st.minus.TextColor3 = active and common.color.white or common.color.textDim
			st.plus.TextColor3 = active and common.color.white or common.color.textDim
		end
		styleStepper(steppers.single, tr.single)
		styleStepper(steppers.selGroups, tr.selGroups)
		styleStepper(steppers.selBlocks, tr.selBlocks)
		styleStepper(steppers.selWings, tr.selWings)
		styleStepper(steppers.alignGroups, tr.alignGroups)
		styleStepper(steppers.alignBlocks, tr.alignBlocks)
		styleStepper(steppers.alignWings, tr.alignWings)
		local sw = shared.sweepTiming or {delayTo = 0, fadeTo = 0, mode = 'left'}
		local dTo = tonumber(sw.delayTo) or 0
		local fTo = tonumber(sw.fadeTo) or 0
		local effMode = (sw.mode == 'align') and (tr.align or '>') or (sw.mode or '>')
		local lblMode = (sw.mode == 'align') and ('Align (' .. tostring(effMode == 'none' and '>' or effMode) .. ')') or (sweepSymLabels[effMode] or '>')
		symBtn.Text = 'Dir: ' .. lblMode
		local swActive = (dTo > 0.01 or fTo > 0.01)
		symStroke.Color = swActive and Color3.fromRGB(80, 210, 255) or common.color.strokeDim
		styleStepper(steppers.sweepDelay, dTo > 0.01 and string.format('0..%.1f', dTo) or nil)
		styleStepper(steppers.sweepFade, fTo > 0.01 and string.format('0..%.1f', fTo) or nil)
	end

	shared.on('selectionChanged', function()
		if shared.tricks.highlight then
			fixtureEngine.refreshSelectionHighlight()
		end
		obj.refresh()
	end)
	shared.on('undoChanged', function()
		obj.refresh()
	end)
	shared.on('encoderStateChanged', function()
		obj.refresh()
	end)
	shared.on('attrChanged', function()
		if isEncOpen() and not activeDragSlot then
			obj.refresh()
		end
	end)
	shared.on('sweepTargetChanged', function()
		if isEncOpen() then
			obj.refresh()
		end
	end)
	shared.on('sweepColorsChanged', function()
		if isEncOpen() and not activeDragSlot then
			obj.refresh()
		end
	end)

	return obj
end

return encoders
