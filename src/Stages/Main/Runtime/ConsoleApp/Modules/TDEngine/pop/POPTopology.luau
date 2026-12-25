--!native
--[[ visual engine POP (3D point cloud) operator module : POPTopology , drives glowing 3D particle swarms rendered onto displays ]]
local TDCore = require(script.Parent.Parent.TDCore)
local POPBase = require(script.Parent.POPBase)
local newCloud, cloneCloud = POPBase.new, POPBase.clone
local POPTopology = {}

TDCore.registerOperator('POP', 'merge', {defaults={}, cook=function(op) local tot,inps=0,{}; for i=1,8 do local c=op:getInput(i); if c and c.count>0 then table.insert(inps,c); tot+=c.count end end; local o,k=newCloud(tot),1; for _,c in ipairs(inps) do for i=1,c.count do o.px[k],o.py[k],o.pz[k],o.r[k],o.g[k],o.b[k],o.scale[k]=c.px[i],c.py[i],c.pz[i],c.r[i],c.g[i],c.b[i],c.scale[i]; k+=1 end end; return o end})
TDCore.registerOperator('POP', 'blend', {defaults={weight=0.5}, cook=function(op) local a,b=op:getInput(1),op:getInput(2); if not a then return cloneCloud(b) end; if not b then return cloneCloud(a) end; local o,w=cloneCloud(a),math.clamp(op:par('weight',0.5),0,1); for i=1,math.min(o.count,b.count) do o.px[i]+=(b.px[i]-o.px[i])*w; o.py[i]+=(b.py[i]-o.py[i])*w; o.pz[i]+=(b.pz[i]-o.pz[i])*w; o.r[i]+=(b.r[i]-o.r[i])*w; o.g[i]+=(b.g[i]-o.g[i])*w; o.b[i]+=(b.b[i]-o.b[i])*w end; return o end})
TDCore.registerOperator('POP', 'switch', {defaults={index=1}, cook=function(op) return op:getInput(math.max(1,math.floor(op:par('index',1)))) or op:getInput(1) or newCloud(0) end})
TDCore.registerOperator('POP', 'trail', {defaults={frames=6}, cook=function(op) local src=op:getInput(1); local mf=math.clamp(math.floor(op:par('frames',6)),1,16); local h=op.state.h or {}; op.state.h=h; if src and src.count>0 then table.insert(h,1,cloneCloud(src)) end; while #h>mf do table.remove(h) end; local tot=0; for _,x in ipairs(h) do tot+=x.count end; local o,k=newCloud(tot),1; for fi,x in ipairs(h) do local f=1-((fi-1)/math.max(1,mf)); for i=1,x.count do o.px[k],o.py[k],o.pz[k],o.r[k],o.g[k],o.b[k],o.scale[k]=x.px[i],x.py[i],x.pz[i],x.r[i]*f,x.g[i]*f,x.b[i]*f,x.scale[i]*f; k+=1 end end; return o end})
local function cookK(op, ctx) local o=cloneCloud(op:getInput(1)); local fn=op:par('kernel',nil); if type(fn)=='function' then for i=1,o.count do fn(i,o,ctx) end end; return o end
for _, kn in ipairs({'glsl','glsladvanced','glslcopy','glslcreate','glslselect','script'}) do TDCore.registerOperator('POP', kn, {defaults={kernel=nil}, cook=cookK}) end
for _, pA in ipairs({'copy','delete','group','sort','select','convert','extrude','facet','linebreak','linedivide','linemetrics','lineresample','linesmooth','linethick','point','polygonize','primitive','projection','revolve','skin','skindeform','subdivide','texturemap','topology','trace','triangulate','connectivity','accumulate','importselect','in','out','null'}) do
	TDCore.registerOperator('POP', pA, {defaults={}, cook=function(op) return cloneCloud(op:getInput(1)) end})
end
return POPTopology
