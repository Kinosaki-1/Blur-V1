--[[
  powers the Extras/About hub, Theme & Wallpaper picker, custom animated GIF builder,
  local optic toggles (raycast, beam width, spot wash), and Per-Display Config controls
]]
local userInput = game:GetService('UserInputService')
local runService = game:GetService('RunService')

local addonsUi = {}

local shared = nil
local common = nil
local fixtureEngine = nil
local catalog = nil

local function lt(s)
	if type(s) ~= 'string' then return s end
	if shared and shared.locale and shared.locale.t then
		return shared.locale.t(s)
	end
	return s
end

local spotWashConns = {}
local spotWashLights = {}

function addonsUi.init(sharedMod, commonMod, fixMod, catMod)
	shared = sharedMod
	common = commonMod
	fixtureEngine = fixMod
	catalog = catMod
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
	s.Thickness = thick or 2
	s.Transparency = trans or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	s.Parent = p
	return s
end

local function tc(s)
	if common and common.theme and common.theme.titleCase then
		return common.theme.titleCase(s)
	end
	return s
end

function addonsUi.setSpotWashEnabled(enabled)
	shared.laserState.spotWash = enabled == true
	for _, c in spotWashConns do c:Disconnect() end
	table.clear(spotWashConns)
	for _, lt in spotWashLights do
		if lt and lt.Parent then lt:Destroy() end
	end
	table.clear(spotWashLights)

	if not shared.laserState.spotWash then return end
	local fx = shared.kitFolder and (shared.kitFolder:FindFirstChild('Rig') or shared.kitFolder:FindFirstChild('fixtures'))
	local laserFolder = fx and fx:FindFirstChild('main') and fx.main:FindFirstChild('laser')
	if not laserFolder then return end

	for _, model in laserFolder:GetChildren() do
		local pixels = model:FindFirstChild('use') and model.use:FindFirstChild('pixels')
		local l2 = pixels and pixels:FindFirstChild('2')
		local px1 = l2 and l2:FindFirstChild('1')
		local px12 = l2 and l2:FindFirstChild('12')
		local px6 = l2 and l2:FindFirstChild('6')
		local bm1 = px1 and (px1:IsA('Beam') and px1 or px1:FindFirstChildOfClass('Beam'))
		local bm2 = px12 and (px12:IsA('Beam') and px12 or px12:FindFirstChildOfClass('Beam'))
		local hostPart = nil
		if px6 then
			if px6:IsA('BasePart') then
				hostPart = px6
			elseif px6:IsA('Beam') and px6.Attachment0 and px6.Attachment0.Parent and px6.Attachment0.Parent:IsA('BasePart') then
				hostPart = px6.Attachment0.Parent
			end
		end
		if not hostPart and bm1 and bm1.Attachment0 and bm1.Attachment0.Parent and bm1.Attachment0.Parent:IsA('BasePart') then
			hostPart = bm1.Attachment0.Parent
		end
		if bm1 and bm2 and hostPart then
			local sl = Instance.new('SpotLight')
			sl.Name = 'BlurLaserWash'
			sl.Brightness = 2
			sl.Range = 55
			sl.Angle = 70
			sl.Face = Enum.NormalId.Top
			sl.Parent = hostPart
			table.insert(spotWashLights, sl)

			local function syncWash()
				if bm1.Parent and bm2.Parent then
					local c1 = bm1.Color.Keypoints[1].Value
					local c2 = bm2.Color.Keypoints[1].Value
					sl.Color = Color3.new((c1.R + c2.R) * 0.5, (c1.G + c2.G) * 0.5, (c1.B + c2.B) * 0.5)
					local avgT = (bm1.Transparency.Keypoints[1].Value + bm2.Transparency.Keypoints[1].Value) * 0.5
					sl.Enabled = (bm1.Enabled or bm2.Enabled) and avgT < 0.95
				end
			end
			syncWash()
			table.insert(spotWashConns, runService.Heartbeat:Connect(syncWash))
		end
	end
end

function addonsUi.getActiveHoistTargetIds()
	local ids = {}
	local seen = {}
	if fixtureEngine and shared and #(shared.selections or {}) > 0 then
		for _, u in fixtureEngine.resolveSelections(shared.selections, false) do
			if u.hoistId and not seen[u.hoistId] then
				seen[u.hoistId] = true
				table.insert(ids, u.hoistId)
			end
		end
	end
	return ids
end

function addonsUi.findDisplayGroups()
	local found = {}
	if not shared or not shared.showfile then return found end
	local allDisplays = fixtureEngine and fixtureEngine.getUnits('display', 'main') or {}
	shared.iterAllWindows(function(win)
		if win.kind == 'group' and win.slots then
			for sk, slot in win.slots do
				if type(slot) == 'table' and type(slot.selections) == 'table' then
					local hasDisp = false
					local names = {}
					local seenName = {}
					local allFlag = false
					for _, sel in slot.selections do
						if type(sel.fixture) == 'string' and sel.fixture:lower() == 'display' then
							hasDisp = true
							if sel.all or not sel.indices then
								allFlag = true
								for _, u in allDisplays do
									local mName = u.model and u.model.Name
									if mName and not seenName[mName] then
										seenName[mName] = true
										table.insert(names, mName)
									end
								end
							else
								for _, idx in sel.indices do
									local u = allDisplays[tonumber(idx) or idx]
									local mName = u and u.model and u.model.Name
									if mName and not seenName[mName] then
										seenName[mName] = true
										table.insert(names, mName)
									end
								end
							end
						end
					end
					if hasDisp then
						table.insert(found, {
							name = slot.name or sk,
							winName = win.name or 'groups',
							all = allFlag,
							names = names,
							count = #names,
							selections = slot.selections,
						})
					end
				end
			end
		end
	end)
	table.sort(found, function(a, b) return a.name:lower() < b.name:lower() end)
	return found
end

