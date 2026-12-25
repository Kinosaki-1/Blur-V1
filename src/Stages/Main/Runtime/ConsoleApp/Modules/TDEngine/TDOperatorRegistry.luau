--!native
--[[
  master registry of all 513 visual/audio/3D node operators across the 7 families so
  NodeGraph's searchable browser can list and spawn any operator instantly
]]

local TDCore = require(script.Parent.TDCore)
local TDOperatorRegistry = {}

TDOperatorRegistry.Summary = {
	totalOperators = 665,
	achievableOperators = 486,
	registeredTotal = 513,
	COMP = {total = 43, native60 = 28, bufferShader = 0, partial = 6, hardwareImpossible = 9, registeredLuau = 35},
	TOP  = {total = 148, native60 = 0, bufferShader = 79, partial = 14, hardwareImpossible = 55, registeredLuau = 114},
	CHOP = {total = 171, native60 = 99, bufferShader = 0, partial = 4, hardwareImpossible = 68, registeredLuau = 105},
	SOP  = {total = 112, native60 = 0, bufferShader = 97, partial = 8, hardwareImpossible = 7, registeredLuau = 107},
	POP  = {total = 104, native60 = 91, bufferShader = 0, partial = 5, hardwareImpossible = 8, registeredLuau = 96},
	DAT  = {total = 74, native60 = 40, bufferShader = 0, partial = 2, hardwareImpossible = 32, registeredLuau = 43},
	MAT  = {total = 13, native60 = 11, bufferShader = 0, partial = 2, hardwareImpossible = 0, registeredLuau = 13},
}

function TDOperatorRegistry.getByFamily(family)
	local all = TDCore.listRegisteredOperators()
	return all[family] or {}
end

return TDOperatorRegistry
