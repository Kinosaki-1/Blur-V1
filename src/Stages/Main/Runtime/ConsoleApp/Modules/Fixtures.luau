--[[
  the heart of blur v1's lighting engine ! scans Rig.main (auto-detects fixtures + pixels
  + stable BlurFixtureId GUIDs + 3D gridPos), resolves selections safely with zero nil
  holes, runs the full priority stack (Park > Blackout > Follow > Super > Programmer/Freeze
  > Effects/Stomp > High > Steps > Playbacks > Base), drives smooth cosine tweens,
  recipes, cue stacks, gobos, raycast beams, and coalesces refreshAll to once per frame
  so dragging faders never lags
]]
local players = game:GetService('Players')
local runService = game:GetService('RunService')
local function getInstWorldPos(inst)
	if not inst then return Vector3.zero end
	if inst:IsA('Model') then return inst:GetPivot().Position end
	if inst:IsA('BasePart') then return inst.Position end
	if inst:IsA('Attachment') then return inst.WorldPosition end
	for _, d in ipairs(inst:GetDescendants()) do
		if d:IsA('BasePart') then return d.Position end
	end
	return Vector3.zero
end

local engine = {}

local shared = nil
local common = nil
local reducer = nil
local subFolderGroups = {}
local registry = {}
local catalogOrder = {}
local units = {}
local unitById = {}
local unitByFixtureId = {}
local fixtureFolders = {}
local unitByModel = {}
local activePosTweens = {}
local activeAttrTweens = {}
local blindBaselineSnap = nil
local origBeamA0 = setmetatable({}, {__mode = 'k'})
local hoistUnitsById = {}
local hoistPairsById = {}
local hoistNeedsSync = {}
local hoistLastSent = {}
local hoistSyncTimer = 0

local function rotBetweenVec(u, v)
	local d = math.clamp(u:Dot(v), -1, 1)
	if d > 0.99999 then return CFrame.identity end
	local axis = u:Cross(v)
	if axis.Magnitude < 1e-6 then return CFrame.identity end
	return CFrame.fromAxisAngle(axis.Unit, math.acos(d))
end

local function ensureHoistPairClient(u)
	if u.trussPair then return u.trussPair end
	local pairId = u.hoistPairId
	if not pairId or not u.hoistId then return nil end
	local partner = hoistUnitsById[pairId]
	if not partner or not partner.hoistDefaultBottomCFrame or not u.hoistDefaultBottomCFrame then return nil end

	local exist = hoistPairsById[u.hoistId] or hoistPairsById[pairId]
	if exist then
		u.trussPair = exist
		partner.trussPair = exist
		return exist
	end

	local hA, hB = u, partner
	if tostring(hB.hoistId) < tostring(hA.hoistId) then
		hA, hB = hB, hA
	end
	local span0 = hB.hoistDefaultBottomCFrame.Position - hA.hoistDefaultBottomCFrame.Position
	local L0 = span0.Magnitude
	if L0 <= 0.1 then return nil end

	local primary = hA
	if hB.isTrussPrimary then primary = hB end
	local horiz = Vector3.new(span0.X, 0, span0.Z)
	local pair = {
		a = hA,
		b = hB,
		primary = primary,
		pA0 = hA.hoistDefaultBottomCFrame.Position,
		pB0 = hB.hoistDefaultBottomCFrame.Position,
		rA0 = hA.hoistDefaultBottomCFrame.Rotation,
		rB0 = hB.hoistDefaultBottomCFrame.Rotation,
		hookLocalA = hA.hoistDefaultBottomCFrame:ToObjectSpace(hA.hoistDefaultHookCFrame),
		hookLocalB = hB.hoistDefaultBottomCFrame:ToObjectSpace(hB.hoistDefaultHookCFrame),
		L0 = L0,
		dirXZ = (horiz.Magnitude > 1e-4) and horiz.Unit or Vector3.xAxis,
		u0 = span0.Unit,
	}
	hA.trussPair = pair
	hB.trussPair = pair
	hoistPairsById[hA.hoistId] = pair
	hoistPairsById[hB.hoistId] = pair
	return pair
end

local function applyClientTrussPairPose(pair, offA, offB)
	local hA, hB = pair.a, pair.b
	local L0 = pair.L0
	local yA = pair.pA0.Y - offA
	local yB = pair.pB0.Y - offB
	local rawDy = yB - yA
	local maxDy = L0 * 0.94
	if math.abs(rawDy) > maxDy then
		if yA >= yB then
			yB = yA - maxDy
		else
			yA = yB - maxDy
		end
	end
	local dy = yB - yA
	local dx = math.sqrt(math.max(0.01, L0 * L0 - dy * dy))
	local shrink = math.max(0, L0 - dx)

	local wA = math.max(0, offA) + 0.25
	local wB = math.max(0, offB) + 0.25
	local alpha = wA / (wA + wB)

	local dXZ = pair.dirXZ
	local pA1 = Vector3.new(pair.pA0.X + dXZ.X * (shrink * alpha), yA, pair.pA0.Z + dXZ.Z * (shrink * alpha))
	local pB1 = Vector3.new(pair.pB0.X - dXZ.X * (shrink * (1 - alpha)), yB, pair.pB0.Z - dXZ.Z * (shrink * (1 - alpha)))

	local u1 = (pB1 - pA1).Unit
	local qRot = rotBetweenVec(pair.u0, u1)

	local cfA = CFrame.new(pA1) * qRot * pair.rA0
	local cfB = CFrame.new(pB1) * qRot * pair.rB0

	local function writeUnitBottom(u, cf, hookLocal)
		if not u.hoistBottom then return end
		u.hoistBottom.CFrame = cf
		if u.hoistHookMesh and u.hoistHookMesh.Anchored then
			u.hoistHookMesh.CFrame = cf * hookLocal
		end
		if u.hoistRope and u.hoistRope.Attachment0 and u.hoistRope.Attachment1 then
			local dist = (u.hoistRope.Attachment0.WorldPosition - u.hoistRope.Attachment1.WorldPosition).Magnitude
			u.hoistRope.Length = math.max(0.1, dist)
		end
	end

	if pair.primary == hA then
		writeUnitBottom(hA, cfA, pair.hookLocalA)
		writeUnitBottom(hB, cfB, pair.hookLocalB)
	else
		writeUnitBottom(hB, cfB, pair.hookLocalB)
		writeUnitBottom(hA, cfA, pair.hookLocalA)
	end
end

local defaultAttrValues = {
	dim = 0,
	shutter = 100,
	red = 100,
	green = 100,
	blue = 100,
	hue = 0,
	saturation = 0,
	zoom = 25,
	iris = 100,
	wheel = 0,
	gobo = 0,
	['gobo spin'] = 0,
	length = 15,
	width = 100,
	pitch = 0,
	height = 0,
	pan = 0,
	tilt = 0,
	spin = 0,
	['pan speed'] = 80,
	['tilt speed'] = 80,
	['spin speed'] = 80,
}

local function resolvePath(root, pathStr)
	if not root or not pathStr then return nil end
	if pathStr == '.' then
		return root
	end
	local cur = root
	for seg in pathStr:gmatch('[^/]+') do
		if not cur then return nil end
		cur = cur:FindFirstChild(seg)
	end
	return cur
end

local function collectPaths(root, pathList)
	local out = {}
	if not pathList then return out end
	for _, p in pathList do
		local inst = resolvePath(root, p)
		if inst then
			table.insert(out, inst)
		end
	end
	return out
end

local function resolveAttrRange(unit, attrName)
	if attrName == 'height' then
		local aDef = unit.modDef.attributes and unit.modDef.attributes.height
		local hi = unit.hoistMaxOffset or (aDef and type(aDef.range) == 'table' and tonumber(aDef.range[2])) or 50
		return 0, math.max(1, hi)
	end
	local aDef = unit.modDef.attributes and unit.modDef.attributes[attrName]
	if aDef and type(aDef.range) == 'table' and type(aDef.range[1]) == 'number' then
		return aDef.range[1], aDef.range[2]
	end
	if attrName == 'pan' then return -270, 270 end
	if attrName == 'tilt' then return -125, 125 end
	if attrName == 'spin' then return -3600, 3600 end
	if attrName == 'length' then return 0, 200 end
	if attrName == 'pitch' then return -100, 100 end
	if attrName == 'gobo spin' then return -100, 100 end
	if attrName == 'gobo' then return 0, (common and common.goboPresets and #common.goboPresets or 15) end
	if attrName == 'iris' then return 5, 100 end
	return 0, 100
end

local function getUnitWorldPos(unit)
	if unit.partRef and unit.partRef:IsA('BasePart') then
		return unit.partRef.Position
	end
	if unit.beamRef and unit.beamRef:IsA('Beam') then
		local a0 = unit.beamRef.Attachment0
		local a1 = unit.beamRef.Attachment1
		if a0 then
			local cf = a0.WorldCFrame
			local idx = tonumber(unit.beamRef.Name) or unit.index or 1
			local aZoom = unit.modDef and unit.modDef.attributes and unit.modDef.attributes.zoom
			if aZoom and aZoom.kind == 'laserRoundZoom' then
				local ang = (idx - 5) * (math.pi / 8)
				return (cf * CFrame.new(-math.sin(ang) * 1.1, 0, math.cos(ang) * 1.1)).Position
			elseif aZoom and aZoom.kind == 'laserFlatZoom' then
				return (cf * CFrame.new((idx - 6.5) * 0.22, 0, 0)).Position
			end
			return a0.WorldPosition
		end
		if a1 then return a1.WorldPosition end
	end
	if unit.model and unit.model:IsA('Model') then
		return unit.model:GetPivot().Position
	end
	if unit.root and unit.root:IsA('Attachment') then
		return unit.root.WorldPosition
	end
	return Vector3.zero
end

local function getUnitWorldSize(unit)
	if unit.partRef and unit.partRef:IsA('BasePart') then
		return unit.partRef.Size
	end
	return Vector3.new(1.5, 1.5, 1.5)
end

local MAX_GOBO_RAYS = 14
local GOBO_RINGS = {
	[1] = {{3, 0.58}},
	[2] = {{4, 0.58}},
	[3] = {{5, 0.62}},
	[4] = {{6, 0.65}},
	[5] = {{8, 0.72}},
	[6] = {{12, 0.78}},
	[7] = {{4, 0.30}, {4, 0.75}},
	[8] = {{2, 0.26}, {6, 0.75}},
	[9] = {{3, 0.28}, {9, 0.78}},
	[10] = {{4, 0.32}, {8, 0.78}},
	[11] = {{1, 0.001}, {6, 0.68}},
	[12] = {{1, 0.001}, {4, 0.42}, {8, 0.82}},
	[13] = {{2, 0.55}},
	[14] = {{3, 0.25}, {5, 0.56}, {4, 0.85}},
	[15] = {{6, 0.35}, {6, 0.80}},
}

local function getGoboRings(gIdx)
	if not gIdx or gIdx <= 0 then return nil end
	local gp = common and common.goboPresets and common.goboPresets[gIdx]
	if gp and gp.rings then return gp.rings end
	return GOBO_RINGS[gIdx]
end

local function applyLightingAndColor(unit)
	local aDim = unit.modDef.attributes.dim
	local aColor = unit.modDef.attributes.color
	local aWheel = unit.modDef.attributes.wheel

	local effDim = engine.getEffectiveValue(unit, 'dim')
	local effShutter = engine.getEffectiveValue(unit, 'shutter')

	local isDimParked = unit.parked and unit.parked.dim ~= nil
	if shared.blackout and not isDimParked then
		effDim = 0
	elseif unit.highlightOn and not isDimParked then
		effDim = 100
		effShutter = 100
	elseif not isDimParked then
		effDim *= shared.getMasterScalar('grand', 1)
	end

	local d = math.clamp(effDim / 100, 0, 1)
	local s = math.clamp(effShutter / 100, 0, 1)

	local col = unit.cachedColor
	if unit.highlightOn then
		col = Color3.new(1, 1, 1)
	end

	if not unit.gsOptics and aDim and aDim.modeAware and aWheel and aWheel.kind == 'profileGobo' then
		local wheelVal = engine.getEffectiveValue(unit, 'wheel')
		local isGobo = wheelVal >= 50
		local bLamp = resolvePath(unit.model, 'use/lamps/beam')
		local gLamp = resolvePath(unit.model, 'use/lamps/gobo')
		if bLamp or gLamp then
			local bright = aDim.brightness or 2
			local bDim = isGobo and 0 or d
			local gDim = isGobo and d or 0

			if bLamp then
				local bOut = bDim * s
				bLamp.Transparency = 1 - bOut
				bLamp.Color = col
				local bLight = bLamp:FindFirstChild('light')
				if bLight then
					bLight.Brightness = bOut * bright
					bLight.Color = col
				end
				local bBeam = bLamp:FindFirstChild('beam')
				if bBeam then
					bBeam.Enabled = shared.options.beams ~= false
					bBeam.Transparency = NumberSequence.new(1 - bOut, 1)
					bBeam.Brightness = (aDim.beamBrightness or 0.25) * s
					bBeam.Color = ColorSequence.new(col)
				end
			end

			if gLamp then
				local gOut = gDim * s
				gLamp.Transparency = 1 - gOut
				gLamp.Color = col
				local gLight = gLamp:FindFirstChild('light')
				if gLight then
					gLight.Brightness = gOut * bright
					gLight.Color = col
				end
				local gBeams = gLamp:FindFirstChild('beams')
				if gBeams then
					for _, bm in gBeams:GetChildren() do
						if bm:IsA('Beam') then
							bm.Enabled = shared.options.beams ~= false
							bm.Transparency = NumberSequence.new(1 - gOut, 1)
							bm.Brightness = (aDim.goboBeamBrightness or 0.025) * s
							bm.Color = ColorSequence.new(col)
						end
					end
				end
			end
			return
		end
	end

	local out = d * s
	local hazeFactor = math.clamp(0.35 + 0.9 * ((shared.haze or 60) / 100), 0.1, 1.5) * (shared.beamGain or 1.15)
	local bright = (aDim and aDim.brightness) or 2
	local beamBright = ((aDim and aDim.beamBrightness) or 0.25) * hazeFactor

	for _, part in unit.parts do
		part.Transparency = 1 - out
		if aColor then
			part.Color = col
		end
	end

	local gifActive = unit.fixture == 'display'
		and unit.model
		and shared.activeGifModels
		and shared.activeGifModels[unit.model.Name] == true
	local gAlpha = unit.gifAlpha or (gifActive and 1 or 0)
	local hasDimFx = (unit.fxAbs and unit.fxAbs.dim ~= nil)
		or (unit.fxRel and math.abs(unit.fxRel.dim or 0) > 0.001)
		or (unit.stepVal and unit.stepVal.dim ~= nil)
		or (unit.pbVal and unit.pbVal.dim ~= nil)
	local baseDimSet = (unit.base and (unit.base.dim or 0) > 0.001)
	for _, img in unit.images do
		local imgOut = out
		if not shared.blackout or isDimParked then
			if hasDimFx or baseDimSet then

				imgOut = (gifActive or gAlpha > 0.001) and (out * gAlpha) or out
			elseif gifActive or gAlpha > 0.001 then

				imgOut = math.max(out, gAlpha * s * shared.getMasterScalar('grand', 1))
			end
		end
		img.ImageTransparency = 1 - math.clamp(imgOut, 0, 1)
		if aColor then
			img.ImageColor3 = col
		end
	end

	local hideCenterLight = false
	if unit.gsOptics then
		local gIdx = math.round(engine.getEffectiveValue(unit, 'gobo'))
		if gIdx == 0 and engine.getEffectiveValue(unit, 'wheel') >= 50 then
			gIdx = 5
		end
		hideCenterLight = (getGoboRings(gIdx) ~= nil)
	end
	for _, lt in unit.lights do
		local isBmLeader = lt:GetAttribute('ReducerLeader') == true
		if isBmLeader or hideCenterLight then
			if lt.Enabled then
				lt.Enabled = false
			end
		else
			lt.Enabled = (out > 0.001)
		end
		lt.Brightness = out * bright
		if aColor then
			lt.Color = col
		end
		if isBmLeader and reducer then
			reducer.markLightDirty(lt)
		end
	end

	local isLaser = unit.fixture == 'laser'
	local lState = isLaser and shared.laserState or nil
	local lFx = isLaser and unit.laserFx or nil
	local lFxOn = (type(lFx) == 'table' and lFx.active == true)

	local unitDb = nil
	if isLaser and unit.model then
		local owner = unit.model.Name
		local path = unit.model:GetFullName()
		local marker = '.laser.'
		local mi = string.find(path, marker, 1, true)
		if mi then
			local rest = string.sub(path, mi + #marker)
			owner = string.match(rest, '^([^%.]+)') or owner
		end
		unitDb = {owner = owner, flat = {}, round = {}}
		local pixels = unit.model:FindFirstChild('use') and unit.model.use:FindFirstChild('pixels')
		if pixels then
			local function scanDb(folder, modName)
				if not folder then return end
				for _, c in ipairs(folder:GetChildren()) do
					if c:IsA('Beam') then unitDb[modName][c] = c.Name end
				end
			end
			scanDb(pixels:FindFirstChild('2'), 'flat')
			scanDb(pixels:FindFirstChild('3'), 'round')
		end
	end
	for _, bm in unit.beams do
		if unit._baseLightEmission == nil then
			unit._baseLightEmission = bm.LightEmission
		end
		local beamDisabled = false
		if lState and lState.disabledBeams and unitDb then
			local db = lState.disabledBeams
			local modOf = nil
			if unitDb.flat[bm] then modOf = 'flat' elseif unitDb.round[bm] then modOf = 'round' end
			beamDisabled = (modOf and db[unitDb.owner .. ':' .. modOf .. ':' .. bm.Name] == true)
				or db[unitDb.owner .. ':' .. bm.Name] == true
				or db[bm.Name] == true
		end
		bm.Enabled = (shared.options.beams ~= false) and not beamDisabled
		local texTrans = bm:GetAttribute('BlurTexTrans')
		local alphaOut = out
		if isLaser and lFxOn then
			local hasExplicitDim = (unit.progOverride and unit.progOverride.dim)
				or (unit.pbVal and unit.pbVal.dim ~= nil)
				or (unit.stepVal and unit.stepVal.dim ~= nil)
				or (unit.fxAbs and unit.fxAbs.dim ~= nil)
			local masterDim = hasExplicitDim and out or ((shared.blackout and not isDimParked) and 0 or (unit.highlightOn and 1 or (s * (isDimParked and 1 or shared.getMasterScalar('grand', 1)))))
			local fxAlpha = (lFx.on ~= false) and (1 - math.clamp(tonumber(lFx.trans) or 0, 0, 1)) or 0
			alphaOut = masterDim * fxAlpha
		end
		if type(texTrans) == 'number' then
			alphaOut = alphaOut * (1 - math.clamp(texTrans, 0, 1))
		end
		local clampedAlpha = math.clamp(alphaOut, 0, 1)
		if isLaser and lFxOn and lFx.beamMode == 'transverse' then
			bm.Transparency = NumberSequence.new(1 - clampedAlpha)
		else
			bm.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1 - clampedAlpha),
				NumberSequenceKeypoint.new(0.72, 1 - clampedAlpha * 0.72),
				NumberSequenceKeypoint.new(1, 1),
			})
		end
		local texBright = bm:GetAttribute('BlurTexBright')
		if isLaser and lState then
			if not lState.flicker then
				local baseB = (type(texBright) == 'number' and texBright) or lState.baseBright or 2.2
				bm.Brightness = baseB * s
			end
		else
			bm.Brightness = ((type(texBright) == 'number' and texBright) or beamBright) * s
		end
		if isLaser then
			if bm:GetAttribute('BlurTexId') == nil then
				local wantFeatherTex = lFxOn and (lFx.beamMode == 'sheet' or (lFx.beamMode == 'hybrid' and not lFx.isCoreRay))
				local targetTex = wantFeatherTex and 'rbxassetid://11528791539' or ''
				if bm.Texture ~= targetTex then bm.Texture = targetTex end
				bm.TextureMode = Enum.TextureMode.Stretch
				bm.TextureLength = 1
				bm.TextureSpeed = 0
			end
			if lFxOn then
				if type(lFx.emission) == 'number' then
					bm.LightEmission = math.clamp(lFx.emission, 0, 1)
				end
				bm.LightInfluence = 0
				if lFx.faceCamera ~= nil then
					bm.FaceCamera = (lFx.faceCamera == true)
				end
				bm.Segments = 1
				bm.CurveSize0 = 0
				bm.CurveSize1 = 0
				if type(lFx.width0) == 'number' then
					bm.Width0 = math.max(0.02, lFx.width0)
				end
				if type(lFx.bright) == 'number' then
					bm.Brightness = lFx.bright * s
				end
			else
				local texLE = bm:GetAttribute('BlurTexLE')
				bm.LightEmission = (type(texLE) == 'number' and texLE) or unit._baseLightEmission or 1
				bm.LightInfluence = 0
				bm.Segments = 1
				bm.CurveSize0 = 0
				bm.CurveSize1 = 0
				bm.Width0 = 0.04
			end
		end
		if aColor then
			local finalCol = col
			if isLaser and lFxOn then
				local cMode = lFx.colorMode or 'auto'
				local fxCol = lFx.color3
				local hasConsoleFxColor = (unit.fxAbs and unit.fxAbs.red ~= nil)
					or (unit.fxRel and unit.fxRel.red ~= nil)
					or (unit.stepVal and unit.stepVal.red ~= nil)
				if cMode == 'preset' and fxCol then
					finalCol = fxCol
				elseif cMode == 'console' then
					finalCol = col
				elseif lFx.forceColor and fxCol then
					finalCol = fxCol
				elseif hasConsoleFxColor then
					finalCol = col
				elseif fxCol then
					finalCol = fxCol
				end
			end
			if isLaser and lFxOn and (lFx.hotCore or lFx.colorTip) then
				local tipCol = lFx.colorTip or finalCol
				local startCol = lFx.hotCore and finalCol:Lerp(Color3.new(1, 1, 1), 0.45) or finalCol
				bm.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, startCol),
					ColorSequenceKeypoint.new(0.24, finalCol),
					ColorSequenceKeypoint.new(1, tipCol),
				})
			else
				bm.Color = ColorSequence.new(finalCol)
			end
		end
	end
end

