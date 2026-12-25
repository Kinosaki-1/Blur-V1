--!native
--[[ visual engine TOP (2D image/shader) operator module : TOPGenerators , runs on pixel buffers (--!native) for live stage displays ]]
local TDCore = require(script.Parent.Parent.TDCore)
local TDColors = require(script.Parent.Parent.TDColors)
local TOPBase = require(script.Parent.TOPBase)
local alloc, clampByte = TOPBase.alloc, TOPBase.clampByte
local TOPGenerators = {}

local FONT_5X7 = {
	A={0x0E,0x11,0x11,0x1F,0x11,0x11,0x11}, B={0x1E,0x11,0x11,0x1E,0x11,0x11,0x1E}, C={0x0E,0x11,0x10,0x10,0x10,0x11,0x0E},
	D={0x1E,0x11,0x11,0x11,0x11,0x11,0x1E}, E={0x1F,0x10,0x10,0x1E,0x10,0x10,0x1F}, F={0x1F,0x10,0x10,0x1E,0x10,0x10,0x10},
	G={0x0E,0x11,0x10,0x17,0x11,0x11,0x0E}, H={0x11,0x11,0x11,0x1F,0x11,0x11,0x11}, I={0x0E,0x04,0x04,0x04,0x04,0x04,0x0E},
	J={0x07,0x02,0x02,0x02,0x12,0x12,0x0C}, K={0x11,0x12,0x14,0x18,0x14,0x12,0x11}, L={0x10,0x10,0x10,0x10,0x10,0x10,0x1F},
	M={0x11,0x1B,0x15,0x11,0x11,0x11,0x11}, N={0x11,0x19,0x15,0x13,0x11,0x11,0x11}, O={0x0E,0x11,0x11,0x11,0x11,0x11,0x0E},
	P={0x1E,0x11,0x11,0x1E,0x10,0x10,0x10}, Q={0x0E,0x11,0x11,0x11,0x15,0x12,0x0D}, R={0x1E,0x11,0x11,0x1E,0x14,0x12,0x11},
	S={0x0F,0x10,0x10,0x0E,0x01,0x01,0x1E}, T={0x1F,0x04,0x04,0x04,0x04,0x04,0x04}, U={0x11,0x11,0x11,0x11,0x11,0x11,0x0E},
	V={0x11,0x11,0x11,0x11,0x11,0x0A,0x04}, W={0x11,0x11,0x11,0x11,0x15,0x1B,0x11}, X={0x11,0x11,0x0A,0x04,0x0A,0x11,0x11},
	Y={0x11,0x11,0x0A,0x04,0x04,0x04,0x04}, Z={0x1F,0x01,0x02,0x04,0x08,0x10,0x1F},
	['0']={0x0E,0x11,0x13,0x15,0x19,0x11,0x0E}, ['1']={0x04,0x0C,0x04,0x04,0x04,0x04,0x0E},
	['2']={0x0E,0x11,0x01,0x06,0x08,0x10,0x1F}, ['3']={0x1E,0x01,0x01,0x0E,0x01,0x01,0x1E},
	['4']={0x02,0x06,0x0A,0x12,0x1F,0x02,0x02}, ['5']={0x1F,0x10,0x1E,0x01,0x01,0x11,0x0E},
	['6']={0x0E,0x10,0x1E,0x11,0x11,0x11,0x0E}, ['7']={0x1F,0x01,0x02,0x04,0x08,0x08,0x08},
	['8']={0x0E,0x11,0x11,0x0E,0x11,0x11,0x0E}, ['9']={0x0E,0x11,0x11,0x0F,0x01,0x02,0x0C},
	[' ']={0,0,0,0,0,0,0}, ['!']={0x04,0x04,0x04,0x04,0x04,0x00,0x04}, ['.']={0,0,0,0,0,0x0C,0x0C}, ['-']={0,0,0,0x1F,0,0,0},
}

