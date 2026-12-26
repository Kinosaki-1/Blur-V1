--[[
  the main server script for blur v1 ! here is what it runs :
    - builds the Net remotes folder (Handshake, Dispatch, ShowStore)
    - takes a snapshot of your static stage into ReplicatedStorage.BlurMapSnapshot
      for the 3D Layout Editor and 3D Cascading viewport
    - handles DataStore showfile saving, loading, 10-version rolling auto-save backups,
      showfile switching, and preset restore
    - enforces operator whitelist / roles / permissions and relays live show actions
      (faders, effects, playbacks, pyro, omega fireworks, audio, cams, drones, crowd)
      to every connected player cleanly
]]
local players = game:GetService('Players')
local lighting = game:GetService('Lighting')
local market = game:GetService('MarketplaceService')
local dataService = game:GetService('DataStoreService')
local httpService = game:GetService('HttpService')
local runService = game:GetService('RunService')

local kitFolder = script.Parent.Parent
local blurRoot = kitFolder.Parent.Parent
local common = require(blurRoot.Core.Palette)
local presetShowfile = common.parts.trimShow(require(blurRoot.Core.DefaultShow))
local addonsCatalog = require(blurRoot.Core.AddonCatalog)
local remotes = kitFolder.Net

local server = {}

local storeName = 'blur_v1_showfiles'
local state = {
	version = '1',
	kitIndex = 1,
	options = nil,
	individualRaycast = false,
	reducerEnabled = true,
	showfile = nil,
	showfileName = 'show',
	autosave = false,
	autosaveIntervalMin = 5,
	lastSaved = 0,
	saveDirty = false,
	history = {},
	users = {},
	manual = {},
	blackout = false,
	clockHour = lighting.ClockTime,
	activeEffects = {},
	follows = {},
	faderValues = {},
	bpmValues = {},
	speedStates = {},
	clockStates = {},
	showfileLoadFailed = false,
	showfileLoadError = nil,
	attrStates = {},
	hoists = {},
	hoistOrder = {},
	hoistActions = {},
	hoistHoming = {},
	activeHoistGroups = {},
	laserState = {width = nil, faceCamera = false, flicker = false, flickerSpeed = 12, flickerScale = 2, baseBright = 2.2, activeTexture = nil, disabledBeams = {}, blackout = false, beamLength = 150, color = nil, textureDef = nil},
	gifState = {playing = false, paused = false, gifName = nil, speed = 1, targetGroup = nil},
	activeGifModels = {},
	sweepColors = {L = {255, 255, 255}, H = {255, 0, 0}},
	crowdState = {enabled = true, effect = 'solid', colorMode = 'manual', color = {0, 210, 255}, fixtureLink = nil, width = 35, speed = 1.0},
	camState = {active = false, cueKey = nil, cue = nil, fov = 70, shake = false, beatFov = false, dof = false, targetMode = 'none', targetName = nil},
	atmosphereState = nil,
	showfileIndex = {'show'},
	activeGifSlots = {},
	tdCache = {},
}

local function loadOptions()
	local ok, opts = pcall(require, kitFolder.Config.Settings)
	if ok and type(opts) == 'table' then
		return opts
	end
	return {
		whitelist = {methods = {'users'}, details = {users = {}, group = {id = 0, rank = 0}, gamepass = 0, asset = 0}, security = true},
		showfile = {name = 'show', autosave = false, users = {}},
		fixtures = {beams = true},
		canvas = {wallpaper = '', wallpaperTransparency = 0.65, startDocked = false},
		locale = {default = 'en'},
	}
end

local function isWhitelistedByConfig(plr)
	local wl = state.options.whitelist or {}
	local methods = wl.methods or {'users'}
	local details = wl.details or {}

	for _, rawMethod in methods do
		local m = string.lower(tostring(rawMethod))
		if m == 'public' then
			return true
		elseif m == 'users' then
			for _, u in (details.users or {}) do
				if tostring(u):lower() == plr.Name:lower() or tonumber(u) == plr.UserId then
					return true
				end
			end
			if type(details.roles) == 'table' then
				if details.roles[plr.UserId] ~= nil or details.roles[tostring(plr.UserId)] ~= nil then
					return true
				end
				for rk in pairs(details.roles) do
					if tostring(rk):lower() == plr.Name:lower() or tonumber(rk) == plr.UserId then
						return true
					end
				end
			end
		elseif m == 'group' and details.group and (tonumber(details.group.id) or 0) > 0 then
			local ok, rank = pcall(function()
				return plr:GetRankInGroup(tonumber(details.group.id))
			end)
			if ok and rank >= (tonumber(details.group.rank) or 0) then
				return true
			end
		elseif m == 'gamepass' and (tonumber(details.gamepass) or 0) > 0 then
			local ok, owns = pcall(function()
				return market:UserOwnsGamePassAsync(plr.UserId, tonumber(details.gamepass))
			end)
			if ok and owns then
				return true
			end
		elseif m == 'asset' and (tonumber(details.asset) or 0) > 0 then
			local ok, owns = pcall(function()
				return market:PlayerOwnsAsset(plr, tonumber(details.asset))
			end)
			if ok and owns then
				return true
			end
		end
	end

	return false
end

local function isAuthorized(plr)
	return state.users[tostring(plr.UserId)] ~= nil
end

local function checkSecurity(plr)
	if isAuthorized(plr) then
		return true
	end
	local wl = state.options.whitelist or {}
	warn(`[blur kit] [whitelist]: unauthorized remote call from {plr.Name} ({plr.UserId})`)
	if wl.security ~= false then
		plr:Kick('blur kit - logged')
	end
	return false
end

local ROLE_TEMPLATES = {
	['Full Control'] = {
		role = 'Full Control', fullControl = true,
		scopes = {lights = true, lasers = true, display = true, hoists = true, pyro = true, cams = true},
		can = {manageWhitelist = true, changeClock = true, blackout = true, editLayout = true, showfile = true, record = true},
	},
	['Lighting Op'] = {
		role = 'Lighting Op', fullControl = false,
		scopes = {lights = true, lasers = false, display = false, hoists = false, pyro = false, cams = false},
		can = {manageWhitelist = false, changeClock = false, blackout = true, editLayout = true, showfile = false, record = true},
	},
	['Laser Op'] = {
		role = 'Laser Op', fullControl = false,
		scopes = {lights = false, lasers = true, display = false, hoists = false, pyro = false, cams = false},
		can = {manageWhitelist = false, changeClock = false, blackout = false, editLayout = true, showfile = false, record = true},
	},
	['Display / VJ'] = {
		role = 'Display / VJ', fullControl = false,
		scopes = {lights = false, lasers = false, display = true, hoists = false, pyro = false, cams = false},
		can = {manageWhitelist = false, changeClock = false, blackout = false, editLayout = true, showfile = false, record = false},
	},
	['Pyro Tech'] = {
		role = 'Pyro Tech', fullControl = false,
		scopes = {lights = false, lasers = false, display = false, hoists = true, pyro = true, cams = false},
		can = {manageWhitelist = false, changeClock = false, blackout = false, editLayout = true, showfile = false, record = false},
	},
	['Broadcast / Director'] = {
		role = 'Broadcast / Director', fullControl = false,
		scopes = {lights = false, lasers = false, display = false, hoists = false, pyro = false, cams = true},
		can = {manageWhitelist = false, changeClock = false, blackout = false, editLayout = true, showfile = false, record = false},
	},
	['Operator'] = {
		role = 'Operator', fullControl = false,
		scopes = {lights = true, lasers = true, display = true, hoists = false, pyro = false, cams = true},
		can = {manageWhitelist = false, changeClock = false, blackout = false, editLayout = false, showfile = false, record = true},
	},
	['Public Op'] = {
		role = 'Public Op', fullControl = false,
		scopes = {lights = true, lasers = false, display = false, hoists = false, pyro = false, cams = false},
		can = {manageWhitelist = false, changeClock = false, blackout = false, editLayout = false, showfile = false, record = false},
	},
	['Restricted'] = {
		role = 'Restricted', fullControl = false,
		scopes = {lights = false, lasers = false, display = false, hoists = false, pyro = false, cams = false},
		can = {manageWhitelist = false, changeClock = false, blackout = false, editLayout = false, showfile = false, record = false},
	},
}

local function isServerOwner(plr)
	if not plr then return false end
	if plr:GetAttribute('BlurOwner') == true then return true end
	if game.PrivateServerOwnerId > 0 and plr.UserId == game.PrivateServerOwnerId then return true end
	if game.CreatorType == Enum.CreatorType.User and game.CreatorId > 0 and plr.UserId == game.CreatorId then return true end
	return false
end

local function findRoleTemplate(name)
	if type(name) ~= 'string' then return nil end
	if ROLE_TEMPLATES[name] then return ROLE_TEMPLATES[name] end
	local low = name:lower()
	for k, v in pairs(ROLE_TEMPLATES) do
		if k:lower() == low then return v end
	end
	return nil
end

local function normalizePerms(raw, isOwner, fallbackTemplate)
	if isOwner then
		local p = common.deepCopy(ROLE_TEMPLATES['Full Control'])
		p.isOwner = true
		p.role = 'Server Owner'
		return p
	end
	if type(raw) == 'string' then
		local tmpl = findRoleTemplate(raw)
		if tmpl then
			local p = common.deepCopy(tmpl)
			p.isOwner = false
			return p
		end
		warn(`[blur kit] [roles]: unknown role "{raw}", falling back to Restricted (check HARDCODED_ROLES spelling)`)
		local p = common.deepCopy(ROLE_TEMPLATES['Restricted'])
		p.isOwner = false
		return p
	end
	if type(raw) == 'table' then
		local wantsFull = (raw.fullControl == true) or (raw.full == true) or (raw.isOwner == true) or (type(raw.role) == 'string' and raw.role:lower() == 'owner')
		local tmpl = type(raw.role) == 'string' and findRoleTemplate(raw.role) or nil
		local base = tmpl and common.deepCopy(tmpl)
			or (wantsFull and common.deepCopy(ROLE_TEMPLATES['Full Control']))
			or {
			role = tostring(raw.role or 'Custom'),
			fullControl = wantsFull,
			scopes = {},
			can = {},
		}
		if raw.fullControl ~= nil then base.fullControl = raw.fullControl == true end
		if raw.full ~= nil then base.fullControl = base.fullControl or (raw.full == true) end
		if type(raw.scopes) == 'table' then
			for _, sk in {'lights', 'lasers', 'display', 'hoists', 'pyro', 'cams'} do
				if raw.scopes[sk] ~= nil then base.scopes[sk] = raw.scopes[sk] == true end
			end
		end
		if type(raw.can) == 'table' then
			for _, ck in {'manageWhitelist', 'changeClock', 'blackout', 'editLayout', 'showfile', 'record'} do
				if raw.can[ck] ~= nil then base.can[ck] = raw.can[ck] == true end
			end
		end
		base.isOwner = false
		return base
	end
	local fb = ROLE_TEMPLATES[fallbackTemplate or 'Operator'] or ROLE_TEMPLATES['Restricted']
	local p = common.deepCopy(fb)
	p.isOwner = false
	return p
end

local function canPlayer(plr, capName)
	local u = plr and state.users[tostring(plr.UserId)]
	if not u then return false end
	if u.isOwner or (u.perms and (u.perms.isOwner or u.perms.fullControl)) then return true end
	return u.perms and u.perms.can and u.perms.can[capName] == true or false
end

local function playerHasScope(plr, scopeName)
	local u = plr and state.users[tostring(plr.UserId)]
	if not u then return false end
	if u.isOwner or (u.perms and (u.perms.isOwner or u.perms.fullControl)) then return true end
	return u.perms and u.perms.scopes and u.perms.scopes[scopeName] == true or false
end

local function buildUserList()
	local list = {}
	for _, info in state.users do
		table.insert(list, {
			id = info.id,
			name = info.name,
			displayName = info.displayName,
			manual = info.manual == true,
			isOwner = info.isOwner == true,
			role = (info.perms and info.perms.role) or (info.isOwner and 'Server Owner' or 'Full Control'),
			perms = info.perms,
		})
	end
	table.sort(list, function(a, b)
		if a.isOwner ~= b.isOwner then return a.isOwner end
		if a.manual ~= b.manual then
			return not a.manual
		end
		return a.name:lower() < b.name:lower()
	end)
	return list
end

local function loadShowfileFromStore()
	local sfOpts = state.options.showfile or {}
	state.showfileName = tostring(sfOpts.name or 'show')
	state.autosave = sfOpts.autosave == true

	local ok, saved = pcall(function()
		local store = dataService:GetDataStore(storeName, 'showfiles')
		local data = store:GetAsync(state.showfileName)
		if data == nil then
			local legacy = dataService:GetDataStore('blur_v1_showfiles_legacy', 'showfiles')
			data = legacy:GetAsync(state.showfileName)
		end
		return data
	end)

	if not ok then
		state.showfileLoadFailed = true
		state.showfileLoadError = tostring(saved)
		warn(`[blur kit] [datastore]: failed to load showfile ({state.showfileLoadError}) - saving is locked to prevent overwriting saved data`)
		state.showfile = common.deepCopy(presetShowfile)
		state.lastSaved = 0
		state.history = {}
		return false
	end

	state.showfileLoadFailed = false
	state.showfileLoadError = nil

	if type(saved) == 'table' and type(saved.data) == 'table' and saved.data.schema == presetShowfile.schema then
		local sf = saved.data
		sf.customFireworks = nil
		if type(sf.tabs) == 'table' then
			for _, tab in sf.tabs do
				if type(tab.pages) == 'table' then
					for pIdx, pg in tab.pages do
						if pg.name == 'pyro & fireworks' then pg.name = 'page ' .. pIdx end
						if type(pg.windows) == 'table' then
							for wi = #pg.windows, 1, -1 do
								local w = pg.windows[wi]
								if w and (w.kind == 'fx' or w.kind == 'fireworks' or w.id == 'win_pyro_groups' or w.id == 'win_pyro_effects') then
									table.remove(pg.windows, wi)
								end
							end
						end
					end
				end
			end
		end
		if type(sf.keybinds) == 'table' then
			for k, kb in sf.keybinds do
				if type(kb) == 'table' and (kb.action == 'fx' or kb.action == 'fireworks') then
					sf.keybinds[k] = nil
				end
			end
		end
		state.showfile = sf
		state.lastSaved = tonumber(saved.lastSaved) or 0
		if saved.autosave ~= nil then
			state.autosave = saved.autosave == true
		end
		if tonumber(saved.autosaveIntervalMin) then
			state.autosaveIntervalMin = math.clamp(math.round(tonumber(saved.autosaveIntervalMin)), 1, 60)
		end
		if type(saved.history) == 'table' then
			state.history = saved.history
		else
			state.history = {}
		end
		return true
	end

	state.showfile = common.deepCopy(presetShowfile)
	state.lastSaved = 0
	state.history = {}
	return false
end

local function recordHistorySnapshot(source)
	if not state.showfile then return end
	local now = os.time()
	local entry = {
		id = `{now}_{math.random(100, 999)}`,
		savedAt = now,
		source = source or 'manual',
		data = common.deepCopy(state.showfile),
	}
	table.insert(state.history, 1, entry)
	while #state.history > 10 do
		table.remove(state.history)
	end
end

