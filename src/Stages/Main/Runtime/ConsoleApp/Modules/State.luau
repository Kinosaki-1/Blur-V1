--[[
  the single shared brain / state store on the client , every UI window and engine reads
  and writes showfile data, active selections, fader values, masters cache, audio levels,
  blind/freeze flags, and the undo command stack through here ,
  commitShowfileOp emits an incremental op event first and defers snapshot copies so
  creating, editing, and deleting stuff feels instant
]]
local players = game:GetService('Players')

local localPlayer = players.LocalPlayer
local kitFolder = nil
local blurRoot = nil
local common = nil
local remotes = nil

local shared = {
	version = '1',
	unlocked = false,
	manual = false,
	perms = {
		role = 'Full Control',
		isOwner = false,
		fullControl = true,
		scopes = {lights = true, lasers = true, display = true, hoists = true, pyro = true},
		can = {manageWhitelist = true, changeClock = true, blackout = true, editLayout = true, showfile = true, record = true},
	},
	showfile = nil,
	showfileName = 'show',
	lastSaved = 0,
	autosave = false,
	users = {},
	blackout = false,
	blindMode = false,
	freezeMode = false,
	progTimeEnabled = true,
	progTimeSec = 0,
	sweepTiming = {delayFrom = 0, delayTo = 0, fadeFrom = 0, fadeTo = 0, mode = 'left'},
	activeMatricks = nil,
	cueStackTokens = {},
	cueSoundLastAt = {},
	clockHour = 14,
	haze = 60,
	beamGain = 1.15,
	rigQuality = 'High',
	options = {
		beams = true,
		individualRaycast = false,
		reducer = true,
		wallpaper = '',
		wallpaperTransparency = 0.65,
		startDocked = false,
	},

	selections = {},
	selectedAttr = 'dim',
	encoderOpen = false,
	encoderTab = 'attributes',
	tricks = {
		highlight = false,
		shuffle = false,
		circular = 0,
		single = nil,
		selGroups = nil,
		selBlocks = nil,
		selWings = nil,
		align = 'none',
		alignGroups = nil,
		alignBlocks = nil,
		alignWings = nil,
	},

	activeEffects = {},
	activeSteps = {},
	activePositions = {},
	activeTimecodes = {},
	playbackFlash = {},
	playbackSwop = nil,
	playbackActivatedAt = {},
	playbackFadeState = {},
	masterCache = {},
	groupMasters = {},
	typeMasters = {},
	speedStates = {},
	displayMode = 'extend',
	undoStack = {},
	selectedCommandId = nil,
	_nextCommandId = 1,
	_lastCommittedShowfile = nil,
	hoists = {},
	selectedHoists = {},
	activeHoistGroups = {},
	laserState = {width = 0.5, faceCamera = false, flicker = false, flickerSpeed = 12, spotWash = false, activeTexture = nil, disabledBeams = {}},

	laserLC = {
		sizeX = 100,
		sizeY = 100,
		autoZoomTarget = nil,
		posX = 0,
		posY = 0,
		rotX = 0,
		rotY = 0,
		rotZ = 0,
		brightness = 100,
		hueShift = 0,
		visiblePoints = 100,
		speed = 100,
		density = 32,
		beamWidth = 100,
		spreadPct = 100,
		mirrorPair = false,
		horizonSafety = 0,
		audioPunch = false,
		blackout = false,
		freeze = false,

		qfx = {
			l1 = 'none',
			l2 = 'none',
			l3 = 'none',
			l4 = 'none',
		},

		fx = {
			rainbow = false,
			sweepLH = false,
			strobe = false,
			wipeIn = false,
			jitter = false,
			chaser = false,
		},
	},

	laserVLJ = {
		enabled = false,
		mode = 'linear',
		source = 'bpm',
		beats = 8,
		autoFx = false,
		lastIdx = 0,
	},
	gifState = {playing = false, paused = false, gifName = nil, speed = 1, targetGroup = nil},
	activeGifModels = {},
	activeGifSlots = {},
	activeTextureSlot = nil,
	globalBpm = nil,
	recordTimelineState = {mode = 'idle'},
	themeState = {
		id = 'default',
		accent = {255, 255, 255},
		wallpaperGif = nil,
		overlayBrightness = 35,
		overlayScale = 100,
		overlayScaleMode = 'crop',
		overlayTint = 'white',
		gridDotOpacity = 100,
		canvasBrightness = 0,
		gradientEnabled = false,
		gradientPreset = 'obsidian',
		gradientColor1 = {0, 0, 0},
		gradientColor2 = {18, 18, 22},
		gradientRotation = 90,
		gradientOpacity = 35,
	},
	follows = {},
	pointerPositions = {},
	faderValues = {},
	faderErrors = {},
	bpmStates = {},
	clockStates = {},

	slotPickMode = nil,
	pendingSlotTransfer = nil,
	recordMode = false,

	listeners = {},
}

function shared.init(kit, root, commonMod, remoteFolder)
	kitFolder = kit
	blurRoot = root
	common = commonMod
	remotes = remoteFolder
	shared.kitFolder = kit
	shared.rig = kit and kit:FindFirstChild('Rig') or nil
	shared.blurRoot = root
	shared.common = commonMod
	shared.remotes = remoteFolder
end

function shared.on(eventName, fn)
	if not shared.listeners[eventName] then
		shared.listeners[eventName] = {}
	end
	table.insert(shared.listeners[eventName], fn)
	return function()
		local list = shared.listeners[eventName]
		if not list then return end
		local idx = table.find(list, fn)
		if idx then
			table.remove(list, idx)
		end
	end
end

