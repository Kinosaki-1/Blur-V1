--!native
--[[
  SOP (3D mesh geometry) family loader combining primitives, deformers, and topology ops
]]
local sopFolder = script.Parent.sop
local SOPBase = require(sopFolder.SOPBase)
require(sopFolder.SOPPrimitives); require(sopFolder.SOPDeformers); require(sopFolder.SOPTopology)
return SOPBase
