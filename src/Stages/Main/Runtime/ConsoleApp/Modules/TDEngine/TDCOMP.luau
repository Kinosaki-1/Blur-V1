--!native
--[[
  COMP family operators including the 5-mode display projection mapper (stageUnfold,
  spatialSlice, cylindrical, perWall, fitEach) that maps one visual cleanly across
  angled, curved, overhead, or split stage displays
]]
local TDCore = require(script.Parent.TDCore)
local TDCOMP = {}

TDCore.registerOperator('COMP', 'base', {
	defaults = {subNetwork = nil, outputSlot = 'out1'},
	cook = function(op, ctx)
		local sub = op:par('subNetwork', nil)
		if not sub then return op:getInput(1) end
		return sub:step(ctx.dt)[op:par('outputSlot', 'out1')]
	end,
})
TDCore.registerOperator('COMP', 'geometry', {
	defaults = {tx = 0, ty = 8, tz = 0, rx = 0, ry = 0, rz = 0, sx = 1, sy = 1, sz = 1},
	cook = function(op)
		return {kind = 'geometry', mesh = op:getInput(1), material = op:getInput(2), transform = {tx = op:par('tx',0), ty = op:par('ty',8), tz = op:par('tz',0), rx = op:par('rx',0), ry = op:par('ry',0), rz = op:par('rz',0), sx = op:par('sx',1), sy = op:par('sy',1), sz = op:par('sz',1)}}
	end,
})
TDCore.registerOperator('COMP', 'camera', {
	defaults = {tx = 0, ty = 10, tz = 30, lookX = 0, lookY = 8, lookZ = 0, fov = 55},
	cook = function(op)
		return {kind = 'camera', cframe = CFrame.lookAt(Vector3.new(op:par('tx',0), op:par('ty',10), op:par('tz',30)), Vector3.new(op:par('lookX',0), op:par('lookY',8), op:par('lookZ',0))), fov = math.clamp(op:par('fov',55), 10, 120)}
	end,
})
TDCore.registerOperator('COMP', 'camerablend', {
	defaults = {blend = 0.5},
	cook = function(op)
		local a, b = op:getInput(1), op:getInput(2)
		if not a then return b end; if not b then return a end
		local t = math.clamp(op:par('blend', 0.5), 0, 1)
		return {kind = 'camera', cframe = a.cframe:Lerp(b.cframe, t), fov = a.fov + (b.fov - a.fov) * t}
	end,
})
TDCore.registerOperator('COMP', 'light', {defaults = {type = 'spot', color = {1, 1, 1}, brightness = 4, range = 60, angle = 45}, cook = function(op) return {kind = 'light', lightType = op:par('type','spot'), color = op:par('color',{1,1,1}), brightness = op:par('brightness',4), range = op:par('range',60), angle = op:par('angle',45)} end})
TDCore.registerOperator('COMP', 'ambientlight', {defaults = {color = {0.2, 0.2, 0.25}, brightness = 1}, cook = function(op) return {kind = 'ambientlight', color = op:par('color',{0.2,0.2,0.25}), brightness = op:par('brightness',1)} end})
TDCore.registerOperator('COMP', 'environmentlight', {defaults = {color = {1, 1, 1}, brightness = 1}, cook = function(op) return {kind = 'environmentlight', color = op:par('color',{1,1,1}), brightness = op:par('brightness',1)} end})
TDCore.registerOperator('COMP', 'time', {
	defaults = {bpm = 120, play = true, reset = false},
	cook = function(op, ctx)
		if op:par('reset', false) then op.state.t = 0; op.params.reset = false end
		local t = (op.state.t or 0) + (op:par('play', true) and ctx.dt or 0)
		op.state.t = t
		local bpm = math.clamp(op:par('bpm', 120), 20, 300)
		local beat = t * (bpm / 60)
		return {seconds = t, bpm = bpm, beat = beat, beatFrac = beat % 1}
	end,
})
TDCore.registerOperator('COMP', 'projectionmapper', {
	defaults = {displays = {}, mode = 'stageUnfold'},
	cook = function(op)
		local displays, mode, slices = op:par('displays', {}), op:par('mode', 'stageUnfold'), {}
		if #displays == 0 then return {kind = 'projectionMap', slices = slices, aspect = 1} end

		local function getSurfaceAxes(panel, label)
			local cf = panel.CFrame
			local sg = (label and label:FindFirstAncestorOfClass('SurfaceGui'))
				or panel:FindFirstChild('frame')
				or panel:FindFirstChildWhichIsA('SurfaceGui')
			local face = (sg and sg.Face) or Enum.NormalId.Front
			if face == Enum.NormalId.Front then return -cf.RightVector, -cf.UpVector, cf.LookVector, panel.Size.X, panel.Size.Y
			elseif face == Enum.NormalId.Back then return cf.RightVector, -cf.UpVector, -cf.LookVector, panel.Size.X, panel.Size.Y
			elseif face == Enum.NormalId.Left then return -cf.LookVector, -cf.UpVector, -cf.RightVector, panel.Size.Z, panel.Size.Y
			elseif face == Enum.NormalId.Right then return cf.LookVector, -cf.UpVector, cf.RightVector, panel.Size.Z, panel.Size.Y
			elseif face == Enum.NormalId.Top then return -cf.RightVector, -cf.LookVector, cf.UpVector, panel.Size.X, panel.Size.Z
			else return -cf.RightVector, cf.LookVector, -cf.UpVector, panel.Size.X, panel.Size.Z end
		end

		local items = {}
		for _, d in ipairs(displays) do
			local p = d.part or d
			if p and typeof(p) == 'Instance' and p:IsA('BasePart') then
				local rV, dV, nV, ws, hs = getSurfaceAxes(p, d.label)
				table.insert(items, {display = d, part = p, pos = p.Position, rV = rV, dV = dV, nV = nV, ws = ws, hs = hs})
			end
		end
		if #items == 0 then return {kind = 'projectionMap', slices = slices, aspect = 1} end

		if mode == 'fitEach' then
			for _, it in ipairs(items) do
				table.insert(slices, {display = it.display, u0 = 0, v0 = 0, u1 = 1, v1 = 1})
			end
			return {kind = 'projectionMap', slices = slices, aspect = items[1].ws / math.max(0.01, items[1].hs)}
		end

		local clusters = {}
		for _, it in ipairs(items) do
			local placed = false
			for _, cl in ipairs(clusters) do
				if it.nV:Dot(cl.normal) > 0.88 then
					table.insert(cl.items, it)
					cl.sumPos += it.pos
					placed = true
					break
				end
			end
			if not placed then
				table.insert(clusters, {normal = it.nV, rV = it.rV, dV = it.dV, items = {it}, sumPos = it.pos})
			end
		end
		table.sort(clusters, function(a, b) return #a.items > #b.items end)
		local mainCl = clusters[1]
		local mainR, mainD, mainN = mainCl.rV, mainCl.dV, mainCl.normal
		local mainRef = mainCl.sumPos / #mainCl.items

		if mode == 'perWall' then
			local maxAsp = 1
			for _, cl in ipairs(clusters) do
				local ref = cl.sumPos / #cl.items
				local minU, maxU, minV, maxV = math.huge, -math.huge, math.huge, -math.huge
				local rects = {}
				for _, it in ipairs(cl.items) do
					local rel = it.pos - ref
					local cu, cv = rel:Dot(cl.rV), rel:Dot(cl.dV)
					local u0, u1 = cu - it.ws * 0.5, cu + it.ws * 0.5
					local v0, v1 = cv - it.hs * 0.5, cv + it.hs * 0.5
					minU, maxU = math.min(minU, u0), math.max(maxU, u1)
					minV, maxV = math.min(minV, v0), math.max(maxV, v1)
					table.insert(rects, {display = it.display, u0 = u0, u1 = u1, v0 = v0, v1 = v1})
				end
				local su, sv = math.max(0.01, maxU - minU), math.max(0.01, maxV - minV)
				if cl == mainCl then maxAsp = su / sv end
				for _, r in ipairs(rects) do
					table.insert(slices, {
						display = r.display,
						u0 = math.clamp((r.u0 - minU) / su, 0, 1),
						u1 = math.clamp((r.u1 - minU) / su, 0, 1),
						v0 = math.clamp((r.v0 - minV) / sv, 0, 1),
						v1 = math.clamp((r.v1 - minV) / sv, 0, 1),
					})
				end
			end
			return {kind = 'projectionMap', slices = slices, aspect = math.clamp(maxAsp, 0.35, 3.5)}
		end

		if mode == 'cylindrical' then

			local sumP = Vector3.zero
			for _, it in ipairs(items) do sumP += it.pos end
			local center = (sumP / #items) + mainN * 18
			local minA, maxA, minV, maxV = math.huge, -math.huge, math.huge, -math.huge
			local rects = {}
			for _, it in ipairs(items) do
				local rel = it.pos - center
				local x = rel:Dot(mainR)
				local z = -rel:Dot(mainN)
				local ang = math.atan2(x, math.max(1, z))
				local dist = math.max(2, math.sqrt(x * x + z * z))
				local dAng = (it.ws * 0.5) / dist
				local cv = (it.pos - mainRef):Dot(mainD)
				local u0, u1 = ang - dAng, ang + dAng
				local v0, v1 = cv - it.hs * 0.5, cv + it.hs * 0.5
				minA, maxA = math.min(minA, u0), math.max(maxA, u1)
				minV, maxV = math.min(minV, v0), math.max(maxV, v1)
				table.insert(rects, {display = it.display, u0 = u0, u1 = u1, v0 = v0, v1 = v1})
			end
			local sa, sv = math.max(0.01, maxA - minA), math.max(0.01, maxV - minV)
			for _, r in ipairs(rects) do
				table.insert(slices, {
					display = r.display,
					u0 = math.clamp((r.u0 - minA) / sa, 0, 1),
					u1 = math.clamp((r.u1 - minA) / sa, 0, 1),
					v0 = math.clamp((r.v0 - minV) / sv, 0, 1),
					v1 = math.clamp((r.v1 - minV) / sv, 0, 1),
				})
			end
			return {kind = 'projectionMap', slices = slices, aspect = math.clamp((sa * 18) / sv, 0.4, 3.5)}
		end

		if mode == 'stageUnfold' and #clusters > 1 then

			local mMinU, mMaxU, mMinV, mMaxV = math.huge, -math.huge, math.huge, -math.huge
			local rects = {}
			for _, it in ipairs(mainCl.items) do
				local rel = it.pos - mainRef
				local cu, cv = rel:Dot(mainR), rel:Dot(mainD)
				local u0, u1 = cu - it.ws * 0.5, cu + it.ws * 0.5
				local v0, v1 = cv - it.hs * 0.5, cv + it.hs * 0.5
				mMinU, mMaxU = math.min(mMinU, u0), math.max(mMaxU, u1)
				mMinV, mMaxV = math.min(mMinV, v0), math.max(mMaxV, v1)
				table.insert(rects, {display = it.display, u0 = u0, u1 = u1, v0 = v0, v1 = v1})
			end

			local gMinU, gMaxU, gMinV, gMaxV = mMinU, mMaxU, mMinV, mMaxV
			for ci = 2, #clusters do
				local cl = clusters[ci]
				local clCenter = cl.sumPos / #cl.items
				local relC = clCenter - mainRef
				local isVerticalTilt = math.abs(cl.normal:Dot(mainD)) >= 0.35

				if isVerticalTilt then

					local isTop = (relC:Dot(mainD) < 0)
					local cMinV, cMaxV = math.huge, -math.huge
					local cTmp = {}
					for _, it in ipairs(cl.items) do
						local rLocal = it.pos - clCenter
						local cu = (it.pos - mainRef):Dot(mainR)
						local lv = rLocal:Dot(cl.dV)
						local u0, u1 = cu - it.ws * 0.5, cu + it.ws * 0.5
						local v0, v1 = lv - it.hs * 0.5, lv + it.hs * 0.5
						cMinV, cMaxV = math.min(cMinV, v0), math.max(cMaxV, v1)
						table.insert(cTmp, {display = it.display, u0 = u0, u1 = u1, v0 = v0, v1 = v1})
					end
					local vShift = isTop and (mMinV - cMaxV) or (mMaxV - cMinV)
					for _, r in ipairs(cTmp) do
						local v0, v1 = r.v0 + vShift, r.v1 + vShift
						gMinU, gMaxU = math.min(gMinU, r.u0), math.max(gMaxU, r.u1)
						gMinV, gMaxV = math.min(gMinV, v0), math.max(gMaxV, v1)
						table.insert(rects, {display = r.display, u0 = r.u0, u1 = r.u1, v0 = v0, v1 = v1})
					end
				else

					local isLeft = (relC:Dot(mainR) < 0)
					local wMinU, wMaxU = math.huge, -math.huge
					local wTmp = {}
					for _, it in ipairs(cl.items) do
						local rLocal = it.pos - clCenter
						local lu = rLocal:Dot(cl.rV)
						local cv = (it.pos - mainRef):Dot(mainD)
						local u0, u1 = lu - it.ws * 0.5, lu + it.ws * 0.5
						local v0, v1 = cv - it.hs * 0.5, cv + it.hs * 0.5
						wMinU, wMaxU = math.min(wMinU, u0), math.max(wMaxU, u1)
						table.insert(wTmp, {display = it.display, u0 = u0, u1 = u1, v0 = v0, v1 = v1})
					end
					local uShift = isLeft and (mMinU - wMaxU) or (mMaxU - wMinU)
					for _, r in ipairs(wTmp) do
						local u0, u1 = r.u0 + uShift, r.u1 + uShift
						gMinU, gMaxU = math.min(gMinU, u0), math.max(gMaxU, u1)
						gMinV, gMaxV = math.min(gMinV, r.v0), math.max(gMaxV, r.v1)
						table.insert(rects, {display = r.display, u0 = u0, u1 = u1, v0 = r.v0, v1 = r.v1})
					end
				end
			end

			local su, sv = math.max(0.01, gMaxU - gMinU), math.max(0.01, gMaxV - gMinV)
			for _, r in ipairs(rects) do
				table.insert(slices, {
					display = r.display,
					u0 = math.clamp((r.u0 - gMinU) / su, 0, 1),
					u1 = math.clamp((r.u1 - gMinU) / su, 0, 1),
					v0 = math.clamp((r.v0 - gMinV) / sv, 0, 1),
					v1 = math.clamp((r.v1 - gMinV) / sv, 0, 1),
				})
			end
			return {kind = 'projectionMap', slices = slices, aspect = math.clamp(su / sv, 0.35, 3.5)}
		end

		local minU, maxU, minV, maxV, rects = math.huge, -math.huge, math.huge, -math.huge, {}
		for _, it in ipairs(items) do
			local hx, hy = it.rV * (it.ws * 0.5), it.dV * (it.hs * 0.5)
			local u0, u1, v0, v1 = math.huge, -math.huge, math.huge, -math.huge
			for _, s1 in ipairs({-1, 1}) do
				for _, s2 in ipairs({-1, 1}) do
					local cp = (it.pos + hx * s1 + hy * s2) - mainRef
					local u, v = cp:Dot(mainR), cp:Dot(mainD)
					if u < u0 then u0 = u end; if u > u1 then u1 = u end
					if v < v0 then v0 = v end; if v > v1 then v1 = v end
				end
			end
			if u1 - u0 < 0.2 then local m = (u0 + u1) * 0.5; u0, u1 = m - it.ws * 0.25, m + it.ws * 0.25 end
			if v1 - v0 < 0.2 then local m = (v0 + v1) * 0.5; v0, v1 = m - it.hs * 0.25, m + it.hs * 0.25 end
			minU, maxU = math.min(minU, u0), math.max(maxU, u1)
			minV, maxV = math.min(minV, v0), math.max(maxV, v1)
			table.insert(rects, {display = it.display, u0 = u0, u1 = u1, v0 = v0, v1 = v1})
		end
		local su, sv = math.max(0.01, maxU - minU), math.max(0.01, maxV - minV)
		for _, r in ipairs(rects) do
			table.insert(slices, {
				display = r.display,
				u0 = math.clamp((r.u0 - minU) / su, 0, 1),
				u1 = math.clamp((r.u1 - minU) / su, 0, 1),
				v0 = math.clamp((r.v0 - minV) / sv, 0, 1),
				v1 = math.clamp((r.v1 - minV) / sv, 0, 1),
			})
		end
		return {kind = 'projectionMap', slices = slices, aspect = math.clamp(su / sv, 0.35, 3.5)}
	end,
})
for _, compAux in ipairs({'actor', 'animation', 'annotate', 'blend', 'bone', 'bulletsolver', 'button', 'constraint', 'container', 'field', 'flowEmitter', 'force', 'geotext', 'glsl', 'handle', 'impulseforce', 'list', 'null', 'opviewer', 'parameter', 'replicator', 'select', 'slider', 'table', 'text', 'widget'}) do
	TDCore.registerOperator('COMP', compAux, {defaults = {value = 0}, cook = function(op) return op:getInput(1) or {kind = compAux, value = op:par('value', 0)} end})
end
return TDCOMP
