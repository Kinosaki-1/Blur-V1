--!native
--[[
  dependency-driven cook graph engine for visual node networks , walks connected nodes
  in order, caches frame outputs, and catches/rate-limits cook errors cleanly
]]

local TDColors = require(script.Parent.TDColors)

local TDCore = {}
TDCore.__index = TDCore

local Registry = {TOP = {}, CHOP = {}, SOP = {}, POP = {}, DAT = {}, MAT = {}, COMP = {}}

function TDCore.registerOperator(family, opType, def)
	Registry[family] = Registry[family] or {}
	Registry[family][opType] = def
end

function TDCore.getOperatorDef(family, opType)
	return Registry[family] and Registry[family][opType]
end

function TDCore.listRegisteredOperators()
	local out = {}
	for fam, map in pairs(Registry) do
		local list = {}
		for k in pairs(map) do table.insert(list, k) end
		table.sort(list)
		out[fam] = list
	end
	return out
end

local OpMT = {}
OpMT.__index = OpMT

function OpMT:par(key, default)
	local bind = self.paramBindings[key]
	if bind and bind.chop then
		local chopOut = bind.chop:cook(self.network.ctx)
		if chopOut and chopOut.channels then
			local ch = chopOut.channels[bind.channel]
			local v = (type(ch) == 'table') and (ch[1] or 0) or (tonumber(ch) or 0)
			return v * (bind.scale or 1) + (bind.offset or 0)
		end
	end
	local exprFn = self.paramExprs[key]
	if exprFn then
		local ok, val = pcall(exprFn, self, self.network.ctx)
		if ok and val ~= nil then return val end
	end
	local v = self.params[key]
	if v == nil then return default end
	return v
end

function OpMT:setPar(key, val) self.params[key] = val; self:markDirty() end
function OpMT:bindPar(key, chopOp, channelName, scale, offset)
	self.paramBindings[key] = {chop = chopOp, channel = channelName, scale = scale or 1, offset = offset or 0}
	self:markDirty()
end
function OpMT:unbindPar(key) self.paramBindings[key] = nil; self:markDirty() end
function OpMT:bindExpr(key, fn) self.paramExprs[key] = fn; self:markDirty() end
function OpMT:connectInput(index, sourceOp) self.inputs[index] = sourceOp; self:markDirty() end
function OpMT:getInput(index)
	local src = self.inputs[index]
	if not src then return nil end
	return src:cook(self.network.ctx)
end
function OpMT:markDirty() self.cookFrame = -1 end

function OpMT:cook(ctx)
	if self.lock and self.lastOutput ~= nil then return self.lastOutput end
	if self.cookFrame == ctx.frame and self.lastOutput ~= nil then return self.lastOutput end
	if self.bypass and self.inputs[1] then
		local passthrough = self.inputs[1]:cook(ctx)
		self.lastOutput = passthrough
		self.cookFrame = ctx.frame
		return passthrough
	end
	if self._cooking then return self.lastOutput end
	self._cooking = true
	local t0 = os.clock()
	local def = Registry[self.family] and Registry[self.family][self.opType]
	local result = self.lastOutput
	if def and def.cook then
		local ok, out = pcall(def.cook, self, ctx)
		if ok then
			result = out
			self._warnedErr = false
		elseif not self._warnedErr then
			self._warnedErr = true
			warn(`[TD:{self.family}:{self.opType} '{self.name}'] cook error: {tostring(out)}`)
		end
	end
	self.cookTimeMs = (os.clock() - t0) * 1000
	self.lastOutput = result
	self.cookFrame = ctx.frame
	self._cooking = false
	return result
end

function TDCore.newNetwork(opts)
	local o = opts or {}
	local net = setmetatable({
		name = o.name or 'project1',
		nodes = {},
		nodeOrder = {},
		nextId = 1,
		outputs = {},
		ctx = {
			frame = 0, dt = 1 / 60, time = 0, bpm = o.bpm or 120,
			beat = 0, beatFrac = 0, bar = 0,
			width = o.width or 96, height = o.height or 96,
			network = nil,
		},
	}, TDCore)
	net.ctx.network = net
	return net
end

function TDCore:createOp(family, opType, name, params)
	local def = Registry[family] and Registry[family][opType]
	local id = `op_{self.nextId}`
	self.nextId += 1
	local merged = {}
	if def and def.defaults then for k, v in pairs(def.defaults) do merged[k] = v end end
	if params then for k, v in pairs(params) do merged[k] = v end end
	local op = setmetatable({
		id = id, name = name or `{opType}{self.nextId - 1}`,
		family = family, opType = opType, network = self,
		inputs = {}, params = merged, paramBindings = {}, paramExprs = {},
		bypass = false, lock = false, isFeedback = (def and def.isFeedback == true) or false,
		cookFrame = -1, cookTimeMs = 0, lastOutput = nil, state = {},
		uiPos = {x = 0, y = 0}, colorTag = TDColors.FamilyRGB[family], _cooking = false,
	}, OpMT)
	self.nodes[id] = op
	table.insert(self.nodeOrder, id)
	return op
