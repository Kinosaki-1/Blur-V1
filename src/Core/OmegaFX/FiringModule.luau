--!strict
--[[
  this is the local Omega fireworks physics & particle engine (Aerial, Comet, Mine) ,
  PyroEngine calls into this when you fire an Omega pad so every shell launches, trails,
  and bursts smoothly on the client with zero server lag
]]

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local mode = script:GetAttribute("SmokeTestMode")
local WIND_HZ = math.max(0, tonumber(script:GetAttribute("SmokeWindHz")) or 30)
local HIDE_SMOKE = mode == "Hidden"
local WIND_BATCH_THRESHOLD = 256

local ClientContainer = script.Parent
local ClientAPIs = ClientContainer and ClientContainer:FindFirstChild("APIs")
local SystemRootReference = ClientAPIs and ClientAPIs:FindFirstChild("SystemRoot")
local OmegaFWS = SystemRootReference and SystemRootReference:IsA("ObjectValue") and SystemRootReference.Value
if not OmegaFWS or not OmegaFWS:IsDescendantOf(Workspace) then
	error("[OmegaFWS] FiringModule did not receive a valid SystemRoot reference", 0)
end

local OmegaSettings = require(OmegaFWS:WaitForChild("Core"):WaitForChild("Settings"))

local SMOKE_ENABLED = OmegaSettings.SMOKEEFFECT ~= false and mode ~= "Off"

local SmokeLightController = {}
local controllerConnections: { RBXScriptConnection } = {}
local controllerDestroyed = false

local UPDATE_RATE = 30

local MAX_ACTIVE_LIGHTS = 64

local MAX_ACTIVE_SMOKE_TRAILS = 4000
local MAX_EFFECT_DISTANCE = 2500

local LIGHT_BRIGHTNESS = 5
local LIGHT_RANGE = 60

local SMOKE_TEXTURE = "rbxassetid://105403026116021"
local SMOKE_LIFETIME = 12
local SMOKE_INITIAL_WIDTH = 5.4
local SMOKE_TEXTURE_LENGTH = 17
local SMOKE_MIN_POSITION_OFFSET = 0.35
local SMOKE_MAX_POSITION_OFFSET = 1.75
local SMOKE_TEXTURE_LENGTH_VARIATION = 0.12
local SMOKE_TEXTURE_SPEED = -0.12
local SMOKE_Z_OFFSET = 0.02
local SMOKE_WIND_RESPONSE = 0.8
local SMOKE_WIND_UPDRAFT = 0.35
local SMOKE_INERTIA_RESPONSE = 0.18
local SMOKE_WIND_MAX_SPEED = 65
local SMOKE_VISUAL_UPDATE_RATE = 4
local SMOKE_MAX_PIECES_INITIAL = 8
local SMOKE_MAX_PIECES_APEX = 6
local SMOKE_MIN_PIECES = 2
local SMOKE_MIN_TURN_SAMPLE_DISTANCE = 8
local SMOKE_TURN_SAMPLE_COSINE = math.cos(math.rad(28))

SmokeLightController.Lifetime = SMOKE_LIFETIME

type ParticleState = {
	age: number,
	lifetime: number,
}

type EmitterState = {
	emitter: ParticleEmitter,
	emissionAccumulator: number,
	hasEmitted: boolean,
	maximumSize: number,
	particles: { ParticleState },
}

type SmokePriority = "Initial" | "Apex"

type SmokeRig = {
	anchor: BasePart,
	beams: { Beam },
	points: { Attachment },
}

type EffectState = {
	rig: SmokeRig?,
	pieceCount: number,
	driftIndex: number,
	windOrigin: Vector3,
	windVelocity: Vector3,
	windStarted: number,

	part: BasePart,
	emitters: { EmitterState },
	light: PointLight?,
	windBeam: Beam?,
	attachments: { Attachment },
	age: number,
	emissionDuration: number,
	emitting: boolean,
	stopped: boolean,
	hasLightSlot: boolean,
	lightPrevious: EffectState?,
	lightNext: EffectState?,
	hasSmokeSlot: boolean,
	smokeIndex: number,
	smokeRecordingStopped: boolean,
	smokeExpiresAt: number,
	smokeFadeStartedAt: number,
	smokeColor: Color3,
	smokeTextureLength: number,
	smokeLastPosition: Vector3,
	smokeEndDirection: Vector3,
	smokePathLength: number,
	smokeEndVelocity: Vector3,
	smokeLastSampleAge: number,
	maxSmokePieces: number,
	nextSmokeSampleAge: number,
	smokeSampleInterval: number,
	windResponse: number,
	windLateralSign: number,
}

export type Handle = {
	Stop: (self: Handle) -> (),
	StopSmoke: (self: Handle) -> (),
}

type CleanupEntry = {
	instance: Instance,
	expiresAt: number,
	index: number,
}

local SMOKE_RNG = Random.new()
local active: { EffectState } = {}
local activeSmoke: { EffectState } = {}
local oldestLight: EffectState? = nil
local newestLight: EffectState? = nil
local lightPool: { PointLight } = {}

local rigPool: { {SmokeRig} } = {}
local pooledRigs = 0
local MAX_PIECES = math.max(SMOKE_MAX_PIECES_INITIAL, SMOKE_MAX_PIECES_APEX)
for i = 1, MAX_PIECES do rigPool[i] = {} end
local pooledPieces = 0
local MAX_POOLED_PIECES = 1536
local MAX_POOLED_RIGS = 512
local drifting: { EffectState } = {}
local windParts: { BasePart } = {}
local windFrames: { CFrame } = {}
local windCursor = 1
local windCredit = 0
local activeLightCount = 0
local activeSmokeCount = 0
local updateAccumulator = 0
local smokeMaintenanceIndex = 1

local cleanupHeap: { CleanupEntry } = {}
local cleanupByInstance: { [Instance]: CleanupEntry } = {}
local MAX_DESTROYS_PER_HEARTBEAT = 64

local function swapCleanupEntries(leftIndex: number, rightIndex: number)
	local left = cleanupHeap[leftIndex]
	local right = cleanupHeap[rightIndex]
	cleanupHeap[leftIndex] = right
	cleanupHeap[rightIndex] = left
	right.index = leftIndex
	left.index = rightIndex
end

local function siftCleanupUp(startIndex: number)
	local index = startIndex
	while index > 1 do
		local parentIndex = math.floor(index * 0.5)
		if cleanupHeap[parentIndex].expiresAt <= cleanupHeap[index].expiresAt then
			break
		end
		swapCleanupEntries(parentIndex, index)
		index = parentIndex
	end
end

local function siftCleanupDown(startIndex: number)
	local index = startIndex
	while true do
		local leftIndex = index * 2
		if leftIndex > #cleanupHeap then
			break
		end

		local rightIndex = leftIndex + 1
		local earliestIndex = leftIndex
		if
			rightIndex <= #cleanupHeap
			and cleanupHeap[rightIndex].expiresAt < cleanupHeap[leftIndex].expiresAt
		then
			earliestIndex = rightIndex
		end
		if cleanupHeap[index].expiresAt <= cleanupHeap[earliestIndex].expiresAt then
			break
		end

		swapCleanupEntries(index, earliestIndex)
		index = earliestIndex
	end
end

local function ScheduleDestroy(instance: Instance, lifetime: number)
	local expiresAt = os.clock() + math.max(lifetime, 0)
	local entry = cleanupByInstance[instance]
	if entry then
		local previousExpiry = entry.expiresAt
		entry.expiresAt = expiresAt
		if expiresAt < previousExpiry then
			siftCleanupUp(entry.index)
		else
			siftCleanupDown(entry.index)
		end
		return
	end

	entry = {
		instance = instance,
		expiresAt = expiresAt,
		index = #cleanupHeap + 1,
	}
	cleanupByInstance[instance] = entry
	table.insert(cleanupHeap, entry)
	siftCleanupUp(entry.index)
end

local function popCleanupRoot(): CleanupEntry?
	local root = cleanupHeap[1]
	if not root then
		return nil
	end

	local last = table.remove(cleanupHeap)
	if #cleanupHeap > 0 and last then
		cleanupHeap[1] = last
		last.index = 1
		siftCleanupDown(1)
	end
	root.index = 0
	return root
end

local function processCleanupQueue()
	local now = os.clock()
	local destroyed = 0
	while destroyed < MAX_DESTROYS_PER_HEARTBEAT do
		local entry = cleanupHeap[1]
		if not entry or entry.expiresAt > now then
			break
		end

		popCleanupRoot()
		cleanupByInstance[entry.instance] = nil
		if entry.instance.Parent then
			entry.instance:Destroy()
		end
		destroyed += 1
	end
end

local smokeAnchor: Folder? = nil
if SMOKE_ENABLED then
	local folder = Instance.new("Folder")
	folder.Name = "OmegaSmokeAnchor"
	folder.Parent = Workspace
	smokeAnchor = folder
