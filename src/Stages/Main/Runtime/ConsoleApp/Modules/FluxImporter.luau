--[[
  optional on-demand legacy kit importer ! stays totally dormant until you click
  'import legacy kit' in Extras -> About, then converts older rig/show layouts into
  clean 3-page Blur v1 tabs
]]
local fluxImporter = {}

local shared = nil
local common = nil
local fixtureEngine = nil

function fluxImporter.init(sharedMod, commonMod, fxMod)
	shared = sharedMod
	common = commonMod
	fixtureEngine = fxMod
end

function fluxImporter.findFluxRoot()
	local skipNames = {Blur = true, Blur_Persistent = true, Blur_Streamable = true, BlurPools = true, Terrain = true}
	local function search(node, depth)
		if not node or skipNames[node.Name] then return nil, nil end
		local kits = node:FindFirstChild('kits')
		local kit = kits and kits:FindFirstChild('kit')
		if kit and kit:FindFirstChild('preferences') then
			return node, kit
		end
		if depth >= 4 then return nil, nil end
		for _, ch in ipairs(node:GetChildren()) do
			if not ch:IsA('BasePart') and not ch:IsA('Camera') and not skipNames[ch.Name] then
				local r, k = search(ch, depth + 1)
				if r then return r, k end
			end
		end
		return nil, nil
	end
	return search(workspace, 0)
end

local ATTR_MAP = {
	intensity = 'dim',
	dimmer = 'dim',
	['beam intensity'] = 'dim',
	['gobo intensity'] = 'dim',
	strobe = 'shutter',
	movement = 'pan',
}

local function mapAttrName(fluxAttr)
	local a = tostring(fluxAttr or 'dim'):lower()
	return ATTR_MAP[a] or a
end

local function mapFormName(fluxForm)
	local f = tostring(fluxForm or 'sine'):lower()
	if common and common.formList then
		for _, valid in ipairs(common.formList) do
			if valid == f then return valid end
		end
	end
	if f:find('sine') then return 'sine' end
	if f:find('cos') then return 'cosine' end
	if f:find('pwm') then return 'pwm' end
	if f:find('bump') then return 'bump' end
	if f:find('swing') then return 'swing' end
	if f:find('ramp%-') then return 'ramp-' end
	if f:find('ramp') then return 'ramp+' end
	if f:find('rand') then return 'random' end
	return 'sine'
end

local function mapFluxModule(rawModule, resolvedFx)
	local mNum = tonumber(rawModule)
	if mNum == 2 then
		return (resolvedFx == 'laser') and 'flat' or 'cell'
	elseif mNum == 3 then
		return (resolvedFx == 'laser') and 'round' or 'tube'
	elseif type(rawModule) == 'string' and rawModule ~= '' and rawModule ~= '1' then
		return rawModule
	end
	return 'main'
end

local function resolveTargetFixture(fluxFxName)
	if not fixtureEngine or not fixtureEngine.getAvailableFixtures then
		return fluxFxName
	end
	local avail = fixtureEngine.getAvailableFixtures()
	local low = fluxFxName:lower()

	for _, f in ipairs(avail) do
		if f:lower() == low then return f end
	end
	return fluxFxName
end

local function makeModuleSelection(fxName, modName, indices)
	local resolvedMod = modName or 'main'
	if fixtureEngine and fixtureEngine.getModulesForFixture then
		local validMods = fixtureEngine.getModulesForFixture(fxName)
		if #validMods > 0 and not table.find(validMods, resolvedMod) then
			if resolvedMod == 'tube' and table.find(validMods, 'round') then
				resolvedMod = 'round'
			elseif resolvedMod ~= 'main' and table.find(validMods, 'cell') then
				resolvedMod = 'cell'
			else
				resolvedMod = validMods[1]
			end
		end
	end
	if type(indices) == 'table' and #indices > 0 then
		return {{fixture = fxName, module = resolvedMod, all = false, indices = indices}}
	end
	return {{fixture = fxName, module = resolvedMod, all = true}}
end

local function extractFluxIndices(rawGrp)
	if type(rawGrp) ~= 'table' then return nil end
	local meta = type(rawGrp.meta) == 'table' and rawGrp.meta or rawGrp
	local list = {}
	local seen = {}
	for _, item in ipairs(meta) do
		local idx = (type(item) == 'table') and tonumber(item[1]) or tonumber(item)
		if idx and not seen[idx] then
			seen[idx] = true
			table.insert(list, idx)
		end
	end
	if #list > 0 then return list end
	return nil
end

