--[[
  handles songs, numbered transparent speakers (Rig.main.speakers), smooth real-time EQ
  faders, 12-effect audio DSP filter node chains, and per-frame AudioAnalyzer frequency
  bands (sub, mid, peak, master) with clean gain staging and zero choppy AudioFilter lag
]]
local runService = game:GetService('RunService')
local soundService = game:GetService('SoundService')

local audioEngine = {}

local shared = nil
local common = nil

local PLAYER_BASE_VOL = 0.25

audioEngine.EQ_BANDS = {
	{key = 'b1', label = '63Hz',  freq = 63,    q = 1.2, zone = 'low'},
	{key = 'b2', label = '160Hz', freq = 160,   q = 1.4, zone = 'low'},
	{key = 'b3', label = '400Hz', freq = 400,   q = 1.4, zone = 'low'},
	{key = 'b4', label = '1kHz',  freq = 1000,  q = 1.4, zone = 'mid'},
	{key = 'b5', label = '2.5k',  freq = 2500,  q = 1.4, zone = 'mid'},
	{key = 'b6', label = '6.3k',  freq = 6300,  q = 1.4, zone = 'high'},
	{key = 'b7', label = '12kHz', freq = 12000, q = 1.3, zone = 'high'},
	{key = 'b8', label = '16kHz', freq = 16000, q = 1.2, zone = 'high'},
}

local state = {
	songId = 'rbxassetid://110636313131368',
	songName = 'Song 1',
	playing = false,
	paused = false,
	speed = 1.0,
	pitch = 1.0,
	masterGain = 1.0,
	bands = {0, 0, 0, 0, 0, 0, 0, 0},
	eq = {low = 0, mid = 0, high = 0},
	activeFilterKey = nil,
	activeFilterGraph = nil,
	lastTimePos = 0,
}

local audioRoot = nil
local masterPlayer = nil
local masterPitch = nil
local masterEq = nil
local masterFader = nil
local safetyLimiter = nil
local outBusFader = nil
local masterAnalyzer = nil
local dspFolder = nil
local dspInstById = {}
local currentTopologyKey = ''
local speakerBuses = {}
local speakerOrder = {}
local allAnalyzers = {}

local targetMasterGain = 1.0
local curMasterGain = 1.0
local targetMasterEq = {low = 0, mid = 0, high = 0}
local curMasterEq = {low = 0, mid = 0, high = 0}

local function getSpeakerRoot()
	local rig = shared and (shared.rig or (shared.kitFolder and shared.kitFolder:FindFirstChild('Rig')))
	local rs = rig and (rig:FindFirstChild('speakers') or rig:FindFirstChild('Speaker'))
	if rs then return rs end
	return workspace:FindFirstChild('Speaker')
end

local function makeWire(src, dst, parent)
	local w = Instance.new('Wire')
	w.Name = 'BlurAudioWire'
	w.SourceInstance = src
	w.TargetInstance = dst
	w.Parent = parent
	return w
end

local function computeEq3FromBands(bands)
	local low = ((bands[1] or 0) + (bands[2] or 0) + (bands[3] or 0)) / 3
	local mid = ((bands[4] or 0) + (bands[5] or 0)) / 2
	local high = ((bands[6] or 0) + (bands[7] or 0) + (bands[8] or 0)) / 3
	return math.clamp(low, -24, 18), math.clamp(mid, -24, 18), math.clamp(high, -24, 18)
end

