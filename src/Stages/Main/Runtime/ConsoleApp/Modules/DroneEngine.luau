--[[
  controls your numbered drone swarm in Rig.drones (1, 2, 3...) , computes smooth 3D
  formation morphing on the client with BulkMoveTo so there is zero server jitter,
  supports grouping drones independently, Launch/Hold/Morph/RTH controls, and Sweep color link
]]
local runService = game:GetService('RunService')

local drones = {}

local shared = nil
local common = nil

local state = {
	status = 'idle',
	formation = 'sphere',
	pyroEnabled = false,
	colorMode = 'sweep',
	manualColor = {100, 200, 255},
	count = 64,
}

local droneRecords = {}
local morphStart = 0
local morphDur = 3.0
local cachedPositions = nil

local function getDroneRoot()
	local rig = shared and (shared.rig or (shared.kitFolder and shared.kitFolder:FindFirstChild('Rig')))
	local rd = rig and rig:FindFirstChild('drones')
	if rd then return rd end
	return workspace:FindFirstChild('Drone system')
end

local function loadLegacyPositions()
	if cachedPositions then return cachedPositions end
	local root = getDroneRoot()
	if not root then return nil end
	local posMod = root:FindFirstChild('Positions', true)
	if posMod and posMod:IsA('ModuleScript') then
		local ok, tbl = pcall(require, posMod)
		if ok and type(tbl) == 'table' then
			cachedPositions = tbl
			return tbl
		end
	end
	return nil
end

local function scanRigDrones()
	local root = getDroneRoot()
	if not root then return end
	local found = {}
	for _, ch in ipairs(root:GetChildren()) do
		if ch:IsA('Model') or ch:IsA('BasePart') then
			table.insert(found, ch)
		end
	end
	table.sort(found, function(a, b)
		local na, nb = tonumber(a.Name), tonumber(b.Name)
		if na and nb and na ~= nb then return na < nb end
		return a.Name < b.Name
	end)

	if #droneRecords == #found and #found > 0 then
		local same = true
		for i, ch in ipairs(found) do
			if droneRecords[i].inst ~= ch then same = false; break end
		end
		if same then return end
	end

	table.clear(droneRecords)
	for _, ch in ipairs(found) do
		local isM = ch:IsA('Model')
		local pos = isM and ch:GetPivot().Position or ch.Position
		local lightPart = ch:FindFirstChild('Light', true)
		if not (lightPart and lightPart:IsA('BasePart')) then
			lightPart = isM and (ch.PrimaryPart or ch:FindFirstChildWhichIsA('BasePart', true)) or ch
		end
		local ptLight = ch:FindFirstChildWhichIsA('PointLight', true)
		if isM then
			for _, d in ipairs(ch:GetDescendants()) do
				if d:IsA('BasePart') then d.Anchored = true; d.CanCollide = false end
			end
		else
			ch.Anchored = true; ch.CanCollide = false
		end
		local pe = lightPart and (lightPart:FindFirstChild('DroneSpark') or Instance.new('ParticleEmitter'))
		if pe and pe.Parent ~= lightPart then
			pe.Name = 'DroneSpark'
			pe.Rate = 28
			pe.Speed = NumberRange.new(3, 8)
			pe.Lifetime = NumberRange.new(0.4, 0.9)
			pe.Size = NumberSequence.new({NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 0)})
			pe.Color = ColorSequence.new(Color3.fromRGB(255, 225, 120), Color3.fromRGB(255, 120, 40))
			pe.Acceleration = Vector3.new(0, -18, 0)
			pe.Enabled = false
			pe.Parent = lightPart
		end
		table.insert(droneRecords, {
			inst = ch,
			isModel = isM,
			homePos = pos,
			curPos = pos,
			startPos = pos,
			targetPos = pos,
			lightPart = lightPart,
			pointLight = ptLight,
			pyro = pe,
		})
	end
	state.count = #droneRecords
end

