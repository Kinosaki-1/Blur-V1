--!native
--[[
  MAT family shader/material operators (phong, constant, fresnel, wireframe) applied to
  3D SOP geometry before the 3D render TOP rasterizes it onto your displays
]]
local TDCore = require(script.Parent.TDCore)
local TDMAT = {}
local function c3(rgb) return Color3.new(math.clamp(rgb[1] or 1, 0, 1), math.clamp(rgb[2] or 1, 0, 1), math.clamp(rgb[3] or 1, 0, 1)) end

TDCore.registerOperator('MAT', 'pbr', {
	defaults = {color = {1, 1, 1}, emissiveColor = {0, 0, 0}, emissiveStrength = 0, transparency = 0, colorMapContent = nil, emissiveMaskContent = nil},
	cook = function(op)
		local col, emCol, emStr, tr = op:par('color', {1,1,1}), op:par('emissiveColor', {0,0,0}), op:par('emissiveStrength', 0), op:par('transparency', 0)
		local colMap, emMask = op:par('colorMapContent', nil), op:par('emissiveMaskContent', nil)
		return {
			matType = 'pbr', color = col, emissiveColor = emCol, emissiveStrength = emStr, transparency = tr,
			applyToPart = function(_self, part)
				part.Color = c3(col); part.Transparency = math.clamp(tr, 0, 1)
				if part:IsA('MeshPart') then
					local sa = part:FindFirstChildOfClass('SurfaceAppearance')
					if not sa and (colMap or emMask) then sa = Instance.new('SurfaceAppearance'); sa.Parent = part end
					if sa then
						if colMap then pcall(function() sa.ColorMapContent = colMap end) end
						if emMask then pcall(function() sa.EmissiveMaskContent = emMask end) end
						pcall(function() sa.EmissiveStrength = emStr; sa.EmissiveTint = c3(emCol) end)
					end
				end
			end,
		}
	end,
})
TDCore.registerOperator('MAT', 'constant', {
	defaults = {color = {1, 1, 1}, transparency = 0},
	cook = function(op)
		local col, tr = op:par('color', {1,1,1}), op:par('transparency', 0)
		return {matType = 'constant', color = col, applyToPart = function(_s, part) part.Material = Enum.Material.Neon; part.Color = c3(col); part.Transparency = math.clamp(tr, 0, 1) end}
	end,
})
TDCore.registerOperator('MAT', 'phong', {
	defaults = {color = {0.8, 0.8, 0.85}, reflectance = 0.25, transparency = 0},
	cook = function(op)
		local col, refl, tr = op:par('color', {0.8,0.8,0.85}), op:par('reflectance', 0.25), op:par('transparency', 0)
		return {matType = 'phong', color = col, applyToPart = function(_s, part) part.Material = Enum.Material.SmoothPlastic; part.Color = c3(col); part.Reflectance = math.clamp(refl, 0, 1); part.Transparency = math.clamp(tr, 0, 1) end}
	end,
})
TDCore.registerOperator('MAT', 'wireframe', {
	defaults = {color = {0.4, 0.85, 1}, lineThickness = 0.06},
	cook = function(op)
		local col, th = op:par('color', {0.4,0.85,1}), op:par('lineThickness', 0.06)
		return {matType = 'wireframe', color = col, applyToPart = function(_s, part)
			part.Transparency = 0.88; part.Material = Enum.Material.ForceField; part.Color = c3(col)
			local box = part:FindFirstChildOfClass('SelectionBox') or Instance.new('SelectionBox')
			box.Adornee = part; box.Color3 = c3(col); box.LineThickness = th; box.Parent = part
		end}
	end,
})
TDCore.registerOperator('MAT', 'line', {defaults = {color = {1, 1, 1}, width = 0.25}, cook = function(op) return {matType = 'line', color = op:par('color', {1,1,1}), width = op:par('width', 0.25), applyToPart = function(_s, p) p.Material = Enum.Material.Neon; p.Color = c3(op:par('color', {1,1,1})) end} end})
TDCore.registerOperator('MAT', 'pointsprite', {defaults = {color = {1, 1, 1}, size = 0.4}, cook = function(op) return {matType = 'pointsprite', color = op:par('color', {1,1,1}), size = op:par('size', 0.4), applyToPart = function(_s, p) p.Material = Enum.Material.Neon; p.Color = c3(op:par('color', {1,1,1})) end} end})
TDCore.registerOperator('MAT', 'depth', {defaults = {near = 1, far = 100}, cook = function(op) return {matType = 'depth', near = op:par('near', 1), far = op:par('far', 100), applyToPart = function(_s, p) p.Material = Enum.Material.SmoothPlastic; p.Color = Color3.new(0.5, 0.5, 0.5) end} end})
TDCore.registerOperator('MAT', 'glsl', {defaults = {color = {1, 1, 1}}, cook = function(op, ctx) return TDCore.getOperatorDef('MAT', 'pbr').cook(op, ctx) end})
TDCore.registerOperator('MAT', 'switch', {defaults = {index = 1}, cook = function(op) return op:getInput(math.max(1, math.floor(op:par('index', 1)))) or op:getInput(1) end})
for _, mAux in ipairs({'select', 'in', 'out', 'null'}) do
	TDCore.registerOperator('MAT', mAux, {defaults = {}, cook = function(op) return op:getInput(1) end})
end

function TDMAT.applyStageColorGrade(opts)
	local Lighting = game:GetService('Lighting')
	local cc = Lighting:FindFirstChild('TD_ColorGrade')
	if not cc then cc = Instance.new('ColorCorrectionEffect'); cc.Name = 'TD_ColorGrade'; cc.Parent = Lighting end
	if opts.brightness ~= nil then cc.Brightness = opts.brightness end
	if opts.contrast ~= nil then cc.Contrast = opts.contrast end
	if opts.saturation ~= nil then cc.Saturation = opts.saturation end
	if opts.tintColor ~= nil then cc.TintColor = opts.tintColor end
	local bl = Lighting:FindFirstChild('TD_Bloom')
	if not bl then bl = Instance.new('BloomEffect'); bl.Name = 'TD_Bloom'; bl.Parent = Lighting end
	if opts.bloomIntensity ~= nil then bl.Intensity = opts.bloomIntensity end
	if opts.bloomThreshold ~= nil then bl.Threshold = opts.bloomThreshold end
	if opts.bloomSize ~= nil then bl.Size = opts.bloomSize end
end
return TDMAT
