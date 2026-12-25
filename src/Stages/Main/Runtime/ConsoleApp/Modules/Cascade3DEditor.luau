--[[
  the mini 3D viewport editor for 3D Cascading effects ! shows your real stage snapshot
  plus glowing live fixture/pixel dots, gives you Roblox Studio style Select, Move (X/Y/Z
  arrows), and Rotate (X/Y/Z rings) gizmos, multi-emitter selection, WASD+Q/E fly cam,
  live stage preview toggle, and the 3-tab inspector (Shape & 3D, Color Ramp, Target & Faders)
]]
local runService = game:GetService('RunService')
local userInput = game:GetService('UserInputService')
local replicatedStorage = game:GetService('ReplicatedStorage')

local editor = {}

local shared = nil
local common = nil
local fixtureEngine = nil
local effectEngine = nil
local cascadeEngine = nil

function editor.init(deps)
	shared = deps.shared
	common = deps.common
	fixtureEngine = deps.fixtureEngine
	effectEngine = deps.effectEngine
	cascadeEngine = deps.cascade3dEngine
end

local function makeCorner(p, r)
	local c = Instance.new('UICorner')
	c.CornerRadius = UDim.new(0, r or 9)
	c.Parent = p
	return c
end

local function makeStroke(p, col, thick, trans)
	local s = Instance.new('UIStroke')
	s.Color = col or common.color.stroke
	s.Thickness = thick or 1.2
	s.Transparency = trans or 0.25
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	s.Parent = p
	return s
end

local function distPointToSeg2D(px, py, ax, ay, bx, by)
	local dx, dy = bx - ax, by - ay
	local lenSq = dx * dx + dy * dy
	if lenSq < 1e-7 then
		return math.sqrt((px - ax)^2 + (py - ay)^2)
	end
	local t = math.clamp(((px - ax) * dx + (py - ay) * dy) / lenSq, 0, 1)
	local cx, cy = ax + dx * t, ay + dy * t
	return math.sqrt((px - cx)^2 + (py - cy)^2)
end

local COLOR_PALETTES = {
	{name = 'Cyan / Violet / Pink', stops = {{pos = 0, rgb = {0, 220, 255}}, {pos = 0.5, rgb = {155, 65, 255}}, {pos = 1, rgb = {255, 55, 165}}}},
	{name = 'Pure RGB Open Blocks', stops = {{pos = 0, rgb = {255, 35, 35}}, {pos = 0.5, rgb = {35, 235, 90}}, {pos = 1, rgb = {35, 115, 255}}}},
	{name = 'Amber / Fire / White', stops = {{pos = 0, rgb = {255, 45, 15}}, {pos = 0.55, rgb = {255, 165, 25}}, {pos = 1, rgb = {255, 245, 220}}}},
	{name = 'Ice White / Deep Blue',stops = {{pos = 0, rgb = {255, 255, 255}}, {pos = 0.5, rgb = {75, 210, 255}}, {pos = 1, rgb = {25, 65, 255}}}},
	{name = 'Gold / Magenta Split', stops = {{pos = 0, rgb = {255, 210, 45}}, {pos = 1, rgb = {255, 40, 185}}}},
}

