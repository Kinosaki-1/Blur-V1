--[[
  think of Palette as the shared toolbox that literally every script in blur uses ,
  it holds all the monochrome UI colors, fonts, icons, window definitions, 22 fixture
  attributes, helper math, the bulletproof drag tracker (startDragTracking so your mouse
  never gets stuck on a fader on SurfaceGui or ScreenGui), and applyShowfileOp which
  mutates the showfile cleanly on both client and server
]]
local tweenService = game:GetService('TweenService')
local httpService = game:GetService('HttpService')
local Theme = require(script.Parent.Theme)
local Parts = require(script.Parent.Parts)

local common = {}

common.version = '1'
common.theme = Theme
common.parts = Parts -- which optional parts are installed , see Core/Parts

common.grid = {
	cols = 16,
	rows = 8,
}

common.font = {
	regular = Theme.Font.regular,
	medium = Theme.Font.medium,
	semiBold = Theme.Font.semiBold,
	bold = Theme.Font.bold,
	italic = Theme.Font.italic,
	boldItalic = Theme.Font.boldItalic,
	mono = Theme.Font.mono,
	monoBold = Theme.Font.monoBold,
}

common.color = {
	black = Theme.Color.Void,
	canvas = Theme.Color.Canvas,
	bar = Theme.Color.Surface,
	modal = Theme.Color.SurfaceAlt,
	tile = Theme.Color.Tile,
	tileHover = Theme.Color.TileHover,
	cardTop = Theme.Color.CardTop,
	cardBot = Theme.Color.CardBot,
	cardSetTop = Theme.Color.CardSetTop,
	cardSetBot = Theme.Color.CardSetBot,
	stroke = Theme.Color.Stroke,
	strokeBright = Theme.Color.StrokeBright,
	strokeDim = Theme.Color.StrokeDim,
	dot = Theme.Color.Dot,
	scroll = Theme.Color.Scroll,
	text = Theme.Color.Text,
	textSoft = Theme.Color.TextSoft,
	textDim = Theme.Color.TextDim,
	textMuted = Theme.Color.TextMuted,
	barInactive = Theme.Color.Tile,
	accent = Theme.Color.White,
	accentBright = Theme.Color.White,
	accentSoft = Color3.fromRGB(54, 54, 58),
	red = Theme.Color.Red,
	redDark = Theme.Color.RedSoft,
	green = Theme.Color.Green,
	yellow = Theme.Color.Yellow,
	gold = Theme.Color.Gold,
	knob = Theme.Color.Knob,
	validFill = Theme.Color.TileHover,
	white = Theme.Color.White,
}

common.icons = Theme.Icons

common.windowKinds = {
	'effect',
	'group',
	'fader',
	'step',
	'bpm',
	'clock',
	'follow',
	'color',
	'spectrum',
	'intensity',
	'iris',
	'gobo',
	'position',
	'playback',
	'timecode',
	'hoist',
	'gif',
	'texture',
	'pyro',
	'firework',
	'crowd',
	'cams',
	'songs',
	'audio',
	'filter',
	'macros',
	'drones',
	'blurtricks',
	'fixtureSheet',
	'commands',
	'laserLC',
}

common.windowMeta = {
	effect = {minW = 2, minH = 1, defaultColor = {230 / 360 * 100, 100, 87}},
	group = {minW = 2, minH = 1, defaultColor = {138 / 360 * 100, 100, 87}},
	fader = {minW = 2, minH = 3, defaultColor = {52 / 360 * 100, 100, 87}},
	step = {minW = 2, minH = 1, defaultColor = {48 / 360 * 100, 100, 94}},
	bpm = {minW = 2, minH = 2, defaultColor = {0, 96, 70}},
	clock = {minW = 3, minH = 2, defaultColor = {298 / 360 * 100, 92, 76}},
	follow = {minW = 2, minH = 3, defaultColor = {296 / 360 * 100, 74, 99}},
	color = {minW = 2, minH = 1, defaultColor = {65 / 360 * 100, 96, 88}},
	spectrum = {minW = 4, minH = 4, defaultColor = {45 / 360 * 100, 98, 85}},
	intensity = {minW = 2, minH = 1, defaultColor = {32 / 360 * 100, 96, 98}},
	iris = {minW = 2, minH = 1, defaultColor = {172 / 360 * 100, 88, 92}},
	gobo = {minW = 2, minH = 1, defaultColor = {262 / 360 * 100, 84, 96}},
	position = {minW = 2, minH = 1, defaultColor = {185 / 360 * 100, 90, 92}},
	playback = {minW = 2, minH = 3, defaultColor = {160 / 360 * 100, 88, 88}},
	timecode = {minW = 2, minH = 1, defaultColor = {275 / 360 * 100, 88, 94}},
	hoist = {minW = 4, minH = 3, defaultColor = {28 / 360 * 100, 92, 95}},
	gif = {minW = 2, minH = 1, defaultColor = {325 / 360 * 100, 88, 95}},
	texture = {minW = 2, minH = 1, defaultColor = {198 / 360 * 100, 90, 96}},
	pyro = {minW = 2, minH = 1, defaultColor = {18 / 360 * 100, 96, 98}},
	firework = {minW = 2, minH = 1, defaultColor = {305 / 360 * 100, 92, 98}},
	crowd = {minW = 4, minH = 4, defaultColor = {192 / 360 * 100, 92, 98}},
	cams = {minW = 6, minH = 4, defaultColor = {215 / 360 * 100, 90, 96}},
	songs = {minW = 2, minH = 1, defaultColor = {152 / 360 * 100, 90, 92}},
	audio = {minW = 6, minH = 4, defaultColor = {168 / 360 * 100, 88, 94}},
	filter = {minW = 2, minH = 1, defaultColor = {284 / 360 * 100, 86, 95}},
	macros = {minW = 2, minH = 1, defaultColor = {38 / 360 * 100, 96, 98}},
	drones = {minW = 4, minH = 3, defaultColor = {198 / 360 * 100, 92, 98}},
	blurtricks = {minW = 2, minH = 1, defaultColor = {212 / 360 * 100, 88, 95}},
	matricks = {minW = 2, minH = 1, defaultColor = {212 / 360 * 100, 88, 95}},
	fixtureSheet = {minW = 6, minH = 4, defaultColor = {174 / 360 * 100, 84, 92}},
	commands = {minW = 4, minH = 3, defaultColor = {215 / 360 * 100, 72, 92}},
	laserLC = {minW = 5, minH = 4, defaultColor = {190 / 360 * 100, 82, 92}},
}

