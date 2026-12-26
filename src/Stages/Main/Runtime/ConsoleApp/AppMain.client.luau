--[[
  the client entry point that boots up the whole blur v1 console for each player !
  it does the server Handshake, initializes every engine (Fixtures, Effects, Cascade3D,
  Steps, Timecode, Visuals, Audio, Drones, Cams, Pyro, Crowd, Macros, Security),
  mounts the console screens via Shell.lua, wires up the RenderStepped frame loop,
  and listens to live server Broadcast updates
]]
local players = game:GetService('Players')
local collection = game:GetService('CollectionService')
local runService = game:GetService('RunService')
local userInput = game:GetService('UserInputService')

local screenGui = script.Parent
local modulesFolder = screenGui:WaitForChild('Modules')

local kitIndex = 1
for _, tag in screenGui:GetTags() do
	local n = tag:match('^BlurApp_(%d+)$') or tag:match('blur kit client %- (%d+)$')
	if n then
		kitIndex = tonumber(n) or 1
		break
	end
end

local kitFolder = nil
for _ = 1, 60 do
	local tagged = collection:GetTagged(`BlurStage_{kitIndex}`)
	if tagged[1] then
		kitFolder = tagged[1]
		break
	end
	task.wait(0.1)
end
if not kitFolder then
	warn(`[blur] [client]: couldn't locate BlurStage_{kitIndex}`)
	return
end

local blurRoot = kitFolder.Parent.Parent
local common = require(blurRoot.Core.Palette)
local addonsCatalog = require(blurRoot.Core.AddonCatalog)
local remotes = kitFolder.Net

local shared = require(modulesFolder:WaitForChild('State'))
local fixtureEngine = require(modulesFolder:WaitForChild('Fixtures'))
local reducer = require(modulesFolder:WaitForChild('Reducer'))
local effectEngine = require(modulesFolder:WaitForChild('Effects'))
local stepEngine = require(modulesFolder:WaitForChild('Steps'))
local timecodeEngine = require(modulesFolder:WaitForChild('Timecode'))
local modals = require(modulesFolder:WaitForChild('Modals'))
local editors = require(modulesFolder:WaitForChild('Editors'))
local encoders = require(modulesFolder:WaitForChild('Encoders'))
local windowMod = require(modulesFolder:WaitForChild('Window'))
local canvasMod = require(modulesFolder:WaitForChild('Canvas'))
local keybinds = require(modulesFolder:WaitForChild('Keybinds'))
local controller = require(modulesFolder:WaitForChild('Shell'))
local pyroMod = modulesFolder:FindFirstChild('PyroEngine')
local pyroEngine = pyroMod and require(pyroMod) or nil
local graphMod = modulesFolder:FindFirstChild('GraphEngine')
local graphEngine = graphMod and require(graphMod) or nil
local crowdMod = modulesFolder:FindFirstChild('CrowdEngine')
local crowdEngine = crowdMod and require(crowdMod) or nil
local camsMod = modulesFolder:FindFirstChild('CamsEngine')
local camsEngine = camsMod and require(camsMod) or nil
local pixelEdMod = modulesFolder:FindFirstChild('PixelFrameEditor')
local pixelFrameEditor = pixelEdMod and require(pixelEdMod) or nil
local proToolsMod = modulesFolder:FindFirstChild('ProTools')
local proTools = proToolsMod and require(proToolsMod) or nil
local nodeGraphMod = modulesFolder:FindFirstChild('NodeGraph')
local nodeGraph = nodeGraphMod and require(nodeGraphMod) or nil
local audioMod = modulesFolder:FindFirstChild('AudioEngine')
local audioEngine = audioMod and require(audioMod) or nil
local macrosMod = modulesFolder:FindFirstChild('MacrosEngine')
local macrosEngine = macrosMod and require(macrosMod) or nil
local droneMod = modulesFolder:FindFirstChild('DroneEngine')
local droneEngine = droneMod and require(droneMod) or nil
local secMod = modulesFolder:FindFirstChild('SecurityAndCommands')
local securityCommands = secMod and require(secMod) or nil
local tdRuntimeMod = modulesFolder:FindFirstChild('TDRuntime')
local tdRuntime = tdRuntimeMod and require(tdRuntimeMod) or nil
local cascadeEngMod = modulesFolder:FindFirstChild('Cascade3DEngine')
local cascade3dEngine = cascadeEngMod and require(cascadeEngMod) or nil
local cascadeEdMod = modulesFolder:FindFirstChild('Cascade3DEditor')
local cascade3dEditor = cascadeEdMod and require(cascadeEdMod) or nil
local localeMod = require(modulesFolder:WaitForChild('Locale'))
local addonsUi = require(modulesFolder:WaitForChild('Addons'))

