--!native
--[[ visual engine TOP (2D image/shader) operator module : TOPColor , runs on pixel buffers (--!native) for live stage displays ]]
local TDCore = require(script.Parent.Parent.TDCore)
local TDColors = require(script.Parent.Parent.TDColors)
local TOPBase = require(script.Parent.TOPBase)
local alloc, sample, clampByte = TOPBase.alloc, TOPBase.sample, TOPBase.clampByte
local TOPColor = {}

TDCore.registerOperator('TOP', 'level', {
	defaults = {blacklevel = 0, brightness = 1, gamma = 1, contrast = 1, invert = 0, opacity = 1},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state, 'out', ctx.width, ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state, 'out', w, h)
		local bl, br, gm, ct, inv, opa = op:par('blacklevel',0), op:par('brightness',1), op:par('gamma',1), op:par('contrast',1), op:par('invert',0), math.clamp(op:par('opacity',1),0,1)
		local sB, oB, k = src.data, out.data, 1 / 255
		for i = 0, (w * h - 1) * 4, 4 do
			local r, g, b = TDColors.gradeLevel(buffer.readu8(sB,i)*k, buffer.readu8(sB,i+1)*k, buffer.readu8(sB,i+2)*k, bl, br, gm, ct, inv)
			buffer.writeu8(oB,i,clampByte(r)); buffer.writeu8(oB,i+1,clampByte(g)); buffer.writeu8(oB,i+2,clampByte(b)); buffer.writeu8(oB,i+3,clampByte(buffer.readu8(sB,i+3)*k*opa))
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'hsvadjust', {
	defaults = {hueoffset = 0, satmult = 1, valmult = 1},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state, 'out', ctx.width, ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state, 'out', w, h)
		local hOff, sM, vM, sB, oB, k = op:par('hueoffset',0)/360, op:par('satmult',1), op:par('valmult',1), src.data, out.data, 1/255
		for i = 0, (w * h - 1) * 4, 4 do
			local hh, ss, vv = TDColors.rgbToHsv(buffer.readu8(sB,i)*k, buffer.readu8(sB,i+1)*k, buffer.readu8(sB,i+2)*k)
			local r, g, b = TDColors.hsvToRgb((hh+hOff)%1, math.clamp(ss*sM,0,1), math.clamp(vv*vM,0,1))
			buffer.writeu8(oB,i,clampByte(r)); buffer.writeu8(oB,i+1,clampByte(g)); buffer.writeu8(oB,i+2,clampByte(b)); buffer.writeu8(oB,i+3,buffer.readu8(sB,i+3))
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'rgbtohsv', {
	defaults = {},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state, 'out', ctx.width, ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state, 'out', w, h); local sB, oB, k = src.data, out.data, 1/255
		for i = 0, (w*h-1)*4, 4 do
			local hh, ss, vv = TDColors.rgbToHsv(buffer.readu8(sB,i)*k, buffer.readu8(sB,i+1)*k, buffer.readu8(sB,i+2)*k)
			buffer.writeu8(oB,i,clampByte(hh)); buffer.writeu8(oB,i+1,clampByte(ss)); buffer.writeu8(oB,i+2,clampByte(vv)); buffer.writeu8(oB,i+3,buffer.readu8(sB,i+3))
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'hsvtorgb', {
	defaults = {},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state, 'out', ctx.width, ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state, 'out', w, h); local sB, oB, k = src.data, out.data, 1/255
		for i = 0, (w*h-1)*4, 4 do
			local r, g, b = TDColors.hsvToRgb(buffer.readu8(sB,i)*k, buffer.readu8(sB,i+1)*k, buffer.readu8(sB,i+2)*k)
			buffer.writeu8(oB,i,clampByte(r)); buffer.writeu8(oB,i+1,clampByte(g)); buffer.writeu8(oB,i+2,clampByte(b)); buffer.writeu8(oB,i+3,buffer.readu8(sB,i+3))
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'monochrome', {
	defaults = {rWeight = 0.2989, gWeight = 0.5870, bWeight = 0.1140},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state, 'out', ctx.width, ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state, 'out', w, h)
		local wr, wg, wb, sB, oB, k = op:par('rWeight',0.2989), op:par('gWeight',0.5870), op:par('bWeight',0.1140), src.data, out.data, 1/255
		for i = 0, (w*h-1)*4, 4 do
			local l = clampByte(buffer.readu8(sB,i)*k*wr + buffer.readu8(sB,i+1)*k*wg + buffer.readu8(sB,i+2)*k*wb)
			buffer.writeu8(oB,i,l); buffer.writeu8(oB,i+1,l); buffer.writeu8(oB,i+2,l); buffer.writeu8(oB,i+3,buffer.readu8(sB,i+3))
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'threshold', {
	defaults = {threshold = 0.5, softness = 0.05},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state, 'out', ctx.width, ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state, 'out', w, h)
		local thr, soft, sB, oB, k = op:par('threshold',0.5), math.max(0.001, op:par('softness',0.05)), src.data, out.data, 1/255
		for i = 0, (w*h-1)*4, 4 do
			local l = TDColors.luminance(buffer.readu8(sB,i)*k, buffer.readu8(sB,i+1)*k, buffer.readu8(sB,i+2)*k)
			local v = clampByte(math.clamp((l-thr)/soft+0.5, 0, 1))
			buffer.writeu8(oB,i,v); buffer.writeu8(oB,i+1,v); buffer.writeu8(oB,i+2,v); buffer.writeu8(oB,i+3,255)
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'lumalevel', {
	defaults = {brightness = 1, contrast = 1, gamma = 1},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state, 'out', ctx.width, ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state, 'out', w, h)
		local br, ct, invG, sB, oB, k = op:par('brightness',1), op:par('contrast',1), 1/math.max(0.01, op:par('gamma',1)), src.data, out.data, 1/255
		for i = 0, (w*h-1)*4, 4 do
			local r, g, b = buffer.readu8(sB,i)*k, buffer.readu8(sB,i+1)*k, buffer.readu8(sB,i+2)*k
			local l0 = math.max(1e-4, TDColors.luminance(r, g, b))
			local ratio = (math.clamp((l0*br - 0.5)*ct + 0.5, 0, 1) ^ invG) / l0
			buffer.writeu8(oB,i,clampByte(r*ratio)); buffer.writeu8(oB,i+1,clampByte(g*ratio)); buffer.writeu8(oB,i+2,clampByte(b*ratio)); buffer.writeu8(oB,i+3,buffer.readu8(sB,i+3))
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'channelmix', {
	defaults = {rr=1,rg=0,rb=0,gr=0,gg=1,gb=0,br=0,bg=0,bb=1},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state, 'out', ctx.width, ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state, 'out', w, h)
		local rr,rg,rb,gr,gg,gb,br,bg,bb = op:par('rr',1),op:par('rg',0),op:par('rb',0),op:par('gr',0),op:par('gg',1),op:par('gb',0),op:par('br',0),op:par('bg',0),op:par('bb',1)
		local sB, oB, k = src.data, out.data, 1/255
		for i = 0, (w*h-1)*4, 4 do
			local r, g, b = buffer.readu8(sB,i)*k, buffer.readu8(sB,i+1)*k, buffer.readu8(sB,i+2)*k
			buffer.writeu8(oB,i,clampByte(r*rr+g*rg+b*rb)); buffer.writeu8(oB,i+1,clampByte(r*gr+g*gg+b*gb)); buffer.writeu8(oB,i+2,clampByte(r*br+g*bg+b*bb)); buffer.writeu8(oB,i+3,buffer.readu8(sB,i+3))
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'chromakey', {
	defaults = {keyHue = 0.33, hueRange = 0.12, minSat = 0.25, minVal = 0.2, softness = 0.08},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state, 'out', ctx.width, ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state, 'out', w, h)
		local kh, hr, mS, mV, soft, sB, oB, k = op:par('keyHue',0.33), op:par('hueRange',0.12), op:par('minSat',0.25), op:par('minVal',0.2), math.max(0.005, op:par('softness',0.08)), src.data, out.data, 1/255
		for i = 0, (w*h-1)*4, 4 do
			local r, g, b = buffer.readu8(sB,i)*k, buffer.readu8(sB,i+1)*k, buffer.readu8(sB,i+2)*k
			local hh, ss, vv = TDColors.rgbToHsv(r, g, b); local dh = math.abs(hh - kh); if dh > 0.5 then dh = 1 - dh end
			local alpha = buffer.readu8(sB,i+3)*k
			if ss >= mS and vv >= mV then alpha *= math.clamp((dh - hr)/soft, 0, 1) end
			buffer.writeu8(oB,i,clampByte(r)); buffer.writeu8(oB,i+1,clampByte(g)); buffer.writeu8(oB,i+2,clampByte(b)); buffer.writeu8(oB,i+3,clampByte(alpha))
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'rgbkey', {
	defaults = {r=0,g=0,b=0,tolerance=0.15,softness=0.05},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state, 'out', ctx.width, ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state, 'out', w, h)
		local kr, kg, kb, tol, soft, sB, oB, k = op:par('r',0), op:par('g',0), op:par('b',0), op:par('tolerance',0.15), math.max(0.005, op:par('softness',0.05)), src.data, out.data, 1/255
		for i = 0, (w*h-1)*4, 4 do
			local r, g, b = buffer.readu8(sB,i)*k, buffer.readu8(sB,i+1)*k, buffer.readu8(sB,i+2)*k
			local a = math.clamp((math.sqrt((r-kr)^2+(g-kg)^2+(b-kb)^2) - tol)/soft, 0, 1) * (buffer.readu8(sB,i+3)*k)
			buffer.writeu8(oB,i,clampByte(r)); buffer.writeu8(oB,i+1,clampByte(g)); buffer.writeu8(oB,i+2,clampByte(b)); buffer.writeu8(oB,i+3,clampByte(a))
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'lookup', {
	defaults = {useLuma = true},
	cook = function(op, ctx)
		local src, lut = op:getInput(1), op:getInput(2); if not src then return alloc(op.state, 'out', ctx.width, ctx.height) end; if not lut then return src end
		local w, h = src.width, src.height; local out = alloc(op.state, 'out', w, h); local uL, sB, oB, k = op:par('useLuma', true), src.data, out.data, 1/255
		for i = 0, (w*h-1)*4, 4 do
			local r, g, b = buffer.readu8(sB,i)*k, buffer.readu8(sB,i+1)*k, buffer.readu8(sB,i+2)*k
			local nr, ng, nb
			if uL then nr, ng, nb = sample(lut, TDColors.luminance(r,g,b), 0.5, 'hold')
			else nr = select(1, sample(lut, r, 0.5, 'hold')); ng = select(2, sample(lut, g, 0.5, 'hold')); nb = select(3, sample(lut, b, 0.5, 'hold')) end
			buffer.writeu8(oB,i,clampByte(nr)); buffer.writeu8(oB,i+1,clampByte(ng)); buffer.writeu8(oB,i+2,clampByte(nb)); buffer.writeu8(oB,i+3,buffer.readu8(sB,i+3))
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'limit', {
	defaults = {type = 'clamp', min = 0, max = 1, quantize = 0},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state, 'out', ctx.width, ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state, 'out', w, h)
		local lt, lo, hi, q, sB, oB, k = op:par('type','clamp'), op:par('min',0), op:par('max',1), op:par('quantize',0), src.data, out.data, 1/255
		local span = math.max(1e-5, hi - lo)
		local function f(v)
			if lt == 'loop' then v = lo + ((v - lo) % span)
			elseif lt == 'zigzag' then local p = ((v - lo)/span) % 2; v = lo + ((p <= 1) and p or (2 - p)) * span
			else v = math.clamp(v, lo, hi) end
			if q > 0 then v = math.floor(v / q + 0.5) * q end
			return v
		end
		for i = 0, (w*h-1)*4, 4 do
			buffer.writeu8(oB,i,clampByte(f(buffer.readu8(sB,i)*k))); buffer.writeu8(oB,i+1,clampByte(f(buffer.readu8(sB,i+1)*k)))
			buffer.writeu8(oB,i+2,clampByte(f(buffer.readu8(sB,i+2)*k))); buffer.writeu8(oB,i+3,buffer.readu8(sB,i+3))
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'math', {
	defaults = {preAdd = 0, mult = 1, postAdd = 0},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state, 'out', ctx.width, ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state, 'out', w, h)
		local pA, mul, poA, sB, oB, k = op:par('preAdd',0), op:par('mult',1), op:par('postAdd',0), src.data, out.data, 1/255
		for i = 0, (w*h-1)*4, 4 do
			buffer.writeu8(oB,i,clampByte((buffer.readu8(sB,i)*k+pA)*mul+poA)); buffer.writeu8(oB,i+1,clampByte((buffer.readu8(sB,i+1)*k+pA)*mul+poA))
			buffer.writeu8(oB,i+2,clampByte((buffer.readu8(sB,i+2)*k+pA)*mul+poA)); buffer.writeu8(oB,i+3,buffer.readu8(sB,i+3))
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'function', {
	defaults = {func = 'sin', exponent = 2.0},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state, 'out', ctx.width, ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state, 'out', w, h)
		local fn, exp, sB, oB, k = op:par('func','sin'), op:par('exponent',2), src.data, out.data, 1/255
		local function ef(v)
			if fn == 'sin' then return 0.5+0.5*math.sin(v*math.pi*2) elseif fn == 'cos' then return 0.5+0.5*math.cos(v*math.pi*2)
			elseif fn == 'pow' then return v^exp elseif fn == 'sqrt' then return math.sqrt(v) else return math.abs(v*2-1) end
		end
		for i = 0, (w*h-1)*4, 4 do
			buffer.writeu8(oB,i,clampByte(ef(buffer.readu8(sB,i)*k))); buffer.writeu8(oB,i+1,clampByte(ef(buffer.readu8(sB,i+1)*k)))
			buffer.writeu8(oB,i+2,clampByte(ef(buffer.readu8(sB,i+2)*k))); buffer.writeu8(oB,i+3,buffer.readu8(sB,i+3))
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'reorder', {
	defaults = {r='r',g='g',b='b',a='a'},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state, 'out', ctx.width, ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state, 'out', w, h)
		local m = {r=0,g=1,b=2,a=3}; local cr,cg,cb,ca = m[op:par('r','r')] or 0, m[op:par('g','g')] or 1, m[op:par('b','b')] or 2, m[op:par('a','a')] or 3
		local sB, oB = src.data, out.data
		for i = 0, (w*h-1)*4, 4 do
			buffer.writeu8(oB,i,buffer.readu8(sB,i+cr)); buffer.writeu8(oB,i+1,buffer.readu8(sB,i+cg)); buffer.writeu8(oB,i+2,buffer.readu8(sB,i+cb)); buffer.writeu8(oB,i+3,buffer.readu8(sB,i+ca))
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'tonemap', {
	defaults = {exposure = 1.0},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state, 'out', ctx.width, ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state, 'out', w, h); local exp, sB, oB, k = op:par('exposure',1), src.data, out.data, 1/255
		for i = 0, (w*h-1)*4, 4 do
			local r, g, b = TDColors.tonemapACES(buffer.readu8(sB,i)*k, buffer.readu8(sB,i+1)*k, buffer.readu8(sB,i+2)*k, exp)
			buffer.writeu8(oB,i,clampByte(r)); buffer.writeu8(oB,i+1,clampByte(g)); buffer.writeu8(oB,i+2,clampByte(b)); buffer.writeu8(oB,i+3,buffer.readu8(sB,i+3))
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'opencolorio', {
	defaults = {mode = 'aces'},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state, 'out', ctx.width, ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state, 'out', w, h); local m, sB, oB, k = op:par('mode','aces'), src.data, out.data, 1/255
		for i = 0, (w*h-1)*4, 4 do
			local r, g, b = buffer.readu8(sB,i)*k, buffer.readu8(sB,i+1)*k, buffer.readu8(sB,i+2)*k
			if m == 'srgbToLinear' then r, g, b = TDColors.srgbToLinear(r), TDColors.srgbToLinear(g), TDColors.srgbToLinear(b)
			elseif m == 'linearToSrgb' then r, g, b = TDColors.linearToSrgb(r), TDColors.linearToSrgb(g), TDColors.linearToSrgb(b)
			else r, g, b = TDColors.tonemapACES(r, g, b, 1) end
			buffer.writeu8(oB,i,clampByte(r)); buffer.writeu8(oB,i+1,clampByte(g)); buffer.writeu8(oB,i+2,clampByte(b)); buffer.writeu8(oB,i+3,buffer.readu8(sB,i+3))
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'analyze', {
	defaults = {operation = 'average'},
	cook = function(op)
		local src = op:getInput(1); local out = alloc(op.state, 'out', 1, 1); if not src then return out end
		local m, sB, n = op:par('operation','average'), src.data, src.width * src.height
		local rr, gg, bb = (m=='min') and 255 or 0, (m=='min') and 255 or 0, (m=='min') and 255 or 0
		for i = 0, (n-1)*4, 4 do
			local r, g, b = buffer.readu8(sB,i), buffer.readu8(sB,i+1), buffer.readu8(sB,i+2)
			if m == 'max' then rr=math.max(rr,r); gg=math.max(gg,g); bb=math.max(bb,b)
			elseif m == 'min' then rr=math.min(rr,r); gg=math.min(gg,g); bb=math.min(bb,b)
			else rr+=r; gg+=g; bb+=b end
		end
		if m == 'average' and n > 0 then rr/=n; gg/=n; bb/=n end
		buffer.writeu8(out.data,0,math.floor(rr)); buffer.writeu8(out.data,1,math.floor(gg)); buffer.writeu8(out.data,2,math.floor(bb)); buffer.writeu8(out.data,3,255)
		return out
	end,
})
return TOPColor
