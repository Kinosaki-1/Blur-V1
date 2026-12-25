--!native
--[[
  entry module for the 7-family procedural visual node engine (--!native) , loads
  TOP, CHOP, SOP, POP, DAT, MAT, and COMP operator families for NodeGraph and TDRuntime
]]

local TDColors = require(script.TDColors)
local TDCore = require(script.TDCore)
local TDParallel = require(script.TDParallel)
local TDTOP = require(script.TDTOP)
local TDCHOP = require(script.TDCHOP)
local TDSOP = require(script.TDSOP)
local TDPOP = require(script.TDPOP)
local TDDAT = require(script.TDDAT)
local TDMAT = require(script.TDMAT)
local TDCOMP = require(script.TDCOMP)
local TDOperatorRegistry = require(script.TDOperatorRegistry)
local TDPalettePresets = require(script.TDPalettePresets)

local TD = {
	Version = '2.0.0-td2025-blur',
	Colors = TDColors,
	Core = TDCore,
	Parallel = TDParallel,
	TOP = TDTOP,
	CHOP = TDCHOP,
	SOP = TDSOP,
	POP = TDPOP,
	DAT = TDDAT,
	MAT = TDMAT,
	COMP = TDCOMP,
	Registry = TDOperatorRegistry,
	Presets = TDPalettePresets,
}

function TD.newNetwork(opts) return TDCore.newNetwork(opts) end
function TD.listImplementedOperators() return TDCore.listRegisteredOperators() end
function TD.getRegistrySummary() return TDOperatorRegistry.Summary end
return TD
