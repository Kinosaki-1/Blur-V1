--[[
  drives both individual stage pyro (Toggle, Hold, Pulse, Random) and fireworks
  (2D/3D custom bursts + full local Omega Aerial/Comet/Mine pads with fan angles,
  sequence modes, shell counts, and intervals)
]]
local runService = game:GetService('RunService')
local debris = game:GetService('Debris')
local tweenService = game:GetService('TweenService')

local pyro = {}

local shared = nil
local catalog = nil
local templatesFolder = nil
local omegaSeqLayout = nil
local fxFolder = nil
local activeChannels = {}

local function getFxFolder()
	if fxFolder and fxFolder.Parent then return fxFolder end
	local existing = workspace:FindFirstChild('BlurPyroRuntime')
	if existing then fxFolder = existing; return fxFolder end
	local f = Instance.new('Folder')
	f.Name = 'BlurPyroRuntime'
	f.Archivable = false
	f.Parent = workspace
	fxFolder = f
	return f
end

local function getCatalog()
	if catalog then return catalog end
	local mod = shared and shared.blurRoot and shared.blurRoot:FindFirstChild('Core') and shared.blurRoot.Core:FindFirstChild('PyroCatalog')
	if mod and mod:IsA('ModuleScript') then
		local ok, c = pcall(require, mod)
		if ok then catalog = c end
	end
	return catalog
end

local function getTemplates()
	if templatesFolder and templatesFolder.Parent then return templatesFolder end
	templatesFolder = shared and shared.blurRoot and shared.blurRoot:FindFirstChild('Core') and shared.blurRoot.Core:FindFirstChild('PyroTemplates')
	return templatesFolder
end

local function buildTargetSet(targets)
	if type(targets) ~= 'table' then return nil end
	local set, count = {}, 0
	for k, v in pairs(targets) do
		if type(k) == 'number' and (type(v) == 'string' or type(v) == 'number') then
			local s = tostring(v)
			set[s] = true
			local tail = s:match('([^/]+)$')
			if tail then set[tail] = true end
			count += 1
		elseif type(k) == 'string' and v then
			set[k] = true
			local tail = k:match('([^/]+)$')
			if tail then set[tail] = true end
			count += 1
		end
	end
	return count > 0 and set or nil
end

local function collectUnitsInFolder(folder, typeTag, targetSet, pts)
	local children = folder:GetChildren()
	table.sort(children, function(a, b)
		local na, nb = tonumber(a.Name), tonumber(b.Name)
		if na and nb then return na < nb end
		return a.Name < b.Name
	end)
	for _, child in ipairs(children) do
		local useF = child:FindFirstChild('use')
		local srcPart = child:FindFirstChild('source') or child:FindFirstChild('emitter')
		local hasBaseChild = child:IsA('Model') and child:FindFirstChildWhichIsA('BasePart') ~= nil
		local isUnit = (useF ~= nil)
			or (srcPart ~= nil and srcPart:IsA('BasePart'))
			or child:IsA('BasePart')
			or (child:IsA('Model') and (child:FindFirstChild('model') ~= nil or typeTag ~= nil or hasBaseChild))
		if isUnit then
			local fullKey = typeTag and (typeTag .. '/' .. child.Name) or child.Name
			local matched = (not targetSet)
				or targetSet[child.Name]
				or targetSet[fullKey]
				or (typeTag and (targetSet[typeTag] or targetSet[typeTag:lower()]))
				or (not typeTag and targetSet[child.Name:lower()])
			if matched then
				local emParts = {}
				if useF then
					for _, uc in ipairs(useF:GetChildren()) do
						if uc:IsA('BasePart') and (uc.Name == 'emitter' or uc.Name == 'particle' or uc.Name:match('^emitter%d+$')) then
							table.insert(emParts, uc)
						end
					end
					if #emParts == 0 then
						local fb = useF:FindFirstChildWhichIsA('BasePart')
						if fb then table.insert(emParts, fb) end
					end
				elseif srcPart and srcPart:IsA('BasePart') then
					table.insert(emParts, srcPart)
				end
				if #emParts > 0 then
					for _, emPart in ipairs(emParts) do
						table.insert(pts, {
							name = child.Name,
							typeTag = typeTag,
							fullKey = fullKey,
							pos = emPart.Position,
							part = emPart,
							model = child,
						})
					end
				else
					local pos = child:IsA('BasePart') and child.Position or (child:IsA('Model') and child:GetPivot().Position or nil)
					local fbPart = child:IsA('BasePart') and child or nil
					if pos then
						table.insert(pts, {
							name = child.Name,
							typeTag = typeTag,
							fullKey = fullKey,
							pos = pos,
							part = fbPart,
							model = child,
						})
					end
				end
			end
		elseif child:IsA('Folder') or child:IsA('Model') then
			collectUnitsInFolder(child, child.Name, targetSet, pts)
		end
	end
