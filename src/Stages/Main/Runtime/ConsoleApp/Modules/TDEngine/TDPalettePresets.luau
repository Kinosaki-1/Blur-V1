--!native
--[[
  6 ready-to-run procedural visual patches (Feedback Tunnel, Liquid Kaleidoscope,
  RGB Delay Plasma, FFT Spectrum Wall, 3D Holo Torus, PointCloud Vortex) that work out
  of the box on any LED display wall
]]

local Presets = {}

Presets.LIST = {
	{
		id = 'audioFeedbackTunnel',
		name = 'Feedback Tunnel',
		desc = 'Audio-reactive kick ring -> Feedback Zoom/Spin -> LightTunnel -> Hue Shift -> Bloom',
		buildGraph = function()
			return {
				mode = 'gifVisual', engine = 'td', name = 'Feedback Tunnel', resolution = 256, sliceMode = 'stageUnfold', group = '__all__',
				nodes = {
					{id = 'n1', kind = 'TD_CHOP', opType = 'audioanalysis', x = 0.08, y = 0.18, params = {lowGain = 1.8, midGain = 2.2}},
					{id = 'n2', kind = 'TD_TOP',  opType = 'circle',        x = 0.08, y = 0.56, params = {rx = 0.24, ry = 0.24, borderWidth = 0.07, softness = 0.04, fillColor = {0.2, 0.9, 1, 1}}},
					{id = 'n3', kind = 'TD_TOP',  opType = 'feedback',      x = 0.27, y = 0.56, params = {targetOp = 'n6'}},
					{id = 'n4', kind = 'TD_TOP',  opType = 'transform',     x = 0.43, y = 0.56, params = {sx = 1.07, sy = 1.07, rotate = 3.5, extend = 'zero'}},
					{id = 'n5', kind = 'TD_TOP',  opType = 'level',         x = 0.58, y = 0.56, params = {brightness = 0.90, opacity = 0.92}},
					{id = 'n6', kind = 'TD_TOP',  opType = 'over',          x = 0.72, y = 0.44, params = {opacity = 1.0}},
					{id = 'n7', kind = 'TD_TOP',  opType = 'lighttunnel',   x = 0.85, y = 0.44, params = {radius = 0.62}},
					{id = 'n8', kind = 'DisplayGroup',                      x = 0.96, y = 0.44, params = {group = '__all__', sliceMode = 'stageUnfold', filterMode = 'smooth'}},
				},
				links = {
					{from = 'n2', to = 'n3', port = 1},
					{from = 'n3', to = 'n4', port = 1},
					{from = 'n4', to = 'n5', port = 1},
					{from = 'n5', to = 'n6', port = 1},
					{from = 'n2', to = 'n6', port = 2},
					{from = 'n6', to = 'n7', port = 1},
					{from = 'n7', to = 'n8', port = 1},
					{from = 'n1', to = 'n2', bindParam = 'rx', channel = 'kick', scale = 0.22, offset = 0.16},
					{from = 'n1', to = 'n4', bindParam = 'rotate', channel = 'mid', scale = 9.0, offset = 2.0},
				},
			}
		end,
	},
	{
		id = 'liquidNeonKaleidoscope',
		name = 'Liquid Kaleidoscope',
		desc = 'FBM Neon Noise + Cellular Displace + 6-Fold Kaleidoscope Mirror + ACES Tonemap',
		buildGraph = function()
			return {
				mode = 'gifVisual', engine = 'td', name = 'Liquid Kaleidoscope', resolution = 256, sliceMode = 'stageUnfold', group = '__all__',
				nodes = {
					{id = 'n1', kind = 'TD_TOP', opType = 'noise',    x = 0.12, y = 0.28, params = {type = 'fbm', period = 3.2, harmonics = 3, monochrome = false}},
					{id = 'n2', kind = 'TD_TOP', opType = 'noise',    x = 0.12, y = 0.66, params = {type = 'cellular', period = 4.0, monochrome = false}},
					{id = 'n3', kind = 'TD_TOP', opType = 'displace', x = 0.36, y = 0.46, params = {weightX = 0.24, weightY = 0.24, extend = 'mirror'}},
					{id = 'n4', kind = 'TD_TOP', opType = 'mirror',   x = 0.56, y = 0.46, params = {axis = 'kaleidoscope'}},
					{id = 'n5', kind = 'TD_TOP', opType = 'level',    x = 0.74, y = 0.46, params = {contrast = 1.45, brightness = 1.15, gamma = 0.9}},
					{id = 'n6', kind = 'DisplayGroup',                x = 0.92, y = 0.46, params = {group = '__all__', sliceMode = 'stageUnfold', filterMode = 'smooth'}},
				},
				links = {
					{from = 'n1', to = 'n3', port = 1},
					{from = 'n2', to = 'n3', port = 2},
					{from = 'n3', to = 'n4', port = 1},
					{from = 'n4', to = 'n5', port = 1},
					{from = 'n5', to = 'n6', port = 1},
				},
			}
		end,
	},
	{
		id = 'rgbDelayPlasma',
		name = 'RGB Delay Plasma',
		desc = 'Audio-pulsed Julia Fractal + Chromatic RGB Time Delay + Radial Zoom Blur',
		buildGraph = function()
			return {
				mode = 'gifVisual', engine = 'td', name = 'RGB Delay Plasma', resolution = 256, sliceMode = 'stageUnfold', group = '__all__',
				nodes = {
					{id = 'n1', kind = 'TD_CHOP', opType = 'lfo',       x = 0.10, y = 0.20, params = {type = 'sin', frequency = 0.25, amplitude = 0.18, offset = -0.72}},
					{id = 'n2', kind = 'TD_TOP',  opType = 'julia',     x = 0.28, y = 0.48, params = {scale = 1.15, iter = 18, cr = -0.72, ci = 0.27}},
					{id = 'n3', kind = 'TD_TOP',  opType = 'rgbadelay', x = 0.52, y = 0.48, params = {rDelay = 0, gDelay = 4, bDelay = 8}},
					{id = 'n4', kind = 'TD_TOP',  opType = 'bloom',     x = 0.74, y = 0.48, params = {threshold = 0.35, radius = 3, bloomIntensity = 0.9}},
					{id = 'n5', kind = 'DisplayGroup',                  x = 0.92, y = 0.48, params = {group = '__all__', sliceMode = 'stageUnfold', filterMode = 'smooth'}},
				},
				links = {
					{from = 'n1', to = 'n2', bindParam = 'cr', channel = 'chan1', scale = 1, offset = 0},
					{from = 'n2', to = 'n3', port = 1},
					{from = 'n3', to = 'n4', port = 1},
					{from = 'n4', to = 'n5', port = 1},
				},
			}
		end,
	},
	{
		id = 'audioSpectrumWall',
		name = 'FFT Spectrum Wall',
		desc = 'Live 0..24kHz Roblox AudioAnalyzer FFT -> CHOPtoTOP Spectrum Bars -> Mirror -> Bloom',
		buildGraph = function()
			return {
				mode = 'gifVisual', engine = 'td', name = 'FFT Spectrum Wall', resolution = 256, sliceMode = 'stageUnfold', group = '__all__',
				nodes = {
					{id = 'n1', kind = 'TD_CHOP', opType = 'audioanalyzer', x = 0.12, y = 0.46, params = {gain = 1.8, bins = 48}},
					{id = 'n2', kind = 'TD_TOP',  opType = 'chopto',        x = 0.36, y = 0.46, params = {gain = 1.5}},
					{id = 'n3', kind = 'TD_TOP',  opType = 'mirror',        x = 0.56, y = 0.46, params = {axis = 'x'}},
					{id = 'n4', kind = 'TD_TOP',  opType = 'bloom',         x = 0.75, y = 0.46, params = {threshold = 0.3, radius = 3, bloomIntensity = 1.0}},
					{id = 'n5', kind = 'DisplayGroup',                      x = 0.92, y = 0.46, params = {group = '__all__', sliceMode = 'stageUnfold', filterMode = 'crisp'}},
				},
				links = {
					{from = 'n1', to = 'n2', port = 1},
					{from = 'n2', to = 'n3', port = 1},
					{from = 'n3', to = 'n4', port = 1},
					{from = 'n4', to = 'n5', port = 1},
				},
			}
		end,
	},
	{
		id = 'superFormula3D',
		name = '3D Holo Torus',
		desc = '3D Sculpted Torus SOP -> Audio Twist -> Render TOP (Shaded Wireframe) -> Bloom -> Display Wall',
		buildGraph = function()
			return {
				mode = 'gifVisual', engine = 'td', name = '3D Holo Torus', resolution = 256, sliceMode = 'stageUnfold', group = '__all__',
				nodes = {
					{id = 'n1', kind = 'TD_CHOP', opType = 'audioanalysis', x = 0.08, y = 0.18, params = {lowGain = 1.8, midGain = 2.0}},
					{id = 'n2', kind = 'TD_SOP',  opType = 'torus',         x = 0.10, y = 0.56, params = {majorRadius = 3.8, minorRadius = 1.45, rows = 12, cols = 18}},
					{id = 'n3', kind = 'TD_SOP',  opType = 'twist',         x = 0.30, y = 0.56, params = {strength = 18}},
					{id = 'n4', kind = 'TD_TOP',  opType = 'render',        x = 0.52, y = 0.50, params = {camDist = 12.5, tz = 0, scale = 1.0, fov = 62, style = 'shadedWire', hue = 195}},
					{id = 'n5', kind = 'TD_TOP',  opType = 'bloom',         x = 0.72, y = 0.50, params = {threshold = 0.32, radius = 2, bloomIntensity = 0.85}},
					{id = 'n6', kind = 'DisplayGroup',                      x = 0.92, y = 0.50, params = {group = '__all__', sliceMode = 'stageUnfold', filterMode = 'smooth'}},
				},
				links = {
					{from = 'n2', to = 'n3', port = 1},
					{from = 'n3', to = 'n4', port = 1},
					{from = 'n4', to = 'n5', port = 1},
					{from = 'n5', to = 'n6', port = 1},
					{from = 'n1', to = 'n3', bindParam = 'strength', channel = 'kick', scale = 36, offset = 10},
					{from = 'n1', to = 'n4', bindParam = 'camDist',  channel = 'kick', scale = -4.5, offset = 13.5},
				},
			}
		end,
	},
	{
		id = 'pointCloudVortex',
		name = 'PointCloud Vortex',
		desc = '3D Glowing Neon Particle Vortex (POP -> Noise -> Radial Vortex -> Render TOP -> Bloom -> Display Wall)',
		buildGraph = function()
			return {
				mode = 'gifVisual', engine = 'td', name = 'PointCloud Vortex', resolution = 256, sliceMode = 'stageUnfold', group = '__all__',
				nodes = {
					{id = 'n1', kind = 'TD_POP', opType = 'sphere',      x = 0.08, y = 0.48, params = {count = 160, radius = 7.2}},
					{id = 'n2', kind = 'TD_POP', opType = 'noise',       x = 0.27, y = 0.48, params = {amp = 1.9, period = 6.0, speed = 0.75}},
					{id = 'n3', kind = 'TD_POP', opType = 'forceradial', x = 0.46, y = 0.48, params = {strength = 1.6, vortex = 9.0, radius = 22}},
					{id = 'n4', kind = 'TD_TOP', opType = 'render',      x = 0.65, y = 0.48, params = {camDist = 18, tz = 0, scale = 1.0, fov = 62, pointSize = 3.2}},
					{id = 'n5', kind = 'TD_TOP', opType = 'bloom',       x = 0.80, y = 0.48, params = {threshold = 0.25, radius = 2, bloomIntensity = 0.9}},
					{id = 'n6', kind = 'DisplayGroup',                   x = 0.94, y = 0.48, params = {group = '__all__', sliceMode = 'stageUnfold', filterMode = 'smooth'}},
				},
				links = {
					{from = 'n1', to = 'n2', port = 1},
					{from = 'n2', to = 'n3', port = 1},
					{from = 'n3', to = 'n4', port = 1},
					{from = 'n4', to = 'n5', port = 1},
					{from = 'n5', to = 'n6', port = 1},
				},
			}
		end,
	},
}

function Presets.getById(id)
	for _, p in ipairs(Presets.LIST) do if p.id == id then return p end end
	return Presets.LIST[1]
end

return Presets
