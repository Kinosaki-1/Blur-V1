--[[
  runs node-based show macros ! executes chained steps like Select Group, Set Attribute,
  Set Color, Wait, Toggle Effect, Pyro/Firework, Audio Control, and Blackout from one
  tile click, keybind, or cue trigger
]]
local macros = {}

local shared = nil
local common = nil
local fixtureEngine = nil
local effectEngine = nil
local pyroEngine = nil
local audioEngine = nil
local camsEngine = nil
local droneEngine = nil
local commandsMod = nil

local runningTokens = {}

function macros.init(deps)
	shared = deps.shared
	common = deps.common
	fixtureEngine = deps.fixtureEngine
	effectEngine = deps.effectEngine
	pyroEngine = deps.pyroEngine
	audioEngine = deps.audioEngine
	camsEngine = deps.camsEngine
	droneEngine = deps.droneEngine
	commandsMod = deps.commandsMod
end

macros.ACTION_KINDS = {
	{kind = 'wait',     label = 'Wait (Sec / Beats)', defaultArg = '1.0s'},
	{kind = 'blackout', label = 'Blackout (on/off/toggle)', defaultArg = 'toggle'},
	{kind = 'attr',     label = 'Set Attr (dim/pan/tilt/iris/gobo)', defaultArg = 'dim=100'},
	{kind = 'color',    label = 'Set Color (R,G,B)', defaultArg = '255,255,255'},
	{kind = 'sweep',    label = 'Set Sweep L/H (L:R,G,B)', defaultArg = 'L:255,60,120'},
	{kind = 'slot',     label = 'Trigger Pool Slot (Window/Slot)', defaultArg = ''},
	{kind = 'pyro',     label = 'Pyro Pulse (presetId)', defaultArg = 'co2_jet', part = 'pyro'},
	{kind = 'firework', label = 'Firework Launch (shape/omega)', defaultArg = 'star', part = 'pyro'},
	{kind = 'song',     label = 'Play Song (Audio ID)', defaultArg = '110636313131368', part = 'audio'},
	{kind = 'cam',      label = 'Cut Cam (Cam Name)', defaultArg = 'Cam_1_Front', part = 'cams'},
	{kind = 'drone',    label = 'Drone Action (launch/rth/morph)', defaultArg = 'morph:sphere', part = 'drones'},
	{kind = 'command',  label = 'Run Show Command (;...)', defaultArg = ';announce SHOWTIME'},
}

local function findSlotBySimplePath(pathStr)
	if not shared or not shared.showfile or not shared.showfile.tabs then return nil end
	local clean = tostring(pathStr or ''):gsub('^%s+', ''):gsub('%s+$', ''):lower()
	if #clean == 0 then return nil end
	local wWanted, sWanted = clean:match('^([^/]+)/(.+)$')
	for _, tab in pairs(shared.showfile.tabs) do
		for _, pg in ipairs(tab.pages or {}) do
			for _, w in ipairs(pg.windows or {}) do
				if w.slots then
					local wn = tostring(w.name or ''):lower()
					for sk, sl in pairs(w.slots) do
						if sk ~= '1,1' and type(sl) == 'table' and sl.name then
							local sn = tostring(sl.name):lower()
							if (wWanted and wn == wWanted and sn == sWanted) or (not wWanted and sn == clean) then
								return {win = w, sk = sk, slot = sl, fullKey = `{w.id}:{sk}`}
							end
						end
					end
				end
			end
		end
	end
	return nil
end

