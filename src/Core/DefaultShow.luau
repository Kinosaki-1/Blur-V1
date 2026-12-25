local allRigSel = {
	{fixture = 'profile', module = 'main', all = true},
	{fixture = 'magic panel', module = 'main', all = true},
	{fixture = 'laser', module = 'main', all = true},
	{fixture = 'display', module = 'main', all = true},
}

local lightsSel = {
	{fixture = 'profile', module = 'main', all = true},
	{fixture = 'magic panel', module = 'main', all = true},
	{fixture = 'laser', module = 'main', all = true},
}

local laserFlatSel = {{fixture = 'laser', module = 'main', all = true}}
local laserBottomSel = {{fixture = 'laser', module = 'main', indices = {1, 2}}}
local laserTopSel = {{fixture = 'laser', module = 'main', indices = {3, 4}}}
local profSel = {{fixture = 'profile', module = 'main', all = true}}

local profOdds, profEvens = {}, {}
for i = 1, 24 do
	if i % 2 == 1 then table.insert(profOdds, i) else table.insert(profEvens, i) end
end

local function mkQL(name, shape, beamMode, colorMode, color, spread, amp, freq, fx, mirrorPair, groupSel)
	return {
		name = name,
		kind = 'quickLaser',
		shape = shape,
		shapeFx = fx or 'none',
		beamMode = beamMode or 'beams',
		colorMode = colorMode or 'manual',
		color = color,
		spread = spread or 92,
		waveAmp = amp or 72,
		waveFreq = freq or 2,
		density = 32,
		mirrorPair = mirrorPair ~= false,
		triggerMode = 'solo',
		group = groupSel or laserFlatSel,
	}
end

local qlSlots = {
	['1,2'] = mkQL('All: Crimson Grid',   'isoxoMatrix',      'beams',      'manual',     {255, 20, 30},   96, 78, 2.2, 'none',      true,  laserFlatSel),
	['1,3'] = mkQL('All: Red/White Mtx',  'isoxoMatrix',      'beams',      'redWhite',   nil,             95, 76, 2.0, 'none',      true,  laserFlatSel),
	['1,4'] = mkQL('All: Ice Cyan X',     'crossX',           'beams',      'manual',     {110, 235, 255}, 96, 78, 2.2, 'none',      true,  laserFlatSel),
	['1,5'] = mkQL('All: Rainbow Rib',    'transverseRibbon', 'transverse', 'rainbow',    nil,             92, 82, 2.0, 'none',      false, laserFlatSel),

	['2,1'] = mkQL('Bot: Teal Bowtie',    'splitOpen',        'sheet',      'manual',     {0, 228, 245},   94, 70, 1.5, 'softEnds',  true,  laserBottomSel),
	['2,2'] = mkQL('Bot: Red Matrix',     'isoxoMatrix',      'beams',      'manual',     {255, 25, 35},   96, 76, 2.0, 'none',      true,  laserBottomSel),
	['2,3'] = mkQL('Bot: Dual Purple',    'dualWingSplit',    'hybrid',     'manual',     {165, 40, 255},  92, 74, 1.6, 'softEnds',  true,  laserBottomSel),
	['2,4'] = mkQL('Bot: Liquid Cyan',    'liquidSky',        'beams',      'manual',     {0, 230, 255},   92, 78, 1.8, 'none',      true,  laserBottomSel),
	['2,5'] = mkQL('Bot: Green Slice',    'multiZoneSlice',   'beams',      'manual',     {20, 255, 70},   88, 60, 1.6, 'inwardWave',true,  laserBottomSel),

	['3,1'] = mkQL('Top: White Cross X',  'crossX',           'beams',      'manual',     {255, 255, 255}, 94, 76, 2.0, 'none',      true,  laserTopSel),
	['3,2'] = mkQL('Top: Cyan Canopy',    'canopySheet',      'sheet',      'manual',     {0, 235, 255},   94, 66, 1.5, 'softEnds',  true,  laserTopSel),
	['3,3'] = mkQL('Top: Mag/Red Wings',  'dualWingSplit',    'sheet',      'manual',     {255, 35, 165},  94, 72, 1.6, 'softEnds',  true,  laserTopSel),
	['3,4'] = mkQL('Top: Write Out Swp',  'writeOutFan',      'hybrid',     'sweepLH',    nil,             92, 68, 1.6, 'colorWing', true,  laserTopSel),
	['3,5'] = mkQL('Top: Silhouette Msk', 'silhouetteCurtain','hybrid',     'purpleCyan', nil,             92, 64, 1.5, 'softEnds',  true,  laserTopSel),

	['4,1'] = mkQL('Bot: UV Violet Hold', 'canopySheet',      'sheet',      'manual',     {75, 35, 255},   88, 60, 1.2, 'softEnds',  true,  laserBottomSel),
	['4,2'] = mkQL('Top: White Diamond',  'diamondLattice',   'beams',      'manual',     {255, 255, 255}, 96, 80, 2.4, 'none',      true,  laserTopSel),
	['4,3'] = mkQL('Bot: Blue Split',     'splitBeams',       'beams',      'manual',     {45, 95, 255},   90, 68, 2.0, 'none',      true,  laserBottomSel),
	['4,4'] = mkQL('Top: Red/White V-Fan','doubleFan',        'beams',      'redWhite',   nil,             94, 76, 2.0, 'none',      true,  laserTopSel),
	['4,5'] = mkQL('All: + Crosshair',    'crosshair',        'beams',      'redWhite',   nil,             96, 85, 2.0, 'none',      false, laserFlatSel),
	['5,1'] = mkQL('All: Mag Propeller',  'propeller',        'sheet',      'manual',     {195, 40, 255},  96, 85, 2.4, 'none',      false, laserFlatSel),
	['5,2'] = mkQL('All: 360 Starburst',  'starburst',        'beams',      'manual',     {35, 85, 255},   96, 88, 2.0, 'none',      false, laserFlatSel),
	['5,3'] = mkQL('Bot: Bowtie Inflate', 'bowtieGrow',       'sheet',      'manual',     {0, 228, 245},   94, 85, 1.2, 'softEnds',  true,  laserBottomSel),
	['5,4'] = mkQL('All: S-Hook Twins',   'sHook',            'beams',      'manual',     {0, 230, 255},   94, 82, 1.8, 'none',      true,  laserFlatSel),
	['5,5'] = mkQL('All: Dot Ring+Rays',  'dotRingRays',      'beams',      'manual',     {45, 255, 130},  94, 84, 1.8, 'none',      false, laserFlatSel),
}

local function qlCue(id, label, startTime, duration, shape, beamMode, colorMode, color, spread, amp, freq, fx, mirrorPair, groupSel)
	return {
		id = id,
		kind = 'effect',
		label = label,
		startTime = startTime,
		duration = duration,
		data = mkQL(label, shape, beamMode, colorMode, color, spread, amp, freq, fx, mirrorPair, groupSel),
	}
end

