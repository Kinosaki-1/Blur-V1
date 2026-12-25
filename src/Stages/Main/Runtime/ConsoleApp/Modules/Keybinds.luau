--[[
  keyboard shortcut manager for the console , lets you bind any key to pool slots,
  playbacks (flash/swop/go+), macros, pages, tabs, blackout, or show commands without
  fighting Roblox chat or text boxes
]]
local userInput = game:GetService('UserInputService')

local keybinds = {}

local shared = nil
local common = nil
local actionRunner = nil

local keyDisplayNames = {
	One = '1', Two = '2', Three = '3', Four = '4', Five = '5',
	Six = '6', Seven = '7', Eight = '8', Nine = '9', Zero = '0',
	LeftBracket = '[', RightBracket = ']', Minus = '-', Equals = '=',
	Semicolon = ';', Quote = "'", Comma = ',', Period = '.', Slash = '/',
	BackSlash = '\\', Backquote = '`', Space = 'space',
	KeypadZero = 'KP0', KeypadOne = 'KP1', KeypadTwo = 'KP2', KeypadThree = 'KP3', KeypadFour = 'KP4',
	KeypadFive = 'KP5', KeypadSix = 'KP6', KeypadSeven = 'KP7', KeypadEight = 'KP8', KeypadNine = 'KP9',
}

local function formatKeyName(keyCodeName)
	return keyDisplayNames[keyCodeName] or keyCodeName
end

local warnColor = Color3.fromRGB(222, 205, 142)

local function localeTf(fmt, ...)
	local loc = shared and shared.locale
	if loc and loc.tf then
		return loc.tf(fmt, ...)
	end
	return string.format(fmt, ...)
end

local function describeBinding(b)
	return `{b.verb or 'use'} '{b.targetLabel or b.target or '?'}' {b.category or 'action'}`
end

local function findConflict(pal, keyName, spec)
	local b = pal[keyName]
	if type(b) ~= 'table' then return nil end
	if spec and b.action == spec.action and b.target == spec.target and b.scope == spec.scope and b.tabName == spec.tabName then
		return nil
	end
	return b
end

local function makeCorner(p, r)
	local c = Instance.new('UICorner')
	c.CornerRadius = UDim.new(0, r or 12)
	c.Parent = p
	return c
end

local function makeStroke(p, col, thick)
	local s = Instance.new('UIStroke')
	s.Color = col or common.color.strokeDim
	s.Thickness = thick or 2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	s.Parent = p
	return s
end

function keybinds.init(sharedMod, commonMod, runner)
	shared = sharedMod
	common = commonMod
	actionRunner = runner

	local heldBindings = {}

	userInput.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then return end
		if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
		if not shared.unlocked or not shared.showfile then return end
		if keybinds._capturing then return end

		local palName = shared.showfile.activePalette
		if not palName then return end
		local palettes = shared.showfile.keybindPalettes
		local pal = palettes and palettes[palName]
		if not pal then return end

		local keyName = input.KeyCode.Name
		local binding = pal[keyName]
		if binding and actionRunner then
			heldBindings[keyName] = binding
			actionRunner(binding, 'press')
		end
	end)

	userInput.InputEnded:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
		local keyName = input.KeyCode.Name
		local held = heldBindings[keyName]
		if held then
			heldBindings[keyName] = nil
			if actionRunner then
				actionRunner(held, 'release')
			end
		end
	end)
end

function keybinds.getPalettes()
	local sf = shared.showfile
	if not sf then return {} end
	sf.keybindPalettes = sf.keybindPalettes or {}
	return sf.keybindPalettes
end

function keybinds.openMainMenu(modalHost)
	local sf = shared.showfile
	local cur = sf and sf.activePalette
	local sub = cur and `current palette: '{cur}'` or 'current palette: none'

	modalHost:openMenu('keybinds', sub, {
		{
			label = 'palettes',
			onClick = function()
				keybinds.openPalettesMenu(modalHost)
			end,
		},
		{
			label = 'view keybinds',
			onClick = function()
				if not shared.showfile.activePalette then
					modalHost:openAlert('view what?', "a palette isn't selected")
					return
				end
				keybinds.openViewKeybinds(modalHost)
			end,
		},
	})
end

