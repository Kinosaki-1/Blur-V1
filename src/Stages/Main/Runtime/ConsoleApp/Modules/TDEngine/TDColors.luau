--!native
--[[
  color math and operator family color grading helpers used by the visual node engine
]]

local TDColors = {}

TDColors.FamilyRGB = {
	TOP  = {0.410, 0.360, 0.575},
	CHOP = {0.385, 0.550, 0.275},
	SOP  = {0.290, 0.500, 0.700},
	POP  = {0.315, 0.305, 0.750},
	DAT  = {0.575, 0.360, 0.500},
	MAT  = {0.625, 0.580, 0.280},
	COMP = {0.190, 0.190, 0.190},
}

TDColors.FamilyHighlightRGB = {
	TOP  = {0.600, 0.520, 0.850},
	CHOP = {0.540, 0.780, 0.380},
	SOP  = {0.495, 0.765, 0.900},
	POP  = {0.560, 0.600, 1.000},
	DAT  = {0.820, 0.540, 0.720},
	MAT  = {0.850, 0.828, 0.380},
	COMP = {0.500, 0.500, 0.500},
}

TDColors.OpColorPalette = {
	{0.679,0.183,0.349},{0.765,0.206,0.579},{0.734,0.196,0.734},{0.530,0.161,0.714},
	{0.363,0.171,0.747},{0.201,0.201,0.800},{0.183,0.349,0.679},{0.206,0.579,0.765},
	{0.196,0.734,0.734},{0.161,0.714,0.530},{0.171,0.747,0.363},{0.201,0.800,0.201},
	{0.349,0.679,0.183},{0.579,0.765,0.206},{0.734,0.734,0.196},{0.714,0.530,0.161},
	{0.747,0.363,0.171},{0.800,0.201,0.201},{0,0,0},{0,0,0},
	{0.15,0.15,0.15},{0.40,0.40,0.40},{0.70,0.70,0.70},{0.85,0.85,0.85},
}

function TDColors.toColor3(rgb)
	return Color3.new(math.clamp(rgb[1] or 0, 0, 1), math.clamp(rgb[2] or 0, 0, 1), math.clamp(rgb[3] or 0, 0, 1))
end

function TDColors.getFamilyColor3(family, highlighted)
	local src = highlighted and TDColors.FamilyHighlightRGB or TDColors.FamilyRGB
	return TDColors.toColor3(src[family] or TDColors.FamilyRGB.COMP)
end

function TDColors.luminance(r, g, b)
	return 0.2989 * r + 0.5870 * g + 0.1140 * b
end

function TDColors.rgbToHsv(r, g, b)
	local maxC, minC = math.max(r, g, b), math.min(r, g, b)
	local delta, h = maxC - minC, 0
	if delta > 1e-6 then
		if maxC == r then h = ((g - b) / delta) % 6
		elseif maxC == g then h = (b - r) / delta + 2
		else h = (r - g) / delta + 4 end
		h /= 6
		if h < 0 then h += 1 end
	end
	return h, (maxC > 1e-6) and (delta / maxC) or 0, maxC
end

function TDColors.hsvToRgb(h, s, v)
	h = h % 1
	if s <= 1e-6 then return v, v, v end
	local i = math.floor(h * 6)
	local f = h * 6 - i
	local p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
	local m = i % 6
	if m == 0 then return v, t, p elseif m == 1 then return q, v, p elseif m == 2 then return p, v, t
	elseif m == 3 then return p, q, v elseif m == 4 then return t, p, v else return v, p, q end
end

function TDColors.tonemapACES(r, g, b, exposure)
	local e = exposure or 1.0
	local function curve(x)
		x *= e
		return math.clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14), 0, 1)
	end
	return curve(r), curve(g), curve(b)
end

function TDColors.srgbToLinear(c)
	if c <= 0.04045 then return c / 12.92 end
	return ((c + 0.055) / 1.055) ^ 2.4
end

function TDColors.linearToSrgb(c)
	c = math.clamp(c, 0, 1)
	if c <= 0.0031308 then return c * 12.92 end
	return 1.055 * (c ^ (1 / 2.4)) - 0.055
end

function TDColors.gradeLevel(r, g, b, blackLevel, brightness, gamma, contrast, invert)
	local invG = (gamma > 0.001) and (1 / gamma) or 1
	local function ch(v)
		v = math.clamp(((v - blackLevel) * brightness - 0.5) * contrast + 0.5, 0, 1)
		if invG ~= 1 then v = v ^ invG end
		if invert > 0 then v = v + (1 - 2 * v) * invert end
		return math.clamp(v, 0, 1)
	end
	return ch(r), ch(g), ch(b)
end

return TDColors