local function ensureAudioRig()
	pcall(function()
		soundService.DefaultListenerLocation = Enum.ListenerLocation.Character
	end)

	if audioRoot and audioRoot.Parent then return end
	local hostParent = (shared and shared.kitFolder) or workspace
	audioRoot = hostParent:FindFirstChild('BlurAudioBus') or Instance.new('Folder')
	audioRoot.Name = 'BlurAudioBus'
	audioRoot.Parent = hostParent

	for _, ch in ipairs(audioRoot:GetChildren()) do
		if ch:IsA('Wire') or ch.Name:match('^EQBand_%d+$') then
			ch:Destroy()
		end
	end

	masterPlayer = audioRoot:FindFirstChild('MasterPlayer') or Instance.new('AudioPlayer')
	masterPlayer.Name = 'MasterPlayer'
	masterPlayer.Looping = true
	masterPlayer.AssetId = state.songId
	pcall(function() masterPlayer.Volume = PLAYER_BASE_VOL end)
	pcall(function() masterPlayer.PlaybackSpeed = state.speed or 1.0 end)
	masterPlayer.Parent = audioRoot

	masterPitch = audioRoot:FindFirstChild('MasterPitch') or Instance.new('AudioPitchShifter')
	masterPitch.Name = 'MasterPitch'
	pcall(function() masterPitch.Pitch = math.clamp(state.pitch or 1.0, 0.5, 2.0) end)
	masterPitch.Parent = audioRoot

	masterEq = audioRoot:FindFirstChild('MasterEQ') or Instance.new('AudioEqualizer')
	masterEq.Name = 'MasterEQ'
	masterEq.Parent = audioRoot

	masterFader = audioRoot:FindFirstChild('MasterFader') or Instance.new('AudioFader')
	masterFader.Name = 'MasterFader'
	masterFader.Volume = state.masterGain
	masterFader.Parent = audioRoot

	safetyLimiter = audioRoot:FindFirstChild('SafetyLimiter') or Instance.new('AudioLimiter')
	safetyLimiter.Name = 'SafetyLimiter'
	pcall(function() safetyLimiter.MaxLevel = -1.5 end)
	safetyLimiter.Parent = audioRoot

	outBusFader = audioRoot:FindFirstChild('OutBusFader') or Instance.new('AudioFader')
	outBusFader.Name = 'OutBusFader'
	outBusFader.Volume = 1
	outBusFader.Parent = audioRoot

	masterAnalyzer = audioRoot:FindFirstChild('MasterAnalyzer') or Instance.new('AudioAnalyzer')
	masterAnalyzer.Name = 'MasterAnalyzer'
	masterAnalyzer.Parent = audioRoot

	dspFolder = audioRoot:FindFirstChild('DSPChain') or Instance.new('Folder')
	dspFolder.Name = 'DSPChain'
	dspFolder.Parent = audioRoot

	makeWire(masterPlayer, masterPitch, audioRoot)
	makeWire(masterPitch, masterEq, audioRoot)
	makeWire(masterEq, masterFader, audioRoot)
	makeWire(safetyLimiter, outBusFader, audioRoot)
	makeWire(outBusFader, masterAnalyzer, audioRoot)

	dspFolder:ClearAllChildren()
	table.clear(dspInstById)
	currentTopologyKey = '__bypass__'
	makeWire(masterFader, safetyLimiter, dspFolder)

	table.clear(speakerBuses)
	table.clear(speakerOrder)
	table.clear(allAnalyzers)
	local spkRoot = getSpeakerRoot()
	if spkRoot then
		local nodes = {}
		for _, ch in ipairs(spkRoot:GetChildren()) do
			if ch:IsA('Model') or ch:IsA('BasePart') or ch:IsA('Folder') then
				table.insert(nodes, ch)
			end
		end
		table.sort(nodes, function(a, b)
			local na, nb = tonumber(a.Name), tonumber(b.Name)
			if na and nb and na ~= nb then return na < nb end
			return a.Name < b.Name
		end)

		for _, m in ipairs(nodes) do
			local sName = m.Name
			local sEq = audioRoot:FindFirstChild('SpkEQ_' .. sName) or Instance.new('AudioEqualizer')
			sEq.Name = 'SpkEQ_' .. sName
			sEq.LowGain = 0
			sEq.MidGain = 0
			sEq.HighGain = 0
			sEq.Parent = audioRoot

			local sFader = audioRoot:FindFirstChild('SpkFader_' .. sName) or Instance.new('AudioFader')
			sFader.Name = 'SpkFader_' .. sName
			sFader.Volume = 1
			sFader.Parent = audioRoot

			makeWire(outBusFader, sEq, audioRoot)
			makeWire(sEq, sFader, audioRoot)

			local anList = {}
			local wiredAny = false
			for _, d in ipairs(m:GetDescendants()) do
				if d:IsA('Wire') and d.SourceInstance == nil and d.TargetInstance ~= nil then
					d.SourceInstance = sFader
					wiredAny = true
				elseif d:IsA('AudioAnalyzer') then
					table.insert(anList, d)
					table.insert(allAnalyzers, d)
				elseif d:IsA('AudioEmitter') then
					pcall(function() d.AcousticSimulationEnabled = false end)
				elseif d:IsA('AudioFader') then
					if d.Volume < 0.05 then d.Volume = 1.0 end
				elseif d:IsA('AudioCompressor') then
					if d.Threshold < -24 then
						pcall(function()
							d.Threshold = -12
							d.Ratio = 4
						end)
					end
				end
			end

			if not wiredAny then
				local directEmitter = m:FindFirstChildWhichIsA('AudioEmitter', true)
				if not directEmitter then
					directEmitter = Instance.new('AudioEmitter')
					directEmitter.Name = 'SpeakerEmitter'
					directEmitter.AcousticSimulationEnabled = false
					directEmitter.Parent = m
				end
				makeWire(sFader, directEmitter, audioRoot)
			end

			speakerBuses[sName] = {
				fader = sFader,
				eq = sEq,
				analyzers = anList,
				gain = 1.0,
				targetGain = 1.0,
				bands = {0, 0, 0, 0, 0, 0, 0, 0},
				targetEq = {low = 0, mid = 0, high = 0},
				curEq = {low = 0, mid = 0, high = 0},
			}
			table.insert(speakerOrder, sName)
		end
	end
