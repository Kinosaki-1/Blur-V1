--!native
--[[
  helper utilities for batching heavy pixel buffer work cleanly inside the visual engine
]]

local TDParallel = {}

function TDParallel.partitionRows(width, height, numWorkers)
	local n = math.clamp(math.floor(numWorkers or 4), 1, 16)
	local jobs, band = {}, math.ceil(height / n)
	for i = 0, n - 1 do
		local y0, y1 = i * band, math.min(height - 1, (i + 1) * band - 1)
		if y0 <= y1 then table.insert(jobs, {width = width, height = height, yStart = y0, yEnd = y1, params = {}}) end
	end
	return jobs
end

function TDParallel.runBandKernel(buf, width, height, yStart, yEnd, pixelFn)
	local invW, invH = 1 / math.max(1, width), 1 / math.max(1, height)
	for y = yStart, yEnd do
		local v, rowOff = (y + 0.5) * invH, y * width * 4
		for x = 0, width - 1 do
			local r, g, b, a = pixelFn(x, y, (x + 0.5) * invW, v)
			local idx = rowOff + x * 4
			buffer.writeu8(buf, idx, math.clamp(math.floor(r * 255 + 0.5), 0, 255))
			buffer.writeu8(buf, idx + 1, math.clamp(math.floor(g * 255 + 0.5), 0, 255))
			buffer.writeu8(buf, idx + 2, math.clamp(math.floor(b * 255 + 0.5), 0, 255))
			buffer.writeu8(buf, idx + 3, math.clamp(math.floor(a * 255 + 0.5), 0, 255))
		end
	end
end

function TDParallel.createActorPool(workerCount, parent)
	local folder = Instance.new('Folder')
	folder.Name = 'TD_ParallelWorkers'
	if parent then folder.Parent = parent end
	local actors = {}
	for i = 1, math.clamp(workerCount, 1, 16) do
		local a = Instance.new('Actor'); a.Name = 'Worker_' .. i; a.Parent = folder; table.insert(actors, a)
	end
	return {folder = folder, actors = actors, count = #actors, destroy = function() folder:Destroy() end}
end

return TDParallel
