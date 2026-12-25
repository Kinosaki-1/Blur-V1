--[[
  auto-discovering light batcher for pixel SpotLight groups ! scans Rig.main for any
  fixture whose use.pixels groups contain SpotLights (2+ per group) and consolidates
  each qualifying group into one follower SpotLight so huge stages stay smooth;
  if use/pixels is missing or renamed, or has no SpotLights, Reducer skips it safely.
  toggleable on/off anytime from the About bar (on by default)
]]
local runService = game:GetService('RunService')

local reducer = {}

local leaderToGroup = {}
local dirtyGroups = {}
local allGroups = {}
local stepConn = nil
local enabled = true
local activeKitFolder = nil
local activeFixtureEngine = nil

local function cleanupStaleHosts(mainFolder, restoreLeaders)
	if not mainFolder then return end
	for _, desc in mainFolder:GetDescendants() do
		if desc:IsA('BasePart') and string.sub(desc.Name, 1, 12) == 'ReducerHost_' then
			desc:Destroy()
		elseif desc:IsA('Light') and desc:GetAttribute('ReducerLeader') == true then
			desc:SetAttribute('ReducerLeader', nil)
			if restoreLeaders then
				desc.Enabled = (desc.Brightness > 0.001)
			end
		end
	end
end

local function computeLocalBounds(anchorPart, leaders)
	local invCf = anchorPart.CFrame:Inverse()
	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge

	for _, lt in leaders do
		local p = lt.Parent
		if p and p:IsA('BasePart') then
			local relPos = invCf:PointToObjectSpace(p.Position)
			local hs = p.Size * 0.5
			minX = math.min(minX, relPos.X - hs.X)
			minY = math.min(minY, relPos.Y - hs.Y)
			minZ = math.min(minZ, relPos.Z - hs.Z)
			maxX = math.max(maxX, relPos.X + hs.X)
			maxY = math.max(maxY, relPos.Y + hs.Y)
			maxZ = math.max(maxZ, relPos.Z + hs.Z)
		end
	end

	if minX == math.huge then
		return Vector3.new(-0.25, -0.25, -0.25), Vector3.new(0.25, 0.25, 0.25)
	end
	return Vector3.new(minX, minY, minZ), Vector3.new(maxX, maxY, maxZ)
end

local function createAlignedHostPart(sourceContainer, leaders, groupLabel)
	local anchorPart = nil
	local leaderFace = Enum.NormalId.Front
	for _, lt in leaders do
		if lt.Parent and lt.Parent:IsA('BasePart') then
			anchorPart = lt.Parent
			leaderFace = lt.Face
			break
		end
	end
	if not anchorPart then return nil, leaderFace end

	local minB, maxB = computeLocalBounds(anchorPart, leaders)
	local size = maxB - minB
	local center = (minB + maxB) * 0.5

	local host = Instance.new('Part')
	host.Name = `ReducerHost_{groupLabel}`
	host.Size = Vector3.new(math.max(0.1, size.X), math.max(0.1, size.Y), math.max(0.1, size.Z))
	host.CFrame = anchorPart.CFrame * CFrame.new(center)
	host.Transparency = 1
	host.CanCollide = false
	host.CanTouch = false
	host.CanQuery = false
	host.CastShadow = false
	host.Massless = true
	host.Anchored = anchorPart.Anchored
	host.Parent = sourceContainer

	if not anchorPart.Anchored then
		local weld = Instance.new('WeldConstraint')
		weld.Name = 'ReducerWeld'
		weld.Part0 = anchorPart
		weld.Part1 = host
		weld.Parent = host
	end

	return host, leaderFace
end