common.goboPresets = {
	[0] = {name = 'Open', label = 'Open (0)'},
	[1] = {name = 'Tri', label = '1: Tri (3)', rings = {{3, 0.58}}},
	[2] = {name = 'Quad', label = '2: Quad (4)', rings = {{4, 0.58}}},
	[3] = {name = 'Star 5', label = '3: Star 5 (5)', rings = {{5, 0.62}}},
	[4] = {name = 'Hex 6', label = '4: Hex 6 (6)', rings = {{6, 0.65}}},
	[5] = {name = 'Octo 8', label = '5: Octo 8 (8)', rings = {{8, 0.72}}},
	[6] = {name = 'Ring 12', label = '6: Ring 12 (12)', rings = {{12, 0.78}}},
	[7] = {name = 'Dual 4+4', label = '7: Dual 4+4', rings = {{4, 0.30}, {4, 0.75}}},
	[8] = {name = 'Core 2+6', label = '8: Core 2+6', rings = {{2, 0.26}, {6, 0.75}}},
	[9] = {name = 'Radial 3+9', label = '9: Radial 3+9', rings = {{3, 0.28}, {9, 0.78}}},
	[10] = {name = 'Lotus 4+8', label = '10: Lotus 4+8', rings = {{4, 0.32}, {8, 0.78}}},
	[11] = {name = 'Cluster 1+6', label = '11: Cluster 1+6', rings = {{1, 0.001}, {6, 0.68}}},
	[12] = {name = 'Target 1+4+8', label = '12: Target 1+4+8', rings = {{1, 0.001}, {4, 0.42}, {8, 0.82}}},
	[13] = {name = 'Slash', label = '13: Slash (2)', rings = {{2, 0.55}}},
	[14] = {name = 'Scatter 3+5+4', label = '14: Scatter 3+5+4', rings = {{3, 0.25}, {5, 0.56}, {4, 0.85}}},
	[15] = {name = 'Crown 6+6', label = '15: Crown 6+6', rings = {{6, 0.35}, {6, 0.80}}},
}

common.formList = {
	'random', 'pwm', 'flat-', 'flat+',
	'sine', 'cosine', 'wavy sine', 'wavy cosine',
	'ramp+', 'ramp-', 'ramp', 'phase 1',
	'phase 2', 'phase 3', 'bump', 'swing',
	'customGraph',
}

common.attributeCategories = {
	{
		name = 'intensity',
		attrs = {'dim', 'shutter', 'hue', 'saturation', 'red', 'green', 'blue'},
	},
	{
		name = 'optic',
		attrs = {'iris', 'gobo', 'gobo spin', 'wheel', 'zoom', 'length', 'width', 'pitch'},
	},
	{
		name = 'position',
		attrs = {'spin', 'pan', 'tilt', 'height'},
	},
	{
		name = 'dynamic',
		attrs = {'spin speed', 'pan speed', 'tilt speed'},
	},
}

common.allAttributes = {
	'dim', 'shutter', 'hue', 'saturation', 'red', 'green', 'blue',
	'iris', 'gobo', 'gobo spin', 'wheel', 'zoom', 'length', 'width', 'pitch',
	'spin', 'pan', 'tilt', 'height',
	'spin speed', 'pan speed', 'tilt speed',
}

common.alignModes = {'none', '<', '>', '><', '<>', '-><', '-<>'}

function common.deepCopy(tbl)
	if type(tbl) ~= 'table' then
		return tbl
	end
	local out = {}
	for k, v in tbl do
		out[k] = common.deepCopy(v)
	end
	return out
end

function common.guid()
	return httpService:GenerateGUID(false)
end

function common.tween(inst, duration, props, style, dir)
	local tw = tweenService:Create(
		inst,
		TweenInfo.new(duration or 0.16, style or Enum.EasingStyle.Sine, dir or Enum.EasingDirection.InOut),
		props
	)
	tw:Play()
	return tw
end

function common.hsvToColor3(hsv)
	if typeof(hsv) == 'Color3' then
		return hsv
	end
	if type(hsv) ~= 'table' then
		return Color3.fromRGB(0, 39, 221)
	end
	return Color3.fromHSV(
		math.clamp((hsv[1] or 0) / 100, 0, 1),
		math.clamp((hsv[2] or 100) / 100, 0, 1),
		math.clamp((hsv[3] or 100) / 100, 0, 1)
	)
end

function common.color3ToHsv100(c)
	local h, s, v = c:ToHSV()
	return {math.round(h * 100), math.round(s * 100), math.round(v * 100)}
end

function common.formatNumber(n)
	if type(n) ~= 'number' then
		return tostring(n or '0')
	end
	if n ~= n then
		return '0'
	end
	local rounded = math.round(n * 100) / 100
	if rounded == math.floor(rounded) then
		return tostring(math.floor(rounded))
	end
	local s = string.format('%.2f', rounded)
	s = s:gsub('0+$', ''):gsub('%.$', '')
	return s
end

function common.formatDuration(seconds)
	seconds = math.max(0, tonumber(seconds) or 0)
	local mins = math.floor(seconds / 60)
	local secs = seconds - mins * 60
	return string.format('%02d:%05.2f', mins, secs)
end

function common.formatHour12(hour)
	hour = math.floor(math.clamp(hour or 12, 0, 23.99))
	if hour == 0 then
		return '12 am'
	elseif hour < 12 then
		return `{hour} am`
	elseif hour == 12 then
		return '12 pm'
	else
		return `{hour - 12} pm`
	end
end

function common.formatTimeAgo(timestamp)
	if not timestamp or timestamp <= 0 then
		return 'never'
	end
	local diff = math.max(0, os.time() - timestamp)
	if diff < 60 then
		return 'just now'
	end
	local days = math.floor(diff / 86400)
	diff %= 86400
	local hours = math.floor(diff / 3600)
	diff %= 3600
	local mins = math.floor(diff / 60)

	local parts = {}
	if days > 0 then
		table.insert(parts, `{days} {days == 1 and 'day' or 'days'}`)
	end
	if hours > 0 then
		table.insert(parts, `{hours} {hours == 1 and 'hour' or 'hours'}`)
	end
	if mins > 0 or #parts == 0 then
		table.insert(parts, `{mins} {mins == 1 and 'minute' or 'minutes'}`)
	end

	if #parts == 1 then
		return `{parts[1]} ago`
	elseif #parts == 2 then
		return `{parts[1]} and {parts[2]} ago`
	else
		return `{parts[1]}, {parts[2]} and {parts[3]} ago`
	end
end

function common.isLightColor(c)
	return (c.R * 0.299 + c.G * 0.587 + c.B * 0.114) > 0.52
end

function common.log(scope, text)
	print(`[blur] [{scope}]: {text}`)
end

local function tagColorable(inst, isStroke)
	inst:SetAttribute('iconColor', isStroke and 'stroke' or 'bg')
	return inst
end

function common.setIconColor(container, col)
	if not container then return end
	if container:IsA('ImageLabel') then
		container.ImageColor3 = col
		return
	end
	for _, d in container:GetDescendants() do
		local tag = d:GetAttribute('iconColor')
		if tag == 'bg' then
			d.BackgroundColor3 = col
		elseif tag == 'stroke' then
			d.Color = col
		elseif tag == 'img' then
			d.ImageColor3 = col
		elseif tag == 'text' then
			d.TextColor3 = col
		end
	end
end