shared.init(kitFolder, blurRoot, common, remotes)
shared.locale = localeMod
shared.addonsCatalog = addonsCatalog
shared.addonsUi = addonsUi
shared.reducer = reducer
shared.graphEngine = graphEngine
shared.crowdEngine = crowdEngine
shared.camsEngine = camsEngine
shared.pixelFrameEditor = pixelFrameEditor
shared.proTools = proTools
shared.nodeGraph = nodeGraph
shared.audioEngine = audioEngine
shared.macrosEngine = macrosEngine
shared.droneEngine = droneEngine
shared.securityCommands = securityCommands
shared.tdRuntime = tdRuntime
shared.cascade3dEngine = cascade3dEngine
shared.cascade3dEditor = cascade3dEditor

local initData = remotes.Handshake:InvokeServer()
if type(initData) ~= 'table' then
	warn('[blur kit] [client]: failed to receive initial data')
	return
end

shared.version = initData.version or '1'
shared.unlocked = initData.unlocked == true
shared.manual = initData.manual == true
if type(initData.perms) == 'table' then
	shared.perms = initData.perms
end
shared.showfile = initData.showfile
shared._lastCommittedShowfile = shared.showfile and common.deepCopy(shared.showfile) or nil
shared.showfileName = initData.showfileName or 'show'
shared.lastSaved = initData.lastSaved or 0
shared.autosave = initData.autosave == true
shared.autosaveIntervalMin = tonumber(initData.autosaveIntervalMin) or 5
shared.users = initData.users or {}
shared.blackout = initData.blackout == true
if type(initData.sweepColors) == 'table' and type(shared.showfile) == 'table' then
	shared.showfile.sweepColors = initData.sweepColors
end
if type(initData.crowdState) == 'table' then
	shared.crowdState = initData.crowdState
end
if type(initData.camState) == 'table' then
	shared.camState = initData.camState
end
shared.clockHour = initData.clockHour or 14
shared.options = initData.options or shared.options
shared.depChecks = type(initData.depChecks) == 'table' and initData.depChecks or {}
shared.faderValues = initData.faderValues or {}
shared.hoists = initData.hoists or {}
shared.activeHoistGroups = initData.activeHoistGroups or {}
if type(initData.laserState) == 'table' then
	for k, v in initData.laserState do shared.laserState[k] = v end
	if type(shared.laserState.disabledBeams) ~= 'table' then shared.laserState.disabledBeams = {} end
end
if type(initData.gifState) == 'table' then
	for k, v in initData.gifState do shared.gifState[k] = v end
end
shared.activeGifModels = initData.activeGifModels or {}
shared.activeGifSlots = initData.activeGifSlots or {}

localeMod.set((shared.options.locale and shared.options.locale.default) or 'en')
for winId, bpm in (initData.bpmValues or {}) do
	shared.bpmStates[winId] = {bpm = bpm, lastBeat = os.clock(), taps = {}}
end
for fKey, sp in (initData.speedStates or {}) do
	if type(sp) == 'table' then
		shared.speedStates[fKey] = {
			bpm = tonumber(sp.bpm) or 120,
			mult = tonumber(sp.mult) or 1.0,
			paused = sp.paused == true,
			tapTimes = {},
		}
		shared.faderValues[fKey] = tonumber(sp.bpm) or 120
	end
end
for winId, st in (initData.clockStates or {}) do
	shared.clockStates[winId] = st
end
for k, f in (initData.follows or {}) do
	shared.follows[k] = f
end
if shared.refreshMastersCache then
	shared.refreshMastersCache()
end

common.log('client', 'received initial data')

fixtureEngine.init(shared, common)
reducer.setEnabled(shared.options.reducer ~= false, kitFolder, fixtureEngine)
effectEngine.init(shared, common, fixtureEngine)
stepEngine.init(shared, common, fixtureEngine)
timecodeEngine.init(shared, common, fixtureEngine, effectEngine, stepEngine)
modals.init(shared, common)
editors.init(shared, common, fixtureEngine, effectEngine, stepEngine, timecodeEngine)
encoders.init(shared, common, fixtureEngine)
addonsUi.init(shared, common, fixtureEngine, addonsCatalog)
if nodeGraph and nodeGraph.init then nodeGraph.init(shared, common) end
if tdRuntime and tdRuntime.init then tdRuntime.init(shared, common, fixtureEngine) end
if cascade3dEngine and cascade3dEngine.init then cascade3dEngine.init(shared, common, fixtureEngine) end
if cascade3dEditor and cascade3dEditor.init then
	cascade3dEditor.init({
		shared = shared, common = common, fixtureEngine = fixtureEngine,
		effectEngine = effectEngine, cascade3dEngine = cascade3dEngine,
	})