local function buildIsoTrackData()
	local bot = {
		-- 02.30s..06.30s: Rapid Red/Cyan/White Chop Matrix
		qlCue('d1_1',  '02.3s Cyan Hit (All)',      2.30, 0.20, 'isoxoMatrix',    'beams', 'manual',   {0, 225, 255},   96, 78, 2.4, 'none',     true,  laserFlatSel),
		qlCue('d1_2',  '02.5s Crimson (All)',       2.50, 0.20, 'isoxoMatrix',    'beams', 'manual',   {255, 20, 30},   96, 78, 2.4, 'none',     true,  laserFlatSel),
		qlCue('d1_3',  '02.7s Ice Cyan (All)',      2.70, 0.20, 'crossX',         'beams', 'manual',   {140, 235, 255}, 96, 80, 2.4, 'none',     true,  laserFlatSel),
		qlCue('d1_4',  '02.9s Red Grid Bot',        2.90, 0.20, 'isoxoMatrix',    'beams', 'manual',   {255, 20, 30},   96, 78, 2.2, 'none',     true,  laserBottomSel),
		qlCue('d1_5',  '03.1s Cyan Grid (All)',     3.10, 0.20, 'isoxoMatrix',    'beams', 'manual',   {0, 225, 255},   96, 78, 2.4, 'none',     true,  laserFlatSel),
		qlCue('d1_6',  '03.3s Crimson Grid Bot',    3.30, 0.30, 'isoxoMatrix',    'beams', 'manual',   {255, 20, 30},   96, 78, 2.2, 'none',     true,  laserBottomSel),
		qlCue('d1_7',  '03.6s Cyan Flash (All)',    3.60, 0.15, 'isoxoMatrix',    'beams', 'manual',   {0, 225, 255},   96, 80, 2.6, 'twist',    true,  laserFlatSel),
		qlCue('d1_8',  '03.75s Red Matrix Bot',     3.75, 0.25, 'isoxoMatrix',    'beams', 'manual',   {255, 22, 32},   96, 78, 2.2, 'none',     true,  laserBottomSel),
		qlCue('d1_9',  '04.0s Cyan->White (All)',   4.00, 0.20, 'crossX',         'beams', 'manual',   {180, 235, 255}, 96, 80, 2.4, 'none',     true,  laserFlatSel),
		qlCue('d1_10', '04.2s Crimson Bot',         4.20, 0.20, 'isoxoMatrix',    'beams', 'manual',   {255, 20, 30},   96, 78, 2.2, 'none',     true,  laserBottomSel),
		qlCue('d1_11', '04.4s Ice White (All)',     4.40, 0.20, 'isoxoMatrix',    'beams', 'manual',   {120, 235, 255}, 96, 80, 2.4, 'none',     true,  laserFlatSel),
		qlCue('d1_12', '04.6s Red Matrix Bot',      4.60, 0.70, 'isoxoMatrix',    'beams', 'manual',   {255, 22, 32},   96, 78, 2.2, 'none',     true,  laserBottomSel),
		qlCue('d1_13', '05.3s Cyan/White (All)',    5.30, 0.20, 'isoxoMatrix',    'beams', 'manual',   {160, 235, 255}, 96, 80, 2.4, 'none',     true,  laserFlatSel),
		qlCue('d1_14', '05.5s Red Grid Bot',        5.50, 0.25, 'isoxoMatrix',    'beams', 'manual',   {255, 20, 30},   96, 78, 2.2, 'none',     true,  laserBottomSel),
		qlCue('d1_15', '05.75s Red/White Fold Bot', 5.75, 0.55, 'diamondLattice', 'beams', 'redWhite', nil,             96, 82, 2.4, 'none',     true,  laserBottomSel),

		-- 06.30s..09.10s: Pinch, Blackout, + Crosshair, Bowtie Inflate, Double Diamond
		qlCue('d2_1',  '06.3s Tight Crimson Pinch', 6.30, 0.30, 'splitBeams',     'beams', 'manual',   {255, 20, 30},   52, 48, 2.4, 'none',     false, laserFlatSel),
		qlCue('d2_2',  '06.9s White/Red Snap',      6.90, 0.20, 'splitBeams',     'beams', 'redWhite', nil,             68, 65, 2.2, 'none',     true,  laserFlatSel),
		qlCue('d2_3',  '07.1s + Crosshair (All)',   7.10, 0.30, 'crosshair',      'beams', 'redWhite', nil,             96, 88, 2.0, 'none',     false, laserFlatSel),
		qlCue('d2_4',  '07.5s Bowtie Grow Bot',     7.50, 1.10, 'bowtieGrow',     'sheet', 'manual',   {0, 228, 245},   96, 86, 1.1, 'softEnds', true,  laserBottomSel),
		qlCue('d2_5',  '08.6s White Diamond Bot',   8.60, 0.50, 'diamondLattice', 'beams', 'manual',   {255, 255, 255}, 96, 84, 2.2, 'none',     true,  laserBottomSel),
	}
	local top = {
		qlCue('d1_4t',  '02.9s Red Grid Top',       2.90, 0.20, 'isoxoMatrix',    'beams', 'manual',   {255, 20, 30},   92, 76, 2.2, 'none',     true,  laserTopSel),
		qlCue('d1_6t',  '03.3s Red/Purp X Top',     3.30, 0.30, 'crossX',         'beams', 'manual',   {255, 40, 120},  92, 76, 2.2, 'none',     true,  laserTopSel),
		qlCue('d1_8t',  '03.75s Red X Top',         3.75, 0.25, 'crossX',         'beams', 'manual',   {255, 25, 35},   92, 76, 2.2, 'none',     true,  laserTopSel),
		qlCue('d1_10t', '04.2s Crimson X Top',      4.20, 0.20, 'crossX',         'beams', 'manual',   {255, 25, 35},   92, 76, 2.2, 'none',     true,  laserTopSel),
		qlCue('d1_12t', '04.6s White->Red Top',     4.60, 0.70, 'doubleFan',      'beams', 'redWhite', nil,             92, 78, 2.4, 'none',     true,  laserTopSel),
		qlCue('d1_14t', '05.5s Red X Top',          5.50, 0.25, 'crossX',         'beams', 'manual',   {255, 25, 35},   92, 76, 2.2, 'none',     true,  laserTopSel),
		qlCue('d1_15t', '05.75s White X Fold Top',  5.75, 0.55, 'crossX',         'beams', 'manual',   {255, 255, 255}, 94, 80, 2.4, 'none',     true,  laserTopSel),
		qlCue('d2_4t',  '07.5s Bowtie Grow Top',    7.50, 1.10, 'bowtieGrow',     'sheet', 'manual',   {45, 242, 255},  94, 82, 1.1, 'softEnds', true,  laserTopSel),
		qlCue('d2_5t',  '08.6s White Cross Top',    8.60, 0.50, 'crossX',         'beams', 'manual',   {255, 255, 255}, 96, 84, 2.2, 'none',     true,  laserTopSel),
	}

	local function addPhrase(tag, t0, ending)
		table.insert(bot, qlCue(tag..'1b', tag..' Teal Wedge',    t0,      0.30, 'bowtieGrow',    'sheet',  'manual',   {0, 228, 245},   92, 76, 1.5, 'softEnds', true,  laserBottomSel))
		table.insert(top, qlCue(tag..'1t', tag..' Red/Wht Cross', t0,      0.30, 'crosshair',     'beams',  'redWhite', nil,             94, 80, 2.0, 'none',     false, laserTopSel))

		table.insert(bot, qlCue(tag..'2b', tag..' Cyan Wing',     t0+0.30, 0.30, 'splitOpen',     'sheet',  'manual',   {0, 232, 248},   94, 74, 1.5, 'softEnds', true,  laserBottomSel))
		table.insert(top, qlCue(tag..'2t', tag..' Red/Wht Mtx',   t0+0.30, 0.30, 'isoxoMatrix',   'beams',  'redWhite', nil,             94, 78, 2.2, 'none',     true,  laserTopSel))

		table.insert(bot, qlCue(tag..'3b', tag..' Cyan Wedge',    t0+0.60, 0.35, 'dualWingSplit', 'sheet',  'manual',   {0, 235, 255},   92, 72, 1.6, 'softEnds', true,  laserBottomSel))
		table.insert(top, qlCue(tag..'3t', tag..' Pink/Wht X',    t0+0.60, 0.35, 'crossX',        'beams',  'manual',   {255, 165, 230}, 94, 78, 2.2, 'none',     true,  laserTopSel))

		table.insert(bot, qlCue(tag..'4b', tag..' Purp Wing',     t0+0.95, 0.40, 'dualWingSplit', 'hybrid', 'manual',   {165, 40, 255},  94, 74, 1.6, 'softEnds', true,  laserBottomSel))
		table.insert(top, qlCue(tag..'4t', tag..' Cyan Blue Fan', t0+0.95, 0.40, 'isoxoMatrix',   'beams',  'manual',   {0, 185, 255},   94, 78, 2.2, 'none',     true,  laserTopSel))

		table.insert(bot, qlCue(tag..'5a', tag..' Red X (All)',   t0+1.35, 0.25, 'crossX',        'beams',  'manual',   {255, 20, 35},   96, 80, 2.2, 'none',     true,  laserFlatSel))
		table.insert(bot, qlCue(tag..'6a', tag..' Razor Spin',    t0+1.60, 0.25, 'razorLine',     'beams',  'redWhite', nil,             96, 88, 2.2, 'none',     false, laserFlatSel))

		table.insert(bot, qlCue(tag..'7b', tag..' Red/Wht Low',   t0+1.85, 0.30, 'doubleFan',     'beams',  'redWhite', nil,             94, 78, 2.2, 'none',     true,  laserBottomSel))
		table.insert(top, qlCue(tag..'7t', tag..' Top Cyan Sh',   t0+1.85, 0.30, 'canopySheet',   'sheet',  'manual',   {0, 235, 245},   94, 68, 1.5, 'softEnds', true,  laserTopSel))

		table.insert(bot, qlCue(tag..'8b', tag..' Purp/Cyan Sh',  t0+2.15, 0.40, 'dualWingSplit', 'sheet',  'purpleCyan',nil,            94, 74, 1.6, 'softEnds', true,  laserBottomSel))
		table.insert(top, qlCue(tag..'8t', tag..' White/Cyan X',  t0+2.15, 0.40, 'crossX',        'beams',  'manual',   {120, 240, 255}, 94, 78, 2.2, 'none',     true,  laserTopSel))

		table.insert(bot, qlCue(tag..'9b', tag..' Blue Step Mtx', t0+2.55, 0.65, 'isoxoMatrix',   'beams',  'manual',   {35, 115, 255},  92, 76, 2.2, 'twist',    true,  laserBottomSel))
		table.insert(top, qlCue(tag..'9t', tag..' White Sweep',   t0+2.55, 0.65, 'flatFan',       'beams',  'manual',   {255, 255, 255}, 56, 78, 2.0, 'twist',    true,  laserTopSel))

		if ending == 'propeller' then
			table.insert(bot, qlCue(tag..'pb', tag..' Mag Prop',  t0+3.20, 0.30, 'propeller',     'sheet',  'manual',   {195, 40, 255},  96, 86, 2.4, 'none',     false, laserFlatSel))
			table.insert(bot, qlCue(tag..'pw', tag..' Wht Burst', t0+3.50, 0.10, 'crossX',        'beams',  'manual',   {255, 255, 255}, 98, 86, 2.4, 'none',     true,  laserFlatSel))
		elseif ending == 'greenSnap' then
			table.insert(bot, qlCue(tag..'gr', tag..' Grn Flash', t0+3.20, 0.15, 'flatFan',       'beams',  'manual',   {25, 255, 95},   78, 72, 2.0, 'none',     true,  laserFlatSel))
		end
	end

	addPhrase('pA', 9.10,  'propeller')  -- 09.10..12.70
	addPhrase('pB', 12.70, 'cutout')     -- 12.70..16.00 (blackout at 15.90 via tr_lc)
	addPhrase('pC', 16.00, 'greenSnap')  -- 16.00..19.35

	-- 19.35s..22.80s: Double Diamond Finale -> Red/Wht Strobe -> Blackout -> 360 Starburst Outro
	table.insert(bot, qlCue('f_1b', '19.35s Cyan Diamond Bot', 19.35, 0.65, 'diamondLattice','beams', 'manual',   {0, 225, 255},   98, 84, 2.2, 'none',     true,  laserBottomSel))
	table.insert(top, qlCue('f_1t', '19.35s Cyan Cross Top',   19.35, 0.65, 'crossX',        'beams', 'manual',   {110, 240, 255}, 96, 82, 2.2, 'none',     true,  laserTopSel))

	table.insert(bot, qlCue('f_2',  '20.0s Amber/Wht Dia',     20.00, 0.20, 'diamondLattice','beams', 'manual',   {255, 195, 95},  98, 84, 2.4, 'none',     true,  laserFlatSel))
	table.insert(bot, qlCue('f_3b', '20.2s Crimson Dia Bot',   20.20, 0.30, 'diamondLattice','beams', 'manual',   {255, 25, 35},   98, 84, 2.4, 'none',     true,  laserBottomSel))
	table.insert(top, qlCue('f_3t', '20.2s White Burst Top',   20.20, 0.30, 'crossX',        'beams', 'manual',   {255, 255, 255}, 98, 84, 2.4, 'none',     true,  laserTopSel))
	table.insert(bot, qlCue('f_4',  '20.5s Red/Wht Strobe',    20.50, 0.40, 'isoxoMatrix',   'beams', 'redWhite', nil,             98, 84, 2.6, 'none',     true,  laserFlatSel))
	table.insert(bot, qlCue('f_5',  '20.9s Collapse Pinch',    20.90, 0.25, 'splitBeams',    'beams', 'redWhite', nil,             48, 46, 2.2, 'none',     true,  laserFlatSel))

	table.insert(bot, qlCue('f_6b', '21.45s Narrow Red Bot',   21.45, 0.55, 'flatFan',       'beams', 'manual',   {255, 25, 35},   52, 72, 2.4, 'none',     true,  laserBottomSel))
	table.insert(top, qlCue('f_6t', '21.45s Narrow Wht Top',   21.45, 0.55, 'flatFan',       'beams', 'manual',   {255, 255, 255}, 48, 72, 2.4, 'none',     true,  laserTopSel))

	table.insert(bot, qlCue('f_7',  '22.0s 360 Blue Starburst',22.00, 0.35, 'starburst',     'beams', 'manual',   {35, 85, 255},   96, 88, 2.0, 'none',     false, laserFlatSel))
	table.insert(bot, qlCue('f_8',  '22.35s Mag Starburst',    22.35, 0.15, 'starburst',     'beams', 'manual',   {195, 35, 255},  96, 88, 2.0, 'none',     false, laserFlatSel))
	table.insert(bot, qlCue('f_9',  '22.5s Crimson Starburst', 22.50, 0.15, 'starburst',     'beams', 'manual',   {255, 25, 35},   96, 88, 2.0, 'none',     false, laserFlatSel))
	table.insert(bot, qlCue('f_10', '22.65s White X Outro',    22.65, 0.15, 'crossX',        'beams', 'manual',   {255, 255, 255}, 96, 84, 2.0, 'none',     true,  laserFlatSel))

	return bot, top