end

function pyro.getLaunchPoints(kind, targets)
	local pts = {}
	local rig = shared and shared.kitFolder and shared.kitFolder:FindFirstChild('Rig')
	local targetSet = buildTargetSet(targets)
	local folderList = (kind == 'fireworks' or kind == 'firework')
		and {'fireworks', 'pyro', 'pyrotech'}
		or {'pyro', 'pyrotech', 'fireworks'}

	if rig then
		for _, folderName in ipairs(folderList) do
			local f = rig:FindFirstChild(folderName) or (rig:FindFirstChild('main') and rig.main:FindFirstChild(folderName))
			if f then
				collectUnitsInFolder(f, nil, targetSet, pts)
				if #pts > 0 then return pts end
			end
		end
	end

	local center = Vector3.new(0, 62, -260)
	local mainRig = rig and rig:FindFirstChild('main')
	if mainRig then
		local sum, cnt = Vector3.zero, 0
		for _, tf in ipairs(mainRig:GetChildren()) do
			for _, m in ipairs(tf:GetChildren()) do
				if m:IsA('Model') then
					sum += m:GetPivot().Position
					cnt += 1
					if cnt >= 12 then break end
				end
			end
			if cnt >= 12 then break end
		end
		if cnt > 0 then
			local avg = sum / cnt
			center = Vector3.new(avg.X, math.max(5, avg.Y - 22), avg.Z)
		end
	end
	for i = 1, 6 do
		if not targetSet or targetSet[tostring(i)] then
			local xOff = (i - 3.5) * 18
			table.insert(pts, {name = tostring(i), pos = center + Vector3.new(xOff, 0, 0)})
		end
	end
	return pts
end

local function ensureExactEmittersOnPart(hostPart, presetId)
	local emList = {}
	for _, ch in ipairs(hostPart:GetChildren()) do
		if ch:IsA('ParticleEmitter') and ch:GetAttribute('PyroPreset') == presetId then
			table.insert(emList, ch)
		end
	end
	if #emList > 0 then return emList end

	local tplRoot = getTemplates()
	local tplFolder = tplRoot and tplRoot:FindFirstChild(presetId)
	if tplFolder then
		for _, pe in ipairs(tplFolder:GetChildren()) do
			if pe:IsA('ParticleEmitter') then
				local cl = pe:Clone()
				cl.Enabled = false
				cl.Parent = hostPart
				table.insert(emList, cl)
			elseif pe:IsA('Sound') and not hostPart:FindFirstChild('PyroSnd_' .. presetId) then
				local scl = pe:Clone()
				scl.Name = 'PyroSnd_' .. presetId
				scl.Playing = false
				scl.Parent = hostPart
			end
		end
	end
	return emList
end

local function applyEmitterParams(emList, presetId, heightScale, tintCol)
	local hSc = math.clamp(tonumber(heightScale) or 1, 0.25, 2.5)
	local tplRoot = getTemplates()
	local tplFolder = tplRoot and tplRoot:FindFirstChild(presetId)

	for _, pe in ipairs(emList) do
		local baseRate = tonumber(pe:GetAttribute('BaseRate')) or pe.Rate
		local sMin = tonumber(pe:GetAttribute('BaseSpeedMin')) or pe.Speed.Min
		local sMax = tonumber(pe:GetAttribute('BaseSpeedMax')) or pe.Speed.Max
		pe.Rate = baseRate * math.clamp(hSc, 0.5, 1.6)
		pe.Speed = NumberRange.new(sMin * hSc, sMax * hSc)
		if tintCol then
			pe.Color = ColorSequence.new(tintCol, tintCol:Lerp(Color3.new(1, 1, 1), 0.18))
		elseif tplFolder then
			local orig = tplFolder:FindFirstChild(pe.Name)
			if orig and orig:IsA('ParticleEmitter') then
				pe.Color = orig.Color
			end
		end
		pe.Enabled = true
	end
end

