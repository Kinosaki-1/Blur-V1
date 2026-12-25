--!native
--[[ visual engine TOP (2D image/shader) operator module : TOPTransform , runs on pixel buffers (--!native) for live stage displays ]]
local TDCore = require(script.Parent.Parent.TDCore)
local TOPBase = require(script.Parent.TOPBase)
local alloc, sample, clampByte = TOPBase.alloc, TOPBase.sample, TOPBase.clampByte
local TOPTransform = {}

TDCore.registerOperator('TOP', 'transform', {
	defaults = {tx = 0, ty = 0, rotate = 0, sx = 1, sy = 1, extend = 'zero'},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state, 'out', ctx.width, ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state, 'out', w, h)
		local tx, ty, rot = op:par('tx',0), op:par('ty',0), math.rad(-op:par('rotate',0))
		local invSx, invSy, ext = 1/math.max(0.001, op:par('sx',1)), 1/math.max(0.001, op:par('sy',1)), op:par('extend','zero')
		local cr, sr, oB, invW, invH = math.cos(rot), math.sin(rot), out.data, 1/w, 1/h
		for y = 0, h - 1 do
			local dy, rowOff = (y+0.5)*invH - 0.5 - ty, y*w*4
			for x = 0, w - 1 do
				local dx = (x+0.5)*invW - 0.5 - tx
				local r,g,b,a = sample(src, (dx*cr - dy*sr)*invSx + 0.5, (dx*sr + dy*cr)*invSy + 0.5, ext); local i = rowOff + x*4
				buffer.writeu8(oB,i,clampByte(r)); buffer.writeu8(oB,i+1,clampByte(g)); buffer.writeu8(oB,i+2,clampByte(b)); buffer.writeu8(oB,i+3,clampByte(a))
			end
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'cornerpin', {
	defaults = {tl={0,0}, tr={1,0}, bl={0,1}, br={1,1}, extend='zero'},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state, 'out', ctx.width, ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state, 'out', w, h)
		local tl, tr, bl, br, ext = op:par('tl',{0,0}), op:par('tr',{1,0}), op:par('bl',{0,1}), op:par('br',{1,1}), op:par('extend','zero')
		local oB, invW, invH = out.data, 1/w, 1/h
		for y = 0, h - 1 do
			local v, rowOff = (y+0.5)*invH, y*w*4
			for x = 0, w - 1 do
				local u = (x+0.5)*invW
				local su = (1-u)*(1-v)*tl[1] + u*(1-v)*tr[1] + (1-u)*v*bl[1] + u*v*br[1]
				local sv = (1-u)*(1-v)*tl[2] + u*(1-v)*tr[2] + (1-u)*v*bl[2] + u*v*br[2]
				local r,g,b,a = sample(src, su, sv, ext); local i = rowOff + x*4
				buffer.writeu8(oB,i,clampByte(r)); buffer.writeu8(oB,i+1,clampByte(g)); buffer.writeu8(oB,i+2,clampByte(b)); buffer.writeu8(oB,i+3,clampByte(a))
			end
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'crop', {
	defaults = {left=0, right=1, bottom=0, top=1},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state, 'out', ctx.width, ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state, 'out', w, h)
		local l, rX, bY, tY, oB, invW, invH = op:par('left',0), op:par('right',1), op:par('bottom',0), op:par('top',1), out.data, 1/w, 1/h
		for y = 0, h - 1 do
			local sv, rowOff = bY + ((y+0.5)*invH)*(tY-bY), y*w*4
			for x = 0, w - 1 do
				local r,g,b,a = sample(src, l + ((x+0.5)*invW)*(rX-l), sv, 'zero'); local i = rowOff + x*4
				buffer.writeu8(oB,i,clampByte(r)); buffer.writeu8(oB,i+1,clampByte(g)); buffer.writeu8(oB,i+2,clampByte(b)); buffer.writeu8(oB,i+3,clampByte(a))
			end
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'flip', {
	defaults = {flipX = true, flipY = false},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state, 'out', ctx.width, ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state, 'out', w, h)
		local fx, fy, sB, oB = op:par('flipX',true), op:par('flipY',false), src.data, out.data
		for y = 0, h - 1 do
			local sy, rowOff = fy and (h - 1 - y) or y, y * w * 4
			for x = 0, w - 1 do buffer.writeu32(oB, rowOff + x*4, buffer.readu32(sB, (sy*w + (fx and (w-1-x) or x))*4)) end
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'mirror', {
	defaults = {axis = 'both'},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state, 'out', ctx.width, ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state, 'out', w, h)
		local axis, oB, invW, invH = op:par('axis','both'), out.data, 1/w, 1/h
		for y = 0, h - 1 do
			local v, rowOff = (y+0.5)*invH, y*w*4
			local sv = (axis=='y' or axis=='both') and ((v>0.5) and (1-v) or v) or v
			for x = 0, w - 1 do
				local u = (x+0.5)*invW
				local su = (axis=='x' or axis=='both') and ((u>0.5) and (1-u) or u) or u
				if axis == 'kaleidoscope' then
					local dx, dy = u - 0.5, v - 0.5; local rad = math.sqrt(dx*dx+dy*dy)
					local ang = math.abs((math.atan2(dy, dx) % (math.pi/3)) - (math.pi/6))
					su, sv = 0.5 + math.cos(ang)*rad, 0.5 + math.sin(ang)*rad
				end
				local r,g,b,a = sample(src, su, sv, 'mirror'); local i = rowOff + x*4
				buffer.writeu8(oB,i,clampByte(r)); buffer.writeu8(oB,i+1,clampByte(g)); buffer.writeu8(oB,i+2,clampByte(b)); buffer.writeu8(oB,i+3,clampByte(a))
			end
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'tile', {
	defaults = {repeatX = 2, repeatY = 2, reflectX = false, reflectY = false},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state, 'out', ctx.width, ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state, 'out', w, h)
		local rx, ry, ext = math.max(0.1, op:par('repeatX',2)), math.max(0.1, op:par('repeatY',2)), (op:par('reflectX',false) or op:par('reflectY',false)) and 'mirror' or 'repeat'
		local oB, invW, invH = out.data, 1/w, 1/h
		for y = 0, h - 1 do
			local sv, rowOff = ((y+0.5)*invH)*ry, y*w*4
			for x = 0, w - 1 do
				local r,g,b,a = sample(src, ((x+0.5)*invW)*rx, sv, ext); local i = rowOff + x*4
				buffer.writeu8(oB,i,clampByte(r)); buffer.writeu8(oB,i+1,clampByte(g)); buffer.writeu8(oB,i+2,clampByte(b)); buffer.writeu8(oB,i+3,clampByte(a))
			end
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'displace', {
	defaults = {weightX = 0.15, weightY = 0.15, extend = 'repeat'},
	cook = function(op, ctx)
		local src, disp = op:getInput(1), op:getInput(2); if not src then return alloc(op.state,'out',ctx.width,ctx.height) end; if not disp then return src end
		local w, h = src.width, src.height; local out = alloc(op.state, 'out', w, h)
		local wx, wy, ext, oB, invW, invH = op:par('weightX',0.15), op:par('weightY',0.15), op:par('extend','repeat'), out.data, 1/w, 1/h
		for y = 0, h - 1 do
			local v, rowOff = (y+0.5)*invH, y*w*4
			for x = 0, w - 1 do
				local u = (x+0.5)*invW; local dr, dg = sample(disp, u, v, 'hold')
				local r,g,b,a = sample(src, u+(dr-0.5)*2*wx, v+(dg-0.5)*2*wy, ext); local i = rowOff + x*4
				buffer.writeu8(oB,i,clampByte(r)); buffer.writeu8(oB,i+1,clampByte(g)); buffer.writeu8(oB,i+2,clampByte(b)); buffer.writeu8(oB,i+3,clampByte(a))
			end
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'lensdistort', {
	defaults = {k1 = 0.35, k2 = 0, extend = 'zero'},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state,'out',ctx.width,ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state, 'out', w, h)
		local k1, k2, ext, oB, invW, invH = op:par('k1',0.35), op:par('k2',0), op:par('extend','zero'), out.data, 1/w, 1/h
		for y = 0, h - 1 do
			local dy, rowOff = (y+0.5)*invH*2 - 1, y*w*4
			for x = 0, w - 1 do
				local dx = (x+0.5)*invW*2 - 1; local r2 = dx*dx+dy*dy; local f = 1 + k1*r2 + k2*r2*r2
				local r,g,b,a = sample(src, (dx*f)*0.5+0.5, (dy*f)*0.5+0.5, ext); local i = rowOff + x*4
				buffer.writeu8(oB,i,clampByte(r)); buffer.writeu8(oB,i+1,clampByte(g)); buffer.writeu8(oB,i+2,clampByte(b)); buffer.writeu8(oB,i+3,clampByte(a))
			end
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'projection', {
	defaults = {mode = 'cartesianToPolar'},
	cook = function(op, ctx)
		local src = op:getInput(1); if not src then return alloc(op.state,'out',ctx.width,ctx.height) end
		local w, h = src.width, src.height; local out = alloc(op.state, 'out', w, h); local m, oB, invW, invH = op:par('mode','cartesianToPolar'), out.data, 1/w, 1/h
		for y = 0, h - 1 do
			local v, rowOff = (y+0.5)*invH, y*w*4
			for x = 0, w - 1 do
				local u, su, sv = (x+0.5)*invW, 0, 0
				if m == 'polarToCartesian' then local a = u*math.pi*2; su, sv = 0.5+math.cos(a)*v*0.5, 0.5+math.sin(a)*v*0.5
				else local dx, dy = (u-0.5)*2, (v-0.5)*2; su = math.atan2(dy,dx)/(math.pi*2)+0.5; sv = math.min(1, math.sqrt(dx*dx+dy*dy)) end
				local r,g,b,a = sample(src, su, sv, 'repeat'); local i = rowOff + x*4
				buffer.writeu8(oB,i,clampByte(r)); buffer.writeu8(oB,i+1,clampByte(g)); buffer.writeu8(oB,i+2,clampByte(b)); buffer.writeu8(oB,i+3,clampByte(a))
			end
		end
		return out
	end,
})
TDCore.registerOperator('TOP', 'remap', {
	defaults = {extend = 'repeat'},
	cook = function(op, ctx)
		local src, uv = op:getInput(1), op:getInput(2); if not src then return alloc(op.state,'out',ctx.width,ctx.height) end; if not uv then return src end
		local w, h = src.width, src.height; local out = alloc(op.state, 'out', w, h); local ext, oB, invW, invH = op:par('extend','repeat'), out.data, 1/w, 1/h
		for y = 0, h - 1 do
			local v, rowOff = (y+0.5)*invH, y*w*4
			for x = 0, w - 1 do
				local su, sv = sample(uv, (x+0.5)*invW, v, 'hold')
				local r,g,b,a = sample(src, su, sv, ext); local i = rowOff + x*4
				buffer.writeu8(oB,i,clampByte(r)); buffer.writeu8(oB,i+1,clampByte(g)); buffer.writeu8(oB,i+2,clampByte(b)); buffer.writeu8(oB,i+3,clampByte(a))
			end
		end
		return out
	end,
})
local function cookResize(op, ctx)
	local src = op:getInput(1); local tw, th = op:par('width',ctx.width), op:par('height',ctx.height)
	local out = alloc(op.state, 'out', tw, th); if not src then return out end
	local oB, invW, invH = out.data, 1/tw, 1/th
	for y = 0, th - 1 do
		local v, rowOff = (y+0.5)*invH, y*tw*4
		for x = 0, tw - 1 do
			local r,g,b,a = sample(src, (x+0.5)*invW, v, 'hold'); local i = rowOff + x*4
			buffer.writeu8(oB,i,clampByte(r)); buffer.writeu8(oB,i+1,clampByte(g)); buffer.writeu8(oB,i+2,clampByte(b)); buffer.writeu8(oB,i+3,clampByte(a))
		end
	end
	return out
end
TDCore.registerOperator('TOP', 'fit', {defaults = {}, cook = cookResize})
TDCore.registerOperator('TOP', 'resolution', {defaults = {}, cook = cookResize})
TDCore.registerOperator('TOP', 'pointtransform', {defaults = {tx=0,ty=0,tz=0,scale=1}, cook = function(op, ctx) return op:getInput(1) or alloc(op.state,'out',ctx.width,ctx.height) end})
local TDColors = require(script.Parent.Parent.TDColors)

local function cookRender3D(op, ctx)
	local w, h = ctx.width, ctx.height
	local out = alloc(op.state, 'out', w, h)
	local oB = out.data

	local totalPx = w * h
	local zBuf = op.state.zBuf
	if not zBuf or #zBuf ~= totalPx then
		zBuf = table.create(totalPx, 1e9)
		op.state.zBuf = zBuf
	else
		for i = 1, totalPx do zBuf[i] = 1e9 end
	end
	local clearTmpl = op.state.clearTmpl
	if not clearTmpl or buffer.len(clearTmpl) ~= totalPx * 4 then
		clearTmpl = buffer.create(totalPx * 4)
		for i = 0, totalPx - 1 do buffer.writeu32(clearTmpl, i * 4, 0xFF000000) end
		op.state.clearTmpl = clearTmpl
	end
	buffer.copy(oB, 0, clearTmpl, 0)

	local camDist = math.max(3, op:par('camDist', 15))
	local fov = math.clamp(op:par('fov', 56), 20, 110)
	local txO, tyO, tzO = op:par('tx', 0), op:par('ty', 0), op:par('tz', 0)
	local sc3D = math.max(0.1, op:par('scale', 1.0))
	local rotY = math.rad(op:par('ry', 0) + ctx.time * op:par('rotSpeedY', 28))
	local rotX = math.rad(op:par('rx', 18) + math.sin(ctx.time * 0.65) * op:par('rotSpeedX', 14))
	local style = tostring(op:par('style', 'shadedWire'))
	local baseHue = ((op:par('hue', 195) + ctx.time * op:par('hueShift', 18)) % 360) / 360
	local ptSize = math.clamp(op:par('pointSize', 2.8), 1.0, 8.0)

	local cy, sy = math.cos(rotY), math.sin(rotY)
	local cxR, sxR = math.cos(rotX), math.sin(rotX)
	local halfW, halfH = w * 0.5, h * 0.5
	local fovScale = halfH / math.tan(math.rad(fov) * 0.5)

	local function projectPt(px, py, pz)
		px *= sc3D; py *= sc3D; pz *= sc3D
		local x1 = px * cy + pz * sy
		local z1 = -px * sy + pz * cy
		local y2 = py * cxR - z1 * sxR
		local z2 = py * sxR + z1 * cxR
		local vx, vy, vz = x1 + txO, y2 + tyO, z2 + camDist - tzO
		if vz < 0.6 then return nil end
		local invZ = fovScale / vz
		return halfW + vx * invZ, halfH - vy * invZ, vz, vx, vy, vz
	end

	local function drawLine3D(x0, y0, z0, x1, y1, z1, cr, cg, cb, additive)
		local dx, dy = x1 - x0, y1 - y0
		local steps = math.max(1, math.ceil(math.max(math.abs(dx), math.abs(dy))))
		if steps > 240 then steps = 240 end
		local invS = 1 / steps
		for s = 0, steps do
			local t = s * invS
			local px = math.floor(x0 + dx * t + 0.5)
			local py = math.floor(y0 + dy * t + 0.5)
			if px >= 0 and px < w and py >= 0 and py < h then
				local pz = z0 + (z1 - z0) * t - 0.12
				local zIdx = py * w + px + 1
				local bi = (py * w + px) * 4
				if additive then
					local att = math.clamp(camDist / math.max(1, pz + 0.12), 0.3, 1.35)
					buffer.writeu8(oB, bi, math.min(255, buffer.readu8(oB, bi) + clampByte(cr * att)))
					buffer.writeu8(oB, bi + 1, math.min(255, buffer.readu8(oB, bi + 1) + clampByte(cg * att)))
					buffer.writeu8(oB, bi + 2, math.min(255, buffer.readu8(oB, bi + 2) + clampByte(cb * att)))
				elseif pz <= zBuf[zIdx] then
					zBuf[zIdx] = pz
					buffer.writeu8(oB, bi, clampByte(cr))
					buffer.writeu8(oB, bi + 1, clampByte(cg))
					buffer.writeu8(oB, bi + 2, clampByte(cb))
				end
			end
		end
	end

	local lx, ly, lz = 0.45, 0.72, -0.52
	local wireR, wireG, wireB = TDColors.hsvToRgb((baseHue + 0.04) % 1, 0.75, 1.0)

	local function renderInput(inp)
		if type(inp) ~= 'table' then return end
		if inp.kind == 'geometry' and inp.mesh then inp = inp.mesh end

		if inp.positions and #inp.positions > 0 then
			local pos = inp.positions
			local nV = #pos
			local sxA, syA, szA = table.create(nV), table.create(nV), table.create(nV)
			local vxA, vyA, vzA = table.create(nV), table.create(nV), table.create(nV)
			for i = 1, nV do
				local p = pos[i]
				local sx, syP, sz, vx, vy, vz = projectPt(p[1], p[2], p[3])
				sxA[i], syA[i], szA[i], vxA[i], vyA[i], vzA[i] = sx, syP, sz, vx, vy, vz
			end

			local tris = inp.triangles
			if tris and #tris > 0 then
				local drawFill = (style ~= 'wireframe')
				local drawWire = (style == 'shadedWire' or style == 'wireframe')
				local isHolo = (style == 'holoMesh')

				for ti = 1, #tris do
					local t = tris[ti]
					local i1, i2, i3 = t[1], t[2], t[3]
					local x1, y1, z1 = sxA[i1], syA[i1], szA[i1]
					local x2, y2, z2 = sxA[i2], syA[i2], szA[i2]
					local x3, y3, z3 = sxA[i3], syA[i3], szA[i3]
					if x1 and x2 and x3 then

						local e1x, e1y, e1z = vxA[i2] - vxA[i1], vyA[i2] - vyA[i1], vzA[i2] - vzA[i1]
						local e2x, e2y, e2z = vxA[i3] - vxA[i1], vyA[i3] - vyA[i1], vzA[i3] - vzA[i1]
						local nx = e1y * e2z - e1z * e2y
						local ny = e1z * e2x - e1x * e2z
						local nz = e1x * e2y - e1y * e2x
						local nLen = math.sqrt(nx * nx + ny * ny + nz * nz)
						if nLen > 1e-6 then
							nx /= nLen; ny /= nLen; nz /= nLen
							if nz > 0 then nx = -nx; ny = -ny; nz = -nz end
						else
							nx, ny, nz = 0, 0, -1
						end

						if drawFill then
							local diff = math.max(0, nx * lx + ny * ly + nz * lz)
							local rim = (1 - math.clamp(-nz, 0, 1)) ^ 2.1
							local spec = math.max(0, (nx * 0.25 + ny * 0.45 - nz * 0.85)) ^ 10
							local triHue = (baseHue + (ny * 0.14) + (nx * 0.08)) % 1
							local br, bg, bb = TDColors.hsvToRgb(triHue, isHolo and 0.85 or 0.78, isHolo and 0.9 or 0.92)
							local shade = 0.16 + diff * 0.72
							local fr = br * shade + rim * 0.55 + spec * 0.45
							local fg = bg * shade + rim * 0.75 + spec * 0.45
							local fb = bb * shade + rim * 0.95 + spec * 0.55

							local area = (x2 - x1) * (y3 - y1) - (y2 - y1) * (x3 - x1)
							if math.abs(area) > 0.05 then
								local invA = 1 / area
								local minX = math.max(0, math.floor(math.min(x1, x2, x3)))
								local maxX = math.min(w - 1, math.ceil(math.max(x1, x2, x3)))
								local minY = math.max(0, math.floor(math.min(y1, y2, y3)))
								local maxY = math.min(h - 1, math.ceil(math.max(y1, y2, y3)))
								local frB, fgB, fbB = clampByte(fr), clampByte(fg), clampByte(fb)
								for py = minY, maxY do
									local pyC = py + 0.5
									local rowBase = py * w
									for px = minX, maxX do
										local pxC = px + 0.5
										local w1 = ((x2 - pxC) * (y3 - pyC) - (y2 - pyC) * (x3 - pxC)) * invA
										local w2 = ((x3 - pxC) * (y1 - pyC) - (y3 - pyC) * (x1 - pxC)) * invA
										local w3 = 1 - w1 - w2
										if w1 >= -0.001 and w2 >= -0.001 and w3 >= -0.001 then
											local pz = w1 * z1 + w2 * z2 + w3 * z3
											local zIdx = rowBase + px + 1
											local bi = (rowBase + px) * 4
											if isHolo then
												buffer.writeu8(oB, bi, math.min(255, buffer.readu8(oB, bi) + math.floor(frB * 0.35)))
												buffer.writeu8(oB, bi + 1, math.min(255, buffer.readu8(oB, bi + 1) + math.floor(fgB * 0.35)))
												buffer.writeu8(oB, bi + 2, math.min(255, buffer.readu8(oB, bi + 2) + math.floor(fbB * 0.35)))
											elseif pz < zBuf[zIdx] then
												zBuf[zIdx] = pz
												buffer.writeu8(oB, bi, frB)
												buffer.writeu8(oB, bi + 1, fgB)
												buffer.writeu8(oB, bi + 2, fbB)
											end
										end
									end
								end
							end
						end

						if drawWire then
							local isWireOnly = (style == 'wireframe')
							drawLine3D(x1, y1, z1, x2, y2, z2, wireR, wireG, wireB, isWireOnly)
							drawLine3D(x2, y2, z2, x3, y3, z3, wireR, wireG, wireB, isWireOnly)
						end
					end
				end
			else

				for i = 1, nV - 1 do
					if sxA[i] and sxA[i + 1] then
						drawLine3D(sxA[i], syA[i], szA[i], sxA[i + 1], syA[i + 1], szA[i + 1], wireR, wireG, wireB, true)
					end
				end
			end
		end

		if inp.px and inp.count and inp.count > 0 then
			local nP = inp.count
			for i = 1, nP do
				local sx, syP, sz = projectPt(inp.px[i], inp.py[i], inp.pz[i])
				if sx then
					local depthScale = camDist / math.max(1.2, sz)
					local rad = math.clamp(ptSize * depthScale, 1.1, 6.5)
					local att = math.clamp(depthScale * 0.95, 0.25, 1.4)
					local pr = (inp.r and inp.r[i] or 0.4) * att
					local pg = (inp.g and inp.g[i] or 0.85) * att
					local pb = (inp.b and inp.b[i] or 1.0) * att
					local rCeil = math.ceil(rad)
					local cxI, cyI = math.floor(sx + 0.5), math.floor(syP + 0.5)
					local minX, maxX = math.max(0, cxI - rCeil), math.min(w - 1, cxI + rCeil)
					local minY, maxY = math.max(0, cyI - rCeil), math.min(h - 1, cyI + rCeil)
					local invR = 1 / math.max(0.5, rad)
					for py = minY, maxY do
						local dy = (py + 0.5) - syP
						local rowOff = py * w
						for px = minX, maxX do
							local dx = (px + 0.5) - sx
							local d = math.sqrt(dx * dx + dy * dy) * invR
							if d < 1.0 then
								local fall = (1 - d)
								fall = fall * fall
								local bi = (rowOff + px) * 4
								buffer.writeu8(oB, bi, math.min(255, buffer.readu8(oB, bi) + clampByte(pr * fall)))
								buffer.writeu8(oB, bi + 1, math.min(255, buffer.readu8(oB, bi + 1) + clampByte(pg * fall)))
								buffer.writeu8(oB, bi + 2, math.min(255, buffer.readu8(oB, bi + 2) + clampByte(pb * fall)))
							end
						end
					end
				end
			end
		end
	end

	renderInput(op:getInput(1))
	renderInput(op:getInput(2))
	return out
end

for _, rName in ipairs({'render', 'renderpass', 'renderselect', 'rendersimple', 'prefiltermap'}) do
	TDCore.registerOperator('TOP', rName, {
		defaults = {camDist = 14, fov = 56, scale = 1.0, tx = 0, ty = 0, tz = 0, rx = 18, ry = 0, rotSpeedY = 28, rotSpeedX = 14, style = 'shadedWire', hue = 195, hueShift = 18, pointSize = 2.8},
		cook = cookRender3D,
	})
end
return TOPTransform
