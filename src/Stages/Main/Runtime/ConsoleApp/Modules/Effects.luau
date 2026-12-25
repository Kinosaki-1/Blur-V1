--[[
  the multi-layer effect engine ! runs standard math waveform effects (16 waves + custom
  bezier curves + spatial phase X/Y/Z/Radial + BPM/Speedmaster + audio bands), pixel
  frame-by-frame effects (with group repeat), laser presets/shapes/12-beam frames, and
  delegates 'cascade3d' effects straight to Cascade3DEngine every frame
]]
local runService = game:GetService('RunService')

local fx = {}

local shared = nil
local common = nil
local fixtureEngine = nil
local laserCatalog = nil

local function getLaserCatalog()
	if laserCatalog then return laserCatalog end
	local core = shared and shared.blurRoot and shared.blurRoot:FindFirstChild('Core')
	local mod = core and core:FindFirstChild('LaserPresetCatalog')
	if mod and mod:IsA('ModuleScript') then
		local ok, cat = pcall(require, mod)
		if ok and type(cat) == 'table' then
			laserCatalog = cat
		end
	end
	return laserCatalog
end

local function isLaserEffect(data)
	return type(data) == 'table' and (data.kind == 'laserPreset' or data.kind == 'laserFrames' or data.kind == 'quickLaser')
end

local function parseHexColorCached(bState)
	if not bState then return nil end
	if bState._cachedColor3 ~= nil then
		return bState._cachedColor3 or nil
	end
	if typeof(bState.color3) == 'Color3' then
		bState._cachedColor3 = bState.color3
		return bState.color3
	end
	local hex = bState.colorHex
	if type(hex) == 'string' then
		local clean = hex:gsub('^#', '')
		if #clean == 6 then
			local r = tonumber(clean:sub(1, 2), 16)
			local g = tonumber(clean:sub(3, 4), 16)
			local b = tonumber(clean:sub(5, 6), 16)
			if r and g and b then
				local c = Color3.fromRGB(math.clamp(r, 0, 255), math.clamp(g, 0, 255), math.clamp(b, 0, 255))
				bState._cachedColor3 = c
				return c
			end
		end
	end
	bState._cachedColor3 = false
	return nil
end

local running = {}
local prevDirtyUnits = {}
local previewKey = '__preview__'

function fx.init(sharedMod, commonMod, fixMod)
	shared = sharedMod
	common = commonMod
	fixtureEngine = fixMod

	runService.RenderStepped:Connect(function(dt)
		fx.step(dt)
	end)
end

function fx.isRunning(key)
	return running[key] ~= nil and not running[key].stopping
end

local function isPixelEffect(data)
	return type(data) == 'table' and data.kind == 'pixelFrames'
end

-- checks if an effect slot is a 3D spatial ripple cascade so fx.start/step/stop routes it cleanly
local function isCascade3DEffect(data)
	return type(data) == 'table' and data.kind == 'cascade3d'
end

function fx.start(key, effectData, isPreview)
	if not effectData or (not effectData.layers and not isLaserEffect(effectData) and not isPixelEffect(effectData) and not isCascade3DEffect(effectData)) then return end
	local dataRef = isPreview and effectData or common.deepCopy(effectData)
	if not isPreview and isLaserEffect(dataRef) then
		dataRef.staticFrameIdx = nil

		if dataRef.solo ~= false and dataRef.triggerMode ~= 'toggle' then
			local myBeams = {}
			if fixtureEngine.resolveLaserBeamUnits then
				local mySels = shared.resolveGroupSelections(dataRef.group)
				if #mySels == 0 and dataRef.group == nil then
					mySels = dataRef.selections or shared.selections or {}
				end
				for _, entry in ipairs(fixtureEngine.resolveLaserBeamUnits(mySels)) do
					myBeams[entry.unit] = true
				end
			end
			local checkOverlap = next(myBeams) ~= nil
			local stopOthers = {}
			for ok, oi in running do
				if ok ~= key and not oi.isPreview and isLaserEffect(oi.data) then
					local overlaps = not checkOverlap
					if checkOverlap then
						for u in (oi.touchedLaser or {}) do
							if myBeams[u] then
								overlaps = true
								break
							end
						end
						if not overlaps and fixtureEngine.resolveLaserBeamUnits then
							local oSels = shared.resolveGroupSelections(oi.data.group)
							if #oSels == 0 and oi.data.group == nil then
								oSels = oi.data.selections or oi.fallback or {}
							end
							for _, entry in ipairs(fixtureEngine.resolveLaserBeamUnits(oSels)) do
								if myBeams[entry.unit] then
									overlaps = true
									break
								end
							end
						end
					end
					if overlaps then
						table.insert(stopOthers, {ok, oi})
					end
				end
			end
			for _, pair in ipairs(stopOthers) do
				fx._finalizeStop(pair[1], pair[2])
			end
		end
	end
	local layerCycles = {}
	local layerFade = {}
	for i in (dataRef.layers or {}) do
		layerCycles[i] = 0
		layerFade[i] = 0
	end
	running[key] = {
		key = key,
		data = dataRef,
		cycles = layerCycles,
		layerFade = layerFade,
		laserTime = 0,
		pixelTime = 0,
		startedAt = os.clock(),
		fadeAlpha = isPixelEffect(dataRef) and 1 or 0,
		stopping = false,
		isPreview = isPreview == true,
		touched = {},
		touchedUnits = {},
		touchedLaser = {},

		fallback = dataRef.selections or common.deepCopy(shared.selections),
	}
	if not isPreview then
		shared.activeEffects[key] = true
		shared.emit('effectStateChanged', key, true)
	end
end

function fx.stop(key, immediate)
	local inst = running[key]
	if not inst then return end

	local maxFade = 0
	if not immediate and inst.data and isCascade3DEffect(inst.data) then
		maxFade = math.max(0, tonumber(inst.data.fade) or 0.2)
	elseif not immediate and inst.data and inst.data.layers then
		for _, layer in inst.data.layers do
			if layer.fade ~= nil then
				maxFade = math.max(maxFade, shared.resolveNumber(layer.fade, 0) or 0)
			end
		end
	end

	if maxFade > 0.02 then
		inst.stopping = true
	else
		fx._finalizeStop(key, inst)
	end
end

function fx._finalizeStop(key, inst)
	running[key] = nil
	if not inst.isPreview then
		shared.activeEffects[key] = nil
		shared.emit('effectStateChanged', key, false)
	end

	if next(running) == nil then
		fixtureEngine.clearEffectChannels()
		table.clear(prevDirtyUnits)
	end

	local refreshed = {}
	for u, attrMap in (inst.touched or {}) do
		for attr in attrMap do
			u.fxAbs[attr] = nil
			u.fxRel[attr] = nil
			if attr == 'hue' then
				u.fxAbs.red = nil
				u.fxAbs.green = nil
				u.fxAbs.blue = nil
			end
		end
		refreshed[u] = true
	end
	for u in (inst.touchedLaser or {}) do
		u.laserFx = nil
		refreshed[u] = true
	end

	for _, layer in (inst.data and inst.data.layers or {}) do
		local attr = layer.attribute or 'dim'
		local sels = fx.layerSelections(inst, layer)
		local units = fixtureEngine.resolveSelectionsForAttr(sels, attr, false)
		for _, u in units do
			u.fxAbs[attr] = nil
			u.fxRel[attr] = nil
			if attr == 'hue' then
				u.fxAbs.red = nil
				u.fxAbs.green = nil
				u.fxAbs.blue = nil
			end
			if layer.revert then
				fixtureEngine.resetUnitAttr(u, attr)
				refreshed[u] = nil
			else
				refreshed[u] = true
			end
		end
	end

	for u in refreshed do
		fixtureEngine.refreshUnit(u)
	end

	if next(running) == nil then
		fixtureEngine.refreshAll()
	end
end

function fx.layerSelections(inst, layer)
	local sels = shared.resolveGroupSelections(layer.group)
	if #sels == 0 and layer.group == nil then
		sels = inst.fallback or {}
	end
	return sels
end

function fx.toggle(key, effectData, sync)

	local isSingle = false
	if effectData and effectData.layers then
		for _, layer in effectData.layers do
			if layer.singleShot then
				isSingle = true
				break
			end
		end
	end

	if running[key] and not running[key].stopping and not isSingle then
		fx.stop(key)
		if sync ~= false then
			shared.sendAction('effect', {key = key, active = false})
			shared.emit('recordEvent', {kind = 'effect', key = key, active = false})
		end
	else

		if effectData and not effectData.selections and #shared.selections > 0 then
			effectData = table.clone(effectData)
			effectData.selections = common.deepCopy(shared.selections)
		end
		fx.start(key, effectData, false)
		if sync ~= false then
			shared.sendAction('effect', {key = key, active = true, data = effectData})
			shared.emit('recordEvent', {kind = 'effect', key = key, active = true, data = common.deepCopy(effectData)})
		end
	end
end

function fx.startHold(key, effectData, sync)
	if not effectData then return end
	if effectData and not effectData.selections and #shared.selections > 0 then
		effectData = table.clone(effectData)
		effectData.selections = common.deepCopy(shared.selections)
	end
	fx.start(key, effectData, false)
	if sync ~= false then
		shared.sendAction('effect', {key = key, active = true, data = effectData})
		shared.emit('recordEvent', {kind = 'effect', key = key, active = true, data = common.deepCopy(effectData)})
	end
end

function fx.stopHold(key, sync, immediate)
	if running[key] then
		fx.stop(key, immediate)
		if sync ~= false then
			shared.sendAction('effect', {key = key, active = false, immediate = immediate == true})
			shared.emit('recordEvent', {kind = 'effect', key = key, active = false})
		end
	end
