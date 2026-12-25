--!native
--[[
  the 3D Cascading spatial ripple engine (--!native for super fast math) !
  takes 1 or more movable/rotatable 3D emitters (with optional animated paths like orbit,
  sweep, bounce, figure8), transforms each fixture or pixel into emitter local space,
  computes signed distance for 6 shapes (sphere, box, plane, cross, diamond, cylinder),
  samples multi-stop Gradients or crisp non-mixing Open Blocks, and supports live fader
  bindings (manual wave push, mix, speed, radius) with cached targets so GC stays near zero
]]

local cascade = {}

local shared = nil
local common = nil
local fixtureEngine = nil

function cascade.init(sharedMod, commonMod, fixMod)
	shared = sharedMod
	common = commonMod
	fixtureEngine = fixMod
end

cascade.SHAPES = {
	{id = 'sphere',   label = 'Circle / Sphere'},
	{id = 'box',      label = 'Square / Box'},
	{id = 'plane',    label = 'Line / Plane'},
	{id = 'cross',    label = 'Cross (+)'},
	{id = 'diamond',  label = 'Diamond / Poly'},
	{id = 'cylinder', label = 'Ring / Cylinder'},
}

cascade.MOTIONS = {
	{id = 'static',  label = 'Static'},
	{id = 'sweepX',  label = 'Sweep L-R (X)'},
	{id = 'sweepZ',  label = 'Sweep F-B (Z)'},
	{id = 'orbit',   label = 'Orbit Circle'},
	{id = 'bounceY', label = 'Bounce Up-Down'},
	{id = 'figure8', label = 'Figure 8'},
}

-- figures out where the emitter is in 3D space right now (handles move, rotate, and animated paths like orbit/sweep)
function cascade.getEmitterCFrame(em, t)
	local p = em.pos or {0, 10, 0}
	local r = em.rot or {0, 0, 0}
	local bx, by, bz = tonumber(p[1]) or 0, tonumber(p[2]) or 10, tonumber(p[3]) or 0
	local mot = tostring(em.motion or 'static')
	local amp = tonumber(em.motionAmp) or 12
	local spd = (tonumber(em.motionSpeed) or 0.45) * math.pi * 2

	if mot == 'sweepX' then
		bx += math.sin(t * spd) * amp
	elseif mot == 'sweepZ' then
		bz += math.sin(t * spd) * amp
	elseif mot == 'orbit' then
		bx += math.cos(t * spd) * amp
		bz += math.sin(t * spd) * amp
	elseif mot == 'bounceY' then
		by += math.sin(t * spd) * (amp * 0.5)
	elseif mot == 'figure8' then
		bx += math.sin(t * spd) * amp
		bz += math.sin(t * spd * 2) * (amp * 0.55)
	end

	local rx = math.rad(tonumber(r[1]) or 0)
	local ry = math.rad(tonumber(r[2]) or 0)
	local rz = math.rad(tonumber(r[3]) or 0)
	return CFrame.new(bx, by, bz) * CFrame.Angles(rx, ry, rz)
end

-- calculates the 3D distance in the emitter's local space for whatever ripple shape you picked
function cascade.shapeDistance(shape, qx, qy, qz)
	if shape == 'box' then
		local ax, ay, az = math.abs(qx), math.abs(qy), math.abs(qz)
		if ax >= ay and ax >= az then return ax end
		return (ay >= az) and ay or az
	elseif shape == 'plane' then
		return math.abs(qz)
	elseif shape == 'cross' then
		local ax, ay, az = math.abs(qx), math.abs(qy), math.abs(qz)
		local a = (ax > ay) and ax or ay
		local b = (ay > az) and ay or az
		local c = (ax > az) and ax or az
		local m = (a < b) and a or b
		return (m < c) and m or c
	elseif shape == 'diamond' then
		return (math.abs(qx) + math.abs(qy) + math.abs(qz)) * 0.65
	elseif shape == 'cylinder' then
		return math.sqrt(qx * qx + qz * qz)
	else

		return math.sqrt(qx * qx + qy * qy + qz * qz)
	end