function common.makeIcon(parent, kind, size, col, zIndex)
	col = col or common.color.white
	size = size or 28
	zIndex = zIndex or 10

	local holder = Instance.new('Frame')
	holder.Name = `icon_{kind}`
	holder.Size = UDim2.fromOffset(size, size)
	holder.BackgroundTransparency = 1
	holder.ZIndex = zIndex
	holder.Parent = parent

	local function bar(x, y, w, h, rot, radius)
		local f = Instance.new('Frame')
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(x, y)
		f.Size = UDim2.fromScale(w, h)
		f.Rotation = rot or 0
		f.BackgroundColor3 = col
		f.BorderSizePixel = 0
		f.ZIndex = zIndex
		f.Parent = holder
		if radius then
			local c = Instance.new('UICorner')
			c.CornerRadius = UDim.new(radius, 0)
			c.Parent = f
		end
		return tagColorable(f, false)
	end

	local assetMap = {
		clock = common.icons.clock,
		keybinds = common.icons.keybinds,
		whitelist = common.icons.whitelist,
		showfile = common.icons.showfile,
		search = common.icons.search,
		trash = common.icons.trash,
		logo = (common.icons.logo ~= '' and common.icons.logo) or nil,
		monitor = (common.icons.viewport ~= '' and common.icons.viewport) or nil,
		globe = (common.icons.language ~= '' and common.icons.language) or nil,
		addons = (common.icons.addons ~= '' and common.icons.addons) or nil,
		question = (common.icons.about ~= '' and common.icons.about) or nil,
		gradient = (common.icons.gradient ~= '' and common.icons.gradient) or nil,
		layout = (common.icons.canvas ~= '' and common.icons.canvas) or nil,
		extras = (common.icons.extras ~= '' and common.icons.extras) or nil,
		dot = (common.icons.record ~= '' and common.icons.record) or nil,
		brackets = (common.icons.selectFix ~= '' and common.icons.selectFix) or nil,
		clear = (common.icons.clearSel ~= '' and common.icons.clearSel) or nil,
		wrench = (common.icons.encoders ~= '' and common.icons.encoders) or nil,
		sliders = (common.icons.encoders ~= '' and common.icons.encoders) or nil,
		bulb = (common.icons.blackout ~= '' and common.icons.blackout) or nil,
		layers = (common.icons.tabs ~= '' and common.icons.tabs) or nil,
		hoist = (common.icons.hoist ~= '' and common.icons.hoist) or nil,
	}
	if assetMap[kind] and assetMap[kind] ~= '' then
		local img = Instance.new('ImageLabel')
		img.Size = UDim2.fromScale(1, 1)
		img.BackgroundTransparency = 1
		img.Image = assetMap[kind]
		img.ImageColor3 = col
		img.ScaleType = Enum.ScaleType.Fit
		img.ZIndex = zIndex
		img.Parent = holder
		img:SetAttribute('iconColor', 'img')
		return holder
	end

	if kind == 'monitor' then
		local scr = Instance.new('Frame')
		scr.AnchorPoint = Vector2.new(0.5, 0)
		scr.Position = UDim2.fromScale(0.5, 0.08)
		scr.Size = UDim2.fromScale(0.88, 0.62)
		scr.BackgroundTransparency = 1
		scr.ZIndex = zIndex
		scr.Parent = holder
		local c = Instance.new('UICorner'); c.CornerRadius = UDim.new(0.18, 0); c.Parent = scr
		local s = Instance.new('UIStroke'); s.Color = col; s.Thickness = math.max(2, math.round(size * 0.09)); s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; s.Parent = scr; s.BorderStrokePosition = Enum.BorderStrokePosition.Inner
		tagColorable(s, true)
		bar(0.5, 0.78, 0.22, 0.16, 0, 0)
		bar(0.5, 0.89, 0.56, 0.11, 0, 0.5)
	elseif kind == 'blocks' then
		bar(0.5, 0.26, 0.46, 0.34, 0, 0.18)
		bar(0.25, 0.72, 0.42, 0.34, 0, 0.18)
		bar(0.75, 0.72, 0.42, 0.34, 0, 0.18)
	elseif kind == 'layout' then

		for _, pos in {{0.28, 0.28}, {0.72, 0.28}, {0.28, 0.72}, {0.72, 0.72}} do
			local tile = Instance.new('Frame')
			tile.AnchorPoint = Vector2.new(0.5, 0.5)
			tile.Position = UDim2.fromScale(pos[1], pos[2])
			tile.Size = UDim2.fromScale(0.32, 0.32)
			tile.BackgroundTransparency = 1
			tile.ZIndex = zIndex
			tile.Parent = holder
			local tc = Instance.new('UICorner'); tc.CornerRadius = UDim.new(0.22, 0); tc.Parent = tile
			local ts = Instance.new('UIStroke'); ts.Color = col; ts.Thickness = math.max(1.8, math.round(size * 0.08)); ts.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; ts.Parent = tile; ts.BorderStrokePosition = Enum.BorderStrokePosition.Inner
			tagColorable(ts, true)
		end
	elseif kind == 'sliders' then

		for idx, y in ipairs({0.25, 0.5, 0.75}) do
			bar(0.5, y, 0.84, 0.09, 0, 0.5)
			local kx = idx == 1 and 0.68 or (idx == 2 and 0.32 or 0.58)
			local knob = bar(kx, y, 0.22, 0.22, 0, 0.5)
			knob.ZIndex = zIndex + 1
		end
	elseif kind == 'layers' then

		bar(0.5, 0.26, 0.76, 0.12, 0, 0.4)
		bar(0.5, 0.50, 0.76, 0.12, 0, 0.4)
		bar(0.5, 0.74, 0.76, 0.12, 0, 0.4)
	elseif kind == 'clear' then
		local ring = Instance.new('Frame')
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position = UDim2.fromScale(0.5, 0.5)
		ring.Size = UDim2.fromScale(0.8, 0.8)
		ring.BackgroundTransparency = 1
		ring.ZIndex = zIndex
		ring.Parent = holder
		local rc = Instance.new('UICorner'); rc.CornerRadius = UDim.new(0.5, 0); rc.Parent = ring
		local rs = Instance.new('UIStroke'); rs.Color = col; rs.Thickness = math.max(1.8, math.round(size * 0.08)); rs.Parent = ring
		tagColorable(rs, true)
		bar(0.5, 0.5, 0.44, 0.09, 45, 0.5)
		bar(0.5, 0.5, 0.44, 0.09, -45, 0.5)
	elseif kind == 'dot' then
		local ring = Instance.new('Frame')
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position = UDim2.fromScale(0.5, 0.5)
		ring.Size = UDim2.fromScale(0.82, 0.82)
		ring.BackgroundTransparency = 1
		ring.ZIndex = zIndex
		ring.Parent = holder
		local rc = Instance.new('UICorner'); rc.CornerRadius = UDim.new(0.5, 0); rc.Parent = ring
		local rs = Instance.new('UIStroke'); rs.Color = col; rs.Thickness = math.max(1.8, math.round(size * 0.08)); rs.Parent = ring
		tagColorable(rs, true)
		bar(0.5, 0.5, 0.42, 0.42, 0, 0.5)
	elseif kind == 'brackets' then
		local t = 0.11
		local l = 0.28

		bar(0.24, 0.15, l, t, 0, 0.3); bar(0.15, 0.24, t, l, 0, 0.3)

		bar(0.76, 0.15, l, t, 0, 0.3); bar(0.85, 0.24, t, l, 0, 0.3)

		bar(0.24, 0.85, l, t, 0, 0.3); bar(0.15, 0.76, t, l, 0, 0.3)

		bar(0.76, 0.85, l, t, 0, 0.3); bar(0.85, 0.76, t, l, 0, 0.3)
	elseif kind == 'x' then
		bar(0.5, 0.5, 0.84, 0.12, 45, 0.5)
		bar(0.5, 0.5, 0.84, 0.12, -45, 0.5)
	elseif kind == 'check' then
		bar(0.32, 0.62, 0.36, 0.12, 45, 0.5)
		bar(0.62, 0.48, 0.66, 0.12, -48, 0.5)
	elseif kind == 'wrench' then

		bar(0.42, 0.58, 0.68, 0.18, -45, 0.4)
		local head = bar(0.68, 0.32, 0.44, 0.44, 0, 0.5)
		local cut = Instance.new('Frame')
		cut.AnchorPoint = Vector2.new(0.5, 0.5)
		cut.Position = UDim2.fromScale(0.72, 0.28)
		cut.Size = UDim2.fromScale(0.48, 0.48)
		cut.Rotation = -45
		cut.BackgroundColor3 = common.color.black
		cut.BorderSizePixel = 0
		cut.ZIndex = zIndex + 1
		cut.Parent = head
		local hc = Instance.new('UICorner'); hc.CornerRadius = UDim.new(0.2, 0); hc.Parent = cut
	elseif kind == 'bulb' then
		bar(0.5, 0.38, 0.62, 0.62, 0, 0.5)
		bar(0.5, 0.68, 0.34, 0.2, 0, 0.2)
		bar(0.5, 0.85, 0.28, 0.1, 0, 0.5)
	elseif kind == 'stop' then
		bar(0.5, 0.5, 0.62, 0.62, 0, 0.12)
	elseif kind == 'globe' then

		local thick = math.max(2, math.round(size * 0.065))

		local leftTile = Instance.new('Frame')
		leftTile.Position = UDim2.fromScale(0.04, 0.06)
		leftTile.Size = UDim2.fromScale(0.56, 0.56)
		leftTile.BackgroundColor3 = col
		leftTile.BorderSizePixel = 0
		leftTile.ZIndex = zIndex + 1
		leftTile.Parent = holder
		local ltc = Instance.new('UICorner'); ltc.CornerRadius = UDim.new(0.22, 0); ltc.Parent = leftTile
		tagColorable(leftTile, false)

		local function subBar(par, x, y, w, h, rot, c, z)
			local f = Instance.new('Frame')
			f.AnchorPoint = Vector2.new(0.5, 0.5)
			f.Position = UDim2.fromScale(x, y)
			f.Size = UDim2.fromScale(w, h)
			f.Rotation = rot or 0
			f.BackgroundColor3 = c
			f.BorderSizePixel = 0
			f.ZIndex = z
			f.Parent = par
			local rc = Instance.new('UICorner'); rc.CornerRadius = UDim.new(0.45, 0); rc.Parent = f
			return f
		end

		subBar(leftTile, 0.37, 0.51, 0.14, 0.62, 18, common.color.black, zIndex + 2)
		subBar(leftTile, 0.63, 0.51, 0.14, 0.62, -18, common.color.black, zIndex + 2)
		subBar(leftTile, 0.50, 0.62, 0.42, 0.12, 0, common.color.black, zIndex + 2)

		local rightTile = Instance.new('Frame')
		rightTile.Position = UDim2.fromScale(0.40, 0.38)
		rightTile.Size = UDim2.fromScale(0.56, 0.56)
		rightTile.BackgroundColor3 = Color3.fromRGB(10, 10, 10)
		rightTile.BorderSizePixel = 0
		rightTile.ZIndex = zIndex + 2
		rightTile.Parent = holder
		local rtc = Instance.new('UICorner'); rtc.CornerRadius = UDim.new(0.22, 0); rtc.Parent = rightTile
		local rts = Instance.new('UIStroke'); rts.Color = col; rts.Thickness = thick; rts.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; rts.Parent = rightTile; rts.BorderStrokePosition = Enum.BorderStrokePosition.Inner
		tagColorable(rts, true)

		tagColorable(subBar(rightTile, 0.50, 0.23, 0.13, 0.15, 0, col, zIndex + 3), false)
		tagColorable(subBar(rightTile, 0.50, 0.36, 0.68, 0.11, 0, col, zIndex + 3), false)
		tagColorable(subBar(rightTile, 0.47, 0.62, 0.12, 0.54, 34, col, zIndex + 3), false)
		tagColorable(subBar(rightTile, 0.53, 0.62, 0.12, 0.54, -34, col, zIndex + 3), false)
	elseif kind == 'duplicate' then
		local back = Instance.new('Frame')
		back.Position = UDim2.fromScale(0.14, 0.14)
		back.Size = UDim2.fromScale(0.54, 0.54)
		back.BackgroundTransparency = 1
		back.ZIndex = zIndex
		back.Parent = holder
		local bc = Instance.new('UICorner'); bc.CornerRadius = UDim.new(0.2, 0); bc.Parent = back
		local bs = Instance.new('UIStroke'); bs.Color = col; bs.Thickness = 2; bs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; bs.Parent = back; bs.BorderStrokePosition = Enum.BorderStrokePosition.Inner
		tagColorable(bs, true)

		local front = bar(0.62, 0.62, 0.54, 0.54, 0, 0.2)
		front.ZIndex = zIndex + 1
	elseif kind == 'triRight' or kind == 'play' or kind == 'triDown' or kind == 'triUp' then

		local clip = Instance.new('Frame')
		clip.AnchorPoint = Vector2.new(0.5, 0.5)
		clip.Position = UDim2.fromScale(0.5, 0.5)
		clip.BackgroundTransparency = 1
		clip.ClipsDescendants = true
		clip.ZIndex = zIndex
		clip.Parent = holder

		local sq = Instance.new('Frame')
		sq.AnchorPoint = Vector2.new(0.5, 0.5)
		sq.Rotation = 45
		sq.BackgroundColor3 = col
		sq.BorderSizePixel = 0
		sq.ZIndex = zIndex
		sq.Parent = clip
		tagColorable(sq, false)

		if kind == 'triRight' or kind == 'play' then
			clip.Size = UDim2.fromScale(0.46, 0.72)
			clip.Position = UDim2.fromScale(0.54, 0.5)
			sq.Size = UDim2.fromScale(1.1, 0.72)
			sq.Position = UDim2.fromScale(0.0, 0.5)
		elseif kind == 'triDown' then
			clip.Size = UDim2.fromScale(0.72, 0.44)
			clip.Position = UDim2.fromScale(0.5, 0.54)
			sq.Size = UDim2.fromScale(0.72, 1.15)
			sq.Position = UDim2.fromScale(0.5, 0.0)
		elseif kind == 'triUp' then
			clip.Size = UDim2.fromScale(0.72, 0.44)
			clip.Position = UDim2.fromScale(0.5, 0.46)
			sq.Size = UDim2.fromScale(0.72, 1.15)
			sq.Position = UDim2.fromScale(0.5, 1.0)
		end
	elseif kind == 'pointer' then
		bar(0.48, 0.44, 0.26, 0.62, -25, 0.2)
		bar(0.58, 0.68, 0.16, 0.34, -25, 0.2)
	elseif kind == 'cube' then
		local sq = Instance.new('Frame')
		sq.AnchorPoint = Vector2.new(0.5, 0.5)
		sq.Position = UDim2.fromScale(0.5, 0.5)
		sq.Size = UDim2.fromScale(0.58, 0.58)
		sq.Rotation = 45
		sq.BackgroundTransparency = 1
		sq.ZIndex = zIndex
		sq.Parent = holder
		local st = Instance.new('UIStroke'); st.Color = col; st.Thickness = 2; st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; st.Parent = sq; st.BorderStrokePosition = Enum.BorderStrokePosition.Inner
		tagColorable(st, true)
		bar(0.5, 0.5, 0.22, 0.22, 45, 0.1)
	elseif kind == 'bad' then
		local ring = Instance.new('Frame')
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position = UDim2.fromScale(0.5, 0.5)
		ring.Size = UDim2.fromScale(0.76, 0.76)
		ring.BackgroundTransparency = 1
		ring.ZIndex = zIndex
		ring.Parent = holder
		local rc = Instance.new('UICorner'); rc.CornerRadius = UDim.new(0.5, 0); rc.Parent = ring
		local rs = Instance.new('UIStroke'); rs.Color = col; rs.Thickness = 2.5; rs.Parent = ring
		tagColorable(rs, true)
		bar(0.5, 0.5, 0.74, 0.1, -45, 0.5)
	elseif kind == 'gear' then
		for a = 0, 150, 30 do
			bar(0.5, 0.5, 0.2, 0.96, a, 0.22)
		end
		local body = bar(0.5, 0.5, 0.74, 0.74, 0, 0.5)
		body.ZIndex = zIndex + 1
		local hole = Instance.new('Frame')
		hole.AnchorPoint = Vector2.new(0.5, 0.5)
		hole.Position = UDim2.fromScale(0.5, 0.5)
		hole.Size = UDim2.fromScale(0.38, 0.38)
		hole.BackgroundColor3 = common.color.black
		hole.BorderSizePixel = 0
		hole.ZIndex = zIndex + 2
		hole.Parent = holder
		local hc = Instance.new('UICorner'); hc.CornerRadius = UDim.new(0.5, 0); hc.Parent = hole
	elseif kind == 'hoist' then

		bar(0.5, 0.16, 0.84, 0.12, 0, 0.3)
		bar(0.5, 0.35, 0.1, 0.34, 0, 0.2)
		local blk = bar(0.5, 0.56, 0.42, 0.24, 0, 0.22)
		blk.ZIndex = zIndex + 1
		bar(0.5, 0.78, 0.08, 0.18, 0, 0.2)
		local hk = Instance.new('Frame')
		hk.AnchorPoint = Vector2.new(0.5, 0.5)
		hk.Position = UDim2.fromScale(0.5, 0.86)
		hk.Size = UDim2.fromScale(0.28, 0.18)
		hk.BackgroundTransparency = 1
		hk.ZIndex = zIndex
		hk.Parent = holder
		local hkc = Instance.new('UICorner'); hkc.CornerRadius = UDim.new(0.5, 0); hkc.Parent = hk
		local hks = Instance.new('UIStroke'); hks.Color = col; hks.Thickness = 2; hks.Parent = hk
		tagColorable(hks, true)
	elseif kind == 'addons' then

		bar(0.32, 0.32, 0.34, 0.34, 0, 0.22)
		bar(0.32, 0.72, 0.34, 0.34, 0, 0.22)
		bar(0.72, 0.72, 0.34, 0.34, 0, 0.22)
		bar(0.74, 0.28, 0.30, 0.30, 45, 0.22)
	elseif kind == 'gradient' then

		local ring = Instance.new('Frame')
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position = UDim2.fromScale(0.5, 0.5)
		ring.Size = UDim2.fromScale(0.84, 0.84)
		ring.BackgroundTransparency = 1
		ring.ZIndex = zIndex
		ring.Parent = holder
		local rc = Instance.new('UICorner'); rc.CornerRadius = UDim.new(0.5, 0); rc.Parent = ring
		local rs = Instance.new('UIStroke'); rs.Color = col; rs.Thickness = math.max(3, math.round(size * 0.09)); rs.Parent = ring
		tagColorable(rs, true)
		local halfClip = Instance.new('Frame')
		halfClip.Size = UDim2.fromScale(0.5, 1)
		halfClip.BackgroundTransparency = 1
		halfClip.ClipsDescendants = true
		halfClip.ZIndex = zIndex + 1
		halfClip.Parent = ring
		local halfCircle = Instance.new('Frame')
		halfCircle.Size = UDim2.fromScale(2, 1)
		halfCircle.BackgroundColor3 = col
		halfCircle.BorderSizePixel = 0
		halfCircle.ZIndex = zIndex + 1
		halfCircle.Parent = halfClip
		local hc = Instance.new('UICorner'); hc.CornerRadius = UDim.new(0.5, 0); hc.Parent = halfCircle
		tagColorable(halfCircle, false)
	elseif kind == 'question' then
		local q = Instance.new('TextLabel')
		q.Size = UDim2.fromScale(1, 1)
		q.BackgroundTransparency = 1
		q.FontFace = common.font.bold
		q.Text = '?'
		q.TextColor3 = col
		q.TextScaled = true
		q.ZIndex = zIndex
		q.Parent = holder
		q:SetAttribute('iconColor', 'text')
	end

	return holder
