--!native
--[[ visual engine TOP (2D image/shader) operator module : TOPFilters , runs on pixel buffers (--!native) for live stage displays ]]
local TDCore = require(script.Parent.Parent.TDCore)
local TDColors = require(script.Parent.Parent.TDColors)
local TOPBase = require(script.Parent.TOPBase)
local alloc, sample, clampByte = TOPBase.alloc, TOPBase.sample, TOPBase.clampByte
local TOPFilters = {}

TDCore.registerOperator('TOP', 'blur', {
	defaults = {size = 3},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state, 'out', ctx.width, ctx.height) end
		local tmp, out = alloc(op.state, 'tmp', src.width, src.height), alloc(op.state, 'out', src.width, src.height)
		TOPBase.boxBlur(src, tmp, out, op:par('size', 3)); return out
	end,
})
TDCore.registerOperator('TOP', 'lumablur', {
	defaults = {maxSize = 5},
	cook = function(op, ctx)
		local src, mask = op:getInput(1), op:getInput(2); if not src then return alloc(op.state, 'out', ctx.width, ctx.height) end
		local w, h = src.width, src.height; local tmp, bl, out = alloc(op.state,'tmp',w,h), alloc(op.state,'bl',w,h), alloc(op.state,'out',w,h)
		TOPBase.boxBlur(src, tmp, bl, op:par('maxSize', 5)); if not mask then return bl end
		local sB, bB, oB = src.data, bl.data, out.data
		for y = 0, h - 1 do
			local v, rowOff = (y + 0.5) / h, y * w * 4
			for x = 0, w - 1 do
				local mr, mg, mb = sample(mask, (x + 0.5) / w, v, 'hold'); local t = TDColors.luminance(mr, mg, mb); local i = rowOff + x * 4
				buffer.writeu8(oB,i,math.floor(buffer.readu8(sB,i)*(1-t)+buffer.readu8(bB,i)*t))
				buffer.writeu8(oB,i+1,math.floor(buffer.readu8(sB,i+1)*(1-t)+buffer.readu8(bB,i+1)*t))
				buffer.writeu8(oB,i+2,math.floor(buffer.readu8(sB,i+2)*(1-t)+buffer.readu8(bB,i+2)*t)); buffer.writeu8(oB,i+3,buffer.readu8(sB,i+3))
			end
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'radialblur', {
	defaults = {cx = 0.5, cy = 0.5, samples = 8, strength = 0.25},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state, 'out', ctx.width, ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state, 'out', w, h)
		local cx, cy, nS, str = op:par('cx',0.5), op:par('cy',0.5), math.clamp(math.floor(op:par('samples',8)),2,16), op:par('strength',0.25)
		local invS, invW, invH, oB = 1/nS, 1/w, 1/h, out.data
		for y = 0, h - 1 do
			local v, rowOff = (y + 0.5)*invH, y*w*4; local dv = v - cy
			for x = 0, w - 1 do
				local u = (x + 0.5)*invW; local du, sr, sg, sb, sa = u - cx, 0, 0, 0, 0
				for i = 0, nS - 1 do local t = (i*invS)*-str; local r,g,b,a = sample(src, u+du*t, v+dv*t, 'hold'); sr+=r; sg+=g; sb+=b; sa+=a end
				local idx = rowOff + x*4
				buffer.writeu8(oB,idx,clampByte(sr*invS)); buffer.writeu8(oB,idx+1,clampByte(sg*invS)); buffer.writeu8(oB,idx+2,clampByte(sb*invS)); buffer.writeu8(oB,idx+3,clampByte(sa*invS))
			end
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'bloom', {
	defaults = {threshold = 0.45, radius = 3, inputLevel = 1.0, bloomIntensity = 0.85, glowIntensity = 0.25, glowColor = {1, 0.85, 1}},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state, 'out', ctx.width, ctx.height) end
		local w, h = src.width, src.height

		local hw, hh = math.max(8, math.floor(w * 0.5)), math.max(8, math.floor(h * 0.5))
		local bright, tmp, bl, out = alloc(op.state,'br',hw,hh), alloc(op.state,'tmp',hw,hh), alloc(op.state,'bl',hw,hh), alloc(op.state,'out',w,h)
		local thr, inL, bI, gI, gC = op:par('threshold',0.45), op:par('inputLevel',1), op:par('bloomIntensity',0.85), op:par('glowIntensity',0.25), op:par('glowColor',{1,0.85,1})
		local sB, brB, inv = src.data, bright.data, 1/255
		local invThr = 1 / math.max(0.05, 1 - thr)
		for hy = 0, hh - 1 do
			local sy = math.min(h - 1, hy * 2) * w
			local hRow = hy * hw * 4
			for hx = 0, hw - 1 do
				local si = (sy + math.min(w - 1, hx * 2)) * 4
				local r, g, b = buffer.readu8(sB, si)*inv, buffer.readu8(sB, si+1)*inv, buffer.readu8(sB, si+2)*inv
				local k = math.clamp((TDColors.luminance(r, g, b) - thr) * invThr, 0, 1)
				local hi = hRow + hx * 4
				buffer.writeu8(brB, hi, clampByte(r*k)); buffer.writeu8(brB, hi+1, clampByte(g*k)); buffer.writeu8(brB, hi+2, clampByte(b*k)); buffer.writeu8(brB, hi+3, 255)
			end
		end
		TOPBase.boxBlur(bright, tmp, bl, math.max(1, math.floor(op:par('radius', 3) * 0.65 + 0.5)))
		local blB, oB = bl.data, out.data
		for y = 0, h - 1 do
			local hy = math.min(hh - 1, math.floor(y * 0.5)) * hw
			local row = y * w
			for x = 0, w - 1 do
				local bi = (hy + math.min(hw - 1, math.floor(x * 0.5))) * 4
				local br, bg, bb = buffer.readu8(blB, bi)*inv, buffer.readu8(blB, bi+1)*inv, buffer.readu8(blB, bi+2)*inv
				local lu = TDColors.luminance(br, bg, bb)
				local oi = (row + x) * 4
				buffer.writeu8(oB, oi, clampByte(buffer.readu8(sB, oi)*inv*inL + br*bI + gC[1]*lu*gI))
				buffer.writeu8(oB, oi+1, clampByte(buffer.readu8(sB, oi+1)*inv*inL + bg*bI + gC[2]*lu*gI))
				buffer.writeu8(oB, oi+2, clampByte(buffer.readu8(sB, oi+2)*inv*inL + bb*bI + gC[3]*lu*gI))
				buffer.writeu8(oB, oi+3, buffer.readu8(sB, oi+3))
			end
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'convolve', {defaults = {kernel={0,-1,0,-1,5,-1,0,-1,0},divisor=1,bias=0}, cook = function(op, ctx) local s = op:getInput(1); if not s then return alloc(op.state,'out',ctx.width,ctx.height) end; local o = alloc(op.state,'out',s.width,s.height); TOPBase.convolve3x3(s,o,op:par('kernel',{0,-1,0,-1,5,-1,0,-1,0}),op:par('divisor',1),op:par('bias',0)); return o end})
TDCore.registerOperator('TOP', 'emboss', {defaults = {strength = 1.5}, cook = function(op, ctx) local s = op:getInput(1); if not s then return alloc(op.state,'out',ctx.width,ctx.height) end; local o = alloc(op.state,'out',s.width,s.height); local st = op:par('strength',1.5); TOPBase.convolve3x3(s,o,{-2*st,-st,0,-st,1,st,0,st,2*st},1,0.5); return o end})
TDCore.registerOperator('TOP', 'edge', {
	defaults = {strength = 2.0},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state, 'out', ctx.width, ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state, 'out', w, h); local str, sB, oB, k = op:par('strength',2), src.data, out.data, 1/255
		local function lA(x,y) local i = (math.clamp(y,0,h-1)*w+math.clamp(x,0,w-1))*4; return TDColors.luminance(buffer.readu8(sB,i)*k,buffer.readu8(sB,i+1)*k,buffer.readu8(sB,i+2)*k) end
		for y = 0, h - 1 do
			local rowOff = y * w * 4
			for x = 0, w - 1 do
				local gx = -lA(x-1,y-1)-2*lA(x-1,y)-lA(x-1,y+1)+lA(x+1,y-1)+2*lA(x+1,y)+lA(x+1,y+1)
				local gy = -lA(x-1,y-1)-2*lA(x,y-1)-lA(x+1,y-1)+lA(x-1,y+1)+2*lA(x,y+1)+lA(x+1,y+1)
				local m = clampByte(math.sqrt(gx*gx+gy*gy)*str); local i = rowOff + x*4
				buffer.writeu8(oB,i,m); buffer.writeu8(oB,i+1,m); buffer.writeu8(oB,i+2,m); buffer.writeu8(oB,i+3,255)
			end
		end
		return out
	end,
})
local function cookNormalSlope(op, ctx, isN)
	local src = op:getInput(1); if not src then return alloc(op.state, 'out', ctx.width, ctx.height) end
	local w, h = src.width, src.height; local out = alloc(op.state, 'out', w, h); local str, sB, oB, k = op:par('strength',3), src.data, out.data, 1/255
	local function hA(x,y) local i = (math.clamp(y,0,h-1)*w+math.clamp(x,0,w-1))*4; return TDColors.luminance(buffer.readu8(sB,i)*k,buffer.readu8(sB,i+1)*k,buffer.readu8(sB,i+2)*k) end
	for y = 0, h - 1 do
		local rowOff = y*w*4
		for x = 0, w - 1 do
			local dx, dy, dz = (hA(x+1,y)-hA(x-1,y))*str, (hA(x,y+1)-hA(x,y-1))*str, isN and 1 or 0
			local len = isN and math.sqrt(dx*dx+dy*dy+dz*dz) or 1; local i = rowOff + x*4
			buffer.writeu8(oB,i,clampByte((dx/len)*0.5+0.5)); buffer.writeu8(oB,i+1,clampByte((dy/len)*0.5+0.5)); buffer.writeu8(oB,i+2,isN and clampByte((dz/len)*0.5+0.5) or 128); buffer.writeu8(oB,i+3,255)
		end
	end
	return out