local function getSwarmCenter()
	if #droneRecords == 0 then return Vector3.new(76, 95, -265) end
	local sum = Vector3.zero
	for _, rec in ipairs(droneRecords) do sum += rec.homePos end
	return (sum / #droneRecords) + Vector3.new(0, 28, 0)
end

function drones.getFormationNames()
	local names = {'sphere', 'helix', 'ring', 'wave', 'pyramid'}
	local legacy = loadLegacyPositions()
	if legacy then
		local extra = {}
		for k in pairs(legacy) do table.insert(extra, k) end
		table.sort(extra)
		for _, k in ipairs(extra) do table.insert(names, k) end
	end
	return names
end

local function buildFormationOffsets(shapeName, count)
	local legacy = loadLegacyPositions()
	if legacy and type(legacy[shapeName]) == 'table' and #legacy[shapeName] > 0 then
		local src = legacy[shapeName]
		local out = table.create(count)
		for i = 1, count do

			local srcIdx = math.clamp(math.floor(((i - 1) / math.max(1, count)) * #src) + 1, 1, #src)
			local item = src[srcIdx]
			out[i] = (type(item) == 'table' and typeof(item.Position) == 'Vector3') and item.Position or Vector3.zero
		end
		return out
	end

	local out = table.create(count)
	local low = tostring(shapeName or 'sphere'):lower()
	for i = 1, count do
		local t = (count > 1) and ((i - 1) / (count - 1)) or 0
		if low == 'helix' then
			local a = t * math.pi * 6
			out[i] = Vector3.new(math.cos(a) * 22, (t - 0.5) * 36, math.sin(a) * 22)
		elseif low == 'ring' then
			local a = ((i - 1) / math.max(1, count)) * math.pi * 2
			out[i] = Vector3.new(math.cos(a) * 28, math.sin(a * 3) * 3.5, math.sin(a) * 28)
		elseif low == 'wave' then
			local cols = math.max(1, math.ceil(math.sqrt(count)))
			local r = math.floor((i - 1) / cols)
			local c = (i - 1) % cols
			out[i] = Vector3.new((c - (cols - 1) * 0.5) * 9, math.sin((c / cols) * math.pi * 2) * 8, (r - (cols - 1) * 0.5) * 9)
		elseif low == 'pyramid' then
			local layer = math.floor(math.sqrt(i))
			local a = (i * 2.39996)
			local rad = (layer + 1) * 5.5
			out[i] = Vector3.new(math.cos(a) * rad, 22 - layer * 5, math.sin(a) * rad)
		else

			local phi = math.acos(1 - 2 * (i - 0.5) / math.max(1, count))
			local theta = math.pi * (1 + math.sqrt(5)) * i
			out[i] = Vector3.new(math.sin(phi) * math.cos(theta), math.cos(phi), math.sin(phi) * math.sin(theta)) * 22
		end
	end
	return out
end

local function getTargetDroneRecords(explicitNames)
	scanRigDrones()
	if type(explicitNames) == 'table' and #explicitNames > 0 then
		local wanted = {}
		for _, n in ipairs(explicitNames) do wanted[tostring(n)] = true end
		local out = {}
		for _, rec in ipairs(droneRecords) do
			if wanted[rec.inst.Name] then table.insert(out, rec) end
		end
		if #out > 0 then return out end
	end

	if shared and shared.selections and #shared.selections > 0 then
		local wanted = {}
		local anyDroneSel = false
		for _, sel in ipairs(shared.selections) do
			if type(sel) == 'table' and tostring(sel.fixture or ''):lower() == 'drones' then
				anyDroneSel = true
				if sel.all or type(sel.indices) ~= 'table' then
					return droneRecords
				end
				for _, idx in ipairs(sel.indices) do
					local rec = droneRecords[tonumber(idx)]
					if rec then wanted[rec.inst.Name] = true end
					wanted[tostring(idx)] = true
				end
			end
		end
		if anyDroneSel then
			local out = {}
			for _, rec in ipairs(droneRecords) do
				if wanted[rec.inst.Name] then table.insert(out, rec) end
			end
			if #out > 0 then return out end
		end
	end
	return droneRecords
end

local function extractRecNames(recs)
	local names = {}
	for _, r in ipairs(recs) do table.insert(names, r.inst.Name) end
	return names
end

function drones.launchGrid(sync, targetNames)
	local targets = getTargetDroneRecords(targetNames)
	if #targets == 0 then return end
	local now = os.clock()
	for i, rec in ipairs(targets) do
		rec.startPos = rec.curPos
		rec.targetPos = rec.homePos + Vector3.new(0, 26, 0)
		rec.morphStart = now + ((i - 1) / math.max(1, #targets)) * 0.35
		rec.morphDur = 2.4
		rec.active = true
	end
	state.status = 'launched'
	if sync ~= false and shared then shared.sendAddonAction('drones', {op = 'launch', targets = extractRecNames(targets)}) end
	if shared then shared.emit('droneStateChanged', state) end
end

function drones.morphTo(shapeName, dur, sync, targetNames)
	local targets = getTargetDroneRecords(targetNames)
	if #targets == 0 then return end
	state.formation = shapeName or 'sphere'
	local sum = Vector3.zero
	for _, rec in ipairs(targets) do sum += rec.homePos end
	local center = (sum / #targets) + Vector3.new(0, 28, 0)
	local offs = buildFormationOffsets(state.formation, #targets)
	local now = os.clock()
	local d = math.clamp(tonumber(dur) or 3.0, 0.4, 15)
	for i, rec in ipairs(targets) do
		rec.startPos = rec.curPos
		rec.targetPos = center + (offs[i] or Vector3.zero)
		rec.morphStart = now + ((i - 1) / math.max(1, #targets)) * 0.4
		rec.morphDur = d
		rec.active = true
	end
	state.status = 'morphing'
	if sync ~= false and shared then shared.sendAddonAction('drones', {op = 'morph', shape = state.formation, dur = d, targets = extractRecNames(targets)}) end
	if shared then shared.emit('droneStateChanged', state) end
end

function drones.returnHome(sync, targetNames)
	local targets = getTargetDroneRecords(targetNames)
	if #targets == 0 then return end
	local now = os.clock()
	for i, rec in ipairs(targets) do
		rec.startPos = rec.curPos
		rec.targetPos = rec.homePos
		rec.morphStart = now + ((i - 1) / math.max(1, #targets)) * 0.35
		rec.morphDur = 3.0
		rec.active = true
	end
	state.status = 'rth'
	if sync ~= false and shared then shared.sendAddonAction('drones', {op = 'rth', targets = extractRecNames(targets)}) end
	if shared then shared.emit('droneStateChanged', state) end
end

function drones.emergencyCut(sync, targetNames)
	local targets = getTargetDroneRecords(targetNames)
	if #targets == #droneRecords then
		state.status = 'idle'
		state.pyroEnabled = false
	end
	for _, rec in ipairs(targets) do
		rec.active = false
		rec.curPos = rec.homePos
		rec.startPos = rec.homePos
		rec.targetPos = rec.homePos
		if rec.inst and rec.inst.Parent then
			if rec.isModel then rec.inst:PivotTo(CFrame.new(rec.homePos)) else rec.inst.CFrame = CFrame.new(rec.homePos) end
		end
		if rec.pyro and rec.pyro.Parent then rec.pyro.Enabled = false end
	end
	if sync ~= false and shared then shared.sendAddonAction('drones', {op = 'cut', targets = extractRecNames(targets)}) end
	if shared then shared.emit('droneStateChanged', state) end
end

function drones.setPyro(on, sync, targetNames)
	local targets = getTargetDroneRecords(targetNames)
	state.pyroEnabled = on == true
	for i, rec in ipairs(targets) do
		if rec.pyro and rec.pyro.Parent then
			rec.pyro.Enabled = state.pyroEnabled and (i % 2 == 1)
		end
	end
	if sync ~= false and shared then shared.sendAddonAction('drones', {op = 'pyro', value = state.pyroEnabled, targets = extractRecNames(targets)}) end
	if shared then shared.emit('droneStateChanged', state) end
end

function drones.applyRemote(payload)
	if type(payload) ~= 'table' then return end
	if payload.op == 'launch' then drones.launchGrid(false, payload.targets)
	elseif payload.op == 'morph' then drones.morphTo(payload.shape, payload.dur, false, payload.targets)
	elseif payload.op == 'rth' then drones.returnHome(false, payload.targets)
	elseif payload.op == 'cut' then drones.emergencyCut(false, payload.targets)
	elseif payload.op == 'pyro' then drones.setPyro(payload.value, false, payload.targets) end
end

function drones.getState()
	return state
end

function drones.init(sharedMod, commonMod)
	shared = sharedMod
	common = commonMod
	task.defer(scanRigDrones)
	runService.RenderStepped:Connect(function()
		if #droneRecords == 0 then return end
		local now = os.clock()
		local n = #droneRecords

		local cL = (shared and shared.sweepColors and shared.sweepColors.L) or {95, 185, 255}
		local cH = (shared and shared.sweepColors and shared.sweepColors.H) or {255, 120, 210}
		local colL = Color3.fromRGB(cL[1], cL[2], cL[3])
		local colH = Color3.fromRGB(cH[1], cH[2], cH[3])

		for i, rec in ipairs(droneRecords) do
			if rec.active and rec.inst and rec.inst.Parent then
				local a = math.clamp((now - (rec.morphStart or now)) / math.max(0.2, rec.morphDur or 3.0), 0, 1)
				local s = a * a * (3 - 2 * a)
				local p = rec.startPos:Lerp(rec.targetPos, s)
				local vel = p - rec.curPos
				rec.curPos = p

				local tiltX = math.clamp(vel.Z * 0.45, -0.35, 0.35)
				local tiltZ = math.clamp(-vel.X * 0.45, -0.35, 0.35)
				local cf = CFrame.new(p) * CFrame.Angles(tiltX, 0, tiltZ)
				if rec.isModel then
					rec.inst:PivotTo(cf)
				else
					rec.inst.CFrame = cf
				end

				local wave = 0.5 + 0.5 * math.sin(now * 2.2 + (i / math.max(1, n)) * math.pi * 2)
				local c = colL:Lerp(colH, wave)
				if rec.lightPart and rec.lightPart.Parent then rec.lightPart.Color = c end
				if rec.pointLight and rec.pointLight.Parent then rec.pointLight.Color = c end
			end
		end
	end)
end

return drones
