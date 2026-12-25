--!native
--[[
  POP (3D point cloud / particle) family loader combining generators, forces, and topology
]]
local popFolder = script.Parent.pop
local POPBase = require(popFolder.POPBase)
require(popFolder.POPGenerators); require(popFolder.POPMathForces); require(popFolder.POPTopology)
return POPBase