end

-- grabs the color along the ramp : smooth blend for gradient, or pure hard-split non-mixing colors for openBlock
function cascade.sampleRamp(stops, phi, colorMode)
	if type(stops) ~= 'table' or #stops == 0 then
		return 1, 1, 1
	end
	local n = #stops
	if n == 1 then
		local c = stops[1].rgb or {255, 255, 255}
		return (c[1] or 255) / 255, (c[2] or 255) / 255, (c[3] or 255) / 255
	end
	local u = phi % 1
	if u < 0 then u += 1 end

	if colorMode == 'openBlock' then

		local picked = stops[n]
		for i = 1, n - 1 do
			local pa = tonumber(stops[i].pos) or ((i - 1) / (n - 1))
			local pb = tonumber(stops[i + 1].pos) or (i / (n - 1))
			local mid = (pa + pb) * 0.5
			if u < mid then
				picked = stops[i]
				break
			end
		end
		local c = (picked and picked.rgb) or {255, 255, 255}
		return (c[1] or 255) / 255, (c[2] or 255) / 255, (c[3] or 255) / 255
	end

	local s0, s1 = stops[1], stops[n]
	if u <= (tonumber(s0.pos) or 0) then
		local c = s0.rgb or {255, 255, 255}
		return (c[1] or 255) / 255, (c[2] or 255) / 255, (c[3] or 255) / 255
	end
	for i = 1, n - 1 do
		local a, b = stops[i], stops[i + 1]
		local pa, pb = tonumber(a.pos) or ((i - 1) / (n - 1)), tonumber(b.pos) or (i / (n - 1))
		if u <= pb then
			local span = math.max(0.0001, pb - pa)
			local t = math.clamp((u - pa) / span, 0, 1)
			local ca, cb = a.rgb or {255, 255, 255}, b.rgb or {255, 255, 255}
			return ((ca[1] or 255) + ((cb[1] or 255) - (ca[1] or 255)) * t) / 255,
				((ca[2] or 255) + ((cb[2] or 255) - (ca[2] or 255)) * t) / 255,
				((ca[3] or 255) + ((cb[3] or 255) - (ca[3] or 255)) * t) / 255
		end
	end
	local c = s1.rgb or {255, 255, 255}
	return (c[1] or 255) / 255, (c[2] or 255) / 255, (c[3] or 255) / 255
end

-- pre-computes fader links (manual wave push, mix, speed, radius) once per frame so the point loop stays super fast
function cascade.prepareFrame(data, elapsed, sharedMod)
	local sh = sharedMod or shared
	local rateMaster = (sh and sh.getMasterScalar and sh.getMasterScalar('rate', 1)) or 1
	local effBpm = (sh and sh.getEffectiveBpm and sh.getEffectiveBpm()) or 120

	local mix = 1.0
	if data.mixFader and sh and sh.resolveNumber then
		local v = sh.resolveNumber(data.mixFader, 100)
		mix = math.clamp((tonumber(v) or 100) / 100, 0, 1)
	end

	local progress01 = nil
	if data.progressFader and sh and sh.resolveNumber then
		local v = sh.resolveNumber(data.progressFader, nil)
		if v ~= nil then
			progress01 = math.clamp(tonumber(v) / 100, 0, 1)
		end
	end

	local speedMul = 1.0
	if data.speedFader and sh and sh.resolveNumber then
		local v = sh.resolveNumber(data.speedFader, 100)
		if v ~= nil then

			if v > 105 then
				speedMul = v / 120
			else
				speedMul = math.clamp(v / 50, 0, 4)
			end
		end
	end

	local radiusMul = 1.0
	if data.radiusFader and sh and sh.resolveNumber then
		local v = sh.resolveNumber(data.radiusFader, 100)
		if v ~= nil then
			radiusMul = math.clamp(v / 100, 0.05, 2.5)
		end
	end

	local prepared = {}
	for _, em in ipairs(data.emitters or {}) do
		if em.enabled ~= false then
			local cf = cascade.getEmitterCFrame(em, elapsed)
			local baseRate = tonumber(em.rate) or 16
			if em.bpmSync then
				baseRate = (effBpm / 60) * (tonumber(em.spacing) or 14) * 0.5
			end
			local spacing = math.max(1.0, (tonumber(em.spacing) or 16) * (radiusMul > 0.2 and (0.5 + 0.5 * radiusMul) or 1))
			local radius = math.max(2.0, (tonumber(em.radius) or 55) * radiusMul)
			local travel = (progress01 ~= nil) and (progress01 * radius) or (elapsed * baseRate * speedMul * rateMaster)

			local stops = {}
			for _, st in ipairs(em.stops or {}) do table.insert(stops, st) end
			table.sort(stops, function(a, b) return (tonumber(a.pos) or 0) < (tonumber(b.pos) or 0) end)

			table.insert(prepared, {
				invCF = cf:Inverse(),
				cf = cf,
				shape = tostring(em.shape or 'sphere'),
				travel = travel,
				manualMode = (progress01 ~= nil),
				radius = radius,
				spacing = spacing,
				thickness = math.clamp(tonumber(em.thickness) or 0.42, 0.05, 1.0),
				falloff = math.clamp(tonumber(em.falloff) or 0.25, 0.0, 1.0),
				stops = stops,
			})
		end
	end

	return {
		emitters = prepared,
		mix = mix,
		colorMode = tostring(data.colorMode or 'gradient'),
		combineMode = tostring(data.combineMode or 'max'),
		applyDim = (data.applyDim ~= false),
		applyColor = (data.applyColor ~= false),
	}