local function saveShowfileToStore()
	if state.showfileLoadFailed then
		warn('[blur kit] [datastore]: save blocked because initial DataStore load failed (prevents overwriting real showfile)')
		return false
	end
	local payload = {
		lastSaved = os.time(),
		autosave = state.autosave,
		autosaveIntervalMin = state.autosaveIntervalMin or 5,
		data = state.showfile,
		history = state.history,
	}

	while #payload.history > 1 do
		local okEnc, json = pcall(httpService.JSONEncode, httpService, payload)
		if okEnc and #json < 3200000 then
			break
		end
		table.remove(payload.history)
	end
	local okFinal, finalJson = pcall(httpService.JSONEncode, httpService, payload)
	if okFinal and #finalJson > 4194304 then
		payload.history = {}
		okFinal, finalJson = pcall(httpService.JSONEncode, httpService, payload)
		if okFinal and #finalJson > 4194304 then
			warn(`[blur kit] [show file]: showfile '{state.showfileName}' exceeds Roblox 4MB DataStore limit ({#finalJson} bytes)`)
			return false
		end
	end
	local safeKey = tostring(state.showfileName or 'show'):sub(1, 50)
	local ok, err = pcall(function()
		local store = dataService:GetDataStore(storeName, 'showfiles')
		store:SetAsync(safeKey, payload)
	end)
	if ok then
		state.lastSaved = payload.lastSaved
		state.saveDirty = false
		return true
	end
	warn(`[blur kit] [show file]: failed to save '{state.showfileName}' ({err})`)
	return false
end

local function applyClockTime(hour)
	hour = math.clamp(tonumber(hour) or 14, 0, 23.99)
	state.clockHour = hour
	local frac = hour / 24
	local dayFactor = hour < 14.5 and math.clamp(frac * 1.604, 0.05, 1) or math.clamp((1 - frac) / 0.396, 0.05, 1)
	if hour < 5 or hour > 20 then
		dayFactor = 0.08
	end
	local amb = Color3.fromRGB(math.round(70 * dayFactor), math.round(70 * dayFactor), math.round(70 * dayFactor))
	common.tween(lighting, 1.8, {
		ClockTime = hour,
		Brightness = 3 * dayFactor,
		Ambient = amb,
		OutdoorAmbient = amb,
		EnvironmentDiffuseScale = dayFactor,
	})
end

local function giveClient(plr)
	local template = kitFolder.Runtime.ConsoleApp
	local pgui = plr:WaitForChild('PlayerGui', 10)
	if not pgui then return end
	local tag = `BlurApp_{state.kitIndex}`
	for _, existing in pgui:GetChildren() do
		if existing:HasTag(tag) then
			existing:Destroy()
		end
	end
	local clone = template:Clone()
	clone.Parent = pgui
end

local function giveGlowstickTool(plr)
	if not plr or not plr.Parent then return end
	local bp = plr:FindFirstChildOfClass('Backpack') or plr:WaitForChild('Backpack', 5)
	if not bp then return end
	if bp:FindFirstChild('Glowstick') or (plr.Character and plr.Character:FindFirstChild('Glowstick')) then
		return
	end
	local tool = Instance.new('Tool')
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

local function evaluatePlayer(plr)
	local uid = tostring(plr.UserId)
	if state.manual[uid] then
		state.users[uid] = {
			id = plr.UserId,
			name = plr.Name,
			displayName = plr.DisplayName,
			manual = true,
		}
	elseif isServerOwner(plr) then
		state.users[uid] = {
			id = plr.UserId,
			name = plr.Name,
			displayName = plr.DisplayName,
			manual = false,
			isOwner = true,
			perms = normalizePerms(nil, true),
		}
	elseif isWhitelistedByConfig(plr) then
		local wl = state.options and state.options.whitelist
		local rolesTbl = wl and wl.details and wl.details.roles
		local hcRole = nil
		if type(rolesTbl) == 'table' then
			hcRole = rolesTbl[plr.UserId] or rolesTbl[uid] or rolesTbl[plr.Name]
			if hcRole == nil then
				local lowName = plr.Name:lower()
				for rk, rv in pairs(rolesTbl) do
					if tostring(rk):lower() == lowName or tonumber(rk) == plr.UserId then
						hcRole = rv
						break
					end
				end
			end
		end
		local hcIsOwner = type(hcRole) == 'table' and hcRole.isOwner == true
		local isPublicMode = false
		for _, rawM in (wl and wl.methods or {}) do
			if string.lower(tostring(rawM)) == 'public' then
				isPublicMode = true
				break
			end
		end
		local fallbackRole = isPublicMode and 'Public Op' or 'Operator'
		state.users[uid] = {
			id = plr.UserId,
			name = plr.Name,
			displayName = plr.DisplayName,
			manual = false,
			isOwner = hcIsOwner,
			perms = normalizePerms(hcRole, hcIsOwner, fallbackRole),
		}
	else
		state.users[uid] = nil
	end
end

local function buildHoistSnapshotList()
	local list = {}
	for _, id in state.hoistOrder do
		local h = state.hoists[id]
		if h then
			table.insert(list, {
				id = h.id,
				name = h.name,
				offset = h.currentOffset,
				maxOffset = h.maxOffset,
			})
		end
	end
	return list
end

local function getRigRoot()
	return kitFolder:FindFirstChild('Rig') or kitFolder:FindFirstChild('fixtures')
end

local function rotBetweenVec(u, v)
	local d = math.clamp(u:Dot(v), -1, 1)
	if d > 0.99999 then
		return CFrame.identity
	end
	local axis = u:Cross(v)
	if axis.Magnitude < 1e-6 then
		return CFrame.identity
	end
	return CFrame.fromAxisAngle(axis.Unit, math.acos(d))
end

local function applyTrussPairPose(pair)
	local hA, hB = pair.a, pair.b
	local offA, offB = hA.currentOffset, hB.currentOffset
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

	local function writeHoistBottom(h, cf, hookLocal)
		h.bottom.CFrame = cf
		if h.hookMesh and h.hookMesh.Anchored then
			h.hookMesh.CFrame = cf * hookLocal
		end
		if h.rope and h.rope.Attachment0 and h.rope.Attachment1 then
			local dist = (h.rope.Attachment0.WorldPosition - h.rope.Attachment1.WorldPosition).Magnitude
			h.rope.Length = math.max(0.1, dist)
		end
	end

	if pair.primary == hA then
		writeHoistBottom(hA, cfA, pair.hookLocalA)
		writeHoistBottom(hB, cfB, pair.hookLocalB)
	else
		writeHoistBottom(hB, cfB, pair.hookLocalB)
		writeHoistBottom(hA, cfA, pair.hookLocalA)
	end
end

local function initializeHoists()
	table.clear(state.hoists)
	table.clear(state.hoistOrder)
	local fxRoot = getRigRoot()
	local hoistFolder = fxRoot and fxRoot:FindFirstChild('hoist')
	if not hoistFolder then return end

	local models = {}
	for _, ch in hoistFolder:GetChildren() do
		if ch:IsA('Model') then
			table.insert(models, ch)
		end
	end
	table.sort(models, function(a, b)
		local na, nb = tonumber(a.Name), tonumber(b.Name)
		if na and nb and na ~= nb then return na < nb end
		return a.Name < b.Name
	end)

	local seen = {}
	local byTruss = {}
	for idx, model in models do
		local baseId = model:GetAttribute('HoistID')
		if type(baseId) ~= 'string' or #baseId == 0 then
			baseId = `hoist_{model.Name}`
		end
		local id = baseId
		if seen[id] then
			id = `{baseId}_{idx}`
		end
		seen[id] = true
		model:SetAttribute('HoistID', id)
		model:SetAttribute('PairHoistID', nil)
		model:SetAttribute('IsTrussPrimary', nil)

		local main = model:FindFirstChild('Main')
		local bottom = main and main:FindFirstChild('bottom')
		local hook = main and main:FindFirstChild('Hook')
		local hookMesh = hook and hook:FindFirstChild('Hook1')
		local rope = main and main:FindFirstChildOfClass('RopeConstraint')
		if bottom and hookMesh then
			model:SetAttribute('DefaultBottomCF', bottom.CFrame)
			model:SetAttribute('DefaultHookCF', hookMesh.CFrame)

			local trussModel = nil
			local trussWeld = nil
			for _, w in model:GetDescendants() do
				if w:IsA('WeldConstraint') then
					local other = (w.Part0 == bottom) and w.Part1 or ((w.Part1 == bottom) and w.Part0 or nil)
					if other and other.Parent and not other:IsDescendantOf(hoistFolder) then
						trussModel = other.Parent
						trussWeld = w
						break
					end
				end
			end

			local hRec = {
				id = id,
				name = model.Name,
				model = model,
				bottom = bottom,
				hookMesh = hookMesh,
				rope = rope,
				trussModel = trussModel,
				trussWeld = trussWeld,
				trussPair = nil,
				defaultBottomCFrame = bottom.CFrame,
				defaultHookCFrame = hookMesh.CFrame,
				defaultRopeLength = rope and rope.Length or nil,
				currentOffset = 0,
				minOffset = 0,
				maxOffset = math.max(1, tonumber(model:GetAttribute('MaxOffset')) or 50),
			}
			state.hoists[id] = hRec
			table.insert(state.hoistOrder, id)

			if trussModel then
				byTruss[trussModel] = byTruss[trussModel] or {}
				table.insert(byTruss[trussModel], hRec)
			end
		end
	end

	for _, list in byTruss do
		if #list == 2 then
			local hA, hB = list[1], list[2]
			local span0 = hB.defaultBottomCFrame.Position - hA.defaultBottomCFrame.Position
			local L0 = span0.Magnitude
			if L0 > 0.1 then
				local primary = hA
				local secondary = hB
				if hB.trussWeld and hB.trussWeld.Active and not (hA.trussWeld and hA.trussWeld.Active) then
					primary, secondary = hB, hA
				end

				if primary.trussWeld then primary.trussWeld.Enabled = true end
				if secondary.trussWeld then secondary.trussWeld.Enabled = false end

				hA.model:SetAttribute('PairHoistID', hB.id)
				hB.model:SetAttribute('PairHoistID', hA.id)
				primary.model:SetAttribute('IsTrussPrimary', true)
				secondary.model:SetAttribute('IsTrussPrimary', false)

				local horiz = Vector3.new(span0.X, 0, span0.Z)
				local pair = {
					a = hA,
					b = hB,
					primary = primary,
					secondary = secondary,
					pA0 = hA.defaultBottomCFrame.Position,
					pB0 = hB.defaultBottomCFrame.Position,
					rA0 = hA.defaultBottomCFrame.Rotation,
					rB0 = hB.defaultBottomCFrame.Rotation,
					hookLocalA = hA.defaultBottomCFrame:ToObjectSpace(hA.defaultHookCFrame),
					hookLocalB = hB.defaultBottomCFrame:ToObjectSpace(hB.defaultHookCFrame),
					L0 = L0,
					dirXZ = (horiz.Magnitude > 1e-4) and horiz.Unit or Vector3.xAxis,
					u0 = span0.Unit,
				}
				hA.trussPair = pair
				hB.trussPair = pair
			end
		end
	end
end

local function applyHoistOffset(h, newOffset, skipPairSolve)
	newOffset = math.clamp(newOffset, h.minOffset, h.maxOffset)
	if math.abs(newOffset - h.currentOffset) < 1e-4 then
		return false
	end
	h.currentOffset = newOffset
	if h.trussPair then
		if not skipPairSolve then
			applyTrussPairPose(h.trussPair)
		end
		return true
	end
	local offsetVec = Vector3.new(0, -newOffset, 0)
	h.bottom.CFrame = h.defaultBottomCFrame + offsetVec
	if h.hookMesh.Anchored then
		h.hookMesh.CFrame = h.defaultHookCFrame + offsetVec
	end
	if h.rope and h.rope.Attachment0 and h.rope.Attachment1 then
		local dist = (h.rope.Attachment0.WorldPosition - h.rope.Attachment1.WorldPosition).Magnitude
		h.rope.Length = math.max(0.1, dist)
	end
	return true
end

local function resolveHoistTargets(explicitIds)
	if type(explicitIds) == 'table' and #explicitIds > 0 then
		local set = {}
		for _, id in explicitIds do
			if state.hoists[id] then table.insert(set, id) end
		end
		if #set > 0 then return set end
	end
	if state.showfile and type(state.showfile.hoistGroups) == 'table' and next(state.activeHoistGroups) ~= nil then
		local set, seen = {}, {}
		for gName, isOn in state.activeHoistGroups do
			if isOn then
				local grp = state.showfile.hoistGroups[gName]
				if grp and type(grp.hoistIDs) == 'table' then
					for _, id in grp.hoistIDs do
						if state.hoists[id] and not seen[id] then
							seen[id] = true
							table.insert(set, id)
						end
					end
				end
			end
		end
		if #set > 0 then return set end
	end
	return state.hoistOrder
end

local function broadcastHoistOffsets(excludeUserId)
	local offsets = {}
	for _, id in state.hoistOrder do
		local h = state.hoists[id]
		if h then
			offsets[id] = {offset = h.currentOffset, maxOffset = h.maxOffset}
		end
	end
	remotes.Dispatch:FireAllClients('hoistOffsets', {offsets = offsets, activeGroups = state.activeHoistGroups}, excludeUserId or 0)
end

local function handleHoistAction(plr, payload)
	if not playerHasScope(plr, 'hoists') then return end
	local op = payload.op
	if op == 'hold' then
		local act = payload.action
		if act == 'stop' or not act then
			state.hoistActions[plr] = nil
			broadcastHoistOffsets()
		elseif act == 'raise' or act == 'lower' then
			for _, id in resolveHoistTargets(payload.targets) do
				state.hoistHoming[id] = nil
			end
			state.hoistActions[plr] = {
				action = act,
				speed = math.clamp(tonumber(payload.speed) or 100, 1, 300),
				targets = payload.targets,
			}
		end
	elseif op == 'default' then
		state.hoistActions[plr] = nil
		local spd = tonumber(payload.speed)
		if spd and spd > 0 then
			spd = math.clamp(spd, 1, 300)
			for _, id in resolveHoistTargets(payload.targets) do
				if state.hoists[id] then
					state.hoistHoming[id] = {target = 0, speed = spd}
				end
			end
		else
			for _, id in resolveHoistTargets(payload.targets) do
				state.hoistHoming[id] = nil
				local h = state.hoists[id]
				if h then applyHoistOffset(h, 0) end
			end
			broadcastHoistOffsets()
		end
	elseif op == 'setOffset' and payload.id then
		state.hoistHoming[payload.id] = nil
		local h = state.hoists[payload.id]
		if h and tonumber(payload.offset) then
			applyHoistOffset(h, tonumber(payload.offset))
			broadcastHoistOffsets()
		end
	elseif op == 'setOffsets' and type(payload.offsets) == 'table' then
		local changed = false
		local dirtyPairs = {}
		for id, off in payload.offsets do
			state.hoistHoming[id] = nil
			local h = state.hoists[id]
			if h and tonumber(off) then
				if applyHoistOffset(h, tonumber(off), true) then
					changed = true
					if h.trussPair then
						dirtyPairs[h.trussPair] = true
					end
				end
			end
		end
		for pair in dirtyPairs do
			applyTrussPairPose(pair)
		end
		if changed then
			broadcastHoistOffsets(payload.broadcast == true and 0 or plr.UserId)
		end
	elseif op == 'setMaxOffset' and payload.id then
		local h = state.hoists[payload.id]
		local maxV = tonumber(payload.maxOffset)
		if h and maxV then
			h.maxOffset = math.max(1, maxV)
			h.model:SetAttribute('MaxOffset', h.maxOffset)
			if h.currentOffset > h.maxOffset then
				applyHoistOffset(h, h.maxOffset)
			end
			broadcastHoistOffsets()
		end
	elseif op == 'toggleGroup' and type(payload.groupName) == 'string' then
		if state.activeHoistGroups[payload.groupName] then
			state.activeHoistGroups[payload.groupName] = nil
		else
			state.activeHoistGroups[payload.groupName] = true
		end
		broadcastHoistOffsets()
	elseif op == 'clearGroups' then
		table.clear(state.activeHoistGroups)
		broadcastHoistOffsets()
	end
