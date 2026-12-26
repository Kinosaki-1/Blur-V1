--[[
  the Tools & Quick Search palette (F2 / ~) ! includes Auto-Build Starter Show,
  Patch Sheet, Live Fixture Sheet, Screen Lock (4-corner unlock), Show Mode Lock,
  Atmosphere & Mood Presets, 1-Click Aim at 3D, and Live FPS Monitor
]]
local runService = game:GetService('RunService')
local userInput = game:GetService('UserInputService')

local proTools = {}

local shared = nil
local common = nil
local fixtureEngine = nil
local effectEngine = nil
local stepEngine = nil
local camsEngine = nil
local crowdEngine = nil

function proTools.init(deps)
	shared = deps.shared
	common = deps.common
	fixtureEngine = deps.fixtureEngine
	effectEngine = deps.effectEngine
	stepEngine = deps.stepEngine
	camsEngine = deps.camsEngine
	crowdEngine = deps.crowdEngine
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

proTools.ATMO_PRESETS = {
	{name = 'Dark Warehouse',   density = 0.36, haze = 2.4, color = {32, 38, 52},   brightness = 0.6, clockTime = 23.0},
	{name = 'Heavy Club Haze',  density = 0.52, haze = 5.5, color = {45, 52, 74},   brightness = 0.4, clockTime = 0.5},
	{name = 'Neon Arena',       density = 0.40, haze = 3.2, color = {55, 35, 85},   brightness = 0.8, clockTime = 22.0},
	{name = 'Golden Sunset',    density = 0.28, haze = 1.8, color = {255, 165, 95}, brightness = 2.2, clockTime = 18.2},
	{name = 'Daylight Festival',density = 0.20, haze = 0.5, color = {205, 225, 255},brightness = 3.0, clockTime = 13.5},
}

function proTools.openAtmosphereModal(modalHost)
	if shared.can and not shared.can('changeClock') then
		modalHost:openAlert('Restricted', 'you do not have permission to change atmosphere / clock')
		return
	end
	if not proTools._baselineLighting then
		local lgt = game:GetService('Lighting')
		local atmo = lgt:FindFirstChildOfClass('Atmosphere')
		proTools._baselineLighting = {
			name = 'Original Lighting',
			clockTime = lgt.ClockTime,
			brightness = lgt.Brightness,
			density = atmo and atmo.Density or 0.25,
			haze = atmo and atmo.Haze or 1.0,
			color = atmo and {math.round(atmo.Color.R * 255), math.round(atmo.Color.G * 255), math.round(atmo.Color.B * 255)} or {199, 170, 107},
		}
	end
	local opts = {
		{
			label = 'Restore Original Lighting',
			onClick = function()
				shared.sendAction('atmosphere', proTools._baselineLighting)
			end,
		},
	}
	for _, ap in ipairs(proTools.ATMO_PRESETS) do
		table.insert(opts, {
			label = ap.name,
			onClick = function()
				shared.sendAction('atmosphere', ap)
			end,
		})
	end
	modalHost:openMenu('atmosphere & mood presets', 'apply instant venue haze, fog & lighting mood', opts)
end

function proTools.openPatchSheet(modalHost)
	local avail = (fixtureEngine and fixtureEngine.getAvailableFixtures) and fixtureEngine.getAvailableFixtures() or {}
	local modal = modalHost:openCustom({
		title = 'fixture patch sheet',
		subtitle = 'inspect patched Rig.main fixtures, blink to identify, or invert mirrored Pan / Tilt',
		width = 860,
		height = 540,
		actions = {{kind = 'close'}},
	})
	local body = modal.body
	local scroll = Instance.new('ScrollingFrame')
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.ScrollBarThickness = 5
	scroll.ZIndex = 6
	scroll.Parent = body
	local ll = Instance.new('UIListLayout')
	ll.Padding = UDim.new(0, 8)
	ll.SortOrder = Enum.SortOrder.LayoutOrder
	ll.Parent = scroll

	shared.fixtureInverts = shared.fixtureInverts or {}

	for idx, fxName in ipairs(avail) do
		local units = fixtureEngine.getUnits(fxName, 'main') or {}
		local inv = shared.fixtureInverts[fxName] or {pan = false, tilt = false}
		shared.fixtureInverts[fxName] = inv

		local row = Instance.new('Frame')
		row.LayoutOrder = idx
		row.Size = UDim2.new(1, -8, 0, 56)
		row.BackgroundColor3 = common.color.tile
		row.BorderSizePixel = 0
		row.ZIndex = 7
		row.Parent = scroll
		makeCorner(row, 12)
		makeStroke(row, common.color.stroke, 1.2, 0.25)

		local title = Instance.new('TextLabel')
		title.Position = UDim2.fromOffset(16, 6)
		title.Size = UDim2.new(0.44, -16, 0, 24)
		title.BackgroundTransparency = 1
		title.FontFace = common.font.bold
		title.Text = fxName
		title.TextColor3 = common.color.white
		title.TextSize = 16
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.ZIndex = 8
		title.Parent = row

		local sub = Instance.new('TextLabel')
		sub.Position = UDim2.fromOffset(16, 30)
		sub.Size = UDim2.new(0.44, -16, 0, 18)
		sub.BackgroundTransparency = 1
		sub.FontFace = common.font.mono
		sub.Text = `{#units} patched units`
		sub.TextColor3 = common.color.textDim
		sub.TextSize = 12
		sub.TextXAlignment = Enum.TextXAlignment.Left
		sub.ZIndex = 8
		sub.Parent = row

		local function rowBtn(txt, rx, w, on, fn)
			local b = Instance.new('TextButton')
			b.AnchorPoint = Vector2.new(1, 0.5)
			b.Position = UDim2.new(1, rx, 0.5, 0)
			b.Size = UDim2.fromOffset(w, 34)
			b.BackgroundColor3 = on and common.color.white or common.color.black
			b.AutoButtonColor = false
			b.FontFace = common.font.semiBold
			b.Text = txt
			b.TextColor3 = on and common.color.black or common.color.white
			b.TextSize = 13
			b.ZIndex = 8
			b.Parent = row
			makeCorner(b, 8)
			makeStroke(b, common.color.stroke, 1, 0.3)
			b.MouseButton1Click:Connect(fn)
			return b
		end

		rowBtn('Identify', -260, 94, false, function()
			local sel = {{fixture = fxName, module = 'main', all = true}}
			fixtureEngine.locateSelections(sel, true)
			task.delay(1.2, function()
				fixtureEngine.setAttrOnSelections(sel, 'dim', 0, 'slider', true)
			end)
		end)

		local panBtn
		panBtn = rowBtn(inv.pan and 'Inv Pan: ON' or 'Inv Pan: OFF', -138, 114, inv.pan, function()
			inv.pan = not inv.pan
			for _, u in ipairs(units) do u._invertPan = inv.pan end
			panBtn.Text = inv.pan and 'Inv Pan: ON' or 'Inv Pan: OFF'
			panBtn.BackgroundColor3 = inv.pan and common.color.white or common.color.black
			panBtn.TextColor3 = inv.pan and common.color.black or common.color.white
		end)

		local tiltBtn
		tiltBtn = rowBtn(inv.tilt and 'Inv Tilt: ON' or 'Inv Tilt: OFF', -14, 114, inv.tilt, function()
			inv.tilt = not inv.tilt
			for _, u in ipairs(units) do u._invertTilt = inv.tilt end
			tiltBtn.Text = inv.tilt and 'Inv Tilt: ON' or 'Inv Tilt: OFF'
			tiltBtn.BackgroundColor3 = inv.tilt and common.color.white or common.color.black
			tiltBtn.TextColor3 = inv.tilt and common.color.black or common.color.white
		end)
	end
end

function proTools.aimSelectionsAtPoint(worldPt, spreadDeg)
	if not fixtureEngine or not shared.selections or #shared.selections == 0 then return 0 end
	local units = fixtureEngine.resolveSelections(shared.selections, false)
	local spread = tonumber(spreadDeg) or 0
	local count = #units
	local aimed = 0
	for i, u in ipairs(units) do
		if u.model then
			local pos = u.model:GetPivot().Position
			local dir = worldPt - pos
			if dir.Magnitude > 0.1 then
				local yaw = math.deg(math.atan2(dir.X, dir.Z))
				local horiz = math.sqrt(dir.X * dir.X + dir.Z * dir.Z)
				local pitch = math.deg(math.atan2(dir.Y, math.max(0.01, horiz)))
				local fanOff = (count > 1 and spread ~= 0) and (((i - 1) / (count - 1) - 0.5) * 2 * spread) or 0
				local panVal = math.clamp(yaw + fanOff, -270, 270)
				local tiltVal = math.clamp(pitch, -125, 125)
				local oneSel = {{fixture = u.fixture, module = u.module, all = false, indices = {u.index}}}
				fixtureEngine.setAttrOnSelections(oneSel, 'pan', panVal, 'slider', true)
				fixtureEngine.setAttrOnSelections(oneSel, 'tilt', tiltVal, 'slider', true)
				aimed += 1
			end
		end
	end
	return aimed
