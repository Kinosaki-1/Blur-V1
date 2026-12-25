--[[
  the visual & audio & macro node canvas ! lets you spawn nodes, drag them around, hold
  middle mouse to pan, wire outputs to inputs with bezier cables, search all 7 operator
  families (TOP, CHOP, SOP, POP, DAT, MAT, COMP), tweak sliders with a live zero-lag
  preview, and save patches straight into Visuals, Filter, or Macros pools
]]
local userInput = game:GetService('UserInputService')

local nodeGraph = {}

local shared = nil
local common = nil

function nodeGraph.init(sharedMod, commonMod)
	shared = sharedMod
	common = commonMod
end

nodeGraph.AUDIO_NODES = {
	{kind = 'Chorus',       label = 'Chorus',       color = Color3.fromRGB(90, 175, 255),  params = {{k = 'Depth', label = 'Depth', min = 0, max = 1, def = 0.45}, {k = 'Rate', label = 'Rate', min = 0.1, max = 10, def = 1.5}, {k = 'Mix', label = 'Mix', min = 0, max = 1, def = 0.5}}},
	{kind = 'Compressor',   label = 'Compressor',   color = Color3.fromRGB(255, 165, 70),  params = {{k = 'Threshold', label = 'Thresh', min = -40, max = 0, def = -14}, {k = 'Ratio', label = 'Ratio', min = 1, max = 20, def = 4}, {k = 'MakeupGain', label = 'Gain', min = 0, max = 20, def = 2}}},
	{kind = 'Distortion',   label = 'Distortion',   color = Color3.fromRGB(245, 85, 85),   params = {{k = 'Level', label = 'Drive', min = 0, max = 1, def = 0.4}}},
	{kind = 'Echo',         label = 'Echo',         color = Color3.fromRGB(115, 220, 175), params = {{k = 'DelayTime', label = 'Delay', min = 0.05, max = 1.5, def = 0.35}, {k = 'Feedback', label = 'Fdbk', min = 0, max = 0.9, def = 0.4}, {k = 'WetLevel', label = 'Wet', min = -40, max = 6, def = -6}}},
	{kind = 'Equalizer',    label = 'Equalizer',    color = Color3.fromRGB(130, 195, 255), params = {{k = 'LowGain', label = 'Low', min = -24, max = 18, def = 0}, {k = 'MidGain', label = 'Mid', min = -24, max = 18, def = 0}, {k = 'HighGain', label = 'High', min = -24, max = 18, def = 0}}},
	{kind = 'Filter',       label = 'Filter',       color = Color3.fromRGB(190, 130, 255), params = {{k = 'Frequency', label = 'Freq', min = 80, max = 12000, def = 1200}, {k = 'Q', label = 'Res Q', min = 0.5, max = 10, def = 1.4}}},
	{kind = 'Limiter',      label = 'Limiter',      color = Color3.fromRGB(255, 120, 95),  params = {{k = 'MaxLevel', label = 'Ceil', min = -24, max = 0, def = -1}}},
	{kind = 'PitchShifter', label = 'PitchShifter', color = Color3.fromRGB(255, 205, 75),  params = {{k = 'Pitch', label = 'Pitch', min = 0.5, max = 2.0, def = 1.0}}},
	{kind = 'Reverb',       label = 'Reverb',       color = Color3.fromRGB(105, 160, 255), params = {{k = 'DecayTime', label = 'Decay', min = 0.2, max = 8, def = 2.4}, {k = 'WetLevel', label = 'Wet', min = -40, max = 6, def = -8}}},
	{kind = 'Gate',         label = 'Gate',         color = Color3.fromRGB(235, 150, 90),  params = {{k = 'Threshold', label = 'Thresh', min = -60, max = 0, def = -30}}},
	{kind = 'Tremolo',      label = 'Tremolo',      color = Color3.fromRGB(150, 230, 120), params = {{k = 'Rate', label = 'Rate', min = 0.5, max = 16, def = 4}, {k = 'Depth', label = 'Depth', min = 0, max = 1, def = 0.5}}},
	{kind = 'Flanger',      label = 'Flanger',      color = Color3.fromRGB(245, 130, 210), params = {{k = 'Rate', label = 'Rate', min = 0.1, max = 8, def = 0.8}, {k = 'Depth', label = 'Depth', min = 0, max = 1, def = 0.55}, {k = 'Mix', label = 'Mix', min = 0, max = 1, def = 0.5}}},
}

nodeGraph.TD_FAMILY_COLORS = {
	TOP  = Color3.new(0.410, 0.360, 0.575),
	CHOP = Color3.new(0.385, 0.550, 0.275),
	SOP  = Color3.new(0.290, 0.500, 0.700),
	POP  = Color3.new(0.315, 0.305, 0.750),
	DAT  = Color3.new(0.575, 0.360, 0.500),
	MAT  = Color3.new(0.625, 0.580, 0.280),
	COMP = Color3.new(0.450, 0.450, 0.480),
}

nodeGraph.TD_FAVORITES = {
	TOP  = {'render', 'noise', 'circle', 'ramp', 'feedback', 'transform', 'level', 'over', 'composite', 'displace', 'mirror', 'bloom', 'rgbadelay', 'lighttunnel', 'julia', 'chopto', 'blur', 'hsvadjust', 'edge', 'kaleidoscope', 'chromaticaberration', 'pixelate', 'threshold', 'constant', 'add', 'multiply', 'screen'},
	CHOP = {'audioanalysis', 'audioanalyzer', 'lfo', 'beat', 'math', 'lag', 'filter', 'noise', 'trigger', 'envelope', 'wave', 'constant', 'speed', 'limit', 'select', 'merge', 'trail', 'analyze'},
	SOP  = {'superquad', 'sphere', 'torus', 'grid', 'tube', 'box', 'circle', 'line', 'noise', 'twist', 'transform', 'subdivide', 'facet', 'copy', 'merge', 'particle'},
	POP  = {'sphere', 'grid', 'line', 'pointgenerator', 'noise', 'forceradial', 'force', 'transform', 'math', 'attribute', 'copy', 'merge', 'trail', 'limit'},
	DAT  = {'table', 'text', 'evaluate', 'select', 'merge', 'sort', 'convert', 'chopto', 'sopto'},
	MAT  = {'pbr', 'phong', 'constant', 'wireframe', 'line', 'glsl'},
	COMP = {'projectionmapper', 'geometry', 'camera', 'light', 'container', 'base', 'panel'},
}

local TD_DEFAULT_PARAMS = {
	TOP = {
		render = {camDist = 14, tz = 0, scale = 1.0, fov = 60, style = 'shadedWire', hue = 195},
		noise = {type = 'fbm', period = 3.2, harmonics = 3, monochrome = false},
		circle = {rx = 0.26, ry = 0.26, borderWidth = 0.06, softness = 0.04},
		ramp = {type = 'radial', phase = 0, period = 1},
		feedback = {targetOp = ''},
		transform = {sx = 1.06, sy = 1.06, rotate = 3.5, extend = 'zero'},
		level = {brightness = 1.0, contrast = 1.25, gamma = 1.0, opacity = 0.95},
		displace = {weightX = 0.22, weightY = 0.22, extend = 'mirror'},
		mirror = {axis = 'kaleidoscope'},
		bloom = {threshold = 0.35, radius = 3, bloomIntensity = 0.9},
		rgbadelay = {rDelay = 0, gDelay = 4, bDelay = 8},
		lighttunnel = {radius = 0.62},
		julia = {scale = 1.15, iter = 18, cr = -0.72, ci = 0.27},
		blur = {radius = 2},
		hsvadjust = {hueoffset = 45, satmult = 1.1, valmult = 1.0},
		over = {opacity = 1.0},
		composite = {operation = 'over', opacity = 1.0},
		chopto = {gain = 1.5},
	},
	CHOP = {
		audioanalysis = {lowGain = 1.8, midGain = 2.0},
		audioanalyzer = {gain = 1.8, bins = 48},
		lfo = {type = 'sin', frequency = 0.4, amplitude = 1.0, offset = 0},
		math = {mult = 1.0, add = 0},
		lag = {lagUp = 0.05, lagDown = 0.25},
	},
	SOP = {
		superquad = {rows = 12, cols = 18, scale = 5.5, m1 = 6, m2 = 6},
		sphere = {rows = 12, cols = 16, scale = 5.0},
		torus = {rows = 12, cols = 18, scale = 5.0},
		noise = {amp = 0.7, period = 4.0},
		twist = {strength = 22},
	},
	POP = {
		sphere = {count = 140, radius = 10},
		grid = {count = 140, radius = 12},
		noise = {amp = 2.4, period = 6.0, speed = 0.7},
		forceradial = {strength = 1.5, vortex = 8.0, radius = 22},
	},
}

local TD_ENUM_CYCLES = {
	type = {'fbm', 'perlin', 'cellular', 'simplex', 'sin', 'tri', 'ramp', 'pulse', 'radial', 'horizontal', 'vertical'},
	axis = {'kaleidoscope', 'x', 'y', 'xy'},
	extend = {'zero', 'hold', 'repeat', 'mirror'},
	operation = {'over', 'add', 'multiply', 'screen', 'difference', 'subtract', 'max', 'min'},
	sliceMode = {'stageUnfold', 'spatialSlice', 'cylindrical', 'perWall', 'fitEach'},
	filterMode = {'smooth', 'crisp'},
	channel = {'kick', 'mid', 'high', 'rms', 'chan1'},
	style = {'shadedWire', 'wireframe', 'holoMesh', 'solidGlow'},
}

