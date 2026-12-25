--!native
--[[ visual engine CHOP (audio/LFO/math channel) operator module : CHOPGenerators , outputs live numbers that drive visual parameters ]]
local TDCore = require(script.Parent.Parent.TDCore)
local CHOPBase = require(script.Parent.CHOPBase)
local newCh = CHOPBase.new
local CHOPGenerators = {}

TDCore.registerOperator('CHOP', 'constant', {defaults = {channels = {chan1 = 0}}, cook = function(op) return newCh(op:par('channels', {chan1 = 0}), 60) end})
TDCore.registerOperator('CHOP', 'lfo', {
	defaults = {type = 'sin', frequency = 1, phase = 0, amplitude = 1, offset = 0, syncBpm = false, channelName = 'chan1'},
	cook = function(op, ctx)
		local freq, phOff, amp, off = op:par('frequency',1), op:par('phase',0), op:par('amplitude',1), op:par('offset',0)
		local t = op:par('syncBpm',false) and (ctx.beat*freq + phOff) or (ctx.time*freq + phOff)
		local p, lt, v = t % 1, op:par('type','sin'), 0
		if lt == 'sin' then v = math.sin(p*math.pi*2)
		elseif lt == 'tri' then v = (p<0.25) and (p*4) or (p<0.75 and (2-p*4) or (p*4-4))
		elseif lt == 'ramp' then v = p elseif lt == 'square' then v = (p<0.5) and 1 or -1
		elseif lt == 'pulse' then v = (p<0.1) and 1 or 0 elseif lt == 'gauss' then local d=(p-0.5)*4; v=math.exp(-d*d) end
		return newCh({[op:par('channelName','chan1')] = v*amp + off}, 60)
	end,
})
TDCore.registerOperator('CHOP', 'wave', {
	defaults = {type = 'sin', length = 64, period = 1, phase = 0, amp = 1, offset = 0},
	cook = function(op, ctx)
		local n = math.clamp(math.floor(op:par('length',64)), 2, 1024)
		local per, ph, amp, off, wt = math.max(0.01, op:par('period',1)), op:par('phase',0)+ctx.time*0.2, op:par('amp',1), op:par('offset',0), op:par('type','sin')
		local arr = table.create(n, 0)
		for i = 1, n do
			local u = ((i-1)/math.max(1,n-1)*per + ph) % 1
			arr[i] = ((wt=='ramp') and u or (wt=='square' and ((u<0.5) and 1 or -1) or math.sin(u*math.pi*2)))*amp + off
		end
		return newCh({chan1 = arr}, 60)
	end,
})
TDCore.registerOperator('CHOP', 'pattern', {defaults = {type='ramp', length=64, cycles=1, amp=1, offset=0}, cook = function(op, ctx) op.params.period = op:par('cycles',1); return TDCore.getOperatorDef('CHOP','wave').cook(op, ctx) end})
TDCore.registerOperator('CHOP', 'noise', {
	defaults = {period=1, amp=1, offset=0, seed=1, length=1, channelName='chan1'},
	cook = function(op, ctx)
		local per, amp, off, seed, n = math.max(0.01,op:par('period',1)), op:par('amp',1), op:par('offset',0), op:par('seed',1)*13.37, math.clamp(math.floor(op:par('length',1)),1,512)
		if n == 1 then return newCh({[op:par('channelName','chan1')] = math.noise(ctx.time/per, seed, 0.5)*amp + off}, 60) end
		local arr = table.create(n, 0); for i = 1, n do arr[i] = math.noise((i/n)/per + ctx.time*0.3, seed, 0.5)*amp + off end
		return newCh({[op:par('channelName','chan1')] = arr}, 60)
	end,
})
TDCore.registerOperator('CHOP', 'beat', {
	defaults = {beatsPerBar = 4},
	cook = function(op, ctx)
		local bpb, bi = math.max(1, op:par('beatsPerBar',4)), math.floor(ctx.beat)
		local pulse = (bi ~= (op.state.prevBeat or -1)) and 1 or 0; op.state.prevBeat = bi
		return newCh({bpm = ctx.bpm, beat = bi % bpb + 1, ramp = ctx.beatFrac, bar = math.floor(bi/bpb)+1, pulse = pulse}, 60)
	end,
})
TDCore.registerOperator('CHOP', 'clock', {defaults = {}, cook = function(_op, ctx) return newCh({seconds=ctx.time, frame=ctx.frame, dt=ctx.dt, beat=ctx.beat}, 60) end})
TDCore.registerOperator('CHOP', 'timeline', {defaults = {start=1, endFrame=600}, cook = function(op, ctx) local s,e=op:par('start',1),math.max(2,op:par('endFrame',600)); local f=s+(ctx.frame%(e-s+1)); return newCh({frame=f,fraction=(f-s)/(e-s),seconds=ctx.time},60) end})
TDCore.registerOperator('CHOP', 'timecode', {defaults = {fps=30}, cook = function(op, ctx) local fps=math.max(1,op:par('fps',30)); local t=ctx.time; return newCh({hour=math.floor(t/3600),minute=math.floor((t%3600)/60),second=math.floor(t%60),frame=math.floor((t%1)*fps),totalSeconds=t},fps) end})
TDCore.registerOperator('CHOP', 'timer', {
	defaults = {length=4, cycle=true, running=true, reset=false},
	cook = function(op, ctx)
		if op:par('reset',false) then op.state.elapsed=0; op.params.reset=false end
		local el, len = op.state.elapsed or 0, math.max(0.01, op:par('length',4))
		if op:par('running',true) then el += ctx.dt; if el >= len then el = op:par('cycle',true) and (el % len) or len end end
		op.state.elapsed = el
		return newCh({timer_seconds=el, timer_fraction=math.clamp(el/len,0,1), done=(el>=len) and 1 or 0}, 60)
	end,
})
TDCore.registerOperator('CHOP', 'pulse', {defaults = {value=0, pulse=false}, cook = function(op) local v = op:par('pulse',false) and 1 or op:par('value',0); op.params.pulse=false; return newCh({pulse=v},60) end})
TDCore.registerOperator('CHOP', 'keyframe', {
	defaults = {keys={{0,0},{0.5,1},{1,0}}, loop=true},
	cook = function(op, ctx)
		local keys = op:par('keys',{{0,0},{0.5,1},{1,0}}); if #keys < 2 then return newCh({chan1=0},60) end
		local maxT = math.max(0.01, keys[#keys][1]); local t = op:par('loop',true) and (ctx.time % maxT) or math.clamp(ctx.time, 0, maxT)
		local outV = keys[#keys][2]
		for i = 1, #keys - 1 do local a,b=keys[i],keys[i+1]; if t>=a[1] and t<=b[1] then outV=a[2]+(b[2]-a[2])*((t-a[1])/math.max(1e-5,b[1]-a[1])); break end end
		return newCh({chan1 = outV}, 60)
	end,
})
TDCore.registerOperator('CHOP', 'scurve', {defaults = {length=64, steepness=3}, cook = function(op) local n,st=math.clamp(math.floor(op:par('length',64)),2,512),op:par('steepness',3); local a=table.create(n,0); for i=1,n do a[i]=1/(1+math.exp(-st*2*((i-1)/(n-1)-0.5))) end; return newCh({chan1=a},60) end})
TDCore.registerOperator('CHOP', 'phaser', {defaults = {count=16, edge=0.25}, cook = function(op, ctx) local ph=op:getInput(1) and CHOPBase.first(op:getInput(1)) or ctx.beatFrac; local n,e=math.clamp(math.floor(op:par('count',16)),1,256),math.clamp(op:par('edge',0.25),0.01,0.99); local a=table.create(n,0); for i=1,n do a[i]=math.clamp((ph-((i-1)/math.max(1,n-1))*(1-e))/e,0,1) end; return newCh({phaser=a},60) end})
TDCore.registerOperator('CHOP', 'sequencer', {defaults = {steps={1,0,0.5,0,1,0,0.8,0.2}, stepBeats=0.5}, cook = function(op, ctx) local st=op:par('steps',{1,0,0.5,0}); local idx=(math.floor(ctx.beat/math.max(0.0625,op:par('stepBeats',0.5)))%math.max(1,#st))+1; return newCh({value=st[idx] or 0, step=idx},60) end})
TDCore.registerOperator('CHOP', 'perform', {defaults = {}, cook = function(_op, ctx) return newCh({fps=1/math.max(0.001,ctx.dt), msec=ctx.dt*1000, frame=ctx.frame}, 60) end})
TDCore.registerOperator('CHOP', 'info', {defaults = {targetOp=nil}, cook = function(op) local r=op:par('targetOp',nil); local t=(type(r)=='string') and op.network:findOp(r) or r; return newCh({cook_frame=t and t.cookFrame or 0, cook_time_ms=t and t.cookTimeMs or 0}, 60) end})
TDCore.registerOperator('CHOP', 'parameter', {defaults = {targetOp=nil, paramName=''}, cook = function(op) local r=op:par('targetOp',nil); local t=(type(r)=='string') and op.network:findOp(r) or r; local pn=op:par('paramName',''); return newCh({[pn~='' and pn or 'par']=(t and #pn>0) and tonumber(t:par(pn,0)) or 0}, 60) end})
TDCore.registerOperator('CHOP', 'keyboardin', {defaults = {key='Space'}, cook = function(op) local ok,uis=pcall(function() return game:GetService('UserInputService') end); local d=0; if ok and uis then local kc=Enum.KeyCode[op:par('key','Space')]; if kc and uis:IsKeyDown(kc) then d=1 end end; return newCh({key=d},60) end})
TDCore.registerOperator('CHOP', 'mousein', {defaults = {}, cook = function() local ok,uis=pcall(function() return game:GetService('UserInputService') end); if ok and uis then local p=uis:GetMouseLocation(); return newCh({tx=p.X,ty=p.Y,lselect=uis:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) and 1 or 0},60) end; return newCh({tx=0,ty=0,lselect=0},60) end})
TDCore.registerOperator('CHOP', 'object', {defaults = {part=nil}, cook = function(op) local p=op:par('part',nil); if p and typeof(p)=='Instance' and p:IsA('BasePart') then local rx,ry,rz=p.CFrame:ToEulerAnglesXYZ(); return newCh({tx=p.Position.X,ty=p.Position.Y,tz=p.Position.Z,rx=math.deg(rx),ry=math.deg(ry),rz=math.deg(rz)},60) end; return newCh({tx=0,ty=0,tz=0,rx=0,ry=0,rz=0},60) end})
for _, aux in ipairs({'clip', 'clipblender', 'audiofilein', 'audioplay', 'audiorender', 'filein', 'mouseout', 'panel', 'gesture', 'handle', 'renderpick'}) do
	TDCore.registerOperator('CHOP', aux, {defaults = {value=0}, cook = function(op) return op:getInput(1) or newCh({value=op:par('value',0)},60) end})
end
return CHOPGenerators
