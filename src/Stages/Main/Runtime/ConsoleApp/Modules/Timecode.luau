--[[
  the show timeline & live recording playback engine ! plays back recorded cues, effects,
  steps, faders, pyro, lasers, and commands locked to exact timestamps so you can run
  full synced shows hands-free
]]
local timecode = {}

local shared = nil
local common = nil
local fixtureEngine = nil
local effectEngine = nil
local stepEngine = nil

local timelines = {}

function timecode.init(sharedMod, commonMod, fixMod, fxMod, stepMod)
	shared = sharedMod
	common = commonMod
	fixtureEngine = fixMod
	effectEngine = fxMod
	stepEngine = stepMod
end

local function resolveClipSlot(clip)
	if not clip then return nil end
	if clip.slotPath then
		local found = shared.findSlotByPath(clip.slotPath)
		if found and found.slot then return found.slot end
	end
	local sf = shared.showfile
	if sf and sf.tabs and clip.slotLoc then
		local l = clip.slotLoc
		local tab = sf.tabs[l.tab]
		local pg = tab and tab.pages and tab.pages[l.page]
		for _, w in (pg and pg.windows or {}) do
			if w.id == l.winId and w.slots and w.slots[l.sk] then
				return w.slots[l.sk]
			end
		end
	end
	if sf and type(clip.slotPath) == 'string' then
		local winId, sk = clip.slotPath:match('%.([^%.]+)%.([^%.]+)$')
		if winId and sk then
			local w = shared.findWindowById(winId)
			if w and w.slots and w.slots[sk] then return w.slots[sk] end
		end
	end
	return nil
end

local function resolveTargetSelections(groupVal)
	local sels = groupVal
	if type(sels) == 'string' then
		local found = shared.findSlotByPath(sels)
		sels = found and found.slot and found.slot.selections or nil
	end
	if type(sels) == 'table' and #sels > 0 then
		return sels
	end
	if #shared.selections > 0 then
		return shared.selections
	end
	local allSels = {}
	for _, fName in fixtureEngine.getAvailableFixtures() do
		for _, mName in fixtureEngine.getModulesForFixture(fName) do
			table.insert(allSels, {fixture = fName, module = mName, all = true})
		end
	end
	return allSels
end

local function makeClipRuntimeKey(tlKey, trackId, clipId)
	return `__tc:{tlKey}:{trackId}:{clipId}`
end

local function deactivateClip(tlKey, trackId, clipId, clip)
	local rKey = makeClipRuntimeKey(tlKey, trackId, clipId)
	if not clip then return end
	if clip.kind == 'effect' then
		effectEngine.stop(rKey, false)
	elseif clip.kind == 'step' then
		stepEngine.stop(rKey, false)
	elseif clip.kind == 'intensity' then
		local sels = resolveTargetSelections(clip.group)
		if #sels > 0 then
			fixtureEngine.setAttrOnSelections(sels, 'dim', 0, 'raw', false)
		end
	elseif clip.kind == 'iris' then
		local sels = resolveTargetSelections(clip.group)
		if #sels > 0 then
			fixtureEngine.setAttrOnSelections(sels, 'iris', 100, 'raw', false)
		end
	elseif clip.kind == 'gobo' then
		local sels = resolveTargetSelections(clip.group)
		if #sels > 0 then
			fixtureEngine.setAttrOnSelections(sels, 'gobo', 0, 'raw', false)
			fixtureEngine.setAttrOnSelections(sels, 'wheel', 0, 'raw', false)
			fixtureEngine.setAttrOnSelections(sels, 'gobo spin', 0, 'raw', false)
		end
	elseif clip.kind == 'attr' and clip.attr then
		local sels = resolveTargetSelections(clip.group)
		if #sels > 0 then
			local defV = fixtureEngine.getDefaultAttrValue and fixtureEngine.getDefaultAttrValue(clip.attr) or 0
			fixtureEngine.setAttrOnSelections(sels, clip.attr, defV, 'raw', false)
		end
	elseif clip.kind == 'gif' then
		shared.sendAddonAction('gif', {op = 'stop', runKey = rKey})
	elseif clip.kind == 'laserLC' then
		if clip.restoreBlackout and shared.setLaserLC then
			shared.setLaserLC({blackout = false}, false, false)
		end
	elseif clip.kind == 'blackout' then
		if shared.setLaserLC then
			shared.setLaserLC({blackout = false}, false, false)
		end
	elseif clip.kind == 'song' then
		if shared.audioEngine and shared.audioEngine.stopSong then
			shared.audioEngine.stopSong(false)
		end
	end