TDCore.registerOperator('TOP', 'constant', {
	defaults = {r = 0, g = 0, b = 0, a = 1},
	cook = function(op, ctx)
		local w, h = op:par('width', ctx.width), op:par('height', ctx.height)
		local out = alloc(op.state, 'out', w, h)
		local packed = bit32.bor(clampByte(op:par('r', 0)), bit32.lshift(clampByte(op:par('g', 0)), 8), bit32.lshift(clampByte(op:par('b', 0)), 16), bit32.lshift(clampByte(op:par('a', 1)), 24))
		local buf = out.data
		for i = 0, (w * h - 1) * 4, 4 do buffer.writeu32(buf, i, packed) end
		return out
	end,
})

TDCore.registerOperator('TOP', 'noise', {
	defaults = {type = 'simplex', period = 4.0, harmonics = 3, harmonicSpread = 2.0, harmonicGain = 0.5, exponent = 1.0, amp = 0.5, offset = 0.5, tx = 0, ty = 0, tz = 0, seed = 1, monochrome = true},
	cook = function(op, ctx)
		local w, h = op:par('width', ctx.width), op:par('height', ctx.height)
		local out = alloc(op.state, 'out', w, h)
		local nType, period = op:par('type', 'simplex'), math.max(0.05, op:par('period', 4.0))
		local harmonics = math.clamp(math.floor(op:par('harmonics', 3)), 1, 6)
		local spread, gain, exp = op:par('harmonicSpread', 2.0), op:par('harmonicGain', 0.5), op:par('exponent', 1.0)
		local amp, off = op:par('amp', 0.5), op:par('offset', 0.5)
		local tx, ty, tz = op:par('tx', 0), op:par('ty', 0), op:par('tz', ctx.time * 0.4)
		local seed, mono, buf, invW, invH = op:par('seed', 1) * 13.7, op:par('monochrome', true), out.data, 1 / w, 1 / h
		for y = 0, h - 1 do
			local ny, rowOff = (y * invH) * period + ty, y * w * 4
			for x = 0, w - 1 do
				local nx = (x * invW) * period + tx
				local valR, valG, valB = 0, 0, 0
				if nType == 'cellular' then
					valR = (TOPBase.cellular2D(nx, ny + tz) * 2 - 1) * amp + off; valG, valB = valR, valR
				elseif nType == 'random' then
					local h1 = math.sin((x + seed) * 12.9898 + (y + tz * 60) * 78.233) * 43758.5453
					valR = (h1 - math.floor(h1)) * amp + off; valG, valB = valR, valR
				elseif nType == 'stars' then
					local h1 = math.sin(math.floor(nx * 6) * 12.9898 + math.floor(ny * 6) * 78.233) * 43758.5453
					local f = h1 - math.floor(h1); valR = (f > 0.96) and ((f - 0.96) / 0.04) or 0; valG, valB = valR, valR
				elseif nType == 'alligator' then
					local v = 1 - TOPBase.cellular2D(nx, ny + tz); valR = (v * v) * amp + off; valG, valB = valR, valR
				else
					local sum, freq, weight = 0, 1, 1
					local octs = (nType == 'fbm' or nType == 'sparse') and harmonics or 1
					for _ = 1, octs do
						local n = math.noise(nx * freq + seed, ny * freq, tz * freq)
						if nType == 'sparse' then n = math.abs(n) * 2 - 1 end
						sum += n * weight; freq *= spread; weight *= gain
					end
					valR = sum * amp + off
					if exp ~= 1 then valR = math.clamp(valR, 0, 1) ^ exp end
					if mono then valG, valB = valR, valR
					else
						valG = math.noise(nx + 17.3 + seed, ny + 9.1, tz) * amp + off
						valB = math.noise(nx + 31.7 + seed, ny + 43.2, tz) * amp + off
					end
				end
				local idx = rowOff + x * 4
				buffer.writeu8(buf, idx, clampByte(valR)); buffer.writeu8(buf, idx+1, clampByte(valG)); buffer.writeu8(buf, idx+2, clampByte(valB)); buffer.writeu8(buf, idx+3, 255)
			end
		end
		return out
	end,
})

