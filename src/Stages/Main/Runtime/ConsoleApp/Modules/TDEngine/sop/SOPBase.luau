--!native
--[[ visual engine SOP (3D geometry) operator module : SOPBase , builds and deforms 3D meshes rendered straight onto displays ]]
local SOPBase = {}
function SOPBase.empty() return {positions = {}, uvs = {}, triangles = {}} end
function SOPBase.clone(m)
	if type(m) ~= 'table' or type(m.positions) ~= 'table' then return SOPBase.empty() end
	local srcUvs = type(m.uvs) == 'table' and m.uvs or {}
	local srcTris = type(m.triangles) == 'table' and m.triangles or {}
	local pos, uvs, tris = table.create(#m.positions), table.create(#srcUvs), table.create(#srcTris)
	for i, p in ipairs(m.positions) do pos[i] = {p[1], p[2], p[3]} end
	for i, u in ipairs(srcUvs) do uvs[i] = {u[1], u[2]} end
	for i, t in ipairs(srcTris) do tris[i] = {t[1], t[2], t[3]} end
	return {positions = pos, uvs = uvs, triangles = tris}
end
function SOPBase.bounds(m)
	if type(m) ~= 'table' or type(m.positions) ~= 'table' then return {0,0,0}, {0,0,0} end
	local mn, mx = {math.huge, math.huge, math.huge}, {-math.huge, -math.huge, -math.huge}
	for _, p in ipairs(m.positions) do
		if p[1]<mn[1] then mn[1]=p[1] end; if p[1]>mx[1] then mx[1]=p[1] end
		if p[2]<mn[2] then mn[2]=p[2] end; if p[2]>mx[2] then mx[2]=p[2] end
		if p[3]<mn[3] then mn[3]=p[3] end; if p[3]>mx[3] then mx[3]=p[3] end
	end
	if mn[1] == math.huge then return {0,0,0}, {0,0,0} end
	return mn, mx
end
function SOPBase.createLiveMeshRenderer(initialMesh, parent, originPos, colorRgb)
	local AssetService = game:GetService('AssetService')
	local okE, em = pcall(function() return AssetService:CreateEditableMesh() end)
	if not okE or not em then return nil end
	local vertIds = table.create(#initialMesh.positions)
	for i, p in ipairs(initialMesh.positions) do vertIds[i] = em:AddVertex(Vector3.new(p[1], p[2], p[3])) end
	for _, t in ipairs(initialMesh.triangles) do
		local a, b, c = vertIds[t[1]], vertIds[t[2]], vertIds[t[3]]
		if a and b and c then em:AddTriangle(a, b, c) end
	end
	local okP, part = pcall(function() return AssetService:CreateMeshPartAsync(Content.fromObject(em)) end)
	if not okP or not part then pcall(function() em:Destroy() end); return nil end
	part.Name = 'TD_StageMesh'
	part.Anchored = true; part.CanCollide = false; part.DoubleSided = true; part.CastShadow = false; part.Material = Enum.Material.Neon
	if colorRgb then part.Color = Color3.new(colorRgb[1] or 0.3, colorRgb[2] or 0.85, colorRgb[3] or 1) end
	if originPos then part.CFrame = CFrame.new(originPos) end
	if parent then part.Parent = parent end
	return {
		editableMesh = em, meshPart = part, vertexIds = vertIds,
		update = function(nextMesh)
			if not nextMesh or not nextMesh.positions then return end
			for i = 1, math.min(#vertIds, #nextMesh.positions) do
				local p = nextMesh.positions[i]
				em:SetPosition(vertIds[i], Vector3.new(p[1], p[2], p[3]))
			end
		end,
		destroy = function() pcall(function() part:Destroy() end); pcall(function() em:Destroy() end) end,
	}
end
return SOPBase
