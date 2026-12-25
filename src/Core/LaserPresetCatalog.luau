--[[
  loader that stitches together the 150 built-in laser presets from LaserPresets/Chunk_1..4
  and meta , we split them into chunks so roblox studio stays fast and never hits script
  size limits , if you want to browse or add laser presets start here
]]
local catalog = {}

local cachedMeta = nil
local chunkIndexBuilt = false
local chunkDataCache = {}
local presetToChunk = {}
local decodedCache = {}

local function safeNum(str, fallback)
	local n = tonumber(str)
	if n == nil or n ~= n or n == math.huge or n == -math.huge then
		return fallback
	end
	return n
end

local function getPresetsFolder()
	local f = script.Parent and script.Parent:FindFirstChild('LaserPresets')
	if f then return f end
	local blur = workspace:FindFirstChild('Blur')
	local core = blur and blur:FindFirstChild('Core')
	return core and core:FindFirstChild('LaserPresets') or nil
end

function catalog.getMeta()
	if cachedMeta then return cachedMeta end
	local folder = getPresetsFolder()
	local metaMod = folder and folder:FindFirstChild('meta')
	if metaMod and metaMod:IsA('ModuleScript') then
		local ok, data = pcall(require, metaMod)
		if ok and type(data) == 'table' then
			cachedMeta = data
			return cachedMeta
		end
	end
	cachedMeta = {items = {}, catColors = {}, catLabels = {}}
	return cachedMeta
end

function catalog.getMetaItem(presetId)
	local meta = catalog.getMeta()
	for _, it in ipairs(meta.items or {}) do
		if it.id == presetId then
			return it
		end
	end
	return nil
end

local function ensureChunkIndex()
	if chunkIndexBuilt then return end
	chunkIndexBuilt = true
	local folder = getPresetsFolder()
	if not folder then return end
	local idx = 0
	for _, mod in ipairs(folder:GetChildren()) do
		if mod:IsA('ModuleScript') and mod.Name:match('^Chunk_') then
			local ok, tbl = pcall(require, mod)
			if ok and type(tbl) == 'table' then
				idx += 1
				chunkDataCache[idx] = tbl
				for k in pairs(tbl) do
					presetToChunk[k] = idx
				end
			end
		end
	end
end

local function parseColorHex(hexStr)
	if type(hexStr) ~= 'string' then return nil end
	local clean = hexStr:gsub('^#', '')
	if #clean ~= 6 then return nil end
	local r = tonumber(clean:sub(1, 2), 16)
	local g = tonumber(clean:sub(3, 4), 16)
	local b = tonumber(clean:sub(5, 6), 16)
	if not r or not g or not b then return nil end
	return Color3.fromRGB(math.clamp(r, 0, 255), math.clamp(g, 0, 255), math.clamp(b, 0, 255))
end

local function parseBeamToken(tok)
	if tok == '0' or tok == '' then
		return {on = false, trans = 1, emission = 0, width = 1, color3 = nil}
	elseif tok == '1' then
		return {on = true, trans = 0, emission = 1, width = 1, color3 = nil}
	elseif string.sub(tok, 1, 1) == 'n' then
		local v = math.clamp(safeNum(string.sub(tok, 2), 0), 0, 1)
		return {on = v > 0.001, trans = 1 - v, emission = 1, width = 1, color3 = nil}
	end

	local trans = 0
	local emission = 1
	local width = 1
	local color3 = nil
	local inlinePan, inlineTilt = nil, nil

	for _, part in ipairs(string.split(tok, ':')) do
		local prefix = string.sub(part, 1, 1)
		local valStr = string.sub(part, 2)
		if prefix == 't' then
			trans = math.clamp(safeNum(valStr, 0), 0, 1)
		elseif prefix == 'e' then
			emission = math.clamp(safeNum(valStr, 1), 0, 1)
		elseif prefix == 'w' then
			width = math.clamp(safeNum(valStr, 1), 0.01, 20)
		elseif prefix == 'c' then
			color3 = parseColorHex(valStr)
		elseif prefix == 'p' then
			inlinePan = math.clamp(math.round(safeNum(valStr, 128)), 0, 255)
		elseif prefix == 'l' then
			inlineTilt = math.clamp(math.round(safeNum(valStr, 128)), 0, 255)
		end
	end

	return {
		on = trans < 0.999,
		trans = trans,
		emission = emission,
		width = width,
		color3 = color3,
		pan = inlinePan,
		tilt = inlineTilt,
	}