local function createFollowerSpotLight(fixtureName, hostPart, leaderFace, leaders)
	local maxRange = 0
	local sumAngle = 0
	for _, lt in leaders do
		if lt.Range > maxRange then maxRange = lt.Range end
		sumAngle += lt.Angle
	end
	local avgAngle = (#leaders > 0) and (sumAngle / #leaders) or 90

	local follower = Instance.new('SpotLight')
	follower.Name = `Reducer_{fixtureName}`
	follower:SetAttribute('ReducerFollower', true)
	follower.Shadows = false
	follower.Range = (maxRange > 0) and maxRange or 120
	follower.Angle = math.clamp(avgAngle, 1, 180)
	follower.Face = leaderFace
	follower.Brightness = 0
	follower.Enabled = false
	follower.Parent = hostPart
	return follower
end

local function updateGroup(grp)
	local follower = grp.follower
	if not follower or not follower.Parent then return end
	local leaders = grp.leaders
	local n = #leaders
	if n == 0 then return end

	local sumBright, sumAngle = 0, 0
	local wR, wG, wB = 0, 0, 0
	local flatR, flatG, flatB = 0, 0, 0

	for i = 1, n do
		local lt = leaders[i]
		local br = lt.Brightness
		sumBright += br
		local c = lt.Color
		if br > 0.001 then
			wR += c.R * br
			wG += c.G * br
			wB += c.B * br
		end
		flatR += c.R
		flatG += c.G
		flatB += c.B
		sumAngle += lt.Angle
	end

	local isOn = sumBright > 0.001
	if follower.Enabled ~= isOn then
		follower.Enabled = isOn
	end
	follower.Brightness = sumBright

	if sumBright > 0.001 then
		follower.Color = Color3.new(
			math.clamp(wR / sumBright, 0, 1),
			math.clamp(wG / sumBright, 0, 1),
			math.clamp(wB / sumBright, 0, 1)
		)
	else
		follower.Color = Color3.new(flatR / n, flatG / n, flatB / n)
	end

	follower.Angle = math.clamp(sumAngle / n, 1, 180)
end

local function collectSpotLightLeaders(container, outList)
	for _, desc in container:GetDescendants() do
		if desc:IsA('SpotLight') and desc:GetAttribute('ReducerFollower') ~= true then
			table.insert(outList, desc)
		end
	end
end

local function consolidateContainer(fixtureName, srcContainer, groupLabel)
	local leaders = {}
	collectSpotLightLeaders(srcContainer, leaders)
	if #leaders < 2 then
		return 0, 0
	end

	local hostPart, leaderFace = createAlignedHostPart(srcContainer, leaders, groupLabel)
	if not hostPart then
		return 0, 0
	end

	local follower = createFollowerSpotLight(fixtureName, hostPart, leaderFace, leaders)
	local grp = {
		name = `{fixtureName}:{groupLabel}`,
		leaders = leaders,
		follower = follower,
	}

	for _, lt in leaders do
		lt:SetAttribute('ReducerLeader', true)
		lt.Enabled = false
		leaderToGroup[lt] = grp
	end

	table.insert(allGroups, grp)
	dirtyGroups[grp] = true
	return #leaders, 1
end

function reducer.markLightDirty(lt)
	if not enabled then return end
	local grp = leaderToGroup[lt]
	if grp then
		dirtyGroups[grp] = true
	end
end

function reducer.markAllDirty()
	if not enabled then return end
	for _, grp in allGroups do
		dirtyGroups[grp] = true
	end
end

function reducer.getStats()
	local totalLeaders = 0
	for _, grp in allGroups do
		totalLeaders += #grp.leaders
	end
	return totalLeaders, #allGroups
end

function reducer.isEnabled()
	return enabled == true
end

function reducer.shutdown(restoreLeaders)
	if stepConn then
		stepConn:Disconnect()
		stepConn = nil
	end
	if restoreLeaders then
		for _, grp in allGroups do
			for _, lt in grp.leaders do
				if lt and lt.Parent then
					lt:SetAttribute('ReducerLeader', nil)
					lt.Enabled = (lt.Brightness > 0.001)
				end
			end
			if grp.follower and grp.follower.Parent and grp.follower.Parent:IsA('BasePart') then
				local hp = grp.follower.Parent
				if string.sub(hp.Name, 1, 12) == 'ReducerHost_' then
					hp:Destroy()
				end
			end
		end
		local fxRoot = activeKitFolder and activeKitFolder:FindFirstChild('Rig')
		local mainFolder = fxRoot and fxRoot:FindFirstChild('main')
		cleanupStaleHosts(mainFolder, true)
	end
	table.clear(leaderToGroup)
	table.clear(dirtyGroups)
	table.clear(allGroups)
end

function reducer.setEnabled(nextEnabled, kitFolder, fixtureEngine)
	local wantOn = (nextEnabled ~= false)
	if kitFolder then activeKitFolder = kitFolder end
	if fixtureEngine then activeFixtureEngine = fixtureEngine end
	enabled = wantOn

	if activeFixtureEngine and activeFixtureEngine.setReducer then
		activeFixtureEngine.setReducer(reducer)
	end

	if not wantOn then
		reducer.shutdown(true)
		if activeFixtureEngine and activeFixtureEngine.refreshAll then
			activeFixtureEngine.refreshAll()
		end
		return 0, 0
	end

	local cL, cF = reducer.init(activeKitFolder, activeFixtureEngine)
	if activeFixtureEngine and activeFixtureEngine.refreshAll then
		activeFixtureEngine.refreshAll()
	end
	return cL, cF
end

function reducer.init(kitFolder, fixtureEngine)
	if kitFolder then activeKitFolder = kitFolder end
	if fixtureEngine then activeFixtureEngine = fixtureEngine end

	reducer.shutdown(false)

	if activeFixtureEngine and activeFixtureEngine.setReducer then
		activeFixtureEngine.setReducer(reducer)
	end

	local fxRoot = activeKitFolder and activeKitFolder:FindFirstChild('Rig')
	local mainFolder = fxRoot and fxRoot:FindFirstChild('main')
	if not mainFolder then return 0, 0 end

	cleanupStaleHosts(mainFolder, not enabled)
	if not enabled then return 0, 0 end

	local consolidatedLeaders = 0
	local createdFollowers = 0

	-- Scan every fixture type in Rig.main regardless of name; require exact use/pixels structure
	for _, typeFolder in mainFolder:GetChildren() do
		if typeFolder:IsA('Folder') then
			for _, unitModel in typeFolder:GetChildren() do
				local useFolder = unitModel:FindFirstChild('use')
				local pixelsFolder = useFolder and useFolder:FindFirstChild('pixels')
				if pixelsFolder then
					local directParts = {}
					for _, child in pixelsFolder:GetChildren() do
						if child:IsA('Folder') or child:IsA('Model') then
							local cl, cf = consolidateContainer(typeFolder.Name, child, child.Name)
							consolidatedLeaders += cl
							createdFollowers += cf
						elseif child:IsA('BasePart') then
							table.insert(directParts, child)
						end
					end
					if #directParts >= 2 then
						local directLeaders = {}
						for _, p in directParts do
							collectSpotLightLeaders(p, directLeaders)
						end
						if #directLeaders >= 2 then
							local hostPart, leaderFace = createAlignedHostPart(pixelsFolder, directLeaders, 'pixels')
							if hostPart then
								local follower = createFollowerSpotLight(typeFolder.Name, hostPart, leaderFace, directLeaders)
								local grp = {
									name = `{typeFolder.Name}:pixels`,
									leaders = directLeaders,
									follower = follower,
								}
								for _, lt in directLeaders do
									lt:SetAttribute('ReducerLeader', true)
									lt.Enabled = false
									leaderToGroup[lt] = grp
								end
								table.insert(allGroups, grp)
								dirtyGroups[grp] = true
								consolidatedLeaders += #directLeaders
								createdFollowers += 1
							end
						end
					end
				end
			end
		end
	end

	stepConn = runService.RenderStepped:Connect(function()
		if not enabled or next(dirtyGroups) == nil then return end
		for grp in dirtyGroups do
			updateGroup(grp)
		end
		table.clear(dirtyGroups)
	end)

	return consolidatedLeaders, createdFollowers
end

return reducer
