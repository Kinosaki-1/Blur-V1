--[[
  the broadcast camera system ! drives Watch Cam mode (with Esc exit), smooth black/white
  fades, cinematic letterbox bars, Auto-FOV, multi-point bezier camera paths, and live
  player view syncing
]]
local runService = game:GetService('RunService')
local players = game:GetService('Players')
local lighting = game:GetService('Lighting')
local tweenService = game:GetService('TweenService')
local userInput = game:GetService('UserInputService')

local cams = {}

local shared = nil
local fixtureEngine = nil
local graphEngine = nil

local state = {
	active = false,
	watching = false,
	cueKey = nil,
	cue = nil,
	fov = 70,
	shake = false,
	beatFov = false,
	autoFov = false,
	dof = false,
	bars = false,
	blackout = false,
	blurSize = 0,
	saturation = 0,
	transition = 'None',
	smoothFocus = true,
	targetMode = 'none',
	targetName = nil,
}

local transitionStartedAt = 0
local savedCamType = nil
local savedCamFov = 70
local dofEffect = nil
local blurEffect = nil
local colorEffect = nil
local lastSmoothLook = nil
	lastSmoothFov = nil
	lastSmoothPos = nil
local lastComputedCf = nil
local lastSmoothFov = nil
local lastSmoothPos = nil

local watchGui = nil
local watchPillBtn = nil
local watchStatusLbl = nil
local topBarFrame = nil
local botBarFrame = nil
local blackFadeFrame = nil
local whiteFadeFrame = nil
local blackoutFrame = nil

local function getCamsRig()
	local rig = shared and (shared.rig or (shared.kitFolder and shared.kitFolder:FindFirstChild('Rig')))
	local cf = rig and rig:FindFirstChild('cams')
	if cf then return cf end
	local legacy = workspace:FindFirstChild('CameraSystem')
	return legacy and legacy:FindFirstChild('Cameras') or nil
end

local function makeCorner(p, r)
	local c = Instance.new('UICorner')
	c.CornerRadius = UDim.new(0, r or 10)
	c.Parent = p
	return c
end

local function makeStroke(p, col, thick, trans)
	local s = Instance.new('UIStroke')
	s.Color = col or Color3.fromRGB(255, 255, 255)
	s.Thickness = thick or 1.5
	s.Transparency = trans or 0.25
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	s.Parent = p
	return s
end

local function updateWatchOverlayVisuals()
	if not watchGui then return end
	local watching = state.watching == true
	if watchPillBtn then
		local cueName = (state.cue and state.cue.name) and tostring(state.cue.name) or 'Broadcast'
		watchPillBtn.Text = watching and 'Exit Watch  (Esc)' or 'Watch Cam'
		watchPillBtn.BackgroundColor3 = watching and Color3.fromRGB(215, 52, 58) or Color3.fromRGB(20, 22, 28)
		watchPillBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		if watchStatusLbl then
			watchStatusLbl.Visible = watching
			watchStatusLbl.Text = watching and ('LIVE: ' .. cueName) or ''
		end
	end
	if topBarFrame and botBarFrame then
		local showBars = watching and (state.bars == true)
		tweenService:Create(topBarFrame, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.fromScale(0, showBars and 0 or -0.14),
		}):Play()
		tweenService:Create(botBarFrame, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.fromScale(0, showBars and 0.90 or 1.04),
		}):Play()
	end
	if blackoutFrame then
		local showBlk = watching and (state.blackout == true)
		tweenService:Create(blackoutFrame, TweenInfo.new(0.35), {
			BackgroundTransparency = showBlk and 0 or 1,
		}):Play()
	end
end

local function playTransitionFlash(kind)
	if not state.watching then return end
	local targetFrame = (kind == 'Black') and blackFadeFrame or ((kind == 'White') and whiteFadeFrame or nil)
	if not targetFrame then return end
	targetFrame.BackgroundTransparency = 0
	tweenService:Create(targetFrame, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		BackgroundTransparency = 1,
	}):Play()
end

