--[[
  holds the interactive modal editors for effects, steps, groups, 3D fixture layout
  selection, laser presets, 12-beam laser frame editor, cue stacks, recipes, store filter,
  gobo/texture pickers, and timecode editing
]]
local runService = game:GetService('RunService')
local userInput = game:GetService('UserInputService')
local poolPickers = require(script.Parent:WaitForChild('PoolPickers'))
local editors = {}

local shared = nil
local common = nil
local fixtureEngine = nil
local effectEngine = nil
local stepEngine = nil
local timecodeEngine = nil

function editors.init(sharedMod, commonMod, fixMod, fxMod, stepMod, tcMod)
	shared = sharedMod
	common = commonMod
	fixtureEngine = fixMod
	effectEngine = fxMod
	stepEngine = stepMod
	timecodeEngine = tcMod
	poolPickers.init(sharedMod, commonMod, fixMod)
	editors.openShapeDrawer = poolPickers.openShapeDrawer
	editors.openPyroSlotPicker = poolPickers.openPyroSlotPicker
	editors.openFireworkSlotPicker = poolPickers.openFireworkSlotPicker
	editors.openGoboSlotPicker = poolPickers.openGoboSlotPicker
end

local function makeCorner(p, r)
	local c = Instance.new('UICorner')
	c.CornerRadius = UDim.new(0, r or 12)
	c.Parent = p
	return c
end

local function makeStroke(p, col, thick)
	local s = Instance.new('UIStroke')
	s.Color = col or common.color.stroke
	s.Thickness = thick or 2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	s.Parent = p
	return s
end

local function lt(s)
	return (shared and shared.locale and shared.locale.t) and shared.locale.t(s) or s
end

local function makeParamCard(parent, title, valStr, isSet, isRequired, onClick, onClear)
	local card = Instance.new('TextButton')
	card.BackgroundColor3 = isSet and Color3.fromRGB(28, 30, 36) or common.color.tile
	card.Text = ''
	card.AutoButtonColor = false
	card.ClipsDescendants = true
	card.ZIndex = 4
	card.Parent = parent
	makeCorner(card, 12)
	makeStroke(card, isSet and common.color.white or common.color.stroke, 1.5)

	local accentBar = Instance.new('Frame')
	accentBar.Position = UDim2.fromOffset(0, 12)
	accentBar.Size = UDim2.new(0, 4, 1, -24)
	accentBar.BackgroundColor3 = isSet and common.color.white or common.color.strokeDim
	accentBar.BorderSizePixel = 0
	accentBar.ZIndex = 5
	accentBar.Parent = card
	makeCorner(accentBar, 2)

	local titleLbl = Instance.new('TextLabel')
	titleLbl.Position = UDim2.fromOffset(18, 12)
	titleLbl.Size = UDim2.new(1, -60, 0, 24)
	titleLbl.BackgroundTransparency = 1
	titleLbl.FontFace = common.font.semiBold
	titleLbl.RichText = true
	local dispTitle = string.upper(lt(title))
	titleLbl.Text = isRequired and (`{dispTitle} <font color="#E1E433"><b>*</b></font>`) or dispTitle
	titleLbl.TextColor3 = common.color.textDim
	titleLbl.TextSize = 13
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left
	titleLbl.ZIndex = 5
	titleLbl.Parent = card

	local valLbl = Instance.new('TextLabel')
	valLbl.AnchorPoint = Vector2.new(0, 1)
	valLbl.Position = UDim2.new(0, 18, 1, -12)
	valLbl.Size = UDim2.new(1, -60, 0, 32)
	valLbl.BackgroundTransparency = 1
	valLbl.FontFace = common.font.bold
	valLbl.Text = isSet and lt(tostring(valStr)) or lt('none')
	valLbl.TextColor3 = isSet and common.color.white or common.color.textMuted
	valLbl.TextSize = 21
	valLbl.TextXAlignment = Enum.TextXAlignment.Left
	valLbl.TextTruncate = Enum.TextTruncate.AtEnd
	valLbl.ZIndex = 5
	valLbl.Parent = card

	if isSet and onClear then
		local clr = Instance.new('TextButton')
		clr.AnchorPoint = Vector2.new(1, 0.5)
		clr.Position = UDim2.new(1, -12, 0.5, 0)
		clr.Size = UDim2.fromOffset(30, 30)
		clr.BackgroundColor3 = common.color.black
		clr.AutoButtonColor = false
		clr.FontFace = common.font.bold
		clr.Text = '×'
		clr.TextColor3 = common.color.red
		clr.TextSize = 24
		clr.ZIndex = 6
		clr.Parent = topHalf
		makeCorner(clr, 8)
		clr.MouseButton1Click:Connect(function()
			onClear()
		end)
	end

	card.MouseButton1Click:Connect(function()
		if onClick then onClick() end
	end)

	return card
end

function editors.openLayoutEditor(modalHost, fixtureName, modName, onCommit)
	local unitList = fixtureEngine.getUnits(fixtureName, modName)
	local nodeCount = #unitList

	local orderedNodes = {}
	local indexPos = {}
	local paintMode = 'paint'
	local camSpeed = 35
	local conns = {}

	local modal = modalHost:openCustom({
		title = `layout of '{fixtureName} / {modName}'`,
		dimTitle = true,
		width = 1040,
		height = 760,
		helpKey = 'select',

		lockMovement = true,
		actions = {
			{kind = 'close'},
			{
				kind = 'accept',
				onClick = function()
					modalHost:closeTop()
					if onCommit then
						onCommit(orderedNodes)
					end
				end,
			},
		},
	})

	local vpBg = Instance.new('Frame')
	vpBg.Position = UDim2.fromOffset(0, 6)
	vpBg.Size = UDim2.new(1, 0, 1, -86)
	vpBg.BackgroundColor3 = Color3.new(1, 1, 1)
	vpBg.BorderSizePixel = 0
	vpBg.ClipsDescendants = true
	vpBg.ZIndex = 4
	vpBg.Parent = modal.body
	makeCorner(vpBg, 16)

	local skyGrad = Instance.new('UIGradient')
	skyGrad.Rotation = 90
	skyGrad.Color = ColorSequence.new(Color3.fromRGB(28, 31, 40), Color3.fromRGB(14, 16, 22))
	skyGrad.Parent = vpBg
	makeStroke(vpBg, common.color.stroke, 2, 0.2)

	local vpHint = Instance.new('TextLabel')
	vpHint.Position = UDim2.fromOffset(14, 10)
	vpHint.Size = UDim2.new(1, -28, 0, 22)
	vpHint.BackgroundTransparency = 1
	vpHint.FontFace = common.font.medium
	vpHint.Text = lt('click / drag: paint order | right-drag: orbit | wasd + q/e: fly')
	vpHint.TextColor3 = common.color.textDim
	vpHint.TextSize = 13
	vpHint.TextXAlignment = Enum.TextXAlignment.Left
	vpHint.ZIndex = 7
	vpHint.Parent = vpBg

	local vp = Instance.new('ViewportFrame')
	vp.Size = UDim2.fromScale(1, 1)
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(220, 220, 220)
	vp.LightColor = Color3.fromRGB(255, 255, 255)
	vp.ZIndex = 5
	vp.Parent = vpBg

	local world = Instance.new('WorldModel')
	world.Parent = vp

	local mapSnap = game:GetService('ReplicatedStorage'):FindFirstChild('BlurMapSnapshot')
	if mapSnap then
		mapSnap:Clone().Parent = world
	end

	local sumPos = Vector3.zero
	local minP = Vector3.new(math.huge, math.huge, math.huge)
	local maxP = Vector3.new(-math.huge, -math.huge, -math.huge)
	local positions = {}
	for i = 1, nodeCount do
		local u = unitList[i]
		local p = fixtureEngine.getUnitPosition(u)
		local sz = fixtureEngine.getUnitSize(u)
		positions[i] = p
		sumPos += p
		minP = Vector3.new(math.min(minP.X, p.X), math.min(minP.Y, p.Y), math.min(minP.Z, p.Z))
		maxP = Vector3.new(math.max(maxP.X, p.X), math.max(maxP.Y, p.Y), math.max(maxP.Z, p.Z))
		local proxy = Instance.new('Part')
		proxy.Anchored = true
		proxy.Size = Vector3.new(math.clamp(sz.X, 0.14, 3), math.clamp(sz.Y, 0.14, 3), math.clamp(sz.Z, 0.14, 3))
		proxy.Position = p
		proxy.Color = Color3.fromRGB(70, 76, 92)
		proxy.Material = Enum.Material.SmoothPlastic
		proxy.Transparency = 1
		proxy.CanCollide = false
		proxy.Parent = world
	end
	local center = nodeCount > 0 and (sumPos / nodeCount) or Vector3.zero

	local maxDist = 6
	for _, p in positions do
		maxDist = math.max(maxDist, (p - center).Magnitude)
	end

	local spanX = nodeCount > 0 and math.max(0, maxP.X - minP.X) or 0
	local spanY = nodeCount > 0 and math.max(0, maxP.Y - minP.Y) or 0
	local spanZ = nodeCount > 0 and math.max(0, maxP.Z - minP.Z) or 0
	local maxXZ = math.max(spanX, spanZ)
	local isFlatLayout = (nodeCount > 1 and maxXZ > 1 and spanY < maxXZ * 0.25)

	local cam = Instance.new('Camera')
	cam.FieldOfView = 55
	local camPos
	if isFlatLayout then

		local elev = math.clamp(maxDist * 1.15 + 6, 10, 68)
		local back = math.clamp(maxDist * 0.85 + 4, 6, 52)
		camPos = center + Vector3.new(0, elev, back)
	else
		local distZ = math.clamp(maxDist * 1.2 + 5, 8, 44)
		camPos = center + Vector3.new(0, maxDist * 0.22 + 2.5, distZ)
	end
	local lookDir = (center - camPos).Unit
	local camYaw = math.atan2(-lookDir.X, -lookDir.Z)
	local camPitch = math.asin(math.clamp(lookDir.Y, -0.95, 0.95))
	cam.CFrame = CFrame.new(camPos) * CFrame.Angles(0, camYaw, 0) * CFrame.Angles(camPitch, 0, 0)
	cam.Parent = vp
	vp.CurrentCamera = cam

	local nodesLayer = Instance.new('Frame')
	nodesLayer.Size = UDim2.fromScale(1, 1)
	nodesLayer.BackgroundTransparency = 1
	nodesLayer.ClipsDescendants = true
	nodesLayer.ZIndex = 6
	nodesLayer.Parent = vpBg

	local nodeButtons = {}
	local nodeStrokes = {}
	local painting = false
	local orbiting = false
	local lastMouse = nil

	local function renumberAll()
		table.clear(indexPos)
		for ord, uIdx in orderedNodes do
			indexPos[uIdx] = ord
		end
		for uIdx, btn in nodeButtons do
			local ord = indexPos[uIdx]
			local st = nodeStrokes[uIdx]
			if ord then
				btn.BackgroundColor3 = common.color.white
				btn.BackgroundTransparency = 0
				btn.Text = tostring(ord)
				btn.TextColor3 = common.color.black
				if st then st.Color = common.color.white end
			else
				btn.BackgroundColor3 = Color3.fromRGB(132, 136, 146)
				btn.BackgroundTransparency = 0.15
				btn.Text = ''
				if st then st.Color = Color3.fromRGB(200, 205, 215) end
			end
		end
	end

	local function touchUnit(uIdx)
		if paintMode == 'paint' then
			if not indexPos[uIdx] then
				table.insert(orderedNodes, uIdx)
				renumberAll()
			end
		else
			local ord = indexPos[uIdx]
			if ord then
				table.remove(orderedNodes, ord)
				renumberAll()
			end
		end
	end

	for i = 1, nodeCount do
		local b = Instance.new('TextButton')
		b.Name = tostring(i)
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Size = UDim2.fromOffset(30, 30)
		b.BackgroundColor3 = Color3.fromRGB(132, 136, 146)
		b.BackgroundTransparency = 0.15
		b.AutoButtonColor = false
		b.FontFace = common.font.bold
		b.Text = ''
		b.TextSize = 15
		b.TextColor3 = common.color.black
		b.ZIndex = 7
		b.Parent = nodesLayer
		makeCorner(b, 999)
		nodeStrokes[i] = makeStroke(b, Color3.fromRGB(200, 205, 215), 2)

		b.InputBegan:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
				painting = true
				touchUnit(i)
			end
		end)
		b.MouseEnter:Connect(function()
			if painting then
				touchUnit(i)
			end
		end)
		nodeButtons[i] = b
	end

	local orbitStopTracking = nil
	vpBg.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			painting = true
		elseif inp.UserInputType == Enum.UserInputType.MouseButton2 then
			orbiting = true
			lastMouse = inp.Position

			if orbitStopTracking then orbitStopTracking() end
			orbitStopTracking = common.startDragTracking(vpBg, function(x, y)
				if not orbiting then return end
				local delta = Vector2.new(x - lastMouse.X, y - lastMouse.Y)
				lastMouse = Vector2.new(x, y)
				camYaw -= delta.X * 0.005
				camPitch = math.clamp(camPitch - delta.Y * 0.005, -1.45, 1.45)
			end)
		end
	end)

	table.insert(conns, userInput.InputChanged:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseWheel then
			camPos += cam.CFrame.LookVector * (inp.Position.Z * (camSpeed * 0.12))
		end
	end))

	table.insert(conns, userInput.InputEnded:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			painting = false
		elseif inp.UserInputType == Enum.UserInputType.MouseButton2 then
			orbiting = false
			if orbitStopTracking then
				orbitStopTracking()
				orbitStopTracking = nil
			end
		end
	end))

	table.insert(conns, runService.RenderStepped:Connect(function(dt)
		local cf = CFrame.new(camPos) * CFrame.Angles(0, camYaw, 0) * CFrame.Angles(camPitch, 0, 0)
		local move = Vector3.zero
		if not userInput:GetFocusedTextBox() then
			if userInput:IsKeyDown(Enum.KeyCode.W) then move += cf.LookVector end
			if userInput:IsKeyDown(Enum.KeyCode.S) then move -= cf.LookVector end
			if userInput:IsKeyDown(Enum.KeyCode.D) then move += cf.RightVector end
			if userInput:IsKeyDown(Enum.KeyCode.A) then move -= cf.RightVector end
			if userInput:IsKeyDown(Enum.KeyCode.E) then move += Vector3.yAxis end
			if userInput:IsKeyDown(Enum.KeyCode.Q) then move -= Vector3.yAxis end
		end
		if move.Magnitude > 0 then
			camPos += move.Unit * camSpeed * dt
		end
		cam.CFrame = CFrame.new(camPos) * CFrame.Angles(0, camYaw, 0) * CFrame.Angles(camPitch, 0, 0)

		local absSize = nodesLayer.AbsoluteSize
		if absSize.X <= 1 or absSize.Y <= 1 then return end
		local fovRad = math.rad(cam.FieldOfView)
		local halfH = math.tan(fovRad * 0.5)
		local aspect = absSize.X / absSize.Y
		local halfW = halfH * aspect

		for i, worldPos in positions do
			local btn = nodeButtons[i]
			local rel = cam.CFrame:PointToObjectSpace(worldPos)
			if rel.Z < -0.2 then
				local depth = -rel.Z
				local sx = 0.5 + (rel.X / (depth * halfW)) * 0.5
				local sy = 0.5 - (rel.Y / (depth * halfH)) * 0.5
				btn.Visible = (sx >= -0.05 and sx <= 1.05 and sy >= -0.05 and sy <= 1.05)
				btn.Position = UDim2.fromScale(sx, sy)
				local minPx = nodeCount > 40 and 14 or 20
				local px = math.clamp(math.round(620 / depth), minPx, 44)
				btn.Size = UDim2.fromOffset(px, px)
				btn.TextSize = math.clamp(math.round(px * 0.5), 10, 15)
				btn.ZIndex = math.clamp(math.round(500 - depth), 7, 490)
			else
				btn.Visible = false
			end
		end
	end))

	local ctrl = Instance.new('Frame')
	ctrl.AnchorPoint = Vector2.new(0, 1)
	ctrl.Position = UDim2.new(0, 0, 1, -4)
	ctrl.Size = UDim2.new(1, 0, 0, 62)
	ctrl.BackgroundTransparency = 1
	ctrl.ZIndex = 6
	ctrl.Parent = modal.body

	local seg = Instance.new('Frame')
	seg.Position = UDim2.fromOffset(0, 8)
	seg.Size = UDim2.fromOffset(200, 48)
	seg.BackgroundColor3 = common.color.tile
	seg.BorderSizePixel = 0
	seg.ZIndex = 6
	seg.Parent = ctrl
	makeCorner(seg, 12)

	local paintBtn = Instance.new('TextButton')
	paintBtn.Size = UDim2.fromScale(0.5, 1)
	paintBtn.BackgroundTransparency = 1
	paintBtn.FontFace = common.font.bold
	paintBtn.Text = lt('paint')
	paintBtn.TextColor3 = common.color.white
	paintBtn.TextSize = 20
	paintBtn.ZIndex = 7
	paintBtn.Parent = seg

	local eraseBtn = Instance.new('TextButton')
	eraseBtn.Position = UDim2.fromScale(0.5, 0)
	eraseBtn.Size = UDim2.fromScale(0.5, 1)
	eraseBtn.BackgroundTransparency = 1
	eraseBtn.FontFace = common.font.regular
	eraseBtn.Text = lt('erase')
	eraseBtn.TextColor3 = common.color.textDim
	eraseBtn.TextSize = 20
	eraseBtn.ZIndex = 7
	eraseBtn.Parent = seg

	local function refreshMode()
		paintBtn.FontFace = paintMode == 'paint' and common.font.bold or common.font.regular
		paintBtn.TextColor3 = paintMode == 'paint' and common.color.white or common.color.textDim
		eraseBtn.FontFace = paintMode == 'erase' and common.font.bold or common.font.regular
		eraseBtn.TextColor3 = paintMode == 'erase' and common.color.white or common.color.textDim
	end
	paintBtn.MouseButton1Click:Connect(function() paintMode = 'paint'; refreshMode() end)
	eraseBtn.MouseButton1Click:Connect(function() paintMode = 'erase'; refreshMode() end)

	local allSelBtn = Instance.new('TextButton')
	allSelBtn.Position = UDim2.fromOffset(212, 8)
	allSelBtn.Size = UDim2.fromOffset(118, 48)
	allSelBtn.BackgroundColor3 = common.color.tile
	allSelBtn.AutoButtonColor = false
	allSelBtn.FontFace = common.font.bold
	allSelBtn.Text = lt('select all')
	allSelBtn.TextColor3 = Color3.fromRGB(95, 225, 255)
	allSelBtn.TextSize = 18
	allSelBtn.ZIndex = 7
	allSelBtn.Parent = ctrl
	makeCorner(allSelBtn, 12)
	allSelBtn.MouseButton1Click:Connect(function()
		table.clear(orderedNodes)
		for i = 1, nodeCount do
			table.insert(orderedNodes, i)
		end
		renumberAll()
	end)

	local clrSelBtn = Instance.new('TextButton')
	clrSelBtn.Position = UDim2.fromOffset(338, 8)
	clrSelBtn.Size = UDim2.fromOffset(90, 48)
	clrSelBtn.BackgroundColor3 = common.color.tile
	clrSelBtn.AutoButtonColor = false
	clrSelBtn.FontFace = common.font.bold
	clrSelBtn.Text = lt('clear')
	clrSelBtn.TextColor3 = common.color.red
	clrSelBtn.TextSize = 18
	clrSelBtn.ZIndex = 7
	clrSelBtn.Parent = ctrl
	makeCorner(clrSelBtn, 12)
	clrSelBtn.MouseButton1Click:Connect(function()
		table.clear(orderedNodes)
		renumberAll()
	end)

	local spdTrack = Instance.new('TextButton')
	spdTrack.Position = UDim2.fromOffset(446, 24)
	spdTrack.Size = UDim2.fromOffset(230, 16)
	spdTrack.BackgroundColor3 = common.color.black
	spdTrack.Text = ''
	spdTrack.AutoButtonColor = false
	spdTrack.BorderSizePixel = 0
	spdTrack.ZIndex = 6
	spdTrack.Parent = ctrl
	makeCorner(spdTrack, 8)
	makeStroke(spdTrack, common.color.stroke, 2)

	local spdFill = Instance.new('Frame')
	spdFill.Size = UDim2.fromScale(0.4, 1)
	spdFill.BackgroundColor3 = common.color.white
	spdFill.BorderSizePixel = 0
	spdFill.ZIndex = 7
	spdFill.Parent = spdTrack
	makeCorner(spdFill, 8)

	local spdDrag = false
	local spdStopTracking = nil
	local function setSpeedX(sx)
		local f = math.clamp((sx - spdTrack.AbsolutePosition.X) / math.max(1, spdTrack.AbsoluteSize.X), 0, 1)
		camSpeed = 5 + f * 85
		spdFill.Size = UDim2.fromScale(f, 1)
	end
	spdTrack.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 then
			spdDrag = true
			setSpeedX(inp.Position.X)

			if spdStopTracking then spdStopTracking() end
			spdStopTracking = common.startDragTracking(spdTrack, function(x)
				if spdDrag then
					setSpeedX(x)
				end
			end)
		end
	end)
	table.insert(conns, userInput.InputEnded:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 then
			spdDrag = false
			if spdStopTracking then
				spdStopTracking()
				spdStopTracking = nil
			end
		end
	end))

	local hint = Instance.new('TextLabel')
	hint.AnchorPoint = Vector2.new(1, 0.5)
	hint.Position = UDim2.new(1, -10, 0.5, 0)
	hint.Size = UDim2.fromOffset(220, 36)
	hint.BackgroundTransparency = 1
	hint.FontFace = common.font.semiBold
	hint.Text = lt('cam speed')
	hint.TextColor3 = common.color.textDim
	hint.TextSize = 15
	hint.TextTruncate = Enum.TextTruncate.AtEnd
	hint.TextXAlignment = Enum.TextXAlignment.Right
	hint.ZIndex = 6
	hint.Parent = ctrl

	modal.cleanup = function()
		for _, c in conns do c:Disconnect() end
		if orbitStopTracking then
			orbitStopTracking()
			orbitStopTracking = nil
		end
		if spdStopTracking then
			spdStopTracking()
			spdStopTracking = nil
		end
	end
end

function editors.openFixtureSelectionWizard(modalHost, onDone)
	local rawItems = fixtureEngine.getAvailableFixtures()
	local pickerItems = {}
	for _, fxName in rawItems do
		if not shared.hasScope or shared.hasScope(shared.getFixtureScope(fxName)) then
			table.insert(pickerItems, fxName)
		end
	end
	if #pickerItems == 0 then
		modalHost:openAlert('no fixtures found', 'no permitted fixtures available for your role')
		return
	end

	modalHost:openGridPicker({
		title = 'new fixture selection',
		subtitle = 'choose a fixture',
		items = pickerItems,
		fillRows = 4,
		helpKey = 'select',
		onSelect = function(fixtureName)
			local mods = fixtureEngine.getModulesForFixture(fixtureName)
			modalHost:openGridPicker({
				title = 'new fixture selection',
				subtitle = `choose a module of the '{fixtureName}' fixture`,
				items = mods,
				fillRows = 1,
				onSelect = function(modName)
					local menuItems = {
						{
							label = 'select everything',
							onClick = function()
								shared.setSelection({fixture = fixtureName, module = modName, all = true})
								if onDone then onDone() end
							end,
						},
						{
							label = 'launch editor',
							onClick = function()
								editors.openLayoutEditor(modalHost, fixtureName, modName, function(indices)
									if #indices > 0 then
										shared.setSelection({fixture = fixtureName, module = modName, all = false, indices = indices})
									end
									if onDone then onDone() end
								end)
							end,
						},
					}
					if fixtureName == 'laser' and shared.addonsUi then
						table.insert(menuItems, {
							label = 'laser fx settings',
							onClick = function()
								shared.addonsUi.openAddonsModal(modalHost, 'lasers')
							end,
						})
					end
					if #shared.selections > 0 then
						table.insert(menuItems, {
							label = 'add everything',
							onClick = function()
								shared.addSelection({fixture = fixtureName, module = modName, all = true})
								if onDone then onDone() end
							end,
						})
						table.insert(menuItems, {
							label = 'add via editor',
							onClick = function()
								editors.openLayoutEditor(modalHost, fixtureName, modName, function(indices)
									if #indices > 0 then
										shared.addSelection({fixture = fixtureName, module = modName, all = false, indices = indices})
									end
									if onDone then onDone() end
								end)
							end,
						})
					end
					modalHost:openMenu('new fixture selection', `do what with '{fixtureName} / {modName}'?`, menuItems, nil, true)
				end,
			})
		end,
	})
end