end
if audioEngine and audioEngine.init then audioEngine.init(shared, common) end
if droneEngine and droneEngine.init then droneEngine.init(shared, common) end
if macrosEngine and macrosEngine.init then
	macrosEngine.init({
		shared = shared, common = common, fixtureEngine = fixtureEngine,
		effectEngine = effectEngine, pyroEngine = pyroEngine, audioEngine = audioEngine,
		camsEngine = camsEngine, droneEngine = droneEngine, commandsMod = securityCommands,
	})
end
if securityCommands and securityCommands.init then
	securityCommands.init({shared = shared, common = common, macrosEngine = macrosEngine, camsEngine = camsEngine})
end

local lastFaderPress = {}

local function executeKeybind(binding, phase)
	local ctrls = controller.getInstances()
	local primary = (controller.getActiveInstance and controller.getActiveInstance()) or ctrls[1]
	if not primary then return end
	local sf = shared.showfile
	if not sf then return end
	local isRelease = (phase == 'release')

	if binding.action == 'effect' then
		local winId, sk = tostring(binding.target):match('^([^:]+):(.+)$')
		local win = winId and shared.findWindowById(winId)
		local slot = win and win.slots and win.slots[sk]
		if not slot then return end
		if (shared.isWindowRestricted and shared.isWindowRestricted(win)) or (shared.isSlotRestricted and shared.isSlotRestricted(win.kind, slot)) then
			return
		end
		if (shared.isWindowRestricted and shared.isWindowRestricted(win)) or (shared.isSlotRestricted and shared.isSlotRestricted(win.kind, slot)) then
			return
		end
		local effMode = binding.triggerMode or (slot.triggerMode == 'hold' and 'hold' or 'toggle')
		if effMode == 'hold' then
			if isRelease then
				effectEngine.stopHold(binding.target, true)
			else
				effectEngine.startHold(binding.target, slot, true)
			end
		elseif effMode == 'flash' then
			if isRelease then
				effectEngine.stopHold(binding.target, true, true)
			else
				effectEngine.startFlash(binding.target, slot, true)
			end
		elseif not isRelease then
			if effMode == 'fade' then
				effectEngine.toggleFade(binding.target, slot, 1.0, true)
			elseif effMode == 'on' then
				if not effectEngine.isRunning(binding.target) then
					effectEngine.startHold(binding.target, slot, true)
				end
			elseif effMode == 'off' then
				effectEngine.stopHold(binding.target, true)
			elseif effMode == 'restart' then
				effectEngine.startHold(binding.target, slot, true)
			else
				effectEngine.toggle(binding.target, slot, true)
			end
		end
		return
	elseif binding.action == 'playbackFlash' then
		shared.playbackFlash[binding.target] = (not isRelease) and true or nil
		shared.sendAction('playback', {key = binding.target, op = 'flash', active = not isRelease})
		shared.emit('playbackChanged', binding.target)
		return
	elseif binding.action == 'playbackSwop' then
		if isRelease then
			if shared.playbackSwop == binding.target then shared.playbackSwop = nil end
		else
			shared.playbackSwop = binding.target
		end
		shared.sendAction('playback', {key = binding.target, op = 'swop', active = not isRelease})
		shared.emit('playbackChanged', binding.target)
		return
	end

	if isRelease then return end

	if binding.action == 'locate' then
		if fixtureEngine.locateSelections then
			fixtureEngine.locateSelections(shared.selections, true)
		end
		return
	elseif binding.action == 'oops' then
		if shared.undo then
			shared.undo(function(snap)
				if fixtureEngine.applyBaseSnapshot then
					fixtureEngine.applyBaseSnapshot(snap, true)
				end
			end)
		end
		return
	end

	if binding.action == 'toggleTabs' then
		primary.setTabsOpen(not primary.tabsOpen)
	elseif binding.action == 'selectFixtures' then
		if not shared.getActiveTab() then
			primary.modalHost:openAlert("can't make a fixture selection", "a tab isn't selected")
		elseif primary.toggleModal then
			primary.toggleModal('select', {'new fixture selection'}, function()
				editors.openFixtureSelectionWizard(primary.modalHost)
			end)
		else
			editors.openFixtureSelectionWizard(primary.modalHost)
		end
	elseif binding.action == 'view' then
		primary.setView(binding.target == 'extras' and 'extras' or 'canvas')
	elseif binding.action == 'extra' then
		local tFn = primary.toggleModal or function(_, _, fn) fn() end
		if binding.target == 'clock' then tFn('clock', {'clock'}, primary.openClockModal)
		elseif binding.target == 'whitelist' or binding.target == 'management' then tFn('whitelist', {'management', 'whitelist', 'users'}, primary.openWhitelistModal)
		elseif binding.target == 'show file' then tFn('showfile', {'show file', 'version history'}, primary.openShowfileModal)
		elseif binding.target == 'viewport' then tFn('viewport', {'viewport', 'display mode (win+p)'}, primary.openViewportModal)
		elseif binding.target == 'keybinds' then tFn('keybinds', {'keybinds', 'keybind palettes', 'view keybinds'}, function() keybinds.openMainMenu(primary.modalHost) end)
		elseif binding.target == 'language' then tFn('language', {'language'}, primary.openLanguageModal)
		elseif binding.target == 'hoists' then
			if not shared.hasScope or shared.hasScope('hoists') then tFn('hoists', {'hoists'}, primary.openHoistModal) end
		elseif binding.target == 'addons' then tFn('addons', {'other'}, primary.openAddonsModal)
		elseif binding.target == 'modules' then tFn('modules', {'modules'}, primary.openModulesModal)
		elseif binding.target == 'settings' or binding.target == 'about' then tFn('about', {'about'}, primary.openSettingsModal)
		elseif binding.target == 'gradient' then tFn('addons', {'other'}, function() primary.openAddonsModal('themes') end)
		elseif binding.target == 'record' and primary.toggleRecord then primary.toggleRecord()
		elseif binding.target == 'clear' then
			shared.clearSelections()
			fixtureEngine.refreshSelectionHighlight()
		elseif binding.target == 'encoders' and primary.toggleEncoders then primary.toggleEncoders()
		elseif binding.target == 'blackout' then
			if shared.can and not shared.can('blackout') then return end
			shared.blackout = not shared.blackout
			shared.sendAction('blackout', shared.blackout)
			fixtureEngine.refreshAll()
			shared.emit('blackoutChanged')
		end
	elseif binding.action == 'tab' and sf.tabs and sf.tabs[binding.target] then
		if (shared.displayMode or 'extend') == 'extend' then
			primary.activeTab = binding.target
			primary.activePage = 1
			primary.refresh()
		else
			sf.activeTab = binding.target
			sf.activePage = 1
			shared.emit('showfileChanged')
		end
	elseif binding.action == 'page' then
		local pIdx = tonumber(binding.target)
		if not pIdx then return end
		if (shared.displayMode or 'extend') == 'extend' then
			if binding.scope == 'tab' and binding.tabName and sf.tabs[binding.tabName] then
				primary.activeTab = binding.tabName
			end
			local tab = primary.getActiveTab()
			if tab and tab.pages and tab.pages[pIdx] then
				primary.activePage = pIdx
				primary.refresh()
			end
		else
			if binding.scope == 'tab' and binding.tabName and sf.tabs[binding.tabName] then
				sf.activeTab = binding.tabName
			end
			local tab = shared.getActiveTab()
			if tab and tab.pages and tab.pages[pIdx] then
				sf.activePage = pIdx
				shared.emit('showfileChanged')
			end
		end
	elseif binding.action == 'group' or binding.action == 'step' or binding.action == 'color' or binding.action == 'position' or binding.action == 'timecode' or binding.action == 'intensity' or binding.action == 'iris' or binding.action == 'gobo' or binding.action == 'texture' or binding.action == 'gif' or binding.action == 'cams' then
		local winId, sk = tostring(binding.target):match('^([^:]+):(.+)$')
		local win = winId and shared.findWindowById(winId)
		local slot = win and win.slots and win.slots[sk]
		if not slot then return end
		if binding.action == 'group' and slot.selections then
			shared.setGroupSelections(slot.selections)
		elseif binding.action == 'cams' and camsEngine then
			camsEngine.setWatching(true)
			camsEngine.triggerCue(binding.target, slot, true)
		elseif binding.action == 'step' then
			stepEngine.trigger(binding.target, slot, true)
		elseif binding.action == 'position' then
			fixtureEngine.recallPositionPreset(binding.target, slot, true)
		elseif binding.action == 'timecode' then
			timecodeEngine.toggle(binding.target, slot, true)
		elseif binding.action == 'intensity' then
			if #shared.selections > 0 then
				fixtureEngine.setAttrOnSelections(shared.selections, 'dim', tonumber(slot.value) or 0, 'raw', true)
			end
		elseif binding.action == 'iris' then
			if #shared.selections > 0 then
				fixtureEngine.setAttrOnSelections(shared.selections, 'iris', math.clamp(tonumber(slot.value) or 100, 5, 100), 'raw', true)
			end
		elseif binding.action == 'gobo' then
			if #shared.selections > 0 then
				local gNum = math.round(tonumber(slot.gobo) or 0)
				fixtureEngine.setAttrOnSelections(shared.selections, 'gobo', gNum, 'raw', true)
				if slot.spin ~= nil then
					fixtureEngine.setAttrOnSelections(shared.selections, 'gobo spin', tonumber(slot.spin) or 0, 'raw', true)
				end
			end
		elseif binding.action == 'texture' and slot.texDef then
			if #shared.selections > 0 then
				fixtureEngine.applyBeamTexturePreset(shared.selections, slot.texDef, true, binding.target)
			end
		elseif binding.action == 'gif' then
			local runKey = binding.target
			if tdRuntime and tdRuntime.isTDGraph and tdRuntime.isTDGraph(slot.nodeGraph) then
				if tdRuntime.isPlaying(runKey) then
					tdRuntime.stop(runKey, true)
				else
					tdRuntime.play(runKey, slot.nodeGraph, true)
				end
				return
			end
			local isPlaying = shared.activeGifSlots and shared.activeGifSlots[runKey] == true
			if isPlaying then
				shared.sendAddonAction('gif', {op = 'stop', runKey = runKey, slotKey = runKey})
				shared.emit('recordEvent', {kind = 'gif', key = runKey, active = false})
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
						runKey = runKey,
						slotKey = runKey,
					})
					shared.emit('recordEvent', {
						kind = 'gif',
						key = runKey,
						active = true,
						gifData = common.deepCopy(gifPayload),
						group = slot.group or targetIndices,
						label = slot.name or slot.gifName or 'gif',
					})
				end
			end
		elseif binding.action == 'color' and slot.colors then
			if #shared.selections > 0 then
				fixtureEngine.applyColorPreset(shared.selections, slot.colors, slot.mode or 'align', true)
			end
		end
	elseif binding.action == 'faderUp' or binding.action == 'faderDown' or binding.action == 'faderSet' then

		local winId, sk = tostring(binding.target):match('^([^:]+):(.+)$')
		local win = winId and shared.findWindowById(winId)
		local slot = win and win.slots and win.slots[sk]
		if not slot or slot.read then return end
		if (shared.isWindowRestricted and shared.isWindowRestricted(win)) or (shared.isSlotRestricted and shared.isSlotRestricted(win.kind, slot)) then
			return
		end
		local cur, err = shared.getFaderValue(win, sk)
		if err or cur == nil then return end
		local lo, hi = shared.getFaderBounds(win, sk)
		local step = math.abs(tonumber(binding.step) or 10)
		local function commit(v)
			shared.setFaderValue(win, sk, v, true)
		end
		if binding.action == 'faderUp' then
			commit(cur + step)
		elseif binding.action == 'faderDown' then
			commit(cur - step)
		else
			local now = os.clock()
			local t = tostring(binding.target)
			local last = lastFaderPress[t] or 0
			local isDouble = (now - last) <= 0.35
			lastFaderPress[t] = now
			if isDouble then
				local primary
				if binding.setTo == 'lock' and binding.lockValue ~= nil then
					primary = math.clamp(tonumber(binding.lockValue) or hi, math.min(lo, hi), math.max(lo, hi))
				elseif binding.setTo == 'min' then
					primary = lo
				else
					primary = hi
				end
				local span = math.abs(hi - lo)
				local atPrimary = span > 0.0001 and math.abs(cur - primary) <= span * 0.002

				commit(atPrimary and ((primary == hi) and lo or hi) or primary)
			else
				commit(cur + step)
			end
		end
	end
