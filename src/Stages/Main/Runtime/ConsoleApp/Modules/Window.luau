--[[
  renders every single window kind inside the canvas (Effects, Groups, Faders, Playbacks,
  Steps, Color, Spectrum, Intensity, Position, Follow, Gobo, Texture, Visuals/GIFs,
  Audio, Songs, Filter, Drones, Cams, Pyro, Firework, Hoist, Crowd, Macros, Laser Control,
  Timecode, Blurtricks, Fixture Sheet, Command Pool, BPM, Clock) plus the '?' help button
]]
local players = game:GetService('Players')
local userInput = game:GetService('UserInputService')
local runService = game:GetService('RunService')

local windowMod = {}

local shared = nil
local common = nil
local fixtureEngine = nil
local effectEngine = nil
local stepEngine = nil
local editors = nil
local keybinds = nil
local timecodeEngine = nil
local addonsUi = nil

function windowMod.init(sharedMod, commonMod, fixMod, fxMod, stepMod, edMod, kbMod, tcMod, addUiMod)
	shared = sharedMod
	common = commonMod
	fixtureEngine = fixMod
	effectEngine = fxMod
	stepEngine = stepMod
	editors = edMod
	keybinds = kbMod
	timecodeEngine = tcMod
	addonsUi = addUiMod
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
	s.Thickness = thick or 1
	s.Transparency = trans or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	s.Parent = p
	return s
end

local function addTextShadow(lbl, enabled)
	if not enabled then return end
	local st = Instance.new('UIStroke')
	st.Color = Color3.new(0, 0, 0)
	st.Thickness = 2
	st.Transparency = 0.35
	st.Parent = lbl
end

local function getObjectWorkspacePath(inst)
	local parts = {}
	local cur = inst
	while cur and cur ~= workspace and cur ~= game do
		table.insert(parts, 1, cur.Name)
		cur = cur.Parent
	end
	return table.concat(parts, '/')
end

local function buildColorCircle(parent, colors, zIdx, strokeCol)
	if not colors or #colors == 0 then return end
	local numC = math.min(#colors, 8)
	local c1 = Color3.fromRGB(colors[1][1], colors[1][2], colors[1][3])
	local baseZ = zIdx or 12
	parent.BackgroundTransparency = 1
	parent.ClipsDescendants = false

	if numC == 1 then
		parent.BackgroundColor3 = c1
		parent.BackgroundTransparency = 0
	elseif numC == 2 then
		local c2 = Color3.fromRGB(colors[2][1], colors[2][2], colors[2][3])
		parent.BackgroundColor3 = Color3.new(1, 1, 1)
		parent.BackgroundTransparency = 0
		local g = Instance.new('UIGradient')
		g.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, c1),
			ColorSequenceKeypoint.new(0.499, c1),
			ColorSequenceKeypoint.new(0.501, c2),
			ColorSequenceKeypoint.new(1, c2),
		})
		g.Parent = parent
	else
		local rightClip = Instance.new('Frame')
		rightClip.Name = 'RightPieClip'
		rightClip.Position = UDim2.fromScale(0.5, 0)
		rightClip.Size = UDim2.fromScale(0.5, 1)
		rightClip.BackgroundTransparency = 1
		rightClip.ClipsDescendants = true
		rightClip.ZIndex = baseZ
		rightClip.Parent = parent

		local leftClip = Instance.new('Frame')
		leftClip.Name = 'LeftPieClip'
		leftClip.Position = UDim2.fromScale(0, 0)
		leftClip.Size = UDim2.fromScale(0.5, 1)
		leftClip.BackgroundTransparency = 1
		leftClip.ClipsDescendants = true
		leftClip.ZIndex = baseZ
		leftClip.Parent = parent

		local halfTrans = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.499, 1),
			NumberSequenceKeypoint.new(0.501, 0),
			NumberSequenceKeypoint.new(1, 0),
		})

		local function addCircleHalf(clipBox, isRight, col3, rotDeg)
			local f = Instance.new('Frame')
			f.Position = isRight and UDim2.fromScale(-1, 0) or UDim2.fromScale(0, 0)
			f.Size = UDim2.fromScale(2, 1)
			f.BackgroundColor3 = col3
			f.BorderSizePixel = 0
			f.ZIndex = baseZ
			f.Parent = clipBox
			local uc = Instance.new('UICorner')
			uc.CornerRadius = UDim.new(0.5, 0)
			uc.Parent = f
			if rotDeg ~= nil then
				local g = Instance.new('UIGradient')
				g.Rotation = rotDeg
				g.Transparency = halfTrans
				g.Parent = f
			end
		end

		local sliceDeg = 360 / numC

		addCircleHalf(rightClip, true, c1, nil)
		for k = 2, numC do
			local a0 = (k - 1) * sliceDeg
			if a0 < 179.99 then
				local ck = Color3.fromRGB(colors[k][1], colors[k][2], colors[k][3])
				addCircleHalf(rightClip, true, ck, a0)
			end
		end

		local kMid = math.clamp(math.floor(180.001 / sliceDeg) + 1, 1, numC)
		local cMid = Color3.fromRGB(colors[kMid][1], colors[kMid][2], colors[kMid][3])
		addCircleHalf(leftClip, false, cMid, nil)
		for k = kMid + 1, numC do
			local a0 = (k - 1) * sliceDeg
			if a0 > 180.01 then
				local ck = Color3.fromRGB(colors[k][1], colors[k][2], colors[k][3])
				addCircleHalf(leftClip, false, ck, a0)
			end
		end
	end
	makeCorner(parent, 999)
	makeStroke(parent, strokeCol or Color3.fromRGB(70, 70, 70), 1.5)
end

