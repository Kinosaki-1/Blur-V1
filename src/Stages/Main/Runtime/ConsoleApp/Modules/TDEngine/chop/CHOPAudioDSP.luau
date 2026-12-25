--!native
--[[ visual engine CHOP (audio/LFO/math channel) operator module : CHOPAudioDSP , outputs live numbers that drive visual parameters ]]
local TDCore = require(script.Parent.Parent.TDCore)
local CHOPBase = require(script.Parent.CHOPBase)
local newCh, firstVal = CHOPBase.new, CHOPBase.first
local CHOPAudioDSP = {}

TDCore.registerOperator('CHOP', 'audioanalyzer', {
	defaults = {analyzer = nil, gain = 1.0, bins = 48},
	cook = function(op, ctx)
		local az = op:par('analyzer', nil) or (ctx.network and ctx.network.blurAudioAnalyzer)
		local gain = op:par('gain', 1.0)
		local nBins = math.clamp(math.floor(op:par('bins', 48)), 8, 256)
		local spec = table.create(nBins, 0)
		local rms, peak = 0, 0
		if ctx.network and ctx.network.blurAudioSnapshot then
			local snap = ctx.network.blurAudioSnapshot
			rms = math.clamp((snap.rms or 0) * gain, 0, 2)
			peak = math.clamp((snap.peak or 0) * gain, 0, 2)
			local raw = snap.spectrum
			if type(raw) == 'table' and #raw > 0 then
				local srcLen = #raw
				for i = 1, nBins do
					local idx = math.clamp(math.floor((((i-1)/math.max(1,nBins-1))^2.2)*(srcLen-1))+1, 1, srcLen)
					spec[i] = math.clamp((raw[idx] or 0) * gain, 0, 1.5)
				end
			end
		elseif az and typeof(az) == 'Instance' and az:IsA('AudioAnalyzer') then
			rms = math.clamp((az.RmsLevel or 0) * gain, 0, 2)
			peak = math.clamp((az.PeakLevel or 0) * gain, 0, 2)
			local ok, raw = pcall(function() return az:GetSpectrum() end)
			if ok and type(raw) == 'table' and #raw > 0 then
				local srcLen = #raw
				for i = 1, nBins do
					local idx = math.clamp(math.floor((((i-1)/math.max(1,nBins-1))^2.2)*(srcLen-1))+1, 1, srcLen)
					spec[i] = math.clamp((raw[idx] or 0) * gain, 0, 1.5)
				end
			end
		elseif ctx.network and ctx.network.blurAudioLevels then
			local lv = ctx.network.blurAudioLevels
			local sub, mid, pk = tonumber(lv.sub) or 0, tonumber(lv.mid) or 0, tonumber(lv.peak) or 0
			rms, peak = math.max(sub, mid) * gain, pk * gain
			for i = 1, nBins do
				local u = (i - 1) / math.max(1, nBins - 1)
				local bandV = (u < 0.25) and sub or (u < 0.65 and mid or pk * 0.7)
				spec[i] = math.clamp(bandV * (0.7 + 0.3 * math.sin(u * 14 + ctx.time * 8)) * gain, 0, 1.5)
			end
		end

		if rms < 0.01 and peak < 0.01 then
			local kickPulse = (1 - ctx.beatFrac) ^ 3
			rms = kickPulse * 0.55
			peak = kickPulse * 0.75
			for i = 1, nBins do
				local u = (i - 1) / math.max(1, nBins - 1)
				spec[i] = math.clamp((kickPulse * (1 - u * 0.7) + 0.2 * math.sin(u * 12 + ctx.time * 5)) * 0.6, 0, 1)
			end
		end
		return newCh({rms = {rms}, peak = {peak}, spectrum = spec}, 60)
	end,
})
TDCore.registerOperator('CHOP', 'audiospectrum', {defaults = {analyzer = nil, gain = 1.0, bins = 48}, cook = function(op, ctx) return TDCore.getOperatorDef('CHOP', 'audioanalyzer').cook(op, ctx) end})

TDCore.registerOperator('CHOP', 'audioanalysis', {
	defaults = {lowGain = 1.8, midGain = 2.2, highGain = 2.6, kickThreshold = 1.35, snareThreshold = 1.45, smooth = 0.18},
	cook = function(op, ctx)
		local inp = op:getInput(1)
		if not inp then inp = TDCore.getOperatorDef('CHOP', 'audioanalyzer').cook(op, ctx) end
		local spec = inp and inp.channels and inp.channels.spectrum
		local rms = firstVal(inp, 'rms')
		local low, mid, high = 0, 0, 0
		if type(spec) == 'table' and #spec >= 8 then
			local n = #spec; local lEnd, mEnd = math.max(1, math.floor(n*0.16)), math.max(2, math.floor(n*0.55))
			for i = 1, lEnd do low += spec[i] end; low /= lEnd
			for i = lEnd+1, mEnd do mid += spec[i] end; mid /= math.max(1, mEnd-lEnd)
			for i = mEnd+1, n do high += spec[i] end; high /= math.max(1, n-mEnd)
		else low, mid, high = rms, rms*0.7, rms*0.4 end
		low = math.clamp(low * op:par('lowGain', 1.8), 0, 1)
		mid = math.clamp(mid * op:par('midGain', 2.2), 0, 1)
		high = math.clamp(high * op:par('highGain', 2.6), 0, 1)
		local st = op.state; local alpha = math.clamp(ctx.dt * 4.5, 0.02, 0.5)
		st.avgLow = (st.avgLow or low)*(1-alpha) + low*alpha; st.avgMid = (st.avgMid or mid)*(1-alpha) + mid*alpha
		local kickRaw = (low > math.max(0.08, st.avgLow * op:par('kickThreshold', 1.35))) and 1 or 0
		local snareRaw = (mid > math.max(0.08, st.avgMid * op:par('snareThreshold', 1.45))) and 1 or 0
		local decay = math.exp(-ctx.dt / math.max(0.02, op:par('smooth', 0.18)))
		st.kickEnv = math.max(kickRaw, (st.kickEnv or 0) * decay)
		st.snareEnv = math.max(snareRaw, (st.snareEnv or 0) * decay)
		return newCh({low=low, mid=mid, high=high, rms=rms, kick=st.kickEnv, snare=st.snareEnv, rhythm=math.clamp(st.kickEnv*0.65+st.snareEnv*0.35, 0, 1)}, 60)
	end,
})