end

local pi = math.pi
local pi2 = pi * 2

function common.evalForm(formName, cyclePos, widthPct, seed)
	local u = cyclePos % 1
	if u < 0 then u += 1 end

	if formName == 'flat-' then
		return 0
	elseif formName == 'flat+' then
		return 1
	end

	if formName == 'pwm' then
		local duty = widthPct ~= nil and math.clamp(widthPct / 100, 0, 1) or 0.5
		if duty <= 0 then return 0 end
		if duty >= 1 then return 1 end
		return u < duty and 1 or 0
	end

	local w = widthPct ~= nil and math.clamp(widthPct / 100, 0.001, 1) or 1
	if u > w then
		return 0
	end
	local t = u / w

	if formName == 'sine' then
		if w < 0.999 then
			return 0.5 - 0.5 * math.cos(t * pi2)
		end
		return 0.5 + 0.5 * math.sin(t * pi2)
	elseif formName == 'cosine' then
		return 0.5 + 0.5 * math.cos(t * pi2)
	elseif formName == 'wavy sine' then
		return 0.5 + 0.5 * math.clamp((math.sin(t * pi2) + 0.45 * math.sin(t * pi2 * 3)) / 1.35, -1, 1)
	elseif formName == 'wavy cosine' then
		return 0.5 + 0.5 * math.clamp((math.cos(t * pi2) + 0.45 * math.cos(t * pi2 * 3)) / 1.35, -1, 1)
	elseif formName == 'ramp+' then
		return t
	elseif formName == 'ramp-' then
		return 1 - t
	elseif formName == 'ramp' then
		return 1 - math.abs(t * 2 - 1)
	elseif formName == 'phase 1' then
		return 0.5 + 0.5 * math.clamp(-math.cos(t * pi2) * 1.5, -1, 1)
	elseif formName == 'phase 2' then
		return 0.5 + 0.5 * math.clamp((math.cos(t * pi2) - math.sin(t * pi2)), -1, 1)
	elseif formName == 'phase 3' then
		return 0.5 + 0.5 * math.clamp((math.cos(t * pi2) + math.sin(t * pi2)), -1, 1)
	elseif formName == 'bump' then
		return math.sin(t * pi)
	elseif formName == 'swing' then
		return math.max(math.sin(t * pi2), 0)
	elseif formName == 'random' then
		local n = math.noise(cyclePos * 0.65, (seed or 1) * 1.37)
		return math.clamp(0.5 + n * 1.3, 0, 1)
	end

	return 0.5 + 0.5 * math.sin(t * pi2)
