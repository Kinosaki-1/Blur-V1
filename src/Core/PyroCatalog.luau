--[[
  stores all the built-in stage pyro presets (flames, sparkulars, CO2 jets, smoke,
  confetti) and custom firework definitions , PyroEngine reads this table when you
  trigger a pad from the Pyro or Firework window
]]
local catalog = {}

catalog.pyroPresets = {

	-- // WAVO FX - FLAMES & CRYO (Primary Stage Pyro) //
	{id = 'wavo_fire',       name = 'Stage Fire Jet',     category = 'Flames',            groupHint = 'Flames', tintable = true, oneShot = false, lightColor = {255, 130, 35},  lightRange = 32},
	{id = 'wavo_tall_flame', name = 'Tall Flame Jet',     category = 'Flames',            groupHint = 'Flames', tintable = true, oneShot = false, lightColor = {255, 145, 40},  lightRange = 38},
	{id = 'wavo_flame_bar',  name = 'Flame Bar',          category = 'Flames',            groupHint = 'Flames', tintable = true, oneShot = false, lightColor = {255, 125, 30},  lightRange = 32},
	{id = 'bulb_fire',       name = 'Fireball Burst',     category = 'Flames',            groupHint = 'Flames', tintable = true, oneShot = true,  lightColor = {255, 110, 25},  lightRange = 42},

	{id = 'wavo_co2',        name = 'CO2 Stage Jet',      category = 'Cryo & Atmosphere', groupHint = 'Co2',    tintable = true, oneShot = false, lightColor = {210, 235, 255}, lightRange = 24},
	{id = 'wavo_eco2_jet',   name = 'Eco2 Blast',         category = 'Cryo & Atmosphere', groupHint = 'Co2',    tintable = true, oneShot = false, lightColor = {200, 230, 255}, lightRange = 26},
	{id = 'wavo_geyser',     name = 'Cryo Geyser',        category = 'Cryo & Atmosphere', groupHint = 'Geyser', tintable = true, oneShot = false, lightColor = {90, 210, 255},  lightRange = 30},
	{id = 'wavo_haze',       name = 'Stage Haze Machine', category = 'Cryo & Atmosphere', groupHint = 'Haze',   tintable = true, oneShot = false, lightColor = {175, 195, 220}, lightRange = 16},
	{id = 'wavo_fog',        name = 'Low Stage Fog',      category = 'Cryo & Atmosphere', groupHint = 'Haze',   tintable = true, oneShot = false, lightColor = {180, 210, 245}, lightRange = 18},
	{id = 'bubbles',         name = 'Smoke Bubbles',      category = 'Cryo & Atmosphere', groupHint = 'Haze',   tintable = true, oneShot = false, lightColor = {190, 225, 255}, lightRange = 16},

	-- // SPARKS, CONFETTI & MINES //
	{id = 'cold_spark',      name = 'Cold Sparkular',     category = 'Sparks & Confetti', groupHint = 'Sparks',   tintable = true, oneShot = false, lightColor = {255, 215, 130}, lightRange = 28},
	{id = 'stage_sparks',    name = 'Spark Fountain',     category = 'Sparks & Confetti', groupHint = 'Sparks',   tintable = true, oneShot = false, lightColor = {255, 225, 150}, lightRange = 26},
	{id = 'confetti',        name = 'Confetti Cannon',    category = 'Sparks & Confetti', groupHint = 'Confetti', tintable = true, oneShot = true,  lightColor = {255, 240, 220}, lightRange = 20},
	{id = 'streamers',       name = 'Stadium Streamers',  category = 'Sparks & Confetti', groupHint = 'Confetti', tintable = true, oneShot = true,  lightColor = {255, 235, 200}, lightRange = 20},
	{id = 'powder',          name = 'Powder Blaster',     category = 'Sparks & Confetti', groupHint = 'Confetti', tintable = true, oneShot = true,  lightColor = {255, 140, 220}, lightRange = 24},

	{id = 'cone_mine',       name = 'Cone Pyro Mine',     category = 'Mines & Comets',    groupHint = 'Sparks',   tintable = true, oneShot = true,  lightColor = {255, 195, 90},  lightRange = 36},
	{id = 'crackle_mine',    name = 'Crackle Mine',       category = 'Mines & Comets',    groupHint = 'Sparks',   tintable = true, oneShot = true,  lightColor = {255, 230, 160}, lightRange = 36},
	{id = 'spark_comet',     name = 'High Spark Comet',   category = 'Mines & Comets',    groupHint = 'Sparks',   tintable = true, oneShot = true,  lightColor = {255, 215, 120}, lightRange = 34},
	{id = 'big_boy_mine',    name = 'Concussion Mine',    category = 'Mines & Comets',    groupHint = 'Sparks',   tintable = true, oneShot = true,  lightColor = {255, 160, 70},  lightRange = 44},
	{id = 'spark_lines',     name = 'Pyro Waterfall',     category = 'Mines & Comets',    groupHint = 'Sparks',   tintable = true, oneShot = false, lightColor = {255, 220, 140}, lightRange = 30},
	{id = 'fw_line',         name = 'Line Pyro Gerb',     category = 'Mines & Comets',    groupHint = 'Sparks',   tintable = true, oneShot = false, lightColor = {255, 210, 110}, lightRange = 30},
}