end

local function stepAudioSmoothing(dt)
	if not audioRoot or not audioRoot.Parent then return end
	local alpha = math.clamp(dt * 18, 0.05, 1)

	if masterFader and masterFader.Parent then
		curMasterGain += (targetMasterGain - curMasterGain) * alpha
		if math.abs(masterFader.Volume - curMasterGain) > 0.0005 then
			masterFader.Volume = curMasterGain
		end
	end

	if masterEq and masterEq.Parent then
		curMasterEq.low += (targetMasterEq.low - curMasterEq.low) * alpha
		curMasterEq.mid += (targetMasterEq.mid - curMasterEq.mid) * alpha
		curMasterEq.high += (targetMasterEq.high - curMasterEq.high) * alpha
		if math.abs(masterEq.LowGain - curMasterEq.low) > 0.01 then masterEq.LowGain = curMasterEq.low end
		if math.abs(masterEq.MidGain - curMasterEq.mid) > 0.01 then masterEq.MidGain = curMasterEq.mid end
		if math.abs(masterEq.HighGain - curMasterEq.high) > 0.01 then masterEq.HighGain = curMasterEq.high end
	end

	for _, bus in pairs(speakerBuses) do
		if bus.fader and bus.fader.Parent then
			bus.gain += (bus.targetGain - bus.gain) * alpha
			if math.abs(bus.fader.Volume - bus.gain) > 0.0005 then
				bus.fader.Volume = bus.gain
			end
		end
		if bus.eq and bus.eq.Parent then
			bus.curEq.low += (bus.targetEq.low - bus.curEq.low) * alpha
			bus.curEq.mid += (bus.targetEq.mid - bus.curEq.mid) * alpha
			bus.curEq.high += (bus.targetEq.high - bus.curEq.high) * alpha
			if math.abs(bus.eq.LowGain - bus.curEq.low) > 0.01 then bus.eq.LowGain = bus.curEq.low end
			if math.abs(bus.eq.MidGain - bus.curEq.mid) > 0.01 then bus.eq.MidGain = bus.curEq.mid end
			if math.abs(bus.eq.HighGain - bus.curEq.high) > 0.01 then bus.eq.HighGain = bus.curEq.high end
		end
	end
end