TDCore.registerOperator('TOP', 'ramp', {
	defaults = {type = 'horizontal', phase = 0, period = 1, colorA = {0, 0, 0}, colorB = {1, 1, 1}, stops = nil},
	cook = function(op, ctx)
		local w, h = op:par('width', ctx.width), op:par('height', ctx.height)
		local out = alloc(op.state, 'out', w, h)
		local rType, phase, period = op:par('type', 'horizontal'), op:par('phase', 0), math.max(0.01, op:par('period', 1))
		local cA, cB, stops = op:par('colorA', {0, 0, 0}), op:par('colorB', {1, 1, 1}), op:par('stops', nil)
		local buf, invW, invH = out.data, 1 / math.max(1, w - 1), 1 / math.max(1, h - 1)
		for y = 0, h - 1 do
			local v, rowOff = y * invH, y * w * 4
			for x = 0, w - 1 do
				local u = x * invW
				local t = (rType == 'vertical') and v or (rType == 'radial' and (math.atan2(v - 0.5, u - 0.5) / (math.pi * 2) + 0.5) or (rType == 'circular' and math.min(1, math.sqrt(((u-0.5)*2)^2 + ((v-0.5)*2)^2)) or u))
				t = (t * period + phase) % 1
				local r, g, b = cA[1] + (cB[1]-cA[1])*t, cA[2] + (cB[2]-cA[2])*t, cA[3] + (cB[3]-cA[3])*t
				local idx = rowOff + x * 4
				buffer.writeu8(buf, idx, clampByte(r)); buffer.writeu8(buf, idx+1, clampByte(g)); buffer.writeu8(buf, idx+2, clampByte(b)); buffer.writeu8(buf, idx+3, 255)
			end
		end
		return out
	end,
})

TDCore.registerOperator('TOP', 'circle', {
	defaults = {cx = 0.5, cy = 0.5, rx = 0.3, ry = 0.3, softness = 0.03, borderWidth = 0, fillColor = {1, 1, 1, 1}, bgColor = {0, 0, 0, 0}},
	cook = function(op, ctx)
		local w, h = op:par('width', ctx.width), op:par('height', ctx.height)
		local out = alloc(op.state, 'out', w, h)
		local cx, cy, rx, ry = op:par('cx', 0.5), op:par('cy', 0.5), math.max(0.001, op:par('rx', 0.3)), math.max(0.001, op:par('ry', 0.3))
		local soft, bw, fc, bg = math.max(0.001, op:par('softness', 0.03)), op:par('borderWidth', 0), op:par('fillColor', {1,1,1,1}), op:par('bgColor', {0,0,0,0})
		local buf, invW, invH = out.data, 1 / w, 1 / h
		for y = 0, h - 1 do
			local dy, rowOff = ((y + 0.5) * invH - cy) / ry, y * w * 4
			for x = 0, w - 1 do
				local dx = ((x + 0.5) * invW - cx) / rx
				local d = math.sqrt(dx * dx + dy * dy)
				local mask = (bw > 0) and (1 - math.clamp((math.abs(d - 1) - bw) / soft, 0, 1)) or (1 - math.clamp((d - 1) / soft, 0, 1))
				local idx = rowOff + x * 4
				buffer.writeu8(buf, idx, clampByte(bg[1] + (fc[1]-bg[1])*mask)); buffer.writeu8(buf, idx+1, clampByte(bg[2] + (fc[2]-bg[2])*mask))
				buffer.writeu8(buf, idx+2, clampByte(bg[3] + (fc[3]-bg[3])*mask)); buffer.writeu8(buf, idx+3, clampByte((bg[4] or 0) + ((fc[4] or 1)-(bg[4] or 0))*mask))
			end
		end
		return out
	end,
})