end

local function activateClip(tlKey, trackId, clipId, clip, isScrub, curTime)
	local rKey = makeClipRuntimeKey(tlKey, trackId, clipId)
	if not clip then return end
	if clip.kind == 'effect' then
		local slot = clip.data or resolveClipSlot(clip)
		if slot then
			effectEngine.start(rKey, slot, false)
		end
	elseif clip.kind == 'step' then
		local slot = resolveClipSlot(clip)
		if slot then
			stepEngine.trigger(rKey, slot, false)
		end
	elseif clip.kind == 'position' then
		local slot = resolveClipSlot(clip)
		if slot then
			if isScrub then
				local copy = common.deepCopy(slot)
				copy.fade = 0.04
				fixtureEngine.recallPositionPreset(nil, copy, false)
			else
				fixtureEngine.recallPositionPreset(nil, slot, false)
			end
		end
	elseif clip.kind == 'color' then
		local slot = resolveClipSlot(clip)
		local cols = clip.colors or (slot and slot.colors)
		local cMode = clip.mode or (slot and slot.mode) or 'align'
		if cols then
			local sels = resolveTargetSelections(clip.group)
			if #sels > 0 then
				fixtureEngine.applyColorPreset(sels, cols, cMode, false)
			end
		end
	elseif clip.kind == 'intensity' then
		local sels = resolveTargetSelections(clip.group)
		if #sels > 0 then
			local slot = resolveClipSlot(clip)
			local val = tonumber(clip.value) or (slot and tonumber(slot.value)) or 100
			fixtureEngine.setAttrOnSelections(sels, 'dim', val, 'raw', false)
		end
	elseif clip.kind == 'iris' then
		local sels = resolveTargetSelections(clip.group)
		if #sels > 0 then
			local slot = resolveClipSlot(clip)
			local val = math.clamp(tonumber(clip.value) or (slot and tonumber(slot.value)) or 100, 5, 100)
			fixtureEngine.setAttrOnSelections(sels, 'iris', val, 'raw', false)
		end
	elseif clip.kind == 'gobo' then
		local sels = resolveTargetSelections(clip.group)
		if #sels > 0 then
			local slot = resolveClipSlot(clip)
			local gNum = math.round(tonumber(clip.gobo) or tonumber(clip.value) or (slot and tonumber(slot.gobo)) or 0)
			fixtureEngine.setAttrOnSelections(sels, 'gobo', gNum, 'raw', false)
			fixtureEngine.setAttrOnSelections(sels, 'wheel', gNum > 0 and 100 or 0, 'raw', false)
			local sp = clip.spin ~= nil and clip.spin or (slot and slot.spin)
			if sp ~= nil then
				fixtureEngine.setAttrOnSelections(sels, 'gobo spin', tonumber(sp) or 0, 'raw', false)
			end
		end
	elseif clip.kind == 'gif' then
		local slot = resolveClipSlot(clip)
		local gifData = clip.gifData or (slot and (slot.gifDef or slot.gifName)) or clip.label
		local grp = clip.group or (slot and slot.group)
		if gifData then
			local isIndexList = (type(grp) == 'table' and type(grp[1]) == 'string')
			shared.sendAddonAction('gif', {
				op = 'play',
				gif = gifData,
				group = (not isIndexList) and grp or nil,
				indices = isIndexList and grp or nil,
				runKey = rKey,
			})
		end
	elseif clip.kind == 'texture' then
		local slot = resolveClipSlot(clip)
		local texDef = clip.texDef or (slot and slot.texDef)
		local sels = resolveTargetSelections(clip.group or (slot and slot.group))
		if texDef and #sels > 0 then
			fixtureEngine.applyBeamTexturePreset(sels, texDef, false)
		end
	elseif clip.kind == 'laserLC' and type(clip.patch) == 'table' and shared.setLaserLC then
		shared.setLaserLC(clip.patch, false, false)
	elseif clip.kind == 'blackout' then
		if shared.setLaserLC then
			shared.setLaserLC({blackout = true}, false, false)
		end
	elseif clip.kind == 'song' then
		local ae = shared.audioEngine
		if ae and ae.playSong then
			local songId = clip.songId
			local songName = clip.songName or clip.label or 'Timecode Song'
			local speed = clip.speed
			local pitch = clip.pitch
			if (not songId or tostring(songId) == '') and (clip.slotPath or clip.slotLoc) then
				local slot = resolveClipSlot(clip)
				if slot then
					songId = slot.songId
					songName = slot.name or songName
					speed = speed or slot.speed
					pitch = pitch or slot.pitch
				end
			end
			if songId and tostring(songId) ~= '' then
				ae.playSong(songId, songName, false, {speed = speed, pitch = pitch})
				local relOffset = math.max(0, ((curTime or 0) - (tonumber(clip.startTime) or 0)) + (tonumber(clip.offset) or 0))
				if relOffset > 0.05 and ae.seekTo then
					ae.seekTo(relOffset, false)
				end
			end
		end
	elseif clip.kind == 'fader' then
		if clip.winId and clip.slotKey and clip.value ~= nil then
			local win = shared.findWindowById(clip.winId)
			if win then
				shared._tcInternal = true
				shared.setFaderValue(win, clip.slotKey, clip.value, false)
				shared._tcInternal = nil
			end
		end
	elseif clip.kind == 'hoist' then
		local sels = resolveTargetSelections(clip.group)
		if #sels > 0 and clip.value ~= nil then
			fixtureEngine.setAttrOnSelections(sels, 'height', tonumber(clip.value) or 0, 'raw', false)
		end
	elseif clip.kind == 'attr' and clip.attr then
		local sels = resolveTargetSelections(clip.group)
		if #sels > 0 and clip.value ~= nil then
			fixtureEngine.setAttrOnSelections(sels, clip.attr, tonumber(clip.value) or 0, 'raw', false)
		end
	end
