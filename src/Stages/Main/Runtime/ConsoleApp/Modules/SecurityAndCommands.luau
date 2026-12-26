--[[
  handles Management & Security : role permissions, Gamepass/custom VIP tags, invisible
  access barriers inside Rig.security (so only allowed ranks/VIPs walk through), plus
  built-in show commands
]]
local players = game:GetService('Players')
local textChat = game:GetService('TextChatService')
local runService = game:GetService('RunService')
local userInput = game:GetService('UserInputService')
local marketplace = game:GetService('MarketplaceService')

local sec = {}

local shared = nil
local common = nil
local macrosEngine = nil
local camsEngine = nil

local flyActive = false
local noclipActive = false
local flyConn = nil
local noclipConn = nil

sec.DEFAULT_ROLES = {
	{id = 'owner',    name = 'Owner',       rank = 100, tag = '[OWNER]', color = {255, 210, 80},  gamepassId = 0, groupId = 0, minGroupRank = 255},
	{id = 'admin',    name = 'Admin',       rank = 80,  tag = '[ADMIN]', color = {255, 95, 95},   gamepassId = 0, groupId = 0, minGroupRank = 200},
	{id = 'operator', name = 'Lighting Op', rank = 60,  tag = '[OP]',    color = {95, 185, 255},  gamepassId = 0, groupId = 0, minGroupRank = 100},
	{id = 'vip',      name = 'VIP',         rank = 30,  tag = '[VIP]',   color = {215, 130, 255}, gamepassId = 0, groupId = 0, minGroupRank = 10},
	{id = 'guest',    name = 'Guest',       rank = 0,   tag = '',        color = {180, 185, 195}, gamepassId = 0, groupId = 0, minGroupRank = 0},
}

local function ensureManagementData()
	local sf = shared and shared.showfile
	if not sf then return {roles = sec.DEFAULT_ROLES, walls = {}, userRoles = {}} end
	if type(sf.management) ~= 'table' then
		sf.management = {
			roles = common.deepCopy(sec.DEFAULT_ROLES),
			walls = {},
			userRoles = {},
		}
	end
	sf.management.roles = sf.management.roles or common.deepCopy(sec.DEFAULT_ROLES)
	sf.management.walls = sf.management.walls or {}
	sf.management.userRoles = sf.management.userRoles or {}
	return sf.management
end

function sec.getLocalRank()
	local lp = players.LocalPlayer
	if not lp then return 0 end
	if shared and (shared.perms and shared.perms.isOwner) or (game.CreatorId == lp.UserId) then
		return 100
	end
	local mgmt = ensureManagementData()
	local best = 0
	local assignedId = mgmt.userRoles[tostring(lp.UserId)]
	for _, r in ipairs(mgmt.roles) do
		if assignedId and r.id == assignedId then
			best = math.max(best, tonumber(r.rank) or 0)
		end
		if tonumber(r.gamepassId) and tonumber(r.gamepassId) > 0 then
			local ok, owns = pcall(marketplace.UserOwnsGamePassAsync, marketplace, lp.UserId, tonumber(r.gamepassId))
			if ok and owns then best = math.max(best, tonumber(r.rank) or 0) end
		end
		if tonumber(r.groupId) and tonumber(r.groupId) > 0 then
			local ok, gr = pcall(lp.GetRankInGroup, lp, tonumber(r.groupId))
			if ok and gr >= (tonumber(r.minGroupRank) or 1) then best = math.max(best, tonumber(r.rank) or 0) end
		end
	end
	return best
end

function sec.applySecurityWalls()
	local rig = shared and (shared.rig or (shared.kitFolder and shared.kitFolder:FindFirstChild('Rig')))
	local secFolder = (rig and rig:FindFirstChild('security')) or workspace:FindFirstChild('Security')
	if not secFolder then return end
	local mgmt = ensureManagementData()
	local myRank = sec.getLocalRank()

	for _, d in ipairs(secFolder:GetDescendants()) do
		if d:IsA('BasePart') then
			local cfg = mgmt.walls[d.Name] or {minRank = 30, opaque = true}
			local allowed = (myRank >= (tonumber(cfg.minRank) or 30))
			d.CanCollide = not allowed
			if not allowed and cfg.opaque then
				d.LocalTransparencyModifier = 0
			else
				d.LocalTransparencyModifier = 1
			end
		end
	end