TDCore.registerOperator('TOP', 'rectangle', {
	defaults = {cx = 0.5, cy = 0.5, sx = 0.5, sy = 0.5, rotate = 0, borderWidth = 0, softness = 0.02, fillColor = {1, 1, 1, 1}, bgColor = {0, 0, 0, 0}},
	cook = function(op, ctx)
		local w, h = op:par('width', ctx.width), op:par('height', ctx.height)
		local out = alloc(op.state, 'out', w, h)
		local cx, cy, hx, hy = op:par('cx', 0.5), op:par('cy', 0.5), math.max(0.001, op:par('sx', 0.5)*0.5), math.max(0.001, op:par('sy', 0.5)*0.5)
		local rot = math.rad(-op:par('rotate', 0)); local cr, sr = math.cos(rot), math.sin(rot)
		local bw, soft, fc, bg = op:par('borderWidth', 0), math.max(0.001, op:par('softness', 0.02)), op:par('fillColor', {1,1,1,1}), op:par('bgColor', {0,0,0,0})
		local buf, invW, invH = out.data, 1 / w, 1 / h
		for y = 0, h - 1 do
			local py, rowOff = (y + 0.5) * invH - cy, y * w * 4
			for x = 0, w - 1 do
				local px = (x + 0.5) * invW - cx
				local sdf = math.max(math.abs(px*cr - py*sr) - hx, math.abs(px*sr + py*cr) - hy)
				local mask = (bw > 0) and (1 - math.clamp((math.abs(sdf) - bw) / soft, 0, 1)) or (1 - math.clamp(sdf / soft, 0, 1))
				local idx = rowOff + x * 4
				buffer.writeu8(buf, idx, clampByte(bg[1]+(fc[1]-bg[1])*mask)); buffer.writeu8(buf, idx+1, clampByte(bg[2]+(fc[2]-bg[2])*mask))
				buffer.writeu8(buf, idx+2, clampByte(bg[3]+(fc[3]-bg[3])*mask)); buffer.writeu8(buf, idx+3, clampByte((bg[4] or 0)+((fc[4] or 1)-(bg[4] or 0))*mask))
			end
		end
		return out
	end,
})

TDCore.registerOperator('TOP', 'checker', {
	defaults = {cols = 8, rows = 8, colorA = {1, 1, 1, 1}, colorB = {0, 0, 0, 1}},
	cook = function(op, ctx)
		local w, h = op:par('width', ctx.width), op:par('height', ctx.height)
		local out = alloc(op.state, 'out', w, h)
		local cols, rows, cA, cB = math.max(1, op:par('cols', 8)), math.max(1, op:par('rows', 8)), op:par('colorA', {1,1,1,1}), op:par('colorB', {0,0,0,1})
		local pA = bit32.bor(clampByte(cA[1]), bit32.lshift(clampByte(cA[2]), 8), bit32.lshift(clampByte(cA[3]), 16), bit32.lshift(clampByte(cA[4] or 1), 24))
		local pB = bit32.bor(clampByte(cB[1]), bit32.lshift(clampByte(cB[2]), 8), bit32.lshift(clampByte(cB[3]), 16), bit32.lshift(clampByte(cB[4] or 1), 24))
		local buf = out.data
		for y = 0, h - 1 do
			local ry, rowOff = math.floor((y / h) * rows), y * w * 4
			for x = 0, w - 1 do buffer.writeu32(buf, rowOff + x * 4, ((math.floor((x / w) * cols) + ry) % 2 == 0) and pA or pB) end
		end
		return out
	end,
})