end

function common.applyTricks(i, n, groups, blocks, wings)
	if n <= 1 then
		return 0, 1, 1
	end
	local b = math.max(1, math.floor(tonumber(blocks) or 1))
	local w = math.floor(tonumber(wings) or 0)
	local g = tonumber(groups) and math.max(1, math.floor(tonumber(groups))) or nil

	local idx = i - 1
	local sign = 1
	local count = n

	if w ~= 0 then
		local absW = math.abs(w)
		local wingSize = n / absW
		local wingNum = math.floor(idx / wingSize)
		local localPos = idx - wingNum * wingSize
		local isOddWing = (wingNum % 2) == 1
		if isOddWing then
			localPos = math.max(0, (wingSize - 1) - localPos)
			if w < 0 then
				sign = -1
			end
		end
		idx = localPos
		count = math.max(1, math.ceil(wingSize))
	end

	idx = math.floor(idx / b)
	count = math.max(1, math.ceil(count / b))

	if g and g > 0 then
		idx = idx % g
		count = math.min(count, g)
	end

	return idx, count, sign
end

function common.evalAlignFactor(i, n, alignMode, groups, blocks, wings)
	if not alignMode or alignMode == 'none' or n <= 1 then
		return 1
	end
	local clean = alignMode:gsub('%-', '')
	local neg = alignMode:find('%-') ~= nil
	local effWings = wings
	if (clean == '><' or clean == '<>') and (not effWings or effWings == 0) then
		effWings = neg and -2 or 2
	end
	local idx, count, sign = common.applyTricks(i, n, groups, blocks, effWings)
	local frac = count > 1 and (idx / (count - 1)) or 0

	if clean == '<' then
		return (1 - frac) * sign
	elseif clean == '>' then
		return frac * sign
	elseif clean == '><' then
		return frac * sign
	elseif clean == '<>' then
		return (1 - frac) * sign
	end
	return frac * sign
