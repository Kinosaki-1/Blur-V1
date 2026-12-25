--!native
--[[
  live runtime bridge for procedural visuals & node graphs (--!native) , compiles your
  saved node patch, renders 2D shaders + audio FFT + 3D meshes/point clouds into an
  EditableImage, and projects it smoothly across any number of LED displays at any angle
  using the projection mapper modes (stageUnfold, spatialSlice, cylindrical, perWall, fitEach)
]]

local RunService = game:GetService('RunService')
local UserInputService = game:GetService('UserInputService')
local isLowSpecDevice = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

local tdRuntime = {}

local shared = nil
local common = nil
local fixtureEngine = nil
local TD = nil

local HttpService = game:GetService('HttpService')
local ReplicatedStorage = game:GetService('ReplicatedStorage')
local okEncSvc, EncodingService = pcall(function() return game:GetService('EncodingService') end)
local BAKE_FRAMES = isLowSpecDevice and 36 or 60
local bakedCache = {}
local persistingKeys = {}

local function hashCacheId(gKey, w, h)
	local h1, h2 = 2166136261, 33554467
	for i = 1, #gKey do
		local b = string.byte(gKey, i)
		h1 = bit32.bxor(h1, b)
		h1 = (h1 * 16777619) % 4294967296
		h2 = bit32.bxor(h2, b + (i % 97))
		h2 = (h2 * 2654435761) % 4294967296
	end
	return string.format('tdc_%08x%08x_%dx%d', h1, h2, w, h)
end

local function compressFrameBuffer(buf)
	if not (okEncSvc and EncodingService and EncodingService.CompressBuffer and EncodingService.Base64Encode) then return nil end
	local ok, res = pcall(function()
		local z = EncodingService:CompressBuffer(buf, Enum.CompressionAlgorithm.Zstd)
		return buffer.tostring(EncodingService:Base64Encode(z))
	end)
	return ok and res or nil
end

local function decompressFrameBuffer(b64Str)
	if type(b64Str) ~= 'string' or not (okEncSvc and EncodingService and EncodingService.DecompressBuffer and EncodingService.Base64Decode) then return nil end
	local ok, res = pcall(function()
		local rawZ = EncodingService:Base64Decode(buffer.fromstring(b64Str))
		return EncodingService:DecompressBuffer(rawZ, Enum.CompressionAlgorithm.Zstd)
	end)
	return ok and res or nil
end

local function uploadPersistedCache(gKey, cacheId, entry)
	if persistingKeys[cacheId] or not (shared and shared.remotes and shared.remotes.ShowStore) then return end
	if not entry or not entry.ready or #entry.frames == 0 then return end
	persistingKeys[cacheId] = true
	task.spawn(function()
		local encoded = {}
		for i, buf in ipairs(entry.frames) do
			local s = compressFrameBuffer(buf)
			if not s then persistingKeys[cacheId] = nil; return end
			table.insert(encoded, s)
			if i % 4 == 0 then task.wait() end
		end
		pcall(function()
			shared.remotes.ShowStore:InvokeServer('saveTDCache', {
				id = cacheId,
				w = entry.w,
				h = entry.h,
				frames = encoded,
			})
		end)
		persistingKeys[cacheId] = nil
	end)
end