end

local function acquireRig(position: Vector3, limit: number): SmokeRig

	local rig: SmokeRig? = nil
	if pooledRigs > 0 then
		for size = limit, MAX_PIECES do
			if #rigPool[size] > 0 then rig = table.remove(rigPool[size]); break end
		end
		if not rig then
			for size = limit - 1, 1, -1 do
				if #rigPool[size] > 0 then rig = table.remove(rigPool[size]); break end
			end
		end
	end
	if rig then
		pooledRigs -= 1
		pooledPieces -= #rig.beams
		rig.anchor.CFrame = CFrame.new(position)
		return rig
	end
	local anchor = Instance.new("Part")
	anchor.Name = "OmegaSmokeWindAnchor"
	anchor.Size = Vector3.new(0.01, 0.01, 0.01)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanTouch = false
	anchor.CanQuery = false
	anchor.CastShadow = false
	anchor.CFrame = CFrame.new(position)
	local tail = Instance.new("Attachment")
	tail.Name = "OmegaSmokeTail"
	tail.Parent = anchor
	return {anchor = anchor, points = {tail}, beams = {}}
end

local function sampleNumberSequence(sequence: NumberSequence, alpha: number): number
	local keypoints = sequence.Keypoints
	alpha = math.clamp(alpha, 0, 1)

	for index = 1, #keypoints - 1 do
		local left = keypoints[index]
		local right = keypoints[index + 1]
		if alpha <= right.Time then
			local span = right.Time - left.Time
			local localAlpha = if span > 0 then (alpha - left.Time) / span else 0
			return left.Value + (right.Value - left.Value) * localAlpha
		end
	end

	return keypoints[#keypoints].Value
end

local function sampleColorSequence(sequence: ColorSequence, alpha: number): Color3
	local keypoints = sequence.Keypoints
	alpha = math.clamp(alpha, 0, 1)

	for index = 1, #keypoints - 1 do
		local left = keypoints[index]
		local right = keypoints[index + 1]
		if alpha <= right.Time then
			local span = right.Time - left.Time
			local localAlpha = if span > 0 then (alpha - left.Time) / span else 0
			return left.Value:Lerp(right.Value, localAlpha)
		end
	end

	return keypoints[#keypoints].Value
end

local function maximumSequenceValue(sequence: NumberSequence): number
	local maximum = 0
	for _, keypoint in sequence.Keypoints do
		maximum = math.max(maximum, keypoint.Value)
	end
	return math.max(maximum, 0.001)
end

local function getCameraDistance(part: BasePart): number
	local camera = Workspace.CurrentCamera
	return if camera then (part.Position - camera.CFrame.Position).Magnitude else 0
end

local function getMaxSmokePieces(distance: number, smokePriority: SmokePriority): number
	local pieces = if smokePriority == "Initial" then SMOKE_MAX_PIECES_INITIAL else SMOKE_MAX_PIECES_APEX
	if activeSmokeCount >= 1000 then
		pieces = SMOKE_MIN_PIECES
	elseif activeSmokeCount >= 500 then
		pieces = math.min(pieces, 3)
	elseif activeSmokeCount >= 250 then
		pieces = math.min(pieces, 4)
	elseif activeSmokeCount >= 100 then
		pieces = math.min(pieces, 5)
	elseif activeSmokeCount >= 50 then
		pieces = math.min(pieces, 6)
	end

	if distance > 1800 then
		pieces = math.min(pieces, 2)
	elseif distance > 1000 then
		pieces = math.min(pieces, 3)
	elseif distance > 500 then
		pieces = math.min(pieces, 4)
	end

	return math.max(pieces, SMOKE_MIN_PIECES)
end

local function axisCFrame(position: Vector3, direction: Vector3): CFrame
	local xAxis = if direction.Magnitude > 0.001 then direction.Unit else Vector3.new(0, 1, 0)
	local reference = if math.abs(xAxis.Y) < 0.98 then Vector3.new(0, 1, 0) else Vector3.new(1, 0, 0)
	local zAxis = xAxis:Cross(reference).Unit
	local yAxis = zAxis:Cross(xAxis).Unit
	return CFrame.fromMatrix(position, xAxis, yAxis, zAxis)
end

local startTransparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.2, 0.975),
	NumberSequenceKeypoint.new(0.55, 0.95),
	NumberSequenceKeypoint.new(1, 0.95),
})
local bodyTransparency = NumberSequence.new(0.95)

local function addHead(rig: SmokeRig, index: number, part: BasePart, world: CFrame,
	color: Color3, length: number, limit: number): Beam
	local beam = rig.beams[index]
	local head = rig.points[index + 1]
	if not beam then
		head = Instance.new("Attachment")
		head.Name = "OmegaSmokeHead"
		rig.points[index + 1] = head
		beam = Instance.new("Beam")
		beam.Enabled = false
		beam.Name = "OmegaSmokeBeam"
		beam.FaceCamera = true
		beam.Segments = if index == 1 then 3 else 1
		beam.Texture = SMOKE_TEXTURE
		beam.TextureMode = Enum.TextureMode.Static
		beam.TextureSpeed = SMOKE_TEXTURE_SPEED
		beam.ZOffset = SMOKE_Z_OFFSET
		beam.LightEmission = 0.12
		beam.LightInfluence = 0.25
		beam.Brightness = 2.5
		beam.Transparency = if index == 1 then startTransparency else bodyTransparency
		beam.Attachment0 = rig.points[index]
		beam.Attachment1 = head
		beam.Parent = rig.anchor
		rig.beams[index] = beam
	end
	head.Parent = part
	head.WorldCFrame = world
	beam.LocalTransparencyModifier = 0
	beam.TextureLength = length
	beam.Width0 = SMOKE_INITIAL_WIDTH * (2 - (index - 1) / limit)
	beam.Width1 = SMOKE_INITIAL_WIDTH
	if index == 1 then
		beam.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(105, 105, 102)),
			ColorSequenceKeypoint.new(0.45, color:Lerp(Color3.fromRGB(135, 135, 132), 0.35)),
			ColorSequenceKeypoint.new(1, color),
		})
	else
		beam.Color = ColorSequence.new(color)
	end
	return beam
end

local function createSmokeRig(part: BasePart, color: Color3, limit: number): (SmokeRig, number)
	local angle = SMOKE_RNG:NextNumber(0, math.pi * 2)
	local radius = SMOKE_RNG:NextNumber(SMOKE_MIN_POSITION_OFFSET, SMOKE_MAX_POSITION_OFFSET)
	local cf = part.CFrame
	local start = cf:PointToWorldSpace(Vector3.new(math.cos(angle), math.sin(angle), 0) * radius)
	local world = axisCFrame(start, cf.LookVector)
	local length = SMOKE_TEXTURE_LENGTH
		* SMOKE_RNG:NextNumber(1 - SMOKE_TEXTURE_LENGTH_VARIATION, 1 + SMOKE_TEXTURE_LENGTH_VARIATION)
	local rig = acquireRig(start, limit)
	rig.points[1].WorldCFrame = world
	addHead(rig, 1, part, world, color, length, limit)
	rig.anchor.Parent = smokeAnchor
	return rig, length
end

local function releaseLight(state: EffectState)
	if state.hasLightSlot then
		local previous = state.lightPrevious
		local nextState = state.lightNext
		if previous then previous.lightNext = nextState else oldestLight = nextState end
		if nextState then nextState.lightPrevious = previous else newestLight = previous end
		state.lightPrevious = nil
		state.lightNext = nil
		activeLightCount = math.max(activeLightCount - 1, 0)
		state.hasLightSlot = false
	end
	if state.light then
		local light = state.light
		state.light = nil
		if light.Parent then
			light.Enabled = false
			light.Brightness = 0
			light.Parent = nil
			table.insert(lightPool, light)
		end
	end
	for _, emitterState in state.emitters do
		table.clear(emitterState.particles)
	end
end