catalog.fireworkPresets = {
	{id = 'big_shell',    name = 'Big Shell',          shape = 'sphere',      template = 'fw_explode_big',   altitude = 105, speed = 88, spread = 56, stars = 52, gravity = 28, life = 2.4, color = {255, 210, 90},  color2 = {255, 120, 40},  crackle = true},
	{id = 'small_shell',  name = 'Small Shell',        shape = 'sphere',      template = 'fw_explode_small', altitude = 65,  speed = 70, spread = 34, stars = 28, gravity = 26, life = 1.7, color = {110, 200, 255}, color2 = {255, 255, 255}},
	{id = 'drop_shell',   name = 'Weeping Drop Shell', shape = 'sphere',      template = 'fw_explode_drop',  altitude = 95,  speed = 82, spread = 44, stars = 44, gravity = 46, life = 2.8, color = {255, 220, 120}, color2 = {255, 150, 50}},
	{id = 'dot_shell',    name = 'Strobe Dot Shell',   shape = 'sphere',      template = 'fw_explode_dot',   altitude = 85,  speed = 78, spread = 46, stars = 40, gravity = 22, life = 2.1, color = {255, 255, 255}, color2 = {180, 220, 255}, crackle = true},
	{id = 'bomb_shell',   name = 'Salute Bomb Shell',  shape = 'sphere',      template = 'fw_explode_bomb',  altitude = 90,  speed = 95, spread = 62, stars = 36, gravity = 32, life = 1.5, color = {255, 240, 200}, color2 = {255, 90, 40},   crackle = true},
	{id = 'gold_willow',  name = 'Gold Willow',        shape = 'sphere',      template = 'fw_explode_drop',  altitude = 90,  speed = 80, spread = 48, stars = 46, gravity = 36, life = 2.6, color = {255, 210, 90},  color2 = {255, 140, 40}},
	{id = 'blue_peony',   name = 'Electric Blue Peony',shape = 'sphere',      template = 'fw_explode_big',   altitude = 80,  speed = 75, spread = 44, stars = 40, gravity = 24, life = 2.0, color = {60, 165, 255},  color2 = {180, 235, 255}},
	{id = 'crimson_chry', name = 'Crimson Chrysanthemum', shape = 'sphere',   template = 'fw_explode_big',   altitude = 95,  speed = 82, spread = 52, stars = 48, gravity = 26, life = 2.2, color = {255, 55, 80},   color2 = {255, 220, 180}},
	{id = 'saturn_ring',  name = 'Double Saturn Ring', shape = 'double_ring', template = 'fw_explode_small', altitude = 85,  speed = 76, spread = 46, stars = 44, gravity = 16, life = 2.1, color = {255, 110, 230}, color2 = {80, 225, 255}},
	{id = 'heart_burst',  name = 'Heart Shell',        shape = 'heart',       template = 'fw_explode_small', altitude = 80,  speed = 74, spread = 42, stars = 38, gravity = 12, life = 2.2, color = {255, 65, 130},  color2 = {255, 180, 210}},
	{id = 'star_burst',   name = 'Starburst',          shape = 'star',        template = 'fw_explode_dot',   altitude = 85,  speed = 76, spread = 46, stars = 40, gravity = 14, life = 2.1, color = {255, 235, 90},  color2 = {255, 255, 255}},
	{id = 'spiral_gal',   name = 'Spiral Galaxy',      shape = 'spiral',      template = 'fw_explode_dot',   altitude = 90,  speed = 80, spread = 46, stars = 44, gravity = 16, life = 2.3, color = {150, 110, 255}, color2 = {90, 240, 255}},
	{id = 'palm_tree',    name = 'Gold Palm Tree',     shape = 'palm',        template = 'fw_explode_drop',  altitude = 85,  speed = 78, spread = 42, stars = 24, gravity = 40, life = 2.4, color = {255, 195, 70},  color2 = {255, 110, 30}},
	{id = 'rainbow_fin',  name = 'Rainbow Finale',     shape = 'sphere',      template = 'fw_explode_big',   altitude = 100, speed = 88, spread = 56, stars = 56, gravity = 24, life = 2.3, color = {255, 100, 100}, color2 = {100, 200, 255}, rainbow = true, crackle = true},
}

catalog.omegaSequences = {
	{id = 0, name = 'Left to Right'},
	{id = 1, name = 'Right to Left'},
	{id = 2, name = 'Outwards In'},
	{id = 3, name = 'Shifted Out-In'},
	{id = 4, name = 'Center Out'},
	{id = 5, name = 'Shifted Center-Out'},
	{id = 6, name = 'Odd First'},
	{id = 7, name = 'Even First'},
	{id = 8, name = 'Random'},
}

function catalog.getOmegaEffects(blurRoot)
	local list = {}
	local root = blurRoot or (workspace:FindFirstChild('Blur'))
	local effRoot = root and root:FindFirstChild('Core') and root.Core:FindFirstChild('OmegaFX') and root.Core.OmegaFX:FindFirstChild('Effects')
	if not effRoot then return list end
	for _, catName in ipairs({'Aerial', 'Comet', 'Mine'}) do
		local cf = effRoot:FindFirstChild(catName)
		local omegaSub = cf and cf:FindFirstChild('Omega')
		if omegaSub then
			local mods = omegaSub:GetChildren()
			table.sort(mods, function(a, b) return a.Name < b.Name end)
			for _, m in ipairs(mods) do
				if m:IsA('ModuleScript') then
					table.insert(list, {
						id = catName .. '/' .. m.Name,
						category = catName,
						name = m.Name,
						module = m,
					})
				end
			end
		end
	end
	return list
end

function catalog.getPyroById(id)
	for _, p in ipairs(catalog.pyroPresets) do
		if p.id == id then return p end
	end
	return catalog.pyroPresets[1]
end

function catalog.getFireworkById(id)
	for _, f in ipairs(catalog.fireworkPresets) do
		if f.id == id then return f end
	end
	return catalog.fireworkPresets[1]
end

return catalog
