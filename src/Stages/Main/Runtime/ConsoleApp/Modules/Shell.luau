--[[
  the outer console frame & navigation shell ! renders the top bar, bottom bar, tabs &
  pages strip, Extras hub, Show File menu, Management menu, Record bar, Blind/Freeze/
  Blackout toggles, auto-save profile pill animation, and multi-screen display modes
  (extend / duplicate / primary / secondary)
]]
local runService = game:GetService('RunService')
local userInput = game:GetService('UserInputService')

local controller = {}

local shared = nil
local common = nil
local fixtureEngine = nil
local modals = nil
local editors = nil
local encoders = nil
local canvasMod = nil
local keybinds = nil
local addonsUi = nil

local dockScreenGui = nil
local dockBar = nil
local instances = {}
local activeInstance = nil

function controller.getActiveInstance()
	return activeInstance or instances[1]
end

function controller.init(deps)
	shared = deps.shared
	common = deps.common
	fixtureEngine = deps.fixtureEngine
	effectEngine = deps.effectEngine
	stepEngine = deps.stepEngine
	timecodeEngine = deps.timecodeEngine
	modals = deps.modals
	editors = deps.editors
	encoders = deps.encoders
	canvasMod = deps.canvas
	keybinds = deps.keybinds
	addonsUi = deps.addonsUi
	dockScreenGui = deps.screenGui

	dockBar = Instance.new('Frame')
	dockBar.Name = 'viewportDock'
	dockBar.AnchorPoint = Vector2.new(0.5, 1)
	dockBar.Position = UDim2.fromScale(0.5, 1)
	dockBar.Size = UDim2.fromScale(1, 0.5)
	dockBar.BackgroundTransparency = 1
	dockBar.ZIndex = 10
	dockBar.Parent = dockScreenGui

	local dockLayout = Instance.new('UIListLayout')
	dockLayout.FillDirection = Enum.FillDirection.Horizontal
	dockLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	dockLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	dockLayout.Padding = UDim.new(0, 6)
	dockLayout.SortOrder = Enum.SortOrder.LayoutOrder
	dockLayout.Parent = dockBar

	dockBar:GetPropertyChangedSignal('AbsoluteSize'):Connect(function()
		controller.relayoutDock()
	end)

	local numpadMap = {
		KeypadOne = 'kp1',
		KeypadTwo = 'kp2',
		KeypadThree = 'kp3',
		KeypadFour = 'kp4',
		KeypadFive = 'kp5',
		KeypadSix = 'kp6',
		KeypadSeven = 'kp7',
		KeypadEight = 'kp8',
		KeypadNine = 'kp9',
		KeypadZero = 'kp0',
	}
	userInput.InputBegan:Connect(function(inp, _gameProcessed)
		if userInput:GetFocusedTextBox() ~= nil then return end
		if inp.UserInputType ~= Enum.UserInputType.Keyboard then return end
		if not shared or not shared.unlocked or not shared.showfile then return end
		if keybinds and keybinds._capturing then return end

		local isCmdHotkey = (inp.KeyCode == Enum.KeyCode.K and (userInput:IsKeyDown(Enum.KeyCode.LeftControl) or userInput:IsKeyDown(Enum.KeyCode.RightControl)))
			or inp.KeyCode == Enum.KeyCode.F2
			or inp.KeyCode == Enum.KeyCode.Backquote
		if isCmdHotkey then
			local targetCtrl = controller.getActiveInstance()
			if targetCtrl and targetCtrl.openCommandPalette then
				targetCtrl.openCommandPalette()
			end
			return
		end

		local slotTag = numpadMap[inp.KeyCode.Name]
		if not slotTag then return end

		local sf = shared.showfile
		local palName = sf and sf.activePalette
		local pal = palName and sf.keybindPalettes and sf.keybindPalettes[palName]
		if pal and pal[inp.KeyCode.Name] ~= nil then return end

		local targetCtrl = controller.getActiveInstance()
		if not targetCtrl or not targetCtrl.runNumpadHotkey then return end
		targetCtrl.runNumpadHotkey(slotTag)
	end)
end

local function makeCorner(p, r)
	local c = Instance.new('UICorner')
	c.CornerRadius = UDim.new(0, r or 14)
	c.Parent = p
	return c
end

local function makeStroke(p, col, thick, trans)
	local s = Instance.new('UIStroke')
	s.Color = col or common.color.stroke
	s.Thickness = thick or 1
	s.Transparency = trans or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	s.Parent = p
	return s
end

function controller.relayoutDock()
	local docked = {}
	for _, ctrl in instances do
		if ctrl.isDocked then
			table.insert(docked, ctrl)
		end
	end
	local count = #docked
	if count == 0 or not dockBar then return end

	local vpW = dockBar.AbsoluteSize.X
	local vpH = dockBar.AbsoluteSize.Y
	if vpW <= 1 or vpH <= 1 then return end

	local gap = 6
	local maxPerW = (vpW - gap * (count - 1) - 16) / count

	local targetW = math.min(maxPerW, vpH * 1.6)
	local targetH = targetW / 1.6
	local scale = targetW / 1600

	for i, ctrl in docked do
		ctrl.dockSlot.LayoutOrder = i
		ctrl.dockSlot.Size = UDim2.fromOffset(math.floor(targetW), math.floor(targetH))
		ctrl.uiScale.Scale = scale
	end
end

function controller.getInstances()
	return instances
end