local function inferParamRange(k, val)
	local kl = tostring(k):lower()
	if kl == 'camdist' then return 4, 40 end
	if kl == 'tx' or kl == 'ty' or kl == 'tz' then return -12, 12 end
	if kl == 'fov' then return 20, 105 end
	if kl == 'hue' then return 0, 360 end
	if kl == 'hueshift' or kl == 'rotspeedy' or kl == 'rotspeedx' then return -90, 90 end
	if kl == 'pointsize' then return 1.0, 7.0 end
	if kl == 'majorradius' or kl == 'minorradius' then return 0.3, 10 end
	if kl:find('rot') or kl == 'hueoffset' then return -180, 180 end
	if kl == 'strength' then return -90, 90 end
	if kl == 'count' or kl == 'bins' then return 16, 300 end
	if kl == 'rows' or kl == 'cols' or kl == 'iter' then return 4, 32 end
	if kl:find('delay') then return 0, 16 end
	if kl == 'radius' then return (val > 2) and 1 or 0.05, (val > 2) and 40 or 1.5 end
	if kl == 'period' or kl == 'scale' or kl == 'vortex' then return 0.1, 20 end
	if kl == 'originy' then return 4, 45 end
	if kl == 'sx' or kl == 'sy' or kl == 'brightness' or kl == 'contrast' or kl == 'gamma' or kl == 'satmult' or kl == 'valmult' or kl:find('gain') then return 0.1, 3.0 end
	if kl == 'opacity' or kl == 'threshold' or kl == 'softness' or kl == 'borderwidth' or kl == 'rx' or kl == 'ry' or kl:find('weight') then return 0, 1.0 end
	if kl == 'cr' or kl == 'ci' then return -1.5, 1.5 end
	if kl == 'harmonics' then return 1, 6 end
	local span = math.max(2, math.abs(val) * 3)
	return (val < 0) and -span or 0, span
end

nodeGraph.GIF_NODES = {
	{kind = 'TD_TOP',       label = 'TOP',      tdFamily = 'TOP',  color = nodeGraph.TD_FAMILY_COLORS.TOP,  params = {}},
	{kind = 'TD_CHOP',      label = 'CHOP',  tdFamily = 'CHOP', color = nodeGraph.TD_FAMILY_COLORS.CHOP, params = {}},
	{kind = 'TD_SOP',       label = 'SOP', tdFamily = 'SOP',  color = nodeGraph.TD_FAMILY_COLORS.SOP,  params = {}},
	{kind = 'TD_POP',       label = 'POP',  tdFamily = 'POP',  color = nodeGraph.TD_FAMILY_COLORS.POP,  params = {}},
	{kind = 'TD_DAT',       label = 'DAT',    tdFamily = 'DAT',  color = nodeGraph.TD_FAMILY_COLORS.DAT,  params = {}},
	{kind = 'TD_MAT',       label = 'MAT',  tdFamily = 'MAT',  color = nodeGraph.TD_FAMILY_COLORS.MAT,  params = {}},
	{kind = 'TD_COMP',      label = 'COMP',    tdFamily = 'COMP', color = nodeGraph.TD_FAMILY_COLORS.COMP, params = {}},
	{kind = 'DisplayGroup', label = 'Display Out',   color = Color3.fromRGB(205, 210, 220), params = {
		{k = 'group',      label = 'Displays', isPicker = 'displayGroup', def = '__all__'},
		{k = 'sliceMode',  label = 'Mapping',  isCycle = {'stageUnfold', 'spatialSlice', 'cylindrical', 'perWall', 'fitEach'}, def = 'stageUnfold'},
		{k = 'filterMode', label = 'Filter',   isCycle = {'smooth', 'crisp'}, def = 'smooth'},
	}},
	{kind = 'Render3DQuick', label = '3D Render TOP', quickTd = {kind = 'TD_TOP', opType = 'render'}, color = nodeGraph.TD_FAMILY_COLORS.TOP, params = {}},
	{kind = 'AudioQuick',    label = 'Audio FFT CHOP', quickTd = {kind = 'TD_CHOP', opType = 'audioanalysis'}, color = nodeGraph.TD_FAMILY_COLORS.CHOP, params = {}},
	{kind = 'StageMeshOut',  label = '3D Mesh Out',   hiddenFromPalette = true, color = Color3.fromRGB(165, 205, 240), params = {}},
	{kind = 'StagePointOut', label = '3D Points Out', hiddenFromPalette = true, color = Color3.fromRGB(170, 175, 245), params = {}},

	{kind = 'GifSource',    label = 'GIF In',      hiddenFromPalette = true, color = Color3.fromRGB(200, 165, 215), params = {
		{k = 'gifName', label = 'GIF',    isPicker = 'gif', def = 'Example'},
		{k = 'fitMode', label = 'Layout', isCycle = {'slice', 'tile', 'stretch', 'repeat2x', 'repeat4x'}, def = 'slice'},
		{k = 'speed',   label = 'Speed',  min = 0.2, max = 3, def = 1.0},
	}},
	{kind = 'ShapeDecal',   label = 'Shape Decal', hiddenFromPalette = true, color = Color3.fromRGB(215, 175, 145), params = {
		{k = 'shape',    label = 'Decal',     isPicker = 'shape', def = 'square'},
		{k = 'color',    label = 'Color',     isPicker = 'color', def = '255,255,255'},
		{k = 'priority', label = 'Layer Pri', min = 1, max = 20, def = 2},
		{k = 'count',    label = 'Count',     min = 1, max = 12, def = 4},
		{k = 'spacing',  label = 'Spacing',   min = 0.04, max = 0.35, def = 0.12},
		{k = 'motion',   label = 'Motion',    isCycle = {'zoomOut', 'zoomIn', 'pulse', 'spin', 'twist', 'static'}, def = 'zoomOut'},
		{k = 'fitMode',  label = 'Layout',    isCycle = {'slice', 'tile', 'stretch'}, def = 'slice'},
		{k = 'speed',    label = 'Speed',     min = 0.1, max = 4, def = 1.0},
	}},
	{kind = 'AudioAnalyze', label = 'Audio CHOP',        hiddenFromPalette = true, color = Color3.fromRGB(145, 210, 165), params = {
		{k = 'band',      label = 'Band',   isCycle = {'sub', 'mid', 'peak', 'master'}, def = 'sub'},
		{k = 'threshold', label = 'Thresh', min = 0.02, max = 0.9, def = 0.18},
		{k = 'gain',      label = 'Gain',   min = 0.5, max = 4.0, def = 1.6},
		{k = 'lag',       label = 'Smooth', min = 0.02, max = 0.6, def = 0.15},
	}},
	{kind = 'Transform',    label = 'Transform',   hiddenFromPalette = true, color = Color3.fromRGB(185, 165, 215), params = {
		{k = 'scale',   label = 'Scale',   min = 0.2, max = 2.5, def = 1.0},
		{k = 'rotate',  label = 'Rotate',  min = -180, max = 180, def = 0},
		{k = 'rotStep', label = 'Twist',   min = -45, max = 45, def = 0},
		{k = 'offsetX', label = 'OffsetX', min = -0.4, max = 0.4, def = 0},
		{k = 'offsetY', label = 'OffsetY', min = -0.4, max = 0.4, def = 0},
		{k = 'react',   label = 'Audio',   isCycle = {'none', 'scalePulse', 'zoomInOut', 'spin', 'twist', 'shake'}, def = 'scalePulse'},
	}},
	{kind = 'Level',        label = 'Level / FX',  hiddenFromPalette = true, color = Color3.fromRGB(215, 195, 145), params = {
		{k = 'opacity', label = 'Alpha', min = 0.05, max = 1.0, def = 1.0},
		{k = 'color',   label = 'Tint',  isPicker = 'color', def = '255,255,255'},
		{k = 'react',   label = 'Audio', isCycle = {'none', 'fadeIn', 'strobe', 'colorShift', 'onOffGate'}, def = 'fadeIn'},
	}},
	{kind = 'Composite',    label = 'Composite / Mask',  hiddenFromPalette = true, color = Color3.fromRGB(165, 195, 215), params = {
		{k = 'op',    label = 'Blend', isCycle = {'over', 'add', 'mask', 'invertMask'}, def = 'over'},
		{k = 'alpha', label = 'Mix',   min = 0.05, max = 1.0, def = 1.0},
	}},
}