local function executeStep(step)
	if type(step) ~= 'table' then return end
	local kind = step.kind
	local arg = tostring(step.arg or ''):gsub('^%s+', ''):gsub('%s+$', '')

	if kind == 'wait' then
		local low = arg:lower()
		local num = tonumber(low:match('([%d%.]+)')) or 0.5
		if low:find('b', 1, true) then
			local bpm = (shared and shared.getEffectiveBpm and shared.getEffectiveBpm()) or 120
			task.wait(math.clamp(num * (60 / math.max(20, bpm)), 0.02, 60))
		else
			task.wait(math.clamp(num, 0.02, 60))
		end
	elseif kind == 'blackout' then
		local low = arg:lower()
		local nextVal = (low == 'on' or low == 'true') and true or ((low == 'off' or low == 'false') and false or (not shared.blackout))
		shared.blackout = nextVal
		shared.sendAction('blackout', nextVal)
		shared.emit('blackoutChanged', nextVal)
		if fixtureEngine and fixtureEngine.refreshAll then fixtureEngine.refreshAll() end
	elseif kind == 'attr' then
		local attr, valStr = arg:match('^([^=]+)=(.+)$')
		if attr and valStr and fixtureEngine and #(shared.selections or {}) > 0 then
			attr = attr:gsub('^%s+', ''):gsub('%s+$', ''):lower()
			local v = tonumber(valStr) or 0
			fixtureEngine.setAttrOnSelections(shared.selections, attr, v, 'raw', true)
		end
	elseif kind == 'color' then
		local r, g, b = arg:match('(%d+)%s*,%s*(%d+)%s*,%s*(%d+)')
		if r and g and b and fixtureEngine and #(shared.selections or {}) > 0 then
			fixtureEngine.applyColorPreset(shared.selections, {Color3.fromRGB(tonumber(r), tonumber(g), tonumber(b))}, 'all', true)
		end
	elseif kind == 'sweep' then
		local which, r, g, b = arg:match('^([LHlh])%s*:%s*(%d+)%s*,%s*(%d+)%s*,%s*(%d+)')
		if which and r and g and b and shared.setSweepColor then
			shared.setSweepColor(which:upper(), {tonumber(r), tonumber(g), tonumber(b)}, true)
		end
	elseif kind == 'slot' then
		local ref = findSlotBySimplePath(arg)
		if ref then
			local wk = ref.win.kind
			if wk == 'group' and ref.slot.selections then
				shared.setGroupSelections(ref.slot.selections)
			elseif wk == 'effect' and effectEngine then
				effectEngine.toggle(ref.fullKey, ref.slot, true)
			elseif wk == 'color' and fixtureEngine and ref.slot.colors and #(shared.selections or {}) > 0 then
				fixtureEngine.applyColorPreset(shared.selections, ref.slot.colors, ref.slot.mode or 'all', true)
			elseif wk == 'position' and fixtureEngine then
				fixtureEngine.recallPositionPreset(ref.fullKey, ref.slot, true)
			elseif wk == 'pyro' then
				shared.sendAddonAction('pyro', {op = 'pulse', channelKey = ref.fullKey, presetId = ref.slot.presetId, duration = tonumber(ref.slot.duration) or 1.2, height = ref.slot.height, color = ref.slot.color})
			elseif wk == 'firework' then
				shared.sendAddonAction('firework', ref.slot)
			elseif wk == 'gif' then
				shared.sendAddonAction('gif', {op = 'play', gif = ref.slot.gifDef or ref.slot.gifName, group = ref.slot.group or '__all__', runKey = ref.fullKey, slotKey = ref.fullKey})
			elseif wk == 'songs' and audioEngine and ref.slot.songId then
				audioEngine.playSong(ref.slot.songId, ref.slot.name, true)
			elseif wk == 'filter' and audioEngine and ref.slot.graph then
				audioEngine.applyFilterGraph(ref.slot.graph, ref.fullKey, true)
			elseif wk == 'cams' and camsEngine then
				camsEngine.setWatching(true)
				camsEngine.triggerCue(ref.fullKey, ref.slot, true)
			end
		end
	elseif kind == 'pyro' then
		shared.sendAddonAction('pyro', {op = 'pulse', channelKey = 'macro_' .. arg, presetId = (#arg > 0) and arg or 'co2_jet', duration = 1.2})
	elseif kind == 'firework' then
		shared.sendAddonAction('firework', {engine = 'blur', shape = (#arg > 0) and arg or 'star', altitude = 80, spread = 45, stars = 36, omegaCount = 4, omegaInterval = 0.1})
	elseif kind == 'song' and audioEngine then
		if arg:lower() == 'stop' then audioEngine.stopSong(true) else audioEngine.playSong(arg, 'Macro Song', true) end
	elseif kind == 'cam' and camsEngine then
		camsEngine.triggerCue('macro_cam_' .. arg, {name = arg, fromCam = arg, toCam = arg, ease = 'cut', fov = 70, targetMode = 'stage'}, true)
	elseif kind == 'drone' and droneEngine then
		local low = arg:lower()
		if low == 'launch' then droneEngine.launchGrid(true)
		elseif low == 'rth' or low == 'land' then droneEngine.returnHome(true)
		elseif low == 'cut' then droneEngine.emergencyCut(true)
		else
			local shape = low:match('^morph:(.+)$') or low
			droneEngine.morphTo(shape, 3.0, true)
		end
	elseif kind == 'command' and commandsMod and commandsMod.execute then
		commandsMod.execute(arg)
	end
end

function macros.isRunning(macroKey)
	return runningTokens[macroKey] ~= nil
end

function macros.stop(macroKey)
	runningTokens[macroKey] = nil
	if shared then shared.emit('macroStateChanged', macroKey, false) end
end

local function resolveGroupSelectionsByName(groupName)
	if not groupName or groupName == '' or groupName == '__selected__' then
		return shared and shared.selections or {}
	end
	if groupName == '__all__' then
		if shared and shared.selections and #shared.selections > 0 then return shared.selections end
		return {}
	end
	if not shared or not shared.showfile or not shared.showfile.tabs then return {} end
	local low = tostring(groupName):lower()
	for _, tab in pairs(shared.showfile.tabs) do
		for _, pg in ipairs(tab.pages or {}) do
			for _, w in ipairs(pg.windows or {}) do
				if w.kind == 'group' and type(w.slots) == 'table' then
					for sk, sl in pairs(w.slots) do
						if sk ~= '1,1' and type(sl) == 'table' and type(sl.selections) == 'table' and tostring(sl.name or ''):lower() == low then
							return sl.selections
						end
					end
				end
			end
		end
	end
	return shared and shared.selections or {}
end

local function executeMacroGraph(macroKey, tok, graph)
	if type(graph) ~= 'table' or type(graph.nodes) ~= 'table' then return end
	local nodeById = {}
	for _, nd in ipairs(graph.nodes) do nodeById[nd.id] = nd end
	local adj = {}
	for _, lk in ipairs(graph.links or {}) do
		adj[lk.from] = adj[lk.from] or {}
		table.insert(adj[lk.from], lk.to)
	end

	local queue = {{id = 'in', sels = shared and shared.selections or {}}}
	local visited = {}
	local qIdx = 1
	while qIdx <= #queue do
		if runningTokens[macroKey] ~= tok then return end
		local item = queue[qIdx]
		qIdx += 1
		local nd = nodeById[item.id]
		if nd and not visited[nd.id] then
			visited[nd.id] = true
			local p = nd.params or {}
			local nextSels = item.sels

			if nd.kind == 'SelectGroup' then
				nextSels = resolveGroupSelectionsByName(p.group)
				if #nextSels > 0 and shared and shared.setGroupSelections then
					shared.setGroupSelections(nextSels)
				end
			elseif nd.kind == 'SetAttr' and fixtureEngine then
				local targetSels = (#nextSels > 0) and nextSels or (shared and shared.selections or {})
				if #targetSels > 0 then
					fixtureEngine.setAttrOnSelections(targetSels, tostring(p.attr or 'dim'):lower(), tonumber(p.value) or 0, 'raw', true)
				end
			elseif nd.kind == 'SetColor' then
				local r, g, b = tostring(p.color or '255,255,255'):match('(%d+)%s*,%s*(%d+)%s*,%s*(%d+)')
				r, g, b = tonumber(r) or 255, tonumber(g) or 255, tonumber(b) or 255
				local md = tostring(p.mode or 'group')
				if md == 'sweepL' and shared.setSweepColor then
					shared.setSweepColor('L', {r, g, b}, true)
				elseif md == 'sweepH' and shared.setSweepColor then
					shared.setSweepColor('H', {r, g, b}, true)
				elseif fixtureEngine then
					local targetSels = (#nextSels > 0) and nextSels or (shared and shared.selections or {})
					if #targetSels > 0 then
						fixtureEngine.applyColorPreset(targetSels, {Color3.fromRGB(r, g, b)}, 'all', true)
					end
				end
			elseif nd.kind == 'Wait' then
				task.wait(math.clamp(tonumber(p.sec) or 0.5, 0.02, 30))
			elseif nd.kind == 'ToggleEffect' then
				local ref = findSlotBySimplePath(p.slot)
				if ref and ref.win.kind == 'effect' and effectEngine then
					effectEngine.toggle(ref.fullKey, ref.slot, true)
				elseif ref and ref.win.kind == 'macros' then
					macros.run(ref.fullKey, ref.slot)
				end
			elseif nd.kind == 'PyroFirework' then
				local act = tostring(p.action or 'co2_jet')
				local pwr = tonumber(p.power) or 1.5
				if act == 'fw_star' or act == 'fw_omega' then
					shared.sendAddonAction('firework', {
						engine = (act == 'fw_omega') and 'omega' or 'blur',
						shape = 'star',
						altitude = 85,
						spread = 48,
						stars = 40,
						omegaCount = math.clamp(math.round(pwr), 1, 12),
						omegaInterval = 0.12,
					})
				else
					shared.sendAddonAction('pyro', {op = 'pulse', channelKey = 'macro_' .. act, presetId = act, duration = pwr})
				end
			elseif nd.kind == 'AudioAction' and audioEngine then
				local op = tostring(p.op or 'play')
				if op == 'play' then audioEngine.togglePause(true)
				elseif op == 'pause' then audioEngine.togglePause(true)
				elseif op == 'stop' then audioEngine.stopSong(true)
				elseif op == 'flat_eq' then audioEngine.setAllBands({0, 0, 0, 0, 0, 0, 0, 0}, true) end
			elseif nd.kind == 'Blackout' then
				local m = tostring(p.mode or 'toggle')
				local nv = (m == 'on') and true or ((m == 'off') and false or (not shared.blackout))
				shared.blackout = nv
				shared.sendAction('blackout', nv)
				shared.emit('blackoutChanged', nv)
				if fixtureEngine and fixtureEngine.refreshAll then fixtureEngine.refreshAll() end
			end

			for _, nxtId in ipairs(adj[nd.id] or {}) do
				table.insert(queue, {id = nxtId, sels = nextSels})
			end
		end
	end
end

function macros.run(macroKey, macroData)
	if type(macroData) ~= 'table' then return end
	local hasGraph = (type(macroData.graph) == 'table' and type(macroData.graph.nodes) == 'table') or (type(macroData.nodes) == 'table')
	local hasSteps = (type(macroData.steps) == 'table' and #macroData.steps > 0)
	if not hasGraph and not hasSteps then return end
	local tok = (runningTokens[macroKey] or 0) + 1
	runningTokens[macroKey] = tok
	if shared then shared.emit('macroStateChanged', macroKey, true) end

	task.spawn(function()
		if hasGraph then
			pcall(executeMacroGraph, macroKey, tok, macroData.graph or macroData)
		else
			for _, step in ipairs(macroData.steps) do
				if runningTokens[macroKey] ~= tok then return end
				pcall(executeStep, step)
			end
		end
		if runningTokens[macroKey] == tok then
			runningTokens[macroKey] = nil
			if shared then shared.emit('macroStateChanged', macroKey, false) end
		end
	end)
end

function macros.runByName(name)
	if not shared or not shared.showfile or not shared.showfile.tabs then return false end
	local low = tostring(name or ''):lower()
	for _, tab in pairs(shared.showfile.tabs) do
		for _, pg in ipairs(tab.pages or {}) do
			for _, w in ipairs(pg.windows or {}) do
				if w.kind == 'macros' and w.slots then
					for sk, sl in pairs(w.slots) do
						if sk ~= '1,1' and type(sl) == 'table' and tostring(sl.name or ''):lower() == low then
							macros.run(`{w.id}:{sk}`, sl)
							return true
						end
					end
				end
			end
		end
	end
	return false
end

function macros.openEditor(modalHost, existingSlot, onSave)

	if shared and shared.nodeGraph and shared.nodeGraph.openEditor then
		local existingGraph = existingSlot and (existingSlot.graph or (existingSlot.nodes and existingSlot)) or nil
		shared.nodeGraph.openEditor(modalHost, {
			mode = 'macro',
			defaultName = (existingSlot and existingSlot.name) or 'New Macro',
			existing = existingGraph,
			onSave = function(nm, graphData)
				if onSave then
					onSave(nm, {
						name = nm,
						mode = 'nodeGraph',
						graph = graphData,
					})
				end
			end,
		})
		return
	end
	local draft = existingSlot and common.deepCopy(existingSlot) or {
		name = 'New Macro',
		steps = {
			{kind = 'blackout', arg = 'off'},
			{kind = 'wait', arg = '0.5s'},
			{kind = 'pyro', arg = 'co2_jet'},
		},
	}
	draft.steps = draft.steps or {}

	local function makeCorner(p, r)
		local c = Instance.new('UICorner'); c.CornerRadius = UDim.new(0, r or 10); c.Parent = p; return c
	end
	local function makeStroke(p, col, thick, trans)
		local s = Instance.new('UIStroke'); s.Color = col or common.color.stroke; s.Thickness = thick or 1.2
		s.Transparency = trans or 0.25; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.BorderStrokePosition = Enum.BorderStrokePosition.Inner; s.Parent = p; return s
	end

	local function openSelf(noAnim)
		local modal = modalHost:openCustom({
			title = existingSlot and 'edit macro' or 'new macro',
			subtitle = 'vertical action list: triggers effects, groups, colors, pyro, omega fireworks, songs, cams, drones & waits',
			width = 820,
			height = 580,
			noAnim = noAnim == true,
			actions = {
				{kind = 'close'},
				{
					kind = 'accept',
					tooltip = 'save macro',
					onClick = function()
						local nm = tostring(draft.name or ''):gsub('^%s+', ''):gsub('%s+$', '')
						if #nm == 0 then nm = 'Macro' end
						draft.name = nm
						modalHost:closeTop()
						if onSave then onSave(nm, common.deepCopy(draft)) end
					end,
				},
			},
		})
		local body = modal.body

		local topBar = Instance.new('Frame')
		topBar.Size = UDim2.new(1, 0, 0, 40)
		topBar.BackgroundTransparency = 1
		topBar.ZIndex = 6
		topBar.Parent = body

		local nameBtn = Instance.new('TextButton')
		nameBtn.Size = UDim2.fromOffset(300, 36)
		nameBtn.BackgroundColor3 = common.color.tile
		nameBtn.AutoButtonColor = false
		nameBtn.FontFace = common.font.bold
		nameBtn.Text = 'Name: ' .. tostring(draft.name or 'Macro')
		nameBtn.TextColor3 = common.color.white
		nameBtn.TextSize = 14
		nameBtn.ZIndex = 7
		nameBtn.Parent = topBar
		makeCorner(nameBtn, 9)
		makeStroke(nameBtn, common.color.stroke, 1.2, 0.25)
		nameBtn.MouseButton1Click:Connect(function()
			modalHost:openTextInput({
				title = 'macro name',
				initial = draft.name or '',
				onAccept = function(t) draft.name = t; modalHost:closeTop(true); openSelf(true) end,
			})
		end)

		local addStepBtn = Instance.new('TextButton')
		addStepBtn.AnchorPoint = Vector2.new(1, 0)
		addStepBtn.Position = UDim2.new(1, 0, 0, 0)
		addStepBtn.Size = UDim2.fromOffset(170, 36)
		addStepBtn.BackgroundColor3 = common.color.white
		addStepBtn.AutoButtonColor = false
		addStepBtn.FontFace = common.font.bold
		addStepBtn.Text = '+ Add Action'
		addStepBtn.TextColor3 = common.color.black
		addStepBtn.TextSize = 14
		addStepBtn.ZIndex = 7
		addStepBtn.Parent = topBar
		makeCorner(addStepBtn, 9)
		addStepBtn.MouseButton1Click:Connect(function()
			local opts = {}
			for _, ak in ipairs(macros.ACTION_KINDS) do
				if ak.part and not common.parts.has(ak.part) then continue end
				table.insert(opts, {
					label = ak.label,
					onClick = function()
						table.insert(draft.steps, {kind = ak.kind, arg = ak.defaultArg})
						modalHost:closeTop(true)
						openSelf(true)
					end,
				})
			end
			modalHost:openMenu('add macro action', 'choose an action to append to this macro', opts)
		end)

		local scroll = Instance.new('ScrollingFrame')
		scroll.Position = UDim2.fromOffset(0, 48)
		scroll.Size = UDim2.new(1, 0, 1, -48)
		scroll.BackgroundTransparency = 1
		scroll.BorderSizePixel = 0
		scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		scroll.CanvasSize = UDim2.fromOffset(0, 0)
		scroll.ScrollBarThickness = 5
		scroll.ZIndex = 6
		scroll.Parent = body
		local ll = Instance.new('UIListLayout')
		ll.Padding = UDim.new(0, 8)
		ll.SortOrder = Enum.SortOrder.LayoutOrder
		ll.Parent = scroll

		for idx, st in ipairs(draft.steps) do
			local row = Instance.new('Frame')
			row.LayoutOrder = idx
			row.Size = UDim2.new(1, -8, 0, 44)
			row.BackgroundColor3 = common.color.tile
			row.BorderSizePixel = 0
			row.ZIndex = 7
			row.Parent = scroll
			makeCorner(row, 10)
			makeStroke(row, common.color.stroke, 1, 0.3)

			local badge = Instance.new('TextLabel')
			badge.Position = UDim2.fromOffset(10, 9)
			badge.Size = UDim2.fromOffset(92, 26)
			badge.BackgroundColor3 = common.color.black
			badge.FontFace = common.font.bold
			badge.Text = `{idx}. {tostring(st.kind):upper()}`
			badge.TextColor3 = common.color.white
			badge.TextSize = 11
			badge.ZIndex = 8
			badge.Parent = row
			makeCorner(badge, 6)

			local valBtn = Instance.new('TextButton')
			valBtn.Position = UDim2.fromOffset(112, 6)
			valBtn.Size = UDim2.new(1, -210, 0, 32)
			valBtn.BackgroundColor3 = common.color.bar
			valBtn.AutoButtonColor = false
			valBtn.FontFace = common.font.mono
			valBtn.Text = (#tostring(st.arg or '') > 0) and tostring(st.arg) or '(click to set value)'
			valBtn.TextColor3 = common.color.white
			valBtn.TextSize = 13
			valBtn.TextXAlignment = Enum.TextXAlignment.Left
			valBtn.ZIndex = 8
			valBtn.Parent = row
			makeCorner(valBtn, 7)
			local vp = Instance.new('UIPadding'); vp.PaddingLeft = UDim.new(0, 10); vp.Parent = valBtn
			valBtn.MouseButton1Click:Connect(function()
				modalHost:openTextInput({
					title = `edit {st.kind} value`,
					initial = tostring(st.arg or ''),
					onAccept = function(t) st.arg = t; modalHost:closeTop(true); openSelf(true) end,
				})
			end)

			local delBtn = Instance.new('TextButton')
			delBtn.AnchorPoint = Vector2.new(1, 0.5)
			delBtn.Position = UDim2.new(1, -10, 0.5, 0)
			delBtn.Size = UDim2.fromOffset(74, 30)
			delBtn.BackgroundColor3 = common.color.black
			delBtn.AutoButtonColor = false
			delBtn.FontFace = common.font.bold
			delBtn.Text = 'Remove'
			delBtn.TextColor3 = common.color.red
			delBtn.TextSize = 12
			delBtn.ZIndex = 8
			delBtn.Parent = row
			makeCorner(delBtn, 7)
			delBtn.MouseButton1Click:Connect(function()
				table.remove(draft.steps, idx)
				modalHost:closeTop(true)
				openSelf(true)
			end)
		end
	end

	openSelf(false)
end

return macros