end

-- evaluates all active emitters at one 3D coordinate (fixture origin or pixel cell) and blends them with max/add/override
function cascade.evalAtPoint(frame, worldPos)
	local emitters = frame.emitters
	if #emitters == 0 or frame.mix <= 0.001 then
		return 0, 0, 0, 0, false
	end

	local cMode = frame.colorMode
	local comb = frame.combineMode
	local outI, outR, outG, outB = 0, 0, 0, 0
	local anyHit = false

	for i = 1, #emitters do
		local em = emitters[i]
		local q = em.cf:PointToObjectSpace(worldPos)
		local d = cascade.shapeDistance(em.shape, q.X, q.Y, q.Z)

		if d <= em.radius then

			local edgeFade = 1.0
			local fadeZone = math.max(1.5, em.radius * 0.14)
			if d > em.radius - fadeZone then
				edgeFade = math.clamp((em.radius - d) / fadeZone, 0, 1)
			end

			local env = 0
			local colorPhi = 0
			if em.manualMode then

				local waveW = math.max(1.5, em.spacing * em.thickness)
				local delta = math.abs(d - em.travel)
				if delta <= waveW then
					local u = delta / waveW
					if cMode == 'openBlock' or em.falloff < 0.05 then
						env = 1.0
					else
						env = math.clamp(1 - (u ^ (1 / math.max(0.15, em.falloff))), 0, 1)
					end
					colorPhi = math.clamp(d / math.max(1, em.radius), 0, 0.999)
				end
			else

				local rawPhase = (d - em.travel) / em.spacing
				local phi = rawPhase - math.floor(rawPhase)
				if phi <= em.thickness then
					local localU = phi / em.thickness
					colorPhi = localU
					if cMode == 'openBlock' or em.falloff < 0.05 then
						env = 1.0
					else

						local s = math.sin(localU * math.pi)
						env = math.clamp(s ^ (0.35 + em.falloff * 1.4), 0, 1)
					end
				end
			end

			local contrib = env * edgeFade
			if contrib > 0.002 then
				anyHit = true
				local r, g, b = cascade.sampleRamp(em.stops, colorPhi, cMode)
				if comb == 'add' then
					outI = math.min(1, outI + contrib)
					outR = math.min(1, outR + r * contrib)
					outG = math.min(1, outG + g * contrib)
					outB = math.min(1, outB + b * contrib)
				elseif comb == 'override' then
					outI, outR, outG, outB = contrib, r, g, b
				else

					if contrib > outI then
						outI, outR, outG, outB = contrib, r, g, b
					end
				end
			end
		end
	end

	if not anyHit then
		return 0, 0, 0, 0, false
	end
	return outI * frame.mix, outR, outG, outB, true
