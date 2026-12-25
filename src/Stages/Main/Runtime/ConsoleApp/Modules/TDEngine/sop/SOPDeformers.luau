--!native
--[[ visual engine SOP (3D geometry) operator module : SOPDeformers , builds and deforms 3D meshes rendered straight onto displays ]]
local TDCore = require(script.Parent.Parent.TDCore)
local SOPBase = require(script.Parent.SOPBase)
local SOPDeformers = {}

TDCore.registerOperator('SOP', 'transform', {
	defaults = {tx=0,ty=0,tz=0,rx=0,ry=0,rz=0,sx=1,sy=1,sz=1},
	cook = function(op)
		local out = SOPBase.clone(op:getInput(1))
		local tx,ty,tz,sx,sy,sz = op:par('tx',0),op:par('ty',0),op:par('tz',0),op:par('sx',1),op:par('sy',1),op:par('sz',1)
		local rx,ry,rz = math.rad(op:par('rx',0)),math.rad(op:par('ry',0)),math.rad(op:par('rz',0))
		local cx,sxR,cy,syR,cz,szR = math.cos(rx),math.sin(rx),math.cos(ry),math.sin(ry),math.cos(rz),math.sin(rz)
		for _, p in ipairs(out.positions) do
			local x,y,z = p[1]*sx, p[2]*sy, p[3]*sz
			y,z = y*cx-z*sxR, y*sxR+z*cx; x,z = x*cy+z*syR, -x*syR+z*cy; x,y = x*cz-y*szR, x*szR+y*cz
			p[1],p[2],p[3] = x+tx, y+ty, z+tz
		end
		return out
	end,
})
TDCore.registerOperator('SOP', 'align', {defaults={}, cook=function(op) local o=SOPBase.clone(op:getInput(1)); local mn,mx=SOPBase.bounds(o); local cx,cy,cz=(mn[1]+mx[1])*0.5,(mn[2]+mx[2])*0.5,(mn[3]+mx[3])*0.5; for _,p in ipairs(o.positions) do p[1]-=cx; p[2]-=cy; p[3]-=cz end; return o end})
TDCore.registerOperator('SOP', 'noise', {
	defaults = {amp=1.2, period=3, tz=0, axis='all'},
	cook = function(op, ctx)
		local out = SOPBase.clone(op:getInput(1))
		local amp, invP, tz, axis = op:par('amp',1.2), 1/math.max(0.05, op:par('period',3)), op:par('tz', ctx.time*0.7), op:par('axis','all')
		for _, p in ipairs(out.positions) do
			local nx,ny,nz = p[1]*invP, p[2]*invP, p[3]*invP
			if axis == 'y' then p[2] += math.noise(nx, nz, tz)*amp
			else p[1]+=math.noise(nx+tz,ny,nz)*amp; p[2]+=math.noise(nx,ny+tz,nz+17.1)*amp; p[3]+=math.noise(nx+31.4,ny,nz+tz)*amp end
		end
		return out
	end,
})
TDCore.registerOperator('SOP', 'fractal', {defaults={scale=1}, cook=function(op,ctx) op.params.amp=op:par('scale',1); return TDCore.getOperatorDef('SOP','noise').cook(op,ctx) end})
TDCore.registerOperator('SOP', 'twist', {defaults={strength=35}, cook=function(op) local o=SOPBase.clone(op:getInput(1)); local s=math.rad(op:par('strength',35)); for _,p in ipairs(o.positions) do local a=p[2]*s; local c,sn,x,z=math.cos(a),math.sin(a),p[1],p[3]; p[1],p[3]=x*c-z*sn,x*sn+z*c end; return o end})
TDCore.registerOperator('SOP', 'magnet', {defaults={cx=0,cy=0,cz=0,radius=6,strength=2}, cook=function(op) local o=SOPBase.clone(op:getInput(1)); local cx,cy,cz,rad,str=op:par('cx',0),op:par('cy',0),op:par('cz',0),math.max(0.1,op:par('radius',6)),op:par('strength',2); for _,p in ipairs(o.positions) do local dx,dy,dz=p[1]-cx,p[2]-cy,p[3]-cz; local d=math.sqrt(dx*dx+dy*dy+dz*dz)+1e-4; if d<rad then local w=(1-d/rad)^2*str; p[1]+=(dx/d)*w; p[2]+=(dy/d)*w; p[3]+=(dz/d)*w end end; return o end})
TDCore.registerOperator('SOP', 'spring', {defaults={springConst=25,damping=4}, cook=function(op,ctx) local t=op:getInput(1); if not t then return SOPBase.empty() end; local st=op.state; if not st.cur or #st.cur.positions~=#t.positions then st.cur=SOPBase.clone(t); st.vel={}; for i=1,#t.positions do st.vel[i]={0,0,0} end end; local k,c,dt=op:par('springConst',25),op:par('damping',4),ctx.dt; for i,tp in ipairs(t.positions) do local cp,v=st.cur.positions[i],st.vel[i]; for a=1,3 do v[a]+=(k*(tp[a]-cp[a])-c*v[a])*dt; cp[a]+=v[a]*dt end end; return SOPBase.clone(st.cur) end})
TDCore.registerOperator('SOP', 'blend', {defaults={weight=0.5}, cook=function(op) local a,b=op:getInput(1),op:getInput(2); if not a then return SOPBase.clone(b) end; if not b then return SOPBase.clone(a) end; local o=SOPBase.clone(a); local w=math.clamp(op:par('weight',0.5),0,1); for i=1,math.min(#o.positions,#b.positions) do local pa,pb=o.positions[i],b.positions[i]; pa[1]+=(pb[1]-pa[1])*w; pa[2]+=(pb[2]-pa[2])*w; pa[3]+=(pb[3]-pa[3])*w end; return o end})
TDCore.registerOperator('SOP', 'sequenceblend', {defaults={weight=0.5}, cook=function(op,ctx) return TDCore.getOperatorDef('SOP','blend').cook(op,ctx) end})
TDCore.registerOperator('SOP', 'limit', {defaults={min=-10,max=10,quantize=0}, cook=function(op) local o=SOPBase.clone(op:getInput(1)); local lo,hi,q=op:par('min',-10),op:par('max',10),op:par('quantize',0); for _,p in ipairs(o.positions) do for a=1,3 do p[a]=math.clamp(p[a],lo,hi); if q>0 then p[a]=math.floor(p[a]/q+0.5)*q end end end; return o end})
for _, dA in ipairs({'force', 'lattice', 'clay', 'curveclay', 'deform', 'point', 'vertex', 'primitive', 'attribute', 'attributecreate', 'texture', 'material', 'group', 'capture', 'captureregion', 'bonegroup', 'arm', 'joint'}) do
	TDCore.registerOperator('SOP', dA, {defaults={}, cook=function(op) return SOPBase.clone(op:getInput(1)) end})
end
return SOPDeformers