local function applyOptics(unit)
	local aZoom = unit.modDef.attributes.zoom
	if aZoom then
		local z = engine.getEffectiveValue(unit, 'zoom')
		if aZoom.kind == 'profileZoom' then
			local irisFrac = math.clamp(engine.getEffectiveValue(unit, 'iris'), 5, 100) / 100
			local irisScale = 0.22 + 0.78 * irisFrac
			local t = math.clamp(z / 100, 0, 1)
			local angle = (aZoom.range.light[1] + (aZoom.range.light[2] - aZoom.range.light[1]) * t) * irisScale
			local bw = (aZoom.range.beam[1] + (aZoom.range.beam[2] - aZoom.range.beam[1]) * t) * irisScale
			local gw = (aZoom.range.goboWidth[1] + (aZoom.range.goboWidth[2] - aZoom.range.goboWidth[1]) * t) * irisScale
			local gs = (aZoom.range.goboSpread[1] + (aZoom.range.goboSpread[2] - aZoom.range.goboSpread[1]) * t) * irisScale
			for _, lt in unit.zoomLights do
				if lt:IsA('SpotLight') then
					lt.Angle = angle
					if reducer and lt:GetAttribute('ReducerLeader') == true then
						reducer.markLightDirty(lt)
					end
				end
			end
			for _, bm in unit.zoomBeams do
				local ovW = bm:GetAttribute('BlurTexWidth')
				if type(ovW) ~= 'number' then
					bm.Width1 = bw
				end
			end
			local gBeams = resolvePath(unit.model, 'use/lamps/gobo/beams')
			if gBeams then
				local step = math.pi / 4
				local spinRad = math.rad(unit.goboSpin or 0)
				local bIdx = 0
				for _, bm in gBeams:GetChildren() do
					if bm:IsA('Beam') then
						bIdx += 1
						bm.Width1 = gw
						if bm.Attachment1 then
							local ang = bIdx * step + spinRad
							local sn = math.sin(ang)
							local cs = math.cos(ang)
							local defLen = (unit.beamDefaults and unit.beamDefaults[bm] and unit.beamDefaults[bm].Y) or 160
							local curPos = Vector3.new(sn * gs, defLen, cs * gs)
							if unit.beamDefaults then
								unit.beamDefaults[bm] = curPos
							end
							bm.Attachment1.Position = curPos
						end
					end
				end
			end
		elseif aZoom.kind == 'laserFlatZoom' then
			local bm = unit.beamRef
			if bm and bm.Attachment1 then
				local norm = math.clamp(z / 100, -1, 1)
				local wVal = math.clamp(engine.getEffectiveValue(unit, 'width') / 100, 0, 1)
				if bm:GetAttribute('BlurTexId') ~= nil then
					bm.TextureLength = 34.5 * wVal
				end
				local fxW = (unit.laserFx and unit.laserFx.active and tonumber(unit.laserFx.width)) or 1
				local len = math.clamp(tonumber(shared.laserState and shared.laserState.beamLength) or 150, 10, 2000)
				local lenScale = len / 150
				if unit.laserFx and unit.laserFx.active and (unit.laserFx.beamMode == 'sheet' or unit.laserFx.beamMode == 'hybrid') then
					local dens = math.max(2, tonumber(unit.laserFx.density) or (unit.laserTotalBeams or 32))
					local spreadPct = math.clamp(tonumber(unit.laserFx.spread) or 0.85, 0.1, 1.5)
					local fanGap = (spreadPct * lenScale * 136) / math.max(1, dens - 1)
					if unit.laserFx.beamMode == 'hybrid' and unit.laserFx.isCoreRay then
						bm.Width1 = math.clamp(0.24 * fxW, 0.10, 0.9)
					else
						bm.Width1 = math.clamp(fanGap * 1.55 * math.clamp(fxW, 0.15, 2.0), 0.85, 3.4)
					end
				elseif unit.laserFx and unit.laserFx.active and unit.laserFx.beamMode == 'transverse' then
					bm.Width1 = math.clamp(0.32 * fxW, 0.12, 0.95)
				else
					bm.Width1 = math.clamp((0.18 + 0.32 * wVal * math.abs(norm)) * math.clamp(fxW, 0.15, 2.0), 0.10, 1.4)
				end
			end
		elseif aZoom.kind == 'laserRoundZoom' then
			local bm = unit.beamRef
			if bm and bm.Attachment1 then
				local norm = math.clamp(z / 100, -1, 1)
				local wVal = math.clamp(engine.getEffectiveValue(unit, 'width') / 100, 0, 1)
				bm.TextureLength = 76.5 * wVal
				local baseW = (shared.laserState and shared.laserState.width) or 1
				local fxW = (unit.laserFx and unit.laserFx.active and tonumber(unit.laserFx.width)) or 1
				bm.Width1 = ((wVal <= 0.001) and baseW or (baseW + 76.5 * wVal * math.abs(norm))) * math.clamp(fxW, 0.05, 10)
			end
		else
			local irisFrac = math.clamp(engine.getEffectiveValue(unit, 'iris'), 5, 100) / 100
			local irisScale = 0.22 + 0.78 * irisFrac
			local t = math.clamp(z / 100, 0, 1)
			if aZoom.range and aZoom.range.light then
				local lo, hi = aZoom.range.light[1], aZoom.range.light[2]
				for _, lt in unit.zoomLights do
					if lt:IsA('SpotLight') then
						lt.Angle = (lo + (hi - lo) * t) * irisScale
						if reducer and lt:GetAttribute('ReducerLeader') == true then
							reducer.markLightDirty(lt)
						end
					end
				end
			end
			if aZoom.range and aZoom.range.beam then
				local lo, hi = aZoom.range.beam[1], aZoom.range.beam[2]
				for _, bm in unit.zoomBeams do
					local ovW = bm:GetAttribute('BlurTexWidth')
					if type(ovW) ~= 'number' then
						bm.Width1 = (lo + (hi - lo) * t) * irisScale
					end
				end
			end
		end
	end

	if unit.fixture == 'laser' and unit.beamRef and unit.beamRef.Attachment1 and (unit.module == 'flat' or unit.module == 'round') then
		local bm = unit.beamRef
		local idx = tonumber(bm.Name) or 1
		local len = math.clamp(tonumber(shared.laserState and shared.laserState.beamLength) or 150, 10, 2000)
		local lenScale = len / 150
		local spread = 68 * lenScale
		local zScale = math.clamp(engine.getEffectiveValue(unit, 'zoom') / 100, -1, 1)
		local pVal = (unit.module == 'flat') and math.clamp(engine.getEffectiveValue(unit, 'pitch') / 100, -1, 1) or 0

		local baseX, baseZ
		if unit.module == 'flat' then
			local nFlat = math.max(2, tonumber(unit.laserTotalBeams) or 32)
			local center = (nFlat + 1) * 0.5
			local step = 136 / math.max(1, nFlat - 1)
			baseX = (idx - center) * step * lenScale * zScale
			baseZ = spread * pVal
		else
			local a = (idx - 5) * (math.pi / 8)
			baseX = -math.sin(a) * spread * zScale
			baseZ = math.cos(a) * spread * zScale
		end

		local lFx = unit.laserFx
		if bm.Attachment0 and not origBeamA0[bm] and bm.Attachment0.Name ~= ('BlurTransA0_' .. tostring(idx)) then
			origBeamA0[bm] = bm.Attachment0
		end
		local origA0 = origBeamA0[bm] or bm.Attachment0
		if lFx and lFx.active and lFx.beamMode == 'transverse' and lFx.panB ~= nil and origA0 and origA0.Parent then
			local panANorm = math.clamp(((tonumber(lFx.pan) or 128) - 128) / 127, -1, 1)
			local tiltANorm = math.clamp(((tonumber(lFx.tilt) or 128) - 128) / 127, -1, 1)
			local panBNorm = math.clamp(((tonumber(lFx.panB) or 128) - 128) / 127, -1, 1)
			local tiltBNorm = math.clamp(((tonumber(lFx.tiltB) or 128) - 128) / 127, -1, 1)
			local depthA = math.max(10, len * (0.42 + (tonumber(lFx.depthA) or 0) * 0.12))
			local depthB = math.max(10, len * (0.42 + (tonumber(lFx.depthB) or 0) * 0.12))
			local tName = 'BlurTransA0_' .. tostring(idx)
			local transA0 = origA0.Parent:FindFirstChild(tName)
			if not transA0 then
				transA0 = Instance.new('Attachment')
				transA0.Name = tName
				transA0.Parent = origA0.Parent
			end
			if bm.Attachment0 ~= transA0 then bm.Attachment0 = transA0 end
			transA0.Position = Vector3.new(panANorm * spread * zScale, depthA, (pVal + tiltANorm) * spread)
			bm.Attachment1.Position = Vector3.new(panBNorm * spread * zScale, depthB, (pVal + tiltBNorm) * spread)
		else
			if origA0 and bm.Attachment0 ~= origA0 then
				bm.Attachment0 = origA0
			end
			if lFx and lFx.active then
				local panNorm = math.clamp(((tonumber(lFx.pan) or 128) - 128) / 127, -1, 1)
				local tiltNorm = math.clamp(((tonumber(lFx.tilt) or 128) - 128) / 127, -1, 1)
				if lFx.directAim then
					bm.Attachment1.Position = Vector3.new(panNorm * spread * zScale, len, (pVal + tiltNorm) * spread)
				else
					bm.Attachment1.Position = Vector3.new(baseX + panNorm * spread, len, baseZ + tiltNorm * spread)
				end
			else
				bm.Attachment1.Position = Vector3.new(baseX, len, baseZ)
			end
		end
	end

	local aLen = unit.modDef.attributes.length
	if aLen and aLen.kind == 'followLength' then
		local lVal = math.max(0, engine.getEffectiveValue(unit, 'length'))
		local e1 = resolvePath(unit.model, 'use/lamp/end 1')
		local e2 = resolvePath(unit.model, 'use/lamp/end 2')
		if e1 and e1:IsA('Attachment') then
			e1.Position = Vector3.new(0, 0, -0.075 + lVal)
		end
		if e2 and e2:IsA('Attachment') then
			e2.Position = Vector3.new(0, 0, math.max(-0.075 + lVal - 15, -0.075))
		end
	end

	local aHeight = unit.modDef.attributes.height
	if aHeight and aHeight.kind == 'hoistOffset' and unit.hoistBottom and unit.hoistDefaultBottomCFrame then
		local hVal = math.clamp(engine.getEffectiveValue(unit, 'height'), 0, unit.hoistMaxOffset or 50)
		local pair = ensureHoistPairClient(unit)
		if pair then
			local offA = math.clamp(engine.getEffectiveValue(pair.a, 'height'), 0, pair.a.hoistMaxOffset or 50)
			local offB = math.clamp(engine.getEffectiveValue(pair.b, 'height'), 0, pair.b.hoistMaxOffset or 50)
			applyClientTrussPairPose(pair, offA, offB)
		else
			local offsetVec = Vector3.new(0, -hVal, 0)
			unit.hoistBottom.CFrame = unit.hoistDefaultBottomCFrame + offsetVec
			if unit.hoistHookMesh and unit.hoistHookMesh.Anchored and unit.hoistDefaultHookCFrame then
				unit.hoistHookMesh.CFrame = unit.hoistDefaultHookCFrame + offsetVec
			end
			if unit.hoistRope and unit.hoistRope.Attachment0 and unit.hoistRope.Attachment1 then
				local dist = (unit.hoistRope.Attachment0.WorldPosition - unit.hoistRope.Attachment1.WorldPosition).Magnitude
				unit.hoistRope.Length = math.max(0.1, dist)
			end
		end
		if unit._skipNextHoistSync then
			unit._skipNextHoistSync = nil
			if unit.hoistId then
				hoistLastSent[unit.hoistId] = hVal
			end
		elseif unit.hoistId and math.abs((hoistLastSent[unit.hoistId] or -999) - hVal) > 0.03 then
			hoistNeedsSync[unit.hoistId] = hVal
		end
	end
end

local function updateColorCache(unit)
	local r = math.clamp(engine.getEffectiveValue(unit, 'red') / 100, 0, 1)
	local g = math.clamp(engine.getEffectiveValue(unit, 'green') / 100, 0, 1)
	local b = math.clamp(engine.getEffectiveValue(unit, 'blue') / 100, 0, 1)
	local col = Color3.new(r, g, b)
	if unit.stepVal.saturation ~= nil or unit.fxAbs.saturation ~= nil or unit.fxRel.saturation ~= nil then
		local h, curS, v = col:ToHSV()
		if curS < 1e-4 then
			h = ((unit.base.hue or 0) % 100) / 100
		end
		local effSat = math.clamp(engine.getEffectiveValue(unit, 'saturation') / 100, 0, 1)
		col = Color3.fromHSV(h, effSat, v)
	end
	unit.cachedColor = col
end

local function applyMotors(unit, dt)
	for _, axis in {'pan', 'tilt', 'spin'} do
		local m = unit.motors[axis]
		if m then
			local targetDeg = engine.getEffectiveValue(unit, axis)
			if (axis == 'pan' and unit._invertPan) or (axis == 'tilt' and unit._invertTilt) then
				targetDeg = -targetDeg
			end
			local lo, hi = resolveAttrRange(unit, axis)
			targetDeg = math.clamp(targetDeg, lo, hi)
			local targetRad = math.rad(targetDeg)

			local speedVal = engine.getEffectiveValue(unit, axis .. ' speed')
			if speedVal >= 99 or unit.posTweenActive or not dt then
				m.DesiredAngle = targetRad
				unit.motorAngle[axis] = targetRad
			else
				local maxStep = math.rad(math.max(12, speedVal * 6)) * dt
				local cur = unit.motorAngle[axis] or m.DesiredAngle
				local diff = targetRad - cur
				if math.abs(diff) <= maxStep then
					cur = targetRad
				else
					cur += math.sign(diff) * maxStep
				end
				unit.motorAngle[axis] = cur
				m.DesiredAngle = cur
			end
		end
	end
end

local function normalIdToVector(face)
	if face == Enum.NormalId.Front then return Vector3.new(0, 0, -1) end
	if face == Enum.NormalId.Back then return Vector3.new(0, 0, 1) end
	if face == Enum.NormalId.Top then return Vector3.new(0, 1, 0) end
	if face == Enum.NormalId.Bottom then return Vector3.new(0, -1, 0) end
	if face == Enum.NormalId.Right then return Vector3.new(1, 0, 0) end
	if face == Enum.NormalId.Left then return Vector3.new(-1, 0, 0) end
	return Vector3.new(0, 1, 0)
end

local function detectHeadBeamDir(unit)
	local headPart = (unit.motors.tilt and unit.motors.tilt.Part1) or (unit.motors.pan and unit.motors.pan.Part1)
	if not headPart then
		return Vector3.new(0, 1, 0)
	end

	local function toHeadLocal(worldDir)
		if worldDir.Magnitude < 1e-4 then return nil end
		return headPart.CFrame:VectorToObjectSpace(worldDir.Unit)
	end

	if unit.fixture == 'laser' and unit.motors.spin and unit.motors.spin.Part1 then
		local d = toHeadLocal(unit.motors.spin.Part1.CFrame.UpVector)
		if d then return d end
	end

	local function avgBeamList(beams)
		local sum = Vector3.zero
		local count = 0
		for _, bm in beams do
			if bm:IsA('Beam') and bm.Attachment0 and bm.Attachment1 then
				local diff = bm.Attachment1.WorldPosition - bm.Attachment0.WorldPosition
				if diff.Magnitude > 0.01 then
					sum += diff.Unit
					count += 1
				end
			end
		end
		if count > 0 and sum.Magnitude > 1e-4 then
			return toHeadLocal(sum / count)
		end
		return nil
	end

	local dBeam = avgBeamList(unit.beams)
	if dBeam then return dBeam end
	if unit.model then
		local dDescBeam = avgBeamList(unit.model:GetDescendants())
		if dDescBeam then return dDescBeam end
	end

	local function avgLightList(lights)
		local sum = Vector3.zero
		local count = 0
		for _, lt in lights do
			if lt:IsA('SpotLight') or lt:IsA('SurfaceLight') then
				local p = lt.Parent
				local localFace = normalIdToVector(lt.Face)
				local wDir = p:IsA('BasePart') and p.CFrame:VectorToWorldSpace(localFace)
					or (p:IsA('Attachment') and p.WorldCFrame:VectorToWorldSpace(localFace))
				if wDir and wDir.Magnitude > 1e-4 then
					sum += wDir.Unit
					count += 1
				end
			end
		end
		if count > 0 and sum.Magnitude > 1e-4 then
			return toHeadLocal(sum / count)
		end
		return nil
	end

	local dLight = avgLightList(unit.lights)
	if dLight then return dLight end
	if unit.model then
		local dDescLight = avgLightList(unit.model:GetDescendants())
		if dDescLight then return dDescLight end
	end

	if unit.motors.spin and unit.motors.spin.Part1 then
		local d = toHeadLocal(unit.motors.spin.Part1.CFrame.UpVector)
		if d then return d end
	end

	return Vector3.new(0, 1, 0)
end

local r6r15AvatarFallback = {
	Torso = {'UpperTorso', 'LowerTorso'},
	UpperTorso = {'Torso'},
	LowerTorso = {'Torso'},
	['Left Arm'] = {'LeftUpperArm', 'LeftLowerArm', 'LeftHand'},
	['Right Arm'] = {'RightUpperArm', 'RightLowerArm', 'RightHand'},
	['Left Leg'] = {'LeftUpperLeg', 'LeftLowerLeg', 'LeftFoot'},
	['Right Leg'] = {'RightUpperLeg', 'RightLowerLeg', 'RightFoot'},
	LeftHand = {'Left Arm'},
	LeftLowerArm = {'Left Arm'},
	LeftUpperArm = {'Left Arm'},
	RightHand = {'Right Arm'},
	RightLowerArm = {'Right Arm'},
	RightUpperArm = {'Right Arm'},
	LeftFoot = {'Left Leg'},
	LeftLowerLeg = {'Left Leg'},
	LeftUpperLeg = {'Left Leg'},
	RightFoot = {'Right Leg'},
	RightLowerLeg = {'Right Leg'},
	RightUpperLeg = {'Right Leg'},
}

local function findObjectByPath(pathStr)
	if type(pathStr) ~= 'string' or #pathStr == 0 then return nil end
	local cur = workspace
	for seg in pathStr:gmatch('[^/]+') do
		if not cur then return nil end
		cur = cur:FindFirstChild(seg)
	end
	return cur
end

local function resolveFollowWorldPos(followState)
	if not followState or not followState.mode then return nil end
	if followState.mode == 'pointer' then
		local name = followState.playerName or shared.getLocalPlayer().Name
		return shared.pointerPositions[name]
	elseif followState.mode == 'player' then
		local needle = string.lower(followState.playerName or '')
		local targetPlr = nil
		for _, p in players:GetPlayers() do
			if p.Name:lower() == needle or p.DisplayName:lower() == needle then
				targetPlr = p
				break
			end
		end
		if targetPlr and targetPlr.Character then
			local char = targetPlr.Character
			local partName = followState.partName or 'HumanoidRootPart'
			local targetPart = char:FindFirstChild(partName)
			if not targetPart then
				local alts = r6r15AvatarFallback[partName]
				if alts then
					for _, alt in alts do
						local found = char:FindFirstChild(alt)
						if found and found:IsA('BasePart') then
							targetPart = found
							break
						end
					end
				end
			end
			if not targetPart or not targetPart:IsA('BasePart') then
				targetPart = char:FindFirstChild('HumanoidRootPart') or char:FindFirstChild('Head')
			end
			if targetPart and targetPart:IsA('BasePart') then
				return targetPart.Position
			end
		end
	elseif followState.mode == 'object' then
		local obj = findObjectByPath(followState.objectPath)
		if obj then
			if obj:IsA('BasePart') then
				return obj.Position
			elseif obj:IsA('Model') then
				local cf = obj:GetBoundingBox()
				return cf.Position
			end
		end
	end
	return nil
end

local function solveSingleAxis(motor, basePart, e_head, worldDir, loDeg, hiDeg, curDeg)
	local d_base = basePart.CFrame:VectorToObjectSpace(worldDir).Unit
	local d_j = motor.C0.Rotation:VectorToObjectSpace(d_base)
	local u = motor.C1.Rotation:VectorToObjectSpace(e_head).Unit

	local xyU = math.sqrt(u.X * u.X + u.Y * u.Y)
	local xyD = math.sqrt(d_j.X * d_j.X + d_j.Y * d_j.Y)
	if xyU < 1e-5 or xyD < 1e-5 then
		return math.clamp(curDeg, loDeg, hiDeg)
	end

	local baseDeg = math.deg(math.atan2(d_j.Y, d_j.X) - math.atan2(u.Y, u.X))
	local bestDeg = math.clamp(curDeg, loDeg, hiDeg)
	local bestDot = -math.huge
	local bestCost = math.huge

	local kCenter = (loDeg == -math.huge or hiDeg == math.huge) and math.round((curDeg - baseDeg) / 360) or 0
	local kMin = (loDeg == -math.huge) and (kCenter - 1) or math.max(kCenter - 4, math.floor((loDeg - baseDeg) / 360) - 1)
	local kMax = (hiDeg == math.huge) and (kCenter + 1) or math.min(kCenter + 4, math.ceil((hiDeg - baseDeg) / 360) + 1)

	for k = kMin, kMax do
		local raw = baseDeg + k * 360
		local clamped = math.clamp(raw, loDeg, hiDeg)
		local rad = math.rad(clamped)
		local c, s = math.cos(rad), math.sin(rad)
		local achieved = Vector3.new(u.X * c - u.Y * s, u.X * s + u.Y * c, u.Z)
		local dot = achieved:Dot(d_j)
		local cost = math.abs(clamped - curDeg)
		if dot > bestDot + 1e-5 or (math.abs(dot - bestDot) <= 1e-5 and cost < bestCost) then
			bestDot = dot
			bestCost = cost
			bestDeg = clamped
		end
	end
	return bestDeg
end

local function solvePanTilt(panM, tiltM, basePart, e_head, worldDir, panLo, panHi, tiltLo, tiltHi, curPanDeg, curTiltDeg)
	local d_base = basePart.CFrame:VectorToObjectSpace(worldDir).Unit

	local C0_p_rot = panM.C0.Rotation
	local C1_p_rot = panM.C1.Rotation
	local C0_t_rot = tiltM.C0.Rotation
	local C1_t_rot = tiltM.C1.Rotation

	local d_p = C0_p_rot:VectorToObjectSpace(d_base)
	local u_t = C1_t_rot:VectorToObjectSpace(e_head).Unit
	local M = C1_p_rot:Inverse() * C0_t_rot
	local n = M:VectorToObjectSpace(Vector3.zAxis)

	local A = n.X * u_t.X + n.Y * u_t.Y
	local B = n.Y * u_t.X - n.X * u_t.Y
	local C = d_p.Z - n.Z * u_t.Z
	local R = math.sqrt(A * A + B * B)

	local tiltCandidates = {}
	if R < 1e-5 then
		table.insert(tiltCandidates, curTiltDeg)
	else
		local phi = math.atan2(B, A)
		local ratio = math.clamp(C / R, -1, 1)
		local delta = math.acos(ratio)
		table.insert(tiltCandidates, math.deg(phi + delta))
		if delta > 1e-4 then
			table.insert(tiltCandidates, math.deg(phi - delta))
		end
	end

	local bestPan = math.clamp(curPanDeg, panLo, panHi)
	local bestTilt = math.clamp(curTiltDeg, tiltLo, tiltHi)
	local bestDot = -math.huge
	local bestCost = math.huge

	for _, tBase in tiltCandidates do
		local tCenter = (tiltLo == -math.huge or tiltHi == math.huge) and math.round((curTiltDeg - tBase) / 360) or 0
		local tkMin = (tiltLo == -math.huge) and (tCenter - 1) or math.max(tCenter - 3, math.floor((tiltLo - tBase) / 360))
		local tkMax = (tiltHi == math.huge) and (tCenter + 1) or math.min(tCenter + 3, math.ceil((tiltHi - tBase) / 360))

		for tk = tkMin, tkMax do
			local tRaw = tBase + tk * 360
			local tClamped = math.clamp(tRaw, tiltLo, tiltHi)
			local tRad = math.rad(tClamped)

			local ct, st = math.cos(tRad), math.sin(tRad)
			local q = Vector3.new(u_t.X * ct - u_t.Y * st, u_t.X * st + u_t.Y * ct, u_t.Z)
			local w = M:VectorToWorldSpace(q)

			local wXY = math.sqrt(w.X * w.X + w.Y * w.Y)
			local dXY = math.sqrt(d_p.X * d_p.X + d_p.Y * d_p.Y)

			local pBase
			if wXY < 1e-5 or dXY < 1e-5 then
				pBase = curPanDeg
			else
				pBase = math.deg(math.atan2(d_p.Y, d_p.X) - math.atan2(w.Y, w.X))
			end

			local pCenter = (panLo == -math.huge or panHi == math.huge) and math.round((curPanDeg - pBase) / 360) or 0
			local pkMin = (panLo == -math.huge) and (pCenter - 1) or math.max(pCenter - 3, math.floor((panLo - pBase) / 360))
			local pkMax = (panHi == math.huge) and (pCenter + 1) or math.min(pCenter + 3, math.ceil((panHi - pBase) / 360))

			for pk = pkMin, pkMax do
				local pRaw = pBase + pk * 360
				local pClamped = math.clamp(pRaw, panLo, panHi)
				local pRad = math.rad(pClamped)
				local cp, sp = math.cos(pRad), math.sin(pRad)
				local achieved_p = Vector3.new(w.X * cp - w.Y * sp, w.X * sp + w.Y * cp, w.Z)
				local dot = achieved_p:Dot(d_p)
				local cost = math.abs(pClamped - curPanDeg) + math.abs(tClamped - curTiltDeg)
				if dot > bestDot + 1e-5 or (math.abs(dot - bestDot) <= 1e-5 and cost < bestCost) then
					bestDot = dot
					bestCost = cost
					bestPan = pClamped
					bestTilt = tClamped
				end
			end
		end
	end

	return bestPan, bestTilt
end

local function aimUnitAtPoint(unit, targetPos)
	local panM = unit.motors.pan
	local tiltM = unit.motors.tilt
	if not panM and not tiltM then return end

	if unit.fixture == 'follow spotlight' then
		local lamp = resolvePath(unit.model, 'use/lamp')
		if lamp and lamp:FindFirstChild('start') then
			local dist = (lamp.start.WorldPosition - targetPos).Magnitude
			unit.followOverride.length = dist
		end
	end

	local basePart = (panM and panM.Part0) or (tiltM and tiltM.Part0)
	local headPart = (tiltM and tiltM.Part1) or (panM and panM.Part1)
	if not basePart or not headPart then return end

	local origin = headPart.Position
	local worldDir = targetPos - origin
	if worldDir.Magnitude < 0.01 then return end

	local e_head = unit.headBeamDir or Vector3.new(0, 1, 0)
	local panLo, panHi = resolveAttrRange(unit, 'pan')
	local tiltLo, tiltHi = resolveAttrRange(unit, 'tilt')
	local curPan = math.clamp(math.deg(unit.motorAngle.pan or 0), panLo, panHi)
	local curTilt = math.clamp(math.deg(unit.motorAngle.tilt or 0), tiltLo, tiltHi)

	if panM and tiltM and tiltM.Part0 == panM.Part1 then
		local bestPan, bestTilt = solvePanTilt(panM, tiltM, basePart, e_head, worldDir, panLo, panHi, tiltLo, tiltHi, curPan, curTilt)
		unit.followOverride.pan = bestPan
		unit.followOverride.tilt = bestTilt
	elseif tiltM then
		unit.followOverride.tilt = solveSingleAxis(tiltM, tiltM.Part0 or basePart, e_head, worldDir, tiltLo, tiltHi, curTilt)
	elseif panM then
		unit.followOverride.pan = solveSingleAxis(panM, basePart, e_head, worldDir, panLo, panHi, curPan)
	end
end

local GLARE_CORE_IMG = 'rbxasset://textures/particles/explosion01_implosion_main.dds'
local GLARE_STAR_IMG = 'rbxasset://textures/glow.png'
local SHADOW_BUDGET = 4
local BEAM_FADE_START = 260
local BEAM_FADE_END = 420

local beamRayParams = RaycastParams.new()
beamRayParams.FilterType = Enum.RaycastFilterType.Exclude
beamRayParams.RespectCanCollide = true
local beamExcludeList = {}

local function rebuildRayExcludes()
	table.clear(beamExcludeList)
	if shared and shared.blurRoot then table.insert(beamExcludeList, shared.blurRoot) end
	local pyroRt = workspace:FindFirstChild('BlurPyroRuntime')
	if pyroRt then table.insert(beamExcludeList, pyroRt) end

	for _, plr in ipairs(players:GetPlayers()) do
		if plr.Character then
			table.insert(beamExcludeList, plr.Character)
		end
	end
	beamRayParams.FilterDescendantsInstances = beamExcludeList
end