local function tryFetchPersistedCache(gKey, cacheId, entry, slotKey)
	if entry.ready or entry._fetchingPersist then return end
	entry._fetchingPersist = true
	task.spawn(function()
		local rawFrames = nil
		-- 1. Check optional static TDBakedCache folder shipped inside the place
		local roots = {shared and shared.kitFolder, ReplicatedStorage}
		for _, r in ipairs(roots) do
			local fold = r and (r:FindFirstChild('TDBakedCache') or r:FindFirstChild('BlurTDBakedCache'))
			local item = fold and fold:FindFirstChild(cacheId)
			if item then
				local vals = {}
				for _, ch in ipairs(item:GetChildren()) do
					if ch:IsA('StringValue') then
						vals[tonumber(ch.Name) or (#vals + 1)] = ch.Value
					end
				end
				if #vals > 0 then rawFrames = vals; break end
			end
		end
		-- 2. Check Server memory + DataStore persistent cache
		if not rawFrames and shared and shared.remotes and shared.remotes.ShowStore then
			local ok, res = pcall(function()
				return shared.remotes.ShowStore:InvokeServer('loadTDCache', cacheId)
			end)
			if ok and type(res) == 'table' and res.ok and type(res.frames) == 'table' and #res.frames > 0 then
				rawFrames = res.frames
			end
		end
		if rawFrames and #rawFrames > 0 and not entry.ready then
			local decoded = {}
			for i, b64 in ipairs(rawFrames) do
				local buf = decompressFrameBuffer(b64)
				if not buf then decoded = nil; break end
				table.insert(decoded, buf)
				if i % 6 == 0 then task.wait() end
			end
			if decoded and #decoded > 0 then
				entry.frames = decoded
				entry.ready = true
				local sess = activeSessions[slotKey]
				if sess and sess.bakeTarget == entry then
					sess.bakedReady = true
					sess.bakeIdx = 1
					if workerActor then workerActor:SendMessage('stop', slotKey) end
				end
			end
		end
		entry._fetchingPersist = nil
	end)
end

local function isAudioReactiveGraph(graph)
	if type(graph) ~= 'table' or type(graph.nodes) ~= 'table' then return false end
	for _, nd in ipairs(graph.nodes) do
		local op = tostring(nd.opType or ''):lower()
		if op == 'audioanalysis' or op == 'audioanalyzer' or op == 'audiospectrum' then
			return true
		end
	end
	return false
end

local function makeGraphKey(graph, w, h)
	local ok, js = pcall(function() return HttpService:JSONEncode(graph) end)
	return (ok and js or tostring(graph.name or 'td')) .. '@' .. tostring(w) .. 'x' .. tostring(h)
end

local activeSessions = {}
local renderConn = nil
local accumDt = 0
local TARGET_STEP = 1 / 24

function tdRuntime.getEngine()
	if not TD then
		local tdMod = script.Parent:FindFirstChild('TDEngine')
		if tdMod then TD = require(tdMod) end
	end
	return TD
end

local function findBlurAudioAnalyzer()
	local kit = shared and shared.kitFolder
	local bus = kit and kit:FindFirstChild('BlurAudioBus')
	if not bus then return nil end
	for _, d in ipairs(bus:GetDescendants()) do
		if d:IsA('AudioAnalyzer') then return d end
	end
	return nil
end

local function resolveDisplayPanels(groupName)
	local out = {}
	local rig = shared and (shared.rig or (shared.kitFolder and shared.kitFolder:FindFirstChild('Rig')))
	if not rig then
		local blur = workspace:FindFirstChild('Blur')
		local stg = blur and blur:FindFirstChild('Stages') and blur.Stages:FindFirstChild('Main')
		rig = stg and stg:FindFirstChild('Rig')
	end
	local mainF = rig and rig:FindFirstChild('main')
	local dispF = mainF and mainF:FindFirstChild('display')
	if not dispF then return out end

	local allowSet = nil
	if type(groupName) == 'string' and groupName ~= '' and groupName ~= '__all__' and shared.findSlotByPath then

		local found = shared.findSlotByPath(groupName)
		if not found and shared.showfile and shared.showfile.tabs then
			for _, tab in pairs(shared.showfile.tabs) do
				for _, pg in ipairs(tab.pages or {}) do
					for _, w in ipairs(pg.windows or {}) do
						if w.kind == 'group' and w.slots then
							for _, sl in pairs(w.slots) do
								if sl.name == groupName and sl.selections then
									found = {slot = sl}; break
								end
							end
						end
					end
				end
			end
		end
		if found and found.slot and found.slot.selections and fixtureEngine and fixtureEngine.resolveSelections then
			allowSet = {}
			for _, u in ipairs(fixtureEngine.resolveSelections(found.slot.selections, false)) do
				if u.fixture == 'display' and u.model then allowSet[u.model.Name] = true end
			end
		end
	end

	for _, mdl in ipairs(dispF:GetChildren()) do
		if not allowSet or allowSet[mdl.Name] then
			local useF = mdl:FindFirstChild('use')
			local panel = (useF and useF:FindFirstChild('panel')) or mdl:FindFirstChild('panel', true) or mdl:FindFirstChildWhichIsA('BasePart', true)
			local sg = panel and (panel:FindFirstChild('frame') or panel:FindFirstChildWhichIsA('SurfaceGui'))
			local img = sg and (sg:FindFirstChild('image') or sg:FindFirstChildWhichIsA('ImageLabel'))
			if panel and img then
				table.insert(out, {part = panel, label = img, model = mdl})
			end
		end
	end
	return out
end

function tdRuntime.compileGraph(graph, resOverride)
	local engine = tdRuntime.getEngine()
	if not engine or type(graph) ~= 'table' or type(graph.nodes) ~= 'table' then return nil end

	local rawRes = tonumber(resOverride or graph.resolution) or 160
	if isLowSpecDevice and not resOverride then rawRes = math.min(rawRes, 128) end
	local res = math.clamp(math.floor(rawRes), 32, 512)
	local bpm = (shared and shared.getEffectiveBpm and shared.getEffectiveBpm()) or 120
	local net = engine.newNetwork({name = graph.name or 'TDVisual', width = res, height = res, bpm = bpm})
	local idToOp = {}
	local outDisplayNode, outMeshNode, outPointNode = nil, nil, nil
	local lastTopOp, lastSopOp, lastPopOp = nil, nil, nil

	local KIND_TO_FAM = {
		TD_TOP = 'TOP', TD_CHOP = 'CHOP', TD_SOP = 'SOP', TD_POP = 'POP',
		TD_DAT = 'DAT', TD_MAT = 'MAT', TD_COMP = 'COMP',
	}

	for _, nd in ipairs(graph.nodes) do
		local fam = KIND_TO_FAM[nd.kind]
		if fam then
			local opType = tostring(nd.opType or (nd.params and nd.params.opType) or 'null')
			local op = net:createOp(fam, opType, nd.id, nd.params)
			idToOp[nd.id] = op
			if fam == 'TOP' then lastTopOp = op
			elseif fam == 'SOP' then lastSopOp = op
			elseif fam == 'POP' then lastPopOp = op end
		elseif nd.kind == 'DisplayGroup' then
			outDisplayNode = nd
		elseif nd.kind == 'StageMeshOut' then
			outMeshNode = nd
		elseif nd.kind == 'StagePointOut' then
			outPointNode = nd

		elseif nd.kind == 'AudioAnalyze' or nd.kind == 'AudioTrigger' then
			idToOp[nd.id] = net:createOp('CHOP', 'audioanalysis', nd.id, nd.params)
		elseif nd.kind == 'Shape' or nd.kind == 'GifSource' then
			local op = net:createOp('TOP', 'noise', nd.id, {type = 'fbm', monochrome = false, period = 3.2})
			idToOp[nd.id] = op; lastTopOp = op
		elseif nd.kind == 'Transform' then
			local op = net:createOp('TOP', 'transform', nd.id, nd.params)
			idToOp[nd.id] = op; lastTopOp = op
		elseif nd.kind == 'Level' then
			local op = net:createOp('TOP', 'level', nd.id, nd.params)
			idToOp[nd.id] = op; lastTopOp = op
		elseif nd.kind == 'Composite' then
			local op = net:createOp('TOP', 'composite', nd.id, nd.params)
			idToOp[nd.id] = op; lastTopOp = op
		end
	end

	local portCounter = {}
	local adj = {} -- [fromId] = {[toId] = true} for DAG cycle detection
	local function wouldCreateCycle(fromId, toId)
		if fromId == toId then return true end
		local visited, stack = {}, {toId}
		while #stack > 0 do
			local cur = table.remove(stack)
			if cur == fromId then return true end
			if not visited[cur] then
				visited[cur] = true
				local nxt = adj[cur]
				if nxt then
					for nb in pairs(nxt) do
						if not visited[nb] then table.insert(stack, nb) end
					end
				end
			end
		end
		return false
	end
	for _, lk in ipairs(graph.links or {}) do
		local srcOp = idToOp[lk.from]
		local dstOp = idToOp[lk.to]
		if srcOp and dstOp then
			local allowFeedback = (dstOp.opType == 'feedback' or dstOp.opType == 'delay' or dstOp.opType == 'lag')
			if not allowFeedback and wouldCreateCycle(lk.from, lk.to) then
				warn(`[blur] [TDRuntime]: skipped cyclic wire {tostring(lk.from)} -> {tostring(lk.to)} (use a feedback/delay node for loops)`)
				continue
			end
			adj[lk.from] = adj[lk.from] or {}
			adj[lk.from][lk.to] = true
			if lk.bindParam and srcOp.family == 'CHOP' then
				dstOp:bindPar(lk.bindParam, srcOp, lk.channel or 'chan1', tonumber(lk.scale) or 1, tonumber(lk.offset) or 0)
			elseif srcOp.family == 'CHOP' and dstOp.family ~= 'CHOP' and dstOp.opType ~= 'chopto' then

				local autoMap = {
					circle = {'rx', 0.22, 0.16}, transform = {'rotate', 15, 0}, level = {'brightness', 0.8, 0.8},
					hsvadjust = {'hueoffset', 180, 0}, bloom = {'bloomIntensity', 1.2, 0.4},
					render = {'camDist', -4.5, 13.5},
					noise = {'amp', 1.2, 0.3}, twist = {'strength', 45, 0}, forceradial = {'vortex', 10, 2},
				}
				local ch = lk.channel or ((srcOp.opType == 'audioanalysis') and 'kick' or 'chan1')
				local m = autoMap[dstOp.opType]
				if m then
					dstOp:bindPar(m[1], srcOp, ch, m[2], m[3])
				else
					for pk, pv in pairs(dstOp.params or {}) do
						if type(pv) == 'number' then
							dstOp:bindPar(pk, srcOp, ch, math.max(0.5, math.abs(pv) * 0.5), pv)
							break
						end
					end
				end
			else

				local crossOk = (srcOp.family == dstOp.family)
					or (dstOp.opType == 'render' or dstOp.opType == 'renderpass' or dstOp.opType == 'rendersimple' or dstOp.opType == 'chopto' or dstOp.opType == 'sopto' or dstOp.opType == 'popto' or dstOp.opType == 'topto' or dstOp.opType == 'datto' or dstOp.opType == 'geometry')
				if crossOk then
					local pIdx = tonumber(lk.port)
					if not pIdx then
						portCounter[lk.to] = (portCounter[lk.to] or 0) + 1
						pIdx = portCounter[lk.to]
					end
					dstOp:connectInput(pIdx, srcOp)
				end
			end
		elseif srcOp and outDisplayNode and lk.to == outDisplayNode.id then
			if srcOp.family == 'SOP' or srcOp.family == 'POP' then
				local autoR = net:createOp('TOP', 'render', '__autoRenderDisplay', {style = 'shadedWire'})
				autoR:connectInput(1, srcOp)
				net:setOutput('visual', autoR)
			else
				net:setOutput('visual', srcOp)
			end
		elseif srcOp and outMeshNode and lk.to == outMeshNode.id then

			local autoR = net:createOp('TOP', 'render', '__autoRenderMesh', {style = 'shadedWire'})
			autoR:connectInput(1, srcOp)
			net:setOutput('visual', autoR)
		elseif srcOp and outPointNode and lk.to == outPointNode.id then

			local autoR = net:createOp('TOP', 'render', '__autoRenderPoints', {camDist = 19, pointSize = 3.2})
			autoR:connectInput(1, srcOp)
			net:setOutput('visual', autoR)
		end
	end

	if not net.outputs.visual and lastTopOp then
		net:setOutput('visual', lastTopOp)
	elseif not net.outputs.visual and (lastSopOp or lastPopOp) then
		local autoR = net:createOp('TOP', 'render', '__autoRenderFallback', {style = 'shadedWire'})
		autoR:connectInput(1, lastSopOp or lastPopOp)
		net:setOutput('visual', autoR)
	end

	return {
		network = net,
		resolution = res,
		displayGroup = (outDisplayNode and outDisplayNode.params and outDisplayNode.params.group) or graph.group or '__all__',
		sliceMode = (outDisplayNode and outDisplayNode.params and outDisplayNode.params.sliceMode) or graph.sliceMode or 'stageUnfold',
		filterMode = (outDisplayNode and outDisplayNode.params and outDisplayNode.params.filterMode) or graph.filterMode or 'smooth',
		meshOpts = outMeshNode and outMeshNode.params or nil,
		pointOpts = outPointNode and outPointNode.params or nil,
	}
end

local workerActor = nil
local workerOut = nil
local workerReady = false

local function ensureParallelWorker()
	if workerActor and workerActor.Parent then return workerReady end
	local Players = game:GetService('Players')
	local lp = Players.LocalPlayer
	local ps = lp and lp:FindFirstChild('PlayerScripts')
	local tpl = script.Parent:FindFirstChild('TDParallelWorker')
	local tdMod = script.Parent:FindFirstChild('TDEngine')
	if not ps or not tpl or not tdMod then return false end

	local act = Instance.new('Actor')
	act.Name = 'BlurTDWorkerActor'
	act.Parent = ps

	local ref = Instance.new('ObjectValue')
	ref.Name = 'TDEngineRef'
	ref.Value = tdMod
	ref.Parent = act

	local evt = Instance.new('BindableEvent')
	evt.Name = 'Out'
	evt.Parent = act

	local ls = tpl:Clone()
	ls.Disabled = false
	ls.Parent = act

	evt.Event:Connect(function(slotKey, buf, w, h)
		if slotKey == '__ready__' then
			workerReady = true
			for sk, s in pairs(activeSessions) do
				if s.useParallel and s.graph and s.network and workerActor then
					s.workerBusy = false
					workerActor:SendMessage('compile', sk, s.graph, s.network.ctx.width, s.network.ctx.height)
				end
			end
			return
		end
		local sess = activeSessions[slotKey]
		if sess then
			sess.workerBusy = false
			sess.parallelFrames = (sess.parallelFrames or 0) + 1
			if buf and sess.displayTarget then
				if sess.bakeTarget and not sess.bakedReady then
					local copyBuf = buffer.create(buffer.len(buf))
					buffer.copy(copyBuf, 0, buf)
					table.insert(sess.bakeTarget.frames, copyBuf)
					if #sess.bakeTarget.frames >= BAKE_FRAMES then
						sess.bakedReady = true
						sess.bakeTarget.ready = true
						sess.bakeIdx = 1
						if workerActor then workerActor:SendMessage('stop', slotKey) end
						if sess.graphKey and sess.cacheId then
							uploadPersistedCache(sess.graphKey, sess.cacheId, sess.bakeTarget)
						end
					end
				end
				sess.displayTarget.flush({data = buf, width = w, height = h})
			end
		end
	end)

	workerActor = act
	workerOut = evt
	return false
end

local function ensureLoop()
	if renderConn then return end
	renderConn = RunService.RenderStepped:Connect(function(dt)
		if next(activeSessions) == nil then return end
		accumDt += dt
		if accumDt < TARGET_STEP then return end
		local stepDt = math.min(accumDt, 0.08)
		accumDt = 0

		local bpm = (shared and shared.getEffectiveBpm and shared.getEffectiveBpm()) or 120
		local az = findBlurAudioAnalyzer()
		local levels = shared and shared.audioLevels or nil

		for sk, sess in pairs(activeSessions) do
			if sess.bakedReady and sess.bakeTarget and #sess.bakeTarget.frames > 0 then
				local frames = sess.bakeTarget.frames
				local idx = ((sess.bakeIdx or 0) % #frames) + 1
				sess.bakeIdx = idx
				if sess.displayTarget then
					sess.displayTarget.flush({data = frames[idx], width = sess.bakeTarget.w, height = sess.bakeTarget.h})
				end
			elseif sess.useParallel and ensureParallelWorker() then
				if (not sess.workerBusy or (os.clock() - (sess.workerSentAt or 0)) > 1.0) and workerActor then
					local snap = nil
					if az and typeof(az) == 'Instance' and az:IsA('AudioAnalyzer') then
						local okS, rawS = pcall(function() return az:GetSpectrum() end)
						snap = {rms = az.RmsLevel or 0, peak = az.PeakLevel or 0, spectrum = okS and rawS or nil}
					end
					sess.workerBusy = true
					sess.workerSentAt = os.clock()
					workerActor:SendMessage('step', sk, stepDt, bpm, levels, snap)
				end
			else
				local net = sess.network
				if net then
					net:setBpm(bpm)
					net.blurAudioAnalyzer = az
					net.blurAudioLevels = levels
					local t0 = os.clock()
					local ok, out = pcall(function() return net:step(stepDt) end)
					local elapsed = os.clock() - t0
					if elapsed > 0.012 then accumDt = -math.min(0.06, elapsed * 1.5) end
					if ok and out then
						if out.visual and sess.displayTarget then
							sess.displayTarget.flush(out.visual)
						end
						if out.mesh and sess.meshRenderer then
							sess.meshRenderer.update(out.mesh)
						end
						if out.points and sess.pointRenderer then
							sess.pointRenderer.render(out.points)
						end
					end
				end
			end
		end
	end)
end

function tdRuntime.stop(slotKey, sync)
	local sess = activeSessions[slotKey]
	if sess then
		activeSessions[slotKey] = nil
		if workerActor then workerActor:SendMessage('stop', slotKey) end
		if sess.displayTarget then sess.displayTarget.destroy() end
		if sess.meshRenderer then sess.meshRenderer.destroy() end
		if sess.pointRenderer then sess.pointRenderer.destroy() end
		for _, item in ipairs(sess.boundLabels or {}) do
			if item.modelName and shared and shared.activeGifModels then
				shared.activeGifModels[item.modelName] = nil
			end
			if item.label and item.label.Parent then
				pcall(function()
					item.label.ImageContent = Content.none
					item.label.ImageRectOffset = Vector2.zero
					item.label.ImageRectSize = Vector2.zero
					item.label.ImageTransparency = 1
				end)
			end
		end
	end
	if shared and shared.activeGifSlots then
		shared.activeGifSlots[slotKey] = nil
	end
	if fixtureEngine and fixtureEngine.refreshAll then
		pcall(fixtureEngine.refreshAll)
	end
	if shared and shared.emit then shared.emit('addonsChanged', 'tdvisual') end
	if sync ~= false and shared and shared.sendAddonAction then
		shared.sendAddonAction('tdvisual', {op = 'stop', slotKey = slotKey})
	end
end

function tdRuntime.stopAll()
	local keys = {}
	for k in pairs(activeSessions) do table.insert(keys, k) end
	for _, k in ipairs(keys) do tdRuntime.stop(k, false) end
end

function tdRuntime.isTDGraph(graph)
	if type(graph) ~= 'table' or type(graph.nodes) ~= 'table' then return false end
	if graph.engine == 'td' then return true end
	for _, nd in ipairs(graph.nodes) do
		local k = tostring(nd.kind or '')
		if k:sub(1, 3) == 'TD_' or k == 'StageMeshOut' or k == 'StagePointOut' then
			return true
		end
	end
	return false
end

function tdRuntime.isPlaying(slotKey)
	return activeSessions[slotKey] ~= nil
end

local function resolveStageAnchor(opts)
	opts = opts or {}
	local rig = shared and (shared.rig or (shared.kitFolder and shared.kitFolder:FindFirstChild('Rig')))
	if not rig then
		local blur = workspace:FindFirstChild('Blur')
		local stg = blur and blur:FindFirstChild('Stages') and blur.Stages:FindFirstChild('Main')
		rig = stg and stg:FindFirstChild('Rig')
	end
	local anchor = Vector3.new(0, 16, 0)
	local dispF = rig and rig:FindFirstChild('main') and rig.main:FindFirstChild('display')
	if dispF then
		local sum, cnt = Vector3.zero, 0
		local normal = Vector3.new(0, 0, -1)
		for _, mdl in ipairs(dispF:GetChildren()) do
			local useF = mdl:FindFirstChild('use')
			local panel = (useF and useF:FindFirstChild('panel')) or mdl:FindFirstChild('panel', true)
			if panel and panel:IsA('BasePart') then
				sum += panel.Position
				cnt += 1
				normal = panel.CFrame.LookVector
			end
		end
		if cnt > 0 then
			local wallC = sum / cnt
			anchor = wallC + normal * 18
		end
	elseif shared and shared.kitFolder and shared.kitFolder:FindFirstChild('Displays') then
		local sum, cnt = Vector3.zero, 0
		for _, p in ipairs(shared.kitFolder.Displays:GetChildren()) do
			if p:IsA('BasePart') then sum += p.Position; cnt += 1 end
		end
		if cnt > 0 then anchor = (sum / cnt) + Vector3.new(0, 12, 24) end
	end
	local ox = tonumber(opts.originX) or 0
	local oz = tonumber(opts.originZ) or 0
	local yVal = tonumber(opts.originY) or anchor.Y
	return Vector3.new(anchor.X + ox, yVal, anchor.Z + oz)
end

function tdRuntime.play(slotKey, graph, sync)
	if not slotKey or type(graph) ~= 'table' then return false, 'invalid graph' end

	tdRuntime.stopAll()

	local compiled = tdRuntime.compileGraph(graph)
	if not compiled then return false, 'compile failed' end

	local engine = tdRuntime.getEngine()
	local sess = {
		slotKey = slotKey,
		network = compiled.network,
		graph = graph,
		displayTarget = nil,
		meshRenderer = nil,
		pointRenderer = nil,
		boundLabels = {},
	}

	if compiled.network.outputs.visual then
		local panels = resolveDisplayPanels(compiled.displayGroup)
		local texW, texH = compiled.resolution, compiled.resolution
		local mapOut = nil
		if #panels > 0 then
			local mapper = compiled.network:createOp('COMP', 'projectionmapper', '__wallMap', {
				displays = panels,
				mode = compiled.sliceMode,
			})
			mapOut = mapper:cook(compiled.network.ctx)
			local asp = math.clamp(tonumber(mapOut and mapOut.aspect) or 1, 0.45, 3.0)
			texW = math.clamp(math.floor(compiled.resolution * math.sqrt(asp) + 0.5), 48, 512)
			texH = math.clamp(math.floor(compiled.resolution / math.sqrt(asp) + 0.5), 48, 512)
			compiled.network.ctx.width = texW
			compiled.network.ctx.height = texH
		end
		local dtgt = engine.TOP.createRobloxDisplayTarget(texW, texH)
		if dtgt then
			sess.displayTarget = dtgt
			if mapOut and #(mapOut.slices or {}) > 0 then
				local labelSlices = {}
				if shared then shared.activeGifModels = shared.activeGifModels or {} end
				for _, sl in ipairs(mapOut.slices) do
					local mName = sl.display.model and sl.display.model.Name or nil
					if mName and shared and shared.activeGifModels then
						shared.activeGifModels[mName] = true
					end
					table.insert(labelSlices, {label = sl.display.label, modelName = mName, u0 = sl.u0, v0 = sl.v0, u1 = sl.u1, v1 = sl.v1})
				end
				dtgt.bindToDisplayWall(labelSlices, compiled.filterMode)
				sess.boundLabels = labelSlices
				local okFirst, firstOut = pcall(function() return compiled.network:step(1 / 30) end)
				if okFirst and firstOut and firstOut.visual then
					dtgt.flush(firstOut.visual)
				end
				if fixtureEngine and fixtureEngine.refreshAll then
					pcall(fixtureEngine.refreshAll)
				end
			end
		end
	end

	if compiled.network.outputs.mesh then
		local initialOut = compiled.network:step(1 / 60)
		if initialOut and initialOut.mesh and #initialOut.mesh.positions > 0 then
			local mOpts = compiled.meshOpts or {}
			local stageFolder = workspace:FindFirstChild('Blur_TDStageFX') or Instance.new('Folder')
			stageFolder.Name = 'Blur_TDStageFX'; stageFolder.Parent = workspace
			local originPos = resolveStageAnchor(mOpts)
			sess.meshRenderer = engine.SOP.createLiveMeshRenderer(initialOut.mesh, stageFolder, originPos, mOpts.color)
		end
	end

	if compiled.network.outputs.points then
		local pOpts = compiled.pointOpts or {}
		local stageFolder = workspace:FindFirstChild('Blur_TDStageFX') or Instance.new('Folder')
		stageFolder.Name = 'Blur_TDStageFX'; stageFolder.Parent = workspace
		local originCF = CFrame.new(resolveStageAnchor(pOpts))
		sess.pointRenderer = engine.POP.createPointCloudRenderer(300, originCF, stageFolder)
		local firstOut = compiled.network:step(1 / 30)
		if firstOut and firstOut.points and sess.pointRenderer then
			sess.pointRenderer.render(firstOut.points)
		end
	end

	sess.useParallel = (compiled.network.outputs.visual ~= nil and not compiled.network.outputs.mesh and not compiled.network.outputs.points)
	if sess.useParallel and not isAudioReactiveGraph(graph) then
		local tw, th = compiled.network.ctx.width, compiled.network.ctx.height
		local gKey = makeGraphKey(graph, tw, th)
		local cacheId = hashCacheId(gKey, tw, th)
		local entry = bakedCache[gKey]
		if not entry then
			entry = {frames = {}, w = tw, h = th, ready = false}
			bakedCache[gKey] = entry
		end
		sess.graphKey = gKey
		sess.cacheId = cacheId
		sess.bakeTarget = entry
		sess.bakedReady = entry.ready
		sess.bakeIdx = 1
		if not entry.ready then
			tryFetchPersistedCache(gKey, cacheId, entry, slotKey)
		end
	end
	activeSessions[slotKey] = sess
	if sess.useParallel and not sess.bakedReady then
		ensureParallelWorker()
		if workerActor then
			workerActor:SendMessage('compile', slotKey, graph, compiled.network.ctx.width, compiled.network.ctx.height)
		end
	end
	if shared then
		shared.activeGifSlots = shared.activeGifSlots or {}
		shared.activeGifSlots[slotKey] = true
		shared.emit('addonsChanged', 'tdvisual')
	end
	ensureLoop()

	if sync ~= false and shared and shared.sendAddonAction then
		shared.sendAddonAction('tdvisual', {op = 'play', slotKey = slotKey, graph = graph})
	end
	return true
end

function tdRuntime.createPreviewRunner(graph, previewImageLabel)
	local engine = tdRuntime.getEngine()
	if not engine or not previewImageLabel then
		return {stop = function() end, setParam = function() end, reloadGraph = function() end}
	end
	local dtgt = engine.TOP.createRobloxDisplayTarget(64, 64)
	if not dtgt then
		return {stop = function() end, setParam = function() end, reloadGraph = function() end}
	end
	previewImageLabel.ImageContent = dtgt.content
	previewImageLabel.ImageTransparency = 0

	local compiled = tdRuntime.compileGraph(graph, 64)
	local reloadPending = false
	local reloadTimer = 0
	local latestDraft = graph
	local acc = 0
	local stopped = false

	local conn = RunService.RenderStepped:Connect(function(dt)
		if stopped then return end
		if reloadPending then
			reloadTimer += dt
			if reloadTimer >= 0.12 then
				reloadPending = false
				reloadTimer = 0
				compiled = tdRuntime.compileGraph(latestDraft, 64)
			end
		end
		if not compiled or not compiled.network or not compiled.network.outputs.visual then return end
		acc += dt
		if acc < 0.08 then return end
		local step = math.min(acc, 0.1); acc = 0
		compiled.network:setBpm((shared and shared.getEffectiveBpm and shared.getEffectiveBpm()) or 120)
		compiled.network.blurAudioAnalyzer = findBlurAudioAnalyzer()
		compiled.network.blurAudioLevels = shared and shared.audioLevels or nil
		local ok, out = pcall(function() return compiled.network:step(step) end)
		if ok and out and out.visual then dtgt.flush(out.visual) end
	end)

	return {

		setParam = function(nodeId, key, val)
			if compiled and compiled.network then
				local op = compiled.network:findOp(nodeId)
				if op and op.setPar then
					op:setPar(key, val)
				end
			end
		end,

		reloadGraph = function(newDraft)
			latestDraft = newDraft
			reloadPending = true
			reloadTimer = 0
		end,
		stop = function()
			stopped = true
			if conn then conn:Disconnect(); conn = nil end
			if previewImageLabel and previewImageLabel.Parent then
				pcall(function() previewImageLabel.ImageContent = Content.none end)
			end
			dtgt.destroy()
		end,
	}
end

function tdRuntime.applyRemote(payload)
	if type(payload) ~= 'table' then return end
	if payload.op == 'play' and payload.slotKey and type(payload.graph) == 'table' then
		local existing = activeSessions[payload.slotKey]
		if existing and existing.graphKey then
			local tw = existing.network and existing.network.ctx and existing.network.ctx.width or 0
			local th = existing.network and existing.network.ctx and existing.network.ctx.height or 0
			if existing.graphKey == makeGraphKey(payload.graph, tw, th) then
				return
			end
		end
		tdRuntime.play(payload.slotKey, payload.graph, false)
	elseif payload.op == 'stop' and payload.slotKey then
		tdRuntime.stop(payload.slotKey, false)
	end
end

function tdRuntime.init(sharedMod, commonMod, fixMod)
	shared = sharedMod
	common = commonMod
	fixtureEngine = fixMod
	tdRuntime.getEngine()
end

return tdRuntime
