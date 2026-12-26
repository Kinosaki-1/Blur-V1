--[[
  the unified modal/popup host used by every menu, alert, confirm, text input, number
  slider, color picker, and grid picker in blur v1 , automatically keeps menus clean
  without bloated subtitles and injects the '?' help button that opens localized docs
]]
local userInput = game:GetService('UserInputService')
local players = game:GetService('Players')
local contextAction = game:GetService('ContextActionService')
local runService = game:GetService('RunService')

local modals = {}

local common = nil
local shared = nil

local linkedHosts = {}
local isDuplicateFn = nil
local sharedStack = {}
local activeOwner = nil
local mirrorHeartbeatConn = nil
local mirrorAccum = 0

local function lt(s)
	if type(s) ~= 'string' then return s end
	if shared and shared.locale and shared.locale.t then
		return shared.locale.t(s)
	end
	return s
end

local function isUnifiedMode()
	return #linkedHosts > 1 and isDuplicateFn ~= nil and isDuplicateFn() == true
end

local function getEffectiveStack(host)
	if isUnifiedMode() then
		return sharedStack
	end
	return host._localStack
end

local function refreshMirrors()
	if not isUnifiedMode() then
		for _, h in linkedHosts do
			if h.mirrorLayer then
				h.mirrorLayer:ClearAllChildren()
				h.mirrorLayer.Visible = false
			end
			if h.handoffBtn then
				h.handoffBtn.Visible = false
			end
		end
		return
	end
	local top = sharedStack[#sharedStack]
	for _, h in linkedHosts do
		if h == activeOwner or not top then
			if h.mirrorLayer then
				h.mirrorLayer:ClearAllChildren()
				h.mirrorLayer.Visible = false
			end
			if h.handoffBtn then
				h.handoffBtn.Visible = false
			end
		else
			if h.mirrorLayer and top.holder and top.holder.Parent then
				h.mirrorLayer:ClearAllChildren()
				local ok, cloned = pcall(function()
					return top.holder:Clone()
				end)
				if ok and cloned then
					cloned.Visible = true
					cloned.Parent = h.mirrorLayer
				end
				h.mirrorLayer.Visible = true
			end
			if h.handoffBtn then
				h.handoffBtn.Visible = true
			end
		end
	end
end

local function ensureMirrorLoop()
	if mirrorHeartbeatConn then return end
	mirrorHeartbeatConn = runService.Heartbeat:Connect(function(dt)
		if not isUnifiedMode() or #sharedStack == 0 then
			mirrorAccum = 0
			return
		end
		local top = sharedStack[#sharedStack]
		local interval = (top and top.hasViewport) and 0.55 or 0.16
		mirrorAccum += dt
		if mirrorAccum >= interval then
			mirrorAccum = 0
			refreshMirrors()
		end
	end)
end

local function syncLinkedVisibility(skipAnim)
	if isUnifiedMode() then
		local hasAny = #sharedStack > 0
		for _, h in linkedHosts do
			h.stack = sharedStack
			if h._applyOverlayVisibility then
				h._applyOverlayVisibility(hasAny, skipAnim, h == activeOwner)
			end
		end
		refreshMirrors()
	else
		for _, h in linkedHosts do
			h.stack = h._localStack
			if h._applyOverlayVisibility then
				h._applyOverlayVisibility(#h._localStack > 0, skipAnim, true)
			end
		end
		refreshMirrors()
	end
end

local function handoffToHost(targetHost)
	if not isUnifiedMode() or #sharedStack == 0 or activeOwner == targetHost then return end
	activeOwner = targetHost
	for _, entry in sharedStack do
		if entry.holder and entry.holder.Parent then
			entry.holder.Parent = targetHost.overlay
		end
	end
	syncLinkedVisibility(true)
end

function modals.setLinkedHosts(hostsList, dupCheckFn)
	linkedHosts = hostsList or {}
	isDuplicateFn = dupCheckFn
	for _, h in linkedHosts do
		h.stack = isUnifiedMode() and sharedStack or h._localStack
	end
	ensureMirrorLoop()
	syncLinkedVisibility(true)
end

function modals.syncDisplayMode()

	while #sharedStack > 0 do
		if activeOwner then
			activeOwner:closeTop(true)
		else
			local top = table.remove(sharedStack)
			if top and top.cleanup then pcall(top.cleanup) end
			if top and top.holder then top.holder:Destroy() end
		end
	end
	for _, h in linkedHosts do
		while #h._localStack > 0 do
			h:closeTop(true)
		end
		h.stack = isUnifiedMode() and sharedStack or h._localStack
	end
	syncLinkedVisibility(true)
end

local movementLocked = false
local hostLocks = setmetatable({}, {__mode = 'k'})
local savedWalkSpeed = nil
local respawnConn = nil

local function setMovementSink(on)
	if on then
		contextAction:BindActionAtPriority('blurMovementLock', function()

			if userInput:GetFocusedTextBox() then
				return Enum.ContextActionResult.Pass
			end
			return Enum.ContextActionResult.Sink
		end, false, 5000, Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S,
			Enum.KeyCode.D, Enum.KeyCode.Space)
	else
		contextAction:UnbindAction('blurMovementLock')
	end
end

local function setMovementLocked(locked)
	if locked == movementLocked then return end
	movementLocked = locked
	local player = players.LocalPlayer
	if not player then return end

	local ok = pcall(function()
		local ps = player:FindFirstChild('PlayerScripts')
		local pm = ps and ps:FindFirstChild('PlayerModule')
		if not pm then return end
		local controls = require(pm):GetControls()
		if locked then
			controls:Disable()
		else
			controls:Enable()
		end
	end)
	if not ok then
		warn("[blur kit] [client]: couldn't toggle the default control module lock")
	end

	local okSink = pcall(setMovementSink, locked)
	if not okSink then
		warn("[blur kit] [client]: couldn't toggle the movement key sink")
	end

	if respawnConn then
		respawnConn:Disconnect()
		respawnConn = nil
	end
	local function currentHumanoid()
		local char = player.Character
		return char and char:FindFirstChildWhichIsA('Humanoid')
	end
	if locked then
		local hum = currentHumanoid()
		if hum then
			savedWalkSpeed = hum.WalkSpeed
			hum.WalkSpeed = 0
		end
		respawnConn = player.CharacterAdded:Connect(function(char)
			local newHum = char:WaitForChild('Humanoid', 5)
			if newHum and movementLocked then
				if savedWalkSpeed == nil then
					savedWalkSpeed = newHum.WalkSpeed
				end
				newHum.WalkSpeed = 0
			end
		end)
	else
		local hum = currentHumanoid()
		if hum and savedWalkSpeed ~= nil then
			hum.WalkSpeed = savedWalkSpeed
		end
		savedWalkSpeed = nil
	end
end

local function refreshMovementLock()
	local any = false
	for _, wants in hostLocks do
		if wants then
			any = true
			break
		end
	end
	setMovementLocked(any)
end

function modals.init(sharedMod, commonMod)
	shared = sharedMod
	common = commonMod
end

local function makeCorner(parent, r)
	local c = Instance.new('UICorner')
	c.CornerRadius = UDim.new(0, r or 14)
	c.Parent = parent
	return c
end

local function makeStroke(parent, col, thick, trans)
	local s = Instance.new('UIStroke')
	s.Color = col or common.color.stroke
	s.Thickness = thick or 2
	s.Transparency = trans or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	s.Parent = parent
	return s
end

function modals.newHost(board, onModalStateChange)
	local localStack = {}
	local host = {
		board = board,
		_localStack = localStack,
		stack = localStack,
		onChange = onModalStateChange,
	}

	local overlay = Instance.new('Frame')
	overlay.Name = 'modalOverlay'
	overlay.Size = UDim2.fromOffset(1600, 1000)
	overlay.BackgroundColor3 = common.color.black
	overlay.BackgroundTransparency = 1
	overlay.BorderSizePixel = 0
	overlay.Visible = false
	overlay.ZIndex = 100
	overlay.Active = true
	overlay.Parent = board
	host.overlay = overlay

	local overlayShield = Instance.new('TextButton')
	overlayShield.Name = 'overlayShield'
	overlayShield.Size = UDim2.fromScale(1, 1)
	overlayShield.BackgroundTransparency = 1
	overlayShield.Text = ''
	overlayShield.AutoButtonColor = false
	overlayShield.ZIndex = 100
	overlayShield.Parent = overlay

	local mirrorLayer = Instance.new('Frame')
	mirrorLayer.Name = 'modalMirror'
	mirrorLayer.Size = UDim2.fromOffset(1600, 1000)
	mirrorLayer.BackgroundTransparency = 1
	mirrorLayer.BorderSizePixel = 0
	mirrorLayer.Visible = false
	mirrorLayer.ZIndex = 101
	mirrorLayer.Parent = overlay
	host.mirrorLayer = mirrorLayer

	local handoffBtn = Instance.new('TextButton')
	handoffBtn.Name = 'modalHandoff'
	handoffBtn.Size = UDim2.fromScale(1, 1)
	handoffBtn.BackgroundTransparency = 1
	handoffBtn.Text = ''
	handoffBtn.AutoButtonColor = false
	handoffBtn.Visible = false
	handoffBtn.ZIndex = 300
	handoffBtn.Parent = overlay
	host.handoffBtn = handoffBtn

	handoffBtn.MouseEnter:Connect(function()
		if not userInput:GetFocusedTextBox() then
			handoffToHost(host)
		end
	end)
	handoffBtn.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1
			or inp.UserInputType == Enum.UserInputType.MouseButton2
			or inp.UserInputType == Enum.UserInputType.Touch then
			handoffToHost(host)
		end
	end)

	function host._applyOverlayVisibility(hasAny, skipAnim, isOwner)
		local st = getEffectiveStack(host)
		if isOwner then
			for i, entry in st do
				if entry.holder and entry.holder.Parent then
					entry.holder.Visible = (i == #st)
				end
			end
		end
		if hasAny then
			overlay.Visible = true
			if skipAnim then
				overlay.BackgroundTransparency = 0.22
			else
				common.tween(overlay, 0.14, {BackgroundTransparency = 0.22})
			end
		else
			if skipAnim then
				overlay.BackgroundTransparency = 1
				overlay.Visible = false
			else
				local tw = common.tween(overlay, 0.12, {BackgroundTransparency = 1})
				tw.Completed:Once(function()
					if #getEffectiveStack(host) == 0 then
						overlay.Visible = false
					end
				end)
			end
		end

		local needLock = false
		for _, entry in st do
			if entry.lockMovement then
				needLock = true
				break
			end
		end
		hostLocks[host] = needLock
		refreshMovementLock()
		if host.onChange then
			host.onChange(hasAny)
		end
	end

	local function refreshVisibility(skipAnim)
		if isUnifiedMode() then
			syncLinkedVisibility(skipAnim)
		else
			host.stack = host._localStack
			host._applyOverlayVisibility(#host._localStack > 0, skipAnim, true)
		end
	end

	function host:hasOpenModal()
		return #getEffectiveStack(self) > 0
	end

	function host:getTopTitle()
		local st = getEffectiveStack(self)
		local top = st[#st]
		return top and (top.tag or top.title) or nil
	end

	function host:closeTop(skipAnim)
		local st = getEffectiveStack(self)
		local top = table.remove(st)
		if not top then return end

		local focused = userInput:GetFocusedTextBox()
		if focused and focused:IsDescendantOf(top.holder) then
			focused:ReleaseFocus()
		end
		if top.cleanup then
			pcall(top.cleanup)
		end
		if skipAnim or not top.box then
			top.holder:Destroy()
		else
			local box = top.box
			local origSize = box.Size
			box.Active = false
			common.tween(box, 0.10, {
				Size = UDim2.fromOffset(math.floor(origSize.X.Offset * 0.94), math.floor(origSize.Y.Offset * 0.94)),
			})
			task.delay(0.11, function()
				if top.holder and top.holder.Parent then
					top.holder:Destroy()
				end
			end)
		end
		if isUnifiedMode() and #sharedStack == 0 then
			activeOwner = nil
		end
		refreshVisibility(skipAnim)
	end

	function host:closeAll()
		local st = getEffectiveStack(self)
		while #st > 0 do
			self:closeTop(true)
		end
	end

	function host:openCustom(opts)
		local width = opts.width or 968
		local height = opts.height or 670
		local st = getEffectiveStack(self)
		if isUnifiedMode() then
			if activeOwner ~= self then
				activeOwner = self
				for _, existing in sharedStack do
					if existing.holder and existing.holder.Parent then
						existing.holder.Parent = overlay
					end
				end
			end
			self.stack = sharedStack
		else
			self.stack = self._localStack
		end
		local holder = Instance.new('Frame')
		holder.Name = 'modalHolder'
		holder.Size = UDim2.fromOffset(1600, 1000)
		holder.BackgroundTransparency = 1
		holder.ZIndex = 101 + #st * 5
		holder.Parent = overlay

		if opts.closeOnOutside == true then
			local openedAt = os.clock()
			local outsideBtn = Instance.new('TextButton')
			outsideBtn.Name = 'outsideCloseCatcher'
			outsideBtn.Size = UDim2.fromScale(1, 1)
			outsideBtn.BackgroundTransparency = 1
			outsideBtn.Text = ''
			outsideBtn.AutoButtonColor = false
			outsideBtn.Selectable = false
			outsideBtn.Active = true
			outsideBtn.ZIndex = 1
			outsideBtn.Parent = holder
			local function tryOutsideDismiss()
				if (os.clock() - openedAt) < 0.08 then return end
				host:closeTop()
			end
			outsideBtn.MouseButton1Click:Connect(tryOutsideDismiss)
			outsideBtn.MouseButton2Click:Connect(tryOutsideDismiss)
		end

		local box = Instance.new('Frame')
		box.Name = 'box'
		box.AnchorPoint = Vector2.new(0.5, 0.5)
		box.Position = UDim2.fromOffset(800, 504)
		box.Size = UDim2.fromOffset(width, height)
		box.BackgroundColor3 = common.color.modal
		box.BorderSizePixel = 0
		box.ClipsDescendants = true
		box.Active = true
		box.ZIndex = 2
		box.Parent = holder
		makeCorner(box, 18)
		makeStroke(box, common.color.stroke, 2, 0.14)

		local actions = opts.actions
		if actions == nil and opts.noClose ~= true then
			actions = {{kind = 'close'}}
		elseif type(actions) == 'table' then
			actions = table.clone(actions)
		end
		local effHelpKey = opts.helpKey
		if not effHelpKey and not opts.noHelp and not opts.keepSubtitle and opts.title then
			local tl = string.lower(tostring(opts.title))
			if tl:find('cascade', 1, true) or tl:find('ripple', 1, true) or tl:find('emitter', 1, true) then effHelpKey = 'cascade3d'
			elseif tl:find('node', 1, true) or tl:find('visual', 1, true) or tl:find('gif', 1, true) or tl:find('display', 1, true) then effHelpKey = 'nodegraph'
			elseif tl:find('audio', 1, true) or tl:find('song', 1, true) or tl:find('speaker', 1, true) or tl:find('eq', 1, true) or tl:find('filter', 1, true) then effHelpKey = 'audio'
			elseif tl:find('drone', 1, true) then effHelpKey = 'drones'
			elseif tl:find('cam', 1, true) then effHelpKey = 'cams'
			elseif tl:find('macro', 1, true) or tl:find('crowd', 1, true) then effHelpKey = 'macros'
			elseif tl:find('manage', 1, true) or tl:find('security', 1, true) or tl:find('whitelist', 1, true) or tl:find('role', 1, true) then effHelpKey = 'management'
			elseif tl:find('laser', 1, true) then effHelpKey = 'lasers'
			elseif tl:find('gobo', 1, true) or tl:find('iris', 1, true) then effHelpKey = 'gobos'
			elseif tl:find('texture', 1, true) then effHelpKey = 'textures'
			elseif tl:find('pyro', 1, true) or tl:find('firework', 1, true) then effHelpKey = 'pyro'
			elseif tl:find('hoist', 1, true) then effHelpKey = 'hoists'
			elseif tl:find('step', 1, true) then effHelpKey = 'steps'
			elseif tl:find('fader', 1, true) or tl:find('playback', 1, true) or tl:find('cue', 1, true) or tl:find('showfile', 1, true) or tl:find('show file', 1, true) or tl:find('timecode', 1, true) then effHelpKey = 'faders'
			elseif tl:find('color', 1, true) or tl:find('spectrum', 1, true) then effHelpKey = 'color_spectrum'
			elseif tl:find('group', 1, true) then effHelpKey = 'groups'
			elseif tl:find('select', 1, true) or tl:find('layout', 1, true) then effHelpKey = 'select'
			elseif tl:find('effect', 1, true) or tl:find('curve', 1, true) or tl:find('pixel', 1, true) then effHelpKey = 'effects'
			elseif tl:find('stomp', 1, true) or tl:find('park', 1, true) or tl:find('trick', 1, true) then effHelpKey = 'tricks'
			elseif tl:find('follow', 1, true) or tl:find('encoder', 1, true) or tl:find('position', 1, true) then effHelpKey = 'encoders'
			elseif tl:find('window', 1, true) or tl:find('page', 1, true) or tl:find('tab', 1, true) then effHelpKey = 'canvas'
			end
		end
		if effHelpKey and type(actions) == 'table' then
			local hasHelp = false
			for _, a in actions do
				if a.kind == 'help' then hasHelp = true; break end
			end
			if not hasHelp then
				table.insert(actions, {kind = 'help', onClick = function() host:openHelp(effHelpKey) end})
			end
		end
		local actReserveW = (actions and #actions > 0) and (#actions * 52 + 16) or 0

		local headerH = 0
		if opts.title then
			local titleLbl = Instance.new('TextLabel')
			titleLbl.Name = 'title'
			titleLbl.Position = UDim2.fromOffset(28, 20)
			titleLbl.Size = UDim2.fromOffset(math.max(180, width - 56 - actReserveW), 38)
			titleLbl.BackgroundTransparency = 1
			titleLbl.FontFace = opts.dimTitle and common.font.medium or common.font.bold
			titleLbl.RichText = true
			titleLbl.Text = common.theme.titleCase(lt(opts.title))
			titleLbl.TextColor3 = opts.dimTitle and common.color.textDim or common.color.text
			titleLbl.TextSize = opts.dimTitle and 24 or 28
			titleLbl.TextXAlignment = Enum.TextXAlignment.Left
			titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
			titleLbl.ZIndex = 3
			titleLbl.Parent = box

			headerH = 72
			if opts.subtitle and opts.keepSubtitle then
				local subLbl = Instance.new('TextLabel')
				subLbl.Name = 'subtitle'
				subLbl.Position = UDim2.fromOffset(28, 58)
				subLbl.Size = UDim2.fromOffset(math.max(180, width - 56 - actReserveW), 26)
				subLbl.BackgroundTransparency = 1
				subLbl.FontFace = common.font.regular
				subLbl.RichText = true
				subLbl.Text = lt(opts.subtitle)
				subLbl.TextColor3 = common.color.textDim
				subLbl.TextSize = 17
				subLbl.TextXAlignment = Enum.TextXAlignment.Left
				subLbl.TextTruncate = Enum.TextTruncate.AtEnd
				subLbl.ZIndex = 3
				subLbl.Parent = box
				headerH = 94
			end

			if opts.divider ~= false then
				local div = Instance.new('Frame')
				div.Name = 'divider'
				div.Position = UDim2.fromOffset(24, headerH)
				div.Size = UDim2.fromOffset(width - 48, 1)
				div.BackgroundColor3 = common.color.strokeDim
				div.BackgroundTransparency = 0.25
				div.BorderSizePixel = 0
				div.ZIndex = 3
				div.Parent = box
				headerH += 14
			end
		elseif actions and #actions > 0 then
			headerH = 68
		end

		local body = Instance.new('Frame')
		body.Name = 'body'
		body.Position = UDim2.fromOffset(26, headerH)
		body.Size = UDim2.fromOffset(width - 52, height - headerH - 22)
		body.BackgroundTransparency = 1
		body.ZIndex = 3
		body.Parent = box

		local pillButtons = {}
		if actions and #actions > 0 then
			local stepW = 30
			local bar = Instance.new('Frame')
			bar.Name = 'actionBar'
			bar.AnchorPoint = Vector2.new(1, 0)
			bar.Position = UDim2.new(1, -22, 0, 22)
			bar.Size = UDim2.fromOffset(math.max(24, #actions * stepW - 6), 28)
			bar.BackgroundTransparency = 1
			bar.ZIndex = 8
			bar.Parent = box

			local tip = Instance.new('TextLabel')
			tip.Name = 'tooltip'
			tip.AnchorPoint = Vector2.new(1, 0)
			tip.Position = UDim2.new(1, -22, 0, 52)
			tip.Size = UDim2.fromOffset(220, 20)
			tip.BackgroundTransparency = 1
			tip.FontFace = common.font.medium
			tip.Text = ''
			tip.TextColor3 = common.color.textDim
			tip.TextSize = 13
			tip.TextXAlignment = Enum.TextXAlignment.Right
			tip.Visible = false
			tip.ZIndex = 9
			tip.Parent = box

			local ordered = {}
			local acceptAct, closeAct = nil, nil
			for _, a in actions do
				if a.kind == 'close' and not closeAct then
					closeAct = a
				elseif a.kind == 'accept' and not acceptAct then
					acceptAct = a
				else
					table.insert(ordered, a)
				end
			end
			if acceptAct then table.insert(ordered, acceptAct) end
			if closeAct then table.insert(ordered, closeAct) end

			for i, act in ordered do
				local isTraffic = (act.kind == 'close' or act.kind == 'accept')
				local dotSize = isTraffic and 22 or 26
				local btn = Instance.new('TextButton')
				btn.Name = act.name or act.kind or tostring(i)
				btn.Position = UDim2.fromOffset((i - 1) * stepW, math.floor((28 - dotSize) * 0.5))
				btn.Size = UDim2.fromOffset(dotSize, dotSize)
				if act.kind == 'close' then
					btn.BackgroundColor3 = Color3.fromRGB(255, 95, 87)
				elseif act.kind == 'accept' then
					btn.BackgroundColor3 = Color3.fromRGB(40, 200, 64)
				else
					btn.BackgroundColor3 = common.color.tile
				end
				btn.AutoButtonColor = false
				btn.FontFace = common.font.bold
				btn.Text = ''
				btn.TextSize = 14
				btn.ZIndex = 8
				btn.Parent = bar
				makeCorner(btn, 999)
				local bStroke = makeStroke(
					btn,
					isTraffic and Color3.fromRGB(255, 255, 255) or common.color.stroke,
					1.5,
					isTraffic and 0.65 or 0.2
				)

				local tipText = act.tooltip
				local iconHolder = nil
				if act.kind == 'close' then
					iconHolder = common.makeIcon(btn, 'x', 11, Color3.fromRGB(38, 10, 8), 9)
					tipText = tipText or 'exit'
				elseif act.kind == 'accept' then
					iconHolder = common.makeIcon(btn, 'check', 12, Color3.fromRGB(8, 36, 12), 9)
					tipText = tipText or 'accept'
				elseif act.kind == 'help' then
					btn.Text = '?'
					btn.TextSize = 14
					btn.TextColor3 = common.color.text
					tipText = tipText or 'help'
				elseif act.kind == 'search' then
					iconHolder = common.makeIcon(btn, 'search', 13, common.color.white, 9)
					tipText = tipText or 'select'
				elseif act.kind == 'play' then
					iconHolder = common.makeIcon(btn, 'play', 13, common.color.white, 9)
					tipText = tipText or 'preview'
				else
					btn.Text = act.icon or '•'
					btn.TextColor3 = act.color or common.color.text
				end
				if iconHolder then
					iconHolder.AnchorPoint = Vector2.new(0.5, 0.5)
					iconHolder.Position = UDim2.fromScale(0.5, 0.5)
					if isTraffic and iconHolder:IsA('ImageLabel') then
						iconHolder.ImageTransparency = 0.55
					end
				end

				btn.MouseEnter:Connect(function()
					bStroke.Transparency = isTraffic and 0.15 or 0
					if iconHolder and isTraffic and iconHolder:IsA('ImageLabel') then
						iconHolder.ImageTransparency = 0
					end
					local txt = act.getTooltip and act.getTooltip() or tipText
					if txt and #txt > 0 then
						tip.Text = lt(txt)
						tip.Visible = true
					end
				end)
				btn.MouseLeave:Connect(function()
					bStroke.Transparency = isTraffic and 0.65 or 0.2
					if iconHolder and isTraffic and iconHolder:IsA('ImageLabel') then
						iconHolder.ImageTransparency = 0.55
					end
					tip.Visible = false
				end)

				btn.MouseButton1Click:Connect(function()
					if act.onClick then
						act.onClick(btn)
					elseif act.kind == 'close' then
						if opts.onClose then opts.onClose() end
						host:closeTop()
					end
				end)

				pillButtons[btn.Name] = btn
			end
		end

		local entry
		entry = {
			title = opts.title and string.lower(tostring(opts.title)) or '',
			tag = opts.tag and string.lower(tostring(opts.tag)) or nil,
			holder = holder,
			box = box,
			body = body,
			buttons = pillButtons,
			cleanup = opts.cleanup,
			lockMovement = opts.lockMovement == true,
			hasViewport = opts.lockMovement == true,
			close = function(skipAnim)
				local curSt = getEffectiveStack(host)
				local idx = table.find(curSt, entry)
				if not idx then return end
				if idx == #curSt then
					host:closeTop(skipAnim)
				else
					table.remove(curSt, idx)
					local focused = userInput:GetFocusedTextBox()
					if focused and focused:IsDescendantOf(entry.holder) then
						focused:ReleaseFocus()
					end
					if entry.cleanup then
						pcall(entry.cleanup)
					end
					if entry.holder and entry.holder.Parent then
						entry.holder:Destroy()
					end
					refreshVisibility(true)
				end
			end,
		}
		table.insert(st, entry)
		refreshVisibility(opts.noAnim)

		if not opts.noAnim then
			box.Size = UDim2.fromOffset(width * 0.96, height * 0.96)
			common.tween(box, 0.14, {Size = UDim2.fromOffset(width, height)})
		end

		return entry
	end

	function host:openAlert(title, subtitle, onClose)
		return self:openCustom({
			title = title,
			subtitle = subtitle,
			keepSubtitle = true,
			width = 760,
			height = 176,
			divider = false,
			onClose = onClose,
		})
	end

	function host:openWait(title, subtitle)
		return self:openCustom({
			title = title or 'one moment',
			subtitle = subtitle or 'waiting for an answer from the server',
			keepSubtitle = true,
			width = 760,
			height = 176,
			divider = false,
			noClose = true,
			actions = {},
		})
	end

	function host:openMenu(title, subtitle, options, onClose, lockMovement, keepSub)
		options = options or {}
		local normalOpts, dangerOpts = {}, {}
		for _, opt in ipairs(options) do
			if opt.danger then
				table.insert(dangerOpts, opt)
			else
				table.insert(normalOpts, opt)
			end
		end

		local cols = (#normalOpts <= 1) and 1 or 2
		local tileH = 66
		local tileGap = 12
		local gridRows = (#normalOpts > 0) and math.ceil(#normalOpts / cols) or 0
		local gridH = (gridRows > 0) and (gridRows * tileH + (gridRows - 1) * tileGap) or 0
		local dangerH = (#dangerOpts > 0) and (#dangerOpts * 56 + (#dangerOpts - 1) * 10 + (gridH > 0 and 18 or 0)) or 0
		local contentH = gridH + dangerH
		local modalH = math.clamp(158 + contentH, 230, 720)

		local modal = self:openCustom({
			title = title,
			subtitle = keepSub and subtitle or nil,
			keepSubtitle = keepSub == true,
			width = 760,
			height = modalH,
			onClose = onClose,
			lockMovement = lockMovement == true,
		})

		local scroll = Instance.new('ScrollingFrame')
		scroll.Size = UDim2.fromScale(1, 1)
		scroll.BackgroundTransparency = 1
		scroll.BorderSizePixel = 0
		scroll.ScrollBarThickness = 5
		scroll.ScrollBarImageColor3 = common.color.scroll
		scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		scroll.CanvasSize = UDim2.fromOffset(0, 0)
		scroll.ZIndex = 4
		scroll.Parent = modal.body

		local yCursor = 2

		if #normalOpts > 0 then
			local bodyW = 760 - 52 - 10
			local tileW = (cols == 1) and bodyW or math.floor((bodyW - tileGap) / 2)
			for idx, opt in ipairs(normalOpts) do
				local r = math.floor((idx - 1) / cols)
				local c = (idx - 1) % cols
				local isLastOdd = (cols == 2 and idx == #normalOpts and (#normalOpts % 2 == 1))
				local w = isLastOdd and bodyW or tileW

				local card = Instance.new('TextButton')
				card.Name = opt.label or tostring(idx)
				card.Position = UDim2.fromOffset(c * (tileW + tileGap), yCursor + r * (tileH + tileGap))
				card.Size = UDim2.fromOffset(w, tileH)
				card.BackgroundColor3 = common.color.tile
				card.AutoButtonColor = false
				card.Text = ''
				card.BorderSizePixel = 0
				card.ZIndex = 5
				card.Parent = scroll
				makeCorner(card, 14)
				local st = makeStroke(card, common.color.stroke, 1.5, 0.28)

				local lbl = Instance.new('TextLabel')
				lbl.Name = 'label'
				lbl.Position = UDim2.fromOffset(20, 0)
				lbl.Size = UDim2.new(1, -40, 1, 0)
				lbl.BackgroundTransparency = 1
				lbl.FontFace = common.font.semiBold
				lbl.RichText = true
				lbl.Text = common.theme.titleCase(lt(opt.label))
				lbl.TextColor3 = common.color.text
				lbl.TextSize = 21
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.TextTruncate = Enum.TextTruncate.AtEnd
				lbl.ZIndex = 6
				lbl.Parent = card

				card.MouseEnter:Connect(function()
					common.tween(card, 0.10, {BackgroundColor3 = common.color.tileHover})
					st.Color = common.color.accent
					st.Transparency = 0
				end)
				card.MouseLeave:Connect(function()
					common.tween(card, 0.10, {BackgroundColor3 = common.color.tile})
					st.Color = common.color.stroke
					st.Transparency = 0.28
				end)
				card.MouseButton1Click:Connect(function()
					if opt.keepOpen ~= true then
						host:closeTop()
					end
					if opt.onClick then
						opt.onClick()
					end
				end)
			end
			yCursor += gridH + 16
		end

		for dIdx, opt in ipairs(dangerOpts) do
			local bar = Instance.new('TextButton')
			bar.Name = opt.label or ('danger_' .. tostring(dIdx))
			bar.Position = UDim2.fromOffset(0, yCursor + (dIdx - 1) * 66)
			bar.Size = UDim2.new(1, -10, 0, 56)
			bar.BackgroundColor3 = Color3.fromRGB(54, 18, 22)
			bar.AutoButtonColor = false
			bar.Text = ''
			bar.BorderSizePixel = 0
			bar.ZIndex = 5
			bar.Parent = scroll
			makeCorner(bar, 14)
			local st = makeStroke(bar, common.color.red, 1.5, 0.35)

			local lbl = Instance.new('TextLabel')
			lbl.Name = 'label'
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.BackgroundTransparency = 1
			lbl.FontFace = common.font.bold
			lbl.RichText = true
			lbl.Text = common.theme.titleCase(lt(opt.label))
			lbl.TextColor3 = common.color.red
			lbl.TextSize = 20
			lbl.ZIndex = 6
			lbl.Parent = bar

			bar.MouseEnter:Connect(function()
				common.tween(bar, 0.10, {BackgroundColor3 = Color3.fromRGB(82, 24, 30)})
				st.Transparency = 0
			end)
			bar.MouseLeave:Connect(function()
				common.tween(bar, 0.10, {BackgroundColor3 = Color3.fromRGB(54, 18, 22)})
				st.Transparency = 0.35
			end)
			bar.MouseButton1Click:Connect(function()
				if opt.keepOpen ~= true then
					host:closeTop()
				end
				if opt.onClick then
					opt.onClick()
				end
			end)
		end

		return modal
	end

	function host:openConfirm(title, subtitle, confirmText, onConfirm)
		return self:openMenu(title or 'are you sure?', subtitle or "there's no going back", {
			{
				label = confirmText or "i'm sure",
				danger = true,
				onClick = onConfirm,
			},
		}, nil, nil, true)
	end

	local HELP_TO_DOC = {
		attribute = 'effects', form = 'effects', width = 'effects', direction = 'effects',
		bounce = 'effects', bpm = 'effects', scale = 'effects', phase = 'effects',
		fade = 'effects', ['single shot'] = 'effects', revert = 'effects',
		groups = 'tricks', blocks = 'tricks', wings = 'tricks', tricks = 'tricks',
		group = 'groups', select = 'select', layout = 'select',
		wait = 'steps', duration = 'steps', steps = 'steps',
		range = 'faders', read = 'faders', faders = 'faders', timecode = 'faders',
		overview = 'overview', rig = 'rig', canvas = 'canvas', encoders = 'encoders',
		color_spectrum = 'color_spectrum', gobos = 'gobos', textures = 'textures',
		lasers = 'lasers', gifs = 'gifs', hoists = 'hoists', pyro = 'pyro',
		effects = 'effects', effect = 'effects', migration = 'migration', keybinds = 'overview', follow = 'encoders',
		cascade3d = 'cascade3d', nodegraph = 'nodegraph', gif = 'nodegraph',
		audio = 'audio', songs = 'audio', filter = 'audio', speakers = 'audio',
		drones = 'drones', drone = 'drones', cams = 'cams', cam = 'cams',
		macros = 'macros', macro = 'macros', crowd = 'macros',
		management = 'management', security = 'management', whitelist = 'management',
		fader = 'faders', playback = 'faders', showfile = 'faders', bpm = 'faders', clock = 'faders',
		step = 'steps', color = 'color_spectrum', spectrum = 'color_spectrum',
		intensity = 'encoders', position = 'encoders', iris = 'gobos', gobo = 'gobos', texture = 'textures',
		firework = 'pyro', hoist = 'hoists', laser = 'lasers', lasercontrol = 'lasers',
	}

	function host:openHelp(helpKey, customTitle, customText)
		if customText == nil and common.parts.has('docs') and shared and shared.addonsUi and shared.addonsUi.openAboutModal then
			local kLower = string.lower(tostring(helpKey or 'overview'))
			local topicId = HELP_TO_DOC[kLower] or 'overview'
			shared.addonsUi.openAboutModal(self, nil, {
				section = 'docs',
				topic = topicId,
				helpKey = helpKey,
			})
			return nil
		end

		local text = customText or common.help[helpKey] or 'no documentation available for this field.'
		local modal = self:openCustom({
			title = customTitle or (`help on {helpKey}`),
			dimTitle = true,
			width = 900,
			height = 500,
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

		local lbl = Instance.new('TextLabel')
		lbl.Size = UDim2.new(1, -20, 0, 0)
		lbl.AutomaticSize = Enum.AutomaticSize.Y
		lbl.BackgroundTransparency = 1
		lbl.FontFace = common.font.regular
		lbl.RichText = true
		lbl.TextWrapped = true
		lbl.Text = lt(text)
		lbl.TextColor3 = common.color.text
		lbl.TextSize = 26
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextYAlignment = Enum.TextYAlignment.Top
		lbl.LineHeight = 1.25
		lbl.ZIndex = 4
		lbl.Parent = scroll

		return modal
	end

	function host:openTextInput(opts)
		local boxRef = nil
		local ghostMatch = nil
		local actions = {{kind = 'close'}}
		if opts.helpKey then
			table.insert(actions, {
				kind = 'help',
				onClick = function()
					host:openHelp(opts.helpKey)
				end,
			})
		end
		if opts.onSearch then
			table.insert(actions, {
				kind = 'search',
				tooltip = 'select',
				onClick = function()
					host:closeTop()
					opts.onSearch()
				end,
			})
		end
		local submitted = false
		local modalRef = nil
		local function submit()
			if submitted or not boxRef or not boxRef.Parent then return end
			local txt = boxRef and boxRef.Text or ''
			txt = txt:match('^%s*(.-)%s*$')
			if opts.validate then
				local ok, errTitle, errSub = opts.validate(txt)
				if not ok then
					host:openAlert(errTitle or 'invalid input', errSub or 'please check your input')
					return
				end
			end
			submitted = true
			if modalRef then modalRef.close() else host:closeTop() end
			if opts.onAccept then
				opts.onAccept(txt)
			end
		end
		table.insert(actions, {
			kind = 'accept',
			onClick = function()
				submit()
			end,
		})

		local showAudioBar = (opts.onSearch ~= nil) or (opts.allowAudioBand == true)
		local modal = self:openCustom({
			title = opts.title or 'input',
			subtitle = opts.subtitle or 'input a value',
			width = 860,
			height = showAudioBar and 304 or 240,
			actions = actions,
		})
		modalRef = modal

		local field = Instance.new('Frame')
		field.Size = UDim2.new(1, 0, 0, 74)
		field.Position = UDim2.fromOffset(0, 12)
		field.BackgroundColor3 = common.color.tile
		field.BorderSizePixel = 0
		field.ZIndex = 4
		field.Parent = modal.body
		makeCorner(field, 14)
		makeStroke(field, common.color.strokeDim, 2)

		local ghost = Instance.new('TextLabel')
		ghost.Name = 'ghost'
		ghost.Position = UDim2.fromOffset(20, 0)
		ghost.Size = UDim2.new(1, -40, 1, 0)
		ghost.BackgroundTransparency = 1
		ghost.FontFace = common.font.bold
		ghost.Text = ''
		ghost.TextColor3 = common.color.textDim
		ghost.TextSize = 28
		ghost.TextXAlignment = Enum.TextXAlignment.Left
		ghost.ZIndex = 4
		ghost.Parent = field

		local tb = Instance.new('TextBox')
		tb.Name = 'input'
		tb.Position = UDim2.fromOffset(20, 0)
		tb.Size = UDim2.new(1, -40, 1, 0)
		tb.BackgroundTransparency = 1
		tb.FontFace = common.font.bold
		tb.PlaceholderText = lt(opts.placeholder or 'press here to start typing...')
		tb.PlaceholderColor3 = common.color.textMuted
		tb.Text = opts.initial ~= nil and tostring(opts.initial) or ''
		tb.TextColor3 = common.color.text
		tb.TextSize = 28
		tb.TextXAlignment = Enum.TextXAlignment.Left
		tb.ClearTextOnFocus = false
		tb.MultiLine = false
		tb.TextTruncate = Enum.TextTruncate.None
		tb.ClipsDescendants = true
		tb.ZIndex = 5
		tb.Parent = field
		boxRef = tb

		local fieldStroke = field:FindFirstChildOfClass('UIStroke')
		tb.Focused:Connect(function()
			if fieldStroke then fieldStroke.Color = common.color.white end
		end)
		tb.FocusLost:Connect(function()
			if fieldStroke then fieldStroke.Color = common.color.strokeDim end
		end)

		local function updateGhost()
			ghostMatch = nil
			ghost.Text = ''
			if not opts.autocomplete or #tb.Text == 0 then return end
			local low = tb.Text:lower()
			local list = type(opts.autocomplete) == 'function' and opts.autocomplete() or opts.autocomplete
			for _, item in list do
				local itemLow = tostring(item):lower()
				if itemLow:sub(1, #low) == low and #itemLow > #low then
					ghostMatch = tostring(item)
					ghost.Text = tb.Text .. ghostMatch:sub(#tb.Text + 1) .. ' ' .. lt('(enter)')
					break
				end
			end
		end

		tb:GetPropertyChangedSignal('Text'):Connect(updateGhost)
		tb.FocusLost:Connect(function(enterPressed)
			if not enterPressed or not tb.Parent then return end
			if ghostMatch and tb.Text:lower() ~= ghostMatch:lower() then
				tb.Text = ghostMatch
				ghostMatch = nil
				ghost.Text = ''
			end
			task.defer(submit)
		end)

		local fieldBtn = Instance.new('TextButton')
		fieldBtn.Name = 'focusArea'
		fieldBtn.Size = UDim2.fromScale(1, 1)
		fieldBtn.BackgroundTransparency = 1
		fieldBtn.Text = ''
		fieldBtn.ZIndex = 4
		fieldBtn.Parent = field
		fieldBtn.MouseButton1Click:Connect(function()
			if tb.Parent then tb:CaptureFocus() end
		end)

		updateGhost()

		if showAudioBar then
			local abRow = Instance.new('Frame')
			abRow.Name = 'AudioBandBar'
			abRow.Position = UDim2.fromOffset(0, 98)
			abRow.Size = UDim2.new(1, 0, 0, 40)
			abRow.BackgroundTransparency = 1
			abRow.ZIndex = 4
			abRow.Parent = modal.body

			local abLbl = Instance.new('TextLabel')
			abLbl.Position = UDim2.fromOffset(4, 0)
			abLbl.Size = UDim2.fromOffset(146, 40)
			abLbl.BackgroundTransparency = 1
			abLbl.FontFace = common.font.regular
			abLbl.Text = 'audio band'
			abLbl.TextColor3 = common.color.textDim
			abLbl.TextSize = 18
			abLbl.TextXAlignment = Enum.TextXAlignment.Left
			abLbl.ZIndex = 5
			abLbl.Parent = abRow

			local bands = {
				{id = 'sub', label = 'sub'},
				{id = 'mid', label = 'mid'},
				{id = 'peak', label = 'peak'},
				{id = 'master', label = 'master'},
			}
			local initLow = string.lower(tostring(opts.initial or ''))
			for bi, b in ipairs(bands) do
				local path = '.../audio/' .. b.id
				local isCur = (initLow == path)
				local btn = Instance.new('TextButton')
				btn.Name = 'band_' .. b.id
				btn.Position = UDim2.fromOffset(156 + (bi - 1) * 162, 2)
				btn.Size = UDim2.fromOffset(152, 36)
				btn.BackgroundColor3 = isCur and common.color.tileHover or common.color.black
				btn.AutoButtonColor = false
				btn.FontFace = isCur and common.font.semiBold or common.font.regular
				btn.Text = b.label
				btn.TextColor3 = isCur and common.color.white or common.color.textDim
				btn.TextSize = 17
				btn.ZIndex = 5
				btn.Parent = abRow
				makeCorner(btn, 10)
				makeStroke(btn, isCur and common.color.white or common.color.strokeDim, isCur and 1.5 or 1)
				btn.MouseButton1Click:Connect(function()
					tb.Text = path
					submit()
				end)
			end
		end

		return modal
	end

	function host:openColorPicker(title, initialHsv, onAccept)
		local h = math.clamp((initialHsv and initialHsv[1] or 64) / 100, 0, 1)
		local s = math.clamp((initialHsv and initialHsv[2] or 100) / 100, 0, 1)
		local v = math.clamp((initialHsv and initialHsv[3] or 87) / 100, 0, 1)

		local accepted = false
		local function confirmColor()
			if accepted then return end
			accepted = true
			host:closeTop()
			if onAccept then
				onAccept({math.round(h * 100), math.round(s * 100), math.round(v * 100)})
			end
		end

		local modal = self:openCustom({
			title = title or 'pick a color',
			dimTitle = true,
			width = 860,
			height = 418,
			divider = false,
			actions = {
				{kind = 'close'},
				{kind = 'accept', onClick = confirmColor},
			},
		})

		local body = modal.body
		local conns = {}
		local stopSvDrag, stopHueDrag = nil, nil

		local svPad = Instance.new('TextButton')
		svPad.Name = 'svPad'
		svPad.Position = UDim2.fromOffset(0, 4)
		svPad.Size = UDim2.fromOffset(276, 276)
		svPad.BackgroundColor3 = Color3.new(1, 1, 1)
		svPad.AutoButtonColor = false
		svPad.Text = ''
		svPad.BorderSizePixel = 0
		svPad.ClipsDescendants = true
		svPad.ZIndex = 5
		svPad.Parent = body
		makeCorner(svPad, 14)
		makeStroke(svPad, common.color.stroke, 1.5, 0.2)

		local svSatGrad = Instance.new('UIGradient')
		svSatGrad.Rotation = 0
		svSatGrad.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromHSV(h, 1, 1))
		svSatGrad.Parent = svPad

		local svValOverlay = Instance.new('Frame')
		svValOverlay.Size = UDim2.fromScale(1, 1)
		svValOverlay.BackgroundColor3 = Color3.new(0, 0, 0)
		svValOverlay.BorderSizePixel = 0
		svValOverlay.ZIndex = 6
		svValOverlay.Parent = svPad
		local svValGrad = Instance.new('UIGradient')
		svValGrad.Rotation = 90
		svValGrad.Transparency = NumberSequence.new(1, 0)
		svValGrad.Parent = svValOverlay

		local reticle = Instance.new('Frame')
		reticle.Name = 'reticle'
		reticle.AnchorPoint = Vector2.new(0.5, 0.5)
		reticle.Size = UDim2.fromOffset(18, 18)
		reticle.BackgroundTransparency = 1
		reticle.ZIndex = 8
		reticle.Parent = svPad
		makeCorner(reticle, 9)
		makeStroke(reticle, Color3.new(1, 1, 1), 2.5, 0)

		local hueBar = Instance.new('TextButton')
		hueBar.Name = 'hueBar'
		hueBar.Position = UDim2.fromOffset(292, 4)
		hueBar.Size = UDim2.fromOffset(30, 276)
		hueBar.BackgroundColor3 = Color3.new(1, 1, 1)
		hueBar.AutoButtonColor = false
		hueBar.Text = ''
		hueBar.BorderSizePixel = 0
		hueBar.ZIndex = 5
		hueBar.Parent = body
		makeCorner(hueBar, 15)
		makeStroke(hueBar, common.color.stroke, 1.5, 0.25)

		local hueGrad = Instance.new('UIGradient')
		hueGrad.Rotation = 90
		hueGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 0, 0)),
			ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 255, 0)),
			ColorSequenceKeypoint.new(0.33, Color3.fromRGB(0, 255, 0)),
			ColorSequenceKeypoint.new(0.50, Color3.fromRGB(0, 255, 255)),
			ColorSequenceKeypoint.new(0.67, Color3.fromRGB(0, 0, 255)),
			ColorSequenceKeypoint.new(0.83, Color3.fromRGB(255, 0, 255)),
			ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 0, 0)),
		})
		hueGrad.Parent = hueBar

		local hueKnob = Instance.new('Frame')
		hueKnob.AnchorPoint = Vector2.new(0.5, 0.5)
		hueKnob.Position = UDim2.fromScale(0.5, h)
		hueKnob.Size = UDim2.fromOffset(36, 12)
		hueKnob.BackgroundColor3 = Color3.new(1, 1, 1)
		hueKnob.BorderSizePixel = 0
		hueKnob.ZIndex = 8
		hueKnob.Parent = hueBar
		makeCorner(hueKnob, 6)
		makeStroke(hueKnob, common.color.black, 2, 0.1)

		local rightCol = Instance.new('Frame')
		rightCol.Position = UDim2.fromOffset(340, 4)
		rightCol.Size = UDim2.new(1, -340, 0, 276)
		rightCol.BackgroundTransparency = 1
		rightCol.ZIndex = 5
		rightCol.Parent = body

		local previewCard = Instance.new('Frame')
		previewCard.Size = UDim2.new(1, 0, 0, 74)
		previewCard.BackgroundColor3 = common.color.tile
		previewCard.BorderSizePixel = 0
		previewCard.ZIndex = 5
		previewCard.Parent = rightCol
		makeCorner(previewCard, 14)
		makeStroke(previewCard, common.color.stroke, 1.5, 0.25)

		local swatchBox = Instance.new('Frame')
		swatchBox.Position = UDim2.fromOffset(10, 10)
		swatchBox.Size = UDim2.fromOffset(78, 54)
		swatchBox.BorderSizePixel = 0
		swatchBox.ZIndex = 6
		swatchBox.Parent = previewCard
		makeCorner(swatchBox, 10)
		makeStroke(swatchBox, common.color.strokeBright, 1, 0.35)

		local hexLbl = Instance.new('TextLabel')
		hexLbl.Position = UDim2.fromOffset(102, 10)
		hexLbl.Size = UDim2.new(1, -114, 0, 28)
		hexLbl.BackgroundTransparency = 1
		hexLbl.FontFace = common.font.bold
		hexLbl.TextColor3 = common.color.white
		hexLbl.TextSize = 23
		hexLbl.TextXAlignment = Enum.TextXAlignment.Left
		hexLbl.ZIndex = 6
		hexLbl.Parent = previewCard

		local rgbLbl = Instance.new('TextLabel')
		rgbLbl.Position = UDim2.fromOffset(102, 40)
		rgbLbl.Size = UDim2.new(1, -114, 0, 22)
		rgbLbl.BackgroundTransparency = 1
		rgbLbl.FontFace = common.font.mono
		rgbLbl.TextColor3 = common.color.textDim
		rgbLbl.TextSize = 14
		rgbLbl.TextXAlignment = Enum.TextXAlignment.Left
		rgbLbl.ZIndex = 6
		rgbLbl.Parent = previewCard

		local swatchGrid = Instance.new('Frame')
		swatchGrid.Position = UDim2.fromOffset(0, 88)
		swatchGrid.Size = UDim2.new(1, 0, 0, 126)
		swatchGrid.BackgroundColor3 = common.color.tile
		swatchGrid.BorderSizePixel = 0
		swatchGrid.ZIndex = 5
		swatchGrid.Parent = rightCol
		makeCorner(swatchGrid, 14)
		makeStroke(swatchGrid, common.color.stroke, 1.5, 0.25)

		local sgInner = Instance.new('Frame')
		sgInner.Position = UDim2.fromOffset(12, 12)
		sgInner.Size = UDim2.new(1, -24, 1, -24)
		sgInner.BackgroundTransparency = 1
		sgInner.ZIndex = 6
		sgInner.Parent = swatchGrid
		local sgLayout = Instance.new('UIGridLayout')
		sgLayout.CellSize = UDim2.fromOffset(66, 46)
		sgLayout.CellPadding = UDim2.fromOffset(9, 10)
		sgLayout.SortOrder = Enum.SortOrder.LayoutOrder
		sgLayout.Parent = sgInner

		local gels = {
			Color3.fromRGB(255, 255, 255),
			Color3.fromRGB(255, 224, 178),
			Color3.fromRGB(255, 45, 55),
			Color3.fromRGB(255, 138, 25),
			Color3.fromRGB(255, 220, 35),
			Color3.fromRGB(145, 255, 45),
			Color3.fromRGB(25, 225, 95),
			Color3.fromRGB(30, 235, 245),
			Color3.fromRGB(45, 145, 255),
			Color3.fromRGB(35, 55, 255),
			Color3.fromRGB(135, 45, 255),
			Color3.fromRGB(255, 35, 195),
		}

		local refreshVisuals
		for idx, gelCol in ipairs(gels) do
			local gb = Instance.new('TextButton')
			gb.LayoutOrder = idx
			gb.BackgroundColor3 = gelCol
			gb.AutoButtonColor = false
			gb.Text = ''
			gb.BorderSizePixel = 0
			gb.ZIndex = 7
			gb.Parent = sgInner
			makeCorner(gb, 10)
			makeStroke(gb, common.color.black, 1.5, 0.35)
			gb.MouseButton1Click:Connect(function()
				h, s, v = gelCol:ToHSV()
				refreshVisuals()
			end)
		end

		local enterBtn = Instance.new('TextButton')
		enterBtn.Position = UDim2.fromOffset(0, 228)
		enterBtn.Size = UDim2.new(1, 0, 0, 48)
		enterBtn.BackgroundColor3 = Color3.fromRGB(28, 72, 46)
		enterBtn.AutoButtonColor = false
		enterBtn.FontFace = common.font.semiBold
		enterBtn.Text = 'Apply Color  (Press Enter)'
		enterBtn.TextColor3 = common.color.white
		enterBtn.TextSize = 17
		enterBtn.ZIndex = 6
		enterBtn.Parent = rightCol
		makeCorner(enterBtn, 12)
		makeStroke(enterBtn, common.color.green, 1.5, 0.25)
		enterBtn.MouseButton1Click:Connect(confirmColor)

		refreshVisuals = function()
			local pureHue = Color3.fromHSV(h, 1, 1)
			local finalCol = Color3.fromHSV(h, s, v)
			svSatGrad.Color = ColorSequence.new(Color3.new(1, 1, 1), pureHue)
			reticle.Position = UDim2.fromScale(s, 1 - v)
			hueKnob.Position = UDim2.fromScale(0.5, h)
			hueKnob.BackgroundColor3 = pureHue
			swatchBox.BackgroundColor3 = finalCol
			local r8, g8, b8 = math.round(finalCol.R * 255), math.round(finalCol.G * 255), math.round(finalCol.B * 255)
			hexLbl.Text = string.format('#%02X%02X%02X', r8, g8, b8)
			rgbLbl.Text = string.format('RGB(%d, %d, %d)  •  HSV(%d, %d, %d)', r8, g8, b8, math.round(h * 100), math.round(s * 100), math.round(v * 100))
		end

		local function applySV(px, py)
			local ap, as = svPad.AbsolutePosition, svPad.AbsoluteSize
			if as.X <= 1 or as.Y <= 1 then return end
			s = math.clamp((px - ap.X) / as.X, 0, 1)
			v = 1 - math.clamp((py - ap.Y) / as.Y, 0, 1)
			refreshVisuals()
		end

		local function applyHue(py)
			local ap, as = hueBar.AbsolutePosition, hueBar.AbsoluteSize
			if as.Y <= 1 then return end
			h = math.clamp((py - ap.Y) / as.Y, 0, 1)
			refreshVisuals()
		end

		svPad.InputBegan:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
				applySV(inp.Position.X, inp.Position.Y)
				if stopSvDrag then stopSvDrag() end
				stopSvDrag = common.startDragTracking(svPad, function(x, y) applySV(x, y) end)
			end
		end)

		hueBar.InputBegan:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
				applyHue(inp.Position.Y)
				if stopHueDrag then stopHueDrag() end
				stopHueDrag = common.startDragTracking(hueBar, function(_, y) applyHue(y) end)
			end
		end)

		table.insert(conns, userInput.InputEnded:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
				if stopSvDrag then stopSvDrag(); stopSvDrag = nil end
				if stopHueDrag then stopHueDrag(); stopHueDrag = nil end
			end
		end))

		table.insert(conns, userInput.InputBegan:Connect(function(inp)
			if accepted then return end
			if inp.KeyCode == Enum.KeyCode.Return or inp.KeyCode == Enum.KeyCode.KeypadEnter then
				if userInput:GetFocusedTextBox() then return end
				local curSt = getEffectiveStack(self)
				if curSt[#curSt] ~= modal then return end
				confirmColor()
			end
		end))

		modal.cleanup = function()
			for _, c in conns do c:Disconnect() end
			if stopSvDrag then stopSvDrag(); stopSvDrag = nil end
			if stopHueDrag then stopHueDrag(); stopHueDrag = nil end
		end

		refreshVisuals()
		return modal
	end

	function host:openSlider(opts)
		local minV = opts.min or 0
		local maxV = opts.max or 100
		local val = opts.initial
		local conns = {}

		local actions = {{kind = 'close'}}
		if opts.helpKey then
			table.insert(actions, {kind = 'help', onClick = function() host:openHelp(opts.helpKey) end})
		end
		if opts.onSearch then
			table.insert(actions, {
				kind = 'search',
				tooltip = 'select',
				onClick = function()
					host:closeTop()
					opts.onSearch()
				end,
			})
		end
		table.insert(actions, {
			kind = 'accept',
			onClick = function()
				host:closeTop()
				if opts.onAccept then
					opts.onAccept(val)
				end
			end,
		})

		local modal = self:openCustom({
			title = opts.title or 'value',
			subtitle = opts.subtitle,
			width = 900,
			height = (opts.subtitle and opts.keepSubtitle) and 250 or 210,
			actions = actions,
			onClose = opts.onClose,
			closeOnOutside = true,
		})

		local track = Instance.new('TextButton')
		track.Position = UDim2.fromOffset(0, 26)
		track.Size = UDim2.new(1, -154, 0, 32)
		track.BackgroundColor3 = common.color.black
		track.Text = ''
		track.AutoButtonColor = false
		track.BorderSizePixel = 0
		track.ZIndex = 4
		track.Parent = modal.body
		makeCorner(track, 16)
		makeStroke(track, common.color.stroke, 2.5)

		local fill = Instance.new('Frame')
		fill.Size = UDim2.fromScale(0, 1)
		fill.BackgroundColor3 = common.color.white
		fill.BorderSizePixel = 0
		fill.ZIndex = 5
		fill.Parent = track
		makeCorner(fill, 16)

		local pill = Instance.new('Frame')
		pill.AnchorPoint = Vector2.new(1, 0)
		pill.Position = UDim2.new(1, 0, 0, 16)
		pill.Size = UDim2.fromOffset(132, 52)
		pill.BackgroundColor3 = common.color.tile
		pill.BorderSizePixel = 0
		pill.ZIndex = 4
		pill.Parent = modal.body
		makeCorner(pill, 14)

		local valLbl = Instance.new('TextLabel')
		valLbl.Size = UDim2.fromScale(1, 1)
		valLbl.BackgroundTransparency = 1
		valLbl.FontFace = common.font.bold
		valLbl.TextSize = 24
		valLbl.TextColor3 = common.color.text
		valLbl.ZIndex = 5
		valLbl.Parent = pill

		local function updateSlider()
			if val == nil then
				fill.Size = UDim2.fromScale(0, 1)
				valLbl.Text = lt('none')
				valLbl.TextColor3 = common.color.textDim
			else
				local frac = math.clamp((val - minV) / math.max(0.0001, maxV - minV), 0, 1)
				fill.Size = UDim2.fromScale(frac, 1)
				valLbl.Text = opts.format and opts.format(val) or common.formatNumber(val)
				valLbl.TextColor3 = common.color.text
			end
		end

		local dragging = false
		local stopTracking = nil
		local function setFromX(screenX)
			local frac = math.clamp((screenX - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
			local raw = minV + (maxV - minV) * frac
			val = opts.integer and math.round(raw) or (math.round(raw * 100) / 100)
			updateSlider()
			if opts.onChange then
				opts.onChange(val)
			end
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
				if dragging then
					dragging = false
					if opts.onRelease and val ~= nil then
						opts.onRelease(val)
					end
				end
				if stopTracking then
					stopTracking()
					stopTracking = nil
				end
			end
		end))

		modal.cleanup = function()
			for _, c in conns do c:Disconnect() end
			if stopTracking then
				stopTracking()
				stopTracking = nil
			end
		end

		updateSlider()
		return modal
	end

	function host:openGridPicker(opts)
		local items = opts.items or {}
		local selected = opts.selected
		local cols = opts.cols or 4
		local minSlots = opts.minSlots or (math.max(1, math.ceil(#items / cols)) * cols)
		if opts.fillRows then
			minSlots = math.max(minSlots, opts.fillRows * cols)
		end

		local confirmMode = opts.confirm == true
		local actions = {{kind = 'close'}}
		if opts.helpKey then
			table.insert(actions, {kind = 'help', onClick = function() host:openHelp(opts.helpKey) end})
		end
		if opts.onSearch then
			table.insert(actions, {
				kind = 'search',
				tooltip = 'select',
				onClick = function()
					host:closeTop()
					opts.onSearch()
				end,
			})
		end
		if confirmMode then
			table.insert(actions, {
				kind = 'accept',
				onClick = function()
					host:closeTop()
					if opts.onSelect then
						opts.onSelect(selected)
					end
				end,
			})
		end

		local rowsVisible = math.min(4, math.max(1, math.ceil(minSlots / cols)))
		local cellH = 122
		local pad = 14
		local h = math.clamp(132 + ((opts.subtitle and opts.keepSubtitle) and 32 or 0) + rowsVisible * (cellH + pad), 280, 760)

		local modal = self:openCustom({
			title = opts.title or 'select',
			subtitle = opts.subtitle,
			width = 968,
			height = h,
			actions = actions,
			lockMovement = opts.lockMovement == true,
		})

		local scroll = Instance.new('ScrollingFrame')
		scroll.Size = UDim2.fromScale(1, 1)
		scroll.BackgroundTransparency = 1
		scroll.BorderSizePixel = 0
		scroll.ScrollBarThickness = 8
		scroll.ScrollBarImageColor3 = common.color.scroll
		scroll.ZIndex = 4
		scroll.Parent = modal.body

		local grid = Instance.new('UIGridLayout')
		local availW = (968 - 52) - 24
		local cellW = math.floor((availW - pad * (cols - 1)) / cols)
		grid.CellSize = UDim2.fromOffset(cellW, cellH)
		grid.CellPadding = UDim2.fromOffset(pad, pad)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = scroll

		local totalRows = math.ceil(minSlots / cols)
		scroll.CanvasSize = UDim2.fromOffset(0, totalRows * (cellH + pad))

		local tileLabels = {}
		local tileBtns = {}
		local tileStrokes = {}

		local function refreshHighlight()
			for key, lbl in tileLabels do
				local isSel = (selected == key)
				lbl.FontFace = isSel and common.font.bold or common.font.regular
				common.tween(lbl, 0.14, {TextColor3 = isSel and common.color.white or common.color.textDim})
				local b = tileBtns[key]
				if b then
					common.tween(b, 0.14, {BackgroundColor3 = (confirmMode and isSel) and common.color.cardSetBot or common.color.tile})
				end
				local st = tileStrokes[key]
				if st then
					st.Transparency = (confirmMode and isSel) and 0 or 1
				end
			end
		end

		for i = 1, minSlots do
			local item = items[i]
			if item then
				local val = type(item) == 'table' and item.value or item
				local label = type(item) == 'table' and item.label or tostring(item)

				local btn = Instance.new('TextButton')
				btn.Name = label
				btn.LayoutOrder = i
				btn.BackgroundColor3 = (confirmMode and selected == val) and common.color.cardSetBot or common.color.tile
				btn.Text = ''
				btn.AutoButtonColor = false
				btn.ClipsDescendants = true
				btn.ZIndex = 4
				btn.Parent = scroll
				makeCorner(btn, 14)
				local selStroke = makeStroke(btn, common.color.white, 2, (confirmMode and selected == val) and 0 or 1)
				tileBtns[val] = btn
				tileStrokes[val] = selStroke

				local waveContainer = nil
				if opts.formPreview then
					local imgId = common.icons.forms[val]
					if imgId then
						local img = Instance.new('ImageLabel')
						img.Size = UDim2.fromScale(0.92, 0.72)
						img.Position = UDim2.fromScale(0.04, 0.14)
						img.BackgroundTransparency = 1
						img.Image = imgId
						img.ImageColor3 = Color3.fromRGB(190, 190, 190)
						img.ImageTransparency = 1
						img.ScaleType = Enum.ScaleType.Fit
						img.ZIndex = 4
						img.Parent = btn
						waveContainer = img
					else

						local wf = Instance.new('Frame')
						wf.Size = UDim2.fromScale(0.9, 0.65)
						wf.Position = UDim2.fromScale(0.05, 0.18)
						wf.BackgroundTransparency = 1
						wf.Visible = false
						wf.ZIndex = 4
						wf.Parent = btn
						local steps = 28
						for s = 0, steps do
							local t = s / steps
							local yv = common.evalForm(val, t, nil, 1)
							local dot = Instance.new('Frame')
							dot.AnchorPoint = Vector2.new(0.5, 0.5)
							dot.Position = UDim2.fromScale(t, 1 - yv)
							dot.Size = UDim2.fromOffset(5, 5)
							dot.BackgroundColor3 = Color3.fromRGB(190, 190, 190)
							dot.BackgroundTransparency = 0.25
							dot.BorderSizePixel = 0
							dot.ZIndex = 4
							dot.Parent = wf
							makeCorner(dot, 3)
						end
						waveContainer = wf
					end
				end

				local hasImg = type(item) == 'table' and type(item.image) == 'string' and item.image ~= ''
				if hasImg then
					local pImg = Instance.new('ImageLabel')
					pImg.Position = UDim2.fromOffset(10, 10)
					pImg.Size = UDim2.new(0, 64, 1, -20)
					pImg.BackgroundColor3 = common.color.black
					pImg.Image = item.image
					pImg.ScaleType = Enum.ScaleType.Fit
					pImg.ZIndex = 5
					pImg.Parent = btn
					makeCorner(pImg, 8)
				end

				local lbl = Instance.new('TextLabel')
				if hasImg then
					lbl.Position = UDim2.fromOffset(82, 6)
					lbl.Size = UDim2.new(1, -90, 1, -12)
					lbl.TextSize = 20
					lbl.TextXAlignment = Enum.TextXAlignment.Left
				else
					lbl.Size = UDim2.new(1, -20, 1, -12)
					lbl.Position = UDim2.fromOffset(10, 6)
					lbl.TextSize = (label == '+') and 38 or 20
				end
				lbl.BackgroundTransparency = 1
				lbl.FontFace = (selected == val) and common.font.bold or common.font.regular
				lbl.Text = lt(label)
				lbl.TextColor3 = (selected == val) and common.color.white or common.color.textDim
				lbl.TextWrapped = true
				lbl.TextTruncate = Enum.TextTruncate.AtEnd
				lbl.ZIndex = 5
				lbl.Parent = btn
				tileLabels[val] = lbl

				btn.MouseEnter:Connect(function()
					common.tween(btn, 0.12, {BackgroundColor3 = common.color.tileHover})
					if selected ~= val then
						common.tween(lbl, 0.12, {TextColor3 = common.color.white})
					end
					if waveContainer then
						if waveContainer:IsA('ImageLabel') then
							common.tween(waveContainer, 0.14, {ImageTransparency = 0.45})
						else
							waveContainer.Visible = true
						end
					end
				end)
				btn.MouseLeave:Connect(function()
					common.tween(btn, 0.12, {BackgroundColor3 = (confirmMode and selected == val) and common.color.cardSetBot or common.color.tile})
					if selected ~= val then
						common.tween(lbl, 0.12, {TextColor3 = common.color.textDim})
					end
					if waveContainer then
						if waveContainer:IsA('ImageLabel') then
							common.tween(waveContainer, 0.14, {ImageTransparency = 1})
						else
							waveContainer.Visible = false
						end
					end
				end)
				btn.MouseButton1Click:Connect(function()
					if confirmMode then
						selected = val
						refreshHighlight()
					else
						host:closeTop()
						if opts.onSelect then
							opts.onSelect(val)
						end
					end
				end)
			else

				local empty = Instance.new('Frame')
				empty.LayoutOrder = i
				empty.BackgroundColor3 = common.color.modal
				empty.BorderSizePixel = 0
				empty.ZIndex = 4
				empty.Parent = scroll
				makeCorner(empty, 14)
				makeStroke(empty, Color3.fromRGB(36, 36, 36), 2)
			end
		end

		return modal
	end

	return host
end

return modals
