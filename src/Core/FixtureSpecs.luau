--[[
  so this file defines all the fixture profiles and how blur auto-detects what each
  fixture can do (moving spot, wash, par, pixel bar, laser, display, etc.) ,
  when you drop a model with a 'use' folder into Rig.main blur reads these specs to know
  which attributes (dim, pan, tilt, zoom, iris, gobo, pixels) it supports automatically
]]
local function makeProfileDef(pathName, brightness)
	return {
		path = pathName,
		category = 'main',
		modules = {
			main = {
				count = 'whole',
				attributes = {
					dim = {
						paths = {
							part = {'use/lamps/beam', 'use/lamps/gobo', 'use/lamp'},
							light = {'use/lamps/beam/light', 'use/lamps/gobo/light', 'use/lamp/light'},
							beam = {'use/lamps/beam/beam', 'use/lamp/beam'},
							beams = {'use/lamps/gobo/beams'},
						},
						brightness = brightness or 2.5,
						beamBrightness = 0.25,
						goboBeamBrightness = 0.025,
						modeAware = true,
					},
					shutter = {
						paths = {
							part = {'use/lamps/beam', 'use/lamps/gobo', 'use/lamp'},
							light = {'use/lamps/beam/light', 'use/lamps/gobo/light', 'use/lamp/light'},
							beam = {'use/lamps/beam/beam', 'use/lamp/beam'},
							beams = {'use/lamps/gobo/beams'},
						},
						beamBrightness = 0.25,
						goboBeamBrightness = 0.025,
					},
					color = {
						paths = {
							part = {'use/lamps/beam', 'use/lamps/gobo', 'use/lamp'},
							light = {'use/lamps/beam/light', 'use/lamps/gobo/light', 'use/lamp/light'},
							beam = {'use/lamps/beam/beam', 'use/lamp/beam'},
							beams = {'use/lamps/gobo/beams'},
						},
					},
					wheel = {
						kind = 'profileGobo',
						paths = {beam = {'use/lamps/beam/beam', 'use/lamp/beam'}},
						options = {'beam', 'gobo'},
					},
					iris = {
						range = {5, 100},
						default = 100,
					},
					gobo = {
						range = {0, 15},
						default = 0,
					},
					['gobo spin'] = {
						range = {-100, 100},
						default = 0,
					},
					zoom = {
						kind = 'profileZoom',
						paths = {
							light = {'use/lamps/beam/light', 'use/lamps/gobo/light', 'use/lamp/light'},
							beam = {'use/lamps/beam/beam', 'use/lamp/beam'},
							beams = {'use/lamps/gobo/beams'},
						},
						range = {
							light = {2.2, 45},
							beam = {4.6, 146.4},
							goboWidth = {1.15, 36.6},
							goboSpread = {3.5, 54.9},
						},
						default = 25,
					},
					pan = {
						paths = {motor = {'use/pan', 'use/motors/pan'}},
						range = {-270, 270},
					},
					tilt = {
						paths = {motor = {'use/tilt', 'use/motors/tilt'}},
						range = {-125, 125},
					},
					spin = {
						paths = {motor = {'use/spin', 'use/motors/spin'}},
						range = {-math.huge, math.huge},
						default = -90,
					},
				},
			},
		},
	}
end

local function makeWashDef(pathName, brightness)
	return {
		path = pathName,
		category = 'main',
		modules = {
			main = {
				count = 'whole',
				attributes = {
					dim = {
						paths = {
							part = {'use/lamp'},
							light = {'use/lamp/light'},
							beam = {'use/lamp/beam'},
						},
						brightness = brightness or 2,
						beamBrightness = 0.25,
					},
					shutter = {
						paths = {
							part = {'use/lamp'},
							light = {'use/lamp/light'},
							beam = {'use/lamp/beam'},
						},
						beamBrightness = 0.25,
					},
					color = {
						paths = {
							part = {'use/lamp'},
							light = {'use/lamp/light'},
							beam = {'use/lamp/beam'},
						},
					},
					zoom = {
						paths = {
							light = {'use/lamp/light'},
							beam = {'use/lamp/beam'},
						},
						range = {
							light = {12, 52},
							beam = {15, 80},
						},
						default = 50,
					},
					pan = {
						paths = {motor = {'use/pan', 'use/motors/pan'}},
						range = {-270, 270},
					},
					tilt = {
						paths = {motor = {'use/tilt', 'use/motors/tilt'}},
						range = {-115, 115},
					},
				},
			},
		},
	}
end

local function makeParDef(pathName)
	return {
		path = pathName,
		category = 'main',
		modules = {
			main = {
				count = 'whole',
				attributes = {
					dim = {
						paths = {
							part = {'use/lamp'},
							light = {'use/lamp/light'},
							beam = {'use/lamp/beam'},
						},
						brightness = 2,
						beamBrightness = 0.25,
					},
					shutter = {
						paths = {
							part = {'use/lamp'},
							light = {'use/lamp/light'},
							beam = {'use/lamp/beam'},
						},
						beamBrightness = 0.25,
					},
					color = {
						paths = {
							part = {'use/lamp'},
							light = {'use/lamp/light'},
							beam = {'use/lamp/beam'},
						},
					},
				},
			},
		},
	}