function editor.open(modalHost, existingSlot, startSlotPicker, onSave)
	local isEdit = (type(existingSlot) == 'table' and existingSlot.kind == 'cascade3d')
	local draft = isEdit and common.deepCopy(existingSlot) or cascadeEngine.createDefaultDraft(fixtureEngine, shared)
	draft.kind = 'cascade3d'
	draft.emitters = draft.emitters or {}
	if #draft.emitters == 0 then
		draft.emitters = cascadeEngine.createDefaultDraft(fixtureEngine, shared).emitters
	end
	if not isEdit and #shared.selections > 0 then
		draft.selections = common.deepCopy(shared.selections)
	end

	local selectedSet = {[draft.emitters[1].id] = true}
	local primaryId = draft.emitters[1].id
	local activeTool = 'move'
	local activeTab = 'shape'
	local liveStagePreview = true
	local previewTime = 0
	local conns = {}
	local stopDrag = nil

	local function getPrimaryEmitter()
		for _, em in ipairs(draft.emitters) do
			if em.id == primaryId then return em end
		end
		if draft.emitters[1] then
			primaryId = draft.emitters[1].id
			selectedSet[primaryId] = true
			return draft.emitters[1]
		end
		return nil
	end

	local function getSelectedEmitters()
		local list = {}
		for _, em in ipairs(draft.emitters) do
			if selectedSet[em.id] then table.insert(list, em) end
		end
		if #list == 0 and draft.emitters[1] then
			selectedSet[draft.emitters[1].id] = true
			primaryId = draft.emitters[1].id
			table.insert(list, draft.emitters[1])
		end
		return list
	end

	local function syncLiveStagePreview()
		if not effectEngine then return end
		if liveStagePreview then
			effectEngine.start('__preview__', draft, true)
		else
			effectEngine.stop('__preview__', true)
		end
	end

	local modal = modalHost:openCustom({
		title = isEdit and 'edit 3d cascading effect' or 'new 3d cascading effect',
		subtitle = 'left-drag gizmo axes (move/rotate)  |  shift+click: multi-select  |  right-drag: orbit  |  wasd + q/e: fly',
		width = 1120,
		height = 680,
		lockMovement = true,
		actions = {
			{kind = 'close'},
			{
				kind = 'accept',
				tooltip = 'save 3d cascading effect',
				onClick = function()
					local cleanName = (draft.name and #draft.name:gsub('%s+', '') > 0) and draft.name or '3D Cascade'
					local savedCopy = common.deepCopy(draft)
					if effectEngine then effectEngine.stop('__preview__', true) end
					if onSave then
						local ok, err = pcall(onSave, cleanName, savedCopy)
						if not ok then warn('[blur] [Cascade3DEditor] save error:', err) end
					end
					modalHost:closeTop()
				end,
			},
		},
	})
	modal.hasViewport = true
	local body = modal.body

	local VP_W, VP_H = 636, 540
	local leftPane = Instance.new('Frame')
	leftPane.Size = UDim2.fromOffset(VP_W, VP_H)
	leftPane.BackgroundColor3 = Color3.fromRGB(12, 14, 19)
	leftPane.BorderSizePixel = 0
	leftPane.ClipsDescendants = true
	leftPane.ZIndex = 5
	leftPane.Parent = body
	makeCorner(leftPane, 12)
	makeStroke(leftPane, common.color.stroke, 1.5, 0.2)

	local toolBar = Instance.new('Frame')
	toolBar.Position = UDim2.fromOffset(8, 8)
	toolBar.Size = UDim2.new(1, -16, 0, 34)
	toolBar.BackgroundColor3 = common.color.bar
	toolBar.BackgroundTransparency = 0.08
	toolBar.BorderSizePixel = 0
	toolBar.ZIndex = 12
	toolBar.Parent = leftPane
	makeCorner(toolBar, 9)
	makeStroke(toolBar, common.color.strokeDim, 1, 0.25)

	local toolBtns = {}
	local function makeToolBtn(x, w, text, onClick)
		local b = Instance.new('TextButton')
		b.Position = UDim2.fromOffset(x, 4)
		b.Size = UDim2.fromOffset(w, 26)
		b.BackgroundColor3 = common.color.tile
		b.AutoButtonColor = false
		b.FontFace = common.font.semiBold
		b.Text = text
		b.TextColor3 = common.color.textSoft
		b.TextSize = 12
		b.ZIndex = 13
		b.Parent = toolBar
		makeCorner(b, 6)
		local st = makeStroke(b, common.color.strokeDim, 1, 0.35)
		b.MouseButton1Click:Connect(onClick)
		return b, st
	end

	local rebuildInspector
	local rebuildViewportTargets

	local function refreshToolButtons()
		for id, pair in pairs(toolBtns) do
			local on = (activeTool == id)
			pair.btn.BackgroundColor3 = on and common.color.white or common.color.tile
			pair.btn.TextColor3 = on and common.color.black or common.color.textSoft
			pair.st.Color = on and common.color.white or common.color.strokeDim
		end
	end

	local bSel, sSel = makeToolBtn(6, 68, 'Select', function() activeTool = 'select'; refreshToolButtons() end)
	local bMov, sMov = makeToolBtn(80, 68, 'Move', function() activeTool = 'move'; refreshToolButtons() end)
	local bRot, sRot = makeToolBtn(154, 68, 'Rotate', function() activeTool = 'rotate'; refreshToolButtons() end)
	toolBtns.select = {btn = bSel, st = sSel}
	toolBtns.move = {btn = bMov, st = sMov}
	toolBtns.rotate = {btn = bRot, st = sRot}
	refreshToolButtons()

	local vp = Instance.new('ViewportFrame')
	vp.Size = UDim2.fromScale(1, 1)
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(165, 170, 185)
	vp.LightColor = Color3.fromRGB(235, 240, 255)
	vp.LightDirection = Vector3.new(-0.4, -1, -0.5)
	vp.ZIndex = 6
	vp.Parent = leftPane

	local world = Instance.new('WorldModel')
	world.Parent = vp

	local mapSnap = replicatedStorage:FindFirstChild('BlurMapSnapshot')
	if mapSnap then
		local snapClone = mapSnap:Clone()
		snapClone.Parent = world
	else
		local floor = Instance.new('Part')
		floor.Anchored = true; floor.Size = Vector3.new(260, 1, 260); floor.Position = Vector3.new(0, -0.5, 325)
		floor.Color = Color3.fromRGB(22, 24, 30); floor.Material = Enum.Material.SmoothPlastic; floor.Parent = world
	end

	local fixtureFolder = Instance.new('Folder'); fixtureFolder.Name = 'FixtureDots'; fixtureFolder.Parent = world
	local emitterFolder = Instance.new('Folder'); emitterFolder.Name = 'Emitters'; emitterFolder.Parent = world
	local gizmoFolder = Instance.new('Folder'); gizmoFolder.Name = 'Gizmo'; gizmoFolder.Parent = world

	local vpTargets = {}
	local stageCenter = Vector3.new(-3.5, 10, 325)
	local stageSpan = 35

	rebuildViewportTargets = function()
		fixtureFolder:ClearAllChildren()
		table.clear(vpTargets)
		local list = cascadeEngine.resolveTargets(fixtureEngine, shared, draft, draft.selections)
		local sum, maxD = Vector3.zero, 12
		local isPx = (draft.targetMode == 'pixel')
		local dotSize = isPx and 0.65 or 1.15
		for _, entry in ipairs(list) do
			sum += entry.pos
			local p = Instance.new('Part')
			p.Anchored = true
			p.Shape = Enum.PartType.Ball
			p.Size = Vector3.new(dotSize, dotSize, dotSize)
			p.Position = entry.pos
			p.Material = Enum.Material.Neon
			p.Color = Color3.fromRGB(45, 48, 56)
			p.CanCollide = false
			p.Parent = fixtureFolder
			table.insert(vpTargets, {pos = entry.pos, part = p})
		end
		if #vpTargets > 0 then
			stageCenter = sum / #vpTargets
			for _, t in ipairs(vpTargets) do
				maxD = math.max(maxD, (t.pos - stageCenter).Magnitude)
			end
			stageSpan = math.clamp(maxD, 14, 90)
		end
	end
	rebuildViewportTargets()

	local cam = Instance.new('Camera')
	cam.FieldOfView = 55
	local camPos = stageCenter + Vector3.new(0, math.max(10, stageSpan * 0.42), -math.max(28, stageSpan * 1.35))
	local lookDir = (stageCenter - camPos).Unit
	local camYaw = math.atan2(-lookDir.X, -lookDir.Z)
	local camPitch = math.asin(math.clamp(lookDir.Y, -0.92, 0.92))
	cam.CFrame = CFrame.new(camPos) * CFrame.Angles(0, camYaw, 0) * CFrame.Angles(camPitch, 0, 0)
	cam.Parent = vp
	vp.CurrentCamera = cam

	makeToolBtn(234, 86, '+ Emitter', function()
		local n = #draft.emitters + 1
		local spawnPos = camPos + cam.CFrame.LookVector * math.min(28, stageSpan * 0.6)
		local newId = 'e' .. tostring(n) .. '_' .. tostring(math.random(10, 99))
		local ref = getPrimaryEmitter()
		local newEm = {
			id = newId,
			name = 'Emitter ' .. tostring(n),
			enabled = true,
			pos = {math.round(spawnPos.X * 10) / 10, math.round(spawnPos.Y * 10) / 10, math.round(spawnPos.Z * 10) / 10},
			rot = {0, 0, 0},
			shape = ref and ref.shape or 'sphere',
			rate = ref and ref.rate or 18.0,
			bpmSync = false,
			radius = ref and ref.radius or 55.0,
			thickness = ref and ref.thickness or 0.42,
			spacing = ref and ref.spacing or 18.0,
			falloff = ref and ref.falloff or 0.25,
			motion = 'static',
			motionAmp = 14.0,
			motionSpeed = 0.4,
			stops = ref and common.deepCopy(ref.stops) or {{pos = 0, rgb = {255, 80, 180}}, {pos = 1, rgb = {40, 220, 255}}},
		}
		table.insert(draft.emitters, newEm)
		table.clear(selectedSet)
		selectedSet[newId] = true
		primaryId = newId
		rebuildInspector()
	end)

	makeToolBtn(326, 72, 'Del Em', function()
		if #draft.emitters <= 1 then return end
		for i = #draft.emitters, 1, -1 do
			if selectedSet[draft.emitters[i].id] and #draft.emitters > 1 then
				table.remove(draft.emitters, i)
			end
		end
		table.clear(selectedSet)
		primaryId = draft.emitters[1].id
		selectedSet[primaryId] = true
		rebuildInspector()
	end)

	local liveBtn, liveSt
	liveBtn, liveSt = makeToolBtn(484, 130, 'Stage Live: ON', function()
		liveStagePreview = not liveStagePreview
		liveBtn.Text = liveStagePreview and 'Stage Live: ON' or 'Stage Live: OFF'
		liveBtn.BackgroundColor3 = liveStagePreview and common.color.tileHover or common.color.tile
		liveBtn.TextColor3 = liveStagePreview and common.color.white or common.color.textDim
		liveSt.Color = liveStagePreview and common.color.white or common.color.strokeDim
		syncLiveStagePreview()
	end)
	liveBtn.BackgroundColor3 = common.color.tileHover
	liveBtn.TextColor3 = common.color.white
	liveSt.Color = common.color.white

	local hudLbl = Instance.new('TextLabel')
	hudLbl.AnchorPoint = Vector2.new(0, 1)
	hudLbl.Position = UDim2.new(0, 10, 1, -8)
	hudLbl.Size = UDim2.new(1, -20, 0, 22)
	hudLbl.BackgroundTransparency = 1
	hudLbl.FontFace = common.font.mono
	hudLbl.Text = 'Emitters: 1  |  Targets: 0'
	hudLbl.TextColor3 = common.color.textDim
	hudLbl.TextSize = 11
	hudLbl.TextXAlignment = Enum.TextXAlignment.Left
	hudLbl.ZIndex = 12
	hudLbl.Parent = leftPane

	local AXIS_COLORS = {
		[1] = Color3.fromRGB(235, 65, 65),
		[2] = Color3.fromRGB(70, 220, 95),
		[3] = Color3.fromRGB(65, 140, 255),
	}
	local moveShafts, moveTips = {}, {}
	for ax = 1, 3 do
		local sh = Instance.new('Part')
		sh.Anchored = true; sh.Material = Enum.Material.Neon; sh.Color = AXIS_COLORS[ax]; sh.CanCollide = false; sh.Parent = gizmoFolder
		local tip = Instance.new('Part')
		tip.Anchored = true; tip.Shape = Enum.PartType.Ball; tip.Material = Enum.Material.Neon; tip.Color = AXIS_COLORS[ax]; tip.CanCollide = false; tip.Parent = gizmoFolder
		moveShafts[ax] = sh; moveTips[ax] = tip
	end

	local RING_SEGS = 20
	local rotRings = {{}, {}, {}}
	for ax = 1, 3 do
		for s = 1, RING_SEGS do
			local seg = Instance.new('Part')
			seg.Anchored = true; seg.Material = Enum.Material.Neon; seg.Color = AXIS_COLORS[ax]; seg.CanCollide = false; seg.Parent = gizmoFolder
			rotRings[ax][s] = seg
		end
	end

	local emitterVisuals = {}
	local function ensureEmitterVisuals()
		local alive = {}
		for _, em in ipairs(draft.emitters) do
			alive[em.id] = true
			if not emitterVisuals[em.id] then
				local core = Instance.new('Part')
				core.Anchored = true; core.Shape = Enum.PartType.Ball; core.Size = Vector3.new(2.0, 2.0, 2.0)
				core.Material = Enum.Material.Neon; core.CanCollide = false; core.Parent = emitterFolder
				local shell = Instance.new('Part')
				shell.Anchored = true; shell.Material = Enum.Material.ForceField; shell.Transparency = 0.65
				shell.CanCollide = false; shell.Parent = emitterFolder
				emitterVisuals[em.id] = {core = core, shell = shell}
			end
		end
		for id, vis in pairs(emitterVisuals) do
			if not alive[id] then
				if vis.core then vis.core:Destroy() end
				if vis.shell then vis.shell:Destroy() end
				emitterVisuals[id] = nil
			end
		end
	end

	local gizmoLen = 7.5
	local activeDrag = nil

	local function getMouseNormInVp(sx, sy)
		local absP = vp.AbsolutePosition
		local absS = vp.AbsoluteSize
		return (sx - absP.X) / math.max(1, absS.X), (sy - absP.Y) / math.max(1, absS.Y)
	end

	local function projectNorm(worldPt)
		local p, onScreen = cam:WorldToViewportPoint(worldPt)
		return p.X, p.Y, p.Z, onScreen
	end

	local function getSelectedCenterAndCF()
		local sels = getSelectedEmitters()
		local sum = Vector3.zero
		for _, em in ipairs(sels) do
			local cf = cascadeEngine.getEmitterCFrame(em, previewTime)
			sum += cf.Position
		end
		local center = (#sels > 0) and (sum / #sels) or stageCenter
		local pEm = getPrimaryEmitter()
		local pCF = pEm and cascadeEngine.getEmitterCFrame(pEm, previewTime) or CFrame.new(center)
		return center, pCF.Rotation
	end

	local vpHitBtn = Instance.new('TextButton')
	vpHitBtn.Position = UDim2.fromOffset(0, 46)
	vpHitBtn.Size = UDim2.new(1, 0, 1, -46)
	vpHitBtn.BackgroundTransparency = 1
	vpHitBtn.Text = ''
	vpHitBtn.AutoButtonColor = false
	vpHitBtn.ZIndex = 10
	vpHitBtn.Parent = leftPane

	table.insert(conns, vpHitBtn.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton2 then
			activeDrag = {kind = 'orbit', lastX = inp.Position.X, lastY = inp.Position.Y}
			if stopDrag then stopDrag() end
			stopDrag = common.startDragTracking(vpHitBtn, function(sx, sy)
				if not activeDrag or activeDrag.kind ~= 'orbit' then return end
				local dx, dy = sx - activeDrag.lastX, sy - activeDrag.lastY
				activeDrag.lastX, activeDrag.lastY = sx, sy
				camYaw -= dx * 0.0065
				camPitch = math.clamp(camPitch - dy * 0.0065, -1.42, 1.42)
				cam.CFrame = CFrame.new(camPos) * CFrame.Angles(0, camYaw, 0) * CFrame.Angles(camPitch, 0, 0)
			end)
			return
		end

		if inp.UserInputType == Enum.UserInputType.MouseButton1 then
			local nx, ny = getMouseNormInVp(inp.Position.X, inp.Position.Y)
			local selCenter, selRot = getSelectedCenterAndCF()
			local camDistToGizmo = (camPos - selCenter).Magnitude
			gizmoLen = math.clamp(camDistToGizmo * 0.16, 3.0, 14.0)

			if activeTool == 'move' then
				local cX, cY, cZ = projectNorm(selCenter)
				if cZ > 0.2 then
					local axes = {Vector3.xAxis, Vector3.yAxis, Vector3.zAxis}
					local bestAx, bestD = nil, 0.055
					for ax = 1, 3 do
						local tX, tY = projectNorm(selCenter + axes[ax] * gizmoLen)
						local d = distPointToSeg2D(nx, ny, cX, cY, tX, tY)
						if d < bestD then bestD = d; bestAx = ax end
					end
					if bestAx then
						local axisVec = axes[bestAx]
						local tX, tY = projectNorm(selCenter + axisVec * gizmoLen)
						local d2x, d2y = tX - cX, tY - cY
						local len2Sq = math.max(1e-5, d2x * d2x + d2y * d2y)
						local snaps = {}
						for _, em in ipairs(getSelectedEmitters()) do
							snaps[em.id] = {em.pos[1], em.pos[2], em.pos[3]}
						end
						activeDrag = {kind = 'move', axisIdx = bestAx, startNX = nx, startNY = ny, d2x = d2x, d2y = d2y, len2Sq = len2Sq, scaleLen = gizmoLen, snaps = snaps}
						if stopDrag then stopDrag() end
						stopDrag = common.startDragTracking(vpHitBtn, function(sx, sy)
							if not activeDrag or activeDrag.kind ~= 'move' then return end
							local curNX, curNY = getMouseNormInVp(sx, sy)
							local proj = ((curNX - activeDrag.startNX) * activeDrag.d2x + (curNY - activeDrag.startNY) * activeDrag.d2y) / activeDrag.len2Sq
							local deltaStuds = proj * activeDrag.scaleLen
							for _, em in ipairs(getSelectedEmitters()) do
								local base = activeDrag.snaps[em.id]
								if base then
									em.pos[activeDrag.axisIdx] = math.round((base[activeDrag.axisIdx] + deltaStuds) * 10) / 10
								end
							end
						end)
						return
					end
				end
			end

			if activeTool == 'rotate' then
				local ringR = gizmoLen * 0.88
				local bestAx, bestD = nil, 0.055
				for ax = 1, 3 do
					for s = 0, RING_SEGS - 1 do
						local a0 = (s / RING_SEGS) * math.pi * 2
						local a1 = ((s + 1) / RING_SEGS) * math.pi * 2
						local function ringPt(a)
							local ca, sa = math.cos(a) * ringR, math.sin(a) * ringR
							if ax == 1 then return selCenter + selRot:VectorToWorldSpace(Vector3.new(0, ca, sa))
							elseif ax == 2 then return selCenter + selRot:VectorToWorldSpace(Vector3.new(ca, 0, sa))
							else return selCenter + selRot:VectorToWorldSpace(Vector3.new(ca, sa, 0)) end
						end
						local x0, y0, z0 = projectNorm(ringPt(a0))
						local x1, y1, z1 = projectNorm(ringPt(a1))
						if z0 > 0.2 and z1 > 0.2 then
							local d = distPointToSeg2D(nx, ny, x0, y0, x1, y1)
							if d < bestD then bestD = d; bestAx = ax end
						end
					end
				end
				if bestAx then
					local snaps = {}
					for _, em in ipairs(getSelectedEmitters()) do
						em.rot = em.rot or {0, 0, 0}
						snaps[em.id] = {em.rot[1] or 0, em.rot[2] or 0, em.rot[3] or 0}
					end
					activeDrag = {kind = 'rotate', axisIdx = bestAx, startX = inp.Position.X, startY = inp.Position.Y, snaps = snaps}
					if stopDrag then stopDrag() end
					stopDrag = common.startDragTracking(vpHitBtn, function(sx, sy)
						if not activeDrag or activeDrag.kind ~= 'rotate' then return end
						local deltaDeg = math.round(((sx - activeDrag.startX) - (sy - activeDrag.startY) * 0.4) * 0.65)
						for _, em in ipairs(getSelectedEmitters()) do
							local base = activeDrag.snaps[em.id]
							if base then
								em.rot[activeDrag.axisIdx] = ((base[activeDrag.axisIdx] + deltaDeg + 180) % 360) - 180
							end
						end
					end)
					return
				end
			end

			local bestEm, bestD = nil, 0.08
			for _, em in ipairs(draft.emitters) do
				local cf = cascadeEngine.getEmitterCFrame(em, previewTime)
				local ex, ey, ez = projectNorm(cf.Position)
				if ez > 0.2 then
					local d = math.sqrt((nx - ex)^2 + (ny - ey)^2)
					if d < bestD then bestD = d; bestEm = em end
				end
			end
			if bestEm then
				local shiftHeld = userInput:IsKeyDown(Enum.KeyCode.LeftShift) or userInput:IsKeyDown(Enum.KeyCode.RightShift)
				if shiftHeld then
					if selectedSet[bestEm.id] and #getSelectedEmitters() > 1 then
						selectedSet[bestEm.id] = nil
					else
						selectedSet[bestEm.id] = true
						primaryId = bestEm.id
					end
				else
					table.clear(selectedSet)
					selectedSet[bestEm.id] = true
					primaryId = bestEm.id
				end
				rebuildInspector()
			end
		end
	end))

	table.insert(conns, vpHitBtn.InputChanged:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseWheel then
			camPos += cam.CFrame.LookVector * (inp.Position.Z * 5.0)
			cam.CFrame = CFrame.new(camPos) * CFrame.Angles(0, camYaw, 0) * CFrame.Angles(camPitch, 0, 0)
		end
	end))

	table.insert(conns, userInput.InputEnded:Connect(function(inp)
		if activeDrag and (inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.MouseButton2) then
			local wasTransform = (activeDrag.kind == 'move' or activeDrag.kind == 'rotate')
			activeDrag = nil
			if stopDrag then stopDrag(); stopDrag = nil end
			if wasTransform then rebuildInspector() end
		end
	end))

	local rightPane = Instance.new('Frame')
	rightPane.Position = UDim2.fromOffset(VP_W + 12, 0)
	rightPane.Size = UDim2.new(1, -(VP_W + 12), 0, VP_H)
	rightPane.BackgroundColor3 = common.color.bar
	rightPane.BorderSizePixel = 0
	rightPane.ZIndex = 6
	rightPane.Parent = body
	makeCorner(rightPane, 12)
	makeStroke(rightPane, common.color.stroke, 1.2, 0.25)

	local nameBtn = Instance.new('TextButton')
	nameBtn.Position = UDim2.fromOffset(10, 10)
	nameBtn.Size = UDim2.new(1, -20, 0, 32)
	nameBtn.BackgroundColor3 = common.color.tile
	nameBtn.AutoButtonColor = false
	nameBtn.FontFace = common.font.semiBold
	nameBtn.Text = 'Effect: ' .. tostring(draft.name or '3D Cascade')
	nameBtn.TextColor3 = common.color.white
	nameBtn.TextSize = 13
	nameBtn.ZIndex = 7
	nameBtn.Parent = rightPane
	makeCorner(nameBtn, 8)
	makeStroke(nameBtn, common.color.strokeDim, 1, 0.3)
	nameBtn.MouseButton1Click:Connect(function()
		modalHost:openTextInput({
			title = '3d cascading effect name',
			initial = draft.name or '3D Cascade',
			onAccept = function(t)
				draft.name = (#t:gsub('%s+', '') > 0) and t or '3D Cascade'
				nameBtn.Text = 'Effect: ' .. draft.name
			end,
		})
	end)

	local emBar = Instance.new('Frame')
	emBar.Position = UDim2.fromOffset(10, 48)
	emBar.Size = UDim2.new(1, -20, 0, 30)
	emBar.BackgroundTransparency = 1
	emBar.ZIndex = 7
	emBar.Parent = rightPane

	local tabBar = Instance.new('Frame')
	tabBar.Position = UDim2.fromOffset(10, 84)
	tabBar.Size = UDim2.new(1, -20, 0, 30)
	tabBar.BackgroundTransparency = 1
	tabBar.ZIndex = 7
	tabBar.Parent = rightPane

	local scroll = Instance.new('ScrollingFrame')
	scroll.Position = UDim2.fromOffset(10, 122)
	scroll.Size = UDim2.new(1, -20, 1, -132)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.ScrollBarThickness = 4
	scroll.ZIndex = 7
	scroll.Parent = rightPane

	local listLayout = Instance.new('UIListLayout')
	listLayout.Padding = UDim.new(0, 7)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = scroll

	local function addSliderRow(order, label, minV, maxV, curV, fmt, onSet)
		local row = Instance.new('TextButton')
		row.LayoutOrder = order
		row.Size = UDim2.new(1, -6, 0, 30)
		row.BackgroundColor3 = common.color.black
		row.AutoButtonColor = false
		row.Text = ''
		row.ZIndex = 8
		row.Parent = scroll
		makeCorner(row, 7)
		makeStroke(row, common.color.strokeDim, 1, 0.35)

		local fill = Instance.new('Frame')
		fill.Size = UDim2.fromScale(math.clamp((curV - minV) / math.max(0.001, maxV - minV), 0, 1), 1)
		fill.BackgroundColor3 = common.color.white
		fill.BackgroundTransparency = 0.84
		fill.BorderSizePixel = 0
		fill.ZIndex = 8
		fill.Parent = row
		makeCorner(fill, 7)

		local ll = Instance.new('TextLabel')
		ll.Position = UDim2.fromOffset(10, 0); ll.Size = UDim2.new(0.55, -10, 1, 0)
		ll.BackgroundTransparency = 1; ll.FontFace = common.font.medium
		ll.Text = label; ll.TextColor3 = common.color.textSoft; ll.TextSize = 12
		ll.TextXAlignment = Enum.TextXAlignment.Left; ll.ZIndex = 9; ll.Parent = row

		local vl = Instance.new('TextLabel')
		vl.Position = UDim2.new(0.55, 0, 0, 0); vl.Size = UDim2.new(0.45, -10, 1, 0)
		vl.BackgroundTransparency = 1; vl.FontFace = common.font.mono
		vl.Text = fmt and fmt(curV) or string.format('%.1f', curV)
		vl.TextColor3 = common.color.white; vl.TextSize = 12
		vl.TextXAlignment = Enum.TextXAlignment.Right; vl.ZIndex = 9; vl.Parent = row

		row.InputBegan:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
				local function applyX(sx)
					local a = math.clamp((sx - row.AbsolutePosition.X) / math.max(1, row.AbsoluteSize.X), 0, 1)
					local nv = minV + (maxV - minV) * a
					fill.Size = UDim2.fromScale(a, 1)
					vl.Text = fmt and fmt(nv) or string.format('%.1f', nv)
					onSet(nv)
				end
				applyX(inp.Position.X)
				if stopDrag then stopDrag() end
				stopDrag = common.startDragTracking(row, applyX)
			end
		end)
		return row
	end

	local function addCycleRow(order, label, valText, onClick)
		local row = Instance.new('TextButton')
		row.LayoutOrder = order
		row.Size = UDim2.new(1, -6, 0, 32)
		row.BackgroundColor3 = common.color.tile
		row.AutoButtonColor = false
		row.Text = ''
		row.ZIndex = 8
		row.Parent = scroll
		makeCorner(row, 7)
		makeStroke(row, common.color.strokeDim, 1, 0.3)

		local ll = Instance.new('TextLabel')
		ll.Position = UDim2.fromOffset(10, 0); ll.Size = UDim2.new(0.48, -10, 1, 0)
		ll.BackgroundTransparency = 1; ll.FontFace = common.font.medium
		ll.Text = label; ll.TextColor3 = common.color.textDim; ll.TextSize = 12
		ll.TextXAlignment = Enum.TextXAlignment.Left; ll.ZIndex = 9; ll.Parent = row

		local vl = Instance.new('TextLabel')
		vl.Position = UDim2.new(0.48, 0, 0, 0); vl.Size = UDim2.new(0.52, -10, 1, 0)
		vl.BackgroundTransparency = 1; vl.FontFace = common.font.semiBold
		vl.Text = valText; vl.TextColor3 = common.color.white; vl.TextSize = 12
		vl.TextXAlignment = Enum.TextXAlignment.Right; vl.TextTruncate = Enum.TextTruncate.AtEnd
		vl.ZIndex = 9; vl.Parent = row

		row.MouseButton1Click:Connect(onClick)
		return row
	end

	local function openFaderBindingMenu(title, curPath, onPick)
		local items = {{label = 'None', onClick = function() onPick(nil) end}}
		if shared and shared.showfile and shared.showfile.tabs then
			for _, tab in pairs(shared.showfile.tabs) do
				for _, pg in ipairs(tab.pages or {}) do
					for _, w in ipairs(pg.windows or {}) do
						if w.kind == 'fader' and w.slots then
							for sk, sl in pairs(w.slots) do
								if type(sl) == 'table' and sl.name then
									local path = `.../{w.name}/{sl.name}`
									table.insert(items, {label = `[{w.name}] {sl.name}`, onClick = function() onPick(path) end})
								end
							end
						end
					end
				end
			end
		end
		modalHost:openMenu(title, 'bind any fader or speedmaster for live show control', items)
	end

	rebuildInspector = function()

		for _, ch in ipairs(emBar:GetChildren()) do ch:Destroy() end
		local emCount = #draft.emitters
		local pillW = math.max(52, math.floor((390 - (emCount - 1) * 5) / math.max(1, emCount)))
		for i, em in ipairs(draft.emitters) do
			local isSel = selectedSet[em.id] == true
			local pb = Instance.new('TextButton')
			pb.Position = UDim2.fromOffset((i - 1) * (pillW + 5), 0)
			pb.Size = UDim2.fromOffset(pillW, 28)
			pb.BackgroundColor3 = isSel and common.color.white or common.color.tile
			pb.AutoButtonColor = false
			pb.FontFace = common.font.bold
			pb.Text = 'E' .. tostring(i) .. (em.enabled == false and ' (off)' or '')
			pb.TextColor3 = isSel and common.color.black or common.color.textSoft
			pb.TextSize = 11
			pb.ZIndex = 8
			pb.Parent = emBar
			makeCorner(pb, 6)
			makeStroke(pb, isSel and common.color.white or common.color.strokeDim, 1, 0.25)
			pb.MouseButton1Click:Connect(function()
				local shift = userInput:IsKeyDown(Enum.KeyCode.LeftShift) or userInput:IsKeyDown(Enum.KeyCode.RightShift)
				if not shift then table.clear(selectedSet) end
				selectedSet[em.id] = true
				primaryId = em.id
				rebuildInspector()
			end)
		end

		for _, ch in ipairs(tabBar:GetChildren()) do ch:Destroy() end
		local tabs = {
			{id = 'shape', label = 'Shape & 3D'},
			{id = 'color', label = 'Color Ramp'},
			{id = 'target', label = 'Target & Faders'},
		}
		for i, tb in ipairs(tabs) do
			local on = (activeTab == tb.id)
			local btn = Instance.new('TextButton')
			btn.Position = UDim2.fromOffset((i - 1) * 134, 0)
			btn.Size = UDim2.fromOffset(128, 28)
			btn.BackgroundColor3 = on and common.color.tileHover or common.color.tile
			btn.AutoButtonColor = false
			btn.FontFace = common.font.semiBold
			btn.Text = tb.label
			btn.TextColor3 = on and common.color.white or common.color.textDim
			btn.TextSize = 12
			btn.ZIndex = 8
			btn.Parent = tabBar
			makeCorner(btn, 7)
			makeStroke(btn, on and common.color.white or common.color.strokeDim, 1, on and 0.15 or 0.4)
			btn.MouseButton1Click:Connect(function()
				activeTab = tb.id
				rebuildInspector()
			end)
		end

		for _, ch in ipairs(scroll:GetChildren()) do
			if ch:IsA('GuiObject') then ch:Destroy() end
		end

		local em = getPrimaryEmitter()
		if not em then return end
		local ord = 0
		local function nextOrd() ord += 1; return ord end

		if activeTab == 'shape' then

			local curShapeLabel = em.shape
			for _, s in ipairs(cascadeEngine.SHAPES) do if s.id == em.shape then curShapeLabel = s.label end end
			addCycleRow(nextOrd(), 'Ripple Shape', curShapeLabel, function()
				local items = {}
				for _, s in ipairs(cascadeEngine.SHAPES) do
					table.insert(items, {label = s.label, onClick = function()
						for _, sel in ipairs(getSelectedEmitters()) do sel.shape = s.id end
						rebuildInspector()
					end})
				end
				modalHost:openMenu('ripple shape geometry', 'pick 3d wave field shape for selected emitter(s)', items)
			end)

			addCycleRow(nextOrd(), 'Emitter Enabled', em.enabled ~= false and 'ON' or 'OFF', function()
				local nextOn = (em.enabled == false)
				for _, sel in ipairs(getSelectedEmitters()) do sel.enabled = nextOn end
				rebuildInspector()
			end)

			addCycleRow(nextOrd(), 'BPM Rate Sync', em.bpmSync and 'Synced to Master BPM' or 'Manual (Studs/sec)', function()
				em.bpmSync = not em.bpmSync
				rebuildInspector()
			end)

			addSliderRow(nextOrd(), 'Ripple Rate (Speed)', -60, 80, tonumber(em.rate) or 18, function(v) return string.format('%.1f u/s', v) end, function(v)
				for _, sel in ipairs(getSelectedEmitters()) do sel.rate = math.round(v * 10) / 10 end
			end)
			addSliderRow(nextOrd(), 'Max Radius', 5, 160, tonumber(em.radius) or 65, function(v) return string.format('%d st', math.round(v)) end, function(v)
				for _, sel in ipairs(getSelectedEmitters()) do sel.radius = math.round(v) end
			end)
			addSliderRow(nextOrd(), 'Wave Spacing (Spread)', 3, 60, tonumber(em.spacing) or 18, function(v) return string.format('%.1f st', v) end, function(v)
				for _, sel in ipairs(getSelectedEmitters()) do sel.spacing = math.round(v * 10) / 10 end
			end)
			addSliderRow(nextOrd(), 'Wave Thickness', 0.08, 1.0, tonumber(em.thickness) or 0.45, function(v) return string.format('%d%%', math.round(v * 100)) end, function(v)
				for _, sel in ipairs(getSelectedEmitters()) do sel.thickness = v end
			end)
			addSliderRow(nextOrd(), 'Edge Softness', 0.0, 1.0, tonumber(em.falloff) or 0.25, function(v) return string.format('%d%%', math.round(v * 100)) end, function(v)
				for _, sel in ipairs(getSelectedEmitters()) do sel.falloff = v end
			end)

			local curMotLabel = em.motion or 'static'
			for _, m in ipairs(cascadeEngine.MOTIONS) do if m.id == em.motion then curMotLabel = m.label end end
			addCycleRow(nextOrd(), 'Emitter Motion Path', curMotLabel, function()
				local items = {}
				for _, m in ipairs(cascadeEngine.MOTIONS) do
					table.insert(items, {label = m.label, onClick = function()
						for _, sel in ipairs(getSelectedEmitters()) do sel.motion = m.id end
						rebuildInspector()
					end})
				end
				modalHost:openMenu('animated emitter path', 'move the emitter through 3d space while radiating ripples', items)
			end)
			if (em.motion or 'static') ~= 'static' then
				addSliderRow(nextOrd(), 'Path Amplitude', 2, 50, tonumber(em.motionAmp) or 14, function(v) return string.format('%d st', math.round(v)) end, function(v)
					for _, sel in ipairs(getSelectedEmitters()) do sel.motionAmp = math.round(v) end
				end)
				addSliderRow(nextOrd(), 'Path Speed', 0.05, 2.5, tonumber(em.motionSpeed) or 0.4, function(v) return string.format('%.2f Hz', v) end, function(v)
					for _, sel in ipairs(getSelectedEmitters()) do sel.motionSpeed = v end
				end)
			end

			em.pos = em.pos or {0, 10, 0}
			em.rot = em.rot or {0, 0, 0}
			addCycleRow(nextOrd(), 'Position (X, Y, Z)', string.format('%.1f, %.1f, %.1f', em.pos[1], em.pos[2], em.pos[3]), function()
				modalHost:openTextInput({
					title = 'emitter 3d position (x, y, z)',
					initial = string.format('%.1f, %.1f, %.1f', em.pos[1], em.pos[2], em.pos[3]),
					onAccept = function(txt)
						local x, y, z = txt:match('([%-%.%d]+)%s*,%s*([%-%.%d]+)%s*,%s*([%-%.%d]+)')
						if x and y and z then
							em.pos = {tonumber(x), tonumber(y), tonumber(z)}
							rebuildInspector()
						end
					end,
				})
			end)
			addCycleRow(nextOrd(), 'Rotation (RX, RY, RZ)', string.format('%d, %d, %d deg', math.round(em.rot[1] or 0), math.round(em.rot[2] or 0), math.round(em.rot[3] or 0)), function()
				modalHost:openTextInput({
					title = 'emitter 3d rotation degrees (rx, ry, rz)',
					initial = string.format('%d, %d, %d', math.round(em.rot[1] or 0), math.round(em.rot[2] or 0), math.round(em.rot[3] or 0)),
					onAccept = function(txt)
						local rx, ry, rz = txt:match('([%-%.%d]+)%s*,%s*([%-%.%d]+)%s*,%s*([%-%.%d]+)')
						if rx and ry and rz then
							em.rot = {tonumber(rx), tonumber(ry), tonumber(rz)}
							rebuildInspector()
						end
					end,
				})
			end)

		elseif activeTab == 'color' then
			addCycleRow(nextOrd(), 'Color Blending Mode', (draft.colorMode == 'openBlock') and 'Open Block (Hard Split)' or 'Gradient (Smooth Ramp)', function()
				draft.colorMode = (draft.colorMode == 'openBlock') and 'gradient' or 'openBlock'
				rebuildInspector()
			end)

			local rampBar = Instance.new('Frame')
			rampBar.LayoutOrder = nextOrd()
			rampBar.Size = UDim2.new(1, -6, 0, 26)
			rampBar.BackgroundColor3 = common.color.black
			rampBar.ClipsDescendants = true
			rampBar.ZIndex = 8
			rampBar.Parent = scroll
			makeCorner(rampBar, 7)
			makeStroke(rampBar, common.color.stroke, 1, 0.2)

			local stopsSorted = {}
			for _, st in ipairs(em.stops or {}) do table.insert(stopsSorted, st) end
			table.sort(stopsSorted, function(a, b) return (tonumber(a.pos) or 0) < (tonumber(b.pos) or 0) end)

			local segs = 28
			for s = 0, segs - 1 do
				local u = (s + 0.5) / segs
				local r, g, b = cascadeEngine.sampleRamp(stopsSorted, u, draft.colorMode)
				local cell = Instance.new('Frame')
				cell.Position = UDim2.fromScale(s / segs, 0)
				cell.Size = UDim2.fromScale(1 / segs + 0.005, 1)
				cell.BackgroundColor3 = Color3.new(r, g, b)
				cell.BorderSizePixel = 0
				cell.ZIndex = 9
				cell.Parent = rampBar
			end

			addCycleRow(nextOrd(), 'Load Color Palette', 'Pick Preset...', function()
				local items = {}
				for _, pal in ipairs(COLOR_PALETTES) do
					table.insert(items, {label = pal.name, onClick = function()
						for _, sel in ipairs(getSelectedEmitters()) do
							sel.stops = common.deepCopy(pal.stops)
						end
						rebuildInspector()
					end})
				end
				modalHost:openMenu('color ramp presets', 'load a multi-stop gradient or pure open block palette', items)
			end)

			em.stops = em.stops or {{pos = 0, rgb = {0, 220, 255}}, {pos = 1, rgb = {255, 55, 165}}}
			for si, st in ipairs(em.stops) do
				local sRow = Instance.new('Frame')
				sRow.LayoutOrder = nextOrd()
				sRow.Size = UDim2.new(1, -6, 0, 32)
				sRow.BackgroundColor3 = common.color.tile
				sRow.BorderSizePixel = 0
				sRow.ZIndex = 8
				sRow.Parent = scroll
				makeCorner(sRow, 7)
				makeStroke(sRow, common.color.strokeDim, 1, 0.35)

				local c = st.rgb or {255, 255, 255}
				local sw = Instance.new('TextButton')
				sw.Position = UDim2.fromOffset(6, 5)
				sw.Size = UDim2.fromOffset(44, 22)
				sw.BackgroundColor3 = Color3.fromRGB(c[1] or 255, c[2] or 255, c[3] or 255)
				sw.AutoButtonColor = false
				sw.Text = ''
				sw.ZIndex = 9
				sw.Parent = sRow
				makeCorner(sw, 5)
				makeStroke(sw, common.color.white, 1, 0.3)
				sw.MouseButton1Click:Connect(function()
					local h, s, v = Color3.fromRGB(c[1] or 255, c[2] or 255, c[3] or 255):ToHSV()
					modalHost:openColorPicker(`stop {si} color`, {h * 100, s * 100, v * 100}, function(hsv)
						local col = common.hsvToColor3(hsv)
						st.rgb = {math.round(col.R * 255), math.round(col.G * 255), math.round(col.B * 255)}
						rebuildInspector()
					end)
				end)

				local posBtn = Instance.new('TextButton')
				posBtn.Position = UDim2.fromOffset(58, 5)
				posBtn.Size = UDim2.new(1, -98, 0, 22)
				posBtn.BackgroundColor3 = common.color.black
				posBtn.AutoButtonColor = false
				posBtn.FontFace = common.font.mono
				posBtn.Text = string.format('Stop %d   Pos: %d%%', si, math.round((tonumber(st.pos) or 0) * 100))
				posBtn.TextColor3 = common.color.textSoft
				posBtn.TextSize = 11
				posBtn.ZIndex = 9
				posBtn.Parent = sRow
				makeCorner(posBtn, 5)
				posBtn.InputBegan:Connect(function(inp)
					if inp.UserInputType == Enum.UserInputType.MouseButton1 then
						local function applyX(sx)
							local a = math.clamp((sx - posBtn.AbsolutePosition.X) / math.max(1, posBtn.AbsoluteSize.X), 0, 1)
							st.pos = math.round(a * 100) / 100
							posBtn.Text = string.format('Stop %d   Pos: %d%%', si, math.round(st.pos * 100))
						end
						applyX(inp.Position.X)
						if stopDrag then stopDrag() end
						stopDrag = common.startDragTracking(posBtn, applyX)
					end
				end)

				local delB = Instance.new('TextButton')
				delB.AnchorPoint = Vector2.new(1, 0.5)
				delB.Position = UDim2.new(1, -6, 0.5, 0)
				delB.Size = UDim2.fromOffset(26, 22)
				delB.BackgroundColor3 = common.color.bar
				delB.AutoButtonColor = false
				delB.FontFace = common.font.bold
				delB.Text = 'x'
				delB.TextColor3 = (#em.stops > 1) and common.color.red or common.color.textMuted
				delB.TextSize = 12
				delB.ZIndex = 9
				delB.Parent = sRow
				makeCorner(delB, 5)
				delB.MouseButton1Click:Connect(function()
					if #em.stops > 1 then
						table.remove(em.stops, si)
						rebuildInspector()
					end
				end)
			end

			addCycleRow(nextOrd(), '+ Add Color Stop', 'Add Stop (' .. tostring(#em.stops) .. ')', function()
				table.insert(em.stops, {pos = 1.0, rgb = {255, 255, 255}})
				for i, st in ipairs(em.stops) do
					st.pos = (#em.stops > 1) and ((i - 1) / (#em.stops - 1)) or 0
				end
				rebuildInspector()
			end)

		else

			addCycleRow(nextOrd(), 'Targeting Mode', (draft.targetMode == 'main') and 'Main (Per-Fixture)' or 'Pixel (Per-Cell / Sub-Fixture)', function()
				draft.targetMode = (draft.targetMode == 'main') and 'pixel' or 'main'
				rebuildViewportTargets()
				rebuildInspector()
			end)

			addCycleRow(nextOrd(), 'Target Group', tostring(draft.group or 'All Stage Lights / Selection'), function()
				local items = {{label = 'All Stage Lights', onClick = function() draft.group = nil; draft.selections = nil; rebuildViewportTargets(); rebuildInspector() end}}
				if shared and shared.showfile and shared.showfile.tabs then
					for _, tab in pairs(shared.showfile.tabs) do
						for _, pg in ipairs(tab.pages or {}) do
							for _, w in ipairs(pg.windows or {}) do
								if w.kind == 'group' and w.slots then
									for sk, sl in pairs(w.slots) do
										if sk ~= '1,1' and type(sl) == 'table' and sl.name then
											local path = `.../{w.name}/{sl.name}`
											table.insert(items, {label = `Group: {sl.name}`, onClick = function()
												draft.group = path
												rebuildViewportTargets()
												rebuildInspector()
											end})
										end
									end
								end
							end
						end
					end
				end
				modalHost:openMenu('target fixture group', 'choose which fixtures respond to this 3d cascade', items)
			end)

			addCycleRow(nextOrd(), 'Multi-Emitter Blend', tostring(draft.combineMode or 'max'):upper(), function()
				local cyc = {'max', 'add', 'override'}
				local idx = (table.find(cyc, draft.combineMode or 'max') or 1) % #cyc + 1
				draft.combineMode = cyc[idx]
				rebuildInspector()
			end)

			addCycleRow(nextOrd(), 'Write Dimmer Channel', draft.applyDim ~= false and 'ON' or 'OFF', function()
				draft.applyDim = (draft.applyDim == false)
				rebuildInspector()
			end)

			addCycleRow(nextOrd(), 'Write Color (RGB)', draft.applyColor ~= false and 'ON' or 'OFF', function()
				draft.applyColor = (draft.applyColor == false)
				rebuildInspector()
			end)

			addSliderRow(nextOrd(), 'Fade In / Out', 0, 3.0, tonumber(draft.fade) or 0.25, function(v) return string.format('%.2fs', v) end, function(v)
				draft.fade = v
			end)

			addCycleRow(nextOrd(), 'Fader: Manual Push', tostring(draft.progressFader or '(Auto Expand)'), function()
				openFaderBindingMenu('bind manual wave push fader', draft.progressFader, function(p)
					draft.progressFader = p
					rebuildInspector()
				end)
			end)
			addCycleRow(nextOrd(), 'Fader: Mix / Intensity', tostring(draft.mixFader or '(100% Full)'), function()
				openFaderBindingMenu('bind mix / intensity fader', draft.mixFader, function(p)
					draft.mixFader = p
					rebuildInspector()
				end)
			end)
			addCycleRow(nextOrd(), 'Fader: Speed / Rate', tostring(draft.speedFader or '(Emitter Rate)'), function()
				openFaderBindingMenu('bind speed / rate fader', draft.speedFader, function(p)
					draft.speedFader = p
					rebuildInspector()
				end)
			end)
			addCycleRow(nextOrd(), 'Fader: Radius / Spread', tostring(draft.radiusFader or '(Emitter Radius)'), function()
				openFaderBindingMenu('bind radius / spread fader', draft.radiusFader, function(p)
					draft.radiusFader = p
					rebuildInspector()
				end)
			end)
		end
	end

	rebuildInspector()
	syncLiveStagePreview()

	local visAccum = 0
	table.insert(conns, runService.RenderStepped:Connect(function(dt)
		if not vp or not vp.Parent then return end
		previewTime += dt

		if not userInput:GetFocusedTextBox() then
			local moveVec = Vector3.zero
			if userInput:IsKeyDown(Enum.KeyCode.W) then moveVec += cam.CFrame.LookVector end
			if userInput:IsKeyDown(Enum.KeyCode.S) then moveVec -= cam.CFrame.LookVector end
			if userInput:IsKeyDown(Enum.KeyCode.D) then moveVec += cam.CFrame.RightVector end
			if userInput:IsKeyDown(Enum.KeyCode.A) then moveVec -= cam.CFrame.RightVector end
			if userInput:IsKeyDown(Enum.KeyCode.E) then moveVec += Vector3.yAxis end
			if userInput:IsKeyDown(Enum.KeyCode.Q) then moveVec -= Vector3.yAxis end
			if moveVec.Magnitude > 0.01 then
				local spd = (userInput:IsKeyDown(Enum.KeyCode.LeftShift) and 70 or 32)
				camPos += moveVec.Unit * (spd * dt)
				cam.CFrame = CFrame.new(camPos) * CFrame.Angles(0, camYaw, 0) * CFrame.Angles(camPitch, 0, 0)
			end
		end

		visAccum += dt
		if visAccum < 0.033 then return end
		visAccum = 0

		ensureEmitterVisuals()
		local frame = cascadeEngine.prepareFrame(draft, previewTime, shared)

		for idx, em in ipairs(draft.emitters) do
			local vis = emitterVisuals[em.id]
			if vis then
				local cf = cascadeEngine.getEmitterCFrame(em, previewTime)
				local isSel = selectedSet[em.id] == true
				vis.core.CFrame = cf
				vis.core.Color = (em.enabled == false) and Color3.fromRGB(70, 70, 75) or (isSel and Color3.new(1, 1, 1) or Color3.fromRGB(160, 170, 185))
				vis.core.Size = isSel and Vector3.new(2.2, 2.2, 2.2) or Vector3.new(1.5, 1.5, 1.5)

				local prep = frame.emitters[idx]
				local rad = tonumber(em.radius) or 55
				local curWaveR = prep and (prep.manualMode and math.max(1.5, prep.travel) or math.max(2, (prep.travel % math.max(4, rad)))) or 8
				local sh = tostring(em.shape or 'sphere')
				vis.shell.CFrame = cf
				vis.shell.Transparency = (em.enabled == false) and 1 or 0.72
				local r, g, b = cascadeEngine.sampleRamp(em.stops, (previewTime * 0.25) % 1, draft.colorMode)
				vis.shell.Color = Color3.new(r, g, b)
				if sh == 'box' or sh == 'diamond' then
					vis.shell.Shape = Enum.PartType.Block
					vis.shell.Size = Vector3.new(curWaveR * 2, curWaveR * 2, curWaveR * 2)
				elseif sh == 'plane' then
					vis.shell.Shape = Enum.PartType.Block
					vis.shell.Size = Vector3.new(rad * 1.1, rad * 0.7, math.max(1.2, (tonumber(em.spacing) or 16) * (tonumber(em.thickness) or 0.4)))
					vis.shell.CFrame = cf * CFrame.new(0, 0, curWaveR)
				elseif sh == 'cylinder' then
					vis.shell.Shape = Enum.PartType.Cylinder
					vis.shell.Size = Vector3.new(24, curWaveR * 2, curWaveR * 2)
					vis.shell.CFrame = cf * CFrame.Angles(0, 0, math.pi * 0.5)
				else
					vis.shell.Shape = Enum.PartType.Ball
					vis.shell.Size = Vector3.new(curWaveR * 2, curWaveR * 2, curWaveR * 2)
				end
			end
		end

		local selCenter, selRot = getSelectedCenterAndCF()
		local distCam = (camPos - selCenter).Magnitude
		gizmoLen = math.clamp(distCam * 0.16, 3.0, 14.0)
		local thick = math.clamp(gizmoLen * 0.055, 0.16, 0.65)
		local showMove = (activeTool == 'move')
		local showRot = (activeTool == 'rotate')
		local axes = {Vector3.xAxis, Vector3.yAxis, Vector3.zAxis}

		for ax = 1, 3 do
			moveShafts[ax].Transparency = showMove and 0 or 1
			moveTips[ax].Transparency = showMove and 0 or 1
			if showMove then
				local dir = axes[ax]
				local mid = selCenter + dir * (gizmoLen * 0.5)
				moveShafts[ax].Size = Vector3.new(thick, thick, gizmoLen)
				moveShafts[ax].CFrame = CFrame.lookAt(mid, selCenter + dir * gizmoLen)
				moveTips[ax].Size = Vector3.new(thick * 3.1, thick * 3.1, thick * 3.1)
				moveTips[ax].CFrame = CFrame.new(selCenter + dir * gizmoLen)
			end
		end

		local ringR = gizmoLen * 0.88
		local segLen = (2 * math.pi * ringR / RING_SEGS) * 1.08
		for ax = 1, 3 do
			for s = 1, RING_SEGS do
				local seg = rotRings[ax][s]
				seg.Transparency = showRot and 0 or 1
				if showRot then
					local a0 = ((s - 1) / RING_SEGS) * math.pi * 2
					local a1 = (s / RING_SEGS) * math.pi * 2
					local function rPt(a)
						local ca, sa = math.cos(a) * ringR, math.sin(a) * ringR
						if ax == 1 then return selCenter + selRot:VectorToWorldSpace(Vector3.new(0, ca, sa))
						elseif ax == 2 then return selCenter + selRot:VectorToWorldSpace(Vector3.new(ca, 0, sa))
						else return selCenter + selRot:VectorToWorldSpace(Vector3.new(ca, sa, 0)) end
					end
					local p0, p1 = rPt(a0), rPt(a1)
					seg.Size = Vector3.new(thick * 0.85, thick * 0.85, segLen)
					seg.CFrame = CFrame.lookAt((p0 + p1) * 0.5, p1)
				end
			end
		end

		for i = 1, #vpTargets do
			local t = vpTargets[i]
			local inten, r, g, b, hit = cascadeEngine.evalAtPoint(frame, t.pos)
			if hit and inten > 0.02 then
				t.part.Color = Color3.new(
					math.clamp(0.12 + r * inten * 0.88, 0, 1),
					math.clamp(0.12 + g * inten * 0.88, 0, 1),
					math.clamp(0.12 + b * inten * 0.88, 0, 1)
				)
			else
				t.part.Color = Color3.fromRGB(36, 39, 48)
			end
		end

		local pEm = getPrimaryEmitter()
		hudLbl.Text = string.format('Tool: %s  |  Emitters: %d  |  Targets (%s): %d  |  Pos: %.1f, %.1f, %.1f',
			activeTool:upper(), #draft.emitters, tostring(draft.targetMode or 'pixel'), #vpTargets,
			pEm and pEm.pos[1] or 0, pEm and pEm.pos[2] or 0, pEm and pEm.pos[3] or 0)
	end))

	modal.cleanup = function()
		if effectEngine then effectEngine.stop('__preview__', true) end
		if stopDrag then stopDrag(); stopDrag = nil end
		for _, c in ipairs(conns) do
			if c and c.Connected then c:Disconnect() end
		end
		table.clear(conns)
	end
end

return editor