local function readLiveFluxPoolNames(kit, fluxFx, poolName)
	local names = {}
	local mainBoard = kit and kit:FindFirstChild('guis')
		and kit.guis:FindFirstChild('panel')
		and kit.guis.panel:FindFirstChild('gui')
		and kit.guis.panel.gui:FindFirstChild('board')
		and kit.guis.panel.gui.board:FindFirstChild('main')
	local fxFrame = mainBoard and mainBoard:FindFirstChild(fluxFx)
	local poolFrame = fxFrame and fxFrame:FindFirstChild('pools')
		and fxFrame.pools:FindFirstChild('editables')
		and fxFrame.pools.editables:FindFirstChild(poolName)
	local scroll = poolFrame and poolFrame:FindFirstChild('scroll')
	if not scroll then return names end

	local skip = {add = true, create = true, ['+'] = true, ui = true, grid = true}
	for _, ch in ipairs(scroll:GetChildren()) do
		if (ch:IsA('TextButton') or ch:IsA('ImageButton') or ch:IsA('Frame')) and not skip[ch.Name:lower()] then
			local lbl = ch:FindFirstChild('label') or ch:FindFirstChildOfClass('TextLabel')
			local txt = lbl and lbl.Text or ch.Name
			if type(txt) == 'string' and #txt:gsub('%s+', '') > 0 and not skip[txt:lower()] then
				table.insert(names, txt)
			end
		end
	end
	return names
end

local function mergeFixtureSubDict(baseTbl, savedTbl)
	local merged = {}
	if type(baseTbl) == 'table' then
		for k, v in pairs(baseTbl) do merged[k] = v end
	end
	if type(savedTbl) == 'table' then
		for k, v in pairs(savedTbl) do merged[k] = v end
	end
	return merged
end

function fluxImporter.scan()
	local root, kit = fluxImporter.findFluxRoot()
	if not root or not kit then
		return {found = false}
	end

	local prefs = kit:FindFirstChild('preferences')
	local optionsTbl, presetsTbl = {}, {}
	if prefs then
		local optMod = prefs:FindFirstChild('options')
		if optMod and optMod:IsA('ModuleScript') then
			local ok, res = pcall(require, optMod)
			if ok and type(res) == 'table' then optionsTbl = res end
		end
		local preMod = prefs:FindFirstChild('presets')
		if preMod and preMod:IsA('ModuleScript') then
			local ok, res = pcall(require, preMod)
			if ok and type(res) == 'table' then presetsTbl = res end
		end
	end

	local showName = (optionsTbl[2] and optionsTbl[2].name) or 'show'
	local serverBuckets = {}
	if shared and shared.remotes and shared.remotes:FindFirstChild('ShowStore') then
		local ok, res = pcall(function()
			return shared.remotes.ShowStore:InvokeServer('inspectFlux', showName)
		end)
		if ok and type(res) == 'table' and res.ok and type(res.data) == 'table' then
			serverBuckets = res.data.buckets or {}
		end
	end

	local faderDict = type(presetsTbl[1]) == 'table' and presetsTbl[1] or {}
	local macroDict = type(presetsTbl[2]) == 'table' and presetsTbl[2] or {}
	local effectDict = type(presetsTbl[3]) == 'table' and presetsTbl[3] or {}

	local fxSeen = {}
	local fixtureList = {}
	local function addFx(name)
		if type(name) ~= 'string' or name == '' or fxSeen[name] then return end
		fxSeen[name] = true
		table.insert(fixtureList, name)
	end

	local fluxFixtures = kit:FindFirstChild('fixtures')
	local fluxMain = fluxFixtures and fluxFixtures:FindFirstChild('main')
	if fluxMain then
		for _, ch in ipairs(fluxMain:GetChildren()) do
			addFx(ch.Name)
		end
	end
	for k in pairs(effectDict) do addFx(k) end
	for k in pairs(macroDict) do addFx(k) end
	for k in pairs(faderDict) do addFx(k) end
	for _, bKey in {'groups', 'effects', 'macros', 'positions', 'faders'} do
		if type(serverBuckets[bKey]) == 'table' then
			for k in pairs(serverBuckets[bKey]) do addFx(k) end
		end
	end
	table.sort(fixtureList)

	local effectCount, macroCount, faderCount, groupCount = 0, 0, 0, 0
	for _, fx in ipairs(fixtureList) do
		local effs = mergeFixtureSubDict(effectDict[fx], serverBuckets.effects and serverBuckets.effects[fx])
		for _, ed in pairs(effs) do
			if type(ed) == 'table' and not ed.hide then effectCount += 1 end
		end

		local macs = mergeFixtureSubDict(macroDict[fx], serverBuckets.macros and serverBuckets.macros[fx])
		for _, md in pairs(macs) do
			local inner = (type(md) == 'table' and type(md[2]) == 'table' and type(md[2].meta) == 'table') and md[2] or md
			if type(inner) == 'table' and not inner.hide then macroCount += 1 end
		end

		local fads = faderDict[fx]
		if type(fads) == 'table' and type(fads.presets) == 'table' then
			for _ in pairs(fads.presets) do faderCount += 1 end
		end

		local dsGrps = type(serverBuckets.groups) == 'table' and serverBuckets.groups[fx] or nil
		local grpSeen = {}
		if not (type(dsGrps) == 'table' and type(dsGrps['all 1']) == 'table' and dsGrps['all 1'].hide == true) then
			grpSeen['all 1'] = true
			groupCount += 1
		end
		if type(dsGrps) == 'table' then
			for gn, gd in pairs(dsGrps) do
				if not grpSeen[gn] and not (type(gd) == 'table' and gd.hide == true) then
					grpSeen[gn] = true
					groupCount += 1
				end
			end
		end
		for _, gn in ipairs(readLiveFluxPoolNames(kit, fx, 'groups')) do
			if not grpSeen[gn] then grpSeen[gn] = true; groupCount += 1 end
		end
	end

	local dsKbCount = 0
	if type(serverBuckets.keybinds) == 'table' then
		for _, kbTbl in pairs(serverBuckets.keybinds) do
			if type(kbTbl) == 'table' then
				if type(kbTbl.key) == 'string' then
					dsKbCount += 1
				else
					for _, bindObj in pairs(kbTbl) do
						if type(bindObj) == 'table' then dsKbCount += 1 end
					end
				end
			end
		end
	end

	return {
		found = true,
		fluxRoot = root,
		kit = kit,
		showName = showName,
		fixtures = fixtureList,
		faderDict = faderDict,
		macroDict = macroDict,
		effectDict = effectDict,
		buckets = serverBuckets,
		counts = {
			fixtures = #fixtureList,
			groups = groupCount,
			effects = effectCount,
			macros = macroCount,
			faders = faderCount,
			dsKeybinds = dsKbCount,
		},
	}