TDCore.registerOperator('TOP', 'julia', {
	defaults = {cx = 0, cy = 0, scale = 1.0, iter = 18, cr = -0.72, ci = 0.27015},
	cook = function(op, ctx)
		local w, h = op:par('width', ctx.width), op:par('height', ctx.height)
		local out = alloc(op.state, 'out', w, h)
		local ucx, ucy, invScale = op:par('cx', 0), op:par('cy', 0), 1 / math.max(0.001, op:par('scale', 1.0))
		local maxIter, cr, ci, buf, invW, invH = math.clamp(math.floor(op:par('iter', 18)), 4, 64), op:par('cr', -0.72), op:par('ci', 0.27015), out.data, 1 / w, 1 / h
		for y = 0, h - 1 do
			local z0y, rowOff = 2.6 * invScale * (y * invH - 0.5) + ucy, y * w * 4
			for x = 0, w - 1 do
				local zx, zy, it = 3.2 * invScale * (x * invW - 0.5) + ucx, z0y, 0
				while it < maxIter and (zx*zx + zy*zy) < 4.0 do local nx = zx*zx - zy*zy + cr; zy = 2*zx*zy + ci; zx = nx; it += 1 end
				local t = it / maxIter
				local r, g, b = TDColors.hsvToRgb((0.55 + t * 0.85) % 1, 0.85, (it < maxIter) and t or 0)
				local idx = rowOff + x * 4
				buffer.writeu8(buf, idx, clampByte(r)); buffer.writeu8(buf, idx+1, clampByte(g)); buffer.writeu8(buf, idx+2, clampByte(b)); buffer.writeu8(buf, idx+3, 255)
			end
		end
		return out
	end,
})

TDCore.registerOperator('TOP', 'mandelbrot', {
	defaults = {cx = 0.5, cy = 0, scale = 0.35, iter = 20},
	cook = function(op, ctx)
		local w, h = op:par('width', ctx.width), op:par('height', ctx.height)
		local out = alloc(op.state, 'out', w, h)
		local ucx, ucy, invScale = op:par('cx', 0.5), op:par('cy', 0), 1 / math.max(0.001, op:par('scale', 0.35))
		local maxIter, buf, invW, invH, aspect = math.clamp(math.floor(op:par('iter', 20)), 4, 64), out.data, 1 / w, 1 / h, w / h
		for y = 0, h - 1 do
			local cy, rowOff = (y * invH - 0.5) * invScale - ucy, y * w * 4
			for x = 0, w - 1 do
				local cx = aspect * (x * invW - 0.5) * invScale - ucx
				local zx, zy, it = cx, cy, 0
				while it < maxIter and (zx*zx + zy*zy) < 4.0 do local nx = zx*zx - zy*zy + cx; zy = 2*zx*zy + cy; zx = nx; it += 1 end
				local t = it / maxIter
				local r, g, b = TDColors.hsvToRgb((0.6 + t * 0.9) % 1, 0.9, (it < maxIter) and t or 0)
				local idx = rowOff + x * 4
				buffer.writeu8(buf, idx, clampByte(r)); buffer.writeu8(buf, idx+1, clampByte(g)); buffer.writeu8(buf, idx+2, clampByte(b)); buffer.writeu8(buf, idx+3, 255)
			end
		end
		return out
	end,
})

TDCore.registerOperator('TOP', 'chopto', {
	defaults = {gain = 1.0},
	cook = function(op, ctx)
		local w, h = op:par('width', ctx.width), op:par('height', ctx.height)
		local out = alloc(op.state, 'out', w, h)
		local buf = out.data; buffer.fill(buf, 0, 0)
		local chopOut = op:getInput(1)
		if not chopOut or not chopOut.channels then return out end
		local samples = chopOut.channels.spectrum or chopOut.channels.chan1
		if not samples then for _, v in pairs(chopOut.channels) do samples = v; break end end
		if type(samples) ~= 'table' or #samples == 0 then return out end
		local gain, n = op:par('gain', 1.0), #samples
		for x = 0, w - 1 do
			local si = math.clamp(math.floor((x / w) * n) + 1, 1, n)
			local barH = math.floor(math.clamp((samples[si] or 0) * gain, 0, 1) * h)
			local r, g, b = TDColors.hsvToRgb((x / w) * 0.75, 0.9, 1.0)
			local rb, gb, bb = clampByte(r), clampByte(g), clampByte(b)
			for y = h - barH, h - 1 do
				if y >= 0 then
					local idx = (y * w + x) * 4
					buffer.writeu8(buf, idx, rb); buffer.writeu8(buf, idx+1, gb); buffer.writeu8(buf, idx+2, bb); buffer.writeu8(buf, idx+3, 255)
				end
			end
		end
		return out
	end,
})