end

local function makeTiltPixelDef(pathName, brightness)
	return {
		path = pathName,
		category = 'main',
		modules = {
			main = {
				count = 'whole',
				primaryChildModule = 'cell',
				attributes = {
					tilt = {
						paths = {motor = {'use/tilt', 'use/motors/tilt'}},
						range = {-math.huge, math.huge},
					},
				},
			},
			cell = {
				count = 'parts',
				path = 'use/pixels/2',
				attributes = {
					dim = {
						paths = {
							part = {'.'},
							light = {'light'},
						},
						brightness = brightness or 0.14,
					},
					shutter = {
						paths = {
							part = {'.'},
							light = {'light'},
						},
					},
					color = {
						paths = {
							part = {'.'},
							light = {'light'},
						},
					},
				},
			},
		},
	}
end

local function makePixelBarDef(pathName, brightness)
	return {
		path = pathName,
		category = 'main',
		modules = {
			main = {
				count = 'whole',
				primaryChildModule = 'cell',
				attributes = {},
			},
			cell = {
				count = 'parts',
				path = 'use/pixels/1',
				attributes = {
					dim = {
						paths = {
							part = {'.'},
							light = {'light'},
						},
						brightness = brightness or 0.25,
					},
					shutter = {
						paths = {
							part = {'.'},
							light = {'light'},
						},
					},
					color = {
						paths = {
							part = {'.'},
							light = {'light'},
						},
					},
				},
			},
		},
	}
end