end

function proTools.openAimModal(modalHost)
	if not shared.selections or #shared.selections == 0 then
		modalHost:openAlert('no selection', 'select moving heads or a group first before aiming')
		return
	end
	local spread = 0
	local targets = {
		{name = 'Stage Center',  pt = Vector3.new(76, 70, -265)},
		{name = 'DJ Booth',      pt = Vector3.new(76, 70, -278)},
		{name = 'Crowd Center',  pt = Vector3.new(76, 70, -315)},
		{name = 'My Avatar',     pt = nil},
	}
	local opts = {
		{
			label = `Set Spread / Fan: {spread}°`,
			onClick = function()
				modalHost:openSlider({
					title = 'aim fan spread (degrees)', min = 0, max = 45, initial = spread, integer = true,
					onAccept = function(v)
						spread = math.round(v)
						proTools.aimSelectionsAtPoint(Vector3.new(76, 70, -265), spread)
					end,
				})
			end,
		},
	}
	for _, t in ipairs(targets) do
		table.insert(opts, {
			label = 'Aim at ' .. t.name,
			onClick = function()
				local pt = t.pt
				if not pt then
					local lp = game:GetService('Players').LocalPlayer
					local r = lp and lp.Character and lp.Character:FindFirstChild('HumanoidRootPart')
					pt = r and r.Position or Vector3.new(76, 70, -300)
				end
				local n = proTools.aimSelectionsAtPoint(pt, spread)
				modalHost:openAlert('aimed fixtures', `converged {n} fixtures onto {t.name}`)
			end,
		})
	end
	modalHost:openMenu('1-click aim at 3d point', 'automatically compute Pan & Tilt to converge selected fixtures', opts)
end

