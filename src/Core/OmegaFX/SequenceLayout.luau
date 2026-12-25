--!strict
--[[
  handles the 9 Omega firework sequence layouts (left to right, right to left, center out,
  edges in, fan angles, intervals, shell counts) across numbered pads 1..N
]]

local Workspace = game:GetService("Workspace")

local FiringModule = require(script.Parent.FiringModule)
local RNG = Random.new()

local function resolvePositionsFolder(effect)
	if effect and typeof(effect.PositionsFolder) == "Instance" then
		return effect.PositionsFolder
	end
	local blur = Workspace:FindFirstChild("Blur")
	local stages = blur and blur:FindFirstChild("Stages")
	if stages then
		for _, st in ipairs(stages:GetChildren()) do
			local rig = st:FindFirstChild("Rig")
			local fw = rig and rig:FindFirstChild("fireworks")
			if fw and #fw:GetChildren() > 0 then
				return fw
			end
		end
	end
	local legacy = Workspace:FindFirstChild("OmegaFWS")
	return legacy and legacy:FindFirstChild("Positions") or nil
end

type EffectData = {
	Seed: number?,
	OriginA: any?, OriginB: any?,
	From: string,
	To: string,
	Count: number,
	Interval: number,
	StartRot: number,
	EndRot: number,
	Sequence: number,
	EffectModule: Instance,
}

type Shot = {
	CFrame: CFrame,
	Index: number,
}

local SequenceLayout = {}

local function getAngle(index: number, count: number, startRotation: number, endRotation: number): number
	if count == 1 then

		return (startRotation + endRotation) * 0.5
	end

	local alpha = (index - 1) / (count - 1)
	return startRotation + (endRotation - startRotation) * alpha
end

local function getLocalOffset(node: BasePart, localIndex: number, localCount: number): number

	local cellWidth = node.Size.X / localCount
	return node.Size.X * 0.5 - cellWidth * (localIndex - 0.5)
end

local function appendNodeShots(
	shots: { Shot },
	node: BasePart,
	localCount: number,
	firstGlobalIndex: number,
	totalCount: number,
	startRotation: number,
	endRotation: number
)
	for localIndex = 1, localCount do
		local globalIndex = firstGlobalIndex + localIndex - 1
		local offset = getLocalOffset(node, localIndex, localCount)
		local angle = getAngle(globalIndex, totalCount, startRotation, endRotation)
		table.insert(shots, {
			Index = globalIndex,
			CFrame = node.CFrame
				* CFrame.new(offset, 0, 0)
				* CFrame.Angles(0, 0, math.rad(angle)),
		})
	end
end

local function buildShots(
	fromNode: BasePart,
	toNode: BasePart,
	count: number,
	startRotation: number,
	endRotation: number
): { Shot }
	local shots: { Shot } = {}

	if fromNode == toNode then
		appendNodeShots(shots, fromNode, count, 1, count, startRotation, endRotation)
		return shots
	end

	local fromCount = math.ceil(count * 0.5)
	local toCount = count - fromCount
	appendNodeShots(shots, fromNode, fromCount, 1, count, startRotation, endRotation)
	if toCount > 0 then
		appendNodeShots(shots, toNode, toCount, fromCount + 1, count, startRotation, endRotation)
	end

	return shots
end

local function shiftedOutwardsInRank(index: number, count: number): number
	local ring = math.min(index - 1, count - index)
	local maxRing = math.floor((count - 1) * 0.5)

	if count % 2 == 1 and ring == maxRing and index == (count + 1) * 0.5 then
		return 2 * maxRing
	end

	return if index <= count * 0.5 then 2 * ring else 2 * ring + 1
end

local function shiftedCenterOutRank(index: number, count: number): number
	if count % 2 == 0 then
		local centerLeft = count * 0.5
		if index <= centerLeft then
			local distance = centerLeft - index
			return if distance == 0 then 0 else 2 * distance
		end

		local distance = index - (centerLeft + 1)
		return 2 * distance + 1
	end

	local center = (count + 1) * 0.5
	if index == center then
		return 0
	elseif index < center then
		return 2 * (center - index) - 1
	end
	return 2 * (index - center)
end

local function buildRandomRanks(count: number, sourceRng: Random): { number }
	local order = table.create(count)
	for index = 1, count do
		order[index] = index
	end
	for index = count, 2, -1 do
		local swapIndex = sourceRng:NextInteger(1, index)
		order[index], order[swapIndex] = order[swapIndex], order[index]
	end

	local ranks = table.create(count)
	for rank, shotIndex in order do
		ranks[shotIndex] = rank - 1
	end
	return ranks