end

function TDCore:findOp(nameOrId)
	if self.nodes[nameOrId] then return self.nodes[nameOrId] end
	for _, id in ipairs(self.nodeOrder) do
		local op = self.nodes[id]
		if op and op.name == nameOrId then return op end
	end
	return nil
end

function TDCore:removeOp(opOrId)
	local targetId = (type(opOrId) == 'table') and opOrId.id or opOrId
	local target = self.nodes[targetId]
	if not target then return end
	self.nodes[targetId] = nil
	for i, id in ipairs(self.nodeOrder) do
		if id == targetId then table.remove(self.nodeOrder, i); break end
	end
	for _, node in pairs(self.nodes) do
		for idx, inp in pairs(node.inputs) do if inp == target then node.inputs[idx] = nil end end
		for pk, b in pairs(node.paramBindings) do if b.chop == target then node.paramBindings[pk] = nil end end
	end
	for k, outOp in pairs(self.outputs) do if outOp == target then self.outputs[k] = nil end end
end

function TDCore:setOutput(slotName, op) self.outputs[slotName] = op end
function TDCore:setBpm(bpm) self.ctx.bpm = math.clamp(bpm, 20, 300) end

function TDCore:step(dt)
	local ctx = self.ctx
	local safeDt = math.clamp(dt or (1 / 60), 0.0005, 0.1)
	ctx.frame += 1; ctx.dt = safeDt; ctx.time += safeDt
	ctx.beat += (ctx.bpm / 60) * safeDt; ctx.beatFrac = ctx.beat % 1; ctx.bar = math.floor(ctx.beat / 4)
	local cooked = {}
	for slotName, op in pairs(self.outputs) do
		if op then cooked[slotName] = op:cook(ctx) end
	end
	for _, id in ipairs(self.nodeOrder) do
		local op = self.nodes[id]
		if op and op.isFeedback and op.state and type(op.state.postLatch) == 'function' then
			op.state.postLatch(op, ctx)
		end
	end
	return cooked
end

function TDCore:serialize()
	local outNodes = {}
	for _, id in ipairs(self.nodeOrder) do
		local op = self.nodes[id]
		if op then
			local inIds, binds, cleanPars = {}, {}, {}
			for idx, src in pairs(op.inputs) do if src then inIds[tostring(idx)] = src.id end end
			for pk, b in pairs(op.paramBindings) do
				if b and b.chop then binds[pk] = {chopId = b.chop.id, channel = b.channel, scale = b.scale, offset = b.offset} end
			end
			for pk, pv in pairs(op.params) do
				local tv = type(pv)
				if tv == 'number' or tv == 'string' or tv == 'boolean' or tv == 'table' then cleanPars[pk] = pv end
			end
			table.insert(outNodes, {id = op.id, name = op.name, family = op.family, opType = op.opType, params = cleanPars, inputs = inIds, bindings = binds, bypass = op.bypass, lock = op.lock, uiPos = op.uiPos})
		end
	end
	local outMap = {}
	for slotName, op in pairs(self.outputs) do if op then outMap[slotName] = op.id end end
	return {version = 1, name = self.name, width = self.ctx.width, height = self.ctx.height, bpm = self.ctx.bpm, nodes = outNodes, outputs = outMap}
end

function TDCore.deserialize(data)
	local net = TDCore.newNetwork({name = data.name, width = data.width, height = data.height, bpm = data.bpm})
	local idMap = {}
	for _, nd in ipairs(data.nodes or {}) do
		local op = net:createOp(nd.family, nd.opType, nd.name, nd.params)
		op.bypass = nd.bypass == true; op.lock = nd.lock == true
		if nd.uiPos then op.uiPos = nd.uiPos end
		idMap[nd.id] = op
	end
	for _, nd in ipairs(data.nodes or {}) do
		local op = idMap[nd.id]
		if op then
			for idxStr, srcId in pairs(nd.inputs or {}) do
				local idx = tonumber(idxStr)
				if idx and idMap[srcId] then op:connectInput(idx, idMap[srcId]) end
			end
			for pk, b in pairs(nd.bindings or {}) do
				if idMap[b.chopId] then op:bindPar(pk, idMap[b.chopId], b.channel, b.scale, b.offset) end
			end
		end
	end
	for slotName, opId in pairs(data.outputs or {}) do if idMap[opId] then net:setOutput(slotName, idMap[opId]) end end
	return net
end

return TDCore