end

keybinds.init(shared, common, executeKeybind)
if pyroEngine and pyroEngine.init then
	pyroEngine.init(shared)
end
if graphEngine and graphEngine.init then
	graphEngine.init(common)
end
if crowdEngine and crowdEngine.init then
	crowdEngine.init(shared, fixtureEngine)
end
if camsEngine and camsEngine.init then
	camsEngine.init(shared, fixtureEngine, graphEngine)
end
if pixelFrameEditor and pixelFrameEditor.init then
	pixelFrameEditor.init(shared, common, fixtureEngine)
end
if proTools and proTools.init then
	proTools.init({
		shared = shared,
		common = common,
		fixtureEngine = fixtureEngine,
		effectEngine = effectEngine,
		stepEngine = stepEngine,
		camsEngine = camsEngine,
		crowdEngine = crowdEngine,
	})
end
shared.effectEngine = effectEngine
windowMod.init(shared, common, fixtureEngine, effectEngine, stepEngine, editors, keybinds, timecodeEngine, addonsUi)
canvasMod.init(shared, common, windowMod)
controller.init({
	shared = shared,
	common = common,
	fixtureEngine = fixtureEngine,
	effectEngine = effectEngine,
	stepEngine = stepEngine,
	timecodeEngine = timecodeEngine,
	modals = modals,
	editors = editors,
	encoders = encoders,
	canvas = canvasMod,
	keybinds = keybinds,
	addonsUi = addonsUi,
	screenGui = screenGui,
})