end

function fx.toggleFade(key, effectData, fadeSec, sync)
	local dur = math.max(0.2, tonumber(fadeSec) or 1.0)
	if running[key] and not running[key].stopping then

		local inst = running[key]
		if inst.data and inst.data.layers then
			inst.data = common.deepCopy(inst.data)
			for _, layer in inst.data.layers do
				if not layer.fade or (shared.resolveNumber(layer.fade, 0) or 0) < 0.05 then
					layer.fade = dur
				end
			end
		end
		fx.stop(key, false)
		if sync ~= false then
			shared.sendAction('effect', {key = key, active = false, fade = dur})
			shared.emit('recordEvent', {kind = 'effect', key = key, active = false})
		end
	else
		if not effectData then return end
		local cloned = common.deepCopy(effectData)
		if not cloned.selections and #shared.selections > 0 then
			cloned.selections = common.deepCopy(shared.selections)
		end
		for _, layer in (cloned.layers or {}) do
			if not layer.fade or (shared.resolveNumber(layer.fade, 0) or 0) < 0.05 then
				layer.fade = dur
			end
		end
		fx.start(key, cloned, false)
		if sync ~= false then
			shared.sendAction('effect', {key = key, active = true, data = cloned})
			shared.emit('recordEvent', {kind = 'effect', key = key, active = true, data = common.deepCopy(cloned)})
		end
	end
end

function fx.startFlash(key, effectData, sync)
	if not effectData then return end
	local cloned = common.deepCopy(effectData)
	if not cloned.selections and #shared.selections > 0 then
		cloned.selections = common.deepCopy(shared.selections)
	end
	for _, layer in (cloned.layers or {}) do
		layer.fade = 0
	end
	fx.start(key, cloned, false)
	if sync ~= false then
		shared.sendAction('effect', {key = key, active = true, data = cloned})
	end
end

function fx.stopAll()
	for k, inst in table.clone(running) do
		fx._finalizeStop(k, inst)
	end
end

function fx.isPreviewing()
	return running[previewKey] ~= nil
end

function fx.startPreview(effectData)
	fx.start(previewKey, effectData, true)
end

function fx.updatePreview(effectData)
	local inst = running[previewKey]
	if not inst then return end
	inst.data = effectData
	inst.fallback = common.deepCopy(shared.selections)
	for i in (effectData.layers or {}) do
		if inst.cycles[i] == nil then
			inst.cycles[i] = 0
		end
		if inst.layerFade[i] == nil then
			inst.layerFade[i] = 1
		end
	end
end

function fx.stopPreview()
	if running[previewKey] then
		fx._finalizeStop(previewKey, running[previewKey])
	end
end

