--[[
  timed ADSR step sequences (wait -> attack -> dwell -> decay -> revert) , great for
  one-shot blinder hits, strobes, timed chases, and Move in Black (MIB) dark pre-moves
  so fixtures position themselves cleanly while dimmed out
]]
local runService = game:GetService('RunService')

local stepEngine = {}

local shared = nil
local common = nil
local fixtureEngine = nil

local activeRuns = {}

function stepEngine.init(sharedMod, commonMod, fixMod)
	shared = sharedMod
	common = commonMod
	fixtureEngine = fixMod

	runService.RenderStepped:Connect(function(dt)
		stepEngine.update(dt)
	end)
end

function stepEngine.getCumulativeTimes(entries)
	local times = {}
	local acc = 0
	for i, e in (entries or {}) do
		local waitSec = math.max(0, shared.resolveNumber(e.wait, 0) or 0)
		acc += waitSec
		times[i] = {cumulative = acc, delta = waitSec}
	end
	return times
end

local function clearRunChannels(run)
	if not run or not run.touched then return end
	for u, attrMap in run.touched do
		for attr in attrMap do
			local stillOwned = false
			for _, other in activeRuns do
				if other ~= run and other.touched and other.touched[u] and other.touched[u][attr] then
					stillOwned = true
					break
				end
			end
			if not stillOwned then
				fixtureEngine.writeStepChannel(u, attr, nil)
			end
		end
	end
end

function stepEngine.isRunning(key)
	for _, run in activeRuns do
		if run.key == key then
			return true
		end
	end
	return false
end

function stepEngine.trigger(key, stepData, sync)
	if not stepData or not stepData.entries or #stepData.entries == 0 then return end

	for rIdx = #activeRuns, 1, -1 do
		local prev = activeRuns[rIdx]
		if prev.key == key then
			table.remove(activeRuns, rIdx)
			clearRunChannels(prev)
		end
	end

	local fallbackSels = stepData.selections or common.deepCopy(shared.selections)
	local run = {
		key = key,
		bpm = stepData.bpm,
		mibEnabled = stepData.mibEnabled == true,
		mibPreMoved = {},
		entries = common.deepCopy(stepData.entries),
		fallback = fallbackSels,
		nextIdx = 1,
		waitTimer = 0,
		envelopes = {},
		touched = {},
	}
	table.insert(activeRuns, run)
	shared.activeSteps[key] = true
	shared.emit('stepStateChanged', key, true)

	if sync ~= false then
		local syncData = stepData
		if not syncData.selections and #fallbackSels > 0 then
			syncData = table.clone(stepData)
			syncData.selections = fallbackSels
		end
		shared.sendAction('step', {key = key, data = syncData})
		shared.emit('recordEvent', {kind = 'step', key = key, data = common.deepCopy(syncData), active = true})
	end
end

function stepEngine.stop(key, sync)
	local removedAny = false
	for rIdx = #activeRuns, 1, -1 do
		local run = activeRuns[rIdx]
		if run.key == key then
			table.remove(activeRuns, rIdx)
			clearRunChannels(run)
			removedAny = true
		end
	end
	if removedAny or shared.activeSteps[key] then
		shared.activeSteps[key] = nil
		shared.emit('stepStateChanged', key, false)
	end
	if sync ~= false then
		shared.sendAction('step', {key = key, op = 'stop'})
		shared.emit('recordEvent', {kind = 'step', key = key, active = false})
	end
end

function stepEngine.stopAll()
	local old = table.clone(activeRuns)
	table.clear(activeRuns)
	for _, run in old do
		clearRunChannels(run)
		shared.activeSteps[run.key] = nil
		shared.emit('stepStateChanged', run.key, false)
	end
end

