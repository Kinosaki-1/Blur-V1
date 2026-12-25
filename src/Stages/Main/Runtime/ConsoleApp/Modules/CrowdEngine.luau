--[[
  synced audience glowsticks (Tool edition) ! drives every player's Glowstick Tool
  in their inventory/hand with spatial waves (top-down, left-right, diagonal corners +
  reverses), live wave width, and fixture color linking
]]
local players = game:GetService('Players')
local runService = game:GetService('RunService')

local crowd = {}

local shared = nil
local fixtureEngine = nil

crowd.EFFECTS = {
	{id = 'solid',       label = 'Solid'},
	{id = 'sine',        label = 'Sine Wave'},
	{id = 'hold',        label = 'Hold Pulse'},
	{id = 'sweep_td',    label = 'Top -> Down'},
	{id = 'sweep_dt',    label = 'Down -> Top'},
	{id = 'sweep_rl',    label = 'Right -> Left'},
	{id = 'sweep_lr',    label = 'Left -> Right'},
	{id = 'sweep_bl_tr', label = 'BL -> TR Corner'},
	{id = 'sweep_tr_bl', label = 'TR -> BL Corner'},
	{id = 'sweep_tl_br', label = 'TL -> BR Corner'},
	{id = 'sweep_br_tl', label = 'BR -> TL Corner'},
}

local state = {
	enabled = true,
	effect = 'solid',
	colorMode = 'manual',
	color = {0, 210, 255},
	fixtureLink = nil,
	width = 35,
	speed = 1.0,
}

local bandsByPlayer = {}
local phaseClock = 0

local function refreshPlayerTool(plr)
	if not plr or not plr.Parent then return end
	local char = plr.Character
	-- Clean up any legacy welded model if present
	if char then
		local old = char:FindFirstChild('BlurCrowdGlowstick')
		if old then old:Destroy() end
	end
	local bp = plr:FindFirstChildOfClass('Backpack')
	local tool = (char and char:FindFirstChild('Glowstick')) or (bp and bp:FindFirstChild('Glowstick'))
	if not tool and plr == players.LocalPlayer and bp then
		-- Client fallback if ServerHost has not created it yet
		tool = Instance.new('Tool')
		tool.Name = 'Glowstick'
		tool.RequiresHandle = true
		tool.CanBeDropped = false
		tool.ToolTip = 'Synced Crowd Glowstick'
		tool.Grip = CFrame.new(-0.35, 0, 0) * CFrame.Angles(0, 0, math.rad(-90))
		local handle = Instance.new('Part')
		handle.Name = 'Handle'
		handle.Shape = Enum.PartType.Cylinder
		handle.Size = Vector3.new(1.35, 0.18, 0.18)
		handle.Material = Enum.Material.Neon
		handle.Color = Color3.fromRGB(0, 210, 255)
		handle.CanCollide = false
		handle.CanQuery = false
		handle.CanTouch = false
		handle.Massless = true
		handle.CastShadow = false
		handle.Orientation = Vector3.new(0, 0, 90)
		handle.Parent = tool
		local pl = Instance.new('PointLight')
		pl.Name = 'GlowLight'
		pl.Range = 7
		pl.Brightness = 1.2
		pl.Color = Color3.fromRGB(0, 210, 255)
		pl.Parent = handle
		tool.Parent = bp
	end
	local handle = tool and tool:FindFirstChild('Handle')
	if tool and tool:IsA('Tool') then
		tool.Grip = CFrame.new(-0.35, 0, 0) * CFrame.Angles(0, 0, math.rad(-90))
	end
	local light = handle and handle:FindFirstChildOfClass('PointLight')
	local root = (char and char:FindFirstChild('HumanoidRootPart')) or handle
	if handle and handle:IsA('BasePart') then
		bandsByPlayer[plr] = {stick = handle, light = light, root = root, tool = tool}
	end
end

local function hookPlayer(plr)
	task.defer(refreshPlayerTool, plr)
	plr.CharacterAdded:Connect(function()
		task.wait(0.35)
		refreshPlayerTool(plr)
	end)
end

function crowd.getState()
	return state
end

function crowd.applyState(patch, sync)
	if type(patch) == 'table' then
		for k, v in pairs(patch) do
			state[k] = v
		end
	end
	if shared then
		shared.crowdState = state
		shared.emit('crowdChanged', state)
		if sync ~= false then
			shared.sendAction('crowdState', state)
		end
	end
end