end

local _laserUnitCache = {}
local function getLaserUnits()
	local fxRoot = getRigRoot()
	local mainFx = fxRoot and fxRoot:FindFirstChild('main')
	local laserFolder = mainFx and mainFx:FindFirstChild('laser')
	if not laserFolder then return {} end
	local units = {}
	for _, m in ipairs(laserFolder:GetChildren()) do
		if m:IsA('Model') then
			table.insert(units, {
				model = m,
				id = m.Name,
				spin = m:FindFirstChild('use') and m.use:FindFirstChild('motors') and m.use.motors:FindFirstChild('spin') and m.use.motors.spin:FindFirstChild('spin'),
			})
		end
	end
	table.sort(units, function(a, b)
		local na, nb = tonumber(a.id), tonumber(b.id)
		if na and nb and na ~= nb then return na < nb end
		return a.id < b.id
	end)
	return units
end

local function getLaserBeams()
	local beams = {}
	for _, u in ipairs(getLaserUnits()) do
		local pixels = u.model:FindFirstChild('use') and u.model.use:FindFirstChild('pixels')
		if pixels then
			for _, modName in ipairs({'2', '3'}) do
				local folder = pixels:FindFirstChild(modName)
				if folder then
					local kids = {}
					for _, c in ipairs(folder:GetChildren()) do
						if c:IsA('Beam') then table.insert(kids, c) end
					end
					table.sort(kids, function(a, b) return (tonumber(a.Name) or 0) < (tonumber(b.Name) or 0) end)
					for _, b in kids do
						b:SetAttribute('BlurLaserUnit', u.id)
						b:SetAttribute('BlurLaserModule', modName == '2' and 'flat' or 'round')
						table.insert(beams, b)
					end
				end
			end
		end
	end
	return beams
end

local function resolveLaserBeams(payload)
	local beams = getLaserBeams()
	local scope = type(payload) == 'table' and payload.scope or nil
	if type(scope) ~= 'table' then return beams end
	local unitId = scope.unit and tostring(scope.unit) or nil
	local modName = scope.module and tostring(scope.module) or nil
	local beamSet = nil
	if type(scope.beams) == 'table' then
		beamSet = {}
		for _, n in ipairs(scope.beams) do beamSet[tostring(n)] = true end
	end
	local out = {}
	for _, b in beams do
		if (not unitId or b:GetAttribute('BlurLaserUnit') == unitId)
			and (not modName or b:GetAttribute('BlurLaserModule') == modName)
			and (not beamSet or beamSet[b.Name] == true) then
			table.insert(out, b)
		end
		end
	return out
end

local function laserAuthoredEndPos(unitId, modName, beamNum, length)
	local len = math.clamp(tonumber(length) or 280, 10, 2000)
	if modName == 'flat' then
		return Vector3.new((beamNum - 6.5) * 35 * (len / 280), len, 0)
	end
	local ang = (beamNum - 5) * (math.pi / 8)
	return Vector3.new(-math.sin(ang) * 192.5 * (len / 280), len, math.cos(ang) * 192.5 * (len / 280))
end

local function applyLaserLength(beams, length)
	local len = math.clamp(tonumber(length) or 280, 10, 2000)
	for _, b in beams do
		local a1 = b.Attachment1
		if a1 then
			local unitId = b:GetAttribute('BlurLaserUnit')
			local modName = b:GetAttribute('BlurLaserModule')
			local num = tonumber(b.Name)
			if unitId and modName and num then
				a1.Position = laserAuthoredEndPos(unitId, modName, num, len)
			end
		end
	end
	return len
end

local function applyLaserTextureToBeams(beams, texDef)
	if type(texDef) ~= 'table' then return end
	local texId = texDef.tex
	if type(texId) ~= 'string' then return end
	local httpId = texId:match('asset/%?id=(%d+)')
	if httpId then texId = 'rbxassetid://' .. httpId elseif tonumber(texId) then texId = `rbxassetid://{texId}` end
	local tMode = Enum.TextureMode.Stretch
	if texDef.mode == 'Static' then
		tMode = Enum.TextureMode.Static
	elseif texDef.mode == 'Wrap' then
		tMode = Enum.TextureMode.Wrap
	end
	for _, b in beams do
		b.Texture = texId
		b.TextureMode = tMode
		if tonumber(texDef.spd) then b.TextureSpeed = tonumber(texDef.spd) end
		if tonumber(texDef.le) then b.LightEmission = tonumber(texDef.le) end
		b.LightInfluence = 0
		if tonumber(texDef.bright) then b.Brightness = tonumber(texDef.bright) end
		if tonumber(texDef.width) then
			local w = math.clamp(tonumber(texDef.width), 0.01, 20)
			b.Width0 = w
			b.Width1 = w
			b:SetAttribute('BlurTexWidth', w)
		end
		if texDef.faceCamera == true then b.FaceCamera = true end
		if tonumber(texDef.transparency) then
			b.Transparency = NumberSequence.new(math.clamp(tonumber(texDef.transparency), 0, 1))
		end
	end
end

local function replayLaserStateTo(plr)
	if not plr then return end
	local ls = state.laserState
	remotes.Dispatch:FireClient(plr, 'addonState', {system = 'laser', laserState = ls}, 0)
	if ls.textureDef then
		remotes.Dispatch:FireClient(plr, 'addonState', {system = 'beamTexture', texDef = ls.textureDef, texture = ls.textureDef, laserState = ls}, 0)
	end
end

local function collectBeamsFromSelections(selections)
	local fxRoot = getRigRoot()
	if not fxRoot then return getLaserBeams() end
	if type(selections) ~= 'table' or #selections == 0 then
		local allBeams = {}
		for _, d in fxRoot:GetDescendants() do
			if d:IsA('Beam') then table.insert(allBeams, d) end
		end
		return allBeams
	end
	local beams = {}
	local seen = {}
	local mainFx = fxRoot:FindFirstChild('main')
	local function addFromInst(inst)
		if not inst then return end
		if inst:IsA('Beam') then
			if not seen[inst] then seen[inst] = true; table.insert(beams, inst) end
			return
		end
		for _, d in inst:GetDescendants() do
			if d:IsA('Beam') and not seen[d] then
				seen[d] = true
				table.insert(beams, d)
			end
		end
	end
	for _, sel in selections do
		if type(sel) == 'table' and type(sel.fixture) == 'string' then
			local fFolder = mainFx and mainFx:FindFirstChild(sel.fixture)
			if not fFolder then
				for _, cat in fxRoot:GetChildren() do
					local hit = cat:FindFirstChild(sel.fixture)
					if hit then fFolder = hit; break end
				end
			end
			if fFolder then
				if sel.all or type(sel.indices) ~= 'table' or #sel.indices == 0 then
					addFromInst(fFolder)
				else
					local children = fFolder:GetChildren()
					table.sort(children, function(a, b)
						local na, nb = tonumber(a.Name), tonumber(b.Name)
						if na and nb and na ~= nb then return na < nb end
						return a.Name < b.Name
					end)
					local modName = tostring(sel.module or 'main')
					if modName == 'main' then
						for _, idx in sel.indices do
							local m = children[tonumber(idx) or idx]
							addFromInst(m)
						end
					else

						local pxSub = (modName == 'flat' and '2') or (modName == 'round' and '3') or '1'
						local idxCounter = 0
						for _, m in children do
							local pxFolder = m:FindFirstChild('use') and m.use:FindFirstChild('pixels') and m.use.pixels:FindFirstChild(pxSub)
							if pxFolder then
								local subParts = pxFolder:GetChildren()
								table.sort(subParts, function(a, b) return (tonumber(a.Name) or 0) < (tonumber(b.Name) or 0) end)
								for _, sp in subParts do
									idxCounter += 1
									if table.find(sel.indices, idxCounter) then
										addFromInst(sp)
									end
								end
							end
						end
					end
				end
			end
		end
	end
	return beams
end

local gifRuntimes = {}

local function rebuildActiveGifCaches()
	local models = {}
	local slots = {}
	local anyPlaying = false
	local firstName = nil
	for rKey, rt in gifRuntimes do
		if rt.active then
			anyPlaying = true
			slots[rKey] = true
			if not firstName and rt.gifInfo then firstName = rt.gifInfo.name end
			for mName in rt.modelSet do
				models[mName] = true
			end
		end
	end
	state.activeGifModels = models
	state.activeGifSlots = slots
	state.gifState.playing = anyPlaying
	if not anyPlaying then
		state.gifState.paused = false
		state.gifState.gifName = nil
	else
		state.gifState.gifName = firstName
	end
end

