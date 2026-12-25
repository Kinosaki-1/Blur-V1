--!native
--[[ visual engine POP (3D point cloud) operator module : POPBase , drives glowing 3D particle swarms rendered onto displays ]]
local POPBase = {}
function POPBase.new(n)
	return {count=n, px=table.create(n,0), py=table.create(n,0), pz=table.create(n,0), vx=table.create(n,0), vy=table.create(n,0), vz=table.create(n,0), r=table.create(n,1), g=table.create(n,1), b=table.create(n,1), scale=table.create(n,0.35), age=table.create(n,0), life=table.create(n,1)}
end
function POPBase.clone(c)
	if type(c) ~= 'table' or type(c.px) ~= 'table' then return POPBase.new(0) end
	return {count=c.count or #c.px, px=table.clone(c.px), py=table.clone(c.py), pz=table.clone(c.pz), vx=table.clone(c.vx), vy=table.clone(c.vy), vz=table.clone(c.vz), r=table.clone(c.r), g=table.clone(c.g), b=table.clone(c.b), scale=table.clone(c.scale), age=table.clone(c.age), life=table.clone(c.life)}
end
function POPBase.createPointCloudRenderer(maxPoints, originCFrame, parent)
	local folder = Instance.new('Folder'); folder.Name = 'TD_PointCloud'; if parent then folder.Parent = parent end
	local origin = originCFrame or CFrame.new(0, 18, 0)
	local parts, cframes, hidden = table.create(maxPoints), table.create(maxPoints), CFrame.new(0, -5000, 0)
	for i = 1, maxPoints do
		local p = Instance.new('Part'); p.Name = 'P'..i; p.Shape = Enum.PartType.Ball; p.Size = Vector3.new(0.65,0.65,0.65)
		p.Material = Enum.Material.Neon; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
		p.CFrame = hidden; p.Parent = folder; parts[i], cframes[i] = p, hidden
	end
	return {
		folder = folder,
		render = function(cloud)
			local n = math.min(maxPoints, cloud and cloud.count or 0)
			for i = 1, n do cframes[i] = origin * CFrame.new(cloud.px[i], cloud.py[i], cloud.pz[i]); parts[i].Color = Color3.new(cloud.r[i], cloud.g[i], cloud.b[i]) end
			for i = n + 1, maxPoints do cframes[i] = hidden end
			workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
		end,
		destroy = function() pcall(function() folder:Destroy() end) end,
	}
end
return POPBase