local function ensureWatchGui()
	if watchGui and watchGui.Parent then return end
	local lp = players.LocalPlayer
	if not lp then return end
	local pgui = lp:FindFirstChildOfClass('PlayerGui') or lp:WaitForChild('PlayerGui', 5)
	if not pgui then return end

	local old = pgui:FindFirstChild('BlurBroadcastWatchGui')
	if old then old:Destroy() end

	watchGui = Instance.new('ScreenGui')
	watchGui.Name = 'BlurBroadcastWatchGui'
	watchGui.ResetOnSpawn = false
	watchGui.IgnoreGuiInset = true
	watchGui.DisplayOrder = 120
	watchGui.Parent = pgui

	topBarFrame = Instance.new('Frame')
	topBarFrame.Name = 'TopBar'
	topBarFrame.Position = UDim2.fromScale(0, -0.14)
	topBarFrame.Size = UDim2.fromScale(1, 0.10)
	topBarFrame.BackgroundColor3 = Color3.new(0, 0, 0)
	topBarFrame.BorderSizePixel = 0
	topBarFrame.ZIndex = 2
	topBarFrame.Parent = watchGui

	botBarFrame = Instance.new('Frame')
	botBarFrame.Name = 'BottomBar'
	botBarFrame.Position = UDim2.fromScale(0, 1.04)
	botBarFrame.Size = UDim2.fromScale(1, 0.10)
	botBarFrame.BackgroundColor3 = Color3.new(0, 0, 0)
	botBarFrame.BorderSizePixel = 0
	botBarFrame.ZIndex = 2
	botBarFrame.Parent = watchGui

	blackoutFrame = Instance.new('Frame')
	blackoutFrame.Name = 'Blackout'
	blackoutFrame.Size = UDim2.fromScale(1, 1)
	blackoutFrame.BackgroundColor3 = Color3.new(0, 0, 0)
	blackoutFrame.BackgroundTransparency = 1
	blackoutFrame.BorderSizePixel = 0
	blackoutFrame.ZIndex = 3
	blackoutFrame.Parent = watchGui

	blackFadeFrame = Instance.new('Frame')
	blackFadeFrame.Name = 'BlackFade'
	blackFadeFrame.Size = UDim2.fromScale(1, 1)
	blackFadeFrame.BackgroundColor3 = Color3.new(0, 0, 0)
	blackFadeFrame.BackgroundTransparency = 1
	blackFadeFrame.BorderSizePixel = 0
	blackFadeFrame.ZIndex = 4
	blackFadeFrame.Parent = watchGui

	whiteFadeFrame = Instance.new('Frame')
	whiteFadeFrame.Name = 'WhiteFade'
	whiteFadeFrame.Size = UDim2.fromScale(1, 1)
	whiteFadeFrame.BackgroundColor3 = Color3.new(1, 1, 1)
	whiteFadeFrame.BackgroundTransparency = 1
	whiteFadeFrame.BorderSizePixel = 0
	whiteFadeFrame.ZIndex = 4
	whiteFadeFrame.Parent = watchGui

	local pillHolder = Instance.new('Frame')
	pillHolder.Name = 'WatchPillHolder'
	pillHolder.AnchorPoint = Vector2.new(0.5, 0)
	pillHolder.Position = UDim2.new(0.5, 0, 0, 10)
	pillHolder.Size = UDim2.fromOffset(300, 34)
	pillHolder.BackgroundTransparency = 1
	pillHolder.ZIndex = 10
	pillHolder.Parent = watchGui

	watchPillBtn = Instance.new('TextButton')
	watchPillBtn.Name = 'WatchBtn'
	watchPillBtn.AnchorPoint = Vector2.new(0.5, 0)
	watchPillBtn.Position = UDim2.fromScale(0.5, 0)
	watchPillBtn.Size = UDim2.fromOffset(162, 32)
	watchPillBtn.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
	watchPillBtn.BackgroundTransparency = 0.08
	watchPillBtn.AutoButtonColor = false
	watchPillBtn.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.Bold)
	watchPillBtn.Text = 'Watch Cam'
	watchPillBtn.TextColor3 = Color3.new(1, 1, 1)
	watchPillBtn.TextSize = 13
	watchPillBtn.ZIndex = 12
	watchPillBtn.Parent = pillHolder
	makeCorner(watchPillBtn, 999)
	makeStroke(watchPillBtn, Color3.fromRGB(255, 255, 255), 1.5, 0.35)

	watchStatusLbl = Instance.new('TextLabel')
	watchStatusLbl.AnchorPoint = Vector2.new(0.5, 0)
	watchStatusLbl.Position = UDim2.new(0.5, 0, 0, 36)
	watchStatusLbl.Size = UDim2.fromOffset(280, 18)
	watchStatusLbl.BackgroundTransparency = 1
	watchStatusLbl.FontFace = Font.new('rbxasset://fonts/families/RobotoMono.json', Enum.FontWeight.Bold)
	watchStatusLbl.Text = ''
	watchStatusLbl.TextColor3 = Color3.fromRGB(235, 240, 250)
	watchStatusLbl.TextStrokeTransparency = 0.4
	watchStatusLbl.TextSize = 11
	watchStatusLbl.Visible = false
	watchStatusLbl.ZIndex = 12
	watchStatusLbl.Parent = pillHolder

	watchPillBtn.MouseButton1Click:Connect(function()
		if state.watching then
			cams.setWatching(false)
		else
			if not state.active or not state.cue then
				local list = cams.getCameraList()
				if list[1] then
					cams.triggerCue('watch_default', {
						name = list[1].shortName,
						fromCam = list[1].name,
						toCam = list[1].name,
						ease = 'cut',
						fov = 70,
						targetMode = 'stage',
					}, false)
				end
			end
			cams.setWatching(true)
		end
	end)

	updateWatchOverlayVisuals()