local function buildGifLayout(targetIndices)
	local fxRoot = getRigRoot()
	local mainFx = fxRoot and fxRoot:FindFirstChild('main')
	local dispFolder = mainFx and mainFx:FindFirstChild('display')
	if not dispFolder then return nil end

	local function resolveDisplayPanel(d)
		local p = d:FindFirstChild('use') and d.use:FindFirstChild('panel')
		if p and p:FindFirstChild('frame') then return p, p.frame end

		local hostPart = d:IsA('BasePart') and d or d:FindFirstChildWhichIsA('MeshPart', true) or d:FindFirstChildWhichIsA('BasePart', true)
		if not hostPart then return nil, nil end
		local sg = hostPart:FindFirstChild('frame') or hostPart:FindFirstChildOfClass('SurfaceGui')
		if not sg then
			sg = Instance.new('SurfaceGui')
			sg.Name = 'frame'
			sg.Face = Enum.NormalId.Front
			sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			sg.PixelsPerStud = 50
			sg.ClipsDescendants = true
			sg.Parent = hostPart
		end
		local img = sg:FindFirstChild('image') or sg:FindFirstChildOfClass('ImageLabel')
		if not img then
			img = Instance.new('ImageLabel')
			img.Name = 'image'
			img.Size = UDim2.fromScale(1, 1)
			img.BackgroundTransparency = 1
			img.ImageTransparency = 0
			img.ScaleType = Enum.ScaleType.Stretch
			img.Parent = sg
		end
		return hostPart, sg
	end

	local all = {}
	for _, d in dispFolder:GetChildren() do
		local panel, sg = resolveDisplayPanel(d)
		if panel and sg then
			table.insert(all, d)
		end
	end
	table.sort(all, function(a, b)
		local na, nb = tonumber(a.Name), tonumber(b.Name)
		if na and nb and na ~= nb then return na < nb end
		return a.Name < b.Name
	end)

	local members = {}
	if type(targetIndices) == 'table' and #targetIndices > 0 then
		local wanted = {}
		for _, idx in targetIndices do wanted[tostring(idx)] = true end
		for _, d in all do
			if wanted[d.Name] then table.insert(members, d) end
		end
	else
		members = all
	end
	if #members == 0 then return nil end

	local PPS = 50
	local function getAxes(panel)
		local cf = panel.CFrame
		local face = panel.frame.Face or Enum.NormalId.Front
		if face == Enum.NormalId.Front then return -cf.RightVector, -cf.UpVector, panel.Size.X, panel.Size.Y
		elseif face == Enum.NormalId.Back then return cf.RightVector, -cf.UpVector, panel.Size.X, panel.Size.Y
		elseif face == Enum.NormalId.Left then return -cf.LookVector, -cf.UpVector, panel.Size.Z, panel.Size.Y
		elseif face == Enum.NormalId.Right then return cf.LookVector, -cf.UpVector, panel.Size.Z, panel.Size.Y
		elseif face == Enum.NormalId.Top then return -cf.RightVector, -cf.LookVector, panel.Size.X, panel.Size.Z
		else return -cf.RightVector, cf.LookVector, panel.Size.X, panel.Size.Z end
	end

	local refPanel = members[1].use.panel
	local rightV, downV = getAxes(refPanel)
	local refPos = refPanel.Position
	local items = {}
	for i, m in members do
		local p = m.use.panel
		p.frame.ClipsDescendants = true
		p.frame.PixelsPerStud = PPS
		local _, _, ws, hs = getAxes(p)
		local rel = p.Position - refPos
		table.insert(items, {fix = m, ord = i, x = rel:Dot(rightV), y = rel:Dot(downV), w = ws, h = hs, col = 1, row = 1})
	end

	local function cluster(sorted, key, spanKey, outField)
		local groups = {}
		for _, it in sorted do
			local prev = groups[#groups]
			if prev and math.abs(it[key] - prev.c) <= math.min(it[spanKey], prev.s) * 0.45 then
				prev.sum += it[key]; prev.cnt += 1; prev.c = prev.sum / prev.cnt; prev.s = math.max(prev.s, it[spanKey])
				it[outField] = #groups
			else
				table.insert(groups, {c = it[key], sum = it[key], cnt = 1, s = it[spanKey]})
				it[outField] = #groups
			end
		end
		return groups
	end
	local xs = table.clone(items); table.sort(xs, function(a, b) return a.x < b.x end)
	local cols = cluster(xs, 'x', 'w', 'col')
	local ys = table.clone(items); table.sort(ys, function(a, b) return a.y < b.y end)
	local rows = cluster(ys, 'y', 'h', 'row')

	local colPx, totalW = {}, 0
	for c, col in cols do colPx[c] = totalW; totalW += math.round(col.s * PPS) end
	local rowPx, totalH = {}, 0
	for r, row in rows do rowPx[r] = totalH; totalH += math.round(row.s * PPS) end

	local screens = {}
	local offsets = {}
	local tileNorm = {}
	local modelSet = {}
	local safeW = math.max(1, totalW)
	local safeH = math.max(1, totalH)
	for _, it in items do
		table.insert(screens, it.fix)
		offsets[it.fix] = UDim2.fromOffset(-colPx[it.col], -rowPx[it.row])
		tileNorm[it.fix] = {
			u0 = colPx[it.col] / safeW,
			v0 = rowPx[it.row] / safeH,
			uw = math.round(it.w * PPS) / safeW,
			vh = math.round(it.h * PPS) / safeH,
		}
		modelSet[it.fix.Name] = true
	end
	return {
		screens = screens,
		offsets = offsets,
		tileNorm = tileNorm,
		gridW = safeW,
		gridH = safeH,
		modelSet = modelSet,
	}
end

local function resetScreenList(screens)
	for _, fix in (screens or {}) do
		local f = fix:FindFirstChild('use') and fix.use:FindFirstChild('panel') and fix.use.panel:FindFirstChild('frame')
		local img = f and f:FindFirstChild('image')
		if img then
			img.ScaleType = Enum.ScaleType.Stretch
			img.Image = 'rbxassetid://15065204481'
			img.ImageRectOffset = Vector2.zero
			img.ImageRectSize = Vector2.zero
			img.Position = UDim2.new(0, 0, 0, 0)
			img.Size = UDim2.fromScale(1, 1)
		end
	end
end

local function scheduleResetScreenList(screens)
	task.delay(0.32, function()
		local toReset = {}
		for _, fix in (screens or {}) do
			if fix and fix.Name and not state.activeGifModels[fix.Name] then
				table.insert(toReset, fix)
			end
		end
		if #toReset > 0 then
			resetScreenList(toReset)
		end
	end)
end

local function clearVisualLayers(screens)
	if type(screens) ~= 'table' then return end
	for _, fix in screens do
		local f = fix and fix:FindFirstChild('use') and fix.use:FindFirstChild('panel') and fix.use.panel:FindFirstChild('frame')
		if f then
			local vl = f:FindFirstChild('BlurVisualLayer')
			if vl then vl:Destroy() end
		end
	end
end

local function stopGifRun(runKey)
	if runKey and gifRuntimes[runKey] then
		local rt = gifRuntimes[runKey]
		gifRuntimes[runKey] = nil
		clearVisualLayers(rt.screens)
		scheduleResetScreenList(rt.screens)
	elseif not runKey then
		for k, rt in table.clone(gifRuntimes) do
			gifRuntimes[k] = nil
			clearVisualLayers(rt.screens)
			scheduleResetScreenList(rt.screens)
		end
	end
	rebuildActiveGifCaches()
end

local function handleAddonAction(plr, payload)
	local sys = payload.system
	if sys == 'laser' and not playerHasScope(plr, 'lasers') then return end
	if (sys == 'pyro' or sys == 'firework' or sys == 'fireworks') and not playerHasScope(plr, 'pyro') then return end
	if (sys == 'gif' or sys == 'tdvisual') and not playerHasScope(plr, 'display') then return end
	if sys == 'settings' and not canPlayer(plr, 'showfile') and not canPlayer(plr, 'manageWhitelist') then return end
	if sys == 'settings' and payload.op == 'setIndividualRaycast' then
		state.individualRaycast = payload.value == true
		remotes.Dispatch:FireAllClients('addonState', {
			system = 'settings',
			individualRaycast = state.individualRaycast,
		}, plr.UserId)
		return
	end
	if sys == 'settings' and payload.op == 'setReducer' then
		state.reducerEnabled = payload.value ~= false
		remotes.Dispatch:FireAllClients('addonState', {
			system = 'settings',
			reducer = state.reducerEnabled,
		}, plr.UserId)
		return
	end
	if sys == 'laser' then
		local op = payload.op

		if op == 'setWidth' and tonumber(payload.width) then
			local beams = resolveLaserBeams(payload)
			local w = math.clamp(tonumber(payload.width), 0.01, 2)
			if not payload.scope then state.laserState.width = w end
			for _, b in beams do b.Width0 = w; b.Width1 = w; b:SetAttribute('BlurTexWidth', w) end
		elseif op == 'setFaceCamera' then
			local beams = resolveLaserBeams(payload)
			local fc = payload.value == true
			if not payload.scope then state.laserState.faceCamera = fc end
			for _, b in beams do b.FaceCamera = fc end
		elseif op == 'setFlicker' then
			state.laserState.flicker = payload.value == true
			if tonumber(payload.speed) then state.laserState.flickerSpeed = math.clamp(tonumber(payload.speed), 1, 60) end
			if tonumber(payload.scale) then state.laserState.flickerScale = math.clamp(tonumber(payload.scale), 0.1, 10) end
			if not state.laserState.flicker then
				for _, b in getLaserBeams() do b.Brightness = state.laserState.baseBright or 5 end
			end
		elseif op == 'toggleBeam' and payload.beamNum then
			local key = tostring(payload.beamNum)
			local en = payload.enabled == true
			local scope = type(payload.scope) == 'table' and payload.scope or nil
			local unitId = scope and scope.unit and tostring(scope.unit) or nil
			local modName = scope and scope.module and tostring(scope.module) or nil
			local stateKey = (unitId and (unitId .. ':')) or ''
			if modName then stateKey ..= (modName .. ':') end
			stateKey ..= key
			state.laserState.disabledBeams[stateKey] = (not en) or nil
			for _, b in getLaserBeams() do
				if b.Name == key
					and (not unitId or b:GetAttribute('BlurLaserUnit') == unitId)
					and (not modName or b:GetAttribute('BlurLaserModule') == modName) then
					b.Enabled = en
				end
			end
		elseif op == 'setColor' and type(payload.color) == 'table' then
			local beams = resolveLaserBeams(payload)
			local r = math.clamp(tonumber(payload.color[1]) or 255, 0, 255) / 255
			local g = math.clamp(tonumber(payload.color[2]) or 255, 0, 255) / 255
			local bl = math.clamp(tonumber(payload.color[3]) or 255, 0, 255) / 255
			local cs = ColorSequence.new(Color3.new(r, g, bl))
			for _, b in beams do b.Color = cs end
			if not payload.scope then
				state.laserState.color = {payload.color[1], payload.color[2], payload.color[3]}
			end
		elseif op == 'setBeamLength' and tonumber(payload.length) then
			local beams = resolveLaserBeams(payload)
			local len = applyLaserLength(beams, tonumber(payload.length))
			if not payload.scope then state.laserState.beamLength = len end
		elseif op == 'setBlackout' then
			local beams = resolveLaserBeams(payload)
			local off = payload.value == true
			local transp = off and NumberSequence.new(1) or NumberSequence.new(0)
			for _, b in beams do b.Transparency = transp end
			if not payload.scope then state.laserState.blackout = off end
		elseif op == 'setTexture' and payload.texName then
			local texObj = nil
			for _, t in addonsCatalog.laserTextures do
				if t.name == payload.texName then texObj = t; break end
			end
			if texObj then
				local scope = type(payload.scope) == 'table' and payload.scope or nil
				local beams
				if scope then
					beams = resolveLaserBeams(payload)
				else
					beams = {}
					local filter = payload.beamNum and tostring(payload.beamNum) or nil
					for _, b in getLaserBeams() do
						if not filter or b.Name == filter then table.insert(beams, b) end
					end
					state.laserState.activeTexture = texObj.name
					state.laserState.baseBright = texObj.bright or 5
					state.laserState.textureDef = {tex = texObj.tex, mode = texObj.mode, spd = texObj.spd, le = texObj.le, li = texObj.li, bright = texObj.bright, name = texObj.name}
				end
				applyLaserTextureToBeams(beams, {tex = texObj.tex, mode = texObj.mode, spd = texObj.spd, le = texObj.le, bright = texObj.bright})
			end
		elseif op == 'reset' then
			local beams = resolveLaserBeams(payload)
			for _, b in beams do
				b.Enabled = true
				b.Color = ColorSequence.new(Color3.new(1, 1, 1))
				b.Transparency = NumberSequence.new(0)
				b.Texture = ''
				b.TextureMode = Enum.TextureMode.Stretch
				b.TextureSpeed = 0
				b.LightEmission = 1
				b.LightInfluence = 0
				b.Brightness = 5
				b.FaceCamera = false
				b.Width0 = 0.05
				b.Width1 = 0
				b:SetAttribute('BlurTexWidth', nil)
			end
			applyLaserLength(beams, 280)
			if not payload.scope then
				local ls = state.laserState
				ls.width = nil; ls.faceCamera = false; ls.flicker = false
				ls.activeTexture = nil; ls.textureDef = nil; ls.color = nil
				ls.blackout = false; ls.beamLength = 280; ls.baseBright = 5
				table.clear(ls.disabledBeams)
			end
		end
		remotes.Dispatch:FireAllClients('addonState', {system = 'laser', laserState = state.laserState}, 0)
	elseif sys == 'beamTexture' then
		local tData = payload.texture or payload.texDef
		if type(tData) == 'table' and type(tData.tex) == 'string' then
			local beams = collectBeamsFromSelections(payload.selections)
			local tMode = (tData.mode == 'Static' and Enum.TextureMode.Static)
				or (tData.mode == 'Wrap' and Enum.TextureMode.Wrap)
				or Enum.TextureMode.Stretch
			local texId = tData.tex
			local httpId = texId:match('asset/%?id=(%d+)')
			if httpId then texId = 'rbxassetid://' .. httpId elseif tonumber(texId) then texId = `rbxassetid://{texId}` end
			for _, b in beams do

				if b:GetAttribute('BlurLaserUnit') ~= nil then
					b.Texture = texId
					b.TextureMode = tMode
					if tonumber(tData.spd) then b.TextureSpeed = tonumber(tData.spd) end
					if tonumber(tData.le) then b.LightEmission = tonumber(tData.le) end
					b.LightInfluence = 0
					if tonumber(tData.bright) then b.Brightness = tonumber(tData.bright) end
					if tonumber(tData.width) then
						local w = math.clamp(tonumber(tData.width), 0.01, 20)
						b.Width0 = w
						b.Width1 = w
						b:SetAttribute('BlurTexWidth', w)
					end
					if tData.faceCamera == true then
						b.FaceCamera = true
					end
					if tonumber(tData.transparency) then
						b.Transparency = NumberSequence.new(math.clamp(tonumber(tData.transparency), 0, 1))
					end
				end
			end
			if tonumber(tData.bright) then
				state.laserState.baseBright = tonumber(tData.bright)
			end
			state.laserState.activeTexture = tData.name
			state.laserState.textureDef = tData
			local _ = getLaserBeams()
			remotes.Dispatch:FireAllClients('addonState', {
				system = 'beamTexture',
				slotKey = payload.slotKey,
				selections = payload.selections,
				texDef = tData,
				texture = tData,
				laserState = state.laserState,
			}, 0)
		end
	elseif sys == 'gif' then
		local op = payload.op
		if op == 'audioLevels' then
			state.liveAudioLevels = state.liveAudioLevels or {sub = 0, mid = 0, peak = 0, master = 0}
			state.liveAudioLevels.sub = tonumber(payload.sub) or 0
			state.liveAudioLevels.mid = tonumber(payload.mid) or 0
			state.liveAudioLevels.peak = tonumber(payload.peak) or 0
			state.liveAudioLevels.master = tonumber(payload.master) or 0
			return
		end
		local runKey = payload.runKey or 'default'
		local reqGifDef = (type(payload.gifDef) == 'table' and payload.gifDef) or (type(payload.gif) == 'table' and payload.gif) or nil
		local reqGifName = payload.gifName or (type(payload.gif) == 'string' and payload.gif) or nil
		local hasLayers = (type(payload.layers) == 'table' and #payload.layers > 0)
		if op == 'play' and (reqGifName or reqGifDef or hasLayers or payload.visualMode == 'shape' or payload.visualMode == 'composite') then
			local visualMode = payload.visualMode or (hasLayers and (reqGifName and 'composite' or 'shape') or 'gif')
			local gInfo = nil
			if not reqGifName and not reqGifDef and (hasLayers or visualMode == 'shape') then
				gInfo = {
					name = 'Visual Layers',
					visualMode = 'shape',
					sheets = {{image = '', fps = 24, fpr = 1, rows = 1, frames = 24}},
				}
			elseif reqGifDef then
				gInfo = reqGifDef
				if type(gInfo.sheets) ~= 'table' or #gInfo.sheets == 0 then
					local imgId = tostring(gInfo.image or '')
					if tonumber(imgId) then imgId = `rbxassetid://{imgId}` end
					gInfo.sheets = {{
						image = imgId,
						fps = tonumber(gInfo.fps) or 24,
						fpr = tonumber(gInfo.fpr) or 5,
						rows = tonumber(gInfo.rows),
						frames = tonumber(gInfo.frames) or 25,
						sheetW = tonumber(gInfo.sheetW),
						sheetH = tonumber(gInfo.sheetH),
					}}
				else
					for _, s in gInfo.sheets do
						if not s.image and s.id then s.image = s.id end
					end
				end
			else
				for _, g in addonsCatalog.gifs do
					if g.name == reqGifName then gInfo = g; break end
				end
				if not gInfo and state.showfile and type(state.showfile.customGifs) == 'table' then
					for k, cg in state.showfile.customGifs do
						if type(cg) == 'table' and (cg.name == reqGifName or k == reqGifName) then gInfo = cg; break end
					end
				end
			end

			local targetIndices = payload.indices
			local allowAll = (payload.group == '__all__' or payload.allowAll == true)
			if (type(targetIndices) ~= 'table' or #targetIndices == 0) and payload.group ~= nil and payload.group ~= '__all__' then
				local fxRoot = getRigRoot()
				local dispFolder = fxRoot and fxRoot:FindFirstChild('main') and fxRoot.main:FindFirstChild('display')
				if dispFolder then
					local allDisp = {}
					for _, d in dispFolder:GetChildren() do
						if d:FindFirstChild('use') and d.use:FindFirstChild('panel') then
							table.insert(allDisp, d)
						end
					end
					table.sort(allDisp, function(a, b)
						local na, nb = tonumber(a.Name), tonumber(b.Name)
						if na and nb and na ~= nb then return na < nb end
						return a.Name < b.Name
					end)
					local selsList = nil
					if type(payload.group) == 'table' then
						selsList = payload.group
					elseif type(payload.group) == 'string' and state.showfile and type(state.showfile.tabs) == 'table' then
						for _, tab in state.showfile.tabs do
							for _, pg in (tab.pages or {}) do
								for _, w in (pg.windows or {}) do
									if w.kind == 'group' and type(w.slots) == 'table' then
										for _, sl in w.slots do
											if type(sl) == 'table' and type(sl.selections) == 'table' and (sl.name == payload.group or `.../{w.name}/{sl.name}` == payload.group) then
												selsList = sl.selections
												break
											end
										end
									end
									if selsList then break end
								end
								if selsList then break end
							end
							if selsList then break end
						end
					end
					if type(selsList) == 'table' then
						local names, seen = {}, {}
						for _, sel in selsList do
							if type(sel) == 'table' and type(sel.fixture) == 'string' and sel.fixture:lower() == 'display' then
								if sel.all or type(sel.indices) ~= 'table' then
									for _, d in allDisp do
										if not seen[d.Name] then seen[d.Name] = true; table.insert(names, d.Name) end
									end
								else
									for _, idx in sel.indices do
										local d = allDisp[tonumber(idx)]
										if not d then
											for _, cand in allDisp do
												if cand.Name == tostring(idx) then d = cand; break end
											end
										end
										if d and not seen[d.Name] then seen[d.Name] = true; table.insert(names, d.Name) end
									end
								end
							end
						end
						if #names > 0 then targetIndices = names end
					end
				end
			end

			local hasTargets = (type(targetIndices) == 'table' and #targetIndices > 0)
			local layout = (gInfo and (hasTargets or allowAll)) and buildGifLayout(hasTargets and targetIndices or nil) or nil
			if gInfo and layout then

				stopGifRun(runKey)
				for otherKey, otherRt in table.clone(gifRuntimes) do
					if not (payload.slotKey and otherRt.slotKey == payload.slotKey) then
						for mName in layout.modelSet do
							if otherRt.modelSet[mName] then
								stopGifRun(otherKey)
								break
							end
						end
					end
				end

				local durations = {}
				local totalDur = 0
				for i, s in gInfo.sheets do
					local d = math.max(s.frames or 1, 1) / math.max(s.fps or 1, 1)
					durations[i] = d
					totalDur += d
				end
				gifRuntimes[runKey] = {
					active = true,
					paused = false,
					slotKey = payload.slotKey,
					startTime = time(),
					pauseTime = 0,
					speed = tonumber(payload.speed) or 1,
					visualMode = visualMode,
					fitMode = payload.fitMode or 'slice',
					colorStr = payload.color or '255,255,255',
					layers = hasLayers and payload.layers or nil,
					layerSmooth = {},
					gifInfo = gInfo,
					durations = durations,
					totalDuration = totalDur,
					screens = layout.screens,
					offsets = layout.offsets,
					tileNorm = layout.tileNorm,
					gridW = layout.gridW,
					gridH = layout.gridH,
					modelSet = layout.modelSet,
				}

				for _, fix in layout.screens do
					local f = fix:FindFirstChild('use') and fix.use:FindFirstChild('panel') and fix.use.panel:FindFirstChild('frame')
					local oldV = f and f:FindFirstChild('BlurVisualLayer')
					if oldV then
						local pref = 'Layer_' .. tostring(runKey) .. '_'
						for _, ch in ipairs(oldV:GetChildren()) do
							if ch.Name:sub(1, #pref) == pref then ch:Destroy() end
						end
					end
				end
				rebuildActiveGifCaches()
			end
		elseif op == 'pause' then
			local rt = gifRuntimes[runKey]
			if rt and rt.active then
				if rt.paused then
					rt.startTime += (time() - rt.pauseTime)
					rt.paused = false
				else
					rt.paused = true
					rt.pauseTime = time()
				end
			end
		elseif op == 'stop' then
			stopGifRun(payload.runKey)
		elseif op == 'speed' and tonumber(payload.speed) then
			local sp = math.clamp(tonumber(payload.speed), 0.1, 4)
			local rt = gifRuntimes[runKey]
			if rt and rt.active and rt.speed > 0 and sp > 0 then
				local now = rt.paused and rt.pauseTime or time()
				local elapsedScaled = (now - rt.startTime) * rt.speed
				rt.startTime = now - (elapsedScaled / sp)
				rt.speed = sp
			end
		end
		remotes.Dispatch:FireAllClients('addonState', {
			system = 'gif',
			gifState = state.gifState,
			activeModels = state.activeGifModels,
			activeSlots = state.activeGifSlots,
		}, 0)
	elseif sys == 'pyro' or sys == 'firework' then
		remotes.Dispatch:FireAllClients('addonState', {
			system = sys,
			payload = payload,
		}, 0)
	elseif sys == 'audio' or sys == 'drones' or sys == 'tdvisual' then
		remotes.Dispatch:FireAllClients('addonState', {
			system = sys,
			payload = payload,
		}, plr.UserId)
	elseif sys == 'command' and type(payload) == 'table' then
		if not canPlayer(plr, 'manageWhitelist') then return end
		local cmd = tostring(payload.cmd or ''):lower()
		local arg = tostring(payload.arg or '')
		local function findTargetPlr(q)
			local low = q:lower():gsub('^%s+', ''):gsub('%s+$', '')
			if low == '' or low == 'me' then return plr end
			for _, p in ipairs(players:GetPlayers()) do
				if p.Name:lower():sub(1, #low) == low or p.DisplayName:lower():sub(1, #low) == low then
					return p
				end
			end
			return nil
		end
		if cmd == 'announce' or cmd == 'h' then
			remotes.Dispatch:FireAllClients('addonState', {system = 'announce', payload = {text = arg}}, 0)
		elseif cmd == 'kick' then
			local t = findTargetPlr(arg)
			if t and t ~= plr and not isServerOwner(t) then
				local targetUser = state.users[tostring(t.UserId)]
				local targetIsFull = targetUser and (targetUser.isOwner or (targetUser.perms and targetUser.perms.fullControl))
				if not targetIsFull or isServerOwner(plr) then
					t:Kick('Removed by stage management')
				end
			end
		elseif cmd == 'bring' then
			local t = findTargetPlr(arg)
			local myRoot = plr.Character and plr.Character:FindFirstChild('HumanoidRootPart')
			local tRoot = t and t.Character and t.Character:FindFirstChild('HumanoidRootPart')
			if myRoot and tRoot then tRoot.CFrame = myRoot.CFrame * CFrame.new(0, 0, -4) end
		elseif cmd == 'tp' or cmd == 'to' then
			local t = findTargetPlr(arg)
			local myRoot = plr.Character and plr.Character:FindFirstChild('HumanoidRootPart')
			local tRoot = t and t.Character and t.Character:FindFirstChild('HumanoidRootPart')
			if myRoot and tRoot then myRoot.CFrame = tRoot.CFrame * CFrame.new(0, 0, -4) end
		elseif cmd == 'respawn' or cmd == 're' then
			local t = findTargetPlr(arg) or plr
			t:LoadCharacter()
		elseif cmd == 'god' then
			local t = findTargetPlr(arg) or plr
			local hum = t.Character and t.Character:FindFirstChildOfClass('Humanoid')
			if hum then hum.MaxHealth = math.huge; hum.Health = math.huge end
		elseif cmd == 'speed' then
			local spd = math.clamp(tonumber(arg) or 16, 4, 120)
			local hum = plr.Character and plr.Character:FindFirstChildOfClass('Humanoid')
			if hum then hum.WalkSpeed = spd end
		end
	end
end

local function startHoistAndAddonLoops()
	local hoistSyncTimer = 0
	local flickerTimer = 0
	runService.Heartbeat:Connect(function(dt)

		local hoistDeltas = {}
		local anyMove = false
		for _, actData in state.hoistActions do
			if actData.action == 'raise' or actData.action == 'lower' then
				local dir = (actData.action == 'raise') and -1 or 1
				local delta = dir * actData.speed * dt * 0.1
				for _, id in resolveHoistTargets(actData.targets) do
					hoistDeltas[id] = (hoistDeltas[id] or 0) + delta
					anyMove = true
				end
			end
		end
		for id, hm in table.clone(state.hoistHoming) do
			local h = state.hoists[id]
			if h then
				local diff = hm.target - h.currentOffset
				local maxStep = hm.speed * dt * 0.1
				if math.abs(diff) <= maxStep then
					hoistDeltas[id] = diff
					state.hoistHoming[id] = nil
				else
					hoistDeltas[id] = math.sign(diff) * maxStep
				end
				anyMove = true
			else
				state.hoistHoming[id] = nil
			end
		end
		if anyMove then
			local moved = false
			local dirtyPairs = {}
			for id, delta in hoistDeltas do
				if math.abs(delta) > 0 then
					local h = state.hoists[id]
					if h and applyHoistOffset(h, h.currentOffset + delta, true) then
						moved = true
						if h.trussPair then
							dirtyPairs[h.trussPair] = true
						end
					end
				end
			end
			for pair in dirtyPairs do
				applyTrussPairPose(pair)
			end
			hoistSyncTimer += dt
			if moved and hoistSyncTimer >= 0.08 then
				hoistSyncTimer = 0
				broadcastHoistOffsets()
			elseif not next(state.hoistHoming) and not next(state.hoistActions) and moved then
				broadcastHoistOffsets()
			end
		end

		if state.laserState.flicker then
			flickerTimer += dt
			local interval = 1 / math.max(1, state.laserState.flickerSpeed or 12)
			if flickerTimer >= interval then
				flickerTimer = 0
				local baseB = state.laserState.baseBright or 5
				local sc = state.laserState.flickerScale or 2
				for _, b in getLaserBeams() do
					if not state.laserState.blackout then
						b.Brightness = math.max(0.05, baseB + math.random(-10, 10) / 10 * sc)
					end
				end
			end
		end

		for _, rt in gifRuntimes do
			if rt.active and not rt.paused and rt.speed >= 0 and rt.gifInfo then
				local vMode = rt.visualMode or 'gif'
				local rC, gC, bC = tostring(rt.colorStr or '255,255,255'):match('(%d+)%s*,%s*(%d+)%s*,%s*(%d+)')
				local tintCol = Color3.fromRGB(tonumber(rC) or 255, tonumber(gC) or 255, tonumber(bC) or 255)

				if (vMode == 'gif' or vMode == 'composite') and rt.totalDuration > 0 and rt.gifInfo.sheets then
					local t = ((time() - rt.startTime) * rt.speed) % rt.totalDuration
					local sheet = rt.gifInfo.sheets[1]
					for idx, cand in rt.gifInfo.sheets do
						local dur = rt.durations[idx]
						if t <= dur then sheet = cand; break end
						t -= dur
					end
					if sheet and tostring(sheet.image or '') ~= '' then
						local fps = math.max(sheet.fps or 1, 1)
						local frames = math.max(sheet.frames or 1, 1)
						local fpr = math.max(sheet.fpr or 1, 1)
						local rows = math.max(1, tonumber(sheet.rows) or math.ceil(frames / fpr))
						local fIdx = math.floor(t * fps) % frames
						local col = fIdx % fpr
						local row = math.floor(fIdx / fpr)
						local w, h = rt.gridW, rt.gridH
						local sheetW = tonumber(sheet.sheetW)
						local sheetH = tonumber(sheet.sheetH)
						local usePixelCut = (sheetW and sheetW > 0 and sheetH and sheetH > 0)
						local cellPxW = usePixelCut and (sheetW / fpr) or 0
						local cellPxH = usePixelCut and (sheetH / rows) or 0
						local fMode = rt.fitMode or 'slice'
						for _, fix in rt.screens do
							local f = fix:FindFirstChild('use') and fix.use:FindFirstChild('panel') and fix.use.panel:FindFirstChild('frame')
							local img = f and f:FindFirstChild('image')
							if img then
								img.Image = sheet.image
								img.ImageColor3 = tintCol
								if fMode == 'tile' or fMode == 'repeat2x' or fMode == 'repeat4x' then
									img.ScaleType = Enum.ScaleType.Tile
									img.Position = UDim2.fromOffset(0, 0)
									img.Size = UDim2.fromScale(1, 1)
									local mult = (fMode == 'repeat4x') and 0.25 or ((fMode == 'repeat2x') and 0.5 or 1.0)
									img.TileSize = UDim2.fromScale(mult, mult)
									if usePixelCut then
										img.ImageRectOffset = Vector2.new(col * cellPxW, row * cellPxH)
										img.ImageRectSize = Vector2.new(cellPxW, cellPxH)
									else
										img.ImageRectOffset = Vector2.zero
										img.ImageRectSize = Vector2.zero
									end
								elseif fMode == 'stretch' then
									img.ScaleType = Enum.ScaleType.Stretch
									img.Position = UDim2.fromOffset(0, 0)
									img.Size = UDim2.fromScale(1, 1)
									if usePixelCut then
										img.ImageRectOffset = Vector2.new(col * cellPxW, row * cellPxH)
										img.ImageRectSize = Vector2.new(cellPxW, cellPxH)
									else
										img.ImageRectOffset = Vector2.zero
										img.ImageRectSize = Vector2.zero
									end
								elseif usePixelCut and rt.tileNorm and rt.tileNorm[fix] then
									img.ScaleType = Enum.ScaleType.Stretch
									local tn = rt.tileNorm[fix]
									img.Position = UDim2.new(0, 0, 0, 0)
									img.Size = UDim2.fromScale(1, 1)
									img.ImageRectOffset = Vector2.new(col * cellPxW + tn.u0 * cellPxW, row * cellPxH + tn.v0 * cellPxH)
									img.ImageRectSize = Vector2.new(tn.uw * cellPxW, tn.vh * cellPxH)
								else
									img.ScaleType = Enum.ScaleType.Stretch
									local off = rt.offsets[fix] or UDim2.new(0, 0, 0, 0)
									img.ImageRectOffset = Vector2.zero
									img.ImageRectSize = Vector2.zero
									img.Position = UDim2.fromOffset(-col * w + off.X.Offset, -row * h + off.Y.Offset)
									img.Size = UDim2.fromOffset(w * fpr, h * rows)
								end
							end
						end
					end
				end

				if type(rt.layers) == 'table' and #rt.layers > 0 then
					local liveAud = state.liveAudioLevels or {sub = 0, mid = 0, peak = 0, master = 0}
					local elapsed = time() - rt.startTime
					rt.layerSmooth = rt.layerSmooth or {}

					for lIdx, ly in ipairs(rt.layers) do

						local chopVal = 0
						local hasChop = (type(ly.chop) == 'table')
						if hasChop then
							local band = tostring(ly.chop.band or 'sub')
							local raw = tonumber(liveAud[band]) or tonumber(liveAud.peak) or 0
							local thresh = tonumber(ly.chop.threshold) or 0.15
							local gain = tonumber(ly.chop.gain) or 1.6
							local lag = math.clamp(tonumber(ly.chop.lag) or 0.15, 0.02, 0.8)
							local target = (raw >= thresh) and math.clamp((raw - thresh) * gain, 0, 1) or 0
							local prev = rt.layerSmooth[lIdx] or 0
							local alpha = math.clamp(0.05 / lag, 0.08, 0.9)
							chopVal = prev + (target - prev) * alpha
							rt.layerSmooth[lIdx] = chopVal
						end

						local lr, lg, lb = tostring(ly.color or '255,255,255'):match('(%d+)%s*,%s*(%d+)%s*,%s*(%d+)')
						local layerCol = Color3.fromRGB(tonumber(lr) or 255, tonumber(lg) or 255, tonumber(lb) or 255)
						local layerAlpha = math.clamp(tonumber(ly.opacity) or 1.0, 0, 1)
						local txScale = tonumber(ly.scale) or 1.0
						local txRot = tonumber(ly.rotate) or 0
						local rotStep = tonumber(ly.rotStep) or 0
						local offX = tonumber(ly.offsetX) or 0
						local offY = tonumber(ly.offsetY) or 0
						local copyCount = math.clamp(math.round(tonumber(ly.count) or 4), 1, 12)
						local spacing = math.clamp(tonumber(ly.spacing) or 0.12, 0.03, 0.4)
						local lReact = tostring(ly.levelReact or 'none')
						local tReact = tostring(ly.txReact or 'none')
						local blend = tostring(ly.blend or 'over')
						local sh = tostring(ly.shape or 'square')
						local mot = tostring(ly.motion or 'zoomOut')
						local lSpeed = math.max(0.05, tonumber(ly.speed) or 1.0)
						local lTime = elapsed * lSpeed

						if hasChop then
							if lReact == 'fadeIn' then
								layerAlpha = math.clamp(0.22 + chopVal * 0.78, 0, 1)
							elseif lReact == 'onOffGate' then
								layerAlpha = (chopVal > 0.08) and layerAlpha or 0
							elseif lReact == 'strobe' then
								layerAlpha = (chopVal > 0.12 and math.floor(elapsed * 16) % 2 == 0) and 1.0 or math.max(0.18, chopVal * 0.35)
							elseif lReact == 'colorShift' then
								local h, s, v = layerCol:ToHSV()
								layerCol = Color3.fromHSV((h + chopVal * 0.55) % 1, math.max(0.75, s), 1)
							end
							if tReact == 'scalePulse' then
								txScale *= (0.85 + chopVal * 0.85)
							elseif tReact == 'zoomInOut' then
								txScale *= (0.45 + chopVal * 1.35)
							elseif tReact == 'spin' then
								txRot += chopVal * 180
							elseif tReact == 'twist' then
								rotStep += chopVal * 28
							elseif tReact == 'shake' then
								offX += (math.sin(elapsed * 37) * 0.06 * chopVal)
								offY += (math.cos(elapsed * 43) * 0.06 * chopVal)
							end
						end

						local motScale = 1.0
						local motRot = 0
						if mot == 'pulse' then
							motScale = 0.72 + 0.38 * math.abs(math.sin(lTime * 2.6))
						elseif mot == 'spin' then
							motRot = (lTime * 65) % 360
						elseif mot == 'twist' then
							rotStep += math.sin(lTime * 1.8) * 18
						end
						local finalScale = math.clamp(txScale * motScale, 0.12, 2.8)
						local finalRot = txRot + motRot
						local finalTrans = 1 - math.clamp(layerAlpha, 0, 1)
						local decalImgId = sh:match('^decal:(.+)$')
						local isNested = (decalImgId ~= nil) or (sh == 'square' or sh == 'diamond' or sh == 'rings' or sh == 'octagon' or sh == 'star' or sh == 'cross')

						for _, fix in rt.screens do
							local f = fix:FindFirstChild('use') and fix.use:FindFirstChild('panel') and fix.use.panel:FindFirstChild('frame')
							if f then
								if vMode == 'shape' then
									local img = f:FindFirstChild('image')
									if img then img.Image = ''; img.BackgroundTransparency = 1 end
								end
								local host = f:FindFirstChild('BlurVisualLayer')
								if not host then
									host = Instance.new('Frame')
									host.Name = 'BlurVisualLayer'
									host.Size = UDim2.fromScale(1, 1)
									host.BackgroundTransparency = (vMode == 'composite') and 1 or 0
									host.BackgroundColor3 = Color3.new(0, 0, 0)
									host.BorderSizePixel = 0
									host.ClipsDescendants = true
									host.ZIndex = 6
									host.Parent = f
								end

								local lPri = math.clamp(math.round(tonumber(ly.priority) or (lIdx + 1)), 1, 20)
								local zLayer = 10 + lPri * 4
								local lName = 'Layer_' .. tostring(runKey) .. '_' .. tostring(lIdx)
								local lFrame = host:FindFirstChild(lName)
								if not lFrame then
									lFrame = Instance.new('Frame')
									lFrame.Name = lName
									lFrame.BackgroundTransparency = 1
									lFrame.BorderSizePixel = 0
									lFrame.ClipsDescendants = false
									lFrame.ZIndex = zLayer
									lFrame.Parent = host
									local tn = (ly.fitMode == 'slice') and rt.tileNorm and rt.tileNorm[fix] or nil
									if tn and tn.uw > 0 and tn.vh > 0 then
										lFrame.Position = UDim2.fromScale(-tn.u0 / tn.uw, -tn.v0 / tn.vh)
										lFrame.Size = UDim2.fromScale(1 / tn.uw, 1 / tn.vh)
									else
										lFrame.Position = UDim2.fromScale(0, 0)
										lFrame.Size = UDim2.fromScale(1, 1)
									end

									local function addSquare(p)
										local ar = Instance.new('UIAspectRatioConstraint')
										ar.AspectRatio = 1
										ar.AspectType = Enum.AspectType.FitWithinMaxSize
										ar.Parent = p
									end

									local function addHollowBoxBars(parentFrame, thickPx)
										local defs = {
											{n = 'B_T', pos = UDim2.new(0, 0, 0, 0), sz = UDim2.new(1, 0, 0, thickPx)},
											{n = 'B_B', pos = UDim2.new(0, 0, 1, -thickPx), sz = UDim2.new(1, 0, 0, thickPx)},
											{n = 'B_L', pos = UDim2.new(0, 0, 0, 0), sz = UDim2.new(0, thickPx, 1, 0)},
											{n = 'B_R', pos = UDim2.new(1, -thickPx, 0, 0), sz = UDim2.new(0, thickPx, 1, 0)},
										}
										for _, d in ipairs(defs) do
											local bar = Instance.new('Frame')
											bar.Name = d.n
											bar.Position = d.pos
											bar.Size = d.sz
											bar.BorderSizePixel = 0
											bar.ZIndex = zLayer
											bar.Parent = parentFrame
										end
									end
									if blend == 'mask' or blend == 'invertMask' then
										local mCore = Instance.new('Frame')
										mCore.Name = 'MaskCore'
										mCore.AnchorPoint = Vector2.new(0.5, 0.5)
										mCore.Position = UDim2.fromScale(0.5, 0.5)
										mCore.BackgroundColor3 = Color3.new(0, 0, 0)
										mCore.BorderSizePixel = 0
										mCore.ZIndex = zLayer
										mCore.Parent = lFrame
										addSquare(mCore)
										if sh == 'rings' then
											local c = Instance.new('UICorner'); c.CornerRadius = UDim.new(1, 0); c.Parent = mCore
										end
										if blend == 'mask' then
											mCore.BackgroundTransparency = 1
											addHollowBoxBars(mCore, 220)
										end
									elseif isNested then
										local sqBox = Instance.new('Frame')
										sqBox.Name = 'SqBox'
										sqBox.AnchorPoint = Vector2.new(0.5, 0.5)
										sqBox.Position = UDim2.fromScale(0.5 + offX, 0.5 + offY)
										sqBox.Size = UDim2.fromScale(1, 1)
										sqBox.BackgroundTransparency = 1
										sqBox.ZIndex = zLayer
										sqBox.Parent = lFrame
										addSquare(sqBox)

										for k = 1, copyCount do
											local copyHolder = Instance.new('Frame')
											copyHolder.Name = 'Copy_' .. tostring(k)
											copyHolder.AnchorPoint = Vector2.new(0.5, 0.5)
											copyHolder.Position = UDim2.fromScale(0.5, 0.5)
											copyHolder.BackgroundTransparency = 1
											copyHolder.BorderSizePixel = 0
											copyHolder.ZIndex = zLayer
											copyHolder.Parent = sqBox

											if decalImgId then
												local imgEl = Instance.new('ImageLabel')
												imgEl.Name = 'DecalImg'
												imgEl.AnchorPoint = Vector2.new(0.5, 0.5)
												imgEl.Position = UDim2.fromScale(0.5, 0.5)
												imgEl.Size = UDim2.fromScale(1, 1)
												imgEl.BackgroundTransparency = 1
												imgEl.BorderSizePixel = 0
												imgEl.Image = decalImgId
												imgEl.ScaleType = Enum.ScaleType.Fit
												imgEl.ZIndex = zLayer
												imgEl.Parent = copyHolder
											elseif sh == 'square' or sh == 'diamond' then
												addHollowBoxBars(copyHolder, 10)
											elseif sh == 'rings' then

												local SEGS = 16
												for s = 1, SEGS do
													local ang = (s - 0.5) * (math.pi * 2 / SEGS)
													local seg = Instance.new('Frame')
													seg.Name = 'B_' .. tostring(s)
													seg.AnchorPoint = Vector2.new(0.5, 0.5)
													seg.Position = UDim2.fromScale(0.5 + math.cos(ang) * 0.48, 0.5 + math.sin(ang) * 0.48)
													seg.Size = UDim2.new(0.21, 0, 0, 10)
													seg.Rotation = math.deg(ang) + 90
													seg.BorderSizePixel = 0
													seg.ZIndex = zLayer
													seg.Parent = copyHolder
												end
											elseif sh == 'octagon' then
												for s = 1, 2 do
													local sub = Instance.new('Frame')
													sub.Name = 'Sub_' .. tostring(s)
													sub.AnchorPoint = Vector2.new(0.5, 0.5)
													sub.Position = UDim2.fromScale(0.5, 0.5)
													sub.Size = UDim2.fromScale(1, 1)
													sub.Rotation = (s == 2) and 45 or 0
													sub.BackgroundTransparency = 1
													sub.BorderSizePixel = 0
													sub.ZIndex = zLayer
													sub.Parent = copyHolder
													addHollowBoxBars(sub, 9)
												end
											elseif sh == 'star' or sh == 'cross' then
												local blades = (sh == 'star') and 4 or 2
												for b = 1, blades do
													local bl = Instance.new('Frame')
													bl.Name = 'B_' .. tostring(b)
													bl.AnchorPoint = Vector2.new(0.5, 0.5)
													bl.Position = UDim2.fromScale(0.5, 0.5)
													bl.Size = UDim2.new(1, 0, 0, 10)
													bl.Rotation = (b - 1) * (180 / blades)
													bl.BorderSizePixel = 0
													bl.ZIndex = zLayer
													bl.Parent = copyHolder
												end
											end
										end
									else
										for k = 1, 8 do
											local el = Instance.new('Frame')
											el.Name = 'El_' .. tostring(k)
											el.AnchorPoint = Vector2.new(0.5, 0.5)
											el.BorderSizePixel = 0
											el.ZIndex = zLayer
											el.Parent = lFrame
										end
									end
								end

								lFrame.ZIndex = zLayer
								lFrame.Visible = (layerAlpha > 0.02)
								if lFrame.Visible then
									local sqBox = lFrame:FindFirstChild('SqBox') or lFrame
									if sqBox ~= lFrame then
										sqBox.Position = UDim2.fromScale(0.5 + offX, 0.5 + offY)
									end
									if blend == 'mask' or blend == 'invertMask' then
										local mCore = lFrame:FindFirstChild('MaskCore')
										if mCore then
											local sz = 0.48 * finalScale
											mCore.Position = UDim2.fromScale(0.5 + offX, 0.5 + offY)
											mCore.Size = UDim2.fromScale(sz, sz)
											mCore.Rotation = (sh == 'diamond' and 45 or 0) + finalRot
											if blend == 'invertMask' then mCore.BackgroundTransparency = finalTrans end
										end
									elseif isNested then
										local baseAngle = (sh == 'diamond') and 45 or 0
										local maxSpan = math.max(0.45, 0.20 + copyCount * spacing)
										for k = 1, copyCount do
											local ch = sqBox:FindFirstChild('Copy_' .. tostring(k))
											if ch then
												local sz
												local edgeFade = 1.0
												if mot == 'zoomOut' then
													local ph = ((lTime * 0.42 + (k - 1) / copyCount) % 1)
													sz = (0.06 + ph * maxSpan) * finalScale
													edgeFade = (ph > 0.85) and ((1 - ph) / 0.15) or ((ph < 0.08) and (ph / 0.08) or 1)
												elseif mot == 'zoomIn' then
													local ph = 1 - ((lTime * 0.42 + (k - 1) / copyCount) % 1)
													sz = (0.06 + ph * maxSpan) * finalScale
													edgeFade = (ph > 0.85) and ((1 - ph) / 0.15) or ((ph < 0.08) and (ph / 0.08) or 1)
												else
													sz = (0.14 + (k - 1) * spacing) * finalScale
												end
												ch.Size = UDim2.fromScale(sz, sz)
												ch.Rotation = baseAngle + finalRot + (k - 1) * rotStep
												local tr = 1 - math.clamp(layerAlpha * edgeFade, 0, 1)
												local dImg = ch:FindFirstChild('DecalImg')
												if dImg and dImg:IsA('ImageLabel') then
													dImg.ImageColor3 = layerCol
													dImg.ImageTransparency = tr
												else
													for _, bar in ipairs(ch:GetDescendants()) do
														if bar:IsA('Frame') and bar.Name:sub(1, 2) == 'B_' then
															bar.BackgroundColor3 = layerCol
															bar.BackgroundTransparency = tr
														end
													end
												end
											end
										end
									else
										for k = 1, 8 do
											local el = lFrame:FindFirstChild('El_' .. tostring(k))
											if el then
												el.BackgroundColor3 = layerCol
												el.BackgroundTransparency = finalTrans
												if sh == 'bars' then
													local h = math.clamp((0.15 + 0.8 * math.abs(math.sin(lTime * 3.5 + k * 0.7))) * finalScale, 0.05, 1)
													el.AnchorPoint = Vector2.new(0.5, 1)
													el.Position = UDim2.fromScale((k - 0.5) / 8, 1)
													el.Size = UDim2.fromScale(0.085, h)
												elseif sh == 'stripes' or sh == 'scanlines' then
													local p = ((lTime * 0.4 + k / 8) % 1)
													el.Position = (sh == 'scanlines') and UDim2.fromScale(0.5, p) or UDim2.fromScale(p, 0.5)
													el.Size = (sh == 'scanlines') and UDim2.fromScale(1, 0.04 * finalScale) or UDim2.fromScale(0.06 * finalScale, 1.4)
													el.Rotation = (sh == 'stripes') and (25 + finalRot) or finalRot
												else
													local gx = ((k - 1) % 4)
													local gy = math.floor((k - 1) / 4)
													el.Position = UDim2.fromScale((gx + 0.5) / 4, (gy + 0.5) / 2)
													el.Size = UDim2.fromScale(0.18 * finalScale, 0.30 * finalScale)
													el.Rotation = finalRot
												end
											end
										end
									end
								end
							end
						end
					end
				end
			end
		end
	end)
end

local function handleAction(plr, kind, payload)
	if not checkSecurity(plr) then
		return
	end

	if kind == 'showfileOp' and type(payload) == 'table' then
		if not canPlayer(plr, 'editLayout') and not canPlayer(plr, 'showfile') then return end
		if state.showfile then
			local ok, conflict = common.applyShowfileOp(state.showfile, payload)
			if ok then
				state.saveDirty = true
				if conflict then
					remotes.Dispatch:FireAllClients('showfileUpdate', state.showfile, -1)
				else
					remotes.Dispatch:FireAllClients('showfileOp', payload, plr.UserId)
				end
			elseif conflict then
				remotes.Dispatch:FireClient(plr, 'showfileUpdate', state.showfile, -1)
			end
		end
	elseif kind == 'showfileUpdate' and type(payload) == 'table' then
		if not canPlayer(plr, 'editLayout') and not canPlayer(plr, 'showfile') then return end
		state.showfile = payload
		state.saveDirty = true
		remotes.Dispatch:FireAllClients('showfileUpdate', payload, plr.UserId)
	elseif kind == 'clock' then
		if not canPlayer(plr, 'changeClock') then return end
		local hour = tonumber(payload)
		if hour then
			applyClockTime(hour)
			remotes.Dispatch:FireAllClients('clock', hour, plr.UserId)
		end
	elseif kind == 'blackout' then
		if not canPlayer(plr, 'blackout') then return end
		state.blackout = (payload == true) or (type(payload) == 'table' and payload.value == true)
		remotes.Dispatch:FireAllClients('blackout', state.blackout, plr.UserId)
	elseif kind == 'fader' and type(payload) == 'table' then
		state.faderValues[payload.key] = payload.value
		remotes.Dispatch:FireAllClients('fader', payload, plr.UserId)
	elseif kind == 'speed' and type(payload) == 'table' and payload.key then
		local bpmVal = tonumber(payload.bpm) or 120
		state.speedStates[payload.key] = {
			bpm = bpmVal,
			mult = tonumber(payload.mult) or 1.0,
			paused = payload.paused == true,
		}
		state.faderValues[payload.key] = bpmVal
		remotes.Dispatch:FireAllClients('speed', payload, plr.UserId)
	elseif kind == 'bpm' and type(payload) == 'table' then
		state.bpmValues[payload.windowId] = payload.bpm
		remotes.Dispatch:FireAllClients('bpm', payload, plr.UserId)
	elseif kind == 'clockWidget' and type(payload) == 'table' then
		state.clockStates[payload.windowId] = payload.state
		remotes.Dispatch:FireAllClients('clockWidget', payload, plr.UserId)
	elseif kind == 'effect' and type(payload) == 'table' then
		local isSingle = false
		if payload.active and payload.data and type(payload.data.layers) == 'table' then
			for _, l in payload.data.layers do
				if l.singleShot then
					isSingle = true
					break
				end
			end
		end
		if payload.active and not isSingle then
			state.activeEffects[payload.key] = payload
		elseif not payload.active then
			state.activeEffects[payload.key] = nil
		end
		remotes.Dispatch:FireAllClients('effect', payload, plr.UserId)
	elseif kind == 'step' and type(payload) == 'table' then
		remotes.Dispatch:FireAllClients('step', payload, plr.UserId)
	elseif kind == 'position' and type(payload) == 'table' then
		table.insert(state.attrStates, {kind = 'position', payload = common.deepCopy(payload)})
		if #state.attrStates > 200 then table.remove(state.attrStates, 1) end
		remotes.Dispatch:FireAllClients('position', payload, plr.UserId)
	elseif kind == 'attr' and type(payload) == 'table' then
		table.insert(state.attrStates, {kind = 'attr', payload = common.deepCopy(payload)})
		if #state.attrStates > 200 then table.remove(state.attrStates, 1) end
		remotes.Dispatch:FireAllClients('attr', payload, plr.UserId)
	elseif kind == 'locate' and type(payload) == 'table' then
		table.insert(state.attrStates, {kind = 'locate', payload = common.deepCopy(payload)})
		if #state.attrStates > 200 then table.remove(state.attrStates, 1) end
		remotes.Dispatch:FireAllClients('locate', payload, plr.UserId)
	elseif kind == 'baseSnapshot' and type(payload) == 'table' then
		remotes.Dispatch:FireAllClients('baseSnapshot', payload, plr.UserId)
	elseif kind == 'playback' and type(payload) == 'table' then
		remotes.Dispatch:FireAllClients('playback', payload, plr.UserId)
	elseif kind == 'timecode' and type(payload) == 'table' then
		remotes.Dispatch:FireAllClients('timecode', payload, plr.UserId)
	elseif kind == 'follow' and type(payload) == 'table' then
		if payload.mode then
			state.follows[payload.key] = payload
		else
			state.follows[payload.key] = nil
		end
		remotes.Dispatch:FireAllClients('follow', payload, plr.UserId)
	elseif kind == 'pointerPos' and type(payload) == 'table' then
		remotes.Dispatch:FireAllClients('pointerPos', payload, plr.UserId)
	elseif kind == 'hoist' and type(payload) == 'table' then
		handleHoistAction(plr, payload)
	elseif kind == 'sweepColor' and type(payload) == 'table' then
		local w = (payload.which == 'H') and 'H' or 'L'
		if type(payload.rgb) == 'table' then
			state.sweepColors[w] = {
				math.clamp(math.round(tonumber(payload.rgb[1]) or 255), 0, 255),
				math.clamp(math.round(tonumber(payload.rgb[2]) or 255), 0, 255),
				math.clamp(math.round(tonumber(payload.rgb[3]) or 255), 0, 255),
			}
			remotes.Dispatch:FireAllClients('sweepColor', {which = w, rgb = state.sweepColors[w]}, plr.UserId)
		end
	elseif kind == 'crowdState' and type(payload) == 'table' then
		for k, v in pairs(payload) do
			state.crowdState[k] = v
		end
		remotes.Dispatch:FireAllClients('crowdState', state.crowdState, plr.UserId)
	elseif kind == 'camState' and type(payload) == 'table' then
		if not playerHasScope(plr, 'cams') then return end
		for k, v in pairs(payload) do
			state.camState[k] = v
		end
		remotes.Dispatch:FireAllClients('camState', state.camState, plr.UserId)
	elseif kind == 'atmosphere' and type(payload) == 'table' then
		if not canPlayer(plr, 'changeClock') then return end
		state.atmosphereState = payload
		local atmo = lighting:FindFirstChildOfClass('Atmosphere')
		if not atmo then
			atmo = Instance.new('Atmosphere')
			atmo.Parent = lighting
		end
		if payload.density ~= nil then atmo.Density = math.clamp(tonumber(payload.density) or 0.3, 0, 1) end
		if payload.haze ~= nil then atmo.Haze = math.clamp(tonumber(payload.haze) or 0, 0, 10) end
		if type(payload.color) == 'table' then
			atmo.Color = Color3.fromRGB(payload.color[1] or 200, payload.color[2] or 200, payload.color[3] or 210)
		end
		if payload.brightness ~= nil then lighting.Brightness = math.clamp(tonumber(payload.brightness) or 2, 0, 10) end
		if payload.clockTime ~= nil then
			state.clockHour = tonumber(payload.clockTime) or state.clockHour
			lighting.ClockTime = state.clockHour
		end
		remotes.Dispatch:FireAllClients('atmosphere', payload, plr.UserId)
	elseif kind == 'addon' and type(payload) == 'table' then
		handleAddonAction(plr, payload)
	end
end

local function handleShowfileInvoke(plr, action, arg)
	if action == 'loadTDCache' then
		local cid = tostring(arg or ''):gsub('[^%w_%-]', '')
		if #cid == 0 or #cid > 44 then return {ok = false} end
		local mem = state.tdCache[cid]
		if type(mem) == 'table' and type(mem.frames) == 'table' and #mem.frames > 0 then
			return {ok = true, w = mem.w, h = mem.h, frames = mem.frames}
		end
		local okMan, man = pcall(function()
			return dataService:GetDataStore('blur_v1_tdcache'):GetAsync(cid)
		end)
		if okMan and type(man) == 'table' and tonumber(man.chunks) and man.chunks >= 1 then
			local allFrames = {}
			local ds = dataService:GetDataStore('blur_v1_tdcache')
			for ci = 1, math.min(16, math.floor(man.chunks)) do
				local okPart, chunk = pcall(function() return ds:GetAsync(cid .. '_p' .. ci) end)
				if okPart and type(chunk) == 'table' then
					for _, s in ipairs(chunk) do table.insert(allFrames, s) end
				else
					return {ok = false}
				end
			end
			if #allFrames > 0 then
				state.tdCache[cid] = {w = man.w, h = man.h, frames = allFrames}
				return {ok = true, w = man.w, h = man.h, frames = allFrames}
			end
		end
		return {ok = false}
	end

	if not checkSecurity(plr) then
		return {ok = false, message = 'unauthorized'}
	end

	if action == 'inspectFlux' then

		local out = {showName = tostring(arg or 'show'), buckets = {}}
		local bucketKeys = {'groups', 'effects', 'macros', 'positions', 'keybinds', 'pages', 'faders', 'merge'}
		for _, bk in ipairs(bucketKeys) do
			local ok, val = pcall(function()
				local ds = dataService:GetDataStore('flux kit', bk)
				return ds:GetAsync(out.showName)
			end)
			if ok and type(val) == 'table' then
				out.buckets[bk] = val
			end
		end
		return {ok = true, data = out}
	end

	if action == 'saveTDCache' then
		if not playerHasScope(plr, 'display') then
			return {ok = false, message = 'restricted'}
		end
		if type(arg) ~= 'table' or type(arg.id) ~= 'string' or type(arg.frames) ~= 'table' or #arg.frames == 0 or #arg.frames > 90 then
			return {ok = false}
		end
		local cid = arg.id:gsub('[^%w_%-]', '')
		if #cid == 0 or #cid > 44 then return {ok = false} end
		local w = math.clamp(math.floor(tonumber(arg.w) or 64), 32, 512)
		local h = math.clamp(math.floor(tonumber(arg.h) or 64), 32, 512)
		state.tdCache[cid] = {w = w, h = h, frames = arg.frames}
		task.spawn(function()
			local ds = dataService:GetDataStore('blur_v1_tdcache')
			local chunks = {}
			local curChunk, curBytes = {}, 0
			for _, fStr in ipairs(arg.frames) do
				if type(fStr) == 'string' then
					if curBytes + #fStr > 2200000 and #curChunk > 0 then
						table.insert(chunks, curChunk)
						curChunk, curBytes = {}, 0
					end
					table.insert(curChunk, fStr)
					curBytes += #fStr
				end
			end
			if #curChunk > 0 then table.insert(chunks, curChunk) end
			local allOk = true
			for ci, ch in ipairs(chunks) do
				local okW = pcall(function() ds:SetAsync(cid .. '_p' .. ci, ch) end)
				if not okW then allOk = false; break end
			end
			if allOk and #chunks > 0 then
				pcall(function() ds:SetAsync(cid, {w = w, h = h, chunks = #chunks, savedAt = os.time()}) end)
			end
		end)
		return {ok = true}
	end

	if action ~= 'listHistory' and not canPlayer(plr, 'showfile') then
		return {ok = false, title = 'Restricted', message = 'you do not have permission to access showfiles'}
	end

	if action == 'save' or action == 'quickSave' then
		recordHistorySnapshot(action == 'quickSave' and 'quick' or 'manual')
		local ok = saveShowfileToStore()
		remotes.Dispatch:FireAllClients('showfileMeta', {
			lastSaved = state.lastSaved,
			autosave = state.autosave,
			autosaveIntervalMin = state.autosaveIntervalMin or 5,
			autoSaved = true,
			pillText = 'Saved',
		})
		return {
			ok = ok,
			lastSaved = state.lastSaved,
			autosave = state.autosave,
			message = ok and (action == 'quickSave' and 'quick snapshot saved' or 'data was saved') or 'failed to save data (check api services)',
		}
	elseif action == 'listHistory' then
		local list = {}
		for _, entry in state.history do
			local tabCount = 0
			local winCount = 0
			if entry.data and entry.data.tabs then
				for _, t in entry.data.tabs do
					tabCount += 1
					for _, p in (t.pages or {}) do
						winCount += (p.windows and #p.windows or 0)
					end
				end
			end
			table.insert(list, {
				id = entry.id,
				savedAt = entry.savedAt,
				source = entry.source or 'manual',
				tabCount = tabCount,
				winCount = winCount,
			})
		end
		return {ok = true, history = list}
	elseif action == 'restoreHistory' then
		local targetEntry = nil
		for _, entry in state.history do
			if entry.id == arg then
				targetEntry = entry
				break
			end
		end
		if not targetEntry or type(targetEntry.data) ~= 'table' then
			return {ok = false, message = 'version snapshot not found'}
		end
		if state.saveDirty then
			recordHistorySnapshot('pre-restore')
		end
		state.showfile = common.deepCopy(targetEntry.data)
		table.clear(state.activeEffects)
		table.clear(state.follows)
		table.clear(state.attrStates)
		table.clear(state.attrStates)
		state.saveDirty = true
		remotes.Dispatch:FireAllClients('showfileUpdate', state.showfile, 0)
		remotes.Dispatch:FireAllClients('showfileMeta', {
			lastSaved = state.lastSaved,
			autosave = state.autosave,
		})
		return {
			ok = true,
			showfile = state.showfile,
			lastSaved = state.lastSaved,
			autosave = state.autosave,
			message = 'restored snapshot',
		}
	elseif action == 'toggleAutosave' then
		local wasDirty = state.saveDirty
		state.autosave = not state.autosave
		saveShowfileToStore()
		state.saveDirty = wasDirty
		remotes.Dispatch:FireAllClients('showfileMeta', {
			lastSaved = state.lastSaved,
			autosave = state.autosave,
			autosaveIntervalMin = state.autosaveIntervalMin or 5,
		})
		return {
			ok = true,
			autosave = state.autosave,
			autosaveIntervalMin = state.autosaveIntervalMin or 5,
			lastSaved = state.lastSaved,
			message = state.autosave and 'autosave was enabled' or 'autosave was disabled',
		}
	elseif action == 'setAutosaveInterval' then
		local wasDirty = state.saveDirty
		local mins = math.clamp(math.round(tonumber(arg) or 5), 1, 60)
		state.autosaveIntervalMin = mins
		saveShowfileToStore()
		state.saveDirty = wasDirty
		remotes.Dispatch:FireAllClients('showfileMeta', {
			lastSaved = state.lastSaved,
			autosave = state.autosave,
			autosaveIntervalMin = state.autosaveIntervalMin,
		})
		return {
			ok = true,
			autosave = state.autosave,
			autosaveIntervalMin = state.autosaveIntervalMin,
			message = `autosave interval set to {mins} min`,
		}
	elseif action == 'clearShowData' then
		stopGifRun(nil)
		state.showfile = {
			schema = presetShowfile.schema,
			tabs = {
				t1 = {
					name = 'Main',
					pages = {
						{name = 'Page 1', windows = {}},
					},
				},
			},
			tabOrder = {'t1'},
			activeTab = 't1',
			keybinds = {},
			customGifs = {},
			customFireworks = {},
			customGobos = {},
		}
		table.clear(state.activeEffects)
		table.clear(state.follows)
		table.clear(state.attrStates)
		table.clear(state.history)
		state.saveDirty = true
		saveShowfileToStore()
		remotes.Dispatch:FireAllClients('showfileUpdate', state.showfile, 0)
		remotes.Dispatch:FireAllClients('showfileMeta', {
			lastSaved = state.lastSaved,
			autosave = state.autosave,
			autosaveIntervalMin = state.autosaveIntervalMin or 5,
		})
		return {
			ok = true,
			showfile = state.showfile,
			lastSaved = state.lastSaved,
			autosave = state.autosave,
			message = 'show data cleared to blank baseline',
		}
	elseif action == 'restoreSaved' then
		local loaded = loadShowfileFromStore()
		table.clear(state.activeEffects)
		table.clear(state.follows)
		table.clear(state.attrStates)
		remotes.Dispatch:FireAllClients('showfileUpdate', state.showfile, 0)
		remotes.Dispatch:FireAllClients('showfileMeta', {
			lastSaved = state.lastSaved,
			autosave = state.autosave,
		})
		return {
			ok = true,
			loaded = loaded,
			showfile = state.showfile,
			lastSaved = state.lastSaved,
			autosave = state.autosave,
		}
	elseif action == 'restorePreset' then
		state.showfile = common.deepCopy(presetShowfile)
		table.clear(state.activeEffects)
		table.clear(state.follows)
		table.clear(state.attrStates)
		state.saveDirty = true
		remotes.Dispatch:FireAllClients('showfileUpdate', state.showfile, 0)
		return {
			ok = true,
			showfile = state.showfile,
			lastSaved = state.lastSaved,
			autosave = state.autosave,
		}
	elseif action == 'listShowfiles' then
		local list = {}
		local seen = {}
		local function addName(n)
			local clean = tostring(n or ''):gsub('^%s+', ''):gsub('%s+$', '')
			if #clean > 0 and not seen[clean] then
				seen[clean] = true
				table.insert(list, clean)
			end
		end
		addName('show')
		addName(state.showfileName)
		local ok, savedIdx = pcall(function()
			return dataService:GetDataStore(storeName, 'showfiles'):GetAsync('__index__')
		end)
		if ok and type(savedIdx) == 'table' then
			for _, n in ipairs(savedIdx) do addName(n) end
		end
		for _, n in ipairs(state.showfileIndex or {}) do addName(n) end
		table.sort(list)
		state.showfileIndex = list
		return {ok = true, active = state.showfileName, list = list}
	elseif action == 'switchShowfile' then
		local newName = tostring(arg or ''):gsub('^%s+', ''):gsub('%s+$', '')
		if #newName == 0 or newName == '__index__' then
			return {ok = false, message = 'invalid showfile name'}
		end

		if state.saveDirty then saveShowfileToStore() end
		state.showfileName = newName
		if state.options and state.options.showfile then
			state.options.showfile.name = newName
		end
		local okLoad, saved = pcall(function()
			return dataService:GetDataStore(storeName, 'showfiles'):GetAsync(newName)
		end)
		if okLoad and type(saved) == 'table' and type(saved.data) == 'table' then
			state.showfile = saved.data
			state.lastSaved = saved.savedAt or 0
		else
			state.showfile = common.deepCopy(presetShowfile)
			state.lastSaved = 0
		end
		if not table.find(state.showfileIndex, newName) then
			table.insert(state.showfileIndex, newName)
			pcall(function()
				dataService:GetDataStore(storeName, 'showfiles'):SetAsync('__index__', state.showfileIndex)
			end)
		end
		table.clear(state.activeEffects)
		table.clear(state.follows)
		table.clear(state.attrStates)
		state.saveDirty = false
		remotes.Dispatch:FireAllClients('showfileUpdate', state.showfile, 0)
		remotes.Dispatch:FireAllClients('showfileMeta', {
			showfileName = state.showfileName,
			lastSaved = state.lastSaved,
			autosave = state.autosave,
		})
		return {ok = true, showfileName = state.showfileName, showfile = state.showfile, lastSaved = state.lastSaved, message = 'switched to ' .. newName}
	elseif action == 'deleteShowfile' then
		local delName = tostring(arg or ''):gsub('^%s+', ''):gsub('%s+$', '')
		if #delName == 0 or delName == state.showfileName or delName == 'show' then
			return {ok = false, message = 'cannot delete active or default showfile'}
		end
		pcall(function()
			dataService:GetDataStore(storeName, 'showfiles'):RemoveAsync(delName)
		end)
		local idx = table.find(state.showfileIndex, delName)
		if idx then table.remove(state.showfileIndex, idx) end
		pcall(function()
			dataService:GetDataStore(storeName, 'showfiles'):SetAsync('__index__', state.showfileIndex)
		end)
		return {ok = true, message = 'deleted showfile ' .. delName}
	elseif action == 'exportShowfile' then
		local okEnc, jsonStr = pcall(function()
			return httpService:JSONEncode(state.showfile)
		end)
		if not okEnc then
			return {ok = false, message = 'failed to encode showfile'}
		end
		return {ok = true, code = 'BLUR1:' .. jsonStr, showfileName = state.showfileName}
	elseif action == 'importShowfile' then
		local raw = tostring(arg or ''):gsub('^%s+', ''):gsub('%s+$', '')
		if raw:sub(1, 6) == 'BLUR1:' then
			raw = raw:sub(7)
		end
		local okDec, parsed = pcall(function()
			return httpService:JSONDecode(raw)
		end)
		if not okDec or type(parsed) ~= 'table' or type(parsed.tabs) ~= 'table' then
			return {ok = false, message = 'invalid Blur v1 showfile string'}
		end
		recordHistorySnapshot('pre-import')
		state.showfile = parsed
		table.clear(state.activeEffects)
		table.clear(state.follows)
		table.clear(state.attrStates)
		state.saveDirty = true
		remotes.Dispatch:FireAllClients('showfileUpdate', state.showfile, 0)
		return {ok = true, showfile = state.showfile, message = 'imported showfile cleanly'}
	end

	return {ok = false, message = 'unknown action'}
end

local function handleWhitelistInvoke(plr, action, targetName, roleOrPerms)
	if not checkSecurity(plr) then
		return {ok = false, message = 'unauthorized'}
	end

	local caller = state.users[tostring(plr.UserId)]
	if action == 'view' then
		return {ok = true, users = buildUserList()}
	end

	if not canPlayer(plr, 'manageWhitelist') then
		return {
			ok = false,
			title = "can't go here",
			message = "you don't have permission to alter the whitelist",
		}
	end

	local target = nil
	local needle = tostring(targetName or ''):lower()
	for _, p in players:GetPlayers() do
		if p.Name:lower() == needle or p.DisplayName:lower() == needle then
			target = p
			break
		end
	end

	if not target then
		return {ok = false, title = 'not found', message = "couldn't find that player in the server"}
	end

	local targetId = tostring(target.UserId)

	if action == 'unlock' then
		if state.users[targetId] then
			return {ok = false, title = 'already unlocked', message = 'this player already has access'}
		end
		local perms = normalizePerms(roleOrPerms, isServerOwner(target))
		state.manual[targetId] = true
		state.users[targetId] = {
			id = target.UserId,
			name = target.Name,
			displayName = target.DisplayName,
			manual = true,
			isOwner = perms.isOwner == true,
			perms = perms,
		}
		remotes.Dispatch:FireClient(target, 'whitelistState', {unlocked = true, manual = true, perms = perms})
		remotes.Dispatch:FireAllClients('usersUpdate', buildUserList())
		return {ok = true, title = 'success', message = `unlocked {target.Name} ({perms.role})`}
	elseif action == 'setRole' then
		local existing = state.users[targetId]
		if not existing then
			return {ok = false, title = 'not unlocked', message = 'unlock this player first'}
		end
		if existing.isOwner or isServerOwner(target) then
			return {ok = false, title = "can't edit", message = "the server owner always keeps full control"}
		end
		local perms = normalizePerms(roleOrPerms, false)
		existing.perms = perms
		remotes.Dispatch:FireClient(target, 'whitelistState', {unlocked = true, manual = existing.manual == true, perms = perms})
		remotes.Dispatch:FireAllClients('usersUpdate', buildUserList())
		return {ok = true, title = 'success', message = `updated {target.Name} to {perms.role}`}
	elseif action == 'lock' then
		if not state.users[targetId] then
			return {ok = false, title = 'already locked', message = "this player doesn't have access"}
		end
		if state.users[targetId].isOwner or isServerOwner(target) then
			return {ok = false, title = "can't lock", message = "the server owner cannot be locked"}
		end
		if not state.manual[targetId] and not (caller and caller.isOwner) then
			return {ok = false, title = "can't lock", message = "access added by the kit can't be removed"}
		end
		state.manual[targetId] = nil
		state.users[targetId] = nil
		remotes.Dispatch:FireClient(target, 'whitelistState', {unlocked = false, manual = false, perms = nil})
		remotes.Dispatch:FireAllClients('usersUpdate', buildUserList())
		return {ok = true, title = 'success', message = `locked {target.Name}`}
	end

	return {ok = false, message = 'unknown action'}
end

function server.start(version, kitIndex)
	state.version = version or '5'
	state.kitIndex = kitIndex or 1
	state.options = loadOptions()
	state.individualRaycast = (state.options.fixtures and state.options.fixtures.individualRaycast == true) or false
	state.reducerEnabled = not (state.options.fixtures and state.options.fixtures.reducer == false)

	loadShowfileFromStore()

	local function buildDependencyChecks()
		local checks = {}
		local streamingOff = (workspace.StreamingEnabled == false)
		table.insert(checks, {
			id = 'streaming',
			name = 'Workspace StreamingEnabled',
			required = true,
			ok = streamingOff,
			status = streamingOff and 'OFF (Ready)' or 'ON (Must be OFF)',
			fix = 'Select Workspace in Explorer -> Properties -> uncheck StreamingEnabled, save the place, and run again.',
		})

		local dsOk = not state.showfileLoadFailed
		local dsDetail = dsOk and 'Connected' or (state.showfileLoadError or 'DataStore API unavailable')
		table.insert(checks, {
			id = 'datastore',
			name = 'DataStore / Studio API Services',
			required = true,
			ok = dsOk,
			status = dsOk and 'Enabled (Ready)' or 'Disabled / Unreachable',
			fix = 'Open Game Settings -> Security -> enable "Enable Studio Access to API Services" (place must be published to Roblox), Save, and run again.',
			detail = dsDetail,
		})

		local rigOk = (kitFolder:FindFirstChild('Rig') ~= nil) and (kitFolder:FindFirstChild('Displays') ~= nil)
		table.insert(checks, {
			id = 'structure',
			name = 'Stage Rig & Console Displays',
			required = true,
			ok = rigOk,
			status = rigOk and 'Found (Ready)' or 'Missing Rig or Displays folder',
			fix = 'Ensure Stages > Main contains both a "Rig" folder and a "Displays" folder, save the place, and run again.',
		})

		local textChatOk = true
		pcall(function()
			local tcs = game:GetService('TextChatService')
			textChatOk = (tcs.ChatVersion == Enum.ChatVersion.TextChatService)
		end)
		table.insert(checks, {
			id = 'textchat',
			name = 'TextChatService (Chat Commands)',
			required = false,
			ok = textChatOk,
			status = textChatOk and 'Enabled (Ready)' or 'LegacyChatService active',
			fix = 'Select TextChatService -> set ChatVersion to TextChatService for ;chat commands, save, and run again.',
		})

		return checks
	end

	remotes.Handshake.OnServerInvoke = function(plr)
		local uid = tostring(plr.UserId)
		local u = state.users[uid]
		return {
			version = state.version,
			unlocked = u ~= nil,
			manual = u and u.manual == true or false,
			perms = u and u.perms or nil,
			depChecks = buildDependencyChecks(),
			showfile = state.showfile,
			showfileName = state.showfileName,
			lastSaved = state.lastSaved,
			autosave = state.autosave,
			users = buildUserList(),
			blackout = state.blackout,
			clockHour = state.clockHour,
			activeEffects = state.activeEffects,
			attrStates = state.attrStates,
			follows = state.follows,
			faderValues = state.faderValues,
			bpmValues = state.bpmValues,
			speedStates = state.speedStates,
			clockStates = state.clockStates,
			hoists = buildHoistSnapshotList(),
			activeHoistGroups = state.activeHoistGroups,
			laserState = state.laserState,
			gifState = state.gifState,
			activeGifModels = state.activeGifModels,
			activeGifSlots = state.activeGifSlots,
			sweepColors = state.sweepColors,
			crowdState = state.crowdState,
			camState = state.camState,
			atmosphereState = state.atmosphereState,
			options = {
				beams = state.options.fixtures and state.options.fixtures.beams ~= false,
				individualRaycast = state.individualRaycast == true,
				reducer = state.reducerEnabled ~= false,
				wallpaper = state.options.canvas and state.options.canvas.wallpaper or '',
				wallpaperTransparency = state.options.canvas and state.options.canvas.wallpaperTransparency or 0.65,
				startDocked = state.options.canvas and state.options.canvas.startDocked == true,
				locale = {
					default = state.options.locale and state.options.locale.default or 'en',
				},
			},
		}
	end

	remotes.Dispatch.OnServerEvent:Connect(handleAction)
	remotes.ShowStore.OnServerInvoke = handleShowfileInvoke
	remotes.AccessControl.OnServerInvoke = handleWhitelistInvoke

	task.spawn(function()
		local repStorage = game:GetService('ReplicatedStorage')
		if repStorage:FindFirstChild('BlurMapSnapshot') then return end
		local snapModel = Instance.new('Model')
		snapModel.Name = 'BlurMapSnapshot'
		local playerChars = {}
		for _, p in ipairs(players:GetPlayers()) do
			if p.Character then playerChars[p.Character] = true end
		end
		local added = 0
		local skipRoot = {Blur = true, BlurPools = true, BlurPyroRuntime = true}
		for _, child in ipairs(workspace:GetChildren()) do
			if not skipRoot[child.Name] and not playerChars[child] and not child:IsA('Terrain') and not child:IsA('Camera') then
				local list = child:IsA('BasePart') and {child} or child:GetDescendants()
				for _, inst in ipairs(list) do
					if inst:IsA('BasePart') and not inst:IsA('Terrain') and inst.Transparency < 0.99 then
						local p = nil
						if inst:IsA('Part') then
							p = Instance.new('Part')
							p.Shape = inst.Shape
						else

							p = Instance.new('Part')
						end
						p.Name = 'S'
						p.Anchored = true
						p.CanCollide = false
						p.CanTouch = false
						p.CanQuery = false
						p.CastShadow = false
						p.CFrame = inst.CFrame
						p.Size = inst.Size
						p.Color = inst.Color
						p.Material = inst.Material
						p.Transparency = inst.Transparency
						p.Parent = snapModel
						added += 1
						if added % 350 == 0 then task.wait() end
						if added >= 1800 then break end
					end
				end
			end
			if added >= 1800 then break end
		end
		snapModel.Parent = repStorage
	end)

	do
		local rig = getRigRoot()
		if rig then
			local seenIds = {}
			local function ensureUniqueFid(unitModel)
				if not (unitModel:IsA('Model') or unitModel:IsA('BasePart')) then return end
				local cur = unitModel:GetAttribute('BlurFixtureId')
				if type(cur) ~= 'string' or #cur == 0 or seenIds[cur] then
					local fresh = httpService:GenerateGUID(false)
					unitModel:SetAttribute('BlurFixtureId', fresh)
					seenIds[fresh] = true
				else
					seenIds[cur] = true
				end
			end
			local mainF = rig:FindFirstChild('main')
			if mainF then
				for _, typeF in ipairs(mainF:GetChildren()) do
					for _, unitModel in ipairs(typeF:GetChildren()) do
						ensureUniqueFid(unitModel)
					end
				end
			end
			for _, subName in ipairs({'hoist', 'pyro', 'fireworks', 'drones', 'speakers'}) do
				local subF = rig:FindFirstChild(subName)
				if subF then
					for _, unitModel in ipairs(subF:GetChildren()) do
						if unitModel:IsA('Folder') and not unitModel:FindFirstChild('use') then
							for _, nested in ipairs(unitModel:GetChildren()) do
								ensureUniqueFid(nested)
							end
						elseif unitModel.Name ~= 'Positions' then
							ensureUniqueFid(unitModel)
						end
					end
				end
			end
		end
	end

	task.spawn(function()
		local lastAutoTick = os.time()
		while true do
			task.wait(5)
			local intervalSec = math.max(60, (tonumber(state.autosaveIntervalMin) or 5) * 60)
			if state.autosave and state.saveDirty and not state.showfileLoadFailed and (os.time() - lastAutoTick) >= intervalSec then
				lastAutoTick = os.time()
				recordHistorySnapshot('auto')
				if saveShowfileToStore() then
					state.saveDirty = false
					state.lastSaved = os.time()
					remotes.Dispatch:FireAllClients('showfileMeta', {
						lastSaved = state.lastSaved,
						autosave = state.autosave,
						autosaveIntervalMin = state.autosaveIntervalMin or 5,
						autoSaved = true,
					})
				end
			end
		end
	end)

	players.PlayerAdded:Connect(function(plr)
		evaluatePlayer(plr)
		remotes.Dispatch:FireAllClients('usersUpdate', buildUserList())
		giveClient(plr)
		task.delay(1, function() replayLaserStateTo(plr) end)
	end)

	players.PlayerRemoving:Connect(function(plr)
		state.hoistActions[plr] = nil
		local uid = tostring(plr.UserId)
		if state.users[uid] then
			state.users[uid] = nil
			remotes.Dispatch:FireAllClients('usersUpdate', buildUserList())
		end
	end)

	initializeHoists()
	startHoistAndAddonLoops()

	for _, plr in players:GetPlayers() do
		evaluatePlayer(plr)
		task.spawn(giveClient, plr)
	end

	common.log('server', `running ver. {state.version} for kit {state.kitIndex}`)
end

return server