end

common.help = {
	range = "a number range that's defined by the 1st <b>(from)</b> and 2nd <b>(to)</b> values. you can also bind a slot with the search button to make it reactive.",
	read = "bind a fader, bpm, or clock slot so this fader reads and mirrors its live value automatically.",
	['single shot'] = "when enabled, triggering this effect runs a single full cycle and stops automatically instead of looping.",
	group = "select a group slot or current fixture selection that this layer will drive.",
	attribute = "choose which fixture attribute this layer manipulates, such as <b>dim</b>, <b>hue</b>, <b>pan</b>, <b>tilt</b>, or <b>zoom</b>.",
	revert = "when enabled, stopping this effect returns the affected attribute back to its previous or default value.",
	fade = "duration in seconds to blend into the effect when started or stopped.",
	form = "the mathematical waveform shape the effect follows over each cycle. hover a tile to preview its curve.",
	width = "percentage <b>(0-100)</b> of the wave cycle that stays active. lower values narrow the pulse and increase dwell time at low.",
	direction = "set <b>1</b> for forward or <b>-1</b> for reverse traversal across fixtures.",
	bounce = "when enabled, reverses direction automatically at the end of every cycle.",
	bpm = "effect speed in beats per minute. input a number or bind a live <b>fader</b> or <b>bpm</b> slot.",
	scale = "<b>absolute</b> overrides the fixture attribute directly. <b>relative</b> offsets on top of the fixture's current base value.",
	phase = "phase spread in degrees from <b>phase: from</b> to <b>phase: to</b> across fixtures. 0 to 360 spreads one full cycle across the group.",
	groups = "repeats the effect pattern every <b>groups</b> number of fixtures.",
	blocks = "combines <b>blocks</b> adjacent fixtures into a single synchronized step.",
	wings = "number of <b>wings</b> creates that amount of groups and flips the direction around for each one. if <b>wings</b> is negated, it'll also invert the waveform on top of the directional flip.",
	wait = "delay in seconds after the previous step before this step triggers. can be bound to a fader.",
	duration = "envelope timing in seconds: <b>attack</b> fades from start to target, <b>dwell</b> holds at target, and <b>decay</b> fades back out.",
}

common.wheelHueOffset = 0.25

local function getDragCatcher(collector)
	local catcher = collector:FindFirstChild('blurDragCatcher')
	if not catcher then
		catcher = Instance.new('TextButton')
		catcher.Name = 'blurDragCatcher'
		catcher.Size = UDim2.fromScale(1, 1)
		catcher.BackgroundTransparency = 1
		catcher.Text = ''
		catcher.AutoButtonColor = false
		catcher.ZIndex = 500
		catcher.Visible = false
		catcher.Parent = collector
	end
	return catcher
end

local activeDragStop = nil

function common.stopAllDrags()
	if activeDragStop then
		local fn = activeDragStop
		activeDragStop = nil
		pcall(fn)
	end
end