function shared.emit(eventName, ...)
	local list = shared.listeners[eventName]
	if not list then return end
	for _, fn in table.clone(list) do
		task.spawn(fn, ...)
	end
end

function shared.sendAction(kind, payload)
	if remotes and remotes:FindFirstChild('Dispatch') then
		remotes.Dispatch:FireServer(kind, payload)
	end
end

function shared.sendAddonAction(systemName, payload)
	local p = payload and table.clone(payload) or {}
	p.system = systemName
	shared.sendAction('addon', p)
end

function shared.commitShowfile(skipUndo)
	if not shared.showfile then return end
	if not skipUndo and shared._lastCommittedShowfile then
		shared.pushUndo({
			kind = 'showfile',
			label = 'showfile edit',
			data = shared._lastCommittedShowfile,
		})
	end
	shared._lastCommittedShowfile = common.deepCopy(shared.showfile)
	shared.refreshMastersCache()
	shared.sendAction('showfileUpdate', shared.showfile)
	shared.emit('showfileChanged')
end

local _snapScheduled = false
local function scheduleLastSnapshot()
	if _snapScheduled then return end
	_snapScheduled = true
	task.defer(function()
		_snapScheduled = false
		if shared.showfile then
			shared._lastCommittedShowfile = common.deepCopy(shared.showfile)
		end
	end)
end

-- applies a single atomic showfile edit immediately on the UI, syncs it to server, and saves undo snapshot in the background
function shared.commitShowfileOp(op, skipUndo)
	if not shared.showfile or type(op) ~= 'table' then return false end
	local prevSnap = (not skipUndo) and shared._lastCommittedShowfile or nil
	local ok = common.applyShowfileOp(shared.showfile, op)
	if not ok then
		return false
	end
	shared.refreshMastersCache()
	shared.sendAction('showfileOp', op)
	shared.emit('showfileChanged', op)
	if prevSnap then
		shared.pushUndo({
			kind = 'showfile',
			label = op.label or 'showfile edit',
			data = prevSnap,
		})
	end
	scheduleLastSnapshot()
	return true
end

function shared.pushUndo(entry)
	if not entry then return end
	shared._nextCommandId = (shared._nextCommandId or 1) + 1
	entry.id = entry.id or shared._nextCommandId
	entry.ts = entry.ts or os.clock()
	table.insert(shared.undoStack, entry)
	if #shared.undoStack > 15 then
		table.remove(shared.undoStack, 1)
	end
	shared.emit('undoChanged')
end

function shared.undoToCommand(targetId, applyFixtureSnapFn)
	local n = #shared.undoStack
	if n == 0 then return false, 'nothing to undo' end
	local targetIdx = n
	if targetId ~= nil then
		targetIdx = nil
		for i = n, 1, -1 do
			if shared.undoStack[i] and shared.undoStack[i].id == targetId then
				targetIdx = i
				break
			end
		end
		if not targetIdx then targetIdx = n end
	end

	local earliestShowfile = nil
	local earliestFixtures = nil
	local targetLabel = shared.undoStack[targetIdx] and shared.undoStack[targetIdx].label or 'command'
	for i = n, targetIdx, -1 do
		local entry = table.remove(shared.undoStack, i)
		if entry then
			if entry.kind == 'showfile' and entry.data then
				earliestShowfile = entry.data
			elseif entry.kind == 'fixtures' and entry.data then
				earliestFixtures = entry.data
			end
		end
	end
	shared.selectedCommandId = nil

	local didAny = false
	if earliestShowfile then
		shared.showfile = common.deepCopy(earliestShowfile)
		shared._lastCommittedShowfile = common.deepCopy(earliestShowfile)
		shared.refreshMastersCache()
		shared.sendAction('showfileUpdate', shared.showfile)
		shared.emit('showfileChanged')
		didAny = true
	end
	if earliestFixtures and applyFixtureSnapFn then
		applyFixtureSnapFn(earliestFixtures)
		didAny = true
	end
	shared.emit('undoChanged')
	return didAny, targetLabel
end

function shared.undo(applyFixtureSnapFn)
	return shared.undoToCommand(shared.selectedCommandId, applyFixtureSnapFn)
end

-- refreshes the fast lookup cache for Grand, BPM, Rate, Program Time, Group, Type, and Speed masters
function shared.refreshMastersCache()
	local cache = {}
	local gMasters = {}
	local tMasters = {}
	shared.iterAllWindows(function(win)
		if win.kind == 'fader' and win.slots then
			for sk, slot in win.slots do
				if slot.master and slot.master ~= 'none' then
					local val, err = shared.getFaderValue(win, sk)
					if not err and val ~= nil then
						local lo, hi = shared.getFaderBounds(win, sk)
						local span = hi - lo
						local norm = (math.abs(span) > 0.0001) and math.clamp((val - lo) / span, 0, 1) or math.clamp(val / 100, 0, 1)
						local fKey = `{win.id}:{sk}`
						if slot.master == 'group' and slot.targetGroup then
							table.insert(gMasters, {
								fKey = fKey,
								targetGroup = slot.targetGroup,
								targetAttr = slot.targetAttr or 'dim',
								val = val,
								lo = lo,
								hi = hi,
								norm = norm,
							})
						elseif slot.master == 'type' and slot.targetType then
							table.insert(tMasters, {
								fKey = fKey,
								targetType = slot.targetType,
								targetAttr = slot.targetAttr or 'dim',
								val = val,
								lo = lo,
								hi = hi,
								norm = norm,
							})
						elseif slot.master == 'speed' then
							local st = shared.speedStates[fKey]
							if not st then
								st = {
									bpm = tonumber(val) or tonumber(slot.bpm) or 120,
									mult = tonumber(slot.mult) or 1.0,
									paused = slot.paused == true,
									tapTimes = {},
								}
								shared.speedStates[fKey] = st
							else
								st.bpm = tonumber(val) or st.bpm or 120
								if slot.mult ~= nil then st.mult = tonumber(slot.mult) or 1.0 end
								if slot.paused ~= nil then st.paused = slot.paused == true end
							end
						elseif slot.master ~= 'playback' then
							cache[slot.master] = {val = val, lo = lo, hi = hi}
						end
					end
				end
			end
		end
	end)
	shared.masterCache = cache
	shared.groupMasters = gMasters
	shared.typeMasters = tMasters
