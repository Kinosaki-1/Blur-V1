--[[
  this is the big built-in catalog of gobos, decals, beam textures, and gifs that come
  ready out of the box with blur v1 , if you want to ship more built-in gifs or beam
  textures with your own fork just add another entry to the tables in here
]]
local catalog = {}

catalog.laserTextures = {
	{name = 'Default (Base Beam)', tex = 'rbxassetid://11528791539', bright = 0.25, le = 1, li = 0, spd = 0, mode = 'Stretch', transparency = 0},
	{name = 'Beam 1', tex = 'rbxassetid://5320395820', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 2', tex = 'rbxassetid://8089452023', bright = 5, le = 1, li = 0, spd = -1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 3', tex = 'rbxassetid://8091408769', bright = 5, le = 1, li = 0, spd = -1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 4', tex = 'rbxassetid://8089467613', bright = 5, le = 1, li = 0, spd = -1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 5', tex = 'rbxassetid://8089421301', bright = 5, le = 1, li = 0, spd = -1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 6', tex = 'rbxassetid://6933806553', bright = 5, le = 1, li = 0, spd = -0.6, len = 1.12, mode = 'Stretch', transparency = 0},
	{name = 'Beam 7', tex = 'rbxassetid://6531295492', bright = 5, le = 1, li = 0, spd = -0.7, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 8', tex = 'rbxassetid://8091475665', bright = 5, le = 1, li = 0, spd = -0.5, len = 0.625, mode = 'Stretch', transparency = 0},
	{name = 'Beam 9', tex = 'rbxassetid://6933783148', bright = 5, le = 1, li = 0, spd = -0.6, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 10', tex = 'rbxassetid://245996148', bright = 5, le = 1, li = 0, spd = -1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 11', tex = 'rbxassetid://8098345726', bright = 5, le = 1, li = 0, spd = -0.5, len = 1.25, mode = 'Stretch', transparency = 0},
	{name = 'Beam 12', tex = 'rbxassetid://5320461870', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 13', tex = 'rbxassetid://8089495857', bright = 5, le = 1, li = 0, spd = -1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 14', tex = 'rbxassetid://6528210403', bright = 5, le = 1, li = 0, spd = -0.6, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 15', tex = 'rbxassetid://5320396458', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 16', tex = 'rbxassetid://5655747881', bright = 5, le = 1, li = 0, spd = -1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 17', tex = 'rbxassetid://5059527230', bright = 5, le = 1, li = 0, spd = 0.1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 18', tex = 'rbxassetid://5697446711', bright = 5, le = 0.3, li = 0, spd = -0.5, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 19', tex = 'rbxassetid://5319760646', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 20', tex = 'rbxassetid://5309397920', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 21', tex = 'rbxassetid://5320409098', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 22', tex = 'rbxassetid://5319767042', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 23', tex = 'rbxassetid://5319763670', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 24', tex = 'rbxassetid://5319764523', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 25', tex = 'rbxassetid://1274380363', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 26', tex = 'rbxassetid://5259350470', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 27', tex = 'rbxassetid://1134824633', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 28', tex = 'rbxassetid://446111271', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 29', tex = 'rbxassetid://5059416965', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 30', tex = 'rbxassetid://5309397437', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 31', tex = 'rbxassetid://5325351689', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 32', tex = 'rbxassetid://5319767945', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 33', tex = 'rbxassetid://5889875399', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 34', tex = 'rbxassetid://5638199267', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 35', tex = 'rbxassetid://241779220', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 36', tex = 'rbxassetid://5319759478', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 37', tex = 'rbxassetid://5319765539', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 38', tex = 'rbxassetid://5319761683', bright = 5, le = 1, li = 0, spd = 0.1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 39', tex = 'rbxassetid://5059556437', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 40', tex = 'rbxassetid://5889857268', bright = 5, le = 0.3, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 41', tex = 'rbxassetid://5319756636', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 42', tex = 'rbxassetid://5889822396', bright = 5, le = 1, li = 0, spd = 0.2, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 43', tex = 'rbxassetid://5320396964', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 44', tex = 'rbxassetid://5259392291', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 45', tex = 'rbxassetid://4975465603', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 46', tex = 'rbxassetid://5889807991', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 47', tex = 'rbxassetid://5638169137', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 48', tex = 'rbxassetid://2382169232', bright = 5, le = 1, li = 0, spd = -1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 49', tex = 'rbxassetid://5311020240', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 50', tex = 'rbxassetid://1274378728', bright = 5, le = 1, li = 0, spd = -1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 51', tex = 'rbxassetid://5309396094', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 52', tex = 'rbxassetid://5638168890', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 53', tex = 'rbxassetid://5311019692', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 54', tex = 'rbxassetid://5311021013', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 55', tex = 'rbxassetid://5638168605', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 56', tex = 'rbxassetid://3186190770', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 57', tex = 'rbxassetid://5638167113', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 58', tex = 'rbxassetid://5259455940', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 59', tex = 'rbxassetid://79443127', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 60', tex = 'rbxassetid://5259589000', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 61', tex = 'rbxassetid://5320401463', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 62', tex = 'rbxassetid://123310848', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 63', tex = 'rbxassetid://5259486177', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 64', tex = 'rbxassetid://457102813', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 65', tex = 'rbxassetid://5320407484', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 66', tex = 'rbxassetid://5320399816', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 67', tex = 'rbxassetid://5320400553', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 68', tex = 'rbxassetid://5889822044', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 69', tex = 'rbxassetid://5320411483', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 70', tex = 'rbxassetid://5638167770', bright = 5, le = 1, li = 0, spd = 3, len = 2.62, mode = 'Stretch', transparency = 0},
	{name = 'Beam 71', tex = 'rbxassetid://5320395241', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 72', tex = 'rbxassetid://5311021681', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 73', tex = 'rbxassetid://5320412694', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 74', tex = 'rbxassetid://5320412027', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 75', tex = 'rbxassetid://5059575678', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 76', tex = 'rbxassetid://5320460025', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 77', tex = 'rbxassetid://5059545109', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 78', tex = 'rbxassetid://5309396574', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 79', tex = 'rbxassetid://5259318941', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 80', tex = 'rbxassetid://4979919970', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 81', tex = 'rbxassetid://3517446796', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 82', tex = 'rbxassetid://3517446796', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 83', tex = 'rbxassetid://5259529792', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 84', tex = 'rbxassetid://5259508588', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 85', tex = 'rbxassetid://5638169715', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 86', tex = 'rbxassetid://5319757616', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
	{name = 'Beam 87', tex = 'rbxassetid://5638170046', bright = 5, le = 1, li = 0, spd = 1, len = 1, mode = 'Stretch', transparency = 0},
}

catalog.colorbarSwatches = {
	{name = 'pure white', c1 = {248, 249, 248}, c2 = {248, 249, 248}},
	{name = 'ice green', c1 = {255, 255, 255}, c2 = {0, 255, 0}},
	{name = 'red / blue', c1 = {255, 0, 0}, c2 = {0, 0, 255}},
	{name = 'sky ice', c1 = {0, 170, 255}, c2 = {255, 255, 255}},
	{name = 'mint cyan', c1 = {0, 255, 0}, c2 = {0, 170, 255}},
	{name = 'solar fire', c1 = {255, 213, 0}, c2 = {255, 0, 0}},
	{name = 'magenta white', c1 = {255, 0, 255}, c2 = {255, 255, 255}},
	{name = 'gold blue', c1 = {255, 213, 0}, c2 = {0, 0, 255}},
	{name = 'deep sky', c1 = {0, 0, 255}, c2 = {0, 170, 255}},
	{name = 'ultraviolet', c1 = {128, 0, 255}, c2 = {0, 0, 255}},
	{name = 'neon acid', c1 = {0, 255, 0}, c2 = {128, 0, 255}},
	{name = 'crimson ice', c1 = {255, 0, 0}, c2 = {255, 255, 255}},
	{name = 'lime gold', c1 = {255, 213, 0}, c2 = {0, 255, 0}},
	{name = 'warm white', c1 = {255, 255, 255}, c2 = {255, 213, 0}},
	{name = 'synthwave', c1 = {0, 170, 255}, c2 = {255, 0, 255}},
	{name = 'sunset sky', c1 = {0, 170, 255}, c2 = {255, 213, 0}},
	{name = 'amber flame', c1 = {255, 128, 0}, c2 = {255, 213, 0}},
	{name = 'hot pink', c1 = {255, 0, 255}, c2 = {255, 213, 0}},
	{name = 'plasma', c1 = {128, 0, 255}, c2 = {255, 0, 0}},
}

catalog.themes = {
	{id = 'default', name = 'Default (Dark)', wallpaper = '', transparency = 1, accent = {255, 255, 255}, thumb = ''},
}

catalog.gifs = {
	{name = 'Example', preview = 'rbxassetid://3528512681', category = 'generic', sheets = {{image = 'rbxassetid://3528512681', fps = 24, fpr = 6, frames = 26}}},
	{name = 'Multiple sprites', preview = 'rbxassetid://5138441857', category = 'generic', sheets = {{image = 'rbxassetid://5138441857', fps = 2, fpr = 4, frames = 20}, {image = 'rbxassetid://3528512681', fps = 24, fpr = 6, frames = 26}}},
	{name = 'Black and White 4', preview = 'rbxassetid://106165932626986', category = 'black/white', sheets = {{image = 'rbxassetid://106165932626986', fps = 25, fpr = 5, frames = 24}}},
	{name = 'Black and White 5', preview = 'rbxassetid://129281896672721', category = 'black/white', sheets = {{image = 'rbxassetid://129281896672721', fps = 50, fpr = 7, frames = 45}}},
	{name = 'blackwhite2', preview = 'rbxassetid://106165932626986', category = 'black/white', sheets = {{image = 'rbxassetid://106165932626986', fps = 25, fpr = 5, frames = 24}}},
	{name = 'blackwhite_planes', preview = 'rbxassetid://109662483104995', category = 'black/white', sheets = {{image = 'rbxassetid://109662483104995', fps = 50, fpr = 8, frames = 60}, {image = 'rbxassetid://112661354321769', fps = 50, fpr = 8, frames = 60}, {image = 'rbxassetid://93164492722937', fps = 50, fpr = 8, frames = 60}}},
	{name = 'blackwhite3', preview = 'rbxassetid://129281896672721', category = 'black/white', sheets = {{image = 'rbxassetid://129281896672721', fps = 33, fpr = 7, frames = 45}}},
	{name = 'blackwhite4', preview = 'rbxassetid://124507119740884', category = 'black/white', sheets = {{image = 'rbxassetid://124507119740884', fps = 33, fpr = 8, frames = 60}, {image = 'rbxassetid://94573346063037', fps = 33, fpr = 8, frames = 60}, {image = 'rbxassetid://140103247245303', fps = 33, fpr = 8, frames = 60}}},
	{name = 'blue', preview = 'rbxassetid://129102838324842', category = 'blue', sheets = {{image = 'rbxassetid://129102838324842', fps = 17, fpr = 7, frames = 40}}},
	{name = 'blue_raindrops', preview = 'rbxassetid://133457184076329', category = 'blue', sheets = {{image = 'rbxassetid://133457184076329', fps = 33, fpr = 5, frames = 18}}},
	{name = 'blue_water2', preview = 'rbxassetid://80743680900982', category = 'blue', sheets = {{image = 'rbxassetid://80743680900982', fps = 25, fpr = 6, frames = 36}, {image = 'rbxassetid://115146380983605', fps = 25, fpr = 6, frames = 36}}},
	{name = 'blue_wave', preview = 'rbxassetid://117526342261974', category = 'blue', sheets = {{image = 'rbxassetid://117526342261974', fps = 25, fpr = 7, frames = 48}, {image = 'rbxassetid://107673828198883', fps = 25, fpr = 7, frames = 48}, {image = 'rbxassetid://110555896590676', fps = 25, fpr = 7, frames = 48}}},
	{name = 'blue2', preview = 'rbxassetid://128789877020847', category = 'blue', sheets = {{image = 'rbxassetid://128789877020847', fps = 33, fpr = 7, frames = 45}}},
	{name = 'bright_circle', preview = 'rbxassetid://89225758267058', category = 'general', sheets = {{image = 'rbxassetid://89225758267058', fps = 25, fpr = 8, frames = 50}}},
	{name = 'flashing_circle', preview = 'rbxassetid://113651073475299', category = 'general', sheets = {{image = 'rbxassetid://113651073475299', fps = 25, fpr = 5, frames = 24}}},
	{name = 'flashing_circle2', preview = 'rbxassetid://128294603718809', category = 'general', sheets = {{image = 'rbxassetid://128294603718809', fps = 14, fpr = 4, frames = 16}}},
	{name = 'hexagons', preview = 'rbxassetid://139327484192976', category = 'general', sheets = {{image = 'rbxassetid://139327484192976', fps = 33, fpr = 6, frames = 30}}},
	{name = 'oilspill', preview = 'rbxassetid://71865685617790', category = 'general', sheets = {{image = 'rbxassetid://71865685617790', fps = 25, fpr = 6, frames = 36}, {image = 'rbxassetid://117525630600651', fps = 25, fpr = 6, frames = 36}}},
	{name = 'pink_arrowsup', preview = 'rbxassetid://79154323282393', category = 'pink/purple', sheets = {{image = 'rbxassetid://79154323282393', fps = 25, fpr = 6, frames = 32}}},
	{name = 'pink_lines', preview = 'rbxassetid://128585391372948', category = 'pink/purple', sheets = {{image = 'rbxassetid://128585391372948', fps = 25, fpr = 6, frames = 36}, {image = 'rbxassetid://97367598171208', fps = 25, fpr = 6, frames = 36}}},
	{name = 'pink_pixelwave', preview = 'rbxassetid://87138709540839', category = 'pink/purple', sheets = {{image = 'rbxassetid://87138709540839', fps = 20, fpr = 4, frames = 16}}},
	{name = 'purple_effect', preview = 'rbxassetid://76438734885767', category = 'pink/purple', sheets = {{image = 'rbxassetid://76438734885767', fps = 25, fpr = 6, frames = 36}, {image = 'rbxassetid://73657830110511', fps = 25, fpr = 6, frames = 36}}},
	{name = 'purple_stars', preview = 'rbxassetid://98148137884269', category = 'pink/purple', sheets = {{image = 'rbxassetid://98148137884269', fps = 14, fpr = 8, frames = 60}, {image = 'rbxassetid://101041773630590', fps = 14, fpr = 8, frames = 60}, {image = 'rbxassetid://137124805135226', fps = 14, fpr = 8, frames = 60}}},
	{name = 'purplewhite', preview = 'rbxassetid://112477002787491', category = 'pink/purple', sheets = {{image = 'rbxassetid://112477002787491', fps = 33, fpr = 8, frames = 50}}},
	{name = 'red_circle', preview = 'rbxassetid://80460088530609', category = 'general', sheets = {{image = 'rbxassetid://80460088530609', fps = 25, fpr = 7, frames = 40}}},
	{name = 'red_falling', preview = 'rbxassetid://110014936924035', category = 'general', sheets = {{image = 'rbxassetid://110014936924035', fps = 25, fpr = 7, frames = 48}, {image = 'rbxassetid://94914955832928', fps = 25, fpr = 7, frames = 48}, {image = 'rbxassetid://90973275335677', fps = 25, fpr = 7, frames = 48}}},
	{name = 'red_planes', preview = 'rbxassetid://131652883839534', category = 'general', sheets = {{image = 'rbxassetid://131652883839534', fps = 33, fpr = 8, frames = 54}}},
	{name = 'redwhite', preview = 'rbxassetid://73591005412347', category = 'general', sheets = {{image = 'rbxassetid://73591005412347', fps = 50, fpr = 6, frames = 31}}},
	{name = 'rgb_static', preview = 'rbxassetid://90031489876776', category = 'general', sheets = {{image = 'rbxassetid://90031489876776', fps = 33, fpr = 6, frames = 30}}},
	{name = 'space', preview = 'rbxassetid://129215558150497', category = 'black/white', sheets = {{image = 'rbxassetid://129215558150497', fps = 33, fpr = 8, frames = 50}, {image = 'rbxassetid://111612795384124', fps = 33, fpr = 8, frames = 50}}},
	{name = 'white glow', preview = 'rbxassetid://108710347279114', category = 'black/white', sheets = {{image = 'rbxassetid://108710347279114', fps = 25, fpr = 7, frames = 48}}},
	{name = 'yellow', preview = 'rbxassetid://124578017209635', category = 'general', sheets = {{image = 'rbxassetid://124578017209635', fps = 14, fpr = 8, frames = 60}, {image = 'rbxassetid://125824988424097', fps = 14, fpr = 8, frames = 60}, {image = 'rbxassetid://104523176261034', fps = 14, fpr = 8, frames = 60}}},
	{name = 'yellowblue_circle', preview = 'rbxassetid://102303358292588', category = 'general', sheets = {{image = 'rbxassetid://102303358292588', fps = 20, fpr = 5, frames = 24}}},
}

catalog.effectPresets = {

	{
		id = 'circle', name = 'Circle', category = 'movement', reqAttrs = {'pan', 'tilt'},
		desc = 'Smooth sine pan + cosine tilt orbit',
		data = {name = 'Circle', layers = {
			{attribute = 'pan', form = 'sine', scale = 'relative', rangeFrom = -45, rangeTo = 45, phaseFrom = 0, phaseTo = 360, fade = 0.4, revert = true},
			{attribute = 'tilt', form = 'cosine', scale = 'relative', rangeFrom = -35, rangeTo = 35, phaseFrom = 0, phaseTo = 360, fade = 0.4, revert = true},
		}},
	},
	{
		id = 'circle_rev', name = 'Circle Reverse', category = 'movement', reqAttrs = {'pan', 'tilt'},
		desc = 'Counter-clockwise orbit (reverse pan)',
		data = {name = 'Circle Reverse', layers = {
			{attribute = 'pan', form = 'sine', scale = 'relative', rangeFrom = -45, rangeTo = 45, phaseFrom = 0, phaseTo = 360, direction = -1, fade = 0.4, revert = true},
			{attribute = 'tilt', form = 'cosine', scale = 'relative', rangeFrom = -35, rangeTo = 35, phaseFrom = 0, phaseTo = 360, fade = 0.4, revert = true},
		}},
	},
	{
		id = 'circle_eo', name = 'Circle Odd/Even', category = 'movement', reqAttrs = {'pan', 'tilt'},
		desc = 'Opposing 180-deg phase odd/even circles (Alpha E/O)',
		data = {name = 'Circle Odd/Even', layers = {
			{attribute = 'pan', form = 'sine', scale = 'relative', rangeFrom = -45, rangeTo = 45, phaseFrom = 0, phaseTo = 180, blocks = 1, fade = 0.4, revert = true},
			{attribute = 'tilt', form = 'cosine', scale = 'relative', rangeFrom = -35, rangeTo = 35, phaseFrom = 0, phaseTo = 180, blocks = 1, fade = 0.4, revert = true},
		}},
	},
	{
		id = 'ballyhoo', name = 'Ballyhoo (Figure 8)', category = 'movement', reqAttrs = {'pan', 'tilt'},
		desc = 'Classic double-frequency figure-8 crowd sweep',
		data = {name = 'Ballyhoo', layers = {
			{attribute = 'pan', form = 'wavy sine', scale = 'relative', rangeFrom = -55, rangeTo = 55, phaseFrom = 0, phaseTo = 360, fade = 0.5, revert = true},
			{attribute = 'tilt', form = 'sine', scale = 'relative', rangeFrom = -40, rangeTo = 40, phaseFrom = 0, phaseTo = 720, fade = 0.5, revert = true},
		}},
	},
	{
		id = 'tilt_sine', name = 'Tilt Wave', category = 'movement', reqAttrs = {'tilt'},
		desc = 'Smooth vertical tilt wave across rig',
		data = {name = 'Tilt Wave', layers = {
			{attribute = 'tilt', form = 'sine', scale = 'relative', rangeFrom = -55, rangeTo = 55, phaseFrom = 0, phaseTo = 360, fade = 0.4, revert = true},
		}},
	},
	{
		id = 'tilt_wings', name = 'Tilt Mirror (Wings)', category = 'movement', reqAttrs = {'tilt'},
		desc = 'Symmetrical center-out tilt sweep (Alpha Tilt E/O)',
		data = {name = 'Tilt Mirror', layers = {
			{attribute = 'tilt', form = 'sine', scale = 'relative', rangeFrom = -55, rangeTo = 55, phaseFrom = 0, phaseTo = 180, wings = 2, fade = 0.4, revert = true},
		}},
	},
	{
		id = 'tilt_bump', name = 'Tilt Snap Bump', category = 'movement', reqAttrs = {'tilt'},
		desc = 'Punchy beat-synced upward tilt bump',
		data = {name = 'Tilt Snap', layers = {
			{attribute = 'tilt', form = 'bump', scale = 'relative', rangeFrom = -45, rangeTo = 45, phaseFrom = 0, phaseTo = 180, fade = 0.2, revert = true},
		}},
	},
	{
		id = 'tilt_swing', name = 'Tilt Swing', category = 'movement', reqAttrs = {'tilt'},
		desc = 'Half-cycle asymmetric swing bounce',
		data = {name = 'Tilt Swing', layers = {
			{attribute = 'tilt', form = 'swing', scale = 'relative', rangeFrom = -50, rangeTo = 50, phaseFrom = 0, phaseTo = 360, fade = 0.35, revert = true},
		}},
	},
	{
		id = 'pan_sweep', name = 'Pan Sweep', category = 'movement', reqAttrs = {'pan'},
		desc = 'Wide horizontal pan wave across fixtures',
		data = {name = 'Pan Sweep', layers = {
			{attribute = 'pan', form = 'sine', scale = 'relative', rangeFrom = -70, rangeTo = 70, phaseFrom = 0, phaseTo = 360, fade = 0.4, revert = true},
		}},
	},
	{
		id = 'pan_fan', name = 'Pan Fan (Wings)', category = 'movement', reqAttrs = {'pan'},
		desc = 'Mirrored inward/outward pan fan (Alpha Pan E/O)',
		data = {name = 'Pan Fan', layers = {
			{attribute = 'pan', form = 'sine', scale = 'relative', rangeFrom = -65, rangeTo = 65, phaseFrom = 0, phaseTo = 180, wings = 2, fade = 0.4, revert = true},
		}},
	},
	{
		id = 'pan_random', name = 'Pan Jitter Random', category = 'movement', reqAttrs = {'pan'},
		desc = 'Chaotic random horizontal movement',
		data = {name = 'Pan Random', layers = {
			{attribute = 'pan', form = 'random', scale = 'relative', rangeFrom = -70, rangeTo = 70, phaseFrom = 0, phaseTo = 360, fade = 0.2, revert = true},
		}},
	},
	{
		id = 'flyout', name = 'Flyout', category = 'movement', reqAttrs = {'tilt', 'dim'},
		desc = 'Alpha Flyout: tilt lifts up while dimmer bumps in',
		data = {name = 'Flyout', layers = {
			{attribute = 'tilt', form = 'ramp+', scale = 'relative', rangeFrom = -60, rangeTo = 25, phaseFrom = 0, phaseTo = 180, fade = 0.15, revert = true},
			{attribute = 'dim', form = 'bump', scale = 'absolute', rangeFrom = 0, rangeTo = 100, phaseFrom = 0, phaseTo = 180, fade = 0.1, revert = true},
		}},
	},
	{
		id = 'flyin', name = 'Flyin', category = 'movement', reqAttrs = {'tilt', 'dim'},
		desc = 'Alpha Flyin: tilt drops down with dimmer pulse',
		data = {name = 'Flyin', layers = {
			{attribute = 'tilt', form = 'ramp-', scale = 'relative', rangeFrom = -60, rangeTo = 25, phaseFrom = 0, phaseTo = 180, fade = 0.15, revert = true},
			{attribute = 'dim', form = 'bump', scale = 'absolute', rangeFrom = 0, rangeTo = 100, phaseFrom = 0, phaseTo = 180, fade = 0.1, revert = true},
		}},
	},
	{
		id = 'flyout_diag', name = 'Flyout Diagonal', category = 'movement', reqAttrs = {'pan', 'tilt', 'dim'},
		desc = 'Cross-stage diagonal ramp + dimmer accent',
		data = {name = 'Flyout Diag', layers = {
			{attribute = 'pan', form = 'ramp+', scale = 'relative', rangeFrom = -50, rangeTo = 50, phaseFrom = 0, phaseTo = 180, wings = 2, fade = 0.15, revert = true},
			{attribute = 'tilt', form = 'ramp+', scale = 'relative', rangeFrom = -55, rangeTo = 25, phaseFrom = 0, phaseTo = 180, fade = 0.15, revert = true},
			{attribute = 'dim', form = 'bump', scale = 'absolute', rangeFrom = 0, rangeTo = 100, phaseFrom = 0, phaseTo = 180, fade = 0.1, revert = true},
		}},
	},
	{
		id = 'diag_scan', name = 'Diagonal X-Scan', category = 'movement', reqAttrs = {'pan', 'tilt'},
		desc = 'Triangle ramp X-pattern pan/tilt scan (Alpha Diag)',
		data = {name = 'Diag Scan', layers = {
			{attribute = 'pan', form = 'ramp', scale = 'relative', rangeFrom = -55, rangeTo = 55, phaseFrom = 0, phaseTo = 360, fade = 0.3, revert = true},
			{attribute = 'tilt', form = 'ramp', scale = 'relative', rangeFrom = -40, rangeTo = 40, phaseFrom = 0, phaseTo = 360, fade = 0.3, revert = true},
		}},
	},
	{
		id = 'spin_carousel', name = 'Spin Carousel', category = 'movement', reqAttrs = {'spin'},
		desc = 'Continuous 360-deg spin ramp (Bars / Spinners)',
		data = {name = 'Spin Carousel', layers = {
			{attribute = 'spin', form = 'ramp+', scale = 'absolute', rangeFrom = -180, rangeTo = 180, phaseFrom = 0, phaseTo = 180, fade = 0.25, revert = true},
		}},
	},

	{
		id = 'dim_pwm_chase', name = 'PWM Chase (O/X)', category = 'dimmer', reqAttrs = {'dim'},
		desc = 'Crisp Blur square chase across fixtures',
		data = {name = 'PWM Chase', layers = {
			{attribute = 'dim', form = 'pwm', scale = 'absolute', rangeFrom = 0, rangeTo = 100, phaseFrom = 0, phaseTo = 360, width = 35, fade = 0.05, revert = true},
		}},
	},
	{
		id = 'dim_eo_flash', name = 'Odd / Even Toggle', category = 'dimmer', reqAttrs = {'dim'},
		desc = 'Alternating 50/50 odd-even flash (Alpha E/O Flash)',
		data = {name = 'Odd/Even Flash', layers = {
			{attribute = 'dim', form = 'pwm', scale = 'absolute', rangeFrom = 0, rangeTo = 100, phaseFrom = 0, phaseTo = 180, width = 50, blocks = 1, fade = 0.05, revert = true},
		}},
	},
	{
		id = 'dim_wings_in', name = 'Symmetrical In (>{}<)', category = 'dimmer', reqAttrs = {'dim'},
		desc = 'Mirrored outer-to-center bump chase (Alpha -}{-)',
		data = {name = 'Bump In', layers = {
			{attribute = 'dim', form = 'bump', scale = 'absolute', rangeFrom = 0, rangeTo = 100, phaseFrom = 0, phaseTo = 180, wings = 2, fade = 0.15, revert = true},
		}},
	},
	{
		id = 'dim_wings_out', name = 'Center Out (<->)', category = 'dimmer', reqAttrs = {'dim'},
		desc = 'Mirrored center-out bump explosion (Alpha {--})',
		data = {name = 'Center Out', layers = {
			{attribute = 'dim', form = 'bump', scale = 'absolute', rangeFrom = 0, rangeTo = 100, phaseFrom = 0, phaseTo = 180, wings = 2, direction = -1, fade = 0.15, revert = true},
		}},
	},
	{
		id = 'dim_sine_wave', name = 'Sine Dimmer Wave', category = 'dimmer', reqAttrs = {'dim'},
		desc = 'Smooth breathing sine intensity wave',
		data = {name = 'Sine Dim Wave', layers = {
			{attribute = 'dim', form = 'sine', scale = 'absolute', rangeFrom = 0, rangeTo = 100, phaseFrom = 0, phaseTo = 360, fade = 0.25, revert = true},
		}},
	},
	{
		id = 'dim_rfade', name = 'Snap Decay (RFade)', category = 'dimmer', reqAttrs = {'dim'},
		desc = 'Instant hit at 100pct with smooth sawtooth fade-down',
		data = {name = 'Snap Decay', layers = {
			{attribute = 'dim', form = 'ramp-', scale = 'absolute', rangeFrom = 0, rangeTo = 100, phaseFrom = 0, phaseTo = 360, fade = 0.1, revert = true},
		}},
	},
	{
		id = 'dim_ramp_up', name = 'Ramp Build Up', category = 'dimmer', reqAttrs = {'dim'},
		desc = 'Rising sawtooth swell cutting sharply at peak',
		data = {name = 'Ramp Build', layers = {
			{attribute = 'dim', form = 'ramp+', scale = 'absolute', rangeFrom = 0, rangeTo = 100, phaseFrom = 0, phaseTo = 360, fade = 0.1, revert = true},
		}},
	},
	{
		id = 'fast_strobe', name = 'Fast Strobe', category = 'dimmer', reqAttrs = {'dim'},
		desc = 'High-energy 260 BPM narrow PWM dimmer strobe',
		data = {name = 'Fast Strobe', layers = {
			{attribute = 'dim', form = 'pwm', scale = 'absolute', rangeFrom = 0, rangeTo = 100, phaseFrom = 0, phaseTo = 0, bpm = 260, bpmCustom = true, width = 22, fade = 0, revert = true},
		}},
	},
	{
		id = 'random_strobe', name = 'Random Strobe Sparkle', category = 'dimmer', reqAttrs = {'dim'},
		desc = 'Chaotic 220 BPM randomized fixture sparkle',
		data = {name = 'Rand Sparkle', layers = {
			{attribute = 'dim', form = 'random', scale = 'absolute', rangeFrom = 0, rangeTo = 100, phaseFrom = 0, phaseTo = 360, bpm = 220, bpmCustom = true, fade = 0, revert = true},
		}},
	},
	{
		id = 'single_shot_sweep', name = 'Single Shot Bump >>', category = 'dimmer', reqAttrs = {'dim'},
		desc = 'One-shot directional flash wave across selection',
		data = {name = '1-Shot Sweep', layers = {
			{attribute = 'dim', form = 'bump', scale = 'absolute', rangeFrom = 0, rangeTo = 100, phaseFrom = 0, phaseTo = 360, bpm = 140, bpmCustom = true, singleShot = true, revert = true},
		}},
	},
	{
		id = 'shutter_strobe', name = 'Shutter Strobe (Live)', category = 'dimmer', reqAttrs = {'shutter'},
		desc = 'Electronic shutter PWM strobe preserving live dimmer level',
		data = {name = 'Shutter Strobe', layers = {
			{attribute = 'shutter', form = 'pwm', scale = 'absolute', rangeFrom = 10, rangeTo = 100, phaseFrom = 0, phaseTo = 30, bpm = 240, bpmCustom = true, width = 28, fade = 0, revert = true},
		}},
	},

	{
		id = 'rainbow_wave', name = 'Rainbow Wave', category = 'color', reqAttrs = {'hue', 'saturation'},
		desc = 'Classic full-spectrum flowing rainbow sweep (Alpha RNBW)',
		data = {name = 'Rainbow Wave', layers = {
			{attribute = 'hue', form = 'ramp+', scale = 'absolute', rangeFrom = 0, rangeTo = 100, phaseFrom = 0, phaseTo = 360, fade = 0.25, revert = true},
			{attribute = 'saturation', form = 'flat+', scale = 'absolute', rangeFrom = 100, rangeTo = 100, phaseFrom = 0, phaseTo = 0, revert = true},
		}},
	},
	{
		id = 'rainbow_wings', name = 'Rainbow Symmetrical', category = 'color', reqAttrs = {'hue', 'saturation'},
		desc = 'Mirrored rainbow ripple from outer edges to center',
		data = {name = 'Rainbow Mirror', layers = {
			{attribute = 'hue', form = 'ramp+', scale = 'absolute', rangeFrom = 0, rangeTo = 100, phaseFrom = 0, phaseTo = 180, wings = 2, fade = 0.25, revert = true},
			{attribute = 'saturation', form = 'flat+', scale = 'absolute', rangeFrom = 100, rangeTo = 100, phaseFrom = 0, phaseTo = 0, revert = true},
		}},
	},
	{
		id = 'color_white_flash', name = 'Color <-> White Snap', category = 'color', reqAttrs = {'saturation'},
		desc = 'Crisp PWM white hits interrupting current color (Alpha CLR1 <= W)',
		data = {name = 'Color/White Snap', layers = {
			{attribute = 'saturation', form = 'pwm', scale = 'absolute', rangeFrom = 0, rangeTo = 100, phaseFrom = 0, phaseTo = 360, width = 65, fade = 0.05, revert = true},
		}},
	},
	{
		id = 'color_white_fade', name = 'Color -> White Glow', category = 'color', reqAttrs = {'saturation'},
		desc = 'Smooth sine pastel glow pulse (Alpha CLR1 >> WHITE)',
		data = {name = 'White Glow', layers = {
			{attribute = 'saturation', form = 'sine', scale = 'absolute', rangeFrom = 15, rangeTo = 100, phaseFrom = 0, phaseTo = 180, fade = 0.2, revert = true},
		}},
	},
	{
		id = 'color_sweep_two', name = 'Two-Color Sweep', category = 'color', reqAttrs = {'red', 'green', 'blue'},
		desc = 'Live editable L -> H two-color RGB sweep (change L / H in Encoder, Spectrum, or Color Pool)',
		data = {name = 'Color Sweep', layers = {
			{attribute = 'red', form = 'sine', scale = 'absolute', rangeFrom = '.../sweep/L#r', rangeTo = '.../sweep/H#r', phaseFrom = 0, phaseTo = 360, fade = 0.25, revert = true},
			{attribute = 'green', form = 'sine', scale = 'absolute', rangeFrom = '.../sweep/L#g', rangeTo = '.../sweep/H#g', phaseFrom = 0, phaseTo = 360, fade = 0.25, revert = true},
			{attribute = 'blue', form = 'sine', scale = 'absolute', rangeFrom = '.../sweep/L#b', rangeTo = '.../sweep/H#b', phaseFrom = 0, phaseTo = 360, fade = 0.25, revert = true},
		}},
	},
	{
		id = 'color_sweep_pulse', name = 'Two-Color Snap', category = 'color', reqAttrs = {'red', 'green', 'blue'},
		desc = 'Crisp L -> H two-color PWM chase (change L / H live anywhere)',
		data = {name = 'Two-Color Snap', layers = {
			{attribute = 'red', form = 'pwm', scale = 'absolute', rangeFrom = '.../sweep/L#r', rangeTo = '.../sweep/H#r', phaseFrom = 0, phaseTo = 360, blocks = 2, width = 50, fade = 0.08, revert = true},
			{attribute = 'green', form = 'pwm', scale = 'absolute', rangeFrom = '.../sweep/L#g', rangeTo = '.../sweep/H#g', phaseFrom = 0, phaseTo = 360, blocks = 2, width = 50, fade = 0.08, revert = true},
			{attribute = 'blue', form = 'pwm', scale = 'absolute', rangeFrom = '.../sweep/L#b', rangeTo = '.../sweep/H#b', phaseFrom = 0, phaseTo = 360, blocks = 2, width = 50, fade = 0.08, revert = true},
		}},
	},
	{
		id = 'police_two_tone', name = 'Red / Blue Strobe', category = 'color', reqAttrs = {'hue', 'saturation'},
		desc = 'Split-rig alternating red & blue PWM strobe',
		data = {name = 'Red/Blue Strobe', layers = {
			{attribute = 'hue', form = 'pwm', scale = 'absolute', rangeFrom = 0, rangeTo = 66, phaseFrom = 0, phaseTo = 180, blocks = 2, width = 50, bpm = 180, bpmCustom = true, revert = true},
			{attribute = 'saturation', form = 'flat+', scale = 'absolute', rangeFrom = 100, rangeTo = 100, phaseFrom = 0, phaseTo = 0, revert = true},
		}},
	},
	{
		id = 'rgb_random_cycle', name = 'RGB Random Cycle', category = 'color', reqAttrs = {'hue', 'saturation'},
		desc = 'Fast random RGB color hits across rig',
		data = {name = 'RGB Rand Cycle', layers = {
			{attribute = 'hue', form = 'random', scale = 'absolute', rangeFrom = 0, rangeTo = 100, phaseFrom = 0, phaseTo = 360, bpm = 200, bpmCustom = true, revert = true},
			{attribute = 'saturation', form = 'flat+', scale = 'absolute', rangeFrom = 100, rangeTo = 100, phaseFrom = 0, phaseTo = 0, revert = true},
		}},
	},

	{
		id = 'zoom_breath', name = 'Zoom Breath (In/Out)', category = 'optic', reqAttrs = {'zoom'},
		desc = 'Smooth wide-to-tight beam zoom breathing wave',
		data = {name = 'Zoom Breath', layers = {
			{attribute = 'zoom', form = 'sine', scale = 'absolute', rangeFrom = 10, rangeTo = 95, phaseFrom = 0, phaseTo = 360, fade = 0.3, revert = true},
		}},
	},
	{
		id = 'zoom_snap_eo', name = 'Zoom Snap Odd/Even', category = 'optic', reqAttrs = {'zoom'},
		desc = 'Crisp beam punch toggling narrow/wide beams (Alpha ZOOM E/O)',
		data = {name = 'Zoom Snap E/O', layers = {
			{attribute = 'zoom', form = 'pwm', scale = 'absolute', rangeFrom = 8, rangeTo = 92, phaseFrom = 0, phaseTo = 180, wings = 2, width = 50, revert = true},
		}},
	},
	{
		id = 'iris_pulse', name = 'Iris Heartbeat', category = 'optic', reqAttrs = {'iris'},
		desc = 'Profile beam tightening/opening iris bump pulse',
		data = {name = 'Iris Pulse', layers = {
			{attribute = 'iris', form = 'bump', scale = 'absolute', rangeFrom = 18, rangeTo = 100, phaseFrom = 0, phaseTo = 180, fade = 0.2, revert = true},
		}},
	},
	{
		id = 'gobo_spin_rev', name = 'Gobo Spin Bounce', category = 'optic', reqAttrs = {'gobo spin'},
		desc = 'Reversing ramp gobo wheel rotation sweep',
		data = {name = 'Gobo Spin Bounce', layers = {
			{attribute = 'gobo spin', form = 'ramp', scale = 'absolute', rangeFrom = -85, rangeTo = 85, phaseFrom = 0, phaseTo = 180, bounce = true, bpm = 40, bpmCustom = true, fade = 0.25, revert = true},
		}},
	},
	{
		id = 'hoist_wave', name = 'Hoist Elevation Wave', category = 'optic', reqAttrs = {'height'},
		desc = 'Smooth vertical sine wave across chain hoists',
		data = {name = 'Hoist Wave', layers = {
			{attribute = 'height', form = 'sine', scale = 'absolute', rangeFrom = 0, rangeTo = 15, phaseFrom = 0, phaseTo = 360, bpm = 40, bpmCustom = true, fade = 0.5, revert = true},
		}},
	},

	{
		id = 'pat_odd', name = 'Pattern: Odd Only', category = 'dimmer', reqAttrs = {'dim'},
		desc = 'Applies dimmer pulse exclusively to odd fixtures',
		data = {name = 'Odd Pulse', layers = {
			{attribute = 'dim', form = 'sine', scale = 'absolute', pattern = 'odd', rangeFrom = 0, rangeTo = 100, phaseFrom = 0, phaseTo = 360, fade = 0.2, revert = true},
		}},
	},
	{
		id = 'pat_even', name = 'Pattern: Even Only', category = 'dimmer', reqAttrs = {'dim'},
		desc = 'Applies dimmer pulse exclusively to even fixtures',
		data = {name = 'Even Pulse', layers = {
			{attribute = 'dim', form = 'sine', scale = 'absolute', pattern = 'even', rangeFrom = 0, rangeTo = 100, phaseFrom = 0, phaseTo = 360, fade = 0.2, revert = true},
		}},
	},
	{
		id = 'pat_left', name = 'Pattern: Left Side', category = 'dimmer', reqAttrs = {'dim'},
		desc = 'Applies dimmer chase to the left half of fixtures',
		data = {name = 'Left Wipe', layers = {
			{attribute = 'dim', form = 'bump', scale = 'absolute', pattern = 'left', rangeFrom = 0, rangeTo = 100, phaseFrom = 0, phaseTo = 180, fade = 0.15, revert = true},
		}},
	},
	{
		id = 'pat_right', name = 'Pattern: Right Side', category = 'dimmer', reqAttrs = {'dim'},
		desc = 'Applies dimmer chase to the right half of fixtures',
		data = {name = 'Right Wipe', layers = {
			{attribute = 'dim', form = 'bump', scale = 'absolute', pattern = 'right', rangeFrom = 0, rangeTo = 100, phaseFrom = 0, phaseTo = 180, fade = 0.15, revert = true},
		}},
	},
	{
		id = 'pat_in', name = 'Pattern: Center In', category = 'dimmer', reqAttrs = {'dim'},
		desc = 'Focuses effect on the inner center fixtures',
		data = {name = 'In Sweep', layers = {
			{attribute = 'dim', form = 'sine', scale = 'absolute', pattern = 'in', rangeFrom = 0, rangeTo = 100, phaseFrom = 0, phaseTo = 180, fade = 0.2, revert = true},
		}},
	},
	{
		id = 'pat_out', name = 'Pattern: Outer Wings', category = 'dimmer', reqAttrs = {'dim'},
		desc = 'Focuses effect on the outer edge fixtures',
		data = {name = 'Out Sweep', layers = {
			{attribute = 'dim', form = 'sine', scale = 'absolute', pattern = 'out', rangeFrom = 0, rangeTo = 100, phaseFrom = 0, phaseTo = 180, fade = 0.2, revert = true},
		}},
	},
	{
		id = 'pat_random', name = 'Pattern: Random Sub-Set', category = 'dimmer', reqAttrs = {'dim'},
		desc = 'Runs effect on a randomized half of the selected fixtures',
		data = {name = 'Random Subset', layers = {
			{attribute = 'dim', form = 'bump', scale = 'absolute', pattern = 'random', rangeFrom = 0, rangeTo = 100, phaseFrom = 0, phaseTo = 360, fade = 0.15, revert = true},
		}},
	},
	}

return catalog