end
TDCore.registerOperator('TOP', 'slope', {defaults = {strength = 3}, cook = function(op, ctx) return cookNormalSlope(op, ctx, false) end})
TDCore.registerOperator('TOP', 'normalmap', {defaults = {strength = 3}, cook = function(op, ctx) return cookNormalSlope(op, ctx, true) end})
TDCore.registerOperator('TOP', 'antialias', {defaults = {}, cook = function(op, ctx) local s = op:getInput(1); if not s then return alloc(op.state,'out',ctx.width,ctx.height) end; local o = alloc(op.state,'out',s.width,s.height); TOPBase.convolve3x3(s,o,{1,2,1,2,4,2,1,2,1},16,0); return o end})
TDCore.registerOperator('TOP', 'ssao', {defaults = {strength = 1.5}, cook = function(op, ctx) return TDCore.getOperatorDef('TOP', 'edge').cook(op, ctx) end})
TDCore.registerOperator('TOP', 'depth', {defaults = {}, cook = function(op, ctx) return TDCore.getOperatorDef('TOP', 'monochrome').cook(op, ctx) end})
TDCore.registerOperator('TOP', 'flow', {
	defaults = {viscosity = 0.025, scale = 3.5, speed = 0.6},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state, 'out', ctx.width, ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state, 'out', w, h)
		local visc, sc, t, oB, invW, invH, eps = op:par('viscosity',0.025), op:par('scale',3.5), ctx.time*op:par('speed',0.6), out.data, 1/w, 1/h, 0.01
		for y = 0, h - 1 do
			local v, rowOff = (y+0.5)*invH, y*w*4
			for x = 0, w - 1 do
				local u = (x+0.5)*invW
				local dNy = (math.noise(u*sc,(v+eps)*sc,t)-math.noise(u*sc,(v-eps)*sc,t))/(2*eps)
				local dNx = (math.noise((u+eps)*sc,v*sc,t)-math.noise((u-eps)*sc,v*sc,t))/(2*eps)
				local r,g,b,a = sample(src, u+dNy*visc, v-dNx*visc, 'mirror'); local i = rowOff + x*4
				buffer.writeu8(oB,i,clampByte(r)); buffer.writeu8(oB,i+1,clampByte(g)); buffer.writeu8(oB,i+2,clampByte(b)); buffer.writeu8(oB,i+3,clampByte(a))
			end
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'feedback', {
	isFeedback = true, defaults = {targetOp = nil, pulseReset = false},
	cook = function(op, ctx)
		local src = op:getInput(1)
		local mem = alloc(op.state, 'mem', src and src.width or ctx.width, src and src.height or ctx.height)
		if not op.state.postLatch then
			op.state.postLatch = function(selfOp)
				local ref = selfOp:par('targetOp', nil)
				local target = (type(ref) == 'string') and selfOp.network:findOp(ref) or ref
				if target and target.lastOutput and target.lastOutput.data then
					local dst = alloc(selfOp.state, 'mem', target.lastOutput.width, target.lastOutput.height)
					buffer.copy(dst.data, 0, target.lastOutput.data, 0); selfOp.state.initialized = true
				end
			end
		end
		if (not op.state.initialized or op:par('pulseReset', false)) and src then
			buffer.copy(mem.data, 0, src.data, 0); op.state.initialized = true; op.params.pulseReset = false
		end
		return mem
	end,
})
TDCore.registerOperator('TOP', 'cache', {
	defaults = {cacheSize = 16, outputIndex = 0},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state, 'out', ctx.width, ctx.height) end
		local maxC = math.clamp(math.floor(op:par('cacheSize', 16)), 2, 60)
		local ring = op.state.ring or {}; op.state.ring = ring
		local head = ((op.state.head or 0) % maxC) + 1; op.state.head = head
		local slot = alloc(op.state, 'slot_' .. head, src.width, src.height); buffer.copy(slot.data, 0, src.data, 0); ring[head] = slot
		local off = math.clamp(math.floor(math.abs(op:par('outputIndex', 0))), 0, #ring - 1)
		return ring[((head - 1 - off) % #ring) + 1] or slot
	end,
})
TDCore.registerOperator('TOP', 'cacheselect', {
	defaults = {cacheOp = nil, index = 4},
	cook = function(op, ctx)
		local ref = op:par('cacheOp', nil); local cn = (type(ref)=='string') and op.network:findOp(ref) or ref
		if cn and cn.state and cn.state.ring and #cn.state.ring > 0 then
			local ring, head = cn.state.ring, cn.state.head or 1
			return ring[((head - 1 - math.clamp(math.floor(math.abs(op:par('index',4))), 0, #ring - 1)) % #ring) + 1]
		end
		return op:getInput(1) or alloc(op.state, 'out', ctx.width, ctx.height)
	end,
})
TDCore.registerOperator('TOP', 'timemachine', {
	defaults = {cacheSize = 12},
	cook = function(op, ctx)
		local src, tm = op:getInput(1), op:getInput(2); if not src then return alloc(op.state, 'out', ctx.width, ctx.height) end
		local maxC = math.clamp(math.floor(op:par('cacheSize', 12)), 2, 32)
		local ring = op.state.ring or {}; op.state.ring = ring; local head = ((op.state.head or 0) % maxC) + 1; op.state.head = head
		local slot = alloc(op.state, 'tm_' .. head, src.width, src.height); buffer.copy(slot.data, 0, src.data, 0); ring[head] = slot
		if not tm or #ring < 2 then return slot end
		local w, h = src.width, src.height; local out = alloc(op.state, 'out', w, h); local oB, nR = out.data, #ring
		for y = 0, h - 1 do
			local v, rowOff = (y+0.5)/h, y*w*4
			for x = 0, w - 1 do
				local mr, mg, mb = sample(tm, (x+0.5)/w, v, 'hold')
				local past = ring[((head - 1 - math.floor(TDColors.luminance(mr,mg,mb)*(nR-1))) % nR) + 1] or slot
				buffer.writeu32(oB, rowOff + x*4, buffer.readu32(past.data, rowOff + x*4))
			end
		end
		return out
	end,
})
local function cookCustomShader(op, ctx)
	local src = op:getInput(1); local w, h = src and src.width or op:par('width', ctx.width), src and src.height or op:par('height', ctx.height)
	local out = alloc(op.state, 'out', w, h); local k = op:par('shader', nil)
	if type(k) ~= 'function' then return src or out end
	local oB, invW, invH = out.data, 1/w, 1/h
	local function sIn(idx, u, v) local t = op:getInput(idx); if not t then return 0,0,0,1 end; return sample(t, u, v, 'hold') end
	for y = 0, h - 1 do
		local v, rowOff = (y+0.5)*invH, y*w*4
		for x = 0, w - 1 do
			local r,g,b,a = k((x+0.5)*invW, v, ctx, sIn); local i = rowOff + x*4
			buffer.writeu8(oB,i,clampByte(r or 0)); buffer.writeu8(oB,i+1,clampByte(g or 0)); buffer.writeu8(oB,i+2,clampByte(b or 0)); buffer.writeu8(oB,i+3,clampByte(a or 1))
		end
	end
	return out
end
TDCore.registerOperator('TOP', 'glsl', {defaults = {shader = nil}, cook = cookCustomShader})
TDCore.registerOperator('TOP', 'glslmulti', {defaults = {shader = nil}, cook = cookCustomShader})
TDCore.registerOperator('TOP', 'script', {defaults = {shader = nil}, cook = cookCustomShader})
return TOPFilters
