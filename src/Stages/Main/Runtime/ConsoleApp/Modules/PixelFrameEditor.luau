--[[
  click-dynamic pixel frame-by-frame editor for fixtures that actually have pixels ,
  clicking a cell toggles 100/0 right away (with custom dimmer values available too) and
  supports Group Repeat (animate 1 fixture or 2 fixtures and tile that pattern across
  only your selected group)
]]
local pixelEditor = {}

local shared = nil
local common = nil
local fixtureEngine = nil

function pixelEditor.init(sharedMod, commonMod, fixMod)
	shared = sharedMod
	common = commonMod
	fixtureEngine = fixMod
end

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

local function cloneBlankPixelFrame(count)
	local cells = {}
	for i = 1, count do
		cells[i] = {dim = 0, color = nil}
	end
	return {cells = cells}
end

function pixelEditor.open(modalHost, existingSlot, startSlotPicker, onSave)
	local isEdit = (existingSlot ~= nil and type(existingSlot) == 'table')
	local resolvedCount = 16
	local perFixtureCount = 16
	local fixtureModelCount = 1
	local groupSel = (isEdit and existingSlot.group) or (#shared.selections > 0 and common.deepCopy(shared.selections) or nil)
	if groupSel and fixtureEngine and fixtureEngine.resolveSelections then
		local units = fixtureEngine.resolveSelections(shared.resolveGroupSelections(groupSel), false)
		if #units > 0 then
			resolvedCount = math.clamp(#units, 1, 64)
			local byModel = {}
			local order = {}
			for _, u in ipairs(units) do
				local mKey = u.model or '__single__'
				if not byModel[mKey] then
					byModel[mKey] = 0
					table.insert(order, mKey)
				end
				byModel[mKey] += 1
			end
			fixtureModelCount = math.max(1, #order)
			perFixtureCount = math.clamp(byModel[order[1]] or resolvedCount, 1, 64)
		end
	end

	local draft
	if isEdit and type(existingSlot.frames) == 'table' and #existingSlot.frames > 0 then
		draft = common.deepCopy(existingSlot)
		draft.kind = 'pixelFrames'
		draft.groupRepeat = tonumber(draft.groupRepeat) or 1
		draft.perFixtureCount = tonumber(draft.perFixtureCount) or perFixtureCount
		local targetCells = (draft.groupRepeat == 0) and resolvedCount or math.clamp(draft.perFixtureCount * draft.groupRepeat, 1, 64)
		draft.cellCount = math.clamp(tonumber(draft.cellCount) or targetCells, 1, 64)
	else

		local defRepeat = 1
		local defCells = math.clamp(perFixtureCount * defRepeat, 1, 64)
		draft = {
			kind = 'pixelFrames',
			name = nil,
			fps = 8,
			fpsFader = nil,
			loop = true,
			groupRepeat = defRepeat,
			perFixtureCount = perFixtureCount,
			cellCount = defCells,
			group = groupSel,
			frames = {cloneBlankPixelFrame(defCells)},
		}
	end

	local function syncDraftCellCount()
		local rep = tonumber(draft.groupRepeat) or 1
		local target = (rep == 0) and resolvedCount or math.clamp((draft.perFixtureCount or perFixtureCount) * rep, 1, 64)
		draft.cellCount = target
		for _, fr in ipairs(draft.frames) do
			fr.cells = fr.cells or {}
			for i = 1, target do
				fr.cells[i] = fr.cells[i] or {dim = 0, color = nil}
			end
		end
	end
	syncDraftCellCount()

	local activeFrameIdx = 1
	local paintColor = nil

	local function openSelf(noAnim)
		local modal = modalHost:openCustom({
			title = isEdit and 'edit pixel frame effect' or 'new pixel frame-by-frame effect',
			subtitle = `Group Repeat: {(draft.groupRepeat == 0) and 'All' or (tostring(draft.groupRepeat) .. ' Fixture(s)')}  |  left-click: toggle 0 <-> 100  |  right-click: custom dimmer & color`,
			width = 960,
			height = 660,
			noAnim = noAnim,
			actions = {
				{kind = 'close'},
				{
					kind = 'accept',
					tooltip = 'save pixel frame effect',
					onClick = function()
						local finalName = (draft.name and #draft.name:gsub('%s+', '') > 0) and draft.name or 'Pixel Frames'
						modalHost:closeTop()
						if onSave then onSave(finalName, common.deepCopy(draft)) end
					end,
				},
			},
		})
		local cellCount = draft.cellCount
		local body = modal.body
		local curFrame = draft.frames[activeFrameIdx] or draft.frames[1]

		local topBar = Instance.new('Frame')
		topBar.Size = UDim2.new(1, 0, 0, 44)
		topBar.BackgroundTransparency = 1
		topBar.ZIndex = 6
		topBar.Parent = body
		local topList = Instance.new('UIListLayout')
		topList.FillDirection = Enum.FillDirection.Horizontal
		topList.Padding = UDim.new(0, 8)
		topList.SortOrder = Enum.SortOrder.LayoutOrder
		topList.Parent = topBar

		local repBtn = Instance.new('TextButton')
		repBtn.LayoutOrder = 0
		repBtn.Size = UDim2.fromOffset(118, 36)
		repBtn.BackgroundColor3 = common.color.white
		repBtn.AutoButtonColor = false
		repBtn.FontFace = common.font.bold
		repBtn.Text = (draft.groupRepeat == 0) and 'Repeat: All' or `Group: {draft.groupRepeat}x`
		repBtn.TextColor3 = common.color.black
		repBtn.TextSize = 13
		repBtn.ZIndex = 7
		repBtn.Parent = topBar
		makeCorner(repBtn, 9)
		repBtn.MouseButton1Click:Connect(function()
			local order = {1, 2, 3, 4, 0}
			local curIdx = table.find(order, draft.groupRepeat or 1) or 1
			draft.groupRepeat = order[(curIdx % #order) + 1]
			syncDraftCellCount()
			modalHost:closeTop(true)
			openSelf(true)
		end)
		topList.SortOrder = Enum.SortOrder.LayoutOrder
		topList.Parent = topBar

		local function topBtn(order, text, w, bg, fg, fn)
			local b = Instance.new('TextButton')
			b.LayoutOrder = order
			b.Size = UDim2.fromOffset(w, 38)
			b.BackgroundColor3 = bg or common.color.tile
			b.AutoButtonColor = false
			b.FontFace = common.font.semiBold
			b.Text = text
			b.TextColor3 = fg or common.color.white
			b.TextSize = 13
			b.ZIndex = 7
			b.Parent = topBar
			makeCorner(b, 9)
			makeStroke(b, common.color.stroke, 1, 0.3)
			b.MouseButton1Click:Connect(fn)
			return b
		end

		topBtn(1, draft.name and ('Name: ' .. draft.name) or 'Set Name', 130, common.color.tile, common.color.white, function()
			modalHost:openTextInput({
				title = 'pixel effect name',
				initial = draft.name or '',
				onAccept = function(t)
					draft.name = t
					modalHost:closeTop(true); openSelf(true)
				end,
			})
		end)
		topBtn(2, `< Frame {activeFrameIdx}/{#draft.frames} >`, 132, common.color.black, common.color.white, function()
			activeFrameIdx = (activeFrameIdx % #draft.frames) + 1
			modalHost:closeTop(true); openSelf(true)
		end)
		topBtn(3, '+ New Frame', 102, common.color.tile, common.color.white, function()
			table.insert(draft.frames, activeFrameIdx + 1, cloneBlankPixelFrame(cellCount))
			activeFrameIdx += 1
			modalHost:closeTop(true); openSelf(true)
		end)
		topBtn(4, 'Duplicate', 88, common.color.tile, common.color.white, function()
			table.insert(draft.frames, activeFrameIdx + 1, common.deepCopy(curFrame))
			activeFrameIdx += 1
			modalHost:closeTop(true); openSelf(true)
		end)
		topBtn(5, 'Del Frame', 88, common.color.black, common.color.red, function()
			if #draft.frames > 1 then
				table.remove(draft.frames, activeFrameIdx)
				activeFrameIdx = math.clamp(activeFrameIdx, 1, #draft.frames)
				modalHost:closeTop(true); openSelf(true)
			end
		end)
		topBtn(6, 'All 100%', 78, common.color.tile, common.color.white, function()
			for i = 1, cellCount do
				curFrame.cells[i].dim = 100
				if paintColor then curFrame.cells[i].color = common.deepCopy(paintColor) end
			end
			modalHost:closeTop(true); openSelf(true)
		end)
		topBtn(7, 'All 0%', 68, common.color.black, common.color.textDim, function()
			for i = 1, cellCount do curFrame.cells[i].dim = 0 end
			modalHost:closeTop(true); openSelf(true)
		end)
		topBtn(8, paintColor and 'Brush: Color' or 'Brush: White', 108,
			paintColor and Color3.fromRGB(paintColor[1], paintColor[2], paintColor[3]) or common.color.tile,
			paintColor and common.color.black or common.color.white, function()
			if paintColor then
				paintColor = nil
				modalHost:closeTop(true); openSelf(true)
			else
				modalHost:openColorPicker('pixel brush color', {55, 90, 100}, function(hsv)
					local c = common.hsvToColor3(hsv)
					paintColor = {math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255)}
					modalHost:closeTop(true); openSelf(true)
				end)
			end
		end)

		local gridBox = Instance.new('ScrollingFrame')
		gridBox.Position = UDim2.fromOffset(0, 52)
		gridBox.Size = UDim2.new(1, 0, 1, -116)
		gridBox.BackgroundColor3 = common.color.black
		gridBox.BorderSizePixel = 0
		gridBox.AutomaticCanvasSize = Enum.AutomaticSize.Y
		gridBox.CanvasSize = UDim2.fromOffset(0, 0)
		gridBox.ScrollBarThickness = 5
		gridBox.ZIndex = 6
		gridBox.Parent = body
		makeCorner(gridBox, 14)
		makeStroke(gridBox, common.color.stroke, 1.5, 0.2)

		local gPad = Instance.new('UIPadding')
		gPad.PaddingTop = UDim.new(0, 14)
		gPad.PaddingBottom = UDim.new(0, 14)
		gPad.PaddingLeft = UDim.new(0, 14)
		gPad.PaddingRight = UDim.new(0, 14)
		gPad.Parent = gridBox

		local cols = (cellCount <= 5) and cellCount or ((cellCount <= 16) and 4 or ((cellCount <= 25) and 5 or 8))
		local cellSz = math.clamp(math.floor((880 - (cols - 1) * 10) / cols), 58, 120)
		local gl = Instance.new('UIGridLayout')
		gl.CellSize = UDim2.fromOffset(cellSz, math.min(cellSz, 86))
		gl.CellPadding = UDim2.fromOffset(10, 10)
		gl.SortOrder = Enum.SortOrder.LayoutOrder
		gl.Parent = gridBox

		for i = 1, cellCount do
			local cell = curFrame.cells[i]
			local dim = math.clamp(tonumber(cell.dim) or 0, 0, 100)
			local baseCol = cell.color and Color3.fromRGB(cell.color[1], cell.color[2], cell.color[3]) or common.color.white
			local litCol = Color3.fromRGB(22, 22, 26):Lerp(baseCol, dim / 100)

			local pb = Instance.new('TextButton')
			pb.LayoutOrder = i
			pb.BackgroundColor3 = litCol
			pb.AutoButtonColor = false
			pb.Text = ''
			pb.ZIndex = 7
			pb.Parent = gridBox
			makeCorner(pb, 12)
			makeStroke(pb, dim > 0 and common.color.white or common.color.strokeDim, dim > 0 and 2 or 1, dim > 0 and 0 or 0.4)

			local numLbl = Instance.new('TextLabel')
			numLbl.Position = UDim2.fromOffset(6, 4)
			numLbl.Size = UDim2.new(1, -12, 0, 18)
			numLbl.BackgroundTransparency = 1
			numLbl.FontFace = common.font.bold
			numLbl.Text = `#{i}`
			numLbl.TextColor3 = (dim > 55) and common.color.black or common.color.textDim
			numLbl.TextSize = 12
			numLbl.TextXAlignment = Enum.TextXAlignment.Left
			numLbl.ZIndex = 8
			numLbl.Parent = pb

			local dimLbl = Instance.new('TextLabel')
			dimLbl.AnchorPoint = Vector2.new(0.5, 0.5)
			dimLbl.Position = UDim2.fromScale(0.5, 0.58)
			dimLbl.Size = UDim2.new(1, -8, 0, 26)
			dimLbl.BackgroundTransparency = 1
			dimLbl.FontFace = common.font.bold
			dimLbl.Text = `{math.round(dim)}%`
			dimLbl.TextColor3 = (dim > 55) and common.color.black or common.color.white
			dimLbl.TextSize = 16
			dimLbl.ZIndex = 8
			dimLbl.Parent = pb

			local function refreshTile()
				local d = math.clamp(tonumber(cell.dim) or 0, 0, 100)
				local bc = cell.color and Color3.fromRGB(cell.color[1], cell.color[2], cell.color[3]) or common.color.white
				pb.BackgroundColor3 = Color3.fromRGB(22, 22, 26):Lerp(bc, d / 100)
				dimLbl.Text = `{math.round(d)}%`
				dimLbl.TextColor3 = (d > 55) and common.color.black or common.color.white
				numLbl.TextColor3 = (d > 55) and common.color.black or common.color.textDim
				local st = pb:FindFirstChildOfClass('UIStroke')
				if st then
					st.Color = (d > 0) and common.color.white or common.color.strokeDim
					st.Thickness = (d > 0) and 2 or 1
					st.Transparency = (d > 0) and 0 or 0.4
				end
			end

			pb.MouseButton1Click:Connect(function()
				if (tonumber(cell.dim) or 0) > 0 then
					cell.dim = 0
				else
					cell.dim = 100
					if paintColor then
						cell.color = common.deepCopy(paintColor)
					end
				end
				refreshTile()
			end)

			pb.MouseButton2Click:Connect(function()
				modalHost:openMenu(`pixel #{i}`, 'set custom dimmer value or color', {
					{
						label = `set dimmer ({math.round(cell.dim or 0)}%)`,
						onClick = function()
							modalHost:openSlider({
								title = `pixel #{i} dimmer`,
								min = 0, max = 100, initial = tonumber(cell.dim) or 100, integer = true,
								format = function(v) return `{math.round(v)}%` end,
								onAccept = function(v)
									cell.dim = math.clamp(math.round(v), 0, 100)
									refreshTile()
								end,
							})
						end,
					},
					{
						label = 'set pixel color',
						onClick = function()
							local initHsv = cell.color and common.color3ToHsv100(Color3.fromRGB(cell.color[1], cell.color[2], cell.color[3])) or {0, 0, 100}
							modalHost:openColorPicker(`pixel #{i} color`, initHsv, function(hsv)
								local c = common.hsvToColor3(hsv)
								cell.color = {math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255)}
								if (cell.dim or 0) == 0 then cell.dim = 100 end
								refreshTile()
							end)
						end,
					},
					{
						label = 'clear custom color (use live color)',
						onClick = function()
							cell.color = nil
							refreshTile()
						end,
					},
				})
			end)
		end

		local botBar = Instance.new('Frame')
		botBar.Position = UDim2.new(0, 0, 1, -54)
		botBar.Size = UDim2.new(1, 0, 0, 44)
		botBar.BackgroundTransparency = 1
		botBar.ZIndex = 6
		botBar.Parent = body
		local botList = Instance.new('UIListLayout')
		botList.FillDirection = Enum.FillDirection.Horizontal
		botList.Padding = UDim.new(0, 10)
		botList.SortOrder = Enum.SortOrder.LayoutOrder
		botList.Parent = botBar

		local function botBtn(order, text, w, bg, fg, fnL, fnR)
			local b = Instance.new('TextButton')
			b.LayoutOrder = order
			b.Size = UDim2.fromOffset(w, 40)
			b.BackgroundColor3 = bg or common.color.tile
			b.AutoButtonColor = false
			b.FontFace = common.font.semiBold
			b.Text = text
			b.TextColor3 = fg or common.color.white
			b.TextSize = 14
			b.ZIndex = 7
			b.Parent = botBar
			makeCorner(b, 10)
			makeStroke(b, common.color.stroke, 1.2, 0.3)
			if fnL then b.MouseButton1Click:Connect(fnL) end
			if fnR then b.MouseButton2Click:Connect(fnR) end
			return b
		end

		local fpsTxt = draft.fpsFader and ('Fader: ' .. tostring(draft.fpsFader):match('([^/]+)$')) or (`FPS: {draft.fps} (L+/R-)`)
		botBtn(1, fpsTxt, 190, draft.fpsFader and common.color.cardSetBot or common.color.black, common.color.white, function()
			draft.fpsFader = nil
			draft.fps = math.clamp((tonumber(draft.fps) or 8) + 2, 1, 60)
			modalHost:closeTop(true); openSelf(true)
		end, function()
			draft.fpsFader = nil
			draft.fps = math.clamp((tonumber(draft.fps) or 8) - 2, 1, 60)
			modalHost:closeTop(true); openSelf(true)
		end)

		botBtn(2, draft.fpsFader and 'Unlink Speed Fader' or 'Link Speed Fader', 175,
			draft.fpsFader and common.color.tileHover or common.color.tile,
			draft.fpsFader and common.color.yellow or common.color.white, function()
			if draft.fpsFader then
				draft.fpsFader = nil
				modalHost:closeTop(true); openSelf(true)
			elseif startSlotPicker then
				modalHost:closeTop(true)
				startSlotPicker('fader', 'pick a fader to control pixel frame speed (FPS)', function(slotPath)
					if slotPath then draft.fpsFader = slotPath end
					openSelf(true)
				end)
			end
		end)

		botBtn(3, `Loop: {draft.loop ~= false and 'YES' or 'NO'}`, 125, common.color.tile, common.color.white, function()
			draft.loop = (draft.loop == false)
			modalHost:closeTop(true); openSelf(true)
		end)

		botBtn(4, `Pixels: {cellCount}`, 125, common.color.tile, common.color.white, function()
			modalHost:openSlider({
				title = 'pixel / cell count', min = 1, max = 64, initial = cellCount, integer = true,
				onAccept = function(v)
					cellCount = math.clamp(math.round(v), 1, 64)
					draft.cellCount = cellCount
					for _, fr in ipairs(draft.frames) do
						fr.cells = fr.cells or {}
						for i = 1, cellCount do fr.cells[i] = fr.cells[i] or {dim = 0, color = nil} end
					end
					modalHost:closeTop(true); openSelf(true)
				end,
			})
		end)
	end

	openSelf(false)
end

return pixelEditor