TDCore.registerOperator('CHOP', 'audiofilter', {
	defaults = {type = 'lowpass', cutoff = 12, q = 0.707},
	cook = function(op)
		local inp = op:getInput(1); if not inp then return newCh({chan1 = 0}, 60) end
		local ft, fc, q = op:par('type','lowpass'), op:par('cutoff',12), op:par('q',0.707); op.state.f = op.state.f or {}
		local out = {}
		for _, ch in ipairs(inp.order) do
			op.state.f[ch] = op.state.f[ch] or {}
			local src, dst = inp.channels[ch], table.create(#inp.channels[ch], 0)
			for i, s in ipairs(src) do dst[i] = CHOPBase.biquadStep(op.state.f[ch], s, ft, fc, q, 0, inp.sampleRate) end
			out[ch] = dst
		end
		return newCh(out, inp.sampleRate)
	end,
})
TDCore.registerOperator('CHOP', 'audiobandeq', {
	defaults = {lowGain=1, midGain=1, highGain=1},
	cook = function(op)
		local inp = op:getInput(1); if not inp then return newCh({chan1=0},60) end
		local lg, mg, hg = op:par('lowGain',1), op:par('midGain',1), op:par('highGain',1)
		if inp.channels.spectrum then
			local sp, n = inp.channels.spectrum, #inp.channels.spectrum; local out = table.create(n, 0)
			for i = 1, n do local f = i/n; out[i] = sp[i] * ((f<0.2) and lg or (f<0.6 and mg or hg)) end
			return newCh({spectrum = out}, inp.sampleRate)
		end
		return inp
	end,
})
TDCore.registerOperator('CHOP', 'audioparaeq', {
	defaults = {freq=10, q=1.4, gainDb=6},
	cook = function(op)
		local inp = op:getInput(1); if not inp then return newCh({chan1=0},60) end
		local fc, q, gDb = op:par('freq',10), op:par('q',1.4), op:par('gainDb',6); op.state.f = op.state.f or {}
		local out = {}
		for _, ch in ipairs(inp.order) do
			op.state.f[ch] = op.state.f[ch] or {}; local src, dst = inp.channels[ch], table.create(#inp.channels[ch], 0)
			for i, s in ipairs(src) do dst[i] = CHOPBase.biquadStep(op.state.f[ch], s, 'peaking', fc, q, gDb, inp.sampleRate) end
			out[ch] = dst
		end
		return newCh(out, inp.sampleRate)
	end,
})
TDCore.registerOperator('CHOP', 'audiodynamics', {
	defaults = {threshold=0.6, ratio=4, gate=0.02},
	cook = function(op)
		local inp = op:getInput(1); if not inp then return newCh({chan1=0},60) end
		local thr, ratio, gate, out = op:par('threshold',0.6), math.max(1,op:par('ratio',4)), op:par('gate',0.02), {}
		for _, ch in ipairs(inp.order) do
			local src, dst = inp.channels[ch], table.create(#inp.channels[ch], 0)
			for i, s in ipairs(src) do local a, sn = math.abs(s), (s>=0) and 1 or -1; if a < gate then a=0 elseif a > thr then a = thr + (a-thr)/ratio end; dst[i] = a*sn end
			out[ch] = dst
		end
		return newCh(out, inp.sampleRate)
	end,
})
TDCore.registerOperator('CHOP', 'envelope', {
	defaults = {attack=0.02, release=0.15},
	cook = function(op, ctx)
		local inp = op:getInput(1); if not inp then return newCh({env=0},60) end
		local atk, rel = 1-math.exp(-ctx.dt/math.max(0.001,op:par('attack',0.02))), 1-math.exp(-ctx.dt/math.max(0.001,op:par('release',0.15)))
		op.state.env = op.state.env or {}; local out = {}
		for _, ch in ipairs(inp.order) do
			local a, p = math.abs(inp.channels[ch][1] or 0), op.state.env[ch] or 0
			local nxt = p + (a-p)*((a>p) and atk or rel); op.state.env[ch] = nxt; out[ch] = {nxt}
		end
		return newCh(out, 60)
	end,
})
TDCore.registerOperator('CHOP', 'laser', {
	defaults = {scale=0.1, samples=12},
	cook = function(op)
		local m = op:getInput(1); local n = math.clamp(math.floor(op:par('samples',12)),2,128)
		local xs, ys, rs, gs, bs = table.create(n,0), table.create(n,0), table.create(n,1), table.create(n,1), table.create(n,1)
		if m and m.positions and #m.positions > 0 then
			local sc, pL = op:par('scale',0.1), #m.positions
			for i = 1, n do local p = m.positions[math.clamp(math.floor(((i-1)/math.max(1,n-1))*(pL-1))+1,1,pL)]; xs[i]=math.clamp(p[1]*sc,-1,1); ys[i]=math.clamp(p[2]*sc,-1,1) end
		end
		return newCh({x=xs, y=ys, r=rs, g=gs, b=bs}, 60)
	end,
})
return CHOPAudioDSP
