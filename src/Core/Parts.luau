--[[
  the list of parts blur can be split into , like lego : the core always stays , every
  part below can be deleted from Studio and the console hides whatever belonged to it

  a part counts as installed when all of its `files` are there , so there is no setting
  to change , just delete (or put back) the files

    files   -> scripts of this part ('Modules/...' means ConsoleApp.Modules)
    assets  -> models that belong to it , fine if they are missing
    windows -> window kinds that only work with this part
    rig     -> folders in Rig that can be emptied or deleted when the part is gone
]]
local parts = {}

parts.list = {
	{id = 'lasers', name = 'Laser presets', about = '150 ready-made laser looks', files = {'Core/LaserPresetCatalog', 'Core/LaserPresets'}},
	{id = 'visuals', name = 'Node visuals', about = 'Node engine for LED screens', files = {'Modules/TDRuntime', 'Modules/TDEngine', 'Modules/TDParallelWorker'}},
	{id = 'pyro', name = 'Pyro and fireworks', about = 'Fire, CO2, sparks, confetti and shells', files = {'Modules/PyroEngine', 'Core/PyroCatalog', 'Core/OmegaFX'}, assets = {'Core/PyroTemplates'}, windows = {'pyro', 'firework'}, rig = {'pyro', 'fireworks'}},
	{id = 'cams', name = 'Cameras', about = 'Broadcast cameras with cuts and moves', files = {'Modules/CamsEngine'}, windows = {'cams'}, rig = {'cams'}},
	{id = 'drones', name = 'Drones', about = 'Drone swarms and formations', files = {'Modules/DroneEngine'}, windows = {'drones'}, rig = {'drones'}},
	{id = 'crowd', name = 'Glowsticks', about = 'Synced glowsticks for the crowd', files = {'Modules/CrowdEngine'}, windows = {'crowd'}},
	{id = 'audio', name = 'Audio', about = 'Songs, mixer and audio filters', files = {'Modules/AudioEngine'}, windows = {'songs', 'audio', 'filter'}, rig = {'main/speakers', 'speakers'}},
	{id = 'macros', name = 'Macros', about = 'One pad that runs many actions', files = {'Modules/MacrosEngine'}, windows = {'macros'}},
	{id = 'cascade', name = '3D effects', about = 'Effects that travel through the rig in 3D', files = {'Modules/Cascade3DEngine', 'Modules/Cascade3DEditor'}},
	{id = 'pixel', name = 'Pixel editor', about = 'Draw pixel effects frame by frame', files = {'Modules/PixelFrameEditor'}},
	{id = 'flux', name = 'Flux importer', about = 'Bring shows over from Flux', files = {'Modules/FluxImporter'}},
	{id = 'tutorial', name = 'Tutorial and lessons', about = 'Starter tour and 45 lessons', files = {'Modules/TutorialEngine', 'Modules/TutorialLessons'}},
	{id = 'docs', name = 'Built-in manual', about = 'The manual inside the console', files = {'Modules/Docs', 'Core/LocaleDocs', 'Core/LocaleDocsExtra'}},
	{id = 'locale', name = 'Extra translations', about = 'More translated texts', files = {'Core/LocaleExtra'}},
}

-- used by more than one part , only delete these when all of the parts next to them are gone
parts.shared = {
	['Modules/NodeGraph'] = {'visuals', 'audio', 'macros'},
}

local byId, byWindow = {}, {}
for _, part in parts.list do
	byId[part.id] = part
	for _, kind in (part.windows or {}) do
		byWindow[kind] = part
	end
end

local runService = game:GetService('RunService')
local blurRoot = script.Parent.Parent

local function findPath(root, path)
	local at = root
	for name in string.gmatch(path, '[^/]+') do
		at = at and at:FindFirstChild(name)
	end
	return at
end

-- with more than one stage a file has to be in all of them , so no stage shows a window it can not run
local function findFile(path)
	local inModules = string.match(path, '^Modules/(.+)$')
	if not inModules then return findPath(blurRoot, path) ~= nil end
	local stages = blurRoot:FindFirstChild('Stages')
	local found = false
	for _, stage in (stages and stages:GetChildren() or {}) do
		local modules = findPath(stage, 'Runtime/ConsoleApp/Modules')
		if modules then
			if not findPath(modules, inModules) then return false end
			found = true
		end
	end
	return found
end

-- files do not come and go while the game runs , so every path is only looked up once .
-- a client that is still loading does not remember a "no" , the file may just not be there yet
local known = {}
local function hasFile(path)
	if known[path] ~= nil then return known[path] end
	local hit = findFile(path)
	if hit or runService:IsServer() or game:IsLoaded() then known[path] = hit end
	return hit
end

-- the files of a part , with the shared ones it needs
local function filesOf(part)
	local all = table.clone(part.files)
	for path, users in parts.shared do
		if table.find(users, part.id) then table.insert(all, path) end
	end
	return all
end

function parts.has(id)
	local part = byId[id]
	if not part then return true end
	for _, path in filesOf(part) do
		if not hasFile(path) then return false end
	end
	return true
end

-- 'installed' , 'missing' or 'incomplete' , and the files that are not there
function parts.status(id)
	local part = byId[id]
	local gone = {}
	for _, path in filesOf(part) do
		if not hasFile(path) then table.insert(gone, path) end
	end
	if #gone == 0 then return 'installed', gone end
	for _, path in part.files do
		if hasFile(path) then return 'incomplete', gone end
	end
	return 'missing', gone
end

-- the missing part a window kind or slot needs , nil when everything is there
function parts.missingFor(kind, slot)
	local need = byWindow[kind]
	if need and not parts.has(need.id) then return need end
	if type(slot) ~= 'table' then return nil end
	local id = nil
	if type(slot.nodeGraph) == 'table' and slot.nodeGraph.engine == 'td' then
		id = 'visuals'
	elseif slot.kind == 'cascade3d' then
		id = 'cascade'
	elseif slot.kind == 'laserPreset' then
		id = 'lasers'
	end
	if id and not parts.has(id) then return byId[id] end
	return nil
end

function parts.windowKinds(all)
	local out = {}
	for _, kind in all do
		if not parts.missingFor(kind) then table.insert(out, kind) end
	end
	return out
end

-- takes windows and slots of missing parts out of a tab . only for the starter show and the
-- auto-builder , a show somebody saved is never touched
function parts.trimTab(tab)
	local pages = {}
	for _, page in ipairs(tab.pages or {}) do
		local windows = {}
		for _, win in ipairs(page.windows or {}) do
			if not parts.missingFor(win.kind) then
				for key, slot in (win.slots or {}) do
					if parts.missingFor(win.kind, slot) then win.slots[key] = nil end
				end
				table.insert(windows, win)
			end
		end
		local emptied = #windows == 0 and #(page.windows or {}) > 0
		page.windows = windows
		if not emptied then table.insert(pages, page) end
	end
	if #pages == 0 then pages[1] = {name = 'page 1', windows = {}} end
	tab.pages = pages
	return tab
end

function parts.trimShow(show)
	for _, tab in (show.tabs or {}) do
		parts.trimTab(tab)
	end
	return show
end

return parts