function keybinds.openPalettesMenu(modalHost)
	modalHost:openMenu('keybind palettes', 'what would you like to do?', {
		{
			label = 'switch',
			onClick = function()
				local pals = keybinds.getPalettes()
				local names = {}
				for n in pals do table.insert(names, n) end
				table.sort(names)
				if #names == 0 then
					modalHost:openAlert('switch to or out of what?', 'no palettes exist')
					return
				end
				modalHost:openGridPicker({
					title = 'keybind palettes',
					subtitle = 'choose a palette to switch to or out of',
					items = names,
					selected = shared.showfile.activePalette,
					fillRows = 2,
					onSelect = function(picked)
						if shared.showfile.activePalette == picked then
							shared.commitShowfileOp({op = 'setActivePalette'})
							modalHost:openAlert('success', `switched out of '{picked}' palette`)
						else
							shared.commitShowfileOp({op = 'setActivePalette', name = picked})
							modalHost:openAlert('success', `switched to '{picked}' palette`)
						end
					end,
				})
			end,
		},
		{
			label = 'create & switch',
			onClick = function()
				modalHost:openTextInput({
					title = 'new palette',
					subtitle = 'input a name for it',
					validate = function(txt)
						local clean = txt:gsub('^%s+', ''):gsub('%s+$', '')
						if #clean == 0 then return false, 'invalid name', "name can't be empty" end
						if keybinds.getPalettes()[clean] then return false, 'name taken', 'a palette with this name already exists' end
						return true
					end,
					onAccept = function(txt)
						local clean = txt:gsub('^%s+', ''):gsub('%s+$', '')
						shared.commitShowfileOp({op = 'createPalette', name = clean})
						modalHost:openAlert('success', `created & switched to '{clean}' palette`)
					end,
				})
			end,
		},
		{
			label = 'delete',
			danger = true,
			onClick = function()
				local pals = keybinds.getPalettes()
				local names = {}
				for n in pals do table.insert(names, n) end
				table.sort(names)
				if #names == 0 then
					modalHost:openAlert('delete what?', 'no palettes exist')
					return
				end
				modalHost:openGridPicker({
					title = 'delete palette',
					subtitle = 'choose a palette to delete',
					items = names,
					fillRows = 2,
					onSelect = function(picked)
						modalHost:openConfirm('are you sure?', `all keybinds inside '{picked}' will be deleted`, "i'm sure", function()
							shared.commitShowfileOp({op = 'deletePalette', name = picked})
						end)
					end,
				})
			end,
		},
	})
end

function keybinds.openViewKeybinds(modalHost)
	local palName = shared.showfile.activePalette
	local pal = keybinds.getPalettes()[palName] or {}

	local modal = modalHost:openCustom({
		title = 'keybinds',
		dimTitle = true,
		width = 900,
		height = 560,
	})

	local scroll = Instance.new('ScrollingFrame')
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = common.color.scroll
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.ZIndex = 4
	scroll.Parent = modal.body

	local list = Instance.new('UIListLayout')
	list.Padding = UDim.new(0, 14)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = scroll

	local lt = function(s)
		return (shared and shared.locale and shared.locale.t) and shared.locale.t(s) or s
	end

	local intro = Instance.new('TextLabel')
	intro.LayoutOrder = 0
	intro.Size = UDim2.new(1, -18, 0, 34)
	intro.BackgroundTransparency = 1
	intro.FontFace = common.font.regular
	intro.RichText = true
	intro.Text = lt(`keys and their bound actions that're in the '<b>{palName}</b>' palette:`)
	intro.TextColor3 = common.color.text
	intro.TextSize = 24
	intro.TextXAlignment = Enum.TextXAlignment.Left
	intro.ZIndex = 4
	intro.Parent = scroll

	local sortedKeys = {}
	for keyName in pal do
		table.insert(sortedKeys, keyName)
	end
	table.sort(sortedKeys, function(a, b)
		return formatKeyName(a):lower() < formatKeyName(b):lower()
	end)

	local count = 0
	for _, keyName in sortedKeys do
		local b = pal[keyName]
		count += 1
		local entry = Instance.new('Frame')
		entry.LayoutOrder = count
		entry.Size = UDim2.new(1, -18, 0, 62)
		entry.BackgroundTransparency = 1
		entry.ZIndex = 4
		entry.Parent = scroll

		local kLbl = Instance.new('TextLabel')
		kLbl.Size = UDim2.new(1, 0, 0, 30)
		kLbl.BackgroundTransparency = 1
		kLbl.FontFace = common.font.bold
		kLbl.Text = formatKeyName(keyName)
		kLbl.TextColor3 = common.color.white
		kLbl.TextSize = 26
		kLbl.TextXAlignment = Enum.TextXAlignment.Left
		kLbl.ZIndex = 4
		kLbl.Parent = entry

		local desc = Instance.new('TextLabel')
		desc.Position = UDim2.fromOffset(0, 30)
		desc.Size = UDim2.new(1, 0, 0, 28)
		desc.BackgroundTransparency = 1
		desc.FontFace = common.font.regular
		desc.RichText = true
		local modeTag = b.triggerMode and ` [{lt(b.triggerMode)}]` or ''
		desc.Text = `{lt(b.verb or 'use')} '<b>{b.targetLabel or b.target}</b>' {lt(b.category or 'action')}{modeTag}.`
		desc.TextColor3 = common.color.text
		desc.TextSize = 22
		desc.TextXAlignment = Enum.TextXAlignment.Left
		desc.ZIndex = 4
		desc.Parent = entry
	end

	if count == 0 then
		local noneLbl = Instance.new('TextLabel')
		noneLbl.LayoutOrder = 1
		noneLbl.Size = UDim2.new(1, -18, 0, 32)
		noneLbl.BackgroundTransparency = 1
		noneLbl.FontFace = common.font.bold
		noneLbl.Text = lt('none')
		noneLbl.TextColor3 = common.color.textDim
		noneLbl.TextSize = 24
		noneLbl.TextXAlignment = Enum.TextXAlignment.Left
		noneLbl.ZIndex = 4
		noneLbl.Parent = scroll
	end
