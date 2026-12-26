--[[
  the 16x8 grid workspace where you draw, move, copy, and delete windows ! uses
  surgical incremental updates (refresh(op)) so adding, editing, or deleting a window
  or slot only touches that single window in under a millisecond
]]
local userInput = game:GetService('UserInputService')
local runService = game:GetService('RunService')

local canvasMod = {}

local shared = nil
local common = nil
local windowMod = nil

function canvasMod.init(sharedMod, commonMod, winMod)
	shared = sharedMod
	common = commonMod
	windowMod = winMod
end

local function makeCorner(p, r)
	local c = Instance.new('UICorner')
	c.CornerRadius = UDim.new(0, r or 14)
	c.Parent = p
	return c
end

local function makeStroke(p, col, thick, trans)
	local s = Instance.new('UIStroke')
	s.Color = col or common.color.white
	s.Thickness = thick or 1
	s.Transparency = trans or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	s.Parent = p
	return s
end

local function checkPlacementValid(page, kind, x, y, w, h, ignoreWinId)
	local meta = common.windowMeta[kind] or {minW = 2, minH = 1}
	if w < meta.minW or h < meta.minH then
		return false
	end
	if x < 0 or y < 0 or (x + w) > common.grid.cols or (y + h) > common.grid.rows then
		return false
	end
	for _, win in (page and page.windows or {}) do
		if win.id ~= ignoreWinId then
			local overlapX = x < (win.x + win.w) and (x + w) > win.x
			local overlapY = y < (win.y + win.h) and (y + h) > win.y
			if overlapX and overlapY then
				return false
			end
		end
	end
	return true
end