end

local isoBotClips, isoTopClips = buildIsoTrackData()

local function buildSong1TrackData()
	local bot = {
		-- ACT 1 (00.00s..33.40s): Monotone Scans, Multi-Hub Interference & Beat Pinch/Explosions
		qlCue('s1_01',  '00s Ice Beam Scan',       0.00, 2.70, 'singleScan',     'beams',  'manual',   {90, 210, 255},  88, 65, 1.0, 'none',     false, laserFlatSel),
		qlCue('s1_02a', '02.7s Low Sweep Up Bot',  2.70, 0.55, 'fanBloom',       'beams',  'manual',   {35, 125, 255},  94, 84, 1.0, 'none',     true,  laserBottomSel),
		qlCue('s1_02b', '03.25s Vert Pinch (All)', 3.25, 0.15, 'splitBeams',     'beams',  'manual',   {45, 140, 255},  14, 72, 1.0, 'none',     true,  laserFlatSel),
		qlCue('s1_02c', '03.4s 5-Ray Cyan Fan',    3.40, 0.95, 'fanBloom',       'beams',  'manual',   {0, 225, 255},   92, 86, 1.0, 'none',     true,  laserFlatSel),
		qlCue('s1_03b', '04.8s Teal Pulse Dia B',  4.80, 1.30, 'pulseDiamond',   'beams',  'manual',   {20, 255, 145},  96, 82, 2.4, 'none',     true,  laserBottomSel),
		qlCue('s1_04',  '06.1s Green Pinch burst', 6.10, 0.40, 'splitBeams',     'beams',  'manual',   {25, 255, 110},  72, 68, 2.0, 'none',     true,  laserFlatSel),
		qlCue('s1_05',  '06.5s Gold/Mag Burst',    6.50, 0.75, 'starburst',      'beams',  'manual',   {255, 215, 70},  96, 86, 2.2, 'none',     false, laserFlatSel),
		qlCue('s1_06b', '07.25s Cyan 2-Hub Bot',   7.25, 2.45, 'dualHubX',       'beams',  'manual',   {0, 225, 255},   96, 82, 1.4, 'none',     false, laserBottomSel),
		qlCue('s1_07b', '09.7s Deep Blue Pinch B', 9.70, 0.55, 'splitBeams',     'beams',  'manual',   {65, 60, 255},   66, 62, 1.6, 'none',     true,  laserBottomSel),
		qlCue('s1_08b', '10.25s Gold V-Web Bot',   10.25,3.05, 'doubleFan',      'beams',  'manual',   {255, 200, 80},  90, 28, 1.0, 'none',     true,  laserBottomSel),
		qlCue('s1_09b', '13.3s Royal Blue Dia B',  13.30,2.35, 'diamondLattice', 'beams',  'manual',   {40, 120, 255},  96, 82, 1.6, 'none',     true,  laserBottomSel),
		qlCue('s1_10',  '15.65s Vert Razor Slit',  15.65,0.45, 'bowtieGrow',     'sheet',  'manual',   {255, 160, 225}, 34, 96, 1.8, 'softEnds', true,  laserFlatSel),
		qlCue('s1_11',  '16.1s White/Purp Star',   16.10,0.70, 'starburst',      'beams',  'manual',   {220, 165, 255}, 96, 86, 2.0, 'none',     false, laserFlatSel),
		qlCue('s1_12b', '16.8s Cyan 2-Hub Web B',  16.80,1.80, 'dualHubX',       'beams',  'manual',   {0, 230, 245},   96, 80, 1.4, 'none',     false, laserBottomSel),
		qlCue('s1_13b', '18.6s Cobalt Blue V Bot', 18.60,1.25, 'diamondLattice', 'beams',  'manual',   {35, 95, 255},   94, 78, 1.4, 'none',     true,  laserBottomSel),
		qlCue('s1_14b', '19.85s Green Slash Bot',  19.85,1.30, 'razorLine',      'beams',  'manual',   {35, 255, 110},  96, 84, 1.2, 'none',     false, laserBottomSel),
		qlCue('s1_15b', '21.15s Green + Cross B',  21.15,0.75, 'crosshair',      'beams',  'manual',   {30, 255, 110},  96, 86, 1.4, 'none',     false, laserBottomSel),
		qlCue('s1_16b', '21.9s Narrow Teal Bow B', 21.90,1.00, 'splitBeams',     'beams',  'manual',   {0, 215, 240},   48, 86, 1.2, 'none',     true,  laserBottomSel),
		qlCue('s1_17b', '22.9s W-Crown Bot',       22.90,1.30, 'liquidSky',      'beams',  'manual',   {0, 235, 255},   92, 65, 2.0, 'none',     true,  laserBottomSel),
		qlCue('s1_18',  '24.2s Purp/Gold Dual Hub',24.20,1.20, 'dualHubX',       'beams',  'manual',   {220, 110, 255}, 94, 84, 1.8, 'none',     false, laserFlatSel),
		qlCue('s1_19',  '26.75s Gold Wheel Star',  26.75,0.65, 'starburst',      'beams',  'manual',   {255, 225, 65},  96, 86, 2.0, 'none',     false, laserFlatSel),
		qlCue('s1_20',  '27.4s Cyan S-Hook Twins', 27.40,2.05, 'sHook',          'beams',  'manual',   {0, 225, 255},   94, 84, 1.8, 'none',     true,  laserFlatSel),
		qlCue('s1_21b', '29.45s Gold Hollow Dia B',29.45,1.30, 'square',         'beams',  'manual',   {255, 210, 50},  86, 84, 1.2, 'none',     false, laserBottomSel),
		qlCue('s1_22b', '30.75s Grn Hollow Dia B', 30.75,1.40, 'diamondLattice', 'beams',  'manual',   {30, 255, 110},  94, 82, 1.5, 'none',     true,  laserBottomSel),
		qlCue('s1_23',  '32.15s Royal M-Crown->Pn',32.15,1.25, 'fanBloom',       'beams',  'manual',   {75, 115, 255},  90, 78, 1.6, 'none',     true,  laserFlatSel),

		-- ACT 2 (33.40s..61.80s): The Wall Show (Geometric Paths & Orbiting Dots, ZERO RockZ!)
		qlCue('s1_24b', '33.4s Portal Arch Bot',   33.40,1.55, 'portalArch',     'beams',  'manual',   {0, 200, 255},   92, 82, 1.4, 'none',     false, laserBottomSel),
		qlCue('s1_25b', '35.4s Butterfly Loop B',  35.40,5.35, 'butterflyLoop',  'beams',  'manual',   {0, 235, 255},   92, 84, 1.4, 'none',     false, laserBottomSel),
		qlCue('s1_26b', '40.75s Pillars Gold->Cyn',40.75,5.60, 'vertPillars',    'beams',  'manual',   {0, 225, 255},   88, 80, 1.2, 'none',     false, laserBottomSel),
		qlCue('s1_27',  '46.35s Purp Slit->Box',   46.35,1.35, 'square',         'beams',  'manual',   {165, 65, 255},  84, 84, 1.2, 'none',     false, laserFlatSel),
		qlCue('s1_28b', '47.7s Dot Polygon Ring B',47.70,4.15, 'dotRingRays',    'beams',  'manual',   {35, 110, 255},  92, 86, 1.5, 'none',     false, laserBottomSel),
		qlCue('s1_29b', '51.85s Inflate Vase Bot', 51.85,2.40, 'butterflyLoop',  'beams',  'manual',   {0, 235, 255},   86, 86, 1.5, 'none',     false, laserBottomSel),
		qlCue('s1_30b', '54.25s Neon Circle Bot',  54.25,1.70, 'circle',         'beams',  'rainbow',  nil,             84, 84, 1.2, 'none',     false, laserBottomSel),
		qlCue('s1_31',  '57.4s Gold Square Start', 57.40,0.50, 'square',         'beams',  'manual',   {255, 215, 45},  88, 88, 0.8, 'none',     false, laserFlatSel),
		qlCue('s1_32',  '57.9s Cyan Spin Square',  57.90,2.50, 'square',         'beams',  'manual',   {0, 225, 255},   90, 90, 0.8, 'none',     false, laserFlatSel),
		qlCue('s1_33',  '60.4s Gold/Red Spin Sq',  60.40,0.95, 'square',         'beams',  'manual',   {255, 145, 40},  90, 90, 0.8, 'none',     false, laserFlatSel),
		qlCue('s1_34',  '61.35s Green Spin Square',61.35,0.45, 'square',         'beams',  'manual',   {25, 255, 95},   90, 90, 0.8, 'none',     false, laserFlatSel),
	}
	local top = {
		qlCue('s1_02t', '02.7s New Up Cyan V Top', 2.70, 0.55, 'flatFan',        'beams',  'manual',   {0, 230, 255},   78, 86, 1.0, 'none',     true,  laserTopSel),
		qlCue('s1_03t', '04.8s Cyan Crosshair T',  4.80, 1.30, 'crosshair',      'beams',  'manual',   {0, 235, 255},   94, 84, 1.4, 'none',     false, laserTopSel),
		qlCue('s1_06t', '07.25s Blue 2-Hub Top',   7.25, 2.45, 'starburst',      'beams',  'manual',   {25, 130, 255},  94, 84, 1.5, 'none',     false, laserTopSel),
		qlCue('s1_07t', '09.7s Mag Bowtie Pinch T',9.70, 0.55, 'bowtieGrow',     'sheet',  'manual',   {210, 45, 255},  68, 72, 1.5, 'softEnds', true,  laserTopSel),
		qlCue('s1_08t', '10.25s Mag Bowtie Top',   10.25,3.05, 'splitOpen',      'sheet',  'manual',   {255, 65, 195},  92, 65, 1.2, 'softEnds', true,  laserTopSel),
		qlCue('s1_09t', '13.3s Cyan Crisp X Top',  13.30,2.35, 'crossX',         'beams',  'manual',   {0, 230, 255},   94, 80, 1.4, 'none',     true,  laserTopSel),
		qlCue('s1_12t', '16.8s Teal Rays Top',     16.80,1.80, 'crossX',         'beams',  'manual',   {0, 225, 235},   92, 80, 1.4, 'none',     true,  laserTopSel),
		qlCue('s1_13t', '18.6s Cobalt Blue X Top', 18.60,1.25, 'crossX',         'beams',  'manual',   {45, 100, 255},  94, 80, 1.4, 'none',     true,  laserTopSel),
		qlCue('s1_14t', '19.85s Deep Blue X Top',  19.85,1.30, 'crossX',         'beams',  'manual',   {35, 85, 255},   94, 82, 1.4, 'none',     true,  laserTopSel),
		qlCue('s1_15t', '21.15s Green Star Top',   21.15,0.75, 'starburst',      'beams',  'manual',   {40, 255, 130},  94, 82, 1.5, 'none',     false, laserTopSel),
		qlCue('s1_16t', '21.9s Blue/Cyan X Top',   21.90,1.00, 'crossX',         'beams',  'manual',   {0, 185, 255},   86, 82, 1.4, 'none',     true,  laserTopSel),
		qlCue('s1_17t', '22.9s Cyan Glow Top',     22.90,1.30, 'canopySheet',    'sheet',  'manual',   {0, 225, 255},   90, 58, 1.2, 'softEnds', true,  laserTopSel),
		qlCue('s1_21t', '29.45s Red/Gold Rays T',  29.45,1.30, 'crossX',         'beams',  'manual',   {255, 95, 45},   94, 84, 1.2, 'none',     true,  laserTopSel),
		qlCue('s1_22t', '30.75s White Starburst T',30.75,1.40, 'starburst',      'beams',  'manual',   {120, 255, 160}, 94, 84, 1.6, 'none',     false, laserTopSel),
		qlCue('s1_24t', '33.4s Teal Tunnel Top',   33.40,1.55, 'splitBeams',     'beams',  'manual',   {45, 120, 255},  84, 78, 1.2, 'none',     true,  laserTopSel),
		qlCue('s1_25t', '35.4s Gold/Grn Loop Top', 35.40,5.35, 'spirograph',     'beams',  'manual',   {65, 255, 150},  88, 76, 1.3, 'none',     true,  laserTopSel),
		qlCue('s1_26t', '40.75s 3D Halo Ring Top', 40.75,5.60, 'circle',         'beams',  'manual',   {180, 255, 110}, 92, 82, 1.0, 'none',     false, laserTopSel),
		qlCue('s1_28t', '47.7s Grn Shafts Top',    47.70,4.15, 'chaserDots',     'beams',  'manual',   {35, 255, 115},  86, 86, 2.0, 'none',     false, laserTopSel),
		qlCue('s1_29t', '51.85s Violet Slit Top',  51.85,2.40, 'circle',         'beams',  'manual',   {65, 185, 255},  84, 82, 1.2, 'none',     false, laserTopSel),
		qlCue('s1_30t', '54.25s Purp Squeeze T',   54.25,1.70, 'circle',         'beams',  'manual',   {185, 55, 255},  82, 84, 1.2, 'none',     false, laserTopSel),
	}
	return bot, top