end

-- expands selected fixtures based on main mode (whole fixture) vs pixel mode (every individual LED cell)
function cascade.resolveTargets(fixEng, sh, data, fallback)
	local fe = fixEng or fixtureEngine
	if not fe then return {} end

	local sels = (sh and sh.resolveGroupSelections and data.group) and sh.resolveGroupSelections(data.group) or {}
	if #sels == 0 and data.group == nil then
		sels = data.selections or fallback or {}
	end

	local rawUnits = {}
	if #sels > 0 and fe.resolveSelections then
		rawUnits = fe.resolveSelections(sels, false)
	elseif fe.getAvailableFixtures and fe.getUnits then

		for _, fName in ipairs(fe.getAvailableFixtures()) do
			local low = tostring(fName):lower()
			if low ~= 'display' and low ~= 'laser' and low ~= 'speaker' and low ~= 'speakers' and low ~= 'drones' and low ~= 'hoist' and low ~= 'pyro' and low ~= 'fireworks' and low ~= 'firework' then
				for _, u in ipairs(fe.getUnits(fName, 'main') or {}) do
					table.insert(rawUnits, u)
				end
			end
		end
	end

	local targetMode = tostring(data.targetMode or 'pixel')
	local out = {}
	local seen = {}

	local function getModelOrigin(u)
		if u.homePivot then return u.homePivot.Position end
		if u.model and u.model:IsA('Model') then
			local ok, pv = pcall(function() return u.model:GetPivot().Position end)
			if ok and pv then return pv end
		end
		return fe.getUnitPosition(u)
	end

	local function pushUnit(u, pos)
		if u and not seen[u] then
			seen[u] = true
			table.insert(out, {unit = u, pos = pos})
		end
	end

	local allModsByFix = {}
	if fe.getModulesForFixture then
		for _, u in ipairs(rawUnits) do
			if not allModsByFix[u.fixture] then
				allModsByFix[u.fixture] = fe.getModulesForFixture(u.fixture) or {'main'}
			end
		end
	end

	for _, u in ipairs(rawUnits) do
		local mOrigin = getModelOrigin(u)
		if targetMode == 'main' then

			pushUnit(u, mOrigin)
			if u.module == 'main' and u.model and fe.getUnits then
				for _, mName in ipairs(allModsByFix[u.fixture] or {}) do
					if mName ~= 'main' then
						for _, cu in ipairs(fe.getUnits(u.fixture, mName) or {}) do
							if cu.model == u.model then
								pushUnit(cu, mOrigin)
							end
						end
					end
				end
			end
		else

			local expandedChild = false
			if u.module == 'main' and u.model and fe.getUnits then
				for _, mName in ipairs(allModsByFix[u.fixture] or {}) do
					if mName ~= 'main' then
						for _, cu in ipairs(fe.getUnits(u.fixture, mName) or {}) do
							if cu.model == u.model then
								expandedChild = true
								pushUnit(cu, fe.getUnitPosition(cu))
							end
						end
					end
				end
			end
			if not expandedChild then
				pushUnit(u, fe.getUnitPosition(u))
			else

				pushUnit(u, mOrigin)
			end
		end
	end

	return out
end