return {

	makePixelBarDef('colorsun', 0.25),
	{
		path = 'magic panel',
		category = 'main',
		modules = {
			main = {
				count = 'whole',
				primaryChildModule = 'cell',
				attributes = {
					pan = {
						paths = {motor = {'use/pan', 'use/motors/pan'}},
						range = {-math.huge, math.huge},
					},
					tilt = {
						paths = {motor = {'use/tilt', 'use/motors/tilt'}},
						range = {-math.huge, math.huge},
					},
				},
			},
			cell = {
				count = 'parts',
				path = 'use/pixels/2',
				attributes = {
					dim = {
						paths = {
							part = {'.'},
							light = {'light'},
						},
						brightness = 0.08,
					},
					shutter = {
						paths = {
							part = {'.'},
							light = {'light'},
						},
					},
					color = {
						paths = {
							part = {'.'},
							light = {'light'},
						},
					},
				},
			},
		},
	},
	makeTiltPixelDef('tilt pixel', 0.14),
	makeProfileDef('sl-600', 2.5),
	makePixelBarDef('shocker 2', 0.25),

	{
		path = 'laser',
		category = 'main',
		modules = {
			main = {
				count = 'whole',
				primaryChildModule = 'flat',
				attributes = {
					pan = {
						paths = {motor = {'use/pan', 'use/motors/pan'}},
						range = {-20, 20},
					},
					tilt = {
						paths = {motor = {'use/tilt', 'use/motors/tilt'}},
						range = {-20, 20},
					},
					spin = {
						paths = {motor = {'use/spin', 'use/motors/spin'}},
						range = {-math.huge, math.huge},
						default = -90,
					},
				},
			},
			flat = {
				count = 'parts',
				path = 'use/pixels/2',
				attributes = {
					dim = {
						paths = {beam = {'.'}},
						beamBrightness = 0.5,
					},
					shutter = {
						paths = {beam = {'.'}},
						beamBrightness = 0.5,
					},
					color = {
						paths = {beam = {'.'}},
					},
					zoom = {
						kind = 'laserFlatZoom',
						range = {-100, 100},
						default = 100,
					},
					width = {
						kind = 'laserFlatWidth',
						range = {0, 100},
						default = 100,
					},
					pitch = {
						kind = 'laserFlatPitch',
						range = {-100, 100},
						default = 0,
					},
				},
			},
		},
	},
	makeProfileDef('mac viper profile', 2.5),
	makeParDef('freedom par'),
	makeWashDef('mac aura xb', 2),

	makeWashDef('rush mh 6', 2.5),
	makeProfileDef('bad boy', 2.5),
	makeProfileDef('MAC_Viper_XIP_Roblox', 3.0),
	makeTiltPixelDef('GLP_X4_Bar_20_Roblox', 0.16),
	makeWashDef('Ilumipod_ML_Roblox', 2.0),
	makePixelBarDef('color force', 0.25),
	makePixelBarDef('patt', 0.25),

	{
		path = 'jdc1',
		category = 'main',
		modules = {
			main = {
				count = 'whole',
				primaryChildModule = 'rgb',
				attributes = {
					tilt = {
						paths = {motor = {'use/tilt', 'use/motors/tilt'}},
						range = {-180, 0},
					},
				},
			},
			rgb = {
				count = 'parts',
				path = 'use/pixels/2',
				attributes = {
					dim = {
						paths = {
							part = {'.'},
							light = {'light'},
						},
						brightness = 0.17,
					},
					shutter = {
						paths = {
							part = {'.'},
							light = {'light'},
						},
					},
					color = {
						paths = {
							part = {'.'},
							light = {'light'},
						},
					},
				},
			},
			white = {
				count = 'parts',
				path = 'use/pixels/3',
				attributes = {
					dim = {
						paths = {
							part = {'.'},
							light = {'light'},
						},
						brightness = 0.17,
					},
					shutter = {
						paths = {
							part = {'.'},
							light = {'light'},
						},
					},
				},
			},
		},
	},
	{
		path = 'display',
		category = 'main',
		modules = {
			main = {
				count = 'whole',
				attributes = {
					dim = {
						paths = {
							image = {'use/panel/frame/image'},
							light = {'use/panel/light'},
						},
						brightness = 0.25,
					},
					shutter = {
						paths = {
							image = {'use/panel/frame/image'},
							light = {'use/panel/light'},
						},
					},
					color = {
						paths = {
							image = {'use/panel/frame/image'},
							light = {'use/panel/light'},
						},
					},
				},
			},
		},
	},
	{
		path = 'atomic',
		category = 'main',
		modules = {
			main = {
				count = 'whole',
				attributes = {
					dim = {
						paths = {
							part = {'use/lamp'},
							light = {'use/lamp/light'},
						},
						brightness = 2,
					},
					shutter = {
						paths = {
							part = {'use/lamp'},
							light = {'use/lamp/light'},
						},
					},
					color = {
						paths = {
							part = {'use/lamp'},
							light = {'use/lamp/light'},
						},
					},
				},
			},
		},
	},
	makeParDef('z100'),

	makeProfileDef('rush mh 7', 2.5),
	{
		path = 'magic blade',
		category = 'main',
		modules = {
			main = {
				count = 'whole',
				primaryChildModule = 'cell',
				attributes = {
					pan = {
						paths = {motor = {'use/pan', 'use/motors/pan'}},
						range = {-math.huge, math.huge},
					},
					tilt = {
						paths = {motor = {'use/tilt', 'use/motors/tilt'}},
						range = {-math.huge, math.huge},
					},
				},
			},
			cell = {
				count = 'parts',
				path = 'use/pixels/2',
				attributes = {
					dim = {
						paths = {
							part = {'.'},
							light = {'light'},
							beam = {'beam'},
						},
						brightness = 0.29,
						beamBrightness = 0.05,
					},
					shutter = {
						paths = {
							part = {'.'},
							light = {'light'},
							beam = {'beam'},
						},
						beamBrightness = 0.05,
					},
					color = {
						paths = {
							part = {'.'},
							light = {'light'},
							beam = {'beam'},
						},
					},
					zoom = {
						paths = {
							light = {'light'},
							beam = {'beam'},
						},
						range = {
							light = {4.5, 44},
							beam = {4, 58},
						},
						default = 25,
					},
				},
			},
		},
	},
	{
		path = 'q7',
		category = 'main',
		modules = {
			main = {
				count = 'whole',
				attributes = {
					dim = {
						paths = {
							part = {'use/lamp'},
							light = {'use/lamp/light'},
						},
						brightness = 2,
					},
					shutter = {
						paths = {
							part = {'use/lamp'},
							light = {'use/lamp/light'},
						},
					},
					color = {
						paths = {
							part = {'use/lamp'},
							light = {'use/lamp/light'},
						},
					},
				},
			},
		},
	},
	{
		path = 'follow spotlight',
		category = 'main',
		modules = {
			main = {
				count = 'whole',
				attributes = {
					dim = {
						paths = {
							part = {'use/lamp'},
							light = {'use/lamp/end 2/light'},
							beam = {'use/lamp/beam'},
						},
						brightness = 2,
						beamBrightness = 0.25,
					},
					shutter = {
						paths = {
							part = {'use/lamp'},
							light = {'use/lamp/end 2/light'},
							beam = {'use/lamp/beam'},
						},
						beamBrightness = 0.25,
					},
					color = {
						paths = {
							part = {'use/lamp'},
							light = {'use/lamp/end 2/light'},
							beam = {'use/lamp/beam'},
						},
					},
					zoom = {
						paths = {
							light = {'use/lamp/end 2/light'},
							beam = {'use/lamp/beam'},
						},
						range = {
							light = {10, 30},
							beam = {5, 15},
						},
						default = 30,
					},
					length = {
						kind = 'followLength',
						range = {0, 200},
						default = 15,
					},
					pan = {
						paths = {motor = {'use/pan', 'use/motors/pan'}},
						range = {-math.huge, math.huge},
					},
					tilt = {
						paths = {motor = {'use/tilt', 'use/motors/tilt'}},
						range = {-70, 70},
					},
				},
			},
		},
	},
	makeParDef('par'),
	makePixelBarDef('color force 12', 0.25),
	makePixelBarDef('color force 48', 0.25),
	makePixelBarDef('line 2', 0.25),
	makePixelBarDef('line 4', 0.25),
	makePixelBarDef('line 8', 0.25),
	makePixelBarDef('shocker 4', 0.25),
	makePixelBarDef('blinder 1', 0.25),
	makePixelBarDef('blinder 2', 0.25),
	makePixelBarDef('blinder 4', 0.25),
	makePixelBarDef('blinder 8', 0.25),

	makeProfileDef('profile', 2),
	makeWashDef('wash', 2),
	makePixelBarDef('line', 0.25),
	makePixelBarDef('blinder', 0.25),

	makeProfileDef('Profile Big asss ', 2),
	makeProfileDef('Martin MAC Viper Profile', 2.5),
	makeProfileDef('Maverick Silens 2X Profile', 2.5),
	makeProfileDef('Maverick Storm 4 Profile', 2.5),
	makeProfileDef('Ayrton Cobra', 2.5),
	makeProfileDef('Robe MegaPointe', 2.5),

	{
		path = 'hoist',
		category = 'hoist',
		modules = {
			main = {
				count = 'whole',
				attributes = {
					height = {
						kind = 'hoistOffset',
						range = {0, 50},
						default = 0,
					},
				},
			},
		},
	},

	{
		path = 'pyro',
		category = 'pyro',
		modules = {
			main = {
				count = 'whole',
				attributes = {
					dim = {
						paths = {
							part = {'use/emitter'},
							light = {'use/emitter/pyroLight'},
						},
						brightness = 2.2,
					},
					color = {
						paths = {
							part = {'use/emitter'},
							light = {'use/emitter/pyroLight'},
						},
					},
				},
			},
		},
	},
	{
		path = 'fireworks',
		category = 'fireworks',
		modules = {
			main = {
				count = 'whole',
				attributes = {
					dim = {
						paths = {
							part = {'use/emitter'},
							light = {'use/emitter/mortarLight'},
						},
						brightness = 2.5,
					},
					color = {
						paths = {
							part = {'use/emitter'},
							light = {'use/emitter/mortarLight'},
						},
					},
				},
			},
		},
	},
	{
		path = 'drones',
		category = 'drones',
		modules = {
			main = {
				count = 'whole',
				attributes = {
					dim = {paths = {part = {'Light', 'use/Light', 'use/light'}, light = {'Light/PointLight', 'use/Light/PointLight', 'use/light/PointLight'}}, brightness = 2.0},
					color = {paths = {part = {'Light', 'use/Light', 'use/light'}, light = {'Light/PointLight', 'use/Light/PointLight', 'use/light/PointLight'}}},
				},
			},
		},
	},
	-- // NEW RIG.MAIN PIXEL / BAR / MOVING FIXTURES //
	(function()
		local function makeStaticPixel(pName)
			return {
				path = pName, category = 'main',
				modules = {
					main = {
						count = 'whole', primaryChildModule = 'cell',
						attributes = {
							dim = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}, brightness = 1.5},
							shutter = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}},
							color = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}},
						},
					},
					cell = {
						count = 'use/pixels/1',
						attributes = {
							dim = {paths = {part = {'.'}, light = {'light'}}, brightness = 1.5},
							shutter = {paths = {part = {'.'}, light = {'light'}}},
							color = {paths = {part = {'.'}, light = {'light'}}},
						},
					},
				},
			}
		end
		return makeStaticPixel('Astera Helios')
	end)(),
	{path = 'Astera Hyperion', category = 'main', modules = {
		main = {count = 'whole', primaryChildModule = 'cell', attributes = {dim = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}, brightness = 1.5}, shutter = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}, color = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}}},
		cell = {count = 'use/pixels/1', attributes = {dim = {paths = {part = {'.'}, light = {'light'}}, brightness = 1.5}, shutter = {paths = {part = {'.'}, light = {'light'}}}, color = {paths = {part = {'.'}, light = {'light'}}}}},
	}},
	{path = 'Astera Titan', category = 'main', modules = {
		main = {count = 'whole', primaryChildModule = 'cell', attributes = {dim = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}, brightness = 1.5}, shutter = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}, color = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}}},
		cell = {count = 'use/pixels/1', attributes = {dim = {paths = {part = {'.'}, light = {'light'}}, brightness = 1.5}, shutter = {paths = {part = {'.'}, light = {'light'}}}, color = {paths = {part = {'.'}, light = {'light'}}}}},
	}},
	{path = 'Blinder 1Lite', category = 'main', modules = {
		main = {count = 'whole', primaryChildModule = 'cell', attributes = {dim = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}, brightness = 2.0}, shutter = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}, color = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}}},
		cell = {count = 'use/pixels/1', attributes = {dim = {paths = {part = {'.'}, light = {'light'}}, brightness = 2.0}, shutter = {paths = {part = {'.'}, light = {'light'}}}, color = {paths = {part = {'.'}, light = {'light'}}}}},
	}},
	{path = 'Blinder 2Lite', category = 'main', modules = {
		main = {count = 'whole', primaryChildModule = 'cell', attributes = {dim = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}, brightness = 2.0}, shutter = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}, color = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}}},
		cell = {count = 'use/pixels/1', attributes = {dim = {paths = {part = {'.'}, light = {'light'}}, brightness = 2.0}, shutter = {paths = {part = {'.'}, light = {'light'}}}, color = {paths = {part = {'.'}, light = {'light'}}}}},
	}},
	{path = 'Blinder 4Lite', category = 'main', modules = {
		main = {count = 'whole', primaryChildModule = 'cell', attributes = {dim = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}, brightness = 2.0}, shutter = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}, color = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}}},
		cell = {count = 'use/pixels/1', attributes = {dim = {paths = {part = {'.'}, light = {'light'}}, brightness = 2.0}, shutter = {paths = {part = {'.'}, light = {'light'}}}, color = {paths = {part = {'.'}, light = {'light'}}}}},
	}},
	{path = 'VBar Short', category = 'main', modules = {
		main = {count = 'whole', primaryChildModule = 'cell', attributes = {dim = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}, brightness = 1.5}, shutter = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}, color = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}}},
		cell = {count = 'use/pixels/1', attributes = {dim = {paths = {part = {'.'}, light = {'light'}}, brightness = 1.5}, shutter = {paths = {part = {'.'}, light = {'light'}}}, color = {paths = {part = {'.'}, light = {'light'}}}}},
	}},
	{path = 'VBar Med', category = 'main', modules = {
		main = {count = 'whole', primaryChildModule = 'cell', attributes = {dim = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}, brightness = 1.5}, shutter = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}, color = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}}},
		cell = {count = 'use/pixels/1', attributes = {dim = {paths = {part = {'.'}, light = {'light'}}, brightness = 1.5}, shutter = {paths = {part = {'.'}, light = {'light'}}}, color = {paths = {part = {'.'}, light = {'light'}}}}},
	}},
	{path = 'VBar Tall', category = 'main', modules = {
		main = {count = 'whole', primaryChildModule = 'cell', attributes = {dim = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}, brightness = 1.5}, shutter = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}, color = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}}},
		cell = {count = 'use/pixels/1', attributes = {dim = {paths = {part = {'.'}, light = {'light'}}, brightness = 1.5}, shutter = {paths = {part = {'.'}, light = {'light'}}}, color = {paths = {part = {'.'}, light = {'light'}}}}},
	}},
	{path = 'GLP X4 Bar 20', category = 'main', modules = {
		main = {count = 'whole', primaryChildModule = 'cell', attributes = {tilt = {motor = 'use/motors/tilt', range = {-125, 125}, default = 0}, dim = {paths = {part = {'use/pixels/2/*'}, light = {'use/pixels/2/*/light'}}, brightness = 1.5}, shutter = {paths = {part = {'use/pixels/2/*'}, light = {'use/pixels/2/*/light'}}}, color = {paths = {part = {'use/pixels/2/*'}, light = {'use/pixels/2/*/light'}}}}},
		cell = {count = 'use/pixels/2', attributes = {dim = {paths = {part = {'.'}, light = {'light'}}, brightness = 1.5}, shutter = {paths = {part = {'.'}, light = {'light'}}}, color = {paths = {part = {'.'}, light = {'light'}}}}},
	}},
	{path = 'PAR 7Cell', category = 'main', modules = {
		main = {count = 'whole', primaryChildModule = 'cell', attributes = {tilt = {motor = 'use/motors/tilt', range = {-125, 125}, default = 0}, dim = {paths = {part = {'use/pixels/2/*'}, light = {'use/pixels/2/*/light'}}, brightness = 1.8}, shutter = {paths = {part = {'use/pixels/2/*'}, light = {'use/pixels/2/*/light'}}}, color = {paths = {part = {'use/pixels/2/*'}, light = {'use/pixels/2/*/light'}}}}},
		cell = {count = 'use/pixels/2', attributes = {dim = {paths = {part = {'.'}, light = {'light'}}, brightness = 1.8}, shutter = {paths = {part = {'.'}, light = {'light'}}}, color = {paths = {part = {'.'}, light = {'light'}}}}},
	}},
	{path = 'GLP JDC2', category = 'main', modules = {
		main = {count = 'whole', primaryChildModule = 'rgb', attributes = {tilt = {motor = 'use/motors/tilt', range = {-125, 125}, default = 0}, dim = {paths = {part = {'use/pixels/2/*', 'use/pixels/3/*'}, light = {'use/pixels/2/*/light', 'use/pixels/3/*/light'}}, brightness = 1.8}, shutter = {paths = {part = {'use/pixels/2/*', 'use/pixels/3/*'}, light = {'use/pixels/2/*/light', 'use/pixels/3/*/light'}}}, color = {paths = {part = {'use/pixels/2/*'}, light = {'use/pixels/2/*/light'}}}}},
		rgb = {count = 'use/pixels/2', attributes = {dim = {paths = {part = {'.'}, light = {'light'}}, brightness = 1.8}, shutter = {paths = {part = {'.'}, light = {'light'}}}, color = {paths = {part = {'.'}, light = {'light'}}}}},
		white = {count = 'use/pixels/3', attributes = {dim = {paths = {part = {'.'}, light = {'light'}}, brightness = 2.5}, shutter = {paths = {part = {'.'}, light = {'light'}}}, color = {paths = {part = {'.'}, light = {'light'}}}}},
	}},
	{path = 'Wash Quad 4Cell', category = 'main', modules = {
		main = {count = 'whole', primaryChildModule = 'cell', attributes = {pan = {motor = 'use/motors/pan', range = {-270, 270}, default = 0}, tilt = {motor = 'use/motors/tilt', range = {-125, 125}, default = 0}, dim = {paths = {part = {'use/pixels/2/*'}, light = {'use/pixels/2/*/light'}}, brightness = 2.0}, shutter = {paths = {part = {'use/pixels/2/*'}, light = {'use/pixels/2/*/light'}}}, color = {paths = {part = {'use/pixels/2/*'}, light = {'use/pixels/2/*/light'}}}}},
		cell = {count = 'use/pixels/2', attributes = {dim = {paths = {part = {'.'}, light = {'light'}}, brightness = 2.0}, shutter = {paths = {part = {'.'}, light = {'light'}}}, color = {paths = {part = {'.'}, light = {'light'}}}}},
	}},
	{path = 'Aura 19', category = 'main', modules = {
		main = {count = 'whole', primaryChildModule = 'cell', attributes = {pan = {motor = 'use/motors/pan', range = {-270, 270}, default = 0}, tilt = {motor = 'use/motors/tilt', range = {-125, 125}, default = 0}, dim = {paths = {part = {'use/pixels/2/*'}, light = {'use/pixels/2/*/light'}}, brightness = 1.6}, shutter = {paths = {part = {'use/pixels/2/*'}, light = {'use/pixels/2/*/light'}}}, color = {paths = {part = {'use/pixels/2/*'}, light = {'use/pixels/2/*/light'}}}}},
		cell = {count = 'use/pixels/2', attributes = {dim = {paths = {part = {'.'}, light = {'light'}}, brightness = 1.6}, shutter = {paths = {part = {'.'}, light = {'light'}}}, color = {paths = {part = {'.'}, light = {'light'}}}}},
	}},
	{path = 'Mini Quad 2x2', category = 'main', modules = {
		main = {count = 'whole', primaryChildModule = 'cell', attributes = {pan = {motor = 'use/motors/pan', range = {-270, 270}, default = 0}, tilt = {motor = 'use/motors/tilt', range = {-125, 125}, default = 0}, dim = {paths = {part = {'use/pixels/2/*'}, light = {'use/pixels/2/*/light'}}, brightness = 1.8}, shutter = {paths = {part = {'use/pixels/2/*'}, light = {'use/pixels/2/*/light'}}}, color = {paths = {part = {'use/pixels/2/*'}, light = {'use/pixels/2/*/light'}}}}},
		cell = {count = 'use/pixels/2', attributes = {dim = {paths = {part = {'.'}, light = {'light'}}, brightness = 1.8}, shutter = {paths = {part = {'.'}, light = {'light'}}}, color = {paths = {part = {'.'}, light = {'light'}}}}},
	}},
	{path = 'BEYE K25', category = 'main', modules = {
		main = {count = 'whole', primaryChildModule = 'cell', attributes = {pan = {motor = 'use/motors/pan', range = {-270, 270}, default = 0}, tilt = {motor = 'use/motors/tilt', range = {-125, 125}, default = 0}, dim = {paths = {part = {'use/pixels/2/*'}, light = {'use/pixels/2/*/light'}}, brightness = 1.4}, shutter = {paths = {part = {'use/pixels/2/*'}, light = {'use/pixels/2/*/light'}}}, color = {paths = {part = {'use/pixels/2/*'}, light = {'use/pixels/2/*/light'}}}}},
		cell = {count = 'use/pixels/2', attributes = {dim = {paths = {part = {'.'}, light = {'light'}}, brightness = 1.4}, shutter = {paths = {part = {'.'}, light = {'light'}}}, color = {paths = {part = {'.'}, light = {'light'}}}}},
	}},
	{path = 'Magic Panel 5x5', category = 'main', modules = {
		main = {count = 'whole', primaryChildModule = 'cell', attributes = {pan = {motor = 'use/motors/pan', range = {-270, 270}, default = 0}, tilt = {motor = 'use/motors/tilt', range = {-125, 125}, default = 0}, dim = {paths = {part = {'use/pixels/2/*'}, light = {'use/pixels/2/*/light'}}, brightness = 1.5}, shutter = {paths = {part = {'use/pixels/2/*'}, light = {'use/pixels/2/*/light'}}}, color = {paths = {part = {'use/pixels/2/*'}, light = {'use/pixels/2/*/light'}}}}},
		cell = {count = 'use/pixels/2', attributes = {dim = {paths = {part = {'.'}, light = {'light'}}, brightness = 1.5}, shutter = {paths = {part = {'.'}, light = {'light'}}}, color = {paths = {part = {'.'}, light = {'light'}}}}},
	}},
	{path = 'Magic Blade 7Cell', category = 'main', modules = {
		main = {count = 'whole', primaryChildModule = 'cell', attributes = {pan = {motor = 'use/motors/pan', range = {-270, 270}, default = 0}, tilt = {motor = 'use/motors/tilt', range = {-125, 125}, default = 0}, dim = {paths = {part = {'use/pixels/2/*'}, light = {'use/pixels/2/*/light'}, beam = {'use/pixels/2/*/beam'}}, brightness = 1.8, beamBrightness = 0.25}, shutter = {paths = {part = {'use/pixels/2/*'}, light = {'use/pixels/2/*/light'}, beam = {'use/pixels/2/*/beam'}}}, color = {paths = {part = {'use/pixels/2/*'}, light = {'use/pixels/2/*/light'}, beam = {'use/pixels/2/*/beam'}}}}},
		cell = {count = 'use/pixels/2', attributes = {dim = {paths = {part = {'.'}, light = {'light'}, beam = {'beam'}}, brightness = 1.8, beamBrightness = 0.25}, shutter = {paths = {part = {'.'}, light = {'light'}, beam = {'beam'}}}, color = {paths = {part = {'.'}, light = {'light'}, beam = {'beam'}}}}},
	}},
	-- // IMPORTED FROM WORKSPACE.MODELS //
	{path = 'Strobe Tilt 26', category = 'main', modules = {
		main = {count = 'whole', primaryChildModule = 'rgb', attributes = {tilt = {motor = 'use/motors/tilt', range = {-125, 125}, default = 0}, dim = {paths = {part = {'use/pixels/2/*', 'use/pixels/3/*'}, light = {'use/pixels/2/*/light', 'use/pixels/3/*/light'}}, brightness = 1.8}, shutter = {paths = {part = {'use/pixels/2/*', 'use/pixels/3/*'}, light = {'use/pixels/2/*/light', 'use/pixels/3/*/light'}}}, color = {paths = {part = {'use/pixels/2/*'}, light = {'use/pixels/2/*/light'}}}}},
		rgb = {count = 'use/pixels/2', attributes = {dim = {paths = {part = {'.'}, light = {'light'}}, brightness = 1.8}, shutter = {paths = {part = {'.'}, light = {'light'}}}, color = {paths = {part = {'.'}, light = {'light'}}}}},
		white = {count = 'use/pixels/3', attributes = {dim = {paths = {part = {'.'}, light = {'light'}}, brightness = 2.5}, shutter = {paths = {part = {'.'}, light = {'light'}}}, color = {paths = {part = {'.'}, light = {'light'}}}}},
	}},
	{path = 'Beam Bar 16', category = 'main', modules = {
		main = {count = 'whole', primaryChildModule = 'cell', attributes = {tilt = {motor = 'use/motors/tilt', range = {-125, 125}, default = 0}, dim = {paths = {part = {'use/pixels/2/*'}, light = {'use/pixels/2/*/light'}, beam = {'use/pixels/2/*/beam'}}, brightness = 1.6, beamBrightness = 0.25}, shutter = {paths = {part = {'use/pixels/2/*'}, light = {'use/pixels/2/*/light'}, beam = {'use/pixels/2/*/beam'}}}, color = {paths = {part = {'use/pixels/2/*'}, light = {'use/pixels/2/*/light'}, beam = {'use/pixels/2/*/beam'}}}}},
		cell = {count = 'use/pixels/2', attributes = {dim = {paths = {part = {'.'}, light = {'light'}, beam = {'beam'}}, brightness = 1.6, beamBrightness = 0.25}, shutter = {paths = {part = {'.'}, light = {'light'}, beam = {'beam'}}}, color = {paths = {part = {'.'}, light = {'light'}, beam = {'beam'}}}}},
	}},
	{path = 'Beam Bar 8', category = 'main', modules = {
		main = {count = 'whole', primaryChildModule = 'cell', attributes = {tilt = {motor = 'use/motors/tilt', range = {-125, 125}, default = 0}, dim = {paths = {part = {'use/pixels/2/*'}, light = {'use/pixels/2/*/light'}, beam = {'use/pixels/2/*/beam'}}, brightness = 1.8, beamBrightness = 0.25}, shutter = {paths = {part = {'use/pixels/2/*'}, light = {'use/pixels/2/*/light'}, beam = {'use/pixels/2/*/beam'}}}, color = {paths = {part = {'use/pixels/2/*'}, light = {'use/pixels/2/*/light'}, beam = {'use/pixels/2/*/beam'}}}}},
		cell = {count = 'use/pixels/2', attributes = {dim = {paths = {part = {'.'}, light = {'light'}, beam = {'beam'}}, brightness = 1.8, beamBrightness = 0.25}, shutter = {paths = {part = {'.'}, light = {'light'}, beam = {'beam'}}}, color = {paths = {part = {'.'}, light = {'light'}, beam = {'beam'}}}}},
	}},
	{path = 'Beam Spot', category = 'main', modules = {
		main = {count = 'whole', attributes = {dim = {paths = {part = {'use/lamp'}, light = {'use/lamp/light'}, beam = {'use/lamp/beam'}}, brightness = 2.5, beamBrightness = 0.25}, shutter = {paths = {part = {'use/lamp'}, light = {'use/lamp/light'}, beam = {'use/lamp/beam'}}}, color = {paths = {part = {'use/lamp'}, light = {'use/lamp/light'}, beam = {'use/lamp/beam'}}}}},
	}},
	{path = 'Par Classic', category = 'main', modules = {
		main = {count = 'whole', attributes = {dim = {paths = {part = {'use/1'}, light = {'use/1/Attachment/SpotLight', 'use/1/light'}}, brightness = 2.5}, shutter = {paths = {part = {'use/1'}, light = {'use/1/Attachment/SpotLight', 'use/1/light'}}}, color = {paths = {part = {'use/1'}, light = {'use/1/Attachment/SpotLight', 'use/1/light'}}}}},
	}},
	{path = 'LED Line', category = 'main', modules = {
		main = {count = 'whole', primaryChildModule = 'cell', attributes = {dim = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}, brightness = 1.8}, shutter = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}, color = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}}},
		cell = {count = 'use/pixels/1', attributes = {dim = {paths = {part = {'.'}, light = {'light'}}, brightness = 1.8}, shutter = {paths = {part = {'.'}, light = {'light'}}}, color = {paths = {part = {'.'}, light = {'light'}}}}},
	}},
	{path = 'Pixel Bar 3Cell', category = 'main', modules = {
		main = {count = 'whole', primaryChildModule = 'cell', attributes = {dim = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}, brightness = 1.6}, shutter = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}, color = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}}},
		cell = {count = 'use/pixels/1', attributes = {dim = {paths = {part = {'.'}, light = {'light'}}, brightness = 1.6}, shutter = {paths = {part = {'.'}, light = {'light'}}}, color = {paths = {part = {'.'}, light = {'light'}}}}},
	}},
	{path = 'Pixel Bar 12Cell', category = 'main', modules = {
		main = {count = 'whole', primaryChildModule = 'cell', attributes = {dim = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}, brightness = 1.5}, shutter = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}, color = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}}},
		cell = {count = 'use/pixels/1', attributes = {dim = {paths = {part = {'.'}, light = {'light'}}, brightness = 1.5}, shutter = {paths = {part = {'.'}, light = {'light'}}}, color = {paths = {part = {'.'}, light = {'light'}}}}},
	}},
	{path = 'Pixel Bar 2Cell', category = 'main', modules = {
		main = {count = 'whole', primaryChildModule = 'cell', attributes = {dim = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}, brightness = 1.8}, shutter = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}, color = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}}},
		cell = {count = 'use/pixels/1', attributes = {dim = {paths = {part = {'.'}, light = {'light'}}, brightness = 1.8}, shutter = {paths = {part = {'.'}, light = {'light'}}}, color = {paths = {part = {'.'}, light = {'light'}}}}},
	}},
	{path = 'Pixel Bar 4Cell', category = 'main', modules = {
		main = {count = 'whole', primaryChildModule = 'cell', attributes = {dim = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}, brightness = 1.8}, shutter = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}, color = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}}},
		cell = {count = 'use/pixels/1', attributes = {dim = {paths = {part = {'.'}, light = {'light'}}, brightness = 1.8}, shutter = {paths = {part = {'.'}, light = {'light'}}}, color = {paths = {part = {'.'}, light = {'light'}}}}},
	}},
	{path = 'Pixel Bar 6Cell', category = 'main', modules = {
		main = {count = 'whole', primaryChildModule = 'cell', attributes = {dim = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}, brightness = 1.6}, shutter = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}, color = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}}},
		cell = {count = 'use/pixels/1', attributes = {dim = {paths = {part = {'.'}, light = {'light'}}, brightness = 1.6}, shutter = {paths = {part = {'.'}, light = {'light'}}}, color = {paths = {part = {'.'}, light = {'light'}}}}},
	}},
	{path = 'Pixel Bar 8Cell', category = 'main', modules = {
		main = {count = 'whole', primaryChildModule = 'cell', attributes = {dim = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}, brightness = 1.6}, shutter = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}, color = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}}},
		cell = {count = 'use/pixels/1', attributes = {dim = {paths = {part = {'.'}, light = {'light'}}, brightness = 1.6}, shutter = {paths = {part = {'.'}, light = {'light'}}}, color = {paths = {part = {'.'}, light = {'light'}}}}},
	}},
	{path = 'Pixel Bar 10Cell', category = 'main', modules = {
		main = {count = 'whole', primaryChildModule = 'cell', attributes = {dim = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}, brightness = 1.5}, shutter = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}, color = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}}},
		cell = {count = 'use/pixels/1', attributes = {dim = {paths = {part = {'.'}, light = {'light'}}, brightness = 1.5}, shutter = {paths = {part = {'.'}, light = {'light'}}}, color = {paths = {part = {'.'}, light = {'light'}}}}},
	}},
	{path = 'Pixel Bar 16Cell', category = 'main', modules = {
		main = {count = 'whole', primaryChildModule = 'cell', attributes = {dim = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}, brightness = 1.4}, shutter = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}, color = {paths = {part = {'use/pixels/1/*'}, light = {'use/pixels/1/*/light'}}}}},
		cell = {count = 'use/pixels/1', attributes = {dim = {paths = {part = {'.'}, light = {'light'}}, brightness = 1.4}, shutter = {paths = {part = {'.'}, light = {'light'}}}, color = {paths = {part = {'.'}, light = {'light'}}}}},
	}},
	{
		path = 'speakers',
		category = 'speakers',
		modules = {
			main = {
				count = 'whole',
				attributes = {
					dim = {paths = {}},
				},
			},
		},
	},
}