local mountedSgs = {}
local panelIdx = 0
local function tryMountDisplayPart(part)
	if not part or not part.Parent then return end
	local sg = part:FindFirstChildOfClass('SurfaceGui')
	if sg then
		if mountedSgs[sg] then return end
		mountedSgs[sg] = true
		panelIdx += 1
		local idx = panelIdx
		sg.Adornee = part
		sg.ResetOnSpawn = false
		if screenGui and screenGui.Parent then
			sg.Parent = screenGui.Parent
		end
		local ctrl = controller.mountPanel(sg, idx)
		if idx == 1 and shared.options.startDocked then
			ctrl.setDocked(true)
		end
		return
	end
	local conn
	conn = part.ChildAdded:Connect(function(ch)
		if ch:IsA('SurfaceGui') then
			if conn then conn:Disconnect(); conn = nil end
			tryMountDisplayPart(part)
		end
	end)
end

local function scanAndMountDisplays()
	local displayParts = kitFolder.Displays:GetChildren()
	table.sort(displayParts, function(a, b)
		local na = tonumber(a.Name:match('(%d+)$')) or 999
		local nb = tonumber(b.Name:match('(%d+)$')) or 999
		if na ~= nb then return na < nb end
		if a.Name ~= b.Name then return a.Name < b.Name end
		if a:IsA('BasePart') and b:IsA('BasePart') then
			if math.abs(a.Position.X - b.Position.X) > 0.1 then
				return a.Position.X < b.Position.X
			end
			return a.Position.Z < b.Position.Z
		end
		return false
	end)
	for _, part in displayParts do
		tryMountDisplayPart(part)
	end