local function applyDspParamsInPlace(inst, kind, params)
	if not inst or not inst.Parent then return end
	params = params or {}
	pcall(function()
		if kind == 'Chorus' then
			inst.Depth = math.clamp(tonumber(params.Depth) or 0.45, 0, 1)
			inst.Rate = math.clamp(tonumber(params.Rate) or 1.5, 0.1, 20)
			inst.Mix = math.clamp(tonumber(params.Mix) or 0.5, 0, 1)
		elseif kind == 'Compressor' then
			inst.Threshold = math.clamp(tonumber(params.Threshold) or -14, -80, 0)
			inst.Ratio = math.clamp(tonumber(params.Ratio) or 4, 1, 50)
			inst.MakeupGain = math.clamp(tonumber(params.MakeupGain) or 2, 0, 30)
		elseif kind == 'Distortion' then
			inst.Level = math.clamp(tonumber(params.Level) or 0.4, 0, 1)
		elseif kind == 'Echo' then
			inst.DelayTime = math.clamp(tonumber(params.DelayTime) or 0.35, 0.01, 5)
			inst.Feedback = math.clamp(tonumber(params.Feedback) or 0.4, 0, 0.95)
			inst.WetLevel = math.clamp(tonumber(params.WetLevel) or -6, -80, 6)
		elseif kind == 'Equalizer' then
			inst.LowGain = math.clamp(tonumber(params.LowGain) or 0, -24, 18)
			inst.MidGain = math.clamp(tonumber(params.MidGain) or 0, -24, 18)
			inst.HighGain = math.clamp(tonumber(params.HighGain) or 0, -24, 18)
		elseif kind == 'Filter' then
			inst.Frequency = math.clamp(tonumber(params.Frequency) or 1200, 40, 20000)
			inst.Q = math.clamp(tonumber(params.Q) or 1.4, 0.2, 12)
		elseif kind == 'Limiter' then
			inst.MaxLevel = math.clamp(tonumber(params.MaxLevel) or -1, -60, 0)
		elseif kind == 'PitchShifter' then
			inst.Pitch = math.clamp(tonumber(params.Pitch) or 1.0, 0.5, 2.0)
		elseif kind == 'Reverb' then
			inst.DecayTime = math.clamp(tonumber(params.DecayTime) or 2.4, 0.1, 12)
			inst.WetLevel = math.clamp(tonumber(params.WetLevel) or -8, -80, 6)
		elseif kind == 'Flanger' then
			inst.Rate = math.clamp(tonumber(params.Rate) or 0.8, 0.05, 16)
			inst.Depth = math.clamp(tonumber(params.Depth) or 0.55, 0, 1)
			inst.Mix = math.clamp(tonumber(params.Mix) or 0.5, 0, 1)
		elseif kind == 'Gate' then
			inst.Threshold = math.clamp(tonumber(params.Threshold) or -30, -80, 0)
		elseif kind == 'Tremolo' then
			inst.Rate = math.clamp(tonumber(params.Rate) or 4, 0.1, 20)
			inst.Depth = math.clamp(tonumber(params.Depth) or 0.5, 0, 1)
		end
	end)
end

local function createRobloxDspInstance(kind, params)
	local classMap = {
		Chorus = 'AudioChorus',
		Compressor = 'AudioCompressor',
		Distortion = 'AudioDistortion',
		Echo = 'AudioEcho',
		Equalizer = 'AudioEqualizer',
		Filter = 'AudioFilter',
		Limiter = 'AudioLimiter',
		PitchShifter = 'AudioPitchShifter',
		Reverb = 'AudioReverb',
		Flanger = 'AudioFlanger',
		Gate = 'AudioGate',
		Tremolo = 'AudioTremolo',
	}
	local cls = classMap[kind]
	if not cls then return nil end
	local inst = Instance.new(cls)
	applyDspParamsInPlace(inst, kind, params)
	return inst
end

local function computeTopologyKey(graphData)
	if type(graphData) ~= 'table' or type(graphData.nodes) ~= 'table' or type(graphData.links) ~= 'table' or #graphData.links == 0 then
		return '__bypass__'
	end
	local nParts, lParts = {}, {}
	for _, nd in ipairs(graphData.nodes) do
		if nd.id ~= 'in' and nd.id ~= 'out' then
			table.insert(nParts, tostring(nd.id) .. ':' .. tostring(nd.kind))
		end
	end
	for _, lk in ipairs(graphData.links) do
		table.insert(lParts, tostring(lk.from) .. '>' .. tostring(lk.to))
	end
	table.sort(nParts)
	table.sort(lParts)
	return table.concat(nParts, ',') .. '|' .. table.concat(lParts, ',')
end