end

local function setFly(on)
	flyActive = on == true
	if flyConn then flyConn:Disconnect(); flyConn = nil end
	local lp = players.LocalPlayer
	local char = lp and lp.Character
	local hrp = char and char:FindFirstChild('HumanoidRootPart')
	local hum = char and char:FindFirstChildOfClass('Humanoid')
	if not flyActive then
		if hrp then
			local bv = hrp:FindFirstChild('BlurFlyVel')
			if bv then bv:Destroy() end
		end
		if hum then hum.PlatformStand = false end
		return
	end
	if not hrp or not hum then return end
	hum.PlatformStand = true
	local bv = hrp:FindFirstChild('BlurFlyVel') or Instance.new('BodyVelocity')
	bv.Name = 'BlurFlyVel'
	bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
	bv.Velocity = Vector3.zero
	bv.Parent = hrp
	flyConn = runService.RenderStepped:Connect(function()
		if not flyActive or not hrp.Parent then setFly(false); return end
		local cam = workspace.CurrentCamera
		local mv = Vector3.zero
		if cam and not userInput:GetFocusedTextBox() then
			if userInput:IsKeyDown(Enum.KeyCode.W) then mv += cam.CFrame.LookVector end
			if userInput:IsKeyDown(Enum.KeyCode.S) then mv -= cam.CFrame.LookVector end
			if userInput:IsKeyDown(Enum.KeyCode.D) then mv += cam.CFrame.RightVector end
			if userInput:IsKeyDown(Enum.KeyCode.A) then mv -= cam.CFrame.RightVector end
			if userInput:IsKeyDown(Enum.KeyCode.E) or userInput:IsKeyDown(Enum.KeyCode.Space) then mv += Vector3.yAxis end
			if userInput:IsKeyDown(Enum.KeyCode.Q) then mv -= Vector3.yAxis end
		end
		bv.Velocity = (mv.Magnitude > 0) and (mv.Unit * 55) or Vector3.zero
	end)
end

local function setNoclip(on)
	noclipActive = on == true
	if noclipConn then noclipConn:Disconnect(); noclipConn = nil end
	if not noclipActive then return end
	noclipConn = runService.Stepped:Connect(function()
		local char = players.LocalPlayer and players.LocalPlayer.Character
		if not char then return end
		for _, p in ipairs(char:GetDescendants()) do
			if p:IsA('BasePart') then p.CanCollide = false end
		end
	end)
end

function sec.showBanner(msg)
	local lp = players.LocalPlayer
	local pgui = lp and lp:FindFirstChildOfClass('PlayerGui')
	if not pgui then return end
	local old = pgui:FindFirstChild('BlurAnnounceGui')
	if old then old:Destroy() end
	local sg = Instance.new('ScreenGui')
	sg.Name = 'BlurAnnounceGui'
	sg.DisplayOrder = 140
	sg.Parent = pgui
	local f = Instance.new('Frame')
	f.AnchorPoint = Vector2.new(0.5, 0)
	f.Position = UDim2.new(0.5, 0, 0, 62)
	f.Size = UDim2.fromOffset(560, 44)
	f.BackgroundColor3 = Color3.fromRGB(16, 18, 24)
	f.BackgroundTransparency = 0.08
	f.BorderSizePixel = 0
	f.Parent = sg
	local c = Instance.new('UICorner'); c.CornerRadius = UDim.new(0, 12); c.Parent = f
	local l = Instance.new('TextLabel')
	l.Size = UDim2.fromScale(1, 1); l.BackgroundTransparency = 1
	l.FontFace = Font.new('rbxasset://fonts/families/GothamSSm.json', Enum.FontWeight.Bold)
	l.Text = tostring(msg); l.TextColor3 = Color3.new(1, 1, 1); l.TextSize = 15; l.Parent = f
	task.delay(4.5, function() if sg and sg.Parent then sg:Destroy() end end)
end

