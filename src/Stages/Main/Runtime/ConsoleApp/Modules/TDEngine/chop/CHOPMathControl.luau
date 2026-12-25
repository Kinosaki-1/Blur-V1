--!native
--[[ visual engine CHOP (audio/LFO/math channel) operator module : CHOPMathControl , outputs live numbers that drive visual parameters ]]
local TDCore = require(script.Parent.Parent.TDCore)
local CHOPBase = require(script.Parent.CHOPBase)
local newCh, firstVal = CHOPBase.new, CHOPBase.first
local CHOPMathControl = {}

TDCore.registerOperator('CHOP', 'math', {
	defaults = {preAdd=0, mult=1, postAdd=0, fromMin=0, fromMax=1, toMin=0, toMax=1, useRange=false, combine='add'},
	cook = function(op)
		local a, b = op:getInput(1), op:getInput(2); if not a then return newCh({chan1=0}) end
		local pA, mul, poA, uR = op:par('preAdd',0), op:par('mult',1), op:par('postAdd',0), op:par('useRange',false)
		local f0, f1, t0, t1, comb = op:par('fromMin',0), op:par('fromMax',1), op:par('toMin',0), op:par('toMax',1), op:par('combine','add')
		local span, out = (f1~=f0) and (f1-f0) or 1, {}
		for _, ch in ipairs(a.order) do
			local src, bv = a.channels[ch], b and firstVal(b, ch) or 0; local dst = table.create(#src, 0)
			for i, v in ipairs(src) do
				if b then
					if comb=='add' then v+=bv elseif comb=='sub' then v-=bv elseif comb=='mult' then v*=bv
					elseif comb=='div' then v=(math.abs(bv)>1e-6) and (v/bv) or 0 elseif comb=='min' then v=math.min(v,bv)
					elseif comb=='max' then v=math.max(v,bv) elseif comb=='avg' then v=(v+bv)*0.5 end
				end
				v = (v+pA)*mul + poA; if uR then v = t0 + ((v-f0)/span)*(t1-t0) end; dst[i] = v
			end
			out[ch] = dst
		end
		return newCh(out, a.sampleRate)
	end,
})
TDCore.registerOperator('CHOP', 'function', {
	defaults = {func='sin', exponent=2},
	cook = function(op)
		local inp = op:getInput(1); if not inp then return newCh({chan1=0}) end
		local fn, exp, out = op:par('func','sin'), op:par('exponent',2), {}
		for _, ch in ipairs(inp.order) do
			local src, dst = inp.channels[ch], table.create(#inp.channels[ch], 0)
			for i, v in ipairs(src) do
				if fn=='sin' then dst[i]=math.sin(v) elseif fn=='cos' then dst[i]=math.cos(v) elseif fn=='abs' then dst[i]=math.abs(v)
				elseif fn=='sqrt' then dst[i]=math.sqrt(math.max(0,v)) elseif fn=='pow' then dst[i]=v^exp elseif fn=='log' then dst[i]=math.log(math.max(1e-6,v)) else dst[i]=v end
			end
			out[ch] = dst
		end
		return newCh(out, inp.sampleRate)
	end,
})
TDCore.registerOperator('CHOP', 'angle', {defaults = {mode='degToRad'}, cook = function(op) local inp=op:getInput(1); if not inp then return newCh({angle=0}) end; local m=op:par('mode','degToRad'); if m=='vecToAngle' then return newCh({angle=math.deg(math.atan2(firstVal(inp,'y'),firstVal(inp,'x')))},60) end; local out={}; for _,ch in ipairs(inp.order) do local v=inp.channels[ch][1] or 0; out[ch]={(m=='radToDeg') and math.deg(v) or math.rad(v)} end; return newCh(out,60) end})
TDCore.registerOperator('CHOP', 'expression', {defaults = {fn=nil}, cook = function(op, ctx) local fn=op:par('fn',nil); local v=firstVal(op:getInput(1)); if type(fn)~='function' then return newCh({chan1=v},60) end; local ok,res=pcall(fn,v,ctx); return newCh({chan1=(ok and tonumber(res)) or v},60) end})
TDCore.registerOperator('CHOP', 'logic', {
	defaults = {op='and', threshold=0.5, invert=false},
	cook = function(op)
		local thr, mode, inv, vals = op:par('threshold',0.5), op:par('op','and'), op:par('invert',false), {}
		for i = 1, 8 do local c = op:getInput(i); if c then table.insert(vals, firstVal(c) >= thr) end end
		local res = false
		if #vals > 0 then
			if mode=='not' then res = not vals[1]
			elseif mode=='or' or mode=='nor' then for _,b in ipairs(vals) do if b then res=true; break end end; if mode=='nor' then res=not res end
			elseif mode=='xor' then local cnt=0; for _,b in ipairs(vals) do if b then cnt+=1 end end; res=(cnt%2==1)
			else res=true; for _,b in ipairs(vals) do if not b then res=false; break end end; if mode=='nand' then res=not res end end
		end
		if inv then res = not res end
		return newCh({logic = res and 1 or 0}, 60)
	end,
})
TDCore.registerOperator('CHOP', 'limit', {
	defaults = {type='clamp', min=0, max=1, quantizeStep=0},
	cook = function(op)
		local inp = op:getInput(1); if not inp then return newCh({chan1=0}) end
		local lt, lo, hi, q, out = op:par('type','clamp'), op:par('min',0), op:par('max',1), op:par('quantizeStep',0), {}
		local span = math.max(1e-6, hi-lo)
		for _, ch in ipairs(inp.order) do
			local v = inp.channels[ch][1] or 0
			if lt=='loop' then v = lo + ((v-lo)%span) elseif lt=='zigzag' then local p=((v-lo)/span)%2; v=lo+((p<=1) and p or (2-p))*span else v=math.clamp(v,lo,hi) end
			if q > 0 then v = math.floor(v/q+0.5)*q end; out[ch] = {v}
		end
		return newCh(out, 60)
	end,
})
TDCore.registerOperator('CHOP', 'lag', {
	defaults = {lagUp=0.05, lagDown=0.25},
	cook = function(op, ctx)
		local inp = op:getInput(1); if not inp then return newCh({chan1=0}) end
		local lu, ld = math.max(0.001, op:par('lagUp',0.05)), math.max(0.001, op:par('lagDown',0.25)); op.state.mem = op.state.mem or {}; local out = {}
		for _, ch in ipairs(inp.order) do
			local t = inp.channels[ch][1] or 0; local p = op.state.mem[ch]; if p==nil then p=t end
			local nxt = p + (t-p)*(1-math.exp(-ctx.dt/((t>p) and lu or ld))); op.state.mem[ch] = nxt; out[ch] = {nxt}
		end
		return newCh(out, 60)
	end,
})
TDCore.registerOperator('CHOP', 'filter', {
	defaults = {width=8},
	cook = function(op)
		local inp = op:getInput(1); if not inp then return newCh({chan1=0}) end
		local w = math.clamp(math.floor(op:par('width',8)),1,64); op.state.h = op.state.h or {}; local out = {}
		for _, ch in ipairs(inp.order) do
			local h = op.state.h[ch] or {}; op.state.h[ch] = h; table.insert(h, inp.channels[ch][1] or 0); while #h > w do table.remove(h,1) end
			local s = 0; for _, v in ipairs(h) do s += v end; out[ch] = {s / #h}
		end
		return newCh(out, 60)
	end,
})
TDCore.registerOperator('CHOP', 'spring', {
	defaults = {springConst=40, damping=6, mass=1},
	cook = function(op, ctx)
		local inp = op:getInput(1); if not inp then return newCh({chan1=0}) end
		local k, c, m = op:par('springConst',40), op:par('damping',6), math.max(0.01, op:par('mass',1))
		op.state.p, op.state.v = op.state.p or {}, op.state.v or {}; local out = {}
		for _, ch in ipairs(inp.order) do
			local tgt = inp.channels[ch][1] or 0; local x, v = op.state.p[ch] or tgt, op.state.v[ch] or 0
			v += ((k*(tgt-x)-c*v)/m)*ctx.dt; x += v*ctx.dt; op.state.p[ch], op.state.v[ch] = x, v; out[ch] = {x}
		end
		return newCh(out, 60)
	end,
})
TDCore.registerOperator('CHOP', 'speed', {defaults = {min=0, max=360, limitType='loop', reset=false}, cook = function(op, ctx) if op:par('reset',false) then op.state.acc=0; op.params.reset=false end; local acc=(op.state.acc or 0)+firstVal(op:getInput(1))*ctx.dt; local lo,hi,lt=op:par('min',0),op:par('max',360),op:par('limitType','loop'); if lt=='loop' and hi>lo then acc=lo+((acc-lo)%(hi-lo)) elseif lt=='clamp' then acc=math.clamp(acc,lo,hi) end; op.state.acc=acc; return newCh({chan1=acc},60) end})
TDCore.registerOperator('CHOP', 'slope', {defaults = {}, cook = function(op, ctx) local inp=op:getInput(1); if not inp then return newCh({slope=0}) end; op.state.p=op.state.p or {}; local out={}; for _,ch in ipairs(inp.order) do local cur=inp.channels[ch][1] or 0; local p=op.state.p[ch] or cur; op.state.p[ch]=cur; out[ch]={(cur-p)/math.max(0.001,ctx.dt)} end; return newCh(out,60) end})
TDCore.registerOperator('CHOP', 'trigger', {
	defaults = {threshold=0.5, attack=0.04, decay=0.15, sustain=0.4, release=0.3, peak=1},
	cook = function(op, ctx)
		local high, st = firstVal(op:getInput(1)) >= op:par('threshold',0.5), op.state
		if high and not st.wasHigh then st.stage='attack'; st.t=0 elseif not high and st.wasHigh and st.stage~='idle' then st.stage='release'; st.rs=st.val or 0; st.t=0 end
		st.wasHigh, st.stage, st.t = high, st.stage or 'idle', (st.t or 0) + ctx.dt
		local atk, dec, sus, rel, pk, v = math.max(0.001,op:par('attack',0.04)), math.max(0.001,op:par('decay',0.15)), op:par('sustain',0.4), math.max(0.001,op:par('release',0.3)), op:par('peak',1), st.val or 0
		if st.stage=='attack' then local f=math.clamp(st.t/atk,0,1); v=f*pk; if f>=1 then st.stage='decay'; st.t=0 end
		elseif st.stage=='decay' then local f=math.clamp(st.t/dec,0,1); v=pk+(sus-pk)*f; if f>=1 then st.stage='sustain' end
		elseif st.stage=='sustain' then v=sus
		elseif st.stage=='release' then local f=math.clamp(st.t/rel,0,1); v=(st.rs or 0)*(1-f); if f>=1 then st.stage='idle'; v=0 end
		else v=0 end
		st.val = v; return newCh({trigger=v}, 60)
	end,
})
TDCore.registerOperator('CHOP', 'count', {defaults = {threshold=0.5, min=0, max=7, loop=true, reset=false}, cook = function(op) if op:par('reset',false) then op.state.c=op:par('min',0); op.params.reset=false end; local h=firstVal(op:getInput(1))>=op:par('threshold',0.5); local c=op.state.c or op:par('min',0); if h and not op.state.ph then c+=1; local lo,hi=op:par('min',0),op:par('max',7); if c>hi then c=op:par('loop',true) and lo or hi end end; op.state.ph,op.state.c=h,c; return newCh({count=c},60) end})
TDCore.registerOperator('CHOP', 'hold', {defaults = {threshold=0.5}, cook = function(op) local d,tr=op:getInput(1),op:getInput(2); if (tr==nil or firstVal(tr)>=op:par('threshold',0.5)) and d then op.state.h=d end; return op.state.h or d or newCh({chan1=0}) end})
TDCore.registerOperator('CHOP', 'analyze', {defaults = {functionType='average'}, cook = function(op) local inp=op:getInput(1); if not inp then return newCh({chan1=0}) end; local fn,out=op:par('functionType','average'),{}; for _,ch in ipairs(inp.order) do local a=inp.channels[ch]; local n=math.max(1,#a); local r=(fn=='min') and math.huge or ((fn=='max') and -math.huge or 0); for _,v in ipairs(a) do if fn=='min' then r=math.min(r,v) elseif fn=='max' then r=math.max(r,v) elseif fn=='rms' then r+=v*v else r+=v end end; if fn=='average' then r/=n elseif fn=='rms' then r=math.sqrt(r/n) end; out[ch]={r} end; return newCh(out,60) end})
TDCore.registerOperator('CHOP', 'delay', {defaults = {frames=10}, cook = function(op) local inp=op:getInput(1); local d=math.clamp(math.floor(op:par('frames',10)),1,180); local q=op.state.q or {}; op.state.q=q; if inp then table.insert(q,inp) end; while #q>d+1 do table.remove(q,1) end; return q[1] or inp or newCh({chan1=0}) end})
TDCore.registerOperator('CHOP', 'trail', {defaults = {length=64}, cook = function(op) local inp=op:getInput(1); if not inp then return newCh({chan1=0}) end; local len=math.clamp(math.floor(op:par('length',64)),2,512); op.state.b=op.state.b or {}; local out={}; for _,ch in ipairs(inp.order) do local a=op.state.b[ch] or {}; op.state.b[ch]=a; table.insert(a,inp.channels[ch][1] or 0); while #a>len do table.remove(a,1) end; out[ch]=table.clone(a) end; return newCh(out,60) end})
TDCore.registerOperator('CHOP', 'feedback', {isFeedback=true, defaults={targetOp=nil}, cook=function(op) if not op.state.postLatch then op.state.postLatch=function(s) local r=s:par('targetOp',nil); local t=(type(r)=='string') and s.network:findOp(r) or r; if t and t.lastOutput then s.state.m=t.lastOutput end end end; return op.state.m or op:getInput(1) or newCh({chan1=0}) end})
TDCore.registerOperator('CHOP', 'override', {defaults={}, cook=function(op) op.state.p=op.state.p or {}; for i=1,8 do local c=op:getInput(i); if c then local v=firstVal(c); if op.state.p[i]~=nil and math.abs(v-op.state.p[i])>1e-5 then op.state.w=c end; op.state.p[i]=v end end; return op.state.w or op:getInput(1) or newCh({chan1=0}) end})
TDCore.registerOperator('CHOP', 'fan', {defaults={channels=4}, cook=function(op) local idx=math.floor(firstVal(op:getInput(1))); local n,out=math.clamp(math.floor(op:par('channels',4)),1,32),{}; for i=0,n-1 do out['chan'..(i+1)]={(idx==i) and 1 or 0} end; return newCh(out,60) end})
TDCore.registerOperator('CHOP', 'inversekin', {defaults={l1=5,l2=5}, cook=function(op) local inp=op:getInput(1); local tx,ty,l1,l2=firstVal(inp,'tx'),firstVal(inp,'ty'),math.max(0.1,op:par('l1',5)),math.max(0.1,op:par('l2',5)); local d=math.clamp(math.sqrt(tx*tx+ty*ty),math.abs(l1-l2)+0.01,l1+l2-0.01); local cA=math.clamp((l1*l1+d*d-l2*l2)/(2*l1*d),-1,1); local cB=math.clamp((l1*l1+l2*l2-d*d)/(2*l1*l2),-1,1); return newCh({joint1=math.deg(math.atan2(ty,tx)-math.acos(cA)),joint2=math.deg(math.pi-math.acos(cB))},60) end})
TDCore.registerOperator('CHOP', 'transform', {defaults={tx=0,ty=0,tz=0,rx=0,ry=0,rz=0,sx=1,sy=1,sz=1}, cook=function(op) return newCh({tx=op:par('tx',0),ty=op:par('ty',0),tz=op:par('tz',0),rx=op:par('rx',0),ry=op:par('ry',0),rz=op:par('rz',0),sx=op:par('sx',1),sy=op:par('sy',1),sz=op:par('sz',1)},60) end})
TDCore.registerOperator('CHOP', 'transformxyz', {defaults={}, cook=function(op,ctx) return TDCore.getOperatorDef('CHOP','transform').cook(op,ctx) end})
for _, aux in ipairs({'event', 'interpolate', 'inversecurve', 'bulletsolver'}) do TDCore.registerOperator('CHOP', aux, {defaults={}, cook=function(op) return op:getInput(1) or newCh({chan1=0}) end}) end
return CHOPMathControl
