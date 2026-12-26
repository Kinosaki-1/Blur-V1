--[[
  the Modules screen (Control -> Modules) , shows which parts of blur are installed .
  it only reads Core/Parts , so a new part shows up here on its own
]]
local screen = {}

local STATUS_TEXT = {
	installed = 'installed',
	missing = 'not installed',
	incomplete = 'incomplete',
}

function screen.open(modalHost, shared, common)
	local lt = shared.locale and shared.locale.t or function(s) return s end
	local title = common.theme.titleCase
	local parts = common.parts

	local count = 0
	for _, part in parts.list do
		if parts.status(part.id) == 'installed' then count += 1 end
	end

	local modal = modalHost:openCustom({
		title = `{lt('modules')} ({count}/{#parts.list})`,
		width = 1100,
		height = 820,
		noHelp = true,
		actions = {{kind = 'close'}},
	})

	local function text(parent, str, font, size, color, pos, dims)
		local l = Instance.new('TextLabel')
		l.Position = pos
		l.Size = dims
		l.BackgroundTransparency = 1
		l.FontFace = font
		l.Text = str
		l.TextColor3 = color
		l.TextSize = size
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextTruncate = Enum.TextTruncate.AtEnd
		l.ZIndex = 8
		l.Parent = parent
		return l
	end

	local scroll = Instance.new('ScrollingFrame')
	scroll.Size = UDim2.new(1, 0, 1, -34)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.fromOffset(0, 0)
	scroll.ScrollBarThickness = 5
	scroll.ScrollBarImageColor3 = common.color.scroll
	scroll.ZIndex = 6
	scroll.Parent = modal.body

	local pad = Instance.new('UIPadding')
	pad.PaddingTop = UDim.new(0, 2)
	pad.PaddingLeft = UDim.new(0, 2)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = scroll

	local grid = Instance.new('UIGridLayout')
	grid.CellSize = UDim2.new(0.5, -6, 0, 84)
	grid.CellPadding = UDim2.fromOffset(12, 12)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = scroll

	for i, part in parts.list do
		local status, gone = parts.status(part.id)
		local isIn = status == 'installed'
		local statusColor = isIn and common.color.green or (status == 'incomplete' and common.color.yellow or common.color.textDim)

		local tile = Instance.new('Frame')
		tile.Name = part.id
		tile.LayoutOrder = i
		tile.BackgroundColor3 = isIn and common.color.tile or common.color.black
		tile.BorderSizePixel = 0
		tile.ZIndex = 7
		tile.Parent = scroll

		local corner = Instance.new('UICorner')
		corner.CornerRadius = UDim.new(0, 14)
		corner.Parent = tile

		local stroke = Instance.new('UIStroke')
		stroke.Color = common.color.stroke
		stroke.Thickness = 1.5
		stroke.Transparency = isIn and 0.2 or 0.5
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = tile

		text(tile, part.name, common.font.bold, 19, isIn and common.color.white or common.color.textDim,
			UDim2.fromOffset(18, 14), UDim2.new(1, -170, 0, 26))

		-- an incomplete part tells which files have to come back
		local info = part.about
		if status == 'incomplete' then
			local names = {}
			for _, path in gone do table.insert(names, (path:match('[^/]+$'))) end
			info = `Missing: {table.concat(names, ', ')}`
		end
		text(tile, info, common.font.regular, 15, isIn and common.color.textSoft or common.color.textDim,
			UDim2.fromOffset(18, 44), UDim2.new(1, -36, 0, 22))

		local st = text(tile, title(lt(STATUS_TEXT[status])), common.font.semiBold, 15, statusColor,
			UDim2.new(1, -148, 0, 14), UDim2.fromOffset(130, 26))
		st.TextXAlignment = Enum.TextXAlignment.Right
	end

	text(modal.body, lt('To add or remove a module, put its files in or take them out in Studio. PARTS.md lists them.'),
		common.font.regular, 14, common.color.textDim, UDim2.new(0, 4, 1, -24), UDim2.new(1, -8, 0, 22))
end

return screen