function sec.execute(rawCmd)
	if not (shared and shared.unlocked) then return false end
	local clean = tostring(rawCmd or ''):gsub('^%s+', ''):gsub('%s+$', '')
	local firstChar = clean:sub(1, 1)
	if firstChar == ';' or firstChar == ':' then clean = clean:sub(2) end
	local cmd, rest = clean:match('^(%S+)%s*(.*)$')
	if not cmd then return false end
	cmd = cmd:lower()
	rest = rest or ''

	local isAdmin = (shared.can and shared.can('manageWhitelist')) or (shared.perms and (shared.perms.isOwner or shared.perms.fullControl))

	if cmd == 'fly' then
		if not isAdmin then return false end
		setFly(not flyActive); return true
	elseif cmd == 'unfly' then
		if not isAdmin then return false end
		setFly(false); return true
	elseif cmd == 'noclip' then
		if not isAdmin then return false end
		setNoclip(not noclipActive); return true
	elseif cmd == 'clip' then
		if not isAdmin then return false end
		setNoclip(false); return true
	elseif cmd == 'blackout' then
		if shared.can and not shared.can('blackout') then return false end
		shared.blackout = not shared.blackout
		shared.sendAction('blackout', shared.blackout)
		shared.emit('blackoutChanged', shared.blackout)
		return true
	elseif cmd == 'bpm' and tonumber(rest) then
		local v = math.clamp(tonumber(rest), 20, 300)
		if shared.setMasterBpm then
			shared.setMasterBpm(v, 'command', true)
		else
			shared.sendAction('bpm', {bpm = v, windowId = 'command'})
		end
		return true
	elseif cmd == 'cam' and #rest > 0 and camsEngine then
		if shared.hasScope and not shared.hasScope('cams') then return false end
		camsEngine.setWatching(true)
		camsEngine.triggerCue('cmd_cam_' .. rest, {name = rest, fromCam = rest, toCam = rest, ease = 'cut', fov = 70, targetMode = 'stage'}, true)
		return true
	elseif cmd == 'macro' and #rest > 0 and macrosEngine then
		return macrosEngine.runByName(rest)
	elseif cmd == 'announce' or cmd == 'h' or cmd == 'kick' or cmd == 'tp' or cmd == 'bring' or cmd == 'god' or cmd == 'respawn' or cmd == 're' or cmd == 'speed' or cmd == 'lockserver' or cmd == 'unlockserver' then
		if not isAdmin then return false end
		shared.sendAddonAction('command', {cmd = cmd, arg = rest})
		return true
	end
	return false
end