end

function keybinds.openBindModal(modalHost, spec)
	local palName = shared.showfile and shared.showfile.activePalette
	if not palName then
		modalHost:openAlert("can't keybind this", "a keybind palette isn't selected")
		return
	end

	local pal = keybinds.getPalettes()[palName]
	local currentKey = nil
	local triggerMode = spec.triggerMode or 'default'
	for k, b in pal do
		if b.action == spec.action and b.target == spec.target and b.scope == spec.scope and b.tabName == spec.tabName then
			currentKey = k
			if b.triggerMode then
				triggerMode = b.triggerMode
			end
			break
		end
	end

	local supportsTriggerMode = (spec.action == 'effect')
	local waiting = false
	local captureConn = nil

	local modal = modalHost:openCustom({
		title = `bindable action of '{spec.targetLabel or spec.target}' {spec.category or 'action'}`,
		dimTitle = true,
		width = 880,
		height = supportsTriggerMode and 430 or 240,
		divider = false,
		actions = {
			{kind = 'close'},
			{
				kind = 'accept',
				onClick = function()
					local binds = {}
					if currentKey then
						binds[currentKey] = {
							action = spec.action,
							target = spec.target,
							targetLabel = spec.targetLabel or spec.target,
							category = spec.category,
							verb = spec.verb or 'use',
							scope = spec.scope,
							tabName = spec.tabName,
							triggerMode = (supportsTriggerMode and triggerMode ~= 'default') and triggerMode or nil,
						}
					end
					shared.commitShowfileOp({
						op = 'setKeybindsForTarget',
						palette = palName,
						match = {action = spec.action, target = spec.target, scope = spec.scope, tabName = spec.tabName},
						binds = binds,
					})
					modalHost:closeTop()
				end,
			},
		},
	})

	local row = Instance.new('TextButton')
	row.Position = UDim2.fromOffset(0, 12)
	row.Size = UDim2.new(1, 0, 0, 88)
	row.BackgroundColor3 = common.color.modal
	row.Text = ''
	row.AutoButtonColor = false
	row.ZIndex = 4
	row.Parent = modal.body
	makeCorner(row, 16)
	local rowStroke = makeStroke(row, common.color.strokeDim, 2.5)

	local lt = function(s)
		return (shared and shared.locale and shared.locale.t) and shared.locale.t(s) or s
	end

	local verbLbl = Instance.new('TextLabel')
	verbLbl.Position = UDim2.fromOffset(26, 0)
	verbLbl.Size = UDim2.fromOffset(240, 88)
	verbLbl.BackgroundTransparency = 1
	verbLbl.FontFace = common.font.regular
	verbLbl.Text = lt(spec.verb or 'use')
	verbLbl.TextColor3 = common.color.white
	verbLbl.TextSize = 28
	verbLbl.TextXAlignment = Enum.TextXAlignment.Left
	verbLbl.ZIndex = 5
	verbLbl.Parent = row

	local keyLbl = Instance.new('TextLabel')
	keyLbl.AnchorPoint = Vector2.new(1, 0)
	keyLbl.Position = UDim2.new(1, -86, 0, 0)
	keyLbl.Size = UDim2.fromOffset(380, 88)
	keyLbl.BackgroundTransparency = 1
	keyLbl.FontFace = common.font.bold
	keyLbl.TextSize = 28
	keyLbl.TextXAlignment = Enum.TextXAlignment.Right
	keyLbl.ZIndex = 5
	keyLbl.Parent = row

	local icon = Instance.new('ImageLabel')
	icon.AnchorPoint = Vector2.new(1, 0.5)
	icon.Position = UDim2.new(1, -24, 0.5, 0)
	icon.Size = UDim2.fromOffset(42, 42)
	icon.BackgroundTransparency = 1
	icon.Image = common.icons.keybinds
	icon.ScaleType = Enum.ScaleType.Fit
	icon.ZIndex = 5
	icon.Parent = row

	if supportsTriggerMode then
		local modeHeader = Instance.new('TextLabel')
		modeHeader.Position = UDim2.fromOffset(4, 108)
		modeHeader.Size = UDim2.new(1, -8, 0, 28)
		modeHeader.BackgroundTransparency = 1
		modeHeader.FontFace = common.font.bold
		modeHeader.Text = lt('effect keybind mode')
		modeHeader.TextColor3 = common.color.textDim
		modeHeader.TextSize = 20
		modeHeader.TextXAlignment = Enum.TextXAlignment.Left
		modeHeader.ZIndex = 5
		modeHeader.Parent = modal.body

		local modeGrid = Instance.new('Frame')
		modeGrid.Position = UDim2.fromOffset(0, 142)
		modeGrid.Size = UDim2.new(1, 0, 0, 142)
		modeGrid.BackgroundTransparency = 1
		modeGrid.ZIndex = 4
		modeGrid.Parent = modal.body

		local mg = Instance.new('UIGridLayout')
		mg.CellSize = UDim2.fromOffset(198, 64)
		mg.CellPadding = UDim2.fromOffset(10, 10)
		mg.SortOrder = Enum.SortOrder.LayoutOrder
		mg.Parent = modeGrid

		local modeSpecs = {
			{id = 'default', title = 'default', sub = 'follow effect'},
			{id = 'toggle', title = 'toggle', sub = 'on / off'},
			{id = 'hold', title = 'hold', sub = 'while pressed'},
			{id = 'fade', title = 'fade', sub = 'smooth in / out'},
			{id = 'flash', title = 'flash', sub = 'instant hold'},
			{id = 'on', title = 'on', sub = 'start only'},
			{id = 'off', title = 'off', sub = 'stop only'},
			{id = 'restart', title = 'restart', sub = 're-trigger'},
		}
		local modeCards = {}
		local function refreshModeCards()
			for _, mc in modeCards do
				local on = (triggerMode == mc.id)
				mc.btn.BackgroundColor3 = on and common.color.white or common.color.tile
				mc.tLbl.TextColor3 = on and common.color.black or common.color.white
				mc.sLbl.TextColor3 = on and Color3.fromRGB(45, 45, 45) or common.color.textDim
			end
		end

		for i, ms in modeSpecs do
			local mb = Instance.new('TextButton')
			mb.LayoutOrder = i
			mb.BackgroundColor3 = common.color.tile
			mb.AutoButtonColor = false
			mb.Text = ''
			mb.ZIndex = 5
			mb.Parent = modeGrid
			makeCorner(mb, 12)

			local tLbl = Instance.new('TextLabel')
			tLbl.Position = UDim2.fromOffset(10, 8)
			tLbl.Size = UDim2.new(1, -20, 0, 24)
			tLbl.BackgroundTransparency = 1
			tLbl.FontFace = common.font.bold
			tLbl.Text = lt(ms.title)
			tLbl.TextColor3 = common.color.white
			tLbl.TextSize = 19
			tLbl.ZIndex = 6
			tLbl.Parent = mb

			local sLbl = Instance.new('TextLabel')
			sLbl.Position = UDim2.fromOffset(10, 34)
			sLbl.Size = UDim2.new(1, -20, 0, 20)
			sLbl.BackgroundTransparency = 1
			sLbl.FontFace = common.font.regular
			sLbl.Text = lt(ms.sub)
			sLbl.TextColor3 = common.color.textDim
			sLbl.TextSize = 14
			sLbl.ZIndex = 6
			sLbl.Parent = mb

			table.insert(modeCards, {id = ms.id, btn = mb, tLbl = tLbl, sLbl = sLbl})
			mb.MouseButton1Click:Connect(function()
				triggerMode = ms.id
				refreshModeCards()
			end)
		end
		refreshModeCards()
	end

	local warnLbl = Instance.new('TextLabel')
	warnLbl.Position = UDim2.fromOffset(0, supportsTriggerMode and 292 or 102)
	warnLbl.Size = UDim2.new(1, 0, 0, 34)
	warnLbl.BackgroundTransparency = 1
	warnLbl.FontFace = common.font.regular
	warnLbl.Text = ''
	warnLbl.TextColor3 = warnColor
	warnLbl.TextSize = 21
	warnLbl.TextXAlignment = Enum.TextXAlignment.Left
	warnLbl.TextTruncate = Enum.TextTruncate.AtEnd
	warnLbl.ZIndex = 5
	warnLbl.Parent = modal.body

	local function refreshRow()
		if waiting then
			rowStroke.Color = common.color.white
			keyLbl.Text = lt('waiting for input...')
			keyLbl.TextColor3 = common.color.textDim
			icon.ImageColor3 = common.color.textMuted
		elseif currentKey then
			rowStroke.Color = common.color.strokeDim
			keyLbl.Text = formatKeyName(currentKey)
			keyLbl.TextColor3 = common.color.white
			icon.ImageColor3 = common.color.white
		else
			rowStroke.Color = common.color.strokeDim
			keyLbl.Text = lt('unassigned')
			keyLbl.TextColor3 = common.color.textDim
			icon.ImageColor3 = common.color.textMuted
		end
		local conflict = nil
		if currentKey then
			conflict = findConflict(pal, currentKey, spec)
		end
		if conflict then
			warnLbl.Text = localeTf("'%s' is also assigned to '%s'.", formatKeyName(currentKey), describeBinding(conflict))
		else
			warnLbl.Text = ''
		end
	end

	row.MouseButton1Click:Connect(function()
		if waiting then
			waiting = false
			keybinds._capturing = false
			if captureConn then captureConn:Disconnect(); captureConn = nil end
			refreshRow()
			return
		end
		waiting = true
		keybinds._capturing = true
		refreshRow()
		captureConn = userInput.InputBegan:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.Keyboard then
				if inp.KeyCode == Enum.KeyCode.Backspace or inp.KeyCode == Enum.KeyCode.Escape then
					currentKey = nil
				else
					currentKey = inp.KeyCode.Name
				end
				waiting = false
				keybinds._capturing = false
				if captureConn then captureConn:Disconnect(); captureConn = nil end
				refreshRow()
			end
		end)
	end)

	modal.cleanup = function()
		keybinds._capturing = false
		if captureConn then captureConn:Disconnect(); captureConn = nil end
	end

	refreshRow()