-- handles dragging on both 3D SurfaceGui panels and 2D ScreenGui cleanly , auto-releases if mouse lets go anywhere so it never gets stuck
function common.startDragTracking(anchor, onMove, onEnd, triggerBtn)
	if not anchor or not anchor:IsA('GuiObject') or type(onMove) ~= 'function' then
		return function() end
	end
	common.stopAllDrags()
	local userInputService = game:GetService('UserInputService')
	local isTouch = userInputService.TouchEnabled and not userInputService.MouseEnabled
	local watchBtn = triggerBtn
	if not watchBtn and not isTouch then
		if userInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) and not userInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
			watchBtn = Enum.UserInputType.MouseButton2
		else
			watchBtn = Enum.UserInputType.MouseButton1
		end
	end
	local surface = anchor:FindFirstAncestorOfClass('SurfaceGui')
	local catcher = nil
	local conns = {}
	local stopped = false

	local function stop()
		if stopped then return end
		stopped = true
		if activeDragStop == stop then
			activeDragStop = nil
		end
		for _, c in conns do
			c:Disconnect()
		end
		table.clear(conns)
		if catcher then
			catcher:SetAttribute('DragCount', 0)
			catcher.Visible = false
		end
		if type(onEnd) == 'function' then
			pcall(onEnd)
		end
	end
	activeDragStop = stop

	local function checkReleased(inp)
		if stopped then return true end
		if inp and inp.UserInputType == Enum.UserInputType.MouseMovement and watchBtn then
			if not userInputService:IsMouseButtonPressed(watchBtn) then
				stop()
				return true
			end
		end
		return false
	end

	local function onInputEnded(inp)
		if stopped then return end
		local ut = inp.UserInputType
		if ut == Enum.UserInputType.MouseButton1 or ut == Enum.UserInputType.MouseButton2 or ut == Enum.UserInputType.Touch then
			if (not watchBtn) or ut == watchBtn or ut == Enum.UserInputType.Touch then
				stop()
			end
		end
	end

	if surface then
		catcher = getDragCatcher(surface)
		catcher:SetAttribute('DragCount', 1)
		catcher.Visible = true
		table.insert(conns, catcher.InputChanged:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch then
				if checkReleased(inp) then return end
				onMove(inp.Position.X, inp.Position.Y)
			end
		end))
		table.insert(conns, catcher.InputEnded:Connect(onInputEnded))
	else
		table.insert(conns, userInputService.InputChanged:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch then
				if checkReleased(inp) then return end
				onMove(inp.Position.X, inp.Position.Y)
			end
		end))
	end
	table.insert(conns, userInputService.InputEnded:Connect(onInputEnded))
	table.insert(conns, userInputService.WindowFocusReleased:Connect(stop))
	table.insert(conns, anchor.AncestryChanged:Connect(function(_, parent)
		if not parent then stop() end
	end))
	return stop
end