end

local function evaluateAt(tlKey, rt, t, isScrub)
	local data = rt.data
	if not data or type(data.tracks) ~= 'table' then return end

	local nextActive = {}
	for _, tr in data.tracks do
		if not tr.muted and type(tr.clips) == 'table' then
			for _, clip in tr.clips do
				local sT = tonumber(clip.startTime) or 0
				local dT = math.max(0.1, tonumber(clip.duration) or 1)
				if t >= sT and t < (sT + dT) then
					local ck = `{tr.id}:{clip.id}`
					nextActive[ck] = {trackId = tr.id, clipId = clip.id, clip = clip}
				end
			end
		end
	end

	for ck, prev in rt.activeClips do
		if not nextActive[ck] then
			deactivateClip(tlKey, prev.trackId, prev.clipId, prev.clip)
		end
	end

	for ck, cur in nextActive do
		if not rt.activeClips[ck] then
			activateClip(tlKey, cur.trackId, cur.clipId, cur.clip, isScrub, t)
		end
	end

	rt.activeClips = nextActive
end

local function syncSongTransport(rt, t)
	local ae = shared.audioEngine
	if not ae then return end
	for _, info in rt.activeClips do
		if info.clip and info.clip.kind == 'song' then
			local relOffset = math.max(0, (t - (tonumber(info.clip.startTime) or 0)) + (tonumber(info.clip.offset) or 0))
			local st = ae.getState and ae.getState()
			if rt.playing then
				if st and st.paused and ae.togglePause then
					ae.togglePause(false)
				end
				if ae.seekTo then
					ae.seekTo(relOffset, false)
				end
			else
				if ae.seekTo then
					ae.seekTo(relOffset, false)
				end
				if st and st.playing and not st.paused and ae.togglePause then
					ae.togglePause(false)
				end
			end
			break
		end
	end
end

local function clearAllClips(tlKey, rt)
	if not rt then return end
	for _, info in rt.activeClips do
		deactivateClip(tlKey, info.trackId, info.clipId, info.clip)
	end
	rt.activeClips = {}
end

function timecode.start(slotKey, timelineData, fromTime, sync)
	if not slotKey or type(timelineData) ~= 'table' then return end
	local prev = timelines[slotKey]
	if prev then
		clearAllClips(slotKey, prev)
	end
	local startT = math.max(0, tonumber(fromTime) or 0)
	local rt = {
		data = timelineData,
		elapsed = startT,
		playing = true,
		loop = timelineData.loop == true,
		activeClips = {},
	}
	timelines[slotKey] = rt
	shared.activeTimecodes[slotKey] = true
	evaluateAt(slotKey, rt, startT, false)
	shared.emit('timecodeStateChanged', slotKey)
	if sync ~= false then
		shared.sendAction('timecode', {key = slotKey, op = 'start', time = startT, data = timelineData})
	end