nodeGraph.MACRO_NODES = {
	{kind = 'SelectGroup',  label = 'Select Group',   color = Color3.fromRGB(95, 185, 255),  params = {
		{k = 'group', label = 'Group', isPicker = 'group', def = '__selected__'},
	}},
	{kind = 'SetAttr',      label = 'Set Attribute',  color = Color3.fromRGB(255, 195, 80),  params = {
		{k = 'attr',  label = 'Attr',  isCycle = {'dim', 'pan', 'tilt', 'zoom', 'iris', 'shutter'}, def = 'dim'},
		{k = 'value', label = 'Value', min = 0, max = 100, def = 100},
	}},
	{kind = 'SetColor',     label = 'Set Color',      color = Color3.fromRGB(245, 115, 195), params = {
		{k = 'color', label = 'Color', isPicker = 'color', def = '255,255,255'},
		{k = 'mode',  label = 'Target', isCycle = {'group', 'sweepL', 'sweepH'}, def = 'group'},
	}},
	{kind = 'Wait',         label = 'Wait / Delay',   color = Color3.fromRGB(165, 175, 195), params = {
		{k = 'sec', label = 'Seconds', min = 0.05, max = 15, def = 0.5},
	}},
	{kind = 'ToggleEffect', label = 'Toggle Effect',  color = Color3.fromRGB(185, 130, 255), params = {
		{k = 'slot', label = 'Effect', isPicker = 'effect', def = ''},
	}},
	{kind = 'PyroFirework', label = 'Pyro / Firework',color = Color3.fromRGB(255, 125, 80),  params = {
		{k = 'action', label = 'FX', isCycle = {'co2_jet', 'flame_burst', 'spark_fountain', 'fw_star', 'fw_omega'}, def = 'co2_jet'},
		{k = 'power',  label = 'Dur/Cnt', min = 0.5, max = 8, def = 1.5},
	}},
	{kind = 'AudioAction',  label = 'Audio Control',  color = Color3.fromRGB(105, 230, 150), params = {
		{k = 'op', label = 'Action', isCycle = {'play', 'pause', 'stop', 'flat_eq'}, def = 'play'},
	}},
	{kind = 'Blackout',     label = 'Blackout',       color = Color3.fromRGB(235, 80, 80),   params = {
		{k = 'mode', label = 'Mode', isCycle = {'toggle', 'on', 'off'}, def = 'toggle'},
	}},
}

local COLOR_SWATCHES = {
	{label = 'White',      val = '255,255,255'},
	{label = 'Warm White', val = '255,220,175'},
	{label = 'Red',        val = '255,40,40'},
	{label = 'Orange',     val = '255,135,35'},
	{label = 'Gold',       val = '255,215,55'},
	{label = 'Green',      val = '40,235,95'},
	{label = 'Cyan',       val = '55,225,255'},
	{label = 'Blue',       val = '45,115,255'},
	{label = 'Purple',     val = '165,70,255'},
	{label = 'Magenta',    val = '255,55,195'},
}

local SHAPE_OPTIONS = {
	{label = 'Nested Squares', val = 'square'},
	{label = 'Nested Diamonds', val = 'diamond'},
	{label = 'Nested Rings',  val = 'rings'},
	{label = 'Nested Octagons',         val = 'octagon'},
	{label = 'Decal: Gobo Shape 1',     val = 'decal:rbxassetid://6622219619'},
	{label = 'Decal: Gobo Shape 2',     val = 'decal:rbxassetid://18701489633'},
	{label = 'Decal: Gobo Shape 3',     val = 'decal:rbxassetid://18627855624'},
	{label = 'Decal: Gobo Shape 4',     val = 'decal:rbxassetid://18730066851'},
	{label = 'Decal: Gobo Shape 5',     val = 'decal:rbxassetid://18584047501'},
	{label = 'Decal: Gobo Shape 6',     val = 'decal:rbxassetid://18701530313'},
	{label = 'Decal: Gobo Shape 7',     val = 'decal:rbxassetid://2701597232'},
	{label = 'Decal: Gobo Shape 8',     val = 'decal:rbxassetid://3303690758'},
	{label = 'Decal: Gobo Shape 9',     val = 'decal:rbxassetid://3282418544'},
	{label = 'Decal: Gobo Shape 10',    val = 'decal:rbxassetid://512292196'},
	{label = 'Decal: Gobo Shape 11',    val = 'decal:rbxassetid://1558668664'},
	{label = 'Decal: Gobo Shape 12',    val = 'decal:rbxassetid://1558669980'},
	{label = 'Decal: Gobo Shape 13',    val = 'decal:rbxassetid://2781462608'},
	{label = 'Decal: Gobo Shape 14',    val = 'decal:rbxassetid://512234201'},
	{label = 'Decal: Gobo Shape 15',    val = 'decal:rbxassetid://917186750'},
	{label = 'Decal: Gobo Shape 16',    val = 'decal:rbxassetid://438556212'},
	{label = 'Decal: Gobo Shape 17',    val = 'decal:rbxassetid://1558669227'},
	{label = 'Decal: Gobo Shape 18',    val = 'decal:rbxassetid://512294861'},
	{label = 'Decal: Gobo Shape 19',    val = 'decal:rbxassetid://535378732'},
	{label = 'Decal: Soft Gradient',    val = 'decal:rbxassetid://908770358'},
	{label = 'Pulse Bars',         val = 'bars'},
	{label = 'Diagonal Stripes',        val = 'stripes'},
}

local function groupContainsDisplay(slot)
	if type(slot) ~= 'table' or type(slot.selections) ~= 'table' then return false end
	for _, sel in ipairs(slot.selections) do
		if type(sel) == 'table' and tostring(sel.fixture or ''):lower() == 'display' then
			return true
		end
	end
	return false
end

local function openSmartPicker(modalHost, pickerKind, title, curVal, onPick)
	local items = {}
	if pickerKind == 'gif' then
		local addonsCat = shared and shared.addonCatalog
		if not addonsCat then
			pcall(function()
				local blurRoot = workspace:FindFirstChild('Blur')
				local cat = blurRoot and blurRoot:FindFirstChild('Core') and blurRoot.Core:FindFirstChild('AddonCatalog')
				if cat then addonsCat = require(cat) end
			end)
		end
		if addonsCat and type(addonsCat.gifs) == 'table' then
			for _, g in ipairs(addonsCat.gifs) do
				if g and g.name then
					table.insert(items, {label = g.name, onClick = function() onPick(g.name) end})
				end
			end
		end
		if shared and shared.showfile and type(shared.showfile.customGifs) == 'table' then
			for k, cg in pairs(shared.showfile.customGifs) do
				local nm = (type(cg) == 'table' and cg.name) or tostring(k)
				table.insert(items, {label = '[Custom] ' .. nm, onClick = function() onPick(nm) end})
			end
		end
		if #items == 0 then
			table.insert(items, {label = 'Example', onClick = function() onPick('Example') end})
		end
		modalHost:openMenu(title, 'pick a gif from your catalog (no typing needed)', items)
	elseif pickerKind == 'group' or pickerKind == 'displayGroup' then
		local dispOnly = (pickerKind == 'displayGroup')
		table.insert(items, {label = dispOnly and 'All Displays' or 'All Displays / All Selected', onClick = function() onPick('__all__') end})
		if shared and shared.showfile and type(shared.showfile.tabs) == 'table' then
			for _, tab in pairs(shared.showfile.tabs) do
				for _, pg in ipairs(tab.pages or {}) do
					for _, w in ipairs(pg.windows or {}) do
						if w.kind == 'group' and type(w.slots) == 'table' then
							for sk, sl in pairs(w.slots) do
								if sk ~= '1,1' and type(sl) == 'table' and sl.name then
									if (not dispOnly) or groupContainsDisplay(sl) then
										local nm = sl.name
										table.insert(items, {label = `Group: {nm}`, onClick = function() onPick(nm) end})
									end
								end
							end
						end
					end
				end
			end
		end
		if dispOnly and #items == 1 then
			table.insert(items, {label = 'All Displays', onClick = function() onPick('__all__') end})
		end
		modalHost:openMenu(title, dispOnly and 'only groups containing display fixtures are shown' or 'select a saved group from your showfile', items)
	elseif pickerKind == 'effect' then
		if shared and shared.showfile and type(shared.showfile.tabs) == 'table' then
			for _, tab in pairs(shared.showfile.tabs) do
				for _, pg in ipairs(tab.pages or {}) do
					for _, w in ipairs(pg.windows or {}) do
						if (w.kind == 'effect' or w.kind == 'macros') and type(w.slots) == 'table' then
							for sk, sl in pairs(w.slots) do
								if sk ~= '1,1' and type(sl) == 'table' and sl.name then
									local path = `{w.name or w.kind}/{sl.name}`
									table.insert(items, {label = `[{w.kind}] {sl.name}`, onClick = function() onPick(path) end})
								end
							end
						end
					end
				end
			end
		end
		if #items == 0 then
			table.insert(items, {label = 'None', onClick = function() end})
		end
		modalHost:openMenu(title, 'select an effect or macro slot from your showfile', items)
	elseif pickerKind == 'color' then
		for _, sw in ipairs(COLOR_SWATCHES) do
			table.insert(items, {label = sw.label, onClick = function() onPick(sw.val) end})
		end
		table.insert(items, {label = 'Custom R,G,B...', onClick = function()
			modalHost:openTextInput({title = 'custom r,g,b (e.g. 255,100,50)', initial = tostring(curVal or '255,255,255'), onAccept = onPick})
		end})
		modalHost:openMenu(title, 'pick a color swatch or custom RGB', items)
	elseif pickerKind == 'shape' then
		table.insert(items, {label = '+ Custom Roblox Decal ID...', onClick = function()
			modalHost:openTextInput({
				title = 'paste roblox decal / image asset id',
				initial = tostring(curVal or ''):gsub('^decal:', ''),
				onAccept = function(raw)
					local digits = tostring(raw or ''):match('(%d+)')
					if digits then onPick('decal:rbxassetid://' .. digits) end
				end,
			})
		end})
		for _, sh in ipairs(SHAPE_OPTIONS) do
			table.insert(items, {label = sh.label, onClick = function() onPick(sh.val) end})
		end
		modalHost:openMenu(title, 'pick a verified stage decal, nested tunnel shape, or custom Roblox Decal ID', items)
	end