end

if #kitFolder.Displays:GetChildren() == 0 then
	local tWait = os.clock()
	while #kitFolder.Displays:GetChildren() == 0 and os.clock() - tWait < 3 do
		task.wait(0.1)
	end
end
scanAndMountDisplays()
kitFolder.Displays.ChildAdded:Connect(function(part)
	task.defer(function()
		tryMountDisplayPart(part)
	end)
end)

for _, ev in (initData.attrStates or {}) do
	if ev.kind == 'attr' and type(ev.payload) == 'table' then
		local p = ev.payload
		if p.colorPreset then
			fixtureEngine.applyColorPreset(p.selections, p.colorPreset, p.mode, false)
		else
			fixtureEngine.setAttrOnSelections(p.selections, p.attr, p.value, p.mode, false, p.tricks)
		end
	elseif ev.kind == 'locate' and type(ev.payload) == 'table' then
		fixtureEngine.locateSelections(ev.payload.selections, false)
	elseif ev.kind == 'position' and type(ev.payload) == 'table' then
		fixtureEngine.recallPositionPreset(ev.payload.key, ev.payload.data, false)
	end
end
if fixtureEngine.recomputeGroupTypeMasters then
	fixtureEngine.recomputeGroupTypeMasters()
end
if fixtureEngine.recomputePlaybacks then
	fixtureEngine.recomputePlaybacks(false)
end
shared.on('groupMasterChanged', function()
	if fixtureEngine.recomputeGroupTypeMasters then
		fixtureEngine.recomputeGroupTypeMasters()
	end
end)
shared.on('showfileChanged', function(op)
	if type(op) == 'table' and op.op == 'updateWindow' then return end
	if shared.refreshMastersCache then shared.refreshMastersCache() end
	if fixtureEngine.recomputeGroupTypeMasters then fixtureEngine.recomputeGroupTypeMasters() end
	if fixtureEngine.recomputePlaybacks then fixtureEngine.recomputePlaybacks(false) end
end)
for key, payload in (initData.activeEffects or {}) do
	if payload and payload.data then
		effectEngine.start(key, payload.data, false)
	end
end

local localName = players.LocalPlayer.Name
local ptrTimer = 0
runService.RenderStepped:Connect(function(dt)
	timecodeEngine.step(dt)
	local needPointer = false
	for _, f in shared.follows do
		if f.mode == 'pointer' and f.playerName == localName then
			needPointer = true
			break
		end
	end
	if not needPointer then return end

	local cam = workspace.CurrentCamera
	if not cam then return end
	local mPos = userInput:GetMouseLocation()
	local ray = cam:ViewportPointToRay(mPos.X, mPos.Y)
	local res = workspace:Raycast(ray.Origin, ray.Direction * 1000)
	local worldPt = res and res.Position or (ray.Origin + ray.Direction * 120)
	shared.pointerPositions[localName] = worldPt

	ptrTimer += dt
	if ptrTimer >= 0.05 then
		ptrTimer = 0
		shared.sendAction('pointerPos', {playerName = localName, pos = worldPt})
	end
end)