function audioEngine.applyFilterGraph(graphData, filterKey, sync)
	ensureAudioRig()
	state.activeFilterKey = filterKey
	state.activeFilterGraph = graphData

	local topoKey = computeTopologyKey(graphData)
	if topoKey == currentTopologyKey and topoKey ~= '__bypass__' then
		for _, nd in ipairs(graphData.nodes) do
			if nd.id ~= 'in' and nd.id ~= 'out' then
				local inst = dspInstById[nd.id]
				if inst and inst.Parent then
					applyDspParamsInPlace(inst, nd.kind, nd.params)
				end
			end
		end
	else
		dspFolder:ClearAllChildren()
		table.clear(dspInstById)
		currentTopologyKey = topoKey

		if topoKey == '__bypass__' then
			makeWire(masterFader, safetyLimiter, dspFolder)
		else
			local instById = {
				['in'] = masterFader,
				['out'] = safetyLimiter,
			}
			for _, nd in ipairs(graphData.nodes) do
				if nd.id ~= 'in' and nd.id ~= 'out' then
					local ok, dsp = pcall(createRobloxDspInstance, nd.kind, nd.params)
					if ok and dsp then
						dsp.Name = 'DSP_' .. tostring(nd.id)
						dsp.Parent = dspFolder
						instById[nd.id] = dsp
						dspInstById[nd.id] = dsp
					end
				end
			end
			local wiredAny = false
			for _, lk in ipairs(graphData.links) do
				local src = instById[lk.from]
				local dst = instById[lk.to]
				if src and dst and src ~= dst then
					makeWire(src, dst, dspFolder)
					wiredAny = true
				end
			end
			if not wiredAny then
				makeWire(masterFader, safetyLimiter, dspFolder)
				currentTopologyKey = '__bypass__'
			end
		end
	end

	if sync ~= false and shared then
		shared.sendAddonAction('audio', {op = 'filter', graph = graphData, filterKey = filterKey})
	end
	if sync ~= false and shared then shared.emit('audioStateChanged', state) end
end

local function normalizeAssetId(raw)
	local s = tostring(raw or ''):gsub('%s+', '')
	local digits = s:match('(%d+)')
	if digits then return 'rbxassetid://' .. digits end
	return s
end

function audioEngine.setSpeedPitch(speedVal, pitchVal, sync)
	ensureAudioRig()
	if speedVal ~= nil then
		state.speed = math.clamp(tonumber(speedVal) or 1.0, 0.25, 2.5)
	end
	if pitchVal ~= nil then
		state.pitch = math.clamp(tonumber(pitchVal) or 1.0, 0.5, 2.0)
	end
	if masterPlayer and masterPlayer.Parent then
		pcall(function() masterPlayer.PlaybackSpeed = state.speed end)
	end
	if masterPitch and masterPitch.Parent then
		pcall(function() masterPitch.Pitch = state.pitch end)
	end
	if sync ~= false and shared then
		shared.sendAddonAction('audio', {op = 'speedPitch', speed = state.speed, pitch = state.pitch})
	end
	if shared then shared.emit('audioStateChanged', state) end
end

function audioEngine.playSong(assetId, name, sync, opts)
	ensureAudioRig()
	local id = normalizeAssetId(assetId)
	if #id == 0 then return end
	if type(opts) == 'table' then
		state.speed = math.clamp(tonumber(opts.speed) or 1.0, 0.25, 2.5)
		state.pitch = math.clamp(tonumber(opts.pitch) or 1.0, 0.5, 2.0)
	end
	state.songId = id
	state.songName = name or id
	state.playing = true
	state.paused = false
	state.lastTimePos = 0
	masterPlayer.AssetId = id
	masterPlayer.TimePosition = 0
	pcall(function() masterPlayer.Volume = PLAYER_BASE_VOL end)
	pcall(function() masterPlayer.PlaybackSpeed = state.speed or 1.0 end)
	if masterPitch and masterPitch.Parent then
		pcall(function() masterPitch.Pitch = state.pitch or 1.0 end)
	end
	masterPlayer:Play()
	if sync ~= false and shared then
		shared.sendAddonAction('audio', {op = 'play', songId = id, songName = state.songName, speed = state.speed, pitch = state.pitch})
	end
	if shared then shared.emit('audioStateChanged', state) end
end

function audioEngine.stopSong(sync)
	ensureAudioRig()
	state.playing = false
	state.paused = false
	state.lastTimePos = 0
	masterPlayer:Stop()
	if sync ~= false and shared then
		shared.sendAddonAction('audio', {op = 'stop'})
	end
	if shared then shared.emit('audioStateChanged', state) end
end