end

function shared.getSpeedmasterState(win, slotKey)
	local fKey = `{win.id}:{slotKey}`
	local slot = win.slots and win.slots[slotKey]
	local st = shared.speedStates[fKey]
	if not st then
		local cur = shared.faderValues[fKey]
		if cur == nil and slot then cur = tonumber(slot.value) or tonumber(slot.bpm) or 120 end
		st = {
			bpm = tonumber(cur) or 120,
			mult = (slot and tonumber(slot.mult)) or 1.0,
			paused = (slot and slot.paused == true) or false,
			tapTimes = {},
		}
		shared.speedStates[fKey] = st
	end
	return st
end

function shared.getSpeedmasterEffectiveBpm(win, slotKey)
	local st = shared.getSpeedmasterState(win, slotKey)
	if st.paused then return 0 end
	return math.max(0, (tonumber(st.bpm) or 120) * (tonumber(st.mult) or 1.0))
end

function shared.tapSpeedmaster(win, slotKey, sync)
	local slot = win.slots and win.slots[slotKey]
	if not slot then return end
	local st = shared.getSpeedmasterState(win, slotKey)
	local now = os.clock()
	local taps = st.tapTimes or {}
	if #taps > 0 and (now - taps[#taps]) > 2.5 then
		taps = {}
	end
	table.insert(taps, now)
	if #taps > 6 then table.remove(taps, 1) end
	st.tapTimes = taps
	if #taps >= 2 then
		local sum = 0
		for i = 2, #taps do sum += (taps[i] - taps[i - 1]) end
		local avg = sum / (#taps - 1)
		if avg > 0.08 then
			local newBpm = math.clamp(math.round(60 / avg), 20, 600)
			st.bpm = newBpm
			slot.bpm = newBpm
			shared.setFaderValue(win, slotKey, newBpm, sync)
			shared.emit('speedChanged', `{win.id}:{slotKey}`)
		end
	end
end

function shared.setSpeedmasterControl(win, slotKey, op, sync)
	local slot = win.slots and win.slots[slotKey]
	if not slot then return end
	local fKey = `{win.id}:{slotKey}`
	local st = shared.getSpeedmasterState(win, slotKey)
	if op == 'half' then
		st.mult = math.max(0.125, (st.mult or 1.0) * 0.5)
	elseif op == 'double' then
		st.mult = math.min(8.0, (st.mult or 1.0) * 2.0)
	elseif op == 'reset' then
		st.mult = 1.0
		st.paused = false
	elseif op == 'pause' then
		st.paused = not st.paused
	end
	slot.mult = st.mult
	slot.paused = st.paused
	shared.emit('speedChanged', fKey)
	shared.emit('faderChanged', fKey, st.bpm)
	if sync ~= false then
		shared.sendAction('speed', {key = fKey, bpm = st.bpm, mult = st.mult, paused = st.paused})
	end
end

function shared.getMasterValue(kind)
	local m = shared.masterCache and shared.masterCache[kind]
	return m and m.val or nil
end

function shared.getProgramTime()
	if not shared.progTimeEnabled then return 0 end
	local mv = shared.getMasterValue('progTime')
	if mv ~= nil then
		shared.progTimeSec = math.clamp(tonumber(mv) or 0, 0, 10)
	end
	return math.clamp(tonumber(shared.progTimeSec) or 0, 0, 10)
end

function shared.resolvePresetForUnit(slot, u)
	if type(slot) ~= 'table' or not u then return nil end
	local fid = u.fixtureId
	local uid = u.uid
	local typeKey = `{u.fixture}:{u.module}`
	if type(slot.byUnit) == 'table' then
		local sel = (fid and slot.byUnit[fid]) or (uid and slot.byUnit[uid])
		if sel ~= nil then return sel end
	end
	if type(slot.byType) == 'table' and slot.byType[typeKey] ~= nil then
		return slot.byType[typeKey]
	end
	if slot.universal ~= nil then
		return slot.universal
	end
	return nil
end

function shared.getMasterScalar(kind, defaultScalar)
	local m = shared.masterCache and shared.masterCache[kind]
	if not m then
		return defaultScalar or 1
	end
	if kind == 'grand' then
		local span = m.hi - m.lo
		if math.abs(span) > 0.0001 then
			return math.clamp((m.val - m.lo) / span, 0, 1)
		end
		return math.clamp(m.val / 100, 0, 1)
	end
	return math.max(0, m.val / 100)
end

function shared.getEffectiveBpm()
	local masterVal = shared.getMasterValue('bpm')
	if shared.globalBpm and shared.globalBpm > 0 then
		return shared.globalBpm
	end
	if masterVal and masterVal > 0 then
		return masterVal
	end
	for _, st in shared.bpmStates do
		if type(st) == 'table' and tonumber(st.bpm) and st.bpm > 0 then
			return st.bpm
		end
	end
	local winBpm = nil
	shared.iterAllWindows(function(win)
		if win.kind == 'bpm' and tonumber(win.bpm) and win.bpm > 0 then
			winBpm = win.bpm
			return false
		end
	end)
	return winBpm or 120
end

local syncingBpmLock = false
function shared.setMasterBpm(bpm, sourceWinId, syncRemote)
	bpm = math.clamp(math.round(tonumber(bpm) or 120), 20, 600)
	shared.globalBpm = bpm
	if syncingBpmLock then return end
	syncingBpmLock = true

	local sentAnyBpm = false
	shared.iterAllWindows(function(win)
		if win.kind == 'bpm' then
			shared.bpmStates[win.id] = shared.bpmStates[win.id] or {taps = {}}
			shared.bpmStates[win.id].bpm = bpm
			win.bpm = bpm
			if syncRemote ~= false then
				shared.sendAction('bpm', {windowId = win.id, bpm = bpm})
				sentAnyBpm = true
			end
		elseif win.kind == 'fader' and win.slots then
			for sk, slot in win.slots do
				if slot.master == 'bpm' then
					local fromV, toV = shared.getFaderBounds(win, sk)
					local lo, hi = math.min(fromV, toV), math.max(fromV, toV)
					local clamped = math.clamp(bpm, lo, hi)
					if slot.integer then clamped = math.round(clamped) end
					local fKey = `{win.id}:{sk}`
					shared.faderValues[fKey] = clamped
					slot.value = clamped
					if syncRemote ~= false then
						shared.sendAction('fader', {key = fKey, value = clamped})
					end
					shared.emit('faderChanged', fKey, clamped)
				end
			end
		end
	end)
	if syncRemote ~= false and not sentAnyBpm and sourceWinId then
		shared.sendAction('bpm', {windowId = sourceWinId, bpm = bpm})
	end
	shared.refreshMastersCache()
	syncingBpmLock = false
	shared.emit('bpmChanged', bpm, sourceWinId)
end

function shared.getActiveTab()
	local sf = shared.showfile
	if not sf or not sf.activeTab then return nil end
	return sf.tabs and sf.tabs[sf.activeTab] or nil
end

function shared.getActivePage()
	local tab = shared.getActiveTab()
	if not tab then return nil end
	local idx = shared.showfile.activePage or 1
	return tab.pages and tab.pages[idx] or nil, idx
end

function shared.findWindowById(winId)
	local sf = shared.showfile
	if not sf or not sf.tabs then return nil end
	for tabName, tab in sf.tabs do
		for pageIdx, page in (tab.pages or {}) do
			for winIdx, win in (page.windows or {}) do
				if win.id == winId then
					return win, page, pageIdx, tab, tabName, winIdx
				end
			end
		end
	end
	return nil
end

function shared.iterAllWindows(cb)
	local sf = shared.showfile
	if not sf or not sf.tabs then return end
	for tabName, tab in sf.tabs do
		for pageIdx, page in (tab.pages or {}) do
			for winIdx, win in (page.windows or {}) do
				if cb(win, page, pageIdx, tab, tabName, winIdx) == false then
					return
				end
			end
		end
	end
end

function shared.makeSlotPath(winName, slotName)
	return `.../{winName}/{slotName}`
end

function shared.isSlotPath(val)
	return type(val) == 'string' and val:sub(1, 4) == '.../'
end

function shared.findSlotByPath(path)
	if not shared.isSlotPath(path) then return nil end
	local rest = path:sub(5)
	local slash = rest:find('/')
	if not slash then return nil end
	local winName = rest:sub(1, slash - 1)
	local rawSlot = rest:sub(slash + 1)
	local slotName, chan = rawSlot:match('^(.+)#([rgbRGB]+)$')
	if not slotName then
		slotName = rawSlot
	else
		chan = string.lower(chan)
	end

	if string.lower(winName) == 'sweep' and (slotName == 'L' or slotName == 'H' or slotName == 'l' or slotName == 'h') then
		return {kind = 'sweep', which = string.upper(slotName), channel = chan or 'r'}
	end

	local found = nil
	shared.iterAllWindows(function(win)
		if win.name == winName then
			if win.kind == 'bpm' and (slotName == 'tap' or slotName == 'bpm' or slotName == win.name) then
				found = {kind = 'bpm', window = win, slotKey = 'tap', slot = win, channel = chan}
				return false
			elseif win.kind == 'clock' and (slotName == 'current' or slotName == 'time' or slotName == win.name) then
				found = {kind = 'clock', window = win, slotKey = 'current', slot = win, channel = chan}
				return false
			elseif win.slots then
				for sk, s in win.slots do
					if s.name == slotName then
						found = {kind = win.kind, window = win, slotKey = sk, slot = s, channel = chan}
						return false
					end
				end
			end
		end
	end)
	return found
end

-- turns numbers, fader links, sweep links, speedmasters, and live audio bands (.../audio/sub etc.) into a live number
function shared.resolveNumber(val, defaultVal, depth)
	depth = depth or 0
	if depth > 6 then
		return defaultVal, 'cyclic reference'
	end
	if type(val) == 'number' then
		return val, nil
	end
	if type(val) == 'string' then
		local n = tonumber(val)
		if n then
			return n, nil
		end

		local lowVal = string.lower(val)
		local audBand = lowVal:match('^%.%.%./audio/(%a+)$')
		if audBand then
			local lv = shared.audioLevels
			local raw = (type(lv) == 'table' and tonumber(lv[audBand])) or 0
			return math.clamp(raw * 100, 0, 100), nil
		end
		if shared.isSlotPath(val) then
			local ref = shared.findSlotByPath(val)
			if not ref then
				return defaultVal, 'missing referenced slot'
			end
			if ref.kind == 'fader' then
				local fKey = `{ref.window.id}:{ref.slotKey}`
				if shared.faderErrors[fKey] then
					return defaultVal, shared.faderErrors[fKey]
				end

				if ref.slot.master == 'speed' then
					return shared.getSpeedmasterEffectiveBpm(ref.window, ref.slotKey), nil
				end
				local lo, err1 = shared.resolveNumber(ref.slot.from, nil, depth + 1)
				local hi, err2 = shared.resolveNumber(ref.slot.to, nil, depth + 1)
				if err1 or err2 or lo == nil or hi == nil then
					return defaultVal, err1 or err2 or 'incompatible value or missing required metadata'
				end
				local minV, maxV = math.min(lo, hi), math.max(lo, hi)
				if ref.slot.read and shared.isSlotPath(ref.slot.read) then
					local readNum, readErr = shared.resolveNumber(ref.slot.read, nil, depth + 1)
					if readErr or readNum == nil then
						return defaultVal, readErr or 'incompatible value'
					end
					local out = math.clamp(readNum, minV, maxV)
					if ref.slot.integer then out = math.round(out) end
					return out, nil
				end
				local cur = shared.faderValues[fKey]
				if cur == nil then
					cur = tonumber(ref.slot.value) or lo
				end
				cur = math.clamp(cur, minV, maxV)
				if ref.slot.integer then cur = math.round(cur) end
				return cur, nil
			elseif ref.kind == 'bpm' then
				local st = shared.bpmStates[ref.window.id]
				return (st and st.bpm) or ref.window.bpm or 120, nil
			elseif ref.kind == 'clock' then
				local st = shared.clockStates[ref.window.id]
				local mode = st and st.mode or ref.window.mode or 'wall'
				if mode ~= 'stopwatch' then
					return nil, 'incompatible value or missing required metadata'
				end
				local elapsed = st and st.elapsed or 0
				if st and st.running and st.startedAt then
					elapsed += math.max(0, workspace:GetServerTimeNow() - st.startedAt)
				end
				return elapsed, nil
			elseif ref.kind == 'sweep' then
				local col = shared.getSweepColor(ref.which)
				local ch = ref.channel or 'r'
				local idx = (ch == 'g' or ch == 'green') and 2 or ((ch == 'b' or ch == 'blue') and 3 or 1)
				return math.clamp((tonumber(col[idx]) or 0) / 255, 0, 1) * 100, nil
			elseif ref.kind == 'color' then
				local col = type(ref.slot.colors) == 'table' and ref.slot.colors[1] or {255, 255, 255}
				local ch = ref.channel or 'r'
				local idx = (ch == 'g' or ch == 'green') and 2 or ((ch == 'b' or ch == 'blue') and 3 or 1)
				return math.clamp((tonumber(col[idx]) or 0) / 255, 0, 1) * 100, nil
			else
				return nil, 'incompatible value or missing required metadata'
			end
		end
		local lowToken = string.lower(val)
		local lhSide, chTok = lowToken:match('^([lh])%s+(red|green|blue)$')
		if not lhSide then
			if lowToken == 'l red' or lowToken == 'l green' or lowToken == 'l blue' then
				lhSide, chTok = 'l', lowToken:sub(3)
			elseif lowToken == 'h red' or lowToken == 'h green' or lowToken == 'h blue' then
				lhSide, chTok = 'h', lowToken:sub(3)
			end
		end
		if lhSide and chTok then
			local col = shared.getSweepColor(lhSide == 'l' and 'L' or 'H')
			local idx = (chTok == 'green') and 2 or ((chTok == 'blue') and 3 or 1)
			return math.clamp((tonumber(col[idx]) or 0) / 255, 0, 1) * 100, nil
		end
	end
	return defaultVal, nil
end

shared.sweepTarget = 'live'

function shared.setSweepTarget(mode)
	if mode ~= 'L' and mode ~= 'H' then mode = 'live' end
	if shared.sweepTarget == mode then return end
	shared.sweepTarget = mode
	shared.emit('sweepTargetChanged', mode)
end

function shared.setLaserLC(patch, sync, record)
	if type(patch) ~= 'table' then return end
	shared.laserLC = shared.laserLC or {
		sizeX = 100, sizeY = 100, posX = 0, posY = 0, rotX = 0, rotY = 0, rotZ = 0,
		brightness = 100, hueShift = 0, visiblePoints = 100, speed = 100, density = 12,
		mirrorPair = false, horizonSafety = 0, audioPunch = false, blackout = false, freeze = false,
		qfx = {l1 = 'none', l2 = 'none', l3 = 'none', l4 = 'none'},
		fx = {rainbow = false, sweepLH = false, strobe = false, wipeIn = false, jitter = false, chaser = false},
	}
	shared.laserLC.qfx = shared.laserLC.qfx or {l1 = 'none', l2 = 'none', l3 = 'none', l4 = 'none'}
	shared.laserLC.fx = shared.laserLC.fx or {}
	for k, v in patch do
		if k == 'qfx' and type(v) == 'table' then
			for lk, lv in v do
				shared.laserLC.qfx[lk] = tostring(lv or 'none')
			end
		elseif k == 'fx' and type(v) == 'table' then
			for fk, fv in v do
				shared.laserLC.fx[fk] = (fv == true)
			end
		else
			shared.laserLC[k] = v
		end
	end
	shared.emit('laserLCChanged', patch)
	if record ~= false then
		shared.emit('recordEvent', {kind = 'laserLC', patch = common and common.deepCopy and common.deepCopy(patch) or patch})
	end
	if sync ~= false and shared.sendAddonAction then
		shared.sendAddonAction('laser', {op = 'setLC', patch = patch})
	end
end

function shared.resetLaserLC(sync)
	shared.setLaserLC({
		sizeX = 100, sizeY = 100, autoZoomTarget = nil, posX = 0, posY = 0, rotX = 0, rotY = 0, rotZ = 0,
		brightness = 100, hueShift = 0, visiblePoints = 100, speed = 100, density = 12,
		mirrorPair = false, horizonSafety = 0, audioPunch = false, blackout = false, freeze = false,
		qfx = {l1 = 'none', l2 = 'none', l3 = 'none', l4 = 'none'},
		fx = {rainbow = false, sweepLH = false, strobe = false, wipeIn = false, jitter = false, chaser = false},
	}, sync, true)
end

function shared.setLaserVLJ(patch)
	if type(patch) ~= 'table' then return end
	shared.laserVLJ = shared.laserVLJ or {enabled = false, mode = 'linear', source = 'bpm', beats = 8, autoFx = false, lastIdx = 0}
	for k, v in patch do shared.laserVLJ[k] = v end
	shared.emit('laserVLJChanged', shared.laserVLJ)
end

function shared.getSweepColor(which)
	local w = (tostring(which):upper() == 'H') and 'H' or 'L'
	local sc = shared.showfile and shared.showfile.sweepColors
	local c = sc and sc[w]
	if type(c) == 'table' and #c >= 3 then
		return {tonumber(c[1]) or 0, tonumber(c[2]) or 0, tonumber(c[3]) or 0}
	end
	return (w == 'H') and {255, 0, 0} or {255, 255, 255}
end

function shared.setSweepColor(which, rgb, sync)
	if type(rgb) ~= 'table' then return end
	local w = (tostring(which):upper() == 'H') and 'H' or 'L'
	local clean = {
		math.clamp(math.round(tonumber(rgb[1]) or 0), 0, 255),
		math.clamp(math.round(tonumber(rgb[2]) or 0), 0, 255),
		math.clamp(math.round(tonumber(rgb[3]) or 0), 0, 255),
	}
	if shared.showfile then
		shared.showfile.sweepColors = shared.showfile.sweepColors or {L = {255, 255, 255}, H = {255, 0, 0}}
		shared.showfile.sweepColors[w] = clean
	end
	shared.emit('sweepColorsChanged', w, clean)
	if sync ~= false then
		shared.sendAction('sweepColor', {which = w, rgb = clean})
	end
end

function shared.resolveGroupSelections(groupVal)
	if type(groupVal) == 'table' then
		return groupVal
	end
	if shared.isSlotPath(groupVal) then
		local ref = shared.findSlotByPath(groupVal)
		if ref and ref.kind == 'group' and ref.slot then
			return ref.slot.selections or {}
		end
	end
	return {}
end

function shared.getFaderBounds(win, slotKey)
	local slot = win.slots and win.slots[slotKey]
	if not slot then return 0, 100, nil end
	local fromV, err1 = shared.resolveNumber(slot.from, nil)
	local toV, err2 = shared.resolveNumber(slot.to, nil)
	if err1 or err2 or fromV == nil or toV == nil then
		return 0, 100, err1 or err2 or 'incompatible value or missing required metadata'
	end
	return fromV, toV, nil
end

function shared.getFaderValue(win, slotKey)
	local slot = win.slots and win.slots[slotKey]
	if not slot then return 0, 'missing slot' end
	local fKey = `{win.id}:{slotKey}`
	local fromV, toV, boundErr = shared.getFaderBounds(win, slotKey)
	if boundErr then
		shared.faderErrors[fKey] = boundErr
		return 0, boundErr
	end

	if slot.read and shared.isSlotPath(slot.read) then
		local val, readErr = shared.resolveNumber(slot.read, nil, 0)
		if readErr or val == nil then
			shared.faderErrors[fKey] = readErr or 'incompatible value or missing required metadata'
			return 0, shared.faderErrors[fKey]
		end
		shared.faderErrors[fKey] = nil
		local minV, maxV = math.min(fromV, toV), math.max(fromV, toV)
		val = math.clamp(val, minV, maxV)
		if slot.integer then
			val = math.round(val)
		end
		shared.faderValues[fKey] = val
		return val, nil
	end

	shared.faderErrors[fKey] = nil
	local cur = shared.faderValues[fKey]
	if cur == nil then
		cur = tonumber(slot.value) or fromV
	end
	local minV, maxV = math.min(fromV, toV), math.max(fromV, toV)
	cur = math.clamp(cur, minV, maxV)
	if slot.integer then
		cur = math.round(cur)
	end
	return cur, nil
end

function shared.setFaderValue(win, slotKey, value, sync)
	local slot = win.slots and win.slots[slotKey]
	if not slot then return end
	local fromV, toV, err = shared.getFaderBounds(win, slotKey)
	if err then return end
	local minV, maxV = math.min(fromV, toV), math.max(fromV, toV)
	value = math.clamp(value, minV, maxV)
	if slot.integer then
		value = math.round(value)
	end
	local fKey = `{win.id}:{slotKey}`
	local prevVal = shared.faderValues[fKey]
	if prevVal == nil then prevVal = tonumber(slot.value) or 0 end
	shared.faderValues[fKey] = value
	slot.value = value
	if slot.master and slot.master ~= 'none' then
		if slot.master == 'speed' then
			local st = shared.getSpeedmasterState(win, slotKey)
			st.bpm = value
			slot.bpm = value
			shared.emit('speedChanged', fKey)
		elseif slot.master == 'playback' then
			if prevVal <= 0.01 and value > 0.01 and slot.autoStart ~= false then
				shared.playbackActivatedAt[fKey] = os.clock()
			end
			shared.emit('playbackChanged', fKey, true)
		else
			shared.refreshMastersCache()
			if slot.master == 'bpm' and not syncingBpmLock then
				shared.setMasterBpm(value, 'fader', sync)
			elseif slot.master == 'group' or slot.master == 'type' then
				shared.emit('groupMasterChanged', fKey)
			end
		end
	end
	if type(slot.syncTarget) == 'string' and shared.isSlotPath(slot.syncTarget) and not shared._syncingLinkedFader then
		local ref = shared.findSlotByPath(slot.syncTarget)
		if ref and ref.kind == 'fader' and not (ref.window.id == win.id and ref.slotKey == slotKey) then
			shared._syncingLinkedFader = true
			shared.setFaderValue(ref.window, ref.slotKey, value, sync)
			shared._syncingLinkedFader = false
		end
	end
	shared.emit('faderChanged', fKey, value)
	if sync ~= false then
		shared.sendAction('fader', {key = fKey, value = value})
	end
end

local function deepCopy(t)
	if common and common.deepCopy then
		return common.deepCopy(t)
	end
	if type(t) ~= 'table' then return t end
	local out = {}
	for k, v in t do
		out[deepCopy(k)] = deepCopy(v)
	end
	return out
end

function shared.setSelection(sel)
	shared.selections = {deepCopy(sel)}
	shared.emit('selectionChanged')
end

function shared.addSelection(sel)
	for i, existing in shared.selections do
		if existing.fixture == sel.fixture and existing.module == sel.module then
			if existing.all or sel.all then
				existing.all = true
				existing.indices = nil
			else
				local merged = table.clone(existing.indices or {})
				for _, idx in (sel.indices or {}) do
					if not table.find(merged, idx) then
						table.insert(merged, idx)
					end
				end
				existing.all = false
				existing.indices = merged
			end
			shared.emit('selectionChanged')
			return
		end
	end
	table.insert(shared.selections, deepCopy(sel))
	shared.emit('selectionChanged')
end

function shared.getSelectionsKey(selections)
	if not selections or #selections == 0 then return nil end
	local parts = {}
	for _, s in selections do
		local idxs = s.all and 'all' or table.concat(s.indices or {}, ',')
		table.insert(parts, `{s.fixture}/{s.module}:{idxs}`)
	end
	table.sort(parts)
	return table.concat(parts, ';')
end

function shared.isSelectionsActive(selections)
	if not selections or #selections == 0 or #shared.selections == 0 then return false end
	return shared.getSelectionsKey(selections) == shared.getSelectionsKey(shared.selections)
end

local function normalizeSelectionsList(selections)
	if type(selections) ~= 'table' then return {} end
	local out = {}
	for _, s in selections do
		if type(s) == 'table' and s.fixture then
			local cp = deepCopy(s)
			if type(cp.indices) == 'table' then
				local arr = {}
				for _, idx in cp.indices do
					table.insert(arr, tonumber(idx) or idx)
				end
				cp.indices = arr
			end
			table.insert(out, cp)
		end
	end
	return out
end

function shared.setGroupSelections(selections)
	local norm = normalizeSelectionsList(selections)
	if #norm == 0 then return end
	if shared.isSelectionsActive(norm) then
		shared.clearSelections()
		return
	end
	shared.selections = norm
	shared.emit('selectionChanged')
end

function shared.addGroupSelections(selections)
	for _, sel in normalizeSelectionsList(selections) do
		shared.addSelection(sel)
	end
end

function shared.clearSelections()
	shared.selections = {}
	shared.emit('selectionChanged')
end

function shared.getSelectionSummaryKey()
	return shared.getSelectionsKey(shared.selections)
end

function shared.getLocalPlayer()
	return localPlayer
end

function shared.getFixtureScope(fixtureName)
	local fx = string.lower(tostring(fixtureName or ''))
	if fx == 'display' then return 'display'
	elseif fx == 'laser' then return 'lasers'
	elseif fx == 'hoist' then return 'hoists'
	elseif fx == 'pyro' or fx == 'fireworks' or fx == 'firework' then return 'pyro'
	end
	if shared._fixtureCategories then
		local cat = shared._fixtureCategories[fixtureName] or shared._fixtureCategories[fx]
		if cat == 'pyro' or cat == 'fireworks' then return 'pyro'
		elseif cat == 'hoist' then return 'hoists' end
	end
	return 'lights'
end

function shared.hasScope(scopeName)
	local p = shared.perms
	if not p or p.isOwner or p.fullControl then return true end
	return p.scopes and p.scopes[scopeName] == true or false
end

function shared.can(capName)
	local p = shared.perms
	if not p or p.isOwner or p.fullControl then return true end
	return p.can and p.can[capName] == true or false
end

local function selectionsHaveRestrictedScope(sels)
	if type(sels) ~= 'table' or #sels == 0 then return false, false end
	local hasRef = false
	for _, sel in ipairs(sels) do
		if type(sel) == 'table' and sel.fixture then
			hasRef = true
			if not shared.hasScope(shared.getFixtureScope(sel.fixture)) then
				return true, true
			end
		end
	end
	return false, hasRef
end

local function isFaderLinkedToRestricted(faderWin, faderSlot)
	if not faderWin or not faderSlot or not faderSlot.name or not shared.showfile then
		return false, false
	end
	local myPath = shared.makeSlotPath and shared.makeSlotPath(faderWin.name, faderSlot.name) or nil
	if not myPath then return false, false end
	local myLow = myPath:lower()

	local function matchesMyPath(v)
		return type(v) == 'string' and v:lower() == myLow
	end

	local restrictedLinks, allowedLinks = 0, 0
	for _, tab in pairs(shared.showfile.tabs or {}) do
		for _, pg in ipairs(tab.pages or {}) do
			for _, w in ipairs(pg.windows or {}) do
				if w.kind == 'effect' and w.slots then
					for _, eff in pairs(w.slots) do
						if type(eff) == 'table' then
							local refsMe = matchesMyPath(eff.fpsFader) or matchesMyPath(eff.fps) or matchesMyPath(eff.speed)
							if not refsMe and type(eff.layers) == 'table' then
								for _, lyr in ipairs(eff.layers) do
									if type(lyr) == 'table' and (matchesMyPath(lyr.bpm) or matchesMyPath(lyr.rangeFrom) or matchesMyPath(lyr.rangeTo)) then
										refsMe = true
										break
									end
								end
							end
							if refsMe then
								local rest = shared.isSlotRestricted('effect', eff, w)
								if rest then
									restrictedLinks += 1
								else
									allowedLinks += 1
								end
							end
						end
					end
				end
			end
		end
	end
	if restrictedLinks > 0 and allowedLinks == 0 then
		return true, true
	end
	return false, (restrictedLinks + allowedLinks) > 0
end

function shared.isSlotRestricted(winKind, slot, win)
	if type(slot) ~= 'table' then return false, false end
	local p = shared.perms
	if not p or p.isOwner or p.fullControl then return false, false end
	local hasScopedRef = false

	local selRest, selHas = selectionsHaveRestrictedScope(slot.selections)
	if selHas then hasScopedRef = true end
	if selRest then return true, true end

	if slot.fixture then
		hasScopedRef = true
		if not shared.hasScope(shared.getFixtureScope(slot.fixture)) then
			return true, true
		end
	end

	if slot.group ~= nil and shared.resolveGroupSelections then
		local gSels = shared.resolveGroupSelections(slot.group)
		local gRest, gHas = selectionsHaveRestrictedScope(gSels)
		if gHas then hasScopedRef = true end
		if gRest then return true, true end
	end
	if type(slot.layers) == 'table' then
		for _, lyr in ipairs(slot.layers) do
			if type(lyr) == 'table' then
				if lyr.selections then
					local lr, lh = selectionsHaveRestrictedScope(lyr.selections)
					if lh then hasScopedRef = true end
					if lr then return true, true end
				end
				if lyr.group ~= nil and shared.resolveGroupSelections then
					local gs = shared.resolveGroupSelections(lyr.group)
					local lr, lh = selectionsHaveRestrictedScope(gs)
					if lh then hasScopedRef = true end
					if lr then return true, true end
				end
			end
		end
	end

	if slot.kind == 'laserFrames' or slot.kind == 'laserPreset' then
		hasScopedRef = true
		if not shared.hasScope('lasers') then
			return true, true
		end
	end

	if winKind == 'fader' then
		local m = tostring(slot.master or 'none')
		if m == 'grand' then
			return not shared.hasScope('lights'), true
		elseif m == 'bpm' or m == 'rate' or m == 'progTime' then
			return false, false
		else
			local fRest, fHas = isFaderLinkedToRestricted(win, slot)
			if fRest then return true, true end
			return false, fHas
		end
	end

	if winKind == 'gif' then return not shared.hasScope('display'), true
	elseif winKind == 'hoist' then return not shared.hasScope('hoists'), true
	elseif winKind == 'pyro' or winKind == 'firework' then return not shared.hasScope('pyro'), true
	elseif winKind == 'gobo' or winKind == 'iris' or winKind == 'intensity' then return not shared.hasScope('lights'), true
	elseif winKind == 'texture' then return not (shared.hasScope('lights') or shared.hasScope('lasers')), true
	elseif winKind == 'position' then return not (shared.hasScope('lights') or shared.hasScope('lasers') or shared.hasScope('hoists')), true
	end
	return false, hasScopedRef
end

function shared.isWindowMixedRestricted(win)
	if not win or type(win) ~= 'table' or not win.slots then return false end
	local p = shared.perms
	if not p or p.isOwner or p.fullControl then return false end
	local allowedCnt, restrictedCnt = 0, 0
	for sk, slot in pairs(win.slots) do
		if sk ~= '1,1' and type(slot) == 'table' then
			local rest = shared.isSlotRestricted(win.kind, slot, win)
			if rest then
				restrictedCnt += 1
			else
				allowedCnt += 1
			end
		end
	end
	return restrictedCnt > 0 and allowedCnt > 0
end

function shared.isWindowRestricted(win)
	if not win or type(win) ~= 'table' then return false end
	local p = shared.perms
	if not p or p.isOwner or p.fullControl then return false end
	local k = win.kind
	if k == 'gif' then return not shared.hasScope('display')
	elseif k == 'hoist' then return not shared.hasScope('hoists')
	elseif k == 'pyro' or k == 'firework' then return not shared.hasScope('pyro')
	elseif k == 'cams' then return not shared.hasScope('cams')
	elseif k == 'gobo' or k == 'iris' or k == 'intensity' then return not shared.hasScope('lights')
	elseif k == 'position' then
		return not (shared.hasScope('lights') or shared.hasScope('lasers') or shared.hasScope('hoists'))
	elseif k == 'texture' then
		return not (shared.hasScope('lights') or shared.hasScope('lasers'))
	end
	local allowedCnt, restrictedCnt = 0, 0
	if win.slots then
		for sk, slot in pairs(win.slots) do
			if (k == 'fader' or sk ~= '1,1') and type(slot) == 'table' then
				local rest = shared.isSlotRestricted(k, slot, win)
				if rest then
					restrictedCnt += 1
				else
					allowedCnt += 1
				end
			end
		end
	end
	return restrictedCnt > 0 and allowedCnt == 0
end

return shared