local function openColorSlotDesigner(ctx, isEdit, existingSlot, onCommit)
	local slotColors = {}
	if existingSlot and type(existingSlot.colors) == 'table' then
		for idx = 1, math.min(8, #existingSlot.colors) do
			local c = existingSlot.colors[idx]
			if type(c) == 'table' and #c >= 3 then
				slotColors[idx] = {c[1], c[2], c[3]}
			end
		end
	end
	local selMode = (existingSlot and existingSlot.mode and existingSlot.mode ~= 'all') and existingSlot.mode or 'align'

	local m = ctx.modalHost:openCustom({
		title = isEdit and 'edit color' or 'new color',
		subtitle = 'click any slots 1..8 to assign colors (ordered lowest to highest)',
		width = 760,
		height = 472,
		noAnim = true,
		helpKey = 'color_spectrum',
		actions = {
			{kind = 'close'},
			{
				kind = 'accept',
				onClick = function()
					local outCols = {}
					for idx = 1, 8 do
						if slotColors[idx] then
							table.insert(outCols, slotColors[idx])
						end
					end
					if #outCols == 0 then
						ctx.modalHost:openAlert('no colors selected', 'click at least one slot (1..8) to add a color')
						return
					end
					ctx.modalHost:closeTop(true)
					local finalMode = (#outCols == 1) and 'all' or selMode
					local defaultName = (#outCols == 1) and 'color' or (finalMode .. ' (' .. #outCols .. ')')
					onCommit(defaultName, outCols, finalMode)
				end,
			},
		},
	})

	local mBody = m.body
	local gridHost = Instance.new('Frame')
	gridHost.Position = UDim2.fromOffset(0, 4)
	gridHost.Size = UDim2.new(1, 0, 0, 256)
	gridHost.BackgroundTransparency = 1
	gridHost.ZIndex = 6
	gridHost.Parent = mBody

	local grid = Instance.new('UIGridLayout')
	grid.CellSize = UDim2.fromOffset(166, 114)
	grid.CellPadding = UDim2.fromOffset(14, 14)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = gridHost

	local modeBar = Instance.new('Frame')
	modeBar.Position = UDim2.fromOffset(0, 282)
	modeBar.Size = UDim2.new(1, 0, 0, 44)
	modeBar.BackgroundTransparency = 1
	modeBar.ZIndex = 6
	modeBar.Parent = mBody

	local mbLayout = Instance.new('UIListLayout')
	mbLayout.FillDirection = Enum.FillDirection.Horizontal
	mbLayout.Padding = UDim.new(0, 10)
	mbLayout.SortOrder = Enum.SortOrder.LayoutOrder
	mbLayout.Parent = modeBar

	local function refreshSlotVisual(idx, box, stroke, plusLbl, numLbl)
		local cData = slotColors[idx]
		if cData then
			local col3 = Color3.fromRGB(cData[1], cData[2], cData[3])
			local isLight = common.isLightColor(col3)
			box.BackgroundColor3 = col3
			stroke.Color = common.color.white
			stroke.Transparency = 0.1
			plusLbl.Text = ''
			numLbl.TextColor3 = isLight and common.color.black or common.color.white
		else
			box.BackgroundColor3 = common.color.tile
			stroke.Color = common.color.stroke
			stroke.Transparency = 0.25
			plusLbl.Text = '+'
			numLbl.TextColor3 = common.color.white
		end
	end

	for idx = 1, 8 do
		local box = Instance.new('TextButton')
		box.LayoutOrder = idx
		box.BackgroundColor3 = common.color.tile
		box.Text = ''
		box.AutoButtonColor = false
		box.BorderSizePixel = 0
		box.ZIndex = 7
		box.Parent = gridHost
		makeCorner(box, 12)
		local bStroke = makeStroke(box, common.color.stroke, 2, 0.25)

		local plusLbl = Instance.new('TextLabel')
		plusLbl.Size = UDim2.new(1, 0, 0.65, 0)
		plusLbl.BackgroundTransparency = 1
		plusLbl.FontFace = common.font.bold
		plusLbl.Text = '+'
		plusLbl.TextColor3 = common.color.textSoft
		plusLbl.TextSize = 28
		plusLbl.ZIndex = 8
		plusLbl.Parent = box

		local numLbl = Instance.new('TextLabel')
		numLbl.AnchorPoint = Vector2.new(0, 1)
		numLbl.Position = UDim2.new(0, 0, 1, -8)
		numLbl.Size = UDim2.new(1, 0, 0, 24)
		numLbl.BackgroundTransparency = 1
		numLbl.FontFace = common.font.bold
		numLbl.Text = tostring(idx)
		numLbl.TextColor3 = common.color.white
		numLbl.TextSize = 18
		numLbl.ZIndex = 8
		numLbl.Parent = box

		refreshSlotVisual(idx, box, bStroke, plusLbl, numLbl)

		box.MouseButton1Click:Connect(function()
			local initHsv = {64, 100, 100}
			local cData = slotColors[idx]
			if cData then
				local h, s, v = Color3.fromRGB(cData[1], cData[2], cData[3]):ToHSV()
				initHsv = {h * 100, s * 100, v * 100}
			end
			ctx.modalHost:openColorPicker(`pick color for slot {idx}`, initHsv, function(hsv)
				local col = common.hsvToColor3(hsv)
				slotColors[idx] = {math.round(col.R * 255), math.round(col.G * 255), math.round(col.B * 255)}
				refreshSlotVisual(idx, box, bStroke, plusLbl, numLbl)
			end)
		end)
		box.MouseButton2Click:Connect(function()
			if slotColors[idx] then
				slotColors[idx] = nil
				refreshSlotVisual(idx, box, bStroke, plusLbl, numLbl)
			end
		end)
	end

	local modeBtns = {}
	local function refreshModes()
		for mName, mb in pairs(modeBtns) do
			local active = (selMode == mName)
			mb.BackgroundColor3 = active and common.color.white or common.color.tile
			mb.TextColor3 = active and common.color.black or common.color.textSoft
		end
	end

	for mIdx, mName in ipairs({'align', 'pair', 'odd', 'even', 'blocks'}) do
		local mb = Instance.new('TextButton')
		mb.LayoutOrder = mIdx
		mb.Size = UDim2.fromOffset(128, 40)
		mb.BackgroundColor3 = common.color.tile
		mb.AutoButtonColor = false
		mb.FontFace = common.font.semiBold
		mb.Text = lt(mName)
		mb.TextColor3 = common.color.textSoft
		mb.TextSize = 14
		mb.BorderSizePixel = 0
		mb.ZIndex = 7
		mb.Parent = modeBar
		makeCorner(mb, 8)
		makeStroke(mb, common.color.stroke, 1.5, 0.2)
		modeBtns[mName] = mb
		mb.MouseButton1Click:Connect(function()
			selMode = mName
			refreshModes()
		end)
	end
	refreshModes()
end

function windowMod.render(win, ctx)
	local cellW = ctx.cellW
	local cellH = ctx.cellH
	local accent = common.hsvToColor3(win.color or (common.windowMeta[win.kind] and common.windowMeta[win.kind].defaultColor))
	local lightAccent = common.isLightColor(accent)

	local frame = Instance.new('Frame')
	frame.Name = win.id or win.name
	frame.Position = UDim2.fromOffset(math.round(win.x * cellW) + 3, math.round(win.y * cellH) + 3)
	frame.Size = UDim2.fromOffset(math.round(win.w * cellW) - 6, math.round(win.h * cellH) - 6)
	frame.BackgroundColor3 = common.color.bar
	frame.BorderSizePixel = 0
	frame.ClipsDescendants = true
	frame.Active = true
	frame.ZIndex = 10
	frame.Parent = ctx.parent
	makeCorner(frame, 20)
	makeStroke(frame, common.color.stroke, 2.5, 0.1)

	local conns = {}
	local function track(c)
		table.insert(conns, c)
		return c
	end

	local winId = win.id

	local function applyWindowOverlay(titleText)
		local ov = Instance.new('Frame')
		ov.Name = 'RestrictedOverlay'
		ov.Size = UDim2.fromScale(1, 1)
		ov.BackgroundColor3 = Color3.fromRGB(32, 12, 14)
		ov.BackgroundTransparency = 0.14
		ov.BorderSizePixel = 0
		ov.Active = true
		ov.ZIndex = 40
		ov.Parent = frame
		makeCorner(ov, 20)

		local ico = common.makeIcon(ov, 'bad', 34, common.color.red, 41)
		ico.AnchorPoint = Vector2.new(0.5, 0.5)
		ico.Position = UDim2.new(0.5, 0, 0.5, -18)

		local lbl = Instance.new('TextLabel')
		lbl.AnchorPoint = Vector2.new(0.5, 0.5)
		lbl.Position = UDim2.new(0.5, 0, 0.5, 16)
		lbl.Size = UDim2.new(1, -16, 0, 28)
		lbl.BackgroundTransparency = 1
		lbl.FontFace = common.font.bold
		lbl.Text = titleText
		lbl.TextColor3 = common.color.red
		lbl.TextSize = 20
		lbl.ZIndex = 41
		lbl.Parent = ov
	end

	local rigRoot = shared.rig or (shared.kitFolder and shared.kitFolder:FindFirstChild('Rig'))
	local missingPart = common.parts.missingFor(win.kind)
	if shared.isWindowRestricted and shared.isWindowRestricted(win) then
		applyWindowOverlay('Restricted')
	elseif missingPart then
		-- drawn further down
	elseif win.kind == 'pyro' and (not rigRoot or not rigRoot:FindFirstChild('pyro') or #rigRoot.pyro:GetChildren() == 0) then
		applyWindowOverlay('No Fixtures')
	elseif win.kind == 'firework' and (not rigRoot or not rigRoot:FindFirstChild('fireworks') or #rigRoot.fireworks:GetChildren() == 0) then
		applyWindowOverlay('No Fixtures')
	elseif win.kind == 'hoist' and (not rigRoot or not rigRoot:FindFirstChild('hoist') or #rigRoot.hoist:GetChildren() == 0) then
		applyWindowOverlay('No Fixtures')
	elseif win.kind == 'gif' and shared.fixtures and shared.fixtures.display and #shared.fixtures.display == 0 then
		applyWindowOverlay('No Fixtures')
	end
	local winKind = win.kind
	local function getLiveWin()
		return (shared.findWindowById and winId and shared.findWindowById(winId)) or win
	end

	local function openWindowMenu()
		if shared.showModeLocked then
			ctx.modalHost:openAlert('Show Mode Locked', 'Unlock layout in Ctrl + K Command Palette to edit or delete windows.')
			return
		end
		local cw = getLiveWin()
		shared.emit('tutorialWindowMenuOpened', winKind)
		ctx.modalHost:openMenu(`'{cw.name}' {cw.kind} window`, 'what would you like to do?', {
			{
				label = 'rename',
				onClick = function()
					local lw = getLiveWin()
					ctx.modalHost:openTextInput({
						title = `renaming a {lw.kind} window`,
						subtitle = 'input a new name for it',
						initial = lw.name,
						validate = function(txt)
							if #txt:gsub('%s+', '') == 0 then return false, 'invalid name', "name can't be empty" end
							return true
						end,
						onAccept = function(newName)
							local clean = newName:gsub('^%s+', ''):gsub('%s+$', '')
							shared.commitShowfileOp({op = 'updateWindow', winId = winId, patch = {name = clean}, label = 'rename window'})
						end,
					})
				end,
			},
			{
				label = 'recolor',
				onClick = function()
					local lw = getLiveWin()
					ctx.modalHost:openColorPicker(`picking a color for a {lw.kind} window`, lw.color, function(newHsv)
						shared.commitShowfileOp({op = 'updateWindow', winId = winId, patch = {color = newHsv}, label = 'recolor window'})
					end)
				end,
			},
			{
				label = 'move',
				onClick = function()
					ctx.startWindowMove(getLiveWin())
				end,
			},
			{
				label = 'copy',
				onClick = function()
					ctx.startWindowCopy(getLiveWin())
				end,
			},
			{
				label = 'help',
				onClick = function()
					ctx.modalHost:openHelp(getLiveWin().kind)
				end,
			},
			{
				label = 'delete',
				danger = true,
				onClick = function()
					local lw = getLiveWin()
					ctx.modalHost:openConfirm('are you sure?', `everything inside this {lw.kind} window will also be deleted`, "i'm sure", function()
						ctx.deleteWindow(getLiveWin())
					end)
				end,
			},
		})
	end

	local function getWinTooltip()
		local host = ctx.parent
		if not host then return nil end
		local tip = host:FindFirstChild('winHeaderTooltip')
		if not tip then
			tip = Instance.new('Frame')
			tip.Name = 'winHeaderTooltip'
			tip.Size = UDim2.fromOffset(180, 34)
			tip.BackgroundColor3 = common.color.tile
			tip.BorderSizePixel = 0
			tip.Visible = false
			tip.ZIndex = 95
			tip.Parent = host
			makeCorner(tip, 12)
			makeStroke(tip, common.color.stroke, 2, 0.1)

			local lbl = Instance.new('TextLabel')
			lbl.Name = 'lbl'
			lbl.Position = UDim2.fromOffset(12, 0)
			lbl.Size = UDim2.new(1, -24, 1, 0)
			lbl.BackgroundTransparency = 1
			lbl.FontFace = common.font.semiBold
			lbl.Text = ''
			lbl.TextColor3 = common.color.white
			lbl.TextSize = 16
			lbl.ZIndex = 96
			lbl.Parent = tip
		end
		return tip
	end

	local function bindWinHeaderHover(btn, fullName, xOff, yOff, wOff)
		local displayFull = common.theme.titleCase(lt(fullName))
		track(btn.MouseEnter:Connect(function()
			if not displayFull or displayFull == '' then return end
			local tip = getWinTooltip()
			if not tip then return end
			local lbl = tip:FindFirstChild('lbl')
			if lbl then lbl.Text = displayFull end
			local estW = math.max(96, math.min(520, #displayFull * 9.5 + 28))
			local wx = frame.Position.X.Offset + (xOff or 0) + math.floor((wOff or frame.Size.X.Offset) * 0.5) - math.floor(estW * 0.5)
			local wy = frame.Position.Y.Offset + (yOff or 42)
			if wy + 38 > 888 then
				wy = math.max(4, frame.Position.Y.Offset - 38)
			end
			tip.Size = UDim2.fromOffset(estW, 34)
			tip.Position = UDim2.fromOffset(math.clamp(wx, 8, 1470 - estW), wy)
			tip.Visible = true
		end))
		track(btn.MouseLeave:Connect(function()
			local tip = ctx.parent and ctx.parent:FindFirstChild('winHeaderTooltip')
			if tip then tip.Visible = false end
		end))
	end

	local function makeFullHeaderBar()
		local hdr = Instance.new('TextButton')
		hdr.Name = 'header'
		hdr.Size = UDim2.new(1, 0, 0, 38)
		hdr.BackgroundColor3 = common.color.tile
		hdr.Text = ''
		hdr.AutoButtonColor = false
		hdr.BorderSizePixel = 0
		hdr.ZIndex = 12
		hdr.Parent = frame

		local hdrCorner = Instance.new('UICorner')
		hdrCorner.CornerRadius = UDim.new(0, 0)
		hdrCorner.TopLeftRadius = UDim.new(0, 20)
		hdrCorner.TopRightRadius = UDim.new(0, 20)
		hdrCorner.BottomLeftRadius = UDim.new(0, 0)
		hdrCorner.BottomRightRadius = UDim.new(0, 0)
		hdrCorner.Parent = hdr

		local accentBar = Instance.new('Frame')
		accentBar.Position = UDim2.new(0, 12, 1, -4)
		accentBar.Size = UDim2.new(1, -24, 0, 3)
		accentBar.BackgroundColor3 = accent
		accentBar.BorderSizePixel = 0
		accentBar.ZIndex = 13
		accentBar.Parent = hdr
		makeCorner(accentBar, 999)

		local dot = Instance.new('Frame')
		dot.AnchorPoint = Vector2.new(0, 0.5)
		dot.Position = UDim2.new(0, 12, 0.5, -1)
		dot.Size = UDim2.fromOffset(8, 8)
		dot.BackgroundColor3 = accent
		dot.BorderSizePixel = 0
		dot.ZIndex = 13
		dot.Parent = hdr
		makeCorner(dot, 999)

		local kindLbl = Instance.new('TextLabel')
		kindLbl.Name = 'kindLbl'
		kindLbl.Position = UDim2.fromOffset(26, -1)
		kindLbl.Size = UDim2.new(0.5, -26, 1, 0)
		kindLbl.BackgroundTransparency = 1
		kindLbl.FontFace = common.font.bold
		kindLbl.Text = common.theme.titleCase(lt(win.kind))
		kindLbl.TextColor3 = common.color.white
		kindLbl.TextSize = 18
		kindLbl.TextXAlignment = Enum.TextXAlignment.Left
		kindLbl.ZIndex = 13
		kindLbl.Parent = hdr

		local nameLbl = Instance.new('TextLabel')
		nameLbl.Name = 'nameLbl'
		nameLbl.AnchorPoint = Vector2.new(1, 0)
		nameLbl.Position = UDim2.new(1, -12, 0, -1)
		nameLbl.Size = UDim2.new(0.5, -12, 1, 0)
		nameLbl.BackgroundTransparency = 1
		nameLbl.ClipsDescendants = true
		nameLbl.FontFace = common.font.semiBold
		nameLbl.Text = common.theme.titleCase(lt(win.name))
		nameLbl.TextColor3 = common.color.textSoft
		nameLbl.TextSize = 18
		nameLbl.TextXAlignment = Enum.TextXAlignment.Right
		nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
		nameLbl.ZIndex = 13
		nameLbl.Parent = hdr

		bindWinHeaderHover(hdr, win.name, 0, 42, frame.Size.X.Offset)
		hdr.MouseButton2Click:Connect(openWindowMenu)
		return hdr
	end

	local function openSongSlotEditor(sk, existingSlot, isNew)
		local draft = existingSlot and common.deepCopy(existingSlot) or {
			name = 'New Song',
			songId = 'rbxassetid://110636313131368',
			speed = 1.0,
			pitch = 1.0,
		}
		draft.speed = tonumber(draft.speed) or 1.0
		draft.pitch = tonumber(draft.pitch) or 1.0

		local function pitchToSemis(p)
			p = math.clamp(tonumber(p) or 1, 0.5, 2.0)
			return math.round(12 * math.log(p) / math.log(2))
		end

		local function reopenSong(noAnim)
			local st = pitchToSemis(draft.pitch)
			local m = ctx.modalHost:openCustom({
				title = isNew and 'new song slot' or `edit '{draft.name or 'song'}'`,
				subtitle = 'configure audio id, playback speed, and pitch shift for bypassed songs',
				width = 580,
				height = 410,
				noAnim = noAnim,
				actions = {
					{kind = 'close'},
					{
						kind = 'accept',
						tooltip = 'save song',
						onClick = function()
							local digits = tostring(draft.songId or ''):match('(%d+)')
							if not digits then
								ctx.modalHost:openAlert('invalid audio id', 'enter a numeric Roblox Audio ID')
								return
							end
							draft.songId = 'rbxassetid://' .. digits
							local cleanName = tostring(draft.name or ''):gsub('^%s+', ''):gsub('%s+$', '')
							draft.name = (#cleanName > 0) and cleanName or ('Song ' .. digits:sub(-4))
							ctx.modalHost:closeTop()
							shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = draft, preferEmpty = isNew == true})
						end,
					},
				},
			})
			local sc = Instance.new('ScrollingFrame')
			sc.Size = UDim2.fromScale(1, 1)
			sc.BackgroundTransparency = 1
			sc.BorderSizePixel = 0
			sc.AutomaticCanvasSize = Enum.AutomaticSize.Y
			sc.CanvasSize = UDim2.fromOffset(0, 0)
			sc.ScrollBarThickness = 4
			sc.ZIndex = 6
			sc.Parent = m.body
			local rl = Instance.new('UIListLayout')
			rl.Padding = UDim.new(0, 8)
			rl.SortOrder = Enum.SortOrder.LayoutOrder
			rl.Parent = sc

			local function sRow(ord, lbl, val, fn)
				local r = Instance.new('TextButton')
				r.LayoutOrder = ord
				r.Size = UDim2.new(1, -6, 0, 46)
				r.BackgroundColor3 = common.color.tile
				r.AutoButtonColor = false
				r.Text = ''
				r.ZIndex = 7
				r.Parent = sc
				makeCorner(r, 10)
				makeStroke(r, common.color.stroke, 1, 0.3)
				local tl = Instance.new('TextLabel')
				tl.Position = UDim2.fromOffset(14, 0); tl.Size = UDim2.new(0.46, -14, 1, 0); tl.BackgroundTransparency = 1
				tl.FontFace = common.font.semiBold; tl.Text = lbl; tl.TextColor3 = common.color.textDim; tl.TextSize = 14
				tl.TextXAlignment = Enum.TextXAlignment.Left; tl.ZIndex = 8; tl.Parent = r
				local vl = Instance.new('TextLabel')
				vl.Position = UDim2.new(0.46, 0, 0, 0); vl.Size = UDim2.new(0.54, -14, 1, 0); vl.BackgroundTransparency = 1
				vl.FontFace = common.font.bold; vl.Text = tostring(val); vl.TextColor3 = common.color.white; vl.TextSize = 14
				vl.TextXAlignment = Enum.TextXAlignment.Right; vl.TextTruncate = Enum.TextTruncate.AtEnd; vl.ZIndex = 8; vl.Parent = r
				r.MouseButton1Click:Connect(fn)
			end

			sRow(1, 'Song Name', draft.name or 'New Song', function()
				ctx.modalHost:openTextInput({title = 'song name', initial = draft.name or '', onAccept = function(t) draft.name = t; ctx.modalHost:closeTop(true); reopenSong(true) end})
			end)
			sRow(2, 'Roblox Audio ID', tostring(draft.songId or ''):match('(%d+)') or '', function()
				ctx.modalHost:openTextInput({
					title = 'roblox audio asset id',
					subtitle = 'paste Roblox Audio Asset ID (example: 110636313131368)',
					initial = tostring(draft.songId or ''):match('(%d+)') or '',
					onAccept = function(rawId)
						local digits = tostring(rawId or ''):match('(%d+)')
						if digits then draft.songId = 'rbxassetid://' .. digits end
						ctx.modalHost:closeTop(true); reopenSong(true)
					end,
				})
			end)
			sRow(3, 'Speed (Tempo + Pitch)', string.format('%.2fx', draft.speed), function()
				ctx.modalHost:openSlider({
					title = 'playback speed',
					subtitle = 'slow down sped-up/bypassed audio (0.25x .. 2.50x)',
					min = 0.25, max = 2.50, initial = draft.speed,
					format = function(v) return string.format('%.2fx', v) end,
					onAccept = function(v)
						draft.speed = math.clamp(math.round((tonumber(v) or 1) * 100) / 100, 0.25, 2.5)
						if shared.audioEngine and shared.audioEngine.getState().songId == draft.songId then
							shared.audioEngine.setSpeedPitch(draft.speed, draft.pitch, true)
						end
						ctx.modalHost:closeTop(true); reopenSong(true)
					end,
				})
			end)
			sRow(4, 'Pitch Shift (Keep Tempo)', string.format('%+d st (%.2fx)', st, draft.pitch), function()
				ctx.modalHost:openSlider({
					title = 'pitch shift (semitones)',
					subtitle = 'shift pitch without changing song speed (-12 .. +12 st)',
					min = -12, max = 12, initial = st, integer = true,
					format = function(v)
						local sVal = math.round(v or 0)
						return string.format('%+d st (%.2fx)', sVal, 2 ^ (sVal / 12))
					end,
					onAccept = function(v)
						local sVal = math.round(tonumber(v) or 0)
						draft.pitch = math.clamp(2 ^ (sVal / 12), 0.5, 2.0)
						if shared.audioEngine and shared.audioEngine.getState().songId == draft.songId then
							shared.audioEngine.setSpeedPitch(draft.speed, draft.pitch, true)
						end
						ctx.modalHost:closeTop(true); reopenSong(true)
					end,
				})
			end)
			sRow(5, 'Quick Presets (Bypassed Audio)', 'Pick Speed Preset ->', function()
				local opts = {'1.00x (Normal)', '0.80x (Fix 1.25x)', '0.67x (Fix 1.50x)', '0.75x (Slow)', '1.25x (Fast)', '0.50x (Half)'}
				local vals = {['1.00x (Normal)'] = 1.0, ['0.80x (Fix 1.25x)'] = 0.80, ['0.67x (Fix 1.50x)'] = 0.67, ['0.75x (Slow)'] = 0.75, ['1.25x (Fast)'] = 1.25, ['0.50x (Half)'] = 0.50}
				ctx.modalHost:openGridPicker({
					title = 'speed preset', items = opts, cols = 2, fillRows = 3, confirm = true,
					onSelect = function(pick)
						if vals[pick] then draft.speed = vals[pick] end
						ctx.modalHost:closeTop(true); reopenSong(true)
					end,
				})
			end)
			sRow(6, 'Reset Speed & Pitch', '1.00x / 0 st', function()
				draft.speed = 1.0; draft.pitch = 1.0
				ctx.modalHost:closeTop(true); reopenSong(true)
			end)
		end
		reopenSong(false)
	end

	if missingPart then
		-- the window stays in the show , it works again as soon as the part is back
		makeFullHeaderBar()
		local note = Instance.new('TextLabel')
		note.Position = UDim2.fromOffset(12, 44)
		note.Size = UDim2.new(1, -24, 1, -52)
		note.BackgroundTransparency = 1
		note.FontFace = common.font.semiBold
		note.Text = `{missingPart.name}: not installed`
		note.TextColor3 = common.color.textDim
		note.TextSize = 18
		note.TextWrapped = true
		note.ZIndex = 12
		note.Parent = frame
	elseif win.kind == 'effect' or win.kind == 'group' or win.kind == 'step' or win.kind == 'color' or win.kind == 'position' or win.kind == 'timecode' or win.kind == 'intensity' or win.kind == 'iris' or win.kind == 'gobo' or win.kind == 'gif' or win.kind == 'texture' or win.kind == 'pyro' or win.kind == 'firework' or win.kind == 'songs' or win.kind == 'filter' or win.kind == 'macros' or win.kind == 'blurtricks' or win.kind == 'matricks' then
		win.slots = win.slots or {}
		local pad = 6
		local innerW = frame.Size.X.Offset - pad * 2
		local innerH = frame.Size.Y.Offset - pad * 2
		local tileW = math.floor((innerW - (win.w - 1) * pad) / win.w)
		local tileH = math.floor((innerH - (win.h - 1) * pad) / win.h)

		for r = 1, win.h do
			for c = 1, win.w do
				local tx = pad + (c - 1) * (tileW + pad)
				local ty = pad + (r - 1) * (tileH + pad)
				local sk = `{r},{c}`

				if r == 1 and c == 1 then

					local hdrTile = Instance.new('TextButton')
					hdrTile.Position = UDim2.fromOffset(tx, ty)
					hdrTile.Size = UDim2.fromOffset(tileW, tileH)
					hdrTile.BackgroundColor3 = common.color.tile
					hdrTile.Text = ''
					hdrTile.AutoButtonColor = false
					hdrTile.BorderSizePixel = 0
					hdrTile.ClipsDescendants = true
					hdrTile.ZIndex = 12
					hdrTile.Parent = frame
					makeCorner(hdrTile, 15)
					makeStroke(hdrTile, common.color.stroke, 2, 0.12)

					local topBar = Instance.new('Frame')
					topBar.Position = UDim2.fromOffset(10, 7)
					topBar.Size = UDim2.new(1, -20, 0, 4)
					topBar.BackgroundColor3 = accent
					topBar.BorderSizePixel = 0
					topBar.ZIndex = 13
					topBar.Parent = hdrTile
					makeCorner(topBar, 999)

					local kLbl = Instance.new('TextLabel')
					kLbl.Position = UDim2.fromOffset(6, 14)
					kLbl.Size = UDim2.new(1, -12, 0, 28)
					kLbl.BackgroundTransparency = 1
					kLbl.ClipsDescendants = true
					kLbl.FontFace = common.font.bold
					kLbl.Text = common.theme.titleCase((shared.locale and shared.locale.t) and shared.locale.t(win.kind) or win.kind)
					kLbl.TextColor3 = accent
					kLbl.TextSize = 19
					kLbl.TextWrapped = false
					kLbl.TextTruncate = Enum.TextTruncate.AtEnd
					kLbl.ZIndex = 13
					kLbl.Parent = hdrTile

					local nLbl = Instance.new('TextLabel')
					nLbl.Position = UDim2.fromOffset(8, win.kind == 'color' and 40 or 44)
					nLbl.Size = UDim2.new(1, -16, 1, win.kind == 'color' and -66 or -50)
					nLbl.BackgroundTransparency = 1
					nLbl.ClipsDescendants = true
					nLbl.FontFace = common.font.semiBold
					nLbl.Text = common.theme.titleCase(lt(win.name))
					nLbl.TextColor3 = common.color.white
					nLbl.TextSize = win.kind == 'color' and 16 or 19
					nLbl.TextWrapped = false
					nLbl.TextTruncate = Enum.TextTruncate.AtEnd
					nLbl.ZIndex = 13
					nLbl.Parent = hdrTile

					if win.kind == 'color' then
						local pillW = math.max(24, math.floor((tileW - 20) / 2))
						local pillY = math.max(46, tileH - 22)
						local function makeSweepHdrPill(which, px)
							local pb = Instance.new('TextButton')
							pb.Position = UDim2.fromOffset(px, pillY)
							pb.Size = UDim2.fromOffset(pillW, 18)
							pb.BackgroundColor3 = common.color.bar
							pb.Text = ''
							pb.AutoButtonColor = false
							pb.BorderSizePixel = 0
							pb.ZIndex = 15
							pb.Parent = hdrTile
							makeCorner(pb, 6)
							local pStroke = makeStroke(pb, common.color.stroke, 1, 0.3)

							local swatch = Instance.new('Frame')
							swatch.Position = UDim2.fromOffset(4, 5)
							swatch.Size = UDim2.fromOffset(8, 8)
							swatch.BorderSizePixel = 0
							swatch.ZIndex = 16
							swatch.Parent = pb
							makeCorner(swatch, 999)

							local pLbl = Instance.new('TextLabel')
							pLbl.Position = UDim2.fromOffset(14, 0)
							pLbl.Size = UDim2.new(1, -16, 1, 0)
							pLbl.BackgroundTransparency = 1
							pLbl.FontFace = common.font.bold
							pLbl.Text = which
							pLbl.TextSize = 11
							pLbl.ZIndex = 16
							pLbl.Parent = pb

							local function refreshPill()
								local c = shared.getSweepColor and shared.getSweepColor(which) or {255, 255, 255}
								swatch.BackgroundColor3 = Color3.fromRGB(c[1] or 255, c[2] or 255, c[3] or 255)
								local on = (shared.sweepTarget == which)
								pb.BackgroundColor3 = on and common.color.tileHover or common.color.bar
								pLbl.TextColor3 = on and common.color.white or common.color.textDim
								pStroke.Color = on and common.color.white or common.color.stroke
								pStroke.Transparency = on and 0 or 0.35
							end
							refreshPill()
							track(shared.on('sweepTargetChanged', refreshPill))
							track(shared.on('sweepColorsChanged', refreshPill))
							pb.MouseButton1Click:Connect(function()
								if shared.setSweepTarget then
									shared.setSweepTarget(shared.sweepTarget == which and 'live' or which)
								end
							end)
						end
						makeSweepHdrPill('L', 8)
						makeSweepHdrPill('H', 8 + pillW + 4)
					end

					bindWinHeaderHover(hdrTile, win.name, tx, ty + tileH + 4, tileW)
					hdrTile.MouseButton2Click:Connect(openWindowMenu)
				else
					local slot = win.slots[sk]
					local btn = Instance.new('TextButton')
					btn.Name = sk
					btn.Position = UDim2.fromOffset(tx, ty)
					btn.Size = UDim2.fromOffset(tileW, tileH)
					btn.BackgroundColor3 = common.color.tile
					btn.Text = ''
					btn.AutoButtonColor = false
					btn.BorderSizePixel = 0
					btn.ClipsDescendants = true
					btn.ZIndex = 11
					btn.Parent = frame
					makeCorner(btn, 15)
					makeStroke(btn, common.color.strokeDim, 1.5, 0.3)

					local isMixedPool = (shared.isWindowMixedRestricted and shared.isWindowMixedRestricted(win)) == true
					local slotBadText = nil
					if slot then
						if shared.isSlotRestricted and shared.isSlotRestricted(win.kind, slot, win) then
							slotBadText = 'Restricted'
						elseif win.kind == 'group' and type(slot.selections) == 'table' and #slot.selections > 0 then
							local resolved = fixtureEngine.resolveSelections(slot.selections, false)
							if #resolved == 0 then
								slotBadText = 'No Fixtures'
							end
						end
					end

					if slot and isMixedPool and not slotBadText then

						local warnBadge = Instance.new('Frame')
						warnBadge.Name = 'MixedPoolWarnBadge'
						warnBadge.AnchorPoint = Vector2.new(1, 0)
						warnBadge.Position = UDim2.new(1, -5, 0, 5)
						warnBadge.Size = UDim2.fromOffset(18, 18)
						warnBadge.BackgroundColor3 = Color3.fromRGB(245, 175, 25)
						warnBadge.BorderSizePixel = 0
						warnBadge.ZIndex = 20
						warnBadge.Parent = btn
						makeCorner(warnBadge, 999)

						local warnLbl = Instance.new('TextLabel')
						warnLbl.Size = UDim2.fromScale(1, 1)
						warnLbl.BackgroundTransparency = 1
						warnLbl.FontFace = common.font.bold
						warnLbl.Text = '!'
						warnLbl.TextColor3 = common.color.black
						warnLbl.TextSize = 13
						warnLbl.ZIndex = 21
						warnLbl.Parent = warnBadge

						track(runService.RenderStepped:Connect(function()
							if not warnBadge.Parent then return end
							local pulse = 0.5 + 0.5 * math.sin(os.clock() * 4.5)
							warnBadge.BackgroundTransparency = 0.05 + pulse * 0.45
							warnLbl.TextTransparency = pulse * 0.25
						end))
					end

					if slotBadText then
						local sov = Instance.new('TextButton')
						sov.Name = 'RestrictedSlotOverlay'
						sov.Text = ''
						sov.AutoButtonColor = false
						sov.Size = UDim2.fromScale(1, 1)
						sov.BackgroundColor3 = Color3.fromRGB(32, 12, 14)
						sov.BackgroundTransparency = 0.16
						sov.BorderSizePixel = 0
						sov.Active = true
						sov.ZIndex = 25
						sov.Parent = btn
						makeCorner(sov, 15)
						makeStroke(sov, common.color.red, 1.5, 0.3)

						local sico = common.makeIcon(sov, 'bad', math.max(16, math.min(24, math.floor(tileH * 0.28))), common.color.red, 26)
						sico.AnchorPoint = Vector2.new(0.5, 0.5)
						sico.Position = UDim2.new(0.5, 0, 0.5, -10)

						local slbl = Instance.new('TextLabel')
						slbl.AnchorPoint = Vector2.new(0.5, 0.5)
						slbl.Position = UDim2.new(0.5, 0, 0.5, 11)
						slbl.Size = UDim2.new(1, -8, 0, 18)
						slbl.BackgroundTransparency = 1
						slbl.FontFace = common.font.bold
						slbl.Text = slotBadText
						slbl.TextColor3 = common.color.red
						slbl.TextSize = math.max(11, math.min(13, math.floor(tileW * 0.14)))
						slbl.TextTruncate = Enum.TextTruncate.AtEnd
						slbl.ZIndex = 26
						slbl.Parent = sov
					end

					if slot then
						local isColorTile = (win.kind == 'color' and slot.colors and #slot.colors > 0)
						local isTexTile = (win.kind == 'texture' and slot.texDef ~= nil)
						local lbl = nil
						if not isColorTile then
							lbl = Instance.new('TextLabel')
							if isTexTile then
								local img = Instance.new('ImageLabel')
								img.Position = UDim2.fromOffset(8, 6)
								img.Size = UDim2.new(1, -16, 0.46, -4)
								img.BackgroundColor3 = common.color.black
								img.Image = tostring(slot.texDef.tex or '')
								img.ScaleType = Enum.ScaleType.Fit
								img.ZIndex = 12
								img.Parent = btn
								makeCorner(img, 6)

								lbl.Position = UDim2.new(0, 6, 0.46, 2)
								lbl.Size = UDim2.new(1, -12, 0.54, -16)
								lbl.TextSize = 14
								lbl.TextWrapped = true
							else
								lbl.Position = UDim2.fromOffset(6, 4)
								lbl.Size = UDim2.new(1, -12, 1, -18)
								lbl.TextSize = 19
								lbl.TextWrapped = true
							end
							lbl.BackgroundTransparency = 1
							lbl.FontFace = common.font.regular
							lbl.Text = slot.name or ((win.kind == 'intensity' or win.kind == 'iris') and `{slot.value or 0}%`) or lt('unnamed')
							lbl.TextColor3 = common.color.white
							lbl.ZIndex = 12
							lbl.Parent = btn
						end

						local bar = nil
						if win.kind == 'effect' or win.kind == 'step' or win.kind == 'group' or win.kind == 'position' or win.kind == 'timecode' or win.kind == 'intensity' or win.kind == 'iris' or win.kind == 'gobo' or win.kind == 'gif' or win.kind == 'texture' or win.kind == 'pyro' or win.kind == 'firework' or win.kind == 'songs' or win.kind == 'filter' or win.kind == 'macros' or win.kind == 'blurtricks' or win.kind == 'matricks' then
							bar = Instance.new('Frame')
							bar.AnchorPoint = Vector2.new(0.5, 1)
							bar.Position = UDim2.new(0.5, 0, 1, -7)
							bar.Size = UDim2.new(0.64, 0, 0, 4)
							bar.BackgroundColor3 = common.color.tileHover
							bar.BorderSizePixel = 0
							bar.ZIndex = 12
							bar.Parent = btn
							makeCorner(bar, 999)

							local fxKey = `{win.id}:{sk}`
							local function updateBar()
								local isAct = false
								if win.kind == 'effect' then
									isAct = effectEngine.isRunning(fxKey)
								elseif win.kind == 'step' then
									isAct = (shared.activeSteps[fxKey] == true)
								elseif win.kind == 'group' then
									isAct = shared.isSelectionsActive(slot.selections)
								elseif win.kind == 'position' then
									isAct = (shared.activePositions and shared.activePositions[fxKey] == true)
								elseif win.kind == 'timecode' then
									isAct = (timecodeEngine and timecodeEngine.isPlaying(fxKey) == true)
								elseif win.kind == 'intensity' then
									local avg = #shared.selections > 0 and fixtureEngine.getSelectionAvgAttr(shared.selections, 'dim') or nil
									isAct = (avg ~= nil and math.abs(avg - (tonumber(slot.value) or 0)) <= 1.2)
								elseif win.kind == 'iris' then
									local avg = #shared.selections > 0 and fixtureEngine.getSelectionAvgAttr(shared.selections, 'iris') or nil
									isAct = (avg ~= nil and math.abs(avg - (tonumber(slot.value) or 100)) <= 1.5)
								elseif win.kind == 'gobo' then
									if #shared.selections > 0 then
										local avg = fixtureEngine.getSelectionAvgAttr(shared.selections, 'gobo')
										local selDecal, selCustom = nil, false
										if fixtureEngine.getSelectionCustomGobo then
											selDecal, selCustom = fixtureEngine.getSelectionCustomGobo(shared.selections)
										end
										if type(slot.decalId) == 'string' and slot.decalId ~= '' then
											isAct = (selDecal == slot.decalId and avg ~= nil and avg > 0.5)
										elseif type(slot.customPoints) == 'table' and #slot.customPoints >= 2 then
											isAct = (selCustom == true and shared.activeGoboSlot == fxKey and avg ~= nil and avg > 0.5)
										else
											isAct = (selDecal == nil and not selCustom and avg ~= nil and math.round(avg) == math.round(tonumber(slot.gobo) or 0))
										end
									end
								elseif win.kind == 'gif' then
									isAct = (shared.activeGifSlots and shared.activeGifSlots[fxKey] == true)
										or (shared.tdRuntime and shared.tdRuntime.isPlaying and shared.tdRuntime.isPlaying(fxKey) == true)
								elseif win.kind == 'texture' then
									isAct = (shared.activeTextureSlot == fxKey)
								elseif win.kind == 'pyro' then
									isAct = (shared.activePyroSlots and shared.activePyroSlots[fxKey] == true)
								elseif win.kind == 'firework' then
									isAct = (shared.activeFireworkSlots and shared.activeFireworkSlots[fxKey] == true)
								elseif win.kind == 'songs' then
									local ast = shared.audioEngine and shared.audioEngine.getState and shared.audioEngine.getState()
									isAct = (ast and ast.playing and not ast.paused and ast.songId == slot.songId) == true
								elseif win.kind == 'filter' then
									local ast = shared.audioEngine and shared.audioEngine.getState and shared.audioEngine.getState()
									isAct = (ast and ast.activeFilterKey == fxKey) == true
								elseif win.kind == 'macros' then
									isAct = (shared.macrosEngine and shared.macrosEngine.isRunning and shared.macrosEngine.isRunning(fxKey)) == true
								elseif win.kind == 'blurtricks' or win.kind == 'matricks' then
									isAct = (shared.activeMatricks == fxKey)
								end
								bar.BackgroundColor3 = isAct and accent or common.color.tileHover
							end
							updateBar()
							if win.kind == 'effect' then
								track(shared.on('effectStateChanged', function(k)
									if k == fxKey then updateBar() end
								end))
							elseif win.kind == 'step' then
								track(shared.on('stepStateChanged', function(k)
									if k == fxKey then updateBar() end
								end))
							elseif win.kind == 'group' then
								track(shared.on('selectionChanged', updateBar))
							elseif win.kind == 'position' then
								track(shared.on('positionStateChanged', updateBar))
							elseif win.kind == 'timecode' then
								track(shared.on('timecodeStateChanged', updateBar))
							elseif win.kind == 'intensity' then
								track(shared.on('selectionChanged', updateBar))
								track(shared.on('attrChanged', function(attr)
									if attr == nil or attr == 'dim' then updateBar() end
								end))
							elseif win.kind == 'iris' then
								track(shared.on('selectionChanged', updateBar))
								track(shared.on('attrChanged', function(attr)
									if attr == nil or attr == 'iris' then updateBar() end
								end))
							elseif win.kind == 'gobo' then
								track(shared.on('selectionChanged', updateBar))
								track(shared.on('attrChanged', function(attr)
									if attr == nil or attr == 'gobo' or attr == 'wheel' then updateBar() end
								end))
							elseif win.kind == 'gif' then
								track(shared.on('addonsChanged', function(sys)
									if sys == nil or sys == 'gif' or sys == 'tdvisual' then updateBar() end
								end))
							elseif win.kind == 'texture' then
								track(shared.on('textureStateChanged', updateBar))
							elseif win.kind == 'pyro' then
								track(shared.on('pyroStateChanged', updateBar))
							elseif win.kind == 'firework' then
								track(shared.on('fireworkStateChanged', updateBar))
							elseif win.kind == 'songs' or win.kind == 'filter' then
								track(shared.on('audioStateChanged', updateBar))
							elseif win.kind == 'macros' then
								track(shared.on('macroStateChanged', updateBar))
							elseif win.kind == 'blurtricks' or win.kind == 'matricks' then
								track(shared.on('encoderStateChanged', updateBar))
							end
						elseif isColorTile then
							local diam = math.max(24, math.min(tileW - 14, tileH - 14))
							local circle = Instance.new('Frame')
							circle.AnchorPoint = Vector2.new(0.5, 0.5)
							circle.Position = UDim2.fromScale(0.5, 0.5)
							circle.Size = UDim2.fromOffset(diam, diam)
							circle.BorderSizePixel = 0
							circle.ZIndex = 12
							circle.Parent = btn
							buildColorCircle(circle, slot.colors, 12)
						end

						local slotKeyFull = `{win.id}:{sk}`
						local function resolvePoolTargets(fixtureKind)
							if type(slot.targets) == 'table' and #slot.targets > 0 then
								return slot.targets
							end
							if shared.selections and #shared.selections > 0 then
								local resolved = fixtureEngine.resolveSelections(shared.selections, false)
								local names, seen = {}, {}
								for _, u in ipairs(resolved) do
									local uCat = (u.modDef and u.modDef.category) or (fixtureEngine.getFixtureCategory and fixtureEngine.getFixtureCategory(u.fixture)) or 'main'
									if (u.fixture == fixtureKind or uCat == fixtureKind) and u.model then
										local key = u.groupKey or u.model.Name
										if not seen[key] then
											seen[key] = true
											table.insert(names, key)
										end
									end
								end
								if #names > 0 then return names end
							end
							return nil
						end
						if (win.kind == 'effect' and (slot.triggerMode == 'hold' or slot.triggerMode == 'flash')) or (win.kind == 'pyro' and slot.mode == 'hold') then
							local holdingThis = false
							btn.InputBegan:Connect(function(inp)
								if shared.slotPickMode then return end
								if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
									holdingThis = true
									if win.kind == 'pyro' then
										shared.activePyroSlots = shared.activePyroSlots or {}
										shared.activePyroSlots[slotKeyFull] = true
										shared.emit('pyroStateChanged')
										shared.sendAddonAction('pyro', {
											op = 'on', channelKey = slotKeyFull, presetId = slot.presetId,
											height = slot.height, color = slot.color, targets = resolvePoolTargets('pyro'),
										})
									else
										effectEngine.startHold(slotKeyFull, slot, true)
									end
								end
							end)
							track(userInput.InputEnded:Connect(function(inp)
								if holdingThis and (inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch) then
									holdingThis = false
									if win.kind == 'pyro' then
										if shared.activePyroSlots then shared.activePyroSlots[slotKeyFull] = nil end
										shared.emit('pyroStateChanged')
										shared.sendAddonAction('pyro', {op = 'off', channelKey = slotKeyFull, presetId = slot.presetId})
									else
										effectEngine.stopHold(slotKeyFull, true)
									end
								end
							end))
							table.insert(conns, function()
								if holdingThis then
									holdingThis = false
									if win.kind == 'pyro' then
										if shared.activePyroSlots then shared.activePyroSlots[slotKeyFull] = nil end
										shared.sendAddonAction('pyro', {op = 'off', channelKey = slotKeyFull, presetId = slot.presetId})
									else
										effectEngine.stopHold(slotKeyFull, true)
									end
								end
							end)
						else
							btn.MouseButton1Click:Connect(function()
								if shared.slotPickMode then return end
								local slotPart = common.parts.missingFor(win.kind, slot)
								if slotPart then
									ctx.modalHost:openAlert('not installed', `this slot needs the part "{slotPart.name}"`)
									return
								end
								if win.kind == 'effect' then
									effectEngine.toggle(slotKeyFull, slot, true)
								elseif win.kind == 'group' then
									if slot.selections then
										if slot.speakerRole and shared.audioEngine and shared.audioEngine.applyGroupSpeakerRole then
											shared.audioEngine.applyGroupSpeakerRole(slot.selections, slot.speakerRole, true)
										end
										local addModifier = userInput:IsKeyDown(Enum.KeyCode.LeftShift)
											or userInput:IsKeyDown(Enum.KeyCode.RightShift)
											or userInput:IsKeyDown(Enum.KeyCode.LeftControl)
											or userInput:IsKeyDown(Enum.KeyCode.RightControl)
										if addModifier then
											shared.addGroupSelections(slot.selections)
										else
											shared.setGroupSelections(slot.selections)
										end
									end
								elseif win.kind == 'step' then
									if stepEngine.isRunning and stepEngine.isRunning(slotKeyFull) then
										stepEngine.stop(slotKeyFull, true)
									else
										stepEngine.trigger(slotKeyFull, slot, true)
									end
								elseif win.kind == 'position' then
									fixtureEngine.recallPositionPreset(slotKeyFull, slot, true)
								elseif win.kind == 'timecode' then
									if timecodeEngine then
										timecodeEngine.toggle(slotKeyFull, slot, true)
									end
								elseif win.kind == 'intensity' then
									if #shared.selections == 0 then
										ctx.modalHost:openAlert('no selections', 'select fixtures or a group first')
										return
									end
									if shared.pushUndo and fixtureEngine.captureAllBaseSnapshot then
										shared.pushUndo({
											kind = 'fixtures',
											label = `intensity {slot.value or 0}%`,
											data = fixtureEngine.captureAllBaseSnapshot(),
										})
									end
									fixtureEngine.setAttrOnSelections(shared.selections, 'dim', tonumber(slot.value) or 0, 'raw', true)
								elseif win.kind == 'iris' then
									if #shared.selections == 0 then
										ctx.modalHost:openAlert('no selections', 'select fixtures or a group first')
										return
									end
									if shared.pushUndo and fixtureEngine.captureAllBaseSnapshot then
										shared.pushUndo({
											kind = 'fixtures',
											label = `iris {slot.value or 100}%`,
											data = fixtureEngine.captureAllBaseSnapshot(),
										})
									end
									fixtureEngine.setAttrOnSelections(shared.selections, 'iris', math.clamp(tonumber(slot.value) or 100, 5, 100), 'raw', true)
								elseif win.kind == 'gobo' then
									if #shared.selections == 0 then
										ctx.modalHost:openAlert('no selections', 'select fixtures or a group first')
										return
									end
									if shared.pushUndo and fixtureEngine.captureAllBaseSnapshot then
										shared.pushUndo({
											kind = 'fixtures',
											label = (common.goboPresets and common.goboPresets[math.round(tonumber(slot.gobo) or 0)] and common.goboPresets[math.round(tonumber(slot.gobo) or 0)].name) or `gobo {slot.gobo or 0}`,
											data = fixtureEngine.captureAllBaseSnapshot(),
										})
									end
									local gNum = math.round(tonumber(slot.gobo) or 0)
									shared.activeGoboSlot = slotKeyFull
									if fixtureEngine.setCustomGoboOnSelections then
										fixtureEngine.setCustomGoboOnSelections(shared.selections, slot.decalId, slot.customPoints)
									end
									fixtureEngine.setAttrOnSelections(shared.selections, 'gobo', gNum, 'raw', true)
									fixtureEngine.setAttrOnSelections(shared.selections, 'wheel', (gNum > 0 or slot.decalId or slot.customPoints) and 100 or 0, 'raw', false)
									if slot.spin ~= nil then
										fixtureEngine.setAttrOnSelections(shared.selections, 'gobo spin', tonumber(slot.spin) or 0, 'raw', true)
									end
									shared.emit('attrChanged', 'gobo')
								elseif win.kind == 'pyro' then
									shared.activePyroSlots = shared.activePyroSlots or {}
									local mode = slot.mode or 'on'
									local targets = resolvePoolTargets('pyro')
									if mode == 'pulse' then
										local dur = tonumber(slot.duration) or 1.0
										shared.activePyroSlots[slotKeyFull] = true
										shared.emit('pyroStateChanged')
										shared.sendAddonAction('pyro', {
											op = 'pulse', channelKey = slotKeyFull, presetId = slot.presetId,
											duration = dur, height = slot.height, color = slot.color, targets = targets,
										})
										task.delay(dur, function()
											if shared.activePyroSlots then shared.activePyroSlots[slotKeyFull] = nil end
											shared.emit('pyroStateChanged')
										end)
									else
										local nextOn = not (shared.activePyroSlots[slotKeyFull] == true)
										shared.activePyroSlots[slotKeyFull] = nextOn or nil
										shared.emit('pyroStateChanged')
										shared.sendAddonAction('pyro', {
											op = nextOn and (mode == 'rand' and 'rand' or 'on') or 'off',
											channelKey = slotKeyFull, presetId = slot.presetId,
											height = slot.height, color = slot.color, targets = targets,
										})
									end
								elseif win.kind == 'firework' then
									shared.activeFireworkSlots = shared.activeFireworkSlots or {}
									shared.activeFireworkSlots[slotKeyFull] = true
									shared.emit('fireworkStateChanged')
									shared.sendAddonAction('firework', {
										engine = slot.engine,
										omegaEffect = slot.omegaEffect,
										omegaFrom = slot.omegaFrom,
										omegaTo = slot.omegaTo,
										omegaCount = slot.omegaCount,
										omegaInterval = slot.omegaInterval,
										omegaStartRot = slot.omegaStartRot,
										omegaEndRot = slot.omegaEndRot,
										omegaSequence = slot.omegaSequence,
										presetId = slot.presetId, shape = slot.shape,
										altitude = slot.altitude, speed = slot.speed, spread = slot.spread,
										stars = slot.stars, gravity = slot.gravity, life = slot.life,
										color = slot.color, color2 = slot.color2,
										rainbow = slot.rainbow, crackle = slot.crackle,
										customPoints = slot.customPoints,
										targets = resolvePoolTargets('fireworks'),
									})
									task.delay(0.8, function()
										if shared.activeFireworkSlots then shared.activeFireworkSlots[slotKeyFull] = nil end
										shared.emit('fireworkStateChanged')
									end)
								elseif win.kind == 'texture' and slot.texDef then
									if #shared.selections == 0 then
										ctx.modalHost:openAlert('no selections', 'select fixtures with beams or a group first')
										return
									end
									local applied = fixtureEngine.applyBeamTexturePreset(shared.selections, slot.texDef, true, slotKeyFull)
									if applied == 0 then
										ctx.modalHost:openAlert('no beams found', 'selected fixtures have no Beam instances')
									end
								elseif win.kind == 'songs' then
									if shared.audioEngine and slot.songId then
										local ast = shared.audioEngine.getState()
										if ast.playing and not ast.paused and ast.songId == slot.songId then
											shared.audioEngine.stopSong(true)
										else
											shared.audioEngine.playSong(slot.songId, slot.name, true, {speed = slot.speed, pitch = slot.pitch})
										end
									end
								elseif win.kind == 'filter' then
									if shared.audioEngine then
										local ast = shared.audioEngine.getState()
										if ast.activeFilterKey == slotKeyFull then
											shared.audioEngine.applyFilterGraph(nil, nil, true)
										else
											shared.audioEngine.applyFilterGraph(slot.graph, slotKeyFull, true)
										end
									end
								elseif win.kind == 'macros' then
									if shared.macrosEngine then
										if shared.macrosEngine.isRunning(slotKeyFull) then
											shared.macrosEngine.stop(slotKeyFull)
										else
											shared.macrosEngine.run(slotKeyFull, slot)
										end
									end
								elseif win.kind == 'blurtricks' or win.kind == 'matricks' then
									shared.activeMatricks = slotKeyFull
									shared.tricks.selBlocks = slot.blocks
									shared.tricks.selWings = slot.wings
									shared.tricks.selGroups = slot.groups
									shared.tricks.shuffle = (slot.order == 'shuffle')
									shared.sweepTiming = {
										delayFrom = 0,
										delayTo = tonumber(slot.delayTo) or 0,
										fadeFrom = 0,
										fadeTo = tonumber(slot.fadeTo) or 0,
										mode = slot.sweepMode or 'left',
									}
									fixtureEngine.refreshSelectionHighlight()
									shared.emit('encoderStateChanged')
								elseif win.kind == 'gif' then
									if type(slot.nodeGraph) == 'table' and type(slot.nodeGraph.nodes) == 'table' then
										if shared.tdRuntime and shared.tdRuntime.isTDGraph and shared.tdRuntime.isTDGraph(slot.nodeGraph) then
											if shared.tdRuntime.isPlaying(slotKeyFull) then
												shared.tdRuntime.stop(slotKeyFull, true)
											else
												shared.tdRuntime.play(slotKeyFull, slot.nodeGraph, true)
											end
											return
										end
										local isPlaying = (shared._gifNodeStoppers and shared._gifNodeStoppers[slotKeyFull] ~= nil)
											or (shared.activeGifSlots and shared.activeGifSlots[slotKeyFull] == true)
										if isPlaying then
											if shared._gifNodeStoppers and shared._gifNodeStoppers[slotKeyFull] then
												shared._gifNodeStoppers[slotKeyFull]()
												shared._gifNodeStoppers[slotKeyFull] = nil
											else
												shared.sendAddonAction('gif', {op = 'stop', runKey = slotKeyFull, slotKey = slotKeyFull})
											end
										else

											local nodeById = {}
											local inLinks = {}
											local outNodes = {}
											for _, nd in ipairs(slot.nodeGraph.nodes) do
												nodeById[nd.id] = nd
												if nd.kind == 'DisplayGroup' then table.insert(outNodes, nd) end
											end
											for _, lk in ipairs(slot.nodeGraph.links or {}) do
												inLinks[lk.to] = inLinks[lk.to] or {}
												table.insert(inLinks[lk.to], lk.from)
											end
											if #outNodes == 0 then
												table.insert(outNodes, {id = 'default_out', kind = 'DisplayGroup', params = {group = '__all__'}})
											end

											local function findUpstreamChop(startId, depth)
												if (depth or 0) > 6 then return nil end
												for _, srcId in ipairs(inLinks[startId] or {}) do
													local sn = nodeById[srcId]
													if sn then
														if sn.kind == 'AudioAnalyze' or sn.kind == 'AudioTrigger' then
															return sn.params or {}
														elseif sn.kind == 'Transform' or sn.kind == 'Level' or sn.kind == 'Composite' then
															local f = findUpstreamChop(srcId, (depth or 0) + 1)
															if f then return f end
														end
													end
												end
												return nil
											end

											local function collectBranch(nodeId, ctxMods, outBg, outLayers, depth)
												if (depth or 0) > 10 then return end
												local nd = nodeById[nodeId]
												if not nd then return end
												local p = nd.params or {}
												local mods = table.clone(ctxMods)
												if nd.kind == 'Composite' then
													mods.blend = p.op or 'over'
													mods.mixAlpha = tonumber(p.alpha) or 1.0
													local ch = findUpstreamChop(nodeId, 0)
													if ch then mods.chop = ch end
												elseif nd.kind == 'Level' then
													mods.opacity = tonumber(p.opacity) or 1.0
													if p.color then mods.tint = p.color end
													mods.levelReact = p.react or 'none'
													local ch = findUpstreamChop(nodeId, 0)
													if ch then mods.chop = ch end
												elseif nd.kind == 'Transform' then
													mods.scale = tonumber(p.scale) or 1.0
													mods.rotate = tonumber(p.rotate) or 0
													mods.rotStep = tonumber(p.rotStep) or 0
													mods.offsetX = tonumber(p.offsetX) or 0
													mods.offsetY = tonumber(p.offsetY) or 0
													mods.txReact = p.react or 'none'
													local ch = findUpstreamChop(nodeId, 0)
													if ch then mods.chop = ch end
												elseif nd.kind == 'GifSource' then
													outBg.gif = p.gifName or 'Example'
													outBg.fitMode = p.fitMode or 'slice'
													outBg.speed = tonumber(p.speed) or 1.0
													return
												elseif nd.kind == 'ShapeDecal' then
													local ch = mods.chop or findUpstreamChop(nodeId, 0)
													table.insert(outLayers, {
														shape = p.shape or 'square',
														color = mods.tint or p.color or '255,255,255',
														priority = math.clamp(math.round(tonumber(p.priority) or 2), 1, 20),
														count = math.clamp(math.round(tonumber(p.count) or 4), 1, 12),
														spacing = math.clamp(tonumber(p.spacing) or 0.12, 0.03, 0.4),
														motion = p.motion or 'zoomOut',
														fitMode = p.fitMode or 'slice',
														speed = tonumber(p.speed) or 1.0,
														scale = mods.scale or 1.0,
														rotate = mods.rotate or 0,
														rotStep = mods.rotStep or 0,
														offsetX = mods.offsetX or 0,
														offsetY = mods.offsetY or 0,
														txReact = mods.txReact or 'none',
														opacity = (mods.opacity or 1.0) * (mods.mixAlpha or 1.0),
														levelReact = mods.levelReact or 'none',
														blend = mods.blend or 'over',
														chop = ch,
													})
													return
												end
												for _, srcId in ipairs(inLinks[nodeId] or {}) do
													collectBranch(srcId, mods, outBg, outLayers, (depth or 0) + 1)
												end
											end

											local mergedByGroup = {}
											local groupOrder = {}
											local hasAnyChop = false
											for _, outNd in ipairs(outNodes) do
												local outBg = {}
												local outLayers = {}
												for _, srcId in ipairs(inLinks[outNd.id] or {}) do
													collectBranch(srcId, {}, outBg, outLayers, 0)
												end
												if not outBg.gif and #outLayers == 0 then
													for _, nd in ipairs(slot.nodeGraph.nodes) do
														if nd.kind == 'GifSource' then
															outBg.gif = (nd.params and nd.params.gifName) or 'Example'
															outBg.fitMode = (nd.params and nd.params.fitMode) or 'slice'
															outBg.speed = (nd.params and tonumber(nd.params.speed)) or 1.0
														elseif nd.kind == 'ShapeDecal' then
															local p = nd.params or {}
															table.insert(outLayers, {shape = p.shape or 'star', color = p.color or '255,255,255', motion = p.motion or 'zoomOut', fitMode = p.fitMode or 'slice', speed = tonumber(p.speed) or 1.0, opacity = 1.0, blend = 'over'})
														end
													end
												end
												local tgtGrp = (outNd.params and outNd.params.group) or '__all__'
												local bucket = mergedByGroup[tgtGrp]
												if not bucket then
													bucket = {group = tgtGrp, bg = outBg, layers = {}}
													mergedByGroup[tgtGrp] = bucket
													table.insert(groupOrder, tgtGrp)
												elseif outBg.gif and not bucket.bg.gif then
													bucket.bg = outBg
												end
												for _, ly in ipairs(outLayers) do
													if ly.chop then hasAnyChop = true end
													table.insert(bucket.layers, ly)
												end
											end

											local runKeys = {}
											for idx, grpKey in ipairs(groupOrder) do
												local bucket = mergedByGroup[grpKey]
												local rk = (#groupOrder == 1) and slotKeyFull or (`{slotKeyFull}::grp_{idx}`)
												table.insert(runKeys, rk)
												shared.sendAddonAction('gif', {
													op = 'play',
													visualMode = bucket.bg.gif and 'composite' or 'shape',
													gif = bucket.bg.gif,
													fitMode = bucket.bg.fitMode or 'slice',
													speed = bucket.bg.speed or 1.0,
													layers = bucket.layers,
													group = bucket.group,
													runKey = rk,
													slotKey = slotKeyFull,
												})
											end

											shared._gifNodeStoppers = shared._gifNodeStoppers or {}
											local streamConn = nil
											if hasAnyChop then
												local lastSend = 0
												streamConn = runService.RenderStepped:Connect(function()
													local now = os.clock()
													if (now - lastSend) < 0.065 then return end
													lastSend = now
													local lv = shared.audioLevels or {}
													shared.sendAddonAction('gif', {
														op = 'audioLevels',
														sub = math.round((lv.sub or 0) * 1000) / 1000,
														mid = math.round((lv.mid or 0) * 1000) / 1000,
														peak = math.round((lv.peak or 0) * 1000) / 1000,
														master = math.round((lv.master or 0) * 1000) / 1000,
													})
												end)
											end
											shared._gifNodeStoppers[slotKeyFull] = function()
												if streamConn then streamConn:Disconnect(); streamConn = nil end
												for _, rk in ipairs(runKeys) do
													shared.sendAddonAction('gif', {op = 'stop', runKey = rk, slotKey = slotKeyFull})
												end
											end
										end
										return
									end
									local patchedDisplays = fixtureEngine.getUnits('display', 'main')
									if #patchedDisplays == 0 then
										ctx.modalHost:openAlert('no displays patched', 'add display fixtures inside Rig > main > display first')
										return
									end
									local isPlaying = shared.activeGifSlots and shared.activeGifSlots[slotKeyFull] == true
									if isPlaying then
										shared.sendAddonAction('gif', {op = 'stop', runKey = slotKeyFull, slotKey = slotKeyFull})
										shared.emit('recordEvent', {kind = 'gif', key = slotKeyFull, active = false})
									else
										local gifPayload = slot.gifDef or slot.gifName
										if gifPayload then
											local targetIndices = nil
											if not slot.group and #shared.selections > 0 then
												local dispUnits = fixtureEngine.resolveSelections(shared.selections, false)
												local names, seen = {}, {}
												for _, u in dispUnits do
													if u.fixture == 'display' and u.model and not seen[u.model.Name] then
														seen[u.model.Name] = true
														table.insert(names, u.model.Name)
													end
												end
												if #names > 0 then targetIndices = names end
											end
											local targetGroup = slot.group
											if not targetGroup and not targetIndices then
												targetGroup = '__all__'
											end
											shared.sendAddonAction('gif', {
												op = 'play',
												gif = gifPayload,
												group = targetGroup,
												indices = targetIndices,
												runKey = slotKeyFull,
												slotKey = slotKeyFull,
											})
											shared.emit('recordEvent', {
												kind = 'gif',
												key = slotKeyFull,
												active = true,
												gifData = common.deepCopy(gifPayload),
												group = slot.group or targetIndices,
												label = slot.name or slot.gifName or 'gif',
											})
										end
									end
								elseif win.kind == 'color' then
									local target = shared.sweepTarget
									if (target == 'L' or target == 'H') and shared.setSweepColor and slot.colors and slot.colors[1] then
										local v = slot.colors[1]
										local rgb
										if typeof(v) == 'Color3' then
											rgb = {math.round(v.R * 255), math.round(v.G * 255), math.round(v.B * 255)}
										elseif type(v) == 'table' then
											rgb = {math.round(tonumber(v[1]) or 255), math.round(tonumber(v[2]) or 255), math.round(tonumber(v[3]) or 255)}
										end
										if rgb then
											shared.setSweepColor(target, rgb, true)
										end
									elseif #shared.selections > 0 then
										local mode = (#slot.colors >= 2) and (slot.mode or 'align') or 'all'
										fixtureEngine.applyColorPreset(shared.selections, slot.colors, mode, true)
									end
								end
							end)
						end

						btn.MouseButton2Click:Connect(function()
							if shared.slotPickMode then
								ctx.onSlotPicked(shared.makeSlotPath(win.name, slot.name))
								return
							end
							local quoteL = win.kind == 'step' and '"' or "'"
							local titleStr = (win.kind == 'color') and '<b>color</b>' or `<b>{quoteL}{slot.name}{quoteL}</b> {win.kind}`
							local menuOpts = {}
							if win.kind == 'group' and type(slot.selections) == 'table' then
								local hasSpk = false
								for _, s in ipairs(slot.selections) do
									local fl = type(s) == 'table' and tostring(s.fixture or ''):lower() or ''
									if fl == 'speakers' or fl == 'speaker' then hasSpk = true; break end
								end
								if hasSpk then
									table.insert(menuOpts, {
										label = 'speaker role',
										onClick = function()
											local function setRole(r)
												shared.commitShowfileOp({op = 'patchSlot', winId = winId, slotKey = sk, patch = {speakerRole = r}})
												if shared.audioEngine and shared.audioEngine.applyGroupSpeakerRole then
													shared.audioEngine.applyGroupSpeakerRole(slot.selections, r, true)
												end
											end
											ctx.modalHost:openMenu('speaker role', nil, {
												{label = 'full range', onClick = function() setRole('full') end},
												{label = 'subwoofer',  onClick = function() setRole('sub') end},
												{label = 'top',        onClick = function() setRole('top') end},
											})
										end,
									})
								end
							end
							if win.kind == 'group' and slot.selections and #shared.selections > 0 and not shared.isSelectionsActive(slot.selections) then
								table.insert(menuOpts, {
									label = 'add to selection',
									onClick = function()
										shared.addGroupSelections(slot.selections)
									end,
								})
							end
							if winKind == 'gif' then
								table.insert(menuOpts, {
									label = 'set display group',
									onClick = function()
										local dispGroups = shared.addonsUi and shared.addonsUi.findDisplayGroups and shared.addonsUi.findDisplayGroups() or {}
										local opts = {
											{label = 'selected displays', onClick = function() shared.commitShowfileOp({op = 'patchSlot', winId = winId, slotKey = sk, clearKeys = {'group'}}) end},
											{label = 'all displays', onClick = function() shared.commitShowfileOp({op = 'patchSlot', winId = winId, slotKey = sk, patch = {group = '__all__'}}) end},
										}
										for _, dg in dispGroups do
											table.insert(opts, {
												label = `{dg.name} ({dg.count} displays)`,
												onClick = function()
													shared.commitShowfileOp({op = 'patchSlot', winId = winId, slotKey = sk, patch = {group = dg.name}})
												end,
											})
										end
										ctx.modalHost:openMenu('display target group', 'choose which displays play this gif', opts)
									end,
								})
							end
							if winKind == 'position' then
								table.insert(menuOpts, {
									label = 'update snapshot',
									onClick = function()
										local targetSels = (#shared.selections > 0) and shared.selections or slot.selections
										local snap, cnt = fixtureEngine.capturePositionSnapshot(targetSels)
										if cnt == 0 then
											ctx.modalHost:openAlert('no moving fixtures', 'select moving fixtures or hoists first')
											return
										end
										shared.commitShowfileOp({op = 'patchSlot', winId = winId, slotKey = sk, patch = {selections = targetSels, positions = snap}})
									end,
								})
								table.insert(menuOpts, {
									label = 'fade time',
									onClick = function()
										ctx.modalHost:openSlider({
											title = `'{slot.name}' fade time`,
											subtitle = 'smooth transition duration in seconds',
											min = 0,
											max = 5,
											initial = tonumber(slot.fade) or 0.5,
											format = function(v) return `{common.formatNumber(v)}s` end,
											onAccept = function(v)
												if v ~= nil then
													shared.commitShowfileOp({op = 'patchSlot', winId = winId, slotKey = sk, patch = {fade = v}})
												end
											end,
										})
									end,
								})
							else
								table.insert(menuOpts, {
									label = 'edit',
									onClick = function()
										if winKind == 'effect' then
											local function saveEffSlot(newName, data)
												data.name = newName
												shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = data})
											end
											if slot.kind == 'quickLaser' and editors.openQuickLaserEditor then
												editors.openQuickLaserEditor(ctx.modalHost, slot, ctx.startSlotPicker, saveEffSlot)
											elseif slot.kind == 'cascade3d' and shared.cascade3dEditor and shared.cascade3dEditor.open then
												local liveWinNow = getLiveWin()
												local liveSlot = (liveWinNow and liveWinNow.slots and liveWinNow.slots[sk]) or slot
												shared.cascade3dEditor.open(ctx.modalHost, liveSlot, ctx.startSlotPicker, saveEffSlot)
											elseif slot.kind == 'laserFrames' and editors.openLaserFrameEditor then
												editors.openLaserFrameEditor(ctx.modalHost, slot, ctx.startSlotPicker, saveEffSlot)
											elseif slot.kind == 'pixelFrames' and shared.pixelFrameEditor and shared.pixelFrameEditor.open then
												shared.pixelFrameEditor.open(ctx.modalHost, slot, ctx.startSlotPicker, saveEffSlot)
											elseif slot.kind == 'laserPreset' and editors.openLaserPresetEditorModal then
												editors.openLaserPresetEditorModal(ctx.modalHost, slot, ctx.startSlotPicker, saveEffSlot)
											else
												editors.openEffectEditor(ctx.modalHost, slot, ctx.startSlotPicker, saveEffSlot)
											end
										elseif winKind == 'group' then
											editors.openGroupEditor(ctx.modalHost, slot, function(newName, sels, spkRole)
												if fixtureEngine and fixtureEngine.stampFixtureIdsOnSelections then
													sels = fixtureEngine.stampFixtureIdsOnSelections(sels)
												end
												shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = {name = newName, selections = sels, speakerRole = spkRole}})
												if spkRole and shared.audioEngine and shared.audioEngine.applyGroupSpeakerRole then
													shared.audioEngine.applyGroupSpeakerRole(sels, spkRole, true)
												end
											end)
										elseif winKind == 'step' then
											editors.openStepEditor(ctx.modalHost, slot, ctx.startSlotPicker, function(newName, data)
												data.name = newName
												shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = data})
											end)
										elseif winKind == 'timecode' then
											editors.openTimecodeEditor(ctx.modalHost, slot, ctx.startSlotPicker, function(newName, data)
												data.name = newName
												shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = data})
											end, `{winId}:{sk}`)
										elseif winKind == 'intensity' then
											ctx.modalHost:openSlider({
												title = 'edit intensity',
												min = 0,
												max = 100,
												initial = tonumber(slot.value) or 100,
												integer = true,
												format = function(v) return `{math.round(v)}%` end,
												onAccept = function(v)
													local val = math.clamp(math.round(v or 0), 0, 100)
													shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = {name = `{val}%`, value = val}})
												end,
											})
										elseif winKind == 'iris' then
											ctx.modalHost:openSlider({
												title = 'edit iris',
												min = 5,
												max = 100,
												initial = tonumber(slot.value) or 100,
												integer = true,
												format = function(v) return `{math.round(v)}%` end,
												onAccept = function(v)
													local val = math.clamp(math.round(v or 100), 5, 100)
													shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = {name = `{val}%`, value = val}})
												end,
											})
										elseif winKind == 'gobo' then
											editors.openGoboSlotPicker(ctx.modalHost, slot, function(newName, data)
												data.name = newName
												shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = data})
											end)
										elseif winKind == 'pyro' then
											editors.openPyroSlotPicker(ctx.modalHost, slot, function(newName, data)
												data.name = newName
												shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = data})
											end)
										elseif winKind == 'firework' then
											editors.openFireworkSlotPicker(ctx.modalHost, slot, function(newName, data)
												data.name = newName
												shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = data})
											end)
										elseif winKind == 'gif' then
											local liveWinNow = getLiveWin()
											local liveSlot = (liveWinNow and liveWinNow.slots and liveWinNow.slots[sk]) or slot
											if type(liveSlot.nodeGraph) == 'table' and shared.nodeGraph then
												local editFullKey = `{winId}:{sk}`
												shared.nodeGraph.openEditor(ctx.modalHost, {
													mode = 'gifVisual', existing = liveSlot.nodeGraph,
													onSave = function(newName, graph)
														shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = {name = newName, nodeGraph = graph}})
														if shared.tdRuntime and shared.tdRuntime.isPlaying and shared.tdRuntime.isPlaying(editFullKey) then
															shared.tdRuntime.play(editFullKey, graph, true)
														end
													end,
												})
											else
												editors.openGifSlotPicker(ctx.modalHost, slot, ctx.startSlotPicker, function(newName, data)
													data.name = newName
													shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = data})
												end)
											end
										elseif winKind == 'songs' then
											openSongSlotEditor(sk, slot, false)
										elseif winKind == 'filter' and shared.nodeGraph then
											shared.nodeGraph.openEditor(ctx.modalHost, {
												mode = 'audioFilter', existing = slot.graph,
												onLivePreview = function(g) if shared.audioEngine then shared.audioEngine.applyFilterGraph(g, `{winId}:{sk}`, false) end end,
												onSave = function(newName, graph)
													shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = {name = newName, graph = graph}})
												end,
											})
										elseif winKind == 'macros' and shared.macrosEngine then
											shared.macrosEngine.openEditor(ctx.modalHost, slot, function(newName, data)
												shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = data})
											end)
										elseif winKind == 'blurtricks' or winKind == 'matricks' then
											editors.openMatricksEditor(ctx.modalHost, slot, function(newName, draft)
												draft.name = newName
												shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = draft})
											end)
										elseif winKind == 'texture' then
											editors.openTextureSlotPicker(ctx.modalHost, slot, function(newName, data)
												data.name = newName
												shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = data})
											end)
										elseif winKind == 'color' then
											openColorSlotDesigner(ctx, true, slot, function(defName, outCols, finalMode)
												shared.commitShowfileOp({
													op = 'patchSlot', winId = winId, slotKey = sk,
													patch = {
														name = slot.name or defName,
														colors = outCols,
														mode = finalMode,
													},
												})
											end)
										end
									end,
								})
							end
							if winKind == 'color' and slot.colors and #slot.colors >= 1 then
								local function firstSlotRgb()
									local v = slot.colors[1]
									if typeof(v) == 'Color3' then
										return {math.round(v.R * 255), math.round(v.G * 255), math.round(v.B * 255)}
									elseif type(v) == 'table' then
										return {math.round(tonumber(v[1]) or 255), math.round(tonumber(v[2]) or 255), math.round(tonumber(v[3]) or 255)}
									end
									return nil
								end
								table.insert(menuOpts, {
									label = 'set as Sweep L',
									onClick = function()
										local rgb = firstSlotRgb()
										if rgb and shared.setSweepColor then
											shared.setSweepColor('L', rgb, true)
										end
									end,
								})
								table.insert(menuOpts, {
									label = 'set as Sweep H',
									onClick = function()
										local rgb = firstSlotRgb()
										if rgb and shared.setSweepColor then
											shared.setSweepColor('H', rgb, true)
										end
									end,
								})
							end
							if winKind ~= 'color' and winKind ~= 'intensity' and winKind ~= 'iris' then
								table.insert(menuOpts, {
									label = 'rename',
									onClick = function()
										ctx.modalHost:openTextInput({
											title = `renaming the '{slot.name}' {winKind}`,
											subtitle = 'input a new name for it',
											initial = slot.name,
											validate = function(txt)
												if #txt:gsub('%s+', '') == 0 then return false, 'invalid name', "name can't be empty" end
												return true
											end,
											onAccept = function(newName)
												local clean = newName:gsub('^%s+', ''):gsub('%s+$', '')
												shared.commitShowfileOp({op = 'patchSlot', winId = winId, slotKey = sk, patch = {name = clean}})
											end,
										})
									end,
								})
							end
							for _, opt in {
								{
									label = 'move',
									onClick = function()
										ctx.startSlotTransfer(getLiveWin(), sk, 'move')
									end,
								},
								{
									label = 'copy',
									onClick = function()
										ctx.startSlotTransfer(getLiveWin(), sk, 'copy')
									end,
								},
								{
									label = 'keybind',
									onClick = function()
										keybinds.openBindModal(ctx.modalHost, {
											action = winKind,
											target = `{winId}:{sk}`,
											targetLabel = slot.name,
											category = winKind,
											verb = winKind == 'group' and 'select' or 'trigger',
											triggerMode = (winKind == 'effect') and (slot.triggerMode or 'toggle') or nil,
										})
									end,
								},
								{
									label = 'delete',
									danger = true,
									onClick = function()
										ctx.modalHost:openConfirm('are you sure?', `the '{slot.name}' {winKind} will be deleted`, "i'm sure", function()
											local fullKey = `{winId}:{sk}`
											if winKind == 'effect' then
												effectEngine.stop(fullKey, true)
												shared.sendAction('effect', {key = fullKey, active = false})
											elseif winKind == 'step' then
												stepEngine.stop(fullKey, true)
											elseif winKind == 'position' then
												shared.activePositions[fullKey] = nil
											elseif winKind == 'gif' then
												if shared.tdRuntime and shared.tdRuntime.isPlaying and shared.tdRuntime.isPlaying(fullKey) then
													shared.tdRuntime.stop(fullKey, true)
												end
												if shared.activeGifSlots and shared.activeGifSlots[fullKey] then
													shared.sendAddonAction('gif', {op = 'stop', runKey = fullKey, slotKey = fullKey})
												end
											elseif winKind == 'timecode' and timecodeEngine then
												timecodeEngine.stop(fullKey, true)
											end
											shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = nil})
										end)
									end,
								},
							} do
								table.insert(menuOpts, opt)
							end
							ctx.modalHost:openMenu(titleStr, 'what would you like to do?', menuOpts)
						end)
					else
						local plus = Instance.new('TextLabel')
						plus.Size = UDim2.fromScale(1, 1)
						plus.BackgroundTransparency = 1
						plus.FontFace = common.font.regular
						plus.Text = isMixedPool and '' or '+'
						plus.TextColor3 = common.color.textMuted
						plus.TextSize = 26
						plus.ZIndex = 12
						plus.Parent = btn

						if isMixedPool then
							btn.BackgroundColor3 = Color3.fromRGB(16, 16, 19)
						end

						btn.MouseButton1Click:Connect(function()
							if isMixedPool then
								ctx.modalHost:openAlert('Shared Pool Locked', 'This pool contains restricted items. Copy your accessible item to a separate pool instead.')
								return
							end
							if shared.slotPickMode then return end
							if ctx.completeSlotTransfer and ctx.completeSlotTransfer(getLiveWin(), sk) then return end

							if winKind == 'effect' then
								local function hasPixelFixtureSelection()
									if not shared.selections or #shared.selections == 0 then return false end
									local units = fixtureEngine and fixtureEngine.resolveSelections and fixtureEngine.resolveSelections(shared.selections, false) or {}
									for _, u in ipairs(units) do
										local fn = tostring(u.fixture or ''):lower()
										if fn ~= 'laser' then
											local modN = tostring(u.module or ''):lower()
											if modN:find('pixel', 1, true) or modN:find('cell', 1, true) or modN:find('tube', 1, true) then
												return true
											end
											local useF = u.model and u.model:FindFirstChild('use')
											if useF and useF:FindFirstChild('pixels') then
												return true
											end
										end
									end
									return false
								end
								local effCreateOpts = {
									{
										label = 'create custom effect',
										onClick = function()
											editors.openEffectEditor(ctx.modalHost, nil, ctx.startSlotPicker, function(newName, data)
												data.name = newName
												shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = data, preferEmpty = true})
											end)
										end,
									},
									{
										label = '3d cascading',
										onClick = function()
											if shared.cascade3dEditor and shared.cascade3dEditor.open then
												shared.cascade3dEditor.open(ctx.modalHost, nil, ctx.startSlotPicker, function(newName, data)
													data.name = newName
													shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = data, preferEmpty = true})
												end)
											end
										end,
									},
									{
										label = 'use preset effect',
										onClick = function()
											editors.openEffectPresetPicker(ctx.modalHost, ctx.startSlotPicker, function(newName, data)
												data.name = newName
												shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = data, preferEmpty = true})
											end)
										end,
									},
								}
								if not common.parts.has('cascade') then
									table.remove(effCreateOpts, 2)
								end
								if hasPixelFixtureSelection() and shared.pixelFrameEditor and shared.pixelFrameEditor.open then
									table.insert(effCreateOpts, 2, {
										label = 'pixel frame-by-frame',
										onClick = function()
											shared.pixelFrameEditor.open(ctx.modalHost, nil, ctx.startSlotPicker, function(newName, data)
												data.name = newName
												shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = data, preferEmpty = true})
											end)
										end,
									})
								end
								if editors.isLaserSelection and editors.isLaserSelection() then
									if editors.openQuickLaserEditor then
										table.insert(effCreateOpts, {
											label = 'laser shapes',
											onClick = function()
												editors.openQuickLaserEditor(ctx.modalHost, nil, ctx.startSlotPicker, function(newName, data)
													data.name = newName
													shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = data, preferEmpty = true})
												end)
											end,
										})
									end
									if editors.openLaserFrameEditor then
										table.insert(effCreateOpts, {
											label = 'laser frame-by-frame',
											onClick = function()
												editors.openLaserFrameEditor(ctx.modalHost, nil, ctx.startSlotPicker, function(newName, data)
													data.name = newName
													shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = data, preferEmpty = true})
												end)
											end,
										})
									end
								end
								ctx.modalHost:openMenu('new effect', 'choose how to create this effect', effCreateOpts)
							elseif winKind == 'group' then
								editors.openGroupEditor(ctx.modalHost, nil, function(newName, sels, spkRole)
									if fixtureEngine and fixtureEngine.stampFixtureIdsOnSelections then
										sels = fixtureEngine.stampFixtureIdsOnSelections(sels)
									end
									shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = {name = newName, selections = sels, speakerRole = spkRole}, preferEmpty = true})
									if spkRole and shared.audioEngine and shared.audioEngine.applyGroupSpeakerRole then
										shared.audioEngine.applyGroupSpeakerRole(sels, spkRole, true)
									end
								end)
							elseif winKind == 'step' then
								editors.openStepEditor(ctx.modalHost, nil, ctx.startSlotPicker, function(newName, data)
									data.name = newName
									shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = data, preferEmpty = true})
								end)
							elseif winKind == 'timecode' then
								editors.openTimecodeEditor(ctx.modalHost, nil, ctx.startSlotPicker, function(newName, data)
									data.name = newName
									shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = data, preferEmpty = true})
								end, `{winId}:{sk}`)
							elseif winKind == 'intensity' then
								ctx.modalHost:openSlider({
									title = 'new intensity',
									min = 0,
									max = 100,
									initial = 100,
									integer = true,
									format = function(v) return `{math.round(v)}%` end,
									onAccept = function(v)
										local val = math.clamp(math.round(v or 0), 0, 100)
										shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = {name = `{val}%`, value = val}, preferEmpty = true})
									end,
								})
							elseif winKind == 'iris' then
								ctx.modalHost:openSlider({
									title = 'new iris',
									min = 5,
									max = 100,
									initial = 100,
									integer = true,
									format = function(v) return `{math.round(v)}%` end,
									onAccept = function(v)
										local val = math.clamp(math.round(v or 100), 5, 100)
										shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = {name = `{val}%`, value = val}, preferEmpty = true})
									end,
								})
							elseif winKind == 'gobo' then
								editors.openGoboSlotPicker(ctx.modalHost, nil, function(newName, data)
									data.name = newName
									shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = data, preferEmpty = true})
								end)
							elseif winKind == 'pyro' then
								editors.openPyroSlotPicker(ctx.modalHost, nil, function(newName, data)
									data.name = newName
									shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = data, preferEmpty = true})
								end)
							elseif winKind == 'firework' then
								editors.openFireworkSlotPicker(ctx.modalHost, nil, function(newName, data)
									data.name = newName
									shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = data, preferEmpty = true})
								end)
							elseif winKind == 'gif' then
								local gifOpts = {
									{
										label = 'presets',
										onClick = function()
											editors.openGifSlotPicker(ctx.modalHost, nil, ctx.startSlotPicker, function(newName, data)
												data.name = newName
												shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = data, preferEmpty = true})
											end)
										end,
									},
									{
										label = 'visual presets',
										onClick = function()
											local tdEng = shared.tdRuntime and shared.tdRuntime.getEngine and shared.tdRuntime.getEngine()
											local pList = tdEng and tdEng.Presets and tdEng.Presets.LIST or {}
											local pItems = {}
											for _, pr in ipairs(pList) do
												table.insert(pItems, {
													label = pr.name,
													onClick = function()
														local g = pr.buildGraph()
														shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = {name = pr.name, nodeGraph = g}, preferEmpty = true})
													end,
												})
											end
											if #pItems > 0 then
												ctx.modalHost:openMenu('visual presets', nil, pItems)
											end
										end,
									},
									{
										label = 'node graph',
										onClick = function()
											if shared.nodeGraph then
												shared.nodeGraph.openEditor(ctx.modalHost, {
													mode = 'gifVisual',
													onSave = function(newName, graph)
														shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = {name = newName, nodeGraph = graph}, preferEmpty = true})
													end,
												})
											end
										end,
									},
								}
								if not common.parts.has('visuals') then
									gifOpts = {gifOpts[1]}
								end
								ctx.modalHost:openMenu('add visual', nil, gifOpts)
							elseif winKind == 'songs' then
								openSongSlotEditor(sk, nil, true)
							elseif winKind == 'filter' then
								if shared.nodeGraph then
									shared.nodeGraph.openEditor(ctx.modalHost, {
										mode = 'audioFilter',
										onLivePreview = function(g) if shared.audioEngine then shared.audioEngine.applyFilterGraph(g, `{winId}:{sk}`, false) end end,
										onSave = function(newName, graph)
											shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = {name = newName, graph = graph}, preferEmpty = true})
										end,
									})
								end
							elseif winKind == 'macros' then
								if shared.macrosEngine then
									shared.macrosEngine.openEditor(ctx.modalHost, nil, function(newName, data)
										shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = data, preferEmpty = true})
									end)
								end
							elseif winKind == 'blurtricks' or winKind == 'matricks' then
								editors.openMatricksEditor(ctx.modalHost, nil, function(newName, draft)
									draft.name = newName
									shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = draft, preferEmpty = true})
								end)
							elseif winKind == 'texture' then
								editors.openTextureSlotPicker(ctx.modalHost, nil, function(newName, data)
									data.name = newName
									shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = data, preferEmpty = true})
								end)
							elseif winKind == 'position' then
								if #shared.selections == 0 then
									ctx.modalHost:openAlert('no selections', 'select fixtures or a group first')
									return
								end
								local snap, cnt = fixtureEngine.capturePositionSnapshot(shared.selections)
								if cnt == 0 then
									ctx.modalHost:openAlert('no moving fixtures', 'selected fixtures have no pan/tilt motors or hoists')
									return
								end
								local selsCopy = common.deepCopy(shared.selections)
								ctx.modalHost:openTextInput({
									title = 'making a new position',
									subtitle = 'input a name for it',
									validate = function(txt)
										if #txt:gsub('%s+', '') == 0 then return false, 'invalid name', "name can't be empty" end
										return true
									end,
									onAccept = function(name)
										shared.commitShowfileOp({
											op = 'setSlot', winId = winId, slotKey = sk, preferEmpty = true,
											data = {
												name = name:gsub('^%s+', ''):gsub('%s+$', ''),
												selections = selsCopy,
												positions = snap,
												fade = 0.5,
											},
										})
									end,
								})
							elseif winKind == 'color' then
								openColorSlotDesigner(ctx, false, nil, function(defName, outCols, finalMode)
									shared.commitShowfileOp({
										op = 'setSlot', winId = winId, slotKey = sk, preferEmpty = true,
										data = {
											name = defName,
											colors = outCols,
											mode = finalMode,
										},
									})
								end)
							end
						end)

						btn.MouseButton2Click:Connect(function()
							if not shared.slotPickMode then
								openWindowMenu()
							end
						end)
					end
				end
			end
		end

	elseif win.kind == 'fader' then
		win.slots = win.slots or {}
		makeFullHeaderBar()

		local pad = 6
		local topY = 44
		local bodyH = frame.Size.Y.Offset - topY - pad
		local innerW = frame.Size.X.Offset - pad * 2
		local stripW = math.floor((innerW - (win.w - 1) * pad) / win.w)

		for c = 1, win.w do
			local sk = tostring(c)
			local slot = win.slots[sk]
			local sx = pad + (c - 1) * (stripW + pad)

			local strip = Instance.new('TextButton')
			strip.Name = sk
			strip.Position = UDim2.fromOffset(sx, topY)
			strip.Size = UDim2.fromOffset(stripW, bodyH)
			strip.BackgroundColor3 = common.color.tile
			strip.Text = ''
			strip.AutoButtonColor = false
			strip.BorderSizePixel = 0
			strip.ClipsDescendants = true
			strip.ZIndex = 11
			strip.Parent = frame
			makeCorner(strip, 12)

			if slot then
				if shared.isSlotRestricted and shared.isSlotRestricted('fader', slot, win) then
					local fov = Instance.new('TextButton')
					fov.Name = 'RestrictedFaderOverlay'
					fov.Text = ''
					fov.AutoButtonColor = false
					fov.Size = UDim2.fromScale(1, 1)
					fov.BackgroundColor3 = Color3.fromRGB(32, 12, 14)
					fov.BackgroundTransparency = 0.14
					fov.BorderSizePixel = 0
					fov.Active = true
					fov.ZIndex = 25
					fov.Parent = strip
					makeCorner(fov, 12)
					makeStroke(fov, common.color.red, 1.5, 0.3)

					local fico = common.makeIcon(fov, 'bad', 22, common.color.red, 26)
					fico.AnchorPoint = Vector2.new(0.5, 0.5)
					fico.Position = UDim2.new(0.5, 0, 0.5, -12)

					local flbl = Instance.new('TextLabel')
					flbl.AnchorPoint = Vector2.new(0.5, 0.5)
					flbl.Position = UDim2.new(0.5, 0, 0.5, 14)
					flbl.Size = UDim2.new(1, -6, 0, 20)
					flbl.BackgroundTransparency = 1
					flbl.FontFace = common.font.bold
					flbl.Text = 'Restricted'
					flbl.TextColor3 = common.color.red
					flbl.TextSize = 11
					flbl.TextTruncate = Enum.TextTruncate.AtEnd
					flbl.ZIndex = 26
					flbl.Parent = fov
				end
				local valLbl = Instance.new('TextLabel')
				valLbl.Position = UDim2.fromOffset(2, 10)
				valLbl.Size = UDim2.new(1, -4, 0, 30)
				valLbl.BackgroundTransparency = 1
				valLbl.FontFace = common.font.regular
				valLbl.TextColor3 = common.color.white
				valLbl.TextSize = 20
				valLbl.TextTruncate = Enum.TextTruncate.AtEnd
				valLbl.ZIndex = 12
				valLbl.Parent = strip

				local fKeySelf = `{win.id}:{sk}`
				local extraTop = 0
				local extraBot = 0

				local function makeStripBtn(yBotOffset, h, txt)
					local b = Instance.new('TextButton')
					b.AnchorPoint = Vector2.new(0, 1)
					b.Position = UDim2.new(0, 6, 1, -yBotOffset)
					b.Size = UDim2.new(1, -12, 0, h)
					b.BackgroundColor3 = common.color.black
					b.AutoButtonColor = false
					b.FontFace = common.font.regular
					b.Text = txt
					b.TextColor3 = common.color.textDim
					b.TextSize = 13
					b.ZIndex = 16
					b.Parent = strip
					makeCorner(b, 8)
					local st = makeStroke(b, common.color.strokeDim, 1)
					return b, st
				end

				local function makeStripSub(txt)
					local l = Instance.new('TextLabel')
					l.Position = UDim2.fromOffset(4, 38)
					l.Size = UDim2.new(1, -8, 0, 16)
					l.BackgroundTransparency = 1
					l.FontFace = common.font.regular
					l.Text = txt
					l.TextColor3 = common.color.textDim
					l.TextSize = 11
					l.TextTruncate = Enum.TextTruncate.AtEnd
					l.ZIndex = 13
					l.Parent = strip
					return l
				end

				if slot.master == 'progTime' then
					extraBot = 36
					local ptBtn, ptStroke = makeStripBtn(46, 30, 'off')
					local function syncPtBtn()
						local on = shared.progTimeEnabled == true
						ptBtn.Text = on and 'on' or 'off'
						ptBtn.BackgroundColor3 = on and common.color.tileHover or common.color.black
						ptBtn.TextColor3 = on and common.color.white or common.color.textDim
						ptStroke.Color = on and common.color.white or common.color.strokeDim
					end
					ptBtn.MouseButton1Click:Connect(function()
						shared.progTimeEnabled = not shared.progTimeEnabled
						syncPtBtn()
						shared.emit('progTimeChanged', shared.progTimeEnabled)
					end)
					track(shared.on('progTimeChanged', syncPtBtn))
					syncPtBtn()
				elseif slot.master == 'speed' then
					extraTop = 26
					extraBot = 36
					local multBtn = Instance.new('TextButton')
					multBtn.Position = UDim2.fromOffset(6, 40)
					multBtn.Size = UDim2.new(1, -12, 0, 26)
					multBtn.BackgroundColor3 = common.color.black
					multBtn.AutoButtonColor = false
					multBtn.FontFace = common.font.regular
					multBtn.Text = '1x'
					multBtn.TextColor3 = common.color.textDim
					multBtn.TextSize = 12
					multBtn.ZIndex = 16
					multBtn.Parent = strip
					makeCorner(multBtn, 8)
					local multStroke = makeStroke(multBtn, common.color.strokeDim, 1)

					local tapBtn, tapStroke = makeStripBtn(46, 30, 'tap')
					tapBtn.TextColor3 = common.color.white

					local function syncSpBtns()
						local st = shared.getSpeedmasterState(win, sk)
						if st.paused then
							multBtn.Text = 'paused'
							multBtn.BackgroundColor3 = common.color.tileHover
							multBtn.TextColor3 = common.color.red
							multStroke.Color = common.color.red
						else
							local m = st.mult or 1
							multBtn.Text = (m > 1.01) and '2x' or ((m < 0.99) and '0.5x' or '1x')
							local isMod = math.abs(m - 1) > 0.01
							multBtn.BackgroundColor3 = isMod and common.color.tileHover or common.color.black
							multBtn.TextColor3 = isMod and common.color.white or common.color.textDim
							multStroke.Color = isMod and common.color.white or common.color.strokeDim
						end
					end

					multBtn.MouseButton1Click:Connect(function()
						local st = shared.getSpeedmasterState(win, sk)
						if st.paused then
							shared.setSpeedmasterControl(win, sk, 'reset', true)
						elseif (st.mult or 1) < 0.99 then
							shared.setSpeedmasterControl(win, sk, 'reset', true)
						elseif (st.mult or 1) > 1.01 then
							shared.setSpeedmasterControl(win, sk, 'half', true)
							shared.setSpeedmasterControl(win, sk, 'half', true)
						else
							shared.setSpeedmasterControl(win, sk, 'double', true)
						end
					end)
					multBtn.MouseButton2Click:Connect(function()
						shared.setSpeedmasterControl(win, sk, 'pause', true)
					end)
					tapBtn.MouseButton1Click:Connect(function()
						tapStroke.Color = common.color.white
						shared.tapSpeedmaster(win, sk, true)
						task.delay(0.12, function()
							if tapStroke and tapStroke.Parent then tapStroke.Color = common.color.strokeDim end
						end)
					end)
					track(shared.on('speedChanged', function(k)
						if k == fKeySelf then syncSpBtns() end
					end))
					syncSpBtns()
				elseif slot.master == 'group' or slot.master == 'type' then
					extraTop = 14
					makeStripSub(((slot.master == 'group') and 'grp: ' or 'type: ') .. tostring(slot.targetAttr or 'dim'))
				elseif slot.master == 'playback' then
					extraTop = 14
					extraBot = 36
					local hasCues = (type(slot.cues) == 'table' and #slot.cues > 0)
					local subText = hasCues
						and `q{slot.activeCue or 1}/{#slot.cues}`
						or (((slot.faderMode == 'temp') and 'temp' or 'master') .. ((slot.priority and slot.priority ~= 'normal') and (' · ' .. tostring(slot.priority)) or ''))
					local pbSub = makeStripSub(subText)

					if hasCues then
						local goBtn, goStroke = makeStripBtn(46, 30, 'go +')
						goBtn.TextColor3 = common.color.white
						goBtn.MouseButton1Click:Connect(function()
							goStroke.Color = common.color.white
							fixtureEngine.cueStackGo(win, sk, 1, nil)
							pbSub.Text = `q{slot.activeCue or 1}/{#slot.cues}`
							task.delay(0.14, function()
								if goStroke and goStroke.Parent then goStroke.Color = common.color.strokeDim end
							end)
						end)
						track(shared.on('playbackChanged', function(k)
							if k == fKeySelf and type(slot.cues) == 'table' and #slot.cues > 0 then
								pbSub.Text = `q{slot.activeCue or 1}/{#slot.cues}`
							end
						end))
					else
						local flBtn, flStroke = makeStripBtn(46, 30, 'flash')
						flBtn.TextColor3 = common.color.white
						local uFlHeld = false
						flBtn.InputBegan:Connect(function(inp)
							if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
								uFlHeld = true
								shared.playbackActivatedAt[fKeySelf] = os.clock()
								shared.playbackFlash[fKeySelf] = true
								flBtn.BackgroundColor3 = common.color.tileHover
								flStroke.Color = common.color.white
								if (tonumber(slot.inTime) or 0) > 0.005 and fixtureEngine.triggerPlaybackFade then
									local curL = math.clamp((shared.faderValues[fKeySelf] or tonumber(slot.value) or 0) / 100, 0, 1)
									fixtureEngine.triggerPlaybackFade(fKeySelf, curL, 1, slot.inTime)
								end
								shared.sendAction('playback', {key = fKeySelf, op = 'flash', active = true})
								shared.emit('playbackChanged', fKeySelf, true)
							end
						end)
						track(userInput.InputEnded:Connect(function(inp)
							if uFlHeld and (inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch) then
								uFlHeld = false
								shared.playbackFlash[fKeySelf] = nil
								flBtn.BackgroundColor3 = common.color.black
								flStroke.Color = common.color.strokeDim
								if (tonumber(slot.offTime) or 0) > 0.005 and fixtureEngine.triggerPlaybackFade then
									local tgtL = math.clamp((shared.faderValues[fKeySelf] or tonumber(slot.value) or 0) / 100, 0, 1)
									fixtureEngine.triggerPlaybackFade(fKeySelf, 1, tgtL, slot.offTime)
								end
								shared.sendAction('playback', {key = fKeySelf, op = 'flash', active = false})
								shared.emit('playbackChanged', fKeySelf, false)
							end
						end))
					end
				end

				local trackTop = 52 + extraTop
				local trackBot = 52 + extraBot
				local rail = Instance.new('Frame')
				rail.AnchorPoint = Vector2.new(0.5, 0)
				rail.Position = UDim2.new(0.5, 0, 0, trackTop)
				rail.Size = UDim2.new(0, 3, 1, -(trackTop + trackBot))
				rail.BackgroundColor3 = Color3.fromRGB(115, 115, 115)
				rail.BorderSizePixel = 0
				rail.ZIndex = 12
				rail.Parent = strip

				local thumb = Instance.new('Frame')
				thumb.AnchorPoint = Vector2.new(0.5, 0.5)
				thumb.Size = UDim2.fromOffset(math.min(44, stripW - 14), 10)
				thumb.BackgroundColor3 = accent
				thumb.BorderSizePixel = 0
				thumb.ZIndex = 13
				thumb.Parent = rail
				makeCorner(thumb, 5)

				local nameLbl = Instance.new('TextLabel')
				nameLbl.AnchorPoint = Vector2.new(0, 1)
				nameLbl.Position = UDim2.new(0, 2, 1, -8)
				nameLbl.Size = UDim2.new(1, -4, 0, 36)
				nameLbl.BackgroundTransparency = 1
				nameLbl.FontFace = common.font.regular
				local mSuffix = (slot.master and slot.master ~= 'none') and ` [{slot.master}]` or ''
				nameLbl.Text = (slot.name or lt('fader')) .. mSuffix
				nameLbl.TextColor3 = common.color.white
				nameLbl.TextSize = (slot.master and slot.master ~= 'none') and 15 or 18
				nameLbl.TextWrapped = true
				nameLbl.ZIndex = 12
				nameLbl.Parent = strip

				local badOverlay = Instance.new('Frame')
				badOverlay.Size = UDim2.fromScale(1, 1)
				badOverlay.BackgroundColor3 = Color3.fromRGB(36, 12, 14)
				badOverlay.BackgroundTransparency = 0.15
				badOverlay.BorderSizePixel = 0
				badOverlay.Visible = false
				badOverlay.ZIndex = 15
				badOverlay.Parent = strip
				makeCorner(badOverlay, 12)

				local badIco = common.makeIcon(badOverlay, 'bad', 34, common.color.red, 16)
				badIco.AnchorPoint = Vector2.new(0.5, 0.5)
				badIco.Position = UDim2.new(0.5, 0, 0.5, -18)

				local badTxt = Instance.new('TextLabel')
				badTxt.AnchorPoint = Vector2.new(0.5, 0.5)
				badTxt.Position = UDim2.new(0.5, 0, 0.5, 16)
				badTxt.Size = UDim2.new(1, -6, 0, 28)
				badTxt.BackgroundTransparency = 1
				badTxt.FontFace = common.font.bold
				badTxt.Text = lt('bad')
				badTxt.TextColor3 = common.color.red
				badTxt.TextSize = 20
				badTxt.ZIndex = 16
				badTxt.Parent = badOverlay

				local currentErr = nil
				local lastMasterVal = nil

				local function refreshStrip()
					local val, err = shared.getFaderValue(win, sk)
					currentErr = err
					if err then
						badOverlay.Visible = true
						rail.Visible = false
						valLbl.Visible = false
						return
					end
					badOverlay.Visible = false
					rail.Visible = true
					valLbl.Visible = true

					local lo, hi = shared.getFaderBounds(win, sk)
					local span = hi - lo
					local frac = math.abs(span) > 0.0001 and math.clamp((val - lo) / span, 0, 1) or 0
					if slot.master == 'speed' then
						local st = shared.getSpeedmasterState(win, sk)
						if st.paused then
							valLbl.Text = 'PAUS'
							valLbl.TextColor3 = common.color.red
						else
							local eff = math.round((tonumber(val) or 120) * (st.mult or 1))
							valLbl.Text = (math.abs((st.mult or 1) - 1) > 0.01) and `{eff}` or common.formatNumber(val)
							valLbl.TextColor3 = common.color.white
						end
					else
						valLbl.Text = common.formatNumber(val)
						valLbl.TextColor3 = common.color.white
					end
					thumb.Position = UDim2.fromScale(0.5, 1 - frac)
					if slot.read and slot.master and slot.master ~= 'none' and val ~= lastMasterVal then
						lastMasterVal = val
						if shared.refreshMastersCache then
							shared.refreshMastersCache()
						end
						fixtureEngine.refreshAll()
					end
				end

				local dragging = false
				local function setFromScreenY(screenY)
					if slot.read or currentErr then return end
					local rTop = rail.AbsolutePosition.Y
					local rH = math.max(1, rail.AbsoluteSize.Y)
					local frac = 1 - math.clamp((screenY - rTop) / rH, 0, 1)
					local lo, hi = shared.getFaderBounds(win, sk)
					local raw = lo + (hi - lo) * frac
					shared.setFaderValue(win, sk, raw, true)
					refreshStrip()
				end

				local faderStopTracking = nil
				strip.InputBegan:Connect(function(inp)
					if shared.slotPickMode then return end
					if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
						if currentErr then
							ctx.modalHost:openAlert('bad fader', currentErr)
							return
						end
						if not slot.read then
							dragging = true
							setFromScreenY(inp.Position.Y)

							if faderStopTracking then faderStopTracking() end
							if faderStopTracking then faderStopTracking() end
							faderStopTracking = common.startDragTracking(rail, function(_, y)
								setFromScreenY(y)
							end, function()
								dragging = false
								faderStopTracking = nil
							end, Enum.UserInputType.MouseButton1)
						end
					end
				end)
				track(userInput.InputEnded:Connect(function(inp)
					if dragging and (inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch) then
						dragging = false
						if faderStopTracking then
							faderStopTracking()
							faderStopTracking = nil
						end
					end
				end))
				table.insert(conns, function()
					dragging = false
					if faderStopTracking then
						faderStopTracking()
						faderStopTracking = nil
					end
				end)

				track(runService.RenderStepped:Connect(function()
					if slot.read or shared.isSlotPath(slot.from) or shared.isSlotPath(slot.to) then
						refreshStrip()
					end
				end))
				track(shared.on('faderChanged', function(key)
					if key == `{win.id}:{sk}` then
						refreshStrip()
					end
				end))
				track(shared.on('bpmChanged', function()
					if slot.master == 'bpm' or slot.read then
						refreshStrip()
					end
				end))
				track(shared.on('speedChanged', function(key)
					if key == `{win.id}:{sk}` then
						refreshStrip()
					end
				end))

				local function buildFaderSlotPayload(newName, draft, curSlot, initValOverride)
					return {
						name = newName,
						from = draft.from,
						to = draft.to,
						read = draft.read,
						integer = draft.integer,
						master = draft.master,
						targetGroup = draft.targetGroup,
						targetType = draft.targetType,
						targetAttr = draft.targetAttr,
						mult = draft.mult,
						paused = draft.paused,
						priority = draft.priority,
						faderMode = draft.faderMode,
						inTime = draft.inTime,
						offTime = draft.offTime,
						offOnOverwrite = draft.offOnOverwrite,
						autoStart = draft.autoStart,
						autoStop = draft.autoStop,
						look = draft.look or (curSlot and curSlot.look),
						storeMask = draft.storeMask or (curSlot and curSlot.storeMask),
						value = initValOverride ~= nil and initValOverride or (curSlot and curSlot.value or draft.from),
					}
				end

				strip.MouseButton2Click:Connect(function()
					if shared.slotPickMode then
						ctx.onSlotPicked(shared.makeSlotPath(win.name, slot.name))
						return
					end
					local menuItems = {
						{
							label = 'edit',
							onClick = function()
								editors.openFaderEditor(ctx.modalHost, slot, ctx.startSlotPicker, function(newName, draft)
									local lw = getLiveWin()
									local curSlot = lw and lw.slots and lw.slots[sk]
									shared.commitShowfileOp({
										op = 'setSlot', winId = winId, slotKey = sk,
										data = buildFaderSlotPayload(newName, draft, curSlot, nil),
									})
								end)
							end,
						},
					}
					if slot.master == 'playback' then
						table.insert(menuItems, {
							label = 'store / update cue',
							onClick = function()
								editors.openPlaybackStoreModal(ctx.modalHost, slot, function(opts)
									local targetSels = (#shared.selections > 0) and shared.selections or nil
									local look, cnt = fixtureEngine.captureLiveLook(targetSels, opts, slot.look)
									if cnt == 0 and opts.mode ~= 'remove' then
										ctx.modalHost:openAlert('nothing captured', 'turn on or select fixtures matching your filter first')
										return
									end
									shared.commitShowfileOp({
										op = 'patchSlot', winId = winId, slotKey = sk,
										patch = {
											look = look,
											storeMask = opts.storeMask,
											priority = opts.priority,
											faderMode = opts.faderMode,
											offOnOverwrite = opts.offOnOverwrite,
											inTime = opts.inTime,
											offTime = opts.offTime,
										},
									})
								end)
							end,
						})
						table.insert(menuItems, {
							label = 'cue stack',
							onClick = function()
								editors.openCueStackModal(ctx.modalHost, win, sk, function()
									shared.commitShowfileOp({
										op = 'patchSlot', winId = winId, slotKey = sk,
										patch = {cues = slot.cues, activeCue = slot.activeCue, loadedCue = slot.loadedCue, tracking = slot.tracking, wrap = slot.wrap},
									})
								end)
							end,
						})
						table.insert(menuItems, {
							label = 'recipes',
							onClick = function()
								editors.openRecipeEditor(ctx.modalHost, slot.recipes, ctx.startSlotPicker, function(newRecs)
									shared.commitShowfileOp({op = 'patchSlot', winId = winId, slotKey = sk, patch = {recipes = newRecs}})
								end)
							end,
						})
						table.insert(menuItems, {
							label = 'release',
							onClick = function()
								local fKey = `{winId}:{sk}`
								local curL = math.clamp((shared.faderValues[fKey] or tonumber(slot.value) or 0) / 100, 0, 1)
								if (tonumber(slot.offTime) or 0) > 0.005 and fixtureEngine.triggerPlaybackFade then
									fixtureEngine.triggerPlaybackFade(fKey, curL, 0, slot.offTime)
								end
								shared.setFaderValue(win, sk, 0, true)
							end,
						})
					end
					table.insert(menuItems, {
						label = 'rename',
						onClick = function()
							ctx.modalHost:openTextInput({
								title = `renaming the '{slot.name}' fader`,
								subtitle = 'input a new name for it',
								initial = slot.name,
								onAccept = function(n)
									if #n:gsub('%s+', '') > 0 then
										shared.commitShowfileOp({op = 'patchSlot', winId = winId, slotKey = sk, patch = {name = n:gsub('^%s+', ''):gsub('%s+$', '')}})
									end
								end,
							})
						end,
					})
					table.insert(menuItems, {label = 'move', onClick = function() ctx.startSlotTransfer(getLiveWin(), sk, 'move') end})
					table.insert(menuItems, {label = 'copy', onClick = function() ctx.startSlotTransfer(getLiveWin(), sk, 'copy') end})
					table.insert(menuItems, {
						label = 'keybind',
						onClick = function()
							keybinds.openFaderBindModal(ctx.modalHost, {
								target = `{winId}:{sk}`,
								targetLabel = slot.name,
							})
						end,
					})
					table.insert(menuItems, {
						label = 'delete',
						danger = true,
						onClick = function()
							ctx.modalHost:openConfirm('are you sure?', `the '{slot.name}' fader will be deleted`, "i'm sure", function()
								local fKey = `{winId}:{sk}`
								shared.faderValues[fKey] = nil
								shared.faderErrors[fKey] = nil
								shared.speedStates[fKey] = nil
								shared.playbackFlash[fKey] = nil
								if shared.playbackSwop == fKey then shared.playbackSwop = nil end
								shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = nil})
							end)
						end,
					})
					ctx.modalHost:openMenu(`<b>'{slot.name}'</b> fader`, 'what would you like to do?', menuItems)
				end)

				refreshStrip()
			else
				local plus = Instance.new('TextLabel')
				plus.Size = UDim2.fromScale(1, 1)
				plus.BackgroundTransparency = 1
				plus.FontFace = common.font.regular
				plus.Text = '+'
				plus.TextColor3 = common.color.textMuted
				plus.TextSize = 26
				plus.ZIndex = 12
				plus.Parent = strip

				strip.MouseButton1Click:Connect(function()
					if shared.slotPickMode then return end
					if ctx.completeSlotTransfer and ctx.completeSlotTransfer(getLiveWin(), sk) then return end
					editors.openFaderEditor(ctx.modalHost, nil, ctx.startSlotPicker, function(newName, draft)
						local function commitNewFader(finalDraft, initVal)
							shared.commitShowfileOp({
								op = 'setSlot', winId = winId, slotKey = sk, preferEmpty = true,
								data = {
									name = newName,
									from = finalDraft.from,
									to = finalDraft.to,
									read = finalDraft.read,
									integer = finalDraft.integer,
									master = finalDraft.master,
									targetGroup = finalDraft.targetGroup,
									targetType = finalDraft.targetType,
									targetAttr = finalDraft.targetAttr,
									mult = finalDraft.mult,
									paused = finalDraft.paused,
									priority = finalDraft.priority,
									faderMode = finalDraft.faderMode,
									inTime = finalDraft.inTime,
									offTime = finalDraft.offTime,
									offOnOverwrite = finalDraft.offOnOverwrite,
									autoStart = finalDraft.autoStart,
									autoStop = finalDraft.autoStop,
									look = finalDraft.look,
									storeMask = finalDraft.storeMask,
									value = initVal,
								},
							})
						end

						if draft.master == 'playback' then
							editors.openPlaybackStoreModal(ctx.modalHost, draft, function(opts)
								local targetSels = (#shared.selections > 0) and shared.selections or nil
								local look, cnt = fixtureEngine.captureLiveLook(targetSels, opts, nil)
								if cnt == 0 then
									ctx.modalHost:openAlert('nothing captured', 'turn on or select fixtures matching your filter first')
									return
								end
								draft.look = look
								draft.storeMask = opts.storeMask
								draft.priority = opts.priority
								draft.faderMode = opts.faderMode
								draft.offOnOverwrite = opts.offOnOverwrite
								draft.inTime = opts.inTime
								draft.offTime = opts.offTime
								local newKey = `{winId}:{sk}`
								shared.faderValues[newKey] = 100
								shared.playbackActivatedAt[newKey] = os.clock()
								commitNewFader(draft, 100)
								if fixtureEngine.releaseCapturedLookFromProgrammer then
									fixtureEngine.releaseCapturedLookFromProgrammer(look)
								end
							end)
							return
						end

						local initVal = tonumber(draft.from) or 0
						if draft.master == 'bpm' or draft.master == 'speed' then
							local fLo = math.min(tonumber(draft.from) or 20, tonumber(draft.to) or 240)
							local fHi = math.max(tonumber(draft.from) or 20, tonumber(draft.to) or 240)
							initVal = math.clamp((shared.getEffectiveBpm and shared.getEffectiveBpm()) or 120, fLo, fHi)
							if draft.integer then initVal = math.round(initVal) end
						elseif draft.master == 'group' or draft.master == 'type' or draft.master == 'grand' then
							initVal = tonumber(draft.to) or 100
						end
						commitNewFader(draft, initVal)
					end)
				end)
				strip.MouseButton2Click:Connect(function()
					if not shared.slotPickMode then openWindowMenu() end
				end)
			end
		end

	elseif win.kind == 'playback' then
		win.slots = win.slots or {}
		makeFullHeaderBar()

		local pad = 6
		local topY = 44
		local bodyH = frame.Size.Y.Offset - topY - pad
		local innerW = frame.Size.X.Offset - pad * 2
		local stripW = math.floor((innerW - (win.w - 1) * pad) / win.w)

		for c = 1, win.w do
			local sk = tostring(c)
			local slot = win.slots[sk]
			local sx = pad + (c - 1) * (stripW + pad)
			local pbKey = `{win.id}:{sk}`

			local strip = Instance.new('TextButton')
			strip.Name = sk
			strip.Position = UDim2.fromOffset(sx, topY)
			strip.Size = UDim2.fromOffset(stripW, bodyH)
			strip.BackgroundColor3 = common.color.tile
			strip.Text = ''
			strip.AutoButtonColor = false
			strip.BorderSizePixel = 0
			strip.ClipsDescendants = true
			strip.ZIndex = 11
			strip.Parent = frame
			makeCorner(strip, 12)

			if slot then
				local valLbl = Instance.new('TextLabel')
				valLbl.Position = UDim2.fromOffset(2, 6)
				valLbl.Size = UDim2.new(1, -4, 0, 26)
				valLbl.BackgroundTransparency = 1
				valLbl.FontFace = common.font.bold
				valLbl.TextColor3 = common.color.white
				valLbl.TextSize = 18
				valLbl.ZIndex = 12
				valLbl.Parent = strip

				local trackTop = 36
				local trackBot = 82
				local rail = Instance.new('Frame')
				rail.AnchorPoint = Vector2.new(0.5, 0)
				rail.Position = UDim2.new(0.5, 0, 0, trackTop)
				rail.Size = UDim2.new(0, 3, 1, -(trackTop + trackBot))
				rail.BackgroundColor3 = Color3.fromRGB(115, 115, 115)
				rail.BorderSizePixel = 0
				rail.ZIndex = 12
				rail.Parent = strip

				local thumb = Instance.new('Frame')
				thumb.AnchorPoint = Vector2.new(0.5, 0.5)
				thumb.Size = UDim2.fromOffset(math.min(44, stripW - 14), 10)
				thumb.BackgroundColor3 = accent
				thumb.BorderSizePixel = 0
				thumb.ZIndex = 13
				thumb.Parent = rail
				makeCorner(thumb, 5)

				local nameLbl = Instance.new('TextLabel')
				nameLbl.AnchorPoint = Vector2.new(0, 1)
				nameLbl.Position = UDim2.new(0, 4, 1, -42)
				nameLbl.Size = UDim2.new(1, -8, 0, 34)
				nameLbl.BackgroundTransparency = 1
				nameLbl.FontFace = common.font.regular
				nameLbl.Text = slot.name or lt('cue')
				nameLbl.TextColor3 = common.color.white
				nameLbl.TextSize = 15
				nameLbl.TextWrapped = true
				nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
				nameLbl.ZIndex = 12
				nameLbl.Parent = strip

				local btnRow = Instance.new('Frame')
				btnRow.AnchorPoint = Vector2.new(0, 1)
				btnRow.Position = UDim2.new(0, 4, 1, -4)
				btnRow.Size = UDim2.new(1, -8, 0, 34)
				btnRow.BackgroundTransparency = 1
				btnRow.ZIndex = 13
				btnRow.Parent = strip

				local halfW = math.floor((stripW - 12) / 2)
				local flashBtn = Instance.new('TextButton')
				flashBtn.Size = UDim2.fromOffset(halfW, 32)
				flashBtn.BackgroundColor3 = common.color.black
				flashBtn.AutoButtonColor = false
				flashBtn.FontFace = common.font.bold
				flashBtn.Text = 'FL'
				flashBtn.TextColor3 = common.color.textDim
				flashBtn.TextSize = 15
				flashBtn.ZIndex = 14
				flashBtn.Parent = btnRow
				makeCorner(flashBtn, 7)

				local swopBtn = Instance.new('TextButton')
				swopBtn.AnchorPoint = Vector2.new(1, 0)
				swopBtn.Position = UDim2.fromScale(1, 0)
				swopBtn.Size = UDim2.fromOffset(halfW, 32)
				swopBtn.BackgroundColor3 = common.color.black
				swopBtn.AutoButtonColor = false
				swopBtn.FontFace = common.font.bold
				swopBtn.Text = 'SW'
				swopBtn.TextColor3 = common.color.textDim
				swopBtn.TextSize = 15
				swopBtn.ZIndex = 14
				swopBtn.Parent = btnRow
				makeCorner(swopBtn, 7)

				local function refreshPb()
					local v = math.clamp(tonumber(shared.faderValues[pbKey] ~= nil and shared.faderValues[pbKey] or slot.value) or 0, 0, 100)
					valLbl.Text = `{math.round(v)}%`
					thumb.Position = UDim2.fromScale(0.5, 1 - (v / 100))
					local isFl = (shared.playbackFlash and shared.playbackFlash[pbKey] == true)
					local isSw = (shared.playbackSwop == pbKey)
					local accentLuma = accent.R * 0.299 + accent.G * 0.587 + accent.B * 0.114
					flashBtn.BackgroundColor3 = isFl and accent or common.color.black
					flashBtn.TextColor3 = isFl and (accentLuma > 0.55 and common.color.black or common.color.white) or common.color.textDim
					swopBtn.BackgroundColor3 = isSw and common.color.yellow or common.color.black
					swopBtn.TextColor3 = isSw and common.color.black or common.color.textDim
				end

				local dragging = false
				local pbStopTracking = nil
				local function setFromScreenY(screenY)
					local rTop = rail.AbsolutePosition.Y
					local rH = math.max(1, rail.AbsoluteSize.Y)
					local frac = 1 - math.clamp((screenY - rTop) / rH, 0, 1)
					local nextV = math.round(frac * 100)
					slot.value = nextV
					shared.faderValues[pbKey] = nextV
					shared.sendAction('fader', {key = pbKey, value = nextV})
					shared.emit('faderChanged', pbKey, nextV)
					shared.emit('playbackChanged', pbKey)
					refreshPb()
				end

				strip.InputBegan:Connect(function(inp)
					if shared.slotPickMode then return end
					if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then

						if inp.Position.Y >= btnRow.AbsolutePosition.Y - 4 then return end
						dragging = true
						setFromScreenY(inp.Position.Y)
						if pbStopTracking then pbStopTracking() end
						if pbStopTracking then pbStopTracking() end
						pbStopTracking = common.startDragTracking(rail, function(_, y)
							setFromScreenY(y)
						end, function()
							dragging = false
							pbStopTracking = nil
						end, Enum.UserInputType.MouseButton1)
					end
				end)
				track(userInput.InputEnded:Connect(function(inp)
					if dragging and (inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch) then
						dragging = false
						if pbStopTracking then pbStopTracking(); pbStopTracking = nil end
					end
				end))
				table.insert(conns, function()
					dragging = false
					if pbStopTracking then pbStopTracking(); pbStopTracking = nil end
				end)

				local flHeld = false
				flashBtn.InputBegan:Connect(function(inp)
					if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
						flHeld = true
						shared.playbackActivatedAt[pbKey] = os.clock()
						shared.playbackFlash[pbKey] = true
						if (tonumber(slot.inTime) or 0) > 0.005 and fixtureEngine.triggerPlaybackFade then
							local curL = math.clamp((shared.faderValues[pbKey] or tonumber(slot.value) or 0) / 100, 0, 1)
							fixtureEngine.triggerPlaybackFade(pbKey, curL, 1, slot.inTime)
						end
						shared.sendAction('playback', {key = pbKey, op = 'flash', active = true})
						shared.emit('playbackChanged', pbKey, true)
					end
				end)
				track(userInput.InputEnded:Connect(function(inp)
					if flHeld and (inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch) then
						flHeld = false
						shared.playbackFlash[pbKey] = nil
						if (tonumber(slot.offTime) or 0) > 0.005 and fixtureEngine.triggerPlaybackFade then
							local tgtL = math.clamp((shared.faderValues[pbKey] or tonumber(slot.value) or 0) / 100, 0, 1)
							fixtureEngine.triggerPlaybackFade(pbKey, 1, tgtL, slot.offTime)
						end
						shared.sendAction('playback', {key = pbKey, op = 'flash', active = false})
						shared.emit('playbackChanged', pbKey, false)
					end
				end))
				table.insert(conns, function()
					if flHeld then
						flHeld = false
						shared.playbackFlash[pbKey] = nil
						shared.sendAction('playback', {key = pbKey, op = 'flash', active = false})
						shared.emit('playbackChanged', pbKey, false)
					end
				end)

				local swHeld = false
				swopBtn.InputBegan:Connect(function(inp)
					if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
						swHeld = true
						shared.playbackActivatedAt[pbKey] = os.clock()
						shared.playbackSwop = pbKey
						if (tonumber(slot.inTime) or 0) > 0.005 and fixtureEngine.triggerPlaybackFade then
							local curL = math.clamp((shared.faderValues[pbKey] or tonumber(slot.value) or 0) / 100, 0, 1)
							fixtureEngine.triggerPlaybackFade(pbKey, curL, 1, slot.inTime)
						end
						shared.sendAction('playback', {key = pbKey, op = 'swop', active = true})
						shared.emit('playbackChanged', pbKey, true)
					end
				end)
				track(userInput.InputEnded:Connect(function(inp)
					if swHeld and (inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch) then
						swHeld = false
						if shared.playbackSwop == pbKey then shared.playbackSwop = nil end
						if (tonumber(slot.offTime) or 0) > 0.005 and fixtureEngine.triggerPlaybackFade then
							local tgtL = math.clamp((shared.faderValues[pbKey] or tonumber(slot.value) or 0) / 100, 0, 1)
							fixtureEngine.triggerPlaybackFade(pbKey, 1, tgtL, slot.offTime)
						end
						shared.sendAction('playback', {key = pbKey, op = 'swop', active = false})
						shared.emit('playbackChanged', pbKey, false)
					end
				end))
				table.insert(conns, function()
					if swHeld then
						swHeld = false
						if shared.playbackSwop == pbKey then shared.playbackSwop = nil end
						shared.sendAction('playback', {key = pbKey, op = 'swop', active = false})
						shared.emit('playbackChanged', pbKey)
					end
				end)

				track(shared.on('playbackChanged', refreshPb))
				track(shared.on('faderChanged', function(key)
					if key == pbKey then refreshPb() end
				end))

				strip.MouseButton2Click:Connect(function()
					if shared.slotPickMode then return end
					ctx.modalHost:openMenu(`<b>'{slot.name}'</b> playback`, 'what would you like to do?', {
						{
							label = 'store / update cue',
							onClick = function()
								editors.openPlaybackStoreModal(ctx.modalHost, slot, function(opts)
									local targetSels = (#shared.selections > 0) and shared.selections or nil
									local look, cnt = fixtureEngine.captureLiveLook(targetSels, opts, slot.look)
									if cnt == 0 and opts.mode ~= 'remove' then
										ctx.modalHost:openAlert('nothing captured', 'turn on or select fixtures matching your filter first')
										return
									end
									shared.commitShowfileOp({
										op = 'patchSlot', winId = winId, slotKey = sk,
										patch = {
											look = look,
											storeMask = opts.storeMask,
											priority = opts.priority,
											faderMode = opts.faderMode,
											offOnOverwrite = opts.offOnOverwrite,
											inTime = opts.inTime,
											offTime = opts.offTime,
										},
									})
								end)
							end,
						},
						{
							label = 'cue stack',
							onClick = function()
								editors.openCueStackModal(ctx.modalHost, win, sk, function()
									shared.commitShowfileOp({
										op = 'patchSlot', winId = winId, slotKey = sk,
										patch = {cues = slot.cues, activeCue = slot.activeCue, loadedCue = slot.loadedCue, tracking = slot.tracking, wrap = slot.wrap},
									})
								end)
							end,
						},
						{
							label = 'recipes',
							onClick = function()
								editors.openRecipeEditor(ctx.modalHost, slot.recipes, ctx.startSlotPicker, function(newRecs)
									shared.commitShowfileOp({op = 'patchSlot', winId = winId, slotKey = sk, patch = {recipes = newRecs}})
								end)
							end,
						},
						{
							label = 'release',
							onClick = function()
								local curL = math.clamp((shared.faderValues[pbKey] or tonumber(slot.value) or 0) / 100, 0, 1)
								if (tonumber(slot.offTime) or 0) > 0.005 and fixtureEngine.triggerPlaybackFade then
									fixtureEngine.triggerPlaybackFade(pbKey, curL, 0, slot.offTime)
								end
								slot.value = 0
								shared.faderValues[pbKey] = 0
								shared.sendAction('fader', {key = pbKey, value = 0})
								shared.emit('faderChanged', pbKey, 0)
								shared.emit('playbackChanged', pbKey, false)
							end,
						},
						{
							label = 'rename',
							onClick = function()
								ctx.modalHost:openTextInput({
									title = `renaming '{slot.name}' playback`,
									subtitle = 'input a new name for it',
									initial = slot.name,
									onAccept = function(n)
										if #n:gsub('%s+', '') > 0 then
											shared.commitShowfileOp({op = 'patchSlot', winId = winId, slotKey = sk, patch = {name = n:gsub('^%s+', ''):gsub('%s+$', '')}})
										end
									end,
								})
							end,
						},
						{
							label = 'keybind flash',
							onClick = function()
								keybinds.openBindModal(ctx.modalHost, {
									action = 'playbackFlash',
									target = pbKey,
									targetLabel = slot.name .. ' flash',
									category = 'playback',
									verb = 'flash',
								})
							end,
						},
						{
							label = 'keybind swop',
							onClick = function()
								keybinds.openBindModal(ctx.modalHost, {
									action = 'playbackSwop',
									target = pbKey,
									targetLabel = slot.name .. ' swop',
									category = 'playback',
									verb = 'swop',
								})
							end,
						},
						{
							label = 'delete',
							danger = true,
							onClick = function()
								ctx.modalHost:openConfirm('are you sure?', `the '{slot.name}' playback cue will be deleted`, "i'm sure", function()
									shared.playbackFlash[pbKey] = nil
									if shared.playbackSwop == pbKey then shared.playbackSwop = nil end
									shared.faderValues[pbKey] = nil
									shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = nil})
								end)
							end,
						},
					})
				end)

				refreshPb()
			else
				local plus = Instance.new('TextLabel')
				plus.Size = UDim2.fromScale(1, 1)
				plus.BackgroundTransparency = 1
				plus.FontFace = common.font.regular
				plus.Text = '+'
				plus.TextColor3 = common.color.textMuted
				plus.TextSize = 26
				plus.ZIndex = 12
				plus.Parent = strip

				strip.MouseButton1Click:Connect(function()
					if shared.slotPickMode then return end
					editors.openPlaybackStoreModal(ctx.modalHost, nil, function(opts)
						local targetSels = (#shared.selections > 0) and shared.selections or nil
						local look, cnt = fixtureEngine.captureLiveLook(targetSels, opts, nil)
						if cnt == 0 then
							ctx.modalHost:openAlert('nothing to record', 'bring up fixtures (dim > 0) or select fixtures matching your filter first')
							return
						end
						ctx.modalHost:openTextInput({
							title = 'record playback cue',
							subtitle = `capturing {cnt} fixtures - enter a cue name`,
							validate = function(txt)
								if #txt:gsub('%s+', '') == 0 then return false, 'invalid name', "name can't be empty" end
								return true
							end,
							onAccept = function(name)
								local clean = name:gsub('^%s+', ''):gsub('%s+$', '')
								shared.faderValues[pbKey] = 100
								shared.playbackActivatedAt[pbKey] = os.clock()
								shared.commitShowfileOp({
									op = 'setSlot', winId = winId, slotKey = sk, preferEmpty = true,
									data = {
										name = clean,
										value = 100,
										look = look,
										storeMask = opts.storeMask,
										priority = opts.priority,
										faderMode = opts.faderMode,
										offOnOverwrite = opts.offOnOverwrite,
										inTime = opts.inTime,
										offTime = opts.offTime,
									},
								})
								if fixtureEngine.releaseCapturedLookFromProgrammer then
									fixtureEngine.releaseCapturedLookFromProgrammer(look)
								end
							end,
						})
					end)
				end)
				strip.MouseButton2Click:Connect(function()
					if not shared.slotPickMode then openWindowMenu() end
				end)
			end
		end

	elseif win.kind == 'bpm' then
		makeFullHeaderBar()
		if not shared.bpmStates[win.id] then
			local initBpm = shared.globalBpm or win.bpm or (shared.getEffectiveBpm and shared.getEffectiveBpm()) or 120
			shared.bpmStates[win.id] = {bpm = initBpm, lastBeat = os.clock(), taps = {}}
		end
		local st = shared.bpmStates[win.id]

		local tapBtn = Instance.new('TextButton')
		tapBtn.Position = UDim2.fromOffset(6, 44)
		tapBtn.Size = UDim2.new(1, -12, 1, -50)
		tapBtn.BackgroundColor3 = common.color.tile
		tapBtn.Text = ''
		tapBtn.AutoButtonColor = false
		tapBtn.BorderSizePixel = 0
		tapBtn.ZIndex = 11
		tapBtn.Parent = frame
		makeCorner(tapBtn, 12)

		local numLbl = Instance.new('TextLabel')
		numLbl.Position = UDim2.fromScale(0, 0.1)
		numLbl.Size = UDim2.fromScale(1, 0.5)
		numLbl.BackgroundTransparency = 1
		numLbl.FontFace = common.font.bold
		numLbl.Text = tostring(math.round(st.bpm))
		numLbl.TextColor3 = common.color.white
		numLbl.TextSize = 44
		numLbl.ZIndex = 12
		numLbl.Parent = tapBtn

		local subLbl = Instance.new('TextLabel')
		subLbl.Position = UDim2.fromScale(0, 0.56)
		subLbl.Size = UDim2.fromScale(1, 0.34)
		subLbl.BackgroundTransparency = 1
		subLbl.FontFace = common.font.bold
		subLbl.Text = 'bpm'
		subLbl.TextColor3 = common.color.textMuted
		subLbl.TextSize = 30
		subLbl.ZIndex = 12
		subLbl.Parent = tapBtn

		tapBtn.MouseButton1Click:Connect(function()
			if shared.slotPickMode then return end
			local now = os.clock()
			if #st.taps > 0 and (now - st.taps[#st.taps]) > 2.2 then
				table.clear(st.taps)
			end
			table.insert(st.taps, now)
			if #st.taps > 5 then table.remove(st.taps, 1) end
			if #st.taps >= 2 then
				local sum = 0
				for i = 2, #st.taps do
					sum += (st.taps[i] - st.taps[i - 1])
				end
				local avg = sum / (#st.taps - 1)
				if avg > 0.08 then
					st.bpm = math.clamp(math.round(60 / avg), 20, 600)
					win.bpm = st.bpm
					st.lastBeat = now
					if shared.setMasterBpm then
						shared.setMasterBpm(st.bpm, win.id, true)
					else
						shared.sendAction('bpm', {windowId = win.id, bpm = st.bpm})
					end
				end
			end
			numLbl.Text = tostring(math.round(st.bpm))
		end)

		track(shared.on('bpmChanged', function()
			if shared.bpmStates[win.id] then
				st.bpm = shared.bpmStates[win.id].bpm
				win.bpm = st.bpm
				numLbl.Text = tostring(math.round(st.bpm))
			end
		end))

		tapBtn.MouseButton2Click:Connect(function()
			if shared.slotPickMode then
				ctx.onSlotPicked(shared.makeSlotPath(win.name, 'tap'))
				return
			end
			openWindowMenu()
		end)

		track(runService.RenderStepped:Connect(function()
			local bpmVal = math.max(20, st.bpm or 120)
			numLbl.Text = tostring(math.round(bpmVal))
			local period = 60 / bpmVal
			local phase = ((os.clock() - (st.lastBeat or 0)) % period) / period
			numLbl.TextColor3 = phase < 0.16 and accent or common.color.white
		end))

	elseif win.kind == 'clock' then
		makeFullHeaderBar()
		if not shared.clockStates[win.id] then
			shared.clockStates[win.id] = {mode = win.mode or 'wall', running = false, elapsed = 0, startedAt = nil}
		end
		local st = shared.clockStates[win.id]

		local disp = Instance.new('TextButton')
		disp.Position = UDim2.fromOffset(6, 44)
		disp.Size = UDim2.new(1, -12, 1, -104)
		disp.BackgroundColor3 = common.color.tile
		disp.AutoButtonColor = false
		disp.FontFace = common.font.regular
		disp.Text = '00:00:00'
		disp.TextColor3 = common.color.white
		disp.TextSize = 36
		disp.BorderSizePixel = 0
		disp.ZIndex = 11
		disp.Parent = frame
		makeCorner(disp, 12)

		disp.MouseButton2Click:Connect(function()
			if shared.slotPickMode then
				ctx.onSlotPicked(shared.makeSlotPath(win.name, 'current'))
				return
			end
			openWindowMenu()
		end)

		local btnRow = Instance.new('Frame')
		btnRow.AnchorPoint = Vector2.new(0, 1)
		btnRow.Position = UDim2.new(0, 6, 1, -6)
		btnRow.Size = UDim2.new(1, -12, 0, 48)
		btnRow.BackgroundTransparency = 1
		btnRow.ZIndex = 12
		btnRow.Parent = frame

		local function makeClkBtn(idx, iconKind)
			local wFrac = 1 / 3
			local b = Instance.new('TextButton')
			b.Position = UDim2.new((idx - 1) * wFrac, idx > 1 and 3 or 0, 0, 0)
			b.Size = UDim2.new(wFrac, idx == 2 and -6 or -3, 1, 0)
			b.BackgroundColor3 = common.color.tile
			b.Text = ''
			b.AutoButtonColor = false
			b.BorderSizePixel = 0
			b.ZIndex = 12
			b.Parent = btnRow
			makeCorner(b, 10)
			local ico
			if iconKind == 'pause' then
				b.FontFace = common.font.bold
				b.Text = '||'
				b.TextColor3 = common.color.textMuted
				b.TextSize = 22
			else
				ico = common.makeIcon(b, iconKind, 24, common.color.textMuted, 13)
				ico.AnchorPoint = Vector2.new(0.5, 0.5)
				ico.Position = UDim2.fromScale(0.5, 0.5)
			end
			return b, ico
		end

		local wallBtn, wallIco = makeClkBtn(1, 'clock')
		local playBtn, playIco = makeClkBtn(2, 'play')
		local pauseBtn = makeClkBtn(3, 'pause')

		local function syncClk()
			win.mode = st.mode
			shared.sendAction('clockWidget', {windowId = win.id, state = common.deepCopy(st)})
		end

		wallBtn.MouseButton1Click:Connect(function()
			st.mode = 'wall'
			st.running = false
			st.elapsed = 0
			st.startedAt = nil
			syncClk()
		end)
		playBtn.MouseButton1Click:Connect(function()
			st.mode = 'stopwatch'
			if not st.running then
				st.running = true
				st.startedAt = workspace:GetServerTimeNow()
			end
			syncClk()
		end)
		pauseBtn.MouseButton1Click:Connect(function()
			if st.mode == 'stopwatch' then
				if st.running and st.startedAt then
					st.elapsed += math.max(0, workspace:GetServerTimeNow() - st.startedAt)
					st.running = false
					st.startedAt = nil
				else
					st.elapsed = 0
				end
				syncClk()
			end
		end)

		track(runService.RenderStepped:Connect(function()
			if st.mode == 'wall' then
				local dt = os.date('*t')
				disp.Text = string.format('%02d:%02d:%02d', dt.hour, dt.min, dt.sec)
				common.setIconColor(wallIco, accent)
				common.setIconColor(playIco, common.color.textMuted)
				pauseBtn.TextColor3 = common.color.textMuted
			else
				local e = st.elapsed or 0
				if st.running and st.startedAt then
					e += math.max(0, workspace:GetServerTimeNow() - st.startedAt)
				end
				local hrs = math.floor(e / 3600)
				local mins = math.floor((e % 3600) / 60)
				local secs = e % 60
				disp.Text = string.format('%02d:%02d:%04.1f', hrs, mins, secs)
				common.setIconColor(wallIco, common.color.textMuted)
				common.setIconColor(playIco, st.running and accent or common.color.textMuted)
				pauseBtn.TextColor3 = (not st.running) and accent or common.color.textMuted
			end
		end))

	elseif win.kind == 'follow' then
		makeFullHeaderBar()

		local modes = {
			{id = 'pointer', label = 'pointer', iconKind = 'pointer'},
			{id = 'player', label = 'player', iconKind = 'whitelist'},
			{id = 'object', label = 'object', iconKind = 'cube'},
			{id = 'aim3d', label = 'aim 3d point', iconKind = 'brackets'},
			{id = 'parkLock', label = 'park lock', iconKind = 'lock'},
		}
		local rowRefs = {}

		local bodyH = frame.Size.Y.Offset - 44
		local rowH = math.floor(bodyH / #modes)

		for i, m in modes do
			local row = Instance.new('TextButton')
			row.Position = UDim2.fromOffset(6, 42 + (i - 1) * rowH)
			row.Size = UDim2.new(1, -12, 0, rowH - 6)
			row.BackgroundColor3 = common.color.tile
			row.Text = ''
			row.AutoButtonColor = false
			row.BorderSizePixel = 0
			row.ZIndex = 11
			row.Parent = frame
			makeCorner(row, 12)

			local ico = common.makeIcon(row, m.iconKind, 24, common.color.textDim, 12)
			ico.Position = UDim2.fromOffset(14, 13)

			local titleLbl = Instance.new('TextLabel')
			titleLbl.Position = UDim2.fromOffset(50, 10)
			titleLbl.Size = UDim2.new(1, -58, 0, 30)
			titleLbl.BackgroundTransparency = 1
			titleLbl.FontFace = common.font.regular
			titleLbl.Text = lt(m.label)
			titleLbl.TextColor3 = common.color.white
			titleLbl.TextSize = 22
			titleLbl.TextXAlignment = Enum.TextXAlignment.Left
			titleLbl.ZIndex = 12
			titleLbl.Parent = row

			local valLbl = Instance.new('TextLabel')
			valLbl.Position = UDim2.fromOffset(16, 44)
			valLbl.Size = UDim2.new(1, -24, 1, -50)
			valLbl.BackgroundTransparency = 1
			valLbl.FontFace = common.font.bold
			valLbl.Text = lt('none')
			valLbl.TextColor3 = common.color.textDim
			valLbl.TextSize = 19
			valLbl.TextXAlignment = Enum.TextXAlignment.Left
			valLbl.TextTruncate = Enum.TextTruncate.AtEnd
			valLbl.ZIndex = 12
			valLbl.Parent = row

			rowRefs[m.id] = {ico = ico, val = valLbl}

			row.MouseButton1Click:Connect(function()
				if shared.slotPickMode then return end
				local key = shared.getSelectionSummaryKey()
				if not key then
					ctx.modalHost:openAlert('no selections', 'select fixtures or a group first')
					return
				end

				local cur = shared.follows[key]
				if m.id == 'parkLock' then
					if not cur then
						ctx.modalHost:openAlert('no active follow', 'enable pointer, player, or object follow on this selection first')
						return
					end
					cur.parkLock = not (cur.parkLock == true)
					if cur.parkLock then
						local units = fixtureEngine.resolveSelections(cur.selections, false)
						local refU = units[1]
						cur.parkAttrs = {
							dim = 100,
							shutter = 100,
							red = refU and fixtureEngine.getEffectiveValue(refU, 'red') or 100,
							green = refU and fixtureEngine.getEffectiveValue(refU, 'green') or 100,
							blue = refU and fixtureEngine.getEffectiveValue(refU, 'blue') or 100,
							zoom = refU and fixtureEngine.getEffectiveValue(refU, 'zoom') or 25,
							iris = refU and fixtureEngine.getEffectiveValue(refU, 'iris') or 100,
						}
					end
					shared.sendAction('follow', cur)
					shared.emit('followChanged')
					return
				elseif m.id == 'pointer' then
					if cur and cur.mode == 'pointer' then
						shared.follows[key] = nil
						shared.sendAction('follow', {key = key, mode = nil})
					else
						local fData = {
							key = key,
							mode = 'pointer',
							playerName = shared.getLocalPlayer().Name,
							selections = common.deepCopy(shared.selections),
						}
						shared.follows[key] = fData
						shared.sendAction('follow', fData)
					end
					shared.emit('followChanged')
				elseif m.id == 'player' then
					ctx.modalHost:openTextInput({
						title = 'follow',
						subtitle = "input a player's name to follow them",
						initial = (cur and cur.mode == 'player') and cur.playerName or '',
						autocomplete = function()
							local names = {}
							for _, p in players:GetPlayers() do table.insert(names, p.Name) end
							return names
						end,
						onAccept = function(txt)
							local clean = txt:gsub('^%s+', ''):gsub('%s+$', '')
							if #clean == 0 then
								shared.follows[key] = nil
								shared.sendAction('follow', {key = key, mode = nil})
								shared.emit('followChanged')
								return
							end

							local targetPlr = nil
							local lowClean = clean:lower()
							for _, p in players:GetPlayers() do
								if p.Name:lower() == lowClean or p.DisplayName:lower() == lowClean then
									targetPlr = p
									break
								end
							end
							local finalName = targetPlr and targetPlr.Name or clean

							local fData = {
								key = key,
								mode = 'player',
								playerName = finalName,
								partName = 'HumanoidRootPart',
								selections = common.deepCopy(shared.selections),
							}
							shared.follows[key] = fData
							shared.sendAction('follow', fData)
							shared.emit('followChanged')
						end,
					})
				elseif m.id == 'object' then
					local pickedPath = nil
					local pickedInst = nil
					local pickConn = nil
					local renderConn = nil
					local dispLbl = nil
					local selCuboid = nil
					local selBox = nil

					local function resolvePickTarget(hitInst)
						if not hitInst then return nil end
						local model = hitInst:FindFirstAncestorOfClass('Model')
						if model and model ~= workspace then
							return model
						end
						return hitInst
					end

					local function getTargetBounds(inst)
						if not inst or not inst.Parent then return nil, nil end
						if inst:IsA('Model') then
							local cf, sz = inst:GetBoundingBox()
							return cf, sz
						elseif inst:IsA('BasePart') then
							return inst.CFrame, inst.Size
						end
						return nil, nil
					end

					local function destroyCuboid()
						if selCuboid then
							selCuboid:Destroy()
							selCuboid = nil
							selBox = nil
						end
					end

					local function syncCuboid()
						local cf, sz = getTargetBounds(pickedInst)
						if not cf or not sz then
							destroyCuboid()
							return
						end
						local pad = Vector3.new(
							math.max(0.35, sz.X * 0.06),
							math.max(0.35, sz.Y * 0.06),
							math.max(0.35, sz.Z * 0.06)
						)
						local paddedSize = sz + pad
						if not selCuboid then
							selCuboid = Instance.new('Part')
							selCuboid.Name = 'blurFollowSelectionCuboid'
							selCuboid.Anchored = true
							selCuboid.CanCollide = false
							selCuboid.CanQuery = false
							selCuboid.CanTouch = false
							selCuboid.CastShadow = false
							selCuboid.Massless = true
							selCuboid.Transparency = 1
							selCuboid.Archivable = false
							selCuboid.Parent = workspace

							selBox = Instance.new('SelectionBox')
							selBox.Name = 'blurFollowHighlight'
							selBox.Adornee = selCuboid
							selBox.Color3 = accent
							selBox.SurfaceColor3 = accent
							selBox.SurfaceTransparency = 0.78
							selBox.Parent = selCuboid
						end
						selCuboid.Size = paddedSize
						selCuboid.CFrame = cf
						if selBox then
							local minDim = math.min(paddedSize.X, paddedSize.Y, paddedSize.Z)
							selBox.LineThickness = math.clamp(minDim * 0.04, 0.09, 0.22)
						end
					end

					local modal = ctx.modalHost:openCustom({
						title = 'follow',
						subtitle = 'select an object to follow',
						width = 860,
						height = 240,
						actions = {
							{kind = 'close'},
							{
								kind = 'accept',
								onClick = function()
									ctx.modalHost:closeTop()
									if pickedPath then
										local fData = {
											key = key,
											mode = 'object',
											objectPath = pickedPath,
											selections = common.deepCopy(shared.selections),
										}
										shared.follows[key] = fData
										shared.sendAction('follow', fData)
										shared.emit('followChanged')
									end
								end,
							},
						},
					})

					local field = Instance.new('Frame')
					field.Position = UDim2.fromOffset(0, 12)
					field.Size = UDim2.new(1, 0, 0, 74)
					field.BackgroundColor3 = common.color.tile
					field.BorderSizePixel = 0
					field.ZIndex = 4
					field.Parent = modal.body
					makeCorner(field, 14)

					dispLbl = Instance.new('TextLabel')
					dispLbl.Position = UDim2.fromOffset(20, 0)
					dispLbl.Size = UDim2.new(1, -40, 1, 0)
					dispLbl.BackgroundTransparency = 1
					dispLbl.FontFace = common.font.bold
					dispLbl.Text = lt('waiting for a selection...')
					dispLbl.TextColor3 = common.color.textDim
					dispLbl.TextSize = 26
					dispLbl.TextXAlignment = Enum.TextXAlignment.Left
					dispLbl.ZIndex = 5
					dispLbl.Parent = field

					pickConn = userInput.InputBegan:Connect(function(inp, gp)
						if gp then return end
						if inp.UserInputType == Enum.UserInputType.MouseButton1 then
							local cam = workspace.CurrentCamera
							if not cam then return end
							local ray = cam:ScreenPointToRay(inp.Position.X, inp.Position.Y)
							local params = RaycastParams.new()
							params.FilterType = Enum.RaycastFilterType.Exclude
							params.FilterDescendantsInstances = selCuboid and {selCuboid} or {}
							params.RespectCanCollide = false
							local res = workspace:Raycast(ray.Origin, ray.Direction * 1000, params)
							if res and res.Instance then
								local targetInst = resolvePickTarget(res.Instance)
								if targetInst then
									pickedInst = targetInst
									pickedPath = getObjectWorkspacePath(targetInst)
									dispLbl.Text = pickedPath
									dispLbl.TextColor3 = common.color.white
									syncCuboid()
								end
							end
						end
					end)

					renderConn = runService.RenderStepped:Connect(function()
						if pickedInst then
							syncCuboid()
						end
					end)

					modal.cleanup = function()
						if pickConn then pickConn:Disconnect() end
						if renderConn then renderConn:Disconnect() end
						destroyCuboid()
					end
				elseif m.id == 'aim3d' then
					if shared.proTools and shared.proTools.openAimModal then
						shared.proTools.openAimModal(ctx.modalHost)
					else
						ctx.modalHost:openAlert('aim 3d point', 'pro tools module unavailable')
					end
				end
			end)

			if m.id == 'player' then
				row.MouseButton2Click:Connect(function()
					if shared.slotPickMode then return end
					local key = shared.getSelectionSummaryKey()
					local cur = key and shared.follows[key] or nil
					if not key or not cur or cur.mode ~= 'player' then
						openWindowMenu()
						return
					end

					local majorParts = {
						{label = 'root', value = 'HumanoidRootPart'},
						{label = 'head', value = 'Head'},
						{label = 'torso', value = 'UpperTorso'},
						{label = 'left hand', value = 'LeftHand'},
						{label = 'right hand', value = 'RightHand'},
						{label = 'left foot', value = 'LeftFoot'},
						{label = 'right foot', value = 'RightFoot'},
					}

					local menuOpts = {}
					for _, mp in majorParts do
						local isCurrent = (cur.partName or 'HumanoidRootPart') == mp.value
						table.insert(menuOpts, {
							label = isCurrent and `<b>{lt(mp.label)}</b> ({lt('active')})` or lt(mp.label),
							onClick = function()
								local fData = {
									key = key,
									mode = 'player',
									playerName = cur.playerName,
									partName = mp.value,
									selections = common.deepCopy(shared.selections),
								}
								shared.follows[key] = fData
								shared.sendAction('follow', fData)
								shared.emit('followChanged')
							end,
						})
					end
					table.insert(menuOpts, {
						label = 'deselect player',
						danger = true,
						onClick = function()
							shared.follows[key] = nil
							shared.sendAction('follow', {key = key, mode = nil})
							shared.emit('followChanged')
						end,
					})

					ctx.modalHost:openMenu(`<b>'{cur.playerName}'</b> follow`, 'what would you like to do?', menuOpts)
				end)
			else
				row.MouseButton2Click:Connect(function()
					if shared.slotPickMode then return end
					local key = shared.getSelectionSummaryKey()
					local cur = key and shared.follows[key] or nil
					if key and cur and cur.mode == m.id then
						ctx.modalHost:openMenu(`<b>'{m.label}'</b> follow`, 'what would you like to do?', {
							{
								label = `deselect {m.label}`,
								danger = true,
								onClick = function()
									shared.follows[key] = nil
									shared.sendAction('follow', {key = key, mode = nil})
									shared.emit('followChanged')
								end,
							},
						})
					else
						openWindowMenu()
					end
				end)
			end
		end

		local partDisplayNames = {
			HumanoidRootPart = 'root',
			Head = 'head',
			UpperTorso = 'torso',
			Torso = 'torso',
			LeftHand = 'left hand',
			RightHand = 'right hand',
			LeftFoot = 'left foot',
			RightFoot = 'right foot',
		}

		local function refreshFollow()
			local key = shared.getSelectionSummaryKey()
			local st = key and shared.follows[key] or nil
			for id, ref in rowRefs do
				if id == 'aim3d' then
					common.setIconColor(ref.ico, common.color.white)
					ref.val.Text = lt('converge pan & tilt')
					ref.val.TextColor3 = common.color.textDim
					continue
				elseif id == 'parkLock' then
					local locked = st and st.parkLock == true
					common.setIconColor(ref.ico, locked and Color3.fromRGB(255, 195, 65) or common.color.textDim)
					ref.val.Text = locked and 'ON (resists blackout & clear)' or 'OFF (click to hard-lock beam)'
					ref.val.TextColor3 = locked and Color3.fromRGB(255, 210, 95) or common.color.textDim
					continue
				end
				local active = st and st.mode == id
				common.setIconColor(ref.ico, active and accent or common.color.textDim)
				if active then
					if id == 'object' then
						ref.val.Text = st.objectPath or lt('none')
					elseif id == 'player' then
						if st.playerName then
							local pLabel = partDisplayNames[st.partName or 'HumanoidRootPart'] or (st.partName or 'root'):lower()
							ref.val.Text = `{st.playerName} ({lt(pLabel)})`
						else
							ref.val.Text = lt('none')
						end
					else
						ref.val.Text = st.playerName or lt('none')
					end
					ref.val.TextColor3 = common.color.white
				else
					ref.val.Text = lt('none')
					ref.val.TextColor3 = common.color.textDim
				end
			end
		end

		track(shared.on('selectionChanged', refreshFollow))
		track(shared.on('followChanged', refreshFollow))
		refreshFollow()

	elseif win.kind == 'spectrum' then
		win.slots = win.slots or {}
		local hdr = makeFullHeaderBar()
		local hdrKind = hdr:FindFirstChild('kindLbl')
		local hdrName = hdr:FindFirstChild('nameLbl')
		if hdrKind then hdrKind.Size = UDim2.new(0.5, -110, 1, 0) end
		if hdrName then hdrName.Size = UDim2.new(0.5, -104, 1, 0) end

		local sweepHdr = Instance.new('Frame')
		sweepHdr.AnchorPoint = Vector2.new(0.5, 0.5)
		sweepHdr.Position = UDim2.new(0.5, 0, 0.5, -1)
		sweepHdr.Size = UDim2.fromOffset(162, 24)
		sweepHdr.BackgroundColor3 = common.color.bar
		sweepHdr.BorderSizePixel = 0
		sweepHdr.ZIndex = 14
		sweepHdr.Parent = hdr
		makeCorner(sweepHdr, 8)
		makeStroke(sweepHdr, common.color.stroke, 1, 0.25)

		local specTargetBtns = {}
		local function makeSpecTargetBtn(mode, label, px, pw, showDot)
			local tb = Instance.new('TextButton')
			tb.Position = UDim2.fromOffset(px, 2)
			tb.Size = UDim2.fromOffset(pw, 20)
			tb.BackgroundColor3 = common.color.bar
			tb.Text = ''
			tb.AutoButtonColor = false
			tb.BorderSizePixel = 0
			tb.ZIndex = 15
			tb.Parent = sweepHdr
			makeCorner(tb, 6)
			local st = makeStroke(tb, common.color.stroke, 1, 0.6)

			local dotF = nil
			if showDot then
				dotF = Instance.new('Frame')
				dotF.Position = UDim2.fromOffset(5, 6)
				dotF.Size = UDim2.fromOffset(8, 8)
				dotF.BorderSizePixel = 0
				dotF.ZIndex = 16
				dotF.Parent = tb
				makeCorner(dotF, 999)
			end

			local lbl = Instance.new('TextLabel')
			lbl.Position = UDim2.fromOffset(showDot and 14 or 0, 0)
			lbl.Size = UDim2.new(1, showDot and -16 or 0, 1, 0)
			lbl.BackgroundTransparency = 1
			lbl.FontFace = common.font.bold
			lbl.Text = label
			lbl.TextSize = 12
			lbl.ZIndex = 16
			lbl.Parent = tb

			specTargetBtns[mode] = {btn = tb, lbl = lbl, stroke = st, dot = dotF}
			tb.MouseButton1Click:Connect(function()
				if shared.setSweepTarget then
					shared.setSweepTarget((shared.sweepTarget == mode and mode ~= 'live') and 'live' or mode)
				end
			end)
		end
		makeSpecTargetBtn('live', 'Live', 3, 52, false)
		makeSpecTargetBtn('L', 'L', 58, 49, true)
		makeSpecTargetBtn('H', 'H', 110, 49, true)

		local function refreshSpecTargetPills()
			local curT = shared.sweepTarget or 'live'
			for m, info in specTargetBtns do
				local on = (curT == m)
				info.btn.BackgroundColor3 = on and common.color.tileHover or common.color.bar
				info.lbl.TextColor3 = on and common.color.white or common.color.textDim
				info.stroke.Color = on and common.color.white or common.color.stroke
				info.stroke.Transparency = on and 0 or 0.6
				if info.dot and shared.getSweepColor then
					local c = shared.getSweepColor(m)
					info.dot.BackgroundColor3 = Color3.fromRGB(c[1] or 255, c[2] or 255, c[3] or 255)
				end
			end
		end
		refreshSpecTargetPills()

		local curH, curS, curV = 0, 1, 1
		local secondColor = Color3.fromRGB(0, 60, 255)
		local activeMode = 'all'

		local topAreaH = math.floor((frame.Size.Y.Offset - 46) * 0.58)
		local wheelSize = math.min(topAreaH - 16, math.floor(frame.Size.X.Offset * 0.44))

		local wheelBtn = Instance.new('ImageButton')
		wheelBtn.Position = UDim2.fromOffset(14, 48)
		wheelBtn.Size = UDim2.fromOffset(wheelSize, wheelSize)
		wheelBtn.BackgroundTransparency = 1
		wheelBtn.Image = common.icons.wheel
		wheelBtn.AutoButtonColor = false
		wheelBtn.ZIndex = 12
		wheelBtn.Parent = frame

		local reticle = Instance.new('ImageLabel')
		reticle.AnchorPoint = Vector2.new(0.5, 0.5)
		reticle.Position = UDim2.fromScale(0.5, 0.5)
		reticle.Size = UDim2.fromOffset(18, 18)
		reticle.BackgroundTransparency = 1
		reticle.Image = common.icons.pointer
		reticle.ZIndex = 13
		reticle.Parent = wheelBtn

		local rightX = wheelSize + 28
		local rightW = frame.Size.X.Offset - rightX - 12

		local whiteBtn = Instance.new('TextButton')
		whiteBtn.Position = UDim2.fromOffset(rightX, 54)
		whiteBtn.Size = UDim2.fromOffset(math.floor((rightW - 8) / 2), 42)
		whiteBtn.BackgroundColor3 = common.color.tile
		whiteBtn.AutoButtonColor = false
		whiteBtn.FontFace = common.font.regular
		whiteBtn.Text = lt('white')
		whiteBtn.TextColor3 = common.color.white
		whiteBtn.TextSize = 19
		whiteBtn.ZIndex = 12
		whiteBtn.Parent = frame
		makeCorner(whiteBtn, 10)

		local saveBtn = Instance.new('TextButton')
		saveBtn.Position = UDim2.fromOffset(rightX + math.floor((rightW - 8) / 2) + 8, 54)
		saveBtn.Size = UDim2.fromOffset(math.floor((rightW - 8) / 2), 42)
		saveBtn.BackgroundColor3 = common.color.tile
		saveBtn.AutoButtonColor = false
		saveBtn.FontFace = common.font.regular
		saveBtn.Text = lt('save')
		saveBtn.TextColor3 = common.color.white
		saveBtn.TextSize = 19
		saveBtn.ZIndex = 12
		saveBtn.Parent = frame
		makeCorner(saveBtn, 10)

		local valSlider = Instance.new('TextButton')
		valSlider.Position = UDim2.fromOffset(rightX, 110)
		valSlider.Size = UDim2.fromOffset(rightW, 34)
		valSlider.BackgroundColor3 = Color3.new(1, 1, 1)
		valSlider.Text = ''
		valSlider.AutoButtonColor = false
		valSlider.BorderSizePixel = 0
		valSlider.ZIndex = 12
		valSlider.Parent = frame
		makeCorner(valSlider, 17)
		local vGrad = Instance.new('UIGradient')
		vGrad.Color = ColorSequence.new(Color3.new(0, 0, 0), Color3.new(1, 1, 1))
		vGrad.Parent = valSlider

		local vKnob = Instance.new('ImageLabel')
		vKnob.AnchorPoint = Vector2.new(0.5, 0.5)
		vKnob.Position = UDim2.fromScale(0.95, 0.5)
		vKnob.Size = UDim2.fromOffset(22, 22)
		vKnob.BackgroundTransparency = 1
		vKnob.Image = common.icons.pointer
		vKnob.ZIndex = 13
		vKnob.Parent = valSlider

		local previewBar = Instance.new('Frame')
		previewBar.Position = UDim2.fromOffset(rightX, 158)
		previewBar.Size = UDim2.fromOffset(rightW, 34)
		previewBar.BackgroundColor3 = Color3.new(1, 1, 1)
		previewBar.BorderSizePixel = 0
		previewBar.ZIndex = 12
		previewBar.Parent = frame
		makeCorner(previewBar, 17)
		local prevGrad = Instance.new('UIGradient')
		prevGrad.Parent = previewBar

		local isPushingColor = false
		local function pushColor(applyToFixtures)
			local col = Color3.fromHSV(curH, curS, curV)
			local target = shared.sweepTarget or 'live'
			if (target == 'L' or target == 'H') and shared.getSweepColor then
				local lRgb = shared.getSweepColor('L')
				local hRgb = shared.getSweepColor('H')
				local lCol = (target == 'L') and col or Color3.fromRGB(lRgb[1] or 255, lRgb[2] or 255, lRgb[3] or 255)
				local hCol = (target == 'H') and col or Color3.fromRGB(hRgb[1] or 255, hRgb[2] or 0, hRgb[3] or 0)
				prevGrad.Color = ColorSequence.new(lCol, hCol)
				if applyToFixtures ~= false and shared.setSweepColor then
					isPushingColor = true
					shared.setSweepColor(target, {
						math.clamp(math.round(col.R * 255), 0, 255),
						math.clamp(math.round(col.G * 255), 0, 255),
						math.clamp(math.round(col.B * 255), 0, 255),
					}, true)
					isPushingColor = false
				end
				return
			end
			if activeMode == 'all' then
				prevGrad.Color = ColorSequence.new(col, col)
			elseif activeMode == 'pair' or activeMode == 'half' or activeMode == 'odd' or activeMode == 'even' then
				prevGrad.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, col),
					ColorSequenceKeypoint.new(0.499, col),
					ColorSequenceKeypoint.new(0.501, secondColor),
					ColorSequenceKeypoint.new(1, secondColor),
				})
			else
				prevGrad.Color = ColorSequence.new(col, secondColor)
			end
			if applyToFixtures == false or #shared.selections == 0 then return end
			isPushingColor = true
			if activeMode == 'all' then
				fixtureEngine.applyColorPreset(shared.selections, {col}, 'all', true)
			else
				fixtureEngine.applyColorPreset(shared.selections, {col, secondColor}, activeMode, true)
			end
			isPushingColor = false
		end

		local modeBars = {}
		local function refreshModeBars()
			for mn, b in modeBars do
				b.BackgroundColor3 = mn == activeMode and accent or common.color.barInactive
			end
		end

		local function syncReticleAndKnob()
			local ang = (curH - (common.wheelHueOffset or 0.25)) * (math.pi * 2)
			reticle.Position = UDim2.fromScale(0.5 + math.cos(ang) * curS * 0.5, 0.5 + math.sin(ang) * curS * 0.5)
			vKnob.Position = UDim2.fromScale(curV, 0.5)
		end

		local function syncSpectrumFromSelections(forceSolid)
			if isPushingColor or #shared.selections == 0 then return end
			local avgR = fixtureEngine.getSelectionAvgAttr(shared.selections, 'red')
			local avgG = fixtureEngine.getSelectionAvgAttr(shared.selections, 'green')
			local avgB = fixtureEngine.getSelectionAvgAttr(shared.selections, 'blue')
			if avgR and avgG and avgB then
				local c = Color3.new(math.clamp(avgR / 100, 0, 1), math.clamp(avgG / 100, 0, 1), math.clamp(avgB / 100, 0, 1))
				local h, s, v = c:ToHSV()
				if s <= 0.002 then
					local avgH = fixtureEngine.getSelectionAvgAttr(shared.selections, 'hue')
					if avgH then h = (avgH % 100) / 100 end
				end
				curH, curS, curV = h, s, v
				if forceSolid then
					activeMode = 'all'
					refreshModeBars()
				end
				syncReticleAndKnob()
				pushColor(false)
			end
		end

		local dragWheel = false
		local dragVal = false

		local function sampleWheel(sx, sy)
			local cx = wheelBtn.AbsolutePosition.X + wheelBtn.AbsoluteSize.X * 0.5
			local cy = wheelBtn.AbsolutePosition.Y + wheelBtn.AbsoluteSize.Y * 0.5
			local rad = math.max(1, wheelBtn.AbsoluteSize.X * 0.5)
			local dx, dy = (sx - cx) / rad, (sy - cy) / rad
			local dist = math.sqrt(dx * dx + dy * dy)
			if dist > 1 then
				dx /= dist; dy /= dist; dist = 1
			end
			local angle = math.atan2(dy, dx)

			curH = ((angle / (math.pi * 2)) + 1 + (common.wheelHueOffset or 0.25)) % 1
			curS = dist
			reticle.Position = UDim2.fromScale(0.5 + dx * 0.5, 0.5 + dy * 0.5)
			pushColor()
		end

		local specStopTracking = nil
		local function specTrackMove()
			if specStopTracking then specStopTracking() end
			specStopTracking = common.startDragTracking(wheelBtn, function(x, y)
				if dragWheel then
					sampleWheel(x, y)
				elseif dragVal then
					local f = math.clamp((x - valSlider.AbsolutePosition.X) / math.max(1, valSlider.AbsoluteSize.X), 0, 1)
					curV = f
					vKnob.Position = UDim2.fromScale(f, 0.5)
					pushColor()
				end
			end)
		end

		wheelBtn.InputBegan:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
				dragWheel = true
				sampleWheel(inp.Position.X, inp.Position.Y)
				specTrackMove()
			end
		end)
		valSlider.InputBegan:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
				dragVal = true
				local f = math.clamp((inp.Position.X - valSlider.AbsolutePosition.X) / math.max(1, valSlider.AbsoluteSize.X), 0, 1)
				curV = f
				vKnob.Position = UDim2.fromScale(f, 0.5)
				pushColor()
				specTrackMove()
			end
		end)
		track(userInput.InputEnded:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
				dragWheel = false
				dragVal = false
				if specStopTracking then
					specStopTracking()
					specStopTracking = nil
				end
			end
		end))
		table.insert(conns, function()
			dragWheel = false
			dragVal = false
			if specStopTracking then
				specStopTracking()
				specStopTracking = nil
			end
		end)

		whiteBtn.MouseButton1Click:Connect(function()
			curS = 0; curV = 1
			reticle.Position = UDim2.fromScale(0.5, 0.5)
			vKnob.Position = UDim2.fromScale(1, 0.5)
			pushColor()
		end)

		saveBtn.MouseButton1Click:Connect(function()
			secondColor = Color3.fromHSV(curH, curS, curV)
			pushColor()
		end)

		local slotTop = 48 + wheelSize + 14
		local slotAreaH = frame.Size.Y.Offset - slotTop - 8
		local modeList = {'all', 'pair', 'half', 'align', 'odd', 'even'}
		local pad = 6
		local cols = 3
		local rows = 2
		local cw = math.floor((frame.Size.X.Offset - 16 - (cols - 1) * pad) / cols)
		local ch = math.max(40, math.floor((slotAreaH - (rows - 1) * pad) / rows))

		for i = 1, 6 do
			local rr = math.floor((i - 1) / cols)
			local cc = (i - 1) % cols
			local modeName = modeList[i]
			local mb = Instance.new('TextButton')
			mb.Position = UDim2.fromOffset(8 + cc * (cw + pad), slotTop + rr * (ch + pad))
			mb.Size = UDim2.fromOffset(cw, ch)
			mb.BackgroundColor3 = common.color.tile
			mb.AutoButtonColor = false
			mb.FontFace = common.font.regular
			mb.Text = lt(modeName)
			mb.TextColor3 = common.color.white
			mb.TextSize = 18
			mb.ZIndex = 12
			mb.Parent = frame
			makeCorner(mb, 10)

			local bar = Instance.new('Frame')
			bar.AnchorPoint = Vector2.new(0.5, 1)
			bar.Position = UDim2.new(0.5, 0, 1, -6)
			bar.Size = UDim2.new(0.6, 0, 0, 4)
			bar.BackgroundColor3 = modeName == activeMode and accent or common.color.barInactive
			bar.BorderSizePixel = 0
			bar.ZIndex = 13
			bar.Parent = mb
			makeCorner(bar, 2)
			modeBars[modeName] = bar

			mb.MouseButton1Click:Connect(function()
				if modeName == 'pair' then
					local primary = Color3.fromHSV(curH, curS, curV)
					if activeMode == 'pair' then
						local h2, s2, v2 = secondColor:ToHSV()
						curH, curS, curV = h2, s2, v2
						secondColor = primary
						local ang = (curH - (common.wheelHueOffset or 0.25)) * (math.pi * 2)
						reticle.Position = UDim2.fromScale(0.5 + math.cos(ang) * curS * 0.5, 0.5 + math.sin(ang) * curS * 0.5)
						vKnob.Position = UDim2.fromScale(curV, 0.5)
					end
				end
				activeMode = modeName
				for mn, b in modeBars do
					b.BackgroundColor3 = mn == activeMode and accent or common.color.barInactive
				end
				pushColor()
			end)
		end

		local function syncSpectrumFromSweep()
			if not shared.getSweepColor then return end
			local target = shared.sweepTarget
			if target ~= 'L' and target ~= 'H' then return end
			local rgb = shared.getSweepColor(target)
			local c = Color3.fromRGB(rgb[1] or 255, rgb[2] or 255, rgb[3] or 255)
			local h, s, v = c:ToHSV()
			if s > 0.002 then curH = h end
			curS, curV = s, v
			syncReticleAndKnob()
			pushColor(false)
		end

		track(shared.on('sweepTargetChanged', function()
			refreshSpecTargetPills()
			if shared.sweepTarget == 'L' or shared.sweepTarget == 'H' then
				syncSpectrumFromSweep()
			else
				syncSpectrumFromSelections(false)
			end
		end))
		track(shared.on('sweepColorsChanged', function()
			refreshSpecTargetPills()
			if not isPushingColor and not dragWheel and not dragVal and (shared.sweepTarget == 'L' or shared.sweepTarget == 'H') then
				syncSpectrumFromSweep()
			end
		end))
		track(shared.on('selectionChanged', function()
			if shared.sweepTarget == 'live' then syncSpectrumFromSelections(false) end
		end))
		track(shared.on('colorPresetApplied', function(colors, mode)
			if shared.sweepTarget ~= 'live' or isPushingColor or type(colors) ~= 'table' or #colors == 0 then return end
			local function toC3(v)
				return typeof(v) == 'Color3' and v or Color3.fromRGB(v[1] or 255, v[2] or 255, v[3] or 255)
			end
			local c1 = toC3(colors[1])
			local h, s, v = c1:ToHSV()
			curH, curS, curV = h, s, v
			if #colors >= 2 then
				secondColor = toC3(colors[2])
				activeMode = (mode and modeBars[mode]) and mode or 'align'
			else
				activeMode = 'all'
			end
			refreshModeBars()
			syncReticleAndKnob()
			pushColor(false)
		end))
		track(shared.on('attrChanged', function(attr)
			if shared.sweepTarget == 'live' and not dragWheel and not dragVal and (attr == nil or attr == 'hue' or attr == 'saturation' or attr == 'red' or attr == 'green' or attr == 'blue') then
				syncSpectrumFromSelections(attr ~= nil)
			end
		end))
		if shared.sweepTarget == 'L' or shared.sweepTarget == 'H' then
			syncSpectrumFromSweep()
		else
			syncSpectrumFromSelections(false)
		end

	elseif win.kind == 'hoist' then
		makeFullHeaderBar()

		local pad = 10
		local topY = 46
		local innerW = frame.Size.X.Offset - pad * 2
		local innerH = frame.Size.Y.Offset - topY - pad
		local hoistSpeed = math.clamp(tonumber(win.hoistSpeed) or 100, 10, 300)

		local infoLbl = Instance.new('TextLabel')
		infoLbl.Position = UDim2.fromOffset(pad, topY)
		infoLbl.Size = UDim2.new(0.5, 0, 0, 24)
		infoLbl.BackgroundTransparency = 1
		infoLbl.FontFace = common.font.bold
		infoLbl.TextColor3 = common.color.textDim
		infoLbl.TextSize = 16
		infoLbl.TextXAlignment = Enum.TextXAlignment.Left
		infoLbl.ZIndex = 11
		infoLbl.Parent = frame

		local spdValLbl = Instance.new('TextLabel')
		spdValLbl.AnchorPoint = Vector2.new(1, 0)
		spdValLbl.Position = UDim2.new(1, -pad, 0, topY)
		spdValLbl.Size = UDim2.new(0.45, 0, 0, 24)
		spdValLbl.BackgroundTransparency = 1
		spdValLbl.FontFace = common.font.bold
		spdValLbl.Text = `{lt('speed')}: {hoistSpeed}`
		spdValLbl.TextColor3 = common.color.white
		spdValLbl.TextSize = 16
		spdValLbl.TextXAlignment = Enum.TextXAlignment.Right
		spdValLbl.ZIndex = 11
		spdValLbl.Parent = frame

		local spdTrack = Instance.new('TextButton')
		spdTrack.Position = UDim2.fromOffset(pad, topY + 28)
		spdTrack.Size = UDim2.fromOffset(innerW, 28)
		spdTrack.BackgroundColor3 = common.color.black
		spdTrack.Text = ''
		spdTrack.AutoButtonColor = false
		spdTrack.BorderSizePixel = 0
		spdTrack.ZIndex = 11
		spdTrack.Parent = frame
		makeCorner(spdTrack, 14)
		makeStroke(spdTrack, common.color.stroke, 2)

		local spdFill = Instance.new('Frame')
		spdFill.Size = UDim2.fromScale((hoistSpeed - 10) / 290, 1)
		spdFill.BackgroundColor3 = accent
		spdFill.BorderSizePixel = 0
		spdFill.ZIndex = 12
		spdFill.Parent = spdTrack
		makeCorner(spdFill, 14)

		local holdingAction = nil
		local function getWinTargets()
			return addonsUi and addonsUi.getActiveHoistTargetIds() or {}
		end

		local function refreshHoistCount()
			local targets = getWinTargets()
			if #targets > 0 then
				infoLbl.Text = `{lt('selected hoists')}: {#targets}`
				infoLbl.TextColor3 = accent
			else
				infoLbl.Text = `{lt('selected hoists')}: {#shared.hoists} ({lt('all')})`
				infoLbl.TextColor3 = common.color.textDim
			end
		end

		local function setSpeedFromX(screenX)
			local frac = math.clamp((screenX - spdTrack.AbsolutePosition.X) / math.max(1, spdTrack.AbsoluteSize.X), 0, 1)
			hoistSpeed = math.round(10 + frac * 290)
			win.hoistSpeed = hoistSpeed
			spdFill.Size = UDim2.fromScale(frac, 1)
			spdValLbl.Text = `{lt('speed')}: {hoistSpeed}`
			spdValLbl.TextColor3 = hoistSpeed > 200 and common.color.yellow or common.color.white
			if holdingAction then
				shared.sendAction('hoist', {op = 'hold', action = holdingAction, speed = hoistSpeed, targets = getWinTargets()})
			end
		end

		local draggingSpd = false
		local stopSpdTrack = nil
		spdTrack.InputBegan:Connect(function(inp)
			if shared.slotPickMode then return end
			if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
				draggingSpd = true
				setSpeedFromX(inp.Position.X)
				if stopSpdTrack then stopSpdTrack() end
				stopSpdTrack = common.startDragTracking(spdTrack, function(x)
					if draggingSpd then setSpeedFromX(x) end
				end)
			end
		end)
		track(userInput.InputEnded:Connect(function(inp)
			if draggingSpd and (inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch) then
				draggingSpd = false
				if stopSpdTrack then stopSpdTrack(); stopSpdTrack = nil end
			end
		end))
		table.insert(conns, function()
			draggingSpd = false
			if stopSpdTrack then stopSpdTrack(); stopSpdTrack = nil end
		end)

		local btnY = topY + 66
		local ctrlRowH = math.max(40, innerH - 66)
		local bw = math.floor((innerW - 12) / 3)

		local function makeHoistBtn(idx, text, mode)
			local b = Instance.new('TextButton')
			b.Position = UDim2.fromOffset(pad + (idx - 1) * (bw + 6), btnY)
			b.Size = UDim2.fromOffset(bw, ctrlRowH)
			b.BackgroundColor3 = common.color.tile
			b.AutoButtonColor = false
			b.FontFace = common.font.bold
			b.Text = lt(text)
			b.TextColor3 = common.color.white
			b.TextSize = 18
			b.ZIndex = 11
			b.Parent = frame
			makeCorner(b, 10)
			if mode == 'raise' or mode == 'lower' then
				b.InputBegan:Connect(function(inp)
					if shared.slotPickMode then return end
					if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
						holdingAction = mode
						b.BackgroundColor3 = accent
						b.TextColor3 = common.color.black
						shared.sendAction('hoist', {op = 'hold', action = mode, speed = hoistSpeed, targets = getWinTargets()})
					end
				end)
				track(userInput.InputEnded:Connect(function(inp)
					if holdingAction == mode and (inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch) then
						holdingAction = nil
						b.BackgroundColor3 = common.color.tile
						b.TextColor3 = common.color.white
						shared.sendAction('hoist', {op = 'hold', action = 'stop'})
						local sels = (#shared.selections > 0) and common.deepCopy(shared.selections) or {{fixture = 'hoist', module = 'main', all = true}}
						local curH = fixtureEngine.getSelectionAvgAttr(sels, 'height') or 0
						shared.emit('recordEvent', {
							kind = 'hoistAction',
							label = `hoist {mode} ({string.format('%.1f', curH)})`,
							value = curH,
							selections = sels,
							duration = 1.5,
						})
					end
				end))
			else
				b.MouseButton1Click:Connect(function()
					if shared.slotPickMode then return end
					shared.sendAction('hoist', {op = 'default', speed = hoistSpeed, targets = getWinTargets()})
					local sels = (#shared.selections > 0) and common.deepCopy(shared.selections) or {{fixture = 'hoist', module = 'main', all = true}}
					shared.emit('recordEvent', {
						kind = 'hoistAction',
						label = 'hoist home',
						value = 0,
						selections = sels,
						duration = 1.5,
					})
				end)
			end
			b.MouseButton2Click:Connect(function()
				if not shared.slotPickMode then openWindowMenu() end
			end)
		end

		makeHoistBtn(1, 'raise', 'raise')
		makeHoistBtn(2, 'lower', 'lower')
		makeHoistBtn(3, 'home', 'default')
		table.insert(conns, function()
			if holdingAction then
				holdingAction = nil
				shared.sendAction('hoist', {op = 'hold', action = 'stop'})
			end
		end)

		track(shared.on('selectionChanged', refreshHoistCount))
		track(shared.on('hoistsChanged', refreshHoistCount))
		refreshHoistCount()

	elseif win.kind == 'crowd' then
		makeFullHeaderBar()
		local crowdEng = shared.crowdEngine
		local pad = 8
		local topY = 44
		local innerW = frame.Size.X.Offset - pad * 2
		local innerH = frame.Size.Y.Offset - topY - pad

		local topControls = Instance.new('Frame')
		topControls.Position = UDim2.fromOffset(pad, topY)
		topControls.Size = UDim2.fromOffset(innerW, 34)
		topControls.BackgroundTransparency = 1
		topControls.ZIndex = 12
		topControls.Parent = frame

		local function makeCrowdTopBtn(px, pw, text)
			local b = Instance.new('TextButton')
			b.Position = UDim2.fromOffset(px, 0)
			b.Size = UDim2.fromOffset(pw, 32)
			b.BackgroundColor3 = common.color.tile
			b.AutoButtonColor = false
			b.FontFace = common.font.semiBold
			b.Text = text
			b.TextColor3 = common.color.white
			b.TextSize = 13
			b.ZIndex = 13
			b.Parent = topControls
			makeCorner(b, 8)
			makeStroke(b, common.color.stroke, 1, 0.3)
			return b
		end

		local onBtn = makeCrowdTopBtn(0, 68, 'ON')
		local colModeBtn = makeCrowdTopBtn(74, 118, 'Color: Manual')
		local pickColBtn = makeCrowdTopBtn(198, math.max(96, innerW - 198), 'Pick Color / Fixture')

		local effScroll = Instance.new('ScrollingFrame')
		effScroll.Position = UDim2.fromOffset(pad, topY + 40)
		effScroll.Size = UDim2.fromOffset(innerW, math.max(70, innerH - 94))
		effScroll.BackgroundTransparency = 1
		effScroll.BorderSizePixel = 0
		effScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		effScroll.CanvasSize = UDim2.fromOffset(0, 0)
		effScroll.ScrollBarThickness = 4
		effScroll.ZIndex = 12
		effScroll.Parent = frame
		local eGrid = Instance.new('UIGridLayout')
		local eCols = (innerW >= 420) and 3 or 2
		eGrid.CellSize = UDim2.fromOffset(math.floor((innerW - (eCols - 1) * 6 - 8) / eCols), 36)
		eGrid.CellPadding = UDim2.fromOffset(6, 6)
		eGrid.SortOrder = Enum.SortOrder.LayoutOrder
		eGrid.Parent = effScroll

		local effBtns = {}
		local effList = (crowdEng and crowdEng.EFFECTS) or {}
		for idx, ed in ipairs(effList) do
			local eb = Instance.new('TextButton')
			eb.LayoutOrder = idx
			eb.BackgroundColor3 = common.color.tile
			eb.AutoButtonColor = false
			eb.FontFace = common.font.semiBold
			eb.Text = ed.label
			eb.TextColor3 = common.color.textDim
			eb.TextSize = 13
			eb.ZIndex = 13
			eb.Parent = effScroll
			makeCorner(eb, 8)
			local st = makeStroke(eb, common.color.stroke, 1, 0.35)
			effBtns[ed.id] = {btn = eb, stroke = st}
			eb.MouseButton1Click:Connect(function()
				if crowdEng then crowdEng.applyState({effect = ed.id}, true) end
			end)
		end

		local widthY = topY + innerH - 46
		local widthBar = Instance.new('Frame')
		widthBar.Position = UDim2.fromOffset(pad, widthY)
		widthBar.Size = UDim2.fromOffset(innerW - 86, 40)
		widthBar.BackgroundColor3 = common.color.black
		widthBar.BorderSizePixel = 0
		widthBar.ZIndex = 12
		widthBar.Parent = frame
		makeCorner(widthBar, 10)
		makeStroke(widthBar, common.color.stroke, 1, 0.3)

		local widthFill = Instance.new('Frame')
		widthFill.Size = UDim2.fromScale(0.25, 1)
		widthFill.BackgroundColor3 = accent
		widthFill.BackgroundTransparency = 0.55
		widthFill.BorderSizePixel = 0
		widthFill.ZIndex = 13
		widthFill.Parent = widthBar
		makeCorner(widthFill, 10)

		local widthLbl = Instance.new('TextLabel')
		widthLbl.Size = UDim2.fromScale(1, 1)
		widthLbl.BackgroundTransparency = 1
		widthLbl.FontFace = common.font.semiBold
		widthLbl.Text = 'Sweep Width: 35'
		widthLbl.TextColor3 = common.color.white
		widthLbl.TextSize = 13
		widthLbl.ZIndex = 14
		widthLbl.Parent = widthBar

		local widthHit = Instance.new('TextButton')
		widthHit.Size = UDim2.fromScale(1, 1)
		widthHit.BackgroundTransparency = 1
		widthHit.Text = ''
		widthHit.ZIndex = 15
		widthHit.Parent = widthBar

		local spdBtn = Instance.new('TextButton')
		spdBtn.Position = UDim2.fromOffset(pad + innerW - 80, widthY)
		spdBtn.Size = UDim2.fromOffset(80, 40)
		spdBtn.BackgroundColor3 = common.color.tile
		spdBtn.AutoButtonColor = false
		spdBtn.FontFace = common.font.bold
		spdBtn.Text = '1.0x'
		spdBtn.TextColor3 = common.color.white
		spdBtn.TextSize = 14
		spdBtn.ZIndex = 13
		spdBtn.Parent = frame
		makeCorner(spdBtn, 10)
		makeStroke(spdBtn, common.color.stroke, 1, 0.3)

		local function refreshCrowdUI()
			local st = crowdEng and crowdEng.getState() or {enabled = true, effect = 'solid', colorMode = 'manual', color = {0, 210, 255}, width = 35, speed = 1}
			onBtn.Text = st.enabled ~= false and 'ON' or 'OFF'
			onBtn.BackgroundColor3 = st.enabled ~= false and common.color.green or common.color.red
			onBtn.TextColor3 = common.color.black

			if st.colorMode == 'fixture' then
				colModeBtn.Text = 'Mode: Fixture'
				pickColBtn.Text = st.fixtureLink and ('Link: ' .. st.fixtureLink) or 'Pick Fixture'
				pickColBtn.BackgroundColor3 = common.color.tileHover
				pickColBtn.TextColor3 = common.color.white
			elseif st.colorMode == 'sweepLH' then
				colModeBtn.Text = 'Mode: Sweep L/H'
				pickColBtn.Text = 'Uses Global L -> H'
				pickColBtn.BackgroundColor3 = common.color.tile
				pickColBtn.TextColor3 = common.color.textSoft
			else
				colModeBtn.Text = 'Mode: Manual'
				local c = st.color or {0, 210, 255}
				pickColBtn.Text = `RGB({c[1]},{c[2]},{c[3]})`
				pickColBtn.BackgroundColor3 = Color3.fromRGB(c[1] or 0, c[2] or 210, c[3] or 255)
				pickColBtn.TextColor3 = common.color.black
			end

			for eid, info in pairs(effBtns) do
				local on = (st.effect == eid)
				info.btn.BackgroundColor3 = on and common.color.tileHover or common.color.tile
				info.btn.TextColor3 = on and common.color.white or common.color.textDim
				info.stroke.Color = on and common.color.white or common.color.stroke
				info.stroke.Transparency = on and 0 or 0.35
			end

			local wVal = math.clamp(tonumber(st.width) or 35, 5, 150)
			local frac = (wVal - 5) / 145
			widthFill.Size = UDim2.fromScale(frac, 1)
			widthLbl.Text = `Sweep Width: {math.round(wVal)} studs`
			spdBtn.Text = string.format('%.1fx', tonumber(st.speed) or 1)
		end

		onBtn.MouseButton1Click:Connect(function()
			if not crowdEng then return end
			crowdEng.applyState({enabled = not (crowdEng.getState().enabled ~= false)}, true)
		end)
		colModeBtn.MouseButton1Click:Connect(function()
			if not crowdEng then return end
			local cur = crowdEng.getState().colorMode
			local nxt = (cur == 'manual') and 'fixture' or ((cur == 'fixture') and 'sweepLH' or 'manual')
			local patch = {colorMode = nxt}
			if nxt == 'fixture' and not crowdEng.getState().fixtureLink and fixtureEngine and fixtureEngine.getAvailableFixtures then
				local av = fixtureEngine.getAvailableFixtures()
				if av[1] then patch.fixtureLink = av[1] end
			end
			crowdEng.applyState(patch, true)
		end)
		pickColBtn.MouseButton1Click:Connect(function()
			if not crowdEng then return end
			local st = crowdEng.getState()
			if st.colorMode == 'fixture' then
				local avail = (fixtureEngine and fixtureEngine.getAvailableFixtures) and fixtureEngine.getAvailableFixtures() or {}
				if #avail == 0 then return end
				ctx.modalHost:openGridPicker({
					title = 'link crowd glowsticks to fixture color',
					items = avail, selected = st.fixtureLink, cols = 2, fillRows = 4, confirm = true,
					onSelect = function(fx) crowdEng.applyState({colorMode = 'fixture', fixtureLink = fx}, true) end,
				})
			elseif st.colorMode == 'manual' then
				local c = st.color or {0, 210, 255}
				ctx.modalHost:openColorPicker('crowd glowstick color', common.color3ToHsv100(Color3.fromRGB(c[1], c[2], c[3])), function(hsv)
					local c3 = common.hsvToColor3(hsv)
					crowdEng.applyState({color = {math.round(c3.R * 255), math.round(c3.G * 255), math.round(c3.B * 255)}}, true)
				end)
			end
		end)
		spdBtn.MouseButton1Click:Connect(function()
			if not crowdEng then return end
			local s = tonumber(crowdEng.getState().speed) or 1
			local nxt = (s >= 3.0) and 0.5 or (s + 0.5)
			crowdEng.applyState({speed = nxt}, true)
		end)

		local dragWidth = false
		local stopWidthDrag = nil
		local function applyWidthAtX(sx)
			if not crowdEng then return end
			local f = math.clamp((sx - widthBar.AbsolutePosition.X) / math.max(1, widthBar.AbsoluteSize.X), 0, 1)
			local wVal = math.round(5 + f * 145)
			crowdEng.applyState({width = wVal}, true)
		end
		widthHit.InputBegan:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
				dragWidth = true
				applyWidthAtX(inp.Position.X)
				if stopWidthDrag then stopWidthDrag() end
				stopWidthDrag = common.startDragTracking(widthHit, function(x)
					if dragWidth then applyWidthAtX(x) end
				end)
			end
		end)
		track(userInput.InputEnded:Connect(function(inp)
			if dragWidth and (inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch) then
				dragWidth = false
				if stopWidthDrag then stopWidthDrag(); stopWidthDrag = nil end
			end
		end))
		track(shared.on('crowdChanged', refreshCrowdUI))
		refreshCrowdUI()

	elseif win.kind == 'cams' then
		win.slots = win.slots or {}
		local camsEng = shared.camsEngine
		local pad = 6
		local innerW = frame.Size.X.Offset - pad * 2
		local innerH = frame.Size.Y.Offset - pad * 2
		local tileW = math.floor((innerW - (math.max(1, win.w) - 1) * pad) / math.max(1, win.w))
		local tileH = math.floor((innerH - (math.max(1, win.h) - 1) * pad) / math.max(1, win.h))
		local leftCols = (win.w >= 6) and 2 or 1
		local leftW = leftCols * tileW + (leftCols - 1) * pad
		local rightX = pad + leftW + pad
		local rightW = innerW - leftW - pad

		local leftCol = Instance.new('Frame')
		leftCol.Position = UDim2.fromOffset(pad, pad)
		leftCol.Size = UDim2.fromOffset(leftW, innerH)
		leftCol.BackgroundTransparency = 1
		leftCol.ZIndex = 12
		leftCol.Parent = frame

		local slotScroll = Instance.new('ScrollingFrame')
		slotScroll.Position = UDim2.fromOffset(0, 0)
		slotScroll.Size = UDim2.fromOffset(leftW, innerH)
		slotScroll.BackgroundTransparency = 1
		slotScroll.BorderSizePixel = 0
		slotScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		slotScroll.CanvasSize = UDim2.fromOffset(0, 0)
		slotScroll.ScrollBarThickness = 3
		slotScroll.ZIndex = 12
		slotScroll.Parent = leftCol
		local sLayout = Instance.new('UIGridLayout')
		sLayout.CellSize = UDim2.fromOffset(tileW, tileH)
		sLayout.CellPadding = UDim2.fromOffset(pad, pad)
		sLayout.SortOrder = Enum.SortOrder.LayoutOrder
		sLayout.Parent = slotScroll

		local cHdr = Instance.new('TextButton')
		cHdr.LayoutOrder = 0
		cHdr.Size = UDim2.fromOffset(tileW, tileH)
		cHdr.BackgroundColor3 = common.color.tile
		cHdr.Text = ''
		cHdr.AutoButtonColor = false
		cHdr.BorderSizePixel = 0
		cHdr.ClipsDescendants = true
		cHdr.ZIndex = 13
		cHdr.Parent = slotScroll
		makeCorner(cHdr, 15)
		makeStroke(cHdr, common.color.stroke, 2, 0.12)
		cHdr.MouseButton2Click:Connect(openWindowMenu)

		local cTopBar = Instance.new('Frame')
		cTopBar.Position = UDim2.fromOffset(10, 7)
		cTopBar.Size = UDim2.new(1, -20, 0, 4)
		cTopBar.BackgroundColor3 = accent
		cTopBar.BorderSizePixel = 0
		cTopBar.ZIndex = 14
		cTopBar.Parent = cHdr
		makeCorner(cTopBar, 999)

		local cHdrLbl = Instance.new('TextLabel')
		cHdrLbl.Position = UDim2.fromOffset(6, 14)
		cHdrLbl.Size = UDim2.new(1, -12, 0, 28)
		cHdrLbl.BackgroundTransparency = 1
		cHdrLbl.FontFace = common.font.bold
		cHdrLbl.Text = 'Cams'
		cHdrLbl.TextColor3 = accent
		cHdrLbl.TextSize = 18
		cHdrLbl.ZIndex = 14
		cHdrLbl.Parent = cHdr

		local function openCamCueEditor(sk, existing)
			local camList = camsEng and camsEng.getCameraList() or {}
			local camNames = {}
			for _, c in ipairs(camList) do table.insert(camNames, c.name) end
			if #camNames == 0 then camNames = {'Cam_1_Front'} end

			local draft = existing and common.deepCopy(existing) or {
				name = '',
				fromCam = camNames[1],
				toCam = camNames[math.min(2, #camNames)],
				ease = 'sine',
				customGraph = nil,
				duration = 3.0,
				fov = 70,
				loop = false,
				targetMode = 'stage',
			}

			local function reopenCam(noAnim)
				local m = ctx.modalHost:openCustom({
					title = existing and 'edit cam transition cue' or 'new cam transition cue',
					subtitle = 'transition from Cam 1 to Cam 2 with Cut, Sine, Cos, Linear, or Custom Graph',
					width = 640,
					height = 480,
					noAnim = noAnim,
					actions = {
						{kind = 'close'},
						{
							kind = 'accept',
							tooltip = 'save cam cue',
							onClick = function()
								local fn = (draft.name and #draft.name:gsub('%s+', '') > 0) and draft.name or (`{draft.fromCam} -> {draft.toCam}`)
								draft.name = fn
								ctx.modalHost:closeTop()
								shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = common.deepCopy(draft)})
							end,
						},
					},
				})
				local sc = Instance.new('ScrollingFrame')
				sc.Size = UDim2.fromScale(1, 1)
				sc.BackgroundTransparency = 1
				sc.BorderSizePixel = 0
				sc.AutomaticCanvasSize = Enum.AutomaticSize.Y
				sc.CanvasSize = UDim2.fromOffset(0, 0)
				sc.ScrollBarThickness = 4
				sc.ZIndex = 6
				sc.Parent = m.body
				local rl = Instance.new('UIListLayout')
				rl.Padding = UDim.new(0, 8)
				rl.SortOrder = Enum.SortOrder.LayoutOrder
				rl.Parent = sc

				local function cRow(ord, lbl, val, fn)
					local r = Instance.new('TextButton')
					r.LayoutOrder = ord
					r.Size = UDim2.new(1, -6, 0, 44)
					r.BackgroundColor3 = common.color.tile
					r.AutoButtonColor = false
					r.Text = ''
					r.ZIndex = 7
					r.Parent = sc
					makeCorner(r, 10)
					makeStroke(r, common.color.stroke, 1, 0.3)
					local tl = Instance.new('TextLabel')
					tl.Position = UDim2.fromOffset(14, 0); tl.Size = UDim2.new(0.48, -14, 1, 0); tl.BackgroundTransparency = 1
					tl.FontFace = common.font.semiBold; tl.Text = lbl; tl.TextColor3 = common.color.textDim; tl.TextSize = 14
					tl.TextXAlignment = Enum.TextXAlignment.Left; tl.ZIndex = 8; tl.Parent = r
					local vl = Instance.new('TextLabel')
					vl.Position = UDim2.new(0.48, 0, 0, 0); vl.Size = UDim2.new(0.52, -14, 1, 0); vl.BackgroundTransparency = 1
					vl.FontFace = common.font.bold; vl.Text = tostring(val); vl.TextColor3 = common.color.white; vl.TextSize = 14
					vl.TextXAlignment = Enum.TextXAlignment.Right; vl.TextTruncate = Enum.TextTruncate.AtEnd; vl.ZIndex = 8; vl.Parent = r
					r.MouseButton1Click:Connect(fn)
				end

				cRow(0, 'Load Cam Preset', '8 Broadcast Presets ->', function()
					local pNames, byName = {}, {}
					for _, pr in ipairs((camsEng and camsEng.PRESETS) or {}) do
						table.insert(pNames, pr.name)
						byName[pr.name] = pr
					end
					ctx.modalHost:openGridPicker({
						title = 'cam presets', items = pNames, selected = draft.name, cols = 2, fillRows = 4, confirm = true,
						onSelect = function(pn)
							local pr = byName[pn]
							if pr then
								draft.name = pr.name
								draft.ease = pr.ease
								draft.duration = pr.duration
								draft.fov = pr.fov
								draft.bars = pr.bars
								draft.beatFov = pr.beatFov
								draft.autoFov = pr.autoFov
								draft.shake = pr.shake
								draft.dof = pr.dof
								draft.loop = pr.loop
								draft.transition = pr.transition
								draft.targetMode = pr.targetMode
								draft.orbitSpeed = pr.orbitSpeed
								draft.orbitRadius = pr.orbitRadius
							end
							ctx.modalHost:closeTop(true); reopenCam(true)
						end,
					})
				end)
				cRow(1, 'Cue Name', (#(draft.name or '') > 0) and draft.name or 'Auto', function()
					ctx.modalHost:openTextInput({title = 'cam cue name', initial = draft.name or '', onAccept = function(t) draft.name = t; ctx.modalHost:closeTop(true); reopenCam(true) end})
				end)
				cRow(2, 'From Cam (Group 1)', draft.fromCam, function()
					ctx.modalHost:openGridPicker({title = 'select start camera', items = camNames, selected = draft.fromCam, cols = 2, fillRows = 4, confirm = true, onSelect = function(v) draft.fromCam = v; ctx.modalHost:closeTop(true); reopenCam(true) end})
				end)
				cRow(3, 'To Cam (Group 2)', draft.toCam, function()
					ctx.modalHost:openGridPicker({title = 'select end camera', items = camNames, selected = draft.toCam, cols = 2, fillRows = 4, confirm = true, onSelect = function(v) draft.toCam = v; ctx.modalHost:closeTop(true); reopenCam(true) end})
				end)
				cRow(4, 'Transition Curve', draft.ease, function()
					ctx.modalHost:openGridPicker({
						title = 'transition curve', items = {'cut', 'sine', 'cos', 'linear', 'customGraph'}, selected = draft.ease, cols = 3, fillRows = 2, confirm = true,
						onSelect = function(v)
							draft.ease = v
							if v == 'customGraph' and shared.graphEngine and shared.graphEngine.openGraphEditor then
								ctx.modalHost:closeTop(true)
								shared.graphEngine.openGraphEditor(ctx.modalHost, draft.customGraph, function(curve)
									draft.customGraph = curve
									reopenCam(true)
								end)
							else
								ctx.modalHost:closeTop(true); reopenCam(true)
							end
						end,
					})
				end)
				cRow(5, 'Duration', string.format('%.1fs', tonumber(draft.duration) or 3), function()
					ctx.modalHost:openSlider({title = 'dolly duration (s)', min = 0.2, max = 20, initial = tonumber(draft.duration) or 3, onAccept = function(v) draft.duration = v; ctx.modalHost:closeTop(true); reopenCam(true) end})
				end)
				cRow(6, 'Camera FOV', `{math.round(tonumber(draft.fov) or 70)}°`, function()
					ctx.modalHost:openSlider({title = 'field of view', min = 25, max = 110, initial = tonumber(draft.fov) or 70, integer = true, onAccept = function(v) draft.fov = math.round(v); ctx.modalHost:closeTop(true); reopenCam(true) end})
				end)
				cRow(7, 'Target Lock', draft.targetMode or 'stage', function()
					ctx.modalHost:openGridPicker({title = 'camera look target', items = {'none', 'stage', 'focus', 'player'}, selected = draft.targetMode, cols = 2, fillRows = 2, confirm = true, onSelect = function(v) draft.targetMode = v; ctx.modalHost:closeTop(true); reopenCam(true) end})
				end)
				cRow(8, 'Ping-Pong Loop', draft.loop and 'ON' or 'OFF', function()
					draft.loop = not draft.loop; ctx.modalHost:closeTop(true); reopenCam(true)
				end)
				cRow(9, 'Transition Flash', draft.transition or 'None', function()
					local order = {'None', 'Black', 'White'}
					local idx = (table.find(order, draft.transition or 'None') or 1) % #order + 1
					draft.transition = order[idx]; ctx.modalHost:closeTop(true); reopenCam(true)
				end)
				cRow(10, 'Cinematic Bars', draft.bars and 'ON' or 'OFF', function()
					draft.bars = not draft.bars; ctx.modalHost:closeTop(true); reopenCam(true)
				end)
				cRow(11, 'Beat FOV', draft.beatFov and 'ON' or 'OFF', function()
					draft.beatFov = not draft.beatFov; ctx.modalHost:closeTop(true); reopenCam(true)
				end)
				cRow(12, 'Auto FOV', draft.autoFov and 'ON' or 'OFF', function()
					draft.autoFov = not draft.autoFov; ctx.modalHost:closeTop(true); reopenCam(true)
				end)
				cRow(13, 'Handheld Shake', draft.shake and 'ON' or 'OFF', function()
					draft.shake = not draft.shake; ctx.modalHost:closeTop(true); reopenCam(true)
				end)
				cRow(14, 'DOF Blur', draft.dof and 'ON' or 'OFF', function()
					draft.dof = not draft.dof; ctx.modalHost:closeTop(true); reopenCam(true)
				end)
			end
			reopenCam(false)
		end

		local slotBtns = {}
		local camSlotTotal = math.max(7, leftCols * math.max(1, win.h) - 1)
		for idx = 1, camSlotTotal do
			local sk = 'c' .. tostring(idx)
			local slot = win.slots[sk]
			local sb = Instance.new('TextButton')
			sb.LayoutOrder = idx
			sb.Size = UDim2.fromOffset(tileW, tileH)
			sb.BackgroundColor3 = common.color.tile
			sb.AutoButtonColor = false
			sb.BorderSizePixel = 0
			sb.ClipsDescendants = true
			sb.FontFace = common.font.regular
			sb.Text = slot and (slot.name or 'Cam Cue') or '+'
			sb.TextColor3 = slot and common.color.white or common.color.textMuted
			sb.TextSize = slot and 14 or 26
			sb.TextWrapped = true
			sb.ZIndex = 13
			sb.Parent = slotScroll
			makeCorner(sb, 15)
			local st = makeStroke(sb, common.color.strokeDim, 1.5, 0.3)
			local bar = nil
			if slot then
				bar = Instance.new('Frame')
				bar.AnchorPoint = Vector2.new(0.5, 1)
				bar.Position = UDim2.new(0.5, 0, 1, -7)
				bar.Size = UDim2.new(0.64, 0, 0, 4)
				bar.BackgroundColor3 = common.color.tileHover
				bar.BorderSizePixel = 0
				bar.ZIndex = 14
				bar.Parent = sb
				makeCorner(bar, 999)
			end
			slotBtns[sk] = {btn = sb, stroke = st, bar = bar}

			sb.MouseButton1Click:Connect(function()
				if slot then
					if camsEng then
						camsEng.setWatching(true)
						camsEng.triggerCue(`{winId}:{sk}`, slot, true)
					end
				else
					openCamCueEditor(sk, nil)
				end
			end)
			if slot then
				sb.MouseButton2Click:Connect(function()
					ctx.modalHost:openMenu(slot.name or 'cam cue', 'what would you like to do?', {
						{label = 'edit', onClick = function() openCamCueEditor(sk, slot) end},
						{label = 'keybind', onClick = function()
							keybinds.openBindModal(ctx.modalHost, {action = 'cams', target = `{winId}:{sk}`, targetLabel = slot.name, category = 'cams', verb = 'cut'})
						end},
						{label = 'delete', danger = true, onClick = function()
							shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = nil})
						end},
					})
				end)
			end
		end

		local rightPane = Instance.new('Frame')
		rightPane.Position = UDim2.fromOffset(rightX, pad)
		rightPane.Size = UDim2.fromOffset(rightW, innerH)
		rightPane.BackgroundColor3 = common.color.black
		rightPane.BorderSizePixel = 0
		rightPane.ClipsDescendants = true
		rightPane.ZIndex = 12
		rightPane.Parent = frame
		makeCorner(rightPane, 14)
		makeStroke(rightPane, common.color.stroke, 1.5, 0.25)

		local contextAction = game:GetService('ContextActionService')
		local replicatedStorage = game:GetService('ReplicatedStorage')
		local moveLockAction = 'BlurCam3DMoveLock_' .. tostring(winId)
		local moveLocked = false

		local function setCam3DMoveLock(locked)
			if locked and not moveLocked then
				moveLocked = true
				contextAction:BindActionAtPriority(
					moveLockAction,
					function() return Enum.ContextActionResult.Sink end,
					false,
					3000,
					Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D,
					Enum.KeyCode.Q, Enum.KeyCode.E, Enum.KeyCode.Space,
					Enum.KeyCode.Up, Enum.KeyCode.Down, Enum.KeyCode.Left, Enum.KeyCode.Right
				)
			elseif not locked and moveLocked then
				moveLocked = false
				pcall(function() contextAction:UnbindAction(moveLockAction) end)
			end
		end

		local viewMode = '2D'
		local syncPlayerView = false

		local modeToggleBtn = Instance.new('TextButton')
		modeToggleBtn.AnchorPoint = Vector2.new(1, 0)
		modeToggleBtn.Position = UDim2.new(1, -10, 0, 10)
		modeToggleBtn.Size = UDim2.fromOffset(82, 28)
		modeToggleBtn.BackgroundColor3 = common.color.tile
		modeToggleBtn.AutoButtonColor = false
		modeToggleBtn.FontFace = common.font.bold
		modeToggleBtn.Text = '2D -> 3D'
		modeToggleBtn.TextColor3 = common.color.white
		modeToggleBtn.TextSize = 12
		modeToggleBtn.ZIndex = 18
		modeToggleBtn.Parent = rightPane
		makeCorner(modeToggleBtn, 8)
		makeStroke(modeToggleBtn, common.color.white, 1.2, 0.2)

		local syncViewBtn = Instance.new('TextButton')
		syncViewBtn.AnchorPoint = Vector2.new(1, 0)
		syncViewBtn.Position = UDim2.new(1, -98, 0, 10)
		syncViewBtn.Size = UDim2.fromOffset(108, 28)
		syncViewBtn.BackgroundColor3 = common.color.tile
		syncViewBtn.AutoButtonColor = false
		syncViewBtn.FontFace = common.font.bold
		syncViewBtn.Text = 'Sync View: OFF'
		syncViewBtn.TextColor3 = common.color.textDim
		syncViewBtn.TextSize = 11
		syncViewBtn.Visible = false
		syncViewBtn.ZIndex = 18
		syncViewBtn.Parent = rightPane
		makeCorner(syncViewBtn, 8)
		makeStroke(syncViewBtn, common.color.stroke, 1.2, 0.25)

		local flyHintLbl = Instance.new('TextLabel')
		flyHintLbl.Position = UDim2.fromOffset(10, 10)
		flyHintLbl.Size = UDim2.fromOffset(260, 22)
		flyHintLbl.BackgroundColor3 = common.color.bar
		flyHintLbl.BackgroundTransparency = 0.25
		flyHintLbl.FontFace = common.font.mono
		flyHintLbl.Text = '3D Fly: WASD/QE + Right-Drag (Locked)'
		flyHintLbl.TextColor3 = common.color.textSoft
		flyHintLbl.TextSize = 11
		flyHintLbl.Visible = false
		flyHintLbl.ZIndex = 18
		flyHintLbl.Parent = rightPane
		makeCorner(flyHintLbl, 6)

		local map2D = Instance.new('Frame')
		map2D.Size = UDim2.fromScale(1, 1)
		map2D.BackgroundTransparency = 1
		map2D.ZIndex = 13
		map2D.Parent = rightPane

		local vp3D = Instance.new('ViewportFrame')
		vp3D.Size = UDim2.fromScale(1, 1)
		vp3D.BackgroundColor3 = Color3.fromRGB(14, 17, 24)
		vp3D.Ambient = Color3.fromRGB(165, 175, 195)
		vp3D.LightColor = Color3.fromRGB(255, 255, 255)
		vp3D.LightDirection = Vector3.new(-1, -1.5, -1)
		vp3D.Visible = false
		vp3D.ZIndex = 13
		vp3D.Parent = rightPane

		local vpWorld = Instance.new('WorldModel')
		vpWorld.Parent = vp3D

		local vpCam = Instance.new('Camera')
		vpCam.FieldOfView = 68
		local flyPos = Vector3.new(76, 94, -335)
		local flyYaw = 0
		local flyPitch = -0.22
		local flySpeed = 65
		local flyOrbiting = false
		local flyLastMouse = nil
		local flyStopTrack = nil

		local mapSnap = replicatedStorage:FindFirstChild('BlurMapSnapshot')
		if mapSnap then
			local okClone, snapClone = pcall(function() return mapSnap:Clone() end)
			if okClone and snapClone then
				snapClone.Parent = vpWorld
			end
		else
			local vpStage = Instance.new('Part')
			vpStage.Size = Vector3.new(60, 2, 26)
			vpStage.Position = Vector3.new(76, 66, -265)
			vpStage.Color = Color3.fromRGB(48, 54, 68)
			vpStage.Material = Enum.Material.SmoothPlastic
			vpStage.Anchored = true
			vpStage.Parent = vpWorld
		end

		local initCamList = camsEng and camsEng.getCameraList() or {}
		if #initCamList > 0 then
			local sum = Vector3.zero
			for _, c in ipairs(initCamList) do
				local p = c.part and c.part.Position or c.cf.Position
				sum += p
				local mk = Instance.new('Part')
				mk.Name = 'CamMarker_' .. c.shortName
				mk.Size = Vector3.new(2.6, 1.8, 3.2)
				mk.Color = Color3.fromRGB(95, 185, 255)
				mk.Material = Enum.Material.Neon
				mk.Anchored = true
				mk.CFrame = c.part and c.part.CFrame or c.cf
				mk.Parent = vpWorld
			end
			local center = sum / #initCamList
			flyPos = center + Vector3.new(0, 22, -45)
			local look = (center - flyPos).Unit
			flyYaw = math.atan2(-look.X, -look.Z)
			flyPitch = math.asin(math.clamp(look.Y, -0.95, 0.95))
		end

		vpCam.CFrame = CFrame.new(flyPos) * CFrame.Angles(0, flyYaw, 0) * CFrame.Angles(flyPitch, 0, 0)
		vpCam.Parent = vp3D
		vp3D.CurrentCamera = vpCam

		vp3D.InputBegan:Connect(function(inp)
			if viewMode ~= '3D' or syncPlayerView then return end
			if inp.UserInputType == Enum.UserInputType.MouseButton2 then
				flyOrbiting = true
				flyLastMouse = Vector2.new(inp.Position.X, inp.Position.Y)
				if flyStopTrack then flyStopTrack() end
				flyStopTrack = common.startDragTracking(vp3D, function(x, y)
					if not flyOrbiting then return end
					local d = Vector2.new(x - flyLastMouse.X, y - flyLastMouse.Y)
					flyLastMouse = Vector2.new(x, y)
					flyYaw -= d.X * 0.0055
					flyPitch = math.clamp(flyPitch - d.Y * 0.0055, -1.45, 1.45)
				end)
			end
		end)
		track(userInput.InputEnded:Connect(function(inp)
			if flyOrbiting and inp.UserInputType == Enum.UserInputType.MouseButton2 then
				flyOrbiting = false
				if flyStopTrack then flyStopTrack(); flyStopTrack = nil end
			end
		end))
		track(userInput.InputChanged:Connect(function(inp)
			if viewMode == '3D' and not syncPlayerView and inp.UserInputType == Enum.UserInputType.MouseWheel then
				flyPos += vpCam.CFrame.LookVector * (inp.Position.Z * 8)
			end
		end))
		track(runService.RenderStepped:Connect(function(dt)
			if not vp3D.Parent or viewMode ~= '3D' then return end
			if syncPlayerView then
				local liveCam = workspace.CurrentCamera
				if liveCam then
					vpCam.CFrame = liveCam.CFrame
					vpCam.FieldOfView = liveCam.FieldOfView
				end
				return
			end
			local cf = CFrame.new(flyPos) * CFrame.Angles(0, flyYaw, 0) * CFrame.Angles(flyPitch, 0, 0)
			local mv = Vector3.zero
			if not userInput:GetFocusedTextBox() then
				if userInput:IsKeyDown(Enum.KeyCode.W) then mv += cf.LookVector end
				if userInput:IsKeyDown(Enum.KeyCode.S) then mv -= cf.LookVector end
				if userInput:IsKeyDown(Enum.KeyCode.D) then mv += cf.RightVector end
				if userInput:IsKeyDown(Enum.KeyCode.A) then mv -= cf.RightVector end
				if userInput:IsKeyDown(Enum.KeyCode.E) then mv += Vector3.yAxis end
				if userInput:IsKeyDown(Enum.KeyCode.Q) then mv -= Vector3.yAxis end
			end
			if mv.Magnitude > 0 then
				flyPos += mv.Unit * flySpeed * dt
			end
			vpCam.CFrame = CFrame.new(flyPos) * CFrame.Angles(0, flyYaw, 0) * CFrame.Angles(flyPitch, 0, 0)
		end))
		table.insert(conns, function()
			setCam3DMoveLock(false)
			if flyStopTrack then flyStopTrack(); flyStopTrack = nil end
		end)

		local function rebuild2DMap()
			map2D:ClearAllChildren()
			local stageBox = Instance.new('Frame')
			stageBox.AnchorPoint = Vector2.new(0.5, 0.5)
			stageBox.Position = UDim2.fromScale(0.5, 0.34)
			stageBox.Size = UDim2.fromScale(0.52, 0.16)
			stageBox.BackgroundColor3 = common.color.tile
			stageBox.BorderSizePixel = 0
			stageBox.ZIndex = 14
			stageBox.Parent = map2D
			makeCorner(stageBox, 8)
			makeStroke(stageBox, common.color.stroke, 1.5, 0.2)
			local sLbl = Instance.new('TextLabel')
			sLbl.Size = UDim2.fromScale(1, 1); sLbl.BackgroundTransparency = 1; sLbl.FontFace = common.font.bold
			sLbl.Text = 'STAGE'; sLbl.TextColor3 = common.color.textSoft; sLbl.TextSize = 16; sLbl.ZIndex = 15; sLbl.Parent = stageBox

			local camList = camsEng and camsEng.getCameraList() or {}
			if #camList == 0 then return end
			local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
			for _, c in ipairs(camList) do
				local p = c.part and c.part.Position or c.cf.Position
				minX = math.min(minX, p.X); maxX = math.max(maxX, p.X)
				minZ = math.min(minZ, p.Z); maxZ = math.max(maxZ, p.Z)
			end
			local spanX = math.max(40, maxX - minX)
			local spanZ = math.max(40, maxZ - minZ)
			local curCue = camsEng and camsEng.getState().cue or nil

			for _, c in ipairs(camList) do
				local p = c.part and c.part.Position or c.cf.Position
				local ux = 0.14 + ((p.X - minX) / spanX) * 0.72
				local uz = 0.46 + (1 - ((p.Z - minZ) / spanZ)) * 0.38
				local isAct = curCue and (curCue.fromCam == c.name or curCue.toCam == c.name)

				local dot = Instance.new('TextButton')
				dot.AnchorPoint = Vector2.new(0.5, 0.5)
				dot.Position = UDim2.fromScale(ux, uz)
				dot.Size = UDim2.fromOffset(isAct and 18 or 14, isAct and 18 or 14)
				dot.BackgroundColor3 = isAct and common.color.white or accent
				dot.Text = ''
				dot.AutoButtonColor = false
				dot.ZIndex = 16
				dot.Parent = map2D
				makeCorner(dot, 999)
				makeStroke(dot, common.color.black, 1.5, 0)

				local dl = Instance.new('TextLabel')
				dl.AnchorPoint = Vector2.new(0.5, 0)
				dl.Position = UDim2.new(0.5, 0, 1, 2)
				dl.Size = UDim2.fromOffset(96, 16)
				dl.BackgroundTransparency = 1
				dl.FontFace = common.font.mono
				dl.Text = c.shortName
				dl.TextColor3 = isAct and common.color.white or common.color.textDim
				dl.TextSize = 10
				dl.ZIndex = 16
				dl.Parent = dot

				dot.MouseButton1Click:Connect(function()
					if camsEng then
						camsEng.setWatching(true)
						camsEng.triggerCue('quick_' .. c.name, {name = c.shortName, fromCam = c.name, toCam = c.name, ease = 'cut', fov = 70, targetMode = 'stage'}, true)
					end
				end)
			end
		end

		local hud = Instance.new('Frame')
		hud.AnchorPoint = Vector2.new(1, 1)
		hud.Position = UDim2.new(1, -10, 1, -10)
		hud.Size = UDim2.fromOffset(math.min(244, rightW - 20), 168)
		hud.BackgroundColor3 = common.color.bar
		hud.BackgroundTransparency = 0.08
		hud.BorderSizePixel = 0
		hud.ZIndex = 18
		hud.Parent = rightPane
		makeCorner(hud, 12)
		makeStroke(hud, common.color.stroke, 1.5, 0.2)

		local function hudBtn(px, py, pw, ph, txt)
			local b = Instance.new('TextButton')
			b.Position = UDim2.fromOffset(px, py)
			b.Size = UDim2.fromOffset(pw, ph)
			b.BackgroundColor3 = common.color.tile
			b.AutoButtonColor = false
			b.FontFace = common.font.semiBold
			b.Text = txt
			b.TextColor3 = common.color.white
			b.TextSize = 11
			b.ZIndex = 19
			b.Parent = hud
			makeCorner(b, 7)
			makeStroke(b, common.color.stroke, 1, 0.35)
			return b
		end

		local hw = math.floor((hud.Size.X.Offset - 18) / 2)
		local watchBtn = hudBtn(6, 6, hw, 26, 'Watch Cam')
		local shakeBtn = hudBtn(12 + hw, 6, hw, 26, 'Shake: OFF')
		local beatBtn = hudBtn(6, 38, hw, 26, 'Beat FOV')
		local dofBtn = hudBtn(12 + hw, 38, hw, 26, 'DOF: OFF')
		local barsBtn = hudBtn(6, 70, hw, 26, 'Bars: OFF')
		local autoFovBtn = hudBtn(12 + hw, 70, hw, 26, 'AutoFOV: OFF')
		local fadeBtn = hudBtn(6, 102, hw, 26, 'Fade: None')
		local blkBtn = hudBtn(12 + hw, 102, hw, 26, 'Blackout')
		local tgtBtn = hudBtn(6, 134, hw, 26, 'Target: Stage')
		local presetsBtn = hudBtn(12 + hw, 134, hw, 26, 'Presets')

		local function refreshCamUI()
			local st = camsEng and camsEng.getState() or {}
			watchBtn.Text = st.watching and 'Exit Watch' or 'Watch Cam'
			watchBtn.BackgroundColor3 = st.watching and common.color.red or common.color.white
			watchBtn.TextColor3 = st.watching and common.color.white or common.color.black
			shakeBtn.Text = st.shake and 'Shake: ON' or 'Shake: OFF'
			shakeBtn.BackgroundColor3 = st.shake and common.color.tileHover or common.color.tile
			beatBtn.Text = st.beatFov and 'Beat FOV: ON' or 'Beat FOV'
			beatBtn.BackgroundColor3 = st.beatFov and common.color.tileHover or common.color.tile
			dofBtn.Text = st.dof and 'DOF: ON' or 'DOF: OFF'
			dofBtn.BackgroundColor3 = st.dof and common.color.tileHover or common.color.tile
			barsBtn.Text = st.bars and 'Bars: ON' or 'Bars: OFF'
			barsBtn.BackgroundColor3 = st.bars and common.color.tileHover or common.color.tile
			autoFovBtn.Text = st.autoFov and 'AutoFOV: ON' or 'AutoFOV: OFF'
			autoFovBtn.BackgroundColor3 = st.autoFov and common.color.tileHover or common.color.tile
			fadeBtn.Text = 'Fade: ' .. tostring(st.transition or 'None')
			blkBtn.Text = st.blackout and 'Blackout: ON' or 'Blackout'
			blkBtn.BackgroundColor3 = st.blackout and common.color.red or common.color.tile
			tgtBtn.Text = 'Target: ' .. tostring(st.targetMode or 'stage')

			for sk, info in pairs(slotBtns) do
				local on = (st.cueKey == `{winId}:{sk}`)
				info.stroke.Color = on and common.color.white or common.color.strokeDim
				info.stroke.Transparency = on and 0 or 0.3
				if info.bar then
					info.bar.BackgroundColor3 = on and accent or common.color.tileHover
				end
			end
			rebuild2DMap()
		end

		local function update3DModeControls()
			local in3D = (viewMode == '3D')
			map2D.Visible = not in3D
			vp3D.Visible = in3D
			syncViewBtn.Visible = in3D
			flyHintLbl.Visible = in3D
			modeToggleBtn.Text = in3D and '3D -> 2D' or '2D -> 3D'
			syncViewBtn.Text = syncPlayerView and 'Sync View: ON' or 'Sync View: OFF'
			syncViewBtn.BackgroundColor3 = syncPlayerView and common.color.white or common.color.tile
			syncViewBtn.TextColor3 = syncPlayerView and common.color.black or common.color.textDim
			flyHintLbl.Text = syncPlayerView and 'Live Mirror: Showing Your Camera' or '3D Fly: WASD/QE + Right-Drag (Locked)'
			setCam3DMoveLock(in3D and not syncPlayerView)
		end

		modeToggleBtn.MouseButton1Click:Connect(function()
			viewMode = (viewMode == '2D') and '3D' or '2D'
			update3DModeControls()
		end)
		syncViewBtn.MouseButton1Click:Connect(function()
			syncPlayerView = not syncPlayerView
			update3DModeControls()
		end)
		watchBtn.MouseButton1Click:Connect(function()
			if camsEng then camsEng.setWatching(not camsEng.getState().watching) end
		end)
		shakeBtn.MouseButton1Click:Connect(function()
			if camsEng then camsEng.applyPatch({shake = not camsEng.getState().shake}, true) end
		end)
		beatBtn.MouseButton1Click:Connect(function()
			if camsEng then camsEng.applyPatch({beatFov = not camsEng.getState().beatFov}, true) end
		end)
		dofBtn.MouseButton1Click:Connect(function()
			if camsEng then camsEng.applyPatch({dof = not camsEng.getState().dof}, true) end
		end)
		barsBtn.MouseButton1Click:Connect(function()
			if camsEng then camsEng.applyPatch({bars = not camsEng.getState().bars}, true) end
		end)
		autoFovBtn.MouseButton1Click:Connect(function()
			if camsEng then camsEng.applyPatch({autoFov = not camsEng.getState().autoFov}, true) end
		end)
		fadeBtn.MouseButton1Click:Connect(function()
			if not camsEng then return end
			local order = {'None', 'Black', 'White'}
			local cur = camsEng.getState().transition or 'None'
			local idx = (table.find(order, cur) or 1) % #order + 1
			camsEng.applyPatch({transition = order[idx]}, true)
		end)
		blkBtn.MouseButton1Click:Connect(function()
			if camsEng then camsEng.applyPatch({blackout = not camsEng.getState().blackout}, true) end
		end)
		presetsBtn.MouseButton1Click:Connect(function()
			if not camsEng or not camsEng.PRESETS then return end
			local pNames, byName = {}, {}
			for _, pr in ipairs(camsEng.PRESETS) do table.insert(pNames, pr.name); byName[pr.name] = pr end
			ctx.modalHost:openGridPicker({
				title = 'instant cam presets', items = pNames, cols = 2, fillRows = 4, confirm = true,
				onSelect = function(pn)
					local pr = byName[pn]
					if pr then
						local list = camsEng.getCameraList()
						local c1 = list[1] and list[1].name or '1'
						local c2 = (list[2] and pr.duration > 0 and pr.orbitRadius == 0) and list[2].name or c1
						local cue = common.deepCopy(pr)
						cue.fromCam = c1
						cue.toCam = c2
						camsEng.setWatching(true)
						camsEng.triggerCue('preset_' .. pr.id, cue, true)
					end
					ctx.modalHost:closeTop(true)
				end,
			})
		end)
		tgtBtn.MouseButton1Click:Connect(function()
			if not camsEng then return end
			local order = {'none', 'stage', 'focus', 'player'}
			local cur = camsEng.getState().targetMode or 'stage'
			local idx = (table.find(order, cur) or 1) % #order + 1
			camsEng.applyPatch({targetMode = order[idx]}, true)
		end)
		track(shared.on('camStateChanged', refreshCamUI))
		refreshCamUI()

	elseif win.kind == 'audio' then
		win.slots = win.slots or {}
		local audioEng = shared.audioEngine
		local pad = 6
		local W = frame.Size.X.Offset
		local H = frame.Size.Y.Offset
		local topBarH = 28
		local transportH = 44
		local gridCols = math.max(2, win.w or 6)
		local gridRows = math.max(2, win.h or 4)
		local gridTileW = math.floor((W - pad * 2 - (gridCols - 1) * pad) / gridCols)
		local gridTileH = math.floor((H - pad * 2 - (gridRows - 1) * pad) / gridRows)
		local presetH = math.clamp(math.min(gridTileW, gridTileH), 52, 86)
		local consoleY = pad + topBarH + 4
		local consoleH = math.max(130, H - consoleY - transportH - presetH - pad * 3)

		local topInfo = Instance.new('Frame')
		topInfo.Position = UDim2.fromOffset(pad, pad)
		topInfo.Size = UDim2.fromOffset(W - pad * 2, topBarH)
		topInfo.BackgroundColor3 = common.color.tile
		topInfo.BorderSizePixel = 0
		topInfo.ZIndex = 12
		topInfo.Parent = frame
		makeCorner(topInfo, 8)
		makeStroke(topInfo, common.color.stroke, 1, 0.3)

		local targetLbl = Instance.new('TextLabel')
		targetLbl.Position = UDim2.fromOffset(10, 0)
		targetLbl.Size = UDim2.new(0.42, -10, 1, 0)
		targetLbl.BackgroundTransparency = 1
		targetLbl.FontFace = common.font.bold
		targetLbl.Text = 'Master (All Speakers)'
		targetLbl.TextColor3 = common.color.white
		targetLbl.TextSize = 12
		targetLbl.TextXAlignment = Enum.TextXAlignment.Left
		targetLbl.TextTruncate = Enum.TextTruncate.AtEnd
		targetLbl.ZIndex = 13
		targetLbl.Parent = topInfo

		local songLbl = Instance.new('TextLabel')
		songLbl.Position = UDim2.new(0.42, 0, 0, 0)
		songLbl.Size = UDim2.new(0.58, -148, 1, 0)
		songLbl.BackgroundTransparency = 1
		songLbl.FontFace = common.font.mono
		songLbl.Text = 'Song 1'
		songLbl.TextColor3 = common.color.textDim
		songLbl.TextSize = 11
		songLbl.TextXAlignment = Enum.TextXAlignment.Right
		songLbl.TextTruncate = Enum.TextTruncate.AtEnd
		songLbl.ZIndex = 13
		songLbl.Parent = topInfo

		local pitchBtn = Instance.new('TextButton')
		pitchBtn.AnchorPoint = Vector2.new(1, 0.5)
		pitchBtn.Position = UDim2.new(1, -72, 0.5, 0)
		pitchBtn.Size = UDim2.fromOffset(70, 20)
		pitchBtn.BackgroundColor3 = common.color.bar
		pitchBtn.AutoButtonColor = false
		pitchBtn.FontFace = common.font.semiBold
		pitchBtn.Text = '1.0x 0st'
		pitchBtn.TextColor3 = common.color.textSoft
		pitchBtn.TextSize = 10
		pitchBtn.ZIndex = 13
		pitchBtn.Parent = topInfo
		makeCorner(pitchBtn, 6)
		makeStroke(pitchBtn, common.color.stroke, 1, 0.3)
		pitchBtn.MouseButton1Click:Connect(function()
			if not audioEng then return end
			local stNow = audioEng.getState()
			local curSpd = tonumber(stNow.speed) or 1.0
			local curSemi = math.round(12 * math.log(math.clamp(tonumber(stNow.pitch) or 1.0, 0.5, 2.0)) / math.log(2))
			ctx.modalHost:openMenu('song speed & pitch', string.format('speed %.2fx | pitch %+d st', curSpd, curSemi), {
				{label = 'adjust speed (tempo + pitch)', onClick = function()
					ctx.modalHost:openSlider({
						title = 'playback speed', min = 0.25, max = 2.50, initial = curSpd,
						format = function(v) return string.format('%.2fx', v) end,
						onAccept = function(v) audioEng.setSpeedPitch(v, nil, true) end,
					})
				end},
				{label = 'adjust pitch (keep tempo)', onClick = function()
					ctx.modalHost:openSlider({
						title = 'pitch shift (semitones)', min = -12, max = 12, initial = curSemi, integer = true,
						format = function(v) local s = math.round(v or 0); return string.format('%+d st', s) end,
						onAccept = function(v) audioEng.setSpeedPitch(nil, 2 ^ (math.round(v or 0) / 12), true) end,
					})
				end},
				{label = '0.80x speed (bypassed 1.25x fix)', onClick = function() audioEng.setSpeedPitch(0.80, 1.0, true) end},
				{label = 'reset 1.00x / 0 st', onClick = function() audioEng.setSpeedPitch(1.0, 1.0, true) end},
			})
		end)

		local resetBtn = Instance.new('TextButton')
		resetBtn.AnchorPoint = Vector2.new(1, 0.5)
		resetBtn.Position = UDim2.new(1, -5, 0.5, 0)
		resetBtn.Size = UDim2.fromOffset(62, 20)
		resetBtn.BackgroundColor3 = common.color.bar
		resetBtn.AutoButtonColor = false
		resetBtn.FontFace = common.font.semiBold
		resetBtn.Text = 'Flat EQ'
		resetBtn.TextColor3 = common.color.textSoft
		resetBtn.TextSize = 10
		resetBtn.ZIndex = 13
		resetBtn.Parent = topInfo
		makeCorner(resetBtn, 6)
		makeStroke(resetBtn, common.color.stroke, 1, 0.3)
		resetBtn.MouseButton1Click:Connect(function()
			if audioEng then
				audioEng.setAllBands({0, 0, 0, 0, 0, 0, 0, 0}, true)
			end
		end)

		local desk = Instance.new('Frame')
		desk.Position = UDim2.fromOffset(pad, consoleY)
		desk.Size = UDim2.fromOffset(W - pad * 2, consoleH)
		desk.BackgroundColor3 = common.color.tile
		desk.BorderSizePixel = 0
		desk.ClipsDescendants = true
		desk.ZIndex = 12
		desk.Parent = frame
		makeCorner(desk, 12)
		makeStroke(desk, common.color.stroke, 1.2, 0.3)

		local vuAreaH = math.floor(consoleH * 0.44)
		local faderAreaY = vuAreaH + 8
		local faderAreaH = consoleH - faderAreaY - 22

		local midLine = Instance.new('Frame')
		midLine.Position = UDim2.fromOffset(14, vuAreaH + 3)
		midLine.Size = UDim2.new(1, -28, 0, 1)
		midLine.BackgroundColor3 = Color3.fromRGB(52, 56, 66)
		midLine.BackgroundTransparency = 0.45
		midLine.BorderSizePixel = 0
		midLine.ZIndex = 13
		midLine.Parent = desk

		local NUM_SEGS = 14
		local bandDefs = (audioEng and audioEng.EQ_BANDS) or {
			{label = '63Hz'}, {label = '160Hz'}, {label = '400Hz'}, {label = '1kHz'},
			{label = '2.5k'}, {label = '6.3k'}, {label = '12kHz'}, {label = '16kHz'},
		}
		local totalCh = #bandDefs + 1
		local deskInnerW = (W - pad * 2) - 20
		local masterGap = 12
		local colW = math.floor((deskInnerW - masterGap) / totalCh)

		local vuColumns = {}
		local faderRefs = {}

		local function buildChannelStrip(chIdx, xPos, labelTxt, minV, maxV, fmtFn, onLive, onRelease)
			local col = Instance.new('Frame')
			col.Position = UDim2.fromOffset(xPos, 4)
			col.Size = UDim2.fromOffset(colW, consoleH - 8)
			col.BackgroundTransparency = 1
			col.ZIndex = 13
			col.Parent = desk

			local vuH = math.max(36, vuAreaH - 10)
			local vuW = math.clamp(math.floor(colW * 0.34), 10, 22)
			local vuBox = Instance.new('Frame')
			vuBox.AnchorPoint = Vector2.new(0.5, 0)
			vuBox.Position = UDim2.new(0.54, 0, 0, 2)
			vuBox.Size = UDim2.fromOffset(vuW, vuH)
			vuBox.BackgroundColor3 = common.color.bar
			vuBox.BorderSizePixel = 0
			vuBox.ZIndex = 14
			vuBox.Parent = col
			makeCorner(vuBox, 3)

			if chIdx == 1 or chIdx == totalCh then
				local ticks = {'+10', '0', '-10'}
				for ti, tTxt in ipairs(ticks) do
					local tl = Instance.new('TextLabel')
					tl.Position = UDim2.new(0, 0, (ti - 1) * 0.45, 0)
					tl.Size = UDim2.fromOffset(22, 12)
					tl.BackgroundTransparency = 1
					tl.FontFace = common.font.mono
					tl.Text = tTxt
					tl.TextColor3 = Color3.fromRGB(110, 116, 128)
					tl.TextSize = 8
					tl.TextXAlignment = Enum.TextXAlignment.Right
					tl.ZIndex = 14
					tl.Parent = col
				end
			end

			local segs = table.create(NUM_SEGS)
			local segGap = 2
			local segH = math.max(2, math.floor((vuH - (NUM_SEGS + 1) * segGap) / NUM_SEGS))
			for s = 1, NUM_SEGS do
				local seg = Instance.new('Frame')
				seg.Position = UDim2.fromOffset(2, vuH - s * (segH + segGap))
				seg.Size = UDim2.new(1, -4, 0, segH)
				seg.BorderSizePixel = 0
				seg.ZIndex = 15
				seg.Parent = vuBox
				local litCol = (s >= NUM_SEGS - 1) and Color3.fromRGB(235, 40, 40)
					or ((s >= NUM_SEGS - 3) and Color3.fromRGB(235, 205, 40) or Color3.fromRGB(25, 225, 45))
				local dimCol = (s >= NUM_SEGS - 1) and Color3.fromRGB(36, 14, 14)
					or ((s >= NUM_SEGS - 3) and Color3.fromRGB(34, 30, 12) or Color3.fromRGB(14, 28, 16))
				seg.BackgroundColor3 = dimCol
				segs[s] = {frame = seg, lit = litCol, dim = dimCol}
			end
			vuColumns[chIdx] = segs

			local fTop = vuAreaH + 10
			local fH = math.max(54, faderAreaH - 12)
			local hitBtn = Instance.new('TextButton')
			hitBtn.Position = UDim2.fromOffset(2, fTop)
			hitBtn.Size = UDim2.fromOffset(colW - 4, fH)
			hitBtn.BackgroundTransparency = 1
			hitBtn.AutoButtonColor = false
			hitBtn.Text = ''
			hitBtn.ZIndex = 15
			hitBtn.Parent = col

			local rail = Instance.new('Frame')
			rail.AnchorPoint = Vector2.new(0.5, 0)
			rail.Position = UDim2.new(0.54, 0, 0, 6)
			rail.Size = UDim2.new(0, 3, 1, -12)
			rail.BackgroundColor3 = Color3.fromRGB(92, 96, 108)
			rail.BorderSizePixel = 0
			rail.ZIndex = 15
			rail.Parent = hitBtn
			makeCorner(rail, 999)

			local zTick = Instance.new('Frame')
			zTick.AnchorPoint = Vector2.new(0.5, 0.5)
			zTick.Position = UDim2.fromScale(0.5, 0.5)
			zTick.Size = UDim2.fromOffset(12, 1)
			zTick.BackgroundColor3 = Color3.fromRGB(120, 125, 138)
			zTick.BackgroundTransparency = 0.45
			zTick.BorderSizePixel = 0
			zTick.ZIndex = 15
			zTick.Parent = rail

			local thumb = Instance.new('Frame')
			thumb.AnchorPoint = Vector2.new(0.5, 0.5)
			thumb.Position = UDim2.fromScale(0.5, 0.5)
			thumb.Size = UDim2.fromOffset(13, 13)
			thumb.BackgroundColor3 = Color3.fromRGB(238, 240, 245)
			thumb.BorderSizePixel = 0
			thumb.ZIndex = 17
			thumb.Parent = rail
			makeCorner(thumb, 999)
			makeStroke(thumb, Color3.fromRGB(20, 22, 26), 1.5, 0.15)

			local chLbl = Instance.new('TextLabel')
			chLbl.AnchorPoint = Vector2.new(0.5, 1)
			chLbl.Position = UDim2.new(0.54, 0, 1, -11)
			chLbl.Size = UDim2.fromOffset(colW, 12)
			chLbl.BackgroundTransparency = 1
			chLbl.FontFace = common.font.bold
			chLbl.Text = labelTxt
			chLbl.TextColor3 = (chIdx == totalCh) and common.color.white or common.color.textSoft
			chLbl.TextSize = 10
			chLbl.ZIndex = 14
			chLbl.Parent = col

			local valLbl = Instance.new('TextLabel')
			valLbl.AnchorPoint = Vector2.new(0.5, 1)
			valLbl.Position = UDim2.new(0.54, 0, 1, 1)
			valLbl.Size = UDim2.fromOffset(colW, 11)
			valLbl.BackgroundTransparency = 1
			valLbl.FontFace = common.font.mono
			valLbl.Text = '0dB'
			valLbl.TextColor3 = common.color.textMuted
			valLbl.TextSize = 9
			valLbl.ZIndex = 14
			valLbl.Parent = col

			local curVal = (minV + maxV) * 0.5
			local function setVisual(v)
				curVal = math.clamp(v, minV, maxV)
				local a = (curVal - minV) / math.max(0.001, maxV - minV)
				thumb.Position = UDim2.fromScale(0.5, 1 - a)
				valLbl.Text = fmtFn(curVal)
			end

			local dragging = false
			local stopTrack = nil
			local function applyFromY(sy)
				local a = 1 - math.clamp((sy - rail.AbsolutePosition.Y) / math.max(1, rail.AbsoluteSize.Y), 0, 1)
				local nv = minV + (maxV - minV) * a
				setVisual(nv)
				onLive(nv)
			end
			hitBtn.InputBegan:Connect(function(inp)
				if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
					dragging = true
					applyFromY(inp.Position.Y)
					if stopTrack then stopTrack() end
					if stopTrack then stopTrack() end
					stopTrack = common.startDragTracking(hitBtn, function(_, sy)
						if dragging then applyFromY(sy) end
					end, function()
						if dragging then
							dragging = false
							if onRelease then onRelease(curVal) end
						end
						stopTrack = nil
					end, Enum.UserInputType.MouseButton1)
				end
			end)

			hitBtn.MouseButton2Click:Connect(function()
				local defV = (chIdx == totalCh) and 100 or 0
				setVisual(defV)
				onLive(defV)
				if onRelease then onRelease(defV) end
			end)
			track(userInput.InputEnded:Connect(function(inp)
				if dragging and (inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch) then
					dragging = false
					if stopTrack then stopTrack(); stopTrack = nil end
					if onRelease then onRelease(curVal) end
				end
			end))
			table.insert(conns, function() if stopTrack then stopTrack(); stopTrack = nil end end)
			faderRefs[chIdx] = {setVisual = setVisual, isDragging = function() return dragging end}
		end

		for i = 1, #bandDefs do
			local xPos = 10 + (i - 1) * colW
			buildChannelStrip(i, xPos, bandDefs[i].label, -12, 12,
				function(v) return `{v >= 0 and '+' or ''}{math.round(v)}dB` end,
				function(v) if audioEng then audioEng.setBand(i, v, false) end end,
				function(v) if audioEng then audioEng.setBand(i, v, true) end end)
		end

		local mDivX = 10 + #bandDefs * colW + 4
		local mDiv = Instance.new('Frame')
		mDiv.Position = UDim2.fromOffset(mDivX, 10)
		mDiv.Size = UDim2.fromOffset(1, consoleH - 20)
		mDiv.BackgroundColor3 = Color3.fromRGB(58, 62, 74)
		mDiv.BackgroundTransparency = 0.35
		mDiv.BorderSizePixel = 0
		mDiv.ZIndex = 13
		mDiv.Parent = desk

		buildChannelStrip(totalCh, mDivX + 8, 'GAIN', 0, 200,
			function(v) return `{math.round(v)}%` end,
			function(v) if audioEng then audioEng.setZoneGain('Master', v / 100, false) end end,
			function(v) if audioEng then audioEng.setZoneGain('Master', v / 100, true) end end)

		local transY = consoleY + consoleH + pad
		local transBar = Instance.new('Frame')
		transBar.Position = UDim2.fromOffset(pad, transY)
		transBar.Size = UDim2.fromOffset(W - pad * 2, transportH)
		transBar.BackgroundColor3 = common.color.tile
		transBar.BorderSizePixel = 0
		transBar.ZIndex = 12
		transBar.Parent = frame
		makeCorner(transBar, 12)
		makeStroke(transBar, common.color.stroke, 1, 0.3)

		local function makeTransBtn(xOff, bw, bh, txt, isPrimary, fn)
			local b = Instance.new('TextButton')
			b.AnchorPoint = Vector2.new(0.5, 0)
			b.Position = UDim2.new(0.5, xOff, 0, 4)
			b.Size = UDim2.fromOffset(bw, bh)
			b.BackgroundColor3 = isPrimary and Color3.fromRGB(238, 240, 246) or Color3.fromRGB(26, 28, 34)
			b.AutoButtonColor = false
			b.FontFace = common.font.bold
			b.Text = txt
			b.TextColor3 = isPrimary and Color3.fromRGB(12, 13, 16) or common.color.white
			b.TextSize = isPrimary and 12 or 11
			b.ZIndex = 14
			b.Parent = transBar
			makeCorner(b, isPrimary and 999 or 6)
			b.MouseButton1Click:Connect(fn)
			return b
		end

		makeTransBtn(-52, 26, 20, '|<', false, function() if audioEng then audioEng.stepSong(-1, true) end end)
		local playBtn = makeTransBtn(-14, 24, 24, '>', true, function() if audioEng then audioEng.togglePause(true) end end)
		makeTransBtn(22, 24, 20, '[]', false, function() if audioEng then audioEng.stopSong(true) end end)
		makeTransBtn(54, 26, 20, '>|', false, function() if audioEng then audioEng.stepSong(1, true) end end)

		local timeCurLbl = Instance.new('TextLabel')
		timeCurLbl.Position = UDim2.fromOffset(12, 26)
		timeCurLbl.Size = UDim2.fromOffset(42, 14)
		timeCurLbl.BackgroundTransparency = 1
		timeCurLbl.FontFace = common.font.mono
		timeCurLbl.Text = '0:00'
		timeCurLbl.TextColor3 = common.color.textDim
		timeCurLbl.TextSize = 10
		timeCurLbl.TextXAlignment = Enum.TextXAlignment.Left
		timeCurLbl.ZIndex = 14
		timeCurLbl.Parent = transBar

		local timeLenLbl = Instance.new('TextLabel')
		timeLenLbl.AnchorPoint = Vector2.new(1, 0)
		timeLenLbl.Position = UDim2.new(1, -12, 0, 26)
		timeLenLbl.Size = UDim2.fromOffset(42, 14)
		timeLenLbl.BackgroundTransparency = 1
		timeLenLbl.FontFace = common.font.mono
		timeLenLbl.Text = '0:00'
		timeLenLbl.TextColor3 = common.color.textDim
		timeLenLbl.TextSize = 10
		timeLenLbl.TextXAlignment = Enum.TextXAlignment.Right
		timeLenLbl.ZIndex = 14
		timeLenLbl.Parent = transBar

		local scrubHit = Instance.new('TextButton')
		scrubHit.Position = UDim2.fromOffset(58, 26)
		scrubHit.Size = UDim2.new(1, -116, 0, 14)
		scrubHit.BackgroundTransparency = 1
		scrubHit.AutoButtonColor = false
		scrubHit.Text = ''
		scrubHit.ZIndex = 14
		scrubHit.Parent = transBar

		local scrubBg = Instance.new('Frame')
		scrubBg.AnchorPoint = Vector2.new(0, 0.5)
		scrubBg.Position = UDim2.fromScale(0, 0.5)
		scrubBg.Size = UDim2.new(1, 0, 0, 4)
		scrubBg.BackgroundColor3 = Color3.fromRGB(48, 52, 62)
		scrubBg.BorderSizePixel = 0
		scrubBg.ZIndex = 14
		scrubBg.Parent = scrubHit
		makeCorner(scrubBg, 999)

		local scrubFill = Instance.new('Frame')
		scrubFill.Size = UDim2.fromScale(0, 1)
		scrubFill.BackgroundColor3 = Color3.fromRGB(238, 240, 246)
		scrubFill.BorderSizePixel = 0
		scrubFill.ZIndex = 15
		scrubFill.Parent = scrubBg
		makeCorner(scrubFill, 999)

		scrubHit.InputBegan:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
				if audioEng then
					local m = audioEng.getMeters()
					if m.timeLen > 0 then
						local a = math.clamp((inp.Position.X - scrubBg.AbsolutePosition.X) / math.max(1, scrubBg.AbsoluteSize.X), 0, 1)
						audioEng.seekTo(a * m.timeLen, true)
					end
				end
			end
		end)

		local botStrip = Instance.new('Frame')
		botStrip.Position = UDim2.fromOffset(pad, H - presetH - pad)
		botStrip.Size = UDim2.fromOffset(W - pad * 2, presetH)
		botStrip.BackgroundTransparency = 1
		botStrip.BorderSizePixel = 0
		botStrip.ZIndex = 12
		botStrip.Parent = frame

		local aHdr = Instance.new('TextButton')
		aHdr.Position = UDim2.fromOffset(0, 0)
		aHdr.Size = UDim2.fromOffset(gridTileW, presetH)
		aHdr.BackgroundColor3 = common.color.tile
		aHdr.AutoButtonColor = false
		aHdr.BorderSizePixel = 0
		aHdr.ClipsDescendants = true
		aHdr.FontFace = common.font.bold
		aHdr.Text = 'Audio'
		aHdr.TextColor3 = accent
		aHdr.TextSize = 16
		aHdr.ZIndex = 13
		aHdr.Parent = botStrip
		makeCorner(aHdr, 15)
		makeStroke(aHdr, common.color.stroke, 2, 0.12)
		local aHdrTop = Instance.new('Frame')
		aHdrTop.Position = UDim2.fromOffset(10, 6)
		aHdrTop.Size = UDim2.new(1, -20, 0, 4)
		aHdrTop.BackgroundColor3 = accent
		aHdrTop.BorderSizePixel = 0
		aHdrTop.ZIndex = 14
		aHdrTop.Parent = aHdr
		makeCorner(aHdrTop, 999)
		aHdr.MouseButton2Click:Connect(openWindowMenu)

		local activeEqKey = nil
		local eqBars = {}
		local slotCount = math.max(1, gridCols - 1)
		local sw = gridTileW
		for i = 1, slotCount do
			local sk = 'eq' .. tostring(i)
			local sl = win.slots[sk]
			local sb = Instance.new('TextButton')
			sb.Position = UDim2.fromOffset(i * (gridTileW + pad), 0)
			sb.Size = UDim2.fromOffset(sw, presetH)
			sb.BackgroundColor3 = common.color.tile
			sb.AutoButtonColor = false
			sb.BorderSizePixel = 0
			sb.ClipsDescendants = true
			sb.FontFace = common.font.regular
			sb.Text = sl and (sl.name or 'eq') or '+'
			sb.TextColor3 = sl and common.color.white or common.color.textMuted
			sb.TextSize = sl and 14 or 26
			sb.TextWrapped = true
			sb.ZIndex = 13
			sb.Parent = botStrip
			makeCorner(sb, 15)
			makeStroke(sb, common.color.strokeDim, 1.5, 0.3)
			if sl then
				local bBar = Instance.new('Frame')
				bBar.AnchorPoint = Vector2.new(0.5, 1)
				bBar.Position = UDim2.new(0.5, 0, 1, -7)
				bBar.Size = UDim2.new(0.64, 0, 0, 4)
				bBar.BackgroundColor3 = common.color.tileHover
				bBar.BorderSizePixel = 0
				bBar.ZIndex = 14
				bBar.Parent = sb
				makeCorner(bBar, 999)
				eqBars[sk] = bBar
			end

			sb.MouseButton1Click:Connect(function()
				if not audioEng then return end
				if sl then
					activeEqKey = sk
					for k, br in eqBars do
						br.BackgroundColor3 = (k == activeEqKey) and accent or common.color.tileHover
					end
					if type(sl.bands) == 'table' then
						audioEng.setAllBands(sl.bands, true)
					elseif sl.low or sl.mid or sl.high then
						audioEng.setEq(sl.low, sl.mid, sl.high, true)
					end
					if sl.masterGain then audioEng.setZoneGain('Master', sl.masterGain, true) end
				else
					local tgt = audioEng.getTargetSummary()
					ctx.modalHost:openTextInput({
						title = 'save current 8-band eq preset',
						initial = `EQ {i}`,
						onAccept = function(nm)
							shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = {
								name = (#nm > 0) and nm or (`EQ {i}`),
								bands = table.clone(tgt.bands),
								masterGain = tgt.gain,
							}})
						end,
					})
				end
			end)
			if sl then
				sb.MouseButton2Click:Connect(function()
					ctx.modalHost:openMenu(sl.name or 'eq preset', 'what would you like to do?', {
						{label = 'delete', danger = true, onClick = function() shared.commitShowfileOp({op = 'setSlot', winId = winId, slotKey = sk, data = nil}) end},
					})
				end)
			end
		end

		local function fmtClock(sec)
			sec = math.max(0, math.floor(tonumber(sec) or 0))
			return string.format('%d:%02d', math.floor(sec / 60), sec % 60)
		end

		local function refreshAudioLabels()
			if not audioEng then return end
			local st = audioEng.getState()
			local tgt = audioEng.getTargetSummary()
			targetLbl.Text = tgt.label
			targetLbl.TextColor3 = tgt.isGroup and Color3.fromRGB(115, 220, 255) or common.color.white
			songLbl.Text = `{st.songName or 'None'}  ({st.playing and (st.paused and 'Paused' or 'Playing') or 'Stopped'})`
			local semi = math.round(12 * math.log(math.clamp(tonumber(st.pitch) or 1, 0.5, 2.0)) / math.log(2))
			pitchBtn.Text = string.format('%.2fx %+dst', tonumber(st.speed) or 1, semi)
			playBtn.Text = (st.playing and not st.paused) and '||' or '>'
			for i = 1, #bandDefs do
				if faderRefs[i] and not faderRefs[i].isDragging() then
					faderRefs[i].setVisual(tgt.bands[i] or 0)
				end
			end
			if faderRefs[totalCh] and not faderRefs[totalCh].isDragging() then
				faderRefs[totalCh].setVisual((tgt.gain or 1) * 100)
			end
		end
		track(shared.on('audioStateChanged', refreshAudioLabels))
		track(shared.on('selectionsChanged', refreshAudioLabels))
		track(runService.RenderStepped:Connect(function()
			if not audioEng or not frame.Parent then return end
			local m = audioEng.getMeters()
			local bl = m.bandLevels or {}
			for ch = 1, totalCh do
				local lvl = (ch == totalCh) and (m.master or 0) or (bl[ch] or 0)
				local litCount = math.round(math.clamp(lvl, 0, 1) * NUM_SEGS)
				local segs = vuColumns[ch]
				if segs then
					for s = 1, NUM_SEGS do
						segs[s].frame.BackgroundColor3 = (s <= litCount) and segs[s].lit or segs[s].dim
					end
				end
			end
			timeCurLbl.Text = fmtClock(m.timePos)
			timeLenLbl.Text = fmtClock(m.timeLen)
			scrubFill.Size = UDim2.fromScale((m.timeLen > 0) and math.clamp(m.timePos / m.timeLen, 0, 1) or 0, 1)
		end))
		refreshAudioLabels()

	elseif win.kind == 'drones' then
		makeFullHeaderBar()
		local dEng = shared.droneEngine
		local pad = 8
		local W = frame.Size.X.Offset
		local H = frame.Size.Y.Offset

		local topRow = Instance.new('Frame')
		topRow.Position = UDim2.fromOffset(pad, 44)
		topRow.Size = UDim2.fromOffset(W - pad * 2, 36)
		topRow.BackgroundTransparency = 1
		topRow.ZIndex = 12
		topRow.Parent = frame

		local lifeBtns = {
			{lbl = 'Launch Grid', col = Color3.fromRGB(55, 195, 115), fn = function() if dEng then dEng.launchGrid(true) end end},
			{lbl = 'Smart RTH',   col = Color3.fromRGB(95, 175, 255), fn = function() if dEng then dEng.returnHome(true) end end},
			{lbl = 'Pyro Drones', col = Color3.fromRGB(255, 175, 65), fn = function() if dEng then dEng.setPyro(not dEng.getState().pyroEnabled, true) end end},
			{lbl = 'EMERG CUT',   col = Color3.fromRGB(235, 65, 65),  fn = function() if dEng then dEng.emergencyCut(true) end end},
		}
		local lw = math.floor(((W - pad * 2) - 18) / 4)
		for i, lb in ipairs(lifeBtns) do
			local b = Instance.new('TextButton')
			b.Position = UDim2.fromOffset((i - 1) * (lw + 6), 0)
			b.Size = UDim2.fromOffset(lw, 34)
			b.BackgroundColor3 = common.color.tile
			b.AutoButtonColor = false
			b.FontFace = common.font.bold
			b.Text = lb.lbl
			b.TextColor3 = lb.col
			b.TextSize = 12
			b.ZIndex = 13
			b.Parent = topRow
			makeCorner(b, 8)
			makeStroke(b, lb.col, 1.2, 0.35)
			b.MouseButton1Click:Connect(lb.fn)
		end

		local fScroll = Instance.new('ScrollingFrame')
		fScroll.Position = UDim2.fromOffset(pad, 86)
		fScroll.Size = UDim2.fromOffset(W - pad * 2, H - 94)
		fScroll.BackgroundTransparency = 1
		fScroll.BorderSizePixel = 0
		fScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		fScroll.CanvasSize = UDim2.fromOffset(0, 0)
		fScroll.ScrollBarThickness = 4
		fScroll.ZIndex = 12
		fScroll.Parent = frame
		local fg = Instance.new('UIGridLayout')
		fg.CellSize = UDim2.fromOffset(math.max(90, math.floor((W - pad * 2 - 22) / 3)), 44)
		fg.CellPadding = UDim2.fromOffset(6, 6)
		fg.Parent = fScroll

		local forms = (dEng and dEng.getFormationNames and dEng.getFormationNames()) or {'sphere', 'helix', 'ring', 'wave', 'pyramid'}
		for _, fName in ipairs(forms) do
			local fb = Instance.new('TextButton')
			fb.BackgroundColor3 = common.color.tile
			fb.AutoButtonColor = false
			fb.FontFace = common.font.semiBold
			fb.Text = fName
			fb.TextColor3 = common.color.white
			fb.TextSize = 13
			fb.ZIndex = 13
			fb.Parent = fScroll
			makeCorner(fb, 9)
			makeStroke(fb, common.color.stroke, 1, 0.3)
			fb.MouseButton1Click:Connect(function()
				if dEng then dEng.morphTo(fName, 3.0, true) end
			end)
		end

	elseif win.kind == 'fixtureSheet' then
		makeFullHeaderBar()
		local pad = 6
		local filterMode = 'all'
		local searchStr = ''

		local topBar = Instance.new('Frame')
		topBar.Position = UDim2.fromOffset(pad, 44)
		topBar.Size = UDim2.new(1, -pad * 2, 0, 30)
		topBar.BackgroundTransparency = 1
		topBar.ZIndex = 12
		topBar.Parent = frame

		local filterBtns = {}
		local fSpecs = {
			{id = 'all', label = 'all'},
			{id = 'selected', label = 'selected'},
			{id = 'active', label = 'active'},
			{id = 'pkstm', label = 'pk / stm'},
		}
		local function refreshFilterBtns()
			for id, b in filterBtns do
				local act = (filterMode == id)
				b.BackgroundColor3 = act and common.color.tileHover or common.color.black
				b.TextColor3 = act and common.color.white or common.color.textDim
				local st = b:FindFirstChildOfClass('UIStroke')
				if st then st.Color = act and common.color.white or common.color.strokeDim end
			end
		end
		for i, sp in ipairs(fSpecs) do
			local b = Instance.new('TextButton')
			b.Position = UDim2.fromOffset((i - 1) * 76, 0)
			b.Size = UDim2.fromOffset(72, 26)
			b.AutoButtonColor = false
			b.FontFace = common.font.regular
			b.Text = sp.label
			b.TextSize = 12
			b.ZIndex = 13
			b.Parent = topBar
			makeCorner(b, 8)
			makeStroke(b, common.color.strokeDim, 1)
			filterBtns[sp.id] = b
			b.MouseButton1Click:Connect(function()
				filterMode = sp.id
				refreshFilterBtns()
			end)
		end
		refreshFilterBtns()

		local srch = Instance.new('TextBox')
		srch.Position = UDim2.fromOffset(310, 0)
		srch.Size = UDim2.new(1, -310, 0, 26)
		srch.BackgroundColor3 = common.color.black
		srch.FontFace = common.font.regular
		srch.PlaceholderText = 'search fixture...'
		srch.PlaceholderColor3 = common.color.textMuted
		srch.Text = ''
		srch.TextColor3 = common.color.white
		srch.TextSize = 12
		srch.TextXAlignment = Enum.TextXAlignment.Left
		srch.ClearTextOnFocus = false
		srch.ZIndex = 13
		srch.Parent = topBar
		makeCorner(srch, 8)
		makeStroke(srch, common.color.strokeDim, 1)
		srch:GetPropertyChangedSignal('Text'):Connect(function()
			searchStr = string.lower(srch.Text or '')
		end)

		local cols = {'dim', 'red', 'green', 'blue', 'pan', 'tilt', 'zoom', 'iris', 'gobo'}

		local SRC_COLORS = {
			PK   = Color3.fromRGB(64, 48, 22),
			BLK  = Color3.fromRGB(24, 24, 28),
			HLT  = Color3.fromRGB(58, 54, 24),
			FLW  = Color3.fromRGB(24, 42, 66),
			SUP  = Color3.fromRGB(68, 34, 22),
			PRG  = Color3.fromRGB(62, 26, 28),
			FX   = Color3.fromRGB(22, 52, 58),
			STM  = Color3.fromRGB(48, 32, 54),
			STP  = Color3.fromRGB(44, 28, 64),
			PB   = Color3.fromRGB(24, 52, 36),
			BASE = common.color.black,
		}

		local hdr = Instance.new('Frame')
		hdr.Position = UDim2.fromOffset(pad, 76)
		hdr.Size = UDim2.new(1, -pad * 2, 0, 22)
		hdr.BackgroundColor3 = common.color.black
		hdr.BorderSizePixel = 0
		hdr.ZIndex = 12
		hdr.Parent = frame
		local nameW = 130
		local colW = math.max(46, math.floor((frame.Size.X.Offset - pad * 2 - nameW - 10) / #cols))
		local hFix = Instance.new('TextLabel')
		hFix.Position = UDim2.fromOffset(4, 0)
		hFix.Size = UDim2.fromOffset(nameW - 4, 22)
		hFix.BackgroundTransparency = 1
		hFix.FontFace = common.font.bold
		hFix.Text = 'FIXTURE'
		hFix.TextColor3 = common.color.textDim
		hFix.TextSize = 11
		hFix.TextXAlignment = Enum.TextXAlignment.Left
		hFix.ZIndex = 13
		hFix.Parent = hdr
		for ci, cn in ipairs(cols) do
			local hl = Instance.new('TextLabel')
			hl.Position = UDim2.fromOffset(nameW + (ci - 1) * colW, 0)
			hl.Size = UDim2.fromOffset(colW - 2, 22)
			hl.BackgroundTransparency = 1
			hl.FontFace = common.font.bold
			hl.Text = cn:upper()
			hl.TextColor3 = common.color.textDim
			hl.TextSize = 10
			hl.ZIndex = 13
			hl.Parent = hdr
		end

		local sc = Instance.new('ScrollingFrame')
		sc.Position = UDim2.fromOffset(pad, 100)
		sc.Size = UDim2.new(1, -pad * 2, 1, -106)
		sc.BackgroundTransparency = 1
		sc.BorderSizePixel = 0
		sc.ScrollBarThickness = 6
		sc.ZIndex = 12
		sc.Parent = frame

		local rowPool = {}
		local sheetAccum = 0
		local function refreshSheet()
			if not frame.Visible or not fixtureEngine.getAllUnits then return end
			local allU = fixtureEngine.getAllUnits()
			local selSet = {}
			if filterMode == 'selected' then
				for _, su in fixtureEngine.resolveSelections(shared.selections, false) do
					selSet[su.uid] = true
				end
			end
			local visibleUnits = {}
			for _, u in ipairs(allU) do
				local ok = true
				if #searchStr > 0 and not string.find(string.lower(u.uid), searchStr, 1, true) then
					ok = false
				elseif filterMode == 'selected' and not selSet[u.uid] then
					ok = false
				elseif filterMode == 'pkstm' then
					local hasP = u.parked and next(u.parked) ~= nil
					local hasS = u.stompAttr and next(u.stompAttr) ~= nil
					if not (hasP or hasS) then ok = false end
				elseif filterMode == 'active' then
					local dVal, dCode = fixtureEngine.getEffectiveValueWithSource(u, 'dim')
					if dVal <= 0.5 and dCode == 'BASE' then ok = false end
				end
				if ok then
					table.insert(visibleUnits, u)
					if #visibleUnits >= 40 then break end
				end
			end

			sc.CanvasSize = UDim2.fromOffset(0, #visibleUnits * 26)
			for i, u in ipairs(visibleUnits) do
				local rp = rowPool[i]
				if not rp then
					local rf = Instance.new('Frame')
					rf.Size = UDim2.new(1, -8, 0, 24)
					rf.BackgroundColor3 = Color3.fromRGB(20, 22, 26)
					rf.BorderSizePixel = 0
					rf.ZIndex = 13
					rf.Parent = sc
					local nl = Instance.new('TextLabel')
					nl.Position = UDim2.fromOffset(4, 0)
					nl.Size = UDim2.fromOffset(nameW - 6, 24)
					nl.BackgroundTransparency = 1
					nl.FontFace = common.font.semiBold
					nl.TextColor3 = common.color.white
					nl.TextSize = 11
					nl.TextXAlignment = Enum.TextXAlignment.Left
					nl.TextTruncate = Enum.TextTruncate.AtEnd
					nl.ZIndex = 14
					nl.Parent = rf
					local cells = {}
					for ci, cn in ipairs(cols) do
						local cb = Instance.new('TextButton')
						cb.Position = UDim2.fromOffset(nameW + (ci - 1) * colW, 2)
						cb.Size = UDim2.fromOffset(colW - 3, 20)
						cb.AutoButtonColor = false
						cb.FontFace = common.font.bold
						cb.TextColor3 = common.color.white
						cb.TextSize = 10
						cb.ZIndex = 14
						cb.Parent = rf
						makeCorner(cb, 4)
						cells[cn] = cb
						cb.MouseButton1Click:Connect(function()
							local curU = rp.unit
							if not curU then return end
							if curU.parked and curU.parked[cn] ~= nil then
								curU.parked[cn] = nil
								fixtureEngine.refreshUnit(curU)
							elseif curU.stompAttr and curU.stompAttr[cn] then
								curU.stompAttr[cn] = nil
								fixtureEngine.refreshUnit(curU)
							elseif curU.progOverride and curU.progOverride[cn] then
								fixtureEngine.resetUnitAttr(curU, cn)
							end
						end)
					end
					rp = {frame = rf, nameLbl = nl, cells = cells}
					rowPool[i] = rp
				end
				rp.unit = u
				rp.frame.Visible = true
				rp.frame.Position = UDim2.fromOffset(0, (i - 1) * 26)
				rp.nameLbl.Text = u.uid
				for _, cn in ipairs(cols) do
					local val, code = fixtureEngine.getEffectiveValueWithSource(u, cn)
					local cb = rp.cells[cn]
					cb.BackgroundColor3 = SRC_COLORS[code] or SRC_COLORS.BASE
					cb.Text = (code == 'BASE') and tostring(math.round(val)) or `{math.round(val)} {code}`
				end
			end
			for i = #visibleUnits + 1, #rowPool do
				rowPool[i].frame.Visible = false
			end
		end

		track(runService.RenderStepped:Connect(function(dt)
			sheetAccum += dt
			if sheetAccum >= 0.125 then
				sheetAccum = 0
				refreshSheet()
			end
		end))
		refreshSheet()

	elseif win.kind == 'commands' then
		makeFullHeaderBar()
		local pad = 6
		local topBar = Instance.new('Frame')
		topBar.Position = UDim2.fromOffset(pad, 44)
		topBar.Size = UDim2.new(1, -pad * 2, 0, 30)
		topBar.BackgroundTransparency = 1
		topBar.ZIndex = 12
		topBar.Parent = frame

		local infoLbl = Instance.new('TextLabel')
		infoLbl.Position = UDim2.fromOffset(4, 0)
		infoLbl.Size = UDim2.new(1, -132, 1, 0)
		infoLbl.BackgroundTransparency = 1
		infoLbl.FontFace = common.font.regular
		infoLbl.Text = 'select a command, then press oops'
		infoLbl.TextColor3 = common.color.textDim
		infoLbl.TextSize = 12
		infoLbl.TextXAlignment = Enum.TextXAlignment.Left
		infoLbl.TextTruncate = Enum.TextTruncate.AtEnd
		infoLbl.ZIndex = 13
		infoLbl.Parent = topBar

		local oopsSelBtn = Instance.new('TextButton')
		oopsSelBtn.AnchorPoint = Vector2.new(1, 0)
		oopsSelBtn.Position = UDim2.new(1, 0, 0, 0)
		oopsSelBtn.Size = UDim2.fromOffset(122, 26)
		oopsSelBtn.BackgroundColor3 = common.color.black
		oopsSelBtn.AutoButtonColor = false
		oopsSelBtn.FontFace = common.font.semiBold
		oopsSelBtn.Text = 'oops selected'
		oopsSelBtn.TextColor3 = common.color.white
		oopsSelBtn.TextSize = 12
		oopsSelBtn.ZIndex = 13
		oopsSelBtn.Parent = topBar
		makeCorner(oopsSelBtn, 8)
		makeStroke(oopsSelBtn, common.color.strokeDim, 1)

		local sc = Instance.new('ScrollingFrame')
		sc.Position = UDim2.fromOffset(pad, 78)
		sc.Size = UDim2.new(1, -pad * 2, 1, -84)
		sc.BackgroundTransparency = 1
		sc.BorderSizePixel = 0
		sc.ScrollBarThickness = 5
		sc.ZIndex = 12
		sc.Parent = frame

		local function rebuildCmdList()
			for _, ch in sc:GetChildren() do ch:Destroy() end
			local stack = shared.undoStack or {}
			infoLbl.Text = shared.selectedCommandId
				and `selected #{shared.selectedCommandId} - press oops to revert`
				or `{#stack} commands in session`
			oopsSelBtn.TextColor3 = (#stack > 0) and common.color.white or common.color.textMuted
			local rowY = 0
			for i = #stack, 1, -1 do
				local entry = stack[i]
				if entry then
					local isSel = (shared.selectedCommandId == entry.id)
					local rBtn = Instance.new('TextButton')
					rBtn.Position = UDim2.fromOffset(0, rowY)
					rBtn.Size = UDim2.new(1, -8, 0, 32)
					rBtn.BackgroundColor3 = isSel and common.color.tileHover or common.color.tile
					rBtn.AutoButtonColor = false
					rBtn.Text = ''
					rBtn.ZIndex = 13
					rBtn.Parent = sc
					makeCorner(rBtn, 8)
					makeStroke(rBtn, isSel and common.color.white or common.color.strokeDim, isSel and 1.5 or 1)

					local rl = Instance.new('TextLabel')
					rl.Position = UDim2.fromOffset(10, 0)
					rl.Size = UDim2.new(1, -20, 1, 0)
					rl.BackgroundTransparency = 1
					rl.FontFace = isSel and common.font.semiBold or common.font.regular
					rl.Text = string.format('#%d  [%s]  %s', tonumber(entry.id) or i, tostring(entry.kind or 'cmd'), tostring(entry.label or 'edit'))
					rl.TextColor3 = isSel and common.color.white or common.color.textSoft
					rl.TextSize = 12
					rl.TextXAlignment = Enum.TextXAlignment.Left
					rl.TextTruncate = Enum.TextTruncate.AtEnd
					rl.ZIndex = 14
					rl.Parent = rBtn

					rBtn.MouseButton1Click:Connect(function()
						shared.selectedCommandId = (shared.selectedCommandId == entry.id) and nil or entry.id
						rebuildCmdList()
					end)
					rowY += 36
				end
			end
			sc.CanvasSize = UDim2.fromOffset(0, math.max(1, rowY))
		end

		oopsSelBtn.MouseButton1Click:Connect(function()
			if shared.undoToCommand then
				shared.undoToCommand(shared.selectedCommandId, function(snap)
					if fixtureEngine.applyBaseSnapshot then
						fixtureEngine.applyBaseSnapshot(snap, true)
					end
				end)
			end
		end)

		track(shared.on('undoChanged', rebuildCmdList))
		rebuildCmdList()

	elseif win.kind == 'laserLC' then
		makeFullHeaderBar()
		local pad = 8
		local innerW = math.max(180, frame.Size.X.Offset - pad * 2)

		local activeTab = 'live'
		local tabBar = Instance.new('Frame')
		tabBar.Position = UDim2.fromOffset(pad, 42)
		tabBar.Size = UDim2.new(1, -pad * 2, 0, 28)
		tabBar.BackgroundTransparency = 1
		tabBar.ZIndex = 13
		tabBar.Parent = frame

		local tabBtns = {}
		local tabDefs = {
			{id = 'live', label = 'live control'},
			{id = 'quickfx', label = 'quickfx'},
			{id = 'vlj', label = 'laser jockey'},
		}
		local tabW = math.floor((innerW - 12) / 3)
		for idx, td in ipairs(tabDefs) do
			local tb = Instance.new('TextButton')
			tb.Position = UDim2.fromOffset((idx - 1) * (tabW + 6), 0)
			tb.Size = UDim2.fromOffset(tabW, 28)
			tb.BackgroundColor3 = common.color.black
			tb.AutoButtonColor = false
			tb.FontFace = common.font.bold
			tb.Text = td.label
			tb.TextColor3 = common.color.textDim
			tb.TextSize = 11
			tb.ZIndex = 14
			tb.Parent = tabBar
			makeCorner(tb, 7)
			local st = makeStroke(tb, common.color.strokeDim, 1)
			tabBtns[td.id] = {btn = tb, stroke = st}
		end

		local function makeTabScroll()
			local sc = Instance.new('ScrollingFrame')
			sc.Position = UDim2.fromOffset(pad, 76)
			sc.Size = UDim2.new(1, -pad * 2, 1, -82)
			sc.BackgroundTransparency = 1
			sc.BorderSizePixel = 0
			sc.AutomaticCanvasSize = Enum.AutomaticSize.Y
			sc.CanvasSize = UDim2.fromOffset(0, 0)
			sc.ScrollBarThickness = 4
			sc.ZIndex = 12
			sc.Parent = frame
			return sc
		end

		local livePage = makeTabScroll()
		local qfxPage = makeTabScroll()
		local vljPage = makeTabScroll()
		qfxPage.Visible = false
		vljPage.Visible = false

		local function setTab(id)
			activeTab = id
			livePage.Visible = (id == 'live')
			qfxPage.Visible = (id == 'quickfx')
			vljPage.Visible = (id == 'vlj')
			for tid, info in tabBtns do
				local on = (tid == id)
				info.btn.BackgroundColor3 = on and common.color.tileHover or common.color.black
				info.btn.TextColor3 = on and common.color.white or common.color.textDim
				info.stroke.Color = on and common.color.white or common.color.strokeDim
			end
		end
		for tid, info in tabBtns do
			info.btn.MouseButton1Click:Connect(function() setTab(tid) end)
		end

		local paramRows = {}
		local toggleBtns = {}
		local paramDefs = {
			{key = 'sizeX', label = 'size x', min = 0, max = 200, step = 10, def = 100, suffix = '%'},
			{key = 'sizeY', label = 'size y', min = 0, max = 200, step = 10, def = 100, suffix = '%'},
			{key = 'posX', label = 'pos x', min = -100, max = 100, step = 10, def = 0, suffix = '%'},
			{key = 'posY', label = 'pos y', min = -100, max = 100, step = 10, def = 0, suffix = '%'},
			{key = 'rotX', label = 'rot x', min = -180, max = 180, step = 15, def = 0, suffix = '°'},
			{key = 'rotY', label = 'rot y', min = -180, max = 180, step = 15, def = 0, suffix = '°'},
			{key = 'rotZ', label = 'rot z spin', min = -180, max = 180, step = 15, def = 0, suffix = '°/s'},
			{key = 'brightness', label = 'bright', min = 0, max = 100, step = 10, def = 100, suffix = '%'},
			{key = 'hueShift', label = 'hue shift', min = -180, max = 180, step = 15, def = 0, suffix = '°'},
			{key = 'visiblePoints', label = 'vis points', min = 0, max = 100, step = 10, def = 100, suffix = '%'},
			{key = 'speed', label = 'ani speed', min = 0, max = 400, step = 20, def = 100, suffix = '%'},
			{key = 'density', label = 'beams', min = 2, max = 32, step = 2, def = 32, suffix = ''},
			{key = 'beamWidth', label = 'beam width', min = 15, max = 200, step = 15, def = 100, suffix = '%'},
			{key = 'spreadPct', label = 'spread', min = 20, max = 180, step = 10, def = 100, suffix = '%'},
			{key = 'horizonSafety', label = 'safety cut', min = 0, max = 80, step = 10, def = 0, suffix = '%'},
		}

		local halfW = math.floor((innerW - 12) / 2)
		for i, pd in ipairs(paramDefs) do
			local col = (i - 1) % 2
			local row = math.floor((i - 1) / 2)
			local box = Instance.new('TextButton')
			box.Position = UDim2.fromOffset(col * (halfW + 6), row * 38)
			box.Size = UDim2.fromOffset(halfW, 33)
			box.BackgroundColor3 = common.color.tile
			box.AutoButtonColor = false
			box.Text = ''
			box.BorderSizePixel = 0
			box.ZIndex = 13
			box.Parent = livePage
			makeCorner(box, 7)
			makeStroke(box, common.color.strokeDim, 1)

			box.MouseButton2Click:Connect(function()
				shared.setLaserLC({[pd.key] = pd.def, autoZoomTarget = false}, true, true)
			end)

			local lbl = Instance.new('TextLabel')
			lbl.Position = UDim2.fromOffset(8, 0)
			lbl.Size = UDim2.new(0.46, -8, 1, 0)
			lbl.BackgroundTransparency = 1
			lbl.FontFace = common.font.regular
			lbl.Text = pd.label
			lbl.TextColor3 = common.color.textDim
			lbl.TextSize = 11
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.ZIndex = 14
			lbl.Parent = box

			local mBtn = Instance.new('TextButton')
			mBtn.AnchorPoint = Vector2.new(1, 0.5)
			mBtn.Position = UDim2.new(1, -68, 0.5, 0)
			mBtn.Size = UDim2.fromOffset(25, 23)
			mBtn.BackgroundColor3 = common.color.black
			mBtn.AutoButtonColor = false
			mBtn.FontFace = common.font.bold
			mBtn.Text = '-'
			mBtn.TextColor3 = common.color.white
			mBtn.TextSize = 13
			mBtn.ZIndex = 15
			mBtn.Parent = box
			makeCorner(mBtn, 5)

			local vLbl = Instance.new('TextLabel')
			vLbl.AnchorPoint = Vector2.new(1, 0.5)
			vLbl.Position = UDim2.new(1, -30, 0.5, 0)
			vLbl.Size = UDim2.fromOffset(38, 23)
			vLbl.BackgroundTransparency = 1
			vLbl.FontFace = common.font.mono
			vLbl.TextColor3 = common.color.white
			vLbl.TextSize = 11
			vLbl.ZIndex = 14
			vLbl.Parent = box

			local pBtn = Instance.new('TextButton')
			pBtn.AnchorPoint = Vector2.new(1, 0.5)
			pBtn.Position = UDim2.new(1, -4, 0.5, 0)
			pBtn.Size = UDim2.fromOffset(25, 23)
			pBtn.BackgroundColor3 = common.color.black
			pBtn.AutoButtonColor = false
			pBtn.FontFace = common.font.bold
			pBtn.Text = '+'
			pBtn.TextColor3 = common.color.white
			pBtn.TextSize = 13
			pBtn.ZIndex = 15
			pBtn.Parent = box
			makeCorner(pBtn, 5)

			mBtn.MouseButton1Click:Connect(function()
				local cur = tonumber(shared.laserLC and shared.laserLC[pd.key])
				if cur == nil then cur = pd.def end
				local patch = {[pd.key] = math.clamp(cur - pd.step, pd.min, pd.max)}
				if pd.key == 'sizeX' or pd.key == 'sizeY' then patch.autoZoomTarget = false end
				shared.setLaserLC(patch, true, true)
			end)
			pBtn.MouseButton1Click:Connect(function()
				local cur = tonumber(shared.laserLC and shared.laserLC[pd.key])
				if cur == nil then cur = pd.def end
				local patch = {[pd.key] = math.clamp(cur + pd.step, pd.min, pd.max)}
				if pd.key == 'sizeX' or pd.key == 'sizeY' then patch.autoZoomTarget = false end
				shared.setLaserLC(patch, true, true)
			end)
			paramRows[pd.key] = {val = vLbl, def = pd}
		end

		local togStartY = math.ceil(#paramDefs / 2) * 38 + 6
		local togDefs = {
			{id = '__zoomOut__', label = 'zoom out'},
			{id = '__zoomUp__', label = 'zoom up'},
			{id = '__invRot__', label = 'invert rot'},
			{id = 'mirrorPair', label = 'mirror pair', toggle = true},
			{id = 'audioPunch', label = 'audio punch', toggle = true},
			{id = 'freeze', label = 'freeze', toggle = true},
			{id = 'blackout', label = 'blackout', toggle = true, danger = true},
			{id = '__reset__', label = 'reset lc'},
		}
		local colsT = 4
		local tW = math.floor((innerW - 6 - (colsT - 1) * 5) / colsT)
		for i, td in ipairs(togDefs) do
			local c = (i - 1) % colsT
			local r = math.floor((i - 1) / colsT)
			local tb = Instance.new('TextButton')
			tb.Position = UDim2.fromOffset(c * (tW + 5), togStartY + r * 36)
			tb.Size = UDim2.fromOffset(tW, 30)
			tb.BackgroundColor3 = common.color.black
			tb.AutoButtonColor = false
			tb.FontFace = common.font.bold
			tb.Text = td.label
			tb.TextColor3 = common.color.textDim
			tb.TextSize = 11
			tb.ZIndex = 14
			tb.Parent = livePage
			makeCorner(tb, 7)
			local st = makeStroke(tb, common.color.strokeDim, 1)
			tb.MouseButton1Click:Connect(function()
				if td.id == '__reset__' then
					shared.resetLaserLC(true)
				elseif td.id == '__zoomOut__' then
					shared.setLaserLC({autoZoomTarget = 0}, true, true)
				elseif td.id == '__zoomUp__' then
					shared.setLaserLC({autoZoomTarget = 100}, true, true)
				elseif td.id == '__invRot__' then
					local lc = shared.laserLC or {}
					shared.setLaserLC({
						rotX = -(tonumber(lc.rotX) or 0),
						rotY = -(tonumber(lc.rotY) or 0),
						rotZ = -(tonumber(lc.rotZ) or 0),
					}, true, true)
				elseif td.toggle then
					local cur = shared.laserLC and shared.laserLC[td.id] == true
					shared.setLaserLC({[td.id] = not cur}, true, true)
				end
			end)
			toggleBtns[td.id] = {btn = tb, stroke = st, def = td}
		end
		livePage.CanvasSize = UDim2.fromOffset(0, togStartY + math.ceil(#togDefs / colsT) * 36 + 10)

		local qfxLayers = {
			{layer = 'l1', title = 'L1  SIZE / ZOOM', items = {
				{id = 'beatZoom', label = 'beat zoom'},
				{id = 'audioZoom', label = 'audio zoom'},
				{id = 'breathe', label = 'breathe'},
				{id = 'invertPulse', label = 'inv pulse'},
				{id = 'squeezeX', label = 'squeeze x'},
				{id = 'squeezeY', label = 'squeeze y'},
			}},
			{layer = 'l2', title = 'L2  MOTION / 3D ROT', items = {
				{id = 'spinZ', label = 'spin z'},
				{id = 'rockZ', label = 'rock z'},
				{id = 'rot3DX', label = '3d rot x'},
				{id = 'rot3DY', label = '3d rot y'},
				{id = 'waveBounce', label = 'bounce'},
				{id = 'shake', label = 'shake'},
				{id = 'figure8', label = 'figure 8'},
			}},
			{layer = 'l3', title = 'L3  COLOR', items = {
				{id = 'rainbow', label = 'rainbow'},
				{id = 'sweepLH', label = 'sweep l/h'},
				{id = 'altLH', label = 'alt l/h'},
				{id = 'hueBeat', label = 'hue beat'},
				{id = 'warmCold', label = 'warm/cold'},
				{id = 'whiteFlash', label = 'wht flash'},
			}},
			{layer = 'l4', title = 'L4  KEY / BLANKING', items = {
				{id = 'strobe', label = 'strobe'},
				{id = 'wipeIn', label = 'wipe in'},
				{id = 'chaser', label = 'chaser'},
				{id = 'splitChase', label = 'split chs'},
				{id = 'randomSparkle', label = 'sparkle'},
				{id = 'fadeBeat', label = 'fade beat'},
			}},
		}
		local qfxBtns = {}
		local qy = 2
		local qCols = 3
		local qW = math.floor((innerW - 6 - (qCols - 1) * 5) / qCols)
		for _, grp in ipairs(qfxLayers) do
			local hdr = Instance.new('TextLabel')
			hdr.Position = UDim2.fromOffset(2, qy)
			hdr.Size = UDim2.new(1, -8, 0, 18)
			hdr.BackgroundTransparency = 1
			hdr.FontFace = common.font.bold
			hdr.Text = grp.title
			hdr.TextColor3 = common.color.textDim
			hdr.TextSize = 10
			hdr.TextXAlignment = Enum.TextXAlignment.Left
			hdr.ZIndex = 13
			hdr.Parent = qfxPage
			qy += 20

			qfxBtns[grp.layer] = {}
			for idx, it in ipairs(grp.items) do
				local c = (idx - 1) % qCols
				local r = math.floor((idx - 1) / qCols)
				local b = Instance.new('TextButton')
				b.Position = UDim2.fromOffset(c * (qW + 5), qy + r * 33)
				b.Size = UDim2.fromOffset(qW, 28)
				b.BackgroundColor3 = common.color.black
				b.AutoButtonColor = false
				b.FontFace = common.font.regular
				b.Text = it.label
				b.TextColor3 = common.color.textDim
				b.TextSize = 11
				b.ZIndex = 14
				b.Parent = qfxPage
				makeCorner(b, 6)
				local st = makeStroke(b, common.color.strokeDim, 1)
				b.MouseButton1Click:Connect(function()
					local cur = shared.laserLC and shared.laserLC.qfx and shared.laserLC.qfx[grp.layer] or 'none'
					local nxt = (cur == it.id) and 'none' or it.id
					shared.setLaserLC({qfx = {[grp.layer] = nxt}}, true, true)
				end)
				qfxBtns[grp.layer][it.id] = {btn = b, stroke = st}
			end
			qy += math.ceil(#grp.items / qCols) * 33 + 8
		end

		local clearQfxBtn = Instance.new('TextButton')
		clearQfxBtn.Position = UDim2.fromOffset(0, qy)
		clearQfxBtn.Size = UDim2.new(1, -6, 0, 30)
		clearQfxBtn.BackgroundColor3 = common.color.tile
		clearQfxBtn.AutoButtonColor = false
		clearQfxBtn.FontFace = common.font.bold
		clearQfxBtn.Text = 'clear all 4 quickfx layers'
		clearQfxBtn.TextColor3 = common.color.white
		clearQfxBtn.TextSize = 11
		clearQfxBtn.ZIndex = 14
		clearQfxBtn.Parent = qfxPage
		makeCorner(clearQfxBtn, 7)
		makeStroke(clearQfxBtn, common.color.strokeDim, 1)
		clearQfxBtn.MouseButton1Click:Connect(function()
			shared.setLaserLC({qfx = {l1 = 'none', l2 = 'none', l3 = 'none', l4 = 'none'}}, true, true)
		end)
		qfxPage.CanvasSize = UDim2.fromOffset(0, qy + 38)

		local vljEnableBtn = Instance.new('TextButton')
		vljEnableBtn.Position = UDim2.fromOffset(0, 4)
		vljEnableBtn.Size = UDim2.new(1, -6, 0, 36)
		vljEnableBtn.BackgroundColor3 = common.color.black
		vljEnableBtn.AutoButtonColor = false
		vljEnableBtn.FontFace = common.font.bold
		vljEnableBtn.Text = 'virtual laser jockey: off'
		vljEnableBtn.TextColor3 = common.color.textDim
		vljEnableBtn.TextSize = 12
		vljEnableBtn.ZIndex = 14
		vljEnableBtn.Parent = vljPage
		makeCorner(vljEnableBtn, 8)
		local vljEnableSt = makeStroke(vljEnableBtn, common.color.strokeDim, 1)
		vljEnableBtn.MouseButton1Click:Connect(function()
			local cur = shared.laserVLJ and shared.laserVLJ.enabled == true
			shared.setLaserVLJ({enabled = not cur})
		end)

		local function makeVljRow(yPos, titleTxt, opts, fieldKey)
			local lbl = Instance.new('TextLabel')
			lbl.Position = UDim2.fromOffset(2, yPos)
			lbl.Size = UDim2.new(1, -8, 0, 18)
			lbl.BackgroundTransparency = 1
			lbl.FontFace = common.font.bold
			lbl.Text = titleTxt
			lbl.TextColor3 = common.color.textDim
			lbl.TextSize = 10
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.ZIndex = 13
			lbl.Parent = vljPage
			local outBtns = {}
			local bw = math.floor((innerW - 6 - (#opts - 1) * 6) / #opts)
			for idx, opt in ipairs(opts) do
				local b = Instance.new('TextButton')
				b.Position = UDim2.fromOffset((idx - 1) * (bw + 6), yPos + 20)
				b.Size = UDim2.fromOffset(bw, 30)
				b.BackgroundColor3 = common.color.black
				b.AutoButtonColor = false
				b.FontFace = common.font.regular
				b.Text = opt.label
				b.TextColor3 = common.color.textDim
				b.TextSize = 11
				b.ZIndex = 14
				b.Parent = vljPage
				makeCorner(b, 7)
				local st = makeStroke(b, common.color.strokeDim, 1)
				b.MouseButton1Click:Connect(function()
					shared.setLaserVLJ({[fieldKey] = opt.val})
				end)
				outBtns[idx] = {btn = b, stroke = st, val = opt.val}
			end
			return outBtns
		end

		local vljModeBtns = makeVljRow(50, 'CUE ORDER', {{label = 'linear', val = 'linear'}, {label = 'random', val = 'random'}}, 'mode')
		local vljSrcBtns = makeVljRow(108, 'TRIGGER SOURCE', {{label = 'bpm clock', val = 'bpm'}, {label = 'audio sub drop', val = 'audio'}}, 'source')
		local vljBeatBtns = makeVljRow(166, 'BEAT INTERVAL', {{label = '2 beats', val = 2}, {label = '4 beats', val = 4}, {label = '8 beats', val = 8}, {label = '16 beats', val = 16}}, 'beats')
		local vljFxBtns = makeVljRow(224, 'AUTO QUICKFX ON SWITCH', {{label = 'off', val = false}, {label = 'on', val = true}}, 'autoFx')

		local vljNote = Instance.new('TextLabel')
		vljNote.Position = UDim2.fromOffset(2, 284)
		vljNote.Size = UDim2.new(1, -8, 0, 32)
		vljNote.BackgroundTransparency = 1
		vljNote.FontFace = common.font.regular
		vljNote.Text = 'auto-cycles all quicklaser cues in your showfile on beat or music drops. right-click any live control card to reset.'
		vljNote.TextColor3 = common.color.textMuted
		vljNote.TextSize = 10
		vljNote.TextWrapped = true
		vljNote.TextXAlignment = Enum.TextXAlignment.Left
		vljNote.ZIndex = 13
		vljNote.Parent = vljPage
		vljPage.CanvasSize = UDim2.fromOffset(0, 324)

		local function refreshLC()
			local lc = shared.laserLC or {}
			for key, info in paramRows do
				local v = tonumber(lc[key])
				if v == nil then v = info.def.def end
				info.val.Text = tostring(math.round(v)) .. info.def.suffix
			end
			for id, info in toggleBtns do
				if info.def.toggle then
					local on = (lc[id] == true)
					if info.def.danger and on then
						info.btn.BackgroundColor3 = Color3.fromRGB(55, 16, 16)
						info.btn.TextColor3 = common.color.red
						info.stroke.Color = common.color.red
					else
						info.btn.BackgroundColor3 = on and common.color.tileHover or common.color.black
						info.btn.TextColor3 = on and common.color.white or common.color.textDim
						info.stroke.Color = on and common.color.white or common.color.strokeDim
					end
				elseif id == '__zoomOut__' then
					local on = (lc.autoZoomTarget == 0)
					info.btn.BackgroundColor3 = on and common.color.tileHover or common.color.black
					info.btn.TextColor3 = on and common.color.white or common.color.textDim
					info.stroke.Color = on and common.color.white or common.color.strokeDim
				elseif id == '__zoomUp__' then
					local on = (lc.autoZoomTarget == 100)
					info.btn.BackgroundColor3 = on and common.color.tileHover or common.color.black
					info.btn.TextColor3 = on and common.color.white or common.color.textDim
					info.stroke.Color = on and common.color.white or common.color.strokeDim
				end
			end
			local qfx = lc.qfx or {}
			for layerKey, map in qfxBtns do
				local cur = qfx[layerKey] or 'none'
				for fxId, bInfo in map do
					local on = (cur == fxId)
					bInfo.btn.BackgroundColor3 = on and common.color.tileHover or common.color.black
					bInfo.btn.TextColor3 = on and common.color.white or common.color.textDim
					bInfo.stroke.Color = on and common.color.white or common.color.strokeDim
				end
			end
			local vlj = shared.laserVLJ or {enabled = false, mode = 'linear', source = 'bpm', beats = 8, autoFx = false}
			vljEnableBtn.Text = vlj.enabled and 'virtual laser jockey: active' or 'virtual laser jockey: off'
			vljEnableBtn.BackgroundColor3 = vlj.enabled and common.color.tileHover or common.color.black
			vljEnableBtn.TextColor3 = vlj.enabled and common.color.white or common.color.textDim
			vljEnableSt.Color = vlj.enabled and common.color.white or common.color.strokeDim
			local function syncRow(rowBtns, curVal)
				for _, bInfo in ipairs(rowBtns) do
					local on = (bInfo.val == curVal)
					bInfo.btn.BackgroundColor3 = on and common.color.tileHover or common.color.black
					bInfo.btn.TextColor3 = on and common.color.white or common.color.textDim
					bInfo.stroke.Color = on and common.color.white or common.color.strokeDim
				end
			end
			syncRow(vljModeBtns, vlj.mode or 'linear')
			syncRow(vljSrcBtns, vlj.source or 'bpm')
			syncRow(vljBeatBtns, tonumber(vlj.beats) or 8)
			syncRow(vljFxBtns, vlj.autoFx == true)
		end

		track(shared.on('laserLCChanged', refreshLC))
		track(shared.on('laserVLJChanged', refreshLC))
		setTab('live')
		refreshLC()

	end

	if (win.w or 1) >= 2 and not (shared.isWindowRestricted and shared.isWindowRestricted(win)) then
		local qBtn = Instance.new('TextButton')
		qBtn.Name = 'WinHelpBtn'
		qBtn.AnchorPoint = Vector2.new(1, 0)
		qBtn.Position = UDim2.new(1, -6, 0, 6)
		qBtn.Size = UDim2.fromOffset(20, 20)
		qBtn.BackgroundColor3 = common.color.tile
		qBtn.BackgroundTransparency = 0.45
		qBtn.AutoButtonColor = false
		qBtn.FontFace = common.font.bold
		qBtn.Text = '?'
		qBtn.TextColor3 = common.color.textDim
		qBtn.TextSize = 12
		qBtn.BorderSizePixel = 0
		qBtn.ZIndex = 36
		qBtn.Parent = frame
		makeCorner(qBtn, 10)
		local qSt = makeStroke(qBtn, common.color.strokeDim, 1, 0.45)
		qBtn.MouseEnter:Connect(function()
			qBtn.BackgroundTransparency = 0.08
			qBtn.TextColor3 = common.color.white
			qSt.Color = common.color.white
			qSt.Transparency = 0.1
		end)
		qBtn.MouseLeave:Connect(function()
			qBtn.BackgroundTransparency = 0.45
			qBtn.TextColor3 = common.color.textDim
			qSt.Color = common.color.strokeDim
			qSt.Transparency = 0.45
		end)
		qBtn.MouseButton1Click:Connect(function()
			if ctx and ctx.modalHost and ctx.modalHost.openHelp then
				ctx.modalHost:openHelp(win.kind)
			end
		end)
	end

	return {
		winId = win.id,
		frame = frame,
		destroy = function()
			for _, c in conns do
				if typeof(c) == 'RBXScriptConnection' then
					c:Disconnect()
				elseif type(c) == 'function' then
					c()
				end
			end
			frame:Destroy()
		end,
	}
end

return windowMod