local function resolveBaseColors()
	local c1 = Color3.fromRGB(state.color[1] or 0, state.color[2] or 210, state.color[3] or 255)
	local c2 = Color3.new(0.05, 0.05, 0.08)

	if state.colorMode == 'sweepLH' and shared and shared.getSweepColor then
		local l = shared.getSweepColor('L')
		local h = shared.getSweepColor('H')
		c1 = Color3.fromRGB(h[1] or 255, h[2] or 0, h[3] or 0)
		c2 = Color3.fromRGB(l[1] or 255, l[2] or 255, l[3] or 255)
	elseif state.colorMode == 'fixture' and state.fixtureLink and fixtureEngine and fixtureEngine.getUnits then
		local units = fixtureEngine.getUnits(state.fixtureLink, 'main')
		if units and #units > 0 then
			local rSum, gSum, bSum, cnt = 0, 0, 0, 0
			for i = 1, math.min(#units, 12) do
				local u = units[i]
				if u and u.cachedColor then
					rSum += u.cachedColor.R
					gSum += u.cachedColor.G
					bSum += u.cachedColor.B
					cnt += 1
				end
			end
			if cnt > 0 then
				c1 = Color3.new(rSum / cnt, gSum / cnt, bSum / cnt)
			end
		end
	end
	return c1, c2
end

local function stepCrowd(dt)
	local bpm = (shared and shared.getMasterBpm and shared.getMasterBpm()) or 120
	local speed = math.clamp(tonumber(state.speed) or 1, 0.1, 6)
	phaseClock += dt * (bpm / 120) * speed

	local on = (state.enabled ~= false) and not (shared and shared.blackout)
	local cHigh, cLow = resolveBaseColors()
	local eff = state.effect or 'solid'
	local width = math.clamp(tonumber(state.width) or 35, 5, 160)

	local entries = {}
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	for _, plr in ipairs(players:GetPlayers()) do
		local info = bandsByPlayer[plr]
		if not info or not info.stick or not info.stick.Parent then
			refreshPlayerTool(plr)
			info = bandsByPlayer[plr]
		end
		if info and info.stick and info.stick.Parent then
			local char = plr.Character
			local root = (char and char:FindFirstChild('HumanoidRootPart')) or info.root
			local p = root and root:IsA('BasePart') and root.Position or Vector3.zero
			minX = math.min(minX, p.X); maxX = math.max(maxX, p.X)
			minZ = math.min(minZ, p.Z); maxZ = math.max(maxZ, p.Z)
			table.insert(entries, {info = info, pos = p})
		end
	end
	if #entries == 0 then return end

	local spanX = math.max(40, maxX - minX)
	local spanZ = math.max(40, maxZ - minZ)
	local cx = (minX + maxX) * 0.5
	local cz = (minZ + maxZ) * 0.5

	for _, e in ipairs(entries) do
		local info = e.info
		if not on then
			info.stick.Transparency = 0.85
			info.stick.Color = Color3.fromRGB(22, 22, 28)
			if info.light then info.light.Enabled = false end
		else
			local alpha = 1
			if eff == 'solid' then
				alpha = 1
			elseif eff == 'sine' then
				alpha = 0.5 + 0.5 * math.sin(phaseClock * math.pi * 2)
			elseif eff == 'hold' then
				alpha = ((phaseClock % 1) < 0.5) and 1 or 0.08
			else
				local nx = (e.pos.X - cx) / spanX
				local nz = (e.pos.Z - cz) / spanZ
				local proj = 0
				if eff == 'sweep_td' then proj = nz
				elseif eff == 'sweep_dt' then proj = -nz
				elseif eff == 'sweep_rl' then proj = -nx
				elseif eff == 'sweep_lr' then proj = nx
				elseif eff == 'sweep_bl_tr' then proj = (nx - nz) * 0.707
				elseif eff == 'sweep_tr_bl' then proj = (-nx + nz) * 0.707
				elseif eff == 'sweep_tl_br' then proj = (nx + nz) * 0.707
				elseif eff == 'sweep_br_tl' then proj = (-nx - nz) * 0.707
				end
				local sweepPos = ((phaseClock * 0.65) % 1.6) - 0.8
				local halfBand = math.clamp(width / math.max(spanX, spanZ), 0.08, 1.2)
				local dist = math.abs(proj - sweepPos)
				alpha = math.clamp(1 - (dist / halfBand), 0, 1)
				alpha = alpha * alpha * (3 - 2 * alpha)
			end
			local col = cLow:Lerp(cHigh, alpha)
			info.stick.Color = col
			info.stick.Transparency = 0
			if info.light then
				info.light.Enabled = alpha > 0.05
				info.light.Color = col
				info.light.Brightness = 0.6 + alpha * 0.8
			end
		end
	end
end

function crowd.init(sharedMod, fixMod)
	shared = sharedMod
	fixtureEngine = fixMod
	if shared and type(shared.crowdState) == 'table' then
		for k, v in pairs(shared.crowdState) do state[k] = v end
	end
	for _, p in ipairs(players:GetPlayers()) do hookPlayer(p) end
	players.PlayerAdded:Connect(hookPlayer)
	players.PlayerRemoving:Connect(function(p) bandsByPlayer[p] = nil end)
	runService.RenderStepped:Connect(stepCrowd)
end

return crowd