end

local SPEED_SLOT_MAP = {
	dim = 'Dim Spd',
	intensity = 'Dim Spd',
	movement = 'Move Spd',
	move = 'Move Spd',
	spin = 'Move Spd',
	color = 'Color Spd',
	strobe = 'Strobe Spd',
	shutter = 'Strobe Spd',
	iris = 'Iris Spd',
}

local function resolveFluxSpeedBinding(rawSpeed, speedWinName)
	local numSpd = tonumber(rawSpeed)
	if numSpd ~= nil then
		return math.max(0, numSpd), true
	end
	local spdKey = tostring(rawSpeed or 'dim'):lower()
	local spdSlot = SPEED_SLOT_MAP[spdKey] or 'Dim Spd'
	return shared.makeSlotPath(speedWinName, spdSlot), true
end

local function resolveFluxRangeEndpoint(rawVal, colWinName)
	local num = tonumber(rawVal)
	if num ~= nil then return num end
	local tok = tostring(rawVal or ''):lower()
	local lhSide, chan = tok:match('^([lh])%s+(red|green|blue)$')
	if not lhSide then
		if tok == 'l red' or tok == 'l green' or tok == 'l blue' then
			lhSide, chan = 'l', tok:sub(3)
		elseif tok == 'h red' or tok == 'h green' or tok == 'h blue' then
			lhSide, chan = 'h', tok:sub(3)
		end
	end
	if lhSide and chan then
		local slotName = (lhSide == 'l') and 'L' or 'H'
		return '.../sweep/' .. slotName .. '#' .. string.sub(chan, 1, 1)
	end
	return nil
end

local function convertFluxEffect(effName, rawDef, targetFxName, speedWinName, colWinName)
	local layers = {}
	local meta = type(rawDef) == 'table' and type(rawDef.meta) == 'table' and rawDef.meta or {}
	local primarySel = makeModuleSelection(targetFxName, 'main')

	for li, lRaw in ipairs(meta) do
		if type(lRaw) == 'table' then
			local attr = mapAttrName(lRaw.attribute)
			local lh = type(lRaw.lh) == 'table' and lRaw.lh or {0, 100}
			local ph = type(lRaw.phase) == 'table' and lRaw.phase or {0, 360}
			local rangeTag = tostring(lRaw.range or 'full'):lower()
			local isRel = (rangeTag ~= 'full' and rangeTag ~= 'extended' and rangeTag ~= 'parallel')
			local bpmVal, bpmCustom = resolveFluxSpeedBinding(lRaw.speed, speedWinName)
			local layerMod = mapFluxModule(lRaw.module, targetFxName)
			local layerSel = makeModuleSelection(targetFxName, layerMod)
			if li == 1 then
				primarySel = layerSel
			end

			table.insert(layers, {
				attribute = attr,
				form = mapFormName(lRaw.form),
				scale = isRel and 'relative' or 'absolute',
				rangeFrom = resolveFluxRangeEndpoint(lh[1], colWinName) or 0,
				rangeTo = resolveFluxRangeEndpoint(lh[2], colWinName) or 100,
				phaseFrom = tonumber(ph[1]) or 0,
				phaseTo = tonumber(ph[2]) or 360,
				groups = tonumber(lRaw.groups) or nil,
				blocks = tonumber(lRaw.blocks) or nil,
				wings = tonumber(lRaw.wings) or nil,
				bounce = lRaw.bounce == true,
				direction = (lRaw.direction == -1 or lRaw.invert == true) and -1 or 1,
				bpm = bpmVal,
				bpmCustom = bpmCustom,
				group = (layerMod ~= 'main') and layerSel or nil,
				fade = lRaw.blend and math.clamp(tonumber(lRaw.blend) / 360, 0.05, 1.5) or 0.25,
				revert = true,
			})
		end
	end

	return {
		name = effName,
		triggerMode = 'toggle',
		selections = primarySel,
		layers = layers,
	}