end

local function makeCorner(p, r)
	local c = Instance.new('UICorner')
	c.CornerRadius = UDim.new(0, r or 10)
	c.Parent = p
	return c
end

local function makeStroke(p, col, thick, trans)
	local s = Instance.new('UIStroke')
	s.Color = col or common.color.stroke
	s.Thickness = thick or 1.5
	s.Transparency = trans or 0.2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.BorderStrokePosition = Enum.BorderStrokePosition.Inner
	s.Parent = p
	return s
end

local function openTDOpBrowser(modalHost, family, onPickOp)
	local tdEng = shared and shared.tdRuntime and shared.tdRuntime.getEngine and shared.tdRuntime.getEngine()
	local ops = {}
	local seen = {}

	for _, fav in ipairs(nodeGraph.TD_FAVORITES[family] or {}) do
		if not seen[fav] then
			seen[fav] = true
			table.insert(ops, {opType = fav, fav = true})
		end
	end
	if tdEng and tdEng.Registry and tdEng.Registry.getByFamily then
		local famList = tdEng.Registry.getByFamily(family) or {}
		table.sort(famList, function(a, b) return tostring(a) < tostring(b) end)
		for _, opName in ipairs(famList) do
			if not seen[opName] then
				seen[opName] = true
				table.insert(ops, {opType = opName, fav = false})
			end
		end
	end

	local famCol = nodeGraph.TD_FAMILY_COLORS[family] or common.color.white
	local bm = modalHost:openCustom({
		title = `select {family} operator ({#ops} available)`,
		subtitle = 'type to filter all registered operators in this family, or click a tile to spawn',
		width = 760,
		height = 500,
		noAnim = true,
		actions = {{kind = 'close'}},
	})
	local bBody = bm.body

	local searchBox = Instance.new('TextBox')
	searchBox.Size = UDim2.new(1, 0, 0, 38)
	searchBox.BackgroundColor3 = common.color.black
	searchBox.FontFace = common.font.semiBold
	searchBox.PlaceholderText = `Search {family} operators (e.g. noise, feedback, bloom, audioanalysis, superquad)...`
	searchBox.PlaceholderColor3 = common.color.textMuted
	searchBox.Text = ''
	searchBox.TextColor3 = common.color.white
	searchBox.TextSize = 14
	searchBox.ClearTextOnFocus = false
	searchBox.TextXAlignment = Enum.TextXAlignment.Left
	searchBox.ZIndex = 7
	searchBox.Parent = bBody
	makeCorner(searchBox, 9)
	makeStroke(searchBox, famCol, 1.4, 0.2)
	local pad = Instance.new('UIPadding')
	pad.PaddingLeft = UDim.new(0, 12)
	pad.Parent = searchBox

	local scroll = Instance.new('ScrollingFrame')
	scroll.Position = UDim2.fromOffset(0, 48)
	scroll.Size = UDim2.new(1, 0, 1, -48)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.ScrollBarThickness = 5
	scroll.ZIndex = 6
	scroll.Parent = bBody

	local grid = Instance.new('UIGridLayout')
	grid.CellSize = UDim2.fromOffset(172, 34)
	grid.CellPadding = UDim2.fromOffset(8, 8)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = scroll

	local function renderList(q)
		for _, ch in ipairs(scroll:GetChildren()) do
			if ch:IsA('GuiObject') then ch:Destroy() end
		end
		local low = tostring(q or ''):lower():gsub('^%s+', ''):gsub('%s+$', '')
		local idx = 0
		for _, item in ipairs(ops) do
			if low == '' or item.opType:lower():find(low, 1, true) then
				idx += 1
				local btn = Instance.new('TextButton')
				btn.LayoutOrder = idx
				btn.BackgroundColor3 = common.color.tile
				btn.AutoButtonColor = false
				btn.FontFace = item.fav and common.font.semiBold or common.font.regular
				btn.Text = item.opType
				btn.TextColor3 = item.fav and common.color.white or common.color.textSoft
				btn.TextSize = 13
				btn.TextTruncate = Enum.TextTruncate.AtEnd
				btn.BorderSizePixel = 0
				btn.ZIndex = 7
				btn.Parent = scroll
				makeCorner(btn, 8)
				makeStroke(btn, item.fav and famCol or common.color.strokeDim, 1, item.fav and 0.25 or 0.45)
				btn.MouseButton1Click:Connect(function()
					modalHost:closeTop(true)
					onPickOp(item.opType)
				end)
			end
		end
	end

	searchBox:GetPropertyChangedSignal('Text'):Connect(function()
		renderList(searchBox.Text)
	end)
	renderList('')
	task.defer(function()
		if searchBox and searchBox.Parent then searchBox:CaptureFocus() end
	end)
end

local function getDefByKind(catalog, kind)
	for _, d in ipairs(catalog) do
		if d.kind == kind then return d end
	end
	return nil
end

local function drawWireSegments(parent, x1, y1, x2, y2, col, zIdx)
	local segs = 16
	local dx = math.max(48, math.abs(x2 - x1) * 0.55)
	local cx1, cy1 = x1 + dx, y1
	local cx2, cy2 = x2 - dx, y2
	local px, py = x1, y1
	for i = 1, segs do
		local t = i / segs
		local mt = 1 - t
		local nx = (mt * mt * mt) * x1 + 3 * (mt * mt) * t * cx1 + 3 * mt * (t * t) * cx2 + (t * t * t) * x2
		local ny = (mt * mt * mt) * y1 + 3 * (mt * mt) * t * cy1 + 3 * mt * (t * t) * cy2 + (t * t * t) * y2
		local sdx, sdy = nx - px, ny - py
		local len = math.sqrt(sdx * sdx + sdy * sdy)
		local seg = Instance.new('Frame')
		seg.AnchorPoint = Vector2.new(0.5, 0.5)
		seg.Position = UDim2.fromOffset((px + nx) * 0.5, (py + ny) * 0.5)
		seg.Size = UDim2.fromOffset(math.max(1.5, len + 1.5), 2.5)
		seg.Rotation = math.deg(math.atan2(sdy, sdx))
		seg.BackgroundColor3 = col
		seg.BorderSizePixel = 0
		seg.ZIndex = zIdx or 8
		seg.Parent = parent
		px, py = nx, ny
	end
end

