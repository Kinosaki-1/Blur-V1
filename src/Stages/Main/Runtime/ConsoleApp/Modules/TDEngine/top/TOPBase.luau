--!native
--[[ visual engine TOP (2D image/shader) operator module : TOPBase , runs on pixel buffers (--!native) for live stage displays ]]
local TOPBase = {}

function TOPBase.alloc(state, key, w, h)
	local wInt = math.clamp(math.floor(w), 1, 1024)
	local hInt = math.clamp(math.floor(h), 1, 1024)
	local byteLen = wInt * hInt * 4
	local existing = state[key]
	if existing and existing.width == wInt and existing.height == hInt and buffer.len(existing.data) == byteLen then
		return existing
	end
	local tex = {width = wInt, height = hInt, data = buffer.create(byteLen)}
	state[key] = tex
	return tex
end

function TOPBase.clampByte(v)
	local n = math.floor(v * 255 + 0.5)
	if n < 0 then return 0 elseif n > 255 then return 255 end
	return n
end

function TOPBase.smoothstep(e0, e1, x)
	local t = math.clamp((x - e0) / math.max(1e-5, e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

function TOPBase.sample(tex, u, v, extend)
	local mode = extend or 'hold'
	if mode == 'repeat' then
		u = u % 1; v = v % 1
	elseif mode == 'mirror' then
		local iu, iv = math.floor(u), math.floor(v)
		u = (iu % 2 == 0) and (u - iu) or (1 - (u - iu))
		v = (iv % 2 == 0) and (v - iv) or (1 - (v - iv))
	elseif mode == 'zero' then
		if u < 0 or u > 1 or v < 0 or v > 1 then return 0, 0, 0, 0 end
	else
		if u < 0 then u = 0 elseif u > 1 then u = 1 end
		if v < 0 then v = 0 elseif v > 1 then v = 1 end
	end
	local w, h = tex.width, tex.height
	local fx, fy = u * (w - 1), v * (h - 1)
	local x0, y0 = math.floor(fx), math.floor(fy)
	local x1 = (x0 + 1 < w) and (x0 + 1) or (w - 1)
	local y1 = (y0 + 1 < h) and (y0 + 1) or (h - 1)
	local tx, ty = fx - x0, fy - y0
	local buf = tex.data
	local i00, i10, i01, i11 = (y0 * w + x0) * 4, (y0 * w + x1) * 4, (y1 * w + x0) * 4, (y1 * w + x1) * 4
	local w00, w10, w01, w11 = (1 - tx) * (1 - ty), tx * (1 - ty), (1 - tx) * ty, tx * ty
	local inv = 1 / 255
	local r = (buffer.readu8(buf, i00)*w00 + buffer.readu8(buf, i10)*w10 + buffer.readu8(buf, i01)*w01 + buffer.readu8(buf, i11)*w11) * inv
	local g = (buffer.readu8(buf, i00+1)*w00 + buffer.readu8(buf, i10+1)*w10 + buffer.readu8(buf, i01+1)*w01 + buffer.readu8(buf, i11+1)*w11) * inv
	local b = (buffer.readu8(buf, i00+2)*w00 + buffer.readu8(buf, i10+2)*w10 + buffer.readu8(buf, i01+2)*w01 + buffer.readu8(buf, i11+2)*w11) * inv
	local a = (buffer.readu8(buf, i00+3)*w00 + buffer.readu8(buf, i10+3)*w10 + buffer.readu8(buf, i01+3)*w01 + buffer.readu8(buf, i11+3)*w11) * inv
	return r, g, b, a
end

function TOPBase.cellular2D(px, py)
	local ix, iy = math.floor(px), math.floor(py)
	local fx, fy = px - ix, py - iy
	local minDist = 8.0
	for dy = -1, 1 do
		for dx = -1, 1 do
			local cx, cy = ix + dx, iy + dy
			local h1 = math.sin(cx * 127.1 + cy * 311.7) * 43758.5453
			local h2 = math.sin(cx * 269.5 + cy * 183.3) * 43758.5453
			local rx = dx + (h1 - math.floor(h1)) - fx
			local ry = dy + (h2 - math.floor(h2)) - fy
			local d = rx * rx + ry * ry
			if d < minDist then minDist = d end
		end
	end
	return math.clamp(math.sqrt(minDist), 0, 1)
end

function TOPBase.boxBlur(src, tmp, dst, radius)
	local w, h = src.width, src.height
	local r = math.clamp(math.floor(radius), 1, 16)
	local k = 2 * r + 1
	local invK = 1 / k
	local sBuf, tBuf, dBuf = src.data, tmp.data, dst.data
	for y = 0, h - 1 do
		local row = y * w * 4
		local sr, sg, sb, sa = 0, 0, 0, 0
		for dx = -r, r do
			local idx = row + math.clamp(dx, 0, w - 1) * 4
			sr += buffer.readu8(sBuf, idx); sg += buffer.readu8(sBuf, idx+1); sb += buffer.readu8(sBuf, idx+2); sa += buffer.readu8(sBuf, idx+3)
		end
		for x = 0, w - 1 do
			local oIdx = row + x * 4
			buffer.writeu8(tBuf, oIdx, math.floor(sr*invK)); buffer.writeu8(tBuf, oIdx+1, math.floor(sg*invK))
			buffer.writeu8(tBuf, oIdx+2, math.floor(sb*invK)); buffer.writeu8(tBuf, oIdx+3, math.floor(sa*invK))
			local remIdx = row + math.clamp(x - r, 0, w - 1) * 4
			local addIdx = row + math.clamp(x + r + 1, 0, w - 1) * 4
			sr += buffer.readu8(sBuf, addIdx) - buffer.readu8(sBuf, remIdx)
			sg += buffer.readu8(sBuf, addIdx+1) - buffer.readu8(sBuf, remIdx+1)
			sb += buffer.readu8(sBuf, addIdx+2) - buffer.readu8(sBuf, remIdx+2)
			sa += buffer.readu8(sBuf, addIdx+3) - buffer.readu8(sBuf, remIdx+3)
		end
	end
	for x = 0, w - 1 do
		local x4 = x * 4
		local sr, sg, sb, sa = 0, 0, 0, 0
		for dy = -r, r do
			local idx = math.clamp(dy, 0, h - 1) * w * 4 + x4
			sr += buffer.readu8(tBuf, idx); sg += buffer.readu8(tBuf, idx+1); sb += buffer.readu8(tBuf, idx+2); sa += buffer.readu8(tBuf, idx+3)
		end
		for y = 0, h - 1 do
			local oIdx = y * w * 4 + x4
			buffer.writeu8(dBuf, oIdx, math.floor(sr*invK)); buffer.writeu8(dBuf, oIdx+1, math.floor(sg*invK))
			buffer.writeu8(dBuf, oIdx+2, math.floor(sb*invK)); buffer.writeu8(dBuf, oIdx+3, math.floor(sa*invK))
			local remIdx = math.clamp(y - r, 0, h - 1) * w * 4 + x4
			local addIdx = math.clamp(y + r + 1, 0, h - 1) * w * 4 + x4
			sr += buffer.readu8(tBuf, addIdx) - buffer.readu8(tBuf, remIdx)
			sg += buffer.readu8(tBuf, addIdx+1) - buffer.readu8(tBuf, remIdx+1)
			sb += buffer.readu8(tBuf, addIdx+2) - buffer.readu8(tBuf, remIdx+2)
			sa += buffer.readu8(tBuf, addIdx+3) - buffer.readu8(tBuf, remIdx+3)
		end
	end
end

function TOPBase.convolve3x3(src, dst, kernel, divisor, bias)
	local w, h = src.width, src.height
	local sBuf, dBuf, invD, bOff = src.data, dst.data, 1 / (divisor or 1), (bias or 0) * 255
	for y = 0, h - 1 do
		local rowOff = y * w * 4
		for x = 0, w - 1 do
			local sr, sg, sb, ki = 0, 0, 0, 1
			for dy = -1, 1 do
				local sy = math.clamp(y + dy, 0, h - 1)
				for dx = -1, 1 do
					local sx = math.clamp(x + dx, 0, w - 1)
					local kw = kernel[ki] or 0; ki += 1
					if kw ~= 0 then
						local idx = (sy * w + sx) * 4
						sr += buffer.readu8(sBuf, idx)*kw; sg += buffer.readu8(sBuf, idx+1)*kw; sb += buffer.readu8(sBuf, idx+2)*kw
					end
				end
			end
			local oIdx = rowOff + x * 4
			buffer.writeu8(dBuf, oIdx, math.clamp(math.floor(sr*invD + bOff + 0.5), 0, 255))
			buffer.writeu8(dBuf, oIdx+1, math.clamp(math.floor(sg*invD + bOff + 0.5), 0, 255))
			buffer.writeu8(dBuf, oIdx+2, math.clamp(math.floor(sb*invD + bOff + 0.5), 0, 255))
			buffer.writeu8(dBuf, oIdx+3, buffer.readu8(sBuf, oIdx+3))
		end
	end
end

function TOPBase.createRobloxDisplayTarget(width, height)
	local AssetService = game:GetService('AssetService')
	local ok, img = pcall(function() return AssetService:CreateEditableImage({Size = Vector2.new(width, height)}) end)
	if not ok or not img then return nil end
	local content = Content.fromObject(img)
	local sizeVec, origin = Vector2.new(width, height), Vector2.zero
	return {
		editableImage = img, content = content, width = width, height = height,
		flush = function(tex)
			if tex and tex.data and tex.width == width and tex.height == height then
				img:WritePixelsBuffer(origin, sizeVec, tex.data)
			end
		end,
		bindToDisplayWall = function(labels, filterMode)
			local resamp = (filterMode == 'crisp') and Enum.ResamplerMode.Pixelated or Enum.ResamplerMode.Default
			for _, item in ipairs(labels) do
				item.label.ScaleType = Enum.ScaleType.Stretch
				item.label.ResampleMode = resamp
				item.label.Position = UDim2.new(0, 0, 0, 0)
				item.label.Size = UDim2.fromScale(1, 1)
				item.label.ImageContent = content
				item.label.ImageRectOffset = Vector2.new(item.u0 * width, item.v0 * height)
				item.label.ImageRectSize = Vector2.new((item.u1 - item.u0) * width, (item.v1 - item.v0) * height)
				item.label.ImageTransparency = 0
				item.label.ImageColor3 = Color3.new(1, 1, 1)
				item.label.Visible = true
			end
		end,
		destroy = function() pcall(function() img:Destroy() end) end,
	}
end

return TOPBase
