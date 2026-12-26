--[[
  interactive task-driven onboarding tutorial for blur v1
  - asks for client-only language first (all 11 languages supported by Locale)
  - smooth sine-wave white UIStroke pulse (no harsh strobe)
  - smart pill positioning: bottom-center (default), top free space (encoder), right side (effect editor)
  - free-space aware ghost animations so drag animations never overlap existing windows
  - full step-by-step walkthrough from Tabs -> Groups -> Select Fixtures -> Encoders -> Effects
]]
local players = game:GetService('Players')
local runService = game:GetService('RunService')

local tutorial = {}
local activeOverlay = nil
local activeObjs = {}
local activeConns = {}
local activePulseCleanup = nil
local activeLockCleanup = nil

local function clearPulse()
	if activePulseCleanup then
		pcall(activePulseCleanup)
		activePulseCleanup = nil
	end
end

local function clearLocks()
	if activeLockCleanup then
		pcall(activeLockCleanup)
		activeLockCleanup = nil
	end
end

local function cleanup()
	clearPulse()
	clearLocks()
	for _, c in ipairs(activeConns) do
		if c and c.Disconnect then pcall(function() c:Disconnect() end) end
	end
	table.clear(activeConns)
	for _, obj in ipairs(activeObjs) do
		if obj and obj.Parent then obj:Destroy() end
	end
	table.clear(activeObjs)
	if activeOverlay and activeOverlay.Parent then
		activeOverlay:Destroy()
	end
	activeOverlay = nil
end

local function makeNonBlocking(gui)
	gui.Active = false
	pcall(function() gui.Interactable = false end)
end

local function makeCorner(p, r)
	local c = Instance.new('UICorner')
	c.CornerRadius = UDim.new(0, r or 12)
	c.Parent = p
	return c
end

local function makeStroke(p, col, thick, trans)
	local s = Instance.new('UIStroke')
	s.Color = col
	s.Thickness = thick or 1.5
	s.Transparency = trans or 0.15
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	s.Parent = p
	return s
end

-- Smooth gentle white glow pulse on any target GuiObject (no harsh strobe)
local function pulseTarget(target)
	clearPulse()
	if not target or not target.Parent then return end

	local existing = target:FindFirstChildOfClass('UIStroke')
	local createdTemp = false
	local stroke = existing
	local origColor, origThick, origTrans
	if stroke then
		origColor = stroke.Color
		origThick = stroke.Thickness
		origTrans = stroke.Transparency
	else
		createdTemp = true
		stroke = makeStroke(target, Color3.new(1, 1, 1), 2.5, 0.1)
	end

	local conn = runService.RenderStepped:Connect(function()
		if not target.Parent or not stroke.Parent then return end
		local wave = 0.5 + 0.5 * math.sin(os.clock() * 3.0)
		stroke.Color = Color3.new(1, 1, 1)
		stroke.Thickness = 2.0 + wave * 2.4
		stroke.Transparency = 0.08 + (1 - wave) * 0.42
	end)

	activePulseCleanup = function()
		if conn then conn:Disconnect() end
		if createdTemp then
			if stroke and stroke.Parent then stroke:Destroy() end
		elseif stroke and stroke.Parent then
			stroke.Color = origColor
			stroke.Thickness = origThick
			stroke.Transparency = origTrans
		end
	end
end

local function lockSiblings(container, allowedBtn)
	clearLocks()
	if not container or not container.Parent then return end
	local saved = {}
	local blockerConns = {}
	for _, d in ipairs(container:GetDescendants()) do
		if (d:IsA('TextButton') or d:IsA('ImageButton')) and d ~= allowedBtn then
			if not (allowedBtn and d:IsDescendantOf(allowedBtn)) then
				table.insert(saved, {btn = d, active = d.Active, auto = d.AutoButtonColor})
				d.Active = false
				d.AutoButtonColor = false
				local sink = Instance.new('TextButton')
				sink.Name = 'TutorialLockSink'
				sink.Size = UDim2.fromScale(1, 1)
				sink.BackgroundColor3 = Color3.new(0, 0, 0)
				sink.BackgroundTransparency = 0.55
				sink.Text = ''
				sink.AutoButtonColor = false
				sink.ZIndex = d.ZIndex + 5
				sink.Parent = d
				table.insert(blockerConns, sink)
			end
		end
	end
	activeLockCleanup = function()
		for _, s in ipairs(blockerConns) do
			if s and s.Parent then s:Destroy() end
		end
		for _, info in ipairs(saved) do
			if info.btn and info.btn.Parent then
				info.btn.Active = info.active
				info.btn.AutoButtonColor = info.auto
			end
		end
	end
end

local function findVisibleButton(root, needleLower, exactOnly)
	if not root then return nil, nil end
	for _, d in ipairs(root:GetDescendants()) do
		if (d:IsA('TextButton') or d:IsA('ImageButton')) and d.Visible then
			if d:IsA('TextButton') then
				local txt = (d.Text or ''):lower():gsub('^%s+', ''):gsub('%s+$', '')
				if txt == needleLower or (not exactOnly and txt:find(needleLower, 1, true)) then
					return d, d.Parent
				end
			end
			for _, sub in ipairs(d:GetDescendants()) do
				if sub:IsA('TextLabel') then
					local st = (sub.Text or ''):lower():gsub('^%s+', ''):gsub('%s+$', '')
					if st == needleLower or (not exactOnly and st:find(needleLower, 1, true)) then
						return d, d.Parent
					end
				end
			end
		end
	end
	return nil, nil
end