function editors.openGroupEditor(modalHost, existingSlot, onSave)
	local isEdit = existingSlot ~= nil
	local currentSels = common.deepCopy(shared.selections)
	local included = {}
	local hasSpeakerSel = false
	for i = 1, #currentSels do
		included[i] = true
		local fxLow = tostring(currentSels[i].fixture or ''):lower()
		if fxLow == 'speakers' or fxLow == 'speaker' then
			hasSpeakerSel = true
		end
	end
	local selectedSpeakerRole = (existingSlot and existingSlot.speakerRole) or 'full'

	local modal = modalHost:openCustom({
		title = isEdit and `editing the '{existingSlot.name}' group` or 'new group',
		dimTitle = true,
		width = 968,
		height = 520,
		helpKey = 'groups',
		actions = {
			{kind = 'close'},
			{
				kind = 'accept',
				onClick = function()
					local out = {}
					for i, sel in currentSels do
						if included[i] then
							table.insert(out, sel)
						end
					end
					if #out == 0 then
						modalHost:openAlert('no selections', 'select fixtures before saving a group')
						return
					end
					modalHost:closeTop()
					local roleArg = hasSpeakerSel and selectedSpeakerRole or nil
					if isEdit then
						onSave(existingSlot.name, out, roleArg)
					else
						modalHost:openTextInput({
							title = 'making a new group',
							subtitle = 'input a name for it',
							validate = function(txt)
								if #txt:gsub('%s+', '') == 0 then return false, 'invalid name', "name can't be empty" end
								return true
							end,
							onAccept = function(name)
								onSave(name:gsub('^%s+', ''):gsub('%s+$', ''), out, roleArg)
							end,
						})
					end
				end,
			},
		},
	})

	local function countSelInstances(sel)
		if sel.all then
			return #fixtureEngine.getUnits(sel.fixture, sel.module)
		end
		return #(sel.indices or {})
	end

	if hasSpeakerSel then
		local roleBar = Instance.new('Frame')
		roleBar.Name = 'SpeakerRoleBar'
		roleBar.AnchorPoint = Vector2.new(0, 1)
		roleBar.Position = UDim2.new(0, 0, 1, 0)
		roleBar.Size = UDim2.new(1, 0, 0, 44)
		roleBar.BackgroundColor3 = common.color.tile
		roleBar.BorderSizePixel = 0
		roleBar.ZIndex = 8
		roleBar.Parent = modal.body
		makeCorner(roleBar, 10)
		makeStroke(roleBar, common.color.stroke, 1.5, 0.25)

		local rLbl = Instance.new('TextLabel')
		rLbl.Position = UDim2.fromOffset(14, 0)
		rLbl.Size = UDim2.fromOffset(150, 44)
		rLbl.BackgroundTransparency = 1
		rLbl.FontFace = common.font.bold
		rLbl.Text = lt('speaker role')
		rLbl.TextColor3 = common.color.white
		rLbl.TextSize = 14
		rLbl.TextXAlignment = Enum.TextXAlignment.Left
		rLbl.ZIndex = 9
		rLbl.Parent = roleBar

		local roleOpts = {
			{id = 'full', label = 'full range'},
			{id = 'sub',  label = 'subwoofer'},
			{id = 'top',  label = 'top'},
		}
		local rBtns = {}
		local function refreshRoles()
			for _, bInfo in ipairs(rBtns) do
				local on = (selectedSpeakerRole == bInfo.id)
				bInfo.btn.BackgroundColor3 = on and common.color.white or common.color.black
				bInfo.btn.TextColor3 = on and common.color.black or common.color.textDim
			end
		end
		for idx, ro in ipairs(roleOpts) do
			local rb = Instance.new('TextButton')
			rb.Position = UDim2.fromOffset(170 + (idx - 1) * 144, 7)
			rb.Size = UDim2.fromOffset(136, 30)
			rb.BackgroundColor3 = common.color.black
			rb.AutoButtonColor = false
			rb.FontFace = common.font.semiBold
			rb.Text = lt(ro.label)
			rb.TextColor3 = common.color.textDim
			rb.TextSize = 13
			rb.BorderSizePixel = 0
			rb.ZIndex = 9
			rb.Parent = roleBar
			makeCorner(rb, 8)
			makeStroke(rb, common.color.strokeDim, 1, 0.3)
			table.insert(rBtns, {id = ro.id, btn = rb})
			rb.MouseButton1Click:Connect(function()
				selectedSpeakerRole = ro.id
				refreshRoles()
			end)
		end
		refreshRoles()
	end

	local function renderCard(parent, sel, idx, clickable)
		local isOn = not clickable or included[idx]
		local card = Instance.new('TextButton')
		card.Size = UDim2.new(1, -12, 0, 96)
		card.BackgroundColor3 = isOn and common.color.cardSetBot or common.color.tile
		card.Text = ''
		card.AutoButtonColor = false
		card.ClipsDescendants = true
		card.ZIndex = 4
		card.Parent = parent
		makeCorner(card, 14)

		local top = Instance.new('Frame')
		top.Size = UDim2.new(1, 0, 0.5, 0)
		top.BackgroundColor3 = isOn and common.color.cardSetTop or common.color.cardTop
		top.BorderSizePixel = 0
		top.ZIndex = 4
		top.Parent = card

		local tLbl = Instance.new('TextLabel')
		tLbl.Position = UDim2.fromOffset(16, 0)
		tLbl.Size = UDim2.new(1, -50, 1, 0)
		tLbl.BackgroundTransparency = 1
		tLbl.FontFace = common.font.regular
		tLbl.Text = `{sel.fixture} / {sel.module}`
		tLbl.TextColor3 = isOn and common.color.white or common.color.textDim
		tLbl.TextSize = 22
		tLbl.TextXAlignment = Enum.TextXAlignment.Left
		tLbl.ZIndex = 5
		tLbl.Parent = top

		local badge = common.makeIcon(top, isOn and 'check' or 'x', 20, isOn and common.color.white or common.color.textDim, 5)
		badge.AnchorPoint = Vector2.new(1, 0.5)
		badge.Position = UDim2.new(1, -16, 0.5, 0)

		local cnt = countSelInstances(sel)
		local bLbl = Instance.new('TextLabel')
		bLbl.AnchorPoint = Vector2.new(0, 1)
		bLbl.Position = UDim2.new(0, 16, 1, 0)
		bLbl.Size = UDim2.new(1, -24, 0.5, 0)
		bLbl.BackgroundTransparency = 1
		bLbl.FontFace = common.font.bold
		bLbl.Text = `{cnt} {lt(cnt == 1 and 'instance' or 'instances')}`
		bLbl.TextColor3 = isOn and common.color.white or common.color.textDim
		bLbl.TextSize = 22
		bLbl.TextXAlignment = Enum.TextXAlignment.Left
		bLbl.ZIndex = 5
		bLbl.Parent = card

		if clickable then
			card.MouseButton1Click:Connect(function()
				included[idx] = not included[idx]
				local nowOn = included[idx]
				card.BackgroundColor3 = nowOn and common.color.cardSetBot or common.color.tile
				top.BackgroundColor3 = nowOn and common.color.cardSetTop or common.color.cardTop
				tLbl.TextColor3 = nowOn and common.color.white or common.color.textDim
				bLbl.TextColor3 = nowOn and common.color.white or common.color.textDim
				badge:Destroy()
				badge = common.makeIcon(top, nowOn and 'check' or 'x', 20, nowOn and common.color.white or common.color.textDim, 5)
				badge.AnchorPoint = Vector2.new(1, 0.5)
				badge.Position = UDim2.new(1, -16, 0.5, 0)
			end)
		end
	end

	if not isEdit then
		if #currentSels == 0 then
			local nonePill = Instance.new('TextLabel')
			nonePill.Size = UDim2.new(1, 0, 0, 66)
			nonePill.BackgroundColor3 = common.color.cardSetBot
			nonePill.FontFace = common.font.bold
			nonePill.Text = lt('no new selections')
			nonePill.TextColor3 = common.color.white
			nonePill.TextSize = 24
			nonePill.ZIndex = 4
			nonePill.Parent = modal.body
			makeCorner(nonePill, 14)
		else
			local sc = Instance.new('ScrollingFrame')
			sc.Size = UDim2.fromScale(1, 1)
			sc.BackgroundTransparency = 1
			sc.BorderSizePixel = 0
			sc.ScrollBarThickness = 6
			sc.ScrollBarImageColor3 = common.color.scroll
			sc.AutomaticCanvasSize = Enum.AutomaticSize.Y
			sc.CanvasSize = UDim2.new(0, 0, 0, 0)
			sc.ZIndex = 4
			sc.Parent = modal.body
			local ul = Instance.new('UIListLayout')
			ul.Padding = UDim.new(0, 12)
			ul.Parent = sc
			for i, sel in currentSels do
				renderCard(sc, sel, i, true)
			end
		end
	else

		local leftHdr = Instance.new('TextLabel')
		leftHdr.Size = UDim2.new(0.46, 0, 0, 48)
		leftHdr.BackgroundColor3 = common.color.cardSetBot
		leftHdr.FontFace = common.font.bold
		leftHdr.Text = lt(#currentSels > 0 and 'new selections' or 'no new selections')
		leftHdr.TextColor3 = common.color.white
		leftHdr.TextSize = 22
		leftHdr.ZIndex = 4
		leftHdr.Parent = modal.body
		makeCorner(leftHdr, 12)

		local arr = common.makeIcon(modal.body, 'triRight', 24, common.color.textDim, 4)
		arr.AnchorPoint = Vector2.new(0.5, 0.5)
		arr.Position = UDim2.new(0.5, 0, 0, 24)

		local rightHdr = Instance.new('TextLabel')
		rightHdr.Position = UDim2.fromScale(0.54, 0)
		rightHdr.Size = UDim2.new(0.46, 0, 0, 48)
		rightHdr.BackgroundColor3 = common.color.tile
		rightHdr.FontFace = common.font.bold
		rightHdr.Text = lt('selections to overwrite')
		rightHdr.TextColor3 = common.color.textDim
		rightHdr.TextSize = 22
		rightHdr.ZIndex = 4
		rightHdr.Parent = modal.body
		makeCorner(rightHdr, 12)

		local leftSc = Instance.new('ScrollingFrame')
		leftSc.Position = UDim2.fromOffset(0, 62)
		leftSc.Size = UDim2.new(0.46, 0, 1, -62)
		leftSc.BackgroundTransparency = 1
		leftSc.BorderSizePixel = 0
		leftSc.ScrollBarThickness = 5
		leftSc.AutomaticCanvasSize = Enum.AutomaticSize.Y
		leftSc.CanvasSize = UDim2.new(0, 0, 0, 0)
		leftSc.ZIndex = 4
		leftSc.Parent = modal.body
		local ll = Instance.new('UIListLayout'); ll.Padding = UDim.new(0, 10); ll.Parent = leftSc

		local rightSc = Instance.new('ScrollingFrame')
		rightSc.Position = UDim2.new(0.54, 0, 0, 62)
		rightSc.Size = UDim2.new(0.46, 0, 1, -62)
		rightSc.BackgroundTransparency = 1
		rightSc.BorderSizePixel = 0
		rightSc.ScrollBarThickness = 5
		rightSc.AutomaticCanvasSize = Enum.AutomaticSize.Y
		rightSc.CanvasSize = UDim2.new(0, 0, 0, 0)
		rightSc.ZIndex = 4
		rightSc.Parent = modal.body
		local rl = Instance.new('UIListLayout'); rl.Padding = UDim.new(0, 10); rl.Parent = rightSc

		for i, sel in currentSels do
			renderCard(leftSc, sel, i, true)
		end
		for i, sel in (existingSlot.selections or {}) do
			renderCard(rightSc, sel, i, false)
		end
	end
end

function editors.openFaderEditor(modalHost, existingSlot, startSlotPicker, onSave)
	local isEdit = existingSlot ~= nil
	local draft = {
		from = existingSlot and existingSlot.from or nil,
		to = existingSlot and existingSlot.to or nil,
		read = existingSlot and existingSlot.read or nil,
		integer = existingSlot and existingSlot.integer or false,
		master = existingSlot and existingSlot.master or 'none',
		targetGroup = existingSlot and existingSlot.targetGroup or nil,
		targetType = existingSlot and existingSlot.targetType or nil,
		targetAttr = existingSlot and existingSlot.targetAttr or 'dim',
		mult = existingSlot and existingSlot.mult or 1.0,
		paused = existingSlot and existingSlot.paused or false,
		priority = existingSlot and existingSlot.priority or 'normal',
		faderMode = existingSlot and existingSlot.faderMode or 'master',
		inTime = existingSlot and existingSlot.inTime or 0,
		offTime = existingSlot and existingSlot.offTime or 0,
		offOnOverwrite = existingSlot and existingSlot.offOnOverwrite or false,
		autoStart = (existingSlot and existingSlot.autoStart ~= nil) and existingSlot.autoStart or true,
		autoStop = (existingSlot and existingSlot.autoStop ~= nil) and existingSlot.autoStop or true,
		look = existingSlot and existingSlot.look or nil,
		storeMask = existingSlot and existingSlot.storeMask or nil,
	}

	local function openSelf(noAnim)
		local extraRows = (draft.master == 'group' or draft.master == 'type') and 1 or (draft.master == 'playback' and 2 or 0)
		local modal = modalHost:openCustom({
			title = isEdit and `editing the '{existingSlot.name}' fader` or 'new fader',
			dimTitle = true,
			width = 968,
			height = math.min(720, 540 + extraRows * 90),
			noAnim = noAnim == true,
			helpKey = 'faders',
			actions = {
				{kind = 'close'},
				{
					kind = 'accept',
					onClick = function()
						if draft.from == nil or draft.to == nil then
							modalHost:openAlert("required values can't be empty", 'such values are marked by *')
							return
						end
						modalHost:closeTop()
						if isEdit then
							onSave(existingSlot.name, draft)
						else
							modalHost:openTextInput({
								title = 'making a new fader',
								subtitle = 'input a name for it',
								validate = function(txt)
									if #txt:gsub('%s+', '') == 0 then return false, 'invalid name', "name can't be empty" end
									return true
								end,
								onAccept = function(name)
									onSave(name:gsub('^%s+', ''):gsub('%s+$', ''), draft)
								end,
							})
						end
					end,
				},
			},
		})

		local grid = Instance.new('UIGridLayout')
		grid.CellSize = UDim2.fromOffset(446, 106)
		grid.CellPadding = UDim2.fromOffset(16, 16)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = modal.body

		local function editNumericOrSlot(fieldKey, label, helpKey)
			modalHost:openTextInput({
				title = label,
				subtitle = 'input a number or select a slot',
				initial = draft[fieldKey] ~= nil and tostring(draft[fieldKey]) or '',
				helpKey = helpKey,
				validate = function(txt)
					local clean = txt:gsub('^%s+', ''):gsub('%s+$', '')
					if #clean == 0 or shared.isSlotPath(clean) or tonumber(clean) ~= nil then
						return true
					end
					return false, 'invalid value', 'enter a number or pick a reactive slot'
				end,
				onSearch = function()
					modalHost:closeAll()
					startSlotPicker(label, draft[fieldKey], function(pickedPath)
						if pickedPath then
							draft[fieldKey] = pickedPath
						end
						openSelf()
					end)
				end,
				onAccept = function(txt)
					local clean = txt:gsub('^%s+', ''):gsub('%s+$', '')
					if #clean == 0 then
						draft[fieldKey] = nil
					elseif shared.isSlotPath(clean) then
						draft[fieldKey] = clean
					else
						local n = tonumber(clean)
						if n then draft[fieldKey] = n end
					end
					modalHost:closeTop(true)
					openSelf(true)
				end,
			})
		end

		local c1 = makeParamCard(modal.body, 'range: from', draft.from, draft.from ~= nil, true, function()
			editNumericOrSlot('from', 'range: from', 'range')
		end, function()
			draft.from = nil; modalHost:closeTop(true); openSelf(true)
		end)
		c1.LayoutOrder = 1

		local c2 = makeParamCard(modal.body, 'range: to', draft.to, draft.to ~= nil, true, function()
			editNumericOrSlot('to', 'range: to', 'range')
		end, function()
			draft.to = nil; modalHost:closeTop(true); openSelf(true)
		end)
		c2.LayoutOrder = 2

		local c3 = makeParamCard(modal.body, 'read', draft.read, draft.read ~= nil, false, function()
			modalHost:closeAll()
			startSlotPicker('read', draft.read, function(pickedPath)
				if pickedPath then
					draft.read = pickedPath
				end
				openSelf(true)
			end)
		end, function()
			draft.read = nil; modalHost:closeTop(true); openSelf(true)
		end)
		c3.LayoutOrder = 3

		local c4 = makeParamCard(modal.body, 'integer', draft.integer and 'yes' or nil, draft.integer == true, false, function()
			draft.integer = not draft.integer
			modalHost:closeTop(true)
			openSelf(true)
		end, function()
			draft.integer = false; modalHost:closeTop(true); openSelf(true)
		end)
		c4.LayoutOrder = 4

		local masterVal = (draft.master and draft.master ~= 'none') and draft.master or nil
		local c5 = makeParamCard(modal.body, 'master', masterVal, masterVal ~= nil, false, function()
			modalHost:openGridPicker({
				title = 'master mode',
				subtitle = 'global master, speedmaster, group/type master, or playback',
				items = {'none', 'grand', 'bpm', 'rate', 'size', 'progTime', 'speed', 'group', 'type', 'playback'},
				selected = draft.master or 'none',
				confirm = true,
				onSelect = function(v)
					draft.master = v or 'none'
					if v == 'grand' and draft.from == nil and draft.to == nil then
						draft.from = 0; draft.to = 100
					elseif (v == 'bpm' or v == 'speed') and draft.from == nil and draft.to == nil then
						draft.from = 20; draft.to = 240; draft.integer = true
					elseif (v == 'rate' or v == 'size') and draft.from == nil and draft.to == nil then
						draft.from = 0; draft.to = 200
					elseif v == 'progTime' and draft.from == nil and draft.to == nil then
						draft.from = 0; draft.to = 10; draft.integer = false
					elseif (v == 'group' or v == 'type' or v == 'playback') and draft.from == nil and draft.to == nil then
						draft.from = 0; draft.to = 100
					end
					modalHost:closeTop(true)
					openSelf(true)
				end,
			})
		end, function()
			draft.master = 'none'; modalHost:closeTop(true); openSelf(true)
		end)
		c5.LayoutOrder = 5

		local masterAttrs = {'dim', 'pan', 'tilt', 'zoom', 'iris', 'shutter', 'red', 'green', 'blue', 'hue', 'saturation', 'gobo', 'height'}
		if draft.master == 'group' then
			local c6 = makeParamCard(modal.body, 'target group', draft.targetGroup, draft.targetGroup ~= nil, true, function()
				local savedGroups = {}
				shared.iterAllWindows(function(w)
					if w.kind == 'group' and w.slots then
						for _, gs in w.slots do
							if gs and gs.name then
								table.insert(savedGroups, shared.makeSlotPath(w.name, gs.name))
							end
						end
					end
				end)
				if #savedGroups == 0 then
					modalHost:closeAll()
					startSlotPicker('target group', draft.targetGroup, function(pickedPath)
						if pickedPath then draft.targetGroup = pickedPath end
						openSelf(true)
					end)
				else
					modalHost:openGridPicker({
						title = 'target group',
						subtitle = 'pick a saved group for this Group Master',
						items = savedGroups,
						selected = draft.targetGroup,
						confirm = true,
						onSelect = function(v)
							draft.targetGroup = v
							modalHost:closeTop(true)
							openSelf(true)
						end,
					})
				end
			end, function()
				draft.targetGroup = nil; modalHost:closeTop(true); openSelf(true)
			end)
			c6.LayoutOrder = 6

			local c7 = makeParamCard(modal.body, 'target attribute', draft.targetAttr or 'dim', true, false, function()
				modalHost:openGridPicker({
					title = 'target attribute',
					subtitle = 'attribute controlled by this Group Master',
					items = masterAttrs,
					selected = draft.targetAttr or 'dim',
					confirm = true,
					onSelect = function(v)
						draft.targetAttr = v or 'dim'
						if v == 'pan' then draft.from = -180; draft.to = 180
						elseif v == 'tilt' then draft.from = -135; draft.to = 135
						else draft.from = 0; draft.to = 100 end
						modalHost:closeTop(true)
						openSelf(true)
					end,
				})
			end, function()
				draft.targetAttr = 'dim'; modalHost:closeTop(true); openSelf(true)
			end)
			c7.LayoutOrder = 7
		elseif draft.master == 'type' then
			local c6 = makeParamCard(modal.body, 'fixture type', draft.targetType, draft.targetType ~= nil, true, function()
				local types = (fixtureEngine.getFixtureTypes and fixtureEngine.getFixtureTypes()) or {}
				if #types == 0 then
					modalHost:openAlert('no fixtures', 'no fixture types detected in Rig')
					return
				end
				modalHost:openGridPicker({
					title = 'fixture type (auto-world)',
					subtitle = 'controls all fixtures sharing this model & module',
					items = types,
					selected = draft.targetType,
					confirm = true,
					onSelect = function(v)
						draft.targetType = v
						modalHost:closeTop(true)
						openSelf(true)
					end,
				})
			end, function()
				draft.targetType = nil; modalHost:closeTop(true); openSelf(true)
			end)
			c6.LayoutOrder = 6

			local c7 = makeParamCard(modal.body, 'target attribute', draft.targetAttr or 'dim', true, false, function()
				modalHost:openGridPicker({
					title = 'target attribute',
					subtitle = 'attribute controlled by this Auto-Type Master',
					items = masterAttrs,
					selected = draft.targetAttr or 'dim',
					confirm = true,
					onSelect = function(v)
						draft.targetAttr = v or 'dim'
						modalHost:closeTop(true)
						openSelf(true)
					end,
				})
			end, function()
				draft.targetAttr = 'dim'; modalHost:closeTop(true); openSelf(true)
			end)
			c7.LayoutOrder = 7
		elseif draft.master == 'playback' then
			local c6 = makeParamCard(modal.body, 'priority', draft.priority or 'normal', true, false, function()
				modalHost:openGridPicker({
					title = 'playback priority',
					subtitle = 'low / normal / high (over steps) / super (over freeze & fx)',
					items = {'low', 'normal', 'high', 'super'},
					selected = draft.priority or 'normal',
					confirm = true,
					onSelect = function(v)
						draft.priority = v or 'normal'
						modalHost:closeTop(true)
						openSelf(true)
					end,
				})
			end, function()
				draft.priority = 'normal'; modalHost:closeTop(true); openSelf(true)
			end)
			c6.LayoutOrder = 6

			local c7 = makeParamCard(modal.body, 'fader mode', draft.faderMode or 'master', true, false, function()
				draft.faderMode = (draft.faderMode == 'temp') and 'master' or 'temp'
				modalHost:closeTop(true)
				openSelf(true)
			end, function()
				draft.faderMode = 'master'; modalHost:closeTop(true); openSelf(true)
			end)
			c7.LayoutOrder = 7

			local c8 = makeParamCard(modal.body, 'fade in / out (s)', string.format('%.1fs / %.1fs', draft.inTime or 0, draft.offTime or 0), (draft.inTime or 0) > 0 or (draft.offTime or 0) > 0, false, function()
				modalHost:openTextInput({
					title = 'fade in (seconds)',
					subtitle = '0.0 to 10.0 seconds for button/trigger entry',
					initial = tostring(draft.inTime or 0),
					onAccept = function(tIn)
						draft.inTime = math.clamp(tonumber(tIn) or 0, 0, 10)
						modalHost:openTextInput({
							title = 'fade out / offTime (seconds)',
							subtitle = '0.0 to 10.0 seconds for release decay',
							initial = tostring(draft.offTime or 0),
							onAccept = function(tOut)
								draft.offTime = math.clamp(tonumber(tOut) or 0, 0, 10)
								modalHost:closeTop(true)
								openSelf(true)
							end,
						})
					end,
				})
			end, function()
				draft.inTime = 0; draft.offTime = 0; modalHost:closeTop(true); openSelf(true)
			end)
			c8.LayoutOrder = 8

			local c9 = makeParamCard(modal.body, 'off on overwrite', draft.offOnOverwrite and 'yes' or 'no', draft.offOnOverwrite == true, false, function()
				draft.offOnOverwrite = not draft.offOnOverwrite
				modalHost:closeTop(true)
				openSelf(true)
			end, function()
				draft.offOnOverwrite = false; modalHost:closeTop(true); openSelf(true)
			end)
			c9.LayoutOrder = 9
		end
	end

	openSelf()
end

function editors.openPlaybackStoreModal(modalHost, existingSlot, onConfirm)
	local isUpdate = existingSlot ~= nil
	local prevMask = existingSlot and existingSlot.storeMask or nil
	local st = {
		mode = isUpdate and 'merge' or 'overwrite',
		all = (not prevMask) or (prevMask.all ~= false),
		activeOnly = (prevMask and prevMask.activeOnly == true) or false,
		groups = {
			dimmer = (prevMask and prevMask.groups and prevMask.groups.dimmer) or false,
			position = (prevMask and prevMask.groups and prevMask.groups.position) or false,
			color = (prevMask and prevMask.groups and prevMask.groups.color) or false,
			gobo = (prevMask and prevMask.groups and prevMask.groups.gobo) or false,
			beam = (prevMask and prevMask.groups and prevMask.groups.beam) or false,
		},
		priority = (existingSlot and existingSlot.priority) or 'normal',
		faderMode = (existingSlot and existingSlot.faderMode) or 'master',
		offOnOverwrite = (existingSlot and existingSlot.offOnOverwrite == true) or false,
		inTime = (existingSlot and tonumber(existingSlot.inTime)) or 0,
		offTime = (existingSlot and tonumber(existingSlot.offTime)) or 0,
	}

	local function openSelf(noAnim)
		local modal = modalHost:openCustom({
			title = isUpdate and `store / update '{existingSlot.name}'` or 'store playback cue',
			subtitle = 'choose store mode, attribute filter mask & playback options',
			width = 920,
			height = 560,
			noAnim = noAnim == true,
			actions = {
				{kind = 'close'},
				{
					kind = 'accept',
					onClick = function()
						local opts = {
							mode = st.mode,
							activeOnly = st.activeOnly,
							groups = (not st.all) and st.groups or nil,
							storeMask = {
								all = st.all,
								activeOnly = st.activeOnly,
								groups = table.clone(st.groups),
							},
							priority = st.priority,
							faderMode = st.faderMode,
							offOnOverwrite = st.offOnOverwrite,
							inTime = st.inTime,
							offTime = st.offTime,
						}
						modalHost:closeTop()
						onConfirm(opts)
					end,
				},
			},
		})

		local function addSectionLabel(txt, y)
			local lbl = Instance.new('TextLabel')
			lbl.Position = UDim2.fromOffset(4, y)
			lbl.Size = UDim2.new(1, -8, 0, 24)
			lbl.BackgroundTransparency = 1
			lbl.FontFace = common.font.bold
			lbl.Text = txt
			lbl.TextColor3 = common.color.textDim
			lbl.TextSize = 15
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.ZIndex = 5
			lbl.Parent = modal.body
		end

		local function makePill(parent, x, y, w, h, label, active, _activeCol, onClick)
			local b = Instance.new('TextButton')
			b.Position = UDim2.fromOffset(x, y)
			b.Size = UDim2.fromOffset(w, h)
			b.BackgroundColor3 = active and common.color.tileHover or common.color.black
			b.AutoButtonColor = false
			b.FontFace = active and common.font.semiBold or common.font.regular
			b.Text = label
			b.TextColor3 = active and common.color.white or common.color.textDim
			b.TextSize = 15
			b.ZIndex = 5
			b.Parent = parent
			makeCorner(b, 10)
			makeStroke(b, active and common.color.white or common.color.strokeDim, active and 1.5 or 1)
			b.MouseButton1Click:Connect(onClick)
			return b
		end

		addSectionLabel('STORE MODE', 4)
		local modes = {
			{id = 'overwrite', label = 'Overwrite', col = Color3.fromRGB(165, 92, 24)},
			{id = 'merge', label = 'Merge', col = Color3.fromRGB(32, 130, 74)},
			{id = 'remove', label = 'Remove', col = Color3.fromRGB(165, 38, 42)},
		}
		for i, m in ipairs(modes) do
			makePill(modal.body, (i - 1) * 290, 32, 278, 44, m.label, st.mode == m.id, m.col, function()
				st.mode = m.id
				modalHost:closeTop(true)
				openSelf(true)
			end)
		end

		addSectionLabel('ATTRIBUTE MASK (STORE FILTER)', 94)
		makePill(modal.body, 0, 122, 136, 42, 'All Attrs', st.all and not st.activeOnly, Color3.fromRGB(38, 104, 178), function()
			st.all = true
			st.activeOnly = false
			for k in st.groups do st.groups[k] = false end
			modalHost:closeTop(true)
			openSelf(true)
		end)
		makePill(modal.body, 146, 122, 164, 42, 'Active Only (PRG)', st.activeOnly, Color3.fromRGB(185, 58, 58), function()
			st.activeOnly = not st.activeOnly
			modalHost:closeTop(true)
			openSelf(true)
		end)
		local cats = {
			{id = 'dimmer', label = 'Dimmer'},
			{id = 'position', label = 'Position'},
			{id = 'color', label = 'Color'},
			{id = 'gobo', label = 'Gobo'},
			{id = 'beam', label = 'Beam'},
		}
		for i, cat in ipairs(cats) do
			makePill(modal.body, 322 + (i - 1) * 108, 122, 100, 42, cat.label, (not st.all) and st.groups[cat.id], Color3.fromRGB(52, 120, 155), function()
				st.all = false
				st.groups[cat.id] = not st.groups[cat.id]
				local anyOn = false
				for _, v in st.groups do if v then anyOn = true break end end
				if not anyOn then st.all = true end
				modalHost:closeTop(true)
				openSelf(true)
			end)
		end

		addSectionLabel('PRIORITY TIER (SECTION 21)', 186)
		local pris = {
			{id = 'low', label = 'Low', col = Color3.fromRGB(70, 75, 86)},
			{id = 'normal', label = 'Normal', col = Color3.fromRGB(44, 110, 168)},
			{id = 'high', label = 'High', col = Color3.fromRGB(178, 112, 24)},
			{id = 'super', label = 'Super', col = Color3.fromRGB(196, 52, 38)},
		}
		for i, p in ipairs(pris) do
			makePill(modal.body, (i - 1) * 218, 214, 208, 44, p.label, st.priority == p.id, p.col, function()
				st.priority = p.id
				modalHost:closeTop(true)
				openSelf(true)
			end)
		end

		addSectionLabel('FADER MODE & RELEASE TIMING (SECTION 23)', 278)
		makePill(modal.body, 0, 306, 208, 44, 'Mode: ' .. (st.faderMode == 'temp' and 'TEMP (All Attrs)' or 'MASTER (HTP Dim)'), st.faderMode == 'temp', Color3.fromRGB(110, 62, 178), function()
			st.faderMode = (st.faderMode == 'temp') and 'master' or 'temp'
			modalHost:closeTop(true)
			openSelf(true)
		end)
		makePill(modal.body, 218, 306, 224, 44, 'Off on Overwrite: ' .. (st.offOnOverwrite and 'ON' or 'OFF'), st.offOnOverwrite, Color3.fromRGB(165, 86, 26), function()
			st.offOnOverwrite = not st.offOnOverwrite
			modalHost:closeTop(true)
			openSelf(true)
		end)
		makePill(modal.body, 452, 306, 200, 44, string.format('Fade In: %.1fs', st.inTime), st.inTime > 0, Color3.fromRGB(36, 128, 108), function()
			modalHost:openTextInput({
				title = 'fade in (inTime)',
				subtitle = '0.0 to 10.0 seconds',
				initial = tostring(st.inTime),
				onAccept = function(v)
					st.inTime = math.clamp(tonumber(v) or 0, 0, 10)
					modalHost:closeTop(true)
					openSelf(true)
				end,
			})
		end)
		makePill(modal.body, 662, 306, 200, 44, string.format('Fade Out: %.1fs', st.offTime), st.offTime > 0, Color3.fromRGB(36, 128, 108), function()
			modalHost:openTextInput({
				title = 'fade out (offTime)',
				subtitle = '0.0 to 10.0 seconds',
				initial = tostring(st.offTime),
				onAccept = function(v)
					st.offTime = math.clamp(tonumber(v) or 0, 0, 10)
					modalHost:closeTop(true)
					openSelf(true)
				end,
			})
		end)
	end

	openSelf()
end

local function getAllowedAttributesForGroup(groupVal)
	local sels = shared.resolveGroupSelections(groupVal)
	if #sels == 0 and groupVal == nil then
		sels = shared.selections or {}
	end
	if #sels == 0 then
		return common.allAttributes, false
	end
	local supported = fixtureEngine.getSupportedAttributes(sels)
	local filtered = {}
	for _, attrName in common.allAttributes do
		if supported[attrName] then
			table.insert(filtered, attrName)
		end
	end
	if #filtered > 0 then
		return filtered, true
	end
	return common.allAttributes, false
end

local function sanitizeAttrForGroup(targetObj, groupVal)
	local allowed, wasFiltered = getAllowedAttributesForGroup(groupVal)
	if not wasFiltered then return end
	if targetObj.attribute and table.find(allowed, targetObj.attribute) then
		if targetObj.attribute == 'height' and targetObj.rangeTo == 100 then
			local _, hi = fixtureEngine.getAttrRange('hoist', 'main', 'height')
			targetObj.rangeFrom = 0
			targetObj.rangeTo = hi or 7
		end
		return
	end
	if table.find(allowed, 'dim') then
		targetObj.attribute = 'dim'
	else
		targetObj.attribute = allowed[1]
		if targetObj.attribute == 'height' and (targetObj.rangeTo == nil or targetObj.rangeTo == 100) then
			local _, hi = fixtureEngine.getAttrRange('hoist', 'main', 'height')
			targetObj.rangeFrom = 0
			targetObj.rangeTo = hi or 7
		end
	end
end

local function collectShowfileGroups()
	local out = {}
	if shared.iterAllWindows then
		shared.iterAllWindows(function(w)
			if w.kind == 'group' and w.slots then
				for _, slot in w.slots do
					if slot and slot.name and slot.selections and #slot.selections > 0 then
						table.insert(out, {
							name = slot.name,
							winName = w.name,
							selections = common.deepCopy(slot.selections),
						})
					end
				end
			end
		end)
	end
	return out
end

function editors.getLaserSelectionInfo()
	local sels = shared.selections or {}
	if #sels == 0 then
		return false, false, 0
	end
	local resolved = fixtureEngine.resolveSelections(sels, false)
	local laserModels, otherCount = {}, 0
	for _, u in resolved do
		if u.fixture == 'laser' then
			laserModels[u.model or u.uid] = true
		else
			otherCount += 1
		end
	end
	local laserCount = 0
	for _ in laserModels do
		laserCount += 1
	end
	return laserCount > 0, (laserCount > 0 and otherCount == 0), laserCount
end

function editors.isLaserSelection()
	local hasLaser = editors.getLaserSelectionInfo()
	return hasLaser
end

local function parseHexToColor3(hexStr)
	if type(hexStr) ~= 'string' then return Color3.new(1, 1, 1) end
	local clean = hexStr:gsub('^#', '')
	if #clean ~= 6 then return Color3.new(1, 1, 1) end
	local r = tonumber(clean:sub(1, 2), 16)
	local g = tonumber(clean:sub(3, 4), 16)
	local b = tonumber(clean:sub(5, 6), 16)
	if not r or not g or not b then return Color3.new(1, 1, 1) end
	return Color3.fromRGB(math.clamp(r, 0, 255), math.clamp(g, 0, 255), math.clamp(b, 0, 255))
end

local function color3ToHex(col)
	if typeof(col) ~= 'Color3' then return '#ffffff' end
	return string.format('#%02x%02x%02x', math.round(col.R * 255), math.round(col.G * 255), math.round(col.B * 255))
end

local LASER_BEAM_COUNT = 12

local function cloneBlankLaserFrame()
	local beams, pos = table.create(LASER_BEAM_COUNT), table.create(LASER_BEAM_COUNT)
	for bi = 1, LASER_BEAM_COUNT do
		beams[bi] = {on = true, trans = 0, emission = 1, width = 1, colorHex = nil}
		pos[bi] = {pan = math.round(((bi - 1) / (LASER_BEAM_COUNT - 1)) * 255), tilt = 128}
	end
	return {beams = beams, pos = pos}
end

function editors.openLaserFrameEditor(modalHost, existingSlot, _startSlotPicker, onSave)
	local isEdit = (existingSlot ~= nil and type(existingSlot) == 'table')
	local draft
	if isEdit and type(existingSlot.frames) == 'table' and #existingSlot.frames > 0 then
		draft = common.deepCopy(existingSlot)
		draft.kind = 'laserFrames'
		draft.interpMode = draft.interpMode or 'smooth'
	else
		draft = {
			kind = 'laserFrames',
			name = nil,
			beamCount = LASER_BEAM_COUNT,
			interpMode = 'smooth',
			fps = 12,
			loop = true,
			fc = false,
			fw = false,
			colorMode = 'auto',
			group = (#shared.selections > 0) and common.deepCopy(shared.selections) or nil,
			frames = {cloneBlankLaserFrame()},
		}
	end
	if not draft.frames or #draft.frames == 0 then
		draft.frames = {cloneBlankLaserFrame()}
	end

	local laserCat = shared.blurRoot and shared.blurRoot:FindFirstChild('Core') and shared.blurRoot.Core:FindFirstChild('LaserPresetCatalog')
	local lCatMod = laserCat and require(laserCat) or nil
	for _, fr in draft.frames do
		fr.beams = fr.beams or {}
		fr.pos = fr.pos or {}
		if #fr.beams > LASER_BEAM_COUNT and lCatMod and lCatMod.sampleFrameSlot then
			local nb, np = table.create(LASER_BEAM_COUNT), table.create(LASER_BEAM_COUNT)
			for bi = 1, LASER_BEAM_COUNT do
				local bs, ps = lCatMod.sampleFrameSlot(fr.beams, fr.pos, bi, LASER_BEAM_COUNT)
				nb[bi] = {
					on = bs and (bs.on == true) or false,
					trans = (bs and bs.trans) or 0,
					emission = (bs and bs.emission) or 1,
					width = (bs and bs.width) or 1,
					colorHex = bs and bs.colorHex or nil,
				}
				np[bi] = {pan = math.round((ps and ps.pan) or 128), tilt = math.round((ps and ps.tilt) or 128)}
			end
			fr.beams, fr.pos = nb, np
		else
			for bi = 1, LASER_BEAM_COUNT do
				fr.beams[bi] = fr.beams[bi] or {on = false, trans = 1, emission = 1, width = 1, colorHex = nil}
				fr.pos[bi] = fr.pos[bi] or {pan = 128, tilt = 128}
			end
		end
	end

	local activeFrameIdx = 1
	local selectedBeams = {}
	for bi = 1, LASER_BEAM_COUNT do selectedBeams[bi] = true end
	local previewPlaying = false
	local liveFramePreview = false
	local draggingPad = false
	local stopPadDrag = nil
	local padDragConns = {}

	local function getSelectedBeamList()
		local list = {}
		for bi = 1, LASER_BEAM_COUNT do
			if selectedBeams[bi] then table.insert(list, bi) end
		end
		return list
	end

	local function syncPreview()
		if previewPlaying then
			draft.staticFrameIdx = nil
			effectEngine.startPreview(draft)
		elseif liveFramePreview then
			draft.staticFrameIdx = activeFrameIdx
			effectEngine.startPreview(draft)
		else
			draft.staticFrameIdx = nil
			effectEngine.stopPreview()
		end
	end

	local function promptSaveName(slotName)
		if slotName and #slotName:gsub('%s+', '') > 0 then
			draft.name = slotName
			draft.staticFrameIdx = nil
			if onSave then onSave(draft.name, draft) end
			return
		end
		modalHost:openTextInput({
			title = 'making a new laser effect',
			subtitle = 'input a name for it',
			initial = draft.name or '',
			validate = function(txt)
				if #txt:gsub('%s+', '') == 0 then return false, 'invalid name', "name can't be empty" end
				return true
			end,
			onAccept = function(name)
				draft.name = name:gsub('^%s+', ''):gsub('%s+$', '')
				draft.staticFrameIdx = nil
				if onSave then onSave(draft.name, draft) end
			end,
		})
	end

	local modal = modalHost:openCustom({
		title = isEdit and `editing '{existingSlot.name}' (frame by frame)` or 'laser frame-by-frame editor',
		dimTitle = true,
		width = 1180,
		height = 840,
		helpKey = 'lasers',
		onClose = function()
			previewPlaying = false
			liveFramePreview = false
			draggingPad = false
			if stopPadDrag then stopPadDrag(); stopPadDrag = nil end
			for _, c in padDragConns do c:Disconnect() end
			table.clear(padDragConns)
			draft.staticFrameIdx = nil
			effectEngine.stopPreview()
		end,
		actions = {
			{kind = 'close'},
			{
				name = 'play',
				kind = 'play',
				getTooltip = function()
					return previewPlaying and 'stop preview' or 'play preview'
				end,
				onClick = function(btn)
					previewPlaying = not previewPlaying
					syncPreview()
					btn:ClearAllChildren()
					local ico = common.makeIcon(btn, previewPlaying and 'stop' or 'play', 24, common.color.white, 8)
					ico.AnchorPoint = Vector2.new(0.5, 0.5)
					ico.Position = UDim2.fromScale(0.5, 0.5)
				end,
			},
			{
				kind = 'accept',
				onClick = function()
					previewPlaying = false
					liveFramePreview = false
					draft.staticFrameIdx = nil
					effectEngine.stopPreview()
					modalHost:closeTop()
					promptSaveName(isEdit and existingSlot.name or nil)
				end,
			},
		},
	})

	local body = modal.body

	local function makeSmallBtn(parent, txt, w, h, bg, fg, z)
		local b = Instance.new('TextButton')
		b.Size = UDim2.fromOffset(w, h)
		b.BackgroundColor3 = bg or common.color.tile
		b.AutoButtonColor = false
		b.FontFace = common.font.semiBold
		b.Text = txt
		b.TextColor3 = fg or common.color.white
		b.TextSize = 13
		b.ZIndex = z or 7
		b.Parent = parent
		makeCorner(b, 8)
		local st = makeStroke(b, common.color.stroke, 1.5, 0.25)
		return b, st
	end

	local timelineBar = Instance.new('Frame')
	timelineBar.Size = UDim2.new(1, 0, 0, 56)
	timelineBar.BackgroundColor3 = common.color.panelDark or common.color.tile
	timelineBar.BorderSizePixel = 0
	timelineBar.ZIndex = 5
	timelineBar.Parent = body
	makeCorner(timelineBar, 10)
	makeStroke(timelineBar, common.color.stroke, 1.5, 0.25)

	local tlControls = Instance.new('Frame')
	tlControls.Position = UDim2.fromOffset(8, 10)
	tlControls.Size = UDim2.fromOffset(292, 36)
	tlControls.BackgroundTransparency = 1
	tlControls.ZIndex = 6
	tlControls.Parent = timelineBar
	local tlcLayout = Instance.new('UIListLayout')
	tlcLayout.FillDirection = Enum.FillDirection.Horizontal
	tlcLayout.Padding = UDim.new(0, 6)
	tlcLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tlcLayout.Parent = tlControls

	local tlScroll = Instance.new('ScrollingFrame')
	tlScroll.Position = UDim2.fromOffset(308, 8)
	tlScroll.Size = UDim2.new(1, -316, 0, 40)
	tlScroll.BackgroundTransparency = 1
	tlScroll.BorderSizePixel = 0
	tlScroll.ScrollingDirection = Enum.ScrollingDirection.X
	tlScroll.AutomaticCanvasSize = Enum.AutomaticSize.X
	tlScroll.CanvasSize = UDim2.fromOffset(0, 0)
	tlScroll.ScrollBarThickness = 4
	tlScroll.ScrollBarImageColor3 = common.color.scroll
	tlScroll.ZIndex = 6
	tlScroll.Parent = timelineBar
	local tlsLayout = Instance.new('UIListLayout')
	tlsLayout.FillDirection = Enum.FillDirection.Horizontal
	tlsLayout.Padding = UDim.new(0, 6)
	tlsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tlsLayout.Parent = tlScroll

	local padFrame = Instance.new('Frame')
	padFrame.Position = UDim2.fromOffset(0, 66)
	padFrame.Size = UDim2.fromOffset(690, 420)
	padFrame.BackgroundColor3 = common.color.black
	padFrame.ClipsDescendants = true
	padFrame.ZIndex = 5
	padFrame.Parent = body
	makeCorner(padFrame, 12)
	makeStroke(padFrame, common.color.stroke, 1.5, 0.2)

	local chH = Instance.new('Frame')
	chH.Position = UDim2.new(0, 0, 0.5, 0)
	chH.Size = UDim2.new(1, 0, 0, 1)
	chH.BackgroundColor3 = Color3.fromRGB(50, 54, 66)
	chH.BorderSizePixel = 0
	chH.ZIndex = 5
	chH.Parent = padFrame

	local chV = Instance.new('Frame')
	chV.Position = UDim2.new(0.5, 0, 0, 0)
	chV.Size = UDim2.new(0, 1, 1, 0)
	chV.BackgroundColor3 = Color3.fromRGB(50, 54, 66)
	chV.BorderSizePixel = 0
	chV.ZIndex = 5
	chV.Parent = padFrame

	local padHint = Instance.new('TextLabel')
	padHint.Position = UDim2.fromOffset(10, 8)
	padHint.Size = UDim2.fromOffset(380, 18)
	padHint.BackgroundTransparency = 1
	padHint.FontFace = common.font.mono
	padHint.Text = '2D Pan / Tilt Aim Pad (drag to aim selected beams)'
	padHint.TextColor3 = common.color.textMuted
	padHint.TextSize = 12
	padHint.TextXAlignment = Enum.TextXAlignment.Left
	padHint.ZIndex = 6
	padHint.Parent = padFrame

	local padHit = Instance.new('TextButton')
	padHit.Size = UDim2.fromScale(1, 1)
	padHit.BackgroundTransparency = 1
	padHit.Text = ''
	padHit.ZIndex = 6
	padHit.Parent = padFrame

	local beamHandles = table.create(LASER_BEAM_COUNT)
	for bi = 1, LASER_BEAM_COUNT do
		local ray = Instance.new('Frame')
		ray.AnchorPoint = Vector2.new(0.5, 0.5)
		ray.BackgroundColor3 = common.color.white
		ray.BorderSizePixel = 0
		ray.ZIndex = 6
		ray.Parent = padFrame

		local dot = Instance.new('TextButton')
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Size = UDim2.fromOffset(24, 24)
		dot.AutoButtonColor = false
		dot.FontFace = common.font.bold
		dot.Text = tostring(bi)
		dot.TextSize = 11
		dot.ZIndex = 8
		dot.Parent = padFrame
		makeCorner(dot, 12)
		local dStroke = makeStroke(dot, common.color.white, 2, 0.1)
		beamHandles[bi] = {ray = ray, dot = dot, stroke = dStroke}
	end

	local stripBox = Instance.new('Frame')
	stripBox.Position = UDim2.fromOffset(0, 494)
	stripBox.Size = UDim2.fromOffset(690, 114)
	stripBox.BackgroundColor3 = common.color.tile
	stripBox.ZIndex = 5
	stripBox.Parent = body
	makeCorner(stripBox, 10)
	makeStroke(stripBox, common.color.stroke, 1.5, 0.25)

	local quickSelBar = Instance.new('Frame')
	quickSelBar.Position = UDim2.fromOffset(8, 8)
	quickSelBar.Size = UDim2.new(1, -16, 0, 30)
	quickSelBar.BackgroundTransparency = 1
	quickSelBar.ZIndex = 6
	quickSelBar.Parent = stripBox
	local qsLayout = Instance.new('UIListLayout')
	qsLayout.FillDirection = Enum.FillDirection.Horizontal
	qsLayout.Padding = UDim.new(0, 6)
	qsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	qsLayout.Parent = quickSelBar

	local beamBtnRow = Instance.new('Frame')
	beamBtnRow.Position = UDim2.fromOffset(8, 46)
	beamBtnRow.Size = UDim2.new(1, -16, 0, 62)
	beamBtnRow.BackgroundTransparency = 1
	beamBtnRow.ZIndex = 6
	beamBtnRow.Parent = stripBox
	local bbLayout = Instance.new('UIGridLayout')
	bbLayout.CellSize = UDim2.fromOffset(34, 58)
	bbLayout.CellPadding = UDim2.fromOffset(5, 4)
	bbLayout.SortOrder = Enum.SortOrder.LayoutOrder
	bbLayout.Parent = beamBtnRow

	local inspBox = Instance.new('Frame')
	inspBox.Position = UDim2.fromOffset(702, 66)
	inspBox.Size = UDim2.new(1, -702, 0, 542)
	inspBox.BackgroundColor3 = common.color.tile
	inspBox.ZIndex = 5
	inspBox.Parent = body
	makeCorner(inspBox, 12)
	makeStroke(inspBox, common.color.stroke, 1.5, 0.25)

	local inspScroll = Instance.new('ScrollingFrame')
	inspScroll.Position = UDim2.fromOffset(12, 10)
	inspScroll.Size = UDim2.new(1, -24, 1, -20)
	inspScroll.BackgroundTransparency = 1
	inspScroll.BorderSizePixel = 0
	inspScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	inspScroll.CanvasSize = UDim2.fromOffset(0, 0)
	inspScroll.ScrollBarThickness = 4
	inspScroll.ScrollBarImageColor3 = common.color.scroll
	inspScroll.ZIndex = 6
	inspScroll.Parent = inspBox
	local inspLayout = Instance.new('UIListLayout')
	inspLayout.Padding = UDim.new(0, 8)
	inspLayout.SortOrder = Enum.SortOrder.LayoutOrder
	inspLayout.Parent = inspScroll

	local optBar = Instance.new('Frame')
	optBar.Position = UDim2.fromOffset(0, 616)
	optBar.Size = UDim2.new(1, 0, 1, -616)
	optBar.BackgroundColor3 = common.color.tile
	optBar.ClipsDescendants = true
	optBar.ZIndex = 5
	optBar.Parent = body
	makeCorner(optBar, 10)
	makeStroke(optBar, common.color.stroke, 1.5, 0.25)

	local optGrid = Instance.new('ScrollingFrame')
	optGrid.Position = UDim2.fromOffset(10, 8)
	optGrid.Size = UDim2.new(1, -20, 1, -16)
	optGrid.BackgroundTransparency = 1
	optGrid.BorderSizePixel = 0
	optGrid.AutomaticCanvasSize = Enum.AutomaticSize.Y
	optGrid.CanvasSize = UDim2.fromOffset(0, 0)
	optGrid.ScrollBarThickness = 5
	optGrid.ScrollBarImageColor3 = common.color.scroll
	optGrid.ClipsDescendants = true
	optGrid.ZIndex = 6
	optGrid.Parent = optBar
	local optLayout = Instance.new('UIGridLayout')
	optLayout.CellSize = UDim2.fromOffset(214, 42)
	optLayout.CellPadding = UDim2.fromOffset(8, 8)
	optLayout.SortOrder = Enum.SortOrder.LayoutOrder
	optLayout.Parent = optGrid

	local refreshAllUI

	local function forEachSelectedBeam(fn)
		local fr = draft.frames[activeFrameIdx]
		if not fr then return end
		for bi = 1, LASER_BEAM_COUNT do
			if selectedBeams[bi] then
				fn(bi, fr.beams[bi], fr.pos[bi])
			end
		end
		if liveFramePreview or previewPlaying then syncPreview() end
	end

	for idx, spec in {
		{label = '+ add', fn = function()
			local copy = common.deepCopy(draft.frames[activeFrameIdx] or cloneBlankLaserFrame())
			table.insert(draft.frames, activeFrameIdx + 1, copy)
			activeFrameIdx += 1
			refreshAllUI()
		end},
		{label = 'dup', fn = function()
			local copy = common.deepCopy(draft.frames[activeFrameIdx] or cloneBlankLaserFrame())
			table.insert(draft.frames, activeFrameIdx + 1, copy)
			activeFrameIdx += 1
			refreshAllUI()
		end},
		{label = 'del', fn = function()
			if #draft.frames <= 1 then
				draft.frames[1] = cloneBlankLaserFrame()
			else
				table.remove(draft.frames, activeFrameIdx)
				activeFrameIdx = math.clamp(activeFrameIdx, 1, #draft.frames)
			end
			refreshAllUI()
		end},
		{label = '<', w = 36, fn = function()
			if activeFrameIdx > 1 then
				draft.frames[activeFrameIdx], draft.frames[activeFrameIdx - 1] = draft.frames[activeFrameIdx - 1], draft.frames[activeFrameIdx]
				activeFrameIdx -= 1
				refreshAllUI()
			end
		end},
		{label = '>', w = 36, fn = function()
			if activeFrameIdx < #draft.frames then
				draft.frames[activeFrameIdx], draft.frames[activeFrameIdx + 1] = draft.frames[activeFrameIdx + 1], draft.frames[activeFrameIdx]
				activeFrameIdx += 1
				refreshAllUI()
			end
		end},
		{label = 'clr', w = 44, fn = function()
			draft.frames[activeFrameIdx] = cloneBlankLaserFrame()
			for bi = 1, LASER_BEAM_COUNT do
				draft.frames[activeFrameIdx].beams[bi].on = false
				draft.frames[activeFrameIdx].beams[bi].trans = 1
			end
			refreshAllUI()
		end},
	} do
		local b = makeSmallBtn(tlControls, spec.label, spec.w or 50, 34, common.color.black, common.color.white, 7)
		b.LayoutOrder = idx
		b.MouseButton1Click:Connect(spec.fn)
	end

	for idx, spec in {
		{label = 'all', fn = function() for bi = 1, LASER_BEAM_COUNT do selectedBeams[bi] = true end refreshAllUI() end},
		{label = 'none', fn = function() for bi = 1, LASER_BEAM_COUNT do selectedBeams[bi] = false end refreshAllUI() end},
		{label = 'odd', fn = function() for bi = 1, LASER_BEAM_COUNT do selectedBeams[bi] = (bi % 2 == 1) end refreshAllUI() end},
		{label = 'even', fn = function() for bi = 1, LASER_BEAM_COUNT do selectedBeams[bi] = (bi % 2 == 0) end refreshAllUI() end},
		{label = 'inv', fn = function() for bi = 1, LASER_BEAM_COUNT do selectedBeams[bi] = not selectedBeams[bi] end refreshAllUI() end},
		{label = 'toggle on/off', w = 112, fn = function()
			local fr = draft.frames[activeFrameIdx]
			if not fr then return end
			local anyOff = false
			for bi = 1, LASER_BEAM_COUNT do
				if selectedBeams[bi] and not fr.beams[bi].on then anyOff = true break end
			end
			forEachSelectedBeam(function(_, b)
				b.on = anyOff
				b.trans = anyOff and 0 or 1
			end)
			refreshAllUI()
		end},
		{label = 'live frame', w = 96, fn = function()
			liveFramePreview = not liveFramePreview
			syncPreview()
			refreshAllUI()
		end},
	} do
		local b = makeSmallBtn(quickSelBar, spec.label, spec.w or 54, 28, common.color.black, common.color.white, 7)
		b.LayoutOrder = idx
		b.MouseButton1Click:Connect(spec.fn)
	end

	local beamBtns = table.create(LASER_BEAM_COUNT)
	for bi = 1, LASER_BEAM_COUNT do
		local b = Instance.new('TextButton')
		b.LayoutOrder = bi
		b.AutoButtonColor = false
		b.FontFace = common.font.bold
		b.Text = tostring(bi)
		b.TextSize = 13
		b.ZIndex = 7
		b.Parent = beamBtnRow
		makeCorner(b, 7)
		local st = makeStroke(b, common.color.stroke, 1.5, 0.2)
		local dot = Instance.new('Frame')
		dot.AnchorPoint = Vector2.new(0.5, 1)
		dot.Position = UDim2.new(0.5, 0, 1, -5)
		dot.Size = UDim2.fromOffset(18, 5)
		dot.BorderSizePixel = 0
		dot.ZIndex = 8
		dot.Parent = b
		makeCorner(dot, 3)
		beamBtns[bi] = {btn = b, stroke = st, bar = dot}
		b.MouseButton1Click:Connect(function()
			selectedBeams[bi] = not selectedBeams[bi]
			refreshAllUI()
		end)
		b.MouseButton2Click:Connect(function()
			local fr = draft.frames[activeFrameIdx]
			if fr and fr.beams[bi] then
				fr.beams[bi].on = not fr.beams[bi].on
				fr.beams[bi].trans = fr.beams[bi].on and 0 or 1
				if liveFramePreview or previewPlaying then syncPreview() end
				refreshAllUI()
			end
		end)
	end

	local function applyPadPoint(screenPos, dragBeamIdx)
		local absPos = padFrame.AbsolutePosition
		local absSize = padFrame.AbsoluteSize
		if absSize.X <= 1 or absSize.Y <= 1 then return end
		local nx = math.clamp((screenPos.X - absPos.X) / absSize.X, 0, 1)
		local ny = math.clamp((screenPos.Y - absPos.Y) / absSize.Y, 0, 1)
		local newPan = math.clamp(math.round(nx * 255), 0, 255)
		local newTilt = math.clamp(math.round((1 - ny) * 255), 0, 255)
		local fr = draft.frames[activeFrameIdx]
		if not fr then return end
		if dragBeamIdx and not selectedBeams[dragBeamIdx] then
			for i = 1, LASER_BEAM_COUNT do selectedBeams[i] = (i == dragBeamIdx) end
		end
		local anySel = false
		for bi = 1, LASER_BEAM_COUNT do
			if selectedBeams[bi] then
				anySel = true
				fr.pos[bi].pan = newPan
				fr.pos[bi].tilt = newTilt
			end
		end
		if not anySel and dragBeamIdx then
			selectedBeams[dragBeamIdx] = true
			fr.pos[dragBeamIdx].pan = newPan
			fr.pos[dragBeamIdx].tilt = newTilt
		end
		if liveFramePreview or previewPlaying then syncPreview() end
		refreshAllUI()
	end

	local activeDragBeam = nil
	local function beginPadDrag(inp, beamIdx)
		draggingPad = true
		activeDragBeam = beamIdx
		applyPadPoint(Vector2.new(inp.Position.X, inp.Position.Y), beamIdx)
		if stopPadDrag then stopPadDrag() end
		stopPadDrag = common.startDragTracking(padFrame, function(x, y)
			if draggingPad then
				applyPadPoint(Vector2.new(x, y), activeDragBeam)
			end
		end)
	end
	padHit.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
			beginPadDrag(inp, nil)
		end
	end)
	for bi = 1, LASER_BEAM_COUNT do
		beamHandles[bi].dot.InputBegan:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
				beginPadDrag(inp, bi)
			end
		end)
	end
	table.insert(padDragConns, userInput.InputEnded:Connect(function(inp)
		if draggingPad and (inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch) then
			draggingPad = false
			activeDragBeam = nil
			if stopPadDrag then stopPadDrag(); stopPadDrag = nil end
		end
	end))

	local function buildStepperRow(parent, order, labelText, valText, onMinus, onPlus)
		local row = Instance.new('Frame')
		row.LayoutOrder = order
		row.Size = UDim2.new(1, 0, 0, 42)
		row.BackgroundColor3 = common.color.black
		row.ZIndex = 7
		row.Parent = parent
		makeCorner(row, 8)
		local lbl = Instance.new('TextLabel')
		lbl.Position = UDim2.fromOffset(10, 0)
		lbl.Size = UDim2.new(1, -148, 1, 0)
		lbl.BackgroundTransparency = 1
		lbl.FontFace = common.font.semiBold
		lbl.Text = labelText
		lbl.TextColor3 = common.color.textDim
		lbl.TextSize = 13
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.ZIndex = 8
		lbl.Parent = row
		local valLbl = Instance.new('TextLabel')
		valLbl.AnchorPoint = Vector2.new(1, 0.5)
		valLbl.Position = UDim2.new(1, -76, 0.5, 0)
		valLbl.Size = UDim2.fromOffset(66, 26)
		valLbl.BackgroundTransparency = 1
		valLbl.FontFace = common.font.monoBold
		valLbl.Text = valText
		valLbl.TextColor3 = common.color.white
		valLbl.TextSize = 13
		valLbl.ZIndex = 8
		valLbl.Parent = row
		local mBtn = makeSmallBtn(row, '-', 30, 30, common.color.tile, common.color.white, 8)
		mBtn.AnchorPoint = Vector2.new(1, 0.5)
		mBtn.Position = UDim2.new(1, -40, 0.5, 0)
		mBtn.MouseButton1Click:Connect(onMinus)
		local pBtn = makeSmallBtn(row, '+', 30, 30, common.color.tile, common.color.white, 8)
		pBtn.AnchorPoint = Vector2.new(1, 0.5)
		pBtn.Position = UDim2.new(1, -6, 0.5, 0)
		pBtn.MouseButton1Click:Connect(onPlus)
		return row
	end

	refreshAllUI = function()
		local fr = draft.frames[activeFrameIdx]
		if not fr then return end

		for _, ch in tlScroll:GetChildren() do
			if ch:IsA('GuiObject') then ch:Destroy() end
		end
		for fi = 1, #draft.frames do
			local isAct = (fi == activeFrameIdx)
			local chip = makeSmallBtn(
				tlScroll,
				`F{fi}`,
				42,
				34,
				isAct and common.color.white or common.color.black,
				isAct and common.color.black or common.color.textDim,
				7
			)
			chip.LayoutOrder = fi
			chip.MouseButton1Click:Connect(function()
				activeFrameIdx = fi
				if liveFramePreview then syncPreview() end
				refreshAllUI()
			end)
		end

		local pw = math.max(padFrame.AbsoluteSize.X, 600)
		local ph = math.max(padFrame.AbsoluteSize.Y, 364)
		for bi = 1, LASER_BEAM_COUNT do
			local b = fr.beams[bi]
			local ps = fr.pos[bi]
			local px = math.clamp((ps.pan or 128) / 255, 0.03, 0.97)
			local py = math.clamp(1 - ((ps.tilt or 128) / 255), 0.05, 0.93)
			local handle = beamHandles[bi]
			local col3 = parseHexToColor3(b.colorHex)
			local isSel = selectedBeams[bi] == true

			handle.dot.Position = UDim2.fromScale(px, py)
			handle.dot.BackgroundColor3 = b.on and col3 or Color3.fromRGB(38, 40, 48)
			handle.dot.TextColor3 = b.on and common.color.black or common.color.textMuted
			handle.stroke.Color = isSel and common.color.white or common.color.strokeDim
			handle.stroke.Thickness = isSel and 2.5 or 1

			local x1, y1 = pw * 0.5, ph * 0.98
			local x2, y2 = pw * px, ph * py
			local dx, dy = x2 - x1, y2 - y1
			local dist = math.sqrt(dx * dx + dy * dy)
			handle.ray.Visible = b.on == true
			if b.on then
				handle.ray.Position = UDim2.fromOffset((x1 + x2) * 0.5, (y1 + y2) * 0.5)
				handle.ray.Size = UDim2.fromOffset(dist, math.clamp((b.width or 1) * 2, 1, 6))
				handle.ray.Rotation = math.deg(math.atan2(dy, dx))
				handle.ray.BackgroundColor3 = col3
				handle.ray.BackgroundTransparency = math.clamp(0.25 + (b.trans or 0) * 0.65, 0.15, 0.92)
			end

			local bUi = beamBtns[bi]
			bUi.btn.BackgroundColor3 = isSel and common.color.white or common.color.black
			bUi.btn.TextColor3 = isSel and common.color.black or common.color.textDim
			bUi.stroke.Color = isSel and common.color.white or common.color.stroke
			bUi.bar.BackgroundColor3 = b.on and col3 or Color3.fromRGB(45, 48, 56)
		end

		for _, ch in inspScroll:GetChildren() do
			if ch:IsA('GuiObject') then ch:Destroy() end
		end
		local selList = getSelectedBeamList()
		local repIdx = selList[1] or 1
		local repB = fr.beams[repIdx]
		local repP = fr.pos[repIdx]

		local hdr = Instance.new('TextLabel')
		hdr.LayoutOrder = 1
		hdr.Size = UDim2.new(1, 0, 0, 26)
		hdr.BackgroundTransparency = 1
		hdr.FontFace = common.font.bold
		hdr.Text = #selList == LASER_BEAM_COUNT and `frame {activeFrameIdx}/{#draft.frames} · all {LASER_BEAM_COUNT} beams`
			or (#selList == 0 and `frame {activeFrameIdx}/{#draft.frames} · no beams selected`
			or `frame {activeFrameIdx}/{#draft.frames} · {#selList} beam(s)`)
		hdr.TextColor3 = common.color.white
		hdr.TextSize = 16
		hdr.TextXAlignment = Enum.TextXAlignment.Left
		hdr.ZIndex = 7
		hdr.Parent = inspScroll

		local onBtn = makeSmallBtn(
			inspScroll,
			repB.on and 'beam state: on' or 'beam state: off',
			372,
			40,
			repB.on and common.color.tileHover or common.color.black,
			repB.on and common.color.white or common.color.textDim,
			7
		)
		onBtn.LayoutOrder = 2
		onBtn.Size = UDim2.new(1, 0, 0, 40)
		onBtn.MouseButton1Click:Connect(function()
			local nextOn = not repB.on
			forEachSelectedBeam(function(_, b)
				b.on = nextOn
				b.trans = nextOn and 0 or 1
			end)
			refreshAllUI()
		end)

		local curOpPct = math.round((1 - (repB.trans or 0)) * 100)
		buildStepperRow(inspScroll, 3, 'Opacity', `{curOpPct}%`, function()
			local nv = math.clamp(curOpPct - 10, 0, 100)
			forEachSelectedBeam(function(_, b)
				b.trans = 1 - (nv / 100)
				b.on = nv > 0
			end)
			refreshAllUI()
		end, function()
			local nv = math.clamp(curOpPct + 10, 0, 100)
			forEachSelectedBeam(function(_, b)
				b.trans = 1 - (nv / 100)
				b.on = nv > 0
			end)
			refreshAllUI()
		end)

		local curW = tonumber(repB.width) or 1
		buildStepperRow(inspScroll, 4, 'Beam Width', string.format('%.1fx', curW), function()
			local nw = math.clamp(math.round((curW - 0.2) * 10) / 10, 0.2, 5.0)
			forEachSelectedBeam(function(_, b) b.width = nw end)
			refreshAllUI()
		end, function()
			local nw = math.clamp(math.round((curW + 0.2) * 10) / 10, 0.2, 5.0)
			forEachSelectedBeam(function(_, b) b.width = nw end)
			refreshAllUI()
		end)

		local curEm = math.round((tonumber(repB.emission) or 1) * 100)
		buildStepperRow(inspScroll, 5, 'Emission', `{curEm}%`, function()
			local ne = math.clamp(curEm - 10, 0, 100)
			forEachSelectedBeam(function(_, b) b.emission = ne / 100 end)
			refreshAllUI()
		end, function()
			local ne = math.clamp(curEm + 10, 0, 100)
			forEachSelectedBeam(function(_, b) b.emission = ne / 100 end)
			refreshAllUI()
		end)

		local colRow = Instance.new('Frame')
		colRow.LayoutOrder = 6
		colRow.Size = UDim2.new(1, 0, 0, 44)
		colRow.BackgroundColor3 = common.color.black
		colRow.ZIndex = 7
		colRow.Parent = inspScroll
		makeCorner(colRow, 8)
		local hasHex = type(repB.colorHex) == 'string' and repB.colorHex ~= ''
		local swatchBg = hasHex and parseHexToColor3(repB.colorHex) or common.color.tile
		local swatchFg = hasHex and (common.isLightColor(swatchBg) and common.color.black or common.color.white) or common.color.white
		local colBtn = makeSmallBtn(colRow, hasHex and (`Color: {repB.colorHex}`) or 'Color: Console Default', 260, 32, swatchBg, swatchFg, 8)
		colBtn.Position = UDim2.fromOffset(6, 6)
		colBtn.Size = UDim2.new(1, -86, 0, 32)
		colBtn.MouseButton1Click:Connect(function()
			local initC = parseHexToColor3(repB.colorHex)
			modalHost:openColorPicker('beam color', common.color3ToHsv100(initC), function(newHsv)
				local c3 = common.hsvToColor3(newHsv)
				local hex = color3ToHex(c3)
				forEachSelectedBeam(function(_, b)
					b.colorHex = hex
				end)
				refreshAllUI()
			end)
		end)
		local clrColBtn = makeSmallBtn(colRow, 'default', 70, 32, common.color.tile, common.color.textDim, 8)
		clrColBtn.AnchorPoint = Vector2.new(1, 0.5)
		clrColBtn.Position = UDim2.new(1, -6, 0.5, 0)
		clrColBtn.MouseButton1Click:Connect(function()
			forEachSelectedBeam(function(_, b) b.colorHex = nil end)
			refreshAllUI()
		end)

		local aimRow = Instance.new('Frame')
		aimRow.LayoutOrder = 7
		aimRow.Size = UDim2.new(1, 0, 0, 44)
		aimRow.BackgroundColor3 = common.color.black
		aimRow.ZIndex = 7
		aimRow.Parent = inspScroll
		makeCorner(aimRow, 8)
		local ctrBtn = makeSmallBtn(aimRow, `Center ({repP.pan},{repP.tilt})`, 170, 32, common.color.tile, common.color.white, 8)
		ctrBtn.Position = UDim2.fromOffset(6, 6)
		ctrBtn.Size = UDim2.new(0.5, -9, 0, 32)
		ctrBtn.MouseButton1Click:Connect(function()
			forEachSelectedBeam(function(_, _, ps)
				ps.pan = 128
				ps.tilt = 128
			end)
			refreshAllUI()
		end)
		local fanBtn = makeSmallBtn(aimRow, 'Spread Fan', 170, 32, common.color.tile, common.color.white, 8)
		fanBtn.Position = UDim2.new(0.5, 3, 0, 6)
		fanBtn.Size = UDim2.new(0.5, -9, 0, 32)
		fanBtn.MouseButton1Click:Connect(function()
			forEachSelectedBeam(function(bi, _, ps)
				ps.pan = math.round(((bi - 1) / 14) * 255)
				ps.tilt = 128
			end)
			refreshAllUI()
		end)

		for _, ch in optGrid:GetChildren() do
			if ch:IsA('GuiObject') then ch:Destroy() end
		end
		local fpsLabel = draft.fpsFader and (`Fader: ` .. tostring(draft.fpsFader):match('([^/]+)$')) or (`FPS: {draft.fps}  (L+/R-)`)
		local fpsBox = makeSmallBtn(optGrid, fpsLabel, 192, 44, draft.fpsFader and common.color.cardSetBot or common.color.black, common.color.white, 7)
		fpsBox.LayoutOrder = 1
		fpsBox.MouseButton1Click:Connect(function()
			draft.fpsFader = nil
			draft.fps = math.clamp((tonumber(draft.fps) or 10) + 2, 1, 60)
			if liveFramePreview or previewPlaying then syncPreview() end
			refreshAllUI()
		end)
		fpsBox.MouseButton2Click:Connect(function()
			draft.fpsFader = nil
			draft.fps = math.clamp((tonumber(draft.fps) or 10) - 2, 1, 60)
			if liveFramePreview or previewPlaying then syncPreview() end
			refreshAllUI()
		end)

		local faderLinkLabel = draft.fpsFader and 'Unlink Speed Fader' or 'Link Speed Fader'
		local faderLinkBox = makeSmallBtn(optGrid, faderLinkLabel, 192, 44, draft.fpsFader and common.color.tileHover or common.color.black, draft.fpsFader and common.color.yellow or common.color.white, 7)
		faderLinkBox.LayoutOrder = 2
		faderLinkBox.MouseButton1Click:Connect(function()
			if draft.fpsFader then
				draft.fpsFader = nil
				if liveFramePreview or previewPlaying then syncPreview() end
				refreshAllUI()
			elseif _startSlotPicker then
				modalHost:closeTop(true)
				_startSlotPicker('fader', 'pick a fader to control laser frame speed (FPS)', function(slotPath)
					if slotPath then
						draft.fpsFader = slotPath
					end
					openSelf(true)
				end)
			end
		end)

		local loopBox = makeSmallBtn(optGrid, `loop: {draft.loop ~= false and 'yes' or 'no'}`, 192, 44, common.color.black, common.color.white, 7)
		loopBox.LayoutOrder = 3
		loopBox.MouseButton1Click:Connect(function()
			draft.loop = (draft.loop == false)
			if liveFramePreview or previewPlaying then syncPreview() end
			refreshAllUI()
		end)

		local interpBox = makeSmallBtn(optGrid, `motion: {draft.interpMode == 'snap' and 'snap' or 'smooth'}`, 192, 44, draft.interpMode ~= 'snap' and common.color.tileHover or common.color.black, common.color.white, 7)
		interpBox.LayoutOrder = 4
		interpBox.MouseButton1Click:Connect(function()
			draft.interpMode = (draft.interpMode == 'snap') and 'smooth' or 'snap'
			if liveFramePreview or previewPlaying then syncPreview() end
			refreshAllUI()
		end)

		local fcBox = makeSmallBtn(optGrid, `force color: {draft.fc and 'yes' or 'no'}`, 192, 44, common.color.black, common.color.white, 7)
		fcBox.LayoutOrder = 5
		fcBox.MouseButton1Click:Connect(function()
			draft.fc = not draft.fc
			if liveFramePreview or previewPlaying then syncPreview() end
			refreshAllUI()
		end)

		local fwBox = makeSmallBtn(optGrid, `force width: {draft.fw and 'yes' or 'no'}`, 192, 44, common.color.black, common.color.white, 7)
		fwBox.LayoutOrder = 6
		fwBox.MouseButton1Click:Connect(function()
			draft.fw = not draft.fw
			if liveFramePreview or previewPlaying then syncPreview() end
			refreshAllUI()
		end)

		local cmBox = makeSmallBtn(optGrid, `Color Mode: {draft.colorMode or 'auto'}`, 192, 44, common.color.black, common.color.white, 7)
		cmBox.LayoutOrder = 5
		cmBox.MouseButton1Click:Connect(function()
			local cur = draft.colorMode or 'auto'
			draft.colorMode = (cur == 'auto' and 'preset') or (cur == 'preset' and 'console') or 'auto'
			if liveFramePreview or previewPlaying then syncPreview() end
			refreshAllUI()
		end)

		local grpLabel = 'Active Sel'
		if draft.group and #draft.group > 0 then
			local nLaser = fixtureEngine.resolveLaserBeamUnits and select(2, fixtureEngine.resolveLaserBeamUnits(draft.group)) or #draft.group
			grpLabel = `{nLaser} laser(s)`
		end
		local grpBox = makeSmallBtn(optGrid, `Target: {grpLabel}`, 192, 44, common.color.black, common.color.white, 7)
		grpBox.LayoutOrder = 6
		grpBox.MouseButton1Click:Connect(function()
			local opts = {
				{label = 'active selection when triggered', onClick = function() draft.group = nil; refreshAllUI() end},
				{label = 'capture current selection', onClick = function() draft.group = (#shared.selections > 0) and common.deepCopy(shared.selections) or nil; refreshAllUI() end},
			}
			for _, sg in collectShowfileGroups() do
				table.insert(opts, {
					label = `group: {sg.name}`,
					onClick = function()
						draft.group = common.deepCopy(sg.selections)
						refreshAllUI()
					end,
				})
			end
			modalHost:openMenu('target laser group', 'choose which lasers this effect drives', opts)
		end)

		local copyBtn = makeSmallBtn(optGrid, 'Copy All Beams -> Next', 192, 44, common.color.black, common.color.textDim, 7)
		copyBtn.LayoutOrder = 7
		copyBtn.MouseButton1Click:Connect(function()
			if activeFrameIdx < #draft.frames then
				draft.frames[activeFrameIdx + 1] = common.deepCopy(draft.frames[activeFrameIdx])
				activeFrameIdx += 1
				refreshAllUI()
			end
		end)

		local prevBtn = makeSmallBtn(optGrid, previewPlaying and 'Stop Preview' or 'Live Preview: Play', 192, 44, previewPlaying and Color3.fromRGB(165, 55, 55) or common.color.black, common.color.white, 7)
		prevBtn.LayoutOrder = 8
		prevBtn.MouseButton1Click:Connect(function()
			previewPlaying = not previewPlaying
			syncPreview()
			refreshAllUI()
		end)
	end

	refreshAllUI()
end

function editors.openLaserPresetEditorModal(modalHost, existingSlot, startSlotPicker, onSave)
	local catMod = shared.blurRoot and shared.blurRoot:FindFirstChild('Core') and shared.blurRoot.Core:FindFirstChild('LaserPresetCatalog')
	local cat = catMod and require(catMod) or nil
	local draft = common.deepCopy(existingSlot)
	modalHost:openMenu(`'{draft.name}' laser preset`, 'choose what to edit', {
		{
			label = 'convert to frame-by-frame',
			onClick = function()
				if cat then
					local frameData = cat.toFrameEditorData(draft.presetId)
					frameData.name = draft.name
					frameData.group = draft.group and common.deepCopy(draft.group) or nil
					frameData.fps = draft.fps or frameData.fps
					frameData.loop = (draft.loop ~= nil) and draft.loop or frameData.loop
					frameData.colorMode = draft.colorMode or 'auto'
					editors.openLaserFrameEditor(modalHost, frameData, startSlotPicker, onSave)
				end
			end,
		},
		{
			label = 'change fps',
			onClick = function()
				modalHost:openSlider({
					title = `'{draft.name}' fps`,
					min = 1,
					max = 60,
					initial = tonumber(draft.fps) or 10,
					integer = true,
					format = function(v) return `{math.round(v)} fps` end,
					onAccept = function(v)
						draft.fps = math.clamp(math.round(v or 10), 1, 60)
						onSave(draft.name, draft)
					end,
				})
			end,
		},
		{
			label = `color mode ({draft.colorMode or 'auto'})`,
			onClick = function()
				modalHost:openMenu('color mode', 'how color/spectrum interacts with this preset', {
					{label = 'auto', onClick = function() draft.colorMode = 'auto'; onSave(draft.name, draft) end},
					{label = 'preset', onClick = function() draft.colorMode = 'preset'; onSave(draft.name, draft) end},
					{label = 'console', onClick = function() draft.colorMode = 'console'; onSave(draft.name, draft) end},
				})
			end,
		},
		{
			label = 'set target group',
			onClick = function()
				local opts = {
					{label = 'active selection when triggered', onClick = function() draft.group = nil; onSave(draft.name, draft) end},
					{label = 'use current selection', onClick = function() draft.group = (#shared.selections > 0) and common.deepCopy(shared.selections) or nil; onSave(draft.name, draft) end},
				}
				for _, sg in collectShowfileGroups() do
					table.insert(opts, {
						label = `group: {sg.name}`,
						onClick = function() draft.group = common.deepCopy(sg.selections); onSave(draft.name, draft) end,
					})
				end
				modalHost:openMenu('target laser group', 'choose which lasers play this preset', opts)
			end,
		},
	})
end

function editors.openLaserPresetPicker(modalHost, startSlotPicker, onSave)
	local catMod = shared.blurRoot and shared.blurRoot:FindFirstChild('Core') and shared.blurRoot.Core:FindFirstChild('LaserPresetCatalog')
	if not catMod then
		modalHost:openAlert('missing catalog', 'Workspace.Blur.Core.LaserPresetCatalog was not found')
		return
	end
	local cat = require(catMod)
	local meta = cat.getMeta()
	local items = meta.items or {}
	local catLabels = meta.catLabels or {}
	local catColors = meta.catColors or {}

	local capturedGroup = (#shared.selections > 0) and common.deepCopy(shared.selections) or nil
	local activeCat = 'all'
	local searchQuery = ''
	local previewPresetId = nil

	local modal = modalHost:openCustom({
		title = `blur laser presets ({#items})`,
		subtitle = capturedGroup and 'targeting active laser group/selection - click ▶ to preview or card to assign' or 'no lasers selected - preset runs on active laser selection when triggered',
		width = 1040,
		height = 760,
		helpKey = 'lasers',
		onClose = function()
			previewPresetId = nil
			effectEngine.stopPreview()
		end,
		actions = {{kind = 'close'}},
	})

	local body = modal.body

	local topRow = Instance.new('Frame')
	topRow.Size = UDim2.new(1, 0, 0, 40)
	topRow.BackgroundTransparency = 1
	topRow.ZIndex = 5
	topRow.Parent = body

	local searchBox = Instance.new('TextBox')
	searchBox.Size = UDim2.fromOffset(220, 38)
	searchBox.BackgroundColor3 = common.color.black
	searchBox.FontFace = common.font.regular
	searchBox.PlaceholderText = 'search 150 presets...'
	searchBox.PlaceholderColor3 = common.color.textMuted
	searchBox.Text = ''
	searchBox.TextColor3 = common.color.white
	searchBox.TextSize = 15
	searchBox.ClearTextOnFocus = false
	searchBox.ZIndex = 6
	searchBox.Parent = topRow
	makeCorner(searchBox, 10)
	makeStroke(searchBox, common.color.stroke, 1.5, 0.25)

	local catScroll = Instance.new('ScrollingFrame')
	catScroll.Position = UDim2.fromOffset(230, 0)
	catScroll.Size = UDim2.new(1, -230, 0, 40)
	catScroll.BackgroundTransparency = 1
	catScroll.BorderSizePixel = 0
	catScroll.ScrollingDirection = Enum.ScrollingDirection.X
	catScroll.AutomaticCanvasSize = Enum.AutomaticSize.X
	catScroll.CanvasSize = UDim2.fromOffset(0, 0)
	catScroll.ScrollBarThickness = 4
	catScroll.ScrollBarImageColor3 = common.color.scroll
	catScroll.ZIndex = 5
	catScroll.Parent = topRow
	local catLayout = Instance.new('UIListLayout')
	catLayout.FillDirection = Enum.FillDirection.Horizontal
	catLayout.Padding = UDim.new(0, 6)
	catLayout.SortOrder = Enum.SortOrder.LayoutOrder
	catLayout.Parent = catScroll

	local scroll = Instance.new('ScrollingFrame')
	scroll.Position = UDim2.fromOffset(0, 48)
	scroll.Size = UDim2.new(1, 0, 1, -48)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = common.color.scroll
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.ZIndex = 5
	scroll.Parent = body

	local grid = Instance.new('UIGridLayout')
	grid.CellSize = UDim2.fromOffset(486, 82)
	grid.CellPadding = UDim2.fromOffset(12, 10)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = scroll

	local cats = {'all', 'wave', 'chase', 'pattern', 'color', 'advanced', 'geometric', 'rhythm', 'theatrical', 'ambient', 'motion', 'transition', 'celebration'}
	local catBtns = {}
	local refreshList

	for idx, cName in ipairs(cats) do
		local cb = Instance.new('TextButton')
		cb.LayoutOrder = idx
		cb.Size = UDim2.fromOffset(106, 36)
		cb.BackgroundColor3 = common.color.tile
		cb.AutoButtonColor = false
		cb.FontFace = common.font.bold
		cb.Text = (cName == 'all') and 'All (150)' or (catLabels[cName] or cName)
		cb.TextColor3 = common.color.textDim
		cb.TextSize = 14
		cb.ZIndex = 6
		cb.Parent = catScroll
		makeCorner(cb, 10)
		local cs = makeStroke(cb, common.color.stroke, 1.5, 0.25)
		catBtns[cName] = {btn = cb, stroke = cs}
		cb.MouseButton1Click:Connect(function()
			activeCat = cName
			refreshList()
		end)
	end

	refreshList = function()
		for cName, info in pairs(catBtns) do
			local isAct = (cName == activeCat)
			info.btn.BackgroundColor3 = isAct and common.color.white or common.color.tile
			info.btn.TextColor3 = isAct and common.color.black or common.color.textDim
			info.stroke.Color = isAct and common.color.white or common.color.stroke
		end

		for _, ch in scroll:GetChildren() do
			if ch:IsA('GuiObject') then ch:Destroy() end
		end

		local qLow = searchQuery:lower():gsub('^%s+', ''):gsub('%s+$', '')
		local filtered = {}
		for _, it in ipairs(items) do
			local catMatch = (activeCat == 'all') or (it.cat == activeCat)
			local txtMatch = (qLow == '')
				or it.name:lower():find(qLow, 1, true)
				or it.id:lower():find(qLow, 1, true)
				or (catLabels[it.cat] or it.cat):lower():find(qLow, 1, true)
			if catMatch and txtMatch then
				table.insert(filtered, it)
			end
		end

		for orderIdx, p in ipairs(filtered) do
			local hexC = catColors[p.cat] or '#ffffff'
			local accentCol = parseHexToColor3(hexC)
			local isPrev = (previewPresetId == p.id)

			local card = Instance.new('TextButton')
			card.LayoutOrder = orderIdx
			card.BackgroundColor3 = common.color.tile
			card.AutoButtonColor = false
			card.Text = ''
			card.ZIndex = 6
			card.Parent = scroll
			makeCorner(card, 12)
			local cStroke = makeStroke(card, isPrev and accentCol or common.color.stroke, 2, isPrev and 0 or 0.2)

			local bar = Instance.new('Frame')
			bar.Position = UDim2.fromOffset(10, 12)
			bar.Size = UDim2.fromOffset(6, 58)
			bar.BackgroundColor3 = accentCol
			bar.BorderSizePixel = 0
			bar.ZIndex = 7
			bar.Parent = card
			makeCorner(bar, 3)

			local titleLbl = Instance.new('TextLabel')
			titleLbl.Position = UDim2.fromOffset(24, 10)
			titleLbl.Size = UDim2.new(1, -174, 0, 26)
			titleLbl.BackgroundTransparency = 1
			titleLbl.FontFace = common.font.bold
			titleLbl.Text = p.name
			titleLbl.TextColor3 = common.color.white
			titleLbl.TextSize = 18
			titleLbl.TextXAlignment = Enum.TextXAlignment.Left
			titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
			titleLbl.ZIndex = 7
			titleLbl.Parent = card

			local tags = `{catLabels[p.cat] or p.cat} · {p.fps or 10} FPS`
			if p.fc then tags ..= ' · FC' end
			if p.fw then tags ..= ' · FW' end
			local subLbl = Instance.new('TextLabel')
			subLbl.Position = UDim2.fromOffset(24, 42)
			subLbl.Size = UDim2.new(1, -174, 0, 22)
			subLbl.BackgroundTransparency = 1
			subLbl.FontFace = common.font.mono
			subLbl.Text = tags
			subLbl.TextColor3 = common.color.textDim
			subLbl.TextSize = 13
			subLbl.TextXAlignment = Enum.TextXAlignment.Left
			subLbl.TextTruncate = Enum.TextTruncate.AtEnd
			subLbl.ZIndex = 7
			subLbl.Parent = card

			local pvBtn = Instance.new('TextButton')
			pvBtn.AnchorPoint = Vector2.new(1, 0.5)
			pvBtn.Position = UDim2.new(1, -86, 0.5, 0)
			pvBtn.Size = UDim2.fromOffset(48, 36)
			pvBtn.BackgroundColor3 = isPrev and accentCol or common.color.black
			pvBtn.AutoButtonColor = false
			pvBtn.FontFace = common.font.bold
			pvBtn.Text = isPrev and '■' or '▶'
			pvBtn.TextColor3 = isPrev and common.color.black or common.color.white
			pvBtn.TextSize = 16
			pvBtn.ZIndex = 8
			pvBtn.Parent = card
			makeCorner(pvBtn, 8)
			makeStroke(pvBtn, common.color.stroke, 1.5, 0.2)

			local frBtn = Instance.new('TextButton')
			frBtn.AnchorPoint = Vector2.new(1, 0.5)
			frBtn.Position = UDim2.new(1, -10, 0.5, 0)
			frBtn.Size = UDim2.fromOffset(68, 36)
			frBtn.BackgroundColor3 = common.color.black
			frBtn.AutoButtonColor = false
			frBtn.FontFace = common.font.semiBold
			frBtn.Text = 'frames'
			frBtn.TextColor3 = common.color.textDim
			frBtn.TextSize = 14
			frBtn.ZIndex = 8
			frBtn.Parent = card
			makeCorner(frBtn, 8)
			makeStroke(frBtn, common.color.stroke, 1.5, 0.2)

			pvBtn.MouseButton1Click:Connect(function()
				if previewPresetId == p.id then
					previewPresetId = nil
					effectEngine.stopPreview()
				else
					previewPresetId = p.id
					effectEngine.startPreview({
						kind = 'laserPreset',
						presetId = p.id,
						name = p.name,
						fps = p.fps,
						fc = p.fc,
						fw = p.fw,
						loop = true,
						colorMode = 'auto',
						group = capturedGroup,
					})
				end
				refreshList()
			end)

			frBtn.MouseButton1Click:Connect(function()
				previewPresetId = nil
				effectEngine.stopPreview()
				modalHost:closeTop()
				local frameData = cat.toFrameEditorData(p.id)
				frameData.group = capturedGroup
				frameData.colorMode = 'auto'
				editors.openLaserFrameEditor(modalHost, frameData, startSlotPicker, onSave)
			end)

			card.MouseButton1Click:Connect(function()
				previewPresetId = nil
				effectEngine.stopPreview()
				modalHost:closeTop()
				local slotData = {
					kind = 'laserPreset',
					presetId = p.id,
					name = p.name,
					fps = p.fps,
					fc = p.fc,
					fw = p.fw,
					loop = true,
					colorMode = 'auto',
					group = capturedGroup,
				}
				if onSave then onSave(p.name, slotData) end
			end)
		end
	end

	searchBox:GetPropertyChangedSignal('Text'):Connect(function()
		searchQuery = searchBox.Text
		refreshList()
	end)

	refreshList()
end

function editors.openEffectPresetPicker(modalHost, startSlotPicker, onSave)
	local hasLaser, laserOnly = editors.getLaserSelectionInfo()
	if not common.parts.has('lasers') then
		hasLaser, laserOnly = false, false
	end
	if laserOnly then
		editors.openLaserPresetPicker(modalHost, startSlotPicker, onSave)
		return
	elseif hasLaser then
		modalHost:openMenu('preset effect type', 'current selection includes lasers', {
			{
				label = 'laser presets',
				onClick = function()
					editors.openLaserPresetPicker(modalHost, startSlotPicker, onSave)
				end,
			},
			{
				label = 'standard fixture presets',
				onClick = function()
					editors.openStandardEffectPresetPicker(modalHost, startSlotPicker, onSave)
				end,
			},
		})
		return
	end
	editors.openStandardEffectPresetPicker(modalHost, startSlotPicker, onSave)
end

function editors.openStandardEffectPresetPicker(modalHost, startSlotPicker, onSave)
	local presets = (shared.addonsCatalog and shared.addonsCatalog.effectPresets) or {}
	local hasSel = #shared.selections > 0
	local supported = hasSel and fixtureEngine.getSupportedAttributes(shared.selections) or {}

	local function isCompat(p)
		if not hasSel then return true end
		for _, req in (p.reqAttrs or {}) do
			if not supported[req] then return false end
		end
		return true
	end

	local selParts = {}
	for _, s in (shared.selections or {}) do
		local cntStr = s.all and 'all' or tostring(#(s.indices or {}))
		table.insert(selParts, `{s.fixture}/{s.module or 'main'} ({cntStr})`)
	end
	local subText = hasSel
		and (`selection: {table.concat(selParts, ', ')} - showing matching effects`)
		or 'no fixtures selected - preset runs on active selection when triggered'

	local modal = modalHost:openCustom({
		title = 'preset effects',
		subtitle = subText,
		width = 980,
		height = 740,
		helpKey = 'effects',
		actions = {{kind = 'close'}},
	})

	local body = modal.body
	local catColors = {
		movement = Color3.fromRGB(70, 185, 235),
		dimmer = Color3.fromRGB(220, 224, 234),
		color = Color3.fromRGB(240, 175, 65),
		optic = Color3.fromRGB(165, 118, 250),
	}

	local cats = hasSel
		and {'compatible', 'movement', 'dimmer', 'color', 'optic', 'all'}
		or {'all', 'movement', 'dimmer', 'color', 'optic'}
	local activeCat = cats[1]

	local catBar = Instance.new('Frame')
	catBar.Size = UDim2.new(1, 0, 0, 38)
	catBar.BackgroundTransparency = 1
	catBar.ZIndex = 5
	catBar.Parent = body

	local catLayout = Instance.new('UIListLayout')
	catLayout.FillDirection = Enum.FillDirection.Horizontal
	catLayout.Padding = UDim.new(0, 8)
	catLayout.SortOrder = Enum.SortOrder.LayoutOrder
	catLayout.Parent = catBar

	local scroll = Instance.new('ScrollingFrame')
	scroll.Position = UDim2.fromOffset(0, 48)
	scroll.Size = UDim2.new(1, 0, 1, -48)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = common.color.scroll
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.ZIndex = 5
	scroll.Parent = body

	local grid = Instance.new('UIGridLayout')
	grid.CellSize = UDim2.fromOffset(448, 86)
	grid.CellPadding = UDim2.fromOffset(12, 12)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = scroll

	local function summarizeLayers(layers)
		local segs = {}
		for _, l in (layers or {}) do
			local a = tostring(l.attribute or 'dim')
			local r0, r1 = tostring(l.rangeFrom or 0), tostring(l.rangeTo or 100)
			table.insert(segs, `{a} {r0}..{r1} ({l.form or 'sine'})`)
		end
		return table.concat(segs, ' + ')
	end

	local function buildClonedPresetData(preset)
		local cloned = common.deepCopy(preset.data)
		cloned.name = preset.name
		cloned.selections = nil
		local grpCopy = hasSel and common.deepCopy(shared.selections) or nil
		for _, layer in (cloned.layers or {}) do
			if grpCopy then
				layer.group = common.deepCopy(grpCopy)
				if layer.attribute == 'height' then
					local _, hi = fixtureEngine.getAttrRange('hoist', 'main', 'height')
					if hi and hi > 0 then layer.rangeTo = hi end
				end
			end
		end
		return cloned
	end

	local refreshList
	local catBtns = {}

	for idx, catName in cats do
		local cb = Instance.new('TextButton')
		cb.LayoutOrder = idx
		cb.Size = UDim2.fromOffset(132, 36)
		cb.BackgroundColor3 = common.color.tile
		cb.AutoButtonColor = false
		cb.FontFace = common.font.bold
		cb.Text = common.theme.titleCase(lt(catName))
		cb.TextColor3 = common.color.textDim
		cb.TextSize = 15
		cb.ZIndex = 6
		cb.Parent = catBar
		makeCorner(cb, 10)
		local cs = makeStroke(cb, common.color.stroke, 1.5, 0.25)
		catBtns[catName] = {btn = cb, stroke = cs}
		cb.MouseButton1Click:Connect(function()
			activeCat = catName
			refreshList()
		end)
	end

	refreshList = function()
		for cName, info in catBtns do
			local isAct = (cName == activeCat)
			info.btn.BackgroundColor3 = isAct and common.color.white or common.color.tile
			info.btn.TextColor3 = isAct and common.color.black or common.color.textDim
			info.stroke.Color = isAct and common.color.white or common.color.stroke
		end

		for _, ch in scroll:GetChildren() do
			if ch:IsA('GuiObject') then ch:Destroy() end
		end

		local list = {}
		for _, p in presets do
			local comp = isCompat(p)
			local include = (activeCat == 'all')
				or (activeCat == 'compatible' and comp)
				or (activeCat == p.category and (not hasSel or comp))
			if include then
				table.insert(list, {preset = p, compat = comp})
			end
		end
		if activeCat == 'all' and hasSel then
			table.sort(list, function(a, b)
				if a.compat ~= b.compat then return a.compat end
				return a.preset.name < b.preset.name
			end)
		end

		if #list == 0 then
			local emptyLbl = Instance.new('TextLabel')
			emptyLbl.Size = UDim2.fromOffset(900, 80)
			emptyLbl.BackgroundTransparency = 1
			emptyLbl.FontFace = common.font.medium
			emptyLbl.Text = 'no presets match the current fixture selection attributes'
			emptyLbl.TextColor3 = common.color.textMuted
			emptyLbl.TextSize = 18
			emptyLbl.ZIndex = 6
			emptyLbl.Parent = scroll
			return
		end

		for orderIdx, item in list do
			local p = item.preset
			local comp = item.compat
			local accentCol = catColors[p.category] or common.color.white

			local card = Instance.new('TextButton')
			card.LayoutOrder = orderIdx
			card.BackgroundColor3 = common.color.tile
			card.BackgroundTransparency = comp and 0 or 0.45
			card.AutoButtonColor = false
			card.Text = ''
			card.ZIndex = 6
			card.Parent = scroll
			makeCorner(card, 12)
			local cStroke = makeStroke(card, comp and common.color.stroke or common.color.strokeDim, 2, comp and 0.15 or 0.55)

			local bar = Instance.new('Frame')
			bar.Position = UDim2.fromOffset(10, 12)
			bar.Size = UDim2.fromOffset(6, 62)
			bar.BackgroundColor3 = accentCol
			bar.BorderSizePixel = 0
			bar.ZIndex = 7
			bar.Parent = card
			makeCorner(bar, 3)

			local titleLbl = Instance.new('TextLabel')
			titleLbl.Position = UDim2.fromOffset(26, 8)
			titleLbl.Size = UDim2.new(1, -172, 0, 26)
			titleLbl.BackgroundTransparency = 1
			titleLbl.FontFace = common.font.bold
			titleLbl.Text = p.name
			titleLbl.TextColor3 = comp and common.color.white or common.color.textMuted
			titleLbl.TextSize = 18
			titleLbl.TextXAlignment = Enum.TextXAlignment.Left
			titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
			titleLbl.ZIndex = 7
			titleLbl.Parent = card

			local reqStr = comp and table.concat(p.reqAttrs or {}, ' · ') or ('needs: ' .. table.concat(p.reqAttrs or {}, ', '))
			local reqLbl = Instance.new('TextLabel')
			reqLbl.AnchorPoint = Vector2.new(1, 0)
			reqLbl.Position = UDim2.new(1, -78, 0, 10)
			reqLbl.Size = UDim2.fromOffset(108, 22)
			reqLbl.BackgroundTransparency = 1
			reqLbl.FontFace = common.font.monoBold
			reqLbl.Text = reqStr
			reqLbl.TextColor3 = comp and accentCol or common.color.red
			reqLbl.TextSize = 12
			reqLbl.TextXAlignment = Enum.TextXAlignment.Right
			reqLbl.TextTruncate = Enum.TextTruncate.AtEnd
			reqLbl.ZIndex = 7
			reqLbl.Parent = card

			local subLbl = Instance.new('TextLabel')
			subLbl.Position = UDim2.fromOffset(26, 36)
			subLbl.Size = UDim2.new(1, -104, 0, 42)
			subLbl.BackgroundTransparency = 1
			subLbl.FontFace = common.font.regular
			subLbl.Text = summarizeLayers(p.data and p.data.layers) .. '\n' .. (p.desc or '')
			subLbl.TextColor3 = common.color.textDim
			subLbl.TextSize = 13
			subLbl.TextXAlignment = Enum.TextXAlignment.Left
			subLbl.TextYAlignment = Enum.TextYAlignment.Top
			subLbl.TextTruncate = Enum.TextTruncate.AtEnd
			subLbl.ZIndex = 7
			subLbl.Parent = card

			local editBtn = Instance.new('TextButton')
			editBtn.AnchorPoint = Vector2.new(1, 0.5)
			editBtn.Position = UDim2.new(1, -10, 0.5, 0)
			editBtn.Size = UDim2.fromOffset(60, 34)
			editBtn.BackgroundColor3 = common.color.black
			editBtn.AutoButtonColor = false
			editBtn.FontFace = common.font.semiBold
			editBtn.Text = 'edit'
			editBtn.TextColor3 = common.color.textDim
			editBtn.TextSize = 14
			editBtn.ZIndex = 8
			editBtn.Parent = card
			makeCorner(editBtn, 8)
			makeStroke(editBtn, common.color.stroke, 1.5, 0.2)

			card.MouseEnter:Connect(function()
				common.tween(cStroke, 0.12, {Color = common.color.white, Transparency = 0})
			end)
			card.MouseLeave:Connect(function()
				common.tween(cStroke, 0.12, {Color = comp and common.color.stroke or common.color.strokeDim, Transparency = comp and 0.15 or 0.55})
			end)

			card.MouseButton1Click:Connect(function()
				local cloned = buildClonedPresetData(p)
				modalHost:closeTop()
				if onSave then
					onSave(cloned.name, cloned)
				end
			end)

			editBtn.MouseButton1Click:Connect(function()
				local cloned = buildClonedPresetData(p)
				modalHost:closeTop()
				editors.openEffectEditor(modalHost, cloned, startSlotPicker, onSave)
			end)
		end
	end

	refreshList()
end

function editors.openEffectEditor(modalHost, existingSlot, startSlotPicker, onSave)
	local isEdit = existingSlot ~= nil
	local draft = isEdit and common.deepCopy(existingSlot) or {
		name = nil,
		layers = {
			{
				group = #shared.selections > 0 and common.deepCopy(shared.selections) or nil,
				attribute = 'dim',
				form = 'sine',
				bpm = nil,
				scale = 'absolute',
				rangeFrom = 0,
				rangeTo = 100,
				phaseFrom = 0,
				phaseTo = 360,
			},
		},
	}
	if not draft.layers or #draft.layers == 0 then
		draft.layers = {{attribute = 'dim', form = 'sine', bpm = nil, scale = 'absolute', rangeFrom = 0, rangeTo = 100, phaseFrom = 0, phaseTo = 360}}
	end
	if not isEdit and draft.layers[1] then
		sanitizeAttrForGroup(draft.layers[1], draft.layers[1].group)
	end
	local activeLayerIdx = 1
	local previewing = false
	local lastScrollY = 0

	local function syncPreview()
		if previewing then
			effectEngine.updatePreview(draft)
		end
	end

	local function formatGroupVal(g)
		if type(g) == 'string' then
			local sels = shared.resolveGroupSelections(g)
			local nUnits = #fixtureEngine.resolveSelections(sels, false)
			local short = g:match('[^/]+$') or g
			return nUnits > 0 and `{short} ({nUnits})` or short
		end
		if type(g) == 'table' and #g > 0 then
			local nUnits = #fixtureEngine.resolveSelections(g, false)
			local gKey = shared.getSelectionsKey and shared.getSelectionsKey(g)
			if gKey then
				for _, sg in collectShowfileGroups() do
					if shared.getSelectionsKey(sg.selections) == gKey then
						return `{sg.name} ({nUnits})`
					end
				end
			end
			if #g == 1 then
				local cntLabel = g[1].all and 'all' or tostring(#(g[1].indices or {}))
				return `{g[1].fixture} / {g[1].module} ({cntLabel})`
			end
			return `{#g} selections ({nUnits})`
		end
		return nil
	end

	local function openSelf(noAnim)
		local layer = draft.layers[activeLayerIdx]

		local modal = modalHost:openCustom({
			title = isEdit and `editing the '{existingSlot.name}' effect` or 'new effect',
			dimTitle = true,
			width = 968,
			height = 800,
			noAnim = noAnim == true,
			helpKey = 'effects',
			onClose = function()
				previewing = false
				effectEngine.stopPreview()
			end,
			actions = {
				{kind = 'close'},
				{
					name = 'play',
					kind = 'play',
					getTooltip = function()
						return previewing and 'stop preview' or 'preview'
					end,
					onClick = function(btn)
						if previewing then
							previewing = false
							effectEngine.stopPreview()
						else
							previewing = true
							effectEngine.startPreview(draft)
						end
						btn:ClearAllChildren()
						local ico = common.makeIcon(btn, previewing and 'stop' or 'play', 24, common.color.white, 8)
						ico.AnchorPoint = Vector2.new(0.5, 0.5)
						ico.Position = UDim2.fromScale(0.5, 0.5)
					end,
				},
				{
					kind = 'accept',
					onClick = function()
						previewing = false
						effectEngine.stopPreview()
						modalHost:closeTop()
						if isEdit then
							onSave(existingSlot.name, draft)
						else
							modalHost:openTextInput({
								title = 'making a new effect',
								subtitle = 'input a name for it',
								validate = function(txt)
									if #txt:gsub('%s+', '') == 0 then return false, 'invalid name', "name can't be empty" end
									return true
								end,
								onAccept = function(name)
									draft.name = name:gsub('^%s+', ''):gsub('%s+$', '')
									onSave(draft.name, draft)
								end,
							})
						end
					end,
				},
			},
		})

		local layerPill = Instance.new('Frame')
		layerPill.Name = 'layerPill'
		layerPill.AnchorPoint = Vector2.new(1, 0.5)
		layerPill.Position = UDim2.fromOffset(800 - 484 - 18, 504)
		layerPill.Size = UDim2.fromOffset(230, 158)
		layerPill.BackgroundColor3 = common.color.black
		layerPill.BorderSizePixel = 0
		layerPill.ZIndex = 6
		layerPill.Parent = modal.holder
		makeCorner(layerPill, 18)
		makeStroke(layerPill, common.color.stroke, 2.5)

		local layerHdr = Instance.new('TextButton')
		layerHdr.Position = UDim2.fromOffset(0, 14)
		layerHdr.Size = UDim2.new(1, 0, 0, 56)
		layerHdr.BackgroundTransparency = 1
		layerHdr.FontFace = common.font.regular
		layerHdr.RichText = true
		layerHdr.Text = `<font color="#737373">{lt('layer')}: </font><b>{activeLayerIdx}</b>{#draft.layers > 1 and ` <font color="#555555">/{#draft.layers}</font>` or ''}`
		layerHdr.TextColor3 = common.color.white
		layerHdr.TextSize = 28
		layerHdr.ZIndex = 7
		layerHdr.Parent = layerPill
		layerHdr.MouseButton1Click:Connect(function()
			if #draft.layers > 1 then
				activeLayerIdx = (activeLayerIdx % #draft.layers) + 1
				modalHost:closeTop(true)
				openSelf(true)
			end
		end)
		layerHdr.MouseButton2Click:Connect(function()
			if #draft.layers > 1 then
				activeLayerIdx = ((activeLayerIdx - 2) % #draft.layers) + 1
				modalHost:closeTop(true)
				openSelf(true)
			end
		end)

		local delLayer = Instance.new('ImageButton')
		delLayer.Position = UDim2.fromOffset(26, 94)
		delLayer.Size = UDim2.fromOffset(36, 36)
		delLayer.BackgroundTransparency = 1
		delLayer.Image = common.icons.trash
		delLayer.ImageColor3 = common.color.red
		delLayer.ScaleType = Enum.ScaleType.Fit
		delLayer.ZIndex = 7
		delLayer.Parent = layerPill
		delLayer.MouseButton1Click:Connect(function()
			if #draft.layers > 1 then
				table.remove(draft.layers, activeLayerIdx)
				activeLayerIdx = math.clamp(activeLayerIdx, 1, #draft.layers)
				syncPreview()
				modalHost:closeTop(true)
				openSelf(true)
			end
		end)

		local dupLayer = Instance.new('TextButton')
		dupLayer.Position = UDim2.fromOffset(96, 94)
		dupLayer.Size = UDim2.fromOffset(36, 36)
		dupLayer.BackgroundTransparency = 1
		dupLayer.Text = ''
		dupLayer.ZIndex = 7
		dupLayer.Parent = layerPill
		local dupIco = common.makeIcon(dupLayer, 'duplicate', 32, common.color.white, 8)
		dupIco.AnchorPoint = Vector2.new(0.5, 0.5)
		dupIco.Position = UDim2.fromScale(0.5, 0.5)
		dupLayer.MouseButton1Click:Connect(function()
			table.insert(draft.layers, activeLayerIdx + 1, common.deepCopy(layer))
			activeLayerIdx += 1
			syncPreview()
			modalHost:closeTop(true)
			openSelf(true)
		end)

		local addLayer = Instance.new('TextButton')
		addLayer.Position = UDim2.fromOffset(166, 88)
		addLayer.Size = UDim2.fromOffset(42, 42)
		addLayer.BackgroundTransparency = 1
		addLayer.FontFace = common.font.regular
		addLayer.Text = '+'
		addLayer.TextColor3 = common.color.white
		addLayer.TextSize = 38
		addLayer.ZIndex = 7
		addLayer.Parent = layerPill
		addLayer.MouseButton1Click:Connect(function()
			table.insert(draft.layers, {
				group = layer.group and common.deepCopy(layer.group) or nil,
				attribute = 'dim',
				form = 'sine',
				bpm = nil,
				scale = 'absolute',
				rangeFrom = 0,
				rangeTo = 100,
				phaseFrom = 0,
				phaseTo = 360,
			})
			sanitizeAttrForGroup(draft.layers[#draft.layers], draft.layers[#draft.layers].group)
			activeLayerIdx = #draft.layers
			syncPreview()
			modalHost:closeTop(true)
			openSelf(true)
		end)

		local scroll = Instance.new('ScrollingFrame')
		scroll.Size = UDim2.fromScale(1, 1)
		scroll.BackgroundTransparency = 1
		scroll.BorderSizePixel = 0
		scroll.ScrollBarThickness = 8
		scroll.ScrollBarImageColor3 = common.color.scroll
		scroll.ZIndex = 4
		scroll.Parent = modal.body

		local grid = Instance.new('UIGridLayout')
		grid.CellSize = UDim2.fromOffset(440, 108)
		grid.CellPadding = UDim2.fromOffset(14, 14)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = scroll

		local function addEmptySlot(ord)
			local e = Instance.new('Frame')
			e.LayoutOrder = ord
			e.BackgroundColor3 = common.color.modal
			e.BorderSizePixel = 0
			e.ZIndex = 4
			e.Parent = scroll
			makeCorner(e, 14)
			makeStroke(e, Color3.fromRGB(36, 36, 36), 2)
		end

		local function reopen()
			lastScrollY = scroll.CanvasPosition.Y
			syncPreview()
			modalHost:closeTop(true)
			openSelf(true)
		end

		local function editNumOrSlot(field, label, helpKey)
			modalHost:openTextInput({
				title = label,
				subtitle = 'input a number',
				initial = layer[field] ~= nil and tostring(layer[field]) or '',
				helpKey = helpKey,
				validate = function(txt)
					local clean = txt:gsub('^%s+', ''):gsub('%s+$', '')
					if #clean == 0 or shared.isSlotPath(clean) or tonumber(clean) ~= nil then
						return true
					end
					return false, 'invalid value', 'enter a number or pick a reactive slot'
				end,
				onSearch = function()
					modalHost:closeAll()
					startSlotPicker(label, layer[field], function(pickedPath)
						if pickedPath then
							local finalPath = pickedPath
							if (field == 'rangeFrom' or field == 'rangeTo') and (layer.attribute == 'red' or layer.attribute == 'green' or layer.attribute == 'blue') then
								local ref = shared.findSlotByPath and shared.findSlotByPath(pickedPath)
								if ref and ref.kind == 'color' then
									finalPath = pickedPath .. '#' .. string.sub(layer.attribute, 1, 1)
								end
							end
							layer[field] = finalPath
						end
						syncPreview()
						openSelf()
					end)
				end,
				onAccept = function(txt)
					local clean = txt:gsub('^%s+', ''):gsub('%s+$', '')
					if #clean == 0 then
						layer[field] = nil
						if field == 'bpm' then layer.bpmCustom = nil end
					elseif shared.isSlotPath(clean) then
						layer[field] = clean
						if field == 'bpm' then layer.bpmCustom = true end
					else
						local n = tonumber(clean)
						if n then
							layer[field] = n
							if field == 'bpm' then layer.bpmCustom = true end
						end
					end
					reopen()
				end,
			})
		end

		local rows = {

			{
				title = 'single shot',
				val = layer.singleShot and 'yes' or nil,
				onClick = function() layer.singleShot = not layer.singleShot; reopen() end,
				onClear = function() layer.singleShot = nil; reopen() end,
			},
			{
				title = 'mode',
				val = (draft.triggerMode == 'hold') and 'hold' or 'toggle',
				onClick = function()
					draft.triggerMode = (draft.triggerMode == 'hold') and 'toggle' or 'hold'
					reopen()
				end,
				onClear = function() draft.triggerMode = 'toggle'; reopen() end,
			},

			{
				title = 'group',
				val = formatGroupVal(layer.group),
				onClick = function()
					modalHost:openMenu('group', 'choose a group source', {
						{
							label = 'choose saved group',
							onClick = function()
								if startSlotPicker then
									modalHost:closeAll()
									startSlotPicker('group', type(layer.group) == 'string' and layer.group or nil, function(pickedPath)
										if pickedPath then
											layer.group = pickedPath
											sanitizeAttrForGroup(layer, layer.group)
										end
										reopen()
									end)
								end
							end,
						},
						{
							label = 'select a group slot on canvas',
							onClick = function()
								modalHost:closeAll()
								startSlotPicker('group', type(layer.group) == 'string' and layer.group or nil, function(pickedPath)
									if pickedPath then
										layer.group = pickedPath
										sanitizeAttrForGroup(layer, layer.group)
									end
									syncPreview()
									openSelf()
								end)
							end,
						},
						{
							label = `use current fixture selections ({#shared.selections})`,
							onClick = function()
								if #shared.selections > 0 then
									layer.group = common.deepCopy(shared.selections)
									sanitizeAttrForGroup(layer, layer.group)
								end
								reopen()
							end,
						},
					})
				end,
				onClear = function() layer.group = nil; reopen() end,
			},
			false,

			{
				title = 'attribute',
				val = layer.attribute,
				onClick = function()
					local allowedAttrs, wasFiltered = getAllowedAttributesForGroup(layer.group)
					modalHost:openGridPicker({
						title = 'attribute',
						subtitle = wasFiltered and 'showing attributes supported by selected fixture/group' or nil,
						items = allowedAttrs,
						selected = layer.attribute,
						confirm = true,
						helpKey = 'attribute',
						onSelect = function(v)
							layer.attribute = v
							if v == 'height' and (layer.rangeTo == nil or layer.rangeTo == 100) then
								local _, hi = fixtureEngine.getAttrRange('hoist', 'main', 'height')
								layer.rangeFrom = 0
								layer.rangeTo = hi or 7
							end
							reopen()
						end,
					})
				end,
				onClear = function() layer.attribute = nil; reopen() end,
			},
			{
				title = 'revert',
				val = layer.revert and 'yes' or nil,
				onClick = function() layer.revert = not layer.revert; reopen() end,
				onClear = function() layer.revert = nil; reopen() end,
			},

			{
				title = 'fade',
				val = layer.fade,
				onClick = function() editNumOrSlot('fade', 'fade', 'fade') end,
				onClear = function() layer.fade = nil; reopen() end,
			},
			{
				title = 'sweep colors',
				val = (function()
					local rLayer, gLayer, bLayer
					for _, ly in draft.layers do
						if ly.attribute == 'red' then rLayer = ly
						elseif ly.attribute == 'green' then gLayer = ly
						elseif ly.attribute == 'blue' then bLayer = ly end
					end
					if not (rLayer and gLayer and bLayer) then return 'set L -> H' end
					local lr = math.round((shared.resolveNumber(rLayer.rangeFrom, 100) or 100) * 2.55)
					local lg = math.round((shared.resolveNumber(gLayer.rangeFrom, 100) or 100) * 2.55)
					local lb = math.round((shared.resolveNumber(bLayer.rangeFrom, 100) or 100) * 2.55)
					local hr = math.round((shared.resolveNumber(rLayer.rangeTo, 100) or 100) * 2.55)
					local hg = math.round((shared.resolveNumber(gLayer.rangeTo, 0) or 0) * 2.55)
					local hb = math.round((shared.resolveNumber(bLayer.rangeTo, 0) or 0) * 2.55)
					return string.format('%d,%d,%d -> %d,%d,%d', lr, lg, lb, hr, hg, hb)
				end)(),
				onClick = function()
					local function applySweepEndpoints(fromR, fromG, fromB, toR, toG, toB)
						local byAttr = {}
						for _, ly in draft.layers do
							if ly.attribute == 'red' or ly.attribute == 'green' or ly.attribute == 'blue' then
								byAttr[ly.attribute] = ly
							end
						end
						local template = common.deepCopy(byAttr.red or layer)
						template.scale = 'absolute'
						if template.form == nil then template.form = 'sine' end
						if template.revert == nil then template.revert = true end
						local specs = {
							{attr = 'red', f = fromR, t = toR},
							{attr = 'green', f = fromG, t = toG},
							{attr = 'blue', f = fromB, t = toB},
						}
						if not byAttr.red and not byAttr.green and not byAttr.blue then
							for i, sp in ipairs(specs) do
								local ly = (i == 1) and layer or common.deepCopy(template)
								ly.attribute = sp.attr
								ly.scale = 'absolute'
								ly.rangeFrom = sp.f
								ly.rangeTo = sp.t
								ly.revert = true
								if i > 1 then table.insert(draft.layers, ly) end
							end
						else
							for _, sp in ipairs(specs) do
								local ly = byAttr[sp.attr]
								if not ly then
									ly = common.deepCopy(template)
									ly.attribute = sp.attr
									table.insert(draft.layers, ly)
								end
								ly.rangeFrom = sp.f
								ly.rangeTo = sp.t
							end
						end
						reopen()
					end

					local function rgbPctFromHsv(hsv)
						local c3 = common.hsvToColor3(hsv)
						return math.round(c3.R * 1000) / 10, math.round(c3.G * 1000) / 10, math.round(c3.B * 1000) / 10
					end

					modalHost:openMenu('sweep colors', 'choose how to configure L -> H sweep colors', {
						{
							label = 'link to global Sweep L -> H',
							onClick = function()
								applySweepEndpoints('.../sweep/L#r', '.../sweep/L#g', '.../sweep/L#b', '.../sweep/H#r', '.../sweep/H#g', '.../sweep/H#b')
							end,
						},
						{
							label = 'pick Color L -> Color H',
							onClick = function()
								modalHost:openColorPicker('sweep low color (L)', {0, 0, 100}, function(hsvL)
									local rL, gL, bL = rgbPctFromHsv(hsvL)
									modalHost:openColorPicker('sweep high color (H)', {0, 100, 100}, function(hsvH)
										local rH, gH, bH = rgbPctFromHsv(hsvH)
										applySweepEndpoints(rL, gL, bL, rH, gH, bH)
									end)
								end)
							end,
						},
						{
							label = 'link Color L -> Color H from pool',
							onClick = function()
								modalHost:closeAll()
								startSlotPicker('sweep low color (L)', nil, function(pathL)
									if not pathL then syncPreview(); openSelf(); return end
									local refL = shared.findSlotByPath and shared.findSlotByPath(pathL)
									if not refL or refL.kind ~= 'color' then
										syncPreview()
										openSelf()
										modalHost:openAlert('not a color slot', 'select a slot from a color window')
										return
									end
									startSlotPicker('sweep high color (H)', nil, function(pathH)
										if not pathH then syncPreview(); openSelf(); return end
										local refH = shared.findSlotByPath and shared.findSlotByPath(pathH)
										if not refH or refH.kind ~= 'color' then
											syncPreview()
											openSelf()
											modalHost:openAlert('not a color slot', 'select a slot from a color window')
											return
										end
										local byAttr = {}
										for _, ly in draft.layers do
											if ly.attribute == 'red' or ly.attribute == 'green' or ly.attribute == 'blue' then
												byAttr[ly.attribute] = ly
											end
										end
										local template = common.deepCopy(byAttr.red or layer)
										template.scale = 'absolute'
										if template.form == nil then template.form = 'sine' end
										if template.revert == nil then template.revert = true end
										for i, attr in ipairs({'red', 'green', 'blue'}) do
											local ch = string.sub(attr, 1, 1)
											local ly = byAttr[attr]
											if not ly then
												ly = (i == 1 and not byAttr.red and not byAttr.green and not byAttr.blue) and layer or common.deepCopy(template)
												ly.attribute = attr
												if ly ~= layer and not table.find(draft.layers, ly) then table.insert(draft.layers, ly) end
											end
											ly.scale = 'absolute'
											ly.rangeFrom = pathL .. '#' .. ch
											ly.rangeTo = pathH .. '#' .. ch
											ly.revert = true
										end
										syncPreview()
										openSelf()
									end)
								end)
							end,
						},
						{
							label = 'swap L <-> H',
							onClick = function()
								for _, ly in draft.layers do
									if ly.attribute == 'red' or ly.attribute == 'green' or ly.attribute == 'blue' then
										ly.rangeFrom, ly.rangeTo = ly.rangeTo, ly.rangeFrom
									end
								end
								reopen()
							end,
						},
					})
				end,
				onClear = function()
					for _, ly in draft.layers do
						if ly.attribute == 'red' or ly.attribute == 'green' or ly.attribute == 'blue' then
							ly.rangeFrom, ly.rangeTo = 0, 100
						end
					end
					reopen()
				end,
			},

			{
				title = 'form',
				val = layer.form,
				onClick = function()
					modalHost:openGridPicker({
						title = 'form',
						items = common.formList,
						selected = layer.form,
						confirm = true,
						formPreview = true,
						helpKey = 'form',
						onSelect = function(v)
							layer.form = v
							if v == 'customGraph' and shared.graphEngine and shared.graphEngine.openGraphEditor then
								shared.graphEngine.openGraphEditor(modalHost, layer.customGraph, function(curve)
									layer.customGraph = curve
									reopen()
								end)
							else
								reopen()
							end
						end,
					})
				end,
				onClear = function() layer.form = nil; reopen() end,
			},
			{
				title = 'width',
				val = layer.width,
				onClick = function()
					local prevWidth = layer.width
					local committed = false
					modalHost:openSlider({
						title = 'width',
						min = 0,
						max = 100,
						initial = tonumber(layer.width),
						integer = true,
						helpKey = 'width',
						onSearch = function()
							committed = true
							modalHost:closeAll()
							startSlotPicker('width', layer.width, function(pickedPath)
								if pickedPath then layer.width = pickedPath else layer.width = prevWidth end
								syncPreview()
								openSelf()
							end)
						end,
						onChange = function(v)
							layer.width = v
							syncPreview()
						end,
						onAccept = function(v)
							committed = true
							layer.width = v
							reopen()
						end,
						onClose = function()
							if not committed then
								layer.width = prevWidth
								syncPreview()
							end
						end,
					})
				end,
				onClear = function() layer.width = nil; reopen() end,
			},

			{
				title = 'direction',
				val = layer.direction,
				onClick = function()
					modalHost:openGridPicker({
						title = 'direction',
						items = {{label = '1', value = 1}, {label = '-1', value = -1}},
						selected = layer.direction,
						cols = 2,
						fillRows = 1,
						confirm = true,
						helpKey = 'direction',
						onSelect = function(v) layer.direction = v; reopen() end,
					})
				end,
				onClear = function() layer.direction = nil; reopen() end,
			},
			{
				title = 'bounce',
				val = layer.bounce and 'yes' or nil,
				onClick = function() layer.bounce = not layer.bounce; reopen() end,
				onClear = function() layer.bounce = nil; reopen() end,
			},

			{
				title = 'bpm',
				val = (layer.bpm ~= nil and layer.bpm ~= 'master' and not (layer.bpm == 60 and not layer.bpmCustom)) and layer.bpm or (`master ({math.round((shared.getEffectiveBpm and shared.getEffectiveBpm()) or 120)})`),
				onClick = function() editNumOrSlot('bpm', 'bpm', 'bpm') end,
				onClear = function() layer.bpm = nil; layer.bpmCustom = nil; reopen() end,
			},
			nil,

			{
				title = 'scale',
				val = layer.scale,
				onClick = function()
					modalHost:openGridPicker({
						title = 'scale',
						items = {'absolute', 'relative'},
						selected = layer.scale or 'absolute',
						cols = 2,
						fillRows = 1,
						confirm = true,
						helpKey = 'scale',
						onSelect = function(v) layer.scale = v; reopen() end,
					})
				end,
				onClear = function() layer.scale = nil; reopen() end,
			},
			nil,

			{
				title = 'range: from',
				val = layer.rangeFrom,
				onClick = function() editNumOrSlot('rangeFrom', 'range: from', 'range') end,
				onClear = function() layer.rangeFrom = nil; reopen() end,
			},
			{
				title = 'range: to',
				val = layer.rangeTo,
				onClick = function() editNumOrSlot('rangeTo', 'range: to', 'range') end,
				onClear = function() layer.rangeTo = nil; reopen() end,
			},

			{
				title = 'phase: from',
				val = layer.phaseFrom,
				onClick = function() editNumOrSlot('phaseFrom', 'phase: from', 'phase') end,
				onClear = function() layer.phaseFrom = nil; reopen() end,
			},
			{
				title = 'phase: to',
				val = layer.phaseTo,
				onClick = function() editNumOrSlot('phaseTo', 'phase: to', 'phase') end,
				onClear = function() layer.phaseTo = nil; reopen() end,
			},

			{
				title = 'groups',
				val = layer.groups,
				onClick = function() editNumOrSlot('groups', 'groups', 'groups') end,
				onClear = function() layer.groups = nil; reopen() end,
			},
			{
				title = 'blocks',
				val = layer.blocks,
				onClick = function() editNumOrSlot('blocks', 'blocks', 'blocks') end,
				onClear = function() layer.blocks = nil; reopen() end,
			},

			{
				title = 'wings',
				val = layer.wings,
				onClick = function() editNumOrSlot('wings', 'wings', 'wings') end,
				onClear = function() layer.wings = nil; reopen() end,
			},
			{
				title = 'pattern',
				val = layer.pattern or 'all',
				onClick = function()
					modalHost:openGridPicker({
						title = 'effect pattern',
						items = {'all', 'odd', 'even', 'left', 'right', 'in', 'out', 'random'},
						selected = layer.pattern or 'all',
						cols = 4,
						fillRows = 2,
						confirm = true,
						onSelect = function(v) layer.pattern = v; reopen() end,
					})
				end,
				onClear = function() layer.pattern = nil; reopen() end,
			},

			{
				title = 'phase axis',
				val = layer.phaseAxis or 'index',
				onClick = function()
					modalHost:openGridPicker({
						title = 'spatial phase axis',
						subtitle = 'distribute phase by patch index or real 3D stage position',
						items = {'index', 'x', 'y', 'z', 'radial'},
						selected = layer.phaseAxis or 'index',
						confirm = true,
						onSelect = function(v) layer.phaseAxis = v or 'index'; reopen() end,
					})
				end,
				onClear = function() layer.phaseAxis = 'index'; reopen() end,
			},
			false,
		}

		for i = 1, #rows do
			local spec = rows[i]
			if spec then
				local card = makeParamCard(modal.body and scroll, spec.title, spec.val, spec.val ~= nil, false, spec.onClick, spec.onClear)
				card.LayoutOrder = i
			else
				addEmptySlot(i)
			end
		end

		scroll.CanvasSize = UDim2.fromOffset(0, math.ceil(#rows / 2) * (108 + 14))
		scroll.CanvasPosition = Vector2.new(0, lastScrollY)
	end

	openSelf()
end

local peekFields = {
	{key = 'group', label = 'group'},
	{key = 'attribute', label = 'attribute'},
	{key = 'rangeFrom', label = '(range: from)'},
	{key = 'rangeTo', label = '(range: to)'},
	{key = 'attack', label = '(duration: attack)'},
	{key = 'dwell', label = '(duration: dwell)'},
	{key = 'decay', label = '(duration: decay)'},
}

function editors.openStepEditor(modalHost, existingSlot, startSlotPicker, onSave)
	local isEdit = existingSlot ~= nil
	local draft = isEdit and common.deepCopy(existingSlot) or {
		name = nil,
		entries = {
			{wait = 0, attribute = 'dim', rangeFrom = 0, rangeTo = 100, decay = 0.5},
		},
	}
	if not draft.entries or #draft.entries == 0 then
		draft.entries = {{wait = 0, attribute = 'dim', rangeFrom = 0, rangeTo = 100}}
	end
	local selectedIdx = 1
	local peekIdx = 1

	local function openSelf(noAnim)
		selectedIdx = math.clamp(selectedIdx, 1, #draft.entries)
		local entry = draft.entries[selectedIdx]
		local times = stepEngine.getCumulativeTimes(draft.entries)

		local modal = modalHost:openCustom({
			title = isEdit and `editing the "{existingSlot.name}" step` or 'new step',
			dimTitle = true,
			width = 1040,
			height = 760,
			noAnim = noAnim == true,
			helpKey = 'steps',
			actions = {
				{kind = 'close'},
				{
					kind = 'accept',
					onClick = function()
						modalHost:closeTop()
						if isEdit then
							onSave(existingSlot.name, draft)
						else
							modalHost:openTextInput({
								title = 'making a new step',
								subtitle = 'input a name for it',
								validate = function(txt)
									if #txt:gsub('%s+', '') == 0 then return false, 'invalid name', "name can't be empty" end
									return true
								end,
								onAccept = function(name)
									draft.name = name:gsub('^%s+', ''):gsub('%s+$', '')
									onSave(draft.name, draft)
								end,
							})
						end
					end,
				},
			},
		})

		local function reopen()
			modalHost:closeTop(true)
			openSelf(true)
		end

		local leftScroll = Instance.new('ScrollingFrame')
		leftScroll.Position = UDim2.fromOffset(0, 0)
		leftScroll.Size = UDim2.new(0.64, -12, 1, -76)
		leftScroll.BackgroundTransparency = 1
		leftScroll.BorderSizePixel = 0
		leftScroll.ScrollBarThickness = 6
		leftScroll.ScrollBarImageColor3 = common.color.scroll
		leftScroll.ZIndex = 4
		leftScroll.Parent = modal.body

		local rowH = 56
		local minRows = math.max(9, #draft.entries)
		leftScroll.CanvasSize = UDim2.fromOffset(0, minRows * (rowH + 8))

		local pf = peekFields[peekIdx]
		for i = 1, minRows do
			local e = draft.entries[i]
			local y = (i - 1) * (rowH + 8)

			local cumLbl = Instance.new('TextLabel')
			cumLbl.Position = UDim2.fromOffset(0, y)
			cumLbl.Size = UDim2.fromOffset(118, rowH)
			cumLbl.BackgroundTransparency = 1
			cumLbl.FontFace = common.font.regular
			cumLbl.Text = e and common.formatDuration(times[i].cumulative) or '--:--.--'
			cumLbl.TextColor3 = e and common.color.text or common.color.textMuted
			cumLbl.TextSize = 21
			cumLbl.TextXAlignment = Enum.TextXAlignment.Left
			cumLbl.ZIndex = 4
			cumLbl.Parent = leftScroll

			if e then
				local isSel = (i == selectedIdx)
				local pill = Instance.new('TextButton')
				pill.Position = UDim2.fromOffset(126, y)
				pill.Size = UDim2.new(1, -140, 0, rowH)
				pill.BackgroundColor3 = isSel and common.color.cardSetTop or common.color.tile
				pill.Text = ''
				pill.AutoButtonColor = false
				pill.ZIndex = 4
				pill.Parent = leftScroll
				makeCorner(pill, 12)

				local deltaLbl = Instance.new('TextLabel')
				deltaLbl.Position = UDim2.fromOffset(16, 0)
				deltaLbl.Size = UDim2.fromOffset(146, rowH)
				deltaLbl.BackgroundTransparency = 1
				deltaLbl.FontFace = common.font.regular
				deltaLbl.Text = '+' .. common.formatDuration(times[i].delta)
				deltaLbl.TextColor3 = common.color.white
				deltaLbl.TextSize = 21
				deltaLbl.TextXAlignment = Enum.TextXAlignment.Left
				deltaLbl.ZIndex = 5
				deltaLbl.Parent = pill

				local rawPeek = e[pf.key]
				local peekStr = rawPeek ~= nil and (type(rawPeek) == 'table' and `{#rawPeek} sel` or lt(tostring(rawPeek))) or lt('none')
				local peekLbl = Instance.new('TextLabel')
				peekLbl.AnchorPoint = Vector2.new(1, 0)
				peekLbl.Position = UDim2.new(1, -16, 0, 0)
				peekLbl.Size = UDim2.new(1, -176, 1, 0)
				peekLbl.BackgroundTransparency = 1
				peekLbl.FontFace = common.font.regular
				peekLbl.Text = `{lt(pf.label)}: {peekStr}`
				peekLbl.TextColor3 = common.color.white
				peekLbl.TextSize = 21
				peekLbl.TextXAlignment = Enum.TextXAlignment.Right
				peekLbl.TextTruncate = Enum.TextTruncate.AtEnd
				peekLbl.ZIndex = 5
				peekLbl.Parent = pill

				pill.MouseButton1Click:Connect(function()
					selectedIdx = i
					reopen()
				end)
			else
				local ghostRow = Instance.new('Frame')
				ghostRow.Position = UDim2.fromOffset(126, y)
				ghostRow.Size = UDim2.new(1, -140, 0, rowH)
				ghostRow.BackgroundColor3 = common.color.modal
				ghostRow.BorderSizePixel = 0
				ghostRow.ZIndex = 4
				ghostRow.Parent = leftScroll
				makeCorner(ghostRow, 12)
				makeStroke(ghostRow, Color3.fromRGB(34, 34, 34), 2)
			end
		end

		local rightScroll = Instance.new('ScrollingFrame')
		rightScroll.Position = UDim2.new(0.64, 8, 0, 0)
		rightScroll.Size = UDim2.new(0.36, -8, 1, -76)
		rightScroll.BackgroundTransparency = 1
		rightScroll.BorderSizePixel = 0
		rightScroll.ScrollBarThickness = 6
		rightScroll.ScrollBarImageColor3 = common.color.scroll
		rightScroll.ZIndex = 4
		rightScroll.Parent = modal.body

		local rList = Instance.new('UIListLayout')
		rList.Padding = UDim.new(0, 12)
		rList.SortOrder = Enum.SortOrder.LayoutOrder
		rList.Parent = rightScroll

		local function editStepNum(field, label, helpKey)
			modalHost:openTextInput({
				title = label,
				subtitle = 'input a number',
				initial = entry[field] ~= nil and tostring(entry[field]) or '',
				helpKey = helpKey,
				validate = function(txt)
					local clean = txt:gsub('^%s+', ''):gsub('%s+$', '')
					if #clean == 0 or shared.isSlotPath(clean) or tonumber(clean) ~= nil then
						return true
					end
					return false, 'invalid value', 'enter a number or pick a reactive slot'
				end,
				onSearch = function()
					modalHost:closeAll()
					startSlotPicker(label, entry[field], function(pickedPath)
						if pickedPath then entry[field] = pickedPath end
						openSelf()
					end)
				end,
				onAccept = function(txt)
					local clean = txt:gsub('^%s+', ''):gsub('%s+$', '')
					if #clean == 0 then
						entry[field] = nil
					elseif shared.isSlotPath(clean) then
						entry[field] = clean
					else
						local n = tonumber(clean)
						if n then entry[field] = n end
					end
					reopen()
				end,
			})
		end

		local inspSpecs = {
			{title = 'wait', val = entry.wait, onClick = function() editStepNum('wait', 'wait', 'wait') end, onClear = function() entry.wait = nil; reopen() end},
			{
				title = 'group',
				val = type(entry.group) == 'string' and entry.group or (type(entry.group) == 'table' and `{#entry.group} sel` or nil),
				onClick = function()
					modalHost:openMenu('group', 'choose a group source', {
						{
							label = 'select a group slot on canvas',
							onClick = function()
								modalHost:closeAll()
								startSlotPicker('group', type(entry.group) == 'string' and entry.group or nil, function(pickedPath)
									if pickedPath then
										entry.group = pickedPath
										sanitizeAttrForGroup(entry, entry.group)
									end
									openSelf()
								end)
							end,
						},
						{
							label = `use current fixture selections ({#shared.selections})`,
							onClick = function()
								if #shared.selections > 0 then
									entry.group = common.deepCopy(shared.selections)
									sanitizeAttrForGroup(entry, entry.group)
								end
								reopen()
							end,
						},
					})
				end,
				onClear = function() entry.group = nil; reopen() end,
			},
			{
				title = 'attribute',
				val = entry.attribute,
				onClick = function()
					local allowedAttrs, wasFiltered = getAllowedAttributesForGroup(entry.group)
					modalHost:openGridPicker({
						title = 'attribute',
						subtitle = wasFiltered and 'showing attributes supported by selected fixture/group' or nil,
						items = allowedAttrs,
						selected = entry.attribute,
						confirm = true,
						onSelect = function(v) entry.attribute = v; reopen() end,
					})
				end,
				onClear = function() entry.attribute = nil; reopen() end,
			},
			{title = 'range: from', val = entry.rangeFrom, onClick = function() editStepNum('rangeFrom', 'range: from', 'range') end, onClear = function() entry.rangeFrom = nil; reopen() end},
			{title = 'range: to', val = entry.rangeTo, onClick = function() editStepNum('rangeTo', 'range: to', 'range') end, onClear = function() entry.rangeTo = nil; reopen() end},
			{title = 'duration: attack', val = entry.attack, onClick = function() editStepNum('attack', 'duration: attack', 'duration') end, onClear = function() entry.attack = nil; reopen() end},
			{title = 'duration: dwell', val = entry.dwell, onClick = function() editStepNum('dwell', 'duration: dwell', 'duration') end, onClear = function() entry.dwell = nil; reopen() end},
			{title = 'duration: decay', val = entry.decay, onClick = function() editStepNum('decay', 'duration: decay', 'duration') end, onClear = function() entry.decay = nil; reopen() end},
			{
				title = 'move in black (MIB)',
				val = draft.mibEnabled and 'yes' or 'no',
				onClick = function() draft.mibEnabled = not draft.mibEnabled; reopen() end,
				onClear = function() draft.mibEnabled = false; reopen() end,
			},
		}

		for i, sp in inspSpecs do
			local card = makeParamCard(rightScroll, sp.title, sp.val, sp.val ~= nil, false, sp.onClick, sp.onClear)
			card.Size = UDim2.new(1, -14, 0, 102)
			card.LayoutOrder = i
		end
		rightScroll.CanvasSize = UDim2.fromOffset(0, #inspSpecs * 114)

		local btm = Instance.new('Frame')
		btm.AnchorPoint = Vector2.new(0, 1)
		btm.Position = UDim2.new(0, 0, 1, 0)
		btm.Size = UDim2.new(1, 0, 0, 58)
		btm.BackgroundTransparency = 1
		btm.ZIndex = 5
		btm.Parent = modal.body

		local function makeActBtn(text, x, w, col, enabled, cb)
			local b = Instance.new('TextButton')
			b.Position = UDim2.fromOffset(x, 6)
			b.Size = UDim2.fromOffset(w, 48)
			b.BackgroundColor3 = common.color.black
			b.AutoButtonColor = false
			b.FontFace = common.font.regular
			b.Text = lt(text)
			b.TextColor3 = enabled == false and common.color.textMuted or (col or common.color.white)
			b.TextSize = 22
			b.ZIndex = 5
			b.Parent = btm
			makeCorner(b, 12)
			if enabled ~= false then
				b.MouseButton1Click:Connect(cb)
			end
			return b
		end

		makeActBtn('delete', 0, 118, common.color.red, #draft.entries > 1, function()
			table.remove(draft.entries, selectedIdx)
			selectedIdx = math.clamp(selectedIdx, 1, #draft.entries)
			reopen()
		end)
		makeActBtn('duplicate', 130, 134, nil, true, function()
			table.insert(draft.entries, selectedIdx + 1, common.deepCopy(entry))
			selectedIdx += 1
			reopen()
		end)
		makeActBtn('create', 276, 116, nil, true, function()
			table.insert(draft.entries, selectedIdx + 1, {wait = 0.2, attribute = 'dim', rangeFrom = 0, rangeTo = 100})
			selectedIdx += 1
			reopen()
		end)

		makeActBtn('up', 462, 108, nil, selectedIdx > 1, function()
			draft.entries[selectedIdx], draft.entries[selectedIdx - 1] = draft.entries[selectedIdx - 1], draft.entries[selectedIdx]
			selectedIdx -= 1
			reopen()
		end)
		makeActBtn('down', 582, 108, nil, selectedIdx < #draft.entries, function()
			draft.entries[selectedIdx], draft.entries[selectedIdx + 1] = draft.entries[selectedIdx + 1], draft.entries[selectedIdx]
			selectedIdx += 1
			reopen()
		end)

		local peekBox = Instance.new('Frame')
		peekBox.AnchorPoint = Vector2.new(1, 0)
		peekBox.Position = UDim2.new(1, 0, 0, 6)
		peekBox.Size = UDim2.fromOffset(172, 48)
		peekBox.BackgroundColor3 = common.color.black
		peekBox.BorderSizePixel = 0
		peekBox.ZIndex = 5
		peekBox.Parent = btm
		makeCorner(peekBox, 12)

		local pMin = Instance.new('TextButton')
		pMin.Size = UDim2.fromOffset(44, 48)
		pMin.BackgroundTransparency = 1
		pMin.FontFace = common.font.bold
		pMin.Text = '-'
		pMin.TextColor3 = common.color.textDim
		pMin.TextSize = 24
		pMin.ZIndex = 6
		pMin.Parent = peekBox

		local pLbl = Instance.new('TextLabel')
		pLbl.Position = UDim2.fromOffset(44, 0)
		pLbl.Size = UDim2.fromOffset(84, 48)
		pLbl.BackgroundTransparency = 1
		pLbl.FontFace = common.font.regular
		pLbl.Text = lt('peek')
		pLbl.TextColor3 = common.color.white
		pLbl.TextSize = 22
		pLbl.ZIndex = 6
		pLbl.Parent = peekBox

		local pPlus = Instance.new('TextButton')
		pPlus.Position = UDim2.fromOffset(128, 0)
		pPlus.Size = UDim2.fromOffset(44, 48)
		pPlus.BackgroundTransparency = 1
		pPlus.FontFace = common.font.bold
		pPlus.Text = '+'
		pPlus.TextColor3 = common.color.textDim
		pPlus.TextSize = 24
		pPlus.ZIndex = 6
		pPlus.Parent = peekBox

		pMin.MouseButton1Click:Connect(function()
			peekIdx = ((peekIdx - 2) % #peekFields) + 1
			reopen()
		end)
		pPlus.MouseButton1Click:Connect(function()
			peekIdx = (peekIdx % #peekFields) + 1
			reopen()
		end)
	end

	openSelf()
end

local clipColors = {
	effect = Color3.fromRGB(154, 108, 246),
	position = Color3.fromRGB(70, 180, 220),
	color = Color3.fromRGB(235, 170, 60),
	step = Color3.fromRGB(80, 200, 120),
	intensity = Color3.fromRGB(190, 195, 210),
	iris = Color3.fromRGB(70, 210, 195),
	gobo = Color3.fromRGB(165, 118, 250),
	gif = Color3.fromRGB(240, 100, 180),
	texture = Color3.fromRGB(85, 205, 190),
	fader = Color3.fromRGB(235, 190, 65),
	hoist = Color3.fromRGB(240, 128, 52),
	attr = Color3.fromRGB(115, 168, 248),
	laserLC = Color3.fromRGB(214, 76, 124),
	song = Color3.fromRGB(64, 198, 128),
	blackout = Color3.fromRGB(62, 64, 72),
}

local function collectShowfileClips()
	local list = {}
	local sf = shared.showfile
	if not sf or type(sf.tabs) ~= 'table' then return list end
	local validKinds = {effect = true, position = true, color = true, step = true, intensity = true, iris = true, gobo = true, gif = true, texture = true, songs = true}
	for _, tabName in (sf.tabsOrder or {}) do
		local tab = sf.tabs[tabName]
		if tab and tab.pages then
			for pi, pg in tab.pages do
				for _, w in (pg.windows or {}) do
					if validKinds[w.kind] and type(w.slots) == 'table' then
						for sk, sl in w.slots do
							if w.kind == 'songs' then
								if sk ~= '1,1' and type(sl) == 'table' and (sl.songId or sl.name) then
									table.insert(list, {
										kind = 'song',
										label = sl.name or 'song',
										songId = sl.songId,
										songName = sl.name,
										speed = sl.speed,
										pitch = sl.pitch,
										duration = 23,
										slotPath = sl.name and shared.makeSlotPath(w.name, sl.name) or nil,
										slotLoc = {tab = tabName, page = pi, winId = w.id, sk = sk},
										meta = `{tabName} / {pg.name or pi}`,
									})
								end
							elseif type(sl) == 'table' and (sl.name or w.kind == 'intensity' or w.kind == 'iris' or w.kind == 'gobo') then
								table.insert(list, {
									kind = w.kind,
									label = sl.name or (w.kind == 'gobo' and `Gobo {sl.gobo or 0}` or `{sl.value or 0}%`),
									value = sl.value,
									gobo = sl.gobo,
									spin = sl.spin,
									colors = sl.colors and common.deepCopy(sl.colors) or nil,
									texDef = sl.texDef and common.deepCopy(sl.texDef) or nil,
									gifData = sl.gifDef and common.deepCopy(sl.gifDef) or sl.gifName,
									group = sl.group and common.deepCopy(sl.group) or nil,
									slotPath = sl.name and shared.makeSlotPath(w.name, sl.name) or nil,
									slotLoc = {tab = tabName, page = pi, winId = w.id, sk = sk},
									meta = `{tabName} / {pg.name or pi}`,
								})
							end
						end
					end
				end
			end
		end
	end
	table.sort(list, function(a, b)
		if a.kind ~= b.kind then return a.kind < b.kind end
		return a.label:lower() < b.label:lower()
	end)
	table.insert(list, {kind = 'song', label = 'custom song id', songId = 'rbxassetid://96861405864003', songName = 'Timecode Audio', duration = 23, meta = 'audio sync'})
	table.insert(list, {kind = 'blackout', label = 'blackout drop', duration = 1, meta = 'laser blackout'})
	table.insert(list, {kind = 'intensity', label = 'dim 100%', value = 100, meta = 'intensity cue'})
	table.insert(list, {kind = 'intensity', label = 'dim 50%', value = 50, meta = 'intensity cue'})
	table.insert(list, {kind = 'intensity', label = 'dim 0%', value = 0, meta = 'intensity cue'})
	return list
end

function editors.openTimecodeEditor(modalHost, existingSlot, startSlotPicker, onSave, slotKey)
	local isEdit = existingSlot ~= nil
	local draft = isEdit and common.deepCopy(existingSlot) or {
		name = nil,
		duration = 16,
		loop = false,
		tracks = {
			{id = 't1', name = 'track 1', muted = false, clips = {}},
			{id = 't2', name = 'track 2', muted = false, clips = {}},
		},
	}
	draft.duration = math.max(4, tonumber(draft.duration) or 16)
	draft.loop = draft.loop == true
	if type(draft.tracks) ~= 'table' or #draft.tracks == 0 then
		draft.tracks = {{id = 't1', name = 'track 1', muted = false, clips = {}}}
	end

	local previewKey = `__preview:{slotKey or 'new'}`
	local activeTrackIdx = 1
	local selectedTrackId = nil
	local selectedClipId = nil
	local pxPerSec = 68
	local playheadT = 0
	local filterKind = 'all'
	local previewConn = nil
	local dragConns = {}

	local function snapTime(t)
		return math.max(0, math.floor(t * 4 + 0.5) / 4)
	end

	local function getSelectedClip()
		if not selectedTrackId or not selectedClipId then return nil, nil, nil end
		for _, tr in draft.tracks do
			if tr.id == selectedTrackId then
				for ci, cl in (tr.clips or {}) do
					if cl.id == selectedClipId then
						return tr, cl, ci
					end
				end
			end
		end
		return nil, nil, nil
	end

	local function clearDragConns()
		for _, c in dragConns do
			if type(c) == 'function' then
				c()
			elseif typeof(c) == 'RBXScriptConnection' or (type(c) == 'table' and c.Disconnect) then
				c:Disconnect()
			end
		end
		table.clear(dragConns)
	end

	local function openSelf(noAnim)

	local modal = modalHost:openCustom({
		title = isEdit and `timeline: '{existingSlot.name}'` or 'new timecode timeline',
		dimTitle = true,
		width = 1400,
		height = 840,
		noAnim = noAnim == true,
		helpKey = 'faders',
		actions = {
			{kind = 'close'},
			{
				kind = 'accept',
				onClick = function()
					if previewConn then previewConn:Disconnect(); previewConn = nil end
					clearDragConns()
					if timecodeEngine then timecodeEngine.stop(previewKey, false) end
					modalHost:closeTop()
					if isEdit then
						onSave(existingSlot.name, draft)
					else
						modalHost:openTextInput({
							title = 'new timecode',
							subtitle = 'input a name for this timeline',
							validate = function(txt)
								if #txt:gsub('%s+', '') == 0 then return false, 'invalid name', "name can't be empty" end
								return true
							end,
							onAccept = function(name)
								draft.name = name:gsub('^%s+', ''):gsub('%s+$', '')
								onSave(draft.name, draft)
							end,
						})
					end
				end,
			},
		},
	})

	local function getUiScale()
		return math.max(0.01, modal.holder.AbsoluteSize.X / 1600)
	end

	local body = modal.body
	local headerW = 210
	local lanesW = 1340 - headerW - 12
	local laneH = 66

	local topBar = Instance.new('Frame')
	topBar.Size = UDim2.new(1, 0, 0, 52)
	topBar.BackgroundColor3 = common.color.tile
	topBar.BorderSizePixel = 0
	topBar.ZIndex = 5
	topBar.Parent = body
	makeCorner(topBar, 12)

	local function makeTopBtn(x, w, text, col)
		local b = Instance.new('TextButton')
		b.Position = UDim2.fromOffset(x, 7)
		b.Size = UDim2.fromOffset(w, 38)
		b.BackgroundColor3 = common.color.black
		b.AutoButtonColor = false
		b.FontFace = common.font.bold
		b.Text = lt(text)
		b.TextColor3 = col or common.color.white
		b.TextSize = 18
		b.ZIndex = 6
		b.Parent = topBar
		makeCorner(b, 10)
		return b
	end

	local playBtn = makeTopBtn(10, 96, 'play', common.color.white)
	local stopBtn = makeTopBtn(114, 78, 'stop')
	local loopBtn = makeTopBtn(200, 106, draft.loop and 'loop: on' or 'loop: off', draft.loop and common.color.yellow or common.color.textDim)

	local timeLbl = Instance.new('TextLabel')
	timeLbl.Position = UDim2.fromOffset(318, 0)
	timeLbl.Size = UDim2.fromOffset(220, 52)
	timeLbl.BackgroundTransparency = 1
	timeLbl.FontFace = common.font.bold
	timeLbl.Text = string.format('%.2fs / %.0fs', playheadT, draft.duration)
	timeLbl.TextColor3 = common.color.white
	timeLbl.TextSize = 20
	timeLbl.TextXAlignment = Enum.TextXAlignment.Left
	timeLbl.ZIndex = 6
	timeLbl.Parent = topBar

	local durMin = makeTopBtn(548, 50, '-4s')
	local durPlus = makeTopBtn(604, 52, '+4s')
	local zoomOut = makeTopBtn(666, 80, 'zoom -')
	local zoomIn = makeTopBtn(752, 80, 'zoom +')
	local bpmSyncBtn = makeTopBtn(844, 146, draft.bpmLink and 'bpm: sync' or 'bpm: fixed', draft.bpmLink and common.color.yellow or common.color.textDim)
	local addTrackBtn = makeTopBtn(0, 126, '+ track', common.color.green)
	addTrackBtn.AnchorPoint = Vector2.new(1, 0)
	addTrackBtn.Position = UDim2.new(1, -10, 0, 7)

	local tlFrame = Instance.new('Frame')
	tlFrame.Position = UDim2.fromOffset(0, 60)
	tlFrame.Size = UDim2.new(1, 0, 0, 412)
	tlFrame.BackgroundColor3 = common.color.modal
	tlFrame.BorderSizePixel = 0
	tlFrame.ClipsDescendants = true
	tlFrame.ZIndex = 4
	tlFrame.Parent = body
	makeCorner(tlFrame, 12)
	makeStroke(tlFrame, common.color.strokeDim, 2)

	local rulerCorner = Instance.new('Frame')
	rulerCorner.Size = UDim2.fromOffset(headerW, 34)
	rulerCorner.BackgroundColor3 = common.color.tile
	rulerCorner.BorderSizePixel = 0
	rulerCorner.ZIndex = 6
	rulerCorner.Parent = tlFrame

	local rcLbl = Instance.new('TextLabel')
	rcLbl.Size = UDim2.fromScale(1, 1)
	rcLbl.BackgroundTransparency = 1
	rcLbl.FontFace = common.font.bold
	rcLbl.Text = lt('tracks')
	rcLbl.TextColor3 = common.color.white
	rcLbl.TextSize = 20
	rcLbl.ZIndex = 7
	rcLbl.Parent = rulerCorner

	local laneScroll = Instance.new('ScrollingFrame')
	laneScroll.Position = UDim2.fromOffset(headerW, 0)
	laneScroll.Size = UDim2.new(1, -headerW, 1, 0)
	laneScroll.BackgroundTransparency = 1
	laneScroll.BorderSizePixel = 0
	laneScroll.ScrollBarThickness = 8
	laneScroll.ScrollBarImageColor3 = common.color.scroll
	laneScroll.ZIndex = 5
	laneScroll.Parent = tlFrame

	local headerScroll = Instance.new('ScrollingFrame')
	headerScroll.Position = UDim2.fromOffset(0, 34)
	headerScroll.Size = UDim2.fromOffset(headerW, 412 - 34)
	headerScroll.BackgroundTransparency = 1
	headerScroll.BorderSizePixel = 0
	headerScroll.ScrollBarThickness = 0
	headerScroll.ScrollingEnabled = false
	headerScroll.ZIndex = 5
	headerScroll.Parent = tlFrame

	laneScroll:GetPropertyChangedSignal('CanvasPosition'):Connect(function()
		headerScroll.CanvasPosition = Vector2.new(0, laneScroll.CanvasPosition.Y)
	end)

	local inspBar = Instance.new('Frame')
	inspBar.Position = UDim2.fromOffset(0, 480)
	inspBar.Size = UDim2.new(1, 0, 0, 48)
	inspBar.BackgroundColor3 = common.color.tile
	inspBar.BorderSizePixel = 0
	inspBar.ZIndex = 5
	inspBar.Parent = body
	makeCorner(inspBar, 10)

	local palBar = Instance.new('Frame')
	palBar.Position = UDim2.fromOffset(0, 536)
	palBar.Size = UDim2.new(1, 0, 1, -536)
	palBar.BackgroundColor3 = common.color.modal
	palBar.BorderSizePixel = 0
	palBar.ZIndex = 5
	palBar.Parent = body
	makeCorner(palBar, 12)
	makeStroke(palBar, common.color.strokeDim, 2)

	local palTitle = Instance.new('TextLabel')
	palTitle.Position = UDim2.fromOffset(14, 8)
	palTitle.Size = UDim2.fromOffset(390, 28)
	palTitle.BackgroundTransparency = 1
	palTitle.FontFace = common.font.bold
	palTitle.TextColor3 = common.color.white
	palTitle.TextSize = 20
	palTitle.TextXAlignment = Enum.TextXAlignment.Left
	palTitle.TextTruncate = Enum.TextTruncate.AtEnd
	palTitle.ZIndex = 6
	palTitle.Parent = palBar

	local palCatsFrame = Instance.new('Frame')
	palCatsFrame.Position = UDim2.fromOffset(412, 6)
	palCatsFrame.Size = UDim2.new(1, -424, 0, 34)
	palCatsFrame.BackgroundTransparency = 1
	palCatsFrame.ZIndex = 6
	palCatsFrame.Parent = palBar

	local palScroll = Instance.new('ScrollingFrame')
	palScroll.Position = UDim2.fromOffset(12, 44)
	palScroll.Size = UDim2.new(1, -24, 1, -54)
	palScroll.BackgroundTransparency = 1
	palScroll.BorderSizePixel = 0
	palScroll.ScrollBarThickness = 6
	palScroll.ScrollBarImageColor3 = common.color.scroll
	palScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	palScroll.CanvasSize = UDim2.fromOffset(0, 0)
	palScroll.ZIndex = 6
	palScroll.Parent = palBar

	local laneFrames = {}
	local playheadLine = nil

	local refreshAll
	local refreshInspector
	local refreshPalette

	local function addClipToTrack(trackIdx, item, startT)
		local tr = draft.tracks[math.clamp(trackIdx, 1, #draft.tracks)]
		if not tr then return end
		tr.clips = tr.clips or {}
		local useStart = snapTime(math.clamp(startT, 0, math.max(0, draft.duration - 0.5)))
		local nc = {
			id = 'cl_' .. common.guid():sub(1, 6),
			kind = item.kind,
			label = item.label,
			slotPath = item.slotPath,
			slotLoc = item.slotLoc and common.deepCopy(item.slotLoc) or nil,
			value = item.value,
			gobo = item.gobo,
			spin = item.spin,
			colors = item.colors and common.deepCopy(item.colors) or nil,
			texDef = item.texDef and common.deepCopy(item.texDef) or nil,
			gifData = item.gifData and common.deepCopy(item.gifData) or nil,
			data = item.data and common.deepCopy(item.data) or nil,
			patch = item.patch and common.deepCopy(item.patch) or nil,
			songId = item.songId,
			songName = item.songName,
			speed = item.speed,
			pitch = item.pitch,
			offset = item.offset,
			group = (item.group and common.deepCopy(item.group)) or ((#shared.selections > 0) and common.deepCopy(shared.selections) or nil),
			startTime = useStart,
			duration = item.duration or 4,
		}
		table.insert(tr.clips, nc)
		selectedTrackId = tr.id
		selectedClipId = nc.id
		if nc.startTime + nc.duration > draft.duration then
			draft.duration = math.ceil(nc.startTime + nc.duration)
		end
		if timecodeEngine then timecodeEngine.updateTimelineData(previewKey, draft) end
		refreshAll()
	end

	refreshInspector = function()
		inspBar:ClearAllChildren()
		local selTr, selClip, selIdx = getSelectedClip()
		local inspLbl = Instance.new('TextLabel')
		inspLbl.Position = UDim2.fromOffset(14, 0)
		inspLbl.Size = UDim2.fromOffset(516, 48)
		inspLbl.BackgroundTransparency = 1
		inspLbl.FontFace = common.font.bold
		inspLbl.TextColor3 = selClip and common.color.white or Color3.fromRGB(200, 204, 214)
		inspLbl.TextSize = 19
		inspLbl.TextXAlignment = Enum.TextXAlignment.Left
		inspLbl.TextTruncate = Enum.TextTruncate.AtEnd
		inspLbl.ZIndex = 6
		inspLbl.Parent = inspBar

		if selClip then
			inspLbl.Text = `[{lt(selClip.kind)}] {selClip.label}  |  {lt('start')} {string.format('%.2fs', selClip.startTime or 0)}  |  {lt('dur')} {string.format('%.2fs', selClip.duration or 1)}`
			local function makeInspBtn(x, w, txt, col, cb)
				local b = Instance.new('TextButton')
				b.Position = UDim2.fromOffset(x, 6)
				b.Size = UDim2.fromOffset(w, 36)
				b.BackgroundColor3 = common.color.black
				b.AutoButtonColor = false
				b.FontFace = common.font.bold
				b.Text = lt(txt)
				b.TextColor3 = col or common.color.white
				b.TextSize = 16
				b.ZIndex = 6
				b.Parent = inspBar
				makeCorner(b, 8)
				b.MouseButton1Click:Connect(cb)
				return b
			end
			makeInspBtn(540, 90, 'start -0.5', common.color.white, function()
				selClip.startTime = snapTime((selClip.startTime or 0) - 0.5)
				refreshAll()
			end)
			makeInspBtn(638, 90, 'start +0.5', common.color.white, function()
				selClip.startTime = snapTime((selClip.startTime or 0) + 0.5)
				refreshAll()
			end)
			makeInspBtn(736, 86, 'dur -0.5', common.color.white, function()
				selClip.duration = math.max(0.25, snapTime((selClip.duration or 1) - 0.5))
				refreshAll()
			end)
			makeInspBtn(830, 86, 'dur +0.5', common.color.white, function()
				selClip.duration = snapTime((selClip.duration or 1) + 0.5)
				refreshAll()
			end)
			makeInspBtn(924, 72, 'dup', common.color.white, function()
				local trIdx = table.find(draft.tracks, selTr) or activeTrackIdx
				addClipToTrack(trIdx, selClip, (selClip.startTime or 0) + (selClip.duration or 1))
			end)
			if selClip.kind == 'song' then
				inspLbl.Text = `[{lt(selClip.kind)}] {selClip.label}  |  {string.format('%.2fs', selClip.startTime or 0)}..{string.format('%.1fs', selClip.duration or 1)}  |  {string.format('%.2fx', tonumber(selClip.speed) or 1)} p{string.format('%.2f', tonumber(selClip.pitch) or 1)}`
				makeInspBtn(1002, 74, 'id', common.color.yellow, function()
					modalHost:openTextInput({
						title = 'timecode song id',
						subtitle = 'enter approved roblox audio asset id',
						initial = tostring(selClip.songId or ''),
						validate = function(txt)
							local digits = tostring(txt):match('%d+')
							if not digits then return false, 'invalid id', 'must contain numeric asset id' end
							return true
						end,
						onAccept = function(txt)
							local digits = tostring(txt):match('%d+')
							if digits then
								selClip.songId = 'rbxassetid://' .. digits
								selClip.label = selClip.songName or ('Song ' .. digits:sub(-4))
							end
							refreshAll()
						end,
					})
				end)
				makeInspBtn(1082, 82, 'spd/p', common.color.green, function()
					local function applySP(newS, newP)
						selClip.speed = math.clamp(math.round((tonumber(newS) or 1) * 100) / 100, 0.25, 2.5)
						selClip.pitch = math.clamp(math.round((tonumber(newP) or 1) * 100) / 100, 0.5, 2.0)
						if shared.audioEngine and shared.audioEngine.setSpeedPitch then
							shared.audioEngine.setSpeedPitch(selClip.speed, selClip.pitch, true)
						end
						refreshAll()
					end
					local curS = tonumber(selClip.speed) or 1.0
					local curP = tonumber(selClip.pitch) or 1.0
					modalHost:openMenu('song speed & pitch', `current: {string.format('%.2fx', curS)} speed, {string.format('%.2f', curP)} pitch`, {
						{label = '2x + 30% fix (0.50x speed, 1.54 pitch)', onClick = function() applySP(0.50, 1.54) end},
						{label = '2x speed only (0.50x speed, 1.00 pitch)', onClick = function() applySP(0.50, 1.00) end},
						{label = 'normal (1.00x speed, 1.00 pitch)', onClick = function() applySP(1.00, 1.00) end},
						{label = 'speed +0.05', onClick = function() applySP(curS + 0.05, curP) end},
						{label = 'speed -0.05', onClick = function() applySP(curS - 0.05, curP) end},
						{label = 'pitch +0.05', onClick = function() applySP(curS, curP + 0.05) end},
						{label = 'pitch -0.05', onClick = function() applySP(curS, curP - 0.05) end},
					})
				end)
			end
			if selClip.kind == 'intensity' or selClip.kind == 'color' or selClip.kind == 'iris' or selClip.kind == 'gobo' or selClip.kind == 'texture' or selClip.kind == 'hoist' or selClip.kind == 'attr' then
				makeInspBtn(1004, 120, 'pick group', common.color.yellow, function()
					modalHost:openMenu('clip target group', 'choose group for this clip', {
						{label = 'pick group slot on canvas', onClick = function()
							modalHost:closeAll()
							startSlotPicker('clip group', type(selClip.group) == 'string' and selClip.group or nil, function(pickedPath)
								if pickedPath then selClip.group = pickedPath end
								openSelf(true)
							end)
						end},
						{label = `use current selection ({#shared.selections})`, onClick = function()
							if #shared.selections > 0 then selClip.group = common.deepCopy(shared.selections) end
							refreshInspector()
						end},
					})
				end)
			end
			local delBtn = makeInspBtn(0, 122, 'delete clip', common.color.red, function()
				if selTr and selIdx then table.remove(selTr.clips, selIdx) end
				selectedTrackId = nil; selectedClipId = nil
				refreshAll()
			end)
			delBtn.AnchorPoint = Vector2.new(1, 0)
			delBtn.Position = UDim2.new(1, -10, 0, 6)
		else
			inspLbl.Text = lt('click clip to edit, drag across time or between tracks, drag right edge to resize, right-click to remove')
		end
	end

	local function rebuildTimeline()
		activeTrackIdx = math.clamp(activeTrackIdx, 1, #draft.tracks)
		if timecodeEngine and timecodeEngine.updateTimelineData then
			timecodeEngine.updateTimelineData(previewKey, draft)
		end

		local oldScroll = laneScroll.CanvasPosition
		laneScroll:ClearAllChildren()
		headerScroll:ClearAllChildren()
		table.clear(laneFrames)

		local contentW = math.max(lanesW, math.ceil(draft.duration * pxPerSec) + 120)
		local totalLanesH = #draft.tracks * laneH
		laneScroll.CanvasSize = UDim2.fromOffset(contentW, totalLanesH + 34)
		headerScroll.CanvasSize = UDim2.fromOffset(headerW, totalLanesH)
		laneScroll.CanvasPosition = oldScroll
		timeLbl.Text = string.format('%.2fs / %.0fs', playheadT, draft.duration)

		local rulerBar = Instance.new('Frame')
		rulerBar.Size = UDim2.fromOffset(contentW, 34)
		rulerBar.BackgroundColor3 = common.color.tile
		rulerBar.BorderSizePixel = 0
		rulerBar.Active = true
		rulerBar.ZIndex = 7
		rulerBar.Parent = laneScroll

		local tickStep = pxPerSec >= 80 and 0.5 or (pxPerSec >= 42 and 1 or 2)
		for s = 0, draft.duration, tickStep do
			local tx = math.floor(s * pxPerSec)
			local tick = Instance.new('Frame')
			tick.Position = UDim2.fromOffset(tx, 20)
			tick.Size = UDim2.fromOffset(2, 14)
			tick.BackgroundColor3 = common.color.textDim
			tick.BorderSizePixel = 0
			tick.ZIndex = 8
			tick.Parent = rulerBar

			local gl = Instance.new('Frame')
			gl.Position = UDim2.fromOffset(tx, 34)
			gl.Size = UDim2.fromOffset(1, totalLanesH)
			gl.BackgroundColor3 = (s % 4 == 0) and Color3.fromRGB(48, 48, 54) or Color3.fromRGB(30, 30, 34)
			gl.BorderSizePixel = 0
			gl.ZIndex = 5
			gl.Parent = laneScroll

			local tl = Instance.new('TextLabel')
			tl.Position = UDim2.fromOffset(tx + 4, 2)
			tl.Size = UDim2.fromOffset(72, 26)
			tl.BackgroundTransparency = 1
			tl.FontFace = common.font.bold
			tl.Text = string.format('%d:%04.1f', math.floor(s / 60), s % 60)
			tl.TextColor3 = common.color.white
			tl.TextSize = 18
			tl.TextXAlignment = Enum.TextXAlignment.Left
			tl.ZIndex = 8
			tl.Parent = rulerBar
		end

		playheadLine = Instance.new('Frame')
		playheadLine.Position = UDim2.fromOffset(math.floor(playheadT * pxPerSec), 0)
		playheadLine.Size = UDim2.fromOffset(2, totalLanesH + 34)
		playheadLine.BackgroundColor3 = common.color.yellow
		playheadLine.BorderSizePixel = 0
		playheadLine.ZIndex = 12
		playheadLine.Parent = laneScroll

		local playheadCap = Instance.new('Frame')
		playheadCap.AnchorPoint = Vector2.new(0.5, 0)
		playheadCap.Position = UDim2.fromOffset(1, 0)
		playheadCap.Size = UDim2.fromOffset(14, 14)
		playheadCap.BackgroundColor3 = common.color.yellow
		playheadCap.BorderSizePixel = 0
		playheadCap.ZIndex = 13
		playheadCap.Parent = playheadLine
		makeCorner(playheadCap, 4)

		local function scrubToX(canvasX)
			local localX = (canvasX - rulerBar.AbsolutePosition.X) / getUiScale()
			local t = math.clamp(localX / pxPerSec, 0, draft.duration)
			playheadT = t
			if playheadLine then
				playheadLine.Position = UDim2.fromOffset(math.floor(t * pxPerSec), 0)
			end
			timeLbl.Text = string.format('%.2fs / %.0fs', playheadT, draft.duration)
			if timecodeEngine then
				local wasPlaying = timecodeEngine.isPlaying(previewKey)
				timecodeEngine.seek(previewKey, draft, t, wasPlaying, false)
			end
		end

		rulerBar.InputBegan:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
				scrubToX(inp.Position.X)
				local stopDrag = common.startDragTracking(rulerBar, function(cx) scrubToX(cx) end)
				local endConn
				local function cleanupDrag()
					if endConn then endConn:Disconnect(); endConn = nil end
					if stopDrag then stopDrag(); stopDrag = nil end
				end
				table.insert(dragConns, cleanupDrag)
				endConn = userInput.InputEnded:Connect(function(ei)
					if ei.UserInputType == Enum.UserInputType.MouseButton1 or ei.UserInputType == Enum.UserInputType.Touch then
						cleanupDrag()
					end
				end)
			end
		end)

		for ti, tr in draft.tracks do
			local yOff = (ti - 1) * laneH

			local th = Instance.new('TextButton')
			th.Position = UDim2.fromOffset(0, yOff)
			th.Size = UDim2.fromOffset(headerW, laneH - 2)
			th.BackgroundColor3 = (ti == activeTrackIdx) and common.color.cardSetBot or common.color.cardBot
			th.AutoButtonColor = false
			th.Text = ''
			th.ZIndex = 6
			th.Parent = headerScroll
			th.MouseButton1Click:Connect(function()
				activeTrackIdx = ti
				rebuildTimeline()
				palTitle.Text = `{lt('palette')} - {lt('click or drag onto')} {lt(draft.tracks[activeTrackIdx].name)}`
			end)

			local tName = Instance.new('TextLabel')
			tName.Position = UDim2.fromOffset(12, 8)
			tName.Size = UDim2.fromOffset(headerW - 84, 30)
			tName.BackgroundTransparency = 1
			tName.FontFace = common.font.bold
			tName.Text = lt(tr.name or `track {ti}`)
			tName.TextColor3 = common.color.white
			tName.TextSize = 20
			tName.TextXAlignment = Enum.TextXAlignment.Left
			tName.TextTruncate = Enum.TextTruncate.AtEnd
			tName.ZIndex = 7
			tName.Parent = th

			local muteBtn = Instance.new('TextButton')
			muteBtn.Position = UDim2.fromOffset(headerW - 68, 16)
			muteBtn.Size = UDim2.fromOffset(30, 30)
			muteBtn.BackgroundColor3 = tr.muted and common.color.red or common.color.black
			muteBtn.AutoButtonColor = false
			muteBtn.FontFace = common.font.bold
			muteBtn.Text = 'M'
			muteBtn.TextColor3 = common.color.white
			muteBtn.TextSize = 15
			muteBtn.ZIndex = 7
			muteBtn.Parent = th
			makeCorner(muteBtn, 6)
			muteBtn.MouseButton1Click:Connect(function()
				tr.muted = not tr.muted
				rebuildTimeline()
			end)

			if #draft.tracks > 1 then
				local delTr = Instance.new('TextButton')
				delTr.Position = UDim2.fromOffset(headerW - 34, 16)
				delTr.Size = UDim2.fromOffset(26, 30)
				delTr.BackgroundColor3 = common.color.black
				delTr.AutoButtonColor = false
				delTr.FontFace = common.font.bold
				delTr.Text = '×'
				delTr.TextColor3 = common.color.red
				delTr.TextSize = 18
				delTr.ZIndex = 7
				delTr.Parent = th
				makeCorner(delTr, 6)
				delTr.MouseButton1Click:Connect(function()
					table.remove(draft.tracks, ti)
					activeTrackIdx = math.clamp(activeTrackIdx, 1, #draft.tracks)
					rebuildTimeline()
				end)
			end

			local lane = Instance.new('Frame')
			lane.Position = UDim2.fromOffset(0, 34 + yOff)
			lane.Size = UDim2.fromOffset(contentW, laneH - 2)
			lane.BackgroundColor3 = (ti % 2 == 1) and Color3.fromRGB(20, 20, 23) or Color3.fromRGB(25, 25, 29)
			lane.BorderSizePixel = 0
			lane.ZIndex = 4
			lane.Parent = laneScroll
			laneFrames[ti] = lane

			for _, cl in (tr.clips or {}) do
				local cStart = tonumber(cl.startTime) or 0
				local cDur = math.max(0.25, tonumber(cl.duration) or 2)
				local col = clipColors[cl.kind] or common.color.white
				local isSel = (selectedTrackId == tr.id and selectedClipId == cl.id)

				local cb = Instance.new('TextButton')
				cb.Position = UDim2.fromOffset(math.floor(cStart * pxPerSec), 6)
				cb.Size = UDim2.fromOffset(math.max(28, math.floor(cDur * pxPerSec)), laneH - 14)
				cb.BackgroundColor3 = col
				cb.BackgroundTransparency = tr.muted and 0.65 or 0.04
				cb.AutoButtonColor = false
				cb.Text = ''
				cb.ClipsDescendants = true
				cb.ZIndex = 8
				cb.Parent = lane
				makeCorner(cb, 8)
				if isSel then makeStroke(cb, common.color.white, 2.5) end

				local cLbl = Instance.new('TextLabel')
				cLbl.Position = UDim2.fromOffset(8, 2)
				cLbl.Size = UDim2.new(1, -22, 1, -4)
				cLbl.BackgroundTransparency = 1
				cLbl.FontFace = common.font.bold
				cLbl.Text = `{cl.label or cl.kind} ({string.format('%.1fs', cDur)})`
				cLbl.TextColor3 = common.color.white
				cLbl.TextSize = 19
				cLbl.TextXAlignment = Enum.TextXAlignment.Left
				cLbl.TextTruncate = Enum.TextTruncate.AtEnd
				cLbl.ZIndex = 9
				cLbl.Parent = cb
				local cStroke = Instance.new('UIStroke')
				cStroke.Color = Color3.fromRGB(0, 0, 0)
				cStroke.Thickness = 1.6
				cStroke.Transparency = 0.25
				cStroke.Parent = cLbl

				local resizeHandle = Instance.new('Frame')
				resizeHandle.AnchorPoint = Vector2.new(1, 0)
				resizeHandle.Position = UDim2.fromScale(1, 0)
				resizeHandle.Size = UDim2.fromOffset(12, laneH - 14)
				resizeHandle.BackgroundColor3 = common.color.black
				resizeHandle.BackgroundTransparency = 0.65
				resizeHandle.Active = true
				resizeHandle.ZIndex = 10
				resizeHandle.Parent = cb

				resizeHandle.InputBegan:Connect(function(inp)
					if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
						selectedTrackId = tr.id; selectedClipId = cl.id
						local origX, origDur = inp.Position.X, cDur
						local stopDrag = common.startDragTracking(resizeHandle, function(cx)
							local nextDur = snapTime(math.max(0.25, origDur + ((cx - origX) / getUiScale()) / pxPerSec))
							cl.duration = nextDur
							cb.Size = UDim2.fromOffset(math.max(28, math.floor(nextDur * pxPerSec)), laneH - 14)
							cLbl.Text = `{cl.label or cl.kind} ({string.format('%.1fs', nextDur)})`
						end)
						local endConn
						local function cleanupDrag()
							if endConn then endConn:Disconnect(); endConn = nil end
							if stopDrag then stopDrag(); stopDrag = nil end
						end
						table.insert(dragConns, cleanupDrag)
						endConn = userInput.InputEnded:Connect(function(ei)
							if ei.UserInputType == Enum.UserInputType.MouseButton1 or ei.UserInputType == Enum.UserInputType.Touch then
								cleanupDrag()
								refreshAll()
							end
						end)
					end
				end)

				cb.InputBegan:Connect(function(inp)
					if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then

						if inp.Position.X >= resizeHandle.AbsolutePosition.X then return end
						selectedTrackId = tr.id; selectedClipId = cl.id
						local origX, origY, origStart = inp.Position.X, inp.Position.Y, cStart
						local moved = false
						local lastY = origY
						local stopDrag = common.startDragTracking(cb, function(cx, cy)
							lastY = cy
							if math.abs(cx - origX) > 4 or math.abs(cy - origY) > 6 then moved = true end
							if moved then
								local nextStart = snapTime(math.clamp(origStart + ((cx - origX) / getUiScale()) / pxPerSec, 0, math.max(0, draft.duration - 0.25)))
								cl.startTime = nextStart
								cb.Position = UDim2.fromOffset(math.floor(nextStart * pxPerSec), 6)
							end
						end)
						local endConn
						local function cleanupDrag()
							if endConn then endConn:Disconnect(); endConn = nil end
							if stopDrag then stopDrag(); stopDrag = nil end
						end
						table.insert(dragConns, cleanupDrag)
						endConn = userInput.InputEnded:Connect(function(ei)
							if ei.UserInputType == Enum.UserInputType.MouseButton1 or ei.UserInputType == Enum.UserInputType.Touch then
								cleanupDrag()
								if moved then

									for targetIdx, lf in laneFrames do
										local ap, as = lf.AbsolutePosition, lf.AbsoluteSize
										if lastY >= ap.Y and lastY <= ap.Y + as.Y and targetIdx ~= ti then
											local ci = table.find(tr.clips, cl)
											if ci then table.remove(tr.clips, ci) end
											draft.tracks[targetIdx].clips = draft.tracks[targetIdx].clips or {}
											table.insert(draft.tracks[targetIdx].clips, cl)
											selectedTrackId = draft.tracks[targetIdx].id
											break
										end
									end
								end
								refreshAll()
							end
						end)
					end
				end)

				cb.MouseButton2Click:Connect(function()
					local ci = table.find(tr.clips, cl)
					if ci then table.remove(tr.clips, ci) end
					if selectedClipId == cl.id then selectedTrackId = nil; selectedClipId = nil end
					refreshAll()
				end)
			end
		end
	end

	refreshPalette = function()
		palTitle.Text = `{lt('palette')} - {lt('click or drag onto')} {lt(draft.tracks[math.clamp(activeTrackIdx, 1, #draft.tracks)].name)}`
		palCatsFrame:ClearAllChildren()
		palScroll:ClearAllChildren()

		local palGrid = Instance.new('UIGridLayout')
		palGrid.CellSize = UDim2.fromOffset(220, 56)
		palGrid.CellPadding = UDim2.fromOffset(10, 10)
		palGrid.SortOrder = Enum.SortOrder.LayoutOrder
		palGrid.Parent = palScroll

		local catsLayout = Instance.new('UIListLayout')
		catsLayout.FillDirection = Enum.FillDirection.Horizontal
		catsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
		catsLayout.VerticalAlignment = Enum.VerticalAlignment.Center
		catsLayout.SortOrder = Enum.SortOrder.LayoutOrder
		catsLayout.Padding = UDim.new(0, 5)
		catsLayout.Parent = palCatsFrame

		local cats = {'all', 'effect', 'position', 'color', 'step', 'intensity', 'iris', 'gobo', 'gif', 'texture', 'song', 'blackout'}
		for ci, cat in cats do
			local cb = Instance.new('TextButton')
			cb.LayoutOrder = ci
			cb.AutomaticSize = Enum.AutomaticSize.X
			cb.Size = UDim2.fromOffset(0, 30)
			cb.BackgroundColor3 = (filterKind == cat) and common.color.white or common.color.tile
			cb.AutoButtonColor = false
			cb.FontFace = common.font.bold
			cb.Text = lt(cat)
			cb.TextColor3 = (filterKind == cat) and common.color.black or Color3.fromRGB(224, 228, 236)
			cb.TextSize = 14
			cb.ZIndex = 6
			cb.Parent = palCatsFrame
			makeCorner(cb, 8)
			local cbPad = Instance.new('UIPadding')
			cbPad.PaddingLeft = UDim.new(0, 10)
			cbPad.PaddingRight = UDim.new(0, 10)
			cbPad.Parent = cb
			cb.MouseButton1Click:Connect(function()
				filterKind = cat
				refreshPalette()
			end)
		end

		local allItems = collectShowfileClips()
		local order = 0
		for _, item in allItems do
			if filterKind == 'all' or filterKind == item.kind then
				order += 1
				local col = clipColors[item.kind] or common.color.white
				local chip = Instance.new('TextButton')
				chip.LayoutOrder = order
				chip.BackgroundColor3 = common.color.tile
				chip.AutoButtonColor = false
				chip.Text = ''
				chip.ZIndex = 7
				chip.Parent = palScroll
				makeCorner(chip, 10)
				makeStroke(chip, col, 2)

				local dot = Instance.new('Frame')
				dot.Position = UDim2.fromOffset(10, 10)
				dot.Size = UDim2.fromOffset(10, 36)
				dot.BackgroundColor3 = col
				dot.BorderSizePixel = 0
				dot.ZIndex = 8
				dot.Parent = chip
				makeCorner(dot, 4)

				local cTitle = Instance.new('TextLabel')
				cTitle.Position = UDim2.fromOffset(28, 4)
				cTitle.Size = UDim2.fromOffset(182, 26)
				cTitle.BackgroundTransparency = 1
				cTitle.FontFace = common.font.bold
				cTitle.Text = item.label
				cTitle.TextColor3 = common.color.white
				cTitle.TextSize = 20
				cTitle.TextXAlignment = Enum.TextXAlignment.Left
				cTitle.TextTruncate = Enum.TextTruncate.AtEnd
				cTitle.ZIndex = 8
				cTitle.Parent = chip

				local cSub = Instance.new('TextLabel')
				cSub.Position = UDim2.fromOffset(28, 30)
				cSub.Size = UDim2.fromOffset(182, 22)
				cSub.BackgroundTransparency = 1
				cSub.FontFace = common.font.bold
				cSub.Text = `{lt(item.kind)} · {lt(item.meta or '')}`
				cSub.TextColor3 = Color3.fromRGB(215, 220, 232)
				cSub.TextSize = 16
				cSub.TextXAlignment = Enum.TextXAlignment.Left
				cSub.TextTruncate = Enum.TextTruncate.AtEnd
				cSub.ZIndex = 8
				cSub.Parent = chip

				chip.InputBegan:Connect(function(inp)
					if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
						local startX, startY = inp.Position.X, inp.Position.Y
						local dragged = false
						local ghost = nil
						local lastX, lastY = startX, startY
						local stopDrag = common.startDragTracking(chip, function(cx, cy)
							lastX, lastY = cx, cy
							if not dragged and (math.abs(cx - startX) > 10 or math.abs(cy - startY) > 10) then
								dragged = true
								ghost = Instance.new('Frame')
								ghost.Size = UDim2.fromOffset(math.max(40, math.floor(4 * pxPerSec)), laneH - 14)
								ghost.BackgroundColor3 = col
								ghost.BackgroundTransparency = 0.35
								ghost.BorderSizePixel = 0
								ghost.ZIndex = 40
								ghost.Parent = modal.holder
								makeCorner(ghost, 8)
							end
							if ghost then
								local sc = getUiScale()
								local relPos = (Vector2.new(cx, cy) - modal.holder.AbsolutePosition) / sc
								ghost.Position = UDim2.fromOffset(relPos.X - 20, relPos.Y - 24)
							end
						end)
						local endConn
						local function cleanupDrag()
							if endConn then endConn:Disconnect(); endConn = nil end
							if stopDrag then stopDrag(); stopDrag = nil end
							if ghost then ghost:Destroy(); ghost = nil end
						end
						table.insert(dragConns, cleanupDrag)
						endConn = userInput.InputEnded:Connect(function(ei)
							if ei.UserInputType == Enum.UserInputType.MouseButton1 or ei.UserInputType == Enum.UserInputType.Touch then
								cleanupDrag()
								if dragged then
									local droppedTrack = nil
									for lIdx, lf in laneFrames do
										local ap, as = lf.AbsolutePosition, lf.AbsoluteSize
										if lastX >= ap.X and lastX <= ap.X + as.X and lastY >= ap.Y and lastY <= ap.Y + as.Y then
											droppedTrack = lIdx
											break
										end
									end
									if droppedTrack then
										local dropT = ((lastX - laneFrames[droppedTrack].AbsolutePosition.X) / getUiScale()) / pxPerSec
										addClipToTrack(droppedTrack, item, dropT)
									end
								else
									addClipToTrack(activeTrackIdx, item, playheadT)
								end
							end
						end)
					end
				end)
			end
		end
	end

	refreshAll = function()
		rebuildTimeline()
		refreshInspector()
	end

	playBtn.MouseButton1Click:Connect(function()
		if not timecodeEngine then return end
		local st = timecodeEngine.getState(previewKey)
		if st.playing then
			playheadT = st.elapsed
			timecodeEngine.pause(previewKey, false)
		else
			timecodeEngine.start(previewKey, draft, playheadT, false)
		end
		local nextSt = timecodeEngine.getState(previewKey)
		playBtn.Text = lt(nextSt.playing and 'pause' or 'play')
		playBtn.TextColor3 = nextSt.playing and common.color.green or common.color.white
	end)
	stopBtn.MouseButton1Click:Connect(function()
		playheadT = 0
		if timecodeEngine then timecodeEngine.stop(previewKey, false) end
		playBtn.Text = lt('play')
		playBtn.TextColor3 = common.color.white
		if playheadLine then playheadLine.Position = UDim2.fromOffset(0, 0) end
		timeLbl.Text = string.format('%.2fs / %.0fs', playheadT, draft.duration)
	end)
	loopBtn.MouseButton1Click:Connect(function()
		draft.loop = not draft.loop
		loopBtn.Text = lt(draft.loop and 'loop: on' or 'loop: off')
		loopBtn.TextColor3 = draft.loop and common.color.yellow or common.color.textDim
		if timecodeEngine then timecodeEngine.updateTimelineData(previewKey, draft) end
	end)
	bpmSyncBtn.MouseButton1Click:Connect(function()
		draft.bpmLink = not draft.bpmLink
		if draft.bpmLink and not draft.baseBpm then
			draft.baseBpm = (shared.getEffectiveBpm and shared.getEffectiveBpm()) or 120
		end
		bpmSyncBtn.Text = lt(draft.bpmLink and 'bpm: sync' or 'bpm: fixed')
		bpmSyncBtn.TextColor3 = draft.bpmLink and common.color.yellow or common.color.textDim
		if timecodeEngine then timecodeEngine.updateTimelineData(previewKey, draft) end
	end)
	durMin.MouseButton1Click:Connect(function()
		draft.duration = math.max(4, draft.duration - 4)
		playheadT = math.min(playheadT, draft.duration)
		refreshAll()
	end)
	durPlus.MouseButton1Click:Connect(function()
		draft.duration = math.min(300, draft.duration + 4)
		refreshAll()
	end)
	zoomOut.MouseButton1Click:Connect(function()
		pxPerSec = math.max(24, math.floor(pxPerSec * 0.75))
		rebuildTimeline()
	end)
	zoomIn.MouseButton1Click:Connect(function()
		pxPerSec = math.min(180, math.floor(pxPerSec * 1.35))
		rebuildTimeline()
	end)
	addTrackBtn.MouseButton1Click:Connect(function()
		table.insert(draft.tracks, {
			id = 'tr_' .. common.guid():sub(1, 6),
			name = `track {#draft.tracks + 1}`,
			muted = false,
			clips = {},
		})
		activeTrackIdx = #draft.tracks
		refreshAll()
		palTitle.Text = `{lt('palette')} - {lt('click or drag onto')} {lt(draft.tracks[activeTrackIdx].name)}`
	end)

	previewConn = runService.RenderStepped:Connect(function()
		if not tlFrame.Parent then return end
		if timecodeEngine then
			local st = timecodeEngine.getState(previewKey)
			if st.playing then
				playheadT = st.elapsed
				if playheadLine then
					playheadLine.Position = UDim2.fromOffset(math.floor(playheadT * pxPerSec), 0)
				end
				timeLbl.Text = string.format('%.2fs / %.0fs', playheadT, draft.duration)
			elseif playBtn.Text == lt('pause') then
				playBtn.Text = lt('play')
				playBtn.TextColor3 = common.color.white
			end
		end
	end)

	modal.cleanup = function()
		if previewConn then previewConn:Disconnect(); previewConn = nil end
		clearDragConns()
		if timecodeEngine then timecodeEngine.stop(previewKey, false) end
	end

	refreshAll()
	refreshPalette()
	end

	openSelf(false)
end

function editors.openGifSlotPicker(modalHost, existingSlot, startSlotPicker, onSave)
	local selectedGroup = existingSlot and existingSlot.group or nil

	local function openCustomGifForm(onCreated)
		local draft = {
			name = '',
			imageId = '',
			fps = 15,
			fpr = 4,
			rows = nil,
			frames = 16,
			sheetW = nil,
			sheetH = nil,
			category = 'custom',
		}
		local function openForm(noAnim)
			local modal = modalHost:openCustom({
				title = 'create custom gif',
				dimTitle = true,
				width = 968,
				height = 720,
				noAnim = noAnim == true,
				helpKey = 'gifs',
				actions = {
					{kind = 'close'},
					{
						kind = 'accept',
						onClick = function()
							local cleanName = tostring(draft.name or ''):gsub('^%s+', ''):gsub('%s+$', '')
							local rawId = tostring(draft.imageId or ''):gsub('%s+', '')
							local digits = rawId:match('(%d+)')
							if #cleanName == 0 or not digits then
								modalHost:openAlert("required values can't be empty", 'enter both a name and valid image id (*)')
								return
							end
							local texUrl = 'rbxassetid://' .. digits
							local def = {
								name = cleanName,
								category = tostring(draft.category or 'custom'),
								cat = tostring(draft.category or 'custom'),
								sheets = {
									{
										image = texUrl,
										id = texUrl,
										fps = math.max(1, tonumber(draft.fps) or 15),
										fpr = math.max(1, tonumber(draft.fpr) or 4),
										rows = tonumber(draft.rows),
										frames = math.max(1, tonumber(draft.frames) or 16),
										sheetW = tonumber(draft.sheetW),
										sheetH = tonumber(draft.sheetH),
									},
								},
							}
							shared.commitShowfileOp({op = 'setCustomGif', name = cleanName, def = def})
							modalHost:closeTop()
							onCreated(def)
						end,
					},
				},
			})

			local function reopenForm()
				modalHost:closeTop(true)
				openForm(true)
			end

			local cards = {
				{
					title = 'name',
					required = true,
					val = (#draft.name > 0) and draft.name or nil,
					onClick = function()
						modalHost:openTextInput({
							title = 'custom gif name',
							subtitle = 'enter a name for this gif spritesheet',
							initial = draft.name,
							onAccept = function(txt) draft.name = txt; reopenForm() end,
						})
					end,
					onClear = function() draft.name = ''; reopenForm() end,
				},
				{
					title = 'image id',
					required = true,
					val = (#draft.imageId > 0) and draft.imageId or nil,
					onClick = function()
						modalHost:openTextInput({
							title = 'spritesheet image id',
							subtitle = 'enter roblox decal / image asset id',
							initial = draft.imageId,
							onAccept = function(txt) draft.imageId = txt; reopenForm() end,
						})
					end,
					onClear = function() draft.imageId = ''; reopenForm() end,
				},
				{
					title = 'fps',
					val = draft.fps,
					onClick = function()
						modalHost:openTextInput({
							title = 'frames per second (fps)',
							subtitle = 'playback speed (default 15)',
							initial = tostring(draft.fps),
							onAccept = function(txt)
								local n = tonumber(txt)
								if n and n >= 1 then draft.fps = n end
								reopenForm()
							end,
						})
					end,
				},
				{
					title = 'fpr (cols)',
					val = draft.fpr,
					onClick = function()
						modalHost:openTextInput({
							title = 'frames per row (fpr)',
							subtitle = 'columns in spritesheet (default 4)',
							initial = tostring(draft.fpr),
							onAccept = function(txt)
								local n = tonumber(txt)
								if n and n >= 1 then draft.fpr = math.floor(n) end
								reopenForm()
							end,
						})
					end,
				},
				{
					title = 'frames',
					val = draft.frames,
					onClick = function()
						modalHost:openTextInput({
							title = 'total frame count',
							subtitle = 'number of frames in spritesheet (default 16)',
							initial = tostring(draft.frames),
							onAccept = function(txt)
								local n = tonumber(txt)
								if n and n >= 1 then draft.frames = math.floor(n) end
								reopenForm()
							end,
						})
					end,
				},
				{
					title = 'rows (pixel cut)',
					val = draft.rows or 'auto',
					onClick = function()
						modalHost:openTextInput({
							title = 'spritesheet rows',
							subtitle = 'leave empty for auto (ceil(frames/fpr))',
							initial = draft.rows and tostring(draft.rows) or '',
							onAccept = function(txt)
								local n = tonumber(txt)
								draft.rows = (n and n >= 1) and math.floor(n) or nil
								reopenForm()
							end,
						})
					end,
					onClear = function() draft.rows = nil; reopenForm() end,
				},
				{
					title = 'image width (px)',
					val = draft.sheetW or 'auto',
					onClick = function()
						modalHost:openTextInput({
							title = 'spritesheet image width (px)',
							subtitle = 'exact pixel width for cutting (e.g. 1024) or blank for auto',
							initial = draft.sheetW and tostring(draft.sheetW) or '',
							onAccept = function(txt)
								local n = tonumber(txt)
								draft.sheetW = (n and n > 0) and math.floor(n) or nil
								reopenForm()
							end,
						})
					end,
					onClear = function() draft.sheetW = nil; reopenForm() end,
				},
				{
					title = 'image height (px)',
					val = draft.sheetH or 'auto',
					onClick = function()
						modalHost:openTextInput({
							title = 'spritesheet image height (px)',
							subtitle = 'exact pixel height for cutting (e.g. 1024) or blank for auto',
							initial = draft.sheetH and tostring(draft.sheetH) or '',
							onAccept = function(txt)
								local n = tonumber(txt)
								draft.sheetH = (n and n > 0) and math.floor(n) or nil
								reopenForm()
							end,
						})
					end,
					onClear = function() draft.sheetH = nil; reopenForm() end,
				},
				{
					title = 'category',
					val = draft.category,
					onClick = function()
						modalHost:openTextInput({
							title = 'category',
							subtitle = 'optional category label',
							initial = draft.category,
							onAccept = function(txt)
								local c = txt:gsub('^%s+', ''):gsub('%s+$', '')
								if #c > 0 then draft.category = c end
								reopenForm()
							end,
						})
					end,
				},
			}

			local scroll = Instance.new('ScrollingFrame')
			scroll.Size = UDim2.fromScale(1, 1)
			scroll.BackgroundTransparency = 1
			scroll.BorderSizePixel = 0
			scroll.ScrollBarThickness = 6
			scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
			scroll.CanvasSize = UDim2.fromOffset(0, 0)
			scroll.ZIndex = 4
			scroll.Parent = modal.body

			local colW, colGap, rowH, rowGap = 442, 16, 114, 12
			for idx, c in cards do
				local col = (idx - 1) % 2
				local row = math.floor((idx - 1) / 2)
				local card = makeParamCard(scroll, c.title, c.val, c.val ~= nil, c.required, c.onClick, c.onClear)
				card.Position = UDim2.fromOffset(col * (colW + colGap), row * (rowH + rowGap))
				card.Size = UDim2.fromOffset(colW, rowH)
			end
		end
		openForm(false)
	end

	local items = {}
	for _, g in (shared.addonsCatalog and shared.addonsCatalog.gifs or {}) do
		table.insert(items, {label = g.name, value = {def = g, isCustom = false}})
	end
	for _, cg in (shared.showfile and shared.showfile.customGifs or {}) do
		if type(cg) == 'table' and cg.name then
			table.insert(items, {label = cg.name, value = {def = cg, isCustom = true}})
		end
	end
	table.insert(items, {label = '+', value = '__add_custom__'})

	modalHost:openGridPicker({
		title = existingSlot and `edit gif: '{existingSlot.name}'` or 'new gif',
		subtitle = 'choose a gif',
		items = items,
		cols = 4,
		fillRows = 4,
		helpKey = 'gifs',
		onSelect = function(picked)
			if picked == '__add_custom__' then
				openCustomGifForm(function(def)
					onSave(def.name, {
						name = def.name,
						gifName = def.name,
						gifDef = def,
						group = selectedGroup,
					})
				end)
			elseif type(picked) == 'table' and picked.def then
				local g = picked.def
				onSave(g.name, {
					name = g.name,
					gifName = g.name,
					gifDef = picked.isCustom and common.deepCopy(g) or nil,
					group = selectedGroup,
				})
			end
		end,
	})
end

function editors.openTextureSlotPicker(modalHost, existingSlot, onSave)
	local function openCustomBeamForm(onCreated)
		local draft = {
			name = '',
			tex = '',
			mode = 'Wrap',
			spd = 1,
			bright = 5,
			transparency = 0,
			width = 1,
			le = 1,
			li = 0,
			faceCamera = true,
		}
		local function openForm(noAnim)
			local modal = modalHost:openCustom({
				title = 'create custom beam',
				dimTitle = true,
				width = 968,
				height = 760,
				noAnim = noAnim == true,
				helpKey = 'textures',
				actions = {
					{kind = 'close'},
					{
						kind = 'accept',
						onClick = function()
							local cleanName = tostring(draft.name or ''):gsub('^%s+', ''):gsub('%s+$', '')
							local rawTex = tostring(draft.tex or ''):gsub('%s+', '')
							local digits = rawTex:match('(%d+)')
							if #cleanName == 0 or not digits then
								modalHost:openAlert("required values can't be empty", 'enter both a name and texture image id (*)')
								return
							end
							local texDef = {
								name = cleanName,
								tex = 'rbxassetid://' .. digits,
								mode = draft.mode or 'Wrap',
								spd = tonumber(draft.spd) or 1,
								bright = tonumber(draft.bright) or 5,
								transparency = math.clamp(tonumber(draft.transparency) or 0, 0, 1),
								width = math.max(0.05, tonumber(draft.width) or 1),
								le = math.clamp(tonumber(draft.le) or 1, 0, 1),
								li = math.clamp(tonumber(draft.li) or 0, 0, 1),
								faceCamera = draft.faceCamera == true,
							}
							shared.commitShowfileOp({op = 'setCustomTexture', name = cleanName, def = texDef})
							modalHost:closeTop()
							onCreated(texDef)
						end,
					},
				},
			})

			local function reopenForm()
				modalHost:closeTop(true)
				openForm(true)
			end
			local function editNumField(fieldKey, label, sub)
				modalHost:openTextInput({
					title = label,
					subtitle = sub or 'input a number',
					initial = tostring(draft[fieldKey]),
					onAccept = function(txt)
						local n = tonumber(txt)
						if n then draft[fieldKey] = n end
						reopenForm()
					end,
				})
			end

			local cards = {
				{
					title = 'name',
					required = true,
					val = (#draft.name > 0) and draft.name or nil,
					onClick = function()
						modalHost:openTextInput({
							title = 'beam name',
							subtitle = 'enter name for this beam preset',
							initial = draft.name,
							onAccept = function(txt) draft.name = txt; reopenForm() end,
						})
					end,
					onClear = function() draft.name = ''; reopenForm() end,
				},
				{
					title = 'texture id',
					required = true,
					val = (#draft.tex > 0) and draft.tex or nil,
					onClick = function()
						modalHost:openTextInput({
							title = 'texture image id',
							subtitle = 'enter roblox image asset id',
							initial = draft.tex,
							onAccept = function(txt) draft.tex = txt; reopenForm() end,
						})
					end,
					onClear = function() draft.tex = ''; reopenForm() end,
				},
				{
					title = 'texture mode',
					val = draft.mode,
					onClick = function()
						modalHost:openGridPicker({
							title = 'texture mode',
							items = {'Wrap', 'Stretch', 'Static'},
							selected = draft.mode,
							cols = 3,
							fillRows = 1,
							confirm = true,
							onSelect = function(v) draft.mode = v; reopenForm() end,
						})
					end,
				},
				{
					title = 'texture speed',
					val = draft.spd,
					onClick = function() editNumField('spd', 'texture speed', 'scroll speed along beam') end,
				},
				{
					title = 'brightness',
					val = draft.bright,
					onClick = function() editNumField('bright', 'brightness', 'beam brightness multiplier') end,
				},
				{
					title = 'transparency',
					val = draft.transparency,
					onClick = function() editNumField('transparency', 'transparency (0 - 1)', '0 = solid, 1 = invisible') end,
				},
				{
					title = 'width',
					val = draft.width,
					onClick = function() editNumField('width', 'beam width', 'width0 & width1 in studs') end,
				},
				{
					title = 'light emission',
					val = draft.le,
					onClick = function() editNumField('le', 'light emission (0 - 1)', 'glow intensity (0 - 1)') end,
				},
				{
					title = 'light influence',
					val = draft.li,
					onClick = function() editNumField('li', 'light influence (0 - 1)', 'world light influence (0 - 1)') end,
				},
				{
					title = 'face camera',
					val = draft.faceCamera and 'yes' or 'no',
					onClick = function() draft.faceCamera = not draft.faceCamera; reopenForm() end,
				},
			}

			local scroll = Instance.new('ScrollingFrame')
			scroll.Size = UDim2.fromScale(1, 1)
			scroll.BackgroundTransparency = 1
			scroll.BorderSizePixel = 0
			scroll.ScrollBarThickness = 6
			scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
			scroll.CanvasSize = UDim2.fromOffset(0, 0)
			scroll.ZIndex = 4
			scroll.Parent = modal.body

			local colW, colGap, rowH, rowGap = 442, 16, 114, 12
			for idx, c in cards do
				local col = (idx - 1) % 2
				local row = math.floor((idx - 1) / 2)
				local card = makeParamCard(scroll, c.title, c.val, c.val ~= nil, c.required, c.onClick, c.onClear)
				card.Position = UDim2.fromOffset(col * (colW + colGap), row * (rowH + rowGap))
				card.Size = UDim2.fromOffset(colW, rowH)
			end
		end
		openForm(false)
	end

	local items = {}
	for _, tex in (shared.addonsCatalog and shared.addonsCatalog.laserTextures or {}) do
		table.insert(items, {label = tex.name, value = tex, image = tex.tex})
	end
	for _, ctex in (shared.showfile and shared.showfile.customTextures or {}) do
		if type(ctex) == 'table' and ctex.name then
			table.insert(items, {label = ctex.name, value = ctex, image = ctex.tex})
		end
	end
	table.insert(items, {label = '+', value = '__add_custom__'})

	modalHost:openGridPicker({
		title = existingSlot and `edit beam texture: '{existingSlot.name}'` or 'new beam texture',
		subtitle = 'choose a beam texture',
		items = items,
		cols = 4,
		fillRows = 4,
		helpKey = 'textures',
		onSelect = function(picked)
			if picked == '__add_custom__' then
				openCustomBeamForm(function(texDef)
					onSave(texDef.name, {name = texDef.name, texDef = texDef})
				end)
			elseif type(picked) == 'table' then
				onSave(picked.name, {
					name = picked.name,
					texDef = common.deepCopy(picked),
				})
			end
		end,
	})
end

function editors.openMatricksEditor(modalHost, existingSlot, onSave)
	local isEdit = existingSlot ~= nil
	local draft = {
		order = (existingSlot and existingSlot.order) or 'normal',
		shuffleSeed = (existingSlot and existingSlot.shuffleSeed) or 1042,
		interleave = (existingSlot and existingSlot.interleave) or 1,
		interleaveOffset = (existingSlot and existingSlot.interleaveOffset) or 1,
		groups = existingSlot and existingSlot.groups or nil,
		blocks = existingSlot and existingSlot.blocks or nil,
		wings = existingSlot and existingSlot.wings or nil,
		phaseAxis = (existingSlot and existingSlot.phaseAxis) or 'index',
		delayTo = (existingSlot and existingSlot.delayTo) or 0,
		fadeTo = (existingSlot and existingSlot.fadeTo) or 0,
		sweepMode = (existingSlot and existingSlot.sweepMode) or 'left',
	}

	local function openSelf(noAnim)
		local modal = modalHost:openCustom({
			title = isEdit and `editing blurtricks '{existingSlot.name}'` or 'new blurtricks',
			subtitle = 'selection order, interleave, symmetry & sweep timing',
			width = 968,
			height = 600,
			noAnim = noAnim == true,
			actions = {
				{kind = 'close'},
				{
					kind = 'accept',
					onClick = function()
						modalHost:closeTop()
						if isEdit then
							onSave(existingSlot.name, draft)
						else
							modalHost:openTextInput({
								title = 'name blurtricks',
								subtitle = 'e.g. center-out pairs, odds, spatial x',
								validate = function(txt)
									if #txt:gsub('%s+', '') == 0 then return false, 'invalid name', "name can't be empty" end
									return true
								end,
								onAccept = function(name)
									onSave(name:gsub('^%s+', ''):gsub('%s+$', ''), draft)
								end,
							})
						end
					end,
				},
			},
		})

		local grid = Instance.new('UIGridLayout')
		grid.CellSize = UDim2.fromOffset(446, 94)
		grid.CellPadding = UDim2.fromOffset(16, 12)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = modal.body

		local function reopen()
			modalHost:closeTop(true)
			openSelf(true)
		end

		local c1 = makeParamCard(modal.body, 'order', draft.order, draft.order ~= 'normal', false, function()
			modalHost:openGridPicker({
				title = 'selection order',
				items = {'normal', 'reverse', 'shuffle', 'x', 'y', 'z', 'radial'},
				selected = draft.order,
				confirm = true,
				onSelect = function(v) draft.order = v or 'normal'; reopen() end,
			})
		end, function() draft.order = 'normal'; reopen() end)
		c1.LayoutOrder = 1

		local c2 = makeParamCard(modal.body, 'interleave / offset', string.format('%d (offset %d)', draft.interleave, draft.interleaveOffset), draft.interleave > 1, false, function()
			modalHost:openGridPicker({
				title = 'interleave mask',
				items = {'All (1)', 'Odds (2/1)', 'Evens (2/2)', '1 of 3 (3/1)', '2 of 3 (3/2)', '3 of 3 (3/3)', '1 of 4 (4/1)'},
				selected = draft.interleave == 1 and 'All (1)' or nil,
				confirm = true,
				onSelect = function(v)
					if v == 'Odds (2/1)' then draft.interleave = 2; draft.interleaveOffset = 1
					elseif v == 'Evens (2/2)' then draft.interleave = 2; draft.interleaveOffset = 2
					elseif v == '1 of 3 (3/1)' then draft.interleave = 3; draft.interleaveOffset = 1
					elseif v == '2 of 3 (3/2)' then draft.interleave = 3; draft.interleaveOffset = 2
					elseif v == '3 of 3 (3/3)' then draft.interleave = 3; draft.interleaveOffset = 3
					elseif v == '1 of 4 (4/1)' then draft.interleave = 4; draft.interleaveOffset = 1
					else draft.interleave = 1; draft.interleaveOffset = 1 end
					reopen()
				end,
			})
		end, function() draft.interleave = 1; draft.interleaveOffset = 1; reopen() end)
		c2.LayoutOrder = 2

		local c3 = makeParamCard(modal.body, 'blocks', draft.blocks, draft.blocks ~= nil, false, function()
			modalHost:openTextInput({
				title = 'blocks', subtitle = 'adjacent fixture block size (blank = none)',
				initial = draft.blocks and tostring(draft.blocks) or '',
				onAccept = function(v) draft.blocks = tonumber(v); reopen() end,
			})
		end, function() draft.blocks = nil; reopen() end)
		c3.LayoutOrder = 3

		local c4 = makeParamCard(modal.body, 'wings', draft.wings, draft.wings ~= nil, false, function()
			modalHost:openTextInput({
				title = 'wings', subtitle = 'mirror wings count (e.g. 2, -2)',
				initial = draft.wings and tostring(draft.wings) or '',
				onAccept = function(v) draft.wings = tonumber(v); reopen() end,
			})
		end, function() draft.wings = nil; reopen() end)
		c4.LayoutOrder = 4

		local c5 = makeParamCard(modal.body, 'groups', draft.groups, draft.groups ~= nil, false, function()
			modalHost:openTextInput({
				title = 'groups', subtitle = 'split selection into N groups',
				initial = draft.groups and tostring(draft.groups) or '',
				onAccept = function(v) draft.groups = tonumber(v); reopen() end,
			})
		end, function() draft.groups = nil; reopen() end)
		c5.LayoutOrder = 5

		local c6 = makeParamCard(modal.body, 'delay / fade sweep (s)', string.format('D:%.1fs  F:%.1fs (%s)', draft.delayTo, draft.fadeTo, draft.sweepMode), draft.delayTo > 0 or draft.fadeTo > 0, false, function()
			modalHost:openTextInput({
				title = 'delay sweep to (seconds)', subtitle = '0.0 to 5.0',
				initial = tostring(draft.delayTo),
				onAccept = function(d)
					draft.delayTo = math.clamp(tonumber(d) or 0, 0, 5)
					modalHost:openTextInput({
						title = 'fade sweep to (seconds)', subtitle = '0.0 to 5.0',
						initial = tostring(draft.fadeTo),
						onAccept = function(f)
							draft.fadeTo = math.clamp(tonumber(f) or 0, 0, 5)
							reopen()
						end,
					})
				end,
			})
		end, function() draft.delayTo = 0; draft.fadeTo = 0; reopen() end)
		c6.LayoutOrder = 6
	end

	openSelf()
end

function editors.openRecipeEditor(modalHost, existingRecipes, startSlotPicker, onSave)
	local list = {}
	if type(existingRecipes) == 'table' then
		for _, r in ipairs(existingRecipes) do
			table.insert(list, common.deepCopy(r))
		end
	end

	local function openSelf(noAnim)
		local modal = modalHost:openCustom({
			title = 'dynamic recipes (self-updating presets)',
			subtitle = 'combine Group + Presets + Blurtricks; editing presets auto-updates this playback',
			width = 940,
			height = 560,
			noAnim = noAnim == true,
			actions = {
				{kind = 'close'},
				{
					kind = 'accept',
					onClick = function()
						modalHost:closeTop()
						onSave(list)
					end,
				},
			},
		})

		local function reopen()
			modalHost:closeTop(true)
			openSelf(true)
		end

		local addBtn = Instance.new('TextButton')
		addBtn.Position = UDim2.fromOffset(0, 0)
		addBtn.Size = UDim2.fromOffset(200, 40)
		addBtn.BackgroundColor3 = common.color.black
		addBtn.AutoButtonColor = false
		addBtn.FontFace = common.font.regular
		addBtn.Text = '+ add recipe'
		addBtn.TextColor3 = common.color.white
		addBtn.TextSize = 16
		addBtn.ZIndex = 5
		addBtn.Parent = modal.body
		makeCorner(addBtn, 10)
		makeStroke(addBtn, common.color.strokeDim, 1)
		addBtn.MouseButton1Click:Connect(function()
			table.insert(list, {group = nil, presets = {}, matricks = nil})
			reopen()
		end)

		local sc = Instance.new('ScrollingFrame')
		sc.Position = UDim2.fromOffset(0, 50)
		sc.Size = UDim2.new(1, 0, 1, -54)
		sc.BackgroundTransparency = 1
		sc.BorderSizePixel = 0
		sc.ScrollBarThickness = 6
		sc.CanvasSize = UDim2.fromOffset(0, math.max(1, #list) * 64)
		sc.ZIndex = 4
		sc.Parent = modal.body

		for idx, rec in ipairs(list) do
			local row = Instance.new('Frame')
			row.Position = UDim2.fromOffset(0, (idx - 1) * 62)
			row.Size = UDim2.new(1, -10, 0, 54)
			row.BackgroundColor3 = common.color.tile
			row.BorderSizePixel = 0
			row.ZIndex = 5
			row.Parent = sc
			makeCorner(row, 10)

			local function mkSlotBtn(x, w, label, val, onPick)
				local b = Instance.new('TextButton')
				b.Position = UDim2.fromOffset(x, 7)
				b.Size = UDim2.fromOffset(w, 40)
				b.BackgroundColor3 = val and common.color.tileHover or common.color.black
				b.AutoButtonColor = false
				b.FontFace = val and common.font.semiBold or common.font.regular
				b.Text = val and tostring(val):gsub('^%.%.%./', '') or label
				b.TextColor3 = val and common.color.white or common.color.textDim
				b.TextSize = 13
				b.TextTruncate = Enum.TextTruncate.AtEnd
				b.ZIndex = 6
				b.Parent = row
				makeCorner(b, 8)
				makeStroke(b, val and common.color.white or common.color.strokeDim, 1)
				b.MouseButton1Click:Connect(onPick)
			end

			mkSlotBtn(8, 185, 'group', rec.group, function()
				modalHost:closeAll()
				startSlotPicker('recipe group', rec.group, function(p)
					if p then rec.group = p end
					openSelf(true)
				end)
			end)
			mkSlotBtn(200, 165, 'intensity', rec.presets and rec.presets.intensity, function()
				modalHost:closeAll()
				startSlotPicker('intensity preset', rec.presets and rec.presets.intensity, function(p)
					rec.presets = rec.presets or {}
					rec.presets.intensity = p
					openSelf(true)
				end)
			end)
			mkSlotBtn(372, 165, 'color', rec.presets and rec.presets.color, function()
				modalHost:closeAll()
				startSlotPicker('color preset', rec.presets and rec.presets.color, function(p)
					rec.presets = rec.presets or {}
					rec.presets.color = p
					openSelf(true)
				end)
			end)
			mkSlotBtn(544, 165, 'position', rec.presets and rec.presets.pos, function()
				modalHost:closeAll()
				startSlotPicker('position preset', rec.presets and rec.presets.pos, function(p)
					rec.presets = rec.presets or {}
					rec.presets.pos = p
					openSelf(true)
				end)
			end)
			mkSlotBtn(716, 130, 'blurtricks', rec.matricks, function()
				modalHost:closeAll()
				startSlotPicker('blurtricks slot', rec.matricks, function(p)
					rec.matricks = p
					openSelf(true)
				end)
			end)

			local delB = Instance.new('TextButton')
			delB.Position = UDim2.new(1, -44, 0, 7)
			delB.Size = UDim2.fromOffset(36, 40)
			delB.BackgroundColor3 = common.color.black
			delB.AutoButtonColor = false
			delB.FontFace = common.font.semiBold
			delB.Text = 'x'
			delB.TextColor3 = common.color.red
			delB.TextSize = 15
			delB.ZIndex = 6
			delB.Parent = row
			makeCorner(delB, 8)
			makeStroke(delB, common.color.strokeDim, 1)
			delB.MouseButton1Click:Connect(function()
				table.remove(list, idx)
				reopen()
			end)
		end
	end

	openSelf()
end

function editors.openCueStackModal(modalHost, win, slotKey, onCommit)
	local slot = win and win.slots and win.slots[slotKey]
	if not slot then return end
	slot.cues = slot.cues or {}
	if #slot.cues == 0 and type(slot.look) == 'table' and next(slot.look) ~= nil then
		table.insert(slot.cues, {num = 1, name = 'Cue 1', fade = 0.5, delay = 0, trigType = 'go', look = common.deepCopy(slot.look)})
		slot.activeCue = 1
	end
	local selIdx = math.clamp(tonumber(slot.activeCue) or 1, 1, math.max(1, #slot.cues))
	local cueOnlyToggle = false

	local function openSelf(noAnim)
		selIdx = math.clamp(selIdx, 1, math.max(1, #slot.cues))
		local modal = modalHost:openCustom({
			title = `cue stack: '{slot.name}' ({#slot.cues} cues)`,
			subtitle = 'Go+/Go-/Load/Goto | Tracking vs Cue Only | Follow/Time/Sound Triggers & CMD',
			width = 1020,
			height = 660,
			noAnim = noAnim == true,
			actions = {
				{kind = 'close', onClick = function() modalHost:closeTop(); if onCommit then onCommit() end end},
				{kind = 'accept', onClick = function() modalHost:closeTop(); if onCommit then onCommit() end end},
			},
		})

		local function reopen()
			modalHost:closeTop(true)
			openSelf(true)
		end

		local function mkTop(x, w, txt, isLit, cb)
			local lit = (isLit == true)
			local b = Instance.new('TextButton')
			b.Position = UDim2.fromOffset(x, 0)
			b.Size = UDim2.fromOffset(w, 38)
			b.BackgroundColor3 = lit and common.color.tileHover or common.color.black
			b.AutoButtonColor = false
			b.FontFace = lit and common.font.semiBold or common.font.regular
			b.Text = txt
			b.TextColor3 = lit and common.color.white or common.color.textDim
			b.TextSize = 14
			b.ZIndex = 5
			b.Parent = modal.body
			makeCorner(b, 8)
			makeStroke(b, lit and common.color.white or common.color.strokeDim, 1)
			b.MouseButton1Click:Connect(cb)
			return b
		end

		mkTop(0, 82, 'go -', false, function()
			fixtureEngine.cueStackGo(win, slotKey, -1, nil)
			selIdx = slot.activeCue or 1
			reopen()
		end)
		mkTop(88, 92, 'go +', true, function()
			fixtureEngine.cueStackGo(win, slotKey, 1, nil)
			selIdx = slot.activeCue or 1
			reopen()
		end)
		mkTop(186, 86, 'load', false, function()
			fixtureEngine.cueStackLoad(win, slotKey, selIdx)
			reopen()
		end)
		mkTop(278, 86, 'goto', false, function()
			fixtureEngine.cueStackGo(win, slotKey, 0, selIdx)
			reopen()
		end)
		mkTop(374, 152, '+ store cue', true, function()
			local _, cnt = fixtureEngine.cueStackStoreCue(win, slotKey, {mode = 'overwrite'})
			if cnt == 0 then
				modalHost:openAlert('nothing captured', 'turn on or select fixtures first')
				return
			end
			selIdx = #slot.cues
			reopen()
		end)
		mkTop(532, 134, (slot.tracking ~= false) and 'tracking: on' or 'tracking: off', (slot.tracking ~= false), function()
			slot.tracking = not (slot.tracking ~= false)
			fixtureEngine.recomputePlaybacks(false)
			reopen()
		end)
		mkTop(672, 114, slot.wrap and 'wrap: on' or 'wrap: off', slot.wrap == true, function()
			slot.wrap = not slot.wrap
			reopen()
		end)
		mkTop(792, 168, cueOnlyToggle and 'cue only: on' or 'cue only: off', cueOnlyToggle == true, function()
			cueOnlyToggle = not cueOnlyToggle
			reopen()
		end)

		local sc = Instance.new('ScrollingFrame')
		sc.Position = UDim2.fromOffset(0, 48)
		sc.Size = UDim2.new(1, 0, 1, -124)
		sc.BackgroundTransparency = 1
		sc.BorderSizePixel = 0
		sc.ScrollBarThickness = 6
		sc.CanvasSize = UDim2.fromOffset(0, math.max(1, #slot.cues) * 52)
		sc.ZIndex = 4
		sc.Parent = modal.body

		for ci, cue in ipairs(slot.cues) do
			local isAct = (slot.activeCue == ci)
			local isLoad = (slot.loadedCue == ci)
			local isSel = (selIdx == ci)
			local row = Instance.new('TextButton')
			row.Position = UDim2.fromOffset(0, (ci - 1) * 50)
			row.Size = UDim2.new(1, -10, 0, 44)
			row.BackgroundColor3 = isAct and Color3.fromRGB(24, 82, 48) or (isSel and Color3.fromRGB(42, 46, 56) or common.color.tile)
			row.AutoButtonColor = false
			row.Text = ''
			row.ZIndex = 5
			row.Parent = sc
			makeCorner(row, 8)
			if isSel or isLoad then
				makeStroke(row, isLoad and Color3.fromRGB(245, 185, 45) or common.color.white, 2)
			end
			row.MouseButton1Click:Connect(function()
				selIdx = ci
				reopen()
			end)

			local trigInfo = tostring(cue.trigType or 'go'):upper()
			if cue.trigType == 'time' or cue.trigType == 'follow' then
				trigInfo = string.format('%s %.1fs', trigInfo, tonumber(cue.trigTime) or 0)
			elseif cue.trigType == 'sound' then
				trigInfo = string.format('SND:%s>=%.2f', tostring(cue.soundBand or 'sub'), tonumber(cue.soundThresh) or 0.55)
			end
			local cmdTxt = (cue.cmd and #tostring(cue.cmd) > 0) and (' | CMD: ' .. tostring(cue.cmd)) or ''
			local prefix = isAct and '>> ' or (isLoad and '[NEXT] ' or '')
			local lbl = Instance.new('TextLabel')
			lbl.Position = UDim2.fromOffset(12, 0)
			lbl.Size = UDim2.new(1, -24, 1, 0)
			lbl.BackgroundTransparency = 1
			lbl.FontFace = common.font.bold
			lbl.Text = string.format('%sQ%d  %s   |   Fade %.1fs  Delay %.1fs  |  Trig: %s%s',
				prefix, ci, tostring(cue.name or ('Cue ' .. ci)), tonumber(cue.fade) or 0, tonumber(cue.delay) or 0, trigInfo, cmdTxt)
			lbl.TextColor3 = common.color.white
			lbl.TextSize = 14
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.TextTruncate = Enum.TextTruncate.AtEnd
			lbl.ZIndex = 6
			lbl.Parent = row
		end

		local curCue = slot.cues[selIdx]
		if curCue then
			local btm = Instance.new('Frame')
			btm.AnchorPoint = Vector2.new(0, 1)
			btm.Position = UDim2.new(0, 0, 1, 0)
			btm.Size = UDim2.new(1, 0, 0, 68)
			btm.BackgroundColor3 = common.color.black
			btm.BorderSizePixel = 0
			btm.ZIndex = 5
			btm.Parent = modal.body
			makeCorner(btm, 10)

			local function mkEd(x, w, txt, isDanger, cb)
				local b = Instance.new('TextButton')
				b.Position = UDim2.fromOffset(x, 12)
				b.Size = UDim2.fromOffset(w, 44)
				b.BackgroundColor3 = common.color.tile
				b.AutoButtonColor = false
				b.FontFace = common.font.regular
				b.Text = txt
				b.TextColor3 = isDanger and common.color.red or common.color.white
				b.TextSize = 14
				b.ZIndex = 6
				b.Parent = btm
				makeCorner(b, 8)
				makeStroke(b, common.color.strokeDim, 1)
				b.MouseButton1Click:Connect(cb)
			end

			mkEd(8, 126, 'update cue', false, function()
				fixtureEngine.cueStackStoreCue(win, slotKey, {cueIndex = selIdx, mode = 'merge', cueOnly = cueOnlyToggle})
				reopen()
			end)
			mkEd(140, 122, string.format('fade: %.1fs', tonumber(curCue.fade) or 0), false, function()
				modalHost:openTextInput({
					title = 'cue fade (seconds)', initial = tostring(curCue.fade or 0),
					onAccept = function(v) curCue.fade = math.clamp(tonumber(v) or 0, 0, 10); reopen() end,
				})
			end)
			mkEd(268, 148, 'trig: ' .. tostring(curCue.trigType or 'go'), false, function()
				modalHost:openGridPicker({
					title = 'cue trigger mode',
					items = {'go', 'follow', 'time', 'sound'},
					selected = curCue.trigType or 'go',
					confirm = true,
					onSelect = function(v) curCue.trigType = v or 'go'; reopen() end,
				})
			end)
			mkEd(422, 160, (curCue.trigType == 'sound') and ('band: ' .. tostring(curCue.soundBand or 'sub')) or string.format('time: %.1fs', tonumber(curCue.trigTime) or 0), false, function()
				if curCue.trigType == 'sound' then
					modalHost:openGridPicker({
						title = 'sound trigger band',
						items = {'sub', 'mid', 'peak', 'master'},
						selected = curCue.soundBand or 'sub',
						confirm = true,
						onSelect = function(v) curCue.soundBand = v or 'sub'; reopen() end,
					})
				else
					modalHost:openTextInput({
						title = 'trigger time (seconds)', initial = tostring(curCue.trigTime or 1),
						onAccept = function(v) curCue.trigTime = math.clamp(tonumber(v) or 0, 0, 60); reopen() end,
					})
				end
			end)
			mkEd(588, 224, (curCue.cmd and #tostring(curCue.cmd) > 0) and ('cmd: ' .. tostring(curCue.cmd)) or 'cmd / macro', false, function()
				modalHost:openTextInput({
					title = 'per-cue cmd / macro',
					subtitle = 'e.g. Macro:ChorusPyro or Speed:MoveSpd pause / x2 / 1x',
					initial = tostring(curCue.cmd or ''),
					onAccept = function(v) curCue.cmd = v; reopen() end,
				})
			end)
			mkEd(820, 130, 'delete cue', true, function()
				if #slot.cues > 1 then
					table.remove(slot.cues, selIdx)
					slot.activeCue = math.clamp(slot.activeCue or 1, 1, #slot.cues)
					reopen()
				end
			end)
		end
	end

	openSelf()
end

local QUICK_LASER_SHAPES = {
	'liquidSky', 'flatFan', 'horizonSweep', 'fanWave', 'coneTunnel',
	'circle', 'triangle', 'square', 'pentagon', 'hexagon',
	'star5', 'star6', 'sineRibbon', 'doubleFan', 'spiral',
	'lissajous', 'spirograph', 'ribbon3D', 'chaserDots', 'splitBeams',
	'crossX', 'audioScope',
	'splitOpen', 'beamBrushWave', 'silhouetteCurtain', 'transverseRibbon', 'writeOutFan',
	'dualWingSplit', 'isoxoMatrix', 'canopySheet', 'cloneRound', 'multiZoneSlice', 'curtainDrop',
	'crosshair', 'bowtieGrow', 'diamondLattice', 'razorLine', 'propeller', 'starburst',
	'singleScan', 'fanBloom', 'pulseDiamond', 'dualHubX', 'sHook', 'portalArch', 'vertPillars', 'butterflyLoop', 'dotRingRays',
}

function editors.openQuickLaserEditor(modalHost, existingSlot, startSlotPicker, onSave)
	local isEdit = (existingSlot ~= nil and type(existingSlot) == 'table')
	local draft = isEdit and common.deepCopy(existingSlot) or {
		kind = 'quickLaser',
		shape = 'liquidSky',
		colorMode = 'fixture',
		bpm = nil,
		spread = 85,
		waveAmp = 75,
		waveFreq = 2,
		density = 32,
		beamMode = 'beams',
		scrollSpeed = 0,
		shapeFx = 'none',
		triggerMode = 'solo',
		mirrorPair = false,
		group = (#shared.selections > 0) and common.deepCopy(shared.selections) or nil,
	}
	draft.kind = 'quickLaser'

	local previewKey = '__ql_preview__'
	local function stopPrev()
		if effectEngine and effectEngine.stop then effectEngine.stop(previewKey, false) end
	end
	local function syncPrev()
		if effectEngine and effectEngine.start then
			effectEngine.start(previewKey, draft, true)
		end
	end

	local function openSelf(noAnim)
		syncPrev()
		local modal = modalHost:openCustom({
			title = isEdit and `editing quicklaser '{existingSlot.name}'` or 'new quicklaser',
			subtitle = '22 quickshape generators + shapefx + solo/flash cue mode (record & timecode ready)',
			width = 968,
			height = 640,
			noAnim = noAnim == true,
			onClose = stopPrev,
			actions = {
				{kind = 'close', onClick = function() stopPrev(); modalHost:closeTop() end},
				{
					kind = 'accept',
					onClick = function()
						stopPrev()
						modalHost:closeTop()
						if isEdit then
							onSave(existingSlot.name, draft)
						else
							modalHost:openTextInput({
								title = 'name quicklaser',
								subtitle = 'input a name for this laser cue',
								initial = draft.shape or 'liquidSky',
								validate = function(txt)
									if #txt:gsub('%s+', '') == 0 then return false, 'invalid name', "name can't be empty" end
									return true
								end,
								onAccept = function(name)
									onSave(name:gsub('^%s+', ''):gsub('%s+$', ''), draft)
								end,
							})
						end
					end,
				},
			},
		})

		local scroll = Instance.new('ScrollingFrame')
		scroll.Size = UDim2.fromScale(1, 1)
		scroll.BackgroundTransparency = 1
		scroll.BorderSizePixel = 0
		scroll.ScrollBarThickness = 5
		scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		scroll.CanvasSize = UDim2.fromOffset(0, 0)
		scroll.Parent = modal.body

		local sPad = Instance.new('UIPadding')
		sPad.PaddingBottom = UDim.new(0, 12)
		sPad.Parent = scroll

		local grid = Instance.new('UIGridLayout')
		grid.CellSize = UDim2.fromOffset(440, 94)
		grid.CellPadding = UDim2.fromOffset(14, 12)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = scroll

		local function reopen()
			modalHost:closeTop(true)
			openSelf(true)
		end

		local function editQLNum(field, label)
			modalHost:openTextInput({
				title = label,
				subtitle = 'input a number, pick a fader/speedmaster, or audio band',
				initial = draft[field] ~= nil and tostring(draft[field]) or '',
				onSearch = function()
					modalHost:closeAll()
					startSlotPicker(label, draft[field], function(p)
						if p then draft[field] = p end
						openSelf(true)
					end)
				end,
				onAccept = function(txt)
					local clean = txt:gsub('^%s+', ''):gsub('%s+$', '')
					if #clean == 0 then draft[field] = nil
					elseif shared.isSlotPath(clean) then draft[field] = clean
					else draft[field] = tonumber(clean) or draft[field] end
					reopen()
				end,
			})
		end

		local c1 = makeParamCard(scroll, 'shape (33 quickshapes)', draft.shape or 'liquidSky', true, true, function()
			modalHost:openGridPicker({
				title = 'quicklaser shape',
				items = QUICK_LASER_SHAPES,
				selected = draft.shape or 'liquidSky',
				cols = 4,
				confirm = true,
				onSelect = function(v) draft.shape = v or 'liquidSky'; reopen() end,
			})
		end)
		c1.LayoutOrder = 1

		local c2 = makeParamCard(scroll, 'color mode', draft.colorMode or 'fixture', true, false, function()
			modalHost:openGridPicker({
				title = 'laser color mode',
				items = {'fixture', 'rainbow', 'sweepLH', 'altLH', 'splitLH', 'colorWing', 'purpleCyan', 'redWhite'},
				selected = draft.colorMode or 'fixture',
				cols = 4,
				confirm = true,
				onSelect = function(v) draft.colorMode = v or 'fixture'; reopen() end,
			})
		end, function() draft.colorMode = 'fixture'; reopen() end)
		c2.LayoutOrder = 2

		local c3 = makeParamCard(scroll, 'bpm / speedmaster', draft.bpm or 'master', draft.bpm ~= nil, false, function()
			editQLNum('bpm', 'bpm / speedmaster')
		end, function() draft.bpm = nil; reopen() end)
		c3.LayoutOrder = 3

		local c4 = makeParamCard(scroll, 'spread (%)', draft.spread or 85, true, false, function()
			editQLNum('spread', 'spread (10..100%)')
		end, function() draft.spread = 85; reopen() end)
		c4.LayoutOrder = 4

		local c5 = makeParamCard(scroll, 'wave amp (%)', draft.waveAmp or 75, true, false, function()
			editQLNum('waveAmp', 'wave amp (0..100%)')
		end, function() draft.waveAmp = 75; reopen() end)
		c5.LayoutOrder = 5

		local c6 = makeParamCard(scroll, 'wave freq', draft.waveFreq or 2, true, false, function()
			editQLNum('waveFreq', 'wave freq (0.5..6)')
		end, function() draft.waveFreq = 2; reopen() end)
		c6.LayoutOrder = 6

		local c7 = makeParamCard(scroll, 'beams (density)', draft.density or 32, true, false, function()
			modalHost:openGridPicker({
				title = 'active flat beams',
				items = {'4', '8', '12', '16', '24', '32'},
				selected = tostring(draft.density or 32),
				cols = 3,
				confirm = true,
				onSelect = function(v) draft.density = tonumber(v) or 32; reopen() end,
			})
		end, function() draft.density = 32; reopen() end)
		c7.LayoutOrder = 7

		local c8 = makeParamCard(scroll, 'beam mode', draft.beamMode or 'beams', (draft.beamMode == 'sheet' or draft.beamMode == 'hybrid' or draft.beamMode == 'transverse'), false, function()
			modalHost:openGridPicker({
				title = 'beam render mode',
				items = {'beams', 'sheet', 'hybrid', 'transverse'},
				selected = draft.beamMode or 'beams',
				cols = 4,
				confirm = true,
				onSelect = function(v) draft.beamMode = v or 'beams'; reopen() end,
			})
		end, function() draft.beamMode = 'beams'; reopen() end)
		c8.LayoutOrder = 8

		local c9 = makeParamCard(scroll, 'beam scroll speed', draft.scrollSpeed or 0, (tonumber(draft.scrollSpeed) or 0) ~= 0, false, function()
			editQLNum('scrollSpeed', 'beam scroll speed (-2..2)')
		end, function() draft.scrollSpeed = 0; reopen() end)
		c9.LayoutOrder = 9

		local c10 = makeParamCard(scroll, 'shape fx', draft.shapeFx or 'none', (draft.shapeFx and draft.shapeFx ~= 'none'), false, function()
			modalHost:openGridPicker({
				title = 'quickshape modifier fx',
				items = {'none', 'wave', 'inwardWave', 'loop', 'roll', 'twist', 'explode', 'split', 'sweep', 'silhouette', 'brushOsc', 'writeOut', 'softEnds', 'colorWing'},
				selected = draft.shapeFx or 'none',
				cols = 3,
				confirm = true,
				onSelect = function(v) draft.shapeFx = v or 'none'; reopen() end,
			})
		end, function() draft.shapeFx = 'none'; reopen() end)
		c10.LayoutOrder = 10

		local c11 = makeParamCard(scroll, 'trigger mode', draft.triggerMode or 'solo', true, false, function()
			modalHost:openGridPicker({
				title = 'cue trigger mode',
				items = {'solo', 'toggle', 'flash'},
				selected = draft.triggerMode or 'solo',
				cols = 3,
				confirm = true,
				onSelect = function(v)
					draft.triggerMode = v or 'solo'
					draft.solo = (draft.triggerMode ~= 'toggle')
					reopen()
				end,
			})
		end, function() draft.triggerMode = 'solo'; draft.solo = true; reopen() end)
		c11.LayoutOrder = 11

		local c12 = makeParamCard(scroll, 'mirror pair', draft.mirrorPair and 'yes' or 'no', draft.mirrorPair == true, false, function()
			draft.mirrorPair = not draft.mirrorPair; reopen()
		end, function() draft.mirrorPair = false; reopen() end)
		c12.LayoutOrder = 12

		local c13 = makeParamCard(scroll, 'beam width mult', draft.width or 1, draft.width ~= nil, false, function()
			editQLNum('width', 'beam width multiplier (0.2..4.0)')
		end, function() draft.width = nil; reopen() end)
		c13.LayoutOrder = 13
	end

	openSelf()
end

return editors