-- shared atomic showfile mutator used by both client and server so multiplayer edits stay cleanly in sync
function common.applyShowfileOp(sf, op)
	if type(sf) ~= 'table' or type(op) ~= 'table' then
		return false, false
	end
	local kind = op.op
	if kind == 'batch' and type(op.ops) == 'table' then
		local anyOk, anyConflict = false, false
		for _, sub in op.ops do
			local ok, conf = common.applyShowfileOp(sf, sub)
			if ok then anyOk = true end
			if conf then anyConflict = true end
		end
		return anyOk, anyConflict
	end

	local function findWin(winId)
		if not winId or type(sf.tabs) ~= 'table' then return nil end
		for tabName, tab in sf.tabs do
			for pageIdx, page in (tab.pages or {}) do
				for winIdx, win in (page.windows or {}) do
					if win.id == winId then
						return win, page, pageIdx, tab, tabName, winIdx
					end
				end
			end
		end
		return nil
	end

	local function hasOverlap(page, x, y, w, h, ignoreId)
		for _, win in (page and page.windows or {}) do
			if win.id ~= ignoreId then
				if x < (win.x + win.w) and (x + w) > win.x and y < (win.y + win.h) and (y + h) > win.y then
					return true
				end
			end
		end
		return false
	end

	if kind == 'setSlot' then
		local win = findWin(op.winId)
		if not win then return false, false end
		win.slots = win.slots or {}
		local targetKey = op.slotKey
		local shifted = false
		if op.data ~= nil and op.preferEmpty and win.slots[targetKey] ~= nil then
			local freeKey = nil
			if win.kind == 'fader' or win.kind == 'playback' then
				for c = 1, (win.w or 1) do
					local cand = tostring(c)
					if win.slots[cand] == nil then freeKey = cand; break end
				end
			else
				for r = 1, (win.h or 1) do
					for c = 1, (win.w or 1) do
						if not (r == 1 and c == 1) then
							local cand = `{r},{c}`
							if win.slots[cand] == nil then freeKey = cand; break end
						end
					end
					if freeKey then break end
				end
			end
			if freeKey then
				targetKey = freeKey
				shifted = true
			else
				return false, true
			end
		end
		win.slots[targetKey] = (op.data ~= nil) and common.deepCopy(op.data) or nil
		return true, shifted
	elseif kind == 'patchSlot' then
		local win = findWin(op.winId)
		if not win or not win.slots or not win.slots[op.slotKey] then return false, false end
		local sl = win.slots[op.slotKey]
		if type(op.clearKeys) == 'table' then
			for _, k in op.clearKeys do sl[k] = nil end
		end
		if type(op.patch) == 'table' then
			for k, v in op.patch do
				sl[k] = common.deepCopy(v)
			end
		end
		return true, false
	elseif kind == 'transferSlot' then
		local dstWin = findWin(op.dstWinId)
		if not dstWin then return false, false end
		dstWin.slots = dstWin.slots or {}
		if dstWin.slots[op.dstKey] ~= nil then return false, true end
		local payload = op.data
		local srcWin = op.srcWinId and findWin(op.srcWinId) or nil
		if not payload and srcWin and srcWin.slots then
			payload = srcWin.slots[op.srcKey]
		end
		if not payload then return false, true end
		dstWin.slots[op.dstKey] = common.deepCopy(payload)
		if op.mode == 'move' and srcWin and srcWin.slots then
			srcWin.slots[op.srcKey] = nil
		end
		return true, false
	elseif kind == 'addWindow' then
		local tab = sf.tabs and sf.tabs[op.tabName]
		if not tab and sf.tabs then
			for _, t in sf.tabs do
				if type(t) == 'table' and t.name == op.tabName then tab = t; break end
			end
		end
		local pIdx = tonumber(op.pageIdx) or op.pageIdx
		local pg = tab and tab.pages and (tab.pages[pIdx] or tab.pages[tostring(pIdx)])
		if not pg or type(op.window) ~= 'table' then return false, false end
		pg.windows = pg.windows or {}
		for _, w in pg.windows do
			if w.id == op.window.id then return true, false end
		end
		if hasOverlap(pg, op.window.x, op.window.y, op.window.w, op.window.h, nil) then
			return false, true
		end
		table.insert(pg.windows, common.deepCopy(op.window))
		return true, false
	elseif kind == 'updateWindow' then
		local win = findWin(op.winId)
		if not win or type(op.patch) ~= 'table' then return false, false end
		for k, v in op.patch do
			win[k] = common.deepCopy(v)
		end
		return true, false
	elseif kind == 'moveWindow' then
		local win, srcPage, _, _, _, srcIdx = findWin(op.winId)
		local dstTab = sf.tabs and sf.tabs[op.tabName]
		if not dstTab and sf.tabs then
			for _, t in sf.tabs do
				if type(t) == 'table' and t.name == op.tabName then dstTab = t; break end
			end
		end
		local pIdx = tonumber(op.pageIdx) or op.pageIdx
		local dstPage = dstTab and dstTab.pages and (dstTab.pages[pIdx] or dstTab.pages[tostring(pIdx)])
		if not win or not dstPage then return false, false end
		dstPage.windows = dstPage.windows or {}
		if hasOverlap(dstPage, op.x, op.y, op.w, op.h, win.id) then
			return false, true
		end
		if srcPage ~= dstPage and srcIdx then
			table.remove(srcPage.windows, srcIdx)
			table.insert(dstPage.windows, win)
		end
		win.x, win.y, win.w, win.h = op.x, op.y, op.w, op.h
		return true, false
	elseif kind == 'deleteWindow' then
		local _, pg, _, _, _, idx = findWin(op.winId)
		if pg and idx then
			table.remove(pg.windows, idx)
			return true, false
		end
		return false, false
	elseif kind == 'addTab' then
		sf.tabs = sf.tabs or {}
		sf.tabsOrder = sf.tabsOrder or {}
		if type(op.name) ~= 'string' or #op.name == 0 or sf.tabs[op.name] then
			return false, true
		end
		sf.tabs[op.name] = {
			name = op.name,
			pages = {[1] = {name = 'main', windows = {}}},
		}
		table.insert(sf.tabsOrder, op.name)
		return true, false
	elseif kind == 'renameTab' then
		if not sf.tabs or not sf.tabs[op.oldName] then return false, false end
		if op.newName ~= op.oldName and sf.tabs[op.newName] then return false, true end
		local data = sf.tabs[op.oldName]
		sf.tabs[op.oldName] = nil
		data.name = op.newName
		sf.tabs[op.newName] = data
		local idx = sf.tabsOrder and table.find(sf.tabsOrder, op.oldName)
		if idx then sf.tabsOrder[idx] = op.newName end
		if sf.activeTab == op.oldName then sf.activeTab = op.newName end
		return true, false
	elseif kind == 'copyTab' then
		sf.tabs = sf.tabs or {}
		sf.tabsOrder = sf.tabsOrder or {}
		if type(op.name) ~= 'string' or sf.tabs[op.name] or type(op.data) ~= 'table' then
			return false, true
		end
		local clone = common.deepCopy(op.data)
		clone.name = op.name
		sf.tabs[op.name] = clone
		table.insert(sf.tabsOrder, op.name)
		return true, false
	elseif kind == 'deleteTab' then
		if sf.tabs then sf.tabs[op.name] = nil end
		local idx = sf.tabsOrder and table.find(sf.tabsOrder, op.name)
		if idx then table.remove(sf.tabsOrder, idx) end
		if sf.activeTab == op.name then
			sf.activeTab = sf.tabsOrder and sf.tabsOrder[1] or nil
			sf.activePage = 1
		end
		return true, false
	elseif kind == 'addPage' then
		local tab = sf.tabs and sf.tabs[op.tabName]
		if not tab and sf.tabs then
			for _, t in sf.tabs do
				if type(t) == 'table' and t.name == op.tabName then
					tab = t
					break
				end
			end
		end
		if not tab then return false, false end
		tab.pages = tab.pages or {}
		local pIdx = tonumber(op.pageIdx) or op.pageIdx
		if tab.pages[pIdx] or tab.pages[tostring(pIdx)] then return false, true end
		tab.pages[pIdx] = {name = op.name, windows = {}}
		return true, false
	elseif kind == 'renamePage' then
		local tab = sf.tabs and sf.tabs[op.tabName]
		if not tab and sf.tabs then
			for _, t in sf.tabs do
				if type(t) == 'table' and t.name == op.tabName then tab = t; break end
			end
		end
		local pIdx = tonumber(op.pageIdx) or op.pageIdx
		local pg = tab and tab.pages and (tab.pages[pIdx] or tab.pages[tostring(pIdx)])
		if not pg then return false, false end
		pg.name = op.name
		return true, false
	elseif kind == 'deletePage' then
		local tab = sf.tabs and sf.tabs[op.tabName]
		if not tab and sf.tabs then
			for _, t in sf.tabs do
				if type(t) == 'table' and t.name == op.tabName then tab = t; break end
			end
		end
		if not tab or not tab.pages then return false, false end
		local pIdx = tonumber(op.pageIdx) or op.pageIdx
		tab.pages[pIdx] = nil
		tab.pages[tostring(pIdx)] = nil
		if sf.activePage == pIdx then
			local fb = 1
			for k = 1, 5 do
				if tab.pages[k] or tab.pages[tostring(k)] then fb = k; break end
			end
			sf.activePage = fb
		end
		return true, false
	elseif kind == 'setCustomGif' then
		sf.customGifs = sf.customGifs or {}
		sf.customGifs[op.name] = (op.def ~= nil) and common.deepCopy(op.def) or nil
		return true, false
	elseif kind == 'setCustomTexture' then
		sf.customTextures = sf.customTextures or {}
		sf.customTextures[op.name] = (op.def ~= nil) and common.deepCopy(op.def) or nil
		return true, false
	elseif kind == 'setActivePalette' then
		sf.activePalette = op.name
		return true, false
	elseif kind == 'createPalette' then
		sf.keybindPalettes = sf.keybindPalettes or {}
		if sf.keybindPalettes[op.name] then return false, true end
		sf.keybindPalettes[op.name] = {}
		sf.activePalette = op.name
		return true, false
	elseif kind == 'deletePalette' then
		if sf.keybindPalettes then sf.keybindPalettes[op.name] = nil end
		if sf.activePalette == op.name then sf.activePalette = nil end
		return true, false
	elseif kind == 'setKeybind' then
		sf.keybindPalettes = sf.keybindPalettes or {}
		sf.keybindPalettes[op.palette] = sf.keybindPalettes[op.palette] or {}
		sf.keybindPalettes[op.palette][op.key] = (op.bind ~= nil) and common.deepCopy(op.bind) or nil
		return true, false
	elseif kind == 'setKeybindsBatch' then
		sf.keybindPalettes = sf.keybindPalettes or {}
		sf.keybindPalettes[op.palette] = sf.keybindPalettes[op.palette] or {}
		for k, v in (op.binds or {}) do
			sf.keybindPalettes[op.palette][k] = common.deepCopy(v)
		end
		return true, false
	elseif kind == 'setKeybindsForTarget' then
		sf.keybindPalettes = sf.keybindPalettes or {}
		sf.keybindPalettes[op.palette] = sf.keybindPalettes[op.palette] or {}
		local pal = sf.keybindPalettes[op.palette]
		if type(op.clearActions) == 'table' and op.target ~= nil then
			local actSet = {}
			for _, a in op.clearActions do actSet[a] = true end
			for k, b in table.clone(pal) do
				if type(b) == 'table' and actSet[b.action] and b.target == op.target then
					pal[k] = nil
				end
			end
		elseif type(op.match) == 'table' then
			local m = op.match
			for k, b in table.clone(pal) do
				if type(b) == 'table' and b.action == m.action and b.target == m.target and b.scope == m.scope and b.tabName == m.tabName then
					pal[k] = nil
				end
			end
		end
		for k, v in (op.binds or {}) do
			pal[k] = common.deepCopy(v)
		end
		return true, false
	elseif kind == 'addWallpaper' then
		sf.customWallpapers = sf.customWallpapers or {}
		table.insert(sf.customWallpapers, common.deepCopy(op.wp))
		return true, false
	elseif kind == 'renameWallpaper' then
		for _, wp in (sf.customWallpapers or {}) do
			if wp.id == op.id then
				wp.name = op.name
				return true, false
			end
		end
		return false, false
	elseif kind == 'deleteWallpaper' then
		if type(sf.customWallpapers) == 'table' then
			for idx, wp in sf.customWallpapers do
				if wp.id == op.id then
					table.remove(sf.customWallpapers, idx)
					return true, false
				end
			end
		end
		return false, false
	end

	return false, false
end

return common