end

local s1BotClips, s1TopClips = buildSong1TrackData()

local qlTcSlots = {
	['1,2'] = {
		name = 'ISOxo dontstopme! 23s',
		duration = 22.8,
		loop = true,
		bpmLink = false,
		tracks = {
			{
				id = 'tr_song',
				name = 'Song Audio Sync',
				clips = {
					{id = 'iso_song', kind = 'song', label = 'ISOxo - dontstopme!', songId = 'rbxassetid://136646424759544', songName = 'dontstopme! - ISOxo', speed = 0.5, pitch = 1.54, offset = 0, startTime = 0, duration = 22.8},
				},
			},
			{
				id = 'tr_bottom',
				name = 'Bottom Lasers (2) / Full',
				clips = isoBotClips,
			},
			{
				id = 'tr_top',
				name = 'Top Lasers (2)',
				clips = isoTopClips,
			},
			{
				id = 'tr_lc',
				name = 'Laser Live Control',
				clips = {
					{id = 'vlc_bo1', kind = 'blackout', label = '00s Intro Blackout', startTime = 0, duration = 2.30},
					{id = 'vlc_1', kind = 'laserLC', label = 'Drop 1 Choppy Matrix', startTime = 2.30, duration = 4.30, patch = {autoZoomTarget = false, sizeX = 112, sizeY = 92, spreadPct = 100, beamWidth = 75, rotZ = 0, brightness = 100, mirrorPair = true, blackout = false, color = {255, 25, 35}, qfx = {l1 = 'beatZoom', l2 = 'none', l3 = 'redCyanWhite', l4 = 'none'}}},
					{id = 'vlc_bo2', kind = 'blackout', label = '06.6s Dead Blackout', startTime = 6.60, duration = 0.30},
					{id = 'vlc_2', kind = 'laserLC', label = 'Crosshair Snap', startTime = 6.90, duration = 0.50, patch = {autoZoomTarget = false, sizeX = 100, sizeY = 100, spreadPct = 95, beamWidth = 90, rotZ = 0, brightness = 100, mirrorPair = true, blackout = false, color = {255, 255, 255}, qfx = {l1 = 'none', l2 = 'none', l3 = 'none', l4 = 'none'}}},
					{id = 'vlc_bo3', kind = 'blackout', label = '07.4s Cutout', startTime = 7.40, duration = 0.10},
					{id = 'vlc_3', kind = 'laserLC', label = 'Bowtie Inflate', startTime = 7.50, duration = 1.10, patch = {autoZoomTarget = false, sizeX = 110, sizeY = 125, spreadPct = 100, beamWidth = 95, rotZ = 0, brightness = 100, mirrorPair = true, blackout = false, color = {0, 228, 245}, qfx = {l1 = 'none', l2 = 'none', l3 = 'none', l4 = 'none'}}},
					{id = 'vlc_4', kind = 'laserLC', label = 'Lattice + Phrases A/B', startTime = 8.60, duration = 7.30, patch = {autoZoomTarget = false, sizeX = 110, sizeY = 100, spreadPct = 96, beamWidth = 76, rotZ = 0, brightness = 100, mirrorPair = true, blackout = false, color = {255, 255, 255}, qfx = {l1 = 'beatZoom', l2 = 'rockZ', l3 = 'none', l4 = 'none'}}},
					{id = 'vlc_bo4', kind = 'blackout', label = '15.9s Phrase Cut', startTime = 15.90, duration = 0.10},
					{id = 'vlc_5', kind = 'laserLC', label = 'Phrase C + Diamond', startTime = 16.00, duration = 4.00, patch = {autoZoomTarget = false, sizeX = 114, sizeY = 104, spreadPct = 98, beamWidth = 76, rotZ = 0, brightness = 100, mirrorPair = true, blackout = false, color = {255, 255, 255}, qfx = {l1 = 'beatZoom', l2 = 'rockZ', l3 = 'none', l4 = 'none'}}},
					{id = 'vlc_6', kind = 'laserLC', label = 'Finale Color Strobe', startTime = 20.00, duration = 0.90, patch = {autoZoomTarget = false, sizeX = 118, sizeY = 108, spreadPct = 100, beamWidth = 74, rotZ = 0, brightness = 100, mirrorPair = true, blackout = false, color = {255, 25, 35}, qfx = {l1 = 'beatZoom', l2 = 'none', l3 = 'redCyanWhite', l4 = 'none'}}},
					{id = 'vlc_7', kind = 'laserLC', label = 'Tight Collapse', startTime = 20.90, duration = 0.25, patch = {autoZoomTarget = false, sizeX = 56, sizeY = 95, spreadPct = 58, beamWidth = 80, rotZ = 0, brightness = 100, mirrorPair = true, blackout = false, color = {255, 25, 35}, qfx = {l1 = 'none', l2 = 'none', l3 = 'none', l4 = 'none'}}},
					{id = 'vlc_bo5', kind = 'blackout', label = '21.15s Drop Cut', startTime = 21.15, duration = 0.30},
					{id = 'vlc_8', kind = 'laserLC', label = 'Fan Strobe Build', startTime = 21.45, duration = 0.55, patch = {autoZoomTarget = false, sizeX = 64, sizeY = 105, spreadPct = 64, beamWidth = 78, rotZ = 0, brightness = 100, mirrorPair = true, blackout = false, color = {255, 255, 255}, qfx = {l1 = 'none', l2 = 'none', l3 = 'none', l4 = 'strobe'}}},
					{id = 'vlc_9', kind = 'laserLC', label = '360 Starburst Outro', startTime = 22.00, duration = 0.80, patch = {autoZoomTarget = false, sizeX = 115, sizeY = 115, spreadPct = 100, beamWidth = 85, rotZ = 0, brightness = 100, mirrorPair = false, blackout = false, color = {35, 85, 255}, qfx = {l1 = 'beatZoom', l2 = 'none', l3 = 'none', l4 = 'none'}}},
				},
			},
		},
	},
	['2,3'] = {
		name = 'Song 1 Wall Show 62s',
		duration = 61.8,
		loop = true,
		bpmLink = false,
		tracks = {
			{
				id = 's1_tr_song',
				name = 'Song 1 Audio Sync',
				clips = {
					{id = 's1_song', kind = 'song', label = 'Song 1 (Wall Show)', songId = 'rbxassetid://80977456362355', songName = 'Song 1 (Wall Show)', speed = 0.5, pitch = 2.0, offset = 0, startTime = 0, duration = 61.8},
				},
			},
			{
				id = 's1_tr_bot',
				name = 'Bottom Lasers (2) / Full',
				clips = s1BotClips,
			},
			{
				id = 's1_tr_top',
				name = 'Top Lasers (2)',
				clips = s1TopClips,
			},
			{
				id = 's1_tr_lc',
				name = 'Laser Live Control',
				clips = {
					{id = 's1_lc1', kind = 'laserLC', label = 'Intro Scan -> Bloom', startTime = 0.00, duration = 4.35, patch = {autoZoomTarget = false, sizeX = 95, sizeY = 92, spreadPct = 92, beamWidth = 85, rotZ = 0, brightness = 100, mirrorPair = false, blackout = false, color = {0, 225, 255}, qfx = {l1 = 'none', l2 = 'none', l3 = 'none', l4 = 'none'}}},
					{id = 's1_bo1', kind = 'blackout', label = '04.35s Blackout', startTime = 4.35, duration = 0.45},
					{id = 's1_lc2', kind = 'laserLC', label = 'Act 1 Multi-Hub X', startTime = 4.80, duration = 10.85, patch = {autoZoomTarget = false, sizeX = 112, sizeY = 104, spreadPct = 98, beamWidth = 78, rotZ = 0, brightness = 100, mirrorPair = true, blackout = false, color = {0, 230, 255}, qfx = {l1 = 'beatZoom', l2 = 'none', l3 = 'none', l4 = 'none'}}},
					{id = 's1_lc2b', kind = 'laserLC', label = 'Vert Slit -> Star', startTime = 15.65, duration = 1.15, patch = {autoZoomTarget = false, sizeX = 108, sizeY = 108, spreadPct = 98, beamWidth = 86, rotZ = 0, brightness = 100, mirrorPair = false, blackout = false, color = {255, 165, 230}, qfx = {l1 = 'squeezeX', l2 = 'none', l3 = 'none', l4 = 'none'}}},
					{id = 's1_lc2c', kind = 'laserLC', label = '3-Hub Web + Slash', startTime = 16.80, duration = 8.60, patch = {autoZoomTarget = false, sizeX = 110, sizeY = 102, spreadPct = 98, beamWidth = 80, rotZ = 0, brightness = 100, mirrorPair = false, blackout = false, color = {0, 230, 255}, qfx = {l1 = 'beatZoom', l2 = 'none', l3 = 'none', l4 = 'none'}}},
					{id = 's1_bo2', kind = 'blackout', label = '25.4s Chasing Cut', startTime = 25.40, duration = 1.35},
					{id = 's1_lc3', kind = 'laserLC', label = 'Wheel + S-Hook', startTime = 26.75, duration = 2.70, patch = {autoZoomTarget = false, sizeX = 112, sizeY = 105, spreadPct = 98, beamWidth = 82, rotZ = 0, brightness = 100, mirrorPair = true, blackout = false, color = {255, 220, 65}, qfx = {l1 = 'beatZoom', l2 = 'none', l3 = 'none', l4 = 'none'}}},
					{id = 's1_lc3b', kind = 'laserLC', label = 'Spin Gold/Grn Dia', startTime = 29.45, duration = 5.50, patch = {autoZoomTarget = false, sizeX = 108, sizeY = 105, spreadPct = 96, beamWidth = 82, rotZ = 0, brightness = 100, mirrorPair = false, blackout = false, color = {255, 210, 50}, qfx = {l1 = 'beatZoom', l2 = 'slowSpinZ', l3 = 'none', l4 = 'none'}}},
					{id = 's1_bo3', kind = 'blackout', label = '34.95s Wall Cut', startTime = 34.95, duration = 0.45},
					{id = 's1_lc4', kind = 'laserLC', label = 'Wall Butterfly', startTime = 35.40, duration = 5.35, patch = {autoZoomTarget = false, sizeX = 98, sizeY = 98, spreadPct = 94, beamWidth = 82, rotZ = 0, brightness = 100, mirrorPair = false, blackout = false, color = {0, 235, 255}, qfx = {l1 = 'breathe', l2 = 'none', l3 = 'none', l4 = 'none'}}},
					{id = 's1_lc5', kind = 'laserLC', label = '3D Halo Ring + Cols', startTime = 40.75, duration = 5.60, patch = {autoZoomTarget = false, sizeX = 102, sizeY = 90, spreadPct = 95, beamWidth = 84, rotZ = 0, brightness = 100, mirrorPair = false, blackout = false, color = {0, 225, 255}, qfx = {l1 = 'breathe', l2 = 'rot3DX', l3 = 'none', l4 = 'none'}}},
					{id = 's1_lc6', kind = 'laserLC', label = 'Box/DotRing/Vase', startTime = 46.35, duration = 7.90, patch = {autoZoomTarget = false, sizeX = 96, sizeY = 96, spreadPct = 94, beamWidth = 82, rotZ = 0, brightness = 100, mirrorPair = false, blackout = false, color = {0, 230, 255}, qfx = {l1 = 'beatZoom', l2 = 'none', l3 = 'none', l4 = 'none'}}},
					{id = 's1_lc6b', kind = 'laserLC', label = 'Ring -> Violet Pinch', startTime = 54.25, duration = 1.70, patch = {autoZoomTarget = false, sizeX = 92, sizeY = 96, spreadPct = 90, beamWidth = 84, rotZ = 0, brightness = 100, mirrorPair = false, blackout = false, color = {185, 55, 255}, qfx = {l1 = 'squeezeX', l2 = 'none', l3 = 'none', l4 = 'none'}}},
					{id = 's1_bo4', kind = 'blackout', label = '55.95s Chasing Cut', startTime = 55.95, duration = 1.45},
					{id = 's1_lc7', kind = 'laserLC', label = 'Slow Spin Square', startTime = 57.40, duration = 4.40, patch = {autoZoomTarget = false, sizeX = 108, sizeY = 108, spreadPct = 98, beamWidth = 82, rotZ = 0, brightness = 100, mirrorPair = false, blackout = false, color = {255, 255, 255}, qfx = {l1 = 'beatZoom', l2 = 'slowSpinZ', l3 = 'none', l4 = 'none'}}},
				},
			},
		},
	},
	['1,3'] = {
		name = 'Bot/Top Trade 16s',
		duration = 16,
		loop = true,
		bpmLink = true,
		tracks = {
			{
				id = 'bt_bot',
				name = 'Bottom Lasers (2)',
				clips = {
					qlCue('bt1', 'Bot Teal Bowtie',   0,  4, 'splitOpen',    'sheet',  'manual', {0, 228, 245},   94, 70, 1.5, 'softEnds', true, laserBottomSel),
					qlCue('bt2', 'Bot Red Matrix',    8,  4, 'isoxoMatrix',  'beams',  'manual', {255, 25, 35},   96, 78, 2.2, 'none',     true, laserBottomSel),
					qlCue('bt3', 'Bot Dual Purple',   12, 4, 'dualWingSplit','hybrid', 'manual', {165, 40, 255},  94, 74, 1.8, 'softEnds', true, laserBottomSel),
				},
			},
			{
				id = 'bt_top',
				name = 'Top Lasers (2)',
				clips = {
					qlCue('tt1', 'Top White Cross X', 4,  4, 'crossX',       'beams',  'manual', {255, 255, 255}, 94, 78, 2.0, 'none',     true, laserTopSel),
					qlCue('tt2', 'Top Cyan Canopy',   12, 4, 'canopySheet',  'sheet',  'manual', {0, 235, 255},   94, 66, 1.5, 'softEnds', true, laserTopSel),
				},
			},
		},
	},
	['1,4'] = {
		name = 'Crimson Drop 8s',
		duration = 8,
		loop = true,
		bpmLink = true,
		tracks = {
			{
				id = 'cd_bot',
				name = 'Bottom Lasers (2)',
				clips = {
					qlCue('cd1', 'Bot Blue Split Build', 0, 2, 'splitBeams',  'beams', 'manual',   {45, 95, 255},   64, 52, 2.2, 'none', true, laserBottomSel),
					qlCue('cd2', 'Bot Red Wide Matrix',  2, 4, 'isoxoMatrix', 'beams', 'manual',   {255, 20, 30},   98, 82, 2.4, 'none', true, laserBottomSel),
					qlCue('cd3', 'Bot White Diamond',    6, 2, 'crossX',      'beams', 'manual',   {255, 255, 255}, 98, 84, 2.4, 'none', true, laserBottomSel),
				},
			},
			{
				id = 'cd_top',
				name = 'Top Lasers (2)',
				clips = {
					qlCue('ct1', 'Top Red/White Fan',    2, 4, 'doubleFan',   'beams', 'redWhite', nil,             94, 78, 2.2, 'none', true, laserTopSel),
					qlCue('ct2', 'Top White Lattice',    6, 2, 'isoxoMatrix', 'beams', 'manual',   {255, 255, 255}, 98, 84, 2.4, 'none', true, laserTopSel),
				},
			},
		},
	},
	['1,5'] = {
		name = 'Liquid + Canopy 12s',
		duration = 12,
		loop = true,
		bpmLink = true,
		tracks = {
			{
				id = 'lc_bot',
				name = 'Bottom Lasers (2)',
				clips = {
					qlCue('lb1', 'Bot Liquid Cyan',     0, 8, 'liquidSky',   'beams', 'manual',  {0, 230, 255}, 94, 78, 1.8, 'none',      true, laserBottomSel),
					qlCue('lb2', 'Bot UV Violet Hold',  8, 4, 'canopySheet', 'sheet', 'manual',  {75, 35, 255}, 90, 62, 1.2, 'softEnds',  true, laserBottomSel),
				},
			},
			{
				id = 'lc_top',
				name = 'Top Lasers (2)',
				clips = {
					qlCue('lt1', 'Top Cyan Canopy',     0, 6, 'canopySheet', 'sheet', 'manual',  {0, 235, 255}, 94, 66, 1.5, 'softEnds',  true, laserTopSel),
					qlCue('lt2', 'Top Write Out Sweep', 6, 6, 'writeOutFan', 'hybrid','sweepLH', nil,           92, 68, 1.6, 'colorWing', true, laserTopSel),
				},
			},
		},
	},
	['2,1'] = {
		name = 'Wing Flip Strobe 8s',
		duration = 8,
		loop = true,
		bpmLink = true,
		tracks = {
			{
				id = 'wf_bot',
				name = 'Bottom Lasers (2)',
				clips = {
					qlCue('wb1', 'Bot Dual Purple',     0, 4, 'dualWingSplit','hybrid','manual', {165, 40, 255},  94, 76, 2.0, 'softEnds', true, laserBottomSel),
					qlCue('wb2', 'Bot Red Matrix',      4, 4, 'isoxoMatrix',  'beams', 'manual', {255, 25, 35},   96, 80, 2.4, 'twist',    true, laserBottomSel),
				},
			},
			{
				id = 'wf_top',
				name = 'Top Lasers (2)',
				clips = {
					qlCue('wt1', 'Top Mag/Red Wings',   0, 4, 'dualWingSplit','sheet', 'manual', {255, 35, 165},  94, 76, 2.0, 'softEnds', true, laserTopSel),
					qlCue('wt2', 'Top White Cross X',   4, 4, 'crossX',       'beams', 'manual', {255, 255, 255}, 96, 80, 2.4, 'none',     true, laserTopSel),
				},
			},
		},
	},
	['2,2'] = {
		name = 'Volumetric Sheets 16s',
		duration = 16,
		loop = true,
		bpmLink = true,
		tracks = {
			{
				id = 'vs_bot',
				name = 'Bottom Lasers (2)',
				clips = {
					qlCue('vb1', 'Bot Teal Bowtie',     0, 8, 'splitOpen',    'sheet', 'manual', {0, 228, 245},  94, 70, 1.4, 'softEnds', true, laserBottomSel),
					qlCue('vb2', 'Bot UV Violet Hold',  8, 8, 'canopySheet',  'sheet', 'manual', {75, 35, 255},  90, 62, 1.2, 'softEnds', true, laserBottomSel),
				},
			},
			{
				id = 'vs_top',
				name = 'Top Lasers (2)',
				clips = {
					qlCue('vt1', 'Top Cyan Canopy',     0, 8, 'canopySheet',  'sheet', 'manual', {0, 235, 255},  94, 66, 1.4, 'softEnds', true, laserTopSel),
					qlCue('vt2', 'Top Mag/Red Wings',   8, 8, 'dualWingSplit','sheet', 'manual', {255, 35, 165}, 94, 72, 1.5, 'softEnds', true, laserTopSel),
				},
			},
		},
	},
}