function proTools.autoBuildStarterShow(modalHost)
	local avail = (fixtureEngine and fixtureEngine.getAvailableFixtures) and fixtureEngine.getAvailableFixtures() or {}
	if #avail == 0 then
		modalHost:openAlert('no fixtures', 'no fixtures found inside Rig.main')
		return
	end
	local sf = shared.showfile
	if not sf then return end
	sf.tabs = sf.tabs or {}
	sf.tabsOrder = sf.tabsOrder or {}

	local function skAt(idx, w)
		return `{math.floor(idx / w) + 1},{(idx % w) + 1}`
	end

	local allLightSels = {}
	local grpSlots = {}
	local slotN = 1
	local primaryFx = avail[1]
	for _, fxName in ipairs(avail) do
		local low = fxName:lower()
		if low ~= 'hoist' and low ~= 'pyro' and low ~= 'fireworks' and low ~= 'speakers' and low ~= 'drones' then
			table.insert(allLightSels, {fixture = fxName, module = 'main', all = true})
			if primaryFx == avail[1] and (low:find('profile') or low:find('wash') or low:find('beam') or low:find('jdc')) then
				primaryFx = fxName
			end
		end
	end
	if #allLightSels > 0 then
		grpSlots[skAt(slotN, 4)] = {name = 'All Lights', selections = allLightSels}
		slotN += 1
	end
	for _, fxName in ipairs(avail) do
		if slotN < 12 then
			grpSlots[skAt(slotN, 4)] = {name = fxName, selections = {{fixture = fxName, module = 'main', all = true}}}
			slotN += 1
		end
	end

	local primarySel = (#allLightSels > 0) and allLightSels or {{fixture = primaryFx, module = 'main', all = true}}
	local primaryType = (primaryFx .. ':main')

	local primaryUnits = (fixtureEngine.resolveSelections and fixtureEngine.resolveSelections(primarySel, false)) or {}
	local function makeLookForUnits(attrs)
		local lk = {}
		for _, u in ipairs(primaryUnits) do
			local entry = {}
			for k, v in attrs do entry[k] = v end
			lk[u.uid] = entry
		end
		return lk
	end

	local colorDefs = {
		{'White', {{255, 255, 255}}},
		{'Warm', {{255, 210, 155}}, {scope = 'universal', universal = {red = 100, green = 82, blue = 60}, byType = {[primaryType] = {red = 100, green = 78, blue = 52}}}},
		{'Red', {{255, 20, 20}}},
		{'Amber', {{255, 130, 0}}},
		{'Yellow', {{255, 235, 20}}},
		{'Green', {{20, 255, 70}}},
		{'Cyan', {{0, 225, 255}}},
		{'Blue', {{20, 80, 255}}},
		{'Purple', {{160, 40, 255}}},
		{'Magenta', {{255, 20, 180}}},
		{'Red/Blue', {{255, 20, 20}, {20, 80, 255}}},
	}
	local colSlots = {}
	for i, cd in ipairs(colorDefs) do
		local slotData = {name = cd[1], colors = cd[2], mode = (#cd[2] > 1) and 'gradient' or 'single'}
		if cd[3] then
			for k, v in cd[3] do slotData[k] = v end
		end
		colSlots[skAt(i, 4)] = slotData
	end

	local intSlots = {
		['1,2'] = {name = '0% Out', value = 0},
		['1,3'] = {name = '25%', value = 25},
		['1,4'] = {name = '50%', value = 50},
		['2,1'] = {name = '75%', value = 75},
		['2,2'] = {name = '100% Full', value = 100},
	}

	local effSlots = {
		['1,2'] = {name = 'Dim Wave (Spd)', layers = {{attribute = 'dim', form = 'sine', scale = 'absolute', rangeFrom = 0, rangeTo = 100, phaseFrom = 0, phaseTo = 360, bpm = '.../Faders & Playbacks/Dim Spd', group = primarySel}}},
		['1,3'] = {name = 'Spatial X Wave', layers = {{attribute = 'dim', form = 'sine', scale = 'absolute', rangeFrom = 0, rangeTo = 100, phaseFrom = 0, phaseTo = 360, phaseAxis = 'x', bpm = '.../Faders & Playbacks/Dim Spd', group = primarySel}}},
		['1,4'] = {name = 'Radial 3D Wave', layers = {{attribute = 'dim', form = 'sine', scale = 'absolute', rangeFrom = 0, rangeTo = 100, phaseFrom = 0, phaseTo = 360, phaseAxis = 'radial', bpm = '.../Faders & Playbacks/Dim Spd', group = primarySel}}},
		['1,5'] = {name = 'Sweep L/H', layers = {
			{attribute = 'red', form = 'sine', scale = 'absolute', rangeFrom = '.../sweep/L#r', rangeTo = '.../sweep/H#r', phaseFrom = 0, phaseTo = 360, bpm = '.../Faders & Playbacks/Dim Spd', group = primarySel},
			{attribute = 'green', form = 'sine', scale = 'absolute', rangeFrom = '.../sweep/L#g', rangeTo = '.../sweep/H#g', phaseFrom = 0, phaseTo = 360, bpm = '.../Faders & Playbacks/Dim Spd', group = primarySel},
			{attribute = 'blue', form = 'sine', scale = 'absolute', rangeFrom = '.../sweep/L#b', rangeTo = '.../sweep/H#b', phaseFrom = 0, phaseTo = 360, bpm = '.../Faders & Playbacks/Dim Spd', group = primarySel},
		}},
		['2,1'] = {name = 'Circle (MoveSpd)', layers = {
			{attribute = 'pan', form = 'sine', scale = 'relative', rangeFrom = -35, rangeTo = 35, phaseFrom = 0, phaseTo = 360, bpm = '.../Faders & Playbacks/Move Spd', group = primarySel},
			{attribute = 'tilt', form = 'cosine', scale = 'relative', rangeFrom = -25, rangeTo = 25, phaseFrom = 0, phaseTo = 360, bpm = '.../Faders & Playbacks/Move Spd', group = primarySel},
		}},
		['2,2'] = {name = 'Audio Sub Pulse', layers = {{attribute = 'dim', form = 'flat+', scale = 'absolute', rangeFrom = 0, rangeTo = '.../audio/sub', phaseFrom = 0, phaseTo = 0, group = primarySel}}},
	}

	local stepSlots = {
		['1,2'] = {
			name = 'MIB Dark Move',
			mibEnabled = true,
			entries = {
				{wait = 0, group = primarySel, attribute = 'dim', rangeFrom = 100, rangeTo = 0, attack = 0.2, dwell = 0.8, decay = 0},
				{wait = 0.5, group = primarySel, attribute = 'tilt', rangeFrom = 0, rangeTo = 55, attack = 0.3, dwell = 1.0, decay = 0},
				{wait = 1.2, group = primarySel, attribute = 'dim', rangeFrom = 0, rangeTo = 100, attack = 0.4, dwell = 1.5, decay = 0.4},
			},
		},
		['1,3'] = {
			name = 'Dim Pulse Step',
			mibEnabled = false,
			entries = {
				{wait = 0, group = primarySel, attribute = 'dim', rangeFrom = 0, rangeTo = 100, attack = 0.3, dwell = 1.2, decay = 0.3},
			},
		},
	}

	local btSlots = {
		['1,2'] = {name = 'Odds', order = 'normal', interleave = 2, interleaveOffset = 1},
		['1,3'] = {name = 'Evens', order = 'normal', interleave = 2, interleaveOffset = 2},
		['1,4'] = {name = 'Center Wipe', order = 'normal', interleave = 1, wings = 2, delayTo = 0.8, fadeTo = 0.4, sweepMode = 'center-out'},
		['1,5'] = {name = 'Reverse', order = 'reverse', interleave = 1},
		['2,1'] = {name = 'Spatial X', order = 'x', interleave = 1, delayTo = 0.6, fadeTo = 0.3, sweepMode = 'left'},
	}

	local fadSlots = {
		['1'] = {name = 'Grand', from = 0, to = 100, integer = true, master = 'grand', value = 100},
		['2'] = {name = 'ProgTime', from = 0, to = 10, integer = false, master = 'progTime', value = 1.5},
		['3'] = {name = 'Dim Spd', from = 20, to = 240, integer = true, master = 'speed', value = 120, bpm = 120, mult = 1.0, paused = false},
		['4'] = {name = 'Move Spd', from = 20, to = 240, integer = true, master = 'speed', value = 80, bpm = 80, mult = 1.0, paused = false},
		['5'] = {name = primaryFx .. ' Dim', from = 0, to = 100, integer = true, master = 'type', targetType = primaryType, targetAttr = 'dim', value = 100},
		['6'] = {name = 'All Grp Dim', from = 0, to = 100, integer = true, master = 'group', targetGroup = '.../Rig Groups/All Lights', targetAttr = 'dim', value = 100},
		['7'] = {
			name = 'Red Temp', from = 0, to = 100, integer = true, master = 'playback',
			faderMode = 'temp', priority = 'normal', offOnOverwrite = false, inTime = 0.2, offTime = 0.8, value = 0,
			look = makeLookForUnits({dim = 100, red = 100, green = 0, blue = 0, tilt = 45}),
		},
	}

	local cueFadSlots = {
		['1'] = {
			name = 'Red Base', from = 0, to = 100, integer = true, master = 'playback',
			priority = 'normal', offOnOverwrite = true, faderMode = 'master', inTime = 0, offTime = 0.4, value = 0,
			look = makeLookForUnits({dim = 100, red = 100, green = 0, blue = 0}),
		},
		['2'] = {
			name = 'Blue Super', from = 0, to = 100, integer = true, master = 'playback',
			priority = 'super', offOnOverwrite = false, faderMode = 'master', inTime = 0.1, offTime = 0.5, value = 0,
			look = makeLookForUnits({dim = 100, red = 0, green = 20, blue = 100}),
		},
		['3'] = {
			name = '3-Cue Stack', from = 0, to = 100, integer = true, master = 'playback',
			priority = 'normal', faderMode = 'master', tracking = true, wrap = true, activeCue = 1, value = 0,
			cues = {
				{num = 1, name = 'Intro Blue 40%', fade = 0.6, delay = 0, trigType = 'go', look = makeLookForUnits({dim = 40, red = 10, green = 40, blue = 100, tilt = 0})},
				{num = 2, name = 'Verse Full (Tracked)', fade = 0.5, delay = 0, trigType = 'go', look = makeLookForUnits({dim = 100})},
				{num = 3, name = 'Chorus Warm Lift', fade = 0.8, delay = 0, trigType = 'go', look = makeLookForUnits({dim = 100, red = 100, green = 78, blue = 40, tilt = 50})},
			},
		},
		['4'] = {
			name = 'Auto Time Q', from = 0, to = 100, integer = true, master = 'playback',
			priority = 'normal', faderMode = 'master', tracking = false, wrap = true, activeCue = 1, value = 0,
			cues = {
				{num = 1, name = 'Red (1.5s)', fade = 0.3, delay = 0, trigType = 'time', trigTime = 1.5, look = makeLookForUnits({dim = 100, red = 100, green = 0, blue = 0})},
				{num = 2, name = 'Cyan (1.5s)', fade = 0.3, delay = 0, trigType = 'time', trigTime = 1.5, look = makeLookForUnits({dim = 100, red = 0, green = 90, blue = 100})},
				{num = 3, name = 'Amber (1.5s)', fade = 0.3, delay = 0, trigType = 'time', trigTime = 1.5, look = makeLookForUnits({dim = 100, red = 100, green = 55, blue = 0})},
			},
		},
		['5'] = {
			name = 'Recipe Look', from = 0, to = 100, integer = true, master = 'playback',
			priority = 'normal', faderMode = 'master', value = 0,
			recipes = {
				{group = '.../Rig Groups/All Lights', presets = {color = '.../Colors/Warm', intensity = '.../Intensity/100% Full'}},
			},
		},
	}

	local songSlots = {
		['1,2'] = {name = 'Test Song', songId = 'rbxassetid://110636313131368'},
	}

	local laserSel = {{fixture = 'laser', module = 'flat', all = true}}
	local function mkFbfFrame(panOff, tiltAmp, freq)
		local beams = {}
		for i = 1, 12 do
			local u = (i - 1) / 11
			local p = math.clamp(math.round(128 + ((u * 2 - 1) * 110) + panOff), 0, 255)
			local t = math.clamp(math.round(128 + math.sin(u * math.pi * 2 * freq + panOff * 0.05) * tiltAmp), 0, 255)
			beams[i] = {on = true, pan = p, tilt = t, trans = 0}
		end
		return {beams = beams}
	end
	local qlSlots = {
		['1,2'] = {name = 'Liquid Sky', kind = 'quickLaser', shape = 'liquidSky', beamMode = 'sheet', colorMode = 'sweepLH', spread = 95, waveAmp = 80, waveFreq = 2, density = 12, mirrorPair = true, triggerMode = 'solo', group = laserSel},
		['1,3'] = {name = 'Flat Horizon', kind = 'quickLaser', shape = 'horizonSweep', shapeFx = 'wave', colorMode = 'fixture', spread = 95, waveAmp = 65, waveFreq = 1, density = 12, mirrorPair = false, triggerMode = 'solo', group = laserSel},
		['1,4'] = {name = 'Cone Tunnel', kind = 'quickLaser', shape = 'coneTunnel', scrollSpeed = 0.5, colorMode = 'rainbow', spread = 85, waveAmp = 65, waveFreq = 2, density = 12, mirrorPair = true, triggerMode = 'solo', group = laserSel},
		['1,5'] = {name = '3D Mobius', kind = 'quickLaser', shape = 'ribbon3D', shapeFx = 'twist', colorMode = 'sweepLH', spread = 90, waveAmp = 80, waveFreq = 2, density = 12, mirrorPair = true, triggerMode = 'solo', group = laserSel},
		['2,1'] = {name = 'Spirograph', kind = 'quickLaser', shape = 'spirograph', scrollSpeed = 0.4, colorMode = 'rainbow', spread = 88, waveAmp = 75, waveFreq = 3, density = 12, mirrorPair = true, triggerMode = 'solo', group = laserSel},
		['2,2'] = {name = 'Star 5', kind = 'quickLaser', shape = 'star5', scrollSpeed = 0.3, colorMode = 'sweepLH', spread = 85, waveAmp = 70, waveFreq = 1, density = 12, mirrorPair = false, triggerMode = 'solo', group = laserSel},
		['2,3'] = {name = 'Hexagon', kind = 'quickLaser', shape = 'hexagon', shapeFx = 'roll', colorMode = 'altLH', spread = 85, waveAmp = 65, waveFreq = 1, density = 12, mirrorPair = true, triggerMode = 'solo', group = laserSel},
		['2,4'] = {name = 'Triangle', kind = 'quickLaser', shape = 'triangle', scrollSpeed = 0.6, colorMode = 'sweepLH', spread = 85, waveAmp = 65, waveFreq = 1, density = 12, mirrorPair = true, triggerMode = 'solo', group = laserSel},
		['2,5'] = {name = 'Sine Ribbon', kind = 'quickLaser', shape = 'sineRibbon', beamMode = 'sheet', colorMode = 'sweepLH', spread = 95, waveAmp = 85, waveFreq = 2, density = 12, mirrorPair = true, triggerMode = 'solo', group = laserSel},
		['3,1'] = {name = 'Double Fan X', kind = 'quickLaser', shape = 'doubleFan', colorMode = 'altLH', spread = 90, waveAmp = 85, waveFreq = 1, density = 12, mirrorPair = true, triggerMode = 'solo', group = laserSel},
		['3,2'] = {name = 'Spiral Vortex', kind = 'quickLaser', shape = 'spiral', scrollSpeed = 0.8, colorMode = 'rainbow', spread = 88, waveAmp = 80, waveFreq = 2, density = 12, mirrorPair = true, triggerMode = 'solo', group = laserSel},
		['3,3'] = {name = 'Lissajous', kind = 'quickLaser', shape = 'lissajous', colorMode = 'sweepLH', spread = 85, waveAmp = 80, waveFreq = 3, density = 12, mirrorPair = true, triggerMode = 'solo', group = laserSel},
		['3,4'] = {name = 'Split Beams', kind = 'quickLaser', shape = 'splitBeams', shapeFx = 'wave', colorMode = 'altLH', spread = 92, waveAmp = 70, waveFreq = 2, density = 12, mirrorPair = true, triggerMode = 'solo', group = laserSel},
		['3,5'] = {name = 'Chaser Dots', kind = 'quickLaser', shape = 'chaserDots', colorMode = 'altLH', spread = 95, waveAmp = 45, waveFreq = 1, density = 12, mirrorPair = false, triggerMode = 'solo', group = laserSel},
		['4,1'] = {name = 'Audio Scope', kind = 'quickLaser', shape = 'audioScope', colorMode = 'sweepLH', spread = 95, waveAmp = 95, waveFreq = 2, density = 12, mirrorPair = true, triggerMode = 'solo', group = laserSel},
		['4,2'] = {name = 'Flash X', kind = 'quickLaser', shape = 'crossX', shapeFx = 'explode', colorMode = 'altLH', spread = 95, waveAmp = 90, waveFreq = 2, density = 12, mirrorPair = true, triggerMode = 'flash', group = laserSel},
		['4,3'] = {
			name = 'FBF Wave 12', kind = 'laserFrames', interp = 'smooth', fps = 3, loop = true,
			group = laserSel, triggerMode = 'solo',
			frames = {
				mkFbfFrame(0, 85, 1),
				mkFbfFrame(14, 95, 1.5),
				mkFbfFrame(0, -85, 1),
				mkFbfFrame(-14, -95, 1.5),
			},
		},
	}

	local qlTcSlots = {
		['1,2'] = {
			name = 'Laser Show',
			duration = 32,
			loop = true,
			tracks = {
				{
					id = 'tr_shapes',
					name = 'QuickLaser Shapes',
					clips = {
						{id = 'qs1', kind = 'effect', label = 'Liquid Sky', startTime = 0, duration = 4, slotPath = '.../QuickLaser Shapes/Liquid Sky'},
						{id = 'qs2', kind = 'effect', label = 'Cone Tunnel', startTime = 4, duration = 4, slotPath = '.../QuickLaser Shapes/Cone Tunnel'},
						{id = 'qs3', kind = 'effect', label = '3D Mobius', startTime = 8, duration = 4, slotPath = '.../QuickLaser Shapes/3D Mobius'},
						{id = 'qs4', kind = 'effect', label = 'Spirograph', startTime = 12, duration = 4, slotPath = '.../QuickLaser Shapes/Spirograph'},
						{id = 'qs5', kind = 'effect', label = 'Hexagon', startTime = 16, duration = 4, slotPath = '.../QuickLaser Shapes/Hexagon'},
						{id = 'qs6', kind = 'effect', label = 'Double Fan X', startTime = 20, duration = 4, slotPath = '.../QuickLaser Shapes/Double Fan X'},
						{id = 'qs7', kind = 'effect', label = 'Spiral Vortex', startTime = 24, duration = 4, slotPath = '.../QuickLaser Shapes/Spiral Vortex'},
						{id = 'qs8', kind = 'effect', label = 'FBF Wave 12', startTime = 28, duration = 4, slotPath = '.../QuickLaser Shapes/FBF Wave 12'},
					},
				},
				{
					id = 'tr_lc',
					name = 'Live Control + QuickFX',
					clips = {
						{id = 'lc1', kind = 'laserLC', label = 'Intro Zoom Up', startTime = 0, duration = 4, patch = {sizeX = 40, sizeY = 40, autoZoomTarget = 100, rotX = 0, rotY = 0, rotZ = 0, brightness = 100, visiblePoints = 100, mirrorPair = true, blackout = false, qfx = {l1 = 'none', l2 = 'none', l3 = 'sweepLH', l4 = 'none'}}},
						{id = 'lc2', kind = 'laserLC', label = 'Tunnel 3D Spin', startTime = 4, duration = 4, patch = {autoZoomTarget = false, sizeX = 110, sizeY = 110, rotZ = 45, qfx = {l1 = 'beatZoom', l2 = 'rot3DY', l3 = 'rainbow', l4 = 'none'}}},
						{id = 'lc3', kind = 'laserLC', label = 'Mobius 3D Tilt', startTime = 8, duration = 4, patch = {rotX = 30, rotY = -25, rotZ = 0, qfx = {l1 = 'breathe', l2 = 'rot3DX', l3 = 'sweepLH', l4 = 'fadeBeat'}}},
						{id = 'lc4', kind = 'laserLC', label = 'Spiro Hue Beat', startTime = 12, duration = 4, patch = {rotX = 0, rotY = 0, rotZ = 60, qfx = {l1 = 'invertPulse', l2 = 'spinZ', l3 = 'hueBeat', l4 = 'none'}}},
						{id = 'lc5', kind = 'laserLC', label = 'Hex Split Chase', startTime = 16, duration = 4, patch = {rotZ = -45, qfx = {l1 = 'beatZoom', l2 = 'rockZ', l3 = 'warmCold', l4 = 'splitChase'}}},
						{id = 'lc6', kind = 'laserLC', label = 'Fan X Strobe', startTime = 20, duration = 4, patch = {rotZ = 0, qfx = {l1 = 'audioZoom', l2 = 'waveBounce', l3 = 'altLH', l4 = 'strobe'}}},
						{id = 'lc7', kind = 'laserLC', label = 'Vortex Sparkle', startTime = 24, duration = 4, patch = {rotZ = 90, qfx = {l1 = 'beatZoom', l2 = 'rot3DY', l3 = 'rainbow', l4 = 'randomSparkle'}}},
						{id = 'lc8', kind = 'laserLC', label = 'Outro Zoom Out', startTime = 28, duration = 4, patch = {rotZ = 0, autoZoomTarget = 0, qfx = {l1 = 'none', l2 = 'none', l3 = 'sweepLH', l4 = 'none'}}},
					},
				},
			},
		},
		['1,3'] = {
			name = 'Audio Reactive',
			duration = 16,
			loop = true,
			tracks = {
				{
					id = 'tr_ar',
					name = 'Audio Shapes',
					clips = {
						{id = 'ar1', kind = 'effect', label = 'Audio Scope', startTime = 0, duration = 4, slotPath = '.../QuickLaser Shapes/Audio Scope'},
						{id = 'ar2', kind = 'effect', label = 'Split Beams', startTime = 4, duration = 4, slotPath = '.../QuickLaser Shapes/Split Beams'},
						{id = 'ar3', kind = 'effect', label = 'Lissajous', startTime = 8, duration = 4, slotPath = '.../QuickLaser Shapes/Lissajous'},
						{id = 'ar4', kind = 'effect', label = 'Chaser Dots', startTime = 12, duration = 4, slotPath = '.../QuickLaser Shapes/Chaser Dots'},
					},
				},
				{
					id = 'tr_ar_lc',
					name = 'Audio LC',
					clips = {
						{id = 'arlc1', kind = 'laserLC', label = 'Audio Punch', startTime = 0, duration = 16, patch = {sizeX = 100, sizeY = 100, autoZoomTarget = false, audioPunch = true, mirrorPair = true, blackout = false, qfx = {l1 = 'audioZoom', l2 = 'rockZ', l3 = 'sweepLH', l4 = 'none'}}},
					},
				},
			},
		},
	}

	local tdGifSlots = {}
	local tdEng = shared.tdRuntime and shared.tdRuntime.getEngine and shared.tdRuntime.getEngine()
	local tdPresets = tdEng and tdEng.Presets and tdEng.Presets.LIST or {}
	local tdCoords = {'1,2', '1,3', '1,4', '2,1', '2,2', '2,3'}
	for i, pr in ipairs(tdPresets) do
		local coord = tdCoords[i]
		if coord and pr.buildGraph then
			tdGifSlots[coord] = {name = pr.name, nodeGraph = pr.buildGraph()}
		end
	end
	local function makeDispRange(a, b)
		local list = {}
		for i = a, b do table.insert(list, i) end
		return {{fixture = 'display', module = 'main', indices = list}}
	end
	local tdDispGroupSlots = {
		['1,2'] = {name = 'All Displays',    selections = {{fixture = 'display', module = 'main', all = true}}},
		['1,3'] = {name = 'Center Wall',     selections = makeDispRange(1, 30)},
		['1,4'] = {name = 'Angled Wings',    selections = makeDispRange(31, 50)},
		['2,1'] = {name = 'DJ Booth Overlay',selections = makeDispRange(51, 54)},
		['2,2'] = {name = 'Overhead Canopy', selections = makeDispRange(55, 60)},
	}

	local tab1Name = 'Busking 1'
	local tab2Name = 'Busking 2'
	if not sf.tabs[tab1Name] then table.insert(sf.tabsOrder, tab1Name) end
	if not sf.tabs[tab2Name] then table.insert(sf.tabsOrder, tab2Name) end
	sf.tabs[tab1Name] = {
		name = tab1Name,
		pages = {
			[1] = {
				name = 'w1-2 busk',
				windows = {
					{id = 'auto_grp', kind = 'group', name = 'Rig Groups', x = 0, y = 0, w = 4, h = 3, slots = grpSlots},
					{id = 'auto_col', kind = 'color', name = 'Colors', x = 0, y = 3, w = 4, h = 3, slots = colSlots},
					{id = 'auto_int', kind = 'intensity', name = 'Intensity', x = 0, y = 6, w = 4, h = 2, slots = intSlots},
					{id = 'auto_eff', kind = 'effect', name = 'Effects', x = 4, y = 0, w = 5, h = 4, slots = effSlots},
					{id = 'auto_stp', kind = 'step', name = 'Steps (MIB)', x = 4, y = 4, w = 5, h = 2, slots = stepSlots},
					{id = 'auto_bt', kind = 'blurtricks', name = 'Blurtricks', x = 4, y = 6, w = 5, h = 2, slots = btSlots},
					{id = 'auto_fad', kind = 'fader', name = 'Faders & Playbacks', x = 9, y = 0, w = 7, h = 8, slots = fadSlots},
				},
			},
			[2] = {
				name = 'w3 cues & audio',
				windows = {
					{id = 'auto_cues', kind = 'fader', name = 'Cue Stacks & Priority', x = 0, y = 0, w = 5, h = 8, slots = cueFadSlots},
					{id = 'auto_flw', kind = 'follow', name = 'Follow (Park Lock)', x = 5, y = 0, w = 4, h = 8, slots = {}},
					{id = 'auto_sng', kind = 'songs', name = 'Songs', x = 9, y = 0, w = 7, h = 3, slots = songSlots},
					{id = 'auto_aud', kind = 'audio', name = 'Audio Mixer', x = 9, y = 3, w = 7, h = 5, slots = {}},
				},
			},
			[3] = {
				name = 'w3-4 monitor',
				windows = {
					{id = 'auto_sheet', kind = 'fixtureSheet', name = 'Fixture Sheet', x = 0, y = 0, w = 11, h = 8},
					{id = 'auto_cmds', kind = 'commands', name = 'Command Pool', x = 11, y = 0, w = 5, h = 8},
				},
			},
			[4] = {
				name = 'stage & fx',
				windows = {
					{id = 'auto_cams', kind = 'cams', name = 'Broadcast Cams', x = 0, y = 0, w = 8, h = 8, slots = {
						['1,2'] = {name = 'Wide FOH', fromCam = '1_WideFOH', toCam = '1_WideFOH', ease = 'cut', duration = 0, fov = 65, targetMode = 'stage', bars = true, transition = 'None'},
						['1,3'] = {name = 'Stage Left', fromCam = '2_StageLeft', toCam = '2_StageLeft', ease = 'cut', duration = 0, fov = 60, targetMode = 'stage', bars = true, transition = 'Black'},
						['1,4'] = {name = 'L -> R Sweep', fromCam = '2_StageLeft', toCam = '3_StageRight', ease = 'smooth', duration = 6, fov = 55, targetMode = 'stage', bars = true, autoFov = true, transition = 'None'},
						['1,5'] = {name = 'Overhead', fromCam = '4_Overhead', toCam = '4_Overhead', ease = 'cut', duration = 0, fov = 75, targetMode = 'stage', bars = true, transition = 'White'},
					}},
					{id = 'auto_pyro', kind = 'pyro', name = 'Stage Pyro', x = 8, y = 0, w = 4, h = 4, slots = {}},
					{id = 'auto_fw', kind = 'firework', name = 'Fireworks', x = 12, y = 0, w = 4, h = 4, slots = {}},
					{id = 'auto_crowd', kind = 'crowd', name = 'Crowd Bands', x = 8, y = 4, w = 8, h = 4},
				},
			},
			[5] = {
				name = 'quicklaser',
				windows = {
					{id = 'auto_ql', kind = 'effect', name = 'QuickLaser Shapes', x = 0, y = 0, w = 5, h = 5, slots = qlSlots},
					{id = 'auto_ql_lc', kind = 'laserLC', name = 'Laser Live Control', x = 5, y = 0, w = 6, h = 5},
					{id = 'auto_ql_tc', kind = 'timecode', name = 'Laser Timecodes', x = 11, y = 0, w = 5, h = 5, slots = qlTcSlots},
					{id = 'auto_ql_tex', kind = 'texture', name = 'Beam Textures', x = 0, y = 5, w = 16, h = 3, slots = {}},
				},
			},
		},
	}
	local cDef = (shared.cascade3dEngine and shared.cascade3dEngine.createDefaultDraft) and shared.cascade3dEngine.createDefaultDraft(fixtureEngine, shared) or nil
	local cPos = (cDef and cDef.emitters and cDef.emitters[1] and cDef.emitters[1].pos) or {-3.5, 10.0, 325.0}
	local cascadeSlots = {
		['1,2'] = {
			kind = 'cascade3d', name = 'Sphere Ripple (Px)', targetMode = 'pixel', colorMode = 'gradient', combineMode = 'max', applyDim = true, applyColor = true, fade = 0.25,
			mixFader = '.../Cascade Faders/Cascade Mix', speedFader = '.../Cascade Faders/Cascade Spd', radiusFader = '.../Cascade Faders/Cascade Rad',
			emitters = {
				{id = 'e1', name = 'Center', enabled = true, pos = {cPos[1], cPos[2], cPos[3]}, rot = {0, 0, 0}, shape = 'sphere', rate = 20, radius = 75, thickness = 0.45, spacing = 18, falloff = 0.25, motion = 'static', stops = {
					{pos = 0, rgb = {0, 220, 255}}, {pos = 0.5, rgb = {155, 65, 255}}, {pos = 1, rgb = {255, 55, 165}},
				}},
			},
		},
		['1,3'] = {
			kind = 'cascade3d', name = 'Dual Box Block', targetMode = 'pixel', colorMode = 'openBlock', combineMode = 'max', applyDim = true, applyColor = true, fade = 0.2,
			emitters = {
				{id = 'e1', name = 'Left Box', enabled = true, pos = {cPos[1] + 18, cPos[2], cPos[3]}, rot = {0, 35, 15}, shape = 'box', rate = 16, radius = 60, thickness = 0.55, spacing = 16, falloff = 0.0, motion = 'static', stops = {
					{pos = 0, rgb = {255, 40, 40}}, {pos = 0.5, rgb = {0, 225, 255}}, {pos = 1, rgb = {255, 210, 40}},
				}},
				{id = 'e2', name = 'Right Box', enabled = true, pos = {cPos[1] - 18, cPos[2], cPos[3]}, rot = {0, -35, -15}, shape = 'box', rate = 16, radius = 60, thickness = 0.55, spacing = 16, falloff = 0.0, motion = 'static', stops = {
					{pos = 0, rgb = {255, 210, 40}}, {pos = 0.5, rgb = {185, 50, 255}}, {pos = 1, rgb = {40, 240, 120}},
				}},
			},
		},
		['1,4'] = {
			kind = 'cascade3d', name = 'Orbit Cross 3D', targetMode = 'main', colorMode = 'gradient', combineMode = 'max', applyDim = true, applyColor = true, fade = 0.25,
			emitters = {
				{id = 'e1', name = 'Orbit', enabled = true, pos = {cPos[1], cPos[2], cPos[3]}, rot = {25, 0, 25}, shape = 'cross', rate = 18, radius = 70, thickness = 0.42, spacing = 18, falloff = 0.3, motion = 'orbit', motionAmp = 14, motionSpeed = 0.35, stops = {
					{pos = 0, rgb = {255, 90, 20}}, {pos = 0.5, rgb = {255, 215, 60}}, {pos = 1, rgb = {255, 255, 255}},
				}},
			},
		},
		['1,5'] = {
			kind = 'cascade3d', name = 'Fader Push Wave', targetMode = 'pixel', colorMode = 'gradient', combineMode = 'max', applyDim = true, applyColor = true, fade = 0.15,
			progressFader = '.../Cascade Faders/Wave Push',
			emitters = {
				{id = 'e1', name = 'Manual', enabled = true, pos = {cPos[1], cPos[2], cPos[3]}, rot = {0, 0, 0}, shape = 'sphere', rate = 18, radius = 65, thickness = 0.5, spacing = 18, falloff = 0.2, motion = 'static', stops = {
					{pos = 0, rgb = {255, 255, 255}}, {pos = 0.5, rgb = {65, 215, 255}}, {pos = 1, rgb = {160, 55, 255}},
				}},
			},
		},
	}
	local cascadeFadSlots = {
		['1'] = {name = 'Wave Push',   from = 0, to = 100, integer = true, value = 25},
		['2'] = {name = 'Cascade Mix', from = 0, to = 100, integer = true, value = 100},
		['3'] = {name = 'Cascade Spd', from = 0, to = 100, integer = true, value = 50},
		['4'] = {name = 'Cascade Rad', from = 0, to = 100, integer = true, value = 100},
	}

	sf.tabs[tab2Name] = {
		name = tab2Name,
		pages = {
			[1] = {
				name = 'visuals',
				windows = {
					{id = 'auto_td_gif', kind = 'gif', name = 'Visuals', x = 0, y = 0, w = 7, h = 4, slots = tdGifSlots},
					{id = 'auto_td_grp', kind = 'group', name = 'Display Groups', x = 0, y = 4, w = 7, h = 4, slots = tdDispGroupSlots},
					{id = 'auto_td_sng', kind = 'songs', name = 'Songs', x = 7, y = 0, w = 9, h = 3, slots = songSlots},
					{id = 'auto_td_aud', kind = 'audio', name = 'Audio Mixer', x = 7, y = 3, w = 9, h = 5, slots = {}},
				},
			},
			[2] = {
				name = '3d cascading',
				windows = {
					{id = 'auto_c3d_fx',  kind = 'effect', name = '3D Cascades',    x = 0, y = 0, w = 9, h = 4, slots = cascadeSlots},
					{id = 'auto_c3d_grp', kind = 'group',  name = 'Rig Groups',     x = 0, y = 4, w = 9, h = 4, slots = grpSlots},
					{id = 'auto_c3d_fad', kind = 'fader',  name = 'Cascade Faders', x = 9, y = 0, w = 7, h = 8, slots = cascadeFadSlots},
				},
			},
			[3] = {
				name = 'speakers & audio',
				windows = {
					{id = 'auto_spk_grp', kind = 'group', name = 'Speaker Groups', x = 0, y = 0, w = 6, h = 4, slots = (function()
						local spkUnits = (fixtureEngine and fixtureEngine.getUnits) and (fixtureEngine.getUnits('speakers', 'main') or fixtureEngine.getUnits('speaker', 'main') or {}) or {}
						local cnt = #spkUnits
						if cnt == 0 then return {} end
						local out = {
							['1,2'] = {name = 'All Speakers', selections = {{fixture = 'speakers', module = 'main', all = true}}, speakerRole = 'full'},
						}
						if cnt >= 6 then
							out['1,3'] = {name = 'Main Tops', selections = {{fixture = 'speakers', module = 'main', all = false, indices = {1, 2, 5, 6}}}, speakerRole = 'top'}
							out['1,4'] = {name = 'Main Subs', selections = {{fixture = 'speakers', module = 'main', all = false, indices = {3, 4}}}, speakerRole = 'sub'}
						elseif cnt >= 2 then
							local mid = math.floor(cnt * 0.5)
							local topIdx, subIdx = {}, {}
							for i = 1, mid do table.insert(topIdx, i) end
							for i = mid + 1, cnt do table.insert(subIdx, i) end
							out['1,3'] = {name = 'Main Tops', selections = {{fixture = 'speakers', module = 'main', all = false, indices = topIdx}}, speakerRole = 'top'}
							out['1,4'] = {name = 'Main Subs', selections = {{fixture = 'speakers', module = 'main', all = false, indices = subIdx}}, speakerRole = 'sub'}
						end
						return out
					end)()},
					{id = 'auto_spk_sng', kind = 'songs', name = 'Songs', x = 0, y = 4, w = 6, h = 4, slots = songSlots},
					{id = 'auto_spk_aud', kind = 'audio', name = 'Audio Mixer', x = 6, y = 0, w = 10, h = 8, slots = {}},
				},
			},
			[4] = {name = 'page 4', windows = {}},
			[5] = {name = 'page 5', windows = {}},
		},
	}
	if shared.audioEngine and shared.audioEngine.applyGroupSpeakerRole then
		local spkPg = sf.tabs[tab2Name].pages[3]
		local spkWin = spkPg and spkPg.windows and spkPg.windows[1]
		if spkWin and spkWin.slots then
			for _, sk in ipairs({'1,3', '1,4'}) do
				local sl = spkWin.slots[sk]
				if sl and sl.selections and sl.speakerRole then
					shared.audioEngine.applyGroupSpeakerRole(sl.selections, sl.speakerRole, true)
				end
			end
		end
	end
	common.parts.trimTab(sf.tabs[tab1Name])
	common.parts.trimTab(sf.tabs[tab2Name])
	sf.activeTab = tab1Name
	sf.activePage = 1
	shared.commitShowfile()
	modalHost:openAlert('showcase built', `built Busking 1 (5 pages) and Busking 2 (Visuals, 3D Cascading & Speakers/Audio)`)
end

function proTools.openScreenLockModal(modalHost, ctrl)
	local modal = modalHost:openCustom({
		title = 'screen lock',
		subtitle = 'prevent accidental console touches during live shows',
		width = 620,
		height = 320,
		actions = {{kind = 'close'}},
	})

	local info = Instance.new('TextLabel')
	info.Position = UDim2.fromOffset(4, 4)
	info.Size = UDim2.new(1, -8, 0, 108)
	info.BackgroundColor3 = common.color.black
	info.FontFace = common.font.regular
	info.Text = 'to unlock after locking, click the 4 screen corners in exact order:\n\n1. top-left   ->   2. bottom-right   ->   3. top-right   ->   4. bottom-left'
	info.TextColor3 = common.color.textDim
	info.TextSize = 15
	info.TextWrapped = true
	info.ZIndex = 5
	info.Parent = modal.body
	makeCorner(info, 12)
	makeStroke(info, common.color.strokeDim, 1)

	local function mkLockBtn(x, w, label, scope)
		local b = Instance.new('TextButton')
		b.Position = UDim2.fromOffset(x, 126)
		b.Size = UDim2.fromOffset(w, 50)
		b.BackgroundColor3 = common.color.tile
		b.AutoButtonColor = false
		b.FontFace = common.font.semiBold
		b.Text = label
		b.TextColor3 = common.color.white
		b.TextSize = 16
		b.ZIndex = 5
		b.Parent = modal.body
		makeCorner(b, 12)
		makeStroke(b, common.color.strokeDim, 1.5)
		b.MouseButton1Click:Connect(function()
			modalHost:closeTop()
			if ctrl and ctrl.lockScreen then
				ctrl.lockScreen(scope)
			elseif shared.emit then
				shared.emit('screenLockRequested', scope)
			end
		end)
	end

	mkLockBtn(4, 276, 'lock current screen', 'current')
	mkLockBtn(292, 276, 'lock all screens', 'all')
end

function proTools.openCommandPalette(modalHost, ctrl)
	local entries = {}
	local function addCmd(kind, title, sub, runFn)
		table.insert(entries, {kind = kind, title = title, sub = sub or '', search = (kind .. ' ' .. title .. ' ' .. (sub or '')):lower(), run = runFn})
	end

	if common.parts.has('tutorial') then
		addCmd('Tool', 'Lessons (45 Interactive Tutorials)', 'Step-by-step guides from Beginner to Advanced', function()
			if shared.openLessons then shared.openLessons() end
		end)
		addCmd('Tool', 'Redo Starter Tutorial', 'Replay the first-time onboarding walkthrough', function()
			if shared.openTutorial then shared.openTutorial() end
		end)
	end
	addCmd('Tool', shared.showModeLocked and 'Unlock Layout (Exit Show Mode)' or 'Lock Layout (Show Mode)', 'prevent accidental window drag/delete', function()
		shared.showModeLocked = not shared.showModeLocked
		shared.emit('showModeChanged')
		if ctrl and ctrl.refresh then ctrl.refresh() end
	end)
	addCmd('Tool', 'Screen Lock (Desk Lock)', 'Lock current screen or all screens (4-corner unlock)', function() proTools.openScreenLockModal(modalHost, ctrl) end)
	addCmd('Tool', 'Fixture Patch Sheet', 'Identify blink & Invert Pan / Tilt', function() proTools.openPatchSheet(modalHost) end)
	addCmd('Tool', 'Auto-Build Starter Show', 'Generate instant Busking tab from Rig.main', function() proTools.autoBuildStarterShow(modalHost) end)
	addCmd('Tool', '1-Click Aim at 3D Point', 'Auto-converge selected moving heads', function() proTools.openAimModal(modalHost) end)
	addCmd('Tool', 'Atmosphere & Mood Presets', 'Warehouse, Club Haze, Sunset, Daylight', function() proTools.openAtmosphereModal(modalHost) end)
	addCmd('Tool', 'Management: Roles & Rig.security', 'Discord roles, Gamepass VIP & invisible walls', function()
		if shared.securityCommands and shared.securityCommands.openManagementModal then
			shared.securityCommands.openManagementModal(modalHost)
		end
	end)
	addCmd('Tool', 'AI Show Builder [STUDIO ONLY]', 'Generate effects or macros from plain English', function() proTools.openStudioAiBuilder(modalHost) end)
	addCmd('Tool', 'Run Show Command (;fly / ;noclip / ;announce)', 'Execute built-in stage command', function()
		modalHost:openTextInput({
			title = 'run show command',
			subtitle = 'e.g. ;fly, ;noclip, ;announce SHOWTIME, ;blackout, ;bpm 128, ;tp <plr>',
			initial = ';fly',
			onAccept = function(txt)
				if shared.securityCommands and shared.securityCommands.execute then
					shared.securityCommands.execute(txt)
				end
			end,
		})
	end)
	addCmd('Tool', shared.perfHudVisible and 'Hide FPS / Perf Monitor' or 'Show FPS / Perf Monitor', 'Live client FPS & fixture count overlay', function()
		shared.perfHudVisible = not shared.perfHudVisible
		shared.emit('perfHudChanged')
	end)
	if ctrl then
		if ctrl.openShowfileModal then addCmd('Tool', 'Showfiles (Switch / Export / Import)', 'KP8', function() ctrl.openShowfileModal() end) end
		if ctrl.toggleEncoders then addCmd('Tool', 'Toggle Encoder Drawer', 'KP5', function() ctrl.toggleEncoders() end) end
	end

	local sf = shared.showfile
	if sf and sf.tabs then
		for tabName, tab in pairs(sf.tabs) do
			addCmd('Tab', tabName, 'jump to tab', function()
				sf.activeTab = tabName
				sf.activePage = 1
				shared.emit('showfileChanged')
			end)
			for pIdx, pg in ipairs(tab.pages or {}) do
				for _, w in ipairs(pg.windows or {}) do
					if w.slots then
						for sk, sl in pairs(w.slots) do
							if sk ~= '1,1' and type(sl) == 'table' and sl.name then
								local fullKey = `{w.id}:{sk}`
								addCmd(w.kind:upper(), sl.name, `{tabName} / {w.name}`, function()
									if w.kind == 'group' and sl.selections then
										shared.setGroupSelections(sl.selections)
									elseif w.kind == 'effect' and effectEngine then
										effectEngine.toggle(fullKey, sl, true)
									elseif w.kind == 'step' and stepEngine then
										stepEngine.trigger(fullKey, sl, true)
									elseif w.kind == 'position' and fixtureEngine then
										fixtureEngine.recallPositionPreset(fullKey, sl, true)
									elseif w.kind == 'cams' and camsEngine then
										camsEngine.setWatching(true)
										camsEngine.triggerCue(fullKey, sl, true)
									elseif w.kind == 'gif' and shared.tdRuntime and shared.tdRuntime.isTDGraph and shared.tdRuntime.isTDGraph(sl.nodeGraph) then
										if shared.tdRuntime.isPlaying(fullKey) then
											shared.tdRuntime.stop(fullKey, true)
										else
											shared.tdRuntime.play(fullKey, sl.nodeGraph, true)
										end
									else
										sf.activeTab = tabName
										sf.activePage = pIdx
										shared.emit('showfileChanged')
									end
								end)
							end
						end
					end
				end
			end
		end
	end

	local modal = modalHost:openCustom({
		title = 'quick command & search  (F2 / ~ / Ctrl+K)',
		subtitle = 'type to search groups, effects, cams, tabs, or pro tools  |  press Enter to run top match',
		width = 720,
		height = 480,
		actions = {{kind = 'close'}},
	})
	local body = modal.body

	local searchBox = Instance.new('TextBox')
	searchBox.Size = UDim2.new(1, 0, 0, 42)
	searchBox.BackgroundColor3 = common.color.black
	searchBox.FontFace = common.font.semiBold
	searchBox.PlaceholderText = 'Search groups, effects, cams, patch sheet, atmosphere...'
	searchBox.PlaceholderColor3 = common.color.textMuted
	searchBox.Text = ''
	searchBox.TextColor3 = common.color.white
	searchBox.TextSize = 16
	searchBox.ClearTextOnFocus = false
	searchBox.TextXAlignment = Enum.TextXAlignment.Left
	searchBox.ZIndex = 7
	searchBox.Parent = body
	makeCorner(searchBox, 10)
	makeStroke(searchBox, common.color.white, 1.5, 0.15)
	local sPad = Instance.new('UIPadding')
	sPad.PaddingLeft = UDim.new(0, 14)
	sPad.Parent = searchBox

	local listScroll = Instance.new('ScrollingFrame')
	listScroll.Position = UDim2.fromOffset(0, 52)
	listScroll.Size = UDim2.new(1, 0, 1, -52)
	listScroll.BackgroundTransparency = 1
	listScroll.BorderSizePixel = 0
	listScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	listScroll.CanvasSize = UDim2.fromOffset(0, 0)
	listScroll.ScrollBarThickness = 5
	listScroll.ZIndex = 6
	listScroll.Parent = body
	local ll = Instance.new('UIListLayout')
	ll.Padding = UDim.new(0, 6)
	ll.SortOrder = Enum.SortOrder.LayoutOrder
	ll.Parent = listScroll

	local topMatch = nil
	local function renderMatches(query)
		for _, ch in ipairs(listScroll:GetChildren()) do
			if ch:IsA('GuiObject') then ch:Destroy() end
		end
		local q = tostring(query or ''):lower():gsub('^%s+', ''):gsub('%s+$', '')
		topMatch = nil
		local shown = 0
		for _, item in ipairs(entries) do
			if q == '' or item.search:find(q, 1, true) then
				shown += 1
				if not topMatch then topMatch = item end
				local row = Instance.new('TextButton')
				row.LayoutOrder = shown
				row.Size = UDim2.new(1, -6, 0, 42)
				row.BackgroundColor3 = (shown == 1) and common.color.tileHover or common.color.tile
				row.AutoButtonColor = false
				row.Text = ''
				row.ZIndex = 7
				row.Parent = listScroll
				makeCorner(row, 9)
				makeStroke(row, (shown == 1) and common.color.white or common.color.strokeDim, 1, (shown == 1) and 0.1 or 0.4)

				local badge = Instance.new('TextLabel')
				badge.Position = UDim2.fromOffset(10, 9)
				badge.Size = UDim2.fromOffset(72, 24)
				badge.BackgroundColor3 = common.color.black
				badge.FontFace = common.font.bold
				badge.Text = item.kind
				badge.TextColor3 = common.color.textSoft
				badge.TextSize = 11
				badge.ZIndex = 8
				badge.Parent = row
				makeCorner(badge, 6)

				local tLbl = Instance.new('TextLabel')
				tLbl.Position = UDim2.fromOffset(92, 0)
				tLbl.Size = UDim2.new(0.55, -92, 1, 0)
				tLbl.BackgroundTransparency = 1
				tLbl.FontFace = common.font.semiBold
				tLbl.Text = item.title
				tLbl.TextColor3 = common.color.white
				tLbl.TextSize = 15
				tLbl.TextXAlignment = Enum.TextXAlignment.Left
				tLbl.TextTruncate = Enum.TextTruncate.AtEnd
				tLbl.ZIndex = 8
				tLbl.Parent = row

				local sLbl = Instance.new('TextLabel')
				sLbl.AnchorPoint = Vector2.new(1, 0)
				sLbl.Position = UDim2.new(1, -12, 0, 0)
				sLbl.Size = UDim2.new(0.42, -12, 1, 0)
				sLbl.BackgroundTransparency = 1
				sLbl.FontFace = common.font.regular
				sLbl.Text = item.sub
				sLbl.TextColor3 = common.color.textDim
				sLbl.TextSize = 12
				sLbl.TextXAlignment = Enum.TextXAlignment.Right
				sLbl.TextTruncate = Enum.TextTruncate.AtEnd
				sLbl.ZIndex = 8
				sLbl.Parent = row

				row.MouseButton1Click:Connect(function()
					modalHost:closeTop(true)
					item.run()
				end)
				if shown >= 30 then break end
			end
		end
	end

	searchBox:GetPropertyChangedSignal('Text'):Connect(function()
		renderMatches(searchBox.Text)
	end)
	searchBox.FocusLost:Connect(function(enterPressed)
		if enterPressed and topMatch then
			local picked = topMatch
			modalHost:closeTop(true)
			picked.run()
		end
	end)
	renderMatches('')
	task.defer(function()
		if searchBox and searchBox.Parent then searchBox:CaptureFocus() end
	end)
end

function proTools.mountPerfHud(board)
	local pill = Instance.new('Frame')
	pill.Name = 'BlurPerfHud'
	pill.AnchorPoint = Vector2.new(1, 1)
	pill.Position = UDim2.new(1, -18, 1, -14)
	pill.Size = UDim2.fromOffset(250, 30)
	pill.BackgroundColor3 = common.color.bar
	pill.BackgroundTransparency = 0.1
	pill.BorderSizePixel = 0
	pill.Visible = shared.perfHudVisible == true
	pill.ZIndex = 90
	pill.Parent = board
	makeCorner(pill, 999)
	makeStroke(pill, common.color.stroke, 1.2, 0.25)

	local lbl = Instance.new('TextLabel')
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.FontFace = common.font.mono
	lbl.Text = 'FPS: 60 | FX: 0 | Units: 0'
	lbl.TextColor3 = common.color.white
	lbl.TextSize = 12
	lbl.ZIndex = 91
	lbl.Parent = pill

	local accum, frames = 0, 0
	runService.RenderStepped:Connect(function(dt)
		if not pill.Parent then return end
		pill.Visible = shared.perfHudVisible == true
		if not pill.Visible then return end
		accum += dt
		frames += 1
		if accum >= 0.4 then
			local fps = math.round(frames / accum)
			accum, frames = 0, 0
			local fxCnt = 0
			if effectEngine and effectEngine.getRunningCount then fxCnt = effectEngine.getRunningCount() end
			local uCnt = 0
			if fixtureEngine and fixtureEngine.getAvailableFixtures then
				for _, fn in ipairs(fixtureEngine.getAvailableFixtures()) do
					uCnt += #(fixtureEngine.getUnits(fn, 'main') or {})
				end
			end
			lbl.Text = `FPS: {fps} | Units: {uCnt} | Active: {fxCnt}`
			lbl.TextColor3 = (fps >= 45) and common.color.green or ((fps >= 28) and common.color.yellow or common.color.red)
		end
	end)
end

function proTools.openStudioAiBuilder(modalHost)
	if not runService:IsStudio() then
		modalHost:openAlert('Studio Only Feature', 'The AI Show Builder is Studio-only (Pre-Show Builder). Build your show in Roblox Studio and export/save the showfile for live servers.')
		return
	end
	modalHost:openTextInput({
		title = 'AI Show Builder  [STUDIO ONLY]',
		subtitle = 'Type a prompt (e.g. "fast red strobe on profile", "slow sine pan wings", "macro drop co2") to generate a ready-to-save slot',
		initial = 'fast red strobe on profile with wings',
		onAccept = function(prompt)
			local low = tostring(prompt or ''):lower()
			if #low == 0 then return end
			local sf = shared.showfile
			if not sf or not sf.tabs then return end
			local tab = sf.tabs[sf.activeTab]
			local pg = tab and tab.pages and tab.pages[sf.activePage or 1]
			if not pg then return end
			pg.windows = pg.windows or {}

			if low:find('macro', 1, true) then
				local steps = {}
				if low:find('blackout', 1, true) then table.insert(steps, {kind = 'blackout', arg = 'on'}); table.insert(steps, {kind = 'wait', arg = '0.5s'}); table.insert(steps, {kind = 'blackout', arg = 'off'}) end
				if low:find('co2', 1, true) or low:find('pyro', 1, true) then table.insert(steps, {kind = 'pyro', arg = 'co2_jet'}) end
				if low:find('firework', 1, true) then table.insert(steps, {kind = 'firework', arg = 'star'}) end
				if low:find('drone', 1, true) then table.insert(steps, {kind = 'drone', arg = 'morph:sphere'}) end
				if #steps == 0 then table.insert(steps, {kind = 'attr', arg = 'dim=100'}); table.insert(steps, {kind = 'pyro', arg = 'co2_jet'}) end
				local mWin = nil
				for _, w in ipairs(pg.windows) do if w.kind == 'macros' then mWin = w; break end end
				if not mWin then
					mWin = {id = 'ai_mac_' .. tostring(math.random(100, 999)), kind = 'macros', name = 'AI Macros', x = 0, y = 0, w = 4, h = 2, slots = {}}
					table.insert(pg.windows, mWin)
				end
				mWin.slots = mWin.slots or {}
				mWin.slots['1,2'] = {name = 'AI: ' .. prompt:sub(1, 18), steps = steps}
				shared.commitShowfile()
				modalHost:openAlert('AI Macro Built', `Added "{mWin.slots['1,2'].name}" with {#steps} actions to your showfile!`)
				return
			end

			local attr = low:find('pan', 1, true) and 'pan' or (low:find('tilt', 1, true) and 'tilt' or (low:find('zoom', 1, true) and 'zoom' or 'dim'))
			local form = (low:find('strobe', 1, true) or low:find('pwm', 1, true)) and 'pwm' or (low:find('ramp', 1, true) and 'ramp' or 'sin')
			local bpm = low:find('fast', 1, true) and 240 or (low:find('slow', 1, true) and 45 or 120)
			local wings = low:find('wing', 1, true) and 2 or 0
			local pat = low:find('odd', 1, true) and 'odd' or (low:find('even', 1, true) and 'even' or (low:find('random', 1, true) and 'random' or 'all'))
			local effWin = nil
			for _, w in ipairs(pg.windows) do if w.kind == 'effect' then effWin = w; break end end
			if not effWin then
				effWin = {id = 'ai_eff_' .. tostring(math.random(100, 999)), kind = 'effect', name = 'AI Effects', x = 0, y = 0, w = 4, h = 2, slots = {}}
				table.insert(pg.windows, effWin)
			end
			effWin.slots = effWin.slots or {}
			effWin.slots['1,2'] = {
				name = 'AI: ' .. prompt:sub(1, 18),
				layers = {
					{attribute = attr, form = form, bpm = bpm, bpmCustom = true, wings = wings, pattern = pat, rangeFrom = 0, rangeTo = 100, phaseFrom = 0, phaseTo = 360},
				},
			}
			shared.commitShowfile()
			modalHost:openAlert('AI Effect Built', `Created "{effWin.slots['1,2'].name}" ({attr}, {form}, {bpm} BPM) in your showfile. Save or Export BLUR1 for live games!`)
		end,
	})
end

return proTools
