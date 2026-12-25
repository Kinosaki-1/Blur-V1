--!native
--[[
  CHOP (channel/audio/LFO) family loader combining generators, audio DSP, math, and routing
]]
local chopFolder = script.Parent.chop
local CHOPBase = require(chopFolder.CHOPBase)
require(chopFolder.CHOPGenerators); require(chopFolder.CHOPAudioDSP)
require(chopFolder.CHOPMathControl); require(chopFolder.CHOPRouting)
return CHOPBase