TDCore.registerOperator('TOP', 'popto', {
	defaults = {mode = 'color', range = 20},
	cook = function(op, ctx)
		local w, h = op:par('width', ctx.width), op:par('height', ctx.height)
		local out = alloc(op.state, 'out', w, h); local buf = out.data; buffer.fill(buf, 0, 0)
		local cloud = op:getInput(1)
		if not cloud or not cloud.count or cloud.count == 0 then return out end
		local mode, invR = op:par('mode', 'color'), 1 / math.max(0.1, op:par('range', 20))
		for i = 1, math.min(w * h, cloud.count) do
			local idx = (i - 1) * 4
			if mode == 'position' then
				buffer.writeu8(buf, idx, clampByte(cloud.px[i]*invR*0.5+0.5)); buffer.writeu8(buf, idx+1, clampByte(cloud.py[i]*invR*0.5+0.5)); buffer.writeu8(buf, idx+2, clampByte(cloud.pz[i]*invR*0.5+0.5))
			else
				buffer.writeu8(buf, idx, clampByte(cloud.r[i] or 1)); buffer.writeu8(buf, idx+1, clampByte(cloud.g[i] or 1)); buffer.writeu8(buf, idx+2, clampByte(cloud.b[i] or 1))
			end
			buffer.writeu8(buf, idx+3, 255)
		end
		return out
	end,
})

