--[[
  this handles the visual look and feel of blur v1 (monochrome palette, title casing,
  custom theme presets, and canvas wallpaper styling) , if you want to tweak the default
  dark colors or add a new built-in theme preset this is the exact file to edit
]]
local Theme = {}

Theme.Color = {

	Void        = Color3.fromRGB(0, 0, 0),
	Canvas      = Color3.fromRGB(0, 0, 0),
	Surface     = Color3.fromRGB(28, 28, 30),
	SurfaceAlt  = Color3.fromRGB(28, 28, 30),
	Tile        = Color3.fromRGB(44, 44, 46),
	TileHover   = Color3.fromRGB(58, 58, 60),
	TileActive  = Color3.fromRGB(72, 72, 74),

	CardTop     = Color3.fromRGB(44, 44, 46),
	CardBot     = Color3.fromRGB(36, 36, 38),
	CardSetTop  = Color3.fromRGB(72, 72, 74),
	CardSetBot  = Color3.fromRGB(58, 58, 60),

	Stroke      = Color3.fromRGB(72, 72, 76),
	StrokeBright= Color3.fromRGB(242, 242, 247),
	StrokeDim   = Color3.fromRGB(56, 56, 60),
	Dot         = Color3.fromRGB(46, 46, 50),
	Scroll      = Color3.fromRGB(99, 99, 102),

	Text        = Color3.fromRGB(255, 255, 255),
	TextSoft    = Color3.fromRGB(209, 209, 214),
	TextDim     = Color3.fromRGB(142, 142, 147),
	TextMuted   = Color3.fromRGB(99, 99, 102),

	White       = Color3.fromRGB(255, 255, 255),
	Amber       = Color3.fromRGB(255, 159, 10),
	AmberBright = Color3.fromRGB(255, 179, 64),
	AmberSoft   = Color3.fromRGB(56, 36, 8),
	Red         = Color3.fromRGB(255, 69, 58),
	RedSoft     = Color3.fromRGB(54, 18, 16),
	Green       = Color3.fromRGB(48, 209, 88),
	Yellow      = Color3.fromRGB(255, 214, 10),
	Gold        = Color3.fromRGB(255, 214, 10),
	Knob        = Color3.fromRGB(142, 142, 147),
}

local sansFamily = Font.fromEnum(Enum.Font.BuilderSans).Family
local monoFamily = Font.fromEnum(Enum.Font.RobotoMono).Family

Theme.Font = {
	regular    = Font.new(sansFamily, Enum.FontWeight.Regular, Enum.FontStyle.Normal),
	medium     = Font.new(sansFamily, Enum.FontWeight.Medium, Enum.FontStyle.Normal),
	semiBold   = Font.new(sansFamily, Enum.FontWeight.SemiBold, Enum.FontStyle.Normal),
	bold       = Font.new(sansFamily, Enum.FontWeight.Bold, Enum.FontStyle.Normal),
	italic     = Font.new(sansFamily, Enum.FontWeight.Regular, Enum.FontStyle.Italic),
	boldItalic = Font.new(sansFamily, Enum.FontWeight.Bold, Enum.FontStyle.Italic),
	mono       = Font.new(monoFamily, Enum.FontWeight.Medium, Enum.FontStyle.Normal),
	monoBold   = Font.new(monoFamily, Enum.FontWeight.Bold, Enum.FontStyle.Normal),
}

Theme.Radius = {
	sm   = 10,
	md   = 14,
	lg   = 18,
	xl   = 24,
	pill = 999,
}

function Theme.titleCase(str)
	if type(str) ~= 'string' or str == '' then
		return str
	end
	if string.find(str, '<', 1, true) then
		return str
	end
	local keepUpper = {
		bpm = 'BPM', dmx = 'DMX', gif = 'GIF', led = 'LED', rgb = 'RGB',
		hsv = 'HSV', ui = 'UI', id = 'ID', pwm = 'PWM',
	}
	return (string.gsub(str, '[%w%+%-%/]+', function(word)
		local low = string.lower(word)
		if keepUpper[low] then
			return keepUpper[low]
		end
		return string.upper(string.sub(word, 1, 1)) .. string.lower(string.sub(word, 2))
	end))
end

Theme.Icons = {

	logo      = '',
	wheel     = 'rbxassetid://13753280165',
	pointer   = 'rbxassetid://11799593037',
	clock     = 'rbxassetid://14337293796',
	keybinds  = 'rbxassetid://14337389550',
	whitelist = 'rbxassetid://15358431929',
	showfile  = 'rbxassetid://16919900912',
	search    = 'rbxassetid://14337406489',
	trash     = 'rbxassetid://14625336214',
	arrow     = 'rbxassetid://14312306598',
	viewport  = 'rbxassetid://109128829245505',
	language  = 'rbxassetid://125111796135550',
	addons    = 'rbxassetid://95443835197090',
	about     = 'rbxassetid://127504513777103',
	gradient  = 'rbxassetid://111583760491864',

	canvas    = '',
	extras    = '',
	record    = '',
	selectFix = '',
	clearSel  = '',
	encoders  = '',
	blackout  = '',
	tabs      = '',
	hoist     = '',

	forms = {
		['flat+']   = 'rbxassetid://16113707771',
		['flat-']   = 'rbxassetid://16113708957',
		bump        = 'rbxassetid://9816442027',
		cosine      = 'rbxassetid://9816442504',
		['phase 1'] = 'rbxassetid://9816444311',
		['phase 2'] = 'rbxassetid://9816444880',
		['phase 3'] = 'rbxassetid://9816445425',
		pwm         = 'rbxassetid://9816445879',
		['ramp-']   = 'rbxassetid://9816446327',
		['ramp+']   = 'rbxassetid://9816446604',
		ramp        = 'rbxassetid://9816447069',
		sine        = 'rbxassetid://9816448322',
		swing       = 'rbxassetid://9816448872',
	},
}

return Theme