local function createGlareRig(hostPart, lensDiameter)
	if not hostPart or not hostPart:IsA('BasePart') then return nil end
	local baseSize = math.clamp(lensDiameter or math.max(hostPart.Size.X, hostPart.Size.Y, hostPart.Size.Z), 0.5, 3.5)

	local glareGui = Instance.new('BillboardGui')
	glareGui.Name = 'BlurGlare'
	glareGui.Size = UDim2.fromScale(0, 0)
	glareGui.LightInfluence = 0
	glareGui.Brightness = 2
	glareGui.AlwaysOnTop = false
	glareGui.MaxDistance = 600
	glareGui.Enabled = false
	glareGui.Parent = hostPart

	local core = Instance.new('ImageLabel')
	core.AnchorPoint = Vector2.new(0.5, 0.5)
	core.Position = UDim2.fromScale(0.5, 0.5)
	core.Size = UDim2.fromScale(0.55, 0.55)
	core.BackgroundTransparency = 1
	core.Image = GLARE_CORE_IMG
	core.ImageTransparency = 1
	core.ZIndex = 1
	core.Parent = glareGui

	local star = Instance.new('ImageLabel')
	star.AnchorPoint = Vector2.new(0.5, 0.5)
	star.Position = UDim2.fromScale(0.5, 0.5)
	star.Size = UDim2.fromScale(1, 1)
	star.BackgroundTransparency = 1
	star.Image = GLARE_STAR_IMG
	star.ImageTransparency = 1
	star.ZIndex = 2
	star.Parent = glareGui

	local lensGui = Instance.new('BillboardGui')
	lensGui.Name = 'BlurLensGlow'
	lensGui.Size = UDim2.fromScale(0, 0)
	lensGui.LightInfluence = 0
	lensGui.Brightness = 2.4
	lensGui.AlwaysOnTop = false
	lensGui.MaxDistance = 1000
	lensGui.Enabled = false
	lensGui.Parent = hostPart

	local glow = Instance.new('ImageLabel')
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromScale(0.5, 0.5)
	glow.Size = UDim2.fromScale(1, 1)
	glow.BackgroundTransparency = 1
	glow.Image = GLARE_CORE_IMG
	glow.ImageTransparency = 1
	glow.Parent = lensGui

	return {
		gui = glareGui,
		core = core,
		star = star,
		lens = lensGui,
		glow = glow,
		base = baseSize,
		shown = -1,
		lit = -1,
		lcolor = nil,
		color = nil,
	}
end

local function updateGlareRig(gRig, glareAmt, col, litLevel)
	if not gRig or not gRig.gui or not gRig.gui.Parent then return end
	litLevel = litLevel or 0
	if litLevel < 0.004 then
		if gRig.lit ~= 0 then
			gRig.lens.Enabled = false
			gRig.lit = 0
		end
	elseif math.abs(litLevel - gRig.lit) > 0.015 or gRig.lcolor ~= col then
		gRig.lit, gRig.lcolor = litLevel, col
		local sz = gRig.base * (0.55 + 1.05 * litLevel ^ 0.6)
		gRig.lens.Size = UDim2.fromScale(sz, sz)
		gRig.glow.ImageColor3 = Color3.new(1, 1, 1):Lerp(col, 0.55 - 0.3 * litLevel)
		gRig.glow.ImageTransparency = 1 - math.clamp(0.32 + 0.45 * litLevel, 0, 1)
		gRig.lens.Enabled = true
	end

	if glareAmt < 0.01 then
		if gRig.shown ~= 0 then
			gRig.gui.Enabled = false
			gRig.shown = 0
		end
		return
	end
	if math.abs(glareAmt - gRig.shown) < 0.02 and gRig.color == col then
		return
	end
	gRig.shown, gRig.color = glareAmt, col
	local gSz = gRig.base * (1.5 + 8.5 * glareAmt)
	gRig.gui.Size = UDim2.fromScale(gSz, gSz)
	gRig.core.ImageColor3 = Color3.new(1, 1, 1):Lerp(col, 0.25)
	gRig.core.ImageTransparency = 1 - math.clamp(glareAmt * 1.4, 0, 1)
	gRig.star.ImageColor3 = Color3.new(1, 1, 1):Lerp(col, 0.45)
	gRig.star.ImageTransparency = 1 - math.clamp(glareAmt, 0, 1)
	gRig.gui.Enabled = true
end

local function computeGlareAmount(dot, angleDeg, litLevel)
	if litLevel <= 0 or dot <= 0 then return 0 end
	local halfCos = math.cos(math.rad(math.min((angleDeg or 25) * 1.6 + 8, 150) / 2))
	return math.clamp((dot - halfCos) / math.max(1 - halfCos, 0.001), 0, 1) ^ 2 * litLevel
end

local function getPoolFolder()
	local f = workspace:FindFirstChild('BlurPools')
	if not f then
		f = Instance.new('Folder')
		f.Name = 'BlurPools'
		f.Archivable = false
		f.Parent = workspace
	end
	return f
end

local function createGroundPool(name)
	local plate = Instance.new('Part')
	plate.Name = 'Pool_' .. tostring(name)
	plate.Anchored = true
	plate.CanCollide = false
	plate.CanQuery = false
	plate.CanTouch = false
	plate.CastShadow = false
	plate.Transparency = 1
	plate.Size = Vector3.new(1, 1, 0.01)
	plate.Parent = getPoolFolder()

	local gui = Instance.new('SurfaceGui')
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(256, 256)
	gui.LightInfluence = 0
	gui.Brightness = 1.6
	gui.ClipsDescendants = false
	gui.Enabled = false
	gui.Parent = plate

	local function makeGlowImg(z)
		local im = Instance.new('ImageLabel')
		im.AnchorPoint = Vector2.new(0.5, 0.5)
		im.Position = UDim2.fromScale(0.5, 0.5)
		im.BackgroundTransparency = 1
		im.Image = GLARE_CORE_IMG
		im.ImageTransparency = 1
		im.ZIndex = z
		im.Parent = gui
		return im
	end

	local spill = makeGlowImg(1)
	local body = makeGlowImg(2)
	local hot = makeGlowImg(4)

	local goboHolder = Instance.new('Frame')
	goboHolder.Size = UDim2.fromScale(1, 1)
	goboHolder.BackgroundTransparency = 1
	goboHolder.ZIndex = 10
	goboHolder.Parent = gui

	local spots = {}
	for i = 1, 14 do
		local sp = Instance.new('ImageLabel')
		sp.AnchorPoint = Vector2.new(0.5, 0.5)
		sp.Position = UDim2.fromScale(0.5, 0.5)
		sp.BackgroundTransparency = 1
		sp.Image = GLARE_CORE_IMG
		sp.ImageTransparency = 1
		sp.Visible = false
		sp.ZIndex = 10
		sp.Parent = goboHolder
		spots[i] = sp
	end

	local decalImg = Instance.new('ImageLabel')
	decalImg.Name = 'GoboDecal'
	decalImg.AnchorPoint = Vector2.new(0.5, 0.5)
	decalImg.Position = UDim2.fromScale(0.5, 0.5)
	decalImg.Size = UDim2.fromScale(0.5, 0.5)
	decalImg.BackgroundTransparency = 1
	decalImg.ScaleType = Enum.ScaleType.Fit
	decalImg.Image = ''
	decalImg.ImageTransparency = 1
	decalImg.Visible = false
	decalImg.ZIndex = 11
	decalImg.Parent = goboHolder

	return {
		plate = plate,
		gui = gui,
		spill = spill,
		body = body,
		hot = hot,
		goboHolder = goboHolder,
		spots = spots,
		decalImg = decalImg,
		goboIdx = -1,
	}
end

local function updateGroundPool(pool, hit, dir, litLevel, angleDeg, col, goboIdx, spinDeg, irisFrac, decalId, customPts)
	if not pool or not pool.gui or not pool.gui.Parent then return end
	if not hit or litLevel <= 0.004 then
		if pool.gui.Enabled then pool.gui.Enabled = false end
		return
	end
	local norm = hit.Normal
	local dot = math.max(0.2, math.abs(dir:Dot(norm)))
	local tan = dir - norm * dir:Dot(norm)
	tan = tan.Magnitude > 0.01 and tan.Unit or (norm:Cross(math.abs(norm.Y) < 0.9 and Vector3.yAxis or Vector3.xAxis)).Unit
	local radius = math.max(0.6, hit.Distance * math.tan(math.rad(math.min(angleDeg or 25, 160) * 0.5)))
	local stretch = radius / dot
	local pad = 2.2
	pool.plate.Size = Vector3.new(math.clamp(2 * stretch * pad, 0.2, 600), math.clamp(2 * radius * pad, 0.2, 600), 0.01)
	pool.plate.CFrame = CFrame.fromMatrix(hit.Position + norm * 0.04, tan, norm:Cross(tan), norm)

	local alpha = math.clamp(litLevel * (38 / (38 + hit.Distance)) * math.max(dot, 0.25), 0, 0.88)
	local rings = getGoboRings(goboIdx)
	local hasDecal = (type(decalId) == 'string' and decalId ~= '')
	local hasCustomPts = (type(customPts) == 'table' and #customPts >= 2)
	local isGoboActive = hasDecal or hasCustomPts or (rings ~= nil)
	local iFrac = math.clamp(irisFrac or 1, 0.05, 1)

	local function applyCircle(im, relScale, a, c)
		local sc = relScale / pad
		im.Size = UDim2.fromScale(sc, sc)
		im.ImageColor3 = c
		im.ImageTransparency = 1 - math.clamp(a, 0, 1)
	end

	if isGoboActive then
		pool.spill.ImageTransparency = 1
		pool.body.ImageTransparency = 1
		pool.hot.ImageTransparency = 1
	else
		applyCircle(pool.spill, 1.85, alpha * 0.28, col)
		applyCircle(pool.body, 1.05, alpha * 0.68, col)
		applyCircle(pool.hot, 0.45, alpha * 0.42, Color3.new(1, 1, 1):Lerp(col, 0.55))
	end

	local function hideCustomDots()
		if pool.customDots then
			for _, d in ipairs(pool.customDots) do
				if d then d.Visible = false end
			end
		end
	end

	if hasDecal and pool.decalImg then
		hideCustomDots()
		for k = 1, #pool.spots do
			if pool.spots[k] then pool.spots[k].Visible = false end
		end
		pool.gui.LightInfluence = 0.72
		pool.gui.Brightness = 1.6
		pool.decalImg.Visible = true
		pool.decalImg.Image = decalId
		local dScale = (0.35 + 0.65 * iFrac) / pad * 1.9
		pool.decalImg.Size = UDim2.fromScale(dScale, dScale)
		pool.decalImg.ImageColor3 = col
		pool.decalImg.ImageTransparency = 1 - math.clamp(alpha * 1.25, 0, 0.95)
		pool.goboHolder.Rotation = spinDeg or 0
	elseif hasCustomPts then
		pool.gui.LightInfluence = 0.72
		pool.gui.Brightness = 1.6
		if pool.decalImg then pool.decalImg.Visible = false end
		for k = 1, #pool.spots do
			if pool.spots[k] then pool.spots[k].Visible = false end
		end
		pool.customDots = pool.customDots or {}
		local dotScale = (0.045 + 0.08 * iFrac) / pad
		local dotTrans = 1 - math.clamp(alpha * 1.4, 0, 0.94)
		local nPts = math.min(#customPts, 64)
		for idx = 1, nPts do
			local d = pool.customDots[idx]
			if not d then
				d = Instance.new('Frame')
				d.AnchorPoint = Vector2.new(0.5, 0.5)
				d.BorderSizePixel = 0
				d.ZIndex = 11
				d.Parent = pool.goboHolder
				local c = Instance.new('UICorner'); c.CornerRadius = UDim.new(1, 0); c.Parent = d
				pool.customDots[idx] = d
			end
			local pt = customPts[idx]
			local nx = (tonumber(pt[1]) or 0.5) - 0.5
			local ny = (tonumber(pt[2]) or 0.5) - 0.5
			d.Position = UDim2.fromScale(0.5 + (nx * 1.8) / pad, 0.5 + (ny * 1.8) / pad)
			d.Size = UDim2.fromScale(dotScale, dotScale)
			d.BackgroundColor3 = col
			d.BackgroundTransparency = dotTrans
			d.Visible = true
		end
		for idx = nPts + 1, #pool.customDots do
			if pool.customDots[idx] then pool.customDots[idx].Visible = false end
		end
		pool.goboHolder.Rotation = spinDeg or 0
	elseif rings then
		pool.gui.LightInfluence = 0.55
		pool.gui.Brightness = 1.4
		hideCustomDots()
		if pool.decalImg then pool.decalImg.Visible = false end
		local spAlpha = math.clamp(alpha * 1.4, 0, 0.92)
		local spotRel = 0.08 + 0.22 * iFrac
		local used = 0
		for _, ring in rings do
			for k = 1, ring[1] do
				used += 1
				local sp = pool.spots[used]
				if sp then
					local ang = (k / ring[1]) * math.pi * 2
					sp.Visible = true
					sp.Position = UDim2.fromScale(0.5 + (math.cos(ang) * ring[2]) / (2 * pad), 0.5 + (math.sin(ang) * ring[2]) / (2 * pad))
					applyCircle(sp, spotRel, spAlpha, col)
				end
			end
		end
		for k = used + 1, #pool.spots do
			if pool.spots[k] then pool.spots[k].Visible = false end
		end
		pool.goboHolder.Rotation = spinDeg or 0
	else
		pool.gui.LightInfluence = 0
		pool.gui.Brightness = 1
		hideCustomDots()
		if pool.decalImg then pool.decalImg.Visible = false end
		if pool.goboIdx ~= 0 then
			for k = 1, #pool.spots do
				if pool.spots[k] then pool.spots[k].Visible = false end
			end
		end
	end
	pool.goboIdx = goboIdx or 0
	pool.gui.Enabled = true
end

local function createRayPool(uid, idx)
	local plate = Instance.new('Part')
	plate.Name = `GoboSpot_{uid}_{idx}`
	plate.Anchored = true
	plate.CanCollide = false
	plate.CanQuery = false
	plate.CanTouch = false
	plate.CastShadow = false
	plate.Transparency = 1
	plate.Archivable = false
	plate.Size = Vector3.new(1, 1, 0.01)
	plate.Parent = getPoolFolder()

	local gui = Instance.new('SurfaceGui')
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(160, 160)
	gui.LightInfluence = 0
	gui.Brightness = 1.85
	gui.ClipsDescendants = false
	gui.Enabled = false
	gui.Parent = plate

	local function makeDot(z)
		local im = Instance.new('ImageLabel')
		im.AnchorPoint = Vector2.new(0.5, 0.5)
		im.Position = UDim2.fromScale(0.5, 0.5)
		im.BackgroundTransparency = 1
		im.Image = GLARE_CORE_IMG
		im.ImageTransparency = 1
		im.ZIndex = z
		im.Parent = gui
		return im
	end

	return {
		plate = plate,
		gui = gui,
		spill = makeDot(1),
		body = makeDot(2),
		hot = makeDot(4),
		idx = idx,
	}
end

local function updateRayPool(pool, hit, dir, litLevel, spotRadius, col)
	if not pool or not pool.gui or not pool.gui.Parent then return end
	if not hit or litLevel <= 0.003 then
		if pool.gui.Enabled then pool.gui.Enabled = false end
		return
	end
	local norm = hit.Normal
	local dot = math.max(0.2, math.abs(dir:Dot(norm)))
	local tan = dir - norm * dir:Dot(norm)
	tan = tan.Magnitude > 0.01 and tan.Unit or (norm:Cross(math.abs(norm.Y) < 0.9 and Vector3.yAxis or Vector3.xAxis)).Unit
	local radius = math.max(0.28, spotRadius or 0.8)
	local stretch = radius / dot
	local pad = 2.0
	local zBias = 0.044 + (pool.idx or 1) * 0.0018
	pool.plate.Size = Vector3.new(math.clamp(2 * stretch * pad, 0.2, 200), math.clamp(2 * radius * pad, 0.2, 200), 0.01)
	pool.plate.CFrame = CFrame.fromMatrix(hit.Position + norm * zBias, tan, norm:Cross(tan), norm)

	local alpha = math.clamp(litLevel * (42 / (42 + hit.Distance)) * math.max(dot, 0.25), 0, 0.92)
	local function setImg(im, relScale, a, c)
		local sc = relScale / pad
		im.Size = UDim2.fromScale(sc, sc)
		im.ImageColor3 = c
		im.ImageTransparency = 1 - math.clamp(a, 0, 1)
	end
	setImg(pool.spill, 1.65, alpha * 0.24, col)
	setImg(pool.body, 1.0, alpha * 0.78, col)
	setImg(pool.hot, 0.42, alpha * 0.55, Color3.new(1, 1, 1):Lerp(col, 0.5))
	pool.gui.Enabled = true
end

local function ensureGoboRayOptics(ry, uid, idx)
	if not ry.spotPart or not ry.spotPart.Parent then
		local sp = Instance.new('Part')
		sp.Name = `GoboSpotLight_{uid}_{idx}`
		sp.Size = Vector3.new(0.2, 0.2, 0.2)
		sp.Anchored = true
		sp.CanCollide = false
		sp.CanQuery = false
		sp.CanTouch = false
		sp.CastShadow = false
		sp.Transparency = 1
		sp.Archivable = false
		sp.Parent = getPoolFolder()

		local sl = Instance.new('SpotLight')
		sl.Name = 'RaySpotLight'
		sl.Face = Enum.NormalId.Front
		sl.Shadows = false
		sl.Angle = 14
		sl.Range = 60
		sl.Brightness = 0
		sl.Enabled = false
		sl.Parent = sp

		ry.spotPart = sp
		ry.spotLight = sl
	end
	if not ry.pool or not ry.pool.plate or not ry.pool.plate.Parent then
		ry.pool = createRayPool(uid, idx)
	end
end

local function disableGoboRay(ry)
	if ry.beam and ry.beam.Enabled then
		ry.beam.Enabled = false
	end
	if ry.spotLight and ry.spotLight.Enabled then
		ry.spotLight.Enabled = false
	end
	if ry.pool and ry.pool.gui and ry.pool.gui.Enabled then
		ry.pool.gui.Enabled = false
	end
end

local function tryBuildGSRuntimeRig(unit, model)
	if model:FindFirstChild('use') then return false end
	local lens = model:FindFirstChild('Viper_LensGlass', true)
		or model:FindFirstChild('Cover_Glass', true)
		or model:FindFirstChild('Diffuser_Panel', true)
	if not lens or not lens:IsA('BasePart') then return false end

	local emitter = model:FindFirstChild('Viper_Emitter', true) or model:FindFirstChild('Lenses', true) or lens
	if emitter and emitter:IsA('BasePart') then
		table.insert(unit.parts, emitter)
	end
	table.insert(unit.parts, lens)
	unit.partRef = lens

	local a0 = Instance.new('Attachment')
	a0.Name = 'GS_BeamStart'
	a0.Parent = lens

	local a1 = Instance.new('Attachment')
	a1.Name = 'GS_BeamEnd'
	a1.Position = Vector3.new(0, 0, -120)
	a1.Parent = lens

	local bm = Instance.new('Beam')
	bm.Name = 'GS_RuntimeBeam'
	bm.Attachment0 = a0
	bm.Attachment1 = a1
	bm.Texture = 'rbxassetid://11528791539'
	bm.TextureMode = Enum.TextureMode.Stretch
	bm.LightEmission = 1
	bm.LightInfluence = 0
	bm.FaceCamera = true
	bm.Segments = 14
	bm.Width0 = math.max(0.3, math.min(lens.Size.X, lens.Size.Y) * 0.85)
	bm.Width1 = 12
	bm.Brightness = 0.8
	bm.Transparency = NumberSequence.new(1, 1)
	bm.Parent = lens
	table.insert(unit.beams, bm)
	table.insert(unit.zoomBeams, bm)
	unit.beamRef = bm

	local sl = Instance.new('SpotLight')
	sl.Name = 'GS_RuntimeLight'
	sl.Face = Enum.NormalId.Front
	sl.Range = 60
	sl.Angle = 30
	sl.Brightness = 0
	sl.Enabled = false
	sl.Parent = lens
	table.insert(unit.lights, sl)
	table.insert(unit.zoomLights, sl)

	local panAxis = model:FindFirstChild('Viper_PanAxis', true)
	local tiltAxis = model:FindFirstChild('Viper_TiltAxis', true)
	local yokePart = model:FindFirstChild('Viper_Yoke', true)
	local headPart = model:FindFirstChild('Viper_Head', true)
	if panAxis and tiltAxis and panAxis:IsA('BasePart') and tiltAxis:IsA('BasePart') then
		local yokeNames = {Viper_Yoke = true, Viper_TiltAxis = true, Viper_PanelL = true, Viper_PanelR = true}
		local headNames = {Viper_Head = true, Viper_Hood = true, Viper_LensGlass = true, Viper_Emitter = true, Viper_Tail = true, Viper_Vents = true}
		local yokeList, headList = {}, {}
		local p0 = panAxis.CFrame
		local t0InP = p0:ToObjectSpace(tiltAxis.CFrame)
		for _, d in model:GetDescendants() do
			if d:IsA('BasePart') then
				if yokeNames[d.Name] then
					table.insert(yokeList, {part = d, offset = p0:ToObjectSpace(d.CFrame)})
				elseif headNames[d.Name] then
					table.insert(headList, {part = d, offset = tiltAxis.CFrame:ToObjectSpace(d.CFrame)})
				end
			end
		end
		unit.gsPivot = {
			p0 = p0,
			t0InP = t0InP,
			yoke = yokeList,
			head = headList,
			curPan = 0,
			curTilt = 0,
		}
	elseif tiltAxis and tiltAxis:IsA('BasePart') and headPart then
		local headList = {}
		local skip = {Base_FL=true, Base_FR=true, Base_RL=true, Base_RR=true, Base_Studs=true, Tower_L=true, Tower_R=true, Yoke=true}
		for _, d in model:GetDescendants() do
			if d:IsA('BasePart') and not skip[d.Name] then
				table.insert(headList, {part = d, offset = tiltAxis.CFrame:ToObjectSpace(d.CFrame)})
			end
		end
		unit.gsPivot = {
			t0 = tiltAxis.CFrame,
			head = headList,
			curTilt = 0,
		}
	end

	return true
end

local GS_SHAFT_TEX = 'rbxassetid://11528791539'
local GS_LAYER_X = {0.45, 0.72, 0.90, 0.98, 1.00}
local GS_LAYER_Q = {0.24, 0.24, 0.24, 0.20, 0.08}
local GS_LAYER_F = {0.18, 0.38, 0.60, 0.82, 1.08}
local GS_LAYER_E = {0.36, 0.28, 0.19, 0.12, 0.05}

local function gsLerp(a, b, t)
	return a + (b - a) * t
end

local function gsLayerSpec(idx, edge)
	return gsLerp(GS_LAYER_X[idx], GS_LAYER_F[idx], edge), gsLerp(GS_LAYER_Q[idx], GS_LAYER_E[idx], edge)
end

local function gsShaftCurve(shaft, len, throwDist, hasHit)
	local kps = {}
	local stops = {0, 0.04, 0.12, 0.3, 0.6, 1}
	for i, w in stops do
		local d = w * len
		local c = shaft / (1 + (d / math.max(0.1, throwDist)) ^ 1.25)
		if i == 1 then c *= 0.75 end
		if w == 1 and not hasHit then c = 0 end
		kps[i] = NumberSequenceKeypoint.new(w, 1 - math.clamp(c, 0, 0.92))
	end
	return NumberSequence.new(kps)
end

local function gsWhitenSeq(col, whiten)
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, col:Lerp(Color3.new(1, 1, 1), whiten)),
		ColorSequenceKeypoint.new(0.12, col:Lerp(Color3.new(1, 1, 1), whiten * 0.25)),
		ColorSequenceKeypoint.new(1, col),
	})
end

local function gsSolve(dimPct, angleDeg, irisPct, col, hazePct, gain)
	local f = math.clamp(irisPct or 100, 5, 100) / 100
	local effAngle = math.clamp((angleDeg or 25) * gsLerp(0.22, 1, f), 2, 120)
	local T = (math.clamp(dimPct or 0, 0, 100) / 100) ^ 1.6
	local h = math.clamp((20 / effAngle) ^ 0.8, 0.3, 2.6) * gsLerp(0.55, 1, f)
	local luma = 0.3 * col.R + 0.59 * col.G + 0.11 * col.B
	local bright = 1 / (math.clamp(luma, 0.2, 1) ^ 0.5)
	return {
		level = T,
		angle = effAngle,
		edge = 0.12,
		shaft = T * h * ((hazePct or 60) / 100) * (gain or 1.15),
		pool = math.clamp(T * (h ^ 0.7), 0, 1),
		brightness = bright,
		whiten = 0.3 * T,
		throw = 34 * ((20 / effAngle) ^ 0.5),
	}
end

local function gsViewFade(dot)
	local a = math.abs(dot or 0)
	local q = math.clamp((a - 0.94) / 0.055, 0, 1)
	return 1 - ((q * q) * (3 - 2 * q)) * 0.8
end

local function makeGSBeamInst(parentPart, a0, a1, name)
	local bm = Instance.new('Beam')
	bm.Name = name
	bm.Attachment0 = a0
	bm.Attachment1 = a1
	bm.FaceCamera = true
	bm.LightEmission = 1
	bm.LightInfluence = 0
	bm.Segments = 14
	bm.Texture = GS_SHAFT_TEX
	bm.TextureLength = 1
	bm.TextureMode = Enum.TextureMode.Stretch
	bm.TextureSpeed = 0
	bm.Enabled = false
	bm.Parent = parentPart
	return bm
end

