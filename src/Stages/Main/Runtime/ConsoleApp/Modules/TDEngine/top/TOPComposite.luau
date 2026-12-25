--!native
--[[ visual engine TOP (2D image/shader) operator module : TOPComposite , runs on pixel buffers (--!native) for live stage displays ]]
local TDCore = require(script.Parent.Parent.TDCore)
local TDColors = require(script.Parent.Parent.TDColors)
local TOPBase = require(script.Parent.TOPBase)
local alloc, sample, clampByte = TOPBase.alloc, TOPBase.sample, TOPBase.clampByte
local TOPComposite = {}

local function blendChannel(mode, a, b)
	if mode == 'add' then return math.min(1, a + b)
	elseif mode == 'multiply' then return a * b
	elseif mode == 'screen' then return 1 - (1 - a) * (1 - b)
	elseif mode == 'subtract' then return math.max(0, a - b)
	elseif mode == 'difference' then return math.abs(a - b)
	elseif mode == 'exclusion' then return a + b - 2 * a * b
	elseif mode == 'darken' then return math.min(a, b)
	elseif mode == 'lighten' then return math.max(a, b)
	elseif mode == 'overlay' then return (a < 0.5) and (2 * a * b) or (1 - 2 * (1 - a) * (1 - b))
	elseif mode == 'hardlight' then return (b < 0.5) and (2 * a * b) or (1 - 2 * (1 - a) * (1 - b))
	elseif mode == 'softlight' then return (1 - 2 * b) * a * a + 2 * b * a
	elseif mode == 'colordodge' then return (b >= 0.999) and 1 or math.min(1, a / (1 - b))
	elseif mode == 'colorburn' then return (b <= 0.001) and 0 or math.max(0, 1 - (1 - a) / b)
	elseif mode == 'average' then return (a + b) * 0.5
	elseif mode == 'divide' then return (b <= 0.001) and 1 or math.min(1, a / b)
	else return b end
end

local function runComposite(op, ctx, forcedMode)
	local texA, texB = op:getInput(1), op:getInput(2)
	if not texA and not texB then return alloc(op.state, 'out', ctx.width, ctx.height) end
	if not texB then return texA end; if not texA then return texB end
	local w, h = texA.width, texA.height
	local out = alloc(op.state, 'out', w, h)
	local mode, opacity = forcedMode or op:par('operand', 'over'), math.clamp(op:par('opacity', 1.0), 0, 1)
	local bufA, bufB, bufO, same, inv = texA.data, texB.data, out.data, (texB.width == w and texB.height == h), 1 / 255
	for y = 0, h - 1 do
		local v, rowOff = (y + 0.5) / h, y * w * 4
		for x = 0, w - 1 do
			local idx = rowOff + x * 4
			local ar, ag, ab, aa = buffer.readu8(bufA, idx)*inv, buffer.readu8(bufA, idx+1)*inv, buffer.readu8(bufA, idx+2)*inv, buffer.readu8(bufA, idx+3)*inv
			local br, bg, bb, ba
			if same then br, bg, bb, ba = buffer.readu8(bufB, idx)*inv, buffer.readu8(bufB, idx+1)*inv, buffer.readu8(bufB, idx+2)*inv, buffer.readu8(bufB, idx+3)*inv
			else br, bg, bb, ba = sample(texB, (x + 0.5) / w, v, 'hold') end
			local rr, rg, rb, ra
			if mode == 'over' then local k = ba * opacity; rr, rg, rb, ra = ar*(1-k)+br*k, ag*(1-k)+bg*k, ab*(1-k)+bb*k, math.min(1, aa + k*(1-aa))
			elseif mode == 'under' then local k = aa; rr, rg, rb, ra = br*(1-k)+ar*k, bg*(1-k)+ag*k, bb*(1-k)+ab*k, math.min(1, aa + ba*(1-aa))
			elseif mode == 'cross' then rr, rg, rb, ra = ar+(br-ar)*opacity, ag+(bg-ag)*opacity, ab+(bb-ab)*opacity, aa+(ba-aa)*opacity
			elseif mode == 'inside' then rr, rg, rb, ra = ar*ba, ag*ba, ab*ba, aa*ba
			elseif mode == 'outside' then local iv = 1-ba; rr, rg, rb, ra = ar*iv, ag*iv, ab*iv, aa*iv
			else local k = ba*opacity; rr, rg, rb, ra = ar+(blendChannel(mode,ar,br)-ar)*k, ag+(blendChannel(mode,ag,bg)-ag)*k, ab+(blendChannel(mode,ab,bb)-ab)*k, math.max(aa, k) end
			buffer.writeu8(bufO, idx, clampByte(rr)); buffer.writeu8(bufO, idx+1, clampByte(rg)); buffer.writeu8(bufO, idx+2, clampByte(rb)); buffer.writeu8(bufO, idx+3, clampByte(ra))
		end
	end
	return out