local qlStepSlots = {
	['1,2'] = {
		name = 'Seq: Bot->Top->Drop',
		bpm = 'master',
		entries = {
			{wait = 0, effect = {'Bot: Teal Bowtie', 'on'}},
			{wait = 2, effect = {'Top: White Cross X', 'on'}},
			{wait = 2, effect = {'All: Crimson Grid', 'on'}},
			{wait = 4, effect = {'All: Red/White Mtx', 'on'}},
		},
	},
	['1,3'] = {
		name = 'Seq: Matrix Layer',
		bpm = 'master',
		entries = {
			{wait = 0, effect = {'Bot: Red Matrix', 'on'}},
			{wait = 1, effect = {'Top: White Cross X', 'on'}},
			{wait = 2, effect = {'Bot: Dual Purple', 'on'}},
			{wait = 1, effect = {'Top: Cyan Canopy', 'on'}},
		},
	},
	['1,4'] = {
		name = 'Seq: Bowtie + Canopy',
		bpm = 'master',
		entries = {
			{wait = 0,   effect = {'Bot: Teal Bowtie', 'on'}},
			{wait = 0.5, effect = {'Top: Cyan Canopy', 'on'}},
			{wait = 4,   effect = {'Bot: UV Violet Hold', 'on'}},
			{wait = 0.5, effect = {'Top: Mag/Red Wings', 'on'}},
		},
	},
	['1,5'] = {
		name = 'Seq: Wing Trade',
		bpm = 'master',
		entries = {
			{wait = 0, effect = {'Bot: Dual Purple', 'on'}},
			{wait = 1, effect = {'Top: Mag/Red Wings', 'on'}},
			{wait = 2, effect = {'Bot: Blue Split', 'on'}},
			{wait = 1, effect = {'Top: White Diamond', 'on'}},
		},
	},
	['2,1'] = {
		name = 'Seq: Build to White X',
		bpm = 'master',
		entries = {
			{wait = 0, effect = {'Bot: Blue Split', 'on'}},
			{wait = 2, effect = {'Top: Red/White V-Fan', 'on'}},
			{wait = 2, effect = {'All: Ice Cyan X', 'on'}},
			{wait = 2, effect = {'Bot: UV Violet Hold', 'on'}},
		},
	},
	['2,2'] = {
		name = 'Seq: Clean Stop All',
		bpm = 'master',
		entries = {
			{wait = 0, effect = {'All: Crimson Grid', 'off'}},
			{wait = 0, effect = {'All: Red/White Mtx', 'off'}},
			{wait = 0, effect = {'All: Ice Cyan X', 'off'}},
			{wait = 0, effect = {'Bot: Teal Bowtie', 'off'}},
			{wait = 0, effect = {'Top: White Cross X', 'off'}},
		},
	},
}