end

function timecode.pause(slotKey, sync)
	local rt = timelines[slotKey]
	if not rt then return end
	rt.playing = false
	local ae = shared.audioEngine
	if ae then
		for _, info in rt.activeClips do
			if info.clip and info.clip.kind == 'song' then
				local st = ae.getState and ae.getState()
				if st and st.playing and not st.paused and ae.togglePause then
					ae.togglePause(false)
				end
				break
			end
		end
	end
	shared.activeTimecodes[slotKey] = nil
	shared.emit('timecodeStateChanged', slotKey)
	if sync ~= false then
		shared.sendAction('timecode', {key = slotKey, op = 'pause', time = rt.elapsed})
	end
end

function timecode.stop(slotKey, sync)
	local rt = timelines[slotKey]
	if rt then
		clearAllClips(slotKey, rt)
		timelines[slotKey] = nil
	end
	shared.activeTimecodes[slotKey] = nil
	shared.emit('timecodeStateChanged', slotKey)
	if sync ~= false then
		shared.sendAction('timecode', {key = slotKey, op = 'stop'})
	end
end

function timecode.toggle(slotKey, timelineData, sync)
	local rt = timelines[slotKey]
	if rt and rt.playing then
		timecode.stop(slotKey, sync)
	else
		timecode.start(slotKey, timelineData, 0, sync)
	end
end

function timecode.seek(slotKey, timelineData, t, keepPlaying, sync)
	local clamped = math.max(0, tonumber(t) or 0)
	local rt = timelines[slotKey]
	if not rt then
		rt = {
			data = timelineData,
			elapsed = clamped,
			playing = keepPlaying == true,
			loop = timelineData and timelineData.loop == true,
			activeClips = {},
		}
		timelines[slotKey] = rt
	else
		if timelineData then
			rt.data = timelineData
			rt.loop = timelineData.loop == true
		end
		rt.elapsed = clamped
		if keepPlaying ~= nil then
			rt.playing = keepPlaying == true
		end
	end
	shared.activeTimecodes[slotKey] = rt.playing or nil
	evaluateAt(slotKey, rt, clamped, true)
	syncSongTransport(rt, clamped)
	shared.emit('timecodeStateChanged', slotKey)
	if sync ~= false then
		shared.sendAction('timecode', {key = slotKey, op = 'seek', time = clamped, playing = rt.playing, data = timelineData})
	end
end

function timecode.updateTimelineData(slotKey, timelineData)
	local rt = timelines[slotKey]
	if rt and timelineData then
		rt.data = timelineData
		rt.loop = timelineData.loop == true
		evaluateAt(slotKey, rt, rt.elapsed, true)
	end
end

function timecode.getState(slotKey)
	local rt = timelines[slotKey]
	if not rt then
		return {playing = false, elapsed = 0}
	end
	return {playing = rt.playing, elapsed = rt.elapsed}
end

function timecode.isPlaying(slotKey)
	local rt = timelines[slotKey]
	return rt ~= nil and rt.playing == true
end

function timecode.stopAll(sync)
	for k in table.clone(timelines) do
		timecode.stop(k, sync)
	end
end

function timecode.step(dt)
	local masterBpm = (shared.getEffectiveBpm and shared.getEffectiveBpm()) or 120
	for slotKey, rt in table.clone(timelines) do
		if rt.playing and rt.data then
			local totalDur = math.max(1, tonumber(rt.data.duration) or 16)
			local effDt = dt
			if rt.data.bpm == 'master' or rt.data.bpmLink == true then
				effDt = dt * (math.max(10, masterBpm) / (tonumber(rt.data.baseBpm) or 120))
			end
			local nextT = rt.elapsed + effDt
			if nextT >= totalDur then
				if rt.loop then

					clearAllClips(slotKey, rt)
					nextT = nextT % totalDur
				else
					rt.elapsed = totalDur
					timecode.stop(slotKey, false)
					continue
				end
			end
			rt.elapsed = nextT
			evaluateAt(slotKey, rt, nextT, false)
		end
	end
end

return timecode