local function findEmptyPlusInWindow(board, kindLower, page)
	local canvasArea = board:FindFirstChild('canvasArea')
	if not canvasArea then return nil end
	local searchRoots = {}
	if page and type(page.windows) == 'table' and kindLower then
		for i = #page.windows, 1, -1 do
			local w = page.windows[i]
			if w and tostring(w.kind):lower() == kindLower and w.id then
				local wf = canvasArea:FindFirstChild(w.id, true)
				if wf then table.insert(searchRoots, wf) end
			end
		end
	end
	if #searchRoots == 0 and kindLower then
		return nil
	end
	for _, root in ipairs(#searchRoots > 0 and searchRoots or {canvasArea}) do
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA('TextButton') and d.Visible then
				local txt = (d.Text or ''):gsub('%s+', '')
				if txt == '+' then
					return d
				end
				for _, sub in ipairs(d:GetDescendants()) do
					if sub:IsA('TextLabel') and (sub.Text or ''):gsub('%s+', '') == '+' then
						return d
					end
				end
			end
		end
	end
	return nil
end

local function findAnyGroupTileInWindow(board, page)
	local canvasArea = board:FindFirstChild('canvasArea')
	if not canvasArea or not page or type(page.windows) ~= 'table' then return nil end
	for i = #page.windows, 1, -1 do
		local w = page.windows[i]
		if w and tostring(w.kind):lower() == 'group' and w.id then
			local wf = canvasArea:FindFirstChild(w.id, true)
			if wf then
				for _, d in ipairs(wf:GetDescendants()) do
					if d:IsA('TextButton') and d.Visible and d.AbsoluteSize.Y >= 24 then
						local txt = (d.Text or ''):gsub('%s+', '')
						if txt ~= '+' then
							return d
						end
					end
				end
			end
		end
	end
	return nil
end

local function findModalAcceptBtn(board)
	local overlay = board:FindFirstChild('modalOverlay')
	if not overlay then return nil end
	for _, d in ipairs(overlay:GetDescendants()) do
		if (d:IsA('TextButton') or d:IsA('ImageButton')) and d.Visible then
			local tip = tostring(d:GetAttribute('Tooltip') or d.Name or ''):lower()
			if tip:find('accept') or tip:find('ok') or tip:find('confirm') then
				return d
			end
		end
	end
	-- Fallback: traffic-light green accept button in modal header
	for _, d in ipairs(overlay:GetDescendants()) do
		if (d:IsA('TextButton') or d:IsA('ImageButton')) and d.Visible and d.Size.X.Offset >= 28 and d.Size.X.Offset <= 46 then
			local stroke = d:FindFirstChildOfClass('UIStroke')
			if stroke and stroke.Color.G > 0.7 and stroke.Color.R < 0.5 then
				return d
			end
		end
	end
	return nil
end

-- Find the visible parent frame with UIStroke that holds the name TextBox (not the TextBox itself!)
local function findNameInputFrame(board)
	local overlay = board:FindFirstChild('modalOverlay')
	local searchRoot = overlay or board
	for _, d in ipairs(searchRoot:GetDescendants()) do
		if d:IsA('TextBox') and d.Visible then
			local p = d.Parent
			if p and p:IsA('GuiObject') and p.Visible then
				if p:FindFirstChildOfClass('UIStroke') then return p end
				if p.Parent and p.Parent:IsA('GuiObject') and p.Parent:FindFirstChildOfClass('UIStroke') then
					return p.Parent
				end
				return p
			end
		end
	end
	return nil
end

local function findWindowHeader(board, page, kindLower)
	local canvasArea = board:FindFirstChild('canvasArea')
	if not canvasArea then return nil end
	if page and type(page.windows) == 'table' then
		for i = #page.windows, 1, -1 do
			local w = page.windows[i]
			if w and w.id and (not kindLower or tostring(w.kind):lower() == kindLower) then
				local wf = canvasArea:FindFirstChild(w.id, true)
				local hdr = wf and wf:FindFirstChild('header', true)
				if hdr and hdr.Visible then return hdr end
				if wf and wf.Visible then return wf end
			end
		end
	end
	for _, d in ipairs(canvasArea:GetDescendants()) do
		if d.Name == 'header' and (d:IsA('TextButton') or d:IsA('Frame')) and d.Visible then
			return d
		end
	end
	return nil
end

local function findFreeGridRectPx(page)
	local occ = {}
	local winCenters = {}
	if page and type(page.windows) == 'table' then
		for _, w in ipairs(page.windows) do
			local wx = math.floor(tonumber(w.x) or 0)
			local wy = math.floor(tonumber(w.y) or 0)
			local ww = math.max(1, math.floor(tonumber(w.w) or 1))
			local wh = math.max(1, math.floor(tonumber(w.h) or 1))
			table.insert(winCenters, {cx = wx + ww * 0.5, cy = wy + wh * 0.5})
			for gx = wx, wx + ww - 1 do
				for gy = wy, wy + wh - 1 do
					occ[gx .. '_' .. gy] = true
				end
			end
		end
	end
	local candidates = {{5, 3}, {4, 3}, {4, 2}, {3, 3}, {3, 2}, {2, 2}, {2, 1}, {1, 1}}
	for _, sz in ipairs(candidates) do
		local wantW, wantH = sz[1], sz[2]
		local bestRect = nil
		local bestScore = -1
		for gy = 0, 8 - wantH do
			for gx = 0, 16 - wantW do
				local free = true
				for dx = 0, wantW - 1 do
					for dy = 0, wantH - 1 do
						if occ[(gx + dx) .. '_' .. (gy + dy)] then
							free = false
							break
						end
					end
					if not free then break end
				end
				if free then
					local minDist = 999
					if #winCenters == 0 then
						minDist = 100
					else
						local rcx, rcy = gx + wantW * 0.5, gy + wantH * 0.5
						for _, wc in ipairs(winCenters) do
							local d = math.abs(rcx - wc.cx) + math.abs(rcy - wc.cy)
							if d < minDist then minDist = d end
						end
					end
					if minDist > bestScore then
						bestScore = minDist
						local cellW, cellH = 1572 / 16, 892 / 8
						bestRect = {
							x = 14 + gx * cellW + 8,
							y = 94 + gy * cellH + 8,
							w = wantW * cellW - 16,
							h = wantH * cellH - 16,
						}
					end
				end
			end
		end
		if bestRect then return bestRect end
	end
	return nil
end

function tutorial.shouldAutoShow()
	local lp = players.LocalPlayer
	if not lp then return false end
	return lp:GetAttribute('BlurTutorialDismissed') ~= true
end

function tutorial.setDismissed(flag)
	local lp = players.LocalPlayer
	if lp then lp:SetAttribute('BlurTutorialDismissed', flag == true) end
end

local EFFECT_TOUR_FIELDS = {
	{key = 'single shot', title = 'Single Shot', desc = 'Runs the effect once from start to finish and stops automatically instead of looping.'},
	{key = 'mode', title = 'Effect Mode', desc = 'Controls how the effect blends or overrides existing fixture values (e.g. relative vs absolute).'},
	{key = 'group', title = 'Target Group', desc = 'Click "group" -> "choose saved group", then right-click/click your saved Group tile on the grid!'},
	{key = 'attribute', title = 'Attribute', desc = 'Choose what the effect animates: Dimmer, Pan, Tilt, Color, Zoom, Iris, Shutter, or Gobo.'},
	{key = 'revert', title = 'Revert', desc = 'Returns fixtures back to their base values smoothly when the effect is turned off.'},
	{key = 'fade', title = 'Fade In / Out', desc = 'Sets smooth fade-in and fade-out times in seconds when toggling the effect live.'},
	{key = 'color sweep', title = 'Color Sweep', desc = 'Sweeps between Low (L) and High (H) colors across your selected fixtures.'},
	{key = 'form', title = 'Waveform & Custom Graph', desc = 'Pick Sine, Square, Saw, Ramp, or open the Custom Graph Creator to draw your own custom curve!'},
	{key = 'width', title = 'Pulse Width', desc = 'Controls how wide or narrow each wave peak is across the cycle.'},
	{key = 'direction', title = 'Direction', desc = 'Reverses or sets the travel direction of the wave across your fixtures.'},
	{key = 'bounce', title = 'Bounce', desc = 'Makes the wave bounce back and forth (ping-pong) instead of wrapping around.'},
	{key = 'bpm', title = 'BPM / Speed', desc = 'Sets effect speed in Beats Per Minute or links it to a Speedmaster.'},
	{key = 'scale', title = 'Speed Scale', desc = 'Multiplies or divides the BPM (0.25x, 0.5x, 1x, 2x, 4x) for half-time or double-time.'},
	{key = 'range', title = 'Range (From / To)', desc = 'Sets the minimum (Low) and maximum (High) output values for the wave.'},
	{key = 'phase', title = 'Phase (From / To)', desc = 'Spreads the wave across fixtures (0 to 360 = full chase, 0 to 0 = all together).'},
	{key = 'groups', title = 'Blurtricks: Groups', desc = 'Splits your selection into N repeating groups so the wave repeats per group.'},
	{key = 'blocks', title = 'Blurtricks: Blocks', desc = 'Groups adjacent fixtures into solid blocks that move together as one.'},
	{key = 'wings', title = 'Blurtricks: Wings', desc = 'Mirrors the wave symmetrically from the center outward or inward.'},
	{key = 'pattern', title = 'Pattern', desc = 'Changes the ordering pattern (linear, odd/even, etc.) across your fixtures.'},
	{key = 'phase axis', title = 'Phase Axis', desc = 'Evaluates wave phase by 3D stage position (X, Y, Z) instead of selection order!'},
	{key = 'layer', title = 'Layer System', desc = 'Stack multiple attributes in one effect! Left-click Layer 1/X to go back, Right-click to go forward. Use Trash, Duplicate, and + to manage layers.'},
	{key = 'preview', title = 'Live Preview', desc = 'Previews your effect directly on the stage fixtures in real time before saving.'},
}

function tutorial.startInteractive(board, shared, common, refs)
	cleanup()
	if not board or not board.Parent then return end
	if refs and refs.ensureCanvas then pcall(refs.ensureCanvas) end

	local ghostBox = Instance.new('Frame')
	ghostBox.Name = 'TutorialGhostBox'
	ghostBox.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	ghostBox.BackgroundTransparency = 0.88
	ghostBox.BorderSizePixel = 0
	makeNonBlocking(ghostBox)
	ghostBox.Visible = false
	ghostBox.ZIndex = 231
	ghostBox.Parent = board
	makeCorner(ghostBox, 12)
	makeStroke(ghostBox, Color3.new(1, 1, 1), 2.5, 0.08)
	table.insert(activeObjs, ghostBox)

	local ghostCursor = Instance.new('Frame')
	ghostCursor.Name = 'TutorialGhostCursor'
	ghostCursor.Size = UDim2.fromOffset(22, 22)
	ghostCursor.AnchorPoint = Vector2.new(0.5, 0.5)
	ghostCursor.BackgroundColor3 = Color3.new(1, 1, 1)
	ghostCursor.BorderSizePixel = 0
	makeNonBlocking(ghostCursor)
	ghostCursor.Visible = false
	ghostCursor.ZIndex = 232
	ghostCursor.Parent = board
	makeCorner(ghostCursor, 11)
	makeStroke(ghostCursor, Color3.fromRGB(80, 190, 255), 2, 0)
	table.insert(activeObjs, ghostCursor)

	local pill = Instance.new('Frame')
	pill.Name = 'TutorialPill'
	pill.AnchorPoint = Vector2.new(0.5, 1)
	pill.Position = UDim2.new(0.5, 0, 1, -24)
	pill.Size = UDim2.fromOffset(800, 114)
	pill.BackgroundColor3 = common.color.bar
	pill.BorderSizePixel = 0
	pill.Active = true
	pill.ZIndex = 235
	pill.Parent = board
	makeCorner(pill, 18)
	makeStroke(pill, Color3.new(1, 1, 1), 1.6, 0.2)
	table.insert(activeObjs, pill)

	local badge = Instance.new('TextLabel')
	badge.Position = UDim2.fromOffset(20, 12)
	badge.Size = UDim2.fromOffset(148, 22)
	badge.BackgroundColor3 = common.color.tile
	badge.BorderSizePixel = 0
	badge.FontFace = common.font.bold
	badge.TextColor3 = Color3.fromRGB(115, 210, 255)
	badge.TextSize = 12
	badge.ZIndex = 236
	badge.Parent = pill
	makeCorner(badge, 6)

	local titleLbl = Instance.new('TextLabel')
	titleLbl.Position = UDim2.fromOffset(180, 10)
	titleLbl.Size = UDim2.new(1, -200, 0, 26)
	titleLbl.BackgroundTransparency = 1
	titleLbl.FontFace = common.font.bold
	titleLbl.TextColor3 = common.color.white
	titleLbl.TextSize = 18
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	titleLbl.ZIndex = 236
	titleLbl.Parent = pill

	local descScroll = Instance.new('ScrollingFrame')
	descScroll.Position = UDim2.fromOffset(20, 44)
	descScroll.Size = UDim2.new(1, -276, 1, -54)
	descScroll.BackgroundTransparency = 1
	descScroll.BorderSizePixel = 0
	descScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	descScroll.CanvasSize = UDim2.fromOffset(0, 0)
	descScroll.ScrollBarThickness = 4
	descScroll.ZIndex = 236
	descScroll.Parent = pill

	local descLbl = Instance.new('TextLabel')
	descLbl.Size = UDim2.new(1, -8, 0, 0)
	descLbl.AutomaticSize = Enum.AutomaticSize.Y
	descLbl.BackgroundTransparency = 1
	descLbl.FontFace = common.font.regular
	descLbl.TextColor3 = common.color.textSoft
	descLbl.TextSize = 18
	descLbl.TextWrapped = true
	descLbl.TextXAlignment = Enum.TextXAlignment.Left
	descLbl.TextYAlignment = Enum.TextYAlignment.Top
	descLbl.ZIndex = 236
	descLbl.Parent = descScroll

	local nextBtn = Instance.new('TextButton')
	nextBtn.AnchorPoint = Vector2.new(1, 1)
	nextBtn.Position = UDim2.new(1, -146, 1, -14)
	nextBtn.Size = UDim2.fromOffset(118, 36)
	nextBtn.BackgroundColor3 = common.color.white
	nextBtn.AutoButtonColor = false
	nextBtn.FontFace = common.font.bold
	nextBtn.Text = 'Next'
	nextBtn.TextColor3 = common.color.black
	nextBtn.TextSize = 14
	nextBtn.Visible = false
	nextBtn.ZIndex = 236
	nextBtn.Parent = pill
	makeCorner(nextBtn, 9)

	local exitBtn = Instance.new('TextButton')
	exitBtn.AnchorPoint = Vector2.new(1, 1)
	exitBtn.Position = UDim2.new(1, -16, 1, -14)
	exitBtn.Size = UDim2.fromOffset(118, 36)
	exitBtn.BackgroundColor3 = common.color.tile
	exitBtn.AutoButtonColor = false
	exitBtn.FontFace = common.font.medium
	exitBtn.Text = 'Exit Tour'
	exitBtn.TextColor3 = common.color.textSoft
	exitBtn.TextSize = 14
	exitBtn.ZIndex = 236
	exitBtn.Parent = pill
	makeCorner(exitBtn, 9)
	exitBtn.MouseButton1Click:Connect(function()
		tutorial.setDismissed(true)
		cleanup()
	end)

	local function setPillDock(mode)
		descScroll.CanvasPosition = Vector2.zero
		if mode == 'aboveEncoder' or mode == 'top' then
			pill.AnchorPoint = Vector2.new(0.5, 0.5)
			pill.Position = UDim2.new(0.5, 0, 0, 430)
			pill.Size = UDim2.fromOffset(840, 126)
			titleLbl.Position = UDim2.fromOffset(180, 10)
			titleLbl.Size = UDim2.new(1, -200, 0, 28)
			descScroll.Position = UDim2.fromOffset(20, 44)
			descScroll.Size = UDim2.new(1, -276, 1, -54)
			descLbl.TextSize = 18
		elseif mode == 'right' then
			pill.AnchorPoint = Vector2.new(0, 0.5)
			pill.Position = UDim2.new(0, 1296, 0.5, 0)
			pill.Size = UDim2.fromOffset(290, 440)
			titleLbl.Position = UDim2.fromOffset(18, 42)
			titleLbl.Size = UDim2.new(1, -36, 0, 32)
			descScroll.Position = UDim2.fromOffset(18, 80)
			descScroll.Size = UDim2.new(1, -36, 1, -146)
			descLbl.TextSize = 17
		else
			pill.AnchorPoint = Vector2.new(0.5, 1)
			pill.Position = UDim2.new(0.5, 0, 1, -24)
			pill.Size = UDim2.fromOffset(840, 126)
			titleLbl.Position = UDim2.fromOffset(180, 10)
			titleLbl.Size = UDim2.new(1, -200, 0, 28)
			descScroll.Position = UDim2.fromOffset(20, 44)
			descScroll.Size = UDim2.new(1, -276, 1, -54)
			descLbl.TextSize = 18
		end
	end

	local step = 1
	local effectFieldIdx = 1
	local animConn = nil
	local goStep

	local function stopGhost()
		if animConn then animConn:Disconnect(); animConn = nil end
		ghostBox.Visible = false
		ghostCursor.Visible = false
	end

	local function playFreeRectGhost(isClickOnly)
		stopGhost()
		local pg = refs and refs.getActivePage and refs.getActivePage()
		local rect = findFreeGridRectPx(pg)
		if not rect then return end
		local t0 = os.clock()
		animConn = runService.RenderStepped:Connect(function()
			if not pill.Parent then return end
			ghostBox.Visible = true
			ghostCursor.Visible = true
			if isClickOnly then
				local cx, cy = rect.x + rect.w * 0.5, rect.y + rect.h * 0.5
				local el = (os.clock() - t0) % 1.6
				local pulse = (el < 0.35) and 0.75 or 1.0
				ghostCursor.Position = UDim2.fromOffset(cx, cy)
				ghostCursor.Size = UDim2.fromOffset(22 * pulse, 22 * pulse)
				local ring = 54 + (el / 1.6) * 44
				ghostBox.Position = UDim2.fromOffset(cx - ring * 0.5, cy - ring * 0.5)
				ghostBox.Size = UDim2.fromOffset(ring, ring)
			else
				local el = (os.clock() - t0) % 2.2
				local p = math.clamp(el / 1.45, 0, 1)
				local eased = 1 - (1 - p) ^ 3
				local w = math.max(24, rect.w * eased)
				local h = math.max(24, rect.h * eased)
				ghostBox.Position = UDim2.fromOffset(rect.x, rect.y)
				ghostBox.Size = UDim2.fromOffset(w, h)
				ghostCursor.Position = UDim2.fromOffset(rect.x + w, rect.y + h)
			end
		end)
		table.insert(activeConns, animConn)
	end

	local function setPrompt(tag, title, desc, showNext)
		badge.Text = tag
		titleLbl.Text = title
		descLbl.Text = desc
		nextBtn.Visible = showNext == true
	end

	local function pulseModalBtnLater(needle, lock, onClicked)
		task.delay(0.1, function()
			if not pill.Parent then return end
			local root = board:FindFirstChild('modalOverlay') or board
			local btn, cont = findVisibleButton(root, needle, false)
			if btn then
				pulseTarget(btn)
				if lock and cont then lockSiblings(cont, btn) end
				if onClicked then
					btn.MouseButton1Click:Once(onClicked)
				end
			end
		end)
	end

	local function pulseFirstFixtureBtnLater(onClicked)
		task.delay(0.14, function()
			if not pill.Parent then return end
			local ov = board:FindFirstChild('modalOverlay')
			if not ov then return end
			for _, d in ipairs(ov:GetDescendants()) do
				if d:IsA('TextButton') and d.Visible and d.AbsoluteSize.Y >= 28 and d.AbsoluteSize.X >= 80 then
					local txt = d.Text or ''
					if txt == '' then
						local lbl = d:FindFirstChildWhichIsA('TextLabel', true)
						if lbl then txt = lbl.Text or '' end
					end
					local low = txt:lower()
					if low ~= '' and not low:find('close') and not low:find('cancel') and not low:find('accept') then
						pulseTarget(d)
						if onClicked then
							d.MouseButton1Click:Once(onClicked)
						end
						return
					end
				end
			end
		end)
	end

	nextBtn.MouseButton1Click:Connect(function()
		if step == 27 then
			goStep(28)
		elseif step == 28 then
			goStep(29)
		elseif step == 36 then
			if effectFieldIdx < #EFFECT_TOUR_FIELDS then
				effectFieldIdx += 1
				goStep(36)
			else
				goStep(37)
			end
		elseif step == 38 then
			cleanup()
			if shared and shared.openLessons then
				shared.openLessons()
			end
		end
	end)

	goStep = function(n)
		step = n
		clearPulse()
		clearLocks()
		stopGhost()
		pill.Visible = true
		setPillDock('bottom')

		if step == 1 then
			setPrompt('STEP 1', 'Open Tabs', 'Click the glowing "Tabs" button in the top bar.')
			if refs and refs.tabsBtn then pulseTarget(refs.tabsBtn) end
		elseif step == 2 then
			setPrompt('STEP 2', 'Create a New Tab', 'Click the glowing "+" button to add a fresh empty tab.')
			task.delay(0.08, function()
				if step == 2 and refs and refs.tabsScroll then
					local plus = findVisibleButton(refs.tabsScroll, '+', true)
					if plus then
						pulseTarget(plus)
						plus.MouseButton1Click:Once(function()
							if step == 2 then goStep(3) end
						end)
					end
				end
			end)
		elseif step == 3 then
			setPrompt('STEP 3', 'Name Your Tab', 'Type a name inside the glowing frame (e.g. "Tutorial") and click Accept.')
			task.delay(0.1, function()
				if step == 3 then
					local f = findNameInputFrame(board)
					if f then pulseTarget(f) end
				end
			end)
		elseif step == 4 then
			setPrompt('STEP 4', 'Right-Click the Grid', 'Right-click on the empty dark grid to open the New Window menu.')
			playFreeRectGhost(true)
		elseif step == 5 then
			setPrompt('STEP 5', 'Select "group"', 'Click the glowing "group" tile.')
			pulseModalBtnLater('group', true)
		elseif step == 6 then
			setPrompt('STEP 6', 'Draw the Group Pool', 'Click and drag on the empty grid to draw your Groups window.')
			playFreeRectGhost(false)
		elseif step == 7 then
			setPrompt('STEP 7', 'Click Accept', 'Click the glowing green Checkmark (Accept) in the top bar.')
			if refs and refs.drawOkBtn then pulseTarget(refs.drawOkBtn) end
		elseif step == 8 then
			setPrompt('STEP 8', 'Name Your Group Pool', 'Type a name in the glowing frame, click Accept, then pick a color.')
			task.delay(0.1, function()
				if step == 8 then
					local f = findNameInputFrame(board)
					if f then pulseTarget(f) end
				end
			end)
		elseif step == 9 then
			setPrompt('STEP 9', 'Open Control', 'Click the glowing "Control" button in the top bar.')
			if refs and refs.menuDropBtn then pulseTarget(refs.menuDropBtn) end
		elseif step == 10 then
			setPrompt('STEP 10', 'Select Fixtures (Way 1)', 'Click "select fixtures" in the Control menu.')
			if refs and refs.selBtn then
				pulseTarget(refs.selBtn)
				if refs.menuDrawer then lockSiblings(refs.menuDrawer, refs.selBtn) end
				refs.selBtn.MouseButton1Click:Once(function()
					if step == 10 then goStep(11) end
				end)
			end
		elseif step == 11 then
			setPrompt('STEP 11', 'Pick Fixture Type', 'Click the first fixture category that appears.')
			pulseFirstFixtureBtnLater(function() if step == 11 then goStep(12) end end)
		elseif step == 12 then
			setPrompt('STEP 12', 'Pick Main', 'Click the first fixture group ("main") that opens.')
			pulseFirstFixtureBtnLater(function() if step == 12 then goStep(13) end end)
		elseif step == 13 then
			setPrompt('STEP 13', 'Select Everything', 'Click "select everything" (or "all") to select all fixtures.')
			pulseModalBtnLater('select everything', false, function() if step == 13 then goStep(14) end end)
		elseif step == 14 then
			setPrompt('STEP 14', 'Save to Group Pool', 'Click an empty "+" slot inside your Groups pool.')
			task.delay(0.1, function()
				if step == 14 then
					local pg = refs and refs.getActivePage and refs.getActivePage()
					local p = findEmptyPlusInWindow(board, 'group', pg)
					if p then
						pulseTarget(p)
						p.MouseButton1Click:Once(function() if step == 14 then goStep(15) end end)
					end
				end
			end)
		elseif step == 15 then
			setPrompt('STEP 15', 'Accept Group', 'Click the glowing Accept checkmark at the top of the modal.')
			task.delay(0.1, function()
				if step == 15 then
					local acc = findModalAcceptBtn(board)
					if acc then
						pulseTarget(acc)
						acc.MouseButton1Click:Once(function() if step == 15 then goStep(16) end end)
					end
				end
			end)
		elseif step == 16 then
			setPrompt('STEP 16', 'Name Group 1', 'Type a name for this group inside the glowing frame and accept.')
			task.delay(0.1, function()
				if step == 16 then
					local f = findNameInputFrame(board)
					if f then pulseTarget(f) end
					local acc = findModalAcceptBtn(board)
					if acc then
						acc.MouseButton1Click:Once(function() if step == 16 then goStep(17) end end)
					end
				end
			end)
		elseif step == 17 then
			setPrompt('STEP 17', 'Open Control', 'Click the glowing "Control" button again.')
			if refs and refs.menuDropBtn then pulseTarget(refs.menuDropBtn) end
		elseif step == 18 then
			setPrompt('STEP 18', 'Clear Selections', 'Click "clear selections" to deselect all fixtures.')
			if refs and refs.clrBtn then
				pulseTarget(refs.clrBtn)
				if refs.menuDrawer then lockSiblings(refs.menuDrawer, refs.clrBtn) end
			end
		elseif step == 19 then
			setPrompt('STEP 19', 'Open Control (Way 2)', 'Click "Control" again to try the second selection method.')
			if refs and refs.menuDropBtn then pulseTarget(refs.menuDropBtn) end
		elseif step == 20 then
			setPrompt('STEP 20', 'Select Fixtures', 'Click "select fixtures".')
			if refs and refs.selBtn then
				pulseTarget(refs.selBtn)
				if refs.menuDrawer then lockSiblings(refs.menuDrawer, refs.selBtn) end
				refs.selBtn.MouseButton1Click:Once(function()
					if step == 20 then goStep(21) end
				end)
			end
		elseif step == 21 then
			setPrompt('STEP 21', 'Pick Fixture Type', 'Click the first fixture category.')
			pulseFirstFixtureBtnLater(function() if step == 21 then goStep(22) end end)
		elseif step == 22 then
			setPrompt('STEP 22', 'Pick Main', 'Click the first fixture ("main").')
			pulseFirstFixtureBtnLater(function() if step == 22 then goStep(23) end end)
		elseif step == 23 then
			setPrompt('STEP 23', 'Launch Editor', 'Click "launch editor" to pick specific fixtures/pixels!')
			pulseModalBtnLater('launch editor', false, function() if step == 23 then goStep(24) end end)
		elseif step == 24 then
			setPrompt('STEP 24', 'Accept Selection', 'Pick a couple fixtures in the editor and click Accept.')
			task.delay(0.1, function()
				if step == 24 then
					local acc = findModalAcceptBtn(board)
					if acc then
						pulseTarget(acc)
						acc.MouseButton1Click:Once(function() if step == 24 then goStep(25) end end)
					end
				end
			end)
		elseif step == 25 then
			setPrompt('STEP 25', 'Save to Empty Group Slot', 'Click an EMPTY "+" slot on your Groups pool (not Group 1).')
			task.delay(0.1, function()
				if step == 25 then
					local pg = refs and refs.getActivePage and refs.getActivePage()
					local p = findEmptyPlusInWindow(board, 'group', pg)
					if p then
						pulseTarget(p)
						p.MouseButton1Click:Once(function() if step == 25 then goStep(26) end end)
					end
				end
			end)
		elseif step == 26 then
			setPrompt('STEP 26', 'Accept & Name Group 2', 'Click Accept, then name your second group inside the glowing frame.')
			task.delay(0.1, function()
				if step == 26 then
					local acc = findModalAcceptBtn(board)
					if acc then
						pulseTarget(acc)
						acc.MouseButton1Click:Once(function()
							task.delay(0.1, function()
								if step == 26 then
									local f = findNameInputFrame(board)
									if f then pulseTarget(f) end
									local acc2 = findModalAcceptBtn(board)
									if acc2 then acc2.MouseButton1Click:Once(function() if step == 26 then goStep(27) end end) end
								end
							end)
						end)
					end
				end
			end)
		elseif step == 27 then
			local ed = board:FindFirstChild('encoderDrawer')
			if ed and ed.Visible then
				setPillDock('aboveEncoder')
				setPrompt('STEP 27', 'Try Dim on the Encoder', 'Drag the glowing "dim" slider to adjust brightness! Click Next when done.', true)
				local dimBtn = findVisibleButton(ed, 'dim', false)
				if dimBtn then pulseTarget(dimBtn) end
			else
				setPillDock('bottom')
				setPrompt('STEP 27', 'Open Encoders', 'Open Control -> "encoders" to adjust fixture attributes live.', false)
				if refs and refs.menuDropBtn then pulseTarget(refs.menuDropBtn) end
			end
		elseif step == 28 then
			setPillDock('aboveEncoder')
			setPrompt('STEP 28', 'Encoder Pages (1/6)', 'Click/Right-click "1/6": (1) Intensity, (2) Position, (3) Color, (4) Beam/Iris, (5) Gobo, (6) Focus. Click Next.', true)
			task.delay(0.1, function()
				local ed = board:FindFirstChild('encoderDrawer')
				if ed then
					local sw = findVisibleButton(ed, '1/6', false) or findVisibleButton(ed, '/6', false)
					if sw then pulseTarget(sw) end
				end
			end)
		elseif step == 29 then
			setPillDock('aboveEncoder')
			setPrompt('STEP 29', 'Close Encoder', 'Click anywhere OUTSIDE the encoder drawer to close it.')
			local bd = board:FindFirstChild('encoderBackdrop')
			if bd then
				pulseTarget(bd)
				if not bd.Visible then
					goStep(30)
				else
					local c1 = bd:GetPropertyChangedSignal('Visible'):Once(function()
						if step == 29 and not bd.Visible then goStep(30) end
					end)
					table.insert(activeConns, c1)
				end
			end
		elseif step == 30 then
			setPrompt('STEP 30', 'Right-Click for Effects', 'Right-click an empty area on the grid to create an Effects pool.')
			playFreeRectGhost(true)
		elseif step == 31 then
			setPrompt('STEP 31', 'Select "effect"', 'Click the glowing "effect" tile.')
			pulseModalBtnLater('effect', true)
		elseif step == 32 then
			setPrompt('STEP 32', 'Draw the Effect Pool', 'Click and drag on an empty area of the grid.')
			playFreeRectGhost(false)
		elseif step == 33 then
			setPrompt('STEP 33', 'Accept & Name Effect Pool', 'Click the green Checkmark (Accept), then name & color your Effects pool.')
			if refs and refs.drawOkBtn then pulseTarget(refs.drawOkBtn) end
		elseif step == 34 then
			local pg = refs and refs.getActivePage and refs.getActivePage()
			if not shared.selections or #shared.selections == 0 then
				setPrompt('STEP 34', 'Select a Group First', 'Click one of your Group tiles first, then click "+" on the Effects pool.')
				task.delay(0.12, function()
					if step == 34 then
						local gTile = findAnyGroupTileInWindow(board, pg)
						if gTile then pulseTarget(gTile) end
					end
				end)
			else
				setPrompt('STEP 34', 'Add Custom Effect', 'Click an empty "+" slot inside your Effects pool.')
				task.delay(0.12, function()
					if step == 34 then
						local p = findEmptyPlusInWindow(board, 'effect', pg)
						if p then
							pulseTarget(p)
							p.MouseButton1Click:Once(function() if step == 34 then goStep(35) end end)
						end
					end
				end)
			end
		elseif step == 35 then
			setPillDock('right')
			setPrompt('STEP 35', 'Create Custom Effect', 'Click "create custom effect" to open the Effect Editor.')
			pulseModalBtnLater('create custom effect', false, function()
				if step == 35 then effectFieldIdx = 1; goStep(36) end
			end)
		elseif step == 36 then
			setPillDock('right')
			local fld = EFFECT_TOUR_FIELDS[effectFieldIdx]
			setPrompt(`EFFECT {effectFieldIdx}/{#EFFECT_TOUR_FIELDS}`, fld.title, fld.desc, true)
			task.delay(0.08, function()
				if step == 36 then
					local ov = board:FindFirstChild('modalOverlay')
					local b = findVisibleButton(ov, fld.key, false)
					if b then
						pulseTarget(b)
						if fld.key == 'group' then
							b.MouseButton1Click:Once(function()
								task.delay(0.1, function()
									if step == 36 then
										local ov2 = board:FindFirstChild('modalOverlay')
										local csg = findVisibleButton(ov2, 'choose saved group', false)
										if csg then
											pulseTarget(csg)
											csg.MouseButton1Click:Once(function()
												setPillDock('bottom')
												setPrompt('PICK GROUP 2', 'Pick Saved Group on Grid', 'Right-click or click your 2nd Group tile on the grid, then click Accept in the top bar!', true)
												local pg = refs and refs.getActivePage and refs.getActivePage()
												local gTile = findAnyGroupTileInWindow(board, pg)
												if gTile then pulseTarget(gTile) end
											end)
										end
									end
								end)
							end)
						end
					end
				end
			end)
		elseif step == 37 then
			setPillDock('right')
			setPrompt('FINAL STEP', 'Accept & Name Your Effect', 'Click Accept in the Effect Editor, name your effect, and you are ready!')
			local acc = findModalAcceptBtn(board)
			if acc then
				pulseTarget(acc)
				acc.MouseButton1Click:Once(function()
					task.delay(0.12, function()
						if step == 37 then
							local f = findNameInputFrame(board)
							if f then pulseTarget(f) end
						end
					end)
				end)
			end
		elseif step == 38 then
			clearPulse()
			clearLocks()
			stopGhost()
			setPillDock('bottom')
			setPrompt('ALL DONE!', 'Starter Tour Complete! Continue with 45 Lessons', 'You can redo this Starter Tutorial anytime or explore all 45 interactive Lessons inside Tools -> Lessons!', true)
			nextBtn.Text = 'Open Lessons'
			exitBtn.Text = 'Done'
			exitBtn.BackgroundColor3 = common.color.tile
			exitBtn.TextColor3 = common.color.white
			tutorial.setDismissed(true)
		end
	end

	local function listen(evName, fn)
		if shared and shared.on then
			local unsub = shared.on(evName, fn)
			table.insert(activeConns, {Disconnect = unsub})
		end
	end

	listen('tutorialTabsOpened', function(isOpen)
		if step == 1 and isOpen then goStep(2) end
	end)
	listen('showfileChanged', function(op)
		if (step == 2 or step == 3) and op and op.op == 'addTab' then
			goStep(4)
		elseif step == 8 and op and op.op == 'addWindow' then
			goStep(9)
		elseif step == 33 and op and op.op == 'addWindow' then
			goStep(34)
		elseif step == 16 and op and (op.op == 'addSlot' or op.op == 'setSlot' or op.op == 'updateSlot') then
			goStep(17)
		elseif step == 26 and op and (op.op == 'addSlot' or op.op == 'setSlot' or op.op == 'updateSlot') then
			goStep(27)
		elseif step == 37 and op and (op.op == 'addSlot' or op.op == 'setSlot' or op.op == 'updateSlot') then
			goStep(38)
		end
	end)
	listen('tutorialGridPickerOpened', function()
		if step == 4 then goStep(5)
		elseif step == 30 then goStep(31) end
	end)
	listen('tutorialDrawStarted', function(kind)
		if step == 5 then goStep(6)
		elseif step == 31 then goStep(32) end
	end)
	listen('tutorialDragging', function(isDragging, hasValid)
		if step == 6 or step == 32 then
			if isDragging then
				pill.Visible = false
				ghostBox.Visible = false
				ghostCursor.Visible = false
			else
				pill.Visible = true
				if hasValid then
					if step == 6 then goStep(7) else goStep(33) end
				else
					playFreeRectGhost(false)
				end
			end
		end
	end)
	listen('tutorialDrawAccepted', function()
		if step == 7 or step == 6 then goStep(8)
		elseif step == 33 or step == 32 then
			setPrompt('STEP 33', 'Name Your Effect Pool', 'Type a name in the glowing frame, accept, and pick a color.')
			task.delay(0.1, function()
				local f = findNameInputFrame(board)
				if f then pulseTarget(f) end
			end)
		end
	end)
	listen('tutorialMenuOpened', function(isOpen)
		if not isOpen then return end
		if step == 9 then goStep(10)
		elseif step == 17 then goStep(18)
		elseif step == 19 then goStep(20)
		elseif step == 27 and refs and refs.encBtn then
			pulseTarget(refs.encBtn)
			if refs.menuDrawer then lockSiblings(refs.menuDrawer, refs.encBtn) end
		end
	end)
	listen('selectionChanged', function()
		if step == 13 and shared.selections and #shared.selections > 0 then
			goStep(14)
		elseif step == 18 and (not shared.selections or #shared.selections == 0) then
			goStep(19)
		elseif step == 24 and shared.selections and #shared.selections > 0 then
			goStep(25)
		elseif step == 34 and shared.selections and #shared.selections > 0 then
			goStep(34)
		end
	end)
	local edWatch = board:FindFirstChild('encoderDrawer')
	if edWatch then
		local cEd = edWatch:GetPropertyChangedSignal('Visible'):Connect(function()
			if step == 27 and edWatch.Visible then
				setPillDock('aboveEncoder')
				setPrompt('STEP 27', 'Try Dim on the Encoder', 'Drag the glowing "dim" slider to adjust brightness! Click Next when done.', true)
				local dimBtn = findVisibleButton(edWatch, 'dim', false)
				if dimBtn then pulseTarget(dimBtn) end
			elseif step == 29 and not edWatch.Visible then
				goStep(30)
			end
		end)
		table.insert(activeConns, cEd)
	end
	listen('encoderToggled', function()
		if step == 27 and shared.encoderOpen then
			setPillDock('aboveEncoder')
			setPrompt('STEP 27', 'Try Dim on the Encoder', 'Drag the glowing "dim" slider to adjust brightness! Click Next when done.', true)
			local ed = board:FindFirstChild('encoderDrawer')
			local dimBtn = ed and findVisibleButton(ed, 'dim', false)
			if dimBtn then pulseTarget(dimBtn) end
		elseif step == 29 and not shared.encoderOpen then
			goStep(30)
		end
	end)

	goStep(1)
end

function tutorial.runLesson(lesson, board, shared, common, refs)
	cleanup()
	if not lesson or not board or not board.Parent then return end
	if refs and refs.ensureCanvas then pcall(refs.ensureCanvas) end

	local ghostBox = Instance.new('Frame')
	ghostBox.Name = 'TutorialGhostBox'
	ghostBox.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	ghostBox.BackgroundTransparency = 0.88
	ghostBox.BorderSizePixel = 0
	makeNonBlocking(ghostBox)
	ghostBox.Visible = false
	ghostBox.ZIndex = 231
	ghostBox.Parent = board
	makeCorner(ghostBox, 12)
	makeStroke(ghostBox, Color3.new(1, 1, 1), 2.5, 0.08)
	table.insert(activeObjs, ghostBox)

	local ghostCursor = Instance.new('Frame')
	ghostCursor.Name = 'TutorialGhostCursor'
	ghostCursor.Size = UDim2.fromOffset(22, 22)
	ghostCursor.AnchorPoint = Vector2.new(0.5, 0.5)
	ghostCursor.BackgroundColor3 = Color3.new(1, 1, 1)
	ghostCursor.BorderSizePixel = 0
	makeNonBlocking(ghostCursor)
	ghostCursor.Visible = false
	ghostCursor.ZIndex = 232
	ghostCursor.Parent = board
	makeCorner(ghostCursor, 11)
	makeStroke(ghostCursor, Color3.fromRGB(80, 190, 255), 2, 0)
	table.insert(activeObjs, ghostCursor)

	local pill = Instance.new('Frame')
	pill.Name = 'TutorialPill'
	pill.AnchorPoint = Vector2.new(0.5, 1)
	pill.Position = UDim2.new(0.5, 0, 1, -24)
	pill.Size = UDim2.fromOffset(840, 126)
	pill.BackgroundColor3 = common.color.bar
	pill.BorderSizePixel = 0
	pill.Active = true
	pill.ZIndex = 235
	pill.Parent = board
	makeCorner(pill, 18)
	makeStroke(pill, Color3.new(1, 1, 1), 1.6, 0.2)
	table.insert(activeObjs, pill)

	local badge = Instance.new('TextLabel')
	badge.Position = UDim2.fromOffset(20, 12)
	badge.Size = UDim2.fromOffset(170, 22)
	badge.BackgroundColor3 = common.color.tile
	badge.BorderSizePixel = 0
	badge.FontFace = common.font.bold
	badge.TextColor3 = Color3.fromRGB(115, 210, 255)
	badge.TextSize = 12
	badge.ZIndex = 236
	badge.Parent = pill
	makeCorner(badge, 6)

	local titleLbl = Instance.new('TextLabel')
	titleLbl.Position = UDim2.fromOffset(200, 10)
	titleLbl.Size = UDim2.new(1, -220, 0, 28)
	titleLbl.BackgroundTransparency = 1
	titleLbl.FontFace = common.font.bold
	titleLbl.TextColor3 = common.color.white
	titleLbl.TextSize = 18
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
	titleLbl.ZIndex = 236
	titleLbl.Parent = pill

	local descScroll = Instance.new('ScrollingFrame')
	descScroll.Position = UDim2.fromOffset(20, 44)
	descScroll.Size = UDim2.new(1, -276, 1, -54)
	descScroll.BackgroundTransparency = 1
	descScroll.BorderSizePixel = 0
	descScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	descScroll.CanvasSize = UDim2.fromOffset(0, 0)
	descScroll.ScrollBarThickness = 4
	descScroll.ZIndex = 236
	descScroll.Parent = pill

	local descLbl = Instance.new('TextLabel')
	descLbl.Size = UDim2.new(1, -8, 0, 0)
	descLbl.AutomaticSize = Enum.AutomaticSize.Y
	descLbl.BackgroundTransparency = 1
	descLbl.FontFace = common.font.regular
	descLbl.TextColor3 = common.color.textSoft
	descLbl.TextSize = 18
	descLbl.TextWrapped = true
	descLbl.TextXAlignment = Enum.TextXAlignment.Left
	descLbl.TextYAlignment = Enum.TextYAlignment.Top
	descLbl.ZIndex = 236
	descLbl.Parent = descScroll

	local nextBtn = Instance.new('TextButton')
	nextBtn.AnchorPoint = Vector2.new(1, 1)
	nextBtn.Position = UDim2.new(1, -146, 1, -14)
	nextBtn.Size = UDim2.fromOffset(118, 36)
	nextBtn.BackgroundColor3 = common.color.white
	nextBtn.AutoButtonColor = false
	nextBtn.FontFace = common.font.bold
	nextBtn.Text = 'Next'
	nextBtn.TextColor3 = common.color.black
	nextBtn.TextSize = 14
	nextBtn.ZIndex = 236
	nextBtn.Parent = pill
	makeCorner(nextBtn, 9)

	local exitBtn = Instance.new('TextButton')
	exitBtn.AnchorPoint = Vector2.new(1, 1)
	exitBtn.Position = UDim2.new(1, -16, 1, -14)
	exitBtn.Size = UDim2.fromOffset(118, 36)
	exitBtn.BackgroundColor3 = common.color.tile
	exitBtn.AutoButtonColor = false
	exitBtn.FontFace = common.font.medium
	exitBtn.Text = 'All Lessons'
	exitBtn.TextColor3 = common.color.textSoft
	exitBtn.TextSize = 14
	exitBtn.ZIndex = 236
	exitBtn.Parent = pill
	makeCorner(exitBtn, 9)
	exitBtn.MouseButton1Click:Connect(function()
		cleanup()
		if shared and shared.openLessons then shared.openLessons() end
	end)

	local function setDock(mode)
		descScroll.CanvasPosition = Vector2.zero
		if mode == 'aboveEncoder' or mode == 'top' then
			pill.AnchorPoint = Vector2.new(0.5, 0.5)
			pill.Position = UDim2.new(0.5, 0, 0, 430)
			pill.Size = UDim2.fromOffset(840, 126)
			titleLbl.Position = UDim2.fromOffset(200, 10)
			titleLbl.Size = UDim2.new(1, -220, 0, 28)
			descScroll.Position = UDim2.fromOffset(20, 44)
			descScroll.Size = UDim2.new(1, -276, 1, -54)
			descLbl.TextSize = 18
		elseif mode == 'right' then
			pill.AnchorPoint = Vector2.new(0, 0.5)
			pill.Position = UDim2.new(0, 1296, 0.5, 0)
			pill.Size = UDim2.fromOffset(290, 440)
			titleLbl.Position = UDim2.fromOffset(18, 42)
			titleLbl.Size = UDim2.new(1, -36, 0, 32)
			descScroll.Position = UDim2.fromOffset(18, 80)
			descScroll.Size = UDim2.new(1, -36, 1, -146)
			descLbl.TextSize = 17
		else
			pill.AnchorPoint = Vector2.new(0.5, 1)
			pill.Position = UDim2.new(0.5, 0, 1, -24)
			pill.Size = UDim2.fromOffset(840, 126)
			titleLbl.Position = UDim2.fromOffset(200, 10)
			titleLbl.Size = UDim2.new(1, -220, 0, 28)
			descScroll.Position = UDim2.fromOffset(20, 44)
			descScroll.Size = UDim2.new(1, -276, 1, -54)
			descLbl.TextSize = 18
		end
	end

	local steps = lesson.steps or {}
	local idx = 1
	local animConn = nil

	local function stopGhost()
		if animConn then animConn:Disconnect(); animConn = nil end
		ghostBox.Visible = false
		ghostCursor.Visible = false
	end

	local function playGhost(isClickOnly)
		stopGhost()
		local pg = refs and refs.getActivePage and refs.getActivePage()
		local rect = findFreeGridRectPx(pg)
		if not rect then return end
		local t0 = os.clock()
		animConn = runService.RenderStepped:Connect(function()
			if not pill.Parent then return end
			ghostBox.Visible = true
			ghostCursor.Visible = true
			if isClickOnly then
				local cx, cy = rect.x + rect.w * 0.5, rect.y + rect.h * 0.5
				local el = (os.clock() - t0) % 1.6
				local pulse = (el < 0.35) and 0.75 or 1.0
				ghostCursor.Position = UDim2.fromOffset(cx, cy)
				ghostCursor.Size = UDim2.fromOffset(22 * pulse, 22 * pulse)
				local ring = 54 + (el / 1.6) * 44
				ghostBox.Position = UDim2.fromOffset(cx - ring * 0.5, cy - ring * 0.5)
				ghostBox.Size = UDim2.fromOffset(ring, ring)
			else
				local el = (os.clock() - t0) % 2.2
				local p = math.clamp(el / 1.45, 0, 1)
				local eased = 1 - (1 - p) ^ 3
				local w = math.max(24, rect.w * eased)
				local h = math.max(24, rect.h * eased)
				ghostBox.Position = UDim2.fromOffset(rect.x, rect.y)
				ghostBox.Size = UDim2.fromOffset(w, h)
				ghostCursor.Position = UDim2.fromOffset(rect.x + w, rect.y + h)
			end
		end)
		table.insert(activeConns, animConn)
	end

	local function render()
		clearPulse()
		clearLocks()
		stopGhost()
		pill.Visible = true
		if idx > #steps then
			local lp = players.LocalPlayer
			if lp then lp:SetAttribute('BlurLessonDone_' .. tostring(lesson.id), true) end
			setDock('bottom')
			badge.Text = `LESSON {lesson.num} DONE`
			titleLbl.Text = lesson.title
			descLbl.Text = 'Lesson complete! Click "Lessons Hub" to continue learning, or "Close" to keep experimenting.'
			nextBtn.Visible = true
			nextBtn.Text = 'Lessons Hub'
			exitBtn.Text = 'Close'
			exitBtn.MouseButton1Click:Once(cleanup)
			return
		end

		local st = steps[idx]
		setDock(st.dock or 'bottom')
		badge.Text = `L{lesson.num}  ({idx}/{#steps})`
		titleLbl.Text = st.title
		descLbl.Text = st.desc
		-- Only show Next on description/explanation steps! Interactive steps auto-advance when performed.
		local isExplain = (st.mode == 'explain')
		nextBtn.Visible = isExplain
		nextBtn.Text = (idx == #steps) and 'Finish' or 'Next'

		local pg = refs and refs.getActivePage and refs.getActivePage()
		if st.mode == 'right_click_grid' then
			playGhost(true)
		elseif st.mode == 'draw_window' then
			playGhost(false)
		elseif st.mode == 'win_header' then
			local hdr = findWindowHeader(board, pg, st.winKind)
			if hdr then pulseTarget(hdr) end
		elseif st.mode == 'empty_plus' then
			local p = findEmptyPlusInWindow(board, st.winKind, pg)
			if p then
				pulseTarget(p)
				p.MouseButton1Click:Once(function() idx += 1; render() end)
			end
		elseif st.mode == 'ref' and st.ref and refs and refs[st.ref] then
			local btn = refs[st.ref]
			pulseTarget(btn)
			if not st.advanceOn then
				btn.MouseButton1Click:Once(function() idx += 1; render() end)
			end
		elseif st.mode == 'modal_btn' and st.needle then
			task.delay(0.1, function()
				if not pill.Parent then return end
				local root = board:FindFirstChild('modalOverlay') or board
				local b, cont = findVisibleButton(root, st.needle, false)
				if b then
					pulseTarget(b)
					if st.lock and cont then lockSiblings(cont, b) end
					if not st.advanceOn then
						b.MouseButton1Click:Once(function() idx += 1; render() end)
					end
				else
					-- Modal not open yet: let user advance if needed
					nextBtn.Visible = true
				end
			end)
		end
	end

	nextBtn.MouseButton1Click:Connect(function()
		if idx <= #steps then
			idx += 1
			render()
		else
			cleanup()
			if shared and shared.openLessons then shared.openLessons() end
		end
	end)

	local function listen(evName, fn)
		if shared and shared.on then
			local unsub = shared.on(evName, fn)
			table.insert(activeConns, {Disconnect = unsub})
		end
	end
	listen('tutorialDragging', function(isDragging, hasValid)
		local st = steps[idx]
		if st and st.mode == 'draw_window' then
			if isDragging then
				pill.Visible = false; ghostBox.Visible = false; ghostCursor.Visible = false
			else
				pill.Visible = true
				if hasValid then idx += 1; render() else playGhost(false) end
			end
		end
	end)
	listen('tutorialWindowMenuOpened', function()
		local st = steps[idx]
		if st and st.mode == 'win_header' then idx += 1; render() end
	end)
	listen('tutorialGridPickerOpened', function()
		local st = steps[idx]
		if st and (st.mode == 'right_click_grid' or st.advanceOn == 'tutorialGridPickerOpened') then idx += 1; render() end
	end)
	listen('tutorialDrawStarted', function()
		local st = steps[idx]
		if st and st.advanceOn == 'tutorialDrawStarted' then idx += 1; render() end
	end)
	listen('tutorialDrawAccepted', function()
		local st = steps[idx]
		if st and (st.ref == 'drawOkBtn' or st.advanceOn == 'tutorialDrawAccepted') then idx += 1; render() end
	end)
	listen('tutorialMenuOpened', function(isOpen)
		local st = steps[idx]
		if isOpen and st and (st.ref == 'menuDropBtn' or st.advanceOn == 'tutorialMenuOpened') then idx += 1; render() end
	end)
	listen('tutorialTabsOpened', function(isOpen)
		local st = steps[idx]
		if isOpen and st and (st.ref == 'tabsBtn' or st.advanceOn == 'tutorialTabsOpened') then idx += 1; render() end
	end)

	render()
end

function tutorial.openLessonsHub(board, shared, common, refs, modalHost)
	cleanup()
	if not modalHost then return end
	local lessonsMod = script.Parent:FindFirstChild('TutorialLessons')
	local okL, list = pcall(require, lessonsMod)
	if not okL or type(list) ~= 'table' then
		modalHost:openAlert('lessons unavailable', 'TutorialLessons module could not be loaded')
		return
	end
	-- leave out lessons about parts that are not installed
	local usable = {}
	for _, ls in ipairs(list) do
		local ok = true
		for _, id in (ls.needs or {}) do
			ok = ok and common.parts.has(id)
		end
		if ok then table.insert(usable, ls) end
	end
	list = usable

	local lp = players.LocalPlayer
	local doneCount = 0
	for _, ls in ipairs(list) do
		if lp and lp:GetAttribute('BlurLessonDone_' .. tostring(ls.id)) == true then
			doneCount += 1
		end
	end

	local modal = modalHost:openCustom({
		title = `blur v1 lessons ({#list} interactive guides)`,
		subtitle = `Completed {doneCount}/{#list} lessons  |  Pick any lesson or redo the Starter Tour`,
		width = 960,
		height = 760,
		actions = {{kind = 'close'}},
	})
	local body = modal.body

	local topRow = Instance.new('Frame')
	topRow.Size = UDim2.new(1, 0, 0, 52)
	topRow.BackgroundTransparency = 1
	topRow.ZIndex = 7
	topRow.Parent = body

	local searchBox = Instance.new('TextBox')
	searchBox.Size = UDim2.new(1, -240, 0, 42)
	searchBox.BackgroundColor3 = common.color.tile
	searchBox.BorderSizePixel = 0
	searchBox.ClearTextOnFocus = false
	searchBox.FontFace = common.font.medium
	searchBox.PlaceholderText = 'Search 45 lessons (fader, cascade, laser, timecode, hoist, graph...)'
	searchBox.PlaceholderColor3 = common.color.textDim
	searchBox.Text = ''
	searchBox.TextColor3 = common.color.white
	searchBox.TextSize = 15
	searchBox.TextXAlignment = Enum.TextXAlignment.Left
	searchBox.ZIndex = 8
	searchBox.Parent = topRow
	makeCorner(searchBox, 10)
	makeStroke(searchBox, common.color.stroke, 1.2, 0.25)
	local pad = Instance.new('UIPadding'); pad.PaddingLeft = UDim.new(0, 14); pad.Parent = searchBox

	local redoBtn = Instance.new('TextButton')
	redoBtn.AnchorPoint = Vector2.new(1, 0)
	redoBtn.Position = UDim2.new(1, 0, 0, 0)
	redoBtn.Size = UDim2.fromOffset(226, 42)
	redoBtn.BackgroundColor3 = common.color.white
	redoBtn.AutoButtonColor = false
	redoBtn.FontFace = common.font.bold
	redoBtn.Text = 'Redo Starter Tutorial'
	redoBtn.TextColor3 = common.color.black
	redoBtn.TextSize = 14
	redoBtn.ZIndex = 8
	redoBtn.Parent = topRow
	makeCorner(redoBtn, 10)
	redoBtn.MouseButton1Click:Connect(function()
		modalHost:closeAll()
		tutorial.startInteractive(board, shared, common, refs)
	end)

	local scroll = Instance.new('ScrollingFrame')
	scroll.Position = UDim2.fromOffset(0, 56)
	scroll.Size = UDim2.new(1, 0, 1, -56)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.ScrollBarThickness = 5
	scroll.ZIndex = 7
	scroll.Parent = body
	local ll = Instance.new('UIListLayout'); ll.Padding = UDim.new(0, 8); ll.SortOrder = Enum.SortOrder.LayoutOrder; ll.Parent = scroll

	local function rebuildList()
		for _, ch in ipairs(scroll:GetChildren()) do
			if ch:IsA('GuiObject') then ch:Destroy() end
		end
		local q = (searchBox.Text or ''):lower():gsub('^%s+', ''):gsub('%s+$', '')
		local ord = 0
		local lastCat = nil
		for _, ls in ipairs(list) do
			local hay = (ls.category .. ' ' .. ls.title .. ' ' .. ls.summary .. ' ' .. ls.level):lower()
			if q == '' or hay:find(q, 1, true) then
				if ls.category ~= lastCat then
					lastCat = ls.category
					ord += 1
					local hdr = Instance.new('TextLabel')
					hdr.LayoutOrder = ord
					hdr.Size = UDim2.new(1, -10, 0, 28)
					hdr.BackgroundTransparency = 1
					hdr.FontFace = common.font.bold
					hdr.Text = string.upper(ls.category)
					hdr.TextColor3 = Color3.fromRGB(115, 210, 255)
					hdr.TextSize = 13
					hdr.TextXAlignment = Enum.TextXAlignment.Left
					hdr.ZIndex = 8
					hdr.Parent = scroll
				end

				ord += 1
				local isDone = lp and lp:GetAttribute('BlurLessonDone_' .. tostring(ls.id)) == true
				local row = Instance.new('TextButton')
				row.LayoutOrder = ord
				row.Size = UDim2.new(1, -10, 0, 68)
				row.BackgroundColor3 = common.color.tile
				row.AutoButtonColor = false
				row.Text = ''
				row.ZIndex = 8
				row.Parent = scroll
				makeCorner(row, 12)
				makeStroke(row, isDone and Color3.fromRGB(65, 195, 115) or common.color.stroke, 1.2, 0.25)

				local numLbl = Instance.new('TextLabel')
				numLbl.Position = UDim2.fromOffset(14, 14)
				numLbl.Size = UDim2.fromOffset(42, 40)
				numLbl.BackgroundColor3 = isDone and Color3.fromRGB(34, 125, 72) or common.color.bar
				numLbl.BorderSizePixel = 0
				numLbl.FontFace = common.font.bold
				numLbl.Text = isDone and 'OK' or tostring(ls.num)
				numLbl.TextColor3 = common.color.white
				numLbl.TextSize = 14
				numLbl.ZIndex = 9
				numLbl.Parent = row
				makeCorner(numLbl, 9)

				local tLbl = Instance.new('TextLabel')
				tLbl.Position = UDim2.fromOffset(70, 10)
				tLbl.Size = UDim2.new(1, -220, 0, 24)
				tLbl.BackgroundTransparency = 1
				tLbl.FontFace = common.font.bold
				tLbl.Text = ls.title
				tLbl.TextColor3 = common.color.white
				tLbl.TextSize = 16
				tLbl.TextXAlignment = Enum.TextXAlignment.Left
				tLbl.TextTruncate = Enum.TextTruncate.AtEnd
				tLbl.ZIndex = 9
				tLbl.Parent = row

				local sLbl = Instance.new('TextLabel')
				sLbl.Position = UDim2.fromOffset(70, 36)
				sLbl.Size = UDim2.new(1, -220, 0, 22)
				sLbl.BackgroundTransparency = 1
				sLbl.FontFace = common.font.regular
				sLbl.Text = ls.summary
				sLbl.TextColor3 = common.color.textSoft
				sLbl.TextSize = 13
				sLbl.TextXAlignment = Enum.TextXAlignment.Left
				sLbl.TextTruncate = Enum.TextTruncate.AtEnd
				sLbl.ZIndex = 9
				sLbl.Parent = row

				local lvLbl = Instance.new('TextLabel')
				lvLbl.AnchorPoint = Vector2.new(1, 0.5)
				lvLbl.Position = UDim2.new(1, -16, 0.5, 0)
				lvLbl.Size = UDim2.fromOffset(118, 28)
				lvLbl.BackgroundColor3 = common.color.bar
				lvLbl.BorderSizePixel = 0
				lvLbl.FontFace = common.font.semiBold
				lvLbl.Text = `{ls.level} ({#(ls.steps or {})} steps)`
				lvLbl.TextColor3 = common.color.textDim
				lvLbl.TextSize = 12
				lvLbl.ZIndex = 9
				lvLbl.Parent = row
				makeCorner(lvLbl, 7)

				row.MouseButton1Click:Connect(function()
					modalHost:closeAll()
					tutorial.runLesson(ls, board, shared, common, refs)
				end)
			end
		end
	end

	searchBox:GetPropertyChangedSignal('Text'):Connect(rebuildList)
	rebuildList()
end

function tutorial.openLanguageAndStart(board, shared, common, refs)
	cleanup()
	if not board or not board.Parent then return end

	local lp = players.LocalPlayer
	local savedLang = lp and lp:GetAttribute('BlurTutorialLang')
	if type(savedLang) == 'string' and shared and shared.locale then
		shared.locale.set(savedLang)
		tutorial.startInteractive(board, shared, common, refs)
		return
	end

	local overlay = Instance.new('Frame')
	overlay.Name = 'BlurTutorialLangOverlay'
	overlay.Size = UDim2.fromOffset(1600, 1000)
	overlay.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	overlay.BackgroundTransparency = 0.45
	overlay.BorderSizePixel = 0
	overlay.Active = true
	overlay.ZIndex = 230
	overlay.Parent = board
	activeOverlay = overlay

	local card = Instance.new('Frame')
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(760, 480)
	card.BackgroundColor3 = common.color.bar
	card.BorderSizePixel = 0
	card.ZIndex = 231
	card.Parent = overlay
	makeCorner(card, 24)
	makeStroke(card, common.color.strokeBright, 1.8, 0.1)

	local title = Instance.new('TextLabel')
	title.Position = UDim2.fromOffset(32, 26)
	title.Size = UDim2.new(1, -64, 0, 38)
	title.BackgroundTransparency = 1
	title.FontFace = common.font.bold
	title.Text = 'Choose Your Language'
	title.TextColor3 = common.color.white
	title.TextSize = 26
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.ZIndex = 232
	title.Parent = card

	local sub = Instance.new('TextLabel')
	sub.Position = UDim2.fromOffset(32, 66)
	sub.Size = UDim2.new(1, -64, 0, 26)
	sub.BackgroundTransparency = 1
	sub.FontFace = common.font.regular
	sub.Text = 'Client-only setting. It only changes the UI and tutorial for you.'
	sub.TextColor3 = common.color.textSoft
	sub.TextSize = 15
	sub.TextXAlignment = Enum.TextXAlignment.Left
	sub.ZIndex = 232
	sub.Parent = card

	local gridWrap = Instance.new('Frame')
	gridWrap.Position = UDim2.fromOffset(32, 112)
	gridWrap.Size = UDim2.new(1, -64, 1, -190)
	gridWrap.BackgroundTransparency = 1
	gridWrap.ZIndex = 232
	gridWrap.Parent = card

	local gl = Instance.new('UIGridLayout')
	gl.CellSize = UDim2.fromOffset(220, 52)
	gl.CellPadding = UDim2.fromOffset(14, 14)
	gl.SortOrder = Enum.SortOrder.LayoutOrder
	gl.Parent = gridWrap

	local langs = (shared and shared.locale and shared.locale.langs) or { en = { name = 'english' } }
	local order = {'en', 'es', 'ru', 'hi', 'ro', 'zh', 'pt', 'de', 'tr', 'id', 'nl'}
	for i, code in ipairs(order) do
		local info = langs[code]
		if info then
			local b = Instance.new('TextButton')
			b.LayoutOrder = i
			b.BackgroundColor3 = common.color.tile
			b.AutoButtonColor = false
			b.FontFace = common.font.semiBold
			b.Text = string.upper(code) .. '  -  ' .. tostring(info.name)
			b.TextColor3 = common.color.white
			b.TextSize = 15
			b.ZIndex = 233
			b.Parent = gridWrap
			makeCorner(b, 12)
			makeStroke(b, common.color.stroke, 1.2, 0.25)
			b.MouseButton1Click:Connect(function()
				if lp then lp:SetAttribute('BlurTutorialLang', code) end
				if shared and shared.locale then shared.locale.set(code) end
				tutorial.startInteractive(board, shared, common, refs)
			end)
		end
	end

	local skipBtn = Instance.new('TextButton')
	skipBtn.AnchorPoint = Vector2.new(1, 1)
	skipBtn.Position = UDim2.new(1, -32, 1, -24)
	skipBtn.Size = UDim2.fromOffset(200, 38)
	skipBtn.BackgroundColor3 = common.color.tile
	skipBtn.AutoButtonColor = false
	skipBtn.FontFace = common.font.medium
	skipBtn.Text = 'Skip & Don\'t show again'
	skipBtn.TextColor3 = common.color.textSoft
	skipBtn.TextSize = 14
	skipBtn.ZIndex = 233
	skipBtn.Parent = card
	makeCorner(skipBtn, 10)
	skipBtn.MouseButton1Click:Connect(function()
		tutorial.setDismissed(true)
		cleanup()
	end)
end

return tutorial