function nodeGraph.openEditor(modalHost, opts)
	opts = opts or {}
	local mode = opts.mode or 'audioFilter'
	local catalog = (mode == 'gifVisual') and nodeGraph.GIF_NODES or ((mode == 'macro') and nodeGraph.MACRO_NODES or nodeGraph.AUDIO_NODES)
	local existing = opts.existing
	local onSave = opts.onSave
	local onLivePreview = opts.onLivePreview

	local draft
	if type(existing) == 'table' and type(existing.nodes) == 'table' then
		draft = common.deepCopy(existing)
		draft.mode = mode
		draft.links = draft.links or {}
	else
		if mode == 'audioFilter' then
			draft = {
				mode = 'audioFilter',
				name = opts.defaultName or 'FX Patch',
				nodes = {
					{id = 'in',  kind = 'MainInput',  fixed = true, x = 0.08, y = 0.45, params = {}},
					{id = 'out', kind = 'MainOutput', fixed = true, x = 0.92, y = 0.45, params = {}},
				},
				links = {{from = 'in', to = 'out'}},
			}
		elseif mode == 'macro' then
			draft = {
				mode = 'macro',
				name = opts.defaultName or 'New Macro',
				nodes = {
					{id = 'in', kind = 'MainInput',   fixed = true, x = 0.08, y = 0.45, params = {}},
					{id = 'n1', kind = 'SelectGroup', x = 0.34, y = 0.45, params = {group = '__all__'}},
					{id = 'n2', kind = 'SetAttr',     x = 0.64, y = 0.45, params = {attr = 'dim', value = 100}},
				},
				links = {{from = 'in', to = 'n1'}, {from = 'n1', to = 'n2'}},
			}
		else
			draft = {
				mode = 'gifVisual',
				engine = 'td',
				resolution = 160,
				sliceMode = 'stageUnfold',
				name = opts.defaultName or 'Visual Patch',
				nodes = {
					{id = 'n1', kind = 'TD_TOP', opType = 'noise',  x = 0.18, y = 0.45, params = {type = 'fbm', period = 3.2, harmonics = 3, monochrome = false}},
					{id = 'n2', kind = 'TD_TOP', opType = 'mirror', x = 0.50, y = 0.45, params = {axis = 'kaleidoscope'}},
					{id = 'n3', kind = 'DisplayGroup',              x = 0.82, y = 0.45, params = {group = '__all__', sliceMode = 'stageUnfold', filterMode = 'smooth'}},
				},
				links = {{from = 'n1', to = 'n2', port = 1}, {from = 'n2', to = 'n3', port = 1}},
			}
		end
	end

	local CANVAS_W = 1040
	local CANVAS_H = 420
	local nextNodeNum = #(draft.nodes or {}) + 20
	local wiringFromId = nil
	local draggingNodeId = nil
	local panningCanvas = false
	local panX, panY = 0, 0
	local panStartMouseX, panStartMouseY = 0, 0
	local panStartX, panStartY = 0, 0
	local stopDrag = nil
	local dragEndConn = nil
	local previewRunner = nil
	local previewEnabled = (mode == 'gifVisual')
	local previewImg = nil

	local modalTitle = (mode == 'gifVisual') and 'node graph'
		or ((mode == 'macro') and 'macro node patchbay (wire groups -> attrs, colors, fx & waits)'
		or 'audio filter node patchbay (12 dsp nodes)')
	local modal = modalHost:openCustom({
		title = modalTitle,
		subtitle = 'drag node header to move  |  hold middle-mouse (scroll wheel) to pan canvas  |  click OUT -> IN to wire  |  right-click node to remove',
		width = 1092,
		height = 660,
		actions = {
			{kind = 'close'},
			{
				kind = 'accept',
				tooltip = 'save node patch',
				onClick = function()
					local savedName = draft.name or 'Node Patch'
					local savedCopy = common.deepCopy(draft)
					if onSave then
						local ok, err = pcall(onSave, savedName, savedCopy)
						if not ok then warn('[blur] [NodeGraph] save error:', err) end
					end
					modalHost:closeTop()
				end,
			},
		},
	})
	modal.hasViewport = true
	local body = modal.body

	local topStrip = Instance.new('Frame')
	topStrip.Size = UDim2.new(1, 0, 0, 36)
	topStrip.BackgroundTransparency = 1
	topStrip.ZIndex = 6
	topStrip.Parent = body

	local nameBtn = Instance.new('TextButton')
	nameBtn.Size = UDim2.fromOffset((mode == 'gifVisual') and 214 or 260, 34)
	nameBtn.BackgroundColor3 = common.color.tile
	nameBtn.AutoButtonColor = false
	nameBtn.FontFace = common.font.semiBold
	nameBtn.Text = 'Patch: ' .. tostring(draft.name or 'Untitled')
	nameBtn.TextColor3 = common.color.white
	nameBtn.TextSize = 14
	nameBtn.TextTruncate = Enum.TextTruncate.AtEnd
	nameBtn.ZIndex = 7
	nameBtn.Parent = topStrip
	makeCorner(nameBtn, 9)
	makeStroke(nameBtn, common.color.stroke, 1.2, 0.25)

	local tdPresetsBtn, tdResBtn = nil, nil
	if mode == 'gifVisual' then
		tdPresetsBtn = Instance.new('TextButton')
		tdPresetsBtn.Position = UDim2.fromOffset(224, 0)
		tdPresetsBtn.Size = UDim2.fromOffset(122, 34)
		tdPresetsBtn.BackgroundColor3 = common.color.tile
		tdPresetsBtn.AutoButtonColor = false
		tdPresetsBtn.FontFace = common.font.semiBold
		tdPresetsBtn.Text = 'Presets (6)'
		tdPresetsBtn.TextColor3 = common.color.white
		tdPresetsBtn.TextSize = 13
		tdPresetsBtn.ZIndex = 7
		tdPresetsBtn.Parent = topStrip
		makeCorner(tdPresetsBtn, 9)
		makeStroke(tdPresetsBtn, common.color.stroke, 1.2, 0.25)

		tdResBtn = Instance.new('TextButton')
		tdResBtn.Position = UDim2.fromOffset(354, 0)
		tdResBtn.Size = UDim2.fromOffset(96, 34)
		tdResBtn.BackgroundColor3 = common.color.tile
		tdResBtn.AutoButtonColor = false
		tdResBtn.FontFace = common.font.mono
		tdResBtn.Text = 'Res: ' .. tostring(draft.resolution or 96)
		tdResBtn.TextColor3 = common.color.textSoft
		tdResBtn.TextSize = 12
		tdResBtn.ZIndex = 7
		tdResBtn.Parent = topStrip
		makeCorner(tdResBtn, 9)
		makeStroke(tdResBtn, common.color.stroke, 1.2, 0.3)
	end

	local statusLbl = Instance.new('TextLabel')
	statusLbl.Position = UDim2.fromOffset((mode == 'gifVisual') and 462 or 274, 0)
	statusLbl.Size = UDim2.fromOffset((mode == 'gifVisual') and 440 or 560, 34)
	statusLbl.BackgroundTransparency = 1
	statusLbl.FontFace = common.font.mono
	statusLbl.Text = (mode == 'gifVisual') and 'Spawn any TOP/CHOP/SOP/POP/DAT/MAT/COMP below or load a Preset' or 'Click any node button below to spawn it on canvas'
	statusLbl.TextColor3 = common.color.textDim
	statusLbl.TextSize = 12
	statusLbl.TextXAlignment = Enum.TextXAlignment.Left
	statusLbl.TextTruncate = Enum.TextTruncate.AtEnd
	statusLbl.ZIndex = 7
	statusLbl.Parent = topStrip

	local clearLinksBtn = Instance.new('TextButton')
	clearLinksBtn.AnchorPoint = Vector2.new(1, 0)
	clearLinksBtn.Position = UDim2.new(1, 0, 0, 0)
	clearLinksBtn.Size = UDim2.fromOffset(128, 34)
	clearLinksBtn.BackgroundColor3 = common.color.tile
	clearLinksBtn.AutoButtonColor = false
	clearLinksBtn.FontFace = common.font.semiBold
	clearLinksBtn.Text = 'Clear Wires'
	clearLinksBtn.TextColor3 = common.color.red
	clearLinksBtn.TextSize = 13
	clearLinksBtn.ZIndex = 7
	clearLinksBtn.Parent = topStrip
	makeCorner(clearLinksBtn, 9)
	makeStroke(clearLinksBtn, common.color.stroke, 1.2, 0.3)

	local canvas = Instance.new('Frame')
	canvas.Name = 'NodeCanvas'
	canvas.Position = UDim2.fromOffset(0, 44)
	canvas.Size = UDim2.fromOffset(CANVAS_W, CANVAS_H)
	canvas.BackgroundColor3 = Color3.fromRGB(11, 13, 18)
	canvas.BorderSizePixel = 0
	canvas.ClipsDescendants = true
	canvas.ZIndex = 6
	canvas.Parent = body
	makeCorner(canvas, 14)
	makeStroke(canvas, common.color.stroke, 1.5, 0.2)

	for gx = 1, 15 do
		local vl = Instance.new('Frame')
		vl.Position = UDim2.fromOffset(math.round((gx / 16) * CANVAS_W), 0)
		vl.Size = UDim2.fromOffset(1, CANVAS_H)
		vl.BackgroundColor3 = Color3.fromRGB(30, 35, 46)
		vl.BackgroundTransparency = 0.55
		vl.BorderSizePixel = 0
		vl.ZIndex = 7
		vl.Parent = canvas
	end
	for gy = 1, 7 do
		local hl = Instance.new('Frame')
		hl.Position = UDim2.fromOffset(0, math.round((gy / 8) * CANVAS_H))
		hl.Size = UDim2.fromOffset(CANVAS_W, 1)
		hl.BackgroundColor3 = Color3.fromRGB(30, 35, 46)
		hl.BackgroundTransparency = 0.55
		hl.BorderSizePixel = 0
		hl.ZIndex = 7
		hl.Parent = canvas
	end

	local panLayer = Instance.new('Frame')
	panLayer.Name = 'PanLayer'
	panLayer.Position = UDim2.fromOffset(0, 0)
	panLayer.Size = UDim2.fromOffset(CANVAS_W, CANVAS_H)
	panLayer.BackgroundTransparency = 1
	panLayer.ZIndex = 7
	panLayer.Parent = canvas

	local wiresLayer = Instance.new('Folder')
	wiresLayer.Name = 'Wires'
	wiresLayer.Parent = panLayer

	local nodesLayer = Instance.new('Folder')
	nodesLayer.Name = 'Nodes'
	nodesLayer.Parent = panLayer

	local function restartLivePreview()
		if mode ~= 'gifVisual' or not previewEnabled or not previewImg or not previewImg.Parent then
			if previewRunner then pcall(previewRunner.stop); previewRunner = nil end
			return
		end
		if previewRunner and previewRunner.reloadGraph then
			previewRunner.reloadGraph(draft)
		elseif shared and shared.tdRuntime and shared.tdRuntime.createPreviewRunner then
			previewRunner = shared.tdRuntime.createPreviewRunner(draft, previewImg)
		end
	end

	local function livePreviewSetParam(nodeId, key, val)
		if previewRunner and previewRunner.setParam then
			previewRunner.setParam(nodeId, key, val)
		end
	end

	if mode == 'gifVisual' then
		local prevBox = Instance.new('Frame')
		prevBox.Name = 'TDLivePreviewBox'
		prevBox.AnchorPoint = Vector2.new(1, 1)
		prevBox.Position = UDim2.new(1, -10, 1, -10)
		prevBox.Size = UDim2.fromOffset(114, 134)
		prevBox.BackgroundColor3 = common.color.bar
		prevBox.BorderSizePixel = 0
		prevBox.ZIndex = 20
		prevBox.Parent = canvas
		makeCorner(prevBox, 10)
		makeStroke(prevBox, common.color.stroke, 1.2, 0.2)

		local prevHdr = Instance.new('TextButton')
		prevHdr.Size = UDim2.new(1, 0, 0, 20)
		prevHdr.BackgroundTransparency = 1
		prevHdr.AutoButtonColor = false
		prevHdr.FontFace = common.font.mono
		prevHdr.Text = 'PREVIEW: ON'
		prevHdr.TextColor3 = common.color.textSoft
		prevHdr.TextSize = 10
		prevHdr.ZIndex = 21
		prevHdr.Parent = prevBox

		previewImg = Instance.new('ImageLabel')
		previewImg.Position = UDim2.fromOffset(7, 22)
		previewImg.Size = UDim2.fromOffset(100, 104)
		previewImg.BackgroundColor3 = common.color.black
		previewImg.BorderSizePixel = 0
		previewImg.ScaleType = Enum.ScaleType.Stretch
		previewImg.ZIndex = 21
		previewImg.Parent = prevBox
		makeCorner(previewImg, 6)

		prevHdr.MouseButton1Click:Connect(function()
			previewEnabled = not previewEnabled
			prevHdr.Text = previewEnabled and 'PREVIEW: ON' or 'PREVIEW: OFF'
			if previewEnabled then
				restartLivePreview()
			else
				if previewRunner then pcall(previewRunner.stop); previewRunner = nil end
			end
		end)
	end

	canvas.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.MouseButton3 then
			panningCanvas = true
			panStartMouseX, panStartMouseY = inp.Position.X, inp.Position.Y
			panStartX, panStartY = panX, panY
			if stopDrag then stopDrag() end
			stopDrag = common.startDragTracking(canvas, function(sx, sy)
				if not panningCanvas then return end
				local scaleX = CANVAS_W / math.max(1, canvas.AbsoluteSize.X)
				local scaleY = CANVAS_H / math.max(1, canvas.AbsoluteSize.Y)
				panX = math.clamp(panStartX + (sx - panStartMouseX) * scaleX, -900, 900)
				panY = math.clamp(panStartY + (sy - panStartMouseY) * scaleY, -500, 500)
				panLayer.Position = UDim2.fromOffset(math.round(panX), math.round(panY))
			end)
		end
	end)

	local paletteBar = Instance.new('Frame')
	paletteBar.Position = UDim2.fromOffset(0, 472)
	paletteBar.Size = UDim2.fromOffset(CANVAS_W, 76)
	paletteBar.BackgroundTransparency = 1
	paletteBar.ZIndex = 6
	paletteBar.Parent = body

	local nodeCards = {}

	local function getNodeById(id)
		for _, n in ipairs(draft.nodes) do
			if n.id == id then return n end
		end
		return nil
	end

	local function redrawWires(skipAudioPreview)
		wiresLayer:ClearAllChildren()
		for _, lk in ipairs(draft.links) do
			local cA = nodeCards[lk.from]
			local cB = nodeCards[lk.to]
			if cA and cB then
				local x1, y1 = cA.getOutXY()
				local x2, y2 = cB.getInXY()
				local srcNd = getNodeById(lk.from)
				local wireCol = (lk.bindParam or (srcNd and srcNd.kind == 'TD_CHOP'))
					and Color3.new(0.45, 0.70, 0.36)
					or Color3.fromRGB(145, 165, 190)
				drawWireSegments(wiresLayer, x1, y1, x2, y2, wireCol, 8)
			end
		end

		if not skipAudioPreview then
			if onLivePreview then pcall(onLivePreview, draft) end
			if mode == 'gifVisual' then restartLivePreview() end
		end
	end

	local rebuildAllNodes

	local function createNodeCard(nd)
		local isIO = (nd.kind == 'MainInput' or nd.kind == 'MainOutput')
		local isTDOp = (type(nd.kind) == 'string' and nd.kind:sub(1, 3) == 'TD_')
		local tdFam = isTDOp and nd.kind:sub(4) or nil
		local def = getDefByKind(catalog, nd.kind)
		local accentCol = isIO and Color3.fromRGB(220, 228, 240)
			or (tdFam and nodeGraph.TD_FAMILY_COLORS[tdFam])
			or (def and def.color or common.color.white)
		local cardW = isIO and 112 or 196

		local tdParamKeys = {}
		if isTDOp then
			nd.params = nd.params or {}
			for pk, pv in pairs(nd.params) do
				if type(pv) == 'number' or type(pv) == 'boolean' or type(pv) == 'string' then
					table.insert(tdParamKeys, pk)
				end
			end
			table.sort(tdParamKeys)
			while #tdParamKeys > 6 do table.remove(tdParamKeys) end
		end

		local paramCount = isTDOp and (#tdParamKeys + 1) or (def and #def.params or 0)
		local cardH = isIO and 56 or (44 + paramCount * 26)

		local card = Instance.new('Frame')
		card.Name = 'Node_' .. nd.id
		card.AnchorPoint = Vector2.new(0.5, 0.5)
		card.Position = UDim2.fromOffset(nd.x * CANVAS_W, nd.y * CANVAS_H)
		card.Size = UDim2.fromOffset(cardW, cardH)
		card.BackgroundColor3 = common.color.tile
		card.BorderSizePixel = 0
		card.ZIndex = 11
		card.Parent = nodesLayer
		makeCorner(card, 11)
		makeStroke(card, accentCol, 1.5, 0.25)

		local hdr = Instance.new('TextButton')
		hdr.Size = UDim2.new(1, 0, 0, 28)
		hdr.BackgroundColor3 = common.color.bar
		hdr.AutoButtonColor = false
		hdr.Text = ''
		hdr.ZIndex = 12
		hdr.Parent = card
		makeCorner(hdr, 11)

		local titleLbl = Instance.new('TextLabel')
		titleLbl.Position = UDim2.fromOffset(10, 0)
		titleLbl.Size = UDim2.new(1, isTDOp and -48 or -20, 1, 0)
		titleLbl.BackgroundTransparency = 1
		titleLbl.FontFace = common.font.bold
		titleLbl.Text = isIO and (nd.kind == 'MainInput' and (mode == 'macro' and 'Macro Trigger' or 'Main Input') or 'Main Output')
			or (isTDOp and (`[{tdFam}] {tostring(nd.opType or 'null')}`) or (def and def.label or nd.kind))
		titleLbl.TextColor3 = accentCol
		titleLbl.TextSize = 12
		titleLbl.TextXAlignment = Enum.TextXAlignment.Left
		titleLbl.TextTruncate = Enum.TextTruncate.AtEnd
		titleLbl.ZIndex = 13
		titleLbl.Parent = hdr

		if isTDOp then
			local swapBtn = Instance.new('TextButton')
			swapBtn.AnchorPoint = Vector2.new(1, 0.5)
			swapBtn.Position = UDim2.new(1, -6, 0.5, 0)
			swapBtn.Size = UDim2.fromOffset(34, 18)
			swapBtn.BackgroundColor3 = common.color.tile
			swapBtn.AutoButtonColor = false
			swapBtn.FontFace = common.font.mono
			swapBtn.Text = 'Op'
			swapBtn.TextColor3 = common.color.textSoft
			swapBtn.TextSize = 10
			swapBtn.ZIndex = 14
			swapBtn.Parent = hdr
			makeCorner(swapBtn, 5)
			swapBtn.MouseButton1Click:Connect(function()
				openTDOpBrowser(modalHost, tdFam, function(pickedOp)
					nd.opType = pickedOp
					local defs = TD_DEFAULT_PARAMS[tdFam] and TD_DEFAULT_PARAMS[tdFam][pickedOp]
					nd.params = defs and common.deepCopy(defs) or {}
					draft.engine = 'td'
					statusLbl.Text = `Switched node to [{tdFam}] {pickedOp}`
					rebuildAllNodes()
				end)
			end)
		end

		hdr.InputBegan:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
				draggingNodeId = nd.id
				if stopDrag then stopDrag() end
				stopDrag = common.startDragTracking(canvas, function(sx, sy)
					if draggingNodeId ~= nd.id then return end
					local scaleX = CANVAS_W / math.max(1, canvas.AbsoluteSize.X)
					local scaleY = CANVAS_H / math.max(1, canvas.AbsoluteSize.Y)
					local localX = (sx - canvas.AbsolutePosition.X) * scaleX - panX
					local localY = (sy - canvas.AbsolutePosition.Y) * scaleY - panY
					local nx = math.clamp(localX / CANVAS_W, -0.85, 1.85)
					local ny = math.clamp(localY / CANVAS_H, -0.85, 1.85)
					nd.x, nd.y = nx, ny
					card.Position = UDim2.fromOffset(nx * CANVAS_W, ny * CANVAS_H)
					redrawWires(true)
				end)
			end
		end)

		if not nd.fixed then
			hdr.MouseButton2Click:Connect(function()
				for i = #draft.nodes, 1, -1 do
					if draft.nodes[i].id == nd.id then table.remove(draft.nodes, i) end
				end
				for i = #draft.links, 1, -1 do
					if draft.links[i].from == nd.id or draft.links[i].to == nd.id then
						table.remove(draft.links, i)
					end
				end
				rebuildAllNodes()
			end)
		end

		if nd.kind ~= 'MainInput' then
			local inDot = Instance.new('TextButton')
			inDot.AnchorPoint = Vector2.new(0.5, 0.5)
			inDot.Position = UDim2.new(0, 0, 0.5, 0)
			inDot.Size = UDim2.fromOffset(16, 16)
			inDot.BackgroundColor3 = Color3.fromRGB(85, 195, 255)
			inDot.Text = ''
			inDot.AutoButtonColor = false
			inDot.ZIndex = 15
			inDot.Parent = card
			makeCorner(inDot, 999)
			makeStroke(inDot, common.color.black, 2, 0)

			inDot.MouseButton1Click:Connect(function()
				if wiringFromId and wiringFromId ~= nd.id then

					local exists = false
					for _, lk in ipairs(draft.links) do
						if lk.from == wiringFromId and lk.to == nd.id then exists = true; break end
					end
					if not exists then
						table.insert(draft.links, {from = wiringFromId, to = nd.id})
					end
					wiringFromId = nil
					statusLbl.Text = 'Wired! Click OUT -> IN to add another connection'
					redrawWires()
				else

					for i = #draft.links, 1, -1 do
						if draft.links[i].to == nd.id then table.remove(draft.links, i) end
					end
					statusLbl.Text = 'Disconnected incoming wires'
					redrawWires()
				end
			end)
		end

		if nd.kind ~= 'MainOutput' then
			local outDot = Instance.new('TextButton')
			outDot.AnchorPoint = Vector2.new(0.5, 0.5)
			outDot.Position = UDim2.new(1, 0, 0.5, 0)
			outDot.Size = UDim2.fromOffset(16, 16)
			outDot.BackgroundColor3 = Color3.fromRGB(110, 235, 145)
			outDot.Text = ''
			outDot.AutoButtonColor = false
			outDot.ZIndex = 15
			outDot.Parent = card
			makeCorner(outDot, 999)
			makeStroke(outDot, common.color.black, 2, 0)

			outDot.MouseButton1Click:Connect(function()
				wiringFromId = nd.id
				statusLbl.Text = `Wiring from [{nd.kind}] -> click any blue IN dot to connect`
			end)
		end

		if isTDOp then
			nd.params = nd.params or {}
			for pi, pk in ipairs(tdParamKeys) do
				local rowY = 34 + (pi - 1) * 26
				local pBtn = Instance.new('TextButton')
				pBtn.Position = UDim2.fromOffset(10, rowY)
				pBtn.Size = UDim2.new(1, -20, 0, 22)
				pBtn.BackgroundColor3 = common.color.black
				pBtn.AutoButtonColor = false
				pBtn.Text = ''
				pBtn.ZIndex = 13
				pBtn.Parent = card
				makeCorner(pBtn, 6)

				local pl = Instance.new('TextLabel')
				pl.Position = UDim2.fromOffset(7, 0); pl.Size = UDim2.new(0.48, -7, 1, 0)
				pl.BackgroundTransparency = 1; pl.FontFace = common.font.medium
				pl.Text = pk; pl.TextColor3 = common.color.textDim; pl.TextSize = 10
				pl.TextXAlignment = Enum.TextXAlignment.Left; pl.TextTruncate = Enum.TextTruncate.AtEnd
				pl.ZIndex = 14; pl.Parent = pBtn

				local vl = Instance.new('TextLabel')
				vl.Position = UDim2.new(0.48, 0, 0, 0); vl.Size = UDim2.new(0.52, -7, 1, 0)
				vl.BackgroundTransparency = 1; vl.FontFace = common.font.mono
				vl.TextColor3 = common.color.white; vl.TextSize = 10
				vl.TextXAlignment = Enum.TextXAlignment.Right; vl.TextTruncate = Enum.TextTruncate.AtEnd
				vl.ZIndex = 14; vl.Parent = pBtn

				local curV = nd.params[pk]
				if type(curV) == 'number' then
					local lo, hi = inferParamRange(pk, curV)
					local fillBar = Instance.new('Frame')
					fillBar.Size = UDim2.fromScale(math.clamp((curV - lo) / math.max(0.001, hi - lo), 0, 1), 1)
					fillBar.BackgroundColor3 = accentCol
					fillBar.BackgroundTransparency = 0.68
					fillBar.BorderSizePixel = 0
					fillBar.ZIndex = 13
					fillBar.Parent = pBtn
					makeCorner(fillBar, 6)

					local function syncNum()
						local v = tonumber(nd.params[pk]) or 0
						vl.Text = (math.abs(v) >= 50) and tostring(math.round(v)) or string.format('%.2f', v)
						fillBar.Size = UDim2.fromScale(math.clamp((v - lo) / math.max(0.001, hi - lo), 0, 1), 1)
					end
					syncNum()

					pBtn.InputBegan:Connect(function(inp)
						if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
							local function applyX(sx)
								local a = math.clamp((sx - pBtn.AbsolutePosition.X) / math.max(1, pBtn.AbsoluteSize.X), 0, 1)
								local nv = lo + (hi - lo) * a
								if hi >= 30 then nv = math.round(nv) end
								nd.params[pk] = nv
								syncNum()
								livePreviewSetParam(nd.id, pk, nv)
							end
							applyX(inp.Position.X)
							if stopDrag then stopDrag() end
							stopDrag = common.startDragTracking(pBtn, applyX)
						end
					end)
				elseif type(curV) == 'boolean' then
					vl.Text = curV and 'true' or 'false'
					pBtn.MouseButton1Click:Connect(function()
						nd.params[pk] = not nd.params[pk]
						vl.Text = nd.params[pk] and 'true' or 'false'
						livePreviewSetParam(nd.id, pk, nd.params[pk])
					end)
				else
					vl.Text = tostring(curV or '')
					local cyc = TD_ENUM_CYCLES[pk]
					pBtn.MouseButton1Click:Connect(function()
						if cyc then
							local i = (table.find(cyc, nd.params[pk]) or 0) % #cyc + 1
							nd.params[pk] = cyc[i]
							vl.Text = tostring(nd.params[pk])
							livePreviewSetParam(nd.id, pk, nd.params[pk])
						else
							modalHost:openTextInput({
								title = `{nd.opType} - {pk}`,
								initial = tostring(nd.params[pk] or ''),
								onAccept = function(txt)
									local asNum = tonumber(txt)
									nd.params[pk] = (asNum ~= nil) and asNum or txt
									vl.Text = tostring(nd.params[pk])
									livePreviewSetParam(nd.id, pk, nd.params[pk])
								end,
							})
						end
					end)
				end
			end

			local addParY = 34 + #tdParamKeys * 26
			local addParBtn = Instance.new('TextButton')
			addParBtn.Position = UDim2.fromOffset(10, addParY)
			addParBtn.Size = UDim2.new(1, -20, 0, 20)
			addParBtn.BackgroundColor3 = common.color.bar
			addParBtn.AutoButtonColor = false
			addParBtn.FontFace = common.font.mono
			addParBtn.Text = '+ Param'
			addParBtn.TextColor3 = common.color.textDim
			addParBtn.TextSize = 10
			addParBtn.ZIndex = 13
			addParBtn.Parent = card
			makeCorner(addParBtn, 5)
			addParBtn.MouseButton1Click:Connect(function()
				modalHost:openTextInput({
					title = `add param to [{tdFam}] {nd.opType}`,
					subtitle = 'format: key=value (example: brightness=1.4 or axis=x)',
					initial = 'brightness=1.2',
					onAccept = function(raw)
						local k, v = tostring(raw or ''):match('^%s*([%w_]+)%s*=%s*(.-)%s*$')
						if k and #k > 0 then
							if v == 'true' then nd.params[k] = true
							elseif v == 'false' then nd.params[k] = false
							elseif tonumber(v) then nd.params[k] = tonumber(v)
							else nd.params[k] = v end
							rebuildAllNodes()
						end
					end,
				})
			end)
		elseif def and def.params then
			nd.params = nd.params or {}
			for pi, pDef in ipairs(def.params) do
				if nd.params[pDef.k] == nil then nd.params[pDef.k] = pDef.def end
				local rowY = 34 + (pi - 1) * 26
				local pBtn = Instance.new('TextButton')
				pBtn.Position = UDim2.fromOffset(10, rowY)
				pBtn.Size = UDim2.new(1, -20, 0, 24)
				pBtn.BackgroundColor3 = common.color.black
				pBtn.AutoButtonColor = false
				pBtn.Text = ''
				pBtn.ZIndex = 13
				pBtn.Parent = card
				makeCorner(pBtn, 6)

				local pl = Instance.new('TextLabel')
				pl.Position = UDim2.fromOffset(8, 0); pl.Size = UDim2.new(0.45, -8, 1, 0)
				pl.BackgroundTransparency = 1; pl.FontFace = common.font.medium
				pl.Text = pDef.label; pl.TextColor3 = common.color.textDim; pl.TextSize = 11
				pl.TextXAlignment = Enum.TextXAlignment.Left; pl.ZIndex = 14; pl.Parent = pBtn

				local vl = Instance.new('TextLabel')
				vl.Position = UDim2.new(0.45, 0, 0, 0); vl.Size = UDim2.new(0.55, -8, 1, 0)
				vl.BackgroundTransparency = 1; vl.FontFace = common.font.mono
				vl.TextColor3 = common.color.white; vl.TextSize = 11
				vl.TextXAlignment = Enum.TextXAlignment.Right; vl.TextTruncate = Enum.TextTruncate.AtEnd
				vl.ZIndex = 14; vl.Parent = pBtn

				local fillBar = nil
				if not pDef.isCycle and not pDef.isText and not pDef.isPicker then
					fillBar = Instance.new('Frame')
					fillBar.Size = UDim2.fromScale(0.5, 1)
					fillBar.BackgroundColor3 = accentCol
					fillBar.BackgroundTransparency = 0.72
					fillBar.BorderSizePixel = 0
					fillBar.ZIndex = 13
					fillBar.Parent = pBtn
					makeCorner(fillBar, 6)
				end

				local function syncValLbl()
					local v = nd.params[pDef.k]
					if type(v) == 'number' then
						vl.Text = (math.abs(v) >= 100) and tostring(math.round(v)) or string.format('%.2f', v)
						if fillBar and pDef.min ~= nil and pDef.max ~= nil then
							local a = math.clamp((v - pDef.min) / math.max(0.001, pDef.max - pDef.min), 0, 1)
							fillBar.Size = UDim2.fromScale(a, 1)
						end
					else
						local txt = tostring(v or '')
						if txt == '__all__' then txt = 'All' elseif txt == '__selected__' then txt = 'Selected' end
						vl.Text = (#txt > 0) and txt or '(pick)'
					end
				end
				syncValLbl()

				if pDef.isCycle or pDef.isText or pDef.isPicker then
					pBtn.MouseButton1Click:Connect(function()
						if pDef.isPicker then
							openSmartPicker(modalHost, pDef.isPicker, `{def.label} - {pDef.label}`, nd.params[pDef.k], function(picked)
								nd.params[pDef.k] = picked
								syncValLbl()
								if onLivePreview then pcall(onLivePreview, draft) end
							end)
						elseif pDef.isCycle then
							local cur = nd.params[pDef.k]
							local idx = (table.find(pDef.isCycle, cur) or 1) % #pDef.isCycle + 1
							nd.params[pDef.k] = pDef.isCycle[idx]
							syncValLbl()
							if onLivePreview then pcall(onLivePreview, draft) end
						else
							modalHost:openTextInput({
								title = `{def.label} - {pDef.label}`,
								initial = tostring(nd.params[pDef.k] or ''),
								onAccept = function(txt)
									nd.params[pDef.k] = txt
									syncValLbl()
									if onLivePreview then pcall(onLivePreview, draft) end
								end,
							})
						end
					end)
				else

					pBtn.InputBegan:Connect(function(inp)
						if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
							local function applyX(sx)
								local a = math.clamp((sx - pBtn.AbsolutePosition.X) / math.max(1, pBtn.AbsoluteSize.X), 0, 1)
								local nv = pDef.min + (pDef.max - pDef.min) * a
								if pDef.max >= 50 then nv = math.round(nv) end
								nd.params[pDef.k] = nv
								syncValLbl()
								if onLivePreview then pcall(onLivePreview, draft) end
							end
							applyX(inp.Position.X)
							if stopDrag then stopDrag() end
							stopDrag = common.startDragTracking(pBtn, applyX)
						end
					end)
				end
			end
		end

		nodeCards[nd.id] = {
			frame = card,
			getInXY = function() return nd.x * CANVAS_W - cardW * 0.5, nd.y * CANVAS_H end,
			getOutXY = function() return nd.x * CANVAS_W + cardW * 0.5, nd.y * CANVAS_H end,
		}
	end

	rebuildAllNodes = function()
		nodesLayer:ClearAllChildren()
		table.clear(nodeCards)
		for _, nd in ipairs(draft.nodes) do
			createNodeCard(nd)
		end
		redrawWires()
	end

	local visibleCatalog = {}
	for _, def in ipairs(catalog) do
		if not def.hiddenFromPalette then
			table.insert(visibleCatalog, def)
		end
	end
	local cols = (mode == 'gifVisual') and 5 or ((mode == 'macro') and 4 or 6)
	local btnW = math.floor((CANVAS_W - (cols - 1) * 8) / cols)
	for i, def in ipairs(visibleCatalog) do
		local r = math.floor((i - 1) / cols)
		local c = (i - 1) % cols
		local nb = Instance.new('TextButton')
		nb.Position = UDim2.fromOffset(c * (btnW + 8), r * 38)
		nb.Size = UDim2.fromOffset(btnW, 34)
		nb.BackgroundColor3 = common.color.tile
		nb.AutoButtonColor = false
		nb.FontFace = common.font.semiBold
		nb.Text = '+ ' .. def.label
		nb.TextColor3 = def.tdFamily and common.color.white or def.color
		nb.TextSize = 12
		nb.ZIndex = 7
		nb.Parent = paletteBar
		makeCorner(nb, 8)
		makeStroke(nb, def.color, 1.3, 0.3)

		nb.MouseButton1Click:Connect(function()
			local function spawnNode(opTypeOverride, customParams)
				nextNodeNum += 1
				local newId = 'n' .. tostring(nextNodeNum) .. '_' .. tostring(math.random(10, 99))
				local pInit = customParams and common.deepCopy(customParams) or {}
				for _, pd in ipairs(def.params or {}) do
					if pInit[pd.k] == nil then pInit[pd.k] = pd.def end
				end
				local sx = 0.24 + ((#draft.nodes % 5) * 0.13)
				local sy = 0.26 + ((math.floor(#draft.nodes / 5) % 3) * 0.24)
				local newNd = {id = newId, kind = def.kind, opType = opTypeOverride, x = sx, y = sy, params = pInit}
				if def.quickTd then
				local fam = def.quickTd.kind:sub(4)
				local defs = TD_DEFAULT_PARAMS[fam] and TD_DEFAULT_PARAMS[fam][def.quickTd.opType]
				nextNodeNum += 1
				local newId = 'n' .. tostring(nextNodeNum) .. '_' .. tostring(math.random(10, 99))
				local sx = 0.24 + ((#draft.nodes % 5) * 0.13)
				local sy = 0.26 + ((math.floor(#draft.nodes / 5) % 3) * 0.24)
				draft.engine = 'td'
				table.insert(draft.nodes, {id = newId, kind = def.quickTd.kind, opType = def.quickTd.opType, x = sx, y = sy, params = defs and common.deepCopy(defs) or {}})
				statusLbl.Text = `Added [{fam}] {def.quickTd.opType} - drag and wire OUT -> IN`
				rebuildAllNodes()
			elseif def.tdFamily then draft.engine = 'td' end
				table.insert(draft.nodes, newNd)
				statusLbl.Text = opTypeOverride and (`Added [{def.tdFamily}] {opTypeOverride} - drag and wire OUT -> IN`) or (`Added [{def.label}] - drag and wire OUT -> IN`)
				rebuildAllNodes()
			end
			if def.tdFamily then
				openTDOpBrowser(modalHost, def.tdFamily, function(pickedOp)
					local defs = TD_DEFAULT_PARAMS[def.tdFamily] and TD_DEFAULT_PARAMS[def.tdFamily][pickedOp]
					spawnNode(pickedOp, defs)
				end)
			else
				spawnNode(nil, nil)
			end
		end)
	end

	if tdPresetsBtn then
		tdPresetsBtn.MouseButton1Click:Connect(function()
			local tdEng = shared and shared.tdRuntime and shared.tdRuntime.getEngine and shared.tdRuntime.getEngine()
			local pList = tdEng and tdEng.Presets and tdEng.Presets.LIST or {}
			local items = {}
			for _, pr in ipairs(pList) do
				table.insert(items, {
					label = pr.name,
					onClick = function()
						local g = pr.buildGraph()
						draft.engine = 'td'
						draft.name = g.name
						draft.resolution = g.resolution or 96
						draft.sliceMode = g.sliceMode or 'spatialSlice'
						draft.nodes = g.nodes
						draft.links = g.links
						nameBtn.Text = 'Patch: ' .. tostring(draft.name)
						if tdResBtn then tdResBtn.Text = 'Res: ' .. tostring(draft.resolution) end
						statusLbl.Text = `Loaded preset: {pr.name}`
						panX, panY = 0, 0
						panLayer.Position = UDim2.fromOffset(0, 0)
						rebuildAllNodes()
					end,
				})
			end
			if #items > 0 then
				modalHost:openMenu('load visual preset', nil, items)
			end
		end)
	end

	if tdResBtn then
		tdResBtn.MouseButton1Click:Connect(function()
			local cycle = {96, 160, 256, 384}
			local cur = tonumber(draft.resolution) or 160
			local idx = (table.find(cycle, cur) or 2) % #cycle + 1
			draft.resolution = cycle[idx]
			tdResBtn.Text = 'Res: ' .. tostring(draft.resolution)
			statusLbl.Text = `Render resolution set to {draft.resolution}px (Auto-Aspect matched to stage wall)`
		end)
	end

	nameBtn.MouseButton1Click:Connect(function()
		modalHost:openTextInput({
			title = 'node patch name',
			initial = draft.name or '',
			onAccept = function(t)
				draft.name = (#t > 0) and t or 'Node Patch'
				nameBtn.Text = 'Patch: ' .. draft.name
			end,
		})
	end)

	clearLinksBtn.MouseButton1Click:Connect(function()
		table.clear(draft.links)
		wiringFromId = nil
		statusLbl.Text = 'All wires cleared'
		redrawWires()
	end)

	dragEndConn = userInput.InputEnded:Connect(function(inp)
		if (draggingNodeId or panningCanvas or stopDrag) and (inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.MouseButton3 or inp.UserInputType == Enum.UserInputType.Touch) then
			draggingNodeId = nil
			panningCanvas = false
			if stopDrag then stopDrag(); stopDrag = nil end
		end
	end)

	modal.cleanup = function()
		draggingNodeId = nil
		if previewRunner then pcall(previewRunner.stop); previewRunner = nil end
		if stopDrag then stopDrag(); stopDrag = nil end
		if dragEndConn then dragEndConn:Disconnect(); dragEndConn = nil end
	end

	rebuildAllNodes()
end

return nodeGraph