end

function keybinds.openFaderBindModal(modalHost, spec)
	local palName = shared.showfile and shared.showfile.activePalette
	if not palName then
		modalHost:openAlert("can't keybind this", "a keybind palette isn't selected")
		return
	end

	local pal = keybinds.getPalettes()[palName]

	local draft = {
		mode = 'raise',
		step = 10,
		raise = {keys = {}, action = 'faderUp'},
		lower = {keys = {}, action = 'faderDown'},
		flip = {keys = {}, action = 'faderSet', setTo = 'max', lockValue = nil},
	}
	for k, b in pal do
		if type(b) == 'table' and (b.action == 'faderUp' or b.action == 'faderDown' or b.action == 'faderSet') and b.target == spec.target then
			local stepN = tonumber(b.step)
			if stepN then draft.step = stepN end
			if b.action == 'faderUp' then
				table.insert(draft.raise.keys, k)
			elseif b.action == 'faderDown' then
				table.insert(draft.lower.keys, k)
			else
				table.insert(draft.flip.keys, k)
				draft.flip.setTo = b.setTo == 'min' and 'min' or b.setTo == 'lock' and 'lock' or 'max'
				draft.flip.lockValue = tonumber(b.lockValue)
			end
		end
	end
	for _, m in {draft.raise, draft.lower, draft.flip} do
		table.sort(m.keys)
	end

	local modeLists = {raise = draft.raise, lower = draft.lower, flip = draft.flip}

	local function takeKey(keyName, keepMode)
		for _, m in modeLists do
			if m ~= keepMode then
				local idx = table.find(m.keys, keyName)
				if idx then table.remove(m.keys, idx) end
			end
		end
	end

	local function keyListText(keys)
		local out = {}
		for _, k in keys do
			table.insert(out, formatKeyName(k))
		end
		return table.concat(out, ', ')
	end

	local waiting = false
	local captureConn = nil
	local modalRef = nil
	local lastConflict = nil

	local lt = function(s)
		return (shared and shared.locale and shared.locale.t) and shared.locale.t(s) or s
	end

	local function makeCard(parent, x, y, w, h, title, valueText, selected, onClick)
		local card = Instance.new('TextButton')
		card.Position = UDim2.fromOffset(x, y)
		card.Size = UDim2.fromOffset(w, h)
		card.BackgroundColor3 = selected and common.color.cardSetBot or common.color.cardBot
		card.Text = ''
		card.AutoButtonColor = false
		card.ClipsDescendants = true
		card.ZIndex = 4
		card.Parent = parent
		makeCorner(card, 12)
		local top = Instance.new('Frame')
		top.Size = UDim2.new(1, 0, 0.5, 0)
		top.BackgroundColor3 = selected and common.color.cardSetTop or common.color.cardTop
		top.BorderSizePixel = 0
		top.ZIndex = 4
		top.Parent = card
		local t = Instance.new('TextLabel')
		t.Position = UDim2.fromOffset(12, 0)
		t.Size = UDim2.new(1, -24, 1, 0)
		t.BackgroundTransparency = 1
		t.FontFace = common.font.regular
		t.Text = lt(title)
		t.TextColor3 = common.color.white
		t.TextSize = 19
		t.TextXAlignment = Enum.TextXAlignment.Left
		t.ZIndex = 5
		t.Parent = top
		local v = Instance.new('TextLabel')
		v.Position = UDim2.new(0, 12, 1, 0)
		v.AnchorPoint = Vector2.new(0, 1)
		v.Size = UDim2.new(1, -24, 0.5, 0)
		v.BackgroundTransparency = 1
		v.FontFace = common.font.bold
		v.Text = lt(valueText)
		v.TextColor3 = selected and common.color.white or common.color.textDim
		v.TextSize = 19
		v.TextXAlignment = Enum.TextXAlignment.Left
		v.TextTruncate = Enum.TextTruncate.AtEnd
		v.ZIndex = 5
		v.Parent = card
		card.MouseButton1Click:Connect(function()
			if onClick then onClick()
			elseif modalRef and modalRef.rerender then modalRef.rerender() end
		end)
		return card
	end

	local function openSelf()
		local isFlip = draft.mode == 'flip'
		local hasLockRow = isFlip and draft.flip.setTo == 'lock'
		local modal = modalHost:openCustom({
			title = `fader keybinds for '{spec.targetLabel or spec.target}'`,
			dimTitle = true,
			width = 900,
			height = isFlip and (hasLockRow and 588 or 560) or 414,
			divider = false,
			actions = {
				{kind = 'close'},
				{
					kind = 'accept',
					onClick = function()
						local binds = {}
						for _, m in modeLists do
							local verb = m.action == 'faderUp' and 'raise' or m.action == 'faderDown' and 'lower' or 'flip'
							for _, k in m.keys do
								binds[k] = {
									action = m.action,
									target = spec.target,
									targetLabel = spec.targetLabel or spec.target,
									category = 'fader',
									verb = verb,
									step = draft.step,
									setTo = (m == draft.flip) and draft.flip.setTo or nil,
									lockValue = (m == draft.flip and draft.flip.setTo == 'lock') and draft.flip.lockValue or nil,
								}
							end
						end
						shared.commitShowfileOp({
							op = 'setKeybindsForTarget',
							palette = palName,
							clearActions = {'faderUp', 'faderDown', 'faderSet'},
							target = spec.target,
							binds = binds,
						})
						modalHost:closeTop()
					end,
				},
			},
			onClose = function()
				if captureConn then captureConn:Disconnect(); captureConn = nil end
				keybinds._capturing = false
				waiting = false
			end,
		})
		modalRef = modal
		modal.rerender = function()
			modalHost:closeTop()
			task.defer(openSelf)
		end

		local modeCards = {{name = 'raise', hint = 'keys raise value'}, {name = 'lower', hint = 'keys lower value'}, {name = 'flip', hint = 'keys flip, double press'}}
		for i, m in modeCards do
			local cnt = #draft[m.name].keys
			local valueText = cnt > 0 and `{m.hint} ({cnt})` or m.hint
			makeCard(modal.body, (i - 1) * 280, 12, 266, 84, m.name, valueText, draft.mode == m.name, function()
				draft.mode = m.name
				modal.rerender()
			end)
		end

		makeCard(modal.body, 0, 108, 838, 62, 'step per press', tostring(draft.step), false, function()
			modalHost:openTextInput({
				title = 'fader keybind step',
				subtitle = 'how much one press moves the value (any positive number)',
				initial = tostring(draft.step),
				validate = function(txt)
					local n = tonumber(txt)
					if not n or n <= 0 then return false, 'invalid step', 'input a positive number' end
					return true
				end,
				onAccept = function(txt)
					draft.step = tonumber(txt) or 10
					modal.rerender()
				end,
			})
		end)

		if isFlip then

			local targets = {{name = 'max', hint = 'double press jumps to max'}, {name = 'min', hint = 'double press jumps to min'}, {name = 'lock', hint = 'double press jumps to a value'}}
			for i, m in targets do
				makeCard(modal.body, (i - 1) * 280, 182, 266, 84, m.name, m.hint, draft.flip.setTo == m.name, function()
					draft.flip.setTo = m.name
					modal.rerender()
				end)
			end
			if hasLockRow then
				makeCard(modal.body, 0, 272, 838, 62, 'lock value', draft.flip.lockValue ~= nil and tostring(draft.flip.lockValue) or 'none', false, function()
					modalHost:openTextInput({
						title = 'fader lock value',
						subtitle = 'the exact value a double press jumps to (clamped to the fader range)',
						initial = draft.flip.lockValue ~= nil and tostring(draft.flip.lockValue) or '',
						validate = function(txt)
							if not tonumber(txt) then return false, 'invalid value', 'input a number' end
							return true
						end,
						onAccept = function(txt)
							draft.flip.lockValue = tonumber(txt)
							modal.rerender()
						end,
					})
				end)
			end
		end

		local keyY = isFlip and (hasLockRow and 346 or 276) or 182
		local row = Instance.new('TextButton')
		row.Position = UDim2.fromOffset(0, keyY)
		row.Size = UDim2.new(1, 0, 0, 88)
		row.BackgroundColor3 = common.color.modal
		row.Text = ''
		row.AutoButtonColor = false
		row.ZIndex = 4
		row.Parent = modal.body
		makeCorner(row, 16)
		local rowStroke = makeStroke(row, common.color.strokeDim, 2.5)

		local verbLbl = Instance.new('TextLabel')
		verbLbl.Position = UDim2.fromOffset(26, 0)
		verbLbl.Size = UDim2.fromOffset(240, 88)
		verbLbl.BackgroundTransparency = 1
		verbLbl.FontFace = common.font.regular
		verbLbl.Text = lt(draft.mode)
		verbLbl.TextColor3 = common.color.white
		verbLbl.TextSize = 28
		verbLbl.TextXAlignment = Enum.TextXAlignment.Left
		verbLbl.ZIndex = 5
		verbLbl.Parent = row

		local keyLbl = Instance.new('TextLabel')
		keyLbl.AnchorPoint = Vector2.new(1, 0)
		keyLbl.Position = UDim2.new(1, -86, 0, 0)
		keyLbl.Size = UDim2.fromOffset(380, 88)
		keyLbl.BackgroundTransparency = 1
		keyLbl.FontFace = common.font.bold
		keyLbl.TextSize = 28
		keyLbl.TextXAlignment = Enum.TextXAlignment.Right
		keyLbl.TextTruncate = Enum.TextTruncate.AtEnd
		keyLbl.ZIndex = 5
		keyLbl.Parent = row

		local icon = Instance.new('ImageLabel')
		icon.AnchorPoint = Vector2.new(1, 0.5)
		icon.Position = UDim2.new(1, -24, 0.5, 0)
		icon.Size = UDim2.fromOffset(42, 42)
		icon.BackgroundTransparency = 1
		icon.Image = common.icons.keybinds
		icon.ScaleType = Enum.ScaleType.Fit
		icon.ZIndex = 5
		icon.Parent = row

		local noteLbl = Instance.new('TextLabel')
		noteLbl.Position = UDim2.fromOffset(0, keyY + 92)
		noteLbl.Size = UDim2.new(1, 0, 0, 30)
		noteLbl.BackgroundTransparency = 1
		noteLbl.FontFace = common.font.regular
		noteLbl.Text = ''
		noteLbl.TextColor3 = common.color.textDim
		noteLbl.TextSize = 20
		noteLbl.TextXAlignment = Enum.TextXAlignment.Left
		noteLbl.TextTruncate = Enum.TextTruncate.AtEnd
		noteLbl.ZIndex = 5
		noteLbl.Parent = modal.body

		local function refreshNote()
			if lastConflict then
				noteLbl.TextColor3 = warnColor
				noteLbl.Text = localeTf("'%s' is also assigned to '%s'.", formatKeyName(lastConflict.key), describeBinding(lastConflict.binding))
			else
				noteLbl.TextColor3 = common.color.textDim
				noteLbl.Text = localeTf('click the row to listen · pressed keys add up · backspace removes the last · esc stops')
			end
		end

		local function refreshRow()
			local keys = draft[draft.mode].keys
			local listText = keyListText(keys)
			if waiting then
				rowStroke.Color = common.color.white
				keyLbl.Text = #keys > 0 and `{lt('listening...')} {listText}` or lt('listening...')
				keyLbl.TextColor3 = common.color.textDim
				icon.ImageColor3 = common.color.textMuted
			elseif #keys > 0 then
				rowStroke.Color = common.color.strokeDim
				keyLbl.Text = listText
				keyLbl.TextColor3 = common.color.white
				icon.ImageColor3 = common.color.white
			else
				rowStroke.Color = common.color.strokeDim
				keyLbl.Text = lt('unassigned')
				keyLbl.TextColor3 = common.color.textDim
				icon.ImageColor3 = common.color.textMuted
			end
			refreshNote()
		end

		row.MouseButton1Click:Connect(function()
			if waiting then
				waiting = false
				keybinds._capturing = false
				if captureConn then captureConn:Disconnect(); captureConn = nil end
				refreshRow()
				return
			end
			waiting = true
			keybinds._capturing = true
			lastConflict = nil
			refreshRow()
			captureConn = userInput.InputBegan:Connect(function(inp)
				if inp.UserInputType ~= Enum.UserInputType.Keyboard then return end
				if inp.KeyCode == Enum.KeyCode.Escape then

					waiting = false
					keybinds._capturing = false
					if captureConn then captureConn:Disconnect(); captureConn = nil end
					refreshRow()
				elseif inp.KeyCode == Enum.KeyCode.Backspace then

					local keys = draft[draft.mode].keys
					if #keys > 0 then
						table.remove(keys)
					end
					lastConflict = nil
					refreshRow()
				else
					local keyName = inp.KeyCode.Name
					local keys = draft[draft.mode].keys
					if not table.find(keys, keyName) then

						takeKey(keyName, draft[draft.mode])
						table.insert(keys, keyName)
						table.sort(keys)
						local b = pal[keyName]
						local isOwnFader = type(b) == 'table' and b.target == spec.target and (b.action == 'faderUp' or b.action == 'faderDown' or b.action == 'faderSet')
						if type(b) == 'table' and not isOwnFader then
							lastConflict = {key = keyName, binding = b}
						else
							lastConflict = nil
						end
					else
						lastConflict = nil
					end
					refreshRow()
				end
			end)
		end)

		modal.cleanup = function()
			keybinds._capturing = false
			waiting = false
			if captureConn then captureConn:Disconnect(); captureConn = nil end
		end

		refreshRow()
	end

	openSelf()
end

return keybinds
