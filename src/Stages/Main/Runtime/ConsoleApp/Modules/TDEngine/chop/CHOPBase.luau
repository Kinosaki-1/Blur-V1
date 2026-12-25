--!native
--[[ visual engine CHOP (audio/LFO/math channel) operator module : CHOPBase , outputs live numbers that drive visual parameters ]]
local CHOPBase = {}

function CHOPBase.new(channels, sampleRate)
	local outCh, order = {}, {}
	for k, v in pairs(channels) do
		if type(v) == 'number' then outCh[k] = {v} elseif type(v) == 'table' then outCh[k] = v end
		table.insert(order, k)
	end
	table.sort(order)
	return {channels = outCh, order = order, sampleRate = sampleRate or 60}
end

function CHOPBase.first(chop, name)
	if not chop or not chop.channels then return 0 end
	if name and chop.channels[name] then return chop.channels[name][1] or 0 end
	local k = chop.order[1]
	return (k and chop.channels[k] and chop.channels[k][1]) or 0
end

function CHOPBase.biquadStep(state, x, fType, cutoffHz, q, gainDb, sr)
	local fs = math.max(10, sr or 60)
	local fc = math.clamp(cutoffHz, 0.5, fs * 0.45)
	local w0 = 2 * math.pi * fc / fs
	local cosW, sinW = math.cos(w0), math.sin(w0)
	local alpha = sinW / (2 * math.max(0.1, q or 0.707))
	local A = 10 ^ ((gainDb or 0) / 40)
	local b0, b1, b2, a0, a1, a2
	if fType == 'highpass' then b0,b1,b2,a0,a1,a2 = (1+cosW)*0.5,-(1+cosW),(1+cosW)*0.5, 1+alpha,-2*cosW,1-alpha
	elseif fType == 'bandpass' then b0,b1,b2,a0,a1,a2 = alpha,0,-alpha, 1+alpha,-2*cosW,1-alpha
	elseif fType == 'notch' then b0,b1,b2,a0,a1,a2 = 1,-2*cosW,1, 1+alpha,-2*cosW,1-alpha
	elseif fType == 'peaking' then b0,b1,b2,a0,a1,a2 = 1+alpha*A,-2*cosW,1-alpha*A, 1+alpha/A,-2*cosW,1-alpha/A
	else b0,b1,b2,a0,a1,a2 = (1-cosW)*0.5,1-cosW,(1-cosW)*0.5, 1+alpha,-2*cosW,1-alpha end
	local inv = 1 / math.max(1e-6, a0)
	local x1, x2, y1, y2 = state.x1 or 0, state.x2 or 0, state.y1 or 0, state.y2 or 0
	local y = (b0*inv)*x + (b1*inv)*x1 + (b2*inv)*x2 - (a1*inv)*y1 - (a2*inv)*y2
	state.x2, state.x1, state.y2, state.y1 = x1, x, y1, y
	return y
end
return CHOPBase