function addonsUi.openAddonsModal(modalHost, initialTab, onThemeApplied)
	local activeTab = initialTab or 'lasers'
	if activeTab ~= 'lasers' and activeTab ~= 'themes' and activeTab ~= 'protools' then
		activeTab = 'lasers'
	end

	local function openSelf(noAnim)
		local modal = modalHost:openCustom({
			title = 'other',
			subtitle = 'integrated stage plugins & visual utilities',
			width = 1220,
			height = 800,
			noAnim = noAnim == true,
			helpKey = (activeTab == 'themes') and 'canvas' or 'lasers',
			actions = {{kind = 'close'}},
		})

		local body = modal.body
		local conns = {}
		local dragStops = {}
		local isReopeningAddons = false
		local lastOpenedAt = os.clock()
		local function clearAddonsConns()
			for _, stopFn in dragStops do
				if type(stopFn) == 'function' then pcall(stopFn) end
			end
			table.clear(dragStops)
			for _, c in conns do
				if type(c) == 'function' then
					c()
				elseif typeof(c) == 'RBXScriptConnection' or (type(c) == 'table' and c.Disconnect) then
					c:Disconnect()
				end
			end
			table.clear(conns)
		end
		local function reopen()
			if isReopeningAddons then return end
			isReopeningAddons = true
			clearAddonsConns()
			modalHost:closeTop(true)
			openSelf(true)
		end

		table.insert(conns, shared.on('addonsChanged', function(sys)
			if isReopeningAddons then return end
			if (os.clock() - lastOpenedAt) < 0.15 then return end
			if sys == 'laser' and activeTab == 'lasers' then
				if modalHost.stack[#modalHost.stack] == modal then
					reopen()
				end
			end
		end))

		local tabs = {
			{id = 'lasers', label = 'lasers'},
			{id = 'themes', label = 'ui themes'},
			{id = 'protools', label = 'pro tools'},
		}
		local tabW = 382
		local tabGap = 11
		for i, t in tabs do
			local tb = Instance.new('TextButton')
			tb.Position = UDim2.fromOffset((i - 1) * (tabW + tabGap), 0)
			tb.Size = UDim2.fromOffset(tabW, 48)
			tb.BackgroundColor3 = (activeTab == t.id) and common.color.white or common.color.tile
			tb.AutoButtonColor = false
			tb.FontFace = common.font.semiBold
			tb.Text = tc(lt(t.label))
			tb.TextColor3 = (activeTab == t.id) and common.color.black or common.color.textDim
			tb.TextSize = 19
			tb.TextTruncate = Enum.TextTruncate.AtEnd
			tb.ZIndex = 6
			tb.Parent = body
			makeCorner(tb, 16)
			if activeTab ~= t.id then
				makeStroke(tb, common.color.stroke, 2, 0.15)
			end
			tb.MouseButton1Click:Connect(function()
				activeTab = t.id
				reopen()
			end)
		end

		local pane = Instance.new('Frame')
		pane.Position = UDim2.fromOffset(0, 60)
		pane.Size = UDim2.new(1, 0, 1, -60)
		pane.BackgroundColor3 = common.color.modal
		pane.BorderSizePixel = 0
		pane.ZIndex = 5
		pane.Parent = body
		makeCorner(pane, 20)
		makeStroke(pane, common.color.stroke, 2.5, 0.1)

		if activeTab == 'protools' then
			local pad = Instance.new('UIPadding')
			pad.PaddingTop = UDim.new(0, 18); pad.PaddingLeft = UDim.new(0, 18); pad.PaddingRight = UDim.new(0, 18)
			pad.Parent = pane

			local pt = shared.proTools
			local cards = {
				{
					title = 'Quick Search / Command Palette',
					sub = 'Search & trigger any slot, tab, or utility (also F2, ~, or Top Bar Tools)',
					btn = 'Open Search',
					run = function()
						if pt and pt.openCommandPalette then
							modalHost:closeTop(true)
							pt.openCommandPalette(modalHost, nil)
						end
					end,
				},
				{
					title = 'Show Mode / Layout Lock',
					sub = 'Lock window dragging, resizing, and deletion during live shows',
					btn = shared.showModeLocked and 'LOCKED (Click to Unlock)' or 'UNLOCKED (Click to Lock)',
					active = shared.showModeLocked == true,
					run = function()
						shared.showModeLocked = not (shared.showModeLocked == true)
						shared.emit('showModeChanged', shared.showModeLocked)
						reopen()
					end,
				},
				{
					title = 'Fixture Patch Sheet',
					sub = 'Identify / blink patched fixtures and invert mirrored Pan or Tilt',
					btn = 'Open Patch Sheet',
					run = function()
						if pt and pt.openPatchSheet then
							modalHost:closeTop(true)
							pt.openPatchSheet(modalHost)
						end
					end,
				},
				{
					title = 'Auto-Build Starter Show',
					sub = 'Instantly build a ready-to-busk page from all patched Rig.main fixtures',
					btn = 'Build Starter Show',
					run = function()
						if pt and pt.autoBuildStarterShow then
							modalHost:closeTop(true)
							pt.autoBuildStarterShow(modalHost)
						end
					end,
				},
				{
					title = 'Atmosphere & Mood Presets',
					sub = 'One-click venue haze, fog, and clock presets (Warehouse, Club, Arena, Sunset)',
					btn = 'Open Presets',
					run = function()
						if pt and pt.openAtmosphereModal then
							modalHost:closeTop(true)
							pt.openAtmosphereModal(modalHost)
						end
					end,
				},
				{
					title = 'Live FPS & Rig Perf Monitor',
					sub = 'Show live FPS, patched unit count, and active effects pill on the board',
					btn = shared.perfHudVisible and 'HUD: ON (Click to Hide)' or 'HUD: OFF (Click to Show)',
					active = shared.perfHudVisible == true,
					run = function()
						shared.perfHudVisible = not (shared.perfHudVisible == true)
						reopen()
					end,
				},
				{
					title = 'AI Show Builder [STUDIO ONLY]',
					sub = 'Pre-show Studio-only builder: generate effects & macros from plain English into your showfile',
					btn = 'Open Studio AI Builder',
					run = function()
						if pt and pt.openStudioAiBuilder then
							modalHost:closeTop(true)
							pt.openStudioAiBuilder(modalHost)
						end
					end,
				},
			}

			local grid = Instance.new('ScrollingFrame')
			grid.Size = UDim2.fromScale(1, 1)
			grid.BackgroundTransparency = 1
			grid.BorderSizePixel = 0
			grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
			grid.CanvasSize = UDim2.fromOffset(0, 0)
			grid.ScrollBarThickness = 5
			grid.ZIndex = 6
			grid.Parent = pane

			local colW = 550
			local cardH = 128
			local gapX, gapY = 14, 14
			for idx, c in ipairs(cards) do
				local col = (idx - 1) % 2
				local row = math.floor((idx - 1) / 2)
				local card = Instance.new('Frame')
				card.Position = UDim2.fromOffset(col * (colW + gapX), row * (cardH + gapY))
				card.Size = UDim2.fromOffset(colW, cardH)
				card.BackgroundColor3 = common.color.tile
				card.BorderSizePixel = 0
				card.ZIndex = 6
				card.Parent = grid
				makeCorner(card, 16)
				makeStroke(card, c.active and common.color.white or common.color.stroke, 1.5, c.active and 0 or 0.25)

				local tl = Instance.new('TextLabel')
				tl.Position = UDim2.fromOffset(18, 14)
				tl.Size = UDim2.new(1, -36, 0, 26)
				tl.BackgroundTransparency = 1
				tl.FontFace = common.font.bold
				tl.Text = c.title
				tl.TextColor3 = common.color.white
				tl.TextSize = 19
				tl.TextXAlignment = Enum.TextXAlignment.Left
				tl.ZIndex = 7
				tl.Parent = card

				local sl = Instance.new('TextLabel')
				sl.Position = UDim2.fromOffset(18, 42)
				sl.Size = UDim2.new(1, -36, 0, 38)
				sl.BackgroundTransparency = 1
				sl.FontFace = common.font.regular
				sl.Text = c.sub
				sl.TextColor3 = common.color.textDim
				sl.TextSize = 14
				sl.TextWrapped = true
				sl.TextXAlignment = Enum.TextXAlignment.Left
				sl.TextYAlignment = Enum.TextYAlignment.Top
				sl.ZIndex = 7
				sl.Parent = card

				local ab = Instance.new('TextButton')
				ab.AnchorPoint = Vector2.new(0, 1)
				ab.Position = UDim2.new(0, 18, 1, -14)
				ab.Size = UDim2.fromOffset(250, 38)
				ab.BackgroundColor3 = c.active and common.color.white or common.color.bar
				ab.AutoButtonColor = false
				ab.FontFace = common.font.bold
				ab.Text = c.btn
				ab.TextColor3 = c.active and common.color.black or common.color.white
				ab.TextSize = 14
				ab.ZIndex = 7
				ab.Parent = card
				makeCorner(ab, 10)
				makeStroke(ab, common.color.stroke, 1.2, 0.25)
				ab.MouseButton1Click:Connect(c.run)
			end
		elseif activeTab == 'lasers' then
			local pad = Instance.new('UIPadding')
			pad.PaddingTop = UDim.new(0, 18); pad.PaddingLeft = UDim.new(0, 18); pad.PaddingRight = UDim.new(0, 18)
			pad.Parent = pane

			local ls = shared.laserState
			local function makeSectionLbl(y, txt)
				local l = Instance.new('TextLabel')
				l.Position = UDim2.fromOffset(0, y)
				l.Size = UDim2.fromOffset(500, 28)
				l.BackgroundTransparency = 1
				l.FontFace = common.font.bold
				l.Text = lt(txt)
				l.TextColor3 = common.color.textDim
				l.TextSize = 18
				l.TextXAlignment = Enum.TextXAlignment.Left
				l.ZIndex = 6
				l.Parent = pane
			end

			makeSectionLbl(0, 'beam width presets')
			local widths = {{label = 'thin', w = 0.03}, {label = 'medium', w = 0.5}, {label = 'wide', w = 0.99}}
			for wi, item in widths do
				local on = ls.width and math.abs(ls.width - item.w) < 0.02
				local wb = Instance.new('TextButton')
				wb.Position = UDim2.fromOffset((wi - 1) * 210, 34)
				wb.Size = UDim2.fromOffset(198, 56)
				wb.BackgroundColor3 = on and common.color.white or common.color.tile
				wb.AutoButtonColor = false
				wb.FontFace = common.font.bold
				wb.Text = lt(item.label)
				wb.TextColor3 = on and common.color.black or common.color.white
				wb.TextSize = 20
				wb.ZIndex = 6
				wb.Parent = pane
				makeCorner(wb, 12)
				wb.MouseButton1Click:Connect(function()
					ls.width = item.w
					shared.sendAction('addon', {system = 'laser', op = 'setWidth', width = item.w})
					reopen()
				end)
			end

			makeSectionLbl(112, 'beam modes & optical wash')
			local toggles = {
				{label = `{lt('face camera')}: {lt(ls.faceCamera and 'on' or 'off')}`, on = ls.faceCamera, onClick = function()
					ls.faceCamera = not ls.faceCamera
					shared.sendAction('addon', {system = 'laser', op = 'setFaceCamera', value = ls.faceCamera})
					reopen()
				end},
				{label = `{lt('flicker')}: {lt(ls.flicker and 'on' or 'off')}`, on = ls.flicker, onClick = function()
					ls.flicker = not ls.flicker
					shared.sendAction('addon', {system = 'laser', op = 'setFlicker', value = ls.flicker})
					reopen()
				end},
				{label = `{lt('spot wash')}: {lt(ls.spotWash and 'on' or 'off')}`, on = ls.spotWash, onClick = function()
					addonsUi.setSpotWashEnabled(not ls.spotWash)
					reopen()
				end},
			}
			for ti, tg in toggles do
				local tb = Instance.new('TextButton')
				tb.Position = UDim2.fromOffset((ti - 1) * 270, 146)
				tb.Size = UDim2.fromOffset(256, 56)
				tb.BackgroundColor3 = tg.on and common.color.cardSetBot or common.color.tile
				tb.AutoButtonColor = false
				tb.FontFace = common.font.bold
				tb.Text = tg.label
				tb.TextColor3 = common.color.white
				tb.TextSize = 18
				tb.ZIndex = 6
				tb.Parent = pane
				makeCorner(tb, 14)
				if tg.on then makeStroke(tb, common.color.white, 2.5) end
				tb.MouseButton1Click:Connect(tg.onClick)
			end

			makeSectionLbl(226, 'individual beam toggles (1 - 16)')
			local bGrid = Instance.new('Frame')
			bGrid.Position = UDim2.fromOffset(0, 260)
			bGrid.Size = UDim2.new(1, 0, 0, 240)
			bGrid.BackgroundTransparency = 1
			bGrid.ZIndex = 6
			bGrid.Parent = pane

			local ug = Instance.new('UIGridLayout')
			ug.CellSize = UDim2.fromOffset(124, 72)
			ug.CellPadding = UDim2.fromOffset(12, 12)
			ug.Parent = bGrid

			for bi = 1, 16 do
				local key = tostring(bi)

				local unitId = tostring(shared.activeLaserUnit or '1')
				local skey = unitId .. ':' .. key
				local enabled = not ((ls.disabledBeams and ls.disabledBeams[skey]) or (ls.disabledBeams and ls.disabledBeams[key]))
				local bb = Instance.new('TextButton')
				bb.BackgroundColor3 = enabled and common.color.cardSetBot or common.color.tile
				bb.AutoButtonColor = false
				bb.FontFace = common.font.bold
				bb.Text = `{lt('beam')} {bi}\n{lt(enabled and 'on' or 'off')}`
				bb.TextColor3 = enabled and common.color.white or common.color.textDim
				bb.TextSize = 18
				bb.ZIndex = 7
				bb.Parent = bGrid
				makeCorner(bb, 12)
				bb.MouseButton1Click:Connect(function()
					ls.disabledBeams = ls.disabledBeams or {}
					local nextEn = not enabled
					ls.disabledBeams[skey] = (not nextEn) or nil
					shared.sendAction('addon', {system = 'laser', op = 'toggleBeam', beamNum = key, enabled = nextEn, scope = {unit = unitId}})
					reopen()
				end)
			end

		elseif activeTab == 'themes' then
			shared.themeState = shared.themeState or {id = 'default', accent = {255, 255, 255}}
			local ts = shared.themeState
			if ts.overlayBrightness == nil then
				ts.overlayBrightness = math.round((1 - (shared.options.wallpaperTransparency or 0.65)) * 100)
			end
			if ts.overlayScale == nil then ts.overlayScale = 100 end
			if ts.overlayScaleMode == nil then ts.overlayScaleMode = 'crop' end
			if ts.overlayTint == nil then ts.overlayTint = 'white' end
			if ts.gridDotOpacity == nil then ts.gridDotOpacity = 100 end
			if ts.canvasBrightness == nil then ts.canvasBrightness = 0 end

			local function notifyTheme()
				shared.options.wallpaperTransparency = math.clamp(1 - (ts.overlayBrightness or 35) / 100, 0, 1)
				shared.emit('themeChanged')
			end

			local sf = shared.showfile
			if sf then
				sf.customWallpapers = sf.customWallpapers or {}
			end

			local function applyCustomWallpaper(wp)
				ts.id = wp.id
				ts.accent = wp.accent or {255, 255, 255}
				if wp.kind == 'gif' and type(wp.sheets) == 'table' and #wp.sheets > 0 then
					ts.wallpaperGif = {name = wp.name, sheets = common.deepCopy(wp.sheets)}
					shared.options.wallpaper = ''
					if (ts.overlayBrightness or 0) <= 5 then ts.overlayBrightness = 65 end
				else
					ts.wallpaperGif = nil
					shared.options.wallpaper = tostring(wp.wallpaper or '')
					if shared.options.wallpaper ~= '' and (ts.overlayBrightness or 0) <= 5 then
						ts.overlayBrightness = 55
					end
				end
				notifyTheme()
				if onThemeApplied then onThemeApplied() end
				reopen()
			end

			local function openImageBgForm(onSaved)
				local draft = {name = '', imageId = ''}
				local function openImgForm(noAnim)
					modalHost:openCustom({
						title = 'Create Image Background',
						dimTitle = true,
						width = 780,
						height = 420,
						noAnim = noAnim == true,
						actions = {
							{kind = 'close'},
							{
								kind = 'accept',
								onClick = function()
									local cleanName = tostring(draft.name or ''):gsub('^%s+', ''):gsub('%s+$', '')
									local digits = tostring(draft.imageId or ''):gsub('%s+', ''):match('(%d+)')
									if #cleanName == 0 or not digits then
										modalHost:openAlert("required values can't be empty", 'enter both a name and valid image id (*)')
										return
									end
									local url = 'rbxassetid://' .. digits
									local wp = {
										id = common.guid(),
										kind = 'image',
										name = cleanName,
										wallpaper = url,
									}
									shared.commitShowfileOp({op = 'addWallpaper', wp = wp})
									modalHost:closeTop()
									if onSaved then onSaved(wp) end
								end,
							},
						},
					})
					local function reopenImg()
						modalHost:closeTop(true)
						openImgForm(true)
					end
					local bodyF = modalHost.stack[#modalHost.stack].body
					local rows = {
						{
							title = 'Name',
							val = (#draft.name > 0) and draft.name or 'Tap to enter name',
							set = #draft.name > 0,
							onClick = function()
								modalHost:openTextInput({
									title = 'Background Name',
									subtitle = 'Enter a name for this image',
									initial = draft.name,
									onAccept = function(txt) draft.name = txt; reopenImg() end,
								})
							end,
						},
						{
							title = 'Image Asset ID',
							val = (#draft.imageId > 0) and draft.imageId or 'Tap to enter rbxassetid or numbers',
							set = #draft.imageId > 0,
							onClick = function()
								modalHost:openTextInput({
									title = 'Roblox Image ID',
									subtitle = 'Enter image asset ID (numbers or rbxassetid://...)',
									initial = draft.imageId,
									onAccept = function(txt) draft.imageId = txt; reopenImg() end,
								})
							end,
						},
					}
					for idx, row in rows do
						local rb = Instance.new('TextButton')
						rb.Position = UDim2.fromOffset(0, (idx - 1) * 96)
						rb.Size = UDim2.new(1, 0, 0, 82)
						rb.BackgroundColor3 = common.color.tile
						rb.AutoButtonColor = false
						rb.Text = ''
						rb.ZIndex = 6
						rb.Parent = bodyF
						makeCorner(rb, 16)
						makeStroke(rb, row.set and common.color.white or common.color.stroke, 2, row.set and 0 or 0.2)
						local tL = Instance.new('TextLabel')
						tL.Position = UDim2.fromOffset(18, 10)
						tL.Size = UDim2.new(1, -36, 0, 24)
						tL.BackgroundTransparency = 1
						tL.FontFace = common.font.semiBold
						tL.Text = row.title .. ' *'
						tL.TextColor3 = common.color.textDim
						tL.TextSize = 16
						tL.TextXAlignment = Enum.TextXAlignment.Left
						tL.ZIndex = 7
						tL.Parent = rb
						local vL = Instance.new('TextLabel')
						vL.Position = UDim2.fromOffset(18, 38)
						vL.Size = UDim2.new(1, -36, 0, 30)
						vL.BackgroundTransparency = 1
						vL.FontFace = common.font.bold
						vL.Text = row.val
						vL.TextColor3 = row.set and common.color.white or common.color.textMuted
						vL.TextSize = 20
						vL.TextXAlignment = Enum.TextXAlignment.Left
						vL.ZIndex = 7
						vL.Parent = rb
						rb.MouseButton1Click:Connect(row.onClick)
					end
				end
				openImgForm(false)
			end

			local function openGifBgForm(onSaved)
				local draft = {name = '', imageId = '', fps = 15, fpr = 4, frames = 16, rows = ''}
				local function openGForm(noAnim)
					local m = modalHost:openCustom({
						title = 'Create Animated GIF Background',
						dimTitle = true,
						width = 920,
						height = 560,
						noAnim = noAnim == true,
						helpKey = 'gifs',
						actions = {
							{kind = 'close'},
							{
								kind = 'accept',
								onClick = function()
									local cleanName = tostring(draft.name or ''):gsub('^%s+', ''):gsub('%s+$', '')
									local digits = tostring(draft.imageId or ''):gsub('%s+', ''):match('(%d+)')
									if #cleanName == 0 or not digits then
										modalHost:openAlert("required values can't be empty", 'enter both a name and valid image id (*)')
										return
									end
									local url = 'rbxassetid://' .. digits
									local wp = {
										id = common.guid(),
										kind = 'gif',
										name = cleanName,
										sheets = {{
											image = url,
											id = url,
											fps = math.max(1, tonumber(draft.fps) or 15),
											fpr = math.max(1, math.floor(tonumber(draft.fpr) or 4)),
											frames = math.max(1, math.floor(tonumber(draft.frames) or 16)),
											rows = tonumber(draft.rows),
										}},
									}
									shared.commitShowfileOp({op = 'addWallpaper', wp = wp})
									modalHost:closeTop()
									if onSaved then onSaved(wp) end
								end,
							},
						},
					})
					local function reopenGF()
						modalHost:closeTop(true)
						openGForm(true)
					end
					local fields = {
						{title = 'Name *', val = (#draft.name > 0) and draft.name or 'Tap to enter name', set = #draft.name > 0, fn = function()
							modalHost:openTextInput({title = 'GIF Name', initial = draft.name, onAccept = function(t) draft.name = t; reopenGF() end})
						end},
						{title = 'Spritesheet Image ID *', val = (#draft.imageId > 0) and draft.imageId or 'Tap to enter image id', set = #draft.imageId > 0, fn = function()
							modalHost:openTextInput({title = 'Spritesheet ID', initial = draft.imageId, onAccept = function(t) draft.imageId = t; reopenGF() end})
						end},
						{title = 'FPS (Speed)', val = tostring(draft.fps), set = true, fn = function()
							modalHost:openTextInput({title = 'Frames Per Second', initial = tostring(draft.fps), onAccept = function(t) local n = tonumber(t); if n and n >= 1 then draft.fps = n end; reopenGF() end})
						end},
						{title = 'Columns (FPR)', val = tostring(draft.fpr), set = true, fn = function()
							modalHost:openTextInput({title = 'Frames Per Row (Cols)', initial = tostring(draft.fpr), onAccept = function(t) local n = tonumber(t); if n and n >= 1 then draft.fpr = math.floor(n) end; reopenGF() end})
						end},
						{title = 'Total Frames', val = tostring(draft.frames), set = true, fn = function()
							modalHost:openTextInput({title = 'Total Frame Count', initial = tostring(draft.frames), onAccept = function(t) local n = tonumber(t); if n and n >= 1 then draft.frames = math.floor(n) end; reopenGF() end})
						end},
						{title = 'Rows (Optional)', val = (#tostring(draft.rows) > 0) and tostring(draft.rows) or 'Auto', set = #tostring(draft.rows) > 0, fn = function()
							modalHost:openTextInput({title = 'Row Count (Empty = Auto)', initial = tostring(draft.rows), onAccept = function(t) draft.rows = t; reopenGF() end})
						end},
					}
					for idx, fl in ipairs(fields) do
						local col = (idx - 1) % 2
						local row = math.floor((idx - 1) / 2)
						local card = Instance.new('TextButton')
						card.Position = UDim2.fromOffset(col * 440, row * 98)
						card.Size = UDim2.fromOffset(422, 84)
						card.BackgroundColor3 = common.color.tile
						card.AutoButtonColor = false
						card.Text = ''
						card.ZIndex = 6
						card.Parent = m.body
						makeCorner(card, 16)
						makeStroke(card, fl.set and common.color.white or common.color.stroke, 2, fl.set and 0.1 or 0.25)
						local kL = Instance.new('TextLabel')
						kL.Position = UDim2.fromOffset(16, 10)
						kL.Size = UDim2.new(1, -32, 0, 24)
						kL.BackgroundTransparency = 1
						kL.FontFace = common.font.semiBold
						kL.Text = fl.title
						kL.TextColor3 = common.color.textDim
						kL.TextSize = 15
						kL.TextXAlignment = Enum.TextXAlignment.Left
						kL.ZIndex = 7
						kL.Parent = card
						local vL = Instance.new('TextLabel')
						vL.Position = UDim2.fromOffset(16, 38)
						vL.Size = UDim2.new(1, -32, 0, 30)
						vL.BackgroundTransparency = 1
						vL.FontFace = common.font.bold
						vL.Text = fl.val
						vL.TextColor3 = fl.set and common.color.white or common.color.textMuted
						vL.TextSize = 20
						vL.TextXAlignment = Enum.TextXAlignment.Left
						vL.ZIndex = 7
						vL.Parent = card
						card.MouseButton1Click:Connect(fl.fn)
					end
				end
				openGForm(false)
			end

			local function openImportGifPallet(onPicked)
				local opts = {}
				local seenNames = {}
				if shared.showfile and type(shared.showfile.customGifs) == 'table' then
					for gName, gDef in shared.showfile.customGifs do
						if type(gDef) == 'table' and type(gDef.sheets) == 'table' and #gDef.sheets > 0 then
							seenNames[gName] = true
							table.insert(opts, {
								label = `Custom: {gName}`,
								onClick = function()
									local wp = {id = common.guid(), kind = 'gif', name = gName, sheets = common.deepCopy(gDef.sheets)}
									shared.commitShowfileOp({op = 'addWallpaper', wp = wp})
									onPicked(wp)
								end,
							})
						end
					end
				end
				if shared.iterAllWindows then
					shared.iterAllWindows(function(win)
						if win.kind == 'gif' and win.slots then
							for _, sl in win.slots do
								if type(sl) == 'table' and sl.gifDef and type(sl.gifDef.sheets) == 'table' and #sl.gifDef.sheets > 0 then
									local nm = sl.name or sl.gifDef.name or 'GIF Slot'
									if not seenNames[nm] then
										seenNames[nm] = true
										table.insert(opts, {
											label = `GIF Slot: {nm}`,
											onClick = function()
												local wp = {id = common.guid(), kind = 'gif', name = nm, sheets = common.deepCopy(sl.gifDef.sheets)}
												shared.commitShowfileOp({op = 'addWallpaper', wp = wp})
												onPicked(wp)
											end,
										})
									end
								end
							end
						end
					end)
				end
				if #opts == 0 then
					modalHost:openAlert('No GIFs Found', 'Create a custom GIF directly with Create Animated GIF or create a GIF in a GIF window first.')
					return
				end
				modalHost:openMenu('Import from GIF Pallet', 'Choose a GIF pallet for your canvas background', opts)
			end

			local scroll = Instance.new('ScrollingFrame')
			scroll.Position = UDim2.fromOffset(16, 14)
			scroll.Size = UDim2.new(1, -32, 0, 276)
			scroll.BackgroundTransparency = 1
			scroll.BorderSizePixel = 0
			scroll.ScrollBarThickness = 6
			scroll.ScrollBarImageColor3 = common.color.scroll
			scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
			scroll.CanvasSize = UDim2.fromOffset(0, 0)
			scroll.ZIndex = 6
			scroll.Parent = pane

			local gg = Instance.new('UIGridLayout')
			gg.CellSize = UDim2.fromOffset(216, 130)
			gg.CellPadding = UDim2.fromOffset(12, 12)
			gg.Parent = scroll

			for _, th in catalog.themes do
				local isCur = (ts.id == th.id) and not ts.wallpaperGif and (shared.options.wallpaper or '') == ''
				local card = Instance.new('TextButton')
				card.BackgroundColor3 = isCur and common.color.tileHover or common.color.tile
				card.AutoButtonColor = false
				card.Text = ''
				card.ZIndex = 7
				card.Parent = scroll
				makeCorner(card, 16)
				makeStroke(card, isCur and common.color.white or common.color.stroke, isCur and 2.5 or 2, isCur and 0 or 0.18)

				local prevBox = Instance.new('Frame')
				prevBox.Position = UDim2.fromOffset(10, 10)
				prevBox.Size = UDim2.new(1, -20, 0, 74)
				prevBox.BackgroundColor3 = common.color.black
				prevBox.BorderSizePixel = 0
				prevBox.ZIndex = 8
				prevBox.Parent = card
				makeCorner(prevBox, 10)
				makeStroke(prevBox, common.color.strokeDim, 1.5, 0.2)

				local nLbl = Instance.new('TextLabel')
				nLbl.Position = UDim2.fromOffset(14, 92)
				nLbl.Size = UDim2.new(1, -28, 0, 26)
				nLbl.BackgroundTransparency = 1
				nLbl.FontFace = common.font.semiBold
				nLbl.Text = tc(th.name)
				nLbl.TextColor3 = common.color.white
				nLbl.TextSize = 17
				nLbl.TextXAlignment = Enum.TextXAlignment.Left
				nLbl.TextTruncate = Enum.TextTruncate.AtEnd
				nLbl.ZIndex = 8
				nLbl.Parent = card

				card.MouseButton1Click:Connect(function()
					ts.id = th.id
					ts.accent = th.accent
					ts.wallpaperGif = nil
					ts.overlayBrightness = 35
					shared.options.wallpaper = ''
					shared.options.wallpaperTransparency = 1
					notifyTheme()
					if onThemeApplied then onThemeApplied() end
					reopen()
				end)
			end

			for wpIdx, wp in ipairs((sf and sf.customWallpapers) or {}) do
				local isCur = (ts.id == wp.id)
				local card = Instance.new('TextButton')
				card.BackgroundColor3 = isCur and common.color.tileHover or common.color.tile
				card.AutoButtonColor = false
				card.Text = ''
				card.ZIndex = 7
				card.Parent = scroll
				makeCorner(card, 16)
				makeStroke(card, isCur and common.color.white or common.color.stroke, isCur and 2.5 or 2, isCur and 0 or 0.18)

				local thumbClip = Instance.new('Frame')
				thumbClip.Position = UDim2.fromOffset(10, 10)
				thumbClip.Size = UDim2.new(1, -20, 0, 74)
				thumbClip.BackgroundColor3 = common.color.black
				thumbClip.ClipsDescendants = true
				thumbClip.BorderSizePixel = 0
				thumbClip.ZIndex = 8
				thumbClip.Parent = card
				makeCorner(thumbClip, 10)

				local thumb = Instance.new('ImageLabel')
				thumb.BackgroundTransparency = 1
				thumb.ZIndex = 8
				thumb.Parent = thumbClip

				if wp.kind == 'gif' and type(wp.sheets) == 'table' and wp.sheets[1] then
					local sh = wp.sheets[1]
					local fpr = math.max(tonumber(sh.fpr) or 4, 1)
					local frames = math.max(tonumber(sh.frames) or 1, 1)
					local rows = math.max(1, tonumber(sh.rows) or math.ceil(frames / fpr))
					thumb.Image = tostring(sh.image or sh.id or '')
					thumb.Size = UDim2.fromScale(fpr, rows)
					thumb.Position = UDim2.fromScale(0, 0)
					thumb.ScaleType = Enum.ScaleType.Stretch

					local badge = Instance.new('TextLabel')
					badge.AnchorPoint = Vector2.new(1, 0)
					badge.Position = UDim2.new(1, -6, 0, 6)
					badge.Size = UDim2.fromOffset(38, 20)
					badge.BackgroundColor3 = common.color.black
					badge.BackgroundTransparency = 0.25
					badge.FontFace = common.font.bold
					badge.Text = 'GIF'
					badge.TextColor3 = common.color.white
					badge.TextSize = 11
					badge.ZIndex = 10
					badge.Parent = thumbClip
					makeCorner(badge, 6)
				else
					thumb.Size = UDim2.fromScale(1, 1)
					thumb.Image = tostring(wp.wallpaper or '')
					thumb.ScaleType = Enum.ScaleType.Crop
				end

				local nLbl = Instance.new('TextLabel')
				nLbl.Position = UDim2.fromOffset(14, 92)
				nLbl.Size = UDim2.new(1, -28, 0, 26)
				nLbl.BackgroundTransparency = 1
				nLbl.FontFace = common.font.semiBold
				nLbl.Text = wp.name or 'Custom'
				nLbl.TextColor3 = common.color.white
				nLbl.TextSize = 17
				nLbl.TextXAlignment = Enum.TextXAlignment.Left
				nLbl.TextTruncate = Enum.TextTruncate.AtEnd
				nLbl.ZIndex = 8
				nLbl.Parent = card

				card.MouseButton1Click:Connect(function()
					applyCustomWallpaper(wp)
				end)
				card.MouseButton2Click:Connect(function()
					modalHost:openMenu(`'{wp.name}'`, 'Manage custom background', {
						{
							label = 'Apply Background',
							onClick = function() applyCustomWallpaper(wp) end,
						},
						{
							label = 'Rename',
							onClick = function()
								local wpId = wp.id
								modalHost:openTextInput({
									title = 'Rename Background',
									initial = wp.name,
									onAccept = function(newN)
										local cn = newN:gsub('^%s+', ''):gsub('%s+$', '')
										if #cn > 0 then
											shared.commitShowfileOp({op = 'renameWallpaper', id = wpId, name = cn})
											reopen()
										end
									end,
								})
							end,
						},
						{
							label = 'Delete Background',
							danger = true,
							onClick = function()
								local wpId = wp.id
								if ts.id == wpId then
									ts.id = 'default'
									ts.wallpaperGif = nil
									shared.options.wallpaper = ''
									notifyTheme()
								end
								shared.commitShowfileOp({op = 'deleteWallpaper', id = wpId})
								reopen()
							end,
						},
					})
				end)
			end

			local addCard = Instance.new('TextButton')
			addCard.BackgroundColor3 = common.color.black
			addCard.AutoButtonColor = false
			addCard.Text = ''
			addCard.ZIndex = 7
			addCard.Parent = scroll
			makeCorner(addCard, 16)
			makeStroke(addCard, common.color.stroke, 2.2, 0.1)

			local plusLbl = Instance.new('TextLabel')
			plusLbl.Position = UDim2.fromOffset(0, 18)
			plusLbl.Size = UDim2.new(1, 0, 0, 56)
			plusLbl.BackgroundTransparency = 1
			plusLbl.FontFace = common.font.medium
			plusLbl.Text = '+'
			plusLbl.TextColor3 = common.color.white
			plusLbl.TextSize = 46
			plusLbl.ZIndex = 8
			plusLbl.Parent = addCard

			local addTxt = Instance.new('TextLabel')
			addTxt.Position = UDim2.fromOffset(10, 84)
			addTxt.Size = UDim2.new(1, -20, 0, 32)
			addTxt.BackgroundTransparency = 1
			addTxt.FontFace = common.font.semiBold
			addTxt.Text = 'Add Image / GIF'
			addTxt.TextColor3 = common.color.textSoft
			addTxt.TextSize = 16
			addTxt.ZIndex = 8
			addTxt.Parent = addCard

			addCard.MouseButton1Click:Connect(function()
				modalHost:openMenu('Add Background', 'Create an image or animated GIF background', {
					{
						label = 'Create Static Image',
						onClick = function()
							openImageBgForm(applyCustomWallpaper)
						end,
					},
					{
						label = 'Create Animated GIF',
						onClick = function()
							openGifBgForm(applyCustomWallpaper)
						end,
					},
					{
						label = 'Import from Showfile GIF Pallet',
						onClick = function()
							openImportGifPallet(applyCustomWallpaper)
						end,
					},
				})
			end)

			local settingsBox = Instance.new('Frame')
			settingsBox.Position = UDim2.fromOffset(16, 302)
			settingsBox.Size = UDim2.new(1, -32, 1, -316)
			settingsBox.BackgroundColor3 = common.color.black
			settingsBox.BorderSizePixel = 0
			settingsBox.ZIndex = 6
			settingsBox.Parent = pane
			makeCorner(settingsBox, 18)
			makeStroke(settingsBox, common.color.stroke, 2, 0.15)

			local stTitle = Instance.new('TextLabel')
			stTitle.Position = UDim2.fromOffset(18, 12)
			stTitle.Size = UDim2.fromOffset(520, 28)
			stTitle.BackgroundTransparency = 1
			stTitle.FontFace = common.font.bold
			stTitle.Text = tc(lt('overlay & theme settings'))
			stTitle.TextColor3 = common.color.white
			stTitle.TextSize = 20
			stTitle.TextXAlignment = Enum.TextXAlignment.Left
			stTitle.ZIndex = 7
			stTitle.Parent = settingsBox

			local gradBtn = Instance.new('TextButton')
			gradBtn.AnchorPoint = Vector2.new(1, 0)
			gradBtn.Position = UDim2.new(1, -194, 0, 10)
			gradBtn.Size = UDim2.fromOffset(168, 32)
			gradBtn.BackgroundColor3 = (ts.gradientEnabled == true) and common.color.white or common.color.tile
			gradBtn.AutoButtonColor = false
			gradBtn.FontFace = common.font.semiBold
			gradBtn.Text = 'Canvas Gradient'
			gradBtn.TextColor3 = (ts.gradientEnabled == true) and common.color.black or common.color.white
			gradBtn.TextSize = 15
			gradBtn.ZIndex = 7
			gradBtn.Parent = settingsBox
			makeCorner(gradBtn, 10)
			gradBtn.MouseButton1Click:Connect(function()
				addonsUi.openGradientModal(modalHost, function()
					if onThemeApplied then onThemeApplied() end
				end)
			end)

			local resetBtn = Instance.new('TextButton')
			resetBtn.AnchorPoint = Vector2.new(1, 0)
			resetBtn.Position = UDim2.new(1, -16, 0, 10)
			resetBtn.Size = UDim2.fromOffset(166, 32)
			resetBtn.BackgroundColor3 = common.color.tile
			resetBtn.AutoButtonColor = false
			resetBtn.FontFace = common.font.semiBold
			resetBtn.Text = tc(lt('reset settings'))
			resetBtn.TextColor3 = common.color.textDim
			resetBtn.TextSize = 15
			resetBtn.ZIndex = 7
			resetBtn.Parent = settingsBox
			makeCorner(resetBtn, 10)
			resetBtn.MouseButton1Click:Connect(function()
				ts.overlayBrightness = 35
				ts.overlayScale = 100
				ts.overlayScaleMode = 'crop'
				ts.overlayTint = 'white'
				ts.gridDotOpacity = 100
				ts.canvasBrightness = 0
				notifyTheme()
				reopen()
			end)

			local function makeThemeSlider(colX, rowY, width, labelKey, fieldKey, minV, maxV, suffix)
				local box = Instance.new('Frame')
				box.Position = UDim2.fromOffset(colX, rowY)
				box.Size = UDim2.fromOffset(width, 62)
				box.BackgroundTransparency = 1
				box.ZIndex = 7
				box.Parent = settingsBox

				local curV = math.clamp(tonumber(ts[fieldKey]) or minV, minV, maxV)
				local lbl = Instance.new('TextLabel')
				lbl.Size = UDim2.new(1, 0, 0, 24)
				lbl.BackgroundTransparency = 1
				lbl.FontFace = common.font.regular
				lbl.Text = `{lt(labelKey)}: {curV}{suffix}`
				lbl.TextColor3 = common.color.white
				lbl.TextSize = 16
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.ZIndex = 8
				lbl.Parent = box

				local track = Instance.new('TextButton')
				track.Position = UDim2.fromOffset(0, 30)
				track.Size = UDim2.new(1, 0, 0, 24)
				track.BackgroundColor3 = common.color.tile
				track.Text = ''
				track.AutoButtonColor = false
				track.BorderSizePixel = 0
				track.ZIndex = 8
				track.Parent = box
				makeCorner(track, 10)

				local fill = Instance.new('Frame')
				fill.Size = UDim2.fromScale((curV - minV) / math.max(1, maxV - minV), 1)
				fill.BackgroundColor3 = common.color.white
				fill.BorderSizePixel = 0
				fill.ZIndex = 9
				fill.Parent = track
				makeCorner(fill, 10)

				local function applyX(sx)
					local rel = math.clamp((sx - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
					local v = math.round(minV + rel * (maxV - minV))
					ts[fieldKey] = v
					fill.Size = UDim2.fromScale((v - minV) / math.max(1, maxV - minV), 1)
					lbl.Text = `{lt(labelKey)}: {v}{suffix}`
					notifyTheme()
				end

				track.InputBegan:Connect(function(inp)
					if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
						applyX(inp.Position.X)
						local stopFn = common.startDragTracking(track, function(x) applyX(x) end)
						table.insert(dragStops, stopFn)
						local ec
						ec = userInput.InputEnded:Connect(function(ei)
							if ei.UserInputType == Enum.UserInputType.MouseButton1 or ei.UserInputType == Enum.UserInputType.Touch then
								ec:Disconnect()
								if stopFn then stopFn() end
							end
						end)
						table.insert(conns, ec)
					end
				end)
			end

			makeThemeSlider(18, 52, 520, 'overlay brightness', 'overlayBrightness', 0, 100, '%')
			makeThemeSlider(566, 52, 520, 'overlay size', 'overlayScale', 25, 250, '%')
			makeThemeSlider(18, 124, 520, 'grid dots opacity', 'gridDotOpacity', 0, 100, '%')
			makeThemeSlider(566, 124, 520, 'canvas brightness', 'canvasBrightness', 0, 100, '%')

			local modeTitle = Instance.new('TextLabel')
			modeTitle.Position = UDim2.fromOffset(18, 198)
			modeTitle.Size = UDim2.fromOffset(520, 24)
			modeTitle.BackgroundTransparency = 1
			modeTitle.FontFace = common.font.regular
			modeTitle.Text = lt('overlay fit mode')
			modeTitle.TextColor3 = common.color.textDim
			modeTitle.TextSize = 16
			modeTitle.TextXAlignment = Enum.TextXAlignment.Left
			modeTitle.ZIndex = 7
			modeTitle.Parent = settingsBox

			local modes = {'crop', 'stretch', 'fit', 'tile'}
			for mi, mName in modes do
				local on = (ts.overlayScaleMode or 'crop') == mName
				local mb = Instance.new('TextButton')
				mb.Position = UDim2.fromOffset(18 + (mi - 1) * 130, 228)
				mb.Size = UDim2.fromOffset(120, 42)
				mb.BackgroundColor3 = on and common.color.white or common.color.tile
				mb.AutoButtonColor = false
				mb.FontFace = common.font.bold
				mb.Text = lt(mName)
				mb.TextColor3 = on and common.color.black or common.color.white
				mb.TextSize = 16
				mb.ZIndex = 7
				mb.Parent = settingsBox
				makeCorner(mb, 10)
				mb.MouseButton1Click:Connect(function()
					ts.overlayScaleMode = mName
					notifyTheme()
					reopen()
				end)
			end

			local tintTitle = Instance.new('TextLabel')
			tintTitle.Position = UDim2.fromOffset(566, 198)
			tintTitle.Size = UDim2.fromOffset(520, 24)
			tintTitle.BackgroundTransparency = 1
			tintTitle.FontFace = common.font.regular
			tintTitle.Text = lt('overlay tint')
			tintTitle.TextColor3 = common.color.textDim
			tintTitle.TextSize = 16
			tintTitle.TextXAlignment = Enum.TextXAlignment.Left
			tintTitle.ZIndex = 7
			tintTitle.Parent = settingsBox

			local tints = {'white', 'accent', 'cyan', 'purple', 'gold', 'red'}
			for ti, tName in tints do
				local on = (ts.overlayTint or 'white') == tName
				local tb = Instance.new('TextButton')
				tb.Position = UDim2.fromOffset(566 + (ti - 1) * 88, 228)
				tb.Size = UDim2.fromOffset(80, 42)
				tb.BackgroundColor3 = on and common.color.white or common.color.tile
				tb.AutoButtonColor = false
				tb.FontFace = common.font.bold
				tb.Text = lt(tName)
				tb.TextColor3 = on and common.color.black or common.color.white
				tb.TextSize = 15
				tb.ZIndex = 7
				tb.Parent = settingsBox
				makeCorner(tb, 10)
				tb.MouseButton1Click:Connect(function()
					ts.overlayTint = tName
					notifyTheme()
					reopen()
				end)
			end
		end

		modal.cleanup = function()
			clearAddonsConns()
		end
	end

	openSelf()
end

function addonsUi.openGradientModal(modalHost, onThemeApplied)
	local presets = {
		{id = 'obsidian', c1 = {8, 10, 22}, c2 = {36, 14, 52}, rot = 90, op = 45},
		{id = 'midnight', c1 = {6, 16, 38}, c2 = {14, 54, 96}, rot = 120, op = 55},
		{id = 'cyber', c1 = {8, 36, 48}, c2 = {64, 14, 88}, rot = 45, op = 50},
		{id = 'sunset', c1 = {58, 16, 26}, c2 = {112, 48, 18}, rot = 135, op = 48},
		{id = 'emerald', c1 = {6, 30, 22}, c2 = {16, 78, 56}, rot = 90, op = 45},
		{id = 'crimson', c1 = {48, 8, 14}, c2 = {14, 6, 18}, rot = 90, op = 52},
	}

	local function openSelf(noAnim)
		local ts = shared.themeState
		local conns = {}
		local function clearConns()
			for _, c in conns do
				if type(c) == 'function' then c()
				elseif typeof(c) == 'RBXScriptConnection' then c:Disconnect() end
			end
			table.clear(conns)
		end
		local function notify()
			shared.emit('themeChanged')
			if onThemeApplied then onThemeApplied() end
		end
		local function reopen()
			clearConns()
			modalHost:closeTop(true)
			openSelf(true)
		end

		local modal = modalHost:openCustom({
			title = 'gradient settings',
			subtitle = 'customize live canvas ui gradient',
			width = 980,
			height = 600,
			noAnim = noAnim == true,
			actions = {{kind = 'close'}},
		})

		local body = modal.body
		local gOn = ts.gradientEnabled ~= false
		local c1 = ts.gradientColor1 or {8, 10, 22}
		local c2 = ts.gradientColor2 or {36, 14, 52}
		local gRot = tonumber(ts.gradientRotation) or 90
		local gOp = tonumber(ts.gradientOpacity) or 45

		local prev = Instance.new('Frame')
		prev.Position = UDim2.fromOffset(0, 6)
		prev.Size = UDim2.new(1, 0, 0, 76)
		prev.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		prev.BackgroundTransparency = gOn and math.clamp(1 - gOp / 100, 0, 0.92) or 0.92
		prev.BorderSizePixel = 0
		prev.ZIndex = 6
		prev.Parent = body
		makeCorner(prev, 14)
		makeStroke(prev, common.color.strokeDim, 2)
		local pGrad = Instance.new('UIGradient')
		pGrad.Rotation = gRot
		pGrad.Color = ColorSequence.new(Color3.fromRGB(c1[1], c1[2], c1[3]), Color3.fromRGB(c2[1], c2[2], c2[3]))
		pGrad.Parent = prev

		local togBtn = Instance.new('TextButton')
		togBtn.Position = UDim2.fromOffset(14, 16)
		togBtn.Size = UDim2.fromOffset(220, 44)
		togBtn.BackgroundColor3 = gOn and common.color.white or common.color.tile
		togBtn.AutoButtonColor = false
		togBtn.FontFace = common.font.bold
		togBtn.Text = `{lt('gradient')}: {lt(gOn and 'on' or 'off')}`
		togBtn.TextColor3 = gOn and common.color.black or common.color.white
		togBtn.TextSize = 18
		togBtn.ZIndex = 7
		togBtn.Parent = prev
		makeCorner(togBtn, 10)
		togBtn.MouseButton1Click:Connect(function()
			ts.gradientEnabled = not gOn
			notify()
			reopen()
		end)

		local rstBtn = Instance.new('TextButton')
		rstBtn.AnchorPoint = Vector2.new(1, 0)
		rstBtn.Position = UDim2.new(1, -14, 0, 16)
		rstBtn.Size = UDim2.fromOffset(170, 44)
		rstBtn.BackgroundColor3 = common.color.black
		rstBtn.AutoButtonColor = false
		rstBtn.FontFace = common.font.bold
		rstBtn.Text = lt('reset settings')
		rstBtn.TextColor3 = common.color.textDim
		rstBtn.TextSize = 16
		rstBtn.ZIndex = 7
		rstBtn.Parent = prev
		makeCorner(rstBtn, 10)
		rstBtn.MouseButton1Click:Connect(function()
			ts.gradientEnabled = true
			ts.gradientPreset = 'obsidian'
			ts.gradientColor1 = {8, 10, 22}
			ts.gradientColor2 = {36, 14, 52}
			ts.gradientRotation = 90
			ts.gradientOpacity = 45
			notify()
			reopen()
		end)

		local preLbl = Instance.new('TextLabel')
		preLbl.Position = UDim2.fromOffset(0, 96)
		preLbl.Size = UDim2.fromOffset(400, 26)
		preLbl.BackgroundTransparency = 1
		preLbl.FontFace = common.font.bold
		preLbl.Text = lt('presets')
		preLbl.TextColor3 = common.color.textDim
		preLbl.TextSize = 17
		preLbl.TextXAlignment = Enum.TextXAlignment.Left
		preLbl.ZIndex = 6
		preLbl.Parent = body

		for pi, pr in presets do
			local on = (ts.gradientPreset == pr.id)
			local pb = Instance.new('TextButton')
			pb.Position = UDim2.fromOffset((pi - 1) * 156, 128)
			pb.Size = UDim2.fromOffset(146, 54)
			pb.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
			pb.AutoButtonColor = false
			pb.FontFace = common.font.bold
			pb.Text = lt(pr.id)
			pb.TextColor3 = common.color.white
			pb.TextSize = 17
			pb.ZIndex = 6
			pb.Parent = body
			makeCorner(pb, 12)
			if on then makeStroke(pb, common.color.white, 2.5) end
			local g = Instance.new('UIGradient')
			g.Rotation = pr.rot
			g.Color = ColorSequence.new(Color3.fromRGB(pr.c1[1], pr.c1[2], pr.c1[3]), Color3.fromRGB(pr.c2[1], pr.c2[2], pr.c2[3]))
			g.Parent = pb
			pb.MouseButton1Click:Connect(function()
				ts.gradientEnabled = true
				ts.gradientPreset = pr.id
				ts.gradientColor1 = {pr.c1[1], pr.c1[2], pr.c1[3]}
				ts.gradientColor2 = {pr.c2[1], pr.c2[2], pr.c2[3]}
				ts.gradientRotation = pr.rot
				ts.gradientOpacity = pr.op
				notify()
				reopen()
			end)
		end

		local function makeColorBtn(x, labelKey, colTbl, keyName)
			local cb = Instance.new('TextButton')
			cb.Position = UDim2.fromOffset(x, 202)
			cb.Size = UDim2.fromOffset(454, 58)
			cb.BackgroundColor3 = common.color.tile
			cb.AutoButtonColor = false
			cb.Text = ''
			cb.ZIndex = 6
			cb.Parent = body
			makeCorner(cb, 12)
			local sw = Instance.new('Frame')
			sw.Position = UDim2.fromOffset(14, 12)
			sw.Size = UDim2.fromOffset(34, 34)
			sw.BackgroundColor3 = Color3.fromRGB(colTbl[1], colTbl[2], colTbl[3])
			sw.BorderSizePixel = 0
			sw.ZIndex = 7
			sw.Parent = cb
			makeCorner(sw, 8)
			makeStroke(sw, common.color.white, 1.5)
			local cl = Instance.new('TextLabel')
			cl.Position = UDim2.fromOffset(62, 0)
			cl.Size = UDim2.new(1, -74, 1, 0)
			cl.BackgroundTransparency = 1
			cl.FontFace = common.font.bold
			cl.Text = `{lt(labelKey)}   ({colTbl[1]}, {colTbl[2]}, {colTbl[3]})`
			cl.TextColor3 = common.color.white
			cl.TextSize = 18
			cl.TextXAlignment = Enum.TextXAlignment.Left
			cl.ZIndex = 7
			cl.Parent = cb
			cb.MouseButton1Click:Connect(function()
				local h, s, v = Color3.fromRGB(colTbl[1], colTbl[2], colTbl[3]):ToHSV()
				modalHost:openColorPicker(lt(labelKey), {math.round(h * 100), math.round(s * 100), math.round(v * 100)}, function(newHsv)
					local nc = common.hsvToColor3(newHsv)
					ts[keyName] = {math.round(nc.R * 255), math.round(nc.G * 255), math.round(nc.B * 255)}
					ts.gradientPreset = 'custom'
					ts.gradientEnabled = true
					notify()
					reopen()
				end)
			end)
		end
		makeColorBtn(0, 'color 1', c1, 'gradientColor1')
		makeColorBtn(472, 'color 2', c2, 'gradientColor2')

		local function makeGradSlider(y, labelKey, fieldKey, minV, maxV, suffix)
			local val = math.clamp(tonumber(ts[fieldKey]) or minV, minV, maxV)
			local lbl = Instance.new('TextLabel')
			lbl.Position = UDim2.fromOffset(0, y)
			lbl.Size = UDim2.new(1, 0, 0, 26)
			lbl.BackgroundTransparency = 1
			lbl.FontFace = common.font.bold
			lbl.Text = lt(labelKey)
			lbl.TextColor3 = common.color.white
			lbl.TextSize = 18
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.ZIndex = 6
			lbl.Parent = body

			local track = Instance.new('TextButton')
			track.Position = UDim2.fromOffset(0, y + 36)
			track.Size = UDim2.new(1, -154, 0, 32)
			track.BackgroundColor3 = common.color.black
			track.Text = ''
			track.AutoButtonColor = false
			track.BorderSizePixel = 0
			track.ZIndex = 6
			track.Parent = body
			makeCorner(track, 16)
			makeStroke(track, common.color.stroke, 2.5)

			local fill = Instance.new('Frame')
			fill.Size = UDim2.fromScale((val - minV) / math.max(0.0001, maxV - minV), 1)
			fill.BackgroundColor3 = common.color.white
			fill.BorderSizePixel = 0
			fill.ZIndex = 7
			fill.Parent = track
			makeCorner(fill, 16)

			local pill = Instance.new('Frame')
			pill.AnchorPoint = Vector2.new(1, 0)
			pill.Position = UDim2.new(1, 0, 0, y + 26)
			pill.Size = UDim2.fromOffset(132, 52)
			pill.BackgroundColor3 = common.color.tile
			pill.BorderSizePixel = 0
			pill.ZIndex = 6
			pill.Parent = body
			makeCorner(pill, 14)

			local valLbl = Instance.new('TextLabel')
			valLbl.Size = UDim2.fromScale(1, 1)
			valLbl.BackgroundTransparency = 1
			valLbl.FontFace = common.font.bold
			valLbl.TextSize = 24
			valLbl.Text = `{val}{suffix}`
			valLbl.TextColor3 = common.color.text
			valLbl.ZIndex = 7
			valLbl.Parent = pill

			local dragging = false
			local stopTracking = nil
			local function setFromX(screenX)
				local frac = math.clamp((screenX - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
				val = math.round(minV + (maxV - minV) * frac)
				ts[fieldKey] = val
				ts.gradientEnabled = true
				fill.Size = UDim2.fromScale(math.clamp((val - minV) / math.max(0.0001, maxV - minV), 0, 1), 1)
				valLbl.Text = `{val}{suffix}`
				pGrad.Rotation = tonumber(ts.gradientRotation) or 90
				prev.BackgroundTransparency = (ts.gradientEnabled ~= false) and math.clamp(1 - (tonumber(ts.gradientOpacity) or 45) / 100, 0, 0.92) or 0.92
				notify()
			end

			track.InputBegan:Connect(function(inp)
				if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
					dragging = true
					setFromX(inp.Position.X)
					if stopTracking then stopTracking() end
					stopTracking = common.startDragTracking(track, function(x)
						if dragging then
							setFromX(x)
						end
					end)
				end
			end)
			table.insert(conns, userInput.InputEnded:Connect(function(inp)
				if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
					dragging = false
					if stopTracking then
						stopTracking()
						stopTracking = nil
					end
				end
			end))
			table.insert(conns, function()
				dragging = false
				if stopTracking then
					stopTracking()
					stopTracking = nil
				end
			end)
		end
		makeGradSlider(280, 'gradient opacity', 'gradientOpacity', 0, 100, '%')
		makeGradSlider(376, 'gradient rotation', 'gradientRotation', 0, 360, '°')

		modal.cleanup = clearConns
	end
	openSelf()
end

function addonsUi.openAboutModal(modalHost, ctrl, initialOpts)
	initialOpts = initialOpts or {}
	local hasDocs = common.parts.has('docs')
	local activeSection = (initialOpts.section == 'docs' and hasDocs) and 'docs' or 'credits'
	local headerCollapsed = false
	local docsBuilt = false
	local docsHandle = nil

	local modal = modalHost:openCustom({
		title = tc(lt('about')),
		noHelp = true,
		width = 900,
		height = 560,
		actions = {{kind = 'close'}},
	})

	local body = modal.body
	local sf = shared.showfile or {}
	local tabCount = sf.tabsOrder and #sf.tabsOrder or 0
	local fixCount = 0
	if fixtureEngine and fixtureEngine.getAvailableFixtures and fixtureEngine.getUnits then
		for _, fxName in fixtureEngine.getAvailableFixtures() do
			fixCount += #(fixtureEngine.getUnits(fxName, 'main') or {})
		end
	end

	local hero = Instance.new('Frame')
	hero.Position = UDim2.fromOffset(0, 4)
	hero.Size = UDim2.new(1, 0, 1, -8)
	hero.BackgroundColor3 = common.color.tile
	hero.BorderSizePixel = 0
	hero.ClipsDescendants = true
	hero.ZIndex = 6
	hero.Parent = body
	makeCorner(hero, 18)
	makeStroke(hero, common.color.stroke, 2.5, 0.08)

	local topBar = Instance.new('Frame')
	topBar.Name = 'aboutTopBar'
	topBar.Position = UDim2.fromOffset(14, 10)
	topBar.Size = UDim2.new(1, -28, 0, 86)
	topBar.BackgroundColor3 = common.color.bar
	topBar.BorderSizePixel = 0
	topBar.ClipsDescendants = true
	topBar.ZIndex = 7
	topBar.Parent = hero
	makeCorner(topBar, 12)
	makeStroke(topBar, common.color.stroke, 2, 0.15)

	local collapseBtn = Instance.new('TextButton')
	collapseBtn.Name = 'collapseBarBtn'
	collapseBtn.Position = UDim2.fromOffset(10, 6)
	collapseBtn.Size = UDim2.fromOffset(26, 22)
	collapseBtn.BackgroundColor3 = common.color.tile
	collapseBtn.AutoButtonColor = false
	collapseBtn.FontFace = common.font.bold
	collapseBtn.Text = '^'
	collapseBtn.TextColor3 = common.color.white
	collapseBtn.TextSize = 13
	collapseBtn.BorderSizePixel = 0
	collapseBtn.ZIndex = 9
	collapseBtn.Parent = topBar
	makeCorner(collapseBtn, 6)
	makeStroke(collapseBtn, common.color.stroke, 1, 0.25)

	local heroTitle = Instance.new('TextLabel')
	heroTitle.Position = UDim2.fromOffset(44, 6)
	heroTitle.Size = UDim2.new(0, 240, 0, 24)
	heroTitle.BackgroundTransparency = 1
	heroTitle.FontFace = common.font.bold
	heroTitle.Text = 'BLUR v1'
	heroTitle.TextColor3 = common.color.white
	heroTitle.TextSize = 16
	heroTitle.TextXAlignment = Enum.TextXAlignment.Left
	heroTitle.ZIndex = 8
	heroTitle.Parent = topBar

	local statsLbl = Instance.new('TextLabel')
	statsLbl.Position = UDim2.fromOffset(14, 38)
	statsLbl.Size = UDim2.new(0, 270, 0, 20)
	statsLbl.BackgroundTransparency = 1
	statsLbl.FontFace = common.font.medium
	statsLbl.Text = `{tc(lt('show'))}: {shared.showfileName or lt('unnamed')} · {tc(lt('tabs'))}: {tabCount} · {tc(lt('fix'))}: {fixCount}`
	statsLbl.TextColor3 = common.color.textDim
	statsLbl.TextSize = 12
	statsLbl.TextXAlignment = Enum.TextXAlignment.Left
	statsLbl.ZIndex = 8
	statsLbl.Parent = topBar

	local btnHolder = Instance.new('Frame')
	btnHolder.AnchorPoint = Vector2.new(1, 0.5)
	btnHolder.Position = UDim2.new(1, -10, 0.5, 0)
	btnHolder.Size = UDim2.fromOffset(560, 74)
	btnHolder.BackgroundTransparency = 1
	btnHolder.ZIndex = 8
	btnHolder.Parent = topBar

	local function makeTopBtn(name, text, xRight, w, yOff)
		local b = Instance.new('TextButton')
		b.Name = name
		b.AnchorPoint = Vector2.new(1, 0)
		b.Position = UDim2.new(1, xRight, 0, yOff or 0)
		b.Size = UDim2.fromOffset(w, 33)
		b.BackgroundColor3 = common.color.tile
		b.AutoButtonColor = false
		b.FontFace = common.font.semiBold
		b.Text = text
		b.TextColor3 = common.color.white
		b.TextSize = 13
		b.BorderSizePixel = 0
		b.ZIndex = 8
		b.Parent = btnHolder
		makeCorner(b, 9)
		local st = makeStroke(b, common.color.stroke, 1.5, 0.15)
		return b, st
	end

	local credTabBtn, credTabStroke = makeTopBtn('creditsTabBtn', tc(lt('credits')), -342, 86, 2)
	local docTabBtn, docTabStroke = makeTopBtn('docsTabBtn', tc(lt('docs')), -248, 86, 2)
	local dispTabBtn, dispTabStroke = makeTopBtn('displayTabBtn', 'display', -148, 92, 2)
	local impBtn = makeTopBtn('importLegacyBtn', tc(lt('import legacy kit')), 0, 140, 2)
	docTabBtn.Visible = hasDocs
	impBtn.Visible = common.parts.has('flux')

	local rayBtn, rayStroke = makeTopBtn('rayToggleBtn', 'Individual Raycast: OFF', -164, 214, 39)
	local redBtn, redStroke = makeTopBtn('reducerToggleBtn', 'Reducer: ON', 0, 156, 39)

	local function refreshRayBtn()
		local isOn = shared.options and shared.options.individualRaycast == true
		rayBtn.Text = lt(isOn and 'individual raycast: on' or 'individual raycast: off')
		rayBtn.BackgroundColor3 = isOn and Color3.fromRGB(235, 235, 240) or common.color.tile
		rayBtn.TextColor3 = isOn and Color3.fromRGB(14, 14, 16) or common.color.textSoft
		rayStroke.Color = isOn and common.color.white or common.color.stroke
	end
	local function refreshRedBtn()
		local isOn = not (shared.options and shared.options.reducer == false)
		redBtn.Text = lt(isOn and 'reducer: on' or 'reducer: off')
		redBtn.BackgroundColor3 = isOn and Color3.fromRGB(235, 235, 240) or common.color.tile
		redBtn.TextColor3 = isOn and Color3.fromRGB(14, 14, 16) or common.color.textSoft
		redStroke.Color = isOn and common.color.white or common.color.stroke
	end
	refreshRayBtn()
	refreshRedBtn()

	rayBtn.MouseButton1Click:Connect(function()
		shared.options = shared.options or {}
		local nextVal = not (shared.options.individualRaycast == true)
		shared.options.individualRaycast = nextVal
		refreshRayBtn()
		if shared.sendAddonAction then
			shared.sendAddonAction('settings', {op = 'setIndividualRaycast', value = nextVal})
		end
		if fixtureEngine and fixtureEngine.refreshAll then
			fixtureEngine.refreshAll()
		end
	end)

	redBtn.MouseButton1Click:Connect(function()
		shared.options = shared.options or {}
		local nextVal = (shared.options.reducer == false)
		shared.options.reducer = nextVal
		local redEng = shared.reducer
		if not redEng then
			local rm = script.Parent and script.Parent:FindFirstChild('Reducer')
			if rm then redEng = require(rm) end
		end
		if redEng and redEng.setEnabled then
			redEng.setEnabled(nextVal, shared.kitFolder, fixtureEngine)
		end
		refreshRedBtn()
		if shared.sendAddonAction then
			shared.sendAddonAction('settings', {op = 'setReducer', value = nextVal})
		end
		if fixtureEngine and fixtureEngine.refreshAll then
			fixtureEngine.refreshAll()
		end
	end)

	impBtn.MouseButton1Click:Connect(function()

		local fiMod = script.Parent and script.Parent:FindFirstChild('FluxImporter')
		if not fiMod then
			modalHost:openAlert(tc(lt('import failed')), lt('importer module was not found.'))
			return
		end
		local fi = require(fiMod)
		fi.init(shared, common, fixtureEngine)
		local ok, msg = fi.runImport()
		modalHost:closeTop(true)
		if ok and ctrl and ctrl.refresh then
			ctrl.refresh()
		end
		modalHost:openAlert(tc(lt(ok and 'import complete' or 'import failed')), msg)
	end)

	local contentArea = Instance.new('Frame')
	contentArea.Position = UDim2.fromOffset(14, 104)
	contentArea.Size = UDim2.new(1, -28, 1, -114)
	contentArea.BackgroundTransparency = 1
	contentArea.ZIndex = 7
	contentArea.Parent = hero

	local function applyCollapseState()
		if headerCollapsed then
			topBar.Size = UDim2.new(1, -28, 0, 34)
			contentArea.Position = UDim2.fromOffset(14, 50)
			contentArea.Size = UDim2.new(1, -28, 1, -60)
			statsLbl.Visible = false
			btnHolder.Visible = false
			collapseBtn.Text = 'v'
			heroTitle.Text = (activeSection == 'docs') and ('BLUR v1 - ' .. lt('documentation (click v for tools)')) or ('BLUR v1 - ' .. lt('credits (click v for tools)'))
			heroTitle.Size = UDim2.new(1, -56, 0, 22)
		else
			topBar.Size = UDim2.new(1, -28, 0, 86)
			contentArea.Position = UDim2.fromOffset(14, 104)
			contentArea.Size = UDim2.new(1, -28, 1, -114)
			statsLbl.Visible = true
			btnHolder.Visible = true
			collapseBtn.Text = '^'
			heroTitle.Text = 'BLUR v1 - ' .. string.upper(lt('console'))
			heroTitle.Size = UDim2.new(0, 240, 0, 24)
		end
	end
	collapseBtn.MouseButton1Click:Connect(function()
		headerCollapsed = not headerCollapsed
		applyCollapseState()
	end)

	local creditsScroll = Instance.new('ScrollingFrame')
	creditsScroll.Size = UDim2.fromScale(1, 1)
	creditsScroll.BackgroundColor3 = common.color.bar
	creditsScroll.BorderSizePixel = 0
	creditsScroll.ScrollBarThickness = 5
	creditsScroll.ScrollBarImageColor3 = common.color.white
	creditsScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	creditsScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	creditsScroll.ZIndex = 7
	creditsScroll.Parent = contentArea
	makeCorner(creditsScroll, 12)
	makeStroke(creditsScroll, common.color.stroke, 2, 0.15)

	local pad = Instance.new('UIPadding')
	pad.PaddingTop = UDim.new(0, 14)
	pad.PaddingBottom = UDim.new(0, 14)
	pad.PaddingLeft = UDim.new(0, 16)
	pad.PaddingRight = UDim.new(0, 16)
	pad.Parent = creditsScroll

	local creditsText = table.concat({
		"BLUR v1 - " .. string.upper(lt('about & credits')),
		"",
		lt("Blur v1 isn't the work of a single person, it was built with the help of everyone who contributed along the way to make this possible, and we truly thank all of them."),
		"",
		string.upper(lt('core team & contributors')),
		"• Kinosaki - " .. lt('Main Developer, UI Designer'),
		"• Ballonfire - " .. lt('Developer, Modeler'),
		"• Heath - " .. lt('Modeler, Pyro'),
		"• Light - " .. lt('Gobos, Modeler'),
		"• Cuynm - " .. lt('Pyro'),
		"",
		string.upper(lt('beta testers')),
		lt('A huge thank-you to our beta testers for hunting down bugs and helping close loopholes before release:'),
		"• Max - " .. lt('Beta Tester'),
		"• Chuly - " .. lt('Beta Tester'),
		"• Lowland - " .. lt('Beta Tester'),
		"• Stor - " .. lt('Beta Tester'),
		"",
		string.upper(lt('assets & license')),
		"• " .. lt('Omega FWS (Open-Source Firework System) - integrated locally with Aerial, Comet & Mine effects and numbered launcher pads.'),
		"• " .. lt('UI Icons sourced from Flaticon (flaticon.com).'),
		"• " .. lt('3D fixture models built in Blender using public stage-lighting engineering dimensions.'),
		"• " .. lt('Released free and open-source under GNU General Public License v3.0 (GPL-3.0).'),
		"",
		lt('Thank you to everyone whose collective effort made Blur v1 possible.'),
		"",
		lt('Love, Blur') .. " ❤️",
	}, "\n")

	local bodyLbl = Instance.new('TextLabel')
	bodyLbl.Size = UDim2.new(1, 0, 0, 0)
	bodyLbl.AutomaticSize = Enum.AutomaticSize.Y
	bodyLbl.BackgroundTransparency = 1
	bodyLbl.FontFace = common.font.regular
	bodyLbl.Text = creditsText
	bodyLbl.TextColor3 = common.color.textSoft
	bodyLbl.TextSize = 15
	bodyLbl.TextWrapped = true
	bodyLbl.TextXAlignment = Enum.TextXAlignment.Left
	bodyLbl.TextYAlignment = Enum.TextYAlignment.Top
	bodyLbl.LineHeight = 1.25
	bodyLbl.ZIndex = 8
	bodyLbl.Parent = creditsScroll

	local docsWrap = Instance.new('Frame')
	docsWrap.Size = UDim2.fromScale(1, 1)
	docsWrap.BackgroundTransparency = 1
	docsWrap.Visible = false
	docsWrap.ZIndex = 7
	docsWrap.Parent = contentArea

	local dispWrap = Instance.new('ScrollingFrame')
	dispWrap.Size = UDim2.fromScale(1, 1)
	dispWrap.BackgroundTransparency = 1
	dispWrap.BorderSizePixel = 0
	dispWrap.ScrollBarThickness = 5
	dispWrap.Visible = false
	dispWrap.ZIndex = 7
	dispWrap.Parent = contentArea

	local function buildDisplayConfig()
		for _, ch in dispWrap:GetChildren() do ch:Destroy() end
		local curScale = (ctrl and ctrl.canvasScale) or 1.0
		local barHidden = (ctrl and ctrl.topBarHidden == true) or false

		local function mkRow(y, h)
			local f = Instance.new('Frame')
			f.Position = UDim2.fromOffset(0, y)
			f.Size = UDim2.new(1, -10, 0, h)
			f.BackgroundColor3 = common.color.bar
			f.BorderSizePixel = 0
			f.ZIndex = 8
			f.Parent = dispWrap
			makeCorner(f, 12)
			makeStroke(f, common.color.strokeDim, 1)
			return f
		end
		local function mkBtn(parent, x, y, w, h, txt, active, fn)
			local b = Instance.new('TextButton')
			b.Position = UDim2.fromOffset(x, y)
			b.Size = UDim2.fromOffset(w, h)
			b.BackgroundColor3 = active and common.color.tileHover or common.color.black
			b.AutoButtonColor = false
			b.FontFace = active and common.font.semiBold or common.font.regular
			b.Text = txt
			b.TextColor3 = active and common.color.white or common.color.textDim
			b.TextSize = 14
			b.ZIndex = 9
			b.Parent = parent
			makeCorner(b, 8)
			makeStroke(b, active and common.color.white or common.color.strokeDim, 1)
			b.MouseButton1Click:Connect(fn)
			return b
		end

		local r1 = mkRow(4, 58)
		local sLbl = Instance.new('TextLabel')
		sLbl.Position = UDim2.fromOffset(14, 0)
		sLbl.Size = UDim2.fromOffset(290, 58)
		sLbl.BackgroundTransparency = 1
		sLbl.FontFace = common.font.regular
		sLbl.Text = string.format('canvas scale (0.5x - 3.0x):  %.1fx', curScale)
		sLbl.TextColor3 = common.color.white
		sLbl.TextSize = 15
		sLbl.TextXAlignment = Enum.TextXAlignment.Left
		sLbl.ZIndex = 9
		sLbl.Parent = r1
		mkBtn(r1, 320, 11, 74, 36, '- 0.1x', false, function()
			if ctrl and ctrl.setCanvasScale then ctrl.setCanvasScale(curScale - 0.1) end
			buildDisplayConfig()
		end)
		mkBtn(r1, 402, 11, 74, 36, '+ 0.1x', false, function()
			if ctrl and ctrl.setCanvasScale then ctrl.setCanvasScale(curScale + 0.1) end
			buildDisplayConfig()
		end)
		mkBtn(r1, 484, 11, 90, 36, '1.0x reset', math.abs(curScale - 1.0) < 0.05, function()
			if ctrl and ctrl.setCanvasScale then ctrl.setCanvasScale(1.0) end
			buildDisplayConfig()
		end)

		local r2 = mkRow(70, 58)
		local bLbl = Instance.new('TextLabel')
		bLbl.Position = UDim2.fromOffset(14, 0)
		bLbl.Size = UDim2.fromOffset(290, 58)
		bLbl.BackgroundTransparency = 1
		bLbl.FontFace = common.font.regular
		bLbl.Text = 'top navigation bar'
		bLbl.TextColor3 = common.color.white
		bLbl.TextSize = 15
		bLbl.TextXAlignment = Enum.TextXAlignment.Left
		bLbl.ZIndex = 9
		bLbl.Parent = r2
		mkBtn(r2, 320, 11, 170, 36, barHidden and 'top bar: hidden' or 'top bar: visible', not barHidden, function()
			if ctrl and ctrl.setTopBarHidden then ctrl.setTopBarHidden(not barHidden) end
			buildDisplayConfig()
		end)

		local page = ctrl and ctrl.getActivePage and ctrl.getActivePage()
		local wins = (page and page.windows) or {}
		local hdrL = Instance.new('TextLabel')
		hdrL.Position = UDim2.fromOffset(4, 140)
		hdrL.Size = UDim2.new(1, -8, 0, 22)
		hdrL.BackgroundTransparency = 1
		hdrL.FontFace = common.font.regular
		hdrL.Text = `active page blocks & pools ({#wins})`
		hdrL.TextColor3 = common.color.textDim
		hdrL.TextSize = 13
		hdrL.TextXAlignment = Enum.TextXAlignment.Left
		hdrL.ZIndex = 8
		hdrL.Parent = dispWrap

		local curY = 168
		for _, w in ipairs(wins) do
			local rw = mkRow(curY, 46)
			local wl = Instance.new('TextLabel')
			wl.Position = UDim2.fromOffset(14, 0)
			wl.Size = UDim2.fromOffset(280, 46)
			wl.BackgroundTransparency = 1
			wl.FontFace = common.font.regular
			wl.Text = `{w.name or w.kind} ({w.kind})`
			wl.TextColor3 = common.color.white
			wl.TextSize = 14
			wl.TextXAlignment = Enum.TextXAlignment.Left
			wl.TextTruncate = Enum.TextTruncate.AtEnd
			wl.ZIndex = 9
			wl.Parent = rw

			local meta = common.windowMeta and common.windowMeta[w.kind] or {minW = 2, minH = 1}
			mkBtn(rw, 310, 7, 40, 32, 'w-', false, function()
				w.w = math.max(meta.minW or 2, (w.w or 2) - 1)
				shared.commitShowfile()
				buildDisplayConfig()
			end)
			local wVal = Instance.new('TextLabel')
			wVal.Position = UDim2.fromOffset(354, 0)
			wVal.Size = UDim2.fromOffset(46, 46)
			wVal.BackgroundTransparency = 1
			wVal.FontFace = common.font.mono
			wVal.Text = `w:{w.w or 2}`
			wVal.TextColor3 = common.color.textSoft
			wVal.TextSize = 13
			wVal.ZIndex = 9
			wVal.Parent = rw
			mkBtn(rw, 404, 7, 40, 32, 'w+', false, function()
				w.w = math.min(16, (w.w or 2) + 1)
				shared.commitShowfile()
				buildDisplayConfig()
			end)

			mkBtn(rw, 470, 7, 40, 32, 'h-', false, function()
				w.h = math.max(meta.minH or 1, (w.h or 1) - 1)
				shared.commitShowfile()
				buildDisplayConfig()
			end)
			local hVal = Instance.new('TextLabel')
			hVal.Position = UDim2.fromOffset(514, 0)
			hVal.Size = UDim2.fromOffset(46, 46)
			hVal.BackgroundTransparency = 1
			hVal.FontFace = common.font.mono
			hVal.Text = `h:{w.h or 1}`
			hVal.TextColor3 = common.color.textSoft
			hVal.TextSize = 13
			hVal.ZIndex = 9
			hVal.Parent = rw
			mkBtn(rw, 564, 7, 40, 32, 'h+', false, function()
				w.h = math.min(10, (w.h or 1) + 1)
				shared.commitShowfile()
				buildDisplayConfig()
			end)

			curY += 52
		end
		dispWrap.CanvasSize = UDim2.fromOffset(0, curY + 12)
	end

	local function setSection(secName)
		activeSection = secName
		local isCred = (secName == 'credits')
		local isDocs = (secName == 'docs')
		local isDisp = (secName == 'display')
		creditsScroll.Visible = isCred
		docsWrap.Visible = isDocs
		dispWrap.Visible = isDisp
		credTabBtn.BackgroundColor3 = isCred and common.color.white or common.color.tile
		credTabBtn.TextColor3 = isCred and common.color.black or common.color.textSoft
		credTabStroke.Color = isCred and common.color.white or common.color.stroke
		docTabBtn.BackgroundColor3 = isDocs and common.color.white or common.color.tile
		docTabBtn.TextColor3 = isDocs and common.color.black or common.color.textSoft
		docTabStroke.Color = isDocs and common.color.white or common.color.stroke
		dispTabBtn.BackgroundColor3 = isDisp and common.color.white or common.color.tile
		dispTabBtn.TextColor3 = isDisp and common.color.black or common.color.textSoft
		dispTabStroke.Color = isDisp and common.color.white or common.color.stroke
		if isDocs and not docsBuilt then
			docsBuilt = true
			local dMod = script.Parent and script.Parent:FindFirstChild('Docs')
			if dMod then
				local dEng = require(dMod)
				docsHandle = dEng.render(docsWrap, common, lt, {
					initialTopic = initialOpts.topic,
					helpKey = initialOpts.helpKey,
				})
			end
		elseif isDocs and docsHandle and docsHandle.openTopic and initialOpts.topic then
			docsHandle.openTopic(initialOpts.topic, initialOpts.helpKey)
		elseif isDisp then
			buildDisplayConfig()
		end
		applyCollapseState()
	end
	setSection(activeSection)

	credTabBtn.MouseButton1Click:Connect(function() setSection('credits') end)
	docTabBtn.MouseButton1Click:Connect(function() setSection('docs') end)
	dispTabBtn.MouseButton1Click:Connect(function() setSection('display') end)

	if shared and shared.on then
		local unsub = shared.on('addonsChanged', function(sys)
			if sys == 'settings' then
				refreshRayBtn()
				refreshRedBtn()
			end
		end)
		modal.cleanup = function()
			if unsub then unsub() end
		end
	end
end

addonsUi.openSettingsModal = addonsUi.openAboutModal

return addonsUi