function canvasMod.mount(board, modalHost, hooks)
	local obj = {
		renderedWindows = {},
		drawState = nil,
	}

	local containerW = 1572
	local containerH = 892
	local cellW = containerW / common.grid.cols
	local cellH = containerH / common.grid.rows

	local area = Instance.new('Frame')
	area.Name = 'canvasArea'
	area.Position = UDim2.fromOffset(14, 94)
	area.Size = UDim2.fromOffset(containerW, containerH)
	area.BackgroundColor3 = common.color.canvas
	area.BorderSizePixel = 0
	area.ClipsDescendants = true
	area.Active = true
	area.ZIndex = 2
	area.Parent = board
	makeCorner(area, 22)
	makeStroke(area, common.color.stroke, 2.5, 0.1)
	obj.area = area

	local wallpaperClip = Instance.new('Frame')
	wallpaperClip.Name = 'wallpaperClip'
	wallpaperClip.AnchorPoint = Vector2.new(0.5, 0.5)
	wallpaperClip.Position = UDim2.fromScale(0.5, 0.5)
	wallpaperClip.Size = UDim2.fromScale(1, 1)
	wallpaperClip.BackgroundTransparency = 1
	wallpaperClip.BorderSizePixel = 0
	wallpaperClip.ClipsDescendants = true
	wallpaperClip.Visible = false
	wallpaperClip.ZIndex = 2
	wallpaperClip.Parent = area

	local wallpaper = Instance.new('ImageLabel')
	wallpaper.Name = 'wallpaper'
	wallpaper.AnchorPoint = Vector2.new(0.5, 0.5)
	wallpaper.Position = UDim2.fromScale(0.5, 0.5)
	wallpaper.Size = UDim2.fromScale(1, 1)
	wallpaper.BackgroundTransparency = 1
	wallpaper.ScaleType = Enum.ScaleType.Crop
	wallpaper.Image = shared.options.wallpaper or ''
	wallpaper.ImageTransparency = shared.options.wallpaperTransparency or 0.65
	wallpaper.ZIndex = 2
	wallpaper.Parent = wallpaperClip
	obj.wallpaper = wallpaper
	wallpaperClip.Visible = wallpaper.Image ~= ''

	local gradOverlay = Instance.new('Frame')
	gradOverlay.Name = 'uiGradientOverlay'
	gradOverlay.Size = UDim2.fromScale(1, 1)
	gradOverlay.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	gradOverlay.BackgroundTransparency = 0.55
	gradOverlay.BorderSizePixel = 0
	gradOverlay.ZIndex = 2
	gradOverlay.Parent = area
	local uiGrad = Instance.new('UIGradient')
	uiGrad.Name = 'gradient'
	uiGrad.Rotation = 90
	uiGrad.Color = ColorSequence.new(Color3.fromRGB(0, 0, 0), Color3.fromRGB(0, 0, 0))
	uiGrad.Parent = gradOverlay
	obj.gradOverlay = gradOverlay

	local dotsLayer = Instance.new('Frame')
	dotsLayer.Name = 'dots'
	dotsLayer.Size = UDim2.fromScale(1, 1)
	dotsLayer.BackgroundTransparency = 1
	dotsLayer.ZIndex = 3
	dotsLayer.Parent = area

	local dotsList = {}
	for r = 1, common.grid.rows - 1 do
		for c = 1, common.grid.cols - 1 do
			local dot = Instance.new('Frame')
			dot.AnchorPoint = Vector2.new(0.5, 0.5)
			dot.Position = UDim2.fromOffset(math.round(c * cellW), math.round(r * cellH))
			dot.Size = UDim2.fromOffset(4, 4)
			dot.BackgroundColor3 = common.color.dot
			dot.BorderSizePixel = 0
			dot.ZIndex = 3
			dot.Parent = dotsLayer
			makeCorner(dot, 2)
			table.insert(dotsList, dot)
		end
	end

	local tintPalette = {
		white = Color3.fromRGB(255, 255, 255),
		cyan = Color3.fromRGB(90, 220, 255),
		purple = Color3.fromRGB(190, 120, 255),
		gold = Color3.fromRGB(255, 220, 100),
		red = Color3.fromRGB(255, 95, 110),
	}

	function obj.applyTheme()
		local ts = shared.themeState or {}
		local imgUrl = shared.options.wallpaper or ''
		local brightPct = ts.overlayBrightness
		if brightPct == nil then
			brightPct = math.round((1 - (shared.options.wallpaperTransparency or 0.65)) * 100)
		end
		brightPct = math.clamp(tonumber(brightPct) or 35, 0, 100)
		local scalePct = math.clamp(tonumber(ts.overlayScale) or 100, 25, 250)
		local scaleMode = ts.overlayScaleMode or 'crop'
		local tintKey = ts.overlayTint or 'white'
		local dotOp = math.clamp(tonumber(ts.gridDotOpacity) or 100, 0, 100)
		local bgBright = math.clamp(tonumber(ts.canvasBrightness) or 0, 0, 100)

		local bgByte = math.round(bgBright * 0.36)
		area.BackgroundColor3 = Color3.fromRGB(bgByte, bgByte, math.min(255, bgByte + 2))

		local wg = ts.wallpaperGif
		local isGifWp = (type(wg) == 'table' and type(wg.sheets) == 'table' and #wg.sheets > 0)

		local sc = scalePct / 100
		if isGifWp then
			wallpaperClip.Size = UDim2.fromScale(sc, sc)
			wallpaperClip.Visible = true
			wallpaper.Visible = true
			wallpaper.AnchorPoint = Vector2.new(0, 0)
			wallpaper.ScaleType = Enum.ScaleType.Stretch
		else
			wallpaperClip.Size = UDim2.fromScale(sc, sc)
			wallpaper.AnchorPoint = Vector2.new(0.5, 0.5)
			wallpaper.Position = UDim2.fromScale(0.5, 0.5)
			wallpaper.ImageRectOffset = Vector2.zero
			wallpaper.ImageRectSize = Vector2.zero
			wallpaper.Image = imgUrl
			wallpaperClip.Visible = imgUrl ~= ''
			wallpaper.Visible = imgUrl ~= ''
			if scaleMode == 'tile' then
				wallpaper.ScaleType = Enum.ScaleType.Tile
				wallpaper.Size = UDim2.fromScale(1, 1)
				wallpaper.TileSize = UDim2.fromOffset(math.max(64, math.round(320 * sc)), math.max(64, math.round(320 * sc)))
			else
				if scaleMode == 'stretch' then
					wallpaper.ScaleType = Enum.ScaleType.Stretch
				elseif scaleMode == 'fit' then
					wallpaper.ScaleType = Enum.ScaleType.Fit
				else
					wallpaper.ScaleType = Enum.ScaleType.Crop
				end
				wallpaper.Size = UDim2.fromScale(1, 1)
			end
		end

		wallpaper.ImageTransparency = math.clamp(1 - brightPct / 100, 0, 1)

		local tintCol = tintPalette[tintKey]
		if tintKey == 'accent' and type(ts.accent) == 'table' then
			tintCol = Color3.fromRGB(ts.accent[1] or 255, ts.accent[2] or 255, ts.accent[3] or 255)
		end
		wallpaper.ImageColor3 = tintCol or Color3.fromRGB(255, 255, 255)

		local dotTrans = math.clamp(1 - dotOp / 100, 0, 1)

		local gOn = ts.gradientEnabled == true
		local gOp = math.clamp(tonumber(ts.gradientOpacity) or 35, 0, 100)
		local gRot = tonumber(ts.gradientRotation) or 90
		local c1 = ts.gradientColor1 or {0, 0, 0}
		local c2 = ts.gradientColor2 or {14, 14, 16}
		gradOverlay.Visible = gOn and gOp > 0
		gradOverlay.BackgroundTransparency = math.clamp(1 - gOp / 100, 0, 1)
		uiGrad.Rotation = gRot
		uiGrad.Color = ColorSequence.new(
			Color3.fromRGB(c1[1] or 0, c1[2] or 0, c1[3] or 0),
			Color3.fromRGB(c2[1] or 14, c2[2] or 14, c2[3] or 16)
		)
		for _, dot in dotsList do
			dot.BackgroundTransparency = dotTrans
		end
	end

	shared.on('themeChanged', function()
		obj.applyTheme()
	end)

	local gifBgConn = runService.RenderStepped:Connect(function()
		if not area.Visible or not wallpaperClip.Visible then return end
		local ts = shared.themeState
		local wg = ts and ts.wallpaperGif
		if type(wg) ~= 'table' or type(wg.sheets) ~= 'table' or #wg.sheets == 0 then return end
		local totalDur = 0
		local durs = {}
		for idx, sh in ipairs(wg.sheets) do
			local fps = math.max(tonumber(sh.fps) or 15, 1)
			local frames = math.max(tonumber(sh.frames) or 1, 1)
			local d = frames / fps
			durs[idx] = d
			totalDur += d
		end
		if totalDur <= 0 then return end
		local t = os.clock() % totalDur
		local sheet = wg.sheets[1]
		for idx, cand in ipairs(wg.sheets) do
			if t <= durs[idx] then sheet = cand; break end
			t -= durs[idx]
		end
		if not sheet then return end
		local fps = math.max(tonumber(sheet.fps) or 15, 1)
		local frames = math.max(tonumber(sheet.frames) or 1, 1)
		local fpr = math.max(tonumber(sheet.fpr) or 4, 1)
		local rows = math.max(1, tonumber(sheet.rows) or math.ceil(frames / fpr))
		local fIdx = math.floor(t * fps) % frames
		local col = fIdx % fpr
		local row = math.floor(fIdx / fpr)
		wallpaper.Image = tostring(sheet.image or sheet.id or '')
		local sw = tonumber(sheet.sheetW)
		local shPx = tonumber(sheet.sheetH)
		if sw and sw > 0 and shPx and shPx > 0 then
			local cw = sw / fpr
			local ch = shPx / rows
			wallpaper.Position = UDim2.fromScale(0, 0)
			wallpaper.Size = UDim2.fromScale(1, 1)
			wallpaper.ImageRectOffset = Vector2.new(col * cw, row * ch)
			wallpaper.ImageRectSize = Vector2.new(cw, ch)
		else
			wallpaper.ImageRectOffset = Vector2.zero
			wallpaper.ImageRectSize = Vector2.zero
			wallpaper.Position = UDim2.fromScale(-col, -row)
			wallpaper.Size = UDim2.fromScale(fpr, rows)
		end
	end)
	area.Destroying:Connect(function()
		if gifBgConn then gifBgConn:Disconnect() end
	end)

	local bgCatcher = Instance.new('TextButton')
	bgCatcher.Name = 'bgCatcher'
	bgCatcher.Size = UDim2.fromScale(1, 1)
	bgCatcher.BackgroundTransparency = 1
	bgCatcher.Text = ''
	bgCatcher.AutoButtonColor = false
	bgCatcher.ZIndex = 4
	bgCatcher.Parent = area

	local winLayer = Instance.new('Frame')
	winLayer.Name = 'windows'
	winLayer.Size = UDim2.fromScale(1, 1)
	winLayer.BackgroundTransparency = 1
	winLayer.ZIndex = 10
	winLayer.Parent = area

	local drawRect = Instance.new('Frame')
	drawRect.Name = 'drawRect'
	drawRect.BackgroundColor3 = common.color.validFill
	drawRect.BackgroundTransparency = 0.2
	drawRect.BorderSizePixel = 0
	drawRect.Visible = false
	drawRect.ZIndex = 25
	drawRect.Parent = area
	makeCorner(drawRect, 14)
	local drawStroke = makeStroke(drawRect, common.color.white, 3)

	local drawCatcher = Instance.new('TextButton')
	drawCatcher.Name = 'drawCatcher'
	drawCatcher.Size = UDim2.fromScale(1, 1)
	drawCatcher.BackgroundTransparency = 1
	drawCatcher.Text = ''
	drawCatcher.AutoButtonColor = false
	drawCatcher.Visible = false
	drawCatcher.ZIndex = 26
	drawCatcher.Parent = area

	local function screenToCell(screenX, screenY)
		local relX = (screenX - area.AbsolutePosition.X) / math.max(1, area.AbsoluteSize.X)
		local relY = (screenY - area.AbsolutePosition.Y) / math.max(1, area.AbsoluteSize.Y)
		local cx = math.clamp(math.floor(relX * common.grid.cols), 0, common.grid.cols - 1)
		local cy = math.clamp(math.floor(relY * common.grid.rows), 0, common.grid.rows - 1)
		return cx, cy
	end

	local dragging = false
	local startCellX, startCellY = 0, 0
	local stopDragTracking = nil

	local function updateDrawPreview(fromSync)
		local ds = obj.drawState
		if not ds or not ds.rect then
			drawRect.Visible = false
			if hooks.onDrawChanged then hooks.onDrawChanged(ds) end
			if not fromSync and (shared.displayMode or 'extend') == 'duplicate' then
				shared.emit('canvasDrawSync', obj, ds)
			end
			return
		end
		local page = hooks.getActivePage and hooks.getActivePage() or shared.getActivePage()
		local r = ds.rect
		local ignoreId = ds.mode == 'move' and ds.sourceWin and ds.sourceWin.id or nil
		ds.valid = checkPlacementValid(page, ds.kind, r.x, r.y, r.w, r.h, ignoreId)

		drawRect.Visible = true
		drawRect.Position = UDim2.fromOffset(math.round(r.x * cellW) + 3, math.round(r.y * cellH) + 3)
		drawRect.Size = UDim2.fromOffset(math.round(r.w * cellW) - 6, math.round(r.h * cellH) - 6)
		if ds.valid then
			drawRect.BackgroundColor3 = common.color.validFill
			drawStroke.Color = common.color.white
		else
			drawRect.BackgroundColor3 = common.color.redDark
			drawStroke.Color = common.color.red
		end
		if hooks.onDrawChanged then hooks.onDrawChanged(ds) end
		if not fromSync and (shared.displayMode or 'extend') == 'duplicate' then
			shared.emit('canvasDrawSync', obj, ds)
		end
	end

	function obj.cancelDraw(fromSync)
		dragging = false
		if stopDragTracking then
			stopDragTracking()
			stopDragTracking = nil
		end
		obj.drawState = nil
		drawRect.Visible = false
		drawCatcher.Visible = false
		if hooks.onDrawChanged then hooks.onDrawChanged(nil) end
		if not fromSync and (shared.displayMode or 'extend') == 'duplicate' then
			shared.emit('canvasDrawSync', obj, nil)
		end
	end

	function obj.beginDraw(mode, kind, sourceWin, fromSync)
		obj.drawState = {
			mode = mode,
			kind = kind,
			sourceWin = sourceWin,
			rect = mode == 'move' and sourceWin and {x = sourceWin.x, y = sourceWin.y, w = sourceWin.w, h = sourceWin.h} or nil,
			valid = false,
		}
		drawCatcher.Visible = true
		updateDrawPreview(fromSync)
		if not fromSync then shared.emit('tutorialDrawStarted', kind) end
	end

	shared.on('canvasDrawSync', function(sender, syncedDs)
		if sender == obj or (shared.displayMode or 'extend') ~= 'duplicate' then return end
		if syncedDs == nil then
			obj.cancelDraw(true)
		else
			obj.drawState = {
				mode = syncedDs.mode,
				kind = syncedDs.kind,
				sourceWin = syncedDs.sourceWin,
				rect = syncedDs.rect and table.clone(syncedDs.rect) or nil,
				valid = syncedDs.valid,
			}
			drawCatcher.Visible = true
			updateDrawPreview(true)
		end
	end)

	function obj.acceptDraw()
		local ds = obj.drawState
		if not ds or not ds.rect or not ds.valid then
			modalHost:openAlert('invalid placement', 'draw a valid non-overlapping area on the canvas')
			return
		end
		local page = hooks.getActivePage and hooks.getActivePage() or shared.getActivePage()
		if not page then return end
		local targetTabName = hooks.getActiveTabName and hooks.getActiveTabName()
		local targetPageIdx = hooks.getActivePageIndex and hooks.getActivePageIndex() or 1
		if not targetTabName and shared.getActiveTab then
			local t = shared.getActiveTab()
			targetTabName = t and t.name or nil
		end
		if not targetTabName then return end
		local r = ds.rect

		if ds.mode == 'new' then
			local kind = ds.kind
			obj.cancelDraw()
			shared.emit('tutorialDrawAccepted')
			modalHost:openTextInput({
				title = `making a new {kind} window`,
				subtitle = 'input a name for it',
				validate = function(txt)
					if #txt:gsub('%s+', '') == 0 then return false, 'invalid name', "name can't be empty" end
					return true
				end,
				onAccept = function(name)
					local clean = name:gsub('^%s+', ''):gsub('%s+$', '')
					local defCol = (common.windowMeta[kind] and common.windowMeta[kind].defaultColor) or {64, 100, 87}
					modalHost:openColorPicker(`picking a color for a new {kind} window`, defCol, function(hsv)
						local ok = shared.commitShowfileOp({
							op = 'addWindow',
							tabName = targetTabName,
							pageIdx = targetPageIdx,
							window = {
								id = 'win_' .. common.guid():sub(1, 8),
								kind = kind,
								name = clean,
								x = r.x, y = r.y, w = r.w, h = r.h,
								color = hsv,
								slots = {},
							},
						})
						if ok then shared.emit('tutorialWindowCreated') end
						if not ok then
							modalHost:openAlert('invalid placement', 'that canvas area was just taken or removed')
						end
					end)
				end,
			})
		elseif ds.mode == 'move' and ds.sourceWin then
			local srcWinId = ds.sourceWin.id
			obj.cancelDraw()
			local ok = shared.commitShowfileOp({
				op = 'moveWindow',
				winId = srcWinId,
				tabName = targetTabName,
				pageIdx = targetPageIdx,
				x = r.x, y = r.y, w = r.w, h = r.h,
			})
			if not ok then
				modalHost:openAlert('invalid placement', 'that canvas area was just taken or removed')
			end
		elseif ds.mode == 'copy' and ds.sourceWin then
			local srcWinId = ds.sourceWin.id
			local srcSnap = common.deepCopy(ds.sourceWin)
			local kind = ds.kind
			obj.cancelDraw()
			modalHost:openTextInput({
				title = `copying a {kind} window`,
				subtitle = 'input a name for it',
				initial = srcSnap.name,
				validate = function(txt)
					if #txt:gsub('%s+', '') == 0 then return false, 'invalid name', "name can't be empty" end
					return true
				end,
				onAccept = function(name)
					local liveSrc = (shared.findWindowById and shared.findWindowById(srcWinId)) or srcSnap
					local clone = common.deepCopy(liveSrc)
					clone.id = 'win_' .. common.guid():sub(1, 8)
					clone.name = name:gsub('^%s+', ''):gsub('%s+$', '')
					clone.x, clone.y, clone.w, clone.h = r.x, r.y, r.w, r.h
					local ok = shared.commitShowfileOp({
						op = 'addWindow',
						tabName = targetTabName,
						pageIdx = targetPageIdx,
						window = clone,
					})
					if not ok then
						modalHost:openAlert('invalid placement', 'that canvas area was just taken or removed')
					end
				end,
			})
		end
	end

	local function updateDragFromPoint(x, y)
		if not obj.drawState then return end
		local cx, cy = screenToCell(x, y)
		local minX, maxX = math.min(startCellX, cx), math.max(startCellX, cx)
		local minY, maxY = math.min(startCellY, cy), math.max(startCellY, cy)
		obj.drawState.rect = {x = minX, y = minY, w = maxX - minX + 1, h = maxY - minY + 1}
		updateDrawPreview()
	end

	drawCatcher.InputBegan:Connect(function(inp)
		if not obj.drawState then return end
		if inp.UserInputType == Enum.UserInputType.MouseButton2 or inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			startCellX, startCellY = screenToCell(inp.Position.X, inp.Position.Y)
			obj.drawState.rect = {x = startCellX, y = startCellY, w = 1, h = 1}
			updateDrawPreview()

			if stopDragTracking then stopDragTracking() end
			stopDragTracking = common.startDragTracking(area, updateDragFromPoint)
			shared.emit('tutorialDragging', true)
		end
	end)

	userInput.InputEnded:Connect(function(inp)
		if dragging and (inp.UserInputType == Enum.UserInputType.MouseButton2 or inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			if stopDragTracking then
				stopDragTracking()
				stopDragTracking = nil
			end
			shared.emit('tutorialDragging', false, obj.drawState ~= nil and obj.drawState.valid == true)
		end
	end)

	local lastPointerCell = nil
	bgCatcher.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.MouseButton2 then
			lastPointerCell = {screenToCell(inp.Position.X, inp.Position.Y)}
		end
	end)

	local function cellIsFree(page, cx, cy)
		for _, win in (page and page.windows or {}) do
			if cx >= win.x and cx < (win.x + win.w) and cy >= win.y and cy < (win.y + win.h) then
				return false
			end
		end
		return true
	end

	local function hasFreeSpace(page)
		for y = 0, common.grid.rows - 1 do
			for x = 0, common.grid.cols - 2 do
				if checkPlacementValid(page, 'effect', x, y, 2, 1, nil) then
					return true
				end
			end
		end
		return false
	end

	bgCatcher.MouseButton2Click:Connect(function()
		if shared.slotPickMode or obj.drawState then return end
		local page = hooks.getActivePage and hooks.getActivePage() or shared.getActivePage()
		if not page then return end

		if lastPointerCell and not cellIsFree(page, lastPointerCell[1], lastPointerCell[2]) then
			return
		end
		if not hasFreeSpace(page) then
			return
		end
		local lt = shared.locale and shared.locale.t or function(s) return s end
		shared.emit('tutorialGridPickerOpened')
		modalHost:openGridPicker({
			title = lt('new window'),
			subtitle = lt('choose a window kind'),
			items = common.parts.windowKinds(common.windowKinds),
			fillRows = 3,
			onSelect = function(kind)
				obj.beginDraw('new', kind, nil)
			end,
		})
	end)

	local lastPageRef = nil

	local function makeCtx()
		return {
			parent = winLayer,
			cellW = cellW,
			cellH = cellH,
			modalHost = modalHost,
			getActiveTabName = hooks.getActiveTabName,
			getActivePageIndex = hooks.getActivePageIndex,
			startSlotPicker = hooks.startSlotPicker,
			onSlotPicked = hooks.onSlotPicked,
			startWindowMove = function(w) obj.beginDraw('move', w.kind, w) end,
			startWindowCopy = function(w) obj.beginDraw('copy', w.kind, w) end,
			deleteWindow = function(w)
				shared.commitShowfileOp({op = 'deleteWindow', winId = w.id})
			end,
			startSlotTransfer = function(srcWin, srcKey, mode)
				shared.pendingSlotTransfer = {sourceWin = srcWin, sourceWinId = srcWin.id, sourceKind = srcWin.kind, sourceKey = srcKey, mode = mode}
				modalHost:openAlert(`{mode} slot`, `click any empty '+' slot in a {srcWin.kind} window to place it`)
			end,
			completeSlotTransfer = function(dstWin, dstKey)
				local t = shared.pendingSlotTransfer
				if not t then return false end
				if t.mode == 'saveRecorded' and t.kind == dstWin.kind and t.data then
					shared.pendingSlotTransfer = nil
					shared.commitShowfileOp({op = 'setSlot', winId = dstWin.id, slotKey = dstKey, data = t.data, preferEmpty = true})
					return true
				end
				local srcWin = (t.sourceWinId and shared.findWindowById and shared.findWindowById(t.sourceWinId)) or t.sourceWin
				if not srcWin or (t.sourceKind or srcWin.kind) ~= dstWin.kind then return false end
				local srcSlot = srcWin.slots and srcWin.slots[t.sourceKey]
				if not srcSlot then shared.pendingSlotTransfer = nil; return false end
				local oldKey = `{srcWin.id}:{t.sourceKey}`
				local newKey = `{dstWin.id}:{dstKey}`
				if t.mode == 'move' then
					if shared.faderValues[oldKey] ~= nil then
						shared.faderValues[newKey] = shared.faderValues[oldKey]
						shared.faderValues[oldKey] = nil
					end
					if shared.faderErrors[oldKey] ~= nil then
						shared.faderErrors[oldKey] = nil
					end
					if shared.activePositions[oldKey] then
						shared.activePositions[oldKey] = nil
						shared.activePositions[newKey] = true
					end
				end
				shared.pendingSlotTransfer = nil
				shared.commitShowfileOp({
					op = 'transferSlot',
					mode = t.mode,
					srcWinId = srcWin.id,
					srcKey = t.sourceKey,
					dstWinId = dstWin.id,
					dstKey = dstKey,
					data = srcSlot,
				})
				return true
			end,
		}

	end

	-- smart incremental refresh : if only 1 window or slot changed, we only update that 1 window instead of rebuilding the whole page
function obj.refresh(op)
		local page = hooks.getActivePage and hooks.getActivePage() or shared.getActivePage()
		if not page then
			for _, rw in obj.renderedWindows do rw.destroy() end
			table.clear(obj.renderedWindows)
			lastPageRef = nil
			dotsLayer.Visible = false
			return
		end
		dotsLayer.Visible = true

		if type(op) == 'table' and page == lastPageRef then
			local kind = op.op
			if kind == 'deleteWindow' and op.winId then
				for i = #obj.renderedWindows, 1, -1 do
					if obj.renderedWindows[i].winId == op.winId then
						obj.renderedWindows[i].destroy()
						table.remove(obj.renderedWindows, i)
						if obj.drawState then updateDrawPreview() end
						return
					end
				end
				return
			elseif kind == 'addWindow' and type(op.window) == 'table' then
				local found = nil
				for _, w in (page.windows or {}) do
					if w.id == op.window.id then found = w; break end
				end
				if found then
					for _, rw in obj.renderedWindows do
						if rw.winId == found.id then return end
					end
					table.insert(obj.renderedWindows, windowMod.render(found, makeCtx()))
					if obj.drawState then updateDrawPreview() end
				end
				return
			elseif (kind == 'setSlot' or kind == 'patchSlot' or kind == 'updateWindow') and op.winId then
				local targetWin = nil
				for _, w in (page.windows or {}) do
					if w.id == op.winId then targetWin = w; break end
				end
				if targetWin then
					for i, rw in ipairs(obj.renderedWindows) do
						if rw.winId == op.winId then
							rw.destroy()
							obj.renderedWindows[i] = windowMod.render(targetWin, makeCtx())
							return
						end
					end
				end
				return
			elseif kind == 'transferSlot' then
				local ctx = nil
				local function rerenderId(wid)
					if not wid then return end
					for _, w in (page.windows or {}) do
						if w.id == wid then
							for i, rw in ipairs(obj.renderedWindows) do
								if rw.winId == wid then
									rw.destroy()
									ctx = ctx or makeCtx()
									obj.renderedWindows[i] = windowMod.render(w, ctx)
									return
								end
							end
						end
					end
				end
				rerenderId(op.srcWinId)
				if op.dstWinId ~= op.srcWinId then rerenderId(op.dstWinId) end
				return
			end
		end

		for _, rw in obj.renderedWindows do
			rw.destroy()
		end
		table.clear(obj.renderedWindows)
		lastPageRef = page
		obj.applyTheme()

		local ctx = makeCtx()
		for _, win in (page.windows or {}) do
			table.insert(obj.renderedWindows, windowMod.render(win, ctx))
		end

		if obj.drawState then
			updateDrawPreview()
		end
	end

	return obj
end

return canvasMod