TDCore.registerOperator('TOP', 'text', {
	defaults = {text = 'BLUR', scale = 3, color = {1, 1, 1, 1}, bgColor = {0, 0, 0, 0}},
	cook = function(op, ctx)
		local w, h = op:par('width', ctx.width), op:par('height', ctx.height)
		local out = alloc(op.state, 'out', w, h)
		local bg = op:par('bgColor', {0,0,0,0})
		local bgP = bit32.bor(clampByte(bg[1]), bit32.lshift(clampByte(bg[2]), 8), bit32.lshift(clampByte(bg[3]), 16), bit32.lshift(clampByte(bg[4] or 0), 24))
		local buf = out.data
		for i = 0, (w * h - 1) * 4, 4 do buffer.writeu32(buf, i, bgP) end
		local str, sc, fc = string.upper(tostring(op:par('text', 'BLUR'))), math.max(1, math.floor(op:par('scale', 3))), op:par('color', {1,1,1,1})
		local fgP = bit32.bor(clampByte(fc[1]), bit32.lshift(clampByte(fc[2]), 8), bit32.lshift(clampByte(fc[3]), 16), bit32.lshift(clampByte(fc[4] or 1), 24))
		local startX, startY = math.floor((w - #str * 6 * sc) * 0.5), math.floor((h - 7 * sc) * 0.5)
		for ci = 1, #str do
			local glyph = FONT_5X7[string.sub(str, ci, ci)] or FONT_5X7[' ']
			local gx = startX + (ci - 1) * 6 * sc
			for row = 1, 7 do
				local bits = glyph[row] or 0
				for col = 0, 4 do
					if bit32.band(bits, bit32.lshift(1, 4 - col)) ~= 0 then
						for sy = 0, sc - 1 do
							local py = startY + (row - 1) * sc + sy
							if py >= 0 and py < h then
								for sx = 0, sc - 1 do
									local px = gx + col * sc + sx
									if px >= 0 and px < w then buffer.writeu32(buf, (py * w + px) * 4, fgP) end
								end
							end
						end
					end
				end
			end
		end
		return out
	end,
})

TDCore.registerOperator('TOP', 'svg', {
	defaults = {points = {{0.5, 0.15}, {0.85, 0.85}, {0.15, 0.85}}, fillColor = {1, 1, 1, 1}, bgColor = {0, 0, 0, 0}},
	cook = function(op, ctx)
		local w, h = op:par('width', ctx.width), op:par('height', ctx.height)
		local out = alloc(op.state, 'out', w, h)
		local pts, fc, bg = op:par('points', {{0.5,0.15},{0.85,0.85},{0.15,0.85}}), op:par('fillColor', {1,1,1,1}), op:par('bgColor', {0,0,0,0})
		local pF = bit32.bor(clampByte(fc[1]), bit32.lshift(clampByte(fc[2]), 8), bit32.lshift(clampByte(fc[3]), 16), bit32.lshift(clampByte(fc[4] or 1), 24))
		local pB = bit32.bor(clampByte(bg[1]), bit32.lshift(clampByte(bg[2]), 8), bit32.lshift(clampByte(bg[3]), 16), bit32.lshift(clampByte(bg[4] or 0), 24))
		local buf, n, invW, invH = out.data, #pts, 1 / w, 1 / h
		for y = 0, h - 1 do
			local py, rowOff = (y + 0.5) * invH, y * w * 4
			for x = 0, w - 1 do
				local px, inside, j = (x + 0.5) * invW, false, n
				for i = 1, n do
					local xi, yi, xj, yj = pts[i][1], pts[i][2], pts[j][1], pts[j][2]
					if ((yi > py) ~= (yj > py)) and (px < (xj - xi) * (py - yi) / ((yj - yi) + 1e-9) + xi) then inside = not inside end
					j = i
				end
				buffer.writeu32(buf, rowOff + x * 4, inside and pF or pB)
			end
		end
		return out
	end,
})

TDCore.registerOperator('TOP', 'spectrum', {
	defaults = {gain = 2.0},
	cook = function(op, ctx)
		local src = op:getInput(1)
		local w, h = src and src.width or ctx.width, src and src.height or ctx.height
		local out = alloc(op.state, 'out', w, h)
		if not src then return out end
		local gain, sBuf, oBuf, inv255, kMax = op:par('gain', 2.0), src.data, out.data, 1 / 255, math.min(w, 24)
		for y = 0, h - 1 do
			local rowOff = y * w * 4
			for x = 0, w - 1 do
				local k, re, im = math.floor((x / w) * kMax), 0, 0
				for n = 0, kMax - 1 do
					local idx = rowOff + math.floor((n / kMax) * (w - 1)) * 4
					local l = (buffer.readu8(sBuf, idx) + buffer.readu8(sBuf, idx+1) + buffer.readu8(sBuf, idx+2)) * (inv255 / 3)
					local ang = -2 * math.pi * k * n / kMax
					re += l * math.cos(ang); im += l * math.sin(ang)
				end
				local mag = clampByte(math.sqrt(re*re + im*im) / kMax * gain * 3)
				local oIdx = rowOff + x * 4
				buffer.writeu8(oBuf, oIdx, mag); buffer.writeu8(oBuf, oIdx+1, mag); buffer.writeu8(oBuf, oIdx+2, mag); buffer.writeu8(oBuf, oIdx+3, 255)
			end
		end
		return out
	end,
})

TDCore.registerOperator('TOP', 'moviefilein', {
	defaults = {frames = nil, fps = 24, loop = true, speed = 1.0},
	cook = function(op, ctx)
		local frames = op:par('frames', nil)
		if type(frames) == 'table' and #frames > 0 then
			local idx = math.floor(ctx.time * op:par('fps', 24) * op:par('speed', 1.0))
			return frames[op:par('loop', true) and (idx % #frames + 1) or math.clamp(idx + 1, 1, #frames)]
		end
		return op:getInput(1) or alloc(op.state, 'out', ctx.width, ctx.height)
	end,
})
for _, passthru in ipairs({'pointfilein', 'pointfileselect', 'cubemap', 'texture3d'}) do
	TDCore.registerOperator('TOP', passthru, {defaults = {}, cook = function(op, ctx) return op:getInput(1) or alloc(op.state, 'out', ctx.width, ctx.height) end})
end
return TOPGenerators
