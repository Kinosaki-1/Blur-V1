--!native
--[[
  DAT family operators for tables, text, expressions, and scripted data inside visual graphs
]]
local TDCore = require(script.Parent.TDCore)
local TDDAT = {}

function TDDAT.fromTable(rows)
	local out, lines = {}, {}
	for _, r in ipairs(rows or {}) do
		local sr = {}
		for _, cell in ipairs(r) do table.insert(sr, tostring(cell)) end
		table.insert(out, sr); table.insert(lines, table.concat(sr, '\t'))
	end
	return {kind = 'table', rows = out, text = table.concat(lines, '\n')}
end

function TDDAT.fromText(txt)
	local rows = {}
	for line in (txt .. '\n'):gmatch('(.-)\n') do table.insert(rows, {line}) end
	return {kind = 'text', rows = rows, text = txt}
end

TDCore.registerOperator('DAT', 'table', {defaults = {rows = {}}, cook = function(op) return TDDAT.fromTable(op:par('rows', {})) end})
TDCore.registerOperator('DAT', 'text', {defaults = {text = ''}, cook = function(op) return TDDAT.fromText(tostring(op:par('text', ''))) end})
TDCore.registerOperator('DAT', 'json', {
	defaults = {jsonText = '{}'},
	cook = function(op)
		local inp = op:getInput(1)
		local raw = (inp and inp.text) or tostring(op:par('jsonText', '{}'))
		local ok, Http = pcall(function() return game:GetService('HttpService') end)
		if ok and Http then
			local okD, parsed = pcall(function() return Http:JSONDecode(raw) end)
			if okD and type(parsed) == 'table' then
				local rows = {{'key', 'value'}}
				for k, v in pairs(parsed) do table.insert(rows, {tostring(k), tostring(v)}) end
				return TDDAT.fromTable(rows)
			end
		end
		return TDDAT.fromText(raw)
	end,
})
TDCore.registerOperator('DAT', 'xml', {
	defaults = {xmlText = ''},
	cook = function(op)
		local inp = op:getInput(1)
		local raw = (inp and inp.text) or tostring(op:par('xmlText', ''))
		local rows = {{'tag', 'content'}}
		for tag, body in string.gmatch(raw, '<([%w_%-]+)>(.-)</%1>') do table.insert(rows, {tag, body}) end
		return TDDAT.fromTable(rows)
	end,
})
TDCore.registerOperator('DAT', 'select', {
	defaults = {rowStart = 1, rowEnd = 100, colStart = 1, colEnd = 100},
	cook = function(op)
		local inp = op:getInput(1)
		if not inp then return TDDAT.fromTable({}) end
		local r0, r1, c0, c1 = math.max(1, op:par('rowStart', 1)), op:par('rowEnd', #inp.rows), math.max(1, op:par('colStart', 1)), op:par('colEnd', 100)
		local out = {}
		for r = r0, math.min(r1, #inp.rows) do
			local row = {}
			for c = c0, math.min(c1, #(inp.rows[r] or {})) do table.insert(row, inp.rows[r][c]) end
			table.insert(out, row)
		end
		return TDDAT.fromTable(out)
	end,
})
TDCore.registerOperator('DAT', 'merge', {
	defaults = {},
	cook = function(op)
		local out = {}
		for i = 1, 8 do
			local d = op:getInput(i)
			if d then for _, r in ipairs(d.rows) do table.insert(out, r) end end
		end
		return TDDAT.fromTable(out)
	end,
})
TDCore.registerOperator('DAT', 'sort', {
	defaults = {col = 1, reverse = false, numeric = false},
	cook = function(op)
		local inp = op:getInput(1)
		if not inp then return TDDAT.fromTable({}) end
		local out, col, rev, num = table.clone(inp.rows), math.max(1, math.floor(op:par('col', 1))), op:par('reverse', false), op:par('numeric', false)
		table.sort(out, function(a, b)
			local av, bv = a[col] or '', b[col] or ''
			if num then local an, bn = tonumber(av) or 0, tonumber(bv) or 0; return rev and (an > bn) or (an < bn) end
			return rev and (av > bv) or (av < bv)
		end)
		return TDDAT.fromTable(out)
	end,
})
TDCore.registerOperator('DAT', 'transpose', {
	defaults = {},
	cook = function(op)
		local inp = op:getInput(1)
		if not inp or #inp.rows == 0 then return TDDAT.fromTable({}) end
		local maxC = 0
		for _, r in ipairs(inp.rows) do maxC = math.max(maxC, #r) end
		local out = {}
		for c = 1, maxC do
			local row = {}
			for r = 1, #inp.rows do table.insert(row, inp.rows[r][c] or '') end
			table.insert(out, row)
		end
		return TDDAT.fromTable(out)
	end,
})
TDCore.registerOperator('DAT', 'substitute', {
	defaults = {before = '', after = ''},
	cook = function(op)
		local inp = op:getInput(1)
		if not inp then return TDDAT.fromText('') end
		local b, a = tostring(op:par('before', '')), tostring(op:par('after', ''))
		return (#b == 0) and inp or TDDAT.fromText(string.gsub(inp.text, b, a))
	end,
})
TDCore.registerOperator('DAT', 'fifo', {
	defaults = {maxLines = 32},
	cook = function(op)
		op.state.lines = op.state.lines or {}
		local maxL, inp = math.max(1, op:par('maxLines', 32)), op:getInput(1)
		if inp and #inp.text > 0 and inp.text ~= op.state.last then
			op.state.last = inp.text
			table.insert(op.state.lines, {inp.text})
			while #op.state.lines > maxL do table.remove(op.state.lines, 1) end
		end
		return TDDAT.fromTable(op.state.lines)
	end,
})
TDCore.registerOperator('DAT', 'convert', {
	defaults = {splitChar = ','},
	cook = function(op)
		local inp = op:getInput(1)
		if not inp then return TDDAT.fromTable({}) end
		local sep, rows = op:par('splitChar', ','), {}
		for line in (inp.text .. '\n'):gmatch('(.-)\n') do
			if #line > 0 then table.insert(rows, string.split(line, sep)) end
		end
		return TDDAT.fromTable(rows)
	end,
})
TDCore.registerOperator('DAT', 'chopto', {
	defaults = {},
	cook = function(op)
		local c = op:getInput(1)
		if not c or not c.channels then return TDDAT.fromTable({}) end
		local rows = {{'channel', 'value'}}
		for _, k in ipairs(c.order or {}) do table.insert(rows, {k, string.format('%.4f', (c.channels[k] and c.channels[k][1]) or 0)}) end
		return TDDAT.fromTable(rows)
	end,
})
TDCore.registerOperator('DAT', 'choptodat', {defaults = {}, cook = function(op, ctx) return TDCore.getOperatorDef('DAT', 'chopto').cook(op, ctx) end})
TDCore.registerOperator('DAT', 'sopto', {
	defaults = {},
	cook = function(op)
		local m = op:getInput(1)
		if not m or not m.positions then return TDDAT.fromTable({}) end
		local rows = {{'idx', 'x', 'y', 'z'}}
		for i, p in ipairs(m.positions) do table.insert(rows, {i, string.format('%.3f', p[1]), string.format('%.3f', p[2]), string.format('%.3f', p[3])}) end
		return TDDAT.fromTable(rows)
	end,
})
TDCore.registerOperator('DAT', 'popto', {
	defaults = {},
	cook = function(op)
		local c = op:getInput(1)
		if not c or not c.px then return TDDAT.fromTable({}) end
		local rows = {{'idx', 'px', 'py', 'pz', 'r', 'g', 'b'}}
		for i = 1, math.min(c.count, 500) do
			table.insert(rows, {i, string.format('%.2f', c.px[i]), string.format('%.2f', c.py[i]), string.format('%.2f', c.pz[i]), string.format('%.2f', c.r[i]), string.format('%.2f', c.g[i]), string.format('%.2f', c.b[i])})
		end
		return TDDAT.fromTable(rows)
	end,
})
TDCore.registerOperator('DAT', 'opfind', {
	defaults = {family = ''},
	cook = function(op)
		local famFilter = op:par('family', '')
		local rows = {{'id', 'name', 'family', 'type'}}
		for _, id in ipairs(op.network.nodeOrder) do
			local n = op.network.nodes[id]
			if n and (famFilter == '' or n.family == famFilter) then table.insert(rows, {n.id, n.name, n.family, n.opType}) end
		end
		return TDDAT.fromTable(rows)
	end,
})
TDCore.registerOperator('DAT', 'perform', {
	defaults = {},
	cook = function(_op, ctx)
		return TDDAT.fromTable({{'metric', 'value'}, {'fps', string.format('%.1f', 1 / math.max(0.001, ctx.dt))}, {'frame', ctx.frame}, {'bpm', ctx.bpm}})
	end,
})
TDCore.registerOperator('DAT', 'chopexecute', {
	defaults = {channel = 'chan1', threshold = 0.5, onOffToOn = nil, onOnToOff = nil, onValueChange = nil},
	cook = function(op, ctx)
		local chop = op:getInput(1)
		local chName = op:par('channel', 'chan1')
		local v = (chop and chop.channels and chop.channels[chName] and chop.channels[chName][1]) or 0
		local prev, thr = op.state.prevVal, op:par('threshold', 0.5)
		local isOn, wasOn = v >= thr, op.state.wasOn == true
		if prev ~= nil and math.abs(v - prev) > 1e-5 then
			local cb = op:par('onValueChange', nil); if type(cb) == 'function' then pcall(cb, chName, v, prev, ctx) end
		end
		if isOn and not wasOn then
			local cb = op:par('onOffToOn', nil); if type(cb) == 'function' then pcall(cb, chName, v, ctx) end
		elseif not isOn and wasOn then
			local cb = op:par('onOnToOff', nil); if type(cb) == 'function' then pcall(cb, chName, v, ctx) end
		end
		op.state.prevVal, op.state.wasOn = v, isOn
		return TDDAT.fromTable({{'channel', 'value', 'active'}, {chName, string.format('%.3f', v), tostring(isOn)}})
	end,
})
TDCore.registerOperator('DAT', 'switch', {
	defaults = {index = 1},
	cook = function(op) return op:getInput(math.max(1, math.floor(op:par('index', 1)))) or op:getInput(1) or TDDAT.fromTable({}) end,
})
for _, datAux in ipairs({'clip', 'datexecute', 'error', 'evaluate', 'examine', 'execute', 'in', 'info', 'insert', 'keyboardin', 'lookup', 'mediafileinfo', 'null', 'opexecute', 'out', 'panelexecute', 'parameter', 'parameterexecute', 'pargroupexecute', 'renderpick', 'reorder', 'script', 'web', 'webclient'}) do
	TDCore.registerOperator('DAT', datAux, {defaults = {}, cook = function(op) return op:getInput(1) or TDDAT.fromTable({}) end})
end
return TDDAT