local myId = players.LocalPlayer.UserId
remotes.Dispatch.OnClientEvent:Connect(function(kind, payload, senderId)
	if kind == 'whitelistState' and type(payload) == 'table' then
		shared.unlocked = payload.unlocked == true
		shared.manual = payload.manual == true
		if type(payload.perms) == 'table' then
			shared.perms = payload.perms
		end
		shared.emit('whitelistChanged')
		return
	elseif kind == 'usersUpdate' and type(payload) == 'table' then
		shared.users = payload
		return
	elseif kind == 'showfileMeta' and type(payload) == 'table' then
		shared.lastSaved = payload.lastSaved or shared.lastSaved
		shared.autosave = payload.autosave == true
		if tonumber(payload.autosaveIntervalMin) then
			shared.autosaveIntervalMin = tonumber(payload.autosaveIntervalMin)
		end
		if payload.autoSaved == true then
			shared.emit('autoSaved', payload.pillText or 'Auto Saved')
		end
		return
	end

	if senderId == myId then return end

	if kind == 'showfileUpdate' and type(payload) == 'table' then
		shared.showfile = payload
		shared._lastCommittedShowfile = common.deepCopy(payload)
		if senderId == 0 then
			effectEngine.stopAll()
			stepEngine.stopAll()
			timecodeEngine.stopAll(false)
			table.clear(shared.follows)
			shared.emit('followChanged')
		end
		if shared.refreshMastersCache then
			shared.refreshMastersCache()
		end
		shared.emit('showfileChanged')
	elseif kind == 'showfileOp' and type(payload) == 'table' then
		if shared.showfile and common.applyShowfileOp(shared.showfile, payload) then
			if shared.refreshMastersCache then
				shared.refreshMastersCache()
			end
			shared.emit('showfileChanged', payload)
			task.defer(function()
				if shared.showfile then
					shared._lastCommittedShowfile = common.deepCopy(shared.showfile)
				end
			end)
		end
	elseif kind == 'clock' then
		shared.clockHour = tonumber(payload) or shared.clockHour
		shared.emit('clockChanged')
	elseif kind == 'blackout' then
		shared.blackout = payload == true
		fixtureEngine.refreshAll()
		shared.emit('blackoutChanged')
	elseif kind == 'fader' and type(payload) == 'table' then
		shared.faderValues[payload.key] = payload.value
		if shared.refreshMastersCache then
			shared.refreshMastersCache()
		end
		if fixtureEngine.recomputeGroupTypeMasters then
			fixtureEngine.recomputeGroupTypeMasters()
		end
		shared.emit('faderChanged', payload.key, payload.value)
		shared.emit('playbackChanged', payload.key)
	elseif kind == 'speed' and type(payload) == 'table' and payload.key then
		shared.speedStates = shared.speedStates or {}
		shared.speedStates[payload.key] = {
			bpm = tonumber(payload.bpm) or 120,
			mult = tonumber(payload.mult) or 1.0,
			paused = payload.paused == true,
			tapTimes = {},
		}
		shared.faderValues[payload.key] = tonumber(payload.bpm) or 120
		shared.emit('speedChanged', payload.key)
		shared.emit('faderChanged', payload.key, payload.bpm)
	elseif kind == 'locate' and type(payload) == 'table' then
		fixtureEngine.locateSelections(payload.selections, false)
	elseif kind == 'baseSnapshot' and type(payload) == 'table' then
		fixtureEngine.applyBaseSnapshot(payload, false)
	elseif kind == 'playback' and type(payload) == 'table' then
		if payload.op == 'flash' then
			shared.playbackFlash[payload.key] = payload.active and true or nil
		elseif payload.op == 'swop' then
			if payload.active then
				shared.playbackSwop = payload.key
			elseif shared.playbackSwop == payload.key then
				shared.playbackSwop = nil
			end
		end
		shared.emit('playbackChanged', payload.key)
	elseif kind == 'timecode' and type(payload) == 'table' then
		if payload.op == 'start' and payload.data then
			timecodeEngine.start(payload.key, payload.data, payload.time, false)
		elseif payload.op == 'pause' then
			timecodeEngine.pause(payload.key, false)
		elseif payload.op == 'stop' then
			timecodeEngine.stop(payload.key, false)
		elseif payload.op == 'seek' and payload.data then
			timecodeEngine.seek(payload.key, payload.data, payload.time, payload.playing, false)
		end
	elseif kind == 'bpm' and type(payload) == 'table' then
		if shared.setMasterBpm then
			shared.setMasterBpm(payload.bpm, payload.windowId, false)
		else
			shared.bpmStates[payload.windowId] = shared.bpmStates[payload.windowId] or {taps = {}}
			shared.bpmStates[payload.windowId].bpm = payload.bpm
			shared.bpmStates[payload.windowId].lastBeat = os.clock()
			shared.emit('bpmChanged', payload.windowId)
		end
	elseif kind == 'clockWidget' and type(payload) == 'table' then
		shared.clockStates[payload.windowId] = payload.state
	elseif kind == 'effect' and type(payload) == 'table' then
		if payload.active and payload.data then
			effectEngine.start(payload.key, payload.data, false)
		else
			effectEngine.stop(payload.key, payload.immediate == true)
		end
	elseif kind == 'step' and type(payload) == 'table' then
		if payload.op == 'stop' then
			stepEngine.stop(payload.key, false)
		else
			stepEngine.trigger(payload.key, payload.data, false)
		end
	elseif kind == 'position' and type(payload) == 'table' then
		fixtureEngine.recallPositionPreset(payload.key, payload.data, false)
	elseif kind == 'attr' and type(payload) == 'table' then
		if payload.colorPreset then
			fixtureEngine.applyColorPreset(payload.selections, payload.colorPreset, payload.mode, false)
		else
			fixtureEngine.setAttrOnSelections(payload.selections, payload.attr, payload.value, payload.mode, false, payload.tricks)
		end
	elseif kind == 'follow' and type(payload) == 'table' then
		if payload.mode then
			shared.follows[payload.key] = payload
		else
			shared.follows[payload.key] = nil
		end
		shared.emit('followChanged')
	elseif kind == 'sweepColor' and type(payload) == 'table' then
		if (payload.which == 'L' or payload.which == 'H') and type(payload.rgb) == 'table' and shared.setSweepColor then
			shared.setSweepColor(payload.which, payload.rgb, false)
		end
	elseif kind == 'crowdState' and type(payload) == 'table' then
		if crowdEngine and crowdEngine.applyState then
			crowdEngine.applyState(payload, false)
		end
	elseif kind == 'camState' and type(payload) == 'table' then
		if camsEngine and camsEngine.applyPatch then
			camsEngine.applyPatch(payload, false)
		end
	elseif kind == 'pointerPos' and type(payload) == 'table' then
		shared.pointerPositions[payload.playerName] = payload.pos
	elseif kind == 'hoistOffsets' and type(payload) == 'table' then
		if type(payload.offsets) == 'table' then
			for _, h in shared.hoists do
				local upd = payload.offsets[h.id]
				if upd then
					h.offset = upd.offset
					h.maxOffset = upd.maxOffset or h.maxOffset
					if fixtureEngine.syncHoistOffsetFromServer then
						fixtureEngine.syncHoistOffsetFromServer(h.id, upd.offset, upd.maxOffset)
					end
				end
			end
		end
		if type(payload.activeGroups) == 'table' then
			shared.activeHoistGroups = payload.activeGroups
		end
		shared.emit('hoistsChanged')
	elseif kind == 'addonState' and type(payload) == 'table' then
		if payload.system == 'laser' and type(payload.laserState) == 'table' then
			for k, v in payload.laserState do shared.laserState[k] = v end
		elseif payload.system == 'gif' then
			if type(payload.gifState) == 'table' then
				for k, v in payload.gifState do shared.gifState[k] = v end
			end
			if type(payload.activeModels) == 'table' then
				shared.activeGifModels = payload.activeModels
			end
			if type(payload.activeSlots) == 'table' then
				shared.activeGifSlots = payload.activeSlots
			end
			fixtureEngine.refreshAll()
		elseif payload.system == 'beamTexture' and type(payload.texDef) == 'table' then
			fixtureEngine.applyBeamTexturePreset(payload.selections, payload.texDef, false, payload.slotKey)
		elseif payload.system == 'pyro' and pyroEngine and type(payload.payload) == 'table' then
			pyroEngine.setPyro(payload.payload)
		elseif payload.system == 'firework' and pyroEngine and type(payload.payload) == 'table' then
			pyroEngine.launchFirework(payload.payload)
		elseif payload.system == 'audio' and audioEngine and type(payload.payload) == 'table' then
			audioEngine.applyRemote(payload.payload)
		elseif payload.system == 'drones' and droneEngine and type(payload.payload) == 'table' then
			droneEngine.applyRemote(payload.payload)
		elseif payload.system == 'tdvisual' and tdRuntime and type(payload.payload) == 'table' then
			tdRuntime.applyRemote(payload.payload)
		elseif payload.system == 'announce' and securityCommands and type(payload.payload) == 'table' then
			securityCommands.showBanner(payload.payload.text)
		elseif payload.system == 'settings' then
			if payload.individualRaycast ~= nil then
				shared.options.individualRaycast = payload.individualRaycast == true
			end
			if payload.reducer ~= nil then
				local nextRed = payload.reducer ~= false
				shared.options.reducer = nextRed
				if reducer and reducer.setEnabled then
					reducer.setEnabled(nextRed, kitFolder, fixtureEngine)
				end
			end
			fixtureEngine.refreshAll()
		end
		shared.emit('addonsChanged', payload.system)
	end
end)

common.log('client', `running ver. {shared.version} in 'kit - {kitIndex}'`)