function audioEngine.togglePause(sync)
	ensureAudioRig()
	if not state.playing then
		audioEngine.playSong(state.songId, state.songName, sync)
		return
	end
	state.paused = not state.paused
	if state.paused then
		state.lastTimePos = masterPlayer.TimePosition
		masterPlayer:Stop()
	else
		masterPlayer.TimePosition = state.lastTimePos or 0
		masterPlayer:Play()
	end
	if sync ~= false and shared then
		shared.sendAddonAction('audio', {op = 'pause', paused = state.paused})
	end
	if shared then shared.emit('audioStateChanged', state) end
end

function audioEngine.seekTo(seconds, sync)
	ensureAudioRig()
	local len = masterPlayer.TimeLength or 0
	local pos = math.clamp(tonumber(seconds) or 0, 0, math.max(0.1, len > 0 and len or 9999))
	state.lastTimePos = pos
	masterPlayer.TimePosition = pos
	if sync ~= false and shared then
		shared.sendAddonAction('audio', {op = 'seek', pos = pos})
	end
end

local function collectAllSongSlots()
	local list = {}
	if not shared or not shared.showfile or not shared.showfile.tabs then return list end
	for _, tab in pairs(shared.showfile.tabs) do
		for _, pg in ipairs(tab.pages or {}) do
			for _, w in ipairs(pg.windows or {}) do
				if w.kind == 'songs' and type(w.slots) == 'table' then
					for sk, sl in pairs(w.slots) do
						if sk ~= '1,1' and type(sl) == 'table' and sl.songId then
							table.insert(list, {songId = normalizeAssetId(sl.songId), name = sl.name or 'Song', speed = sl.speed, pitch = sl.pitch})
						end
					end
				end
			end
		end
	end
	return list
end

