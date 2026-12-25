--!native
--[[ visual engine TOP (2D image/shader) operator module : TOPPaletteFilters , runs on pixel buffers (--!native) for live stage displays ]]
local TDCore = require(script.Parent.Parent.TDCore)
local TOPBase = require(script.Parent.TOPBase)
local alloc, sample, clampByte, smoothstep = TOPBase.alloc, TOPBase.sample, TOPBase.clampByte, TOPBase.smoothstep
local TOPPaletteFilters = {}

TDCore.registerOperator('TOP', 'lighttunnel', {
	defaults = {radius = 0.45, cx = 0, cy = 0},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state,'out',ctx.width,ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state,'out',w,h)
		local maxR, cx, cy = math.max(0.02, op:par('radius',0.45)), op:par('cx',0), op:par('cy',0)
		local aspect, invA, oB, invW, invH = w/h, h/w, out.data, 1/w, 1/h
		for y = 0, h - 1 do
			local ny0, rowOff = 2*((y+0.5)*invH)-1 + cy, y*w*4
			for x = 0, w - 1 do
				local nx = (2*((x+0.5)*invW)-1)*aspect + cx
				local r = math.min(maxR, math.sqrt(nx*nx+ny0*ny0)); local phi = math.atan2(ny0, nx)
				local rr,gg,bb,aa = sample(src, ((r*math.cos(phi)-cx)*invA)*0.5+0.5, (r*math.sin(phi)-cy)*0.5+0.5, 'hold'); local i = rowOff + x*4
				buffer.writeu8(oB,i,clampByte(rr)); buffer.writeu8(oB,i+1,clampByte(gg)); buffer.writeu8(oB,i+2,clampByte(bb)); buffer.writeu8(oB,i+3,clampByte(aa))
			end
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'dent', {
	defaults = {widthMin=0, widthMax=0.7, cx=0, cy=0},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state,'out',ctx.width,ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state,'out',w,h)
		local w0, w1, cx, cy, oB, invW, invH = op:par('widthMin',0), op:par('widthMax',0.7), op:par('cx',0), op:par('cy',0), out.data, 1/w, 1/h
		for y = 0, h - 1 do
			local ny = 2*((y+0.5)*invH)-1; local ay = math.abs(ny)
			local ty, rowOff = ((ny>=0) and 1 or -1)*(0.5*ay+0.5*smoothstep(w0,w1,ay+cy)*ay)*0.5+0.5, y*w*4
			for x = 0, w - 1 do
				local nx = 2*((x+0.5)*invW)-1; local ax = math.abs(nx)
				local tx = ((nx>=0) and 1 or -1)*(0.5*ax+0.5*smoothstep(w0,w1,ax+cx)*ax)*0.5+0.5
				local r,g,b,a = sample(src, tx, ty, 'hold'); local i = rowOff + x*4
				buffer.writeu8(oB,i,clampByte(r)); buffer.writeu8(oB,i+1,clampByte(g)); buffer.writeu8(oB,i+2,clampByte(b)); buffer.writeu8(oB,i+3,clampByte(a))
			end
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'cartesiantopolar', {defaults = {mode = 'cartesianToPolar'}, cook = function(op, ctx) return TDCore.getOperatorDef('TOP', 'projection').cook(op, ctx) end})
TDCore.registerOperator('TOP', 'pixelate', {
	defaults = {pixelSize = 6},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state,'out',ctx.width,ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state,'out',w,h)
		local ps, sB, oB = math.max(1, math.floor(op:par('pixelSize',6))), src.data, out.data
		for y = 0, h - 1 do
			local sy, rowOff = math.floor(y/ps)*ps, y*w*4
			for x = 0, w - 1 do buffer.writeu32(oB, rowOff + x*4, buffer.readu32(sB, (sy*w + math.floor(x/ps)*ps)*4)) end
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'pointillize', {
	defaults = {cellSize = 8, dotScale = 0.85},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state,'out',ctx.width,ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state,'out',w,h)
		local cs, ds = math.max(2, math.floor(op:par('cellSize',8))), op:par('dotScale',0.85); local half, sB, oB = cs*0.5, src.data, out.data
		for y = 0, h - 1 do
			local cy = math.floor(y/cs)*cs + half; local dy, rowOff = (y+0.5-cy)/half, y*w*4
			for x = 0, w - 1 do
				local cx = math.floor(x/cs)*cs + half; local dx, i = (x+0.5-cx)/half, rowOff + x*4
				if (dx*dx+dy*dy) <= (ds*ds) then buffer.writeu32(oB, i, buffer.readu32(sB, (math.clamp(math.floor(cy),0,h-1)*w + math.clamp(math.floor(cx),0,w-1))*4))
				else buffer.writeu32(oB, i, 0xFF000000) end
			end
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'dilate', {
	defaults = {radius = 1, erode = false},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state,'out',ctx.width,ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state,'out',w,h)
		local rad, er, sB, oB = math.clamp(math.floor(op:par('radius',1)),1,4), op:par('erode',false), src.data, out.data
		for y = 0, h - 1 do
			local rowOff = y*w*4
			for x = 0, w - 1 do
				local br, bg, bb = er and 255 or 0, er and 255 or 0, er and 255 or 0
				for dy = -rad, rad do local sy = math.clamp(y+dy,0,h-1)
					for dx = -rad, rad do
						local i = (sy*w + math.clamp(x+dx,0,w-1))*4; local r,g,b = buffer.readu8(sB,i), buffer.readu8(sB,i+1), buffer.readu8(sB,i+2)
						if er then br=math.min(br,r); bg=math.min(bg,g); bb=math.min(bb,b) else br=math.max(br,r); bg=math.max(bg,g); bb=math.max(bb,b) end
					end
				end
				local idx = rowOff + x*4; buffer.writeu8(oB,idx,br); buffer.writeu8(oB,idx+1,bg); buffer.writeu8(oB,idx+2,bb); buffer.writeu8(oB,idx+3,255)
			end
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'rgbadelay', {
	defaults = {rDelay=0, gDelay=4, bDelay=8, maxFrames=16},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state,'out',ctx.width,ctx.height) end
		local w, h = src.width, src.height; local maxF = math.clamp(math.floor(op:par('maxFrames',16)),2,32)
		local ring = op.state.ring or {}; op.state.ring = ring; local head = ((op.state.head or 0) % maxF) + 1; op.state.head = head
		local cur = alloc(op.state, 'd_'..head, w, h); buffer.copy(cur.data, 0, src.data, 0); ring[head] = cur
		local n = #ring
		local function pick(d) return ring[((head - 1 - math.clamp(math.floor(d), 0, n-1)) % n) + 1] or cur end
		local rB, gB, bB = pick(op:par('rDelay',0)).data, pick(op:par('gDelay',4)).data, pick(op:par('bDelay',8)).data
		local out = alloc(op.state, 'out', w, h); local oB = out.data
		for i = 0, (w*h-1)*4, 4 do
			buffer.writeu8(oB,i,buffer.readu8(rB,i)); buffer.writeu8(oB,i+1,buffer.readu8(gB,i+1)); buffer.writeu8(oB,i+2,buffer.readu8(bB,i+2)); buffer.writeu8(oB,i+3,buffer.readu8(cur.data,i+3))
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'rgbcontrast', {
	defaults = {rContrast=1.2, gContrast=1.0, bContrast=1.2},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state,'out',ctx.width,ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state,'out',w,h)
		local rc, gc, bc, sB, oB, k = op:par('rContrast',1.2), op:par('gContrast',1), op:par('bContrast',1.2), src.data, out.data, 1/255
		for i = 0, (w*h-1)*4, 4 do
			buffer.writeu8(oB,i,clampByte((buffer.readu8(sB,i)*k-0.5)*rc+0.5)); buffer.writeu8(oB,i+1,clampByte((buffer.readu8(sB,i+1)*k-0.5)*gc+0.5))
			buffer.writeu8(oB,i+2,clampByte((buffer.readu8(sB,i+2)*k-0.5)*bc+0.5)); buffer.writeu8(oB,i+3,buffer.readu8(sB,i+3))
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'changecolor', {
	defaults = {fromColor={1,0,0}, toColor={0,1,1}, tolerance=0.25},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state,'out',ctx.width,ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state,'out',w,h)
		local fc, tc, tol, sB, oB, k = op:par('fromColor',{1,0,0}), op:par('toColor',{0,1,1}), math.max(0.01, op:par('tolerance',0.25)), src.data, out.data, 1/255
		for i = 0, (w*h-1)*4, 4 do
			local r, g, b = buffer.readu8(sB,i)*k, buffer.readu8(sB,i+1)*k, buffer.readu8(sB,i+2)*k
			local m = 1 - math.clamp(math.sqrt((r-fc[1])^2+(g-fc[2])^2+(b-fc[3])^2)/tol, 0, 1)
			buffer.writeu8(oB,i,clampByte(r+(tc[1]-r)*m)); buffer.writeu8(oB,i+1,clampByte(g+(tc[2]-g)*m)); buffer.writeu8(oB,i+2,clampByte(b+(tc[3]-b)*m)); buffer.writeu8(oB,i+3,buffer.readu8(sB,i+3))
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'projectorblend', {
	defaults = {leftSoft=0.12, rightSoft=0.12, topSoft=0, bottomSoft=0, gamma=1.8},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state,'out',ctx.width,ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state,'out',w,h)
		local ls, rs, ts, bs, gm, sB, oB, invW, invH = op:par('leftSoft',0.12), op:par('rightSoft',0.12), op:par('topSoft',0), op:par('bottomSoft',0), op:par('gamma',1.8), src.data, out.data, 1/w, 1/h
		for y = 0, h - 1 do
			local v, fy = (y+0.5)*invH, 1
			if ts > 0 and v < ts then fy *= (v/ts)^gm end; if bs > 0 and (1-v) < bs then fy *= ((1-v)/bs)^gm end
			local rowOff = y*w*4
			for x = 0, w - 1 do
				local u, fx = (x+0.5)*invW, fy
				if ls > 0 and u < ls then fx *= (u/ls)^gm end; if rs > 0 and (1-u) < rs then fx *= ((1-u)/rs)^gm end
				local i = rowOff + x*4
				buffer.writeu8(oB,i,math.floor(buffer.readu8(sB,i)*fx)); buffer.writeu8(oB,i+1,math.floor(buffer.readu8(sB,i+1)*fx))
				buffer.writeu8(oB,i+2,math.floor(buffer.readu8(sB,i+2)*fx)); buffer.writeu8(oB,i+3,buffer.readu8(sB,i+3))
			end
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'stoner', {defaults = {tl={0,0},tr={1,0},bl={0,1},br={1,1}}, cook = function(op, ctx) return TDCore.getOperatorDef('TOP','cornerpin').cook(op, ctx) end})
TDCore.registerOperator('TOP', 'colorthreshold', {defaults = {threshold=0.5,softness=0.05}, cook = function(op, ctx) return TDCore.getOperatorDef('TOP','threshold').cook(op, ctx) end})
TDCore.registerOperator('TOP', 'changetocolor', {defaults = {fromColor={1,0,0},toColor={0,1,1},tolerance=0.25}, cook = function(op, ctx) return TDCore.getOperatorDef('TOP','changecolor').cook(op, ctx) end})
TDCore.registerOperator('TOP', 'hsvblur', {defaults = {size=3}, cook = function(op, ctx) return TDCore.getOperatorDef('TOP','blur').cook(op, ctx) end})
TDCore.registerOperator('TOP', 'rgbablur', {defaults = {size=3}, cook = function(op, ctx) return TDCore.getOperatorDef('TOP','blur').cook(op, ctx) end})
TDCore.registerOperator('TOP', 'feedbackedge', {defaults = {strength=2}, cook = function(op, ctx) return TDCore.getOperatorDef('TOP','edge').cook(op, ctx) end})
TDCore.registerOperator('TOP', 'pixelrelocator', {defaults = {weightX=0.2,weightY=0.2}, cook = function(op, ctx) return TDCore.getOperatorDef('TOP','displace').cook(op, ctx) end})
return TOPPaletteFilters