end

function cams.getCameraList()
	local list = {}
	local root = getCamsRig()
	if not root then return list end
	local function scan(folder, prefix)
		for _, ch in ipairs(folder:GetChildren()) do
			if ch:IsA('BasePart') then
				local fullName = prefix and (prefix .. '/' .. ch.Name) or ch.Name
				table.insert(list, {name = fullName, shortName = ch.Name, part = ch, cf = ch.CFrame})
			elseif ch:IsA('Folder') or ch:IsA('Model') then
				if ch.Name ~= 'FocusPoints' and ch.Name ~= 'Drones' then
					local firstPart = ch:FindFirstChild('1') or ch:FindFirstChild('Start')
					if (ch:IsA('Model') or ch:IsA('Folder')) and firstPart and firstPart:IsA('BasePart') then
						local fullName = prefix and (prefix .. '/' .. ch.Name) or ch.Name
						local waypoints = {}
						for i = 1, 32 do
							local wp = ch:FindFirstChild(tostring(i))
							if wp and wp:IsA('BasePart') then
								table.insert(waypoints, wp)
							else
								break
							end
						end
						table.insert(list, {
							name = fullName,
							shortName = ch.Name,
							part = firstPart,
							model = ch,
							waypoints = (#waypoints >= 2) and waypoints or nil,
							cf = firstPart.CFrame,
						})
					else
						scan(ch, prefix and (prefix .. '/' .. ch.Name) or ch.Name)
					end
				end
			end
		end
	end
	scan(root, nil)
	table.sort(list, function(a, b) return a.name < b.name end)
	return list
end

function cams.getFocusPoints()
	local pts = {}
	local root = getCamsRig()
	local fp = root and root:FindFirstChild('FocusPoints')
	if not fp then
		local legacy = workspace:FindFirstChild('CameraSystem')
		fp = legacy and legacy:FindFirstChild('FocusPoints') or nil
	end
	if fp then
		for _, ch in ipairs(fp:GetChildren()) do
			if ch:IsA('BasePart') then
				table.insert(pts, {name = ch.Name, part = ch})
			end
		end
		table.sort(pts, function(a, b) return a.name < b.name end)
	end
	return pts
end

function cams.findCamByName(name)
	if not name then return nil end
	local list = cams.getCameraList()
	local low = tostring(name):lower()
	for _, c in ipairs(list) do
		if c.name:lower() == low or c.shortName:lower() == low then
			return c
		end
	end
	return list[1]
end

local function resolveCamRef(ref)
	if type(ref) == 'string' and #ref > 0 then
		if shared and shared.isSlotPath and shared.isSlotPath(ref) then
			local found = shared.findSlotByPath(ref)
			if found and found.slot and type(found.slot.camNames) == 'table' and #found.slot.camNames > 0 then
				return cams.findCamByName(found.slot.camNames[1])
			end
		end
		return cams.findCamByName(ref)
	elseif type(ref) == 'table' and #ref > 0 then
		return cams.findCamByName(ref[1])
	end
	return nil
end

local function evalMultiPointPath(waypoints, u)
	local n = #waypoints
	if n == 0 then return CFrame.new() end
	if n == 1 then return waypoints[1].CFrame end

	local pts = {}
	for i = 1, n do pts[i] = waypoints[i].CFrame end
	for level = n - 1, 1, -1 do
		for i = 1, level do
			pts[i] = pts[i]:Lerp(pts[i + 1], u)
		end
	end
	return pts[1]
end

local function resolveLookTarget(defaultPos)
	local mode = state.targetMode or 'none'
	if mode == 'stage' then
		local rig = shared and (shared.rig or (shared.kitFolder and shared.kitFolder:FindFirstChild('Rig')))
		local fw = rig and rig:FindFirstChild('fireworks')
		local pad = fw and fw:FindFirstChildWhichIsA('BasePart')
		return pad and (pad.Position + Vector3.new(0, 8, 0)) or Vector3.new(76, 72, -265)
	elseif mode == 'focus' then
		for _, fp in ipairs(cams.getFocusPoints()) do
			if not state.targetName or fp.name == state.targetName then
				return fp.part.Position
			end
		end
	elseif mode == 'player' then
		local targetPlr = nil
		if state.targetName then
			targetPlr = players:FindFirstChild(state.targetName)
		end
		targetPlr = targetPlr or players.LocalPlayer
		local root = targetPlr and targetPlr.Character and targetPlr.Character:FindFirstChild('HumanoidRootPart')
		if root then return root.Position + Vector3.new(0, 2, 0) end
	elseif mode == 'fixture' and state.targetName and fixtureEngine and fixtureEngine.getUnits then
		local units = fixtureEngine.getUnits(state.targetName, 'main')
		if units and units[1] and units[1].model then
			return units[1].model:GetPivot().Position
		end
	end
	return defaultPos
end

local function evalCurve(easeType, customGraph, alpha)
	alpha = math.clamp(alpha, 0, 1)
	if easeType == 'cut' then return 1
	elseif easeType == 'linear' then return alpha
	elseif easeType == 'cos' then return 0.5 - 0.5 * math.cos(alpha * math.pi)
	elseif easeType == 'sine' then return math.sin(alpha * math.pi * 0.5)
	elseif easeType == 'customGraph' and graphEngine and type(customGraph) == 'table' then
		return graphEngine.evaluate(customGraph, alpha)
	end
	return alpha * alpha * (3 - 2 * alpha)
end

cams.PRESETS = {
	{id = 'foh_wide',       name = 'FOH Wide',          ease = 'cut',  duration = 0,   fov = 72, bars = true,  beatFov = false, autoFov = false, shake = false, dof = false, loop = false, transition = 'None',  targetMode = 'stage',  orbitSpeed = 0,    orbitRadius = 0},
	{id = 'slow_sweep',     name = 'Slow L -> R Sweep', ease = 'sine', duration = 6.0, fov = 56, bars = true,  beatFov = false, autoFov = true,  shake = false, dof = false, loop = true,  transition = 'None',  targetMode = 'stage',  orbitSpeed = 0.25, orbitRadius = 10},
	{id = 'crowd_crane',    name = 'Crowd Crane Lift',  ease = 'cos',  duration = 5.0, fov = 62, bars = true,  beatFov = false, autoFov = false, shake = false, dof = true,  loop = true,  transition = 'Black', targetMode = 'stage',  orbitSpeed = 0.15, orbitRadius = 6},
	{id = 'drop_orbit',     name = 'High Drop Orbit',   ease = 'sine', duration = 4.0, fov = 64, bars = true,  beatFov = true,  autoFov = false, shake = true,  dof = false, loop = true,  transition = 'White', targetMode = 'stage',  orbitSpeed = 0.65, orbitRadius = 14},
	{id = 'dj_closeup',     name = 'Front Close-Up',    ease = 'cos',  duration = 3.5, fov = 42, bars = true,  beatFov = false, autoFov = false, shake = false, dof = true,  loop = false, transition = 'None',  targetMode = 'stage',  orbitSpeed = 0,    orbitRadius = 0},
	{id = 'player_follow',  name = 'Player Follow Cam', ease = 'sine', duration = 2.0, fov = 60, bars = true,  beatFov = false, autoFov = true,  shake = true,  dof = false, loop = false, transition = 'None',  targetMode = 'player', orbitSpeed = 0,    orbitRadius = 0},
	{id = 'beat_punch',     name = 'Beat Punch',        ease = 'cut',  duration = 1.0, fov = 68, bars = false, beatFov = true,  autoFov = false, shake = true,  dof = false, loop = false, transition = 'White', targetMode = 'stage',  orbitSpeed = 0,    orbitRadius = 0},
	{id = 'blackout_reveal',name = 'Blackout Reveal',   ease = 'sine', duration = 4.0, fov = 65, bars = true,  beatFov = false, autoFov = false, shake = false, dof = false, loop = false, transition = 'Black', targetMode = 'stage',  orbitSpeed = 0.2,  orbitRadius = 8},
}

function cams.getState()
	return state
end

function cams.getCurrentCFrame()
	return lastComputedCf
end

local function disablePostFx()
	if dofEffect then dofEffect.Enabled = false end
	if blurEffect then blurEffect.Enabled = false end
	if colorEffect then colorEffect.Enabled = false end
end

function cams.setWatching(on)
	ensureWatchGui()
	local cam = workspace.CurrentCamera
	if on then
		if not state.watching and cam then
			savedCamType = cam.CameraType
			savedCamFov = cam.FieldOfView
		end
		state.watching = true
		lastSmoothLook = nil
	lastSmoothFov = nil
	lastSmoothPos = nil
	else
		state.watching = false
		lastSmoothLook = nil
	lastSmoothFov = nil
	lastSmoothPos = nil
		if cam then
			cam.CameraType = (savedCamType and savedCamType ~= Enum.CameraType.Scriptable) and savedCamType or Enum.CameraType.Custom
			cam.FieldOfView = savedCamFov or 70
		end
		disablePostFx()
	end
	updateWatchOverlayVisuals()
	if shared then shared.emit('camStateChanged', state) end
end

function cams.triggerCue(cueKey, cueData, sync)
	ensureWatchGui()
	state.active = true
	state.cueKey = cueKey
	state.cue = cueData
	lastSmoothLook = nil
	lastSmoothFov = nil
	lastSmoothPos = nil
	if type(cueData) == 'table' then
		if cueData.fov then state.fov = tonumber(cueData.fov) or state.fov end
		if cueData.shake ~= nil then state.shake = cueData.shake == true end
		if cueData.beatFov ~= nil then state.beatFov = cueData.beatFov == true end
		if cueData.autoFov ~= nil then state.autoFov = cueData.autoFov == true end
		if cueData.dof ~= nil then state.dof = cueData.dof == true end
		if cueData.bars ~= nil then state.bars = cueData.bars == true end
		if cueData.transition then state.transition = cueData.transition end
		if cueData.targetMode then state.targetMode = cueData.targetMode end
		if cueData.targetName ~= nil then state.targetName = cueData.targetName end
	end
	transitionStartedAt = os.clock()
	playTransitionFlash(state.transition)
	updateWatchOverlayVisuals()
	if sync ~= false and shared then
		shared.sendAction('camState', {
			active = state.active,
			cueKey = state.cueKey,
			cue = state.cue,
			fov = state.fov,
			shake = state.shake,
			beatFov = state.beatFov,
			autoFov = state.autoFov,
			dof = state.dof,
			bars = state.bars,
			blackout = state.blackout,
			blurSize = state.blurSize,
			saturation = state.saturation,
			transition = state.transition,
			targetMode = state.targetMode,
			targetName = state.targetName,
		})
	end
	if shared then shared.emit('camStateChanged', state) end
end

function cams.applyPatch(patch, sync)
	ensureWatchGui()
	if type(patch) == 'table' then
		for k, v in pairs(patch) do state[k] = v end
		if patch.cue ~= nil then
			transitionStartedAt = os.clock()
			lastSmoothLook = nil
	lastSmoothFov = nil
	lastSmoothPos = nil
			playTransitionFlash(state.transition)
		end
	end
	updateWatchOverlayVisuals()
	if sync ~= false and shared then
		shared.sendAction('camState', state)
	end
	if shared then shared.emit('camStateChanged', state) end
end

local function stepCams(dt)
	if not state.active then return end
	local cue = state.cue or {}
	local c1 = resolveCamRef(cue.fromCam or cue.group1)
	local c2 = resolveCamRef(cue.toCam or cue.group2) or c1
	if not c1 then return end

	local dur = math.max(0.01, tonumber(cue.duration) or 3.0)
	local ease = cue.ease or 'sine'
	local elapsed = os.clock() - transitionStartedAt
	local rawAlpha = (ease == 'cut') and 1 or math.clamp(elapsed / dur, 0, 1)
	if cue.loop and ease ~= 'cut' then
		local cyc = (elapsed / dur) % 2
		rawAlpha = (cyc <= 1) and cyc or (2 - cyc)
	end
	local u = evalCurve(ease, cue.customGraph, rawAlpha)

	local finalCf
	if c1 == c2 and c1.waypoints and #c1.waypoints >= 2 then
		finalCf = evalMultiPointPath(c1.waypoints, u)
	else
		local cf1 = c1.part and c1.part.CFrame or c1.cf
		local cf2 = c2.part and c2.part.CFrame or c2.cf
		finalCf = cf1:Lerp(cf2, u)
		local orbSpd = tonumber(cue.orbitSpeed) or 0
		local orbRad = tonumber(cue.orbitRadius) or 0
		if orbSpd > 0.01 and orbRad > 0.05 and c1 == c2 then
			local ang = elapsed * orbSpd
			local ox = math.sin(ang) * orbRad
			local oy = math.sin(ang * 0.6) * (orbRad * 0.22)
			finalCf = CFrame.new(finalCf.Position + Vector3.new(ox, oy, 0)) * finalCf.Rotation
		end
	end

	local lookPt = resolveLookTarget(nil)
	if lookPt then
		if state.smoothFocus ~= false then
			if not lastSmoothLook then
				lastSmoothLook = lookPt
			else
				local k = math.clamp(dt * 7.5, 0, 1)
				lastSmoothLook = lastSmoothLook:Lerp(lookPt, k)
			end
			finalCf = CFrame.lookAt(finalCf.Position, lastSmoothLook)
		else
			finalCf = CFrame.lookAt(finalCf.Position, lookPt)
		end
	end

	if state.shake then
		local t = os.clock()
		local sx = math.sin(t * 2.7) * 0.14 + math.cos(t * 6.1) * 0.05
		local sy = math.cos(t * 2.1) * 0.12 + math.sin(t * 5.3) * 0.04
		finalCf = finalCf * CFrame.new(sx, sy, 0) * CFrame.Angles(math.rad(sy * 1.6), math.rad(sx * 1.4), 0)
	end

	if ease ~= 'cut' then
		if not lastSmoothPos then
			lastSmoothPos = finalCf.Position
		else
			local pk = math.clamp(dt * 8.5, 0, 1)
			lastSmoothPos = lastSmoothPos:Lerp(finalCf.Position, pk)
			finalCf = CFrame.new(lastSmoothPos) * finalCf.Rotation
		end
	else
		lastSmoothPos = finalCf.Position
	end
	lastComputedCf = finalCf

	if not state.watching then return end
	local cam = workspace.CurrentCamera
	if not cam then return end

	local baseFov = math.clamp(tonumber(state.fov) or 70, 20, 115)
	if state.autoFov and lookPt then
		local dist = math.max(5, (lookPt - finalCf.Position).Magnitude)
		baseFov = math.clamp(48 / (0.1 * dist), 22, 92)
	end
	if state.beatFov then
		local audioSub = (shared and shared.audioLevels and shared.audioLevels.sub) or 0
		if audioSub > 0.08 then

			baseFov = math.clamp(baseFov - math.clamp(audioSub * 14, 0, 14), 20, 115)
		else
			local bpm = (shared and shared.getMasterBpm and shared.getMasterBpm()) or 120
			local beatPhase = (os.clock() * (bpm / 60)) % 1
			local punch = math.pow(math.max(0, 1 - beatPhase * 2.5), 2) * 8
			baseFov = math.clamp(baseFov - punch, 20, 115)
		end
	end

	if cam.CameraType ~= Enum.CameraType.Scriptable then
		cam.CameraType = Enum.CameraType.Scriptable
	end
	if not lastSmoothFov then lastSmoothFov = baseFov else lastSmoothFov = lastSmoothFov + (baseFov - lastSmoothFov) * math.clamp(dt * 10, 0, 1) end
	cam.CFrame = finalCf
	cam.FieldOfView = lastSmoothFov

	if state.dof then
		if not dofEffect or not dofEffect.Parent then
			dofEffect = lighting:FindFirstChild('BlurCamDOF') or Instance.new('DepthOfFieldEffect')
			dofEffect.Name = 'BlurCamDOF'
			dofEffect.Parent = lighting
		end
		dofEffect.Enabled = true
		dofEffect.FocusDistance = lookPt and (lookPt - finalCf.Position).Magnitude or 45
		dofEffect.InFocusRadius = 28
		dofEffect.NearIntensity = 0.25
		dofEffect.FarIntensity = 0.25
	elseif dofEffect then
		dofEffect.Enabled = false
	end

	local bSz = math.clamp(tonumber(state.blurSize) or 0, 0, 24)
	if bSz > 0.1 then
		if not blurEffect or not blurEffect.Parent then
			blurEffect = lighting:FindFirstChild('BlurCamBlur') or Instance.new('BlurEffect')
			blurEffect.Name = 'BlurCamBlur'
			blurEffect.Parent = lighting
		end
		blurEffect.Enabled = true
		blurEffect.Size = bSz
	elseif blurEffect then
		blurEffect.Enabled = false
	end

	local sat = math.clamp(tonumber(state.saturation) or 0, -1, 1)
	if math.abs(sat) > 0.02 then
		if not colorEffect or not colorEffect.Parent then
			colorEffect = lighting:FindFirstChild('BlurCamColor') or Instance.new('ColorCorrectionEffect')
			colorEffect.Name = 'BlurCamColor'
			colorEffect.Parent = lighting
		end
		colorEffect.Enabled = true
		colorEffect.Saturation = sat
	elseif colorEffect then
		colorEffect.Enabled = false
	end
end

local function hideCamParts()
	local root = getCamsRig()
	if not root then return end
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA('BasePart') then
			d.Transparency = 1
			d.LocalTransparencyModifier = 1
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		elseif d:IsA('Decal') or d:IsA('Texture') then
			d.Transparency = 1
		elseif d:IsA('SurfaceGui') or d:IsA('BillboardGui') then
			d.Enabled = false
		end
	end
end

function cams.init(sharedMod, fixMod, graphMod)
	hideCamParts()
	shared = sharedMod
	fixtureEngine = fixMod
	graphEngine = graphMod
	if shared and type(shared.camState) == 'table' then
		for k, v in pairs(shared.camState) do state[k] = v end
	end
	task.defer(ensureWatchGui)

	userInput.InputBegan:Connect(function(inp, _gp)
		if not state.watching then return end
		if userInput:GetFocusedTextBox() ~= nil then return end
		if inp.KeyCode == Enum.KeyCode.Escape or inp.KeyCode == Enum.KeyCode.Backspace then
			cams.setWatching(false)
		end
	end)
	local lp = players.LocalPlayer
	if lp then
		lp.CharacterAdded:Connect(function()
			if state.watching then
				cams.setWatching(false)
			end
		end)
	end
	runService.RenderStepped:Connect(stepCams)
end

return cams