local function activateEmitterNode(pt, preset, heightScale, tintCol)
	local hSc = math.clamp(tonumber(heightScale) or 1, 0.25, 2.5)
	local hostPart = pt.part
	local isPhysical = (hostPart ~= nil and hostPart:IsA('BasePart'))

	if not isPhysical then
		hostPart = Instance.new('Part')
		hostPart.Name = 'PyroNode_' .. preset.id
		hostPart.Size = Vector3.new(1, 0.5, 1)
		hostPart.Anchored = true
		hostPart.CanCollide = false
		hostPart.CanQuery = false
		hostPart.CanTouch = false
		hostPart.Transparency = 1
		hostPart.Position = pt.pos
		hostPart.Parent = getFxFolder()
	end

	local emList = {}
	local isWavoNative = (preset.id and preset.id:sub(1, 5) == 'wavo_' and isPhysical and (hostPart.Name == 'source' or hostPart.Name == 'emitter'))
	if isWavoNative then
		for _, ch in ipairs(hostPart:GetChildren()) do
			if ch:IsA('ParticleEmitter') then
				ch.Enabled = true
				table.insert(emList, ch)
			end
		end
	end
	if #emList == 0 then
		emList = ensureExactEmittersOnPart(hostPart, preset.id)
		applyEmitterParams(emList, preset.id, hSc, tintCol)
	end

	local sounds = {}
	for _, ch in ipairs(hostPart:GetChildren()) do
		if ch:IsA('Sound') then
			pcall(function() ch:Play() end)
			table.insert(sounds, ch)
		end
	end

	local pl = hostPart:FindFirstChild('pyroLight') or hostPart:FindFirstChildOfClass('PointLight')
	if not pl and not isPhysical then
		pl = Instance.new('PointLight')
		pl.Name = 'pyroLight'
		pl.Shadows = false
		pl.Parent = hostPart
	end
	if pl and pl:IsA('PointLight') then
		if tintCol then
			pl.Color = tintCol
		elseif pl.Name == 'pyroLight' and preset.lightColor then
			pl.Color = Color3.fromRGB(preset.lightColor[1], preset.lightColor[2], preset.lightColor[3])
		end
		pl.Range = (preset.lightRange or 26) * math.clamp(hSc, 0.6, 1.6)
		pl.Enabled = true
		local targetBright = isWavoNative and 6 or (2.4 * math.clamp(hSc, 0.5, 1.5))
		tweenService:Create(pl, TweenInfo.new(0.15), {Brightness = targetBright}):Play()
	end

	return {part = hostPart, emitters = emList, sounds = sounds, light = pl, isPhysical = isPhysical}
end

function pyro.stopChannel(channelKey)
	local ch = activeChannels[channelKey]
	if not ch then return end
	ch.active = false
	for _, node in ipairs(ch.nodes or {}) do
		for _, pe in ipairs(node.emitters) do
			if pe and pe.Parent then pe.Enabled = false end
		end
		for _, snd in ipairs(node.sounds or {}) do
			if snd and snd.Parent then pcall(function() snd:Stop() end) end
		end
		if node.light and node.light.Parent then
			tweenService:Create(node.light, TweenInfo.new(0.15), {Brightness = 0}):Play()
		end
		if not node.isPhysical and node.part and node.part.Parent then
			debris:AddItem(node.part, 4)
		end
	end
	activeChannels[channelKey] = nil
end

function pyro.killAll()
	for id in pairs(table.clone(activeChannels)) do
		pyro.stopChannel(id)
	end
end