local function releaseSmoke(state: EffectState)
	if state.hasSmokeSlot then
		activeSmokeCount = math.max(activeSmokeCount - 1, 0)
		state.hasSmokeSlot = false
	end
	if state.smokeIndex > 0 then
		local index = state.smokeIndex
		local lastState = activeSmoke[#activeSmoke]
		if activeSmoke[index] == state and lastState then
			activeSmoke[index] = lastState
			lastState.smokeIndex = index
			table.remove(activeSmoke)
		else

			for fallbackIndex = #activeSmoke, 1, -1 do
				if activeSmoke[fallbackIndex] == state then
					local fallbackLast = activeSmoke[#activeSmoke]
					activeSmoke[fallbackIndex] = fallbackLast
					if fallbackLast then
						fallbackLast.smokeIndex = fallbackIndex
					end
					table.remove(activeSmoke)
					break
				end
			end
		end
		state.smokeIndex = 0
	end

	local driftIndex = state.driftIndex
	if driftIndex > 0 then
		local last = drifting[#drifting]
		drifting[driftIndex] = last
		last.driftIndex = driftIndex
		table.remove(drifting)
		state.driftIndex = 0
	end
	local rig = state.rig
	if not rig then return end
	state.rig = nil
	state.windBeam = nil
	local anchor = rig.anchor
	local head = rig.points[state.pieceCount + 1]
	local valid = anchor.Parent ~= nil and head.Parent ~= nil
	if anchor.Parent then anchor.Parent = nil end
	if head.Parent and head.Parent ~= anchor then
		if valid then head.Parent = anchor else head:Destroy() end
	end
	if valid and not controllerDestroyed and pooledRigs < MAX_POOLED_RIGS
		and pooledPieces + #rig.beams <= MAX_POOLED_PIECES then
		for i = 1, state.pieceCount do
			rig.beams[i].Enabled = false
		end
		pooledPieces += #rig.beams
		pooledRigs += 1
		table.insert(rigPool[#rig.beams], rig)
	else
		anchor:Destroy()
	end
	state.pieceCount = 0
end

local function recycleOldestLight()

	if oldestLight then releaseLight(oldestLight) end
end

local function appendSmokePiece(state: EffectState)
	local rig = state.rig
	local index = state.pieceCount
	if not rig or index >= state.maxSmokePieces or not state.part.Parent then return end
	local head = rig.points[index + 1]
	local world = head.WorldCFrame
	head.Parent = rig.anchor
	head.WorldCFrame = world
	rig.beams[index].Width1 = SMOKE_INITIAL_WIDTH * (2 - index / state.maxSmokePieces)
	state.pieceCount = index + 1
	state.windBeam = addHead(rig, index + 1, state.part, world, state.smokeColor,
		state.smokeTextureLength, state.maxSmokePieces)
end

local function recordSmokePath(state: EffectState)
	local liveBeam = state.windBeam
	if state.smokeRecordingStopped or not liveBeam then return end
	local index = state.pieceCount
	local head = state.attachments[index + 1]
	if not head.Parent then return end
	local position = head.WorldPosition
	local segmentDistance = (position - state.attachments[index].WorldPosition).Magnitude
	local visible = not HIDE_SMOKE and segmentDistance > 0.01
	if liveBeam.Enabled ~= visible then liveBeam.Enabled = visible end
	local step = position - state.smokeLastPosition
	local distance = step.Magnitude
	if distance <= 0.01 then
		return
	end

	local direction = step / distance
	local previousDirection = state.smokeEndDirection
	local sampleDelta = state.age - state.smokeLastSampleAge
	if sampleDelta > 0.001 then
		local measuredVelocity = step / sampleDelta
		if state.smokePathLength <= 0.01 then
			state.smokeEndVelocity = measuredVelocity
		else
			state.smokeEndVelocity = state.smokeEndVelocity:Lerp(measuredVelocity, 0.5)
		end
		state.smokeLastSampleAge = state.age
	end
	local smoothedDirection = previousDirection:Lerp(direction, 0.4)
	state.smokeEndDirection = if smoothedDirection.Magnitude > 0.001 then smoothedDirection.Unit else direction
	state.smokePathLength += distance
	state.smokeLastPosition = position

	if not state.stopped and index < state.maxSmokePieces then
		local directionDot = math.clamp(previousDirection:Dot(direction), -1, 1)
		local sampledByTime = state.age >= state.nextSmokeSampleAge
		local sampledByTurn =
			segmentDistance >= SMOKE_MIN_TURN_SAMPLE_DISTANCE and directionDot <= SMOKE_TURN_SAMPLE_COSINE
		if sampledByTime or sampledByTurn then
			appendSmokePiece(state)
			state.nextSmokeSampleAge = math.max(
				state.nextSmokeSampleAge + state.smokeSampleInterval,
				state.age + state.smokeSampleInterval * 0.45
			)
		end
	end
end

local function clampWindVelocity(velocity: Vector3): Vector3
	if velocity.Magnitude > SMOKE_WIND_MAX_SPEED then
		return velocity.Unit * SMOKE_WIND_MAX_SPEED
	end
	return velocity
end

local function windPosition(state: EffectState, now: number): Vector3
	return state.windOrigin + state.windVelocity * (math.min(now, state.smokeExpiresAt) - state.windStarted)
end

local function setWind(state: EffectState, now: number, globalWind: Vector3)
	state.windOrigin = windPosition(state, now)
	state.windStarted = math.min(now, state.smokeExpiresAt)
	local lateral = Vector3.zero
	local perpendicular = Vector3.new(-globalWind.Z, 0, globalWind.X)
	if perpendicular.Magnitude > 0.001 then
		lateral = perpendicular.Unit * math.min(globalWind.Magnitude * 0.075, 1.5) * state.windLateralSign
	end
	state.windVelocity = clampWindVelocity(globalWind * state.windResponse
		+ Vector3.new(0, SMOKE_WIND_UPDRAFT, 0)
		+ state.smokeEndVelocity * SMOKE_INERTIA_RESPONSE + lateral * 0.5)
end

local function stopSmoke(state: EffectState)
	local rig = state.rig
	if not rig or state.smokeRecordingStopped then return end
	recordSmokePath(state)
	state.smokeRecordingStopped = true
	local head = rig.points[state.pieceCount + 1]
	if state.smokePathLength <= 0.01 or not head.Parent or not rig.anchor.Parent then
		releaseSmoke(state)
		return
	end
	local world = head.WorldCFrame
	head.Parent = rig.anchor
	head.WorldCFrame = world
	local now = os.clock()
	state.smokeFadeStartedAt = now
	state.smokeExpiresAt = now + SMOKE_LIFETIME
	state.windOrigin = rig.anchor.Position
	state.windStarted = now
	setWind(state, now, Workspace.GlobalWind)
	table.insert(drifting, state)
	state.driftIndex = #drifting
end

local function behindCamera(state: EffectState, position: Vector3, view: CFrame?): boolean
	if not view then return false end
	local radius = state.smokePathLength + 25
	return (position-view.Position):Dot(view.LookVector)<-radius
end

local function moveWind(now: number, delta: number)
	local camera=Workspace.CurrentCamera
	local view=camera and camera.CFrame
	local count = #drifting
	if count == 0 then return end
	local visits = count
	if WIND_HZ > 0 and count >= WIND_BATCH_THRESHOLD then
		local budget = count * delta * WIND_HZ + windCredit
		visits = math.min(count, math.floor(budget))
		windCredit = budget - math.floor(budget)
	end
	local n = 0
	for _ = 1, visits do
		if windCursor > count then windCursor = 1 end
		local state = drifting[windCursor]
		windCursor += 1
		local rig = state.rig
		if rig and rig.anchor.Parent then
			local pos=windPosition(state,now)
			if behindCamera(state,pos,view) and behindCamera(state,rig.anchor.Position,view) then continue end
			n += 1
			windParts[n] = rig.anchor
			windFrames[n] = CFrame.new(pos)
		end
	end
	if n > 0 then
		Workspace:BulkMoveTo(windParts, windFrames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(windParts)
		table.clear(windFrames)
	end
end

local function stopState(state: EffectState)
	if state.stopped then
		return
	end
	state.stopped = true
	state.emitting = false
	for _, emitterState in state.emitters do
		emitterState.emitter.Enabled = false
	end
	stopSmoke(state)
end

local function updateEmitter(
	state: EffectState,
	emitterState: EmitterState,
	delta: number,
	emissionDelta: number
): (number, Color3?)
	local emitter = emitterState.emitter
	if not emitter.Parent then
		table.clear(emitterState.particles)
		return 0, nil
	end

	if emissionDelta > 0 and emitter.Rate > 0 and not emitterState.hasEmitted then
		emitterState.emissionAccumulator += emissionDelta
		local interval = 1 / emitter.Rate

		if emitterState.emissionAccumulator >= interval then
			emitterState.hasEmitted = true
			local lifetime = SMOKE_RNG:NextNumber(emitter.Lifetime.Min, emitter.Lifetime.Max)

			if state.light then

				local configuredLifetime = emitter.Lifetime
				emitter.Lifetime = NumberRange.new(lifetime)
				emitter:Emit(1)
				emitter.Lifetime = configuredLifetime
				table.insert(emitterState.particles, { age = 0, lifetime = lifetime })
			else
				emitter:Emit(1)
			end
		end
	end

	if not state.light then
		return 0, nil
	end

	local strongest = 0
	local strongestColor: Color3? = nil
	for index = #emitterState.particles, 1, -1 do
		local particle = emitterState.particles[index]
		particle.age += delta * emitter.TimeScale
		if particle.age >= particle.lifetime then
			table.remove(emitterState.particles, index)
			continue
		end

		local alpha = particle.age / math.max(particle.lifetime, 0.001)
		local opacity = 1 - sampleNumberSequence(emitter.Transparency, alpha)
		local normalizedSize = math.clamp(sampleNumberSequence(emitter.Size, alpha) / emitterState.maximumSize, 0, 1)
		local contribution = opacity * normalizedSize * normalizedSize
		if contribution > strongest then
			strongest = contribution
			strongestColor = sampleColorSequence(emitter.Color, alpha)
		end
	end

	return strongest, strongestColor
end

local function updateState(state: EffectState, delta: number): boolean
	if not state.part.Parent then
		return false
	end

	local emissionDelta = if state.emitting and not state.stopped
		then math.min(delta, math.max(state.emissionDuration - state.age, 0)) else 0
	state.age += delta
	if SMOKE_ENABLED and state.hasSmokeSlot and not state.stopped then
		recordSmokePath(state)
	end
	if state.emitting and state.age >= state.emissionDuration then
		state.emitting = false
	end

	local strongest = 0
	local strongestColor: Color3? = nil
	for _, emitterState in state.emitters do
		local contribution, color = updateEmitter(state, emitterState, delta, emissionDelta)
		if contribution > strongest then
			strongest = contribution
			strongestColor = color
		end
	end

	if state.light then
		if strongestColor then
			state.light.Color = strongestColor
		end
		state.light.Brightness = LIGHT_BRIGHTNESS * strongest
		state.light.Enabled = strongest > 0.001
	end

	local particlesRemain = false
	for _, emitterState in state.emitters do
		if #emitterState.particles > 0 then
			particlesRemain = true
			break
		end
	end

	if not state.emitting and not particlesRemain then
		if state.light then
			releaseLight(state)
		end
		table.clear(state.emitters)
	end

	if not state.stopped then

		return not ((state.smokeRecordingStopped or not state.hasSmokeSlot) and not state.emitting and not particlesRemain)
	end

	return particlesRemain
end

table.insert(controllerConnections, RunService.Heartbeat:Connect(function(delta)
	updateAccumulator += delta
	local controllerRate = UPDATE_RATE
	if #active >= 750 then
		controllerRate = 20
	elseif #active >= 300 then
		controllerRate = 24
	end
	if updateAccumulator >= 1 / controllerRate then
		debug.profilebegin("Omega Smoke and Lights")
		local updateDelta = updateAccumulator
		updateAccumulator = 0
		for index = #active, 1, -1 do
			local state = active[index]
			local carrierExists = state.part.Parent ~= nil
			if not carrierExists or not updateState(state, updateDelta) then
				if carrierExists then

					releaseLight(state)
				else
					releaseLight(state)
					if SMOKE_ENABLED and state.hasSmokeSlot and not state.smokeRecordingStopped then releaseSmoke(state) end
				end
				active[index] = active[#active]
				table.remove(active)
			end
		end
		debug.profileend()
	end

	processCleanupQueue()
end))

if SMOKE_ENABLED then
	table.insert(controllerConnections, RunService.Heartbeat:Connect(function(delta)
		local count = #activeSmoke
		if count == 0 then return end
		local now = os.clock()
		debug.profilebegin("Omega Wind")
		moveWind(now, delta)
		debug.profileend()
		debug.profilebegin("Omega Smoke Fade")
		local camera=Workspace.CurrentCamera
		local view=camera and camera.CFrame
		local visits = math.min(count, math.max(1, math.ceil(count * delta * SMOKE_VISUAL_UPDATE_RATE)))
		for _ = 1, visits do
			if #activeSmoke == 0 then break end
			if smokeMaintenanceIndex > #activeSmoke then smokeMaintenanceIndex = 1 end
			local state = activeSmoke[smokeMaintenanceIndex]
			local rig = state.rig
			if not rig or not rig.anchor.Parent or now >= state.smokeExpiresAt
				or (not state.smokeRecordingStopped and not state.part.Parent) then
				releaseSmoke(state)
			else
				if state.smokeRecordingStopped and not behindCamera(state,rig.anchor.Position,view) then
					local fade = math.clamp((now - state.smokeFadeStartedAt) / SMOKE_LIFETIME, 0, 1)
					for i = 1, state.pieceCount do
						rig.beams[i].LocalTransparencyModifier = fade
					end
				end
				smokeMaintenanceIndex += 1
			end
		end
		debug.profileend()
	end))
	table.insert(controllerConnections, Workspace:GetPropertyChangedSignal("GlobalWind"):Connect(function()
		local now = os.clock()
		local globalWind = Workspace.GlobalWind
		for _, state in drifting do setWind(state, now, globalWind) end
	end))
end

function SmokeLightController.Attach(
	part: BasePart,
	emitters: { ParticleEmitter },
	emissionDuration: number,
	createSmoke: boolean,
	smokePriority: SmokePriority,
	pathDuration: number
): Handle
	local emitterStates: { EmitterState } = {}
	local starColor = Color3.fromRGB(255, 198, 105)

	for _, emitter in emitters do
		if emitter.Name == "StarEmitt" then
			emitter.Enabled = false
			if #emitterStates == 0 then
				starColor = sampleColorSequence(emitter.Color, 0)
			end
			table.insert(emitterStates, {
				emitter = emitter,
				emissionAccumulator = 0,
				hasEmitted = false,
				maximumSize = maximumSequenceValue(emitter.Size),
				particles = {},
			})
		end
	end

	local distance = getCameraDistance(part)
	local nearCamera = distance <= MAX_EFFECT_DISTANCE
	local light: PointLight? = nil
	local hasLightSlot = false
	if nearCamera and #emitterStates > 0 then
		if activeLightCount >= MAX_ACTIVE_LIGHTS then
			recycleOldestLight()
		end
		light = table.remove(lightPool) or Instance.new("PointLight")
		light.Name = "OmegaStarLight"
		light.Color = starColor
		light.Brightness = 0
		light.Range = LIGHT_RANGE
		light.Shadows = false
		light.Enabled = false
		light.Parent = part
		activeLightCount += 1
		hasLightSlot = true
	end

	if not SMOKE_ENABLED then
		local state = {
			part = part, emitters = emitterStates, light = light,
			age = 0, emissionDuration = math.max(emissionDuration, 0),
			emitting = #emitterStates > 0, stopped = false,
			hasLightSlot = hasLightSlot, lightPrevious = nil, lightNext = nil,
		} :: any
		if hasLightSlot then
			state.lightPrevious = newestLight
			if newestLight then newestLight.lightNext = state else oldestLight = state end
			newestLight = state
		end
		if #emitterStates > 0 then table.insert(active, state) end
		local handle = {} :: any
		function handle:Stop()
			if state.stopped then return end
			state.stopped = true
			state.emitting = false
			for _, emitterState in state.emitters do emitterState.emitter.Enabled = false end
		end
		function handle:StopSmoke() end
		return handle :: Handle
	end

	local rig: SmokeRig? = nil
	local smokeColor = starColor:Lerp(Color3.fromRGB(205, 202, 194), 0.7)
	local smokeTextureLength = SMOKE_TEXTURE_LENGTH
	local maxSmokePieces = getMaxSmokePieces(distance, smokePriority)
	if createSmoke and nearCamera and activeSmokeCount < MAX_ACTIVE_SMOKE_TRAILS then
		rig, smokeTextureLength = createSmokeRig(part, smokeColor, maxSmokePieces)
		activeSmokeCount += 1
	end
	local hasSmokeSlot = rig ~= nil
	local smokeStartPosition = if rig then rig.points[1].WorldPosition else part.Position

	local state: EffectState = {
		part = part,
		emitters = emitterStates,
		light = light,
		rig = rig,
		pieceCount = if rig then 1 else 0,
		driftIndex = 0,
		windVelocity = Vector3.zero,
		windOrigin = Vector3.zero,
		windStarted = 0,
		windBeam = if rig then rig.beams[1] else nil,
		attachments = if rig then rig.points else {},
		age = 0,
		emissionDuration = math.max(emissionDuration, 0),
		emitting = #emitterStates > 0,
		stopped = false,
		hasLightSlot = hasLightSlot,
		lightPrevious = nil,
		lightNext = nil,
		hasSmokeSlot = hasSmokeSlot,
		smokeIndex = 0,
		smokeRecordingStopped = false,
		smokeExpiresAt = math.huge,
		smokeFadeStartedAt = math.huge,
		smokeColor = smokeColor,
		smokeTextureLength = smokeTextureLength,
		smokeLastPosition = smokeStartPosition,
		smokeEndDirection = part.CFrame.LookVector,
		smokePathLength = 0,
		smokeEndVelocity = Vector3.zero,
		smokeLastSampleAge = 0,
		maxSmokePieces = maxSmokePieces,
		smokeSampleInterval = math.max(pathDuration, 0.05) / maxSmokePieces,
		nextSmokeSampleAge = math.max(pathDuration, 0.05) / maxSmokePieces,
		windResponse = SMOKE_WIND_RESPONSE * SMOKE_RNG:NextNumber(0.85, 1.15),
		windLateralSign = if SMOKE_RNG:NextNumber() < 0.5 then -1 else 1,
	}
	if hasSmokeSlot then
		table.insert(activeSmoke, state)
		state.smokeIndex = #activeSmoke
	end
	if hasLightSlot then
		state.lightPrevious = newestLight
		if newestLight then newestLight.lightNext = state else oldestLight = state end
		newestLight = state
	end

	if #emitterStates > 0 or hasSmokeSlot then
		table.insert(active, state)
	end

	local stopped = false
	local handle = {} :: any
	function handle:Stop()
		if stopped then
			return
		end
		stopped = true
		stopState(state)
	end

	function handle:StopSmoke()
		stopSmoke(state)
	end

	return handle :: Handle
end

local PART_LIFETIME = 10
local PARTICLE_CLEANUP_MARGIN = 0.5

local EMERGENCY_PART_LIFETIME = 300
local STAR_TIME = 0.5
local EMITTER_RATE_UPDATE_INTERVAL = 0.2
local BULK_MOVE_THRESHOLD = 24
local TWISTER_HIGH_LOAD_SAMPLE_INTERVAL = 1 / 30

local RNG = Random.new()

local settingsCache = setmetatable({}, { __mode = "k" })
local moduleCache = setmetatable({}, { __mode = "k" })

type EmittersPack = {
	Standard: { ParticleEmitter },
	Trail: { ParticleEmitter },
	Apex: { ParticleEmitter },
}

type EffectPhase = "Standard" | "Trail" | "Apex"

type CachedModule = {
	Standard: { ParticleEmitter },
	Trail: { ParticleEmitter },
	Apex: { ParticleEmitter },
	Sounds: { [string]: Sound },
}

type ShotPlan = {
	CFrame: CFrame,
	TrailTime: number,
	TotalDuration: number,
}

type SoundState = { Rng: Random, [string]: any }

type LoopFunction = (number, number, Vector3, number) -> (boolean, BasePart?, CFrame?)

local LoopFunctions: { LoopFunction } = {}
local bulkMoveParts: { BasePart } = {}
local bulkMoveCFrames: { CFrame } = {}

table.insert(controllerConnections, RunService.Stepped:Connect(function(time, delta)
	local activeLoopCount = #LoopFunctions
	local useBulkMove = activeLoopCount >= BULK_MOVE_THRESHOLD
	local twisterSampleInterval = 0
	if activeLoopCount >= 750 then
		twisterSampleInterval = 1 / 15
	elseif activeLoopCount >= 250 then
		twisterSampleInterval = 1 / 20
	elseif activeLoopCount >= BULK_MOVE_THRESHOLD then
		twisterSampleInterval = TWISTER_HIGH_LOAD_SAMPLE_INTERVAL
	end
	local globalWind = Workspace.GlobalWind
	if useBulkMove then
		table.clear(bulkMoveParts)
		table.clear(bulkMoveCFrames)
	end

	for i = #LoopFunctions, 1, -1 do
		local fn = LoopFunctions[i]
		local keepRunning, part, targetCFrame = fn(time, delta, globalWind, twisterSampleInterval)

		if not keepRunning then

			LoopFunctions[i] = LoopFunctions[#LoopFunctions]
			table.remove(LoopFunctions)
		elseif part and targetCFrame then
			if useBulkMove then
				table.insert(bulkMoveParts, part)
				table.insert(bulkMoveCFrames, targetCFrame)
			else
				part.CFrame = targetCFrame
			end
		end
	end

	if useBulkMove and #bulkMoveParts > 0 then
		Workspace:BulkMoveTo(bulkMoveParts, bulkMoveCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end))

local function shutdownController()
	if controllerDestroyed then return end
	controllerDestroyed = true
	for _, connection in controllerConnections do connection:Disconnect() end
	table.clear(controllerConnections)
	for _, state in active do releaseLight(state) end
	while oldestLight do releaseLight(oldestLight) end
	while #activeSmoke > 0 do releaseSmoke(activeSmoke[#activeSmoke]) end
	for _, entry in cleanupHeap do entry.instance:Destroy() end
	for _, light in lightPool do light:Destroy() end
	table.clear(lightPool)
	for _, bucket in rigPool do
		for _, rig in bucket do rig.anchor:Destroy() end
	end
	pooledRigs = 0
	table.clear(rigPool)
	table.clear(drifting)
	table.clear(windParts)
	table.clear(windFrames)
	pooledPieces = 0
	table.clear(active)
	table.clear(cleanupHeap)
	table.clear(cleanupByInstance)
	table.clear(LoopFunctions)
	table.clear(bulkMoveParts)
	table.clear(bulkMoveCFrames)
	if smokeAnchor then smokeAnchor:Destroy() end
end

table.insert(controllerConnections, script.Destroying:Connect(shutdownController))
table.insert(controllerConnections, ClientContainer.Destroying:Connect(shutdownController))
table.insert(controllerConnections, OmegaFWS.Destroying:Connect(shutdownController))

local function GetSettings(SettingsModule: Instance)
	local cached = settingsCache[SettingsModule]

	if cached then
		return cached
	end

	local settings = require(SettingsModule)

	settings._MinTiltRad = math.rad(settings.MinTilt or 0)
	settings._MaxTiltRad = math.rad(settings.MaxTilt or 0)
	settings._ApexMinTiltRad = math.rad(settings.ApexMinTilt or 0)
	settings._ApexMaxTiltRad = math.rad(settings.ApexMaxTilt or 0)

	local trailTime = settings.TrailTime or 0
	local spread = settings.TrailTimeSpread or 0

	settings._TrailTimeMin = trailTime - spread / 2
	settings._TrailTimeMax = trailTime + spread / 2

	settingsCache[SettingsModule] = settings

	return settings
end

local function CompileModule(Module: Instance): CachedModule
	local cached = moduleCache[Module]

	if cached then
		return cached
	end

	local compiled: CachedModule = {
		Standard = {},
		Trail = {},
		Apex = {},
		Sounds = {},
	}

	local function GatherEmitters(folderName: string, target: { ParticleEmitter })
		local folder = Module:FindFirstChild(folderName)

		if not folder then
			return
		end

		for _, instance in folder:GetChildren() do
			if instance:IsA("ParticleEmitter") then
				table.insert(target, instance)
			end
		end
	end

	GatherEmitters("Standard", compiled.Standard)
	GatherEmitters("Trail", compiled.Trail)
	GatherEmitters("Apex", compiled.Apex)

	local soundsFolder = Module:FindFirstChild("Sounds")

	if soundsFolder then
		for _, instance in soundsFolder:GetChildren() do
			if instance:IsA("Sound") then
				compiled.Sounds[instance.Name] = instance
			end
		end
	end

	moduleCache[Module] = compiled

	return compiled
end

local renderFolder = Instance.new("Folder")
renderFolder.Name = "OmegaLocalEffects"
renderFolder.Parent = Workspace.CurrentCamera or Workspace
table.insert(controllerConnections,Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	if renderFolder.Parent then renderFolder.Parent=Workspace.CurrentCamera or Workspace end
end))
script.Destroying:Connect(function() renderFolder:Destroy() end)
ClientContainer.Destroying:Connect(function() renderFolder:Destroy() end)
OmegaFWS.Destroying:Connect(function() renderFolder:Destroy() end)
local function GetEffectParent(): Instance
	return renderFolder
end

local function PlaySoundOnce(EffectPart: BasePart, Module: Instance, SoundName: string, SoundState: SoundState)
	if SoundState[SoundName] then
		return
	end

	local soundTemplate = CompileModule(Module).Sounds[SoundName]

	if not soundTemplate then
		return
	end

	SoundState[SoundName] = true
	local sound = soundTemplate:Clone()
	sound.Parent = EffectPart
	sound:Play()
end

local function GetNumberAttribute(instance: Instance, attributeName: string): number?
	local value = instance:GetAttribute(attributeName)

	if typeof(value) == "number" then
		return value :: number
	end

	if typeof(value) == "string" then
		local normalized = value:gsub(",", ".")
		return tonumber(normalized)
	end

	local child = instance:FindFirstChild(attributeName)

	if child then
		if child:IsA("NumberValue") or child:IsA("IntValue") then
			return child.Value
		end

		if child:IsA("StringValue") then
			local normalized = child.Value:gsub(",", ".")
			return tonumber(normalized)
		end
	end

	return nil
end

local function GetFirstNumberAttribute(instance: Instance, attributeNames: { string }): number?
	for _, attributeName in attributeNames do
		local value = GetNumberAttribute(instance, attributeName)

		if value ~= nil then
			return value
		end
	end

	return nil
end

local function NormalizeEmitterAlpha(value: number): number
	if value > 1 then
		value /= 100
	end

	return math.clamp(value, 0, 1)
end

type DelayedEmitterInfo = {
	startAlpha: number?,
	stopAlpha: number?,
	isDelayed: boolean,
}

local delayedEmitterCache: { [ParticleEmitter]: DelayedEmitterInfo } = setmetatable({}, { __mode = "k" }) :: any

local function GetDelayedEmitterInfo(emitter: ParticleEmitter): DelayedEmitterInfo
	local cached = delayedEmitterCache[emitter]
	if cached then
		return cached
	end

	local startNumber = GetFirstNumberAttribute(emitter, {
		"StartEmitter",
		"StartEmiiter",
	})
	local stopNumber = GetFirstNumberAttribute(emitter, {
		"StopEmitter",
		"StopEmiiter",
	})
	local startAlpha = if startNumber ~= nil then NormalizeEmitterAlpha(startNumber) else nil
	local stopAlpha = if stopNumber ~= nil then NormalizeEmitterAlpha(stopNumber) else nil
	local info: DelayedEmitterInfo = {
		startAlpha = startAlpha,
		stopAlpha = stopAlpha,
		isDelayed = emitter.Name == "DelayedEmitter" or (startAlpha ~= nil and stopAlpha ~= nil),
	}
	delayedEmitterCache[emitter] = info
	return info
end

local function GetDelayedEmitterWindow(emitter: ParticleEmitter): (number?, number?)
	local info = GetDelayedEmitterInfo(emitter)
	return info.startAlpha, info.stopAlpha
end

local function IsDelayedEmitter(emitter: ParticleEmitter): boolean
	return GetDelayedEmitterInfo(emitter).isDelayed
end

local function SetDelayedEmitterEnabled(emitter: ParticleEmitter, enabled: boolean)
	if emitter.Enabled ~= enabled then
		emitter.Enabled = enabled
	end
end

local function SetEnabled(list: { ParticleEmitter }, enabled: boolean)
	for _, emitter in list do
		if IsDelayedEmitter(emitter) then
			SetDelayedEmitterEnabled(emitter, false)
		else
			emitter.Enabled = enabled
		end
	end
end

local function GetEmitterTailDuration(emitter: ParticleEmitter): number

	local timeScale = math.max(emitter.TimeScale, 0.001)
	return emitter.Lifetime.Max / timeScale + PARTICLE_CLEANUP_MARGIN
end

local retiredEmitters = setmetatable({}, { __mode = "k" })

local function RetireEmitters(list: { ParticleEmitter })

	for _, emitter in list do
		retiredEmitters[emitter] = true
		emitter.Enabled = false
	end
end

local function RetireEffectPart(part: BasePart)

	local remainingLifetime = 0.1
	for _, child in part:GetDescendants() do
		if child:IsA("ParticleEmitter") then
			remainingLifetime = math.max(remainingLifetime, GetEmitterTailDuration(child))
		elseif child:IsA("Sound") and child.IsPlaying then
			local timeLength = child.TimeLength
			if timeLength > 0 and math.abs(child.PlaybackSpeed) > 0.001 then
				remainingLifetime = math.max(remainingLifetime, timeLength / math.abs(child.PlaybackSpeed) + 0.1)
			else

				remainingLifetime = math.max(remainingLifetime, PART_LIFETIME)
			end
		end
	end
	ScheduleDestroy(part, remainingLifetime)
end

local function DisableDelayedEmitters(list: { ParticleEmitter })
	for _, emitter in list do
		if IsDelayedEmitter(emitter) then
			SetDelayedEmitterEnabled(emitter, false)
		end
	end
end

local function GetDelayedEmitterPhaseWindow(
	emitter: ParticleEmitter,
	totalDuration: number,
	phaseOffset: number,
	phaseDuration: number
): (number?, number?)
	local startAlpha, stopAlpha = GetDelayedEmitterWindow(emitter)
	if startAlpha == nil or stopAlpha == nil then
		return nil, nil
	end

	local startDelay = math.max(totalDuration * startAlpha - phaseOffset, 0)
	local stopDelay = math.min(totalDuration * stopAlpha - phaseOffset, phaseDuration)
	return startDelay, stopDelay
end

local function ScheduleDelayedEmitters(
	list: { ParticleEmitter },
	totalDuration: number,
	phaseOffset: number,
	phaseDuration: number
)
	if totalDuration <= 0 or phaseDuration <= 0 then
		DisableDelayedEmitters(list)
		return
	end

	for _, emitter in list do
		if not IsDelayedEmitter(emitter) then
			continue
		end

		local startDelay, stopDelay =
			GetDelayedEmitterPhaseWindow(emitter, totalDuration, phaseOffset, phaseDuration)

		if startDelay == nil or stopDelay == nil then
			SetDelayedEmitterEnabled(emitter, false)

			continue
		end

		if stopDelay <= startDelay then
			SetDelayedEmitterEnabled(emitter, false)

			continue
		end

		if startDelay <= 0 then
			SetDelayedEmitterEnabled(emitter, true)
		else
			task.delay(startDelay, function()
				if emitter.Parent and not retiredEmitters[emitter] then
					SetDelayedEmitterEnabled(emitter, true)
				end
			end)
		end

		task.delay(stopDelay, function()
			if emitter.Parent then
				SetDelayedEmitterEnabled(emitter, false)
			end
		end)
	end
end

local function GetPostTrailDuration(Settings): number
	local duration = 0

	if Settings.Apex then
		duration = math.max(duration, Settings.ApexTime or 0)
	end

	if Settings.OnApex and Settings.Standard then
		duration = math.max(duration, Settings.FireTime or 0)
	end

	return duration
end

local function AlignLaunchParticle(emitter: ParticleEmitter, launchFrame: CFrame, camera: Camera?)
	if not camera then return end
	local axis = launchFrame.LookVector
	local view = camera.CFrame
	local x, y
	if emitter.Orientation == Enum.ParticleOrientation.FacingCameraWorldUp then
		local toEye = view.Position - launchFrame.Position
		local right = Vector3.yAxis:Cross(toEye)
		if right.Magnitude < 0.00001 then
			right = view.RightVector
		end
		x = axis:Dot(right.Unit)
		y = axis.Y
	elseif emitter.Orientation == Enum.ParticleOrientation.FacingCamera then
		x = axis:Dot(view.RightVector)
		y = axis:Dot(view.UpVector)
	else

		return
	end

	if x * x + y * y < 1e-8 then return end
	local tilt = math.deg(math.atan2(-x, y))
	local base = emitter.Rotation
	emitter.Rotation = NumberRange.new(base.Min + tilt, base.Max + tilt)
end

local function SpawnLaunch(fireFrame: CFrame, flightFrame: CFrame)
	local folder=OmegaFWS.Effects:FindFirstChild("Shell")
	if not folder then return end
	local effects=folder:GetChildren()
	if #effects == 0 then return end

	local launch = Instance.new("Part")
	launch.Name = "OmegaLaunch"
	launch.Anchored = true
	launch.CanCollide = false
	launch.CanTouch = false
	launch.CanQuery = false
	launch.CastShadow = false
	launch.Transparency = 1
	launch.Size = Vector3.new(0.05, 0.05, 0.05)
	launch.CFrame = fireFrame
	launch.Parent = GetEffectParent()

	local emitters: { ParticleEmitter } = {}
	for _, effect in effects do
		if effect:IsA("ParticleEmitter") or effect:IsA("Attachment") then
			local cloned = effect:Clone()
			if cloned:IsA("ParticleEmitter") then
				cloned.Enabled = false
				table.insert(emitters, cloned)
			else
				for _, child in cloned:GetDescendants() do
					if child:IsA("ParticleEmitter") then
						child.Enabled = false
						table.insert(emitters, child)
					end
				end
			end
			cloned.Parent = launch
		end
	end

	if #emitters == 0 then
		launch:Destroy()
		return
	end

	local camera = Workspace.CurrentCamera
	for _, emitter in emitters do
		AlignLaunchParticle(emitter, flightFrame, camera)
		emitter:Emit(1)
	end

	RetireEffectPart(launch)
end

local function SpawnEffectPart(
	FireCFrame: CFrame,
	Module: Instance,
	Phase: EffectPhase,
	PartLifetime: number?,
	UseCarrierCFrame: boolean?
): (BasePart, EmittersPack)
	local part = script.Omega:Clone()
	part.Anchored = true

	part.CFrame = if UseCarrierCFrame then FireCFrame else FireCFrame * CFrame.Angles(math.pi / 2, 0, 0)

	part.Parent = GetEffectParent()
	local compiled = CompileModule(Module)

	local emitters: EmittersPack = {
		Standard = {},
		Trail = {},
		Apex = {},
	}

	local sourceEmitters: { ParticleEmitter }
	local targetEmitters: { ParticleEmitter }
	if Phase == "Standard" then
		sourceEmitters = compiled.Standard
		targetEmitters = emitters.Standard
	elseif Phase == "Trail" then
		sourceEmitters = compiled.Trail
		targetEmitters = emitters.Trail
	else
		sourceEmitters = compiled.Apex
		targetEmitters = emitters.Apex
	end

	for _, emitter in sourceEmitters do
		local cloned = emitter:Clone()
		cloned.Enabled = false
		cloned.Parent = part
		table.insert(targetEmitters, cloned)
	end

	ScheduleDestroy(part, math.max(PartLifetime or 0, EMERGENCY_PART_LIFETIME))

	return part, emitters
end

local function GetTwisterMotion(
	elapsed: number,
	duration: number,
	twister: number,
	seed: number
): (number, number, number, number, number)
	local strength = math.clamp(twister / 20, 0, 1)

	if strength <= 0 then
		return 0, 0, 1, 0, 0
	end

	local alpha = math.clamp(elapsed / math.max(duration, 0.001), 0, 1)

	local chaos = (alpha ^ 1.7) * strength

	local frequency = 1.8 + chaos * 22

	local n = elapsed * frequency

	local x = (
		math.noise(n, seed, 0)
			+ math.noise(n * 2.4, seed + 20, 0) * 0.6
			+ math.noise(n * 5.0, seed + 40, 0) * 0.25
	)
		* 16
		* chaos

	local y = (
		math.noise(n, seed + 100, 0)
			+ math.noise(n * 2.5, seed + 120, 0) * 0.6
			+ math.noise(n * 5.2, seed + 140, 0) * 0.25
	)
		* 16
		* chaos

	local speedNoise = math.noise(elapsed * (3 + chaos * 8), seed + 300, 0)

	local speedMultiplier = 1 + speedNoise * 0.05 * chaos

	speedMultiplier = math.clamp(speedMultiplier, 0.90, 1.10)

	local spinAlpha = math.clamp(alpha / 0.12, 0, 1)

	local rollSpeed = (30 + chaos * 145) * strength * spinAlpha

	return x, y, speedMultiplier, rollSpeed, chaos
end

local function integrate(speed:number,drag:number,dt:number):(number,number)
	if drag<=0 or dt<=0 then return speed,speed end
	local decay=math.exp(-drag*dt)
	return speed*decay,speed*(1-decay)/(drag*dt)
end
local HandleStandard
local HandleApex

local function smokeDeadline(list: { ParticleEmitter }, total: number, offset: number, duration: number): number
	local deadline = 0
	for _, emitter in list do
		if emitter.Rate <= 0 then continue end
		if emitter.Name == "StarEmitt" then
			local window = math.min(STAR_TIME, duration)
			if emitter.Parent and 1 / emitter.Rate <= window then
				deadline = math.max(deadline, window + emitter.Lifetime.Max / math.max(emitter.TimeScale, 0.001))
			end
		elseif IsDelayedEmitter(emitter) then
			local start, finish = GetDelayedEmitterPhaseWindow(emitter, total, offset, duration)
			if start and finish and finish > start then deadline = math.max(deadline, finish) end
		elseif emitter.Enabled then
			return duration
		end
	end
	return deadline
end

local function GetRandomBurstCFrame(source: CFrame, shotRng: Random): CFrame

	return source * CFrame.Angles(0, shotRng:NextNumber(0, math.pi * 2), 0)
		* CFrame.Angles(math.asin(shotRng:NextNumber(-1, 1)), 0, 0)
		* CFrame.Angles(0, 0, shotRng:NextNumber(0, math.pi * 2))
end

local function GetRandomApexCFrame(BurstCFrame: CFrame, Settings, shotRng: Random): CFrame

	local tilt = shotRng:NextNumber(Settings._ApexMinTiltRad, Settings._ApexMaxTiltRad)
	local azimuth = shotRng:NextNumber(0, math.pi * 2)
	local axis = BurstCFrame.LookVector
	local radial = BurstCFrame.RightVector * math.cos(azimuth)
		+ BurstCFrame.UpVector * math.sin(azimuth)
	local direction = axis * math.cos(tilt) + radial * math.sin(tilt)
	local upReference = if math.abs(direction:Dot(axis)) < 0.98 then axis else radial
	local back = -direction.Unit
	local right = upReference:Cross(back).Unit
	local up = back:Cross(right).Unit
	return CFrame.fromMatrix(BurstCFrame.Position, right, up, back)
end

HandleApex = function(
	SourcePart: BasePart,
	Settings,
	Module: Instance,
	TotalDuration: number,
	PhaseOffset: number,
	SoundState: SoundState
)
	local shotRng = SoundState.Rng
	local burstCFrame = GetRandomBurstCFrame(SourcePart.CFrame,shotRng)
	for _ = 1, Settings.ApexCount do
		if #LoopFunctions >= 12000 then break end
		local duration = Settings.ApexTime
		if OmegaSettings.APEX_SPREAD and (Settings.ApexTimeSpread or 0)>0 then
			duration=math.max(.01,duration+shotRng:NextNumber(-.5,.5)*Settings.ApexTimeSpread)
		end
		local effectPart, emitters = SpawnEffectPart(
			GetRandomApexCFrame(burstCFrame, Settings,shotRng),

			Module,
			"Apex",
			math.max(PART_LIFETIME, duration + SmokeLightController.Lifetime + 2),
			true
		)

		local velocity = shotRng:NextNumber(Settings.ApexMinSpeed, Settings.ApexMaxSpeed)

		local elapsed = 0
		local rateUpdateAccumulator = 0
		local smokeRecordingStopped = not SMOKE_ENABLED

		SetEnabled(emitters.Apex, true)

		local smokeLight = SmokeLightController.Attach(
			effectPart,
			emitters.Apex,
			STAR_TIME,
			SMOKE_ENABLED,
			"Apex",
			duration
		)

		ScheduleDelayedEmitters(emitters.Apex, TotalDuration, PhaseOffset, duration)
		local recordUntil = if SMOKE_ENABLED then smokeDeadline(emitters.Apex, TotalDuration, PhaseOffset, duration) else 0

		PlaySoundOnce(effectPart, Module, "Apex", SoundState)

		local shooting: LoopFunction

		shooting = function(_, delta, globalWind, _)
			if not effectPart.Parent then smokeLight:Stop(); return false end
			local dt=math.min(delta, math.max(0,duration-elapsed))
			elapsed+=dt
			rateUpdateAccumulator+=dt

			if rateUpdateAccumulator >= EMITTER_RATE_UPDATE_INTERVAL then
				local rateDelta = rateUpdateAccumulator
				rateUpdateAccumulator = 0
				for _, emitter in emitters.Apex do
					if emitter.Name == "Contrail" then
						local rate = emitter.Rate
						if rate > 0 then
							local nextRate = math.max(rate - 10 * rateDelta, 0)
							emitter.Rate = nextRate
							if nextRate == 0 and not smokeRecordingStopped then
								recordUntil = smokeDeadline(emitters.Apex, TotalDuration, PhaseOffset, duration)
							end
						end
					end
				end
			end

			if not smokeRecordingStopped and elapsed >= recordUntil then
				smokeRecordingStopped = true
				smokeLight:StopSmoke()
			end

			local average
			velocity,average=integrate(velocity,Settings.ApexDrag/10,dt)
			local direction=effectPart.CFrame.LookVector*average+globalWind
			local targetCFrame=effectPart.CFrame+(direction-Vector3.new(0,10,0))*dt
			if elapsed>=duration then
				effectPart.CFrame=targetCFrame
				SetEnabled(emitters.Apex,false)
				smokeLight:Stop()
				RetireEmitters(emitters.Apex)
				RetireEffectPart(effectPart)
				return false
			end
			return true,effectPart,targetCFrame
		end

		table.insert(LoopFunctions, shooting)
	end
end

local function HandleTrail(
	FireCFrame: CFrame,
	Settings,
	Module: Instance,
	TrailTime: number,
	TotalDuration: number,
	SoundState: SoundState
)
	local effectPart, emitters = SpawnEffectPart(
		FireCFrame,
		Module,
		"Trail",
		math.max(PART_LIFETIME, TrailTime + SmokeLightController.Lifetime + 2),
		false
	)

	local shotRng = Random.new(SoundState.Rng:NextInteger(1,1000000000))
	local velocity = shotRng:NextNumber(Settings.MinSpeed, Settings.MaxSpeed)

	local twisterSeed = shotRng:NextNumber(-10000, 10000)

	local twisterStartCFrame = effectPart.CFrame

	local twisterForward = twisterStartCFrame.LookVector

	local twisterRight = twisterStartCFrame.RightVector

	local twisterUp = twisterStartCFrame.UpVector

	TrailTime = math.max(TrailTime, 0)

	local elapsed = 0
	local rateUpdateAccumulator = 0
	local smokeRecordingStopped = not SMOKE_ENABLED
	local twisterSampleAccumulator = TWISTER_HIGH_LOAD_SAMPLE_INTERVAL
	local cachedTwisterX = 0
	local cachedTwisterY = 0
	local cachedSpeedMultiplier = 1
	local cachedRollSpeed = 0

	for _, emitter in emitters.Trail do
		if emitter.Name ~= "StarEmitt" and not IsDelayedEmitter(emitter) then
			emitter.Enabled = Settings.Trail
		end
	end

	ScheduleDelayedEmitters(emitters.Trail, TotalDuration, 0, TrailTime)
	local recordUntil = if SMOKE_ENABLED then smokeDeadline(emitters.Trail, TotalDuration, 0, TrailTime) else 0

	local smokeLight = SmokeLightController.Attach(
		effectPart,
		emitters.Trail,
		STAR_TIME,
		Settings.Trail == true and SMOKE_ENABLED,
		"Initial",
		TrailTime
	)

	PlaySoundOnce(effectPart, Module, "Firing", SoundState)

	local shooting: LoopFunction

	shooting = function(_, delta, globalWind, twisterSampleInterval)
		if not effectPart.Parent then smokeLight:Stop(); return false end
		delta=math.min(delta,math.max(0,TrailTime-elapsed))
		elapsed+=delta
		rateUpdateAccumulator+=delta

		if rateUpdateAccumulator >= EMITTER_RATE_UPDATE_INTERVAL then
			local rateDelta = rateUpdateAccumulator
			rateUpdateAccumulator = 0
			for _, emitter in emitters.Trail do
				if emitter.Name == "Contrail" then
					local rate = emitter.Rate
					if rate > 0 then
						local nextRate = math.max(rate - rateDelta, 0)
						emitter.Rate = nextRate
						if nextRate == 0 and not smokeRecordingStopped then
							recordUntil = smokeDeadline(emitters.Trail, TotalDuration, 0, TrailTime)
						end
					end
				end
			end
		end

		if not smokeRecordingStopped and elapsed >= recordUntil then
			smokeRecordingStopped = true
			smokeLight:StopSmoke()
		end

		local average
		velocity,average=integrate(velocity,Settings.Drag/100,delta)
		local targetCFrame: CFrame

		local twister = Settings.Twister or 0

		if twister <= 0 then
			local direction = effectPart.CFrame.LookVector * average + globalWind
			targetCFrame = effectPart.CFrame + (direction - Vector3.new(0, 15, 0)) * delta

		else
			twisterSampleAccumulator += delta
			if twisterSampleInterval == 0 or twisterSampleAccumulator >= twisterSampleInterval then
				cachedTwisterX, cachedTwisterY, cachedSpeedMultiplier, cachedRollSpeed =
					GetTwisterMotion(elapsed, TrailTime, twister, twisterSeed)
				twisterSampleAccumulator = 0
			end

			local flightVector = twisterForward + twisterRight * cachedTwisterX + twisterUp * cachedTwisterY

			local flightDirection

			if flightVector.Magnitude > 0.001 then
				flightDirection = flightVector.Unit
			else
				flightDirection = twisterForward
			end

			local currentSpeed = average * cachedSpeedMultiplier

			local movement = flightDirection * currentSpeed + globalWind - Vector3.new(0, 15, 0)

			local newPosition = effectPart.Position + movement * delta

			local roll = cachedRollSpeed * elapsed
			targetCFrame = CFrame.lookAt(newPosition, newPosition + flightDirection) * CFrame.Angles(0, 0, roll)

		end
		if elapsed >= TrailTime then
			effectPart.CFrame=targetCFrame
			SetEnabled(emitters.Trail, false)
			smokeLight:Stop()
			RetireEmitters(emitters.Trail)
			RetireEffectPart(effectPart)

			if Settings.OnApex and Settings.Standard then
				HandleStandard(effectPart.CFrame, Settings, Module, TotalDuration, TrailTime, SoundState)
			end

			if Settings.Apex then
				HandleApex(effectPart, Settings, Module, TotalDuration, TrailTime, SoundState)
			end

			return false
		end

		return true,effectPart,targetCFrame
	end

	table.insert(LoopFunctions, shooting)
end

HandleStandard = function(
	FireCFrame: CFrame,
	Settings,
	Module: Instance,
	TotalDuration: number?,
	PhaseOffset: number?,
	SoundState: SoundState
)
	local effectPart
	local emitters
	local useCarrierCFrame = Settings.OnApex == true

	if Settings.TopBottom == Enum.TopBottom.Top then
		local height = Settings.OnApex and 0 or Settings.Height
		local standardCFrame = FireCFrame * CFrame.new(0, height, 0)
		if Settings.OnApex then

			standardCFrame = GetRandomApexCFrame(GetRandomBurstCFrame(standardCFrame,SoundState.Rng), Settings,SoundState.Rng)
		end

		effectPart, emitters = SpawnEffectPart(
			standardCFrame,
			Module,
			"Standard",
			nil,
			useCarrierCFrame
		)
	else
		effectPart, emitters = SpawnEffectPart(
			FireCFrame, Module, "Standard", nil,
			useCarrierCFrame
		)

	end

	SetEnabled(emitters.Standard, true)

	ScheduleDelayedEmitters(emitters.Standard, TotalDuration or Settings.FireTime, PhaseOffset or 0, Settings.FireTime)

	PlaySoundOnce(effectPart, Module, "Standard", SoundState)

	task.delay(Settings.FireTime, function()
		if effectPart.Parent then
			SetEnabled(emitters.Standard, false)
			RetireEmitters(emitters.Standard)
			RetireEffectPart(effectPart)
		end
	end)
end

local lastOverload = -math.huge
local function fire(FireCFrame: CFrame, NewSettings: Instance, seed: number?)
	if controllerDestroyed or not FireCFrame then
		return
	end

	local settings = GetSettings(NewSettings)
	local shotRng=Random.new(seed or RNG:NextInteger(1,1000000000))
	local reserved=math.max(1,settings.Count or 1)*(1+(settings.Apex and settings.ApexCount or 0))
	if #LoopFunctions+reserved>12000 or #cleanupHeap>32000 then
		if os.clock()-lastOverload>2 then
			lastOverload=os.clock()
			warn("[Omega FWS] Client capacity reached")
		end
		return
	end

	local module = NewSettings

	local soundState: SoundState = {Rng=shotRng}

	local hasGroundEffect = settings.Standard and not settings.OnApex
	local hasProjectiles = (settings.Trail or settings.Apex) and settings.Count >= 1
	if hasGroundEffect or hasProjectiles then
		SpawnLaunch(FireCFrame, FireCFrame * CFrame.Angles(math.pi / 2, 0, 0))
	end

	if not (settings.Apex or settings.Trail) then
		if settings.Standard and not settings.OnApex then
			HandleStandard(FireCFrame, settings, module, settings.FireTime, 0, soundState)
		end

		return
	end

	local shots: { ShotPlan } = {}

	local totalDuration = settings.Standard and not settings.OnApex and settings.FireTime or 0

	for _ = 1, settings.Count do

		local tiltX = shotRng:NextNumber(settings._MinTiltRad, settings._MaxTiltRad)
		local tiltZ = shotRng:NextNumber(settings._MinTiltRad, settings._MaxTiltRad)

		local trailTime = math.max(shotRng:NextNumber(settings._TrailTimeMin, settings._TrailTimeMax), 0)

		local shotDuration = trailTime + GetPostTrailDuration(settings)

		totalDuration = math.max(totalDuration, shotDuration)

		table.insert(shots, {
			CFrame = FireCFrame * CFrame.Angles(tiltX, 0, tiltZ),

			TrailTime = trailTime,

			TotalDuration = shotDuration,
		})
	end

	if settings.Standard and not settings.OnApex then
		HandleStandard(FireCFrame, settings, module, totalDuration, 0, soundState)
	end

	for _, shot in shots do
		HandleTrail(shot.CFrame, settings, module, shot.TrailTime, shot.TotalDuration, soundState)
	end
end
local function stopAll()
	table.clear(LoopFunctions)
	table.clear(bulkMoveParts)
	table.clear(bulkMoveCFrames)
	while oldestLight do releaseLight(oldestLight) end
	while #activeSmoke>0 do releaseSmoke(activeSmoke[#activeSmoke]) end
	table.clear(active)
	for _,entry in cleanupHeap do entry.instance:Destroy() end
	table.clear(cleanupByInstance)
	table.clear(cleanupHeap)
	table.clear(windParts)
	table.clear(windFrames)
	renderFolder:ClearAllChildren()
end

return {Fire=fire,Stop=stopAll}