local function catmullRom(p0, p1, p2, p3, t)
	local t2 = t * t
	local t3 = t2 * t
	return 0.5 * (
		(2 * p1)
		+ (-p0 + p2) * t
		+ (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2
		+ (-p0 + 3 * p1 - 3 * p2 + p3) * t3
	)
end

local function synthLaserAxis(p0, p1, p2, p3, t, dist)

	if dist < 0.01 then
		return p1
	end
	local spline = catmullRom(p0, p1, p2, p3, t)
	local lo = math.min(p1, p2) - math.min(10, dist * 0.12)
	local hi = math.max(p1, p2) + math.min(10, dist * 0.12)
	return math.clamp(spline, math.max(0, lo), math.min(255, hi))
end

local laserRotAccum = 0
local laserBeatAccum = 0
local vljBeatAccum = 0
local vljAudioLast = 0

local function shiftColorHue(col3, deg)
	if not col3 or math.abs(deg) < 0.5 then return col3 end
	local h, s, v = col3:ToHSV()
	return Color3.fromHSV((h + deg / 360) % 1, s, v)
end

local function applyLaserLiveControl(pan255, tilt255, trans, onFlag, col3, widthMul, entry, elapsed, beatPhase, lc, instMirror)
	if type(lc) ~= 'table' then
		return pan255, tilt255, trans, onFlag, col3, widthMul
	end
	if lc.blackout then
		return pan255, tilt255, 1, false, col3, widthMul
	end

	local nx = ((pan255 - 128) / 127)
	local ny = ((tilt255 - 128) / 127)
	local nz = 0
	local qfx = lc.qfx or {}
	local fxMap = lc.fx or {}
	local l1, l2, l3, l4 = qfx.l1 or 'none', qfx.l2 or 'none', qfx.l3 or 'none', qfx.l4 or 'none'
	local totalB = math.max(1, entry.totalBeams or 12)
	local u01 = (totalB > 1) and ((entry.beamIdx - 1) / (totalB - 1)) or 0.5

	local sx = math.clamp(tonumber(lc.sizeX) or 100, 0, 200) / 100
	local sy = math.clamp(tonumber(lc.sizeY) or 100, 0, 200) / 100
	if lc.audioPunch or l1 == 'audioZoom' then
		local sub = (shared and shared.audioLevels and tonumber(shared.audioLevels.sub)) or 0
		local p = 0.65 + sub * 0.75
		sx *= p; sy *= p
	elseif l1 == 'beatZoom' then
		local pump = 0.6 + 0.55 * (1 - (beatPhase % 1)) ^ 2
		sx *= pump; sy *= pump
	elseif l1 == 'breathe' then
		local br = 0.65 + 0.45 * math.sin(beatPhase * math.pi)
		sx *= br; sy *= br
	elseif l1 == 'invertPulse' then
		local sWave = math.sin(beatPhase * math.pi * 2)
		sx *= (1 + 0.45 * sWave)
		sy *= (1 - 0.45 * sWave)
	elseif l1 == 'squeezeX' then
		sx *= (0.25 + 0.75 * math.abs(math.sin(beatPhase * math.pi)))
	elseif l1 == 'squeezeY' then
		sy *= (0.25 + 0.75 * math.abs(math.sin(beatPhase * math.pi)))
	end
	local lcSpread = math.clamp((tonumber(lc.spreadPct) or 100) / 100, 0.15, 2.0)
	local lcWidth = math.clamp((tonumber(lc.beamWidth) or 100) / 100, 0.1, 2.5)
	nx *= sx * lcSpread
	ny *= sy * lcSpread

	local rxDeg = tonumber(lc.rotX) or 0
	local ryDeg = tonumber(lc.rotY) or 0
	local rzDeg = laserRotAccum
	if l2 == 'spinZ' then
		rzDeg += beatPhase * 180
	elseif l2 == 'slowSpinZ' then
		rzDeg += beatPhase * 52
	elseif l2 == 'rockZ' then
		rzDeg += math.sin(beatPhase * math.pi * 2) * 42
	elseif l2 == 'rot3DX' then
		rxDeg += beatPhase * 180
	elseif l2 == 'rot3DY' then
		ryDeg += beatPhase * 180
	end

	if math.abs(rzDeg) > 0.5 then
		local r = math.rad(rzDeg)
		local cr, sr = math.cos(r), math.sin(r)
		nx, ny = nx * cr - ny * sr, nx * sr + ny * cr
	end

	if math.abs(rxDeg) > 0.5 then
		local r = math.rad(rxDeg)
		local cr, sr = math.cos(r), math.sin(r)
		ny, nz = ny * cr - nz * sr, ny * sr + nz * cr
	end

	if math.abs(ryDeg) > 0.5 then
		local r = math.rad(ryDeg)
		local cr, sr = math.cos(r), math.sin(r)
		nx, nz = nx * cr + nz * sr, -nx * sr + nz * cr
	end

	local persp = 1 / (1 + math.clamp(nz * 0.25, -0.45, 0.8))
	nx *= persp
	ny *= persp

	if l2 == 'waveBounce' then
		ny += math.sin(beatPhase * math.pi * 2) * 0.35
	elseif l2 == 'figure8' then
		nx += math.sin(beatPhase * math.pi * 2) * 0.28
		ny += math.sin(beatPhase * math.pi * 4) * 0.22
	elseif l2 == 'shake' or fxMap.jitter then
		local jPhase = elapsed * 26 + entry.beamIdx * 1.7
		nx += math.sin(jPhase) * 0.08
		ny += math.cos(jPhase * 1.3) * 0.08
	end

	nx += math.clamp(tonumber(lc.posX) or 0, -100, 100) / 100
	ny += math.clamp(tonumber(lc.posY) or 0, -100, 100) / 100

	if (lc.mirrorPair or instMirror) and ((entry.modelIdx or 1) % 2 == 0) then
		nx = -nx
	end

	local outPan = math.clamp(128 + nx * 127, 0, 255)
	local outTilt = math.clamp(128 + ny * 127, 0, 255)
	local outTrans = math.clamp(trans, 0, 1)
	local outOn = onFlag
	local outCol = col3

	local visPct = math.clamp(tonumber(lc.visiblePoints) or 100, 0, 100)
	if visPct < 99.5 and outOn then
		local maxVisIdx = math.floor((visPct / 100) * totalB + 0.001)
		if entry.beamIdx > maxVisIdx then
			outOn = false
			outTrans = 1
		end
	end

	local dens = math.clamp(math.round(tonumber(lc.density) or totalB), 2, totalB)
	if dens < totalB and outOn then
		local keep = false
		for k = 0, dens - 1 do
			local targetSlot = math.clamp(math.round(1 + (k / math.max(1, dens - 1)) * (totalB - 1)), 1, totalB)
			if targetSlot == entry.beamIdx then keep = true; break end
		end
		if not keep then
			outOn = false
			outTrans = 1
		end
	end

	if outOn then
		if l4 == 'wipeIn' or fxMap.wipeIn then
			local wipePos = (beatPhase % 1) * (totalB + 2)
			if entry.beamIdx > wipePos then outOn = false; outTrans = 1 end
		elseif l4 == 'chaser' or fxMap.chaser then
			local head = (beatPhase % 1) * totalB + 1
			local d = math.abs(entry.beamIdx - head)
			d = math.min(d, totalB - d)
			if d > 2.2 then outOn = false; outTrans = 1 else outTrans = math.clamp(outTrans + (d / 2.4) * 0.75, 0, 0.95) end
		elseif l4 == 'splitChase' then
			local half = (totalB + 1) * 0.5
			local distC = math.abs(entry.beamIdx - half)
			local waveC = (beatPhase % 1) * (totalB * 0.55)
			if math.abs(distC - waveC) > 1.6 then outOn = false; outTrans = 1 end
		elseif l4 == 'strobe' or fxMap.strobe then
			if ((beatPhase * 4) % 1) > 0.45 then outOn = false; outTrans = 1 end
		elseif l4 == 'randomSparkle' then
			local hVal = math.sin(entry.beamIdx * 12.9898 + math.floor(beatPhase * 8) * 78.233) * 43758.5453
			if (hVal - math.floor(hVal)) < 0.45 then outOn = false; outTrans = 1 end
		elseif l4 == 'fadeBeat' then
			local f = 1 - (beatPhase % 1)
			outTrans = math.clamp(1 - (1 - outTrans) * (f * f), 0, 1)
		end
	end

	local br = math.clamp(tonumber(lc.brightness) or 100, 0, 100) / 100
	if br <= 0.005 then
		outOn = false
		outTrans = 1
	elseif br < 0.995 and outOn then
		outTrans = math.clamp(1 - (1 - outTrans) * br, 0, 1)
	end

	local safeCut = math.clamp(tonumber(lc.horizonSafety) or 0, 0, 100)
	if safeCut > 0.5 and outOn then
		local floorTilt = 255 - (safeCut / 100) * 255
		if outTilt > floorTilt then
			outOn = false
			outTrans = 1
		end
	end

	if l3 == 'rainbow' or fxMap.rainbow then
		outCol = Color3.fromHSV((u01 + beatPhase * 0.5) % 1, 1, 1)
	elseif l3 == 'sweepLH' or fxMap.sweepLH then
		if shared and shared.getSweepColor then
			local cL = shared.getSweepColor('L')
			local cH = shared.getSweepColor('H')
			local mix = 0.5 + 0.5 * math.sin(u01 * math.pi * 2 + beatPhase * math.pi * 2)
			outCol = Color3.fromRGB(cL[1], cL[2], cL[3]):Lerp(Color3.fromRGB(cH[1], cH[2], cH[3]), mix)
		end
	elseif l3 == 'altLH' then
		if shared and shared.getSweepColor then
			local cP = ((entry.beamIdx % 2) == 1) and shared.getSweepColor('L') or shared.getSweepColor('H')
			outCol = Color3.fromRGB(cP[1], cP[2], cP[3])
		end
	elseif l3 == 'hueBeat' then
		local stepH = (math.floor(beatPhase) * 0.17) % 1
		outCol = Color3.fromHSV(stepH, 1, 1)
	elseif l3 == 'warmCold' then
		local mix = 0.5 + 0.5 * math.sin(beatPhase * math.pi * 2)
		outCol = Color3.fromRGB(255, 145, 25):Lerp(Color3.fromRGB(0, 215, 255), mix)
	elseif l3 == 'whiteFlash' then
		if (beatPhase % 1) < 0.22 then outCol = Color3.new(1, 1, 1) end
	elseif l3 == 'redCyanWhite' then
		local step = math.floor(beatPhase * 4) % 4
		if step == 0 then
			outCol = Color3.fromRGB(0, 225, 255)
		elseif step == 1 then
			outCol = Color3.fromRGB(255, 25, 35)
		elseif step == 2 then
			outCol = Color3.fromRGB(255, 255, 255)
		else
			outCol = Color3.fromRGB(255, 20, 30)
		end
	end

	local hueDeg = tonumber(lc.hueShift) or 0
	if math.abs(hueDeg) > 0.5 then
		outCol = shiftColorHue(outCol or Color3.fromRGB(0, 255, 180), hueDeg)
	end

	return outPan, outTilt, outTrans, outOn, outCol, (tonumber(widthMul) or 1) * lcWidth
end

local function evalQuickLaserShape(shape, u01, beamIdx, totalBeams, phase, spread, amp, freq, scrollSpeed, shapeFx, elapsed)
	local s = spread
	local a = amp
	local f = freq
	local el = tonumber(elapsed) or phase

	local uEff = (u01 + phase * (tonumber(scrollSpeed) or 0) * 0.5) % 1
	local x, y = 0, 0
	local on = true
	local trans = 0

	if shape == 'flatFan' then
		x = (u01 * 2 - 1) * s
		y = math.sin(phase * math.pi * 2) * a * 0.45
	elseif shape == 'horizonSweep' then
		x = (u01 * 2 - 1) * s
		y = math.sin(phase * math.pi * 2) * a * 0.85
	elseif shape == 'fanWave' then
		x = (u01 * 2 - 1) * s
		y = math.sin(u01 * math.pi * f + phase * math.pi * 2) * a * 0.7
	elseif shape == 'liquidSky' then
		x = (u01 * 2 - 1) * s
		y = (math.sin(u01 * math.pi * 2 * f + phase * math.pi * 2) * 0.55
			+ math.sin(u01 * math.pi * 3.7 * f - phase * math.pi * 3.2) * 0.30
			+ math.cos(u01 * math.pi * 1.3 + phase * math.pi * 1.4) * 0.15) * a * 0.85
	elseif shape == 'coneTunnel' or shape == 'circle' then
		local ang = uEff * math.pi * 2 + phase * math.pi * 2
		local r = (shape == 'circle') and s or (s * (0.55 + 0.35 * math.sin(phase * math.pi * 2 * math.max(0.5, f * 0.5)) * a))
		x = math.cos(ang) * r
		y = math.sin(ang) * r
	elseif shape == 'triangle' or shape == 'square' or shape == 'pentagon' or shape == 'hexagon' or shape == 'star5' or shape == 'star6' then
		local verts = (shape == 'triangle' and 3) or (shape == 'square' and 4) or (shape == 'pentagon' and 5) or (shape == 'hexagon' and 6) or (shape == 'star5' and 10) or 12
		local isStar = (shape == 'star5' or shape == 'star6')
		local seg = uEff * verts
		local i0 = math.floor(seg) % verts
		local i1 = (i0 + 1) % verts
		local frac = seg - math.floor(seg)
		local rot = phase * math.pi * 2
		local function vPos(vi)
			local ang = (vi / verts) * math.pi * 2 + rot
			local r = isStar and (((vi % 2) == 0) and s or (s * (0.36 + 0.2 * a))) or s
			return math.cos(ang) * r, math.sin(ang) * r
		end
		local x0, y0 = vPos(i0)
		local x1, y1 = vPos(i1)
		x = x0 + (x1 - x0) * frac
		y = y0 + (y1 - y0) * frac
	elseif shape == 'sineRibbon' then
		x = (u01 * 2 - 1) * s
		y = math.sin(u01 * math.pi * 2 * f - phase * math.pi * 2) * a * 0.9
	elseif shape == 'doubleFan' then
		local half = (beamIdx % 2 == 1) and 1 or -1
		local swing = math.sin(phase * math.pi * 2) * a * 0.8
		x = (u01 * 2 - 1) * s
		y = half * ((u01 * 2 - 1) * swing)
	elseif shape == 'spiral' then
		local ang = uEff * math.pi * 2 * math.max(1, f) + phase * math.pi * 2
		local r = uEff * s * (0.65 + 0.35 * a)
		x = math.cos(ang) * r
		y = math.sin(ang) * r
	elseif shape == 'lissajous' then
		local t = uEff * math.pi * 2 + phase * math.pi * 2
		local fx = math.max(1, math.round(f))
		local fy = fx + 1
		x = math.sin(fx * t) * s
		y = math.sin(fy * t + phase * math.pi) * (0.4 + 0.6 * a) * s
	elseif shape == 'spirograph' then
		local t = uEff * math.pi * 2 + phase * math.pi * 2
		local petals = math.max(3, math.round(f + 2))
		local r = s * (0.55 + 0.42 * math.cos(petals * t + phase * math.pi * 2) * a)
		x = math.cos(t) * r
		y = math.sin(t) * r
	elseif shape == 'ribbon3D' then
		local t = u01 * math.pi * 2 + phase * math.pi * 2
		local twist = math.sin(t * math.max(1, f)) * a
		x = (u01 * 2 - 1) * s * (0.65 + 0.35 * math.cos(phase * math.pi * 2))
		y = math.sin(t) * 0.55 * a + twist * 0.35
	elseif shape == 'chaserDots' then
		x = (u01 * 2 - 1) * s
		y = math.sin(phase * math.pi * 2 + u01 * math.pi) * a * 0.35
		local head = (phase % 1) * totalBeams + 1
		local d = math.abs(beamIdx - head)
		d = math.min(d, totalBeams - d)
		on = d <= 1.8
		trans = on and math.clamp(d / 2.2, 0, 0.85) or 1
	elseif shape == 'splitBeams' then
		local side = (u01 < 0.5) and -1 or 1
		local localU = (u01 < 0.5) and (u01 * 2) or ((u01 - 0.5) * 2)
		local open = 0.25 + 0.75 * (0.5 + 0.5 * math.sin(phase * math.pi * 2))
		x = side * (0.12 + localU * 0.88 * open) * s
		y = math.cos(phase * math.pi * 2) * a * 0.45 * side
	elseif shape == 'crossX' then
		local diag = (beamIdx % 2 == 1) and 1 or -1
		local p = (u01 * 2 - 1) * s
		local rot = phase * math.pi * 2 * (0.3 + 0.7 * a)
		local bx, by = p, p * diag
		x = bx * math.cos(rot) - by * math.sin(rot)
		y = bx * math.sin(rot) + by * math.cos(rot)
	elseif shape == 'audioScope' then
		local sub = (shared and shared.audioLevels and tonumber(shared.audioLevels.sub)) or 0
		local mid = (shared and shared.audioLevels and tonumber(shared.audioLevels.mid)) or 0
		x = (u01 * 2 - 1) * s * (0.55 + 0.45 * sub)
		y = (math.sin(u01 * math.pi * 2 * f + phase * math.pi * 2) * (0.15 + 0.85 * sub)
			+ math.cos(u01 * math.pi * 5 - phase * math.pi * 4) * mid * 0.35) * a
	elseif shape == 'splitOpen' then
		local half = (u01 < 0.5) and -1 or 1
		local localU = (u01 < 0.5) and (u01 * 2) or ((u01 - 0.5) * 2)
		local open = 0.5 - 0.5 * math.cos(phase * math.pi * 2)
		local centerGap = open * 0.55 * s
		local wingSpan = (0.04 + 0.96 * open) * 0.45 * s
		x = half * (centerGap + localU * wingSpan)
		y = math.sin(phase * math.pi * 2 + localU * math.pi) * a * 0.35
	elseif shape == 'beamBrushWave' then
		x = (u01 * 2 - 1) * s
		y = (math.sin(u01 * math.pi * 2 * f + phase * math.pi * 2) * 0.65
			+ math.cos(u01 * math.pi * 4 - phase * math.pi * 2) * 0.35) * a * 0.85
	elseif shape == 'silhouetteCurtain' then
		x = (u01 * 2 - 1) * s
		y = math.sin(phase * math.pi * 2 + u01 * math.pi * 1.5) * a * 0.55
		local maskCenter = 0.5 + 0.32 * math.sin(phase * math.pi * 2)
		local holeDist = math.abs(u01 - maskCenter)
		if holeDist < 0.14 then
			on = false
			trans = 1
		elseif holeDist < 0.22 then
			trans = math.clamp(1 - (holeDist - 0.14) / 0.08, 0, 1)
		end
	elseif shape == 'transverseRibbon' then
		local wave = math.sin(u01 * math.pi * 2 * f - phase * math.pi * 2)
		x = (u01 * 2 - 1) * s
		y = 0.04 + wave * a * 0.36
	elseif shape == 'writeOutFan' then
		x = (u01 * 2 - 1) * s
		y = math.sin(u01 * math.pi * 2 * f + phase * math.pi) * a * 0.65
		local cyc = phase % 2
		if cyc < 1 then
			if u01 > cyc then on = false; trans = 1 end
		else
			if u01 < (cyc - 1) then on = false; trans = 1 end
		end
	elseif shape == 'dualWingSplit' then
		local side = (u01 < 0.5) and -1 or 1
		local localU = (u01 < 0.5) and (1 - u01 * 2) or ((u01 - 0.5) * 2)
		local open = 0.25 + 0.75 * (0.5 + 0.5 * math.sin(phase * math.pi * 2))
		x = side * (0.06 + localU * 0.90 * open) * s
		y = 0.18 + math.sin(phase * math.pi * 2 + localU * math.pi * 0.85 * f) * a * 0.48 * side
	elseif shape == 'isoxoMatrix' then
		local plane = (beamIdx % 2 == 1) and 1 or -1
		local p = (u01 * 2 - 1) * s
		local tiltOsc = math.sin(phase * math.pi * 2) * a * 0.32
		x = p
		y = 0.22 + plane * (p * 0.42 + tiltOsc)
	elseif shape == 'canopySheet' then
		x = (u01 * 2 - 1) * s
		y = 0.38 + (math.sin(u01 * math.pi * 1.5 * f + phase * math.pi * 2) * 0.55
			+ math.cos(u01 * math.pi * 3.1 * f - phase * math.pi * 2.5) * 0.30) * a * 0.45
	elseif shape == 'cloneRound' then
		local cluster = math.floor(u01 * 4) % 4
		local locU = (u01 * 4) % 1
		local cx = ((cluster - 1.5) / 1.5) * s * 0.68
		local cy = math.sin(phase * math.pi * 2 + cluster * math.pi * 0.5) * a * 0.35
		local rad = s * 0.22 * (0.65 + 0.35 * math.cos(phase * math.pi * 2))
		local ang = locU * math.pi * 2 + phase * math.pi * 4
		x = cx + math.cos(ang) * rad
		y = cy + math.sin(ang) * rad
	elseif shape == 'multiZoneSlice' then
		x = (u01 * 2 - 1) * s
		y = math.sin(u01 * math.pi * f + phase * math.pi * 2) * a * 0.5
		local zPos = (u01 * 3) % 1
		local gap = 0.24 + 0.18 * math.sin(phase * math.pi * 2)
		if zPos > (1 - gap) then
			on = false
			trans = 1
		end
	elseif shape == 'curtainDrop' then
		x = (u01 * 2 - 1) * s
		y = (0.5 - 0.5 * math.cos(phase * math.pi * 2)) * a * 1.5 - a * 0.75 + math.sin(u01 * math.pi * 2 * f) * 0.12 * a
	elseif shape == 'crosshair' then
		if (beamIdx % 2) == 1 then
			x = (u01 * 2 - 1) * s
			y = math.sin(phase * math.pi * 2) * 0.04
		else
			x = math.cos(phase * math.pi * 2) * 0.04
			y = (u01 * 2 - 1) * a
		end
	elseif shape == 'bowtieGrow' then
		local half = (u01 < 0.5) and -1 or 1
		local localU = (u01 < 0.5) and (1 - u01 * 2) or ((u01 - 0.5) * 2)
		local p = math.clamp(el / 1.05, 0, 1)
		local grow = 0.03 + 0.97 * (p * p * (3 - 2 * p))
		local blade = ((beamIdx % 2) == 1) and 1 or -1
		x = half * localU * s
		y = blade * localU * grow * a * 0.85
	elseif shape == 'diamondLattice' then
		local diag = (beamIdx % 2 == 1) and 1 or -1
		local p = (u01 * 2 - 1) * s
		local splitY = 0.26 * (0.65 + 0.35 * math.sin(phase * math.pi * 2))
		x = p
		y = diag * (math.abs(p) * 0.95 - splitY)
	elseif shape == 'razorLine' then
		local r = (u01 * 2 - 1) * s
		local ang = phase * math.pi * 2 * math.max(0.5, f * 0.5)
		x = math.cos(ang) * r
		y = math.sin(ang) * r * a
	elseif shape == 'propeller' then
		local qtr = math.floor(u01 * 4) % 4
		local locU = (u01 * 4) % 1
		local baseAng = (qtr * math.pi * 0.5) + phase * math.pi * 2.2 * math.max(0.5, f * 0.5)
		local spreadAng = (locU - 0.5) * 0.42
		local r = s * (0.18 + 0.82 * ((beamIdx % 3 == 0) and 1 or 0.72))
		x = math.cos(baseAng + spreadAng) * r
		y = math.sin(baseAng + spreadAng) * r * a
	elseif shape == 'starburst' then
		local ang = u01 * math.pi * 2 + phase * math.pi * 0.4
		local r = s * ((beamIdx % 2 == 0) and 1.0 or (0.48 + 0.32 * math.sin(phase * math.pi * 2)))
		x = math.cos(ang) * r
		y = math.sin(ang) * r * a
	elseif shape == 'singleScan' then
		local angDeg
		if el < 0.90 then
			angDeg = 90
		elseif el < 2.25 then
			local k = (el - 0.90) / 1.35
			local sm = k * k * (3 - 2 * k)
			angDeg = 90 + 125 * sm
		else
			local k = math.clamp((el - 2.25) / 0.50, 0, 1)
			local sm = k * k * (3 - 2 * k)
			angDeg = 215 - 35 * sm
		end
		local rad = math.rad(angDeg)
		local j = (u01 - 0.5) * 0.04
		x = math.cos(rad) * s * 0.92 + j
		y = math.sin(rad) * a * 0.92 + j
		if beamIdx > 3 then on = false; trans = 1 end
	elseif shape == 'fanBloom' then
		local p = math.clamp(el / 0.95, 0, 1)
		local sm = p * p * (3 - 2 * p)
		local distC = math.abs(u01 - 0.5) * 2
		local bottomEdge = -0.55 + 1.38 * sm
		x = (u01 * 2 - 1) * s * (0.28 + 0.72 * sm)
		y = math.clamp((bottomEdge + (1 - distC) * 0.25 * (1 - sm) + distC * 0.20 * sm) * a, -a, a)
	elseif shape == 'pulseDiamond' then
		local isFlat = (math.floor(phase * 2) % 2) == 1
		local p = (u01 * 2 - 1) * s
		if isFlat then
			x = p
			y = ((beamIdx % 2 == 1) and 1 or -1) * 0.06 * a
		else
			local diag = (beamIdx % 2 == 1) and 1 or -1
			x = p * 0.55
			y = diag * (0.45 - math.abs(p) * 0.42) * a
		end
	elseif shape == 'dualHubX' then
		local hubIdx = (beamIdx % 2 == 1) and -1 or 1
		local hubSep = 0.28 + 0.14 * math.sin(phase * math.pi)
		local locT = (u01 * 2 - 1)
		local slope = ((beamIdx % 4) < 2) and 1 or -1
		x = hubIdx * hubSep * s + locT * s * 0.68
		y = locT * slope * a * 0.82
	elseif shape == 'sHook' then
		local t = u01 * 2 - 1
		local spin = phase * math.pi * 2
		x = (t * 0.65 + math.sin(t * math.pi + spin) * 0.30) * s
		y = math.sin(t * math.pi * 0.7 + spin) * a * 0.82
	elseif shape == 'portalArch' then
		if el < 0.65 then
			local t = u01 * 2 - 1
			local pinch = 1 - 0.65 * math.clamp(el / 0.65, 0, 1)
			x = t * s * pinch
			y = (1 - t * t * 1.45) * a * 0.75 - a * 0.1
		else
			local col = math.floor(u01 * 4) % 4
			local loc = ((u01 * 4) % 1) * 2 - 1
			x = ((col - 1.5) / 1.5) * s * 0.74 + loc * 0.03 * s
			y = loc * a * 0.92
		end
	elseif shape == 'vertPillars' then
		local col = math.floor(u01 * 4) % 4
		local loc = ((u01 * 4) % 1) * 2 - 1
		x = ((col - 1.5) / 1.5) * s * 0.74 + loc * 0.03 * s
		y = loc * a * 0.92
	elseif shape == 'butterflyLoop' then
		local ang = u01 * math.pi * 2
		local p = math.clamp(el / 1.6, 0, 1)
		local grow = 0.25 + 0.75 * (p * p * (3 - 2 * p))
		local lobeX = 0.52 + 0.48 * math.abs(math.cos(ang * 2 + phase * math.pi * 0.8))
		local lobeY = 0.55 + 0.45 * math.cos(ang * 2 - phase * math.pi * 0.8)
		x = math.cos(ang) * s * lobeX * grow
		y = math.sin(ang) * a * lobeY * 0.88
	elseif shape == 'dotRingRays' then
		if (beamIdx % 4) == 0 then
			local headAng = ((beamIdx / 4) / math.max(1, math.floor(totalBeams / 4))) * math.pi * 2 + phase * math.pi
			x = math.cos(headAng) * s * 0.62
			y = math.sin(headAng) * a * 0.62 - ((phase * 2 + beamIdx * 0.2) % 1) * a * 0.55
		else
			local segs = 6
			local seg = uEff * segs
			local i0 = math.floor(seg) % segs
			local i1 = (i0 + 1) % segs
			local frac = seg - math.floor(seg)
			local rot = phase * math.pi * 0.5
			local a0, a1 = (i0 / segs) * math.pi * 2 + rot, (i1 / segs) * math.pi * 2 + rot
			local x0, y0 = math.cos(a0) * s * 0.62, math.sin(a0) * a * 0.62
			local x1, y1 = math.cos(a1) * s * 0.62, math.sin(a1) * a * 0.62
			x = x0 + (x1 - x0) * frac
			y = y0 + (y1 - y0) * frac
			if (beamIdx % 2) == 0 then on = false; trans = 1 end
		end
	else
		x = (u01 * 2 - 1) * s
		y = 0
	end

	local brushW = 1
	if shape == 'beamBrushWave' then
		brushW = 0.45 + 1.15 * (0.5 + 0.5 * math.sin(u01 * math.pi * 2 * f - phase * math.pi * 3))
	end

	if shapeFx == 'wave' then
		y += math.sin(u01 * math.pi * 4 + phase * math.pi * 4) * 0.28
	elseif shapeFx == 'inwardWave' then
		local distC = math.abs(u01 - 0.5) * 2
		y += math.sin(distC * math.pi * 3 * f + phase * math.pi * 4) * 0.42 * a
	elseif shapeFx == 'loop' then
		local ang = phase * math.pi * 4 + u01 * math.pi * 2
		x += math.cos(ang) * 0.16
		y += math.sin(ang) * 0.16
	elseif shapeFx == 'roll' then
		y *= math.cos(phase * math.pi * 2)
	elseif shapeFx == 'twist' then
		local ang = (u01 - 0.5) * math.pi * 1.6 * math.sin(phase * math.pi * 2)
		x, y = x * math.cos(ang) - y * math.sin(ang), x * math.sin(ang) + y * math.cos(ang)
	elseif shapeFx == 'explode' then
		local pulse = 0.2 + 0.9 * (phase % 1)
		x *= pulse; y *= pulse
	elseif shapeFx == 'split' then
		local half = (u01 < 0.5) and -1 or 1
		local open = 0.5 - 0.5 * math.cos(phase * math.pi * 2)
		x = half * (open * 0.42 * s + math.abs(x) * (0.15 + 0.85 * open))
	elseif shapeFx == 'sweep' then
		local head = (phase * 1.2) % 1
		local d = math.abs(u01 - head)
		d = math.min(d, 1 - d)
		local band = math.clamp(1 - d / 0.22, 0, 1)
		trans = math.max(trans, 1 - (band * band * 0.92 + 0.08))
		brushW *= (0.55 + 0.95 * band)
	elseif shapeFx == 'silhouette' then
		local m1 = (0.5 + 0.35 * math.sin(phase * math.pi * 2))
		local m2 = (0.5 - 0.35 * math.sin(phase * math.pi * 2))
		if math.abs(u01 - m1) < 0.10 or math.abs(u01 - m2) < 0.08 then
			on = false
			trans = 1
		end
	elseif shapeFx == 'brushOsc' then
		brushW = 0.45 + 1.15 * (0.5 + 0.5 * math.sin(u01 * math.pi * 3 - phase * math.pi * 4))
	elseif shapeFx == 'writeOut' then
		local cyc = phase % 2
		if cyc < 1 then
			if u01 > cyc then on = false; trans = 1 end
		else
			if u01 < (cyc - 1) then on = false; trans = 1 end
		end
	elseif shapeFx == 'softEnds' then
		local edgeDist = math.min(u01, 1 - u01)
		local soft = math.clamp(edgeDist / 0.22, 0, 1)
		trans = math.max(trans, 1 - soft * soft)
	end

	y = math.clamp(y * 0.58 + 0.26, -0.10, 0.95)
	return math.clamp(128 + x * 127, 0, 255), math.clamp(128 + y * 127, 0, 255), on, trans, brushW
end

local function stepVirtualLaserJockey(dt)
	local vlj = shared and shared.laserVLJ
	if not (vlj and vlj.enabled and shared.showfile) then return end

	local shouldSwitch = false
	if vlj.source == 'audio' then
		local sub = (shared.audioLevels and tonumber(shared.audioLevels.sub)) or 0
		local now = os.clock()
		if sub >= 0.58 and (now - vljAudioLast) >= 1.2 then
			vljAudioLast = now
			shouldSwitch = true
		end
	else
		local bpm = (shared.getEffectiveBpm and shared.getEffectiveBpm()) or 120
		local beatsNeeded = math.max(1, tonumber(vlj.beats) or 8)
		vljBeatAccum += dt * (bpm / 60)
		if vljBeatAccum >= beatsNeeded then
			vljBeatAccum = 0
			shouldSwitch = true
		end
	end
	if not shouldSwitch then return end

	local cues = {}
	shared.iterAllWindows(function(w)
		if w.kind == 'effect' and w.slots then
			for sk, sl in w.slots do
				if type(sl) == 'table' and isLaserEffect(sl) then
					table.insert(cues, {key = `{w.id}:{sk}`, data = sl})
				end
			end
		end
	end)
	if #cues == 0 then return end
	table.sort(cues, function(a, b) return a.key < b.key end)

	local nextIdx
	if vlj.mode == 'random' and #cues > 1 then
		repeat
			nextIdx = math.random(1, #cues)
		until nextIdx ~= vlj.lastIdx
	else
		nextIdx = ((tonumber(vlj.lastIdx) or 0) % #cues) + 1
	end
	vlj.lastIdx = nextIdx
	local pick = cues[nextIdx]
	if pick then
		fx.start(pick.key, pick.data, true)
		if vlj.autoFx and shared.setLaserLC then
			local l1Pool = {'none', 'beatZoom', 'breathe', 'invertPulse'}
			local l2Pool = {'none', 'spinZ', 'rockZ', 'rot3DY'}
			local l3Pool = {'none', 'rainbow', 'sweepLH', 'warmCold'}
			shared.setLaserLC({qfx = {
				l1 = l1Pool[math.random(1, #l1Pool)],
				l2 = l2Pool[math.random(1, #l2Pool)],
				l3 = l3Pool[math.random(1, #l3Pool)],
			}}, true, false)
		end
	end
end

function fx.step(dt)
	stepVirtualLaserJockey(dt)

	local globalLC = shared and shared.laserLC
	if globalLC then

		if globalLC.autoZoomTarget ~= nil then
			local tgt = tonumber(globalLC.autoZoomTarget) or 100
			local step = dt * 160
			local curX = tonumber(globalLC.sizeX) or 100
			local curY = tonumber(globalLC.sizeY) or 100
			local nextX = (math.abs(tgt - curX) <= step) and tgt or (curX + math.sign(tgt - curX) * step)
			local nextY = (math.abs(tgt - curY) <= step) and tgt or (curY + math.sign(tgt - curY) * step)
			globalLC.sizeX = nextX
			globalLC.sizeY = nextY
			if nextX == tgt and nextY == tgt then
				globalLC.autoZoomTarget = nil
			end
			shared.emit('laserLCChanged', {sizeX = nextX, sizeY = nextY})
		end
		if not globalLC.freeze then
			laserRotAccum = (laserRotAccum + dt * (tonumber(globalLC.rotZ) or 0)) % 360
			local bpmNow = (shared.getEffectiveBpm and shared.getEffectiveBpm()) or 120
			laserBeatAccum += dt * (bpmNow / 60)
		end
	end

	if next(running) == nil then return end

	fixtureEngine.clearEffectChannels()

	local toFinalize = {}
	local dirtyUnits = {}

	for key, inst in running do
		if isCascade3DEffect(inst.data) then
			local cEng = shared and shared.cascade3dEngine
			if cEng and cEng.stepInstance then
				local done = cEng.stepInstance(inst, dt, dirtyUnits, fixtureEngine, shared)
				if done then
					table.insert(toFinalize, key)
				end
			elseif inst.stopping then
				table.insert(toFinalize, key)
			end
			continue
		elseif isPixelEffect(inst.data) then
			local frames = inst.data.frames
			if frames and #frames > 0 then
				local sels = shared.resolveGroupSelections(inst.data.group)
				if #sels == 0 then sels = inst.data.selections or inst.fallback or {} end
				local units = fixtureEngine.resolveSelections(sels, false)
				if #units > 0 then
					local rawFps = inst.data.fpsFader or inst.data.fps
					local resolvedFps = (shared.resolveNumber and rawFps ~= nil) and shared.resolveNumber(rawFps, tonumber(inst.data.fps) or 8) or (tonumber(inst.data.fps) or 8)
					local fps = math.clamp(resolvedFps, 0.5, 60)
					local rateScalar = shared.getMasterScalar('rate', 1)
					inst.pixelTime = (inst.pixelTime or 0) + dt * fps * rateScalar
					local rawF = math.floor(inst.pixelTime)
					local loop = (inst.data.loop ~= false)
					local fIdx = loop and ((rawF % #frames) + 1) or math.clamp(rawF + 1, 1, #frames)
					local fr = frames[fIdx]
					local cells = fr and fr.cells or {}
					local cellCnt = math.max(1, #cells)
					local grpRepeat = tonumber(inst.data.groupRepeat)
					local perFix = math.max(1, tonumber(inst.data.perFixtureCount) or cellCnt)

					local modelOrder = {}
					local modelUnits = {}
					for _, u in ipairs(units) do
						local mk = u.model or '__single__'
						if not modelUnits[mk] then
							modelUnits[mk] = {}
							table.insert(modelOrder, mk)
						end
						table.insert(modelUnits[mk], u)
					end
					for mIdx, mk in ipairs(modelOrder) do
						local mList = modelUnits[mk]
						for localIdx, u in ipairs(mList) do
							local cellIdx
							if grpRepeat and grpRepeat >= 1 then
								local blockIdx = ((mIdx - 1) % grpRepeat)
								cellIdx = ((blockIdx * perFix + (localIdx - 1)) % cellCnt) + 1
							else
								cellIdx = ((localIdx - 1) % cellCnt) + 1
							end
							local cell = cells[cellIdx]
							if cell then
								local dimVal = math.clamp(tonumber(cell.dim) or 0, 0, 100)
								fixtureEngine.writeEffectChannel(u, 'dim', dimVal, false)
								inst.touched[u] = inst.touched[u] or {}
								inst.touched[u].dim = true
								if type(cell.color) == 'table' and #cell.color >= 3 then
									fixtureEngine.writeEffectChannel(u, 'red', (cell.color[1] / 255) * 100, false)
									fixtureEngine.writeEffectChannel(u, 'green', (cell.color[2] / 255) * 100, false)
									fixtureEngine.writeEffectChannel(u, 'blue', (cell.color[3] / 255) * 100, false)
									inst.touched[u].red = true
									inst.touched[u].green = true
									inst.touched[u].blue = true
								end
								if inst.touchedUnits then inst.touchedUnits[u] = true end
								dirtyUnits[u] = true
							end
						end
					end
					if inst.stopping or (not loop and rawF >= #frames) then
						table.insert(toFinalize, key)
					end
				elseif inst.stopping then
					table.insert(toFinalize, key)
				end
			else
				table.insert(toFinalize, key)
			end
			continue
		elseif isLaserEffect(inst.data) then
			local lc = shared and shared.laserLC
			local lcSpeed = (lc and not lc.freeze) and (math.clamp(tonumber(lc.speed) or 100, 0, 400) / 100) or (lc and lc.freeze and 0 or 1)
			local rateScalar = shared.getMasterScalar('rate', 1)

			if inst.data.kind == 'quickLaser' and fixtureEngine.resolveLaserBeamUnits then
				local sels = shared.resolveGroupSelections(inst.data.group)
				if #sels == 0 and inst.data.group == nil then
					sels = inst.data.selections or inst.fallback or {}
				end
				local beamEntries = fixtureEngine.resolveLaserBeamUnits(sels)
				local defBpm = (shared.getEffectiveBpm and shared.getEffectiveBpm()) or 120
				local rawBpm = inst.data.bpm
				local bpmVal = (rawBpm == nil or rawBpm == 'master') and defBpm or (shared.resolveNumber(rawBpm, defBpm) or defBpm)
				local cycleDt = (math.max(0, bpmVal) / 60) * rateScalar * lcSpeed * dt
				inst.qlPhase = (inst.qlPhase or 0) + cycleDt * 0.5
				inst.qlElapsed = (inst.qlElapsed or 0) + dt * lcSpeed

				local shape = tostring(inst.data.shape or 'liquidSky')
				local spread = math.clamp((shared.resolveNumber(inst.data.spread, 85) or 85) / 100, 0.1, 1.0)
				local amp = math.clamp((shared.resolveNumber(inst.data.waveAmp, 75) or 75) / 100, 0, 1.0)
				local freq = math.clamp(shared.resolveNumber(inst.data.waveFreq, 2) or 2, 0.5, 6)
				local scrollSpd = shared.resolveNumber(inst.data.scrollSpeed, 0) or 0
				local shapeFx = tostring(inst.data.shapeFx or 'none')
				local bMode = tostring(inst.data.beamMode or 'beams')
				local isSheetMode = (bMode == 'sheet')
				local isHybridMode = (bMode == 'hybrid')
				local isTransMode = (bMode == 'transverse')
				local cMode = tostring(inst.data.colorMode or 'fixture')
				local instMirror = (inst.data.mirrorPair == true)
				local instDensity = tonumber(inst.data.density)
				local effLC = lc
				if instDensity and lc then
					effLC = table.clone(lc)
					effLC.density = math.min(tonumber(lc.density) or 32, instDensity)
				end

				if not inst.stopping then
					for _, entry in ipairs(beamEntries) do
						local nB = math.max(1, entry.totalBeams or 32)
						local u01 = (nB > 1) and ((entry.beamIdx - 1) / (nB - 1)) or 0.5
						local p255, t255, bOn, bTrans, brushW = evalQuickLaserShape(shape, u01, entry.beamIdx, nB, inst.qlPhase, spread, amp, freq, scrollSpd, shapeFx, inst.qlElapsed)

						local p255B, t255B = nil, nil
						if isTransMode then
							local nextIdx = math.min(nB, entry.beamIdx + 1)
							local uNext = (nB > 1) and ((nextIdx - 1) / (nB - 1)) or 0.5
							p255B, t255B = evalQuickLaserShape(shape, uNext, nextIdx, nB, inst.qlPhase, spread, amp, freq, scrollSpd, shapeFx, inst.qlElapsed)
							if entry.beamIdx >= nB then
								bOn = false
								bTrans = 1
							end
						end

						local baseCol = nil
						if shapeFx == 'colorWing' or cMode == 'colorWing' then
							local cL = (shared.getSweepColor and shared.getSweepColor('L')) or {165, 50, 255}
							local cH = (shared.getSweepColor and shared.getSweepColor('H')) or {0, 235, 255}
							local wingMix = math.abs(u01 - 0.5) * 2
							baseCol = Color3.fromRGB(cL[1], cL[2], cL[3]):Lerp(Color3.fromRGB(cH[1], cH[2], cH[3]), wingMix)
						elseif cMode == 'splitLH' and shared.getSweepColor then
							local cPick = (u01 < 0.5) and shared.getSweepColor('L') or shared.getSweepColor('H')
							baseCol = Color3.fromRGB(cPick[1], cPick[2], cPick[3])
						elseif cMode == 'purpleCyan' then
							local pCol = Color3.fromRGB(165, 40, 255)
							local cCol = Color3.fromRGB(0, 235, 255)
							baseCol = (u01 < 0.45) and pCol or cCol
						elseif cMode == 'redWhite' then
							baseCol = ((entry.beamIdx % 2) == 1) and Color3.fromRGB(255, 25, 35) or Color3.fromRGB(245, 245, 255)
						elseif cMode == 'rainbow' then
							baseCol = Color3.fromHSV((u01 + inst.qlPhase * 0.5) % 1, 1, 1)
						elseif cMode == 'sweepLH' and shared.getSweepColor then
							local cL = shared.getSweepColor('L')
							local cH = shared.getSweepColor('H')
							local mix = 0.5 + 0.5 * math.sin(u01 * math.pi * 2 + inst.qlPhase * math.pi * 2)
							baseCol = Color3.fromRGB(cL[1], cL[2], cL[3]):Lerp(Color3.fromRGB(cH[1], cH[2], cH[3]), mix)
						elseif cMode == 'altLH' and shared.getSweepColor then
							local cPick = ((entry.beamIdx % 2) == 1) and shared.getSweepColor('L') or shared.getSweepColor('H')
							baseCol = Color3.fromRGB(cPick[1], cPick[2], cPick[3])
						elseif cMode == 'manual' and type(inst.data.color) == 'table' and #inst.data.color >= 3 then
							baseCol = Color3.fromRGB(tonumber(inst.data.color[1]) or 255, tonumber(inst.data.color[2]) or 255, tonumber(inst.data.color[3]) or 255)
						end

						local rawW = (tonumber(inst.data.width) or 1) * (tonumber(brushW) or 1)
						local mirrorThis = instMirror and not isTransMode
						local fPan, fTilt, fTrans, fOn, fCol, fW = applyLaserLiveControl(
							p255, t255, bTrans, bOn, baseCol, rawW, entry, inst.qlElapsed, laserBeatAccum, effLC, mirrorThis
						)
						local fPanB, fTiltB = nil, nil
						if isTransMode and p255B then
							fPanB, fTiltB = applyLaserLiveControl(
								p255B, t255B, bTrans, bOn, baseCol, rawW, entry, inst.qlElapsed, laserBeatAccum, effLC, mirrorThis
							)
						end
						local isCoreRay = isHybridMode and (entry.beamIdx == 1 or entry.beamIdx == nB or entry.beamIdx == math.floor(nB * 0.5) or (entry.beamIdx % 5 == 1))
						local effBright = isHybridMode and (isCoreRay and 1.95 or 1.55) or (isSheetMode and 1.65 or (isTransMode and 2.1 or 1.65))
						local effTrans = fTrans
						if isSheetMode then
							effTrans = math.clamp(fTrans + 0.34, 0.34, 0.94)
						elseif isHybridMode and not isCoreRay then
							effTrans = math.clamp(fTrans + 0.42, 0.42, 0.95)
						elseif isTransMode then
							effTrans = math.clamp(fTrans + 0.05, 0.05, 0.92)
						end

						entry.unit.laserFx = {
							active = true,
							on = fOn,
							trans = effTrans,
							emission = 1,
							bright = effBright,
							hotCore = (isHybridMode and isCoreRay),
							isCoreRay = isCoreRay,
							width = fW or rawW,
							width0 = isTransMode and math.clamp((fW or rawW) * 0.28, 0.10, 0.75) or 0.03,
							beamMode = bMode,
							density = instDensity or nB,
							spread = spread,
							segments = 1,
							faceCamera = true,
							curve0 = 0,
							curve1 = 0,
							pan = fPan,
							tilt = fTilt,
							panB = fPanB,
							tiltB = fTiltB,
							depthA = math.sin(u01 * math.pi * 2 + inst.qlPhase * math.pi * 2) * amp * 0.45,
							depthB = math.sin((u01 + 1 / nB) * math.pi * 2 + inst.qlPhase * math.pi * 2) * amp * 0.45,
							color3 = fCol,
							forceColor = (fCol ~= nil),
							forceWidth = true,
							colorMode = 'auto',
							directAim = true,
						}
						inst.touchedLaser[entry.unit] = true
						dirtyUnits[entry.unit] = true
					end
				end
				if inst.stopping then
					table.insert(toFinalize, key)
				end
				continue
			end

			local cat = getLaserCatalog()
			local frames = inst.data.frames
			local defFc = (inst.data.fc == true)
			local defFw = (inst.data.fw == true)
			local rawFps = inst.data.fpsFader or inst.data.fps
			local defFps = (shared.resolveNumber and rawFps ~= nil) and shared.resolveNumber(rawFps, tonumber(inst.data.fps) or 10) or tonumber(inst.data.fps)
			local defLoop = inst.data.loop
			if inst.data.kind == 'laserPreset' and cat then
				local decoded = cat.getById(inst.data.presetId)
				if decoded then
					frames = decoded.frames
					if inst.data.fc == nil then defFc = decoded.fc == true end
					if inst.data.fw == nil then defFw = decoded.fw == true end
					if defFps == nil then defFps = decoded.fps end
					if defLoop == nil then defLoop = decoded.loop ~= false end
				end
			end
			if frames and #frames > 0 and fixtureEngine.resolveLaserBeamUnits then
				local sels = shared.resolveGroupSelections(inst.data.group)
				if #sels == 0 and inst.data.group == nil then
					sels = inst.data.selections or inst.fallback or {}
				end
				local beamEntries = fixtureEngine.resolveLaserBeamUnits(sels)
				local fps = math.clamp(defFps or 10, 1, 60)
				local speedMul = (shared.resolveNumber and inst.data.speed ~= nil) and shared.resolveNumber(inst.data.speed, 1) or (tonumber(inst.data.speed) or 1)
				local loop = (defLoop ~= false)
				local isSnapMode = (inst.data.interpMode == 'snap')

				local frameIdx = 1
				local nextFrameIdx = 1
				local prevFrameIdx = 1
				local afterFrameIdx = 1
				local blendAlpha = 0
				local finishedOnce = false
				if inst.data.staticFrameIdx then
					frameIdx = math.clamp(math.round(inst.data.staticFrameIdx), 1, #frames)
					prevFrameIdx = frameIdx
					nextFrameIdx = frameIdx
					afterFrameIdx = frameIdx
					blendAlpha = 0
				else
					inst.laserTime = (inst.laserTime or 0) + dt * fps * speedMul * rateScalar * lcSpeed
					local rawF = math.floor(inst.laserTime)
					blendAlpha = isSnapMode and 0 or (inst.laserTime - rawF)
					if loop then
						frameIdx = (rawF % #frames) + 1
						nextFrameIdx = ((rawF + 1) % #frames) + 1
						prevFrameIdx = ((rawF - 1) % #frames) + 1
						afterFrameIdx = ((rawF + 2) % #frames) + 1
					elseif rawF >= #frames then
						frameIdx = #frames
						prevFrameIdx = math.max(1, #frames - 1)
						nextFrameIdx = #frames
						afterFrameIdx = #frames
						blendAlpha = 0
						finishedOnce = true
					else
						frameIdx = rawF + 1
						prevFrameIdx = math.max(1, frameIdx - 1)
						nextFrameIdx = math.min(frameIdx + 1, #frames)
						afterFrameIdx = math.min(frameIdx + 2, #frames)
					end
				end

				local frame = frames[frameIdx]
				local prevFrame = frames[prevFrameIdx] or frame
				local nextFrame = frames[nextFrameIdx] or frame
				local afterFrame = frames[afterFrameIdx] or nextFrame
				if frame and not inst.stopping then
					local beamsArr = frame.beams or {}
					local posArr = frame.pos or {}
					local prevPosArr = prevFrame.pos or posArr
					local nextBeamsArr = nextFrame.beams or beamsArr
					local nextPosArr = nextFrame.pos or posArr
					local afterPosArr = afterFrame.pos or nextPosArr
					local cMode = inst.data.colorMode or 'auto'
					local isDirectAim = (inst.data.kind == 'laserFrames')
					local beatPhase = (inst.laserTime or 0) / math.max(1, #frames)
					for _, entry in ipairs(beamEntries) do
						local bState, pState, ppState, nbState, npState, apState
						if cat and cat.sampleFrameSlot then
							bState, pState = cat.sampleFrameSlot(beamsArr, posArr, entry.beamIdx, entry.totalBeams)
							local _, tmpPrevP = cat.sampleFrameSlot(nil, prevPosArr, entry.beamIdx, entry.totalBeams)
							ppState = tmpPrevP or pState
							nbState, npState = cat.sampleFrameSlot(nextBeamsArr, nextPosArr, entry.beamIdx, entry.totalBeams)
							nbState = nbState or bState
							npState = npState or pState
							local _, tmpAfterP = cat.sampleFrameSlot(nil, afterPosArr, entry.beamIdx, entry.totalBeams)
							apState = tmpAfterP or npState
						else
							local bN = math.clamp(entry.beamIdx, 1, math.max(1, #beamsArr))
							bState = beamsArr[bN]
							pState = posArr[bN]
							ppState = prevPosArr[bN] or pState
							nbState = nextBeamsArr[bN] or bState
							npState = nextPosArr[bN] or pState
							apState = afterPosArr[bN] or npState
						end

						local onA = bState and (bState.on ~= false) or false
						local onB = nbState and (nbState.on ~= false) or false
						local tA = onA and ((bState and tonumber(bState.trans)) or 0) or 1
						local tB = onB and ((nbState and tonumber(nbState.trans)) or 0) or 1
						local eA = (bState and tonumber(bState.emission)) or 1
						local eB = (nbState and tonumber(nbState.emission)) or eA
						local wA = (bState and tonumber(bState.width)) or 1
						local wB = (nbState and tonumber(nbState.width)) or wA
						local pan0 = (ppState and tonumber(ppState.pan)) or 128
						local panA = (pState and tonumber(pState.pan)) or 128
						local panB = (npState and tonumber(npState.pan)) or panA
						local pan3 = (apState and tonumber(apState.pan)) or panB
						local tilt0 = (ppState and tonumber(ppState.tilt)) or 128
						local tiltA = (pState and tonumber(pState.tilt)) or 128
						local tiltB = (npState and tonumber(npState.tilt)) or tiltA
						local tilt3 = (apState and tonumber(apState.tilt)) or tiltB

						local a = blendAlpha
						local moveDist = math.sqrt((panB - panA) ^ 2 + (tiltB - tiltA) ^ 2)
						local interpTrans = isSnapMode and tA or (tA + (tB - tA) * a)
						local interpEmit = eA + (eB - eA) * a
						local interpWidth = wA + (wB - wA) * a
						local interpPan = isSnapMode and panA or synthLaserAxis(pan0, panA, panB, pan3, a, moveDist)
						local interpTilt = isSnapMode and tiltA or synthLaserAxis(tilt0, tiltA, tiltB, tilt3, a, moveDist)

						local colA = parseHexColorCached(bState)
						local colB = parseHexColorCached(nbState)
						local col3 = (colA and colB) and colA:Lerp(colB, a) or colA

						local baseOn = onA or (not isSnapMode and onB and interpTrans < 0.99)
						local fPan, fTilt, fTrans, fOn, fCol, fW = applyLaserLiveControl(
							interpPan, interpTilt, interpTrans, baseOn, col3, interpWidth, entry, inst.laserTime or 0, laserBeatAccum, lc, false
						)

						entry.unit.laserFx = {
							active = true,
							on = fOn,
							trans = fTrans,
							emission = interpEmit,
							width = fW or interpWidth,
							pan = fPan,
							tilt = fTilt,
							color3 = fCol,
							forceColor = defFc or (fCol ~= nil and col3 == nil),
							forceWidth = defFw,
							colorMode = cMode,
							directAim = isDirectAim,
						}
						inst.touchedLaser[entry.unit] = true
						dirtyUnits[entry.unit] = true
					end
				end
				if inst.stopping or finishedOnce then
					table.insert(toFinalize, key)
				end
			else
				table.insert(toFinalize, key)
			end
			continue
		end

		local layers = inst.data and inst.data.layers or {}
		local allLayersFinished = (#layers > 0)
		local anyLayerAlive = false

		for layerIdx, layer in layers do
			local isSingle = layer.singleShot == true

			local layerFadeDur = 0
			if layer.fade ~= nil then
				layerFadeDur = math.max(0, shared.resolveNumber(layer.fade, 0) or 0)
			end
			local lFade = inst.layerFade[layerIdx]
			if lFade == nil then lFade = inst.fadeAlpha or 0 end
			if inst.stopping then
				if layerFadeDur > 0.01 then
					lFade = math.max(0, lFade - dt / layerFadeDur)
				else
					lFade = 0
				end
			else
				if layerFadeDur > 0.01 then
					lFade = math.min(1, lFade + dt / layerFadeDur)
				else
					lFade = 1
				end
			end
			inst.layerFade[layerIdx] = lFade
			if lFade > 0 then
				anyLayerAlive = true
			end
			if inst.stopping and lFade <= 0 then
				continue
			end

			if not isSingle then
				allLayersFinished = false
			end

			local attr = layer.attribute
			if not attr then
				continue
			end

			local sels = fx.layerSelections(inst, layer)
			local units = fixtureEngine.resolveSelectionsForAttr(sels, attr, false)
			local n = #units
			if n == 0 then
				continue
			end

			local defaultBpm = (shared.getEffectiveBpm and shared.getEffectiveBpm()) or shared.getMasterValue('bpm') or 120
			local useMasterBpm = (layer.bpm == nil or layer.bpm == 'master' or (layer.bpm == 60 and not layer.bpmCustom))
			local bpmVal = useMasterBpm and defaultBpm or (shared.resolveNumber(layer.bpm, defaultBpm) or defaultBpm)
			local bpm = math.max(0, bpmVal)
			local rateScalar = shared.getMasterScalar('rate', 1)
			local sizeScalar = shared.getMasterScalar('size', 1)
			local dir = shared.resolveNumber(layer.direction, 1) or 1
			if dir == 0 then dir = 1 end
			dir = math.sign(dir)

			local widthPct = nil
			if layer.width ~= nil then
				widthPct = shared.resolveNumber(layer.width, 100)
			end

			local form = layer.form or 'sine'
			local scale = layer.scale or 'absolute'
			local isRel = scale == 'relative'
			local rangeFrom = shared.resolveNumber(layer.rangeFrom, 0) or 0
			local rangeTo = shared.resolveNumber(layer.rangeTo, 100) or 100
			local phaseFrom = shared.resolveNumber(layer.phaseFrom, 0) or 0
			local phaseTo = shared.resolveNumber(layer.phaseTo, 360) or 360
			local lGroups = layer.groups ~= nil and shared.resolveNumber(layer.groups, nil) or nil
			local lBlocks = layer.blocks ~= nil and shared.resolveNumber(layer.blocks, nil) or nil
			local lWings = layer.wings ~= nil and shared.resolveNumber(layer.wings, 0) or 0
			local lPat = layer.pattern or 'all'
			local isBounce = layer.bounce == true

			local cycleSpeed = (bpm / 60) * rateScalar * dt
			inst.cycles[layerIdx] = (inst.cycles[layerIdx] or 0) + cycleSpeed
			local rawCycle = inst.cycles[layerIdx]

			local minPhase = math.min(phaseFrom, phaseTo) / 360
			local maxPhase = math.max(phaseFrom, phaseTo) / 360
			local maxDelay = math.max(0, maxPhase - minPhase)

			if isSingle then
				local totalNeeded = 1 + maxDelay
				if rawCycle < totalNeeded then
					allLayersFinished = false
				end
			end

			local pAxis = layer.phaseAxis or 'index'
			for i, u in units do
				local idx, count, wingSign = common.applyTricks(i, n, lGroups, lBlocks, lWings)
				local frac = count > 1 and (idx / (count - 1)) or 0

				if pAxis ~= 'index' and u.gridPos then
					local gp = u.gridPos
					if pAxis == 'x' then
						frac = gp.x
					elseif pAxis == 'y' then
						frac = gp.y
					elseif pAxis == 'z' then
						frac = gp.z
					elseif pAxis == 'radial' then
						local dx, dy, dz = gp.x - 0.5, gp.y - 0.5, gp.z - 0.5
						frac = math.clamp(math.sqrt(dx * dx + dy * dy + dz * dz) / 0.866, 0, 1)
					end
				end
				local patActive = true
				if lPat == 'odd' then
					patActive = (i % 2) == 1
					frac = 0
				elseif lPat == 'even' then
					patActive = (i % 2) == 0
					frac = 0
				elseif lPat == 'left' then
					frac = n > 1 and ((i - 1) / (n - 1)) or 0
				elseif lPat == 'right' then
					frac = n > 1 and (1 - (i - 1) / (n - 1)) or 0
				elseif lPat == 'in' then
					local f = n > 1 and ((i - 1) / (n - 1)) or 0
					frac = math.abs(f - 0.5) * 2
				elseif lPat == 'out' then
					local f = n > 1 and ((i - 1) / (n - 1)) or 0
					frac = 1 - math.abs(f - 0.5) * 2
				elseif lPat == 'random' then

					frac = ((i * 0.61803398875) % 1)
				end

				if not patActive then
					local offVal = isRel and 0 or rangeFrom
					if not isRel and lFade < 1 then
						local baseV = u.base[attr] or 0
						offVal = baseV + (offVal - baseV) * lFade
					end
					fixtureEngine.writeEffectChannel(u, attr, offVal, isRel)
					inst.touched[u] = inst.touched[u] or {}
					inst.touched[u][attr] = true
					dirtyUnits[u] = true
					continue
				end

				local phaseOffset = (phaseFrom + (phaseTo - phaseFrom) * frac) / 360

				local evalPos
				if isSingle then
					local delay = (dir < 0) and (maxPhase - phaseOffset) or (phaseOffset - minPhase)
					local localPos = rawCycle - delay
					if localPos < 0 or localPos > 1 then

						local outVal = rangeFrom
						if isRel then
							outVal *= lFade
						elseif lFade < 1 then
							local baseV = u.base[attr] or 0
							outVal = baseV + (outVal - baseV) * lFade
						end
						fixtureEngine.writeEffectChannel(u, attr, outVal, isRel)
						inst.touched[u] = inst.touched[u] or {}
						inst.touched[u][attr] = true
						dirtyUnits[u] = true
						continue
					end
					evalPos = localPos
				else
					local cycleDrive
					if isBounce then
						local cycleFloor = math.floor(rawCycle)
						local fracPart = rawCycle % 1
						local bounced = ((cycleFloor % 2) == 1) and (1 - fracPart) or fracPart
						cycleDrive = (dir < 0) and (1 - bounced) or bounced
					else
						cycleDrive = rawCycle * dir
					end
					evalPos = cycleDrive - phaseOffset
					if wingSign < 0 then
						evalPos += 0.5
					end
				end

				local wVal
				if form == 'customGraph' and shared.graphEngine and type(layer.customGraph) == 'table' then
					wVal = shared.graphEngine.evaluate(layer.customGraph, evalPos % 1)
				else
					wVal = common.evalForm(form, evalPos, widthPct, i)
				end
				local outVal = rangeFrom + (rangeTo - rangeFrom) * wVal
				if sizeScalar ~= 1 then
					if isRel then
						outVal *= sizeScalar
					else
						local anchor = (attr == 'pan' or attr == 'tilt' or attr == 'spin') and ((rangeFrom + rangeTo) * 0.5) or rangeFrom
						outVal = anchor + (outVal - anchor) * sizeScalar
					end
				end
				if isRel then
					outVal *= lFade
				elseif lFade < 1 then
					local baseV = u.base[attr] or 0
					outVal = baseV + (outVal - baseV) * lFade
				end

				fixtureEngine.writeEffectChannel(u, attr, outVal, isRel)
				inst.touched[u] = inst.touched[u] or {}
				inst.touched[u][attr] = true
				dirtyUnits[u] = true
			end
		end

		if (inst.stopping and not anyLayerAlive) or allLayersFinished then
			table.insert(toFinalize, key)
		end
	end

	for u in dirtyUnits do
		fixtureEngine.refreshUnit(u)
	end
	for u in prevDirtyUnits do
		if not dirtyUnits[u] then
			fixtureEngine.refreshUnit(u)
		end
	end
	prevDirtyUnits = dirtyUnits

	for _, k in toFinalize do
		local inst = running[k]
		if inst then
			fx._finalizeStop(k, inst)
		end
	end
end

function fx.getRunningCount()
	local n = 0
	for _ in pairs(running) do n += 1 end
	return n
end

return fx