return {
	version = 1,
	schema = 3,
	activeTab = 'Neon Palace',
	activePage = 2,
	tabsOrder = {'Neon Palace'},
	keybindPalettes = {},
	activePalette = nil,
	tabs = {
		['Neon Palace'] = {
			name = 'Neon Palace',
			pages = {
				[1] = {
					name = 'Fixtures',
					windows = {
						{
							id = 'np_grp', kind = 'group', name = 'Fixture Groups', x = 0, y = 0, w = 4, h = 3,
							slots = {
								['1,2'] = {name = 'All Fixtures', selections = allRigSel},
								['1,3'] = {name = 'All Lights', selections = lightsSel},
								['1,4'] = {name = 'Profiles (24)', selections = profSel},
								['2,1'] = {name = 'Magic Panels (8)', selections = {{fixture = 'magic panel', module = 'main', all = true}}},
								['2,2'] = {name = 'Lasers (4)', selections = {{fixture = 'laser', module = 'main', all = true}}},
								['2,3'] = {name = 'Displays (38)', selections = {{fixture = 'display', module = 'main', all = true}}},
								['2,4'] = {name = 'Profile Odds', selections = {{fixture = 'profile', module = 'main', indices = profOdds}}},
								['3,1'] = {name = 'Profile Evens', selections = {{fixture = 'profile', module = 'main', indices = profEvens}}},
								['3,2'] = {name = 'Bottom Lasers (2)', selections = laserBottomSel},
								['3,3'] = {name = 'Top Lasers (2)', selections = laserTopSel},
							},
						},
						{
							id = 'np_col', kind = 'color', name = 'Colors', x = 0, y = 3, w = 4, h = 3,
							slots = {
								['1,2'] = {name = 'White', colors = {{255, 255, 255}}, mode = 'single'},
								['1,3'] = {name = 'Warm', colors = {{255, 210, 155}}, mode = 'single'},
								['1,4'] = {name = 'Red', colors = {{255, 20, 20}}, mode = 'single'},
								['2,1'] = {name = 'Amber', colors = {{255, 130, 0}}, mode = 'single'},
								['2,2'] = {name = 'Yellow', colors = {{255, 235, 20}}, mode = 'single'},
								['2,3'] = {name = 'Green', colors = {{20, 255, 70}}, mode = 'single'},
								['2,4'] = {name = 'Cyan', colors = {{0, 225, 255}}, mode = 'single'},
								['3,1'] = {name = 'Blue', colors = {{20, 80, 255}}, mode = 'single'},
								['3,2'] = {name = 'Purple', colors = {{160, 40, 255}}, mode = 'single'},
								['3,3'] = {name = 'Magenta', colors = {{255, 20, 180}}, mode = 'single'},
								['3,4'] = {name = 'Red/Blue', colors = {{255, 20, 20}, {20, 80, 255}}, mode = 'gradient'},
							},
						},
						{
							id = 'np_int', kind = 'intensity', name = 'Intensity', x = 0, y = 6, w = 4, h = 2,
							slots = {
								['1,2'] = {name = '0% Out', value = 0},
								['1,3'] = {name = '25%', value = 25},
								['1,4'] = {name = '50%', value = 50},
								['2,1'] = {name = '75%', value = 75},
								['2,2'] = {name = '100% Full', value = 100},
							},
						},
						{
							id = 'np_eff', kind = 'effect', name = 'Effects', x = 4, y = 0, w = 5, h = 4,
							slots = {
								['1,2'] = {name = 'Dim Wave', layers = {{attribute = 'dim', form = 'sine', scale = 'absolute', rangeFrom = 0, rangeTo = 100, phaseFrom = 0, phaseTo = 360, bpm = '.../Faders/Dim Spd', group = lightsSel}}},
								['1,3'] = {name = 'Spatial X Wave', layers = {{attribute = 'dim', form = 'sine', scale = 'absolute', rangeFrom = 0, rangeTo = 100, phaseFrom = 0, phaseTo = 360, phaseAxis = 'x', bpm = '.../Faders/Dim Spd', group = lightsSel}}},
								['1,4'] = {name = 'Sweep L/H', layers = {
									{attribute = 'red', form = 'sine', scale = 'absolute', rangeFrom = '.../sweep/L#r', rangeTo = '.../sweep/H#r', phaseFrom = 0, phaseTo = 360, bpm = '.../Faders/Dim Spd', group = lightsSel},
									{attribute = 'green', form = 'sine', scale = 'absolute', rangeFrom = '.../sweep/L#g', rangeTo = '.../sweep/H#g', phaseFrom = 0, phaseTo = 360, bpm = '.../Faders/Dim Spd', group = lightsSel},
									{attribute = 'blue', form = 'sine', scale = 'absolute', rangeFrom = '.../sweep/L#b', rangeTo = '.../sweep/H#b', phaseFrom = 0, phaseTo = 360, bpm = '.../Faders/Dim Spd', group = lightsSel},
								}},
								['2,1'] = {name = 'White X Cross', layers = {
									{attribute = 'dim', form = 'flat+', scale = 'absolute', rangeFrom = 100, rangeTo = 100, phaseFrom = 0, phaseTo = 0, group = profSel},
									{attribute = 'red', form = 'flat+', scale = 'absolute', rangeFrom = 100, rangeTo = 100, phaseFrom = 0, phaseTo = 0, group = profSel},
									{attribute = 'green', form = 'flat+', scale = 'absolute', rangeFrom = 100, rangeTo = 100, phaseFrom = 0, phaseTo = 0, group = profSel},
									{attribute = 'blue', form = 'flat+', scale = 'absolute', rangeFrom = 100, rangeTo = 100, phaseFrom = 0, phaseTo = 0, group = profSel},
									{attribute = 'pan', form = 'sine', scale = 'relative', rangeFrom = -40, rangeTo = 40, phaseFrom = 0, phaseTo = 180, wings = 2, bpm = '.../Faders/Move Spd', group = profSel},
									{attribute = 'tilt', form = 'flat+', scale = 'absolute', rangeFrom = 42, rangeTo = 42, phaseFrom = 0, phaseTo = 0, group = profSel},
								}},
								['2,2'] = {name = 'Profile Circle', layers = {
									{attribute = 'pan', form = 'sine', scale = 'relative', rangeFrom = -35, rangeTo = 35, phaseFrom = 0, phaseTo = 360, bpm = '.../Faders/Move Spd', group = profSel},
									{attribute = 'tilt', form = 'cosine', scale = 'relative', rangeFrom = -25, rangeTo = 25, phaseFrom = 0, phaseTo = 360, bpm = '.../Faders/Move Spd', group = profSel},
								}},
								['2,3'] = {name = 'Panel Spin', layers = {{attribute = 'tilt', form = 'sine', scale = 'relative', rangeFrom = -45, rangeTo = 45, phaseFrom = 0, phaseTo = 360, bpm = '.../Faders/Move Spd', group = {{fixture = 'magic panel', module = 'main', all = true}}}}},
							},
						},
						{
							id = 'np_bt', kind = 'blurtricks', name = 'Blurtricks', x = 4, y = 4, w = 5, h = 4,
							slots = {
								['1,2'] = {name = 'Odds', order = 'normal', interleave = 2, interleaveOffset = 1},
								['1,3'] = {name = 'Evens', order = 'normal', interleave = 2, interleaveOffset = 2},
								['1,4'] = {name = 'Center Wipe', order = 'normal', interleave = 1, wings = 2, delayTo = 0.8, fadeTo = 0.4, sweepMode = 'center-out'},
								['1,5'] = {name = 'Reverse', order = 'reverse', interleave = 1},
								['2,1'] = {name = 'Spatial X', order = 'x', interleave = 1, delayTo = 0.6, fadeTo = 0.3, sweepMode = 'left'},
							},
						},
						{
							id = 'np_fad', kind = 'fader', name = 'Faders', x = 9, y = 0, w = 7, h = 8,
							slots = {
								['1'] = {name = 'Grand', from = 0, to = 100, integer = true, master = 'grand', value = 100},
								['2'] = {name = 'ProgTime', from = 0, to = 10, integer = false, master = 'progTime', value = 1.5},
								['3'] = {name = 'Dim Spd', from = 20, to = 240, integer = true, master = 'speed', value = 128, bpm = 128, mult = 1.0, paused = false},
								['4'] = {name = 'Move Spd', from = 20, to = 240, integer = true, master = 'speed', value = 80, bpm = 80, mult = 1.0, paused = false},
								['5'] = {name = 'Profiles Dim', from = 0, to = 100, integer = true, master = 'type', targetType = 'profile:main', targetAttr = 'dim', value = 100},
								['6'] = {name = 'Panels Dim', from = 0, to = 100, integer = true, master = 'type', targetType = 'magic panel:main', targetAttr = 'dim', value = 100},
								['7'] = {name = 'Lasers Dim', from = 0, to = 100, integer = true, master = 'type', targetType = 'laser:main', targetAttr = 'dim', value = 100},
							},
						},
					},
				},
				[2] = {
					name = 'Laser Show',
					windows = {
						{id = 'np_ql', kind = 'effect', name = 'QuickLaser Shapes', x = 0, y = 0, w = 5, h = 5, slots = qlSlots},
						{id = 'np_ql_lc', kind = 'laserLC', name = 'Laser Live Control', x = 5, y = 0, w = 6, h = 5},
						{id = 'np_ql_tc', kind = 'timecode', name = 'Laser Timecodes', x = 11, y = 0, w = 5, h = 5, slots = qlTcSlots},
						{id = 'np_ql_tex', kind = 'texture', name = 'Beam Textures', x = 0, y = 5, w = 8, h = 3, slots = {}},
						{id = 'np_ql_steps', kind = 'step', name = 'Laser Sequences', x = 8, y = 5, w = 8, h = 3, slots = qlStepSlots},
					},
				},
				[3] = {
					name = 'Visuals',
					windows = {
						{
							id = 'np_vis', kind = 'gif', name = 'Node Visuals', x = 0, y = 0, w = 8, h = 4,
							slots = {
								['1,2'] = {name = 'Violet Ink Swirl', nodeGraph = {
									mode = 'gifVisual', engine = 'td', name = 'Violet Ink Swirl', resolution = 256, sliceMode = 'stageUnfold', group = '__all__',
									nodes = {
										{id = 'n1', kind = 'TD_CHOP', opType = 'lfo',       x = 0.06, y = 0.16, params = {type = 'sin', frequency = 0.4, amplitude = 0.25, offset = 0.35}},
										{id = 'n2', kind = 'TD_TOP',  opType = 'noise',     x = 0.08, y = 0.44, params = {type = 'fbm', period = 3.2, harmonics = 4, monochrome = true}},
										{id = 'n3', kind = 'TD_TOP',  opType = 'noise',     x = 0.08, y = 0.72, params = {type = 'simplex', period = 2.4, harmonics = 3, monochrome = false}},
										{id = 'n4', kind = 'TD_TOP',  opType = 'displace',  x = 0.26, y = 0.52, params = {weightX = 0.32, weightY = 0.32, extend = 'mirror'}},
										{id = 'n5', kind = 'TD_TOP',  opType = 'feedback',  x = 0.42, y = 0.66, params = {targetOp = 'n8'}},
										{id = 'n6', kind = 'TD_TOP',  opType = 'transform', x = 0.56, y = 0.66, params = {sx = 1.04, sy = 1.04, rotate = 4.2, extend = 'mirror'}},
										{id = 'n7', kind = 'TD_TOP',  opType = 'level',     x = 0.68, y = 0.66, params = {brightness = 0.92, opacity = 0.90}},
										{id = 'n8', kind = 'TD_TOP',  opType = 'over',      x = 0.76, y = 0.48, params = {opacity = 1.0}},
										{id = 'n9', kind = 'TD_TOP',  opType = 'edge',      x = 0.84, y = 0.48, params = {strength = 1.6, sampleStep = 1}},
										{id = 'n10a', kind = 'TD_TOP', opType = 'ramp', x = 0.88, y = 0.72, params = {type = 'radial', colorA = {0.75, 0.45, 1.0}, colorB = {0.25, 0.75, 1.0}}},
					{id = 'n10', kind = 'TD_TOP', opType = 'multiply', x = 0.91, y = 0.48, params = {opacity = 1.0}},
										{id = 'n11', kind = 'TD_TOP', opType = 'bloom',     x = 0.95, y = 0.48, params = {threshold = 0.25, radius = 1, bloomIntensity = 1.1}},
										{id = 'n12', kind = 'DisplayGroup',                 x = 0.99, y = 0.48, params = {group = '__all__', sliceMode = 'stageUnfold', filterMode = 'smooth'}},
									},
									links = {
										{from = 'n1', to = 'n4', bindParam = 'weightX', channel = 'chan1', scale = 1, offset = 0},
										{from = 'n2', to = 'n4', port = 1},
										{from = 'n3', to = 'n4', port = 2},
										{from = 'n4', to = 'n5', port = 1},
										{from = 'n5', to = 'n6', port = 1},
										{from = 'n6', to = 'n7', port = 1},
										{from = 'n7', to = 'n8', port = 1},
										{from = 'n4', to = 'n8', port = 2},
										{from = 'n8', to = 'n9', port = 1},
										{from = 'n9', to = 'n10', port = 1},
					{from = 'n10a', to = 'n10', port = 2},
					{from = 'n10a', to = 'n10', port = 2},
										{from = 'n10', to = 'n11', port = 1},
										{from = 'n11', to = 'n12', port = 1},
									},
								}},
								['1,3'] = {name = 'Gold Ink Swirl', nodeGraph = {
									mode = 'gifVisual', engine = 'td', name = 'Gold Ink Swirl', resolution = 256, sliceMode = 'stageUnfold', group = '__all__',
									nodes = {
										{id = 'n1', kind = 'TD_CHOP', opType = 'lfo',       x = 0.06, y = 0.16, params = {type = 'sin', frequency = 0.4, amplitude = 0.25, offset = 0.35}},
										{id = 'n2', kind = 'TD_TOP',  opType = 'noise',     x = 0.08, y = 0.44, params = {type = 'fbm', period = 2.8, harmonics = 4, monochrome = true}},
										{id = 'n3', kind = 'TD_TOP',  opType = 'noise',     x = 0.08, y = 0.72, params = {type = 'simplex', period = 2.2, harmonics = 3, monochrome = false}},
										{id = 'n4', kind = 'TD_TOP',  opType = 'displace',  x = 0.26, y = 0.52, params = {weightX = 0.36, weightY = 0.36, extend = 'mirror'}},
										{id = 'n5', kind = 'TD_TOP',  opType = 'feedback',  x = 0.42, y = 0.66, params = {targetOp = 'n8'}},
										{id = 'n6', kind = 'TD_TOP',  opType = 'transform', x = 0.56, y = 0.66, params = {sx = 1.04, sy = 1.04, rotate = -4.2, extend = 'mirror'}},
										{id = 'n7', kind = 'TD_TOP',  opType = 'level',     x = 0.68, y = 0.66, params = {brightness = 0.92, opacity = 0.90}},
										{id = 'n8', kind = 'TD_TOP',  opType = 'over',      x = 0.76, y = 0.48, params = {opacity = 1.0}},
										{id = 'n9', kind = 'TD_TOP',  opType = 'edge',      x = 0.84, y = 0.48, params = {strength = 1.7, sampleStep = 1}},
										{id = 'n10a', kind = 'TD_TOP', opType = 'ramp', x = 0.88, y = 0.72, params = {type = 'radial', colorA = {1.0, 0.95, 0.45}, colorB = {0.95, 0.65, 0.08}}},
					{id = 'n10', kind = 'TD_TOP', opType = 'multiply', x = 0.91, y = 0.48, params = {opacity = 1.0}},
										{id = 'n11', kind = 'TD_TOP', opType = 'bloom',     x = 0.95, y = 0.48, params = {threshold = 0.25, radius = 1, bloomIntensity = 1.15}},
										{id = 'n12', kind = 'DisplayGroup',                 x = 0.99, y = 0.48, params = {group = '__all__', sliceMode = 'stageUnfold', filterMode = 'smooth'}},
									},
									links = {
										{from = 'n1', to = 'n4', bindParam = 'weightX', channel = 'chan1', scale = 1, offset = 0},
										{from = 'n2', to = 'n4', port = 1},
										{from = 'n3', to = 'n4', port = 2},
										{from = 'n4', to = 'n5', port = 1},
										{from = 'n5', to = 'n6', port = 1},
										{from = 'n6', to = 'n7', port = 1},
										{from = 'n7', to = 'n8', port = 1},
										{from = 'n4', to = 'n8', port = 2},
										{from = 'n8', to = 'n9', port = 1},
										{from = 'n9', to = 'n10', port = 1},
					{from = 'n10a', to = 'n10', port = 2},
					{from = 'n10a', to = 'n10', port = 2},
										{from = 'n10', to = 'n11', port = 1},
										{from = 'n11', to = 'n12', port = 1},
									},
								}},
							},
						},
						{
							id = 'np_vis_grp', kind = 'group', name = 'Display Groups', x = 0, y = 4, w = 8, h = 4,
							slots = {
								['1,2'] = {name = 'All Displays (38)', selections = {{fixture = 'display', module = 'main', all = true}}},
								['1,3'] = {name = 'DJ Front Row (6)', selections = {{fixture = 'display', module = 'main', indices = {1, 2, 3, 4, 5, 6}}}},
								['1,4'] = {name = 'Main LED Wall (32)', selections = {{fixture = 'display', module = 'main', indices = {7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38}}}},
							},
						},
						{id = 'np_vis_sheet', kind = 'fixtureSheet', name = 'Fixture Sheet', x = 8, y = 0, w = 8, h = 8},
					},
				},
				[4] = {
					name = 'Audio',
					windows = {
						{
							id = 'np_songs', kind = 'songs', name = 'Songs', x = 0, y = 0, w = 8, h = 8,
							slots = {
								['1,2'] = {name = 'ISOxo - dontstopme!', songId = 'rbxassetid://136646424759544', speed = 0.5, pitch = 1.54},
								['1,3'] = {name = 'Song 1 (Wall Show)', songId = 'rbxassetid://80977456362355', speed = 0.5, pitch = 2.0},
							},
						},
						{id = 'np_audio', kind = 'audio', name = 'Audio Mixer', x = 8, y = 0, w = 8, h = 8},
					},
				},
			},
		},
	},
}