function sec.openManagementModal(modalHost)
	local mgmt = ensureManagementData()
	local function makeCorner(p, r) local c = Instance.new('UICorner'); c.CornerRadius = UDim.new(0, r or 10); c.Parent = p; return c end
	local function makeStroke(p, col, thick, trans)
		local s = Instance.new('UIStroke'); s.Color = col or common.color.stroke; s.Thickness = thick or 1.2
		s.Transparency = trans or 0.25; s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.BorderStrokePosition = Enum.BorderStrokePosition.Inner; s.Parent = p; return s
	end

	local function openSelf(noAnim)
		table.sort(mgmt.roles, function(a, b) return (tonumber(a.rank) or 0) > (tonumber(b.rank) or 0) end)
		local modal = modalHost:openCustom({
			title = 'management: roles, tags & rig.security',
			subtitle = 'Discord-style role hierarchy, Gamepass/Group auto-assign, and Rig.security invisible barrier rules',
			width = 920,
			height = 600,
			noAnim = noAnim == true,
			actions = {
				{kind = 'close'},
				{
					kind = 'accept',
					tooltip = 'save management',
					onClick = function()
						shared.commitShowfile()
						sec.applySecurityWalls()
						modalHost:closeTop()
					end,
				},
			},
		})
		local body = modal.body

		local scroll = Instance.new('ScrollingFrame')
		scroll.Size = UDim2.fromScale(1, 1)
		scroll.BackgroundTransparency = 1
		scroll.BorderSizePixel = 0
		scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
		scroll.CanvasSize = UDim2.fromOffset(0, 0)
		scroll.ScrollBarThickness = 5
		scroll.ZIndex = 6
		scroll.Parent = body
		local ll = Instance.new('UIListLayout'); ll.Padding = UDim.new(0, 8); ll.SortOrder = Enum.SortOrder.LayoutOrder; ll.Parent = scroll

		local ord = 0
		local function addHdr(txt)
			ord += 1
			local l = Instance.new('TextLabel')
			l.LayoutOrder = ord; l.Size = UDim2.new(1, -8, 0, 26); l.BackgroundTransparency = 1
			l.FontFace = common.font.bold; l.Text = txt; l.TextColor3 = common.color.textSoft; l.TextSize = 14
			l.TextXAlignment = Enum.TextXAlignment.Left; l.ZIndex = 7; l.Parent = scroll
		end

		addHdr('ROLES & AUTO-ASSIGN (Gamepass ID / Group ID / Rank Priority)')
		for idx, r in ipairs(mgmt.roles) do
			ord += 1
			local row = Instance.new('Frame')
			row.LayoutOrder = ord; row.Size = UDim2.new(1, -8, 0, 48); row.BackgroundColor3 = common.color.tile
			row.BorderSizePixel = 0; row.ZIndex = 7; row.Parent = scroll
			makeCorner(row, 10); makeStroke(row, common.color.stroke, 1, 0.3)

			local lbl = Instance.new('TextLabel')
			lbl.Position = UDim2.fromOffset(14, 0); lbl.Size = UDim2.new(0.45, -14, 1, 0); lbl.BackgroundTransparency = 1
			lbl.FontFace = common.font.bold; lbl.Text = `{r.name}  (Rank {r.rank})  {r.tag or ''}`
			lbl.TextColor3 = Color3.fromRGB(r.color[1] or 255, r.color[2] or 255, r.color[3] or 255)
			lbl.TextSize = 14; lbl.TextXAlignment = Enum.TextXAlignment.Left; lbl.ZIndex = 8; lbl.Parent = row

			local function rBtn(xOff, w, txt, fn)
				local b = Instance.new('TextButton')
				b.AnchorPoint = Vector2.new(1, 0.5); b.Position = UDim2.new(1, xOff, 0.5, 0); b.Size = UDim2.fromOffset(w, 30)
				b.BackgroundColor3 = common.color.bar; b.AutoButtonColor = false; b.FontFace = common.font.semiBold
				b.Text = txt; b.TextColor3 = common.color.white; b.TextSize = 11; b.ZIndex = 8; b.Parent = row
				makeCorner(b, 7); b.MouseButton1Click:Connect(fn)
			end

			rBtn(-10, 128, `Gamepass: {r.gamepassId or 0}`, function()
				modalHost:openTextInput({
					title = `{r.name} gamepass id`,
					initial = tostring(r.gamepassId or 0),
					onAccept = function(t) r.gamepassId = tonumber(t) or 0; modalHost:closeTop(true); openSelf(true) end,
				})
			end)
			rBtn(-146, 118, `Group: {r.groupId or 0}`, function()
				modalHost:openTextInput({
					title = `{r.name} group id`,
					initial = tostring(r.groupId or 0),
					onAccept = function(t) r.groupId = tonumber(t) or 0; modalHost:closeTop(true); openSelf(true) end,
				})
			end)
			rBtn(-272, 82, `Tag: {r.tag or '-'}`, function()
				modalHost:openTextInput({
					title = `{r.name} player tag`,
					initial = tostring(r.tag or ''),
					onAccept = function(t) r.tag = t; modalHost:closeTop(true); openSelf(true) end,
				})
			end)
			rBtn(-362, 66, 'Rank +10', function()
				r.rank = math.clamp((tonumber(r.rank) or 0) + 10, 0, 100); modalHost:closeTop(true); openSelf(true)
			end)
		end

		addHdr('RIG.SECURITY BARRIER WALLS (Place BaseParts inside Rig > security)')
		local rig = shared and (shared.rig or (shared.kitFolder and shared.kitFolder:FindFirstChild('Rig')))
		local secFolder = (rig and rig:FindFirstChild('security')) or workspace:FindFirstChild('Security')
		local wallsFound = 0
		if secFolder then
			for _, d in ipairs(secFolder:GetDescendants()) do
				if d:IsA('BasePart') then
					wallsFound += 1
					ord += 1
					local cfg = mgmt.walls[d.Name] or {minRank = 30, opaque = true}
					mgmt.walls[d.Name] = cfg
					local row = Instance.new('Frame')
					row.LayoutOrder = ord; row.Size = UDim2.new(1, -8, 0, 44); row.BackgroundColor3 = common.color.tile
					row.BorderSizePixel = 0; row.ZIndex = 7; row.Parent = scroll
					makeCorner(row, 10); makeStroke(row, common.color.stroke, 1, 0.3)

					local wl = Instance.new('TextLabel')
					wl.Position = UDim2.fromOffset(14, 0); wl.Size = UDim2.new(0.45, -14, 1, 0); wl.BackgroundTransparency = 1
					wl.FontFace = common.font.semiBold; wl.Text = `Barrier: {d.Name}`
					wl.TextColor3 = common.color.white; wl.TextSize = 14; wl.TextXAlignment = Enum.TextXAlignment.Left; wl.ZIndex = 8; wl.Parent = row

					local rb = Instance.new('TextButton')
					rb.AnchorPoint = Vector2.new(1, 0.5); rb.Position = UDim2.new(1, -140, 0.5, 0); rb.Size = UDim2.fromOffset(120, 30)
					rb.BackgroundColor3 = common.color.bar; rb.AutoButtonColor = false; rb.FontFace = common.font.bold
					rb.Text = `Min Rank: {cfg.minRank}`; rb.TextColor3 = common.color.white; rb.TextSize = 12; rb.ZIndex = 8; rb.Parent = row
					makeCorner(rb, 7)
					rb.MouseButton1Click:Connect(function()
						modalHost:openSlider({
							title = `{d.Name} minimum rank`, min = 0, max = 100, initial = cfg.minRank, integer = true,
							onAccept = function(v) cfg.minRank = math.round(v); modalHost:closeTop(true); openSelf(true) end,
						})
					end)

					local ob = Instance.new('TextButton')
					ob.AnchorPoint = Vector2.new(1, 0.5); ob.Position = UDim2.new(1, -10, 0.5, 0); ob.Size = UDim2.fromOffset(120, 30)
					ob.BackgroundColor3 = cfg.opaque and common.color.white or common.color.bar; ob.AutoButtonColor = false; ob.FontFace = common.font.bold
					ob.Text = cfg.opaque and 'Privacy: Opaque' or 'Privacy: Invis'; ob.TextColor3 = cfg.opaque and common.color.black or common.color.white
					ob.TextSize = 12; ob.ZIndex = 8; ob.Parent = row
					makeCorner(ob, 7)
					ob.MouseButton1Click:Connect(function()
						cfg.opaque = not cfg.opaque; modalHost:closeTop(true); openSelf(true)
					end)
				end
			end
		end
		if wallsFound == 0 then
			ord += 1
			local empty = Instance.new('TextLabel')
			empty.LayoutOrder = ord; empty.Size = UDim2.new(1, -8, 0, 34); empty.BackgroundTransparency = 1
			empty.FontFace = common.font.regular; empty.Text = 'No barrier parts found yet. Add invisible Parts inside Rig > security to manage VIP/Staff zones.'
			empty.TextColor3 = common.color.textDim; empty.TextSize = 13; empty.TextXAlignment = Enum.TextXAlignment.Left; empty.ZIndex = 7; empty.Parent = scroll
		end
	end

	openSelf(false)
end

function sec.init(deps)
	shared = deps.shared
	common = deps.common
	macrosEngine = deps.macrosEngine
	camsEngine = deps.camsEngine

	task.defer(sec.applySecurityWalls)
	if shared and shared.on then
		shared.on('showfileChanged', sec.applySecurityWalls)
	end
	pcall(function()
		textChat.SendingMessage:Connect(function(msg)
			if shared and shared.unlocked and msg and type(msg.Text) == 'string' and msg.Text:sub(1, 1) == ';' then
				sec.execute(msg.Text)
			end
		end)
	end)
end

return sec