function controller.mountPanel(surfaceGui, panelIndex)

	local initTab = shared.showfile and shared.showfile.activeTab or nil
	local initPage = shared.showfile and shared.showfile.activePage or 1
	if shared.showfile and shared.showfile.tabs then
		if not initTab or not shared.showfile.tabs[initTab] then
			initTab = shared.showfile.tabsOrder and shared.showfile.tabsOrder[1] or nil
		end
		local tObj = initTab and shared.showfile.tabs[initTab]
		if tObj and type(tObj.pages) == 'table' then
			local pageNums = {}
			for k, pg in tObj.pages do
				if type(pg) == 'table' and tonumber(k) then
					table.insert(pageNums, tonumber(k))
				end
			end
			table.sort(pageNums)
			if #pageNums > 0 then
				local baseIdx = table.find(pageNums, initPage) or 1
				initPage = pageNums[((baseIdx - 1 + (panelIndex - 1)) % #pageNums) + 1]
			end
		end
	end

	local ctrl = {
		index = panelIndex,
		surfaceGui = surfaceGui,
		isDocked = false,
		view = 'canvas',
		bottomPage = 1,
		tabsOpen = false,
		menuOpen = false,
		encoderOpen = false,
		encoderTab = 'attributes',
		activeTab = initTab,
		activePage = initPage,
	}

	function ctrl.getActiveTabKey()
		local sf = shared.showfile
		if not sf or not sf.tabs then return nil end
		local tName = ((shared.displayMode or 'extend') == 'extend') and ctrl.activeTab or sf.activeTab
		if not tName or not sf.tabs[tName] then
			tName = sf.tabsOrder and sf.tabsOrder[1] or nil
		end
		if tName and sf.tabs[tName] then
			return tName
		end
		for k in sf.tabs do
			return k
		end
		return nil
	end

	function ctrl.getActiveTab()
		local sf = shared.showfile
		local tName = ctrl.getActiveTabKey()
		return (sf and sf.tabs and tName) and sf.tabs[tName] or nil
	end

	function ctrl.getActivePage()
		local tab = ctrl.getActiveTab()
		if not tab or not tab.pages then return nil end
		local idx = ((shared.displayMode or 'extend') == 'extend') and (ctrl.activePage or 1) or (shared.showfile and shared.showfile.activePage or 1)
		return tab.pages[idx] or tab.pages[tostring(idx)] or tab.pages[1] or tab.pages['1']
	end

	function ctrl.getActivePageIndex()
		if (shared.displayMode or 'extend') == 'extend' then
			return ctrl.activePage or 1
		end
		return shared.showfile and shared.showfile.activePage or 1
	end

	local localeLabels = {}
	local function registerLocaleLabel(lbl, key)
		local lt = shared.locale and shared.locale.t or function(s) return s end
		lbl.Text = common.theme.titleCase(lt(key))
		table.insert(localeLabels, {label = lbl, key = key})
	end

	local players = game:GetService('Players')
	local localPlayer = players.LocalPlayer

	function ctrl.applyLocale()
		local lt = shared.locale and shared.locale.t or function(s) return s end
		for _, e in localeLabels do
			e.label.Text = common.theme.titleCase(lt(e.key))
		end
		if ctrl.encoders and ctrl.encoders.applyLocale then
			ctrl.encoders.applyLocale()
		end
	end

	surfaceGui:ClearAllChildren()

	local blankSurface = Instance.new('Frame')
	blankSurface.Name = 'detachedBlank'
	blankSurface.Size = UDim2.fromScale(1, 1)
	blankSurface.BackgroundColor3 = Color3.fromRGB(16, 16, 18)
	blankSurface.BorderSizePixel = 0
	blankSurface.Visible = false
	blankSurface.Parent = surfaceGui

	local dockSlot = Instance.new('Frame')
	dockSlot.Name = `dock_{panelIndex}`
	dockSlot.BackgroundColor3 = common.color.black
	dockSlot.BorderSizePixel = 0
	dockSlot.ClipsDescendants = true
	dockSlot.Visible = false
	dockSlot.Parent = dockBar
	ctrl.dockSlot = dockSlot

	surfaceGui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	if surfaceGui.CanvasSize.X < 3200 then
		surfaceGui.CanvasSize = Vector2.new(4000, 2500)
	end
	local function getSurfaceScale()
		return math.max(1, (surfaceGui and surfaceGui.CanvasSize.X or 4000) / 1600)
	end

	local board = Instance.new('Frame')
	board.Name = 'board'
	board.Size = UDim2.fromOffset(1600, 1000)
	board.BackgroundColor3 = common.color.black
	board.BorderSizePixel = 0
	board.ClipsDescendants = true
	board.Parent = surfaceGui
	ctrl.board = board

	local function claimPanelFocus(inp)
		local ut = inp.UserInputType
		if ut == Enum.UserInputType.MouseButton1 or ut == Enum.UserInputType.MouseButton2 or ut == Enum.UserInputType.Touch then
			activeInstance = ctrl
		end
	end
	board.InputBegan:Connect(claimPanelFocus)
	local hookedFocus = {}
	local function hookDescendantFocus(d)
		if not d:IsA('GuiObject') or hookedFocus[d] then return end
		hookedFocus[d] = true
		d.InputBegan:Connect(claimPanelFocus)
	end
	board.DescendantAdded:Connect(hookDescendantFocus)
	for _, d in board:GetDescendants() do
		hookDescendantFocus(d)
	end

	local uiScale = Instance.new('UIScale')
	uiScale.Scale = getSurfaceScale()
	uiScale.Parent = board
	ctrl.uiScale = uiScale

	local topHeader = Instance.new('Frame')
	topHeader.Name = 'topHeader'
	topHeader.Position = UDim2.fromOffset(14, -84)
	topHeader.Size = UDim2.fromOffset(1572, 68)
	topHeader.BackgroundColor3 = common.color.bar
	topHeader.BorderSizePixel = 0
	topHeader.ClipsDescendants = true
	topHeader.Visible = false
	topHeader.ZIndex = 60
	topHeader.Parent = board
	makeCorner(topHeader, 20)
	makeStroke(topHeader, common.color.stroke, 2.5, 0.1)

	local headerNormal = Instance.new('Frame')
	headerNormal.Name = 'headerNormal'
	headerNormal.Size = UDim2.fromOffset(1572, 68)
	headerNormal.BackgroundTransparency = 1
	headerNormal.ZIndex = 61
	headerNormal.Parent = topHeader

	local headerBrandLbl = Instance.new('TextLabel')
	headerBrandLbl.Name = 'headerBrand'
	headerBrandLbl.Position = UDim2.fromOffset(22, 0)
	headerBrandLbl.Size = UDim2.fromOffset(92, 68)
	headerBrandLbl.BackgroundTransparency = 1
	headerBrandLbl.FontFace = common.font.bold
	headerBrandLbl.Text = 'Blur V1'
	headerBrandLbl.TextColor3 = common.color.white
	headerBrandLbl.TextSize = 23
	headerBrandLbl.TextXAlignment = Enum.TextXAlignment.Left
	headerBrandLbl.ZIndex = 63
	headerBrandLbl.Parent = headerNormal

	local brandBox = Instance.new('TextButton')
	brandBox.Name = 'brandBox'
	brandBox.Position = UDim2.fromOffset(122, 12)
	brandBox.Size = UDim2.fromOffset(146, 44)
	brandBox.BackgroundColor3 = common.color.tile
	brandBox.Text = ''
	brandBox.AutoButtonColor = false
	brandBox.BorderSizePixel = 0
	brandBox.ClipsDescendants = true
	brandBox.ZIndex = 63
	brandBox.Parent = headerNormal
	makeCorner(brandBox, 15)
	local brandStroke = makeStroke(brandBox, common.color.white, 2, 1)
	local autoSaveAnimActive = false

	local avatarHolder = Instance.new('Frame')
	avatarHolder.Position = UDim2.fromOffset(5, 5)
	avatarHolder.Size = UDim2.fromOffset(34, 34)
	avatarHolder.BackgroundColor3 = common.color.black
	avatarHolder.BorderSizePixel = 0
	avatarHolder.ClipsDescendants = true
	avatarHolder.ZIndex = 64
	avatarHolder.Parent = brandBox
	makeCorner(avatarHolder, 999)

	local railAvatarImg = Instance.new('ImageLabel')
	railAvatarImg.Name = 'avatarImg'
	railAvatarImg.AnchorPoint = Vector2.new(0.5, 0.5)
	railAvatarImg.Position = UDim2.fromScale(0.5, 0.5)
	railAvatarImg.Size = UDim2.fromScale(1, 1)
	railAvatarImg.BackgroundTransparency = 1
	railAvatarImg.Image = ''
	railAvatarImg.ScaleType = Enum.ScaleType.Fit
	railAvatarImg.ZIndex = 65
	railAvatarImg.Parent = avatarHolder
	makeCorner(railAvatarImg, 999)

	local recPillIco = common.makeIcon(avatarHolder, 'dot', 22, common.color.red, 66)
	recPillIco.AnchorPoint = Vector2.new(0.5, 0.5)
	recPillIco.Position = UDim2.fromScale(0.5, 0.5)
	recPillIco.Visible = false

	local autoSavePillIco = common.makeIcon(avatarHolder, 'showfile', 20, common.color.white, 67)
	autoSavePillIco.AnchorPoint = Vector2.new(0.5, 0.5)
	autoSavePillIco.Position = UDim2.fromScale(0.5, 0.5)
	autoSavePillIco.Visible = false

	if localPlayer then
		task.spawn(function()
			local ok, url = pcall(function()
				return players:GetUserThumbnailAsync(localPlayer.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
			end)
			if ok and type(url) == 'string' and railAvatarImg.Parent then
				railAvatarImg.Image = url
			end
		end)
	end

	local idleHandleText = localPlayer and ('@' .. localPlayer.Name) or 'Operator'
	local recLbl = Instance.new('TextLabel')
	recLbl.Name = 'recPillLbl'
	recLbl.Position = UDim2.fromOffset(45, 0)
	recLbl.Size = UDim2.fromOffset(92, 44)
	recLbl.BackgroundTransparency = 1
	recLbl.FontFace = common.font.medium
	recLbl.Text = idleHandleText
	recLbl.TextColor3 = common.color.textDim
	recLbl.TextSize = 14
	recLbl.TextXAlignment = Enum.TextXAlignment.Left
	recLbl.TextTruncate = Enum.TextTruncate.AtEnd
	recLbl.ZIndex = 64
	recLbl.Parent = brandBox

	local autoSavePillToken = 0
	local function triggerAutoSavePill(labelText)
		if not brandBox or not brandBox.Parent then return end
		if recPillIco.Visible then return end
		autoSavePillToken += 1
		local myTok = autoSavePillToken
		autoSaveAnimActive = true
		common.tween(brandStroke, 0.15, {Color = common.color.white, Transparency = 0, Thickness = 2.5})
		railAvatarImg.Visible = false
		autoSavePillIco.Visible = true
		recLbl.FontFace = common.font.semiBold
		recLbl.TextColor3 = common.color.white
		recLbl.Text = (type(labelText) == 'string' and #labelText > 0) and labelText or 'Auto Saved'
		task.delay(2.5, function()
			if autoSavePillToken ~= myTok or not brandBox.Parent then return end
			autoSaveAnimActive = false
			if recPillIco.Visible then return end
			autoSavePillIco.Visible = false
			railAvatarImg.Visible = true
			recLbl.FontFace = common.font.medium
			recLbl.Text = idleHandleText
			recLbl.TextColor3 = common.color.textDim
			common.tween(brandStroke, 0.2, {Color = common.color.white, Transparency = 1, Thickness = 2})
		end)
	end
	shared.on('autoSaved', triggerAutoSavePill)

	local menuDropBtn = Instance.new('TextButton')
	menuDropBtn.Name = 'menuDropBtn'
	menuDropBtn.Position = UDim2.fromOffset(278, 12)
	menuDropBtn.Size = UDim2.fromOffset(162, 44)
	menuDropBtn.BackgroundColor3 = common.color.tile
	menuDropBtn.AutoButtonColor = false
	menuDropBtn.Text = ''
	menuDropBtn.ZIndex = 63
	menuDropBtn.Parent = headerNormal
	makeCorner(menuDropBtn, 15)
	makeStroke(menuDropBtn, common.color.stroke, 2, 0.15)

	local menuDropIco = common.makeIcon(menuDropBtn, 'sliders', 18, common.color.white, 64)
	menuDropIco.AnchorPoint = Vector2.new(0, 0.5)
	menuDropIco.Position = UDim2.new(0, 14, 0.5, 0)

	local menuDropLbl = Instance.new('TextLabel')
	menuDropLbl.Position = UDim2.fromOffset(40, 0)
	menuDropLbl.Size = UDim2.new(1, -70, 1, 0)
	menuDropLbl.BackgroundTransparency = 1
	menuDropLbl.FontFace = common.font.semiBold
	menuDropLbl.TextColor3 = common.color.white
	menuDropLbl.TextSize = 18
	menuDropLbl.TextXAlignment = Enum.TextXAlignment.Left
	menuDropLbl.TextTruncate = Enum.TextTruncate.AtEnd
	menuDropLbl.ZIndex = 64
	menuDropLbl.Parent = menuDropBtn
	registerLocaleLabel(menuDropLbl, 'controls')

	local menuAlertDot = Instance.new('Frame')
	menuAlertDot.AnchorPoint = Vector2.new(1, 0)
	menuAlertDot.Position = UDim2.new(1, -6, 0, 6)
	menuAlertDot.Size = UDim2.fromOffset(7, 7)
	menuAlertDot.BackgroundColor3 = common.color.red
	menuAlertDot.BorderSizePixel = 0
	menuAlertDot.Visible = false
	menuAlertDot.ZIndex = 65
	menuAlertDot.Parent = menuDropBtn
	makeCorner(menuAlertDot, 999)

	local menuMarkR = common.makeIcon(menuDropBtn, 'triDown', 13, common.color.textDim, 64)
	menuMarkR.AnchorPoint = Vector2.new(1, 0.5)
	menuMarkR.Position = UDim2.new(1, -12, 0.5, 1)

	local tabsBtn = Instance.new('TextButton')
	tabsBtn.Name = 'tabsBtn'
	tabsBtn.Position = UDim2.fromOffset(450, 12)
	tabsBtn.Size = UDim2.fromOffset(204, 44)
	tabsBtn.BackgroundColor3 = common.color.tile
	tabsBtn.AutoButtonColor = false
	tabsBtn.Text = ''
	tabsBtn.ZIndex = 63
	tabsBtn.Parent = headerNormal
	makeCorner(tabsBtn, 15)
	makeStroke(tabsBtn, common.color.stroke, 2, 0.15)

	local tabIcon = common.makeIcon(tabsBtn, 'layers', 18, common.color.white, 64)
	tabIcon.AnchorPoint = Vector2.new(0, 0.5)
	tabIcon.Position = UDim2.new(0, 14, 0.5, 0)

	local tabsBtnLbl = Instance.new('TextLabel')
	tabsBtnLbl.Position = UDim2.fromOffset(40, 0)
	tabsBtnLbl.Size = UDim2.new(1, -70, 1, 0)
	tabsBtnLbl.BackgroundTransparency = 1
	tabsBtnLbl.FontFace = common.font.semiBold
	tabsBtnLbl.TextColor3 = common.color.white
	tabsBtnLbl.TextSize = 18
	tabsBtnLbl.TextXAlignment = Enum.TextXAlignment.Left
	tabsBtnLbl.TextTruncate = Enum.TextTruncate.AtEnd
	tabsBtnLbl.ZIndex = 64
	tabsBtnLbl.Parent = tabsBtn
	registerLocaleLabel(tabsBtnLbl, 'tabs')

	local tabMarkR = common.makeIcon(tabsBtn, 'triDown', 13, common.color.textDim, 64)
	tabMarkR.AnchorPoint = Vector2.new(1, 0.5)
	tabMarkR.Position = UDim2.new(1, -12, 0.5, 1)

	local toolsBtn = Instance.new('TextButton')
	toolsBtn.Name = 'toolsBtn'
	toolsBtn.Position = UDim2.fromOffset(664, 12)
	toolsBtn.Size = UDim2.fromOffset(104, 44)
	toolsBtn.BackgroundColor3 = common.color.tile
	toolsBtn.AutoButtonColor = false
	toolsBtn.Text = ''
	toolsBtn.ZIndex = 63
	toolsBtn.Parent = headerNormal
	makeCorner(toolsBtn, 15)
	local toolsStroke = makeStroke(toolsBtn, common.color.stroke, 2, 0.15)

	local toolsIco = common.makeIcon(toolsBtn, 'search', 17, common.color.white, 64)
	toolsIco.AnchorPoint = Vector2.new(0, 0.5)
	toolsIco.Position = UDim2.new(0, 12, 0.5, 0)

	local toolsLbl = Instance.new('TextLabel')
	toolsLbl.Position = UDim2.fromOffset(36, 0)
	toolsLbl.Size = UDim2.new(1, -42, 1, 0)
	toolsLbl.BackgroundTransparency = 1
	toolsLbl.FontFace = common.font.semiBold
	toolsLbl.Text = 'Tools'
	toolsLbl.TextColor3 = common.color.white
	toolsLbl.TextSize = 17
	toolsLbl.TextXAlignment = Enum.TextXAlignment.Left
	toolsLbl.ZIndex = 64
	toolsLbl.Parent = toolsBtn

	toolsBtn.MouseEnter:Connect(function()
		common.tween(toolsBtn, 0.12, {BackgroundColor3 = common.color.tileHover})
		common.tween(toolsStroke, 0.12, {Color = common.color.white, Transparency = 0})
	end)
	toolsBtn.MouseLeave:Connect(function()
		common.tween(toolsBtn, 0.12, {BackgroundColor3 = common.color.tile})
		common.tween(toolsStroke, 0.12, {Color = common.color.stroke, Transparency = 0.15})
	end)
	toolsBtn.MouseButton1Click:Connect(function()
		if ctrl.openCommandPalette then
			ctrl.openCommandPalette()
		end
	end)

	local blindPillBtn = Instance.new('TextButton')
	blindPillBtn.Name = 'blindPillBtn'
	blindPillBtn.Position = UDim2.fromOffset(778, 12)
	blindPillBtn.Size = UDim2.fromOffset(66, 44)
	blindPillBtn.BackgroundColor3 = common.color.tile
	blindPillBtn.AutoButtonColor = false
	blindPillBtn.FontFace = common.font.bold
	blindPillBtn.Text = 'BLIND'
	blindPillBtn.TextColor3 = common.color.textDim
	blindPillBtn.TextSize = 13
	blindPillBtn.ZIndex = 63
	blindPillBtn.Parent = headerNormal
	makeCorner(blindPillBtn, 14)
	local blindPillStroke = makeStroke(blindPillBtn, common.color.stroke, 2, 0.2)

	local freezePillBtn = Instance.new('TextButton')
	freezePillBtn.Name = 'freezePillBtn'
	freezePillBtn.Position = UDim2.fromOffset(850, 12)
	freezePillBtn.Size = UDim2.fromOffset(74, 44)
	freezePillBtn.BackgroundColor3 = common.color.tile
	freezePillBtn.AutoButtonColor = false
	freezePillBtn.FontFace = common.font.bold
	freezePillBtn.Text = 'FREEZE'
	freezePillBtn.TextColor3 = common.color.textDim
	freezePillBtn.TextSize = 13
	freezePillBtn.ZIndex = 63
	freezePillBtn.Parent = headerNormal
	makeCorner(freezePillBtn, 14)
	local freezePillStroke = makeStroke(freezePillBtn, common.color.stroke, 2, 0.2)

	local function refreshBuskModePills()
		local isBlind = shared.blindMode == true
		blindPillBtn.BackgroundColor3 = isBlind and Color3.fromRGB(38, 86, 175) or common.color.tile
		blindPillBtn.TextColor3 = isBlind and common.color.white or common.color.textDim
		blindPillStroke.Color = isBlind and Color3.fromRGB(110, 185, 255) or common.color.stroke
		blindPillStroke.Transparency = isBlind and 0 or 0.2

		local isFreeze = shared.freezeMode == true
		freezePillBtn.BackgroundColor3 = isFreeze and Color3.fromRGB(22, 128, 152) or common.color.tile
		freezePillBtn.TextColor3 = isFreeze and common.color.white or common.color.textDim
		freezePillStroke.Color = isFreeze and Color3.fromRGB(90, 225, 255) or common.color.stroke
		freezePillStroke.Transparency = isFreeze and 0 or 0.2
	end
	blindPillBtn.MouseButton1Click:Connect(function()
		if fixtureEngine and fixtureEngine.setBlindMode then
			fixtureEngine.setBlindMode(not shared.blindMode)
		else
			shared.blindMode = not shared.blindMode
			shared.emit('blindModeChanged', shared.blindMode)
		end
	end)
	freezePillBtn.MouseButton1Click:Connect(function()
		shared.freezeMode = not shared.freezeMode
		if fixtureEngine and fixtureEngine.refreshAll then fixtureEngine.refreshAll() end
		shared.emit('freezeModeChanged', shared.freezeMode)
	end)
	shared.on('blindModeChanged', refreshBuskModePills)
	shared.on('freezeModeChanged', refreshBuskModePills)
	refreshBuskModePills()

	local pageStrip = Instance.new('Frame')
	pageStrip.Name = 'pages'
	pageStrip.Position = UDim2.fromOffset(932, 12)
	pageStrip.Size = UDim2.fromOffset(626, 44)
	pageStrip.BackgroundColor3 = common.color.black
	pageStrip.BorderSizePixel = 0
	pageStrip.ZIndex = 62
	pageStrip.Parent = headerNormal
	makeCorner(pageStrip, 15)
	makeStroke(pageStrip, common.color.stroke, 2, 0.15)

	local headerTooltip = Instance.new('Frame')
	headerTooltip.Name = 'headerTooltip'
	headerTooltip.Position = UDim2.fromOffset(520, 88)
	headerTooltip.Size = UDim2.fromOffset(200, 34)
	headerTooltip.BackgroundColor3 = common.color.tile
	headerTooltip.BorderSizePixel = 0
	headerTooltip.Visible = false
	headerTooltip.ZIndex = 96
	headerTooltip.Parent = board
	makeCorner(headerTooltip, 12)
	makeStroke(headerTooltip, common.color.stroke, 2, 0.1)

	local headerTooltipLbl = Instance.new('TextLabel')
	headerTooltipLbl.Position = UDim2.fromOffset(12, 0)
	headerTooltipLbl.Size = UDim2.new(1, -24, 1, 0)
	headerTooltipLbl.BackgroundTransparency = 1
	headerTooltipLbl.FontFace = common.font.semiBold
	headerTooltipLbl.Text = ''
	headerTooltipLbl.TextColor3 = common.color.white
	headerTooltipLbl.TextSize = 15
	headerTooltipLbl.TextXAlignment = Enum.TextXAlignment.Center
	headerTooltipLbl.ZIndex = 97
	headerTooltipLbl.Parent = headerTooltip

	local function showHeaderTip(anchorBtn, fullText)
		if not fullText or fullText == '' or not topHeader.Visible then return end
		headerTooltipLbl.Text = fullText
		local estW = math.max(96, math.min(540, #fullText * 9 + 28))
		local centerOffset = 14 + anchorBtn.Position.X.Offset + math.floor(anchorBtn.Size.X.Offset * 0.5)
		if anchorBtn.Parent == pageStrip then
			local idx = tonumber(anchorBtn.Name) or 1
			centerOffset = 14 + 778 + math.floor((idx - 0.5) * 0.2 * 780)
		end
		headerTooltip.Size = UDim2.fromOffset(estW, 34)
		headerTooltip.Position = UDim2.fromOffset(math.clamp(centerOffset - math.floor(estW * 0.5), 18, 1582 - estW), 88)
		headerTooltip.Visible = true
	end

	brandBox.MouseEnter:Connect(function()
		if autoSaveAnimActive then return end
		common.tween(brandStroke, 0.12, {Color = common.color.white, Transparency = 0})
		showHeaderTip(brandBox, idleHandleText)
	end)
	brandBox.MouseLeave:Connect(function()
		if autoSaveAnimActive then return end
		common.tween(brandStroke, 0.12, {Color = common.color.white, Transparency = 1})
		headerTooltip.Visible = false
	end)

	tabsBtn.MouseEnter:Connect(function()
		local t = ctrl.getActiveTab()
		if t and t.name then
			showHeaderTip(tabsBtn, common.theme.titleCase(t.name))
		end
	end)
	tabsBtn.MouseLeave:Connect(function()
		headerTooltip.Visible = false
	end)

	local pageButtons = {}
	local pageIndicators = {}
	for i = 1, 5 do
		local pb = Instance.new('TextButton')
		pb.Name = tostring(i)
		pb.Position = UDim2.new((i - 1) * 0.2, 4, 0, 4)
		pb.Size = UDim2.new(0.2, -8, 1, -8)
		pb.BackgroundColor3 = common.color.tileHover
		pb.BackgroundTransparency = 1
		pb.AutoButtonColor = false
		pb.ClipsDescendants = true
		pb.FontFace = common.font.medium
		pb.Text = '+'
		pb.TextColor3 = common.color.textMuted
		pb.TextSize = 17
		pb.TextTruncate = Enum.TextTruncate.AtEnd
		pb.ZIndex = 63
		pb.Parent = pageStrip
		makeCorner(pb, 11)
		local pbPad = Instance.new('UIPadding')
		pbPad.PaddingLeft = UDim.new(0, 10)
		pbPad.PaddingRight = UDim.new(0, 10)
		pbPad.Parent = pb
		pageButtons[i] = pb

		pb.MouseEnter:Connect(function()
			local t = ctrl.getActiveTab()
			local pg = t and t.pages and t.pages[i]
			if pg and pg.name then
				showHeaderTip(pb, common.theme.titleCase(pg.name))
			end
		end)
		pb.MouseLeave:Connect(function()
			headerTooltip.Visible = false
		end)

		local ind = Instance.new('Frame')
		ind.AnchorPoint = Vector2.new(0.5, 1)
		ind.Position = UDim2.new(0.5, 0, 1, -2)
		ind.Size = UDim2.fromOffset(26, 3)
		ind.BackgroundColor3 = common.color.white
		ind.BorderSizePixel = 0
		ind.Visible = false
		ind.ZIndex = 64
		ind.Parent = pb
		makeCorner(ind, 999)
		pageIndicators[i] = ind
	end

	local tabsDiv = Instance.new('Frame')
	tabsDiv.Position = UDim2.fromOffset(14, 68)
	tabsDiv.Size = UDim2.fromOffset(1544, 1)
	tabsDiv.BackgroundColor3 = common.color.strokeDim
	tabsDiv.BorderSizePixel = 0
	tabsDiv.ZIndex = 62
	tabsDiv.Parent = topHeader

	local tabsScroll = Instance.new('ScrollingFrame')
	tabsScroll.Position = UDim2.fromOffset(14, 78)
	tabsScroll.Size = UDim2.fromOffset(1544, 104)
	tabsScroll.BackgroundTransparency = 1
	tabsScroll.BorderSizePixel = 0
	tabsScroll.ScrollBarThickness = 5
	tabsScroll.ScrollBarImageColor3 = common.color.scroll
	tabsScroll.Visible = false
	tabsScroll.ZIndex = 62
	tabsScroll.Parent = topHeader

	local menuPane = Instance.new('Frame')
	menuPane.Name = 'menuPane'
	menuPane.Position = UDim2.fromOffset(14, 77)
	menuPane.Size = UDim2.fromOffset(1544, 120)
	menuPane.BackgroundTransparency = 1
	menuPane.Visible = false
	menuPane.ZIndex = 62
	menuPane.Parent = topHeader

	local function makeDropBtn(rowIdx, colIdx, colsInRow, idName, iconKind, labelKeyOrFn, hotkeyText)
		local totalW = 1544
		local gap = 8
		local btnW = math.floor((totalW - (colsInRow - 1) * gap) / colsInRow)
		local usedW = btnW * colsInRow + gap * (colsInRow - 1)
		local leftPad = math.floor((totalW - usedW) * 0.5)
		local bx = leftPad + (colIdx - 1) * (btnW + gap)
		local by = (rowIdx == 1) and 0 or 62

		local b = Instance.new('TextButton')
		b.Name = idName
		b.Position = UDim2.fromOffset(bx, by)
		b.Size = UDim2.fromOffset(btnW, 54)
		b.BackgroundColor3 = common.color.tile
		b.Text = ''
		b.AutoButtonColor = false
		b.BorderSizePixel = 0
		b.ZIndex = 63
		b.Parent = menuPane
		makeCorner(b, 14)
		local bStroke = makeStroke(b, common.color.stroke, 2, 0.2)

		local activeBar = Instance.new('Frame')
		activeBar.Name = 'activeBar'
		activeBar.AnchorPoint = Vector2.new(0, 0.5)
		activeBar.Position = UDim2.new(0, 2, 0.5, 0)
		activeBar.Size = UDim2.fromOffset(3, 24)
		activeBar.BackgroundColor3 = common.color.white
		activeBar.BorderSizePixel = 0
		activeBar.Visible = false
		activeBar.ZIndex = 65
		activeBar.Parent = b
		makeCorner(activeBar, 999)

		local ico = common.makeIcon(b, iconKind, 20, common.color.white, 64)
		ico.AnchorPoint = Vector2.new(0, 0.5)
		ico.Position = UDim2.new(0, 12, 0.5, 0)

		if hotkeyText and hotkeyText ~= '' then
			local hkPill = Instance.new('Frame')
			hkPill.AnchorPoint = Vector2.new(1, 0.5)
			hkPill.Position = UDim2.new(1, -10, 0.5, 0)
			hkPill.Size = UDim2.fromOffset(40, 24)
			hkPill.BackgroundColor3 = common.color.black
			hkPill.BorderSizePixel = 0
			hkPill.ZIndex = 64
			hkPill.Parent = b
			makeCorner(hkPill, 7)
			makeStroke(hkPill, common.color.stroke, 1.5, 0.15)

			local hkLbl = Instance.new('TextLabel')
			hkLbl.Size = UDim2.fromScale(1, 1)
			hkLbl.BackgroundTransparency = 1
			hkLbl.FontFace = common.font.monoBold
			hkLbl.Text = hotkeyText
			hkLbl.TextColor3 = common.color.textDim
			hkLbl.TextSize = 12
			hkLbl.ZIndex = 65
			hkLbl.Parent = hkPill
		end

		local nameLbl = Instance.new('TextLabel')
		nameLbl.Position = UDim2.fromOffset(39, 0)
		nameLbl.Size = UDim2.new(1, (hotkeyText and hotkeyText ~= '') and -92 or -46, 1, 0)
		nameLbl.BackgroundTransparency = 1
		nameLbl.FontFace = common.font.semiBold
		nameLbl.TextColor3 = common.color.white
		nameLbl.TextSize = 15
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.ZIndex = 64
		nameLbl.Parent = b
		if type(labelKeyOrFn) == 'string' then
			registerLocaleLabel(nameLbl, labelKeyOrFn)
		end

		b.MouseEnter:Connect(function()
			common.tween(b, 0.12, {BackgroundColor3 = common.color.tileHover})
			common.tween(bStroke, 0.12, {Color = common.color.white, Transparency = 0.05})
		end)
		b.MouseLeave:Connect(function()
			local isAct = activeBar.Visible
			common.tween(b, 0.12, {BackgroundColor3 = isAct and common.color.tileHover or common.color.tile})
			common.tween(bStroke, 0.12, {Color = isAct and common.color.white or common.color.stroke, Transparency = isAct and 0 or 0.2})
		end)

		return b, ico, activeBar, bStroke, nameLbl
	end

	local viewBtn, viewIco, viewBar, viewStroke, viewLbl = makeDropBtn(1, 1, 6, 'viewBtn', 'layout', 'view', 'KP1')
	local recBtn, recIco, recBar, recStroke, recDropLbl = makeDropBtn(1, 2, 6, 'recBtn', 'dot', 'record', 'KP2')
	local selBtn, selIco = makeDropBtn(1, 3, 6, 'selBtn', 'brackets', 'select fixtures', 'KP3')
	local clrBtn, clrIco = makeDropBtn(1, 4, 6, 'clrBtn', 'clear', 'clear selections', 'KP4')
	local encBtn, encIco, encBar, encStroke = makeDropBtn(1, 5, 6, 'encBtn', 'sliders', 'encoders', 'KP5')
	local blkBtn, blkIco, blkBar, blkStroke = makeDropBtn(1, 6, 6, 'blkBtn', 'bulb', 'blackout', 'KP6')

	local p2Clock = makeDropBtn(2, 1, 8, 'p2Clock', 'clock', 'clock', 'KP7')
	local p2Wl = makeDropBtn(2, 2, 8, 'p2Wl', 'whitelist', 'management', nil)
	local p2Sf = makeDropBtn(2, 3, 8, 'p2Sf', 'showfile', 'show file', 'KP8')
	local p2Vp = makeDropBtn(2, 4, 8, 'p2Vp', 'monitor', 'viewport', 'KP9')
	local p2Kb = makeDropBtn(2, 5, 8, 'p2Kb', 'keybinds', 'keybinds', 'KP0')
	local p2Lang = makeDropBtn(2, 6, 8, 'p2Lang', 'globe', 'language', nil)
	local p2Addons = makeDropBtn(2, 7, 8, 'p2Addons', 'addons', 'addons', nil)
	local p2About = makeDropBtn(2, 8, 8, 'p2About', 'question', 'about', nil)
	local p2Modules = makeDropBtn(2, 8, 8, 'p2Modules', 'blocks', 'modules', nil)
	do
		-- nine buttons in this row, keeping full 15px readable text size
		local row2Widths = {
			[p2Clock] = 156,
			[p2Wl] = 172,
			[p2Sf] = 186,
			[p2Vp] = 186,
			[p2Kb] = 186,
			[p2Lang] = 152,
			[p2Addons] = 140,
			[p2Modules] = 152,
			[p2About] = 150,
		}
		local x = 0
		for _, b in {p2Clock, p2Wl, p2Sf, p2Vp, p2Kb, p2Lang, p2Addons, p2Modules, p2About} do
			local w = row2Widths[b] or 150
			b.Position = UDim2.fromOffset(x, 62)
			b.Size = UDim2.fromOffset(w, 54)
			x += w + 8
		end
	end

	local extrasLayer = Instance.new('Frame')
	extrasLayer.Name = 'extrasLayer'
	extrasLayer.Position = UDim2.fromOffset(14, 94)
	extrasLayer.Size = UDim2.fromOffset(1572, 892)
	extrasLayer.BackgroundColor3 = common.color.canvas
	extrasLayer.BorderSizePixel = 0
	extrasLayer.Visible = false
	extrasLayer.ZIndex = 30
	extrasLayer.Parent = board
	makeCorner(extrasLayer, 22)
	makeStroke(extrasLayer, common.color.stroke, 2.5, 0.1)

	local drawBar = Instance.new('Frame')
	drawBar.Name = 'drawBar'
	drawBar.Size = UDim2.fromOffset(1572, 68)
	drawBar.BackgroundColor3 = common.color.bar
	drawBar.BorderSizePixel = 0
	drawBar.Visible = false
	drawBar.ZIndex = 72
	drawBar.Parent = topHeader
	makeCorner(drawBar, 16)

	local drawInfoLbl = Instance.new('TextLabel')
	drawInfoLbl.Position = UDim2.fromOffset(22, 0)
	drawInfoLbl.Size = UDim2.new(1, -180, 1, 0)
	drawInfoLbl.BackgroundTransparency = 1
	drawInfoLbl.FontFace = common.font.semiBold
	drawInfoLbl.RichText = true
	drawInfoLbl.Text = ''
	drawInfoLbl.TextColor3 = common.color.white
	drawInfoLbl.TextSize = 21
	drawInfoLbl.TextXAlignment = Enum.TextXAlignment.Left
	drawInfoLbl.ZIndex = 73
	drawInfoLbl.Parent = drawBar

	local drawOkBtn = Instance.new('TextButton')
	drawOkBtn.AnchorPoint = Vector2.new(1, 0.5)
	drawOkBtn.Position = UDim2.new(1, -74, 0.5, 0)
	drawOkBtn.Size = UDim2.fromOffset(48, 44)
	drawOkBtn.BackgroundColor3 = common.color.tile
	drawOkBtn.Text = ''
	drawOkBtn.ZIndex = 73
	drawOkBtn.Parent = drawBar
	makeCorner(drawOkBtn, 12)
	makeStroke(drawOkBtn, common.color.green, 1.5)
	local dOkIco = common.makeIcon(drawOkBtn, 'check', 22, common.color.green, 74)
	dOkIco.AnchorPoint = Vector2.new(0.5, 0.5)
	dOkIco.Position = UDim2.fromScale(0.5, 0.5)

	local drawCancelBtn = Instance.new('TextButton')
	drawCancelBtn.AnchorPoint = Vector2.new(1, 0.5)
	drawCancelBtn.Position = UDim2.new(1, -16, 0.5, 0)
	drawCancelBtn.Size = UDim2.fromOffset(48, 44)
	drawCancelBtn.BackgroundColor3 = common.color.tile
	drawCancelBtn.Text = ''
	drawCancelBtn.ZIndex = 73
	drawCancelBtn.Parent = drawBar
	makeCorner(drawCancelBtn, 12)
	makeStroke(drawCancelBtn, common.color.red, 1.5)
	local dCanIco = common.makeIcon(drawCancelBtn, 'x', 20, common.color.red, 74)
	dCanIco.AnchorPoint = Vector2.new(0.5, 0.5)
	dCanIco.Position = UDim2.fromScale(0.5, 0.5)

	local pickBar = Instance.new('Frame')
	pickBar.Name = 'pickBar'
	pickBar.Size = UDim2.fromOffset(1572, 68)
	pickBar.BackgroundColor3 = common.color.bar
	pickBar.BorderSizePixel = 0
	pickBar.Visible = false
	pickBar.ZIndex = 72
	pickBar.Parent = topHeader
	makeCorner(pickBar, 16)

	local pickSearchIco = common.makeIcon(pickBar, 'search', 22, common.color.white, 73)
	pickSearchIco.AnchorPoint = Vector2.new(0, 0.5)
	pickSearchIco.Position = UDim2.new(0, 20, 0.5, 0)

	local pickInfoLbl = Instance.new('TextLabel')
	pickInfoLbl.Position = UDim2.fromOffset(52, 0)
	pickInfoLbl.Size = UDim2.fromOffset(820, 68)
	pickInfoLbl.BackgroundTransparency = 1
	pickInfoLbl.FontFace = common.font.semiBold
	pickInfoLbl.RichText = true
	pickInfoLbl.Text = ''
	pickInfoLbl.TextColor3 = common.color.white
	pickInfoLbl.TextSize = 20
	pickInfoLbl.TextXAlignment = Enum.TextXAlignment.Left
	pickInfoLbl.ZIndex = 73
	pickInfoLbl.Parent = pickBar

	local pickHintLbl = Instance.new('TextLabel')
	pickHintLbl.AnchorPoint = Vector2.new(1, 0)
	pickHintLbl.Position = UDim2.new(1, -142, 0, 0)
	pickHintLbl.Size = UDim2.fromOffset(420, 68)
	pickHintLbl.BackgroundTransparency = 1
	pickHintLbl.FontFace = common.font.regular
	pickHintLbl.Text = 'right click on a slot to select it'
	pickHintLbl.TextColor3 = common.color.textDim
	pickHintLbl.TextSize = 18
	pickHintLbl.TextXAlignment = Enum.TextXAlignment.Right
	pickHintLbl.ZIndex = 73
	pickHintLbl.Parent = pickBar
	registerLocaleLabel(pickHintLbl, 'right click on a slot to select it')

	local pickOkBtn = drawOkBtn:Clone()
	pickOkBtn.Parent = pickBar
	local pickCancelBtn = drawCancelBtn:Clone()
	pickCancelBtn.Parent = pickBar

	local lockedLayer = Instance.new('Frame')
	lockedLayer.Name = 'lockedScreen'
	lockedLayer.Size = UDim2.fromOffset(1600, 1000)
	lockedLayer.BackgroundColor3 = common.color.black
	lockedLayer.BorderSizePixel = 0
	lockedLayer.Visible = not shared.unlocked
	lockedLayer.Active = true
	lockedLayer.ZIndex = 210
	lockedLayer.Parent = board

	local lockCard = Instance.new('Frame')
	lockCard.AnchorPoint = Vector2.new(0.5, 0.5)
	lockCard.Position = UDim2.fromOffset(800, 492)
	lockCard.Size = UDim2.fromOffset(760, 260)
	lockCard.BackgroundColor3 = common.color.bar
	lockCard.BorderSizePixel = 0
	lockCard.ZIndex = 211
	lockCard.Parent = lockedLayer
	makeCorner(lockCard, 28)
	makeStroke(lockCard, common.color.red, 2.5, 0.08)

	local lockLogo = Instance.new('TextLabel')
	lockLogo.AnchorPoint = Vector2.new(0.5, 0)
	lockLogo.Position = UDim2.new(0.5, 0, 0, 34)
	lockLogo.Size = UDim2.fromOffset(520, 74)
	lockLogo.BackgroundTransparency = 1
	lockLogo.FontFace = common.font.bold
	lockLogo.Text = 'BLUR v1'
	lockLogo.TextColor3 = common.color.white
	lockLogo.TextSize = 58
	lockLogo.ZIndex = 212
	lockLogo.Parent = lockCard

	local lockLbl = Instance.new('TextLabel')
	lockLbl.AnchorPoint = Vector2.new(0.5, 0)
	lockLbl.Position = UDim2.new(0.5, 0, 0, 122)
	lockLbl.Size = UDim2.fromOffset(640, 40)
	lockLbl.BackgroundTransparency = 1
	lockLbl.FontFace = common.font.bold
	lockLbl.Text = 'ACCESS LOCKED'
	lockLbl.TextColor3 = common.color.red
	lockLbl.TextSize = 28
	lockLbl.ZIndex = 212
	lockLbl.Parent = lockCard
	registerLocaleLabel(lockLbl, 'locked')

	local lockSubLbl = Instance.new('TextLabel')
	lockSubLbl.AnchorPoint = Vector2.new(0.5, 0)
	lockSubLbl.Position = UDim2.new(0.5, 0, 0, 174)
	lockSubLbl.Size = UDim2.fromOffset(660, 38)
	lockSubLbl.BackgroundTransparency = 1
	lockSubLbl.FontFace = common.font.regular
	lockSubLbl.Text = 'Ask the server owner to add you to the whitelist'
	lockSubLbl.TextColor3 = common.color.textSoft
	lockSubLbl.TextSize = 20
	lockSubLbl.ZIndex = 212
	lockSubLbl.Parent = lockCard

	local loadingLayer = Instance.new('Frame')
	loadingLayer.Name = 'loadingOverlay'
	loadingLayer.Size = UDim2.fromOffset(1600, 1000)
	loadingLayer.BackgroundColor3 = common.color.black
	loadingLayer.BackgroundTransparency = 0.14
	loadingLayer.BorderSizePixel = 0
	loadingLayer.Visible = false
	loadingLayer.Active = true
	loadingLayer.ZIndex = 180
	loadingLayer.Parent = board

	local spinIcon = common.makeIcon(loadingLayer, 'gear', 104, Color3.fromRGB(185, 185, 185), 181)
	spinIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	spinIcon.Position = UDim2.fromOffset(800, 465)

	local loadLbl = Instance.new('TextLabel')
	loadLbl.AnchorPoint = Vector2.new(0.5, 0)
	loadLbl.Position = UDim2.fromOffset(800, 535)
	loadLbl.Size = UDim2.fromOffset(500, 50)
	loadLbl.BackgroundTransparency = 1
	loadLbl.FontFace = common.font.bold
	loadLbl.Text = 'loading show file...'
	loadLbl.TextColor3 = common.color.white
	loadLbl.TextSize = 30
	loadLbl.ZIndex = 181
	loadLbl.Parent = loadingLayer
	registerLocaleLabel(loadLbl, 'loading show file...')

	runService.RenderStepped:Connect(function(dt)
		if loadingLayer.Visible then
			spinIcon.Rotation = (spinIcon.Rotation + dt * 140) % 360
		end
	end)

	local startupLayer = Instance.new('Frame')
	startupLayer.Name = 'startupScreen'
	startupLayer.Size = UDim2.fromOffset(1600, 1000)
	startupLayer.BackgroundColor3 = common.color.black
	startupLayer.BorderSizePixel = 0
	startupLayer.Active = true
	startupLayer.ClipsDescendants = true
	startupLayer.ZIndex = 195
	startupLayer.Parent = board

	local morphCard = Instance.new('Frame')
	morphCard.Name = 'morphCard'
	morphCard.AnchorPoint = Vector2.new(0.5, 0.5)
	morphCard.Position = UDim2.fromOffset(800, 492)
	morphCard.Size = UDim2.fromOffset(124, 124)
	morphCard.BackgroundColor3 = common.color.bar
	morphCard.BorderSizePixel = 0
	morphCard.ClipsDescendants = true
	morphCard.ZIndex = 196
	morphCard.Parent = startupLayer

	local morphCorner = Instance.new('UICorner')
	morphCorner.CornerRadius = UDim.new(0, 62)
	morphCorner.Parent = morphCard

	local morphStroke = Instance.new('UIStroke')
	morphStroke.Name = 'ringStroke'
	morphStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	morphStroke.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	morphStroke.Color = common.color.white
	morphStroke.Thickness = 2.5
		morphStroke.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	morphStroke.Parent = morphCard

	local ringGrad = Instance.new('UIGradient')
	ringGrad.Name = 'ringGrad'
	ringGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, common.color.white),
		ColorSequenceKeypoint.new(0.45, common.color.textSoft),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(44, 44, 46)),
	})
	ringGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.45, 0.15),
		NumberSequenceKeypoint.new(0.85, 0.9),
		NumberSequenceKeypoint.new(1, 0.95),
	})
	ringGrad.Parent = morphStroke

	local bootMark = Instance.new('TextLabel')
	bootMark.Name = 'bootMark'
	bootMark.Size = UDim2.fromScale(1, 1)
	bootMark.BackgroundTransparency = 1
	bootMark.FontFace = common.font.bold
	bootMark.Text = 'B'
	bootMark.TextColor3 = common.color.white
	bootMark.TextSize = 44
	bootMark.ZIndex = 197
	bootMark.Parent = morphCard

	local bootStatusLbl = Instance.new('TextLabel')
	bootStatusLbl.Name = 'bootStatus'
	bootStatusLbl.AnchorPoint = Vector2.new(0.5, 0)
	bootStatusLbl.Position = UDim2.fromOffset(800, 574)
	bootStatusLbl.Size = UDim2.fromOffset(520, 32)
	bootStatusLbl.BackgroundTransparency = 1
	bootStatusLbl.FontFace = common.font.medium
	bootStatusLbl.Text = 'Starting'
	bootStatusLbl.TextColor3 = common.color.textDim
	bootStatusLbl.TextSize = 16
	bootStatusLbl.ZIndex = 197
	bootStatusLbl.Parent = startupLayer

	local welcomeGroup = Instance.new('Frame')
	welcomeGroup.Name = 'welcomeGroup'
	welcomeGroup.Size = UDim2.fromScale(1, 1)
	welcomeGroup.BackgroundTransparency = 1
	welcomeGroup.Visible = false
	welcomeGroup.ZIndex = 197
	welcomeGroup.Parent = morphCard

	local avatarRing = Instance.new('Frame')
	avatarRing.AnchorPoint = Vector2.new(0, 0.5)
	avatarRing.Position = UDim2.new(0, 44, 0.5, 0)
	avatarRing.Size = UDim2.fromOffset(140, 140)
	avatarRing.BackgroundColor3 = common.color.tile
	avatarRing.BackgroundTransparency = 1
	avatarRing.BorderSizePixel = 0
	avatarRing.ZIndex = 198
	avatarRing.Parent = welcomeGroup
	makeCorner(avatarRing, 70)
	local avatarStroke = makeStroke(avatarRing, common.color.strokeBright, 1.5, 1)

	local avatarImg = Instance.new('ImageLabel')
	avatarImg.AnchorPoint = Vector2.new(0.5, 0.5)
	avatarImg.Position = UDim2.fromScale(0.5, 0.5)
	avatarImg.Size = UDim2.fromOffset(128, 128)
	avatarImg.BackgroundColor3 = common.color.black
	avatarImg.BackgroundTransparency = 1
	avatarImg.ImageTransparency = 1
	avatarImg.Image = ''
	avatarImg.ScaleType = Enum.ScaleType.Fit
	avatarImg.ZIndex = 199
	avatarImg.Parent = avatarRing
	makeCorner(avatarImg, 64)

	if localPlayer then
		task.spawn(function()
			local ok, url = pcall(function()
				return players:GetUserThumbnailAsync(localPlayer.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size180x180)
			end)
			if ok and type(url) == 'string' and avatarImg.Parent then
				avatarImg.Image = url
			end
		end)
	end

	local dispName = localPlayer and (localPlayer.DisplayName or localPlayer.Name) or 'Operator'
	local userHandle = localPlayer and ('@' .. localPlayer.Name) or ''
	local welcomeTitle = Instance.new('TextLabel')
	welcomeTitle.Position = UDim2.fromOffset(216, 56)
	welcomeTitle.Size = UDim2.fromOffset(528, 56)
	welcomeTitle.BackgroundTransparency = 1
	welcomeTitle.FontFace = common.font.semiBold
	welcomeTitle.Text = `Welcome, {dispName}`
	welcomeTitle.TextColor3 = common.color.white
	welcomeTitle.TextTransparency = 1
	welcomeTitle.TextSize = 44
	welcomeTitle.TextXAlignment = Enum.TextXAlignment.Left
	welcomeTitle.TextTruncate = Enum.TextTruncate.AtEnd
	welcomeTitle.ZIndex = 198
	welcomeTitle.Parent = welcomeGroup

	local welcomeSub = Instance.new('TextLabel')
	welcomeSub.Position = UDim2.fromOffset(216, 114)
	welcomeSub.Size = UDim2.fromOffset(528, 34)
	welcomeSub.BackgroundTransparency = 1
	welcomeSub.FontFace = common.font.medium
	welcomeSub.Text = userHandle
	welcomeSub.TextColor3 = common.color.textDim
	welcomeSub.TextTransparency = 1
	welcomeSub.TextSize = 24
	welcomeSub.TextXAlignment = Enum.TextXAlignment.Left
	welcomeSub.ZIndex = 198
	welcomeSub.Parent = welcomeGroup

	local welcomePrompt = Instance.new('TextLabel')
	welcomePrompt.Position = UDim2.fromOffset(216, 174)
	welcomePrompt.Size = UDim2.fromOffset(528, 34)
	welcomePrompt.BackgroundTransparency = 1
	welcomePrompt.FontFace = common.font.medium
	welcomePrompt.Text = 'Click anywhere to continue'
	welcomePrompt.TextColor3 = common.color.textSoft
	welcomePrompt.TextTransparency = 1
	welcomePrompt.TextSize = 22
	welcomePrompt.TextXAlignment = Enum.TextXAlignment.Left
	welcomePrompt.ZIndex = 198
	welcomePrompt.Parent = welcomeGroup

	local depGroup = Instance.new('Frame')
	depGroup.Name = 'depGroup'
	depGroup.Size = UDim2.fromScale(1, 1)
	depGroup.BackgroundTransparency = 1
	depGroup.Visible = false
	depGroup.ZIndex = 197
	depGroup.Parent = morphCard

	local depTitle = Instance.new('TextLabel')
	depTitle.Position = UDim2.fromOffset(36, 26)
	depTitle.Size = UDim2.new(1, -72, 0, 38)
	depTitle.BackgroundTransparency = 1
	depTitle.FontFace = common.font.bold
	depTitle.Text = 'SETUP REQUIRED - DEPENDENCY CHECK FAILED'
	depTitle.TextColor3 = common.color.red
	depTitle.TextSize = 26
	depTitle.TextXAlignment = Enum.TextXAlignment.Left
	depTitle.ZIndex = 198
	depTitle.Parent = depGroup

	local depSub = Instance.new('TextLabel')
	depSub.Position = UDim2.fromOffset(36, 66)
	depSub.Size = UDim2.new(1, -72, 0, 26)
	depSub.BackgroundTransparency = 1
	depSub.FontFace = common.font.medium
	depSub.Text = 'Fix the required items below in Roblox Studio, save your place, and run the game again.'
	depSub.TextColor3 = common.color.textSoft
	depSub.TextSize = 16
	depSub.TextXAlignment = Enum.TextXAlignment.Left
	depSub.ZIndex = 198
	depSub.Parent = depGroup

	local depList = Instance.new('ScrollingFrame')
	depList.Position = UDim2.fromOffset(36, 106)
	depList.Size = UDim2.new(1, -72, 1, -162)
	depList.BackgroundTransparency = 1
	depList.BorderSizePixel = 0
	depList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	depList.CanvasSize = UDim2.fromOffset(0, 0)
	depList.ScrollBarThickness = 5
	depList.ZIndex = 198
	depList.Parent = depGroup
	local depLayout = Instance.new('UIListLayout')
	depLayout.Padding = UDim.new(0, 10)
	depLayout.SortOrder = Enum.SortOrder.LayoutOrder
	depLayout.Parent = depList

	local depFooter = Instance.new('TextLabel')
	depFooter.Position = UDim2.new(0, 36, 1, -44)
	depFooter.Size = UDim2.new(1, -72, 0, 28)
	depFooter.BackgroundTransparency = 1
	depFooter.FontFace = common.font.medium
	depFooter.Text = 'Need help? Join the Blur Discord: https://discord.gg/FH6RyHj5S9'
	depFooter.TextColor3 = common.color.textDim
	depFooter.TextSize = 15
	depFooter.TextXAlignment = Enum.TextXAlignment.Left
	depFooter.ZIndex = 198
	depFooter.Parent = depGroup

	local startPress = Instance.new('TextButton')
	startPress.Name = 'press'
	startPress.Position = UDim2.fromOffset(0, 0)
	startPress.Size = UDim2.fromOffset(1600, 1000)
	startPress.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	startPress.BackgroundTransparency = 1
	startPress.Text = ''
	startPress.TextTransparency = 1
	startPress.AutoButtonColor = false
	startPress.Visible = true
	startPress.Active = true
	startPress.ZIndex = 199
	startPress.Parent = board

	local modalHost = modals.newHost(board, function(hasModal)
		pageStrip.Visible = not hasModal and ctrl.view == 'canvas' and ctrl.getActiveTab() ~= nil
		tabsBtn.Visible = not hasModal and ctrl.view == 'canvas'
		menuDropBtn.Visible = not hasModal
		headerNormal.Visible = not hasModal and not shared.slotPickMode and not (ctrl.canvas and ctrl.canvas.drawState)
		if hasModal and ctrl.tabsOpen then
			ctrl.setTabsOpen(false)
		end
		if hasModal and ctrl.menuOpen then
			ctrl.setMenuOpen(false)
		end
		if not hasModal and ctrl._clearHotkeyModal then
			ctrl._clearHotkeyModal()
		end
	end)
	ctrl.modalHost = modalHost

	local encDrawer = encoders.mount(board, ctrl)
	ctrl.encoders = encDrawer

	local function refreshPickBar()
		local pm = shared.slotPickMode
		pickBar.Visible = pm ~= nil
		if pm then
			headerNormal.Visible = false
			local lt = shared.locale and shared.locale.t or function(s) return s end
			local curStr = pm.picked and `<b>'{pm.picked}'</b>` or lt('none')
			pickInfoLbl.Text = `({lt(pm.fieldName)}) {lt('selecting')}: {curStr}`
		else
			headerNormal.Visible = (not modalHost:hasOpenModal()) and not (ctrl.canvas and ctrl.canvas.drawState)
		end
	end
	ctrl.refreshPickBar = refreshPickBar

	local function setAllLoadingVisible(flag)
		if (shared.displayMode or 'extend') == 'duplicate' then
			for _, inst in instances do
				if inst.setLoadingVisible then
					inst.setLoadingVisible(flag)
				end
			end
		else
			loadingLayer.Visible = flag == true
		end
	end
	function ctrl.setLoadingVisible(flag)
		loadingLayer.Visible = flag == true
	end

	local function startSlotPicker(fieldName, initialPath, onDone)
		if (shared.displayMode or 'extend') == 'extend' then
			if ctrl.encoderOpen then
				ctrl.encoderOpen = false
				ctrl.refresh()
			end
		elseif shared.encoderOpen then
			shared.encoderOpen = false
			shared.emit('encoderToggled')
		end
		shared.slotPickMode = {
			fieldName = fieldName,
			picked = shared.isSlotPath(initialPath) and initialPath or nil,
			onDone = onDone,
		}
		ctrl.setView('canvas')
		shared.emit('pickModeChanged')
	end

	shared.on('pickModeChanged', refreshPickBar)

	pickOkBtn.MouseButton1Click:Connect(function()
		local pm = shared.slotPickMode
		if not pm then return end
		local picked = pm.picked
		local cb = pm.onDone
		shared.slotPickMode = nil
		shared.emit('pickModeChanged')
		if cb then cb(picked) end
	end)
	pickCancelBtn.MouseButton1Click:Connect(function()
		local pm = shared.slotPickMode
		if not pm then return end
		local cb = pm.onDone
		shared.slotPickMode = nil
		shared.emit('pickModeChanged')
		if cb then cb(nil) end
	end)

	local canvas = canvasMod.mount(board, modalHost, {
		getActiveTabName = ctrl.getActiveTabKey,
		getActivePageIndex = ctrl.getActivePageIndex,
		getActivePage = ctrl.getActivePage,
		startSlotPicker = startSlotPicker,
		onSlotPicked = function(slotPath)
			if shared.slotPickMode then
				shared.slotPickMode.picked = slotPath
				shared.emit('pickModeChanged')
			end
		end,
		onDrawChanged = function(ds)
			drawBar.Visible = ds ~= nil
			if ds then
				headerNormal.Visible = false
				local lt = shared.locale and shared.locale.t or function(s) return s end
				local verb = ds.mode == 'new' and lt('making a new') or (ds.mode == 'move' and lt('moving a') or lt('copying a'))
				local tail = ds.rect
					and `<font color="#F5A623"><b>{ds.rect.w}x{ds.rect.h}</b></font>`
					or `<font color="#8E95A4">{lt('right click &amp; drag on the canvas to draw')}</font>`
				drawInfoLbl.Text = `{verb} {lt(ds.kind)} {lt('window')}: {tail}`
			else
				headerNormal.Visible = (not modalHost:hasOpenModal()) and not shared.slotPickMode
			end
		end,
	})
	canvas.area.Visible = false
	ctrl.canvas = canvas

	ctrl.canvasScale = 1.0
	ctrl.topBarHidden = false
	local canvasUiScale = Instance.new('UIScale')
	canvasUiScale.Name = 'DisplayCanvasScale'
	canvasUiScale.Scale = 1.0
	canvasUiScale.Parent = canvas.area

	function ctrl.setCanvasScale(scaleVal)
		local s = math.clamp(math.round((tonumber(scaleVal) or 1.0) * 10) / 10, 0.5, 3.0)
		ctrl.canvasScale = s
		canvasUiScale.Scale = s
		return s
	end

	local restoreBarBtn = Instance.new('TextButton')
	restoreBarBtn.Name = 'RestoreTopBarPill'
	restoreBarBtn.AnchorPoint = Vector2.new(0.5, 0)
	restoreBarBtn.Position = UDim2.new(0.5, 0, 0, 4)
	restoreBarBtn.Size = UDim2.fromOffset(96, 22)
	restoreBarBtn.BackgroundColor3 = common.color.bar
	restoreBarBtn.BackgroundTransparency = 0.25
	restoreBarBtn.AutoButtonColor = false
	restoreBarBtn.FontFace = common.font.regular
	restoreBarBtn.Text = 'show bar'
	restoreBarBtn.TextColor3 = common.color.textDim
	restoreBarBtn.TextSize = 11
	restoreBarBtn.Visible = false
	restoreBarBtn.ZIndex = 120
	restoreBarBtn.Parent = board
	makeCorner(restoreBarBtn, 8)
	makeStroke(restoreBarBtn, common.color.strokeDim, 1)

	function ctrl.setTopBarHidden(hidden)
		ctrl.topBarHidden = (hidden == true)
		topHeader.Visible = (not ctrl.topBarHidden) and entered
		restoreBarBtn.Visible = ctrl.topBarHidden and entered
	end
	restoreBarBtn.MouseButton1Click:Connect(function()
		ctrl.setTopBarHidden(false)
	end)

	local lockOverlay = nil
	function ctrl.unlockScreen()
		if lockOverlay then
			lockOverlay:Destroy()
			lockOverlay = nil
		end
	end

	function ctrl.lockScreen(scope)
		if scope == 'all' then
			shared.emit('screenLockRequested', 'all')
		end
		if lockOverlay then return end
		local ov = Instance.new('TextButton')
		ov.Name = 'ScreenLockOverlay'
		ov.Size = UDim2.fromScale(1, 1)
		ov.BackgroundColor3 = Color3.fromRGB(6, 7, 9)
		ov.BackgroundTransparency = 0.22
		ov.AutoButtonColor = false
		ov.Text = ''
		ov.Active = true
		ov.ZIndex = 240
		ov.Parent = board
		lockOverlay = ov

		local card = Instance.new('Frame')
		card.AnchorPoint = Vector2.new(0.5, 0.5)
		card.Position = UDim2.fromScale(0.5, 0.5)
		card.Size = UDim2.fromOffset(420, 128)
		card.BackgroundColor3 = common.color.modal
		card.BorderSizePixel = 0
		card.ZIndex = 241
		card.Parent = ov
		makeCorner(card, 16)
		makeStroke(card, common.color.strokeDim, 1.5)

		local titleL = Instance.new('TextLabel')
		titleL.Position = UDim2.fromOffset(16, 18)
		titleL.Size = UDim2.new(1, -32, 0, 30)
		titleL.BackgroundTransparency = 1
		titleL.FontFace = common.font.semiBold
		titleL.Text = 'screen locked'
		titleL.TextColor3 = common.color.white
		titleL.TextSize = 22
		titleL.ZIndex = 242
		titleL.Parent = card

		local subL = Instance.new('TextLabel')
		subL.Position = UDim2.fromOffset(16, 54)
		subL.Size = UDim2.new(1, -32, 0, 22)
		subL.BackgroundTransparency = 1
		subL.FontFace = common.font.regular
		subL.Text = 'unlock: top-left -> bottom-right -> top-right -> bottom-left'
		subL.TextColor3 = common.color.textDim
		subL.TextSize = 13
		subL.ZIndex = 242
		subL.Parent = card

		local stepL = Instance.new('TextLabel')
		stepL.Position = UDim2.fromOffset(16, 84)
		stepL.Size = UDim2.new(1, -32, 0, 22)
		stepL.BackgroundTransparency = 1
		stepL.FontFace = common.font.mono
		stepL.Text = 'corner 0 / 4'
		stepL.TextColor3 = common.color.textMuted
		stepL.TextSize = 13
		stepL.ZIndex = 242
		stepL.Parent = card

		local seq = {'TL', 'BR', 'TR', 'BL'}
		local stepIdx = 1
		local corners = {
			{id = 'TL', anc = Vector2.new(0, 0), pos = UDim2.fromScale(0, 0)},
			{id = 'TR', anc = Vector2.new(1, 0), pos = UDim2.fromScale(1, 0)},
			{id = 'BL', anc = Vector2.new(0, 1), pos = UDim2.fromScale(0, 1)},
			{id = 'BR', anc = Vector2.new(1, 1), pos = UDim2.fromScale(1, 1)},
		}
		for _, cDef in ipairs(corners) do
			local cb = Instance.new('TextButton')
			cb.Name = 'Corner_' .. cDef.id
			cb.AnchorPoint = cDef.anc
			cb.Position = cDef.pos
			cb.Size = UDim2.fromOffset(110, 110)
			cb.BackgroundTransparency = 1
			cb.Text = ''
			cb.ZIndex = 245
			cb.Parent = ov
			cb.MouseButton1Click:Connect(function()
				if seq[stepIdx] == cDef.id then
					stepIdx += 1
					if stepIdx > #seq then
						if scope == 'all' then
							shared.emit('screenUnlockAll')
						end
						ctrl.unlockScreen()
					else
						stepL.Text = `corner {stepIdx - 1} / 4`
						stepL.TextColor3 = common.color.white
					end
				else
					stepIdx = (cDef.id == seq[1]) and 2 or 1
					stepL.Text = `corner {stepIdx - 1} / 4`
					stepL.TextColor3 = common.color.textMuted
				end
			end)
		end
	end

	shared.on('screenLockRequested', function(scope)
		if scope == 'all' and not lockOverlay then
			ctrl.lockScreen('current')
		end
	end)
	shared.on('screenUnlockAll', function()
		ctrl.unlockScreen()
	end)

	drawOkBtn.MouseButton1Click:Connect(function() canvas.acceptDraw() end)
	drawCancelBtn.MouseButton1Click:Connect(function() canvas.cancelDraw() end)

	function ctrl.openClockModal()
		if shared.can and not shared.can('changeClock') then
			modalHost:openAlert('Restricted', 'you do not have permission to change the clock')
			return
		end
		modalHost:openSlider({
			title = 'clock',
			subtitle = 'set to which hour?',
			min = 0,
			max = 23,
			initial = math.floor(shared.clockHour or 14),
			integer = true,
			format = common.formatHour12,
			onRelease = function(hour)
				if hour ~= nil then
					shared.clockHour = hour
					shared.sendAction('clock', hour)
				end
			end,
			onAccept = function(hour)
				if hour ~= nil then
					shared.clockHour = hour
					shared.sendAction('clock', hour)
				end
			end,
			{
				label = 'delete / clear showfile',
				danger = true,
				onClick = function()

					modalHost:openConfirm('clear all show data?', 'step 1 of 2: this will wipe all tabs, windows, pools, presets, and history to a blank showfile.', 'continue', function()
						modalHost:openConfirm('final confirmation', 'step 2 of 2: this cannot be undone. reset workspace to a completely blank showfile now?', 'yes, wipe everything', function()
							setAllLoadingVisible(true)
							task.spawn(function()
								local res = shared.remotes.ShowStore:InvokeServer('clearShowData')
								task.wait(0.4)
								setAllLoadingVisible(false)
								if res and res.ok and res.showfile then
									shared.showfile = res.showfile
									shared._lastCommittedShowfile = common.deepCopy(res.showfile)
									shared.lastSaved = res.lastSaved or shared.lastSaved
									if shared.undoStack then table.clear(shared.undoStack) end
									if effectEngine then effectEngine.stopAll() end
									if stepEngine then stepEngine.stopAll() end
									if timecodeEngine then timecodeEngine.stopAll(false) end
									table.clear(shared.follows)
									shared.emit('followChanged')
									if shared.refreshMastersCache then shared.refreshMastersCache() end
									shared.emit('showfileChanged')
								end
							end)
						end)
					end)
				end,
			},
		})
	end

	function ctrl.openWhitelistModal()
		local function openRolePicker(titleText, onPicked)
			local roleNames = {'Full Control', 'Lighting Op', 'Laser Op', 'Display / VJ', 'Pyro Tech', 'Custom'}
			modalHost:openGridPicker({
				title = titleText,
				subtitle = 'choose a role template or custom scopes',
				items = roleNames,
				cols = 3,
				fillRows = 2,
				onSelect = function(picked)
					if picked ~= 'Custom' then
						onPicked(picked)
						return
					end
					local draft = {
						role = 'Custom',
						fullControl = false,
						scopes = {lights = true, lasers = false, display = false, hoists = false, pyro = false},
						can = {manageWhitelist = false, changeClock = false, blackout = false, editLayout = true, showfile = false, record = false},
					}
					local m = modalHost:openCustom({
						title = 'custom permissions',
						subtitle = 'toggle fixture scopes and console actions',
						width = 760,
						height = 480,
						actions = {
							{kind = 'close'},
							{kind = 'accept', onClick = function() modalHost:closeTop(); onPicked(draft) end},
						},
					})
					local items = {
						{grp = 'scopes', k = 'lights', lbl = 'Lights'},
						{grp = 'scopes', k = 'lasers', lbl = 'Lasers'},
						{grp = 'scopes', k = 'display', lbl = 'Display / GIF'},
						{grp = 'scopes', k = 'hoists', lbl = 'Hoists'},
						{grp = 'scopes', k = 'pyro', lbl = 'Pyro & Fireworks'},
						{grp = 'can', k = 'editLayout', lbl = 'Edit Layout'},
						{grp = 'can', k = 'blackout', lbl = 'Blackout'},
						{grp = 'can', k = 'changeClock', lbl = 'Change Clock'},
						{grp = 'can', k = 'record', lbl = 'Record'},
						{grp = 'can', k = 'showfile', lbl = 'Showfile'},
						{grp = 'can', k = 'manageWhitelist', lbl = 'Manage Whitelist'},
					}
					local grid = Instance.new('UIGridLayout')
					grid.CellSize = UDim2.fromOffset(224, 52)
					grid.CellPadding = UDim2.fromOffset(12, 12)
					grid.Parent = m.body
					for _, it in items do
						local on = draft[it.grp][it.k] == true
						local b = Instance.new('TextButton')
						b.BackgroundColor3 = on and common.color.white or common.color.tile
						b.TextColor3 = on and common.color.black or common.color.textSoft
						b.FontFace = common.font.semiBold
						b.TextSize = 14
						b.Text = it.lbl .. (on and ': ON' or ': OFF')
						b.AutoButtonColor = false
						b.BorderSizePixel = 0
						b.ZIndex = 6
						b.Parent = m.body
						makeCorner(b, 10)
						b.MouseButton1Click:Connect(function()
							local nv = not (draft[it.grp][it.k] == true)
							draft[it.grp][it.k] = nv
							b.BackgroundColor3 = nv and common.color.white or common.color.tile
							b.TextColor3 = nv and common.color.black or common.color.textSoft
							b.Text = it.lbl .. (nv and ': ON' or ': OFF')
						end)
					end
				end,
			})
		end

		modalHost:openMenu('management', 'manage operators, roles, tags, rig.security barriers & show commands', {
			{
				label = 'view users',
				onClick = function()
					local res = shared.remotes.AccessControl:InvokeServer('view')
					local list = (res and res.users) or shared.users or {}
					local lines = {'whitelisted players in the server:\n'}
					for i, u in list do
						local sep = i < #list and ',' or '.'
						local tag = u.isOwner and '<font color="#5AD278"><b>(OWNER)</b></font>'
							or (u.manual and '<font color="#E1E433"><b>(TEMP)</b></font>' or '<font color="#88A8FF"><b>(HARDCODED)</b></font>')
						local roleStr = tostring(u.role or 'Full Control')
						table.insert(lines, `{tag} - {u.displayName} ({u.name}) [{roleStr}]{sep}`)
					end
					if #list == 0 then table.insert(lines, 'none.') end
					modalHost:openHelp('users', 'users', table.concat(lines, '\n'))
				end,
			},
			{
				label = 'unlock someone',
				onClick = function()
					if not shared.can('manageWhitelist') then
						modalHost:openAlert("can't go here", "you don't have permission to alter the whitelist")
						return
					end
					modalHost:openTextInput({
						title = 'management',
						subtitle = "input a player's name to unlock them",
						autocomplete = function()
							local names = {}
							for _, p in game:GetService('Players'):GetPlayers() do table.insert(names, p.Name) end
							return names
						end,
						onAccept = function(name)
							openRolePicker(`role for {name}`, function(roleOrPerms)
								local res = shared.remotes.AccessControl:InvokeServer('unlock', name, roleOrPerms)
								if res then
									modalHost:openAlert(res.title or (res.ok and 'success' or 'failed'), res.message or '')
								end
							end)
						end,
					})
				end,
			},
			{
				label = 'edit role',
				onClick = function()
					if not shared.can('manageWhitelist') then
						modalHost:openAlert("can't go here", "you don't have permission to alter the whitelist")
						return
					end
					modalHost:openTextInput({
						title = 'edit role',
						subtitle = "input a player's name to change their role",
						autocomplete = function()
							local names = {}
							for _, p in game:GetService('Players'):GetPlayers() do table.insert(names, p.Name) end
							return names
						end,
						onAccept = function(name)
							openRolePicker(`new role for {name}`, function(roleOrPerms)
								local res = shared.remotes.AccessControl:InvokeServer('setRole', name, roleOrPerms)
								if res then
									modalHost:openAlert(res.title or (res.ok and 'success' or 'failed'), res.message or '')
								end
							end)
						end,
					})
				end,
			},
			{
				label = 'lock someone',
				onClick = function()
					if not shared.can('manageWhitelist') then
						modalHost:openAlert("can't go here", "you don't have permission to alter the whitelist")
						return
					end
					modalHost:openTextInput({
						title = 'management',
						subtitle = "input a player's name to lock them",
						autocomplete = function()
							local names = {}
							for _, p in game:GetService('Players'):GetPlayers() do table.insert(names, p.Name) end
							return names
						end,
						onAccept = function(name)
							local res = shared.remotes.AccessControl:InvokeServer('lock', name)
							if res then
								modalHost:openAlert(res.title or (res.ok and 'success' or 'failed'), res.message or '')
							end
						end,
					})
				end,
			},
			{
				label = 'roles, tags & rig.security walls',
				onClick = function()
					if not shared.can('manageWhitelist') then
						modalHost:openAlert("can't go here", "you don't have permission to alter management roles")
						return
					end
					if shared.securityCommands and shared.securityCommands.openManagementModal then
						shared.securityCommands.openManagementModal(modalHost)
					end
				end,
			},
			{
				label = 'run show command',
				onClick = function()
					if not shared.can('manageWhitelist') then
						modalHost:openAlert("can't go here", "you don't have permission to run management commands")
						return
					end
					modalHost:openTextInput({
						title = 'run show command',
						subtitle = 'e.g. :fly, :noclip, :announce SHOWTIME, :blackout, :bpm 128, :tp <plr>, :kick <plr>',
						initial = ':fly',
						onAccept = function(txt)
							if shared.securityCommands and shared.securityCommands.execute then
								shared.securityCommands.execute(txt)
							end
						end,
					})
				end,
			},
		})
	end

	local standbyLayer = Instance.new('Frame')
	standbyLayer.Name = 'displayStandby'
	standbyLayer.Size = UDim2.fromOffset(1600, 1000)
	standbyLayer.BackgroundColor3 = common.color.black
	standbyLayer.BorderSizePixel = 0
	standbyLayer.Visible = false
	standbyLayer.Active = true
	standbyLayer.ZIndex = 160
	standbyLayer.Parent = board

	local sbTitle = Instance.new('TextLabel')
	sbTitle.AnchorPoint = Vector2.new(0.5, 0.5)
	sbTitle.Position = UDim2.fromOffset(800, 440)
	sbTitle.Size = UDim2.fromOffset(700, 60)
	sbTitle.BackgroundTransparency = 1
	sbTitle.FontFace = common.font.bold
	registerLocaleLabel(sbTitle, `panel {panelIndex} in standby`)
	sbTitle.TextColor3 = common.color.white
	sbTitle.TextSize = 36
	sbTitle.ZIndex = 161
	sbTitle.Parent = standbyLayer

	local sbSub = Instance.new('TextLabel')
	sbSub.AnchorPoint = Vector2.new(0.5, 0.5)
	sbSub.Position = UDim2.fromOffset(800, 500)
	sbSub.Size = UDim2.fromOffset(760, 44)
	sbSub.BackgroundTransparency = 1
	sbSub.FontFace = common.font.regular
	sbSub.Text = 'another panel is active under display mode'
	sbSub.TextColor3 = common.color.textDim
	sbSub.TextSize = 24
	sbSub.ZIndex = 161
	sbSub.Parent = standbyLayer
	registerLocaleLabel(sbSub, 'another panel is active under display mode')

	local sbBtn = Instance.new('TextButton')
	sbBtn.AnchorPoint = Vector2.new(0.5, 0.5)
	sbBtn.Position = UDim2.fromOffset(800, 580)
	sbBtn.Size = UDim2.fromOffset(290, 58)
	sbBtn.BackgroundColor3 = common.color.tile
	sbBtn.AutoButtonColor = false
	sbBtn.FontFace = common.font.bold
	sbBtn.Text = 'change display mode'
	sbBtn.TextColor3 = common.color.white
	sbBtn.TextSize = 22
	sbBtn.ZIndex = 161
	sbBtn.Parent = standbyLayer
	registerLocaleLabel(sbBtn, 'change display mode')
	makeCorner(sbBtn, 14)
	sbBtn.MouseButton1Click:Connect(function()
		ctrl.openViewportModal()
	end)
	ctrl.standbyLayer = standbyLayer

	function ctrl.openShowfileModal()
		if shared.can and not shared.can('showfile') then
			modalHost:openAlert('Restricted', 'you do not have permission to access showfiles')
			return
		end
		local function applyLoadedShowfile(sf, meta)
			if not sf then return end
			shared.showfile = sf
			shared._lastCommittedShowfile = common.deepCopy(sf)
			if meta then
				shared.showfileName = meta.showfileName or shared.showfileName
				shared.lastSaved = meta.lastSaved or shared.lastSaved
				if meta.autosave ~= nil then shared.autosave = meta.autosave == true end
			end
			if effectEngine then effectEngine.stopAll() end
			if stepEngine then stepEngine.stopAll() end
			if timecodeEngine then timecodeEngine.stopAll(false) end
			table.clear(shared.follows)
			shared.emit('followChanged')
			if shared.refreshMastersCache then shared.refreshMastersCache() end
			shared.emit('showfileChanged')
		end

		local sub = `active: '{shared.showfileName or 'show'}'  |  last saved: {common.formatTimeAgo(shared.lastSaved)}`
		modalHost:openMenu('show file', sub, {
			{
				label = 'save now',
				onClick = function()
					local waitM = modalHost:openWait('one moment', 'waiting for an answer from the server')
					task.spawn(function()
						local res = shared.remotes.ShowStore:InvokeServer('save')
						waitM.close()
						if res then
							shared.lastSaved = res.lastSaved or shared.lastSaved
							shared.autosave = res.autosave == true
							modalHost:openAlert(res.ok and 'success' or 'failed', res.message or 'data was saved')
						end
					end)
				end,
			},
			{
				label = 'switch / manage showfiles',
				onClick = function()
					local waitM = modalHost:openWait('one moment', 'loading showfile list')
					task.spawn(function()
						local res = shared.remotes.ShowStore:InvokeServer('listShowfiles')
						waitM.close()
						local opts = {
							{
								label = '+ create new showfile',
								onClick = function()
									modalHost:openTextInput({
										title = 'new showfile',
										subtitle = 'enter a name for the new showfile',
										initial = '',
										validate = function(t)
											if #t:gsub('%s+', '') == 0 then return false, 'invalid', 'name required' end
											return true
										end,
										onAccept = function(newName)
											setAllLoadingVisible(true)
											task.spawn(function()
												local sw = shared.remotes.ShowStore:InvokeServer('switchShowfile', newName)
												task.wait(0.35)
												setAllLoadingVisible(false)
												if sw and sw.ok then
													applyLoadedShowfile(sw.showfile, sw)
													modalHost:openAlert('showfile switched', sw.message or ('switched to ' .. newName))
												else
													modalHost:openAlert('failed', sw and sw.message or 'could not create showfile')
												end
											end)
										end,
									})
								end,
							},
						}
						for _, sfName in ipairs((res and res.list) or {'show'}) do
							local isAct = (sfName == (res and res.active or shared.showfileName))
							table.insert(opts, {
								label = isAct and (`{sfName}  [active]`) or sfName,
								onClick = function()
									if isAct then return end
									setAllLoadingVisible(true)
									task.spawn(function()
										local sw = shared.remotes.ShowStore:InvokeServer('switchShowfile', sfName)
										task.wait(0.35)
										setAllLoadingVisible(false)
										if sw and sw.ok then
											applyLoadedShowfile(sw.showfile, sw)
										else
											modalHost:openAlert('failed', sw and sw.message or 'could not switch showfile')
										end
									end)
								end,
							})
						end
						modalHost:openMenu('showfiles', 'switch between multiple saved shows or create a new one', opts)
					end)
				end,
			},
			{
				label = 'export showfile',
				onClick = function()
					local waitM = modalHost:openWait('exporting', 'serializing showfile...')
					task.spawn(function()
						local res = shared.remotes.ShowStore:InvokeServer('exportShowfile')
						waitM.close()
						if not res or not res.ok or not res.code then
							modalHost:openAlert('export failed', res and res.message or 'could not export')
							return
						end
						local m = modalHost:openCustom({
							title = 'export showfile',
							subtitle = `copy this BLUR1 code ({#res.code} chars) to paste into another Blur v1 game`,
							width = 760,
							height = 380,
							actions = {{kind = 'close'}},
						})
						local box = Instance.new('TextBox')
						box.Size = UDim2.new(1, 0, 1, -8)
						box.BackgroundColor3 = common.color.black
						box.TextColor3 = common.color.white
						box.FontFace = common.font.mono
						box.TextSize = 13
						box.TextWrapped = true
						box.MultiLine = true
						box.ClearTextOnFocus = false
						box.TextEditable = false
						box.TextXAlignment = Enum.TextXAlignment.Left
						box.TextYAlignment = Enum.TextYAlignment.Top
						box.Text = res.code
						box.ZIndex = 6
						box.Parent = m.body
						makeCorner(box, 10)
						makeStroke(box, common.color.stroke, 1.5)
						box:CaptureFocus()
						box.SelectionStart = 1
						box.CursorPosition = #res.code + 1
					end)
				end,
			},
			{
				label = 'import showfile',
				onClick = function()
					local importBoxRef = nil
					local m = modalHost:openCustom({
						title = 'import showfile',
						subtitle = 'paste a BLUR1:... showfile string exported from any Blur v1 game, then click Accept',
						width = 760,
						height = 380,
						actions = {
							{kind = 'close'},
							{
								kind = 'accept',
								tooltip = 'import showfile',
								onClick = function()
									local raw = (importBoxRef and importBoxRef.Text or ''):gsub('^%s+', ''):gsub('%s+$', '')
									if #raw == 0 then
										modalHost:openAlert('empty code', 'paste a BLUR1:... showfile string into the box first')
										return
									end
									modalHost:closeTop()
									setAllLoadingVisible(true)
									task.spawn(function()
										local okCall, res = pcall(function()
											return shared.remotes.ShowStore:InvokeServer('importShowfile', raw)
										end)
										task.wait(0.35)
										setAllLoadingVisible(false)
										if okCall and res and res.ok and res.showfile then
											applyLoadedShowfile(res.showfile, res)
											modalHost:openAlert('import complete', 'showfile loaded cleanly')
										else
											local errMsg = (not okCall and tostring(res)) or (res and res.message) or 'invalid showfile string'
											modalHost:openAlert('import failed', errMsg)
										end
									end)
								end,
							},
						},
					})
					local box = Instance.new('TextBox')
					box.Name = 'importBox'
					box.Size = UDim2.new(1, 0, 1, -8)
					box.BackgroundColor3 = common.color.black
					box.TextColor3 = common.color.white
					box.PlaceholderText = 'Paste BLUR1:{...} here...'
					box.PlaceholderColor3 = common.color.textMuted
					box.FontFace = common.font.mono
					box.TextSize = 13
					box.TextWrapped = true
					box.MultiLine = true
					box.ClearTextOnFocus = false
					box.TextXAlignment = Enum.TextXAlignment.Left
					box.TextYAlignment = Enum.TextYAlignment.Top
					box.Text = ''
					box.ZIndex = 6
					box.Parent = m.body
					makeCorner(box, 10)
					makeStroke(box, common.color.stroke, 1.5)
					importBoxRef = box
					box:CaptureFocus()
				end,
			},
			{
				label = 'quick save snapshot',
				onClick = function()
					local waitM = modalHost:openWait('one moment', 'saving snapshot to history')
					task.spawn(function()
						local res = shared.remotes.ShowStore:InvokeServer('quickSave')
						waitM.close()
						if res then
							shared.lastSaved = res.lastSaved or shared.lastSaved
							shared.autosave = res.autosave == true
							modalHost:openAlert(res.ok and 'snapshot saved' or 'failed', res.message or '')
						end
					end)
				end,
			},
			{
				label = 'version history',
				onClick = function()
					local waitM = modalHost:openWait('one moment', 'loading version history')
					task.spawn(function()
						local res = shared.remotes.ShowStore:InvokeServer('listHistory')
						waitM.close()
						if not res or not res.ok or not res.history or #res.history == 0 then
							modalHost:openAlert('version history', 'no saved snapshots yet - use save or quick save first')
							return
						end
						local items = {}
						for _, h in res.history do
							local ago = common.formatTimeAgo(h.savedAt)
							table.insert(items, {
								label = `{h.source} · {ago} ({h.tabCount} tabs, {h.winCount} windows)`,
								onClick = function()
									modalHost:openConfirm('restore snapshot?', `revert showfile to this {h.source} snapshot ({ago})?`, 'restore', function()
										setAllLoadingVisible(true)
										task.spawn(function()
											local r = shared.remotes.ShowStore:InvokeServer('restoreHistory', h.id)
											task.wait(0.35)
											setAllLoadingVisible(false)
											if r and r.ok and r.showfile then
												shared.showfile = r.showfile
												shared._lastCommittedShowfile = common.deepCopy(r.showfile)
												if effectEngine then effectEngine.stopAll() end
												if stepEngine then stepEngine.stopAll() end
												if timecodeEngine then timecodeEngine.stopAll(false) end
												table.clear(shared.follows)
												shared.emit('followChanged')
												if shared.refreshMastersCache then shared.refreshMastersCache() end
												shared.emit('showfileChanged')
											else
												modalHost:openAlert('restore failed', (r and r.message) or 'could not restore snapshot')
											end
										end)
									end)
								end,
							})
						end
						modalHost:openMenu('version history', 'choose a snapshot to restore', items)
					end)
				end,
			},
			{
				label = `autosave: {shared.autosave and 'on' or 'off'}`,
				onClick = function()
					local waitM = modalHost:openWait('one moment', 'waiting for an answer from the server')
					task.spawn(function()
						local res = shared.remotes.ShowStore:InvokeServer('toggleAutosave')
						waitM.close()
						if res then
							shared.autosave = res.autosave == true
							shared.lastSaved = res.lastSaved or shared.lastSaved
							modalHost:openAlert('success', res.message or '')
						end
					end)
				end,
			},
			{
				label = `autosave interval: {tonumber(shared.autosaveIntervalMin) or 5} min`,
				onClick = function()
					local opts = {}
					for _, mins in ipairs({1, 5, 10, 15}) do
						table.insert(opts, {
							label = `every {mins} minute{mins == 1 and '' or 's'}`,
							onClick = function()
								local waitM = modalHost:openWait('one moment', 'updating autosave interval')
								task.spawn(function()
									local res = shared.remotes.ShowStore:InvokeServer('setAutosaveInterval', mins)
									waitM.close()
									if res and res.ok then
										shared.autosaveIntervalMin = res.autosaveIntervalMin or mins
										modalHost:openAlert('success', res.message or '')
									end
								end)
							end,
						})
					end
					modalHost:openMenu('autosave interval', 'choose how often dirty showfile changes auto-save (keeps last 10 FIFO backups)', opts)
				end,
			},
			{
				label = 'restore last saved',
				onClick = function()
					modalHost:openConfirm('are you sure?', 'all made changes will be discarded', "i'm sure", function()
						setAllLoadingVisible(true)
						task.spawn(function()
							local res = shared.remotes.ShowStore:InvokeServer('restoreSaved')
							task.wait(0.45)
							setAllLoadingVisible(false)
							if res and res.showfile then
								shared.showfile = res.showfile
								shared._lastCommittedShowfile = common.deepCopy(res.showfile)
								shared.lastSaved = res.lastSaved or shared.lastSaved
								shared.autosave = res.autosave == true
								if effectEngine then effectEngine.stopAll() end
								if stepEngine then stepEngine.stopAll() end
								if timecodeEngine then timecodeEngine.stopAll(false) end
								table.clear(shared.follows)
								shared.emit('followChanged')
								if shared.refreshMastersCache then shared.refreshMastersCache() end
								shared.emit('showfileChanged')
							end
						end)
					end)
				end,
			},
			{
				label = 'restore preset',
				onClick = function()
					modalHost:openConfirm('are you sure?', 'all made changes will be discarded', "i'm sure", function()
						setAllLoadingVisible(true)
						task.spawn(function()
							local res = shared.remotes.ShowStore:InvokeServer('restorePreset')
							task.wait(0.45)
							setAllLoadingVisible(false)
							if res and res.showfile then
								shared.showfile = res.showfile
								shared._lastCommittedShowfile = common.deepCopy(res.showfile)
								if effectEngine then effectEngine.stopAll() end
								if stepEngine then stepEngine.stopAll() end
								if timecodeEngine then timecodeEngine.stopAll(false) end
								table.clear(shared.follows)
								shared.emit('followChanged')
								if shared.refreshMastersCache then shared.refreshMastersCache() end
								shared.emit('showfileChanged')
							end
						end)
					end)
				end,
			},
		})
	end

	function ctrl.setDocked(flag)
		ctrl.isDocked = flag == true
		if ctrl.isDocked then
			board.Parent = dockSlot
			dockSlot.Visible = true
			blankSurface.Visible = true
		else
			board.Parent = surfaceGui
			uiScale.Scale = getSurfaceScale()
			dockSlot.Visible = false
			blankSurface.Visible = false
		end
		controller.relayoutDock()
	end

	function ctrl.openViewportModal()
		local total = #instances
		local dmLabels = {
			duplicate = 'duplicate (mirror all)',
			extend = 'extend (independent)',
			primary = 'panel 1 only',
			secondary = 'panel 2 only',
		}
		local curDm = shared.displayMode or 'extend'
		modalHost:openMenu('viewport', 'change viewport docking or multi-panel display mode', {
			{
				label = `display mode: {dmLabels[curDm] or curDm}`,
				onClick = function()
					modalHost:openMenu('display mode', 'choose how multiple panels behave', {
						{
							label = 'extend - each panel acts as its own display',
							onClick = function()
								shared.displayMode = 'extend'
								if modals.syncDisplayMode then modals.syncDisplayMode() end
								for _, inst in instances do inst.refresh() end
							end,
						},
						{
							label = 'duplicate - all panels mirror each other',
							onClick = function()
								shared.displayMode = 'duplicate'
								if modals.syncDisplayMode then modals.syncDisplayMode() end
								for _, inst in instances do inst.refresh() end
							end,
						},
						{
							label = 'panel 1 only - secondary panels stand by',
							onClick = function()
								shared.displayMode = 'primary'
								if modals.syncDisplayMode then modals.syncDisplayMode() end
								for _, inst in instances do inst.refresh() end
							end,
						},
						{
							label = 'panel 2 only - primary panel stands by',
							onClick = function()
								if #instances < 2 then
									modalHost:openAlert('single panel', 'only 1 panel is mounted in this kit')
									return
								end
								shared.displayMode = 'secondary'
								if modals.syncDisplayMode then modals.syncDisplayMode() end
								for _, inst in instances do inst.refresh() end
							end,
						},
					})
				end,
			},
			{
				label = 'ui theme / wallpaper',
				onClick = function()
					if addonsUi then
						addonsUi.openAddonsModal(modalHost, 'themes', function()
							for _, inst in instances do inst.refresh() end
						end)
					end
				end,
			},
			{
				label = 'this ui',
				onClick = function()
					ctrl.setDocked(not ctrl.isDocked)
				end,
			},
			{
				label = `all uis ({total})`,
				onClick = function()
					local allDocked = true
					for _, inst in instances do
						if not inst.isDocked then allDocked = false break end
					end
					local nextState = not allDocked
					for _, inst in instances do
						inst.setDocked(nextState)
					end
				end,
			},
		})
	end

	function ctrl.openLanguageModal()
		local locale = shared.locale
		if not locale then
			modalHost:openAlert('unavailable', 'the language module is missing')
			return
		end
		local codes = locale.getCodes()
		local names = {}
		local nameToCode = {}
		for _, code in codes do
			local n = locale.langs[code].name
			table.insert(names, n)
			nameToCode[n] = code
		end
		local currentName = locale.langs[locale.get()] and locale.langs[locale.get()].name
		modalHost:openGridPicker({
			title = 'language',
			subtitle = 'choose the interface language',
			items = names,
			selected = currentName,
			fillRows = 3,
			onSelect = function(picked)
				local code = nameToCode[picked]
				if code then
					locale.set(code)
					for _, inst in instances do
						if inst.applyLocale then
							inst.applyLocale()
						end
						if inst.refresh then
							inst.refresh()
						end
					end
				end
			end,
		})
	end

	function ctrl.openHoistModal()
		if addonsUi and addonsUi.openAboutModal then
			addonsUi.openAboutModal(modalHost, ctrl, {section = 'docs', topic = 'hoists', helpKey = 'hoist'})
		else
			modalHost:openAlert('hoists', 'select hoists via select fixtures or groups, and control them from a hoist window')
		end
	end

	function ctrl.openAddonsModal(initialTab)
		if addonsUi then
			addonsUi.openAddonsModal(modalHost, initialTab, function()
				for _, inst in instances do inst.refresh() end
			end)
		end
	end

	function ctrl.openAboutModal()
		if addonsUi and addonsUi.openAboutModal then
			addonsUi.openAboutModal(modalHost, ctrl)
		end
	end
	ctrl.openSettingsModal = ctrl.openAboutModal

	function ctrl.openModulesModal()
		require(script.Parent:WaitForChild('PartsScreen')).open(modalHost, shared, common)
	end

	local extrasCards = {
		{name = 'viewport', iconKind = 'monitor', x = 91, y = 70, onClick = function() ctrl.openViewportModal() end},
		{name = 'show file', iconKind = 'showfile', x = 445, y = 70, onClick = function() ctrl.openShowfileModal() end},
		{name = 'clock', iconKind = 'clock', x = 799, y = 70, onClick = function() ctrl.openClockModal() end},
		{name = 'other', iconKind = 'addons', x = 1153, y = 70, onClick = function() ctrl.openAddonsModal() end},
		{name = 'keybinds', iconKind = 'keybinds', x = 91, y = 466, onClick = function() keybinds.openMainMenu(modalHost) end},
		{name = 'management', iconKind = 'whitelist', x = 445, y = 466, onClick = function() ctrl.openWhitelistModal() end},
		{name = 'language', iconKind = 'globe', x = 799, y = 466, onClick = function() ctrl.openLanguageModal() end},
		{name = 'about', iconKind = 'question', x = 1153, y = 466, onClick = function() ctrl.openAboutModal() end},
	}

	for _, ec in extrasCards do
		local card = Instance.new('TextButton')
		card.Name = ec.name
		card.Position = UDim2.fromOffset(ec.x, ec.y)
		card.Size = UDim2.fromOffset(328, 356)
		card.BackgroundColor3 = common.color.bar
		card.Text = ''
		card.AutoButtonColor = false
		card.BorderSizePixel = 0
		card.ZIndex = 31
		card.Parent = extrasLayer
		makeCorner(card, 22)
		local st = makeStroke(card, common.color.stroke, 2.5, 0.15)

		local ico = common.makeIcon(card, ec.iconKind, 112, common.color.white, 32)
		ico.AnchorPoint = Vector2.new(0.5, 0)
		ico.Position = UDim2.new(0.5, 0, 0, 66)

		local lbl = Instance.new('TextLabel')
		lbl.AnchorPoint = Vector2.new(0.5, 1)
		lbl.Position = UDim2.new(0.5, 0, 1, -34)
		lbl.Size = UDim2.new(1, -24, 0, 42)
		lbl.BackgroundTransparency = 1
		lbl.FontFace = common.font.semiBold
		lbl.TextColor3 = common.color.white
		lbl.TextSize = 24
		lbl.ZIndex = 32
		lbl.Parent = card
		registerLocaleLabel(lbl, ec.name)

		card.MouseEnter:Connect(function()
			common.tween(st, 0.14, {Color = common.color.white, Transparency = 0})
			common.tween(card, 0.14, {BackgroundColor3 = common.color.tile})
		end)
		card.MouseLeave:Connect(function()
			common.tween(st, 0.14, {Color = common.color.stroke, Transparency = 0.15})
			common.tween(card, 0.14, {BackgroundColor3 = common.color.bar})
		end)
		card.MouseButton1Click:Connect(ec.onClick)
		card.MouseButton2Click:Connect(function()
			keybinds.openBindModal(modalHost, {
				action = 'extra',
				target = ec.name,
				targetLabel = ec.name,
				category = 'extra',
				verb = 'use',
			})
		end)
	end

	local function updateHeaderHeight()
		local h = 68
		if ctrl.tabsOpen then
			h = 194
		elseif ctrl.menuOpen then
			h = 206
		end
		tabsScroll.Visible = ctrl.tabsOpen == true
		menuPane.Visible = ctrl.menuOpen == true
		common.tween(topHeader, 0.2, {Size = UDim2.fromOffset(1572, h)})
	end

	function ctrl.setMenuOpen(flag, fromSync)
		local target = flag == true
		if ctrl.menuOpen == target and fromSync then return end
		ctrl.menuOpen = target
		if ctrl.menuOpen and ctrl.tabsOpen then
			ctrl.tabsOpen = false
			tabMarkR:Destroy()
			tabMarkR = common.makeIcon(tabsBtn, 'triDown', 13, common.color.textDim, 64)
			tabMarkR.AnchorPoint = Vector2.new(1, 0.5)
			tabMarkR.Position = UDim2.new(1, -12, 0.5, 1)
		end
		menuMarkR:Destroy()
		local mKind = ctrl.menuOpen and 'x' or 'triDown'
		local mCol = ctrl.menuOpen and common.color.red or common.color.textDim
		menuMarkR = common.makeIcon(menuDropBtn, mKind, 13, mCol, 64)
		menuMarkR.AnchorPoint = Vector2.new(1, 0.5)
		menuMarkR.Position = UDim2.new(1, -12, 0.5, 1)
		updateHeaderHeight()
		shared.emit('tutorialMenuOpened', target)
		if not fromSync and (shared.displayMode or 'extend') == 'duplicate' then
			for _, inst in instances do
				if inst ~= ctrl and inst.setMenuOpen then
					inst.setMenuOpen(target, true)
				end
			end
		end
	end

	menuDropBtn.MouseButton1Click:Connect(function()
		ctrl.setMenuOpen(not ctrl.menuOpen)
	end)

	function ctrl.setTabsOpen(flag, fromSync)
		local target = flag == true
		if ctrl.tabsOpen == target and fromSync then return end
		ctrl.tabsOpen = target
		if ctrl.tabsOpen and ctrl.menuOpen then
			ctrl.menuOpen = false
			menuMarkR:Destroy()
			menuMarkR = common.makeIcon(menuDropBtn, 'triDown', 13, common.color.textDim, 64)
			menuMarkR.AnchorPoint = Vector2.new(1, 0.5)
			menuMarkR.Position = UDim2.new(1, -12, 0.5, 1)
		end
		tabMarkR:Destroy()
		local mKind = ctrl.tabsOpen and 'x' or 'triDown'
		local mCol = ctrl.tabsOpen and common.color.red or common.color.textDim
		tabMarkR = common.makeIcon(tabsBtn, mKind, 13, mCol, 64)
		tabMarkR.AnchorPoint = Vector2.new(1, 0.5)
		tabMarkR.Position = UDim2.new(1, -12, 0.5, 1)
		updateHeaderHeight()
		shared.emit('tutorialTabsOpened', target)
		if not fromSync and (shared.displayMode or 'extend') == 'duplicate' then
			for _, inst in instances do
				if inst ~= ctrl and inst.setTabsOpen then
					inst.setTabsOpen(target, true)
				end
			end
		end
	end

	tabsBtn.MouseButton1Click:Connect(function()
		ctrl.setTabsOpen(not ctrl.tabsOpen)
	end)
	tabsBtn.MouseButton2Click:Connect(function()
		keybinds.openBindModal(modalHost, {
			action = 'toggleTabs',
			target = 'toggle',
			targetLabel = 'toggle',
			category = 'system utility',
			verb = 'use',
		})
	end)

	local function refreshTabsDrawer()
		tabsScroll:ClearAllChildren()
		local sf = shared.showfile
		if not sf then return end
		sf.tabs = sf.tabs or {}
		sf.tabsOrder = sf.tabsOrder or {}

		local count = math.max(5, #sf.tabsOrder + 1)
		local cardW = 286
		local pad = 16
		tabsScroll.CanvasSize = UDim2.fromOffset(count * (cardW + pad), 0)

		for i = 1, count do
			local tabName = sf.tabsOrder[i]
			local curActiveTab = ((shared.displayMode or 'extend') == 'extend') and ctrl.activeTab or sf.activeTab
			local tb = Instance.new('TextButton')
			tb.Position = UDim2.fromOffset((i - 1) * (cardW + pad), 4)
			tb.Size = UDim2.fromOffset(cardW, 74)
			tb.BackgroundColor3 = tabName and common.color.tile or common.color.modal
			tb.AutoButtonColor = false
			tb.ClipsDescendants = true
			tb.FontFace = (tabName and curActiveTab == tabName) and common.font.bold or common.font.regular
			tb.Text = tabName or '+'
			tb.TextColor3 = tabName and (curActiveTab == tabName and common.color.white or common.color.textDim) or common.color.textMuted
			tb.TextSize = 24
			tb.TextTruncate = Enum.TextTruncate.AtEnd
			tb.BorderSizePixel = 0
			tb.ZIndex = 63
			tb.Parent = tabsScroll
			makeCorner(tb, 14)
			local tbPad = Instance.new('UIPadding')
			tbPad.PaddingLeft = UDim.new(0, 14)
			tbPad.PaddingRight = UDim.new(0, 14)
			tbPad.Parent = tb
			if not tabName then
				makeStroke(tb, Color3.fromRGB(38, 38, 38), 2)
			end

			tb.MouseButton1Click:Connect(function()
				if tabName then
					if (shared.displayMode or 'extend') == 'extend' then
						if ctrl.activeTab == tabName then
							ctrl.activeTab = nil
						else
							ctrl.activeTab = tabName
							ctrl.activePage = 1
						end
						ctrl.setTabsOpen(false)
						ctrl.refresh()
					else
						if sf.activeTab == tabName then
							sf.activeTab = nil
						else
							sf.activeTab = tabName
							sf.activePage = 1
						end
						ctrl.setTabsOpen(false)
						shared.emit('showfileChanged')
					end
				else
					ctrl.setTabsOpen(false)
					modalHost:openTextInput({
						title = 'new tab',
						subtitle = 'input a name for it',
						validate = function(txt)
							local clean = txt:gsub('^%s+', ''):gsub('%s+$', '')
							if #clean == 0 then return false, 'invalid name', "name can't be empty" end
							local curSf = shared.showfile
							if curSf and curSf.tabs and curSf.tabs[clean] then return false, 'name taken', 'a tab with this name already exists' end
							return true
						end,
						onAccept = function(name)
							local clean = name:gsub('^%s+', ''):gsub('%s+$', '')
							if shared.commitShowfileOp({op = 'addTab', name = clean}) then
								if (shared.displayMode or 'extend') == 'extend' then
									ctrl.activeTab = clean
									ctrl.activePage = 1
								elseif shared.showfile then
									shared.showfile.activeTab = clean
									shared.showfile.activePage = 1
								end
								ctrl.refresh()
							else
								modalHost:openAlert('name taken', 'a tab with this name already exists')
							end
						end,
					})
				end
			end)

			if tabName then
				tb.MouseButton2Click:Connect(function()
					ctrl.setTabsOpen(false)
					modalHost:openMenu(`<b>'{tabName}'</b> tab`, 'what would you like to do?', {
						{
							label = 'rename',
							onClick = function()
								modalHost:openTextInput({
									title = `renaming the '{tabName}' tab`,
									subtitle = 'input a new name for it',
									initial = tabName,
									validate = function(txt)
										local clean = txt:gsub('^%s+', ''):gsub('%s+$', '')
										if #clean == 0 then return false, 'invalid name', "name can't be empty" end
										local curSf = shared.showfile
										if clean ~= tabName and curSf and curSf.tabs and curSf.tabs[clean] then return false, 'name taken', 'a tab with this name already exists' end
										return true
									end,
									onAccept = function(newName)
										local clean = newName:gsub('^%s+', ''):gsub('%s+$', '')
										for _, inst in instances do
											if inst.activeTab == tabName then inst.activeTab = clean end
										end
										shared.commitShowfileOp({op = 'renameTab', oldName = tabName, newName = clean})
									end,
								})
							end,
						},
						{
							label = 'copy',
							onClick = function()
								modalHost:openTextInput({
									title = `copying the '{tabName}' tab`,
									subtitle = 'input a name for it',
									validate = function(txt)
										local clean = txt:gsub('^%s+', ''):gsub('%s+$', '')
										if #clean == 0 then return false, 'invalid name', "name can't be empty" end
										local curSf = shared.showfile
										if curSf and curSf.tabs and curSf.tabs[clean] then return false, 'name taken', 'a tab with this name already exists' end
										return true
									end,
									onAccept = function(newName)
										local clean = newName:gsub('^%s+', ''):gsub('%s+$', '')
										local curSf = shared.showfile
										local srcTab = curSf and curSf.tabs and curSf.tabs[tabName]
										if not srcTab then return end
										local clone = common.deepCopy(srcTab)
										clone.name = clean

										for _, pg in (clone.pages or {}) do
											for _, w in (pg.windows or {}) do
												w.id = 'win_' .. common.guid():sub(1, 8)
											end
										end
										shared.commitShowfileOp({op = 'copyTab', name = clean, data = clone})
									end,
								})
							end,
						},
						{
							label = 'keybind',
							onClick = function()
								keybinds.openBindModal(modalHost, {
									action = 'tab',
									target = tabName,
									targetLabel = tabName,
									category = 'tab',
									verb = 'switch to',
								})
							end,
						},
						{
							label = 'delete',
							danger = true,
							onClick = function()
								modalHost:openConfirm('are you sure?', 'everything inside this tab will also be deleted', "i'm sure", function()
									shared.commitShowfileOp({op = 'deleteTab', name = tabName})
									local curSf = shared.showfile
									local fbTab = curSf and curSf.tabsOrder and curSf.tabsOrder[1] or nil
									for _, inst in instances do
										if inst.activeTab == tabName then
											inst.activeTab = fbTab
											inst.activePage = 1
										end
									end
									ctrl.refresh()
								end)
							end,
						},
					})
				end)
			end
		end
	end

	for i = 1, 5 do
		pageButtons[i].MouseButton1Click:Connect(function()
			local targetTabName = ctrl.getActiveTabKey()
			local tab = ctrl.getActiveTab()
			if not tab or not targetTabName then return end
			tab.pages = tab.pages or {}
			local existingPg = tab.pages[i] or tab.pages[tostring(i)]
			if existingPg then
				if (shared.displayMode or 'extend') == 'extend' then
					ctrl.activePage = i
					ctrl.refresh()
				else
					shared.showfile.activePage = i
					shared.emit('showfileChanged')
				end
			else
				modalHost:openTextInput({
					title = 'new page',
					subtitle = 'input a name for it',
					validate = function(txt)
						if #txt:gsub('%s+', '') == 0 then return false, 'invalid name', "name can't be empty" end
						return true
					end,
					onAccept = function(name)
						local clean = name:gsub('^%s+', ''):gsub('%s+$', '')
						if shared.commitShowfileOp({op = 'addPage', tabName = targetTabName, pageIdx = i, name = clean}) then
							if (shared.displayMode or 'extend') == 'extend' then
								ctrl.activePage = i
							elseif shared.showfile then
								shared.showfile.activePage = i
							end
							ctrl.refresh()
						end
					end,
				})
			end
		end)

		pageButtons[i].MouseButton2Click:Connect(function()
			local targetTabName = ctrl.getActiveTabKey()
			local tab = ctrl.getActiveTab()
			local pg = tab and tab.pages and (tab.pages[i] or tab.pages[tostring(i)])
			if not tab or not targetTabName or not pg then return end
			modalHost:openMenu(`<b>'{pg.name}'</b> page`, 'what would you like to do?', {
				{
					label = 'rename',
					onClick = function()
						modalHost:openTextInput({
							title = `renaming the '{pg.name}' page`,
							subtitle = 'input a new name for it',
							initial = pg.name,
							onAccept = function(n)
								if #n:gsub('%s+', '') > 0 then
									shared.commitShowfileOp({op = 'renamePage', tabName = targetTabName, pageIdx = i, name = n:gsub('^%s+', ''):gsub('%s+$', '')})
								end
							end,
						})
					end,
				},
				{
					label = 'keybind',
					onClick = function()
						modalHost:openMenu('page', 'what kind do you have in mind?', {
							{
								label = 'tab specific',
								onClick = function()
									keybinds.openBindModal(modalHost, {
										action = 'page',
										target = tostring(i),
										targetLabel = pg.name,
										category = 'page',
										verb = 'switch to',
										scope = 'tab',
										tabName = targetTabName,
									})
								end,
							},
							{
								label = 'global',
								onClick = function()
									keybinds.openBindModal(modalHost, {
										action = 'page',
										target = tostring(i),
										targetLabel = tostring(i),
										category = 'page',
										verb = 'switch to',
										scope = 'global',
									})
								end,
							},
						})
					end,
				},
				{
					label = 'delete',
					danger = true,
					onClick = function()
						modalHost:openConfirm('are you sure?', 'everything inside this page will also be deleted', "i'm sure", function()
							shared.commitShowfileOp({op = 'deletePage', tabName = targetTabName, pageIdx = i})
							local liveTab = shared.showfile and shared.showfile.tabs and shared.showfile.tabs[targetTabName]
							local fallbackPage = 1
							if liveTab and liveTab.pages then
								for k = 1, 5 do
									if liveTab.pages[k] then fallbackPage = k; break end
								end
							end
							for _, inst in instances do
								if inst.activeTab == targetTabName and inst.activePage == i then
									inst.activePage = fallbackPage
								end
							end
							ctrl.refresh()
						end)
					end,
				},
			})
		end)
	end

	local entered = false

	function ctrl.setView(v, fromSync)
		ctrl.view = v
		local isCanvas = (v == 'canvas')
		extrasLayer.Visible = entered and (not isCanvas)
		canvas.area.Visible = entered and isCanvas
		if viewBar then
			viewBar.Visible = not isCanvas
		end
		if viewBtn then
			viewBtn.BackgroundColor3 = isCanvas and common.color.tile or common.color.tileHover
		end
		if viewStroke then
			viewStroke.Color = isCanvas and common.color.stroke or common.color.white
			viewStroke.Transparency = isCanvas and 0.2 or 0
		end
		common.setIconColor(viewIco, common.color.white)
		if not isCanvas then
			if (shared.displayMode or 'extend') == 'extend' then
				ctrl.encoderOpen = false
			elseif shared.encoderOpen then
				shared.encoderOpen = false
				shared.emit('encoderToggled')
			end
		end
		if not fromSync and (shared.displayMode or 'extend') == 'duplicate' then
			for _, inst in instances do
				if inst ~= ctrl and inst.setView then
					inst.setView(v, true)
				end
			end
		end
		ctrl.refresh()
	end

	function ctrl.setBottomPage(_p, _fromSync)

	end

	viewBtn.MouseButton2Click:Connect(function()
		keybinds.openBindModal(modalHost, {
			action = 'view',
			target = ctrl.view,
			targetLabel = ctrl.view,
			category = 'view',
			verb = 'switch to',
		})
	end)

	local recState = 'idle'
	local recStartTime = 0
	local recTracks = {}
	local recOpenClips = {}
	local recLastFaderTime = {}
	local recLastAttrTime = {}
	local recBlinkConn = nil
	local recEventConn = nil
	local recFaderConn = nil

	local function getOrMakeRecTrack(tId, tName)
		if not recTracks[tId] then
			recTracks[tId] = {id = tId, name = tName, muted = false, clips = {}}
		end
		return recTracks[tId]
	end

	local function ensureRecStarted()
		if recState == 'recording' then return end
		recState = 'recording'
		recStartTime = os.clock()
		railAvatarImg.Visible = false
		recPillIco.Visible = true
		recLbl.FontFace = common.font.monoBold
		recLbl.TextSize = 16
		recLbl.TextColor3 = common.color.white
		recLbl.Text = '00:00'
		menuAlertDot.Visible = true
		menuAlertDot.BackgroundColor3 = common.color.red
	end

	local function resetRecUi()
		recState = 'idle'
		table.clear(recTracks)
		table.clear(recOpenClips)
		table.clear(recLastFaderTime)
		table.clear(recLastAttrTime)
		if recBlinkConn then recBlinkConn:Disconnect(); recBlinkConn = nil end
		if recEventConn then recEventConn(); recEventConn = nil end
		if recFaderConn then recFaderConn(); recFaderConn = nil end
		common.setIconColor(recIco, common.color.white)
		common.setIconColor(recPillIco, common.color.red)
		recPillIco.Visible = false
		railAvatarImg.Visible = true
		recLbl.FontFace = common.font.medium
		recLbl.TextSize = 14
		recLbl.Text = idleHandleText
		recLbl.TextColor3 = common.color.textDim
		if recBar then recBar.Visible = false end
		menuAlertDot.Visible = (shared.blackout == true)
		menuAlertDot.BackgroundColor3 = common.color.red
	end

	local function pushRecordedClip(tId, tName, clipData)
		local tr = getOrMakeRecTrack(tId, tName)
		table.insert(tr.clips, clipData)
		return clipData
	end

	local function resolveRecordedSlotInfo(kind, key)
		if type(key) ~= 'string' then return nil, nil, nil end
		local winId, sk = key:match('^([^:]+):(.+)$')
		local win = winId and shared.findWindowById(winId)
		local sl = win and win.slots and win.slots[sk]
		if sl and win then
			local sf = shared.showfile
			local foundTab, foundPg = ctrl.activeTab, ctrl.getActivePageIndex()
			if sf and sf.tabs then
				for tn, tab in sf.tabs do
					for pi, pg in (tab.pages or {}) do
						for _, w in (pg.windows or {}) do
							if w == win then foundTab = tn; foundPg = pi; break end
						end
					end
				end
			end
			return sl.name, shared.makeSlotPath(win.name, sl.name), {tab = foundTab, page = foundPg, winId = winId, sk = sk}
		end
		return nil, nil, nil
	end

	local function finishAndSaveRecording()
		local stopT = (recState == 'recording') and math.max(0.25, os.clock() - recStartTime) or 0
		for _, entry in recOpenClips do
			if entry.clip then
				entry.clip.duration = math.max(0.25, math.floor((stopT - entry.clip.startTime) * 4 + 0.5) / 4)
			end
		end
		local orderedTrackIds = {'effects', 'positions', 'colors', 'intensity', 'steps'}
		local builtTracks = {}
		local seenTracks = {}
		local clipCount = 0
		for _, tId in orderedTrackIds do
			local tr = recTracks[tId]
			if tr and #tr.clips > 0 then
				seenTracks[tId] = true
				clipCount += #tr.clips
				table.insert(builtTracks, tr)
			end
		end
		for tId, tr in recTracks do
			if not seenTracks[tId] and tr and #tr.clips > 0 then
				clipCount += #tr.clips
				table.insert(builtTracks, tr)
			end
		end
		resetRecUi()

		if clipCount == 0 then
			modalHost:openAlert('nothing recorded', 'arm record and trigger an effect, position, color, intensity, fader, step, gif, or beam texture first')
			return
		end

		local totalDur = math.max(4, math.ceil((stopT + 0.5) * 4) / 4)
		modalHost:openTextInput({
			title = 'save recorded timecode',
			subtitle = `{clipCount} cues · {string.format('%.1fs', totalDur)} - input a name`,
			initial = `rec {os.date('%H:%M:%S')}`,
			validate = function(txt)
				if #txt:gsub('%s+', '') == 0 then return false, 'invalid name', "name can't be empty" end
				return true
			end,
			onAccept = function(name)
				local clean = name:gsub('^%s+', ''):gsub('%s+$', '')
				local tlData = {
					name = clean,
					duration = totalDur,
					loop = false,
					bpmLink = true,
					baseBpm = (shared.getEffectiveBpm and shared.getEffectiveBpm()) or 120,
					tracks = builtTracks,
				}

				local function findFreeTimecodeSlotInPage(pg)
					if not pg or type(pg.windows) ~= 'table' then return nil, nil end
					for _, w in pg.windows do
						if w.kind == 'timecode' then
							w.slots = w.slots or {}
							local rows = math.max(1, tonumber(w.h) or 1)
							local cols = math.max(1, tonumber(w.w) or 2)
							for r = 1, rows do
								for c = 1, cols do
									if not (r == 1 and c == 1) then
										local sk = `{r},{c}`
										if w.slots[sk] == nil then
											return w, sk
										end
									end
								end
							end
						end
					end
					return nil, nil
				end

				local targetWin, freeSk = findFreeTimecodeSlotInPage(ctrl.getActivePage())
				if not targetWin then
					local curTab = ctrl.getActiveTab()
					if curTab and type(curTab.pages) == 'table' then
						for _, pg in curTab.pages do
							targetWin, freeSk = findFreeTimecodeSlotInPage(pg)
							if targetWin then break end
						end
					end
				end
				if not targetWin and shared.showfile and type(shared.showfile.tabs) == 'table' then
					for _, tab in shared.showfile.tabs do
						for _, pg in (tab.pages or {}) do
							targetWin, freeSk = findFreeTimecodeSlotInPage(pg)
							if targetWin then break end
						end
						if targetWin then break end
					end
				end

				if targetWin and freeSk then
					local targetWinId, targetWinName = targetWin.id, targetWin.name
					shared.commitShowfileOp({op = 'setSlot', winId = targetWinId, slotKey = freeSk, data = tlData, preferEmpty = true})
					modalHost:openAlert('saved recorded timecode', `placed '{clean}' in '{targetWinName}' timecode pallet (right-click -> edit to trim)`)
				else
					shared.pendingSlotTransfer = {mode = 'saveRecorded', kind = 'timecode', data = tlData}
					modalHost:openAlert('save recorded timecode', `no empty timecode slot found - click any empty '+' slot in a timecode window to place '{clean}'`)
				end
			end,
		})
	end

	local function toggleRecordState()
		ctrl.setMenuOpen(false)
		if recState == 'idle' then
			recState = 'armed'
			table.clear(recTracks)
			table.clear(recOpenClips)
			table.clear(recLastFaderTime)
			table.clear(recLastAttrTime)
			railAvatarImg.Visible = false
			recPillIco.Visible = true
			recLbl.FontFace = common.font.monoBold
			recLbl.TextSize = 15
			recLbl.Text = 'ARM'
			recLbl.TextColor3 = common.color.yellow
			menuAlertDot.Visible = true
			menuAlertDot.BackgroundColor3 = common.color.yellow
			if recBar then recBar.Visible = true; recBar.BackgroundColor3 = common.color.yellow end

			recEventConn = shared.on('recordEvent', function(ev)
				if recState == 'idle' or type(ev) ~= 'table' then return end
				ensureRecStarted()
				local relT = math.max(0, math.floor((os.clock() - recStartTime) * 4 + 0.5) / 4)

				if ev.kind == 'effect' then
					local ok = `fx:{tostring(ev.key)}`
					if ev.active then
						local lbl, sPath, sLoc = resolveRecordedSlotInfo('effect', ev.key)
						local clip = pushRecordedClip('effects', 'effects', {
							id = 'cl_' .. common.guid():sub(1, 6),
							kind = 'effect',
							label = lbl or (ev.data and ev.data.name) or 'effect',
							slotPath = sPath,
							slotLoc = sLoc,
							startTime = relT,
							duration = 2.0,
						})
						recOpenClips[ok] = {clip = clip}
					elseif recOpenClips[ok] then
						recOpenClips[ok].clip.duration = math.max(0.25, math.floor((relT - recOpenClips[ok].clip.startTime) * 4 + 0.5) / 4)
						recOpenClips[ok] = nil
					end
				elseif ev.kind == 'laserLC' and type(ev.patch) == 'table' then
					pushRecordedClip('laserLC', 'laser live', {
						id = 'cl_' .. common.guid():sub(1, 6),
						kind = 'laserLC',
						label = 'laser lc',
						patch = common.deepCopy(ev.patch),
						startTime = relT,
						duration = 0.5,
					})
				elseif ev.kind == 'step' then
					local ok = `st:{tostring(ev.key)}`
					if ev.active then
						local lbl, sPath, sLoc = resolveRecordedSlotInfo('step', ev.key)
						local clip = pushRecordedClip('steps', 'steps & gifs', {
							id = 'cl_' .. common.guid():sub(1, 6),
							kind = 'step',
							label = lbl or (ev.data and ev.data.name) or 'step',
							slotPath = sPath,
							slotLoc = sLoc,
							startTime = relT,
							duration = 2.0,
						})
						recOpenClips[ok] = {clip = clip}
					elseif recOpenClips[ok] then
						recOpenClips[ok].clip.duration = math.max(0.25, math.floor((relT - recOpenClips[ok].clip.startTime) * 4 + 0.5) / 4)
						recOpenClips[ok] = nil
					end
				elseif ev.kind == 'gif' then
					local ok = `gif:{tostring(ev.key)}`
					if ev.active then
						local lbl, sPath, sLoc = resolveRecordedSlotInfo('gif', ev.key)
						local clip = pushRecordedClip('steps', 'steps & gifs', {
							id = 'cl_' .. common.guid():sub(1, 6),
							kind = 'gif',
							label = ev.label or lbl or 'gif',
							slotPath = sPath,
							slotLoc = sLoc,
							gifData = ev.gifData,
							group = ev.group,
							startTime = relT,
							duration = 4.0,
						})
						recOpenClips[ok] = {clip = clip}
					elseif recOpenClips[ok] then
						recOpenClips[ok].clip.duration = math.max(0.25, math.floor((relT - recOpenClips[ok].clip.startTime) * 4 + 0.5) / 4)
						recOpenClips[ok] = nil
					end
				elseif ev.kind == 'position' then
					local lbl, sPath, sLoc = resolveRecordedSlotInfo('position', ev.key)
					pushRecordedClip('positions', 'positions & hoists', {
						id = 'cl_' .. common.guid():sub(1, 6),
						kind = 'position',
						label = lbl or (ev.data and ev.data.name) or 'position',
						slotPath = sPath,
						slotLoc = sLoc,
						startTime = relT,
						duration = 2.0,
					})
				elseif ev.kind == 'texture' then
					local lbl, sPath, sLoc = resolveRecordedSlotInfo('texture', ev.key)
					pushRecordedClip('colors', 'colors & beams', {
						id = 'cl_' .. common.guid():sub(1, 6),
						kind = 'texture',
						label = lbl or (ev.texDef and ev.texDef.name) or 'texture',
						slotPath = sPath,
						slotLoc = sLoc,
						texDef = ev.texDef,
						group = ev.selections,
						startTime = relT,
						duration = 2.0,
					})
				elseif ev.kind == 'color' then
					pushRecordedClip('colors', 'colors & beams', {
						id = 'cl_' .. common.guid():sub(1, 6),
						kind = 'color',
						label = ev.mode == 'all' and 'color' or `color ({ev.mode})`,
						colors = ev.colors,
						mode = ev.mode or 'align',
						group = ev.selections,
						startTime = relT,
						duration = 2.0,
					})
				elseif ev.kind == 'attr' then
					local attrName = ev.attr
					if not attrName then return end
					local now = os.clock()
					if (ev.mode == 'encoder' or ev.mode == 'delta') and recLastAttrTime[attrName] and (now - recLastAttrTime[attrName]) < 0.14 then
						return
					end
					recLastAttrTime[attrName] = now
					local resolvedVal = ev.resolvedValue
					if resolvedVal == nil then
						resolvedVal = fixtureEngine.getSelectionAvgAttr(ev.selections, attrName)
					end
					if resolvedVal == nil then
						resolvedVal = tonumber(ev.value) or 0
					end
					if attrName == 'wheel' then
						return
					elseif attrName == 'dim' then
						pushRecordedClip('intensity', 'intensity & faders', {
							id = 'cl_' .. common.guid():sub(1, 6),
							kind = 'intensity',
							label = `dim {math.round(resolvedVal)}%`,
							value = resolvedVal,
							group = ev.selections,
							startTime = relT,
							duration = 2.0,
						})
					elseif attrName == 'iris' then
						pushRecordedClip('colors', 'colors & beams', {
							id = 'cl_' .. common.guid():sub(1, 6),
							kind = 'iris',
							label = `iris {math.round(resolvedVal)}%`,
							value = math.clamp(math.round(resolvedVal), 5, 100),
							group = ev.selections,
							startTime = relT,
							duration = 2.0,
						})
					elseif attrName == 'gobo' then
						local gNum = math.round(resolvedVal)
						local gPreset = common.goboPresets and common.goboPresets[gNum]
						local spinAvg = fixtureEngine.getSelectionAvgAttr(ev.selections, 'gobo spin')
						pushRecordedClip('colors', 'colors & beams', {
							id = 'cl_' .. common.guid():sub(1, 6),
							kind = 'gobo',
							label = (gPreset and gPreset.name) or (gNum == 0 and 'Open' or `Gobo {gNum}`),
							gobo = gNum,
							value = gNum,
							spin = spinAvg,
							group = ev.selections,
							startTime = relT,
							duration = 2.0,
						})
					elseif attrName == 'height' then
						pushRecordedClip('positions', 'positions & hoists', {
							id = 'cl_' .. common.guid():sub(1, 6),
							kind = 'hoist',
							label = `hoist {string.format('%.1f', resolvedVal)}`,
							value = resolvedVal,
							group = ev.selections,
							startTime = relT,
							duration = 1.5,
						})
					else
						local tId, tName = 'effects', 'effects'
						if attrName == 'pan' or attrName == 'tilt' or attrName == 'spin' then
							tId, tName = 'positions', 'positions & hoists'
						elseif attrName == 'hue' or attrName == 'saturation' or attrName == 'red' or attrName == 'green' or attrName == 'blue' then
							tId, tName = 'colors', 'colors & beams'
						end
						pushRecordedClip(tId, tName, {
							id = 'cl_' .. common.guid():sub(1, 6),
							kind = 'attr',
							attr = attrName,
							label = `{attrName} {math.round(resolvedVal)}`,
							value = resolvedVal,
							group = ev.selections,
							startTime = relT,
							duration = 1.5,
						})
					end
				elseif ev.kind == 'hoistAction' then
					pushRecordedClip('positions', 'positions & hoists', {
						id = 'cl_' .. common.guid():sub(1, 6),
						kind = 'hoist',
						label = ev.label or 'hoist',
						value = tonumber(ev.value) or 0,
						group = ev.selections,
						startTime = relT,
						duration = math.max(0.5, tonumber(ev.duration) or 1.5),
					})
				end
			end)

			recFaderConn = shared.on('faderChanged', function(fKey, val)
				if recState == 'idle' or shared._tcInternal or type(fKey) ~= 'string' then return end
				local now = os.clock()
				if recLastFaderTime[fKey] and (now - recLastFaderTime[fKey]) < 0.14 then return end
				recLastFaderTime[fKey] = now
				ensureRecStarted()
				local relT = math.max(0, math.floor((now - recStartTime) * 4 + 0.5) / 4)
				local winId, sk = fKey:match('^([^:]+):(.+)$')
				if not winId or not sk then return end
				local win = shared.findWindowById(winId)
				local sl = win and win.slots and win.slots[sk]
				pushRecordedClip('intensity', 'intensity & faders', {
					id = 'cl_' .. common.guid():sub(1, 6),
					kind = 'fader',
					label = `{sl and sl.name or 'fader'} {math.round(tonumber(val) or 0)}`,
					winId = winId,
					slotKey = sk,
					value = tonumber(val) or 0,
					startTime = relT,
					duration = 0.5,
				})
			end)

			recBlinkConn = runService.RenderStepped:Connect(function()
				if recState == 'armed' then
					local blink = (os.clock() % 1.0) < 0.5 and common.color.yellow or common.color.white
					common.setIconColor(recIco, blink)
					common.setIconColor(recPillIco, blink)
				elseif recState == 'recording' then
					local el = math.max(0, os.clock() - recStartTime)
					local m = math.floor(el / 60)
					local s = math.floor(el % 60)
					recLbl.Text = string.format('%02d:%02d', m, s)
					if recBar then recBar.BackgroundColor3 = common.color.red end
					local pulse = (os.clock() % 0.8) < 0.45 and common.color.red or common.color.white
					common.setIconColor(recIco, pulse)
					common.setIconColor(recPillIco, pulse)
				end
			end)
		elseif recState == 'armed' then
			resetRecUi()
		elseif recState == 'recording' then
			finishAndSaveRecording()
		end
	end
	ctrl.toggleRecord = toggleRecordState
	recBtn.MouseButton1Click:Connect(toggleRecordState)
	brandBox.MouseButton1Click:Connect(function()
		if recState ~= 'idle' then
			toggleRecordState()
		else
			ctrl.openAboutModal()
		end
	end)

	local function actView()
		ctrl.setMenuOpen(false)
		ctrl.setView(ctrl.view == 'canvas' and 'extras' or 'canvas')
	end
	viewBtn.MouseButton1Click:Connect(actView)

	local function actSelect()
		ctrl.setMenuOpen(false)
		if not ctrl.getActiveTab() then
			modalHost:openAlert("can't make a fixture selection", "a tab isn't selected")
			return
		end
		editors.openFixtureSelectionWizard(modalHost)
	end
	selBtn.MouseButton1Click:Connect(actSelect)
	selBtn.MouseButton2Click:Connect(function()
		keybinds.openBindModal(modalHost, {
			action = 'selectFixtures',
			target = 'select',
			targetLabel = 'select',
			category = 'system utility',
			verb = 'use',
		})
	end)

	local function actClear()
		ctrl.setMenuOpen(false)
		common.setIconColor(clrIco, common.color.red)
		shared.clearSelections()
		fixtureEngine.refreshSelectionHighlight()
		task.delay(0.18, function()
			common.setIconColor(clrIco, common.color.white)
		end)
	end
	clrBtn.MouseButton1Click:Connect(actClear)
	clrBtn.MouseButton2Click:Connect(function()
		keybinds.openBindModal(modalHost, {
			action = 'extra',
			target = 'clear',
			targetLabel = 'clear selections',
			category = 'system utility',
			verb = 'use',
		})
	end)

	function ctrl.toggleEncoders()
		ctrl.setMenuOpen(false)
		if ctrl.view ~= 'canvas' then ctrl.setView('canvas') end
		if (shared.displayMode or 'extend') == 'extend' then
			ctrl.encoderOpen = not ctrl.encoderOpen
			ctrl.refresh()
		else
			shared.encoderOpen = not shared.encoderOpen
			shared.emit('encoderToggled')
		end
	end
	encBtn.MouseButton1Click:Connect(ctrl.toggleEncoders)
	encBtn.MouseButton2Click:Connect(function()
		keybinds.openBindModal(modalHost, {
			action = 'extra',
			target = 'encoders',
			targetLabel = 'encoders',
			category = 'system utility',
			verb = 'toggle',
		})
	end)

	local function actBlackout()
		ctrl.setMenuOpen(false)
		shared.blackout = not shared.blackout
		shared.sendAction('blackout', shared.blackout)
		fixtureEngine.refreshAll()
		shared.emit('blackoutChanged')
	end
	blkBtn.MouseButton1Click:Connect(actBlackout)
	blkBtn.MouseButton2Click:Connect(function()
		keybinds.openBindModal(modalHost, {
			action = 'extra',
			target = 'blackout',
			targetLabel = 'blackout',
			category = 'system utility',
			verb = 'toggle',
		})
	end)

	recBtn.MouseButton2Click:Connect(function()
		keybinds.openBindModal(modalHost, {
			action = 'extra',
			target = 'record',
			targetLabel = 'record',
			category = 'system utility',
			verb = 'toggle',
		})
	end)

	p2Clock.MouseButton1Click:Connect(function() ctrl.setMenuOpen(false); ctrl.openClockModal() end)
	p2Wl.MouseButton1Click:Connect(function() ctrl.setMenuOpen(false); ctrl.openWhitelistModal() end)
	p2Sf.MouseButton1Click:Connect(function() ctrl.setMenuOpen(false); ctrl.openShowfileModal() end)
	p2Vp.MouseButton1Click:Connect(function() ctrl.setMenuOpen(false); ctrl.openViewportModal() end)
	p2Kb.MouseButton1Click:Connect(function() ctrl.setMenuOpen(false); keybinds.openMainMenu(modalHost) end)
	p2Lang.MouseButton1Click:Connect(function() ctrl.setMenuOpen(false); ctrl.openLanguageModal() end)
	p2Addons.MouseButton1Click:Connect(function() ctrl.setMenuOpen(false); ctrl.openAddonsModal() end)
	p2Modules.MouseButton1Click:Connect(function() ctrl.setMenuOpen(false); ctrl.openModulesModal() end)
	p2About.MouseButton1Click:Connect(function() ctrl.setMenuOpen(false); ctrl.openAboutModal() end)

	local activeHotkeyModal = nil
	function ctrl._clearHotkeyModal()
		activeHotkeyModal = nil
	end
	function ctrl.toggleModal(tagKey, matchTitles, openFn)
		ctrl.setMenuOpen(false)
		if ctrl.tabsOpen then ctrl.setTabsOpen(false) end
		if modalHost:hasOpenModal() then
			local topT = modalHost.getTopTitle and modalHost:getTopTitle() or ''
			local isSame = (activeHotkeyModal == tagKey)
			if not isSame and type(matchTitles) == 'table' then
				for _, t in matchTitles do
					if topT == t then isSame = true; break end
				end
			end
			if isSame then
				activeHotkeyModal = nil
				modalHost:closeAll()
				return
			end
			modalHost:closeAll()
		end
		activeHotkeyModal = tagKey
		openFn()
	end

	local kpActions = {
		kp1 = function() if modalHost:hasOpenModal() then activeHotkeyModal = nil; modalHost:closeAll() end; actView() end,
		kp2 = toggleRecordState,
		kp3 = function() ctrl.toggleModal('select', {'new fixture selection'}, actSelect) end,
		kp4 = actClear,
		kp5 = ctrl.toggleEncoders,
		kp6 = actBlackout,
		kp7 = function() ctrl.toggleModal('clock', {'clock'}, ctrl.openClockModal) end,
		kp8 = function() ctrl.toggleModal('showfile', {'show file', 'version history'}, ctrl.openShowfileModal) end,
		kp9 = function() ctrl.toggleModal('viewport', {'viewport', 'display mode (win+p)'}, ctrl.openViewportModal) end,
		kp0 = function() ctrl.toggleModal('keybinds', {'keybinds', 'keybind palettes', 'view keybinds'}, function() keybinds.openMainMenu(modalHost) end) end,
	}
	function ctrl.runNumpadHotkey(slotTag)
		if not entered then return end
		local fn = kpActions[slotTag]
		if fn then fn() end
	end

	function ctrl.openCommandPalette()
		if not entered or not shared.proTools or not shared.proTools.openCommandPalette then return end
		ctrl.setMenuOpen(false)
		if ctrl.tabsOpen then ctrl.setTabsOpen(false) end
		shared.proTools.openCommandPalette(modalHost, ctrl)
	end

	if shared.proTools and shared.proTools.mountPerfHud then
		shared.proTools.mountPerfHud(board)
	end

	for _, pair in {
		{btn = p2Clock, name = 'clock'},
		{btn = p2Wl, name = 'management'},
		{btn = p2Sf, name = 'show file'},
		{btn = p2Vp, name = 'viewport'},
		{btn = p2Kb, name = 'keybinds'},
		{btn = p2Lang, name = 'language'},
		{btn = p2Addons, name = 'addons'},
		{btn = p2Modules, name = 'modules'},
		{btn = p2About, name = 'about'},
	} do
		pair.btn.MouseButton2Click:Connect(function()
			keybinds.openBindModal(modalHost, {
				action = 'extra',
				target = pair.name,
				targetLabel = pair.name,
				category = 'extra',
				verb = 'open',
			})
		end)
	end

	function ctrl.refreshChrome()
		lockedLayer.Visible = not shared.unlocked
		local dm = shared.displayMode or 'extend'
		local isStandby = (#instances > 1) and ((dm == 'primary' and panelIndex ~= 1) or (dm == 'secondary' and panelIndex ~= 2))
		standbyLayer.Visible = isStandby and shared.unlocked == true

		local encIsOpen = (dm == 'extend') and (ctrl.encoderOpen == true) or (shared.encoderOpen == true)
		common.setIconColor(encIco, common.color.white)
		encBar.Visible = encIsOpen
		if encBtn then
			encBtn.BackgroundColor3 = encIsOpen and common.color.tileHover or common.color.tile
		end
		if encStroke then
			encStroke.Color = encIsOpen and common.color.white or common.color.stroke
			encStroke.Transparency = encIsOpen and 0 or 0.2
		end
		common.setIconColor(blkIco, shared.blackout and common.color.red or common.color.white)
		blkBar.Visible = shared.blackout == true
		if blkBar then
			blkBar.BackgroundColor3 = shared.blackout and common.color.red or common.color.white
		end
		if blkStroke then
			blkStroke.Color = shared.blackout and common.color.red or common.color.stroke
			blkStroke.Transparency = shared.blackout and 0 or 0.2
		end
		if menuAlertDot then
			menuAlertDot.Visible = (shared.blackout == true) or (recState ~= 'idle')
			menuAlertDot.BackgroundColor3 = (recState == 'armed') and common.color.yellow or common.color.red
		end
		if viewLbl then
			local lt = shared.locale and shared.locale.t or function(s) return s end
			viewLbl.Text = common.theme.titleCase(lt(ctrl.view == 'canvas' and 'view' or 'extras'))
		end
		encDrawer.refresh()

		if dm ~= 'extend' and shared.showfile then
			ctrl.activeTab = shared.showfile.activeTab
			ctrl.activePage = shared.showfile.activePage or 1
		end

		local tab = ctrl.getActiveTab()
		local hasModal = modalHost:hasOpenModal()
		local lt = shared.locale and shared.locale.t or function(s) return s end
		tabsBtnLbl.Text = common.theme.titleCase((tab and tab.name) or lt('tabs'))
		pageStrip.Visible = (not hasModal) and (ctrl.view == 'canvas') and (tab ~= nil)
		tabsBtn.Visible = (not hasModal) and (ctrl.view == 'canvas')

		if tab then
			local activeP = ctrl.getActivePageIndex()
			for i = 1, 5 do
				local pg = tab.pages and (tab.pages[i] or tab.pages[tostring(i)])
				local pb = pageButtons[i]
				local ind = pageIndicators[i]
				if pg then
					pb.Text = common.theme.titleCase(pg.name or tostring(i))
					pb.FontFace = (i == activeP) and common.font.semiBold or common.font.medium
					pb.TextColor3 = (i == activeP) and common.color.white or common.color.textDim
					pb.BackgroundTransparency = (i == activeP) and 0 or 1
					ind.Visible = (i == activeP)
				else
					pb.Text = '+'
					pb.FontFace = common.font.regular
					pb.TextColor3 = common.color.textMuted
					pb.BackgroundTransparency = 1
					ind.Visible = false
				end
			end
		else
			for i = 1, 5 do
				pageButtons[i].BackgroundTransparency = 1
				pageIndicators[i].Visible = false
			end
		end

		refreshTabsDrawer()
	end

	function ctrl.refresh(op)
		ctrl.refreshChrome()
		canvas.refresh(op)
	end

	shared.on('showfileChanged', function(op) ctrl.refresh(op) end)
	shared.on('encoderToggled', ctrl.refreshChrome)
	shared.on('blackoutChanged', ctrl.refreshChrome)
	shared.on('whitelistChanged', ctrl.refreshChrome)

	table.insert(instances, ctrl)
	if modals.setLinkedHosts then
		local hostList = {}
		for _, inst in instances do
			if inst.modalHost then
				table.insert(hostList, inst.modalHost)
			end
		end
		modals.setLinkedHosts(hostList, function()
			return (shared.displayMode or 'extend') == 'duplicate'
		end)
	end
	ctrl.refresh()

	local startupDone = false
	local depBlocked = false
	local bootSpinning = true
	local promptPulseConn = nil

	local function getDependencyResults()
		local list = type(shared.depChecks) == 'table' and shared.depChecks or {}
		if #list == 0 then
			local streamingOff = (workspace.StreamingEnabled == false)
			list = {
				{
					id = 'streaming',
					name = 'Workspace StreamingEnabled',
					required = true,
					ok = streamingOff,
					status = streamingOff and 'OFF (Ready)' or 'ON (Must be OFF)',
					fix = 'Select Workspace in Explorer -> Properties -> uncheck StreamingEnabled, save the place, and run again.',
				},
			}
		end
		local hasFail = false
		for _, item in ipairs(list) do
			if item.required ~= false and item.ok == false then
				hasFail = true
			end
		end
		return list, hasFail
	end

	local function showDependencyBlockCard(checks)
		if not startupLayer.Parent then return end
		bootSpinning = false
		depBlocked = true
		startPress.Visible = false
		startPress.Active = false

		ringGrad.Transparency = NumberSequence.new(0)
		ringGrad.Color = ColorSequence.new(common.color.red, common.color.red)
		morphStroke.Color = common.color.red
		common.tween(morphStroke, 0.35, {Thickness = 2.5, Transparency = 0.05})

		common.tween(bootMark, 0.16, {TextTransparency = 1})
		common.tween(bootStatusLbl, 0.16, {TextTransparency = 1})

		local wooshInfo = TweenInfo.new(0.55, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
		game:GetService('TweenService'):Create(morphCard, wooshInfo, {Size = UDim2.fromOffset(920, 560)}):Play()
		game:GetService('TweenService'):Create(morphCorner, wooshInfo, {CornerRadius = UDim.new(0, 26)}):Play()

		for _, child in ipairs(depList:GetChildren()) do
			if child:IsA('Frame') then child:Destroy() end
		end
		for idx, item in ipairs(checks) do
			local row = Instance.new('Frame')
			row.LayoutOrder = idx
			row.Size = UDim2.new(1, -8, 0, item.ok and 56 or 92)
			row.BackgroundColor3 = common.color.tile
			row.BorderSizePixel = 0
			row.ZIndex = 199
			row.Parent = depList
			makeCorner(row, 12)
			makeStroke(row, item.ok and Color3.fromRGB(65, 195, 115) or (item.required ~= false and common.color.red or Color3.fromRGB(240, 185, 65)), 1.2, 0.25)

			local badge = Instance.new('TextLabel')
			badge.Position = UDim2.fromOffset(14, 14)
			badge.Size = UDim2.fromOffset(72, 26)
			badge.BackgroundColor3 = item.ok and Color3.fromRGB(34, 125, 72) or (item.required ~= false and Color3.fromRGB(165, 38, 42) or Color3.fromRGB(155, 112, 28))
			badge.BorderSizePixel = 0
			badge.FontFace = common.font.bold
			badge.Text = item.ok and 'PASS' or (item.required ~= false and 'FAIL' or 'WARN')
			badge.TextColor3 = common.color.white
			badge.TextSize = 13
			badge.ZIndex = 200
			badge.Parent = row
			makeCorner(badge, 7)

			local nameLbl = Instance.new('TextLabel')
			nameLbl.Position = UDim2.fromOffset(98, 12)
			nameLbl.Size = UDim2.new(1, -116, 0, 28)
			nameLbl.BackgroundTransparency = 1
			nameLbl.FontFace = common.font.bold
			nameLbl.Text = `{item.name}  ({item.status or (item.ok and 'OK' or 'Action Needed')})`
			nameLbl.TextColor3 = common.color.white
			nameLbl.TextSize = 17
			nameLbl.TextXAlignment = Enum.TextXAlignment.Left
			nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
			nameLbl.ZIndex = 200
			nameLbl.Parent = row

			if not item.ok then
				local fixLbl = Instance.new('TextLabel')
				fixLbl.Position = UDim2.fromOffset(98, 42)
				fixLbl.Size = UDim2.new(1, -116, 0, 42)
				fixLbl.BackgroundTransparency = 1
				fixLbl.FontFace = common.font.regular
				fixLbl.Text = tostring(item.fix or 'Enable this setting in Roblox Studio, save, and restart.')
				fixLbl.TextColor3 = common.color.textSoft
				fixLbl.TextSize = 14
				fixLbl.TextWrapped = true
				fixLbl.TextXAlignment = Enum.TextXAlignment.Left
				fixLbl.TextYAlignment = Enum.TextYAlignment.Top
				fixLbl.ZIndex = 200
				fixLbl.Parent = row
			end
		end

		task.delay(0.22, function()
			if not startupLayer.Parent then return end
			bootMark.Visible = false
			bootStatusLbl.Visible = false
			welcomeGroup.Visible = false
			depGroup.Visible = true
		end)
	end

	runService.RenderStepped:Connect(function(dt)
		if bootSpinning and startupLayer.Parent and ringGrad.Parent then
			ringGrad.Rotation = (ringGrad.Rotation + dt * 260) % 360
		end
	end)

	local function showWelcomeCard()
		if not startupLayer.Parent or not startupDone then return end
		bootSpinning = false

		ringGrad.Transparency = NumberSequence.new(0)
		ringGrad.Color = ColorSequence.new(common.color.white, common.color.white)
		morphStroke.Color = shared.unlocked and common.color.white or common.color.red
		common.tween(morphStroke, 0.35, {Thickness = 2.5, Transparency = 0.08})

		common.tween(bootMark, 0.16, {TextTransparency = 1})
		common.tween(bootStatusLbl, 0.16, {TextTransparency = 1})

		local wooshInfo = TweenInfo.new(0.58, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
		game:GetService('TweenService'):Create(morphCard, wooshInfo, {Size = UDim2.fromOffset(780, 268)}):Play()
		game:GetService('TweenService'):Create(morphCorner, wooshInfo, {CornerRadius = UDim.new(0, 32)}):Play()

		if not shared.unlocked then
			local lt = shared.locale and shared.locale.t or function(s) return s end
			welcomePrompt.Text = common.theme.titleCase(lt("gui's locked"))
			welcomePrompt.TextColor3 = common.color.red
			avatarStroke.Color = common.color.red
		else
			welcomePrompt.Text = 'Click anywhere to continue'
			welcomePrompt.TextColor3 = common.color.textSoft
			avatarStroke.Color = common.color.strokeBright
		end

		task.delay(0.22, function()
			if not startupLayer.Parent or entered then return end
			bootMark.Visible = false
			bootStatusLbl.Visible = false
			welcomeGroup.Visible = true
			common.tween(avatarRing, 0.32, {BackgroundTransparency = 0})
			common.tween(avatarStroke, 0.32, {Transparency = 0.2})
			common.tween(avatarImg, 0.32, {ImageTransparency = 0, BackgroundTransparency = 0})
			common.tween(welcomeTitle, 0.34, {TextTransparency = 0})
			common.tween(welcomeSub, 0.36, {TextTransparency = 0})
			common.tween(welcomePrompt, 0.38, {TextTransparency = 0.15})

			if not promptPulseConn then
				promptPulseConn = runService.RenderStepped:Connect(function()
					if not startupLayer.Parent or entered or not welcomeGroup.Visible then return end
					if shared.unlocked then
						welcomePrompt.TextTransparency = 0.25 + 0.35 * (0.5 + 0.5 * math.sin(os.clock() * 3.2))
					end
				end)
			end
		end)
	end

	task.spawn(function()
		task.wait(0.35)
		if not startupLayer.Parent then return end
		local totalGuis = math.max(1, #instances)
		local stages = {
			'Starting',
			'Checking dependencies',
			`Connecting {totalGuis} {totalGuis == 1 and 'display' or 'displays'}`,
			'Loading showfile',
		}
		for _, label in stages do
			if not startupLayer.Parent then return end
			bootStatusLbl.Text = label
			task.wait(0.26)
		end
		if not startupLayer.Parent then return end
		local depListRes, hasDepFail = getDependencyResults()
		if hasDepFail then
			bootStatusLbl.Text = 'Setup required'
			startupDone = true
			showDependencyBlockCard(depListRes)
			return
		end
		bootStatusLbl.Text = 'Ready'
		task.wait(0.22)
		if not startupLayer.Parent then return end
		startupDone = true
		showWelcomeCard()
	end)

	shared.on('whitelistChanged', function()
		task.defer(function()
			lockedLayer.Visible = not shared.unlocked
			if shared.unlocked then
				if startupDone and not entered and startupLayer.Parent then
					ctrl.enterPanel()
				else
					ctrl.refresh()
				end
			elseif startupDone and not entered and startupLayer.Parent then
				morphStroke.Color = common.color.red
				local lt = shared.locale and shared.locale.t or function(s) return s end
				welcomePrompt.Text = common.theme.titleCase(lt("gui's locked"))
				welcomePrompt.TextColor3 = common.color.red
				avatarStroke.Color = common.color.red
			end
		end)
	end)

	function ctrl.enterPanel()
		if entered or depBlocked or not startupDone or not shared.unlocked or not startupLayer.Parent then return end
		entered = true
		if promptPulseConn then
			promptPulseConn:Disconnect()
			promptPulseConn = nil
		end
		startPress.Visible = false
		startPress.Active = false

		topHeader.Position = UDim2.fromOffset(14, -84)
		topHeader.Visible = true
		canvas.area.Visible = (ctrl.view == 'canvas')
		extrasLayer.Visible = (ctrl.view ~= 'canvas')
		ctrl.refresh()

		common.tween(morphCard, 0.28, {Size = UDim2.fromOffset(820, 282), BackgroundTransparency = 1}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		common.tween(morphStroke, 0.24, {Transparency = 1})
		for _, d in welcomeGroup:GetDescendants() do
			if d:IsA('TextLabel') then
				common.tween(d, 0.2, {TextTransparency = 1})
			elseif d:IsA('ImageLabel') then
				common.tween(d, 0.2, {ImageTransparency = 1, BackgroundTransparency = 1})
			elseif d:IsA('Frame') then
				common.tween(d, 0.2, {BackgroundTransparency = 1})
			elseif d:IsA('UIStroke') then
				common.tween(d, 0.2, {Transparency = 1})
			end
		end
		common.tween(startupLayer, 0.32, {BackgroundTransparency = 1})

		task.delay(0.24, function()
			if startupLayer.Parent then startupLayer:Destroy() end
			if startPress.Parent then startPress:Destroy() end
			common.tween(topHeader, 0.42, {Position = UDim2.fromOffset(14, 14)}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
			local tutMod = script.Parent:FindFirstChild('TutorialEngine')
			if tutMod then
				local okT, tut = pcall(require, tutMod)
				if okT and tut then
					local tutRefs = {
						tabsBtn = tabsBtn,
						tabsScroll = tabsScroll,
						menuDropBtn = menuDropBtn,
						menuDrawer = menuPane,
						selBtn = selBtn,
						clrBtn = clrBtn,
						encBtn = encBtn,
						toolsBtn = toolsBtn,
						p2Vp = p2Vp,
						p2Lang = p2Lang,
						drawOkBtn = drawOkBtn,
						getActivePage = function()
							return ctrl.getActivePage and ctrl.getActivePage() or shared.getActivePage()
						end,
						ensureCanvas = function()
							if ctrl.view ~= 'canvas' and ctrl.setView then
								ctrl.setView('canvas')
							end
						end,
					}
					shared.openTutorial = function()
						tut.openLanguageAndStart(board, shared, common, tutRefs)
					end
					shared.openLessons = function()
						tut.openLessonsHub(board, shared, common, tutRefs, modalHost)
					end
					if panelIndex == 1 and tut.shouldAutoShow() then
						task.delay(0.35, function()
							tut.openLanguageAndStart(board, shared, common, tutRefs)
						end)
					end
				end
			end
		end)
	end

	local function onStartPress()
		if depBlocked or not startupDone or not shared.unlocked then return end
		for _, inst in instances do
			if inst.enterPanel then
				inst.enterPanel()
			end
		end
	end
	startPress.MouseButton1Down:Connect(onStartPress)
	startPress.MouseButton1Click:Connect(onStartPress)

	return ctrl
end

return controller