local function findEffectSlotByName(targetName, preferredTab)
	if not targetName or not shared or not shared.showfile or not shared.showfile.tabs then return nil, nil end
	local needle = tostring(targetName):lower()
	local bestKey, bestSlot = nil, nil
	local function scanTab(tab)
		for _, pg in pairs(tab.pages or {}) do
			for _, win in pairs(pg.windows or {}) do
				if win.kind == 'effect' and win.slots then
					for sk, slot in pairs(win.slots) do
						if type(slot) == 'table' and tostring(slot.name or ''):lower() == needle then
							return `{win.id}:{sk}`, slot
						end
					end
				end
			end
		end
		return nil, nil
	end
	if preferredTab and shared.showfile.tabs[preferredTab] then
		bestKey, bestSlot = scanTab(shared.showfile.tabs[preferredTab])
		if bestKey then return bestKey, bestSlot end
	end
	for _, tab in pairs(shared.showfile.tabs) do
		bestKey, bestSlot = scanTab(tab)
		if bestKey then return bestKey, bestSlot end
	end
	return nil, nil
end

local function launchEntry(run, entry)
	if type(entry.effect) == 'table' and entry.effect[1] and shared.effectEngine then
		local effName = tostring(entry.effect[1])
		local op = tostring(entry.effect[2] or 'on'):lower()
		local fullKey, slot = findEffectSlotByName(effName, entry.preferredTab)
		if fullKey and slot then
			if op == 'off' then
				shared.effectEngine.stopHold(fullKey, true)
			else
				shared.effectEngine.startHold(fullKey, slot, true)
			end
		end
	end

	local attr = entry.attribute
	if not attr then return end

	local sels = shared.resolveGroupSelections(entry.group)
	if #sels == 0 then
		sels = (run.fallback and #run.fallback > 0) and run.fallback or shared.selections
	end
	local units = fixtureEngine.resolveSelectionsForAttr(sels, attr, false)
	if #units == 0 then return end

	local fromV = entry.rangeFrom ~= nil and shared.resolveNumber(entry.rangeFrom, nil) or nil
	local toV = shared.resolveNumber(entry.rangeTo, 100) or 100
	local attack = math.max(0, shared.resolveNumber(entry.attack, 0) or 0)
	local dwell = math.max(0, shared.resolveNumber(entry.dwell, 0) or 0)
	local decay = math.max(0, shared.resolveNumber(entry.decay, 0) or 0)

	local startVals = {}
	for _, u in units do
		startVals[u] = fromV ~= nil and fromV or fixtureEngine.getEffectiveValue(u, attr)
		run.touched[u] = run.touched[u] or {}
		run.touched[u][attr] = true
	end

	for eIdx = #run.envelopes, 1, -1 do
		local prevEnv = run.envelopes[eIdx]
		if prevEnv.held and prevEnv.attr == attr then
			table.remove(run.envelopes, eIdx)
		end
	end

	table.insert(run.envelopes, {
		units = units,
		attr = attr,
		startVals = startVals,
		fromV = fromV,
		toV = toV,
		attack = attack,
		dwell = dwell,
		decay = decay,
		elapsed = 0,
		held = false,
		entry = entry,
	})
end

function stepEngine.update(dt)
	if #activeRuns == 0 then return end

	local masterBpm = (shared.getEffectiveBpm and shared.getEffectiveBpm()) or 60
	for rIdx = #activeRuns, 1, -1 do
		local run = activeRuns[rIdx]
		local stepDt = dt
		if run.bpm == nil or run.bpm == 'master' then
			stepDt = dt * (math.max(10, masterBpm) / 60)
		elseif type(run.bpm) == 'string' and shared.isSlotPath and shared.isSlotPath(run.bpm) then
			local resolvedBpm = shared.resolveNumber(run.bpm, masterBpm) or 0
			stepDt = dt * (math.max(0, resolvedBpm) / 60)
		elseif tonumber(run.bpm) and tonumber(run.bpm) > 0 then
			stepDt = dt * (tonumber(run.bpm) / 60)
		end

		local NON_DIM_MIB = {pan = true, tilt = true, red = true, green = true, blue = true, gobo = true, zoom = true, iris = true}
		if run.mibEnabled and run.nextIdx <= #run.entries and not run.mibPreMoved[run.nextIdx] then
			local nextEntry = run.entries[run.nextIdx]
			local nAttr = nextEntry and nextEntry.attribute
			if nAttr and NON_DIM_MIB[nAttr] then
				local sels = (nextEntry.group and shared.resolveGroupSelections(nextEntry.group)) or run.fallback
				if sels and #sels > 0 then
					local targetVal = shared.resolveNumber(nextEntry.rangeTo, 0) or 0
					local resolved = fixtureEngine.resolveSelectionsForAttr(sels, nAttr, false)
					local anyDark = false
					for _, u in resolved do
						local effDim = fixtureEngine.getEffectiveValue(u, 'dim') or 0
						if effDim <= 1 and not (u.progOverride and u.progOverride[nAttr]) then
							fixtureEngine.writeStepChannel(u, nAttr, targetVal)
							run.touched[u] = run.touched[u] or {}
							run.touched[u][nAttr] = true
							anyDark = true
						end
					end
					if anyDark then
						run.mibPreMoved[run.nextIdx] = true
					end
				end
			end
		end

		if run.nextIdx <= #run.entries then
			run.waitTimer += stepDt
		end
		while run.nextIdx <= #run.entries do
			local entry = run.entries[run.nextIdx]
			local waitSec = math.max(0, shared.resolveNumber(entry.wait, 0) or 0)
			if run.waitTimer >= waitSec then
				run.waitTimer -= waitSec
				launchEntry(run, entry)
				run.nextIdx += 1
			else
				break
			end
		end

		local hasMoreEntries = run.nextIdx <= #run.entries

		for eIdx = #run.envelopes, 1, -1 do
			local env = run.envelopes[eIdx]
			env.elapsed += stepDt

			local attack = math.max(0, shared.resolveNumber(env.entry.attack, env.attack) or 0)
			local dwell = math.max(0, shared.resolveNumber(env.entry.dwell, env.dwell) or 0)
			local decay = math.max(0, shared.resolveNumber(env.entry.decay, env.decay) or 0)
			local total = attack + dwell + decay

			if total <= 0.001 then

				for _, u in env.units do
					fixtureEngine.writeStepChannel(u, env.attr, env.toV)
				end
				if hasMoreEntries then
					env.held = true
				elseif env.elapsed >= 0.25 then
					table.remove(run.envelopes, eIdx)
				end
			elseif env.elapsed < attack then
				local alpha = env.elapsed / math.max(attack, 0.001)
				local smooth = (1 - math.cos(alpha * math.pi)) * 0.5
				for _, u in env.units do
					local sv = env.startVals[u] or 0
					fixtureEngine.writeStepChannel(u, env.attr, sv + (env.toV - sv) * smooth)
				end
			elseif env.elapsed < attack + dwell then
				for _, u in env.units do
					fixtureEngine.writeStepChannel(u, env.attr, env.toV)
				end
			elseif env.elapsed < total then
				local dAlpha = (env.elapsed - attack - dwell) / math.max(decay, 0.001)
				local smooth = (1 - math.cos(dAlpha * math.pi)) * 0.5
				for _, u in env.units do
					local targetEnd = env.fromV ~= nil and env.fromV or (u.base[env.attr] or 0)
					fixtureEngine.writeStepChannel(u, env.attr, env.toV + (targetEnd - env.toV) * smooth)
				end
			else
				if decay > 0 then
					for _, u in env.units do
						fixtureEngine.writeStepChannel(u, env.attr, nil)
					end
					table.remove(run.envelopes, eIdx)
				else

					for _, u in env.units do
						fixtureEngine.writeStepChannel(u, env.attr, env.toV)
					end
					if hasMoreEntries then
						env.held = true
					else
						table.remove(run.envelopes, eIdx)
					end
				end
			end
		end

		local anyActiveTimed = false
		for _, env in run.envelopes do
			if not env.held then
				anyActiveTimed = true
				break
			end
		end

		if not hasMoreEntries and not anyActiveTimed then
			local key = run.key
			table.remove(activeRuns, rIdx)
			clearRunChannels(run)
			local stillRunning = false
			for _, other in activeRuns do
				if other.key == key then stillRunning = true break end
			end
			if not stillRunning then
				shared.activeSteps[key] = nil
				shared.emit('stepStateChanged', key, false)
			end
		end
	end
end

return stepEngine