function audioEngine.stepSong(dir, sync)
	local songs = collectAllSongSlots()
	if #songs == 0 then return end
	local curIdx = 1
	for i, s in ipairs(songs) do
		if s.songId == state.songId then curIdx = i; break end
	end
	local nextIdx = ((curIdx - 1 + (dir or 1)) % #songs) + 1
	local pick = songs[nextIdx]
	audioEngine.playSong(pick.songId, pick.name, sync, {speed = pick.speed, pitch = pick.pitch})
end

function audioEngine.getSelectedSpeakerNames()
	if shared and shared.selections and #shared.selections > 0 then
		local out, seen = {}, {}
		local anySpkSel = false
		for _, sel in ipairs(shared.selections) do
			if type(sel) == 'table' then
				local fxLow = tostring(sel.fixture or ''):lower()
				if fxLow == 'speakers' or fxLow == 'speaker' then
					anySpkSel = true
					if sel.all or type(sel.indices) ~= 'table' then
						return nil
					end
					for _, idx in ipairs(sel.indices) do
						local nm = speakerOrder[tonumber(idx)] or tostring(idx)
						if speakerBuses[nm] and not seen[nm] then
							seen[nm] = true
							table.insert(out, nm)
						end
					end
				end
			end
		end
		if anySpkSel and #out > 0 then return out end
	end
	return nil
end

function audioEngine.getTargetSummary()
	local targets = audioEngine.getSelectedSpeakerNames()
	if targets and #targets > 0 then
		local firstBus = speakerBuses[targets[1]]
		return {
			isGroup = true,
			targets = targets,
			label = `Group ({#targets} Speaker{#targets == 1 and '' or 's'}: {table.concat(targets, ',')})`,
			gain = firstBus and firstBus.targetGain or 1.0,
			bands = firstBus and firstBus.bands or {0, 0, 0, 0, 0, 0, 0, 0},
		}
	end
	return {
		isGroup = false,
		targets = nil,
		label = `Master (All {#speakerOrder} Speakers)`,
		gain = state.masterGain,
		bands = state.bands,
	}
end

function audioEngine.setBand(bandIdx, dbVal, sync, targetNames)
	ensureAudioRig()
	local i = math.clamp(math.floor(tonumber(bandIdx) or 1), 1, 8)
	local v = math.clamp(tonumber(dbVal) or 0, -12, 12)
	local targets = targetNames or audioEngine.getSelectedSpeakerNames()
	if targets and #targets > 0 then
		for _, nm in ipairs(targets) do
			local bus = speakerBuses[nm]
			if bus then
				bus.bands[i] = v
				local lo, mi, hi = computeEq3FromBands(bus.bands)
				bus.targetEq.low = lo
				bus.targetEq.mid = mi
				bus.targetEq.high = hi
			end
		end
	else
		state.bands[i] = v
		local lo, mi, hi = computeEq3FromBands(state.bands)
		targetMasterEq.low = lo
		targetMasterEq.mid = mi
		targetMasterEq.high = hi
		state.eq.low = lo
		state.eq.mid = mi
		state.eq.high = hi
	end
	if sync ~= false and shared then
		shared.sendAddonAction('audio', {op = 'band', idx = i, db = v, targets = targets})
		shared.emit('audioStateChanged', state)
	end
end

function audioEngine.setAllBands(bandsArr, sync, targetNames)
	if type(bandsArr) ~= 'table' then return end
	for i = 1, 8 do
		audioEngine.setBand(i, tonumber(bandsArr[i]) or 0, false, targetNames)
	end
	if sync ~= false and shared then
		shared.sendAddonAction('audio', {op = 'bands', bands = bandsArr, targets = targetNames or audioEngine.getSelectedSpeakerNames()})
		shared.emit('audioStateChanged', state)
	end
end

function audioEngine.setEq(low, mid, high, sync, targetNames)
	ensureAudioRig()
	local l = math.clamp(tonumber(low) or 0, -12, 12)
	local m = math.clamp(tonumber(mid) or 0, -12, 12)
	local h = math.clamp(tonumber(high) or 0, -12, 12)
	audioEngine.setAllBands({l, l, l, m, m, h, h, h}, sync, targetNames)
end

function audioEngine.setZoneGain(zone, gain, sync, targetNames)
	ensureAudioRig()
	local g = math.clamp(tonumber(gain) or 1, 0, 2)
	local targets = targetNames or audioEngine.getSelectedSpeakerNames()
	if targets and #targets > 0 then
		for _, nm in ipairs(targets) do
			local bus = speakerBuses[nm]
			if bus then
				bus.targetGain = g
			end
		end
	else
		state.masterGain = g
		targetMasterGain = g
	end
	if sync ~= false and shared then
		shared.sendAddonAction('audio', {op = 'zone', zone = zone, gain = g, targets = targets})
		shared.emit('audioStateChanged', state)
	end
end

local ROLE_EQ = {
	full = {low = 0, mid = 0, high = 0},
	sub  = {low = 2, mid = -80, high = -80},
	top  = {low = -6, mid = 0, high = 0},
}

function audioEngine.applyGroupSpeakerRole(selections, role, sync)
	if type(selections) ~= 'table' then return end
	local rKey = tostring(role or 'full'):lower()
	local eqVals = ROLE_EQ[rKey]
	if not eqVals then return end
	ensureAudioRig()

	local spkRoot = getSpeakerRoot()
	local targets = {}
	local seen = {}
	for _, sel in ipairs(selections) do
		if type(sel) == 'table' then
			local fxLow = tostring(sel.fixture or ''):lower()
			if fxLow == 'speakers' or fxLow == 'speaker' then
				if sel.all then
					for _, nm in ipairs(speakerOrder) do
						if not seen[nm] then seen[nm] = true; table.insert(targets, nm) end
					end
				elseif type(sel.indices) == 'table' then
					for _, idx in ipairs(sel.indices) do
						local nm = speakerOrder[tonumber(idx)] or tostring(idx)
						if speakerBuses[nm] and not seen[nm] then
							seen[nm] = true
							table.insert(targets, nm)
						end
					end
				end
			end
		end
	end

	for _, nm in ipairs(targets) do
		local bus = speakerBuses[nm]
		if bus then
			bus.role = rKey
		end
		local part = spkRoot and spkRoot:FindFirstChild(nm)
		local spkEq = part and part:FindFirstChild('SpeakerEQ')
		if spkEq and spkEq:IsA('AudioEqualizer') then
			spkEq.LowGain = eqVals.low
			spkEq.MidGain = eqVals.mid
			spkEq.HighGain = eqVals.high
		end
	end

	if sync ~= false and shared and #targets > 0 then
		shared.sendAddonAction('audio', {op = 'role', selections = selections, role = rKey})
	end
end

function audioEngine.applyRemote(payload)
	if type(payload) ~= 'table' then return end
	local op = payload.op
	if op == 'play' then
		audioEngine.playSong(payload.songId, payload.songName, false, {speed = payload.speed, pitch = payload.pitch})
	elseif op == 'speedPitch' then
		audioEngine.setSpeedPitch(payload.speed, payload.pitch, false)
	elseif op == 'stop' then
		audioEngine.stopSong(false)
	elseif op == 'pause' then
		ensureAudioRig()
		state.paused = payload.paused == true
		if state.paused then
			state.lastTimePos = masterPlayer.TimePosition
			masterPlayer:Stop()
		else
			masterPlayer.TimePosition = state.lastTimePos or 0
			masterPlayer:Play()
		end
		if shared then shared.emit('audioStateChanged', state) end
	elseif op == 'seek' then
		audioEngine.seekTo(payload.pos, false)
	elseif op == 'band' then
		audioEngine.setBand(payload.idx, payload.db, false, payload.targets)
	elseif op == 'bands' then
		audioEngine.setAllBands(payload.bands, false, payload.targets)
	elseif op == 'eq' then
		audioEngine.setEq(payload.low, payload.mid, payload.high, false, payload.targets)
	elseif op == 'zone' then
		audioEngine.setZoneGain(payload.zone, payload.gain, false, payload.targets)
	elseif op == 'filter' then
		audioEngine.applyFilterGraph(payload.graph, payload.filterKey, false)
	elseif op == 'role' then
		audioEngine.applyGroupSpeakerRole(payload.selections, payload.role, false)
	end
end

function audioEngine.getState()
	return state
end

local function sampleAnalyzerPeak(list)
	if not list or #list == 0 then return 0 end
	local best = 0
	for i = 1, math.min(4, #list) do
		local a = list[i]
		if a and a.Parent then
			local p = a.PeakLevel or a.RmsLevel or 0
			if p > best then best = p end
		end
	end
	return math.clamp(best, 0, 1)
end

function audioEngine.getMeters()
	local mPeak = (masterAnalyzer and masterAnalyzer.Parent) and math.clamp(masterAnalyzer.PeakLevel or 0, 0, 1) or 0
	local spkPeak = sampleAnalyzerPeak(allAnalyzers)
	local spec = (masterAnalyzer and masterAnalyzer.Parent) and masterAnalyzer:GetSpectrum() or nil
	local bandLevels = {0, 0, 0, 0, 0, 0, 0, 0}
	if type(spec) == 'table' and #spec > 0 then
		local edges = {1, 3, 6, 12, 24, 48, 96, 160, math.max(161, #spec)}
		for b = 1, 8 do
			local lo = math.clamp(edges[b], 1, #spec)
			local hi = math.clamp(edges[b + 1], lo, #spec)
			local sum, cnt = 0, 0
			for k = lo, hi do
				sum += (tonumber(spec[k]) or 0)
				cnt += 1
			end
			local avg = (cnt > 0) and (sum / cnt) or 0
			bandLevels[b] = math.clamp(avg * 3.2, 0, 1)
		end
	elseif state.playing and not state.paused then
		for b = 1, 8 do bandLevels[b] = math.clamp(mPeak * (0.7 + 0.3 * math.sin(os.clock() * 6 + b)), 0, 1) end
	end
	local subPeak = math.max(bandLevels[1], bandLevels[2], spkPeak * 0.9)
	local midPeak = math.max(bandLevels[4], bandLevels[5], mPeak * 0.85)
	return {
		master = math.max(mPeak, spkPeak),
		mid = midPeak,
		sub = subPeak,
		bandLevels = bandLevels,
		spectrum = spec,
		timePos = (masterPlayer and masterPlayer.TimePosition) or 0,
		timeLen = (masterPlayer and masterPlayer.TimeLength) or 0,
	}
end

function audioEngine.init(sharedMod, commonMod)
	shared = sharedMod
	common = commonMod
	shared.audioLevels = shared.audioLevels or {master = 0, mid = 0, sub = 0, peak = 0}
	ensureAudioRig()
	runService.RenderStepped:Connect(function(dt)
		stepAudioSmoothing(dt)
		local m = audioEngine.getMeters()
		shared.audioLevels.master = m.master
		shared.audioLevels.mid = m.mid
		shared.audioLevels.sub = m.sub
		shared.audioLevels.peak = math.max(m.master, m.sub, m.mid)
	end)
end

return audioEngine