end

local function convertFluxMacro(macroName, rawDef, targetFxName, tabName)
	local innerDef = (type(rawDef) == 'table' and type(rawDef[2]) == 'table' and type(rawDef[2].meta) == 'table') and rawDef[2] or rawDef
	local entries = {}
	local meta = type(innerDef) == 'table' and type(innerDef.meta) == 'table' and innerDef.meta or {}
	local prevDelay = 0
	local primarySel = makeModuleSelection(targetFxName, 'main')
	local firstSelSet = false

	local function pushAction(act)
		if type(act) ~= 'table' then return end
		local hasAttr = act.attribute ~= nil or (type(act.points) == 'table' and #act.points > 0)
		local hasEff = type(act.effect) == 'table' and act.effect[1] ~= nil
		if not hasAttr and not hasEff then return end

		local rawDelay = tonumber(act.delay)
		if not rawDelay and tostring(act.delay) == 'fade' then
			rawDelay = prevDelay + 0.25
		end
		local waitDelta = 0
		if rawDelay then
			waitDelta = math.max(0, rawDelay - prevDelay)
			prevDelay = math.max(prevDelay, rawDelay)
		end

		local targetMod = mapFluxModule(act.module, targetFxName)
		local entry = {
			wait = waitDelta,
			preferredTab = tabName,
		}

		if hasEff then
			entry.effect = {tostring(act.effect[1]), tostring(act.effect[2] or 'on'):lower()}
		end

		if hasAttr then
			local attr = mapAttrName(act.attribute or 'dim')
			local pts = type(act.points) == 'table' and act.points or nil
			local p1 = pts and tonumber(pts[1]) or nil
			local p2 = pts and tonumber(pts[2]) or nil
			local targetVal = p2 or p1 or 100
			local fromVal = (p1 and p2) and p1 or nil

			local isSnap = (tostring(act.speed or '') == 'snap') or (tonumber(act.speed) and tonumber(act.speed) >= 90)
			local atk = isSnap and 0.02 or 0.14
			local dcy = isSnap and 0.14 or 0.22

			entry.attribute = attr
			entry.rangeFrom = fromVal
			entry.rangeTo = targetVal
			entry.attack = atk
			entry.dwell = 0.12
			entry.decay = dcy
		end

		local selIndices = nil
		if type(act.selection) == 'table' and #act.selection > 0 then
			selIndices = {}
			for _, idNum in ipairs(act.selection) do
				if tonumber(idNum) then table.insert(selIndices, tonumber(idNum)) end
			end
		end
		local actSel = makeModuleSelection(targetFxName, targetMod, selIndices)
		if not firstSelSet then
			firstSelSet = true
			primarySel = actSel
		end
		if targetMod ~= 'main' or (selIndices and #selIndices > 0) then
			entry.group = actSel
		end

		table.insert(entries, entry)
	end

	for _, stepGroup in ipairs(meta) do
		if type(stepGroup) == 'table' then
			if stepGroup[1] ~= nil then
				for _, subAct in ipairs(stepGroup) do
					pushAction(subAct)
				end
			else
				pushAction(stepGroup)
			end
		end
	end

	return {
		name = macroName,
		selections = primarySel,
		entries = entries,
	}
end

function fluxImporter.runImport()
	if not shared or not shared.showfile then
		return false, 'Showfile is not loaded yet.'
	end
	local report = fluxImporter.scan()
	if not report.found then
		return false, 'No legacy Flux kit found in Workspace.'
	end

	local sf = shared.showfile
	sf.tabs = sf.tabs or {}
	sf.tabsOrder = sf.tabsOrder or {}
	if type(sf.keybindPalettes) == 'table' then
		sf.keybindPalettes['Flux Imported'] = nil
	end
	local importedTabs = 0
	local importedGroups = 0
	local importedEffects = 0
	local importedMacros = 0
	local firstTabName = nil

	local paletteColors = {
		{name = 'White', rgb = {255, 255, 255}},
		{name = 'Warm', rgb = {255, 214, 170}},
		{name = 'Red', rgb = {255, 35, 35}},
		{name = 'Amber', rgb = {255, 130, 0}},
		{name = 'Yellow', rgb = {255, 230, 0}},
		{name = 'Lime', rgb = {140, 255, 0}},
		{name = 'Green', rgb = {0, 235, 70}},
		{name = 'Cyan', rgb = {0, 235, 255}},
		{name = 'Sky', rgb = {45, 145, 255}},
		{name = 'Blue', rgb = {30, 55, 255}},
		{name = 'Purple', rgb = {165, 40, 255}},
		{name = 'Magenta', rgb = {255, 0, 170}},
	}

	local function poolSlotKey(idx, w)
		local r = math.floor(idx / w) + 1
		local c = (idx % w) + 1
		return `{r},{c}`
	end

	for _, fluxFx in ipairs(report.fixtures) do
		local resolvedFx = resolveTargetFixture(fluxFx)
		local tabName = fluxFx
		if not sf.tabs[tabName] then
			table.insert(sf.tabsOrder, tabName)
		end
		if not firstTabName then firstTabName = tabName end

		local uidPrefix = 'flx_' .. fluxFx:gsub('%W+', '_')
		local p1WinName = fluxFx .. ' masters'
		local speedWinName = fluxFx .. ' speeds'
		local colWinName = fluxFx .. ' colors'
		local lowerFx = fluxFx:lower()
		local allSel = makeModuleSelection(resolvedFx, 'main')

		local grpSlots = {}
		local grpEntries = {}
		local grpSeen = {}
		local dsGrps = type(report.buckets.groups) == 'table' and report.buckets.groups[fluxFx] or nil
		local allOneRec = type(dsGrps) == 'table' and dsGrps['all 1'] or nil
		if not (type(allOneRec) == 'table' and allOneRec.hide == true) then
			grpSeen['all 1'] = true
			table.insert(grpEntries, {name = 'all 1', indices = extractFluxIndices(allOneRec), order = 0})
		end
		if type(dsGrps) == 'table' then
			for gName, gRaw in pairs(dsGrps) do
				if not grpSeen[gName] and not (type(gRaw) == 'table' and gRaw.hide == true) then
					grpSeen[gName] = true
					table.insert(grpEntries, {name = gName, indices = extractFluxIndices(gRaw), order = 1})
				end
			end
		end
		for _, gName in ipairs(readLiveFluxPoolNames(report.kit, fluxFx, 'groups')) do
			if not grpSeen[gName] then
				grpSeen[gName] = true
				table.insert(grpEntries, {name = gName, indices = nil, order = 2})
			end
		end
		table.sort(grpEntries, function(a, b)
			if a.order ~= b.order then return a.order < b.order end
			return a.name < b.name
		end)
		for idx, ge in ipairs(grpEntries) do
			grpSlots[poolSlotKey(idx, 5)] = {
				name = ge.name,
				selections = makeModuleSelection(resolvedFx, 'main', ge.indices),
			}
			importedGroups += 1
		end

		local intSlots = {}
		for idx, pct in ipairs({100, 75, 50, 25, 10, 0}) do
			intSlots[poolSlotKey(idx, 5)] = {name = `{pct}%`, value = pct}
		end

		local posSlots = {}
		local dsPos = type(report.buckets.positions) == 'table' and report.buckets.positions[fluxFx] or nil
		if type(dsPos) == 'table' then
			local posNames = {}
			for pName in pairs(dsPos) do table.insert(posNames, pName) end
			table.sort(posNames)
			for idx, pName in ipairs(posNames) do
				local pVal = dsPos[pName]
				posSlots[poolSlotKey(idx, 5)] = {
					name = pName,
					fade = 0.5,
					selections = allSel,
					positions = type(pVal) == 'table' and pVal or {},
				}
			end
		end
		local posWin = {
			id = uidPrefix .. '_pos', kind = 'position', name = 'positions', x = 0, y = 4, w = 5, h = 4,
			slots = posSlots,
		}

		local isGoboFx = (lowerFx:find('profile') ~= nil or lowerFx:find('spot') ~= nil or lowerFx:find('beam') ~= nil)
		local centerBotWin
		if isGoboFx then
			local gSlots = {[poolSlotKey(1, 5)] = {name = 'Open', gobo = 0}}
			for gi = 1, 7 do
				local gp = common and common.goboPresets and common.goboPresets[gi]
				gSlots[poolSlotKey(gi + 1, 5)] = {name = (gp and gp.name) or ('Gobo ' .. gi), gobo = gi}
			end
			centerBotWin = {id = uidPrefix .. '_gobo', kind = 'gobo', name = 'gobos', x = 5, y = 3, w = 5, h = 5, slots = gSlots}
		else
			local irisSlots = {}
			for idx, pct in ipairs({100, 75, 50, 25, 10}) do
				irisSlots[poolSlotKey(idx, 5)] = {name = `{pct}%`, value = pct}
			end
			centerBotWin = {id = uidPrefix .. '_iris', kind = 'iris', name = 'iris', x = 5, y = 3, w = 5, h = 5, slots = irisSlots}
		end

		local savedFaders = type(report.buckets.faders) == 'table' and report.buckets.faders[fluxFx] or nil
		local baseFaders = report.faderDict[fluxFx] and report.faderDict[fluxFx].presets or {}
		local preFaders = mergeFixtureSubDict(baseFaders, type(savedFaders) == 'table' and (savedFaders.presets or savedFaders) or nil)
		local speedDefs = {
			{name = 'Dim Spd', from = 20, to = 600, master = 'none', val = tonumber(preFaders.dim) or 120},
			{name = 'Move Spd', from = 10, to = 300, master = 'none', val = tonumber(preFaders.movement) or 50},
			{name = 'Color Spd', from = 20, to = 600, master = 'none', val = tonumber(preFaders.color) or 120},
			{name = 'Strobe Spd', from = 20, to = 600, master = 'none', val = tonumber(preFaders.strobe) or 300},
			{name = 'Iris Spd', from = 20, to = 400, master = 'none', val = tonumber(preFaders.iris) or 120},
			{name = 'Grand', from = 0, to = 100, master = 'grand', val = 100},
		}

		local p1FaderId = uidPrefix .. '_p1fad'
		local p2FaderId = uidPrefix .. '_p2fad'
		local p1FaderSlots = {}
		local p2FaderSlots = {}
		for ci, fd in ipairs(speedDefs) do
			local sk = tostring(ci)
			p1FaderSlots[sk] = {
				name = fd.name, from = fd.from, to = fd.to, integer = true, master = fd.master, value = fd.val,
				syncTarget = (fd.master == 'none') and shared.makeSlotPath(speedWinName, fd.name) or nil,
			}
			shared.faderValues[`{p1FaderId}:{sk}`] = fd.val

			p2FaderSlots[sk] = {
				name = fd.name, from = fd.from, to = fd.to, integer = true, master = fd.master, value = fd.val,
				syncTarget = (fd.master == 'none') and shared.makeSlotPath(p1WinName, fd.name) or nil,
			}
			shared.faderValues[`{p2FaderId}:{sk}`] = fd.val
		end

		local effSlots = {}
		local effNameToSlotKey = {}
		local fxEffs = mergeFixtureSubDict(report.effectDict[fluxFx], type(report.buckets.effects) == 'table' and report.buckets.effects[fluxFx] or nil)
		local effNames = {}
		for eName, eDef in pairs(fxEffs) do
			if type(eDef) == 'table' and not eDef.hide then table.insert(effNames, eName) end
		end
		table.sort(effNames)
		local effPlaced = 0
		for _, eName in ipairs(effNames) do
			local converted = convertFluxEffect(eName, fxEffs[eName], resolvedFx, speedWinName, colWinName)
			if #converted.layers > 0 then
				effPlaced += 1
				local sk = poolSlotKey(effPlaced, 10)
				effSlots[sk] = converted
				effNameToSlotKey[eName:lower()] = `{uidPrefix}_eff:{sk}`
				importedEffects += 1
			end
		end

		local macroSlots = {}
		local macNameToSlotKey = {}
		local fxMacros = mergeFixtureSubDict(report.macroDict[fluxFx], type(report.buckets.macros) == 'table' and report.buckets.macros[fluxFx] or nil)
		local macNames = {}
		for mName, mDef in pairs(fxMacros) do
			local inner = (type(mDef) == 'table' and type(mDef[2]) == 'table' and type(mDef[2].meta) == 'table') and mDef[2] or mDef
			if type(inner) == 'table' and not inner.hide then table.insert(macNames, mName) end
		end
		table.sort(macNames)
		local macPlaced = 0
		for _, mName in ipairs(macNames) do
			local converted = convertFluxMacro(mName, fxMacros[mName], resolvedFx, tabName)
			if #converted.entries > 0 then
				macPlaced += 1
				local sk = poolSlotKey(macPlaced, 10)
				macroSlots[sk] = converted
				macNameToSlotKey[mName:lower()] = `{uidPrefix}_stp:{sk}`
				importedMacros += 1
			end
		end

		local grpNameToSlotKey = {}
		for sk, gs in pairs(grpSlots) do
			if type(gs) == 'table' and gs.name then
				grpNameToSlotKey[gs.name:lower()] = `{uidPrefix}_grp:{sk}`
			end
		end
		local posNameToSlotKey = {}
		for sk, ps in pairs(posSlots) do
			if type(ps) == 'table' and ps.name then
				posNameToSlotKey[ps.name:lower()] = `{uidPrefix}_pos:{sk}`
			end
		end

		local fxKbs = type(report.buckets.keybinds) == 'table' and report.buckets.keybinds[fluxFx] or nil
		if type(fxKbs) == 'table' then
			sf.keybindPalettes = sf.keybindPalettes or {}
			local pal = sf.keybindPalettes['Flux Imported'] or {}
			for bindName, bindDef in pairs(fxKbs) do
				if type(bindDef) == 'table' and type(bindDef.key) == 'string' and bindDef.key ~= 'Unknown' and type(bindDef.layers) == 'table' then
					local layer1 = bindDef.layers[1]
					if type(layer1) == 'table' then
						local fn = tostring(layer1['function'] or ''):lower()
						local args = type(layer1.arguments) == 'table' and layer1.arguments or {}
						local arg1 = tostring(args[1] or ''):lower()
						if fn == 'effect' and effNameToSlotKey[arg1] then
							local mode = tostring(args[2] or 'toggle'):lower()
							pal[bindDef.key] = {
								action = 'effect',
								target = effNameToSlotKey[arg1],
								targetLabel = tostring(args[1]),
								category = fluxFx,
								verb = mode,
								triggerMode = (mode == 'hold' or mode == 'flash' or mode == 'on' or mode == 'off' or mode == 'fade') and mode or 'toggle',
							}
						elseif fn == 'macro' and macNameToSlotKey[arg1] then
							pal[bindDef.key] = {action = 'step', target = macNameToSlotKey[arg1], targetLabel = tostring(args[1]), category = fluxFx, verb = 'run'}
						elseif fn == 'position' and posNameToSlotKey[arg1] then
							pal[bindDef.key] = {action = 'position', target = posNameToSlotKey[arg1], targetLabel = tostring(args[1]), category = fluxFx, verb = 'recall'}
						elseif fn == 'group' and grpNameToSlotKey[arg1] then
							pal[bindDef.key] = {action = 'group', target = grpNameToSlotKey[arg1], targetLabel = tostring(args[1]), category = fluxFx, verb = 'select'}
						end
					end
				end
			end
			if next(pal) ~= nil then
				sf.keybindPalettes['Flux Imported'] = pal
			end
		end

		local colSlots = {}
		for idx, cDef in ipairs(paletteColors) do
			colSlots[poolSlotKey(idx, 8)] = {name = cDef.name, colors = {cDef.rgb}, mode = 'all'}
		end
		colSlots[poolSlotKey(#paletteColors + 1, 8)] = {name = 'Red/Blue EO', colors = {{255, 35, 35}, {30, 55, 255}}, mode = 'odd/even'}
		colSlots[poolSlotKey(#paletteColors + 2, 8)] = {name = 'Cyan/Mag EO', colors = {{0, 235, 255}, {255, 0, 170}}, mode = 'odd/even'}
		colSlots[poolSlotKey(#paletteColors + 3, 8)] = {name = 'Sweep L', colors = {{255, 255, 255}}, mode = 'all'}
		colSlots[poolSlotKey(#paletteColors + 4, 8)] = {name = 'Sweep H', colors = {{255, 0, 0}}, mode = 'all'}

		local p3FaderId = uidPrefix .. '_p3fad'
		local p3FaderSlots = {
			['1'] = {name = 'Grand', from = 0, to = 100, integer = true, master = 'grand', value = 100},
			['2'] = {name = 'BPM', from = 40, to = 240, integer = true, master = 'bpm', value = 120},
			['3'] = {name = 'Color Spd', from = 20, to = 600, integer = true, master = 'none', value = tonumber(preFaders.color) or 120, syncTarget = shared.makeSlotPath(speedWinName, 'Color Spd')},
			['4'] = {name = 'Dim Spd', from = 20, to = 600, integer = true, master = 'none', value = tonumber(preFaders.dim) or 120, syncTarget = shared.makeSlotPath(speedWinName, 'Dim Spd')},
		}

		sf.tabs[tabName] = {
			name = tabName,
			pages = {
				[1] = {
					name = 'main',
					windows = {
						{id = uidPrefix .. '_grp', kind = 'group', name = 'groups', x = 0, y = 0, w = 5, h = 4, slots = grpSlots},
						posWin,
						{id = uidPrefix .. '_int', kind = 'intensity', name = 'intensity', x = 5, y = 0, w = 5, h = 3, slots = intSlots},
						centerBotWin,
						{id = p1FaderId, kind = 'fader', name = p1WinName, x = 10, y = 0, w = 6, h = 8, slots = p1FaderSlots},
					},
				},
				[2] = {
					name = 'fx & macros',
					windows = {
						{id = uidPrefix .. '_eff', kind = 'effect', name = 'effects', x = 0, y = 0, w = 10, h = 5, slots = effSlots},
						{id = uidPrefix .. '_stp', kind = 'step', name = 'macros', x = 0, y = 5, w = 10, h = 3, slots = macroSlots},
						{id = p2FaderId, kind = 'fader', name = speedWinName, x = 10, y = 0, w = 6, h = 8, slots = p2FaderSlots},
					},
				},
				[3] = {
					name = 'color & spectrum',
					windows = {
						{id = uidPrefix .. '_spec', kind = 'spectrum', name = 'spectrum', x = 0, y = 0, w = 8, h = 8},
						{id = uidPrefix .. '_col', kind = 'color', name = colWinName, x = 8, y = 0, w = 8, h = 4, slots = colSlots},
						{id = p3FaderId, kind = 'fader', name = 'color & bpm', x = 8, y = 4, w = 8, h = 4, slots = p3FaderSlots},
					},
				},
			},
		}
		importedTabs += 1
	end

	if firstTabName then
		sf.activeTab = firstTabName
		sf.activePage = 1
	end
	shared.commitShowfile()
	return true, string.format(
		'Imported %d fixture tabs (%d groups, %d effects, %d macros) with linked speed faders.\nMove your models into Blur.Stages.Main.Rig and delete the Flux kit.',
		importedTabs, importedGroups, importedEffects, importedMacros
	)
end

function fluxImporter.openImportModal(modalHost, ctrl)
	local scan = fluxImporter.scan()
	local modal = modalHost:openCustom({
		title = 'Flux v4 Importer',
		subtitle = 'Convert present Flux fixtures, groups, effects, macros & faders',
		width = 680,
		height = 380,
		actions = {{kind = 'close'}},
	})

	local body = modal.body
	local card = Instance.new('Frame')
	card.Position = UDim2.fromOffset(0, 6)
	card.Size = UDim2.new(1, 0, 1, -12)
	card.BackgroundColor3 = common.color.tile
	card.BorderSizePixel = 0
	card.ZIndex = 6
	card.Parent = body
	local cr = Instance.new('UICorner')
	cr.CornerRadius = UDim.new(0, 14)
	cr.Parent = card
	local st = Instance.new('UIStroke')
	st.Color = common.color.stroke
	st.Thickness = 2
	st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	st.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	st.Parent = card

	local infoLbl = Instance.new('TextLabel')
	infoLbl.Position = UDim2.fromOffset(20, 18)
	infoLbl.Size = UDim2.new(1, -40, 1, -96)
	infoLbl.BackgroundTransparency = 1
	infoLbl.FontFace = common.font.regular
	infoLbl.TextColor3 = common.color.textSoft
	infoLbl.TextSize = 15
	infoLbl.TextWrapped = true
	infoLbl.TextXAlignment = Enum.TextXAlignment.Left
	infoLbl.TextYAlignment = Enum.TextYAlignment.Top
	infoLbl.ZIndex = 7
	infoLbl.Parent = card

	if not scan.found then
		infoLbl.Text = 'No legacy Flux kit found in Workspace.\n\nTo migrate a Flux showfile: place your Flux kit in Workspace alongside Blur v1, start the game, and click Import here.'
		return
	end

	infoLbl.Text = table.concat({
		'Detected Flux Kit: ' .. tostring(scan.fluxRoot and scan.fluxRoot.Name or 'flux kit'),
		string.format('Fixtures: %d   |   Groups: %d   |   Effects: %d   |   Macros: %d   |   Faders: %d',
			scan.counts.fixtures, scan.counts.groups or 0, scan.counts.effects, scan.counts.macros, scan.counts.faders),
		'',
		'Each fixture tab gets 3 Blur pages (no extra dummy groups/macros invented):',
		'  • Page 1 (Main): Present Flux Groups, Intensity, Positions / Gobos or Iris, Linked Masters',
		'  • Page 2 (FX & Macros): Effect Pool + Macros (with Effect triggers) + Linked Speed Faders',
		'  • Page 3 (Color & Spectrum): Spectrum Wheel + Color Palette + Color Speeds',
	}, '\n')

	local runBtn = Instance.new('TextButton')
	runBtn.AnchorPoint = Vector2.new(1, 1)
	runBtn.Position = UDim2.new(1, -20, 1, -18)
	runBtn.Size = UDim2.fromOffset(220, 44)
	runBtn.BackgroundColor3 = common.color.white
	runBtn.AutoButtonColor = false
	runBtn.FontFace = common.font.bold
	runBtn.Text = 'Import All Fixtures'
	runBtn.TextColor3 = common.color.black
	runBtn.TextSize = 15
	runBtn.ZIndex = 8
	runBtn.Parent = card
	local bcr = Instance.new('UICorner')
	bcr.CornerRadius = UDim.new(0, 10)
	bcr.Parent = runBtn

	runBtn.MouseButton1Click:Connect(function()
		local ok, msg = fluxImporter.runImport()
		modalHost:closeTop(true)
		if ctrl and ctrl.refresh then ctrl.refresh() end
		modalHost:openAlert(ok and 'Flux Import Complete' or 'Flux Import Failed', msg)
	end)
end

return fluxImporter