end

local function decodeEntry(presetId, raw)
	local metaItem = catalog.getMetaItem(presetId)
	local fps = math.clamp(safeNum(raw.fps, 10), 1, 60)
	local loop = (raw.loop ~= false)
	local fc = (raw.fc == true)
	local fw = (raw.fw == true)

	local fStr = tostring(raw.f or '')
	local pStr = tostring(raw.p or '')
	local fParts = (fStr ~= '') and string.split(fStr, ';') or {'1,1,1,1,1,1,1,1,1,1,1,1,1,1,1'}
	local pParts = (pStr ~= '') and string.split(pStr, '|') or {}

	local frames = table.create(#fParts)
	for fi, frameLine in ipairs(fParts) do
		local bToks = string.split(frameLine, ',')
		local pToks = (pParts[fi] and pParts[fi] ~= '') and string.split(pParts[fi], ';') or nil
		local beams = table.create(15)
		local pos = table.create(15)
		for bi = 1, 15 do
			local bState = parseBeamToken(bToks[bi] or '0')
			local panVal, tiltVal = 128, 128
			if pToks and pToks[bi] and pToks[bi] ~= '.' and pToks[bi] ~= '' then
				local pA, pB = string.match(pToks[bi], '^([^,]+),([^,]+)$')
				if pA and pB then
					panVal = math.clamp(math.round(safeNum(pA, 128)), 0, 255)
					tiltVal = math.clamp(math.round(safeNum(pB, 128)), 0, 255)
				end
			end
			if bState.pan ~= nil then
				panVal = bState.pan
				bState.pan = nil
			end
			if bState.tilt ~= nil then
				tiltVal = bState.tilt
				bState.tilt = nil
			end
			beams[bi] = bState
			pos[bi] = {pan = panVal, tilt = tiltVal}
		end
		frames[fi] = {beams = beams, pos = pos}
	end

	return {
		id = presetId,
		name = (metaItem and metaItem.name) or presetId,
		cat = (metaItem and metaItem.cat) or 'wave',
		fps = fps,
		loop = loop,
		fc = fc,
		fw = fw,
		frames = frames,
	}
end

function catalog.getById(presetId)
	if type(presetId) ~= 'string' or presetId == '' then return nil end
	if decodedCache[presetId] then
		return decodedCache[presetId]
	end
	ensureChunkIndex()
	local chunkNum = presetToChunk[presetId]
	local chunkTbl = chunkNum and chunkDataCache[chunkNum]
	local raw = chunkTbl and chunkTbl[presetId]
	if type(raw) ~= 'table' then
		return nil
	end
	local decoded = decodeEntry(presetId, raw)
	decodedCache[presetId] = decoded
	return decoded
end

function catalog.toFrameEditorData(presetId)
	local decoded = catalog.getById(presetId)
	local targetCount = 12
	if not decoded then
		local blankBeams, blankPos = table.create(targetCount), table.create(targetCount)
		for bi = 1, targetCount do
			blankBeams[bi] = {on = true, trans = 0, emission = 1, width = 1, color3 = nil}
			blankPos[bi] = {pan = 128, tilt = 128}
		end
		return {
			kind = 'laserFrames',
			name = 'laser effect',
			beamCount = targetCount,
			interpMode = 'smooth',
			fps = 10,
			loop = true,
			fc = false,
			fw = false,
			frames = {{beams = blankBeams, pos = blankPos}},
		}
	end

	local framesCopy = table.create(#decoded.frames)
	for fi, fr in ipairs(decoded.frames) do
		local bCopy = table.create(targetCount)
		local pCopy = table.create(targetCount)
		for bi = 1, targetCount do
			local bm, ps = catalog.sampleFrameSlot(fr.beams, fr.pos, bi, targetCount)
			local hexCol = nil
			if bm and typeof(bm.color3) == 'Color3' then
				hexCol = string.format('#%02x%02x%02x', math.round(bm.color3.R * 255), math.round(bm.color3.G * 255), math.round(bm.color3.B * 255))
			end
			bCopy[bi] = {
				on = bm and (bm.on == true) or false,
				trans = (bm and bm.trans) or 0,
				emission = (bm and bm.emission) or 1,
				width = (bm and bm.width) or 1,
				colorHex = hexCol,
			}
			pCopy[bi] = {
				pan = math.round((ps and ps.pan) or 128),
				tilt = math.round((ps and ps.tilt) or 128),
			}
		end
		framesCopy[fi] = {beams = bCopy, pos = pCopy}
	end

	return {
		kind = 'laserFrames',
		name = decoded.name,
		sourcePresetId = decoded.id,
		beamCount = targetCount,
		interpMode = 'smooth',
		fps = decoded.fps,
		loop = decoded.loop,
		fc = decoded.fc,
		fw = decoded.fw,
		frames = framesCopy,
	}
end

function catalog.mapBeamTo15(beamIdx, totalBeams, srcCount)
	local sN = srcCount or 15
	if (totalBeams or sN) <= 1 then return math.ceil(sN * 0.5) end
	return math.clamp(math.round(1 + ((beamIdx - 1) / (totalBeams - 1)) * (sN - 1)), 1, sN)
end

function catalog.sampleFrameSlot(beamsArr, posArr, beamIdx, totalBeams)
	local srcN = (type(beamsArr) == 'table' and #beamsArr > 0 and #beamsArr)
		or (type(posArr) == 'table' and #posArr > 0 and #posArr)
		or 15
	local n = totalBeams or srcN
	if n <= 1 then
		local mid = math.ceil(srcN * 0.5)
		return beamsArr and beamsArr[mid] or nil, posArr and posArr[mid] or nil
	end
	if n == srcN then
		local bi = math.clamp(beamIdx, 1, srcN)
		return beamsArr and beamsArr[bi] or nil, posArr and posArr[bi] or nil
	end

	local u = 1 + ((beamIdx - 1) / (n - 1)) * (srcN - 1)
	local lo = math.clamp(math.floor(u), 1, srcN)
	local hi = math.clamp(math.ceil(u), 1, srcN)
	local frac = u - lo
	if lo == hi or frac <= 0.001 then
		return beamsArr and beamsArr[lo] or nil, posArr and posArr[lo] or nil
	end
	if frac >= 0.999 then
		return beamsArr and beamsArr[hi] or nil, posArr and posArr[hi] or nil
	end

	local bLo = beamsArr and beamsArr[lo]
	local bHi = beamsArr and beamsArr[hi]
	local pLo = posArr and posArr[lo]
	local pHi = posArr and posArr[hi]

	local onLo = bLo and (bLo.on ~= false) or false
	local onHi = bHi and (bHi.on ~= false) or false
	local visLo = onLo and (1 - math.clamp(tonumber(bLo and bLo.trans) or 0, 0, 1)) or 0
	local visHi = onHi and (1 - math.clamp(tonumber(bHi and bHi.trans) or 0, 0, 1)) or 0
	local vis = visLo * (1 - frac) + visHi * frac

	local eLo = (bLo and tonumber(bLo.emission)) or 1
	local eHi = (bHi and tonumber(bHi.emission)) or 1
	local wLo = (bLo and tonumber(bLo.width)) or 1
	local wHi = (bHi and tonumber(bHi.width)) or 1

	local emit, width, col3
	if visLo > 0.01 and visHi <= 0.01 then
		emit, width, col3 = eLo, wLo, bLo and bLo.color3
	elseif visHi > 0.01 and visLo <= 0.01 then
		emit, width, col3 = eHi, wHi, bHi and bHi.color3
	else
		emit = eLo + (eHi - eLo) * frac
		width = wLo + (wHi - wLo) * frac
		local cLo = bLo and bLo.color3
		local cHi = bHi and bHi.color3
		col3 = (cLo and cHi) and cLo:Lerp(cHi, frac) or (cLo or cHi)
	end

	local panLo = (pLo and tonumber(pLo.pan)) or 128
	local panHi = (pHi and tonumber(pHi.pan)) or 128
	local tiltLo = (pLo and tonumber(pLo.tilt)) or 128
	local tiltHi = (pHi and tonumber(pHi.tilt)) or 128

	return {
		on = vis > 0.01,
		trans = 1 - math.clamp(vis, 0, 1),
		emission = emit,
		width = width,
		color3 = col3,
	}, {
		pan = panLo + (panHi - panLo) * frac,
		tilt = tiltLo + (tiltHi - tiltLo) * frac,
	}
end

return catalog
