--!native
--[[
  TOP (2D texture/image) family loader combining generators, color, filters, composite,
  and transform/3D-render submodules
]]
local topFolder = script.Parent.top
local TOPBase = require(topFolder.TOPBase)
require(topFolder.TOPGenerators); require(topFolder.TOPComposite); require(topFolder.TOPColor)
require(topFolder.TOPFilters); require(topFolder.TOPTransform); require(topFolder.TOPPaletteFilters)
return TOPBase