end

local function buildRanks(sequence: number, count: number, sourceRng: Random): { number }
	local ranks = table.create(count)
	local randomRanks = if sequence == 8 then buildRandomRanks(count,sourceRng) else nil
	local maxRing = math.floor((count - 1) * 0.5)
	local minimumRank = math.huge

	for index = 1, count do
		local rank: number
		if sequence == 1 then
			rank = count - index
		elseif sequence == 2 then
			rank = math.min(index - 1, count - index)
		elseif sequence == 3 then
			rank = shiftedOutwardsInRank(index, count)
		elseif sequence == 4 then
			rank = maxRing - math.min(index - 1, count - index)
		elseif sequence == 5 then
			rank = shiftedCenterOutRank(index, count)
		elseif sequence == 6 then
			rank = if index % 2 == 1 then 0 else 1
		elseif sequence == 7 then
			rank = if index % 2 == 0 then 0 else 1
		elseif sequence == 8 and randomRanks then
			rank = randomRanks[index]
		else
			rank = index - 1
		end

		ranks[index] = rank
		minimumRank = math.min(minimumRank, rank)
	end

	if minimumRank > 0 and minimumRank < math.huge then
		for index = 1, count do
			ranks[index] -= minimumRank
		end
	end

	return ranks
end

type Job={at:number,cf:CFrame,module:Instance,seed:number,source:string,serial:number}
local queued: {Job}={}
local serial=0
local dirty=false
local function clear(source:string)
	local w=1
	for _,job in queued do
		if job.source~=source then queued[w]=job w+=1 end
	end
	for i=#queued,w,-1 do queued[i]=nil end
end
function SequenceLayout.Cancel(source:string)
	if source=="All" then
		table.clear(queued)
		FiringModule.Stop()
	else clear(source) end
end
local connection=game:GetService("RunService").Heartbeat:Connect(function()
	if #queued==0 then return end
	if dirty then
		table.sort(queued,function(a,b)
			if a.at==b.at then return a.serial>b.serial end
			return a.at>b.at
		end)
		dirty=false
	end
	local now=Workspace:GetServerTimeNow()
	while #queued>0 and queued[#queued].at<=now do
		local job=table.remove(queued) :: Job
		local ok,err=pcall(FiringModule.Fire,job.cf,job.module,job.seed)
		if not ok then warn("[Omega FWS] Shot failed",err) end
	end
end)
script.Destroying:Connect(function()connection:Disconnect() table.clear(queued)end)

function SequenceLayout.Run(effect:EffectData,at:number?,source:string?,replay:boolean?)
	if type(effect)~="table" or typeof(effect.EffectModule)~="Instance" then return end
	local Positions = resolvePositionsFolder(effect)
	if not Positions then
		warn("[Omega FWS] Fireworks launcher pads folder unavailable")
		return
	end
	local fromNode=effect.OriginA or Positions:FindFirstChild(tostring(effect.From))
	local toNode=if effect.From==effect.To then fromNode else effect.OriginB or Positions:FindFirstChild(tostring(effect.To))
	if not fromNode or not toNode or (typeof(fromNode)=="Instance" and not fromNode:IsA("BasePart")) or (typeof(toNode)=="Instance" and not toNode:IsA("BasePart")) then
		warn("[Omega FWS] Position unavailable",effect.From,effect.To)
		return
	end
	local count=math.clamp(math.floor(tonumber(effect.Count) or 1),1,500)
	local interval=math.clamp(tonumber(effect.Interval) or 0,0,60)
	local startRotation=tonumber(effect.StartRot) or 0
	local endRotation=tonumber(effect.EndRot) or startRotation
	local sequence=math.clamp(math.floor(tonumber(effect.Sequence) or 0),0,8)
	local seed=effect.Seed or RNG:NextInteger(1,1000000000)
	local shots=buildShots(fromNode,toNode,count,startRotation,endRotation)
	local ranks=buildRanks(sequence,count,Random.new(seed))
	local now=Workspace:GetServerTimeNow()
	local base=at or now
	if #queued+count>22000 then warn("[Omega FWS] Shot queue full") return end
	for _,shot in shots do
		local due=base+ranks[shot.Index]*interval
		if replay and due<now-.05 then continue end
		serial+=1
		table.insert(queued,{at=due,cf=shot.CFrame,module=effect.EffectModule,seed=seed+shot.Index*997,
			source=source or "Preview",serial=serial})
	end
	dirty=true
end
return SequenceLayout