local function buildGSBeamAndGoboSystem(unit)
	if unit.module ~= 'main' then return end
	if unit.fixture == 'laser' or unit.fixture == 'follow spotlight' or unit.fixture == 'display' or unit.fixture == 'hoist' then
		return
	end

	local refBeam = unit.beamRef or resolvePath(unit.model, 'use/lamps/beam/beam') or resolvePath(unit.model, 'use/lamp/beam')
	if not refBeam or not refBeam:IsA('Beam') or not refBeam.Attachment0 or not refBeam.Attachment1 then
		return
	end
	local host = refBeam.Attachment0.Parent
	if not host or not host:IsA('BasePart') then return end

	local bLamp = resolvePath(unit.model, 'use/lamps/beam')
	local gLamp = resolvePath(unit.model, 'use/lamps/gobo')
	if bLamp and bLamp:IsA('BasePart') and not table.find(unit.parts, bLamp) then table.insert(unit.parts, bLamp) end
	if gLamp and gLamp:IsA('BasePart') then
		if not table.find(unit.parts, gLamp) then table.insert(unit.parts, gLamp) end
		local gl = gLamp:FindFirstChild('light')
		if gl and gl:IsA('Light') and not table.find(unit.lights, gl) then table.insert(unit.lights, gl) end
	end
	if bLamp then
		local bl = bLamp:FindFirstChild('light')
		if bl and bl:IsA('Light') and not table.find(unit.lights, bl) then table.insert(unit.lights, bl) end
	end

	local p0Local = refBeam.Attachment0.Position
	local p1World = refBeam.Attachment1.WorldPosition
	local p0World = refBeam.Attachment0.WorldPosition
	local localDir = host.CFrame:VectorToObjectSpace(p1World - p0World)
	local maxLen = math.clamp(localDir.Magnitude, 30, 220)
	local fwd = (maxLen > 0.01) and localDir.Unit or Vector3.new(0, 1, 0)
	local refUp = (math.abs(fwd.Y) < 0.9) and Vector3.new(0, 1, 0) or Vector3.new(0, 0, 1)
	local right = fwd:Cross(refUp).Unit
	local up = right:Cross(fwd).Unit

	for _, oldBm in unit.beams do
		oldBm.Enabled = false
	end
	table.clear(unit.beams)
	table.clear(unit.zoomBeams)
	if gLamp and gLamp:FindFirstChild('beams') then
		for _, ch in gLamp.beams:GetChildren() do
			if ch:IsA('Beam') then ch.Enabled = false end
		end
	end

	local function toLocal(x, y, z)
		return p0Local + right * x + up * y + fwd * z
	end

	local coneStart = Instance.new('Attachment')
	coneStart.Name = 'GS_ConeStart'
	coneStart.Position = toLocal(0, 0, 0.05)
	coneStart.Parent = host

	local coneStop = Instance.new('Attachment')
	coneStop.Name = 'GS_ConeStop'
	coneStop.Position = toLocal(0, 0, maxLen)
	coneStop.Parent = host

	local cone = {}
	for i = 1, 5 do
		cone[i] = makeGSBeamInst(host, coneStart, coneStop, 'GS_Cone_' .. i)
	end

	local rays = {}
	for i = 1, MAX_GOBO_RAYS do
		local rs = Instance.new('Attachment')
		rs.Name = 'GS_RayStart_' .. i
		rs.Position = toLocal(0, 0, 0.05)
		rs.Parent = host

		local re = Instance.new('Attachment')
		re.Name = 'GS_RayEnd_' .. i
		re.Position = toLocal(0, 0, maxLen)
		re.Parent = host

		rays[i] = {
			start = rs,
			stop = re,
			beam = makeGSBeamInst(host, rs, re, 'GS_Ray_' .. i),
		}
	end

	local lensDiam = math.clamp(math.max(host.Size.X, host.Size.Y, host.Size.Z) * 0.65, 0.35, 2.2)
	local baseLightBright = (unit.modDef and unit.modDef.attributes and unit.modDef.attributes.dim and unit.modDef.attributes.dim.brightness) or 2.2
	unit.gsOptics = {
		uid = unit.uid,
		lightBright = baseLightBright,
		wasGobo = false,
		host = host,
		p0Local = p0Local,
		right = right,
		up = up,
		fwd = fwd,
		maxLen = maxLen,
		lensDiameter = lensDiam,
		coneStart = coneStart,
		coneStop = coneStop,
		cone = cone,
		rays = rays,
		spin = 0,
		still = 1,
		rayTimer = math.random() * 0.15,
		hit = nil,
		customTex = nil,
		lastKey = nil,
	}
end

local function buildUnit(fixtureName, modName, modDef, model, rootInst, indexNum)
	local uid = `{fixtureName}:{modName}:{indexNum}`
	local stableFid = (model and model:GetAttribute('BlurFixtureId')) or nil
	local unit = {
		uid = uid,
		fixtureId = stableFid,
		fixture = fixtureName,
		module = modName,
		modDef = modDef,
		model = model,
		root = rootInst,
		index = indexNum,
		parts = {},
		lights = {},
		beams = {},
		images = {},
		zoomLights = {},
		zoomBeams = {},
		motors = {},
		motorAngle = {},
		homePivot = model:IsA('Model') and model:GetPivot() or CFrame.new(getInstWorldPos(model)),
		partRef = nil,
		beamRef = nil,
		base = table.clone(defaultAttrValues),
		progOverride = {},
		fxAbs = {},
		fxRel = {},
		stepVal = {},
		pbVal = {},
		followOverride = {},
		parked = {},
		followParked = {},
		stompAttr = {},
		highlightOn = false,
		cachedColor = Color3.new(1, 1, 1),
	}

	if unit.fixtureId then
		unitByFixtureId[unit.fixtureId] = unit
	end

	for attrName, aDef in (modDef.attributes or {}) do
		if type(aDef.default) == 'number' then
			unit.base[attrName] = aDef.default
		end
	end

	local aDim = modDef.attributes.dim
	if aDim and aDim.paths then
		for _, p in collectPaths(rootInst, aDim.paths.part) do
			if p:IsA('BasePart') then
				if p:IsA('PartOperation') then
					pcall(function() p.UsePartColor = true end)
				end
				table.insert(unit.parts, p)
				if not unit.partRef then unit.partRef = p end
			end
		end
		for _, lt in collectPaths(rootInst, aDim.paths.light) do
			if lt:IsA('Light') then
				table.insert(unit.lights, lt)
			end
		end
		for _, bm in collectPaths(rootInst, aDim.paths.beam) do
			if bm:IsA('Beam') then
				table.insert(unit.beams, bm)
				if not unit.beamRef then unit.beamRef = bm end
			end
		end
		for _, img in collectPaths(rootInst, aDim.paths.image) do
			if img:IsA('ImageLabel') or img:IsA('ImageButton') then
				table.insert(unit.images, img)
			end
		end
		if not unit.partRef and rootInst:IsA('BasePart') then
			unit.partRef = rootInst
		end
	end

	local aZoom = modDef.attributes.zoom
	if aZoom and aZoom.paths then
		for _, lt in collectPaths(rootInst, aZoom.paths.light) do
			if lt:IsA('Light') then table.insert(unit.zoomLights, lt) end
		end
		for _, bm in collectPaths(rootInst, aZoom.paths.beam) do
			if bm:IsA('Beam') then table.insert(unit.zoomBeams, bm) end
		end
	end

	for _, axis in {'pan', 'tilt', 'spin'} do
		local aDef = modDef.attributes[axis]
		if aDef and aDef.paths and aDef.paths.motor then
			for _, m in collectPaths(rootInst, aDef.paths.motor) do
				if m:IsA('Motor6D') then
					unit.motors[axis] = m
					unit.motorAngle[axis] = m.DesiredAngle
					if not unit.partRef and m.Part1 then
						unit.partRef = m.Part1
					end
					break
				end
			end
		end
	end

	if not unit.partRef and not unit.beamRef then
		if rootInst:IsA('BasePart') then
			unit.partRef = rootInst
		else
			local primary = model:IsA('Model') and (model.PrimaryPart or model:FindFirstChildWhichIsA('BasePart', true))
			unit.partRef = primary
		end
	end

	if modDef.attributes.height and modDef.attributes.height.kind == 'hoistOffset' and model and model:IsA('Model') then
		local mainPart = model:FindFirstChild('Main')
		local bottom = mainPart and mainPart:FindFirstChild('bottom')
		local hook = mainPart and mainPart:FindFirstChild('Hook')
		local hookMesh = hook and hook:FindFirstChild('Hook1')
		local rope = mainPart and mainPart:FindFirstChildOfClass('RopeConstraint')
		if bottom and hookMesh then
			local hId = model:GetAttribute('HoistID')
			if type(hId) ~= 'string' or #hId == 0 then
				hId = `hoist_{model.Name}`
			end
			local curOffset = 0
			local maxOff = math.max(1, tonumber(model:GetAttribute('MaxOffset')) or 50)
			for _, hInfo in (shared.hoists or {}) do
				if hInfo.id == hId then
					curOffset = tonumber(hInfo.offset) or 0
					maxOff = math.max(1, tonumber(hInfo.maxOffset) or maxOff)
					break
				end
			end
			local corrVec = Vector3.new(0, curOffset, 0)
			local attrDefBottom = model:GetAttribute('DefaultBottomCF')
			local attrDefHook = model:GetAttribute('DefaultHookCF')
			unit.hoistId = hId
			unit.hoistPairId = model:GetAttribute('PairHoistID')
			unit.isTrussPrimary = model:GetAttribute('IsTrussPrimary') == true
			unit.hoistBottom = bottom
			unit.hoistHookMesh = hookMesh
			unit.hoistRope = rope
			unit.hoistDefaultBottomCFrame = typeof(attrDefBottom) == 'CFrame' and attrDefBottom or (bottom.CFrame + corrVec)
			unit.hoistDefaultHookCFrame = typeof(attrDefHook) == 'CFrame' and attrDefHook or (hookMesh.CFrame + corrVec)
			unit.hoistMaxOffset = maxOff
			unit.base.height = math.clamp(curOffset, 0, maxOff)
			unit._skipNextHoistSync = true
			hoistUnitsById[hId] = unit
			hoistLastSent[hId] = unit.base.height
			if not unit.partRef then unit.partRef = bottom end
		end
	end

	if #unit.parts == 0 and #unit.lights == 0 and #unit.beams == 0 and #unit.images == 0 and model:IsA('Model') then
		tryBuildGSRuntimeRig(unit, model)
	end

	if unit.motors.pan or unit.motors.tilt then
		unit.headBeamDir = detectHeadBeamDir(unit)
	end

	buildGSBeamAndGoboSystem(unit)

	unit.beamDefaults = {}
	unit.goboBeams = {}
	unit.goboSpin = 0
	if unit.gsOptics and unit.partRef then
		unit.glareObj = createGlareRig(unit.gsOptics.host or unit.partRef, unit.gsOptics.lensDiameter)
		unit.poolObj = createGroundPool(unit.uid)
	elseif unit.fixture ~= 'laser' and unit.fixture ~= 'follow spotlight' and unit.fixture ~= 'display' and unit.fixture ~= 'hoist' then
		local function regBeam(bm)
			if bm and bm:IsA('Beam') and bm.Attachment0 and bm.Attachment1 then
				unit.beamDefaults[bm] = bm.Attachment1.Position
			end
		end
		for _, bm in unit.beams do regBeam(bm) end
		for _, bm in unit.zoomBeams do regBeam(bm) end
		if #unit.beams > 0 and unit.partRef then
			unit.glareObj = createGlareRig(unit.partRef)
			unit.poolObj = createGroundPool(unit.uid)
		end
	end

	if unit.fixture == 'laser' and unit.model then
		local p2 = resolvePath(unit.model, 'use/pixels/2')
		if p2 then
			local c = 0
			for _, ch in ipairs(p2:GetChildren()) do
				if ch:IsA('Beam') then c += 1 end
			end
			unit.laserTotalBeams = math.max(12, c)
		end
	end

	unitById[uid] = unit
	if unit.fixture == 'laser' then
		if unit.module == 'main' and (tonumber(unit.base.spin) or 0) == 0 then
			unit.base.spin = -90
		end
		applyMotors(unit, nil)
	end
	applyOptics(unit)
	applyLightingAndColor(unit)
	return unit
end

local function autoDetectFixtureDef(folderName, typeFolder, catName)
	local sample = nil
	for _, ch in typeFolder:GetChildren() do
		if ch:IsA('Model') or ch:IsA('Folder') then
			sample = ch
			if tonumber(ch.Name) then break end
		end
	end
	if not sample then return nil end

	if catName == 'hoist' and registry['hoist'] then
		local def = common.deepCopy(registry['hoist'])
		def.path = folderName
		def.category = 'hoist'
		return def
	end
	if catName == 'pyro' and registry['pyro'] then
		local def = common.deepCopy(registry['pyro'])
		def.path = folderName
		def.category = 'pyro'
		return def
	end
	if catName == 'fireworks' and registry['fireworks'] then
		local def = common.deepCopy(registry['fireworks'])
		def.path = folderName
		def.category = 'fireworks'
		return def
	end

	local useFolder = sample:FindFirstChild('use')
	if not useFolder then

		if sample:FindFirstChildWhichIsA('Light', true) or sample:FindFirstChildWhichIsA('Beam', true) then
			local baseTpl = registry['par'] and common.deepCopy(registry['par']) or nil
			if baseTpl then
				baseTpl.path = folderName
				return baseTpl
			end
		end
		return nil
	end

	local motors = useFolder:FindFirstChild('motors')
	local hasPan = useFolder:FindFirstChild('pan') ~= nil or (motors and motors:FindFirstChild('pan') ~= nil)
	local hasTilt = useFolder:FindFirstChild('tilt') ~= nil or (motors and motors:FindFirstChild('tilt') ~= nil)
	local lamps = useFolder:FindFirstChild('lamps')
	local lamp = useFolder:FindFirstChild('lamp')
	local pixels = useFolder:FindFirstChild('pixels')

	local templateName = nil
	if lamps and (lamps:FindFirstChild('beam') or lamps:FindFirstChild('gobo')) then
		templateName = 'profile'
	elseif pixels then
		local p1 = pixels:FindFirstChild('1')
		local p2 = pixels:FindFirstChild('2')
		local p3 = pixels:FindFirstChild('3')
		local hasDirectBeamPx = (p2 and p2:FindFirstChildWhichIsA('Beam') ~= nil)
			or (p3 and p3:FindFirstChildWhichIsA('Beam') ~= nil)
		local hasChildBeam = not hasDirectBeamPx and ((p2 and p2:FindFirstChildWhichIsA('Beam', true) ~= nil)
			or (p3 and p3:FindFirstChildWhichIsA('Beam', true) ~= nil))
		if hasDirectBeamPx and registry['laser'] then
			templateName = 'laser'
		elseif p2 and p3 and registry['jdc1'] then
			templateName = 'jdc1'
		elseif hasChildBeam and (hasPan or hasTilt) and registry['magic blade'] then
			templateName = 'magic blade'
		elseif (hasPan and hasTilt) and registry['magic panel'] then
			templateName = 'magic panel'
		elseif hasTilt and registry['tilt pixel'] then
			templateName = 'tilt pixel'
		elseif registry['line'] then
			templateName = 'line'
		end
	elseif useFolder:FindFirstChild('screen') or useFolder:FindFirstChild('display') then
		templateName = 'display'
	elseif lamp then
		templateName = (hasPan or hasTilt) and 'wash' or 'par'
	elseif hasPan or hasTilt then
		templateName = 'wash'
	end

	local baseTpl = templateName and registry[templateName]
	if not baseTpl then return nil end

	local def = common.deepCopy(baseTpl)
	def.path = folderName
	def.category = catName or 'main'

	if pixels and def.modules and def.modules.cell then
		local cellPath = 'use/pixels/1'
		if pixels:FindFirstChild('2') then
			cellPath = 'use/pixels/2'
		elseif pixels:FindFirstChild('1') then
			cellPath = 'use/pixels/1'
		elseif pixels:FindFirstChild('3') then
			cellPath = 'use/pixels/3'
		else
			cellPath = 'use/pixels'
		end
		def.modules.cell.path = cellPath
	end
	if useFolder:FindFirstChild('display') and not useFolder:FindFirstChild('screen') and def.modules and def.modules.main then
		local attrs = def.modules.main.attributes
		if attrs and attrs.dim and attrs.dim.paths and attrs.dim.paths.part then
			attrs.dim.paths.part = {'use/display', 'use/screen'}
		end
	end

	return def
end

