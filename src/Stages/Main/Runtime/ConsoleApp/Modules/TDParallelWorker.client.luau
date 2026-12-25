--!native
local actor = script:GetActor()
if not actor then return end

local tdRef = actor:WaitForChild('TDEngineRef', 5)
local outEvt = actor:WaitForChild('Out', 5)
if not tdRef or not tdRef.Value or not outEvt then return end

local TD = require(tdRef.Value)
local sessions = {}

local function compileForWorker(graph, texW, texH)
	local net = TD.newNetwork({
		name = graph.name or 'TDVisual',
		width = texW,
		height = texH,
		bpm = 120,
	})
	local opById = {}
	local lastTopOp = nil
	local outDisplayNode = nil
	for _, nd in ipairs(graph.nodes or {}) do
		local kind = nd.kind
		if kind == 'DisplayGroup' then
			outDisplayNode = nd
		elseif kind ~= 'StageMeshOut' and kind ~= 'StagePointOut' then
			local fam = (kind == 'TD_CHOP' and 'CHOP') or (kind == 'TD_TOP' and 'TOP') or (kind == 'TD_SOP' and 'SOP') or (kind == 'TD_POP' and 'POP') or (kind == 'TD_DAT' and 'DAT') or (kind == 'TD_MAT' and 'MAT') or (kind == 'TD_COMP' and 'COMP') or nil
			if fam then
				local op = net:createOp(fam, nd.opType, nd.id, nd.params)
				if op then
					opById[nd.id] = op
					if fam == 'TOP' then lastTopOp = op end
				end
			end
		end
	end
	for _, lk in ipairs(graph.links or {}) do
		local src, dst = opById[lk.from], opById[lk.to]
		if src and dst then
			if lk.bindParam then
				dst:bindPar(lk.bindParam, src, lk.channel or 'chan1', lk.scale or 1, lk.offset or 0)
			else
				dst:connectInput(lk.port or 1, src)
			end
		elseif src and lk.to == (outDisplayNode and outDisplayNode.id) then
			net:setOutput('visual', src)
		end
	end
	if not net.outputs.visual and lastTopOp then
		net:setOutput('visual', lastTopOp)
	end
	return net
end

actor:BindToMessage('compile', function(slotKey, graph, texW, texH)
	sessions[slotKey] = compileForWorker(graph, texW, texH)
end)

actor:BindToMessage('stop', function(slotKey)
	sessions[slotKey] = nil
end)

actor:BindToMessageParallel('step', function(slotKey, stepDt, bpm, levels, snap)
	local net = sessions[slotKey]
	local buf, w, h = nil, nil, nil
	if net then
		net:setBpm(bpm or 120)
		net.blurAudioLevels = levels
		net.blurAudioSnapshot = snap
		local ok, out = pcall(function() return net:step(stepDt) end)
		if ok and out and out.visual and out.visual.data then
			buf = out.visual.data
			w = out.visual.width
			h = out.visual.height
		end
	end
	task.synchronize()
	outEvt:Fire(slotKey, buf, w, h)
end)

outEvt:Fire('__ready__')