-- called every frame by Effects.lua while a 3D cascade is running , caches target list so there is no GC lag
function cascade.stepInstance(inst, dt, dirtyUnits, fixEng, sh)
	local fe = fixEng or fixtureEngine
	if not fe or not inst or not inst.data then return false end

	inst.cascadeTime = (inst.cascadeTime or 0) + dt
	local fadeSec = math.max(0, tonumber(inst.data.fade) or 0.2)
	if inst.stopping then
		if fadeSec <= 0.02 then return true end
		inst.fadeAlpha = math.max(0, (inst.fadeAlpha or 1) - dt / fadeSec)
		if inst.fadeAlpha <= 0.001 then return true end
	else
		if fadeSec <= 0.02 then
			inst.fadeAlpha = 1
		else
			inst.fadeAlpha = math.min(1, (inst.fadeAlpha or 0) + dt / fadeSec)
		end
	end

	local alpha = inst.fadeAlpha or 1
	local frame = cascade.prepareFrame(inst.data, inst.cascadeTime, sh or shared)
	local nowT = os.clock()
	local targets = inst._c3dTargets
	if (not targets) or (nowT - (inst._c3dTargetsAt or 0)) > 0.25 or inst._c3dMode ~= inst.data.targetMode or inst._c3dGroup ~= inst.data.group then
		targets = cascade.resolveTargets(fe, sh or shared, inst.data, inst.fallback)
		inst._c3dTargets = targets
		inst._c3dTargetsAt = nowT
		inst._c3dMode = inst.data.targetMode
		inst._c3dGroup = inst.data.group
	end

	for i = 1, #targets do
		local entry = targets[i]
		local u = entry.unit
		local inten, r, g, b, hit = cascade.evalAtPoint(frame, entry.pos)
		local scaledI = inten * alpha

		if frame.applyDim then
			fe.writeEffectChannel(u, 'dim', math.clamp(scaledI * 100, 0, 100), false)
			inst.touched[u] = inst.touched[u] or {}
			inst.touched[u].dim = true
		end
		if frame.applyColor and hit and scaledI > 0.005 then
			fe.writeEffectChannel(u, 'red', math.clamp(r * 100, 0, 100), false)
			fe.writeEffectChannel(u, 'green', math.clamp(g * 100, 0, 100), false)
			fe.writeEffectChannel(u, 'blue', math.clamp(b * 100, 0, 100), false)
			inst.touched[u] = inst.touched[u] or {}
			inst.touched[u].red = true
			inst.touched[u].green = true
			inst.touched[u].blue = true
		end
		dirtyUnits[u] = true
	end

	return false
end

function cascade.createDefaultDraft(fixEng, sh)
	local fe = fixEng or fixtureEngine
	local cx, cy, cz = -3.5, 10.0, 325.0
	if fe and fe.getAvailableFixtures and fe.getUnits and fe.getUnitPosition then
		local sum, cnt = Vector3.zero, 0
		for _, fn in ipairs(fe.getAvailableFixtures()) do
			local low = tostring(fn):lower()
			if low ~= 'display' and low ~= 'laser' and low ~= 'speaker' and low ~= 'speakers' and low ~= 'drones' and low ~= 'hoist' and low ~= 'pyro' and low ~= 'fireworks' and low ~= 'firework' then
				for _, u in ipairs(fe.getUnits(fn, 'main') or {}) do
					sum += fe.getUnitPosition(u)
					cnt += 1
				end
			end
		end
		if cnt > 0 then
			local c = sum / cnt
			cx, cy, cz = math.round(c.X * 10) / 10, math.round(c.Y * 10) / 10, math.round(c.Z * 10) / 10
		end
	end
	return {
		kind = 'cascade3d',
		name = '3D Cascade',
		group = nil,
		targetMode = 'pixel',
		colorMode = 'gradient',
		combineMode = 'max',
		applyDim = true,
		applyColor = true,
		fade = 0.25,
		mixFader = nil,
		progressFader = nil,
		speedFader = nil,
		radiusFader = nil,
		emitters = {
			{
				id = 'e1',
				name = 'Emitter 1',
				enabled = true,
				pos = {cx, cy, cz},
				rot = {0, 0, 0},
				shape = 'sphere',
				rate = 18.0,
				bpmSync = false,
				radius = 65.0,
				thickness = 0.45,
				spacing = 18.0,
				falloff = 0.25,
				motion = 'static',
				motionAmp = 14.0,
				motionSpeed = 0.4,
				stops = {
					{pos = 0.0, rgb = {0, 220, 255}},
					{pos = 0.5, rgb = {155, 65, 255}},
					{pos = 1.0, rgb = {255, 55, 165}},
				},
			},
		},
	}
end

return cascade
