--[[
  so this is where blur boots up on the server side when the game starts ,
  it checks the kit version, forces ModelStreamingMode = Persistent on all your
  fixtures and hoists inside Rig so streaming enabled never hides your lights mid show ,
  if you are adding a new rig folder that needs to stay loaded from far away add it here
]]
local blurInfo = {
	version = '1',
}

local soundService = game:GetService('SoundService')
pcall(function() soundService.DefaultListenerLocation = Enum.ListenerLocation.Character end)

local blurRoot = script.Parent.Parent

if workspace.StreamingEnabled then
	for _, stageFolder in blurRoot.Stages:GetChildren() do
		if stageFolder:IsA('Folder') and stageFolder:FindFirstChild('Rig') then
			for _, desc in stageFolder.Rig:GetDescendants() do
				if desc:IsA('Model') then
					desc.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
				end
			end
		end
	end
end

local function hideCamRig(rigFolder)
	local camsFolder = rigFolder and rigFolder:FindFirstChild('cams')
	if not camsFolder then return end
	for _, d in camsFolder:GetDescendants() do
		if d:IsA('BasePart') then
			d.Transparency = 1
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		elseif d:IsA('Decal') or d:IsA('Texture') then
			d.Transparency = 1
		elseif d:IsA('SurfaceGui') or d:IsA('BillboardGui') then
			d.Enabled = false
		end
	end
end

local stagesFolder = blurRoot.Stages
local activeStages = {}
local stageIndex = 0

for _, child in stagesFolder:GetChildren() do
	if not child:IsA('Folder') then
		child.Parent = workspace
	else
		stageIndex += 1
		local clientGui = child.Runtime.ConsoleApp
		for _, inst in {child, clientGui} do
			for _, tag in inst:GetTags() do
				if tag:match('^BlurStage_%d+$') or tag:match('^BlurApp_%d+$') or tag:match(' %- %d+$') then
					inst:RemoveTag(tag)
				end
			end
		end
		child:AddTag(`BlurStage_{stageIndex}`)
		clientGui:AddTag(`BlurApp_{stageIndex}`)
		hideCamRig(child:FindFirstChild('Rig'))
		table.insert(activeStages, {folder = child, index = stageIndex})
	end
end

for _, entry in activeStages do
	task.spawn(function()
		local serverMod = require(entry.folder.Runtime.ServerHost)
		if type(serverMod) == 'table' and serverMod.start then
			serverMod.start(blurInfo.version, entry.index)
		end
	end)
end