function engine.init(sharedMod, commonMod)
	shared = sharedMod
	common = commonMod

	local builtIn = require(shared.blurRoot.Core.FixtureSpecs)
	local custom = {}
	local customMod = shared.kitFolder.Config:FindFirstChild('CustomFixtures')
	if customMod and customMod:IsA('ModuleScript') then
		local ok, res = pcall(require, customMod)
		if ok and type(res) == 'table' then
			custom = res
		end
	end

	for _, def in builtIn do
		registry[def.path] = def
		table.insert(catalogOrder, def.path)
	end
	for _, def in custom do
		if def.path then
			if not registry[def.path] then
				table.insert(catalogOrder, def.path)
			end
			registry[def.path] = def
		end
	end

	local fixturesRoot = shared.kitFolder:FindFirstChild('Rig')
	local scannedTypeFolders = {}
	local lowerRegistry = {}
	for k in registry do
		lowerRegistry[k:lower()] = true
	end

	local function isSubGroupFolder(inst)
		if not inst:IsA('Folder') then return false end
		if inst:FindFirstChild('use') or inst:FindFirstChild('emitter') or inst:FindFirstChild('source') then return false end
		return true
	end

	subFolderGroups = {}
	local function scanTypeFolder(fName, def, typeFolder, catName, groupTag)
		local models = {}
		local subFolders = {}
		if typeFolder then
			scannedTypeFolders[typeFolder] = true
			fixtureFolders[fName] = typeFolder
			shared._fixtureCategories = shared._fixtureCategories or {}
			shared._fixtureCategories[fName] = catName or 'main'
			shared._fixtureCategories[fName:lower()] = catName or 'main'

			local function pushChildren(parentFolder, gTag)
				local children = parentFolder:GetChildren()
				table.sort(children, function(a, b)
					local na, nb = tonumber(a.Name), tonumber(b.Name)
					if na and nb then return na < nb end
					return a.Name < b.Name
				end)
				for _, child in children do
					if (catName == 'pyro' or catName == 'fireworks') and isSubGroupFolder(child) then
						table.insert(subFolders, child)
						pushChildren(child, child.Name)
					else
						local n = tonumber(child.Name)
						local gKey = gTag and (gTag .. '/' .. child.Name) or nil
						if n then
							table.insert(models, {num = n, model = child, groupTag = gTag, groupKey = gKey})
						elseif (catName == 'hoist' or catName == 'pyro' or catName == 'fireworks') and (child:IsA('Model') or child:IsA('BasePart')) then
							table.insert(models, {num = #models + 1, model = child, groupTag = gTag, groupKey = gKey})
						elseif child:IsA('Model') and child:FindFirstChild('use') then
							table.insert(models, {num = #models + 1, model = child, groupTag = gTag, groupKey = gKey})
						end
					end
				end
			end
			pushChildren(typeFolder, groupTag)
		end

		if #models > 0 then
			if fName == 'laser' then
				for _, entry in models do
					local useF = entry.model and entry.model:FindFirstChild('use')
					local pxF = useF and useF:FindFirstChild('pixels')
					local p3 = pxF and pxF:FindFirstChild('3')
					if p3 then p3:Destroy() end
					local p2 = pxF and pxF:FindFirstChild('2')
					local tplBm = p2 and (p2:FindFirstChild('1') or p2:FindFirstChildWhichIsA('Beam'))
					if p2 and tplBm and tplBm:IsA('Beam') and tplBm.Attachment0 and tplBm.Attachment1 then
						local a0 = tplBm.Attachment0
						local attHost = tplBm.Attachment1.Parent
						if attHost then
							for bi = 1, 32 do
								local bName = tostring(bi)
								local endName = 'end ' .. bName
								local endAtt = attHost:FindFirstChild(endName)
								if not endAtt then
									endAtt = Instance.new('Attachment')
									endAtt.Name = endName
									endAtt.Position = Vector3.zero
									endAtt.Parent = attHost
								end
								local bm = p2:FindFirstChild(bName)
								if not bm then
									bm = tplBm:Clone()
									bm.Name = bName
									bm.Attachment0 = a0
									bm.Attachment1 = endAtt
									bm.Parent = p2
								end
								if bm:GetAttribute('BlurTexId') == nil then
									bm.Texture = ''
									bm.TextureMode = Enum.TextureMode.Stretch
									bm.TextureLength = 1
									bm.TextureSpeed = 0
								end
								bm.CurveSize0 = 0
								bm.CurveSize1 = 0
								bm.Segments = 1
								bm.Width0 = 0.04
								bm.Width1 = 0.35
								bm.LightEmission = 1
								bm.LightInfluence = 0
							end
						end
					end
				end
			end
			table.sort(models, function(a, b)
				if fName == 'laser' and a.num ~= b.num then
					return a.num < b.num
				end
				local ax = a.posX or getInstWorldPos(a.model).X
				local bx = b.posX or getInstWorldPos(b.model).X
				if a.num ~= b.num and math.abs(ax - bx) <= 0.25 then
					return a.num < b.num
				end
				if math.abs(ax - bx) > 0.25 then
					return ax < bx
				end
				return a.model.Name < b.model.Name
			end)

			units[fName] = {}
			unitByModel[fName] = unitByModel[fName] or {}
			for modName, modDef in def.modules do
				local list = {}
				local idxCounter = 0
				if modDef.count == 'parts' then
					for _, entry in models do
						local container = resolvePath(entry.model, modDef.path)
						if container then
							local subParts = {}
							for _, ch in container:GetChildren() do
								table.insert(subParts, {num = tonumber(ch.Name) or 0, inst = ch})
							end
							table.sort(subParts, function(a, b) return a.num < b.num end)
							for _, sp in subParts do
								idxCounter += 1
								table.insert(list, buildUnit(fName, modName, modDef, entry.model, sp.inst, idxCounter))
							end
						end
					end
				else
					for _, entry in models do
						idxCounter += 1
						local built = buildUnit(fName, modName, modDef, entry.model, entry.model, idxCounter)
						if entry.groupTag then
							built.pyroGroup = entry.groupTag
							built.groupKey = entry.groupKey
						end
						table.insert(list, built)
						if modName == 'main' then
							unitByModel[fName][entry.model] = built
						end
					end
				end
				units[fName][modName] = list
			end
			if (catName == 'pyro' or catName == 'fireworks') and not groupTag and #subFolders > 0 then
				for _, subF in ipairs(subFolders) do
					local gName = subF.Name
					if not registry[gName] then
						local gDef = common.deepCopy(def)
						gDef.path = gName
						gDef.category = catName
						registry[gName] = gDef
						lowerRegistry[gName:lower()] = true
						table.insert(catalogOrder, gName)
					end
					if catName == 'pyro' then
						table.insert(subFolderGroups, gName)
					end
					scanTypeFolder(gName, registry[gName], subF, catName, gName)
				end
			end
		end
	end

	for _, fName in catalogOrder do
		local def = registry[fName]
		local catName = def.category or 'main'
		local catFolder = fixturesRoot and fixturesRoot:FindFirstChild(catName) or nil
		local typeFolder = catFolder and catFolder:FindFirstChild(fName) or nil
		if not typeFolder and catFolder then
			for _, ch in catFolder:GetChildren() do
				if ch:IsA('Folder') and ch.Name:lower() == fName:lower() then
					typeFolder = ch
					break
				end
			end
		end
		if not typeFolder and (catName == 'hoist' or catName == 'pyro' or catName == 'fireworks' or catName == 'drones' or catName == 'speakers') and fixturesRoot then
			if catFolder then
				local sub = catFolder:FindFirstChild(fName) or catFolder:FindFirstChild(fName .. 's')
				typeFolder = sub or catFolder
			else
				local mainF = fixturesRoot:FindFirstChild('main')
				if mainF then
					typeFolder = mainF:FindFirstChild(fName)
				end
			end
		end
		scanTypeFolder(fName, def, typeFolder, catName)
	end

	for _, catName in {'main', 'hoist'} do
		local catFolder = fixturesRoot and fixturesRoot:FindFirstChild(catName) or nil
		if catFolder then
			for _, sub in catFolder:GetChildren() do
				if sub:IsA('Folder') and not scannedTypeFolders[sub] and not lowerRegistry[sub.Name:lower()] then
					local detected = autoDetectFixtureDef(sub.Name, sub, catName)
					if detected then
						registry[sub.Name] = detected
						lowerRegistry[sub.Name:lower()] = true
						table.insert(catalogOrder, sub.Name)
						scanTypeFolder(sub.Name, detected, sub, catName)
					end
				end
			end
		end
	end

	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
	local unitWorldPos = {}
	for _, u in unitById do
		local p = nil
		if u.homePivot then
			p = u.homePivot.Position
		elseif u.model then
			local okP, cf = pcall(function() return u.model:GetPivot() end)
			if okP and cf then p = cf.Position end
		end
		if p then
			unitWorldPos[u] = p
			if p.X < minX then minX = p.X end
			if p.Y < minY then minY = p.Y end
			if p.Z < minZ then minZ = p.Z end
			if p.X > maxX then maxX = p.X end
			if p.Y > maxY then maxY = p.Y end
			if p.Z > maxZ then maxZ = p.Z end
		end
	end
	local spanX = maxX - minX
	local spanY = maxY - minY
	local spanZ = maxZ - minZ
	for _, u in unitById do
		local p = unitWorldPos[u]
		if p then
			u.gridPos = {
				x = (spanX > 0.05) and math.clamp((p.X - minX) / spanX, 0, 1) or 0.5,
				y = (spanY > 0.05) and math.clamp((p.Y - minY) / spanY, 0, 1) or 0.5,
				z = (spanZ > 0.05) and math.clamp((p.Z - minZ) / spanZ, 0, 1) or 0.5,
			}
		else
			u.gridPos = {x = 0.5, y = 0.5, z = 0.5}
		end
	end

	local pendingRefreshAll = false
	engine._requestRefreshAll = function()
		pendingRefreshAll = true
	end

	shared.on('faderChanged', function()
		pendingRefreshAll = true
	end)
	shared.on('playbackChanged', function()
		engine.recomputePlaybacks(true)
	end)
	shared.on('addonsChanged', function()
		pendingRefreshAll = true
	end)

	rebuildRayExcludes()
	local function hookPlayerForRayExclude(plr)
		plr.CharacterAdded:Connect(function()
			task.defer(rebuildRayExcludes)
		end)
		plr.CharacterRemoving:Connect(function()
			task.defer(rebuildRayExcludes)
		end)
	end
	for _, plr in ipairs(players:GetPlayers()) do
		hookPlayerForRayExclude(plr)
	end
	players.PlayerAdded:Connect(hookPlayerForRayExclude)
	local opticsCheckTimer = 0

	runService.RenderStepped:Connect(function(dt)
		if pendingRefreshAll then
			pendingRefreshAll = false
			engine.refreshAll()
		end
		opticsCheckTimer += dt
		local doShadowAndRay = opticsCheckTimer >= 0.05
		if doShadowAndRay then
			opticsCheckTimer = 0
		end
		local cam = workspace.CurrentCamera
		local camPos = cam and cam.CFrame.Position or nil
		local shadowCandidates = doShadowAndRay and camPos and {} or nil

		for u, tw in table.clone(activePosTweens) do
			tw.elapsed += dt
			local alpha = math.clamp(tw.elapsed / math.max(tw.duration, 0.01), 0, 1)
			local smooth = (1 - math.cos(alpha * math.pi)) * 0.5
			local tweenHadHeight = tw.target.height ~= nil
			for axis, targetVal in tw.target do
				local startVal = tw.start[axis] or targetVal
				local lo, hi = resolveAttrRange(u, axis)
				u.base[axis] = math.clamp(startVal + (targetVal - startVal) * smooth, lo, hi)
			end
			if tweenHadHeight then
				engine.refreshUnit(u)
			end
			if alpha >= 1 then
				u.posTweenActive = nil
				activePosTweens[u] = nil
				if tweenHadHeight and engine.flushHoistOffsets then
					engine.flushHoistOffsets(true)
				end
			end
		end

		if not shared.blindMode then
			for u, attrMap in table.clone(activeAttrTweens) do
				local anyLeft = false
				local touchedColor = false
				for attr, tw in table.clone(attrMap) do
					tw.elapsed += dt
					if tw.elapsed < 0 then
						anyLeft = true
						continue
					end
					local alpha = math.clamp(tw.elapsed / math.max(tw.duration, 0.001), 0, 1)
					local smooth = (1 - math.cos(alpha * math.pi)) * 0.5
					local lo, hi = resolveAttrRange(u, attr)
					u.base[attr] = math.clamp(tw.from + (tw.to - tw.from) * smooth, lo, hi)
					if attr == 'red' or attr == 'green' or attr == 'blue' then touchedColor = true end
					if alpha >= 1 then
						attrMap[attr] = nil
					else
						anyLeft = true
					end
				end
				if touchedColor then
					local c = Color3.new((u.base.red or 100) / 100, (u.base.green or 100) / 100, (u.base.blue or 100) / 100)
					local h, s = c:ToHSV()
					u.base.hue = h * 100
					u.base.saturation = s * 100
				end
				engine.refreshUnit(u)
				if not anyLeft then
					activeAttrTweens[u] = nil
				end
			end
		end

		if shared.playbackFadeState and next(shared.playbackFadeState) ~= nil then
			local anyPbChanged = false
			for pbKey, fs in table.clone(shared.playbackFadeState) do
				fs.elapsed = (fs.elapsed or 0) + dt
				local dur = math.max(fs.dur or 0, 0.001)
				local alpha = math.clamp(fs.elapsed / dur, 0, 1)
				local smooth = (1 - math.cos(alpha * math.pi)) * 0.5
				fs.cur = fs.from + (fs.target - fs.from) * smooth
				anyPbChanged = true
				if alpha >= 1 then
					fs.cur = fs.target
					if fs.target <= 0.0001 then
						shared.playbackFadeState[pbKey] = nil
					else
						fs.done = true
					end
				end
			end
			if anyPbChanged then
				engine.recomputePlaybacks(false)

				for pbKey, fs in table.clone(shared.playbackFadeState) do
					if fs.done then shared.playbackFadeState[pbKey] = nil end
				end
			end
		end

		if shared.audioLevels and shared.showfile then
			local nowT = os.clock()
			shared.iterAllWindows(function(win)
				if (win.kind == 'playback' or win.kind == 'fader') and win.slots then
					for sk, slot in win.slots do
						if (win.kind == 'playback' or slot.master == 'playback') and type(slot.cues) == 'table' and #slot.cues > 0 then
							local pbKey = `{win.id}:{sk}`
							local raw = shared.faderValues[pbKey]
							if raw == nil then raw = tonumber(slot.value) or 0 end
							if raw > 0.5 then
								local curIdx = math.clamp(tonumber(slot.activeCue) or 1, 1, #slot.cues)
								local cue = slot.cues[curIdx]
								if cue and cue.trigType == 'sound' then
									local band = tostring(cue.soundBand or 'sub')
									local thresh = tonumber(cue.soundThresh) or 0.55
									local cd = math.max(0.15, tonumber(cue.soundCooldown) or 0.35)
									local lv = tonumber(shared.audioLevels[band]) or 0
									local lastAt = (shared.cueSoundLastAt and shared.cueSoundLastAt[pbKey]) or 0
									if lv >= thresh and (nowT - lastAt) >= cd then
										shared.cueSoundLastAt = shared.cueSoundLastAt or {}
										shared.cueSoundLastAt[pbKey] = nowT
										engine.cueStackGo(win, sk, 1, nil)
									end
								end
							end
						end
					end
				end
			end)
		end

		for _, u in unitById do
			if next(u.followOverride) ~= nil then
				table.clear(u.followOverride)
			end
			if u.followParked and next(u.followParked) ~= nil then
				for pAttr in u.followParked do
					if u.parked then u.parked[pAttr] = nil end
				end
				table.clear(u.followParked)
				u._followParkDirty = true
			end
		end

		for _, followState in shared.follows do
			local targetPos = resolveFollowWorldPos(followState)
			if targetPos and followState.selections then
				local resolved = engine.resolveSelections(followState.selections, false)
				for _, u in resolved do
					local motorUnit = u
					if not motorUnit.motors.pan and not motorUnit.motors.tilt then
						local mainList = units[u.fixture] and units[u.fixture].main
						if mainList then
							for _, mu in mainList do
								if mu.model == u.model then
									motorUnit = mu
									break
								end
							end
						end
					end
					aimUnitAtPoint(motorUnit, targetPos)
					if followState.parkLock == true then
						local lockAttrs = followState.parkAttrs or {dim = 100, shutter = 100}
						for _, pu in ipairs({u, motorUnit}) do
							pu.parked = pu.parked or {}
							pu.followParked = pu.followParked or {}
							for la, lv in lockAttrs do
								if pu.parked[la] == nil then
									pu.parked[la] = lv
									pu.followParked[la] = true
								end
							end
							pu._followParkDirty = true
						end
					end
				end
			end
		end
		for _, u in unitById do
			if u._followParkDirty then
				u._followParkDirty = nil
				engine.refreshUnit(u)
			end
		end

		for _, u in unitById do
			if u.fixture == 'display' and u.model then
				local gOn = shared.activeGifModels and shared.activeGifModels[u.model.Name] == true
				local targetG = gOn and 1 or 0
				local curG = u.gifAlpha or 0
				if math.abs(targetG - curG) > 0.001 then
					local step = math.min(1, dt * 3.8)
					u.gifAlpha = curG + (targetG - curG) * step
					if math.abs(targetG - u.gifAlpha) <= 0.005 then
						u.gifAlpha = targetG
					end
					applyLightingAndColor(u)
				end
			end
			if next(u.motors) ~= nil then
				applyMotors(u, dt)
			elseif u.gsPivot then
				local gp = u.gsPivot
				local tPan = engine.getEffectiveValue(u, 'pan')
				local tTilt = engine.getEffectiveValue(u, 'tilt')
				local alpha = math.min(1, dt * 10)
				gp.curPan = (gp.curPan or 0) + (tPan - (gp.curPan or 0)) * alpha
				gp.curTilt = gp.curTilt + (tTilt - gp.curTilt) * alpha
				if gp.p0 then
					local rCF = gp.p0 * CFrame.Angles(0, math.rad(gp.curPan), 0)
					local hCF = (rCF * gp.t0InP) * CFrame.Angles(math.rad(gp.curTilt - 90), 0, 0)
					for _, item in gp.yoke do item.part.CFrame = rCF * item.offset end
					for _, item in gp.head do item.part.CFrame = hCF * item.offset end
				elseif gp.t0 then
					local hCF = gp.t0 * CFrame.Angles(math.rad(gp.curTilt), 0, 0)
					for _, item in gp.head do item.part.CFrame = hCF * item.offset end
				end
			end
			if u.followOverride.length ~= nil then
				applyOptics(u)
			end

			local isParkedDim = (u.parked and u.parked.dim ~= nil) == true
			local dimRaw = (u.highlightOn and not isParkedDim) and 100 or engine.getEffectiveValue(u, 'dim')
			local shutRaw = (u.highlightOn and not isParkedDim) and 100 or engine.getEffectiveValue(u, 'shutter')
			local allowLit = (not shared.blackout) or isParkedDim
			local shutGate = (u.highlightOn and not isParkedDim) and 1 or ((allowLit and shutRaw > 1) and ((shutRaw < 99 and (tick() * math.max(1, (100 - shutRaw) * 0.25)) % 1 > 0.45) and 0 or 1) or 0)
			local grandSc = (u.highlightOn or isParkedDim) and 1 or shared.getMasterScalar('grand', 1)
			local litLevel = math.clamp((dimRaw / 100) * grandSc * shutGate, 0, 1)
			local effCol = (u.highlightOn and not isParkedDim) and Color3.new(1, 1, 1) or (u.cachedColor or Color3.new(1, 1, 1))

			if u.gsOptics then
				local gso = u.gsOptics
				local beamsOn = (shared.options.beams ~= false)
				if litLevel <= 0.002 then
					if gso.coneOn ~= false then
						gso.coneOn = false
						for _, bm in gso.cone do bm.Enabled = false end
						for _, ry in gso.rays do disableGoboRay(ry) end
						if u.poolObj and u.poolObj.gui then u.poolObj.gui.Enabled = false end
						if u.glareObj then updateGlareRig(u.glareObj, 0, effCol, 0) end
					end
				else
					gso.coneOn = true
					local zVal = engine.getEffectiveValue(u, 'zoom')
					local aZoom = u.modDef and u.modDef.attributes and u.modDef.attributes.zoom
					local baseAngle = 25
					if aZoom and aZoom.range and aZoom.range.light then
						local t = math.clamp(zVal / 100, 0, 1)
						baseAngle = aZoom.range.light[1] + (aZoom.range.light[2] - aZoom.range.light[1]) * t
					end
					local irisVal = engine.getEffectiveValue(u, 'iris')
					local V = gsSolve(litLevel * 100, baseAngle, irisVal, effCol, shared.haze or 60, shared.beamGain or 1.15)

					local lensCF = gso.host.CFrame
					local fwdWorld = lensCF:VectorToWorldSpace(gso.fwd).Unit
					local p0World = lensCF:PointToWorldSpace(gso.p0Local)
					local dist = camPos and (p0World - camPos).Magnitude or 60
					local distFade = 1 - math.clamp((dist - BEAM_FADE_START) / math.max(1, BEAM_FADE_END - BEAM_FADE_START), 0, 1)
					local toCam = (camPos and dist > 0.01) and (camPos - p0World).Unit or Vector3.yAxis
					local dot = fwdWorld:Dot(toCam)
					local Z = gsViewFade(dot) * distFade

					local gIdx = math.round(engine.getEffectiveValue(u, 'gobo'))
					if gIdx == 0 and engine.getEffectiveValue(u, 'wheel') >= 50 then
						gIdx = 5
					end
					local m = getGoboRings(gIdx)
					local gPreset = (gIdx > 0 and common and common.goboPresets) and common.goboPresets[gIdx] or nil
					local gDecal = (u.customGoboDecal) or (gPreset and gPreset.decal) or nil
					local cTex = gso.customTex
					local irisFrac = math.clamp(irisVal or 100, 5, 100) / 100

					gso.rayTimer -= dt
					if gso.rayTimer <= 0 or gso.lastFwd ~= fwdWorld then
						gso.rayTimer = (dist > 140) and 0.2 or 0.08
						gso.lastFwd = fwdWorld
						gso.hit = workspace:Raycast(p0World, fwdWorld * gso.maxLen, beamRayParams)
					end
					local U = gso.hit and gso.hit.Distance or gso.maxLen

					local gCustomPts = u.goboCustomPoints
					if (type(gDecal) == 'string' and gDecal ~= '') or (type(gCustomPts) == 'table' and #gCustomPts >= 2) then

						if not gso.wasGobo then
							gso.wasGobo = true
							for _, ry in gso.rays do disableGoboRay(ry) end
						end

						for lIdx, lt in ipairs(u.lights) do
							if lIdx == 1 and lt:IsA('SpotLight') then
								lt.Enabled = (litLevel > 0.01)
								lt.Shadows = true
								lt.Color = effCol
								lt.Angle = math.clamp(baseAngle, 6, 120)
								lt.Brightness = math.clamp(litLevel * 1.8, 0, 3)
								lt.Range = math.clamp(U + 12, 20, 60)
							elseif lt.Enabled then
								lt.Enabled = false
							end
						end
						local gSpin = engine.getEffectiveValue(u, 'gobo spin')
						gso.spin = (gso.spin + gSpin * dt * 3.6) % 360
						local spreadTan = math.tan(math.rad(math.min(baseAngle, 120) / 2))
						local C = U * spreadTan
						gso.coneStop.Position = gso.p0Local + gso.fwd * U
						for i = 1, 5 do
							local bm = gso.cone[i]
							local shaftOut = V.shaft * Z * 0.65
							bm.Enabled = beamsOn and (i == 1) and (shaftOut > 0.003)
							if bm.Enabled then
								bm.Width0 = gso.lensDiameter * (0.4 + 0.6 * irisFrac)
								bm.Width1 = (2 * C) * (0.45 + 0.55 * irisFrac)
								bm.Color = ColorSequence.new(effCol)
								bm.Brightness = V.brightness
								bm.Transparency = gsShaftCurve(shaftOut, U, V.throw, gso.hit ~= nil)
							end
						end
						if u.poolObj then
							updateGroundPool(u.poolObj, gso.hit, fwdWorld, V.pool, baseAngle, effCol, gIdx, gso.spin, irisFrac, gDecal, gCustomPts)
						end
					elseif m then

						if not gso.wasGobo then
							gso.wasGobo = true
							for _, bm in gso.cone do bm.Enabled = false end
						end
						for _, lt in u.lights do
							if lt.Enabled then lt.Enabled = false end
						end

						local gSpin = engine.getEffectiveValue(u, 'gobo spin')
						gso.spin = (gso.spin + gSpin * dt * 3.6) % 360
						local spreadTan = math.tan(math.rad(math.min(baseAngle, 120) / 2))
						local rayShaft = math.clamp((V.shaft * Z * 0.62) * (0.35 + 0.75 * ((shared.haze or 60) / 100)), 0, 0.9)
						local C_spread = U * spreadTan
						local rayWidth = math.max(0.18, C_spread * (0.10 + 0.28 * irisFrac))
						local used = 0

						local useIndividualRay = (shared.options and shared.options.individualRaycast == true)
						for rIdx, ringSpec in m do
							for k = 1, ringSpec[1] do
								used += 1
								local ry = gso.rays[used]
								if ry then
									local ang = math.rad(gso.spin * (rIdx % 2 == 0 and -1 or 1)) + (k / ringSpec[1]) * 2 * math.pi
									local cs, sn = math.cos(ang), math.sin(ang)
									local r0 = (gso.lensDiameter * 0.5) * ringSpec[2]
									local r1 = (U * spreadTan) * ringSpec[2]
									local startLocal = gso.p0Local + gso.right * (cs * r0) + gso.up * (sn * r0) + gso.fwd * 0.05
									local endLocal = gso.p0Local + gso.right * (cs * r1) + gso.up * (sn * r1) + gso.fwd * U
									local rayDist = U
									local rayHit = (gso.hit ~= nil)

									if useIndividualRay and beamsOn and rayShaft > 0.003 then
										local startW = lensCF:PointToWorldSpace(startLocal)
										local endW = lensCF:PointToWorldSpace(endLocal)
										local rayVec = endW - startW
										local fullLen = rayVec.Magnitude
										if fullLen > 0.25 then
											local hit = workspace:Raycast(startW, rayVec, beamRayParams)
											if hit and hit.Distance < fullLen then
												rayDist = hit.Distance
												rayHit = true
												endLocal = startLocal + (endLocal - startLocal) * (hit.Distance / fullLen)
											end
										end
									end

									ry.start.Position = startLocal
									ry.stop.Position = endLocal
									if beamsOn and rayShaft > 0.003 then
										ry.beam.Enabled = true
										ry.beam.Color = ColorSequence.new(effCol)
										ry.beam.Brightness = cTex and ((tonumber(cTex.bright) or 5) * litLevel) or V.brightness
										ry.beam.Width0 = gso.lensDiameter * (0.08 + 0.10 * irisFrac)
										ry.beam.Width1 = rayWidth
										ry.beam.Transparency = gsShaftCurve(rayShaft, rayDist, V.throw, rayHit)
									else
										ry.beam.Enabled = false
									end
									if ry.spotLight and ry.spotLight.Enabled then ry.spotLight.Enabled = false end
									if ry.pool and ry.pool.gui and ry.pool.gui.Enabled then ry.pool.gui.Enabled = false end
								end
							end
						end
						for k = used + 1, #gso.rays do
							disableGoboRay(gso.rays[k])
						end

						if u.poolObj then
							updateGroundPool(u.poolObj, gso.hit, fwdWorld, V.pool, baseAngle, effCol, gIdx, gso.spin, irisFrac, nil)
						end
					else

						if gso.wasGobo then
							gso.wasGobo = false
							for _, ry in gso.rays do
								disableGoboRay(ry)
							end
							applyLightingAndColor(u)
						end

						local C = U * math.tan(math.rad(math.min(V.angle, 170) / 2))

						gso.coneStop.Position = gso.p0Local + gso.fwd * U
						local colSeq = gsWhitenSeq(effCol, V.whiten)
						for i = 1, 5 do
							local bm = gso.cone[i]
							local shaftOut = V.shaft * Z
							bm.Enabled = beamsOn and (shaftOut > 0.003) and (not cTex or i == 1)
							if bm.Enabled then
								if cTex then
									bm.Width0 = tonumber(cTex.width) or gso.lensDiameter
									bm.Width1 = tonumber(cTex.width) or (2 * C)
									bm.Color = ColorSequence.new(effCol)
									bm.Brightness = math.max(5, tonumber(cTex.bright) or 5) * litLevel
									local tAlpha = math.clamp(tonumber(cTex.transparency) or 0, 0, 1)
									bm.Transparency = NumberSequence.new(1 - litLevel * (1 - tAlpha), 1)
								else
									local lFrac, lAlpha = gsLayerSpec(i, V.edge)
									bm.Width0 = gso.lensDiameter * math.min(lFrac * 1.1, 1)
									bm.Width1 = (2 * C) * lFrac
									bm.Color = colSeq
									bm.Brightness = V.brightness
									bm.Transparency = gsShaftCurve(shaftOut * lAlpha, U, V.throw, gso.hit ~= nil)
								end
							end
						end

						if u.poolObj then
							updateGroundPool(u.poolObj, gso.hit, fwdWorld, V.pool, V.angle, effCol, 0, 0, 1, nil)
						end
					end

					if u.glareObj and camPos then
						local gAmt = computeGlareAmount(dot, V.angle, V.level) * distFade
						updateGlareRig(u.glareObj, gAmt, effCol, V.level * distFade)
					end
				end
			else

				if u.glareObj and camPos and u.partRef then
					if litLevel > 0.004 then
						local lensPos = u.partRef.Position
						local dist = (lensPos - camPos).Magnitude
						local distFade = 1 - math.clamp((dist - BEAM_FADE_START) / math.max(1, BEAM_FADE_END - BEAM_FADE_START), 0, 1)
						local beamDir = nil
						if u.beamRef and u.beamRef.Attachment0 and u.beamRef.Attachment1 then
							local dVec = u.beamRef.Attachment1.WorldPosition - u.beamRef.Attachment0.WorldPosition
							if dVec.Magnitude > 0.01 then beamDir = dVec.Unit end
						end
						local dot = (beamDir and dist > 0.01) and beamDir:Dot((camPos - lensPos).Unit) or 0
						local gAmt = computeGlareAmount(dot, 25, litLevel) * distFade
						updateGlareRig(u.glareObj, gAmt, effCol, litLevel * distFade)
					else
						updateGlareRig(u.glareObj, 0, effCol, 0)
					end
				end

				if doShadowAndRay and u.beamDefaults and next(u.beamDefaults) ~= nil then
					local primaryHit, primaryDir = nil, nil
					if litLevel > 0.004 then
						for bm, defLocalPos in u.beamDefaults do
							if bm.Enabled and bm.Attachment0 and bm.Attachment1 then
								local p0 = bm.Attachment0.WorldPosition
								local worldDef1 = bm.Attachment0.Parent and bm.Attachment0.Parent:IsA('BasePart')
									and bm.Attachment0.Parent.CFrame:PointToWorldSpace(defLocalPos)
									or bm.Attachment1.WorldPosition
								local vec = worldDef1 - p0
								local maxLen = vec.Magnitude
								if maxLen > 0.5 then
									local hit = workspace:Raycast(p0, vec, beamRayParams)
									if hit and hit.Distance < maxLen then
										bm.Attachment1.Position = defLocalPos * (hit.Distance / maxLen)
										if bm == u.beamRef or not primaryHit then
											primaryHit = hit
											primaryDir = vec.Unit
										end
									else
										bm.Attachment1.Position = defLocalPos
									end
								end
							end
						end
					end
					if u.poolObj then
						local gIdx = math.round(engine.getEffectiveValue(u, 'gobo'))
						local zVal = engine.getEffectiveValue(u, 'zoom')
						local irisSc = 0.22 + 0.78 * (math.clamp(engine.getEffectiveValue(u, 'iris'), 5, 100) / 100)
						local poolAngle = math.clamp((10 + zVal * 0.45) * irisSc, 4, 65)
						updateGroundPool(u.poolObj, primaryHit, primaryDir, litLevel, poolAngle, effCol, gIdx, u.goboSpin or 0)
					end
				end
			end

			if shadowCandidates and litLevel > 0.01 and u.lights and #u.lights > 0 and u.partRef and not (u.gsOptics and u.gsOptics.wasGobo) then
				local dCam = (u.partRef.Position - camPos).Magnitude
				for _, lt in u.lights do
					if lt:IsA('SpotLight') and lt:GetAttribute('ReducerLeader') ~= true then
						table.insert(shadowCandidates, {lt = lt, dist = dCam})
					end
				end
			end
		end

		if shadowCandidates and #shadowCandidates > 0 then
			table.sort(shadowCandidates, function(a, b) return a.dist < b.dist end)
			for i, item in shadowCandidates do
				item.lt.Shadows = (i <= SHADOW_BUDGET)
			end
		end

		hoistSyncTimer += dt
		if hoistSyncTimer >= 0.066 then
			hoistSyncTimer = 0
			engine.flushHoistOffsets(false)
		end
	end)
end

function engine.setReducer(rMod)
	reducer = rMod
end

function engine.getFixtureFolder(fixtureName)
	return fixtureFolders[fixtureName]
end

function engine.rescanFixture(fixtureName)
	local def = registry[fixtureName]
	local typeFolder = fixtureFolders[fixtureName]
	if not def or not typeFolder then return 0 end
	local modDef = def.modules and def.modules.main
	if not modDef or modDef.count == 'parts' then return 0 end

	units[fixtureName] = units[fixtureName] or {}
	units[fixtureName].main = units[fixtureName].main or {}
	unitByModel[fixtureName] = unitByModel[fixtureName] or {}

	local existingMap = unitByModel[fixtureName]
	local refUnit = units[fixtureName].main[1]
	local models = {}
	for _, child in typeFolder:GetChildren() do
		if child:IsA('Model') then
			local n = tonumber(child.Name)
			table.insert(models, {num = n or 999999, model = child})
		end
	end
	table.sort(models, function(a, b)
		if a.num ~= b.num then return a.num < b.num end
		return a.model.Name < b.model.Name
	end)

	local addedCount = 0
	local newList = {}
	for idx, entry in models do
		local u = existingMap[entry.model]
		if not u then
			local uidNum = (entry.num < 999999) and entry.num or idx
			u = buildUnit(fixtureName, 'main', modDef, entry.model, entry.model, uidNum)

			if refUnit then
				for _, copyAttr in {'dim', 'shutter', 'red', 'green', 'blue', 'hue', 'saturation'} do
					if refUnit.base[copyAttr] ~= nil then
						u.base[copyAttr] = refUnit.base[copyAttr]
					end
				end
				engine.refreshUnit(u)
			end
			existingMap[entry.model] = u
			addedCount += 1
		end
		u.index = idx
		table.insert(newList, u)
	end

	local targetList = units[fixtureName].main
	table.clear(targetList)
	for _, u in newList do
		table.insert(targetList, u)
	end

	return addedCount
end

function engine.flushHoistOffsets(broadcast)
	if next(hoistNeedsSync) == nil then return end
	local batch = {}
	for hId, off in hoistNeedsSync do
		batch[hId] = off
		hoistLastSent[hId] = off
	end
	table.clear(hoistNeedsSync)
	shared.sendAction('hoist', {
		op = 'setOffsets',
		offsets = batch,
		broadcast = broadcast == true,
	})
end

function engine.syncHoistOffsetFromServer(hoistId, offset, maxOffset)
	local u = hoistUnitsById[hoistId]
	if not u then return end
	if maxOffset then
		u.hoistMaxOffset = math.max(1, tonumber(maxOffset) or u.hoistMaxOffset or 50)
	end
	local val = math.clamp(tonumber(offset) or 0, 0, u.hoistMaxOffset or 50)
	u.base.height = val
	u._skipNextHoistSync = true
	hoistNeedsSync[hoistId] = nil
	hoistLastSent[hoistId] = val
	engine.refreshUnit(u)
end

function engine.getFixtureCategory(fixtureName)
	local def = registry[fixtureName]
	if def and def.category then return def.category end
	if shared and shared._fixtureCategories then
		return shared._fixtureCategories[fixtureName] or shared._fixtureCategories[tostring(fixtureName or ''):lower()] or 'main'
	end
	return 'main'
end

function engine.getPyroGroups()
	local out = {}
	for _, gName in ipairs(subFolderGroups) do
		local list = engine.getUnits(gName, 'main')
		table.insert(out, {name = gName, count = #list})
	end
	return out
end

function engine.getAvailableFixtures()
	local list = {}
	for _, fName in catalogOrder do
		if units[fName] then
			table.insert(list, fName)
		end
	end
	return list
end

function engine.getModulesForFixture(fixtureName)
	local mods = {}
	local fMap = units[fixtureName]
	if not fMap then return mods end

	if fMap.main then table.insert(mods, 'main') end
	for mName in fMap do
		if mName ~= 'main' then
			table.insert(mods, mName)
		end
	end
	return mods
end

function engine.getUnits(fixtureName, modName)
	return units[fixtureName] and units[fixtureName][modName] or {}
end

function engine.getDistinctModels(fixtureName, modName)
	local list = engine.getUnits(fixtureName, modName)
	local modelsList = {}
	local byModel = {}
	for i, u in list do
		local m = u.model
		local entry = byModel[m]
		if not entry then
			local pos = (m and m:IsA('Model') and m:GetPivot().Position) or getUnitWorldPos(u)
			local sz = (m and m:IsA('Model') and m:GetExtentsSize()) or getUnitWorldSize(u)
			entry = {model = m, pos = pos, size = sz, indices = {}}
			byModel[m] = entry
			table.insert(modelsList, entry)
		end
		table.insert(entry.indices, i)
	end
	return modelsList
end

function engine.getUnitPosition(unit)
	return getUnitWorldPos(unit)
end

function engine.getUnitSize(unit)
	return getUnitWorldSize(unit)
end

local function unitHasAttr(u, attrName)
	local attrs = u and u.modDef and u.modDef.attributes
	if not attrs then return false end
	if attrName == 'red' or attrName == 'green' or attrName == 'blue' or attrName == 'hue' or attrName == 'saturation' or attrName == 'color' then
		return attrs.color ~= nil
	elseif attrName == 'pan speed' then
		return attrs.pan ~= nil
	elseif attrName == 'tilt speed' then
		return attrs.tilt ~= nil
	elseif attrName == 'spin speed' then
		return attrs.spin ~= nil
	end
	return attrs[attrName] ~= nil
end

local function getChildModuleNames(fixtureName, primaryMod)
	local fMap = units[fixtureName]
	if not fMap then return {} end
	local list = {}
	if primaryMod and primaryMod ~= 'main' and fMap[primaryMod] then
		table.insert(list, primaryMod)
	end
	local others = {}
	for mName in fMap do
		if mName ~= 'main' and mName ~= primaryMod then
			table.insert(others, mName)
		end
	end
	table.sort(others)
	for _, mName in others do
		table.insert(list, mName)
	end
	return list
end

local function resolveUnitsForAttr(rawUnits, attrName)
	local out = {}
	local seen = {}
	for _, u in rawUnits do
		if unitHasAttr(u, attrName) then
			if not seen[u] then
				seen[u] = true
				table.insert(out, u)
			end
		else
			if u.module == 'main' and units[u.fixture] then
				local primaryMod = u.modDef and u.modDef.primaryChildModule
				for _, childMod in getChildModuleNames(u.fixture, primaryMod) do
					for _, cu in units[u.fixture][childMod] do
						if cu.model == u.model and unitHasAttr(cu, attrName) and not seen[cu] then
							seen[cu] = true
							table.insert(out, cu)
						end
					end
				end
			end
			if u.module ~= 'main' and units[u.fixture] and units[u.fixture].main then
				for _, mu in units[u.fixture].main do
					if mu.model == u.model and unitHasAttr(mu, attrName) and not seen[mu] then
						seen[mu] = true
						table.insert(out, mu)
					end
				end
			end
		end
	end
	return out
end

local function collectUnitSupportedAttrs(u, supported)
	local attrs = u and u.modDef and u.modDef.attributes or {}
	if attrs.dim then supported.dim = true end
	if attrs.shutter then supported.shutter = true end
	if attrs.color then
		supported.hue = true
		supported.saturation = true
		supported.red = true
		supported.green = true
		supported.blue = true
	end
	if attrs.wheel then supported.wheel = true end
	if attrs.iris or attrs.zoom then supported.iris = true end
	if attrs.gobo or attrs.wheel then supported.gobo = true end
	if attrs['gobo spin'] or attrs.wheel then supported['gobo spin'] = true end
	if attrs.zoom then supported.zoom = true end
	if attrs.length then supported.length = true end
	if attrs.width then supported.width = true end
	if attrs.pitch then supported.pitch = true end
	if attrs.height then supported.height = true end
	if attrs.pan then
		supported.pan = true
		supported['pan speed'] = true
	end
	if attrs.tilt then
		supported.tilt = true
		supported['tilt speed'] = true
	end
	if attrs.spin then
		supported.spin = true
		supported['spin speed'] = true
	end
end

function engine.getSupportedAttributes(selections)
	local supported = {}
	local resolved = engine.resolveSelections(selections or shared.selections)
	for _, u in resolved do
		collectUnitSupportedAttrs(u, supported)
		if u.module == 'main' and units[u.fixture] then
			local primaryMod = u.modDef and u.modDef.primaryChildModule
			for _, childMod in getChildModuleNames(u.fixture, primaryMod) do
				for _, cu in units[u.fixture][childMod] do
					if cu.model == u.model then
						collectUnitSupportedAttrs(cu, supported)
						break
					end
				end
			end
		end
		if u.module ~= 'main' and units[u.fixture] and units[u.fixture].main then
			for _, mu in units[u.fixture].main do
				if mu.model == u.model then
					collectUnitSupportedAttrs(mu, supported)
					break
				end
			end
		end
	end
	return supported
end

function engine.stampFixtureIdsOnSelections(selections)
	if type(selections) ~= 'table' then return selections end
	local copy = common.deepCopy(selections)
	for _, sel in ipairs(copy) do
		if type(sel) == 'table' and not sel.all and type(sel.indices) == 'table' and #sel.indices > 0 then
			local list = engine.getUnits(sel.fixture, sel.module or 'main')
			local anchors = {}
			for _, idx in ipairs(sel.indices) do
				local u = list[tonumber(idx) or idx]
				if u and u.model then
					local p = (u.homePivot and u.homePivot.Position) or getInstWorldPos(u.model)
					table.insert(anchors, {
						fid = u.fixtureId,
						name = u.model.Name,
						pos = {math.round(p.X * 10) / 10, math.round(p.Y * 10) / 10, math.round(p.Z * 10) / 10},
					})
				end
			end
			if #anchors > 0 then
				sel.anchors = anchors
			end
		end
	end
	return copy
end

function engine.resolveSelections(selections, applyTricksFlag)
	local out = {}
	if not selections then return out end
	for _, sel in selections do
		local fName = sel.fixture
		local mName = sel.module or 'main'
		local list = engine.getUnits(fName, mName)
		if #list == 0 and type(fName) == 'string' then
			local lowF = string.lower(fName)
			local lowM = string.lower(tostring(mName))
			for kF, fMap in units do
				if string.lower(kF) == lowF then
					for kM, mList in fMap do
						if string.lower(kM) == lowM then
							list = mList
							break
						end
					end
					if #list == 0 and fMap.main then
						list = fMap.main
					end
					break
				end
			end

			if #list == 0 and (lowF == 'profile' or lowF:find('profile', 1, true) or lowF:find('viper', 1, true) or lowF:find('maverick', 1, true) or lowF:find('cobra', 1, true) or lowF:find('megapointe', 1, true)) then
				local fallbackMap = units['profile'] or units['Profile']
				if not fallbackMap then
					for kF, fMap in units do
						local lk = string.lower(kF)
						if lk == 'profile' or lk:find('profile', 1, true) or lk:find('viper', 1, true) or lk:find('maverick', 1, true) or lk:find('cobra', 1, true) or lk:find('megapointe', 1, true) then
							fallbackMap = fMap
							break
						end
					end
				end
				if fallbackMap then
					for kM, mList in fallbackMap do
						if string.lower(kM) == lowM then
							list = mList
							break
						end
					end
					if #list == 0 and fallbackMap.main then
						list = fallbackMap.main
					end
				end
			end
		end
		local seenUid = {}
		local function pushSafe(u)
			if u and u.model and u.model.Parent ~= nil and not seenUid[u.uid] then
				seenUid[u.uid] = true
				table.insert(out, u)
			end
		end
		if sel.all or (not sel.indices and not sel.fixtureIds and not sel.anchors) then
			for _, u in list do
				pushSafe(u)
			end
		elseif type(sel.anchors) == 'table' and #sel.anchors > 0 then

			for _, anc in ipairs(sel.anchors) do
				local matched = nil
				if anc.fid and unitByFixtureId[anc.fid] then
					matched = unitByFixtureId[anc.fid]
				end
				if not matched and type(anc.pos) == 'table' then
					local targetPos = Vector3.new(tonumber(anc.pos[1]) or 0, tonumber(anc.pos[2]) or 0, tonumber(anc.pos[3]) or 0)
					local bestDist = 0.65
					for _, u in list do
						if u and u.model and u.model.Parent ~= nil and not seenUid[u.uid] then
							local up = (u.homePivot and u.homePivot.Position) or getInstWorldPos(u.model)
							local d = (up - targetPos).Magnitude
							if d <= bestDist then
								bestDist = d
								matched = u
							end
						end
					end
				end
				if matched then pushSafe(matched) end
			end
		elseif type(sel.fixtureIds) == 'table' and #sel.fixtureIds > 0 then
			for _, fid in ipairs(sel.fixtureIds) do
				local u = unitByFixtureId[fid]
				if u then pushSafe(u) end
			end
		else
			for _, idx in (sel.indices or {}) do
				local numIdx = tonumber(idx) or idx
				local u = list[numIdx]
				if u then
					pushSafe(u)
				end
			end
		end
	end

	if not applyTricksFlag or #out == 0 then
		return out
	end

	local tr = shared.tricks
	local working = table.clone(out)

	if tr.shuffle and #working > 1 then

		for i = #working, 2, -1 do
			local j = ((i * 37 + 13) % i) + 1
			working[i], working[j] = working[j], working[i]
		end
	end

	if (tr.circular or 0) ~= 0 and #working > 1 then
		local shift = tr.circular % #working
		if shift < 0 then shift += #working end
		if shift > 0 then
			local rotated = {}
			for i = 1, #working do
				local src = ((i - 1 - shift) % #working) + 1
				rotated[i] = working[src]
			end
			working = rotated
		end
	end

	if tr.single ~= nil then
		local filtered = {}
		local n = #working
		for i, u in working do
			local idx = common.applyTricks(i, n, tr.selGroups, tr.selBlocks, tr.selWings)
			if (idx + 1) == tr.single then
				table.insert(filtered, u)
			end
		end
		return filtered
	end

	return working
end

function engine.resolveSelectionsForAttr(selections, attrName, applyTricksFlag, tricksOverride)
	local raw = engine.resolveSelections(selections, false)
	local bridged = resolveUnitsForAttr(raw, attrName)
	if not applyTricksFlag or #bridged == 0 then
		return bridged
	end
	local tr = tricksOverride or shared.tricks
	local working = table.clone(bridged)
	if tr.shuffle and #working > 1 then
		for i = #working, 2, -1 do
			local j = ((i * 37 + 13) % i) + 1
			working[i], working[j] = working[j], working[i]
		end
	end
	if (tr.circular or 0) ~= 0 and #working > 1 then
		local shift = tr.circular % #working
		if shift < 0 then shift += #working end
		if shift > 0 then
			local rotated = {}
			for i = 1, #working do
				local src = ((i - 1 - shift) % #working) + 1
				rotated[i] = working[src]
			end
			working = rotated
		end
	end
	if tr.single ~= nil then
		local filtered = {}
		local n = #working
		for i, u in working do
			local idx = common.applyTricks(i, n, tr.selGroups, tr.selBlocks, tr.selWings)
			if (idx + 1) == tr.single then
				table.insert(filtered, u)
			end
		end
		return filtered
	end
	return working
end

function engine.getEffectiveValue(unit, attrName)

	if unit.parked and unit.parked[attrName] ~= nil then
		return unit.parked[attrName]
	end
	if unit.followOverride[attrName] ~= nil then
		return unit.followOverride[attrName]
	end

	local pbTier = unit.pbTier and unit.pbTier[attrName] or 0
	if pbTier == 4 and unit.pbVal and unit.pbVal[attrName] ~= nil then
		local vSuper = unit.pbVal[attrName]
		if attrName == 'dim' and unit.groupMasterScale and unit.groupMasterScale.dim ~= nil then
			vSuper *= unit.groupMasterScale.dim
		end
		local loS, hiS = resolveAttrRange(unit, attrName)
		return math.clamp(vSuper, loS, hiS)
	end

	local val = unit.base[attrName]
	if val == nil then
		val = defaultAttrValues[attrName] or 0
	end
	local hasProg = (unit.progOverride and unit.progOverride[attrName]) == true

	local frozenProg = (shared.freezeMode == true) and hasProg
	if not frozenProg then

		if pbTier > 0 and pbTier <= 2 and unit.pbVal and unit.pbVal[attrName] ~= nil and not hasProg then
			if attrName == 'dim' and not (unit.pbIsTemp and unit.pbIsTemp[attrName]) then
				val = math.max(val, unit.pbVal.dim)
			else
				val = unit.pbVal[attrName]
			end
		end
		if unit.stepVal[attrName] ~= nil then
			val = unit.stepVal[attrName]
		end

		if pbTier == 3 and unit.pbVal and unit.pbVal[attrName] ~= nil then
			val = unit.pbVal[attrName]
		end
	end
	if unit.fxAbs[attrName] ~= nil then
		val = unit.fxAbs[attrName]
	end
	if unit.fxRel[attrName] ~= nil then
		val += unit.fxRel[attrName]
	end

	if attrName == 'dim' then
		if unit.groupMasterScale and unit.groupMasterScale.dim ~= nil then
			val *= unit.groupMasterScale.dim
		end
	elseif unit.groupMasterVal and unit.groupMasterVal[attrName] ~= nil then
		val = unit.groupMasterVal[attrName]
	end
	local lo, hi = resolveAttrRange(unit, attrName)
	return math.clamp(val, lo, hi)
end

function engine.refreshUnit(unit)

	if shared.blindMode then return end
	updateColorCache(unit)
	applyLightingAndColor(unit)
	applyOptics(unit)
end

function engine.setBlindMode(enabled)
	enabled = enabled == true
	if shared.blindMode == enabled then return end
	if enabled then
		blindBaselineSnap = engine.captureAllBaseSnapshot()
		shared.blindMode = true
	else
		shared.blindMode = false
		local pt = (shared.getProgramTime and shared.getProgramTime()) or 0
		if pt > 0.01 and type(blindBaselineSnap) == 'table' then

			for uid, oldBase in blindBaselineSnap do
				local u = unitById[uid]
				if u then
					for _, attr in ipairs({'dim', 'red', 'green', 'blue', 'pan', 'tilt', 'zoom', 'iris'}) do
						local targetVal = u.base[attr]
						local oldVal = oldBase[attr]
						if targetVal ~= nil and oldVal ~= nil and math.abs(targetVal - oldVal) > 0.05 then
							activeAttrTweens[u] = activeAttrTweens[u] or {}
							activeAttrTweens[u][attr] = {from = oldVal, to = targetVal, elapsed = 0, duration = pt}
							u.base[attr] = oldVal
						end
					end
				end
			end
		end
		blindBaselineSnap = nil
		engine.refreshAll()
		shared.sendAction('baseSnapshot', engine.captureAllBaseSnapshot())
	end
	shared.emit('blindModeChanged', shared.blindMode)
end

function engine.stompSelections(selections, attrName)
	local resolved = engine.resolveSelections(selections or shared.selections, true)
	local key = attrName or '*'
	for _, u in resolved do
		u.stompAttr = u.stompAttr or {}
		u.stompAttr[key] = true
		if key == '*' then
			table.clear(u.fxAbs); table.clear(u.fxRel)
		elseif key == 'color' then
			u.stompAttr.red = true; u.stompAttr.green = true; u.stompAttr.blue = true; u.stompAttr.hue = true
			u.fxAbs.red = nil; u.fxAbs.green = nil; u.fxAbs.blue = nil; u.fxRel.red = nil; u.fxRel.green = nil; u.fxRel.blue = nil
		else
			u.fxAbs[key] = nil; u.fxRel[key] = nil
		end
		engine.refreshUnit(u)
	end
	shared.emit('attrChanged', attrName)
end

function engine.clearStomp(selections, attrName)
	local list = selections and engine.resolveSelections(selections, true) or nil
	local function clearU(u)
		if not u.stompAttr then return end
		if attrName == nil then
			table.clear(u.stompAttr)
		elseif attrName == 'color' then
			u.stompAttr.color = nil; u.stompAttr.red = nil; u.stompAttr.green = nil; u.stompAttr.blue = nil; u.stompAttr.hue = nil
		else
			u.stompAttr[attrName] = nil
			u.stompAttr['*'] = nil
		end
	end
	if list then
		for _, u in list do clearU(u) end
	else
		for _, u in unitById do clearU(u) end
	end
	shared.emit('attrChanged', attrName)
end

function engine.isAnyStomped(selections)
	local resolved = engine.resolveSelections(selections or shared.selections, true)
	for _, u in resolved do
		if u.stompAttr and next(u.stompAttr) ~= nil then return true end
	end
	return false
end

function engine.parkSelections(selections, attrName)
	local resolved = engine.resolveSelections(selections or shared.selections, true)
	local attrsToPark = attrName and {attrName} or {'dim', 'shutter', 'red', 'green', 'blue', 'pan', 'tilt', 'zoom', 'iris'}
	for _, u in resolved do
		u.parked = u.parked or {}
		for _, a in ipairs(attrsToPark) do
			u.parked[a] = engine.getEffectiveValue(u, a)
		end
		engine.refreshUnit(u)
	end
	shared.emit('parkChanged')
end

function engine.unparkSelections(selections, attrName)
	local list = selections and engine.resolveSelections(selections, true) or nil
	local function unparkU(u)
		if not u.parked then return end
		if attrName then
			u.parked[attrName] = nil
		else
			table.clear(u.parked)
		end
		engine.refreshUnit(u)
	end
	if list then
		for _, u in list do unparkU(u) end
	else
		for _, u in unitById do unparkU(u) end
	end
	shared.emit('parkChanged')
end

function engine.isAnyParked(selections)
	local resolved = engine.resolveSelections(selections or shared.selections, true)
	for _, u in resolved do
		if u.parked and next(u.parked) ~= nil then return true end
	end
	return false
end

function engine.clearAllOverrides(sync)
	for _, u in unitById do
		if u.progOverride then table.clear(u.progOverride) end
		if u.stompAttr then table.clear(u.stompAttr) end

		engine.refreshUnit(u)
	end
	if shared.clearSelections then shared.clearSelections() end
	shared.emit('attrChanged', nil)
end

function engine.refreshAll()
	for _, u in unitById do
		engine.refreshUnit(u)
	end
end

function engine.refreshSelectionHighlight()
	for _, u in unitById do
		u.highlightOn = false
	end
	if shared.tricks.highlight and #shared.selections > 0 then
		local active = engine.resolveSelectionsForAttr(shared.selections, 'dim', true)
		for _, u in active do
			u.highlightOn = true
		end
	end
	engine.refreshAll()
end

function engine.setUnitBaseAttr(unit, attrName, val)
	local lo, hi = resolveAttrRange(unit, attrName)
	val = math.clamp(val, lo, hi)
	unit.progOverride = unit.progOverride or {}

	if attrName == 'hue' or attrName == 'saturation' then
		unit.base[attrName] = val
		local h = math.clamp((unit.base.hue or 0) / 100, 0, 1)
		local s = math.clamp((unit.base.saturation or 100) / 100, 0, 1)
		if attrName == 'hue' and (unit.base.saturation or 0) == 0 then
			s = 1
			unit.base.saturation = 100
		end
		local c = Color3.fromHSV(h, s, 1)
		unit.base.red = c.R * 100
		unit.base.green = c.G * 100
		unit.base.blue = c.B * 100
		unit.progOverride.red = true
		unit.progOverride.green = true
		unit.progOverride.blue = true
		unit.progOverride.hue = true
		unit.progOverride.saturation = true
	elseif attrName == 'red' or attrName == 'green' or attrName == 'blue' then
		unit.base[attrName] = val
		local c = Color3.new((unit.base.red or 100) / 100, (unit.base.green or 100) / 100, (unit.base.blue or 100) / 100)
		local h, s = c:ToHSV()
		unit.base.hue = h * 100
		unit.base.saturation = s * 100
		unit.progOverride.red = true
		unit.progOverride.green = true
		unit.progOverride.blue = true
		unit.progOverride.hue = true
		unit.progOverride.saturation = true
	else
		unit.base[attrName] = val
		unit.progOverride[attrName] = true
	end

	engine.refreshUnit(unit)
end

local PROG_TIME_ATTRS = {dim = true, pan = true, tilt = true, zoom = true, iris = true, red = true, green = true, blue = true}

function engine.computeSweepFactor(i, count, mode)
	if count <= 1 then return 0 end
	local t = (i - 1) / (count - 1)
	if mode == 'right' then return 1 - t end
	if mode == 'center-out' then return math.abs(t - 0.5) * 2 end
	if mode == 'edges-in' then return 1 - math.abs(t - 0.5) * 2 end
	return t
end

local function getSweepTimingForIndex(i, count)
	local sw = shared.sweepTiming
	local pt = (not shared.blindMode and shared.getProgramTime) and shared.getProgramTime() or 0
	if not sw then return 0, pt end
	local dFrom = math.max(0, tonumber(sw.delayFrom) or 0)
	local dTo = math.max(0, tonumber(sw.delayTo) or 0)
	local fFrom = math.max(0, tonumber(sw.fadeFrom) or 0)
	local fTo = math.max(0, tonumber(sw.fadeTo) or 0)
	local swMode = sw.mode or 'left'
	if swMode == 'align' then
		swMode = (shared and shared.tricks and shared.tricks.align) or '>'
	end
	if swMode == '>' or swMode == 'none' then swMode = 'left'
	elseif swMode == '<' then swMode = 'right'
	elseif swMode == '<>' or swMode == '-<>' then swMode = 'center-out'
	elseif swMode == '><' or swMode == '-><' then swMode = 'edges-in' end
	local f = engine.computeSweepFactor(i, count, swMode)
	local startDelay = dFrom + (dTo - dFrom) * f
	local fadeDur = (fFrom > 0.001 or fTo > 0.001) and (fFrom + (fTo - fFrom) * f) or pt
	return startDelay, fadeDur
end

local function setUnitAttrMaybeProgTime(u, attrName, val, allowProgTime, idx, totalCount)
	local startDelay, dur = 0, 0
	if allowProgTime and not shared.blindMode then
		startDelay, dur = getSweepTimingForIndex(idx or 1, totalCount or 1)
	end
	if (dur > 0.01 or startDelay > 0.005) and PROG_TIME_ATTRS[attrName] then
		local lo, hi = resolveAttrRange(u, attrName)
		local target = math.clamp(val, lo, hi)
		local cur = u.base[attrName] or defaultAttrValues[attrName] or 0
		u.progOverride = u.progOverride or {}
		u.progOverride[attrName] = true
		activeAttrTweens[u] = activeAttrTweens[u] or {}
		activeAttrTweens[u][attrName] = {from = cur, to = target, elapsed = -startDelay, duration = math.max(0.01, dur)}
	else
		if activeAttrTweens[u] then activeAttrTweens[u][attrName] = nil end
		engine.setUnitBaseAttr(u, attrName, val)
	end
end

function engine.setAttrOnSelections(selections, attrName, value, mode, sync, tricksOverride)
	local tr = tricksOverride or shared.tricks
	local useTricks = (mode ~= 'raw') or (selections == nil or selections == shared.selections)
	local resolved = engine.resolveSelectionsForAttr(selections or shared.selections, attrName, useTricks, tr)
	local n = #resolved
	if n == 0 then return end

	local alignMode = ((mode == 'encoder' or mode == 'slider') and tr.align) or 'none'
	local preSliderAvg = (mode == 'slider' and alignMode ~= 'none' and n > 1) and (engine.getSelectionAvgAttr(selections or shared.selections, attrName) or 0) or 0
	local allowPT = (mode == 'raw' or mode == 'preset' or mode == nil)

	for i, u in resolved do
		if attrName == 'pan' or attrName == 'tilt' or attrName == 'spin' then
			u.posTweenActive = nil
			activePosTweens[u] = nil
		end
		if mode == 'delta' or mode == 'encoder' then
			local factor = common.evalAlignFactor(i, n, alignMode, tr.alignGroups, tr.alignBlocks, tr.alignWings)
			local cur = u.base[attrName] or defaultAttrValues[attrName] or 0
			local nextVal = cur + value * factor
			if attrName == 'hue' then
				nextVal %= 100
			end
			engine.setUnitBaseAttr(u, attrName, nextVal)
		elseif mode == 'slider' then
			if alignMode ~= 'none' and n > 1 then
				local factor = common.evalAlignFactor(i, n, alignMode, tr.alignGroups, tr.alignBlocks, tr.alignWings)
				local cur = u.base[attrName] or defaultAttrValues[attrName] or 0
				local nextVal = cur + (value - preSliderAvg) * factor
				if attrName == 'hue' then
					nextVal %= 100
				end
				engine.setUnitBaseAttr(u, attrName, nextVal)
			else
				engine.setUnitBaseAttr(u, attrName, value)
			end
		elseif mode == 'preset' then
			local lo, hi = resolveAttrRange(u, attrName)
			local target = defaultAttrValues[attrName] or 0
			if value == 'high' then
				target = hi == math.huge and 360 or hi
			elseif value == 'low' then
				target = lo == -math.huge and -360 or lo
			else
				local aDef = u.modDef.attributes and u.modDef.attributes[attrName]
				target = (aDef and aDef.default) or defaultAttrValues[attrName] or 0
			end
			setUnitAttrMaybeProgTime(u, attrName, target, allowPT, i, n)
		else
			setUnitAttrMaybeProgTime(u, attrName, value, allowPT, i, n)
		end
	end

	if sync ~= false and not shared.blindMode then
		if attrName == 'height' then
			engine.flushHoistOffsets(true)
		end
		shared.sendAction('attr', {
			selections = selections or shared.selections,
			attr = attrName,
			value = value,
			mode = mode,
			tricks = (mode == 'encoder' or mode == 'slider') and common.deepCopy(shared.tricks) or nil,
		})
		shared.emit('recordEvent', {
			kind = 'attr',
			attr = attrName,
			value = value,
			resolvedValue = engine.getSelectionAvgAttr(selections or shared.selections, attrName),
			mode = mode,
			selections = common.deepCopy(selections or shared.selections),
		})
	end
	shared.emit('attrChanged', attrName)
end

function engine.applyColorPreset(selections, colors, mode, sync)
	local useTricks = (selections == nil or selections == shared.selections)
	local resolved = engine.resolveSelectionsForAttr(selections or shared.selections, 'color', useTricks)
	local n = #resolved
	if n == 0 or not colors or #colors == 0 then return end

	local cList = {}
	for _, rawC in ipairs(colors) do
		table.insert(cList, typeof(rawC) == 'Color3' and rawC or Color3.fromRGB(rawC[1], rawC[2], rawC[3]))
	end
	local numC = #cList
	for i, u in resolved do
		local c
		if numC == 1 then
			c = cList[1]
		elseif mode == 'pair' then
			local isPixel = u.module ~= 'main' or (u.modDef and u.modDef.count == 'parts')
			local grpIdx = isPixel and math.ceil(i / 2) or i
			c = cList[((grpIdx - 1) % numC) + 1]
		elseif mode == 'odd' then
			c = cList[((i - 1) % numC) + 1]
		elseif mode == 'even' then
			c = cList[(i % numC) + 1]
		elseif mode == 'half' or mode == 'blocks' then
			local blk = math.clamp(math.ceil((i / math.max(1, n)) * numC), 1, numC)
			c = cList[blk]
		else

			local t = n > 1 and ((i - 1) / (n - 1)) or 0
			local scaled = t * (numC - 1)
			local idxA = math.clamp(math.floor(scaled) + 1, 1, numC)
			local idxB = math.clamp(idxA + 1, 1, numC)
			c = cList[idxA]:Lerp(cList[idxB], scaled - (idxA - 1))
		end
		local startDelay, dur = 0, 0
		if not shared.blindMode then
			startDelay, dur = getSweepTimingForIndex(i, n)
		end
		u.progOverride = u.progOverride or {}
		u.progOverride.red = true
		u.progOverride.green = true
		u.progOverride.blue = true
		u.progOverride.hue = true
		u.progOverride.saturation = true
		if dur > 0.01 or startDelay > 0.005 then
			activeAttrTweens[u] = activeAttrTweens[u] or {}
			activeAttrTweens[u].red   = {from = u.base.red   or 100, to = c.R * 100, elapsed = -startDelay, duration = math.max(0.01, dur)}
			activeAttrTweens[u].green = {from = u.base.green or 100, to = c.G * 100, elapsed = -startDelay, duration = math.max(0.01, dur)}
			activeAttrTweens[u].blue  = {from = u.base.blue  or 100, to = c.B * 100, elapsed = -startDelay, duration = math.max(0.01, dur)}
		else
			if activeAttrTweens[u] then
				activeAttrTweens[u].red = nil; activeAttrTweens[u].green = nil; activeAttrTweens[u].blue = nil
			end
			u.base.red = c.R * 100
			u.base.green = c.G * 100
			u.base.blue = c.B * 100
			local h, s = c:ToHSV()
			u.base.hue = h * 100
			u.base.saturation = s * 100
			engine.refreshUnit(u)
		end
	end

	shared.emit('attrChanged', 'color')
	shared.emit('colorPresetApplied', colors, mode)
	if sync ~= false and not shared.blindMode then
		shared.sendAction('attr', {
			selections = selections or shared.selections,
			colorPreset = colors,
			mode = mode,
		})
		shared.emit('recordEvent', {
			kind = 'color',
			colors = common.deepCopy(colors),
			mode = mode or 'align',
			selections = common.deepCopy(selections or shared.selections),
		})
	end
end

function engine.getDefaultAttrValue(attrName)
	return defaultAttrValues[attrName] or 0
end

function engine.getAttrRange(fixtureName, modName, attrName)
	local list = engine.getUnits(fixtureName, modName)
	if list[1] then
		return resolveAttrRange(list[1], attrName)
	end
	return 0, 100
end

function engine.clearEffectChannels()
	for _, u in unitById do
		if next(u.fxAbs) ~= nil then table.clear(u.fxAbs) end
		if next(u.fxRel) ~= nil then table.clear(u.fxRel) end
		if u.laserFx ~= nil then u.laserFx = nil end
	end
end

function engine.resolveLaserBeamUnits(selections)
	local raw = engine.resolveSelections((selections and #selections > 0) and selections or shared.selections, false)
	local out = {}
	local seen = {}
	local modelOrder = {}
	local modelCount = 0

	local function addBeamUnit(cu)
		if seen[cu] or not cu or cu.fixture ~= 'laser' then return end
		if cu.module ~= 'flat' and cu.module ~= 'round' then return end
		seen[cu] = true
		if cu.model and not modelOrder[cu.model] then
			modelCount += 1
			modelOrder[cu.model] = modelCount
		end
		table.insert(out, {
			unit = cu,
			model = cu.model,
			modelIdx = (cu.model and modelOrder[cu.model]) or 1,
			modName = cu.module,
			beamIdx = (cu.beamRef and tonumber(cu.beamRef.Name)) or 1,
			totalBeams = (cu.module == 'round') and 16 or (cu.laserTotalBeams or 32),
		})
	end

	for _, u in raw do
		if u.fixture == 'laser' then
			if u.module == 'main' and units.laser then

				for _, cu in (units.laser.flat or {}) do
					if cu.model == u.model then
						addBeamUnit(cu)
					end
				end
			else
				addBeamUnit(u)
			end
		end
	end

	return out, modelCount
end

function engine.writeEffectChannel(unit, attrName, val, isRelative)

	if unit.stompAttr and (unit.stompAttr['*'] or unit.stompAttr[attrName] or (attrName == 'hue' and (unit.stompAttr.color or unit.stompAttr.red))) then
		return
	end
	if attrName == 'hue' then
		local sat = (unit.base.saturation and unit.base.saturation > 0.5) and math.clamp(unit.base.saturation / 100, 0, 1) or 1
		local h = (val % 100) / 100
		local c = Color3.fromHSV(h, sat, 1)
		if isRelative then
			local baseH = ((unit.base.hue or 0) + val) % 100
			c = Color3.fromHSV(baseH / 100, sat, 1)
		end
		unit.fxAbs.red = c.R * 100
		unit.fxAbs.green = c.G * 100
		unit.fxAbs.blue = c.B * 100
		return
	end
	if isRelative then
		unit.fxRel[attrName] = (unit.fxRel[attrName] or 0) + val
	else
		unit.fxAbs[attrName] = val
	end
end

function engine.writeStepChannel(unit, attrName, val)
	if val == nil then
		unit.stepVal[attrName] = nil
		if attrName == 'hue' then
			unit.stepVal.red = nil
			unit.stepVal.green = nil
			unit.stepVal.blue = nil
		end
	elseif attrName == 'hue' then
		local sat = (unit.base.saturation and unit.base.saturation > 0.5) and math.clamp(unit.base.saturation / 100, 0, 1) or 1
		local c = Color3.fromHSV((val % 100) / 100, sat, 1)
		unit.stepVal.red = c.R * 100
		unit.stepVal.green = c.G * 100
		unit.stepVal.blue = c.B * 100
	else
		unit.stepVal[attrName] = val
	end
	engine.refreshUnit(unit)
end

function engine.getSelectionAvgAttr(selections, attrName)
	local resolved = engine.resolveSelectionsForAttr(selections or shared.selections, attrName, false)
	if #resolved == 0 then return nil end
	local sum = 0
	for _, u in resolved do
		local v = (u.base[attrName] ~= nil and u.base[attrName] or (defaultAttrValues[attrName] or 0))
		if u.pbVal and u.pbVal[attrName] ~= nil and not (u.progOverride and u.progOverride[attrName]) then
			if attrName == 'dim' then
				v = math.max(v, u.pbVal.dim)
			else
				v = u.pbVal[attrName]
			end
		end
		sum += v
	end
	return sum / #resolved
end

local function resolveMotorUnit(u)
	if u.motors.pan or u.motors.tilt or u.motors.spin then
		return u
	end
	local mainList = units[u.fixture] and units[u.fixture].main
	if mainList then
		for _, mu in mainList do
			if mu.model == u.model and (mu.motors.pan or mu.motors.tilt or mu.motors.spin) then
				return mu
			end
		end
	end
	return nil
end

function engine.capturePositionSnapshot(selections)
	local resolved = engine.resolveSelections(selections or shared.selections, false)
	local snapshot = {}
	local count = 0
	for _, u in resolved do
		local mu = resolveMotorUnit(u)
		if mu and not snapshot[mu.uid] then
			local pose = {}
			local hasAny = false
			for _, axis in {'pan', 'tilt', 'spin'} do
				if mu.motors[axis] then
					pose[axis] = engine.getEffectiveValue(mu, axis)
					hasAny = true
				end
			end
			if hasAny then
				snapshot[mu.uid] = pose
				count += 1
			end
		elseif u.modDef and u.modDef.attributes and u.modDef.attributes.height and not snapshot[u.uid] then
			snapshot[u.uid] = {height = engine.getEffectiveValue(u, 'height')}
			count += 1
		end
	end
	return snapshot, count
end

function engine.recallPositionPreset(slotKey, slotData, sync)
	if not slotData or type(slotData.positions) ~= 'table' then return end
	local duration = math.max(0, tonumber(slotData.fade) or 0.5)

	if shared.activePositions then
		table.clear(shared.activePositions)
		if slotKey then
			shared.activePositions[slotKey] = true
		end
	end

	local touchedHeight = false
	for uid, pose in slotData.positions do
		local u = unitById[uid]
		if u then
			if duration <= 0.02 then
				u.posTweenActive = nil
				activePosTweens[u] = nil
				for axis, targetVal in pose do
					local lo, hi = resolveAttrRange(u, axis)
					u.base[axis] = math.clamp(targetVal, lo, hi)
					u.progOverride = u.progOverride or {}
					u.progOverride[axis] = true
					if axis == 'height' then touchedHeight = true end
				end
				engine.refreshUnit(u)
			else
				local startVals = {}
				local targetVals = {}
				for axis, targetVal in pose do
					local lo, hi = resolveAttrRange(u, axis)
					local curVal = u.motorAngle[axis] and math.deg(u.motorAngle[axis]) or (u.base[axis] or 0)
					startVals[axis] = math.clamp(curVal, lo, hi)
					targetVals[axis] = math.clamp(targetVal, lo, hi)
					u.progOverride = u.progOverride or {}
					u.progOverride[axis] = true
				end
				u.posTweenActive = true
				activePosTweens[u] = {
					start = startVals,
					target = targetVals,
					elapsed = 0,
					duration = duration,
				}
			end
		end
	end

	if touchedHeight then
		engine.flushHoistOffsets(true)
	end
	shared.emit('positionStateChanged', slotKey)
	shared.emit('attrChanged', 'pan')
	if sync ~= false then
		shared.sendAction('position', {key = slotKey, data = slotData})
		shared.emit('recordEvent', {
			kind = 'position',
			key = slotKey,
			data = common.deepCopy(slotData),
		})
	end
end

function engine.applyBeamTexturePreset(selections, texDef, sync, slotKey)
	if type(texDef) ~= 'table' then return 0 end
	local sels = (selections and #selections > 0) and selections or shared.selections
	local resolved = engine.resolveSelections(sels, false)
	if #resolved == 0 then return 0 end

	local seenBeams = {}
	local appliedCount = 0
	local modeVal = Enum.TextureMode.Wrap
	if tostring(texDef.mode) == 'Static' then
		modeVal = Enum.TextureMode.Static
	elseif tostring(texDef.mode) == 'Stretch' then
		modeVal = Enum.TextureMode.Stretch
	end

	local texStr = tostring(texDef.tex or '')
	local httpId = texStr:match('asset/%?id=(%d+)')
	if httpId then
		texStr = 'rbxassetid://' .. httpId
	elseif texStr ~= '' and tonumber(texStr) then
		texStr = 'rbxassetid://' .. texStr
	end

	local isBaseBeam = (texDef.name == 'Default (Base Beam)')
	local function patchBeam(bm)
		if seenBeams[bm] then return end
		seenBeams[bm] = true
		if isBaseBeam or texStr == '' then
			bm:SetAttribute('BlurTexId', nil)
			if isBaseBeam then bm.Texture = '' end
		else
			bm:SetAttribute('BlurTexId', texStr)
			bm.Texture = texStr
		end
		bm.TextureMode = modeVal
		if texDef.spd ~= nil then bm.TextureSpeed = tonumber(texDef.spd) or bm.TextureSpeed end
		if texDef.bright ~= nil then
			local bVal = tonumber(texDef.bright) or bm.Brightness
			bm.Brightness = bVal
			bm:SetAttribute('BlurTexBright', bVal)
		else
			bm:SetAttribute('BlurTexBright', nil)
		end
		if texDef.le ~= nil then
			local leVal = math.clamp(tonumber(texDef.le) or 0, 0, 1)
			bm.LightEmission = leVal
			bm:SetAttribute('BlurTexLE', leVal)
		else
			bm:SetAttribute('BlurTexLE', nil)
		end
		if texDef.li ~= nil then bm.LightInfluence = math.clamp(tonumber(texDef.li) or 0, 0, 1) end
		if texDef.transparency ~= nil then
			local tVal = math.clamp(tonumber(texDef.transparency) or 0, 0, 1)
			bm:SetAttribute('BlurTexTrans', tVal)
			bm.Transparency = NumberSequence.new(tVal, 1)
		else
			bm:SetAttribute('BlurTexTrans', nil)
		end
		if texDef.faceCamera == true then bm.FaceCamera = true end
		if texDef.width ~= nil then
			local w = math.max(0.05, tonumber(texDef.width) or 1)
			bm.Width0 = w
			bm.Width1 = w
			bm:SetAttribute('BlurTexWidth', w)
		else
			bm:SetAttribute('BlurTexWidth', nil)
		end
		appliedCount += 1
	end

	local scannedModels = {}
	for _, u in resolved do
		if u.gsOptics then
			u.gsOptics.customTex = isBaseBeam and nil or table.clone(texDef)
			local tStr = isBaseBeam and GS_SHAFT_TEX or texStr
			local tMode = isBaseBeam and Enum.TextureMode.Stretch or modeVal
			local tSpd = isBaseBeam and 0 or (tonumber(texDef.spd) or 0)
			for _, bm in u.gsOptics.cone do
				bm.Texture = tStr; bm.TextureMode = tMode; bm.TextureSpeed = tSpd
				bm.LightEmission = tonumber(texDef.le) or 1; bm.LightInfluence = 0
				if texDef.faceCamera == true then bm.FaceCamera = true end
			end
			for _, ry in u.gsOptics.rays do
				ry.beam.Texture = tStr; ry.beam.TextureMode = tMode; ry.beam.TextureSpeed = tSpd
				ry.beam.LightEmission = tonumber(texDef.le) or 1; ry.beam.LightInfluence = 0
				if texDef.faceCamera == true then ry.beam.FaceCamera = true end
			end
			appliedCount += 1
		end
		for _, bm in u.beams do patchBeam(bm) end
		for _, bm in u.zoomBeams do patchBeam(bm) end
		local scanRoot = u.root or u.model
		if scanRoot and not scannedModels[scanRoot] then
			scannedModels[scanRoot] = true
			for _, desc in scanRoot:GetDescendants() do
				if desc:IsA('Beam') then
					patchBeam(desc)
				end
			end
		end
	end

	if slotKey then
		shared.activeTextureSlot = slotKey
	end
	shared.emit('textureStateChanged', slotKey)
	if sync ~= false and appliedCount > 0 then
		shared.sendAddonAction('beamTexture', {
			selections = sels,
			texDef = texDef,
			slotKey = slotKey,
		})
		shared.emit('recordEvent', {
			kind = 'texture',
			key = slotKey,
			texDef = common.deepCopy(texDef),
			selections = common.deepCopy(sels),
		})
	end
	return appliedCount
end

function engine.captureAllBaseSnapshot()
	local snap = {}
	for uid, u in unitById do
		snap[uid] = table.clone(u.base)
	end
	return snap
end

function engine.applyBaseSnapshot(snap, sync)
	if type(snap) ~= 'table' then return end
	for uid, baseTbl in snap do
		local u = unitById[uid]
		if u and type(baseTbl) == 'table' then
			u.posTweenActive = nil
			activePosTweens[u] = nil
			for k, v in baseTbl do
				u.base[k] = v
			end
			engine.refreshUnit(u)
		end
	end
	shared.emit('attrChanged', nil)
	if sync ~= false then
		shared.sendAction('baseSnapshot', snap)
	end
end

function engine.locateSelections(selections, sync)
	local sels = selections or shared.selections
	if not sels or #sels == 0 then return end
	if sync ~= false then
		shared.pushUndo({
			kind = 'fixtures',
			label = 'locate',
			data = engine.captureAllBaseSnapshot(),
		})
	end
	local raw = engine.resolveSelections(sels, false)
	local seen = {}
	local function locateUnit(u)
		if seen[u] then return end
		seen[u] = true
		u.posTweenActive = nil
		activePosTweens[u] = nil
		local attrs = u.modDef and u.modDef.attributes or {}
		u.progOverride = u.progOverride or {}
		if attrs.dim then u.base.dim = 100; u.progOverride.dim = true end
		if attrs.shutter then u.base.shutter = 100; u.progOverride.shutter = true end
		if attrs.color then
			u.base.red = 100
			u.base.green = 100
			u.base.blue = 100
			u.base.hue = 0
			u.base.saturation = 0
			u.progOverride.red = true
			u.progOverride.green = true
			u.progOverride.blue = true
			u.progOverride.hue = true
			u.progOverride.saturation = true
		end
		if attrs.pan then u.base.pan = 0; u.progOverride.pan = true end
		if attrs.tilt then u.base.tilt = 0; u.progOverride.tilt = true end
		if attrs.spin then u.base.spin = 0; u.progOverride.spin = true end
		if attrs.zoom then
			u.base.zoom = (attrs.zoom.default) or defaultAttrValues.zoom or 25
			u.progOverride.zoom = true
		end
		if attrs.iris then u.base.iris = 100; u.progOverride.iris = true end
		if attrs.gobo then u.base.gobo = 0; u.progOverride.gobo = true end
		if attrs['gobo spin'] then u.base['gobo spin'] = 0; u.progOverride['gobo spin'] = true end
		if attrs.wheel then u.base.wheel = 0; u.progOverride.wheel = true end
		engine.refreshUnit(u)
	end
	for _, u in raw do
		locateUnit(u)
		if u.module == 'main' and units[u.fixture] then
			local primaryMod = u.modDef and u.modDef.primaryChildModule
			for _, childMod in getChildModuleNames(u.fixture, primaryMod) do
				for _, cu in units[u.fixture][childMod] do
					if cu.model == u.model then
						locateUnit(cu)
					end
				end
			end
		end
		if u.module ~= 'main' and units[u.fixture] and units[u.fixture].main then
			for _, mu in units[u.fixture].main do
				if mu.model == u.model then
					locateUnit(mu)
				end
			end
		end
	end
	shared.emit('attrChanged', nil)
	if sync ~= false then
		shared.sendAction('locate', {selections = sels})
	end
end

function engine.getFixtureTypes()
	local seen = {}
	local out = {}
	for _, u in unitById do
		local key = `{u.fixture}:{u.module}`
		if not seen[key] then
			seen[key] = true
			table.insert(out, key)
		end
	end
	table.sort(out)
	return out
end

function engine.recomputeGroupTypeMasters()
	local hadMasters = false
	for _, u in unitById do
		if u.groupMasterScale and next(u.groupMasterScale) ~= nil then hadMasters = true; table.clear(u.groupMasterScale) elseif not u.groupMasterScale then u.groupMasterScale = {} end
		if u.groupMasterVal and next(u.groupMasterVal) ~= nil then hadMasters = true; table.clear(u.groupMasterVal) elseif not u.groupMasterVal then u.groupMasterVal = {} end
	end
	local hasGM = type(shared.groupMasters) == 'table' and next(shared.groupMasters) ~= nil
	local hasTM = type(shared.typeMasters) == 'table' and next(shared.typeMasters) ~= nil
	if not hadMasters and not hasGM and not hasTM then
		return
	end

	local function applyMasterToUnit(u, attr, val, norm)
		if attr == 'dim' then
			u.groupMasterScale.dim = (u.groupMasterScale.dim or 1) * math.clamp(norm, 0, 1)
		else
			u.groupMasterVal[attr] = val
		end
	end

	local function applyWithChildren(u, attr, val, norm, visited)
		if visited[u] then return end
		visited[u] = true
		applyMasterToUnit(u, attr, val, norm)
		if u.module == 'main' and units[u.fixture] then
			local primaryMod = u.modDef and u.modDef.primaryChildModule
			for _, childMod in getChildModuleNames(u.fixture, primaryMod) do
				for _, cu in units[u.fixture][childMod] do
					if cu.model == u.model and not visited[cu] then
						visited[cu] = true
						applyMasterToUnit(cu, attr, val, norm)
					end
				end
			end
		end
	end

	if type(shared.groupMasters) == 'table' then
		for _, gm in shared.groupMasters do
			local sels = shared.resolveGroupSelections and shared.resolveGroupSelections(gm.targetGroup) or {}
			if #sels > 0 then
				local resolved = engine.resolveSelections(sels, false)
				local visited = {}
				for _, u in resolved do
					applyWithChildren(u, gm.targetAttr or 'dim', gm.val, gm.norm, visited)
				end
			end
		end
	end

	if type(shared.typeMasters) == 'table' then
		for _, tm in shared.typeMasters do
			local target = tostring(tm.targetType or '')
			if #target > 0 then
				local visited = {}
				for _, u in unitById do
					if (`{u.fixture}:{u.module}` == target) or (u.fixture == target) then
						applyWithChildren(u, tm.targetAttr or 'dim', tm.val, tm.norm, visited)
					end
				end
			end
		end
	end

	if engine._requestRefreshAll then engine._requestRefreshAll() else engine.refreshAll() end
end

function engine.releaseCapturedLookFromProgrammer(look)
	if type(look) ~= 'table' then return end
	for uid, entry in look do
		local u = unitById[uid]
		if u and type(entry) == 'table' then
			for attrName in entry do
				if u.progOverride then u.progOverride[attrName] = nil end
				local aDef = u.modDef and u.modDef.attributes and u.modDef.attributes[attrName]
				local defVal = (aDef and aDef.default) or defaultAttrValues[attrName] or 0
				u.base[attrName] = defVal
			end
		end
	end
	engine.recomputePlaybacks(false)
end

local STORE_ATTR_GROUPS = {
	dimmer   = {dim = true, shutter = true},
	position = {pan = true, tilt = true, height = true},
	color    = {red = true, green = true, blue = true, hue = true, saturation = true},
	gobo     = {gobo = true, ['gobo spin'] = true, wheel = true},
	beam     = {zoom = true, iris = true, focus = true, frost = true, prism = true},
}

local function isAttrAllowedByMask(u, attrKey, opts)
	if type(opts) ~= 'table' then return true end
	if opts.activeOnly == true then
		local prog = u.progOverride
		if not (prog and prog[attrKey]) then
			if not ((attrKey == 'red' or attrKey == 'green' or attrKey == 'blue') and prog and (prog.red or prog.green or prog.blue or prog.hue or prog.saturation)) then
				return false
			end
		end
	end
	if type(opts.groups) == 'table' and next(opts.groups) ~= nil then
		local matchedAny = false
		for grpName, enabled in opts.groups do
			if enabled and STORE_ATTR_GROUPS[grpName] and STORE_ATTR_GROUPS[grpName][attrKey] then
				matchedAny = true
				break
			end
		end
		if not matchedAny then return false end
	end
	return true
end

function engine.captureLiveLook(selections, opts, existingLook)
	local mode = (type(opts) == 'table' and opts.mode) or 'overwrite'
	local look = {}
	if (mode == 'merge' or mode == 'remove') and type(existingLook) == 'table' then
		for uid, entry in existingLook do
			if type(entry) == 'table' then
				local cp = {}
				for k, v in entry do cp[k] = v end
				look[uid] = cp
			end
		end
	end

	local count = 0
	local targetUnits = {}
	if selections and #selections > 0 then
		local raw = engine.resolveSelections(selections, false)
		local seen = {}
		local function addU(u)
			if not seen[u] then
				seen[u] = true
				table.insert(targetUnits, u)
			end
		end
		for _, u in raw do
			addU(u)
			if u.module == 'main' and units[u.fixture] then
				local primaryMod = u.modDef and u.modDef.primaryChildModule
				for _, childMod in getChildModuleNames(u.fixture, primaryMod) do
					for _, cu in units[u.fixture][childMod] do
						if cu.model == u.model then addU(cu) end
					end
				end
			end
			if u.module ~= 'main' and units[u.fixture] and units[u.fixture].main then
				for _, mu in units[u.fixture].main do
					if mu.model == u.model then addU(mu) end
				end
			end
		end
	else
		for _, u in unitById do
			if (engine.getEffectiveValue(u, 'dim') or 0) > 0.5 or (type(opts) == 'table' and opts.activeOnly and u.progOverride and next(u.progOverride) ~= nil) then
				table.insert(targetUnits, u)
			end
		end
	end

	local function trySet(u, entry, attrKey)
		if isAttrAllowedByMask(u, attrKey, opts) then
			entry[attrKey] = engine.getEffectiveValue(u, attrKey)
		end
	end

	for _, u in targetUnits do
		if mode == 'remove' then
			local cur = look[u.uid]
			if type(cur) == 'table' then
				local removedAny = false
				for attrKey in table.clone(cur) do
					if isAttrAllowedByMask(u, attrKey, opts) then
						cur[attrKey] = nil
						removedAny = true
					end
				end
				if next(cur) == nil then look[u.uid] = nil end
				if removedAny then count += 1 end
			end
		else
			local entry = (mode == 'merge' and type(look[u.uid]) == 'table') and look[u.uid] or {}
			local attrs = u.modDef and u.modDef.attributes or {}
			local beforeCnt = 0
			for _ in entry do beforeCnt += 1 end
			if attrs.dim then trySet(u, entry, 'dim') end
			if attrs.shutter then trySet(u, entry, 'shutter') end
			if attrs.color then
				trySet(u, entry, 'red')
				trySet(u, entry, 'green')
				trySet(u, entry, 'blue')
			end
			if attrs.zoom then trySet(u, entry, 'zoom') end
			if attrs.iris then trySet(u, entry, 'iris') end
			if attrs.gobo then trySet(u, entry, 'gobo') end
			if attrs['gobo spin'] then trySet(u, entry, 'gobo spin') end
			if attrs.wheel then trySet(u, entry, 'wheel') end
			if attrs.pan then trySet(u, entry, 'pan') end
			if attrs.tilt then trySet(u, entry, 'tilt') end
			if attrs.height then trySet(u, entry, 'height') end
			if next(entry) ~= nil then
				look[u.uid] = entry
				count += 1
			elseif beforeCnt == 0 then
				look[u.uid] = nil
			end
		end
	end
	return look, count
end

function engine.triggerPlaybackFade(pbKey, fromLevel, targetLevel, duration)
	duration = math.clamp(tonumber(duration) or 0, 0, 10)
	if duration <= 0.005 then
		if shared.playbackFadeState then shared.playbackFadeState[pbKey] = nil end
		return
	end
	shared.playbackFadeState = shared.playbackFadeState or {}
	local cur = fromLevel
	if shared.playbackFadeState[pbKey] and shared.playbackFadeState[pbKey].cur ~= nil then
		cur = shared.playbackFadeState[pbKey].cur
	end
	shared.playbackFadeState[pbKey] = {
		from = cur,
		cur = cur,
		target = targetLevel,
		elapsed = 0,
		dur = duration,
	}
end

function engine.getAllUnits()
	local out = {}
	for _, u in unitById do
		table.insert(out, u)
	end
	table.sort(out, function(a, b)
		if a.fixture ~= b.fixture then return a.fixture < b.fixture end
		if a.module ~= b.module then return a.module < b.module end
		return (a.index or 0) < (b.index or 0)
	end)
	return out
end

function engine.getEffectiveValueWithSource(unit, attrName)
	local val = engine.getEffectiveValue(unit, attrName)
	if unit.parked and unit.parked[attrName] ~= nil then
		return val, 'PK', 'Parked'
	end
	if shared.blackout and attrName == 'dim' then
		return 0, 'BLK', 'Blackout'
	end
	if unit.highlightOn and (attrName == 'dim' or attrName == 'shutter') then
		return 100, 'HLT', 'Highlight'
	end
	if unit.followOverride and unit.followOverride[attrName] ~= nil then
		return val, 'FLW', 'Follow'
	end
	local pbTier = unit.pbTier and unit.pbTier[attrName] or 0
	local pbInfo = unit.pbMeta and unit.pbMeta[attrName]
	if pbTier == 4 and unit.pbVal and unit.pbVal[attrName] ~= nil then
		return val, 'SUP', (pbInfo and pbInfo.slotName) or 'Super PB'
	end
	local hasProg = (unit.progOverride and unit.progOverride[attrName]) == true
	if hasProg and shared.freezeMode then
		return val, 'PRG', shared.blindMode and 'Blind+Freeze' or 'Freeze'
	end
	if unit.stompAttr and unit.stompAttr[attrName] then
		return val, 'STM', 'Stomped'
	end
	if (unit.fxAbs and unit.fxAbs[attrName] ~= nil) or (unit.fxRel and unit.fxRel[attrName] ~= nil and math.abs(unit.fxRel[attrName]) > 0.001) then
		return val, 'FX', 'Effect'
	end
	if pbTier == 3 and unit.pbVal and unit.pbVal[attrName] ~= nil then
		return val, 'PB', (pbInfo and pbInfo.slotName) or 'High PB'
	end
	if unit.stepVal and unit.stepVal[attrName] ~= nil then
		return val, 'STP', 'Step'
	end
	if pbTier > 0 and unit.pbVal and unit.pbVal[attrName] ~= nil and not hasProg then
		return val, 'PB', (pbInfo and pbInfo.slotName) or 'Playback'
	end
	if hasProg then
		return val, 'PRG', shared.blindMode and 'Blind' or 'Programmer'
	end
	return val, 'BASE', 'Base'
end

function engine.applyMatricksToUnits(unitsList, matricks)
	if type(unitsList) ~= 'table' or #unitsList == 0 then return {} end
	local work = table.clone(unitsList)
	if type(matricks) ~= 'table' then return work end

	local ord = tostring(matricks.order or 'normal')
	if ord == 'reverse' then
		local rev = {}
		for i = #work, 1, -1 do table.insert(rev, work[i]) end
		work = rev
	elseif ord == 'shuffle' then
		local rng = Random.new(tonumber(matricks.shuffleSeed) or 1042)
		for i = #work, 2, -1 do
			local j = rng:NextInteger(1, i)
			work[i], work[j] = work[j], work[i]
		end
	elseif ord == 'x' or ord == 'y' or ord == 'z' or ord == 'radial' then
		local function axisKey(u)
			local gp = u.gridPos or {x = 0.5, y = 0.5, z = 0.5}
			if ord == 'x' then return gp.x end
			if ord == 'y' then return gp.y end
			if ord == 'z' then return gp.z end
			local dx, dy, dz = gp.x - 0.5, gp.y - 0.5, gp.z - 0.5
			return math.sqrt(dx * dx + dy * dy + dz * dz)
		end
		table.sort(work, function(a, b) return axisKey(a) < axisKey(b) end)
	end

	local interleave = math.max(1, math.floor(tonumber(matricks.interleave) or 1))
	local offset = math.clamp(math.floor(tonumber(matricks.interleaveOffset) or 1), 1, interleave)
	if interleave > 1 then
		local filtered = {}
		for i, u in ipairs(work) do
			if ((i - 1) % interleave) + 1 == offset then
				table.insert(filtered, u)
			end
		end
		work = filtered
	end
	return work
end

function engine.evaluateRecipesToLook(recipes, fallbackLook)
	local look = {}
	if type(fallbackLook) == 'table' then
		for uid, entry in fallbackLook do
			if type(entry) == 'table' then
				local cp = {}
				for k, v in entry do cp[k] = v end
				look[uid] = cp
			end
		end
	end
	if type(recipes) ~= 'table' or #recipes == 0 then return look end

	for _, rec in ipairs(recipes) do
		if type(rec) == 'table' and rec.group then
			local sels = shared.resolveGroupSelections and shared.resolveGroupSelections(rec.group) or {}
			local resolved = engine.resolveSelections(sels, false)
			local mat = rec.matricks
			if type(mat) == 'string' and shared.isSlotPath and shared.isSlotPath(mat) then
				local ref = shared.findSlotByPath(mat)
				mat = ref and ref.slot or nil
			end
			if type(mat) == 'table' then
				resolved = engine.applyMatricksToUnits(resolved, mat)
			end
			local presets = rec.presets or {}
			for _, u in ipairs(resolved) do
				local entry = look[u.uid] or {}
				for pKind, pPath in presets do
					if type(pPath) == 'string' and shared.isSlotPath and shared.isSlotPath(pPath) then
						local ref = shared.findSlotByPath(pPath)
						if ref and ref.slot then
							local scoped = shared.resolvePresetForUnit and shared.resolvePresetForUnit(ref.slot, u)
							if type(scoped) == 'table' then
								for ak, av in scoped do entry[ak] = av end
							elseif ref.kind == 'color' and type(ref.slot.colors) == 'table' and ref.slot.colors[1] then
								local c = ref.slot.colors[1]
								entry.red = math.clamp((tonumber(c[1]) or 255) / 2.55, 0, 100)
								entry.green = math.clamp((tonumber(c[2]) or 255) / 2.55, 0, 100)
								entry.blue = math.clamp((tonumber(c[3]) or 255) / 2.55, 0, 100)
							elseif ref.kind == 'intensity' and ref.slot.value ~= nil then
								entry.dim = tonumber(ref.slot.value) or 100
							elseif ref.kind == 'iris' and ref.slot.value ~= nil then
								entry.iris = tonumber(ref.slot.value) or 50
							elseif ref.kind == 'position' and type(ref.slot.positions) == 'table' then
								local pData = ref.slot.positions[u.fixtureId or u.uid] or ref.slot.positions[u.uid]
								if type(pData) == 'table' then
									if pData.pan ~= nil then entry.pan = pData.pan end
									if pData.tilt ~= nil then entry.tilt = pData.tilt end
								end
							end
						end
					end
				end
				if next(entry) ~= nil then
					look[u.uid] = entry
				end
			end
		end
	end
	return look
end

local function resolvePlaybackEffectiveLook(slot)
	if type(slot.cues) == 'table' and #slot.cues > 0 then
		local activeIdx = math.clamp(tonumber(slot.activeCue) or 1, 1, #slot.cues)
		local tracking = (slot.tracking ~= false)
		local merged = {}
		local startIdx = tracking and 1 or activeIdx
		for ci = startIdx, activeIdx do
			local cue = slot.cues[ci]
			if type(cue) == 'table' then
				local cueLook = engine.evaluateRecipesToLook(cue.recipes, cue.look)
				for uid, entry in cueLook do
					merged[uid] = merged[uid] or {}
					for ak, av in entry do
						merged[uid][ak] = av
					end
				end
			end
		end
		return merged
	end
	return engine.evaluateRecipesToLook(slot.recipes, slot.look)
end

local function executeCueCmd(cmdStr)
	if type(cmdStr) ~= 'string' then return end
	local clean = cmdStr:match('^%s*(.-)%s*$')
	if #clean == 0 then return end
	local macroName = clean:match('^[Mm]acro:(.+)$')
	if macroName then
		local mods = script.Parent
		local okM, macrosMod = pcall(require, mods:FindFirstChild('MacrosEngine'))
		if okM and macrosMod and macrosMod.runByName then
			macrosMod.runByName(macroName:match('^%s*(.-)%s*$'))
		end
		return
	end
	local spdName, spdOp = clean:match('^[Ss]peed:([^%s]+)%s+(%S+)$')
	if spdName and spdOp then
		local opLow = string.lower(spdOp)
		local map = {pause = 'pause', x2 = 'double', double = 'double', ['/2'] = 'half', half = 'half', ['1x'] = 'reset', reset = 'reset'}
		local realOp = map[opLow]
		if realOp then
			shared.iterAllWindows(function(w)
				if w.kind == 'fader' and w.slots then
					for sk, s in w.slots do
						if s and s.master == 'speed' and string.lower(tostring(s.name or '')) == string.lower(spdName) then
							shared.setSpeedmasterControl(w, sk, realOp, true)
							return false
						end
					end
				end
			end)
		end
	end
end

function engine.cueStackLoad(win, slotKey, cueIdx)
	local slot = win and win.slots and win.slots[slotKey]
	if not slot or type(slot.cues) ~= 'table' or #slot.cues == 0 then return end
	slot.loadedCue = math.clamp(math.floor(tonumber(cueIdx) or 1), 1, #slot.cues)
	shared.emit('playbackChanged', `{win.id}:{slotKey}`, false)
end

function engine.cueStackGo(win, slotKey, dir, gotoIdx)
	local slot = win and win.slots and win.slots[slotKey]
	if not slot or type(slot.cues) ~= 'table' or #slot.cues == 0 then return end
	local nCues = #slot.cues
	local pbKey = `{win.id}:{slotKey}`

	shared.cueStackTokens = shared.cueStackTokens or {}
	local tok = (shared.cueStackTokens[pbKey] or 0) + 1
	shared.cueStackTokens[pbKey] = tok

	local nextIdx
	if gotoIdx ~= nil then
		nextIdx = math.clamp(math.floor(tonumber(gotoIdx) or 1), 1, nCues)
	elseif dir == 1 and slot.loadedCue then
		nextIdx = math.clamp(tonumber(slot.loadedCue) or 1, 1, nCues)
		slot.loadedCue = nil
	else
		local cur = tonumber(slot.activeCue) or 0
		nextIdx = cur + (dir or 1)
		if nextIdx > nCues then
			nextIdx = (slot.wrap == true) and 1 or nCues
		elseif nextIdx < 1 then
			nextIdx = (slot.wrap == true) and nCues or 1
		end
	end

	slot.activeCue = nextIdx
	slot.loadedCue = nil

	local curVal = shared.faderValues[pbKey]
	if curVal == nil then curVal = tonumber(slot.value) or 0 end
	if curVal <= 0.5 then
		slot.value = 100
		shared.faderValues[pbKey] = 100
		shared.emit('faderChanged', pbKey, 100)
	end
	shared.playbackActivatedAt[pbKey] = os.clock()

	local cue = slot.cues[nextIdx]
	local fadeSec = math.max(0, tonumber(cue and cue.fade) or 0)
	local delaySec = math.max(0, tonumber(cue and cue.delay) or 0)
	if fadeSec > 0.005 then
		engine.triggerPlaybackFade(pbKey, 0.01, 1, fadeSec)
	end
	if cue and cue.cmd and #tostring(cue.cmd) > 0 then
		executeCueCmd(cue.cmd)
	end

	if cue and (cue.trigType == 'follow' or cue.trigType == 'time') then
		local waitDur = (cue.trigType == 'time')
			and math.max(0.05, tonumber(cue.trigTime) or 1)
			or math.max(0.05, fadeSec + delaySec + (tonumber(cue.trigTime) or 0))
		task.delay(waitDur, function()
			if shared.cueStackTokens and shared.cueStackTokens[pbKey] == tok then
				local liveVal = shared.faderValues[pbKey]
				if liveVal == nil then liveVal = tonumber(slot.value) or 0 end
				if liveVal > 0.5 then
					engine.cueStackGo(win, slotKey, 1, nil)
				end
			end
		end)
	end

	engine.recomputePlaybacks(true)
	shared.emit('playbackChanged', pbKey, false)
end

function engine.cueStackStoreCue(win, slotKey, opts)
	local slot = win and win.slots and win.slots[slotKey]
	if not slot then return nil, 0 end
	slot.cues = slot.cues or {}
	if #slot.cues == 0 and type(slot.look) == 'table' and next(slot.look) ~= nil then
		table.insert(slot.cues, {num = 1, name = 'Cue 1', fade = 0.5, delay = 0, trigType = 'go', look = common.deepCopy(slot.look)})
	end

	local targetIdx = opts and opts.cueIndex
	local isNew = (targetIdx == nil) or (targetIdx > #slot.cues)
	local targetSels = (#shared.selections > 0) and shared.selections or nil
	local existingCue = (not isNew) and slot.cues[targetIdx] or nil
	local newLook, cnt = engine.captureLiveLook(targetSels, opts, existingCue and existingCue.look or nil)
	if cnt == 0 and (not opts or opts.mode ~= 'remove') then
		return nil, 0
	end

	if (not isNew) and opts and opts.cueOnly == true and slot.tracking ~= false and targetIdx < #slot.cues then
		local prevActive = slot.activeCue
		slot.activeCue = targetIdx
		local preTracked = resolvePlaybackEffectiveLook(slot)
		slot.activeCue = prevActive
		local nextCue = slot.cues[targetIdx + 1]
		nextCue.look = nextCue.look or {}
		for uid, entry in newLook do
			if type(preTracked[uid]) == 'table' then
				nextCue.look[uid] = nextCue.look[uid] or {}
				for ak in entry do
					if nextCue.look[uid][ak] == nil and preTracked[uid][ak] ~= nil then
						nextCue.look[uid][ak] = preTracked[uid][ak]
					end
				end
			end
		end
	end

	if isNew then
		local idx = #slot.cues + 1
		table.insert(slot.cues, {
			num = idx,
			name = (opts and opts.cueName) or (`Cue {idx}`),
			fade = (opts and tonumber(opts.fade)) or 0.5,
			delay = (opts and tonumber(opts.delay)) or 0,
			mib = (opts and opts.mib == true) or false,
			trigType = (opts and opts.trigType) or 'go',
			trigTime = (opts and tonumber(opts.trigTime)) or 1.0,
			soundBand = (opts and opts.soundBand) or 'sub',
			soundThresh = (opts and tonumber(opts.soundThresh)) or 0.55,
			soundCooldown = (opts and tonumber(opts.soundCooldown)) or 0.35,
			cmd = (opts and opts.cmd) or '',
			look = newLook,
		})
		slot.activeCue = idx
	else
		existingCue.look = newLook
	end
	engine.recomputePlaybacks(false)
	shared.emit('playbackChanged', `{win.id}:{slotKey}`, false)
	return slot.cues[slot.activeCue or #slot.cues], cnt
end

local PRIORITY_RANK = {low = 1, normal = 2, high = 3, super = 4}

function engine.recomputePlaybacks(fromPlaybackInteraction)
	local hadPb = false
	for _, u in unitById do
		if next(u.pbVal) ~= nil then hadPb = true; table.clear(u.pbVal) end
		if u.pbTier then if next(u.pbTier) ~= nil then table.clear(u.pbTier) end else u.pbTier = {} end
		if u.pbMeta then if next(u.pbMeta) ~= nil then table.clear(u.pbMeta) end else u.pbMeta = {} end
		if u.pbIsTemp then if next(u.pbIsTemp) ~= nil then table.clear(u.pbIsTemp) end else u.pbIsTemp = {} end
	end

	local swopKey = shared.playbackSwop
	local activePbs = {}

	shared.iterAllWindows(function(win)
		if (win.kind == 'playback' or win.kind == 'fader') and win.slots then
			for sk, slot in win.slots do
				if win.kind == 'playback' or slot.master == 'playback' then
					local pbKey = `{win.id}:{sk}`
					local level = 0
					local isButtonDriven = false
					if swopKey then
						level = (pbKey == swopKey) and 1 or 0
						isButtonDriven = true
					elseif shared.playbackFlash[pbKey] then
						level = 1
						isButtonDriven = true
					else
						local raw = shared.faderValues[pbKey]
						if raw == nil then raw = tonumber(slot.value) or 0 end
						local lo = (win.kind == 'fader' and tonumber(slot.from)) or 0
						local hi = (win.kind == 'fader' and tonumber(slot.to)) or 100
						local span = hi - lo
						level = (math.abs(span) > 0.0001) and math.clamp((raw - lo) / span, 0, 1) or math.clamp(raw / 100, 0, 1)
					end

					local fs = shared.playbackFadeState and shared.playbackFadeState[pbKey]
					if fs and fs.cur ~= nil then
						level = math.clamp(fs.cur, 0, 1)
					end

					local effectiveLook = resolvePlaybackEffectiveLook(slot)
					if type(effectiveLook) == 'table' and next(effectiveLook) ~= nil then
						if fromPlaybackInteraction and not shared.freezeMode then
							for uid, entry in effectiveLook do
								local u = unitById[uid]
								if u and u.progOverride then
									for k in entry do
										u.progOverride[k] = nil
									end
								end
							end
						end
						if level > 0.001 then
							local pri = tostring(slot.priority or 'normal')
							local rank = PRIORITY_RANK[pri] or 2
							local actAt = (shared.playbackActivatedAt and shared.playbackActivatedAt[pbKey]) or 0
							if actAt == 0 then
								shared.playbackActivatedAt = shared.playbackActivatedAt or {}
								shared.playbackActivatedAt[pbKey] = os.clock()
								actAt = shared.playbackActivatedAt[pbKey]
							end
							table.insert(activePbs, {
								win = win,
								sk = sk,
								slot = slot,
								look = effectiveLook,
								pbKey = pbKey,
								level = level,
								rank = rank,
								priority = pri,
								actAt = actAt,
								faderMode = (slot.faderMode == 'temp') and 'temp' or 'master',
								offOnOverwrite = slot.offOnOverwrite == true,
								isButtonDriven = isButtonDriven,
							})
						end
					end
				end
			end
		end
	end)

	table.sort(activePbs, function(a, b)
		if a.rank ~= b.rank then return a.rank < b.rank end
		if a.actAt ~= b.actAt then return a.actAt < b.actAt end
		return a.pbKey < b.pbKey
	end)

	local channelWinner = {}

	for _, pb in ipairs(activePbs) do
		for uid, entry in pb.look do
			local u = unitById[uid]
			if u and type(entry) == 'table' then
				for k, v in entry do
					local curTier = u.pbTier[k] or 0
					if pb.rank >= curTier then
						local outVal = v
						if pb.faderMode == 'temp' then

							local underVal
							if curTier > 0 and u.pbVal[k] ~= nil then
								underVal = u.pbVal[k]
							else
								underVal = (u.base[k] ~= nil) and u.base[k] or (defaultAttrValues[k] or 0)
							end
							if k == 'gobo' or k == 'shutter' or k == 'wheel' then
								outVal = (pb.level >= 0.5) and v or underVal
							else
								outVal = underVal + (v - underVal) * pb.level
							end
						else

							if k == 'dim' then
								local scaledDim = v * pb.level
								if curTier == pb.rank and u.pbVal.dim ~= nil then
									outVal = math.max(u.pbVal.dim, scaledDim)
								else
									outVal = scaledDim
								end
							else
								outVal = v
							end
						end
						u.pbVal[k] = outVal
						u.pbTier[k] = pb.rank
						u.pbIsTemp[k] = (pb.faderMode == 'temp')
						u.pbMeta[k] = {priority = pb.priority, slotName = pb.slot.name or pb.sk, pbKey = pb.pbKey}
						channelWinner[`{uid}:{k}`] = {pbKey = pb.pbKey, rank = pb.rank, actAt = pb.actAt}
					end
				end
			end
		end
	end

	local toRelease = {}
	for _, pb in ipairs(activePbs) do
		if pb.offOnOverwrite and not pb.isButtonDriven then
			local totalClaims = 0
			local coveredClaims = 0
			for uid, entry in pb.look do
				if unitById[uid] and type(entry) == 'table' then
					for k in entry do
						totalClaims += 1
						local w = channelWinner[`{uid}:{k}`]
						if w and w.pbKey ~= pb.pbKey and (w.rank > pb.rank or (w.rank == pb.rank and w.actAt >= pb.actAt)) then
							coveredClaims += 1
						end
					end
				end
			end
			if totalClaims > 0 and coveredClaims == totalClaims then
				table.insert(toRelease, pb)
			end
		end
	end

	if #toRelease > 0 then
		for _, pb in ipairs(toRelease) do
			local offT = tonumber(pb.slot.offTime) or 0
			if offT > 0.005 then
				engine.triggerPlaybackFade(pb.pbKey, pb.level, 0, offT)
			end
			pb.slot.value = 0
			shared.faderValues[pb.pbKey] = 0
			shared.playbackActivatedAt[pb.pbKey] = nil
			shared.emit('faderChanged', pb.pbKey, 0)
			shared.emit('playbackChanged', pb.pbKey, false)
		end
	end

	if hadPb or #activePbs > 0 then if fromPlaybackInteraction then engine.refreshAll() elseif engine._requestRefreshAll then engine._requestRefreshAll() else engine.refreshAll() end end
end

function engine.resetUnitAttr(unit, attrName)
	local aDef = unit.modDef.attributes and unit.modDef.attributes[attrName]
	local defVal = (aDef and aDef.default) or defaultAttrValues[attrName] or 0
	if unit.progOverride then
		unit.progOverride[attrName] = nil
	end
	if attrName == 'hue' then
		unit.base.red = 100
		unit.base.green = 100
		unit.base.blue = 100
		unit.base.hue = 0
		unit.base.saturation = 0
		if unit.progOverride then
			unit.progOverride.red = nil
			unit.progOverride.green = nil
			unit.progOverride.blue = nil
			unit.progOverride.hue = nil
			unit.progOverride.saturation = nil
		end
	elseif attrName == 'saturation' or attrName == 'red' or attrName == 'green' or attrName == 'blue' then
		engine.setUnitBaseAttr(unit, attrName, defVal)
		return
	else
		unit.base[attrName] = defVal
	end
	engine.refreshUnit(unit)
end

function engine.setCustomGoboOnSelections(selections, decalId, customPoints)
	local resolved = engine.resolveSelections(selections, false)
	for _, u in ipairs(resolved) do
		u.customGoboDecal = (type(decalId) == 'string' and decalId ~= '') and decalId or nil
		u.goboCustomPoints = (type(customPoints) == 'table' and #customPoints >= 2) and common.deepCopy(customPoints) or nil
	end
	engine.refreshAll()
end

function engine.getSelectionCustomGobo(selections)
	local resolved = engine.resolveSelections(selections, false)
	local firstDecal, firstHasCustom = nil, false
	for _, u in ipairs(resolved) do
		if u.customGoboDecal then firstDecal = u.customGoboDecal end
		if type(u.goboCustomPoints) == 'table' and #u.goboCustomPoints >= 2 then firstHasCustom = true end
		if firstDecal or firstHasCustom then break end
	end
	return firstDecal, firstHasCustom
end

return engine