end

TDCore.registerOperator('TOP', 'composite', {defaults = {operand = 'over', opacity = 1.0}, cook = function(op, ctx) return runComposite(op, ctx, nil) end})
for _, m in ipairs({'over', 'under', 'add', 'multiply', 'subtract', 'difference', 'screen', 'cross', 'inside', 'outside'}) do
	local mode = m
	TDCore.registerOperator('TOP', mode, {defaults = {opacity = 1.0}, cook = function(op, ctx) return runComposite(op, ctx, mode) end})
end
TDCore.registerOperator('TOP', 'matte', {
	defaults = {channel = 'luma'},
	cook = function(op, ctx)
		local a, b, mask = op:getInput(1), op:getInput(2), op:getInput(3)
		if not a then return alloc(op.state, 'out', ctx.width, ctx.height) end
		if not b or not mask then return a end
		local w, h = a.width, a.height; local out = alloc(op.state, 'out', w, h); local ch, oB = op:par('channel', 'luma'), out.data
		for y = 0, h - 1 do
			local v, rowOff = (y + 0.5) / h, y * w * 4
			for x = 0, w - 1 do
				local u = (x + 0.5) / w
				local ar, ag, ab, aa = sample(a, u, v, 'hold'); local br, bg, bb, ba = sample(b, u, v, 'hold'); local mr, mg, mb, ma = sample(mask, u, v, 'hold')
				local k = (ch == 'alpha') and ma or (ch == 'red' and mr or TDColors.luminance(mr, mg, mb))
				local idx = rowOff + x * 4
				buffer.writeu8(oB, idx, clampByte(ar+(br-ar)*k)); buffer.writeu8(oB, idx+1, clampByte(ag+(bg-ag)*k)); buffer.writeu8(oB, idx+2, clampByte(ab+(bb-ab)*k)); buffer.writeu8(oB, idx+3, clampByte(aa+(ba-aa)*k))
			end
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'layout', {
	defaults = {align = 'grid'},
	cook = function(op, ctx)
		local inputs = {}
		for i = 1, 8 do local t = op:getInput(i); if t then table.insert(inputs, t) end end
		local w, h = op:par('width', ctx.width), op:par('height', ctx.height); local out = alloc(op.state, 'out', w, h)
		if #inputs == 0 then return out end
		local align = op:par('align', 'grid')
		local cols = (align == 'horizontal') and #inputs or (align == 'vertical' and 1 or math.ceil(math.sqrt(#inputs)))
		local rows, oB = math.ceil(#inputs / cols), out.data
		for y = 0, h - 1 do
			local fy = (y / h) * rows; local rIdx = math.min(rows - 1, math.floor(fy)); local lv, rowOff = fy - rIdx, y * w * 4
			for x = 0, w - 1 do
				local fx = (x / w) * cols; local cIdx = math.min(cols - 1, math.floor(fx)); local src = inputs[rIdx * cols + cIdx + 1]
				local idx = rowOff + x * 4
				if src then
					local rr, gg, bb, aa = sample(src, fx - cIdx, lv, 'hold')
					buffer.writeu8(oB, idx, clampByte(rr)); buffer.writeu8(oB, idx+1, clampByte(gg)); buffer.writeu8(oB, idx+2, clampByte(bb)); buffer.writeu8(oB, idx+3, clampByte(aa))
				else buffer.writeu32(oB, idx, 0) end
			end
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'layer', {defaults = {opacity = 1.0}, cook = function(op, ctx) return runComposite(op, ctx, 'over') end})
TDCore.registerOperator('TOP', 'layermix', {defaults = {opacity = 0.5}, cook = function(op, ctx) return runComposite(op, ctx, 'cross') end})
TDCore.registerOperator('TOP', 'pack', {defaults = {}, cook = function(op, ctx) return op:getInput(1) or alloc(op.state, 'out', ctx.width, ctx.height) end})
TDCore.registerOperator('TOP', 'switch', {defaults = {index = 1}, cook = function(op, ctx) return op:getInput(math.max(1, math.floor(op:par('index', 1)))) or op:getInput(1) or alloc(op.state, 'out', ctx.width, ctx.height) end})
TDCore.registerOperator('TOP', 'select', {defaults = {targetOp = nil}, cook = function(op, ctx) local r = op:par('targetOp', nil); local t = (type(r)=='string') and op.network:findOp(r) or r; return t and t:cook(ctx) or op:getInput(1) or alloc(op.state, 'out', ctx.width, ctx.height) end})
for _, passName in ipairs({'in', 'out', 'null', 'opviewer', 'importselect'}) do
	TDCore.registerOperator('TOP', passName, {defaults = {}, cook = function(op, ctx) return op:getInput(1) or alloc(op.state, 'out', ctx.width, ctx.height) end})
end
return TOPComposite