function pyro.setPyro(payload)
	local cat = getCatalog()
	if not cat or type(payload) ~= 'table' then return end
	if payload.op == 'killAll' then
		pyro.killAll()
		return
	end
	local preset = cat.getPyroById(payload.presetId)
	if not preset then return end

	local channelKey = tostring(payload.channelKey or payload.slotKey or preset.id)
	local heightScale = tonumber(payload.height) or 1
	local tintCol = nil
	if type(payload.color) == 'table' and #payload.color >= 3 then
		tintCol = Color3.fromRGB(payload.color[1], payload.color[2], payload.color[3])
	end

	if payload.op == 'off' then
		pyro.stopChannel(channelKey)
		return
	end

	pyro.stopChannel(channelKey)
	local effTargets = payload.targets
	if (type(effTargets) ~= 'table' or #effTargets == 0) then
		local hint = preset.groupHint or preset.targetType
		if hint then
			local hintLow = tostring(hint):lower()
			local rig = shared and shared.kitFolder and shared.kitFolder:FindFirstChild('Rig')
			local pyroF = rig and (rig:FindFirstChild('pyro') or rig:FindFirstChild('pyrotech'))
			if pyroF then
				for _, ch in ipairs(pyroF:GetChildren()) do
					if ch:IsA('Folder') and (ch.Name:lower() == hintLow or ch.Name:lower():find(hintLow, 1, true) or hintLow:find(ch.Name:lower(), 1, true)) then
						effTargets = {ch.Name}
						break
					end
				end
			end
		end
	end
	local pts = pyro.getLaunchPoints('pyro', effTargets)
	local nodes = {}
	for _, pt in ipairs(pts) do
		table.insert(nodes, activateEmitterNode(pt, preset, heightScale, tintCol))
	end

	local ch = {
		active = true,
		nodes = nodes,
		rand = (payload.op == 'rand'),
		randTimer = 0,
	}
	activeChannels[channelKey] = ch

	if payload.op == 'pulse' or (payload.op ~= 'on' and payload.op ~= 'rand' and preset.oneShot) then
		local dur = math.clamp(tonumber(payload.duration) or 0.9, 0.15, 5.0)
		task.delay(dur, function()
			if activeChannels[channelKey] == ch then
				pyro.stopChannel(channelKey)
			end
		end)
	end
end

local function buildBurstDirections(cfg)
	local dirs = {}
	local customPts = cfg.customPoints
	if type(customPts) == 'table' and #customPts >= 2 then
		for _, pt in ipairs(customPts) do
			local nx = (tonumber(pt[1]) or 0.5) * 2 - 1
			local ny = 1 - (tonumber(pt[2]) or 0.5) * 2
			local nz = (math.random() - 0.5) * 0.12
			table.insert(dirs, Vector3.new(nx, ny, nz))
		end
		return dirs
	end

	local count = math.clamp(tonumber(cfg.stars) or 36, 12, 96)
	local shape = cfg.shape or 'sphere'
	for i = 1, count do
		local t = (i - 1) / count
		local ang = t * math.pi * 2
		if shape == 'heart' then
			local hx = 16 * (math.sin(ang) ^ 3) / 16
			local hy = (13 * math.cos(ang) - 5 * math.cos(2 * ang) - 2 * math.cos(3 * ang) - math.cos(4 * ang)) / 16
			table.insert(dirs, Vector3.new(hx, hy, (math.random() - 0.5) * 0.1))
		elseif shape == 'star' then
			local r = (i % 2 == 0) and 0.42 or 1.0
			table.insert(dirs, Vector3.new(math.cos(ang) * r, math.sin(ang) * r, (math.random() - 0.5) * 0.1))
		elseif shape == 'ring' or shape == 'circle' then
			table.insert(dirs, Vector3.new(math.cos(ang), math.sin(ang), (math.random() - 0.5) * 0.08))
		elseif shape == 'oval' then
			table.insert(dirs, Vector3.new(math.cos(ang), math.sin(ang) * 0.58, (math.random() - 0.5) * 0.08))
		elseif shape == 'square' then
			local side = math.floor(t * 4)
			local u = (t * 4 - side) * 2 - 1
			local sx, sy = 0, 0
			if side == 0 then sx, sy = u, 1
			elseif side == 1 then sx, sy = 1, -u
			elseif side == 2 then sx, sy = -u, -1
			else sx, sy = -1, u end
			table.insert(dirs, Vector3.new(sx * 0.9, sy * 0.9, (math.random() - 0.5) * 0.08))
		elseif shape == 'triangle' then
			local v = {Vector2.new(0, 1), Vector2.new(-0.92, -0.72), Vector2.new(0.92, -0.72)}
			local side = math.floor(t * 3) % 3 + 1
			local nxt = (side % 3) + 1
			local u = (t * 3) % 1
			local p = v[side]:Lerp(v[nxt], u)
			table.insert(dirs, Vector3.new(p.X, p.Y, (math.random() - 0.5) * 0.08))
		elseif shape == 'double_ring' then
			local isOuter = (i % 2 == 0)
			local r = isOuter and 1.0 or 0.52
			local tilt = isOuter and 0.25 or -0.35
			table.insert(dirs, Vector3.new(math.cos(ang) * r, math.sin(ang) * r * tilt, math.sin(ang) * r))
		elseif shape == 'spiral' then
			local r = 0.2 + 0.8 * t
			local a2 = t * math.pi * 6
			table.insert(dirs, Vector3.new(math.cos(a2) * r, math.sin(a2) * r, (math.random() - 0.5) * 0.15))
		elseif shape == 'palm' then
			table.insert(dirs, Vector3.new(math.cos(ang) * 0.9, 0.4 + math.random() * 0.5, math.sin(ang) * 0.9))
		else
			local phi = math.acos(1 - 2 * (i - 0.5) / count)
			local theta = math.pi * (1 + math.sqrt(5)) * i
			table.insert(dirs, Vector3.new(math.sin(phi) * math.cos(theta), math.cos(phi), math.sin(phi) * math.sin(theta)))
		end
	end
	return dirs
end

local function getOmegaSequenceLayout()
	if omegaSeqLayout then return omegaSeqLayout end
	local mod = shared and shared.blurRoot and shared.blurRoot:FindFirstChild('Core')
		and shared.blurRoot.Core:FindFirstChild('OmegaFX')
		and shared.blurRoot.Core.OmegaFX:FindFirstChild('SequenceLayout')
	if mod and mod:IsA('ModuleScript') then
		local ok, res = pcall(require, mod)
		if ok then omegaSeqLayout = res end
	end
	return omegaSeqLayout
end

local function resolveOmegaEffectModule(omegaEffectId)
	if type(omegaEffectId) ~= 'string' or omegaEffectId == '' then return nil end
	local effRoot = shared and shared.blurRoot and shared.blurRoot:FindFirstChild('Core')
		and shared.blurRoot.Core:FindFirstChild('OmegaFX')
		and shared.blurRoot.Core.OmegaFX:FindFirstChild('Effects')
	if not effRoot then return nil end
	local catName, modName = omegaEffectId:match('^([^/]+)/(.+)$')
	if catName and modName then
		local cf = effRoot:FindFirstChild(catName)
		local omegaSub = cf and cf:FindFirstChild('Omega')
		local m = omegaSub and omegaSub:FindFirstChild(modName)
		if m and m:IsA('ModuleScript') then return m end
	end
	for _, cName in ipairs({'Aerial', 'Comet', 'Mine'}) do
		local cf = effRoot:FindFirstChild(cName)
		local omegaSub = cf and cf:FindFirstChild('Omega')
		local m = omegaSub and omegaSub:FindFirstChild(omegaEffectId)
		if m and m:IsA('ModuleScript') then return m end
	end
	return nil
end

function pyro.launchFirework(payload)
	local cat = getCatalog()
	if not cat or type(payload) ~= 'table' then return end

	if payload.engine == 'omega' or (type(payload.omegaEffect) == 'string' and #payload.omegaEffect > 0) then
		local seqLayout = getOmegaSequenceLayout()
		local effMod = resolveOmegaEffectModule(payload.omegaEffect)
		if seqLayout and effMod then
			local rig = shared and shared.kitFolder and shared.kitFolder:FindFirstChild('Rig')
			local fwFolder = rig and rig:FindFirstChild('fireworks')
			local padList = {}
			if fwFolder then
				for _, ch in ipairs(fwFolder:GetChildren()) do
					if ch:IsA('BasePart') then table.insert(padList, ch) end
				end
				table.sort(padList, function(a, b)
					local na, nb = tonumber(a.Name), tonumber(b.Name)
					if na and nb then return na < nb end
					return a.Name < b.Name
				end)
			end
			local function resolvePadName(rawName, fallbackIdx)
				local s = tostring(rawName or '')
				if fwFolder and fwFolder:FindFirstChild(s) then return s end

				local b = (#s == 1) and string.byte(s:upper()) or nil
				if b and b >= 65 and b <= 90 then
					local idx = b - 64
					if padList[idx] then return padList[idx].Name end
				end
				if padList[fallbackIdx] then return padList[fallbackIdx].Name end
				return padList[1] and padList[1].Name or '1'
			end
			local fromPad = resolvePadName(payload.omegaFrom, 1)
			local toPad = resolvePadName(payload.omegaTo, math.max(1, #padList))
			seqLayout.Run({
				From = fromPad,
				To = toPad,
				Count = math.clamp(tonumber(payload.omegaCount) or 6, 1, 60),
				Interval = math.clamp(tonumber(payload.omegaInterval) or 0.12, 0, 5),
				StartRot = tonumber(payload.omegaStartRot) or -25,
				EndRot = tonumber(payload.omegaEndRot) or 25,
				Sequence = math.clamp(tonumber(payload.omegaSequence) or 0, 0, 8),
				EffectModule = effMod,
				PositionsFolder = fwFolder,
			}, workspace:GetServerTimeNow(), 'BlurFirework', false)
			return
		end
	end

	local base = payload.presetId and cat.getFireworkById(payload.presetId) or nil
	local cfg = {
		shape = payload.shape or (base and base.shape) or 'sphere',
		template = payload.template or (base and base.template) or 'fw_explode_big',
		altitude = math.clamp(tonumber(payload.altitude) or (base and base.altitude) or 85, 25, 180),
		speed = math.clamp(tonumber(payload.speed) or (base and base.speed) or 78, 25, 160),
		spread = math.clamp(tonumber(payload.spread) or (base and base.spread) or 46, 12, 110),
		stars = math.clamp(tonumber(payload.stars) or (base and base.stars) or 36, 12, 96),
		gravity = math.clamp(tonumber(payload.gravity) or (base and base.gravity) or 28, 2, 70),
		life = math.clamp(tonumber(payload.life) or (base and base.life) or 2.0, 0.6, 4.5),
		color = payload.color or (base and base.color) or {255, 210, 90},
		color2 = payload.color2 or (base and base.color2) or {255, 120, 40},
		rainbow = (payload.rainbow == true) or (base and base.rainbow == true),
		crackle = (payload.crackle == true) or (base and base.crackle == true),
		customPoints = payload.customPoints,
	}

	local tplRoot = getTemplates()

	local function buildCustomOmegaShots()
		local rig = shared and shared.kitFolder and shared.kitFolder:FindFirstChild('Rig')
		local fwFolder = rig and rig:FindFirstChild('fireworks')
		if not fwFolder then return nil end
		local padList = {}
		for _, ch in ipairs(fwFolder:GetChildren()) do
			if ch:IsA('BasePart') then table.insert(padList, ch) end
		end
		if #padList == 0 then return nil end
		table.sort(padList, function(a, b)
			local na, nb = tonumber(a.Name), tonumber(b.Name)
			if na and nb then return na < nb end
			return a.Name < b.Name
		end)
		local function pickPad(raw, fallbackIdx)
			local s = tostring(raw or '')
			local direct = fwFolder:FindFirstChild(s)
			if direct and direct:IsA('BasePart') then return direct end
			return padList[math.clamp(tonumber(raw) or fallbackIdx, 1, #padList)] or padList[1]
		end
		local fromNode = pickPad(payload.omegaFrom, 1)
		local toNode = pickPad(payload.omegaTo, #padList)
		local totalCount = math.clamp(math.floor(tonumber(payload.omegaCount) or 6), 1, 60)
		local interval = math.clamp(tonumber(payload.omegaInterval) or 0.12, 0, 5)
		local startRot = tonumber(payload.omegaStartRot) or -25
		local endRot = tonumber(payload.omegaEndRot) or 25
		local seq = math.clamp(math.floor(tonumber(payload.omegaSequence) or 0), 0, 8)

		local function getAng(idx)
			if totalCount == 1 then return (startRot + endRot) * 0.5 end
			return startRot + (endRot - startRot) * ((idx - 1) / (totalCount - 1))
		end
		local shots = {}
		local function addNode(node, locCount, firstIdx)
			for li = 1, locCount do
				local gi = firstIdx + li - 1
				local cellW = node.Size.X / locCount
				local offX = node.Size.X * 0.5 - cellW * (li - 0.5)
				local ang = getAng(gi)
				local cf = node.CFrame * CFrame.new(offX, 0, 0) * CFrame.Angles(0, 0, math.rad(ang))
				table.insert(shots, {index = gi, part = node, cf = cf})
			end
		end
		if fromNode == toNode then
			addNode(fromNode, totalCount, 1)
		else
			local fc = math.ceil(totalCount * 0.5)
			local tc = totalCount - fc
			addNode(fromNode, fc, 1)
			if tc > 0 then addNode(toNode, tc, fc + 1) end
		end

		local ranks = {}
		local maxRing = math.floor((totalCount - 1) * 0.5)
		local randOrder = nil
		if seq == 8 then
			randOrder = {}
			for i = 1, totalCount do randOrder[i] = i end
			for i = totalCount, 2, -1 do
				local j = math.random(1, i)
				randOrder[i], randOrder[j] = randOrder[j], randOrder[i]
			end
		end
		local minR = math.huge
		for idx = 1, totalCount do
			local r
			if seq == 1 then r = totalCount - idx
			elseif seq == 2 then r = math.min(idx - 1, totalCount - idx)
			elseif seq == 3 then
				local ring = math.min(idx - 1, totalCount - idx)
				if totalCount % 2 == 1 and ring == maxRing and idx == (totalCount + 1) * 0.5 then r = 2 * maxRing
				else r = (idx <= totalCount * 0.5) and (2 * ring) or (2 * ring + 1) end
			elseif seq == 4 then r = maxRing - math.min(idx - 1, totalCount - idx)
			elseif seq == 5 then
				if totalCount % 2 == 0 then
					local cl = totalCount * 0.5
					r = (idx <= cl) and ((cl - idx == 0) and 0 or 2 * (cl - idx)) or (2 * (idx - (cl + 1)) + 1)
				else
					local ctr = (totalCount + 1) * 0.5
					r = (idx == ctr) and 0 or ((idx < ctr) and (2 * (ctr - idx) - 1) or (2 * (idx - ctr)))
				end
			elseif seq == 6 then r = (idx % 2 == 1) and 0 or 1
			elseif seq == 7 then r = (idx % 2 == 0) and 0 or 1
			elseif seq == 8 and randOrder then
				for pos, v in ipairs(randOrder) do if v == idx then r = pos - 1; break end end
			else r = idx - 1 end
			ranks[idx] = r or 0
			minR = math.min(minR, ranks[idx])
		end
		if minR > 0 and minR < math.huge then
			for i = 1, totalCount do ranks[i] -= minR end
		end
		for _, sh in ipairs(shots) do
			sh.delay = (ranks[sh.index] or 0) * interval
		end
		return shots
	end

	local plannedShots = (not payload.targets or #payload.targets == 0) and buildCustomOmegaShots() or nil
	if not plannedShots or #plannedShots == 0 then
		local pts = pyro.getLaunchPoints('fireworks', payload.targets)
		local fallbackCount = payload.salvo and math.min(#pts, tonumber(payload.salvo) or #pts) or math.min(#pts, math.max(1, tonumber(payload.omegaCount) or 3))
		if payload.targets and #pts > 0 then fallbackCount = #pts end
		local interval = math.clamp(tonumber(payload.omegaInterval) or 0.14, 0, 5)
		plannedShots = {}
		for i = 1, fallbackCount do
			local pt = pts[((i - 1) % #pts) + 1]
			table.insert(plannedShots, {
				part = pt.part,
				cf = CFrame.new(pt.pos),
				delay = (i - 1) * interval,
			})
		end
	end

	for _, shot in ipairs(plannedShots) do
		task.delay(shot.delay or 0, function()
			if shot.part and shot.part:IsA('BasePart') then
				local mf = shot.part:FindFirstChild('mortar_flash')
				if mf and mf:IsA('ParticleEmitter') then mf:Emit(14) end
				local ml = shot.part:FindFirstChild('mortarLight')
				if ml and ml:IsA('PointLight') then
					ml.Enabled = true
					task.delay(0.18, function() if ml and ml.Parent then ml.Enabled = false end end)
				end
			end

			local startPos = shot.cf.Position + Vector3.new(0, 1, 0)
			local launchUp = shot.cf.UpVector
			if launchUp.Y < 0.25 then launchUp = Vector3.yAxis end
			local targetPos = startPos + launchUp.Unit * cfg.altitude + Vector3.new((math.random() - 0.5) * 4, 0, (math.random() - 0.5) * 4)

			local comet = Instance.new('Part')
			comet.Name = 'BlurFWComet'
			comet.Size = Vector3.new(0.9, 0.9, 0.9)
			comet.Shape = Enum.PartType.Ball
			comet.Material = Enum.Material.Neon
			comet.Color = Color3.fromRGB(cfg.color[1], cfg.color[2], cfg.color[3])
			comet.Anchored = true
			comet.CanCollide = false
			comet.CanQuery = false
			comet.Position = startPos
			comet.Parent = getFxFolder()

			local trailEms = {}
			local trailTpl = tplRoot and tplRoot:FindFirstChild('fw_trail_big')
			if trailTpl then
				for _, pe in ipairs(trailTpl:GetChildren()) do
					if pe:IsA('ParticleEmitter') then
						local cl = pe:Clone()
						cl.Enabled = true
						cl.Parent = comet
						table.insert(trailEms, cl)
					end
				end
			end

			local ascentTime = math.clamp(cfg.altitude / math.max(25, cfg.speed), 0.45, 2.2)
			local t0 = os.clock()
			local conn
			conn = runService.Heartbeat:Connect(function()
				if not comet.Parent then conn:Disconnect(); return end
				local alpha = math.clamp((os.clock() - t0) / ascentTime, 0, 1)
				local ease = 1 - (1 - alpha) ^ 2
				comet.Position = startPos:Lerp(targetPos, ease)
				if alpha >= 1 then
					conn:Disconnect()
					comet.Transparency = 1
					for _, te in ipairs(trailEms) do te.Enabled = false end

					local expTpl = tplRoot and tplRoot:FindFirstChild(cfg.template)
					if expTpl then
						local c1 = Color3.fromRGB(cfg.color[1], cfg.color[2], cfg.color[3])
						local c2 = Color3.fromRGB(cfg.color2[1], cfg.color2[2], cfg.color2[3])
						for _, pe in ipairs(expTpl:GetChildren()) do
							if pe:IsA('ParticleEmitter') then
								local cl = pe:Clone()
								cl.Color = ColorSequence.new(c1, c2)
								cl.Enabled = false
								cl.Parent = comet
								cl:Emit(math.clamp(math.round(cfg.stars * 0.7), 16, 65))
							end
						end
					end

					local flash = Instance.new('PointLight')
					flash.Color = Color3.fromRGB(cfg.color[1], cfg.color[2], cfg.color[3])
					flash.Range = 65
					flash.Brightness = 5.8
					flash.Shadows = false
					flash.Parent = comet
					task.delay(0.28, function() if flash.Parent then flash.Enabled = false end end)
					debris:AddItem(comet, 3.5)

					local dirs = buildBurstDirections(cfg)
					local stars = {}
					local c1 = Color3.fromRGB(cfg.color[1], cfg.color[2], cfg.color[3])
					local c2 = Color3.fromRGB(cfg.color2[1], cfg.color2[2], cfg.color2[3])
					for sIdx, dir in ipairs(dirs) do
						local starCol = cfg.rainbow and Color3.fromHSV((sIdx / #dirs) % 1, 0.95, 1) or c1:Lerp(c2, (sIdx % 3) * 0.35)
						local sp = Instance.new('Part')
						sp.Name = 'FWStar'
						sp.Size = Vector3.new(0.55, 0.55, 0.55)
						sp.Shape = Enum.PartType.Ball
						sp.Material = Enum.Material.Neon
						sp.Color = starCol
						sp.Anchored = true
						sp.CanCollide = false
						sp.CanQuery = false
						sp.Position = targetPos
						sp.Parent = getFxFolder()

						local sa0 = Instance.new('Attachment'); sa0.Position = Vector3.new(0, 0.25, 0); sa0.Parent = sp
						local sa1 = Instance.new('Attachment'); sa1.Position = Vector3.new(0, -0.25, 0); sa1.Parent = sp
						local str = Instance.new('Trail')
						str.Attachment0 = sa0
						str.Attachment1 = sa1
						str.Lifetime = math.clamp(cfg.life * 0.42, 0.3, 1.2)
						str.LightEmission = 1
						str.Color = ColorSequence.new(Color3.new(1, 1, 1), starCol)
						str.Transparency = NumberSequence.new(0, 1)
						str.WidthScale = NumberSequence.new(1, 0)
						str.Parent = sp

						table.insert(stars, {part = sp, pos = targetPos, vel = dir * cfg.spread})
					end

					local bt0 = os.clock()
					local bConn
					bConn = runService.Heartbeat:Connect(function(dt)
						local el = os.clock() - bt0
						local frac = el / cfg.life
						local dragFactor = math.exp(-dt * 1.65)
						local gravVec = Vector3.new(0, -cfg.gravity * dt, 0)
						for _, st in ipairs(stars) do
							if st.part.Parent then
								st.vel = st.vel * dragFactor + gravVec
								st.pos += st.vel * dt
								st.part.Position = st.pos
								if frac > 0.65 then
									st.part.Transparency = math.clamp((frac - 0.65) / 0.35, 0, 1)
								end
							end
						end
						if frac >= 1 then
							bConn:Disconnect()
							for _, st in ipairs(stars) do
								if st.part.Parent then
									if cfg.crackle and math.random() < 0.25 then
										local pe = Instance.new('ParticleEmitter')
										pe.Texture = 'rbxassetid://243728166'
										pe.LightEmission = 1
										pe.Lifetime = NumberRange.new(0.15, 0.3)
										pe.Speed = NumberRange.new(6, 14)
										pe.Size = NumberSequence.new(0.9, 0)
										pe.SpreadAngle = Vector2.new(180, 180)
										pe.Parent = st.part
										pe:Emit(6)
									end
									st.part.Transparency = 1
									debris:AddItem(st.part, 1.2)
								end
							end
						end
					end)
				end
			end)
		end)
	end
end

function pyro.init(sharedMod)
	shared = sharedMod
	runService.Heartbeat:Connect(function(dt)
		for _, ch in pairs(activeChannels) do
			if ch.active and ch.rand then
				ch.randTimer += dt
				if ch.randTimer >= 0.22 then
					ch.randTimer = 0
					for _, node in ipairs(ch.nodes or {}) do
						local on = math.random() < 0.45
						for _, pe in ipairs(node.emitters) do
							if pe and pe.Parent then pe.Enabled = on end
						end
						if node.light and node.light.Parent then node.light.Enabled = on end
					end
				end
			end
		end
	end)
end

return pyro
